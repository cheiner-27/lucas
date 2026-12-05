"""Translate GDScript into Python that keeps what complexity tools score.

This lets the Python checks (Ruff's C901 rule and complexipy) score GDScript. gdtoolkit's
own gdradon works the same way (GDScript to Python, then radon), but its converter turns every
expression into a constant, which drops and/or, ternaries and lambdas; this one keeps them.

Kept: functions and inner classes; if/elif/else, for, while; match, as match/case with one case
per branch, the same number of alternatives, guards, and a final `_` as the wildcard; return,
break and continue; ternaries; and/or/not with their grouping. A lambda that a Python lambda can
express (one expression, or one `return` of one) becomes a Python lambda; any other becomes a
nested function placed just before the statement that uses it. Everything else (names, calls,
math, comparisons, literals) becomes `_`, wrapping any kept parts inside it, so
`foo(a and b)` becomes `_((_ and _))`.

Needs gdtoolkit for its parser. Usage: python gd_to_py.py <out_dir> <file.gd>...
writes <out_dir>/<file.gd>.py for each file, keeping its relative path.
"""

import keyword
import sys
from pathlib import Path

from gdtoolkit.parser import parser
from lark import Tree

TERNARY = {"test_expr", "asless_test_expr"}
BOOL_OPS = {"or_test": "or", "asless_or_test": "or", "and_test": "and", "asless_and_test": "and"}
INDENT = "    "


def translate(code: str) -> str:
    out: list[str] = []
    _class_body(parser.parse(code, gather_metadata=True).children, 0, out)
    return "\n".join(out) + "\n"


def py_name(name: str) -> str:
    """A GDScript name that is a Python keyword gets a trailing underscore."""
    return name + "_" if keyword.iskeyword(name) else name


def _class_body(statements: list, depth: int, out: list[str]) -> None:
    start = len(out)
    last_var = "property"
    for stmt in statements:
        if isinstance(stmt, Tree):
            last_var = _class_statement(stmt, depth, out, last_var)
    if len(out) == start:
        out.append(f"{INDENT * depth}pass")


def _class_statement(stmt: Tree, depth: int, out: list[str], last_var: str) -> str:
    """Translate one class-level statement. Returns the name of the last var declared,
    which a property's setter and getter that follow are named after."""
    if stmt.data == "static_func_def":
        stmt = stmt.children[0]
    if stmt.data == "func_def":
        _function(py_name(stmt.children[0].children[0].value), stmt.children[1:], depth, out)
    elif stmt.data == "class_def":
        out.append(f"{INDENT * depth}class {py_name(stmt.children[0].value)}:")
        _class_body(stmt.children[1:], depth + 1, out)
    elif stmt.data in ("class_var_stmt", "static_class_var_stmt"):
        decl = stmt.children[0]
        value = _value(decl)
        if value is not None:
            _expr(value, depth, out)  # only lambdas needing a def leave anything behind
        return decl.children[0].value
    elif stmt.data == "property_body_def":
        _property_functions(stmt, last_var, depth, out)
    return last_var


def _property_functions(stmt: Tree, name: str, depth: int, out: list[str]) -> None:
    """A property's set(value) and get bodies become functions named after it."""
    for etter in stmt.children:
        if isinstance(etter, Tree) and etter.data.startswith("property_custom_"):
            which = "set" if etter.data.endswith("setter") else "get"
            _function(f"{name}_{which}", etter.children, depth, out)


def _function(name: str, statements: list, depth: int, out: list[str]) -> None:
    out.append(f"{INDENT * depth}def {name}():")
    _block(statements, depth + 1, out)


def _block(statements: list, depth: int, out: list[str]) -> None:
    start = len(out)
    for stmt in statements:
        if isinstance(stmt, Tree):
            _statement(stmt, depth, out)
    if len(out) == start:
        out.append(f"{INDENT * depth}pass")


def _value(decl: Tree):
    """The initial value of a var or const declaration, if it has one."""
    for child in decl.children:
        if isinstance(child, Tree) and child.data == "expr":
            return child
    return None


def _statement(stmt: Tree, depth: int, out: list[str]) -> None:
    kind = stmt.data
    if kind == "if_stmt":
        _if(stmt, depth, out)
    elif kind == "while_stmt":
        _loop("while", stmt.children[0], stmt.children[1:], depth, out)
    elif kind in ("for_stmt", "for_stmt_typed"):
        at = 1 if kind == "for_stmt" else 2  # after the loop variable (and its type)
        _loop("for _ in", stmt.children[at], stmt.children[at + 1:], depth, out)
    elif kind == "match_stmt":
        _match(stmt, depth, out)
    else:
        _simple_statement(stmt, depth, out)


def _if(stmt: Tree, depth: int, out: list[str]) -> None:
    pre: list[str] = []  # nested functions for lambdas, placed before the statement
    heads = []
    for branch in stmt.children:
        if branch.data == "else_branch":
            heads.append(("else:", branch.children))
        else:
            word = "if" if branch.data == "if_branch" else "elif"
            heads.append((f"{word} {_expr(branch.children[0], depth, pre)}:", branch.children[1:]))
    out.extend(pre)
    for head, body in heads:
        out.append(INDENT * depth + head)
        _block(body, depth + 1, out)


def _loop(head: str, over, body: list, depth: int, out: list[str]) -> None:
    """A while loop (`head` "while") or a for loop (`head` "for _ in")."""
    pre: list[str] = []
    line = f"{head} {_expr(over, depth, pre)}:"
    out.extend(pre)
    out.append(INDENT * depth + line)
    _block(body, depth + 1, out)


def _simple_statement(stmt: Tree, depth: int, out: list[str]) -> None:
    pre: list[str] = []
    kind = stmt.data
    if kind == "annotation":
        return
    if kind == "return_stmt":
        line = "return" + (f" {_expr(stmt.children[0], depth, pre)}" if stmt.children else "")
    elif kind in ("break_stmt", "continue_stmt"):
        line = kind.removesuffix("_stmt")
    elif kind in ("func_var_stmt", "const_stmt"):
        value = _value(stmt.children[0])
        line = "_ = " + (_expr(value, depth, pre) if value is not None else "None")
    elif kind == "expr_stmt":
        line = _expr_statement(stmt.children[0].children[0], depth, pre)
    else:  # pass, breakpoint
        line = "pass"
    out.extend(pre)
    out.append(INDENT * depth + line)


def _expr_statement(node, depth: int, pre: list[str]) -> str:
    if isinstance(node, Tree) and node.data == "assnmnt_expr":
        target = _expr(node.children[0], depth, pre)
        value = _expr(node.children[-1], depth, pre)
        return f"_ = {value}" if target == "_" else f"_ = _({target}, {value})"
    return _expr(node, depth, pre)


def _match(stmt: Tree, depth: int, out: list[str]) -> None:
    pad = INDENT * depth
    pre: list[str] = []
    subject = _expr(stmt.children[0], depth, pre)
    branches = [b for b in stmt.children[1:] if isinstance(b, Tree)]
    cases = []
    value = 1
    for i, branch in enumerate(branches):
        guarded = branch.data == "guarded_match_branch"
        pattern = branch.children[0].children[0]
        if i == len(branches) - 1 and not guarded and isinstance(pattern, Tree) \
                and pattern.data in ("wildcard_pattern", "var_capture_pattern"):
            text = "_"
        else:
            count = len(pattern.children) if isinstance(pattern, Tree) and pattern.data == "list_pattern" else 1
            text = " | ".join(str(value + k) for k in range(count))
            value += count
        guard = f" if {_expr(branch.children[1], depth, pre)}" if guarded else ""
        cases.append((f"case {text}{guard}:", branch.children[2 if guarded else 1:]))
    out.extend(pre)
    out.append(f"{pad}match {subject}:")
    for head, body in cases:
        out.append(f"{pad}{INDENT}{head}")
        _block(body, depth + 2, out)


def _expr(node, depth: int, pre: list[str]) -> str:
    if not isinstance(node, Tree):
        return "_"  # a name, literal or operator
    kids = node.children
    if node.data in TERNARY:
        return f"({_expr(kids[0], depth, pre)} if {_expr(kids[2], depth, pre)} else {_expr(kids[4], depth, pre)})"
    if node.data in BOOL_OPS:
        return "(" + f" {BOOL_OPS[node.data]} ".join(_expr(k, depth, pre) for k in kids[::2]) + ")"
    if node.data == "asless_actual_not_test":
        return f"(not {_expr(kids[-1], depth, pre)})"
    if node.data == "par_expr":
        return f"({_expr(kids[0], depth, pre)})"
    if node.data == "lambda":
        return _lambda(node, depth, pre)
    if len(kids) == 1:
        return _expr(kids[0], depth, pre)
    kept = [text for text in (_expr(k, depth, pre) for k in kids) if text != "_"]
    return f"_({', '.join(kept)})" if kept else "_"


def _lambda(node: Tree, depth: int, pre: list[str]) -> str:
    header = node.children[0]
    body = [s for s in node.children[1:] if isinstance(s, Tree) and s.data != "annotation"]
    if len(body) == 1:
        only = body[0]
        if only.data == "return_stmt" and only.children:
            return f"(lambda: {_expr(only.children[0], depth, pre)})"
        inner = only.children[0].children[0] if only.data == "expr_stmt" else None
        if inner is not None and not (isinstance(inner, Tree) and inner.data == "assnmnt_expr"):
            return f"(lambda: {_expr(inner, depth, pre)})"
    named = [c.value for c in header.children if not isinstance(c, Tree) and c.type == "NAME"][:1]
    name = py_name(named[0]) if named else f"lambda_line_{node.meta.line}"
    _function(name, body, depth, pre)
    return "_"


def main() -> int:
    out_dir = Path(sys.argv[1])
    failed = 0
    for name in sys.argv[2:]:
        try:
            text = translate(Path(name).read_text(encoding="utf-8"))
        except Exception as err:  # report every file that fails, then exit non-zero
            print(f"{name}: {err}", file=sys.stderr)
            failed += 1
            continue
        dest = out_dir / f"{name}.py"
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(text, encoding="utf-8")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())

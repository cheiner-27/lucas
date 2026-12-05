"""Complexity check around commits: report after `git commit`, block `git push` until fixed.

Claude Code passes the tool call as JSON on stdin; for Bash and PowerShell the command text
is `tool_input.command`, and `cwd` is the session's working directory. After a `git commit`
(PostToolUse), the Python and GDScript files in that commit are scored and any function over
the limits is reported to the agent (additional context) and the user (system message); the
commit stands. Before a `git push` (PreToolUse), the Python and GDScript files changed since
the upstream branch are scored, and exit 2 blocks the push while any function is over, showing
the agent the list on stderr. A command that both commits and pushes is blocked, so the check
runs between them. Files are scored as committed (HEAD), not as they sit in the working tree.

Limits live in `.claude/complexity.json`: `cyclomatic` (Ruff's C901 rule) and `cognitive`
(complexipy). A function passes at the limit and fails above it. GDScript is first translated
to Python by gd_to_py.py (next to this file), which keeps every branch, loop, boolean operator
and lambda, so both tools score it as they would the same code written in Python. The tools
run through uvx at pinned versions (gdtoolkit supplies the GDScript parser), so the project's
dependencies are untouched.
"""

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RUFF = "ruff@0.17.4"
COMPLEXIPY = "complexipy@8.3.0"
GDTOOLKIT = "gdtoolkit==4.5.0"
TRANSLATOR = Path(__file__).resolve().with_name("gd_to_py.py")
SCORED = ("*.py", "*.gd")
TOO_COMPLEX = re.compile(r"`(.+?)` is too complex \((\d+) > \d+\)")
# Text that is data, not commands: heredocs, PowerShell here-strings, quoted strings.
HEREDOC = re.compile(r"<<-?\s*['\"]?(\w+)['\"]?.*?^\s*\1\b", re.S | re.M)
HERE_STRING = re.compile(r"@(['\"]).*?^\1@", re.S | re.M)
QUOTED = re.compile(r"\"[^\"]*\"|'[^']*'")


def _git_subcommands(command: str) -> set[str]:
    command = QUOTED.sub("''", HERE_STRING.sub("", HEREDOC.sub("", command)))
    found = set()
    for segment in re.split(r"[;&|\n]+", command):
        tokens = segment.replace("(", " ").split()
        if not tokens or Path(tokens[0]).stem.lower() != "git":
            continue
        i = 1
        while i < len(tokens) and tokens[i].startswith("-"):
            i += 2 if tokens[i] in ("-C", "-c") else 1
        if i < len(tokens):
            found.add(tokens[i])
    return found


def _git(cwd: str, *args: str) -> str:
    return subprocess.run(["git", "-C", cwd, *args], capture_output=True, text=True, check=True).stdout


def _translate_gdscript(tmp: str, files: list[str]) -> list[str]:
    """Write a Python translation next to each GDScript file; return the files to score."""
    gdscript = [name for name in files if name.endswith(".gd")]
    if gdscript:
        run = subprocess.run(["uvx", "--from", GDTOOLKIT, "python", str(TRANSLATOR), ".", *gdscript],
                             cwd=tmp, capture_output=True, text=True)
        if run.returncode != 0:
            raise RuntimeError(f"gd_to_py: {(run.stderr or run.stdout).strip()}")
    return [f"{name}.py" if name.endswith(".gd") else name for name in files]


def _source(path: str) -> str:
    """The file a scored path stands for: a GDScript file's translation maps back to it."""
    return path.removesuffix(".py") if path.endswith(".gd.py") else path


def _over_limits(cwd: str, files: list[str], limits: dict) -> list[str]:
    with tempfile.TemporaryDirectory() as tmp:
        for name in files:
            dest = Path(tmp, name)
            dest.parent.mkdir(parents=True, exist_ok=True)
            show = subprocess.run(["git", "-C", cwd, "show", f"HEAD:{name}"], capture_output=True, check=True)
            dest.write_bytes(show.stdout)
        scored = _translate_gdscript(tmp, files)
        ruff = subprocess.run(
            ["uvx", RUFF, "check", "--isolated", "--no-cache", "--select", "C901",
             "--config", f"lint.mccabe.max-complexity={limits['cyclomatic']}",
             "--output-format", "json", *scored],
            cwd=tmp, capture_output=True, text=True,
        )
        if ruff.returncode not in (0, 1):  # 1 means violations were found
            raise RuntimeError(f"ruff: {ruff.stderr.strip()}")
        cx_json = Path(tmp, ".complexipy.json")
        cx = subprocess.run(
            ["uvx", COMPLEXIPY, *scored, "--isolated", "--ignore-complexity", "--quiet",
             "--cache-dir", str(Path(tmp, ".complexipy_cache")),
             "--output-format", "json", "--output", str(cx_json)],
            cwd=tmp, capture_output=True, text=True,
        )
        if cx.returncode != 0:
            raise RuntimeError(f"complexipy: {(cx.stderr or cx.stdout).strip()}")

        over: dict[tuple[str, str], list[str]] = {}
        for item in json.loads(ruff.stdout or "[]"):
            match = TOO_COMPLEX.search(item["message"])
            if match:
                path = Path(item["filename"]).resolve().relative_to(Path(tmp).resolve()).as_posix()
                over.setdefault((_source(path), match.group(1)), []).append(
                    f"cyclomatic {match.group(2)} > {limits['cyclomatic']}")
        for item in json.loads(cx_json.read_text()):
            if item["complexity"] > limits["cognitive"]:
                key = (_source(Path(item["path"]).as_posix()), item["function_name"].split("::")[-1])
                over.setdefault(key, []).append(f"cognitive {item['complexity']} > {limits['cognitive']}")
    return [f"{path}::{name}: {', '.join(scores)}" for (path, name), scores in sorted(over.items())]


def _limits_text(limits: dict) -> str:
    return f"cyclomatic {limits['cyclomatic']}, cognitive {limits['cognitive']}; .claude/complexity.json"


def _tell(summary: str, note: str) -> int:
    """Show the user `summary` and give the agent `note`, letting the commit stand."""
    print(json.dumps({
        "systemMessage": summary,
        "hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": note},
    }))
    return 0


def _after_commit(cwd: str, limits: dict) -> int:
    files = _git(cwd, "diff-tree", "-r", "--root", "--no-commit-id", "--name-only",
                 "--diff-filter=ACMR", "HEAD", "--", *SCORED).split()
    if not files:
        return 0
    try:
        found = _over_limits(cwd, files, limits)
    except (subprocess.CalledProcessError, RuntimeError, OSError, ValueError) as err:
        note = f"The complexity check could not run on this commit: {err}"
        return _tell(note, note)
    if not found:
        return 0
    listing = "\n".join(f"- {line}" for line in found)
    return _tell(
        f"Complexity: {len(found)} function(s) over the limits in this commit",
        f"Complexity check on the commit just made: these functions are over this project's "
        f"limits ({_limits_text(limits)}):\n{listing}\n"
        "The commit stands. The project's workflow: the user is told which functions are over; "
        "if the next step is a push, they are fixed first, since the push hook blocks until they "
        "pass; otherwise the user decides whether to fix them now or keep working and fix them "
        "before the push.",
    )


def _before_push(cwd: str, limits: dict) -> int:
    for ref in ("@{upstream}", "origin/HEAD"):
        if subprocess.run(["git", "-C", cwd, "rev-parse", "--verify", "--quiet", ref],
                          capture_output=True).returncode == 0:
            break
    else:
        return 0  # nothing to compare against; the push itself will say what is missing
    files = _git(cwd, "diff", "--name-only", "--diff-filter=ACMR", f"{ref}...HEAD", "--", *SCORED).split()
    if not files:
        return 0
    try:
        found = _over_limits(cwd, files, limits)
    except (subprocess.CalledProcessError, RuntimeError, OSError, ValueError) as err:
        print(f"Push blocked: the complexity check could not run: {err}", file=sys.stderr)
        return 2
    if not found:
        return 0
    listing = "\n".join(f"- {line}" for line in found)
    print(
        f"Push blocked by the complexity check: these functions in the files being pushed are over "
        f"this project's limits ({_limits_text(limits)}):\n{listing}\n"
        "Simplify them, run the tests, commit, and push again.",
        file=sys.stderr,
    )
    return 2


def main() -> int:
    payload = json.load(sys.stdin)
    subcommands = _git_subcommands((payload.get("tool_input") or {}).get("command") or "")
    event = payload.get("hook_event_name")
    if not ({"commit", "push"} & subcommands):
        return 0
    cwd = payload.get("cwd") or str(ROOT)
    limits = json.loads((ROOT / ".claude" / "complexity.json").read_text())
    if event == "PreToolUse" and "push" in subcommands:
        if "commit" in subcommands:
            print("Run git commit and git push as separate commands, so the complexity check can "
                  "run on the commit before the push.", file=sys.stderr)
            return 2
        return _before_push(cwd, limits)
    if event == "PostToolUse" and "commit" in subcommands:
        return _after_commit(cwd, limits)
    return 0


if __name__ == "__main__":
    sys.exit(main())

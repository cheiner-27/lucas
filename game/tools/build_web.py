#!/usr/bin/env python3
"""Export the Web build and pack it for static hosting.

    python3 tools/build_web.py --godot /path/to/godot

Runs the "Web" export preset into ../build/web, then gzips the 40 MB engine
binary (index.wasm) to about 10 MB. The custom shell (web/shell.html) streams
it back through DecompressionStream, so no server setup is needed. Any part
over --part-mib is split, for hosts that cap file size.

Needs the Godot 4.7 web export templates (nothreads variant) installed.
"""

import argparse
import gzip
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
MARKER = "{} /*PACKED*/"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"), help="Godot 4.7 binary")
    ap.add_argument("--out", default=os.path.join(PROJECT, "..", "build", "web"), help="output folder")
    ap.add_argument("--part-mib", type=float, default=30.0, help="largest file to write, in MiB")
    ap.add_argument("--skip-export", action="store_true", help="only pack an existing export")
    args = ap.parse_args()
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    html = os.path.join(out, "index.html")

    if not args.skip_export:
        cmd = [args.godot, "--headless", "--path", PROJECT, "--export-release", "Web", html]
        print("exporting:", " ".join(cmd))
        if subprocess.run(cmd).returncode != 0:
            print("export failed", file=sys.stderr)
            return 1

    wasm = os.path.join(out, "index.wasm")
    if not os.path.exists(wasm):
        print("no index.wasm in", out, file=sys.stderr)
        return 1
    with open(wasm, "rb") as f:
        raw = f.read()
    packed = gzip.compress(raw, compresslevel=9, mtime=0)
    limit = int(args.part_mib * 1024 * 1024)
    for name in os.listdir(out):
        if name.startswith("index.wasm.gz"):
            os.remove(os.path.join(out, name))
    if len(packed) <= limit:
        parts = ["index.wasm.gz"]
        chunks = [packed]
    else:
        chunks = [packed[i:i + limit] for i in range(0, len(packed), limit)]
        parts = ["index.wasm.gz.%d" % i for i in range(len(chunks))]
    for name, chunk in zip(parts, chunks):
        with open(os.path.join(out, name), "wb") as f:
            f.write(chunk)
    os.remove(wasm)

    with open(html, encoding="utf-8") as f:
        page = f.read()
    if MARKER not in page:
        print("index.html has no %s marker; was it exported with web/shell.html?" % MARKER, file=sys.stderr)
        return 1
    page = page.replace(MARKER, json.dumps({"index.wasm": parts}))
    with open(html, "w", encoding="utf-8") as f:
        f.write(page)

    # The custom shell draws its own loading screen, so the splash is unused.
    splash = os.path.join(out, "index.png")
    if os.path.exists(splash):
        os.remove(splash)
    print("index.wasm %.1f MB -> %s (%.1f MB)" % (len(raw) / 1e6, ", ".join(parts), len(packed) / 1e6))
    for name in sorted(os.listdir(out)):
        print("  %-34s %10d" % (name, os.path.getsize(os.path.join(out, name))))
    return 0


if __name__ == "__main__":
    sys.exit(main())

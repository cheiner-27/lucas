#!/usr/bin/env python3
"""Export the Windows build and zip it so someone can run it without Godot.

    python tools/build_windows.py --godot /path/to/godot

Runs the "Windows" export preset into ../build/windows: one .exe with the
game data inside. Then zips it with tools/windows_readme.txt (as
README.txt) into wizard-movement-prototype-windows-x86_64.zip.

Needs the Godot 4.7.2 Windows export template installed:
windows_release_x86_64.exe and version.txt from the official export
templates .tpz, in the editor's export_templates/4.7.2.stable folder
(%APPDATA%/Godot on Windows). The .exe keeps Godot's icon and details:
changing them needs rcedit, which the preset does not use.
"""

import argparse
import os
import subprocess
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
NAME = "wizard-movement-prototype"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"), help="Godot 4.7 binary")
    ap.add_argument("--out", default=os.path.join(PROJECT, "..", "build", "windows"), help="output folder")
    ap.add_argument("--skip-export", action="store_true", help="only zip an existing export")
    args = ap.parse_args()
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    exe = os.path.join(out, NAME + ".exe")

    if not args.skip_export:
        cmd = [args.godot, "--headless", "--path", PROJECT, "--export-release", "Windows", exe]
        print("exporting:", " ".join(cmd))
        if subprocess.run(cmd).returncode != 0:
            print("export failed", file=sys.stderr)
            return 1
    if not os.path.exists(exe):
        print("no export at", exe, file=sys.stderr)
        return 1

    with open(os.path.join(HERE, "windows_readme.txt"), "rb") as f:
        # CRLF, so it reads right in Notepad whatever git checked out.
        readme = f.read().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
    archive = os.path.join(out, NAME + "-windows-x86_64.zip")
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        z.write(exe, NAME + "/" + NAME + ".exe")
        z.writestr(NAME + "/README.txt", readme)
    print("%s.exe %.1f MB -> %s (%.1f MB)" % (
        NAME, os.path.getsize(exe) / 1e6, os.path.basename(archive), os.path.getsize(archive) / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())

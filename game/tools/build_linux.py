#!/usr/bin/env python3
"""Export the Linux build and pack it so someone can run it without Godot.

    python3 tools/build_linux.py --godot /path/to/godot

Runs the "Linux" export preset into ../build/linux: one x86_64 file with the
game data inside. Then packs it with tools/linux_readme.txt (as README.txt)
into wizard-movement-prototype-linux-x86_64.tar.xz. The archive marks the
game as executable, which a file copied off Windows would not be.

Needs the Godot 4.7.2 Linux export templates installed: linux_release.x86_64
and version.txt from the official export templates .tpz, in the editor's
export_templates/4.7.2.stable folder (%APPDATA%/Godot on Windows).
"""

import argparse
import io
import lzma
import os
import subprocess
import sys
import tarfile

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
NAME = "wizard-movement-prototype"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"), help="Godot 4.7 binary")
    ap.add_argument("--out", default=os.path.join(PROJECT, "..", "build", "linux"), help="output folder")
    ap.add_argument("--skip-export", action="store_true", help="only pack an existing export")
    args = ap.parse_args()
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    binary = os.path.join(out, NAME + ".x86_64")

    if not args.skip_export:
        cmd = [args.godot, "--headless", "--path", PROJECT, "--export-release", "Linux", binary]
        print("exporting:", " ".join(cmd))
        if subprocess.run(cmd).returncode != 0:
            print("export failed", file=sys.stderr)
            return 1
    if not os.path.exists(binary):
        print("no export at", binary, file=sys.stderr)
        return 1

    with open(os.path.join(HERE, "linux_readme.txt"), "rb") as f:
        readme = f.read().replace(b"\r\n", b"\n") # git may check it out with CRLF
    archive = os.path.join(out, NAME + "-linux-x86_64.tar.xz")
    mtime = int(os.path.getmtime(binary))
    with tarfile.open(archive, "w:xz", preset=9 | lzma.PRESET_EXTREME) as tar:
        folder = tarfile.TarInfo(NAME)
        folder.type = tarfile.DIRTYPE
        folder.mode = 0o755
        folder.mtime = mtime
        tar.addfile(folder)
        game = tar.gettarinfo(binary, NAME + "/" + NAME + ".x86_64")
        game.mode = 0o755
        game.uid = game.gid = 0
        game.uname = game.gname = ""
        with open(binary, "rb") as f:
            tar.addfile(game, f)
        info = tarfile.TarInfo(NAME + "/README.txt")
        info.size = len(readme)
        info.mode = 0o644
        info.mtime = mtime
        tar.addfile(info, io.BytesIO(readme))
    print("%s.x86_64 %.1f MB -> %s (%.1f MB)" % (
        NAME, os.path.getsize(binary) / 1e6, os.path.basename(archive), os.path.getsize(archive) / 1e6))
    return 0


if __name__ == "__main__":
    sys.exit(main())

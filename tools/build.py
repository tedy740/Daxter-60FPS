"""Build the ARK plugin. The reference package is never an output path."""

import argparse
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import sys

import payload

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build"
PRX = OUT / "Daxter60.prx"


def compile_plugin(sdk):
    src = ROOT / "src"
    flags = [
        "-G0", "-Wall", "-Wextra", "-Werror", "-Os", "-fno-pic", "-fno-builtin",
        "-fno-stack-protector", "-fno-common", "-D_PSP_FW_VERSION=660",
        "-I", sdk / "include", "-I", OUT, "-I", sdk.parent / "include",
    ]
    exports = OUT / "exports.c"
    with exports.open("wb") as file:
        subprocess.run(["psp-build-exports", "-b", src / "exports.exp"], stdout=file, check=True)

    objects = []
    for source in (src / "start.c", exports, src / "loader.c", src / "imports.S"):
        obj = OUT / (source.stem + ".o")
        subprocess.run(["psp-gcc", *flags, "-c", source, "-o", obj], check=True)
        objects.append(obj)

    elf = OUT / "Daxter60.elf"
    lib = sdk / "lib"
    subprocess.run([
        "psp-gcc", "-G0", "-nostdlib", "-Wl,-q,-T", lib / "linkfile.prx",
        "-Wl,-zmax-page-size=128", *objects, "-L", lib,
        "-lpspmodinfo", "-lpspkernel", "-lgcc", "-o", elf,
    ], check=True)
    subprocess.run(["psp-fixup-imports", elf], check=True)
    subprocess.run(["psp-prxgen", elf, PRX], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", action="store_true", help="check the existing build")
    args = parser.parse_args()
    if not args.verify:
        # Apple's system make strips DYLD_* when launching a recipe.
        if sys.platform == "darwin" and os.environ.get("PSP_HOST_LIBS"):
            os.environ["DYLD_LIBRARY_PATH"] = os.environ["PSP_HOST_LIBS"]
        sdk = Path(subprocess.check_output(["psp-config", "--pspsdk-path"], text=True).strip())
        if OUT.is_symlink():
            raise ValueError("Expected a local build directory")
        OUT.mkdir(exist_ok=True)
        game = os.environ.get("GAME")
        print("Input:", "local game modules" if game else "reference patch data")
        payload.build(ROOT, OUT, game, os.environ.get("GAME_US"))
        compile_plugin(sdk)
    digest = sha256(PRX.read_bytes()).hexdigest()
    print(f"{digest}  build/Daxter60.prx")
    if args.verify:
        if digest != payload.RELEASE:
            raise ValueError("The output differs from 0.99Full Universal")
        print("Verified against 0.99Full Universal.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Build failed: {error}") from error

"""Cross-compile the display and interpolation code for the low 32 KiB."""

import os
from subprocess import check_output, run


def build(root, out):
    src = root / "src"
    zig = os.environ.get("ZIG", "zig")
    version = check_output([zig, "version"], text=True).strip()
    if version != "0.14.1":
        raise ValueError(f"Expected Zig 0.14.1, got {version}")

    objects = []
    flags = [
        "-target", "mipsel-freestanding-none", "-march=mips2", "-fno-pic",
        "-msingle-float", "-ffreestanding", "-fomit-frame-pointer", "-fno-math-errno",
        "-fno-stack-protector", "-nostdlib", "-Os", "-g0", "-Wall", "-Wextra",
        "-Werror", "-fno-unroll-loops", "-DPATCH_HI=0x09ff", "-DPATCH_BASE=0x09ff0000",
    ]
    for name in (
        "render/render.c", "render/mount.c", "render/hooks.S", "render/lights.S",
        "render/submit.S", "render/vertices.S", "display/frame.S", "display/recovery.S",
        "display/queue.S", "display/present.S",
    ):
        source = src / name
        obj = out / (source.stem + ".o")
        extra = ["-modd-spreg"] if source.suffix == ".S" else []
        if source.name == "mount.c":
            extra = ["-ffunction-sections"]
        run([zig, "cc", *flags, *extra, "-c", source, "-o", obj], check=True)
        objects.append(obj)

    elf = out / "renderer.elf"
    run([zig, "ld.lld", "-m", "elf32ltsmip", "-T", src / "arena.ld",
         "--defsym=arena=0x09ff0000", "-o", elf, *objects], check=True)
    raw = out / "renderer.bin"
    run(["psp-objcopy", "-O", "binary", elf, raw], check=True)
    data = raw.read_bytes()
    if len(data) > 0x8000:
        raise ValueError("Renderer exceeds its 32 KiB reservation")
    return data.ljust(0x8000, b"\0")

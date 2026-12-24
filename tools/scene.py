"""Compile the scene hooks at arena offsets 0x8000 through 0xefff."""

from hashlib import sha256
from struct import pack, unpack
from subprocess import check_output, run


BASE = 0x09FF0000
MIN_DMA = 4096
REDIRECT = 0x8600
GROUP_SCAN = 0x8400
VISIBILITY = 0xA000
CLEAR_DATA = 0xB440


def text_section(obj):
    """No linker runs after this point. Reject any unresolved addresses."""
    if b"R_MIPS" in check_output(["psp-objdump", "-r", "-j", ".text", obj]):
        raise ValueError(f"{obj.name} has unresolved relocations")
    raw = obj.with_suffix(".bin")
    run(["psp-objcopy", "-O", "binary", "-j", ".text", obj, raw], check=True)
    return raw.read_bytes()


def compile_redirect(src, out):
    obj = out / "redirect.o"
    run([
        "psp-gcc", "-G0", "-Os", "-Wall", "-Wextra", "-Werror",
        "-ffreestanding", "-fno-pic", "-mno-abicalls", "-fno-stack-protector",
        "-fno-common", "-msoft-float", "-fno-builtin", "-fno-jump-tables",
        f"-DMIN_DMA={MIN_DMA}u", "-c", src / "redirect.c", "-o", obj,
    ], check=True)
    code = bytearray(text_section(obj))

    # Offsets and registers depend on the exact PSP GCC instruction schedule.
    # Skip both counter updates, preserving v1 in the branch delay slot.
    digest = sha256(code).hexdigest()
    if digest != "aa9b9a5e23920f860ace2cee720d04e5886413bebc945573ea46d8bb1536a91f":
        raise ValueError(f"Unrecognized redirect.c machine code ({digest}). Check PSP GCC.")
    code[0x6F8:0x718] = pack("<II24x", 0x1000FFD1, 0x02A01825)  # b +640 / move v1,s5
    return code


def normal_table():
    """Index by the raw byte. The expansion hook checks all entries on the PSP."""
    scale, = unpack("<f", pack("<I", 0x3C010204))
    return pack("<256f", *(((x ^ 128) - 128) * scale for x in range(256)))


def clear_list():
    """Clear in 16-pixel strips. Preserve the final strip and GE register state."""
    commands = pack(
        "<8I32x", 0x12800100, 0x10090000, 0x01000000 | ((BASE + CLEAR_DATA) & 0xFFFFFF),
        0x0406003C, 0x10040000, 0x01160E28, 0x0404003E, 0x0B000000,
    )
    vertices = b"".join(pack("<6H", x, 0, 65535, x + 16, 256, 65535) for x in range(0, 480, 16))
    return commands + vertices


def build(root, out):
    src = root / "src" / "scene"
    out = out / "scene"
    out.mkdir(parents=True, exist_ok=True)
    area = bytearray(0x7000)

    def assemble(name, **symbols):
        obj = out / (name + ".o")
        args = ["psp-as", "-march=allegrex"]
        for key, value in symbols.items():
            args.extend(["--defsym", f"{key}={value}"])
        run([*args, "-o", obj, src / (name + ".S")], check=True)
        return text_section(obj)

    def place(start, end, code):
        if not (0x8000 <= start < end <= 0xF000 and 0 < len(code) <= end - start) or len(code) % 4:
            raise ValueError(f"Invalid scene code size {len(code)} at +0x{start:04x}")
        area[start - 0x8000 : start - 0x8000 + len(code)] = code

    hi = BASE >> 16
    place(0x8000, GROUP_SCAN, assemble("normal_cache", PATCH_HI=hi))
    place(GROUP_SCAN, REDIRECT, assemble("groups", ARENA_HI=hi, SCENE=BASE + VISIBILITY))
    place(REDIRECT, 0x9000, compile_redirect(src, out))
    place(0x9000, 0x9200, assemble("strips"))
    place(0x9200, 0x9BFC, assemble("expand", PATCH_HI=hi))
    place(0x9C00, VISIBILITY, normal_table())

    # +a400..+abff is the per-list record buffer. The guard follows at +ac00.
    visibility = assemble("visibility", GROUP_SCAN=BASE + GROUP_SCAN)
    if len(visibility) != 0xC40 or any(visibility[0x400:0xC00]):
        raise ValueError("The sphere hook overlaps the GE record buffer")
    place(VISIBILITY, 0xB000, visibility)
    place(0xB000, 0xB400, assemble("clear", PATCH_HI=hi, CALL_HI=0x0A00 | (hi & 255)))
    place(0xB400, 0xB600, clear_list())
    place(0xB600, 0xB800, assemble("morph"))
    place(0xB800, 0xB900, assemble("collision"))
    place(0xB900, 0xC000, assemble("record", ARENA_HI=hi, TARGET=BASE + REDIRECT, MIN_DMA=MIN_DMA))
    # +c000..+e7ff is a zero-initialized normal cache.
    return bytes(area)

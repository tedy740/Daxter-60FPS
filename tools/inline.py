"""Assemble the in-place changes for Daxter UCES00044 v1.00."""

from pathlib import Path
from struct import iter_unpack, unpack_from
import subprocess
from tempfile import TemporaryDirectory


TEXT = 0x08804000
TEXT_END = 0x08B32B1C

# These operations move to a new address. The caller fills each .space
# from the unmodified module before writing any replacements.
# Each entry is (destination PC, source PC, byte count).
COPIES = (
    (0x08845EFC, 0x08845110, 40),  # Scale and truncate the normal
    (0x08846100, 0x08846150, 36),  # Select the bone palette buffer
    (0x08847C04, 0x08847C1C, 32),  # First pair of clipping planes
    (0x08847C28, 0x08847C48, 20),  # Third clipping plane
    (0x08847C58, 0x08847C88, 36),  # Final plane and return
    (0x08A8BD68, 0x08A8BD88, 28),  # Projection setup
    (0x08A8BD94, 0x08A8BDA4, 20),  # Projection coefficients
    (0x08A8BE18, 0x08A8BE48, 40),  # Camera-relative position
)


def replacements(root, out):
    """Return {runtime address: replacement instruction} in address order."""
    src = Path(root).resolve() / "patches"
    Path(out).mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out) as work:
        obj = Path(work).resolve() / "inline.o"
        subprocess.run(["psp-as", "-march=allegrex", "--fatal-warnings",
                        "-o", obj, "inline.S"], cwd=src, check=True)
        if b"R_MIPS" in subprocess.check_output(["psp-objdump", "-r", obj]):
            raise ValueError("Unresolved relocation in inline patches")

        def section(name):
            path = Path(work) / name
            subprocess.run(["psp-objcopy", "-O", "binary", "-j", "." + name, obj, path],
                           check=True)
            return path.read_bytes()

        code = section("text")
        spans = section("spans")

    if not spans or len(spans) % 8 or len(code) > TEXT_END - TEXT:
        raise ValueError("Invalid inline patch sections")

    edits = {}
    end = 0
    for start, size in iter_unpack("<II", spans):
        if start < end or not size or (start | size) % 4 or start + size > len(code):
            raise ValueError(f"Invalid inline patch at 0x{TEXT + start:08x}")
        end = start + size
        for offset in range(start, end, 4):
            edits[TEXT + offset] = unpack_from("<I", code, offset)[0]
    for dest, _, length in COPIES:
        if any(edits.get(pc) != 0 for pc in range(dest, dest + length, 4)):
            raise ValueError(f"Incorrect copy placeholder at 0x{dest:08x}")
    return edits

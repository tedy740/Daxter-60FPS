"""Pack the arena and the reversible edits for both 1.00 disc versions."""

from hashlib import sha256
from pathlib import Path
from struct import iter_unpack, pack, pack_into, unpack_from
from zlib import crc32

import inline
import renderer
import scene
import usa
from regions import REGIONS


SIZE = 0xF000
RELEASE = "8b1628da622444a63058df4e181b86dc7956e3e2ee0cf121797c2d21fcb160bc"

# These blocks continue game operations in the hook. Source, size and
# destination are fixed, but no original instruction bytes are stored here.
# Each tuple gives the destination offset, original address and byte count.
ARENA_COPIES = (
    (0x81E0, 0x08845110, 40),
    (0x9000, 0x08847CB4, 96),
    (0x9078, 0x08847B8C, 60),
    (0x90F4, 0x08847C20, 28),
    (0x9114, 0x08847C48, 20),
    (0x912C, 0x08847C68, 20),
)


def fill(arena, read):
    for offset, pc, length in ARENA_COPIES:
        block = read(offset, pc, length)
        if len(block) != length or any(arena[offset:offset + length]):
            raise ValueError(f"Invalid relocation at arena +0x{offset:x}")
        arena[offset:offset + length] = block


def from_game(path, arena, edits, *, us=False):
    """Derive masks from one matching, unmodified module."""
    regions = usa.US_REGIONS if us else REGIONS
    end = usa.TEXT_END if us else inline.TEXT_END
    disc = "UCUS98618" if us else "UCES00044"
    with path.open("rb") as f:
        text = f.read(end - inline.TEXT)
    if len(text) != end - inline.TEXT:
        raise ValueError(f"Short {disc} dump. See BUILD.md for the required address range.")

    def read(pc, length):
        offset = pc - inline.TEXT
        return text[offset:offset + length]

    def source(pc, length):
        return read(usa.address(pc) if us else pc, length)

    for pc, length, original in regions:
        if crc32(read(pc, length)) != original:
            raise ValueError(f"Expected clean {disc} 1.00 code at 0x{pc:08x}")

    spans = ARENA_COPIES + inline.COPIES
    digest = sha256(b"".join(source(pc, length) for _, pc, length in spans)).hexdigest()
    expected = ("98f2a94746266a7f9882822c9534de32f0427736cb8135e828cfdf34dab5a784" if us else
                "1c4c8476aac7ecbae7e83afd1cd7362db6f22b3768a446a0bc19702920d0a039")
    if digest != expected:
        raise ValueError(f"Unexpected displaced instructions for {disc}")

    fill(arena, lambda _, pc, n: source(pc, n))
    words = usa.replacements(edits) if us else edits.copy()
    for dest, pc, length in inline.COPIES:
        target = usa.address(dest) if us else dest
        block = source(pc, length)
        for i in range(0, length, 4):
            words[target + i] = unpack_from("<I", block, i)[0]
    return {pc: new ^ unpack_from("<I", text, pc - inline.TEXT)[0]
            for pc, new in words.items()}


def from_release(path, arena, edits):
    """Recover the two input-dependent tables from the verified reference file."""
    if not path.is_file():
        raise ValueError("Provide both local modules or the reference PRX. See BUILD.md.")
    prx = path.read_bytes()
    if sha256(prx).hexdigest() != RELEASE:
        raise ValueError("Expected the universal 0.99Full reference PRX")

    assembled = b"".join(pack("<II", *row) for row in sorted(edits.items()))
    if sha256(assembled).hexdigest() != "d9d809a8ba1bcdabc6dfb08864cce27fa20a08f333f5eb4e62ee91ee0c1e7132":
        raise ValueError("In-place assembly changed. Rebuild with both module dumps.")

    # Only the reference PRX above has this section layout.
    image = memoryview(prx)[0x60:]

    def table(start, expected):
        masks = dict(iter_unpack("<II", image[start:start + 8 * len(expected)]))
        if masks.keys() != expected.keys():
            raise ValueError("Reference delta addresses differ")
        return masks

    def read(offset, _, length):
        for start, size, source in iter_unpack("<III", image[0x7310:0x7424]):
            if start <= offset and offset + length <= start + size:
                pos = 0x850 + source + offset - start
                return image[pos:pos + length]
        raise ValueError(f"Missing original instructions for +0x{offset:x}")

    fill(arena, read)
    return table(0x8FB4, edits), table(0x7824, usa.replacements(edits))


def guards(masks, regions=REGIONS, limit=inline.TEXT_END):
    """CRC32 is affine for equal lengths. Compute each patched CRC from its XOR."""
    left = masks.copy()
    rows = []
    end = inline.TEXT
    for pc, length, original in regions:
        if pc < end or length < 4 or (pc | length) % 4 or pc + length > limit:
            raise ValueError(f"Invalid range at 0x{pc:08x}")
        end = pc + length
        delta = bytearray(length)
        for pos in range(pc, end, 4):
            if pos in left:
                pack_into("<I", delta, pos - pc, left.pop(pos))
        patched = original ^ crc32(delta) ^ crc32(bytes(length))
        rows.append((pc, length, original, patched))
    if left:
        raise ValueError("Unaligned or unguarded game edit")
    return rows


def compress(arena):
    """Pack adjacent, nonempty cache lines into a single copy operation."""
    if len(arena) != SIZE:
        raise ValueError("Unexpected arena size")
    segments = []
    stream = bytearray()
    for offset in range(0, SIZE, 64):
        block = arena[offset:offset + 64]
        if not any(block):
            continue
        if segments and sum(segments[-1][:2]) == offset:
            segments[-1][1] += 64
        else:
            segments.append([offset, 64, len(stream)])
        stream.extend(block)
    return segments, stream


def header(arena, masks, arena_us, masks_us, relocations):
    segments, stream = compress(arena)
    lines = [f"#define V_SIZE 0x{SIZE:x}u", f"#define V_CRC 0x{crc32(arena):08x}u",
             f"#define V_CRC_US 0x{crc32(arena_us):08x}u"]
    tables = (
        ("Range", "ranges", guards(masks)),
        ("Edit", "delta", sorted(masks.items())),
        ("Range", "ranges_us", guards(masks_us, usa.US_REGIONS, usa.TEXT_END)),
        ("Edit", "delta_us", sorted(masks_us.items())),
        ("Edit", "arena_us", sorted(relocations.items())),
        ("Segment", "segments", segments),
    )
    for kind, name, rows in tables:
        lines.append(f"static const {kind} {name}[] = {{")
        for row in rows:
            lines.append("    {" + ", ".join(f"0x{x:08x}u" for x in row) + "},")
        lines.append("};")
    lines.append("static const unsigned stream[] = {")
    for pos in range(0, len(stream), 16):
        lines.append("    " + " ".join(f"0x{x:08x}u," for x in unpack_from("<4I", stream, pos)))
    lines.append("};")
    return "\n".join(lines) + "\n"


def build(root, out, game=None, game_us=None):
    if bool(game) != bool(game_us):
        raise ValueError("Set both GAME (Europe) and GAME_US (USA), or neither.")
    edits = inline.replacements(root, out)
    arena = bytearray(renderer.build(root, out) + scene.build(root, out))
    if game:
        check = arena.copy()
        masks = from_game(Path(game), arena, edits)
        masks_us = from_game(Path(game_us), check, edits, us=True)
        if check != arena:
            raise ValueError("The displaced arena instructions must match across regions")
    else:
        masks, masks_us = from_release(root / "Daxter60/Daxter60.prx", arena, edits)
    arena_us, changes = usa.relocate(arena)
    content = header(arena, masks, arena_us, masks_us, changes)
    (out / "payload-v.h").write_text(content, encoding="ascii")
    (out / "arena.bin").write_bytes(arena)
    (out / "arena-us.bin").write_bytes(arena_us)
    print(f"EU and USA, {len(masks)} edits and {len(REGIONS)} checks per region, "
          f"{len(arena)} arena bytes")

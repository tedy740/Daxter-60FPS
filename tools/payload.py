"""Pack the arena and the reversible edits for UCES00044 v1.00."""

from hashlib import sha256
from pathlib import Path
from struct import iter_unpack, pack, pack_into, unpack_from
from zlib import crc32

import inline
import renderer
import scene
from regions import REGIONS


SIZE = 0xF000
RELEASE = "2a4c633e73b940ce04fb60e19a47ca6618c0e58dd54abb75d225a4c8b3abd411"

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


def from_game(path, arena, edits):
    """Derive every mask from the unmodified module. Never write to the input."""
    with path.open("rb") as f:
        text = f.read(inline.TEXT_END - inline.TEXT)
    if len(text) != inline.TEXT_END - inline.TEXT:
        raise ValueError("Short module dump. See BUILD.md for the required address range.")

    def read(pc, length):
        offset = pc - inline.TEXT
        return text[offset:offset + length]

    for pc, length, original in REGIONS:
        if crc32(read(pc, length)) != original:
            raise ValueError(f"Expected clean UCES00044 1.00 code at 0x{pc:08x}")

    # Check the exact source data for each displaced instruction block.
    spans = ARENA_COPIES + inline.COPIES
    digest = sha256(b"".join(read(pc, length) for _, pc, length in spans)).hexdigest()
    if digest != "1c4c8476aac7ecbae7e83afd1cd7362db6f22b3768a446a0bc19702920d0a039":
        raise ValueError("The displaced instructions differ from UCES00044 1.00")

    fill(arena, lambda _, pc, n: read(pc, n))
    words = edits.copy()
    for dest, pc, length in inline.COPIES:
        for i in range(0, length, 4):
            words[dest + i] = unpack_from("<I", text, pc + i - inline.TEXT)[0]
    return {pc: new ^ unpack_from("<I", text, pc - inline.TEXT)[0]
            for pc, new in words.items()}


def from_release(path, arena, edits):
    """Convenience build for contributors without a local module dump."""
    if not path.is_file():
        raise ValueError("Provide GAME=/path/to/dax.bin or the reference PRX. See BUILD.md.")
    prx = path.read_bytes()
    if sha256(prx).hexdigest() != RELEASE:
        raise ValueError("Expected the universal 0.99Full reference PRX")

    # These file offsets apply only to the exact PRX checked above. Reuse
    # the delta only if all in-place assembly still has its original meaning.
    assembled = b"".join(pack("<II", *row) for row in sorted(edits.items()))
    if sha256(assembled).hexdigest() != "d9d809a8ba1bcdabc6dfb08864cce27fa20a08f333f5eb4e62ee91ee0c1e7132":
        raise ValueError("In-place assembly changed. Rebuild with GAME=/path/to/dax.bin.")
    image = memoryview(prx)[0x60:]
    masks = dict(iter_unpack("<II", image[0x7304:0x8884]))
    if masks.keys() != edits.keys():
        raise ValueError("Reference delta addresses differ")

    def read(offset, _, length):
        for start, size, source in iter_unpack("<III", image[0x71F0:0x7304]):
            if start <= offset and offset + length <= start + size:
                pos = 0x730 + source + offset - start
                return image[pos:pos + length]
        raise ValueError(f"Missing original instructions for +0x{offset:x}")

    fill(arena, read)
    return masks


def guards(masks):
    """CRC32 is affine for equal lengths. Compute each patched CRC from its XOR."""
    left = masks.copy()
    rows = []
    end = inline.TEXT
    for pc, length, original in REGIONS:
        if pc < end or length < 4 or (pc | length) % 4 or pc + length > inline.TEXT_END:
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


def header(arena, masks):
    segments, stream = compress(arena)
    lines = [f"#define V_SIZE 0x{SIZE:x}u", f"#define V_CRC 0x{crc32(arena):08x}u"]
    tables = (("Range", "ranges", guards(masks)), ("Edit", "delta", sorted(masks.items())),
              ("Segment", "segments", segments))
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


def build(root, out, game=None):
    edits = inline.replacements(root, out)
    arena = bytearray(renderer.build(root, out) + scene.build(root, out))
    if game:
        masks = from_game(Path(game), arena, edits)
    else:
        masks = from_release(root / "Daxter60/Daxter60.prx", arena, edits)
    content = header(arena, masks)
    (out / "payload-v.h").write_text(content, encoding="ascii")
    (out / "arena.bin").write_bytes(arena)
    print(f"{len(masks)} edits, {len(REGIONS)} guarded ranges, {len(arena)} arena bytes")

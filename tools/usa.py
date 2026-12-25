"""Address mapping from UCES00044 to UCUS98618, both disc version 1.00.

The build relocates the compiled renderer before packing the PRX. The PSP
applies a sparse list of differences once, before enabling any game hook.
"""

from hashlib import sha256
from struct import pack_into, unpack_from

from regions import REGIONS


TEXT_END = 0x08B328D4

# Matching code spans in both modules, plus the pristine US CRC32.
# Addresses need separate entries even for spans that share a displacement.
SPANS = (
    (0x08807C6C, 0x08807C6C, 0x4B021E3D),  # Presentation callback
    (0x0882C674, 0x0882C644, 0x4549E0B4),  # Scene groups and frustum checks
    (0x0882EA64, 0x0882EA34, 0x715E4371),  # Visible groups
    (0x0883E884, 0x0883E854, 0x4E4C3F03),  # Light positions
    (0x08840A5C, 0x08840A2C, 0xB2A7810A),  # Record vertex transfers
    (0x08840EC0, 0x08840E90, 0x9C31ECF5),  # Command packets
    (0x08841144, 0x08841114, 0xAFCC05EF),  # World capture
    (0x0884150C, 0x088414DC, 0x0F8609F4),  # Matrix writes
    (0x08845020, 0x08844FF0, 0x0940DA99),  # Normal conversion
    (0x08845DD8, 0x08845DA8, 0x1E5CE4DF),  # Model geometry
    (0x088460A8, 0x08846078, 0x43348FCE),  # Skin capture
    (0x088460DC, 0x088460AC, 0x515EDB44),  # Bone palette
    (0x08847B88, 0x08847B58, 0x656A023D),  # Strip visibility
    (0x08848464, 0x08848434, 0xCCDE4977),  # Strip caller
    (0x0884B290, 0x0884B260, 0x1EB10BF8),  # Shadow caster
    (0x088500E0, 0x088500B0, 0xEA1197D6),  # Morphs
    (0x08854DD4, 0x08854DA4, 0x3E280728),  # Draw phase
    (0x08859090, 0x08859060, 0x407B0ED0),  # Logic timer
    (0x08863170, 0x08863140, 0xA5534954),  # Queue checks
    (0x08863270, 0x08863240, 0xCD74A6B8),  # Actor pass
    (0x08865C90, 0x08865C60, 0x704CFD0D),  # Display call
    (0x08866C28, 0x08866BF8, 0xAB3EC4B8),  # GE entry
    (0x08866D50, 0x08866D20, 0x1881E5FF),  # Frame presentation
    (0x08869CF8, 0x08869CC8, 0x668C736E),  # Camera capture
    (0x0886BBF0, 0x0886BBC0, 0x4202FFF7),  # List submission
    (0x0886F1B0, 0x0886F180, 0x30B61B9B),  # Frame state
    (0x0886F718, 0x0886F6E8, 0xF3B2466B),  # Clear call sites
    (0x0887B740, 0x0887B704, 0x4F676D46),  # Simulation step
    (0x08A1DA14, 0x08A1DB90, 0x05CCDE52),  # Collision filter
    (0x08A1E814, 0x08A1E990, 0xE22DE0C7),  # Collision handler A
    (0x08A1EBA8, 0x08A1ED24, 0x5CD548A0),  # Collision handler B
    (0x08A8BA58, 0x08A8B810, 0x459914DF),  # Draw commands
    (0x08B248E0, 0x08B24698, 0xD5FA8B25),  # Collision traversal
)

if [eu for eu, _, _ in SPANS] != [pc for pc, _, _ in REGIONS]:
    raise ValueError("Region span order differs")

US_REGIONS = tuple((us, length, crc) for (_, us, crc), (_, length, _) in zip(SPANS, REGIONS))

# Direct calls and continuation addresses outside the guarded spans.
OTHER_CODE = {
    0x0884125C: 0x0884122C,
    0x088437E4: 0x088437B4,
    0x088460B0: 0x08846080,
    0x0884B0E8: 0x0884B0B8,
    0x0884B1E0: 0x0884B1B0,
    0x08854DDC: 0x08854DAC,
    0x08854E50: 0x08854E20,
    0x08854E78: 0x08854E48,
    0x08859098: 0x08859068,
    0x0887B748: 0x0887B70C,
    0x08B32934: 0x08B326EC,  # GE list sync
    0x08B32974: 0x08B3272C,  # VBlank
    0x08B3297C: 0x08B32734,  # VCount
    0x08B32A44: 0x08B327FC,  # D-cache
    0x08B32B14: 0x08B328CC,  # System time
}


def address(pc):
    for (eu, size, _), (us, _, _) in zip(REGIONS, US_REGIONS):
        if eu <= pc < eu + size:
            return us + pc - eu
    if pc in OTHER_CODE:
        return OTHER_CODE[pc]
    raise ValueError(f"No US mapping for 0x{pc:08x}")


# Each row names a global by its EU address and lists the byte offsets of
# instructions using its low half. Some reuse the high half from a caller.
# A matching literal elsewhere in the program can have a different meaning.
GLOBALS = {
    0x08B44301: (0x2664,),
    0x08B44C78: (0xA004,),
    0x08B44E80: (0x2884, 0x7F7C, 0xB964),
    0x08B44FA0: (0x5310,),
    0x08B450F0: (0x8070,),
    0x08B45290: (0x28B4,),
    0x08B45380: (0x2724,),
    0x08B4538C: (0x2740, 0x275C),
    0x08B45390: (0x2760,),
    0x08B456F0: (0x8660,),
    0x08B456F4: (0x8670,),
    0x08B456F8: (0x867C,),
    0x08B456FC: (0x2674, 0x48A0, 0x8650),
    0x08B45708: (0x02DC, 0x2804, 0x49B8, 0x871C, 0xB01C, 0xB048),
    0x08B45718: (0x868C,),
    0x08B4571C: (0x86B8,),
    0x08B45720: (0x49A4, 0x86C8),
    0x08B45724: (0x86E0,),
    0x08B45728: (0x2510, 0x4990, 0x86F4),
    0x08B4572C: (0x8708,),
    0x08B45730: (0x23F8, 0x29FC, 0x499C),
    0x08B45738: (0x26D8,),
    0x08B457E8: (0xB008,),
    0x08B45800: (0x01A0, 0x48D8, 0x8644, 0xB004),
    0x08B45AD8: (0x4534,),
    0x08B45AE8: (0x0F14, 0x1DE0, 0x265C, 0x27A4, 0x2858, 0x2914, 0x48A8),
    0x08B45AF8: (0x4344, 0x43B0, 0x45A4),
    0x08BBF940: (0x1DE8, 0x2180, 0x2714, 0x2954, 0x4038),
    0x08BDBD08: (0x8410,),
    0x08BDF360: (0xA020,),
    0x08BDF7D8: (0x4FD0, 0x800C, 0x9204),
    0x08BDFE08: (0x915C, 0x917C),
    0x08BDFE40: (0x906C,),
    0x08BE20AC: (0x26A0,),
    0x08BE20C0: (0x2694,),
}

TYPES = {
    0x08B55A40: (0x65DC,),                  # Swarm
    0x08B55C00: (0x65E4,),                  # Swarm mesh
    0x08B55C80: (0x234C, 0x5D1C),          # Player mesh
    0x08B55CC8: (0x22DC, 0x5C4C, 0x7034),  # Actor
    0x08B567E0: (0x4C08,),                  # Camera
    0x08B578F0: (0x5C84,),                  # Player component
}

# These locations are EU game PCs, not offsets in the arena. The eight
# displaced blocks are filled separately using the matching US input.
INLINE_GLOBALS = {
    0x08B44C78: (0x0882EA68,),
    0x08B44E60: (0x08841558,),
    0x08B44E80: (
        0x08840FDC, 0x08841588, 0x088415D0, 0x08841614, 0x08841638,
        0x08A8BC54, 0x08A8BD20, 0x08A8BD58, 0x08A8BDD8, 0x08A8BE50,
        0x08A8BE74, 0x08A8BEA0, 0x08A8BF6C, 0x08A8BFC4, 0x08A8C05C, 0x08A8C0BC,
    ),
    0x08B450F0: (0x08845E84,),
    0x08BDF360: (0x0882EA74,),
    0x08BDF7D8: (0x08845E58,),
    0x08BDFE08: (0x08847D3C, 0x08847D5C),
}


def low(word, old, new):
    if (word & 0xFFFF) != (old & 0xFFFF) or old >> 16 != new >> 16:
        raise ValueError(f"Unexpected reference to 0x{old:08x}")
    return (word & 0xFFFF0000) | (new & 0xFFFF)


def jump(word):
    target = (word & 0x03FFFFFF) << 2
    if word >> 26 in (2, 3) and 0x08804000 <= target < 0x08C00000:
        return (word & 0xFC000000) | (address(target) >> 2)
    return word


def replacements(edits):
    words = {pc: jump(w) for pc, w in edits.items()}
    for ptr, sites in INLINE_GLOBALS.items():
        for pc in sites:
            words[pc] = low(words[pc], ptr, ptr - 0x280)
    # draw.S reconstructs the caller's return address.
    words[0x08A8BE14] = low(words[0x08A8BE14], 0x08A8BE48, 0x08A8BC00)
    return {address(pc): w for pc, w in words.items()}


def relocate(arena):
    """Produce the sparse XOR operations for the verified renderer layout."""
    if sha256(arena).hexdigest() != "01287d72967a9718d460a0e4846a21579fd505b1abac86d30de24e11e5e3bd2b":
        raise ValueError("Renderer layout changed. Check the US references before building.")
    result = bytearray(arena)

    def fix(offset, old, new):
        word, = unpack_from("<I", result, offset)
        pack_into("<I", result, offset, low(word, old, new))

    for table, shift in ((GLOBALS, 0x280), (TYPES, 0x288)):
        for ptr, sites in table.items():
            for offset in sites:
                fix(offset, ptr, ptr - shift)
    fix(0x482C, 0x08B32B14, 0x08B328CC)  # Clock called through t9
    fix(0x1ED0, 0x0886317C, 0x0886314C)  # Shadow queue return PC
    fix(0xB904, 0x0884324C, 0x0884321C)  # Vertex transfer return PC
    # The two clear callers differ at bit 7 in the US build. Keep their
    # counters in the same order as the EU build (mask 0x80, shift by 5).
    fix(0xB050, 0x10, 0x80)
    fix(0xB054, 0x4882, 0x4942)
    delta = {}
    for offset in range(0, len(arena), 4):
        old, = unpack_from("<I", arena, offset)
        new, = unpack_from("<I", result, offset)
        # Exclude floating-point tables and GE data from instruction decoding.
        if offset < 0x9C00 or 0xA000 <= offset < 0xB400 or 0xB600 <= offset < 0xC000:
            new = jump(new)
        if old != new:
            delta[offset] = old ^ new
            pack_into("<I", result, offset, new)
    return result, delta

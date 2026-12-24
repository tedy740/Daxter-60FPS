# Sparse Allegrex replacements for the European 1.00 executable.
# The assembler lays out labels at their runtime distances, so branches
# can cross code that the plugin leaves in place, including delay slots.
.set noreorder
.set noat
.text
.equ GAME, 0x08804000
.equ ARENA, 0x09ff0000
image:

# Emit only the named instruction spans. Bytes in the gaps created by
# .org are padding in the object file and never reach the patch table.
.macro patch pc
    .org \pc - GAME
    .set patch_start, .
.endm

.macro endpatch
    .set patch_end, .
    .pushsection .spans, "a", @progbits
    .word patch_start - image
    .word patch_end - patch_start
    .popsection
.endm

# A branch destination in an untouched part of the executable.
.macro resume name, pc
    .equ \name, image + (\pc - GAME)
.endm

.include "visibility.S"
.include "packets.S"
.include "vertices.S"
.include "strips.S"
.include "presentation.S"
.include "draw.S"

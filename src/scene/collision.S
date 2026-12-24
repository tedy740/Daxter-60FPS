# Fast mask checks at two verified collision call sites. In both original
# delay slots, a0 receives s1. Keep s1 live across the leaf test.
.set noreorder
.set noat
.text

# Preserve the first test's load order and condition. On a mask rejection
# neither the collision globals nor floating point state can have changed.
# Otherwise run the original scalar code with its original stack and result
# pointer. It does not write a2/a3, t4/t5, f20 or any saved GPR.
.macro filter reject
    lw      $a0,0x44($a3)
    lw      $t0,0x3c($a2)
    addiu   $a1,$sp,-256
    and     $a0,$a0,$t0
    bne     $a0,$zero,\reject
    move    $t5,$ra
    jal     0x08a1da28
    addiu   $sp,$sp,-288
    bne     $v0,$zero,1f
    move    $ra,$t5
    jr      $ra
    addiu   $sp,$sp,288
\reject:
    jr      $ra
    move    $v0,$zero
1:
.endm

# Type 20, from 08b24bbc. Offset = (id & 0xffff) * 64.
    andi    $t4,$a1,65535
    lw      $t0,0x88($a0)
    move    $a3,$a2
    sll     $a2,$t4,6
    addu    $a2,$t0,$a2
    filter  no20
    # Preserve the exact save area used by the stock function's epilogue.
    sw      $s2,268($sp)
    sw      $s4,276($sp)
    sw      $s3,272($sp)
    sw      $s1,264($sp)
    swc1    $f20,256($sp)
    sw      $s0,260($sp)
    sw      $ra,280($sp)
    move    $s2,$s1
    move    $s4,$t4
    move    $s3,$a2
    j       0x08a1e86c
    move    $s1,$a3

.org 0x80
# Type 21, from 08b24bd8. Offset = (id & 0xffff) * 76.
# Keep the integer-only shift/subtract sequence, including unchanged HI/LO.
    andi    $t4,$a1,65535
    lw      $t0,0xac($a0)
    move    $a3,$a2
    sll     $a2,$t4,4
    subu    $a1,$t4,$a2
    sll     $a1,$a1,2
    subu    $a2,$a2,$a1
    addu    $a2,$t0,$a2
    filter  no21
    sw      $s3,268($sp)
    sw      $s1,260($sp)
    sw      $s2,264($sp)
    sw      $s0,256($sp)
    sw      $s4,272($sp)
    sw      $ra,276($sp)
    move    $s3,$t4
    move    $s2,$a2
    j       0x08a1ec08
    move    $s0,$a3

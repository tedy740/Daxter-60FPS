# Accelerate packet writes in the object draw loop. The cached cursor
# is separate from the uncached GE list. Publish once per packet and
# before continuing into code that could consume the new cursor.
patch 0x08a8bc34
    lui     $t1, 0x100
    addiu   $t1, $t1, -1
    sw      $a3, 0($a2)
    and     $a1, $a1, $t1
    lw      $a3, 92($sp)
    or      $a1, $a1, $s7
    sw      $a1, 4($a2)
    addiu   $a2, $a2, 8
    sw      $a2, 0x4e80($s0)
    sll     $a0, $a0, 6
    addu    $a0, $a3, $a0
    lbu     $a2, 21($a0)
    lbu     $t0, 20($a0)
    sb      $a2, 68($sp)
    lbu     $s5, 22($a0)
    sb      $t0, 76($sp)
    b       group_end
    lw      $a1, 88($sp)
    .fill   3, 4, 0
group_end:
endpatch

# Update projection commands only on the matching flag. The branch-likely
# delay slot is the first word of the moved projection setup.
patch 0x08a8bd1c
    lw      $a1, 120($s2)
    lw      $a2, 0x4e80($s0)
    or      $a0, $a0, $s7
    sw      $a1, 0($a2)
    sw      $a0, 4($a2)
    lw      $a0, 52($s1)
    lui     $a1, 0x1300
    srl     $a3, $a0, 8
    or      $a3, $a3, $a1
    sw      $a3, 8($a2)
    andi    $a1, $a0, 255
    or      $a1, $a1, $s7
    sw      $a1, 12($a2)
    addiu   $a3, $a2, 12
    addiu   $a2, $a2, 16
    sw      $a2, 0x4e80($s0)
    lhu     $a0, 4($s1)
    andi    $a0, $a0, 8
    beql    $a0, $zero, xyz
    .space  28                      # Projection setup
    lui     $t0, 0x3e00
    addiu   $t0, $t0, 10
    lui     $t1, 0x3f00
    addiu   $a3, $a2, 8
    .space  20                      # Projection coefficients
    or      $a0, $a0, $t1
    mul.s   $f12, $f12, $f14
    mfc1    $a1, $f12
    sw      $t0, 0($a2)
    sw      $a0, 4($a2)
    addiu   $a0, $t0, 4
    sw      $a0, 8($a2)
    srl     $a1, $a1, 8
    or      $a1, $a1, $t1
    sw      $a1, 12($a2)
    sw      $s8, 16($a2)
    addiu   $a2, $a2, 20
    sw      $a2, 0x4e80($s0)
    swc1    $f30, 40($sp)
xyz:
    # Inline the XYZ load while preserving the original stack writes
    # and the return address observed by the rest of the draw loop.
    swc1    $f30, 44($sp)
    swc1    $f30, 48($sp)
    lw      $a0, 52($t4)
    lui     $ra, 0x08a8
    lw      $t0, 40($a0)
    lw      $t1, 44($a0)
    lw      $t2, 48($a0)
    sll     $t0, $t0, 8
    sll     $t1, $t1, 8
    sll     $t2, $t2, 8
    sw      $t0, 40($sp)
    sw      $t1, 44($sp)
    sw      $t2, 48($sp)
    ori     $ra, $ra, 0xbe48
    .space  40                      # Camera-relative position
    addiu   $a2, $a3, 4
    mfc1    $a1, $f12
    srl     $a1, $a1, 8
    or      $a1, $a1, $s4
    sw      $a2, 0x4e80($s0)
    sw      $a1, 0($a3)
    lwc1    $f14, 44($sp)
    lwc1    $f13, 4($a0)
    sub.s   $f12, $f14, $f13
    addiu   $a2, $a3, 8
    mfc1    $a1, $f12
    srl     $a1, $a1, 8
    or      $a1, $a1, $s4
    sw      $a2, 0x4e80($s0)
    sw      $a1, 4($a3)
    move    $a3, $a2
    lwc1    $f14, 48($sp)
    lwc1    $f13, 8($a0)
    sub.s   $f12, $f14, $f13
    move    $a1, $a3
    mfc1    $a0, $f12
    srl     $a0, $a0, 8
    or      $a0, $a0, $s4
    addiu   $a2, $a3, 4
    sw      $a2, 0x4e80($s0)
    sw      $a0, 0($a1)
    b       changed_end
    lw      $a0, 40($s3)
    .fill   12, 4, 0
changed_end:
endpatch

# Alpha state
patch 0x08a8bf34
    sw      $s8, 0($a0)
    lui     $a3, 0x2100
    addiu   $a3, $a3, 1
    sw      $a3, 4($a0)
    lui     $a3, 0xdbff
    addiu   $a3, $a3, 6
    sw      $a3, 8($a0)
    lui     $t0, 0x5d00
    or      $a2, $a2, $t0
    sw      $a2, 12($a0)
    addiu   $a1, $a0, 12
    move    $a0, $a2
    addiu   $a2, $a1, 4
    b       alpha_end
    sw      $a2, 0x4e80($s0)
    .fill   5, 4, 0
alpha_end:
endpatch

# Lighting state
patch 0x08a8bf94
    lui     $a2, 0x1900
    sw      $a1, 0($a0)
    sw      $a2, 4($a0)
    lui     $a1, 0x1a00
    lui     $a2, 0x1b00
    sw      $a1, 8($a0)
    sw      $a2, 12($a0)
    lui     $a1, 0x5c7f
    addiu   $a1, $a1, 0x7f7f
    sw      $a1, 16($a0)
    addiu   $a2, $a0, 20
    addiu   $a0, $a0, 16
    sw      $a2, 0x4e80($s0)
    b       lights_end
    lw      $a1, 60($t4)
    .fill   10, 4, 0
lights_end:
endpatch

# Restore the selected flags and advance the object index.
patch 0x08a8c05c
    lw      $a1, 0x4e80($s0)
    andi    $a2, $a0, 1
    bnel    $a2, $zero, test_bit2
    lw      $a0, 132($s2)
endpatch
patch 0x08a8c070
    sw      $a2, 0($a1)
    addiu   $a1, $a1, 4
    lw      $a0, 132($s2)
test_bit2:
    andi    $a2, $a0, 2
    bnel    $a2, $zero, always
    lui     $a2, 0x5d00
    lui     $a2, 0x2100
    sw      $a2, 0($a1)
    addiu   $a1, $a1, 4
    lui     $a2, 0x5d00
always:
    addiu   $a2, $a2, 255
    sw      $a2, 0($a1)
    addiu   $a0, $a1, 4
    lui     $a1, 0xdc00
    addiu   $a1, $a1, -32762
    sw      $a1, 0($a0)
    addiu   $a2, $a0, 4
    addiu   $t7, $t7, 1
    b       restore_end
    sw      $a2, 0x4e80($s0)
    .fill   4, 4, 0
restore_end:
endpatch

# The two collision types use different record sizes. Preserve each
# caller's argument setup in its original delay slot.
patch 0x08b24bbc
    jal     ARENA + 0xb800          # Type 20, 64-byte records
endpatch
patch 0x08b24bd8
    jal     ARENA + 0xb880          # Type 21, 76-byte records
endpatch

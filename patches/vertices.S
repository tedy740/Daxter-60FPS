# Track the normal as a byte offset within 24-byte vertices. Preserve
# both reads of the source pointer, including the read after XYZ stores.
patch 0x08845070
    b       position
    addiu   $s0, $zero, -12
endpatch
patch 0x0884509c
position:
    lw      $v0, 0($t0)
    addiu   $s0, $s0, 24
    addu    $v0, $v0, $t2
    lw      $v0, 0($v0)
    lw      $t5, 4($a2)
    addu    $v0, $a3, $v0
    addu    $t4, $t5, $s0
    lwc1    $f14, -12($t4)
    lwc1    $f15, -8($t4)
    lwc1    $f16, -4($t4)
    swc1    $f14, 8($v0)
    swc1    $f15, 12($v0)
    swc1    $f16, 16($v0)
    lw      $t5, 4($a2)
    addiu   $t6, $v0, 8
    addu    $v1, $t5, $s0
endpatch
patch 0x08845148
    bnez    $v1, position
endpatch

# Expand the source mesh. The dispatch below is a separate
# function reached from the normal cache when the full loop is needed.
patch 0x08845e4c
    j       ARENA + 0x9200
    nop
endpatch

# The player mesh has 635 vertices starting at index 4755. Restrict
# the specialized path to this exact actor, slice and output layout.
patch 0x08845e54
    lui     $t0, 0x08be
    lw      $t1, -2088($t0)
    bne     $s0, $t1, general_mesh
    addiu   $t0, $a1, -4755
    bnez    $t0, general_mesh
    addiu   $t0, $a2, -635
    bnez    $t0, general_mesh
    lw      $t3, 0xe4($a0)
    lw      $v0, 0xa8($t3)
    bnez    $v0, general_mesh
    lw      $a3, 0x14($t3)
    lui     $t0, 0x08b4
    lw      $t0, 0x50f0($t0)
    lw      $t1, 0x98($t3)
    lw      $t0, 4($t0)
    sll     $t2, $a1, 2
    addu    $t1, $t1, $t2
    lui     $t4, 0x3f80
    mtc1    $t4, $f13
    lui     $t4, 0x42fe
    mtc1    $t4, $f12
blended_vertex:
    # Read all six words from the current, already blended vertex.
    # Keep the original three float products, two ordered sums,
    # reciprocal square root, two scales and truncation per component.
    lw      $t2, 0($t1)
    lwc1    $f16, 12($t0)
    lwc1    $f15, 16($t0)
    mul.s   $f14, $f16, $f16
    lwc1    $f17, 20($t0)
    mul.s   $f18, $f15, $f15
    mul.s   $f19, $f17, $f17
    add.s   $f14, $f14, $f18
    addu    $t2, $a3, $t2
    add.s   $f14, $f14, $f19
    lw      $t4, 0($t0)
    sqrt.s  $f14, $f14
    lw      $t5, 4($t0)
    lw      $t6, 8($t0)
    div.s   $f14, $f13, $f14
    sw      $t4, 8($t2)
    sw      $t5, 12($t2)
    sw      $t6, 16($t2)
    addiu   $t1, $t1, 4
    addiu   $t0, $t0, 24
    addiu   $a2, $a2, -1
    .space  40                 # Normal scaling and integer conversion
    sb      $t4, 4($t2)
    mfc1    $t4, $f19
    sb      $t4, 5($t2)
    mfc1    $t4, $f0
    bnez    $a2, blended_vertex
    sb      $t4, 6($t2)
    jr      $ra
    nop
general_mesh:
    j       0x08845020
    nop
endpatch

patch 0x0884602c
    jal     ARENA + 0x8000     # Check the per-vertex normal cache
endpatch
patch 0x088460a8
    j       ARENA + 0x29c0
    nop
endpatch

# Pack twelve floats into a 64-byte GE bone slot. Little-endian lwr at
# byte one keeps the tag in the high byte. The continuation consumes
# the final word in a0 and untagged scratch values in the other registers.
.macro bone_pair offset, left, right
    lwr     $a1, (65 + \offset)($sp)
    lwr     $a0, (69 + \offset)($sp)
    ext     \left, $a1, 0, 24
    ext     \right, $a0, 0, 24
    sw      $a1, \offset($t8)
    sw      $a0, (4 + \offset)($t8)
.endm

resume palette_store, 0x0884621c
patch 0x08846100
    .space  36                 # Select the current buffer and slot
    sll     $t9, $t9, 6
    addu    $t8, $t8, $t9
    lwc1    $f12, 96($sp)
    lwc1    $f13, 100($sp)
    lwc1    $f14, 104($sp)
    lwc1    $f15, 108($sp)
    or      $a1, $s6, $zero
    or      $a0, $s6, $zero
    lwr     $a1, 65($sp)
    lwr     $a0, 69($sp)
    sw      $a1, 0($t8)
    sw      $a0, 4($t8)
    bone_pair 8, $a2, $a3
    bone_pair 16, $t0, $t1
    bone_pair 24, $t2, $t3
    bone_pair 32, $v0, $v1
    lwr     $a1, 105($sp)
    lwr     $a0, 109($sp)
    ext     $t4, $a1, 0, 24
    ext     $t6, $a0, 0, 24
    b       palette_store
    sw      $a1, 40($t8)
endpatch

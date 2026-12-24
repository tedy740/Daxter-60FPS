# Child visibility uses an MSB-first bitset. Shift the selected bit
# into the sign position. On Allegrex a variable shift uses five bits.
resume child_unmasked, 0x0882c75c
resume child_visible,  0x0882c760
resume child_next,     0x0882c910
patch 0x0882c710
    beqz    $a2, child_unmasked
    srl     $s5, $s5, 4
    lw      $a3, 0($a2)
    beqz    $a3, child_unmasked
    srl     $a3, $a0, 5
    sll     $a3, $a3, 2
    addu    $a2, $a2, $a3
    lw      $a2, 0($a2)
    sllv    $a0, $a2, $a0
    bltz    $a0, child_visible
    lw      $a0, 20($sp)
    b       child_next
    addiu   $s4, $s4, 1
endpatch

patch 0x0882c76c
    jal     ARENA + 0xa000          # Child sphere
endpatch

# Count leading zeroes to skip invisible groups. Never advance past
# the current word or group interval. A callback can change the mask.
resume group_next, 0x0882cac4
patch 0x0882ca50
    beqz    $a1, group_test
    addiu   $a0, $s4, 8
endpatch
patch 0x0882ca5c
    beqz    $a2, group_test
endpatch
patch 0x0882ca70
    sllv    $a1, $a1, $s1
    bltz    $a1, group_test
    ori     $a2, $s1, 31
    clz     $a1, $a1
    addiu   $a2, $a2, 1
    addu    $s1, $s1, $a1
    min     $s1, $s1, $a2
    b       group_next
    min     $s1, $s1, $s3
group_test:
    jal     ARENA + 0xac00          # Empty-group check
    lhu     $t0, -6($a0)
endpatch

# Bound the sphere loop by the highest active plane. Counts above 32
# still take the full traversal. Preserve FP order and individual mask
# stores, including the conditional store in the branch-likely slot.
patch 0x0882ea68
    lw     $t3, 0x4c78($t2)
    lui    $a2, 0x08be
    beqz   $t3, accept
    addiu  $a2, $a2, -0xca0
    lw     $a3, 0($a1)
    ori    $t1, $zero, 32
    clz    $t0, $a3
    subu   $t0, $t1, $t0
    min    $t2, $t0, $t3
    sltiu  $t0, $t3, 33
    movn   $t3, $t2, $t0
    beqz   $t3, accept
    ori    $t1, $zero, 1
    lwc1   $f13, 0($a0)
    lwc1   $f15, 4($a0)
    lwc1   $f17, 8($a0)
    lwc1   $f18, 12($a0)
plane:
    and    $t0, $a3, $t1
    beqz   $t0, next
    rotr   $t1, $t1, 31
    lwc1   $f12, 0($a2)
    lwc1   $f14, 4($a2)
    lwc1   $f16, 8($a2)
    mul.s  $f12, $f12, $f13
    mul.s  $f14, $f14, $f15
    mul.s  $f16, $f16, $f17
    add.s  $f12, $f12, $f14
    lwc1   $f14, 12($a2)
    add.s  $f12, $f12, $f16
    neg.s  $f16, $f18
    add.s  $f12, $f12, $f14
    c.lt.s $f12, $f16
    xor    $t2, $a3, $t0
    bc1tl  reject
    or     $v0, $zero, $zero
    c.le.s $f12, $f18
    addiu  $t3, $t3, -1
    bc1fl  clear
    sw     $t2, 0($a1)
    bnez   $t3, plane
    addiu  $a2, $a2, 16
accept:
    ori    $v0, $zero, 1
reject:
    jr     $ra
    nop
next:
    addiu  $t3, $t3, -1
clear:
    xor    $a3, $a3, $t0
    bnez   $t3, plane
    addiu  $a2, $a2, 16
endpatch
patch 0x0882eb2c
    ori    $v0, $zero, 1
endpatch

patch 0x0883e9c0
    j       ARENA                   # Camera-relative coordinates
    nop
endpatch
patch 0x08840a5c
    j       ARENA + 0xb900          # Direct GE vertex stream
endpatch

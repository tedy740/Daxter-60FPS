# UCES00044 1.00. Second loop only. Entry at 0883e9c0 after t8 != count.
# v0=scene, t3=eye, t8=first record, t4=64*t8. The original caller
# 0884261c consumes no temporary results. Keep ra/sp and saved regs.
# 60-byte immutable scene records feed three independently enabled GE
# destinations in a separate table of 16-byte entries. Keep write order.
.set noreorder
.set noat
.set mips32r2
.section .xyz,"ax",@progbits
.globl fast_xyz
fast_xyz:
    lw    $t5,0xb4($v0)
    sll   $a0,$t8,2
    lw    $a1,4($v0)
    subu  $t4,$t4,$a0
    sll   $a0,$t8,4
    addu  $t4,$t4,$a1
    lw    $t6,0x18($v0)
    addu  $t5,$t5,$a0
    lui   $a0,PATCH_HI
    lw    $a1,0x20c4($a0)
    subu  $a2,$t6,$t8
    addu  $a1,$a1,$a2
    sw    $a1,0x20c4($a0)
    lwc1  $f15,0($t3)
    lwc1  $f17,4($t3)
    lwc1  $f19,8($t3)
xyz_next:
    lwc1  $f14,4($t4)
    lwc1  $f13,8($t4)
    lwc1  $f12,12($t4)
    sub.s $f14,$f14,$f15
    sub.s $f13,$f13,$f17
    sub.s $f12,$f12,$f19
    # Little-endian SWL writes the upper 24 bits of each float while
    # preserving the opcode in the fourth byte of each GE command.
    lw    $t7,0($t5)
    lw    $a1,4($t5)
    lw    $a0,0($t7)
    mfc1  $t0,$f14
    mfc1  $t1,$f13
    mfc1  $t2,$f12
    andi  $a0,$a0,1
    beqz  $a0,second
    addiu $t4,$t4,60
    swl   $t0,6($t7)
    swl   $t1,10($t7)
    swl   $t2,14($t7)
second:
    lw    $a0,0($a1)
    lw    $t7,8($t5)
    andi  $a0,$a0,1
    beqz  $a0,third
    addiu $t8,$t8,1
    swl   $t0,6($a1)
    swl   $t1,10($a1)
    swl   $t2,14($a1)
third:
    lw    $a0,0($t7)
    nop
    andi  $a0,$a0,1
    beqz  $a0,advance
    nop
    swl   $t0,6($t7)
    swl   $t1,10($t7)
    swl   $t2,14($t7)
advance:
    bne   $t8,$t6,xyz_next
    addiu $t5,$t5,16
    srl   $t0,$t0,8
    srl   $t1,$t1,8
    j     0x0883ea50
    srl   $t2,$t2,8

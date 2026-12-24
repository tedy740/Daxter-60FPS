.set noreorder
.set noat
.text
/* 08850168: j here, original lw t6,4(a3) in delay slot. a1=t5=0.
 * A nonzero channel affects n pairs of triples. The five aligned descriptor
 * words must not be written by those triples. Check physical aliases too. */
.macro guard reg,off
    addiu   $t4,\reg,\off
    subu    $t4,$t4,$t8
    sll     $t4,$t4,3
    sltu    $t4,$t4,$s0
    bne     $t4,$zero,stock
    nop
.endm
morph:
    lhu     $a1,2($a3)
    lw      $t8,4($t2)
    sll     $t5,$a1,1
    addu    $t7,$t5,$a1
    sll     $t7,$t7,3
    sll     $s0,$t7,3
    guard   $a3,0
    guard   $a3,4
    guard   $t2,4
    guard   $v0,4
    guard   $t3,4
    sll     $t9,$t6,1
    addu    $t6,$t9,$t6
    sll     $t6,$t6,2
    addu    $t9,$t9,$t5
    addiu   $t9,$t9,-2
    lw      $t4,4($v0)
    lw      $s0,4($t3)
    addu    $t4,$t4,$t6
    addu    $t6,$s0,$t6
    addu    $s0,$t8,$t7
    move    $t7,$t8
pair:
    lwc1    $f15,0($t7)
    lwc1    $f16,0($t4)
    lwc1    $f17,4($t4)
    mul.s   $f16,$f16,$f14
    lwc1    $f18,8($t4)
    mul.s   $f17,$f17,$f14
    lwc1    $f19,4($t7)
    mul.s   $f18,$f18,$f14
    lwc1    $f0,8($t7)
    add.s   $f15,$f15,$f16
    add.s   $f17,$f19,$f17
    addiu   $t4,$t4,12
    add.s   $f18,$f0,$f18
    swc1    $f15,0($t7)
    swc1    $f17,4($t7)
    swc1    $f18,8($t7)
    lwc1    $f15,12($t7)
    lwc1    $f16,0($t6)
    lwc1    $f17,4($t6)
    mul.s   $f16,$f16,$f14
    lwc1    $f18,8($t6)
    mul.s   $f17,$f17,$f14
    lwc1    $f19,16($t7)
    mul.s   $f18,$f18,$f14
    lwc1    $f0,20($t7)
    add.s   $f15,$f15,$f16
    add.s   $f17,$f19,$f17
    addiu   $t6,$t6,12
    add.s   $f18,$f0,$f18
    addiu   $t7,$t7,24
    swc1    $f15,-12($t7)
    swc1    $f17,-8($t7)
    bne     $t7,$s0,pair
    swc1    $f18,-4($t7)
    lw      $s0,4($t3)
    move    $t6,$zero
    j       0x0885025c
    addiu   $t7,$t7,-12
stock:
    move    $a1,$zero
    move    $t5,$zero
    j       0x0885016c
    ori     $t4,$zero,1

/* UCES00044. Hook the one triple-transfer constructor. Original +4
 * lw a1,80(a0) executes in the entry jump's delay slot. All temporaries
 * here are defined by the old prologue before the caller can see them. */
.set noreorder
.set noat
.text
entry:
    lui     $t1,0x0884
    ori     $t1,$t1,0x324c
    bne     $ra,$t1,original
    srl     $t1,$a1,16
    bne     $t1,$zero,original
    andi    $t0,$a1,0xf9ff
    ori     $t1,$zero,0x4800
    bne     $t0,$t1,original
    nop

    lw      $t1,0x54($a0)
    lw      $t2,0x18($a0)
    bne     $t1,$zero,original
    sltiu   $t0,$t2,MIN_DMA
    bne     $t0,$zero,original
    lui     $t3,ARENA_HI
    ori     $t3,$t3,0xa400
    lw      $t0,0($t3)
    lui     $t4,0x08b4
    sltiu   $t1,$t0,96
    beq     $t1,$zero,original
    sll     $t1,$t0,2
    sll     $t5,$t0,4
    addu    $t1,$t1,$t5
    addiu   $t0,$t0,1
    addu    $t1,$t3,$t1
    lw      $t4,0x4e80($t4)
    lw      $t5,0x14($a0)
    sw      $t4,16($t1)
    sw      $t5,20($t1)
    sw      $t2,24($t1)
    lw      $t4,0x34($a0)
    lw      $t5,0x38($a0)
    sw      $t4,28($t1)
    sw      $t5,32($t1)
    sw      $t0,0($t3)
original:
    j       0x08840a64
    addiu   $sp,$sp,-32
.org 0x100
/* Called from +31C after interpolation. Always tail-call the original WB. */
before_wb:
    addiu   $sp,$sp,-32
    sw      $ra,28($sp)
    lui     $a0,ARENA_HI
    jal     TARGET
    ori     $a0,$a0,0xa400
    lw      $ra,28($sp)
    j       0x08b32a44
    addiu   $sp,$sp,32

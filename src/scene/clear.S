# Two main scene clears. Keep the third (stencil) caller on the stock path.
# The clear mode is already active. t4 (disable clear), t5 (list owner) live.
# Use the fixed geometry only with the verified display-list address and
# the direct game cursor. Recorder path and different layouts tail-call stock.
.set noreorder
.set noat
.text
    lui   $t0,0x08b4
    lw    $a0,0x5800($t0)
    lw    $a1,0x57e8($t0)
    bnez  $a0,stock
    lui   $a2,0x0416
    ori   $a2,$a2,0x0f9c
    bne   $a1,$a2,stock
    lw    $a1,0x5708($t0)
    lui   $t1,0x4000
    or    $t1,$t1,$a1
    lui   $a2,0x1300
    lui   $a3,0x1009
    sw    $a2,0($t1)
    lui   $t2,CALL_HI
    ori   $t2,$t2,0xb400
    sw    $a3,4($t1)
    addiu $a1,$a1,12
    sw    $t2,8($t1)
    sw    $a1,0x5708($t0)
    # Separate counts for depth and color+depth, selected by return PC.
    lui   $t0,PATCH_HI
    andi  $t1,$ra,0x10
    srl   $t1,$t1,2
    addu  $t0,$t0,$t1
    lw    $t2,0x2f80($t0)
    nop
    addiu $t2,$t2,1
    jr    $ra
    sw    $t2,0x2f80($t0)
stock:
    j     0x0886f330
    nop

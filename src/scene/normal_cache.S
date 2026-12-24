# Cache packed normals after deformation at call site 0x0884602c.
# Nothing persistent is taken on trust from an actor, mesh or address.
# Compare all three float bit patterns, including signed zero and NaNs.
# Always scatter fresh XYZ and normal bytes to the current indices.
#
# PATCH_HI is the upper halfword of the arena address. Data at +C000:
#   +0 prepared FCSR mode (0 invalid, -1 update in progress)
#   +4 accepted calls, +8 reused normals, +12 guarded calls
#   +16 ... 635 records of {X,Y,Z,pad + three packed normal bytes}.
# Only this hook writes there. Like the engine's single global scratch
# buffer it is for the game's serial model builder, not parallel workers.
.set noreorder
.set noat
.text
    lui     $t7,PATCH_HI+1
    addiu   $t7,$t7,-0x4000
    lui     $t0,0x08be
    lw      $t1,-2088($t0)
    bne     $s0,$t1,prior
    addiu   $t0,$a1,-4755
    bnez    $t0,prior
    addiu   $t0,$a2,-635
    bnez    $t0,prior
    lw      $t3,0xe4($a0)
    lw      $v0,0xa8($t3)
    bnez    $v0,prior
    lw      $a3,0x14($t3)

    # Keep rounding and flush mode in the tag. Never bypass enabled
    # FP exceptions. No changes to the FCSR or VFPU registers.
    cfc1    $t4,$31
    lui     $t5,0x0100
    ori     $t5,$t5,3
    andi    $t6,$t4,0x0f80
    bnez    $t6,prior
    and     $v1,$t4,$t5
    lw      $t6,0($t7)
    addiu   $t5,$zero,-1
    beq     $t6,$t5,prior
    ori     $v1,$v1,0x4000
    sw      $t5,0($t7)
    lw      $t4,4($t7)
    lui     $t0,0x08b4
    addiu   $t4,$t4,1
    sw      $t4,4($t7)
    lw      $t0,0x50f0($t0)
    lw      $t1,0x98($t3)
    lw      $t0,4($t0)
    sll     $t2,$a1,2
    addu    $t1,$t1,$t2
    addiu   $t3,$zero,1
    lui     $t4,0x3f80
    mtc1    $t4,$f13
    lui     $t4,0x42fe
    mtc1    $t4,$f12
    bne     $t6,$v1,refresh
    addiu   $t7,$t7,16

    # Test a pair at a time. On the first difference continue at that
    # exact vertex in the original scalar algorithm for the entire suffix.
    # SWL at byte 6 stores register bytes [1..3] in destination [4..6]
    # on little-endian Allegrex. Byte 7 belongs to the game.
.macro check xyz,cache,index,different
    lw      $t4,12+\xyz($t0)
    lw      $t5,0+\cache($t7)
    lw      $t6,16+\xyz($t0)
    bne     $t4,$t5,\different
    lw      $t8,4+\cache($t7)
    lw      $t9,20+\xyz($t0)
    bne     $t6,$t8,\different
    lw      $t4,8+\cache($t7)
    lw      $t2,\index($t1)
    bne     $t9,$t4,\different
    lw      $t4,0+\xyz($t0)
    addu    $t2,$a3,$t2
    lw      $t5,4+\xyz($t0)
    lw      $t6,8+\xyz($t0)
    sw      $t4,8($t2)
    lw      $t8,12+\cache($t7)
    sw      $t5,12($t2)
    sw      $t6,16($t2)
.endm
pair:
    check   0,0,0,refresh
    swl     $t8,6($t2)
    check   24,16,4,odd
    addiu   $t0,$t0,48
    addiu   $t1,$t1,8
    addiu   $a2,$a2,-2
    addiu   $t7,$t7,32
    bne     $a2,$t3,pair
    swl     $t8,6($t2)
    b       refresh
    nop
odd:
    addiu   $t0,$t0,24
    addiu   $t1,$t1,4
    addiu   $a2,$a2,-1
    addiu   $t7,$t7,16
refresh:
    # At least the final vertex goes through the original arithmetic,
    # preserving all FPR values at return, including the final result.
    lui     $t4,PATCH_HI+1
    lw      $t5,-0x3ff8($t4)
    addiu   $t6,$zero,635
    subu    $t6,$t6,$a2
    addu    $t5,$t5,$t6
    sw      $t5,-0x3ff8($t4)
next:
    lw      $t2,0($t1)
    lwc1    $f16,12($t0)
    lwc1    $f15,16($t0)
    mul.s   $f14,$f16,$f16
    lwc1    $f17,20($t0)
    mul.s   $f18,$f15,$f15
    mul.s   $f19,$f17,$f17
    add.s   $f14,$f14,$f18
    addu    $t2,$a3,$t2
    add.s   $f14,$f14,$f19
    lw      $t4,0($t0)
    sqrt.s  $f14,$f14
    lw      $t5,4($t0)
    lw      $t6,8($t0)
    swc1    $f16,0($t7)
    swc1    $f15,4($t7)
    swc1    $f17,8($t7)
    div.s   $f14,$f13,$f14
    sw      $t4,8($t2)
    sw      $t5,12($t2)
    sw      $t6,16($t2)
    addiu   $t1,$t1,4
    addiu   $t0,$t0,24
    addiu   $a2,$a2,-1
    addiu   $t7,$t7,16
    # 0x08845110: Normalize, scale and truncate the three normal components.
    .space 0x28
    sb      $t4,4($t2)
    sb      $t4,-3($t7)
    mfc1    $t4,$f19
    sb      $t4,5($t2)
    sb      $t4,-2($t7)
    mfc1    $t4,$f0
    sb      $t4,-1($t7)
    bnez    $a2,next
    sb      $t4,6($t2)
    jr      $ra
    sw      $v1,-10176($t7)
prior:
    lw      $t4,12($t7)
    nop
    addiu   $t4,$t4,1
    j       0x08845e54
    sw      $t4,12($t7)

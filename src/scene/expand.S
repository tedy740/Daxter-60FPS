# Entered only at 08845e4c. The caller has already checked count > 0.
# The scalar loop at +0xe80 handles unsupported layouts and the tail.
.set noreorder
.set noat
.text
    lui     $t2,0x08be
    lw      $t3,-2088($t2)
    addiu   $v0,$a1,-4755
    bne     $s0,$t3,prior
    addiu   $t2,$a0,-5390
    bnez    $v0,prior
    mfc1    $v0,$f12
    bnez    $t2,prior
    lui     $t3,0x3c01
    ori     $t3,$t3,0x0204
    bne     $v0,$t3,prior
    cfc1    $t2,$31
    lui     $t3,PATCH_HI
    ori     $t3,$t3,0x9c00
    andi    $t2,$t2,0x0f83
    bnez    $t2,prior
    lw      $v0,-4($t3)
    addiu   $t2,$zero,1
    beq     $v0,$t2,expand
    nop
    bnez    $v0,prior
    addiu   $t0,$zero,-128

    # One-time check on the running FPU, including the negative byte
    # range. A mismatch permanently selects the scalar loop.
verify:
    mtc1    $t0,$f13
    ins     $t3,$t0,2,8
    cvt.s.w $f13,$f13
    lw      $t1,0($t3)
    addiu   $t0,$t0,1
    mul.s   $f13,$f13,$f12
    addiu   $t2,$t0,-128
    mfc1    $v0,$f13
    nop
    bne     $v0,$t1,reject
    nop
    bnez    $t2,verify
    nop
    ins     $t3,$zero,2,8
    addiu   $v0,$zero,1
    sw      $v0,-4($t3)
expand:
    lw      $t0,0($a2)
    lw      $t1,4($s1)
    addu    $t0,$t0,$a3
    addiu   $a3,$t0,10112
    move    $t2,$t3

    # Table address bits 2..9 are the raw byte. Keep all six stores in
    # their original order, and read the three normals AFTER writing XYZ.
    # This preserves the source access order even for repeated addresses.
.macro vertex src, dst
    lwc1    $f15,4+\src($t0)
    lwc1    $f16,8+\src($t0)
    lwc1    $f17,12+\src($t0)
    swc1    $f15,0+\dst($t1)
    swc1    $f16,4+\dst($t1)
    swc1    $f17,8+\dst($t1)
    lbu     $t3,0+\src($t0)
    lbu     $v0,1+\src($t0)
    lbu     $a1,2+\src($t0)
    ins     $t2,$t3,2,8
    lwc1    $f13,0($t2)
    ins     $t2,$v0,2,8
    lwc1    $f14,0($t2)
    ins     $t2,$a1,2,8
    lwc1    $f18,0($t2)
    swc1    $f13,12+\dst($t1)
    swc1    $f14,16+\dst($t1)
    swc1    $f18,20+\dst($t1)
.endm
eight:
    vertex  0,0
    vertex  16,24
    vertex  32,48
    vertex  48,72
    vertex  64,96
    vertex  80,120
    vertex  96,144
    vertex  112,168
    addiu   $t0,$t0,128
    bne     $t0,$a3,eight
    addiu   $t1,$t1,192

    # 79 groups of 8, then 3 vertices in the scalar loop.
    # Its last iteration reconstructs all live GPR and FPR results.
    addiu   $a1,$a0,-3
    j       (PATCH_HI<<16)+0xe8c
    sll     $a3,$a1,4
reject:
    ins     $t3,$zero,2,8
    addiu   $v0,$zero,-1
    sw      $v0,-4($t3)
prior:
    j       (PATCH_HI<<16)+0xe80
    nop

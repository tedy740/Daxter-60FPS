# The 3D model builder allocates independent float scratch space, then
# expands a slice of 16-byte source vertices to 24-byte destination records.
# Enter where 08845e34 already checked the count. Keep the same f12 scale,
# three signed byte conversions, and the same order of the six output stores.
.set noreorder
.set noat
.section .vertices,"ax",@progbits
.globl expand_vertices
expand_vertices:
    lw     $t0,0($a2)
    lw     $t1,4($s1)
    addu   $t0,$t0,$a3
vertex:
    lwc1   $f15,4($t0)
    lwc1   $f16,8($t0)
    lwc1   $f17,12($t0)
    swc1   $f15,0($t1)
    swc1   $f16,4($t1)
    swc1   $f17,8($t1)
    lb     $t2,0($t0)
    lb     $t3,1($t0)
    lb     $v0,2($t0)
    mtc1   $t2,$f13
    mtc1   $t3,$f14
    mtc1   $v0,$f18
    cvt.s.w $f13,$f13
    cvt.s.w $f14,$f14
    cvt.s.w $f18,$f18
    addiu  $a1,$a1,1
    mul.s  $f13,$f13,$f12
    mul.s  $f14,$f14,$f12
    addiu  $t0,$t0,16
    addiu  $a3,$a3,16
    swc1   $f13,12($t1)
    mul.s  $f13,$f18,$f12
    swc1   $f14,16($t1)
    addiu  $t1,$t1,24
    bne    $a1,$a0,vertex
    swc1   $f13,-4($t1)
    j      0x0884601c
    nop

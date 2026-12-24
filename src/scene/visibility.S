# Visibility tests for UCES00044 1.00. Both callers supply a sphere in
# scene RAM (a0) and a private mask on the caller's stack (a1).
# No retained state. Read the current count, coefficients and mask on every
# invocation. Do not speculatively evaluate FP operations on skipped planes.
.set noreorder
.set noat
.text

# Keep scalar operand order and separate multiply and add. The second
# comparison depends on the FPU handling of unordered inputs.
.macro distance ptr, offset
    lwc1   $f14,4+\offset(\ptr)
    lwc1   $f16,8+\offset(\ptr)
    mul.s  $f12,$f12,$f13
    mul.s  $f14,$f14,$f15
    mul.s  $f16,$f16,$f17
    add.s  $f12,$f12,$f14
    lwc1   $f14,12+\offset(\ptr)
    add.s  $f12,$f12,$f16
    neg.s  $f16,$f18
    add.s  $f12,$f12,$f14
.endm

# Every full-mask bit is initially set, and only earlier bits may have
# been changed. Subtracting the current bit clears it without a borrow.
# Load the next plane only once rejection has been ruled out. Keep one
# independent instruction between each FP comparison and its branch,
# as in the game's scalar loops. The likely branch annuls the nop on clear.
.macro full offset, bit
    distance $a2,\offset
    c.lt.s $f12,$f16
    addiu  $t2,$a3,-\bit
    bc1tl  reject
    or     $v0,$zero,$zero
    c.le.s $f12,$f18
.if \offset < 80
    lwc1   $f12,16+\offset($a2)
.else
    ori    $v0,$zero,1
.endif
    bc1tl  kept\@
    nop
    or     $a3,$zero,$t2
    sw     $t2,0($a1)
kept\@:
.endm

sphere:
    lui    $t2,0x08b4
sphere_loaded:
    lw     $t3,0x4c78($t2)
    ori    $t2,$zero,6
    bne    $t3,$t2,other
    lui    $a2,0x08be
    lw     $a3,0($a1)
    ori    $t1,$zero,63
    bne    $a3,$t1,subset
    addiu  $a2,$a2,-0xca0
    lwc1   $f13,0($a0)
    lwc1   $f15,4($a0)
    lwc1   $f17,8($a0)
    lwc1   $f18,12($a0)
    lwc1   $f12,0($a2)
    full   0,1
    full   16,2
    full   32,4
    full   48,8
    full   64,16
    full   80,32
reject:
    jr     $ra
    nop

# Children inherit a subset. t1 tracks only the remaining low six bits,
# independently of the output a3 (which retains bits above 5). Isolate
# the lowest set bit and address just its plane, in ascending order.
subset:
    and    $t1,$t1,$a3
    beqz   $t1,accept
    addiu  $a2,$a2,496
    lwc1   $f13,0($a0)
    lwc1   $f15,4($a0)
    lwc1   $f17,8($a0)
    lwc1   $f18,12($a0)
    subu   $t0,$zero,$t1
bit:
    and    $t0,$t0,$t1
    clz    $t3,$t0
    xor    $t1,$t1,$t0
    rotr   $t3,$t3,28          # (31 - bit index) * 16
    subu   $t3,$a2,$t3
    lwc1   $f12,0($t3)
    distance $t3,0
    c.lt.s $f12,$f16
    xor    $t2,$a3,$t0
    bc1tl  reject
    or     $v0,$zero,$zero
    c.le.s $f12,$f18
    subu   $t0,$zero,$t1
    bc1tl  next
    nop
    or     $a3,$zero,$t2
    sw     $t2,0($a1)
next:
    bnez   $t1,bit
    nop
accept:
    jr     $ra
    ori    $v0,$zero,1
other:
    j      0x0882ea64
    nop

# Jump here from 0x0882ca94. Its delay slot loaded the child count into t0.
# Check the record address and FPU exception mask before skipping children.
# Each fallback has already executed the first instruction of sphere.
.org 0xc00
group:
    move    $a1,$s7
    bnez    $t0,sphere_loaded
    lui     $t2,0x08b4
    lw      $t0,0($s0)
    sll     $t1,$s1,5
    sll     $t3,$s1,2
    subu    $t1,$t1,$t3
    addu    $t0,$t0,$t1
    cfc1    $t1,$31
    bne     $t0,$s4,sphere_loaded
    nop
    andi    $t1,$t1,0x0f80
    bnez    $t1,sphere_loaded
    nop
    j       GROUP_SCAN
    move    $v0,$zero

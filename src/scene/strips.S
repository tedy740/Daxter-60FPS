# Fuse strip traversal, visibility and submission. No new VFPU registers,
# floating point operations, callbacks or stack traffic. One writer to the
# 512-entry queue. Call only at 08848498 with C710=0 and R103=1.
.set noreorder
.set noat
.text
    # 0x08847cb4: Project the first two vertices and establish the strip bounds.
    .space 0x60
    beqz $a0,done
    li $a1,1
    lui $t2,0x08be
    addiu $t1,$t2,-448
    li $t0,1
# Overlap address, accumulator and bounds work with vector comparisons.
# This loop is a leaf. Keep parity on rejects, and preserve the early exit
# on the first *accepted* triangle when no free slot remains.
next:
    addiu $a0,$a3,8
    # 0x08847b8c: Roll the three-vertex window and test the near plane.
    .space 0x3c
    bvt 5,advance
    move $v0,$zero
    vcmp.t LE,C220,C710
    bvt 4,edge
    nop
    vcmp.t LE,C210,C710
    bvt 4,edge
    nop
    vcmp.t LE,C200,C710
    bvt 4,edge
    nop
    vcmp.t LE,C230,C710
    bvf 4,advance
    nop
edge:
    bvt 5,advance
    addiu $a0,$a3,-40
    # 0x08847c20: Project against the first two edge planes and test the first.
    .space 0x1c
    bvt 4,emit
    # 0x08847c48: Delay slot, third plane projection and second plane test.
    .space 0x14
    bvt 4,emit
    # 0x08847c68: Delay slot, fourth plane projection and third plane test.
    .space 0x14
    bvt 4,emit
    nop
    vcmp.t LE,C720,C710
    bvf 4,advance
    nop
emit:
    bvt 5,advance
    nop
    lw $t3,-504($t2)
    sltiu $v0,$t3,512
    beqz $v0,done
    li $v0,1
    sll $v0,$t3,3
    addu $v0,$v0,$t1
    sw $a0,0($v0)
    addiu $t3,$t3,1
    sw $t3,-504($t2)
    sw $a1,4($v0)
advance:
    addiu $a3,$a3,20
    sltu $a0,$a3,$a2
    bnez $a0,next
    subu $a1,$t0,$a1
done:
    jr $ra
    nop

# Included at offset 0 in .hooks. UCES00044 1.00, 0x08869d38.
# Preserve view capture, including overflow and 4x4 handling.
.globl hook_view
hook_view:
    lui $t0,0x08b4
    lw $t1,0x5708($t0)
    lui $t2,0x3c00
    bne $a1,$t2,1f
    lui $t2,PATCH_HI
    lw $t3,0x3a10($t2)
    sltiu $t0,$t3,24
    beqz $t0,1f
    addiu $t3,$t3,1
    sw $t3,0x3a10($t2)
    sll $t3,$t3,2
    addu $t2,$t2,$t3
    sw $t1,0x0cfc($t2)
1:  j view_tail
    lui $t0,0x08b4

.section .viewtail,"ax",@progbits
view_tail:
    # Direct 3x4 world, view and texture transform callers only.
    # The projection matrix (a2 != 0) keeps the original 4x4 writer.
    bnez $a2,view_original
    lui $t2,0x3a00
    beq $a1,$t2,view_check
    lui $t2,0x3c00
    beq $a1,$t2,view_check
    lui $t2,0x4000
    bne $a1,$t2,view_original
    nop
view_check:
    # Only the main-list path of 0x08869cf8 enters this hook. Confirm
    # the selector again. Keep both ranges outside the module globals.
    lw $t2,0x5800($t0)
    or $v0,$a0,$t1
    bnez $t2,view_original
    andi $v0,$v0,3
    bnez $v0,view_original
    lui $t3,0x4000
    or $t2,$t1,$t3
    or $v0,$a0,$t3
    lui $t3,0x48c0
    subu $t0,$t2,$t3
    subu $v0,$v0,$t3
    # 0x48c00000..0x49ffffff in the uncached alias. Reserve 52 bytes
    # at the destination and 60 bytes (last read at +56) at the source.
    lui $t3,0x0140
    addiu $t3,$t3,-52
    sltu $t3,$t3,$t0
    bnez $t3,view_original
    lui $t3,0x0140
    addiu $t3,$t3,-60
    sltu $t3,$t3,$v0
    bnez $t3,view_original
    subu $v0,$v0,$t0
    addiu $v0,$v0,56
    sltiu $v0,$v0,108
    bnez $v0,view_original
    lui $t3,0x4000

    # No overlap. Write all 13 words at the same GE addresses as the
    # original, publishing the final cursor once. Preserve v1 (live in
    # 0x0886a3ac), a0, a2, a3, t4..t9 and reproduce every clobbered GPR.
    sw $a1,0($t2)
    lui $t0,0x0100
    addu $a1,$a1,$t0
    addiu $v0,$t1,52
.macro view_pair src0,src1,dst0,dst1
    lw $t0,\src0($a0)
    lw $t1,\src1($a0)
    srl $t0,$t0,8
    srl $t1,$t1,8
    or $t0,$t0,$a1
    or $t1,$t1,$a1
    sw $t0,\dst0($t2)
    sw $t1,\dst1($t2)
.endm
    view_pair  0, 4, 4, 8
    view_pair  8,16,12,16
    view_pair 20,24,20,24
    view_pair 32,36,28,32
    view_pair 40,48,36,40
    view_pair 52,56,44,48
.purgem view_pair
    addiu $t2,$t2,48
    lui $t0,0x08b4
    jr $ra
    sw $v0,0x5708($t0)

view_original:
    j 0x08869d40
    lui $t0,0x08b4
.section .hooks,"ax",@progbits

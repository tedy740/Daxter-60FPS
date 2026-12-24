# Enter instead of the comparison at
# 08866e68 AFTER previous GE completion, but BEFORE the game's final wait.
# a0 = nonnegative observed vcount, a1 = target, s0 = waits already done,
# s1 = 08bc0000, s7 = finished buffer. Caller has saved ra at 72(sp).
# Only t-registers are live within a single call-free block. The counters
# occupy 20b0..20bf above Profile and the draw-phase serial (20a0).
.set noreorder
.set noat
.section .display,"ax",@progbits
.globl v_present
v_present:
    j 0x09ff0f00
    lui $t0,PATCH_HI
    beqz $t1,original
    lw $t2,0x20bc($t0)
    bnez $t2,original
    subu $t3,$a1,$a0
    # Early transition from the old two-refresh cadence. Preserve its
    # first wait. Never turn a two-refresh target into one by accident.
    slti $t4,$t3,2
    beqz $t4,original
    nop
    # Already at/past deadline: queue for next blank, even if this costs
    # a refresh. This is a count of late arrivals, not LCD measurements.
    slti $t4,$t3,1
    lw $t5,0x20b8($t0)
    addiu $sp,$sp,-32
    addu $t5,$t5,$t4
    sw $t5,0x20b8($t0)
    sw $a0,16($sp)
    or $a0,$s7,$zero
    jal 0x08865c90
    addiu $a1,$zero,1
    bnez $v0,failed
    lui $t0,PATCH_HI
    lw $t1,0x20b0($t0)
    addiu $t1,$t1,1
    # Only after the wait can the engine start reusing the old front buffer.
    jal 0x08b32974
    sw $t1,0x20b0($t0)
    bnez $v0,failed
    nop
    jal 0x08b3297c
    nop
    lw $t1,16($sp)
    slt $t2,$t1,$v0
    beqz $t2,failed
    addiu $t3,$v0,1
    # Schedule from the actual refresh, including late presentations.
    sw $t3,-0x6c0($s1)
    lui $t0,PATCH_HI
    lw $t1,0x20b4($t0)
    addiu $t1,$t1,1
    jal 0x08b32b14
    sw $t1,0x20b4($t0)
    lui $t0,PATCH_HI
    sw $v0,0x2008($t0)
    addiu $sp,$sp,32
    # Rejoin the success path, avoiding a second (immediate) swap.
    j 0x08866eec
    or $v0,$zero,$zero
failed:
    # Disable early presentation for the session and let the original game
    # present the same finished buffer before it can enqueue a new GE list.
    lui $t0,PATCH_HI
    addiu $t1,$zero,1
    sw $t1,0x20bc($t0)
    j 0x08866df4
    addiu $sp,$sp,32
original:
    # Replay the displaced comparison and its *original* delay slot.
    slt $a1,$a0,$a1
    beqz $a1,ready
    slti $a1,$s0,2
    j 0x08866e74
    nop
ready:
    j 0x08866ed8
    nop

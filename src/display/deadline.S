# A second chance for one and the same GE list during scene building.
# Included in queue.S. The code at +1d00 follows Rail (+1800..1cc7).
# Attachment ends at +2c10. Scratch +2c20..3f, measurements +2c40..63.
.section .checks,"ax",@progbits
first:
    sw    $zero,0x2c20($t0)
    sw    $zero,0x2c34($t0)
    b     prepare
    sw    $v0,0x2c30($t0)

# Repeat the phase prologue only when entering a subsequent 3D queue.
# The list can be checked at most twice more, once per site. The actor
# pass in the first queue arrives almost immediately and is bypassed.
.org 0x20
retry_queue:
    lw    $t1,0x2c20($t0)
    li    $t2,1
    bne   $t1,$t2,phase_out
    nop
    b     shared
    nop
.org 0x40
actor:
    lui   $t0,PATCH_HI
    lw    $t1,0x2c20($t0)
    li    $t2,2
    bne   $t1,$t2,actor_out
    move  $a0,$s6
shared:
    sw    $zero,0x2c20($t0)
    lw    $t2,0x3a00($t0)
    lw    $t3,0x2018($t0)
    beqz  $t2,resume
    lw    $t4,0x20c8($t0)
    beqz  $t3,resume
    lw    $t5,0x2c30($t0)
    bne   $t4,$t5,resume
    nop
    addiu $sp,$sp,-32
    sw    $ra,28($sp)
    sw    $a0,24($sp)
    jal   0x08b32b14
    sw    $t1,0x2c34($t0)
    lui   $t0,PATCH_HI
    lw    $t1,0x2c40($t0)
    lw    $t2,0x2014($t0)
    addiu $t1,$t1,1
    sw    $t1,0x2c40($t0)
    subu  $t3,$v0,$t2
    sltiu $t4,$t3,15000
    lw    $t5,0x2c5c($t0)
    addu  $t5,$t5,$t3
    beqz  $t4,expired
    sw    $t5,0x2c5c($t0)
    lw    $t4,0x200c($t0)
    subu  $t3,$v0,$t4
    sltiu $t4,$t3,15900
    bnez  $t4,guard
    nop
expired:
    lw    $t1,0x2c44($t0)
    addiu $t1,$t1,1
    b     back
    sw    $t1,0x2c44($t0)

# a0 is the qid selected by the original guard. Snapshot qid, game
# serial, list slot and target refresh. Never poll a replacement list.
verify_list:
    lw    $t4,0x2c34($t0)
    lw    $t5,0x5ae8($t2)
    lui   $t6,0x08bc
    lw    $t6,-0x6c0($t6)
    bnez  $t4,compare_list
    nop
    sw    $a0,0x2c24($t0)
    sw    $t5,0x2c28($t0)
    sw    $t3,0x2c2c($t0)
    b     poll
    sw    $t6,0x2c38($t0)
compare_list:
    lw    $t1,0x2c24($t0)
    lw    $t7,0x2c28($t0)
    bne   $t1,$a0,back
    lw    $t1,0x2c2c($t0)
    bne   $t7,$t5,back
    lw    $t7,0x2c38($t0)
    bne   $t1,$t3,back
    lw    $t1,0x2c48($t0)
    bne   $t7,$t6,back
    addiu $t1,$t1,1
    b     poll
    sw    $t1,0x2c48($t0)

# Only a queued or drawing list merits one retry. A stall, cancellation,
# negative result or unknown status never grants presentation rights.
busy:
    lw    $t1,0x39f8($t0)
    lw    $t2,0x2c34($t0)
    addiu $t1,$t1,1
    sw    $t1,0x39f8($t0)
    sw    $v0,0x2c60($t0)
    lw    $t1,0x2c4c($t0)
    sltu  $t3,$zero,$t2
    addu  $t1,$t1,$t3
    bltz  $v0,ge_error
    sw    $t1,0x2c4c($t0)
    sltiu $t1,$v0,3
    beqz  $t1,back
    sltiu $t1,$t2,2
    beqz  $t1,back
    addiu $t2,$t2,1
    b     back
    sw    $t2,0x2c20($t0)
ge_error:
    lw    $t1,0x2c50($t0)
    sw    $v0,0x2c54($t0)
    addiu $t1,$t1,1
    b     back
    sw    $t1,0x2c50($t0)
queued:
    lw    $t1,0x2c58($t0)
    lw    $t2,0x2c34($t0)
    sltu  $t2,$zero,$t2
    addu  $t1,$t1,$t2
    b     back
    sw    $t1,0x2c58($t0)

back:
    # Vcount can reject a poll with t0 clobbered by the system call.
    lui   $t0,PATCH_HI
    lw    $t1,0x2c34($t0)
    bnez  $t1,retry_done
    sw    $zero,0x2c34($t0)
    j     (HERE+0xdb8)
    nop
retry_done:
    lw    $ra,28($sp)
    lw    $a0,24($sp)
    addiu $sp,$sp,32
resume:
    # Each entry is reached by the original game's JAL and the frame has
    # already restored ra. Repeat the two displaced argument delay slots.
    andi  $t1,$ra,0xffff
    li    $t2,0x317c
    beq   $t1,$t2,phase_out
    nop
actor_out:
    j     RETRY_TARGET
    move  $a0,$s6
phase_out:
    j     0x0884b1e0
    move  $a1,$s0

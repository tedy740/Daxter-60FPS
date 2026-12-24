# The first 3D queue of a frame separates preparation from command building.
# Retain the game's exact prepareShadowQueue arguments and continue normally.
.set noreorder
.set noat
.section .phase,"ax",@progbits
.equ HERE, (PATCH_HI << 16)
.equ RETRY_TARGET, 0x088437e4
.globl phase_begin
phase_begin:
    lui $t0,PATCH_HI
    lw $t1,0x20c8($t0)
    bnez $t1,retry_queue
    lw $t1,0x3a00($t0)
    beqz $t1,phase_resume
    lw $t1,0x2018($t0)
    beqz $t1,phase_resume
    nop
    addiu $sp,$sp,-32
    sw $ra,28($sp)
    jal 0x08b32b14
    sw $a0,24($sp)
    j first
    lui $t0,PATCH_HI
    lw $ra,28($sp)
    lw $a0,24($sp)
    addiu $sp,$sp,32
phase_resume:
    j 0x0884b1e0
    or $a1,$s0,$zero

# An early presentation can be consumed only once, for the same buffer,
# frame serial and target refresh. Preserve the final wait if still needed.
.section .consume,"ax",@progbits
consume:
    lw    $t1,0x39e0($t0)
    beqz  $t1,normal
    sw    $zero,0x39e0($t0)
    bne   $t1,$s7,mismatch
    lui   $t2,0x08b4
    lw    $t2,0x5ae8($t2)
    lw    $t1,0x39e4($t0)
    bne   $t1,$t2,mismatch
    lw    $t1,0x39e8($t0)
    addiu $t2,$t1,1
    bne   $t2,$a1,mismatch
    subu  $t3,$a0,$t1
    sltiu $t4,$t3,3
    beqz  $t4,mismatch
    nop
    # Successful queue. Still in the old refresh? Keep the VBlank wait.
    addiu $sp,$sp,-32
    bnez  $t3,passed
    sw    $t1,16($sp)
    j     (HERE+0x2150)
    nop
passed:
    lw    $t5,0x20b0($t0)
    lw    $t6,0x39f4($t0)
    addiu $t5,$t5,1
    addiu $t6,$t6,1
    sw    $t5,0x20b0($t0)
    sw    $t6,0x39f4($t0)
    # Count the actual display deadline. If two vblanks passed,
    # account for the longer interval in both the deadline and gap stats.
    sltu  $t4,$a1,$a0
    lw    $t5,0x20b8($t0)
    move  $v0,$a0
    addu  $t5,$t5,$t4
    j     (HERE+0x217c)
    sw    $t5,0x20b8($t0)
mismatch:
    lw    $t1,0x39fc($t0)
    nop
    addiu $t1,$t1,1
    sw    $t1,0x39fc($t0)
normal:
    j     (HERE+0x2108)
    lw    $t1,0x3a00($t0)

#include "deadline.S"
# First phase timestamp. The original prologue has saved ra and a0.
.section .prepare,"ax",@progbits
prepare:
    sw    $v0,0x20c8($t0)
guard:
    # The first poll is useful only at an age of 4 to 15 ms.
    lw    $t1,0x2014($t0)
    lw    $t2,0x20bc($t0)
    subu  $t1,$v0,$t1
    bnez  $t2,back
    addiu $t1,$t1,-4000
    sltiu $t1,$t1,11000
    beqz  $t1,back
    lw    $t1,0x39fc($t0)
    lui   $t2,0x08b4
    bnez  $t1,back
    lw    $t3,0x5ae8($t2)
    lw    $t1,0x20a0($t0)
    lbu   $t4,0x4301($t2)
    bne   $t1,$t3,back
    lw    $t1,0x39e0($t0)
    bnez  $t4,back
    lw    $t3,0x56fc($t2)
    bnez  $t1,back
    xori  $t3,$t3,1
    sltiu $t4,$t3,2
    beqz  $t4,back
    sll   $t3,$t3,2
    addu  $t3,$t3,$t2
    # Only the single verified in-game callback, never a different
    # overlay chain. The save state at 08b44301 was checked above.
    lui   $t5,0x08be
    lw    $t6,0x20c0($t5)
    li    $t7,1
    bne   $t6,$t7,back
    lw    $t5,0x20ac($t5)
    lui   $t6,0x0880
    subu  $t7,$t5,$t6
    lui   $t6,0x0180
    sltu  $t7,$t7,$t6
    beqz  $t7,back
    andi  $t7,$t5,3
    bnez  $t7,back
    lui   $t6,0x0880
    lw    $t5,0($t5)
    ori   $t6,$t6,0x7c6c
    bne   $t5,$t6,back
    nop
    b     verify_list
    lw    $a0,0x5738($t3)
poll:
    lw    $t4,0x39ec($t0)
    bltz  $a0,back
    addiu $t4,$t4,1
    sw    $t4,0x39ec($t0)
    jal   0x08b32934
    li    $a1,1
    bnez  $v0,busy
    lui   $t0,PATCH_HI
    jal   0x08b3297c
    nop
    # Avoid the signed counter boundary and the game's negative path.
    lui   $t2,0x7fff
    sltu  $t3,$v0,$t2
    beqz  $t3,back
    lui   $t2,0x08bc
    lw    $t3,-0x6c0($t2)
    addiu $t1,$v0,1
    bne   $t3,$t1,back
    lui   $t2,0x08b4
    lw    $t1,0x5380($t2)
    sw    $v0,20($sp)
    xori  $t1,$t1,1
    sltiu $t4,$t1,2
    beqz  $t4,back
    sll   $t1,$t1,2
    addu  $t1,$t1,$t2
    lw    $a0,0x538c($t1)
    lui   $t3,0x0400
    beq   $a0,$t3,send
    lui   $t4,0x0408
    ori   $t4,$t4,0xc000
    bne   $a0,$t4,back
    nop
send:
    # The selected slot was validated above. Require the other slot to
    # point to the other buffer. No single-buffer or aliased surfaces.
    lw    $t5,0x538c($t2)
    lw    $t6,0x5390($t2)
    lui   $t7,0x0008
    xor   $t5,$t5,$t6
    ori   $t7,$t7,0xc000
    bne   $t5,$t7,back
    nop
    sw    $a0,16($sp)
    jal   0x08865c90
    li    $a1,1
    bnez  $v0,disable
    lui   $t0,PATCH_HI
    # If vblank raced the call, fall back to the full VBlank wait.
    jal   0x08b3297c
    nop
    lw    $t1,20($sp)
    lui   $t0,PATCH_HI
    bne   $t1,$v0,disable
    lui   $t2,0x08b4
    lw    $t3,0x5ae8($t2)
    lw    $t4,16($sp)
    sw    $t3,0x39e4($t0)
    sw    $t1,0x39e8($t0)
    lw    $t5,0x39f0($t0)
    sw    $t4,0x39e0($t0)
    addiu $t5,$t5,1
    b     queued
    sw    $t5,0x39f0($t0)
disable:
    li    $t1,1
    sw    $t1,0x39fc($t0)
    b     back
    nop

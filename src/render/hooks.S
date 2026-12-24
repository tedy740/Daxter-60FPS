# Capture completed packets in the order the game emits them.
.set noreorder
.set noat
.section .hooks,"ax",@progbits
#include "camera.S"

# 0x08854dd4 lbu a0,680(s1) / ori a1,zero,0xff. Only for models supporting this effect.
# Extra view of the same tick: keep the current effect sample. Inactive phase 0xff
# and just-triggered phase 0 use -1 / -1, already initialized in the caller.
.org 0x40
hook_draw_phase:
    lui $t0,PATCH_HI
    lw $t1,0x3a00($t0)
    beqz $t1,draw_tick
    lbu $a0,680($s1)
    lw $t1,0x20a0($t0)
    lui $t0,0x08b4
    lw $t0,0x5ae8($t0)
    addiu $t1,$t1,1
    bne $t1,$t0,draw_tick
    nop
    addiu $a0,$a0,-1
    sltiu $a1,$a0,6
    beqz $a1,draw_rest
    lui $a2,0x08b4
    j 0x08854e50
    nop


.org 0x80
hook_world:                          # 08841144
    lui $a2,0x08b4
    lw $a3,0x4e80($a2)
    lui $t0,PATCH_HI
    lw $t1,0x3a0c($t0)
    sltiu $a2,$t1,128
    beqz $a2,1f
    addiu $t1,$t1,1
    sw $t1,0x3a0c($t0)
    sll $t1,$t1,4
    addu $t0,$t0,$t1
    sw $a0,0x0ff0($t0)
    sw $a3,0x0ff4($t0)
    lui $a2,0x08b4
    lw $t1,0x5290($a2)
    sw $t1,0x0ff8($t0)
# Batch cursor updates for the rotation columns of an eye-relative rigid
# model. Translation stays in the original function at 0x0884125c.
# a3 points to the list, a0 points to the 4x4 source. a1 is untouched.
# a2 and t0 are scratch here, t1 is the GE matrix tag.
1:  lui $t0,0x3a00
    lui $t1,0x3b00
    sw $t0,0($a3)
    lw $t0,0($a0)
    lw $a2,4($a0)
    srl $t0,$t0,8
    srl $a2,$a2,8
    or $t0,$t0,$t1
    or $a2,$a2,$t1
    sw $t0,4($a3)
    sw $a2,8($a3)
    lw $t0,8($a0)
    lw $a2,16($a0)
    srl $t0,$t0,8
    srl $a2,$a2,8
    j world_tail
    or $t0,$t0,$t1

.section .worldtail,"ax",@progbits
world_tail:
    or $a2,$a2,$t1
    sw $t0,12($a3)
    sw $a2,16($a3)
    lw $t0,20($a0)
    lw $a2,24($a0)
    srl $t0,$t0,8
    srl $a2,$a2,8
    or $t0,$t0,$t1
    or $a2,$a2,$t1
    sw $t0,20($a3)
    sw $a2,24($a3)
    lw $t0,32($a0)
    lw $a2,36($a0)
    srl $t0,$t0,8
    srl $a2,$a2,8
    or $t0,$t0,$t1
    or $a2,$a2,$t1
    sw $t0,28($a3)
    sw $a2,32($a3)
    lw $t0,40($a0)
    lui $a2,0x08b4
    srl $t0,$t0,8
    addiu $t2,$a3,40
    or $a3,$t0,$t1
    addiu $t0,$t2,-4
    sw $a3,-4($t2)
    j 0x0884125c
    sw $t2,0x4e80($a2)
.section .hooks,"ax",@progbits

.org 0x100
hook_timer:                          # 08859090
    addiu $sp,$sp,-0x70
    lui $a2,PATCH_HI
    sw $a0,0x3a04($a2)
    sw $a1,0x3a08($a2)
    lui $s0,0x08b4
    lw $s0,0x5ae8($s0)
    sw $s0,0x20a0($a2)
    j 0x08859098
    or $s0,$a0,$zero

# Rejoin either the original decision or the idle pose.
.org 0x124
draw_tick:
    j 0x08854ddc
    ori $a1,$zero,0xff
draw_rest:
    j 0x08854e78
    nop

.org 0x140
hook_sync:                           # 08866ed8
    addiu $a0,$a0,2
    lui $a1,PATCH_HI
    lw $a1,0x3a00($a1)
    subu $a0,$a0,$a1
    j 0x08866ee0
    sw $a0,-0x6c0($s1)

.org 0x180
hook_tick:                           # 0887b740
    or $s4,$v0,$zero
    lui $a0,PATCH_HI
    lw $a0,0x3a00($a0)
    beqz $a0,1f
    sltiu $a0,$s4,16
    sltiu $a0,$s4,25
1:  j 0x0887b748
    nop

.org 0x1c0
hook_palette:                        # 088460a8
    sw $a0,0x29c($a1)
    lui $a2,PATCH_HI
    lw $a0,0x3a14($a2)
    sltiu $a0,$a0,32
    beqz $a0,1f
    lw $a0,0x3a14($a2)
    addiu $a0,$a0,1
    sw $a0,0x3a14($a2)
    sll $a0,$a0,4
    addu $a2,$a2,$a0
    lw $a0,0x29c($a1)
    sw $a1,0x3df0($a2)
    sw $a0,0x3df4($a2)
    sw $a3,0x3df8($a2)
1:  lui $a2,0x08b4
    addiu $a2,$a2,0x5730
    j 0x088460b0
    addiu $a0,$a3,0x1c4

# 0x08866d7c originally calls waitPreviousGEList() without arguments.
# Only this path is timed. The original GE call and its mode are unchanged.
.org 0x220
hook_ge:
    addiu $sp,$sp,-32
    sw $ra,28($sp)
    jal 0x08b32b14
    nop
    lui $t0,PATCH_HI
    jal 0x0886bcd8
    sw $v0,0x2000($t0)
    sw $v0,24($sp)
    jal 0x08b32b14
    nop
    lui $t0,PATCH_HI
    sw $v0,0x2004($t0)
    sw $zero,0x20c8($t0)
    nop
    lw $ra,28($sp)
    lw $v0,24($sp)
    jr $ra
    addiu $sp,$sp,32

# 0x08866ee4 normal presentation. Pass original buffer and mode zero.
.org 0x280
hook_present:
    addiu $sp,$sp,-32
    sw $ra,28($sp)
    jal 0x08b32b14
    sw $a0,24($sp)
    lui $t0,PATCH_HI
    sw $v0,0x2008($t0)
    lw $a0,24($sp)
    lw $ra,28($sp)
    addiu $sp,$sp,32
    j 0x08865c90
    or $a1,$zero,$zero

# Keep the original shadow pass and its argument.
.org 0x2ac
hook_shadow:
    j 0x0884b0e8
    lhu $a1,0x248($a0)

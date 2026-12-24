# Enter at the display-list submission site. Run the renderer, restore
# the global pointer, then continue through the GE submission hook.
.set noreorder
.set noat
.section .submit,"ax",@progbits
.globl submit
submit:
    addiu $sp,$sp,-32
    sw    $ra,28($sp)
    sw    $gp,24($sp)
    jal   0x09ff2200
    nop
    lw    $gp,24($sp)
    lw    $ra,28($sp)
    j     0x09ffba00
    addiu $sp,$sp,32

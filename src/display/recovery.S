# Full recovery, entered at arena + 0x2c80 with v0 = arena and
# at = (elapsed < timeout). Only at and v1 are dead at both exits.
.set noreorder
.set noat
.section .recovery,"ax",@progbits
.globl recover
.equ LIGHT,    0x2efc
.equ RECOVERY, 0x2d64

recover:
    addiu $sp,$sp,-16
    beqz $1,resume
     sw $t0,0($sp)

    # Subtract timestamps modulo 2^32. The GE wait must start within
    # the measured interval, and the total must be in [1, 65] ms.
    lw $t0,0x2014($v0)        # previous render end
    lw $1,0x2000($v0)         # start waiting for GE
    lw $v1,0x2004($v0)        # GE completed
    subu $1,$1,$t0
    subu $v1,$v1,$t0
    sltu $1,$v1,$1
    bnez $1,invalid
     addiu $t0,$v1,-1000
    ori $1,$zero,64001
    sltu $1,$t0,$1
    beqz $1,invalid
     lw $t0,LIGHT($v0)

    # Three consecutive intervals no longer than 15 ms.
    sltiu $1,$v1,15001
    bnez $1,record_light
     addiu $t0,$t0,1
    move $t0,$zero
record_light:
    sltiu $1,$t0,3
    beqz $1,resume
     sw $t0,LIGHT($v0)

    # After an interval of at least 17 ms, four consecutive intervals
    # up to 16.5 ms also suffice. State 0 is idle, 1 is armed.
    lw $t0,RECOVERY($v0)
    sltiu $1,$v1,17000
    beqz $1,arm
     sltiu $1,$v1,16501
    beqz $t0,keep
     addiu $t0,$t0,1
    beqz $1,arm
     sltiu $1,$t0,5
    bnez $1,keep
     sw $t0,RECOVERY($v0)

resume:
    sw $zero,LIGHT($v0)
    sw $zero,RECOVERY($v0)
    lw $t0,0($sp)
    j retry          # run the original scene checks
     addiu $sp,$sp,16

arm:
    li $t0,1
    b keep
     sw $t0,RECOVERY($v0)
invalid:
    sw $zero,LIGHT($v0)
    sw $zero,RECOVERY($v0)
keep:
    lw $t0,0($sp)
    j still_held
     addiu $sp,$sp,16

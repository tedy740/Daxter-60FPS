# Presentation scheduler for the 0.99Full ABI. Preserve branch delay slots.
# The shared field offsets correspond to src/render/state.h.
.set noreorder
.set noat
.section .entry,"ax",@progbits
.globl render, retry, still_held

.equ PRESENT,        0x2008
.equ PREVIOUS,       0x200c
.equ END_US,         0x2014
.equ ARMED,          0x2018
.equ SHADOW,         0x2028
.equ STATE,          0x3000
.equ ACTIVE,         0x3004
.equ SEEN,           0x3008
.equ REJECTED,       0x3014
.equ REASON,         0x301c
.equ MODE,           0x303c
.equ FAST,           0x3a00
.equ WORLDS,         0x3a0c
.equ VIEWS,          0x3a10
.equ SKINS,          0x3a14
.equ LAST_VIEWS,     0x3a30
.equ LAST_WORLDS,    0x3a34
.equ LAST_SKINS,     0x3a38
.equ FAILURES,       0x3a70
.equ LAST_TICK,      0x3aa0
.equ LAST_FAST,      0x3aa4
.equ MISSING,        0x3ac8
.equ DEBT,           0x3ad0
.equ HOLD,           0x3ad4
.equ SINCE,          0x3ad8
.equ WAIT_US,        0x3adc
.equ STABLE,         0x3ae0
.equ ENTRIES,        0x3ae4
.equ HELD,           0x3ae8
.equ RESUMES,        0x3aec
.equ PENDING,        0x3af0
.equ BUSY_AGE,       0x3af4
.equ PRESSURE,       0x3afc
.equ NOW_US,         0x5ad8
.equ STEP_US,        0x5af8

# Check the capture signature before advancing either history or deadlines.
render:
    addiu  $sp,$sp,-24
    sw     $ra,20($sp)
    sw     $s0,16($sp)
    lui    $1,0xda60
    ori    $1,$1,0x6002
    lui    $s0,PATCH_HI
    ori    $v0,$s0,STATE
    lw     $v0,0($v0)
    bne    $v0,$1,done
    nop

# Save the presentation timestamp for the GE deadline check.
    lw     $a1,PRESENT($s0)
    sw     $zero,ARMED($s0)
    sw     $a1,PREVIOUS($s0)
    lui    $v1,0x8bc
    lw     $v1,-1728($v1)
    lw     $a0,FAST($s0)
    beqz   $a0,pacing_entry
    nop
    lw     $a0,LAST_FAST($s0)
pacing_entry:
    j      pacing
    nop

.org 0x340

# v1 = display target, a0 = fast on two consecutive submissions.
pacing:
    lui    $1,0x8b4
    ori    $1,$1,STEP_US
    lw     $v0,0($1)
    lui    $1,PATCH_HI
    ori    $a1,$1,LAST_TICK
    lw     $a1,0($a1)
    ori    $a2,$1,BUSY_AGE
    lw     $a3,0($a2)
    beqz   $a3,check_continuity
    nop
    addiu  $1,$a3,-1
    bnez   $a0,measure_gap
    sw     $1,0($a2)
    j      decay_pressure
    nop
check_continuity:
    bnez   $a0,measure_gap
    nop
decay_pressure:
    lui    $1,PATCH_HI
    ori    $1,$1,PRESSURE
    lw     $v0,0($1)
    beqz   $v0,fresh
    nop
    addiu  $a0,$v0,-1
    j      set_pressure
    addiu  $v0,$zero,1
fresh:
    j      save_frame
    addiu  $v0,$zero,1

# Reserved entry in the published layout. Normal flow jumps to measure_gap.
    lui    $1,0x8b4
    ori    $1,$1,STEP_US
    lw     $v0,0($1)
    lui    $1,PATCH_HI
    ori    $1,$1,LAST_TICK
    lw     $a1,0($1)

# Add pressure for a gap of 2 to 4 refresh periods or a 25 to 100 ms step.
measure_gap:
    subu   $1,$v1,$a1
    addiu  $1,$1,-2
    sltiu  $1,$1,3
    bnez   $1,over_budget
    nop
    addiu  $1,$v0,-25000
    lui    $v0,0x1
    ori    $v0,$v0,0x24f7
    sltu   $1,$v0,$1
    beqz   $1,over_budget
    nop
    lui    $1,PATCH_HI
    ori    $1,$1,PRESSURE
    lw     $v0,0($1)
    beqz   $v0,no_pressure
    nop
    j      apply_pressure
    addiu  $v0,$v0,-1
over_budget:
    lui    $1,PATCH_HI
    ori    $v0,$1,BUSY_AGE
    addiu  $a0,$zero,90
    sw     $a0,0($v0)
    ori    $1,$1,PRESSURE
    lw     $1,0($1)
    addiu  $v0,$1,3

# Pressure reaches 21 after seven consecutive slow frames.
apply_pressure:
    lui    $a0,PATCH_HI
    ori    $1,$a0,PRESSURE
    sw     $v0,0($1)
    sltiu  $1,$v0,21
    bnez   $1,save_frame
    addiu  $v0,$zero,0
    ori    $1,$a0,DEBT
    addiu  $v0,$zero,25
    sw     $v0,0($1)
    addiu  $v0,$zero,0
    addiu  $a0,$zero,0
set_pressure:
    lui    $1,PATCH_HI
    ori    $1,$1,PRESSURE
    sw     $a0,0($1)
save_frame:
    lui    $a0,PATCH_HI
    ori    $a1,$a0,FAST
    j      save_tick
    nop

.org 0x508

# The hold uses modular microsecond timestamps. recovery.S can end it early.
save_tick:
    ori    $1,$a0,LAST_TICK
    sw     $v1,0($1)
    ori    $1,$a0,LAST_FAST
    lw     $v1,0($a1)
    sw     $v1,0($1)
    ori    $1,$a0,SEEN
    lw     $v1,0($1)
    addiu  $v1,$v1,1
    sw     $v1,0($1)
    ori    $1,$a0,HOLD
    lui    $a0,0x8b4
    ori    $v1,$a0,NOW_US
    lw     $v1,0($v1)
    lw     $1,0($1)
    beqz   $1,check_debt
    nop
    lui    $v0,PATCH_HI
    ori    $1,$v0,SINCE
    lw     $1,0($1)
    subu   $1,$v1,$1
    ori    $v1,$v0,WAIT_US
    lw     $v1,0($v1)
    j      recover
    sltu   $1,$1,$v1
    nop
retry:
    ori    $1,$v0,HOLD
    sw     $zero,0($1)
    ori    $1,$v0,PENDING
    addiu  $v0,$zero,1
    j      try_update
    sw     $v0,0($1)

# A transition from the original cadence does not count towards overload.
check_debt:
    beqz   $v0,measure_step
    nop
    lui    $1,PATCH_HI
    ori    $v0,$1,DEBT
    sw     $zero,0($v0)
    ori    $1,$1,STABLE
    j      try_update
    sw     $zero,0($1)

# Charge four units for a long step and repay one on a short step.
measure_step:
    ori    $1,$a0,STEP_US
    lw     $1,0($1)
    lui    $a0,PATCH_HI
    ori    $a1,$a0,DEBT
    lw     $v0,0($a1)
    sltiu  $1,$1,25000
    bnez   $1,on_time
    nop
    addiu  $1,$v0,4
    sw     $1,0($a1)
    ori    $v0,$a0,STABLE
reset_count:
    j      check_limit
    sw     $zero,0($v0)
on_time:
    beqz   $v0,stable
    nop
    lui    $1,PATCH_HI
    ori    $1,$1,DEBT
    addiu  $v0,$v0,-1
    sw     $v0,0($1)

# Reset the wait after 180 consecutive stable frames.
stable:
    lui    $v0,PATCH_HI
    ori    $a0,$v0,STABLE
    lw     $a1,0($a0)
    sltiu  $1,$a1,180
    beqz   $1,check_limit
    nop
    addiu  $1,$a1,1
    sw     $1,0($a0)
    addiu  $a0,$zero,180
    bne    $1,$a0,check_limit
    nop
    j      reset_count
    ori    $v0,$v0,WAIT_US
check_limit:
    lui    $v0,PATCH_HI
    ori    $a0,$v0,DEBT
    lw     $1,0($a0)
    sltiu  $1,$1,24
    beqz   $1,enter_hold
    nop

# Only a verified scene can reactivate interpolation.
try_update:
    jal    update
    nop
    bnez   $v0,reject
    nop
    lui    $v0,PATCH_HI
    ori    $1,$v0,WORLDS
    lw     $1,0($1)
    sltiu  $1,$1,32
    bnez   $1,check_resume
    nop
    ori    $1,$v0,SKINS
    lw     $1,0($1)
    sltiu  $1,$1,3
    bnez   $1,check_resume
    nop
    lui    $v1,PATCH_HI
    ori    $1,$v1,VIEWS
    lw     $1,0($1)
    sltiu  $1,$1,12
    beqz   $1,busy
    nop
    ori    $1,$v1,BUSY_AGE
    lw     $1,0($1)
    beqz   $1,check_resume
    nop
busy:
    ori    $1,$v1,BUSY_AGE
    addiu  $v1,$zero,90
    sw     $v1,0($1)
check_resume:
    ori    $1,$v0,PENDING
    lw     $1,0($1)
    beqz   $1,accept
    nop
    lui    $1,PATCH_HI
    ori    $v0,$1,PENDING
    sw     $zero,0($v0)
    ori    $1,$1,RESUMES
    lw     $v0,0($1)
    addiu  $v0,$v0,1
    sw     $v0,0($1)
accept:
    lui    $1,PATCH_HI
    ori    $v0,$1,REASON
    sw     $zero,0($v0)
    ori    $1,$1,FAST
    addiu  $v0,$zero,1
    j      finish
    sw     $v0,0($1)

# Back off for 500 ms on the first failure and up to 1 s thereafter.
enter_hold:
    sw     $zero,0($a0)
    ori    $1,$v0,PRESSURE
    sw     $zero,0($1)
    ori    $1,$v0,HOLD
    addiu  $a0,$zero,1
    sw     $a0,0($1)
    ori    $1,$v0,SINCE
    sw     $v1,0($1)
    ori    $1,$v0,WAIT_US
    lw     $v0,0($1)
    beqz   $v0,first_hold
    nop
    lui    $1,0xf
    ori    $1,$1,0x423f
    sltu   $1,$1,$v0
    bnez   $1,count_hold
    nop
    j      save_wait
    sll    $v0,$v0,0x1
no_pressure:
    j      save_frame
    addiu  $v0,$zero,0
first_hold:
    lui    $1,0x7
    ori    $v0,$1,0xa120
save_wait:
    lui    $1,PATCH_HI
    ori    $1,$1,WAIT_US
    sw     $v0,0($1)
count_hold:
    lui    $1,PATCH_HI
    ori    $1,$1,ENTRIES
    lw     $v0,0($1)
    addiu  $v0,$v0,1
    sw     $v0,0($1)

# During a hold the game runs at its normal cadence. Invalidate history.
still_held:
    lui    $1,PATCH_HI
    ori    $v0,$1,HELD
    lw     $v1,0($v0)
    addiu  $v1,$v1,1
    sw     $v1,0($v0)
    ori    $v0,$1,MODE
    sw     $zero,0($v0)
    ori    $1,$1,MISSING
    sw     $zero,0($1)
    addiu  $v0,$zero,12
reject:
    lui    $v1,PATCH_HI
    ori    $1,$v1,REASON
    sw     $v0,0($1)
    ori    $1,$v1,ACTIVE
    sw     $zero,0($1)
    ori    $1,$v1,REJECTED
    lw     $a0,0($1)
    addiu  $a0,$a0,1
    sw     $a0,0($1)
    ori    $1,$v1,MISSING
    sw     $zero,0($1)
    sltiu  $1,$v0,12
    ori    $a0,$v1,FAST
    ori    $a1,$v1,SHADOW
    sw     $zero,0($a1)
    beqz   $1,finish
    sw     $zero,0($a0)
    ori    $1,$v1,FAILURES
    sll    $v0,$v0,0x2
    addu   $1,$v0,$1
    lw     $v0,0($1)
    addiu  $v0,$v0,1
    sw     $v0,0($1)

# Expose capture counts to the mount pass and clear them for the next list.
finish:
    lui    $s0,PATCH_HI
    ori    $1,$s0,LAST_VIEWS
    ori    $v0,$s0,VIEWS
    lw     $v1,0($v0)
    sw     $v1,0($1)
    ori    $1,$s0,LAST_WORLDS
    ori    $v1,$s0,WORLDS
    lw     $a0,0($v1)
    sw     $a0,0($1)
    ori    $1,$s0,LAST_SKINS
    ori    $a0,$s0,SKINS
    lw     $a1,0($a0)
    lui    $a2,0x8b3
    sw     $a1,0($1)
    ori    $t9,$a2,0x2b14
    sw     $zero,0($a0)
    sw     $zero,0($v0)
    jalr   $t9
    sw     $zero,0($v1)
    ori    $1,$s0,ARMED
    ori    $v1,$s0,END_US
    addiu  $a0,$zero,1
    sw     $v0,0($v1)
    sw     $a0,0($1)
done:
    lw     $s0,16($sp)
    lw     $ra,20($sp)
    jr     $ra
    addiu  $sp,$sp,24

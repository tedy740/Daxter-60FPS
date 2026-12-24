# Enter from the empty-group guard at +0xac38. Walk an interval without
# callbacks or writes. Unrecognized layouts return to the outer loop.
.set noreorder
.set noat
.text
    addiu   $t0,$s1,1                 # first unprocessed group
    sltu    $t1,$t0,$s3
    beqz    $t1,ordinary
    lui     $t2,0x08bd
    ori     $t2,$t2,0xbd08            # scene header at 0882de38
    bne     $s0,$t2,ordinary
    srl     $t1,$s3,16
    bnez    $t1,ordinary
    lw      $t2,8($s0)
    lw      $t8,0($s0)               # table of 28-byte records
    sltu    $t1,$t2,$s3
    bnez    $t1,ordinary
    lw      $t9,4($s0)               # MSB-first visibility mask, optional
    or      $t1,$t8,$t9
    andi    $t1,$t1,3
    bnez    $t1,ordinary
    lui     $a0,0x08be                # exclude text and scene globals
    lui     $a1,ARENA_HI              # exclusive heap limit
    sltu    $t1,$t8,$a0
    bnez    $t1,ordinary
    sltu    $t1,$a1,$t8
    bnez    $t1,ordinary
    sll     $t2,$s3,5
    sll     $t3,$s3,2
    subu    $t2,$t2,$t3
    addu    $a2,$t8,$t2              # one past last record
    sltu    $t1,$a1,$a2
    bnez    $t1,ordinary
    addiu   $t2,$sp,64
    addiu   $t3,$sp,-128
    sltu    $t1,$t8,$t2
    sltu    $a3,$t3,$a2
    and     $t1,$t1,$a3
    bnez    $t1,ordinary
    addiu   $t1,$s3,-1
    beqz    $t9,dense
    srl     $t1,$t1,5
    sltu    $a3,$t9,$a0
    bnez    $a3,ordinary
    sltu    $a3,$a1,$t9
    bnez    $a3,ordinary
    sll     $t1,$t1,2
    addu    $t5,$t9,$t1              # address of last mask word
    sltu    $a3,$t5,$a1
    beqz    $a3,ordinary
    sltu    $t1,$t9,$t2
    sltu    $a3,$t5,$t3
    sltu    $t1,$a3,$t1
    bnez    $t1,ordinary              # mask hits the caller's stack
    sltu    $t1,$t9,$a2
    sltu    $a3,$t5,$t8
    sltu    $t1,$a3,$t1
    bnez    $t1,ordinary              # mask aliases record table
    srl     $t1,$t0,5
    lw      $t2,0($t9)
    sll     $a3,$t1,5                 # aligned group index
    beqz    $t2,dense                 # zero first word disables filtering
    sll     $t1,$t1,2

    addu    $t4,$t9,$t1              # first word cursor
    sll     $t1,$a3,5
    sll     $t2,$a3,2
    subu    $t1,$t1,$t2
    addu    $t8,$t8,$t1              # first record in word
    addiu   $t2,$zero,-1
    subu    $t3,$zero,$s3
    sllv    $t6,$t2,$t3              # trailing mask, full if s3 % 32 == 0
    lw      $t7,0($t4)
    srlv    $t2,$t2,$t0
    b       check_end
    and     $t7,$t7,$t2              # remove consumed prefix

advance:
    beq     $t4,$t5,done
    addiu   $t4,$t4,4
    lw      $t7,0($t4)
    addiu   $t8,$t8,896              # 32 records
    addiu   $a3,$a3,32
check_end:
    beql    $t4,$t5,test
    and     $t7,$t7,$t6
test:
    beqz    $t7,advance
    clz     $t0,$t7
candidate:
    sll     $t1,$t0,5
    sll     $t2,$t0,2
    subu    $t1,$t1,$t2
    addu    $t1,$t8,$t1
    lhu     $t2,2($t1)               # only read a visible candidate
    srlv    $t3,$s6,$t0              # s6=0x80000000 at 0882ca08
    bnez    $t2,found
    xor     $t7,$t7,$t3
    bnez    $t7,candidate
    clz     $t0,$t7
    b       advance
    nop
found:
    addu    $s1,$a3,$t0
    b       dispatch
    or      $s4,$zero,$t1

# No mask. No speculative load after the last in-range record.
dense:
    addiu   $s1,$s1,1
    addiu   $s4,$s4,28
scan:
    lhu     $t2,2($s4)
    addiu   $t1,$s1,1
    bnez    $t2,dispatch
    nop
    addiu   $s4,$s4,28
    bne     $t1,$s3,scan
    or      $s1,$zero,$t1
done:
    # As in the original zero-bit skip: reload scene count and advance
    # intervals. s4 is reloaded at 0882ca10 before its next use.
    j       0x0882cac4
    or      $s1,$zero,$s3
dispatch:
    # The first nonempty record goes through the same full sphere routine.
    # ra still points to 0882ca9c, the parent's original continuation.
    addiu   $a0,$s4,8
    j       SCENE
    or      $a1,$zero,$s7
ordinary:
    jr      $ra
    nop

# The CPU owns the GE list cursor. Write each packet in order before
# publishing its final cursor. No draw submission happens inside a packet.
# Pad only retired instructions. Unmarked words stay in place.

.macro axis src, dst
    lw      $t0, \src($a0)
    srl     $t0, $t0, 8
    or      $t0, $t0, $a1
    sw      $t0, \dst($a3)
.endm

# Convert twelve floats to GE commands by retaining the high 24 bits.
patch 0x08840efc
    lui     $t0, 0x100
    sw      $a1, 0($a3)
    addu    $a1, $a1, $t0
    axis    0, 4
    axis    4, 8
    axis    8, 12
    axis    16, 16
    axis    20, 20
    axis    24, 24
    axis    32, 28
    axis    36, 32
    axis    40, 36
    axis    48, 40
    axis    52, 44
    lw      $a0, 56($a0)
    addiu   $t0, $a3, 44
    srl     $a0, $a0, 8
    addiu   $t1, $a3, 48
    or      $a0, $a1, $a0
    addiu   $a1, $a3, 52
    addiu   $a3, $a3, 48
    sw      $a0, 0($a3)
    jr      $ra
    sw      $a1, 0x4e80($a2)
    .fill   33, 4, 0
endpatch

patch 0x08841144
    j       ARENA + 0x2880
    nop
endpatch

# Emit a five-word packet from the selected scratch record.
patch 0x08841520
    lui     $a2, 1
    sw      $a0, 0($t0)
    lw      $t1, 0x80($a2)
    lui     $t3, 0x1300
    srl     $t2, $t1, 8
    andi    $t1, $t1, 255
    lui     $v0, 0x100
    or      $t2, $t2, $t3
    or      $t1, $t1, $v0
    sw      $t2, 4($t0)
    sw      $t1, 8($t0)
    lw      $a0, 0x7c($a2)
    lui     $a2, 0x400
    or      $a0, $a0, $a2
    lw      $a2, 0x4e60($a3)
    srl     $a1, $a1, 8
    sll     $a2, $a2, 16
    or      $a1, $a1, $t3
    or      $a0, $a0, $a2
    sw      $a0, 12($t0)
    addiu   $a0, $t0, 16
    addiu   $a2, $t0, 20
    addiu   $t0, $t0, 12
    move    $t1, $t0
    sw      $a1, 0($a0)
    jr      $ra
    sw      $a2, 0x4e80($a3)
    .fill   12, 4, 0
endpatch

# Publish the first word before tail-calling the nested packet writer.
patch 0x088415bc
    move    $t2, $t0
    srl     $t0, $t0, 8
    lui     $t1, 0x1300
    or      $t0, $t0, $t1
    lui     $t1, 0x08b4
    lw      $t3, 0x4e80($t1)
    lui     $v0, 1
endpatch
patch 0x088415dc
    sw      $t0, 0($t3)
    move    $t0, $v0
    sw      $zero, 0x7c($v0)
    sltiu   $t3, $a1, -1
    beq     $t3, $zero, simple
    sw      $zero, 0x80($v0)
    addu    $a1, $a1, $a2
    sll     $a1, $a1, 3
    addu    $a1, $a1, $v0
    lw      $a2, 0x90($a1)
    lw      $a1, 0x94($a1)
    sw      $a2, 0x7c($v0)
    beq     $a2, $zero, simple
    sw      $a1, 0x80($v0)
    sw      $v1, 0x4e80($t1)
    j       0x0884150c
    move    $a1, $t2
simple:
    move    $a0, $v1
    lui     $a1, 0xa00
    addiu   $a2, $v1, 4
    or      $a1, $a3, $a1
    sw      $a1, 0($v1)
    jr      $ra
    sw      $a2, 0x4e80($t1)
    .fill   15, 4, 0
endpatch

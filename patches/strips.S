# Branch directly on the VFPU aggregate bits. Keep the existing
# compare order and leave untouched delay slots in the executable.
resume strip_accept, 0x08847c68
resume strip_return, 0x08847c74
patch 0x08847bc8
    bvt     5, strip_return
endpatch
patch 0x08847bd4
    bvt     4, strip_edge
endpatch
patch 0x08847bdc
    vcmp.t  LE, C210, C710
    bvt     4, strip_edge
    nop
    vcmp.t  LE, C200, C710
    bvt     4, strip_edge
    nop
    vcmp.t  LE, C230, C710
    bvf     4, strip_return
    nop
strip_edge:
    bvt     5, strip_return
    .space  32                    # Dot products for the first two planes
    bvt     4, strip_accept
    .space  20                    # Third plane
    bvt     4, strip_accept
endpatch
patch 0x08847c44
    vdot.q  S720, C530, C100
    vdot.q  S721, C530, C110
    vdot.q  S722, C530, C120
    vcmp.t  LE, C130, C710
    bvt     4, strip_accept
    .space  36                    # Last test and return
endpatch

# Reuse a single index for both stores. Test the queue cap only on
# accepted triangles. Winding alternates even across rejected triangles.
resume triangle_test, 0x08847d2c
patch 0x08847d14
    beqz    $a0, strip_done
endpatch
patch 0x08847d34
    beqzl   $v0, triangle_next
endpatch
patch 0x08847d3c
    lw      $t3, -504($t2)
    sltiu   $a0, $t3, 512
    beqz    $a0, strip_done
endpatch
patch 0x08847d4c
    sll     $v0, $t3, 3
    addu    $v0, $v0, $t1
    sw      $a0, 0($v0)
    addiu   $t3, $t3, 1
    sw      $t3, -504($t2)
    sw      $a1, 4($v0)
    addiu   $a3, $a3, 20
triangle_next:
    sltu    $a0, $a3, $a2
    bnez    $a0, triangle_test
    subu    $a1, $t0, $a1
strip_done:
    lw      $ra, 16($sp)
    jr      $ra
    addiu   $sp, $sp, 32
endpatch

# The known scene caller can use the fused traversal.
patch 0x08848498
    jal     ARENA + 0x9000
endpatch

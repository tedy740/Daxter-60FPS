# Redirect only the listed instructions. Single-word edits retain the
# delay slot at the call site. Full always runs the shadow caster.
patch 0x0884b290
    jal     ARENA + 0x2aac          # Shadow pass
    nop
endpatch
patch 0x08850168
    j       ARENA + 0xb600          # Weighted vertex pairs
endpatch
patch 0x08854dd4
    j       ARENA + 0x2840          # Effect phase
    nop
endpatch
patch 0x08859090
    j       ARENA + 0x2900          # Draw timer
    nop
endpatch

# A completed list may be presented during preparation of the next one.
patch 0x08863174
    jal     ARENA + 0x0d80          # Shadow queue preparation
    nop
endpatch
patch 0x08863294
    jal     ARENA + 0x1d40          # Actor pass
    nop
endpatch
patch 0x08866d7c
    jal     ARENA + 0x2a20          # Wait for the previous GE list
endpatch
patch 0x08866e68
    j       ARENA + 0x2100          # Check VBlank before waiting
    nop
endpatch
patch 0x08866ed8
    j       ARENA + 0x2940          # Next presentation deadline
    nop
endpatch
patch 0x08866ee4
    jal     ARENA + 0x2a80          # Submit the completed buffer
    nop
endpatch
patch 0x08869d38
    j       ARENA + 0x2800          # View capture
    nop
endpatch
patch 0x0886bdc0
    jal     ARENA + 0x0300          # GE list submission
endpatch

# Depth and color/depth clears share one fixed packet. The stencil
# caller keeps its own path.
patch 0x0886f778
    jal     ARENA + 0xb000
endpatch
patch 0x0886f8e8
    jal     ARENA + 0xb000
endpatch
patch 0x0887b740
    j       ARENA + 0x2980          # Tick gate
    nop
endpatch

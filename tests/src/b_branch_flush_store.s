# Milestone B: Taken-branch flush with sw/sh/sb stores in shadow (+1 and +2)
    lui  x20, 2              # 0x2000 data base
    addi x1, x0, 0x123
    addi x2, x0, 0x456
    addi x3, x0, 0x777
    sw   x1, 0(x20)          # [0x2000] = 0x123
    sw   x2, 4(x20)          # [0x2004] = 0x456

    # Taken beq with sw in shadow +1 and sh in shadow +2
    beq  x1, x1, after_1
    sw   x3, 0(x20)          # MUST NOT execute or cause STRAY
    sh   x3, 4(x20)          # MUST NOT execute or cause STRAY
after_1:
    lw   x10, 0(x20)         # must still be 0x123
    lw   x11, 4(x20)         # must still be 0x456

    # Taken blt with sb in shadow +1 and sw in shadow +2
    addi x4, x0, -5
    blt  x4, x1, after_2
    sb   x3, 0(x20)          # MUST NOT execute
    sw   x3, 4(x20)          # MUST NOT execute
after_2:
    lw   x12, 0(x20)         # must still be 0x123
    lw   x13, 4(x20)         # must still be 0x456

    # Store right BEFORE taken branch MUST commit while shadow store MUST NOT
    addi x5, x0, 0x2a
    sw   x5, 8(x20)          # older store: MUST commit
    bne  x1, x2, after_3
    sw   x3, 8(x20)          # shadow +1 store: MUST NOT commit
    sb   x3, 8(x20)          # shadow +2 store: MUST NOT commit
after_3:
    lw   x14, 8(x20)         # must be 0x2a
    ecall

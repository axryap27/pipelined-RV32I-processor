# Milestone B: Taken-branch flush with loads (including misaligned load) in shadow
    lui  x20, 2              # 0x2000
    addi x1, x0, 0x111
    addi x2, x0, 0x222
    addi x3, x0, 0x333
    sw   x1, 0(x20)
    sw   x2, 4(x20)

    # Taken branch with aligned lw in shadow +1 and lh in shadow +2 clobbering x3
    beq  x1, x1, t1
    lw   x3, 0(x20)          # shadow +1: must not overwrite x3
    lh   x2, 4(x20)          # shadow +2: must not overwrite x2
t1:
    add  x10, x3, x2         # must be 0x333 + 0x222

    # Taken branch with MISALIGNED lw in shadow +1 (must NOT fault!)
    addi x4, x0, 5
    bne  x4, x0, t2
    lw   x11, 2(x20)         # misaligned shadow +1: must be squashed
    lh   x12, 1(x20)         # misaligned shadow +2: must be squashed
t2:
    addi x13, x10, 1
    ecall

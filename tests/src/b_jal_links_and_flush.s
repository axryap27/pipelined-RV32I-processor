# Milestone B: jal link register writes (WB->ID), shadow flush, and nested call/return
    lui  x20, 2              # 0x2000
    addi x10, x0, 10
    addi x11, x0, 0x555
    sw   x10, 0(x20)

    # Call fn_add via jal x1; fn_add adds 7 to x10 and returns to addi x10, x10, 1
    jal  x1, fn_add
    addi x10, x10, 1         # executed after return (x10 becomes 18, NOT 11 before call!)
    # Unconditional jal x5 with shadow store & ALU that must NEVER execute:
    jal  x5, skip_shadow
    sw   x11, 0(x20)         # shadow +1: MUST NOT execute
    addi x10, x0, -1         # shadow +2: MUST NOT execute
skip_shadow:
    # Immediate read of link register x5 at target (WB->ID bypass)
    addi x6, x5, 0
    lw   x12, 0(x20)         # must still be 10

    # jal writing x0 must not modify x0
    jal  x0, after_x0
    addi x10, x0, -2
    sw   x11, 0(x20)
after_x0:
    add  x13, x0, x10

    # Call leaf function via jal x1 and return via jalr x0, x1, 0
    jal  x1, leaf_fn
    addi x14, x10, 5
    ecall

fn_add:
    addi x10, x10, 7
    jalr x0, x1, 0
    sw   x11, 0(x20)         # shadow +1 behind jalr return: MUST NOT execute
    addi x10, x0, -9         # shadow +2 behind jalr return: MUST NOT execute

leaf_fn:
    addi x15, x1, 0          # read link register x1 immediately on entry
    addi x10, x10, 3
    jalr x0, x1, 0
    addi x10, x0, -8
    sw   x11, 0(x20)

# Milestone B: Illegal instructions (0x0, ecall, mul) in jal and jalr shadows
    lui  x20, 2
    la   x5, tgt_jalr
    sw   x5, 0(x20)

    # jal with 0x00000000 at +1 and ecall at +2
    jal  x1, tgt_jal
    .word 0x00000000
    ecall
tgt_jal:
    addi x2, x1, 0

    # jalr right after lw (load-use stall!) with ecall at +1 and mul at +2
    lw   x6, 0(x20)
    jalr x3, x6, 0
    ecall
    .word 0x022081b3
tgt_jalr:
    addi x4, x3, 7
    ecall

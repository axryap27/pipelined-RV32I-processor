# Milestone B: Illegal instructions (0x0, ecall, mul, ebreak) in taken branch shadow
    addi x1, x0, 10
    addi x2, x0, 20

    # Shadow +1 = all-zero illegal, Shadow +2 = ecall
    beq  x1, x1, ok_1
    .word 0x00000000
    ecall
ok_1:
    addi x3, x1, 1

    # Shadow +1 = ecall, Shadow +2 = mul (M-ext illegal)
    bne  x1, x2, ok_2
    ecall
    .word 0x022081b3
ok_2:
    addi x4, x3, 2

    # Shadow +1 = ebreak, Shadow +2 = fence
    blt  x1, x2, ok_3
    .word 0x00100073
    .word 0x0000000f
ok_3:
    addi x5, x4, 3

    # Taken branch right after ALU result with illegal in shadow +1 and +2
    add  x6, x1, x2          # x6 = 30
    bgeu x6, x2, ok_4
    .word 0x00000000
    .word 0x00000073
ok_4:
    addi x7, x6, 4
    ecall

# Milestone B: jalr base register from load (dist 0 load-use stall, dist 1, dist 2, rd==rs1)
    lui  x20, 2              # 0x2000 jump table base
    addi x19, x0, 0x666
    sw   x0, 32(x20)

    # Populate jump table in data memory at 0x2000, 0x2004, 0x2008, 0x200c
    la   x1, jt_0
    sw   x1, 0(x20)
    la   x1, jt_1
    sw   x1, 4(x20)
    la   x1, jt_2
    sw   x1, 8(x20)
    la   x1, jt_3
    sw   x1, 12(x20)

    # Case 1: lw -> jalr at distance 0 (load-use stall required)
    lw   x5, 0(x20)
    jalr x6, x5, 0
    sw   x19, 32(x20)        # shadow +1: MUST NOT execute
    addi x6, x0, -1          # shadow +2: MUST NOT execute

jt_0:
    addi x10, x6, 0          # read link x6
    # Case 2: lw -> jalr at distance 0 with rd == rs1
    lw   x7, 4(x20)
    jalr x7, x7, 0
    sw   x19, 32(x20)
    addi x7, x0, -2

jt_1:
    addi x11, x7, 0          # read new link x7
    # Case 3: lw -> jalr at distance 1 (MEM/WB -> EX)
    lw   x8, 8(x20)
    addi x12, x0, 55
    jalr x9, x8, 0
    addi x12, x0, -3
    sw   x19, 32(x20)

jt_2:
    add  x13, x9, x12
    # Case 4: lhu -> jalr at distance 0 (code addresses < 0x2000 fit in 16-bit unsigned)
    lhu  x14, 12(x20)
    jalr x15, x14, 0
    sw   x19, 32(x20)
    addi x15, x0, -4

jt_3:
    lw   x16, 32(x20)        # must be 0
    add  x17, x15, x16
    ecall

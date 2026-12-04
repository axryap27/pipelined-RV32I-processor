# Milestone B: jalr with ALU forwarding, odd LSB clearing, rd==rs1, and shadow flush
    lui  x20, 2              # 0x2000
    addi x19, x0, 0x777
    sw   x0, 0(x20)

    # Compute target via la (auipc + addi) and jalr immediately (dist 0 EX/MEM->EX)
    la   x5, tgt_1
    jalr x1, x5, 0
    sw   x19, 0(x20)         # shadow +1: MUST NOT execute
    addi x18, x0, 99         # shadow +2: MUST NOT execute

tgt_1:
    # Verify link register x1 immediately and memory untouched
    addi x6, x1, 0
    lw   x7, 0(x20)          # must be 0

    # jalr with odd LSB (target + 1) forwarded from addi (EX/MEM->EX) and rd == rs1
    la   x8, tgt_2
    addi x8, x8, 1           # odd address; bit 0 must be cleared by jalr
    jalr x8, x8, 0           # rd == rs1 == x8: target uses old x8, rd receives PC+4
    sw   x19, 0(x20)         # shadow +1: MUST NOT execute
    addi x8, x0, -1          # shadow +2: MUST NOT execute

tgt_2:
    # Read new link value in x8 immediately
    addi x9, x8, 4
    # jalr with MEM/WB->EX forwarding (dist 1)
    la   x10, tgt_3
    addi x11, x0, 123
    jalr x2, x10, 0
    addi x11, x0, -5
    sw   x19, 0(x20)

tgt_3:
    add  x12, x2, x11
    lw   x13, 0(x20)
    ecall

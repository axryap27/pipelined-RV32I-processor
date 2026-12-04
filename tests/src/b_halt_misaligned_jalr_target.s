# Milestone B: Precise halt on misaligned jalr target from load (bit 0 cleared -> bit 1 still 1)
    lui  x20, 2              # 0x2000
    addi x1, x0, 0x33
    addi x2, x0, 0x44
    addi x3, x0, 0x103       # (0x103 + 0) & ~1 = 0x102 -> misaligned!
    sw   x3, 0(x20)          # store misaligned target into memory
    sw   x1, 4(x20)          # older store: MUST commit
    lw   x5, 0(x20)          # load 0x103 (load-use stall into jalr)
    jalr x6, x5, 0           # target = 0x102 -> misaligned fetch halt; MUST NOT write x6
    sw   x2, 4(x20)          # younger store: MUST be squashed
    addi x7, x0, 0x88        # younger ALU: MUST be squashed
    ecall

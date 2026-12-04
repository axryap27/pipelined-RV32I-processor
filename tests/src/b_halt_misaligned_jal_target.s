# Milestone B: Precise halt on misaligned jal target (older sw commits, rd & younger sw suppressed)
    lui  x20, 2              # 0x2000
    addi x1, x0, 0x42
    addi x2, x0, 0x99
    addi x5, x0, 0x111
    sw   x1, 0(x20)          # older store: MUST commit
    .word 0x006002ef    # jal x5, +6 -> misaligned fetch halt; MUST NOT write x5
    sw   x2, 0(x20)          # younger store: MUST be squashed
    addi x6, x0, 0x77        # younger ALU: MUST be squashed
    ecall

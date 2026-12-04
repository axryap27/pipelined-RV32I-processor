# Milestone B: Branches immediately after ALU results (EX/MEM->EX, MEM/WB->EX, WB->ID)
    addi x1, x0, 10
    addi x2, x0, -5
    addi x3, x0, 10
    addi x4, x0, 0

    # Dist 0 (EX/MEM -> EX) on rs1: beq taken
    add  x5, x1, x2          # x5 = 5
    beq  x5, x1, fail_lbl    # 5 != 10 (not taken)
    addi x6, x0, 5
    beq  x5, x6, ok_1        # 5 == 5 (taken, rs2 dist 0)
    addi x30, x0, 0x111
ok_1:
    # Dist 0 on rs1: bne taken, then bne not taken
    sub  x7, x1, x3          # x7 = 0
    bne  x7, x4, fail_lbl    # 0 == 0 (not taken)
    addi x7, x7, 1           # x7 = 1
    bne  x7, x4, ok_2        # 1 != 0 (taken)
    addi x30, x0, 0x222
ok_2:
    # Signed blt / bge with EX/MEM->EX on rs1 and MEM/WB->EX on rs2
    addi x8, x0, -12         # WB->EX for branch below
    addi x9, x0, 3           # EX/MEM->EX for branch below
    blt  x8, x9, ok_3        # -12 < 3 signed (taken)
    addi x30, x0, 0x333
ok_3:
    # Unsigned bltu / bgeu with negative number (0xfffffff4 > 3 unsigned)
    addi x10, x0, -12
    addi x11, x0, 3
    bltu x10, x11, fail_lbl  # unsigned: 0xfffffff4 < 3 is FALSE
    bgeu x10, x11, ok_4      # unsigned: 0xfffffff4 >= 3 is TRUE
    addi x30, x0, 0x444
ok_4:
    # Signed bge after WAW (EX/MEM must override MEM/WB)
    addi x12, x0, -20        # older write to x12 (in WB)
    addi x12, x0, 25         # newer write to x12 (in MEM)
    bge  x12, x1, ok_5       # 25 >= 10 (taken; stale -20 would not take)
    addi x30, x0, 0x555
ok_5:
    # Distance 1 (MEM/WB -> EX) and Distance 2 (WB -> ID)
    xori x13, x1, 0x0f       # x13 = 5
    addi x14, x0, 99
    beq  x13, x6, ok_6       # dist 1 on rs1 (5 == 5 taken)
    addi x30, x0, 0x666
ok_6:
    addi x15, x0, -1
    addi x16, x0, 1
    addi x17, x0, 2
    blt  x15, x0, ok_7       # dist 2 (WB->ID) on rs1 (-1 < 0 taken)
    addi x30, x0, 0x777
ok_7:
    addi x20, x0, 0x2a
    ecall
fail_lbl:
    addi x31, x0, -1
    ecall

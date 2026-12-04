# Milestone B: Branches immediately after loads (load-use stall + MEM/WB->EX)
    lui  x20, 2              # 0x2000 data base
    addi x1, x0, 42
    addi x2, x0, -7
    addi x3, x0, 0x0ff
    sw   x1, 0(x20)          # [0x2000] = 42
    sw   x2, 4(x20)          # [0x2004] = -7 (0xfffffff9)
    sh   x2, 8(x20)          # [0x2008] = 0xfff9
    sb   x3, 12(x20)         # [0x200c] = 0xff

    # Dist 0 load-use on rs1 (lw -> beq taken)
    lw   x5, 0(x20)
    beq  x5, x1, ok_1
    addi x30, x0, 1
ok_1:
    # Dist 0 load-use on rs2 (lw -> bne taken)
    lw   x6, 4(x20)
    bne  x1, x6, ok_2
    addi x30, x0, 2
ok_2:
    # Dist 0 load-use with signed lh -> blt (sign-extended -7 < 42)
    lh   x7, 8(x20)
    blt  x7, x1, ok_3
    addi x30, x0, 3
ok_3:
    # Dist 0 load-use with unsigned lhu -> bgeu (0xfff9 >= 42)
    lhu  x8, 8(x20)
    bgeu x8, x1, ok_4
    addi x30, x0, 4
ok_4:
    # Dist 0 load-use with signed lb (0xff -> -1) vs unsigned lbu (0xff -> 255)
    lb   x9, 12(x20)
    blt  x9, x0, ok_5        # -1 < 0 taken
    addi x30, x0, 5
ok_5:
    lbu  x10, 12(x20)
    bge  x10, x1, ok_6       # 255 >= 42 taken
    addi x30, x0, 6
ok_6:
    # Dist 1 (MEM/WB -> EX) after load
    lw   x11, 0(x20)
    addi x12, x0, 100
    bge  x12, x11, ok_7      # 100 >= 42 taken
    addi x30, x0, 7
ok_7:
    # Dist 2 (WB -> ID) after load
    lw   x13, 4(x20)
    addi x14, x0, 1
    addi x15, x0, 2
    blt  x13, x14, done
    addi x30, x0, 8
done:
    addi x21, x0, 0x55
    ecall

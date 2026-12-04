# Milestone B: Taken-branch flush with ALU instructions in shadow (+1 and +2)
    addi x1, x0, 7
    addi x2, x0, 7
    addi x3, x0, 100
    addi x4, x0, 200

    # Forward taken branch: shadow +1 and +2 clobber x3 and x4 (must be squashed)
    beq  x1, x2, target_1
    addi x3, x0, 999
    sub  x4, x0, x1
    xor  x1, x1, x2
target_1:
    add  x5, x3, x4          # must be 100 + 200 = 300

    # Loop with backward taken branch: shadow +1 and +2 clobber loop counter and sum
    addi x6, x0, 4           # counter = 4
    addi x7, x0, 0           # sum = 0
loop_top:
    add  x7, x7, x6
    addi x6, x6, -1
    bne  x6, x0, loop_top
    addi x6, x0, -99         # shadow +1 on taken iterations; executed ONCE on fall-through
    addi x7, x7, 1000        # shadow +2 on taken iterations; executed ONCE on fall-through

    # Target verifies x7 = (4+3+2+1) + 1000 = 1010 and x6 = -99
    add  x8, x7, x6
    ecall

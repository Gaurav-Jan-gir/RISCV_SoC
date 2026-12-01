# ==============================================================================
# RISC-V RV32I Test Program: test_basic.s
# Tests: Arithmetic (addi, add, sub, and, or), Memory (sw, lw), Branches (beq)
# ==============================================================================

        addi x1, x0, 5        # x1 = 5
        addi x2, x0, 10       # x2 = 10
        add  x3, x1, x2       # x3 = 5 + 10 = 15
        sub  x4, x2, x1       # x4 = 10 - 5 = 5
        and  x5, x1, x2       # x5 = 5 & 10 = 0
        or   x6, x1, x2       # x6 = 5 | 10 = 15
        sw   x3, 0(x0)        # mem[0] = 15
        lw   x7, 0(x0)        # x7 = mem[0] = 15
        beq  x3, x7, match    # 15 == 15 -> Branch to match!
        addi x8, x0, 99       # Skipped if branch taken (x8 remains 0)

match:
        addi x9, x0, 1        # x9 = 1 (confirms branch target reached)

loop:
        beq  x0, x0, loop     # Infinite loop


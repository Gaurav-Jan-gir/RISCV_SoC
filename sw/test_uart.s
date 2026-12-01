# ==============================================================================
# RISC-V RV32I Test Program: test_uart.s
# Transmits ASCII 'H' (0x48) through the UART TX peripheral
# UART base address: 0x00002000 (TX_DATA offset 0x0)
# ==============================================================================

        addi x1, x0, 0x48      # x1 = ASCII 'H' (72)
        lui  x2, 0x2           # x2 = 0x00002000 (UART base register)
        sw   x1, 0(x2)         # Write 'H' to UART TX_DATA register

loop:
        beq  x0, x0, loop      # Halt in infinite loop


#!/usr/bin/env python3
"""
RISC-V RV32I Architectural Instruction Set Simulator (ISS) & SoC Golden Model
Simulates the single-cycle CPU datapath, memory map, bus interconnect,
and UART / GPIO peripherals.

Used for:
  - Validating test program execution before RTL simulation
  - Generating golden trace outputs to compare with Verilog VCD / logs
  - Interview demonstration of hardware-software co-verification

Usage:
  python3 iss_rv32i.py <program.hex> [--cycles 100] [--verbose]
"""

import sys
import argparse

def to_signed(val, bits=32):
    val = val & ((1 << bits) - 1)
    if val & (1 << (bits - 1)):
        return val - (1 << bits)
    return val

def to_unsigned(val, bits=32):
    return val & ((1 << bits) - 1)

class SoCModel:
    def __init__(self, hex_file, imem_depth=1024, dmem_depth=1024):
        self.pc = 0
        self.regs = [0] * 32
        self.imem = [0] * imem_depth
        self.dmem = [0] * dmem_depth

        # Peripherals
        self.uart_tx_data = 0
        self.uart_tx_busy = 0
        self.uart_rx_data = 0
        self.uart_rx_valid = 0
        self.uart_transmitted = []

        self.gpio_dir = 0
        self.gpio_out = 0
        self.gpio_in = 0xA5A5A5A5

        self.load_hex(hex_file)

    def load_hex(self, hex_file):
        with open(hex_file, 'r') as f:
            lines = [line.strip() for line in f if line.strip() and not line.startswith('#')]
        for i, line in enumerate(lines):
            if i < len(self.imem):
                self.imem[i] = int(line, 16)

    def read_mem(self, addr):
        # Bus interconnect address decoding
        if addr < 0x2000:
            word_idx = (addr >> 2) % len(self.dmem)
            return self.dmem[word_idx]
        elif 0x2000 <= addr <= 0x200F: # UART
            offset = addr & 0xF
            if offset == 0x4:
                val = self.uart_rx_data
                self.uart_rx_valid = 0
                return val
            elif offset == 0x8:
                return (self.uart_rx_valid << 1) | self.uart_tx_busy
            return 0
        elif 0x2010 <= addr <= 0x201F: # GPIO
            offset = addr & 0xF
            if offset == 0x0:
                return self.gpio_dir
            elif offset == 0x4:
                return self.gpio_out
            elif offset == 0x8:
                return self.gpio_in
            return 0
        return 0

    def write_mem(self, addr, val):
        val = to_unsigned(val)
        if addr < 0x2000:
            word_idx = (addr >> 2) % len(self.dmem)
            self.dmem[word_idx] = val
        elif 0x2000 <= addr <= 0x200F: # UART
            offset = addr & 0xF
            if offset == 0x0:
                char_byte = val & 0xFF
                self.uart_transmitted.append(chr(char_byte))
                print(f"[ISS UART_TX] Character sent: '{chr(char_byte)}' (0x{char_byte:02x})")
        elif 0x2010 <= addr <= 0x201F: # GPIO
            offset = addr & 0xF
            if offset == 0x0:
                self.gpio_dir = val
            elif offset == 0x4:
                self.gpio_out = val
                print(f"[ISS GPIO_OUT] Output set to 0x{val:08x}")

    def step(self):
        # 1. Fetch
        word_addr = (self.pc >> 2) % len(self.imem)
        instr = self.imem[word_addr]

        opcode = instr & 0x7F
        rd     = (instr >> 7) & 0x1F
        funct3 = (instr >> 12) & 0x07
        rs1    = (instr >> 15) & 0x1F
        rs2    = (instr >> 20) & 0x1F
        funct7 = (instr >> 25) & 0x7F

        rs1_val = self.regs[rs1]
        rs2_val = self.regs[rs2]
        next_pc = self.pc + 4
        wb_val = None

        # R-type
        if opcode == 0x33:
            if funct3 == 0x0:
                wb_val = (rs1_val - rs2_val) if funct7 == 0x20 else (rs1_val + rs2_val)
            elif funct3 == 0x1: # SLL
                wb_val = rs1_val << (rs2_val & 0x1F)
            elif funct3 == 0x2: # SLT
                wb_val = 1 if to_signed(rs1_val) < to_signed(rs2_val) else 0
            elif funct3 == 0x3: # SLTU
                wb_val = 1 if to_unsigned(rs1_val) < to_unsigned(rs2_val) else 0
            elif funct3 == 0x4: # XOR
                wb_val = rs1_val ^ rs2_val
            elif funct3 == 0x5: # SRL / SRA
                shamt = rs2_val & 0x1F
                wb_val = (to_signed(rs1_val) >> shamt) if funct7 == 0x20 else (to_unsigned(rs1_val) >> shamt)
            elif funct3 == 0x6: # OR
                wb_val = rs1_val | rs2_val
            elif funct3 == 0x7: # AND
                wb_val = rs1_val & rs2_val

        # I-type ALU
        elif opcode == 0x13:
            imm = to_signed(instr >> 20, 12)
            if funct3 == 0x0: # ADDI
                wb_val = rs1_val + imm
            elif funct3 == 0x1: # SLLI
                wb_val = rs1_val << (imm & 0x1F)
            elif funct3 == 0x2: # SLTI
                wb_val = 1 if to_signed(rs1_val) < imm else 0
            elif funct3 == 0x3: # SLTIU
                wb_val = 1 if to_unsigned(rs1_val) < to_unsigned(imm) else 0
            elif funct3 == 0x4: # XORI
                wb_val = rs1_val ^ imm
            elif funct3 == 0x5: # SRLI / SRAI
                shamt = imm & 0x1F
                wb_val = (to_signed(rs1_val) >> shamt) if (funct7 & 0x20) else (to_unsigned(rs1_val) >> shamt)
            elif funct3 == 0x6: # ORI
                wb_val = rs1_val | imm
            elif funct3 == 0x7: # ANDI
                wb_val = rs1_val & imm

        # Load
        elif opcode == 0x03:
            imm = to_signed(instr >> 20, 12)
            addr = to_unsigned(rs1_val + imm)
            wb_val = self.read_mem(addr)

        # Store
        elif opcode == 0x23:
            imm = to_signed(((instr >> 25) << 5) | ((instr >> 7) & 0x1F), 12)
            addr = to_unsigned(rs1_val + imm)
            self.write_mem(addr, rs2_val)

        # Branch
        elif opcode == 0x63:
            b_imm = ((instr >> 31) << 12) | (((instr >> 7) & 0x01) << 11) | \
                    (((instr >> 25) & 0x3F) << 5) | (((instr >> 8) & 0x0F) << 1)
            b_imm = to_signed(b_imm, 13)
            taken = False
            if funct3 == 0x0:   taken = (rs1_val == rs2_val)
            elif funct3 == 0x1: taken = (rs1_val != rs2_val)
            elif funct3 == 0x4: taken = (to_signed(rs1_val) < to_signed(rs2_val))
            elif funct3 == 0x5: taken = (to_signed(rs1_val) >= to_signed(rs2_val))
            elif funct3 == 0x6: taken = (to_unsigned(rs1_val) < to_unsigned(rs2_val))
            elif funct3 == 0x7: taken = (to_unsigned(rs1_val) >= to_unsigned(rs2_val))
            if taken:
                next_pc = self.pc + b_imm

        # LUI
        elif opcode == 0x37:
            wb_val = to_unsigned(instr & 0xFFFFF000)

        # AUIPC
        elif opcode == 0x17:
            wb_val = to_unsigned(self.pc + (instr & 0xFFFFF000))

        # JAL
        elif opcode == 0x6F:
            j_imm = ((instr >> 31) << 20) | (((instr >> 12) & 0xFF) << 12) | \
                    (((instr >> 20) & 0x01) << 11) | (((instr >> 21) & 0x3FF) << 1)
            j_imm = to_signed(j_imm, 21)
            wb_val = self.pc + 4
            next_pc = self.pc + j_imm

        # JALR
        elif opcode == 0x67:
            imm = to_signed(instr >> 20, 12)
            wb_val = self.pc + 4
            next_pc = (rs1_val + imm) & ~1

        # Writeback
        if wb_val is not None and rd != 0:
            self.regs[rd] = to_unsigned(wb_val)

        old_pc = self.pc
        self.pc = next_pc & 0xFFFFFFFF
        return old_pc, instr

    def dump_state(self):
        print("\n=== Architectural State ===")
        print(f"PC = 0x{self.pc:08x}")
        for i in range(0, 32, 4):
            reg_strs = [f"x{r:02d}: 0x{self.regs[r]:08x}" for r in range(i, i+4)]
            print("  " + " | ".join(reg_strs))
        print("===========================")

def main():
    parser = argparse.ArgumentParser(description="RISC-V RV32I Architectural Simulator")
    parser.add_argument("hex_file", help="Path to hex file")
    parser.add_argument("--cycles", type=int, default=30, help="Number of instruction cycles")
    parser.add_argument("--verbose", action="store_true", help="Print trace per cycle")
    args = parser.parse_args()

    soc = SoCModel(args.hex_file)
    print(f"Loaded program: {args.hex_file}")
    print(f"Running simulation for {args.cycles} cycles...\n")

    for c in range(args.cycles):
        pc, instr = soc.step()
        if args.verbose:
            print(f"Cycle {c:03d} | PC: 0x{pc:08x} | Instr: 0x{instr:08x}")

    soc.dump_state()

if __name__ == "__main__":
    main()


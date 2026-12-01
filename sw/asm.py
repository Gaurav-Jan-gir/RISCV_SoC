#!/usr/bin/env python3
"""
Simple RISC-V RV32I Assembler
Converts basic RV32I assembly instructions to machine code hex.

Supported Instructions:
  R-type: add, sub, and, or, xor, slt, sltu, sll, srl, sra
  I-type: addi, andi, ori, xori, slti, sltiu, slli, srli, srai, lw, jalr
  S-type: sw
  B-type: beq, bne, blt, bge, bltu, bgeu
  U-type: lui, auipc
  J-type: jal
  Pseudo: nop, li, mv, j

Usage:
  python3 asm.py input.s output.hex
"""

import sys
import re

REGISTERS = {
    'zero': 0, 'ra': 1, 'sp': 2, 'gp': 3, 'tp': 4,
    't0': 5, 't1': 6, 't2': 7, 's0': 8, 'fp': 8, 's1': 9,
    'a0': 10, 'a1': 11, 'a2': 12, 'a3': 13, 'a4': 14, 'a5': 15,
    'a6': 16, 'a7': 17, 's2': 18, 's3': 19, 's4': 20, 's5': 21,
    's6': 22, 's7': 23, 's8': 24, 's9': 25, 's10': 26, 's11': 27,
    't3': 28, 't4': 29, 't5': 30, 't6': 31
}
for i in range(32):
    REGISTERS[f'x{i}'] = i

def parse_reg(reg_str):
    reg_str = reg_str.strip().lower()
    if reg_str in REGISTERS:
        return REGISTERS[reg_str]
    raise ValueError(f"Unknown register: {reg_str}")

def parse_imm(imm_str):
    imm_str = imm_str.strip()
    return int(imm_str, 0)

def encode_r(funct7, rs2, rs1, funct3, rd, opcode):
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x07) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_i(imm, rs1, funct3, rd, opcode):
    return ((imm & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x07) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_s(imm, rs2, rs1, funct3, opcode):
    imm_11_5 = (imm >> 5) & 0x7F
    imm_4_0 = imm & 0x1F
    return (imm_11_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x07) << 12) | (imm_4_0 << 7) | (opcode & 0x7F)

def encode_b(imm, rs2, rs1, funct3, opcode):
    b12 = (imm >> 12) & 0x1
    b11 = (imm >> 11) & 0x1
    b10_5 = (imm >> 5) & 0x3F
    b4_1 = (imm >> 1) & 0xF
    return (b12 << 31) | (b10_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x07) << 12) | (b4_1 << 8) | (b11 << 7) | (opcode & 0x7F)

def encode_u(imm, rd, opcode):
    return ((imm & 0xFFFFF) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)

def encode_j(imm, rd, opcode):
    j20 = (imm >> 20) & 0x1
    j19_12 = (imm >> 12) & 0xFF
    j11 = (imm >> 11) & 0x1
    j10_1 = (imm >> 1) & 0x3FF
    return (j20 << 31) | (j10_1 << 21) | (j11 << 20) | (j19_12 << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)

def assemble_instruction(line, current_pc=0, labels=None):
    # Strip comments and extra whitespace
    line = re.sub(r'#.*', '', line).strip()
    if not line:
        return None
    
    parts = re.split(r'[\s,]+', line)
    op = parts[0].lower()
    args = parts[1:]

    # Pseudo-instructions
    if op == 'nop':
        return encode_i(0, 0, 0, 0, 0x13) # addi x0, x0, 0
    elif op == 'mv':
        rd = parse_reg(args[0])
        rs = parse_reg(args[1])
        return encode_i(0, rs, 0, rd, 0x13) # addi rd, rs, 0
    elif op == 'j':
        target = args[0]
        offset = labels[target] - current_pc if labels and target in labels else parse_imm(target)
        return encode_j(offset, 0, 0x6F) # jal x0, offset

    # R-Type (opcode = 0x33)
    r_ops = {
        'add':  (0x00, 0x0), 'sub':  (0x20, 0x0), 'sll': (0x00, 0x1),
        'slt':  (0x00, 0x2), 'sltu': (0x00, 0x3), 'xor': (0x00, 0x4),
        'srl':  (0x00, 0x5), 'sra':  (0x20, 0x5), 'or':  (0x00, 0x6),
        'and':  (0x00, 0x7)
    }
    if op in r_ops:
        funct7, funct3 = r_ops[op]
        rd = parse_reg(args[0])
        rs1 = parse_reg(args[1])
        rs2 = parse_reg(args[2])
        return encode_r(funct7, rs2, rs1, funct3, rd, 0x33)

    # I-Type ALU (opcode = 0x13)
    i_ops = {
        'addi': 0x0, 'slli': 0x1, 'slti': 0x2, 'sltiu': 0x3,
        'xori': 0x4, 'srli': 0x5, 'srai': 0x5, 'ori': 0x6, 'andi': 0x7
    }
    if op in i_ops:
        funct3 = i_ops[op]
        rd = parse_reg(args[0])
        rs1 = parse_reg(args[1])
        imm = parse_imm(args[2])
        if op == 'srai':
            imm = (imm & 0x1F) | (0x20 << 5)
        return encode_i(imm, rs1, funct3, rd, 0x13)

    # Load (opcode = 0x03)
    load_ops = {'lb': 0x0, 'lh': 0x1, 'lw': 0x2, 'lbu': 0x4, 'lhu': 0x5}
    if op in load_ops:
        funct3 = load_ops[op]
        rd = parse_reg(args[0])
        match = re.match(r'([-\w\d]+)\(([\w\d]+)\)', args[1])
        if match:
            imm = parse_imm(match.group(1))
            rs1 = parse_reg(match.group(2))
            return encode_i(imm, rs1, funct3, rd, 0x03)

    # Store (opcode = 0x23)
    store_ops = {'sb': 0x0, 'sh': 0x1, 'sw': 0x2}
    if op in store_ops:
        funct3 = store_ops[op]
        rs2 = parse_reg(args[0])
        match = re.match(r'([-\w\d]+)\(([\w\d]+)\)', args[1])
        if match:
            imm = parse_imm(match.group(1))
            rs1 = parse_reg(match.group(2))
            return encode_s(imm, rs2, rs1, funct3, 0x23)

    # Branch (opcode = 0x63)
    branch_ops = {
        'beq': 0x0, 'bne': 0x1, 'blt': 0x4,
        'bge': 0x5, 'bltu': 0x6, 'bgeu': 0x7
    }
    if op in branch_ops:
        funct3 = branch_ops[op]
        rs1 = parse_reg(args[0])
        rs2 = parse_reg(args[1])
        target = args[2]
        offset = labels[target] - current_pc if labels and target in labels else parse_imm(target)
        return encode_b(offset, rs2, rs1, funct3, 0x63)

    # U-Type
    if op == 'lui':
        rd = parse_reg(args[0])
        imm = parse_imm(args[1])
        return encode_u(imm, rd, 0x37)
    elif op == 'auipc':
        rd = parse_reg(args[0])
        imm = parse_imm(args[1])
        return encode_u(imm, rd, 0x17)

    # J-Type
    if op == 'jal':
        rd = parse_reg(args[0])
        target = args[1]
        offset = labels[target] - current_pc if labels and target in labels else parse_imm(target)
        return encode_j(offset, rd, 0x6F)
    elif op == 'jalr':
        rd = parse_reg(args[0])
        rs1 = parse_reg(args[1])
        imm = parse_imm(args[2]) if len(args) > 2 else 0
        return encode_i(imm, rs1, 0x0, rd, 0x67)

    raise ValueError(f"Unsupported instruction: {op}")

def assemble_file(input_path, output_path):
    with open(input_path, 'r') as f:
        lines = f.readlines()

    # Pass 1: Find labels
    labels = {}
    cleaned_lines = []
    pc = 0
    for line in lines:
        line_clean = re.sub(r'#.*', '', line).strip()
        if not line_clean:
            continue
        if ':' in line_clean:
            label, rest = line_clean.split(':', 1)
            labels[label.strip()] = pc
            line_clean = rest.strip()
        if line_clean:
            cleaned_lines.append((pc, line_clean))
            pc += 4

    # Pass 2: Assemble instructions
    hex_outputs = []
    for pc, line in cleaned_lines:
        code = assemble_instruction(line, current_pc=pc, labels=labels)
        if code is not None:
            hex_outputs.append(f"{code:08x}")

    with open(output_path, 'w') as f:
        for h in hex_outputs:
            f.write(h + '\n')
    print(f"Assembled {len(hex_outputs)} instructions to {output_path}")

if __name__ == '__main__':
    if len(sys.argv) < 3:
        print("Usage: python3 asm.py <input.s> <output.hex>")
        sys.exit(1)
    assemble_file(sys.argv[1], sys.argv[2])


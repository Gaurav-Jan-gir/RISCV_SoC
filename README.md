# RISC-V RV32I SoC — RTL Design with UART IP

A complete, synthesizable RISC-V RV32I System-on-Chip designed in Verilog. This project implements a single-cycle CPU core with instruction/data memories, a bus interconnect, UART serial interface, and GPIO peripheral — all integrated into a top-level SoC module with self-checking testbenches.

## Architecture

```
                    ┌─────────────────────────────────────────────────┐
                    │                   SoC Top                       │
                    │                                                 │
                    │  ┌───────────┐      ┌──────────────────┐        │
                    │  │           │ addr │                  │        │
                    │  │  Instr    │◄─────┤    CPU Core      │        │
                    │  │  Memory   │─────►│   (RV32I)        │        │
                    │  │  (4KB)    │ data │                  │        │
                    │  └───────────┘      └───────┬──────────┘        │
                    │                        addr │ data              │
                    │                        we/re│                   │
                    │                    ┌────────▼─────────┐         │
                    │                    │                  │         │
                    │                    │ Bus Interconnect │         │
                    │                    │                  │         │
                    │                    └──┬──────┬─────┬──┘         │
                    │                       │      │     │            │
                    │               ┌───────┘      │     └───────┐   │
                    │               ▼              ▼             ▼   │
                    │        ┌──────────┐   ┌──────────┐  ┌────────┐ │
                    │        │   Data   │   │   UART   │  │  GPIO  │ │
                    │        │  Memory  │   │          │  │        │ │
   uart_rx ───────────────►│  (4KB)   │   │  TX  RX  │  │ IN OUT │ │
   uart_tx ◄──────────────── │          │   │          │  │        │ │
   gpio_in[31:0] ─────────►│          │   │          │  │        │ │
   gpio_out[31:0] ◄────────│          │   │          │  │        │ │
                    │        └──────────┘   └──────────┘  └────────┘ │
                    └─────────────────────────────────────────────────┘
```

## Memory Map

| Address Range             | Size  | Peripheral          |
|---------------------------|-------|---------------------|
| `0x00000000 – 0x00000FFF` | 4 KB  | Instruction Memory  |
| `0x00001000 – 0x00001FFF` | 4 KB  | Data Memory         |
| `0x00002000 – 0x0000200F` | 16 B  | UART                |
| `0x00002010 – 0x0000201F` | 16 B  | GPIO                |

## Directory Structure

```
RISCV_SoC/
├── rtl/
│   ├── core/
│   │   ├── alu.v              # Arithmetic Logic Unit
│   │   ├── reg_file.v         # 32x32-bit register file
│   │   ├── control_unit.v     # Instruction decoder & control
│   │   ├── imm_gen.v          # Immediate generator
│   │   └── cpu_core.v         # Top-level CPU (single-cycle)
│   ├── memory/
│   │   ├── instr_mem.v        # Instruction memory (ROM)
│   │   └── data_mem.v         # Data memory (RAM)
│   ├── bus/
│   │   └── bus_interconnect.v # Address-based bus decoder
│   ├── peripherals/
│   │   ├── uart.v             # UART TX/RX controller
│   │   └── gpio.v             # General-purpose I/O
│   └── soc_top.v              # SoC top-level integration
├── tb/
│   ├── tb_alu.v               # ALU unit testbench
│   ├── tb_cpu.v               # CPU core testbench
│   └── tb_soc.v               # Full SoC testbench
├── sw/
│   ├── test_basic.hex         # Basic arithmetic test program
│   └── test_uart.hex          # UART write test program
├── Makefile                   # Build & simulation targets
└── README.md                  # This file
```

## Prerequisites

- **[Icarus Verilog](http://iverilog.icarus.com/)** (`iverilog`, `vvp`) — open-source Verilog simulator
- **[GTKWave](http://gtkwave.sourceforge.net/)** — waveform viewer (optional, for viewing VCD files)

Install on Arch Linux / Manjaro:
```bash
sudo pacman -S iverilog gtkwave
```

Install on Ubuntu / Debian:
```bash
sudo apt install iverilog gtkwave
```

## Quick Start

```bash
# Clone / navigate to the project
cd RISCV_SoC/

# Run all testbenches
make all

# Run individual testbenches
make sim_alu    # ALU unit tests (self-checking, PASS/FAIL)
make sim_cpu    # CPU core test with instruction program
make sim_soc    # Full SoC integration test

# View waveforms
make wave_alu   # Open ALU waveform in GTKWave
make wave_cpu   # Open CPU waveform in GTKWave
make wave_soc   # Open SoC waveform in GTKWave

# Clean generated files
make clean
```

## Features

- **RV32I Base Integer ISA** — supports all base integer instructions:
  - R-type: `add`, `sub`, `and`, `or`, `xor`, `slt`, `sltu`, `sll`, `srl`, `sra`
  - I-type: `addi`, `andi`, `ori`, `xori`, `slti`, `sltiu`, `slli`, `srli`, `srai`, `lw`, `lb`, `lh`, `lbu`, `lhu`
  - S-type: `sw`, `sb`, `sh`
  - B-type: `beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu`
  - U-type: `lui`, `auipc`
  - J-type: `jal`, `jalr`
- **Single-cycle microarchitecture** — one instruction per clock cycle
- **UART peripheral** — serial TX/RX at configurable baud rate
- **GPIO peripheral** — 32-bit input/output with register-mapped control
- **Bus interconnect** — address-based decoder routing CPU accesses to peripherals
- **Self-checking testbenches** — automated PASS/FAIL reporting with VCD waveform generation
- **Hex program loading** — test programs in human-readable hex format

## Test Programs

### `test_basic.hex`
Exercises arithmetic (add, sub, and, or), memory access (sw, lw), and control flow (beq branch):
```
x1 = 5, x2 = 10, x3 = x1+x2 = 15, x4 = x2-x1 = 5
x5 = x1&x2 = 0, x6 = x1|x2 = 15
Store x3 to mem[0], load back to x7, branch if x3==x7
```

### `test_uart.hex`
Writes the character `'H'` (0x48) to the UART TX data register at address `0x00002000`:
```
addi x1, x0, 0x48   # Load ASCII 'H'
lui  x2, 0x2         # x2 = 0x00002000
sw   x1, 0(x2)       # Write to UART TX register
```

## Design Notes

- All modules use **synchronous reset** (active-high)
- Sequential logic uses **non-blocking assignments** (`<=`)
- Combinational logic uses **blocking assignments** (`=`)
- No latches — all `if`/`case` statements are complete
- Code targets **IEEE 1364-2005** (Verilog-2005) compatibility

## Author

**Gaurav**


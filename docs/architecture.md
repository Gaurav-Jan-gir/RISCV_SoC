# RISC-V RV32I SoC Architecture Specification

**Project:** RISC-V RV32I System-on-Chip with UART & GPIO IP  
**Target Profile:** SoC / RTL Design & IP Modeling (Renesas Electronics)  
**Author:** Gaurav (NIT Kurukshetra)  

---

## 1. Top-Level SoC Overview

The SoC integrates a 32-bit single-cycle RISC-V processor core (RV32I base integer ISA) with Harvard-style instruction and data memory interfaces, an address-decoded bus interconnect, a memory-mapped UART peripheral (with internal baud rate generator), and a 32-bit general-purpose I/O (GPIO) controller.

```
                     ┌─────────────────────────────────────────────────────────┐
                     │                         soc_top                         │
                     │                                                         │
                     │   ┌──────────────┐          ┌───────────────────────┐   │
                     │   │              │  PC [31:0]│                       │   │
                     │   │  instr_mem   │◄─────────┤       cpu_core        │   │
                     │   │   (4 KB)     │─────────►│        (RV32I)        │   │
                     │   │              │instr[31:0│                       │   │
                     │   └──────────────┘          └───────────┬───────────┘   │
                     │                               data_addr │ data_wdata    │
                     │                               data_we/re│ data_rdata    │
                     │                             ┌───────────▼───────────┐   │
                     │                             │   bus_interconnect    │   │
                     │                             │   (Address Decoder)   │   │
                     │                             └───┬───────┬───────┬───┘   │
                     │            cs_dmem (<0x2000)    │       │       │ cs_gpio (0x2010)
                     │         ┌───────────────────────┘       │       └────────────────┐
                     │         │                   cs_uart (0x2000)                     │
                     │         ▼                               ▼                        ▼
                     │  ┌──────────────┐               ┌──────────────┐          ┌──────────────┐
                     │  │   data_mem   │               │   uart_top   │          │     gpio     │
                     │  │    (4 KB)    │               │ (TX/RX IP)   │          │ (32-bit I/O) │
                     │  └──────────────┘               └───────┬──────┘          └───────┬──────┘
  uart_rx ───────────┼─────────────────────────────────────────┤                         │
  uart_tx ◄──────────┼─────────────────────────────────────────┘                         │
  gpio_in [31:0] ────┼───────────────────────────────────────────────────────────────────┤
  gpio_out[31:0] ◄───┼───────────────────────────────────────────────────────────────────┘
                     └─────────────────────────────────────────────────────────┘
```

---

## 2. Memory Map & Address Decoding

The bus interconnect decodes `cpu_data_addr[31:0]` purely combinationally without adding wait states:

| Address Range | Size | Slave Device | Access Type | Description |
|---|---|---|---|---|
| `0x0000_0000 – 0x0000_0FFF` | 4 KB | Instruction ROM | Read-only (IF) | Loaded via `$readmemh` (Hex binary) |
| `0x0000_0000 – 0x0000_1FFF` | 8 KB | Data RAM | Read / Write | Word-aligned general purpose data |
| `0x0000_2000 – 0x0000_200F` | 16 B | UART Controller | Read / Write | Serial communication registers |
| `0x0000_2010 – 0x0000_201F` | 16 B | GPIO Controller | Read / Write | 32-bit pin direction and I/O registers |

### Bus Interconnect Decoding Logic
```verilog
wire cs_dmem = (cpu_addr < 32'h0000_2000);
wire cs_uart = (cpu_addr[31:4] == 28'h0000200); // 0x0000_2000 - 0x0000_200F
wire cs_gpio = (cpu_addr[31:4] == 28'h0000201); // 0x0000_2010 - 0x0000_201F

// Write-enable gating
assign dmem_we = cpu_we & cs_dmem;
assign uart_we = cpu_we & cs_uart;
assign gpio_we = cpu_we & cs_gpio;
```

---

## 3. CPU Core Datapath Microarchitecture

The CPU implements the single-cycle datapath executing one instruction every clock cycle:

1. **Instruction Fetch (IF):**
   - Current PC is driven to `instr_addr`.
   - Instruction word is fetched combinational from ROM: `instr_data = mem[pc[11:2]]`.
   - `pc_plus_4 = pc + 4`.

2. **Instruction Decode (ID):**
   - Fields parsed: `opcode=instr[6:0]`, `rd=instr[11:7]`, `funct3=instr[14:12]`, `rs1=instr[19:15]`, `rs2=instr[24:20]`, `funct7=instr[31:25]`.
   - Register file reads `rs1_data` and `rs2_data` asynchronously. Register `x0` is hardwired to 0.
   - `imm_gen` sign-extends 12-bit/20-bit immediate formats (I, S, B, U, J types).

3. **Execution (EX):**
   - Operand A = `rs1_data`.
   - Operand B = `alu_src ? imm : rs2_data`.
   - 32-bit ALU computes arithmetic/logical results (ADD, SUB, AND, OR, XOR, SLT, SLTU, SLL, SRL, SRA).

4. **Memory (MEM):**
   - `data_addr = alu_result`.
   - `data_wdata = rs2_data`.
   - Writes are synchronous; reads are combinational.

5. **Write-Back (WB):**
   - Writeback multiplexer prioritizes:
     * `ctrl_lui` $\rightarrow$ `imm`
     * `ctrl_auipc` $\rightarrow$ `pc + imm`
     * `ctrl_jump | ctrl_jalr` $\rightarrow$ `pc + 4` (link address)
     * `ctrl_mem_to_reg` $\rightarrow$ `data_rdata`
     * Default $\rightarrow$ `alu_result`

6. **Branch & Jump Resolution:**
   - Taken branch target: `pc + imm` (evaluated using signed/unsigned comparisons).
   - JAL target: `pc + imm`.
   - JALR target: `(rs1_data + imm) & ~1`.

---

## 4. UART Peripheral IP Specification

- **Baud Rate Equation:**
  $$\text{Divider} = \frac{f_{\text{clk}}}{\text{Baud Rate}} = \frac{50,000,000}{115,200} \approx 434\text{ clock cycles/bit}$$
- **Oversampling (RX):**
  - 16× oversampling clock tick ($\approx 27\text{ cycles/tick}$).
  - Detects falling edge of start bit, counts 8 sample ticks to reach center of start bit, then samples data bits at mid-bit points.
  - Double flip-flop synchronizer on `rx` serial input to avoid metastability.

### Register Map
| Offset | Name | Type | Description |
|---|---|---|---|
| `0x0` | `TX_DATA` | WO | Writing byte triggers transmission |
| `0x4` | `RX_DATA` | RO | Holds received byte; reading clears `rx_valid` flag |
| `0x8` | `STATUS` | RO | Bit 0: `tx_busy` (1 if TX active)<br>Bit 1: `rx_valid` (1 if byte ready) |

---

## 5. GPIO Peripheral IP Specification

32-bit general-purpose I/O mapped to three registers:
| Offset | Name | Type | Description |
|---|---|---|---|
| `0x0` | `GPIO_DIR` | R/W | Direction mask: 0=input, 1=output |
| `0x4` | `GPIO_OUT` | R/W | Output data driven to pins |
| `0x8` | `GPIO_IN` | RO | Sampled external input pins |

---

## 6. Synthesis-Aware Coding Practices Used
- **Synchronous Reset:** Predictable behavior across standard cell libraries.
- **Latch Elimination:** Complete `case` statements with explicit defaults.
- **Clock Domain Isolation:** Double-flop metastability protection on async inputs (`uart_rx`).
- **Parameterized Design:** Reusable clock frequencies, baud rates, and memory depths.


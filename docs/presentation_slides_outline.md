# Presentation Slides Outline (6th Nov PPT)
## Project: Design & Verification of a RISC-V RV32I System-on-Chip with UART & GPIO IP
**Presenter:** Gaurav | National Institute of Technology, Kurukshetra  
**Target Profile:** SoC / RTL Design & IP Modeling — Renesas Electronics  

---

### Slide 1: Title & Overview
- **Title:** RISC-V RV32I System-on-Chip with Custom IP Modeling & Bus Integration
- **Subtitle:** Synthesizable RTL Architecture, Memory-Mapped Peripherals, and Co-Verification
- **Presenter:** Gaurav | B.Tech ECE, NIT Kurukshetra (AIR 281 GATE-ECE)
- **Key Message:** End-to-end design of a 32-bit SoC from ISA specification to synthesizable Verilog, custom IP integration, and software testbench execution.

---

### Slide 2: Motivation & Problem Statement
- **Industry Trend:** Shift toward open-standard RISC-V architecture in automotive and industrial embedded silicon (such as Renesas MCU/MPU product lines).
- **Objectives:**
  1. Design a clean, synthesizable RV32I base integer CPU core.
  2. Implement modular, reusable on-chip peripheral IP blocks (UART with baud generation, 32-bit GPIO).
  3. Integrate a low-latency, memory-mapped bus interconnect.
  4. Develop self-checking testbenches and an architectural Golden Model for co-verification.

---

### Slide 3: Overall SoC Architecture & Memory Map
- **Visual:** Block diagram showing CPU Core, Instruction Memory, Data Memory, Bus Interconnect, UART, and GPIO.
- **Key Talking Points:**
  * Clean separation of instruction fetch and data memory interfaces (Harvard-style).
  * Centralized address decoder using address bit-slicing for zero-cycle chip select.
- **Memory Map Table:**
  * `0x0000_0000 – 0x0000_0FFF` : Instruction ROM (4 KB)
  * `0x0000_0000 – 0x0000_1FFF` : Data RAM (8 KB)
  * `0x0000_2000 – 0x0000_200F` : UART Peripheral (16 B)
  * `0x0000_2010 – 0x0000_201F` : GPIO Peripheral (16 B)

---

### Slide 4: CPU Core Microarchitecture (Single-Cycle Datapath)
- **Visual:** Datapath diagram showing PC, Register File (32×32-bit), Immediate Generator, ALU, and Write-Back Mux.
- **Key Features:**
  * **Zero Latch Invariance:** Complete default assignments in all decoder states.
  * **Asynchronous Read / Synchronous Write:** Dual-port register file with hardwired `x0 = 0`.
  * **ALU Operations:** ADD, SUB, AND, OR, XOR, SLT/SLTU, SLL, SRL, SRA.
  * **Branch / Jump Unit:** Direct evaluation of condition flags avoiding redundant pipeline stalls.

---

### Slide 5: UART IP Core Design (RTL & Clock Management)
- **Standard:** 8N1 serial protocol (1 start bit, 8 data bits LSB first, 1 stop bit).
- **Baud Rate Generator:**
  * Parameterized divider: `CLKS_PER_BIT = CLK_FREQ / BAUD_RATE`.
  * Realized $\approx 434$ clock cycles per bit at $50\text{ MHz} \rightarrow 115,200\text{ baud}$.
- **Receiver Architecture:**
  * $16\times$ oversampling FSM with mid-bit (sample 8) detection.
  * 2-Stage flip-flop synchronizer on asynchronous `rx` pin for metastability mitigation.
- **Register Interface:** `TX_DATA` (0x0), `RX_DATA` (0x4), `STATUS` (0x8).

---

### Slide 6: Bus Interconnect & IP Modeling
- **Interconnect Topology:** Combinational crossbar / address decoder.
- **Chip-Select Logic:**
  * Decodes higher address nibbles to generate strobe signals (`cs_dmem`, `cs_uart`, `cs_gpio`).
  * Gating write-enables prevents unintentional bus pollution and unwanted peripheral writes.
- **Modular IP Integration:** Standardized port interface enabling plug-and-play addition of SPI, I2C, or Timer IP cores.

---

### Slide 7: Verification Methodology & Golden Reference Model
- **Two-Tier Verification Strategy:**
  1. **Architectural Simulator (Python ISS):**
     * Custom instruction-level emulator (`tb/iss_rv32i.py`) modeling exact SoC registers and peripherals.
     * Serves as golden reference to pre-validate binary test suites.
  2. **RTL Verification (Verilog Testbenches):**
     * Modular unit testbenches (`tb_alu`, `tb_cpu`) + System-level integration testbench (`tb_soc`).
     * Automated self-checking routines logging PASS/FAIL metrics and VCD waveforms.

---

### Slide 8: Experimental Results & Waveform Analysis
- **Test Programs Evaluated:**
  * `test_basic.s` : Arithmetic ops, memory write/read, conditional branch skipping invalid instructions.
  * `test_uart.s` : Execution of `lui` + `sw` writing ASCII character `'H'` (0x48) to UART TX buffer.
- **Waveform Observations:**
  * Clean TX start-bit transition to logic 0, serialized 8-bit output, and return to idle high.
  * Branch resolution completed in exact single cycle with correct target address redirect.

---

### Slide 9: Synthesis & Low-Power Optimization Considerations
- **Synthesis Readiness:** Fully synthesizable IEEE 1364-2005 compliant code; zero latches, no non-synthesizable constructs in RTL.
- **Low-Power Strategies for Future Tape-Out:**
  * **Clock Gating:** Inserting integrated clock gating (ICG) cells on UART baud generator when idle.
  * **Multi-Vt Cell Mapping:** Utilizing High-Vt cells on non-critical register file paths.
  * **Pipeline Paging:** Path forward to 5-stage pipeline for $3\times$ higher operating frequency ($f_{\text{max}}$).

---

### Slide 10: Conclusion & Key Learnings
- **Summary:**
  * Delivered a functional, verified RISC-V SoC with custom IP blocks and memory-mapped interconnect.
  * Developed custom software toolchain (Python Assembler + Architectural Golden Simulator).
- **Core Competencies Demonstrated:**
  * RTL Design in Verilog
  * Clock Domain Crossing & Metastability Mitigation
  * Computer Architecture & Memory Mapping
  * Hardware-Software Co-Verification
- **Q&A Session**


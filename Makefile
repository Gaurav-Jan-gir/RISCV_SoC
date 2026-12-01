#============================================================================
# Makefile — RISC-V RV32I SoC
# Build and simulate with Icarus Verilog (iverilog) and GTKWave
#============================================================================

# Tools
IVERILOG = iverilog
VVP      = vvp
GTKWAVE  = gtkwave

# Directories
RTL_DIR  = rtl
TB_DIR   = tb
SW_DIR   = sw

# RTL source files
RTL_CORE = $(RTL_DIR)/core/alu.v \
           $(RTL_DIR)/core/reg_file.v \
           $(RTL_DIR)/core/control_unit.v \
           $(RTL_DIR)/core/imm_gen.v \
           $(RTL_DIR)/core/cpu_core.v

RTL_MEM  = $(RTL_DIR)/memory/instr_mem.v \
           $(RTL_DIR)/memory/data_mem.v

RTL_BUS  = $(RTL_DIR)/bus/bus_interconnect.v

RTL_PERI = $(RTL_DIR)/peripherals/uart_tx.v \
           $(RTL_DIR)/peripherals/uart_rx.v \
           $(RTL_DIR)/peripherals/uart.v \
           $(RTL_DIR)/peripherals/gpio.v

RTL_TOP  = $(RTL_DIR)/soc_top.v

RTL_ALL  = $(RTL_CORE) $(RTL_MEM) $(RTL_BUS) $(RTL_PERI) $(RTL_TOP)

# Output files
ALU_VVP  = $(TB_DIR)/alu_tb.vvp
CPU_VVP  = $(TB_DIR)/cpu_tb.vvp
SOC_VVP  = $(TB_DIR)/soc_tb.vvp

ALU_VCD  = alu_tb.vcd
CPU_VCD  = cpu_tb.vcd
SOC_VCD  = soc_tb.vcd

#============================================================================
# Targets
#============================================================================

.PHONY: all sim_alu sim_cpu sim_soc wave_alu wave_cpu wave_soc clean help

## Run all simulations
all: sim_alu sim_cpu sim_soc

#--- ALU -------------------------------------------------------------------
## Compile and run ALU testbench
sim_alu: $(ALU_VVP)
	$(VVP) $(ALU_VVP)

$(ALU_VVP): $(RTL_DIR)/core/alu.v $(TB_DIR)/tb_alu.v
	$(IVERILOG) -o $@ $^

## Open ALU waveform in GTKWave
wave_alu: $(ALU_VCD)
	$(GTKWAVE) $(ALU_VCD) &

#--- CPU -------------------------------------------------------------------
## Compile and run CPU core testbench
sim_cpu: $(CPU_VVP)
	$(VVP) $(CPU_VVP)

$(CPU_VVP): $(RTL_CORE) $(TB_DIR)/tb_cpu.v
	$(IVERILOG) -o $@ $^

## Open CPU waveform in GTKWave
wave_cpu: $(CPU_VCD)
	$(GTKWAVE) $(CPU_VCD) &

#--- SoC -------------------------------------------------------------------
## Compile and run full SoC testbench
sim_soc: $(SOC_VVP)
	$(VVP) $(SOC_VVP)

$(SOC_VVP): $(RTL_ALL) $(TB_DIR)/tb_soc.v
	$(IVERILOG) -o $@ $^

## Open SoC waveform in GTKWave
wave_soc: $(SOC_VCD)
	$(GTKWAVE) $(SOC_VCD) &

#--- Utilities -------------------------------------------------------------
## Remove all generated files
clean:
	rm -f $(ALU_VVP) $(CPU_VVP) $(SOC_VVP)
	rm -f $(ALU_VCD) $(CPU_VCD) $(SOC_VCD)
	rm -f *.vvp *.vcd

## Show available targets
help:
	@echo "RISC-V RV32I SoC — Makefile Targets"
	@echo "===================================="
	@echo "  make all       — Run all simulations"
	@echo "  make sim_alu   — Compile and run ALU testbench"
	@echo "  make sim_cpu   — Compile and run CPU core testbench"
	@echo "  make sim_soc   — Compile and run full SoC testbench"
	@echo "  make wave_alu  — Open ALU waveform in GTKWave"
	@echo "  make wave_cpu  — Open CPU waveform in GTKWave"
	@echo "  make wave_soc  — Open SoC waveform in GTKWave"
	@echo "  make clean     — Remove generated files"
	@echo "  make help      — Show this help message"


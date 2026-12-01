//============================================================================
// Module: soc_top
// Description: Top-level SoC integration for RISC-V RV32I processor.
//              Integrates CPU core, instruction memory, data memory,
//              bus interconnect, UART, and GPIO peripherals.
//
// Memory Map:
//   0x00000000 - 0x00000FFF : Instruction Memory (4KB)
//   0x00001000 - 0x00001FFF : Data Memory (4KB)
//   0x00002000 - 0x0000200F : UART
//   0x00002010 - 0x0000201F : GPIO
//
// Author: Gaurav
//============================================================================

module soc_top #(
    parameter MEM_INIT_FILE = ""
) (
    input  wire        clk,
    input  wire        rst,

    // UART external pins
    input  wire        uart_rx,
    output wire        uart_tx,

    // GPIO external pins
    input  wire [31:0] gpio_in,
    output wire [31:0] gpio_out
);

    //------------------------------------------------------------------------
    // Internal wires — CPU ↔ Instruction Memory
    //------------------------------------------------------------------------
    wire [31:0] instr_addr;
    wire [31:0] instr_data;

    //------------------------------------------------------------------------
    // Internal wires — CPU ↔ Bus Interconnect (master side)
    //------------------------------------------------------------------------
    wire [31:0] cpu_data_addr;
    wire [31:0] cpu_data_wdata;
    wire        cpu_data_we;
    wire        cpu_data_re;
    wire [31:0] cpu_data_rdata;

    //------------------------------------------------------------------------
    // Internal wires — Bus Interconnect ↔ Data Memory (slave 0)
    //------------------------------------------------------------------------
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire        dmem_we;
    wire        dmem_re;
    wire [31:0] dmem_rdata;

    //------------------------------------------------------------------------
    // Internal wires — Bus Interconnect ↔ UART (slave 1)
    //------------------------------------------------------------------------
    wire [3:0]  uart_addr;
    wire [31:0] uart_wdata;
    wire        uart_we;
    wire        uart_re;
    wire [31:0] uart_rdata;

    //------------------------------------------------------------------------
    // Internal wires — Bus Interconnect ↔ GPIO (slave 2)
    //------------------------------------------------------------------------
    wire [3:0]  gpio_addr;
    wire [31:0] gpio_wdata;
    wire        gpio_we;
    wire        gpio_re;
    wire [31:0] gpio_rdata;

    //------------------------------------------------------------------------
    // CPU Core
    //------------------------------------------------------------------------
    cpu_core u_cpu (
        .clk        (clk),
        .rst        (rst),
        // Instruction fetch interface
        .instr_data (instr_data),
        .instr_addr (instr_addr),
        // Data memory interface
        .data_rdata (cpu_data_rdata),
        .data_addr  (cpu_data_addr),
        .data_wdata (cpu_data_wdata),
        .data_we    (cpu_data_we),
        .data_re    (cpu_data_re)
    );

    //------------------------------------------------------------------------
    // Instruction Memory (4KB, read-only from CPU perspective)
    //------------------------------------------------------------------------
    instr_mem #(
        .MEM_INIT_FILE (MEM_INIT_FILE)
    ) u_imem (
        .addr  (instr_addr),
        .rdata (instr_data)
    );

    //------------------------------------------------------------------------
    // Bus Interconnect — routes CPU data transactions to peripherals
    //------------------------------------------------------------------------
    bus_interconnect u_bus (
        // Master (CPU) side
        .cpu_addr   (cpu_data_addr),
        .cpu_wdata  (cpu_data_wdata),
        .cpu_we     (cpu_data_we),
        .cpu_re     (cpu_data_re),
        .cpu_rdata  (cpu_data_rdata),

        // Slave 0: Data Memory
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dmem_re    (dmem_re),
        .dmem_rdata (dmem_rdata),

        // Slave 1: UART
        .uart_addr  (uart_addr),
        .uart_wdata (uart_wdata),
        .uart_we    (uart_we),
        .uart_re    (uart_re),
        .uart_rdata (uart_rdata),

        // Slave 2: GPIO
        .gpio_addr  (gpio_addr),
        .gpio_wdata (gpio_wdata),
        .gpio_we    (gpio_we),
        .gpio_re    (gpio_re),
        .gpio_rdata (gpio_rdata)
    );

    //------------------------------------------------------------------------
    // Data Memory (4KB)
    //------------------------------------------------------------------------
    data_mem u_dmem (
        .clk      (clk),
        .addr     (dmem_addr),
        .wdata    (dmem_wdata),
        .we       (dmem_we),
        .re       (dmem_re),
        .mem_size (2'b10),
        .rdata    (dmem_rdata)
    );

    //------------------------------------------------------------------------
    // UART Peripheral
    //------------------------------------------------------------------------
    uart u_uart (
        .clk   (clk),
        .rst   (rst),
        .addr  (uart_addr),
        .wdata (uart_wdata),
        .we    (uart_we),
        .re    (uart_re),
        .rx    (uart_rx),
        .rdata (uart_rdata),
        .tx    (uart_tx)
    );

    //------------------------------------------------------------------------
    // GPIO Peripheral
    //------------------------------------------------------------------------
    gpio u_gpio (
        .clk      (clk),
        .rst      (rst),
        .addr     (gpio_addr),
        .wdata    (gpio_wdata),
        .we       (gpio_we),
        .re       (gpio_re),
        .gpio_in  (gpio_in),
        .rdata    (gpio_rdata),
        .gpio_out (gpio_out)
    );

endmodule


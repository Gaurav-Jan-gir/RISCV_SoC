//============================================================================
// Module: bus_interconnect
// Description: Bus Interconnect / Address Decoder for RISC-V SoC
//   Routes CPU bus transactions to the appropriate slave based on address.
//
//   Memory Map:
//     0x0000_0000 — 0x0000_0FFF : Instruction Memory (4 KB)
//     0x0000_1000 — 0x0000_1FFF : Data Memory        (4 KB)
//     0x0000_2000 — 0x0000_200F : UART               (16 bytes)
//     0x0000_2010 — 0x0000_201F : GPIO               (16 bytes)
//
//   Design: Purely combinational address decoder + read-data mux.
//   Each slave receives the CPU's addr/wdata directly; chip-select (cs)
//   signals gate the write-enable so only the addressed slave is written.
//============================================================================

module bus_interconnect (
    // ------------------------------------------------------------------
    // CPU-side (master) ports
    // ------------------------------------------------------------------
    input  wire [31:0] cpu_addr,
    input  wire [31:0] cpu_wdata,
    input  wire        cpu_we,
    input  wire        cpu_re,
    output reg  [31:0] cpu_rdata,

    // ------------------------------------------------------------------
    // Data Memory slave
    // ------------------------------------------------------------------
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    output wire        dmem_re,
    input  wire [31:0] dmem_rdata,

    // ------------------------------------------------------------------
    // UART slave
    // ------------------------------------------------------------------
    output wire [3:0]  uart_addr,
    output wire [31:0] uart_wdata,
    output wire        uart_we,
    output wire        uart_re,
    input  wire [31:0] uart_rdata,

    // ------------------------------------------------------------------
    // GPIO slave
    // ------------------------------------------------------------------
    output wire [3:0]  gpio_addr,
    output wire [31:0] gpio_wdata,
    output wire        gpio_we,
    output wire        gpio_re,
    input  wire [31:0] gpio_rdata
);

    // -----------------------------------------------------------------------
    // Chip-select signals (active high)
    // -----------------------------------------------------------------------
    // Addresses < 0x2000 route to Data Memory (0x0000_0000 - 0x0000_1FFF)
    wire cs_dmem = (cpu_addr < 32'h0000_2000);
    wire cs_uart = (cpu_addr[31:4] == 28'h0000200); // 0x0000_2000 - 0x0000_200F
    wire cs_gpio = (cpu_addr[31:4] == 28'h0000201); // 0x0000_2010 - 0x0000_201F

    // -----------------------------------------------------------------------
    // Address routing — pass full address to memories, low bits to peripherals
    // -----------------------------------------------------------------------
    assign dmem_addr  = cpu_addr;
    assign dmem_wdata = cpu_wdata;
    assign uart_addr  = cpu_addr[3:0];
    assign uart_wdata = cpu_wdata;
    assign gpio_addr  = cpu_addr[3:0];
    assign gpio_wdata = cpu_wdata;

    // -----------------------------------------------------------------------
    // Write-enable gating — only the selected slave sees we asserted
    // -----------------------------------------------------------------------
    assign dmem_we = cpu_we & cs_dmem;
    assign uart_we = cpu_we & cs_uart;
    assign gpio_we = cpu_we & cs_gpio;
    // imem has no write enable (ROM)

    // -----------------------------------------------------------------------
    // Read-enable gating
    // -----------------------------------------------------------------------
    assign dmem_re = cpu_re & cs_dmem;
    assign uart_re = cpu_re & cs_uart;
    assign gpio_re = cpu_re & cs_gpio;

    // -----------------------------------------------------------------------
    // Read-data multiplexer — select read data from addressed slave
    // -----------------------------------------------------------------------
    always @(*) begin
        cpu_rdata = 32'd0;  // Default: return zero for unmapped addresses
        if (cs_dmem)      cpu_rdata = dmem_rdata;
        else if (cs_uart) cpu_rdata = uart_rdata;
        else if (cs_gpio) cpu_rdata = gpio_rdata;
    end

endmodule

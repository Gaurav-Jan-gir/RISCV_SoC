//============================================================================
// Module: uart
// Description: UART Wrapper with Memory-Mapped Register Interface
//   Instantiates uart_tx and uart_rx, exposing a bus-friendly interface.
//
//   Register Map (word-addressed offsets):
//     0x0 (addr[3:0]=4'h0): TX_DATA  — write-only, write byte to transmit
//     0x4 (addr[3:0]=4'h4): RX_DATA  — read-only, last received byte
//     0x8 (addr[3:0]=4'h8): STATUS   — read-only
//                              bit 0: tx_busy
//                              bit 1: rx_valid (latched, cleared on RX_DATA read)
//============================================================================

module uart #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire        clk,
    input  wire        rst,

    // Bus interface
    input  wire [3:0]  addr,       // Register address (byte offset)
    input  wire [31:0] wdata,      // Write data from CPU
    input  wire        we,         // Write enable
    input  wire        re,         // Read enable
    output reg  [31:0] rdata,      // Read data to CPU

    // UART physical pins
    input  wire        rx,         // Serial input
    output wire        tx          // Serial output
);

    // -----------------------------------------------------------------------
    // Internal signals for TX
    // -----------------------------------------------------------------------
    reg        tx_start;
    reg  [7:0] tx_data_reg;
    wire       tx_busy;

    // -----------------------------------------------------------------------
    // Internal signals for RX
    // -----------------------------------------------------------------------
    wire [7:0] rx_data_raw;
    wire       rx_valid_raw;
    reg  [7:0] rx_data_latched;
    reg        rx_valid_latched;

    // -----------------------------------------------------------------------
    // TX submodule
    // -----------------------------------------------------------------------
    uart_tx #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_uart_tx (
        .clk      (clk),
        .rst      (rst),
        .tx_start (tx_start),
        .tx_data  (tx_data_reg),
        .tx       (tx),
        .tx_busy  (tx_busy)
    );

    // -----------------------------------------------------------------------
    // RX submodule
    // -----------------------------------------------------------------------
    uart_rx #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_uart_rx (
        .clk      (clk),
        .rst      (rst),
        .rx       (rx),
        .rx_data  (rx_data_raw),
        .rx_valid (rx_valid_raw)
    );

    // -----------------------------------------------------------------------
    // TX_DATA write logic — generate one-cycle tx_start on write to 0x0
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            tx_start    <= 1'b0;
            tx_data_reg <= 8'd0;
        end else begin
            tx_start <= 1'b0;  // Default: deassert
            if (we && addr[3:0] == 4'h0) begin
                tx_data_reg <= wdata[7:0];
                tx_start    <= 1'b1;
            end
        end
    end

    // -----------------------------------------------------------------------
    // RX data latch — capture byte when rx_valid pulses;
    // Clear rx_valid_latched when CPU reads RX_DATA register
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            rx_data_latched  <= 8'd0;
            rx_valid_latched <= 1'b0;
        end else begin
            if (rx_valid_raw) begin
                rx_data_latched  <= rx_data_raw;
                rx_valid_latched <= 1'b1;
            end else if (re && addr[3:0] == 4'h4) begin
                rx_valid_latched <= 1'b0;  // Clear on read
            end
        end
    end

    // -----------------------------------------------------------------------
    // Read multiplexer
    // -----------------------------------------------------------------------
    always @(*) begin
        rdata = 32'd0;
        if (re) begin
            case (addr[3:0])
                4'h0: rdata = 32'd0;                            // TX_DATA: write-only
                4'h4: rdata = {24'd0, rx_data_latched};         // RX_DATA
                4'h8: rdata = {30'd0, rx_valid_latched, tx_busy}; // STATUS
                default: rdata = 32'd0;
            endcase
        end
    end

endmodule

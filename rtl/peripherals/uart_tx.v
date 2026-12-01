//============================================================================
// Module: uart_tx
// Description: UART Transmitter — 8N1 format
//   - Start bit (low), 8 data bits (LSB first), 1 stop bit (high)
//   - Baud rate generated internally from CLK_FREQ / BAUD_RATE
//   - State machine: IDLE → START → DATA (×8) → STOP → IDLE
//============================================================================

module uart_tx #(
    parameter CLK_FREQ  = 50_000_000,   // System clock frequency (Hz)
    parameter BAUD_RATE = 115200         // Target baud rate
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tx_start,   // Pulse high for one cycle to begin TX
    input  wire [7:0] tx_data,    // Byte to transmit
    output reg        tx,         // Serial output line
    output wire       tx_busy     // High while transmitting
);

    // -----------------------------------------------------------------------
    // Baud rate divider
    // -----------------------------------------------------------------------
    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    // -----------------------------------------------------------------------
    // State encoding
    // -----------------------------------------------------------------------
    localparam [2:0] S_IDLE  = 3'd0,
                     S_START = 3'd1,
                     S_DATA  = 3'd2,
                     S_STOP  = 3'd3;

    // -----------------------------------------------------------------------
    // Internal registers
    // -----------------------------------------------------------------------
    reg [2:0]  state;
    reg [15:0] baud_cnt;     // Counter for baud tick generation
    reg [2:0]  bit_idx;      // Current data bit index (0–7)
    reg [7:0]  shift_reg;    // Shift register holding data being sent

    // -----------------------------------------------------------------------
    // Busy flag — active whenever not idle
    // -----------------------------------------------------------------------
    assign tx_busy = (state != S_IDLE);

    // -----------------------------------------------------------------------
    // TX state machine
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state    <= S_IDLE;
            tx       <= 1'b1;       // Idle line is high
            baud_cnt <= 16'd0;
            bit_idx  <= 3'd0;
            shift_reg <= 8'd0;
        end else begin
            case (state)
                // ---------------------------------------------------------
                // IDLE: wait for tx_start pulse
                // ---------------------------------------------------------
                S_IDLE: begin
                    tx       <= 1'b1;
                    baud_cnt <= 16'd0;
                    bit_idx  <= 3'd0;
                    if (tx_start) begin
                        shift_reg <= tx_data;   // Latch data
                        state     <= S_START;
                    end
                end

                // ---------------------------------------------------------
                // START: drive line low for one bit period
                // ---------------------------------------------------------
                S_START: begin
                    tx <= 1'b0;
                    if (baud_cnt == CLKS_PER_BIT - 1) begin
                        baud_cnt <= 16'd0;
                        state    <= S_DATA;
                    end else begin
                        baud_cnt <= baud_cnt + 16'd1;
                    end
                end

                // ---------------------------------------------------------
                // DATA: send 8 bits, LSB first
                // ---------------------------------------------------------
                S_DATA: begin
                    tx <= shift_reg[0];
                    if (baud_cnt == CLKS_PER_BIT - 1) begin
                        baud_cnt  <= 16'd0;
                        shift_reg <= {1'b0, shift_reg[7:1]};   // Shift right
                        if (bit_idx == 3'd7) begin
                            state <= S_STOP;
                        end else begin
                            bit_idx <= bit_idx + 3'd1;
                        end
                    end else begin
                        baud_cnt <= baud_cnt + 16'd1;
                    end
                end

                // ---------------------------------------------------------
                // STOP: drive line high for one bit period
                // ---------------------------------------------------------
                S_STOP: begin
                    tx <= 1'b1;
                    if (baud_cnt == CLKS_PER_BIT - 1) begin
                        baud_cnt <= 16'd0;
                        state    <= S_IDLE;
                    end else begin
                        baud_cnt <= baud_cnt + 16'd1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

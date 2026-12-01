//============================================================================
// Module: uart_rx
// Description: UART Receiver — 8N1 format with 16× oversampling
//   - Detects start bit falling edge in IDLE
//   - Samples data at mid-bit (count to 8 at 16× rate = centre of bit)
//   - Outputs received byte and a one-cycle rx_valid pulse
//   - State machine: IDLE → START → DATA (×8) → STOP → IDLE
//============================================================================

module uart_rx #(
    parameter CLK_FREQ  = 50_000_000,   // System clock frequency (Hz)
    parameter BAUD_RATE = 115200         // Target baud rate
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,          // Serial input line
    output reg  [7:0] rx_data,     // Received byte
    output reg        rx_valid     // Pulse high for one cycle when byte ready
);

    // -----------------------------------------------------------------------
    // 16× oversampling divider
    // -----------------------------------------------------------------------
    localparam CLKS_PER_BIT    = CLK_FREQ / BAUD_RATE;
    localparam CLKS_PER_SAMPLE = CLKS_PER_BIT / 16;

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
    reg [15:0] clk_cnt;         // Clock counter for 16× sample tick
    reg [3:0]  sample_cnt;      // 16× sample counter within a bit period
    reg [2:0]  bit_idx;         // Current data bit index (0–7)
    reg [7:0]  shift_reg;       // Shift register for incoming data

    // -----------------------------------------------------------------------
    // Double-flop synchronizer for metastability on rx input
    // -----------------------------------------------------------------------
    reg rx_sync_0, rx_sync_1;
    always @(posedge clk) begin
        if (rst) begin
            rx_sync_0 <= 1'b1;
            rx_sync_1 <= 1'b1;
        end else begin
            rx_sync_0 <= rx;
            rx_sync_1 <= rx_sync_0;
        end
    end
    wire rx_s = rx_sync_1;  // Synchronized rx signal

    // -----------------------------------------------------------------------
    // RX state machine
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state      <= S_IDLE;
            clk_cnt    <= 16'd0;
            sample_cnt <= 4'd0;
            bit_idx    <= 3'd0;
            shift_reg  <= 8'd0;
            rx_data    <= 8'd0;
            rx_valid   <= 1'b0;
        end else begin
            rx_valid <= 1'b0;  // Default: deassert valid pulse

            case (state)
                // ---------------------------------------------------------
                // IDLE: wait for falling edge (start bit)
                // ---------------------------------------------------------
                S_IDLE: begin
                    clk_cnt    <= 16'd0;
                    sample_cnt <= 4'd0;
                    bit_idx    <= 3'd0;
                    if (rx_s == 1'b0) begin
                        state <= S_START;
                    end
                end

                // ---------------------------------------------------------
                // START: sample at mid-bit to confirm start bit is still low
                // Count 8 samples (half a bit period) then check
                // ---------------------------------------------------------
                S_START: begin
                    if (clk_cnt == CLKS_PER_SAMPLE - 1) begin
                        clk_cnt <= 16'd0;
                        if (sample_cnt == 4'd7) begin
                            // Mid-bit: verify start bit is still low
                            sample_cnt <= 4'd0;
                            if (rx_s == 1'b0) begin
                                state <= S_DATA;  // Valid start bit
                            end else begin
                                state <= S_IDLE;  // Glitch, abort
                            end
                        end else begin
                            sample_cnt <= sample_cnt + 4'd1;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                // ---------------------------------------------------------
                // DATA: sample 8 bits at mid-bit (every 16 samples)
                // ---------------------------------------------------------
                S_DATA: begin
                    if (clk_cnt == CLKS_PER_SAMPLE - 1) begin
                        clk_cnt <= 16'd0;
                        if (sample_cnt == 4'd15) begin
                            // Mid-bit of next bit: sample
                            sample_cnt <= 4'd0;
                            shift_reg  <= {rx_s, shift_reg[7:1]};  // LSB first
                            if (bit_idx == 3'd7) begin
                                state <= S_STOP;
                            end else begin
                                bit_idx <= bit_idx + 3'd1;
                            end
                        end else begin
                            sample_cnt <= sample_cnt + 4'd1;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                // ---------------------------------------------------------
                // STOP: wait for stop bit period, then output data
                // ---------------------------------------------------------
                S_STOP: begin
                    if (clk_cnt == CLKS_PER_SAMPLE - 1) begin
                        clk_cnt <= 16'd0;
                        if (sample_cnt == 4'd15) begin
                            // Stop bit period complete
                            rx_data  <= shift_reg;
                            rx_valid <= 1'b1;
                            state    <= S_IDLE;
                        end else begin
                            sample_cnt <= sample_cnt + 4'd1;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule

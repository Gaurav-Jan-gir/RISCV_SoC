//============================================================================
// Module: gpio
// Description: 32-bit General Purpose I/O with direction control
//
//   Register Map (word-addressed offsets):
//     0x0 (addr[3:0]=4'h0): GPIO_DIR  — R/W, direction (0=input, 1=output)
//     0x4 (addr[3:0]=4'h4): GPIO_OUT  — R/W, output data register
//     0x8 (addr[3:0]=4'h8): GPIO_IN   — R/O, sampled input pin values
//============================================================================

module gpio (
    input  wire        clk,
    input  wire        rst,

    // Bus interface
    input  wire [3:0]  addr,        // Register address (byte offset)
    input  wire [31:0] wdata,       // Write data from CPU
    input  wire        we,          // Write enable
    input  wire        re,          // Read enable
    output reg  [31:0] rdata,       // Read data to CPU

    // GPIO pins
    input  wire [31:0] gpio_in,     // External input pins
    output wire [31:0] gpio_out     // External output pins
);

    // -----------------------------------------------------------------------
    // Registers
    // -----------------------------------------------------------------------
    reg [31:0] dir_reg;     // Direction: 0=input, 1=output
    reg [31:0] out_reg;     // Output data

    // -----------------------------------------------------------------------
    // Output assignment — directly from output register
    // (In a real design, dir_reg would gate tri-state buffers on the pads.)
    // -----------------------------------------------------------------------
    assign gpio_out = out_reg;

    // -----------------------------------------------------------------------
    // Synchronous write
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            dir_reg <= 32'd0;   // Default: all inputs
            out_reg <= 32'd0;
        end else if (we) begin
            case (addr[3:0])
                4'h0: dir_reg <= wdata;
                4'h4: out_reg <= wdata;
                // 4'h8: GPIO_IN is read-only, writes ignored
                default: ;  // No action
            endcase
        end
    end

    // -----------------------------------------------------------------------
    // Combinational read multiplexer
    // -----------------------------------------------------------------------
    always @(*) begin
        rdata = 32'd0;
        if (re) begin
            case (addr[3:0])
                4'h0: rdata = dir_reg;
                4'h4: rdata = out_reg;
                4'h8: rdata = gpio_in;
                default: rdata = 32'd0;
            endcase
        end
    end

endmodule

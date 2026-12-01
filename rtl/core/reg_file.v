//==============================================================================
// Module: reg_file
// Description: 32x32-bit register file for RV32I CPU.
//              Two combinational read ports, one synchronous write port.
//              Register x0 is hardwired to zero.
//==============================================================================

module reg_file (
    input  wire        clk,         // System clock
    input  wire        rst,         // Synchronous reset (active high)
    // Read port 1
    input  wire [4:0]  rs1_addr,    // Source register 1 address
    output wire [31:0] rs1_data,    // Source register 1 data
    // Read port 2
    input  wire [4:0]  rs2_addr,    // Source register 2 address
    output wire [31:0] rs2_data,    // Source register 2 data
    // Write port
    input  wire [4:0]  rd_addr,     // Destination register address
    input  wire [31:0] write_data,  // Data to write
    input  wire        reg_write    // Write enable
);

    // 32 registers, each 32 bits wide
    reg [31:0] registers [0:31];

    // Combinational read — x0 always returns 0
    assign rs1_data = (rs1_addr == 5'b0) ? 32'b0 : registers[rs1_addr];
    assign rs2_data = (rs2_addr == 5'b0) ? 32'b0 : registers[rs2_addr];

    // Synchronous write with reset
    integer i;
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                registers[i] <= 32'b0;
            end
        end else if (reg_write && (rd_addr != 5'b0)) begin
            // Write to register, but never write to x0
            registers[rd_addr] <= write_data;
        end
    end

endmodule

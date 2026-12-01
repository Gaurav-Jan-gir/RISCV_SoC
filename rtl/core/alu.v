//==============================================================================
// Module: alu
// Description: 32-bit Arithmetic Logic Unit for RV32I single-cycle CPU.
//              Supports ADD, SUB, AND, OR, XOR, SLT, SLTU, SLL, SRL, SRA.
//              Outputs a zero flag when result == 0.
//
// ALU Control Encoding:
//   4'b0000 : ADD
//   4'b0001 : SUB
//   4'b0010 : AND
//   4'b0011 : OR
//   4'b0100 : XOR
//   4'b0101 : SLT  (signed compare)
//   4'b0110 : SLTU (unsigned compare)
//   4'b0111 : SLL  (shift left logical)
//   4'b1000 : SRL  (shift right logical)
//   4'b1001 : SRA  (shift right arithmetic)
//==============================================================================

module alu (
    input  wire [31:0] operand_a,   // First operand (rs1)
    input  wire [31:0] operand_b,   // Second operand (rs2 or immediate)
    input  wire [3:0]  alu_ctrl,    // ALU operation select
    output reg  [31:0] result,      // ALU result
    output wire        zero         // Zero flag: 1 when result == 0
);

    // Zero flag is asserted when the result is zero
    assign zero = (result == 32'b0);

    // Shift amount is lower 5 bits of operand_b
    wire [4:0] shamt;
    assign shamt = operand_b[4:0];

    // ALU operation mux — purely combinational
    always @(*) begin
        case (alu_ctrl)
            4'b0000: result = operand_a + operand_b;                        // ADD
            4'b0001: result = operand_a - operand_b;                        // SUB
            4'b0010: result = operand_a & operand_b;                        // AND
            4'b0011: result = operand_a | operand_b;                        // OR
            4'b0100: result = operand_a ^ operand_b;                        // XOR
            4'b0101: result = {31'b0, $signed(operand_a) < $signed(operand_b)};  // SLT
            4'b0110: result = {31'b0, operand_a < operand_b};               // SLTU
            4'b0111: result = operand_a << shamt;                           // SLL
            4'b1000: result = operand_a >> shamt;                           // SRL
            4'b1001: result = $signed(operand_a) >>> shamt;                 // SRA
            default: result = 32'b0;
        endcase
    end

endmodule

//==============================================================================
// Module: imm_gen
// Description: Immediate generator for RV32I CPU.
//              Extracts and sign-extends immediates from the 32-bit instruction
//              word based on the opcode field (instr[6:0]).
//
// Supported formats:
//   I-type : Loads, ALU-immediate, JALR
//   S-type : Stores
//   B-type : Branches
//   U-type : LUI, AUIPC
//   J-type : JAL
//==============================================================================

module imm_gen (
    input  wire [31:0] instr,       // Full 32-bit instruction
    output reg  [31:0] imm          // Sign-extended immediate
);

    // Opcode field
    wire [6:0] opcode;
    assign opcode = instr[6:0];

    // RV32I opcode definitions (local)
    localparam OP_LOAD   = 7'b0000011;
    localparam OP_IMM    = 7'b0010011;
    localparam OP_JALR   = 7'b1100111;
    localparam OP_STORE  = 7'b0100011;
    localparam OP_BRANCH = 7'b1100011;
    localparam OP_LUI    = 7'b0110111;
    localparam OP_AUIPC  = 7'b0010111;
    localparam OP_JAL    = 7'b1101111;

    always @(*) begin
        case (opcode)
            // I-type: instr[31:20] sign-extended to 32 bits
            OP_LOAD,
            OP_IMM,
            OP_JALR: begin
                imm = {{20{instr[31]}}, instr[31:20]};
            end

            // S-type: {instr[31:25], instr[11:7]} sign-extended
            OP_STORE: begin
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            end

            // B-type: {instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}
            OP_BRANCH: begin
                imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            end

            // U-type: {instr[31:12], 12'b0}
            OP_LUI,
            OP_AUIPC: begin
                imm = {instr[31:12], 12'b0};
            end

            // J-type: {instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}
            OP_JAL: begin
                imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            end

            default: begin
                imm = 32'b0;
            end
        endcase
    end

endmodule

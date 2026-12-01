//==============================================================================
// Module: control_unit
// Description: Main control unit and ALU control for RV32I single-cycle CPU.
//              Decodes the opcode to produce datapath control signals, then
//              combines alu_op with funct3/funct7 to generate alu_ctrl.
//
// Supported instructions:
//   R-type (ADD, SUB, AND, OR, XOR, SLT, SLTU, SLL, SRL, SRA)
//   I-type ALU (ADDI, ANDI, ORI, XORI, SLTI, SLTIU, SLLI, SRLI, SRAI)
//   Load (LB, LH, LW, LBU, LHU)
//   Store (SB, SH, SW)
//   Branch (BEQ, BNE, BLT, BGE, BLTU, BGEU)
//   JAL, JALR, LUI, AUIPC
//==============================================================================

module control_unit (
    input  wire [6:0] opcode,       // instr[6:0]
    input  wire [2:0] funct3,       // instr[14:12]
    input  wire [6:0] funct7,       // instr[31:25]
    // Datapath control signals
    output reg        reg_write,    // Write enable for register file
    output reg        alu_src,      // 0: rs2, 1: immediate
    output reg        mem_read,     // Read from data memory
    output reg        mem_write,    // Write to data memory
    output reg        mem_to_reg,   // 0: ALU result, 1: memory data
    output reg        branch,       // Branch instruction
    output reg        jump,         // JAL
    output reg        jalr,         // JALR
    output reg        lui,          // LUI
    output reg        auipc,        // AUIPC
    output reg  [1:0] alu_op,       // 00: add, 01: sub(branch), 10: R-type, 11: I-type
    output reg  [3:0] alu_ctrl      // ALU operation select
);

    // -------------------------------------------------------------------------
    // RV32I opcode definitions
    // -------------------------------------------------------------------------
    localparam OP_R_TYPE = 7'b0110011;
    localparam OP_I_ALU  = 7'b0010011;
    localparam OP_LOAD   = 7'b0000011;
    localparam OP_STORE  = 7'b0100011;
    localparam OP_BRANCH = 7'b1100011;
    localparam OP_JAL    = 7'b1101111;
    localparam OP_JALR   = 7'b1100111;
    localparam OP_LUI    = 7'b0110111;
    localparam OP_AUIPC  = 7'b0010111;

    // -------------------------------------------------------------------------
    // Main decoder: opcode -> control signals
    // -------------------------------------------------------------------------
    always @(*) begin
        // Defaults — all signals inactive
        reg_write  = 1'b0;
        alu_src    = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        mem_to_reg = 1'b0;
        branch     = 1'b0;
        jump       = 1'b0;
        jalr       = 1'b0;
        lui        = 1'b0;
        auipc      = 1'b0;
        alu_op     = 2'b00;

        case (opcode)
            OP_R_TYPE: begin
                reg_write = 1'b1;
                alu_op    = 2'b10;  // R-type: ALU ctrl from funct3/funct7
            end

            OP_I_ALU: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;   // Use immediate
                alu_op    = 2'b11;  // I-type ALU
            end

            OP_LOAD: begin
                reg_write  = 1'b1;
                alu_src    = 1'b1;  // rs1 + imm = address
                mem_read   = 1'b1;
                mem_to_reg = 1'b1;
                alu_op     = 2'b00; // ADD for address calc
            end

            OP_STORE: begin
                alu_src   = 1'b1;   // rs1 + imm = address
                mem_write = 1'b1;
                alu_op    = 2'b00;  // ADD for address calc
            end

            OP_BRANCH: begin
                branch = 1'b1;
                alu_op = 2'b01;     // SUB for comparison
            end

            OP_JAL: begin
                reg_write = 1'b1;   // Write PC+4 to rd
                jump      = 1'b1;
            end

            OP_JALR: begin
                reg_write = 1'b1;   // Write PC+4 to rd
                alu_src   = 1'b1;   // rs1 + imm = target
                jalr      = 1'b1;
                alu_op    = 2'b00;  // ADD for target calc
            end

            OP_LUI: begin
                reg_write = 1'b1;
                lui       = 1'b1;
            end

            OP_AUIPC: begin
                reg_write = 1'b1;
                auipc     = 1'b1;
            end

            default: begin
                // NOP / unsupported — all zeros (already set by defaults)
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // ALU control: alu_op + funct3 + funct7 -> alu_ctrl[3:0]
    // -------------------------------------------------------------------------
    always @(*) begin
        alu_ctrl = 4'b0000; // Default: ADD

        case (alu_op)
            2'b00: begin
                // Load / Store / JALR — always ADD
                alu_ctrl = 4'b0000;
            end

            2'b01: begin
                // Branch — always SUB (for comparison)
                alu_ctrl = 4'b0001;
            end

            2'b10: begin
                // R-type: decode from funct3 + funct7
                case (funct3)
                    3'b000: alu_ctrl = (funct7[5]) ? 4'b0001 : 4'b0000; // SUB / ADD
                    3'b001: alu_ctrl = 4'b0111; // SLL
                    3'b010: alu_ctrl = 4'b0101; // SLT
                    3'b011: alu_ctrl = 4'b0110; // SLTU
                    3'b100: alu_ctrl = 4'b0100; // XOR
                    3'b101: alu_ctrl = (funct7[5]) ? 4'b1001 : 4'b1000; // SRA / SRL
                    3'b110: alu_ctrl = 4'b0011; // OR
                    3'b111: alu_ctrl = 4'b0010; // AND
                    default: alu_ctrl = 4'b0000;
                endcase
            end

            2'b11: begin
                // I-type ALU: decode from funct3 (funct7 only for shifts)
                case (funct3)
                    3'b000: alu_ctrl = 4'b0000; // ADDI (no SUBI in RV32I)
                    3'b001: alu_ctrl = 4'b0111; // SLLI
                    3'b010: alu_ctrl = 4'b0101; // SLTI
                    3'b011: alu_ctrl = 4'b0110; // SLTIU
                    3'b100: alu_ctrl = 4'b0100; // XORI
                    3'b101: alu_ctrl = (funct7[5]) ? 4'b1001 : 4'b1000; // SRAI / SRLI
                    3'b110: alu_ctrl = 4'b0011; // ORI
                    3'b111: alu_ctrl = 4'b0010; // ANDI
                    default: alu_ctrl = 4'b0000;
                endcase
            end

            default: begin
                alu_ctrl = 4'b0000;
            end
        endcase
    end

endmodule

//==============================================================================
// Module: cpu_core
// Description: Top-level RV32I single-cycle CPU core.
//              Integrates ALU, register file, immediate generator, and control
//              unit into a complete single-cycle datapath.
//
// Datapath stages (all in one cycle):
//   1. Fetch     — PC drives instr_addr; external memory returns instr_data
//   2. Decode    — Extract fields, generate immediates, read registers
//   3. Execute   — ALU computation
//   4. Memory    — Load/store via data_addr, data_wdata, data_we, data_re
//   5. Writeback — Select result (ALU, memory, PC+4, imm) and write to rd
//
// Memory interface:
//   Instruction memory is read-only, directly addressed by PC.
//   Data memory is accessed via address/data/control signals.
//
// Next-PC logic:
//   PC+4          — sequential
//   PC+imm        — taken branch or JAL
//   (rs1+imm)&~1  — JALR
//==============================================================================

module cpu_core (
    input  wire        clk,          // System clock
    input  wire        rst,          // Synchronous reset (active high)
    // Instruction memory interface
    output wire [31:0] instr_addr,   // Instruction fetch address (PC)
    input  wire [31:0] instr_data,   // Fetched instruction word
    // Data memory interface
    output wire [31:0] data_addr,    // Data memory address
    output wire [31:0] data_wdata,   // Data to write to memory
    output wire        data_we,      // Data memory write enable
    output wire        data_re,      // Data memory read enable
    input  wire [31:0] data_rdata    // Data read from memory
);

    // =========================================================================
    // Program Counter
    // =========================================================================
    reg [31:0] pc;

    assign instr_addr = pc;

    // =========================================================================
    // Instruction decode — field extraction
    // =========================================================================
    wire [6:0] opcode = instr_data[6:0];
    wire [4:0] rd     = instr_data[11:7];
    wire [2:0] funct3 = instr_data[14:12];
    wire [4:0] rs1    = instr_data[19:15];
    wire [4:0] rs2    = instr_data[24:20];
    wire [6:0] funct7 = instr_data[31:25];

    // =========================================================================
    // Control Unit
    // =========================================================================
    wire        ctrl_reg_write;
    wire        ctrl_alu_src;
    wire        ctrl_mem_read;
    wire        ctrl_mem_write;
    wire        ctrl_mem_to_reg;
    wire        ctrl_branch;
    wire        ctrl_jump;
    wire        ctrl_jalr;
    wire        ctrl_lui;
    wire        ctrl_auipc;
    wire [1:0]  ctrl_alu_op;
    wire [3:0]  ctrl_alu_ctrl;

    control_unit u_control (
        .opcode    (opcode),
        .funct3    (funct3),
        .funct7    (funct7),
        .reg_write (ctrl_reg_write),
        .alu_src   (ctrl_alu_src),
        .mem_read  (ctrl_mem_read),
        .mem_write (ctrl_mem_write),
        .mem_to_reg(ctrl_mem_to_reg),
        .branch    (ctrl_branch),
        .jump      (ctrl_jump),
        .jalr      (ctrl_jalr),
        .lui       (ctrl_lui),
        .auipc     (ctrl_auipc),
        .alu_op    (ctrl_alu_op),
        .alu_ctrl  (ctrl_alu_ctrl)
    );

    // =========================================================================
    // Immediate Generator
    // =========================================================================
    wire [31:0] imm;

    imm_gen u_imm_gen (
        .instr (instr_data),
        .imm   (imm)
    );

    // =========================================================================
    // Register File
    // =========================================================================
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] rd_write_data;

    reg_file u_reg_file (
        .clk        (clk),
        .rst        (rst),
        .rs1_addr   (rs1),
        .rs1_data   (rs1_data),
        .rs2_addr   (rs2),
        .rs2_data   (rs2_data),
        .rd_addr    (rd),
        .write_data (rd_write_data),
        .reg_write  (ctrl_reg_write)
    );

    // =========================================================================
    // ALU
    // =========================================================================
    wire [31:0] alu_operand_b;
    wire [31:0] alu_result;
    wire        alu_zero;

    // ALU input B: rs2 or sign-extended immediate
    assign alu_operand_b = ctrl_alu_src ? imm : rs2_data;

    alu u_alu (
        .operand_a (rs1_data),
        .operand_b (alu_operand_b),
        .alu_ctrl  (ctrl_alu_ctrl),
        .result    (alu_result),
        .zero      (alu_zero)
    );

    // =========================================================================
    // Data Memory Interface
    // =========================================================================
    assign data_addr  = alu_result;   // Address = ALU result (rs1 + imm)
    assign data_wdata = rs2_data;     // Store data = rs2
    assign data_we    = ctrl_mem_write;
    assign data_re    = ctrl_mem_read;

    // =========================================================================
    // Branch Resolution
    // =========================================================================
    // Determine if a branch is taken based on funct3 and ALU comparison.
    // For branches, ALU performs SUB (rs1 - rs2).
    reg branch_taken;

    always @(*) begin
        branch_taken = 1'b0;
        if (ctrl_branch) begin
            case (funct3)
                3'b000: branch_taken =  alu_zero;                          // BEQ
                3'b001: branch_taken = ~alu_zero;                          // BNE
                3'b100: branch_taken = ($signed(rs1_data) < $signed(rs2_data));   // BLT
                3'b101: branch_taken = ($signed(rs1_data) >= $signed(rs2_data));  // BGE
                3'b110: branch_taken = (rs1_data < rs2_data);              // BLTU
                3'b111: branch_taken = (rs1_data >= rs2_data);             // BGEU
                default: branch_taken = 1'b0;
            endcase
        end
    end

    // =========================================================================
    // Write-Back Mux
    // =========================================================================
    // Select data to write back to rd:
    //   - LUI:   immediate value
    //   - AUIPC: PC + immediate
    //   - JAL/JALR: PC + 4 (return address)
    //   - Load:  memory read data
    //   - Other: ALU result
    wire [31:0] pc_plus_4;
    assign pc_plus_4 = pc + 32'd4;

    assign rd_write_data = ctrl_lui   ? imm :
                           ctrl_auipc ? (pc + imm) :
                           (ctrl_jump | ctrl_jalr) ? pc_plus_4 :
                           ctrl_mem_to_reg ? data_rdata :
                           alu_result;

    // =========================================================================
    // Next PC Logic
    // =========================================================================
    wire [31:0] branch_target;
    wire [31:0] jalr_target;

    assign branch_target = pc + imm;                        // PC + imm (branch/JAL)
    assign jalr_target   = (rs1_data + imm) & 32'hFFFFFFFE; // (rs1 + imm) & ~1

    always @(posedge clk) begin
        if (rst) begin
            pc <= 32'b0;
        end else if (ctrl_jalr) begin
            pc <= jalr_target;
        end else if (ctrl_jump) begin
            pc <= branch_target;       // JAL: PC + imm
        end else if (branch_taken) begin
            pc <= branch_target;       // Taken branch: PC + imm
        end else begin
            pc <= pc_plus_4;           // Sequential: PC + 4
        end
    end

endmodule

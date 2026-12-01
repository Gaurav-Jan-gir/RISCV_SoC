//============================================================================
// Testbench: tb_alu
// Description: Self-checking testbench for ALU module.
//              Tests all RV32I ALU operations with various input patterns
//              including positive, negative, zero, and overflow values.
//
// Generates: alu_tb.vcd
// Author: Gaurav
//============================================================================

`timescale 1ns / 1ps

module tb_alu;

    //------------------------------------------------------------------------
    // ALU operation encodings (must match alu.v definitions)
    //------------------------------------------------------------------------
    localparam ALU_ADD  = 4'b0000;
    localparam ALU_SUB  = 4'b0001;
    localparam ALU_AND  = 4'b0010;
    localparam ALU_OR   = 4'b0011;
    localparam ALU_XOR  = 4'b0100;
    localparam ALU_SLT  = 4'b0101;
    localparam ALU_SLTU = 4'b0110;
    localparam ALU_SLL  = 4'b0111;
    localparam ALU_SRL  = 4'b1000;
    localparam ALU_SRA  = 4'b1001;

    //------------------------------------------------------------------------
    // DUT signals
    //------------------------------------------------------------------------
    reg  [31:0] a, b;
    reg  [3:0]  alu_op;
    wire [31:0] result;
    wire        zero;

    //------------------------------------------------------------------------
    // Instantiate ALU
    //------------------------------------------------------------------------
    alu u_alu (
        .operand_a (a),
        .operand_b (b),
        .alu_ctrl  (alu_op),
        .result    (result),
        .zero      (zero)
    );

    //------------------------------------------------------------------------
    // Test infrastructure
    //------------------------------------------------------------------------
    integer pass_count = 0;
    integer fail_count = 0;
    integer test_num   = 0;

    task check;
        input [31:0] expected;
        input [127:0] test_name; // 16 chars max for name
    begin
        test_num = test_num + 1;
        if (result === expected) begin
            pass_count = pass_count + 1;
            $display("[PASS] Test %0d: %0s | a=0x%08h b=0x%08h op=%04b => result=0x%08h (expected 0x%08h)",
                     test_num, test_name, a, b, alu_op, result, expected);
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] Test %0d: %0s | a=0x%08h b=0x%08h op=%04b => result=0x%08h (expected 0x%08h)",
                     test_num, test_name, a, b, alu_op, result, expected);
        end
    end
    endtask

    //------------------------------------------------------------------------
    // Main test stimulus
    //------------------------------------------------------------------------
    initial begin
        $dumpfile("alu_tb.vcd");
        $dumpvars(0, tb_alu);

        $display("========================================================");
        $display("  ALU Testbench — RISC-V RV32I");
        $display("========================================================");

        // ===== ADD Tests =====
        $display("\n--- ADD Tests ---");

        a = 32'd5;        b = 32'd10;       alu_op = ALU_ADD; #10;
        check(32'd15, "ADD pos+pos");

        a = 32'd0;        b = 32'd0;        alu_op = ALU_ADD; #10;
        check(32'd0, "ADD zero+zero");

        a = 32'hFFFFFFFF; b = 32'd1;        alu_op = ALU_ADD; #10;
        check(32'd0, "ADD overflow");

        a = -32'sd5;      b = 32'd10;       alu_op = ALU_ADD; #10;
        check(32'd5, "ADD neg+pos");

        a = -32'sd100;    b = -32'sd50;     alu_op = ALU_ADD; #10;
        check(-32'sd150, "ADD neg+neg");

        a = 32'h7FFFFFFF; b = 32'd1;        alu_op = ALU_ADD; #10;
        check(32'h80000000, "ADD max+1");

        // ===== SUB Tests =====
        $display("\n--- SUB Tests ---");

        a = 32'd10;       b = 32'd5;        alu_op = ALU_SUB; #10;
        check(32'd5, "SUB pos-pos");

        a = 32'd5;        b = 32'd5;        alu_op = ALU_SUB; #10;
        check(32'd0, "SUB equal");

        a = 32'd0;        b = 32'd1;        alu_op = ALU_SUB; #10;
        check(32'hFFFFFFFF, "SUB underflow");

        a = -32'sd5;      b = -32'sd10;     alu_op = ALU_SUB; #10;
        check(32'd5, "SUB neg-neg");

        a = 32'h80000000; b = 32'd1;        alu_op = ALU_SUB; #10;
        check(32'h7FFFFFFF, "SUB min-1");

        // ===== AND Tests =====
        $display("\n--- AND Tests ---");

        a = 32'hFF00FF00; b = 32'h0F0F0F0F; alu_op = ALU_AND; #10;
        check(32'h0F000F00, "AND pattern");

        a = 32'hFFFFFFFF; b = 32'h12345678; alu_op = ALU_AND; #10;
        check(32'h12345678, "AND all-ones");

        a = 32'h00000000; b = 32'hFFFFFFFF; alu_op = ALU_AND; #10;
        check(32'h00000000, "AND zero");

        // ===== OR Tests =====
        $display("\n--- OR Tests ---");

        a = 32'hFF00FF00; b = 32'h00FF00FF; alu_op = ALU_OR; #10;
        check(32'hFFFFFFFF, "OR complement");

        a = 32'h00000000; b = 32'h00000000; alu_op = ALU_OR; #10;
        check(32'h00000000, "OR zeros");

        a = 32'hA5A5A5A5; b = 32'h5A5A5A5A; alu_op = ALU_OR; #10;
        check(32'hFFFFFFFF, "OR pattern");

        // ===== XOR Tests =====
        $display("\n--- XOR Tests ---");

        a = 32'hFF00FF00; b = 32'hFF00FF00; alu_op = ALU_XOR; #10;
        check(32'h00000000, "XOR same");

        a = 32'hFFFFFFFF; b = 32'h00000000; alu_op = ALU_XOR; #10;
        check(32'hFFFFFFFF, "XOR w/zero");

        a = 32'hA5A5A5A5; b = 32'h5A5A5A5A; alu_op = ALU_XOR; #10;
        check(32'hFFFFFFFF, "XOR pattern");

        // ===== SLT (Signed Less Than) Tests =====
        $display("\n--- SLT Tests ---");

        a = 32'd5;        b = 32'd10;       alu_op = ALU_SLT; #10;
        check(32'd1, "SLT 5<10");

        a = 32'd10;       b = 32'd5;        alu_op = ALU_SLT; #10;
        check(32'd0, "SLT 10<5");

        a = -32'sd1;      b = 32'd1;        alu_op = ALU_SLT; #10;
        check(32'd1, "SLT -1<1");

        a = 32'd1;        b = -32'sd1;      alu_op = ALU_SLT; #10;
        check(32'd0, "SLT 1<-1");

        a = 32'd5;        b = 32'd5;        alu_op = ALU_SLT; #10;
        check(32'd0, "SLT equal");

        // ===== SLTU (Unsigned Less Than) Tests =====
        $display("\n--- SLTU Tests ---");

        a = 32'd5;        b = 32'd10;       alu_op = ALU_SLTU; #10;
        check(32'd1, "SLTU 5<10");

        a = 32'hFFFFFFFF; b = 32'd1;        alu_op = ALU_SLTU; #10;
        check(32'd0, "SLTU max<1");

        a = 32'd1;        b = 32'hFFFFFFFF; alu_op = ALU_SLTU; #10;
        check(32'd1, "SLTU 1<max");

        a = 32'd0;        b = 32'd0;        alu_op = ALU_SLTU; #10;
        check(32'd0, "SLTU 0<0");

        // ===== SLL (Shift Left Logical) Tests =====
        $display("\n--- SLL Tests ---");

        a = 32'd1;        b = 32'd0;        alu_op = ALU_SLL; #10;
        check(32'd1, "SLL by 0");

        a = 32'd1;        b = 32'd4;        alu_op = ALU_SLL; #10;
        check(32'd16, "SLL 1<<4");

        a = 32'd1;        b = 32'd31;       alu_op = ALU_SLL; #10;
        check(32'h80000000, "SLL 1<<31");

        a = 32'hDEADBEEF; b = 32'd8;        alu_op = ALU_SLL; #10;
        check(32'hADBEEF00, "SLL pattern");

        // ===== SRL (Shift Right Logical) Tests =====
        $display("\n--- SRL Tests ---");

        a = 32'h80000000; b = 32'd1;        alu_op = ALU_SRL; #10;
        check(32'h40000000, "SRL msb>>1");

        a = 32'hFF000000; b = 32'd8;        alu_op = ALU_SRL; #10;
        check(32'h00FF0000, "SRL pattern");

        a = 32'd16;       b = 32'd4;        alu_op = ALU_SRL; #10;
        check(32'd1, "SRL 16>>4");

        a = 32'hFFFFFFFF; b = 32'd31;       alu_op = ALU_SRL; #10;
        check(32'd1, "SRL max>>31");

        // ===== SRA (Shift Right Arithmetic) Tests =====
        $display("\n--- SRA Tests ---");

        a = 32'h80000000; b = 32'd1;        alu_op = ALU_SRA; #10;
        check(32'hC0000000, "SRA neg>>1");

        a = 32'h40000000; b = 32'd1;        alu_op = ALU_SRA; #10;
        check(32'h20000000, "SRA pos>>1");

        a = 32'hFF000000; b = 32'd8;        alu_op = ALU_SRA; #10;
        check(32'hFFFF0000, "SRA sign ext");

        a = -32'sd128;    b = 32'd4;        alu_op = ALU_SRA; #10;
        check(-32'sd8, "SRA -128>>4");

        // ===== Zero flag test =====
        $display("\n--- Zero Flag Tests ---");

        a = 32'd5; b = 32'd5; alu_op = ALU_SUB; #10;
        if (zero === 1'b1) begin
            pass_count = pass_count + 1;
            test_num = test_num + 1;
            $display("[PASS] Test %0d: Zero flag set when result is 0", test_num);
        end else begin
            fail_count = fail_count + 1;
            test_num = test_num + 1;
            $display("[FAIL] Test %0d: Zero flag NOT set when result is 0", test_num);
        end

        a = 32'd5; b = 32'd3; alu_op = ALU_SUB; #10;
        if (zero === 1'b0) begin
            pass_count = pass_count + 1;
            test_num = test_num + 1;
            $display("[PASS] Test %0d: Zero flag clear when result != 0", test_num);
        end else begin
            fail_count = fail_count + 1;
            test_num = test_num + 1;
            $display("[FAIL] Test %0d: Zero flag set when result != 0", test_num);
        end

        // ===== Summary =====
        $display("\n========================================================");
        $display("  ALU Testbench Summary");
        $display("========================================================");
        $display("  Total Tests : %0d", pass_count + fail_count);
        $display("  PASSED      : %0d", pass_count);
        $display("  FAILED      : %0d", fail_count);
        $display("========================================================");

        if (fail_count == 0)
            $display("  *** ALL TESTS PASSED ***");
        else
            $display("  *** SOME TESTS FAILED ***");

        $display("========================================================\n");
        $finish;
    end

endmodule


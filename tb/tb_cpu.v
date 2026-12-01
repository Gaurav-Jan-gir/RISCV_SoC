//============================================================================
// Testbench: tb_cpu
// Description: Self-checking testbench for cpu_core module.
//              Instantiates CPU with local instruction and data memories,
//              preloads a small test program, and verifies register results.
//
// Test Program:
//   addi x1, x0, 5       # x1 = 5
//   addi x2, x0, 10      # x2 = 10
//   add  x3, x1, x2      # x3 = 15
//   sub  x4, x2, x1      # x4 = 5
//   and  x5, x1, x2      # x5 = 0
//   or   x6, x1, x2      # x6 = 15
//   sw   x3, 0(x0)        # mem[0] = 15
//   lw   x7, 0(x0)        # x7 = 15
//   beq  x3, x7, +8       # should branch (skip next)
//   addi x8, x0, 99       # skipped
//   addi x9, x0, 1        # x9 = 1 (branch target)
//
// Generates: cpu_tb.vcd
// Author: Gaurav
//============================================================================

`timescale 1ns / 1ps

module tb_cpu;

    //------------------------------------------------------------------------
    // Clock and reset
    //------------------------------------------------------------------------
    reg clk;
    reg rst;

    // 100MHz clock — 10ns period
    initial clk = 0;
    always #5 clk = ~clk;

    //------------------------------------------------------------------------
    // CPU ↔ Memory interface wires
    //------------------------------------------------------------------------
    wire [31:0] instr_addr;
    wire [31:0] instr_data;
    wire [31:0] data_addr;
    wire [31:0] data_wdata;
    wire        data_we;
    wire        data_re;
    reg  [31:0] data_rdata;

    //------------------------------------------------------------------------
    // Instantiate CPU Core
    //------------------------------------------------------------------------
    cpu_core u_cpu (
        .clk        (clk),
        .rst        (rst),
        .instr_data (instr_data),
        .instr_addr (instr_addr),
        .data_rdata (data_rdata),
        .data_addr  (data_addr),
        .data_wdata (data_wdata),
        .data_we    (data_we),
        .data_re    (data_re)
    );

    //------------------------------------------------------------------------
    // Local Instruction Memory (ROM) — preloaded with test program
    //------------------------------------------------------------------------
    reg [31:0] imem [0:255];

    assign instr_data = imem[instr_addr[9:2]]; // Word-aligned access

    integer i;
    integer j;

    initial begin
        // Zero-initialize
        for (i = 0; i < 256; i = i + 1)
            imem[i] = 32'h00000013; // NOP (addi x0, x0, 0)

        // Test program
        imem[0]  = 32'h00500093; // addi x1, x0, 5
        imem[1]  = 32'h00A00113; // addi x2, x0, 10
        imem[2]  = 32'h002081B3; // add  x3, x1, x2
        imem[3]  = 32'h40110233; // sub  x4, x2, x1
        imem[4]  = 32'h0020F2B3; // and  x5, x1, x2
        imem[5]  = 32'h0020E333; // or   x6, x1, x2
        imem[6]  = 32'h00302023; // sw   x3, 0(x0)
        imem[7]  = 32'h00002383; // lw   x7, 0(x0)
        imem[8]  = 32'h00718463; // beq  x3, x7, +8
        imem[9]  = 32'h06300413; // addi x8, x0, 99 (should be skipped)
        imem[10] = 32'h00100493; // addi x9, x0, 1  (branch target)
    end

    //------------------------------------------------------------------------
    // Local Data Memory (RAM)
    //------------------------------------------------------------------------
    reg [31:0] dmem [0:255];

    // Data memory read — combinational
    always @(*) begin
        if (data_re)
            data_rdata = dmem[data_addr[9:2]];
        else
            data_rdata = 32'd0;
    end

    // Data memory write — sequential
    always @(posedge clk) begin
        if (data_we)
            dmem[data_addr[9:2]] <= data_wdata;
    end

    // Zero-initialize data memory
    initial begin
        for (j = 0; j < 256; j = j + 1)
            dmem[j] = 32'd0;
    end

    //------------------------------------------------------------------------
    // Test infrastructure
    //------------------------------------------------------------------------
    integer pass_count = 0;
    integer fail_count = 0;
    integer test_num   = 0;

    task check_reg;
        input [4:0]   reg_idx;
        input [31:0]  expected;
        input [127:0] test_name;
    begin
        test_num = test_num + 1;
        if (u_cpu.u_reg_file.registers[reg_idx] === expected) begin
            pass_count = pass_count + 1;
            $display("[PASS] Test %0d: %0s | x%0d = 0x%08h (expected 0x%08h)",
                     test_num, test_name, reg_idx, u_cpu.u_reg_file.registers[reg_idx], expected);
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] Test %0d: %0s | x%0d = 0x%08h (expected 0x%08h)",
                     test_num, test_name, reg_idx, u_cpu.u_reg_file.registers[reg_idx], expected);
        end
    end
    endtask

    task check_mem;
        input [31:0]  addr;
        input [31:0]  expected;
        input [127:0] test_name;
    begin
        test_num = test_num + 1;
        if (dmem[addr[9:2]] === expected) begin
            pass_count = pass_count + 1;
            $display("[PASS] Test %0d: %0s | mem[0x%08h] = 0x%08h (expected 0x%08h)",
                     test_num, test_name, addr, dmem[addr[9:2]], expected);
        end else begin
            fail_count = fail_count + 1;
            $display("[FAIL] Test %0d: %0s | mem[0x%08h] = 0x%08h (expected 0x%08h)",
                     test_num, test_name, addr, dmem[addr[9:2]], expected);
        end
    end
    endtask

    //------------------------------------------------------------------------
    // Main test sequence
    //------------------------------------------------------------------------
    initial begin
        $dumpfile("cpu_tb.vcd");
        $dumpvars(0, tb_cpu);

        $display("========================================================");
        $display("  CPU Core Testbench — RISC-V RV32I");
        $display("========================================================");

        // Apply reset
        rst = 1;
        #25;
        rst = 0;

        $display("\n--- Executing test program ---");
        $display("  Cycle | PC         | Instruction");
        $display("  ------|------------|------------");

        // Run for 30 cycles — enough for 11 instructions + pipeline settling
        repeat (30) begin
            @(posedge clk);
            $display("  %4t  | 0x%08h | 0x%08h", $time, instr_addr, instr_data);
        end

        // Wait a couple more cycles for results to settle
        repeat (5) @(posedge clk);

        $display("\n--- Register verification ---");

        // Verify register values after program execution
        check_reg(5'd1,  32'd5,          "x1 = 5 (addi)");
        check_reg(5'd2,  32'd10,         "x2 = 10 (addi)");
        check_reg(5'd3,  32'd15,         "x3 = 15 (add)");
        check_reg(5'd4,  32'd5,          "x4 = 5 (sub)");
        check_reg(5'd5,  32'd0,          "x5 = 0 (and)");
        check_reg(5'd6,  32'd15,         "x6 = 15 (or)");
        check_reg(5'd7,  32'd15,         "x7 = 15 (lw)");
        check_reg(5'd8,  32'd0,          "x8 = 0 (skipped)");
        check_reg(5'd9,  32'd1,          "x9 = 1 (branch target)");

        $display("\n--- Memory verification ---");
        check_mem(32'h0, 32'd15, "mem[0]=15 (sw)");

        // x0 should always be zero
        check_reg(5'd0, 32'd0, "x0 = 0 (hardwired)");

        // ===== Summary =====
        $display("\n========================================================");
        $display("  CPU Testbench Summary");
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

    // Watchdog timer — prevent infinite simulation
    initial begin
        #10000;
        $display("[TIMEOUT] Simulation exceeded 10us — aborting.");
        $finish;
    end

endmodule


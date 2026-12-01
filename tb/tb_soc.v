//============================================================================
// Testbench: tb_soc
// Description: Full SoC integration testbench.
//              Instantiates soc_top, applies clock and reset, and loads a
//              test program via the instruction memory init file parameter.
//              Tests basic arithmetic, memory store/load, and UART write.
//
// Generates: soc_tb.vcd
// Author: Gaurav
//============================================================================

`timescale 1ns / 1ps

module tb_soc;

    //------------------------------------------------------------------------
    // Clock and reset
    //------------------------------------------------------------------------
    reg clk;
    reg rst;

    // 100MHz clock — 10ns period
    initial clk = 0;
    always #5 clk = ~clk;

    //------------------------------------------------------------------------
    // SoC I/O
    //------------------------------------------------------------------------
    reg         uart_rx;
    wire        uart_tx;
    reg  [31:0] gpio_in;
    wire [31:0] gpio_out;

    //------------------------------------------------------------------------
    // Instantiate SoC — load test program via parameter
    //------------------------------------------------------------------------
    soc_top #(
        .MEM_INIT_FILE ("sw/test_basic.hex")
    ) u_soc (
        .clk      (clk),
        .rst      (rst),
        .uart_rx  (uart_rx),
        .uart_tx  (uart_tx),
        .gpio_in  (gpio_in),
        .gpio_out (gpio_out)
    );

    //------------------------------------------------------------------------
    // UART TX monitor — detect transitions on the tx line
    //------------------------------------------------------------------------
    reg uart_tx_prev;

    always @(posedge clk) begin
        uart_tx_prev <= uart_tx;
        if (uart_tx !== uart_tx_prev)
            $display("[UART_TX] %0t ns: tx line changed to %b", $time, uart_tx);
    end

    //------------------------------------------------------------------------
    // Main test sequence
    //------------------------------------------------------------------------
    integer cycle;

    initial begin
        $dumpfile("soc_tb.vcd");
        $dumpvars(0, tb_soc);

        $display("========================================================");
        $display("  SoC Integration Testbench — RISC-V RV32I");
        $display("========================================================");

        // Initialize inputs
        uart_rx  = 1'b1;  // UART idle is high
        gpio_in  = 32'hA5A5A5A5;
        uart_tx_prev = 1'b1;

        // Apply reset
        rst = 1;
        #50;
        rst = 0;

        $display("\n--- Running SoC simulation for 200 cycles ---");
        $display("  Cycle | PC (instr_addr)");
        $display("  ------|----------------");

        // Run for 200 clock cycles
        for (cycle = 0; cycle < 200; cycle = cycle + 1) begin
            @(posedge clk);
            // Print PC every 10 cycles to keep output manageable
            if (cycle % 10 == 0)
                $display("  %4d  | 0x%08h", cycle, u_soc.instr_addr);
        end

        // Post-simulation checks
        $display("\n--- Post-simulation state ---");

        // Check instruction memory was loaded
        $display("  IMEM[0] = 0x%08h (expect 0x00500093 = addi x1,x0,5)",
                 u_soc.u_imem.mem[0]);

        // Check data memory for store result (sw x3, 0(x0) → mem[0] = 15)
        // Data memory base in SoC is 0x00001000, but the bus maps address
        // 0x00001000 to dmem offset 0. sw x3, 0(x0) stores to addr 0x00000000
        // which, depending on bus mapping, may or may not hit dmem.
        // For the basic test program that stores to addr 0, check dmem[0]:
        $display("  DMEM[0] = 0x%08h", u_soc.u_dmem.mem[0]);

        // Check CPU register file (hierarchical path)
        $display("  CPU x1  = 0x%08h (expect 0x00000005)", u_soc.u_cpu.u_reg_file.registers[1]);
        $display("  CPU x2  = 0x%08h (expect 0x0000000A)", u_soc.u_cpu.u_reg_file.registers[2]);
        $display("  CPU x3  = 0x%08h (expect 0x0000000F)", u_soc.u_cpu.u_reg_file.registers[3]);

        // Check UART tx line state
        $display("  UART TX = %b (idle=1)", uart_tx);

        // Check GPIO
        $display("  GPIO OUT= 0x%08h", gpio_out);
        $display("  GPIO IN = 0x%08h (driven as 0xA5A5A5A5)", gpio_in);

        $display("\n========================================================");
        $display("  SoC Testbench Complete");
        $display("========================================================");
        $display("  Note: Full functional verification depends on the");
        $display("  correctness of individual module implementations.");
        $display("  Check waveform (soc_tb.vcd) for detailed analysis.");
        $display("========================================================\n");

        $finish;
    end

    // Watchdog timer
    initial begin
        #50000;
        $display("[TIMEOUT] Simulation exceeded 50us — aborting.");
        $finish;
    end

endmodule


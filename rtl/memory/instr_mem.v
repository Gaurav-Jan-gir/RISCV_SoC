//============================================================================
// Module: instr_mem
// Description: Instruction Memory (ROM) for RISC-V SoC
//   - 32-bit wide, parameterized depth
//   - Byte-addressed, word-aligned (addr[11:2] indexes into memory)
//   - Combinational read (asynchronous)
//   - Contents loaded from hex file via $readmemh (simulation only)
//============================================================================

module instr_mem #(
    parameter DEPTH         = 1024,             // Number of 32-bit words
    parameter MEM_INIT_FILE = "sw/program.hex"  // Hex file for initialization
)(
    input  wire [31:0] addr,    // Byte address (word-aligned)
    output wire [31:0] rdata    // Instruction read data
);

    // -----------------------------------------------------------------------
    // Address width derived from depth
    // -----------------------------------------------------------------------
    localparam ADDR_WIDTH = $clog2(DEPTH);

    // -----------------------------------------------------------------------
    // Memory array
    // -----------------------------------------------------------------------
    reg [31:0] mem [0:DEPTH-1];

    // -----------------------------------------------------------------------
    // Load program from hex file (simulation / FPGA synthesis init)
    // -----------------------------------------------------------------------
    initial begin
        if (MEM_INIT_FILE != "") begin
            $readmemh(MEM_INIT_FILE, mem);
        end
    end

    // -----------------------------------------------------------------------
    // Combinational read — word-aligned access
    // Use addr[ADDR_WIDTH+1:2] to convert byte address to word index.
    // Bits [1:0] are ignored (word-aligned).
    // -----------------------------------------------------------------------
    assign rdata = mem[addr[ADDR_WIDTH+1:2]];

endmodule

//============================================================================
// Module: data_mem
// Description: Data Memory (RAM) for RISC-V SoC
//   - 32-bit wide, parameterized depth
//   - Synchronous write, combinational (asynchronous) read
//   - Byte-addressed, word-aligned
//   - mem_size input for byte/halfword/word access (currently word-only)
//============================================================================

module data_mem #(
    parameter DEPTH = 1024  // Number of 32-bit words (4KB default)
)(
    input  wire        clk,
    input  wire [31:0] addr,        // Byte address (word-aligned)
    input  wire [31:0] wdata,       // Write data
    input  wire        we,          // Write enable
    input  wire        re,          // Read enable
    input  wire [1:0]  mem_size,    // 00=byte, 01=halfword, 10=word
    output wire [31:0] rdata        // Read data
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
    // Word index from byte address
    // -----------------------------------------------------------------------
    wire [ADDR_WIDTH-1:0] word_addr = addr[ADDR_WIDTH+1:2];

    // -----------------------------------------------------------------------
    // Synchronous write — word-only for now
    // Future: use mem_size and addr[1:0] for sub-word writes
    // -----------------------------------------------------------------------
    always @(posedge clk) begin
        if (we) begin
            mem[word_addr] <= wdata;
        end
    end

    // -----------------------------------------------------------------------
    // Combinational read
    // Returns full 32-bit word; byte/halfword selection can be added later
    // -----------------------------------------------------------------------
    assign rdata = re ? mem[word_addr] : 32'b0;

endmodule

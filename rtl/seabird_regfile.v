// SeaBird Register File
// 16 x 16-bit General Purpose Registers (Clownfish mode)
// Dual-port read, single-port write
//
// Register mapping:
// R0/AX  - Accumulator
// R1/BX  - Base
// R2/CX  - Counter
// R3/DX  - Data
// R4/SI  - Source Index
// R5/DI  - Destination Index
// R6/BP  - Base Pointer
// R7/SP  - Stack Pointer
// R8-R15 - General Purpose

module seabird_regfile (
    input wire clk,
    input wire rst_n,
    
    // Read ports (dual-port)
    input wire [3:0] rd_addr_a,
    input wire [3:0] rd_addr_b,
    output reg [15:0] rd_data_a,
    output reg [15:0] rd_data_b,
    
    // Write port (single-port)
    input wire wr_en,
    input wire [3:0] wr_addr,
    input wire [15:0] wr_data,
    
    // Special register access (for debugging)
    output wire [15:0] sp_value,
    output wire [15:0] ax_value
);

    // Register file storage
    // Use distributed RAM for synthesis efficiency
    reg [15:0] registers [0:15];
    
    // Synchronous write with reset
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset all registers explicitly
            registers[0] <= 16'h0000;
            registers[1] <= 16'h0000;
            registers[2] <= 16'h0000;
            registers[3] <= 16'h0000;
            registers[4] <= 16'h0000;
            registers[5] <= 16'h0000;
            registers[6] <= 16'h0000;
            registers[7] <= 16'h0000;
            registers[8] <= 16'h0000;
            registers[9] <= 16'h0000;
            registers[10] <= 16'h0000;
            registers[11] <= 16'h0000;
            registers[12] <= 16'h0000;
            registers[13] <= 16'h0000;
            registers[14] <= 16'h0000;
            registers[15] <= 16'h0000;
        end else if (wr_en) begin
            registers[wr_addr] <= wr_data;
        end
    end
    
    // Asynchronous read (combinational) for zero-cycle latency
    // This is critical for performance
    always @(*) begin
        rd_data_a = registers[rd_addr_a];
    end
    
    always @(*) begin
        rd_data_b = registers[rd_addr_b];
    end
    
    // Special register outputs for monitoring
    assign sp_value = registers[7];  // R7/SP
    assign ax_value = registers[0];  // R0/AX
    
    // Synthesis directives
    // synthesis attribute ram_style of registers is "distributed"
    
endmodule

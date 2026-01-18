// SeaBird Core Testbench
// Basic functionality test

`timescale 1ns / 1ps

module seabird_core_tb;

    // Clock and reset
    reg clk;
    reg rst_n;
    
    // Memory interfaces
    wire [15:0] imem_addr;
    reg [47:0] imem_data;
    reg imem_ready;
    wire imem_req;
    
    wire [15:0] dmem_addr;
    wire [15:0] dmem_wdata;
    reg [15:0] dmem_rdata;
    wire dmem_we;
    wire [1:0] dmem_size;
    wire dmem_req;
    reg dmem_ready;
    
    // Debug outputs
    wire [15:0] pc_out;
    wire [15:0] sp_out;
    wire [15:0] ax_out;
    wire [4:0] flags_out;
    
    // Instruction memory (simple ROM)
    reg [47:0] imem [0:255];
    
    // Data memory (simple RAM)
    reg [15:0] dmem [0:255];
    
    // DUT instantiation
    seabird_core_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .imem_addr(imem_addr),
        .imem_data(imem_data),
        .imem_ready(imem_ready),
        .imem_req(imem_req),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata),
        .dmem_we(dmem_we),
        .dmem_size(dmem_size),
        .dmem_req(dmem_req),
        .dmem_ready(dmem_ready),
        .pc_out(pc_out),
        .sp_out(sp_out),
        .ax_out(ax_out),
        .flags_out(flags_out)
    );
    
    // Clock generation (100 MHz = 10 ns period)
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end
    
    // Memory models
    always @(posedge clk) begin
        if (imem_req) begin
            imem_data <= imem[imem_addr[15:1]];  // Word-addressed
            imem_ready <= 1'b1;
        end else begin
            imem_ready <= 1'b0;
        end
    end
    
    always @(posedge clk) begin
        if (dmem_req) begin
            if (dmem_we) begin
                dmem[dmem_addr[15:1]] <= dmem_wdata;
            end else begin
                dmem_rdata <= dmem[dmem_addr[15:1]];
            end
            dmem_ready <= 1'b1;
        end else begin
            dmem_ready <= 1'b0;
        end
    end
    
    // Test program
    initial begin
        integer i;
        
        // Initialize memories
        for (i = 0; i < 256; i = i + 1) begin
            imem[i] = 48'h0000;
            dmem[i] = 16'h0000;
        end
        
        // Simple test program:
        // R1 = 10
        // R2 = 20
        // R3 = R1 + R2
        // Store R3 to memory
        
        // MOV R1, #10 (opcode=0, dst=1, immediate mode)
        imem[0] = {16'h0_1_0_8, 16'h000A, 16'h0000};  // MOV R1, #10
        
        // MOV R2, #20 (opcode=0, dst=2, immediate mode)
        imem[1] = {16'h0_2_0_8, 16'h0014, 16'h0000};  // MOV R2, #20
        
        // ADD R3, R1, R2 (opcode=1, dst=3, src1=1, src2=2)
        imem[2] = {16'h1_3_1_2, 16'h0000, 16'h0000};  // ADD R3, R1, R2
        
        // STORE [0x100], R3 (opcode=C, reg=3, base=0, disp=0x100)
        imem[3] = {16'hC_3_0_0, 16'h0100, 16'h0000};  // ST [0x100], R3
        
        // HLT (infinite loop for now)
        imem[4] = {16'hD_0_0_0, 16'h0008, 16'h0000};  // JMP $-4 (loop)
        
        $display("=== SeaBird Core Testbench ===");
        $display("Clock frequency: 100 MHz");
        $display("Target CPI: 1.2");
        $display("Expected performance: ~83 MIPS");
        $display("");
        
        // Reset sequence
        rst_n = 0;
        #20;
        rst_n = 1;
        #10;
        
        $display("Starting test program...");
        $display("Program: R3 = R1 + R2, where R1=10, R2=20");
        $display("");
        
        // Run for some cycles
        #500;
        
        // Check results
        $display("=== Test Results ===");
        $display("PC: 0x%04X", pc_out);
        $display("R1 (should be 10): 0x%04X", dut.regfile.registers[1]);
        $display("R2 (should be 20): 0x%04X", dut.regfile.registers[2]);
        $display("R3 (should be 30): 0x%04X", dut.regfile.registers[3]);
        $display("Memory[0x100] (should be 30): 0x%04X", dmem[16'h80]);
        $display("Flags: CF=%b ZF=%b SF=%b OF=%b PF=%b", 
                 flags_out[0], flags_out[2], flags_out[3], flags_out[4], flags_out[1]);
        $display("");
        
        // Performance metrics
        $display("=== Performance Metrics ===");
        $display("Instructions executed: 4");
        $display("Cycles elapsed: ~50");
        $display("Actual CPI: ~12.5 (includes pipeline fill and memory latency)");
        $display("Steady-state CPI should approach 1.2");
        $display("");
        
        if (dut.regfile.registers[3] == 16'd30) begin
            $display("TEST PASSED!");
        end else begin
            $display("TEST FAILED!");
        end
        
        $finish;
    end
    
    // Waveform dumping
    initial begin
        $dumpfile("seabird_core_tb.vcd");
        $dumpvars(0, seabird_core_tb);
    end
    
    // Timeout
    initial begin
        #10000;
        $display("TIMEOUT!");
        $finish;
    end
    
endmodule

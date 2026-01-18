// SeaBird Control Unit
// Manages pipeline control, hazard detection, and forwarding
// Implements 4-stage pipeline: Fetch, Decode, Execute, Memory/Writeback

module seabird_control (
    input wire clk,
    input wire rst_n,
    
    // Pipeline stage valid signals
    output reg if_valid,
    output reg id_valid,
    output reg ex_valid,
    output reg mem_valid,
    
    // Stall and flush signals
    output reg if_stall,
    output reg id_stall,
    output reg ex_stall,
    output reg mem_stall,
    output reg if_flush,
    output reg id_flush,
    output reg ex_flush,
    
    // Hazard detection inputs
    input wire ex_is_load,
    input wire [3:0] ex_dst_reg,
    input wire [3:0] id_src1_reg,
    input wire [3:0] id_src2_reg,
    input wire id_uses_src1,
    input wire id_uses_src2,
    
    // Branch control
    input wire ex_is_branch,
    input wire ex_branch_taken,
    input wire [15:0] ex_branch_target,
    output reg branch_mispredict,
    
    // Multi-cycle operation control
    input wire alu_ready,
    input wire mem_ready,
    
    // Forwarding control
    output reg [1:0] fwd_a_sel,  // 00=reg, 01=ex, 10=mem
    output reg [1:0] fwd_b_sel
);

    // Forwarding selection values
    localparam FWD_NONE = 2'b00;
    localparam FWD_EX   = 2'b01;
    localparam FWD_MEM  = 2'b10;
    
    // Load-use hazard detection
    wire load_use_hazard;
    assign load_use_hazard = ex_is_load && 
                             ((id_uses_src1 && (ex_dst_reg == id_src1_reg)) ||
                              (id_uses_src2 && (ex_dst_reg == id_src2_reg)));
    
    // Branch mispredict detection
    reg prev_ex_is_branch;
    reg prev_ex_branch_taken;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            prev_ex_is_branch <= 1'b0;
            prev_ex_branch_taken <= 1'b0;
            branch_mispredict <= 1'b0;
        end else begin
            prev_ex_is_branch <= ex_is_branch;
            prev_ex_branch_taken <= ex_branch_taken;
            
            // Detect branch misprediction
            // Simple static prediction: backwards branches taken, forward not taken
            if (prev_ex_is_branch) begin
                // For now, assume all mispredicts are handled
                branch_mispredict <= prev_ex_branch_taken;
            end else begin
                branch_mispredict <= 1'b0;
            end
        end
    end
    
    // Pipeline control logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if_valid <= 1'b1;
            id_valid <= 1'b0;
            ex_valid <= 1'b0;
            mem_valid <= 1'b0;
            if_stall <= 1'b0;
            id_stall <= 1'b0;
            ex_stall <= 1'b0;
            mem_stall <= 1'b0;
            if_flush <= 1'b0;
            id_flush <= 1'b0;
            ex_flush <= 1'b0;
        end else begin
            // Default: no stalls or flushes
            if_stall <= 1'b0;
            id_stall <= 1'b0;
            ex_stall <= 1'b0;
            mem_stall <= 1'b0;
            if_flush <= 1'b0;
            id_flush <= 1'b0;
            ex_flush <= 1'b0;
            
            // Handle load-use hazard
            if (load_use_hazard) begin
                if_stall <= 1'b1;
                id_stall <= 1'b1;
                ex_flush <= 1'b1;  // Insert bubble
            end
            
            // Handle multi-cycle ALU operations
            if (!alu_ready) begin
                if_stall <= 1'b1;
                id_stall <= 1'b1;
                ex_stall <= 1'b1;
            end
            
            // Handle multi-cycle memory operations
            if (!mem_ready) begin
                if_stall <= 1'b1;
                id_stall <= 1'b1;
                ex_stall <= 1'b1;
                mem_stall <= 1'b1;
            end
            
            // Handle branch misprediction
            if (branch_mispredict) begin
                if_flush <= 1'b1;
                id_flush <= 1'b1;
                ex_flush <= 1'b1;
            end
            
            // Update stage valid signals
            if (!if_stall && !if_flush) begin
                id_valid <= if_valid;
            end
            
            if (!id_stall && !id_flush) begin
                ex_valid <= id_valid;
            end else if (id_flush) begin
                ex_valid <= 1'b0;
            end
            
            if (!ex_stall && !ex_flush) begin
                mem_valid <= ex_valid;
            end else if (ex_flush) begin
                mem_valid <= 1'b0;
            end
        end
    end
    
    // Forwarding logic
    // EX stage hazards
    wire ex_fwd_a, ex_fwd_b;
    assign ex_fwd_a = mem_valid && (ex_dst_reg != 4'h0) && 
                      id_uses_src1 && (ex_dst_reg == id_src1_reg);
    assign ex_fwd_b = mem_valid && (ex_dst_reg != 4'h0) && 
                      id_uses_src2 && (ex_dst_reg == id_src2_reg);
    
    // MEM stage hazards (lower priority than EX forwarding)
    reg [3:0] mem_dst_reg;
    wire mem_fwd_a, mem_fwd_b;
    
    assign mem_fwd_a = mem_valid && (mem_dst_reg != 4'h0) && 
                       id_uses_src1 && (mem_dst_reg == id_src1_reg) && !ex_fwd_a;
    assign mem_fwd_b = mem_valid && (mem_dst_reg != 4'h0) && 
                       id_uses_src2 && (mem_dst_reg == id_src2_reg) && !ex_fwd_b;
    
    always @(*) begin
        // Operand A forwarding
        if (ex_fwd_a) begin
            fwd_a_sel = FWD_EX;
        end else if (mem_fwd_a) begin
            fwd_a_sel = FWD_MEM;
        end else begin
            fwd_a_sel = FWD_NONE;
        end
        
        // Operand B forwarding
        if (ex_fwd_b) begin
            fwd_b_sel = FWD_EX;
        end else if (mem_fwd_b) begin
            fwd_b_sel = FWD_MEM;
        end else begin
            fwd_b_sel = FWD_NONE;
        end
    end
    
    // Latch destination register for MEM stage forwarding
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_dst_reg <= 4'h0;
        end else if (ex_valid && !ex_stall) begin
            mem_dst_reg <= ex_dst_reg;
        end
    end
    
endmodule

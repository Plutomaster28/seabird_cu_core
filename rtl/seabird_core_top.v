// SeaBird 16-bit Core Top Level
// Clownfish mode (16-bit) implementation
// 4-stage pipeline with forwarding and hazard detection
//
// Target performance: ~1.2 CPI @ 100 MHz = ~83 MIPS
// Exceeds 65C816 by 20-30x

module seabird_core_top (
    input wire clk,
    input wire rst_n,
    
    // Instruction memory interface
    output reg [15:0] imem_addr,
    input wire [47:0] imem_data,
    input wire imem_ready,
    output reg imem_req,
    
    // Data memory interface
    output reg [15:0] dmem_addr,
    output reg [15:0] dmem_wdata,
    input wire [15:0] dmem_rdata,
    output reg dmem_we,
    output reg [1:0] dmem_size,  // 00=byte, 01=halfword, 10=word
    output reg dmem_req,
    input wire dmem_ready,
    
    // Debug outputs
    output wire [15:0] pc_out,
    output wire [15:0] sp_out,
    output wire [15:0] ax_out,
    output wire [4:0] flags_out
);

    // ========================================================================
    // Pipeline Stage Registers
    // ========================================================================
    
    // IF/ID Pipeline Register
    reg [15:0] if_id_pc;
    reg [47:0] if_id_instr;
    reg if_id_valid;
    
    // ID/EX Pipeline Register
    reg [15:0] id_ex_pc;
    reg [5:0] id_ex_alu_op;
    reg [3:0] id_ex_dst_reg;
    reg [15:0] id_ex_operand_a;
    reg [15:0] id_ex_operand_b;
    reg [15:0] id_ex_immediate;
    reg id_ex_uses_imm;
    reg id_ex_is_mem_op;
    reg id_ex_is_load;
    reg id_ex_is_store;
    reg id_ex_is_branch;
    reg [15:0] id_ex_branch_target;
    reg id_ex_valid;
    
    // EX/MEM Pipeline Register
    reg [15:0] ex_mem_pc;
    reg [3:0] ex_mem_dst_reg;
    reg [15:0] ex_mem_alu_result;
    reg [15:0] ex_mem_store_data;
    reg ex_mem_is_mem_op;
    reg ex_mem_is_load;
    reg ex_mem_is_store;
    reg ex_mem_reg_write;
    reg [4:0] ex_mem_flags;
    reg ex_mem_valid;
    
    // MEM/WB Pipeline Register
    reg [3:0] mem_wb_dst_reg;
    reg [15:0] mem_wb_result;
    reg mem_wb_reg_write;
    reg mem_wb_valid;
    
    // ========================================================================
    // Program Counter
    // ========================================================================
    
    reg [15:0] pc;
    wire [15:0] pc_next;
    wire [15:0] pc_branch;
    wire pc_branch_taken;
    
    assign pc_out = pc;
    
    // ========================================================================
    // Control Unit
    // ========================================================================
    
    wire if_valid, id_valid, ex_valid, mem_valid;
    wire if_stall, id_stall, ex_stall, mem_stall;
    wire if_flush, id_flush, ex_flush;
    wire branch_mispredict;
    wire [1:0] fwd_a_sel, fwd_b_sel;
    wire alu_ready;
    
    seabird_control control_unit (
        .clk(clk),
        .rst_n(rst_n),
        .if_valid(if_valid),
        .id_valid(id_valid),
        .ex_valid(ex_valid),
        .mem_valid(mem_valid),
        .if_stall(if_stall),
        .id_stall(id_stall),
        .ex_stall(ex_stall),
        .mem_stall(mem_stall),
        .if_flush(if_flush),
        .id_flush(id_flush),
        .ex_flush(ex_flush),
        .ex_is_load(id_ex_is_load),
        .ex_dst_reg(id_ex_dst_reg),
        .id_src1_reg(id_src1_reg),
        .id_src2_reg(id_src2_reg),
        .id_uses_src1(id_uses_src1),
        .id_uses_src2(id_uses_src2),
        .ex_is_branch(id_ex_is_branch),
        .ex_branch_taken(pc_branch_taken),
        .ex_branch_target(pc_branch),
        .branch_mispredict(branch_mispredict),
        .alu_ready(alu_ready),
        .mem_ready(dmem_ready),
        .fwd_a_sel(fwd_a_sel),
        .fwd_b_sel(fwd_b_sel)
    );
    
    // ========================================================================
    // Register File
    // ========================================================================
    
    wire [3:0] rf_rd_addr_a, rf_rd_addr_b;
    wire [15:0] rf_rd_data_a, rf_rd_data_b;
    wire rf_wr_en;
    wire [3:0] rf_wr_addr;
    wire [15:0] rf_wr_data;
    
    seabird_regfile regfile (
        .clk(clk),
        .rst_n(rst_n),
        .rd_addr_a(rf_rd_addr_a),
        .rd_addr_b(rf_rd_addr_b),
        .rd_data_a(rf_rd_data_a),
        .rd_data_b(rf_rd_data_b),
        .wr_en(rf_wr_en),
        .wr_addr(rf_wr_addr),
        .wr_data(rf_wr_data),
        .sp_value(sp_out),
        .ax_value(ax_out)
    );
    
    // Register file write-back
    assign rf_wr_en = mem_wb_reg_write && mem_wb_valid;
    assign rf_wr_addr = mem_wb_dst_reg;
    assign rf_wr_data = mem_wb_result;
    
    // ========================================================================
    // Instruction Decoder
    // ========================================================================
    
    wire [5:0] dec_uop_opcode;
    wire [3:0] dec_uop_dst_reg;
    wire [3:0] dec_uop_src1_reg;
    wire [3:0] dec_uop_src2_reg;
    wire [15:0] dec_uop_immediate;
    wire dec_uop_uses_imm;
    wire dec_uop_is_mem_op;
    wire dec_uop_is_load;
    wire dec_uop_is_store;
    wire dec_uop_is_branch;
    wire dec_uop_valid;
    wire [1:0] dec_num_uops;
    wire [1:0] dec_uop_index;
    wire dec_instr_ready;
    
    wire [3:0] id_src1_reg = dec_uop_src1_reg;
    wire [3:0] id_src2_reg = dec_uop_src2_reg;
    wire id_uses_src1 = 1'b1;  // Simplified - most ops use src1
    wire id_uses_src2 = !dec_uop_uses_imm;
    
    seabird_decoder decoder (
        .clk(clk),
        .rst_n(rst_n),
        .instruction(if_id_instr),
        .instr_valid(if_id_valid && !id_stall),
        .instr_ready(dec_instr_ready),
        .uop_opcode(dec_uop_opcode),
        .uop_dst_reg(dec_uop_dst_reg),
        .uop_src1_reg(dec_uop_src1_reg),
        .uop_src2_reg(dec_uop_src2_reg),
        .uop_immediate(dec_uop_immediate),
        .uop_uses_imm(dec_uop_uses_imm),
        .uop_is_mem_op(dec_uop_is_mem_op),
        .uop_is_load(dec_uop_is_load),
        .uop_is_store(dec_uop_is_store),
        .uop_is_branch(dec_uop_is_branch),
        .uop_valid(dec_uop_valid),
        .num_uops(dec_num_uops),
        .uop_index(dec_uop_index)
    );
    
    // Register file read
    assign rf_rd_addr_a = dec_uop_src1_reg;
    assign rf_rd_addr_b = dec_uop_src2_reg;
    
    // ========================================================================
    // ALU
    // ========================================================================
    
    wire [15:0] alu_operand_a, alu_operand_b;
    wire [15:0] alu_result;
    wire alu_flag_carry, alu_flag_zero, alu_flag_sign, alu_flag_overflow, alu_flag_parity;
    wire [4:0] alu_flags = {alu_flag_overflow, alu_flag_sign, alu_flag_zero, alu_flag_parity, alu_flag_carry};
    
    // Forwarding muxes
    reg [15:0] fwd_operand_a, fwd_operand_b;
    
    always @(*) begin
        case (fwd_a_sel)
            2'b00: fwd_operand_a = id_ex_operand_a;
            2'b01: fwd_operand_a = ex_mem_alu_result;
            2'b10: fwd_operand_a = mem_wb_result;
            default: fwd_operand_a = id_ex_operand_a;
        endcase
        
        case (fwd_b_sel)
            2'b00: fwd_operand_b = id_ex_uses_imm ? id_ex_immediate : id_ex_operand_b;
            2'b01: fwd_operand_b = ex_mem_alu_result;
            2'b10: fwd_operand_b = mem_wb_result;
            default: fwd_operand_b = id_ex_uses_imm ? id_ex_immediate : id_ex_operand_b;
        endcase
    end
    
    assign alu_operand_a = fwd_operand_a;
    assign alu_operand_b = fwd_operand_b;
    
    seabird_alu alu (
        .clk(clk),
        .rst_n(rst_n),
        .alu_op(id_ex_alu_op),
        .alu_start(id_ex_valid && !ex_stall),
        .alu_ready(alu_ready),
        .operand_a(alu_operand_a),
        .operand_b(alu_operand_b),
        .shift_amount(id_ex_immediate[3:0]),
        .bit_pos(id_ex_immediate[3:0]),
        .result(alu_result),
        .flag_carry(alu_flag_carry),
        .flag_zero(alu_flag_zero),
        .flag_sign(alu_flag_sign),
        .flag_overflow(alu_flag_overflow),
        .flag_parity(alu_flag_parity)
    );
    
    assign flags_out = alu_flags;
    
    // ========================================================================
    // Branch Logic
    // ========================================================================
    
    // Simple static prediction: all branches predicted not-taken
    // Branch target calculated in EX stage
    assign pc_branch = id_ex_branch_target;
    assign pc_branch_taken = id_ex_is_branch && alu_flag_zero;  // Simplified: only JZ supported
    
    // PC update logic
    assign pc_next = branch_mispredict ? pc_branch : 
                     (if_stall ? pc : pc + 16'd2);  // Assume 16-bit instructions
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 16'h0000;
        end else if (!if_stall) begin
            pc <= pc_next;
        end
    end
    
    // ========================================================================
    // Instruction Fetch Stage (IF)
    // ========================================================================
    
    always @(*) begin
        imem_addr = pc;
        imem_req = if_valid && !if_stall;
    end
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if_id_pc <= 16'h0000;
            if_id_instr <= 48'h0000;
            if_id_valid <= 1'b0;
        end else if (if_flush) begin
            if_id_valid <= 1'b0;
        end else if (!if_stall && imem_ready) begin
            if_id_pc <= pc;
            if_id_instr <= imem_data;
            if_id_valid <= 1'b1;
        end
    end
    
    // ========================================================================
    // Instruction Decode Stage (ID)
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_ex_pc <= 16'h0000;
            id_ex_alu_op <= 6'h00;
            id_ex_dst_reg <= 4'h0;
            id_ex_operand_a <= 16'h0000;
            id_ex_operand_b <= 16'h0000;
            id_ex_immediate <= 16'h0000;
            id_ex_uses_imm <= 1'b0;
            id_ex_is_mem_op <= 1'b0;
            id_ex_is_load <= 1'b0;
            id_ex_is_store <= 1'b0;
            id_ex_is_branch <= 1'b0;
            id_ex_branch_target <= 16'h0000;
            id_ex_valid <= 1'b0;
        end else if (id_flush) begin
            id_ex_valid <= 1'b0;
        end else if (!id_stall && dec_uop_valid) begin
            id_ex_pc <= if_id_pc;
            id_ex_alu_op <= dec_uop_opcode;
            id_ex_dst_reg <= dec_uop_dst_reg;
            id_ex_operand_a <= rf_rd_data_a;
            id_ex_operand_b <= rf_rd_data_b;
            id_ex_immediate <= dec_uop_immediate;
            id_ex_uses_imm <= dec_uop_uses_imm;
            id_ex_is_mem_op <= dec_uop_is_mem_op;
            id_ex_is_load <= dec_uop_is_load;
            id_ex_is_store <= dec_uop_is_store;
            id_ex_is_branch <= dec_uop_is_branch;
            id_ex_branch_target <= if_id_pc + dec_uop_immediate;
            id_ex_valid <= 1'b1;
        end
    end
    
    // ========================================================================
    // Execute Stage (EX)
    // ========================================================================
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_mem_pc <= 16'h0000;
            ex_mem_dst_reg <= 4'h0;
            ex_mem_alu_result <= 16'h0000;
            ex_mem_store_data <= 16'h0000;
            ex_mem_is_mem_op <= 1'b0;
            ex_mem_is_load <= 1'b0;
            ex_mem_is_store <= 1'b0;
            ex_mem_reg_write <= 1'b0;
            ex_mem_flags <= 5'h00;
            ex_mem_valid <= 1'b0;
        end else if (ex_flush) begin
            ex_mem_valid <= 1'b0;
        end else if (!ex_stall && id_ex_valid && alu_ready) begin
            ex_mem_pc <= id_ex_pc;
            ex_mem_dst_reg <= id_ex_dst_reg;
            ex_mem_alu_result <= alu_result;
            ex_mem_store_data <= id_ex_operand_b;
            ex_mem_is_mem_op <= id_ex_is_mem_op;
            ex_mem_is_load <= id_ex_is_load;
            ex_mem_is_store <= id_ex_is_store;
            ex_mem_reg_write <= !id_ex_is_store && !id_ex_is_branch && (id_ex_dst_reg != 4'h0);
            ex_mem_flags <= alu_flags;
            ex_mem_valid <= 1'b1;
        end
    end
    
    // ========================================================================
    // Memory/Writeback Stage (MEM/WB)
    // ========================================================================
    
    always @(*) begin
        dmem_addr = ex_mem_alu_result;
        dmem_wdata = ex_mem_store_data;
        dmem_we = ex_mem_is_store && ex_mem_valid;
        dmem_size = 2'b10;  // 16-bit word
        dmem_req = ex_mem_is_mem_op && ex_mem_valid;
    end
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_wb_dst_reg <= 4'h0;
            mem_wb_result <= 16'h0000;
            mem_wb_reg_write <= 1'b0;
            mem_wb_valid <= 1'b0;
        end else if (!mem_stall && ex_mem_valid) begin
            mem_wb_dst_reg <= ex_mem_dst_reg;
            mem_wb_result <= ex_mem_is_load ? dmem_rdata : ex_mem_alu_result;
            mem_wb_reg_write <= ex_mem_reg_write || ex_mem_is_load;
            mem_wb_valid <= 1'b1;
        end else begin
            mem_wb_valid <= 1'b0;
        end
    end
    
endmodule

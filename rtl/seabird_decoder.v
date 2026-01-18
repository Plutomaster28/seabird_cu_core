// SeaBird Instruction Decoder
// Decodes CISC instructions into micro-operations
// Supports ModR/M and SIB addressing modes
//
// Simplified encoding for 16-bit Clownfish mode:
// - 16-bit simple instructions (register-register)
// - 32-bit instructions with immediates or memory operands
// - 48-bit instructions with complex addressing

module seabird_decoder (
    input wire clk,
    input wire rst_n,
    
    // Instruction input
    input wire [47:0] instruction,    // Up to 48-bit instruction
    input wire instr_valid,
    output reg instr_ready,
    
    // Decoded micro-op outputs
    output reg [5:0] uop_opcode,
    output reg [3:0] uop_dst_reg,
    output reg [3:0] uop_src1_reg,
    output reg [3:0] uop_src2_reg,
    output reg [15:0] uop_immediate,
    output reg uop_uses_imm,
    output reg uop_is_mem_op,
    output reg uop_is_load,
    output reg uop_is_store,
    output reg uop_is_branch,
    output reg uop_valid,
    
    // Multi-cycle decode state
    output reg [1:0] num_uops,        // Number of micro-ops generated
    output reg [1:0] uop_index,       // Current micro-op being issued
    
    // Addressing mode information
    output reg [1:0] addr_mode,       // 00=direct, 01=base+offset, 10=base+index, 11=complex
    output reg [1:0] scale_factor,    // 00=1, 01=2, 10=4, 11=8
    output reg [3:0] base_reg,
    output reg [3:0] index_reg,
    output reg [15:0] displacement
);

    // Instruction format fields
    wire [3:0] primary_opcode;
    wire [3:0] dst_reg;
    wire [3:0] src1_reg;
    wire [3:0] src2_reg;
    wire [7:0] immediate_byte;
    wire [15:0] immediate_word;
    wire [1:0] modrm_mod;
    wire [2:0] modrm_reg;
    wire [2:0] modrm_rm;
    wire [1:0] sib_scale;
    wire [2:0] sib_index;
    wire [2:0] sib_base;
    
    // Extract instruction fields
    assign primary_opcode = instruction[15:12];
    assign dst_reg = instruction[11:8];
    assign src1_reg = instruction[7:4];
    assign src2_reg = instruction[3:0];
    assign immediate_byte = instruction[23:16];
    assign immediate_word = instruction[31:16];
    
    // ModR/M byte (if present)
    assign modrm_mod = instruction[7:6];
    assign modrm_reg = instruction[5:3];
    assign modrm_rm = instruction[2:0];
    
    // SIB byte (if present)
    assign sib_scale = instruction[15:14];
    assign sib_index = instruction[13:11];
    assign sib_base = instruction[10:8];
    
    // Opcode mapping
    localparam OP_MOV    = 4'h0;
    localparam OP_ADD    = 4'h1;
    localparam OP_SUB    = 4'h2;
    localparam OP_MUL    = 4'h3;
    localparam OP_DIV    = 4'h4;
    localparam OP_AND    = 4'h5;
    localparam OP_OR     = 4'h6;
    localparam OP_XOR    = 4'h7;
    localparam OP_SHL    = 4'h8;
    localparam OP_SHR    = 4'h9;
    localparam OP_CMP    = 4'hA;
    localparam OP_LOAD   = 4'hB;
    localparam OP_STORE  = 4'hC;
    localparam OP_JMP    = 4'hD;
    localparam OP_CALL   = 4'hE;
    localparam OP_RET    = 4'hF;
    
    // ALU operation encoding (matches seabird_alu.v)
    localparam ALU_ADD    = 6'h00;
    localparam ALU_SUB    = 6'h01;
    localparam ALU_MUL    = 6'h02;
    localparam ALU_DIV    = 6'h03;
    localparam ALU_AND    = 6'h08;
    localparam ALU_OR     = 6'h09;
    localparam ALU_XOR    = 6'h0A;
    localparam ALU_SHL    = 6'h10;
    localparam ALU_SHR    = 6'h11;
    localparam ALU_CMP    = 6'h18;
    
    // Decode state machine
    reg [2:0] decode_state;
    localparam DECODE_IDLE = 3'h0;
    localparam DECODE_SIMPLE = 3'h1;
    localparam DECODE_ADDR_CALC = 3'h2;
    localparam DECODE_MEM_OP = 3'h3;
    localparam DECODE_DONE = 3'h4;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            uop_opcode <= 6'h00;
            uop_dst_reg <= 4'h0;
            uop_src1_reg <= 4'h0;
            uop_src2_reg <= 4'h0;
            uop_immediate <= 16'h0000;
            uop_uses_imm <= 1'b0;
            uop_is_mem_op <= 1'b0;
            uop_is_load <= 1'b0;
            uop_is_store <= 1'b0;
            uop_is_branch <= 1'b0;
            uop_valid <= 1'b0;
            num_uops <= 2'h1;
            uop_index <= 2'h0;
            addr_mode <= 2'h0;
            scale_factor <= 2'h0;
            base_reg <= 4'h0;
            index_reg <= 4'h0;
            displacement <= 16'h0000;
            instr_ready <= 1'b1;
            decode_state <= DECODE_IDLE;
        end else begin
            case (decode_state)
                DECODE_IDLE: begin
                    if (instr_valid) begin
                        instr_ready <= 1'b0;
                        uop_index <= 2'h0;
                        
                        // Decode instruction based on primary opcode
                        case (primary_opcode)
                            OP_MOV: begin
                                // MOV can be register-to-register or immediate
                                if (src2_reg[3]) begin  // Immediate mode indicator
                                    uop_opcode <= ALU_ADD;  // MOV implemented as ADD with 0
                                    uop_dst_reg <= dst_reg;
                                    uop_src1_reg <= 4'h0;   // R0 (assumed zero for MOV)
                                    uop_immediate <= immediate_word;
                                    uop_uses_imm <= 1'b1;
                                    num_uops <= 2'h1;
                                end else begin
                                    uop_opcode <= ALU_ADD;
                                    uop_dst_reg <= dst_reg;
                                    uop_src1_reg <= src1_reg;
                                    uop_src2_reg <= 4'h0;
                                    uop_uses_imm <= 1'b0;
                                    num_uops <= 2'h1;
                                end
                                uop_is_mem_op <= 1'b0;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_ADD: begin
                                uop_opcode <= ALU_ADD;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_SUB: begin
                                uop_opcode <= ALU_SUB;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_MUL: begin
                                uop_opcode <= ALU_MUL;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_DIV: begin
                                uop_opcode <= ALU_DIV;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_AND: begin
                                uop_opcode <= ALU_AND;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_OR: begin
                                uop_opcode <= ALU_OR;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_XOR: begin
                                uop_opcode <= ALU_XOR;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_src2_reg <= src2_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_SHL: begin
                                uop_opcode <= ALU_SHL;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_immediate <= {12'h000, src2_reg};
                                uop_uses_imm <= 1'b1;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_SHR: begin
                                uop_opcode <= ALU_SHR;
                                uop_dst_reg <= dst_reg;
                                uop_src1_reg <= src1_reg;
                                uop_immediate <= {12'h000, src2_reg};
                                uop_uses_imm <= 1'b1;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_CMP: begin
                                uop_opcode <= ALU_CMP;
                                uop_dst_reg <= 4'h0;  // CMP doesn't write result
                                uop_src1_reg <= dst_reg;  // Compare dst with src
                                uop_src2_reg <= src1_reg;
                                uop_uses_imm <= 1'b0;
                                uop_is_mem_op <= 1'b0;
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            OP_LOAD: begin
                                // Decode addressing mode from ModR/M
                                addr_mode <= modrm_mod;
                                base_reg <= {1'b0, modrm_rm};
                                displacement <= immediate_word;
                                
                                if (modrm_mod == 2'b10) begin
                                    // Complex addressing with SIB
                                    scale_factor <= sib_scale;
                                    index_reg <= {1'b0, sib_index};
                                    base_reg <= {1'b0, sib_base};
                                    num_uops <= 2'h3;  // Address calc + load
                                    decode_state <= DECODE_ADDR_CALC;
                                end else begin
                                    num_uops <= 2'h2;  // Simple address calc + load
                                    decode_state <= DECODE_ADDR_CALC;
                                end
                                
                                uop_dst_reg <= dst_reg;
                                uop_is_mem_op <= 1'b1;
                                uop_is_load <= 1'b1;
                            end
                            
                            OP_STORE: begin
                                // Similar to LOAD but with store operation
                                addr_mode <= modrm_mod;
                                base_reg <= {1'b0, modrm_rm};
                                displacement <= immediate_word;
                                
                                if (modrm_mod == 2'b10) begin
                                    scale_factor <= sib_scale;
                                    index_reg <= {1'b0, sib_index};
                                    base_reg <= {1'b0, sib_base};
                                    num_uops <= 2'h3;
                                    decode_state <= DECODE_ADDR_CALC;
                                end else begin
                                    num_uops <= 2'h2;
                                    decode_state <= DECODE_ADDR_CALC;
                                end
                                
                                uop_src1_reg <= dst_reg;  // Source for store
                                uop_is_mem_op <= 1'b1;
                                uop_is_store <= 1'b1;
                            end
                            
                            OP_JMP, OP_CALL: begin
                                uop_is_branch <= 1'b1;
                                uop_immediate <= immediate_word;  // Branch target
                                uop_uses_imm <= 1'b1;
                                num_uops <= (primary_opcode == OP_CALL) ? 2'h2 : 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                            
                            default: begin
                                // Unknown instruction - NOP
                                num_uops <= 2'h1;
                                decode_state <= DECODE_SIMPLE;
                            end
                        endcase
                    end
                end
                
                DECODE_SIMPLE: begin
                    uop_valid <= 1'b1;
                    decode_state <= DECODE_DONE;
                end
                
                DECODE_ADDR_CALC: begin
                    // First micro-op: calculate effective address
                    // Subsequent micro-ops will use the calculated address
                    if (uop_index == 2'h0) begin
                        // Generate address calculation micro-op
                        uop_opcode <= ALU_ADD;
                        uop_src1_reg <= base_reg;
                        
                        if (addr_mode == 2'b10) begin
                            // SIB addressing - need to calculate index*scale
                            uop_opcode <= ALU_SHL;
                            uop_src1_reg <= index_reg;
                            uop_immediate <= {14'h0000, scale_factor};
                            uop_uses_imm <= 1'b1;
                            uop_dst_reg <= 4'hF;  // Temp register
                        end else if (addr_mode == 2'b01) begin
                            // Base + displacement
                            uop_immediate <= displacement;
                            uop_uses_imm <= 1'b1;
                            uop_dst_reg <= 4'hF;  // Temp register
                        end
                        
                        uop_valid <= 1'b1;
                        uop_index <= uop_index + 2'h1;
                    end else begin
                        // Second/third micro-op: perform memory operation
                        uop_valid <= 1'b1;
                        decode_state <= DECODE_DONE;
                    end
                end
                
                DECODE_DONE: begin
                    uop_valid <= 1'b0;
                    instr_ready <= 1'b1;
                    decode_state <= DECODE_IDLE;
                end
                
                default: begin
                    decode_state <= DECODE_IDLE;
                end
            endcase
        end
    end
    
endmodule

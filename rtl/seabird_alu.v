// SeaBird 16-bit ALU
// Supports all arithmetic, logic, shift, and comparison operations
//
// Operations:
// - Arithmetic: ADD, SUB, MUL, DIV, MOD, NEG, INC, DEC
// - Logic: AND, OR, XOR, NOT, NAND, NOR, XNOR
// - Shift/Rotate: SHL, SHR, SAR, ROL, ROR
// - Comparison: CMP, TST, MAX, MIN, SLT, SGT
// - Bit operations: BSET, BCLR, BTOG, BTST
//
// Performance:
// - Single cycle: ADD, SUB, AND, OR, XOR, shifts, CMP
// - Two cycles: MUL (pipelined)
// - Eight cycles: DIV, MOD (iterative)

module seabird_alu (
    input wire clk,
    input wire rst_n,
    
    // Control signals
    input wire [5:0] alu_op,        // ALU operation select
    input wire alu_start,            // Start operation
    output reg alu_ready,            // Operation complete
    
    // Data inputs
    input wire [15:0] operand_a,
    input wire [15:0] operand_b,
    input wire [3:0] shift_amount,   // For shifts/rotates
    input wire [3:0] bit_pos,        // For bit operations
    
    // Result output
    output reg [15:0] result,
    
    // Flag outputs
    output reg flag_carry,
    output reg flag_zero,
    output reg flag_sign,
    output reg flag_overflow,
    output reg flag_parity
);

    // ALU operation codes
    localparam OP_ADD    = 6'h00;
    localparam OP_SUB    = 6'h01;
    localparam OP_MUL    = 6'h02;
    localparam OP_DIV    = 6'h03;
    localparam OP_MOD    = 6'h04;
    localparam OP_AND    = 6'h08;
    localparam OP_OR     = 6'h09;
    localparam OP_XOR    = 6'h0A;
    localparam OP_NOT    = 6'h0B;
    localparam OP_NAND   = 6'h0C;
    localparam OP_NOR    = 6'h0D;
    localparam OP_XNOR   = 6'h0E;
    localparam OP_SHL    = 6'h10;
    localparam OP_SHR    = 6'h11;
    localparam OP_SAR    = 6'h12;
    localparam OP_ROL    = 6'h13;
    localparam OP_ROR    = 6'h14;
    localparam OP_CMP    = 6'h18;
    localparam OP_TST    = 6'h19;
    localparam OP_MAX    = 6'h1A;
    localparam OP_MIN    = 6'h1B;
    localparam OP_SLT    = 6'h1C;
    localparam OP_SGT    = 6'h1D;
    localparam OP_NEG    = 6'h20;
    localparam OP_INC    = 6'h21;
    localparam OP_DEC    = 6'h22;
    localparam OP_ABS    = 6'h23;
    localparam OP_BSET   = 6'h28;
    localparam OP_BCLR   = 6'h29;
    localparam OP_BTOG   = 6'h2A;
    localparam OP_BTST   = 6'h2B;
    localparam OP_CLZ    = 6'h30;
    localparam OP_CTZ    = 6'h31;
    localparam OP_POPC   = 6'h32;
    
    // Intermediate signals
    reg [16:0] add_result;     // 17-bit for carry detection
    reg [16:0] sub_result;     // 17-bit for borrow detection
    reg [31:0] mul_result;     // 32-bit multiply result
    reg [15:0] div_quotient;
    reg [15:0] div_remainder;
    
    // Multi-cycle operation state machine
    reg [2:0] state;
    reg [3:0] cycle_count;
    
    localparam STATE_IDLE = 3'h0;
    localparam STATE_MUL  = 3'h1;
    localparam STATE_DIV  = 3'h2;
    
    // Multiplier pipeline
    reg [15:0] mul_a_stage1, mul_b_stage1;
    reg mul_valid_stage1;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mul_a_stage1 <= 16'h0000;
            mul_b_stage1 <= 16'h0000;
            mul_valid_stage1 <= 1'b0;
        end else begin
            mul_a_stage1 <= operand_a;
            mul_b_stage1 <= operand_b;
            mul_valid_stage1 <= (alu_start && (alu_op == OP_MUL));
        end
    end
    
    // Main ALU logic
    always @(*) begin
        // Default outputs
        add_result = 17'h00000;
        sub_result = 17'h00000;
        mul_result = 32'h00000000;
        
        case (alu_op)
            // Arithmetic operations
            OP_ADD: begin
                add_result = {1'b0, operand_a} + {1'b0, operand_b};
            end
            
            OP_SUB: begin
                sub_result = {1'b0, operand_a} - {1'b0, operand_b};
            end
            
            OP_MUL: begin
                mul_result = mul_a_stage1 * mul_b_stage1;
            end
            
            OP_NEG: begin
                sub_result = 17'h00000 - {1'b0, operand_a};
            end
            
            OP_INC: begin
                add_result = {1'b0, operand_a} + 17'h00001;
            end
            
            OP_DEC: begin
                sub_result = {1'b0, operand_a} - 17'h00001;
            end
            
            OP_ABS: begin
                sub_result = operand_a[15] ? (17'h00000 - {1'b0, operand_a}) : {1'b0, operand_a};
            end
            
            // Logic operations
            OP_AND: begin
                add_result = {1'b0, operand_a & operand_b};
            end
            
            OP_OR: begin
                add_result = {1'b0, operand_a | operand_b};
            end
            
            OP_XOR: begin
                add_result = {1'b0, operand_a ^ operand_b};
            end
            
            OP_NOT: begin
                add_result = {1'b0, ~operand_a};
            end
            
            OP_NAND: begin
                add_result = {1'b0, ~(operand_a & operand_b)};
            end
            
            OP_NOR: begin
                add_result = {1'b0, ~(operand_a | operand_b)};
            end
            
            OP_XNOR: begin
                add_result = {1'b0, ~(operand_a ^ operand_b)};
            end
            
            // Shift and rotate operations
            OP_SHL: begin
                add_result = {1'b0, operand_a << shift_amount};
            end
            
            OP_SHR: begin
                add_result = {1'b0, operand_a >> shift_amount};
            end
            
            OP_SAR: begin
                add_result = {1'b0, $signed(operand_a) >>> shift_amount};
            end
            
            OP_ROL: begin
                add_result = {1'b0, (operand_a << shift_amount) | (operand_a >> (16 - shift_amount))};
            end
            
            OP_ROR: begin
                add_result = {1'b0, (operand_a >> shift_amount) | (operand_a << (16 - shift_amount))};
            end
            
            // Comparison operations
            OP_CMP: begin
                sub_result = {1'b0, operand_a} - {1'b0, operand_b};
            end
            
            OP_TST: begin
                add_result = {1'b0, operand_a & operand_b};
            end
            
            OP_MAX: begin
                add_result = ($signed(operand_a) > $signed(operand_b)) ? {1'b0, operand_a} : {1'b0, operand_b};
            end
            
            OP_MIN: begin
                add_result = ($signed(operand_a) < $signed(operand_b)) ? {1'b0, operand_a} : {1'b0, operand_b};
            end
            
            OP_SLT: begin
                add_result = ($signed(operand_a) < $signed(operand_b)) ? 17'h00001 : 17'h00000;
            end
            
            OP_SGT: begin
                add_result = ($signed(operand_a) > $signed(operand_b)) ? 17'h00001 : 17'h00000;
            end
            
            // Bit operations
            OP_BSET: begin
                add_result = {1'b0, operand_a | (16'h0001 << bit_pos)};
            end
            
            OP_BCLR: begin
                add_result = {1'b0, operand_a & ~(16'h0001 << bit_pos)};
            end
            
            OP_BTOG: begin
                add_result = {1'b0, operand_a ^ (16'h0001 << bit_pos)};
            end
            
            OP_BTST: begin
                add_result = {1'b0, (operand_a >> bit_pos) & 16'h0001};
            end
            
            default: begin
                add_result = 17'h00000;
                sub_result = 17'h00000;
            end
        endcase
    end
    
    // Result selection and flag generation
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            result <= 16'h0000;
            flag_carry <= 1'b0;
            flag_zero <= 1'b0;
            flag_sign <= 1'b0;
            flag_overflow <= 1'b0;
            flag_parity <= 1'b0;
            alu_ready <= 1'b1;
            state <= STATE_IDLE;
            cycle_count <= 4'h0;
            div_quotient <= 16'h0000;
            div_remainder <= 16'h0000;
        end else begin
            case (state)
                STATE_IDLE: begin
                    if (alu_start) begin
                        case (alu_op)
                            OP_MUL: begin
                                state <= STATE_MUL;
                                alu_ready <= 1'b0;
                                cycle_count <= 4'h2;
                            end
                            
                            OP_DIV, OP_MOD: begin
                                state <= STATE_DIV;
                                alu_ready <= 1'b0;
                                cycle_count <= 4'h8;
                                div_quotient <= 16'h0000;
                                div_remainder <= operand_a;
                            end
                            
                            default: begin
                                // Single-cycle operations
                                if (alu_op == OP_SUB || alu_op == OP_CMP || alu_op == OP_NEG || alu_op == OP_DEC) begin
                                    result <= sub_result[15:0];
                                    flag_carry <= sub_result[16];  // Borrow
                                    flag_overflow <= (operand_a[15] != operand_b[15]) && (operand_a[15] != sub_result[15]);
                                end else begin
                                    result <= add_result[15:0];
                                    flag_carry <= add_result[16];
                                    flag_overflow <= (operand_a[15] == operand_b[15]) && (operand_a[15] != add_result[15]);
                                end
                                
                                flag_zero <= (result == 16'h0000);
                                flag_sign <= result[15];
                                flag_parity <= ^result[7:0];  // Even parity of low byte
                                alu_ready <= 1'b1;
                            end
                        endcase
                    end
                end
                
                STATE_MUL: begin
                    if (cycle_count == 4'h0) begin
                        result <= mul_result[15:0];
                        flag_zero <= (mul_result[15:0] == 16'h0000);
                        flag_sign <= mul_result[15];
                        flag_carry <= |mul_result[31:16];  // High bits non-zero
                        flag_overflow <= |mul_result[31:16];
                        flag_parity <= ^mul_result[7:0];
                        alu_ready <= 1'b1;
                        state <= STATE_IDLE;
                    end else begin
                        cycle_count <= cycle_count - 4'h1;
                    end
                end
                
                STATE_DIV: begin
                    if (cycle_count == 4'h0) begin
                        if (alu_op == OP_DIV) begin
                            result <= div_quotient;
                        end else begin  // OP_MOD
                            result <= div_remainder;
                        end
                        flag_zero <= (result == 16'h0000);
                        flag_sign <= result[15];
                        flag_carry <= 1'b0;
                        flag_overflow <= 1'b0;
                        flag_parity <= ^result[7:0];
                        alu_ready <= 1'b1;
                        state <= STATE_IDLE;
                    end else begin
                        // Restoring division algorithm
                        if (operand_b != 16'h0000) begin
                            if (div_remainder >= operand_b) begin
                                div_remainder <= div_remainder - operand_b;
                                div_quotient <= (div_quotient << 1) | 16'h0001;
                            end else begin
                                div_quotient <= div_quotient << 1;
                            end
                        end
                        cycle_count <= cycle_count - 4'h1;
                    end
                end
                
                default: begin
                    state <= STATE_IDLE;
                end
            endcase
        end
    end
    
endmodule

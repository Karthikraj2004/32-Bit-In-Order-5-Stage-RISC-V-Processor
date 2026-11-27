typedef enum logic [3:0] {
    ALU_ADD = 4'b0000,
    ALU_SUB = 4'b1000,
    ALU_AND = 4'b0111,
    ALU_OR  = 4'b0110,
    ALU_SLL = 4'b0001,
    ALU_SLT = 4'b0010,
    ALU_SLTU = 4'b0011,
    ALU_XOR = 4'b0100,
    ALU_SRL = 4'b0101,
    ALU_SRA = 4'b1101
} alu_op_t; // "_t" stands for type

module ALU_design (
    input  logic [3:0]   alu_Op,
    input  logic [31:0]  reg1,
    input  logic [31:0]  reg2,
    output logic [31:0]  alu_result
    //output logic          zero_flag
);

    alu_op_t alu_Op_var;
    assign alu_Op_var = alu_op_t'(alu_Op);

    always_comb begin
        alu_result = '0; // Default value to prevent latch creation

        case (alu_Op_var)
            ALU_ADD: begin
                alu_result = reg1 + reg2;
            end

            ALU_SUB: begin
                alu_result = reg1 - reg2;
            end

            ALU_AND: begin
                alu_result = reg1 & reg2;
            end

            ALU_OR: begin
                alu_result = reg1 | reg2;
            end

            ALU_SLL: begin
                alu_result = reg1 << reg2[4:0]; // Shift left logical
            end

            ALU_SLT: begin
                alu_result = ($signed(reg1) < $signed(reg2));
            end

            ALU_SLTU: begin
                alu_result = (reg1 < reg2);
            end

            ALU_XOR: begin
                alu_result = reg1 ^ reg2;
            end

            ALU_SRL: begin
                alu_result = reg1 >> reg2[4:0]; // Shift right logical
            end

            ALU_SRA: begin
                alu_result = $signed(reg1) >>> reg2[4:0]; // Shift right arithmetic
            end

            default: begin
                alu_result = '0;
            end
        endcase
    end

    //assign zero_flag = (alu_result == '0);

endmodule
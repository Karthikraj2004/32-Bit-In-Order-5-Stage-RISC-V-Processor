typedef enum logic [6:0] {
    OP_R_TYPE = 7'b0110011,
    OP_I_TYPE = 7'b0010011,
    OP_LOAD   = 7'b0000011,
    OP_STORE  = 7'b0100011,
    OP_BRANCH = 7'b1100011,
    OP_LUI    = 7'b0110111,
    OP_AUIPC  = 7'b0010111,
    OP_JAL = 7'b1101111,
    OP_JALR = 7'b1100111,
    OP_SYSTEM = 7'b1110011
} opcode_t;


module CU (
    input logic [6:0] opcode,
    input logic [2:0] funct3,
    input logic [6:0] funct7,
    output logic ALUSrc,
    output logic MemtoReg,
    output logic RegWrite,
    output logic MemRead,
    output logic MemWrite,
    output logic Branch,
    output logic Uses_rs2,
    output logic [3:0] ALUOp,
    output logic [1:0] ASel,
    output logic Jump,
    output logic JALR,
    output logic Halt,
    output logic Uses_rs1
);

    opcode_t opcode_var;
    assign opcode_var = opcode_t'(opcode);

    always_comb begin 
        RegWrite = 1'b0;
        ALUSrc   = 1'b0;
        MemtoReg = 1'b0;
        MemRead  = 1'b0;
        MemWrite = 1'b0;
        Branch   = 1'b0;
        Uses_rs2 = 1'b1;
        ALUOp = 4'b0000; // Default ALU operation
        ASel = 2'b00; // Default ASel value
        Jump = 1'b0;
        JALR = 1'b0;
        Halt = 1'b0;
        Uses_rs1 = 1'b1;

        case (opcode_var)
            OP_R_TYPE: begin
                RegWrite = 1;
                ALUOp = {funct7[5], funct3}; // Unique case for R-type instructions
                
            end 

            OP_I_TYPE: begin
                RegWrite = 1;
                ALUSrc = 1;
                Uses_rs2 = 1'b0;
                ALUOp = {(funct3 == 3'b101) & funct7[5], funct3};
            end

            OP_LOAD: begin
                RegWrite = 1;
                ALUSrc = 1;
                MemtoReg = 1;
                MemRead = 1;
                Uses_rs2 = 1'b0;
            end

            OP_STORE: begin
                ALUSrc = 1;
                MemWrite = 1;
            end

            OP_BRANCH: begin
                Branch = 1;
            end

            OP_LUI: begin
                RegWrite = 1;
                ALUSrc = 1;
                Uses_rs1 = 1'b0;
                Uses_rs2 = 1'b0;
                ASel = 2'b10;
                ALUOp = 4'b0000; // LUI operation
                
            end

            OP_AUIPC: begin
                RegWrite = 1;
                ALUSrc = 1;
                Uses_rs1 = 1'b0;
                Uses_rs2 = 1'b0;
                ASel = 2'b01;
                ALUOp = 4'b0000; // AUIPC operation
            end

            OP_JAL: begin
                RegWrite = 1;
                Jump = 1;
                Uses_rs1 = 1'b0;
                Uses_rs2 = 1'b0;
            end

            OP_JALR: begin
                RegWrite = 1;
                ASel = 2'b00; 
                JALR = 1;
                ALUSrc = 1;
                Uses_rs2 = 1'b0;
                Jump = 1;
                ALUOp = 4'b0000; // JALR operation
            end

            OP_SYSTEM: begin
                Halt = 1;
                Uses_rs1 = 1'b0;
                Uses_rs2 = 1'b0;
            end
            
        endcase
    end

endmodule 




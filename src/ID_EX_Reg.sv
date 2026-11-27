module ID_EX_Reg (
    input logic clk, rst, HDU_flush, Branch_flush, hold,
    input logic [31:0] pc_in, data1_in, data2_in, imm_in,
    input logic [4:0] rs1_in, rs2_in, rd_in,
    input logic RegWrite_in, MemtoReg_in, ALUSrc_in, MemRead_in, MemWrite_in, Branch_in, Uses_rs2_in,
    input logic [3:0] ALUOp_in,
    input logic [2:0] funct3,
    input logic [1:0] ASel_in,
    input logic Jump, JALR, HALT,
    output logic [3:0] ALUOp_out,
    output logic [31:0] pc_out, data1_out, data2_out, imm_out,
    output logic RegWrite_out, MemtoReg_out, ALUSrc_out, MemRead_out, MemWrite_out, Branch_out, Uses_rs2_out,
    output logic [4:0] rs1_out, rs2_out, rd_out,
    output logic [1:0] ASel_out,
    output logic [2:0] funct3_out,
    output logic Jump_out, JALR_out, HALT_out
);

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            pc_out <= 32'b0;
            data1_out <= 32'b0;
            data2_out <= 32'b0;
            imm_out <= 32'b0;
            rs1_out <= 5'b0;
            rs2_out <= 5'b0;
            rd_out <= 5'b0;
            RegWrite_out <= 1'b0;
            MemtoReg_out <= 1'b0;
            ALUSrc_out <= 1'b0;
            MemRead_out <= 1'b0;
            MemWrite_out <= 1'b0;
            Branch_out <= 1'b0;
            Uses_rs2_out <= 1'b0;
            ALUOp_out <= 4'b0;
            ASel_out <= 2'b0;
            Jump_out <= 1'b0;
            JALR_out <= 1'b0;
            HALT_out <= 1'b0;
            funct3_out <= 3'b0;
        end else if (hold) begin
            pc_out <= pc_out;
            data1_out <= data1_out;
            data2_out <= data2_out;
            imm_out <= imm_out;
            rs1_out <= rs1_out;
            rs2_out <= rs2_out;
            rd_out <= rd_out;
            RegWrite_out <= RegWrite_out;
            MemtoReg_out <= MemtoReg_out;
            ALUSrc_out <= ALUSrc_out;
            MemRead_out <= MemRead_out;
            MemWrite_out <= MemWrite_out;
            Branch_out <= Branch_out;
            Uses_rs2_out <= Uses_rs2_out;
            ALUOp_out <= ALUOp_out;
            ASel_out <= ASel_out;
            Jump_out <= Jump_out;
            JALR_out <= JALR_out;
            HALT_out <= HALT_out;
            funct3_out <= funct3_out;
        end else if (HDU_flush || Branch_flush) begin
            pc_out <= 32'b0;
            data1_out <= 32'b0;
            data2_out <= 32'b0;
            imm_out <= 32'b0;
            rs1_out <= 5'b0;
            rs2_out <= 5'b0;
            rd_out <= 5'b0;
            RegWrite_out <= 1'b0;
            MemtoReg_out <= 1'b0;
            ALUSrc_out <= 1'b0;
            MemRead_out <= 1'b0;
            MemWrite_out <= 1'b0;
            Branch_out <= 1'b0;
            Uses_rs2_out <= 1'b0;
            ALUOp_out <= 4'b0;
            ASel_out <= 2'b0;
            Jump_out <= 1'b0;
            JALR_out <= 1'b0;
            HALT_out <= 1'b0;
            funct3_out <= 3'b0;
        end else begin
            pc_out <= pc_in;
            data1_out <= data1_in;
            data2_out <= data2_in;
            imm_out <= imm_in;
            rs1_out <= rs1_in;
            rs2_out <= rs2_in;
            rd_out <= rd_in;
            RegWrite_out <= RegWrite_in;
            MemtoReg_out <= MemtoReg_in;
            ALUSrc_out <= ALUSrc_in;
            MemRead_out <= MemRead_in;
            MemWrite_out <= MemWrite_in;
            Branch_out <= Branch_in;
            Uses_rs2_out <= Uses_rs2_in;
            ALUOp_out <= ALUOp_in;
            ASel_out <= ASel_in;
            Jump_out <= Jump;
            JALR_out <= JALR;
            HALT_out <= HALT;
            funct3_out <= funct3;
        end 
    end

endmodule 



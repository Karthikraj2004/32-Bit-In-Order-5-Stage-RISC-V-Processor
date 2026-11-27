module BranchUnit( 
    input logic [31:0] reg1,
    input logic [31:0] reg2,
    input logic [2:0] funct3,
    output logic branch
);

    typedef enum logic[2:0] {
        BEQ = 3'b000,
        BNE = 3'b001,
        BLT = 3'b100,
        BGE = 3'b101,
        BLTU = 3'b110,
        BGEU = 3'b111
    } opcode_t;

    always_comb begin
        opcode_t opcode_var;
        opcode_var = opcode_t'(funct3);

        case(opcode_var) 
            BEQ: begin
                branch = (reg1 == reg2);
            end

            BNE: begin
                branch = (reg1 != reg2);
            end

            BLT: begin
                branch = ($signed(reg1) < $signed(reg2));
            end

            BGE: begin
                branch = ($signed(reg1) >= $signed(reg2));
            end

            BLTU: begin
                branch = (reg1 < reg2);
            end

            BGEU: begin
                branch = (reg1 >= reg2);
            end

            default: begin
                branch = 1'b0; // Default case to prevent latches
            end
        
        endcase
    end

endmodule 
module ImmGen (
    input logic [31:0] instruction,
    output logic [31:0] imm
);

    typedef enum logic[6:0] {
        IMM_ADDI = 7'b0010011,
        IMM_LW  = 7'b0000011,
        IMM_SW  = 7'b0100011,
        IMM_B = 7'b1100011,
        IMM_LUI = 7'b0110111,
        IMM_AUIPC = 7'b0010111,
        IMM_JAL = 7'b1101111,
        IMM_JALR = 7'b1100111
    } opcode_t;

    always_comb begin 
        opcode_t opcode_var;
        opcode_var = opcode_t'(instruction[6:0]);

        case(opcode_var)
            IMM_ADDI: begin
                imm = {{20{instruction[31]}}, instruction[31:20]}; // Sign-extend 12-bit immediate
            end

            IMM_LW: begin
                imm = {{20{instruction[31]}}, instruction[31:20]}; // Sign-extend 12-bit immediate
            end

            IMM_SW: begin
                imm = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]}; // Sign-extend 12-bit immediate
            end

            IMM_B: begin
                imm = {{19{instruction[31]}}, instruction[31], instruction[7], instruction[30:25], instruction[11:8], 1'b0}; // Sign-extend 13-bit immediate and shift left by 1
            end

            IMM_LUI: begin
                imm = {instruction[31:12], 12'b0};
            end

            IMM_AUIPC: begin
                imm = {instruction[31:12], 12'b0};
            end

            IMM_JAL: begin
                imm = {{11{instruction[31]}}, instruction[31], instruction[19:12], instruction[20], instruction[30:21], 1'b0};
            end

            IMM_JALR: begin
                imm = {{20{instruction[31]}}, instruction[31:20]}; // Sign-extend 12-bit immediate
            end

            default: begin
                imm = 32'b0; // Default case to prevent latches
            end
        endcase
    end

endmodule 


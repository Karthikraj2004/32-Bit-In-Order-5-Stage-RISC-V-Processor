module LSU (
    input logic [2:0] funct3,
    input logic [31:0] rdata,
    output logic [31:0] load_data
);

    always_comb begin
        case (funct3) 
            3'b000: load_data = {{24{rdata[7]}}, rdata[7:0]};
            3'b001: load_data = {{16{rdata[15]}}, rdata[15:0]};
            3'b010: load_data = rdata;
            3'b100: load_data = {24'b0, rdata[7:0]};
            3'b101: load_data = {16'b0, rdata[15:0]};
            default: load_data = 32'b0;
        endcase
    end

endmodule 
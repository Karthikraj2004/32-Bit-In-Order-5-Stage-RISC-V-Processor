module fetch_unit (
    input logic clk, rst, redirect, hold, ibus_ready,
    input logic [31:0] target, ibus_rdata,
    output logic ibus_req, out_valid,
    output logic [31:0] ibus_addr, out_instr, out_pc
);

    logic [31:0] fetch_pc, req_addr, buf_instr, buf_pc;
    logic busy, drop, buf_valid, consume;

    assign consume = buf_valid & ~hold;
    assign ibus_req = busy;
    assign ibus_addr = req_addr;
    assign out_instr = buf_instr;
    assign out_pc = buf_pc;
    assign out_valid = buf_valid;
    

    always_ff @(posedge clk or posedge rst) begin 

        if (rst) begin
            fetch_pc <= 0;
            req_addr <= 0;
            buf_instr <= 0;
            buf_pc <= 0;
            busy <= 0;
            drop <= 0;
            buf_valid <= 0;

        end else begin
            if (consume) begin
                buf_valid <= 0;
            end

            if (busy && ibus_ready) begin
                if (drop) begin
                    busy <= 0;
                    drop <= 0;
                end else begin
                    busy <= 0;
                    buf_instr <= ibus_rdata;
                    buf_pc <= req_addr;
                    buf_valid <= 1;
                end
            end else if (!busy && (!buf_valid || consume) && !redirect) begin
                busy <= 1;
                req_addr <= fetch_pc;
                fetch_pc <= fetch_pc + 4;
            end

            if (redirect) begin
                fetch_pc <= target;
                buf_valid <= 0;

                if (busy && !ibus_ready) begin
                    drop <= 1;
                end

            end

        end
    end
endmodule 


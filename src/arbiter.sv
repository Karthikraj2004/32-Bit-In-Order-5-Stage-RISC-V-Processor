module arbiter (
    input logic clk, rst, i_req, d_req, d_we, m_ready,
    input logic [1:0] d_size,
    input logic [31:0] i_addr, d_addr, d_wdata, m_rdata,
    output logic i_ready, d_ready, m_req, m_we,
    output logic [1:0] m_size,
    output logic [31:0] i_rdata, d_rdata, m_addr, m_wdata
);
    typedef enum logic [1:0] {IDLE, INSTR, DATA} grant_t;
    grant_t grant;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            grant <= IDLE;
        end else begin 
            case (grant) 
                IDLE: begin
                    if (d_req) begin
                        grant <= DATA;
                    end else if (i_req) begin
                        grant <= INSTR;
                    end
                end

                INSTR: begin 
                    if (m_ready) begin
                        grant <= IDLE;
                    end
                end 

                DATA: begin
                    if (m_ready) begin
                        grant <= IDLE;
                    end
                end

            endcase 
        end
    end 

    always_comb begin 
        i_rdata = m_rdata;
        d_rdata = m_rdata;

        if (grant == IDLE) begin
            m_req = 0;
            m_addr = 0;
            m_we = 0;
            m_size = 0;
            m_wdata = 0;
            i_ready = 0;
            d_ready = 0;
        end
        else if (grant == INSTR) begin
            m_req = 1;
            m_addr = i_addr;
            m_we = 0;
            m_size = 2'b10;
            m_wdata = 0;
            i_ready = m_ready;
            d_ready = 0;
        end
        else if (grant == DATA) begin
            m_req = 1;
            m_addr = d_addr;
            m_we = d_we;
            m_size = d_size;
            m_wdata = d_wdata;
            i_ready = 0;
            d_ready = m_ready;
        end
        else begin
            m_req = 0;
            m_addr = 0;
            m_we = 0;
            m_size = 0;
            m_wdata = 0;
            i_ready = 0;
            d_ready = 0;
        end
    end

endmodule
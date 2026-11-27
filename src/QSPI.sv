module QSPI #(
    parameter int INIT_CYCLES = 10000,
    parameter int READ_DELAY = 0
)
(
    input logic clk, rst, m_req, m_we,
    input logic [1:0] m_size,
    input logic [31:0] m_addr, m_wdata,
    output logic [31:0] m_rdata,
    output logic m_ready,

    input logic [3:0] sd_in,
    output logic sck, cs_flash_n, cs_ram_a_n, cs_ram_b_n, init_done,
    output logic [3:0] sd_out, sd_oe
);

    localparam logic [7:0] CMD_READ = 8'hEB;
    localparam logic [7:0] CMD_WRITE = 8'h38;
    localparam logic [7:0] CMD_RSTEN = 8'h66;
    localparam logic [7:0] CMD_RST = 8'h99;

    localparam logic [3:0] FLASH_DUMMY = 4'd4;
    localparam logic [3:0] PSRAM_WAIT = 4'd6;
    

    logic [3:0] cnt;
    logic [13:0] init_cnt;

    typedef enum logic [3:0] {INIT_WAIT, INIT_CMD, INIT_GAP, IDLE, CMD, ADDR, MODE, DUMMY, DATAR, DATAW, DONE} state_t;
    state_t state;

    logic sck_r, is_write, init_step, shifting, fall, rise, samp_d, cap;
    logic [31:0] sh_out, sh_in;
    logic [1:0] sel;
    logic [2:0] nbytes;

    assign shifting = (state == CMD || state == ADDR || state == MODE || state == DUMMY || state == DATAR || state == DATAW || state == INIT_CMD);
    assign fall = shifting && sck_r;
    assign rise = shifting && ~sck_r;
    assign cap = (READ_DELAY == 0) ? (rise && state == DATAR) : samp_d;
    assign sck = sck_r;

    // ---------- pins ----------
    // logic xfer;   // a bus access is on the wire (CS low)
    // assign xfer = (state == CMD) || (state == ADDR) || (state == MODE) ||
    //               (state == DUMMY) || (state == DATAR) || (state == DATAW);


    // assign cs_flash_n = ~(xfer && (sel[1] == 1'b0));                    // sel 00 = flash
    // assign cs_ram_a_n = ~((xfer && (sel == 2'b10)) || (state == INIT_CMD));
    // assign cs_ram_b_n = ~((xfer && (sel == 2'b11)) || (state == INIT_CMD));

    assign sd_out = (state == CMD || state == INIT_CMD) ? {3'b000, sh_out[31]}
                                                        : sh_out[31:28];

    always_comb begin
        case (state)
            CMD, INIT_CMD:     sd_oe = 4'b0001;
            ADDR, MODE, DATAW: sd_oe = 4'b1111;
            default:           sd_oe = 4'b0000;   // DUMMY, DATAR, idle states
        endcase
    end

    // ---------- bus side ----------
    assign m_ready = (state == DONE);

    // first byte off the wire ends up highest in sh_in; little-endian puts it lowest
    always_comb begin
        case (nbytes)
            3'd1:    m_rdata = {24'b0, sh_in[7:0]};
            3'd2:    m_rdata = {16'b0, sh_in[7:0], sh_in[15:8]};
            default: m_rdata = {sh_in[7:0], sh_in[15:8], sh_in[23:16], sh_in[31:24]};
        endcase
    end

    //assign init_done = 1'b1;   // step 1 only; becomes a register in step 3


    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= INIT_WAIT;
            init_cnt <= 0;
            sck_r <= 0;
            cnt <= 0;
            sh_out <= 0;
            sh_in <= 0;
            sel <= 0;
            nbytes <= 0;
            samp_d <= 0;
            init_done <= 0;
            init_step <= 0;
            is_write <= 0;
            cs_flash_n <= 1;
            cs_ram_a_n <= 1;
            cs_ram_b_n <= 1;
        end else begin
            sck_r <= 0;
            if (shifting) begin
                samp_d <= rise && (state == DATAR);
                sck_r <= ~sck_r;
            end

            if (cap) begin 
                sh_in <= {sh_in[27:0], sd_in};
            end

            case (state) 
                INIT_WAIT: begin
                    if (init_cnt == INIT_CYCLES - 1) begin
                        sh_out <= {CMD_RSTEN, 24'b0};
                        cnt <= 8;
                        cs_flash_n <= 1;
                        cs_ram_a_n <= 0;
                        cs_ram_b_n <= 0;
                        state <= INIT_CMD;
                    end else begin
                        init_cnt <= init_cnt + 1;
                    end
                end

                INIT_CMD: begin
                    if (fall) begin
                        if (cnt == 1 && fall) begin 
                            sh_out <= {m_addr[23:0], 8'hFF};
                            cnt <= 6;
                            cs_flash_n <= 1;
                            cs_ram_a_n <= 1;
                            cs_ram_b_n <= 1;
                            state <= INIT_GAP;
                        end else begin
                            sh_out <= sh_out << 1;
                            cnt <= cnt - 1;
                        end
                    end
                end

                INIT_GAP: begin
                    if (init_step) begin
                        init_done <= 1;
                        state <= IDLE;
                    end else begin
                        init_step <= 1;
                        sh_out <= {CMD_RST, 24'b0};
                        cnt <= 8;
                        cs_ram_a_n <= 0;
                        cs_ram_b_n <= 0;
                        state <= INIT_CMD; 
                    end
                end

                IDLE: begin
                    if (m_req == 1) begin
                        sel <= m_addr[24] ? {1'b1, m_addr[23]} : 2'b00;
                        is_write <= m_we;
                        nbytes <= (m_size == 2'b00) ? 3'd1 :
                                (m_size == 2'b01) ? 3'd2 : 3'd4;
                        //sh_out <= {CMD_READ, 24'b0};
                        sh_out <= {m_we ? CMD_WRITE : CMD_READ, 24'b0};
                        cnt <= 8;
                        if (m_we && m_addr[24] == 0) begin
                            // flash write: swallowed, nothing goes on the wire, CS stays high
                            state <= DONE;
                        end else begin
                            cs_flash_n <= m_addr[24];
                            cs_ram_a_n <= ~(m_addr[24] & ~m_addr[23]);
                            cs_ram_b_n <= ~(m_addr[24] & m_addr[23]);
                            state <= CMD;
                        end
                    end
                end

                CMD: begin
                    if (fall) begin
                        if (cnt == 1) begin 
                            sh_out <= {m_addr[23:0], 8'hFF};
                            cnt <= 6;
                            state <= ADDR;
                        end else begin
                            sh_out <= sh_out << 1;
                            cnt <= cnt - 1;
                        end
                    end
                end

                ADDR: begin
                    if (fall) begin
                        if (cnt == 1) begin 
                            if (sel[1] == 0) begin
                                sh_out <= sh_out << 4;
                                cnt <= 2;
                                state <= MODE;
                            end else if (sel[1] == 1 && is_write) begin
                                sh_out <= {m_wdata[7:0], m_wdata[15:8], m_wdata[23:16], m_wdata[31:24]};
                                cnt <= {nbytes, 1'b0};
                                state <= DATAW;
                            end else if (sel[1] == 1 && !is_write) begin
                                cnt <= PSRAM_WAIT;
                                state <= DUMMY;
                            end
                        end else begin
                            sh_out <= sh_out << 4;
                            cnt <= cnt - 1;
                        end
                    end
                end

                MODE: begin
                    if (fall) begin
                        if (cnt == 1) begin
                            cnt <= FLASH_DUMMY;
                            state <= DUMMY;
                        end else begin
                            sh_out <= sh_out << 4;
                            cnt <= cnt - 1;
                        end
                    end
                end

                DUMMY: begin
                    if (fall) begin
                        if (cnt == 1) begin
                            cnt <= {nbytes, 1'b0};
                            state <= DATAR;
                        end else begin
                            cnt <= cnt - 1;
                        end
                    end
                end

                DATAR: begin
                    if (fall) begin
                        if (cnt == 1) begin
                            cs_flash_n <= 1;
                            cs_ram_a_n <= 1;
                            cs_ram_b_n <= 1;
                            state <= DONE;
                        end else begin
                            cnt <= cnt - 1;
                        end
                    end
                end

                DATAW: begin
                    if (fall) begin
                        if (cnt == 1) begin
                            cs_flash_n <= 1;
                            cs_ram_a_n <= 1;
                            cs_ram_b_n <= 1;
                            state <= DONE;
                        end else begin
                            sh_out <= sh_out << 4;
                            cnt <= cnt - 1;
                        end
                    end
                end

                DONE: begin
                    state <= IDLE;
                end

            endcase

        end
    end

endmodule 



// qspi_psram_model.sv - TEST-ONLY behavioral model of the APS6404L PSRAM,
// limited to what Sunrise uses, all in SPI mode (command on SD0):
//   66h then 99h (separate CS-low transactions): reset; completes init
//   EBh: 6 address nibbles, 6 wait SCK, then data nibbles out
//   38h: 6 address nibbles, then data nibbles in (high nibble first)
// Checks from the datasheet:
//   - with STRICT_INIT: no read/write before 150 us AND a 66h->99h reset
//   - CS low no longer than 8 us (refresh); 99h must directly follow 66h
`timescale 1ns/1ps
module qspi_psram_model #(
    parameter int    BYTES       = 65536,
    parameter real   T_OUT       = 26.0,
    parameter bit    STRICT_INIT = 0,
    parameter string NAME        = "psram"
) (
    input  logic       cs_n,
    input  logic       sck,
    inout  tri   [3:0] sd,
    output logic       driving
);
    logic [7:0] mem [0:BYTES-1];
    logic [3:0] drv = '0;
    logic       drv_en = 0;
    int unsigned gen = 0;

    task automatic launch(input logic [3:0] v, input int unsigned g);
        #(T_OUT);
        if (g == gen && !cs_n) begin drv = v; drv_en = 1; end
    endtask
    assign driving = drv_en && !cs_n;
    assign sd = driving ? drv : 4'bz;

    typedef enum {CMD, ADDR, WAITC, RDATA, WDATA, IGNORE} st_t;
    st_t st = IGNORE;
    int unsigned n = 0, errors = 0, reads = 0, writes = 0;
    logic [7:0]  cmd, wbyte;
    logic [23:0] addr;
    logic        hi, is_read;
    logic        rsten_armed = 0, reset_done = 0;
    realtime     cs_fall_t;

    task automatic err(input string s);
        errors++;
        if (errors <= 10) $display("[%s model] ERROR at %0t: %s", NAME, $realtime, s);
    endtask

    always @(negedge cs_n) begin
        gen++;
        if (sck !== 1'b0) err("CS went low while SCK was not low (SPI mode 0 needs SCK idle low)");
        st = CMD; n = 0; cmd = 0; addr = 0; drv_en = 0; hi = 1; cs_fall_t = $realtime;
    end
    always @(posedge cs_n) begin
        gen++; drv_en = 0;
        if ($realtime - cs_fall_t > 8000.0) err("CS held low longer than 8 us (blocks PSRAM refresh)");
        if (st == CMD && n != 0) err($sformatf("transaction ended after only %0d command bits", n));
        if (st == ADDR || st == WAITC) err("CS raised in the middle of an access");
        if (st == WDATA && !hi) err("write ended in the middle of a byte (odd number of nibbles)");
        st = IGNORE;
    end

    always @(posedge sck) if (!cs_n) case (st)
        CMD: begin
            if ($isunknown(sd[0])) err("command bit on SD0 is X/Z at SCK rising edge");
            cmd = {cmd[6:0], sd[0]}; n++;
            if (n == 8) begin
                n = 0;
                case (cmd)
                    8'h66: begin rsten_armed = 1; st = IGNORE; end
                    8'h99: begin
                        if (!rsten_armed) err("99h (reset) without a 66h (reset enable) right before it");
                        else if ($realtime < 150000.0) err($sformatf("reset at %0t, before the required 150 us after power-up", $realtime));
                        else reset_done = 1;
                        rsten_armed = 0; st = IGNORE;
                    end
                    8'hEB, 8'h38: begin
                        rsten_armed = 0;
                        if (STRICT_INIT && !reset_done) err($sformatf("%02xh before the power-up reset (wait 150 us, then 66h + 99h)", cmd));
                        is_read = (cmd == 8'hEB); st = ADDR;
                    end
                    default: begin err($sformatf("unsupported command %02xh", cmd)); rsten_armed = 0; st = IGNORE; end
                endcase
            end
        end
        ADDR: begin
            if ($isunknown(sd)) err("address nibble is X/Z at SCK rising edge");
            addr = {addr[19:0], sd}; n++;
            if (n == 6) begin
                n = 0;
                if (is_read) st = WAITC; else begin st = WDATA; writes++; end
            end
        end
        WAITC: begin
            n++;
            if (n == 6) begin st = RDATA; reads++; end
        end
        WDATA: begin
            if ($isunknown(sd)) err("write data nibble is X/Z at SCK rising edge");
            if (hi) wbyte[7:4] = sd;
            else begin wbyte[3:0] = sd; mem[addr % BYTES] = wbyte; addr = addr + 1; end
            hi = !hi;
        end
        default: ;
    endcase

    always @(negedge sck) if (!cs_n && st == RDATA) begin
        logic [3:0] v;
        v = hi ? mem[addr % BYTES][7:4] : mem[addr % BYTES][3:0];
        if (!hi) addr = addr + 1;
        hi = !hi;
        fork launch(v, gen); join_none
    end
endmodule

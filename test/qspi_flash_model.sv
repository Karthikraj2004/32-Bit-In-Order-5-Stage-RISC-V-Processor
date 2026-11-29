// qspi_flash_model.sv - TEST-ONLY behavioral model of the W25Q128JV flash,
// limited to what Sunrise uses: Fast Read Quad I/O (EBh, 1-4-4).
//   CS low -> 8 command bits on SD0 -> 24-bit address as 6 nibbles ->
//   2 mode nibbles (must be Fxh-style, not Ax) -> 4 dummy SCK ->
//   data nibbles, high nibble first, address incrementing.
// SPI mode 0: inputs sampled on SCK rising edges, data launched T_OUT ns
// after each SCK falling edge (T_OUT models flash output delay + the
// Tiny Tapeout pad round trip). Any other command is reported as an error.
`timescale 1ns/1ps
module qspi_flash_model #(
    parameter int  BYTES = 65536,
    parameter real T_OUT = 26.0
) (
    input  logic       cs_n,
    input  logic       sck,
    inout  tri   [3:0] sd,
    output logic       driving        // for the testbench's contention check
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

    typedef enum {CMD, ADDR, MODE, DUMMY, DATA, IGNORE} st_t;
    st_t st = IGNORE;
    int unsigned n = 0, errors = 0, reads = 0;
    logic [7:0]  cmd, mode;
    logic [23:0] addr;
    logic        hi;          // next nibble out is the high nibble

    task automatic err(input string s);
        errors++;
        if (errors <= 10) $display("[flash model] ERROR at %0t: %s", $realtime, s);
    endtask

    always @(negedge cs_n) begin
        gen++;
        if (sck !== 1'b0) err("CS went low while SCK was not low (SPI mode 0 needs SCK idle low)");
        st = CMD; n = 0; cmd = 0; addr = 0; mode = 0; drv_en = 0; hi = 1;
    end
    always @(posedge cs_n) begin
        gen++; drv_en = 0;
        if (st == CMD && n != 0) err($sformatf("transaction ended after only %0d command bits", n));
        if (st == ADDR || st == MODE || st == DUMMY) err($sformatf("CS raised in the middle of a read (phase %s)", st.name()));
        st = IGNORE;
    end

    always @(posedge sck) if (!cs_n) case (st)
        CMD: begin
            if (sd[0] === 1'bx || sd[0] === 1'bz) err("command bit on SD0 is X/Z at SCK rising edge");
            cmd = {cmd[6:0], sd[0]}; n++;
            if (n == 8) begin
                if (cmd == 8'hEB) begin st = ADDR; n = 0; end
                else begin err($sformatf("unsupported flash command %02xh (expected EBh)", cmd)); st = IGNORE; end
            end
        end
        ADDR: begin
            if ($isunknown(sd)) err("address nibble is X/Z at SCK rising edge");
            addr = {addr[19:0], sd}; n++;
            if (n == 6) begin st = MODE; n = 0; end
        end
        MODE: begin
            if ($isunknown(sd)) err("mode nibble is X/Z at SCK rising edge");
            mode = {mode[3:0], sd}; n++;
            if (n == 2) begin
                if (mode[5:4] == 2'b10) err($sformatf("mode bits %02xh would enter continuous read mode (send Fxh)", mode));
                st = DUMMY; n = 0;
            end
        end
        DUMMY: begin
            n++;
            if (n == 4) begin st = DATA; reads++; end
        end
        default: ;
    endcase

    // data is launched after each falling edge once the dummy cycles are done
    always @(negedge sck) if (!cs_n && st == DATA) begin
        logic [3:0] v;
        v = hi ? mem[addr % BYTES][7:4] : mem[addr % BYTES][3:0];
        if (!hi) addr = addr + 1;
        hi = !hi;
        fork launch(v, gen); join_none
    end
endmodule

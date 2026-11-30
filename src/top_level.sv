// Tiny Tapeout top for the Sunrise RV32I core.
// sunrise_core (ibus/dbus) -> arbiter -> QSPI -> QSPI Pmod (flash + PSRAM A) on the uio pins.
module tt_um_sunrise_rv32i (
    input  wire [7:0] ui_in,       // dedicated inputs
    output wire [7:0] uo_out,      // dedicated outputs
    input  wire [7:0] uio_in,      // bidirectional pins, input side
    output wire [7:0] uio_out,     // bidirectional pins, output side
    output wire [7:0] uio_oe,      // 1 = pin drives, 0 = pin is input
    input  wire       ena,         // always 1 when powered; ignore
    input  wire       clk,
    input  wire       rst_n        // active low
);

    // ------------------------------------------------------------------ reset
    // Async assert, synchronous release. 'rst' is active high and is what the core, arbiter and QSPI use.
    logic rst_meta, rst;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rst_meta <= 1'b1;
            rst      <= 1'b1;
        end else begin
            rst_meta <= 1'b0;
            rst      <= rst_meta;
        end
    end

    // ------------------------------------------------------------------ core <-> arbiter <-> QSPI
    // core side
    logic        core_ibus_req, core_ibus_ready, is_mmio, arb_d_req, arb_d_ready;
    logic [31:0] core_ibus_addr, core_ibus_rdata;
    logic        core_dbus_req, core_dbus_we, core_dbus_ready;
    logic [1:0]  core_dbus_size;
    logic [31:0] core_dbus_addr, core_dbus_wdata, core_dbus_rdata, arb_d_rdata, mmio_rdata;

    // memory side (arbiter <-> QSPI)
    logic        m_req, m_we, m_ready;
    logic [1:0]  m_size;
    logic [31:0] m_addr, m_wdata, m_rdata;

    // QSPI pins
    logic [3:0]  sd_in, sd_out, sd_oe, gpio_out;
    logic        sck, cs_flash_n, cs_ram_a_n, cs_ram_b_n, init_done;

    assign arb_d_req = core_dbus_req & ~is_mmio;
    assign core_dbus_ready = is_mmio ? core_dbus_req : arb_d_ready;
    assign core_dbus_rdata = is_mmio ? mmio_rdata : arb_d_rdata;

    sunrise_core core_module (
        .clk(clk),
        .rst(rst),
        .ibus_ready(core_ibus_ready),
        .dbus_ready(core_dbus_ready),
        .ibus_rdata(core_ibus_rdata),
        .dbus_rdata(core_dbus_rdata),
        .ibus_req(core_ibus_req),
        .dbus_req(core_dbus_req),
        .dbus_we(core_dbus_we),
        .ibus_addr(core_ibus_addr),
        .dbus_addr(core_dbus_addr),
        .dbus_wdata(core_dbus_wdata),
        .dbus_size(core_dbus_size)
    );

    arbiter arbiter_module (
        .clk(clk),
        .rst(rst),
        .i_req(core_ibus_req),
        .d_req(arb_d_req),
        .d_we(core_dbus_we),
        .m_ready(m_ready),
        .d_size(core_dbus_size),
        .i_addr(core_ibus_addr),
        .d_addr(core_dbus_addr),
        .d_wdata(core_dbus_wdata),
        .m_rdata(m_rdata),
        .i_ready(core_ibus_ready),
        .d_ready(arb_d_ready),
        .m_req(m_req),
        .m_we(m_we),
        .m_size(m_size),
        .i_rdata(core_ibus_rdata),
        .d_rdata(arb_d_rdata),
        .m_addr(m_addr),
        .m_wdata(m_wdata)
    );

    // READ_DELAY is a parameter for now. 1 was the safe setting in the pad-delay study.
    // UPGRADE (optional): turn it into an input port of QSPI and drive it from ui_in[0] latched during reset.
    QSPI #(.READ_DELAY(1)) qspi_module (
        .clk(clk),
        .rst(rst),
        .m_req(m_req),
        .m_we(m_we),
        .m_size(m_size),
        .m_addr(m_addr),
        .m_wdata(m_wdata),
        .m_rdata(m_rdata),
        .m_ready(m_ready),
        .sd_in(sd_in),
        .sck(sck),
        .cs_flash_n(cs_flash_n),
        .cs_ram_a_n(cs_ram_a_n),
        .cs_ram_b_n(cs_ram_b_n),
        .init_done(init_done),
        .sd_out(sd_out),
        .sd_oe(sd_oe)
    );

    assign is_mmio = core_dbus_addr[27];

    always_ff @(posedge clk or posedge rst) begin 
        if (rst) begin 
            gpio_out <= 4'b0;
        end else begin
            if (core_dbus_req & is_mmio & core_dbus_we & (core_dbus_addr[2] == 0)) begin 
                gpio_out <= core_dbus_wdata[3:0];
            end
        end
    end 

    assign mmio_rdata = core_dbus_addr[2] ? {24'b0, ui_in} : {28'b0, gpio_out};

    // ------------------------------------------------------------------ pin mapping (QSPI Pmod on uio)
    //   uio[0] CS flash   uio[1] SD0   uio[2] SD1   uio[3] SCK
    //   uio[4] SD2        uio[5] SD3   uio[6] CS RAM A   uio[7] CS RAM B
    assign sd_in = {uio_in[5], uio_in[4], uio_in[2], uio_in[1]};

    assign uio_out = {cs_ram_b_n, cs_ram_a_n, sd_out[3], sd_out[2], sck, sd_out[1], sd_out[0], cs_flash_n};

    // Every pin released while in reset so the RP2040 can use the flash/PSRAM.
    assign uio_oe = rst ? 8'h00 : {1'b1, 1'b1, sd_oe[3], sd_oe[2], 1'b1, sd_oe[1], sd_oe[0], 1'b1};

    // ------------------------------------------------------------------ dedicated outputs
    // uo_out[1] is reserved for a 'halted' flag (needs an output on sunrise_core); [7:4] GPIO.
    assign uo_out = {gpio_out, core_dbus_req, core_ibus_req, 1'b0, init_done};

    // unused inputs
    wire _unused = &{ena, uio_in[7:6], uio_in[3], uio_in[0], 1'b0};

endmodule
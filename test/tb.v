`default_nettype none
`timescale 1ns / 1ps

// Sunrise RV32I testbench: the chip plus datasheet models of the QSPI Pmod
// (W25Q128JV flash on CS_FLASH, APS6404L PSRAM on CS_RAM_A / CS_RAM_B).
// test.py loads a program into the models, resets the chip and waits for the
// program to write its pass/fail word ("tohost") to PSRAM A address 0.
//
// Pmod pinout (uio): [0] CS flash [1] SD0 [2] SD1 [3] SCK [4] SD2 [5] SD3 [6] CS RAM A [7] CS RAM B
module tb ();

  initial begin
    $dumpfile("tb.fst");
    $dumpvars(1, tb);   // top-level pins only: keeps the gate-level run fast
    #1;
  end

  reg clk;
  reg rst_n;
  reg ena;
  reg [7:0] ui_in;
  wire [7:0] uio_in;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;
`ifdef GL_TEST
  wire VPWR = 1'b1;
  wire VGND = 1'b0;
`endif

  tt_um_sunrise_rv32i user_project (
`ifdef GL_TEST
      .VPWR(VPWR),
      .VGND(VGND),
`endif
      .ui_in  (ui_in),
      .uo_out (uo_out),
      .uio_in (uio_in),
      .uio_out(uio_out),
      .uio_oe (uio_oe),
      .ena    (ena),
      .clk    (clk),
      .rst_n  (rst_n)
  );

  // ---- Pmod wiring: each uio pin is driven by the chip only when uio_oe is set ----
  tri1 cs_flash_n, cs_ram_a_n, cs_ram_b_n;   // pulled up when released (chip in reset)
  tri0 sck;
  tri  [3:0] sd;
  assign cs_flash_n = uio_oe[0] ? uio_out[0] : 1'bz;
  assign sd[0]      = uio_oe[1] ? uio_out[1] : 1'bz;
  assign sd[1]      = uio_oe[2] ? uio_out[2] : 1'bz;
  assign sck        = uio_oe[3] ? uio_out[3] : 1'bz;
  assign sd[2]      = uio_oe[4] ? uio_out[4] : 1'bz;
  assign sd[3]      = uio_oe[5] ? uio_out[5] : 1'bz;
  assign cs_ram_a_n = uio_oe[6] ? uio_out[6] : 1'bz;
  assign cs_ram_b_n = uio_oe[7] ? uio_out[7] : 1'bz;
  assign uio_in = {cs_ram_b_n, cs_ram_a_n, sd[3], sd[2], sck, sd[1], sd[0], cs_flash_n};

  wire fl_drv, ra_drv, rb_drv;
  qspi_flash_model #(.BYTES(65536), .T_OUT(26.0)) flash_i (
      .cs_n(cs_flash_n), .sck(sck), .sd(sd), .driving(fl_drv));
  qspi_psram_model #(.BYTES(65536), .T_OUT(26.0), .STRICT_INIT(1), .NAME("psram A")) ram_a_i (
      .cs_n(cs_ram_a_n), .sck(sck), .sd(sd), .driving(ra_drv));
  qspi_psram_model #(.BYTES(65536), .T_OUT(26.0), .STRICT_INIT(1), .NAME("psram B")) ram_b_i (
      .cs_n(cs_ram_b_n), .sck(sck), .sd(sd), .driving(rb_drv));

  // contention: a memory and the chip driving the data lines at the same time
  integer contention = 0;
  always @(negedge clk)
    if ((fl_drv || ra_drv || rb_drv) && (uio_oe[1] | uio_oe[2] | uio_oe[4] | uio_oe[5]))
      contention = contention + 1;

endmodule

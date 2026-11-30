<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

Sunrise is a 32-bit RISC-V CPU implementing the full RV32I base integer instruction set, built as a classic
5-stage in-order pipeline (fetch, decode, execute, memory, write-back). It has 32 general-purpose registers,
full forwarding from the memory and write-back stages, load-use hazard detection, and branch/jump resolution
in the execute stage.

The chip has no internal program or data memory. All instructions and data live in external QSPI memory on the
Tiny Tapeout QSPI Pmod (one flash chip and two PSRAM chips) connected to
the bidirectional pins:

- A **fetch unit** keeps one instruction request in flight and discards wrong-path fetches after a taken branch or jump.
- An **arbiter** shares the single memory port between instruction fetch and loads/stores (data has priority).
- A **QSPI controller** turns each request into a quad-SPI transaction: Fast Read Quad I/O (EBh) for the
  W25Q128 flash, EBh read and 38h write for the APS6404L PSRAM. After reset it waits about 200-400 us and
  sends the PSRAM reset sequence (66h, 99h), then raises `init_done`.
- The pipeline stalls while a memory access is in progress (about 60 clock cycles per 32-bit access, with SCK = clk/2).

**Memory map**

| Address | Device |
|---|---|
| `0x0000_0000` - `0x00FF_FFFF` | Flash (16 MB): program code and read-only data. Writes are ignored |
| `0x0100_0000` - `0x017F_FFFF` | PSRAM A (8 MB): data, stack |
| `0x0180_0000` - `0x01FF_FFFF` | PSRAM B (8 MB) |
| `0x0800_0000` | GPIO output register (read/write, 4 bits) -> `uo_out[7:4]` |
| `0x0800_0004` | GPIO input: reads `ui_in[7:0]` |

Accesses to `0x08xx_xxxx` go to the GPIO block and complete in one cycle (no memory stall).

Execution starts at address `0x0000_0000` after reset. `ECALL`/`EBREAK` halt the CPU (it loops on that
instruction). `FENCE` executes as a no-op. CSRs, interrupts and misaligned accesses are not supported.
Registers x1-x31 are not reset (as allowed by the RISC-V specification); software must initialise them.

**Timing.** Signed off with a 20 ns clock constraint: 50 MHz meets timing at the typical corner (25 °C, 1.8 V),
the worst-case corner (100 °C, 1.6 V) supports about 40 MHz, and 25 MHz meets timing in all corners. Expect
roughly 0.3-0.4 MIPS at 25 MHz and 0.6-0.8 MIPS at 50 MHz (memory-bound).

## How to test

You need the QSPI Pmod plugged into the bidirectional Pmod header.

1. **Load a program.** Hold the design in reset (`rst_n` low). While in reset, all `uio` pins are released
   (inputs), so the RP2040 on the demo board can drive the Pmod: program the flash at address 0 using
   standard single-SPI commands (06h write enable, 20h sector erase, 02h page program). If the program
   has initialised data, write it to PSRAM A the same way (02h write).
2. **Run.** Set a clock between about 10 and 50 MHz (25 MHz recommended; do not go below about 10 MHz, or
   PSRAM accesses exceed the chip-select limit) and release `rst_n`. `uo_out[0]` (`init_done`) goes high after
   the PSRAM initialisation, then the CPU starts fetching from flash. `uo_out[2]` and `uo_out[3]` pulse on
   every instruction fetch and data access.
3. **GPIO.** A program can drive `uo_out[7:4]` by storing to `0x0800_0000` (LEDs, status codes, or a
   bit-banged serial output at low baud rates) and read the `ui_in` pins at `0x0800_0004`.
4. **Read results.** A program reports results by storing them to memory, for example to PSRAM A, and then
   executing `ECALL`. When the program has halted, `uo_out[2]` keeps pulsing at a steady rate (the same fetch
   repeating) and `uo_out[3]` stops. Put the design back in reset and read PSRAM A from the RP2040 (03h read).

**Test programs.** The `test/programs` folder contains the 40 `rv32ui` programs from the official
riscv-tests suite, built for this memory map. Each one writes 1 to address `0x0100_0000` (first word of
PSRAM A) when it passes, or `(test_number << 1) | 1` when a sub-test fails, then executes `ECALL`.
The cocotb testbench in `test/` runs all 40 on the RTL and 12 on the gate-level netlist, using models of the
flash and PSRAM connected to the Pmod pins, plus a GPIO test (`test/mmio/gpio.S`).

**Pins**

| Pin | Function |
|---|---|
| `uo_out[0]` | `init_done`: PSRAM initialisation finished |
| `uo_out[1]` | Reserved (0) |
| `uo_out[2]` | `ibus_req`: instruction fetch in progress |
| `uo_out[3]` | `dbus_req`: load/store in progress |
| `uo_out[7:4]` | GPIO outputs (register at `0x0800_0000`, reset to 0) |
| `ui_in[7:0]` | GPIO inputs (read at `0x0800_0004`), e.g. the demo board switches |

## External hardware

Tiny Tapeout QSPI Pmod on the bidirectional Pmod header:
W25Q128JV flash (16 MB, quad enable set at the factory) and two APS6404L PSRAMs (8 MB each), wired as below.

| `uio` pin | Signal |
|---|---|
| `uio[0]` | CS flash |
| `uio[1]` | SD0 / MOSI |
| `uio[2]` | SD1 / MISO |
| `uio[3]` | SCK |
| `uio[4]` | SD2 |
| `uio[5]` | SD3 |
| `uio[6]` | CS PSRAM A |
| `uio[7]` | CS PSRAM B |

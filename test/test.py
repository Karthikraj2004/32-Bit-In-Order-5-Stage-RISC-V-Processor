# SPDX-License-Identifier: Apache-2.0
# Sunrise RV32I: run riscv-tests (rv32ui) on the chip, with the program in the
# QSPI flash model and data in the PSRAM model.
#   pass: the program stores 1 to tohost (PSRAM A, address 0) and halts (ECALL)
#   fail: it stores (test_number << 1) | 1
# RTL run: all 40 tests. Gate-level run (GATES=yes): a representative subset.

import os
from pathlib import Path

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

PROG_DIR = Path(__file__).parent / "programs"
MMIO_DIR = Path(__file__).parent / "mmio"
GL = os.environ.get("GATES") == "yes"
GL_TESTS = ["simple", "add", "sub", "lw", "sw", "lbu", "sh", "beq", "jal", "jalr", "lui", "sra"]
CLK_NS = 40                      # 25 MHz
MAX_CYCLES = 400_000


def load_hex(path):
    """objcopy verilog hex: '@addr' lines and byte tokens -> {addr: byte}"""
    data, addr = {}, 0
    for line in path.read_text().split("\n"):
        line = line.strip()
        if not line:
            continue
        if line.startswith("@"):
            addr = int(line[1:], 16)
            continue
        for tok in line.split():
            data[addr] = int(tok, 16)
            addr += 1
    return data


def all_tests():
    return sorted(p.name[: -len(".flash.hex")] for p in PROG_DIR.glob("*.flash.hex"))


async def reset(dut, cycles=10):
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, cycles)
    dut.rst_n.value = 1


def model_errors(dut):
    return int(dut.flash_i.errors.value) + int(dut.ram_a_i.errors.value) + int(dut.ram_b_i.errors.value)


def read_tohost(dut):
    m = dut.ram_a_i.mem
    v = 0
    for i in range(4):
        b = m[i].value
        if not b.is_resolvable:
            return None
        v |= int(b) << (8 * i)
    return v


async def run_program(dut, name, folder=PROG_DIR):
    flash = load_hex(folder / f"{name}.flash.hex")
    psram = load_hex(folder / f"{name}.psram.hex")
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 2)
    for a, b in flash.items():
        dut.flash_i.mem[a].value = b
    for i in range(4):                      # tohost starts at 0
        dut.ram_a_i.mem[i].value = 0
    for a, b in psram.items():
        dut.ram_a_i.mem[a].value = b
    await reset(dut)
    # resetting the chip aborts whatever access it was doing; the models report
    # that as an error, so only count errors from here until the program ends
    base = model_errors(dut)
    cycles = 0
    while cycles < MAX_CYCLES:
        await ClockCycles(dut.clk, 2000)
        cycles += 2000
        t = read_tohost(dut)
        if t:
            return t, cycles, model_errors(dut) - base
    return None, cycles, model_errors(dut) - base


@cocotb.test()
async def test_reset_and_init(dut):
    """Pins released in reset, PSRAM power-up sequence completes."""
    cocotb.start_soon(Clock(dut.clk, CLK_NS, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    assert int(dut.uio_oe.value) == 0, f"uio_oe must be 0 in reset, got {dut.uio_oe.value}"
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 3)
    assert dut.uo_out.value.is_resolvable, f"uo_out has X/Z after reset: {dut.uo_out.value}"
    # init_done (uo_out[0]) rises after ~10k cycles. Only bit 0 is checked: no
    # program is loaded in this test, so the CPU fetches undefined (X) words and
    # its debug outputs (ibus_req/dbus_req) can be X in a gate-level simulation.
    init_done = lambda: str(dut.uo_out.value)[-1] == "1"
    for _ in range(20):
        await ClockCycles(dut.clk, 1000)
        if init_done():
            break
    assert init_done(), f"init_done (uo_out[0]) never rose: uo_out={dut.uo_out.value}"
    dut._log.info("init_done rose; pins were released in reset")


@cocotb.test()
async def test_rv32ui(dut):
    """riscv-tests rv32ui through core -> arbiter -> QSPI -> flash/PSRAM models."""
    cocotb.start_soon(Clock(dut.clk, CLK_NS, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    names = [t for t in all_tests() if (t in GL_TESTS or not GL)]
    failed = []
    errors = 0
    for name in names:
        t, cycles, err = await run_program(dut, name)
        errors += err
        if err:
            dut._log.error(f"{name}: {err} memory-protocol errors")
        if t == 1:
            dut._log.info(f"PASS {name:8s} ({cycles} cycles)")
        else:
            why = "timeout" if t is None else f"failed sub-test {t >> 1}"
            dut._log.error(f"FAIL {name:8s} ({why})")
            failed.append(name)
    contention = int(dut.contention.value)
    dut._log.info(f"{len(names) - len(failed)}/{len(names)} passed, model errors {errors}, contention {contention}")
    assert not failed, f"failed: {failed}"
    assert errors == 0, f"{errors} protocol errors reported by the memory models"
    assert contention == 0, "bus contention on the QSPI data lines"


@cocotb.test()
async def test_gpio(dut):
    """GPIO at 0x0800_0000 (uo_out[7:4]) and ui_in read at 0x0800_0004 (program in test/mmio/gpio.S)."""
    cocotb.start_soon(Clock(dut.clk, CLK_NS, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 0x5A
    t, cycles, err = await run_program(dut, "gpio", MMIO_DIR)
    assert t == 1, ("timeout" if t is None else f"GPIO program failed at check {t >> 1}")
    assert err == 0, f"{err} memory-protocol errors"
    gpio = (int(dut.uo_out.value) >> 4) & 0xF
    assert gpio == 0x9, f"uo_out[7:4] = {gpio:#x}, expected 0x9"
    dut._log.info(f"GPIO program passed ({cycles} cycles), uo_out[7:4] = {gpio:#x}")

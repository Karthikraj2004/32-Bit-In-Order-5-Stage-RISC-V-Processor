# GPIO test: write/read the GPIO register, read ui_in, check that memory
# stores do not touch GPIO. Pass: tohost = 1 then ECALL; leaves GPIO = 0x9.
#include "riscv_test.h"
#include "test_macros.h"
RVTEST_RV32U
RVTEST_CODE_BEGIN
  li   s0, 0x08000000          # GPIO out
  li   gp, 2
  li   t1, 0xA
  sw   t1, 0(s0)
  lw   t2, 0(s0)
  li   t3, 0xA
  bne  t2, t3, fail
  li   gp, 3                   # only 4 bits are kept
  li   t1, 0x35
  sw   t1, 0(s0)
  lw   t2, 0(s0)
  li   t3, 0x5
  bne  t2, t3, fail
  li   gp, 4                   # ui_in read (testbench drives 0x5A)
  lw   t2, 4(s0)
  li   t3, 0x5A
  bne  t2, t3, fail
  li   gp, 5                   # a store to PSRAM must not change GPIO
  li   s1, 0x01000100
  li   t1, 0xF
  sw   t1, 0(s1)
  lw   t2, 0(s0)
  li   t3, 0x5
  bne  t2, t3, fail
  lw   t2, 0(s1)               # and the PSRAM store still worked
  li   t3, 0xF
  bne  t2, t3, fail
  li   gp, 6                   # byte store to GPIO
  li   t1, 0x9
  sb   t1, 0(s0)
  lw   t2, 0(s0)
  li   t3, 0x9
  bne  t2, t3, fail
  RVTEST_PASS
fail:
  RVTEST_FAIL
RVTEST_CODE_END
  .data
RVTEST_DATA_BEGIN
  TEST_DATA
RVTEST_DATA_END

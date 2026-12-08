/*
 * reset_state.S — the peripherals' and the data cache's state straight after reset (REQ-INT-5). Core only (no lockstep):
 * Spike has no such peripherals.
 *
 * The first thing the program does, before any other data access, is read what the documented reset
 * values say: the GPIO has every pin an input and no interrupt enabled; the UART divider holds
 * CLK_DIV_RESET (867 in the testbench's SoC) with nothing busy, valid or overrun; the timer is disabled
 * with its prescaler 0, compare 0xFFFF_FFFF, count 0 and match flag clear. The data cache holds no valid
 * line: the first cacheable load misses (counted with mhpmcounter4, event 14) and the second hits. The
 * testbench (tb_isa.v) checks the valid bits of both caches directly, in the cycle reset is released.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define GPIO_BASE   0x20000000
#define UART_BASE   0x20000100
#define TIMER_BASE  0x20000200

RVTEST_RV32U
RVTEST_CODE_BEGIN

  li      TESTNUM, 2              # the first cacheable load misses: the data cache is empty
  li      t0, 14
  csrw    0x324, t0               # mhpmevent4 = data cache stalls begun
  li      s0, 0x80005000
  csrr    s1, 0xB04
  lw      t1, 0(s0)
  csrr    t2, 0xB04
  sub     t2, t2, s1
  li      t3, 1
  bne     t2, t3, fail
  li      TESTNUM, 3              # the second hits
  csrr    s1, 0xB04
  lw      t1, 4(s0)
  csrr    t2, 0xB04
  sub     t2, t2, s1
  bnez    t2, fail

  li      s0, GPIO_BASE
  li      TESTNUM, 4              # GPIO: OUT, IN, DIR, IE and STAT all 0 (every pin an input, nothing enabled)
  lw      t1, 0(s0)
  bnez    t1, fail
  lw      t1, 4(s0)
  bnez    t1, fail
  lw      t1, 8(s0)
  bnez    t1, fail
  lw      t1, 12(s0)
  bnez    t1, fail
  lw      t1, 16(s0)
  bnez    t1, fail

  li      s0, UART_BASE
  li      TESTNUM, 5              # UART: TX reads 0, RX 0, STATUS 0 (not busy, nothing received, no overrun)
  lw      t1, 0(s0)
  bnez    t1, fail
  lw      t1, 4(s0)
  bnez    t1, fail
  lw      t1, 8(s0)
  bnez    t1, fail
  li      TESTNUM, 6              # the divider holds CLK_DIV_RESET
  lw      t1, 12(s0)
  li      t2, 867
  bne     t1, t2, fail

  li      s0, TIMER_BASE
  li      TESTNUM, 7              # timer: CTRL 0 (disabled, no auto-reload), PRESCALE 0
  lw      t1, 0(s0)
  bnez    t1, fail
  lw      t1, 4(s0)
  bnez    t1, fail
  li      TESTNUM, 8              # CMP all ones
  lw      t1, 8(s0)
  li      t2, -1
  bne     t1, t2, fail
  li      TESTNUM, 9              # CNT 0 and STAT 0 (match flag clear)
  lw      t1, 12(s0)
  bnez    t1, fail
  lw      t1, 16(s0)
  bnez    t1, fail

  li      TESTNUM, 10             # and the timer has not counted: it is disabled
  lw      t1, 12(s0)
  bnez    t1, fail

  TEST_PASSFAIL

RVTEST_CODE_END

  .data
RVTEST_DATA_BEGIN
  TEST_DATA
RVTEST_DATA_END

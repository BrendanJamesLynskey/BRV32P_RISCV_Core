/*
 * dcache_wt.S — the data cache is write-through (REQ-UA-4, check 4.4). Core only (no lockstep).
 *
 * After a store through the data cache the SRAM array behind it already holds the word, with no eviction
 * in between. The program stores and leaves every line resident; the testbench then reads the SRAM array
 * directly (tests/isa/tb_isa.v, +sramchk) and compares the words listed in dcache_wt.chk. A write-back
 * cache would leave the old value there.
 *
 * Stores: a word store that misses (write-allocate), a word store that hits, a byte store and a halfword
 * store that hit (the byte lanes merge in the SRAM word), and a byte store that misses a line the SRAM
 * already holds (the line was evicted first, so the background word comes from the SRAM only). The
 * program also reads each word back through the cache.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define P    0x80005000            /* line P: 0x80005000..0x8000500F */
#define Q    0x80005010            /* line Q, set 1; Q + 0x400 and Q + 0x800 share its set */

RVTEST_RV32U
RVTEST_CODE_BEGIN

  li      s0, P
  li      s1, Q

  li      TESTNUM, 2                # a word store that misses
  li      t0, 0x11111111
  sw      t0, 0(s0)
  li      TESTNUM, 3                # a word store that hits
  li      t0, 0x22222222
  sw      t0, 4(s0)
  li      TESTNUM, 4                # a byte store that hits: lane 1 of a word written first
  li      t0, 0x01020304
  sw      t0, 8(s0)
  li      t0, 0xA5
  sb      t0, 9(s0)
  li      TESTNUM, 5                # a halfword store that hits: the upper half of a word written first
  li      t0, 0x11223344
  sw      t0, 12(s0)
  li      t0, 0xBEEF
  sh      t0, 14(s0)

  li      TESTNUM, 6                # the cache returns what was stored
  lw      t1, 0(s0)
  li      t0, 0x11111111
  bne     t1, t0, fail
  lw      t1, 8(s0)
  li      t0, 0x0102A504
  bne     t1, t0, fail
  lw      t1, 12(s0)
  li      t0, 0xBEEF3344
  bne     t1, t0, fail

  li      TESTNUM, 7                # a byte store that misses a line the SRAM holds
  li      t0, 0xCAFEF00D
  sw      t0, 0(s1)
  li      t2, 0x400
  add     t3, s1, t2
  lw      t4, 0(t3)                 # two more lines of Q's set: Q is evicted (written through already)
  add     t3, t3, t2
  lw      t4, 0(t3)
  li      t0, 0x5A
  sb      t0, 3(s1)                 # a miss: the line is filled from the SRAM, then the byte is written
  lw      t1, 0(s1)
  li      t0, 0x5AFEF00D
  bne     t1, t0, fail

  li      TESTNUM, 8                # let the write buffer drain; nothing evicts P or Q
  li      t0, 64
1: addi   t0, t0, -1
  bnez    t0, 1b

  TEST_PASSFAIL

RVTEST_CODE_END

  .data
RVTEST_DATA_BEGIN
  TEST_DATA
RVTEST_DATA_END

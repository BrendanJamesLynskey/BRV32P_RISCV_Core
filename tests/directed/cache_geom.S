/*
 * cache_geom.S — the caches' sizes and associativity (REQ-UA-4, checks 4.3), counted with the hardware
 * performance counters. Core only (no lockstep): Spike has no caches and no such counters.
 *
 * Both caches are two-way with 16-byte lines and a least-recently-used replacement; the data cache has 64
 * sets (2 KB), the instruction cache 256 (8 KB). Lines whose addresses differ by a multiple of sets x 16
 * bytes (1 KB data, 4 KB instruction) share a set. The tests use mhpmcounter4 (event 14, data cache stalls
 * begun: one per miss) and mhpmcounter5 (event 13, instruction cache stalls begun).
 *
 *   - Three lines of one set, A, B and C, touched in the order A B A B C B A C A B: the first two misses
 *     and then two hits show two ways; C evicts A (the least recently used), B hits, A misses and so on, as
 *     the policy predicts (cumulative misses 1 2 2 2 3 3 4 5 5 6).
 *   - Three lines at half that stride (512 B data, 2 KB instruction): two of them share a set, the third has
 *     its own, so the cache holds all three and a second pass misses nothing. With the stride test above this
 *     gives the number of sets: lines a stride sets x 16 apart conflict, lines half of it apart do not.
 *   - The data cache's capacity: a sweep of 128 lines (2 KB) misses once per line the first time and not at
 *     all the second time; a sweep of another 2 KB evicts it, and the first 2 KB then misses again.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define HPM_D_EVENT   0x324
#define HPM_D_COUNT   0xB04
#define HPM_I_EVENT   0x325
#define HPM_I_COUNT   0xB05

#define D_A    0x80005000        /* set 0 */
#define D_B    0x80005400        /* A + 1 KB: the same set */
#define D_C    0x80005800
#define D_E    0x80005010        /* set 1 */
#define D_E2   0x80005210        /* E + 512 B: set 33 */
#define D_E3   0x80005410        /* E + 1 KB: set 1 */
#define D_R1   0x80006000        /* 2 KB: every set twice */
#define D_R2   0x80006800

/* one data load, then the cumulative miss count must be n */
#define DLOAD(reg, n)                                                   \
  addi    TESTNUM, TESTNUM, 1;                                          \
  lw      t3, 0(reg);                                                   \
  csrr    t4, HPM_D_COUNT;                                              \
  li      t5, n;                                                        \
  bne     t4, t5, fail

/* touch 128 consecutive lines from base, then the cumulative miss count must be n */
#define DSWEEP(base, n)                                                 \
  addi    TESTNUM, TESTNUM, 1;                                          \
  li      s0, base;                                                     \
  li      s1, 128;                                                      \
1: lw     t3, 0(s0);                                                    \
  addi    s0, s0, 16;                                                   \
  addi    s1, s1, -1;                                                   \
  bnez    s1, 1b;                                                       \
  csrr    t4, HPM_D_COUNT;                                              \
  li      t5, n;                                                        \
  bne     t4, t5, fail

/* call the stub at addr; it must miss n times in the instruction cache */
#define ICALL(addr, n)                                                  \
  li      a0, addr;                                                     \
  li      a1, n;                                                        \
  jal     ra, istep

RVTEST_RV32U
RVTEST_CODE_BEGIN

  # ---- data cache -------------------------------------------------------------------------------------
  li      t0, 14
  csrw    HPM_D_EVENT, t0
  csrw    HPM_D_COUNT, zero
  li      TESTNUM, 1

  li      s2, D_A
  li      s3, D_B
  li      s4, D_C
  DLOAD(s2, 1)                  # A: miss
  DLOAD(s3, 2)                  # B: miss (the second way)
  DLOAD(s2, 2)                  # A: hit
  DLOAD(s3, 2)                  # B: hit; A is now the least recently used
  DLOAD(s4, 3)                  # C: miss, evicts A
  DLOAD(s3, 3)                  # B: hit
  DLOAD(s2, 4)                  # A: miss, evicts C
  DLOAD(s4, 5)                  # C: miss, evicts B
  DLOAD(s2, 5)                  # A: hit
  DLOAD(s3, 6)                  # B: miss

  li      s2, D_E
  li      s3, D_E2
  li      s4, D_E3
  DLOAD(s2, 7)                  # three lines at half the stride: the first pass misses
  DLOAD(s3, 8)
  DLOAD(s4, 9)
  DLOAD(s2, 9)                  # and the second pass misses nothing: all three are resident
  DLOAD(s3, 9)
  DLOAD(s4, 9)

  DSWEEP(D_R1, 137)             # 128 lines, 2 KB: one miss per line
  DSWEEP(D_R1, 137)             # the same 128 lines: no miss, so the cache holds 2 KB
  DSWEEP(D_R2, 265)             # another 2 KB: all miss and evict the first
  DSWEEP(D_R1, 393)             # the first 2 KB misses again, so the cache holds no more than 2 KB

  # ---- instruction cache ------------------------------------------------------------------------------
  li      t0, 13
  csrw    HPM_I_EVENT, t0
  li      TESTNUM, 40
  ICALL(0x80001F00, 1)          # warm-up: the code of istep and the call site are cold on the first call
  ICALL(0x80001F00, 0)          # warm: the stub hits
  # A = 0x80001C00, A' = A + 2 KB, B = A + 4 KB, C = A + 8 KB; A, B and C share a set (256 sets x 16 B = 4 KB)
  ICALL(0x80001C00, 1)          # A: miss
  ICALL(0x80002400, 1)          # A': miss, its own set
  ICALL(0x80002C00, 1)          # B: miss, the second way of A's set
  ICALL(0x80001C00, 0)          # the second pass: A, A' and B are all resident
  ICALL(0x80002400, 0)
  ICALL(0x80002C00, 0)          # A is now the least recently used
  ICALL(0x80003C00, 1)          # C: miss, evicts A
  ICALL(0x80002C00, 0)          # B: hit
  ICALL(0x80001C00, 1)          # A: miss, evicts C
  ICALL(0x80003C00, 1)          # C: miss, evicts B
  ICALL(0x80001C00, 0)          # A: hit
  ICALL(0x80002C00, 1)          # B: miss

  TEST_PASSFAIL

# a0 = the stub's address, a1 = the misses it must cause; the stub is `ret`
istep:
  addi    TESTNUM, TESTNUM, 1
  mv      s11, ra
  csrr    t3, HPM_I_COUNT
  jalr    ra, 0(a0)
  csrr    t4, HPM_I_COUNT
  sub     t4, t4, t3
  bne     t4, a1, fail
  jr      s11

RVTEST_CODE_END

  # the stubs: one `ret` at the start of a 16-byte line, at fixed offsets from 0x80001000 (the main code is below it)
  .balign 4096
stubs:
  .org    stubs + 0xC00         # 0x80001C00: set 192
  ret
  .org    stubs + 0xF00         # 0x80001F00: set 240
  ret
  .org    stubs + 0x1400        # 0x80002400: set 64
  ret
  .org    stubs + 0x1C00        # 0x80002C00: set 192
  ret
  .org    stubs + 0x2C00        # 0x80003C00: set 192
  ret

  .data
RVTEST_DATA_BEGIN
  TEST_DATA
RVTEST_DATA_END

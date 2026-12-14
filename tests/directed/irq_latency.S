/*
 * irq_latency.S — timer interrupt latency in cycles (REQ-INT-6). Core only (no lockstep): Spike has no timer.
 *
 * The program takes many timer interrupts in each of seven situations. It does not measure anything itself:
 * the testbench (tests/isa/tb_isa.v, +irqlat) logs, for every interrupt, the cycles from the cycle the match
 * flag first drives mip.MTIP to the cycle the core first chooses the interrupt in EX, to the cycle the first
 * instruction of the handler is delivered by the instruction cache, and to the cycle it retires.
 * tests/bench/check_irq_latency.py reads that log and compares the worst case of each situation with
 * tests/bench/irq_latency_bound.json. The situation of each interrupt is the last `slti zero, zero, n` retired:
 *
 *   1  a running pipeline with warm caches: an ALU loop; the handler's line is in the instruction cache
 *   2  a divide in EX: a loop of divides, so most interrupts arrive while one is running
 *   3  a data cache miss in MEM: a loop of loads that miss every time (a new line each time)
 *   4  an instruction cache miss at the handler: the loop calls two stubs in the handler's set, which evicts
 *      the handler's line (two ways), so the handler's first fetch misses
 *   5  all three together: the cold handler, a load that misses and a divide right behind it, in the same loop
 *   6  the cold handler with a burst of stores (a store miss and three hits, written through one at a time)
 *   7  a Keccak permutation in MEM: a loop of kc.perm (Xbrvdsp), which holds the pipeline for its 24 rounds,
 *      so most interrupts arrive while one is running; the handler's line is in the instruction cache
 *
 * The timer's compare value changes by 37 mod 64 in every interrupt (100 to 163 cycles), so the interrupts arrive
 * at different points of each loop. The handler's first instruction is the one the latency is timed to.
 * Registers: the handler uses t5, t6, s2 (count) and s4 (phase); the loops use the others.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define TIMER_BASE   0x20000200
#define MIE_MTIE     (1 << 7)
#define MSTATUS_MIE  (1 << 3)
#define PER_CASE     48

RVTEST_RV32U
RVTEST_CODE_BEGIN

  la      t0, handler
  csrw    mtvec, t0
  li      s2, 0                   # interrupts taken
  li      s4, 0                   # phase
  li      s9, 0                   # interrupts with the wrong mcause
  li      s7, 0x80005000          # the loads' region: 8 KB from here, a new line every load
  li      s6, 0
  li      s8, 0x1FFF
  li      s10, 0x7FFFFFFF
  li      s11, 3
  li      a0, 0
  li      a1, 0
  li      a6, 0x40000000

  # Timer: prescaler 0, compare 100, auto-reload, enabled
  li      t0, TIMER_BASE
  sw      zero, 4(t0)
  li      t1, 100
  sw      t1, 8(t0)
  sw      zero, 12(t0)
  li      t1, 3
  sw      t1, 0(t0)
  li      t1, MIE_MTIE
  csrw    mie, t1
  csrsi   mstatus, MSTATUS_MIE

  # Warm-up: three interrupts, so that the handler and the loop are in the cache
  li      TESTNUM, 2
  li      s3, 3
0:
  addi    a0, a0, 1
  blt     s2, s3, 0b

  # Case 1: warm pipeline
  slti    zero, zero, 1
  li      s3, 3 + PER_CASE
1:
  addi    a0, a0, 1
  addi    a1, a1, 3
  xor     a2, a0, a1
  add     a3, a2, a0
  slli    a4, a3, 1
  blt     s2, s3, 1b

  # Case 2: a divide in EX
  slti    zero, zero, 2
  li      s3, 3 + 2 * PER_CASE
2:
  div     a5, s10, s11
  add     a6, a6, a5
  div     a5, a6, s11
  addi    a0, a0, 1
  blt     s2, s3, 2b

  # Case 3: a data cache miss in MEM
  slti    zero, zero, 3
  li      s3, 3 + 3 * PER_CASE
3:
  add     t0, s7, s6
  lw      t1, 0(t0)
  addi    s6, s6, 16
  and     s6, s6, s8
  blt     s2, s3, 3b

  # Case 4: an instruction cache miss at the handler (two stubs in its set evict it)
  slti    zero, zero, 4
  li      s3, 3 + 4 * PER_CASE
  li      a2, 0x80002C00
  li      a3, 0x80003C00
4:
  jalr    ra, 0(a2)
  jalr    ra, 0(a3)
  blt     s2, s3, 4b

  # Case 5: all three
  slti    zero, zero, 5
  li      s3, 3 + 5 * PER_CASE
5:
  jalr    ra, 0(a2)
  jalr    ra, 0(a3)
  add     t0, s7, s6
  lw      t1, 0(t0)               # a miss, with the divide right behind it in EX
  div     a5, s10, s11
  addi    s6, s6, 16
  and     s6, s6, s8
  blt     s2, s3, 5b

  # Case 6: the cold handler with stores in flight (the write buffer holds a store when the handler's line is wanted)
  slti    zero, zero, 6
  li      s3, 3 + 6 * PER_CASE
6:
  jalr    ra, 0(a2)
  jalr    ra, 0(a3)
  add     t0, s7, s6
  sw      t1, 0(t0)               # a store miss: the line is filled, then the word is written through
  sw      t1, 4(t0)
  sw      t1, 8(t0)
  sw      t1, 12(t0)
  addi    s6, s6, 16
  and     s6, s6, s8
  blt     s2, s3, 6b

  # Case 7: a Keccak permutation in MEM (24 cycles holding the pipeline)
  slti    zero, zero, 7
  li      s3, 3 + 7 * PER_CASE
7:
  .insn r 0x0b, 7, 3, x0, x0, x0  # kc.perm
  addi    a0, a0, 1
  blt     s2, s3, 7b

  csrci   mstatus, MSTATUS_MIE    # interrupts off before checking
  li      TESTNUM, 3              # every interrupt reported mcause = 0x80000007 (timer)
  bnez    s9, fail
  li      TESTNUM, 4              # and the interrupts were all taken
  li      t1, 3 + 7 * PER_CASE
  blt     s2, t1, fail

  TEST_PASSFAIL

RVTEST_CODE_END

  # The handler and the two stubs share a set of the instruction cache (4 KB apart), each at the start of a line.
  .balign 4096
hbase:
  .org    hbase + 0xC00           # 0x80001C00: the handler, set 192
handler:
  csrr    t5, mcause              # the instruction whose fetch the latency is timed to
  li      t6, 0x80000007
  beq     t5, t6, 2f
  addi    s9, s9, 1
2:
  li      t5, TIMER_BASE
  li      t6, 1
  sw      t6, 16(t5)              # clear the match flag
  addi    s4, s4, 37
  andi    t6, s4, 63
  addi    t6, t6, 100
  sw      t6, 8(t5)               # the next compare value: 100 to 163
  addi    s2, s2, 1
  mret

  .org    hbase + 0x1C00          # 0x80002C00: stub 1, set 192
  ret
  .org    hbase + 0x2C00          # 0x80003C00: stub 2, set 192
  ret

  .data
RVTEST_DATA_BEGIN
  TEST_DATA
RVTEST_DATA_END

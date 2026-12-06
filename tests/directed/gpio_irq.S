/*
 * gpio_irq.S — the GPIO interrupt through the core (REQ-INT-4). Run with
 * +gpio_loop, so the GPIO outputs drive the inputs and the program makes its
 * own edges. A rising edge on an enabled pin sets its status bit and raises
 * the machine external interrupt (mcause 0x8000000B); the handler reads the
 * status, clears it by writing the bits back (write 1 to clear) and returns.
 * A falling edge, or an edge on a pin whose enable is clear, takes nothing.
 * Nesting (test 8): the GPIO handler saves mepc and mstatus, re-enables
 * interrupts and starts the timer; the timer interrupt is taken inside the
 * GPIO handler (its mepc lies there), returns to it, and the GPIO handler then
 * restores its state and returns to the program.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define GPIO_BASE   0x20000000      /* +0 out, +4 in, +8 dir, +12 irq enable, +16 irq status (W1C) */
#define MIE_MEIE    (1 << 11)
#define MIE_MTIE    (1 << 7)
#define TIMER_BASE  0x20000200      /* +0 ctrl, +4 prescaler, +8 compare, +12 count, +16 match flag (W1C) */
#define MSTATUS_MIE (1 << 3)

#define WAIT \
  li      t1, 60; \
98: \
  addi    t1, t1, -1; \
  bnez    t1, 98b

RVTEST_RV32U
RVTEST_CODE_BEGIN

  la      t0, handler
  csrw    mtvec, t0
  li      s2, 0                   # interrupts taken
  li      s3, 0                   # interrupts with the wrong mcause
  li      s4, 0                   # status the handler saw last
  li      s5, GPIO_BASE
  li      s6, 0                   # 1: the GPIO handler nests a timer interrupt
  li      s9, 0                   # timer interrupts taken
  li      s10, 0                  # mepc of the last timer interrupt

  sw      zero, 0(s5)             # outputs low, then drive pins 0 to 3
  li      t0, 0xF
  sw      t0, 8(s5)
  li      t0, 1                   # enable pin 0 only
  sw      t0, 12(s5)
  li      t0, MIE_MEIE
  csrw    mie, t0
  csrsi   mstatus, MSTATUS_MIE
  WAIT

  li      TESTNUM, 2              # a rising edge on pin 0: one interrupt, status 1
  li      t0, 1
  sw      t0, 0(s5)
  WAIT
  li      t1, 1
  bne     s2, t1, fail
  bne     s4, t1, fail

  li      TESTNUM, 3              # a falling edge takes nothing
  sw      zero, 0(s5)
  WAIT
  li      t1, 1
  bne     s2, t1, fail

  li      TESTNUM, 4              # an edge on pin 1, not enabled: no interrupt, no status
  li      t0, 2
  sw      t0, 0(s5)
  WAIT
  li      t1, 1
  bne     s2, t1, fail
  lw      t2, 16(s5)
  bnez    t2, fail

  li      TESTNUM, 5              # pins 0 and 1 enabled, both rise together: one interrupt, status 3
  sw      zero, 0(s5)
  li      t0, 3
  sw      t0, 12(s5)
  WAIT
  li      t0, 3
  sw      t0, 0(s5)
  WAIT
  li      t1, 2
  bne     s2, t1, fail
  li      t1, 3
  bne     s4, t1, fail

  li      TESTNUM, 8              # nesting: a timer interrupt inside the GPIO handler
  li      s6, 1
  sw      zero, 0(s5)
  WAIT
  li      t0, 1
  sw      t0, 0(s5)
  WAIT
  li      t1, 3
  bne     s2, t1, fail            # the GPIO interrupt was taken
  li      t1, 1
  bne     s9, t1, fail            # and one timer interrupt
  la      t1, handler             # whose mepc is inside the GPIO handler
  bltu    s10, t1, fail
  la      t1, timer_h
  bgeu    s10, t1, fail
  li      s6, 0

  csrci   mstatus, MSTATUS_MIE    # interrupts off before checking

  li      TESTNUM, 6              # every interrupt reported a known mcause (0x8000000B; 0x80000007 for the nested timer)
  bnez    s3, fail

  li      TESTNUM, 7              # nothing left pending: status 0, mip.MEIP and mip.MTIP clear
  lw      t2, 16(s5)
  bnez    t2, fail
  csrr    t2, mip
  li      t1, MIE_MEIE | MIE_MTIE
  and     t2, t2, t1
  bnez    t2, fail

  TEST_PASSFAIL

  .align  2
handler:
  csrr    t5, mcause
  li      t6, 0x80000007
  beq     t5, t6, timer_h
  li      t6, 0x8000000B
  beq     t5, t6, 2f
  addi    s3, s3, 1
2:
  li      t5, GPIO_BASE
  lw      t6, 16(t5)
  mv      s4, t6
  sw      t6, 16(t5)              # write 1 to clear what was seen
  addi    s2, s2, 1
  beqz    s6, 3f
  csrr    s7, mepc                # nest: save the trap state, start the timer, re-enable
  csrr    s8, mstatus
  li      t5, TIMER_BASE
  sw      zero, 4(t5)
  li      t6, 20
  sw      t6, 8(t5)
  sw      zero, 12(t5)
  li      t6, 1                   # enabled, no auto-reload
  sw      t6, 0(t5)
  li      t6, MIE_MEIE | MIE_MTIE
  csrw    mie, t6
  csrsi   mstatus, MSTATUS_MIE
  li      t4, 400
4:
  bnez    s9, 5f                  # the timer interrupt came and went
  addi    t4, t4, -1
  bnez    t4, 4b
5:
  csrci   mstatus, MSTATUS_MIE
  li      t6, MIE_MEIE
  csrw    mie, t6
  csrw    mepc, s7
  csrw    mstatus, s8
3:
  mret

timer_h:
  csrr    s10, mepc
  li      t5, TIMER_BASE
  sw      zero, 0(t5)             # stop the timer
  li      t6, 1
  sw      t6, 16(t5)              # clear the match flag
  addi    s9, s9, 1
  mret

RVTEST_CODE_END

  .data
RVTEST_DATA_BEGIN
  TEST_DATA
RVTEST_DATA_END

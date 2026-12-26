/*
 * sdot4.S — the int8 dot-product instructions (Xbrvdsp: sdot4, sdot4u; custom-2).
 * Written by gen_sdot4.py; edit that, not this file.
 *
 * Expected values from gen_sdot4.py's own model of the definition; the run is also
 * compared with Spike's model in lockstep. Cases: single products and the extreme lane
 * values (-128, 127, 255) in both forms; 60 random pairs of each form; accumulation
 * across 32 bits (the 8 guard bits) and wrap at 40 bits; back-to-back instructions;
 * operands by forwarding and after a load; a read of acc straight behind and one
 * behind; the mixed use with dmac and msu; a hardware loop over lw.a; instructions
 * squashed by a trap (a misaligned load) leave acc alone; illegal custom-2 words trap
 * and change nothing.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define CUSTOM_2 0x5b
#define SDOT4(a, b)    .insn r CUSTOM_2, 0, 0, x0, a, b
#define SDOT4U(a, b)   .insn r CUSTOM_2, 0, 1, x0, a, b
#define DMAC(a, b)     .insn r CUSTOM_0, 0, 1, x0, a, b
#define MSU(a, b)      .insn r CUSTOM_0, 0, 2, x0, a, b
#define ACC_SET(a)     .insn r CUSTOM_0, 0, 4, x0, a, x0
#define ACC_RD(d, sh)  .insn r CUSTOM_0, 1, 0, d, x0, x##sh
#define ACC_RDL(d)     .insn r CUSTOM_0, 3, 0, d, x0, x0
#define ACC_RDX(d)     .insn r CUSTOM_0, 3, 1, d, x0, x0
#define ACC_SETH(a)    .insn r CUSTOM_0, 0, 5, x0, a, x0
#define LP_SETUP(rs)   .insn i CUSTOM_1, 6, x0, rs, 0
#define LP_END         .insn i CUSTOM_1, 7, x0, x0, 0
#define AR_SET(n, rs)  .insn r CUSTOM_1, 0, 0, x##n, rs, x0
#define AR_CFG(n, rs)  .insn r CUSTOM_1, 0, 1, x##n, rs, x0
#define LW_A(rd, n)    .insn i CUSTOM_1, 2, rd, x0, n

RVTEST_RV32U
RVTEST_CODE_BEGIN

  la      t0, handler
  csrw    mtvec, t0
  li      s2, 0                   # traps taken

  .option push
  .option norvc                   # the handler skips 4-byte instructions

  # Case 2: the extreme lane values, one pair at a time, each from a cleared acc
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00010000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff0200
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000200
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00004100
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000100
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff0200
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0000fc04
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe04
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbf82
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000200
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe04
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000004
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000082
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000002
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00004100
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbf82
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000082
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00004006
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbfff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000002
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00004001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbfff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00007f03
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff81ff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000080
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000002
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x00000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x80808080
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000100
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0xffffffff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000002
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x01ff80fe
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00004001
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x80ff7f01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff81ff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0xff000000
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x000000ff
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x7f80807f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0000fe02
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x00000000
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff0000
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0000fe00
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe00
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbf00
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff80
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff80
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff80
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80808080
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff00
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff0200
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0000fc04
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe04
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbf82
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffe0200
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0001fa04
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffc04
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff7e82
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xffffffff
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffec100
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00013c82
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffd82
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbd06
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00003eff
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x01ff80fe
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbf01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff0080
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0000fd81
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbfff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe03
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff80
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x80ff7f01
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff80ff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff8080
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00007e81
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x000000ff
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff8080
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0xff000000
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00007e81
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff8080
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00007e81
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x000000ff
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x000000ff
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00007e81
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x00000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x00000000
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffff0100
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x7f7f7f7f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0x0000fd02
  bne     a0, t2, fail
  li      t2, 0x00000000
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0xffffffff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x01ff80fe
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffbf01
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x80ff7f01
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffffff
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0xff000000
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x000000ff
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xffffff81
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail
  ACC_SET(x0)
  li      t0, 0x7f80807f
  li      t1, 0x7f80807f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t2, 0xfffffe02
  bne     a0, t2, fail
  li      t2, 0xffffffff
  bne     a1, t2, fail

  # Case 3: 60 random pairs of each form, accumulating, acc read after each
  li      TESTNUM, 3
  ACC_SET(x0)
  li      t0, 0xfc0f3f52
  li      t1, 0xf8832cf9
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00000163
  bne     a0, t2, fail
  li      t0, 0x40d7a600
  li      t1, 0x7831a6b6
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00000e2e
  bne     a0, t2, fail
  li      t0, 0x98a960f6
  li      t1, 0x6e462c37
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffd80e
  bne     a0, t2, fail
  li      t0, 0x75389c6c
  li      t1, 0x92266a2d
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x000001ac
  bne     a0, t2, fail
  li      t0, 0x7e35cade
  li      t1, 0x11ed6849
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffe679
  bne     a0, t2, fail
  li      t0, 0x41dceb38
  li      t1, 0x519886ef
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff2df4
  bne     a0, t2, fail
  li      t0, 0xc7b4c136
  li      t1, 0x15c9988b
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff3a85
  bne     a0, t2, fail
  li      t0, 0xe2275b68
  li      t1, 0x73b05053
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffd203
  bne     a0, t2, fail
  li      t0, 0x6c030cdd
  li      t1, 0xd0fc59f3
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffc3aa
  bne     a0, t2, fail
  li      t0, 0x53ef35ab
  li      t1, 0xd716599c
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff9a8a
  bne     a0, t2, fail
  li      t0, 0x346f8f97
  li      t1, 0x05f3e61f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff94ae
  bne     a0, t2, fail
  li      t0, 0xb0eec3fa
  li      t1, 0xc4003287
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff1b5a
  bne     a0, t2, fail
  li      t0, 0x612462b8
  li      t1, 0x8439ab84
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffef6b8
  bne     a0, t2, fail
  li      t0, 0x5528dd4b
  li      t1, 0x5c896fd7
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff567c
  bne     a0, t2, fail
  li      t0, 0x3abd83e6
  li      t1, 0xaa27e609
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff4493
  bne     a0, t2, fail
  li      t0, 0xb51e6f48
  li      t1, 0x1a25e452
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff6637
  bne     a0, t2, fail
  li      t0, 0x50702350
  li      t1, 0x32ebe37a
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff8ed0
  bne     a0, t2, fail
  li      t0, 0x34a21ad0
  li      t1, 0xbc49c726
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffc848
  bne     a0, t2, fail
  li      t0, 0x561ddcd0
  li      t1, 0x07f42280
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffdc7e
  bne     a0, t2, fail
  li      t0, 0x16272eb6
  li      t1, 0xe4000ec7
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffb414
  bne     a0, t2, fail
  li      t0, 0x24e74ccb
  li      t1, 0x36ebdad3
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffbbc2
  bne     a0, t2, fail
  li      t0, 0x20a95447
  li      t1, 0xdbee0240
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffbda8
  bne     a0, t2, fail
  li      t0, 0xe989552b
  li      t1, 0x5980d6ab
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffd4f0
  bne     a0, t2, fail
  li      t0, 0xaccf2daa
  li      t1, 0xf06157ab
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffef78
  bne     a0, t2, fail
  li      t0, 0xb36a0978
  li      t1, 0xfb9a2377
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffffc0
  bne     a0, t2, fail
  li      t0, 0x46d23c49
  li      t1, 0xf472d5ac
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x000037f4
  bne     a0, t2, fail
  li      t0, 0x11ed22de
  li      t1, 0x6cd02288
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00005724
  bne     a0, t2, fail
  li      t0, 0xfac2b330
  li      t1, 0x6b9b707d
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000d8d8
  bne     a0, t2, fail
  li      t0, 0xc1b2656d
  li      t1, 0x09a694a6
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000a11f
  bne     a0, t2, fail
  li      t0, 0xce076a20
  li      t1, 0x3b635316
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000f86c
  bne     a0, t2, fail
  li      t0, 0x3457570d
  li      t1, 0xe6d6bed4
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000cc34
  bne     a0, t2, fail
  li      t0, 0x6b075c7e
  li      t1, 0xdc65afaf
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00007af1
  bne     a0, t2, fail
  li      t0, 0xcbd8657c
  li      t1, 0x4c6cb1a5
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00000f16
  bne     a0, t2, fail
  li      t0, 0xb047a083
  li      t1, 0x7635b3a9
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00001244
  bne     a0, t2, fail
  li      t0, 0x352616a3
  li      t1, 0xa06feefa
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00000f80
  bne     a0, t2, fail
  li      t0, 0x701b14c8
  li      t1, 0xa5943d6d
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00003638
  bne     a0, t2, fail
  li      t0, 0xee5170bf
  li      t1, 0x93d5c155
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffff22
  bne     a0, t2, fail
  li      t0, 0x3aa10692
  li      t1, 0x36c335ef
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffdc8d
  bne     a0, t2, fail
  li      t0, 0x142d4e92
  li      t1, 0xe26f5116
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffffcf2
  bne     a0, t2, fail
  li      t0, 0xe1d61348
  li      t1, 0xa3b85c69
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff9361
  bne     a0, t2, fail
  li      t0, 0x57f35286
  li      t1, 0xb96e1359
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff5156
  bne     a0, t2, fail
  li      t0, 0xfdce8afd
  li      t1, 0xe753208d
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff1b04
  bne     a0, t2, fail
  li      t0, 0x2daa67c8
  li      t1, 0x009fdfba
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff3da3
  bne     a0, t2, fail
  li      t0, 0x13ec492a
  li      t1, 0x1c89386b
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffef389
  bne     a0, t2, fail
  li      t0, 0x355343bc
  li      t1, 0x7d4f6827
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff37e3
  bne     a0, t2, fail
  li      t0, 0x3f8824fd
  li      t1, 0x9542f06b
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffa81d
  bne     a0, t2, fail
  li      t0, 0x96cc7144
  li      t1, 0xf3c0dfc6
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff9c86
  bne     a0, t2, fail
  li      t0, 0xc04440a4
  li      t1, 0xc7479c78
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffb882
  bne     a0, t2, fail
  li      t0, 0x81765687
  li      t1, 0x65123537
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff8682
  bne     a0, t2, fail
  li      t0, 0x7254da16
  li      t1, 0x21e4057f
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff9b30
  bne     a0, t2, fail
  li      t0, 0xa8996ff4
  li      t1, 0xb184e4aa
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffe020
  bne     a0, t2, fail
  li      t0, 0xb6dd09d6
  li      t1, 0xd8056409
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffd30b
  bne     a0, t2, fail
  li      t0, 0xfa4faf4d
  li      t1, 0x1c1b66ea
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffb3d4
  bne     a0, t2, fail
  li      t0, 0x3a52fc1a
  li      t1, 0x9ba84aae
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffc146
  bne     a0, t2, fail
  li      t0, 0xda9d5472
  li      t1, 0x07e35b21
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffff801
  bne     a0, t2, fail
  li      t0, 0xe47ca3c6
  li      t1, 0x442cb92c
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00003eb4
  bne     a0, t2, fail
  li      t0, 0xe62791e4
  li      t1, 0xc03bf5bb
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00005a82
  bne     a0, t2, fail
  li      t0, 0x77f9716c
  li      t1, 0xae626927
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000d283
  bne     a0, t2, fail
  li      t0, 0x716d59a3
  li      t1, 0xc66ae1db
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000e8b5
  bne     a0, t2, fail
  li      t0, 0x78abfc20
  li      t1, 0x4dd5abf8
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00009b68
  bne     a0, t2, fail
  li      t0, 0x8d6c9ba4
  li      t1, 0x9b6205b9
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x000109aa
  bne     a0, t2, fail
  li      t0, 0xc405981c
  li      t1, 0x4de7835a
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x000103c1
  bne     a0, t2, fail
  li      t0, 0xb7ae6b29
  li      t1, 0x3a608226
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000a5e3
  bne     a0, t2, fail
  li      t0, 0x9bda396b
  li      t1, 0x939b67cc
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00000f15
  bne     a0, t2, fail
  li      t0, 0x28432a7e
  li      t1, 0x4c440bd1
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x0000176d
  bne     a0, t2, fail
  li      t0, 0xc429a497
  li      t1, 0xf51ee15a
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00003509
  bne     a0, t2, fail
  li      t0, 0x96005863
  li      t1, 0xbdfbca9b
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00001728
  bne     a0, t2, fail
  li      t0, 0xa4fb3f44
  li      t1, 0xb5d53d2d
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffd7ea
  bne     a0, t2, fail
  li      t0, 0xe78281ce
  li      t1, 0x7cb6c88d
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0x00002278
  bne     a0, t2, fail
  li      t0, 0x534083f7
  li      t1, 0x46c7d3a1
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffb83a
  bne     a0, t2, fail
  li      t0, 0xe114f4d4
  li      t1, 0xf75040ba
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffc899
  bne     a0, t2, fail
  li      t0, 0xf9040ef6
  li      t1, 0x56183ed7
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffff89d
  bne     a0, t2, fail
  li      t0, 0xbbbc0624
  li      t1, 0x34f5db86
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffdb7f
  bne     a0, t2, fail
  li      t0, 0x204d74a5
  li      t1, 0xf6edd0c1
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff962d
  bne     a0, t2, fail
  li      t0, 0x40c68a0c
  li      t1, 0x52e7b3ee
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffd2fd
  bne     a0, t2, fail
  li      t0, 0x85bfa226
  li      t1, 0xf6ab9752
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff581a
  bne     a0, t2, fail
  li      t0, 0x96e957fe
  li      t1, 0x89ec676f
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffad4f
  bne     a0, t2, fail
  li      t0, 0xd5b5a5ed
  li      t1, 0xfa9459f2
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff885c
  bne     a0, t2, fail
  li      t0, 0x2e1ce011
  li      t1, 0x0c2f1e62
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff926a
  bne     a0, t2, fail
  li      t0, 0xc85756d6
  li      t1, 0xad5b6ebf
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff5f1d
  bne     a0, t2, fail
  li      t0, 0xa13e8c53
  li      t1, 0xd1ce382d
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff59a9
  bne     a0, t2, fail
  li      t0, 0xa7429d17
  li      t1, 0x7245178c
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffb980
  bne     a0, t2, fail
  li      t0, 0x4e4b0b40
  li      t1, 0xd97efc82
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffffb2dc
  bne     a0, t2, fail
  li      t0, 0xc28d617a
  li      t1, 0xdeabbae2
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff4175
  bne     a0, t2, fail
  li      t0, 0xefcfd7a6
  li      t1, 0x2eefaf66
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff2ac5
  bne     a0, t2, fail
  li      t0, 0x5b5da446
  li      t1, 0x8e98618b
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffefa9d
  bne     a0, t2, fail
  li      t0, 0x2fe994a5
  li      t1, 0xbba41e6a
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffec3e0
  bne     a0, t2, fail
  li      t0, 0xb7d68a8e
  li      t1, 0x8a3ac7da
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffe6c34
  bne     a0, t2, fail
  li      t0, 0x74ca55cb
  li      t1, 0xd5cf720a
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffe86d6
  bne     a0, t2, fail
  li      t0, 0x8521a46a
  li      t1, 0x7bc3f70b
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffebdaa
  bne     a0, t2, fail
  li      t0, 0x5cf6446e
  li      t1, 0x5c143352
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xffff0eba
  bne     a0, t2, fail
  li      t0, 0x1fffa392
  li      t1, 0x0684accd
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffe415e
  bne     a0, t2, fail
  li      t0, 0x8adaa61b
  li      t1, 0xfe81afa9
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffe6871
  bne     a0, t2, fail
  li      t0, 0x352dc672
  li      t1, 0x81b8bf96
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffde004
  bne     a0, t2, fail
  li      t0, 0xf06b1333
  li      t1, 0xb5de5b2a
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffde59d
  bne     a0, t2, fail
  li      t0, 0x85d910eb
  li      t1, 0xaabd5f8e
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffd1d6e
  bne     a0, t2, fail
  li      t0, 0x42a255e3
  li      t1, 0x941da325
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcd3de
  bne     a0, t2, fail
  li      t0, 0xb0c495f0
  li      t1, 0x5f52e5b4
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcfcff
  bne     a0, t2, fail
  li      t0, 0xf4352aca
  li      t1, 0x74a8e26e
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcc937
  bne     a0, t2, fail
  li      t0, 0x58ea72e3
  li      t1, 0x860adb68
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcf429
  bne     a0, t2, fail
  li      t0, 0x8e586f0a
  li      t1, 0xd7b19845
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcc0dd
  bne     a0, t2, fail
  li      t0, 0xc1ca2e97
  li      t1, 0x000f8687
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc6f68
  bne     a0, t2, fail
  li      t0, 0x85115ec6
  li      t1, 0x5cae390c
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc4ff8
  bne     a0, t2, fail
  li      t0, 0xa1644097
  li      t1, 0xbdf53148
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc5841
  bne     a0, t2, fail
  li      t0, 0x9c4b684b
  li      t1, 0x2e557437
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc9e6d
  bne     a0, t2, fail
  li      t0, 0x87cc2a59
  li      t1, 0x53f8546c
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcf726
  bne     a0, t2, fail
  li      t0, 0x928f8cab
  li      t1, 0x18cf60b1
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcf132
  bne     a0, t2, fail
  li      t0, 0xe732fdea
  li      t1, 0x8d87611b
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcea56
  bne     a0, t2, fail
  li      t0, 0x35c898f5
  li      t1, 0x12f40799
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcf245
  bne     a0, t2, fail
  li      t0, 0x9a274e7c
  li      t1, 0x9fe6b090
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc6555
  bne     a0, t2, fail
  li      t0, 0x5390a8f2
  li      t1, 0x3b98ab01
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcc320
  bne     a0, t2, fail
  li      t0, 0x6f9d7541
  li      t1, 0xfb8828a3
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc7208
  bne     a0, t2, fail
  li      t0, 0x6cea01ed
  li      t1, 0xe1412e14
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc5e10
  bne     a0, t2, fail
  li      t0, 0x4bf017fd
  li      t1, 0x9d6f0a87
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc3270
  bne     a0, t2, fail
  li      t0, 0x4600e3f4
  li      t1, 0x1ba7e8a2
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc40f2
  bne     a0, t2, fail
  li      t0, 0x19f2a46c
  li      t1, 0x6d665e97
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcbbef
  bne     a0, t2, fail
  li      t0, 0x1a371ea5
  li      t1, 0x0821aca3
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffcdb0d
  bne     a0, t2, fail
  li      t0, 0xaca524f2
  li      t1, 0xb033e0b5
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc7ac6
  bne     a0, t2, fail
  li      t0, 0xb3a318c9
  li      t1, 0x498725af
  SDOT4(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffca5a5
  bne     a0, t2, fail
  li      t0, 0x0ed123a0
  li      t1, 0x81aa8706
  SDOT4U(t0, t1)
  ACC_RDL(a0)
  li      t2, 0xfffc4bb2
  bne     a0, t2, fail
  li      TESTNUM, 3
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0xfffc4bb2
  bne     a0, t1, fail
  li      t1, 0xffffffff
  bne     a1, t1, fail

  # Case 4: across 32 bits (guard bits), and wrap at 40 bits
  li      TESTNUM, 4
  li      t0, 0x7ffffff0
  ACC_SET(t0)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  li      TESTNUM, 4
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x8005e808
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail
  li      t0, 0x7f
  ACC_SETH(t0)                    # acc[39:32] = 0x7f
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  li      t0, 0xffffffff
  li      t1, 0x80808080
  SDOT4U(t0, t1)
  li      TESTNUM, 4
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x7ffbf208
  bne     a0, t1, fail
  li      t1, 0x0000007f
  bne     a1, t1, fail
  li      t0, 0x7f
  ACC_SETH(t0)
  li      t0, -1
  ACC_SET(t0)
  ACC_SETH(zero)
  li      t0, 0x7f7f7f7f
  li      t1, 0x7f7f7f7f
  SDOT4(t0, t1)
  SDOT4(t0, t1)
  SDOT4(t0, t1)
  li      TESTNUM, 4
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x0002f40b
  bne     a0, t1, fail
  li      t1, 0x00000001
  bne     a1, t1, fail

  # Case 5: back to back, the second reading the first's result register, then a load-use
  li      TESTNUM, 5
  la      t3, tdat
  ACC_SET(x0)
  li      t0, 0x03020100
  li      t1, 0x0a0b0c0d
  SDOT4(t0, t1)
  addi    t0, t0, 0x111           # forwarded from EX into the next sdot4
  SDOT4(t0, t1)
  lw      t4, 0(t3)               # 0x81ff7f01, used by the sdot4u behind it
  SDOT4U(t4, t1)
  lw      t5, 4(t3)               # 0xfe02fd03 as the b operand
  SDOT4(t4, t5)
  SDOT4U(t4, t5)
  SDOT4(t5, t5)
  li      TESTNUM, 5
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x00001687
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail

  # Case 6: acc.rd straight behind, and one behind, an sdot4 (a one-cycle hold in the first case)
  li      TESTNUM, 6
  ACC_SET(x0)
  li      t0, 0x04030201
  li      t1, 0x01010101
  SDOT4(t0, t1)
  ACC_RD(a0, 0)
  addi    a2, a0, 1               # uses the read at once
  li      t2, 11
  bne     a2, t2, fail
  SDOT4U(t0, t1)
  li      a5, 5
  ACC_RD(a0, 0)
  li      t2, 20
  bne     a0, t2, fail
  SDOT4(t0, t1)
  ACC_RD(a0, 2)                   # (30 + 2) >> 2 = 8
  li      t2, 8
  bne     a0, t2, fail

  # Case 7: with dmac and msu in the same stream
  li      TESTNUM, 7
  ACC_SET(x0)
  li      t0, 0x00030002
  li      t1, 0x00050007
  DMAC(t0, t1)                    # 2*7 + 3*5 = 29
  li      t0, 0x01010101
  SDOT4(t0, t0)                   # +4
  MSU(t1, t1)                     # - 49
  SDOT4U(t0, t0)                  # +4
  li      TESTNUM, 7
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0xfffffff4
  bne     a0, t1, fail
  li      t1, 0xffffffff
  bne     a1, t1, fail

  # Case 8: a hardware loop over lw.a: dot product of two 64-byte vectors, 16 words each
  li      TESTNUM, 8
  la      t2, va
  AR_SET(0, t2)
  la      t2, vb
  AR_SET(1, t2)
  li      t0, 4
  AR_CFG(0, t0)
  AR_CFG(1, t0)
  ACC_SET(x0)
  li      t0, 16
  LP_SETUP(t0)
  LW_A(a1, 0)
  LW_A(a2, 1)
  SDOT4(a1, a2)
  LP_END
  li      TESTNUM, 8
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0xffffd71c
  bne     a0, t1, fail
  li      t1, 0xffffffff
  bne     a1, t1, fail
  la      t2, va
  AR_SET(0, t2)
  la      t2, vb
  AR_SET(1, t2)
  ACC_SET(x0)
  li      t0, 16
  LP_SETUP(t0)
  LW_A(a1, 0)
  LW_A(a2, 1)
  SDOT4U(a1, a2)
  LP_END
  li      TESTNUM, 8
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x0000501c
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail

  # Case 9: an sdot4 behind a load that traps (misaligned) is squashed and leaves acc alone
  li      TESTNUM, 9
  ACC_SET(x0)
  la      t3, tdat
  li      t0, 0x01010101
  lw      a1, 2(t3)
  SDOT4(t0, t0)
  lw      a1, 2(t3)
  SDOT4U(t0, t0)
  li      t1, 2
  bne     s2, t1, fail
  li      TESTNUM, 9
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x00000000
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail
  SDOT4(t0, t0)                   # and a real one still works
  li      TESTNUM, 9
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x00000004
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail

  # Case 10: illegal custom-2 words trap and change nothing
  li      TESTNUM, 10
  li      s2, 0
  .insn r CUSTOM_2, 0, 2, x0, t0, t0     # funct7 2
  nop
  .insn r CUSTOM_2, 0, 1, x5, t0, t0     # sdot4u with rd != 0
  nop
  .insn r CUSTOM_2, 1, 0, x0, t0, t0     # funct3 1
  nop
  .insn r CUSTOM_2, 0, 0x41, x0, t0, t0  # funct7 bit 6 (a loop-end form: not defined here)
  nop
  li      t1, 4
  bne     s2, t1, fail
  li      TESTNUM, 10
  ACC_RDL(a0)
  ACC_RDX(a1)
  li      t1, 0x00000004
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail

  .option pop
  TEST_PASSFAIL

  .align 2
handler:                          # skip the trapping instruction and the next one
  csrr    t6, mepc
  addi    t6, t6, 8
  csrw    mepc, t6
  addi    s2, s2, 1
  mret

RVTEST_CODE_END

  .data
RVTEST_DATA_BEGIN
  TEST_DATA
  .align 4
tdat:
  .word 0x81ff7f01
  .word 0xfe02fd03
  .align 6
va:
  .word 0x6d725c97
  .word 0x8ccd39a7
  .word 0x8bb6f8b5
  .word 0x654a2b52
  .word 0xaf9f8640
  .word 0xa2535a40
  .word 0xee505d4c
  .word 0x599aef28
  .word 0x70e75cb7
  .word 0xdec52401
  .word 0x25eec5c9
  .word 0xa8d12a6f
  .word 0x8e09849d
  .word 0x5d7e2b1a
  .word 0x3a7ee232
  .word 0x2df03aa9
  .align 6
vb:
  .word 0x43891652
  .word 0x3a237c7e
  .word 0xec64a0bc
  .word 0x5482d0b0
  .word 0xbb40ef26
  .word 0xf21f7768
  .word 0xab6076a7
  .word 0x76ab219f
  .word 0x277be012
  .word 0xc13915bc
  .word 0xd0c1c9ec
  .word 0x0d0d8555
  .word 0x118d3b60
  .word 0x8f47e3f5
  .word 0xaef982e5
  .word 0xc3368ed2
RVTEST_DATA_END

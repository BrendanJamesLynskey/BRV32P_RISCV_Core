#!/usr/bin/env python3
"""gen_sdot4.py — write tests/directed/sdot4.S, the directed test of the int8 dot-product
instructions (Xbrvdsp sdot4 and sdot4u, custom-2; rtl/core/dsp_unit.v).

The expected values come from the model below, which is written from the definition
(acc += sum over four byte lanes of a[i] * b[i]; b signed; a signed for sdot4, unsigned for
sdot4u; acc 40-bit, wrapping), not from the RTL or from Spike's model. Run it after changing the cases:
    python3 tests/directed/gen_sdot4.py > tests/directed/sdot4.S
    python3 tests/directed/gen_sdot4.py --check     (CI: the committed file is what this writes)
Branch sdot4-sim only: simulation, not for merge.
"""
import random
import sys

M32 = (1 << 32) - 1


def s8(v):
    v &= 0xFF
    return v - 256 if v >= 128 else v


def lanes(x):
    return [(x >> (8 * i)) & 0xFF for i in range(4)]


def dot(a, b, unsigned):
    return sum((la if unsigned else s8(la)) * s8(lb) for la, lb in zip(lanes(a), lanes(b)))


def wrap40(v):
    v &= (1 << 40) - 1
    return v - (1 << 40) if v >> 39 else v


def sat32(v):
    return max(-(1 << 31), min((1 << 31) - 1, v))


def hexs(v):
    return f"0x{v & M32:08x}"


out = []
w = out.append
rnd = random.Random(0x5D074)

w("""/*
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
""")


def check_acc(n, acc):
    """read the low 32 bits and the top 8 and compare"""
    w(f"  li      TESTNUM, {n}")
    w("  ACC_RDL(a0)")
    w("  ACC_RDX(a1)")
    w(f"  li      t1, {hexs(acc)}")
    w("  bne     a0, t1, fail")
    w(f"  li      t1, {hexs(acc >> 32)}")
    w("  bne     a1, t1, fail")


def op(unsigned, ra, rb):
    w(f"  {'SDOT4U' if unsigned else 'SDOT4'}({ra}, {rb})")


acc = 0
n = 2
w("  # Case 2: the extreme lane values, one pair at a time, each from a cleared acc")
EXT = [0x00000000, 0x80808080, 0x7F7F7F7F, 0xFFFFFFFF, 0x01FF80FE, 0x80FF7F01, 0xFF000000, 0x000000FF, 0x7F80807F]
for u in (False, True):
    for a in EXT:
        for b in EXT:
            w("  ACC_SET(x0)")
            w(f"  li      t0, {hexs(a)}")
            w(f"  li      t1, {hexs(b)}")
            op(u, "t0", "t1")
            acc = wrap40(dot(a, b, u))
            w("  ACC_RDL(a0)")
            w("  ACC_RDX(a1)")
            w(f"  li      t2, {hexs(acc)}")
            w("  bne     a0, t2, fail")
            w(f"  li      t2, {hexs(acc >> 32)}")
            w("  bne     a1, t2, fail")

w("\n  # Case 3: 60 random pairs of each form, accumulating, acc read after each")
w("  li      TESTNUM, 3")
w("  ACC_SET(x0)")
acc = 0
for i in range(120):
    u = i % 2 == 1
    a, b = rnd.getrandbits(32), rnd.getrandbits(32)
    w(f"  li      t0, {hexs(a)}")
    w(f"  li      t1, {hexs(b)}")
    op(u, "t0", "t1")
    acc = wrap40(acc + dot(a, b, u))
    w("  ACC_RDL(a0)")
    w(f"  li      t2, {hexs(acc)}")
    w("  bne     a0, t2, fail")
check_acc(3, acc)

w("\n  # Case 4: across 32 bits (guard bits), and wrap at 40 bits")
w("  li      TESTNUM, 4")
w("  li      t0, 0x7ffffff0")
w("  ACC_SET(t0)")
acc = 0x7FFFFFF0
for _ in range(6):
    w("  li      t0, 0x7f7f7f7f")
    w("  li      t1, 0x7f7f7f7f")
    op(False, "t0", "t1")
    acc = wrap40(acc + dot(0x7F7F7F7F, 0x7F7F7F7F, False))
check_acc(4, acc)
w("  li      t0, 0x7f")
w("  ACC_SETH(t0)                    # acc[39:32] = 0x7f")
acc = wrap40((0x7F << 32) | (acc & M32))
for _ in range(5):
    w("  li      t0, 0xffffffff")
    w("  li      t1, 0x80808080")
    op(True, "t0", "t1")             # 4 * 255 * -128 = -130560 each
    acc = wrap40(acc + dot(0xFFFFFFFF, 0x80808080, True))
check_acc(4, acc)
w("  li      t0, 0x7f")
w("  ACC_SETH(t0)")
w("  li      t0, -1")
w("  ACC_SET(t0)")
w("  ACC_SETH(zero)")                # acc = 0x00_ffffffff after set -1 (sext) then seth 0
acc = wrap40(0xFFFFFFFF)
w("  li      t0, 0x7f7f7f7f")
w("  li      t1, 0x7f7f7f7f")
for _ in range(3):
    op(False, "t0", "t1")
    acc = wrap40(acc + dot(0x7F7F7F7F, 0x7F7F7F7F, False))
check_acc(4, acc)

w("\n  # Case 5: back to back, the second reading the first's result register, then a load-use")
w("  li      TESTNUM, 5")
w("  la      t3, tdat")
w("  ACC_SET(x0)")
acc = 0
w("  li      t0, 0x03020100")
w("  li      t1, 0x0a0b0c0d")
w("  SDOT4(t0, t1)")
acc += dot(0x03020100, 0x0A0B0C0D, False)
w("  addi    t0, t0, 0x111           # forwarded from EX into the next sdot4")
w("  SDOT4(t0, t1)")
acc += dot(0x03020100 + 0x111, 0x0A0B0C0D, False)
w("  lw      t4, 0(t3)               # 0x81ff7f01, used by the sdot4u behind it")
w("  SDOT4U(t4, t1)")
acc += dot(0x81FF7F01, 0x0A0B0C0D, True)
w("  lw      t5, 4(t3)               # 0xfe02fd03 as the b operand")
w("  SDOT4(t4, t5)")
acc += dot(0x81FF7F01, 0xFE02FD03, False)
w("  SDOT4U(t4, t5)")
acc += dot(0x81FF7F01, 0xFE02FD03, True)
w("  SDOT4(t5, t5)")
acc += dot(0xFE02FD03, 0xFE02FD03, False)
acc = wrap40(acc)
check_acc(5, acc)

w("\n  # Case 6: acc.rd straight behind, and one behind, an sdot4 (a one-cycle hold in the first case)")
w("  li      TESTNUM, 6")
w("  ACC_SET(x0)")
w("  li      t0, 0x04030201")
w("  li      t1, 0x01010101")
w("  SDOT4(t0, t1)")
w("  ACC_RD(a0, 0)")
w("  addi    a2, a0, 1               # uses the read at once")
w(f"  li      t2, {10 + 1}")
w("  bne     a2, t2, fail")
w("  SDOT4U(t0, t1)")
w("  li      a5, 5")
w("  ACC_RD(a0, 0)")
w("  li      t2, 20")
w("  bne     a0, t2, fail")
w("  SDOT4(t0, t1)")
w("  ACC_RD(a0, 2)                   # (30 + 2) >> 2 = 8")
w("  li      t2, 8")
w("  bne     a0, t2, fail")
acc = 30

w("\n  # Case 7: with dmac and msu in the same stream")
w("  li      TESTNUM, 7")
w("  ACC_SET(x0)")
w("  li      t0, 0x00030002")
w("  li      t1, 0x00050007")
w("  DMAC(t0, t1)                    # 2*7 + 3*5 = 29")
w("  li      t0, 0x01010101")
w("  SDOT4(t0, t0)                   # +4")
w("  MSU(t1, t1)                     # - 49")
w("  SDOT4U(t0, t0)                  # +4")
acc = 29 + 4 - 49 + 4
check_acc(7, acc)

w("\n  # Case 8: a hardware loop over lw.a: dot product of two 64-byte vectors, 16 words each")
w("  li      TESTNUM, 8")
va = [rnd.getrandbits(32) for _ in range(16)]
vb = [rnd.getrandbits(32) for _ in range(16)]
w("  la      t2, va")
w("  AR_SET(0, t2)")
w("  la      t2, vb")
w("  AR_SET(1, t2)")
w("  li      t0, 4")
w("  AR_CFG(0, t0)")
w("  AR_CFG(1, t0)")
w("  ACC_SET(x0)")
w("  li      t0, 16")
w("  LP_SETUP(t0)")
w("  LW_A(a1, 0)")
w("  LW_A(a2, 1)")
w("  SDOT4(a1, a2)")
w("  LP_END")
acc = wrap40(sum(dot(x, y, False) for x, y in zip(va, vb)))
check_acc(8, acc)
w("  la      t2, va")
w("  AR_SET(0, t2)")
w("  la      t2, vb")
w("  AR_SET(1, t2)")
w("  ACC_SET(x0)")
w("  li      t0, 16")
w("  LP_SETUP(t0)")
w("  LW_A(a1, 0)")
w("  LW_A(a2, 1)")
w("  SDOT4U(a1, a2)")
w("  LP_END")
acc = wrap40(sum(dot(x, y, True) for x, y in zip(va, vb)))
check_acc(8, acc)

w("\n  # Case 9: an sdot4 behind a load that traps (misaligned) is squashed and leaves acc alone")
w("  li      TESTNUM, 9")
w("  ACC_SET(x0)")
w("  la      t3, tdat")
w("  li      t0, 0x01010101")
w("  lw      a1, 2(t3)")
w("  SDOT4(t0, t0)")
w("  lw      a1, 2(t3)")
w("  SDOT4U(t0, t0)")
w("  li      t1, 2")
w("  bne     s2, t1, fail")
check_acc(9, 0)
w("  SDOT4(t0, t0)                   # and a real one still works")
check_acc(9, 4)

w("\n  # Case 10: illegal custom-2 words trap and change nothing")
w("  li      TESTNUM, 10")
w("  li      s2, 0")
w("  .insn r CUSTOM_2, 0, 2, x0, t0, t0     # funct7 2")
w("  nop")
w("  .insn r CUSTOM_2, 0, 1, x5, t0, t0     # sdot4u with rd != 0")
w("  nop")
w("  .insn r CUSTOM_2, 1, 0, x0, t0, t0     # funct3 1")
w("  nop")
w("  .insn r CUSTOM_2, 0, 0x41, x0, t0, t0  # funct7 bit 6 (a loop-end form: not defined here)")
w("  nop")
w("  li      t1, 4")
w("  bne     s2, t1, fail")
check_acc(10, 4)

w("""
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
va:""")
for x in va:
    w(f"  .word {hexs(x)}")
w("  .align 6\nvb:")
for x in vb:
    w(f"  .word {hexs(x)}")
w("RVTEST_DATA_END")

text = "\n".join(out) + "\n"
if "--check" in sys.argv:
    import os
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sdot4.S")
    if open(path).read() != text:
        sys.exit("sdot4.S is not what gen_sdot4.py writes: run python3 tests/directed/gen_sdot4.py > tests/directed/sdot4.S")
    print("sdot4.S: up to date")
else:
    sys.stdout.write(text)

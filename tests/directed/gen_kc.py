#!/usr/bin/env python3
"""gen_kc.py — write tests/directed/kc.S, the directed test of the Keccak
instructions (Xbrvdsp kc.wr, kc.rdl, kc.rdh, kc.perm; rtl/core/keccak_unit.v).

The expected values come from the Keccak-f[1600] below (FIPS 202's five
steps, written from the standard). Run it after changing the cases:
    python3 tests/directed/gen_kc.py > tests/directed/kc.S
    python3 tests/directed/gen_kc.py --check     (CI: the committed file is what this writes)
"""
import sys

RC = [0x0000000000000001, 0x0000000000008082, 0x800000000000808a, 0x8000000080008000,
      0x000000000000808b, 0x0000000080000001, 0x8000000080008081, 0x8000000000008009,
      0x000000000000008a, 0x0000000000000088, 0x0000000080008009, 0x000000008000000a,
      0x000000008000808b, 0x800000000000008b, 0x8000000000008089, 0x8000000000008003,
      0x8000000000008002, 0x8000000000000080, 0x000000000000800a, 0x800000008000000a,
      0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008]
M = (1 << 64) - 1


def rol(v, n):
    return ((v << n) | (v >> (64 - n))) & M if n else v


def keccak_f(a):
    a = list(a)
    rot = [0] * 25
    x, y = 1, 0
    for t in range(24):
        rot[x + 5 * y] = ((t + 1) * (t + 2) // 2) % 64
        x, y = y, (2 * x + 3 * y) % 5
    for r in range(24):
        c = [a[x] ^ a[x + 5] ^ a[x + 10] ^ a[x + 15] ^ a[x + 20] for x in range(5)]
        a = [a[i] ^ c[(i % 5 + 4) % 5] ^ rol(c[(i % 5 + 1) % 5], 1) for i in range(25)]
        b = [0] * 25
        for x in range(5):
            for y in range(5):
                b[y + 5 * ((2 * x + 3 * y) % 5)] = rol(a[x + 5 * y], rot[x + 5 * y])
        a = [b[i] ^ (~b[(i % 5 + 1) % 5 + 5 * (i // 5)] & b[(i % 5 + 2) % 5 + 5 * (i // 5)]) for i in range(25)]
        a[0] ^= RC[r]
    return a


# Keccak-f[1600] of the zero state: its first lane is the known F1258F7940E1DDE7
assert keccak_f([0] * 25)[0] == 0xF1258F7940E1DDE7

out = []
w = out.append


def check_lane(lane, v, rl="a0", rh="a1"):
    """read both halves of a lane and compare"""
    w(f"  KC_RDL({rl}, {lane})")
    w(f"  KC_RDH({rh}, {lane})")
    w(f"  li      t1, 0x{v & 0xFFFFFFFF:08x}")
    w(f"  bne     {rl}, t1, fail")
    w(f"  li      t1, 0x{v >> 32:08x}")
    w(f"  bne     {rh}, t1, fail")


w("""/*
 * kc.S — the Keccak instructions (Xbrvdsp: kc.wr, kc.rdl, kc.rdh, kc.perm).
 * Written by gen_kc.py; edit that, not this file.
 *
 * Expected values from gen_kc.py's Keccak-f[1600] (FIPS 202); the run is
 * also compared with Spike's model in lockstep. Cases: the reset state (all
 * zero); every lane written and read back, each read straight behind its
 * write; Keccak-f[1600] of the zero state (all 25 lanes); two kc.perm back to
 * back; a kc.rdl straight behind a kc.perm, its result used by the next
 * instruction; a kc.wr straight before a kc.perm, its operands forwarded
 * from the instruction before and from a load; kc.wr behind loads that trap,
 * which must not take effect; illegal lane numbers; a store straight before
 * a kc.perm and a load that misses straight behind it, and a kc.perm
 * followed by a multiply and a division.
 */

#include "riscv_test.h"
#include "test_macros.h"

#define CUSTOM_0 0x0b
#define KC_WR(lane, lo, hi) .insn r CUSTOM_0, 7, 0, x ## lane, lo, hi
#define KC_RDL(rd, lane)    .insn r CUSTOM_0, 7, 1, rd, x0, x ## lane
#define KC_RDH(rd, lane)    .insn r CUSTOM_0, 7, 2, rd, x0, x ## lane
#define KC_PERM             .insn r CUSTOM_0, 7, 3, x0, x0, x0

RVTEST_RV32U
RVTEST_CODE_BEGIN

  la      t0, handler
  csrw    mtvec, t0
  li      s2, 0                   # traps taken

  .option push
  .option norvc                   # the handler skips 4-byte instructions
""")

w("  # Case 2: the state resets to zero")
w("  li      TESTNUM, 2")
for lane in (0, 7, 24):
    check_lane(lane, 0)

w("\n  # Case 3: write every lane, read each back straight behind its write")
w("  li      TESTNUM, 3")
state = [0] * 25
for lane in range(25):
    v = ((0x0123456789ABCDEF * (lane + 1)) ^ (0xF0E1D2C3B4A59687 >> lane)) & M
    state[lane] = v
    w(f"  li      s0, 0x{v & 0xFFFFFFFF:08x}")
    w(f"  li      s1, 0x{v >> 32:08x}")
    w(f"  KC_WR({lane}, s0, s1)")
    check_lane(lane, v)
w("  # and all of them again, after every write")
for lane in range(25):
    check_lane(lane, state[lane])

w("\n  # Case 4: Keccak-f[1600] of the zero state")
w("  li      TESTNUM, 4")
for lane in range(25):
    w(f"  KC_WR({lane}, x0, x0)")
w("  KC_PERM")
state = keccak_f([0] * 25)
for lane in range(25):
    check_lane(lane, state[lane])

w("\n  # Case 5: two kc.perm back to back")
w("  li      TESTNUM, 5")
w("  KC_PERM")
w("  KC_PERM")
state = keccak_f(keccak_f(state))
for lane in range(25):
    check_lane(lane, state[lane])

w("\n  # Case 6: a read straight behind kc.perm, used by the next instruction")
w("  li      TESTNUM, 6")
w("  KC_PERM")
w("  KC_RDL(a0, 3)")
state = keccak_f(state)
w("  xori    a2, a0, 0x55             # uses the read at once")
w(f"  li      t1, 0x{(state[3] & 0xFFFFFFFF) ^ 0x55:08x}")
w("  bne     a2, t1, fail")
w("  KC_PERM")
w("  KC_RDH(a0, 24)")
state = keccak_f(state)
w(f"  li      t1, 0x{state[24] >> 32:08x}")
w("  bne     a0, t1, fail            # branches on it at once")

w("\n  # Case 7: a kc.wr straight before kc.perm, its operands forwarded and loaded")
w("  li      TESTNUM, 7")
w("  la      t2, tdat")
w("  li      s0, 0x13579bdf")
w("  lw      s1, 0(t2)               # 0x11111111, used by the kc.wr behind it")
w("  KC_WR(12, s0, s1)")
w("  li      s0, 0x2468ace0          # forwarded into the kc.wr")
w("  KC_WR(0, s0, x0)")
w("  KC_PERM")
state[12] = 0x11111111_13579bdf
state[0] = 0x2468ace0
state = keccak_f(state)
for lane in (0, 1, 12, 24):
    check_lane(lane, state[lane])

w("\n  # Case 8: kc.wr behind loads that trap (misaligned) must not take effect")
w("  li      TESTNUM, 8")
w("  li      s0, -1")
w("  lw      a1, 2(t2)")
w("  KC_WR(5, s0, s0)")
w("  lw      a1, 2(t2)")
w("  KC_WR(6, s0, s0)")
w("  li      t1, 2")
w("  bne     s2, t1, fail")
for lane in (5, 6):
    check_lane(lane, state[lane])

w("\n  # Case 9: lane numbers above 24 are illegal instructions, and change nothing")
w("  li      TESTNUM, 9")
w("  li      s0, -1")
w("  KC_WR(25, s0, s0)")
w("  nop                             # skipped by the handler")
w("  KC_RDL(a0, 31)")
w("  nop")
w("  .insn r CUSTOM_0, 7, 3, x1, x0, x0   # kc.perm with rd != 0")
w("  nop")
w("  .insn r CUSTOM_0, 7, 4, x0, x0, x0   # funct7 4: not an instruction")
w("  nop")
w("  li      t1, 6")
w("  bne     s2, t1, fail")
for lane in (0, 24):
    check_lane(lane, state[lane])

w("\n  # Case 10: a store straight before kc.perm, a load that misses straight behind,")
w("  # then a multiply and a division behind a kc.perm")
w("  li      TESTNUM, 10")
w("  la      t3, tdat2")
w("  li      s0, 0x5a5a5a5a")
w("  sw      s0, 4(t2)")
w("  KC_PERM")
w("  lw      a3, 0(t3)               # a D-cache miss")
w("  li      t1, 0x33333333")
w("  bne     a3, t1, fail")
w("  lw      a3, 4(t2)")
w("  bne     a3, s0, fail")
state = keccak_f(state)
check_lane(7, state[7])
w("  li      s0, 7")
w("  KC_PERM")
w("  mul     a2, s0, s0")
w("  div     a3, a2, s0")
w("  KC_RDL(a0, 9)")
state = keccak_f(state)
w("  li      t1, 49")
w("  bne     a2, t1, fail")
w("  bne     a3, s0, fail")
w(f"  li      t1, 0x{state[9] & 0xFFFFFFFF:08x}")
w("  bne     a0, t1, fail")
for lane in range(25):
    check_lane(lane, state[lane])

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
  .word 0x11111111
  .word 0x22222222
  .align 6
tdat2:
  .word 0x33333333
  .word 0x44444444
RVTEST_DATA_END""")

text = "\n".join(out) + "\n"
if "--check" in sys.argv:
    import os
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kc.S")
    if open(path).read() != text:
        sys.exit("kc.S is not what gen_kc.py writes: run python3 tests/directed/gen_kc.py > tests/directed/kc.S")
    print("kc.S: up to date")
else:
    sys.stdout.write(text)

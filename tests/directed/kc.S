/*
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

  # Case 2: the state resets to zero
  li      TESTNUM, 2
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x00000000
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0x00000000
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0x00000000
  bne     a0, t1, fail
  li      t1, 0x00000000
  bne     a1, t1, fail

  # Case 3: write every lane, read each back straight behind its write
  li      TESTNUM, 3
  li      s0, 0x3d0e5b68
  li      s1, 0xf1c297a4
  KC_WR(0, s0, s1)
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x3d0e5b68
  bne     a0, t1, fail
  li      t1, 0xf1c297a4
  bne     a1, t1, fail
  li      s0, 0xc905509d
  li      s1, 0x7a3663ae
  KC_WR(1, s0, s1)
  KC_RDL(a0, 1)
  KC_RDH(a1, 1)
  li      t1, 0xc905509d
  bne     a0, t1, fail
  li      t1, 0x7a3663ae
  bne     a1, t1, fail
  li      s0, 0x702a0c6c
  li      s1, 0x3f51a486
  KC_WR(2, s0, s1)
  KC_RDL(a0, 2)
  KC_RDH(a1, 2)
  li      t1, 0x702a0c6c
  bne     a0, t1, fail
  li      t1, 0x3f51a486
  bne     a1, t1, fail
  li      s0, 0x503b856c
  li      s1, 0x1a912fc6
  KC_WR(3, s0, s1)
  KC_RDL(a0, 3)
  KC_RDH(a1, 3)
  li      t1, 0x503b856c
  bne     a0, t1, fail
  li      t1, 0x1a912fc6
  bne     a1, t1, fail
  li      s0, 0x8b115cc3
  li      s1, 0x0abe4629
  KC_WR(4, s0, s1)
  KC_RDL(a0, 4)
  KC_RDH(a1, 4)
  li      t1, 0x8b115cc3
  bne     a0, t1, fail
  li      t1, 0x0abe4629
  bne     a1, t1, fail
  li      s0, 0x27a3ff2e
  li      s1, 0x0154aefb
  KC_WR(5, s0, s1)
  KC_RDL(a0, 5)
  KC_RDH(a1, 5)
  li      t1, 0x27a3ff2e
  bne     a0, t1, fail
  li      t1, 0x0154aefb
  bne     a1, t1, fail
  li      s0, 0xcd6037d3
  li      s1, 0x0435629f
  KC_WR(6, s0, s1)
  KC_RDL(a0, 6)
  KC_RDH(a1, 6)
  li      t1, 0xcd6037d3
  bne     a0, t1, fail
  li      t1, 0x0435629f
  bne     a1, t1, fail
  li      s0, 0xca372455
  li      s1, 0x08fbe899
  KC_WR(7, s0, s1)
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0xca372455
  bne     a0, t1, fail
  li      t1, 0x08fbe899
  bne     a1, t1, fail
  li      s0, 0x14be98f1
  li      s1, 0x0acd9171
  KC_WR(8, s0, s1)
  KC_RDL(a0, 8)
  KC_RDH(a1, 8)
  li      t1, 0x14be98f1
  bne     a0, t1, fail
  li      t1, 0x0acd9171
  bne     a1, t1, fail
  li      s0, 0x016c599d
  li      s1, 0x0b18c6e2
  KC_WR(9, s0, s1)
  KC_RDL(a0, 9)
  KC_RDH(a1, 9)
  li      t1, 0x016c599d
  bne     a0, t1, fail
  li      t1, 0x0b18c6e2
  bne     a1, t1, fail
  li      s0, 0x5a8cf020
  li      s1, 0x0cbfc306
  KC_WR(10, s0, s1)
  KC_RDL(a0, 10)
  KC_RDH(a1, 10)
  li      t1, 0x5a8cf020
  bne     a0, t1, fail
  li      t1, 0x0cbfc306
  bne     a1, t1, fail
  li      s0, 0x2c7b3386
  li      s1, 0x0db95ce0
  KC_WR(11, s0, s1)
  KC_RDL(a0, 11)
  KC_RDH(a1, 11)
  li      t1, 0x2c7b3386
  bne     a0, t1, fail
  li      t1, 0x0db95ce0
  bne     a1, t1, fail
  li      s0, 0xd1823f7a
  li      s1, 0x0ec5885c
  KC_WR(12, s0, s1)
  KC_RDL(a0, 12)
  KC_RDH(a1, 12)
  li      t1, 0xd1823f7a
  bne     a0, t1, fail
  li      t1, 0x0ec5885c
  bne     a1, t1, fail
  li      s0, 0x1178e63e
  li      s1, 0x0fea4ca7
  KC_WR(13, s0, s1)
  KC_RDL(a0, 13)
  KC_RDH(a1, 13)
  li      t1, 0x1178e63e
  bne     a0, t1, fail
  li      t1, 0x0fea4ca7
  bne     a1, t1, fail
  li      s0, 0x5a1fc397
  li      s1, 0x1112d296
  KC_WR(14, s0, s1)
  KC_RDL(a0, 14)
  KC_RDH(a1, 14)
  li      t1, 0x5a1fc397
  bne     a0, t1, fail
  li      t1, 0x1112d296
  bne     a1, t1, fail
  li      s0, 0x3f3bb7bb
  li      s1, 0x1235b7bb
  KC_WR(15, s0, s1)
  KC_RDL(a0, 15)
  KC_RDH(a1, 15)
  li      t1, 0x3f3bb7bb
  bne     a0, t1, fail
  li      t1, 0x1235b7bb
  bne     a1, t1, fail
  li      s0, 0xf6ab187a
  li      s1, 0x13576b01
  KC_WR(16, s0, s1)
  KC_RDL(a0, 16)
  KC_RDH(a1, 16)
  li      t1, 0xf6ab187a
  bne     a0, t1, fail
  li      t1, 0x13576b01
  bne     a1, t1, fail
  li      s0, 0x4775a09c
  li      s1, 0x147a9937
  KC_WR(17, s0, s1)
  KC_RDL(a0, 17)
  KC_RDH(a1, 17)
  li      t1, 0x4775a09c
  bne     a0, t1, fail
  li      t1, 0x147a9937
  bne     a1, t1, fail
  li      s0, 0x4370a594
  li      s1, 0x159e1a97
  KC_WR(18, s0, s1)
  KC_RDL(a0, 18)
  KC_RDH(a1, 18)
  li      t1, 0x4370a594
  bne     a0, t1, fail
  li      t1, 0x159e1a97
  bne     a1, t1, fail
  li      s0, 0xfb346038
  li      s1, 0x16c1720a
  KC_WR(19, s0, s1)
  KC_RDL(a0, 19)
  KC_RDH(a1, 19)
  li      t1, 0xfb346038
  bne     a0, t1, fail
  li      t1, 0x16c1720a
  bne     a1, t1, fail
  li      s0, 0x563bdfd1
  li      s1, 0x17e4be70
  KC_WR(20, s0, s1)
  KC_RDL(a0, 20)
  KC_RDH(a1, 20)
  li      t1, 0x563bdfd1
  bne     a0, t1, fail
  li      t1, 0x17e4be70
  bne     a1, t1, fail
  li      s0, 0xda55af2f
  li      s1, 0x1907f162
  KC_WR(21, s0, s1)
  KC_RDL(a0, 21)
  KC_RDH(a1, 21)
  li      t1, 0xda55af2f
  bne     a0, t1, fail
  li      t1, 0x1907f162
  bne     a1, t1, fail
  li      s0, 0xd9248eab
  li      s1, 0x1a2b3f8e
  KC_WR(22, s0, s1)
  KC_RDL(a0, 22)
  KC_RDH(a1, 22)
  li      t1, 0xd9248eab
  bne     a0, t1, fail
  li      t1, 0x1a2b3f8e
  bne     a1, t1, fail
  li      s0, 0x2bbec901
  li      s1, 0x1b4e8055
  KC_WR(23, s0, s1)
  KC_RDL(a0, 23)
  KC_RDH(a1, 23)
  li      t1, 0x2bbec901
  bne     a0, t1, fail
  li      t1, 0x1b4e8055
  bne     a1, t1, fail
  li      s0, 0x9015dfe3
  li      s1, 0x1c71c7ec
  KC_WR(24, s0, s1)
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0x9015dfe3
  bne     a0, t1, fail
  li      t1, 0x1c71c7ec
  bne     a1, t1, fail
  # and all of them again, after every write
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x3d0e5b68
  bne     a0, t1, fail
  li      t1, 0xf1c297a4
  bne     a1, t1, fail
  KC_RDL(a0, 1)
  KC_RDH(a1, 1)
  li      t1, 0xc905509d
  bne     a0, t1, fail
  li      t1, 0x7a3663ae
  bne     a1, t1, fail
  KC_RDL(a0, 2)
  KC_RDH(a1, 2)
  li      t1, 0x702a0c6c
  bne     a0, t1, fail
  li      t1, 0x3f51a486
  bne     a1, t1, fail
  KC_RDL(a0, 3)
  KC_RDH(a1, 3)
  li      t1, 0x503b856c
  bne     a0, t1, fail
  li      t1, 0x1a912fc6
  bne     a1, t1, fail
  KC_RDL(a0, 4)
  KC_RDH(a1, 4)
  li      t1, 0x8b115cc3
  bne     a0, t1, fail
  li      t1, 0x0abe4629
  bne     a1, t1, fail
  KC_RDL(a0, 5)
  KC_RDH(a1, 5)
  li      t1, 0x27a3ff2e
  bne     a0, t1, fail
  li      t1, 0x0154aefb
  bne     a1, t1, fail
  KC_RDL(a0, 6)
  KC_RDH(a1, 6)
  li      t1, 0xcd6037d3
  bne     a0, t1, fail
  li      t1, 0x0435629f
  bne     a1, t1, fail
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0xca372455
  bne     a0, t1, fail
  li      t1, 0x08fbe899
  bne     a1, t1, fail
  KC_RDL(a0, 8)
  KC_RDH(a1, 8)
  li      t1, 0x14be98f1
  bne     a0, t1, fail
  li      t1, 0x0acd9171
  bne     a1, t1, fail
  KC_RDL(a0, 9)
  KC_RDH(a1, 9)
  li      t1, 0x016c599d
  bne     a0, t1, fail
  li      t1, 0x0b18c6e2
  bne     a1, t1, fail
  KC_RDL(a0, 10)
  KC_RDH(a1, 10)
  li      t1, 0x5a8cf020
  bne     a0, t1, fail
  li      t1, 0x0cbfc306
  bne     a1, t1, fail
  KC_RDL(a0, 11)
  KC_RDH(a1, 11)
  li      t1, 0x2c7b3386
  bne     a0, t1, fail
  li      t1, 0x0db95ce0
  bne     a1, t1, fail
  KC_RDL(a0, 12)
  KC_RDH(a1, 12)
  li      t1, 0xd1823f7a
  bne     a0, t1, fail
  li      t1, 0x0ec5885c
  bne     a1, t1, fail
  KC_RDL(a0, 13)
  KC_RDH(a1, 13)
  li      t1, 0x1178e63e
  bne     a0, t1, fail
  li      t1, 0x0fea4ca7
  bne     a1, t1, fail
  KC_RDL(a0, 14)
  KC_RDH(a1, 14)
  li      t1, 0x5a1fc397
  bne     a0, t1, fail
  li      t1, 0x1112d296
  bne     a1, t1, fail
  KC_RDL(a0, 15)
  KC_RDH(a1, 15)
  li      t1, 0x3f3bb7bb
  bne     a0, t1, fail
  li      t1, 0x1235b7bb
  bne     a1, t1, fail
  KC_RDL(a0, 16)
  KC_RDH(a1, 16)
  li      t1, 0xf6ab187a
  bne     a0, t1, fail
  li      t1, 0x13576b01
  bne     a1, t1, fail
  KC_RDL(a0, 17)
  KC_RDH(a1, 17)
  li      t1, 0x4775a09c
  bne     a0, t1, fail
  li      t1, 0x147a9937
  bne     a1, t1, fail
  KC_RDL(a0, 18)
  KC_RDH(a1, 18)
  li      t1, 0x4370a594
  bne     a0, t1, fail
  li      t1, 0x159e1a97
  bne     a1, t1, fail
  KC_RDL(a0, 19)
  KC_RDH(a1, 19)
  li      t1, 0xfb346038
  bne     a0, t1, fail
  li      t1, 0x16c1720a
  bne     a1, t1, fail
  KC_RDL(a0, 20)
  KC_RDH(a1, 20)
  li      t1, 0x563bdfd1
  bne     a0, t1, fail
  li      t1, 0x17e4be70
  bne     a1, t1, fail
  KC_RDL(a0, 21)
  KC_RDH(a1, 21)
  li      t1, 0xda55af2f
  bne     a0, t1, fail
  li      t1, 0x1907f162
  bne     a1, t1, fail
  KC_RDL(a0, 22)
  KC_RDH(a1, 22)
  li      t1, 0xd9248eab
  bne     a0, t1, fail
  li      t1, 0x1a2b3f8e
  bne     a1, t1, fail
  KC_RDL(a0, 23)
  KC_RDH(a1, 23)
  li      t1, 0x2bbec901
  bne     a0, t1, fail
  li      t1, 0x1b4e8055
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0x9015dfe3
  bne     a0, t1, fail
  li      t1, 0x1c71c7ec
  bne     a1, t1, fail

  # Case 4: Keccak-f[1600] of the zero state
  li      TESTNUM, 4
  KC_WR(0, x0, x0)
  KC_WR(1, x0, x0)
  KC_WR(2, x0, x0)
  KC_WR(3, x0, x0)
  KC_WR(4, x0, x0)
  KC_WR(5, x0, x0)
  KC_WR(6, x0, x0)
  KC_WR(7, x0, x0)
  KC_WR(8, x0, x0)
  KC_WR(9, x0, x0)
  KC_WR(10, x0, x0)
  KC_WR(11, x0, x0)
  KC_WR(12, x0, x0)
  KC_WR(13, x0, x0)
  KC_WR(14, x0, x0)
  KC_WR(15, x0, x0)
  KC_WR(16, x0, x0)
  KC_WR(17, x0, x0)
  KC_WR(18, x0, x0)
  KC_WR(19, x0, x0)
  KC_WR(20, x0, x0)
  KC_WR(21, x0, x0)
  KC_WR(22, x0, x0)
  KC_WR(23, x0, x0)
  KC_WR(24, x0, x0)
  KC_PERM
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x40e1dde7
  bne     a0, t1, fail
  li      t1, 0xf1258f79
  bne     a1, t1, fail
  KC_RDL(a0, 1)
  KC_RDH(a1, 1)
  li      t1, 0x33c0478a
  bne     a0, t1, fail
  li      t1, 0x84d5ccf9
  bne     a1, t1, fail
  KC_RDL(a0, 2)
  KC_RDH(a1, 2)
  li      t1, 0xa65aa9ee
  bne     a0, t1, fail
  li      t1, 0xd598261e
  bne     a1, t1, fail
  KC_RDL(a0, 3)
  KC_RDH(a1, 3)
  li      t1, 0x6f80494d
  bne     a0, t1, fail
  li      t1, 0xbd154730
  bne     a1, t1, fail
  KC_RDL(a0, 4)
  KC_RDH(a1, 4)
  li      t1, 0x6253d057
  bne     a0, t1, fail
  li      t1, 0x8b284e05
  bne     a1, t1, fail
  KC_RDL(a0, 5)
  KC_RDH(a1, 5)
  li      t1, 0x7f8e6fd4
  bne     a0, t1, fail
  li      t1, 0xff97a42d
  bne     a1, t1, fail
  KC_RDL(a0, 6)
  KC_RDH(a1, 6)
  li      t1, 0xa44647c4
  bne     a0, t1, fail
  li      t1, 0x90fee5a0
  bne     a1, t1, fail
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0xd6192e76
  bne     a0, t1, fail
  li      t1, 0x8c5bda0c
  bne     a1, t1, fail
  KC_RDL(a0, 8)
  KC_RDH(a1, 8)
  li      t1, 0x1b19059c
  bne     a0, t1, fail
  li      t1, 0xad30a6f7
  bne     a1, t1, fail
  KC_RDL(a0, 9)
  KC_RDH(a1, 9)
  li      t1, 0xd08ffc64
  bne     a0, t1, fail
  li      t1, 0x30935ab7
  bne     a1, t1, fail
  KC_RDL(a0, 10)
  KC_RDH(a1, 10)
  li      t1, 0x2317d635
  bne     a0, t1, fail
  li      t1, 0xeb5aa93f
  bne     a1, t1, fail
  KC_RDL(a0, 11)
  KC_RDH(a1, 11)
  li      t1, 0x0d712103
  bne     a0, t1, fail
  li      t1, 0xa9a6e626
  bne     a1, t1, fail
  KC_RDL(a0, 12)
  KC_RDH(a1, 12)
  li      t1, 0xdbcf555f
  bne     a0, t1, fail
  li      t1, 0x81a57c16
  bne     a1, t1, fail
  KC_RDL(a0, 13)
  KC_RDH(a1, 13)
  li      t1, 0x0347c826
  bne     a0, t1, fail
  li      t1, 0x43b831cd
  bne     a1, t1, fail
  KC_RDL(a0, 14)
  KC_RDH(a1, 14)
  li      t1, 0x11a5569f
  bne     a0, t1, fail
  li      t1, 0x01f22f1a
  bne     a1, t1, fail
  KC_RDL(a0, 15)
  KC_RDH(a1, 15)
  li      t1, 0x21d9ae61
  bne     a0, t1, fail
  li      t1, 0x05e5635a
  bne     a1, t1, fail
  KC_RDL(a0, 16)
  KC_RDH(a1, 16)
  li      t1, 0x8cc970f2
  bne     a0, t1, fail
  li      t1, 0x64befef2
  bne     a1, t1, fail
  KC_RDL(a0, 17)
  KC_RDH(a1, 17)
  li      t1, 0x7bc46611
  bne     a0, t1, fail
  li      t1, 0x61367095
  bne     a1, t1, fail
  KC_RDL(a0, 18)
  KC_RDH(a1, 18)
  li      t1, 0x4fd00ecb
  bne     a0, t1, fail
  li      t1, 0xb87c5a55
  bne     a1, t1, fail
  KC_RDL(a0, 19)
  KC_RDH(a1, 19)
  li      t1, 0x1ccf32c8
  bne     a0, t1, fail
  li      t1, 0x8c3ee88a
  bne     a1, t1, fail
  KC_RDL(a0, 20)
  KC_RDH(a1, 20)
  li      t1, 0xae3a2614
  bne     a0, t1, fail
  li      t1, 0x940c7922
  bne     a1, t1, fail
  KC_RDL(a0, 21)
  KC_RDH(a1, 21)
  li      t1, 0xa2c509e4
  bne     a0, t1, fail
  li      t1, 0x1841f924
  bne     a1, t1, fail
  KC_RDL(a0, 22)
  KC_RDH(a1, 22)
  li      t1, 0xe70465c2
  bne     a0, t1, fail
  li      t1, 0x16f53526
  bne     a1, t1, fail
  KC_RDL(a0, 23)
  KC_RDH(a1, 23)
  li      t1, 0x7f30a13b
  bne     a0, t1, fail
  li      t1, 0x75f644e9
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0x5ceca249
  bne     a0, t1, fail
  li      t1, 0xeaf1ff7b
  bne     a1, t1, fail

  # Case 5: two kc.perm back to back
  li      TESTNUM, 5
  KC_PERM
  KC_PERM
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x767d3646
  bne     a0, t1, fail
  li      t1, 0x55eabb80
  bne     a1, t1, fail
  KC_RDL(a0, 1)
  KC_RDH(a1, 1)
  li      t1, 0xd01cbace
  bne     a0, t1, fail
  li      t1, 0x86c354c8
  bne     a1, t1, fail
  KC_RDL(a0, 2)
  KC_RDH(a1, 2)
  li      t1, 0xb0979b3d
  bne     a0, t1, fail
  li      t1, 0x9452d254
  bne     a1, t1, fail
  KC_RDL(a0, 3)
  KC_RDH(a1, 3)
  li      t1, 0xe2c66f16
  bne     a0, t1, fail
  li      t1, 0xde59422b
  bne     a1, t1, fail
  KC_RDL(a0, 4)
  KC_RDH(a1, 4)
  li      t1, 0xd4d8212e
  bne     a0, t1, fail
  li      t1, 0xc660e4f2
  bne     a1, t1, fail
  KC_RDL(a0, 5)
  KC_RDH(a1, 5)
  li      t1, 0x1b639bb3
  bne     a0, t1, fail
  li      t1, 0x78414f69
  bne     a1, t1, fail
  KC_RDL(a0, 6)
  KC_RDH(a1, 6)
  li      t1, 0x1b22e381
  bne     a0, t1, fail
  li      t1, 0xcbb20f9f
  bne     a1, t1, fail
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0xac2da63f
  bne     a0, t1, fail
  li      t1, 0xcf16da5f
  bne     a1, t1, fail
  KC_RDL(a0, 8)
  KC_RDH(a1, 8)
  li      t1, 0x52d95f7c
  bne     a0, t1, fail
  li      t1, 0x83c0b765
  bne     a1, t1, fail
  KC_RDL(a0, 9)
  KC_RDH(a1, 9)
  li      t1, 0xaf017e15
  bne     a0, t1, fail
  li      t1, 0x44efc84e
  bne     a1, t1, fail
  KC_RDL(a0, 10)
  KC_RDH(a1, 10)
  li      t1, 0x3e532c95
  bne     a0, t1, fail
  li      t1, 0x48d380ff
  bne     a1, t1, fail
  KC_RDL(a0, 11)
  KC_RDH(a1, 11)
  li      t1, 0xc5e02f05
  bne     a0, t1, fail
  li      t1, 0x92436ec5
  bne     a1, t1, fail
  KC_RDL(a0, 12)
  KC_RDH(a1, 12)
  li      t1, 0xee8de7e9
  bne     a0, t1, fail
  li      t1, 0xbde57ca1
  bne     a1, t1, fail
  KC_RDL(a0, 13)
  KC_RDH(a1, 13)
  li      t1, 0x8a1fd1b0
  bne     a0, t1, fail
  li      t1, 0x24097046
  bne     a1, t1, fail
  KC_RDL(a0, 14)
  KC_RDH(a1, 14)
  li      t1, 0x9cbb7686
  bne     a0, t1, fail
  li      t1, 0x12a97843
  bne     a1, t1, fail
  KC_RDL(a0, 15)
  KC_RDH(a1, 15)
  li      t1, 0xceff8b4d
  bne     a0, t1, fail
  li      t1, 0xd26b59fc
  bne     a1, t1, fail
  KC_RDL(a0, 16)
  KC_RDH(a1, 16)
  li      t1, 0x2110fff8
  bne     a0, t1, fail
  li      t1, 0xd2aa0f47
  bne     a1, t1, fail
  KC_RDL(a0, 17)
  KC_RDH(a1, 17)
  li      t1, 0x53f72551
  bne     a0, t1, fail
  li      t1, 0x7bd44abf
  bne     a1, t1, fail
  KC_RDL(a0, 18)
  KC_RDH(a1, 18)
  li      t1, 0x22d00bb7
  bne     a0, t1, fail
  li      t1, 0xe15ad2b7
  bne     a1, t1, fail
  KC_RDL(a0, 19)
  KC_RDH(a1, 19)
  li      t1, 0x2c792c45
  bne     a0, t1, fail
  li      t1, 0xc5609593
  bne     a1, t1, fail
  KC_RDL(a0, 20)
  KC_RDH(a1, 20)
  li      t1, 0x6ad3a79c
  bne     a0, t1, fail
  li      t1, 0x9e02d176
  bne     a1, t1, fail
  KC_RDL(a0, 21)
  KC_RDH(a1, 21)
  li      t1, 0x2ada4ec3
  bne     a0, t1, fail
  li      t1, 0x312f2da7
  bne     a1, t1, fail
  KC_RDL(a0, 22)
  KC_RDH(a1, 22)
  li      t1, 0xa8d7d6b9
  bne     a0, t1, fail
  li      t1, 0x68b9f274
  bne     a1, t1, fail
  KC_RDL(a0, 23)
  KC_RDH(a1, 23)
  li      t1, 0xe51eea1e
  bne     a0, t1, fail
  li      t1, 0x2b7239f7
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0x94d77aeb
  bne     a0, t1, fail
  li      t1, 0xb6947f68
  bne     a1, t1, fail

  # Case 6: a read straight behind kc.perm, used by the next instruction
  li      TESTNUM, 6
  KC_PERM
  KC_RDL(a0, 3)
  xori    a2, a0, 0x55             # uses the read at once
  li      t1, 0x7104bed5
  bne     a2, t1, fail
  KC_PERM
  KC_RDH(a0, 24)
  li      t1, 0xcfe9307b
  bne     a0, t1, fail            # branches on it at once

  # Case 7: a kc.wr straight before kc.perm, its operands forwarded and loaded
  li      TESTNUM, 7
  la      t2, tdat
  li      s0, 0x13579bdf
  lw      s1, 0(t2)               # 0x11111111, used by the kc.wr behind it
  KC_WR(12, s0, s1)
  li      s0, 0x2468ace0          # forwarded into the kc.wr
  KC_WR(0, s0, x0)
  KC_PERM
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x5d52ee57
  bne     a0, t1, fail
  li      t1, 0x26f86a0c
  bne     a1, t1, fail
  KC_RDL(a0, 1)
  KC_RDH(a1, 1)
  li      t1, 0xc3fca0bf
  bne     a0, t1, fail
  li      t1, 0x406ee9c7
  bne     a1, t1, fail
  KC_RDL(a0, 12)
  KC_RDH(a1, 12)
  li      t1, 0x9be9a771
  bne     a0, t1, fail
  li      t1, 0xf9704cde
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0xd2d5ce66
  bne     a0, t1, fail
  li      t1, 0xce774f7c
  bne     a1, t1, fail

  # Case 8: kc.wr behind loads that trap (misaligned) must not take effect
  li      TESTNUM, 8
  li      s0, -1
  lw      a1, 2(t2)
  KC_WR(5, s0, s0)
  lw      a1, 2(t2)
  KC_WR(6, s0, s0)
  li      t1, 2
  bne     s2, t1, fail
  KC_RDL(a0, 5)
  KC_RDH(a1, 5)
  li      t1, 0xfd1a6dd7
  bne     a0, t1, fail
  li      t1, 0x59305e3b
  bne     a1, t1, fail
  KC_RDL(a0, 6)
  KC_RDH(a1, 6)
  li      t1, 0x488b72ea
  bne     a0, t1, fail
  li      t1, 0x74e66fba
  bne     a1, t1, fail

  # Case 9: lane numbers above 24 are illegal instructions, and change nothing
  li      TESTNUM, 9
  li      s0, -1
  KC_WR(25, s0, s0)
  nop                             # skipped by the handler
  KC_RDL(a0, 31)
  nop
  .insn r CUSTOM_0, 7, 3, x1, x0, x0   # kc.perm with rd != 0
  nop
  .insn r CUSTOM_0, 7, 4, x0, x0, x0   # funct7 4: not an instruction
  nop
  li      t1, 6
  bne     s2, t1, fail
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x5d52ee57
  bne     a0, t1, fail
  li      t1, 0x26f86a0c
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0xd2d5ce66
  bne     a0, t1, fail
  li      t1, 0xce774f7c
  bne     a1, t1, fail

  # Case 10: a store straight before kc.perm, a load that misses straight behind,
  # then a multiply and a division behind a kc.perm
  li      TESTNUM, 10
  la      t3, tdat2
  li      s0, 0x5a5a5a5a
  sw      s0, 4(t2)
  KC_PERM
  lw      a3, 0(t3)               # a D-cache miss
  li      t1, 0x33333333
  bne     a3, t1, fail
  lw      a3, 4(t2)
  bne     a3, s0, fail
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0xab119f80
  bne     a0, t1, fail
  li      t1, 0x6e2de93a
  bne     a1, t1, fail
  li      s0, 7
  KC_PERM
  mul     a2, s0, s0
  div     a3, a2, s0
  KC_RDL(a0, 9)
  li      t1, 49
  bne     a2, t1, fail
  bne     a3, s0, fail
  li      t1, 0x145d364c
  bne     a0, t1, fail
  KC_RDL(a0, 0)
  KC_RDH(a1, 0)
  li      t1, 0x15ee7996
  bne     a0, t1, fail
  li      t1, 0xd8238c49
  bne     a1, t1, fail
  KC_RDL(a0, 1)
  KC_RDH(a1, 1)
  li      t1, 0x6a893c46
  bne     a0, t1, fail
  li      t1, 0xf9a92176
  bne     a1, t1, fail
  KC_RDL(a0, 2)
  KC_RDH(a1, 2)
  li      t1, 0x61ec8d31
  bne     a0, t1, fail
  li      t1, 0x86bcdc21
  bne     a1, t1, fail
  KC_RDL(a0, 3)
  KC_RDH(a1, 3)
  li      t1, 0x2e0dcbf9
  bne     a0, t1, fail
  li      t1, 0x3360bb87
  bne     a1, t1, fail
  KC_RDL(a0, 4)
  KC_RDH(a1, 4)
  li      t1, 0x031d982e
  bne     a0, t1, fail
  li      t1, 0x4f3a8689
  bne     a1, t1, fail
  KC_RDL(a0, 5)
  KC_RDH(a1, 5)
  li      t1, 0x399c8455
  bne     a0, t1, fail
  li      t1, 0xa275bc18
  bne     a1, t1, fail
  KC_RDL(a0, 6)
  KC_RDH(a1, 6)
  li      t1, 0x0b79b805
  bne     a0, t1, fail
  li      t1, 0x55ee2120
  bne     a1, t1, fail
  KC_RDL(a0, 7)
  KC_RDH(a1, 7)
  li      t1, 0xcb17f375
  bne     a0, t1, fail
  li      t1, 0x61e50861
  bne     a1, t1, fail
  KC_RDL(a0, 8)
  KC_RDH(a1, 8)
  li      t1, 0x9e524e4e
  bne     a0, t1, fail
  li      t1, 0x0e3aba93
  bne     a1, t1, fail
  KC_RDL(a0, 9)
  KC_RDH(a1, 9)
  li      t1, 0x145d364c
  bne     a0, t1, fail
  li      t1, 0xff888a96
  bne     a1, t1, fail
  KC_RDL(a0, 10)
  KC_RDH(a1, 10)
  li      t1, 0x3a9a46b1
  bne     a0, t1, fail
  li      t1, 0x64fb8821
  bne     a1, t1, fail
  KC_RDL(a0, 11)
  KC_RDH(a1, 11)
  li      t1, 0x2c811bff
  bne     a0, t1, fail
  li      t1, 0x9483cd4a
  bne     a1, t1, fail
  KC_RDL(a0, 12)
  KC_RDH(a1, 12)
  li      t1, 0x57d10042
  bne     a0, t1, fail
  li      t1, 0xdedb65d3
  bne     a1, t1, fail
  KC_RDL(a0, 13)
  KC_RDH(a1, 13)
  li      t1, 0x19b3eb46
  bne     a0, t1, fail
  li      t1, 0xff83fdd4
  bne     a1, t1, fail
  KC_RDL(a0, 14)
  KC_RDH(a1, 14)
  li      t1, 0x30e25f2d
  bne     a0, t1, fail
  li      t1, 0x7e7a37d5
  bne     a1, t1, fail
  KC_RDL(a0, 15)
  KC_RDH(a1, 15)
  li      t1, 0x12090c32
  bne     a0, t1, fail
  li      t1, 0x92cf9fe5
  bne     a1, t1, fail
  KC_RDL(a0, 16)
  KC_RDH(a1, 16)
  li      t1, 0x9aff9018
  bne     a0, t1, fail
  li      t1, 0xc4ad24ca
  bne     a1, t1, fail
  KC_RDL(a0, 17)
  KC_RDH(a1, 17)
  li      t1, 0xaf56ac44
  bne     a0, t1, fail
  li      t1, 0xe44bcd02
  bne     a1, t1, fail
  KC_RDL(a0, 18)
  KC_RDH(a1, 18)
  li      t1, 0x0ab2a2fe
  bne     a0, t1, fail
  li      t1, 0xee352169
  bne     a1, t1, fail
  KC_RDL(a0, 19)
  KC_RDH(a1, 19)
  li      t1, 0x21e4921c
  bne     a0, t1, fail
  li      t1, 0x83cc5bc4
  bne     a1, t1, fail
  KC_RDL(a0, 20)
  KC_RDH(a1, 20)
  li      t1, 0x3aa371b9
  bne     a0, t1, fail
  li      t1, 0x6c151b65
  bne     a1, t1, fail
  KC_RDL(a0, 21)
  KC_RDH(a1, 21)
  li      t1, 0x2ddba2b5
  bne     a0, t1, fail
  li      t1, 0x0efd30af
  bne     a1, t1, fail
  KC_RDL(a0, 22)
  KC_RDH(a1, 22)
  li      t1, 0x938da8a6
  bne     a0, t1, fail
  li      t1, 0x412b73bc
  bne     a1, t1, fail
  KC_RDL(a0, 23)
  KC_RDH(a1, 23)
  li      t1, 0xeace88ad
  bne     a0, t1, fail
  li      t1, 0xfbbcf85c
  bne     a1, t1, fail
  KC_RDL(a0, 24)
  KC_RDH(a1, 24)
  li      t1, 0x6764e9d5
  bne     a0, t1, fail
  li      t1, 0x8d026be1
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
  .word 0x11111111
  .word 0x22222222
  .align 6
tdat2:
  .word 0x33333333
  .word 0x44444444
RVTEST_DATA_END

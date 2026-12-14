#!/usr/bin/env python3
"""Generate keccak_f1600_kc, Keccak-f[1600] through the core's Keccak instruction (Xbrvdsp kc.wr, kc.perm,
kc.rdl, kc.rdh; rtl/core/keccak_unit.v, doc/dsp_extension.md).

    gen_keccak_kc_asm.py > keccak_kc.S

The state is 50 words in memory (a0), plain lanes: lane i is w[2i] (low word) and w[2i + 1] (high word), as
keccak.c's KECCAK_KC build keeps it. The routine

- loads each lane's two words and writes the lane into the unit with one kc.wr; the loads run two
  instructions ahead of the kc.wr that uses them (three register pairs in turn), so there is no load-use stall;
- runs kc.perm (24 cycles, the pipeline held);
- reads each lane back with kc.rdl and kc.rdh and stores it, a store every other instruction: the D-cache is
  write-through with a one-word write buffer, so back-to-back stores would wait for each other.

The instruction sequence is the same for every state, so the time does not depend on the data. Registers:
t0-t5 (caller-saved); no stack. Output: assembly on stdout.
"""


def kc_wr(lane, lo, hi):
    return f"  .insn r 0x0b, 7, 0, x{lane}, {lo}, {hi}      # kc.wr {lane}, {lo}, {hi}"


def kc_rd(rd, lane, high):
    return f"  .insn r 0x0b, 7, {2 if high else 1}, {rd}, x0, x{lane}      # kc.rd{'h' if high else 'l'} {rd}, {lane}"


PAIRS = [("t0", "t1"), ("t2", "t3"), ("t4", "t5")]
out = ["# keccak_f1600_kc: written by gen_keccak_kc_asm.py; Keccak-f[1600] on the 50-word state at a0",
       "  .text", "  .align 2", "  .globl keccak_f1600_kc", "  .type keccak_f1600_kc, @function", "keccak_f1600_kc:"]

# In: lanes 0..24. Loads of lane i+1 sit between the loads of lane i and its kc.wr.
LOOK = 1
for i in range(LOOK):
    lo, hi = PAIRS[i % 3]
    out += [f"  lw      {lo}, {8 * i}(a0)", f"  lw      {hi}, {8 * i + 4}(a0)"]
for i in range(25):
    j = i + LOOK
    if j < 25:
        lo, hi = PAIRS[j % 3]
        out += [f"  lw      {lo}, {8 * j}(a0)", f"  lw      {hi}, {8 * j + 4}(a0)"]
    lo, hi = PAIRS[i % 3]
    out.append(kc_wr(i, lo, hi))

out.append("  .insn r 0x0b, 7, 3, x0, x0, x0      # kc.perm")

# Out: reads and stores alternate; the stores of lane i follow the reads of lane i+1.
regs = ["t0", "t1", "t2", "t3"]
seq = []                          # (read reg, lane, high), in order
for i in range(25):
    seq += [(i, False), (i, True)]
pending = []                      # stores waiting: (reg, offset)
for n, (lane, high) in enumerate(seq):
    r = regs[n % 4]
    out.append(kc_rd(r, lane, high))
    if len(pending) >= 2:
        reg, off = pending.pop(0)
        out.append(f"  sw      {reg}, {off}(a0)")
    pending.append((r, 8 * lane + (4 if high else 0)))
for reg, off in pending:
    out.append(f"  sw      {reg}, {off}(a0)")
out += ["  ret", "  .size keccak_f1600_kc, .-keccak_f1600_kc", ""]
print("\n".join(out))

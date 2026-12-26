#!/usr/bin/env python3
"""Cycles per kernel of dense_sdot4.c from its pipeline trace, with the D-cache stall cycles shown separately.

Usage: dense_sdot4_report.py <dense.pipe>
Every figure is RTL simulation (Icarus), cold = first pass, warm = second pass."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "scripts"))
import pipeview  # noqa: E402

NAMES = [(0, "plain RV32IMC, int8, C loop"), (4, "dmac int16, C loop"), (8, "sdot4 int8, C loop"),
         (12, "dmac int16, lw.a + hardware loop (lp.end)"), (16, "dmac int16, lw.a + dmac.lp"),
         (20, "sdot4 int8, lw.a + hardware loop (lp.end)")]
MACS = 64 * 32


def main():
    cyc = pipeview.read_pipe(sys.argv[1])
    at = {}
    for c in cyc:                                    # BENCH_MARK(n) = slti zero, zero, n
        if c.valid_wb and c.raw_wb & 0xFFFFF == 0x02013 and (c.raw_wb >> 15) & 0x1F == 0:
            at.setdefault(c.raw_wb >> 20, c.n)
    by_n = {c.n: c for c in cyc}
    print(f"{'kernel':50} {'pass':5} {'cycles':>7} {'D-stall':>8} {'no stall':>9} {'per MAC':>8} {'no-stall/MAC':>13}")
    for k, name in NAMES:
        for off, label in ((0, "cold"), (2, "warm")):
            a, b = at.get(k + off), at.get(k + off + 1)
            if a is None or b is None:
                continue
            stall = sum(1 for n in range(a, b) if n in by_n and by_n[n].dmem_stall)
            tot = b - a
            print(f"{name:50} {label:5} {tot:7d} {stall:8d} {tot - stall:9d} {tot / MACS:8.3f} {(tot - stall) / MACS:13.3f}")


if __name__ == "__main__":
    main()

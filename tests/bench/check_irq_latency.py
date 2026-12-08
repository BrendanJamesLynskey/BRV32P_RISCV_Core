#!/usr/bin/env python3
"""Interrupt latency guard (REQ-INT-6): read the log tests/isa/tb_isa.v writes for directed/irq_latency (+irqlat), print the
best and worst latency of each situation, and fail if the worst fetch latency of a situation exceeds its bound in
irq_latency_bound.json, or if a situation has too few interrupts to mean anything.

  check_irq_latency.py [tests/isa/build/irq_latency.log] [--bounds tests/bench/irq_latency_bound.json]

Each log line is "irq <case> <take> <fetch> <retire>": cycles from the cycle MTIP first rises (0) to the first cycle the core's
irq_take is high (the interrupt is chosen in EX), the cycle the handler's first instruction is delivered to the pipeline (the figure the requirement bounds), and
the cycle it retires. Case 0 is the warm-up (not bounded)."""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("log", nargs="?", default=os.path.join(ROOT, "tests", "isa", "build", "irq_latency.log"))
    ap.add_argument("--bounds", default=os.path.join(HERE, "irq_latency_bound.json"))
    a = ap.parse_args()
    bounds = json.load(open(a.bounds))
    rows = {}
    for line in open(a.log):
        f = line.split()
        if len(f) == 5 and f[0] == "irq":
            rows.setdefault(int(f[1]), []).append(tuple(int(x) for x in f[2:]))
    bad = 0
    print(f"{'case':<5}{'interrupts':>11}{'take min-max':>14}{'fetch min-max':>15}{'retire min-max':>16}{'bound':>7}  situation")
    worst_all = 0
    for c, spec in sorted(bounds["cases"].items(), key=lambda kv: int(kv[0])):
        r = rows.get(int(c), [])
        if len(r) < bounds["min_samples_per_case"]:
            print(f"{c:<5}{len(r):>11}  too few interrupts (need {bounds['min_samples_per_case']})  {spec['name']}")
            bad += 1
            continue
        col = lambda k: (min(x[k] for x in r), max(x[k] for x in r))
        t, f, e = col(0), col(1), col(2)
        flag = ""
        if f[1] > spec["bound"]:
            flag = "  EXCEEDS THE BOUND"
            bad += 1
        worst_all = max(worst_all, f[1])
        print(f"{c:<5}{len(r):>11}{t[0]:>9}-{t[1]:<4}{f[0]:>10}-{f[1]:<4}{e[0]:>11}-{e[1]:<4}{spec['bound']:>7}  {spec['name']}{flag}")
    if worst_all > bounds["overall_bound"]:
        print(f"worst case {worst_all} exceeds the overall bound {bounds['overall_bound']}")
        bad += 1
    print(f"worst fetch latency {worst_all} cycles, overall bound {bounds['overall_bound']}: " + ("FAIL" if bad else "OK"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

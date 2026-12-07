#!/usr/bin/env python3
"""check_cycles.py — the benchmark-cycle gate of REQ-PERF-4: compare each kernel's cycles in a run_bench.sh report with
the committed baseline, tests/bench/cycle_baseline.json, and fail on an increase that the baseline does not record.

  tests/bench/check_cycles.py tests/bench/build/report.txt [--base-ref origin/main]

Rules:
- a kernel at or below its baseline passes; one below it is listed as faster (lower the baseline to keep the gain);
- a kernel above its baseline fails. To accept the increase, the pull request raises that kernel's value in
  cycle_baseline.json and adds an entry to "accepted" with the kernel, the old and the new value, the date and the reason;
- with --base-ref (CI), every kernel whose baseline is higher than at that ref must have such an entry (to = the new value),
  so a baseline cannot be raised silently;
- a kernel missing from the report, or in the report but not in the baseline, fails (the set of kernels is part of it).
The cycles are the simulator's (Icarus, cycle-exact for the RTL), so a change is a change, with no noise to allow for.
"""
import argparse
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "cycle_baseline.json")
REL = "tests/bench/cycle_baseline.json"


def read_report(path):
    """{kernel: cycles} from the kernel table of bench_report.py (name, then cycles, then instructions)."""
    out = {}
    with open(path) as f:
        for ln in f:
            m = re.match(r"^(\S.*?)\s+(\d+)\s+(\d+)\s+\d+\.\d+\s", ln)
            if m:
                out[m.group(1)] = int(m.group(2))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("report")
    ap.add_argument("--base-ref", help="git ref whose baseline a raised value must be accepted against (CI: origin/main)")
    ap.add_argument("--write", action="store_true", help="write the report's cycles as the baseline (keeps 'accepted')")
    a = ap.parse_args()
    got = read_report(a.report)
    if not got:
        sys.exit(f"check_cycles: no kernel rows in {a.report}")
    base = json.load(open(BASE)) if os.path.exists(BASE) else {"kernels": {}, "accepted": []}
    if a.write:
        base["kernels"] = dict(sorted(got.items()))
        json.dump(base, open(BASE, "w"), indent=2)
        open(BASE, "a").write("\n")
        print(f"check_cycles: wrote {len(got)} kernels to {REL}")
        return
    want = base["kernels"]
    acc = base.get("accepted", [])
    bad = []
    for k in sorted(set(want) | set(got)):
        if k not in got:
            bad.append(f"{k}: in the baseline but not in the report")
        elif k not in want:
            bad.append(f"{k}: in the report ({got[k]} cycles) but not in the baseline: add it to {REL}")
        elif got[k] > want[k]:
            bad.append(f"{k}: {got[k]} cycles, baseline {want[k]} (+{got[k] - want[k]}): raise it in {REL} and add an "
                       f"'accepted' entry with the reason, or find the slowdown")
        elif got[k] < want[k]:
            print(f"faster: {k}: {got[k]} cycles, baseline {want[k]} ({got[k] - want[k]}); lower the baseline to keep the gain")
    if a.base_ref:
        try:
            old = json.loads(subprocess.run(["git", "show", f"{a.base_ref}:{REL}"], capture_output=True, text=True,
                                            check=True).stdout)["kernels"]
        except (subprocess.CalledProcessError, ValueError, KeyError):
            old = {}
            print(f"check_cycles: no baseline at {a.base_ref}; nothing to compare the raised values with")
        for k, v in want.items():
            if k in old and v > old[k] and not any(e.get("kernel") == k and e.get("to") == v and e.get("reason") for e in acc):
                bad.append(f"{k}: baseline raised from {old[k]} to {v} without an 'accepted' entry (kernel, from, to, date, reason)")
    if bad:
        print("check_cycles: FAIL")
        for b in bad:
            print("  " + b)
        sys.exit(1)
    print(f"check_cycles: PASS ({len(got)} kernels at or below the baseline)")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""check_xsim_inputs.py — what the xsim-only UVM bench needs from the RTL, checked without Vivado (CI has none).

1. The SoC elaborates in slang with no error. Like xvlog, slang rejects an identifier used above its declaration,
   which Icarus and Verilator accept.
2. Each mutant of tests/uvm/mutants.tsv still applies: its old text is in the RTL file exactly once.

Needs: pip install pyslang==12.3.0. Exits non-zero on any failure.
"""
import csv
import glob
import os
import sys

from pyslang.driver import Driver

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
bad = 0

src = [f for d in ("core", "cache", "bus", "periph") for f in sorted(glob.glob(f"rtl/{d}/*.v"))] + ["rtl/brv32p_soc.v"]
d = Driver()
d.addStandardArgs()
ok = d.parseCommandLine(" ".join(["slang", "-Wnone", "-I", "rtl/pkg", "-I", "rtl/core", "--top", "brv32p_soc"] + src))
ok = ok and d.processOptions() and d.parseAllSources()
if ok:
    d.reportCompilation(d.createCompilation(), True)
    ok = d.reportDiagnostics(True)
print(f"slang: {len(src)} files, {'no error' if ok else 'ERRORS (above)'}")
bad += not ok

with open("tests/uvm/mutants.tsv") as f:
    rows = list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))
for r in rows:
    with open(r["file"]) as f:
        n = f.read().count(r["old"])
    if n != 1:
        print(f"ERROR: mutant {r['id']}: its text is in {r['file']} {n} times, not once")
        bad += 1
print(f"mutants: {len(rows)} checked")
sys.exit(1 if bad or not rows else 0)

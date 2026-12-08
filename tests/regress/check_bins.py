#!/usr/bin/env python3
"""Fail if a coverage bin is unhit, or if the bin count the documents quote differs from the sum.

  check_bins.py [--expect N]

Sums declared and hit bins from the unit benches' coverage JSON (tests/units/build/cov/cov_*.json) and from the
pyuvm D-cache environment's (tests/pyuvm/build/cov/cov_dcache_sets*.json; the 4-set and 64-set runs declare the
same bins, so the D-cache is counted once, from the 4-set run, and the 64-set run is checked to match it). The
figure to compare with is the `unitbins` fact in site/build.py, which the site and the documents quote;
`--expect N` replaces it (used to prove the check fails). Run after tests/units/run_units.py and
tests/pyuvm/run_dcache.py at both sizes, in CI (.github/workflows/units.yml) on their fresh output.
"""
import argparse
import glob
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def count(path):
    """(declared, hit, unhit names) of one coverage JSON."""
    d = json.load(open(path))
    tot = got = 0
    miss = []
    if "bins" in d:
        for name, bins in d["bins"].items():
            for b in bins:
                tot += 1
                if d["hits"][name].get(str(b)):
                    got += 1
                else:
                    miss.append(f"{os.path.basename(path)}:{name}:{b}")
    else:
        for g, h in d.items():
            for b, v in h.items():
                tot += 1
                if v:
                    got += 1
                else:
                    miss.append(f"{os.path.basename(path)}:{g}:{b}")
    return tot, got, miss


def quoted():
    src = open(os.path.join(ROOT, "site", "build.py")).read()
    m = re.search(r'"unitbins":\s*\("(\d+)"', src)
    if not m:
        sys.exit("check_bins: the unitbins fact is not in site/build.py")
    return int(m.group(1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--expect", type=int, help="figure to compare with (default: the unitbins fact in site/build.py)")
    a = ap.parse_args()
    expect = a.expect if a.expect is not None else quoted()
    units = sorted(glob.glob(os.path.join(ROOT, "tests", "units", "build", "cov", "cov_*.json")))
    cache = sorted(glob.glob(os.path.join(ROOT, "tests", "pyuvm", "build", "cov", "cov_dcache_sets*.json")))
    if not units or not cache:
        sys.exit("check_bins: no coverage JSON found (run the unit benches and the D-cache environment first)")
    tot = got = 0
    miss = []
    for x in units:
        t, g, m = count(x)
        print(f"  {os.path.basename(x):28s} {g} of {t}")
        tot, got, miss = tot + t, got + g, miss + m
    ct = None
    for x in cache:
        t, g, m = count(x)
        print(f"  {os.path.basename(x):28s} {g} of {t}")
        miss += m
        if ct is None:
            ct, tot, got = t, tot + t, got + g
        elif t != ct:
            miss.append(f"{os.path.basename(x)}: declares {t} bins, the first D-cache run declared {ct}")
    print(f"coverage bins: {got} of {tot} hit; the documents quote {expect}")
    ok = True
    if miss:
        ok = False
        print("FAIL: unhit bins: " + ", ".join(miss))
    if tot != expect:
        ok = False
        print(f"FAIL: the bins declared sum to {tot}, the documents quote {expect}; fix the `unitbins` fact in "
              f"site/build.py and the documents that quote it")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()

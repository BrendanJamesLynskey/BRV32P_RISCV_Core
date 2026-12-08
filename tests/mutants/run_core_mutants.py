#!/usr/bin/env python3
"""run_core_mutants.py — REQ-VER-4: apply each seeded fault of core_mutants.py to a copy of the RTL and run the directed
tests (tests/isa/run_isa.sh directed/..., in lockstep with Spike when it is installed). A mutant is killed when at least
one directed test fails. Writes build/mutants/<id>.log and build/mutants/report.md; exits non-zero if any mutant survives.

  tests/mutants/run_core_mutants.py [-j 3] [mutant id ...]
RISCV_TESTS points at a riscv-tests checkout (default tests/isa/riscv-tests, as for run_isa.sh). XBRVDSP_LIB points at the DSP extension's Spike model (default: tools/spike_xbrvdsp/build/libxbrvdsp.so, built by
tools/spike_xbrvdsp/build.sh), as for run_isa.sh. Simulation only: each mutant waits for the load to fall under 6.
"""
import argparse
import concurrent.futures as cf
import glob
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import core_mutants as CM  # noqa: E402

OUT = os.path.join(ROOT, "build", "mutants")


def wait_for_load(limit=6.0):
    """Simulation-only jobs run without a heavy slot only while the load is under 6 (the shared PC's rule)."""
    import time
    while os.getloadavg()[0] >= limit:
        time.sleep(30)


def run(m):
    wait_for_load()
    w = os.path.join(OUT, "work", m["id"])
    shutil.rmtree(w, ignore_errors=True)
    os.makedirs(os.path.join(w, "tests"))
    shutil.copytree(os.path.join(ROOT, "rtl"), os.path.join(w, "rtl"))
    for d in ("isa", "directed", "bench"):
        shutil.copytree(os.path.join(ROOT, "tests", d), os.path.join(w, "tests", d), symlinks=True,
                        ignore=shutil.ignore_patterns("build", "riscv-tests"))
    shutil.copytree(os.path.join(ROOT, "scripts"), os.path.join(w, "scripts"))
    p = os.path.join(w, "rtl", m["file"])
    s = open(p).read()
    if s.count(m["old"]) != m.get("count", 1):
        return m, "invalid", f"old text found {s.count(m['old'])} times, expected {m.get('count', 1)}", []
    open(p, "w").write(s.replace(m["old"], m["new"]))
    tests = sorted("directed/" + os.path.basename(t)[:-2] for t in glob.glob(os.path.join(ROOT, "tests", "directed", "*.S")))
    log = os.path.join(OUT, m["id"] + ".log")
    with open(log, "w") as f:
        subprocess.run(["bash", os.path.join(w, "tests", "isa", "run_isa.sh")] + tests, cwd=w, stdout=f, stderr=subprocess.STDOUT,
                       env={**os.environ, "PIPE": "0",
                            "RISCV_TESTS": os.environ.get("RISCV_TESTS", os.path.join(ROOT, "tests", "isa", "riscv-tests")),
                            "XBRVDSP_LIB": os.environ.get("XBRVDSP_LIB", os.path.join(ROOT, "tools", "spike_xbrvdsp", "build", "libxbrvdsp.so"))},
                       timeout=5400)
    lines = [ln for ln in open(log) if ln.startswith("directed/")]
    fails = [ln.split()[0] for ln in lines if " FAIL" in ln]
    shutil.rmtree(w, ignore_errors=True)
    if not lines:   # nothing ran: a broken run, not a survivor
        return m, "error", "no test ran (see the log)", []
    return m, ("killed" if fails else "SURVIVED"), "", fails


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("-j", type=int, default=3)
    a = ap.parse_args()
    ms = [m for m in CM.M if not a.ids or m["id"] in a.ids]
    os.makedirs(OUT, exist_ok=True)
    rows = []
    with cf.ThreadPoolExecutor(a.j) as ex:
        for m, res, why, fails in ex.map(run, ms):
            print(f"{m['id']:<26} {res:<8} {', '.join(fails[:4])}{' ...' if len(fails) > 4 else ''} {why}", flush=True)
            rows.append((m, res, fails))
    killed = sum(r == "killed" for _, r, _ in rows)
    with open(os.path.join(OUT, "report.md"), "w") as f:
        f.write(f"Directed tests against seeded RTL faults: {killed} of {len(rows)} killed\n\n")
        f.write("| Mutant | What it breaks | Result | Directed tests that fail |\n|---|---|---|---|\n")
        for m, r, fails in rows:
            f.write(f"| `{m['id']}` | {m['note']} | {r} | {', '.join('`' + t + '`' for t in fails) or '—'} |\n")
    print(f"{killed} of {len(rows)} killed; report in build/mutants/report.md")
    sys.exit(0 if killed == len(rows) else 1)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""phase2_analyse.py DIR: the figures of doc/vsensor.md's phase-2 section from the CSVs that phase2_static.py wrote
(tap spacing from the phase sweep, idle noise, the mean of each load level with least-squares slopes, the drift run)."""
import csv, os, sys, statistics as st
D = sys.argv[1]; S = ["near", "other_region", "far"]
rd = lambda n: list(csv.DictReader(open(os.path.join(D, n))))
ph, idle, lv, dr = rd("phase.csv"), rd("idle.csv"), rd("levels.csv"), rd("drift.csv")
def fit(x, y):
    mx, my = st.mean(x), st.mean(y); sxx = sum((a - mx) ** 2 for a in x)
    b = sum((a - mx) * (c - my) for a, c in zip(x, y)) / sxx
    res = [c - (my + b * (a - mx)) for a, c in zip(x, y)]
    return b, (sum(e * e for e in res) / (len(x) - 2) / sxx) ** 0.5
for s in S:
    pts = [(int(r["ps_steps"]), float(r[s + "_mean"])) for r in ph if 8 < float(r[s + "_mean"]) < 120]
    b, e = fit(*zip(*pts))
    print(f"tap spacing {s}: {b:.3f} +- {e:.3f} taps per 17.86 ps step ({len(pts)} points) -> {17.86 / b:.1f} ps per tap")
for s in S:
    m = [float(r[s + "_mean"]) for r in idle]
    print(f"idle {s}: mean {st.mean(m):.4f} taps, in-window std {st.mean(float(r[s + '_std']) for r in idle):.4f}, "
          f"std of window means {st.stdev(m):.5f}, range {min(int(r[s + '_min']) for r in idle)}..{max(int(r[s + '_max']) for r in idle)} ({len(idle)} windows)")
v = [float(r["vccint_v"]) for r in idle]
print(f"idle XADC VCCINT {st.mean(v):.5f} V, std {st.stdev(v) * 1e3:.2f} mV; die {st.mean(float(r['temp_c']) for r in idle):.2f} C")
print("groups  near  other  far  VCCINT_V  die_C  RO")
for g in sorted({int(r["groups"]) for r in lv}):
    rr = [r for r in lv if int(r["groups"]) == g]
    print(g, " ".join(f"{st.mean(float(r[s + '_mean']) for r in rr):.4f}" for s in S),
          f"{st.mean(float(r['vccint_v']) for r in rr):.5f} {st.mean(float(r['temp_c']) for r in rr):.2f} {st.mean(int(r['ro']) for r in rr):.1f}")
x = [int(r["groups"]) for r in lv]
for s in S:
    b, e = fit(x, [float(r[s + "_mean"]) for r in lv]); print(f"slope {s}: {b * 1e3:+.2f} +- {e * 1e3:.2f} mtaps per group")
for k, u, f in (("vccint_v", "uV", 1e6), ("ro", "counts", 1), ("temp_c", "mC", 1e3)):
    b, e = fit(x, [float(r[k]) for r in lv]); print(f"slope {k}: {b * f:+.2f} +- {e * f:.2f} {u} per group")
t = [float(r["temp_c"]) for r in dr]; n = [float(r["near_mean"]) for r in dr]
print(f"drift at {dr[0]['groups']} groups: die {min(t):.2f}..{max(t):.2f} C, near {min(n):.3f}..{max(n):.3f} taps ({len(dr)} windows)")

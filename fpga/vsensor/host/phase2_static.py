#!/usr/bin/env python3
"""phase2_static.py OUT PORT [BAUD]: phase 2 of doc/vsensor.md on the board, unattended: (a) hello/status, (b) phase sweep at idle (tap spacing),
(c) idle noise (REQ-VS-2), (d) steady load levels up and down (REQ-VS-1, REQ-VS-4), (e) constant top load for
drift against die temperature (REQ-VS-4). Every row carries the XADC VCCINT and die temperature. CSVs to OUT."""
import sys, os, time, csv, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vsensor_host as V
OUT = sys.argv[1]; PORT = sys.argv[2]; BAUD = int(sys.argv[3]) if len(sys.argv) > 3 else 921600
os.makedirs(OUT, exist_ok=True)
def log(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a); print(s, flush=True)
    open(os.path.join(OUT, "run.log"), "a").write(s + "\n")
L = V.Link(PORT, BAUD); L.flush_in()
import signal
def _stop(sig, frm):
    try: L.wr("STREAM", 0); L.ctrl("LOAD_STOP"); L.wr("LOAD_HI", 0); L.wr("LOAD_LO", 0)
    finally: log("signal %d: load stopped" % sig); os._exit(1)
signal.signal(signal.SIGTERM, _stop); signal.signal(signal.SIGINT, _stop)
L.wr("STREAM", 0); time.sleep(0.1); L.flush_in(); L.ctrl("LOAD_STOP"); L.wr("LOAD_HI", 0); L.wr("LOAD_LO", 0)
h = L.hello(); log("hello", h)
st = L.status(); x = L.rd("XADC")
log("status", st, "VCCINT %.4f V die %.1f C RO %d" % (V.xadc_vccint_v(x & 0xFFFF), V.xadc_temp_c(x >> 16), L.rd("RO_COUNT")))
if not st["locked"]: sys.exit("MMCM not locked")
def stream(n, wl=17):
    L.wr("STREAM", (wl << 8) | 1); rows = []; t0 = time.time()
    while len(rows) < n:
        t, p = L.recv(30.0)
        if t == V.R_STREAM: d = V.decode_stream(p); d["t"] = time.time(); rows.append(d)
    L.wr("STREAM", 0); time.sleep(0.05); L.flush_in(); return rows
def flat(d, extra):
    r = dict(extra); r.update(t="%.3f" % d["t"], seq=d["seq"], n=d["n"], vccint_v="%.5f" % d["vccint_v"], temp_c="%.2f" % d["temp_c"], ro=d["ro"])
    for s in V.SENSORS:
        for k in ("mean", "std", "min", "max"): r[f"{s}_{k}"] = d[s][k]
    return r
def save(name, rows):
    with open(os.path.join(OUT, name), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    log("wrote", name, len(rows), "rows")
# (b) phase sweep at idle, wide: one step = 17.86 ps
def goto(target):
    while True:
        pos = V.struct.unpack("<i", V.struct.pack("<I", L.rd("PS_POS") & 0xFFFFFFFF))[0]
        if pos == target: return
        L.ctrl("PS_INC" if pos < target else "PS_DEC")
        while L.status()["ps_busy"]: pass
ph = []
for target in range(-160, 1, 4):
    goto(target); d = stream(4, 16)[-1]; ph.append(flat(d, dict(ps_steps=target)))
save("phase.csv", ph)
def margin(r): return min(min(float(r[f"{s}_mean"]), 128 - float(r[f"{s}_mean"])) for s in V.SENSORS)
best = max(ph, key=margin)
if margin(best) < 16: log("no phase puts all three sensors 16 taps inside the range; best", best["ps_steps"], margin(best)); sys.exit(2)
PS = int(best["ps_steps"]); goto(PS)
log("operating phase %d steps (%.0f ps); idle counts" % (PS, PS * 17.86), [round(float(best[f"{s}_mean"]), 2) for s in V.SENSORS])
# (c) idle noise: 100 windows of 2^17 samples
save("idle.csv", [flat(d, dict(groups=0, ps=PS)) for d in stream(500)])
# (d) steady levels, up then down; (e) constant top load
if not L.status()["interlock_open"]:
    log("interlock closed (SW0 down): load steps skipped"); sys.exit(0)
safe = h["safe_groups"]; levels = list(range(0, safe + 1, 2)); seq = levels + levels[::-1][1:]
rows = []
L.wr("LOAD_PERIOD", 1000); L.wr("LOAD_DUTY", 500); L.wr("LOAD_NPER", 0)
try:
    for rep in range(2):
        for g in seq:
            L.ctrl("LOAD_STOP"); L.wr("LOAD_HI", g); L.wr("LOAD_LO", g)
            if g: L.ctrl("LOAD_START")
            time.sleep(3.0)
            s = L.status()
            if not s["locked"]: raise RuntimeError("lost lock at %d groups" % g)
            for d in stream(40): rows.append(flat(d, dict(ps=PS, rep=rep, groups=g, running=int(s["load_running"]))))
            log("rep %d groups %2d VCCINT %s V die %s C near %.3f" % (rep, g, rows[-1]["vccint_v"], rows[-1]["temp_c"], rows[-1]["near_mean"]))
    save("levels.csv", rows)
    L.ctrl("LOAD_STOP"); L.wr("LOAD_HI", safe); L.wr("LOAD_LO", safe); L.ctrl("LOAD_START")
    drift = []
    for i in range(20):   # about 10 min, 30 s apart
        s = L.status()
        if not s["locked"]: raise RuntimeError("lost lock during drift run")
        for d in stream(5): drift.append(flat(d, dict(groups=safe, block=i)))
        log("drift %d die %s C near %.3f" % (i, drift[-1]["temp_c"], drift[-1]["near_mean"]))
        time.sleep(30)
    save("drift.csv", drift)
finally:
    try: L.ctrl("LOAD_STOP"); L.wr("LOAD_HI", 0); L.wr("LOAD_LO", 0)
    except Exception: pass
    log("load stopped")
log("DONE")

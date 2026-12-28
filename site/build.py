#!/usr/bin/env python3
"""Build site/ from the repo's docs, so the numbers cannot drift from them.

  site/build.py            rebuild site/data.js and site/index.html from the docs
                           and the committed traces; exit 1 if a quoted number is
                           not in the doc it cites
  site/build.py --traces   also regenerate site/data/trace_*.json from
                           tests/isa/build/*.pipe (run tests/isa/run_isa.sh first)
  site/build.py --check    build into memory and exit 1 if site/ differs (CI), sub-pages included

Reads: doc/industry_benchmarks.md (the Performance page), doc/cpi_breakdown.md, doc/branch_prediction.md, doc/cache_sweeps.md and
README.md (the Fmax history), and doc/*.md for the extension figures. site/src/
holds the pages: _layout.html is the shared head, header, nav, theme script and footer; index.html and every other
<name>.html there build to site/<name>.html. {{fact:key}} becomes a link to the doc the number came from; on a
sub-page with a data file, {{cite:a,b}} becomes numbered links into its {{sources}} list.
"""
import json, os, re, subprocess, sys
from html import escape as html_escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SITE = os.path.join(ROOT, "site")
REPO_URL = "https://github.com/BrendanJamesLynskey/BRV32P_RISCV_Core"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def cells(ln):
    """The cells of one markdown table row. A | inside a code span, as in `J(z || c)`, does not end a cell."""
    spans = []
    def keep(m):
        spans.append(m.group(0))
        return f"\0{len(spans) - 1}\0"
    held = re.sub(r"`[^`]*`", keep, ln.strip()).strip("|")
    return [re.sub(r"\0(\d+)\0", lambda m: spans[int(m.group(1))], c).strip() for c in held.split("|")]


def tables(text):
    """Every markdown table as (preceding heading, header cells, rows of cells)."""
    out, head, lines = [], "", text.split("\n")
    i = 0
    while i < len(lines):
        ln = lines[i]
        if ln.startswith("#"):
            head = ln.lstrip("# ").strip()
        if ln.startswith("|") and i + 1 < len(lines) and re.match(r"^\|[\s:|-]+\|$", lines[i + 1]):
            hdr = cells(ln)
            rows = []
            i += 2
            while i < len(lines) and lines[i].startswith("|"):
                rows.append(cells(lines[i]))
                i += 1
            out.append((head, hdr, rows))
            continue
        i += 1
    return out


def num(s):
    s = s.replace(",", "").replace("*", "").strip()
    if s in ("-", ""):
        return 0.0
    m = re.match(r"-?[\d.]+", s)
    return float(m.group(0)) if m else 0.0


# ---- the figures quoted in prose: key -> (display, doc, substring that must be in that doc)
FACTS = {
    "aes": ("4.7×", "doc/crypto_extensions.md", "4.7× the T-table"),
    "sha": ("1.83×", "doc/crypto_extensions.md", "(1.83×)"),
    "crc": ("4.2×", "doc/crypto_extensions.md", "(4.2×)"),
    "poly": ("6.1×", "doc/lattice_crypto.md", "6.1× on a polynomial product"),
    "kemwhole": ("1.19×", "doc/lattice_crypto.md", "1.19×"),
    "energy": ("7.8×", "doc/lattice_crypto.md", "7.8× less"),
    "iso": ("3 mW", "doc/lattice_crypto.md", "That is 3 mW"),
    "decaps": ("164,293", "doc/lattice_crypto.md", "425,600 -> **164,293** |"),
    "keccak": ("2.59×", "doc/lattice_crypto.md", "Decaps with Xbrvdsp is 2.59 times faster"),
    "fmax": ("72.7 MHz", "README.md", "**72.7 MHz**"),
    "luts": ("15,684", "README.md", "15,684"),
    "ffs": ("10,954", "README.md", "10,954"),
    "bram": ("11", "README.md", "| Block RAM (36 Kb tiles) | 11 |"),
    "dsp48": ("17", "README.md", "| DSP48 | 17 |"),
    "pwr": ("236 mW", "README.md", "236 mW"),
    "levels": ("18", "README.md", "18 logic levels, 14.9 ns, 74% routing"),
    "route": ("74%", "README.md", "74% routing"),
    "bp2": ("14.497%", "doc/branch_prediction.md", "14.497%"),
    "bp3": ("4.530%", "doc/branch_prediction.md", "4.530%"),
    "bp4": ("3.810%", "doc/branch_prediction.md", "3.810%"),
    "bp0": ("70.931%", "doc/branch_prediction.md", "70.931%"),
    "kem1w": ("11.37", "doc/cache_sweeps.md", "11.37"),
    "kem2w": ("16.61", "doc/cache_sweeps.md", "16.61"),
    "kem4w": ("26.43", "doc/cache_sweeps.md", "26.43"),
    "isa": ("186", "doc/zcb_zicond.md", "186 of 186 ISA and directed tests"),
    "formal": ("115 of 115", "doc/verification/01-formal.md", "115 of 115 checks pass"),
    "pdr": ("14 s", "doc/verification/01-formal.md", "| AXI fabric, VALID/READY and routing | `abc pdr`, unbounded | pass | 14 s |"),
    "dcbmc": ("depth 11", "doc/verification/01-formal.md", "| D-cache, same claim | BMC, 11, 2 sets | pass |"),
    "dcind": ("unbounded", "doc/verification/01-formal.md", "| D-cache against a flat memory, one word at any address | k-induction (Yices, k = 4), unbounded, 2 sets / 4 sets | pass |"),
    "icind": ("unbounded", "doc/verification/01-formal.md", "| I-cache against a flat memory, one word at any address | k-induction (Yices, k = 4), unbounded, 2 sets / 4 sets | pass |"),
    "divind": ("unbounded", "doc/verification/01-formal.md", "| Divider (real) against the RISC-V rules | k-induction (Yices, k = 3), unbounded | pass |"),
    "ctx": ("368 cycles", "doc/rtos.md", "| Context switch, DSP state saved | **368**"),
    "dspsave": ("+100 cycles", "doc/rtos.md", "**+100 cycles per context switch (+37%)**"),
    "tick": ("9,994 cycles", "doc/rtos.md", "9,994 mean over 60 ticks"),
    "rtospass": ("800648 cycles", "doc/rtos.md", "RESULT PASS 800648 cycles 348621 retired"),
    "randseeds": ("40", "doc/verification/02-random-and-coverage.md", "Forty random seeds"),
    "isa113": ("113", "doc/verification/02-random-and-coverage.md", "all 113 ISA, directed and new tests pass"),
    "uvmruns": ("56 of 56", "doc/verification/04-uvm.md", "**56 of 56 runs pass**"),
    "uvminsn": ("72,086", "doc/verification/04-uvm.md", "| Compared with Spike, instruction by instruction | 72,086 |"),
    "unitbins": ("454", "doc/verification/testplan.md", "454 of 454 bins"),
    "evict": ("483 evictions in one run", "doc/verification/03-cocotb-pyuvm.md", "483 evictions in 622 accesses"),
    "kill": ("255 of 262", "doc/verification/03-cocotb-pyuvm.md", "255 of 262 killed (97%)"),
    "hpm": ("cycle for cycle", "doc/performance_counters.md", "cycle for cycle"),
    "boardpwr": ("0.287 W", "doc/board_bringup.md", "0.287 W total"),
    "kemmasked": ("4,414,267 cycles", "doc/masked_mlkem.md", "| Reference C | 1,340,812 | 752,317 | 1,974,015 | 4,823,414 | 4,364,817 | 4,841,373 | **4,414,267** | 5.87x |"),
    "kemunmasked": ("752,317 cycles", "doc/masked_mlkem.md", "| Reference C | 1,340,812 | 752,317 | 1,974,015 | 4,823,414 | 4,364,817 | 4,841,373 | **4,414,267** | 5.87x |"),
    "maskcost": ("5.87 times", "doc/masked_mlkem.md", "| **4,414,267** | 5.87x |"),
    "maskwords": ("55,493", "doc/masked_mlkem.md", "**55,493**"),
    "tvlaun": ("82.7", "doc/leakage_assessment.md", "| 93 | 82.7 (FAIL) |"),
    "tvlabr": ("25.7", "doc/leakage_assessment.md", "| 163 | 25.7 (FAIL) |"),
    "tvlamk": ("18.8", "doc/leakage_assessment.md", "| 2999 | 18.8 (FAIL) |"),
    "tvlash": ("199.3", "doc/leakage_assessment.md", "| 1803 | 199.3 (FAIL) |"),
    "tvlama": ("3.6", "doc/leakage_assessment.md", "| 2858 | 3.6 (pass) |"),
    "tvlakc": ("4.4", "doc/leakage_assessment.md", "| 2726 | 4.4 (pass) |"),
    "tvlasa": ("3.5", "doc/leakage_assessment.md", "| 3527 | 3.5 (pass) |"),
    "soakprog": ("431,759 programs", "doc/board_soak.md", "431,759 programs"),
    "soakinstr": ("21.7 billion instructions", "doc/board_soak.md", "21.7 billion instructions"),
    "soakcyc": ("84.0 billion cycles", "doc/board_soak.md", "84.0 billion cycles"),
    "soakirq": ("19.54 million interrupts", "doc/board_soak.md", "19.54 million interrupts"),
    "ctboard1": ("1,397,493", "doc/constant_time.md", "| 1 (two runs each way) | 1,397,493 | 1,397,493 |"),
    "ctboard6": ("1,481,245", "doc/constant_time.md", "| 6 | 1,481,245 | 1,481,245 |"),
    "soak17": ("17 of the first 120 seeds", "doc/board_soak.md", "seeds 1-120, 17 mismatches"),
    "stftdsp": ("70,439", "doc/stft_demo.md", "69,264, 70,439, 72,443 | 43.0 %"),
    "stftdsppct": ("43.0%", "doc/stft_demo.md", "**R5 (60 % or less for the Xbrvdsp build) is met on the board: 43.0 %**"),
    "stftplain": ("88,204", "doc/stft_demo.md", "86,773, 88,204, 90,359 | 53.8 %"),
    "stftplainpct": ("53.8%", "doc/stft_demo.md", "**The plain build also keeps up in the STFT view**, at 53.8 % of the hop"),
    "stftmic": ("70,519", "doc/stft_demo.md", "cycles per frame 69,336, 70,519, 74,347 (min, mean, max)"),
    "stftlat": ("1.4 ms", "doc/stft_demo.md", "| **Latency (R3)** | **1.4 ms** in all ten grabs"),
    "cqtdsp": ("622,829", "doc/stft_demo.md", "622,482, 622,829, 623,153 | 95.0 %"),
    "cqtdsppct": ("95.0%", "doc/stft_demo.md", "the Xbrvdsp constant-Q frame takes 95.0 % of its hop against the 80 % asked for"),
    "cqtplain": ("821,240", "doc/stft_demo.md", "820,882, 821,240, 821,508 | 125.3 %"),
    "cqtplainpct": ("125.3%", "doc/stft_demo.md", "The plain build needs 125.3 % of the hop"),
    "demo_kem_board": ("426,789", "doc/kem_demo.md", "Decaps 426,789**"),
    "demo_kem_ref": ("748,231", "doc/kem_demo.md", "Decaps 748,231 (board measurement"),
    "demo_formal": ("122 of 122", "doc/verification/01-formal.md", "122 of 122 checks pass in the run's summary table"),
    "demo_stft_dsp": ("69,947", "doc/stft_demo.md", "| frame | 167,269 | **87,909** | 130,844 | **69,947** |"),
    "demo_stft_dsp_pct": ("42.7%", "doc/stft_demo.md", "| 102.1 % | **53.7 %** | 79.9 % | **42.7 %** |"),
    "demo_stft_plain": ("87,909", "doc/stft_demo.md", "| frame | 167,269 | **87,909** | 130,844 | **69,947** |"),
    "demo_stft_plain_pct": ("53.7%", "doc/stft_demo.md", "| 102.1 % | **53.7 %** | 79.9 % | **42.7 %** |"),
    "demo_stft_spike": ("10,600,199", "doc/stft_demo.md", "MATCH 10,600,199 instructions"),
    "demo_viv_wns": ("+1.510 ns", "doc/stft_demo.md", "setup WNS **+1.510 ns**"),
    "demo_viv_pix": ("+3.256 ns", "doc/stft_demo.md", "setup WNS **+3.256 ns**"),
    "demo_viv_whs": ("+0.018 ns", "doc/stft_demo.md", "hold WNS\n+0.018 ns"),
    "demo_viv_lut": ("20,631", "doc/stft_demo.md", "**20,631 LUTs (32.5 %)**"),
    "demo_viv_bram": ("52", "doc/stft_demo.md", "**52 of 135 block-RAM tiles (38.5 %)**"),
    "mispen": ("three", "doc/cpi_breakdown.md", "the three bubbles of a branch resolved wrongly"),
}
DOCNAME = lambda p: p.split("/")[-1]


def fact(key):
    disp, doc, needle = FACTS[key]
    if _norm(needle) not in _norm(read(doc)):
        sys.exit(f"build.py: fact '{key}': {needle!r} is not in {doc}")
    return f'<a class="fact" href="{REPO_URL}/blob/main/{doc}" title="source: {doc}">{disp}</a>'


def cpi_data():
    t = tables(read("doc/cpi_breakdown.md"))
    rows, causes = [], None
    for head, hdr, body in t:
        if hdr[:4] == ["benchmark", "instrs", "cycles", "CPI"]:
            causes = hdr[4:-1]
            for r in body:
                rows.append({"name": r[0], "instrs": int(num(r[1])), "cycles": int(num(r[2])),
                             "cpi": num(r[3]), "stall": [num(x) for x in r[4:-1]], "largest": r[-1],
                             "group": "kem" if r[0].startswith("ML-KEM-512") else "kernel"})
    assert rows and causes, "CPI table not found"
    return {"causes": causes, "rows": rows}


def bp_data():
    t = tables(read("doc/branch_prediction.md"))
    out = {"overall": [], "per": []}
    for head, hdr, body in t:
        if hdr[:3] == ["predictor", "cond. branches", "mispredicts"] and not out["overall"]:
            out["overall"] = [{"name": r[0], "branches": int(num(r[1])), "mis": int(num(r[2])),
                               "rate": r[3], "cpi": num(r[5])} for r in body]
        if hdr[0] == "benchmark" and "gshare" in hdr and not out["per"]:
            for r in body:
                cells = []
                for c in r[2:]:
                    a, b = c.split("/")
                    cells.append([num(a), num(b)])
                out["per"].append({"name": r[0], "bpk": num(r[1]), "cells": cells})
            out["kinds"] = hdr[2:]
    assert out["overall"] and out["per"], "predictor tables not found"
    return out


def cache_data():
    text = read("doc/cache_sweeps.md")
    out, cur = [], None
    for head, hdr, body in tables(text):
        if hdr[:3] == ["size", "misses", "miss rate"]:
            cur = {"title": head, "sizes": [], "mpk": [], "comp": [], "cap": [], "conf": [], "cpi": []}
            for r in body:
                cur["sizes"].append(r[0]); cur["mpk"].append(num(r[3]))
                cur["comp"].append(int(num(r[4]))); cur["cap"].append(int(num(r[5])))
                cur["conf"].append(int(num(r[6]))); cur["cpi"].append(num(r[8]))
            out.append(cur)
        elif hdr[:3] == ["size", "1-way", "2-way"] and cur is not None:
            cur["ways"] = {r[0]: [num(c.split("(")[0]) for c in r[1:]] for r in body}
    heads = re.findall(r"^#### (.*)$", text, re.M)
    for c, h in zip(out, heads):
        c["title"] = h
    return out


def fmax_data():
    text = read("README.md")
    seg = text[text.index("**How it got here.**"):]
    for head, hdr, body in tables(seg):
        if hdr[:2] == ["Change", "Fmax"]:
            rows = []
            for r in body:
                m = re.search(r"([\d.]+) MHz", r[1])
                rows.append({"change": r[0].replace("**", ""), "mhz": float(m.group(1)), "path": r[2].replace("**", ""), "rejected": "not merged" in r[0]})
            return rows
    sys.exit("build.py: Fmax table not found")


def traces():
    specs = json.load(open(os.path.join(SITE, "traces.json")))
    out = []
    for s in specs:
        p = os.path.join(SITE, "data", f"trace_{s['id']}.json")
        out.append({**s, "data": json.load(open(p))})
    return out


def make_traces():
    b = os.path.join(ROOT, "tests/isa/build")
    specs = json.load(open(os.path.join(SITE, "traces.json")))
    for s in specs:
        cmd = [sys.executable, os.path.join(ROOT, "scripts/pipeview.py"), "json", f"{b}/{s['test']}.pipe",
               "--dis", f"{b}/{s['test']}.dis", "-o", os.path.join(SITE, "data", f"trace_{s['id']}.json")]
        cmd += ["--event", s["event"], "--skip", str(s.get("skip", 0))] if "event" in s else ["--from", str(s["from"])]
        cmd += ["--cycles", str(s["cycles"])]
        subprocess.run(cmd, check=True)


def bp_stream():
    d = json.load(open(os.path.join(SITE, "data", "bp_stream.json")))
    sys.path.insert(0, SITE)
    import bp_model
    kinds, mis = bp_model.run(d["branches"])
    return {"test": d["test"], "source": d["source"], "branches": d["branches"], "kinds": kinds, "mis": mis}


def bugs():
    out = {}
    for key, title, teach in (("csrw", "csrw mepc; mret", "the CSR write is lost"), ("lp", "lp.sets with an odd value", "the loop goes back to an odd address")):
        out[key] = []
        for tag, label in (("pre", "before the fix"), ("post", "after the fix")):
            p = os.path.join(SITE, "data", f"bug_{key}_{tag}.json")
            out[key].append({"id": f"{key}_{tag}", "title": f"{title}, {label}", "teach": teach if tag == "pre" else "the same program on the fixed core", "data": json.load(open(p))})
    out["axi"] = json.load(open(os.path.join(SITE, "data", "bug_axi.json")))
    return out


def coverage_html():
    text = read("tests/random/logs/coverage_tables.txt")
    t = tables(text)[0]
    hdr, rows = t[1], t[2]
    h = ["<table><caption class=sr>Functional coverage cells hit, by the source of the traces</caption><thead><tr>" + "".join(f"<th scope=col>{c}</th>" for c in hdr) + "</tr></thead><tbody>"]
    for r in rows:
        h.append("<tr>" + "".join((f"<th scope=row>{c}</th>" if i == 0 else f"<td>{c}</td>") for i, c in enumerate(r)) + "</tr>")
    h.append("</tbody></table>")
    holes = []
    for m in re.finditer(r"empty cells in (\w+) \((\d+)\):\n((?:  .*\n?)+)", text):
        cells = [c.strip() for c in m.group(3).strip().split("\n")]
        holes.append(f"<div><b>{m.group(1)}: {m.group(2)} empty</b><ul>" + "".join(f"<li>{c}</li>" for c in cells) + "</ul></div>")
    return "".join(h) + '<div class="covgrid">' + "".join(holes) + "</div>"


def nightly_html():
    """The nightly results: a table, one row per night, and a line chart of three percentages over time
    (tests passed, coverage bins hit, mutants killed). The history is site/data/nightly_history.json, which
    tests/regress/collect_history.py fills from the nightly-results branch; empty values are left out, not zero."""
    path = os.path.join(SITE, "data", "nightly_history.json")
    rows = json.load(open(path)) if os.path.exists(path) else []
    if not rows:
        return "<p>No nightly run has been recorded yet.</p>"
    def pct(a, b):
        return None if not b else 100.0 * a / b
    pts = []
    for r in rows:
        t, c, m, rd = r.get("tests"), r.get("coverage_bins"), r.get("mutation"), r.get("random")
        pts.append({"date": r["date"],
                    "tests": pct(t["total"] - t["failed"], t["total"]) if t else None,
                    "cov": pct(c["hit"], c["total"]) if c else None,
                    "mut": pct(m["killed"], m["killed"] + m["survived"]) if m else None,
                    "rnd": pct(rd["passed"], rd["total"]) if rd else None})
    cell = lambda v: "n/a" if v is None else f"{v:.1f}%"
    t = ["<table><caption class=sr>Nightly verification results, one row per night</caption><thead><tr><th scope=col>Night</th>"
         "<th scope=col>Commit</th><th scope=col>Bench tests passed</th><th scope=col>Coverage bins hit</th>"
         "<th scope=col>Mutants killed</th><th scope=col>Random seeds passed</th></tr></thead><tbody>"]
    for r, q in zip(rows[-14:], pts[-14:]):
        c, m, tt, rd = r.get("coverage_bins"), r.get("mutation"), r.get("tests"), r.get("random")
        t.append(f"<tr><th scope=row>{r['date']}</th><td><code>{r.get('commit', '')}</code></td>"
                 f"<td>{(str(tt['total'] - tt['failed']) + ' of ' + str(tt['total'])) if tt else 'n/a'}</td>"
                 f"<td>{(str(c['hit']) + ' of ' + str(c['total'])) if c else 'n/a'}</td>"
                 f"<td>{(str(m['killed']) + ' of ' + str(m['killed'] + m['survived'])) if m else 'n/a'}</td>"
                 f"<td>{(str(rd['passed']) + ' of ' + str(rd['total'])) if rd else 'n/a'}</td></tr>")
    t.append("</tbody></table>")
    W, H, L, B, T = 640, 200, 44, 28, 12
    n = len(pts)
    x = lambda i: L + (W - L - 16) * (0.5 if n == 1 else i / (n - 1))
    y = lambda v: T + (H - T - B) * (1 - (v - 50) / 50.0)       # a 50% to 100% axis: the numbers live near the top
    svg = [f'<svg viewBox="0 0 {W} {H}" role="img" aria-label="Nightly pass rate, coverage and mutants killed over time" class="nchart">']
    for g in (50, 75, 100):
        svg.append(f'<line x1="{L}" x2="{W - 16}" y1="{y(g):.1f}" y2="{y(g):.1f}" stroke="var(--line)"/>'
                   f'<text x="{L - 6}" y="{y(g) + 4:.1f}" text-anchor="end" font-size="11" fill="var(--mut)">{g}%</text>')
    cols = (("tests", "var(--c-c)", "tests passed"), ("cov", "var(--c-ok)", "coverage bins"), ("mut", "var(--c-a)", "mutants killed"), ("rnd", "var(--c-d)", "random seeds"))
    for k, col, name in cols:
        ps = [(x(i), y(max(50, q[k]))) for i, q in enumerate(pts) if q[k] is not None]
        if len(ps) > 1:
            svg.append(f'<polyline fill="none" stroke="{col}" stroke-width="2" points="{" ".join(f"{a:.1f},{b:.1f}" for a, b in ps)}"/>')
        for a, b in ps:
            svg.append(f'<circle cx="{a:.1f}" cy="{b:.1f}" r="3.5" fill="{col}"/>')
    svg.append(f'<text x="{L}" y="{H - 8}" font-size="11" fill="var(--mut)">{pts[0]["date"]}</text>'
               f'<text x="{W - 16}" y="{H - 8}" text-anchor="end" font-size="11" fill="var(--mut)">{pts[-1]["date"]}</text></svg>')
    legend = "".join(f'<span class="nl"><i style="background:{col}"></i>{name}</span>' for _, col, name in cols)
    return f'<div class="nlegend">{legend}</div>' + "".join(svg) + '<div class="tw" tabindex="0" role="region" aria-label="Nightly results table, scrolls sideways">' + "".join(t) + "</div>"


def mlkem_data():
    """Phases of one ML-KEM polynomial product, from the README's kernel table, and the per-product cycles and
    energy from doc/lattice_crypto.md (SAIF-based power, 100 MHz)."""
    rd = read("README.md")
    def row(name):
        for l in rd.split("\n"):
            if l.startswith(f"| `{name}"):
                return [num(x) for x in re.findall(r"[\d,]+", l.split("|")[3])]
        sys.exit(f"build.py: README has no kernel row {name}")
    ntt, ntt_x = row("mlkem_ntt`")[0], row("mlkem_ntt_ct2")[0]
    inv, inv_x = row("mlkem_invntt`")[:2]
    base, base_x = row("mlkem_basemul`")[:2]
    t = None
    for head, hdr, body in tables(read("doc/lattice_crypto.md")):
        if hdr[:3] == ["", "Vectorless", "Reference C, simulated"]:
            t = {r[0]: r for r in body}
            break
    assert t, "energy table not found"
    cyc = [int(num(c)) for c in t["Cycles per product (steady state)"][2:4]]
    dyn = [num(c.split(" ")[0]) for c in t["Dynamic power"][2:4]]
    stat = [num(c.split(" ")[0]) for c in t["Static power"][2:4]]
    uj = [num(c.split(" ")[0]) for c in t["Energy per product, with static"][2:4]]
    return {"phases": ["forward NTT of a", "forward NTT of b", "base multiplication", "inverse NTT"],
            "ref": [ntt, ntt, base, inv], "ext": [ntt_x, ntt_x, base_x, inv_x],
            "cycles": cyc, "dyn_mw": dyn, "static_mw": stat, "uj": uj}


def spec_html():
    """The requirement tables and the traceability table from doc/specification.md. Every evidence path must exist."""
    text = read("doc/specification.md")
    ts = tables(text)
    cls = {"Met": "met", "Partly met": "part", "Not met": "not", "Pending": "pend"}
    def badge(st):
        return f'<span class="st {cls[st]}">{html_escape(st)}</span>'
    def md(c):
        return re.sub(r"`([^`]+)`", r"<code>\1</code>", html_escape(c, quote=False))
    reqs, trace, groups = [], {}, []
    for head, hdr, rows in ts:
        if hdr == ["ID", "Requirement", "Acceptance criterion", "Status"]:
            groups.append((head, rows)); reqs += rows
        elif hdr == ["ID", "Verified by", "Result", "Evidence", "Board"]:
            short = [r[0] for r in rows if len(r) != len(hdr)]
            assert not short, f"specification.md: traceability rows without exactly {len(hdr)} cells: {short}"
            trace = {r[0]: r for r in rows}
    ids = [r[0] for r in reqs]
    # sub-criteria (REQ-ISA-3.1 ...) have their own traceability rows under their requirement's row
    subs = {k: v for k, v in trace.items() if re.fullmatch(r"REQ-[A-Z]+-\d+[a-z]?\.\d+", k)}
    trace = {k: v for k, v in trace.items() if k not in subs}
    assert len(set(ids)) == len(ids) and set(ids) == set(trace), "specification.md: every requirement needs exactly one traceability row"
    assert all(k.rsplit(".", 1)[0] in trace for k in subs), "specification.md: a sub-criterion row has no requirement"
    rat = {}
    for m in re.finditer(r"^### (REQ-[A-Z]+-\d+[a-z]?): (.+)\n\n(.+)$", text.split("\n## Rationale", 1)[-1], re.M):
        rat[m.group(1)] = (m.group(2).strip(), m.group(3).strip())
    assert set(rat) == set(ids), "specification.md: every requirement needs exactly one Rationale entry"
    counts = {}
    for r in reqs:
        assert r[3] in cls, r[3]
        counts[r[3]] = counts.get(r[3], 0) + 1
    def board(c):
        """The Board cell: a dash, or text whose backticked repository paths become links (each must exist)."""
        def link(m):
            t = m.group(1)
            if "/" in t and " " not in t and "." in t.split("/")[-1]:
                assert os.path.exists(os.path.join(ROOT, t)), f"specification.md: board evidence {t} does not exist"
                return f'<a href="{REPO_URL}/blob/main/{t}"><code>{t}</code></a>'
            return f"<code>{t}</code>"
        return re.sub(r"`([^`]+)`", link, html_escape(c, quote=False))
    out = []
    for head, rows in groups:
        gc = {}
        for r in rows:
            k = "met" if cls[r[3]] == "met" else cls[r[3]]
            gc[k] = gc.get(k, 0) + 1
        gsum = ", ".join(f"{gc[k]} {lab}" for k, lab in (("met", "met"), ("part", "partly met"), ("not", "not met"), ("pend", "pending")) if k in gc)
        gid = "spec-" + re.sub(r"[^a-z0-9]+", "-", head.lower()).strip("-")
        h = [f'<details class="dr" id="{gid}"><summary>{html_escape(head)} <span class="dr-n">{len(rows)} requirements: {gsum}</span></summary><div class="tw" tabindex="0" role="region" aria-label="{html_escape(head)} requirements, scrolls sideways"><table class="req"><thead><tr><th>ID</th><th>Requirement</th><th>Acceptance criterion</th><th>Status</th></tr></thead><tbody>']
        for r in rows:
            h.append(f"<tr id=\"{r[0]}\"><th scope=row>{r[0]} <a href=\"#req-{r[0]}\">why</a></th><td>{md(r[1])}</td><td>{md(r[2])}</td><td>{badge(r[3])}</td></tr>")
        h.append("</tbody></table></div>")
        for r in rows:
            title, body = rat[r[0]]
            h.append(f'<details class="dr" id="req-{r[0]}"><summary>{r[0]} <span class="dr-n">Why: {html_escape(title, quote=False)}</span></summary><p>{md(body)}</p></details>')
        h.append("</details>")
        out.append("".join(h))
    tr = ['<div class="tw" tabindex="0" role="region" aria-label="Traceability table, scrolls sideways"><table class="req"><caption class="sr">Requirement to verification to result to evidence</caption><thead><tr><th>Requirement</th><th>Status</th><th>Verified by</th><th>Result</th><th>Evidence</th><th>Board</th></tr></thead><tbody>']
    ev = {"covered": 0, "pending": 0, "notcov": 0, "board": 0}
    for r in reqs:
        t = trace[r[0]]
        path = t[3].strip("`")
        assert path, f"specification.md: {r[0]} has no evidence path"
        assert os.path.exists(os.path.join(ROOT, path)), f"specification.md: evidence {path} does not exist"
        if t[2].startswith("Not covered"):
            ev["notcov"] += 1
        elif r[3] == "Pending":
            ev["pending"] += 1
        else:
            ev["covered"] += 1
        if not t[4].startswith("—"):
            ev["board"] += 1
        tr.append(f'<tr><th scope=row><a href="#{r[0]}">{r[0]}</a></th><td>{badge(r[3])}</td><td>{md(t[1])}</td><td>{md(t[2])}</td><td><a href="{REPO_URL}/blob/main/{path}"><code>{html_escape(path)}</code></a></td><td>{board(t[4])}</td></tr>')
        for k, st in subs.items():
            if k.rsplit(".", 1)[0] != r[0]:
                continue
            spath = st[3].strip("`")
            assert os.path.exists(os.path.join(ROOT, spath)), f"specification.md: evidence {spath} does not exist"
            tr.append(f'<tr><th scope=row>{k}</th><td>sub-criterion</td><td>{md(st[1])}</td><td>{md(st[2])}</td><td><a href="{REPO_URL}/blob/main/{spath}"><code>{html_escape(spath)}</code></a></td><td>{board(st[4])}</td></tr>')
    tr.append("</tbody></table></div>")
    summ = ", ".join(f"{counts[k]} {k.lower()}" for k in ("Met", "Partly met", "Not met", "Pending") if k in counts)
    return {"{{specgroups}}": "".join(out), "{{tracetable}}": "".join(tr), "{{specsummary}}": f"{len(reqs)} requirements: {summ}",
            "{{tracesummary}}": f"{ev['covered']} of {len(reqs)} have a check with a result in this repository, {ev['pending']} are pending (specified, not yet built or run), {ev['notcov']} are not covered by any check and say so. The Board column names what ran on the real board: {ev['board']} of {len(reqs)} have board evidence, the rest a dash, meaning nothing for that requirement ran on the board"}


def docs_html():
    """The Documents section: the four formal PDFs in site/docs/, from site/docs/manifest.json (title, revision, date)
    and the PDF files themselves (page count from the page-tree /Count, size in bytes)."""
    man = json.load(open(os.path.join(SITE, "docs", "manifest.json")))
    use = {"BRV32P-RS": "What the core must do: every requirement with its acceptance criterion, verification method and status.",
           "BRV32P-DS": "How the core is built: pipeline, units, interfaces, memory map, CSRs, parameters and design decisions.",
           "BRV32P-VP": "How the core is checked: strategy, environments, test plan, coverage, sign-off status, and the gaps.",
           "BRV32P-DSH": "The summary a user of the core needs: features, key figures, performance, implementation results and limitations."}
    months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    cards = []
    for key in ("BRV32P-RS", "BRV32P-DS", "BRV32P-VP", "BRV32P-DSH"):
        m = man[key]
        path = os.path.join(SITE, m["pdf"])
        raw = open(path, "rb").read()
        pages = max(int(n) for n in re.findall(rb"/Count\s+(\d+)", raw))
        y, mo, d = m["date"].split("-")
        date = f"{int(d)} {months[int(mo) - 1]} {y}"
        mb = len(raw) / 1e6
        size = f"{mb:.1f} MB" if mb >= 1 else f"{len(raw) // 1000} KB"
        cards.append(f'<li><h3>{html_escape(m["title"])}</h3><p>{html_escape(use[key])}</p>'
                     f'<p class="meta">Revision {html_escape(m["revision"])}, {date}, {html_escape(m["status"])}. PDF, {pages} pages, {size}.</p>'
                     f'<a class="dl" href="{html_escape(m["pdf"])}" download aria-label="Download {html_escape(m["title"])} (PDF, {pages} pages, {size})">Download PDF</a></li>')
    return '<ul class="docs">' + "".join(cards) + "</ul>"


# ---- the Performance page: everything on it comes from doc/industry_benchmarks.md
BENCH = "doc/industry_benchmarks.md"
FACTS.update({
    "p_cm": ("2.73", BENCH, "| Performance, `-O2` | 733,268,848 | 14.7 s | **2.73** |"),
    "p_cm3": ("3.12", BENCH, "| Performance, `-O3 -funroll-loops` | 641,608,655 | 12.8 s | **3.12** |"),
    "p_em": ("0.807", BENCH, "**0.807 per MHz** (geometric SD 1.52), 40.3 at the 50 MHz clock"),
    "p_em50": ("40.3", BENCH, "**0.807 per MHz** (geometric SD 1.52), 40.3 at the 50 MHz clock"),
    "p_clk": ("50 MHz", BENCH, "Nexys A7 at 50 MHz, 2,000 iterations"),
    "p_eq": ("19 of 19", BENCH, "**19 of 19 are equal**, cycle for cycle"),
    "p_pred": ("733,220,613", BENCH, "printed **733,220,613**. Equal."),
    "p_default": ("48,235", BENCH, "printed 733,268,848: 48,235 cycles more (0.0066%"),
    "p_defpct": ("0.0066%", BENCH, "48,235 cycles more (0.0066%"),
    "p_slack": ("+1.313 ns", BENCH, "setup slack +1.313 ns at 50 MHz, a tool estimate, one run"),
    "p_iter": ("2,000", BENCH, "the board runs 2,000 iterations (about 14.7 s at 50 MHz)"),
    "p_ll": ("20,335", BENCH, "1. **Load-use: 32% (20,335 per iteration).**"),
    "p_llp": ("32%", BENCH, "1. **Load-use: 32% (20,335 per iteration).**"),
    "p_ctl": ("34%", BENCH, "2. **Control flow: 34% (21,248 per iteration).**"),
    "p_ctlfrom": ("19,505 to 3,197", BENCH, "their cost fell from 19,505 to 3,197 cycles per iteration"),
    "p_mu": ("15%", BENCH, "3. **Multiply-use: 15% at `-O2` (9,396 per iteration, one per multiply).**"),
    "p_mu3": ("72", BENCH, "schedules them apart and the cost falls to 72."),
    "p_ceil": ("3.19", BENCH, "With no lost cycles at all CoreMark would be 3.19/MHz at `-O2`"),
    "p_lu": ("2.81", BENCH, "Removing it would give 2.81 CoreMark/MHz"),
    "p_ec": ("1.61", BENCH, "107.4 million cycles run 66.9 million instructions (CPI 1.61, against 1.25 for CoreMark)"),
    "p_ecm": ("1.25", BENCH, "107.4 million cycles run 66.9 million instructions (CPI 1.61, against 1.25 for CoreMark)"),
    "p_dside": ("31%", BENCH, "1. **The D-side: 31%.**"),
    "p_aes": ("94%", BENCH, "`nettle-aes` loses 94% of its lost cycles there"),
    "p_iside": ("22%", BENCH, "2. **The I-cache: 22%, almost all of it in two programs.**"),
    "p_nsi": ("58%", BENCH, "spends 58% of its cycles waiting on instruction fetch (70% with 2 KB)"),
    "p_nsi2": ("70%", BENCH, "spends 58% of its cycles waiting on instruction fetch (70% with 2 KB)"),
    "p_ectl": ("23%", BENCH, "3. **Control flow: 23% (13.3% jumps, calls and returns; 10.0% mispredicted branches).**"),
    "p_div": ("12%", BENCH, "4. **The divider: 12%.**"),
    "p_ebound1": ("0.80", BENCH, "with every I-cache stall removed from these runs the score would be 0.80 per MHz, and with the D-cache stalls removed as well 0.91"),
    "p_ebound2": ("0.91", BENCH, "with every I-cache stall removed from these runs the score would be 0.80 per MHz, and with the D-cache stalls removed as well 0.91"),
    "p_icache55": ("55%", BENCH, "found the instruction cache to be 55% of Embench's lost cycles"),
    "p_icslack": ("+0.5 ns", BENCH, "the largest size whose board builds keep +0.5 ns of setup slack at 50 MHz"),
    "p_iccost": ("935 LUTs, 589 flip-flops and one block-RAM tile", BENCH, "The FPGA cost is 935 LUTs, 589 flip-flops and one block-RAM tile (Vivado tool estimates)"),
    "p_crcost": ("116 LUTs and 412 flip-flops", BENCH, "The FPGA cost is 116 LUTs and 412 flip-flops"),
    "p_bcost": ("about 400 LUTs", BENCH, "The FPGA cost is about 400 LUTs"),
    "p_zcost": ("310 LUTs", BENCH, "it costs 310 LUTs out of context (a tool estimate)"),
    "p_zslack2": ("+1.397 ns", BENCH, "After the counter-timing changes the soak\nbuild has +1.397 ns"),
    "p_zslack": ("+0.263 ns", BENCH, "the soak board build has +0.263 ns of setup slack, below the +0.5 ns of REQ-FPGA-5 (one run"),
    "p_ztext": ("3.3%", BENCH, "(CoreMark `.text` -3.3% at `-O2`)"),
    "p_btb": ("+0.9%", BENCH, "(measured with the 2 KB I-cache: +0.9% CoreMark)"),
    "p_16": ("0.783", BENCH, "A 16 KB I-cache takes `nsichneu` to 25% and the score to 0.783, but was not taken for the board's timing margin"),
    "p_d4": ("0.777", BENCH, "A 4 KB data cache was measured with the 8 KB I-cache (0.777 per MHz"),
    "p_softf": ("0.29", BENCH, "The float-heavy benchmarks (`cubic` 0.29, `minver` 0.51, `nbody` 0.61, `st` 0.74)"),
    "p_ref16": ("16 MHz", BENCH, "disabled, at 16 MHz from flash with no wait states"),
    "p_vex": ("2.30 to 2.57", BENCH, "publishes 2.30 to 2.57"),
    "p_lock": ("31,347,389", BENCH, "**31,347,389 instructions match at `-O2`, 28,088,490 at `-O3 -funroll-loops`**"),
    "p_lock3": ("28,088,490", BENCH, "**31,347,389 instructions match at `-O2`, 28,088,490 at `-O3 -funroll-loops`**"),
    "p_cpi": ("1.202", BENCH, "| CPI | 1.202 |"),
    "p_simcm": ("2.74 and 3.13", BENCH, "a little below the simulation's 2.74 and 3.13"),
    "p_em809": ("0.809", BENCH, "The simulation's B build scores 0.809 with the same formula"),
    "p_layout": ("-1.8% to +4.8%", BENCH, "per benchmark from -1.8% to +4.8% against the simulation build's cycles"),
    "p_38": ("38", BENCH, "from 0x0 it has 38 more conditional-branch mispredictions"),
    "p_475": ("475", BENCH, "and 475 more cycles"),
    "p_btbcost": ("1,175 LUTs and 3,773 flip-flops", BENCH, "at 1,175 LUTs and 3,773 flip-flops"),
    "p_btb64": ("64-entry", BENCH, "jumps now share the 64-entry BTB"),
    "p_ras": ("4-entry", BENCH, "a 4-entry return-address stack"),
    "p_zreq": ("+0.5 ns", BENCH, "below the +0.5 ns of REQ-FPGA-5"),
    "p_cm10": ("10 seconds", BENCH, "The run rules ask for at least 10 seconds."),
})


def _norm(s):
    return re.sub(r"\s+", " ", s)


def md_inline(s):
    """A table cell or list item in the docs as HTML: code, bold, and links reduced to their text; bare URLs linked."""
    s = html_escape(s, quote=False)
    s = re.sub(r"\[([^\]]+)\]\(([^)]*)\)", r"\1", s)
    s = re.sub(r"`([^`]+)`", r"<code>\1</code>", s)
    s = re.sub(r"\*\*([^*]+)\*\*", r"\1", s)
    s = re.sub(r"(https://[^\s,<)]+)", r'<a href="\1">\1</a>', s)
    return s


def plain(s):
    return re.sub(r"[`*]", "", re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", s)).strip()


def first_num(s):
    m = re.search(r"-?[\d][\d,]*\.?\d*", plain(s))
    return m.group(0).rstrip(".") if m else ""


def doc_table(hdr, rows, label):
    """A doc table as an accessible table in a scrolling region; numeric columns align right."""
    isnum = lambda c: bool(re.match(r"^[+\-−]?\s*\d", plain(c)))
    right = [sum(isnum(r[i]) for r in rows) > len(rows) / 2 for i in range(len(hdr))]
    right[0] = False
    h = [f'<div class="tw" tabindex="0" role="region" aria-label="{html_escape(label)}, scrolls sideways"><table class="pt"><caption class="sr">{html_escape(label)}</caption><thead><tr>']
    h += [f'<th scope=col{" class=r" if right[i] else ""}>{md_inline(c) or "&nbsp;"}</th>' for i, c in enumerate(hdr)]
    h.append("</tr></thead><tbody>")
    for r in rows:
        h.append("<tr>" + "".join((f"<th scope=row>{md_inline(c)}</th>" if i == 0 else f'<td{" class=r" if right[i] else ""}>{md_inline(c)}</td>') for i, c in enumerate(r)) + "</tr>")
    h.append("</tbody></table></div>")
    return "".join(h)


def svg_bars(aria, groups, series, vmax, ref=None, ref_label="", W=480, LW=104):
    """The grouped bar chart twice: labels beside the bars for wider screens, labels above the bars for phones (CSS
    shows one), so a phone gets a chart that fits its frame with the text at a readable size."""
    return (_svg_bars(aria, groups, series, vmax, ref, ref_label, W, LW, "pc-svg only-wide")
            + _svg_bars_narrow(aria, groups, series, vmax, ref, ref_label))


def _svg_bars_narrow(aria, groups, series, vmax, ref=None, ref_label="", W=360):
    """Phone layout of svg_bars: each group's label on its own line, its bars below it at the full width."""
    BH, GAP, LH, PAD = 11, 2, 16, 10
    top = 20 if ref is not None else 4
    n = len(series)
    gh = LH + n * BH + (n - 1) * GAP + PAD
    H = top + len(groups) * gh
    bw = W - 46
    x = lambda v: 1 + bw * v / vmax
    o = [f'<svg class="pc-svg full only-narrow" viewBox="0 0 {W} {H:.0f}" role="img" aria-label="{html_escape(aria)}"><title>{html_escape(aria)}</title>']
    if ref is not None:
        # the reference label right of its line, or left of it when it would run past the right edge
        lx, anchor = (x(ref) + 4, "start") if x(ref) + 4 + 6.2 * len(ref_label) <= W else (x(ref) - 4, "end")
        o.append(f'<line x1="{x(ref):.1f}" x2="{x(ref):.1f}" y1="{top - 4}" y2="{H - PAD + 2}" stroke="var(--mut)" stroke-dasharray="4 3"/>'
                 f'<text x="{lx:.1f}" y="11" text-anchor="{anchor}" class="svgm" font-size="11">{html_escape(ref_label)}</text>')
    for gi, (label, vals) in enumerate(groups):
        y0 = top + gi * gh
        o.append(f'<text x="1" y="{y0 + 12}" class="svgt" font-size="12">{html_escape(label)}</text>')
        o.append(f'<line x1="1" x2="1" y1="{y0 + LH - 1}" y2="{y0 + LH + n * BH + (n - 1) * GAP + 1}" stroke="var(--line)"/>')
        for si, (v, shown) in enumerate(vals):
            y = y0 + LH + si * (BH + GAP)
            o.append(f'<rect x="1" y="{y}" width="{max(bw * v / vmax, 1):.1f}" height="{BH}" fill="{series[si][1]}"/>'
                     f'<text x="{x(v) + 4:.1f}" y="{y + BH - 2}" class="svgm" font-size="11">{html_escape(shown)}</text>')
    o.append("</svg>")
    return "".join(o)


def _svg_bars(aria, groups, series, vmax, ref, ref_label, W, LW, cls):
    """Horizontal grouped bar chart as inline SVG. groups: [(label, [(value, shown text), ...])], one entry per series.
    The axis starts at zero. Colours are the page's CSS tokens, so the chart follows light and dark."""
    BH, GAP, PAD = 11, 2, 9
    top = 20 if ref is not None else 4
    n = len(series)
    gh = n * BH + (n - 1) * GAP + PAD
    H = top + len(groups) * gh + 4
    bw = W - LW - 46
    x = lambda v: LW + bw * v / vmax
    o = [f'<svg class="{cls}" viewBox="0 0 {W} {H:.0f}" role="img" aria-label="{html_escape(aria)}"><title>{html_escape(aria)}</title>']
    if ref is not None:
        o.append(f'<line x1="{x(ref):.1f}" x2="{x(ref):.1f}" y1="{top - 4}" y2="{H - 4}" stroke="var(--mut)" stroke-dasharray="4 3"/>'
                 f'<text x="{x(ref) + 4:.1f}" y="11" class="svgm" font-size="11">{html_escape(ref_label)}</text>')
    o.append(f'<line x1="{LW}" x2="{LW}" y1="{top - 2}" y2="{H - 4}" stroke="var(--line)"/>')
    for gi, (label, vals) in enumerate(groups):
        y0 = top + gi * gh
        o.append(f'<text x="{LW - 6}" y="{y0 + (n * BH + (n - 1) * GAP) / 2 + 4:.1f}" text-anchor="end" class="svgt" font-size="12">{html_escape(label)}</text>')
        for si, (v, shown) in enumerate(vals):
            y = y0 + si * (BH + GAP)
            o.append(f'<rect x="{LW}" y="{y}" width="{max(bw * v / vmax, 1):.1f}" height="{BH}" fill="{series[si][1]}"/>'
                     f'<text x="{x(v) + 4:.1f}" y="{y + BH - 2}" class="svgm" font-size="11">{html_escape(shown)}</text>')
    o.append("</svg>")
    return "".join(o)


def chart_legend(series):
    return '<div class="legend">' + "".join(f'<span><i style="background:{c}"></i>{html_escape(n)}</span>' for n, c in series) + "</div>"


STACK = ["var(--c-c)", "var(--c-warn)", "var(--c-a)", "var(--c-b)", "var(--c-d)", "var(--c-ok)", "var(--c-e)"]


def svg_stacked(aria, rows):
    """The stacked chart twice: wide for desktop, narrow for phones (CSS shows one), so labels stay readable."""
    return _svg_stacked(aria, rows, 760, 58, "pc-svg full only-wide") + _svg_stacked(aria, rows, 400, 40, "pc-svg full only-narrow", 10)


def _svg_stacked(aria, rows, W, LW, cls, minlab=8):
    """Stacked horizontal bars of shares (each row sums to about 100%); a share of 8% or more is labelled on its segment."""
    BH, GAP = 36, 16
    H = len(rows) * (BH + GAP) + 4
    bw = W - LW - 6
    o = [f'<svg class="{cls}" viewBox="0 0 {W} {H}" role="img" aria-label="{html_escape(aria)}"><title>{html_escape(aria)}</title>']
    for ri, (label, shares) in enumerate(rows):
        y = 4 + ri * (BH + GAP)
        o.append(f'<text x="{LW - 6}" y="{y + BH / 2 + 4}" text-anchor="end" class="svgt" font-size="12">{html_escape(label)}</text>')
        tot = sum(v for v, _ in shares)
        x = LW
        for ci, (v, shown) in enumerate(shares):
            w = bw * v / tot
            if w <= 0:
                continue
            o.append(f'<rect x="{x:.1f}" y="{y}" width="{w:.1f}" height="{BH}" fill="{STACK[ci]}" stroke="var(--bg)" stroke-width="1"/>')
            if v >= minlab:
                o.append(f'<text x="{x + w / 2:.1f}" y="{y + BH / 2 + 4}" text-anchor="middle" font-size="12" font-weight="600" fill="{"#fff" if ci == 0 else "#141414"}">{html_escape(shown)}</text>')
            x += w
    o.append("</svg>")
    return "".join(o)


def perf_doc():
    ts = tables(read(BENCH))
    def find(head, first, nth=0):
        hits = [(h, hdr, rows) for h, hdr, rows in ts if h == head and plain(hdr[0]) == first]
        assert len(hits) > nth, f"{BENCH}: table '{head}' starting '{first}' not found"
        return hits[nth][1], hits[nth][2]
    def row(rows, prefix):
        for r in rows:
            if plain(r[0]).startswith(prefix):
                return r
        sys.exit(f"build.py: {BENCH}: no row starting '{prefix}'")
    return find, row


def perf_html():
    """Every chart and table on the Performance page, parsed from doc/industry_benchmarks.md; {{perf:name}} placeholders."""
    find, row = perf_doc()
    out = {}
    # ---- CoreMark lost cycles
    hdr, rows = find("CoreMark: where the cycles go", "Per iteration")
    names = ["Load-use", "Conditional-branch mispredicts", "Multiply-use", "Straddle", "Jumps, calls and returns mispredicted", "D-cache misses", "I-cache misses"]
    causes = []
    for n in names:
        causes.append(row(rows, n))
    pct = lambda s: float(plain(s).rstrip("%"))
    rows2 = [("-O2", [(pct(c[2]), plain(c[2])) for c in causes]), ("-O3", [(pct(c[4]), plain(c[4])) for c in causes])]
    short = ["Load-use", "Conditional-branch mispredicts", "Multiply-use", "Straddle (32-bit instruction across a fetch word)", "Jumps, calls and returns mispredicted", "D-cache misses and write-buffer waits", "I-cache misses"]
    out["{{perf:chart-cm-lost}}"] = (chart_legend([(n, STACK[i]) for i, n in enumerate(short)])
        + svg_stacked("CoreMark lost cycles by cause, share of the lost cycles, at -O2 and at -O3 with loop unrolling (RTL simulation)", rows2))
    lt = ['<div class="tw" tabindex="0" role="region" aria-label="CoreMark lost cycles by cause, scrolls sideways"><table class="pt"><caption class="sr">Share of CoreMark lost cycles by cause</caption><thead><tr><th scope=col>Cause</th><th scope=col class=r>-O2 share</th><th scope=col class=r>-O2 cycles per iteration</th><th scope=col class=r>-O3 share</th><th scope=col class=r>-O3 cycles per iteration</th></tr></thead><tbody>']
    for i, c in enumerate(causes):
        lt.append(f'<tr><th scope=row><i class="sw" style="background:{STACK[i]}"></i>{md_inline(c[0])}</th><td class=r>{md_inline(c[2])}</td><td class=r>{md_inline(c[1])}</td><td class=r>{md_inline(c[4])}</td><td class=r>{md_inline(c[3])}</td></tr>')
    lt.append("</tbody></table></div>")
    out["{{perf:cm-lost-table}}"] = "".join(lt)
    out["{{perf:cm-lost-full}}"] = doc_table(hdr, rows, "CoreMark per iteration, simulation")
    # ---- Embench lost cycles by cause
    hdr, rows = find("What limits it", "Cause")
    vals = [(pct(r[2]), plain(r[2])) for r in rows]
    labels = [plain(r[0]).replace(" (3 each)", "").replace(" (3 bubbles each)", "").replace(" (the 32-step divider)", "").replace(" and write-buffer waits", "") for r in rows]
    out["{{perf:chart-embench-lost}}"] = svg_bars("Embench IoT lost cycles by cause, share of all lost cycles over the 19 programs, before call and return prediction (RTL simulation)",
        [(l, [v]) for l, v in zip(labels, vals)], [("share", "var(--c-c)")], 40, LW=192)
    out["{{perf:embench-lost-table}}"] = doc_table(hdr, rows, "Embench lost cycles by cause, simulation")
    # ---- Embench per benchmark chart and tables
    hd, rows = find("Embench IoT: per benchmark", "Benchmark")
    hb, rb = find("Before and after the B extension", "Benchmark")
    hz, rz = find("Before and after Zcb and Zicond", "Benchmark")
    bmap = {r[0]: r for r in rb}
    zmap = {r[0]: r for r in rz}
    sp = hd.index("Speed ratio")
    series = [("RV32IMAC build", "var(--c-c)"), ("With the B extension", "var(--c-a)")]
    groups = [(r[0], [(float(r[sp]), r[sp]), (float(bmap[r[0]][6]), bmap[r[0]][6])]) for r in rows]
    for r in rows:
        assert bmap[r[0]][5] == r[sp], f"{r[0]}: the B table's 'before' speed differs from the per-benchmark table"
        assert zmap[r[0]][4] == bmap[r[0]][6], f"{r[0]}: the Zcb table's 'before' speed differs from the B table's"
    out["{{perf:chart-embench}}"] = chart_legend(series) + svg_bars("Embench IoT speed ratio per benchmark against the Cortex-M4 reference, RV32IMAC build and B build, RTL simulation. 1.0 is the reference.", groups, series, 1.5, ref=1.0, ref_label="1.0 = Cortex-M4 reference")
    cols = [0, 1, sp, 6, 7, 8, 9, 10, 11]
    out["{{perf:embench-table}}"] = doc_table([plain(hd[i]) for i in cols], [[r[i] for i in cols] for r in rows], "Embench IoT per benchmark, simulation, default RV32IMAC build")
    out["{{perf:embench-cpi}}"] = doc_table(*find("Embench IoT: per benchmark", "benchmark"), "Embench CPI by cause, simulation, before call and return prediction")
    out["{{perf:b-bench}}"] = doc_table(hb, rb, "Embench per benchmark, before and with the B extension, simulation")
    out["{{perf:z-bench}}"] = doc_table(hz, rz, "Embench per benchmark, B build and with Zcb and Zicond, simulation")
    # ---- the four steps
    ic = find("Before and after the 8 KB I-cache", "")
    cr = find("Before and after call and return prediction", "")
    bb = find("Before and after the B extension", "")
    zc = find("Before and after Zcb and Zicond", "")
    def pick(t):
        return [(first_num(row(t[1], p)[1]), first_num(row(t[1], p)[2])) for p in ("Embench IoT speed", "CoreMark/MHz, -O2", "CoreMark/MHz, -O3")]
    sp_ic, sp_cr, sp_b, sp_z = pick(ic), pick(cr), pick(bb), pick(zc)
    for k in range(3):
        assert sp_ic[k][1] == sp_cr[k][0] and sp_cr[k][1] == sp_b[k][0] and sp_b[k][1] == sp_z[k][0], "the steps do not chain: one step's after is not the next step's before"
    info = [("Instruction cache from 2 KB to 8 KB", sp_ic, "p_iccost"),
            ("Call and return prediction", sp_cr, "p_crcost"),
            ("B extension (Zba, Zbb, Zbs), programs rebuilt to use it", sp_b, "p_bcost"),
            ("Zcb and Zicond added to the B build", sp_z, "p_zcost")]
    t = ['<div class="tw" tabindex="0" role="region" aria-label="Each change, before and after, scrolls sideways"><table class="pt wide"><caption class="sr">Each change, with the figure before and after it. All RTL simulation</caption><thead><tr><th scope=col>Change</th><th scope=col class=r>Embench IoT per MHz</th><th scope=col class=r>CoreMark/MHz, <code>-O2</code></th><th scope=col class=r>CoreMark/MHz, <code>-O3 -funroll-loops</code></th><th scope=col>FPGA cost (tool estimate)</th></tr></thead><tbody>']
    for name, v, cost in info:
        t.append(f'<tr><th scope=row>{name}</th>' + "".join(f"<td class=r>{a} to <b>{b}</b></td>" for a, b in v) + f"<td>{fact(cost)}</td></tr>")
    t.append("</tbody></table></div>")
    out["{{perf:steps-table}}"] = "".join(t)
    stepv = [("2 KB I-cache", sp_ic[1][0], sp_ic[2][0]), ("8 KB I-cache", sp_ic[1][1], sp_ic[2][1]), ("+ call/return prediction", sp_cr[1][1], sp_cr[2][1]),
             ("+ B extension", sp_b[1][1], sp_b[2][1]), ("+ Zcb and Zicond", sp_z[1][1], sp_z[2][1])]
    ser = [("-O2", "var(--c-c)"), ("-O3 -funroll-loops", "var(--c-a)")]
    # ---- clock speed: out-of-context Fmax after each timing step, from README.md's Fmax history rows
    readme = read("README.md")
    def fmax_row(prefix):
        ln = [l for l in readme.split("\n") if l.startswith("| " + prefix)]
        assert len(ln) == 1, f"README.md: Fmax history row '{prefix}' not found once"
        m = re.search(r"\*\*(\d+\.\d) MHz\*\*", ln[0]); assert m, prefix
        b = re.search(r"[Bb]oard top(?: at 50 MHz)?:? \+(\d\.\d+) ns", ln[0]); assert b, prefix
        return float(m.group(1)), (b.group(1) if b else None)
    fsteps = [("Before (5 Dec)", "Read-only CSR forms write nothing (bug 5)"),
              ("+ forwarding selects registered", "Forwarding selects computed a cycle early and registered"),
              ("+ write-back value chosen in MEM", "The write-back value selected in MEM and registered"),
              ("+ target matches prepared in ID", "Target matches prepared in ID")]
    fv = [(lab,) + fmax_row(pre) for lab, pre in fsteps]
    out["{{perf:chart-fmax}}"] = svg_bars("Out-of-context Fmax after each timing step, one Vivado run each, a tool estimate; the 50 MHz line is the board clock",
        [(lab, [(v, f"{v} MHz")]) for lab, v, _ in fv], [("Fmax", "var(--c-c)")], 80, ref=50, ref_label="50 MHz board clock", LW=200)
    t = ['<div class="tw" tabindex="0" role="region" aria-label="Timing steps, scrolls sideways"><table class="pt"><caption class="sr">Out-of-context Fmax and board-top slack after each timing step (tool estimates, one run each)</caption><thead><tr><th scope=col>Build</th><th scope=col class=r>Fmax, out of context</th><th scope=col class=r>Board top slack at 50 MHz</th></tr></thead><tbody>']
    for lab, v, b in fv:
        t.append(f"<tr><th scope=row>{html_escape(lab)}</th><td class=r>{v} MHz</td><td class=r>+{b} ns</td></tr>")
    t.append("</tbody></table></div>")
    out["{{perf:fmax-table}}"] = "".join(t)
    out["{{perf:chart-steps}}"] = chart_legend(ser) + svg_bars("CoreMark per MHz after each change, at -O2 and at -O3 with loop unrolling, RTL simulation, axis from zero",
        [(n, [(float(a), a), (float(b), b)]) for n, a, b in stepv], ser, 3.5, LW=150)
    out["{{perf:ic-table}}"] = doc_table(ic[0], ic[1], "Before and after the 8 KB instruction cache, simulation")
    out["{{perf:cr-table}}"] = doc_table(cr[0], cr[1], "Before and after call and return prediction, simulation")
    out["{{perf:b-table}}"] = doc_table(bb[0], bb[1], "Before and after the B extension, simulation")
    out["{{perf:z-table}}"] = doc_table(zc[0], zc[1], "Before and after Zcb and Zicond, simulation")
    # ---- on the board
    hdr, rows = find("CoreMark on the board", "Run (B extension, -march=rv32imac_zicsr_zba_zbb_zbs)")
    out["{{perf:board-cm}}"] = doc_table(["Run (B extension)"] + hdr[1:], rows, "CoreMark on the board")
    hdr, rows = find("Embench on the board", "Benchmark")
    assert all(r[1] == r[2] for r in rows) and len(rows) == 19, "Embench board and simulation cycles must be equal on every row"
    out["{{perf:board-em}}"] = doc_table(hdr, rows, "Embench on the board against the simulation of the same program")
    hdr, rows = find("Simulation and the board", "Start, RTL")
    out["{{perf:alias}}"] = doc_table(hdr, rows, "The reset-address experiment, simulation")
    # ---- comparison and method
    hdr, rows = find("Comparison with other cores", "Core")
    out["{{perf:compare}}"] = doc_table(hdr, rows, "CoreMark/MHz of BRV32P and of other cores, as published")
    hdr, rows = find("Method and conditions", "Item")
    out["{{perf:method}}"] = doc_table(hdr, rows, "Method and conditions")
    sec = read(BENCH).split("\n## What was not done\n", 1)[1]
    items = [re.sub(r"\s+", " ", m.strip()) for m in re.split(r"\n(?=- )", sec.strip()) if m.startswith("- ")]
    out["{{perf:notdone}}"] = "<ul>" + "".join(f"<li>{md_inline(i[2:])}</li>" for i in items) + "</ul>"
    return out


def commit():
    try:
        return subprocess.check_output(["git", "-C", ROOT, "log", "-1", "--format=%h %cs"], text=True).strip()
    except Exception:
        return "unknown"


def front(src, name):
    """A page in site/src/ starts with a <!--page ... --> block of 'key: value' lines (title, description,
    og_title, og_description, brand, nav, scripts, and optionally data and traces); the rest is its body."""
    m = re.match(r"<!--page\n(.*?)\n-->\n", src, re.S)
    if not m:
        sys.exit(f"build.py: site/src/{name}.html does not start with a <!--page ... --> block")
    meta = {}
    for ln in m.group(1).split("\n"):
        k, _, v = ln.partition(": ")
        meta[k.strip()] = v.strip()
    for k in ("title", "description", "brand", "nav", "scripts"):
        if not meta.get(k):
            sys.exit(f"build.py: site/src/{name}.html: the page block has no {k}")
    meta.setdefault("og_title", meta["title"]); meta.setdefault("og_description", meta["description"])
    return meta, src[m.end():]


def cite_html(keys, order):
    """{{cite:a,b}} becomes bracketed links to the page's Sources list, numbered in list order."""
    out = []
    for k in keys.split(","):
        k = k.strip()
        if k not in order:
            sys.exit(f"build.py: cite '{k}' is not in the page's sources")
        out.append(f'<a href="#src-{k}">{order[k]}</a>')
    return '<span class="cite">[' + ", ".join(out) + "]</span>"


def sources_html(srcs):
    items = []
    for s in srcs:
        note = f' <span class="src">{s["note"]}</span>' if s.get("note") else ""
        items.append(f'<li id="src-{s["id"]}">{s["cite"]} <a href="{html_escape(s["url"])}">{html_escape(s["url"].split("://", 1)[-1])}</a>.{note}</li>')
    return '<ol class="sources">' + "".join(items) + "</ol>"


def timeline_list_html(d, order):
    """The timeline as plain text (no script needed): one row per event, in date order."""
    lanes = {l["id"]: l["name"] for l in d["lanes"]}
    rows = []
    for e in sorted(d["events"], key=lambda e: (e["year"], e.get("order", 0))):
        cites = cite_html(",".join(e["src"]), order) if e.get("src") else ""
        rows.append(f'<tr><th scope=row>{e.get("when", e["year"])}</th><td>{html_escape(lanes[e["lane"]])}</td><td><b>{e["title"]}</b> {e["detail"]} {cites}</td></tr>')
    return ('<div class="tw" tabindex="0" role="region" aria-label="Timeline as a table, scrolls sideways"><table class="tl-table"><caption class="sr">Every timeline event, in date order</caption>'
            '<thead><tr><th scope=col>When</th><th scope=col>Line</th><th scope=col>Event</th></tr></thead><tbody>' + "".join(rows) + "</tbody></table></div>")


def spec_list_html(d, order):
    """The RISC-V landscape page's ratifications as plain text (no script needed): one row each, in date order."""
    groups = {g["id"]: g["name"] for g in d["groups"]}
    mon = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    rows = []
    for e in sorted(d["specs"], key=lambda e: e["date"]):
        y, m = e["date"].split("-")
        rows.append(f'<tr><th scope=row>{mon[int(m) - 1]} {y}</th><td>{html_escape(groups[e["group"]])}</td><td><b>{e["title"]}</b> {e["detail"]} {cite_html(",".join(e["src"]), order)}</td></tr>')
    return ('<div class="tw" tabindex="0" role="region" aria-label="Ratifications as a table, scrolls sideways"><table class="tl-table"><caption class="sr">Every ratification on the timeline, in date order</caption>'
            '<thead><tr><th scope=col>Ratified</th><th scope=col>Kind</th><th scope=col>Specification</th></tr></thead><tbody>' + "".join(rows) + "</tbody></table></div>")


def src_keys(d):
    """Every source id a page's data cites: any "src" or "src_*" list, at any depth, outside the sources list."""
    out = []
    def walk(x):
        if isinstance(x, dict):
            for k, v in x.items():
                if k == "sources":
                    continue
                if (k == "src" or k.startswith("src_")) and isinstance(v, list):
                    out.extend(v)
                else:
                    walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
    walk(d)
    return out


def page_data(meta, name):
    """A sub-page's own data file: site/<name>-data.js, window.BRV = {page data, traces it names}."""
    if not meta.get("data"):
        return None, None
    d = json.load(open(os.path.join(SITE, meta["data"]), encoding="utf-8"))
    ids = [s["id"] for s in d.get("sources", [])]
    assert len(set(ids)) == len(ids), f"{meta['data']}: duplicate source ids"
    order = {k: i + 1 for i, k in enumerate(ids)}
    for k in src_keys(d):
        assert k in order, f"{meta['data']}: source '{k}' is not in the sources list"
    out = {"page": d, "repo": REPO_URL}
    if meta.get("traces"):
        want = meta["traces"].split()
        out["traces"] = [t for t in traces() if t["id"] in want]
        assert len(out["traces"]) == len(want), f"{name}: unknown trace in {want}"
    return out, order


def render(name):
    layout = read("site/src/_layout.html")
    meta, body = front(read(f"site/src/{name}.html"), name)
    pd, order = page_data(meta, name)
    html = layout
    for k in ("title", "description", "og_title", "og_description", "brand", "nav"):
        html = html.replace("{{page:" + k + "}}", meta[k])
    scripts = meta["scripts"].split()
    html = html.replace("{{page:scripts}}", "\n".join(f'<script src="{s}"></script>' for s in scripts))
    html = html.replace("{{page:body}}", body)
    html = re.sub(r"\{\{fact:(\w+)\}\}", lambda m: fact(m.group(1)), html)
    lazy = {"{{docs}}": docs_html, "{{nightly}}": nightly_html, "{{covtable}}": coverage_html,
            "{{linuxlog}}": lambda: html_escape(open(os.path.join(SITE, "data", "linux_boot_excerpt.txt")).read().rstrip())}
    for k, fn in lazy.items():
        if k in html:
            html = html.replace(k, fn())
    if "{{perf:" in html:
        for k, v in perf_html().items():
            html = html.replace(k, v)
    if "{{specgroups}}" in html or "{{specsummary}}" in html:
        for k, v in spec_html().items():
            html = html.replace(k, v)
    if pd:
        d = pd["page"]
        html = re.sub(r"\{\{cite:([\w,]+)\}\}", lambda m: cite_html(m.group(1), order), html)
        html = html.replace("{{sources}}", sources_html(d["sources"]))
        if "{{timeline-list}}" in html:
            html = html.replace("{{timeline-list}}", timeline_list_html(d, order))
        if "{{spec-list}}" in html:
            html = html.replace("{{spec-list}}", spec_list_html(d, order))
        cited = set(re.findall(r'href="#src-(\w+)"', html)) | set(src_keys(d))
        unused = [s["id"] for s in d["sources"] if s["id"] not in cited]
        if unused:
            sys.exit(f"build.py: {name}: sources never cited: {', '.join(unused)}")
    html = html.replace("{{repo}}", REPO_URL)
    left = re.findall(r"\{\{[^}]*\}\}", html)
    if left:
        sys.exit(f"build.py: {name}: unresolved placeholders {sorted(set(left))}")
    files = {f"{name}.html": html}
    if pd:
        files[f"{name}-data.js"] = "window.BRV=" + json.dumps(pd, separators=(",", ":"), ensure_ascii=False) + ";\n"
        assert f"{name}-data.js" in scripts, f"{name}: the page block must load {name}-data.js"
    return files


def pages():
    """index.html, then every other site/src/<name>.html (files starting with _ are partials, not pages)."""
    names = sorted(f[:-5] for f in os.listdir(os.path.join(SITE, "src")) if f.endswith(".html") and not f.startswith("_"))
    return ["index"] + [n for n in names if n != "index"]


def build():
    inprog = json.load(open(os.path.join(SITE, "in_progress.json")))
    data = {"cpi": cpi_data(), "bp": bp_data(), "cache": cache_data(), "fmax": fmax_data(),
            "inprogress": inprog, "traces": traces(), "race": bp_stream(), "cstream": json.load(open(os.path.join(SITE, "data", "cache_stream.json"))), "coverage": json.load(open(os.path.join(SITE, "data", "coverage.json"))), "bugs": bugs(), "mlkem": mlkem_data(), "leakage": json.load(open(os.path.join(SITE, "data", "leakage.json"))), "repo": REPO_URL}
    files = {"data.js": "window.BRV=" + json.dumps(data, separators=(",", ":")) + ";\n"}
    for n in pages():
        files.update(render(n))
    for n in pages()[1:]:   # each sub-page is linked from the main page's nav, and links back to it
        assert f'href="{n}.html"' in files["index.html"], f"index.html has no link to {n}.html"
        assert 'href="index.html' in files[f"{n}.html"], f"{n}.html has no link back to index.html"
    return files


if __name__ == "__main__":
    if "--traces" in sys.argv:
        make_traces()
    files = build()
    if "--check" in sys.argv:
        bad = [n for n, c in files.items() if not os.path.exists(os.path.join(SITE, n)) or open(os.path.join(SITE, n), encoding="utf-8").read() != c]
        if bad:
            sys.exit(f"site/ is stale: {', '.join(bad)} differ from build.py's output; run site/build.py and commit")
        print("site/ is up to date")
    else:
        for n, c in files.items():
            with open(os.path.join(SITE, n), "w", encoding="utf-8") as f:
                f.write(c)
        print("wrote", ", ".join(files), f"({sum(len(c) for c in files.values()) // 1024} KB)")

#!/bin/bash
# run_nist.sh — the NIST SP 800-90B reference tool on the bits kept in logs/<date>/ (see doc/entropy_source.md).
#
#   NIST_EA=<path to SP800-90B_EntropyAssessment/cpp> host/run_nist.sh [logs/2026-12-07] [OUT_DIR]
#
# Needs ea_non_iid and ea_restart built from github.com/usnistgov/SP800-90B_EntropyAssessment (the figures in the
# doc used commit 87c104d). Per build: ea_non_iid -a on the DIV 64 capture (2^20 one-bit samples) and on its 4-to-1
# fold, then ea_restart on the first 1000 rows x 1000 columns of each restart capture with H_I from ea_non_iid.
# Control: ea_non_iid on 2^20 independent bits from numpy (seed 12345) with each build's ones fraction and 0.5.
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
logs=${1:-$here/logs/2026-12-07}
out=${2:-$logs/nist}
: "${NIST_EA:?set NIST_EA to the SP800-90B_EntropyAssessment/cpp directory}"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
python3 - "$logs" "$work" <<'PY'
import sys, numpy as np
logs, work = sys.argv[1], sys.argv[2]
for t in range(3):
    for n in ("div64_r0", "restart_div64_r0", "restart_div1_r0"):
        b = np.unpackbits(np.fromfile(f"{logs}/build{t}/{n}.packed", dtype=np.uint8), bitorder="little")
        assert len(b) == 1 << 20
        if n == "div64_r0":
            b.tofile(f"{work}/b{t}.bin")
            (b.reshape(-1, 4).sum(axis=1) & 1).astype(np.uint8).tofile(f"{work}/b{t}_fold.bin")
        else:
            b.reshape(1024, 1024)[:1000, :1000].tofile(f"{work}/b{t}_{n}.bin")
r = np.random.default_rng(12345)
for p in (0.548, 0.525, 0.585, 0.5):
    (r.random(1 << 20) < p).astype(np.uint8).tofile(f"{work}/iid_{p}.bin")
PY
cd "$work"
for t in 0 1 2; do
  "$NIST_EA"/ea_non_iid -a -v b$t.bin 1 > "$out/non_iid_build$t.txt" 2>&1
  "$NIST_EA"/ea_non_iid -a -v b${t}_fold.bin 1 > "$out/non_iid_folded_build$t.txt" 2>&1
  H=$(awk '/H_original/ {print $2}' "$out/non_iid_build$t.txt")
  for d in 64 1; do
    "$NIST_EA"/ea_restart -n -v b${t}_restart_div${d}_r0.bin 1 "$H" > "$out/restart_div${d}_build$t.txt" 2>&1 || true
  done
  echo "build $t: H_original $H; restart DIV 64: $(grep -oE 'min\(H_r, H_c, H_I\): [0-9.]+|Sanity Check Failed' "$out/restart_div64_build$t.txt")"
done
for p in 0.548 0.525 0.585 0.5; do
  "$NIST_EA"/ea_non_iid -a iid_$p.bin 1 > "$out/control_independent_p$p.txt" 2>&1
  echo "control p=$p: $(awk '/H_original/ {print $2}' "$out/control_independent_p$p.txt")"
done

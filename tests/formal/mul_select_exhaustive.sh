#!/bin/bash
# Exhaustive check of the core's multiply expressions (tests/formal/sva/mul_select.sv) at widths too wide
# for the solver: every operand pair and MUL, MULH, MULHSU, MULHU, simulated with Verilator.
#   tests/formal/mul_select_exhaustive.sh [width ...]     (default: 12 16; 16 is 2^34 evaluations, minutes)
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
OUT=${OUT:-$REPO/build/formal/mul_exhaustive}
rc=0
for w in ${*:-12 16}; do
  d="$OUT/w$w"; rm -rf "$d"; mkdir -p "$d"
  verilator --cc --exe --build -O3 -j 2 -Wno-fatal -DMUL_W=$w -GW=$w --top-module mul_select -CFLAGS "-O2 -DMUL_W=$w" \
    --Mdir "$d" "$REPO/tests/formal/sva/mul_select.sv" "$REPO/tests/formal/sva/mul_select_exhaustive.cpp" > "$d/build.log" 2>&1 \
    || { echo "W=$w: build failed ($d/build.log)"; rc=1; continue; }
  "$d/Vmul_select" || rc=1
done
exit $rc

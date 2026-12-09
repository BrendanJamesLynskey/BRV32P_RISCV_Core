#!/bin/bash
# Seeded faults for the 32-bit multiply proof (tests/formal/sva/mul_core.sby): each must make the task of the
# operation it breaks fail, and the others still pass.
#   tests/formal/mul_mutants.sh            -> one line per fault; exit 1 if any fault is not caught
# Each fault is one edit to a copy of rtl/core/brv32p_core.v; then run_sva.sh runs the proof on that copy.
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
WORK=${WORK:-$REPO/build/formal/mul_mutants}
rm -rf "$WORK"; mkdir -p "$WORK"
rc=0
run() {   # $1 = id, $2 = tasks that must fail, $3 = original text, $4 = faulty text, $5 = description
  local d="$WORK/$1"; mkdir -p "$d/repo"
  cp -r "$REPO/rtl" "$REPO/tests" "$d/repo/"
  python3 - "$d/repo/rtl/core/brv32p_core.v" "$3" "$4" <<'PY' || { echo "$1: edit not applied"; rc=1; return; }
import sys
p, o, n = sys.argv[1:4]; s = open(p).read()
assert s.count(o) == 1, "original text not found once"
open(p, "w").write(s.replace(o, n))
PY
  out=$(REPO="$d/repo" OUT="$d/out" SBY_J=${SBY_J:-1} TIMEOUT=${TIMEOUT:-1800} "$REPO/tests/formal/run_sva.sh" mul_core 2>&1)
  failed=$(echo "$out" | grep -v 'DONE (PASS' | sed -n 's/^mul_core_\([a-z]*\) .*/\1/p' | sort | tr '\n' ' ' | sed 's/ $//')
  want=$(echo "$2" | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
  if [ "$failed" = "$want" ]; then v=caught; else v=MISSED; rc=1; fi
  echo "$1 ($5): $v; tasks not passing: ${failed:-none} (expected: $want)"
}
run M1 "mulhsu" "wire signed [32:0] mul_b = {md_op_mem == MD_MULH && rs2_data_mem[31], rs2_data_mem};" \
  "wire signed [32:0] mul_b = {(md_op_mem == MD_MULH || md_op_mem == MD_MULHSU) && rs2_data_mem[31], rs2_data_mem};" \
  "MULHSU: rs2 sign-extended"
run M2 "mulhu" "wire signed [32:0] mul_a = {md_op_mem != MD_MULHU && rs1_data_mem[31], rs1_data_mem};" \
  "wire signed [32:0] mul_a = {rs1_data_mem[31], rs1_data_mem};" "MULHU: rs1 sign-extended"
run M3 "mulh mulhsu mulhu" "wire [31:0] mul_result = (md_op_mem == MD_MUL) ? mul_p[31:0] : mul_p[63:32];" \
  "wire [31:0] mul_result = (md_op_mem == MD_MUL) ? mul_p[31:0] : mul_p[64:33];" "high half taken one bit high"
run M4 "mulh" "wire signed [32:0] mul_a = {md_op_mem != MD_MULHU && rs1_data_mem[31], rs1_data_mem};" \
  "wire signed [32:0] mul_a = {md_op_mem == MD_MULHSU && rs1_data_mem[31], rs1_data_mem};" "MULH: rs1 zero-extended"
run M5 "mul" "wire [31:0] mul_result = (md_op_mem == MD_MUL) ? mul_p[31:0] : mul_p[63:32];" \
  "wire [31:0] mul_result = (md_op_mem == MD_MUL) ? {mul_p[31:1], 1'b0} : mul_p[63:32];" "MUL: bit 0 of the product dropped"
exit $rc

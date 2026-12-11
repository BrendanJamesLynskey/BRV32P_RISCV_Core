#!/bin/bash
# Seeded faults for the unbounded pc_fwd proof (brief 12): each must stop the proof passing.
#   tests/formal/pcfwd_mutants.sh          -> one line per fault; exit 1 if any fault is not caught
# For each fault (one edit to a copy of rtl/), two runs:
#   proof: run_subset.sh METHOD=lemmas (k-induction with the helper invariants, PCFWD_K, default 4) must not PASS
#          (FAIL: a counterexample from reset within the depth; UNKNOWN: the induction step fails);
#   bmc:   riscv-formal's own pc_fwd check, bounded, must FAIL: the fault is a real pc_fwd violation with a
#          counterexample from reset, not only a broken induction step. The check step is the CI one (14, the fast
#          configuration) unless the fault gives one: a trap's pair of records comes later than step 14 allows (the
#          checker ignores records before step 10), so F4 is checked at step 20.
# Environment: REPO, WORK (default build/formal/pcfwd_mutants), SOLVER (default yices), TIMEOUT (seconds per run, 1800),
# ONLY (fault ids to run, e.g. "F1 F2").
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
WORK=${WORK:-$REPO/build/formal/pcfwd_mutants}
rm -rf "$WORK"; mkdir -p "$WORK"
rc=0
run() {   # $1 = id, $2 = file under rtl/, $3 = original text, $4 = faulty text, $5 = description, $6 = bounded check step (14)
  [ -n "${ONLY:-}" ] && ! echo " $ONLY " | grep -q " $1 " && return
  local d="$WORK/$1"; mkdir -p "$d/repo"
  cp -r "$REPO/rtl" "$REPO/tests" "$REPO/third_party" "$d/repo/"
  python3 - "$d/repo/rtl/$2" "$3" "$4" <<'PY' || { echo "$1: edit not applied"; rc=1; return; }
import sys
p, o, n = sys.argv[1:4]; s = open(p).read()
assert s.count(o) == 1, "original text not found once"
open(p, "w").write(s.replace(o, n))
PY
  local t0=$(date +%s)
  REPO="$d/repo" OUT="$d/prove" CFG=deep IMEM_REGISTERED=1 METHOD=lemmas SOLVER=${SOLVER:-yices} JOBS=1 \
    TIMEOUT=${TIMEOUT:-1800} "$REPO/tests/formal/run_subset.sh" pc_fwd_ch0 >/dev/null 2>&1
  local l="$d/prove/riscv-formal-run/cores/brv32p/checks/pc_fwd_ch0/logfile.txt"
  local prv=$(tail -1 "$l" 2>/dev/null | sed -n 's/.*DONE (\([A-Z]*\).*/\1/p'); prv=${prv:-TIMEOUT}
  local why=$(grep -h 'Assert failed in' "$l" 2>/dev/null | head -1 | sed 's/.*engine_0\.\([a-z]*\): .*Assert failed in rvfi_testbench: \(.*\)/\2 (\1)/' | sed 's/ (_witness_[^)]*)//')
  local t1=$(date +%s)
  local step=${6:-14}   # the fast configuration's pc_fwd check step (14), or a later one for a fault whose pair of records comes later
  sed -i "s/^pc_fwd    10    14$/pc_fwd    10    $step/" "$d/repo/tests/formal/run_subset.sh"
  REPO="$d/repo" OUT="$d/bmc" IMEM_REGISTERED=1 SOLVER=${BMC_SOLVER:-boolector} JOBS=1 TIMEOUT=${TIMEOUT:-1800} \
    "$d/repo/tests/formal/run_subset.sh" pc_fwd_ch0 >/dev/null 2>&1
  local bmc=$(awk '{print $2}' "$d/bmc/riscv-formal-run/cores/brv32p/results.txt" 2>/dev/null); bmc=${bmc:-MISSING}
  local t2=$(date +%s)
  if [ "$prv" != PASS ] && [ "$bmc" = FAIL ]; then v=caught; else v=MISSED; rc=1; fi
  echo "$1 ($5): $v; proof: $prv ${why:+at $why} ($((t1 - t0)) s); riscv-formal bmc, check at step $step: $bmc ($((t2 - t1)) s)"
}
run F1 core/brv32p_core.v "      pc_next = branch_target_ex;" "      pc_next = branch_target_ex + 32'd4;" \
  "a taken branch or jump that was mispredicted fetches 4 bytes past its target"
run F2 core/hazard_unit.v "      flush_id  = 1'b1;" "      flush_id  = 1'b0;" \
  "a redirect does not flush ID (the wrong-path instruction there goes on)"
run F3 core/brv32p_core.v "      pc_next = mepc_out;" "      pc_next = mepc_out + 32'd4;" \
  "MRET returns 4 bytes past mepc"
run F4 core/brv32p_core.v "      pc_next = mtvec_out;" "      pc_next = mtvec_out + 32'd4;" \
  "a trap fetches its handler 4 bytes past mtvec" 20
run F5 core/hazard_unit.v "      flush_ex  = 1'b1;
" "      flush_ex  = 1'b0;
" \
  "a redirect does not flush EX (the wrong-path instruction in ID moves on into EX)"
exit $rc

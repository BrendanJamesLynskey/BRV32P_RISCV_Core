#!/bin/bash
# Checks of the unbounded pc_bwd, causal, unique and reg proofs (brief 18): controls, non-vacuity covers, seeded faults.
#   tests/formal/lemma_mutants.sh            -> one line per run; exit 1 if any control passes, a cover is not reached
#                                               or a fault is not caught
# Each proof is run_subset.sh METHOD=lemmas: riscv-formal's own harness, k-induction (LEMMA_K, default 4) with the
# proved assertions of tests/formal/brv32p/<check>_check_lemma.vh appended to riscv-formal's checker (and, for reg, the
# proved helper invariants of reg_props.vh, reg_rf_props.vh and pcfwd_props.vh in the core).
#   controls: the checker's pf_cyc left unjoined (LEMMA_JOIN=none), joined to the wrong signal (LEMMA_JOIN=wrong), and
#             riscv-formal's checker without the lemma file (LEMMA_CHECKER=plain): each must not PASS;
#   cover:    LEMMA_MODE=cover at the check's checks.cfg depth: the check cycle is reached with the checker's
#             assumptions met (the lemma file's cover statement), must PASS;
#   faults:   one edit to a copy of rtl/, two runs each: the proof must not PASS, and riscv-formal's own bounded check
#             (the CI configuration with the check step moved to 20, 16 for reg) must FAIL, so the fault is a real
#             violation with a trace from reset. pc_bwd, causal and unique see the core only through rvfi_order, so
#             their faults (F1-F3) are in the order counter of rtl/pkg/brv32p_rvfi.vh; reg's (R1-R3) are in the core.
# Environment: REPO, WORK (default build/formal/lemma_mutants), SOLVER (default yices), TIMEOUT (seconds per run, 1800;
# COVER_TIMEOUT for the covers, default 3600; COVER_SOLVER, default yices: boolector's cover of pc_bwd at depth 31 passed 7.9 GB and was stopped;
# NO_COVER=1 skips the covers), ONLY (run ids, e.g. "pc_bwd:F1 unique:cover reg:R2").
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
WORK=${WORK:-$REPO/build/formal/lemma_mutants}
rm -rf "$WORK"; mkdir -p "$WORK"
rc=0
res() {   # $1 = run_subset OUT dir, $2 = check: result word and the first failed assertion
  local l="$1/riscv-formal-run/cores/brv32p/checks/$2_ch0/logfile.txt"   # CFG=deep runs; the bounded CI-configuration runs are in fast/
  [ -e "$l" ] || l="$1/riscv-formal-run/cores/brv32p/fast/$2_ch0/logfile.txt"
  local r=$(tail -1 "$l" 2>/dev/null | sed -n 's/.*DONE (\([A-Z]*\).*/\1/p'); r=${r:-TIMEOUT}
  local why=$(grep -h 'Assert failed in' "$l" 2>/dev/null | head -1 | sed -e 's/.*engine_0\.\([a-z]*\): .*Assert failed in rvfi_testbench: \(.*\)/\2 (\1)/' \
    -e 's/.*engine_0: .*Assert failed in rvfi_testbench: //' | sed 's/ (_witness_[^)]*)//')
  echo "$r${why:+ at $why}"
}
proof() {   # $1 = repo, $2 = out, $3 = check, then env assignments
  local r=$1 o=$2 c=$3; shift 3
  env REPO="$r" OUT="$o" CFG=deep IMEM_REGISTERED=1 METHOD=lemmas SOLVER=${SOLVER:-yices} JOBS=1 \
    TIMEOUT=${TIMEOUT:-1800} "$@" "$REPO/tests/formal/run_subset.sh" "${c}_ch0" >/dev/null 2>&1
}
want() { [ -z "${ONLY:-}" ] || echo " $ONLY " | grep -q " $1 "; }
for c in pc_bwd causal unique reg; do
  for k in none wrong plain; do
    want "$c:$k" || continue
    t0=$(date +%s)
    if [ $k = plain ]; then proof "$REPO" "$WORK/$c-$k" $c LEMMA_CHECKER=plain; else proof "$REPO" "$WORK/$c-$k" $c LEMMA_JOIN=$k; fi
    r=$(res "$WORK/$c-$k" $c); case "$r" in PASS*) v=MISSED; rc=1 ;; *) v=fails ;; esac
    echo "$c control $k: $v; proof: $r ($(( $(date +%s) - t0 )) s)"
  done
  if want "$c:cover" && [ -z "${NO_COVER:-}" ]; then
    t0=$(date +%s); proof "$REPO" "$WORK/$c-cover" $c LEMMA_MODE=cover TIMEOUT=${COVER_TIMEOUT:-3600} SOLVER=${COVER_SOLVER:-yices}
    l="$WORK/$c-cover/riscv-formal-run/cores/brv32p/checks/${c}_ch0/logfile.txt"
    r=$(res "$WORK/$c-cover" $c); [ "${r%% *}" = PASS ] || rc=1
    echo "$c cover: $r; $(grep -h 'Reached cover statement' "$l" | sed 's/.*Reached cover statement at \([^ ]*\) in step \([0-9]*\).*/\1 reached in step \2/' | sort -u | tr '\n' ' ')($(( $(date +%s) - t0 )) s)"
  fi
done
fault() {   # $1 = id, $2 = file under rtl/, $3 = original text, $4 = faulty text, $5 = description, $6.. = checks
  local id=$1 file=$2 o=$3 n=$4 desc=$5; shift 5
  local d="$WORK/$id"; mkdir -p "$d/repo"
  cp -r "$REPO/rtl" "$REPO/tests" "$REPO/third_party" "$d/repo/"
  python3 - "$d/repo/rtl/$file" "$o" "$n" <<'PY' || { echo "$id: edit not applied"; rc=1; return; }
import sys
p, o, n = sys.argv[1:4]; s = open(p).read()
assert s.count(o) == 1, "original text not found once"
open(p, "w").write(s.replace(o, n))
PY
  # the CI configuration's check step (14) moved to 20 for the bounded runs: the checkers ignore records before step 10
  sed -i -e 's/^pc_bwd    10    14$/pc_bwd    10    20/' -e 's/^unique    1  10 14$/unique    1  10 20/' \
    -e 's/^causal    10    14$/causal    10    20/' -e 's/^reg       10    14$/reg       10    16/' "$d/repo/tests/formal/run_subset.sh"
  for c in "$@"; do
    want "$c:$id" || continue
    local t0=$(date +%s)
    REPO="$d/repo" proof "$d/repo" "$d/$c-prove" $c
    local prv=$(res "$d/$c-prove" $c) t1=$(date +%s)
    REPO="$d/repo" OUT="$d/$c-bmc" IMEM_REGISTERED=1 SOLVER=${BMC_SOLVER:-boolector} JOBS=1 TIMEOUT=${TIMEOUT:-1800} \
      "$d/repo/tests/formal/run_subset.sh" "${c}_ch0" >/dev/null 2>&1
    local bmc=$(res "$d/$c-bmc" $c) t2=$(date +%s)
    if [ "${prv%% *}" != PASS ] && [ "${bmc%% *}" = FAIL ]; then v=caught; else v=MISSED; rc=1; fi
    echo "$c $id ($desc): $v; proof: $prv ($((t1 - t0)) s); riscv-formal bmc, check at step $([ $c = reg ] && echo 16 || echo 20): $bmc ($((t2 - t1)) s)"
  done
}
fault F1 pkg/brv32p_rvfi.vh "      rvfi_order <= rvfi_order + 64'd1;" "      rvfi_order <= rv_trap ? rvfi_order - 64'd1 : rvfi_order + 64'd1;" \
  "after a trap's record the order number goes back by one" pc_bwd causal unique
fault F2 pkg/brv32p_rvfi.vh "      rvfi_order <= rvfi_order + 64'd1;" "      rvfi_order <= (rv_insn == 32'h30200073) ? 64'd0 : rvfi_order + 64'd1;" \
  "after an MRET's record the order number starts again at 0" pc_bwd causal unique
fault F3 pkg/brv32p_rvfi.vh "      rvfi_order <= rvfi_order + 64'd1;" "      rvfi_order <= rv_trap ? rvfi_order : rvfi_order + 64'd1;" \
  "a trap's record does not advance the order number (the next record repeats it)" unique
fault R1 core/brv32p_core.v "    fwd_sel = (wr_m && rd_m != 5'd0 && rd_m == rs) ? FWD_EX_MEM :
              (wr_w && rd_w != 5'd0 && rd_w == rs) ? FWD_MEM_WB : FWD_NONE;" "    fwd_sel = (wr_w && rd_w != 5'd0 && rd_w == rs) ? FWD_MEM_WB :
              (wr_m && rd_m != 5'd0 && rd_m == rs) ? FWD_EX_MEM : FWD_NONE;" \
  "forwarding prefers WB over MEM (an older value wins when both write the register)" reg
fault R2 core/regfile.v "                    (wr_en && rd_addr == rs1_addr)      ? rd_data :
" "" \
  "the register file's write-through for rs1 removed (ID reads the old value while WB writes it)" reg
fault R3 core/hazard_unit.v "  assign load_use_hazard = ex_mem_rd && (ex_rd != 5'd0) &&
                           ((ex_rd == id_rs1) || (ex_rd == id_rs2));" "  assign load_use_hazard = ex_mem_rd && (ex_rd != 5'd0) &&
                           (ex_rd == id_rs1);" \
  "a load followed by an instruction that reads its rd as rs2 gets no bubble" reg
exit $rc

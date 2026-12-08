#!/bin/bash
# Seeded faults for the cache proofs: each must make the claim fail (BMC) and the unbounded proof fail.
#   tests/formal/cache_mutants.sh            -> one line per fault; exit 1 if any fault is not caught
# Each fault is one edit to a copy of rtl/cache/{icache,dcache}.v; then run_sva.sh runs the proof on that copy.
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
WORK=${WORK:-$REPO/build/formal/cache_mutants}
rm -rf "$WORK"; mkdir -p "$WORK"
rc=0
run() {   # $1 = id, $2 = proof (icache_flat|dcache_flat), $3 = file, $4 = original text, $5 = faulty text, $6 = description
  local d="$WORK/$1"; mkdir -p "$d/repo"
  cp -r "$REPO/rtl" "$REPO/tests" "$d/repo/"
  python3 - "$d/repo/rtl/cache/$3" "$4" "$5" <<'PY' || { echo "$1: edit not applied"; rc=1; return; }
import sys
p, o, n = sys.argv[1:4]; s = open(p).read()
assert s.count(o) == 1, "original text not found once"
open(p, "w").write(s.replace(o, n))
PY
  out=$(REPO="$d/repo" OUT="$d/out" SBY_J=${SBY_J:-2} TIMEOUT=${TIMEOUT:-1800} "$REPO/tests/formal/run_sva.sh" "$2" 2>&1)
  bmc=$(echo "$out" | sed -n "s/^$2_bmc (sby rc=[0-9]*): //p")
  prv=$(echo "$out" | sed -n "s/^$2_prove (sby rc=[0-9]*): //p")
  if echo "$bmc" | grep -q FAIL && ! echo "$prv" | grep -q PASS; then v=caught; else v=MISSED; rc=1; fi
  echo "$1 ($6): $v; bmc: $bmc; prove: $prv"
}
run I1 icache_flat icache.v "assign hit_way1 = valid_mem[set][1] && (tag1_q == tag);" \
  "assign hit_way1 = valid_mem[set][1] && (tag0_q == tag);" "way 1 compared with way 0's tag"
run I2 icache_flat icache.v "          if (invalidate) begin
            for (s = 0; s < SETS; s = s + 1)" "          if (1'b0) begin
            for (s = 0; s < SETS; s = s + 1)" "FENCE.I in the idle state dropped"
run I3 icache_flat icache.v "if (fill_word_cnt == word_sel) crit_word" "if (fill_word_cnt == word_sel + 2'd1) crit_word" \
  "critical word taken one word late"
run D1 dcache_flat dcache.v "wire dw_hit  = (state == DC_IDLE) && wr_en && hit && !wbuf_valid;" "wire dw_hit  = 1'b0;" \
  "store hit not written into the line"
run D2 dcache_flat dcache.v "wire dw_pend = (state == DC_FILL_DONE) && pending_is_write;" "wire dw_pend = 1'b0;" \
  "store after a write-miss fill dropped"
run D3 dcache_flat dcache.v "assign hit_way = hit1;" "assign hit_way = hit0;" "store written into the other way"
exit $rc

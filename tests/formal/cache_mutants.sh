#!/bin/bash
# Seeded faults for the cache proofs: each must make the claim fail (BMC) and the unbounded proof fail.
#   tests/formal/cache_mutants.sh            -> one line per fault; exit 1 if any fault is not caught
#   tests/formal/cache_mutants.sh frame      -> the faults F1-F3 for the per-set frame lemma (cache_frame.sby) only
#   tests/formal/cache_mutants.sh mapped     -> the faults M1-M7 for the built-size proofs with the valid and LRU
#                                               memories mapped to flip-flops (cache_built_mapped.sby): each must stop its
#                                               task passing, as for the prove tasks above (FAIL: a counterexample from
#                                               reset within the depth; UNKNOWN: the induction step fails, which for the
#                                               frame lemma, a claim about any state, is a counterexample to it)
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
run_frame() {   # $1 = id, $2 = tasks that must fail, $3 = file, $4 = original text, $5 = faulty text, $6 = description
  local d="$WORK/$1"; mkdir -p "$d/repo"
  cp -r "$REPO/rtl" "$REPO/tests" "$d/repo/"
  python3 - "$d/repo/rtl/cache/$3" "$4" "$5" <<'PY' || { echo "$1: edit not applied"; rc=1; return; }
import sys
p, o, n = sys.argv[1:4]; s = open(p).read()
assert s.count(o) == 1, "original text not found once"
open(p, "w").write(s.replace(o, n))
PY
  out=$(REPO="$d/repo" OUT="$d/out" SBY_J=${SBY_J:-1} TIMEOUT=${TIMEOUT:-1800} "$REPO/tests/formal/run_sva.sh" cache_frame 2>&1)
  failed=$(echo "$out" | grep -v 'DONE (PASS' | sed -n 's/^cache_frame_\([a-z0-9]*\) .*/\1/p' | sort | tr '\n' ' ' | sed 's/ $//')
  if [ "$failed" = "$2" ]; then v=caught; else v=MISSED; rc=1; fi
  echo "$1 ($6): $v; tasks not passing: ${failed:-none} (expected: $2)"
}
run_mapped() {   # $1 = id, $2 = the task that must fail, $3 = file, $4 = original text, $5 = faulty text, $6 = description
  local d="$WORK/$1"; mkdir -p "$d/repo"
  cp -r "$REPO/rtl" "$REPO/tests" "$d/repo/"
  python3 - "$d/repo/rtl/cache/$3" "$4" "$5" <<'PY' || { echo "$1: edit not applied"; rc=1; return; }
import sys
p, o, n = sys.argv[1:4]; s = open(p).read()
assert s.count(o) == 1, "original text not found once"
open(p, "w").write(s.replace(o, n))
PY
  out=$(REPO="$d/repo" OUT="$d/out" SBY_TASKS="$2" SBY_J=1 TIMEOUT=${TIMEOUT:-1800} "$REPO/tests/formal/run_sva.sh" cache_built_mapped 2>&1)
  res=$(echo "$out" | sed -n "s/^cache_built_mapped_$2 (sby rc=[0-9]*): //p")
  if echo "$res" | grep -qE 'DONE \((FAIL|UNKNOWN)'; then v=caught; else v=MISSED; rc=1; fi
  echo "$1 ($6): $v; $2: $res"
}
if [ "${1:-}" = mapped ]; then
  run_mapped M1 fi256y icache.v "assign hit_way1 = valid_mem[set][1] && (tag1_q == tag);" \
    "assign hit_way1 = valid_mem[set][1] && (tag0_q == tag);" "I-cache way 1 compared with way 0's tag"
  run_mapped M2 fi256y icache.v "          if (invalidate) begin
            for (s = 0; s < SETS; s = s + 1)" "          if (1'b0) begin
            for (s = 0; s < SETS; s = s + 1)" "I-cache FENCE.I in the idle state dropped"
  run_mapped M3 fi256y icache.v "if (fill_word_cnt == word_sel) crit_word" "if (fill_word_cnt == word_sel + 2'd1) crit_word" \
    "I-cache critical word taken one word late"
  run_mapped M4 vi256 icache.v "valid_mem[set][fill_way] <= 1'b1;" "valid_mem[set ^ 1'b1][fill_way] <= 1'b1;" \
    "I-cache valid bit set in the neighbouring set"
  run_mapped M5 vi256 icache.v "lru[set] <= hit_way0 ? 1'b1 : 1'b0;" "lru[set ^ 1'b1] <= hit_way0 ? 1'b1 : 1'b0;" \
    "I-cache LRU bit of a hit written into the neighbouring set"
  run_mapped M6 vd64 dcache.v "valid_mem[set_idx][fill_way] <= 1'b1;" "valid_mem[set_idx ^ 1'b1][fill_way] <= 1'b1;" \
    "D-cache valid bit set in the neighbouring set"
  run_mapped M7 vd64 dcache.v "lru[set_idx]                 <= fill_way ? 1'b0 : 1'b1;" \
    "lru[set_idx ^ 1'b1]                 <= fill_way ? 1'b0 : 1'b1;" "D-cache LRU bit of a fill written into the neighbouring set"
  exit $rc
fi
if [ "${1:-}" = frame ]; then
  run_frame F1 "i2 i256" icache.v "if (!fill_way) tag0[set] <= tag;" "if (!fill_way) tag0[set ^ 1'b1] <= tag;" "I-cache tag written into the neighbouring set"
  run_frame F2 "d2 d64" dcache.v "data_mem[{set_idx, dw_way, dw_word}][bi*8 +: 8] <= dw_data[bi*8 +: 8];" \
    "data_mem[{set_idx ^ 1'b1, dw_way, dw_word}][bi*8 +: 8] <= dw_data[bi*8 +: 8];" "D-cache data written into the neighbouring set"
  run_frame F3 "i2" icache.v "valid_mem[set][fill_way] <= 1'b1;" "valid_mem[set ^ 1'b1][fill_way] <= 1'b1;" "I-cache valid bit set in the neighbouring set"
  exit $rc
fi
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

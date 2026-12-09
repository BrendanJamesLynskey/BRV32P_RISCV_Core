#!/bin/bash
# SVA-style (immediate-assert) proofs with sby on the bus fabric, the caches and other blocks.
#   tests/formal/run_sva.sh [name ...]      names: axi_fabric axi_fabric_deviation dcache_flat icache_flat secboot zkr mq_finish muldiv_div mul_core cache_frame cache_flat_built cache_built_mapped
# SBY_J=<n>: at most n sby tasks at once (default: sby's own, one per core). TIMEOUT: seconds per proof file.
# SBY_TASKS="<task> ...": run only these tasks of each named proof file (default: all of its tasks).
# Native Yosys front end (read -formal); same synchronous-reset copy of the RTL as run_subset.sh.
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
OUT=${OUT:-$REPO/build/formal/sva}
rm -rf "$OUT"; mkdir -p "$OUT"; cp -r "$REPO/rtl" "$OUT/rtl"
find "$OUT/rtl" -name '*.v' | xargs sed -i 's/posedge clk or negedge rst_n/posedge clk/g'
names=${*:-axi_fabric dcache_flat}
rc=0
for n in $names; do
  sed -e "s|@rtl@|$OUT/rtl|g" -e "s|@sva@|$REPO/tests/formal/sva|g" "$REPO/tests/formal/sva/$n.sby" > "$OUT/$n.sby"
  (cd "$OUT" && timeout "${TIMEOUT:-1800}" sby ${SBY_J:+-j $SBY_J} -f "$n.sby" ${SBY_TASKS:-} >/dev/null 2>&1); r=$?
  for l in "$OUT/$n"/logfile.txt "$OUT/$n"_*/logfile.txt; do [ -f "$l" ] || continue; echo "$(basename "$(dirname "$l")") (sby rc=$r): $(tail -1 "$l" | sed 's/.*\] //')"; done
  [ "$n" = axi_fabric_deviation ] || [ $r -eq 0 ] || rc=1
done
exit $rc

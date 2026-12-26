#!/usr/bin/env bash
# run_dense_sdot4.sh — build dense_sdot4.c, run it on the RTL of this checkout (Icarus), check it against Spike's
# model in lockstep, and print the cycle table (dense_sdot4_report.py). Branch sdot4-sim only.
# Usage: tests/bench/run_dense_sdot4.sh      (LOCKSTEP=0 skips Spike; SPIKE and XBRVDSP_LIB as in run_bench.sh)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
CROSS="${CROSS:-riscv64-unknown-elf-}"
MARCH="${MARCH:-rv32imc_zicsr}"
B="$HERE/build/dense"
mkdir -p "$B"
SPIKE="${SPIKE:-$(command -v spike || true)}"
LOCKSTEP="${LOCKSTEP:-1}"
[ -x "$SPIKE" ] || LOCKSTEP=0

"${CROSS}gcc" -O2 -falign-loops=4 -mabi=ilp32 -mcmodel=medany -ffreestanding -I "$HERE" -march="$MARCH" -static -nostdlib \
  -nostartfiles -T "$HERE/link.ld" "$HERE/crt.S" "$HERE/dense_sdot4.c" -o "$B/dense.elf"
"${CROSS}objcopy" -O binary "$B/dense.elf" "$B/dense.bin"
python3 "$ROOT/tests/isa/elf2hex.py" "$B/dense.bin" "$B/dense.hex"
tohost=$("${CROSS}nm" "$B/dense.elf" | awk '$3 == "tohost" { print $1 }')

. "$HERE/sim.sh"
sim_build "$B/sim" 16384
result=$(cd "$B" && $(sim_cmd "$B/sim") +hex="$B/dense.hex" +tohost="$tohost" +trace="$B/dense.trace" \
           +pipe="$B/dense.pipe" +timeout=4000000 | grep '^RESULT' || echo "RESULT ERROR (simulator)")
echo "$result"
case "$result" in "RESULT PASS"*) ;; *) exit 1 ;; esac
python3 "$ROOT/scripts/pipeview.py" check "$B/dense.pipe" "$B/dense.trace"
if [ "$LOCKSTEP" = 1 ]; then
  XBRVDSP_LIB="${XBRVDSP_LIB:-$ROOT/tools/spike_xbrvdsp/build/libxbrvdsp.so}"
  "$SPIKE" --priv=m --isa="$MARCH" --extlib="$XBRVDSP_LIB" --extension=xbrvdsp -m0x80000000:0x10000 \
    --log-commits "$B/dense.elf" 2> "$B/dense.spike" || true
  python3 "$ROOT/tests/isa/lockstep.py" "$B/dense.trace" "$B/dense.spike" | tail -n 1
fi
python3 "$HERE/dense_sdot4_report.py" "$B/dense.pipe" | tee "$B/report.txt"
echo "(RTL simulation, Icarus, branch sdot4-sim, SHA $(git -C "$ROOT" rev-parse --short HEAD))"

#!/usr/bin/env bash
# board_runs.sh — the REQ-SEC-4 board method for one bitstream: for each seed, load the bitstream afresh into the
# FPGA's configuration SRAM over JTAG (board/program_sram.tcl: the owner's cable only, no flash), then run
#   host.py --direction board-keygen --seed N         (valid ciphertext)
# load afresh again and run the same with --tamper    (one ciphertext byte changed, implicit rejection)
# so every run starts with a cold predictor and cold caches. Logs go to <out_dir>/<tag>_seed<N>[_tampered].log.
#   fpga/kem/board_runs.sh <file.bit> <out_dir> <tag> <seed> [<seed> ...]
# Needs the board on the cable of board/program_sram.tcl and Vivado (2026.1, or VIVADO_BIN); take _handoff/nexys_board.lock first.
set -uo pipefail
export PATH="${VIVADO_BIN:-/opt/Xilinx/2026.1/Vivado/bin}:$PATH"   # VIVADO_BIN: the bin directory of another Vivado
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"
bit="$1"; out="$2"; tag="$3"; shift 3
mkdir -p "$out"
fail=0
for seed in "$@"; do
  for mode in valid tampered; do
    log="$out/${tag}_seed${seed}$([ $mode = tampered ] && echo _tampered).log"
    ( cd "$out" && vivado -mode batch -nojournal -nolog -source "$ROOT/board/program_sram.tcl" -tclargs "$bit" ) > "$out/.load.out" 2>&1
    if ! grep -q "DONE=1" "$out/.load.out"; then echo "load failed for $log"; cat "$out/.load.out" | tail -5; exit 2; fi
    sleep 1
    { echo "# $(date '+%F %T') fresh JTAG load of $(basename "$bit") (sha256 $(sha256sum "$bit" | cut -c1-16)), then:";
      echo "# host.py --direction board-keygen --seed $seed$([ $mode = tampered ] && echo ' --tamper')";
      python3 "$HERE/host.py" --direction board-keygen --seed "$seed" $([ $mode = tampered ] && echo --tamper); } > "$log" 2>&1 || fail=1
    tail -n 3 "$log"
  done
done
rm -f "$out/.load.out"
exit $fail

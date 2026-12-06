#!/usr/bin/env bash
# run_board.sh — Embench IoT 1.0 on the Nexys A7: fpga/embench/run_board.sh <routed.dcp> [bench ...]
# Programs: CHIP=brv32p-b tests/embench/run_embench.sh board (board/sw/build/embench_<bench>.hex).
# <routed.dcp>: a board build with the testbench's reset address, so each program runs from the address it is
# linked at (link.ld: 0x8000_0000, an alias of the SRAM), as in simulation:
#   vivado -mode batch -source scripts/vivado_board.tcl -tclargs board/sw/build/bringup.hex build/board_emb "RESET_PC=32'h80000000"
# For each benchmark (default: all 19): swap its image into the bitstream (board/swap_program.tcl, about a
# minute), load it over JTAG into the FPGA's configuration SRAM (board/program_sram.tcl; never the flash), and
# read the UART: "mcycle <start> <stop>" (boardsupport.c's two reads around the timed run, at 50 MHz) and
# "result <0|1>" (the benchmark's own check, 0 = pass).
# -> fpga/embench/build/<bench>.board.log, and fpga/embench/build/board.txt: bench, cycles, result.
# Vivado runs: take a heavy slot first.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"
VIV="${VIVADO:-/opt/Xilinx/2025.2/Vivado/bin/vivado}"
dcp="$1"; shift
cd "$ROOT"
[ -f "$dcp" ] || { echo "no $dcp" >&2; exit 2; }
if [ $# -eq 0 ]; then
  set -- $(ls board/sw/build/embench_*.hex | sed 's|.*/embench_||; s|\.hex$||')
fi
B="$HERE/build"; mkdir -p "$B"
for n in "$@"; do
  hex="board/sw/build/embench_$n.hex"; bit="$B/bit_$n/nexys_a7.bit"
  "$VIV" -mode batch -nojournal -nolog -source board/swap_program.tcl -tclargs "$dcp" "$hex" "$bit" > "$B/$n.swap.log" 2>&1 \
    || { echo "$n swap failed (see $B/$n.swap.log)" >&2; exit 1; }
  python3 board/uart_log.py 90 > "$B/$n.board.log" &
  log=$!
  sleep 1
  "$VIV" -mode batch -nojournal -nolog -source board/program_sram.tcl -tclargs "$bit" | grep -E "^DONE=|^ERROR" || true
  for i in $(seq 1 20); do grep -q "^result" "$B/$n.board.log" && break; sleep 1; done   # each run is under a second at 50 MHz
  kill "$log" 2> /dev/null || true; wait "$log" 2> /dev/null || true
  line=$(tr -d '\r' < "$B/$n.board.log" | awk '$1 == "mcycle" { c = $3 - $2 } $1 == "result" { r = $2 } END { print c, r }')
  echo "$n $line" | tee -a "$B/board.txt"
done

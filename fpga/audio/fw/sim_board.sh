#!/usr/bin/env bash
# sim_board.sh — the FIR audio board build in simulation (Icarus): board/sw/audio.c on the board's top level with
# AUDIO=1, a PDM microphone model and the UART decoded (tb/tb_nexys_a7_audio.v). The program is built with a short
# report window (200 samples) and a short self-test; the mic's wake-up time is 2,000 clocks instead of 1,000,000.
# SW_INIT=16'h0006 starts with SW1 and SW2 up (bypass, amp on), as the board ran on 14 Dec 2026.
# MIC_A and MIC_DC set the microphone model's tone amplitude (each of two tones) and offset, full scale 1.0.
# Prints what the UART would show on the host. Writes fpga/audio/fw/build/sim_board.log.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../../.." && pwd)"
"$HERE/build_board.sh" -DN_REPORT=200 -DSELFTEST_CYC=20480 > /dev/null
cp "$ROOT/board/sw/build/audio.hex" "$HERE/build/audio_sim.hex"
iverilog -g2005 -DDIV="${DIV:-15}" -DLINES="${LINES:-3}" ${SW_INIT:+-DSW_INIT=$SW_INIT} ${MIC_A:+-DMIC_A=$MIC_A} ${MIC_DC:+-DMIC_DC=$MIC_DC} -DHEX="\"$HERE/build/audio_sim.hex\"" -o "$HERE/build/tb_audio.vvp" \
  -I "$ROOT/rtl/pkg" -I "$ROOT/rtl/core" \
  "$ROOT"/rtl/core/*.v "$ROOT"/rtl/cache/*.v "$ROOT"/rtl/bus/*.v "$ROOT"/rtl/periph/*.v "$ROOT/rtl/brv32p_soc.v" \
  "$ROOT"/rtl/board/*.v "$ROOT"/fpga/audio/rtl/*.v "$ROOT/tb/tb_nexys_a7_audio.v"
vvp -n "$HERE/build/tb_audio.vvp" | tee "$HERE/build/sim_board.log"

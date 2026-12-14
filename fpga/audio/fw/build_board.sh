#!/usr/bin/env bash
# build_board.sh — build the FIR audio demo's board program (board/sw/audio.c) into board/sw/build/audio.hex,
# the SRAM image of the AUDIO=1 board build (doc/audio_demo.md). Extra arguments are passed to gcc, for example
# the simulation's shorter report window: fpga/audio/fw/build_board.sh -DN_REPORT=200 -DSELFTEST_CYC=20480
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../../.." && pwd)"
mkdir -p "$HERE/build"
python3 "$HERE/gen_audio_data.py" > "$HERE/build/audio_data.h"
CFLAGS_EXTRA="-I $HERE -I $HERE/build -I $ROOT/tests/bench $*" "$ROOT/board/sw/build.sh" audio

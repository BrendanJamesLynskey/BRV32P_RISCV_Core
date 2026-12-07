#!/bin/bash
# sim.sh — the entropy bench's testbench (Icarus), with a mock source in place of the rings.
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..
mkdir -p $here/build
iverilog -g2012 -o $here/build/tb_entropy $here/tb/tb_entropy.v $here/tb/mock_ro_source.v $here/rtl/entropy_board.v \
  $root/rtl/board/board_clk.v $root/fpga/vsensor/rtl/vs_uart.v
vvp -n $here/build/tb_entropy | tee $here/build/tb_entropy.log
grep -q '^PASS' $here/build/tb_entropy.log

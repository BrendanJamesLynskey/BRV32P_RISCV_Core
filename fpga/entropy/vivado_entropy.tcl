# vivado_entropy.tcl — build the entropy bench (Nexys A7-100T): synthesis, implementation, reports, bitstream.
#   vivado -mode batch -source fpga/entropy/vivado_entropy.tcl -tclargs <out_dir> [seed_tag]
# seed_tag (default 0) changes the placer directive between builds, since placement changes the rings' behaviour
# and REQ-SEC-5 asks for more than one build: 0 Default, 1 AltSpreadLogic_high, 2 ExtraNetDelay_high.
set out [lindex $argv 0]
set tag [expr {[llength $argv] > 1 ? [lindex $argv 1] : 0}]
set dirs {Default AltSpreadLogic_high ExtraNetDelay_high}
set_param general.maxThreads 1
file mkdir $out
set here [file dirname [file normalize [info script]]]
set root [file normalize $here/../..]
read_verilog [list $here/rtl/entropy_board.v $root/rtl/periph/zkr_ro_source.v $root/rtl/board/board_clk.v \
              $root/fpga/vsensor/rtl/vs_uart.v]
read_xdc $here/constraints/entropy_board.xdc
cd $out
synth_design -top entropy_board -part xc7a100tcsg324-1 -flatten_hierarchy rebuilt
read_xdc $here/constraints/entropy_rings.xdc
opt_design
place_design -directive [lindex $dirs $tag]
route_design
write_checkpoint -force routed.dcp
report_timing_summary -max_paths 10 -file timing_summary.rpt
report_drc -file drc.rpt
report_utilization -file utilization.rpt
report_methodology -file methodology.rpt
# the rings as placed: every LUT of every ring and its site
set fh [open rings_placement.txt w]
foreach c [lsort [get_cells -hier -filter {NAME =~ *u_src/* && REF_NAME =~ LUT*}]] { puts $fh "[get_property NAME $c] [get_property LOC $c] [get_property BEL $c]" }
close $fh
set n [llength [get_cells -hier -filter {NAME =~ *u_src/* && REF_NAME =~ LUT*}]]
puts "ring LUTs placed: $n (8 rings of 3..17 stages = 80 if one LUT per stage)"
write_bitstream -force entropy.bit
puts "ENTROPY BUILD DONE placer [lindex $dirs $tag]"

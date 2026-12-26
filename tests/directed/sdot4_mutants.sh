#!/usr/bin/env bash
# sdot4_mutants.sh — mutants of the int8 dot-product instructions (branch sdot4-sim only).
# Each mutant is one exact text edit of an RTL file; the directed test tests/directed/sdot4.S (Icarus, with the
# pipeline-trace check) and, for the decoder mutants, the decoder unit bench must fail. A mutant that
# passes is a survivor: a finding, to be reported, never to be "fixed" by weakening a test.
# Usage: [MUT_ONLY="name name"] tests/directed/sdot4_mutants.sh [log file]    (exit status 1 if a mutant survived or did not apply)
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
LOG="${1:-/dev/stdout}"
cd "$ROOT"
DSP=rtl/core/dsp_unit.v; CORE=rtl/core/brv32p_core.v; DEC=rtl/core/decoder.v
# name ~ file ~ old text ~ new text ~ benches (isa: tests/directed/sdot4.S on Icarus; dec: the decoder unit bench)
# The old text must occur exactly once; a mutant whose text does not match is reported, never skipped silently.
# equiv_update_ignores_flush: a finding, not a test gap. When a trap flushes MEM, the EX/MEM operand registers are cleared
# (brv32p_core.v, the flush_mem branch), so a committed but flushed sdot4 adds four products of zero: no program can see the
# difference (it would matter for acc.set, whose operand is the value; sdot4 has no such form). It is reported, not counted as
# a failure of the test, and not "killed" by weakening anything.
MUTANTS=(
  "u_form_signed~$DSP~wire        sd_u = f7_m[0];~wire        sd_u = 1'b0;~isa"
  "s_form_unsigned~$DSP~wire        sd_u = f7_m[0];~wire        sd_u = 1'b1;~isa"
  "b_unsigned~$DSP~sa0 * \$signed(b_m[7:0])  +~sa0 * \$signed({1'b0, b_m[7:0]})  +~isa"
  "lane3_dropped~$DSP~ + sa3 * \$signed(b_m[31:24]);~;~isa"
  "lane_swapped~$DSP~sa1 * \$signed(b_m[15:8])~sa1 * \$signed(b_m[23:16])~isa"
  "set_not_accumulate~$DSP~7'b1000001: acc_next = acc + p_lo_x; ~7'b1000001: acc_next = p_lo_x;       ~isa"
  "no_hold_acc_rd~$CORE~ || sd_ex || acc_wait)~ || acc_wait)~isa"
  "equiv_update_ignores_flush~$CORE~.update ((dsp_ex || sd_ex) && !mem_stall && !stall_ex && !flush_mem),~.update (((dsp_ex && !flush_mem) || sd_ex) && !mem_stall && !stall_ex),~isa"
  "update_while_held~$CORE~.update ((dsp_ex || sd_ex) && !mem_stall && !stall_ex && !flush_mem),~.update ((dsp_ex || sd_ex) && !stall_ex && !flush_mem),~isa"
  "f7_bit_wrong~$CORE~{6'b100000, raw_ex[25]}~{6'b100000, raw_ex[26]}~isa"
  "decoder_accepts_f7_2~$DEC~if (funct3 == 3'b000 && (funct7 == 7'b0000000 || funct7 == 7'b0000001) && rd_addr == 5'd0)~if (funct3 == 3'b000 && (funct7 == 7'b0000000 || funct7 == 7'b0000001 || funct7 == 7'b0000010) && rd_addr == 5'd0)~isa dec"
  "decoder_rd_free~$DEC~if (funct3 == 3'b000 && (funct7 == 7'b0000000 || funct7 == 7'b0000001) && rd_addr == 5'd0)~if (funct3 == 3'b000 && (funct7 == 7'b0000000 || funct7 == 7'b0000001))~isa dec"
  "decoder_f3_free~$DEC~if (funct3 == 3'b000 && (funct7 == 7'b0000000 || funct7 == 7'b0000001) && rd_addr == 5'd0)~if ((funct7 == 7'b0000000 || funct7 == 7'b0000001) && rd_addr == 5'd0)~isa dec"
)
say() { echo "$@" >> "$LOG"; }
say "# sdot4 mutants, $(date -u '+%Y-%m-%d %H:%M UTC'), base $(git rev-parse --short HEAD)"
bad=0
HAVE_COCOTB=0; python3 -c 'import cocotb, hypothesis' 2>/dev/null && HAVE_COCOTB=1
for m in "${MUTANTS[@]}"; do
  IFS='~' read -r name file old new benches <<< "$m"
  [ -n "${MUT_ONLY:-}" ] && [[ " $MUT_ONLY " != *" $name "* ]] && continue
  cp "$file" "$file.orig"
  if ! OLD="$old" NEW="$new" F="$file" python3 -c '
import os, sys
f = os.environ["F"]; s = open(f).read(); o = os.environ["OLD"]
if s.count(o) != 1: sys.exit(1)
open(f, "w").write(s.replace(o, os.environ["NEW"]))'; then say "$name: TEXT DID NOT MATCH ONCE"; mv "$file.orig" "$file"; bad=1; continue; fi
  res=""
  for b in $benches; do
    case "$b" in
      isa) if timeout 600 tests/isa/run_isa.sh directed/sdot4 > /tmp/sdot4_mut.out 2>&1; then res+=" isa:PASS"; elif grep -qi "syntax error\|: error\|unable to bind\|Unknown module" /tmp/sdot4_mut.out; then res+=" isa:BUILD-ERROR"; bad=1; else res+=" isa:FAIL"; fi ;;
      dec) if [ "$HAVE_COCOTB" = 0 ]; then res+=" decoder:not-run(no cocotb)"; elif (cd tests/units && timeout 900 python3 run_units.py decoder > /tmp/sdot4_mut_dec.out 2>&1); then res+=" decoder:PASS"; else res+=" decoder:FAIL"; fi ;;
    esac
  done
  mv "$file.orig" "$file"
  case "$res" in
    *FAIL*) say "$name:$res  => KILLED" ;;
    *) if [[ "$name" == equiv_* && "$res" != *BUILD-ERROR* ]]; then say "$name:$res  => SURVIVED (equivalent by analysis, see the comment in this script)"
       else say "$name:$res  => SURVIVED"; bad=1; fi ;;
  esac
done
exit $bad

#!/bin/bash
# riscv-formal checks for brv32p_core (RVFI, rtl/pkg/brv32p_rvfi.vh).
#
#   tests/formal/run_subset.sh              fast subset: the CI gate
#   tests/formal/run_subset.sh deep         the depths in checks.cfg (hours)
#   tests/formal/run_subset.sh <check>...   named checks, e.g. insn_add_ch0 reg_ch0 (CFG=deep: at the deep depths)
#   tests/formal/run_subset.sh list         print the check names and stop (CFG=deep: those of checks.cfg)
#
# Environment: REPO (default: this checkout), OUT (default: build/formal), OVERLAY (files copied over rtl/),
# JOBS (parallel sby runs, default 2), TIMEOUT (seconds per check, default 1800).
# IMEM_REGISTERED=1: model the instruction memory as a registered read (a core whose I-cache reads one cycle ahead).
# REAL_MULDIV=1: build without RISCV_FORMAL_ALTOPS, so the real multiplier and divider are in the core and the
#   instruction specs use the real arithmetic (for the insn_mul* and insn_div* checks; the divider then takes 33 cycles).
# SOLVER: the smtbmc solver on every sby engine line (boolector (default), yices, bitwuzla): written into the
#   generated checks.cfg as genchecks' "solver" option, so each check's .sby has "smtbmc <solver>" and its log shows it.
# METHOD: how each generated check is proved (brief 12): bmc (default: riscv-formal's own bounded check, mode bmc,
#   smtbmc $SOLVER); prove (mode prove: smtbmc k-induction with $SOLVER, the same depth as the induction length);
#   pdr (mode prove, engine abc pdr; the skip option is dropped, PDR has no depth; x constants become free inputs,
#   setundef -anyseq, as AIGER needs). The harness is not changed.
#   lemmas (pc_fwd, pc_bwd, causal, unique, reg): mode prove, smtbmc k-induction with $SOLVER at length LEMMA_K
#   (default 4; PCFWD_K is the older name), with proved assertions added at the end of the riscv-formal checker
#   (tests/formal/brv32p/<check>_check_lemma.vh; the checker's own text, assertion and assumptions unchanged) and,
#   for pc_fwd and reg, proved helper invariants in the core (pcfwd_props.vh, reg_props.vh). Other checks: bmc.
# Tools: yosys, sby and boolector (oss-cad-suite), python3.
# Which source fronts the core: native Yosys read_verilog -sv (no slang, no sv2v);
# the core is plain Verilog-2001 plus `include.
set -u
REPO=${REPO:-$(cd "$(dirname "$0")/../.." && pwd)}
OUT=${OUT:-$REPO/build/formal}
JOBS=${JOBS:-2}
TIMEOUT=${TIMEOUT:-1800}
RF=$REPO/third_party/riscv-formal
mode=${1:-fast}
RUN=$OUT/riscv-formal-run
rm -rf "$RUN"; mkdir -p "$RUN/cores/brv32p" "$RUN/src"
# Native Yosys cannot map `always @(posedge clk or negedge rst_n)` when the
# reset branch tests a synchronous flush as well (`if (!rst_n || flush)`). The
# formal copy of the RTL therefore uses a synchronous reset: reset is held for
# the first cycles of every trace, so the checks see the same behaviour. Line
# numbers are unchanged. The sources in rtl/ are not touched.
cp -r "$REPO/rtl" "$RUN/src/rtl"
[ -n "${OVERLAY:-}" ] && cp -r "$OVERLAY"/. "$RUN/src/rtl/"   # try a changed core: files copied over rtl/
find "$RUN/src/rtl" -name '*.v' -o -name '*.vh' | xargs sed -i 's/posedge clk or negedge rst_n/posedge clk/g'
ln -s "$RF/checks" "$RUN/checks"
# riscv-formal's instruction specs, plus our own for the A extension (it has none): tests/formal/insns_a,
# and the instruction list for "isa rv32imac" (rv32imc's list, the ten A specs and the 29 B-extension instructions of
# tests/formal/insns_b.txt, whose specs riscv-formal has; SC.W is not specified, see gen_a_insns.py)
mkdir -p "$RUN/insns"
for f in "$RF"/insns/*; do ln -s "$f" "$RUN/insns/$(basename "$f")"; done
cp "$REPO"/tests/formal/insns_a/insn_*.v "$RUN/insns/"
{ cat "$RF/insns/isa_rv32imc.txt"; echo; ls "$REPO"/tests/formal/insns_a/ | sed -n 's/^insn_\(.*\)\.v$/\1/p'; cat "$REPO/tests/formal/insns_b.txt"; } | sed '/^$/d' > "$RUN/insns/isa_rv32imac.txt"
rm -f "$RUN/insns/isa_rv32imac.v"
cd "$RUN/cores/brv32p"
if [ "$mode" = deep ] || [ "${CFG:-}" = deep ]; then cfg=checks; else cfg=fast; fi   # CFG=deep: named checks at the deep depths
# wrapper.sv lives in tests/, the RTL in the patched copy
sed -e "s|@repo@/tests|$REPO/tests|g" -e "s|@repo@|$RUN/src|g" "$REPO/tests/formal/brv32p/checks.cfg" > "$cfg.cfg"
[ -n "${SOLVER:-}" ] && sed -i "s/^isa rv32imac\$/isa rv32imac\nsolver $SOLVER/" "$cfg.cfg"   # sby engine: smtbmc $SOLVER
[ -n "${REAL_MULDIV:-}" ] && sed -i '/^`define RISCV_FORMAL_ALTOPS$/d' "$cfg.cfg"
[ -n "${IMEM_REGISTERED:-}" ] && sed -i 's/^`define BRV32P_IMEM_MODEL$/`define BRV32P_IMEM_MODEL\n`define BRV32P_IMEM_REGISTERED/' "$cfg.cfg"
if [ "$cfg" = fast ]; then   # the CI gate: modest depths
  python3 - "$cfg.cfg" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
s = re.sub(r"\[depth\].*?\n\n", """[depth]
insn            12
reg       10    14
pc_fwd    10    14
pc_bwd    10    14
liveness  1  10 28
unique    1  10 14
causal    10    14

""", s, flags=re.S)
s = s.replace("`define BRV32P_MAXWAIT 3", "`define BRV32P_MAXWAIT 1")   # CI: memory never stalls the core twice in a row
open(p, "w").write(s)
PY
fi
python3 "$RF/checks/genchecks.py" "$cfg" > genchecks.log 2>&1 || { cat genchecks.log; exit 2; }
case "${METHOD:-bmc}" in   # unbounded engines on the unchanged harness (only the [options]/[engines] lines change)
  bmc) ;;
  prove) sed -i 's/^mode bmc$/mode prove/' "$cfg"/*.sby ;;
  # the AIGER model refuses x constants (smtbmc reads them as free values): the memories and cells are mapped
  # first (memory_map -formal, techmap: these make x bits of their own), then setundef -anyseq makes every x bit a
  # free input in every cycle, which only adds behaviours, so a PDR proof still covers the riscv-formal model
  pdr) sed -i -e 's/^mode bmc$/mode prove/' -e '/^skip [0-9]*$/d' -e 's/^smtbmc .*$/abc pdr/' \
         -e 's/^chformal -early$/chformal -early\nmemory_map -formal\ntechmap\nopt -fast\nsetundef -anyseq/' "$cfg"/*.sby ;;
  lemmas)
    # brief 12 (pc_fwd) and brief 18 (pc_bwd, causal, unique, reg): for each such check, the riscv-formal checker
    # with its lemma file (tests/formal/brv32p/<check>_check_lemma.vh, the check name without "_") inserted before
    # its last endmodule; the upstream text is otherwise identical. Checks without a lemma file keep riscv-formal's bmc.
    # LEMMA_MODE=cover: the same model in sby mode cover at the check's own depth (the lemma files' non-vacuity covers).
    # Controls (brief 12/18): LEMMA_JOIN=none leaves the checker's ghost wires unjoined, LEMMA_JOIN=wrong joins them to
    # another signal; LEMMA_CHECKER=plain uses riscv-formal's checker without the lemma file.
    for f in "$cfg"/*.sby; do
      c=$(basename "$f" .sby); c=${c%_ch*}
      case "$c" in pc_fwd|pc_bwd|causal|unique|reg) ;; *) continue ;; esac
      inc="$REPO/tests/formal/brv32p/${c//_/}_check_lemma.vh"
      [ -e "$inc" ] || continue
      mkdir -p "$PWD/$cfg/lemma_$c"; lem=$PWD/$cfg/lemma_$c/rvfi_${c}_check.sv   # same name: <check>_ch0.sv includes it
      if [ "${LEMMA_CHECKER:-}" = plain ]; then cp "$RF/checks/rvfi_${c}_check.sv" "$lem"; else
      awk -v inc="$inc" '{ l[NR] = $0 } /^endmodule/ { last = NR }
        END { for (i = 1; i <= NR; i++) { if (i == last) while ((getline x < inc) > 0) print x; print l[i] } }' \
        "$RF/checks/rvfi_${c}_check.sv" > "$lem"; fi
      case "$c" in   # the Yosys connect lines that join the checker's ghost wires, and the core's lemma define
        pc_fwd) def=BRV32P_PCFWD_PROPS
                join='connect -set checker_inst.pf_core_g_npc wrapper.uut.pf_g_npc\nconnect -set checker_inst.pf_core_g_v wrapper.uut.pf_g_v'
                wrong='connect -set checker_inst.pf_core_g_npc wrapper.uut.pc_if\nconnect -set checker_inst.pf_core_g_v wrapper.uut.pf_g_v' ;;
        reg)    def="BRV32P_REG_PROPS -DBRV32P_PCFWD_PROPS"   # the reg lemmas build on the proved pc_fwd invariants
                rf='connect -set wrapper.uut.rg_r checker_inst.register_index\nconnect -set wrapper.uut.u_regfile.rg_r_rf checker_inst.register_index\nconnect -set wrapper.uut.u_regfile.rg_gv_rf wrapper.uut.rg_gv'
                join="connect -set checker_inst.pf_cyc cycle_reg\\n$rf\\nconnect -set checker_inst.pf_core_gv wrapper.uut.rg_gv"
                wrong="connect -set checker_inst.pf_cyc cycle_reg\\n$rf\\nconnect -set checker_inst.pf_core_gv wrapper.uut.rv_rs1d" ;;
        *)      def=
                join='connect -set checker_inst.pf_cyc cycle_reg'
                wrong='connect -set checker_inst.pf_cyc checker_inst.insn_order[7:0]' ;;
      esac
      case "${LEMMA_JOIN:-}" in none) join= ;; wrong) join=$wrong ;; esac
      if [ "${LEMMA_CHECKER:-}" = plain ]; then   # riscv-formal's checker has none of the lemma files' wires
        case "$c" in reg) join=$rf ;; *) join= ;; esac
      fi
      if [ "${LEMMA_MODE:-prove}" = cover ]; then
        sed -i -e 's/^mode bmc$/mode cover/' -e '/^skip [0-9]*$/d' -e '/^expect /d' "$f"
      else
        sed -i -e 's/^mode bmc$/mode prove/' -e "s/^depth [0-9]*$/depth ${LEMMA_K:-${PCFWD_K:-4}}/" -e '/^skip [0-9]*$/d' "$f"
      fi
      sed -i -e "s|^\(verilog_defaults -add .*\)$|\1 -I$REPO/tests/formal/brv32p${def:+ -D$def}|" \
        -e "s|^.*/checks/rvfi_${c}_check.sv$|$lem|" "$f"
      [ -n "$join" ] && sed -i "s/^chformal -early$/chformal -early\n$join/" "$f"
    done ;;
  *) echo "unknown METHOD ${METHOD}"; exit 2 ;;
esac
case "$mode" in
  fast|deep) names=$(ls "$cfg" | grep '\.sby$' | sed 's/\.sby$//') ;;
  list) ls "$cfg" | grep '\.sby$' | sed 's/\.sby$//'; exit 0 ;;   # the check names at these depths, one per line
  *) names="$*" ;;
esac
printf '%s\n' $names | xargs -P "$JOBS" -I{} sh -c "timeout $TIMEOUT sby -f $cfg/{}.sby >/dev/null 2>&1; true"
# the result of each check is the last line of its sby log: DONE (PASS|FAIL|UNKNOWN|ERROR, rc=...)
for n in $names; do
  echo "$n $(tail -1 "$cfg/$n/logfile.txt" 2>/dev/null | sed -n 's/.*DONE (\([A-Z]*\).*/\1/p' | grep . || echo MISSING)"
done > results.txt
# results_detail.tsv: check, depth (the sby file's), result, wall seconds (sby's own count; empty when the
# check was stopped by TIMEOUT), and sby's last summary line (the failed assertion and step, if any)
for n in $names; do
  l=$cfg/$n/logfile.txt
  dep=$(sed -n 's/^depth *//p' "$cfg/$n.sby" | head -1)
  # an unbounded method (METHOD prove, pdr, lemmas): the depth column says so, with the engine and the induction length
  if grep -q '^mode prove$' "$cfg/$n.sby"; then
    eng=$(sed -n '/^\[engines\]/{n;p}' "$cfg/$n.sby")
    case "$eng" in abc*) dep="unbounded ($eng)" ;; *) dep="unbounded ($eng k-induction, length $dep$(grep -q '/lemma_' "$cfg/$n.sby" && echo ', proved helper invariants'))" ;; esac
  fi
  printf '%s\t%s\t%s\t%s\t%s\n' "$n" "$dep" \
    "$(tail -1 "$l" 2>/dev/null | sed -n 's/.*DONE (\([A-Z]*\).*/\1/p' | grep . || echo TIMEOUT)" \
    "$(sed -n 's/.*Elapsed clock time.*(\([0-9]*\))$/\1/p' "$l" 2>/dev/null | tail -1)" \
    "$(grep -E 'summary: +(engine_0 \(|failed assertion|counterexample|reached)' "$l" 2>/dev/null | tail -1 | sed 's/.*summary: *//')"
done > results_detail.tsv
pass=$(grep -c ' PASS$' results.txt); total=$(wc -l < results.txt)
echo "riscv-formal ${mode}: $pass/$total checks pass (results: $PWD/results.txt)"
grep -v ' PASS$' results.txt
[ "$pass" = "$total" ]

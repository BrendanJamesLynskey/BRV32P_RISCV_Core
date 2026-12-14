# Formal verification of BRV32P: riscv-formal, SVA and sby

This walkthrough is stage V1 of the verification track. It teaches formal verification on the real core: what the
RISC-V Formal Interface (RVFI) is, what each riscv-formal check proves and does not prove, bounded model checking
(BMC) against induction, and how to read a counterexample. It ends with three exercises. The course parts to read
alongside it are Part 5 (SVA and formal) and Part 1.4 (the evidence ladder).

Everything runs locally with the open-source tools (`yosys`, `sby`, `boolector`, `yices`, `abc`):

```bash
tests/formal/run_subset.sh            # riscv-formal, fast subset (the CI gate)
tests/formal/run_subset.sh deep       # riscv-formal at the depths in tests/formal/brv32p/checks.cfg (hours)
tests/formal/run_subset.sh insn_add_ch0 reg_ch0    # named checks, at the fast depths
tests/formal/run_sva.sh               # AXI fabric and D-cache proofs (named: axi_fabric dcache_flat icache_flat muldiv_div mul_select ...)
tests/formal/cache_mutants.sh         # six seeded cache faults, each must fail the cache proofs (frame: three for the frame lemma)
tests/formal/mul_mutants.sh           # five seeded multiply faults, each must fail the 32-bit multiply proof of its operation
tests/formal/mul_select_exhaustive.sh # the multiply's half select for every input at 12 and 16 bits (Verilator)
REAL_MULDIV=1 tests/formal/run_subset.sh insn_mul_ch0   # a core check with the real multiplier (did not finish in 2 h)
gh workflow run formal-full.yml --ref main              # riscv-formal at the full depths, in shards on GitHub (by hand)
                                                        # each shard uploads its sby logs (artifact sbylogs-<shard>), also after a timeout
CFG=deep tests/formal/run_subset.sh insn_add_ch0        # a named check at the full depths of checks.cfg
```

## 1. Which front end reads the core

Native Yosys (`read_verilog -sv`) reads the core. The RTL is plain Verilog-2001 plus `` `include ``, so neither
the slang plugin nor `sv2v` is needed. riscv-formal's own checks and the wrapper are SystemVerilog and are read
natively too.

One construct native Yosys cannot map: `always @(posedge clk or negedge rst_n)` where the reset branch also tests a
synchronous flush (`if (!rst_n || flush) ...`). The scripts therefore make a copy of `rtl/` with
`posedge clk or negedge rst_n` rewritten to `posedge clk` (a synchronous reset) and prove that copy. Reset is held
for the first cycle of every trace, so the two behave the same from reset on. The sources in `rtl/` are not
touched. This is a difference between what is proved and what is synthesised, and it is stated here for that reason.

## 2. What RVFI is

RVFI is one retire record per instruction, on a set of `rvfi_*` ports: the instruction word, its pc and next pc, the
source registers and the values read, the destination register and the value written, the memory access (address,
byte masks, data), a `trap` flag, an `intr` flag, and a strictly increasing order number. riscv-formal's checks
are written only against these ports, so one set of checks serves any core that provides them.

BRV32P provides them in `rtl/pkg/brv32p_rvfi.vh`, included at the end of `brv32p_core.v` under
`` `ifdef RISCV_FORMAL ``. Conventions on this core:

- Only committed instructions retire. Nothing flushed by a mispredict, a trap or an interrupt produces a record.
- An instruction that traps (ECALL, EBREAK, illegal, misaligned load or store) retires with `rvfi_trap = 1`, no
  register or memory effect, and `rvfi_pc_wdata = mtvec`. (The core's own `retire_*` trace does not count it.)
- An interrupt is taken at the instruction in EX. The first instruction of the handler carries `rvfi_intr = 1`.
- `rvfi_order` increases by one per record.
- A 16-bit instruction is reported with its 16-bit encoding (upper half zero) and `pc_wdata = pc + 2`.
- Memory fields describe the access at retirement, not at the bus. The core's `dmem_rdata` arrives already
  aligned and extended by the D-cache, so `rvfi_mem_rdata` carries its low bytes in the access's byte lanes.
- A source register is reported only if the instruction reads it (decoded from its 32-bit form), with the value the
  instruction used. For a division that is the value the divider captured in its first cycle: while a division
  waits in EX the forwarding sources move on, so the value at the end of EX is not the one it used.

The RVFI code does not reach synthesis. Check: preprocess `rtl/` with and without the change
(`iverilog -E`) and diff the output with blank lines removed. The only differences are the two real fixes
listed in the README (the AXI fabric flags and the loop-start line) and a `localparam` of the same value for the
divider's last step.

## 3. The configuration, and what it leaves out

riscv-formal proves the ISA checks on the core's own memory interface, so the I-cache, the D-cache and the AXI
fabric are not in these proofs; they are covered in section 6. Every input (`imem_rdata`, `imem_ready`,
`dmem_rdata`, `dmem_ready`, `ext_irq`, `timer_irq`) is free, subject to these assumptions
(`tests/formal/brv32p/wrapper.sv`):

1. When a load completes, `dmem_rdata` is aligned to bit 0 and extended for the width and sign of the access,
   which is what the D-cache delivers.
2. For `pc_fwd`, `pc_bwd`, `reg`, `causal`, `unique` and `liveness`: the instruction memory returns the same word
   for the same address (eight words of arbitrary contents, aliased over the address space). Without it these
   checks span several instructions and "find" a pc that holds two different instructions in turn.
3. For `liveness` only: the memory system holds the core for fewer than `MAXWAIT` consecutive cycles. The wrapper
   counts the cycles in which a fetch or a data access is not ready (`mwait`) and assumes the count never reaches
   `MAXWAIT`, so at most 2 such cycles come in a row in the full run (`MAXWAIT` 3) and none in the CI subset
   (`MAXWAIT` 1). Each port alone is not enough: the two ready signals could alternate and never coincide. This is
   an assumption about the caches, and the liveness result holds only under it.

The multiplier and divider are replaced by cheap stand-ins in formal builds (`RISCV_FORMAL_ALTOPS`, the trick
riscv-formal's own specs use): the product is `(a + b) ^ K`, and the divider takes two cycles, not 33. These
checks cover operand selection, control, hazards and write-back of the M extension, not the product or quotient.
The real units are covered separately (section 6a): the divider by an unbounded proof at unit level (8 Dec 2026),
the multiply by a 32-bit proof of the core's own multiply lines for all four operations (9 Dec 2026). Together with the
stand-in core checks this is an argument that the real units are covered, not one proof; section 6a states it. The
arithmetic is also covered by the ISA tests in lockstep with Spike and by the ML-KEM runs.

The custom instructions have no riscv-formal spec. They retire through the same RVFI port, so the generic checks
(`reg`, `pc_fwd`, `pc_bwd`, `causal`, `unique`) cover them. An instruction-specific check is written for one of
them as exercise 1 (`sadd`); the rest are out of scope for V1.

## 4. The checks, and what each proves

| Check | Claim | Does not prove |
|---|---|---|
| `insn_<name>`, one per RV32I, M and C instruction | whenever the core retires that instruction, its register write, next pc, memory access and trap flag are what the ISA says, given the operand values the core reports | that the operand values are right (that is `reg`); the product or quotient (altops) |
| `reg` | the value reported for a source register is the last value written to it, through forwarding and the register file | |
| `pc_fwd`, `pc_bwd` | the next instruction retires at the pc the previous one reported as its next pc, and the other way round; skipped across an interrupt | that the reported next pc is the ISA's (that is the instruction check) |
| `causal` | an instruction's result never depends on a younger instruction | |
| `unique` | every `rvfi_order` number appears once | |
| `liveness` | under the stall bound and for any interrupts, an instruction that retires is followed by the next within the depth | progress beyond the depth, or without the assumption |

Not run in V1: `csrw` and the `csrc_*` checks (they need per-CSR RVFI ports: a follow-up); the `imem` and `dmem`
checks (they need a model of the bus the core drives; the D-cache proof of section 6 covers the cache side).

## 5. Bounded model checking and induction

`sby` in `bmc` mode asks: is there an input sequence of at most N cycles from reset that breaks the assertion? If
none, the property holds for N cycles and says nothing about N+1. Each check has a depth chosen from the pipeline:
five stages, plus fetch, plus the stalls the assumptions allow.

- `insn`: the check fires at one chosen cycle, so the depth must exceed the pipeline latency. The CI subset uses
  12, the full run 20. Below the latency the assertion is never reached and the proof is vacuous.
- `reg`, `pc_fwd`, `pc_bwd`, `causal`, `unique`: they relate two records, so the depth is a retirement plus the next
  one plus stalls: 14 in CI, 25 to 30 in the full run.
- `liveness`: "the next instruction retires within the depth". A divide takes three cycles, an interrupt flushes and
  refetches, and each stall adds to it, so the horizon is long: 28 in CI (with MAXWAIT 1), and in the full run
  (MAXWAIT 3) the check at step 41 for a trigger at step 10, from the worst case derived below. The first attempts
  at 14, 20 and 24 failed: not a core bug, a horizon that was too short. A trace at 20 shows an interrupt flushing a
  division in EX and the handler's own division starting after it.

### 5a. The liveness horizon, from the pipeline's worst case (9 Dec 2026)

The owner's decision of 9 Dec 2026: the horizon is the longest time the pipeline can take between two retirements,
worked out from the RTL, and nothing else; the RTL and `MAXWAIT` stay as they are. riscv-formal's `liveness` check
picks an instruction whose record appears at the trigger step (10) and asserts that the next record has appeared by
the check step. A record appears the cycle after an instruction leaves MEM (`brv32p_rvfi.vh`), and a trapping
instruction leaves a record too, so the question is: after one instruction leaves MEM, how long until the next one
does?

**What one pipeline step costs.** Every stage moves together: a fetch that is not ready, a data access that is not
ready, an AMO's read phase and the first MEM cycle of `mqmul2` all stall the whole pipeline (`mem_stall`), and the
divider holds IF, ID and EX while it is busy. The wrapper allows at most 2 not-ready cycles in a row, and a not-ready
cycle is possible whenever the core is fetching (`imem_rd`, low only in the `fetch_wait` cycle after a redirect) or
MEM holds a load or store. So each step of the pipeline takes at most **s = 3 cycles** (2 stalls, then the cycle
it moves), and the `fetch_wait` cycle with nothing in MEM takes exactly 1.

**Each cause, from the RTL** (`brv32p_core.v`, `hazard_unit.v`, `muldiv.v`, `mq_unit.v`, `csr.v`):

| Cause | What it costs | Where it can fall in the window |
|---|---|---|
| Fetch waits | up to 2 cycles before every step, the whole pipeline stalled | every step except a `fetch_wait` cycle with MEM empty |
| Redirect (mispredict, MRET, FENCE.I, from EX) | ID and EX flushed; the target is fetched in the `fetch_wait` cycle, then IF | once, by the instruction that triggers: it leaves MEM one step after its redirect, in that `fetch_wait` cycle |
| Straddle (a 32-bit instruction at pc[1] = 1) | one more fetch step, a bubble to ID | the redirect target; not the handler, because `mtvec` is written with bits 1:0 cleared (direct mode only) |
| Divide (`RISCV_FORMAL_ALTOPS` stand-in, `DIV_LAST` = 2) | 3 cycles busy in EX (the start cycle and two counts); the count runs through stalls, so stalls overlap it | in the instruction an interrupt then flushes (the work is lost), or in the handler's first instruction |
| Interrupt | flushes the instruction in EX; the handler at `mtvec` starts with a `fetch_wait` cycle and goes through all five stages | at most once per window: taking it clears `mstatus.MIE`, and nothing older is left to flush the handler |
| AMO read-modify-write | one more MEM step: the read phase stalls the pipeline until the read completes, a cycle that is not a not-ready cycle, so 2 more not-ready cycles can come after it (3 cycles) | the handler's first instruction (the flushed one never reaches MEM) |
| `mqmul2` first MEM cycle | 1 cycle (at most 1 more than a normal MEM step) | as the AMO, but smaller, so it never sets the worst case |
| D-cache miss | a not-ready data access: counted in the 2 not-ready cycles per step (the wrapper's count covers both ports) | any step with a load or store in MEM |
| Load-use, multiply-use, CSR-use, accumulator-use hazards | a bubble behind an older instruction | none: after the redirect and after the interrupt nothing older is in the pipeline |
| Exception in MEM | its own record (`rvfi_trap`) ends the window | never lengthens it; and trap entry clears MIE, so an exception as the trigger allows no interrupt after it |

**What can stack in one window, and what cannot.** Only two refetches fit in one window: the trigger's own redirect,
and one interrupt. A second interrupt cannot follow (MIE is 0 in the handler until an MRET, and an MRET retires).
Nothing can flush the handler's first instruction. A division and an AMO cannot be the same instruction, so the
handler's first instruction adds one of them (3 cycles either way at s = 3). An exception or an interrupt at the
trigger refetches only once, so it is shorter than the case below.

**The worst case, cycle by cycle**, counting from the trigger's record (step 10):

| Cycles | What happens |
|---|---|
| (before) | the trigger, a mispredicted branch in EX, redirects fetch; it leaves MEM in the `fetch_wait` cycle, which cannot stall |
| 10 to 12 | the target, a 32-bit instruction at pc[1] = 1, straddles: first half (s) |
| 13 to 15 | second half: the instruction enters ID (s) |
| 16 to 18 | it enters EX (s) |
| 19 to 21 | it is a division: 3 cycles busy |
| 22 to 24 | an interrupt is taken at its next step, flushing it (s) |
| 25 | the handler's `fetch_wait` cycle (1, cannot stall) |
| 26 to 34 | the handler's first instruction (aligned, no straddle) to ID, EX and MEM (3s) |
| 35 to 37 | it is an AMO: the read phase (s) |
| 38 to 40 | the write phase; it leaves MEM at the end of step 40 (s) |
| 41 | its record appears |

So the bound is 4s + 3 + 1 + 5s = 9s + 4 = **31 cycles** with s = 3, and the check step is 10 + 31 = **41**
(`tests/formal/brv32p/checks.cfg`: `liveness 1 10 41`), with no margin added, because the count is exact: a horizon
one cycle shorter is broken by this very path. In general the count is 9 x MAXWAIT + 4 for the stand-in divider;
with the CI subset's MAXWAIT 1 it is 13, inside the subset's 18-cycle horizon. (The real divider is 33 cycles, not
3; it is not in the riscv-formal build, section 3.)

**Against brief 07's failing trace** (`tests/formal/logs/formal_full_traces/liveness_ch0/`, check at step 40): it is
this path, step for step. The trigger is a taken `c.beqz` at `0x10` (mispredicted, to `0xd2`); the instruction at
`0xd2` straddles (its halves are in the words at `0xd0` and `0xd4`) and is a division, `div` (encoding `0x03634233`),
busy at steps 19 to 21; the interrupt is taken at the end of step 24 and flushes it; the handler at `mtvec` `0x18`
is `amoand.w` (`0x6033242f`), fetched at step 25 with every step stalled twice, in its read phase at steps 35 to 37
and stalled in its write phase at steps 38 to 40. (Brief 07's reading named the flushed instruction `amoand.w`; the
trace shows the division at `0xd2` flushed and the `amoand.w` as the handler's first instruction.) Its record would
appear at step 41, one cycle after the old check step, which is why the check at 40 failed and why 41 is the bound.

**Result.** `liveness` with the check at step 41 (sby depth 42), `MAXWAIT` 3: **pass**, 204 s, GitHub run
48372914415 (9 Dec 2026, `formal-full.yml`, shard `liveness` alone). With the failure at 40 this shows the bound is
tight in both directions: 30 cycles is too few, 31 is enough. The depth-60 diagnostic of brief 07 is superseded.

`sby` in `prove` mode adds k-induction: assume the property holds for k consecutive cycles from any state, show it
holds at the next. If that succeeds the property holds for all time. The catch is "from any state": the checker may
begin in a state the design never reaches, and fail. The fix is a lemma (an assertion that says why the state is
unreachable); `abc pdr` finds such lemmas itself. The AXI fabric proof uses `abc pdr` and is unbounded. The cache
proofs defeated both on their own (their arrays: `abc pdr` on the I-cache had not finished after 7 minutes, and the
D-cache BMC slowed to minutes per step), so since 8 Dec 2026 they carry hand-written lemmas, and k-induction with
them proves both caches unbounded (section 6).

### 5b. `pc_fwd` proved unbounded (11 Dec 2026)

`pc_fwd` at its `checks.cfg` depth of 30 did not finish as a bounded check with three solvers (section 7: boolector,
yices and bitwuzla, 5 h 35 min on GitHub and 14 h locally, each stuck in the single query of the assertion at step
30). On the owner's decision of 11 Dec 2026 an unbounded method was tried instead, with the depth and the criterion
unchanged: a method counts only if what it proves implies the `pc_fwd` check at depth 30.

**The unchanged harness with unbounded engines first** (`run_subset.sh` `METHOD=pdr` and `METHOD=prove`, which change
only the generated `.sby` file's mode and engine lines; `formal-full.yml` input `method_overrides`), on GitHub with a
3-hour cap each (section 7). Why plain k-induction cannot help here: riscv-formal's testbench counts cycles and the checker asserts only
at cycle 30, so an induction step longer than 30 cycles is trivially true (no path without a reset can end at cycle 30
after more than 30 steps) and a shorter one starts from an arbitrary core state, where nothing stops a wrong pc. Either
way `prove` mode is left with its base case, which is the same step-30 query as the bounded check.

**What closed it** (`METHOD=lemmas`): the same riscv-formal harness, `mode prove`, smtbmc k-induction with Yices at
induction length 4, plus helper invariants that are themselves asserted and proved with it. Nothing is assumed beyond
the harness's own assumptions. The invariants (`tests/formal/brv32p/pcfwd_props.vh`, included at the end of
`brv32p_core.v` under `BRV32P_PCFWD_PROPS`, never defined in a build) follow the chain of pcs through the pipeline:

| Group | Lemmas | What they say |
|---|---|---|
| P | `pf_p` | the `pc_fwd` property on every pair of consecutive records, every cycle: a record not after an interrupt starts at the next pc the record before announced (a ghost register keeps that value) |
| oldest | `pf_old_mem`, `pf_old_ex`, `pf_old_id`, `pf_old_if` | the oldest instruction in flight (MEM, else EX, else ID, else the fetch pc) starts at that announced pc, unless an interrupt was taken since |
| resolved | `pf_mem_ex`, `pf_mem_id`, `pf_mem_if` | the next valid instruction behind the one in MEM starts at MEM's resolved next pc |
| predicted | `pf_ex_id`, `pf_ex_if`, `pf_id_if` | behind an instruction in EX or ID, the next starts at its predicted next pc (a wrong prediction is found in EX and flushes the rest in the same cycle) |
| bubbles | `pf_fw`, `pf_id0`, `pf_ex0`, `pf_busy` | the cycle after a redirect holds only bubbles; a bubble in ID is a NOP with no prediction, one in EX has no MRET, jump, branch or prediction; the divider is busy only for a multiply/divide in EX |
| decode | `pf_dc_id`, `pf_dc_ex`, `pf_jalr` | the stored encoding of ID and EX decodes again (a second compressed decoder and decoder in the proof) to that stage's expanded instruction, control bits and immediate; a JALR adds rs1 and the immediate |
| target checks | `pf_pcimm`, `pf_jd0`, `pf_jd1` | the target comparisons prepared in ID (`doc/fmax_study.md`) match the EX registers they were made from |
| alignment | `pf_inc`, `pf_al`, `pf_al_mem`, `pf_al_pid`, `pf_al_pex`, `pf_al_imm`, `pf_al_upd`, BTB (`pcfwd_bp_props.vh` in `branch_predictor.v`) | lengths are 2 or 4; pcs, `mepc`, `mtvec`, the loop start, predicted targets, branch immediates and every BTB target are 16-bit aligned |

One lemma sits in the checker: once it holds the next pc of record `insn_order - 1` and record `insn_order` has not
gone by, that value equals the core's ghost (`pf_link`, `tests/formal/brv32p/pcfwd_check_lemma.vh`). `run_subset.sh`
appends it before the last `endmodule` of a copy of riscv-formal's `rvfi_pc_fwd_check.sv`, so the checker's own text,
its assertion and its two assumptions are unchanged; Yosys `connect` joins its two wires to the core's ghost after
flattening.

**Why the proof implies the check at depth 30.** (1) The model is riscv-formal's own: its testbench, the wrapper,
the core and the `pc_fwd` checker, with the same assumptions (the testbench's reset in the first cycle, the wrapper's
two load-extension assumptions, the checker's two at the check cycle; the instruction-memory model is the same
`BRV32P_IMEM_MODEL` with the registered read). The added logic only observes: ghost registers, decoders fed from
stored encodings, wires; it drives nothing in the core, and it feeds only assertions. (2) `sby` `prove` passes when the
base case holds from reset for the induction length and the induction step holds from any state that satisfies every
assertion for that many cycles; together they show every assertion holds in every state reachable from reset, with no
bound. (3) The checker's own assertion is one of them, and the state at cycle 30 of any trace from reset is reachable,
so the assertion holds at step 30 for every input sequence, which is exactly what the bounded check at depth 30 asks.
The cycle counter needs no lemma: the checker's assertion follows from `pf_link` and `P` in any state, whatever the
counter holds. One detail of `sby` matters here: smtbmc's induction step never includes the initial (reset) state, so
the base case must reach past the reset cycle. At induction length 4 the base case checks steps 0 to 3 and the
induction step succeeds with one antecedent step, so every step from 2 on is covered by induction and steps 0 to 3 by
the base case. A run at length 1 also reports PASS, but its base case is step 0 alone and step 1 (the first state after
reset) is covered by neither, so length 4 is the result claimed.

**Controls** (each must fail, and does: `tests/formal/logs/pcfwd_unbounded_2026-12-11.txt`): the checker's wires
joined to a wrong signal (the fetch pc) or left unjoined: `pf_link` fails the induction step; the checker without
`pf_link`: its own assertion (`rvfi_pc_fwd_check.sv` line 41) fails the induction step. **Seeded faults**
(`tests/formal/pcfwd_mutants.sh`, `tests/formal/logs/pcfwd_mutants.txt`): five wrong next pcs, each must stop the
proof passing and fail riscv-formal's own bounded `pc_fwd` check (section 7).

### 5c. `pc_bwd`, `causal` and `unique` proved unbounded (14 Dec 2026)

On the owner's direction of 14 Dec 2026 the method of section 5b was applied to the other riscv-formal checks that
relate records to one another, with the depths and the criteria unchanged (they already pass at their `checks.cfg`
depths; an unbounded proof strengthens that evidence). Same rules: riscv-formal's own harness, the checker's text,
assertion and assumptions unchanged, k-induction (smtbmc, Yices, induction length 4), and every added line an
assertion that is proved with the rest, never an assumption.

**What these three checks see of the core.** On a core that retires one instruction per cycle (`NRET` 1), each of
them is a statement about the order numbers alone:

- `pc_bwd` remembers the pc of record `insn_order + 1` and compares it, at the check cycle, with the next pc of record
  `insn_order`. Its assertion can only be reached if record `insn_order + 1` has gone by before record `insn_order`,
  so on this core it checks that the numbers never go backwards; the pcs themselves are `pc_fwd`'s subject.
- `causal` flags a record younger than `insn_order` that reads the register record `insn_order` writes, and asserts
  at the check cycle that none was seen; again reachable only if a younger record retires first.
- `unique` asserts that no record other than the one at the trigger cycle carries `insn_order`.

The order number is `rvfi_order`, a 64-bit counter in `rtl/pkg/brv32p_rvfi.vh` that adds one per record. The one
thing an unbounded proof must rule out is the counter wrapping: after 2^64 records the numbers do repeat. They cannot
repeat before the check, because riscv-formal's testbench has an 8-bit cycle counter (`cycle_reg`, stuck at 255) and
asserts only at cycle 30 (`unique`'s trigger is cycle 10).

**The lemmas** (one file per check, appended before the last `endmodule` of a copy of riscv-formal's checker, as
for `pc_fwd`): `tests/formal/brv32p/pcbwd_check_lemma.vh`, `causal_check_lemma.vh`, `unique_check_lemma.vh`. Each
has one wire, `pf_cyc`, joined by Yosys `connect` to the testbench's `cycle_reg` after flattening; no core lemma is
needed.

| Check | Lemma | What it says |
|---|---|---|
| all three | `pb_cyc`, `cs_cyc`, `uq_cyc` | after the first cycle and until the cycle counter stops at 255, fewer records have gone by than cycles (`rvfi_order < cycle_reg`), so the counter cannot have wrapped |
| `pc_bwd` | `pb_link` | once record `insn_order + 1` has been seen (`expect_pc_valid`), the counter is past it (`insn_order + 1 < rvfi_order`) |
| `causal` | `cs_link` | once a younger record has been seen (`found_non_causal`), the counter is past `insn_order` |
| `unique` | `uq_found`, `uq_trig` | once a record numbered `insn_order` has been seen outside the trigger cycle, the counter is past it; after the trigger cycle (where the checker assumes record `insn_order`), the counter is past `insn_order` and no other such record has been seen |

With them, the checker's assumptions at the check cycle (a record there, numbered `insn_order`) contradict the
state that would break its assertion, in any state the lemmas allow. The guard on the first cycle uses Yosys's
`$initstate`, so the induction step (which never contains the initial state) assumes the counter lemma in every
step, and the base case covers steps 0 to 3.

**Why each proof implies its check at depth 30.** As in section 5b: the model is riscv-formal's own testbench,
wrapper, core and checker, and the assumption set in the solver's input is the same six as the bounded check's (the
testbench's reset in the first cycle, the wrapper's two load-extension assumptions, the checker's two, and Yosys's
`formalff` one; compared in each run's `design_smt2.smt2`). The added lines are assertions and one wire joined to an
existing counter; they drive nothing. A `prove` pass means every assertion holds in every state reachable from reset;
the checker's assertion is one of them and the check cycle of every trace is reachable, so it holds at cycle 30 for
every input sequence, which is what the bounded check asks.

**Controls** (each must fail; `tests/formal/lemma_mutants.sh`, log `tests/formal/logs/lemma_mutants.txt`):
`pf_cyc` left unjoined, `pf_cyc` joined to a wrong signal (the low byte of `insn_order`), and riscv-formal's checker
without the lemma file. **Non-vacuity**: a cover at the check cycle with the checker's assumptions met, in `sby`
mode cover at the `checks.cfg` depth. **Seeded faults**: these checks see the core only through `rvfi_order`, so the
faults are in its counter (a trap's record makes the number go back by one; an MRET's record restarts it at 0;
for `unique` also a trap's record that does not advance it); each must stop the proof passing and fail
riscv-formal's own bounded check. Results in section 7.

### 5d. `reg` proved unbounded (14 Dec 2026)

`reg` takes the longest of the riscv-formal checks at full depth (2 h 50 min at 25). Its checker keeps a shadow of
one register (`register_index`, chosen by the solver) from the records numbered below `insn_order`, and asserts at
the check cycle that record `insn_order` reports that value for any source register with that number. Unlike the
three above it is about the core's datapath: the register file, the forwarding paths and the divider's operand copy.

**The lemmas.** The register is the checker's own `register_index`, joined into the core and the register file by
Yosys `connect` (`rg_r`), so every lemma is about that one register and holds for all 32 because the solver may
pick any. `tests/formal/brv32p/reg_props.vh` (included at the end of `brv32p_core.v` under `BRV32P_REG_PROPS`),
`reg_rf_props.vh` (at the end of `regfile.v`, same define) and `reg_check_lemma.vh` (in the checker), all assertions;
the proved `pc_fwd` invariants of section 5b (`pcfwd_props.vh`) are included and proved again with them, for the
facts they give about bubbles, stage decode and the divider.

| Group | Lemmas | What they say |
|---|---|---|
| ghost | `rg_gv` (register), `rg_z` | the value the records have written to the register (0 from reset, as the register file); 0 for `x0` |
| register file | `rg_rf` | the register file holds that value (`regfile.v`) |
| WB | `rg_vwb`, `rg_wb` | `valid_wb` is a record without a trap; an instruction that retired while WB is held still forwards the value it wrote |
| record | `rg_rec1`, `rg_rec2` | a record's source values are the register's value before it |
| MEM | `rg_mem1`, `rg_mem2` | the operands MEM carries are the value after the instruction in WB |
| EX | `rg_ex1`, `rg_ex2`, `rg_fwd` | forwarding gives the value after the instruction in MEM (unless MEM traps, which flushes EX); the registered forwarding selects equal the hazard unit's |
| divider | `rg_cap1`, `rg_cap2`, `rg_cap0`, `rg_bsy`, `rg_capx`, `rg_cap9` | a division past its first cycle uses the copy taken then (`cap1`, `cap2`), which is still the value after MEM; the divider is busy only for a division in EX |
| hazards | `rg_haz` | a result MEM produces late (load, A extension, multiply, mq, CSR read) is never what EX reads |
| bubbles and copies | `rg_bid`, `rg_bex`, `rg_jm`, `rg_jw` | bubbles write no register; MEM's invalid copies of a held division name its rd, and an instruction in EX that could forward from such a copy in WB finds the division itself in MEM first |
| checker | `rc_cyc`, `rc_link` | the cycle-counter lemma above; while no record numbered `insn_order` or later has gone by, the checker's shadow (once written) is the core's ghost |

The first attempts failed the induction step on states the core cannot reach (a division in EX marked invalid, a copy
in MEM naming another register, a busy divider with a multiply in EX, the copy flag set by a division that a trap
flushed in its first cycle); each was answered with a lemma above or by correcting the ghost, never with an
assumption. The implication argument is section 5c's: the same six assumptions as the bounded check (compared in
`design_smt2.smt2`), and the added logic only observes.

**Controls, cover and faults** (`tests/formal/lemma_mutants.sh`): the ghost wires unjoined, the checker's wire joined
to a wrong signal (the record's rs1 value), and riscv-formal's checker without `reg_check_lemma.vh`, each must fail;
a cover at the check cycle of a record that reads `register_index` after it was written; three seeded faults in the
core (forwarding preferring WB over MEM, the register file's write-through for rs1 removed, no load-use bubble for
rs2), each must stop the proof passing and fail riscv-formal's own bounded `reg` check. Results in section 7.

## 6. SVA-style proofs on the bus and the caches

Native Yosys reads only immediate asserts, so the properties are written as `always @(posedge clk) if (...) assert (...)`
with explicit previous-cycle registers where SVA would use `$past`. No slang, no sv2v. The method is
assume-guarantee: the module under test is surrounded by assumptions that its neighbours follow the protocol, and
the proof is that its own outputs do.

- `tests/formal/sva/axi_fabric_props.sv`, `axi_interconnect`. Assumed: the caches hold VALID and the payload until
  READY; the slaves answer only requests that were made. Proved, unbounded (`abc pdr`) and BMC to depth 30: VALID and
  payload stay until READY on AR, AW and W of both slaves; each address or data beat is offered once; one slave and one
  channel at a time; a response goes to the master that asked; BREADY and RREADY only on a master's behalf.
- `tests/formal/sva/dcache_flat.sby`, `dcache` against a flat memory model of one tracked word. Claim: any load that
  completes at that word returns what memory holds there, with the store still in the write buffer applied on top,
  for any interleaving of loads and stores of any width, fills and drains; peripheral window excluded.
- `tests/formal/sva/icache_flat.sby`, `icache` against a flat memory model of one tracked word. Claim: any fetch that
  completes at that word returns what memory holds there, unless memory has changed there since the last `FENCE.I`
  (the cache's `invalidate`) or reset: the ISA's rule for instruction fetch after a store. Memory may change in any
  cycle (a store from the data side), resets may come in any cycle, and the tag and data arrays start with any
  contents. The core's side is assumed as `brv32p_core.v` drives it: a fetch that is not ready is held, at the same
  address, and `FENCE.I` is not taken while a fetch is stalled (`fencei_take = !mem_stall && ...`).

**One tracked word, at a symbolic address.** The address (`f_A`) and the memory word are `anyconst`: the solver
chooses them, so a proof holds for every address and every value at once; it is the standard way to prove a memory
property without a model of the whole memory. What one tracked word does not cover is an interaction between two
words that does not show at either of them; a cache keeps the words of a line independent, so none is expected,
but it is not proved.

**Unbounded, by k-induction with lemmas.** The model, the claim and the lemmas are in `icache_flat_props.vh` and
`dcache_flat_props.vh`, included at the end of each cache module under a define that only the formal scripts set
(`BRV32P_ICACHE_PROPS`, `BRV32P_DCACHE_PROPS`; nothing is added to a build). They sit inside the module because the
lemmas name the arrays, and the native front end has no hierarchical references. The lemmas say:

- a fill (and, in the D-cache, an uncached access) belongs to the request the core is still holding, with the same
  address, and in the D-cache the write buffer is empty during a fill;
- no line is valid in both ways of a set, and a fill never refills a line held in the other way;
- every valid copy of the tracked word equals memory (in the D-cache, memory with the buffered store applied; in the
  I-cache, unless memory has changed since the last `FENCE.I`), except in the way being filled;
- the words of the tracked line already filled, and the I-cache's critical word, are memory's;
- in the I-cache, in the idle state the block-RAM output registers of a valid way hold the arrays at the address
  looked up.

With them `sby` `prove` (smtbmc with Yices, k = 4) passes for 2 and 4 sets in each cache, in seconds. The 8 KB
I-cache (256 sets) and the 2 KB D-cache (64 sets) themselves did not finish locally: 12 and 25 minutes, then stopped
(8 Dec; the reset and `FENCE.I` loops over every set's valid bits grow with the sets). The same proofs at the built
sizes run with a 3-hour cap in the full-depth workflow (`tests/formal/sva/cache_flat_built.sby`, shard
`caches-built` of `formal-full.yml`); the result is in section 7.

**At the built sizes, with the valid and LRU memories mapped (9 Dec 2026, brief 08).** What made the built sizes slow
is the loops: the RTL clears every set's valid bits in a `for` loop on reset and on `FENCE.I`, and Yosys turns each
loop iteration into a write port, so the I-cache's `valid_mem` has 1,537 write ports at 256 sets (the D-cache's 129
at 64), which the solver sees as a chain of array stores every cycle. `tests/formal/sva/cache_built_mapped.sby` adds
`memory_map */valid_mem */lru` and `opt -fast` to the proof script: an equivalence-preserving Yosys pass that writes
the same memories as 512 (128) enabled flip-flops and a few thousand gates. The RTL is unchanged; the proof is about
the same circuit without the array. With that, the flat-memory claim (the same lemmas, k-induction, k = 4) passes for
the **I-cache at its built 256 sets** in 34 s with Yices and 36 s with bitwuzla (GitHub), and the frame lemma's
**valid and LRU part passes at the built sizes**, 256 I-cache and 64 D-cache sets (bitwuzla, depth 1, any state;
43 s and 2 s on GitHub).
Locally all three take about a minute and a half each on the shared i7-3770, with Yosys's mapping at a peak of
3.6 GB. They run in `ci-formal.yml` (about 2 minutes). Seven seeded faults (`tests/formal/cache_mutants.sh mapped`,
log `tests/formal/logs/cache_mutants_mapped.txt`) each stop the task they target from passing: in the I-cache, way 1
compared with way 0's tag, the invalidate in the idle state dropped, the critical word one word late (the flat proof);
a valid bit and an LRU bit written into the neighbouring set (the frame lemma); in the D-cache, a valid bit and an LRU
bit written into the neighbouring set (the frame lemma). One gives a counterexample from reset within the depth
(FAIL); six fail the induction step (UNKNOWN), which for the frame lemma, a claim about any state, is a counterexample
to it, and for the flat proof matches the earlier faults, whose BMC at 2 sets gives the trace. The plain solver change works too, more slowly:
bitwuzla on the I-cache at 256 sets without the mapping passes in 1,394 s (about 23 minutes; Yices had not finished
in 3 hours). All five tasks: GitHub run 48373809987, 9 Dec 2026.
`cache_flat_built.sby` (shard `caches-built` of `formal-full.yml`) now runs its I-cache task, the 256-set one with the memories not mapped, with bitwuzla; its D-cache task keeps Yices. With Yices that task timed out in every full run (3-hour cap); the change is only the solver; the proof (k-induction, k = 4, the same lemmas) and the cap are unchanged. Checked with one dispatch of `formal-full.yml` with `only=caches-built` on 14 Dec 2026 (GitHub run 49181702979): the I-cache task at 256 sets passes (bitwuzla, k-induction, 2,320 s) and the D-cache task at 64 sets passes (Yices, 6,750 s).

**The per-set argument, and the part of it that is proved.** Why a proof at 2 and 4 sets stands for 64 and 256:

1. *Frame (proved at the built sizes).* `tests/formal/sva/cache_frame.sby` (lemmas in `icache_frame_props.vh` and
   `dcache_frame_props.vh`, included under `BRV32P_ICACHE_FRAME` and `BRV32P_DCACHE_FRAME`): for any set `t` and in
   every cycle, an access whose set index is not `t` leaves set `t`'s tags and data words (both ways) as they were.
   All inputs are free and the state is any state (k-induction at depth 1), so no assumption about the core or
   memory is involved. It passes at 256 I-cache and 64 D-cache sets in about 10 s each (bitwuzla, 9 Dec 2026). The
   same lemma with the valid and LRU bits (as they were, or cleared by a reset or `FENCE.I`, which clear every set
   alike) passes at 2 sets; at the built sizes that part did not finish in 7 to 8 minutes in three forms (a symbolic
   set, every set at once, the arrays flattened) on 9 Dec, and passes since the valid and LRU memories are mapped to
   flip-flops in the proof script (`cache_built_mapped.sby`, above). Three seeded faults (`tests/formal/cache_mutants.sh frame`: an
   I-cache tag and a D-cache data word written into the neighbouring set, an I-cache valid bit set in the
   neighbouring set) each fail the tasks they should (`tests/formal/logs/cache_mutants.txt`).
2. *The shared state does not look at other sets (argument).* Besides the arrays, each cache has one copy of its
   control (state, fill counter and way, fill address, critical word, write buffer), and the RTL reads the arrays
   only at the current access's set. So what the control does next depends on the current set's contents and the
   inputs, never on a third set's.
3. *So the claim is per set (argument).* The flat-memory claim concerns one tracked word, in one set. By 1 and 2,
   the other sets matter only through the accesses made to them, and those change the shared control only through
   whether they hit or miss (and, for the D-cache, what they store); in the 2-set proof the same sequence can be
   made in the one other set, with each hit or miss reproduced by the choice of tag (one that set holds, or one it
   does not), since the accesses, memory and the starting contents are all free. Which way of the other set a fill
   uses does not reach the tracked set. The proof at 2 sets therefore covers what the
   tracked set sees at any set count, and the proof at 4 sets passing unchanged is a check of that.

Step 1 is a machine proof at the built sizes, for the tags and data and (since 9 Dec 2026, with the memories mapped)
for the valid and LRU bits; steps 2 and 3 are an argument, labelled as one. Neither cache needs the argument any more:
the D-cache's claim is proved directly at its 64 sets and the I-cache's at its 256 sets (above and section 7). It is
kept as the explanation of why the small proofs carry over.

**Checks of the checks.** Each proof also runs as BMC (I-cache depth 16, D-cache depth 11, both 2 sets) and the
I-cache has a cover task (the tracked word fetched twice, step 7; the new value fetched after a change and a
`FENCE.I`, step 13), so the claim is reachable and not vacuous. Six seeded faults, three per cache, each fail the
claim in BMC and the induction (8 Dec 2026, logs in `tests/formal/logs/cache_mutants.txt`): in the I-cache, way 1
compared with way 0's tag, the invalidate in the idle state dropped, the critical word taken one word late; in the
D-cache, a store hit not written into the line, the store after a write-miss fill dropped, the store written into
the other way.

## 6a. The real multiplier and divider

The core checks use stand-ins for the product and the quotient (section 3). The real units were tried in the core
checks and then proved on their own (8 Dec 2026).

**Tried first: the core checks with the real units.** `REAL_MULDIV=1 tests/formal/run_subset.sh insn_mul_ch0` builds
the core without `RISCV_FORMAL_ALTOPS`. At the CI depth (12) `insn_mul` had not finished after 2 hours (budget
reached; see section 7). The division checks were not run this way: the real divider takes 33 cycles, so at depth 12
no division retires and the check would pass without checking anything; the depth a real division needs (above 45)
is further out of reach. One more finding on the way: riscv-formal's own specifications of DIV and REM (the
non-stand-in branch of `insns/insn_div.v` and `insn_rem.v`) write `$signed(rs1) / $signed(rs2)` inside a `?:`
whose other arms are unsigned, so Verilog evaluates the division unsigned (REM of `0x40000000` by -1 gave
`0x40000000`, not 0). The unit proof below computes the signed quotient and remainder in separate signed wires.

**The divider, unbounded** (`tests/formal/sva/muldiv_div.sby`, task `prove`; lemmas in `muldiv_div_props.vh`,
included in `muldiv.v` under `BRV32P_MULDIV_PROPS`). A direct bounded proof against the solver's own division did
not finish (`muldiv_div.sv` at depth 36: the first cycle with a result, step 34, was still running after 30
minutes). The unbounded proof avoids multiplication and division in what the solver sees. A ghost register `P` adds
the divisor, shifted to its place, for each quotient bit the divider sets, so after the last step `P` is the
quotient times the divisor by construction. k-induction (k = 3, Yices, 8 s) proves, for any operands and any
interleaving of start, hold and kill:

- after k steps, the k dividend bits consumed equal `P + R`, with `R` below the divisor (divisor not 0), and the
  quotient bits so far are in the low k bits;
- at the end, the dividend equals `P + R` with `R` below the divisor; the result is the quotient or the remainder,
  negated by the RISC-V rule (the quotient takes the sign of `rs1 XOR rs2`, the remainder the sign of `rs1`), and a
  division by zero and the overflow case (`-2^31 / -1`) give the ISA's values.

That the quotient is then `floor(dividend / divisor)` is the division theorem (`n = q*d + r` with `0 <= r < d` has
one solution): mathematics, not part of the machine proof. The same file's `bmc` task checks the unit's protocol to
depth 34 (busy from the start until the result, no result before 32 steps, a held result stays) and its `cover`
task reaches a signed division's result (step 34). Four seeded faults (the remainder's sign from `rs2`, the restoring
step keeping a negative trial, division by zero giving 0, one step short) each make the proof fail.

**The multiply, at 32 bits, in the core** (`tests/formal/sva/mul_core.sby`, properties in `mul_core_props.vh`,
included at the end of `brv32p_core.v` under `BRV32P_MUL_PROPS`; 9 Dec 2026). The core multiplies in MEM with the
Verilog `*` operator on the operands extended by one bit (the sign, or 0 for an unsigned operand) and takes the low or
the high half. The proof reads the core's own lines (the real ones: `RISCV_FORMAL_ALTOPS` is not defined) and asserts
that `mul_result` equals MUL, MULH, MULHSU and MULHU as riscv-formal's specifications write them, at 32 bits, for any
`rs1_data_mem` and `rs2_data_mem` (the MEM-stage registers are free: `prove`, any state). The decomposition is a case
split on the operation: each of four tasks cuts `md_op_mem` from the pipeline register and ties it to one operation
(the four tasks together cover every multiply, `md_op_mem[2] = 0`). With the operation fixed, the operand extension
is a fixed sign or zero extension, and both sides are one product of the same extended operands read at different
widths; the solver's word-level rewriting (bitwuzla) then closes each task in 24 to 30 s, and Yices closes the same
four in 22 to 28 s. Left as one query over all four operations, where the extension is a multiplexer on the
operation, the same identity did not finish in 4 minutes (8 Dec), and with the operation fixed by an assumption on
the register slice instead of a cut, MULH did not finish in 3 minutes. A bit-level route was tried too: on a copy of
the lines with the operation a constant, `abc pdr` proves MUL at once (the low half is the same gates) but had not
finished MULH after 10 minutes, and boolector had not finished MUL after 5 minutes. What the solver is trusted with
is its rewriting of products of extended operands; two solvers agree.

Five seeded faults (`tests/formal/mul_mutants.sh`, `tests/formal/logs/mul_mutants.txt`), one edit each to a copy of
`brv32p_core.v`, each make exactly the tasks of the operations they break fail: MULHSU with `rs2` sign-extended
(`mulhsu`), MULHU with `rs1` sign-extended (`mulhu`), the high half taken one bit high (`mulh`, `mulhsu`, `mulhu`),
MULH with `rs1` zero-extended (`mulh`), MUL with bit 0 of the product dropped (`mul`). It runs in `ci-formal.yml`.

The earlier unit check stays: `mul_select.sv` copies the four lines with the width as a parameter, proved at 8 bits
(`mul_select.sby`, bitwuzla, 18 s) and simulated for every input at 12 and 16 bits
(`tests/formal/mul_select_exhaustive.sh`, Verilator: 67,108,864 and 17,179,869,184 inputs, no mismatch);
`tests/formal/check_mul_copy.py` fails if the core's lines change without the copy. The 32-bit claim no longer rests
on it.

**What covers the real units, and what kind of claim it is.** In the formal build only two things change
(`RISCV_FORMAL_ALTOPS` in `muldiv.v` and `brv32p_core.v`): the divider's step count (`DIV_LAST`, 2 against 32) with
its result, and the multiply's result expression. The divider's control (start, busy, hold, kill, valid) and operand
capture are the same code in both builds. So: the core checks with stand-ins prove that the pipeline selects the
operands, stalls, forwards and writes back an M instruction correctly whatever the unit returns and however long a
division takes up to the stand-in's latency; the unit proofs prove that the real units return the ISA's result. The
composition is an argument, labelled as one: no single proof covers the core with the real units, and the core
checks have not seen a 33-cycle division (the pipeline's handling of a longer `busy` is the same signal held longer,
which the divider bench and the lockstep ISA tests exercise).

## 7. Results

All results are in `tests/formal/logs/`; the riscv-formal CI subset was run on 3 Dec 2026 and at full depth on 9 Dec 2026, the SVA-style runs on 8 and 9 Dec 2026 (28 Nov before the cache and divider proofs), with oss-cad-suite 2026-11-12 (Yosys 0.70, boolector, Yices, bitwuzla), the version CI pins.

**riscv-formal, CI subset as of 3 Dec 2026, with the B extension, Zcb and Zicond: 115 of 115 checks pass** (run again after Zcb and Zicond changed the RV32C expander, `zk_unit` and added `insn_ex`: the same 115 pass; riscv-formal has no specification for Zcb or Zicond, so the list is unchanged) (`riscv_formal_fast_results.txt`; each check's sby last line is in
`riscv_formal_fast_sby_last_lines.txt`). The 115 are 109 instruction checks (the 70 of RV32I, M and C, the 10 specs of LR and the nine AMOs, and the 29 of the
B extension: `tests/formal/insns_b.txt`, with riscv-formal's own specifications of `sh1add` ... `bseti`) and `reg`, `pc_fwd`, `pc_bwd`, `causal`, `unique` and `liveness`.
All 29 B instructions pass at depth 12: the RVFI retire record of each (the result, the `rs1` and `rs2` reads, no memory access, `pc + 4`) equals the
specification for every operand within the bound. The other six checks relate records to one another (a register read equals the last write, the pc chain, order numbers, liveness) and pass with the
B instructions in the instruction list. Wall time for the whole subset: about 84 minutes
at three parallel runs on the shared machine (the run of 28 Nov, before the A and B extensions, was 76 checks in about 55 minutes). The 76 checks of 28 Nov
were the 70 instruction checks and the six above; the CI gate was 86 checks with the A-extension specs before this change.

| Group | Depth (CI) | Result |
|---|---|---|
| `insn_*` (109 instructions) | 12 | pass |
| `reg`, `pc_fwd`, `pc_bwd` | 14 | pass |
| `causal`, `unique` | 14 | pass |
| `liveness` (MAXWAIT 1) | 28 | pass |

Limits that apply to the B checks as to the rest: the decoder does not trap on a reserved encoding next to a B instruction (a word with an unassigned `funct7` runs as the base instruction its
`funct3` names), and the specification of riscv-formal describes only what the encodings it recognises must do, so a reserved encoding is not checked; riscv-formal has no specification for SC.W.

**riscv-formal at full depth** (the depths of `checks.cfg`: `insn` 20, `reg` 25, `pc_fwd`, `pc_bwd`, `causal` and
`unique` 30, `liveness` 40 with MAXWAIT 3, 41 since the derivation of section 5a; "full depth" means these depths: riscv-formal's own guidance gives no
numbers, only the cover check as the way to find the depth a core needs, and these were chosen from the pipeline,
section 5). Run on 9 Dec 2026 by `.github/workflows/formal-full.yml` (started by hand; run 48269119279 at `8ff416a`),
in 14 shards on GitHub's 4-core runners with the pinned oss-cad-suite: eight shards of 13 or 14 instruction checks,
four at a time, and one shard each for the six other checks. The joined table is
`tests/formal/logs/formal_full_2026-12-09.md`. Result: **113 of the 115 checks pass at those depths; `liveness` fails (below), and `pc_fwd` did not finish within its 335-minute cap (one check cannot be split further, so it is recorded as not finished at depth 30; a local run on 10 Dec 2026, one solver (boolector) on the shared i7-3770 under a 12 GB cap, did not finish either: 13 h 58 min until its 50,300 s cap, all of it in the single query of the assertion at step 30 (steps 0 to 29 are skipped by riscv-formal's `skip`), peak memory 4.4 GB; log `tests/formal/logs/pc_fwd_d30_local_2026-12-10.txt`; it did not finish with two more solvers either: yices and bitwuzla on GitHub (runs 48526815268 and 48526828157, 10 Dec 2026; each stopped at its shard's 20,100 s cap, 5 h 35 min, TIMEOUT; the logs show `engine_0: smtbmc yices` and `smtbmc bitwuzla`) and bitwuzla locally (13 h 58 min until its 50,300 s cap, 11 Dec 2026, all of it again in the single step-30 query; memory not recorded); log `tests/formal/logs/pc_fwd_d30_local_bitwuzla_2026-12-11.txt`, GitHub shard results in the two runs' artifacts). `reg` passed in 2 h 55 min, `causal` in 21 min, `pc_bwd` and `unique` in under a minute; the 109 instruction checks took 20.4 solver-hours together**. Instruction checks took 4 to 40 minutes each
(`insn_jal` the longest, 2,389 s).

**riscv-formal at full depth with `pc_fwd` unbounded** (11 Dec 2026, `formal-full.yml` run 48812704778 on main
`882f17a`, all shards, `method_overrides=pc_fwd=lemmas`; joined table `tests/formal/logs/formal_full_2026-12-11.md`;
RTL formal proofs, GitHub ubuntu-24.04 runners): **115 of 115 riscv-formal checks pass, none unfinished**: the 109
instruction checks at depth 20 (70,266 solver-seconds together, `insn_bne` the longest at 2,355 s), `reg` at 25
(10,198 s), `pc_bwd`, `causal` and `unique` at 30, `liveness` at its derived 41 (195 s), and `pc_fwd` proved unbounded
(boolector, induction length 4, 8 s), which implies the check at 30 (section 5b). In the same run the cache proofs at
the built sizes pass as before except `cache_flat_built.sby`'s I-cache task at 256 sets (Yices, valid and LRU
memories not mapped), which did not finish in its 3-hour cap as on 9 Dec; the mapped form passes (25 to 27 s) and the
unmapped one with bitwuzla passes (1,405 s).

**riscv-formal at full depth with `pc_fwd`, `reg`, `pc_bwd`, `causal` and `unique` unbounded** (14 Dec 2026,
`formal-full.yml` run 49284822236 on main `e6dbdb1`, all shards; `method_overrides` lemmas for those five, Yices for them,
boolector for the rest; joined table `tests/formal/logs/formal_full_2026-12-14.md`; RTL formal proofs, GitHub
ubuntu-24.04 runners): 122 of 122 checks pass in the run's summary table (109 `insn`, `liveness`, the five unbounded ones, the 7 cache proofs), the longest the I-cache and D-cache proofs at their built sizes (up to 7,571 s) and `reg` the longest of the five unbounded ones (36 s). The run was made on main `e6dbdb1`, before the Keccak instruction (PR #150) was merged: it does not cover the design with the Keccak unit. That design has been through the CI-depth proofs of the same four lemma sets in the `CI, formal` run 49323673595 on the merge of PR #150 (green); no full-depth run has been made on it

**`pc_fwd` unbounded (11 Dec 2026, section 5b; RTL formal proof, shared i7-3770, one run at a time;
`tests/formal/logs/pcfwd_unbounded_2026-12-11.txt`).** riscv-formal's own `pc_fwd` harness with the proved helper
invariants, `run_subset.sh` `METHOD=lemmas`:

| Engine | Induction length | Result | Time (sby wall clock) | Peak memory |
|---|---|---|---|---|
| smtbmc Yices (the result claimed; in `ci-formal.yml`) | 4 | pass, base case steps 0 to 3, induction step at length 1 | 19 s | 271 MiB |
| smtbmc boolector | 4 | pass | 15 s | 270 MiB |
| smtbmc Yices | 1, 2, 3 | pass (length 1 alone leaves step 1 uncovered, section 5b) | 17 s each | 268 to 272 MiB |
| cover of two consecutive records compared by `P` (non-vacuity) | depth 20 | reached at step 7 | 160 s | |

The unchanged harness with unbounded engines (RTL formal proof attempts, GitHub ubuntu-24.04 runners, 11 Dec 2026,
3-hour cap each, logs `tests/formal/logs/pcfwd_unchanged_harness_*_2026-12-11.txt`): none finished.

| Engine | Run | Result | How far it got |
|---|---|---|---|
| `abc pdr` | 48752825115 | not finished, stopped at the 10,800 s cap | frame 30 within 30 s (one frame per cycle of the counter), then the rest of the 3 hours at frame 30 |
| smtbmc `prove`, boolector | 48752836269 | not finished, stopped at the 10,800 s cap | the induction step passed after 8 min 42 s, at the full length of 31, where it is trivially true (no 31-step path without a reset ends at cycle 30); the base case was in the single step-30 query until the cap, as in the bounded check |
| smtbmc `prove`, Yices | 48752849670 | not finished, stopped at the 10,800 s cap | neither the base case (step-30 query) nor the induction step finished |

These are the outcomes section 5b predicts: on the unchanged harness `prove` is the bounded check again, and PDR needs
the same invariants as the lemmas above but did not find them in 3 hours.

Controls, each failing the induction step as it must: the checker's wires joined to the fetch pc (`pf_link`), left
unjoined (`pf_link`), and the checker without `pf_link` (its own assertion, line 41). The assumptions in the proof's
model are the same five as in the bounded check's (compared in the solver input). Seeded faults
(`tests/formal/pcfwd_mutants.sh`, 11 Dec 2026), each caught by both runs:

| Fault | Unbounded proof | riscv-formal bounded `pc_fwd` |
|---|---|---|
| F1: a mispredicted taken branch or jump fetches 4 bytes past its target | induction step fails (`pf_mem_if`), 84 s | FAIL at step 14, 143 s |
| F2: a redirect does not flush ID | induction step fails (`pf_fw`), 48 s | FAIL at step 14, 40 s |
| F3: MRET returns 4 bytes past `mepc` | induction step fails (`pf_mem_if`), 66 s | FAIL at step 14, 333 s |
| F4: a trap fetches its handler 4 bytes past `mtvec` | induction step fails (`pf_old_if`), 63 s | FAIL at step 20, 52 s (step 14 is too early: the checker ignores records before step 10, and a trap's two records are further apart; passes at 14 in 610 s) |
| F5: a redirect does not flush EX | induction step fails (`pf_fw`), 54 s | FAIL at step 14, 42 s |

A first choice of fourth fault, a taken prediction for an instruction that is not a branch or jump never corrected
(a BTB alias), also failed the induction step but passed the bounded check at 14 (666 s): with the harness's fixed
instruction memory a BTB hit always finds the instruction that trained it, so that fault may not be reachable here; it
was replaced, not counted.

**`pc_bwd`, `causal`, `unique` and `reg` unbounded (14 Dec 2026, sections 5c and 5d; RTL formal proofs).**
riscv-formal's own harnesses with the proved lemmas, `run_subset.sh` `METHOD=lemmas`, smtbmc Yices, induction length
4; nothing assumed beyond the harnesses' own six assumptions:

| Check | Lemmas | Local (shared i7-3770, sby wall clock) | Peak memory (largest process) | GitHub (run 49249932135, branch `formal18`) |
|---|---|---|---|---|
| `pc_bwd` | `pcbwd_check_lemma.vh` | pass, 12 s | 183 MiB | pass, 5 s |
| `causal` | `causal_check_lemma.vh` | pass, 9 s | 183 MiB | pass, 6 s |
| `unique` | `unique_check_lemma.vh` | pass, 11 s | 183 MiB | pass, 5 s |
| `reg` | `reg_check_lemma.vh`, `reg_props.vh`, `reg_rf_props.vh`, `pcfwd_props.vh` | pass, 79 s (117 s in a first run with more load on the machine) | 250 MiB | pass, 29 s |

All four run in `ci-formal.yml` (one step, 42 s on GitHub in the branch's CI run). For comparison, the bounded checks
at their `checks.cfg` depths took 32 s (`pc_bwd`), 1,323 s (`causal`), 44 s (`unique`) and 10,198 s (`reg`) in run
48812704778.

The `reg` lemmas took four rounds: each failed induction step was a state the core cannot reach (a division in EX
marked invalid while the divider was busy; an invalid copy in MEM naming a different register from the division in
EX; the divider busy with a multiply in EX; the ghost copy flag set by a division that a trap flushed in its first
cycle). The first three were answered with lemmas (`rg_jm`, `rg_jw`, `rg_bsy`, `rg_capx`, `rg_cap9`, and the
proved `pc_fwd` invariants included), the fourth by clearing the ghost flag first when EX changes. No assumption was
added at any round.

Controls and seeded faults (`tests/formal/lemma_mutants.sh`, log `tests/formal/logs/lemma_mutants.txt`, 14 Dec
2026): all twelve controls fail (for each check, the joined wire left unjoined, joined to a wrong signal, and
riscv-formal's checker without the lemma file), and all ten faults are caught by both runs:

| Check | Fault | Unbounded proof | riscv-formal bounded check |
|---|---|---|---|
| `pc_bwd` | F1: after a trap's record the order number goes back by one | induction step fails (`pb_cyc`: at order 0 the counter wraps), 27 s | FAIL at step 20, 384 s |
| `pc_bwd` | F2: after an MRET's record the order number starts again at 0 | induction step fails (`pb_link`), 29 s | FAIL at step 20, 477 s |
| `causal` | F1 | induction step fails (`cs_cyc`), 35 s | FAIL at step 20, 1,040 s |
| `causal` | F2 | induction step fails (`cs_link`), 21 s | FAIL at step 20, 547 s |
| `unique` | F1 | induction step fails (`uq_found`), 32 s | FAIL at step 20, 235 s |
| `unique` | F2 | induction step fails (`uq_trig`), 19 s | FAIL at step 20, 284 s |
| `unique` | F3: a trap's record does not advance the order number | induction step fails (`uq_found`), 19 s | FAIL at step 20, 197 s |
| `reg` | R1: forwarding prefers WB over MEM | induction step fails (`rg_fwd`), 156 s | FAIL at step 16, 275 s |
| `reg` | R2: the register file's write-through for rs1 removed | induction step fails (`rg_ex1`), 187 s | FAIL at step 16, 407 s |
| `reg` | R3: no load-use bubble when the dependent reads the load's rd as rs2 | induction step fails (`rg_haz`), 97 s | FAIL at step 16, 153 s |

The bounded runs use the CI configuration with the check step moved later (20; 16 for `reg`) so that a pair of
records falls after the checkers' reset window (records before step 10 are ignored). The faults of `pc_bwd`, `causal`
and `unique` are in the RVFI order counter because that is all of the core these checks read (section 5c); `reg`'s
are in the core.

Non-vacuity covers (the lemma files' cover statements: each check cycle reached with the checker's assumptions met,
and for `reg` a record reading `register_index` after it was written; `tests/formal/logs/lemma_covers_2026-12-14.txt`):
in the CI configuration (check cycle 14, the same lemma files and harness otherwise), boolector, all four reached at
step 14: `pc_bwd` 47 s, `unique` 284 s, `reg` 313 s, `causal` 369 s (RTL formal covers, shared i7-3770). At the
`checks.cfg` depths (`formal-full.yml` run 49253706403, `lemma_mode=cover`, Yices, GitHub): `reg`'s cover is reached
at its check cycle, step 25, in 8,323 s; those of `pc_bwd`, `causal` and `unique` were still in the step-30 query after
about 3 h 55 min, when the run was cancelled to free runners for the full-depth run (not reached, not refuted). Boolector
locally passed 7.9 GB at step 24 of `pc_bwd`'s and was stopped. The bounded fault runs above are a second check that the checkers' assertions are live:
each fault drives one to FAIL.

**The `liveness` failure at 40, and the horizon now** (trace in `tests/formal/logs/formal_full_traces/liveness_ch0/`).
The check picked an instruction that retires at step 10 and asserted that the next one retires by step 40. The trace
is the worst case of section 5a: a mispredicted `c.beqz`, a straddling division at its target flushed by an interrupt
after its three busy cycles, and the handler's `amoand.w`, every step stalled twice; that record would appear at step
41. Nothing is lost or repeated. On the owner's decision of 9 Dec 2026 the check step is now 41, the derived bound
with no margin (section 5a), and `liveness` passes there (GitHub run 48372914415, 204 s). The depth-60 diagnostic run
of brief 07 is superseded by the derivation.

**The cache proofs at the built sizes** (shard `caches-built`, 3-hour cap, both side by side): the D-cache at its built 64 sets passes (k-induction, Yices, k = 4, 8,093 s, about 2 h 15 min); the I-cache at its built 256 sets did not finish in the 3-hour cap (stopped by the time limit, no result). So the D-cache claim is proved unbounded at the size it is built. The I-cache at 256 sets is proved since 9 Dec 2026 (brief 08) with its valid and LRU memories mapped to flip-flops in the proof script: 34 s with Yices, 36 s with bitwuzla (GitHub run 48373809987, shard `caches-flat-mapped`; section 6). Both caches' claims are now proved unbounded at the sizes they are built.

**Real multiplier in the core check** (`REAL_MULDIV=1`, `insn_mul_ch0`, depth 12): steps 0 to 11 clean in 14 s, then the assertion at step 12 had not finished when the 2-hour budget ran out (7,200 s, peak 1.3 GB; 8 Dec 2026).

**SVA-style proofs** (`sva_results.txt`):

| Proof | Engine and depth | Result | Time |
|---|---|---|---|
| AXI fabric, VALID/READY and routing | `abc pdr`, unbounded | pass | 14 s |
| AXI fabric, same properties | BMC, 30 | pass | 10 s |
| D-cache against a flat memory, one word at any address | k-induction (Yices, k = 4), unbounded, 2 sets / 4 sets | pass | 9 s / 8 s |
| D-cache, same claim | BMC, 11, 2 sets | pass | 9 min 26 s (4 min 28 s on 28 Nov) |
| I-cache against a flat memory, one word at any address | k-induction (Yices, k = 4), unbounded, 2 sets / 4 sets | pass | 2 s / 3 s |
| I-cache, same claim | BMC, 16, 2 sets; cover (steps 7 and 13) | pass | 3 min 27 s; 4 s |
| Divider (real) against the RISC-V rules | k-induction (Yices, k = 3), unbounded | pass | 8 s |
| Divider, protocol | BMC, 34; cover (a signed division's result, step 34) | pass | 6 s; 1 s |
| Multiply, 32 bits, the core's own lines, MUL / MULH / MULHSU / MULHU (9 Dec) | `prove`, any state, one task per operation (bitwuzla; Yices agrees) | pass | 24 to 30 s each |
| D-cache against a flat memory at its built 64 sets (9 Dec, GitHub) | k-induction (Yices, k = 4), unbounded | pass | 8,093 s |
| I-cache against a flat memory at its built 256 sets (9 Dec, GitHub) | k-induction (Yices, k = 4) | not finished | 3-hour cap |
| Caches, per-set frame: tags and data at the built sizes; with valid and LRU at 2 sets (9 Dec) | k-induction, depth 1, any state (bitwuzla) | pass | 9 to 10 s; 7 to 8 s |
| I-cache against a flat memory at its built 256 sets, valid and LRU memories mapped (9 Dec, brief 08) | k-induction (Yices, k = 4; bitwuzla agrees) | pass | 34 s (bitwuzla 36 s), GitHub; about 1.5 min locally |
| I-cache against a flat memory at its built 256 sets, not mapped (9 Dec, brief 08) | k-induction (bitwuzla, k = 4) | pass | 1,394 s, GitHub |
| Caches, per-set frame with the valid and LRU bits at the built sizes, 256 I-cache / 64 D-cache sets, mapped (9 Dec, brief 08) | k-induction, depth 1, any state (bitwuzla) | pass | 43 s / 2 s, GitHub |
| Multiply, extension and half select | BMC (bitwuzla) at 8 bits | pass | 15 s |
| Multiply, same | exhaustive simulation (Verilator) at 12 / 16 bits: 67,108,864 / 17,179,869,184 inputs | no mismatch | 25 s with the build / 906 s |

Times are wall clock on the shared i7-3770, one solver task at a time. Tried and not finished (each stopped at the
time given; `tests/formal/logs/real_units_and_depth.txt`): `abc pdr` on the I-cache without lemmas (frame 6 after
7 minutes); the I-cache BMC without lemmas past step 16 (step 17 over 5 minutes); k-induction at the built sizes,
256 I-cache sets (12 minutes) and 64 D-cache sets (25 minutes); the divider against the solver's own `/` and `%`,
BMC 36 (step 34, the first result, over 30 minutes); the multiply identity at 32 bits (bitwuzla, stopped after about
4 minutes), 10 bits (over 5 minutes) and 12 bits (over 19 minutes), all as one query over the four operations (the
32-bit proof of 9 Dec splits it by operation). On 9 Dec: the frame lemma's valid and LRU part at the built sizes (7 to 8
minutes in three forms, stopped); the multiply bit-level with `abc pdr` (MULH over 10 minutes) and with boolector
(MUL over 5 minutes).

The same fabric properties on the unfixed fabric fail in BMC (step 4): the second AW/W beat and the AR withdrawn
before READY (section 8; README, "Found by formal verification").

**Counterexamples this stage found** (all fixed; details in the README):

1. branch checks (`beq`, `bne`, `blt`, `bge`, `bltu`, `bgeu`), depth 12: odd pc after `lp.sets`;
2. fabric properties, step 4: VALID held after the handshake.

**What failed and was not a core bug:** `pc_fwd` (free instruction memory), `div`/`divu`/`rem`/`remu` and `reg` (RVFI
reported the wrong operand for a division), `liveness` at depths 14, 20 and 24 (horizon too short).

**Exercise 2's mutant**: `insn_sra`, `insn_srai` and `insn_c_srai` fail; `insn_srl`, `insn_slt` and `insn_add` pass
(`exercise2_mutant_results.txt`).


## 8. Reading a counterexample

`sby` writes a VCD per failure, `<task>/engine_0/trace.vcd`, and prints the failed assertion with file and line.
Open it with GTKWave. Work backwards from the failing step:

1. which assertion, in which module (`rvfi_insn_check.sv:198` is `assert(spec_trap == trap)`);
2. the `rvfi_*` ports on the failing cycle: the instruction, its pc, what was reported;
3. the `spec_*` outputs: what the specification expected;
4. the core's own signals, backwards, until the first cycle where they and the specification part.

For the six branch failures of this stage (README, "Found by formal verification"), step 2 shows
`rvfi_pc_rdata = 0xfffffcbd`, an odd address. The specification says a branch from an odd pc traps; the core had
not. Step 4 finds the instruction that loaded the hardware loop's start address from a register with bit 0 set.

Two failures during this work were not core bugs, and reading the trace is how that was told. The `pc_fwd` failure
showed the same pc holding two different instructions in turn: free instruction memory, fixed by assumption 2. The
division failures showed `rvfi_rs1_rdata` different from the operand the divider used: the RVFI port was wrong,
fixed in `brv32p_rvfi.vh`. A counterexample is evidence about the model as well as the design.

## 9. Exercises

Stubs are in `exercises/`; the reference solutions are on the branch `solutions/V1`. Run them with
`python -m pytest exercises/<name> -q`: the stubs fail until you finish them. `COURSE_SOLUTIONS=1` runs the
solutions instead.

1. `v1e1_sadd_spec`: write the riscv-formal spec of `sadd` (the saturating add of the DSP extension) and make
   `tests/formal/run_spec_check.sh` pass against the real core. You decide what `spec_valid` must match, and
   whether the instruction can trap.
2. `v1e2_find_bug`: `exercises/v1e2_find_bug/mutant/` holds a copy of `alu.v` with one fault. Run the subset on it
   with `OVERLAY=exercises/v1e2_find_bug/mutant tests/formal/run_subset.sh fast`, name every check that fails,
   and say what is wrong.
3. `v1e3_induction`: a valid/ready source whose hold property is true but fails k-induction. Add the assertions
   that make it inductive.

### Check yourself

<details><summary>Why must the CI depth for <code>insn</code> be 12 and not 5, the pipeline depth?</summary>
The check fires at one cycle, and the instruction must already have retired. Five stages plus fetch alignment and
the reset cycle take more than five cycles; below that the assertion is never reached and the proof passes without
checking anything (it is vacuous). Cover a retirement to find the shortest depth that reaches it.
</details>

<details><summary>The AXI fabric property fails <code>smtbmc yices</code> induction but passes <code>abc pdr</code>. Is the property false?</summary>
No. The induction step started from a state the design cannot reach. BMC passing and PDR proving it show the property
holds. A failed induction is a counterexample to the property only if BMC also fails.
</details>

<details><summary>Why does <code>pc_fwd</code> skip the instruction after an interrupt?</summary>
The interrupt is not an instruction. The previous record's next pc is the next instruction of the program; the
handler's first instruction is at <code>mtvec</code>. <code>rvfi_intr</code> marks the jump, and the check does not compare across it.
</details>

<details><summary>Liveness failed at depth 20 and passed at 28. Did the core get faster?</summary>
No. The property is "the next instruction retires within the depth". A longer depth admits a longer wait. The
failing trace showed why the wait was long (an interrupt flushing a division, then the handler's own division); the
horizon was too short for the stall pattern allowed, so the depth was raised and the stall bound stated.
</details>

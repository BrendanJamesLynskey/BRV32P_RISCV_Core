---
title: BRV32P Verification Plan
docnum: BRV32P-VP
revision: 1.19
date: 2026-12-26
status: Released
abstract: How the BRV32P RV32IMAC core and SoC are verified, and what the evidence shows. It sets out the verification strategy and its layers (Spike lockstep, riscv-formal and SVA proofs, constrained-random programs with functional coverage, cocotb and pyuvm unit benches, a UVM 1.2 environment, mutation testing, a board soak and side-channel checks), the environments, the testpoints and coverage model, the staged sign-off criteria V1 to V4 with their status, the results, the regression, and the gaps that remain with the plan for each.
---

## Document control

| Revision | Date | Author | Change |
|---|---|---|---|
| 1.0 | 2026-12-03 | Brendan Lynskey | First issue of the formal document set |
| 1.1 | 2026-12-08 | Brendan Lynskey | Coverage-bin figure recomputed after the GPIO, timer and UART benches were added: 451 of 451 bins (395 unit, 56 cache; was 376), 43 of 43 tests (was 37); K6 and the unit-bench row of the coverage model. The seeded-fault gate for the directed tests (REQ-VER-4) is repaired and passes again. |
| 1.2 | 2026-12-08 | Brendan Lynskey | Eleven unit benches (was eight, and six in the section on them), with the five added benches tabled and the bin counts of the others brought up to date; `units.yml` runs the new coverage-bin check (`tests/regress/check_bins.py`), which fails on an unhit bin or a figure that differs from the sum (RS 1.8). |
| 1.3 | 2026-12-08 | Brendan Lynskey | Formal proofs (brief 06): the I-cache against a flat memory; both cache proofs unbounded by k-induction with lemmas (2 and 4 sets); the real divider unbounded and the multiply's extension and half select at reduced widths, at unit level; SVA table and gaps G2, G3 and G6 updated |
| 1.4 | 2026-12-09 | Brendan Lynskey | Formal proofs (brief 07): the full-depth riscv-formal run in shards (`formal-full.yml`; 113 of 115 pass, `pc_fwd` unfinished at 30, `liveness` fails at depth 40 on its horizon); the core's 32-bit multiply proved for all operands and operations (`mul_core.sby`, five seeded faults); the caches' per-set frame lemma at the built sizes for tags and data (`cache_frame.sby`, three seeded faults) and the flat-memory proofs at the built sizes (the D-cache also at its built 64 sets; the 256-set I-cache did not finish in 3 hours) |
| 1.5 | 2026-12-09 | Brendan Lynskey | Formal (brief 08): the liveness horizon derived from the pipeline's worst case (31 cycles; `liveness` passes at 41); the I-cache proved at its built 256 sets and the frame lemma's valid and LRU bits at the built sizes; REQ-VER-2's criterion reworded (owner, 9 Dec 2026); gap G2 updated |
| 1.6 | 2026-12-10 | Brendan Lynskey | Gap G2: `pc_fwd` at depth 30 did not finish in a 14-hour local run either |
| 1.7 | 2026-12-10 | Brendan Lynskey | REQ-PERF-3 result (RS 1.13): Decaps 597,809 cycles with the Keccak permutation in scheduled assembly (761,315 before); still Partly met |
| 1.8 | 2026-12-10 | Brendan Lynskey | K15: the TVLA results of masked Keccak and the masked re-encryption (RS 1.14) |
| 1.9 | 2026-12-11 | Brendan Lynskey | Gap G2: `pc_fwd` at depth 30 did not finish with yices or bitwuzla either (GitHub, 5 h 35 min each; bitwuzla locally, 13 h 58 min); REQ-VER-2 names its arithmetic units (RS 1.15) |
| 1.10 | 2026-12-11 | Brendan Lynskey | REQ-PERF-3 result (RS 1.16): Decaps 425,600 cycles, under the hand-optimised target; now Met; the REQ-SEC-7 windows re-run after the change |
| 1.11 | 2026-12-11 | Brendan Lynskey | CI only, no status changed: the masked ML-KEM jobs run on Verilator (minutes, not hours), Icarus nightly and for one masked case on every push; the formal-full shards keep their sby logs as artifacts |
| 1.12 | 2026-12-11 | Brendan Lynskey | K15: the TVLA results of the masked `J` work (RS 1.17): four new windows (absorb, squeeze, key choice on shares, refresh of `z`) and their broken builds, the earlier windows re-run |
| 1.13 | 2026-12-11 | Brendan Lynskey | Gap G2 closed for `pc_fwd`: proved unbounded on riscv-formal's own harness (k-induction with proved helper invariants); full-depth run 48812704778 passes all 115 checks; REQ-ISA-4 and REQ-VER-2 met (RS 1.18) |
| 1.14 | 2026-12-14 | Brendan Lynskey | K15: the TVLA results of brief 16 (RS 1.19): the key-load window (4.0 after the refresh fix, 7.0 before; broken 55.6), the sampling as `cbd_poly` (3.1; broken 10.4), the harness's cache warm-up (no trace dropped; absorb 3.6), the other masked windows re-run (all simulated) |
| 1.15 | 2026-12-14 | Brendan Lynskey | CI only, no status changed (brief 15): the unmasked `ref, Keccak 64` and `ext, Keccak 64` lockstep jobs run on Verilator on every push (Icarus nightly), a new job runs the masked Decaps on the core over the test vectors, the apt source that gave HTTP 403 is removed, and the I-cache task at 256 sets in `cache_flat_built.sby` uses bitwuzla |
| 1.16 | 2026-12-14 | Brendan Lynskey | The Keccak instruction (RS 1.20): REQ-PERF-3 result 164,293 cycles (163,523 with B); how riscv-formal covers the unit (an ALTOPS stand-in) and what checks the permutation; unit-bench bins 454 (three decoder rules) |
| 1.17 | 2026-12-14 | Brendan Lynskey | REQ-PERF-3 row: the fastest build on the board (RS 1.21, brief 17), Decaps 426,789 cycles, equal to RTL simulation of the same program; no status changed |
| 1.18 | 2026-12-14 | Brendan Lynskey | Gap G2 and REQ-VER-2 evidence (brief 18, RS 1.22): `reg`, `pc_bwd`, `causal` and `unique` proved unbounded on riscv-formal's own harnesses (k-induction with proved lemmas), in CI; full-depth run 49284822236 |
| 1.19 | 2026-12-26 | Brendan Lynskey | Branch sdot4-sim only (RS 1.23, REQ-EXT-7, Pending): the decoder bench has one more rule for `sdot4` and `sdot4u`, so the unit benches declare 455 bins (399 unit, 56 cache); no other check changed |

This plan is built from the repository by `tools/docs/build_docs.py`. The requirement tables, the test-plan tables
and the sign-off table are copied in at build time from `doc/specification.md` and `doc/verification/testplan.md`,
so this document cannot disagree with them. Prose figures are quoted from the document named beside each one.

## Introduction

### Purpose

This document is the verification plan and report of the BRV32P core: what is verified, by which method, against
which reference, to what criterion, and with what result. It is written for an engineer who must judge whether
the evidence supports the claims made for the core, and for one who will extend the verification.

The human work on this project is the specification and the verification: Brendan Lynskey wrote and maintains the
requirements, chose the verification methods and their pass criteria, and evaluated the evidence. The implementation
was done by agents working under that direction. The value of the project rests on the evidence
described here.

### Scope

| Area | In scope | Out of scope |
|---|---|---|
| Core | Five-stage pipeline, RV32I, M, C, A (one hart), Zicsr, machine-mode traps and interrupts, branch predictors, counters | Privilege modes below machine mode, virtual memory, PMP (not implemented: REQ-ISA-5) |
| Extensions | B (Zba/Zbb/Zbs), Zcb, Zicond, Xbrvdsp, Zbkb/Zbkc/Zbkx, Zknh/Zkne/Zknd, Zkr, GF(2⁸), mod-q | Multi-hart behaviour; a second bus master |
| Memory system | 8 KB two-way I-cache and 2 KB two-way D-cache, the AXI4-Lite fabric, the peripheral window | Gate-level and post-route timing simulation |
| Peripherals | GPIO, UART, timer, secure-boot fuse block and gate | Analogue and board-level signal integrity |
| Board | Board-level behaviour on the Nexys A7 (Artix-7 xc7a100t) at 50 MHz, by the soak and the in-FPGA harness | Power, EM or fault-injection measurement on hardware |
| Security | Timing side channel (cycles) and a simulated power-leakage assessment of the masked ML-KEM Decaps | Silicon: the ASIC figures are tool estimates and are not verification evidence |

The plan follows the terms of IEEE 1012 (verification and validation) where they apply: each requirement has a
verification method (simulation, formal proof, board run or review), an acceptance criterion and a status, and each
result cites its evidence.
The test-plan vocabulary (feature, test, coverage point, sign-off) is the plain industry one defined in
`doc/verification/testplan.md`.

### References

| Reference | Document |
|---|---|
| R1 | `doc/specification.md`: requirements, acceptance criteria, traceability |
| R2 | `doc/verification/README.md`: the layers, what each proves and does not |
| R3 | `doc/verification/testplan.md`: features, tests, coverage, sign-off |
| R4 | `doc/verification/01-formal.md` (V1), `02-random-and-coverage.md` (V2), `03-cocotb-pyuvm.md` (V3), `04-uvm.md` (V4) |
| R5 | `doc/board_soak.md`: the randomised-program soak on the board |
| R6 | `doc/test_harness.md`: the in-FPGA test harness |
| R7 | `doc/constant_time.md`, `doc/leakage_assessment.md`: timing and simulated power side channels |
| R8 | `doc/a_extension.md`, `doc/fmax_study.md`: the A extension's and the multiplier pipelining's verification |
| R9 | `README.md`: "Verification status" and "Bugs found and fixed" |
| R10 | `.github/workflows/`: the CI and nightly jobs |
| R11 | BRV32P-RS (requirements), BRV32P-DS (design), BRV32P-DSH (datasheet): the other documents of this set |
| S1 | The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA (RV32I, M, A, C, Zicsr, Zifencei; scalar cryptography Zk*) |
| S2 | The RISC-V Instruction Set Manual, Volume II: Privileged Architecture (machine mode) |
| S3 | AMBA AXI and ACE Protocol Specification, AXI4-Lite |
| S4 | FIPS 203, Module-Lattice-Based Key-Encapsulation Mechanism (ML-KEM) |
| S5 | Accellera Universal Verification Methodology (UVM) 1.2; IEEE 1800 SystemVerilog |
| S6 | riscv-formal and the RISC-V Formal Interface (RVFI); riscv-tests; Spike (riscv-isa-sim) |
| S7 | IEEE 1012, System, Software and Hardware Verification and Validation |

### Terms and abbreviations

| Term | Meaning |
|---|---|
| Lockstep | Comparing the core's retired instructions with a reference model's, one by one, and failing at the first difference |
| Spike | The RISC-V reference ISA simulator (riscv-isa-sim), used as the independent reference |
| RVFI | RISC-V Formal Interface: one record per retired instruction, read by riscv-formal and by the UVM scoreboard |
| BMC | Bounded model checking: no counterexample exists up to N cycles from reset |
| PDR | Property-directed reachability (`abc pdr`): an unbounded proof |
| SVA | SystemVerilog assertions; here written as immediate asserts that Yosys reads |
| sby | SymbiYosys, the formal front end |
| covtrace | The repository's Rust tool that counts functional coverage from the pipeline traces |
| Mutant | A copy of the RTL with one seeded fault; "killed" when a test fails on it |
| Equivalent mutant | A mutant no legal input can tell from the original |
| Soak | Many random programs run on the board for hours, each checked against Spike |
| TVLA | Test vector leakage assessment: a fixed-versus-random Welch t-test, threshold abs(t) 4.5 |
| V1 to V4 | The four stages of the verification track (formal, random and coverage, unit benches, UVM) |
| CI | Continuous integration (GitHub Actions) |

## Verification strategy

### Layers, and why each exists

No single method shows a processor correct. Each layer below closes a gap the others leave, and each has a stated
limit (R2). The core is checked against references that were not written from its RTL: the ISA specification as
formal properties, Spike as an executable model, and Python models written from the specification tables.

| ID | Layer | Why it exists | Bug class it catches |
|---|---|---|---|
| L1 | Spike lockstep (ISA, directed, ML-KEM) | Every change must keep every instruction architecturally right; the first mismatch is the bug's address | Wrong results, wrong next pc, lost or doubled writes, hazard and forwarding faults the tests reach |
| L2 | riscv-formal on RVFI (V1) | Tests reach only the sequences someone wrote; a proof covers every sequence up to its depth | Corner sequences no test made: odd pc after a hardware-loop set-up, operand reporting, ordering, liveness |
| L3 | SVA proofs with sby (V1) | Protocol rules and the cache's data must hold for every interleaving, not a sample | AXI VALID/READY violations, a cache returning stale data, secure-boot gate and Zkr state rules |
| L4 | Directed tests | A specific behaviour (FENCE.I in a fill, a MAC interrupted in EX) needs a named test that fails if it breaks | Regressions in behaviour that random generation rarely reaches |
| L5 | Random programs and covtrace (V2) | Find what nobody thought of; coverage says which situations the checking has seen | Interactions of hazards, traps and CSR traffic (the `csrw mepc; mret` loss) |
| L6 | Unit benches and the pyuvm D-cache environment (V3) | Check a block at its pins against a model, including inputs the core never sends | Specification differences no program executes (1,633 reserved RVC encodings; `mstatus.MPP`) |
| L7 | Mutation check (V3) | A bench that never fails proves nothing; seeded faults show it can | Weak checkers and coverage holes in the benches themselves |
| L8 | UVM environment (V4) | Interrupts at random times and memory wait states, which the Icarus flows do not drive | Interrupt entry, `mepc`, `mcause`, return, priority and lost-request faults |
| L9 | Board soak | The real bitstream, warm state across programs, billions of instructions | State left by earlier programs (stale branch prediction lost a divide); build-specific faults |
| L10 | Side-channel checks | Correct results can still leak secrets through time or power | Secret-dependent branches (found in `sample_cbd`); transition leakage between shares in the pipeline |

![Verification layers: what each checks against (second line), its stage and where it runs (right), and its result. All are simulation results except the board soak, which was measured on the board. Sources: doc/verification/README.md, testplan.md and 01 to 04; doc/board_soak.md; doc/constant_time.md; doc/leakage_assessment.md; doc/fmax_study.md for the ISA count.](fig/vp_layers.svg)

### The independence argument

A check is only as good as its reference's independence from the design. The plan relies on three references,
each independent of the RTL in a different way:

- **Spike** is the RISC-V community's reference simulator, written by others from the specification, at a pinned
  revision (`fb225a5`, `.github/workflows/ci.yml`). It shares no code or authorship with the core. Its known limit is
  a bug shared by both readings of the specification; riscv-formal, which reads the ISA from its own specs, is
  the cross-check for that.
- **riscv-formal** expresses the ISA as properties on RVFI. It is also third-party. Its limits are stated: the
  multiplier and divider are stand-ins (`RISCV_FORMAL_ALTOPS`; the real units are proved separately, at unit level), the proof is bounded, and the RTL is proved with its
  asynchronous resets rewritten to synchronous ones (`01-formal.md`, section 1).
- **The Python models** of the unit benches are written from the specification tables, not transliterated from the
  RTL (`03-cocotb-pyuvm.md`, section 1). Where the RTL makes a choice the specification leaves open, the bench says
  so. Their stated limit: a model and the RTL written from the same understanding may share a misreading.

Where references disagreed with the core, the disagreement was resolved by the specification, not by the side that
was convenient: Spike was right about reserved compressed encodings and `MPP` (the core was fixed); the core was
legal about a store-conditional that Spike failed at its 5,000-instruction quantum (Spike was patched, R5).

## Verification environments

### Spike lockstep

`tests/isa/run_isa.sh` builds each test, runs it on the core in Icarus (`tests/isa/tb_isa.v`) and on Spike with
`--priv=m --log-commits`, and `tests/isa/lockstep.py` compares the two logs record by record: pc, encoding,
register write and store. Load addresses and CSR writes are not in the core's trace; counter reads are compared by
instruction only, because Spike has no timer. The same flow checks the riscv-tests suites `rv32ui`, `rv32um`,
`rv32uc` and `rv32ua` (the first, second and fourth also assembled with C, so 32-bit instructions straddle words),
the directed tests in `tests/directed/`, the random programs and whole ML-KEM-512 runs. The extensions are
compared against a Spike model of each (`tools/spike_xbrvdsp`). Three tests check themselves because Spike has no
timer or peripherals: `timer_irq`, `dsp_irq` and `periph_uncached`. Every test also writes a per-cycle pipeline
trace that `scripts/pipeview.py` checks against the stage registers and the retire trace.

![Spike lockstep: one ELF runs on the RTL and on Spike and the two are compared at every retirement; the pipeline trace also feeds the pipeline check and covtrace. Simulation (Icarus). Sources: tests/isa/run_isa.sh and lockstep.py; README.md, Verification status; doc/verification/02-random-and-coverage.md.](fig/vp_lockstep.svg)

### riscv-formal

The core exposes RVFI from `rtl/pkg/brv32p_rvfi.vh` in formal builds only; preprocessed RTL with and without it
differs only by the stated fixes, so the port does not reach synthesis (`01-formal.md`, section 2). The checks run
on the core's own memory interface with free inputs under three stated assumptions (load data aligned as the
D-cache delivers it; instruction memory consistent for the multi-instruction checks; a stall bound for liveness).

| Check group | CI depth | Proves |
|---|---|---|
| `insn_*`, 70 RV32I/M/C instructions | 12 | each retired instruction's write, next pc, memory access and trap flag follow the ISA, given its reported operands |
| `reg`, `pc_fwd`, `pc_bwd` | 14 | operand values are the last written; consecutive retirements chain their pcs |
| `causal`, `unique` | 14 | no result depends on a younger instruction; each order number appears once |
| `liveness` (MAXWAIT 1) | 28 | the next instruction retires within the depth under the stall bound |
| `pc_fwd`, `reg`, `pc_bwd`, `causal`, `unique` on their `checks.cfg` harnesses | unbounded (k-induction, length 4, proved lemmas) | the same claims for every reachable state, which implies each check at its full depth (`01-formal.md` sections 5b to 5d) |
| A: LR and nine AMOs (`tests/formal/insns_a`) | 12 | the atomics' retire records (written for this core; riscv-formal has no A specs) |

`tests/formal/run_subset.sh` is the one command; every `fmax-*` pull request must pass it before merge.

The Keccak unit (`kc.*`, REQ-EXT-6) is in these checks as a stand-in, as the multiplier and divider are: under
`RISCV_FORMAL_ALTOPS` its state is one register and `kc.perm` holds MEM for one cycle, so the checks cover the
decode, the hold, write-back and forwarding of the four instructions, and riscv-formal has no specification of their
results (they are custom). The permutation itself is checked by `tests/directed/kc.S` against an independent model,
the FIPS 202 known answers and Spike lockstep. The liveness horizon (31 cycles) holds for the stand-in; in the real
core `kc.perm` holds MEM for 24 cycles, which REQ-INT-6's seventh situation measures.

### SVA proofs with SymbiYosys

The properties are immediate asserts in `tests/formal/sva/`, assume-guarantee style: the neighbours are assumed to
follow the protocol, the block's own outputs are proved.

| Proof | Engine and depth | Claim |
|---|---|---|
| AXI fabric | `abc pdr`, unbounded; BMC 30 | `axi_fabric_props.sv`: VALID and payload held until READY on AR, AW, W; each beat offered once; responses routed to the requester |
| D-cache vs flat memory | k-induction, unbounded (2 and 4 sets, and the built 64 sets: `cache_flat_built.sby`, 2 h 15 min); BMC 11 | `dcache_flat.sby`: any completed load of one tracked word, at any address, returns what memory holds, with the buffered store applied, for any interleaving |
| I-cache vs flat memory | k-induction, unbounded (2 and 4 sets; the built 256 sets did not finish in 3 hours); BMC 16; cover | `icache_flat.sby`: any completed fetch of one tracked word returns what memory holds, unless memory changed there since the last `FENCE.I` or reset; fills, invalidation and resets at any time |
| Divider (real, 33 cycles) | k-induction, unbounded; BMC 34 (protocol); cover | `muldiv_div.sby`: the result is the RISC-V quotient or remainder for any operands, with division by zero and overflow; floor division follows by the division theorem |
| Multiply, 32 bits, in the core | `prove` (any state), one task per operation, bitwuzla; Yices agrees | `mul_core.sby`: the core's own multiply lines (no stand-ins) give MUL, MULH, MULHSU, MULHU as riscv-formal defines them for all 32-bit operands; five seeded faults caught (`mul_mutants.sh`) |
| Multiply operand extension and half select | BMC at 8 bits; exhaustive simulation at 12 and 16 bits | `mul_select.sv`: the same lines with the width a parameter (kept; the 32-bit claim now rests on `mul_core.sby`) |
| Caches, per-set frame | k-induction, depth 1, any state; built sizes (tags and data), 2 sets (with valid and LRU) | `cache_frame.sby`: an access to another set leaves set t as it was; three seeded faults caught. The step of the per-set argument (`01-formal.md`) that is proved |
| Fuses, gate, Zkr | unbounded, in CI (`ci-formal.yml`) | the gate and fuse rules; Zkr's sticky `DEAD` state and seed access rules |
| mod-q finish (`mq_finish.sby`) | exhaustive over 2⁴⁹ inputs | the rewritten pipelined finish equals the series form (`doc/fmax_study.md`) |

### The random generator and covtrace

`tests/random/gen_random.py <seed> [blocks]` is a small generator of the repository's own (about 250 lines): one
seed gives one program of weighted blocks (`arith`, `chain`, `mem`, `branch`, `rvc`, `csr`, `trap`, and `amo` for
the A extension), forward-only control flow with counted loops, its own trap handler, and the standard pass
sequence. Each program runs in lockstep with Spike exactly as the ISA tests do. riscv-dv was tried and is not in the
regression: it runs, but takes about 0.1 s per instruction, and its programs could not run in lockstep until the
`MPP` fix (`03-cocotb-pyuvm.md`, section 2).

`tools/covtrace` (Rust, no dependencies) reads the `+pipe=` traces and counts six bin sets: `value`, `fwd`,
`stall` (stalls and flushes), `branch`, `trap`, and `cache` (added in V3: hit, miss, evict, uncached x load, store,
plus instruction-cache misses). `--holes` lists every empty cell.
`tools/covtrace/crosscheck.py` recounts the same traces in Python with no shared code; the two agree on every trace
tried.

### cocotb and pyuvm unit benches, and the D-cache environment

Eleven cocotb benches (`tests/units/`) put one block each against a Python model, with Hypothesis-drawn stimulus mixing
edge values and uniform draws, and declared coverage bins that fail the bench if any stays empty.

| Bench | Unit | Stimulus | Bins |
|---|---|---|---|
| `test_alu.py` | `alu.v` | 3,100 vectors, all 11 operations, unused op codes | 23 |
| `test_muldiv.py` | `muldiv.v` (divider) | 300 divisions, by zero, overflow, `hold`, `kill` at four points | 13 |
| `test_decoder.py` | `decoder.v` | 4,400 words; every documented extension encoding legal and its near misses illegal | 90 |
| `test_rvc.py` | `compressed_decoder.v` | all 49,152 compressed encodings | 39 |
| `test_hazard.py` | `hazard_unit.v` | 7,500 vectors: forwarding, load-, mul- and CSR-use, flushes | 22 |
| `test_csr.py` | `csr.v` | 30,000 cycles against a cycle-accurate model | 64 |
| `test_zb.py` | `zk_unit.v` (B extension, Zicond) | every Zba, Zbb, Zbs and Zicond instruction against a Python model, on operand corners | 51 |
| `test_bp.py` | `branch_predictor.v` | the default predictor (256-entry BHT, 64-entry BTB, 4-entry return stack) against a clocked model | 21 |
| `test_gpio.py` | `gpio.v` | registers, synchroniser, rising-edge interrupt, write-1-to-clear (including an edge in the clock of a clear) against a cycle model | 18 |
| `test_timer.py` | `timer.v` | prescaler, compare match, auto-reload, write-1-to-clear (including a clear in the clock of a match) against a cycle model | 30 |
| `test_uart.py` | `uart.v` | 8N1 transmit, receive with good, bad-stop and glitch frames, overrun, divider 2 to 11, against a cycle model | 27 |

The D-cache environment (`tests/pyuvm/`) is a UVM-structured pyuvm testbench around the real `dcache.v` behind the
real `axi_interconnect.v`: a CPU agent with random hold, two reactive AXI4-Lite slave agents (memory, and a
peripheral model with read side effects), and a scoreboard with a flat memory model, a shadow of the LRU
replacement policy (every miss must be followed by exactly four reads of that line, every hit by none) and a
write-through check. It has 56 coverage bins in eight groups and runs at 4 sets (frequent evictions) and at the
shipped 64.

### The UVM 1.2 environment in xsim

A UVM 1.2 environment around the whole SoC, in Vivado xsim 2025.2 (`tests/uvm/`, R4 `04-uvm.md`). The DUT is the
board SoC with one module swapped: the SRAM, for `axi_sram_uvm.sv`, which adds random wait states. Agents drive what
a board drives: a program loader, a memory wait-state agent, and an interrupt agent that pulses a GPIO pin at
constrained-random times; the timer is re-armed from a random period table. The scoreboard reads RVFI and compares
every program instruction with Spike's commit log for the same ELF, and checks every interrupt's entry, `mepc`,
`mcause`, return and that no request is lost. Spike cannot take an interrupt at a chosen instruction, so the
handlers' own instructions are checked against architectural rules rather than Spike.

![The UVM 1.2 environment: four agents, a scoreboard backed by Spike's commit log, and the covergroups, around the SoC with only the SRAM model swapped. Simulation (Vivado xsim), local only: the GitHub runners have no Vivado; logs in tests/uvm/logs/. Source: doc/verification/04-uvm.md.](fig/vp_uvm.svg)

### The mutation framework

`tests/units/mutate.py` copies one RTL file, applies one seeded fault from `tests/units/mutants.py` (a dropped sign,
swapped bits, a removed guard, a reversed priority, a changed constant), runs that unit's bench on the copy and
records killed or survived; the unmutated RTL must pass first and `rtl/` is never touched. The UVM bench has its own
nine interrupt and instruction mutants (`tests/uvm/run_mutants.sh`), and each extension's directed tests were
checked against mutants listed in its document (`doc/a_extension.md`: 11 of 11; `doc/fmax_study.md`).

### The board soak and the in-FPGA test harness

The soak (R5) runs constrained-random programs on the Nexys A7 at 50 MHz with no new bitstream per program: a loader
in the boot ROM receives each program over the UART (CRC-checked frames), runs it and returns a 96-word signature
(registers, `mscratch`, a 64-word buffer) and 14 event-counter deltas. The host runs Spike on the same program and
compares signatures. About 70% of programs run with a pseudo-random machine timer whose handler saves every
register, so a correct core's signature equals Spike's, which takes no interrupts. Eight configurations: `mixed`,
`alu`, `mem`, `branch`, `div`, `rvc`, `csr`, `amo`. A failing program is replayed from its seed in simulation, on the
bare core in lockstep and on the board top level (`board/soak/replay.sh`).

The in-FPGA harness (R6) is the board-side counterpart of a testbench, a build option (`HARNESS_EN`): switch and
button override, soft reset and hold, an atomic snapshot of the outputs and 15 performance counters. One client
(`board/harness/harness.py`) drives either the board or the Icarus simulation of the board top level, so
`tests/harness/test_shared.py --target sim|board` runs the same tests on both, with a table of permitted
differences (R6, "Permitted differences"); any other difference is a defect.

### Side-channel assessment

| Assessment | Method | Where |
|---|---|---|
| REQ-SEC-4, cycles | Decaps cycles for valid and tampered ciphertexts must have zero spread; a deliberately leaky compare must spread, so the test can fail | CI (`ci-mlkem.yml`, `const-time`); board, 6 keys |
| REQ-SEC-7, TVLA | TVLA on simulated traces from a Hamming-distance and Hamming-weight model of the RTL's register toggles, placeholder noise; unmasked and broken-mask builds must fail; null runs must pass | Local (Verilator; a heavy job) |

### Performance: benchmark runs

Performance is specified by industry-standard benchmarks at the fixed 50 MHz board clock (REQ-PERF-1 to 4), so it is
verified by running the benchmarks and counting cycles, not by timing analysis. The board clock itself is a timing
requirement (REQ-FPGA-2, met in every board build; REQ-FPGA-5, the +0.5 ns margin, met: every board build has at least +0.5 ns (5 Dec 2026, main f6206cd, Vivado tool estimates, one run each): board top +1.238 ns, soak +1.397 ns, STFT +1.885 ns, STFT with the test harness +1.620 ns, dashboard with the test harness +1.937 ns, ML-KEM +1.238 ns (the board top's netlist with another program) and secure boot +0.907 ns), checked from each
build's Vivado report.

| Requirement | Method | Status |
|---|---|---|
| REQ-PERF-1, CoreMark/MHz | CoreMark under EEMBC's rules in RTL simulation, its CRC validation passing, then on the board with the same cycle counts | 2.66 CoreMark/MHz at `-O2` and 3.01 at `-O3 -funroll-loops` (8 KB I-cache and call and return prediction, 3 Dec 2026; 2.56 and 2.91 before call and return prediction, 2.53 and 2.73 with the 2 KB I-cache), validation passing, Spike lockstep, in simulation. Met: On the board (Nexys A7, 50 MHz, B build, 2,000 iterations): 2.73 at `-O2` and 3.12 at `-O3 -funroll-loops`, validated, with the board's cycle count equal to the simulation's (5 Dec 2026); Embench 0.807 per MHz on the board, 19 of 19 pass, every benchmark's cycles equal to the simulation of the same program (6 Dec 2026) (`doc/industry_benchmarks.md`) |
| REQ-PERF-2, Embench-IoT | The Embench scorer's speed and size scores for the default build | Met: speed 0.78 per MHz (8 KB I-cache and call and return prediction; 0.75 before call and return prediction, 0.59 with the 2 KB I-cache), size 1.20, 19 of 19 programs pass their own checks (simulation; `doc/industry_benchmarks.md`) |
| REQ-PERF-3, ML-KEM-512 Decaps | `tests/bench/run_kem.sh` in lockstep with Spike, run in CI (`ci-mlkem.yml`) | Met: 163,523 cycles in the fastest build (Xbrvdsp with B and the Keccak instruction; 164,293 without B; RTL simulation, 8 KB I-cache and call and return prediction, lockstep with Spike, 14 Dec 2026); 425,600 with the scheduled software Keccak (597,809 before the word-wise sampling and encoding loops, 761,315 with the Keccak in C), 179,576 with the 2 KB I-cache and the instruction; under the 888,653 minimum and the 428,167 target. On the board (14 Dec 2026, board measurement) the software-Keccak build, the code of the 425,600 figure and not the build with the instruction: Decaps 426,789, equal to the cycle to RTL simulation of that program (`doc/kem_demo.md`) |
| REQ-PERF-4, no unrecorded slowdown | A CI job that compares every kernel's cycles with a committed baseline | Met: `tests/bench/check_cycles.py` against `tests/bench/cycle_baseline.json`, 70 kernels, in `ci.yml` (6 Dec 2026) |

## Features and testpoints

The test plan's feature table follows, copied from `doc/verification/testplan.md` at build time. Status words:
**closed** (checked, evidence in the repository), **partial** (checked with a stated gap), **open** (not checked yet).

@@table doc/verification/testplan.md "1. Features, tests and coverage" 1@@

Where each stage's checks are described:

@@table doc/verification/testplan.md "2. Where the checks come from" 1@@

## Coverage model

### Functional coverage

Functional coverage is collected at three levels, each with its empty cells listed rather than hidden.

| Source | Model | Size | Result |
|---|---|---|---|
| covtrace (all Icarus runs) | six bin sets crossed from the pipeline trace | 167 cells across branch, cache, fwd, stall, trap, value | see Figure 4; every set at or above 80% |
| Unit benches | declared bins per bench (`Cover`), D-cache `DcacheCoverage` | 455 bins (399 unit, 56 cache) | 455 of 455 |
| UVM `brv32p_cov` | `cg_instr` (class x hazard), `cg_irq`/`cg_irq_res` (cause x instruction before and after, five situations), `cg_mem` | 126 bins | 104 of 126: a stated gap |

![Functional coverage from the pipeline traces (covtrace): share of cells hit per bin set by the directed tests, the ISA tests, 40 random seeds and all together; labels give the cells hit by all sources. Simulation (Icarus). Source: doc/verification/02-random-and-coverage.md, section 3 (tests/random/logs/coverage_tables.txt).](fig/vp_coverage.svg)

The 22 empty UVM bins are listed in `tests/uvm/logs/coverage_report.md`. Most are `jalr` crosses (the generator
emits few register jumps), loads whose base was just loaded, and some CSR-use pairs: generator constraints to add,
not claims about the core. Unreachable bins are excluded with the reason in the source (an interrupt cannot follow a
trapping instruction; a program `mret` cannot be the resumed instruction). The D-cache bin "evict the line just
stored to" is unreachable under LRU and was replaced by a reachable one with the same intent.

### Code coverage

**Code coverage (line, branch, toggle, FSM) is not collected.** The simulators in the regression are Icarus, which
has none, and Verilator for lint; xsim runs under the Basic licence, which refuses `xcrg`, so even the UVM
covergroups are merged from mirrored counters (`cov_merge.py`). Closure is argued instead from functional coverage,
from the mutation kill rate (a fault in logic that no test reaches survives), and from the exhaustive unit benches
(all 49,152 compressed encodings).

### What is not measured

| Not measured | Consequence |
|---|---|
| Code coverage of any kind | Dead or unreached RTL is found only through surviving mutants |
| Coverage of the soak | The soak reports event-counter rates per 1000 instructions, not bins |
| Coverage of the riscv-formal proofs | Vacuity is guarded by choosing depths above the pipeline latency, not by cover statements for every check |
| Interrupts in Icarus runs | No interrupt agent there; interrupts are covered only in the UVM bench (local) and by the soak's timer |

## Sign-off

### Staged criteria and status

The verification track is staged; a stage is signed off when every one of its rows meets its threshold, and a row
that does not is a stated gap, not a rounding (R3).

| Stage | Adds | Exit criteria (from the sign-off table) |
|---|---|---|
| V1 | riscv-formal on RVFI; SVA proofs of the fabric and D-cache | the fast subset passes all checks; the fabric proof passes unbounded; the D-cache proof passes to its stated depth |
| V2 | constrained-random programs in lockstep; covtrace coverage | 100% of 40 fixed seeds; at least 80% of cells per bin set, every empty cell listed |
| V3 | unit benches with models and bins; the D-cache environment; mutation; cache events in the trace | 100% of tests pass; every declared bin hit; at least 90% of mutants killed per block, every survivor explained; at least 100 checked evictions under load (REQ-MEM-3); the nightly numbers published |
| V4 | UVM 1.2 around the SoC: interrupts, wait states, per-retirement Spike comparison | 100% of the 8 x 7 runs pass with no scoreboard mismatch; every reachable bin hit, every empty bin listed |

Status against the criteria:

| Stage | Status | Open item |
|---|---|---|
| V1 | Signed off, bounded | The full-depth riscv-formal run (`run_subset.sh deep`) was not made; the D-cache proof is bounded at depth 11 |
| V2 | Signed off | None against its criteria |
| V3 | Signed off | The scheduled nightly runs; its results are on the `nightly-results` branch (latest 6 Dec 2026) |
| V4 | Signed off except coverage | Mirrored coverage 104 of 126; the 22 empty bins are listed: **gap** |

The sign-off table, copied from the test plan:

@@table doc/verification/testplan.md "3. Sign-off" 1@@

### Verification requirements

The verification requirements, from the specification, with their status:

@@table doc/specification.md "Verification requirements" 1@@

REQ-VER-2 is met: under its criterion as reworded on 9 Dec 2026 every riscv-formal check needs a committed pass at its full `checks.cfg` depth, and run 48812704778 has one for every check (and run 49284822236, 14 Dec 2026, with `reg`, `pc_bwd`, `causal` and `unique` proved unbounded as well) (`pc_fwd` proved unbounded, which implies depth 30; `liveness` at its derived horizon of 41); both caches are proved at their built sizes, the bus by PDR, the divider unbounded and the 32-bit multiply for all operands. REQ-VER-4 is met:
the directed tests kill 11 of 11 seeded RTL faults (`tests/mutants/`, run nightly); the benches' own mutation check
(REQ-VER-7) is reproducible and is met.

## Results summary

| ID | Measure | Result | Kind | Source |
|---|---|---|---|---|
| K1 | ISA and directed tests in lockstep with Spike | 187 of 187, 3 not applicable (main's CI, 6 Dec 2026) | simulation | `tests/isa/run_isa.sh` |
| K2 | riscv-formal fast subset | 76 of 76 checks (28 Nov log); 86 of 86 with the A-extension specs; 115 of 115 with the B-extension specs (3 Dec) | proof, bounded | `01-formal.md`, `doc/a_extension.md` |
| K3 | AXI fabric properties | pass, unbounded (`abc pdr`, 15 s) | proof | `01-formal.md` |
| K4 | D-cache against flat memory | pass, BMC depth 11 | proof, bounded | `01-formal.md` |
| K5 | Random programs in lockstep | 40 of 40 seeds per pull request, 300 nightly; with the A extension 300 of 300 seeds | simulation | `02-random-and-coverage.md`, `doc/a_extension.md` |
| K6 | Unit benches and D-cache environment | 43 of 43 tests; 455 of 455 bins | simulation | `03-cocotb-pyuvm.md` |
| K7 | Eviction under load (REQ-MEM-3) | 483 evictions in 622 accesses, 581 held, all checked | simulation | `03-cocotb-pyuvm.md` |
| K8 | Mutation check | 255 of 262 killed (97%); the 7 survivors are equivalent | simulation | `03-cocotb-pyuvm.md` |
| K9 | UVM regression | 56 of 56 runs; 72,086 instructions compared with Spike; 1,164 interrupts checked (677 timer, 487 external, 59 nested) | simulation, local | `04-uvm.md` |
| K10 | UVM mutants | 8 of 9 killed; M4 probably equivalent (an argument, not a proof) | simulation, local | `04-uvm.md` |
| K11 | Board soak | 431,759 programs, 21.7 billion instructions, 19.54 million interrupts; 0 mismatches in the seven configurations without the A extension, 0 hangs | measured on the board | `doc/board_soak.md` |
| K12 | Board soak, A extension | about 54,000 programs, 12 mismatches, all a Spike reservation artefact (shown for 11 with a patched Spike; the 12th shows the same pattern) | measured on the board | `doc/board_soak.md` |
| K13 | In-FPGA harness | 76 of 76 unit checks; on the board, 60 of 60 soak programs through the harness | simulation and board | `doc/test_harness.md` |
| K14 | Constant-time Decaps | spread 0 cycles (reference C and Xbrvdsp, simulation); equal valid and tampered for 6 keys on the board (Xbrvdsp); leaky variant spreads 7,359 | simulation and board | `doc/constant_time.md` |
| K15 | TVLA, masked Decaps after share separation | largest abs(t) 3.9 (decode; 3.6 when re-run on 10 Dec 2026) and 3.5 (compare of shares), threshold 4.5; before the fix 18.8 and 199.3; second order fails (31.5) as expected; added 10 Dec 2026: masked Keccak round 3.4, the re-encryption's interval check 3.4, masked sampling 3.0, their broken builds 61.1, 45.8 and 8.0; added 11 Dec 2026: the sponge absorb 4.4, squeeze 3.5, key choice on shares 2.6 and refresh of `z` 3.2, their broken builds 65.5, 80.9, 36.4 and 27.9; added 13 Dec 2026: the key load from share records 4.0 (7.0 before the refresh fix), the sampling as `cbd_poly` 3.1, the absorb with the harness's cache warm-up 3.6 (no trace dropped), broken builds 55.6, 10.4 and 61.7 (HD model) | simulation (model) | `doc/leakage_assessment.md` |

Five of the seven mutation survivors (R4, `03-cocotb-pyuvm.md`, section 4) each change nothing visible at the block's pins:

| Unit | Mutant | Why it is equivalent |
|---|---|---|
| muldiv | `restart_while_active` | the stall holds EX, so the core never starts a second division while one is busy |
| dcache | `fill_ignores_wbuf` | a fill starts only when the write buffer is empty, and the stalled core cannot add a store during it |
| dcache | `tag_early` | the way stays invalid until the last word of the fill, and the core is stalled meanwhile |
| dcache | `store_hit_wbuf_gate` | the core repeats the refused store with the same data before any load can look |
| csr | `ro_form_mstatus_mret` | a read of `mstatus` beside an `mret` gives `nv[7]` = the stored MPIE bit, the value `mret` would use anyway |

### Bugs found and fixed

![Bugs found and fixed, by the method that found them (28 in all). Not counted: two test-harness bugs (README), the Spike reservation artefact the soak found (not a core bug), and two defects in the in-FPGA harness's tests and client (doc/test_harness.md). Sources: README.md, Bugs found and fixed; doc/board_soak.md; doc/verification/04-uvm.md, section 8.](fig/vp_bugs.svg)

Each bug was fixed in its own commit, with the failing test first where possible (R9). The later ones, by method:

| ID | Found by | Bug | Root cause | Test that now catches it |
|---|---|---|---|---|
| B1 | riscv-formal (V1), `insn_beq` and five other branch checks at depth 12 | `lp.sets` with an odd register value ran on at an odd pc with no trap | the hardware-loop start address kept bit 0 | the six branch checks |
| B2 | SVA (V1), fabric properties, BMC step 4 | the AXI fabric kept AW/W VALID after the handshake and withdrew an AR before READY | VALID held for the whole write state | `axi_fabric_props.sv` |
| B3 | Random streams (V2), seed 1 | a CSR write just before `mret` was lost; the handler looped | the CSR priority chain dropped the write when `mret` was in EX | `tests/directed/csrw_mret.S` |
| B4 | Unit bench (V3), `test_rvc.py` | 1,633 reserved compressed encodings did not trap | reserved forms expanded rather than flagged | `tests/rvc_reserved/`, `rvc_reserved.S` |
| B5 | Unit bench (V3), `test_csr.py` | `mstatus.MPP` read 0 on a machine-mode-only hart | `mstatus` masked to MIE and MPIE | `tests/directed/mstatus_mpp.S` |
| B7 | Fmax counter rework (checking that counter reads were exact), `test_csr.py`, `csr_counters_exact.S` | every CSR instruction wrote back to the CSR, including a plain `csrr`: a read of `mcycle` lost a cycle, a read of `minstret` the instruction retiring that cycle, and a `csrr` of a low half in the cycle it wrapped left the high half one too high | `csr_en` did not tell a read from a write; Spike lockstep masks counter reads | `tests/directed/csr_counters_exact.S`, the CSR bench and its read-only mutants |
| B6 | Board soak | a stale branch prediction on a divide lost the divide | a non-branch mispredict flushed EX while the divider held it | `tests/directed/btb_alias_div.S` |
| B7 | Pipeline-trace review | FENCE.I lost during an I-cache fill | the I-cache ignored `invalidate` in that state | `directed/fence_i_fill` |
| B8 | Writing the QEMU model | peripheral registers were cached | the D-cache treated the peripheral window as SRAM | `directed/periph_uncached` |

The two earlier review passes found 19 more (4 by making the directed testbench honest, 15 by the ISA tests in
lockstep with Spike), listed in the README. The UVM environment found no RTL bug; its mutants show it could. The soak
found one further discrepancy that was the reference's, not the core's: Spike drops a single hart's load reservation
every 5,000 instructions, a legal but non-deterministic behaviour, now patched for comparison
(`tools/spike_patches/`).

## Regression and CI

| Workflow | Trigger | Jobs |
|---|---|---|
| `ci.yml` | every push and pull request | ISA and directed tests in lockstep with Spike; all 49,152 compressed encodings; Zkr bench; the five branch-predictor kinds; DSP benchmarks; CPI breakdown and counters cross-check; secure boot; cache-model smoke; SoC testbenches (Verilog and cocotb); in-FPGA harness (unit, top level, one test on the simulation target); Verilator lint; site up to date; random streams, 40 seeds plain and 40 with the A extension, and covtrace with its Python cross-check; FreeRTOS on the RTL and on the QEMU model |
| `ci-formal.yml` | push and pull request touching `rtl/` or `tests/formal/`; nightly 04:17 UTC | SVA proofs (AXI fabric, secure-boot fuse and gate, Zkr, D-cache); riscv-formal fast subset |
| `units.yml` | push and pull request touching `rtl/`, `tests/units/`, `tests/pyuvm/` | the eleven unit benches; the D-cache environment at 4 and 64 sets; exercise stubs must fail |
| `ci-mlkem.yml` | push and pull request touching the RTL, the benchmark sources or `tests/leakage`; nightly | ML-KEM-512 in lockstep with Spike (both back ends, three Keccak variants; the Keccak-64 jobs run on Verilator on pushes and pull requests, Icarus at night); masked Decaps; masked Decaps on the core over the test vectors (`tests/leakage/run_vectors_core.sh`, Verilator); constant-time Decaps cycles including the leaky variant that must differ. The masked jobs run on Verilator (5 and 3 minutes a job; 2 h 27 min and 1 h 19 min on Icarus) on pushes and pull requests, and on Icarus at night and for one masked constant-time case on every push; the other jobs run on Icarus |
| `nightly-random.yml` | nightly 03:17 UTC | 300 random programs (120 blocks each) and 100 with the A extension; harness STFT check, 1000 reads under the stream, soak smoke |
| `nightly-verif.yml` | nightly 03:47 UTC | unit benches, D-cache at two sizes, the mutation check; numbers kept on the `nightly-results` branch for the site |

**Local only:** the UVM regression (xsim needs Vivado, which the GitHub runners do not have; about 20 minutes, its
logs are committed under `tests/uvm/logs/`); the UVM mutants; the full-depth riscv-formal run; the TVLA leakage
assessment (a Verilator build per window); every Vivado build; and the board soak and board runs, which need the
board. Each local result is committed with its log and named as local wherever it is quoted.

## Gaps, risks and next steps

| ID | Gap | Risk | Next |
|---|---|---|---|
| G1 | No code coverage; no commercial simulator (xsim Basic licence refuses `xcrg`) | Unreached RTL is invisible except through surviving mutants | Next: collect line and toggle coverage with Verilator `--coverage` on the ISA and random regressions, and report the unreached lines |
| G2 | riscv-formal at full depth (`formal-full.yml`): run 49284822236 (14 Dec 2026, main e6dbdb1): 122 of 122 pass (the 115 riscv-formal checks and the 7 cache proofs at their built sizes): the 109 `insn` checks and `liveness` at their `checks.cfg` depths, `pc_fwd`, `pc_bwd`, `causal`, `reg` and `unique` unbounded; the run is on main before the Keccak instruction (PR #150), so it does not cover the design with the Keccak unit, which the `CI, formal` run 49323673595 on the merge of that PR proves at CI depth, `reg`, `pc_bwd`, `causal` and `unique` unbounded included (green); before it, run 48812704778 (11 Dec 2026, main 882f17a) passes all 115 checks, 114 at their `checks.cfg` depths (`liveness` at its derived horizon of 41) and `pc_fwd` proved unbounded (k-induction with proved helper invariants on riscv-formal's own harness, which implies the check at depth 30; `pc_fwd` at depth 30 as a bounded check did not finish with three solvers). The cache proofs are unbounded at 2 and 4 sets and at the built sizes (D-cache 64 sets; I-cache 256 sets with the valid and LRU memories mapped to flip-flops in the proof script) | The instruction checks and `liveness` remain bounded at their stated depths (since 14 Dec 2026 `reg`, `pc_bwd`, `causal` and `unique` are unbounded too); the units are stand-ins in the core checks and proved on their own | Next: none for this requirement; the helper invariants run in CI so a core change that breaks them is seen |
| G3 | Core checks use stand-ins for the product and quotient; the real units are proved at unit level (divider unbounded; multiply extension and half select at 8 bits, exhaustive at 12 and 16), and the composition is an argument | A 32-bit multiply fault that does not show at 16 bits; a pipeline fault that needs the real 33-cycle division | Covered also by lockstep, the divider bench and ML-KEM runs. Next: a 32-bit multiply proof (the core check `insn_mul` with the real multiplier did not finish in 2 hours) |
| G4 | SC.W has no riscv-formal spec | Its result depends on the reservation, which the retire-stream specs do not model | Covered today by `rv32ua`, the `amo_*` tests, random AMO streams and the soak. Next: a spec with a reservation model |
| G5 | CSR checks `csrw`, `csrc_*` and the `imem`/`dmem` checks not run | CSR side effects proved only by test | Next: per-CSR RVFI ports |
| G6 | I-cache: proved against a flat memory since 8 Dec 2026 (unbounded, 2 and 4 sets), but no simulation environment of its own | A fault seen only at the built size (256 sets), or one outside the proof's core-side assumptions | Next: a pyuvm agent for it |
| G7 | Closed 6 Dec 2026: `directed/gpio_irq` runs in the ISA suite in CI (REQ-INT-4 Met) | — | — |
| G8 | UVM bench is local only, coverage 104 of 126 | Interrupt checking is not repeated on each change | Next: generator constraints for the 22 holes; a nightly run on a machine with Vivado |
| G9 | riscv-dv not in CI | Generator blind spots of the in-house generator are not cross-checked | Next: the drafted nightly pygen batch of about ten programs |
| G10 | No PMP, no lower privilege modes | Out of scope by REQ-ISA-5; no checks exist | Next: specify and verify them with REQ-SW-4 (Linux), which needs them |
| G11 | One reference (Spike) for most dynamic checks | A misreading shared by Spike and the core passes lockstep and the soak | Mitigated by riscv-formal and the specification-derived unit models. Next: a second reference model for the random streams |
| G12 | Closed 6 Dec 2026: the directed-test mutants are committed and run nightly (REQ-VER-4 Met, 11 of 11) | — | — |
| G13 | Leakage assessment simulated only, placeholder noise, no glitches | A model pass is not a claim about silicon | Next: board captures with the sensor path (REQ-SEC-7) |
| G14 | The soak's generator omits Xbrvdsp, Zk and peripherals | Board-only faults in those paths are not exercised by the soak | Next: extension blocks for `gen_soak.py`, checked against the Spike models |
| G15 | Embench is not compared with Spike instruction by instruction (its own result checks pass, in simulation and on the board) | A wrong result in a benchmark outside the 19 checks would go unseen | — (the cycle gate of REQ-PERF-4 is in CI since 6 Dec 2026) |

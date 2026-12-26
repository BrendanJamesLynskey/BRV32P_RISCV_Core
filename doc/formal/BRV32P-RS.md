---
title: BRV32P Requirements Specification
docnum: BRV32P-RS
revision: 1.23
date: 2026-12-26
status: Released
abstract: The requirements of the BRV32P RISC-V core and its SoC, in the layout of ISO/IEC/IEEE 29148. Each of the 89 requirements has an identifier, an acceptance criterion, a verification method and a status, and the traceability table links each one to its evidence in the repository, including what ran on the FPGA board. The requirement, traceability and rationale tables are copied at build time from doc/specification.md, the maintained specification, so this document cannot disagree with it. Performance is specified by industry-standard benchmarks at the fixed 50 MHz board clock. 78 requirements are met, 3 partly met and 8 pending, and none is not met; each open one is listed with what comes next.
---

## Document control

| Item | Value |
|---|---|
| Document | BRV32P-RS, Requirements Specification |
| Product | BRV32P core and SoC, repository `BRV32P_RISCV_Core` |
| Owner | Brendan Lynskey |
| Source | `doc/formal/BRV32P-RS.md`; the requirement, traceability and rationale content is copied from `doc/specification.md` when the document is built |
| Build | `tools/docs/build_docs.py`; `site/docs/manifest.json` holds a hash of every source, so CI detects a PDF that was not rebuilt after its sources changed |
| Companion documents | BRV32P-DS Design Specification, BRV32P-VP Verification Plan, BRV32P-DSH Datasheet |

| Revision | Date | Description |
|---|---|---|
| 1.0 | 2026-12-03 | First issue of the formal document set. |
| 1.1 | 2026-12-07 | Compliance summary recounted: 65 met, 10 partly met, 0 not met, 7 pending (REQ-PERF-1, REQ-PERF-4, REQ-INT-4, REQ-FPGA-5 and REQ-VER-4 now met, from the evidence cited in `doc/specification.md`); no requirement or criterion changed. |
| 1.2 | 2026-12-07 | REQ-SEC-5 now met: the NIST SP 800-90B tool run on raw bits from the board (`doc/entropy_source.md`); compliance summary recounted to 66 met, 9 partly met, 0 not met, 7 pending; no requirement or criterion changed. |
| 1.3 | 2026-12-08 | The owner's decisions on the specification review of 6 Dec (`doc/specification_review.md`), all recommendations: numbered sub-criteria with one traceability row each for REQ-ISA-3, REQ-SEC-5 and REQ-SEC-6; the Privileged Architecture version named (20211203, 1.12, Machine mode); a depth of at least 12 in REQ-ISA-4; REQ-ISA-5 given a `misa` check and counted as Met (the status "Met (as scoped)" is gone); sizes and write-through added to REQ-UA-4; REQ-EXT-1b and REQ-PERF-1g split out; REQ-MEM-3, REQ-FPGA-3, REQ-SEC-7, REQ-VS-3, REQ-VS-5, REQ-VS-6, REQ-SW-4 (Linux without an MMU), REQ-PERF-4, REQ-VER-4, REQ-VER-6 and REQ-VER-7 reworded; REQ-FPGA-5 owns the 50 MHz timing and six requirements cite it; REQ-MEM-4, REQ-INT-5 and REQ-INT-6 added. Compliance summary recounted: 68 met, 11 partly met, 0 not met, 8 pending (87 requirements); no existing requirement changed status. |
| 1.4 | 2026-12-08 | The tests RS 1.3 left owed, written and passing, and `misa` bit 23: REQ-UA-4 (cache sizes and associativity counted with the performance counters, write-through read from the SRAM array), REQ-MEM-4 (unit benches with models and seeded faults for the timer and the UART), REQ-INT-5 (the peripherals' and the caches' reset state) and REQ-INT-6 (interrupt latency measured in six situations, with a bound of 60 cycles overall and one per situation, from the first measurement, guarded in CI) each pass the criterion as written and are now Met; REQ-INT-6's criterion states a number for the first time (a new bound, RTL simulation). `misa` reads `0x40801107` (X, bit 23, set; was `0x40001107`). Compliance summary recounted: 72 met, 8 partly met, 0 not met, 7 pending (87 requirements). |
| 1.5 | 2026-12-08 | The timer's clear-versus-match race fixed (a write of 1 to the status register in the clock of a new match no longer loses it; REQ-MEM-4's rationale no longer carries the limitation; the timer bench's stimulus includes that clock, with a directed test and a seeded fault of the old ordering that is killed), the mutation totals recomputed by running the flow (REQ-VER-7: 255 of 262 killed in twelve blocks, was 211 of 218; the criterion unchanged and met), and BRV32P-DS and BRV32P-DSH revised to 1.1. No requirement changes status: 72 met, 8 partly met, 0 not met, 7 pending (87 requirements). |
| 1.6 | 2026-12-08 | Evidence only: the log of the default CoreMark build (REQ-PERF-1), committed empty before, is the full UART output of a board run with a bitstream of main 1aea143 (the timer fix built in): 733,268,848 ticks, the same as on 5 Dec 2026, validated (board measurement, 8 Dec 2026; setup slack +1.173 ns, tool estimate). No requirement changes status: 72 met, 8 partly met, 0 not met, 7 pending (87 requirements). |
| 1.7 | 2026-12-08 | Evidence wording only: REQ-VER-5 quotes the unit-bench totals recomputed after the GPIO, timer and UART benches were added (21 tests and 451 coverage bins with the cache environment, was 15 and 376). The seeded-fault gate for the directed tests (REQ-VER-4) is repaired: its mutant of the mispredict expression applied to one of two copies of the text and was refused, so the nightly gate reported 10 of 11; it now applies to both and 11 of 11 are killed. No requirement changes status: 72 met, 8 partly met, 0 not met, 7 pending (87 requirements). |
| 1.8 | 2026-12-08 | REQ-ASIC-2 now met: the ASAP7 area is stated in kGE, about 127 kGE (11,116.36 µm² of standard cells divided by the `NAND2x1_ASAP7_75t_R` cell, 0.08748 µm², read from the pinned flow's library; tool estimate), beside sky130's about 190 kGE; the criterion is unchanged and names no build, and the figures are for the 2 KB I-cache build put through the flow (the 8 KB default has not been). REQ-VER-5's text says eleven unit benches (was eight); a coverage-bin check in CI (`tests/regress/check_bins.py`) fails if a bin is unhit or the quoted 451 differs from the sum. Compliance summary recounted: 73 met, 7 partly met, 0 not met, 7 pending (87 requirements). |
| 1.9 | 2026-12-08 | Formal evidence only, no status changed: a proof for the instruction cache against a flat memory, across fills, `FENCE.I` and reset; both cache proofs unbounded (k-induction with lemmas, 2 and 4 sets); the real divider proved unbounded and the multiply's operand extension and half select proved at 8 bits and simulated exhaustively at 12 and 16 bits, at unit level; the riscv-formal check with the real multiplier did not finish in 2 hours. REQ-ISA-4 and REQ-VER-2 stay Partly met (73 met, 7 partly met, 0 not met, 7 pending). |
| 1.10 | 2026-12-09 | Formal evidence only, no status changed: the full-depth riscv-formal run (the `checks.cfg` depths, in shards on GitHub, run 48269119279): 113 of 115 checks pass and `pc_fwd` did not finish at depth 30 in its 335-minute limit, with `liveness` failing at depth 40 (the next retirement after an interrupt and fetch waits comes later than 30 cycles; a 50-cycle horizon passes as a diagnostic; the depth was not changed); a formal proof of the core's 32-bit multiply for MUL, MULH, MULHSU and MULHU (all operands); the caches' per-set frame lemma proved at the built sizes for tags and data, and the flat-memory proofs run at the built sizes (the D-cache is proved at its 64 sets (9 Dec 2026, about 2 h 15 min) and the 256-set I-cache did not finish in 3 hours). REQ-ISA-4 and REQ-VER-2 stay Partly met (73 met, 7 partly met, 0 not met, 7 pending). |
| 1.11 | 2026-12-09 | REQ-VER-2's acceptance criterion reworded, the owner's decision of 9 Dec 2026: it was "Formal checks run in CI; their depth is stated", which the reading rules keep Partly met for ever, because a bounded model check cannot be unbounded by nature; it now reads "The riscv-formal checks pass at the full `checks.cfg` depths with no failures and no unfinished checks, in a committed run, and the caches, the bus and the arithmetic units are proved unbounded (k-induction or PDR) or for all inputs, at the built sizes or with a proved per-set argument." Evidence: the liveness horizon derived from the pipeline's worst case (31 cycles, owner's decision of 9 Dec; `liveness` fails at 40 and passes at 41, GitHub run 48372914415); the I-cache proved against a flat memory at its built 256 sets and the per-set frame lemma's valid and LRU part at the built sizes (the valid and LRU memories mapped to flip-flops in the proof script; run 48373809987; seven seeded faults caught). `pc_fwd` at depth 30 has not finished, so REQ-ISA-4 and REQ-VER-2 stay Partly met (73 met, 7 partly met, 0 not met, 7 pending). |
| 1.12 | 2026-12-10 | Formal evidence only, no status changed: `pc_fwd` at depth 30 did not finish locally either: one solver (boolector), 13 h 58 min until its 50,300 s cap (10 Dec 2026), all of it in the single query of the assertion at step 30, peak memory 4.4 GB. REQ-ISA-4 and REQ-VER-2 stay Partly met (73 met, 7 partly met, 0 not met, 7 pending). |
| 1.13 | 2026-12-10 | REQ-PERF-3 evidence, no requirement or status changed: the Keccak-f[1600] permutation of the fastest ML-KEM build is now assembly scheduled so that no store waits for the write-through cache's one-word write buffer (`tests/bench/gen_keccak_asm.py`, `doc/lattice_crypto.md` step 7): 10,102 cycles a permutation (15,970 in C), and Decaps 597,809 cycles (761,315 before), RTL simulation in lockstep with Spike, the FIPS 202 digests and the ML-KEM known-answer test passing. That is 1.40 times the hand-optimised Cortex-M4 figure (428,167), so REQ-PERF-3 stays Partly met. Compliance summary unchanged: 73 met, 7 partly met, 0 not met, 7 pending. |
| 1.14 | 2026-12-10 | REQ-SEC-6 now met, the criterion unchanged: masked Keccak-f[1600] (G and the PRF on boolean shares, the ISW AND in chi, the round in assembly with the share rules), the masked re-encryption (masked centred binomial sampling, each share through the polynomial back end, the message to arithmetic shares) and a compare on shares that checks each coefficient against the interval of the ciphertext's, so the message is no longer recombined; the separated build runs in Spike lockstep locally and in the CI job `kem-masked` (shown to fail on a broken build); the D7 test gives zero spread (4,823,414 and 4,267,069 cycles, RTL simulation). REQ-SEC-7 gains the simulated results of the three new windows (pass; their broken builds fail) and stays Partly met (no board capture). Compliance summary recounted: 74 met, 6 partly met, 0 not met, 7 pending. |
| 1.15 | 2026-12-11 | REQ-VER-2's acceptance criterion names its arithmetic units, the owner's decision of 10 Dec 2026: "the arithmetic units" now reads "the multiplier and divider"; the custom extension units (DSP, GF, Zk, mod-q) keep their evidence under their own requirements. Formal evidence, no status changed: `pc_fwd` at depth 30 did not finish with two more solvers: yices (GitHub run 48526815268) and bitwuzla (run 48526828157) each stopped at the 20,100 s shard cap after 5 h 35 min, and bitwuzla locally stopped at its 50,300 s cap after 13 h 58 min (RTL formal proof attempts; the logs show the solver that ran). REQ-ISA-4 and REQ-VER-2 stay Partly met. Compliance summary unchanged: 74 met, 6 partly met, 0 not met, 7 pending. |
| 1.16 | 2026-12-11 | REQ-PERF-3 now met, the criterion unchanged: Decaps in the fastest ML-KEM build takes 425,600 cycles (RTL simulation, 8 KB I-cache, lockstep with Spike), 2,567 cycles under the hand-optimised Cortex-M4 figure (428,167); it took 597,809 before. The centred binomial sampling, compression, encoding, decoding and the ciphertext copy and compare work a word at a time, the absorb and squeeze loops a lane at a time, and the two base multiplications of the K = 2 inner product share one pass (`doc/lattice_crypto.md` step 8); no hardware changed and no custom instruction was added. The masked build hashes its unmasked values with the scheduled Keccak; the D7 test gives zero spread (4,364,817 and 3,795,069 cycles masked; 1,340,812 and 1,018,039 unmasked with the 64-bit Keccak). REQ-SEC-4 and REQ-SEC-6.7 quote the re-run cycles. REQ-SEC-7's windows that the changed program could touch (masked Keccak round, interval check, masked sampling, decode) were run again in the simulated model: all separated windows pass, all broken builds fail; still Partly met (no board capture). Compliance summary recounted: 75 met, 5 partly met, 0 not met, 7 pending. |
| 1.17 | 2026-12-11 | REQ-SEC-6 evidence, the criterion and status unchanged: the parts it listed as not masked are now masked where software can. `J(z || c)` runs on the masked Keccak with `z` held in boolean shares refreshed on every Decaps, and the choice between `K'` and the rejection key is made on shares; the masked sponges' byte conversions and random-word feed are assembly with the share rules; a key stored as shares loads without being formed. Still unmasked, and stated: the load of a plain `dk` when it is split (once per key). Spike lockstep (8,826,080 and 7,575,244 instructions), the host and ACVP tests and the D7 test (zero spread; 4,841,373 and 4,257,950 cycles, RTL simulation) pass. REQ-SEC-7 gains four simulated windows (the absorb, the squeeze, the key choice and the refresh of `z`: pass; their broken builds fail; one read-port leak found and fixed) and stays Partly met (no board capture). Compliance summary unchanged: 75 met, 5 partly met, 0 not met, 7 pending. |
| 1.18 | 2026-12-11 | REQ-ISA-4 and REQ-VER-2 now met, the criteria and the depths unchanged: `pc_fwd`, which did not finish at depth 30 with three solvers, is proved unbounded on riscv-formal's own `pc_fwd` harness (the owner's decision of 11 Dec 2026: an unbounded method counts only if what it proves implies the check at its `checks.cfg` depth of 30; it does, `doc/verification/01-formal.md` section 5b): k-induction (Yices, induction length 4, 19 s; boolector agrees) with helper invariants on the pipeline's pcs that are themselves proved, the checker's text and the harness's five assumptions unchanged; five seeded next-pc faults each fail it and riscv-formal's bounded check; `abc pdr` and plain k-induction on the unchanged harness did not finish in 3 hours each (RTL formal proof attempts, GitHub). The committed full-depth run (`formal-full.yml` run 48812704778, main 882f17a): 115 of 115 riscv-formal checks pass, 114 at their `checks.cfg` depths and `pc_fwd` unbounded. Compliance summary: 77 met, 3 partly met, 0 not met, 7 pending. |
| 1.19 | 2026-12-14 | REQ-SEC-6 and REQ-SEC-7 evidence, the criteria and statuses unchanged (REQ-SEC-6 Met, REQ-SEC-7 Partly met): the key load from share records (`kem_dk_load_shares`) has a leakage window of its own, which first failed (largest absolute t 7.0, confirmed in both halves: the compiled refresh of `s` had both shares in consecutive instructions) and passes (4.0) with the refresh one share per call in assembly (`km_refq`); the masked sampling is one generated assembly routine per polynomial (`cbd_poly`), window 3.1; the broken builds fail (55.6, 10.4); the leakage harness warms the cache before each window, so no trace is dropped (the absorb kept 2,194 of 4,000, now all 1,992); the other masked windows re-run and pass. Masked Decaps 4,414,267 cycles (reference C) and 3,831,869 (Xbrvdsp), spread 0 in the seven D7 cases, Spike lockstep for both builds (RTL simulation; were 4,841,373 and 4,257,950). Leakage figures are simulated (Hamming-distance and weight model, placeholder noise). Compliance summary unchanged: 77 met, 3 partly met, 0 not met, 7 pending. |
| 1.20 | 2026-12-14 | The Keccak instruction (the owner's decision of 14 Dec 2026): new REQ-EXT-6, Met (Keccak-f[1600] on a state held in the core, `kc.wr`, `kc.rdl`, `kc.rdh`, `kc.perm`, 24 rounds in constant time; directed test in Spike lockstep with mutants, the FIPS 202 known answers and whole ML-KEM-512 in lockstep, D7 spread 0). REQ-PERF-3 evidence, the criterion and status unchanged (Met): Decaps 164,293 cycles with the instruction (163,523 with B; 425,600 with the software Keccak; RTL simulation, lockstep). REQ-INT-6 gains a seventh situation, `kc.perm` holding MEM (worst 26 cycles, its bound; overall 48, bound 60). REQ-FPGA-5 evidence re-run on every board build with the unit, all above +0.5 ns (lowest secure boot +0.884 ns; tool estimates). The masked Decaps keeps its software Keccak. Compliance summary recounted: 78 met, 3 partly met, 0 not met, 7 pending (88 requirements). |
| 1.21 | 2026-12-14 | Board evidence, no criterion or status changed: the fastest ML-KEM build ran on the board (KeyGen 374,646, Encaps 381,734, Decaps 426,789 core cycles, board measurement, equal to the cycle to an Icarus simulation of the same program; REQ-PERF-3's Board column), valid and tampered Decaps equal for six keys (REQ-SEC-4), the reference C on the board for one key (748,231), and the masked Decaps on the board in a build with the ring-oscillator entropy source (right keys; 3,903,801 to 3,906,003 cycles, varying run to run with the same input; in the default build the masked program is refused, entropy source DEAD). The FIR audio path is hooked into the board build (`AUDIO=1`) and ran on the board without a listener (REQ-SEC-2 stays Partly met; next, listening). The sensor bench ran phase 2 again at 32 load groups (REQ-VS-1 still not reached). REQ-FPGA-3's power-meter step and REQ-SEC-7's path to a board capture are written down. Compliance summary unchanged: 78 met, 3 partly met, 0 not met, 7 pending. |
| 1.22 | 2026-12-14 | Formal evidence for REQ-ISA-4 and REQ-VER-2 only, the criteria, depths and statuses unchanged (both stay Met): `reg`, `pc_bwd`, `causal` and `unique` are proved unbounded on riscv-formal's own harnesses by the method that closed `pc_fwd` (k-induction with proved lemmas, no added assumption; on this single-issue core `pc_bwd`, `causal` and `unique` read only the order numbers, `reg` the register file, forwarding and the divider's operand copy), with twelve controls and ten seeded faults; the full-depth run 49284822236 on main e6dbdb1: 122 of 122 pass (the 115 riscv-formal checks and the 7 cache proofs at their built sizes): the 109 `insn` checks and `liveness` at their `checks.cfg` depths, `pc_fwd`, `pc_bwd`, `causal`, `reg` and `unique` unbounded; the run is on main before the Keccak instruction (PR #150), so it does not cover the design with the Keccak unit, which the `CI, formal` run 49323673595 on the merge of that PR proves at CI depth, `reg`, `pc_bwd`, `causal` and `unique` unbounded included (green). |
| 1.23 | 2026-12-26 | New REQ-EXT-7, Pending (branch only, the owner's choice of 26 Dec 2026): the int8 dot-product instructions `sdot4` and `sdot4u` in custom-2, simulation only on the unmerged branch `sdot4-sim`. Compliance summary recounted: 78 met, 3 partly met, 0 not met, 8 pending (89 requirements). No criterion or other status changed. |

**Change control.** The specification in `doc/specification.md` is the controlled source of every requirement, acceptance
criterion and status. A change to it is a reviewed commit, and the git history records each one. This document adds the
context, the reading rules, the compliance summary and the verification-method mapping, and is reissued with a new
revision when they change. An acceptance criterion is never changed to turn a failure into a pass: a requirement that the
design does not meet stays **Not met** until the design meets it. The requirements have been revised as the project
developed; the specification's revision history is copied in the appendix (section 10).

## Introduction

### Purpose

This document states what the BRV32P core and SoC are required to do, how each requirement is checked, and whether it is
met today. It is written for an engineer who evaluates the core, uses it for research or teaching, or picks up the work.
For each requirement it gives the acceptance criterion that decides it, the verification method, the status and the
evidence.

The human work on the project was the specification and the verification and evaluation, by Brendan Lynskey; the
implementation was done by agents working under that direction.

### Scope

The requirements cover:

- the core: the RV32IMAC instruction set, the five-stage pipeline, the caches, the custom and ratified extensions, and
  the Machine-mode CSRs and counters;
- performance on standard benchmarks (CoreMark, Embench-IoT, ML-KEM) at the 50 MHz board clock;
- the SoC: the AXI4-Lite fabric, memory map, peripherals, secure boot and entropy source;
- the FPGA implementation on the Nexys A7-100T board, and the board-side test harness;
- an ASIC estimate of the same RTL on two open process kits;
- the software that runs on the core;
- the security and demonstration applications;
- the verification itself: what must be checked, and how.

Out of scope for this release: virtual memory, Supervisor and User modes, more than one hart, and silicon. The first
three are stated as a limit in REQ-ISA-5, with a check; REQ-SW-4 aims at Linux without an MMU. The ASIC figures are tool estimates on open process kits, not a
tape-out.

### Product overview

BRV32P is a 32-bit RISC-V core built from an original design, in Verilog-2001, with its SoC. Its main facts, from
`README.md` and `doc/specification.md`:

| Feature | Value |
|---|---|
| Instruction set | RV32IMAC (Machine mode only), the ratified B extension (Zba, Zbb, Zbs), Zcb, Zicond, and the ratified scalar-crypto extensions Zbkb, Zbkc, Zbkx, Zknd, Zkne, Zknh, the data-independent-timing set Zkt and the entropy source Zkr |
| Custom extensions | Xbrvdsp (40-bit multiply-accumulate, address generators, hardware loops, saturating and packed operations); finite-field operations for GF(2^8) and GF(2); packed arithmetic mod q for ML-KEM; Keccak-f[1600] in one instruction |
| Pipeline | Five stages, in order, full forwarding, stalls for load-use, mul-use and csr-use; selectable branch predictor (five kinds) |
| Caches | 8 KB two-way instruction cache; 2 KB two-way write-through data cache; peripheral window uncached |
| SoC | AXI4-Lite fabric with two masters and two slaves, 32 KB SRAM, GPIO, UART, timer, secure-boot ROM and fuse block |
| FPGA | Artix-7 xc7a100t on the Nexys A7-100T; every build runs at the fixed 50 MHz board clock |
| Performance | Specified by CoreMark/MHz, Embench-IoT and ML-KEM-512 cycles at the board clock |
| ASIC estimate | sky130 and ASAP7, routed with an open-source flow: clock, area and energy per kit (tool estimates) |
| Languages | Verilog-2001 for the design; SystemVerilog only in verification (SVA, UVM) |

The name "RV32IMC" in the repository title is historical: the core has since gained the A extension and the
extensions above.

### Definitions and abbreviations

| Term | Meaning |
|---|---|
| Acceptance criterion | The observable result that decides whether a requirement is met |
| Seeded fault | A single change to the RTL that removes or breaks one behaviour; a check is shown able to fail when it detects one (REQ-VER-4, REQ-VER-7) |
| ACVP | NIST's Automated Cryptographic Validation Protocol; its test vectors check the ML-KEM model |
| AXI4-Lite | The single-beat, memory-mapped subset of the AMBA AXI4 bus protocol |
| CI | Continuous integration: the checks run automatically on every push or pull request |
| CoreMark | EEMBC's small CPU benchmark (list, matrix, state machine, CRC), reported as iterations per second per MHz |
| CPI | Cycles per instruction |
| CSR | Control and status register |
| CTS | Clock-tree synthesis, a step of the ASIC flow |
| DRC | Design-rule check |
| ELF | The executable file format the toolchain produces |
| Embench-IoT | A suite of embedded workloads, scored as a geometric mean of speed (and of code size) relative to a reference core |
| kGE | Thousands of gate equivalents: area divided by the area of one two-input NAND gate of the same kit |
| Lockstep | Running the RTL and the Spike reference model side by side and comparing every retired instruction |
| ML-KEM | Module-lattice key-encapsulation mechanism, FIPS 203; ML-KEM-512 is its smallest parameter set |
| MMIO | Memory-mapped input and output |
| MMU | Memory-management unit |
| nommu | Linux built without an MMU, as on small RISC-V parts |
| OOC | Out of context: a Vivado implementation of the design alone, without the board's top level |
| PDK | Process design kit |
| pqm4 | The benchmarking project whose Cortex-M4 cycle counts are the ML-KEM comparison |
| SAIF | Switching Activity Interchange Format: toggle counts from simulation, used for power estimates |
| Spike | The RISC-V ISA simulator used as the reference model |
| SVA | SystemVerilog Assertions, used for the formal proofs |
| TVLA | Test vector leakage assessment: a fixed-versus-random Welch t-test, threshold absolute t above 4.5 |
| WNS | Worst negative slack of a timing analysis |
| Xbrvdsp | The core's custom DSP extension |
| Zk*, Zkr, Zkt | RISC-V scalar-cryptography extensions: crypto instructions, entropy source, data-independent timing |

### References

Repository documents (paths from the repository root):

| Reference | Document |
|---|---|
| [R1] | `doc/specification.md`: the specification, the controlled source of the requirements |
| [R2] | `README.md`: features, verification status, bugs found and fixed, FPGA results |
| [R3] | `doc/verification/README.md` and `doc/verification/testplan.md`: what the checks prove and do not prove |
| [R4] | `doc/board_evidence/README.md`: the board logs behind the Board column |
| [R5] | `doc/fmax_study.md`: the FPGA timing study, its plan for timing margin at 50 MHz, and the multiplier pipelining step with its ASIC results |
| [R6] | `doc/asic_estimate.md`: the ASIC flow, area, clock and energy estimates |
| [R7] | `doc/test_harness.md`: the in-FPGA test harness |
| [R8] | BRV32P-DS, BRV32P-VP, BRV32P-DSH: the companion formal documents |

External standards and specifications:

| Reference | Document |
|---|---|
| [S1] | ISO/IEC/IEEE 29148:2018, Systems and software engineering: Life cycle processes, Requirements engineering |
| [S2] | The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA |
| [S3] | The RISC-V Instruction Set Manual, Volume II: Privileged Architecture, version 20211203 (1.12) |
| [S4] | RISC-V Cryptography Extensions, Volume I: Scalar and Entropy Source Instructions, v1.0 |
| [S5] | AMBA AXI and ACE Protocol Specification (AXI4-Lite), IHI 0022 |
| [S6] | FIPS 203, Module-Lattice-Based Key-Encapsulation Mechanism Standard (NIST, 2024) |
| [S7] | NIST SP 800-90B, Recommendation for the Entropy Sources Used for Random Bit Generation |
| [S8] | IEEE 1012, System, Software, and Hardware Verification and Validation (terms for the verification methods) |
| [S9] | EEMBC CoreMark, its source and run rules |
| [S10] | Embench-IoT, the embedded benchmark suite and its scoring scripts |
| [S11] | pqm4, the post-quantum cryptography benchmarks for the Cortex-M4 (the published ML-KEM-512 cycle counts) |

## Stakeholders and intended use

BRV32P is a portfolio-grade core: complete enough to run real programs, cryptography and an RTOS on a real board, and
documented well enough that every claim can be checked from the repository.

| Stakeholder | Interest | What they need from this document |
|---|---|---|
| Evaluator (an engineer in CPU design or verification) | Whether the core works, how that is known, and what is not done | The status of each requirement, its evidence, and the open items stated plainly |
| Researcher | A core to change and measure: predictors, caches, extensions, side channels | Requirements that fix the measured baseline and the conditions of each measurement |
| Teacher or student | A readable pipeline with its verification | The link from each requirement to the test or proof that checks it |
| Next engineer | Continuing the open work | Each open requirement with what comes next, and the rationale for each limit |
| Owner | A controlled, current specification | One source for requirements and status, built into this document |

Intended use:

- **On the FPGA board.** The SoC runs on the Nexys A7-100T at 50 MHz, loaded over JTAG, with programs loaded and
  checked over the UART.
- **In simulation.** The same RTL runs in Icarus Verilog, Verilator and the Vivado simulator, in lockstep with Spike.
- **As an ASIC estimate.** The core's RTL is placed and routed on sky130 and ASAP7 to estimate area, clock rate and
  energy. The results are tool estimates; no silicon is made.

Not intended: production or safety-related use, use as a certified cryptographic module, or running an operating system
that needs virtual memory.

## Overall description

### Context

![BRV32P in context: the core inside its SoC on the Nexys A7-100T, the host PC that loads and checks programs, the toolchains that build, implement and prove it, and the reference models it is compared with. Structure drawn from README.md and doc/specification.md; no measured values.](fig/rs_context.svg)

The requirements apply to the boxes inside the board in Figure 1, and to the ASIC estimate. The host PC, the toolchains
and the reference models are outside the product. They are part of how each requirement is checked:

- Spike checks the instruction set, instruction by instruction.
- The QEMU model checks that one ELF gives the same result on a second implementation.
- The ML-KEM model, itself checked on NIST's ACVP vectors, checks the cryptography byte for byte.
- Vivado and the OpenROAD flow give the implementation figures.

### Operating environment

| Item | Environment |
|---|---|
| FPGA board | Digilent Nexys A7-100T, Artix-7 xc7a100tcsg324-1; 100 MHz oscillator, SoC clocked at 50 MHz; switches, buttons, LEDs, seven-segment display, VGA, PDM microphone, USB-UART and JTAG |
| FPGA tools | AMD Vivado 2025.2 for synthesis, place and route, timing, power and the xsim simulator |
| ASIC flow | OpenROAD-flow-scripts in a pinned container image, one script per kit (`asic/run_orfs.sh`); sky130 at the typical corner, ASAP7 at its default (fast) corner |
| Simulators | Icarus Verilog (Verilog-2001), Verilator, xsim; cocotb and pyuvm for the Python benches |
| Formal tools | riscv-formal and SymbiYosys (`sby`) |
| Software toolchain | `riscv64-unknown-elf-gcc`, bare metal; FreeRTOS |
| Reference models | Spike (with models of the custom extensions); the QEMU model of the SoC; the ML-KEM-512 model; Python models in the unit benches |
| Host | A Linux PC running the loader, soak, KEM and harness clients over the USB-UART |

### Constraints

- **Language.** The design is Verilog-2001. SystemVerilog is used only for assertions and the UVM bench, never
  synthesised.
- **Privilege.** Machine mode only, to the RISC-V Privileged Architecture version 20211203 (1.12). No MMU, no Supervisor or User mode (REQ-ISA-5), so no kernel that needs an MMU; Linux without an MMU is the target of REQ-SW-4.
- **One hart.** The A extension is specified for one hart with one word reservation (REQ-ISA-6).
- **Board.** The xc7a100t's resources (REQ-FPGA-1) and the board's power rating (REQ-FPGA-3) bound the SoC, and
  every build must remain verifiable on the project's own board (REQ-FPGA-6).
- **Clock.** The board clock is fixed at 50 MHz (REQ-FPGA-2), with at least +0.5 ns of setup slack (REQ-FPGA-5), so
  performance is stated in cycles and per MHz.
- **Open tools for the ASIC estimate.** Only open process kits and an open-source flow are used, so the ASIC figures are
  estimates. ASAP7 is a predictive academic kit, not a foundry process.
- **CI.** The CI machines have no Vivado. The UVM regression (REQ-VER-8) and the Vivado reports are run locally, and
  their logs are committed.

### Assumptions and dependencies

- Spike is taken as a correct model of the ratified ISA. Where it differs from the hardware's permitted behaviour,
  the difference is explained, not hidden: for example, its handling of a reservation at its 5,000-instruction quantum
  in the board soak (REQ-ISA-6).
- Every published figure is read from a document in the repository (REQ-VER-6). Each figure is labelled as a board
  measurement, a simulation result or a tool estimate.
- Tool estimates (Vivado timing and power, the OpenROAD reports) are taken as estimates. A requirement whose criterion
  needs a measurement is not marked Met on an estimate alone (REQ-FPGA-3).
- The board work depends on access to the board. Requirements whose board phase has not run are Pending or Partly met
  and say so.

## How to read a requirement

Each requirement is one row: **ID**, **Requirement** (what must be true), **Acceptance criterion** (the observable
result that decides it) and **Status**. Its verification method, result and evidence are in the traceability table
(section 8), and the reason for it is in the rationale (section 9).

### Identifiers

Identifiers have the form `REQ-<area>-<n>`. The numbers are stable: a requirement keeps its number when others are added,
which is why REQ-VER-7 is listed before REQ-VER-6. A letter after the number (REQ-PERF-1g, REQ-EXT-1b) marks a requirement split
from the one with that number. A criterion with several parts is numbered after its requirement (3.1 to 3.8 for REQ-ISA-3), and the
traceability table has one row for each part (REQ-ISA-3.1 and so on) under the row of the requirement.

| Area | Prefix | Count | Covers |
|---|---|---|---|
| ISA and compliance | ISA | 8 | The instruction set, traps, formal checking of the retire stream, the A extension |
| Micro-architecture and performance | UA | 5 | Pipeline, cycle accounting, branch prediction, caches, FENCE.I |
| Performance on standard benchmarks | PERF | 5 | CoreMark/MHz (the limit and the goal), Embench-IoT, ML-KEM against published figures, no unrecorded slowdown |
| Extensions | EXT | 8 | Xbrvdsp and its interrupted-MAC rule, scalar crypto, Zkt, finite fields, mod-q for ML-KEM, Keccak, int8 dot product (branch only) |
| Memory system and bus | MEM | 4 | AXI4-Lite fabric, memory map, data cache under load, peripheral registers |
| Interrupts, traps, CSRs and counters | INT | 6 | Interrupts, the CSR subset, the performance counters, reset state, interrupt latency |
| FPGA implementation | FPGA | 6 | Fit, the 50 MHz board clock, power, board cycle counts, timing margin, verifiable on the board |
| ASIC estimate | ASIC | 3 | Routing on two kits; clock, area and benchmarks per kit; energy per operation |
| Software | SW | 4 | Toolchain, FreeRTOS, a second implementation, Linux |
| Security and demonstrations | SEC | 7 | Secure boot, audio, dashboard, constant time, entropy source, masking, leakage |
| On-die voltage sensor | VS | 6 | Sensitivity, noise, bandwidth, linearity, agreement, usefulness |
| In-FPGA test harness | TH | 19 | The board-side harness that lets one test run in simulation and on the board |
| Verification | VER | 8 | What the verification itself must do |

### Verification methods

The four methods of ISO/IEC/IEEE 29148 and IEEE 1012 are mapped from how each requirement is actually checked, as
recorded in the "Verified by" column of the traceability table:

| Method | Meaning here | Typical evidence |
|---|---|---|
| **Test** (T) | The design, or the board, is run with defined stimulus and its results are compared with a reference or a pass/fail criterion | Spike lockstep, directed and random tests, unit benches, UVM, board runs compared with simulation |
| **Analysis** (A) | A result is derived by proof, by a tool's model or by calculation, rather than by running the design to a pass/fail check | riscv-formal and SVA proofs, Vivado timing and power, the OpenROAD reports, the leakage assessment on a power model |
| **Inspection** (I) | Examination of the design, the documents or the configuration against the requirement | RTL review, structural checks of connectivity, documents and site sections reviewed |
| **Demonstration** (D) | The function is shown working, observed rather than measured against a numeric criterion | The board build loads and runs; a frame grab of the dashboard; a boot log |

Mapping by area (requirement numbers; the primary method first, and a requirement checked more than one way appears
under each):

| Area | Test | Analysis | Inspection | Demonstration |
|---|---|---|---|---|
| ISA | 1, 2, 3, 5, 6 | 4, 6 | — | — |
| UA | 1, 2, 3, 4, 5 | 3, 4 | — | — |
| PERF | 1, 1g, 2, 3, 4 | 1, 1g, 2, 3 | — | — |
| EXT | 1, 1b, 2, 3, 4, 5, 6 | — | — | — |
| MEM | 2, 3, 4 | 1 | — | — |
| INT | 1, 2, 3, 4, 5, 6 | — | — | — |
| FPGA | 4, 6 | 1, 2, 3, 5, 6 | — | 1, 6 |
| ASIC | — | 1, 2, 3 | — | — |
| SW | 1, 2, 3 | — | — | 4 |
| SEC | 1, 2, 3, 4, 5, 6 | 1, 3, 5, 7 | — | 1, 3 |
| VS | 1 to 6 | — | — | — |
| TH | 1 to 4, 6 to 13, 15, 19 | 1, 14 | 4, 5, 16, 17, 18 | — |
| VER | 1, 3 to 8 | 2 | 1, 2 | — |

### Status values

| Status | Meaning |
|---|---|
| **Met** | A measurement or proof in the repository backs it. A check that does not exist yet never makes a requirement Met. |
| **Partly met** | Met in part, or checked only to a bound. The gap is stated in the traceability row and the rationale. |
| **Not met** | The design does not meet it today. |
| **Pending** | Specified, but not built or not run. |

The **Board** column of the traceability table records what ran on the real board for each requirement, with the
document and log that show it, or a dash if nothing did. A dash is not a failure: many criteria need no board run.

## Requirements

The tables in this section are copied, unedited, from `doc/specification.md` when the document is built.

### ISA and compliance

The core implements RV32IMAC in Machine mode, with the ratified B extension, Zcb and Zicond (REQ-ISA-7, REQ-ISA-8), checked instruction by instruction against Spike and, for the retire
stream, by bounded proof. The A extension is specified for one hart. Virtual memory is a stated limit.

@@table doc/specification.md "ISA and compliance" 1@@

### Micro-architecture and performance

The pipeline is fixed at five stages with full forwarding. Every lost cycle is attributed to exactly one of ten causes,
so the CPI figures can be explained, not only quoted. The branch predictor and the caches are parameters, and the sizes
shipped were chosen from measured sweeps.

@@table doc/specification.md "Micro-architecture and performance" 1@@

### Performance on standard benchmarks

Performance is specified by the benchmarks a reader can compare with other cores, at the fixed 50 MHz board clock:
CoreMark per MHz, Embench-IoT speed and size, and ML-KEM-512 Decaps cycles against the published Cortex-M4 figures.
Cycles, not clock rate, are the measure, because the clock is fixed (REQ-FPGA-2). Both industry benchmarks have been
run, in RTL simulation (`doc/industry_benchmarks.md`): CoreMark 2.66 CoreMark/MHz at `-O2` and 3.01 at
`-O3 -funroll-loops` (REQ-PERF-1, Met: on the board, 2.73 at `-O2` and 3.12 at `-O3 -funroll-loops` with the B extension, 2,000
iterations over 10 s, validated, cycles equal to the simulation's), and Embench IoT 1.0 at 0.78 per MHz for speed
and 1.20 for size, all 19 programs passing their checks (REQ-PERF-2, Met; on the board 0.807 per MHz with the B build, 19 of 19 pass, cycles equal to the simulation of the same programs). ML-KEM Decaps takes 164,293 cycles
with the Keccak instruction (163,523 with B as well; 425,600 with the software Keccak; RTL simulation in lockstep with Spike, 8 KB I-cache and call and return prediction, 14 Dec 2026), under both the portable-C and the hand-optimised Cortex-M4 figures (REQ-PERF-3, Met).

@@table doc/specification.md "Performance on standard benchmarks" 1@@

### Extensions

Five instruction-set extensions: a custom DSP extension, the ratified scalar-crypto set with data-independent timing,
finite-field operations and the mod-q operations that accelerate ML-KEM. Each is checked against a Spike model or
software, and its cycle gain is measured.

@@table doc/specification.md "Extensions" 1@@

### Memory system and bus

The AXI4-Lite fabric is proved, not only tested. The memory map and the data cache under eviction are checked in
simulation.

@@table doc/specification.md "Memory system and bus" 1@@

### Interrupts, traps, CSRs and counters

Precise interrupts, the Machine-mode CSR subset and the hardware performance counters. The counters are checked
cycle by cycle against a software replay of the trace.

@@table doc/specification.md "Interrupts, traps, CSRs and counters" 1@@

### FPGA implementation

The SoC on the Nexys A7-100T, at the fixed 50 MHz board clock. Every board build meets timing there (REQ-FPGA-2), with
setup slack from +0.220 ns to +1.685 ns (Vivado, one run per build; with the 8 KB I-cache and call and return prediction of 3 Dec 2026 the board-top build has +0.910 ns and the soak build +0.695 ns, since then the other builds were rebuilt). REQ-FPGA-5 asks for at least +0.5 ns and is met: every board build has at least +0.5 ns (5 Dec 2026, main f6206cd, Vivado tool estimates, one run each): board top +1.238 ns, soak +1.397 ns, STFT +1.885 ns, STFT with the test harness +1.620 ns, dashboard with the test harness +1.937 ns, ML-KEM +1.238 ns (the board top's netlist with another program) and secure boot +0.907 ns. Every build has run on the project's own board (REQ-FPGA-6). The out-of-context Fmax of the
SoC without the board's top level, 72.7 MHz (WNS −3.75 ns, 6 Dec 2026, after three steps: the forwarding selects and the write-back value registered a cycle early, then the target matches prepared in ID; +7.1 MHz in all, the last step at the edge of the noise; one run each, a tool estimate), 65.6 MHz before them (WNS −5.24 ns, 5 Dec 2026, after the read-only CSR fix: a tie inside the noise) and before that 66.1 MHz ([R5], 4 Dec 2026, with the counters counted one cycle late, Zcb and Zicond; 60.0 MHz before the late count, with the 8 KB I-cache and call and return prediction; 57.2 MHz before call and return prediction and 58.7 MHz with the 2 KB I-cache, the same path, inside the run-to-run noise; tool estimate), is reported as a characteristic. REQ-FPGA-3 rests on
a tool estimate and is therefore Partly met.

@@table doc/specification.md "FPGA implementation" 1@@

### ASIC estimate on open process kits

The same core RTL, routed on sky130 and ASAP7 with an open-source flow. All figures are tool estimates; benchmark
times at these clocks are extrapolations (cycles measured in simulation, clock estimated). REQ-ASIC-2 asks the
estimate to state, per kit, the clock reached, the area and the standard benchmarks at that clock, and is Met:
the clock, the area (in mm² and in kGE, both kits) and the extrapolated benchmarks are reported. The routed results
([R6], 2 Dec 2026):

- sky130: 88.7 MHz (WNS −1.28 ns at a 10 ns constraint), 0.711 mm² of standard cells, about 190 kGE;
- ASAP7: 781 MHz (WNS −280 ps at a 1,000 ps constraint), 0.0111 mm², about 127 kGE (11,116.36 µm² of standard cells divided by the NAND2x1 cell of the ASAP7 library, 0.08748 µm²; tool estimate).

Extrapolated from the simulated cycles of the same build, which has the 2 KB I-cache (the configuration put through the chip flow; the 8 KB default has not been; an extrapolation, not a measurement of silicon): about 224 CoreMark and
ML-KEM-512 Decaps in about 9.0 ms on sky130, and about 1,976 CoreMark and Decaps in about 1.02 ms on ASAP7.

@@table doc/specification.md "ASIC estimate on open process kits" 1@@

### Software

Bare-metal C and assembly with the standard toolchain, FreeRTOS, and one ELF on two implementations. Linux without an MMU is
pending: no kernel has been built for the core. An MMU and Supervisor mode, which the core does not have, are not required.

@@table doc/specification.md "Software" 1@@

### Security, demonstrations and the voltage sensor

Secure boot, constant-time ML-KEM Decaps (on the board as well as in simulation), an entropy source, masked ML-KEM and a
leakage assessment, with two demonstrations. The masking and leakage requirements are deliberately strict: first-order
security is claimed only as far as the simulated assessment shows it, and the board capture is a separate, later step.

The same table holds the six requirements of the on-die voltage sensor (REQ-VS), a delay-line sensor built to measure the
core's supply. The sensor is built and simulated; its requirements need board measurements and are Pending.

@@table doc/specification.md "Security and demonstration applications" 1@@

### In-FPGA test harness

A hardware frame decoder on the UART receive pin that lets one test run in simulation and on the board. It overrides
the switches and buttons, resets or holds the SoC, and snapshots its state. Its design and every register are in [R7],
and its acceptance tests ran on the board on 1 Dec 2026.

@@table doc/specification.md "In-FPGA test harness" 1@@

### Verification requirements

Requirements on the verification itself:

- an independent reference model for every instruction;
- proof as well as test;
- random programs with stated coverage;
- benches shown able to fail;
- every published number traceable to a document.

@@table doc/specification.md "Verification requirements" 1@@

## Compliance summary

### Status by area

Counted from the status column of the requirement tables in `doc/specification.md` on 8 December 2026, by
`doc/formal/fig/make_rs_figs.py` (which prints the same counts when it draws Figure 2).

| Area | Met | Partly met | Not met | Pending | Total |
|---|---|---|---|---|---|
| ISA | 8 | 0 | 0 | 0 | 8 |
| UA | 5 | 0 | 0 | 0 | 5 |
| PERF | 5 | 0 | 0 | 0 | 5 |
| EXT | 7 | 0 | 0 | 1 | 8 |
| MEM | 4 | 0 | 0 | 0 | 4 |
| INT | 6 | 0 | 0 | 0 | 6 |
| FPGA | 5 | 1 | 0 | 0 | 6 |
| ASIC | 3 | 0 | 0 | 0 | 3 |
| SW | 3 | 0 | 0 | 1 | 4 |
| SEC | 5 | 2 | 0 | 0 | 7 |
| VS | 0 | 0 | 0 | 6 | 6 |
| TH | 19 | 0 | 0 | 0 | 19 |
| VER | 8 | 0 | 0 | 0 | 8 |
| **All** | **78** | **3** | **0** | **8** | **89** |

![Requirement status by area, counted from the status column of doc/specification.md (14 December 2026). A count of statuses, not a measurement.](fig/rs_compliance.svg)

The core, its extensions, the bus, the test harness, the board clock and the board results are met, including the
benchmarks on the board (REQ-PERF-1, REQ-PERF-2), the CI gate on benchmark cycles (REQ-PERF-4), the +0.5 ns timing
margin in every board build (REQ-FPGA-5), the seeded-fault check of the directed tests (REQ-VER-4) and the entropy
source's min-entropy measured on the board with the NIST SP 800-90B tool (REQ-SEC-5) and the first-order masked Decaps with
masked Keccak and the masked re-encryption (REQ-SEC-6), and the formal proofs of the retire stream and the bus (REQ-ISA-4, REQ-VER-2: every riscv-formal check passes at its full depth, `pc_fwd` proved unbounded). No requirement
is Not met. The open items fall into two groups:

- **Board measurements not yet made.** Power, leakage and the voltage sensor's calibration; the FIR audio path ran on the board (14 Dec 2026) but has not been listened to.
- **Work not yet built.** Linux without an MMU (REQ-SW-4), and the int8 dot-product instructions (REQ-EXT-7), which exist only as a simulation branch (`sdot4-sim`) that is not merged.

### Open requirements

Every requirement that is not Met, with its present position and what comes next. "Next" restates the plan recorded in
the cited document; nothing below is claimed as done.

| ID | Status | Position | Next |
|---|---|---|---|
| REQ-FPGA-3 | Partly met | 0.287 W against the 2.0 W limit, a Vivado estimate (0.434 W for the 14 Dec 2026 board build with the dashboard and the ML-KEM program, also an estimate) | Next: the owner's 10-minute USB power-meter reading of the whole board with that build loaded, idle and busy (prepared 14 Dec 2026); recorded beside the estimate |
| REQ-SW-4 | Pending | Linux (with an MMU) boots on the QEMU model only; no kernel without an MMU has been built for the core. The A extension it needs is built | Next: a nommu kernel configuration, firmware to start it, and the UART and timer drivers; the pass condition is a shell prompt on the RTL's UART |
| REQ-SEC-2 | Partly met | The audio path passes in simulation (FIR 287.1 cycles per sample plain, 88.2 with Xbrvdsp, re-run 14 Dec 2026; 287.2 and 89.7 at first). The microphone path ran on the board in the STFT demonstration. Since 14 Dec 2026 the FIR audio path runs on the board (board measurement: 39,062 samples a second with no overflow, both kernels identical on every sample, 287.0 and 82.0 to 84.0 cycles a call, equal to RTL simulation of the same image, the PWM driving the jack); no one has listened yet | Next: an owner at the board listens (bypass, then filtered), with the amp off to start; the criterion itself is a simulation criterion and is not changed |
| REQ-SEC-7 | Partly met | Simulated assessment only (a Hamming-distance and Hamming-weight model): after share separation the masked windows pass first order, including the masked Keccak round, the re-encryption's interval check and the masked sampling (10 Dec 2026) and the sponges' absorb and squeeze, the key choice on shares and the refresh of `z` (11 Dec 2026), the key load from share records and the sampling as one assembly routine per polynomial (13 Dec 2026; the key-load window first found a leak in the compiled refresh of `s`, now fixed), and the unmasked and broken builds fail | Next, in order (`doc/leakage_assessment.md`, "What a board capture still needs"): a sensor sensitivity (REQ-VS-1), the sensor in the core's board build with a trigger from the core, a known-leaky build failing on the board first, then the masked windows; or an external instrument on the board's supply at J14. The masked Decaps itself now runs on the board (14 Dec 2026) |
| REQ-EXT-7 | Pending | `sdot4` and `sdot4u` (custom-2) exist as RTL, a Spike model, a directed test, decoder rules, a formal stand-in and mutants on the unmerged branch `sdot4-sim`, in RTL simulation only; nothing is built for the board | Next: only if the owner decides to merge it, a board build that keeps the REQ-FPGA-5 slack, then the status can move |
| REQ-VS-1 to REQ-VS-6 | Pending | The sensor is built, simulated with a behavioural delay model, placed and timed in Vivado. Phase 2 ran once on the board (7 Dec 2026): about 18 ps per tap, but the load bench moves VCCINT by about 0.6 mV, less than one tap, so no calibration yet | Next (the 32-group run of 14 Dec 2026 moved VCCINT by 1.46 mV and the near sensor by about 1.2 taps, in steps set by the tap boundary): sub-tap dithering of the fine phase and phase 2 again, for the static calibration and idle noise in millivolts, then phases 3 and 4 of `doc/vsensor.md`: load steps with an external probe, then a sensor-only leakage test |

## Traceability

For each requirement: how it is verified, the result, the evidence in the repository, and what ran on the board. The
table is copied from `doc/specification.md` when the document is built.

@@table doc/specification.md "Traceability: requirement, how it is verified, result, evidence" 1@@

## Rationale (appendix)

Why each requirement is what it is: the trade-off behind it, the numbers, the alternative not taken and why its acceptance
criterion is a good test. One entry per requirement, each copied from the "Rationale" section of `doc/specification.md`
when the document is built.

#### REQ-ISA-1: RV32IMAC, compared with a reference model

@@include doc/specification.md "REQ-ISA-1: RV32IMAC, compared with a reference model"@@

#### REQ-ISA-2: compressed and 32-bit code mixed

@@include doc/specification.md "REQ-ISA-2: compressed and 32-bit code mixed"@@

#### REQ-ISA-3: Machine-mode traps, misaligned accesses trap

@@include doc/specification.md "REQ-ISA-3: Machine-mode traps, misaligned accesses trap"@@

#### REQ-ISA-4: proof over every instruction sequence

@@include doc/specification.md "REQ-ISA-4: proof over every instruction sequence"@@

#### REQ-ISA-5: a stated limit, checked: no MMU

@@include doc/specification.md "REQ-ISA-5: a stated limit, checked: no MMU"@@

#### REQ-ISA-6: atomics for one hart, one reservation

@@include doc/specification.md "REQ-ISA-6: atomics for one hart, one reservation"@@

#### REQ-ISA-7: the B extension, at the 50 MHz clock

@@include doc/specification.md "REQ-ISA-7: the B extension, at the 50 MHz clock"@@

#### REQ-ISA-8: Zcb and Zicond

@@include doc/specification.md "REQ-ISA-8: Zcb and Zicond"@@

#### REQ-UA-1: five stages with forwarding, three stall kinds

@@include doc/specification.md "REQ-UA-1: five stages with forwarding, three stall kinds"@@

#### REQ-UA-2: every lost cycle has one cause

@@include doc/specification.md "REQ-UA-2: every lost cycle has one cause"@@

#### REQ-UA-3: selectable branch predictors, measured

@@include doc/specification.md "REQ-UA-3: selectable branch predictors, measured"@@

#### REQ-UA-4: an 8 KB instruction cache and a 2 KB data cache, two-way, write-through, peripherals uncached

@@include doc/specification.md "REQ-UA-4: an 8 KB instruction cache and a 2 KB data cache, two-way, write-through, peripherals uncached"@@

#### REQ-UA-5: stores seen by later fetches after FENCE.I

@@include doc/specification.md "REQ-UA-5: stores seen by later fetches after FENCE.I"@@

#### REQ-PERF-1: CoreMark per MHz, the limit for the default build

@@include doc/specification.md "REQ-PERF-1: CoreMark per MHz, the limit for the default build"@@

#### REQ-PERF-1g: CoreMark per MHz, the goal for the fastest build

@@include doc/specification.md "REQ-PERF-1g: CoreMark per MHz, the goal for the fastest build"@@

#### REQ-PERF-2: Embench-IoT speed and size

@@include doc/specification.md "REQ-PERF-2: Embench-IoT speed and size"@@

#### REQ-PERF-3: ML-KEM against the published Cortex-M4 figures

@@include doc/specification.md "REQ-PERF-3: ML-KEM against the published Cortex-M4 figures"@@

#### REQ-PERF-4: no unrecorded slowdown

@@include doc/specification.md "REQ-PERF-4: no unrecorded slowdown"@@

#### REQ-EXT-1: a 40-bit accumulator with 8 guard bits

@@include doc/specification.md "REQ-EXT-1: a 40-bit accumulator with 8 guard bits"@@

#### REQ-EXT-1b: an interrupted MAC leaves the accumulator untouched

@@include doc/specification.md "REQ-EXT-1b: an interrupted MAC leaves the accumulator untouched"@@

#### REQ-EXT-2: standard scalar-crypto encodings

@@include doc/specification.md "REQ-EXT-2: standard scalar-crypto encodings"@@

#### REQ-EXT-3: data-independent time for the crypto instructions

@@include doc/specification.md "REQ-EXT-3: data-independent time for the crypto instructions"@@

#### REQ-EXT-4: finite-field instructions with a programmable polynomial

@@include doc/specification.md "REQ-EXT-4: finite-field instructions with a programmable polynomial"@@

#### REQ-EXT-5: packed arithmetic mod q for ML-KEM

@@include doc/specification.md "REQ-EXT-5: packed arithmetic mod q for ML-KEM"@@

#### REQ-EXT-6: Keccak-f[1600] in one instruction

@@include doc/specification.md "REQ-EXT-6: Keccak-f[1600] in one instruction"@@

#### REQ-EXT-7: int8 dot-product instructions

@@include doc/specification.md "REQ-EXT-7: int8 dot-product instructions"@@

#### REQ-MEM-1: AXI4-Lite fabric with a priority arbiter

@@include doc/specification.md "REQ-MEM-1: AXI4-Lite fabric with a priority arbiter"@@

#### REQ-MEM-2: a small, partially decoded memory map

@@include doc/specification.md "REQ-MEM-2: a small, partially decoded memory map"@@

#### REQ-MEM-3: correct data under load, including eviction

@@include doc/specification.md "REQ-MEM-3: correct data under load, including eviction"@@

#### REQ-MEM-4: GPIO, UART and timer registers

@@include doc/specification.md "REQ-MEM-4: GPIO, UART and timer registers"@@

#### REQ-INT-1: precise timer and UART-receive interrupts

@@include doc/specification.md "REQ-INT-1: precise timer and UART-receive interrupts"@@

#### REQ-INT-2: the Machine-mode CSR subset

@@include doc/specification.md "REQ-INT-2: the Machine-mode CSR subset"@@

#### REQ-INT-3: 64-bit cycle and instruction counters, ten cause counters

@@include doc/specification.md "REQ-INT-3: 64-bit cycle and instruction counters, ten cause counters"@@

#### REQ-INT-4: the GPIO interrupt and nesting

@@include doc/specification.md "REQ-INT-4: the GPIO interrupt and nesting"@@

#### REQ-INT-5: reset state

@@include doc/specification.md "REQ-INT-5: reset state"@@

#### REQ-INT-6: interrupt latency in cycles

@@include doc/specification.md "REQ-INT-6: interrupt latency in cycles"@@

#### REQ-FPGA-1: the whole SoC fits the xc7a100t

@@include doc/specification.md "REQ-FPGA-1: the whole SoC fits the xc7a100t"@@

#### REQ-FPGA-2: the 50 MHz board clock

@@include doc/specification.md "REQ-FPGA-2: the 50 MHz board clock"@@

#### REQ-FPGA-3: board power at most 2.0 W

@@include doc/specification.md "REQ-FPGA-3: board power at most 2.0 W"@@

#### REQ-FPGA-4: the board's cycle counts equal simulation

@@include doc/specification.md "REQ-FPGA-4: the board's cycle counts equal simulation"@@

#### REQ-FPGA-5: timing margin, kept as features are added

@@include doc/specification.md "REQ-FPGA-5: timing margin, kept as features are added"@@

#### REQ-FPGA-6: verifiable on the project's own board

@@include doc/specification.md "REQ-FPGA-6: verifiable on the project's own board"@@

#### REQ-ASIC-1: the same RTL on two open process kits

@@include doc/specification.md "REQ-ASIC-1: the same RTL on two open process kits"@@

#### REQ-ASIC-2: clock, area and benchmarks per process kit

@@include doc/specification.md "REQ-ASIC-2: clock, area and benchmarks per process kit"@@

#### REQ-ASIC-3: energy per polynomial product from simulated activity

@@include doc/specification.md "REQ-ASIC-3: energy per polynomial product from simulated activity"@@

#### REQ-SW-1: standard toolchain, bare metal

@@include doc/specification.md "REQ-SW-1: standard toolchain, bare metal"@@

#### REQ-SW-2: FreeRTOS on the core

@@include doc/specification.md "REQ-SW-2: FreeRTOS on the core"@@

#### REQ-SW-3: one ELF on a second implementation

@@include doc/specification.md "REQ-SW-3: one ELF on a second implementation"@@

#### REQ-SW-4: Linux without an MMU on the RTL

@@include doc/specification.md "REQ-SW-4: Linux without an MMU on the RTL"@@

#### REQ-SEC-1: secure boot with a hardware comparison

@@include doc/specification.md "REQ-SEC-1: secure boot with a hardware comparison"@@

#### REQ-SEC-2: a microphone-to-audio demonstration

@@include doc/specification.md "REQ-SEC-2: a microphone-to-audio demonstration"@@

#### REQ-SEC-3: a counter dashboard from the performance counters

@@include doc/specification.md "REQ-SEC-3: a counter dashboard from the performance counters"@@

#### REQ-SEC-4: Decaps takes the same cycles for valid and tampered input

@@include doc/specification.md "REQ-SEC-4: Decaps takes the same cycles for valid and tampered input"@@

#### REQ-SEC-5: a Zkr entropy source with hardware health tests

@@include doc/specification.md "REQ-SEC-5: a Zkr entropy source with hardware health tests"@@

#### REQ-SEC-6: first-order masked ML-KEM Decaps

@@include doc/specification.md "REQ-SEC-6: first-order masked ML-KEM Decaps"@@

#### REQ-SEC-7: a leakage assessment of the masked Decaps

@@include doc/specification.md "REQ-SEC-7: a leakage assessment of the masked Decaps"@@

#### REQ-VS-1: sensor sensitivity in counts per mV

@@include doc/specification.md "REQ-VS-1: sensor sensitivity in counts per mV"@@

#### REQ-VS-2: noise floor in mV

@@include doc/specification.md "REQ-VS-2: noise floor in mV"@@

#### REQ-VS-3: bandwidth, step response and load sweep

@@include doc/specification.md "REQ-VS-3: bandwidth, step response and load sweep"@@

#### REQ-VS-4: linearity and drift

@@include doc/specification.md "REQ-VS-4: linearity and drift"@@

#### REQ-VS-5: agreement with an external instrument

@@include doc/specification.md "REQ-VS-5: agreement with an external instrument"@@

#### REQ-VS-6: usefulness: per-cycle core activity

@@include doc/specification.md "REQ-VS-6: usefulness: per-cycle core activity"@@

#### REQ-VER-1: every instruction compared with a reference model

@@include doc/specification.md "REQ-VER-1: every instruction compared with a reference model"@@

#### REQ-VER-2: proofs for the retire stream and the bus

@@include doc/specification.md "REQ-VER-2: proofs for the retire stream and the bus"@@

#### REQ-VER-3: random programs and functional coverage, with the gaps listed

@@include doc/specification.md "REQ-VER-3: random programs and functional coverage, with the gaps listed"@@

#### REQ-VER-4: directed tests detect seeded faults

@@include doc/specification.md "REQ-VER-4: directed tests detect seeded faults"@@

#### REQ-VER-5: unit and SoC benches

@@include doc/specification.md "REQ-VER-5: unit and SoC benches"@@

#### REQ-VER-7: the benches can fail

@@include doc/specification.md "REQ-VER-7: the benches can fail"@@

#### REQ-VER-6: every published number comes from a document

@@include doc/specification.md "REQ-VER-6: every published number comes from a document"@@

#### REQ-VER-8: interrupts at random times, with the memory timing varied

@@include doc/specification.md "REQ-VER-8: interrupts at random times, with the memory timing varied"@@

#### REQ-TH-1: the harness is a build option

@@include doc/specification.md "REQ-TH-1: the harness is a build option"@@

#### REQ-TH-2: per-bit override of the switches and buttons

@@include doc/specification.md "REQ-TH-2: per-bit override of the switches and buttons"@@

#### REQ-TH-3: the physical switches are the default

@@include doc/specification.md "REQ-TH-3: the physical switches are the default"@@

#### REQ-TH-4: synchronised inputs

@@include doc/specification.md "REQ-TH-4: synchronised inputs"@@

#### REQ-TH-5: the harness cannot reach memory or security state

@@include doc/specification.md "REQ-TH-5: the harness cannot reach memory or security state"@@

#### REQ-TH-6: soft reset and hold

@@include doc/specification.md "REQ-TH-6: soft reset and hold"@@

#### REQ-TH-7: an atomic snapshot

@@include doc/specification.md "REQ-TH-7: an atomic snapshot"@@

#### REQ-TH-8: framing and errors

@@include doc/specification.md "REQ-TH-8: framing and errors"@@

#### REQ-TH-9: works when the CPU does not

@@include doc/specification.md "REQ-TH-9: works when the CPU does not"@@

#### REQ-TH-10: coexistence with the existing protocols

@@include doc/specification.md "REQ-TH-10: coexistence with the existing protocols"@@

#### REQ-TH-11: replies share the transmit line

@@include doc/specification.md "REQ-TH-11: replies share the transmit line"@@

#### REQ-TH-12: baud independence

@@include doc/specification.md "REQ-TH-12: baud independence"@@

#### REQ-TH-13: the CPU can use the harness too

@@include doc/specification.md "REQ-TH-13: the CPU can use the harness too"@@

#### REQ-TH-14: a small, cheap test feature

@@include doc/specification.md "REQ-TH-14: a small, cheap test feature"@@

#### REQ-TH-15: one test, two targets

@@include doc/specification.md "REQ-TH-15: one test, two targets"@@

#### REQ-TH-16: the permitted differences are listed

@@include doc/specification.md "REQ-TH-16: the permitted differences are listed"@@

#### REQ-TH-17: shown on the site

@@include doc/specification.md "REQ-TH-17: shown on the site"@@

#### REQ-TH-18: documentation for the next engineer

@@include doc/specification.md "REQ-TH-18: documentation for the next engineer"@@

#### REQ-TH-19: local or remote, chosen at the board

@@include doc/specification.md "REQ-TH-19: local or remote, chosen at the board"@@

## Specification revision history (appendix)

Copied from the "Revision history" section of `doc/specification.md` when the document is built. The figures in each
row are those at the time of that revision.

@@include doc/specification.md "Revision history"@@

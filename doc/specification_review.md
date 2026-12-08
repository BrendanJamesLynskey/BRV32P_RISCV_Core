# Specification review against INCOSE's Guide to Writing Requirements

Date: 6 Dec 2026. Subject: [specification.md](specification.md). The specification itself is unchanged by this review.

Update, 8 Dec 2026: the owner decided every open item (1b, 2a, 3a, 4b, 5a, 6a, 7a, 8a, 9a, 10a, 11b, 12a, 13a, 14a, 15a and 16, the three new requirements and the single owner of the 50 MHz timing, all as recommended) and the edits are in the specification and in RS 1.3. The findings below are the review as written on 6 Dec; where a decision applies, the revision history at the end of `doc/specification.md` (8 Dec 2026) says what changed.

## What was checked

The review is a desk read of the 82 requirement statements and their acceptance criteria in the requirement tables of `doc/specification.md` (ISA to verification, including the test harness). The traceability table and the rationale section were read for context only; the status column and the evidence were not re-checked.

Each requirement was read against the INCOSE Guide to Writing Requirements (GtWR), using the characteristics of a single requirement:

- C1 necessary, C2 appropriate, C3 unambiguous, C4 complete, C5 singular, C6 feasible, C7 verifiable, C8 correct, C9 conforming.

and the characteristics of a set of requirements:

- C10 complete, C11 consistent, C12 feasible, C13 comprehensible, C14 able to be validated, C15 correct.

The writing rules applied, cited by number and short name, are: R1 structured statements, R2 active voice, R4 defined terms, R5 definite articles, R7 vague terms, R8 escape clauses, R16 use of "not", R18 single thought, R19 combinators ("and", "or"), R22 enumeration, R26 absolutes, R34 measurable performance, R33 range of values (tolerances). Rule numbers follow GtWR version 3; version 4 renumbers some rules, so the names are the safer reference.

Severity: **major** means the finding affects verifiability or meaning; **minor** means wording. Suggested rewordings keep the intent of each requirement and do not loosen any criterion. Where a fix would change scope or what is measured, the finding says "for the owner to decide".

## Summary

- Requirements checked: 82.
- Requirements with no finding: 8. Requirements with at least one finding: 74.
- Findings on single requirements: 88 (33 major, 55 minor). Set-level findings: 11.
- Most requirements state a clear, checkable property, and many criteria are numeric (for example REQ-FPGA-5, REQ-ASIC-3, REQ-TH-14). The recurring problems are compound statements, undefined terms, criteria that do not test the statement, and results or history written into criteria.

Findings by characteristic or rule (a finding can carry more than one):

| Tag | Name | Findings |
|---|---|---|
| C1 | necessary | 2 |
| C3 | unambiguous | 15 |
| C4 | complete | 4 |
| C5 | singular | 12 |
| C6 | feasible | 3 |
| C7 | verifiable | 37 |
| C8 | correct | 6 |
| C9 | conforming | 4 |
| R1 | structured statements | 5 |
| R2 | active voice | 4 |
| R4 | defined terms | 15 |
| R5 | definite articles | 1 |
| R7 | vague terms | 38 |
| R8 | escape clauses | 2 |
| R16 | use of "not" | 4 |
| R18 | single thought | 21 |
| R19 | combinators | 3 |
| R22 | enumeration | 2 |
| R26 | absolutes | 7 |
| R33 | range of values (tolerances) | 5 |
| R34 | measurable performance | 13 |

## Findings on single requirements

| Requirement | Rule or characteristic | Finding | Suggested rewording | Severity |
|---|---|---|---|---|
| `REQ-ISA-1` | R7, C3 | "Every applicable" test: the set of tests that are not applicable is not in the text (the traceability row says three upstream tests are not applicable). | Keep the criterion and add the pointer: "... passes, apart from the upstream tests listed with their reasons in `tests/isa/run_isa.sh` output". The owner should confirm where the list lives. | major (resolved 6 Dec 2026: the three tests and the reasons are in the criterion) |
| `REQ-ISA-2` | R7, C7 | "runs correctly" has no stated reference; the criterion rescues it only by "the same sources", which are not named. | Statement: "Programs that mix 16-bit and 32-bit instructions give the same architectural results as the reference model." Criterion unchanged. | minor |
| `REQ-ISA-3` | R18, C5 | One statement holds at least eight separate behaviours (misaligned traps, ECALL, illegal instruction, reserved RV32C encodings, `mstatus.MPP`, unimplemented CSR, read-only CSR write, `WFI`). | Split into one requirement per behaviour, each keeping its present criterion text. This changes IDs and the traceability table, so for the owner to decide. | major |
| `REQ-ISA-3` | R7, R4, C3 | "the privileged architecture" names no version; "the right `mepc` and `mtval`" does not say what is right. | Name the privileged specification version (for the owner to state). Criterion: "`mepc` holds the address of the faulting instruction and `mtval` the faulting address, as the stated privileged specification defines them" (the definition is the standard's, not new). | major (mepc and mtval part resolved 6 Dec 2026; the privileged-specification version is for the owner) |
| `REQ-ISA-4` | R26, C6, C7 | "for every instruction sequence" is an unachievable absolute; the criterion says "up to a stated depth" and the traceability row gives depth 12 to 28 with multiply and divide as stand-ins. | For the owner to decide: keep the statement as the goal and add a numeric minimum depth to the criterion (R34), or restate the statement to match the depth proved. A rewording that only matches the present proof would loosen the claim. | major |
| `REQ-ISA-4` | R34 | "a stated depth": the depth is not in the requirement. | Criterion: "... pass for all inputs up to at least N cycles", with N chosen by the owner and recorded in `doc/verification/01-formal.md`. | minor |
| `REQ-ISA-5` | C7, C9, R16 | Not a testable statement: the criterion is "Stated as a limit"; the traceability row says "Not a checked property". The status "Met (as scoped)" is not one of the four status words defined at the top. | For the owner to decide: label it a constraint rather than a requirement, or give it a check (for example that `misa` reads `0x40001107`, with no S or U bit). Use one of the four status words. | major |
| `REQ-ISA-6` | R18, C5 | Instruction set, reservation rules, two trap causes and the aq/rl rule in one sentence. | Split into the instruction set (LR.W, SC.W, nine AMO*.W), the reservation rule and the misaligned-trap rule. Criterion text unchanged, divided to match. | minor |
| `REQ-ISA-6` | R7, C3 | "aq/rl accepted" does not say what the core does with the bits (executed, ignored, trapped). | State the behaviour: "the aq and rl bits are accepted and have no further effect" if that is the design (for the owner to confirm). | minor |
| `REQ-ISA-6` | C1, R4 | The sentence "Derived from what the Linux boot needs and written before the A extension was built" is provenance, not requirement text. | Move it to the rationale section (`### REQ-ISA-6`) and keep the statement to the behaviour. | minor |
| `REQ-ISA-6` | R7, C7 | "non-A cycle counts unchanged": unchanged against what baseline is not stated. | "... unchanged from the committed baseline" (name the baseline file). | minor |
| `REQ-ISA-7` | R18, R19, C5 | The instruction list, the 50 MHz clock and the `misa` value are three requirements in one; "each against Spike or the specification" also leaves open which check goes with which instruction. | Split the instruction set, the timing and the `misa` value. For the criterion, say which reference applies to which check. | minor (resolved 6 Dec 2026: +0.5 ns, as REQ-FPGA-5) |
| `REQ-ISA-7` | R34, R33, C7 | "Vivado setup slack of the board builds" has no limit. REQ-ISA-8 gives at least +0.5 ns; REQ-ISA-7 gives none, so the two B and Zc criteria are not alike. | Add "at least +0.5 ns (REQ-FPGA-5)". The owner should check the current slack figures first: if any build is under +0.5 ns the status would change. | major |
| `REQ-ISA-7` | R7, C3 | "at the board's 50 MHz clock" does not say what is meant (timing met, or a run at that clock). | "... and timing is met at the board's 50 MHz clock", which is what the criterion measures. | minor |
| `REQ-ISA-8` | C9, C7, R18 | The criterion carries dated measurements and history ("+1.238 ns ... +1.397 ns ... (4 Dec 2026; +1.464 and +1.351 ns before it) ... so this is Met"). A criterion should be a pass test, not a result log; the results belong in the traceability table. | Criterion: "... and Vivado setup slack of the board builds is at least +0.5 ns (REQ-FPGA-5)". Move the dated figures to the traceability row. | major |
| `REQ-ISA-8` | R18, C5 | Zcb, Zicond and the clock requirement together; the slack rule duplicates REQ-FPGA-5. | Split Zcb and Zicond, or point to REQ-FPGA-5 instead of repeating its limit. | minor |
| `REQ-UA-1` | R7, C7 | "full forwarding" is vague (forwarding from which stages to which). The criterion (stage registers match the trace) checks the trace tool, not that forwarding is full. | Add the forwarding paths as a table in the specification, then state: "The core forwards each result to every dependent instruction in the table without a stall." The test that checks this is for the owner to name. | major (resolved 6 Dec 2026: the forwarding paths are named) |
| `REQ-UA-2` | R4, R33 | "the ten cause counts" is not in the statement; "the CPI table" is not identified; "sum to the cycles lost" does not say exactly. | Name the CPI table file. If the check is exact, say "sum exactly to". | minor |
| `REQ-UA-3` | R22, R4, C4 | "Each predictor kind" and "selectable" do not list the kinds; the pass set is open. | List the predictor kinds in the statement. | major (resolved 6 Dec 2026: the five kinds are named) |
| `REQ-UA-3` | R18, C5 | Selectable, measured, conditional and jump prediction in one sentence; "before and after" does not say before and after what. | Split selection from measurement; name the baseline for "before". | minor |
| `REQ-UA-4` | R18, C5, C7 | Five properties in one statement (two caches, sizes, two-way, write-through, uncached window). The criterion tests only data correctness and the uncached window; sizes, associativity and write-through are not checked by it. | Split into one requirement per property, or add checks for sizes, associativity and write-through (for example a directed test that observes memory after a store). The extra checks may change the status; for the owner to decide. | major |
| `REQ-UA-4` | R4 | "the peripheral window" is defined only in REQ-MEM-2 and the criterion does not give its range. | "the peripheral window (`0x2000_0000` up, REQ-MEM-2)". | minor |
| `REQ-UA-5` | R2 | "A code write is seen by later fetches": passive voice with no actor. | "Instruction fetches after FENCE.I return the code that earlier stores wrote." | minor |
| `REQ-PERF-1` | R18, R19, C5 | A mandatory limit (at least 2.5) and a goal ("should reach 3.0") share one requirement, and "the fastest" configuration is not named. The criterion states no number and no check for 3.0. | Split into a mandatory requirement and a goal. Criterion: "... and CoreMark/MHz is at least 2.5 for the default configuration". Name the fastest configuration. | major |
| `REQ-PERF-1` | R18, C5 | "the simulation and the board give the same cycles" is a second requirement (it repeats REQ-FPGA-4 for CoreMark). | Move it to REQ-FPGA-4 or keep it as its own requirement. | minor |
| `REQ-PERF-2` | R34, C7 | No target: a report can only fail by being missing. | For the owner to decide whether a score floor is wanted. If not, say so in the rationale. | minor |
| `REQ-PERF-3` | R7, R18 | "should approach" is vague and a goal is mixed with a limit; "the fastest build" is not defined. | Split. Goal: "takes at most 428,167 cycles" (the criterion's own target) or drop "approach". Name the build and the pqm4 release. | minor |
| `REQ-PERF-4` | R8, R16, C7 | "unless the change records why" is an escape clause; "slower at the board clock" says time, but the criterion compares cycles, which do not depend on the clock. | For the owner to decide which is meant. If cycles: "A design change does not increase the cycles of any benchmark kernel unless the pull request records it as accepted." | major (rationale now says why cycles stand for time; the wording of "records why" is for the owner) |
| `REQ-EXT-1` | R18, R22, C4, C7 | Five features in one sentence; "saturating and packed operations" does not list the instructions, yet the criterion says "Every instruction". "a MAC interrupted in EX leaves the accumulator untouched" is a requirement hidden in the criterion. | List the instructions (or cite the file that does). Move the interrupted-MAC rule into the statement as its own requirement. | major |
| `REQ-EXT-2` | R7, C7 | "Each kernel" is not named; "the cycle gain over software is measured" has no value. | Name the kernels. For the owner to decide whether a minimum gain is wanted. | minor |
| `REQ-EXT-3` | R4, R5, C3, C7 | "the listed instructions": no list is in the requirement. The criterion compares two key and plaintext pairs, which shows equal timing for two inputs only. | List the instructions. For the owner to decide how many input pairs the check should use (R34). | major (resolved 6 Dec 2026: Zkt's list is given) |
| `REQ-EXT-4` | R7, C3 | "Finite-field instructions for GF(2^8) and GF(2)": the instructions are not listed; "different data" is not quantified. | List the instructions; state the number of data sets. | minor |
| `REQ-EXT-5` | R4, C3 | "q" is not defined in the statement; the instructions are not listed. | "Mod-q instructions (q = the ML-KEM modulus)" and list them. The value is for the owner to supply from the design. | minor |
| `REQ-MEM-1` | R1, C4 | Noun phrase with no behaviour. "a priority arbiter" does not say which master has priority. | "The fabric arbitrates between two masters by fixed priority, with <master> highest." The order is for the owner to supply. | major (resolved 6 Dec 2026: the masters, slaves and arbiter order are named) |
| `REQ-MEM-1` | R4, R26 | "VALID/READY rules" does not say which; "all inputs and all depths" is an absolute that the proof (unbounded, per the traceability row) can meet, but the criterion does not name the proof method. | Name the rules (the AXI4-Lite handshake rules) and the proof. | minor |
| `REQ-MEM-2` | R4, C3 | "as documented" points at no document; "partial decode" and "their addresses" give no addresses beyond `0x2000_0000`. | Give the map in the requirement or cite the document and section, including the harness slot at `0x2000_0800` (REQ-TH-13). | major (resolved 6 Dec 2026: the addresses and sizes are given) |
| `REQ-MEM-3` | C7, R7 | The criterion repeats the statement ("Eviction under load is exercised and checked") and has no pass condition; "under load" is undefined. | Criterion: "Under <a named access pattern> that forces evictions, every load returns what a flat memory returns." The pattern is for the owner to name. | major |
| `REQ-INT-1` | R2, R7 | "are taken precisely and return": "precisely" is not defined; "return" has no subject. | "The core takes a timer or UART-receive interrupt at an instruction boundary with `mepc` equal to the next instruction to execute, and `mret` resumes there." The wording of the boundary is for the owner to confirm against the design. | minor |
| `REQ-INT-2` | R18, R7, C4 | "The Machine-mode CSR subset is correct": the subset is not listed and "correct" is not defined. Three requirements share the sentence (the subset, CSR write before `mret`, non-writing CSR forms). | List the CSRs (or cite the table). Split the non-writing rule into its own requirement. | major (resolved 6 Dec 2026: the CSRs are listed) |
| `REQ-INT-2` | C9, C7 | The criterion records history ("the cases that exposed a bug pass after the fix"). | Criterion: "The directed CSR tests pass, including back-to-back reads of `minstret` that differ by 1 per instruction and the read-only forms on writable CSRs that leave them unchanged." | minor |
| `REQ-INT-3` | R18, C5 | 64-bit counters, user aliases and the ten cause counters in one sentence. | Split into counters and cause counters. | minor |
| `REQ-INT-3` | C8, R4 | "user aliases" in a Machine-mode-only core (REQ-ISA-3, REQ-ISA-5); "every marker" is not defined. | Say what the aliases are (read-only views readable in Machine mode) if that is the design. Define "marker". | minor |
| `REQ-INT-4` | C7, C8, R7 | "handled" is vague; the criterion "nesting is a software matter" is not a pass test and appears to contradict the statement. | For the owner to decide: keep nesting in the statement and give it a test, or remove it from the statement. Criterion for the GPIO part: "A test raises the GPIO interrupt and the handler runs and returns". | major (resolved 6 Dec 2026: the criterion now states what the test checks, nesting included) |
| `REQ-FPGA-1` | R7, C7 | "implements on" with a criterion of "completes with the resource use reported": no limit, and out-of-context is not the same as the whole SoC. | State what is built (the SoC top). Resource limits, if any, are for the owner to decide. | minor |
| `REQ-FPGA-2` | R7, C7 | "runs the core" is a board property but the criterion measures timing. "worst negative slack zero or better" is a contradiction in terms (a negative slack of zero). | "Every board build meets timing at 50 MHz (worst slack at least 0 ns)". | minor |
| `REQ-FPGA-3` | C7, C8, R7 | The statement says "Board power"; the criterion checks a tool estimate and says "the board measurement is separate", so the statement is not what is verified. "under the limit" and "at most 2.0 W" differ at the boundary. Conditions (the traceability row gives 40 C, still air) are not in the requirement. | For the owner to decide: add the board measurement as a criterion (status stays Partly met), or restate as an estimate. Put the conditions in the criterion and use "at most" in both. | major |
| `REQ-FPGA-4` | R7, C3 | "a program": one program or every program is not stated. | "... on every program in <list>, ..." with the list named by the owner. | minor |
| `REQ-FPGA-5` | R2, C7 | "is kept as features are added" is a process, not a testable state; the criterion is the testable part. | "Every board build has at least +0.5 ns of setup slack at 50 MHz" as the statement. | minor |
| `REQ-FPGA-6` | R18, C5, C1 | Places, routes, meets timing, loads and runs: it restates REQ-FPGA-2, REQ-FPGA-4 and REQ-FPGA-5. "Every build of the core" does not define a build. | Reference those requirements instead of repeating them; define "build". | minor |
| `REQ-ASIC-1` | R18, C7 | The flow requirement ("one script per kit") is not checked by the criterion; reporting the area duplicates REQ-ASIC-2. | Add a check that one script per kit exists and run it, or drop the clause. | minor |
| `REQ-ASIC-2` | R7, C3 | "the standard benchmarks" in the statement; the criterion names only CoreMark and ML-KEM. | Name the benchmarks in the statement. | minor |
| `REQ-SW-1` | R7, R4 | "the standard toolchain"; the criterion names the compiler but not its version. | State the version (for the owner). | minor |
| `REQ-SW-2` | R4, C3 | "the demo" and the FreeRTOS version or port are not named; "the model" is not identified (see set-level S-05). | Name the demo, version and model. | minor |
| `REQ-SW-4` | C6, C7, C8 | The criterion is "A boot log": no pass condition (login prompt, a stated message). The criterion itself says Linux "needs an MMU the core does not have" while REQ-ISA-5 excludes an MMU, so the requirement cannot be met in this release. | For the owner to decide: define boot success, and say whether the aim is a no-MMU Linux or a future MMU. Status stays Pending. | major |
| `REQ-SEC-1` | R4, C3, C7 | "the digest", "the reference" and "a rogue ROM" are not defined; "the properties ... are proved" does not say which. | Name the hash, the source of the reference and the proved properties (for the owner). | minor |
| `REQ-SEC-2` | R1, C7, R7 | A noun phrase; the criterion "pass in simulation" has no pass condition. The statement says microphone, the criterion tests simulation. | "The microphone-to-audio chain processes <a stated signal> and the output equals the model's" with the signal and model named. | major |
| `REQ-SEC-3` | R7, C7 | "draws the counters correctly" has no definition of correct; the timing clause repeats REQ-FPGA-2 and REQ-FPGA-5. | Define correct (pixels or counter values equal to a model); reference the timing requirements. | minor |
| `REQ-SEC-4` | R7, R34, C9 | "several keys" is not a number; the criterion carries a dated insertion ("added 1 Dec 2026 after the board run"). | State the number of keys; move the date to the revision history. | minor |
| `REQ-SEC-5` | R18, R34, C7 | Many requirements in one (four states, two health tests, access rule). "min-entropy per bit reported" has no limit, so the board part cannot fail; "(later)" is not a condition. "Specified before it was built" is provenance. | Split by function. Give a minimum min-entropy (for the owner to set) or call the board part a characterisation. Move provenance to the rationale. | major |
| `REQ-SEC-6` | R18, R19, R7, C5 | About eight separate functions (masked products, refresh, arithmetic-to-boolean decode, boolean compare, masked sampling, mask generator, Keccak exclusion) in one sentence. "a small generator" is vague. The title promises first-order masking while the criterion says security is "not made here". | Split by function. Define "small" or remove it. State that the requirement is functional equivalence and that security is REQ-SEC-7. | major |
| `REQ-SEC-7` | R7, R34, C7 | "short windows", "a small N" and a "placeholder" noise level are not quantified, so a result could not be compared with the criterion. The measured part is "later". | Give N, the window lengths and the noise level, or label them as set by the bench and recorded with each result. | major |
| `REQ-VS-1` | R7, R34 | "several steady load levels" is vague; "brief D9-pre" is not in the specification; no target sensitivity. | State the number of levels; cite the brief or remove the reference. | minor |
| `REQ-VS-3` | R7, R34, C3 | "follows", "resolved" and "the corner" are not defined (for example the -3 dB point). | Define each (for the owner). | major |
| `REQ-VS-4` | R7, R34 | "the expected droop range" and "linearity" have no values or limit. | State the range and a residual limit (for the owner). | minor |
| `REQ-VS-5` | R33, C7 | "agree ... differences explained": no tolerance, so agreement cannot fail. | State a tolerance (for the owner). | major |
| `REQ-VS-6` | R7, R34, C7 | "Usefulness" and "sees per-cycle core activity" are undefined; the criterion reports "the traces needed" with no limit; the leaky operation is not named. | Name the operation; give the TVLA threshold (4.5, as in REQ-SEC-7) and a trace budget if one is wanted. | major |
| `REQ-TH-1` | R7 | "exactly as before": before what is not stated. | "exactly as in the build without the harness at <commit>". | minor |
| `REQ-TH-2` | R18, C6, C8 | One 32-bit write is said to set "mask and value" for "the 16 switches and the 5 buttons". The 21 bits need 42 bits for mask and value (40 with SW15 excluded), which a 32-bit write cannot hold. The register layout in `test_harness.md` may resolve this. | For the owner to check against the register map and correct the statement or the layout. | major (resolved 6 Dec 2026: the requirement now names the two registers) |
| `REQ-TH-4` | R33, C8 | The statement says "within 2 clocks"; the criterion says "within 3 clocks" (REQ-TH-19 also says 3). | For the owner to decide which figure is intended; the criterion and the statement should then agree. The criterion must not be loosened to match. | major (resolved 6 Dec 2026: the criterion checks both paths; a unit test measures the button path, 1 clock) |
| `REQ-TH-5` | R26, R16, C7 | "cannot read or write" is an absolute verified by listing the outputs; the criterion says "No new formal proof". | Say the check is a review of the output list, or add a proof (for the owner). | minor |
| `REQ-TH-6` | R7, R1 | "hold (a reset level)" is a fragment; the banner check depends on one program. | "A hold bit keeps the SoC in reset for as long as it is set." | minor |
| `REQ-TH-7` | R7, R34 | "long after the capture" is not quantified. | State the delay used in the test. | minor |
| `REQ-TH-8` | R18, R4 | Several error cases in one sentence; "hunting" is undefined in the requirement. | Define "hunting" (waiting for a sync byte) or cite `test_harness.md`. | minor |
| `REQ-TH-9` | R1, R7 | No subject; "hung" is vague (the criterion defines it). | "The harness answers reads and writes while the CPU is hung or in reset." | minor |
| `REQ-TH-10` | R26, C7 | "never sees more than the sync byte" is an absolute shown by a finite test. | State the test as evidence for the claim, or add a proof (for the owner). | minor |
| `REQ-TH-12` | R4 | "the ruler" is undefined in the requirement. | "within 3 % of the nominal rate" if that is the meaning. | minor |
| `REQ-TH-13` | R7, C3, C7 | "a CPU write in the same clock as a host write is applied first" does not say whose write wins or the end value; the criterion says only "the same-clock case is checked". "new bridge slot" is time-relative. | "When a CPU write and a host write arrive in the same clock, the CPU write is applied first and the host write second, so the register holds the host value." The order is for the owner to confirm. | major (resolved 6 Dec 2026: the outcome (the host value remains) is stated and checked) |
| `REQ-TH-16` | C7 | The check fires only on code that is "marked" target-specific; an unmarked difference is not detected. | Say so in the criterion, or add a check that does not rely on marking. | minor |
| `REQ-TH-17` | R1, R8 | A noun phrase; "until the board results exist" is a time condition. | "The site has a 'Test harness' section labelled IN PROGRESS while board results are Pending." | minor |
| `REQ-TH-18` | R7, C7 | "the next engineer" is vague; "each REQ-TH id has evidence here" is circular; the criterion carries a Pending item while the status is Met. | "The harness document states ..." (drop the audience). See S-09 on the status. | minor (resolved 6 Dec 2026: the board count is reported, the stale Pending note removed) |
| `REQ-TH-19` | R18, C5 | Selector rule, LED, reply bit and snapshot bit in one sentence; the SW15 rule repeats REQ-TH-2. The board part "SW15 up is Pending" sits inside a Met requirement. | Split; refer to REQ-TH-2 for SW15 and see S-09. | minor (board part resolved 6 Dec 2026: the LOCAL run on the board is recorded) |
| `REQ-VER-1` | R7, R26 | "every change" is undefined (commit, pull request); "every instruction" is tested only through the ISA tests. | "on every pull request" (or the real trigger) and name the test set. | minor |
| `REQ-VER-2` | R16, R34, C7 | "not only by test" is a negation; "their depth is stated" gives no minimum. | "The retire stream and the bus are checked by formal proof in addition to test." Add a minimum depth (for the owner). | minor |
| `REQ-VER-3` | R34, C7 | "functional coverage" has no target. | State a coverage goal, or say the requirement is to list empty cells only. | minor |
| `REQ-VER-4` | R7, C3 | The statement says "seeded faults"; the criterion covers "each mutant ... with a behaviour removed", a narrower set. REQ-VER-7 asks for at least 90%, VER-4 for each (see S-06). | Align the two terms and define a seeded fault. | major |
| `REQ-VER-6` | R26, C7 | "Every number published": the criterion checks only the site build, not other places where numbers appear (README, documents). | State the scope ("every number on the site") or extend the check. | major |
| `REQ-VER-7` | R26, R33 | "each detects seeded faults" reads as all, while the criterion allows 10% survivors. | "Each bench kills at least 90% of the seeded faults in its block". | minor |
| `REQ-VER-8` | R2, R18, R7 | Passive ("are checked"); several checks in one; "memory timing varied" is vague; the criterion "(56 of 56 runs)" is a result, not a threshold. | Say how many runs are required and how timing is varied. | minor |

## Set-level findings (C10 to C15)

| Id | Characteristic | Topic | Finding |
|---|---|---|---|
| S-01 | C10, C11 | Gaps | Peripherals (UART, GPIO, timer), reset behaviour, interrupt latency, PMP or debug support, and the privileged and unprivileged ISA versions have no requirement of their own. REQ-MEM-2 and REQ-INT-1 touch them only through tests. Whether they are wanted is for the owner to decide. |
| S-02 | C10 | Gaps | No requirement bounds resource use (REQ-FPGA-1 reports it) or Fmax; REQ-PERF-2, REQ-EXT-2 and the REQ-VS set report without a limit. |
| S-03 | C13 | Form (R1) | No statement uses a verb such as "shall"; most are present-tense or noun phrases (REQ-MEM-1, REQ-EXT-1, REQ-SEC-2, REQ-TH-17). The specification does not say that present tense means "required". "should" is used in REQ-PERF-1 and REQ-PERF-3 for goals. Adding one sentence at the top to fix the convention would settle both. |
| S-04 | C12 | Overlap | Timing at 50 MHz is required in REQ-FPGA-2, REQ-FPGA-5, REQ-FPGA-6, REQ-ISA-7, REQ-ISA-8, REQ-SEC-3 and REQ-TH-14. Equal board and simulation cycles are in REQ-FPGA-4, REQ-FPGA-6 and REQ-PERF-1. SW15 is never overridden in REQ-TH-2 and REQ-TH-19. Data-cache correctness is in REQ-UA-4 and REQ-MEM-3; CSR traps in REQ-ISA-3 and REQ-INT-2. One home plus references would avoid divergence. |
| S-05 | C13 | Terms | "the model" (REQ-SW-2, REQ-INT-1), "the reference model" (REQ-ISA-1, REQ-VER-1), Spike, QEMU and "a second implementation" (REQ-SW-3) are not tied to a glossary. "performance counters": REQ-TH-7 counts 15 while REQ-INT-3 gives `mcycle`, `minstret` and ten cause counters; the arithmetic is not shown. Formatting of percentages differs ("3 %" in REQ-TH-12, "90%" in REQ-ASIC-3 and REQ-VER-7). |
| S-06 | C11 | Conflict | REQ-VER-4 requires every mutant with a behaviour removed to fail a directed test; REQ-VER-7 requires at least 90% of seeded faults killed per block. The populations differ, but the thresholds read as inconsistent. |
| S-07 | C11 | Conflict | REQ-ISA-3 and REQ-ISA-5 give a Machine-mode-only core without an MMU; REQ-SW-4 (Linux) needs an MMU, per its own criterion; REQ-INT-3 asks for user aliases. See the per-requirement findings. |
| S-08 | C11 | Conflict | REQ-TH-4 (2 clocks) against its criterion (3 clocks); REQ-TH-2 mask and value width against 32 bits. |
| S-09 | C14, C15 | Status | Per the status definitions, Met means a measurement or proof backs the requirement. REQ-TH-18 and REQ-TH-19 carry Pending board items and are marked Met; REQ-TH-10 lists a board result of 0 false triggers while REQ-TH-18 says the board false-trigger rate is Pending. REQ-ISA-5 uses "Met (as scoped)", not a defined word. The owner should decide whether these become Partly met or the criteria drop the board clauses. |
| S-10 | C14 | Validation | Several requirements are characterisations without a pass level (REQ-VS-1 to REQ-VS-6, REQ-PERF-2, REQ-SEC-7's board part). They cannot fail, so Met or Pending cannot be told apart from done and not done. Whether to add thresholds is for the owner to decide. |
| S-11 | C13 | Order and provenance | REQ-VER-7 appears before REQ-VER-6 in the table and in the rationale. "Specified before it was built" appears in REQ-ISA-6, REQ-SEC-5 to REQ-SEC-7 and REQ-VS-1; the rationale section is the place for it. |

## Requirements with no finding

`REQ-ASIC-3`, `REQ-SW-3`, `REQ-VS-2`, `REQ-TH-3`, `REQ-TH-11`, `REQ-TH-14`, `REQ-TH-15`, `REQ-VER-5`.

## What this review does not cover

- It is a desk review of the text. No test, proof, log or board result was re-run or re-checked, and statuses were not audited against evidence.
- The traceability table and the rationale section were used for context, not reviewed line by line.
- Documents the requirements point to (`doc/b_extension.md`, `doc/zcb_zicond.md`, `doc/test_harness.md`, `doc/a_extension.md`) were not read, so a finding about a missing definition may be answered there.
- The technical correctness of the design choices (for example the cache sizes or the 50 MHz clock) is not judged.
- It is a desk review against the characteristics and rules of GtWR version 3, cited by number and name; it does not quote the guide.
- No change was made to the specification. The rewordings are suggestions; any that touch scope are marked for the owner.

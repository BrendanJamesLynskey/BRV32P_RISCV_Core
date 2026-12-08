# Directed tests against seeded RTL faults (REQ-VER-4)

A test that passes proves little unless it would fail on a broken design. Each entry of
[`tests/mutants/core_mutants.py`](../../tests/mutants/core_mutants.py) removes or breaks one behaviour that a directed test
exists to check: a single text change to one RTL file (the same change at every place the text occurs, when the entry says so). [`tests/mutants/run_core_mutants.py`](../../tests/mutants/run_core_mutants.py)
applies each to a copy of the RTL and runs all the directed tests (`tests/isa/run_isa.sh directed/...`, in lockstep with
Spike); a mutant is killed when at least one directed test fails. A run in which no test ran counts as an error, not a
survivor, and so does a mutant whose old text is not found exactly as many times as the entry declares (`count`, default 1). The nightly workflow runs it (`.github/workflows/nightly-verif.yml`, job `core-mutants`).

**Result, 8 Dec 2026 (main c8c49e7 plus this change, Icarus, local run without Spike, the directed tests' own checks):** `div_guard_removed` re-run after it went invalid on 7 Dec (the reference expression added in 2d13531 matched its old text a second time): killed by `directed/btb_alias_div`, test case 3. The full gate runs in the nightly job.

**Result, 6 Dec 2026 (main 41ff845 plus this change, Icarus, local run):** 11 of 11 killed.

| Mutant | What it breaks | Result | Directed tests that fail |
|---|---|---|---|
| `fencei_no_invalidate` | FENCE.I does not invalidate the I-cache: stale code runs after a patch | killed | `directed/btb_alias_div`, `directed/fence_i_fill`, `directed/fence_i_warm` |
| `misaligned_word_no_trap` | a misaligned word load or store does not trap | killed | `directed/amo_misaligned`, `directed/amo_resv_trap`, `directed/dsp_agu`, `directed/gf`, `directed/misaligned`, `directed/mq` |
| `trap_pc_always_ex` | an exception raised in MEM records the next instruction's PC in mepc | killed | `directed/csr_illegal`, `directed/dsp_agu`, `directed/gf`, `directed/mq`, `directed/ras_calls`, `directed/zkr_lockstep`, `directed/zkr_seed` |
| `div_guard_removed` | a taken prediction for a divide flushes EX while the divide is in it (the board-soak bug); the guard is removed from the design's mispredict expression and from the simulation-only reference `branch_mispredict_ref`, so that a directed test, not the reference's `MISPREDICT MISMATCH` self-check, has to catch it (`count` 2) | killed | `directed/btb_alias_div` |
| `no_interrupts` | no interrupt is ever taken | killed | `directed/amo_resv_trap`, `directed/dsp_irq`, `directed/gpio_irq`, `directed/timer_irq` |
| `mret_keeps_mie_clear` | MRET does not restore MIE from MPIE | killed | `directed/amo_resv_trap`, `directed/csrw_mret`, `directed/dsp_irq`, `directed/gpio_irq`, `directed/timer_irq` |
| `mpp_reads_zero` | mstatus.MPP reads 0 instead of 0b11 (the bug found by the unit benches) | killed | `directed/csr_counters_exact`, `directed/csr_illegal`, `directed/mstatus_mpp` |
| `csr_never_illegal` | an unimplemented CSR, or a write to a read-only one, does not trap | killed | `directed/csr_illegal` |
| `periph_cached` | peripheral accesses go through the D-cache (a second read of the timer returns the cached value) | killed | `directed/gpio_irq`, `directed/periph_uncached` |
| `hw_loop_never_back` | a hardware loop never branches back: its body runs once | killed | `directed/dsp_loop`, `directed/dsp_ras_loop` |
| `gpio_no_edge` | a GPIO input edge never sets its interrupt status | killed | `directed/gpio_irq` |

The unit benches have their own mutation check, 262 faults in twelve blocks (REQ-VER-7,
[03-cocotb-pyuvm.md](03-cocotb-pyuvm.md)); the mutants here are for the directed tests, at the level of the whole core.
Per-extension mutant results recorded before this list was committed are in `doc/a_extension.md` (11 of 11) and the
extension pages.

**What it does not show.** Eleven faults sample the behaviours the directed tests target; they are not every behaviour of
the core. A fault that changes only timing (a cycle more, the same results) is not a mutant here: the cycle-count gate
(REQ-PERF-4) and the counter tests watch timing.

# The entropy source: the Zkr `seed` CSR

BRV32P has a hardware entropy source behind the ratified RISC-V Zkr `seed` CSR (address 0x015). This page explains
what Zkr promises, what it leaves to software, why a ring-oscillator source is harder on an FPGA than it looks, how
each part was tested, and what the board measurement still has to show. It is the first stage of the power-analysis
work: masking (a later stage) needs fresh random numbers, and this is where they start.

**Status.** Specified (`REQ-SEC-5` in `doc/specification.md`) before it was built. Built and tested in simulation
against a behavioural noise model that has no entropy. The ring-oscillator source ran on the board on 7 December 2026,
in a capture bench of its own (below), and the NIST SP 800-90B reference tool puts its raw bits at **0.566 to 0.774
bit of min-entropy per sample** over three builds, at the core's sampling rate. That meets the requirement's
criterion. It is a figure for this source on one board in a bench, not yet for the source inside a core build.

## What Zkr guarantees, and what it leaves to software

Software reads `seed` and gets 32 bits: the top two (OPST) say what state the source is in, the low 16 carry entropy.

| OPST | State | Meaning | Bits 15:0 |
|------|-------|---------|-----------|
| 00 | BIST | Built-in self-test running (here: the first 1024 raw samples go through the health tests) | 0 |
| 01 | WAIT | Healthy, but 16 new bits are not ready yet; read again | 0 |
| 10 | ES16 | 16 bits of entropy | the bits |
| 11 | DEAD | Unrecoverable failure; only a reset leaves it | 0 |

Bits 29:16 are reserved and read 0. Reading ES16 **consumes** it: the next read is WAIT until 16 more bits exist, so
the same bits are never handed out twice.

Zkr guarantees the interface: the states, that a value is given once, and that a failed source says DEAD instead of
giving bad bits. It does **not** guarantee the bits are uniform or independent. The bits are raw noise-source output
with a claim of entropy, not random numbers. Software must **condition** them (hash many ES16 reads, for example into
a seed for a deterministic random bit generator, per NIST SP 800-90A/C) before using them as keys or masks, and must
treat DEAD as a hard error rather than retrying forever. The hardware does not hash, because a conditioner you cannot
see is a place to hide a weak source.

### Access rules: what is and is not implemented

The ratified spec says: `seed` must be accessed with a write, and the written value is ignored.

Implemented:
- `seed` at 0x015 reads the source; a read that completes consumes an ES16 value.
- A read-only access traps as an **illegal instruction** (mcause 2) with no CSR access and no register write:
  CSRRS or CSRRC with rs1 = x0, and CSRRSI or CSRRCI with a zero immediate. Writing rd = x0 does not change that.
  Accesses that write do not trap: CSRRW, CSRRWI, and CSRRS/CSRRC with rs1 != x0 or a nonzero immediate.
- The written value is ignored (no port carries it to the source).

Not implemented, because the core has only machine mode: `mseccfg` and its `USEED`/`SSEED` bits, which decide whether
user and supervisor code may read `seed`. With no U or S mode there is nothing for them to guard. A core that adds
those modes must add the check; until then the CSR is machine-mode only. Also: `mtval` of the illegal-instruction
trap is 0, as for every illegal instruction on this core (not the instruction bits).

## The source

`rtl/periph/zkr_entropy.v` wraps a raw bit source, the health tests, a small pool that XORs `FOLD` (4) raw samples into
each of the 16 bits, and the state machine. The fold is only a cheap way to raise the entropy per output bit if the raw
bits are biased; it is not a conditioner and does not make a weak source strong.

**Sources** (chosen at build time):
- `rtl/periph/zkr_ro_source.v`, the FPGA source, used with ``define BRV32P_ENTROPY_RO``: eight free-running rings of
  3, 5, 7, ... 17 inverters (each a combinational loop of LUTs), XORed and sampled by the system clock through two
  flip-flops. The entropy is the phase jitter the rings accumulate between samples.
- `rtl/periph/zkr_noise_model.v`, the default, **a simulation model and not an entropy source**: a deterministic
  xorshift generator thresholded to a biased coin (P(1) = 0.547). A build without `BRV32P_ENTROPY_RO` uses it, so it
  is made **fail-safe in synthesis**: under `SYNTHESIS` its raw output is stuck at 1, the repetition-count test trips
  during BIST, and `seed` reads DEAD. A hardware build that forgets the define therefore gives no entropy at all,
  never a predictable sequence presented as entropy (the out-of-context Vivado runs are such builds: their area and
  timing exclude the ring oscillators). It has a fault injection (`+zkr_stuck_at=N`: from raw sample N on
  it outputs 1) so the tests can kill the source.

**Health tests** (`zkr_health.v`), on the raw samples before folding, as NIST SP 800-90B describes them:
- *Repetition count*: 41 identical samples in a row fail. A source that sticks at 0 or 1 is caught in 41 samples.
- *Adaptive proportion*: in a window of 1024 samples, if 793 or more equal the window's first sample, fail. This
  catches a heavily biased source.

Both cutoffs are for a false-alarm rate of 2^-20 per test and an **assumed** min-entropy of 0.5 bit per raw sample
(RCT: 1 + ceil(20/H) = 41; APT: 1 + the 1 - 2^-20 quantile of Binomial(1024, 2^-H) = 793, computed exactly). The 0.5
is a guess to be replaced by the measurement. Any failure at any time makes the state DEAD, held until reset.
These tests catch a source that has died or is grossly biased. They cannot see a source that looks random but is
predictable: a ring pair locked in a slow pattern passes both.

## Why ring oscillators can fail on FPGAs

A ring of an odd number of inverters oscillates at a rate set by the gate delays, and the tiny timing noise
(jitter) in each edge is the entropy. On an FPGA this goes wrong in several ways, all of which the health tests
only partly see:
- **Locking.** Rings routed close together couple through the supply and the routing and pull each other onto a
  common frequency, so their phases stop drifting apart and the XOR of them becomes periodic. Different lengths help
  but do not prevent it.
- **Supply and clock coupling.** The core's own switching noise modulates the rings. If the sampled bit follows the
  supply ripple (a buck converter's switching, a software loop) the "randomness" is that ripple, which an attacker
  who can influence the supply also controls.
- **Deterministic jitter.** Not all timing variation is thermal noise; some is predictable. Only thermal-like noise
  counts as entropy, and a measurement of raw bits cannot tell the two apart without a model of the oscillators.
- **Toolchain.** Synthesis must keep the loops (they look like errors), and place-and-route decides how close the
  rings sit. The result differs per device and per build, so it must be re-measured whenever the design changes.
- **Sampling too fast.** Sampling every few clocks takes less jitter accumulation than one ring period needs for a
  random phase; the sample divider (64 in `zkr_ro_source.v`) is a parameter to tune by measurement.

## How it was tested

| Check | Result |
|-------|--------|
| `tests/run_zkr_tests.sh` (Icarus), normal flow | BIST for 1024 samples (4096 clocks), then WAIT and ES16; six ES16 values in 5629 cycles; reading ES16 gives WAIT at once; reserved and non-ES16 bits 0; never DEAD |
| same, the health tests alone | 40 identical samples pass, the 41st trips the RCT and the flag is held; an alternating stream trips nothing; an 80 % biased stream trips the APT and not the RCT |
| same, source stuck from sample 300 (inside BIST) | DEAD after 1359 cycles; holds for 20,000 cycles with reads; a reset gives BIST again |
| same, source stuck from sample 2000 (after start-up) | DEAD after 8152 cycles; holds; reset clears it |
| `tests/directed/zkr_seed.S` on the core | first read BIST; ES16 appears; a read consumes it (next read is WAIT); sixteen values not all equal; a write value is ignored; the four read-only forms trap with mcause 2 and leave rd alone; the forms that write do not trap |
| `tests/directed/zkr_dead.S` with `+zkr_stuck_at=1500` on the core | ES16 seen first, then DEAD, and DEAD for 20,000 further reads |
| `tests/directed/zkr_lockstep.S` | in lockstep with Spike (with Zkr): the seed accesses and the four traps match instruction for instruction; `tests/isa/lockstep.py` masks the register write of every `seed` access like it masks the counters, since the values differ by design |
| SVA proofs, `tests/formal/run_sva.sh zkr` (sby, k-induction with `smtbmc boolector`, unbounded) with a completely free raw source, free CSR access and a free instruction word | DEAD is sticky until reset; entropy bits are 0 outside ES16 and reserved bits 0; ES16 never appears before BIST ends, and a read ES16 is gone; a health failure leads to DEAD and is held; the decoder makes exactly the read-only forms illegal; the CSR file returns the source value at 0x015 and asserts the read-complete strobe exactly then |

Limits of these: they test the logic against a model, not the physics. The proofs say DEAD stays until reset because
the health flags are themselves held until reset (a mutation that drops the explicit hold in `dead` still passes for
that reason; a mutation of the decoder rule fails the proof). Spike has its own entropy source, so lockstep checks
the instruction stream and traps, not values. The polling tests are not run in lockstep because their loop counts
differ from Spike's.

## On the board (7 December 2026): raw bits and their min-entropy

All figures in this section are **board measurements** on one Nexys A7-100T, temperature neither controlled nor recorded.
The first look below (`fpga/entropy/host/analyse.py`) uses two of the ten SP 800-90B estimators as written in this
repository; the figures that count are the NIST reference tool's, in "The NIST tool" further down.

**The bench.** `fpga/entropy/rtl/entropy_board.v` instantiates the core's own source, `rtl/periph/zkr_ro_source.v`,
unchanged, at the core's board clock (50 MHz from the MMCM, `board_clk.v`). It keeps one sample every DIV clocks,
which is the same as building the source with `SAMPLE_DIV` = DIV, fills 2^20 samples into block RAM and then sends
them over the UART with a checksum (`fpga/entropy/host/capture.py`). A restart mode holds the source in reset for
64 clocks before each of 1024 rows of 1024 samples, so every row starts at the same time after release: the restart
test of SP 800-90B section 3.1.4. The bench was checked in simulation first (`fpga/entropy/sim.sh`, with a mock
source in place of the rings: every bit of a continuous capture matches the mock's sequence, and in restart mode
every row is identical, which is what the restart test must be able to catch).

**What synthesis made of the rings.** Each ring has one LUT fewer than its stage count: the enable gate and the first
inverter share a LUT, so the eight rings are loops of 2, 4, ... 16 LUTs (Vivado's LUTLP-2 report lists all eight as
allowed loops). The number of inversions round each loop stays odd, so they still oscillate.

**Three builds.** The same RTL with three placer directives. Builds 0 and 1 place the ring LUTs differently; build 2
put all 72 ring LUTs in the same sites as build 0, but the routing differs.

| Build | Ones fraction (DIV 64, 8 captures) | Lowest estimate, DIV 64 | Lowest estimate, DIV 1 to 4 | After folding 4 to 1, DIV 64 |
|-------|------------------------------------|-------------------------|-----------------------------|------------------------------|
| 0 | 0.547 to 0.548 | 0.864 bit per sample | 0.814 | 0.986 |
| 1 | 0.524 to 0.526 | 0.925 | 0.919 | 0.988 |
| 2 | 0.584 to 0.585 | 0.769 | 0.755 | 0.985 |

Each capture is 2^20 samples; DIV 64 has 8 captures per build, DIV 1, 2, 4, 16, 256 and 1024 one each. "Lowest
estimate" is the smaller of the most-common-value estimate (section 6.3.1, with its 99 % upper bound) and the
Markov estimate (section 6.3.3) over those captures.

What the numbers say:
- **The bias is set by the build, not by the divider.** The ones fraction is the same at DIV 1 and DIV 1024 within a
  build, but moves from 0.524 to 0.585 between builds, even between two builds with the rings in the same sites. Most
  of the estimate's shortfall from 1 bit is that bias. The placement changes the answer, as expected, so every build
  that ships needs its own measurement.
- **Sampling too fast shows.** At DIV 1 to 4 the bits are correlated: lag-1 to lag-4 autocorrelations up to +0.048
  (build 0, DIV 4), against a noise level of about ±0.003 for 2^20 samples, and the Markov estimate drops. From DIV 16
  on the autocorrelations stay within ±0.005 to lag 8, and the estimates do not change with the divider.
- **The restart test fails at DIV 1 and passes at DIV 64, on all three builds.** After a reset the rings start
  in step. For the first 50 clocks (74 on build 2) many sample positions are nearly always 0 or always 1 (in each
  build, 23 to 30 of the first 74 positions have a ones fraction outside 0.3 to 0.7). At DIV 64 every sample is
  later than that, no row or column passes the cutoff (for example build 0: highest count 612 against a cutoff of
  653), and no row equals the first. In the core this transient is covered twice over: the source samples every 64
  clocks, and the built-in self-test discards its first 1024 samples (65,536 clocks) before `seed` gives ES16.
- **Folding hides weakness from these two estimators.** The XOR of 4 samples (`FOLD` = 4) gives 0.985 or more on
  them. That is not an entropy gain to claim: if the raw bits hold less entropy than the estimators see, folding
  hides it. The NIST tool shows exactly that (below).

### The NIST tool

`fpga/entropy/host/run_nist.sh` runs the NIST SP 800-90B reference implementation (github.com/usnistgov/
SP800-90B_EntropyAssessment, commit 87c104d, built locally) on the bits kept in `fpga/entropy/logs/2026-12-07/`:
`ea_non_iid -a` on one DIV 64 capture of 2^20 samples per build, then `ea_restart` on the restart captures (the
first 1000 rows and 1000 columns of each, as the tool expects) with that result as H_I. Its outputs are in
`fpga/entropy/logs/2026-12-07/nist/`.

| Build | MCV | Collision | Markov | Compression | t-Tuple | LRS | MultiMCW | Lag | MultiMMC | LZ78Y | Restart (DIV 64) | **Min-entropy** |
|-------|-----|-----------|--------|-------------|---------|-----|----------|-----|----------|-------|------------------|-----------------|
| 0 | 0.865 | 0.848 | 0.868 | **0.683** | 0.854 | 0.978 | 0.867 | 0.820 | 0.865 | 0.865 | passed, H_r 0.701, H_c 0.685 | **0.683** |
| 1 | 0.926 | 0.893 | 0.930 | **0.775** | 0.907 | 0.946 | 0.931 | 0.995 | 0.926 | 0.926 | passed, H_r 0.794, H_c 0.774 | **0.774** |
| 2 | 0.770 | 0.756 | 0.772 | **0.567** | 0.756 | 0.955 | 0.772 | 0.957 | 0.770 | 0.770 | passed, H_r 0.566, H_c 0.566 | **0.566** |

Bits of min-entropy per raw sample (1-bit samples). The minimum is the figure SP 800-90B reports, here the
compression estimate in every build, then lowered slightly by the restart test in builds 1 and 2. At DIV 1 the
restart sanity check fails in all three builds, as the first look found.

What follows from the tool's figures:
- **The source meets the health tests' assumption, with a thin margin in one build.** The cutoffs (41 and 793 of
  1024) were set for 0.5 bit per sample, and every build measured above it; build 2 by 0.066 bit. At 0.566 the
  cutoffs at the same 2^-20 false-alarm rate would be 37 and 763, so the built ones stay valid and catch a failing
  source a little later than they could. They stay at 0.5: a different build can land lower than build 2, and a
  cutoff set too tight raises false alarms on a healthy source.
- **`FOLD` need not rise.** Each ES16 value draws on 64 raw samples, so at the lowest figure it rests on about 36 bits
  of min-entropy (64 x 0.566) for 16 output bits. Software must still condition the values before use.
- **Folded bits.** The tool on the folded stream (4 to 1, so 262,144 samples, below the 1,000,000 the standard asks
  for, so indicative only) gives 0.867, 0.818 and 0.799: well below the 0.985 the two estimators showed.
- **The tool finds nothing beyond the bias.** As a control, the same tool was run on 2^20 independent bits from a
  software generator with each build's ones fraction (0.548, 0.525, 0.585; `run_nist.sh` makes them): it gives
  0.691, 0.771 and 0.567, within 0.01 of the board's figures, and the compression estimate is the lowest there too.
  Even unbiased independent bits get only 0.878 from it, so the estimate is conservative for 1-bit samples. The
  shortfall from 1 bit is the build's bias plus that conservatism; the estimators see no locking or other structure
  in the rings' output.

**What a statistical test cannot show.** No test on the output can tell thermal jitter from a deterministic but
complicated oscillation; only a model of the rings can. The figures above bound what a predictor of these kinds
could do, not what an attacker with a model of the rings could do. The data files hold a DIV 64 capture and both
restart captures per build, packed 8 samples per byte with the first sample in bit 0.

**Not covered by this run.** The source inside a core build (its placement differs again), the core running beside it,
temperature, a disturbed supply, and more than one board.

## What the board measurement will need

Steps 2 and 5 are done (above), and steps 1, 3 and 4 in part. Still to do:
1. Done in a separate bench rather than a debug path in the core: raw samples (before folding and before the health
   tests) over the UART, 2^20 per capture, the divider as a variable. A core build with ``define BRV32P_ENTROPY_RO``
   has not been measured. It has run (14 Dec 2026, board, the masked ML-KEM build of `doc/kem_demo.md`): the health tests
   passed start-up and the masked Decaps drew its 16 ES16 values on every run, which shows only that the source was not
   stuck, not how much entropy it gives.
2. Done: the NIST reference tool, all ten non-IID estimators and the restart test, on the raw bits of three builds
   (the folded bits indicative only, too few samples).
3. Three builds done. Still to do: more builds (the placement changes the answer), temperatures if possible, with the core idle and with
   it busy, to see supply coupling; a run with the board's supply deliberately disturbed (for example a switching
   load) to see whether the bits follow it. Say plainly if the rings lock or follow the supply.
4. Decided for now: the cutoffs keep 0.5 bit per sample, below every measured figure, and `FOLD` stays 4. To revisit
   with a core build's figure.
5. The report states min-entropy per raw bit as measured, with N bits and the estimator list; a result that fails the
   estimators is a result, not a reason to quote the model.

## What this does not cover

No entropy claim beyond the measured figures above, which hold for these builds on this board. No conditioner or random bit generator in hardware or software yet: the
masked ML-KEM stage will need a small generator seeded from `seed`. No protection against an attacker who controls
the supply or the clock, no physical-attack analysis of the source, no `mseccfg`, and no fault injection other than
the stuck-source test.

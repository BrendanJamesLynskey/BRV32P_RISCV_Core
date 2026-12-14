# Leakage assessment of the masked ML-KEM Decaps (simulated)

`doc/masked_mlkem.md` splits the secret key into shares so that no single register holds it. Whether that works on
this pipeline is a question about *power*, not about the algorithm. This page is the answer in a model: a
fixed-versus-random t-test (TVLA) on **simulated** power traces, made from the RTL's own register activity.

**Status.** Simulated only (`REQ-SEC-7` in `doc/specification.md`, "partly met"). Every number and plot here is
labelled *simulated, Hamming-distance model* (or *weight model*). Nothing is measured on the board: the noise level is
a **placeholder** until the D9-pre sensor and D9c board captures calibrate it, so the traces-needed figures below say
what the model's noise implies, not what a real attacker would need. **Glitches are not modelled**, the weights are all
equal, and a pass in this model is not a claim about silicon.

## Headline

* The test can fail: the unmasked builds and the deliberately broken-mask build fail it by a wide margin.
* **Before the fix, the masked build failed it too** in the toggle (Hamming-distance) model: the decode with |t| 18.8
  and the compare of shares with |t| 199.3 (threshold 4.5). The two shares of a value passed through the
  pipeline's registers one after the other, so the toggle count between them was `share_a XOR share_b`, the unmasked value. That is
  transition leakage in the pipeline, not a flaw of the masking algorithm.
* **After the fix** (the share operations written so that shares never meet in the pipeline: `doc/masked_mlkem.md`, "Why pipelines
  break masking, and the fix"; one constant write between the handling of different shares, cleared destinations, fixed registers)
  the masked decode and the masked compare of shares **pass first order in the toggle model at the placeholder noise (sigma 5) and
  without noise (sigma 0)**: largest |t| 3.9 and 3.5, N 1962 (946 / 1016) and 1962 (962 / 1000).
  Without noise the largest |t| is 3.4 and 3.2: **no residual above 4.5 remains in the model**.
  The deliberately broken mask and the unmasked builds still fail, and the null runs (identical inputs, random labels) pass.
* **Second order still fails**, as theory says: on the separated compare the second-order test finds |t| 31.5 where first order finds
  3.0. First-order masking was never meant to stop it.
* The cost of the separation is nil once the code is small: the separated Decaps takes 2,222,757 cycles against 2,224,027 for the first
  masked version and 1,717,973 unmasked (`doc/masked_mlkem.md`, Cost).
* **Masked Keccak and the masked re-encryption** (10 Dec 2026): one round of masked Keccak-f[1600], the compare's interval check
  and the masked centred binomial sampling pass first order in the model (largest |t| 3.0 to 4.4 in the re-run after the word-wise loops of `doc/lattice_crypto.md` step 8, 3.0 to 3.7 in the first run), and their broken builds fail
  (58.5, 52.7, 12.8; first run 61.1, 45.8, 8.0). Two leaks through the data cache's read port were found by the test on the way and fixed ("Masked Keccak
  and the masked re-encryption", below), one of them also in the existing decode.
* **`J`, the key choice and the sponges' bytes** (11 Dec 2026): the first-block absorb, the squeeze, the choice between the two
  keys on shares and the refresh of `z` pass first order in the model (largest |t| 2.6 to 4.4), and their broken builds fail
  (27.9 to 80.9). The test found one more read-port leak on the way (the key choice, 43.6 without noise), fixed in the routines.
* **The key load, the sampling in assembly and the harness** (13 Dec 2026): the key load from share records has a window of its
  own and **failed it at first** (|t| 7.0, confirmed in both halves): the compiled refresh of `s` handled both shares in
  consecutive instructions. With the refresh one share per call (`km_refq`) it passes (4.0), as does the masked sampling as one
  generated routine per polynomial (`cbd_poly`, 3.2); their broken builds fail (55.6, 10.4). A cache warm-up in the harness
  keeps every trace of every window (the absorb had lost about 45%): the absorb is 3.6 at N 1,992 with none dropped.
* What this is not: a measurement. Hamming-distance model of RTL registers with equal weights, white Gaussian noise of a placeholder
  size, no glitches, no clock tree, no supply network. It supports one point, the one the brief suspected: **a masked program on a
  pipeline can leak through a path the source does not show**, the leak is findable and fixable in software, and the fix is
  fragile (below).

## What TVLA shows, and what it does not

TVLA (test vector leakage assessment) compares two sets of traces: the device processing a *fixed* secret and the
same device processing *random* secrets, interleaved at random. At each point of the trace it computes Welch's t
between the two sets. If the data have no effect on the power at that point, t stays within a few units of zero; a
value beyond 4.5 in magnitude, repeated in an independent half of the traces, is the conventional sign that the
power depends on the data.

It shows: *there is* a first-order data dependence at that point, found without knowing the algorithm or the leak.
It does not show:

* **Security.** A pass says "no difference seen with this many traces at this noise"; more traces or less noise can
  find one. The threshold is a convention, not a bound on an attacker.
* **That a failure is exploitable.** It says power depends on the class, not that a key can be recovered (that is the
  key-recovery demonstration, D9d).
* **Anything beyond first order**, unless the second-order test is run (below).
* **Which secret.** Fixed-versus-random on one value says nothing about a different value.
* **Anything about the board.** Here the traces come from a model.

## The power model

`tests/leakage/leak_probe.vh` is included into the ISA testbench (`tests/isa/tb_isa.v`, under `-DLEAK_PROBE`) and
records, for every clock cycle between `BENCH_MARK(1)` and `BENCH_MARK(2)`, from the core's own registers (Verilator
5.048):

| Column | What it counts (per cycle) |
|---|---|
| `pipe_data` | toggles (Hamming distance to the previous cycle) of the data-carrying pipeline registers: EX operands, MEM result, store data and operand, WB result, CSR read, WB store data and address |
| `pipe_ctrl` | toggles of the pc and instruction registers of ID, EX, MEM, WB |
| `rf` | the register file: old value of the destination against the value written, plus the toggles of the write-data wire |
| `bus` | toggles of the data port: address, write data, read data |
| `hw_pipe`, `hw_rf`, `hw_bus` | the Hamming weight (number of ones) of the same pipeline registers, of the register-file write data, and of the data port |

Three power models are built from these, each with **equal weight per toggle or per set bit** (a placeholder, not
calibrated): `HD` (the four toggle columns, the brief's model and the headline), `HW` (the three weight columns),
`HD+HW` (all seven). Gaussian noise of standard deviation sigma (in toggle units per cycle) is added per cycle and per
trace; **sigma = 5 is a placeholder** (the per-cycle toggle count is about 20 to 200, so 5 is moderate noise), and
the tables also show the sweep over sigma, including sigma 0, the noiseless residual.

### Limits of the model

* It is a **count of register and wire activity at the RTL**. No glitches, no clock tree, no gate-level or routing
  capacitance, no SRAM array activity, no power-supply network, no ADC. Real current is a weighted, filtered sum
  of these and more; the weights are all 1 here. **Glitches in particular are not modelled**, and they are where
  hardware masking usually fails: a pass here says nothing about them.
* **Equal weights** make the pipeline's wide registers count as much as a single wire; a real chip does not.
* The **data port counts idle-cycle values** too (the wires toggle on non-memory instructions in this RTL), which a
  gated design might not. The same holds for the register read ports, which follow the instruction's bit fields.
* **Noise is Gaussian and white, sigma a placeholder.** Real noise is coloured (switching of the buck converter) and
  has structure; there is no jitter or misalignment model.
* **Short windows from a warm core.** Every trace starts with caches and predictor in the state the previous trace
  left them (the first 8 traces of each run are dropped). A few traces per run (about 1.5 to 3%, at a fixed period of the
  trace index, unrelated to the class) are longer from a cache-line refill of the harness's input table; they cannot be aligned
  by cycle count and are dropped (the count is in each result).
* **The model sees only what the simulation executes**: the compiled code with this compiler's register allocation and
  scheduling at `-O2`, and the assembly routines as written. A different compiler or flags could move a leak.
* The windows are short pieces of Decaps (below), not a whole Decaps: leakage between windows is not covered.
* **Harness leaks, found and removed.** Several leaks found by the t-test were the harness's, not the code's: the input
  preparation left class-dependent values in caller-saved registers and in the stack words the window then used (the first
  write of the window toggled the register file by old XOR new; the first store made the cache return the old line on the
  data port), and C code that read the two output shares back into one register. The harness now clears the registers and the
  stack below its frame outside the window (`LEAK_SCRUB`, `leak_scrub_stack` in `tests/leakage/leak_main.c`) and leaves
  the decode's output in a static array that nothing in C reads. The same effects would exist in any real caller of the masked
  code: **a register or stack word that still holds an unshared value when a masked routine starts is a leak the routine
  cannot prevent.**

## The windows and the classes

| Window | What it runs | Fixed class | Random class |
|---|---|---|---|
| Message decode | two coefficients through the masked decode (`decode_bit_acc`, or `decode_bit` for `MASK_SEP=0`), the unmasked `Compress_1`, or the broken-mask decode; the shares are fresh and random for every trace | `x = 1234` for both | `x` uniform in `[0, q)` |
| Decode, bit-matched | the same, with the random class limited to `[833, 2496]` so the decoded bit is the same in both classes | as above | as above |
| Compare, as built | `compare_masked` over the whole 768-byte ciphertext; `c'` arrives unshared, as it does in Decaps today | `c' = c` | `c'` uniform |
| Compare of shares | the real `compare_step` and `compare_tree` over 48 words, with `c'` already split into boolean shares (what a masked re-encryption would hand over) | `c' = c` | `c'` uniform |
| Compare, C-level experiments | the same loop with one, or with five, constant writes between uses of different shares, written in C (the first attempt at the fix) | as above | as above |
| AES-128 round 1 | plaintext XOR round-0 key, then one round of `aes32esmi` (Zkne): the first-round S-box, ShiftRows, MixColumns; **unmasked only: no masked AES exists on this core** | a fixed plaintext | a uniform plaintext |

Inputs are made before the window (in a separate piece of code; its activity is not in the trace); the shares and
masks are fresh per trace, from a per-trace seed. The masks in these runs come from that seed through the
masked code's own generator, not from the Zkr entropy source.

## Method

* Classes are interleaved at random. N is stated in every result with the fixed and random counts.
* Welch t at every cycle; |t| above 4.5 is a fail **only if** the same point also exceeds 4.5 with the same sign in
  both of two independent halves of the traces (odd and even trace index): the usual protection against a single
  false alarm.
* **Second order**: each point is centred on its class mean, the product of two points is t-tested between the
  classes, over all pairs of a window.
* **The test can fail and can pass** (`tests/leakage/tvla.py selfcheck`, `doc/leakage/selfcheck.json`): synthetic
  traces with a planted first-order leak (found, at the planted point only); pure noise (200 runs of 200 points: no
  detection); a planted second-order leak, two points that are the two shares of the class bit (not seen at first
  order, found at second order at the planted pair); second-order on pure noise (not found); and a flat window (no
  division by zero).
* **A null run**: the same code, every trace given the fixed-class input, the class labels random. It must pass, and
  it does: that is the check that the harness itself, not the code under test, makes no difference between labels.

## Results

| Result | Build | N (fixed / random) | cycles | HD model max abs t | HW model max abs t | HD+HW model max abs t |
|---|---|---|---|---|---|---|
| Message decode, unmasked | unmasked | 3992 (2011 / 1981) | 93 | 82.7 (FAIL) | 60.4 (FAIL) | 77.4 (FAIL) |
| Message decode, masked, before the fix (no share separation) | masked | 2992 (1480 / 1512) | 2999 | 18.8 (FAIL) | 3.3 (pass) | 16.4 (FAIL) |
| Message decode, masked, shares separated (re-run after the word-wise loops of step 8, 10 Dec 2026; the first re-run: N 2946, 2,921 cycles, 3.6, 3.5, 3.6; before the fix: N 1962, 3,799 cycles, 3.9 in each model) | masked | 2944 (1452 / 1492) | 2858 | 3.6 (pass) | 3.7 (pass) | 3.6 (pass) |
| Message decode, broken mask | broken | 3992 (2011 / 1981) | 163 | 25.7 (FAIL) | 29.5 (FAIL) | 28.0 (FAIL) |
| Decode, unmasked, bit-matched classes | unmasked | 3992 (2011 / 1981) | 93 | 85.4 (FAIL) | 60.5 (FAIL) | 82.7 (FAIL) |
| Decode, masked, shares separated, bit-matched classes | masked | 2946 (1449 / 1497) | 3799 | 3.5 (pass) | 3.5 (pass) | 3.7 (pass) |
| Decode, broken mask, bit-matched classes | broken | 3992 (2011 / 1981) | 163 | 11.1 (FAIL) | 15.1 (FAIL) | 12.2 (FAIL) |
| Re-encryption compare, unmasked | unmasked | 976 (462 / 514) | 5500 | 97.5 (FAIL) | 112.9 (FAIL) | 170.2 (FAIL) |
| Re-encryption compare, masked, shares separated (c' arrives unshared) | masked | 492 (234 / 258) | 22848 | 27.4 (FAIL) | 28.9 (FAIL) | 29.3 (FAIL) |
| Compare of shares (c' arrives shared), before the fix | masked | 1932 (943 / 989) | 1803 | 199.3 (FAIL) | 3.4 (pass) | 119.7 (FAIL) |
| Compare of shares (c' arrives shared), shares separated | masked | 1962 (962 / 1000) | 3527 | 3.5 (pass) | 3.2 (pass) | 2.9 (pass) |
| Compare of shares, one constant write between shares (C-level experiment) | masked | 1960 (957 / 1003) | 2068 | 22.0 (FAIL) | 3.2 (pass) | 13.7 (FAIL) |
| Compare of shares, five constant writes between shares (C-level experiment) | masked | 1960 (957 / 1003) | 3866 | 3.3 (pass) | 3.2 (pass) | 3.3 (pass) |
| Null run: masked decode, shares separated, identical inputs, random labels | masked | 1962 (1008 / 954) | 3799 | 3.2 (pass) | 3.5 (pass) | 3.5 (pass) |
| Null run: masked compare of shares, shares separated, identical inputs, random labels | masked | 1962 (962 / 1000) | 3527 | 3.7 (pass) | 3.2 (pass) | 3.3 (pass) |
| Null run: five-write C-level compare, identical inputs, random labels | masked | 1960 (961 / 999) | 3866 | 4.0 (pass) | 3.7 (pass) | 3.7 (pass) |
| AES-128 first round, Zkne, unmasked | unmasked | 5992 (2998 / 2994) | 55 | 160.7 (FAIL) | 67.4 (FAIL) | 127.1 (FAIL) |

All of these are simulated; N is the number of traces used (after the dropped ones), cycles the window length, sigma 5.
"FAIL" means a point above 4.5 that is confirmed in both halves. The plots are `doc/leakage/<name>_<model>.png`, the
numbers `doc/leakage/<name>.json` (including the largest |t| against traces used, the largest |t| by column, and the
sweep over sigma). `before` rows are the code of the first masked version (`-DMASK_SEP=0`, plain C), `after` rows the
shipped code (`MASK_SEP=1`).

### Reading the table

**Unmasked and broken mask fail, as they must.** The unmasked decode, compare and AES round, and the deliberately
broken-mask decode, all fail by a wide margin (largest |t| in the toggle model 82.7, 97.5, 160.7 and
25.7). The broken mask adds the two shares in one register; in the weight model it fails clearly (29.5) and the correct
masked decode does not (3.9), so the test **can tell the broken mask from the real one in the value model**.

**Before the fix: the masked build fails in the toggle model, and the cause is shown.** The masked decode (18.8) and the compare
of shares (199.3) fail. The pipeline trace at the leaking cycles of the compare shows the two instructions writing the two
shares of the running AND result back to back, and in the fixed class the two write-back values XOR to `0xFFFFFFFF`, the unmasked
equality word, in every trace. In the decode, at the cycles where the two output shares of the first coefficient are written the
XOR of the two values is the decoded bit. The pipeline register or the write-back wire goes from share A to share B and the toggle
count is share A XOR share B. In the weight model (value leakage, the number of ones) the same code passes (decode 3.3, compare of
shares 3.4): the leak is purely a transition leak, which a weight-only model cannot see. (An earlier version of this page
reported weight-model failures for these windows; they were the harness's, below.)

**Constants written between the shares in C: one write is not enough, five are, and neither is a fix.** In the experiment in
`leak_windows.inc` (empty `asm` statements hold the compiler in place and constants are written between uses of different
shares), one constant write takes the compare of shares from 199.3 to 22.0 and five take it to
3.3 (3.5 without noise), at 2.1 times the window length. (The previous version of this page
reported 4.9 and a noiseless residual of 22 for five writes; part of that was the harness, below.) That shows that keeping shares
a pipeline apart removes the leak in the compare, but it holds for the registers this compiler happened to allocate in
this window. A first attempt to put the same idea into the real decode and compare in C (every share operand pinned, constant
writes between shares) did not pass: the compare had |t| about 60 without noise and 29 at sigma 5, with the harness as it was then
(registers scrubbed; the stack scrub and the branch-free preparation came later). Taking that apart one cycle at a time (what each pipeline stage held, from the pipeline trace) is what produced the
five mechanisms in `doc/masked_mlkem.md`: consecutive shares in the stage registers, a stale read of a register about to be
overwritten by a forwarded value, the register-file toggle of old XOR new, the register read ports driven by the immediate field of
an unrelated instruction, and compiler moves and spills (and the cache returning the old content of a stack line on a store).

**After the fix: the separated decode and compare pass in the toggle model.** With the share operations in assembly (cleared
destinations, a fixed number of constant writes between shares, fixed registers, no register named by an immediate), the decode has
largest |t| 3.9 (HD) and 3.9 (weight) at sigma 5 and 3.4 (HD) at sigma 0; the compare of shares has 3.5, 3.2 and 3.2. The bit-matched decode
(decoded bit the same in both classes) gives 3.5 (HD), so the decode leaks neither the coefficient nor the bit. The column-by-column
breakdown (`max_abs_t_by_column` in the JSON) has no column above 4.5. The null runs (identical inputs, random labels) are
3.2 for the decode and 3.7 for the compare: the harness makes no difference between labels.

**How many constant writes are needed.** The shipped code is built with `MASK_SEP` constant writes between the handling of
different shares (`SEP=<n> tests/leakage/run_leak.sh`). The sweep, on the compare of shares and on the decode, at sigma 0 and 5
(`MASK_SEP=0` is the first version, plain C):

| Window | MASK_SEP | N | cycles | HD, sigma 0 | HD, sigma 5 | HW, sigma 5 |
|---|---|---|---|---|---|---|
| Compare of shares | 0 (plain C, the first version) | 1932 | 1803 | 217.9 (FAIL) | 199.3 (FAIL) | 3.4 (pass) |
| Compare of shares | 0a (assembly, no constant write) | 1960 | 2993 | 1203.0 (FAIL) | 821.6 (FAIL) | 3.6 (pass) |
| Compare of shares | 1 | 1962 | 3527 | 3.2 (pass) | 3.5 (pass) | 3.2 (pass) |
| Compare of shares | 2 | 1960 | 4163 | 3.4 (pass) | 3.5 (pass) | 3.6 (pass) |
| Compare of shares | 3 | 1962 | 4800 | 3.9 (pass) | 3.6 (pass) | 3.6 (pass) |
| Compare of shares | 4 | 1962 | 5453 | 3.4 (pass) | 3.5 (pass) | 3.4 (pass) |
| Compare of shares | 5 | 1960 | 6074 | 3.3 (pass) | 3.5 (pass) | 3.6 (pass) |
| Message decode | 0 (plain C, the first version) | 2992 | 2999 | 29.9 (FAIL) | 18.8 (FAIL) | 3.3 (pass) |
| Message decode | 0a (assembly, no constant write) | 1960 | 2602 | 19.0 (FAIL) | 16.9 (FAIL) | 3.1 (pass) |
| Message decode | 1 | 1962 | 3799 | 3.4 (pass) | 3.9 (pass) | 3.9 (pass) |
| Message decode | 2 | 1960 | 4968 | 3.7 (pass) | 3.8 (pass) | 3.6 (pass) |
| Message decode | 3 | 1962 | 6863 | 3.8 (pass) | 3.9 (pass) | 3.8 (pass) |

And with the assembly routines but **no** constant write at all (`-DMASK_SEP=0 -DMASK_ASM`, tag `k0a`): the compare of shares has
|t| 1,203 (sigma 0) and 822 (sigma 5) and the decode 19.0 (sigma 0) and 16.9 (sigma 5) in the toggle model, so the assembly alone does not remove the leak: the constant writes do.
**One write is the minimum, and it is enough** in the model: both windows pass at sigma 5 and at sigma 0. More writes pass too
and cost cycles; the default is one (`MASK_SEP=1`), and `MASK_SEP=2` is there if a margin is wanted (+155,798 cycles per Decaps,
7.0%). The structural argument would want two where a block writes a destination it has not itself cleared (the cleared
register is written back three instructions after the clear, and a forwarded operand is read stale at decode); the model does not
show that to matter in these routines, and I did not look for a case where it does.

An earlier, wrong reading is worth recording because it shows how a harness can mislead. With the first harness the compare at
one write showed one point above 4.5, at the last cycle of the window, in the control columns, and the pipeline trace of the
C-level five-write experiment showed one class's windows 13 to 26 cycles longer than the other's: a miss in the instruction cache at
the start of the window for one class only. The cause was the input preparation, which branched on the class (`cls ? ... : ...`)
and so left a different set of instruction lines and predictor entries behind for each class. The preparation is branch-free now,
and both effects are gone (the compare at one write passes; the C-level windows have equal length). The I-cache miss was traced
in the C-level experiment; the last-cycle point of the compare at one write vanished with the same change and I did not trace it
separately. **A class-dependent timing difference in a harness is a leak of the harness**, but the t-test sees it exactly as it
would see one in the code.

**What the sigma sweep says about the placeholder.** All results are at sigma 5, and the sweep over sigma is in each JSON.
For the separated code the noiseless value is the one to look at: it is the model's own residual, with no noise to hide it,
and it is below 4.5 for both windows.

**The weight-model failures reported earlier came from the harness, not the masked code.** The earlier version of this page
reported weight-model failures of the masked decode (one point, |t| 8) and of the shares-in compare windows. They were leftovers
in registers and stack words and an unshared `c'` kept in memory by the harness (the data-port wires toggle on idle cycles and the
cache returns whatever sits at the address). With the harness fixed (above), the weight model passes for the masked builds, before
and after the fix, and the unmasked and broken builds still fail it.

**Noise decides how many traces.** The table is at sigma 5. For the unmasked and unseparated builds the plot of the largest |t|
against N crosses 4.5 within a few hundred traces; the null runs stay below 4.5.

## Masked Keccak and the masked re-encryption (10 Dec 2026)

Three more windows, for the parts `doc/masked_mlkem.md` added: one round of masked Keccak-f[1600] (`keccak_masked_round`;
class 0 a fixed state, class 1 a uniformly random one, the shares and the round's 50 random words fresh per trace), the
re-encryption compare's interval check of two coefficients (`interval_bit_acc`; classes as the decode's, `x` = 1234 or
uniform), and the masked centred binomial sampling of one coefficient, eta = 3 (`cbd_acc`; a fixed PRF byte or a random one).
Each has a deliberately broken build that must fail: `-DKEM_BROKEN_KECCAK` (chi on the recombined lanes) and
`-DKEM_BROKEN_MASK` (the interval check on the recombined coefficient; each bit recombined before B2A). Same model, sigma 5,
threshold 4.5 confirmed in both halves; simulated; glitches not modelled.

| Result | N (fixed / random) | cycles | HD max abs t | HW max abs t | HD+HW max abs t |
|---|---|---|---|---|---|
| Masked Keccak, one round, shares separated | 1898 (920 / 978) | 2726 | 4.4 (pass) | 3.6 (pass) | 4.0 (pass) |
| Masked Keccak, one round, broken mask | 1812 (868 / 944) | 8802 | 58.5 (FAIL) | 54.3 (FAIL) | 59.7 (FAIL) |
| Null run: masked Keccak round, identical inputs, random labels | 1898 (942 / 956) | 2726 | 3.6 (pass) | 3.8 (pass) | 3.9 (pass) |
| Interval check, shares separated | 2992 (1453 / 1539) | 2959 | 4.0 (pass) | 4.2 (pass) | 3.9 (pass) |
| Interval check, broken mask | 2060 (1431 / 629) | 162 | 52.7 (FAIL) | 56.7 (FAIL) | 64.2 (FAIL) |
| Masked centred binomial sampling, shares separated | 2946 (1429 / 1517) | 809 | 3.1 (pass) | 3.0 (pass) | 3.0 (pass) |
| Masked centred binomial sampling, broken mask | 2992 (1453 / 1539) | 123 | 12.8 (FAIL) | 9.5 (FAIL) | 14.4 (FAIL) |

Without noise (sigma 0) the separated Keccak round and sampling stay under 4.5 (3.8 and 2.6 in the HD model); the interval
check reaches 6.0 at one point without noise, not confirmed in the two halves (a pass by the method, and smaller than the
deterministic difference it had before the change described below). The broken
interval check is compiled C with a branch on the recombined value, so its windows vary in length by class and 1,116 traces are
dropped as misaligned; it fails by a wide margin all the same. The numbers are in `doc/leakage/<name>.json`.

**What the test found on the way, and what was changed.** Two leaks through the data cache's read port, which shows the word
at whatever address the instruction in MEM computes, a load or not, and on a store the word's old content:

1. The first masked Keccak round failed at one cycle, |t| 13.4 in the HD model (66 on the bus column alone without noise): the
   loop closed with `bne` on two pointers, whose adder output (their sum) addressed the line of work-array A's word 48, and the
   bubble after the branch addressed 0, which was the line of work-array B's word 48, so the read port went from one share of
   that word to the other. The loop now counts down to zero, and the state is 1024-aligned with a zero line at set 0, which is
   where small addresses land. After the change: 3.4.
2. The interval check passed at sigma 5 (4.2) but **without noise** one cycle differed between the classes deterministically:
   clearing a shared accumulator word by word showed the old share A and then the old share B on the read port, that is the
   previous coefficient's result bit. It was in the harness's clear between the two coefficients, in `check_poly`'s clear of
   its 32-coefficient word, in the decode's byte accumulator and, inside the assembly routine itself, in its first two stores.
   Each pair of such stores now has a store of zero to a zero word between them (`acc_clear`, and one more store in the routine,
   which the decode shares: its window was run again, below). This is a leak of the previous bit **within one Decaps**, which a
   window that gives every coefficient its own accumulator, as the decode window did, cannot see.

Re-run of the decode window after that change (the routine gained one store): N 2946 (1462 / 1484), 2,921 cycles, largest |t| 3.6 in the HD model at sigma 5 and 3.5 without noise: pass.

**Re-run after the word-wise sampling, compression and encoding loops (`doc/lattice_crypto.md`, step 8; 10 Dec 2026).** The masked assembly routines and their calling C were not changed, but the program around them was (a different layout of the code and of the data in the data cache, which decides what the read port shows), so all the windows above that the change could touch were run again on the same RTL model (seeds as before, N as the table; Verilator 5.048; simulated, sigma 5, glitches not modelled). The table above holds the re-run: every separated window passes (largest |t| 4.4, the masked Keccak round in the HD model; the window is 13 cycles shorter than before, 2,726, from the cache layout), and every broken build fails, as before. Two values are closer to the 4.5 threshold than in the first run, so the two windows were run with a second seed (42) as well: the Keccak round 3.6, 3.6 and 3.3, no point over 4.5; the interval check 4.0, 4.8 and 4.8 in the HD, HW and HD+HW models, one point over 4.5 in the last two, not confirmed in the two halves, so a pass by the method (without noise the first run's interval check also had one such point). The decode window is 2,858 cycles, 3.6 to 3.7. The leak-prone parts (the read-port rules of this section) were not changed.

## J, the key choice and the sponges' bytes (11 Dec 2026)

Four more windows, for the parts `doc/masked_mlkem.md` masked on 11 Dec 2026 ("J, the choice of the key, and the sponges'
bytes"): the first-block absorb of a masked sponge (`km_init`, then share A's 32 bytes, the public lanes and share B's 32
bytes through `km_absorb`; class 0 a fixed 32-byte input, class 1 random), the squeeze of 32 bytes from a shared state
(`km_squeeze`; a fixed or random state), the choice between `K'` and the rejection key on shares (`key_select_shared`, the
word routine `km_select`; fixed or random keys, the public mask random per trace) and the refresh of `z`'s shares
(`refresh_z`: 8 random words from `km_rnd_fill`, then `km_xorw` on each share; a fixed or random `z`). The shares are fresh
per trace. Each has a deliberately broken build, `-DKEM_BROKEN_SPONGE` (the input recombined before the absorb, the lanes
recombined before the squeeze, the choice on the recombined keys, `z` recombined and split again), which must fail. Same
model, sigma 5, threshold 4.5 confirmed in both halves; simulated; glitches not modelled; seed 51.

| Result | N (fixed / random) | cycles | HD max abs t | HW max abs t | HD+HW max abs t |
|---|---|---|---|---|---|
| Masked sponge, first-block absorb (32 shared bytes), shares separated | 2194 (1100 / 1094) | 2134 | 4.4 (pass) | 3.4 (pass) | 3.9 (pass) |
| Absorb, broken mask (input recombined) | 2183 (1093 / 1090) | 1941 | 65.5 (FAIL) | 54.8 (FAIL) | 61.5 (FAIL) |
| Masked sponge, squeeze of 32 bytes, shares separated | 1840 (926 / 914) | 607 | 3.5 (pass) | 3.5 (pass) | 3.5 (pass) |
| Squeeze, broken mask (lanes recombined) | 1777 (881 / 896) | 434 | 80.9 (FAIL) | 32.4 (FAIL) | 50.4 (FAIL) |
| Key choice on shares (K' or the rejection key), shares separated | 1992 (1004 / 988) | 590 | 2.6 (pass) | 2.7 (pass) | 2.6 (pass) |
| Key choice, broken mask (on the recombined keys) | 1992 (1004 / 988) | 146 | 36.4 (FAIL) | 28.8 (FAIL) | 30.9 (FAIL) |
| Refresh of z's shares with the random-word feed, shares separated | 1992 (1004 / 988) | 923 | 3.2 (pass) | 3.2 (pass) | 3.2 (pass) |
| Refresh of z, broken mask (z recombined) | 1992 (1004 / 988) | 483 | 27.9 (FAIL) | 23.0 (FAIL) | 28.6 (FAIL) |

The absorb's 4.4 is the nearest to the threshold, so it was run with a second seed (52, N 4,000, 2,194 kept): 3.2 in all three models, no point over 4.5. Without noise (sigma 0) the separated windows stay under 4.5 in the HD model (absorb 4.3, squeeze 2.7, key choice 2.7, z
refresh 2.3), and the broken builds fail by more (71.5, 90.3, 46.0, 29.7).

**The absorb window's length varied** (fixed on 13 Dec 2026, next section). At N 2,000 about 45% of the absorb traces had a window 13 cycles shorter or longer than
the most common length, and the test drops misaligned traces; the length does not depend on the class (fixed 1,100 and
random 1,094 kept of 4,000) but on which D-cache line the harness's own read of its input table evicts (a different row
each trace). The absorb was therefore run with N 4,000, and 2,194 traces are kept. The squeeze drops 152 of 2,000 the same
way; the key choice and the z refresh none.

**What the test found on the way, and what was changed.** The key choice on shares failed at first: one cycle, |t| 6.9 in the
HD model at sigma 5 (not confirmed in the two halves, so the method would have called it a pass) and **43.6 on the bus column
without noise, confirmed**. The read port again: the routine's last pass stepped its two pointers past the ends of their
arrays, and an increment's result is an address whose word the read port shows. Past the end of share B of `K'` lay share B
of the rejection key's first word, and past that, share A of the same word, one cycle later. Every word routine now leaves its
loop before the pointer increments of the last pass (`gen_keccak_masked_asm.py`); after the change the key choice is 2.6 at
sigma 5 and 2.7 without noise. The same pattern would have hit any caller whose two share arrays are adjacent in memory; it is
the third read-port mechanism of this assessment, after the pointer sum of a branch and the old word of a store.

**Re-run of the earlier windows (11 Dec 2026).** The program around the masked routines changed (the sponge routines, the new data of `J`), which moves code and data in the caches, so the windows of 10 Dec 2026 were run again with the same seeds and N (simulated, sigma 5; `doc/leakage/<name>.json` holds the new figures, and the table in the section above keeps the 10 Dec values): every separated window passes and every broken build fails.

| Window | N | cycles | HD | HW | HD+HW |
|---|---|---|---|---|---|
| Masked Keccak round | 1898 | 2732 | 4.0 | 4.1 | 4.0 |
| Masked Keccak round, broken | 1812 | 8805 | 58.1 | 55.2 | 57.7 |
| Null run, Keccak round | 1898 | 2732 | 3.7 | 3.7 | 3.7 |
| Interval check | 2852 | 2962 | 3.6 | 3.6 | 3.5 |
| Interval check, broken | 1905 | 162 | 50.5 | 47.3 | 57.1 |
| Masked sampling | 2854 | 803 | 3.1 | 3.1 | 3.1 |
| Masked sampling, broken | 2992 | 123 | 10.6 | 10.9 | 8.8 |
| Decode | 2992 | 2870 | 3.5 | 3.4 | 3.5 |

## The key load, the sampling in assembly and the harness's cache warm-up (13 Dec 2026)

Three changes, each with its window and broken build; same model, sigma 5, threshold 4.5 confirmed in both halves; simulated;
glitches not modelled.

**The harness's trace loss, found and fixed.** The absorb window lost about 45% of its traces to the equal-length rule. The
window lengths came in runs set by the trace index, not the class: every second trace the harness's read of its input-table row
brings in a new line of the table, and when that line's set is one where the window uses both ways of the 2 KB two-way D-cache,
the row's line evicts one of the window's lines and the window takes a 13-cycle refill. The masked code was not the cause. The
fix is in the harness (`tests/leakage/leak_main.c`): after the row is read, the window runs once on constant inputs (class 0, a
fixed seed), outside the marks, so every line the window uses is back in the cache, in the same order, before the real inputs
are prepared. The warm-up's inputs are the same in every trace and independent of the class, so what it leaves in memory (the old
words the window's stores show) is the same in every trace too. Every window below keeps all its traces (none dropped);
`run_leak.sh WARM=0` gives the harness as it was.

**The key load** (`kem_dk_load_shares`, target 14): the four `km_select` copies of the share records (one share per call), the
refresh of `s`'s shares and the refresh of `z`'s, on the first 16 coefficients of `s` (the routines and the order of the whole load,
`dk_load_shares_part`). Class 0 a fixed key part, class 1 random; the share records a fresh sharing per trace. Broken
(`-DKEM_BROKEN_SPONGE`): the two records recombined in registers before the refreshes split them again. **It failed at first**:
|t| 7.0 in the HD model at N 392, two points confirmed in both halves (10.6 on the bus column without noise). The pipeline trace
put both points in the compiled C refresh of `s`, `s0 += r; s1 -= r` in one loop: the compiler interleaved the two shares' sums
(`add a7, a7, a5; sub a7, a7, t4; sub s5, s5, a5; srai a6, a7, 31; srai a5, s5, 31`), so share A's and share B's values were in
consecutive instructions' stage registers. The same refresh runs at the start of every Decaps, which no earlier window covered.
The refresh is now `km_refq`, generated assembly, one share per call: share A with a copy of the generator, then share B with
the generator itself, so both get the same random values (the same words in the same order as before). After it:

| Result | N (fixed / random) | cycles | HD max abs t | HW max abs t | HD+HW max abs t | HD, no noise |
|---|---|---|---|---|---|---|
| Key load from share records, shares separated | 1992 (971 / 1021) | 3849 | 4.0 (pass) | 4.0 (pass) | 4.0 (pass) | 3.6 |
| Key load, broken mask (the records recombined) | 1992 (971 / 1021) | 2928 | 55.6 (FAIL) | 31.2 (FAIL) | 53.1 (FAIL) | 68.8 |
| Masked sponge absorb, warm-up harness, seed 51 | 1992 (1004 / 988) | 2122 | 3.6 (pass) | 3.6 (pass) | 3.6 (pass) | 2.5 |
| Masked sponge absorb, warm-up harness, seed 52 | 1992 (1033 / 959) | 2122 | 3.4 (pass) | 3.5 (pass) | 3.5 (pass) | 3.0 |
| Absorb, broken mask (input recombined) | 1992 (1004 / 988) | 1917 | 61.7 (FAIL) | 53.6 (FAIL) | 61.3 (FAIL) | 68.9 |
| Masked sampling, two coefficients of `cbd_poly`, shares separated | 2992 (1453 / 1539) | 1156 | 3.1 (pass) | 3.2 (pass) | 3.0 (pass) | 2.8 |
| Masked sampling, broken mask (each bit recombined) | 2992 (1453 / 1539) | 304 | 10.4 (FAIL) | 9.3 (FAIL) | 9.4 (FAIL) | 22.6 |

**The sampling in assembly.** `masked_cbd` is one call of `cbd_poly` per polynomial (generated by
`tests/bench/gen_keccak_masked_asm.py`), in place of one call of `cbd_acc` per coefficient: the same bits, random words and
results, the share rules of `cbd_acc` (each share's values in registers of their own, a zero load between the two shares' loads),
the two sums kept in [0, q) by a conditional add of q after every bit in place of five divides, and a coefficient loop that leaves
before its last pointer steps. The window now covers two coefficients (the step from one to the next) where it covered one.

**Re-run of the other windows (13 Dec 2026).** The new routines move code and data in the caches, so the windows of 10 and
11 Dec 2026 were run again on this program, with the warm-up harness and the same seeds and N (simulated, sigma 5;
`doc/leakage/<name>.json` holds the new figures, the tables above keep the earlier ones). Every separated window passes and every
broken build fails; no window drops a trace except the broken interval check, whose C code takes a different number of cycles
for different inputs (900 of 2,992 dropped, as before).

| Window | N | cycles | HD | HW | HD+HW | HD, no noise |
|---|---|---|---|---|---|---|
| Masked Keccak round | 1992 | 2730 | 3.9 | 3.9 | 3.9 | 4.2 |
| Masked Keccak round, broken | 1992 | 8843 | 60.9 | 58.1 | 61.7 | 78.4 |
| Interval check | 2992 | 3077 | 3.6 | 3.6 | 3.6 | 6.0 (one point, not confirmed in both halves) |
| Interval check, broken | 2092 | 169 | 54.5 | 53.3 | 66.1 | 61.8 |
| Squeeze | 1992 | 602 | 3.1 | 3.3 | 3.1 | 2.8 |
| Squeeze, broken | 1992 | 441 | 80.6 | 33.6 | 58.3 | 90.4 |
| Key choice on shares | 1992 | 624 | 3.4 | 3.3 | 3.3 | 2.7 |
| Key choice, broken | 1992 | 147 | 42.7 | 29.6 | 31.1 | 46.0 |
| Refresh of `z` | 1992 | 982 | 3.2 | 3.3 | 3.3 | 2.4 |
| Refresh of `z`, broken | 1992 | 486 | 37.8 | 22.8 | 35.2 | 40.5 |

The decode, compare and null windows of the first assessment were not re-run this time.
## Second order

First-order masking does not stop a second-order attack, and the model shows it. On the separated compare of shares (first order
passes), N 1,962 traces, the first 600 cycles of the window, sigma 5, all 179,700 pairs of cycles:
in the toggle model the largest first-order |t| in that window is 3.0 (no leak) while the second-order test finds |t| 31.5 (2916 pairs over 4.5 of 179700), the largest at cycles 365 and 367. In the weight model the second-order maximum is 28.9 (first order 3.3). The two shares are handled at different cycles and the product of the two centred points carries the secret that neither point
has alone: that is what "first order" means. The cost of the second-order attack here is small (about 2,000 traces and a window known to
the attacker); with real noise and unknown share positions it would be higher, and this demonstration does not measure that.
`doc/leakage/order2_compare_shares_hd.png` is the picture.

## A small hardware aid?

The brief asks whether a small extension would be worth it. The model gives numbers for what the software separation costs
(`SEP=<n> MASKED=1 tests/bench/run_ct.sh`, Decaps cycles, cold start):

| `MASK_SEP` | Decaps cycles | against the first version (plain C, 2,224,027) |
|---|---|---|
| 0 (plain C, the first version) | 2,224,027 | |
| 1 (shipped) | 2,222,757 | -1,270 (-0.1%) |
| 2 | 2,378,555 | +154,528 (+6.9%) |
| 3 | 2,681,188 | +457,161 (+20.6%) |
| 5 | 3,214,179 | +990,152 (+44.5%) |

**The shipped separation costs nothing measurable**, so there is no cycle saving for an aid to claim at one write: an
instruction that cleared the stage registers in one cycle would replace one constant write by one instruction. What an aid could
buy is robustness, with no cycle number to attach: **Proposal only; nothing is implemented, and none of the following has been run in RTL.**

1. *Gate the register read ports* so an instruction reads only the registers it uses. This removes mechanism 4 (an immediate
   field naming a share register, which caught `not` and cost an afternoon) and with it the rule about which registers the
   assembly may use. A small change in the decode stage.
2. *Write-through in the register-file read* (a value written in the cycle of the read is seen by it), or apply the forwarding before
   the operand register. This removes the stale read, mechanism 2, and with it the cleared-before-written rule and its three
   instruction lead time. The expectation, not shown, is that nothing else changes for the shipped one-write separation.
3. *An instruction that zeroes the stage registers* (one cycle). At the shipped `MASK_SEP=1` it saves nothing; at `MASK_SEP=2` it
   would save the second write, about 156,000 cycles per Decaps (7% of it).

The honest ranking from the numbers: (1) and (2) are about robustness, which is what failed in the first version; (3) buys nothing
here. The larger lesson is about code size, not instructions: the first assembly decode was straight-line code of several KB
and cost 4.0 million cycles per Decaps at five writes, against 3.2 million once the carry chains were one subroutine, because the
2 KB instruction cache refilled the routine on every coefficient; no isolating instruction would have changed that. Measuring
(1) and (2) would need the core changed in the same model, which needs a heavy slot and a Verilator rebuild.

## What the results mean for the design

* **Software masking on this pipeline is not first-order safe as written in C.** The shares must not follow each other through
  a pipeline register or the write-back path, nor meet a stale or incidentally read register, and a compiler does not know
  that. With the share operations in assembly and the rules of `doc/masked_mlkem.md` the model passes.
* **The fix is fragile.** It depends on this pipeline's forwarding, register-file and read-port behaviour, on the cache's
  old-line-on-store behaviour, and on nothing in the callers leaving unshared values in registers or stack words. **Any change to
  the compiler, the flags, the assembly, or the core needs this assessment run again.**
* The recombination of `m'` before the hashes, and the unshared re-encryption, remain as `doc/masked_mlkem.md` states: this
  assessment does not cover them, and the compare as built (`c'` unshared) fails in the model by construction.

## Reproduce

```
. ~/.local/opt/verilator-5048/env.sh                  # Verilator 5.048 (a heavy job: take a slot first)
SEP=1 tests/leakage/run_leak.sh <unmasked|masked|broken|brokenk|brokens> <target 1..14> <n> <seed>     # SEP unset: the default MASK_SEP
MODE=matched|null tests/leakage/run_leak.sh ...       # bit-matched decode classes; null run
python3 tests/leakage/tvla.py selfcheck
KSEP=1 python3 tests/leakage/make_report.py 26      # all tests, doc/leakage/, site/data/leakage.json
SEP=1 tests/leakage/run_decode_check.sh             # the decode routine on the core, every x in [0, q)
SEP=1 tests/leakage/run_vectors_core.sh             # masked Decaps on the core over test vectors
```

The simulations take two to five minutes each for N of a few thousand (Verilator, a few hundred thousand cycles per second).
Files: `tests/leakage/leak_probe.vh` (the model), `leak_windows.inc` and `leak_main.c` (the windows, which include the real
`decode_bit_acc`, `compare_step`, `compare_tree` from `tests/bench/mlkem_masked.inc`), `leak_aes.c`, `gen_leak_inputs.py`,
`run_leak.sh`, `tvla.py`, `make_report.py`.

## What a board capture still needs (14 Dec 2026)

REQ-SEC-7's criterion ends with the same test measured on the board with a named instrument. Everything above is
simulated. Before a board capture can say anything, in this order:

1. **A sensor with a known sensitivity** (REQ-VS-1). The on-chip delay-line sensor (`doc/vsensor.md`) has a measured tap
   spacing (about 18 ps, board, 7 Dec 2026), but its count has not been fitted against VCCINT: the load bench at 16
   groups moved VCCINT by about 0.6 mV, under one tap. The next step is a larger load and the static run again
   (see `doc/vsensor.md`, "Phase 2 on the board"; the 32-group run of 14 Dec 2026 is reported there). Without a
   sensitivity, a t-value from the sensor cannot be compared with the noise of the simulated model.
2. **The sensor beside the BRV32P core** (`doc/vsensor.md` phase 4, not built). Today the sensor is a separate bench
   top level with its own load, not in a core build. A capture of the core's Decaps needs the delay lines, the MMCM with
   its fine phase shift and the capture buffer in the core's board build, and a trigger from the core (a store at the
   window's start, as the simulated windows' markers). The capture buffer holds 4,096 samples at 100 MS/s (41 us,
   2,048 core cycles at 50 MHz): enough for the decode (93 to 3,799 cycles: the short ones), one masked Keccak round or
   the key choice, not for the 22,848-cycle compare without a longer buffer or several triggers per window.
3. **A known leak found first.** The broken-mask build (`-DKEM_BROKEN_MASK` and the others of REQ-SEC-6.8) and the
   unmasked build must fail on the board before a pass of the masked build means anything, as in the simulation; the
   simulated t-values of those builds (8.0 to 80.9) give the traces needed only under the model's noise, so the first
   board run is the broken build of one short window, with N raised until it fails or the time budget ends.
4. **Trace volume.** At 921.6 kbaud a 4,096-word capture is 16 KB, about 0.18 s; 5,000 traces of one window take about
   15 minutes plus the program's own time (a fresh key share per trace, as the harness does in simulation).
5. **The external instrument** (an oscilloscope-class capture on the board's supply at J14) is the criterion's named
   alternative and REQ-VS-5's cross-check; it needs the owner to connect it.

The masked build now runs on the board (14 Dec 2026, `doc/kem_demo.md`), with masks seeded from the ring-oscillator
source: a precondition for item 3, met. REQ-SEC-7 stays Partly met until a board capture meets the criterion.

## What this does not cover

* A measurement. The board work (an instrument on the board's supply, or the on-chip sensor beside the core) is not done; what it
  still needs is listed above.
* Glitches, and everything a gate-level or transistor-level power model would add.
* The load of a plain key when it is split (`kem_dk_share`, once per key), whole Decaps, and anything between windows. (The
  sponges' byte conversions and `J(z || c)` are masked and assessed since 11 Dec 2026, above.)
* Higher orders beyond the one small second-order demonstration; EM probing; fault injection; the quality of the
  masks (here a generator seeded per trace, not the Zkr source).
* The Spike lockstep run of the separated build: Spike is not installed on the machine this was made on, so the assembly was checked
  on the core against the plain rule and the reference Decaps instead (`run_decode_check.sh`, `run_vectors_core.sh`, the D7 runs).
* Whether a pass in the model would survive on silicon (the weights, the noise and the glitches are all unknown).

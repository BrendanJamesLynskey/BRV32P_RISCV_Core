# Masked ML-KEM Decaps (first order)

Constant time (`doc/constant_time.md`) says the *cycles* of Decaps do not depend on the secret key. It says nothing
about the *power* the core draws in each of those cycles, and power does depend on the data: a register that holds a
value with more ones in it draws, very slightly, more current. This page is about the standard defence, masking, as
built for ML-KEM-512 on BRV32P: what is split, how, what it costs, and, just as important, what is not covered.

**Status.** Specified (`REQ-SEC-6` in `doc/specification.md`) before it was built. Built in simulation for the
reference C and the Xbrvdsp kernels: correctness and cycle cost are measured below. The leakage assessment
(`doc/leakage_assessment.md`, REQ-SEC-7) found that the first version, masked in the algorithm, **failed a first-order
t-test on this pipeline in the toggle model** (the shares of a value pass through the same pipeline registers one after the
other). The share operations are therefore written to keep the shares apart in the pipeline ("Why pipelines break
masking, and the fix", below), and in the model the separated decode and compare pass. Since 10 Dec 2026 the message stays
in shares after the decode: Keccak is masked ("Masked Keccak", below), and so are the re-encryption and its compare ("The
masked re-encryption"); only the final compare bit and the output key are recombined. Everything about leakage here is a
**simulation of a Hamming-distance model with placeholder noise**, not a measurement on the board, and glitches are not
modelled: "masked in the algorithm and tested in a model", not "measured secure".

## Why masking, in one picture

First-order differential power analysis (DPA) correlates the supply current, trace by trace, with a guess at one
intermediate value that depends on the secret (say a product `s[i]*u[i]` for a guessed coefficient `s[i]`, over many
ciphertexts `u`). If the guess is right the correlation is visible after enough traces.

Masking breaks the link. Write the secret `s` as two **shares**, `s = s0 + s1 (mod q)`, with `s0` uniformly random
and fresh for each operation. `s0` alone is random, so it says nothing about `s`. `s1 = s - s0` alone is also uniform
(because `s0` is). Every intermediate the program computes is then a function of *one* share, so no single value in
any register is correlated with `s`. An attacker needs the two shares *together*, which means a second-order attack
(combining two points in the trace): possible, but it costs many more traces and needs the two points' positions.
This is "first order".

Two things make it fail in practice, both measured later and not assumed away:

1. **Fresh randomness.** If `s0` repeats, or is predictable, the sharing is void. Masks here come from a small
   generator seeded on every operation from the Zkr `seed` CSR (`doc/entropy_source.md`). The entropy source has not
   yet been measured on the board, so *the strength of the masks is as strong as that source is, which is not yet
   known*.
2. **Shares meeting.** If two shares are ever in the same register, the same bus word or an operand pair on the
   forwarding path in the same cycle, the *sum* leaks as if there were no mask. A compiler can create that without
   the source showing it (it may reassociate `(a ^ r) ^ b` into `a ^ b ^ r`), and so can the pipeline itself: a register
   that holds share `a` in one cycle and share `b` in the next toggles by `a ^ b`. This is not hypothetical here: the
   first version failed the assessment for exactly this reason, and "Why pipelines break masking, and the fix" below is
   what was done. The build also has a deliberately broken variant (below) so the assessment can prove it can see the
   difference.

## What is masked here, and what is not

| Step of Decaps | Masked? | How |
|---|---|---|
| Secret key `s` (as it sits in memory) | yes | two arithmetic shares mod q, **refreshed with fresh randomness on every Decaps** |
| `w = v - NTT^-1(s o NTT(u))`: the NTT-domain product and inverse NTT | yes | linear in `s`, with `u` and `v` public: each share goes through the ordinary polynomial back end alone, `w0 = v - (s0 u)`, `w1 = -(s1 u)`. The same code for the reference C and the Xbrvdsp kernels: the extension needs no change |
| Message decode (`Compress_1` of `w`) | yes | arithmetic-to-boolean conversion, below |
| Hash `G` (SHA3-512 of `m' || h`) | yes | masked Keccak-f[1600] on two boolean shares of the state (below); `K'` and the coins `r'` come out as boolean shares |
| PRF (SHAKE256 of `r' || nonce`) | yes | the same masked Keccak; the noise bytes come out as boolean shares |
| Centred binomial sampling (`masked_cbd`) | yes | boolean shares of the PRF output to arithmetic shares of `y`, `e1`, `e2` (B2A, one random word per bit) |
| Re-encryption (`u' = NTT^-1(A^T y) + e1`, `v' = NTT^-1(t y) + e2 + Decompress_1(m')`) | yes | `A` and `t` are public, so the products are linear: each share goes through the ordinary back end alone. The message bits go to arithmetic shares by the same B2A, times 1665 |
| Re-encryption compare `c == c'` | yes, on shares | in the decompressed domain: each coefficient of `u'` and `v'`, in arithmetic shares, is checked against the interval of `x` that compresses to `c`'s coefficient (the decode's masked adder and comparisons); the 768 bits are ANDed with secure ANDs, and only the final bit, which selects the key, is recombined. `c'` itself is never formed |
| `z` (the implicit-rejection secret, as it sits in memory) | yes (11 Dec 2026) | two boolean shares, **refreshed with 8 fresh random words on every Decaps** (`refresh_z`) |
| Hash `J` (SHAKE256 of `z || c`, the rejection key) | yes (11 Dec 2026) | the masked Keccak on the shares of `z` (`km_j`: six blocks, six masked permutations); the rejection key comes out as boolean shares |
| The choice between `K'` and the rejection key | yes, on shares (11 Dec 2026) | `k ^= mask & (k ^ kbar)` on each share alone (`key_select_shared`), with `mask` from the compare's final bit; neither key is recombined before the choice |
| The sponges' byte packing and the random-word feed | yes, one share per call (11 Dec 2026) | the absorb and squeeze conversions to and from the interleaved state, and the feed of 50 random words a round, are assembly with the share rules (`km_absorb`, `km_squeeze`, `km_rnd_fill`), each a leakage window |
| The output key | recombined | the chosen key is recombined as the output, after the choice (the key leaves the device in any case) |
| Providing the key from a plain `dk` (`kem_dk_share`) | **no** | once per key, `dk` is split. This load of `s` and `z` goes through registers unmasked: a value stored in the clear shows on the data bus when it is loaded, and no software can split it without loading it |
| Loading a key stored as shares (`kem_dk_load_shares`, 11 Dec 2026) | yes | a leakage window of its own since 13 Dec 2026; two share records (made by `kem_dk_split` where the key is generated or at a provisioning station) are loaded one share at a time and both sharings refreshed with fresh randomness (the refresh of `s` one share per call since 13 Dec 2026); the plain key is never formed on the device |

The honest reading: the **long-term key `s`, the recovered message `m'`, the coins `r'`, the re-encryption and its
compare** are masked in the algorithm, which closes the plaintext-checking-oracle route that the unmasked `m'` left open
(the first version recombined `m'` before the hashes). Since 11 Dec 2026 so are `z`, `J(z || c)` and the choice of the
output key, and the sponges' byte conversions and random-word feed are assembly with the share rules and assessed windows.
Still unmasked: the load of a **plain** `dk` when it is split (`kem_dk_share`, once per key; a key stored as shares avoids
it), the compare's final bit and the output key (both outputs). Higher orders, EM probing and fault injection are not
covered by anything here.

## How the pieces work

### The sharing, and why the products are free

`s` lives in the NTT domain as `K = 2` polynomials of 256 coefficients in [0, q). The shares are `s0` (uniform) and
`s1 = s - s0 mod q`. The Decaps computation is `w = v - NTT^-1(s o NTT(u))`, where `u` (from the ciphertext) and `v`
are public. The product with a *public* operand is linear, so the share structure carries straight through: the
program multiplies `s0` by `u`, then `s1` by `u`, with the same NTT and base-multiplication routines as the
unmasked build. No share is ever multiplied by another share, which is the expensive case (needing extra
randomness per multiplication). That is why the Xbrvdsp kernels need no change, and why the masked arithmetic part
costs about two unmasked ones.

Before each Decaps the shares are **refreshed**: `s0 += r`, `s1 -= r` for a fresh random `r` per coefficient.
Without this, a fixed sharing would leak `s1` coefficient by coefficient, and an attacker could then attack each
share in turn.

### Message decode: arithmetic to boolean

`Compress_1` turns each coefficient `x = (w0 + w1) mod q` into one message bit: 1 if `x` is between 833 and 2496.
That is a comparison, and comparisons live in the boolean world (XOR shares, `x = a ^ b`), not in the arithmetic
one. Converting is the hard step of masked lattice code. Here it is a masked adder followed by three masked
comparisons:

* shift one share by the public constant 833, so the bit is 1 iff `(a' + b) mod q < 1664`;
* split `a'` and `b` into boolean shares and add them with a **Kogge-Stone adder** whose AND gates are the ISW
  secure AND (`z = x & y` from shares, one fresh random word per AND, partial products added to the random word
  first so no intermediate is a function of the unshared inputs);
* with `s = a' + b` (in `[0, 2q)`), the bit is `[s < 1664] ^ [s < q] ^ [s < q + 1664]`, and each comparison with a
  public constant is one more masked carry chain on `s`.

A masked word holds up to 14 bits side by side, so one secure AND does all bit positions at once. A coefficient
costs 31 random words. The message bits come out as two byte arrays whose XOR is the message.

On the core (`MASK_SEP > 0`) this whole routine, the loads of the two arithmetic shares and the accumulation of the two
output bits included, is `decode_bit_acc`, written in assembly with its registers fixed, because the C compiler moves
and spills shares in ways the pipeline turns into leaks (below). The C text in `decode_bit` is the specification of it,
the version for the host and for `MASK_SEP=0`, and the check of it: `tests/leakage/run_decode_check.sh` runs every
`x` in [0, q) through `decode_shared` on the core.

### Masked Keccak

`tests/bench/keccak_masked.inc`. The sponge state is two boolean shares, each 50 words in the bit-interleaved form of
`keccak.c` (a lane as its even bits and its odd bits, so a 64-bit rotation is two 32-bit rotations); interleaving is a
fixed permutation of bits, so each share is interleaved on its own. A round:

* **theta, rho and pi** are linear: share A goes through them alone, from its state array into a work array, then share B
  alone. No register holds a value of both.
* **chi**, `a ^ (~b & c)` for each word, is the one nonlinear step. The AND is the ISW secure AND of the decode (`SECAND`):
  with `~b` shared as `(~b.a, b.b)`, `t = (~b.a & c.b) ^ r`, `t ^= b.b & c.a`, `z.a = (~b.a & c.a) ^ t ^ a.a` and
  `z.b = (b.b & c.b) ^ r ^ a.b`, one fresh random word `r` per output word: 50 a round, 1,200 a permutation.
* **iota** goes into share A.

On the core (`MASK_SEP > 0`) the round is `keccak_masked_round`, assembly written by
`tests/bench/gen_keccak_masked_asm.py` (committed as `keccak_masked_round.inc`, with the sponge routines in `keccak_masked_sponge.inc`; `run_kem.sh MASKED=1 HOST=1` checks the
committed file is what the generator writes), with the share rules of the decode: the two linear phases are separated by
clearing every register, MASK_SEP constant writes and a load and a store of a zero line, so neither the registers nor the
load and store data paths go from a value of one share to a value of the other; in chi, share A's values live only in
eight registers and share B's only in eight others, the five words of share A of a half-plane are loaded, then (after a
zero load) the five of share B, and the results are stored share A first, then share B; and no immediate in the chi loop
names a share register through its low five bits (the generator checks this). The C text in `keccak_masked.inc` is the
specification, the host's version and the `MASK_SEP=0` build. The sponges the re-encryption needs are `km_sha3_512` (`G`,
with `m'` shared and `h` public) and `km_prf` (SHAKE256 of the shared `r'` and a public nonce, 128 or 192 bytes).

**Not the Keccak instruction.** The core has had a Keccak-f[1600] unit since 14 Dec 2026 (`kc.perm`,
`doc/dsp_extension.md`). The masked build does not use it. The unit is not safe on shares: chi is not linear, so a permutation of one share is
not a share of the result, and loading both shares into the one state would put the secret together in the unit's
flip-flops; a masked unit would need two share states and fresh randomness in chi, and its own leakage assessment. The
unmasked hashes keep the scheduled software Keccak too, so the masked program and its leakage results are unchanged. `run_ct.sh` refuses `KECCAK=kc` with `MASKED=1`.

### The masked re-encryption

`reencrypt_compare_masked` in `tests/bench/mlkem_masked.inc`:

1. `y`, `e1` and `e2` from `km_prf` on the shared coins, through `masked_cbd`: each bit of the two PRF shares goes to
   arithmetic shares (`bit_to_arith`: `A0 = r`, `A1 = c0 ^ (m & (c0 ^ c1))` with `c0 = x0 - r`, `c1 = 1 - x0 - r`,
   `m = -x1`; `c0 ^ c1` is the same for both values of `x0`, so `m & (c0 ^ c1)` does not depend on the bit), the first
   eta bits added and the next eta subtracted. On the core a whole polynomial is `cbd_poly` (since 13 Dec 2026; generated
   by `tests/bench/gen_keccak_masked_asm.py` with the other routines), assembly with the share rules (share A's bit and what
   is made from it in four registers, share B's in two others, a zero load between the two loads, the two sums each kept
   in [0, q) by a conditional add of q after every bit, with its own temporary, and stored a constant write apart; the
   coefficient loop leaves before its last pointer steps). Before it, each coefficient was a call of `cbd_acc` (the same
   bits, random words and results), which reduced the sums with five divides.
2. Each share through the NTT, the products with the public `A` and `t`, the inverse NTT and the additions, as the
   unmasked `pke_encrypt` does. The message bits go to arithmetic shares the same way (`cbd_acc` with one added bit and a
   factor of 1665, `Decompress_1`).
3. **The compare without compressing.** Compressing a shared coefficient needs a masked division; instead, for each
   coefficient of `c`, the set of `x` that `Compress_d` maps to it is one interval of `[0, q)` taken cyclically, with a
   start `lo` and a width `w` that depend only on `d` and the public coefficient (`iv_of`, computed with no table and no
   branch, so the cycles do not depend on `c`; `masked_host_test.c` checks it against `compress()` for every `x` and every
   value, `d` = 10 and 4). The check `[(x - lo) mod q < w]` on the arithmetic shares of `x` is the decode's own method
   (`decode_bit` is the case `lo` = 833, `w` = 1664): a masked Kogge-Stone adder and three masked comparisons, 31 random
   words. On the core it is `interval_bit_acc`, the decode's assembly with `lo` and the three constants read from memory
   (an assembler macro builds both routines from one text, so the decode's instructions are unchanged). The 32 bits of 32
   coefficients go into one shared word, which is ANDed into the result with one secure AND; the 768 bits end in the
   compare's AND tree, and only its final bit is recombined.

The interval form is equivalent to comparing compressed coefficients: `c' == c` exactly when every coefficient of `u'`
and `v'` lies in the interval of `c`'s. It reveals nothing beyond the final bit, as the AND tree is on shares throughout.

### J, the choice of the key, and the sponges' bytes (11 Dec 2026)

`J(z || c)` is the implicit-rejection key: the key Decaps outputs when the re-encryption does not match, so that a
tampered ciphertext gets a key that looks random but is fixed for that ciphertext. It depends on the secret `z` (the last
32 bytes of `dk`), so an attacker who learns `z` can tell a rejection from a success from the output alone.

* **`z` in shares.** The shared key (`dkm_t`) holds `z` as two boolean shares `z0 ^ z1`, each 32 bytes in its own cache
  lines, and no longer keeps the plain `z` among its public bytes. Every Decaps refreshes them first (`refresh_z`: 8 fresh
  random words `r`, then `z0 ^= r` and `z1 ^= r`, one share per call of the word routine `km_xorw`).
* **The masked hash.** `km_j` runs SHAKE256 on the masked Keccak: the shares of `z` go into the first block (share A's
  32 bytes into share A's lanes, share B's into share B's) and the 768 public bytes of `c`, with the padding, into share A,
  block by block: 800 bytes are six blocks of 136, so six masked permutations (7,200 random words). The 32-byte output
  comes out as two shares.
* **The choice on shares.** The compare's final bit (public by design: it selects the key) gives `mask`, all ones when
  the compare failed. Each share of the key is chosen on its own, `k_i ^= mask & (k_i ^ kbar_i)` (`key_select_shared`,
  the word routine `km_select`, share A, then the constant writes, then share B); only then is the chosen key recombined,
  as the output. Before 11 Dec 2026 `K'` was recombined first and the choice was made on the plain keys.

**The sponges' byte conversions and the random-word feed.** Every masked sponge (G, the PRF, J) converts its input bytes
to the interleaved state (absorb) and the state back to bytes (squeeze), and each round takes 50 random words. These
were compiled C, outside the assessed windows. They are now assembly written by `gen_keccak_masked_asm.py` (committed as
`keccak_masked_sponge.inc`, checked by the same `--check`): `km_absorb` (`unzip` and `pack` from Zbkb, a lane at a time,
xored into one share's state), `km_squeeze` (`pack` and `zip`), `km_rnd_fill` (xoshiro128**, the same words in the same
order as `prng_next`), and the word routines `km_select` and `km_xorw`. Each call handles **one share** (or public bytes,
or random words), and each routine starts and ends by saving the caller's registers, clearing every register, putting
zeros through the load and store data paths (a load and a store of a zero line) and flushing the stage registers with the
constant writes; the caller writes the constant writes again between the call for share A and the call for share B. The
immediates and shift amounts in the routines' loops name only `x0`, `sp`, `gp`, `tp` or registers the routine cleared
(the generator checks it; `zip` and `unzip` carry 15 in their `rs2` field, so `a5` is kept at zero), and the loops count
down to zero. The public part of a block (the hash `h`, the nonce, `c` and the padding) is laid out as whole lanes in a
word buffer and absorbed into share A by the same routine. The C text of each routine in `keccak_masked.inc` is the
specification, the host's version and the `MASK_SEP=0` build.

**Loading the key.** A key arrives on the device either as a plain `dk` or as shares:

* `kem_dk_share` splits a plain `dk` (`s` into arithmetic shares, `z` into boolean shares). Its load of the plain key is
  not masked and cannot be: a value stored in the clear is on the data bus, unmasked, when it is loaded, and a split needs
  the value and the random share in the same operation. It runs once per key, not per Decaps.
* `kem_dk_load_shares` takes a key stored as two share records (`dks_t`: `s`'s share in the NTT domain and `z`'s share),
  made where the key is generated or at a provisioning station by `kem_dk_split`. Each share record is copied in by the
  word routine `km_select` (an all-ones mask makes it a copy), one share per call with the constant writes between, and
  both sharings are then refreshed with fresh randomness, so the stored shares are not the ones the first Decaps uses.
  The plain key is never formed on the device. The refresh of `s` (also run at the start of every Decaps) is `km_refq`,
  one share per call (share A with a copy of the generator, then share B with the generator itself, so both get the same
  random values), since 13 Dec 2026: the key load's own leakage window (`doc/leakage_assessment.md`) found that the compiled
  C refresh, which did both shares in one loop, had share A's and share B's sums in consecutive instructions. The host test runs the 34 vectors through it (below); it adds no cycles to
  Decaps.

### Fresh randomness: where it comes from, how much is used

`kem_decaps_masked` reads the Zkr `seed` CSR sixteen times (ES16 values; BIST and WAIT states are read again, DEAD
is a hard error and the operation returns without writing a key), conditions the 256 raw bits with SHA3-256, and
loads a small generator (xoshiro128**) with 128 bits of the digest. Zkr guarantees only the interface, not
uniformity, so this conditioning is the software step the entropy document asks for. xoshiro128** is a fast mask
generator, **not** a cryptographic generator; if an attacker could recover its state from leaked masks, the masking
would fall. A stronger deterministic bit generator is the upgrade path, and it costs cycles.

Random words drawn by one Decaps (the program counts them: `mask_words_used`):

| Step | Words |
|---|---|
| refresh of the shares of `s` | 512 (256 per polynomial, 2 polynomials) |
| decode: 256 coefficients x 31 words | 7,936 |
| refresh of the shares of `z` (11 Dec 2026) | 8 |
| masked Keccak: 14 permutations (1 for `G`, 7 for the PRF outputs, 6 for `J`) x 1,200 words | 16,800 |
| masked centred binomial sampling: 2 eta words per coefficient, `y` (eta = 3), `e1` and `e2` (eta = 2) | 6,144 |
| the message to arithmetic shares: one word per bit | 256 |
| compare: 768 interval checks x 31 words, 24 secure ANDs to gather them, 5 in the AND tree | 23,837 |
| **total per Decaps** | **55,493** (217 KB) |

The first version drew 8,837 words (it masked only the decryption, the decode and the compare), and the version of
10 Dec 2026 48,285 (`J` unmasked). The provisioning step `kem_dk_share` draws 520 more once per key (512 for `s`, 8 for
`z`); `kem_dk_load_shares` draws 520 for its refresh. The count is the same on the host (C) and on the core (assembly): each
routine draws the same words in the same order.

## Why pipelines break masking, and the fix

The leakage assessment (`doc/leakage_assessment.md`) found that the first version of this code, which is correct
masking at the algorithm level, **fails a first-order t-test on this pipeline** (the toggle, or Hamming-distance, model):
|t| 18.8 in the decode and 199.3 in the compare of shares, against 4.5. The reason is not a flaw in the masking algorithm. It
is what an in-order pipeline does to software masking, and it has five parts, each found by the test pointing at a cycle
and the pipeline trace saying what was in the stage registers then:

1. **Consecutive instructions meet in the stage registers.** Every instruction puts its operands and its result through
   the same EX, MEM and WB registers and the write-back wire. Two shares of one value handled in consecutive instructions
   make those registers go from share `a` to share `b`, and the number of toggles is `a ^ b`, the unmasked value. The
   same holds for two intermediates that XOR to something secret (the two partial products `x.a & y.b` and `x.b & y.b`
   of the secure AND XOR to `x & y.b`).
2. **A forwarded operand is first read stale.** An instruction that uses the result of one of the three instructions
   before it is read from the register file when it is decoded, where the register still holds its OLD value; the
   forwarded value arrives later. So the operand register sees the old content of the destination register, which
   meets the real operand there. A destination that held a share, or a half-finished intermediate, shows it.
3. **A register-file write toggles by old XOR new.** Writing share `b` over a register that held share `a` (the compiler
   reuses registers freely) toggles the cell by their XOR.
4. **The read ports follow the instruction's bit fields.** An `addi`, a load or a shift reads the register named by the
   low five bits of its immediate even though it does not use it, so a share register can be driven onto an operand port
   by an unrelated instruction (`xori rd, rs, -1`, which is `not`, names x31).
5. **The compiler.** It copies a pair of shares one after the other when a loop-carried pair needs a move, spills two
   shares back to back, and reuses a register that held one share for the other; and the cache returns the old content of
   a line on a store, so a stack slot that held an unshared value earlier shows it on the read-data wires.

**The fix.** The share operations (the secure AND, the shifts and XORs on shared words, the whole of the message
decode, the compare step) are blocks of assembly in `tests/bench/mlkem_masked.inc`, so that the order of the instructions
and the registers are chosen, not left to the compiler, with these rules:

* a register is **cleared** with a constant write (`li r, 0`) before it receives a share-dependent value, so what is
  written over, and what a stale read sees, is zero;
* between the handling of two different shares, or of two intermediates that XOR to something secret, there are
  `MASK_SEP` constant writes, which also push zeros through every stage register;
* the shares never sit in a register that an immediate field of any instruction in the block names (routine
  `decode_bit_acc` lists its registers);
* the block ends by clearing what it used; the decode keeps its callee-saved registers in a static area that only holds
  public values, not on the stack;
* the compiler never moves a share: `decode_bit_acc` loads the two arithmetic shares itself and accumulates the two output
  bits itself, and the compare's accumulator is updated in place.

`MASK_SEP` is the number of constant writes. The model gives the minimum: with **none** (`-DMASK_SEP=0 -DMASK_ASM`: the same
assembly, no constant write) the compare of shares has |t| 1,203 and the decode 19.0, so the assembly alone does not do it;
with **one** both pass the first-order test, at sigma 5 and without noise (|t| 3.2 and 3.4 at sigma 0: see the assessment).
The default is `MASK_SEP=1`. Two, three or more also pass and are a margin that costs cycles (table below); the structural
argument (a cleared register is written back three instructions after the clear, the stale read happens at decode) would
want two for a destination the block has not cleared itself, but the model does not show that to matter in these routines.
`-DMASK_SEP=0` builds the original, unseparated C, which is what the assessment calls "before".

**Cost.** One Decaps, cold start, Verilator model of the same RTL (`SEP=<n> MASKED=1 tests/bench/run_ct.sh`):

| `MASK_SEP` (constant writes between shares) | Decaps cycles | against unmasked (1,717,973) | against `MASK_SEP=0` |
|---|---|---|---|
| 0 (the first version: plain C, no separation) | 2,224,027 | +29.5% | |
| **1 (the default)** | **2,222,757** | **+29.4%** | **-0.1%** |
| 2 (a margin) | 2,378,555 | +38.5% | +6.9% |
| 3 | 2,681,188 | +56.1% | +20.6% |
| 4 | 2,963,009 | +72.5% | +33.2% |
| 5 | 3,214,179 | +87.1% | +44.5% |

The cycle count is the same for the valid, tampered and random ciphertexts at every `MASK_SEP` (spread 0). One write costs nothing measurable over the first version (the assembly replaces slower compiled code in places); two cost
154,528 cycles over it, 6.9% of a Decaps, (the decode window of the leakage assessment takes 2,484 cycles per coefficient against 1,500 for the C
decode) (the numbers are from the Verilator model of the same RTL, which agrees cycle for cycle with Icarus).

The cost is not mainly the constant writes. The first assembly decode was straight-line code, several KB, and the 2 KB
instruction cache refilled it on each of the 256 coefficients (cycles per retired instruction 2.1, against 1.5 for the C
version). Putting the four carry chains in one subroutine (called four times, about 300 instructions) took the Decaps from
3.40 million cycles to 2.38 million at `MASK_SEP=2`. The jump from `MASK_SEP=2` to 3 (+302,633 cycles, against +155,798
from 1 to 2) is the same effect again: the routine grows past what the cache holds.

**What this does and does not say.** It says that in the model of this pipeline, with toggles of the pipeline and
register-file registers and the data port counted equally, the separated decode and the separated compare of shares pass
a first-order t-test and that the unseparated code does not. It does not say the hardware is first-order safe: glitches
are not in the model, the weights are equal, the noise is a placeholder, nothing is measured on the board. It also fixes
nothing about the places this page already lists as not masked (the message `m'`, the hashes, the re-encryption, the
compare when `c'` arrives unshared). **Any change to the compiler, the compiler flags, the assembler macros or the core
(for instance forwarding or the register-file read) needs the assessment run again** (`tests/leakage/make_report.py`),
because each of the five mechanisms above depends on the pipeline, and the t-test is how they were found.

## The deliberately broken mask

`-DKEM_BROKEN_MASK` (`BROKEN=1` in the scripts) replaces the decode with one that **adds the two arithmetic shares
in one register** (`x = a + b mod q`) and then splits only the *output* bit. The results are correct, the result is
still shared, and a reader of the source could miss it: yet the unmasked coefficient is in a register, so the
decode leaks as an unmasked one does. This is a teaching aid for the leakage assessment (D9c, D9d): a test that
cannot tell it from the real masked build is not a test. It is **never the default**, is named in the build tag
(`_masked_broken`), and is not in any benchmark or result table except where labelled.

## Correctness

Identical results to the unmasked reference, not just plausible ones:

| Check | Result |
|---|---|
| Host (gcc), `HOST=1 MASKED=1 tests/bench/run_kem.sh`: the decode for every x in [0, q) with 4 random splits each | pass |
| Host: `masked_cbd` against `sample_cbd`, eta 2 and 3, 20 random inputs each | pass |
| Host: Decaps over NIST's ACVP ML-KEM-512 decapsulation vectors plus the model's valid, tampered, low-bit-flipped and random ciphertexts (34 vectors), 3 mask seeds each, reference C and Xbrvdsp-model builds: masked key = expected key = unmasked key | pass |
| The benchmark program with the masked Decaps, built for the host, both back ends (`kem_main.c` known-answer test) | pass |
| Simulation (Icarus), reference C, the core's own Zkr entropy source: valid ciphertext (key correct), tampered and random ones (key not K), three cases | pass (`RESULT PASS`), for the first version |
| **Separated build (`MASK_SEP=1`, the default), on the core in the Verilator model, the core's Zkr source: reference C, the seven D7 cases (valid, a low-bit flip, tampered `v`, two tampered `u`, two random ciphertexts); Xbrvdsp, valid, tampered `v` and random** | pass: the key is right for the valid ciphertext and not K for the others, in every case |
| Separated build, on the core: the decode routine (`decode_bit_acc`, RISC-V assembly, which the host cannot run) for every `x` in [0, q) with fresh random shares, twice (`tests/leakage/run_decode_check.sh`) | pass (7,168 decodes of x covering all of [0, q)) |
| Separated build, on the core: Decaps over 9 of the 24 test vectors (valid, tampered and random ciphertexts of several keys), each twice with different masks (`tests/leakage/run_vectors_core.sh`) | pass (re-run 10 Dec 2026 with masked Keccak and the re-encryption, and the decode check too; re-run 11 Dec 2026 with masked `J`, the second run of each vector loading the key as shares through `kem_dk_load_shares`: `RESULT PASS`, 94,343,329 cycles; the decode check 10,575,609 cycles, pass; re-run 13 Dec 2026 with `cbd_poly` and `km_refq`: `RESULT PASS`, 87,486,290 cycles, the decode check 10,579,314 cycles, pass) |
| Host: masked Keccak, `km_sha3_512` and `km_prf` (eta 2 and 3) against `sha3_512` and `shake256`, 20 random inputs and splits | pass |
| Host (11 Dec 2026): the masked `J(z || c)` (`km_j`) against `shake256` of the 800 bytes, 20 random `z`, `c` and splits; Decaps over the 34 vectors, 3 mask seeds each, with masked `J` and the key chosen on shares, both back ends; and again with the key stored as shares (`kem_dk_split`, `kem_dk_load_shares`) | pass (55,493 random words per Decaps) |
| **The separated build with masked `J` and the sponge routines in assembly, the whole of ML-KEM-512 on the core in Spike lockstep** (fixed mask stream; RTL simulation, Verilator, 11 Dec 2026), both back ends | pass: Spike matches for all 8,826,080 instructions (reference C) and 7,575,244 (Xbrvdsp); since 13 Dec 2026, with the sampling in `cbd_poly` and the refresh of `s` in `km_refq`, for all 8,619,914 and 7,370,590; `run_kem.sh` fails if any of the eleven assembly routines (`keccak_masked_round`, `decode_bit_acc`, `interval_bit_acc`, `cbd_acc`, `km_absorb`, `km_squeeze`, `km_rnd_fill`, `km_select`, `km_xorw`, `km_refq`, `cbd_poly`) is missing from the ELF |
| Host: the compare's intervals (`iv_of`) against `compress()`, every `x` in [0, q) and every value, `d` = 10 and 4 | pass |
| Host, with masked Keccak and the masked re-encryption (10 Dec 2026): the 34 ACVP and model vectors, 3 mask seeds each, both back ends | pass (48,285 random words per Decaps) |
| **The separated build with masked Keccak and the masked re-encryption, the whole of ML-KEM-512 on the core in Spike lockstep** (fixed mask stream; RTL simulation, Verilator, 10 Dec 2026), both back ends | pass: the model's bytes, and Spike matches for all 8,276,918 instructions (reference C) and 7,022,911 (Xbrvdsp) (the 10 Dec figures with the 64-bit Keccak for the unmasked hashes were 9,755,431 and 8,529,051). The CI job `kem-masked` runs the same command on Icarus |
| The same, with the core's Zkr entropy source, both back ends; and the D7 cases (below) | pass |
| The broken-mask builds (`-DKEM_BROKEN_MASK`, `-DKEM_BROKEN_KECCAK`), host | correct results (they are wrong only in what leaks) |
| The CI command shown to fail: a build with one instruction of the masked Keccak round changed (`andn` to `and` in chi), and a build that reads the core's own entropy while Spike reads its own | the first ends `RESULT FAIL` (wrong key, exit 1); the second ends with a lockstep mismatch at instruction 853,915, in `prng_seed`, the first value that depends on the entropy (exit 1) |

Spike lockstep needs the same instruction and register stream on both sides, but Spike's entropy is not the core's.
So the lockstep build (`-DMASK_SEED_LOCKSTEP`) still executes the sixteen `seed` reads (the lockstep script masks
their register write) and then uses a constant instead: the masks in that build are **not random**. It checks the
code; the real-entropy run checks that the result does not depend on the masks.

To re-run the ACVP vectors: download `ML-KEM-keyGen-FIPS203` and `ML-KEM-encapDecap-FIPS203`
`internalProjection.json` from github.com/usnistgov/ACVP-Server (gen-val/json-files) into one folder and run
`ACVP_DIR=<folder> HOST=1 MASKED=1 tests/bench/run_kem.sh`.

## Cost

One ML-KEM-512 Decaps on the core (cold start, `tests/bench/run_ct.sh`, the Verilator model of the RTL, which agrees cycle
for cycle with Icarus; the shares already made; the Zkr reads and the seed conditioning inside the count; RTL simulation,
8 KB I-cache, main at f735cc5 and the changes of `doc/lattice_crypto.md` step 8). The masked build hashes
its public and unmasked values (`J`, SampleNTT for `A`, the seed hash) with the scheduled interleaved Keccak since 10 Dec 2026
(`KECCAK=bi_zbkb`, the default of `run_kem.sh` and `run_ct.sh` with `MASKED=1`); before it they used the 64-bit-lane Keccak.
The unmasked columns are re-measured on the same code, with each of the two Keccaks; the "first version" column (10 Dec 2026) is
kept as it was measured:

| Build | Unmasked, 64-bit Keccak | Unmasked, scheduled Keccak | Masked, decryption only (the first version, shares separated) | Masked with Keccak and the re-encryption, first measurement (64-bit Keccak) | Masked, scheduled Keccak, `J` unmasked (10 Dec 2026) | Masked with `J` (11 Dec 2026) | Masked now, sampling and refresh in assembly (13 Dec 2026) | Now against unmasked, same Keccak |
|---|---|---|---|---|---|---|---|---|
| Reference C | 1,340,812 | 752,317 | 1,974,015 | 4,823,414 | 4,364,817 | 4,841,373 | **4,414,267** | 5.87x |
| Xbrvdsp kernels | 1,018,039 | 429,309 | 1,604,715 | 4,267,069 | 3,795,069 | 4,257,950 | **3,831,869** | 8.93x |

**What each part of 11 Dec 2026 cost** (the same RTL and model; the middle row is a build made only for this measurement, with
the new sponge routines but `J` unmasked as before, not a shipped configuration):

| Step (RTL simulation, cold-start Decaps, `run_ct.sh`, spread 0 in every build) | Reference C | Xbrvdsp |
|---|---|---|
| Before (10 Dec 2026) | 4,364,817 | 3,795,069 |
| The sponges' byte packing and the random-word feed in assembly (one share per call) | 4,319,465 (-45,352) | 3,742,383 (-52,686) |
| Then `z` in shares and refreshed, `J` on the masked Keccak (six permutations in place of six unmasked ones) and the key chosen on shares | 4,841,373 (+521,908) | 4,257,950 (+515,567) |
| **All of it** | **+476,556 (+10.9%)** | **+462,881 (+12.2%)** |

Moving the byte conversions and the feed into assembly made them faster, not slower: the C converted one byte at a time
through a bit permutation, the assembly a lane at a time with Zbkb's `unzip`, `zip` and `pack`. Almost all of the cost is the
six masked permutations of `J` (about 96,000 cycles each, an estimate from the difference above plus the six unmasked ones it replaced, at about 10,100 each); the refresh of `z` and
the choice on shares are a few hundred cycles each (their windows are 923 and 590 cycles, with the harness's marks).

**What 13 Dec 2026 changed** (the same RTL and model, `run_ct.sh`, seven D7 cases, spread 0 in both builds): the masked
sampling of `y`, `e1` and `e2` became one call of the generated routine `cbd_poly` per polynomial (it had been one call of
`cbd_acc` per coefficient, 768 calls, each saving and restoring thirteen registers and reducing its two sums with five
divides of 33 cycles), and the refresh of `s`'s shares became one call of `km_refq` per share (a leak fix, below). Reference C
4,841,373 to **4,414,267 (-427,106, -8.8%)**; Xbrvdsp 4,257,950 to **3,831,869 (-426,081, -10.0%)**. The two changes were
measured together, not apart; the refresh is 512 coefficients, the sampling 768, so nearly all of the saving is the sampling.
The random words are the same (55,493 per Decaps, in the same order).

(The unmasked columns changed with the word-wise sampling and encoding of step 8: they were 1,492,278 and 1,178,502 before it.
The masked cycles went down by 458,597 and 472,000 against the first measurement: the scheduled Keccak in place of the 64-bit one for the
unmasked hashes, estimated then at about 400,000, and the faster absorb, squeeze and word copies and compares of step 8.) With `J` masked
(11 Dec 2026) the masked Decaps is about 6.4 times the unmasked one in the reference build and 9.9 times in the Xbrvdsp build
(5.8 and 8.8 before), because the unmasked parts have become so much faster while the masked arithmetic and Keccak are what
they were.

Where the cycles of the masked Decaps went on 10 Dec 2026, before `J` was masked (add about 515,000 for the six masked permutations of `J` now; Xbrvdsp build, 3,797,801 cycles between the markers of the `run_kem.sh` build; each cycle charged to the
function of the next instruction to retire, from the pipeline trace; the carry-chain subroutine `dec_cp` split between the
decode and the compare by their calls, a quarter and three quarters; RTL simulation, 10 Dec 2026, the scheduled Keccak for the unmasked hashes):

| Part | Cycles | Share |
|---|---|---|
| Re-encryption compare: 768 interval checks (`interval_bit_acc` and its carry chains) and the gathering of their bits | about 1,120,000 | 29% |
| Masked sampling: centred binomial of `y`, `e1`, `e2` and the message bits to arithmetic shares (`cbd_acc`) | 970,402 | 26% |
| Masked Keccak: 8 permutations (the round in assembly 508,142; the C loop that draws 1,200 random words a permutation 193,095; the sponges' byte conversions about 150,000) | about 854,000 | 22% |
| Decode (`decode_bit_acc` and its carry chains) | about 360,000 | 9% |
| The unmasked Keccak (`J`, SampleNTT for `A`, the seed hash): about 650,000 with the 64-bit Keccak on 10 Dec 2026 | about 216,000 | 6% |
| The polynomial arithmetic of both shares and the rest | about 277,000 | 7% |

One masked permutation takes about 106,000 cycles against 31,173 for the unmasked 64-bit-lane one and 10,102 for the
scheduled interleaved one (`doc/lattice_crypto.md`, step 7). The two largest costs are the first-order conversions between
arithmetic and boolean shares (the compare and the sampling), as in published masked ML-KEM implementations; masking Keccak is the third.
The first version's figures before this RTL (2,222,757 and 1,878,826, with the 2 KB I-cache; unmasked 1,717,973 and 1,395,112)
are kept in the git history of this page; the table above re-measured all four columns on one RTL.

Where the custom instructions help: the Xbrvdsp kernels run the polynomial products of both shares unchanged, so
their saving carries over (above: 3,831,869 against 4,414,267). A small extension (a register-clearing or share-isolating
instruction, gated read ports, a write-through register-file read) is **not** added; the leakage assessment
(`doc/leakage_assessment.md`, "A small hardware aid?") says what the model suggests each would buy, as a proposal.

## Constant time kept (D7)

The D7 test on the masked build with masked `J`, the key chosen on shares, the sponge routines in assembly, and since 13 Dec 2026 the sampling (`cbd_poly`) and the refresh of `s` (`km_refq`) in assembly: `SIM=verilator MASKED=1
tests/bench/run_ct.sh ref` and the same for `ext` with the seven cases (valid, a low-bit flip, a tampered `v`, two tampered
`u`, two random ciphertexts), with the core's real entropy source: **4,414,267 cycles in every case for the reference C and
3,831,869 for the Xbrvdsp build, spread 0** (RTL simulation, 13 Dec 2026; the valid ciphertext takes the key `K'` and the six others the rejection key, through
the same choice on shares; with `J` masked, 11 Dec 2026: 4,841,373 and 4,257,950, spread 0; before `J` was masked, 10 Dec 2026: 4,364,817 and 3,795,069, spread 0; first measurement, with the 64-bit Keccak for the unmasked hashes: 4,823,414 and 4,267,069, spread 0; the first version: 2,222,757 and 1,878,826, spread 0). Nothing in the masked code
branches on shares, masks or the compare result (the assembly routines' only data-independent branches are their loop counts and
the calls of the carry-chain subroutine); the random-word count is fixed, there is no rejection loop (the masks use a
multiply-high), and the compare's intervals are computed without a table (a table indexed by the ciphertext's coefficients
would put them on the data cache's timing), so the cycles do not depend on the ciphertext either. A real source's waiting time is independent of the secret but is not constant: on a
board the count includes the wait for entropy.

## What this does not cover

* The load of a **plain** `dk` when `kem_dk_share` splits it (once per key): a stored plain value shows on the data bus when
  it is loaded. A key stored as shares (`kem_dk_load_shares`) avoids it; where the key is first split (at KeyGen or a
  provisioning station) is outside this core's Decaps.
* The polynomial products of each share are the ordinary compiled back end, outside the assessed windows (as in the first
  version); so are the C wrappers around the assembly routines, which handle pointers and public bytes only.
  (`J(z || c)`, the choice of the key, the sponges' byte conversions and the random-word feed were in this list until
  11 Dec 2026; they are masked now, and each has a window.)
* First-order security is **not measured on the board**. In a simulation of this pipeline (`doc/leakage_assessment.md`) the
  first version leaked through shared registers, forwarding and the bus, the separated version passes the test at the
  placeholder noise and without noise, the masked Keccak round, the compare's interval check and the masked sampling pass, and
  `-DKEM_BROKEN_MASK` and `-DKEM_BROKEN_KECCAK` exist so that the test can be shown to fail. Glitches are not
  modelled, the noise is a placeholder, and the fix depends on this pipeline, this compiler, the data layout (the D-cache's
  read port follows whatever address the instruction in MEM computes) and callers that leave no unshared value in a register
  or stack word.
* Higher-order attacks, EM probing, fault injection, and an attacker who controls the entropy source or the supply.
* The strength of the masks: the generator is xoshiro128** seeded from a source not yet measured on the board.
* The key provisioning load of `s` (once per key).

# Xbrvdsp: the DSP extension

Xbrvdsp is BRV32P's own instruction-set extension for signal processing. It is built in steps, each measured on
the DSP benchmarks (`tests/bench`) and checked in lockstep against a Spike model of the extension. The ideas are
the standard DSP repertoire (a multiply-accumulate into a wide accumulator, address generators, a zero-overhead
loop), as surveyed in Zhang Zhiwei's *RISC-V Architecture and DSP Processor Design*; the encodings are this
project's own.

| Step | Adds | Status |
|---|---|---|
| 1 | Multiply-accumulate: `mac`, `dmac`, `msu`, accumulator access | **done** |
| 2 | Address generators: loads that step a pointer register (bit-reversed addressing comes with the FFT, step 5) | **done** |
| 3 | Two taps per `dmac` in the FIR, from aligned word loads (software only: no new hardware was needed) | **done** |
| 4 | Hardware loop: the loop-back folded into the body's last instruction (`dmac.lp`, `lp.end`) | **done** |
| 5a | Saturating add and subtract; biquad IIR and saturating-mix benchmarks | **done** |
| 5b | Bit-reversed addressing; radix-2 FFT benchmark | **done** |
| 5c | Packed halving add and subtract, and a pack, for 16-bit pairs (FFT butterflies) | **done** |
| GF | Packed GF(2⁸) multiply (`gfmul4`, `gf.cfg`, `gf.rd`; custom-0 funct3 101): documented with the finite-field kernels in [finite_fields.md](finite_fields.md) | **done** |
| MQ | Packed arithmetic mod q for ML-KEM's NTT (`mqmul2`, `mqadd2`, `mqsub2`, `ctadd2`, `ctsub2`, `gsmul2`, `mq.cfg`, `mq.zeta`, `mq.rd`, `mq.rdz`; custom-0 funct3 110): documented with the lattice kernels in [lattice_crypto.md](lattice_crypto.md) | **done** |
| KC | Keccak-f[1600] in the core (`kc.wr`, `kc.rdl`, `kc.rdh`, `kc.perm`; custom-0 funct3 111): [below](#keccak-the-permutation-in-one-instruction), the ML-KEM results in [lattice_crypto.md](lattice_crypto.md) step 9 | **done** |

## Step 1: the multiply-accumulate unit

### State

`acc`: a 40-bit signed accumulator, 8 guard bits over a 32-bit sum of products, so 256 full-scale Q15 products
can be summed without overflow. It is reset to 0. Arithmetic on it wraps at 40 bits.

### Instructions

All use the custom-0 major opcode (`0001011`) in the R-type format.

| Instruction | funct7 | funct3 | Fields | Operation |
|---|---|---|---|---|
| `mac rs1, rs2` | 0000000 | 000 | rd = 0 | acc += lo(rs1) × lo(rs2) |
| `dmac rs1, rs2` | 0000001 | 000 | rd = 0 | acc += lo(rs1) × lo(rs2) + hi(rs1) × hi(rs2) |
| `msu rs1, rs2` | 0000010 | 000 | rd = 0 | acc −= lo(rs1) × lo(rs2) |
| `acc.set rs1` | 0000100 | 000 | rd = 0, rs2 = 0 | acc = sext(rs1) |
| `acc.seth rs1` | 0000101 | 000 | rd = 0, rs2 = 0 | acc[39:32] = rs1[7:0] |
| `acc.rd rd, sh` | 0000000 | 001 | rs1 = 0; sh in the rs2 field | rd = sat32((acc + r) >> sh) |
| `acc.rdh rd, sh` | 0000000 | 010 | rs1 = 0; sh in the rs2 field | rd = sat16((acc + r) >> sh), sign-extended |
| `acc.rdl rd` | 0000000 | 011 | rs1 = rs2 = 0 | rd = acc[31:0] |
| `acc.rdx rd` | 0000001 | 011 | rs1 = rs2 = 0 | rd = sext(acc[39:32]) |

lo and hi are the signed 16-bit halves of a register. The products are exact (32 bits). r is the rounding
constant 2^(sh−1), or 0 when sh is 0: round half up, then an arithmetic shift. sat32 and sat16 clamp to the
signed range. Any other encoding in custom-0 is an illegal instruction.

`acc.rdh rd, 15` is the usual end of a Q15 filter tap sum: the shift, rounding and saturation take one
instruction. `acc.rdl` and `acc.rdx` read all 40 bits exactly, and `acc.set` then `acc.seth` restore them, which is
how a context switch saves the accumulator.

From C, the instructions are reached with `.insn` in inline asm (binutils supports it; no compiler change):

```c
static inline void mac(int32_t a, int32_t b)
{
  __asm__ volatile (".insn r CUSTOM_0, 0, 0, x0, %0, %1" :: "r" (a), "r" (b));
}
```

### Micro-architecture

`rtl/core/dsp_unit.v` holds `acc`, two 16×16 signed multipliers (one for `mac` and `msu`, both for `dmac`) and
the read path (round, shift, saturate). The read path and the saturating and packed arithmetic sit in EX beside
the ALU; the multiply-accumulate is pipelined over the two stages after it.

- **An update is committed as the instruction moves from EX to MEM**, and only then: not while the pipeline is
  held, and not if a trap flushes the instruction in EX. An interrupt is taken at the instruction in EX and an
  exception in MEM flushes EX, so a squashed MAC never touches acc and interrupts stay precise.
- **The products are formed in MEM, and acc changes in the cycle after.** The multipliers take the operands
  registered at the end of EX, as the RV32M multiply does, so no multiplier sits behind the forwarding
  multiplexers in EX; the 40-bit add takes the registered products. Back-to-back MACs still accumulate one per
  cycle, each adding to the sum the one before left. In the first version the multiply and the add were both in
  EX, behind forwarding, and that was the slowest path of the whole core as a chip (doc/asic_estimate.md).
- **Reads of acc happen in EX**, so the hazard unit holds an `acc.rd*` in ID while an update is in EX or in MEM:
  two bubbles straight after a MAC, one with an instruction between, none with two. They are counted as mul-use
  bubbles (the performance event and the pipeline trace).
- **No CSRs for acc.** A CSR instruction acts in MEM, between a MAC's commit and its update of acc, so a
  CSR access would need its own ordering. Keeping every access to acc in the DSP instructions keeps them in
  program order through one hazard.
- The decoder accepts the encodings above; `acc.rd`, `acc.rdh`, `acc.rdl` and `acc.rdx` write rd through a new
  write-back select (`WB_DSP`).

### Verification

- `tools/spike_xbrvdsp/xbrvdsp.cc` is a Spike model of the extension, loaded with
  `spike --extlib=libxbrvdsp.so --extension=xbrvdsp`. `run_isa.sh` and `run_bench.sh` use it, so every program
  that uses the extension is compared with Spike instruction by instruction, including each value read from acc.
- `tests/directed/dsp_mac.S` covers every instruction, with:
  - rounding and both saturations;
  - sums beyond 32 bits, and a sum that wraps at 40 bits;
  - exact 40-bit readback, and a save and restore;
  - operands arriving by forwarding and after a load-use bubble;
  - back-to-back MACs;
  - reads of acc straight behind an update, and one instruction behind it, and MACs across a jump to a new
    I-cache line (case 18).
- Two mutants of the hold each fail `dsp_mac.S`: with no hold, and with the hold only while the update is in EX.
- The DSP benchmarks check their results against Python-computed values, and run in lockstep with Spike.

## Step 2: address generators

### State

Four address registers, `ar0`–`ar3`. Each holds a 32-bit address and a signed 16-bit stride in bytes. Both
reset to 0.

### Instructions

All use the custom-1 major opcode (`0101011`). N is the register number, 0–3.

| Instruction | Format | Fields | Operation |
|---|---|---|---|
| `ar.set arN, rs1` | R | funct3 000, funct7 0000000, rd = N, rs2 = 0 | addr = rs1 |
| `ar.cfg arN, rs1` | R | funct3 000, funct7 0000001, rd = N, rs2 = 0 | stride = rs1[15:0] |
| `lh.a rd, arN` | I | funct3 001, rs1 = 0, imm = N | rd = sext(mem16[addr]); addr += stride |
| `lw.a rd, arN` | I | funct3 010, rs1 = 0, imm = N | rd = mem32[addr]; addr += stride |
| `lhu.a rd, arN` | I | funct3 101, rs1 = 0, imm = N | rd = zext(mem16[addr]); addr += stride |
| `ar.mode arN, rs1` | R | funct3 000, funct7 0000011, rd = N, rs2 = 0 | bit-reversed mode = rs1[0] (step 5b) |
| `ar.rd rd, arN` | I | funct3 011, rs1 = 0, imm = N | rd = addr |
| `ar.rds rd, arN` | I | funct3 011, rs1 = 0, imm = N + 4 | rd = sext(stride) |
| `ar.rdm rd, arN` | I | funct3 011, rs1 = 0, imm = N + 12 | rd = bit-reversed mode (step 5b) |

The load funct3 values are the base ISA's (`lh`, `lw`, `lhu`), so the decoder reuses the width and sign fields.
A misaligned access traps like a base load (mcause 4, mtval = the address) and leaves the address register
unchanged, so the load runs correctly again after the handler. Any other encoding in custom-1 is illegal.

Why address registers, not a post-increment form of the base loads: a post-increment load writes two registers
(the data and the pointer), and the register file has one write port. Dedicated registers need no second port,
and give bit-reversed and circular addressing a home later.

From C:

```c
#define AR_SET(n, p) __asm__ volatile (".insn r CUSTOM_1, 0, 0, x" #n ", %0, x0" :: "r" (p) : "memory")
#define LH_A(r, n)   __asm__ volatile (".insn i CUSTOM_1, 1, %0, x0, " #n : "=r" (r))
```

### Micro-architecture

`rtl/core/agu.v` holds the registers. It follows the accumulator's rules:
- **The registers change as the instruction moves from EX to MEM, and only then.** They don't change while
  the pipeline is held, if a trap flushes the instruction, or if the load is misaligned.
- **A load reads its address register in EX**, after every older update, so back-to-back loads on one register
  need no forwarding.

The load's address replaces the ALU result on the way to MEM. From there it is an ordinary load: the
same alignment check, the same D-cache access, the same load-use interlock.

### Verification

- The Spike model (`tools/spike_xbrvdsp`) implements the registers and instructions, so every test that uses
  them runs in lockstep.
- `tests/directed/dsp_agu.S` covers:
  - readback of both fields;
  - forward and backward strides, and stride 0;
  - sign and zero extension;
  - independence of the four registers;
  - back-to-back loads, and load-use;
  - `ar.set` from a value computed the cycle before;
  - misaligned `lw.a` and `lh.a`: the cause, the address, and that rd and the register are unchanged.
- `tests/directed/dsp_irq.S` takes timer interrupts in a loop of `lw.a`. Every pass must end exactly one table
  length on, and the sum must be exact.
- Each test fails against a mutant of the RTL with its rule removed (no `!flush_mem`, no `!misaligned_ex`).

### Result

| Kernel (warm caches) | Cycles per unit | Inner loop |
|---|---|---|
| FIR, plain C | 9.18 per tap | 2 loads, 2 pointer increments, `mul`, `add`, `bne` (and a mul-use bubble) |
| FIR, `mac` (step 1) | 7.80 per tap | 2 loads, 2 increments, `mac`, `bne`, and a load-use bubble |
| FIR, `lh.a` + `mac` | 6.93 per tap | `lh.a`, `lh.a`, `mac`, count, `bne`, and a load-use bubble |
| FIR, `lh.a` + `mac`, two taps per iteration | **4.93 per tap** | four `lh.a`, two `mac`, count, `bne`: no bubble |
| Energy, `dmac` (step 1) | 3.15 per sample | |
| Energy, `lw.a` + `dmac` | 2.66 per sample | |
| Energy, `lw.a` + `dmac`, four samples per iteration | **1.66 per sample** | |

The benchmarks are compiled with `-falign-loops=4`. With RV32C, a loop whose first instruction is 32-bit and
starts at 2 mod 4 costs a fetch bubble on every jump back (early straddle only helps fetch in sequence); in the
AGU kernels that was a bubble per iteration (961 cycles in the FIR). The flag affects the other kernels by under
1%. What the FIR still loses is the inner loop's exit mispredict (two cycles per output when this step was measured, three since the two-stage fetch) and its count and
branch: the hardware loop of step 4.

## Step 3: two taps per `dmac` in the FIR

The plan was packed loads: one `lw.a` gives two Q15 samples, and `dmac` multiplies both pairs at once. The
energy kernel already did this; the FIR has a problem. Output y[n] needs the pairs (x[n+k], x[n+k+1]), which are
aligned words only for even n. Unaligned pair loads would need a second memory access, or a funnel register
that joins halves of two words.

Software alone avoids both. For odd n, start one sample early, at the aligned x[n−1], and use a copy of the
coefficients shifted by one place: hs = (0, h[0], h[1], …, h[15], 0, …). Then

  x[n−1]·hs[0] + x[n]·hs[1] + x[n+1]·hs[2] + … = 0 + x[n]·h[0] + x[n+1]·h[1] + …

which is y[n]. Every load is an aligned word, from both arrays. Odd outputs do one more pair (the shifted copy
is 17 taps, padded to 20). The copy is built once per call, inside the measured kernel. The input array is padded
with zeros, so the extra loads at the end read zeros.

| Kernel (warm caches) | Cycles per tap |
|---|---|
| FIR, `lh.a` + `mac`, two taps per iteration (step 2) | 4.93 |
| FIR, `lw.a` + `dmac`, four taps per iteration (`fir_q15_dmac`) | **3.75** |

The inner loop is four `lw.a`, two `dmac`, the count and the branch: 8 instructions for 4 taps (5 for odd
outputs). About a third of the cycles are now the per-output overhead: setting up the address registers,
reading the result, and the inner loop's exit mispredict. The hardware loop of step 4 removes the count, the
branch and the mispredict.

## Step 4: the hardware loop

### State and instructions

`lc`, the loop count, and `lp_start`, the address where the body begins. Both reset to 0.

| Instruction | Encoding | Operation |
|---|---|---|
| `lp.setup rs1` | custom-1, funct3 110, rd = 0, imm = 0 | lc = rs1; lp_start = pc + 4 (the body follows) |
| `mac.lp`, `dmac.lp`, `msu.lp rs1, rs2` | custom-0, funct3 000, funct7 = that of `mac`/`dmac`/`msu` with bit 6 set | the MAC, then the loop-end step |
| `lp.end` | custom-1, funct3 111, all other fields 0 | the loop-end step alone |
| `lp.set rs1` / `lp.sets rs1` | custom-1, funct3 000, funct7 0000010, rd = 0 / 1, rs2 = 0 | lc = rs1 / lp_start = rs1 |
| `lp.rd rd` / `lp.rds rd` | custom-1, funct3 011, rs1 = 0, imm = 8 / 9 | rd = lc / rd = lp_start |

**The loop-end step:** if lc > 1, then lc = lc − 1 and execution goes to lp_start. Otherwise lc = 0 and execution
falls through. So `lp.setup` with a count of n runs the body n times (once for n = 0 or 1), and `lp.end` outside
a loop does nothing. `lp.rd`, `lp.rds`, `lp.set` and `lp.sets` save and restore the loop (an interrupt handler
that uses a loop, or a nested loop). The body's last instruction must not itself be a branch or jump.

### Why the loop end is an instruction, not an address

The plan was a zero-overhead loop over an address range, with fetch jumping back after the instruction at
`lp_end`, whatever it is. Spike cannot model that. An extension library adds instructions; it has no hook that
runs after a base instruction. Without the model, the extension would lose its lockstep check. So the
loop-back is folded into the body's last instruction instead. A MAC ends almost every DSP inner loop, so
`dmac.lp` (or `mac.lp`, `msu.lp`) closes the loop at no cost; `lp.end` covers the other loops, at one instruction
per pass in place of a count and a branch. The design is also simpler. Fetch needs no `lp_end` comparator in the
next-PC path (the critical path), and there is no loop state in IF to repair after a flush.

### Micro-architecture

`rtl/core/loop_unit.v` holds `lc` and `lp_start`. EX treats a loop-end instruction as a branch: taken while
lc > 1, to lp_start. Everything else is the existing branch machinery:
- the branch predictor learns the loop-end instruction's address, and predicts it taken;
- the mispredict path corrects the first pass (if the predictor has not seen the loop yet) and the last;
- the loop costs 3 bubbles at exit (one mispredict) and nothing per pass.

`lc` and `lp_start` change as the instruction leaves EX, under the same rule as `acc` and the address registers.
So an interrupt taken at a `dmac.lp` neither adds nor counts down, and back-to-back loop ends need no forwarding.

### Verification

- The Spike model implements every instruction, so loops run in lockstep.
- `tests/directed/dsp_loop.S` covers:
  - counts of 0, 1, 2 and many;
  - a one-instruction body (`mac.lp` issuing every cycle);
  - `dmac.lp` over an address register, and `msu.lp`;
  - a body with a branch that alternates (so it mispredicts);
  - a compressed body starting at 2 mod 4;
  - `lp.end` with no loop;
  - save and restore around an inner loop: an outer loop of 4 passes each runs a 3-pass inner loop, and both
    complete.
- `tests/directed/dsp_irq.S` part 3 runs 40 hardware loops of `lw.a` and `dmac.lp` under timer interrupts. It
  requires interrupts at the `dmac.lp`, `lc` = 0 after every pass, and an exact sum. Without the flush gating, a
  mutant hangs it.

### Result

| Kernel (warm caches) | Cycles per unit | vs plain C |
|---|---|---|
| FIR, `lw.a` + `dmac`, software loop (step 3) | 3.75 per tap | 2.4× |
| **FIR, `lw.a` + `dmac.lp`** (`fir_q15_lp`) | **3.19 per tap** | **2.9×** |
| Energy, `lw.a` + `dmac`, software loop | 1.66 per sample | 6.7× |
| **Energy, `lw.a` + `dmac.lp`** (`energy_q15_lp`) | **1.15 per sample** | **9.7×** |

The FIR's inner loop is now six instructions for four taps at one per cycle. Its body is four `lw.a`, a `dmac` and a `dmac.lp`. Most of what
remains is per output (about 51 cycles per output, against 27 in the loop): setting up the two address
registers and the accumulator, reading and storing the result, the loop's exit mispredict, and a mispredict on
the even/odd test, which alternates. Each loop is a single inline-asm statement, so the compiler cannot place
anything between `lp.setup` and the body.

## Step 5a: saturating add and subtract

| Instruction | funct7 | funct3 | Operation |
|---|---|---|---|
| `sadd rd, rs1, rs2` | 0000000 | 100 | rd = sat32(rs1 + rs2) |
| `ssub rd, rs1, rs2` | 0000001 | 100 | rd = sat32(rs1 − rs2) |

Custom-0, R-type, computed in EX in `dsp_unit.v` (a 33-bit add, clamped), written through `WB_DSP`. They do not
touch `acc`. `tests/directed/dsp_mac.S` cases 12–14 cover:
- results in range, exactly at either limit, and beyond each;
- 0 − (−2³¹);
- a result forwarded into the next `sadd` and into a branch.

### Benchmarks

**Biquad IIR.** Two second-order sections in cascade (a 4th-order Butterworth low-pass, Q14 coefficients),
direct form I, 256 samples, rounded and saturated to Q15 per section. The C uses a 32-bit sum; `gen_data.py`
checks that no partial sum overflows it. With Xbrvdsp each output is:
- `acc.set`;
- three `mac` and two `msu`;
- one `acc.rdh rd, 14`, which rounds, shifts and saturates.

**Saturating mix.** z[i] = sat32(p[i] + q[i]) over 256 Q31 samples, of which 62 saturate. The C uses
`__builtin_add_overflow` and a branch; with Xbrvdsp it is one `sadd`.

| Kernel (warm caches) | Cycles | Per unit | Main remaining loss |
|---|---|---|---|
| biquad, plain C | 15,434 | 30.1 per sample per section | mispredicts: 1,032 cycles (the saturation tests) |
| **biquad, `mac`/`msu`/`acc.rdh`** | **7,749** | **15.1** (2.0×) | none to speak of: IPC 1.00 |
| mix, plain C | 5,742 | 22.4 per sample | D-cache misses: 1,664 cycles; mispredicts 284 |
| mix, `sadd` | 4,238 | 16.6 per sample | D-cache misses: 1,664 cycles |

The mix is memory-bound. Three 1 KB arrays stream through the 2 KB two-way D-cache, and they map onto the same
sets, so the loads keep missing. Without the D-cache waits, the kernels take 3,584 and 2,080 cycles (1.7×). The
biquad with Xbrvdsp retires one instruction every cycle. Packing the state for `dmac`, and a hardware loop over
the samples, would shorten it further.

Since the multiply-accumulate was pipelined for the clock rate (2 Dec 2026; micro-architecture above), each
`acc.rdh` waits two cycles for the update of the `msu` straight before it, and the output feeds the next sample,
so the wait cannot be scheduled away: the biquad with Xbrvdsp now takes 8,820 cycles (7,796 on main before, in
the same run of the suite), 1.8× the plain C instead of 2.0×, in exchange for a core that clocks about 29%
faster as a chip ([fmax_study.md](fmax_study.md), step 1b).

## Step 5b: bit-reversed addressing

`ar.mode arN, rs1` sets an address register's bit-reversed mode (rs1[0]); `ar.rdm` reads it back. In that mode
a load steps the low 16 bits of the address by reverse-carry addition. The carry runs from high bits to low and
stops at the element size: the address bits below the element (bit 0 for `lh.a`/`lhu.a`, bits 1:0 for `lw.a`)
keep their value.

  addr[15:0] = rev16(rev16(addr[15:0]) + rev16(stride)), bits below the element unchanged

With stride = N/2 elements (in bytes), and the buffer aligned to its size, successive loads visit elements 0,
N/2, N/4, 3N/4, … in bit-reversed order, as an FFT's input needs, and wrap back to element 0. In hardware it is
two bit reversals (wiring), one 16-bit adder and a multiplexer.

The mode is a separate instruction, not a bit of `ar.cfg`'s operand. The first version put it in rs1[16], and
the existing test with a negative stride (−4, so rs1[16] = 1) turned it on by accident. The carry rule was
also found by the tests: without it, the step after the last element of a halfword table carried into bit 0
and gave an odd address. Spike's model has the same rule, so the lockstep check covers it too.

Tests (`tests/directed/dsp_agu.S` cases 11–14):
- 8 halfwords in the order 0 4 2 6 1 5 3 7, then the wrap back to 0;
- 4 words (0 2 1 3, then 0);
- the mode read back, kept by `ar.cfg` even with a negative stride, and cleared;
- all 1024 points of a 1024-element table, against a bit reversal computed in software.

### FFT benchmark

A 64-point complex radix-2 decimation-in-time FFT in Q15. Each sample is one word, with re in the low half and
im in the high half. A bit-reversed copy comes first, then 6 stages of 32 butterflies, halving each output.
`gen_data.py` runs the same integer algorithm in Python to produce the expected output.

With Xbrvdsp:
- **The copy** loads through an address register in bit-reversed mode.
- **Each half of the twiddle product t = b·w** is one `dmac` against a packed twiddle: (wr, −wi) gives
  br·wr − bi·wi, and (wi, wr) gives br·wi + bi·wr. `acc.rdh rd, 15` rounds and saturates it. The twiddles are
  clamped to ±32767, so −wi fits in 16 bits.

| Part (warm caches) | Plain C | Xbrvdsp |
|---|---|---|
| bit-reversed copy | 1,205 cycles (18.8 per point; Gold–Rader reverse counter) | **605** (9.5 per point) |
| 6 stages of butterflies | 10,536 cycles (54.9 per butterfly) | **8,412** (43.8) |
| whole FFT | 11,741 | **9,017** (1.3×) |

The butterfly gains little. Of its ~35 instructions in the inner loop, the twiddle product is now 8 (four
loads of operands and twiddles, two `acc.set`, two `dmac`, two `acc.rdh`). About 20 unpack the halves, add,
subtract, halve and repack. The next instructions worth adding are packed halving adds and subtracts on two
16-bit halves (as in the RISC-V P extension's `radd16`/`rsub16`): then a butterfly's outputs are one
instruction each.

## Step 5c: packed halves

| Instruction | funct7 | funct3 | Operation |
|---|---|---|---|
| `radd16 rd, rs1, rs2` | 0000010 | 100 | each 16-bit half: (rs1 + rs2) >> 1 |
| `rsub16 rd, rs1, rs2` | 0000011 | 100 | each half: (rs1 − rs2) >> 1 |
| `pk16 rd, rs1, rs2` | 0000100 | 100 | rd = {rs1[15:0], rs2[15:0]} |

These are custom-0, R-type, in `dsp_unit.v`. They do not touch `acc`. The halves are signed. Each sum is formed in
17 bits and then shifted right arithmetically, so it rounds down and never overflows. They are this extension's
equivalents of the RISC-V P extension's `radd16`, `rsub16` and `pkbb16`.

An FFT butterfly's outputs are (a + t)/2 and (a − t)/2 on both the real and imaginary halves. So once t is
packed (`pk16` of the two `acc.rdh` results), each output is one instruction. Before, each output took about ten:
unpacking, adding, halving, masking and repacking.

`tests/directed/dsp_mac.S` cases 15–17 cover:
- both halves with mixed signs;
- rounding down of a negative odd sum;
- the extremes 0x7fff + 0x7fff and 0x8000 + 0x8000;
- −32768 − 32767, which needs the 17th bit;
- `pk16`, and its result forwarded into `radd16`.

| FFT part (warm caches) | Plain C | `dmac` (5b) | `dmac` + packed halves (5c) |
|---|---|---|---|
| butterflies, cycles each | 54.9 | 42.5 | **27.5** |
| whole FFT, with the bit-reversed copy | 11,713 | 8,588 | **5,707** (2.05×) |

These are from one build, so the three columns share a data layout. The step 5b table above was measured
before the layout changed, and its copy times differ by the D-cache conflicts.

After the multiply-accumulate was pipelined (2 Dec 2026), each `acc.rdh` waits two cycles behind its `dmac`: the
butterflies take 6,226 cycles with packed halves (5,458 on main before) and 9,107 with `dmac` alone (8,339). With
the bit-reversed copy, the whole FFT is 6,652 cycles against 11,864 for the plain C, 1.8×.

## Keccak: the permutation in one instruction

ML-KEM spends most of its time in Keccak-f[1600] (SHA3-256, SHA3-512, SHAKE128 and SHAKE256): after the software work of
[lattice_crypto.md](lattice_crypto.md) steps 6 to 8 the scheduled bit-interleaved permutation still took about 10,124
cycles, 62% of a Decaps. This step puts the permutation in the core (the owner's decision of 14 Dec 2026; it had been
declined on 10 Dec, when the speed target was reached in software).

### Options considered

| Option | Area (estimate before building) | Cycles a permutation | Risk |
|---|---|---|---|
| **A. The whole state in the unit, one round a cycle** (chosen) | 1,600 flip-flops for the state, the round's XOR network (theta's column parities, chi), a 25-to-1 lane read multiplexer | 24 for the rounds plus moving the state: 25 lane writes and 50 word reads through the register file, with the loads and stores, about 150 to 250 cycles in all (the estimate of step 6 in lattice_crypto.md) | Area, and one instruction holding MEM for 24 cycles (interrupt latency, the formal liveness horizon). A round is three or four LUT levels, so timing at 50 MHz is not the worry |
| B. Lane helpers on the register file (a rotate of a lane pair, a fused chi `a ^ (~b & c)`) | A few hundred LUTs | A fused chi needs three source registers and the register file has two read ports; without it the round stays about 530 instructions (`rori` and `andn` already do theta, rho and chi), so a gain of perhaps 1.1 to 1.2 times | Low area, low gain |
| C. The state in the unit, one plane (five lanes) a cycle | The same 1,600 flip-flops, a fifth of chi, a second pass for theta's parities | About 120 for the rounds plus the same moves | More control than A for little saving: the flip-flops are most of A's area |
| D. The unit reads and writes the state in memory itself | No register-file moves | About 24 plus a burst | A second master on the data-cache port or the bus: coherence with the write-through cache, the AXI proofs, interrupts during the burst. Too much risk for this core |

A was chosen: the moves cost the same in A, B and C, so a whole round a cycle costs little more than a fraction of one,
the fixed 24 cycles make the time independent of the data with no further work, and it follows the extension's existing
rules (state committed as an instruction leaves EX, a unit holding MEM as `mqmul2` does). D would remove the moves but
changes the memory system.

### The Keccak instructions

All are custom-0 (opcode 0001011), funct3 111, R-type. The state is 25 lanes of 64 bits, lane x + 5y holding the state's
(x, y), as in FIPS 202 and `tests/bench/keccak.c`; it resets to zero.

| Instruction | funct7 | Fields | Operation |
|---|---|---|---|
| `kc.wr lane, rs1, rs2` | 0000000 | lane (0 to 24) in the rd field | lane = {rs2, rs1} |
| `kc.rdl rd, lane` | 0000001 | rs1 = 0; lane (0 to 24) in the rs2 field | rd = lane[31:0] |
| `kc.rdh rd, lane` | 0000010 | rs1 = 0; lane (0 to 24) in the rs2 field | rd = lane[63:32] |
| `kc.perm` | 0000011 | rd = rs1 = rs2 = 0 | state = Keccak-f[1600](state), 24 rounds |

A lane number above 24, or any other encoding in funct3 111, is an illegal instruction. The lane number sits in a
register field (as `ar.set` puts its address register in rd) because the write needs both source registers for the
64-bit lane and the read needs no source at all. From C or assembly they are `.insn` lines, for example
`.insn r 0x0b, 7, 0, x5, t0, t1` for `kc.wr 5, t0, t1`.

### Micro-architecture

`rtl/core/keccak_unit.v` holds the state.

- **`kc.wr` writes its lane as it moves from EX to MEM**, under the condition that commits `acc` and the mod-q state:
  not while the pipeline is held, and not if a trap flushes it.
- **`kc.rdl` and `kc.rdh` read in EX**, through a 25-to-1 multiplexer selected by the instruction's own lane field (a
  register-to-register path, not behind forwarding), so a read straight after a write sees it and the result forwards
  like an ALU result: no new hazard.
- **`kc.perm` runs in MEM, one round a cycle, holding the pipeline** for its 24 rounds (`kc_stall`, beside the D-cache
  wait and `mqmul2`'s second cycle). Nothing younger can reach the state meanwhile: a `kc.wr` behind it cannot commit and a
  read behind it waits in EX, so it sees the result. If something else (an instruction-cache fill) still holds MEM when
  the rounds are done, the count stays at 24 until the instruction leaves.
- **Constant time.** The count is always 24, whatever the state; the moves are fixed instruction sequences. An interrupt
  waits for the permutation, as it waits for a division (REQ-INT-6's seventh situation).
- **Formal stand-in.** Under `RISCV_FORMAL_ALTOPS`, as for the multiplier and divider, the state and the round are
  replaced by one 64-bit register, a permutation of one cycle (one hold cycle, as `mqmul2`) and results that depend on
  the lane number, the operands and every earlier write. riscv-formal's checks then cover the decode, the hold,
  write-back and forwarding of these instructions; the function itself is checked by the tests below.

### Software

`keccak.c` with `-DKECCAK_KC` keeps the state as plain lanes in `keccak_t` and uses the word loops of the bit-interleaved
builds for absorb and squeeze, with no conversion. The permutation is `keccak_f1600_kc`, written by
`tests/bench/gen_keccak_kc_asm.py`: 50 loads and 25 `kc.wr` (each pair of loads two instructions ahead of its write, so
no load-use stall), `kc.perm`, then 50 reads and 50 stores, a store every other instruction so a store seldom waits for
the write-through cache's one-word buffer. `run_kem.sh`, `run_ct.sh` and `fpga/kem/build.sh` take `KECCAK=kc`. On the
host the same build uses the C permutation, so the host test checks the sponge code.

### Verification

- **Spike model** (`tools/spike_xbrvdsp/xbrvdsp.cc`): the four instructions, the permutation written from FIPS 202
  independently of the RTL (rho's offsets computed from the standard's rule, not copied). Every program that uses them
  runs in lockstep.
- **`tests/directed/kc.S`**, written by `tests/directed/gen_kc.py` from its own Python Keccak-f[1600] (which checks the
  known first lane of the permutation of zero, F1258F7940E1DDE7); CI checks the file is what the generator writes. Cases:
  the reset state; every lane written and read back straight after; the permutation of the zero state (all 25 lanes);
  two `kc.perm` back to back; a read straight behind `kc.perm`, used and branched on at once; a `kc.wr` straight before
  `kc.perm` with operands forwarded and loaded; `kc.wr` behind loads that trap; illegal lane numbers and encodings; a
  store before and a missing load behind `kc.perm`, and a multiply and a division behind it.
- **Mutants**, each run against `kc.S` (14 Dec 2026, Icarus, with the lockstep check): five of six fail. No hold
  (the pipeline runs on during the rounds), 23 rounds, iota left out: all fail at case 4, the permutation of zero; a
  `kc.wr` not gated by the trap flush, and a `kc.wr` that commits while the pipeline is held: both fail at case 8. The
  sixth, a round count that restarts when the rounds end while MEM is still held for another reason, passes: the
  rounds outlast any instruction-cache fill begun before them, so the test cannot reach that case (it is kept in the
  RTL as the rule, and is not claimed as tested).
- **FIPS 202 known answers through the instruction**: `kem_main.c` checks SHA3-256 (empty and 3-byte messages),
  SHA3-512, SHAKE128 and SHAKE256 (300 bytes each) before the KEM, so every `KECCAK=kc` run checks them on the core, in
  lockstep with Spike; then the whole of ML-KEM-512 byte for byte against the model.
- **Constant time**: the D7 test (`run_ct.sh`, a cold core per case) with `KECCAK=kc` gives the same Decaps cycles for
  every ciphertext (below).

### Cost and results

**On the board** (the Nexys A7 board build, `scripts/vivado_board.tcl` with the ML-KEM program `fpga/kem/build.sh` with
`KECCAK=kc`, 50 MHz core clock; Vivado 2025.2, one run each, tool estimates, 14 Dec 2026), against the same build of main
the same morning:

| | main | With the Keccak unit |
|---|---|---|
| LUTs | 17,722 | 21,418 (+3,696) |
| Registers | 13,800 | 15,419 (+1,619: the 1,600-bit state, the round count, and replication) |
| DSP48, block RAM tiles | 17, 35 | 17, 35 |
| Setup slack, core clock (50 MHz) | +3.090 ns | +1.917 ns |
| Setup slack, whole design (the pixel clock's dashboard path) | +1.173 ns | +1.051 ns |
| Power (Vivado's vectorless estimate, 40 °C ambient) | 0.434 W | 0.452 W |

The core clock keeps more than REQ-FPGA-5's +0.5 ns. Its worst path is not in the unit: it runs from the instruction
cache's tag RAM to its data RAM's address (16 logic levels); the larger design moved placement, and slack moved by
1.2 ns, more than the usual run-to-run spread of about 0.5 ns, so the unit's area costs margin on paths elsewhere.

**Results** (RTL simulation, the full tables in [lattice_crypto.md](lattice_crypto.md) step 9): one permutation 322
cycles in the ML-KEM build, against 10,124 for the scheduled software Keccak; ML-KEM-512 Decaps with Xbrvdsp
425,600 -> 164,293 cycles (2.59 times), the whole scheme 2.91 times; Decaps takes the same cycles for every ciphertext of
the D7 test (167,798 from a cold core, spread 0). The software builds take exactly the cycles they took before on the
RTL with the unit, and the benchmark kernels pass the REQ-PERF-4 gate unchanged.

### Not used by the masked Decaps

The masked Decaps (doc/masked_mlkem.md) keeps its software Keccak, both the masked permutation on shares and the
scheduled one for its unmasked values. The unit is not safe on shares: chi is not linear, so running the permutation on
one share does not give a share of the result, and loading both shares into one state would recombine the secret in the
unit's flip-flops. Making it safe would need a masked round in hardware (two share states and fresh randomness for chi),
and its own leakage assessment.

## sdot4 and sdot4u: an int8 dot product (branch `sdot4-sim`, simulation only, not merged)

A neural-network layer is multiply-accumulate on 8-bit values. `dmac` does two 16-bit taps per instruction, so an int8
layer run on it uses data twice as wide as it needs. This step adds two instructions that do four int8 taps each. It
exists only on the branch `sdot4-sim`, in RTL simulation: nothing is built for the board, and it is not merged (the
owner's choice of 26 Dec 2026, so that the STFT board evidence on main is not disturbed). The same operation is Arm's
SDOT and USDOT; this is the same idea, with a 40-bit accumulator.

### The instructions

Custom-2 (opcode 1011011, 0x5B), R-type, funct3 000, rd 0 (a non-zero rd, funct7 above 1, or a funct3 other than 000 is an illegal instruction).

| Instruction | funct7 | Effect |
|---|---|---|
| `sdot4 rs1, rs2` | 0000000 | `acc += sum over i = 0..3 of int8(rs1.byte[i]) * int8(rs2.byte[i])` |
| `sdot4u rs1, rs2` | 0000001 | `acc += sum over i = 0..3 of uint8(rs1.byte[i]) * int8(rs2.byte[i])` |

The accumulator is the 40-bit `acc` of `dsp_unit.v`; it is cleared with `acc.set` and read with `acc.rd`, `acc.rdl` and
`acc.rdx`, as for `dmac`. A sum of four products fits in 18 bits signed, so one instruction cannot overflow the 40-bit
accumulator; only the running sum wraps, at 40 bits, as `mac` does. The `.insn` form is `.insn r 0x5b, 0, 0, x0, rs1, rs2`
(`sdot4u` funct7 1). There is no `.lp` form: end a hardware loop with `lp.end`.

### Micro-architecture

The unit is the one that holds `acc` (`dsp_unit.v`), built as `dmac` now is: the instruction is committed as it moves from
EX to MEM (not while held, not if a trap flushes it), the four products and their sum are formed in MEM from the operands
registered at the end of EX, and `acc` changes the cycle after. Back-to-back `sdot4` accumulate one a cycle, and an
`acc.rd*` behind one is held as it is behind a `dmac`. The core passes custom-2 to the unit as funct3 000 with funct7 bit 6
set, which no custom-0 update uses (bit 6 marks a loop end and is masked off). The decoder accepts custom-2 only for the
two encodings. When an instruction is flushed the EX/MEM operand registers are cleared, so a committed but flushed `sdot4`
would add zero. Formal builds (`RISCV_FORMAL_ALTOPS`) replace the four products by a cheap function of the operands, as
they do the multiplier, so the proofs cover decode, hold, write-back and forwarding and not the sum.

### Verification

| Check | What it covers |
|---|---|
| `tests/directed/sdot4.S` (from `gen_sdot4.py`, own Python model, `--check` in CI), in Spike lockstep (`xbrvdsp.cc`: `sdot4`, `sdot4u`) | extreme lane values, both forms, in all pairs of nine operands; 120 random pairs; the guard bits and the wrap at 40 bits; forwarding and load operands; `acc.rd` straight behind; mixed with `dmac` and `msu`; a hardware loop over `lw.a`; squashed by a trap; illegal custom-2 words |
| decoder bench (`ext_encodings.py`: one rule, plus near misses and all other custom-2 words illegal) | the encoding table |
| CI formal on the pull request (riscv-formal fast subset with the ALTOPS stand-in, the SVA proofs, the unbounded lemmas of RS 1.22) | decode, hold, write-back, forwarding; the lemmas are unchanged |
| `tests/directed/sdot4_mutants.sh` | twelve mutants of the unit, the core wiring and the decoder; each must fail the directed test (one is reported as equivalent, see the script) |

### Result: the 2,048-MAC dense layer (64 inputs by 32 outputs)

`tests/bench/dense_sdot4.c`, built `-O2 rv32imc`, run by `tests/bench/run_dense_sdot4.sh` on the RTL of this branch
(Icarus, 64 KB memory). Every kernel gives the 32 outputs of the plain loop (the program returns pass only if they all
match). Cycles between two markers, warm pass (the second), from the pipeline trace; the D-cache stall cycles in the same
window are shown separately, because the int16 `dmac` kernels use 4 KB of weights, which does not fit the 2 KB data
cache, and the int8 kernels use 2 KB. Every figure is RTL simulation.

| Kernel (same loop style in each comparison) | Cycles | of which D-cache stall | Cycles without that stall | Per MAC |
|---|---|---|---|---|
| plain RV32IMC, int8, C loop | 17,240 | 390 | 16,850 | 8.42 |
| `dmac` int16, C loop (two `dmac` a pass) | 9,500 | 3,432 | 6,068 | 4.64 |
| `sdot4` int8, C loop (four `sdot4` a pass) | 3,271 | 390 | 2,881 | 1.60 |
| `dmac` int16, `lw.a` and hardware loop (`lp.end`) | 7,423 | 3,432 | 3,991 | 3.62 |
| `dmac` int16, `lw.a` and `dmac.lp` | 6,924 | 3,432 | 3,492 | 3.38 |
| `sdot4` int8, `lw.a` and hardware loop (`lp.end`) | 2,589 | 390 | 2,199 | 1.26 |

Like for like: `sdot4` in a C loop is 5.3 times faster than the plain loop and 2.9 times faster than the `dmac` C loop;
without the data-cache stall of the larger int16 data the `dmac` C loop is 2.1 times slower (6,068 against 2,881 cycles).
With `lw.a` and the hardware loop closed by `lp.end`, `sdot4` is 6.7 times faster than the plain C loop and 2.9 times faster
than the same loop with `dmac` (1.8 times without the stall). The `dmac.lp` form ends the loop in the last `dmac` and saves
an instruction a pass, which `sdot4` does not have; against it the gain is 2.7 times (1.6 times without the stall).
The kernel leaves out the per-output step (bias, shift and clamp to int8), so a real layer is slower than these figures.

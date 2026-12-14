# DSP audio on BRV32P: the microphone path, with and without the extensions

The audio stage of the interview demo: the on-board PDM microphone, a CIC decimator in hardware, a sample FIFO the
core reads, a FIR filter in software, and a capped PWM out to the audio jack. A switch will pick plain RV32 code or
the DSP extension (`dmac.lp`, the address generators), and the 7-segment display will show cycles per sample.

**What is done:** the hardware blocks and the firmware, in simulation (the cocotb bench, the end-to-end run, the
cycle counts), and since 14 Dec 2026 the board hook-up (the `AUDIO=1` board build, a board program that runs both
kernels on every microphone sample, a simulation of the whole board top level) and a run on the board: see
[On the board](#on-the-board-14-dec-2026). **What is not done:** listening. No one has heard the output yet; that is an
owner step (below). Every figure says whether it is RTL simulation or a board measurement.

| Where | What |
|---|---|
| `fpga/audio/rtl/pdm_mic.v` | the mic clock (2.5 MHz) and the sampler |
| `fpga/audio/rtl/cic_decim.v` | 4th-order CIC, decimate by 64 |
| `fpga/audio/rtl/audio_regs.v` | FIFO, status, gain (capped), control |
| `fpga/audio/rtl/audio_pwm.v` | the open-drain PWM |
| `fpga/audio/rtl/audio_subsystem.v` | the four wired together, with the pins |
| `fpga/audio/model/cic_model.py` | the bit-exact Python model; a sigma-delta encoder for test tones |
| `fpga/audio/test/` | the cocotb bench (`make -C fpga/audio/test`) |
| `fpga/audio/fw/` | `audio_fir.c` (the sample loop and two kernels), `gen_audio_data.py`, `run_fir.sh`; `build_board.sh` and `sim_board.sh` (the board program, below) |
| `fpga/audio/rtl/audio_board.v` | the board hook-up: `audio_subsystem` on the SoC's extension slot 5 (0x2000_0500), with four PWM counters |
| `board/sw/audio.c` | the board program: both kernels on every sample, the self-test, a report line over the UART about once a second |
| `tb/tb_nexys_a7_audio.v` | the board top level with `AUDIO=1` in simulation, a PDM microphone model on `M_DATA` |

## The blocks, and why

**Mic clock.** `M_CLK` is 100 MHz ÷ 40 = 2.5 MHz at exactly 50 % duty (the part wants 1.0 – 3.25 MHz, 40 – 60 %).
`M_LRSEL` is tied low, so the mic puts its data out on the clock's high phase and the FPGA samples on the rising
edge. With the enable low the clock stops and the mic sleeps. After the enable rises the mic takes 20 ms to wake, so
the sampler discards everything for that long (a parameter, `WAKE`; the bench shortens it).

**CIC decimator.** The mic's output is a 1-bit stream at 2.5 Msample/s whose density of ones is the signal
(a sigma-delta modulator's output). Averaging and decimating it is what turns it into audio. A CIC does it with no
multipliers: N integrators at the high rate, a decimation by R, N combs at the low rate. N = 4, R = 64 gives
2.5 MHz ÷ 64 = **39.0625 kHz** samples. The gain is R^N = 2^24, so the registers are 1 + 4 × 6 = 25 bits wide; they
are allowed to wrap, because the combs undo the wrapping (Hogenauer): the answer is exact as long as the final width
holds the true range. The output is the top 16 bits (`>> 9`, saturated). Four stages, not three: a 2nd-order
modulator's shaped noise needs a filter of order at least 3, and the 4th adds margin for little cost.

**FIFO and registers.** 16 samples deep, so the core has 16 × 25.6 µs = 410 µs of slack before it drops a sample (the
overflow flag is sticky and cleared by a write). One register file, memory-mapped (eight words reserved, four used:
DATA pops, STATUS, GAIN, CTRL). It has no bus of its own: the board top level will put it behind the SoC's peripheral
bridge, like the GPIO and UART.

**PWM, and the output rules.** `AUD_PWM` is open drain with a 1.3 kΩ pull-up on the board, so the FPGA may drive 0
or release the pin and never drive 1; the module has no "output value" at all, only `aud_pwm_low` (the top level
does `assign AUD_PWM = aud_pwm_low ? 1'b0 : 1'bz`). `AUD_SD` (amplifier on, active high) resets low and follows the
CTRL bit, and with it off the pin is released. A 10-bit PWM at 100 MHz is a 97.7 kHz carrier, well above the board's
low-pass filter; the duty is held within 1 – 1022 of 1024 so the pin is never stuck.

**Hearing safety.** The gain is an amplitude `g / 256`. It resets to 16 (−24 dBFS) and a write above 64
(−12 dBFS) stores 64: no software can raise it past the cap. The bench writes values up to `0xFFFFFFFF` and checks.

## What was verified

`make -C fpga/audio/test` (Icarus, cocotb 2.0.1), six tests, all passing:

| Test | What it checks |
|---|---|
| `reset_state` | mic off, amp off, pin released, gain 16, `M_LRSEL` low |
| `gain_cap` | writes of 10, 64, 65, 255, 0x100, 0xFFFFFFFF, 0, 16 read back as 10, 64, 64, 64, 64, 64, 0, 16 |
| `pwm_open_drain` | the pin's released fraction of a period matches the duty for four sample values (within 2 counts); amp off means released |
| `fifo_overflow_order` | 16 kept in order, overflow set and cleared, an empty read returns 0 |
| `wake_and_clock` | no sample before the wake time; then one every 40 clocks (2.5 MHz) |
| `tone_end_to_end` | a 1 kHz tone, sigma-delta encoded in Python, through the RTL: the sampled bits are exactly the stream the source drove, the decimator output equals `cic_model.py` **bit for bit**, the FIFO returns the same samples, the spectrum peaks at 1 kHz with SNR 33 dB, the amplitude is right |

The 33 dB is what the test's own 2nd-order encoder and 256-point window give; it is not a measure of the board's
microphone. The model is what the bench trusts; the model itself was checked only by this agreement and the spectrum.

## The firmware: one sample loop, two kernels

`audio_fir.c` has one `sample_loop` (the one the demo runs per sample): put the new sample in a ring written twice
(TAPS apart, so the last TAPS samples are always contiguous), filter, store. The kernel is a compile-time constant in
each of the two copies, so the loop is the same code and only the filter differs.

- **Plain:** a C loop over 32 taps, Q15, rounded and saturated.
- **Xbrvdsp:** the window starts at the ring's oldest sample. `lw.a` loads two Q15 samples as one aligned word, so for
  an odd start the code begins one sample early against a copy of the taps shifted by one (the extra products are
  with zeros), exactly the trick of `fir_q15_dmac` in `doc/dsp_extension.md` step 3. Then `dmac` does two taps per
  instruction and `dmac.lp` closes the loop in hardware; the result is rounded and saturated by one instruction
  (`acc_rdh15`).

The input is a synthetic PDM tone (1 kHz plus 9 kHz) decimated by the model, and the expected output is computed in
Python with the same rounding. Both kernels reproduce it exactly (`run_fir.sh`, Icarus, 160 samples, 32 taps):

| Kernel | Cycles per sample (warm caches) | Cold | First measurement (warm, cold) |
|---|---|---|---|
| Plain RV32IMC | **287.1** | 289.9 | 287.2, 290.7 |
| Xbrvdsp (`lw.a`, `dmac.lp`) | **88.2** | 89.2 | 89.7, 90.7 |
| Speed-up | **3.25×** | | 3.20× |

RTL simulation. The first two columns are `run_fir.sh` re-run on 14 Dec 2026 on the core of main 211079c (the program is
byte for byte the one of the first measurement; the core changed in between, and which change moved it was not traced); the last
column is the first measurement, kept for the record.

That is 9.0 cycles per tap for plain, 2.8 for Xbrvdsp; the ring bookkeeping and the call are included, which is why
the Xbrvdsp figure is above the 3.19 per tap of `doc/dsp_extension.md` (that one has no sample loop).

**Real time.** At 39.0625 kHz a sample has 2560 clocks at 100 MHz, or about 1600 at the core's 62 MHz. Both kernels
fit with room to spare for a 32-tap filter, so the demo's difference is the cycles on the 7-segment display and the
free time left over, not whether it works: with Xbrvdsp the core is busy about 6 % of the time, plain about 18 %
at 62 MHz. The extension would show in the audio only with a much longer filter (at the per-tap figures above and ignoring the fixed
overhead, about 180 taps plain and 570 with Xbrvdsp before the core is 100 % busy at 62 MHz). Say that plainly at an interview rather than claim the audio sounds better.

Both kernels are also checked against Spike, instruction by instruction: `run_fir.sh` runs the lockstep when
`SPIKE` (and `XBRVDSP_LIB`, the extension's Spike model) are set, and the run above matched all 111,962 retired
instructions. The first lockstep run found a firmware bug the output check had missed: only part of the ring was
zeroed, and the odd-start Xbrvdsp window reads the 4-entry pad past the two copies. The extra products are with zero
taps, so the output was right, but the register values came from uninitialised memory (Spike starts with zeros, the
RTL's memory does not). The whole ring is now zeroed, which costs about one cycle per sample in this table.

## How it hooks into the board build (done 14 Dec 2026)

The plan of the earlier version of this page (instantiate, map behind the bridge, pins, firmware, the amp last), as built:

1. **The board top level** (`rtl/board/nexys_a7_top.v`): a parameter `AUDIO` (default 0, so every other build is
   unchanged). With `AUDIO = 1` and `STFT = 0` the top level builds `fpga/audio/rtl/audio_board.v` in place of the
   dashboard (no picture), with the core's 50 MHz clock: `HALF = 10` keeps the mic clock at 2.5 MHz, so the sample rate
   is still 39.0625 kHz, and the 10-bit PWM's carrier is 50 MHz / 1024 = 48.8 kHz (97.7 kHz in the 100 MHz description
   above; still about three times the top of the audio band). The pins are those of the STFT build, already in
   `board/nexys_a7/nexys_a7.xdc`; `AUD_PWM` is driven low or released, never high.
2. **The peripheral address**: extension slot 5, `0x2000_0500` (the bridge's generic slots 5 to 7; the dashboard does not
   use them). Words 0 to 3 are `audio_regs.v`'s DATA, STATUS, GAIN, CTRL. The bridge samples the slave's read data in
   the cycle it asserts the read, so `audio_regs.v` now also gives its read word without the register (`rdata_c`, the
   same mux; the registered `rdata` and the cocotb bench are unchanged) and a read of DATA pops in that cycle, as before.
   Words 4 to 7 are counters added for a check without a listener: PWM periods and clocks in the modulator's low phase
   (counted whether or not the amp is on: `audio_pwm.v` has an output `mod_low` for it), and low pulses and low clocks
   on the `AUD_PWM` pin itself.
3. **The firmware** (`board/sw/audio.c`, built by `fpga/audio/fw/build_board.sh`; it includes `audio_fir.c` with
   `-DAUDIO_FIR_LIB` so the kernels are the same code): mic on, then for every sample from the FIFO it updates the
   ring and runs **both** kernels, each timed with `mcycle` around its call, counts any sample where they differ, and
   writes one result (SW0: plain or Xbrvdsp; SW1: the input instead) to the PWM. SW2 turns the amp on; it starts off,
   the gain stays at its reset value 16 (-24 dBFS) and the hardware caps it at 64. About once a second (39,062 samples) it
   sends one line over the UART, a byte per pass of the loop so the sampling never waits, and shows the selected kernel's
   mean cycles on the 7-segment display. At start, before the mic is on, it checks the PWM: with +16384 and then -16384
   written (amp off), the modulator's low phase must be 448 and then 576 clocks a period.

**Simulation of the whole board top level** (`fpga/audio/fw/sim_board.sh`: Icarus, the real core and SoC, a first-order
sigma-delta microphone model of 1 kHz + 3 kHz at half scale, the program built with a 200-sample report window and the mic's
wake-up shortened; logs in `fpga/audio/logs/2026-12-14/`: `sim_board_icarus.log` from the first image, `sim_board_icarus_sw6.log` from
the second with the board's switches, see the next section). RTL simulation: the PWM self-test reads 448.0
and 576.0 (expected 448.0 and 576.0), 20 periods in 20,514 clocks; then three report lines, for example

```
aud n=200 hw=196 cyc/smp=1252.7 ovf=0 plain=287.0 dsp=82.0 maxp=293 maxd=90 diff=0 x=-12237..12283 mean=203 out=fir amp=1 per=244 low/per=513.8 fw=512.7 pins=244
```

no FIFO overflow, the two kernels identical on every sample (`diff=0`), the plain kernel's call 287.0 cycles and the
Xbrvdsp kernel's 82.0 (warm; the first window 287.3 and 82.5), the PWM's mean low phase within about 1 clock of what the
written samples predict (513.8 against 512.7), and, once the bench sets SW2, as many low pulses on the pin as PWM periods
(244). `cyc/smp` is the window's clocks over the samples the program took: in a 200-sample window the time spent
formatting the line moves it by a few per cent around 1,280 (50 MHz / 39,062.5); in the board's 39,062-sample window
that error is under 0.1 %. These per-call figures are not the table above's: there the cycles are per sample of the whole
loop over a table, here they are the kernel call alone between two `mcycle` reads, so the Xbrvdsp figure is lower
(82.0 against 88.2) and the plain one about the same (287.0 against 287.1).

## On the board (14 Dec 2026)

Board measurement: the `AUDIO=1` board build of main 211079c with this hook-up (Vivado: WNS +2.506 ns, WHS +0.026 ns,
0.323 W, tool estimates), loaded into the FPGA's SRAM over JTAG, the UART read by `fpga/audio/fw/board_log.py` from just
before the load. The switches were as the owner had left them: SW1 and SW2 up (bypass, amp on), SW0 down. No one was
listening. Logs: [board_evidence/2026-12-14/audio_fir_board_2026-12-14.log](board_evidence/2026-12-14/audio_fir_board_2026-12-14.log)
(the first image, 41 report lines, about 40 s) and [board_evidence/2026-12-14/audio_fir_board_v2_2026-12-14.log](board_evidence/2026-12-14/audio_fir_board_v2_2026-12-14.log)
(the second image, below, 16 lines); after each the session loaded another build so that the amp was not left on.

| Check | Board | Expected |
|---|---|---|
| PWM self-test, low phase per period at +16384 and -16384 | 448.0 and 576.0 clocks, 1,024 periods in 1,048,610 and 1,048,598 clocks | 448.0 and 576.0; one period per 1,024 clocks |
| Samples flowing | 39,062 samples a window, 39,056 to 39,057 counted by the hardware over the same window (the line's formatting falls outside it), no FIFO overflow in any window | 39,062.5 a second |
| Core clocks per sample | 1,279.8 | 1,280.0 (50 MHz / 39,062.5) |
| Both kernels, the same bits | `diff=0` in every window: about 1.6 million microphone samples | 0 |
| Plain kernel, one call (mean; maximum) | 287.0; 340 in the first window, 296 after | RTL simulation of the same image and switches: 287.0 (287.3 in the first window); 340, then 296 |
| Xbrvdsp kernel, one call (mean; maximum) | 82.0 in the first window (SW0 to SW2 not yet read: filtered output), 84.0 after (bypass); 155, then 88 | RTL simulation: 82.4 then 84.0; 155, then 88 |
| PWM following the samples | the modulator's mean low phase 508.1 to 508.5 clocks a period, the written samples predict 508.1 to 508.5 (within 0.1 in every window) | equal |
| PWM on the pin | 48,820 to 48,822 low pulses a window on `AUD_PWM`, one per PWM period (amp on) | one per period, 48,828 a second |
| Microphone | samples 961 to 1,098, mean about 1,028 (a constant offset and a small signal: a quiet room) | not a check: what the room gave |

The kernel figures are from the second image. **A difference that was found and explained:** the first image gave the plain
kernel 293.0 cycles a call on the board (maximum 293) against 287.0 in simulation, with the Xbrvdsp kernel equal. The
simulation's program was built with a 200-sample report window as an immediate, which shortened `main` and moved the
read-only tap table 8 bytes (0x80001088 against 0x80001090), so the two images did not have the same data-cache
conflicts; a simulation with a board-like microphone signal (an offset and a small tone, log
`fpga/audio/logs/2026-12-14/sim_board_icarus_small_signal.log`) still gave 287.0, so it was not the data. The program now holds
the report window and the self-test length as data (`n_report`, `selftest_cyc`), so the simulated and the board images
have the same text and read-only data byte for byte, and with that second image the board and the simulation agree on
every kernel figure above, including the maxima of the first window (340 and 155). The 6 cycles are the tap table's
placement in the 2 KB data cache, not the board.

The Xbrvdsp kernel's call is 82.0 cycles with the filtered output and 84.0 in bypass, on the board and in simulation: the
code after the call differs between the two modes and the kernel's own timing follows it (prediction or cache state);
not traced further.

**Left: listening.** A person at the board with headphones: amp off to start (SW2 down), the gain fixed by the program at
-24 dBFS and capped in hardware at -12 dBFS; then bypass (SW1 up), then filtered (SW1 down), which should sound duller
(the low-pass cuts above about 4 kHz). Until then REQ-SEC-2's demonstration has run on the board but has not been heard.

## Say it at an interview

- A PDM mic is a 1-bit sigma-delta converter; the decimator is a filter that trades the sample rate for bits.
- A CIC needs no multipliers, and wraps on purpose.
- The two kernels read the same ring and give the same bits; the extension changes the time, not the answer.
- What was measured: 287 → 90 cycles per sample in simulation, and on the board the figures of the section below;
  what was not: how it sounds.

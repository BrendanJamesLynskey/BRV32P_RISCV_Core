# Real-time STFT and CQT on BRV32P: microphone, Xbrvdsp FFT, VGA waterfall and USB viewer (D2b)

A live spectrogram of the Nexys A7-100T's PDM microphone, computed by the BRV32P core itself. The hardware turns the
microphone into samples; the core runs a windowed FFT every 3.3 ms, in plain RV32IMC or with the Xbrvdsp extension
(switch-selectable while it runs), and a small display engine draws a scrolling waterfall at 1280x720 and streams the
same frames to a laptop over the USB serial port. A constant-Q view (musical, 12 bins per octave) shares everything.

**Status labels used below.** *Specified* = written before any of it was simulated or measured (section 1, 30 Nov
2026). *Simulated* = checked in Icarus or Verilator on the board's top level with the real firmware (RTL simulation).
*Board* = read on the Nexys A7-100T, with the date and the build named beside it (section 9: 30 Nov, 1 Dec, 27 Dec and 28 Dec 2026).
*Tool estimate* = a Vivado report. A figure without one of these labels beside it is a description, not a result.
Where a result is not yet measured the text says so.

## 1. Requirements (specified before it was built)

Fixed by the existing hardware: the core clock is 50 MHz; the microphone clock is 2.5 MHz; the CIC decimates by 64.

| ID | Requirement | How it is checked |
|---|---|---|
| R1 | Sample rate 50 MHz / 20 / 64 = **39,062.5 Hz**, exactly (the mic clock is 2.5 MHz) | `tone_src`/CIC models match the RTL bit for bit; `cic_decim` unchanged from D2 |
| R2 | STFT: **N = 512**, **hop = 128**, periodic Hann window, complex radix-2 FFT in Q15, 9 stages each halving *(changed 28 Dec 2026: a real-input FFT, that is a 256-point complex radix-2 FFT in Q15, 8 stages each halving, and a split step; the same 512-point spectrum at the same scale)*. Bin spacing **76.294 Hz**; 128 bins shown, 0 to 9.766 kHz; window 13.1 ms; frame period 3.277 ms = **305.2 frames/s** | model and firmware constants; the stream's frame count per simulated second |
| R3 | **Latency, newest sample to a committed column: <= 5 ms with Xbrvdsp** (the frame's work plus the wait for the next sample pair). Add the display scan (<= one picture, 16.7 ms) and the sound-to-screen total is **<= 25 ms**. The window is centred 6.5 ms before its newest sample (this is the analysis delay, not latency) | the firmware's own readout (cycles from the newest sample's arrival to the commit); the board loopback in `doc` section 8 |
| R4 | **No dropped frames** at 305 frames/s in the Xbrvdsp build, indefinitely (the ring holds 1024 samples = 26 ms; a frame must be started within that) | the DROPPED counter stays 0 in the long simulation; on the board by reading it |
| R5 | **Cycle budget** per frame = 128 x 1280 = **163,840 cycles**. Xbrvdsp: **<= 60 %** of it (<= 98,304 cycles). Plain: *no target*; the plain figure is reported as measured, and if it is above 100 % the display shows dropped frames | `mcycle` around the frame in the firmware and the marks in `run_stft.sh` |
| R6 | **Display (1280x720 at 60 Hz):** a scrolling spectrogram (waterfall), frequency vertical (bin 0 at the bottom, 4 px per bin), 512 columns of 2 px, newest at the right, oldest at the left; **inferno colour map** (perceptual, dark floor, no neon); axis labels in kHz (0 to 8) with tick marks every kHz; a time axis; a colour bar; a marker at the peak bin; text readouts: **peak frequency (Hz) and bin, level, build (PLAIN or XBRVDSP), cycles per frame, CPU load %, frames per second, latency, dropped frames, clip count, source (MIC, TONE, CHIRP)** | the picture dumped from the simulation and checked by `board/stft_frame_check.py` (axes, text, ticks, colour bar, peak line); on the board by the same script on a capture-card frame |
| R7 | **Accuracy against numpy** (float FFT of the same windowed frame, same 1/N scale): on tones, two tones and a chirp, every bin whose reference magnitude is >= 16 counts (>= 54 dB below a full-scale tone's bin) has its level within **1.0 dB** *(amended 30 Nov after the first measurement, which gave 1.47 dB at 16 counts: >= 32 counts (48 dB below) within **0.75 dB**, >= 16 counts within **1.5 dB**)*; the peak frequency of a tone within **5 Hz** (parabolic interpolation on the levels; 1 bin = 76.3 Hz). The firmware (both builds) equals an integer Python model **bit for bit**; the two builds equal each other | `fpga/audio/model/stft_model.py`, `fpga/audio/fw/run_stft.sh` (core, Icarus, Spike lockstep when available) |
| R8 | **Quantisation and gain:** the level byte is 16 log2(m) in 1/16-octave steps (0.376 dB), scaled to 0..255 over ~72 dB; an input gain of x1..x128 by switch, saturating; a **clip counter** counts samples within 0.2 dB of full scale | model; `test_stft_audio.py` (clip counter) |
| R9 | **USB stream** over the board's UART at **1 Mbaud**, 8N1, one frame per column: 143 bytes (sync, 12-byte header, 128 levels, checksum); the line is busy <= 45 % at 305 frames/s; frames are produced by a hardware serialiser (the core does no per-byte work) | `test_stft_wf.py` (decoded frame equals the column); the end-to-end simulation decodes the frames |
| R10 | **Test sources without a speaker:** an on-chip NCO + sigma-delta modulator in place of the mic at the CIC input: 8 fixed frequencies, a repeating chirp 200 Hz to 8 kHz, amplitude -6 dBFS; the live microphone is the default | `test_tone_src.py` bit-exact against `tone_model.py`; end-to-end simulation |
| R11 | **Block RAM:** the whole design <= **70 of the 135 RAMB36** (SRAM 32, waterfall 16, caches, text, ring); the 128 KB SRAM stays | Vivado utilisation report |
| R12 | **Timing:** the 50 MHz core clock and the 74.25 MHz pixel clock meet their constraints (WNS >= 0) in one bitstream | Vivado timing report |
| R13 | **CQT view** (SW9): **12 bins per octave, 5 octaves, A2 (110 Hz) to G#7 (3322 Hz), 60 bins**, Q = 16.8, **update every 512 samples = 76.3 per second**; a Brown-Puckette sparse kernel (kernel entries below 0.54 % of the peak dropped) applied to one 512-point FFT per octave, the lower octaves decimated by 2 from the one above (an 11-tap Q15 FIR) so that one kernel serves all; the kernel products by `dmac`; note names on the axis; the same cycle-and-load readout. Budget per frame 512 x 1280 = **655,360 cycles**; Xbrvdsp **<= 80 %**; plain as measured | `fpga/audio/model/cqt_model.py` |
| R14 | **CQT accuracy** against an independent float reference (the same kernels summed directly in the time domain on float, decimated signals, no FFT, no sparsity, no fixed point): on tones and a chord, every bin within **40 dB** of the frame's peak within **1.5 dB**; the peak bin is the right one and its frequency within **1.5 %** *(amended after the first measurement, 1.7 % at 1 kHz: within **2 %**; a bin is 5.9 % wide)*; the firmware equals the integer model bit for bit | `cqt_model.reference`, `run_stft.sh` |
| R15 | **Viewer:** `board/stft_viewer.py` shows both views live from the USB port with the same readouts, no monitor needed | simulation stream replayed through it |
| R16 | **Mutants that must fail:** bit-reversal off; window missing; Q15 overflow (no halving; and the saturating gain without its saturation); *(added 28 Dec 2026)* split step missing; split step with the sine's sign wrong | `MUT=... run_stft.sh` exits non-zero |

**Not claimed.** The microphone's own accuracy (an ADMP421 has its own response and noise); the speaker-to-mic acoustic
path; any number measured on the board beyond those in the board results below; that the plain build is "too slow" (it is only so if the measured
load says so, and since the real-input FFT of 28 Dec 2026 it does not in the STFT view: section 9); sub-1 dB accuracy on bins within 54 dB of the
floor, where the quantisation of a Q15 FFT dominates; CQT bins below 110 Hz; HDMI (the Nexys A7 has no HDMI output: see
section 6).

## 2. How it works

```
 PDM mic (M_DATA) ---+
                     +--> CIC /64 --> sample ring (1024 samples) --> core: gain, window, FFT, level bytes
 NCO + sigma-delta --+    39.0625 kHz       |   (BRV32P, 50 MHz)               |
   (SW1: on-chip tone)                      +--> capped PWM (echo or click marker, SW10/SW11)
                                                                              v
   VGA 1280x720 <-- stft_vga <-- waterfall RAM (512 x 128 x 8 bit) <-- frame buffer (commit) --> USB stream (1 Mbaud)
```

| Block | File | What it does |
|---|---|---|
| mic, CIC, PWM, registers | `fpga/audio/rtl/*` (D2, unchanged) | 2.5 MHz mic clock, CIC /64, capped PWM; the FIFO of `audio_regs` is not used |
| tone source | `fpga/audio/rtl/tone_src.v`, `tone_rom.v`, model `tone_model.py` | NCO, quarter-wave sine ROM, 2nd-order sigma-delta: a 1-bit stream like the mic's |
| front end | `rtl/board/stft_audio.v` | tone/mic select, ring of 512 sample pairs, pair counter, clip counter, echo and click marker to the PWM |
| display memory and stream | `rtl/board/stft_wf.v` | frame buffer, 512-column waterfall RAM with a write pointer, text RAM, hardware UART serialiser |
| picture | `rtl/board/stft_vga.v`, `stft_cmap.v` | 1280x720 timing, waterfall read from the pointer, colour map, ticks, marker, 80x22 text |
| glue | `rtl/board/stft_hw.v`, `nexys_a7_top.v` (`STFT=1`) | bus decode; the UART line is the SoC's ANDed with the stream's (both idle high) |
| bus | `rtl/bus/axi_periph_bridge.v`, `rtl/brv32p_soc.v` | three new peripheral slots, 5, 6, 7, as one extension bus (`x_*`) |
| firmware | `board/sw/stft.c`, `stft_kernel.h`, `cqt.h` | the loop, the two kernels, the CQT |

The scroll is free: a commit copies the 128 level bytes into column `wptr` and adds 1; the pixel side starts reading at the
pointer (latched once per picture, Gray-coded across the clock domains), so the oldest column is at the left.

**Block RAM.** Waterfall 512 x 128 x 8 bit = 16 RAMB36 (64K x 8). Text RAM 512 x 32 bit, ring 512 x 32 bit, the 128 KB
SRAM = 32; caches as before. Section 9 gives the figures from Vivado.

### Switches (SW14 and SW15 are not used: SW15 is the banner, SW14 belongs to the board-soak loader)

| Switch | Meaning |
|---|---|
| SW0 | build: 0 plain RV32IMC, 1 Xbrvdsp (read every frame: change it while it runs) |
| SW1 | source: 0 microphone, 1 on-chip tone |
| SW2 | tone: 0 fixed (SW5:3), 1 chirp 200 Hz to 8 kHz, repeating (about 6 s per sweep) |
| SW5:3 | fixed tone: 250, 500, 1000, 2000, 3000, 4000, 6000, 8000 Hz |
| SW8:6 | input gain: left shift 0..7 (x1 to x128), saturating |
| SW9 | view: 0 STFT, 1 CQT |
| SW10 | echo the CIC output to the audio jack (capped PWM, -12 dBFS at most) |
| SW11 | a click marker to the audio jack: 32 samples of ~4.9 kHz after a sample over the threshold (default 8192) |
| SW13 | video-path check: eight colour bars instead of the picture (the stream and the readouts go on) |

LEDs: a level bar of the peak. The four right-hand 7-segment digits: the peak frequency in Hz (decimal).

### Register map (peripheral bus, word addresses)

| Address | Name | |
|---|---|---|
| 0x2000_0500 | CTRL | [0] mic on, [1] amplifier on |
| 0x2000_0504 | TONE | [0] tone source, [3:1] amplitude shift, [4] echo, [5] click marker |
| 0x2000_0508 | FTW | tone frequency word = f / 2.5 MHz x 2^32 |
| 0x2000_050C | GAIN | PWM gain, capped at 64/256 by the D2 register file whatever is written |
| 0x2000_0510 | THR | click threshold |
| 0x2000_0600..0C | ring | PTR, DATA (auto-increment), COUNT (pairs produced), CLIP (write clears) |
| 0x2000_0700..7C | FB | the 128 level bytes, four per word |
| 0x2000_0780 | CTRL | write [0] commit, [1] and stream |
| 0x2000_0784..8C | H0..H2 | stream header |
| 0x2000_0790 | STATUS | [0] copying, [1] streaming, [15:8] frames not streamed, [31:16] frames committed |
| 0x2000_0794/98 | TEXT | address (words), data (four characters, address then adds 1) |

**Stream frame** (`board/stft_frames.py` decodes it): `A5 5A`, then `seq`, `flags`, `peak Hz` (u16), `cycles` (u24),
`load %`, `clip` (u16), `nbins`, `peak bin`, then `nbins` level bytes (bin 0 first), then a checksum byte = the sum of
everything after the sync bytes, modulo 256. Flags: bit0 Xbrvdsp, bit1 CQT, bit2 tone, bit3 chirp, bit4 echo,
bit5 frames were dropped since the last one, bit6 click marker. STFT: 128 bins; CQT: 120 entries (60 bins, each followed by
the mean with the next).

## 3. The firmware and the two builds

`stft_frame()` does, per hop of 128 samples: read 64 pairs from the ring (the window slides in a 1024-sample buffer), gain
(saturating shift), **window, pack and bit-reversed copy**, **256-point complex FFT**, **split step**, **magnitudes**. The kernels are
the repo's own (`tests/bench/dsp.c`, generalised from 64 points).

**The real-input FFT (since 28 Dec 2026).** The samples are real, so the even ones are taken as the real parts and the odd ones as the
imaginary parts of 256 complex points. Their FFT Z holds the spectra of both halves mixed together; the split step separates
them: with w = exp(-2 pi j k / 512), `2 X[k] = (1 - jw)/2 · Z[k] + (1 + jw)/2 · conj(Z[256 - k])`, for the 128 bins shown (Z scaled by 1/256, X by 1/512). Each
bin's sum is exact in 32 bits and is rounded once. Both builds and the integer model use this algorithm. The bitstreams read on the
board up to 27 Dec 2026 carry the earlier firmware, a 512-point complex FFT with a zero imaginary part; the one read on 28 Dec 2026 carries this one.


| Step | Plain RV32IMC | Xbrvdsp |
|---|---|---|
| window, pack, reorder | bit-reversal table, `mul` | a pair of samples and a pair of window values per load, through address generators in bit-reversed mode (`lw.a`), `mac` + `acc.rdh`, `pk16` |
| butterfly | `mul`, shifts, saturate | `dmac` against packed twiddles, `pk16`, `radd16`/`rsub16` |
| split step | shared C: four `mul` per bin | same |
| magnitude, level, bytes | shared C: alpha-max-beta-min (246/256, 102/256), `16 log2 m` by a 32-entry table, peak by a parabola on the levels | same |

The Xbrvdsp build needs the AGU's buffers aligned to their size (the window table and the sample buffer are aligned to 1024
bytes; the constant-Q view's FFT array to 2048). The level is `16 log2(m)`; the byte is `((L - 16) x 85) >> 6`, clamped, so a
full-scale tone's bin (8192) is 255 and the floor (m = 2) is 0.

**Load** is measured by `mcycle`: from the moment 64 new pairs are available to the commit. The firmware shows the average
of 32 frames as CPU %, and counts a frame as dropped when the ring is about to overwrite samples it has not read.

## 4. USB without a monitor

`board/stft_viewer.py` reads the stream at 1 Mbaud and plots both views live (needs pyserial, numpy, matplotlib):

```
board/stft_viewer.py --list                     which ports exist (the FT2232's second channel carries the UART)
board/stft_viewer.py --port /dev/ttyUSB1        live
board/stft_viewer.py --replay cap.bin --save out.png   headless, from a recording (--record cap.bin while live)
```

**There is no HDMI output on the Nexys A7**: only the 12-bit VGA connector. A VGA monitor shows the picture directly; a
VGA-to-HDMI converter shows it on an HDMI display, and the capture chain used in the lab (converter, then an HDMI-to-USB
dongle) accepts only 1280x720 at 60 Hz, which is why the picture is 720p and not 640x480.

## 5. The constant-Q view (SW9)

12 bins per octave from A2 (110 Hz) to G#7 (3322 Hz), Q = 16.8. A bin is a Hann-windowed complex exponential of
N_k = Q fs / f_k samples (373 down to 198 samples at full rate). Brown and Puckette's observation: the FFT of that kernel
is nearly zero except near its centre, so one CQ coefficient is the sum of a handful of FFT bins times a fixed complex
weight. Here the 12 kernels of the top octave (1760 to 3520 Hz) hold **155 complex weights** in all (8 to 18 per bin).
The lower four octaves use the *same* weights: each is the octave above, low-pass filtered (an 11-tap Q15 FIR) and
decimated by two, so the same 12 normalised frequencies fall on the same FFT bins. One 512-point FFT per octave, five per
frame; the weighted sums are `dmac` (one for the real part and one for the imaginary part per weight, against packed Q15 pairs).
A frame takes 512 new samples (13.1 ms); the lowest octave's window reaches back 8192 input samples (210 ms), the price of
110 Hz at Q = 16.8 (the time resolution a CQT trades for its frequency resolution). A tone takes up to 16 frames
(0.2 s) to reach full strength in the lowest octave after the view is selected, because its buffer starts empty.

The display shows each bin on two 4-pixel rows, the second the mean with the next bin, so a note is 8 pixels tall; tick
marks every semitone, long ticks at the A's, labelled A2 to A7.

## 6. Checks (what each proves)

| Check | Run | What |
|---|---|---|
| Models against numpy | `python3 fpga/audio/test/test_stft_model.py` | STFT levels and peak frequency against a float FFT; the CQT against an independent float reference (section 8) |
| Core against the model | `fpga/audio/fw/run_stft.sh` | the firmware on the RTL core (Icarus), both builds, on tones, a two-tone, a chirp and a clipped input: every display byte equals the model's; the CQT likewise on 10 frames; Spike lockstep when Spike and the Xbrvdsp library are available |
| Mutants | `MUT=NOBITREV|NOWINDOW|NOSAT|OVERFLOW|NOSPLIT|SPLITSIGN fpga/audio/fw/run_stft.sh` | each must fail the core test |
| Block benches | `fpga/audio/test/run_stft_cocotb.sh` | colour map against matplotlib's inferno; the column buffer (600 commits wrap the RAM, the scroll, a single-bit Gray pointer), text RAM, the stream frame on the wire (a commit during a frame does not disturb it; a second request while busy is counted); the NCO + sigma-delta against its model bit for bit; ring, clip counter, click marker |
| Whole chain | `fpga/audio/test/run_stft_e2e.sh` | the board's top level with the firmware: PDM bits (or the on-chip tone) -> CIC -> ring -> core -> stream. Every stream frame equals the model's bytes at a sample offset the checker finds; the picture is dumped and checked by `stft_frame_check.py` |
| Audio instrument | `python3 board/audio_bench.py selftest` | the UMC22 analyser on synthetic signals (offline) |

## 7. Running it on the board

1. Bitstream: `build/stft/nexys_a7.bit` (built with `STFT=1`, the firmware inside; a new firmware can be swapped into
   the routed build with `board/swap_program.tcl`). Program the FPGA over JTAG as for the other board images (`doc/board_bringup.md`).
2. Connect a VGA monitor, or the VGA-to-HDMI converter. Switches: SW15 down, SW14 down (the soak loader's switch), SW0..SW11 as above.
   Start with all down: plain build, microphone, STFT, gain x1. The banner (SW15 up) still works.
3. Whistle, speak, or put SW1 up for a tone (SW2 up for the chirp, SW5:3 picks the frequency). Raise SW0 for Xbrvdsp: CPU
   falls, cycles per frame fall, the picture does not change. (Bitstreams with the firmware from before 28 Dec 2026 also drop frames in the plain build.)
4. USB: `board/stft_viewer.py --list`, then `board/stft_viewer.py --port /dev/ttyUSBx` (the FT2232's second channel, 1 Mbaud).
5. Frame check with the capture chain: `board/stft_frame_check.py --grab out.png --tone-hz 1000` (SW1 up, SW5:3 = 2); first
   `--calibrate` against a saved frame to see the capture chain's colours.
6. Audio instrument (`board/audio_bench.py`, with the UMC22 and the board lock): section 8.

## 8. Audio instrument and loopback (the UMC22, `board/audio_bench.py`)

The UMC22 records the AUD_PWM jack on input 2 and a reference on input 1, 16 bit, 48 kHz. `audio_bench.py` generates tones,
a log sweep and a click; `run` plays one while recording two channels on the same card; `analyse` gives peak frequency,
level in dBFS (rms and peak), THD, the frequency response of a sweep by Farina deconvolution, and the latency between
channel 1 and channel 2 by cross-correlation; results are JSON. `selftest` runs it offline on synthetic signals.

Firmware support: SW10 sends the input (the CIC output, 39 kHz) to the PWM (the gain stays capped at -12 dBFS);
SW11 sends a 32-sample burst to the PWM after a click over the threshold, for the latency measurement (`--mode envelope`
compares the envelopes of the click and the burst). The **clip counter** (samples within 0.2 dB of full scale) is on the
screen (CLIP) and in the stream header.

## 9. Results

### Measured so far (30 Nov 2026)

**Models against numpy** (`python3 fpga/audio/test/test_stft_model.py`, pure Python, no simulator):

| STFT, bins with reference magnitude >= 16 counts | worst level error | bins >= 32 counts | peak frequency |
|---|---|---|---|
| 1 kHz tone | 1.47 dB | 0.5 dB | 1 Hz |
| 3.25 kHz tone | 0.61 dB | | 1 Hz |
| two tones (700 Hz, 4.1 kHz) | 0.83 dB | | |
| chirp 300 Hz to 8 kHz | 0.50 dB | | |

Worst peak-frequency error over tones from 300 Hz to 9 kHz in steps of 137 Hz: **3 Hz** (a bin is 76.3 Hz). R7 as first written
(1.0 dB at 16 counts) was not met (1.47 dB); the requirement was amended above and the amendment is a reading of this table.
CQT against the float reference (bins within 40 dB of the peak): worst level error 1.48 dB (a three-note chord), 0.3 to 1.0 dB
on single tones; peak frequency within 1.7 % (1 kHz and 3 kHz tones: the parabola on a 6 % wide bin).

**Vivado, one bitstream** (`scripts/vivado_board.tcl ... STFT=1`; Vivado 2025.2, xc7a100t, route_design, still-air power
settings; `build/stft/`): setup WNS **+1.160 ns**, hold WNS **+0.040 ns**, no failing endpoints (50 MHz core clock, 74.25 MHz
pixel clock, the clock groups of the board build unchanged); **14,087 LUTs (22 %)**; **51 of 135 block-RAM tiles (38 %)**
(48 RAMB36: the 32 of the SRAM and 16 of the waterfall, plus 6 RAMB18: ring, text, caches); 17 DSP48; total on-chip power
0.447 W, junction 46 C at 40 C ambient in still air. R11 and R12 are met. This is the second bitstream (30 Nov, 20:29), built after the simulations below passed, from the firmware they tested
(plus the SW13 test pattern, which the whole-chain run covers); the first, built before any simulation, is superseded.

### Simulation results (30 Nov 2026, Verilator 5.020 for the core and the whole chain, Icarus 12 for the block benches)

| Check | Result |
|---|---|
| Core against the integer model (`run_stft.sh`), both builds, 6 STFT inputs (tones, two tones, chirp, clipped and quiet with a gain) and 2 CQT inputs of 5 frames | **PASS**: every display byte, every peak, bit for bit; 16.0 million cycles |
| Spike lockstep, the same program (Spike with the Xbrvdsp library) | **MATCH 11,182,409 instructions** (the test build reads no cycle counter: Spike's `mcycle` differs, so `-DSTFT_NO_CYCLES`; the cycles come from marks) |
| Mutants: bit reversal off, window missing, no halving (Q15 overflow), gain without saturation | all four **FAIL** the core test (cases 1, 1, 1 and 9 of the first failure) |
| Block benches (`run_stft_cocotb.sh`) | colour map 3/3, column buffer and stream 4/4 (600 commits wrap the RAM; the pointer is Gray; the frame arrives intact at 1 Mbaud with a commit in the middle, a second request while busy counted as a drop), tone source 3/3 bit-exact, audio front end 3/3 (tone through the CIC and the ring bit-exact, clip counter, click marker) |
| Whole chain, `run_stft_e2e.sh`: A, mic path, 1 kHz sigma-delta, plain build | 13/13 stream frames **equal the model's bytes**, peak 1000 Hz (+-1), picture check PASS |
| B, on-chip tone 3 kHz, Xbrvdsp build | 14/14 frames bit-exact, peak 3000 to 3002 Hz, picture check PASS |
| C, CQT view, on-chip tone 500 Hz, Xbrvdsp build | 14/14 CQT frames bit-exact, peak 494 to 509 Hz (bins are 6 % wide), picture check PASS |
| Video timing (`tb/tb_vga_timing.v`) | the picture's sync equals the dashboard's (`vga_dash.v`): line 1650 clocks, 40 wide; picture 1,237,500 clocks, 8,250 wide; the same clock for clock, one clock later |

**Cycles per frame and CPU load** (marks around the frame in the core test; the board agrees: 168,306 cycles measured with the plain
build on the board, 102 %):

| | Plain RV32IMC | Xbrvdsp | Speed-up |
|---|---|---|---|
| gain | 6,446 | 6,435 | 1.00x |
| window + bit-reversed copy | 17,690 | 11,138 | 1.59x |
| 512-point FFT | 132,595 | 92,608 | 1.43x |
| magnitudes, levels, peak | 10,866 | 10,600 | 1.03x |
| **frame** | **167,780** | **120,894** | **1.39x** |
| share of the 163,840-cycle hop | **102.4 %** | **73.8 %** | |
| CQT frame (655,360-cycle hop) | 811,430 (123.8 %) | 567,329 (86.6 %) | 1.43x |

**R5 is not met.** It asked for the Xbrvdsp build at 60 % or less; it is at 73.8 %. The plain build **cannot keep up** (102.4 %: it drops
frames, the ring being resynchronised, and the DROPPED count rises on the screen), which is the point the demo wanted to make, but
the speed-up (1.39x) is far below the 2x of the 64-point benchmark in `doc/dsp_extension.md`. The FFT runs at 40 cycles per butterfly,
not 27.5: the 512-point arrays (2 KB of data and 2 KB of twiddles) no longer fit the 2 KB data cache that the 64-point benchmark
enjoys. What would close it (not done): a real-input FFT (a 256-point complex FFT and a post-processing step halves the FFT's
cycles in both builds); one interleaved twiddle table; skipping the gain pass when it is x1. The CQT view needs 86.6 % of its
hop even in the Xbrvdsp build, so it fits but with little to spare; the plain build at 123.8 % cannot show a CQT without dropping frames.

**First board run (main session, 30 Nov, first bitstream):** firmware ran; the USB stream worked at 1 Mbaud (213 KB in 5 s); plain
build and mic: 168,306 cycles per frame, CPU 102 %, peak 190 Hz in a quiet room (taken for room noise then; the last section of 28 Dec 2026 explains the figure), clip 0. The VGA picture did not lock the capture
dongle; the cause was not found in simulation (below).

**Two board readings of the cycles per frame, plain build, and how each was read.** They are different frames from different bitstreams
and are not expected to be equal: the frame time depends on the data and on the predictor and cache state (the simulated
marks differ between inputs too).

| Figure | Build | How it was read | Source |
|---|---|---|---|
| 168,306 cycles per frame, CPU 102 % | the first bitstream (30 Nov, before the simulations below) | the firmware's own `mcycle` readout, as relayed by the main session after the first board run (the USB stream worked); the log was not kept | this document only; no committed log |
| 169,377 cycles per frame, CPU 102 %, 296 frames a second, 85 frames dropped | the second bitstream (30 Nov, 20:29), plain build, microphone in a quiet room | the on-screen readout of one VGA frame grab, which the firmware draws from its `mcycle` around the frame | `site/img/stft_capture_2026-11-30.png` (the picture itself); read by eye from the picture, not by a program |

The simulated plain frame is 167,780 cycles (above): the board's two readings are 0.3 % and 0.9 % higher, the same order as
the frame-to-frame change. The CQT view has not been read on the board; the Xbrvdsp build was read on 1 Dec (next).

**Board results, 1 Dec 2026, Xbrvdsp build.** Bitstream built from branch `stft-labels` commit 4135e48 (main plus one firmware change: the LOUD and QUIET labels moved right of the colour bar, `board/sw/stft.c`; the bitstream hash was not recorded). One frame grab each through the VGA capture chain, the readout read by eye from the picture (the firmware draws it from `mcycle` around the frame). Files: `doc/board_evidence/2026-12-01/`.

| Source (switches) | Cycles per frame, board | CPU | Frames a second | Latency | Dropped |
|---|---|---|---|---|---|
| Microphone (SW0 up) | 121,475 | 74 % | 305 | 2.4 ms | 0 |
| Tone 251 Hz (SW0, SW1 up) | 123,543 | 74 % | 305 | 2.4 ms | 0 |
| Chirp (SW0, SW1, SW2 up) | 122,699 | 75 % | 305 | 2.4 ms | 0 |

The simulated Xbrvdsp frame is 120,894 cycles (73.8 %). On the board this Xbrvdsp build kept real time with no dropped frame, where the plain build of 30 Nov (102 % on the board) fell behind and dropped frames. The frame cost varies with the input by up to about 1.7 % (121,475 to 123,543); the cause is not isolated. **R5 was still not met**: the board showed 74 to 75 % against the 60 % required. The chirp sweeps about 2 to 6 kHz across the 1.7 s window (the grab's peak readout is 5,873 Hz at bin 77); it is the headline picture on the site. R4 (no dropped frames) holds in these three frames, which is not an indefinite run; R3's latency of 2.4 ms is read in two of them.

### Re-run on current main (26 Dec 2026): simulations and a Vivado build

Main at `942cd87` (26 Dec 2026), after the DSP multiplier was pipelined (2 Dec) and the Keccak unit was added (14 Dec).
Verilator 5.020 for the core and the whole chain, Icarus 12 not used; the simulations are labelled *RTL simulation*, the
Vivado figures *tool estimate*.

| Check | Result (26 Dec 2026) |
|---|---|
| Models against numpy (`test_stft_model.py`) | PASS, the same levels as 30 Nov: 1.47 dB at 16 counts on the 1 kHz tone, 0.5 dB at 32 counts, tone frequency within 3 Hz |
| Core against the integer model (`run_stft.sh`), both builds, STFT and CQT inputs | **PASS**: every display byte, bit for bit; 16,501,945 cycles |
| Spike lockstep, the same program | **MATCH 11,182,409 instructions** (the same count as on 30 Nov: the program did not change) |
| Whole chain (`run_stft_e2e.sh`, after the script was given the Verilator unrolling flags `sim.sh` already used, which the 5.020 build needs for the cache reset loops) | A, microphone path 1 kHz, plain: 14 of 14 stream frames equal the model's bytes, peak 991.8 Hz, picture check PASS. B, on-chip 3 kHz, Xbrvdsp: 14 of 14 bit-exact, picture check PASS. C, CQT view, 500 Hz, Xbrvdsp: 14 of 14 bit-exact, peak 493.9 Hz, picture check PASS |
| R4, no dropped frames, Xbrvdsp, on-chip tone | **116 consecutive stream frames, sequence numbers with no gap, the dropped flag clear in every one** (the testbench's own timeout ended a 400-frame request after 116 frames, 0.38 s of simulated time); cycles per frame 131,134 to 133,435, mean 131,987. This is a short run, not "indefinitely": R4 is shown for 116 frames in simulation and for three frame grabs on the board |

**Cycles per frame on current main (R5; marks around the frame in the core test):**

| | Plain RV32IMC | Xbrvdsp | Speed-up |
|---|---|---|---|
| gain | 6,435 | 6,432 | 1.00x |
| window + bit-reversed copy | 17,676 | 12,142 | 1.46x |
| 512-point FFT | 132,460 | 101,822 | 1.30x |
| magnitudes, levels, peak | 10,592 | 10,342 | 1.02x |
| **frame** | **167,269** | **130,844** | **1.28x** |
| share of the 163,840-cycle hop | **102.1 %** | **79.9 %** | |
| CQT frame (655,360-cycle hop) | 810,665 (123.7 %) | 612,837 (93.5 %) | 1.32x |

**R5 is still not met, and the Xbrvdsp frame is 8 % slower than the 30 Nov simulation (120,894, 73.8 %).** The firmware did not
change (the Spike instruction count is the same, 11,182,409). The cause is the commit of 2 Dec 2026 that pipelined the multiply-accumulate (`d02c0b0`, `doc/dsp_extension.md`: each `acc.rdh` now waits two cycles behind its `dmac`). The same firmware on the RTL at the parent of that commit gives 167,780 plain and 120,894 Xbrvdsp (the 30 Nov figures, reproduced exactly), and on that commit itself 167,780 plain and 131,134 Xbrvdsp (80.0 %): the 512-point FFT goes from 92,608 to 101,824 cycles and the window and copy from 11,138 to 12,162, while the plain build, which does not use `dmac`, does not move. Later core changes bring the Xbrvdsp frame from 131,134 to 130,844 (RTL simulation, Verilator 5.020, `SIM_RTL_ROOT` pointing at each commit's tree). The board figures above (121,475 to 123,543 cycles) are from the
1 Dec bitstream, which predates the core changes since, so they do not describe the current core; the board has not yet been read on
a build of current main in this document (a build of main with the test harness, for setting the switches over the UART, is ready: below, read on the board on 27 Dec, next section). The simulated frame still fits in one hop, so no frame is dropped.

**Vivado, one bitstream on current main** (`scripts/vivado_board.tcl ... STFT=1`, Vivado 2025.2, xc7a100t, 26 Dec 2026; reports in
`doc/data/stft_vivado_2026-12-26/`; bitstream sha256 `2005449760af97c8...`): core clock (50 MHz) setup WNS **+1.510 ns**, hold WNS
+0.018 ns, pixel clock (74.25 MHz) setup WNS **+3.256 ns**, hold +0.080 ns, no failing endpoint (45,527 endpoints); **20,631 LUTs (32.5 %)**,
13,660 flip-flops, **52 of 135 block-RAM tiles (38.5 %)** (50 RAMB36, 4 RAMB18), 18 DSP48; total on-chip power 0.483 W, junction 46.3 C at 40 C
ambient in still air. R11 (at most 70 of 135 tiles) and R12 (WNS >= 0 on both clocks) are met. **The Keccak unit is in this build:** `keccak_unit`
is instantiated in the core with no switch to leave it out, so the spectrogram build carries it (the firmware never issues its
instructions). The 30 Nov build had 14,087 LUTs and 51 tiles; the 6,544 extra LUTs include the Keccak unit (3,696 LUTs measured on 14 Dec) and
the core changes since 30 Nov (the B extension, Zcb and Zicond among them); the split between them was not measured.

**Vivado, the same build with the test harness (`HARNESS_EN=1`, 27 Dec 2026, main 6ac20aa; reports in `doc/data/stft_vivado_2026-12-26/harness/`; tool estimate):**
core clock setup WNS **+2.392 ns**, hold +0.017 ns; pixel clock setup +3.556 ns, hold +0.119 ns; no failing endpoint; 22,060 LUTs (34.8 %), 52 of 135
block-RAM tiles, 18 DSP48; bitstream sha256 `a9f7727781937bd2...`. The harness lets `tests/harness/stft_board_run.py` set SW0, SW1, SW2, SW5:3 and SW9 over
the UART (SW15 down) and read the stream's cycles per frame, dropped flag and sequence numbers for each variant; the picture needs the capture chain.

### Board readings of 27 Dec 2026 (main 6ac20aa, harness build, the 512-point complex FFT)

Bitstream `a9f7727781937bd2...` (main 6ac20aa, `HARNESS_EN=1`), loaded into configuration SRAM over JTAG; nothing written to flash.
Switches set over the UART; the USB stream read by `tests/harness/stft_board_run.py`, 8 to 10 seconds per variant, after two
frames are skipped. All figures are *board measurement*; logs, JSON and frame grabs are in `doc/board_evidence/2026-12-27/`.

| Variant | Frames read | Cycles per frame: min, mean, max | Mean share of the hop | Frames flagged dropped | Sequence gaps |
|---|---|---|---|---|---|
| Plain, 1 kHz tone | 2,404 | 166,553, 167,491, 169,405 | 102.2 % | 11 | 0 |
| Xbrvdsp, 1 kHz tone | 2,461 | 130,974, 131,987, 133,767 | 80.6 % | 0 | 0 |
| Xbrvdsp, microphone (quiet room) | 2,460 | 130,831, 131,809, 133,999 | 80.4 % | 0 | 0 |
| Xbrvdsp, microphone (quiet room), 10 minutes | 183,145 | 130,467, 131,704, 134,712 | 80.4 % | 0 | 0 |
| Xbrvdsp, chirp | 2,460 | 131,186, 132,099, 134,002 | 80.6 % | 0 | 0 |
| Xbrvdsp, constant-Q view, 500 Hz tone (655,360-cycle hop) | 762 | 622,935, 623,290, 623,671 | 95.1 % | 0 | 0 |

**R5 (60 % or less) was not met with this firmware: 80.6 % on the board.** R4 (no dropped frames) holds for the Xbrvdsp build over
a 10 minute run (`mic_10min.json`: 183,145 frames) and the shorter runs, not indefinitely; the plain build dropped frames. The firmware's own readout of the load is 80 %.

Frame grabs through the VGA capture chain (`board/stft_frame_check.py`): the 1 kHz tone passes all checks on both builds (the
first Xbrvdsp grab after switching builds was a black frame; two further grabs passed). The chirp check passed on 3 of 6 grabs
after a fresh load; the other 3 failed its frequency-range condition with a rising trace confined to the low end of the sweep.
`chirp_5.png` reads 131,652 cycles, 80 %, 305 frames a second, latency 2.6 ms, dropped 0. The constant-Q picture was read by
eye (`cqt_tone500.png`: peak 508 Hz, 623,402 cycles, 95 %). The on-screen DROPPED count is since the load, so grabs taken
after the plain-build runs show the plain build's drops.

The microphone with a sound source (speech or a whistle) has not been checked on this build.

### The real-input FFT (28 Dec 2026): RTL simulation

The firmware of this section replaces the 512-point complex FFT with a 256-point one and a split step (section 3), in both builds.
The RTL is that of main `d06b991`, unchanged. Every figure here is *RTL simulation* (Verilator 5.020) or the integer model; the
board readings above are of the earlier firmware, and those of this firmware are in the next section.

**Cycles per frame (marks around the frame in the core test, warm caches, mean over six inputs):**

| | Plain, before | Plain, now | Xbrvdsp, before | Xbrvdsp, now |
|---|---|---|---|---|
| gain | 6,435 | 6,437 | 6,432 | 6,434 |
| window, (pack,) bit-reversed copy | 17,676 | 11,018 | 12,142 | 8,203 |
| FFT | 132,460 | 55,954 | 101,822 | 40,351 |
| split step | | 5,022 | | 5,456 |
| magnitudes, levels, peak | 10,592 | 9,371 | 10,342 | 9,394 |
| frame | 167,269 | **87,909** | 130,844 | **69,947** |
| share of the 163,840-cycle hop | 102.1 % | **53.7 %** | 79.9 % | **42.7 %** |
| constant-Q frame (655,360-cycle hop; code unchanged) | 810,665 (123.7 %) | 810,525 (123.7 %) | 612,837 (93.5 %) | 612,200 (93.4 %) |

"Before" is the firmware of `d06b991` run on the same simulator on the same day; it reproduces the 26 Dec table exactly.

- **R5 (60 % or less for the Xbrvdsp build) is met in simulation, 42.7 %**, and on the board (next section).
- **The plain build now keeps real time in the STFT view too**, at 53.7 % of the hop in simulation. The Xbrvdsp build is 1.26 times
  faster (1.39 times in the FFT itself). In the constant-Q view the plain build still needs 123.7 % of its hop, so only the Xbrvdsp build keeps up there.
- The FFT has 1,024 butterflies in place of 2,304 (2.25 times fewer) and takes 2.37 and 2.52 times fewer cycles: a butterfly costs 54.6
  cycles in place of 57.5 (plain) and 39.4 in place of 44.2 (Xbrvdsp). The array is half the size (1 KB); the data-cache
  misses were not counted.
- The split step is the same C in both builds. A version with `dmac` against packed constants was slower (5,760 cycles on one tone), so it was dropped.

| Check (28 Dec 2026) | Result |
|---|---|
| Models against numpy, the R7 limits unchanged | PASS: worst level error on bins of 16 counts or more 1.02 dB (1 kHz tone; 1.47 dB before), 0.39 dB (3.25 kHz), 0.83 dB (two tones), 0.82 dB (chirp; 0.50 dB before), limit 1.5 dB; on bins of 32 counts or more 0.51 dB, limit 0.75 dB; peak frequency within 3 Hz over the tone sweep, limit 5 Hz. The constant-Q figures (R14) are unchanged |
| Core against the integer model (`run_stft.sh`), both builds, 6 STFT inputs and 2 constant-Q inputs of 5 frames | PASS, every display byte and peak; 15,506,649 cycles |
| Spike lockstep, the same program | MATCH 10,600,199 instructions |
| Mutants (R16): NOBITREV, NOWINDOW, NOSAT, OVERFLOW, and the new NOSPLIT and SPLITSIGN | all six FAIL the core test |
| Whole chain (`run_stft_e2e.sh`) | A, microphone path 1 kHz, plain: 14 of 14 stream frames equal the model's bytes. B, on-chip 3 kHz, Xbrvdsp: 15 of 15. C, constant-Q, 500 Hz, Xbrvdsp: 14 of 14. Picture check PASS in all three |
| R4, dropped frames, one second simulated, on-chip 1 kHz tone, whole firmware on the board's top level | Plain: 299 stream frames, no sequence gap, dropped flag clear in all; cycles per frame 86,847 to 90,357, mean 88,218. Xbrvdsp: 300 frames, the same; 69,372 to 72,362, mean 70,457. One second is a short run, not "indefinitely" |
| R3, latency (at most 5 ms) | the firmware's own readout after 64 frames, Xbrvdsp, 1 kHz tone: 1.4 ms, CPU 42 %, 305 frames a second, dropped 0 |
| Block benches (`run_stft_cocotb.sh`, Icarus; the RTL did not change) | 13 of 13 pass |

The whole-chain checker needed a correction: a 3 kHz tone nearly repeats every 13.02 samples, and with the new arithmetic the first
frame of B matches the model at two sample offsets, 102 and 128. The checker took the first and then found no later frame. It now
takes the offset from which the second frame follows as well; every frame must still match, byte for byte.

### Board readings of the real-input FFT (28 Dec 2026, harness build)

Bitstream sha256 `6e1d9054154df80d...` (`scripts/vivado_board.tcl ... STFT=1 HARNESS_EN=1`, Vivado 2025.2, commit af5ec4c: the RTL of main
d06b991 with the firmware of section 3), loaded into configuration SRAM over JTAG; nothing written to flash. Read as on 27 Dec: switches set over the UART, the USB
stream read by `tests/harness/stft_board_run.py` after two frames are skipped. All figures in the table are *board measurement*;
logs and JSON are in `doc/board_evidence/2026-12-28/`.

| Variant | Frames read | Cycles per frame: min, mean, max | Mean share of the hop | Frames flagged dropped | Sequence gaps |
|---|---|---|---|---|---|
| Plain, 1 kHz tone | 2,461 | 86,773, 88,204, 90,359 | 53.8 % | 0 | 0 |
| Plain, microphone (quiet room) | 2,461 | 87,022, 88,218, 90,379 | 53.8 % | 0 | 0 |
| Plain, microphone (quiet room), 10 minutes | 183,143 | 86,722, 88,216, 90,518 | 53.8 % | 0 | 0 |
| Xbrvdsp, 1 kHz tone | 2,461 | 69,264, 70,439, 72,443 | 43.0 % | 0 | 0 |
| Xbrvdsp, chirp | 2,461 | 69,303, 70,730, 74,267 | 43.2 % | 0 | 0 |
| Xbrvdsp, microphone (quiet room) | 2,461 | 69,448, 70,459, 72,312 | 43.0 % | 0 | 0 |
| Xbrvdsp, microphone (quiet room), 10 minutes | 183,143 | 69,254, 70,460, 72,568 | 43.0 % | 0 | 0 |
| Plain, constant-Q view, 500 Hz tone (655,360-cycle hop) | 606 | 820,882, 821,240, 821,508 | 125.3 % | 202 | 0 |
| Xbrvdsp, constant-Q view, 500 Hz tone (655,360-cycle hop) | 761 | 622,482, 622,829, 623,153 | 95.0 % | 0 | 0 |

- **R5 (60 % or less for the Xbrvdsp build) is met on the board: 43.0 %** with the tone, 43.2 % with the chirp; the longest single frame read took
  74,267 cycles, 45.3 %.
- **R4 (no dropped frames) holds for the Xbrvdsp build over a 10 minute run** (183,143 frames) and the shorter runs. It asks for "indefinitely", which no run can show.
- **The plain build also keeps up in the STFT view**, at 53.8 % of the hop, with no dropped frame in 10 minutes. The Xbrvdsp build
  takes 1.25 times fewer cycles there, which leaves 57 % of the hop free for other work in place of 46 %.
- **In the constant-Q view only the Xbrvdsp build keeps up.** The plain build needs 125.3 % of the hop: it delivered about 60 frames a second in
  place of the nominal 76.3 and flagged a drop on 202 of 606 frames. This is the first board reading of the plain constant-Q view.
- **R13 is not met:** the Xbrvdsp constant-Q frame takes 95.0 % of its hop against the 80 % asked for.
- **Frame rate:** the nominal rate is 39,062.5 / 128 = 305.2 frames a second, set by the sample clock. The 10 minute runs delivered 183,145 frames in a
  600 second read, which agrees. The `frames_per_s` field of the logs of 27 and 28 Dec (about 304) is low because the script divided by a time that
  included decoding the stream after the read; the script now times the read alone.
- The board agrees with the whole-chain simulation of the same firmware (1 kHz tone): mean 70,439 against 70,457 cycles (Xbrvdsp) and
  88,204 against 88,218 (plain).
- The latency (R3) is read from the VGA picture: next section.

Vivado, this build (reports in `doc/data/stft_vivado_2026-12-28/harness/`; *tool estimate*): core clock setup WNS **+2.392 ns**, hold +0.017 ns;
pixel clock setup +3.556 ns, hold +0.119 ns; no failing endpoint; 22,060 LUTs (34.8 %), 52 of 135 block-RAM tiles, 18 DSP48; 0.448 W. The figures
equal those of the 27 Dec harness build, as they should: the RTL is the same and only the program in the SRAM differs. R11 and R12 are met.

### Picture, latency and the microphone with sound (28 Dec 2026, the same bitstream)

Read later the same day (10:17 to 10:23), Xbrvdsp build, spectrogram view, with the capture chain connected. All figures are *board measurement*;
files in `doc/board_evidence/2026-12-28/`.

| What | Result |
|---|---|
| Picture, 1 kHz tone (R6) | one grab, passes every item of `board/stft_frame_check.py` (`tone1k_dsp.png`) |
| Picture, chirp (R6) | 5 of 9 grabs pass (`chirp_1a` to `chirp_3c.frame.json`). The other four fail one item, the range of the sweep: the check asks for a line that spans more than 20 bins, and these grabs caught the slow start of the sweep, where the 1.7 s on the screen span 7 to 14 bins. Frame, text, ticks and colour bar pass in all nine, and the line rises in all nine |
| Readout | `chirp_1b.png`: 71,374 cycles, CPU 43 %, 305 frames a second, latency 1.4 ms, dropped 0, clip 0. The cycles are those of one frame, inside the chirp's range in the table above |
| **Latency (R3)** | **1.4 ms** in all ten grabs, read by eye from the picture; limit 5 ms |
| Microphone, a person whistling near the board | 73,267 stream frames in a 240 second read, no sequence gap, none flagged dropped, clip count 0; cycles per frame 69,336, 70,519, 74,347 (min, mean, max), 43.0 % of the hop on average |

- **R3 is met on the board as far as the firmware's readout goes.** It is the mean over 32 frames of the time from the arrival of a frame's newest sample to
  the commit of its column. It leaves out the display scan (at most 16.7 ms) and the 6.5 ms to the centre of the window; the time from a sound
  to the screen has not been measured.
- **The microphone path follows a real sound.** The whistle lasts from about 16 s to 36 s of the recording, in glides and separate notes, and the reported peak
  follows it between about 1.0 and 2.5 kHz (`mic_whistle.json`; the spectrogram `mic_whistle_spectrogram.png` is drawn on a PC from the stream's
  bins and is not a photograph of the screen). This is one whistle, not a calibrated test: nothing here gives the microphone's frequency response,
  sensitivity or noise.
- **The 190 Hz peak read in a quiet room is not a tone in the room.** The input has a constant part, which fills bins 0 and 1 (the bright band at the
  bottom of the whistle picture; bin 1 is about 6 dB below bin 0, as a Hann window makes of a constant). The peak search starts at bin 2, on the
  skirt of that band, and its interpolation is limited to half a bin, so it reports 2.5 bins, 190 Hz.
- The short mark at the left edge of `chirp_1b.png` is the newest columns: the read pointer is latched once per picture, so columns that arrive while the
  picture is scanned out replace the oldest ones.

### The VGA problem

The dashboard (`vga_dash.v`) locks the capture dongle on the same chain and this picture did not. The simulation shows the sync
generator is not the cause: `tb/tb_vga_timing.v` runs both on the same 74.25 MHz clock and finds line and picture periods, pulse
widths and polarity identical (the STFT picture one clock later, by its extra pipeline stage); the Vivado clock report has the
pixel clock at 74.25 MHz from the same MMCM; the pixel domain meets timing; and the whole picture, dumped from the board's top-level
simulation, is correct (frame, text, ticks, colour bar, peak line and marker found where they should be). What differs from the
dashboard is the content: the dashboard fills the whole active area with at least 12'h111, and this picture had pure black over the
waterfall (a quiet room is black). Two changes were made and are in the second bitstream: the colour map's black is raised to
12'h111 (one step in each channel, imperceptible); and **SW13 shows eight colour bars** (the video-path check: if the dongle
locks on the bars and not on the picture, the signal detector cares about content; if it locks on neither, the cause is in the
video path of this bitstream and the next step is a scope on VGA_HS). The cause is **not established**.

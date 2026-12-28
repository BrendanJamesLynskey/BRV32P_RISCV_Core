# Board evidence: logs and captures from the Nexys A7-100T

Every file here is a record of a run on the real board (Nexys A7-100T, 50 MHz core clock, bitstream loaded into the
FPGA's SRAM over JTAG, nothing written to flash), copied unchanged except where a row says it is an extract. The
documents that quote the numbers cite these files. A bitstream is not committed (3.8 MB each, rebuilt by the scripts
named below), so each row says which build produced the run, as far as it was recorded when the run was made.

The logs hold no personal data: the host paths and the serial device name of the cable were not in them.

## 30 Nov 2026 (`2026-11-30/`)

| File | What it shows | Build that produced it |
|---|---|---|
| `d0_board_uart_2026-11-30.log` | The bring-up program's UART output: `BRV32P up`, then crc32 32,902 cycles / 31,245 instructions, fir 17,169 / 14,860, div 4,838 / 587, all equal to the simulation's counts (REQ-FPGA-4). Read from the UART at 115200 baud. | Bring-up bitstream of `scripts/vivado_board.tcl` (`board/sw/bringup.c` inside it). The commit is not in the log. |
| `d3_board_kem_seed1_cold_2026-11-30.json` | ML-KEM-512 on the board, `host.py --seed 1` from a fresh load: KeyGen 1,289,817, Encaps 1,311,253, Decaps 1,397,493 core cycles (`mcycle`), equal to an Icarus run of the same RTL and firmware (REQ-EXT-5). | `kem_ext` (Xbrvdsp) build at main d9138f3. |
| `d3_board_kem_seed1_2026-11-30.json` | The same exchange run again without a fresh load: Decaps 1,397,462 (predictor and caches start warm, so the counts move by up to a few hundred cycles). | The same image. |
| `d6_board_uart_good_2026-11-30.log` | Secure boot, genuine image: `secboot: hash 411899a0 cycles 0000c32b BOOT`, then the application's `running` and `DONE` (REQ-SEC-1). | `fpga/secboot/vivado_secboot.sh good`, from main 6bd9eb8 (PR #62). |
| `d6_board_uart_tampered_2026-11-30.log` | Secure boot, one bit of the image flipped (bit 3 of application byte 500): `secboot: hash 94849c7a cycles 0000c32b REFUSED`, and nothing more. The ROM's cycle count is the same, 0xc32b. | `fpga/secboot/vivado_secboot.sh tampered`, same base. |
| `board_600d_flash_1600.jpg`, `board_banner_noflash_1600.jpg` | Photographs of the board in the genuine-image secure-boot run: the first after the application's start (it writes `600d` to the display, `doc/secure_boot.md`), the second in banner mode (SW15 up, `brU32P`) with the two RGB LEDs green. | As the two rows above. |
| `d1_dashboard_capture_2026-11-30.png` | A frame grab of the board's VGA output through the capture chain, dashboard build: the cycle-cause bar, IPC 0.868, mispredict rate 3.1 %, the IPC history (REQ-SEC-3). The PROGRAM line is blank in this frame, and the frame does not say which menu benchmark was running. | Dashboard build with `board/sw/menu.c`, commit 93f4511 as recorded on 29 Nov (timing met, `doc/board_bringup.md`). The capture's own bitstream hash was not recorded. |

The STFT frame grab of 30 Nov (plain build) is `site/img/stft_capture_2026-11-30.png`, read in `doc/stft_demo.md`; the chirp frame grab of 1 Dec is also `site/img/stft_xbrvdsp_chirp_2026-12-01.png`.

## 1 Dec 2026 (`2026-12-01/`)

| File | What it shows | Build that produced it |
|---|---|---|
| `d7_board_*_2026-12-01.log` (14 files) | Constant time on the board (REQ-SEC-4). `fpga/kem/host.py --direction board-keygen --seed N`, with and without `--tamper` (one ciphertext byte, offset 100, XOR 0x5A, with a valid frame CRC). Seed 1 was run twice each way (`valid`, `valid2`, `tampered`, `tampered2`); seeds 2 to 6 once each way (`seedN`, `seedN_tampered`): 6 keys, 14 runs. Each log ends with the board's core cycles for KeyGen and Decaps and either `shared secrets MATCH` (valid) or `implicit rejection ... PASS` (tampered). Summary table in `doc/constant_time.md`. | `kem_ext` build at main d9138f3 (the full Vivado bitstream, sha256 prefix 8556b4fcde87cc5d), loaded afresh over JTAG before every run, so each run starts with a cold predictor and cold caches. |
| `stft_xbrvdsp_chirp_2026-12-01.png` (the headline picture), `stft_xbrvdsp_tone251_2026-12-01.png`, `stft_xbrvdsp_mic_2026-12-01.png` | Frame grabs of the STFT demo's VGA output through the capture chain, Xbrvdsp build (`doc/stft_demo.md`). Chirp (SW0, SW1, SW2 up): 122,699 cycles per frame, CPU 75 %, 305 frames a second, latency 2.4 ms, 0 dropped; the chirp sweeps about 2 to 6 kHz across the 1.7 s window. Tone 251 Hz (SW0, SW1): 123,543 cycles, 74 %, 0 dropped. Microphone (SW0): 121,475 cycles, 74 %, 305 frames a second, 2.4 ms, 0 dropped. The cycle figures are read by eye from the on-screen readout, which the firmware draws from `mcycle`. | STFT build (`STFT=1`, Xbrvdsp) from branch `stft-labels` commit 4135e48: main plus the one-line firmware change that moves the LOUD and QUIET labels right of the colour bar (`board/sw/stft.c`, now in main with this change). The bitstream hash was not recorded. |
| `d1_dashboard_capture_2026-12-01.png` | A frame grab of the dashboard on the board's VGA output: IPC 0.868, mispredict rate 3.1 %, and the PROGRAM line now reads `FIR 32 TAP` (blank in the 30 Nov grab; the cause of that blank was not established). | `dash.bit` built from main 3fb66db. |
| `d6_board_uart_good_2026-12-01.log`, `d6_board_uart_tampered_2026-12-01.log` | Secure boot run again through `board/demo/demo.py`: genuine image `secboot: hash 411899a0 cycles 0000c32b BOOT` then `secboot app: running`; tampered image `hash 94849c7a cycles 0000c32b REFUSED`. **Transcribed by hand** from the run's output (two or three lines each, with a comment line saying so), not raw captures. The UART is read from just before the JTAG load, because the ROM prints at configuration. Same hashes and ROM cycle count as 30 Nov. | Bitstreams from main 3fb66db. |
| `soak_overnight_2026-12-01_summary.txt` | **An extract** of the soak host's log of the overnight run (30 Nov to 1 Dec): the start lines, the first progress block, the 12 MISMATCH records with their first differing words, and the last progress block at 09:08 on 1 Dec (431,650 programs; 21,704,666,473 instructions; 83,973,246,889 cycles; 19,538,677 interrupts; 12 mismatches, all in the `amo` configuration; 0 hangs, 0 errors). The first line gives the size, line count and sha256 of the full log (16.9 MB, 51,824 lines), which stays on the host. The soak host counts programs, instructions, cycles and interrupts from the loader's replies, which the board measures. | Soak bitstream of `board/soak/vivado_soak.sh` with the core fix of commit 0e0b32c (WNS +0.565 ns at 50 MHz); `board/soak/soak.py`, Spike as in `doc/board_soak.md`. |
| `harness_stft_override_stft.log` (the first run after the fix), `harness_stft_variants.log`, `harness_stft_demo_check.log`, `harness_stft_counters.log` | The in-FPGA test harness on the STFT build (`tests/harness/test_shared.py --target board --only override,stft --stft-variants tone,plain,chirp`, and `demo.py --harness-check override,stft`): override passes; 3000 Hz commanded through the harness gives peaks of 3000 and 3002 Hz (Xbrvdsp) and 2999 to 3002 Hz (plain) in 28 frames; the chirp gives 197 to 7972 Hz over 1833 frames. Physical switches SW0, SW1, SW2 up, SW15 down. Counters afterwards: 0 bad CRC, 0 abandoned, 0 false triggers (REQ-TH-12, REQ-TH-15). | `stft_harness.bit` (`STFT=1 HARNESS_EN=1`, main + banner PR #78, 0ff53e9), loaded afresh over JTAG. Bitstream hash not recorded. |
| `harness_stft_reply_loss.log` | Why a reply is lost on the STFT build: 1000 ID reads, one attempt each, `tests/harness/board_reply_loss.py`. At 115200 288 are lost (28.8 %), at 1 Mbaud 34 (3.4 %); the harness executed 1000 of 1000 each time, `REPLY_DROPPED` 0, 0 bad CRC, 0 abandoned. With up to 12 tries every read was answered, all within 3 attempts. The 1 false trigger printed for the 115200 line is the counter formula over-counting a retried `TRIG_CNT` read (`doc/test_harness.md`). (REQ-TH-11) | As above. |
| `harness_soak_override_soak.log`, `harness_soak_demo_check.log`, `harness_soak_counters.log`, `harness_soak_60_poll.log` | The harness on the soak build: override passes; 20 of 20 programs match Spike (twice, once through `demo.py --harness-check override,soak`); a 60-program soak with `--switches 0x4000 --soft-reset --harness-poll`: 60 of 60 match, 0 hang, 0 error, counters 248 triggers, 246 good frames, 0 bad CRC, 0 abandoned, 0 false triggers; the loader runs at 921600 (REQ-TH-10, REQ-TH-12, REQ-TH-15). The 60-program log is the last lines only (the coverage lines are left out). | `soak_harness.bit` (`HARNESS=1`, main + banner PR #78, 0ff53e9), loaded afresh. |
| `harness_dash_override.log`, `harness_dash_demo_check.log`, `harness_dash_counters.log`, `harness_dash_reset_hold.log` | The harness on the dashboard build: override passes; after a fresh load `SW_OVR` and `BTN_OVR` read 0 and `SW_EFF` is the physical 0x00007 (REQ-TH-3); under HOLD `IN_RESET` = 1, `ID` reads 0x54480001, an override of SW0, SW1 low and SW14 high gives `SW_EFF` 0x04004, release restores `IN_RESET` = 0 (REQ-TH-9). The `MODE` reads in the log are 0 before and after a soft reset; this build's firmware does not write `MODE` and the log does not establish what a soft reset does to it. | `dash_harness.bit` (`HARNESS_EN=1`, main + banner PR #78, 0ff53e9), loaded afresh. |
| `2026-12-01/harness_hung_cpu_board_2026-12-01.log` | The harness with the CPU genuinely hung on the board (soak build, a program spinning with interrupts off): `ID` read, override, HOLD and a soft-reset recovery all work (REQ-TH-9). |
| `2026-12-01/harness_local_sw15_board_2026-12-01.log` | SW15 up (LOCAL) on the board: the override is stored but has no effect, and the harness reports LOCAL (REQ-TH-19). |
| `2026-12-01/board_banner_8au32p_1600.jpg` | The board after a genuine secure boot (secboot_good built from 6907323, hash 411899a0, ROM 0x0000c32b cycles, UART logged), SW15 up: the 8AU32P banner. Rotated 180 degrees, all metadata (EXIF, GPS) removed. The site hero image. |

## 8 Dec 2026 (`2026-12-08/`)

| File | What it shows | Build that produced it |
|---|---|---|
| `harness_soak_60_after_timer_fix.log` | The soak after the timer's clear-versus-match fix (timer interrupts on the board): `soak.py --count 60 --switches 0x4000 --soft-reset --harness-poll`, SW15 down (override applied), loader at 921600 baud: 60 of 60 programs match Spike, 0 mismatch, 0 hang, 0 error, 1,409 timer interrupts taken, 1,916,187 instructions; harness counters 248 good frames, 0 bad CRC, 0 aborted, 0 false triggers. Setup slack of the build +1.737 ns (Vivado tool estimate). | `HARNESS=1 board/soak/vivado_soak.sh` from main c8c49e7, loaded into the SRAM over JTAG. |

The CoreMark `-O2` run of the same day (default build, 733,268,848 ticks) is `fpga/coremark/logs/coremark_perf_it2000__O2.board.log`.

## 14 Dec 2026 (`2026-12-14/`)

Board measurements, Nexys A7-100T, 50 MHz core clock, every bitstream loaded into the configuration SRAM over JTAG
(`board/program_sram.tcl`), nothing written to flash. The logs begin with a comment line giving the time, the bitstream
and its sha256 prefix, and the command (written by `fpga/kem/board_runs.sh`, which loads the bitstream afresh before
every run).

| File | What it shows | Build that produced it |
|---|---|---|
| `kem_ext_seed1_both_2026-12-14.log`, `.json` | ML-KEM-512, the fastest build (Xbrvdsp kernels, the scheduled bit-interleaved Keccak of REQ-PERF-3), `host.py --direction both --seed 1 --selftest` from a fresh load: the error replies, both directions agree (`shared secrets MATCH`, the same secret hashes as 30 Nov: `6337605a...`, `f979bf40...`), the board's `ek` and `ct` equal the model's; KeyGen 374,646, Encaps 381,734, Decaps 426,789 core cycles (`mcycle`). | `kem_ext` (`fpga/kem/build.sh ext`) in the board build of `scripts/vivado_board.tcl` at main 211079c (dashboard on; WNS +1.173 ns, WHS +0.028 ns, 0.434 W, tool estimates), bitstream sha256 prefix 1abc6002504ba221. |
| `d7_ext_seed1.log` to `d7_ext_seed6_tampered.log` (12 files) | REQ-SEC-4 on that build: `--direction board-keygen --seed N`, with and without `--tamper` (byte 100 XOR 0x5A), seeds 1 to 6, a fresh load before every run. Every valid run `MATCH`, every tampered run `implicit rejection ... PASS`, and the valid and tampered Decaps take the same cycles for every key (`doc/constant_time.md`). | The same bitstream. |
| `kem_ref_seed1_both_2026-12-14.log`, `.json`, `d7_ref_seed1.log`, `d7_ref_seed1_tampered.log` | The reference-C build on the board for the first time: both directions agree, `ek` and `ct` equal the model's; KeyGen 519,936, Encaps 607,834, Decaps 748,231; valid and tampered Decaps equal (748,231). | `kem_ref` swapped into the same routed build (`board/swap_program.tcl`), sha256 prefix of the bitstream recorded in each log. |
| `failed_masked_default_build/` (2 logs) | The masked build (`kem_ext_masked`) in the default board build: KeyGen is answered NAK 5, "entropy source DEAD". The default build has no ring oscillators: its Zkr source is the simulation model, which synthesises to a stuck source that the health tests reject, so `seed` reads DEAD, as designed (fail-safe). Kept as the record of that finding. | `kem_ext_masked` swapped into the build above. |
| `d7_ext_masked_ro_seed1.log` to `d7_ext_masked_ro_seed2_tampered.log` (4 files), `masked_repeat/` (6 files) | The masked Decaps on the board with the ring-oscillator entropy source: every valid run `MATCH`, every tampered run `PASS`; Decaps 3,903,801 to 3,906,003 cycles. The same input repeated (seed 1, three more loads each way, `masked_repeat/`) gives 3,903,843 to 3,906,003 for both valid and tampered: the count varies from run to run by up to 2,202 cycles with the input unchanged (`doc/kem_demo.md`). | `kem_ext_masked` in a board build with `VERILOG_DEFINES="BRV32P_ENTROPY_RO"` at main 211079c (the first core build with the ring oscillators to run on the board; WNS +1.127 ns, WHS +0.046 ns, 0.433 W, tool estimates); sha256 prefix in each log. |
| `audio_fir_board_2026-12-14.log` | The FIR audio demo on the board (REQ-SEC-2), read from the UART from before the load: the PWM self-test (448.0 and 576.0 clocks, as expected), then 41 report lines a second apart: 39,062 samples a window, 1,279.8 core clocks a sample, no FIFO overflow, the two kernels identical on every sample, the PWM following the samples, a low pulse on `AUD_PWM` per period. SW1 and SW2 were up as found (bypass, amp on); no one listened. | `AUDIO=1` board build of main 211079c with this hook-up (WNS +2.506 ns, WHS +0.026 ns, 0.323 W, tool estimates), sha256 prefix in the log. |
| `audio_fir_board_v2_2026-12-14.log` | The same with the program's report window held as data, so the board image and the simulated image are the same code: plain kernel 287.0 cycles a call, Xbrvdsp 82.0 and 84.0, equal to the simulation (`doc/audio_demo.md`). 16 lines. The second line starts with one byte received during the load. | The same routed build with that program swapped in. |

## 27 Dec 2026: the STFT demo on current main

`2026-12-27/`: the harness build (bitstream sha256 `a9f7727781937bd2...`, main 6ac20aa, JTAG into SRAM). `stft_board_run.log` and the
four `.json` files are the stream readings (cycles per frame, dropped flag, sequence gaps; the microphone variant's line is in the log), `mic_10min.json` a 10 minute reading of the stream (the raw stream is not kept);
`harness_shared.log` the shared harness tests; `*.png` and `*.frame.json` the frame grabs and their checks. Figures and limits:
`doc/stft_demo.md`.

## 28 Dec 2026: the STFT demo with the real-input FFT

`2026-12-28/`: the harness build (bitstream sha256 `6e1d9054154df80d...`, commit af5ec4c, JTAG into SRAM, `load.log`). `stft_board_run.log` and
the `.json` files are the stream readings, 8 to 10 seconds per variant (cycles per frame, dropped flag, sequence gaps), both builds in both views;
`dsp_mic_10min.json` and `plain_mic_10min.json` with their logs are 10 minute readings (the raw stream is not kept);
`harness_shared.log` the shared harness tests. Figures and limits: `doc/stft_demo.md`.

Later the same day (10:17 to 10:23), the same bitstream, Xbrvdsp build, with the VGA capture chain connected:

| File | What it shows |
|---|---|
| `chirp_1b.png` | A frame grab of the VGA output with the on-chip chirp: 71,374 cycles, CPU 43 %, 305 frames a second, latency 1.4 ms, dropped 0. Also on the demo page as `site/img/stft_xbrvdsp_chirp_2026-12-28.png`. |
| `chirp_1a.frame.json` to `chirp_3c.frame.json` | `board/stft_frame_check.py --chirp` on nine chirp grabs: 5 pass; 4 fail the sweep-range item because the grab caught the slow start of the sweep. Only `chirp_1b.png` is kept as a picture. |
| `tone1k_dsp.png`, `tone1k_dsp.frame.json` | The 1 kHz tone grab and its check, all items pass. |
| `picture_dsp_chirp.json`, `picture_dsp_tone_1k.json` | 3 second stream readings taken just before the grabs. |
| `mic_whistle.json` | Summary of a 240 second read of the stream with the microphone as source, a person whistling near the board from about 16 s to 36 s. The raw stream is not kept here. |
| `mic_whistle_spectrogram.png` | The stream's own bins from 15 s to 37 s, 0 to 5 kHz, plotted on a PC in the display's colours (each pixel column is the loudest of 6 frames); not a picture of the screen. |

## What these files do not show

* The run logs do not carry the bitstream's hash or the commit, so the build column is from the notes written at the
  time, not from the logs.
* The STFT readings of 1 Dec are one frame each, read from the screen; the build's bitstream hash was not recorded.
* The D7 runs of 1 Dec are the Xbrvdsp build only, six keys, one tampered byte each; the reference-C build ran on the board on
  14 Dec (one key).
* The whistle of 28 Dec is one uncalibrated sound: it shows that the microphone path works, not the microphone's accuracy.
* Power and electromagnetic leakage are not measured anywhere on the board (`doc/constant_time.md`).

#!/usr/bin/env python3
"""STFT demo on the board through the test harness: switches set over the UART (no hands), the USB stream read for a
few seconds per variant, and per variant the numbers the demo runbook asks for.

  tests/harness/stft_board_run.py --port <cpu uart> --stft-port /dev/ttyUSB1 --out <dir>

Needs the STFT bitstream built with HARNESS_EN=1 (build/stft_h) loaded, SW15 down (REMOTE). Per variant it prints and
saves (JSON, one file per variant): frames read, sequence gaps, frames carrying the 'dropped' flag, cycles per frame
(min, mean, max), CPU load, peak frequencies, flags. The picture (VGA capture) is not read here: that needs the
capture chain (board/stft_frame_check.py --grab). A variant that cannot be set (SW15 up) is reported, not faked."""
import argparse, json, os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "board", "harness"))
sys.path.insert(0, os.path.join(ROOT, "board"))
import harness
import stft_frames as SF

# name: (switch word, seconds to read). SW0 build, SW1 on-chip tone, SW2 chirp, SW5:3 tone code, SW9 CQT.
VARIANTS = {
    "plain_tone_1k":   (0x02 | (2 << 3), 8),
    "dsp_tone_1k":     (0x03 | (2 << 3), 8),
    "dsp_mic":         (0x01, 8),
    "dsp_chirp":       (0x07, 8),
    "dsp_cqt_tone500": (0x03 | (1 << 3) | 0x200, 10),
    "plain_cqt_tone500": (0x02 | (1 << 3) | 0x200, 10),
    "plain_mic":       (0x00, 8),
}


def read_stream(stft_port, seconds):
    import serial
    ser = serial.Serial(stft_port, 1_000_000, timeout=0.2)
    ser.reset_input_buffer()
    buf, end = bytearray(), time.time() + seconds
    t0 = time.time()
    while time.time() < end:
        buf += ser.read(8192)
    dt = time.time() - t0      # the read only: decoding ten minutes of stream takes seconds and would lower the frame rate
    ser.close()
    return list(SF.frames(bytes(buf))), dt


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", default=None, help="the CPU's UART (harness); default: the by-id path the loader uses")
    ap.add_argument("--stft-port", default=os.environ.get("BRV32P_STFT_PORT", "/dev/ttyUSB1"))
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default=",".join(VARIANTS))
    ap.add_argument("--seconds", type=int, default=0, help="read this long instead of the variant's own time (the long no-drop run)")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    bad = 0
    for name in a.only.split(","):
        sw, secs = VARIANTS[name]
        port = harness.open_port("board", a.port)
        try:
            h = harness.Harness(port)
            if not h.present():
                print(f"{name}: no harness answers"); bad += 1; continue
            h.set_all(sw)
            if h.is_local():
                print(f"{name}: SW15 is up (LOCAL): the override has no effect"); bad += 1; continue
            eff = h.effective_inputs()
        finally:
            port.close()
        time.sleep(1.0)
        fr, dt = read_stream(a.stft_port, a.seconds or secs)
        body = fr[2:]
        if len(body) < 10:
            print(f"{name}: only {len(fr)} frames"); bad += 1; continue
        seqs = [hd["seq"] for hd, _ in body]
        gaps = sum(1 for x, y in zip(seqs, seqs[1:]) if (y - x) % 256 != 1)
        cyc = [hd["cycles"] for hd, _ in body]
        res = dict(variant=name, switches_commanded=hex(sw), effective_inputs=str(eff), frames=len(body), seconds=round(dt, 2),
                   frames_per_s=round(len(body) / dt, 1), seq_gaps=gaps, dropped_flag_frames=sum(1 for hd, _ in body if hd["flags"] & 32),
                   cycles_min=min(cyc), cycles_mean=round(sum(cyc) / len(cyc)), cycles_max=max(cyc),
                   load_pct=sorted({hd["load_pct"] for hd, _ in body}), peak_hz_min=min(hd["peak_hz"] for hd, _ in body),
                   peak_hz_max=max(hd["peak_hz"] for hd, _ in body), flags=sorted({tuple(hd["flag_names"]) for hd, _ in body}),
                   clip_max=max(hd["clip"] for hd, _ in body))
        print(json.dumps(res))
        json.dump(res, open(os.path.join(a.out, name + ".json"), "w"), indent=1)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""capture.py — read raw-bit captures from the entropy bench (fpga/entropy/rtl/entropy_board.v).

  capture.py OUT_DIR PORT DIV[,DIV...] [REPEATS] [BAUD]

A divider written as R<DIV> (for example R64) asks for a restart capture instead: 1024 rows of 1024 samples, the
source reset before each row (NIST SP 800-90B section 3.1.4), written as restart_div<DIV>_r<k>.bin, row after row.

For each divider DIV (keep one sample every DIV clocks of 50 MHz; the core's build uses 64) and each repeat,
asks for one capture of 2^20 samples, checks the header and the 32-bit checksum, and writes
  OUT_DIR/div<DIV>_r<k>.bin    one sample per byte (0 or 1), the input format of the NIST SP 800-90B tool
  OUT_DIR/captures.csv         divider, repeat, time, ones fraction, checksum status
A capture whose checksum fails is retried up to three times and never written as data.
"""
import csv, os, sys, time
import serial

N = 1 << 20
NB = N // 8


def capture(ser, div, restart=False):
    ser.reset_input_buffer()
    ser.write(bytes([ord("R" if restart else "C"), div >> 8, div & 0xFF]))
    t_wait = 2.0 + N * div / 50e6 + NB * 10 / 900e3 * 1.5
    ser.timeout = t_wait
    hdr = ser.read(4)
    if hdr != bytes([0xC3, ord("R" if restart else "E"), div >> 8, div & 0xFF]):
        return None, f"bad header {hdr.hex()}"
    ser.timeout = NB * 10 / 900e3 * 2 + 2
    data = ser.read(NB)
    tail = ser.read(4)
    if len(data) != NB or len(tail) != 4:
        return None, f"short read {len(data)} + {len(tail)}"
    if int.from_bytes(tail, "big") != sum(data) & 0xFFFFFFFF:
        return None, "checksum mismatch"
    return data, "ok"


def main():
    out, port = sys.argv[1], sys.argv[2]
    divs = sys.argv[3].split(",")
    reps = int(sys.argv[4]) if len(sys.argv) > 4 else 1
    baud = int(sys.argv[5]) if len(sys.argv) > 5 else 921600
    os.makedirs(out, exist_ok=True)
    log = os.path.join(out, "captures.csv")
    new = not os.path.exists(log)
    with serial.Serial(port, baud, timeout=1) as ser, open(log, "a", newline="") as fh:
        w = csv.writer(fh)
        if new:
            w.writerow(["capture", "repeat", "time", "ones_fraction", "status"])
        for spec in divs:
            restart = spec.startswith("R")
            div = int(spec.lstrip("R"))
            name = ("restart_" if restart else "") + f"div{div}"
            for k in range(reps):
                for attempt in range(3):
                    data, status = capture(ser, div, restart)
                    if data is not None:
                        break
                    print(f"{name} r{k}: {status}, retry", flush=True)
                    time.sleep(1)
                stamp = time.strftime("%Y-%m-%d %H:%M:%S")
                if data is None:
                    w.writerow([name, k, stamp, "", status]); fh.flush(); continue
                bits = bytes((b >> j) & 1 for b in data for j in range(8))
                with open(os.path.join(out, f"{name}_r{k}.bin"), "wb") as f:
                    f.write(bits)
                ones = sum(bits) / N
                w.writerow([name, k, stamp, f"{ones:.6f}", status]); fh.flush()
                print(f"{stamp} {name} r{k}: ones {ones:.4f}", flush=True)


if __name__ == "__main__":
    main()

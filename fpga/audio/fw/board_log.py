#!/usr/bin/env python3
"""board_log.py — read the FIR audio board program's UART lines (115200 baud) for a while and print them with the
host's time: fpga/audio/fw/board_log.py [--port P] [--seconds 30]. Opened before the JTAG load, it also catches the
banner and the PWM self-test line, which the program sends once at start. Needs pyserial."""
import argparse
import time

import serial

DEFAULT_PORT = "/dev/serial/by-id/usb-Digilent_Digilent_USB_Device_210292AE3B73-if01-port0"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--port", default=DEFAULT_PORT)
    ap.add_argument("--seconds", type=float, default=30.0)
    a = ap.parse_args()
    end = time.time() + a.seconds
    with serial.Serial(a.port, 115200, timeout=0.5) as s:
        buf = b""
        while time.time() < end:
            buf += s.read(256)
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                print(time.strftime("%H:%M:%S ") + line.decode("ascii", "replace").rstrip("\r"), flush=True)


if __name__ == "__main__":
    main()

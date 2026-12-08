"""UART bench (clocked): the four registers, the transmitter's 8N1 frame, the receiver (start-bit check, sampling in
the middle of each bit, stop-bit check, valid and overrun status, the read of the receive register that clears
valid) and the divider, against a cycle model (REQ-MEM-4). The divider is set small (2 to 11) so that frames take
tens of cycles; the serial input carries good frames, frames with a low stop bit, glitches shorter than half a bit,
and frames back to back, so that overrun, the read that clears valid and the dropped writes meet often."""
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge, Timer

from bench_util import Cover

CLK_DIV_RESET = 867
IDLE, START, DATA, STOP = 0, 1, 2, 3
PHASE = 6000
DIVS = [4, 7, 2, 11, 5, 3]
RD_PROB = [0.45, 0.01, 0.45, 0.03, 0.45, 0.05]     # a rarely read receive register lets frames pile up: overrun


class Model:
    def __init__(self):
        self.clk_div = CLK_DIV_RESET
        self.meta = self.sync = 1
        self.tx_state, self.tx_shift, self.tx_bit, self.tx_cnt, self.tx_busy, self.tx = IDLE, 0, 0, 0, 0, 1
        self.rx_state, self.rx_shift, self.rx_data, self.rx_bit, self.rx_cnt, self.valid, self.overrun = IDLE, 0, 0, 0, 0, 0, 0

    def comb(self, i):
        w = (i["addr"] >> 2) & 3
        r = 0
        if i["rd_en"]:
            r = [0, self.rx_data, (self.overrun << 2) | (self.valid << 1) | self.tx_busy, self.clk_div][w]
        return {"rdata": r, "irq": self.valid, "uart_tx": self.tx}

    def step(self, i, ev):
        """Advance one clock; ev collects coverage events."""
        w = (i["addr"] >> 2) & 3
        wr, rd = i["wr_en"], i["rd_en"]
        n = dict(tx_state=self.tx_state, tx_shift=self.tx_shift, tx_bit=self.tx_bit, tx_cnt=self.tx_cnt, tx_busy=self.tx_busy, tx=self.tx,
                 rx_state=self.rx_state, rx_shift=self.rx_shift, rx_data=self.rx_data, rx_bit=self.rx_bit, rx_cnt=self.rx_cnt,
                 valid=self.valid, overrun=self.overrun, clk_div=self.clk_div)
        d = self.clk_div
        # transmitter
        if self.tx_state == IDLE:
            n["tx"] = 1
            if wr and w == 0:
                n.update(tx_shift=i["wdata"] & 0xFF, tx_busy=1, tx_state=START, tx_cnt=d)
                ev.append("tx_start")
        elif self.tx_state == START:
            n["tx"] = 0
            if self.tx_cnt == 0: n.update(tx_cnt=d, tx_bit=0, tx_state=DATA)
            else: n["tx_cnt"] = self.tx_cnt - 1
        elif self.tx_state == DATA:
            n["tx"] = self.tx_shift & 1
            if self.tx_cnt == 0:
                n.update(tx_cnt=d, tx_shift=self.tx_shift >> 1)
                if self.tx_bit == 7: n["tx_state"] = STOP
                else: n["tx_bit"] = self.tx_bit + 1
            else: n["tx_cnt"] = self.tx_cnt - 1
        else:
            n["tx"] = 1
            if self.tx_cnt == 0: n.update(tx_busy=0, tx_state=IDLE); ev.append("tx_done")
            else: n["tx_cnt"] = self.tx_cnt - 1
        if wr and w == 0 and self.tx_state != IDLE: ev.append("tx_write_dropped_busy")
        # receiver
        if rd and w == 1:
            n["valid"] = 0
            if self.valid: ev.append("rx_read_clears_valid")
        if self.rx_state == IDLE:
            if not self.sync: n.update(rx_cnt=d >> 1, rx_state=START)
        elif self.rx_state == START:
            if self.rx_cnt == 0:
                if not self.sync: n.update(rx_cnt=d, rx_bit=0, rx_state=DATA)
                else: n["rx_state"] = IDLE; ev.append("rx_glitch_rejected")
            else: n["rx_cnt"] = self.rx_cnt - 1
        elif self.rx_state == DATA:
            if self.rx_cnt == 0:
                n.update(rx_cnt=d, rx_shift=(self.sync << 7) | (self.rx_shift >> 1))
                if self.rx_bit == 7: n["rx_state"] = STOP
                else: n["rx_bit"] = self.rx_bit + 1
            else: n["rx_cnt"] = self.rx_cnt - 1
        else:
            if self.rx_cnt == 0:
                if self.sync:
                    if self.valid: n["overrun"] = 1; ev.append("rx_overrun")
                    n.update(rx_data=self.rx_shift, valid=1)
                    ev.append("rx_good_frame")
                    if rd and w == 1: ev.append("rx_valid_set_in_read_clock")
                else:
                    ev.append("rx_framing_error_dropped")
                n["rx_state"] = IDLE
            else: n["rx_cnt"] = self.rx_cnt - 1
        if wr and w == 3:
            n["clk_div"] = i["wdata"] & 0xFFFF
            ev.append("div_write_same" if n["clk_div"] == self.clk_div else "div_write_changed")
        self.meta, self.sync = i["uart_rx"], self.meta
        self.tx_state, self.tx_shift, self.tx_bit, self.tx_cnt, self.tx_busy, self.tx = (n[k] for k in ("tx_state", "tx_shift", "tx_bit", "tx_cnt", "tx_busy", "tx"))
        self.rx_state, self.rx_shift, self.rx_data, self.rx_bit, self.rx_cnt, self.valid, self.overrun, self.clk_div = (
            n[k] for k in ("rx_state", "rx_shift", "rx_data", "rx_bit", "rx_cnt", "valid", "overrun", "clk_div"))


def serial_input(rnd, total):
    """The uart_rx waveform for the whole run: per phase, frames at that phase's bit period."""
    rx = [1] * total
    for ph, div in enumerate(DIVS):
        t = ph * PHASE + 60
        end = (ph + 1) * PHASE - 400
        T = div + 1
        while t < end:
            kind = rnd.choices(["good", "good", "good", "stopbad", "glitch"], k=1)[0]
            if kind == "glitch":
                length = rnd.randint(1, max(1, T // 2 - 1))
                for k in range(length): rx[t + k] = 0
                t += length + rnd.randint(2, 6) * T
                continue
            byte = rnd.choice([0x00, 0xFF, 0x55, 0xAA, 0x01, 0x80, rnd.randrange(256), rnd.randrange(256)])
            bits = [0] + [(byte >> b) & 1 for b in range(8)] + [1 if kind == "good" else 0]
            for k, b in enumerate(bits):
                for c in range(T): rx[t + k * T + c] = b
            t += 10 * T
            t += rnd.choice([0, 0, 1, 3, rnd.randint(5, 40) * T // 4, rnd.randint(2, 30) * T])
    return rx


@cocotb.test()
async def uart_reset_values(dut):
    """The documented reset values: the divider holds CLK_DIV_RESET, nothing is busy, valid or overrun, the line idles high."""
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    for s in ("rst_n", "addr", "wr_en", "rd_en", "wdata"):
        getattr(dut, s).value = 0
    dut.uart_rx.value = 1
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    want = {0: 0, 4: 0, 8: 0, 12: CLK_DIV_RESET}
    for a, v in want.items():
        dut.addr.value = a
        dut.rd_en.value = 1
        await Timer(1, "ns")
        assert int(dut.rdata.value) == v, f"reset value of register 0x{a:02X}: got {int(dut.rdata.value):#x}, want {v:#x}"
    assert int(dut.irq.value) == 0 and int(dut.uart_tx.value) == 1
    # the divider is writable over all 16 bits and reads back what was written
    await FallingEdge(dut.clk)
    dut.rd_en.value = 0
    dut.addr.value = 12
    dut.wdata.value = 0xA5C3_1234
    dut.wr_en.value = 1
    await FallingEdge(dut.clk)
    dut.wr_en.value = 0
    dut.rd_en.value = 1
    await Timer(1, "ns")
    assert int(dut.rdata.value) == 0x1234, f"divider reads {int(dut.rdata.value):#x} after a write of 0x1234 (bits above 15 ignored)"


@cocotb.test()
async def uart_random_against_model(dut):
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    cov = Cover("uart")
    cov.declare("tx", ["tx_start", "tx_done", "tx_write_dropped_busy", "tx_write_after_done", "tx_zero_byte", "tx_ff_byte"])
    cov.declare("rx", ["rx_good_frame", "rx_framing_error_dropped", "rx_glitch_rejected", "rx_overrun", "rx_read_clears_valid",
                       "rx_valid_set_in_read_clock", "rx_byte_zero", "rx_byte_ff", "frame_while_valid_unread"])
    cov.declare("regs", ["read_tx_zero", "read_rx", "read_status_busy", "read_status_valid", "read_status_overrun", "read_div",
                         "div_write_changed", "div_write_same", "write_unused", "high_addr_bits_ignored", "div_upper_bits_ignored", "irq_high"])
    m = Model()
    total = PHASE * len(DIVS)
    rnd = random.Random(41)
    rx = serial_input(rnd, total + 8)
    for s in ("rst_n", "addr", "wr_en", "rd_en", "wdata"):
        getattr(dut, s).value = 0
    dut.uart_rx.value = 1
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    since_done = 99
    for cyc in range(total):
        div = DIVS[cyc // PHASE]
        if cyc and cyc % PHASE == 0:             # reset between phases: the overrun status never clears otherwise
            dut.rst_n.value = 0
            await RisingEdge(dut.clk)
            await FallingEdge(dut.clk)
            dut.rst_n.value = 1
            m = Model()
        if cyc % PHASE == 2:
            i = {"addr": 12, "wr_en": 1, "rd_en": 0, "wdata": div}
        else:
            w = rnd.choice([0, 1, 2, 2, 2, 3, 1])
            a = (w << 2) | rnd.randrange(4)
            if rnd.random() < 0.15: a |= 0xF0 & rnd.getrandbits(8)       # address bits above [3:2] are not decoded
            wr = int(rnd.random() < 0.05)
            if wr:
                w = rnd.choice([0, 0, 0, 0, 1, 2, 3])
                a = (w << 2) | rnd.randrange(4) | (0xF0 & rnd.getrandbits(8) if rnd.random() < 0.15 else 0)
            if wr and w == 3: wd = div | (rnd.getrandbits(16) << 16)        # the same divider, with garbage above bit 15
            elif wr and w == 0: wd = rnd.choice([0, 0xFF, rnd.getrandbits(8), rnd.getrandbits(32)])
            else: wd = rnd.getrandbits(32)
            i = {"addr": a, "wr_en": wr, "rd_en": int(rnd.random() < RD_PROB[cyc // PHASE]), "wdata": wd}
        i["uart_rx"] = rx[cyc]
        for k, v in i.items():
            getattr(dut, k).value = v
        await Timer(1, "ns")
        want = m.comb(i)
        got = {k: int(getattr(dut, k).value) for k in want}
        assert got == want, f"cycle {cyc}: inputs {i}\n got {got}\nwant {want}"
        w = (i["addr"] >> 2) & 3
        if i["rd_en"]:
            if w == 0: cov.hit("regs", "read_tx_zero")
            if w == 1: cov.hit("regs", "read_rx")
            if w == 2 and m.tx_busy: cov.hit("regs", "read_status_busy")
            if w == 2 and m.valid: cov.hit("regs", "read_status_valid")
            if w == 2 and m.overrun: cov.hit("regs", "read_status_overrun")
            if w == 3: cov.hit("regs", "read_div")
            if i["addr"] & 0xF0: cov.hit("regs", "high_addr_bits_ignored")
        if i["wr_en"] and w in (1, 2): cov.hit("regs", "write_unused")
        if i["wr_en"] and w == 3 and (i["wdata"] >> 16): cov.hit("regs", "div_upper_bits_ignored")
        if m.valid: cov.hit("regs", "irq_high")
        if i["wr_en"] and w == 0 and m.tx_state == IDLE:
            if i["wdata"] & 0xFF == 0: cov.hit("tx", "tx_zero_byte")
            if i["wdata"] & 0xFF == 0xFF: cov.hit("tx", "tx_ff_byte")
            if since_done <= 2: cov.hit("tx", "tx_write_after_done")
        pre_valid, pre_state, pre_shift = m.valid, m.rx_state, m.rx_shift
        ev = []
        m.step(i, ev)
        since_done = 0 if "tx_done" in ev else since_done + 1
        for e in ev:
            if e in cov.hits["tx"]: cov.hit("tx", e)
            elif e in cov.hits["rx"]: cov.hit("rx", e)
            elif e in cov.hits["regs"]: cov.hit("regs", e)
            if e == "rx_good_frame":
                if m.rx_data == 0: cov.hit("rx", "rx_byte_zero")
                if m.rx_data == 0xFF: cov.hit("rx", "rx_byte_ff")
                if pre_valid: cov.hit("rx", "frame_while_valid_unread")
        await RisingEdge(dut.clk)
        await FallingEdge(dut.clk)
    cov.close()

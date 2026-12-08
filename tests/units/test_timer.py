"""Timer bench (clocked): the five registers, the prescaler, the count and compare match, auto-reload and the
write-1-to-clear match flag that is the interrupt line, against a cycle model (REQ-MEM-4). Small prescaler and compare
values, and counts written close to the compare value, so that matches, reloads, clears and writes meet often.

A write that clears the match flag in the same clock in which the count reaches the compare value is in the stimulus:
the new match wins and the flag stays set (set wins, as in the GPIO, fixed 6 Dec 2026, REQ-INT-4). Before 8 Dec 2026
the clear was the later assignment and that match was lost; timer_clear_same_clock_as_match is the directed test."""
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge, Timer

from bench_util import Cover

M = 0xFFFFFFFF


class Model:
    def __init__(self):
        self.enable = self.auto = 0
        self.prescaler = 0
        self.compare = M
        self.count = 0
        self.pre = 0
        self.match = 0

    def tick(self):
        return int(self.enable and self.pre == self.prescaler)

    def comb(self, i):
        regs = [(self.auto << 1) | self.enable, self.prescaler, self.compare, self.count, self.match, 0, 0, 0]
        return {"rdata": regs[(i["addr"] >> 2) & 7] if i["rd_en"] else 0, "irq": self.match}

    def step(self, i):
        tick = self.tick()
        enable, auto, pre, count, match = self.enable, self.auto, self.pre, self.count, self.match
        prescaler, compare = self.prescaler, self.compare
        if enable:
            pre = 0 if self.pre >= self.prescaler else self.pre + 1
        if tick:
            if self.count >= self.compare:
                match = 1
                count = 0 if self.auto else self.count
            else:
                count = (self.count + 1) & M
        if i["wr_en"]:
            a = (i["addr"] >> 2) & 7
            if a == 0: auto, enable = (i["wdata"] >> 1) & 1, i["wdata"] & 1
            elif a == 1: prescaler = i["wdata"]
            elif a == 2: compare = i["wdata"]
            elif a == 3: count = i["wdata"]
            elif a == 4: match = (self.match & ~i["wdata"] & 1) | (1 if (tick and self.count >= self.compare) else 0)
        self.enable, self.auto, self.pre, self.count, self.match = enable, auto, pre, count, match
        self.prescaler, self.compare = prescaler, compare
        return tick


@cocotb.test()
async def timer_reset_values(dut):
    """The documented reset values, read through the bus right after reset."""
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    for s in ("rst_n", "addr", "wr_en", "rd_en", "wdata"):
        getattr(dut, s).value = 0
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    want = {0: 0, 4: 0, 8: M, 12: 0, 16: 0}
    for a, v in want.items():
        dut.addr.value = a
        dut.rd_en.value = 1
        await Timer(1, "ns")
        assert int(dut.rdata.value) == v, f"reset value of register 0x{a:02X}: got {int(dut.rdata.value):#x}, want {v:#x}"
        assert int(dut.irq.value) == 0
    for _ in range(40):                                  # disabled: the count does not move
        await RisingEdge(dut.clk)
    dut.addr.value = 12
    await Timer(1, "ns")
    assert int(dut.rdata.value) == 0


@cocotb.test()
async def timer_clear_same_clock_as_match(dut):
    """A write of 1 to the status register in the very clock in which the count reaches the compare value must not lose
    that match: the flag stays set (and, with the flag already set, stays set too)."""
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    for s in ("rst_n", "addr", "wr_en", "rd_en", "wdata"):
        getattr(dut, s).value = 0
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1

    async def write(a, v):
        dut.addr.value, dut.wdata.value, dut.wr_en.value = a, v, 1
        await RisingEdge(dut.clk)
        await FallingEdge(dut.clk)
        dut.wr_en.value = 0

    await write(4, 0)          # prescaler 0: a tick every clock
    await write(8, 3)          # compare 3
    await write(12, 2)         # count 2
    await write(0, 1)          # enable; the count goes 2 -> 3 on the first clock after this write
    await FallingEdge(dut.clk)
    # count is now 3 = compare, so the next clock is the match clock; clear the flag in that same clock
    assert int(dut.count.value) == 3 and int(dut.irq.value) == 0
    dut.addr.value, dut.wdata.value, dut.wr_en.value = 16, 1, 1
    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.wr_en.value = 0
    assert int(dut.irq.value) == 1, "a clear in the clock of a new match lost the match"
    # a clear one clock later (no match in that clock if the count was held and tick still active) is the usual case:
    # with no auto-reload the count stays at the compare value, so every clock matches; disable first, then clear
    await write(0, 0)
    await write(16, 1)
    assert int(dut.irq.value) == 0, "a clear with no match in that clock must clear"


@cocotb.test()
async def timer_random_against_model(dut):
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    cov = Cover("timer")
    cov.declare("count", ["match_no_reload", "match_auto_reload", "tick_with_prescaler", "prescaler_wrap_when_lowered", "count_written_near_compare",
                          "count_above_compare", "disabled_holds_count", "match_after_reload", "match_repeats_without_clear"])
    cov.declare("flag", ["clear_one", "write_zero_keeps", "clear_when_clear", "irq_high", "flag_cleared_by_write", "write_unused_bits_ignored", "clear_same_clock_as_match"])
    cov.declare("regs", ["read_ctrl", "read_prescale", "read_cmp", "read_cnt", "read_stat", "read_unused", "write_ctrl", "write_prescale",
                         "write_cmp", "write_cnt", "write_stat", "write_unused", "high_addr_bits_ignored", "ctrl_upper_bits_ignored"])
    m = Model()
    for s in ("rst_n", "addr", "wr_en", "rd_en", "wdata"):
        getattr(dut, s).value = 0
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    rnd = random.Random(31)
    for cyc in range(30000):
        a = rnd.choice([0, 4, 8, 12, 16, 16, 12, 20, 24, 28]) | rnd.randrange(4)
        if rnd.random() < 0.1:
            a |= 0xE0 & rnd.getrandbits(8)                # address bits above [4:2] are not decoded
        wr = int(rnd.random() < 0.2)
        rd = int(rnd.random() < 0.5)
        w = (a >> 2) & 7
        if w == 0: wd = rnd.choice([0, 1, 2, 3, 3, 3, rnd.getrandbits(32)])
        elif w == 1: wd = rnd.choice([0, 0, 1, 2, 3, rnd.getrandbits(32)])
        elif w == 2: wd = rnd.choice([0, 1, 2, 5, 9, 17, M, rnd.randrange(30), m.count + rnd.randrange(3) if m.count < 1000 else 3])
        elif w == 3: wd = rnd.choice([0, 0, 0, max(0, m.compare - 1) if m.compare < 1000 else 4, m.compare if m.compare < 1000 else 2, rnd.randrange(30), M])
        else: wd = rnd.choice([1, 1, 1, 0, 2, rnd.getrandbits(32) | 1, rnd.getrandbits(32) & ~1])
        i = {"addr": a, "wr_en": wr, "rd_en": rd, "wdata": wd & M}
        for k, v in i.items():
            getattr(dut, k).value = v
        await Timer(1, "ns")
        want = m.comb(i)
        got = {k: int(getattr(dut, k).value) for k in want}
        assert got == want, f"cycle {cyc}: inputs {i}\n got {got}\nwant {want}"
        # coverage, from the model's state before the clock
        if rd: cov.hit("regs", ["read_ctrl", "read_prescale", "read_cmp", "read_cnt", "read_stat", "read_unused", "read_unused", "read_unused"][w])
        if i["wr_en"]: cov.hit("regs", ["write_ctrl", "write_prescale", "write_cmp", "write_cnt", "write_stat", "write_unused", "write_unused", "write_unused"][w])
        if rd and (a & 0xE0): cov.hit("regs", "high_addr_bits_ignored")
        if i["wr_en"] and w == 0 and (i["wdata"] >> 2): cov.hit("regs", "ctrl_upper_bits_ignored")
        tick = m.tick()
        if tick and m.count >= m.compare:
            cov.hit("count", "match_auto_reload" if m.auto else "match_no_reload")
            if m.match: cov.hit("count", "match_repeats_without_clear")
            if m.count == 0 and m.auto: cov.hit("count", "match_after_reload")
        if tick and m.prescaler > 0: cov.hit("count", "tick_with_prescaler")
        if m.enable and m.pre > m.prescaler: cov.hit("count", "prescaler_wrap_when_lowered")
        if i["wr_en"] and w == 3 and m.compare - 3 <= i["wdata"] <= m.compare: cov.hit("count", "count_written_near_compare")
        if m.count > m.compare and tick: cov.hit("count", "count_above_compare")
        if not m.enable and m.count and not i["wr_en"]: cov.hit("count", "disabled_holds_count")
        if i["wr_en"] and w == 4:
            if m.match and (i["wdata"] & 1): cov.hit("flag", "clear_one")
            if m.match and not (i["wdata"] & 1): cov.hit("flag", "write_zero_keeps")
            if not m.match and (i["wdata"] & 1): cov.hit("flag", "clear_when_clear")
            if i["wdata"] >> 1: cov.hit("flag", "write_unused_bits_ignored")
            if (i["wdata"] & 1) and tick and m.count >= m.compare: cov.hit("flag", "clear_same_clock_as_match")
        if m.match: cov.hit("flag", "irq_high")
        was = m.match
        m.step(i)
        if was and not m.match: cov.hit("flag", "flag_cleared_by_write")
        await RisingEdge(dut.clk)
        await FallingEdge(dut.clk)
    cov.close()

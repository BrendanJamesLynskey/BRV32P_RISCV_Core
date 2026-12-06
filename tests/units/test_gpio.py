"""GPIO bench (clocked): the registers, the two-flop synchroniser, the rising-edge interrupt with its enable and
write-1-to-clear status, and the outputs, against a cycle model. Inputs change a few low bits at a time so that
edges, enables and clears meet often, including an edge in the same clock as a clear (REQ-INT-4)."""
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge, Timer

from bench_util import Cover

M = 0xFFFFFFFF


class Model:
    def __init__(self):
        self.meta = self.sync = self.prev = 0
        self.out = self.dir = self.en = self.stat = 0

    def comb(self, i):
        regs = [self.out, self.sync, self.dir, self.en, self.stat, 0, 0, 0]
        return {"rdata": regs[(i["addr"] >> 2) & 7] if i["rd_en"] else 0,
                "gpio_out": self.out & self.dir,
                "irq": int((self.stat & self.en) != 0)}

    def step(self, i):
        edge = self.sync & ~self.prev & M
        stat = self.stat | (edge & self.en)
        out, dr, en = self.out, self.dir, self.en
        if i["wr_en"]:
            a = (i["addr"] >> 2) & 7
            if a == 0: out = i["wdata"]
            elif a == 2: dr = i["wdata"]
            elif a == 3: en = i["wdata"]
            elif a == 4: stat = (self.stat & ~i["wdata"] & M) | (edge & self.en)
        self.prev, self.sync, self.meta = self.sync, self.meta, i["gpio_in"]
        self.out, self.dir, self.en, self.stat = out, dr, en, stat
        return edge


@cocotb.test()
async def gpio_random_against_model(dut):
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start())
    cov = Cover("gpio")
    cov.declare("irq", ["edge_sets_status", "edge_while_disabled", "falling_edge_ignored", "clear_one_bit",
                        "edge_in_clear_clock_other_bit", "edge_in_clear_clock_same_bit", "irq_high", "status_but_disabled"])
    cov.declare("regs", ["read_out", "read_in", "read_dir", "read_en", "read_stat", "read_unused", "write_out", "write_dir",
                         "write_en", "write_unused"])
    m = Model()
    for s in ("rst_n", "addr", "wr_en", "rd_en", "wdata", "gpio_in"):
        getattr(dut, s).value = 0
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    rnd = random.Random(23)
    gin = 0
    for cyc in range(30000):
        if rnd.random() < 0.3:
            gin ^= 1 << rnd.choice([0, 0, 1, 1, 2, 3, 31])
        a = rnd.choice([0, 4, 8, 12, 16, 16, 16, 20, 28]) | rnd.randrange(4)
        wr = int(rnd.random() < 0.25)
        rd = int(rnd.random() < 0.5)
        wd = rnd.choice([rnd.getrandbits(32), rnd.getrandbits(4), 1 << rnd.randrange(4), 0xF])
        i = {"addr": a, "wr_en": wr, "rd_en": rd, "wdata": wd, "gpio_in": gin}
        for k, v in i.items():
            getattr(dut, k).value = v
        await Timer(1, "ns")
        want = m.comb(i)
        got = {k: int(getattr(dut, k).value) for k in want}
        assert got == want, f"cycle {cyc}: inputs {i}\n got {got}\nwant {want}"
        # coverage, from the model's state before the clock
        edge = m.sync & ~m.prev & M
        fall = ~m.sync & m.prev & M
        w = (a >> 2) & 7
        if rd: cov.hit("regs", ["read_out", "read_in", "read_dir", "read_en", "read_stat", "read_unused", "read_unused", "read_unused"][w])
        if wr and w != 4: cov.hit("regs", {0: "write_out", 2: "write_dir", 3: "write_en"}.get(w, "write_unused"))
        if edge & m.en: cov.hit("irq", "edge_sets_status")
        if edge & ~m.en & M: cov.hit("irq", "edge_while_disabled")
        if fall & m.en: cov.hit("irq", "falling_edge_ignored")
        if wr and w == 4 and (m.stat & wd):
            cov.hit("irq", "clear_one_bit")
            if edge & m.en & ~wd & M: cov.hit("irq", "edge_in_clear_clock_other_bit")
            if edge & m.en & wd: cov.hit("irq", "edge_in_clear_clock_same_bit")
        if want["irq"]: cov.hit("irq", "irq_high")
        if m.stat and not (m.stat & m.en): cov.hit("irq", "status_but_disabled")
        m.step(i)
        await RisingEdge(dut.clk)
        await FallingEdge(dut.clk)
    cov.close()

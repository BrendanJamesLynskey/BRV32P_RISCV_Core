"""Seeded faults in the RTL for the directed tests (REQ-VER-4): each removes or breaks one behaviour that a directed
test exists to check. run_core_mutants.py applies each to a copy of the RTL and runs the directed tests in lockstep with
Spike; a mutant is killed when at least one directed test fails. Each entry: id, file (under rtl/), old text, new text,
what it breaks. The old text must occur exactly `count` times (default 1); every occurrence is replaced, as one fault.
A mutant of the mispredict expression has count 2: the design's branch_mispredict_ex and the simulation-only reference
branch_mispredict_ref carry the same text, and the reference self-check (MISPREDICT MISMATCH) would otherwise be the
test that kills it, which hides whether a directed test catches the fault."""
M = []


def add(mid, f, old, new, note, count=1):
    M.append(dict(id=mid, file=f, old=old, new=new, note=note, count=count))


C, S, D = "core/brv32p_core.v", "core/csr.v", "core/decoder.v"
add("fencei_no_invalidate", C, "assign icache_invalidate = fencei_take;", "assign icache_invalidate = 1'b0;",
    "FENCE.I does not invalidate the I-cache: stale code runs after a patch")
add("misaligned_word_no_trap", C, "(ctrl_ex[`CTRL_MEM_WIDTH] == 2'd2 && mem_addr_ex[1:0] != 2'b00));", "(1'b0));",
    "a misaligned word load or store does not trap")
add("trap_pc_always_ex", C, ".trap_pc       (exc_mem ? pc_mem : pc_ex),", ".trap_pc       (pc_ex),",
    "an exception raised in MEM records the next instruction's PC in mepc")
add("div_guard_removed", C, "(!is_branch_or_jump && pred_taken_ex && !muldiv_busy));", "(!is_branch_or_jump && pred_taken_ex));",
    "a taken prediction for a divide flushes EX while the divide is in it (the board-soak bug); the guard is removed from the design expression and from the simulation-only reference, so a directed test, not the reference self-check, has to catch it", count=2)
add("no_interrupts", S, "assign irq_pending = mstatus[3] & |(mip & mie);", "assign irq_pending = 1'b0;",
    "no interrupt is ever taken")
add("mret_keeps_mie_clear", S, "mstatus[3] <= (csr_wr && csr_addr == CSR_MSTATUS) ? nv[7] : mstatus[7];", "mstatus[3] <= 1'b0;",
    "MRET does not restore MIE from MPIE")
add("mpp_reads_zero", S, "csr_rdata = mstatus | MSTATUS_MPP_M;", "csr_rdata = mstatus;",
    "mstatus.MPP reads 0 instead of 0b11 (the bug found by the unit benches)")
add("csr_never_illegal", D, "wire        csr_illegal = !csr_impl || (imm12[11:10] == 2'b11 && csr_writes);", "wire        csr_illegal = 1'b0;",
    "an unimplemented CSR, or a write to a read-only one, does not trap")
add("periph_cached", "cache/dcache.v", "wire uncached = (addr[31:28] == 4'h2);", "wire uncached = 1'b0;",
    "peripheral accesses go through the D-cache (a second read of the timer returns the cached value)")
add("hw_loop_never_back", "core/loop_unit.v", "assign loop_back = loop_end && (lc > 32'd1);", "assign loop_back = 1'b0;",
    "a hardware loop never branches back: its body runs once")
add("gpio_no_edge", "periph/gpio.v", "assign rising_edge = gpio_in_sync & ~gpio_in_prev;", "assign rising_edge = {WIDTH{1'b0}};",
    "a GPIO input edge never sets its interrupt status")

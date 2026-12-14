	// brief 18: added before the endmodule of riscv-formal's rvfi_unique_check.sv by tests/formal/run_subset.sh
	// METHOD=lemmas (the module's own text is not changed). Assertions, proved with the rest; nothing is assumed.
	// pf_cyc is joined to the testbench's cycle counter (cycle_reg) after flattening (Yosys connect, in the sby
	// script); an unjoined wire would be free and fail uq_cyc.
	//   uq_cyc:   fewer records have gone by than cycles (the order counter cannot wrap before the counter saturates)
	//   uq_found: once a record numbered insn_order has been seen outside the trigger cycle, the counter is past it
	//   uq_trig:  after the trigger cycle (where the checker assumes record insn_order), the counter is past
	//             insn_order and no other record with that number has been seen
	(* keep *) wire [7:0] pf_cyc;
	always @* begin
		if (!$initstate && pf_cyc != 8'hff) begin
			uq_cyc: assert (rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] < {56'd0, pf_cyc});
			if (found_other_insn)
				uq_found: assert (insn_order < rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64]);
			if (pf_cyc > `RISCV_FORMAL_TRIG_CYCLE)
				uq_trig: assert (!found_other_insn && insn_order < rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64]);
		end
	end
	// non-vacuity (mode cover only): the check cycle is reached after the trigger's record
	always @* if (check) uq_c_check: cover (rvfi_valid[`RISCV_FORMAL_CHANNEL_IDX]);

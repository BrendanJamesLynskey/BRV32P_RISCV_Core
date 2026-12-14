	// brief 18: added before the endmodule of riscv-formal's rvfi_causal_check.sv by tests/formal/run_subset.sh
	// METHOD=lemmas (the module's own text is not changed). Assertions, proved with the rest; nothing is assumed.
	// pf_cyc is joined to the testbench's cycle counter (cycle_reg) after flattening (Yosys connect, in the sby
	// script); an unjoined wire would be free and fail cs_cyc.
	//   cs_cyc:  fewer records have gone by than cycles (the order counter cannot wrap before the counter saturates)
	//   cs_link: once a record younger than insn_order has been seen (found_non_causal), the order counter is past
	//            insn_order, so record insn_order cannot come again
	(* keep *) wire [7:0] pf_cyc;
	always @* begin
		if (!$initstate && pf_cyc != 8'hff) begin
			cs_cyc: assert (rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] < {56'd0, pf_cyc});
			if (found_non_causal)
				cs_link: assert (insn_order < rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64]);
		end
	end
	// non-vacuity (mode cover only): the check cycle is reached with the checker's assumptions met
	always @* if (check) cs_c_check: cover (rvfi_valid[`RISCV_FORMAL_CHANNEL_IDX] && register_index != 0 &&
		register_index == rvfi_rd_addr[`RISCV_FORMAL_CHANNEL_IDX*5 +: 5] && insn_order == rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64]);

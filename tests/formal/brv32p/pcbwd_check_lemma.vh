	// brief 18: added before the endmodule of riscv-formal's rvfi_pc_bwd_check.sv by tests/formal/run_subset.sh
	// METHOD=lemmas (the module's own text is not changed). Assertions, proved with the rest; nothing is assumed.
	// pf_cyc is joined to the testbench's cycle counter (cycle_reg) after flattening (Yosys connect, in the sby
	// script); an unjoined wire would be free and fail pb_cyc.
	//   pb_cyc:  fewer records have gone by than cycles (the order counter cannot wrap before the counter saturates)
	//   pb_link: once record insn_order+1 has been seen (expect_pc_valid), the order counter is past it, so record
	//            insn_order cannot come again; at the check cycle the checker's assumption (the record there is
	//            insn_order) then leaves expect_pc_valid 0
	(* keep *) wire [7:0] pf_cyc;
	always @* begin
		if (!$initstate && pf_cyc != 8'hff) begin
			pb_cyc: assert (rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] < {56'd0, pf_cyc});
			if (expect_pc_valid)
				pb_link: assert (insn_order + 64'd1 < rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64]);
		end
	end
	// non-vacuity (mode cover only): the check cycle is reached with the checker's assumptions met
	always @* if (check) pb_c_check: cover (rvfi_valid[`RISCV_FORMAL_CHANNEL_IDX] && insn_order == rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64]);

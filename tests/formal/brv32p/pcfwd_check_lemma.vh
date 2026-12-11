	// brief 12: added before the endmodule of riscv-formal's rvfi_pc_fwd_check.sv by tests/formal/run_subset.sh
	// METHOD=lemmas (the module's own text is not changed). An assertion, proved with the rest: once the checker holds
	// the next pc of record insn_order-1 (expect_pc), and record insn_order has not yet gone by, that value is the core's
	// ghost (the next pc of the last record, pcfwd_props.vh). pf_core_g_* are joined to the core's ghost after
	// flattening (Yosys connect, in the sby script); an unconnected wire would be free and fail this assertion.
	(* keep *) wire [`RISCV_FORMAL_XLEN-1:0] pf_core_g_npc;
	(* keep *) wire pf_core_g_v;
	always @* begin
		if (expect_pc_valid && rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] == insn_order)
			pf_link: assert (pf_core_g_v && expect_pc == pf_core_g_npc);
	end

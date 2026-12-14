	// brief 18: added before the endmodule of riscv-formal's rvfi_reg_check.sv by tests/formal/run_subset.sh
	// METHOD=lemmas (the module's own text is not changed). Assertions, proved with the rest; nothing is assumed.
	// pf_cyc is joined to the testbench's cycle counter (cycle_reg) and pf_core_gv to the core's ghost rg_gv (the value
	// the records last wrote to register_index, reg_props.vh) after flattening (Yosys connect, in the sby script);
	// unjoined wires would be free and fail rc_cyc / rc_link.
	//   rc_cyc:  fewer records have gone by than cycles (the order counter cannot wrap before the counter saturates)
	//   rc_link: while no record numbered insn_order or later has gone by, the checker's shadow of register_index (once
	//            written) is the core's ghost
	(* keep *) wire [7:0] pf_cyc;
	(* keep *) wire [`RISCV_FORMAL_XLEN-1:0] pf_core_gv;
	always @* begin
		if (!$initstate && pf_cyc != 8'hff) begin
			rc_cyc: assert (rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] < {56'd0, pf_cyc});
			if (register_written && rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] <= insn_order)
				rc_link: assert (register_shadow == pf_core_gv);
		end
	end
	// non-vacuity (mode cover only): at the check cycle the record reads register_index after it was written
	always @* if (check) rc_c_check: cover (rvfi_valid[`RISCV_FORMAL_CHANNEL_IDX] && insn_order == rvfi_order[64*`RISCV_FORMAL_CHANNEL_IDX +: 64] &&
		register_written && register_index != 0 && register_index == rvfi_rs1_addr[`RISCV_FORMAL_CHANNEL_IDX*5 +: 5]);

// pcfwd_bp_props.vh: included at the end of branch_predictor.v under BRV32P_PCFWD_PROPS (brief 12); never in a build.
// Proved, not assumed: every BTB target has bit 0 clear (the core writes only aligned targets, pcfwd_props.vh), so a
// predicted target is a 16-bit aligned pc. A JALR's target check in EX (rs1 == pred - imm, or pred - imm + 1) relies on it.
generate
  for (g = 0; g < BTB_ENTRIES; g = g + 1) begin : g_pf_btb
    always @(*) if (rst_n) assert (!btb_target[g][0]);
  end
endgenerate

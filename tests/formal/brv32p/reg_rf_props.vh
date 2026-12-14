// reg_rf_props.vh: helper invariant for an unbounded proof of riscv-formal's reg check (brief 18).
// Included at the end of regfile.v under BRV32P_REG_PROPS; never defined in a build. An assertion, never an assumption.
// rg_r_rf and rg_gv_rf are joined (Yosys connect, in the sby script) to the core's rg_r (the checker's register_index)
// and rg_gv (the value the records last wrote to that register, reg_props.vh); unjoined they would be free and fail.
(* keep *) wire [4:0]  rg_r_rf;
(* keep *) wire [31:0] rg_gv_rf;
always @(*) if (rst_n && rg_r_rf != 5'd0) rg_rf: assert (regs[rg_r_rf] == rg_gv_rf);

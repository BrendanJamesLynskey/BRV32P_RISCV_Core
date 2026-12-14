// reg_props.vh: helper invariants for an unbounded proof of riscv-formal's reg check (brief 18).
// Included at the end of brv32p_core.v under BRV32P_REG_PROPS, after brv32p_rvfi.vh; never defined in a build.
// Every line here is an assertion (proved), never an assumption. tests/formal/run_subset.sh METHOD=lemmas uses it.
//
// The register is the checker's own register_index (rg_r, joined to it by Yosys connect in the sby script). The chain,
// for that register, from the youngest stage to the record:
//   - rg_gv, a ghost: the value the records have written to it (0 from reset, like the register file);
//   - the register file holds rg_gv (reg_rf_props.vh, in regfile.v);
//   - the value after the instruction in WB (t_wb) and after the one in MEM (t_mem), from the stage registers;
//   - an instruction in EX that reads it gets t_mem through forwarding (a division: the copy taken at its start);
//   - the instruction in MEM carries t_wb as its operand (rv1_mem / rv2_mem), and the record carries rg_gv.
(* keep *) wire [4:0] rg_r;

(* keep *) reg [31:0] rg_gv;     // the value the records last wrote to register rg_r (0 after reset)
(* keep *) reg        rg_wbok;   // WB holds an instruction that retires (it entered WB valid and without a trap)
(* keep *) reg        rg_cap;    // the division in EX has taken its operand copy (cap1, cap2)
always @(posedge clk) begin
  if (!rst_n) begin
    rg_gv <= 32'd0; rg_wbok <= 1'b0; rg_cap <= 1'b0;
  end else begin
    if (rvfi_valid && !rvfi_trap && rvfi_rd_addr == rg_r) rg_gv <= rvfi_rd_wdata;
    if (!mem_stall) rg_wbok <= valid_mem && !exc_mem;
    if ((flush_ex && !mem_stall) || (!stall_ex && !mem_stall)) rg_cap <= 1'b0;   // EX takes a new instruction or a bubble
    else if (muldiv_busy && !busy_q) rg_cap <= 1'b1;
  end
end

// the value of register rg_r after the instruction in WB, and after the one in MEM (as forwarded from there)
wire [31:0] rg_t_wb  = (rg_wbok && ctrl_wb[`CTRL_REG_WR] && rd_addr_wb == rg_r) ? wb_rd_data : rg_gv;
wire [31:0] rg_t_mem = (valid_mem && ctrl_mem[`CTRL_REG_WR] && rd_addr_mem == rg_r) ? ex_result_mem : rg_t_wb;
// a result MEM produces late (load, A, multiply, mq, CSR read): never forwarded from MEM
wire        rg_late  = ctrl_mem[`CTRL_MEM_RD] || mul_mem || mq_mem || ctrl_mem[`CTRL_WB_SEL] == WB_CSR;
wire        rg_hold  = valid_ex && div_ex && rg_cap;   // a division in EX past its first cycle: its operands are cap1/cap2

always @(*) if (rst_n) begin
  rg_z:    assert (rg_r != 5'd0 || rg_gv == 32'd0);
  rg_vwb:  assert (valid_wb == (rvfi_valid && !rvfi_trap) && (!valid_wb || rg_wbok));
  rg_fwd:  assert (fwd_rs1 == fwd_rs1_c && fwd_rs2 == fwd_rs2_c);
  // a bubble in ID or EX writes no register
  rg_bid:  assert (valid_id || !ctrl_id_eff[`CTRL_REG_WR] || rd_addr_id == 5'd0);
  rg_bex:  assert (valid_ex || !ctrl_ex[`CTRL_REG_WR] || rd_addr_ex == 5'd0);
  if (rg_r != 5'd0) begin
    // WB: an instruction that has retired while WB is held still forwards the value it wrote
    if (rg_wbok && !valid_wb && ctrl_wb[`CTRL_REG_WR] && rd_addr_wb == rg_r) rg_wb: assert (wb_rd_data == rg_gv);
    // the record: the source values are the register's value before it
    if (rvfi_valid && rvfi_rs1_addr == rg_r) rg_rec1: assert (rvfi_rs1_rdata == rg_gv);
    if (rvfi_valid && rvfi_rs2_addr == rg_r) rg_rec2: assert (rvfi_rs2_rdata == rg_gv);
    // MEM: the operands it carries are the value after the instruction in WB
    if (valid_mem && rs1a_mem == rg_r) rg_mem1: assert (rv1_mem == rg_t_wb);
    if (valid_mem && rs2a_mem == rg_r) rg_mem2: assert (rv2_mem == rg_t_wb);
    // EX: forwarding gives the value after the instruction in MEM (unless MEM traps: EX is then flushed)
    if (valid_ex && rs1_addr_ex == rg_r && !exc_mem && !rg_hold) rg_ex1: assert (rs1_fwd == rg_t_mem);
    if (valid_ex && rs2_addr_ex == rg_r && !exc_mem && !rg_hold) rg_ex2: assert (rs2_fwd == rg_t_mem);
    if (rg_hold && rs1_addr_ex == rg_r) rg_cap1: assert (cap1 == rg_t_mem);
    if (rg_hold && rs2_addr_ex == rg_r) rg_cap2: assert (cap2 == rg_t_mem);
    // a late result in MEM is never what an instruction in EX reads (the hazard unit's bubble)
    if (valid_ex && valid_mem && ctrl_mem[`CTRL_REG_WR] && rd_addr_mem == rg_r && (rs1_addr_ex == rg_r || rs2_addr_ex == rg_r))
      rg_haz: assert (!rg_late);
  end
  // copies of a held division: while a division waits in EX, MEM takes invalid copies of it (valid_mem 0); a copy
  // that reaches WB, or an instruction that trapped, is in WB without retiring. Such a copy names the division's rd,
  // and an instruction in EX that could forward from it finds the division itself in MEM first (or is the division)
  if (!valid_mem && ctrl_mem[`CTRL_REG_WR] && rd_addr_mem != 5'd0)
    rg_jm: assert (rg_hold && rd_addr_mem == rd_addr_ex && ctrl_mem == ctrl_ex);
  if (valid_ex && !rg_wbok && ctrl_wb[`CTRL_REG_WR] && rd_addr_wb != 5'd0)
    rg_jw: assert ((rg_hold && rd_addr_wb == rd_addr_ex) || (valid_mem && ctrl_mem[`CTRL_REG_WR] && rd_addr_mem == rd_addr_wb));
  // the divider is busy only for a division in EX; the copy belongs to the division in EX, taken in its first busy cycle
  if (muldiv_busy)                              rg_bsy:  assert (valid_ex && div_ex);
  if (rg_cap)                                   rg_capx: assert (valid_ex && div_ex);
  if (muldiv_busy && busy_q)                    rg_cap9: assert (rg_cap);
  // a division in EX that has not taken its copy is in its first cycle
  if (valid_ex && div_ex && !rg_cap) rg_cap0: assert (muldiv_busy && !busy_q);
end

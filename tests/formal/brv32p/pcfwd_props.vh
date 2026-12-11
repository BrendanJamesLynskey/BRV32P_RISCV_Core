// pcfwd_props.vh: helper invariants for an unbounded proof of riscv-formal's pc_fwd check (brief 12).
// Included at the end of brv32p_core.v under BRV32P_PCFWD_PROPS, after brv32p_rvfi.vh; never defined in a build.
// Every line here is an assertion (proved), never an assumption. tests/formal/run_subset.sh METHOD=lemmas uses it.
//
// The chain. Each instruction in flight has a pc, and each must be where the one before it said it would go:
//   - the youngest record (rvfi_valid) or, failing that, the last one (ghost pf_g_*) gives the expected pc of the
//     oldest instruction in flight (MEM, else EX, else ID, else the fetch pc), unless an interrupt was taken since
//     (intr_pend: that record is marked rvfi_intr, and pc_fwd does not check it);
//   - an instruction in MEM has resolved its next pc (npc_mem): the next valid instruction behind it starts there;
//   - an instruction in EX or ID has not: the next one behind it starts at its predicted next pc (pn_ex, pn_id);
//     a wrong prediction is found in EX and flushes everything behind it in the same cycle.
// The rest are the facts about unreachable states that k-induction needs to rule out.

// Ghost: the next pc the last record announced (rvfi_pc_wdata), and whether there was one since reset
(* keep *) reg        pf_g_v;
(* keep *) reg [31:0] pf_g_npc;
always @(posedge clk) begin
  if (!rst_n) pf_g_v <= 1'b0;
  else if (rvfi_valid) begin pf_g_v <= 1'b1; pf_g_npc <= rvfi_pc_wdata; end
end

wire        pf_e_v = rvfi_valid || pf_g_v;                    // an expected pc exists for the oldest instruction
wire [31:0] pf_e   = rvfi_valid ? rvfi_pc_wdata : pf_g_npc;   // ... and this is it
wire [31:0] pf_pn_id = pred_taken_id ? pred_target_id : pc_id + pc_inc_id;
wire [31:0] pf_pn_ex = pred_taken_ex ? pred_target_ex : pc_ex + pc_inc_ex;

// The instruction in ID and in EX decoded again from its stored encoding: what the stage registers were loaded
// from, so the stage's control bits, immediate and expanded form agree with its encoding (raw_*)
wire [31:0]        pf_x_id, pf_x_ex;
wire               pf_ill_id, pf_ill_ex;
wire [31:0]        pf_imm_ex;
wire [`CTRL_W-1:0] pf_ctrl_ex;
compressed_decoder pf_cdec_id (.instr_in(raw_id), .instr_out(pf_x_id), .is_compressed(), .illegal_c(pf_ill_id));
compressed_decoder pf_cdec_ex (.instr_in(raw_ex), .instr_out(pf_x_ex), .is_compressed(), .illegal_c(pf_ill_ex));
decoder pf_decx_ex (.instr(insn_ex), .rs1_addr(), .rs2_addr(), .rd_addr(), .imm(pf_imm_ex), .ctrl(pf_ctrl_ex));
reg [`CTRL_W-1:0] pf_ctrl_ill;
always @(*) begin pf_ctrl_ill = {`CTRL_W{1'b0}}; pf_ctrl_ill[`CTRL_ILLEGAL] = 1'b1; end

always @(*) if (rst_n) begin
  if (valid_id) pf_dc_id: assert (instr_id == pf_x_id && illegal_c_id == pf_ill_id);
  if (valid_ex) pf_dc_ex: assert (insn_ex == pf_x_ex && imm_ex == pf_imm_ex && ctrl_ex == (pf_ill_ex ? pf_ctrl_ill : pf_ctrl_ex));

  // P: the pc_fwd property on every pair of consecutive records
  if (rvfi_valid && pf_g_v && !rvfi_intr) pf_p: assert (rvfi_pc_rdata == pf_g_npc);

  // the oldest instruction in flight starts at the expected pc
  if (pf_e_v && !intr_pend) begin
    if (valid_mem)                                pf_old_mem: assert (pc_mem == pf_e);
    if (!valid_mem && valid_ex)                   pf_old_ex:  assert (pc_ex == pf_e);
    if (!valid_mem && !valid_ex && valid_id)      pf_old_id:  assert (pc_id == pf_e);
    if (!valid_mem && !valid_ex && !valid_id)     pf_old_if:  assert (pc_if == pf_e);
  end

  // MEM has resolved its next pc
  if (valid_mem && valid_ex)                      pf_mem_ex: assert (pc_ex == npc_mem);
  if (valid_mem && !valid_ex && valid_id)         pf_mem_id: assert (pc_id == npc_mem);
  if (valid_mem && !valid_ex && !valid_id)        pf_mem_if: assert (pc_if == npc_mem);

  // EX and ID: the next instruction starts at the predicted next pc
  if (valid_ex && valid_id)                       pf_ex_id: assert (pc_id == pf_pn_ex);
  if (valid_ex && !valid_id)                      pf_ex_if: assert (pc_if == pf_pn_ex);
  if (valid_id)                                   pf_id_if: assert (pc_if == pf_pn_id);

  // a redirect flushes ID and EX; the cycle after it (fetch_wait) sends only a bubble on
  if (fetch_wait)                                 pf_fw: assert (!valid_id && !valid_ex);
  // a bubble in ID is a NOP with no prediction; a bubble in EX is no MRET (mret_ex is not gated by valid_ex)
  if (!valid_id)                                  pf_id0: assert (instr_id == 32'h0000_0013 && !illegal_c_id && !pred_taken_id);
  if (!valid_ex)                                  pf_ex0: assert (!ctrl_ex[`CTRL_MRET] && !ctrl_ex[`CTRL_MULDIV_EN] && !pred_taken_ex &&
                                                                  ctrl_ex[`CTRL_BR_TYPE] == BR_NONE && !ctrl_ex[`CTRL_JAL] && !ctrl_ex[`CTRL_JALR]);
  // instruction lengths are 2 or 4 bytes; pcs and targets are 16-bit aligned
  pf_inc: assert ((pc_inc_id == 32'd2 || pc_inc_id == 32'd4) && (pc_inc_ex == 32'd2 || pc_inc_ex == 32'd4));
  pf_al:  assert (!pc_if[0] && !pc_id[0] && !pc_ex[0] && !mepc_out[0] && mtvec_out[1:0] == 2'b00 && !loop_start[0]);
  if (valid_mem)                                 pf_al_mem: assert (!pc_mem[0] && !npc_mem[0]);
  if (pred_taken_id)                              pf_al_pid: assert (!pred_target_id[0]);
  if (pred_taken_ex)                              pf_al_pex: assert (!pred_target_ex[0]);
  if (valid_ex && (ctrl_ex[`CTRL_BR_TYPE] != BR_NONE || ctrl_ex[`CTRL_JAL])) pf_al_imm: assert (!imm_ex[0]);
  if ((bp_update_en && bp_update_taken) || bp_jump_en) pf_al_upd: assert (!bp_update_target[0]);
  // a JALR in EX adds rs1 and the immediate (its target is that sum with bit 0 cleared)
  if (valid_ex && ctrl_ex[`CTRL_JALR])            pf_jalr: assert (ctrl_ex[`CTRL_ALU_SRC] && ctrl_ex[`CTRL_ALU_OP] == ALU_ADD);
  // the divider is busy only for a multiply/divide instruction in EX
  if (muldiv_busy)                                pf_busy: assert (valid_ex && ctrl_ex[`CTRL_MULDIV_EN]);

  // EX: the target comparisons prepared in ID match the registers they were made from
  if (valid_ex) begin
    pf_pcimm: assert (pcimm_ok_ex == ((pc_ex + imm_ex) == pred_target_ex));
    pf_jd0:   assert (jalr_d0_ex == pred_target_ex - imm_ex);
    pf_jd1:   assert (jalr_d1_ex == pred_target_ex - imm_ex + 32'd1);
  end
end

// Non-vacuity (mode cover only; prove ignores it): two records in a row that P compares, the second not after an interrupt
always @(*) if (rst_n) pf_c_pair: cover (rvfi_valid && pf_g_v && !rvfi_intr && rvfi_order == 64'd2);

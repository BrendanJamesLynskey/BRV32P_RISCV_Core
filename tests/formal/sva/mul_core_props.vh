// Formal only: included at the end of rtl/core/brv32p_core.v under BRV32P_MUL_PROPS (never defined in a build).
// tests/formal/sva/mul_core.sby, one task per operation. The core's own 32-bit multiply (mul_a, mul_b, mul_p,
// mul_result in the MEM stage; the real lines, RISCV_FORMAL_ALTOPS not defined) against the RISC-V definitions of
// MUL, MULH, MULHSU and MULHU, written as riscv-formal's specs write them (insns/insn_mul*.v). The registers that feed
// the multiply (rs1_data_mem, rs2_data_mem, ctrl_mem) are left free (no reset, any state; the task's mode is prove),
// so the claim holds for every operand pair in every cycle.
// Decomposition: each task ties md_op_mem to one operation (mul_core.sby cuts the wire from its register). With the operation fixed, the operand
// extension is a fixed sign or zero extension and both sides are one product of the same extended operands, read at
// different widths; the solver's word-level rewriting then closes it in about a second. Left as one query over all
// four operations (the operand extension a multiplexer on md_op_mem), it did not finish in 4 minutes (brief 06).
// The four tasks together cover md_op_mem = 0..3, every multiply (md_op_mem[2] = 0).
  wire [31:0] mulp_x = rs1_data_mem, mulp_y = rs2_data_mem;
  wire [31:0] mulp_mul    = mulp_x * mulp_y;
  wire [31:0] mulp_mulh   = ({{32{mulp_x[31]}}, mulp_x} * {{32{mulp_y[31]}}, mulp_y}) >> 32;
  wire [31:0] mulp_mulhsu = ({{32{mulp_x[31]}}, mulp_x} * {32'b0, mulp_y}) >> 32;
  wire [31:0] mulp_mulhu  = ({32'b0, mulp_x} * {32'b0, mulp_y}) >> 32;
  always @*
    case (md_op_mem)
      MD_MUL:    assert (mul_result == mulp_mul);
      MD_MULH:   assert (mul_result == mulp_mulh);
      MD_MULHSU: assert (mul_result == mulp_mulhsu);
      MD_MULHU:  assert (mul_result == mulp_mulhu);
      default: ;
    endcase

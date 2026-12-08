// The multiply in brv32p_core.v (MEM stage) against the RISC-V definitions of MUL, MULH, MULHSU and MULHU,
// written as riscv-formal's specs write them (insns/insn_mul*.v). The core forms one signed (W+1)x(W+1)
// product of the operands, each extended by one bit (the sign for a signed operand, 0 for an unsigned one),
// and takes the low or the high half. The expressions below are the core's (lines "mul_a", "mul_b",
// "mul_p" and "mul_result" of brv32p_core.v, with 32 replaced by W); tests/formal/check_mul_copy.py
// checks that they still match the core's text.
// At W = 32 the solver does not finish (two different multipliers must be shown equal: the hard case for
// SAT; 10 bits already takes more than 5 minutes). The identity is width-generic algebra, so it is proved
// at W = 8 (sby, mul_select.sby) and simulated for every input at W = 12 and 16 (mul_select_exhaustive.sh);
// the 32-bit claim is an argument from those, not a proof.
module mul_select #(parameter W = `MUL_W) (input [W-1:0] rs1_data_mem, input [W-1:0] rs2_data_mem, input [2:0] md_op_mem,
                                           output ok);   // ok: for the exhaustive simulation (mul_select_exhaustive.cpp)
  localparam [2:0] MD_MUL = 3'b000, MD_MULH = 3'b001, MD_MULHSU = 3'b010, MD_MULHU = 3'b011;
  // ---- the core's expressions ----
  wire signed [W:0] mul_a = {md_op_mem != MD_MULHU && rs1_data_mem[W-1], rs1_data_mem};
  wire signed [W:0] mul_b = {md_op_mem == MD_MULH && rs2_data_mem[W-1], rs2_data_mem};
  wire signed [2*W+1:0] mul_p = mul_a * mul_b;
  wire [W-1:0] mul_result = (md_op_mem == MD_MUL) ? mul_p[W-1:0] : mul_p[2*W-1:W];
  // ---- the specification (riscv-formal insns/insn_mul.v, insn_mulh.v, insn_mulhsu.v, insn_mulhu.v) ----
  wire [W-1:0] x = rs1_data_mem, y = rs2_data_mem;
  wire [W-1:0] s_mul    = x * y;
  wire [W-1:0] s_mulh   = ({{W{x[W-1]}}, x} * {{W{y[W-1]}}, y}) >> W;
  wire [W-1:0] s_mulhsu = ({{W{x[W-1]}}, x} * {{W{1'b0}}, y}) >> W;
  wire [W-1:0] s_mulhu  = ({{W{1'b0}}, x} * {{W{1'b0}}, y}) >> W;
  wire [W-1:0] spec = md_op_mem == MD_MUL ? s_mul : md_op_mem == MD_MULH ? s_mulh :
                      md_op_mem == MD_MULHSU ? s_mulhsu : s_mulhu;
  assign ok = md_op_mem[2] || mul_result == spec;
`ifdef FORMAL
  always @* if (!md_op_mem[2]) assert (mul_result == spec);
`endif
endmodule

// The real divider (muldiv.v, 32 restoring steps, no RISCV_FORMAL_ALTOPS)
// against the RISC-V specification of DIV, DIVU, REM and REMU, written as
// riscv-formal's own instruction specs write it (insns/insn_div.v and the
// others: division by zero and the signed overflow case included).
//
// The pipeline's side is free: start, hold, kill, the operation and the
// operands change at will in every cycle (the unit captures the operands in
// the cycle a division starts and ignores them after).
// Claims, for any operands:
//   1. a result is valid only during a division the harness started and
//      did not kill, and it is the specification's result for the operands
//      and operation captured when it started;
//   2. busy is high from the start cycle until the result is valid (the core
//      relies on it to keep the instruction in EX), and the result arrives
//      exactly 33 cycles after the start;
//   3. while hold is high, a valid result stays valid and unchanged.
// Bounded. At depth 36 (a whole division from reset) the solver did not finish
// the first cycle in which a result is compared (step 34; stopped after 30
// minutes, 8 Dec 2026): showing a 32-step restoring divider equal to the
// solver's own division is the hard case for SAT. The CI task therefore runs
// to depth 34, which checks claims 2 and 3 and the absence of an early result
// up to the first possible result; claim 1 is proved for all time by the
// lemmas of muldiv_div_props.vh (task prove), without / or % in the solver.
module muldiv_div (input clk);
	(* anyseq *) wire        rst_n, start, hold, kill;
	(* anyseq *) wire [2:0]  op;
	(* anyseq *) wire [31:0] a, b;
	wire [31:0] result;
	wire        busy, valid;

	muldiv dut (.clk(clk), .rst_n(rst_n), .start(start), .hold(hold), .kill(kill), .op(op),
		.a(a), .b(b), .result(result), .busy(busy), .valid(valid));

	reg init = 1; always @(posedge clk) init <= 0;
	always @* if (init) assume (!rst_n);
	reg past_valid = 0; always @(posedge clk) past_valid <= rst_n;
	always @* if (past_valid) assume (rst_n);     // one reset, at the start

	// the harness's own record of the division in flight
	reg        act = 0;
	reg [5:0]  cnt = 0;
	reg [2:0]  op_c;
	reg [31:0] a_c, b_c;
	wire       go = start && !act && op[2];
	always @(posedge clk) begin
		if (!rst_n) act <= 0;
		else if (kill) act <= 0;
		else if (go) begin act <= 1; cnt <= 0; op_c <= op; a_c <= a; b_c <= b; end
		else if (act) begin
			if (cnt < 33) cnt <= cnt + 1;
			if (valid && !hold) act <= 0;
		end
	end

	// the specification (riscv-formal insns/insn_{div,divu,rem,remu}.v, XLEN 32). The signed quotient and
	// remainder are separate signed wires: written inline in a ?: whose other arms are unsigned, as the
	// riscv-formal specs write them, Verilog evaluates the / and % unsigned (found here: REM of 0x40000000 by -1
	// gave 0x40000000, not 0)
	wire signed [31:0] s_quo = $signed(a_c) / $signed(b_c);
	wire signed [31:0] s_rem = $signed(a_c) % $signed(b_c);
	wire [31:0] spec_div  = b_c == 32'd0 ? 32'hffffffff :
	                        (a_c == 32'h80000000 && b_c == 32'hffffffff) ? 32'h80000000 : s_quo;
	wire [31:0] spec_divu = b_c == 32'd0 ? 32'hffffffff : a_c / b_c;
	wire [31:0] spec_rem  = b_c == 32'd0 ? a_c :
	                        (a_c == 32'h80000000 && b_c == 32'hffffffff) ? 32'd0 : s_rem;
	wire [31:0] spec_remu = b_c == 32'd0 ? a_c : a_c % b_c;
	wire [31:0] spec = op_c == 3'b100 ? spec_div : op_c == 3'b101 ? spec_divu :
	                   op_c == 3'b110 ? spec_rem : spec_remu;

	reg p_valid = 0, p_hold = 0; reg [31:0] p_result;
	always @(posedge clk) begin p_valid <= rst_n && valid; p_hold <= hold; p_result <= result; end

	always @* if (rst_n && !init) begin
		if (valid) assert (act && !go);
		if (valid) assert (cnt == 6'd32 || p_valid);
		if (valid) assert (result == spec);
		if (act && !valid) assert (busy);
		if (go) assert (busy);
		if (act && cnt < 32) assert (!valid);
		if (p_valid && p_hold && act) assert (valid && result == p_result);
	end
`ifdef MULDIV_COVER
	always @* if (rst_n && !init) cover (valid && op_c == 3'b100 && a_c[31] && !b_c[31] && b_c != 0);
`endif
endmodule

// Formal only: included at the end of module muldiv when BRV32P_MULDIV_PROPS
// is defined (tests/formal/sva/muldiv_div.sby, task prove). Never defined in a build.
//
// An unbounded proof (k-induction) of the real restoring divider, with no
// multiplication or division in what the solver sees. A ghost register P
// keeps the sum of the divisor shifted to each quotient bit set so far, so
// after the last step P equals the quotient times the divisor by construction
// (long multiplication). The solver proves, for any operands and any
// interleaving of start, hold and kill:
//   (a) after k steps: (dividend >> (32-k)) == P + R and R < divisor
//       (divisor not 0), with the quotient bits so far in the low k bits;
//   (b) at the end: dividend == P + R, R < divisor; the result is the
//       quotient or the remainder, negated as the RISC-V rules say (DIV and
//       REM round towards zero: the quotient takes the sign of a XOR b, the
//       remainder the sign of a), and the division-by-zero and overflow cases
//       give the ISA's values.
// That (b) means quotient = floor(dividend / divisor) and remainder = the rest
// is the division theorem (dividend = q*d + r with 0 <= r < d has one
// solution), which is mathematics, not part of the machine proof.

	reg        f_init = 1; always @(posedge clk) f_init <= 0;
	always @* if (f_init) assume (!rst_n);
	reg        f_past = 0; always @(posedge clk) f_past <= rst_n;
	always @* if (f_past) assume (rst_n);

	reg [31:0] f_a, f_b;                     // the operands as given at the start
	reg [2:0]  f_op;
	reg [31:0] f_N;                          // the dividend magnitude the steps work on
	reg [63:0] f_P;                          // ghost: sum of divisor << i over the quotient bits set
	always @(posedge clk) begin
		if (div_start) begin
			f_a <= a; f_b <= b; f_op <= op;
			f_N <= ((op == MD_DIV) || (op == MD_REM)) ? abs_a : a;
			f_P <= 64'd0;
		end else if (div_active && div_count < DIV_LAST)
			f_P <= {f_P[62:0], 1'b0} + (!trial[32] ? {32'd0, divisor_reg} : 64'd0);
	end

	wire [5:0]  f_k   = div_count;
	wire [31:0] f_R   = div_acc[63:32];
	wire [31:0] f_lo  = div_acc[31:0];
	wire [63:0] f_top = (f_k == 6'd0) ? 64'd0 : ({32'd0, f_N} >> (6'd32 - f_k));   // the dividend bits consumed
	wire        f_sg  = (f_op == MD_DIV) || (f_op == MD_REM);
	wire [31:0] f_aa  = f_a[31] ? -f_a : f_a;
	wire [31:0] f_ab  = f_b[31] ? -f_b : f_b;

	always @* if (rst_n && f_past && div_active) begin
		assert (f_op[2] && div_count <= DIV_LAST);
		// what was captured at the start
		assert (dividend == f_a && div_signed_r == f_sg && div_rem == f_op[1]);
		assert (divisor_reg == (f_sg ? f_ab : f_b));
		assert (f_N == (f_sg ? f_aa : f_a));
		assert (negate_result == (f_sg && (f_a[31] ^ f_b[31])) && negate_remainder == (f_sg && f_a[31]));
		// (a): the partial division
		assert (f_top == f_P + {32'd0, f_R});
		if (divisor_reg != 32'd0) assert (f_R < divisor_reg);
		assert ((f_k == 6'd32) || ((f_lo >> f_k) == (f_N & (32'hffffffff >> f_k))));
		assert (f_P[63:32] == 32'd0);
		// (b): the result
		if (div_done) begin
			assert ({32'd0, f_N} == f_P + {32'd0, f_R});
			if (f_b == 32'd0) assert (result == (f_op[1] ? f_a : 32'hffffffff));
			else if (f_op[1]) assert (result == (negate_remainder ? -f_R : f_R));
			else assert (result == (negate_result ? -f_lo : f_lo));
		end
	end
	always @* if (rst_n && f_past && !div_active) assert (!valid);

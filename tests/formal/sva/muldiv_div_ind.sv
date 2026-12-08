// The real divider (muldiv.v, no RISCV_FORMAL_ALTOPS) with free inputs, for the
// unbounded proof in muldiv_div_props.vh (included inside the muldiv module,
// because its lemmas name the divider's registers). muldiv_div.sv is the
// bounded proof against the specification's own / and %.
module muldiv_div_ind (input clk);
	(* anyseq *) wire        rst_n, start, hold, kill;
	(* anyseq *) wire [2:0]  op;
	(* anyseq *) wire [31:0] a, b;
	wire [31:0] result;
	wire        busy, valid;
	muldiv dut (.clk(clk), .rst_n(rst_n), .start(start), .hold(hold), .kill(kill), .op(op),
		.a(a), .b(b), .result(result), .busy(busy), .valid(valid));
endmodule

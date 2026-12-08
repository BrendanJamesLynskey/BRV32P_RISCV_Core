// I-cache against a flat memory model, one tracked word at a symbolic
// (anyconst) address. This module only drives the cache's inputs freely; the
// core's and memory's assumptions, the model and the claim are in
// icache_flat_props.vh, included inside the icache module (they need the
// tracked address and, for the unbounded proof, the cache's arrays).
// Tasks: bmc (bounded), cover (the claim is reached), prove (k-induction
// with the invariants of icache_flat_props.vh: unbounded), at 2 and 4 sets.
module icache_flat (input clk);
	(* anyseq *) wire [31:0] addr_next, mem_rdata;
	(* anyseq *) wire        rst_n, rd_en, invalidate, mem_valid;

	wire [31:0] rdata, mem_addr;
	wire        ready, mem_rd;

	icache #(.SETS(`IC_SETS)) dut (.clk(clk), .rst_n(rst_n), .addr_next(addr_next), .rd_en(rd_en),
		.invalidate(invalidate), .rdata(rdata), .ready(ready), .mem_addr(mem_addr), .mem_rd(mem_rd),
		.mem_rdata(mem_rdata), .mem_valid(mem_valid));
endmodule

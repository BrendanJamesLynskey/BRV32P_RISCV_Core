// D-cache against a flat memory model, one tracked word at a symbolic
// (anyconst) address. This module only drives the cache's inputs freely; the
// environment's assumptions, the model and the claim are in
// dcache_flat_props.vh, included inside the dcache module (they need the
// tracked address and, for the unbounded proof, the cache's arrays).
//
// The cache is write-through, 2-way, LRU. The claim: every load that completes
// at the tracked word returns what a flat memory holds there, with the store
// still sitting in the write buffer applied on top. That covers the tag match,
// the way select, the line fill, the write-miss fill and the store-hit update,
// for any interleaving of loads and stores of any width, to that word.
// Tasks: bmc (bounded, 2 sets), prove (k-induction with the invariants of
// dcache_flat_props.vh: unbounded), and the same at 4 sets.
module dcache_flat (input clk);
	(* anyseq *) wire        rst_n;
	(* anyseq *) wire [31:0] addr, wdata, mem_rdata;
	(* anyseq *) wire        rd_en, wr_en, sign_ext, hold, mem_valid, mem_wr_done;
	(* anyseq *) wire [1:0]  width;

	wire [31:0] rdata, mem_addr, mem_wdata;
	wire        ready, mem_rd, mem_wr;
	wire [3:0]  mem_wstrb;

	dcache #(.SETS(`DC_SETS)) dut (.clk(clk), .rst_n(rst_n), .addr(addr), .rd_en(rd_en), .wr_en(wr_en),
		.width(width), .sign_ext(sign_ext), .wdata(wdata), .rdata(rdata), .ready(ready), .hold(hold),
		.mem_addr(mem_addr), .mem_rd(mem_rd), .mem_wr(mem_wr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb),
		.mem_rdata(mem_rdata), .mem_valid(mem_valid), .mem_wr_done(mem_wr_done));
endmodule

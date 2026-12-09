// Formal only: included at the end of module dcache when BRV32P_DCACHE_FRAME is defined
// (tests/formal/sva/cache_frame.sby). Never defined in a build.
//
// The per-set frame lemma, at the built size: for any set t (anyconst) and in every cycle, an access whose set
// index is not t leaves set t's tags and data words (both ways) and its LRU bit as they were, and its valid bits as
// they were or cleared (only by a reset, which clears every set alike). All inputs are free and the state is any
// state (k-induction at depth 1). The step of the per-set argument (doc/verification/01-formal.md) that says the
// set index only selects among per-set copies.
	(* anyconst *) wire [SET_W-1:0] fr_t;
	reg fr_pv = 0, fr_other, fr_rst, fr_v0, fr_v1, fr_l;
	reg [TAG_W-1:0] fr_t0, fr_t1;
	always @(posedge clk) begin
		fr_pv    <= 1;
		fr_other <= (set_idx != fr_t);
		fr_rst   <= !rst_n;
		fr_v0 <= valid_mem[fr_t][0]; fr_v1 <= valid_mem[fr_t][1]; fr_l <= lru[fr_t];
		fr_t0 <= tag_mem[{fr_t, 1'b0}]; fr_t1 <= tag_mem[{fr_t, 1'b1}];
	end
	always @* if (fr_pv && fr_other) begin
		assert (tag_mem[{fr_t, 1'b0}] == fr_t0 && tag_mem[{fr_t, 1'b1}] == fr_t1);
	end
`ifndef BRV32P_FRAME_ARRAYS_ONLY   // the valid and LRU bits: proved at 2 sets; at the built size unfinished (see cache_frame.sby)
	always @* if (fr_pv && fr_other) begin
		assert (lru[fr_t] == (fr_rst ? 1'b0 : fr_l));
		assert (valid_mem[fr_t][0] == (fr_rst ? 1'b0 : fr_v0));
		assert (valid_mem[fr_t][1] == (fr_rst ? 1'b0 : fr_v1));
	end
`endif
	genvar fr_g;
	generate for (fr_g = 0; fr_g < WORDS; fr_g = fr_g + 1) begin : fr_word
		localparam [OFFSET_W-3:0] FW = fr_g;
		reg [31:0] p0, p1;
		always @(posedge clk) begin p0 <= data_mem[{fr_t, 1'b0, FW}]; p1 <= data_mem[{fr_t, 1'b1, FW}]; end
		always @* if (fr_pv && fr_other) assert (data_mem[{fr_t, 1'b0, FW}] == p0 && data_mem[{fr_t, 1'b1, FW}] == p1);
	end endgenerate

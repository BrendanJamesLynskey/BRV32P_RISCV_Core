// Formal only: included at the end of module icache when BRV32P_ICACHE_PROPS
// is defined (tests/formal/sva/icache_flat.sby). Never defined in a build.
//
// The I-cache against a flat memory model, one tracked word at a symbolic
// (anyconst) address: for every address at once, since the address is free,
// and for any memory contents. The claim: every fetch that completes at the
// tracked word returns what memory holds there, unless the word has changed
// since the last FENCE.I (invalidate) or reset. Memory may change at any time
// (a store from the data side, f_chg); after a change the fetched word is not
// checked until an invalidate or a reset empties the cache, which is the
// FENCE.I rule of the ISA. That covers the tag match, the way select, the
// registered (block-RAM) read, the line fill, the critical word delivered at
// the end of a fill, the LRU victim choice, invalidation and reset. The tag
// and data arrays start with arbitrary contents; resets may come at any time.
//
// The core's side is assumed as brv32p_core.v drives it (imem_rd =
// !fetch_wait, icache_invalidate = fencei_take = !mem_stall && FENCE.I in EX):
// a fetch that is not ready is held, at the same address, still requested,
// and FENCE.I is not taken while a fetch is stalled.
// The assertions marked "invariant" make the claim inductive, so `sby prove`
// (k-induction) gives an unbounded proof; each one is also checked by BMC.

	(* anyconst *) wire [29:0] f_A;                // tracked word address (bits 31:2)
	(* anyseq *)   wire        f_chg;              // memory at f_A changes this cycle ...
	(* anyseq *)   wire [31:0] f_new;              // ... to this value
	(* anyconst *) wire [31:0] f_minit;            // memory at f_A in the first cycle
	wire [TAG_W-1:0]    f_tag  = f_A[29:SET_W+OFFSET_W-2];
	wire [SET_W-1:0]    f_set  = f_A[SET_W+OFFSET_W-3:OFFSET_W-2];
	wire [OFFSET_W-3:0] f_word = f_A[OFFSET_W-3:0];

	reg f_init = 1; always @(posedge clk) f_init <= 0;
	always @* if (f_init) assume (!rst_n);

	// ---- the core's side ----
	reg f_wait = 0;                                // last cycle a fetch was requested and not ready
	always @(posedge clk) f_wait <= rst_n && rd_en && !ready;
	always @* if (rst_n) begin
		if (f_wait) assume (rd_en);
		if (rd_en && !ready) assume (addr_next == addr && !invalidate);
	end

	// ---- the memory side: answers fill reads only; a flat word model of the tracked word ----
	reg f_first = 1; always @(posedge clk) f_first <= 0;
	reg [31:0] f_mreg = 0;
	wire [31:0] f_M = f_first ? f_minit : f_mreg;  // memory at the tracked word, this cycle
	always @(posedge clk) f_mreg <= f_chg ? f_new : f_M;
	always @* begin
		assume (!mem_valid || mem_rd);
		if (mem_rd && mem_valid && mem_addr[31:2] == f_A) assume (mem_rdata == f_M);
	end
	// the cache may hold an old copy from the cycle memory changes until an invalidate or a reset
	reg f_stale = 0;
	always @(posedge clk) f_stale <= rst_n && !invalidate && (f_stale || f_chg);

	// ---- the claim ----
	always @* if (!f_init && rst_n && rd_en && ready && addr[31:2] == f_A && !f_stale)
		assert (rdata == f_M);

	// ---- non-vacuity: a repeat fetch of the tracked word, and the new value after a change and FENCE.I ----
	reg f_seen = 0, f_changed = 0;
	always @(posedge clk) begin
		if (!rst_n) begin f_seen <= 0; f_changed <= 0; end
		else begin
			if (rd_en && ready && addr[31:2] == f_A) f_seen <= 1;
			if (f_chg && f_seen) f_changed <= 1;
		end
	end
	always @* if (!f_init && rst_n) begin
		cover (f_seen && rd_en && ready && addr[31:2] == f_A);
		cover (f_changed && !f_stale && rd_en && ready && addr[31:2] == f_A && f_M != f_minit);
	end

`ifdef BRV32P_CACHE_INVARIANTS
	// ---- invariants (k-induction) ----
	wire f_fill = (state == S_FILL);
	wire f_line = (addr[31:OFFSET_W] == f_A[29:OFFSET_W-2]);    // the line looked up is the tracked word's
	always @* if (!f_init && rst_n) begin
		assert (!f_first && state != 2'd3);
		// a fill is for the fetch still held: the same address, and the critical word not yet passed
		if (f_fill) assert (f_wait && fill_base_addr == addr);
		if (state == S_DONE) assert (f_wait && valid_mem[set][fill_way] && (fill_way ? tag1[set] : tag0[set]) == tag);
		// no line is in both ways of a set
		assert (!(valid_mem[f_set][0] && valid_mem[f_set][1] && tag0[f_set] == tag1[f_set]));
		if (f_fill && set == f_set) assert (!(valid_mem[f_set][!fill_way] && (fill_way ? tag0[f_set] : tag1[f_set]) == tag));
		// a valid copy of the tracked word is memory's, unless memory has changed since
		if (!f_stale && valid_mem[f_set][0] && tag0[f_set] == f_tag && !(f_fill && !fill_way && set == f_set))
			assert (data0[{f_set, f_word}] == f_M);
		if (!f_stale && valid_mem[f_set][1] && tag1[f_set] == f_tag && !(f_fill && fill_way && set == f_set))
			assert (data1[{f_set, f_word}] == f_M);
		// the words of the tracked line already filled, and the critical word
		if (!f_stale && f_fill && f_line && fill_word_cnt > f_word)
			assert ((fill_way ? data1[{f_set, f_word}] : data0[{f_set, f_word}]) == f_M);
		if (!f_stale && (f_fill && fill_word_cnt > word_sel || state == S_DONE) && addr[31:2] == f_A)
			assert (crit_word == f_M);
		// the registered read: in IDLE the output registers of a valid way hold its arrays at the address looked up
		// (after a reset in a fill they may not, but then no way is valid)
		if (state == S_IDLE && valid_mem[set][0]) assert (tag0_q == tag0[set] && data0_q == data0[{set, word_sel}]);
		if (state == S_IDLE && valid_mem[set][1]) assert (tag1_q == tag1[set] && data1_q == data1[{set, word_sel}]);
	end
`endif

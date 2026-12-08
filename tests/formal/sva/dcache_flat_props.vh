// Formal-only: included at the end of module dcache when BRV32P_DCACHE_PROPS
// is defined (tests/formal/sva/dcache_flat.sby). Never defined in a build.
//
// The D-cache against a flat memory model, one tracked word at a symbolic
// (anyconst) address: for every address at once, since the address is free.
// The claim: every load that completes at the tracked word returns what a
// flat memory holds there, with the store still in the write buffer applied
// on top, for any interleaving of loads and stores of any width, line fills,
// write-miss fills and write-buffer drains. Peripheral addresses (never
// cached) are excluded from the tracked address.
//
// The environment's side is assumed here because the model needs the tracked
// address; tests/formal/sva/dcache_flat.sv only drives the inputs freely.
// The assertions marked "invariant" make the claim inductive, so `sby prove`
// (k-induction) gives an unbounded proof; each one is also checked by BMC.

	(* anyconst *) wire [29:0] f_A;                // tracked word address (bits 31:2)
	always @* assume (f_A[29:26] != 4'h2);         // not the peripheral window (addr[31:28] == 2)
	wire [TAG_W-1:0]    f_tag  = f_A[29:SET_W+OFFSET_W-2];
	wire [SET_W-1:0]    f_set  = f_A[SET_W+OFFSET_W-3:OFFSET_W-2];
	wire [OFFSET_W-3:0] f_word = f_A[OFFSET_W-3:0];

	reg f_init = 1; always @(posedge clk) f_init <= 0;
	always @* if (f_init) assume (!rst_n);
	reg f_past = 0; always @(posedge clk) f_past <= rst_n;
	always @* if (f_past) assume (rst_n);          // one reset, at the start

	// ---- the core's side: one request at a time, held until ready (and while held), aligned ----
	reg f_req = 0, f_rdy = 0, f_hold = 0; reg [31:0] f_addr, f_wdata; reg f_rd, f_wr, f_sign; reg [1:0] f_width;
	always @(posedge clk) begin
		f_req <= rst_n && (rd_en || wr_en); f_rdy <= ready; f_hold <= hold; f_addr <= addr; f_wdata <= wdata;
		f_rd <= rd_en; f_wr <= wr_en; f_sign <= sign_ext; f_width <= width;
	end
	always @* if (f_past) begin
		assume (!(rd_en && wr_en));
		if (f_req && (!f_rdy || f_hold)) assume (rd_en == f_rd && wr_en == f_wr && addr == f_addr && width == f_width &&
		                                        sign_ext == f_sign && wdata == f_wdata);
	end
	always @* begin
		assume (width != 2'd3);
		assume (width != 2'd1 || !addr[0]);
		assume (width != 2'd2 || addr[1:0] == 2'b00);
	end

	// ---- the memory side: answers only requests; a flat word model of the tracked word ----
	(* anyconst *) wire [31:0] f_minit;
	reg f_first = 1; always @(posedge clk) f_first <= 0;
	reg [31:0] f_mreg = 0;
	wire [31:0] f_M = f_first ? f_minit : f_mreg;  // memory at the tracked word, this cycle
	reg [31:0] f_Mn;
	always @* begin : f_upd
		integer i;
		f_Mn = f_M;
		if (mem_wr && mem_wr_done && mem_addr[31:2] == f_A)
			for (i = 0; i < 4; i = i + 1) if (mem_wstrb[i]) f_Mn[i*8 +: 8] = mem_wdata[i*8 +: 8];
	end
	always @(posedge clk) f_mreg <= f_Mn;
	always @* if (rst_n) begin
		assume (!mem_valid || mem_rd);
		assume (!mem_wr_done || mem_wr);
		if (mem_rd && mem_valid && mem_addr[31:2] == f_A) assume (mem_rdata == f_M);
	end

	// ---- the property: memory with the buffered store applied ----
	reg [31:0] f_E;
	always @* begin : f_mk
		integer i;
		f_E = f_M;
		if (wbuf_valid && wbuf_addr[31:2] == f_A)
			for (i = 0; i < 4; i = i + 1) if (wbuf_strb[i]) f_E[i*8 +: 8] = wbuf_data[i*8 +: 8];
	end
	reg [31:0] f_expect;
	always @* begin
		case (width)
			2'd0: f_expect = sign_ext ? {{24{f_E[addr[1:0]*8 + 7]}}, f_E[addr[1:0]*8 +: 8]} : {24'b0, f_E[addr[1:0]*8 +: 8]};
			2'd1: f_expect = sign_ext ? {{16{f_E[addr[1]*16 + 15]}}, f_E[addr[1]*16 +: 16]} : {16'b0, f_E[addr[1]*16 +: 16]};
			default: f_expect = f_E;
		endcase
	end
	always @* if (rst_n && f_past)
		if (rd_en && ready && addr[31:2] == f_A) assert (rdata == f_expect);

`ifdef BRV32P_CACHE_INVARIANTS
	// ---- invariants (k-induction) ----
	wire f_filling = (state == DC_FILL);
	wire f_pline   = (pending_addr[31:OFFSET_W] == f_A[29:OFFSET_W-2]);   // the line being filled is the tracked word's
	always @* if (rst_n && f_past) begin
		assert (!f_init && !f_first);
		assert (state <= DC_UNC_DONE && state != DC_WRITE_THROUGH);
		// a fill runs with the write buffer empty, for the request still held
		if (f_filling || state == DC_FILL_DONE) assert (f_req && !f_rdy && f_addr == pending_addr && !(state == DC_FILL && wbuf_valid));
		if (f_filling || state == DC_FILL_DONE) assert (pending_is_write == f_wr && (!f_wr || pending_wdata == wdata_aligned && pending_wstrb == wstrb));
		if (state == DC_FILL_DONE) assert (!wbuf_valid && valid_mem[set_idx][fill_way] && tag_mem[{set_idx, fill_way}] == tag);
		// an uncached access is for the request still held, in the peripheral window
		if (state == DC_UNC_RD) assert (f_req && !f_rdy && f_addr == pending_addr && pending_addr[31:28] == 4'h2);
		if (state == DC_UNC_DONE) assert (f_req && (!f_rdy || f_hold) && f_addr[31:28] == 4'h2);
		// no line is in both ways of a set
		assert (!(valid_mem[f_set][0] && valid_mem[f_set][1] && tag_mem[{f_set, 1'b0}] == tag_mem[{f_set, 1'b1}]));
		// a fill does not refill a line already held in the other way
		if (f_filling && set_idx == f_set) assert (!(valid_mem[f_set][!fill_way] && tag_mem[{f_set, !fill_way}] == tag));
		// a valid copy of the tracked word equals memory with the buffered store applied
		if (valid_mem[f_set][0] && tag_mem[{f_set, 1'b0}] == f_tag && !(f_filling && !fill_way && set_idx == f_set))
			assert (data_mem[{f_set, 1'b0, f_word}] == f_E);
		if (valid_mem[f_set][1] && tag_mem[{f_set, 1'b1}] == f_tag && !(f_filling && fill_way && set_idx == f_set))
			assert (data_mem[{f_set, 1'b1, f_word}] == f_E);
		// the words of the tracked line already filled are memory's
		if (f_filling && f_pline && fill_cnt > f_word)
			assert (data_mem[{f_set, fill_way, f_word}] == f_M);
	end
`endif

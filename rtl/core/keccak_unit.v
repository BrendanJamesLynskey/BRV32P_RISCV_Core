// ============================================================================
// keccak_unit.v — Xbrvdsp Keccak step: Keccak-f[1600] in the core
// ============================================================================
// The 1600-bit state of Keccak-f[1600] (FIPS 202) is held here as 25 lanes of
// 64 bits; lane x + 5y is the state's (x, y), as in keccak.c. Software moves
// the state in and out through the register file and runs the permutation
// with one instruction (custom-0 opcode, funct3 111; doc/dsp_extension.md):
//   funct7 0: kc.wr  lane, rs1, rs2   lane = {rs2, rs1}   (lane in the rd field, 0..24)
//   funct7 1: kc.rdl rd, lane         rd = lane[31:0]     (lane in the rs2 field, rs1 0)
//   funct7 2: kc.rdh rd, lane         rd = lane[63:32]    (lane in the rs2 field, rs1 0)
//   funct7 3: kc.perm                 state = Keccak-f[1600](state) (rd, rs1, rs2 0)
// A lane number above 24 is an illegal instruction (decoder.v). The state
// resets to zero.
//
// kc.wr changes a lane when `update` is high: the core's EX-to-MEM condition,
// as for acc and the mod-q state, so a kc.wr that a trap flushes never takes
// effect. kc.rdl and kc.rdh read the state in EX, so a read straight after a
// kc.wr sees the new lane, and the result forwards like an ALU result.
//
// kc.perm runs in MEM: one round a cycle, 24 cycles, holding the pipeline
// (`stall`, as an mqmul2's first MEM cycle or a D-cache wait does), so the
// instruction behind it sees the result and nothing else can touch the
// state meanwhile. The count is always 24, whatever the state holds: the
// time does not depend on the data (REQ-EXT-3's rule). An interrupt waits
// for the permutation, as it waits for a division.
//
// Formal builds (RISCV_FORMAL_ALTOPS, as for the multiplier and divider)
// replace the state and round function by a cheap stand-in: one 64-bit
// register, a permutation of one cycle, and results that still depend on
// the lane number, the operands and every earlier write. riscv-formal's
// checks then cover decode, the hold, write-back and forwarding, not the
// permutation itself, which the directed test, the FIPS 202 known-answer
// tests and the Spike lockstep check.
// ============================================================================

module keccak_unit (
  input  wire        clk,
  input  wire        rst_n,
  input  wire        update,      // a kc.wr is moving from EX to MEM
  input  wire [4:0]  wr_lane,     // its rd field
  input  wire [31:0] wr_lo,       // rs1
  input  wire [31:0] wr_hi,       // rs2
  input  wire [4:0]  rd_lane,     // the rs2 field of a kc.rdl / kc.rdh in EX
  input  wire        rd_hi,       // kc.rdh
  output wire [31:0] result,
  input  wire        perm_mem,    // MEM holds a kc.perm
  input  wire        hold,        // the pipeline is held this cycle (mem_stall)
  output wire        stall        // the permutation is running
);

  // Rounds done for the kc.perm in MEM. It restarts at 0 for each kc.perm,
  // and stays at NR while the instruction is held in MEM by something else.
  // (The formal stand-in's count is one bit, so it has no unreachable values
  // for an induction proof to start from.)
`ifdef RISCV_FORMAL_ALTOPS
  localparam       RW = 1;
  localparam [0:0] NR = 1'b1;
`else
  localparam       RW = 5;
  localparam [4:0] NR = 5'd24;
`endif
  reg  [RW-1:0] rnd;
  wire step = perm_mem && rnd != NR;
  assign stall = step;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      rnd <= {RW{1'b0}};
    else if (!perm_mem || (rnd == NR && !hold))
      rnd <= {RW{1'b0}};
    else if (step)
      rnd <= rnd + 1'b1;
  end

`ifdef RISCV_FORMAL_ALTOPS
  reg [63:0] alt;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      alt <= 64'd0;
    else if (step)
      alt <= {alt[62:0], alt[63]} ^ 64'h9e3779b97f4a7c15;
    else if (update)
      alt <= {alt[62:0], alt[63]} ^ {wr_hi, wr_lo} ^ {59'd0, wr_lane};
  end
  wire [63:0] rd_v = alt ^ {27'd0, rd_lane, 27'd0, rd_lane};
  assign result = rd_hi ? rd_v[63:32] : rd_v[31:0];
`else
  // ── State ──────────────────────────────────────────────────────────────
  reg  [1599:0] st;                       // lane i is st[64*i +: 64]

  // ── One round (theta, rho, pi, chi, iota) ─────────────────────────────
  function [63:0] rol64;
    input [63:0] v;
    input integer n;
    rol64 = (n == 0) ? v : ((v << n) | (v >> (64 - n)));
  endfunction

  // rho's rotation for lane i = x + 5y
  function integer rho;
    input integer i;
    case (i)
      0: rho = 0;   1: rho = 1;   2: rho = 62;  3: rho = 28;  4: rho = 27;
      5: rho = 36;  6: rho = 44;  7: rho = 6;   8: rho = 55;  9: rho = 20;
      10: rho = 3;  11: rho = 10; 12: rho = 43; 13: rho = 25; 14: rho = 39;
      15: rho = 41; 16: rho = 45; 17: rho = 15; 18: rho = 21; 19: rho = 8;
      20: rho = 18; 21: rho = 2;  22: rho = 61; 23: rho = 56; default: rho = 14;
    endcase
  endfunction

  function [63:0] rc;
    input [4:0] r;
    case (r)
      5'd0:  rc = 64'h0000000000000001; 5'd1:  rc = 64'h0000000000008082;
      5'd2:  rc = 64'h800000000000808a; 5'd3:  rc = 64'h8000000080008000;
      5'd4:  rc = 64'h000000000000808b; 5'd5:  rc = 64'h0000000080000001;
      5'd6:  rc = 64'h8000000080008081; 5'd7:  rc = 64'h8000000000008009;
      5'd8:  rc = 64'h000000000000008a; 5'd9:  rc = 64'h0000000000000088;
      5'd10: rc = 64'h0000000080008009; 5'd11: rc = 64'h000000008000000a;
      5'd12: rc = 64'h000000008000808b; 5'd13: rc = 64'h800000000000008b;
      5'd14: rc = 64'h8000000000008089; 5'd15: rc = 64'h8000000000008003;
      5'd16: rc = 64'h8000000000008002; 5'd17: rc = 64'h8000000000000080;
      5'd18: rc = 64'h000000000000800a; 5'd19: rc = 64'h800000008000000a;
      5'd20: rc = 64'h8000000080008081; 5'd21: rc = 64'h8000000000008080;
      5'd22: rc = 64'h0000000080000001; default: rc = 64'h8000000080008008;
    endcase
  endfunction

  wire [63:0]   c [0:4];                  // theta: column parities
  wire [63:0]   d [0:4];
  wire [1599:0] b;                        // after theta, rho and pi
  wire [1599:0] nxt;                      // after chi and iota

  genvar x, y;
  generate
    for (x = 0; x < 5; x = x + 1) begin : g_col
      assign c[x] = st[64*x +: 64] ^ st[64*(x+5) +: 64] ^ st[64*(x+10) +: 64] ^
                    st[64*(x+15) +: 64] ^ st[64*(x+20) +: 64];
    end
    for (x = 0; x < 5; x = x + 1) begin : g_d
      assign d[x] = c[(x+4)%5] ^ {c[(x+1)%5][62:0], c[(x+1)%5][63]};
    end
    for (y = 0; y < 5; y = y + 1) begin : g_y
      for (x = 0; x < 5; x = x + 1) begin : g_x
        // (x, y) moves to (y, 2x + 3y), rotated by rho
        assign b[64*(y + 5*((2*x + 3*y) % 5)) +: 64] = rol64(st[64*(x + 5*y) +: 64] ^ d[x], rho(x + 5*y));
        // chi on plane y
        if (x == 0 && y == 0) begin : g_iota
          assign nxt[0 +: 64] = b[0 +: 64] ^ (~b[64 +: 64] & b[128 +: 64]) ^ rc(rnd);
        end else begin : g_chi
          assign nxt[64*(x + 5*y) +: 64] = b[64*(x + 5*y) +: 64] ^
                                           (~b[64*((x+1)%5 + 5*y) +: 64] & b[64*((x+2)%5 + 5*y) +: 64]);
        end
      end
    end
  endgenerate

  // ── Updates: a round while kc.perm runs, a lane on a committed kc.wr ──
  // (they cannot coincide: kc.perm holds the pipeline, so no kc.wr commits
  // until it is done)
  integer i;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      st <= 1600'd0;
    else if (step)
      st <= nxt;
    else if (update) begin
      for (i = 0; i < 25; i = i + 1)
        if (wr_lane == i[4:0])
          st[64*i +: 64] <= {wr_hi, wr_lo};
    end
  end

  // ── Read: one half of one lane ─────────────────────────────────────────
  reg [63:0] rd_v;
  integer j;
  always @(*) begin
    rd_v = 64'd0;
    for (j = 0; j < 25; j = j + 1)
      if (rd_lane == j[4:0])
        rd_v = st[64*j +: 64];
  end
  assign result = rd_hi ? rd_v[63:32] : rd_v[31:0];
`endif

endmodule

// ============================================================================
// entropy_board.v — raw-bit capture bench for the Zkr ring-oscillator source (Nexys A7-100T)
// ============================================================================
// Purpose: REQ-SEC-5 asks for raw bits from the board, before folding and before the health tests, so the
// min-entropy per bit can be estimated offline (NIST SP 800-90B). This bench instantiates the core's own source,
// rtl/periph/zkr_ro_source.v, unchanged, clocked like the core on the board (board_clk.v: 50 MHz from the MMCM).
//
// The source is instantiated with SAMPLE_DIV = 1, so its sampler output is valid every clock. Keeping one sample
// in every DIV clocks is then the same as building the source with SAMPLE_DIV = DIV (the source's raw_bit is its
// second sampler flip-flop, registered once more), so one bitstream covers every divider. The core's build uses 64.
//
// Protocol (UART 8N1, 54 clocks per bit at 50 MHz = 925.9 kbaud, 0.47 % from 921600):
//   host -> board : 'C' DIV_HI DIV_LO          capture 2^20 samples, one every DIV clocks (DIV 0 is taken as 1)
//   host -> board : 'R' DIV_HI DIV_LO          restart capture: 1024 rows of 1024 samples; before each row the
//                                              source is held in reset for 64 clocks, released, and 4 clocks later
//                                              sampling starts, so every row starts at the same time after release
//                                              (the restart test of NIST SP 800-90B section 3.1.4)
//   board -> host : 0xC3 'E' or 'R', DIV_HI DIV_LO, 131072 data bytes, SUM[31:24] .. SUM[7:0]
// Data byte k holds samples 8k .. 8k+7, sample 8k in bit 0. SUM is the 32-bit sum of the data bytes.
// The capture fills block RAM first and is sent afterwards, so the UART speed does not limit the sample rate.
// LED[0] = MMCM locked, LED[1] = capturing, LED[2] = sending, LED[15:8] = count of captures sent.
//
// Limits (stated in doc/entropy_source.md): this is the source alone, with no core running beside it and its own
// placement, which differs from the placement inside a core build.
module entropy_board #(
  parameter LOG2_N       = 20,      // samples per capture
  parameter CLKS_PER_BIT = 54,
  parameter USE_MMCM     = 1        // 0 in the testbench
)(
  input  wire        CLK100MHZ,
  input  wire        CPU_RESETN,
  input  wire        UART_TXD_IN,     // host -> board
  output wire        UART_RXD_OUT,    // board -> host
  output wire [15:0] LED
);
  wire clk, locked, rst_n;
  board_clk #(.USE_MMCM(USE_MMCM)) u_clk (.clk_in(CLK100MHZ), .btn_rst_n(CPU_RESETN),
                                   .clk_out(clk), .locked(locked), .rst_n(rst_n));

  wire raw_bit, raw_valid;
  reg  src_rst;                                        // restart mode: holds the source (rings and sampler) in reset
  zkr_ro_source #(.N_RO(8), .SAMPLE_DIV(1)) u_src (.clk(clk), .rst_n(rst_n & ~src_rst), .raw_bit(raw_bit),
                                                   .raw_valid(raw_valid));

  wire [7:0] rx_data; wire rx_valid;
  vs_uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (.clk(clk), .rst_n(rst_n), .rxd(UART_TXD_IN), .valid(rx_valid), .data(rx_data));
  reg  [7:0] tx_data; reg tx_valid; wire tx_ready;
  vs_uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (.clk(clk), .rst_n(rst_n), .valid(tx_valid), .data(tx_data),
                                                 .ready(tx_ready), .txd(UART_RXD_OUT));

  localparam NB = 1 << (LOG2_N - 3);                    // bytes per capture
  (* ram_style = "block" *) reg [7:0] mem [0:NB-1];
  reg  [LOG2_N-4:0] waddr, raddr;
  reg  [7:0] rdata;

  localparam S_IDLE = 3'd0, S_CMD1 = 3'd1, S_CMD2 = 3'd2, S_CAP = 3'd3, S_HDR = 3'd4, S_DATA = 3'd5, S_SUM = 3'd6, S_RST = 3'd7;
  reg  [2:0]  st;
  reg  [15:0] div, dcnt;
  reg  [7:0]  sh;
  reg  [2:0]  nbit;
  reg  [1:0]  hi;                                      // header / checksum byte index
  reg  [31:0] sum;
  reg  [7:0]  ncap;
  reg         rd_ok;                                   // rdata holds mem[raddr]
  reg         wr_en;
  reg         rmode;                                   // restart capture
  reg  [6:0]  rcnt;

  always @(posedge clk) begin
    if (wr_en) mem[waddr] <= sh;
    rdata <= mem[raddr];
  end

  always @(posedge clk) begin
    tx_valid <= 1'b0;
    wr_en    <= 1'b0;
    if (!rst_n) begin
      st <= S_IDLE; div <= 16'd64; dcnt <= 16'd0; nbit <= 3'd0; waddr <= 0; raddr <= 0;
      hi <= 2'd0; sum <= 32'd0; ncap <= 8'd0; rd_ok <= 1'b0; sh <= 8'd0; src_rst <= 1'b0; rmode <= 1'b0; rcnt <= 7'd0;
    end else begin
      if (wr_en) waddr <= waddr + 1'b1;
      case (st)
        S_IDLE: if (rx_valid && (rx_data == "C" || rx_data == "R")) begin st <= S_CMD1; rmode <= (rx_data == "R"); end
        S_CMD1: if (rx_valid) begin div[15:8] <= rx_data; st <= S_CMD2; end
        S_CMD2: if (rx_valid) begin
                  div[7:0] <= rx_data; dcnt <= 16'd0; nbit <= 3'd0; waddr <= 0; rcnt <= 7'd0;
                  st <= rmode ? S_RST : S_CAP;
                  if (div[15:8] == 8'd0 && rx_data == 8'd0) div[7:0] <= 8'd1;
                end
        S_CAP:  if (raw_valid) begin
                  if (dcnt >= div - 16'd1) begin
                    dcnt <= 16'd0;
                    sh   <= {raw_bit, sh[7:1]};
                    nbit <= nbit + 3'd1;
                    if (nbit == 3'd7) begin
                      wr_en <= 1'b1;
                      if (waddr == NB - 1) begin st <= S_HDR; hi <= 2'd0; end
                      else if (rmode && waddr[6:0] == 7'h7F) begin st <= S_RST; rcnt <= 7'd0; end
                    end
                  end else dcnt <= dcnt + 16'd1;
                end
        S_RST:  begin                                  // 64 clocks in reset, then 4 clocks for the sampler
                  rcnt    <= rcnt + 7'd1;
                  src_rst <= (rcnt < 7'd63);
                  if (rcnt == 7'd67 - 7'd1) begin st <= S_CAP; dcnt <= 16'd0; end
                end
        S_HDR:  if (tx_ready && !tx_valid) begin
                  tx_valid <= 1'b1;
                  case (hi)
                    2'd0: tx_data <= 8'hC3;
                    2'd1: tx_data <= rmode ? "R" : "E";
                    2'd2: tx_data <= div[15:8];
                    2'd3: tx_data <= div[7:0];
                  endcase
                  hi <= hi + 2'd1;
                  if (hi == 2'd3) begin st <= S_DATA; raddr <= 0; rd_ok <= 1'b0; sum <= 32'd0; end
                end
        S_DATA: begin
                  rd_ok <= 1'b1;                       // mem[raddr] is in rdata one clock after raddr settles
                  if (rd_ok && tx_ready && !tx_valid) begin
                    tx_valid <= 1'b1; tx_data <= rdata; sum <= sum + {24'd0, rdata};
                    rd_ok <= 1'b0;
                    if (raddr == NB - 1) begin st <= S_SUM; hi <= 2'd0; end
                    else raddr <= raddr + 1'b1;
                  end
                end
        S_SUM:  if (tx_ready && !tx_valid) begin
                  tx_valid <= 1'b1;
                  case (hi)
                    2'd0: tx_data <= sum[31:24];
                    2'd1: tx_data <= sum[23:16];
                    2'd2: tx_data <= sum[15:8];
                    2'd3: tx_data <= sum[7:0];
                  endcase
                  hi <= hi + 2'd1;
                  if (hi == 2'd3) begin st <= S_IDLE; ncap <= ncap + 8'd1; end
                end
        default: st <= S_IDLE;
      endcase
    end
  end

  assign LED[0]    = locked;
  assign LED[1]    = (st == S_CAP);
  assign LED[2]    = (st == S_HDR) || (st == S_DATA) || (st == S_SUM);
  assign LED[7:3]  = 5'd0;
  assign LED[15:8] = ncap;
endmodule

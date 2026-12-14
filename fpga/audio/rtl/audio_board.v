// audio_board.v - the FIR audio demo's hardware on the board: audio_subsystem behind the SoC's extension slot 5
// (0x2000_0500), with four counters that let the UART show the PWM running without anyone listening.
//
//  word  address      name          access
//   0    0x2000_0500  DATA          as audio_regs.v: R pops the oldest sample, W sets the PWM's sample
//   1    0x2000_0504  STATUS        as audio_regs.v
//   2    0x2000_0508  GAIN          as audio_regs.v (capped at 64 = -12 dBFS)
//   3    0x2000_050C  CTRL          as audio_regs.v: [0] mic enable, [1] amp enable (AUD_SD)
//   4    0x2000_0510  MOD_PERIODS   R: PWM periods (rising edges of the modulator's low phase), amp on or off
//   5    0x2000_0514  MOD_LOW_CLKS  R: clocks in the modulator's low phase (1024 - duty per period), amp on or off
//   6    0x2000_0518  PIN_PULSES    R: low pulses driven on AUD_PWM (0 while the amp is off: the pin is released)
//   7    0x2000_051C  PIN_LOW_CLKS  R: clocks AUD_PWM was pulled low
// The counters are 32 bits and wrap; software takes differences. The bridge (axi_periph_bridge.v) samples x_rdata
// in the cycle x_rd is high, so the register words are the combinational view (audio_regs.rdata_c); a read of
// DATA pops in that cycle, as before.
//
// Clocks: the core clock (50 MHz on the board). HALF = 10 gives the mic 2.5 MHz, so the sample rate is
// 50 MHz / 20 / 64 = 39.0625 kHz as in doc/audio_demo.md; the 10-bit PWM's carrier is 50 MHz / 1024 = 48.8 kHz
// (97.7 kHz in the doc's 100 MHz description).
module audio_board #(
  parameter HALF = 10,
  parameter WAKE = 1000000            // 20 ms at 50 MHz: the mic's wake-up time
) (
  input  wire        clk,
  input  wire        rst_n,
  input  wire [2:0]  x_slot,
  input  wire [7:0]  x_addr,
  input  wire        x_rd, x_wr,
  input  wire [31:0] x_wdata,
  output reg  [31:0] x_rdata,
  output wire        m_clk, m_lrsel,
  input  wire        m_data,
  output wire        aud_pwm_low, aud_sd
);
  wire sel = (x_slot == 3'd5);
  wire reg_word = (x_addr[4] == 1'b0);
  wire [31:0] rdata_c;
  wire        mod_low;
  /* verilator lint_off PINCONNECTEMPTY */
  audio_subsystem #(.HALF(HALF), .WAKE(WAKE)) u_aud (
    .clk(clk), .rst_n(rst_n),
    .addr(x_addr[3:2]), .wr(x_wr && sel && reg_word), .wdata(x_wdata), .rd(x_rd && sel && reg_word),
    .rdata(), .rdata_c(rdata_c),
    .m_clk(m_clk), .m_lrsel(m_lrsel), .m_data(m_data), .aud_pwm_low(aud_pwm_low), .aud_sd(aud_sd),
    .mod_low(mod_low), .dbg_valid(), .dbg_sample());
  /* verilator lint_on PINCONNECTEMPTY */

  reg        mod_q, pin_q;
  reg [31:0] mod_periods, mod_low_clks, pin_pulses, pin_low_clks;
  always @(posedge clk) begin
    if (!rst_n) begin
      mod_q <= 1'b0; pin_q <= 1'b0;
      mod_periods <= 32'd0; mod_low_clks <= 32'd0; pin_pulses <= 32'd0; pin_low_clks <= 32'd0;
    end else begin
      mod_q <= mod_low; pin_q <= aud_pwm_low;
      if (mod_low && !mod_q)     mod_periods  <= mod_periods + 32'd1;
      if (mod_low)               mod_low_clks <= mod_low_clks + 32'd1;
      if (aud_pwm_low && !pin_q) pin_pulses   <= pin_pulses + 32'd1;
      if (aud_pwm_low)           pin_low_clks <= pin_low_clks + 32'd1;
    end
  end

  always @(*) begin
    if (!sel) x_rdata = 32'd0;
    else case (x_addr[4:2])
      3'd4: x_rdata = mod_periods;
      3'd5: x_rdata = mod_low_clks;
      3'd6: x_rdata = pin_pulses;
      3'd7: x_rdata = pin_low_clks;
      default: x_rdata = rdata_c;
    endcase
  end
endmodule

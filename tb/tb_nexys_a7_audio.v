// tb_nexys_a7_audio.v — the FIR audio build (AUDIO=1) of the Nexys A7 top level in simulation: a PDM microphone
// model (a first-order sigma-delta of 1 kHz + 3 kHz, each MIC_A (default 0.25, so half scale) plus MIC_DC, changing on the falling edge of M_CLK, as the
// mic drives DATA while the clock is high), the UART decoded as the host would, and the AUD_PWM pin's activity.
// Build and run: fpga/audio/fw/sim_board.sh (a short wake-up time and a short report window, so a run is minutes).
// Ends after LINES report lines from the program ("aud ..."), or at the timeout.
`timescale 1ns/1ps
`ifndef DIV
`define DIV 15
`endif
`ifndef LINES
`define LINES 3
`endif
`ifndef MIC_A
`define MIC_A 0.25
`endif
`ifndef MIC_DC
`define MIC_DC 0.0
`endif
`ifndef SW_INIT
`define SW_INIT 16'h0000
`endif
module tb_nexys_a7_audio;
  reg clk100 = 0;
  always #5 clk100 = ~clk100;
  reg        rst_btn_n = 1;
  reg [15:0] sw = `SW_INIT;        // the switches from the start (SW_INIT); SW2 also goes up after the first report
  wire [15:0] led;
  wire [7:0] an;
  wire ca, cb, cc, cd, ce, cf, cg, dp;
  wire uart_tx, m_clk, m_lrsel, aud_pwm, aud_sd;
  reg  m_data = 1'b0;
  pullup (aud_pwm);                         // the board's 1.3 k pull-up: the design only pulls low or releases

  nexys_a7_top #(.USE_MMCM(0), .MEM_DEPTH(32768), .INIT_FILE(`HEX), .UART_CLK_DIV(`DIV), .AUDIO(1), .AUDIO_WAKE(2000)) dut (
    .CLK100MHZ(clk100), .CPU_RESETN(rst_btn_n), .SW(sw),
    .BTNC(1'b0), .BTNU(1'b0), .BTNL(1'b0), .BTNR(1'b0), .BTND(1'b0),
    .LED(led), .CA(ca), .CB(cb), .CC(cc), .CD(cd), .CE(ce), .CF(cf), .CG(cg), .DP(dp), .AN(an),
    .UART_TXD_IN(1'b1), .UART_RXD_OUT(uart_tx),
    .M_CLK(m_clk), .M_LRSEL(m_lrsel), .M_DATA(m_data), .AUD_PWM(aud_pwm), .AUD_SD(aud_sd));

  // the microphone: first-order sigma-delta at the M_CLK rate
  real t_s, x, integ; integer pdm_bits;
  initial begin integ = 0.0; pdm_bits = 0; end
  always @(negedge m_clk) begin
    t_s = $realtime * 1.0e-9;
    x = `MIC_DC + `MIC_A * $sin(6.283185307 * 1000.0 * t_s) + `MIC_A * $sin(6.283185307 * 3000.0 * t_s);
    integ = integ + x - (m_data ? 1.0 : -1.0);
    m_data <= (integ >= 0.0);
    pdm_bits = pdm_bits + 1;
  end

  // the UART
  localparam real BIT = (`DIV + 1) * 20.0;
  reg [7:0] b; integer k; integer lines;
  initial lines = 0;
  always begin
    @(negedge uart_tx);
    #(BIT * 1.5);
    for (k = 0; k < 8; k = k + 1) begin b[k] = uart_tx; #BIT; end
    $write("%c", b); $fflush;
    if (b == "\n") lines = lines + 1;
  end

  initial begin
    #1000 rst_btn_n = 0;
    #2000 rst_btn_n = 1;
  end
  initial begin
    // lines: the banner, the self-test, then the reports. SW2 (amp) goes up after the first report.
    wait (lines >= 3);
    sw[2] = 1'b1;
    wait (lines >= 2 + `LINES);
    #20000;
    $display("[tb] %0d PDM bits driven; AUD_SD=%b; display digits=%h", pdm_bits, aud_sd, dut.u_soc.gpio_out[31:16]);
    $finish;
  end
  initial begin #400000000 $display("[tb] TIMEOUT"); $finish; end
endmodule

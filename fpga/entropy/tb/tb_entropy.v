// tb_entropy.v — entropy_board with the mock source: two captures (DIV 1 and DIV 3); every data bit is checked
// against the mock source's sequence, and the header and checksum against the protocol in entropy_board.v.
// Then restart captures (DIV 1 and DIV 2): the mock restarts from the same state at every reset, so every row of
// 1024 samples must be identical, and not constant.
`timescale 1ns/1ps
module tb_entropy;
  localparam CPB = 8, LOG2_N = 11, NB = 1 << (LOG2_N - 3);
  reg clk100 = 0; always #5 clk100 = ~clk100;
  reg rstn = 0; reg rxd = 1; wire txd; wire [15:0] led;
  entropy_board #(.LOG2_N(LOG2_N), .CLKS_PER_BIT(CPB), .USE_MMCM(0)) dut (
    .CLK100MHZ(clk100), .CPU_RESETN(rstn), .UART_TXD_IN(rxd), .UART_RXD_OUT(txd), .LED(led));
  wire clk = dut.clk;

  // reference: record the mock source's raw_bit on every clock since reset release
  reg ref_bits [0:200000]; integer nref = 0;
  always @(posedge clk) if (dut.rst_n && dut.u_src.raw_valid) begin ref_bits[nref] = dut.u_src.raw_bit; nref = nref + 1; end

  task send(input [7:0] b); integer i; begin
    rxd = 0; repeat (CPB) @(posedge clk);
    for (i = 0; i < 8; i = i + 1) begin rxd = b[i]; repeat (CPB) @(posedge clk); end
    rxd = 1; repeat (CPB) @(posedge clk);
  end endtask
  task recv(output [7:0] b); integer i; begin
    @(negedge txd); repeat (CPB/2) @(posedge clk);
    for (i = 0; i < 8; i = i + 1) begin repeat (CPB) @(posedge clk); b[i] = txd; end
    repeat (CPB) @(posedge clk);
  end endtask

  integer errors = 0;
  reg [7:0] data [0:NB-1];
  task capture(input [15:0] dv); reg [7:0] b; integer k, j, start, s; reg [31:0] sum, got; begin
    send("C"); send(dv[15:8]); send(dv[7:0]);
    // first sample is taken when the state machine enters S_CAP and the divider count reaches dv-1
    recv(b); if (b !== 8'hC3) begin errors = errors + 1; $display("hdr0 %h", b); end
    recv(b); if (b !== "E")   begin errors = errors + 1; $display("hdr1 %h", b); end
    recv(b); if (b !== dv[15:8]) errors = errors + 1;
    recv(b); if (b !== dv[7:0])  errors = errors + 1;
    sum = 0; start = -1;
    for (k = 0; k < NB; k = k + 1) begin recv(b); data[k] = b; sum = sum + b; end
    // where in the reference stream the capture began: the first offset that matches the first 64 samples
    for (s = 0; s < nref && start < 0; s = s + 1) begin
      start = s;
      for (j = 0; j < 64; j = j + 1) if (ref_bits[s + j*dv] !== data[j/8][j%8]) start = -1;
    end
    if (start < 0) begin errors = errors + 1; $display("no alignment"); end
    else for (k = 0; k < NB; k = k + 1) for (j = 0; j < 8; j = j + 1)
      if (ref_bits[start + (8*k + j)*dv] !== data[k][j]) begin
        errors = errors + 1; if (errors < 5) $display("bit %0d of byte %0d wrong (div %0d)", j, k, dv);
      end
    got = 0; for (j = 0; j < 4; j = j + 1) begin recv(b); got = {got[23:0], b}; end
    if (got !== sum) begin errors = errors + 1; $display("sum %h != %h", got, sum); end
    $display("capture div %0d: %0d bytes, start %0d, errors so far %0d", dv, NB, start, errors);
  end endtask

  task restart(input [15:0] dv); reg [7:0] b; integer k, j, ones; reg [31:0] sum, got; begin
    send("R"); send(dv[15:8]); send(dv[7:0]);
    recv(b); if (b !== 8'hC3) errors = errors + 1;
    recv(b); if (b !== "R") begin errors = errors + 1; $display("restart hdr %h", b); end
    recv(b); recv(b);
    sum = 0; ones = 0;
    for (k = 0; k < NB; k = k + 1) begin recv(b); data[k] = b; sum = sum + b; end
    for (k = 128; k < NB; k = k + 1) if (data[k] !== data[k - 128]) begin
      errors = errors + 1; if (errors < 5) $display("restart div %0d: byte %0d differs from the row before", dv, k); end
    for (k = 0; k < 128; k = k + 1) for (j = 0; j < 8; j = j + 1) ones = ones + data[k][j];
    if (ones == 0 || ones == 1024) begin errors = errors + 1; $display("restart row constant"); end
    got = 0; for (j = 0; j < 4; j = j + 1) begin recv(b); got = {got[23:0], b}; end
    if (got !== sum) begin errors = errors + 1; $display("restart sum %h != %h", got, sum); end
    $display("restart div %0d: %0d rows identical (row ones %0d), errors so far %0d", dv, NB / 128, ones, errors);
  end endtask

  initial begin
    repeat (20) @(posedge clk100); rstn = 1;
    wait (dut.rst_n); repeat (10) @(posedge clk);
    capture(16'd1);
    capture(16'd3);
    restart(16'd1);
    restart(16'd2);
    if (led[15:8] !== 8'd4) begin errors = errors + 1; $display("capture count %0d", led[15:8]); end
    if (errors == 0) $display("PASS"); else $display("FAIL %0d", errors);
    $finish;
  end
  initial begin #200_000_000; $display("FAIL timeout"); $finish; end
endmodule

// mock_ro_source.v — testbench stand-in for zkr_ro_source (the real rings cannot be simulated): a 16-bit LFSR
// whose output bit, one per clock, the testbench predicts exactly.
module zkr_ro_source #(parameter N_RO = 8, parameter SAMPLE_DIV = 1)(
  input wire clk, rst_n, output reg raw_bit, output reg raw_valid);
  reg [15:0] lfsr;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin lfsr <= 16'hACE1; raw_bit <= 1'b0; raw_valid <= 1'b0; end
    else begin lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]}; raw_bit <= lfsr[0]; raw_valid <= 1'b1; end
endmodule

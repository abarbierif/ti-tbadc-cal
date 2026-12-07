module decoder #(
  parameter IN_WIDTH=8
)(
  input [IN_WIDTH-1:0] din,
  output [(2**IN_WIDTH)-1:0] dout
);

  logic [(2**IN_WIDTH):0] dec_shift;
  assign dec_shift = 1 << din;
  assign dout = dec_shift[(2**IN_WIDTH):1];

endmodule

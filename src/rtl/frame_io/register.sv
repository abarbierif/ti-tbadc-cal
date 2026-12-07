module register #(
  parameter WIDTH=16
)(
  input clk,
  input rst,
  input en,
  input [WIDTH-1:0] din,
  output reg [WIDTH-1:0] dout
);

  always @(posedge clk) begin
    if(rst)     dout <= 0;
    else if(en) dout <= din;
  end

endmodule

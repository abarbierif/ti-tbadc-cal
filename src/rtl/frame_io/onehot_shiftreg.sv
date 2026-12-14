module onehot_shiftreg #(
  parameter WIDTH = 8
)(
  input logic clk,
  input logic rst,
  input logic en,
  output logic [WIDTH-1:0] dout
);

  always_ff @(posedge clk) begin
    if(rst) begin
      dout <= {{(WIDTH-1){1'b0}}, 1'b1};
    end else begin
      if(en) begin
        dout <= {dout[WIDTH-2:0], 1'b0};
      end
    end
  end

endmodule

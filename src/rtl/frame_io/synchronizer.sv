module synchronizer #(
  parameter WIDTH=8
)(
  input clk,
  input rst,
  input [WIDTH-1:0] d,
  output logic [WIDTH-1:0] q
);

  logic [WIDTH-1:0] d2;

  always_ff @(posedge clk) begin
    if(rst) begin
      d2 <= 0;
      q  <= 0; 
    end else begin
      d2 <= d;
      q  <= d2;
    end
  end

endmodule

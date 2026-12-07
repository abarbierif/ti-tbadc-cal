module counter #(
  parameter MAX_COUNT=128
)(
  input clk,
  input rst,
  input en,
  output logic [$clog2(MAX_COUNT)-1:0] count
);

  always_ff @(posedge clk)begin
    if(rst) begin
      count <= 0;
    end else begin
      if(count >= MAX_COUNT-1) begin
        count <= 0;
      end else if(en) begin
        count <= count + 1;
      end
    end
  end

endmodule

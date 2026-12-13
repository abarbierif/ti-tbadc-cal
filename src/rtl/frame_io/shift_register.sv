module shift_register #(
  parameter WIDTH = 8,
  parameter NUM_INPUTS = 8
)(
  input logic clk,
  input logic rst,
  input logic en,
  input logic [WIDTH-1:0] data_in,
  output logic [NUM_INPUTS*WIDTH-1:0] data_out
);

  logic [(NUM_INPUTS*WIDTH)-1:0] shift_reg;

  always_ff @(posedge clk) begin
    if(rst) begin
      shift_reg <= 0;
    end else begin
      if(en) begin
        shift_reg <= {shift_reg[((NUM_INPUTS*WIDTH)-WIDTH)-1:0], data_in};
      end
    end
  end

  assign data_out = shift_reg;

endmodule

module mux #(
  parameter WIDTH = 8,
  parameter NUM_INPUTS = 8
)(
  input [NUM_INPUTS-1:0][WIDTH-1:0] data_in,
  input [$clog2(NUM_INPUTS)-1:0] sel,
  output [WIDTH-1:0] data_out
);
  
  assign data_out = data_in[sel];

endmodule

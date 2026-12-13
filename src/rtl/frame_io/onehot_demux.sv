module onehot_demux #(
  parameter WIDTH = 8,
  parameter NUM_OUTPUTS = 8
)(
  input logic [WIDTH-1:0] din,
  input logic [NUM_OUTPUTS-1:0] sel,
  output logic [WIDTH-1:0] dout [NUM_OUTPUTS-1:0]
);

  always_comb begin
    dout = '{default: '0};
    for(integer i=0; i<NUM_OUTPUTS; i=i+1) begin
      if(sel[i]) dout[i] = din;
    end
  end

endmodule

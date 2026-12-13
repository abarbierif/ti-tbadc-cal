module onehot_mux #(
  parameter WIDTH = 8,
  parameter NUM_INPUTS = 8
)(
  input  logic [WIDTH-1:0] din [NUM_INPUTS-1:0],
  input  logic [NUM_INPUTS-1:0] sel,
  output logic  [WIDTH-1:0] dout
);
  
  always_comb begin
    dout = 0;
    for(integer i=0; i<NUM_INPUTS; i=i+1) begin
      if(sel[i]) dout = din[i];
    end
  end

endmodule

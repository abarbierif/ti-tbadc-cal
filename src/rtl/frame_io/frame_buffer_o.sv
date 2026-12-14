module frame_buffer_o #(
  parameter NUM_INPUTS = 8,
  parameter WIDTH      = 8 
)(
  input  logic clk,
  input  logic rst,
  input  logic read,
  input  logic ivalid,
  input  logic iready,
  input  logic [WIDTH-1:0] din [0:NUM_INPUTS-1],
  output logic [WIDTH-1:0] dout,
  output logic ovalid,
  output logic oready
);
 
  logic [NUM_INPUTS-1:0] addr_sel;
  logic [WIDTH-1:0] mux_din [0:NUM_INPUTS-1]; 
  logic shift, clear;
  
  genvar i;
  for(i=0; i<NUM_INPUTS; i=i+1) begin
    register #(.WIDTH(WIDTH)) register_inst(
      .clk(clk),
      .rst(rst || clear),
      .en(ivalid && oready),
      .din(din[i]),
      .dout(mux_din[i])
    );
  end

  onehot_shiftreg #(.WIDTH(NUM_INPUTS)) onehot_shiftreg_inst(
    .clk(clk),
    .rst(rst || clear),
    .en(shift),
    .dout(addr_sel)
  );

  onehot_mux #(.WIDTH(WIDTH), .NUM_INPUTS(NUM_INPUTS)) onehot_mux_inst(
    .din(mux_din),
    .sel(addr_sel),
    .dout(dout)
  );

  frame_buffer_o_fsm frame_buffer_o_fsm_inst(
    .clk(clk),
    .rst(rst),
    .read(read),
    .frame_ready(addr_sel[NUM_INPUTS-1] && read && iready),
    .shift(shift),
    .iready(iready),
    .ivalid(ivalid),
    .ovalid(ovalid),
    .oready(oready),
    .clear(clear)
  );

endmodule

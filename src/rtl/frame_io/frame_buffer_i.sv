module frame_buffer_i #(
  parameter NUM_INPUTS = 8,
  parameter WIDTH      = 8 
)(
  input  logic clk,
  input  logic rst,
  input  logic write,
  input  logic ivalid,
  input  logic iready,
  input  logic [WIDTH-1:0] din,
  output logic [WIDTH-1:0] dout [0:NUM_INPUTS-1],
  output logic ovalid,
  output logic oready
);
 
  logic [NUM_INPUTS-1:0] addr_sel;
  logic [WIDTH-1:0] demux_dout [0:NUM_INPUTS-1]; 
  logic shift, clear;

  onehot_shiftreg #(.WIDTH(NUM_INPUTS)) onehot_shiftreg_inst(
    .clk(clk),
    .rst(rst || clear),
    .en(shift),
    .dout(addr_sel)
  );

  onehot_demux #(.WIDTH(WIDTH), .NUM_OUTPUTS(NUM_INPUTS)) onehot_demux_inst(
    .din(din),
    .sel(addr_sel),
    .dout(demux_dout)
  );

  genvar i;
  for(i=0; i<NUM_INPUTS; i=i+1) begin
    register #(.WIDTH(WIDTH)) register_inst(
      .clk(clk),
      .rst(rst || clear),
      .en(addr_sel[i] && write && ivalid && oready),
      .din(demux_dout[i]),
      .dout(dout[i])
    );
  end

  frame_buffer_i_fsm frame_buffer_i_fsm_inst(
    .clk(clk),
    .rst(rst),
    .write(write),
    .frame_ready(addr_sel[NUM_INPUTS-1] && write && ivalid),
    .shift(shift),
    .iready(iready),
    .ivalid(ivalid),
    .ovalid(ovalid),
    .oready(oready),
    .clear(clear)
  );

endmodule

module frame_buffer_o #(
  parameter NUM_ADC      = 8,
  parameter SAMPLE_WIDTH = 8 
)(
  input logic clk,
  input logic rst,
  input logic write,
  input logic ivalid,
  input logic iready,
  input logic [SAMPLE_WIDTH-1:0] data_in,
  output logic [SAMPLE_WIDTH-1:0] data_out [NUM_ADC-1:0],
  output logic ovalid,
  output logic oready
);
  
  logic [NUM_ADC*SAMPLE_WIDTH-1:0] sample_buffer;
  logic [NUM_ADC-1:0] valid_buffer;
  logic frame_ready;
  logic shift;
  logic frame_ovalid;
  logic shift_rst;
  logic clear;

  assign shift_rst = rst || clear;  
  
  shift_register #(.WIDTH(SAMPLE_WIDTH), .NUM_INPUTS(NUM_ADC)) data_shift_register(
    .clk(clk),
    .rst(shift_rst),
    .en(shift),
    .data_in(data_in),
    .data_out(sample_buffer)
  );

  shift_register #(.WIDTH(1), .NUM_INPUTS(NUM_ADC)) valid_shift_register(
    .clk(clk),
    .rst(shift_rst),
    .en(shift),
    .data_in(ivalid),
    .data_out(valid_buffer)
  );

  frame_buffer_fsm frame_buffer_i_fsm_inst(
    .clk(clk),
    .rst(rst),
    .write(write),
    .ivalid(ivalid),
    .iready(iready),
    .frame_ready(frame_ready),
    .shift(shift),
    .ovalid(frame_ovalid),
    .oready(oready),
    .clear(clear)
  );

  assign frame_ready  = &(valid_buffer);
  assign ovalid = frame_ovalid;

  always_comb begin
    for (int i=0; i<NUM_ADC; i=i+1) begin
      data_out[i] = sample_buffer[i*SAMPLE_WIDTH +: SAMPLE_WIDTH];
    end
  end
  
endmodule

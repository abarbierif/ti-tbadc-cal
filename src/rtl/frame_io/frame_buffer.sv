module frame_buffer #(
  parameter NUM_ADC      = 8,
  parameter SAMPLE_WIDTH = 8 
)(
  input clk,
  input rst,
  input write,
  input data_in_valid,
  input [SAMPLE_WIDTH-1:0] data_in,
  output [SAMPLE_WIDTH-1:0] data_out,
  output data_out_valid
);
  
  localparam DUMMY_DATA = {SAMPLE_WIDTH{1'b1}};

  logic fill_ready;
  logic flush_ready;
  logic shift;
  logic [SAMPLE_WIDTH-1:0] src_din;
  logic src_valid;
  logic sel_valid, sel_din;

  assign src_din = sel_din ? DUMMY_DATA : data_in;
  assign src_valid = sel_valid ? 1'b0: data_in_valid;

  shift_register #(.WIDTH(SAMPLE_WIDTH), .NUM_INPUTS(NUM_ADC)) data_shift_register(
    .clk(clk),
    .rst(rst),
    .en(shift),
    .data_in(src_din),
    .data_out(data_out)
  );

  shift_register #(.WIDTH(1), .NUM_INPUTS(NUM_ADC)) valid_shift_register(
    .clk(clk),
    .rst(rst),
    .en(shift),
    .data_in(src_valid),
    .data_out(data_out_valid)
  );

  frame_buffer_fsm frame_buffer_fsm_inst(
    .clk(clk),
    .rst(rst),
    .write(write),
    .valid(data_in_valid),
    .fill_ready(fill_ready),
    .flush_ready(flush_ready),
    .shift(shift),
    .sel_din(sel_din),
    .sel_valid(sel_valid)
  );

  logic data_out_valid_reg;  
  always_ff @(posedge clk) begin
    if(rst) begin
      data_out_valid_reg <= 0;
    end else begin
      data_out_valid_reg <= data_out_valid;
    end
  end

  assign fill_ready  = data_out_valid & ~data_out_valid_reg;
  assign flush_ready = ~data_out_valid & data_out_valid_reg;
  
endmodule

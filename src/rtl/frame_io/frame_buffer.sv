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
  logic shift_valid_out;
  logic [SAMPLE_WIDTH-1:0] src_din;
  logic src_valid;
  logic flush;

  assign src_din = flush ? DUMMY_DATA : data_in;
  assign src_valid = flush ? 1'b0: data_in_valid;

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
    .data_out(shift_valid_out)
  );

  frame_buffer_fsm frame_buffer_fsm_inst(
    .clk(clk),
    .rst(rst),
    .write(write),
    .valid(data_in_valid),
    .fill_ready(fill_ready),
    .flush_ready(flush_ready),
    .shift(shift),
    .flush(flush)
  );

  logic shift_valid_out_reg;  
  always_ff @(posedge clk) begin
    if(rst) begin
      shift_valid_out_reg <= 0;
    end else begin
      shift_valid_out_reg <= shift_valid_out;
    end
  end

  assign fill_ready  = shift_valid_out & ~shift_valid_out_reg;
  assign flush_ready = ~shift_valid_out & shift_valid_out_reg; 
  assign data_out_valid = shift_valid_out & flush;
  
endmodule

/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */
`default_nettype none
module tt_um_ti_tbadc_cal (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // All output pins must be assigned. If not used, assign to 0.
  //assign uo_out  = ui_in + uio_in;  // Example: ou_out is the sum of ui_in and uio_in
  assign uio_out[5:0] = 0;
  assign uio_oe  = 8'b1111_0000;

  // List all unused inputs to prevent warnings
  wire _unused = &{uio_in[7:3], ena, 1'b0};

  // Parameters
  localparam NUM_ADC = 4;
  localparam SAMPLE_WIDTH = 8;
  localparam BATCH_SIZE = 1024;

  logic [SAMPLE_WIDTH-1:0] sample_buffer [NUM_ADC-1:0];
  logic [SAMPLE_WIDTH-1:0] g_o_corrected [NUM_ADC-1:0]; 

  logic frame_buffer_i_ovalid, frame_buffer_i_oready, frame_buffer_o_oready;;
  logic gain_offset_oready, gain_offset_ovalid; 

  frame_buffer_i #(
    .NUM_INPUTS(NUM_ADC),
    .WIDTH(SAMPLE_WIDTH)
  ) frame_buffer_i_inst (
    .clk(clk),
    .rst(!rst_n),
    .write(uio_in[0]),
    .ivalid(uio_in[1]),
    .iready(gain_offset_oready),
    .din(ui_in),
    .dout(sample_buffer),
    .ovalid(frame_buffer_i_ovalid),
    .oready(frame_buffer_i_oready)
  );

  gain_offset_top #(
    .N_CHANNELS(NUM_ADC),
    .ADC_WORD_W(SAMPLE_WIDTH),
    .MU_G(3),
    .BATCH_S(BATCH_SIZE),
    .OUTPUT_W(SAMPLE_WIDTH)
  ) gain_offset_u (
    .clk(clk),
    .rst_n(rst_n),
    .valid_i(frame_buffer_i_ovalid),
    .ready_o(gain_offset_oready),
    .adc_sample_i(sample_buffer),
    .valid_o(gain_offset_ovalid),
    .ready_i(frame_buffer_o_oready),
    .g_o_corrected_sample_o(g_o_corrected)
  );

  skew_estimator #(
    .N_CHANNELS(NUM_ADC),
    .DATA_W(SAMPLE_WIDTH),
    .VDL_W(8),
    .WIN_LOG2(10),
    .NYQUIST_EVEN(0)
  ) skew_estimator_inst (
    .clk(clk),
    .rst_n(rst_n),
    .valid_i(gain_offset_ovalid),
    .sample_i(g_o_corrected),
    .vdl_code_o(),
    .valid_o(uio_out[7])
  );

  frame_buffer_o #(
    .NUM_INPUTS(NUM_ADC),
    .WIDTH(SAMPLE_WIDTH)
  ) frame_buffer_o_inst (
    .clk(clk),
    .rst(!rst_n),
    .read(uio_in[2]),
    .ivalid(gain_offset_ovalid),
    .iready(gain_offset_oready),
    .din(g_o_corrected),
    .dout(uo_out),
    .ovalid(uio_out[6]),
    .oready(frame_buffer_o_oready)
  );

endmodule

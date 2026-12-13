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
  assign uio_oe  = 8'b0000_1111;

  // List all unused inputs to prevent warnings
  wire _unused = &{uio_in[7:2], ena, 1'b0};

  // Parameters
  localparam NUM_ADC = 4;
  localparam SAMPLE_WIDTH = 8;
  localparam BATCH_SIZE = 1024;

  logic [SAMPLE_WIDTH-1:0] sample_buffer [NUM_ADC-1:0];
  logic [SAMPLE_WIDTH-1:0] g_o_corrected [NUM_ADC-1:0]; 

  frame_buffer_i #(
    .NUM_ADC(NUM_ADC),
    .SAMPLE_WIDTH(SAMPLE_WIDTH)
  ) frame_i_u (
    .clk(clk),
    .rst(!rst_n),
    .write(uio_in[0]),
    .ivalid(uio_in[1]),
    .iready(1'b1),
    .data_in(ui_in[7:0]),
    .data_out(sample_buffer),
    .ovalid(uio_out[7]),
    .oready(uio_out[6])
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
    .adc_sample_i(sample_buffer),
    .g_o_corrected_sample_o(g_o_corrected)
  );

  assign uo_out = g_o_corrected[0]; // LSB byte 

endmodule

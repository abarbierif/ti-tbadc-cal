/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */
`default_nettype none
module tt_um_ti_tbadc_cal (
    input  wire [7:0] ui_in,    // Dedicated inputs: sample_in[7:0]
    output wire [7:0] uo_out,   // Dedicated outputs: out_sel ? vdl_dout : sample_dout
    input  wire [7:0] uio_in,   // IOs: [0]=write, [1]=ivalid, [2]=read, [3]=out_sel
    output wire [7:0] uio_out,  // IOs: [7]=vdl_ovalid, [6]=sample_ovalid, [5]=0, [4]=in_ready
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // Parameters
  localparam int NUM_ADC       = 4;
  localparam int SAMPLE_WIDTH  = 8;
  localparam int VDL_W         = 8;
  localparam int BATCH_SIZE    = 1024;
  localparam int SKEW_WIN_LOG2 = 10;

  logic [SAMPLE_WIDTH-1:0]        sample_buffer_u [0:NUM_ADC-1];
  logic signed [SAMPLE_WIDTH-1:0] sample_buffer   [NUM_ADC];
  logic signed [SAMPLE_WIDTH-1:0] g_o_corrected   [NUM_ADC];
  logic [SAMPLE_WIDTH-1:0]        g_o_corrected_u [0:NUM_ADC-1];

  logic [NUM_ADC-2:0][VDL_W-1:0]  vdl_code;
  logic [VDL_W-1:0]               vdl_code_u [0:NUM_ADC-2];

  logic [SAMPLE_WIDTH-1:0]        sample_dout;
  logic [VDL_W-1:0]               vdl_dout;

  logic frame_buffer_i_ovalid, frame_buffer_i_oready;
  logic gain_offset_oready, gain_offset_ovalid;
  logic frame_buffer_o_oready, sample_ovalid;
  logic skew_valid_o, vdl_ovalid, vdl_buffer_o_oready;
  logic out_sel;

  assign out_sel = uio_in[3];

  // IO direction & pin mapping
  assign uio_oe       = 8'b1111_0000;
  assign uo_out       = out_sel ? vdl_dout : sample_dout;
  assign uio_out[7]   = vdl_ovalid;
  assign uio_out[6]   = sample_ovalid;
  assign uio_out[5]   = 1'b0;
  assign uio_out[4]   = frame_buffer_i_oready;
  assign uio_out[3:0] = 4'b0000;

  // List all unused inputs/internal flags to prevent lint warnings
  wire _unused = &{uio_in[7:4], ena, vdl_buffer_o_oready, 1'b0};

  // Preserve channel order 0..NUM_ADC-1 and signed/unsigned boundaries cleanly
  for (genvar i = 0; i < NUM_ADC; i++) begin : gen_ch_conv
    assign sample_buffer[i]   = $signed(sample_buffer_u[i]);
    assign g_o_corrected_u[i] = $unsigned(g_o_corrected[i]);
  end

  for (genvar k = 0; k < NUM_ADC - 1; k++) begin : gen_vdl_unpack
    assign vdl_code_u[k] = vdl_code[k];
  end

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
    .dout(sample_buffer_u),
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
    .VDL_W(VDL_W),
    .WIN_LOG2(SKEW_WIN_LOG2),
    .NYQUIST_EVEN(0)
  ) skew_estimator_inst (
    .clk(clk),
    .rst_n(rst_n),
    .valid_i(gain_offset_ovalid && frame_buffer_o_oready),
    .sample_i(g_o_corrected),
    .vdl_code_o(vdl_code),
    .valid_o(skew_valid_o)
  );

  frame_buffer_o #(
    .NUM_INPUTS(NUM_ADC),
    .WIDTH(SAMPLE_WIDTH)
  ) frame_buffer_o_inst (
    .clk(clk),
    .rst(!rst_n),
    .read(uio_in[2] && !out_sel),
    .ivalid(gain_offset_ovalid),
    .iready(1'b1),
    .din(g_o_corrected_u),
    .dout(sample_dout),
    .ovalid(sample_ovalid),
    .oready(frame_buffer_o_oready)
  );

  frame_buffer_o #(
    .NUM_INPUTS(NUM_ADC - 1),
    .WIDTH(VDL_W)
  ) vdl_buffer_o_inst (
    .clk(clk),
    .rst(!rst_n),
    .read(uio_in[2] && out_sel),
    .ivalid(skew_valid_o),
    .iready(1'b1),
    .din(vdl_code_u),
    .dout(vdl_dout),
    .ovalid(vdl_ovalid),
    .oready(vdl_buffer_o_oready)
  );

endmodule
`default_nettype wire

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
  assign {uio_out[7:5], uio_out[3:0]} = 0;
  assign uio_in[7:2] = 0;
  assign uio_oe  = 8'b0000_1111;

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, 1'b0};

  // Parameters
  localparam NUM_ADC = 4;
  localparam SAMPLE_WIDTH = 8;

  frame_buffer #(.NUM_ADC(NUM_ADC), .SAMPLE_WIDTH(SAMPLE_WIDTH)) frame_i(
    .clk(clk),
    .rst(!rst_n),
    .write(uio_in[0]),
    .data_in_valid(uio_in[1]),
    .data_in(ui_in),
    .data_out(uo_out),
    .data_out_valid(uio_out[4])
  );

endmodule

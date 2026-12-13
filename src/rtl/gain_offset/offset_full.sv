module offset_full #(
  parameter N_CHANNELS = 4,
  parameter MU_G = 3,// MU_G = 3 => mu_g = 0.125
  parameter BATCH_S = 1024,
  parameter CORRECTED_W = 17
)(
  input logic clk_i,
  input logic rst_ni,
  input logic ce_i,
  input logic batch_strobe_i,
  input logic en_i,
  input logic signed [CORRECTED_W-1:0] g_corrected_sample_i [N_CHANNELS], // S17.8

  output logic signed [CORRECTED_W-1:0] o_corrected_sample_o [N_CHANNELS], // S17.8
  output logic reff_done_o
);

  localparam ESTIMATION_W = CORRECTED_W - 0 + $clog2(BATCH_S); // drops 0 fractional bits
  localparam REFERENCE_W = ESTIMATION_W + $clog2(N_CHANNELS);
  localparam COEFF_W = 18;

  logic [ESTIMATION_W-1:0] o_estimation [N_CHANNELS]; // S27.18
  logic signed [REFERENCE_W-1:0] o_reference; // S29.20

  logic signed [CORRECTED_W-1:0] o_corrected_sample [N_CHANNELS]; // S17.8

  logic reff_done;

  assign o_corrected_sample_o = o_corrected_sample;
  assign reff_done_o = reff_done;

  genvar i;
  generate
    for (i = 0; i < N_CHANNELS; i++) begin
      offset_correction 
      #(
        .MU_G         (MU_G         ),
        .ESTIMATION_W (ESTIMATION_W ),
        .REFERENCE_W  (REFERENCE_W  ),
        .CORRECTED_W  (CORRECTED_W  ),
        .COEFF_W      (COEFF_W      )
      )
      u_offset_correction(
        .clk_i                (clk_i                  ),
        .rst_ni               (rst_ni                 ),
        .ce_i                 (ce_i                   ),
        .reff_done            (reff_done              ),
        .g_corrected_sample_i         (g_corrected_sample_i [i]       ),
        .o_estimation_i       (o_estimation [i]       ),
        .o_reference_i        (o_reference            ),
        .o_corrected_sample_o (o_corrected_sample [i] )
      );
      
      offset_estimation 
      #(
        .CORRECTED_W  (CORRECTED_W  ),
        .ESTIMATION_W (ESTIMATION_W ),
        .BATCH_S      (BATCH_S      )
      )
      u_offset_estimation(
        .clk_i                (clk_i                  ),
        .rst_ni               (rst_ni                 ),
        .ce_i                 (ce_i                   ),
        .batch_strobe_i       (batch_strobe_i           ),
        .en_i                 (en_i                     ),
        .o_corrected_sample_i (o_corrected_sample [i] ),
        .o_estimation_o       (o_estimation [i]       )
      );      
    end
  endgenerate
  
  reference 
  #(
    .N_CHANNELS   (N_CHANNELS   ),
    .ESTIMATION_W (ESTIMATION_W ),
    .REFERENCE_W  (REFERENCE_W  ),
    .SIGNED       (1            )
  )
  u_reference(
    .clk_i          (clk_i          ),
    .rst_ni         (rst_ni         ),
    .ce_i           (ce_i           ),
    .batch_strobe_i (batch_strobe_i ),
    .estimation_i   (o_estimation ),
    .reference_o    (o_reference  ),
    .done_o         (reff_done    )
  );
  


endmodule: offset_full
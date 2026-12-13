module gain_full #(
  parameter N_CHANNELS = 4,
  parameter ADC_WORD_W = 8,
  parameter MU_G = 3,// MU_G = 3 => mu_g = 0.125
  parameter BATCH_S = 1024,
  parameter CORRECTED_W = 17
)(
  input logic clk,
  input logic rst_n,
  input logic ce_i,
  input logic batch_strobe_i,
  input logic en_i,
  input logic signed [ADC_WORD_W-1:0] adc_sample_i [N_CHANNELS], // S8.0

  output logic signed [CORRECTED_W-1:0] g_corrected_sample_o [N_CHANNELS], // S17.8
  output logic reff_done_o
);

  localparam ESTIMATION_W = 24;
  localparam REFERENCE_W = ESTIMATION_W + $clog2(N_CHANNELS);
  localparam COEFF_W = 23;

  logic [ESTIMATION_W-1:0] g_estimation [N_CHANNELS]; // U24.9
  logic [REFERENCE_W-1:0] g_reference; // U26.11

  logic signed [CORRECTED_W-1:0] g_corrected_sample [N_CHANNELS]; // S17.8

  logic reff_done;

  assign g_corrected_sample_o = g_corrected_sample;
  assign reff_done_o = reff_done;


  genvar i;
  generate
    for (i = 0; i < N_CHANNELS; i++) begin
      gain_correction 
      #(
        .ADC_WORD_W   (ADC_WORD_W   ),
        .MU_G         (MU_G         ),
        .ESTIMATION_W (ESTIMATION_W ),
        .REFERENCE_W  (REFERENCE_W  ),
        .CORRECTED_W  (CORRECTED_W  ),
        .COEFF_W      (COEFF_W      )
      )
      u_gain_correction(
        .clk_i                (clk                    ),
        .rst_ni               (rst_n                  ),
        .ce_i                 (ce_i                   ),
        .reff_done            (reff_done              ),
        .adc_sample_i         (adc_sample_i [i]       ),
        .g_estimation_i       (g_estimation [i]       ),
        .g_reference_i        (g_reference            ),
        .g_corrected_sample_o (g_corrected_sample [i] )
      );
      
      gain_estimation 
      #(
        .CORRECTED_W  (CORRECTED_W  ),
        .ESTIMATION_W (ESTIMATION_W ),
        .BATCH_S      (BATCH_S      )
      )
      u_gain_estimation(
        .clk_i                (clk                    ),
        .rst_ni               (rst_n                  ),
        .ce_i                 (ce_i                   ),
        .batch_strobe_i       (batch_strobe_i         ),
        .en_i                 (en_i                   ),
        .g_corrected_sample_i (g_corrected_sample [i] ),
        .g_estimation_o       (g_estimation [i]       )
      );      
    end
  endgenerate
  
  reference 
  #(
    .N_CHANNELS   (N_CHANNELS   ),
    .ESTIMATION_W (ESTIMATION_W ),
    .REFERENCE_W  (REFERENCE_W  )
  )
  u_reference(
    .clk_i          (clk          ),
    .rst_ni         (rst_n        ),
    .ce_i           (ce_i         ),
    .batch_strobe_i (batch_strobe_i ),
    .estimation_i   (g_estimation ),
    .reference_o    (g_reference  ),
    .done_o         (reff_done    )
  );
  


endmodule: gain_full

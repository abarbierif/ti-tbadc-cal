




module gain_full #(
  parameter N_CHANNELS = 4,
  parameter ADC_WORD_W = 8,
  parameter MU_G = 1,// the number represents 2^-n, ej: MU_G = 2 => mu_g = 0.25
  parameter BATCH_S = 1024,
  parameter CORRECTED_W = 16
)(
  input logic clk_i, 
  input logic rst_ni,
  input logic [ADC_WORD_W-1:0] adc_sample_i [N_CHANNELS],

  output logic [CORRECTED_W-1:0] g_corrected_sample_o [N_CHANNELS]
);

  localparam ESTIMATION_W = 16;
  localparam REFERENCE_W = 16;
  localparam COEFF_W = 16;
  localparam COUNT_W = $clog2(BATCH_S + 1);

  logic [ESTIMATION_W-1:0] g_estimation [N_CHANNELS];
  logic [REFERENCE_W-1:0] g_reference;

  logic [CORRECTED_W-1:0] g_corrected_sample [N_CHANNELS];

  logic [COUNT_W:0]batch_count;
  logic batch_strobe;
  logic en;
  logic [2:0] wait_count;
 
  logic reff_done;

  assign g_corrected_sample_o = g_corrected_sample;

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      batch_strobe <= 1'b0;
      batch_count <= '0;
      en <= 1'b0;
      wait_count <= 4;
    end else begin
      batch_strobe <= 1'b0;
      if (reff_done) begin
        wait_count <= 5;
      end else if (wait_count != 0) begin
        wait_count <= wait_count - 1'b1;
        if (wait_count == 1)
          en <= 1'b1;
      end
      if (en) begin
        batch_count <= batch_count + 1;
        if (batch_count == BATCH_S-1) begin
          batch_count <= '0;
          batch_strobe <= 1'b1;
          en <= 1'b0;
        end
      end
    end
  end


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
        .clk_i                (clk_i                  ),
        .rst_ni               (rst_ni                 ),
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
        .clk_i                (clk_i                  ),
        .rst_ni               (rst_ni                 ),
        .batch_strobe_i       (batch_strobe           ),
        .en_i                 (en                     ),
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
    .clk_i          (clk_i        ),
    .rst_ni         (rst_ni       ),
    .batch_strobe_i (batch_strobe ),
    .estimation_i   (g_estimation ),
    .reference_o    (g_reference  ),
    .done_o         (reff_done    )
  );
  


endmodule: gain_full

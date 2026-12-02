

//MANERJAR LOS BITS

module gain_correction #(
  parameter ADC_WORD_W = 8,
  parameter MU_G = 1,
  parameter ESTIMATION_W = 16,
  parameter REFERENCE_W = 16,
  parameter CORRECTED_W = 16,
  parameter COEFF_W = 16
)(
  input logic clk_i,
  input logic rst_ni,
  input logic reff_done,
  input logic [ADC_WORD_W-1:0] adc_sample_i,
  input logic [ESTIMATION_W-1:0] g_estimation_i,
  input logic [REFERENCE_W-1:0] g_reference_i,

  output logic [CORRECTED_W-1:0] g_corrected_sample_o
);

  localparam ERROR_W = (ESTIMATION_W > REFERENCE_W) ? ESTIMATION_W : REFERENCE_W;
  localparam LOCAL_CORRETED_W = ADC_WORD_W + COEFF_W;

  logic [ERROR_W:0] error_d, error_q;
  logic [COEFF_W-1:0] g_coeff_d, g_coeff_q;
  logic [LOCAL_CORRETED_W-1:0] g_corrected_sample_d;


  assign error_d = g_reference_i - g_estimation_i;

  assign g_coeff_d = g_coeff_q + (error_q >> MU_G);

  assign g_corrected_sample_d = adc_sample_i * g_coeff_q;

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      error_q <= '0;
      g_coeff_q <= '1;// THIS NEEDS TO BE ONE IN WHATEVER REPRESENTATION
      g_corrected_sample_o <= '0;
    end else begin
      if(reff_done) begin
        error_q <= error_d;
        g_coeff_q <= g_coeff_d;
        g_corrected_sample_o <= g_corrected_sample_d;
      end else begin
        error_q <= '0;
        g_coeff_q <= g_coeff_d;
        g_corrected_sample_o <= g_corrected_sample_d;
      end  
    end
  end


endmodule: gain_correction


module gain_correction #(
  parameter ADC_WORD_W = 8,
  parameter MU_G = 3,
  parameter ESTIMATION_W = 24,
  parameter REFERENCE_W = 26,
  parameter CORRECTED_W = 17,
  parameter COEFF_W = 23
)(
  input logic clk_i,
  input logic rst_ni,
  input logic ce_i,
  input logic reff_done,
  input logic signed [ADC_WORD_W-1:0] adc_sample_i, // S8.0
  input logic [ESTIMATION_W-1:0] g_estimation_i, // U24.9
  input logic [REFERENCE_W-1:0] g_reference_i, // U26.11

  output logic signed [CORRECTED_W-1:0] g_corrected_sample_o // S17.8
);

  localparam ERROR_W = (ESTIMATION_W > REFERENCE_W) ? ESTIMATION_W : REFERENCE_W;
  localparam APPLIED_W = 13;
  localparam LOCAL_CORRETED_W = ADC_WORD_W + APPLIED_W;
  localparam LOG2_N = REFERENCE_W - ESTIMATION_W;
  localparam APPLIED_SHIFT = COEFF_W - APPLIED_W;
  localparam CORRECTED_SHIFT = LOCAL_CORRETED_W - CORRECTED_W;

  localparam UPDATE_SHIFT = 9 + LOG2_N + 2*(ADC_WORD_W-1) + MU_G - (COEFF_W-1);
  localparam COEFF_MIN = 7 << (COEFF_W-4); // 0.875
  localparam COEFF_MAX = 9 << (COEFF_W-4); // 1.125

  logic signed [ERROR_W:0] error_d, error_q; // S27.11
  logic signed [COEFF_W:0] g_coeff_d; // S24.22
  logic [COEFF_W-1:0] g_coeff_q; // U23.22
  logic [APPLIED_W-1:0] g_applied; // U13.12
  logic signed [LOCAL_CORRETED_W-1:0] g_corrected_sample_d; // S21.12

  // shifteo hacia infinito positivo en ties 
  function automatic logic signed [63:0] half_up_shift(input logic signed [63:0] value, input int shift);
    if (shift <= 0) return value <<< -shift;
    return (value >>> shift) + $signed({1'b0, value[shift-1]}); 
  endfunction


  assign error_d = g_reference_i - (g_estimation_i << LOG2_N);

  assign g_coeff_d = g_coeff_q + half_up_shift(error_q, UPDATE_SHIFT);

  assign g_applied = half_up_shift(g_coeff_q, APPLIED_SHIFT);

  assign g_corrected_sample_d = adc_sample_i * $signed({1'b0, g_applied}) + (1 <<< (CORRECTED_SHIFT-1));

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      error_q <= '0;
      g_coeff_q <= 1 << (COEFF_W-1); // represents 1 
      g_corrected_sample_o <= '0;
    end else if (ce_i) begin
      if(reff_done) begin
        error_q <= error_d;
        g_coeff_q <= (g_coeff_d < COEFF_MIN) ? COEFF_MIN : (g_coeff_d > COEFF_MAX) ? COEFF_MAX : g_coeff_d;
        g_corrected_sample_o <= g_corrected_sample_d >>> CORRECTED_SHIFT;
      end else begin
        error_q <= '0;
        g_coeff_q <= (g_coeff_d < COEFF_MIN) ? COEFF_MIN : (g_coeff_d > COEFF_MAX) ? COEFF_MAX : g_coeff_d;
        g_corrected_sample_o <= g_corrected_sample_d >>> CORRECTED_SHIFT;
      end
    end
  end


endmodule: gain_correction

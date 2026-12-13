

module gain_estimation #(
  parameter CORRECTED_W = 17,
  parameter ESTIMATION_W = 24,
  parameter BATCH_S = 1024
)(
  input logic clk_i,
  input logic rst_ni,
  input logic ce_i,
  input logic batch_strobe_i,
  input logic en_i,
  input logic signed [CORRECTED_W-1:0] g_corrected_sample_i, // S17.8

  output logic [ESTIMATION_W-1:0] g_estimation_o // U24.9
);

  localparam SQUARE_SHIFT = 12; // F18 -> F6
  localparam POWER_W = 21;      // U21.6
  localparam ACUMM_W = POWER_W + $clog2(BATCH_S);
  localparam BATCH_DIV = $clog2(BATCH_S) - 3; // F16 -> F9

  logic signed [CORRECTED_W-1:0] prev_sample_d, prev_sample_q; // S17.8
  logic signed [CORRECTED_W:0] filter_d, filter_q; // S18.9
  logic [POWER_W-1:0] power_d, power_q; // U21.6
  logic [ACUMM_W-1:0] acumm_d, acumm_q; // U31.6
  logic [ESTIMATION_W-1:0] g_estimation_d; // U24.9

  // shifteo hacia infinito positivo en ties 
  function automatic logic signed [63:0] half_up_shift(input logic signed [63:0] value, input int shift);
    if (shift <= 0) return value <<< -shift;
    return (value >>> shift) + $signed({1'b0, value[shift-1]}); 
  endfunction

  assign prev_sample_d = g_corrected_sample_i;

  assign filter_d = g_corrected_sample_i - prev_sample_q;

  assign power_d = half_up_shift(filter_q * filter_q, SQUARE_SHIFT);

  assign acumm_d = acumm_q + power_q;

  assign g_estimation_d = acumm_d >> BATCH_DIV; 


  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      prev_sample_q <= '0;
      filter_q <= '0;
      power_q <= '0;
      acumm_q <= 1 << (BATCH_DIV-1);
      g_estimation_o <= '0;
    end else if (ce_i) begin
      prev_sample_q <= prev_sample_d;
      filter_q <= filter_d;
      power_q <= power_d;
      if (batch_strobe_i) begin
        acumm_q <= 1 << (BATCH_DIV-1);
      end else if(en_i) begin
        acumm_q <= acumm_d;
        g_estimation_o <= g_estimation_d;
      end
    end 
  end

endmodule: gain_estimation



module offset_correction #(
  parameter MU_G = 3,
  parameter ESTIMATION_W = 27,
  parameter REFERENCE_W = 29,
  parameter CORRECTED_W = 17,
  parameter COEFF_W = 18
)(
  input logic clk_i,
  input logic rst_ni,
  input logic ce_i,
  input logic reff_done,
  input logic signed [CORRECTED_W-1:0] g_corrected_sample_i, // S17.8
  input logic signed [ESTIMATION_W-1:0] o_estimation_i, // S27.18
  input logic signed [REFERENCE_W-1:0] o_reference_i, // S29.20

  output logic signed [CORRECTED_W-1:0] o_corrected_sample_o // S17.8
);

  localparam ERROR_W = (ESTIMATION_W > REFERENCE_W) ? ESTIMATION_W : REFERENCE_W;
  localparam APPLIED_W = 14;
  localparam LOCAL_CORRETED_W = CORRECTED_W;
  localparam LOG2_N = REFERENCE_W - ESTIMATION_W;
  localparam APPLIED_SHIFT = COEFF_W - APPLIED_W;

  localparam UPDATE_SHIFT = 18 + LOG2_N + MU_G - 12;
  localparam COEFF_MAX = 24 << (COEFF_W-6); // +24 LSB
  localparam COEFF_MIN = -COEFF_MAX;        // -24 LSB

  logic signed [ERROR_W:0] error_d, error_q; // S30.20
  logic signed [COEFF_W+1:0] o_coeff_d; // S20.12
  logic signed [COEFF_W-1:0] o_coeff_q; // S18.12
  logic signed [APPLIED_W-1:0] o_applied; // S14.8
  logic signed [LOCAL_CORRETED_W-1:0] o_corrected_sample_d; // S17.8

  // shifteo hacia infinito positivo en ties 
  function automatic logic signed [63:0] half_up_shift(input logic signed [63:0] value, input int shift);
    if (shift <= 0) return value <<< -shift;
    return (value >>> shift) + $signed({1'b0, value[shift-1]});
  endfunction


  assign error_d = o_reference_i - (o_estimation_i << LOG2_N);

  assign o_coeff_d = o_coeff_q + half_up_shift(error_q, UPDATE_SHIFT);

  assign o_applied = half_up_shift(o_coeff_q, APPLIED_SHIFT);

  assign o_corrected_sample_d = g_corrected_sample_i + o_applied;

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      error_q <= '0;
      o_coeff_q <= '0;
      o_corrected_sample_o <= '0;
    end else if (ce_i) begin
      if(reff_done) begin
        error_q <= error_d;
        o_coeff_q <= (o_coeff_d < COEFF_MIN) ? COEFF_MIN : (o_coeff_d > COEFF_MAX) ? COEFF_MAX : o_coeff_d;
        o_corrected_sample_o <= o_corrected_sample_d;
      end else begin
        error_q <= '0;
        o_coeff_q <= (o_coeff_d < COEFF_MIN) ? COEFF_MIN : (o_coeff_d > COEFF_MAX) ? COEFF_MAX : o_coeff_d;
        o_corrected_sample_o <= o_corrected_sample_d;
      end
    end
  end


endmodule: offset_correction
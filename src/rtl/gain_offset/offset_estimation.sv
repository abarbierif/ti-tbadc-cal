

module offset_estimation #(
  parameter CORRECTED_W = 17,
  parameter ESTIMATION_W = 27,
  parameter BATCH_S = 1024
)(
  input logic clk_i,
  input logic rst_ni,
  input logic ce_i,
  input logic batch_strobe_i,
  input logic en_i,
  input logic signed [CORRECTED_W-1:0] o_corrected_sample_i, // S17.8

  output logic signed [ESTIMATION_W-1:0] o_estimation_o // S27.18
);

  localparam MEAN_SHIFT = 0; // F8 -> F8 (4 channels keep every bit)
  localparam ACUMM_W = CORRECTED_W - MEAN_SHIFT + $clog2(BATCH_S);


  logic signed [CORRECTED_W-MEAN_SHIFT-1:0] mean_sample; // S17.8
  logic signed [ACUMM_W-1:0] acumm_d, acumm_q; // S27.8
  logic signed [ACUMM_W-1:0] o_estimation_d; // S27.18

  // shifteo hacia infinito positivo en ties 
  function automatic logic signed [63:0] half_up_shift(input logic signed [63:0] value, input int shift);
    if (shift <= 0) return value <<< -shift;
    return (value >>> shift) + $signed({1'b0, value[shift-1]}); 
  endfunction


  assign mean_sample = half_up_shift(o_corrected_sample_i, MEAN_SHIFT);

  assign acumm_d = acumm_q + mean_sample;

  assign o_estimation_d = acumm_d;


  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      acumm_q <= '0;
      o_estimation_o <= '0;
    end else if (ce_i) begin
      if (batch_strobe_i) begin
        acumm_q <= '0;
      end else if(en_i) begin
        acumm_q <= acumm_d;
        o_estimation_o <= o_estimation_d;
      end
    end 
  end

endmodule: offset_estimation
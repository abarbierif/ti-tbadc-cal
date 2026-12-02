
//MANERJAR LOS BITS

module gain_estimation #(
  parameter CORRECTED_W = 16,
  parameter ESTIMATION_W = 16,
  parameter BATCH_S = 1024
)(
  input logic clk_i, 
  input logic rst_ni,
  input logic batch_strobe_i,
  input logic reff_done,
  input logic [CORRECTED_W-1:0] g_corrected_sample_i,

  output logic [ESTIMATION_W-1:0] g_estimation_o
);

  localparam POWER_W = CORRECTED_W*2;
  localparam ACUMM_W = POWER_W + $clog2(BATCH_S);
  localparam BATCH_DIV = $clog2(BATCH_S);

  logic en;

  logic [CORRECTED_W-1:0] prev_sample_d, prev_sample_q;
  logic [CORRECTED_W:0] filter_d, filter_q;
  logic [POWER_W:0] power_d, power_q;
  logic [ACUMM_W-1:0] acumm_d, acumm_q;
  logic [ACUMM_W-1:0] g_estimation_d;

  assign prev_sample_d = g_corrected_sample_i;

  assign filter_d = (g_corrected_sample_i - prev_sample_q) >> 1;

  assign power_d = filter_q * filter_q;

  assign acumm_d = acumm_q + power_q;

  assign g_estimation_d = acumm_d >> BATCH_DIV;


  always_ff @(posedge clk_i) begin
    if(!rst_ni)
      en <= 1'b1;
    else
      if (batch_strobe_i)
        en <= 1'b0;
      else if(reff_done)
        en <= 1'b1;
  end

  always_ff @(posedge clk_i) begin
    if(!rst_ni) begin
      prev_sample_q <= '0;
      filter_q <= '0;
      power_q <= '0;
      acumm_q <= '0;
      g_estimation_o <= '0;
    end else if (batch_strobe_i) begin
      prev_sample_q <= prev_sample_q;
      filter_q <= '0;
      power_q <= '0;
      acumm_q <= '0;
      g_estimation_o <= g_estimation_o;
    end else if(en) begin
      prev_sample_q <= prev_sample_d;
      filter_q <= filter_d;
      power_q <= power_d;
      acumm_q <= acumm_d;
      g_estimation_o <= g_estimation_d;
    end 
  end

endmodule: gain_estimation
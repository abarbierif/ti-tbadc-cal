
// final top module, tried to left it parametrisized, I kinda failed tho, whatever it works c: 

module gain_offset_top #(
  parameter N_CHANNELS = 4,
  parameter ADC_WORD_W = 8,
  parameter MU_G = 3,// MU_G = 3 => mu_g = 0.125
  parameter BATCH_S = 1024,
  parameter OUTPUT_W = 8
)(
  input logic clk,
  input logic rst_n,

  input logic valid_i,
  output logic ready_o,
  input logic signed [ADC_WORD_W-1:0] adc_sample_i [N_CHANNELS], // S8.0
  output logic valid_o,
  input logic ready_i,
  output logic signed [OUTPUT_W-1:0] g_o_corrected_sample_o [N_CHANNELS] // S8.0
);

  localparam GAIN_O_W = 17;   // S17.8
  localparam OFFSET_O_W = 17; // S17.8
  localparam OUTPUT_SHIFT = 8; // S17.8 -> S9.0
  localparam OUT_MAX = 2**(OUTPUT_W-1) - 1;
  localparam OUT_MIN = -(2**(OUTPUT_W-1));

  localparam COUNT_W = $clog2(BATCH_S);

  logic signed [OUTPUT_W:0] g_o_corrected_sample [N_CHANNELS]; // S9.0 , this is pre saturacion

  logic [COUNT_W-1:0]batch_count; // U10.0
  logic batch_strobe;
  logic en;
  logic [2:0] wait_count; // U3.0

  logic reff_done;

  logic gain_valid;
  logic offset_ready;
  logic step_gain;
  logic step_offset;

  logic signed [GAIN_O_W-1:0] g_corrected_sample [N_CHANNELS]; // S17.8

  logic signed [OFFSET_O_W-1:0] o_corrected_sample [N_CHANNELS]; // S17.8

  // shifteo hacia infinito positivo en ties 
  function automatic logic signed [63:0] half_up_shift(input logic signed [63:0] value, input int shift);
    if (shift <= 0) return value <<< -shift;
    return (value >>> shift) + $signed({1'b0, value[shift-1]}); 
  endfunction


  for (genvar i = 0; i < N_CHANNELS; i++) begin
    assign g_o_corrected_sample[i] = half_up_shift(o_corrected_sample[i], OUTPUT_SHIFT);
    assign g_o_corrected_sample_o[i] = (g_o_corrected_sample[i] > OUT_MAX) ? OUT_MAX :
                                       (g_o_corrected_sample[i] < OUT_MIN) ? OUT_MIN : g_o_corrected_sample[i];
  end

  

  assign offset_ready = !valid_o || ready_i;
  assign ready_o = !gain_valid || offset_ready;

  assign step_gain = valid_i && ready_o;
  assign step_offset = gain_valid && offset_ready;

  always_ff @(posedge clk) begin
    if(!rst_n) begin
      gain_valid <= 1'b0;
      valid_o <= 1'b0;
    end else begin
      if (ready_o) gain_valid <= valid_i;
      if (offset_ready) valid_o <= gain_valid;
    end
  end

  always_ff @(posedge clk) begin
    if(!rst_n) begin
      batch_strobe <= 1'b0;
      batch_count <= '0;
      en <= 1'b0;
      wait_count <= 4;
    end else if (step_gain) begin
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


  gain_full 
  #(
    .N_CHANNELS  (N_CHANNELS  ),
    .ADC_WORD_W  (ADC_WORD_W  ),
    .MU_G        (MU_G        ),
    .BATCH_S     (BATCH_S     ),
    .CORRECTED_W (GAIN_O_W    )
  )
  u_gain_full(
    .clk                  (clk                  ),
    .rst_n                (rst_n                ),
    .ce_i                 (step_gain            ),
    .batch_strobe_i       (batch_strobe         ),
    .en_i                 (en                   ),
    .adc_sample_i         (adc_sample_i         ),
    .g_corrected_sample_o (g_corrected_sample ),
    .reff_done_o          (reff_done            ) // same as reff done for offset
  );
  
  
  offset_full
  #(
    .N_CHANNELS  (N_CHANNELS  ),
    .MU_G        (MU_G        ),
    .BATCH_S     (BATCH_S     ),
    .CORRECTED_W (OFFSET_O_W  )
  )
  u_offset_full(
    .clk_i                (clk                ),
    .rst_ni               (rst_n               ),
    .ce_i                 (step_offset        ),
    .batch_strobe_i       (batch_strobe       ),
    .en_i                 (en                 ),
    .g_corrected_sample_i (g_corrected_sample ),
    .o_corrected_sample_o (o_corrected_sample ),
    .reff_done_o          (                   )
  );


endmodule: gain_offset_top

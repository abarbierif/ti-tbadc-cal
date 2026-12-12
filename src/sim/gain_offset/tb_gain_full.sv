`timescale 1ns/1ps

// Drives a sine through N_CHANNELS time-interleaved channels with different gains
// and checks that gain_full equalizes them. Effective gain of channel i over a
// window = sum(y*s)/sum(s*s), with s the ideal sample (no mismatch) and y the
// corrected output (S17.8 -> /256).

module tb_gain_full;

  localparam N_CHANNELS = 4;
  localparam ADC_WORD_W = 8;
  localparam MU_G = 3;
  localparam BATCH_S = 1024;
  localparam CORRECTED_W = 17;

  localparam N_WINDOWS = 120;         // ~1 batch each (mu = 1/8 needs ~60 batches)
  localparam WINDOW = BATCH_S + 16;
  localparam real AMP = 0.8 * 127.0;
  localparam real FREQ = 0.1137;      // fraction of the total fs (0.45 of each channel's fs)
  localparam real TOL = 0.002;        // max/min effective gain - 1 at the end
  localparam real PI = 3.14159265358979;

  real gain [N_CHANNELS] = '{0.976, 1.024, 0.990, 1.012};

  logic clk = 0;
  logic rst_n = 0;
  logic signed [ADC_WORD_W-1:0] adc [N_CHANNELS];
  logic signed [CORRECTED_W-1:0] y [N_CHANNELS];

  real s, s_d1 [N_CHANNELS], s_d2 [N_CHANNELS];
  real acc_ys [N_CHANNELS], acc_ss [N_CHANNELS];
  real g_eff, g_min, g_max, spread, spread_first;
  integer n, cycle, window, code;

  logic [$clog2(BATCH_S)-1:0] batch_count;
  logic batch_strobe;
  logic en;
  logic [2:0] wait_count;
  logic reff_done;

  gain_full #(
    .N_CHANNELS  (N_CHANNELS  ),
    .ADC_WORD_W  (ADC_WORD_W  ),
    .MU_G        (MU_G        ),
    .BATCH_S     (BATCH_S     ),
    .CORRECTED_W (CORRECTED_W )
  ) dut (
    .clk                  (clk          ),
    .rst_n                (rst_n        ),
    .ce_i                 (1'b1         ),
    .batch_strobe_i       (batch_strobe ),
    .en_i                 (en           ),
    .adc_sample_i         (adc          ),
    .g_corrected_sample_o (y            ),
    .reff_done_o          (reff_done    )
  );

  always #5 clk = ~clk;

  // batch control, same as gain_offset_top
  always_ff @(posedge clk) begin
    if(!rst_n) begin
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

  initial begin
    n = 0;
    cycle = 0;
    window = 0;
    spread_first = 0;
    for (int i = 0; i < N_CHANNELS; i++) begin
      adc[i] = '0;
      s_d1[i] = 0;
      s_d2[i] = 0;
      acc_ys[i] = 0;
      acc_ss[i] = 0;
    end
    repeat (4) @(posedge clk);
    rst_n <= 1;
  end

  always @(posedge clk) begin
    if (rst_n) begin
      // y now is the sample driven two edges ago (TB register + gain_correction register)
      for (int i = 0; i < N_CHANNELS; i++) begin
        acc_ys[i] += (y[i] / 256.0) * s_d2[i];
        acc_ss[i] += s_d2[i] * s_d2[i];
        s_d2[i] = s_d1[i];
        s = AMP * $sin(2.0 * PI * FREQ * (n * N_CHANNELS + i));
        s_d1[i] = s;
        code = $rtoi($floor(gain[i] * s + 0.5));
        adc[i] <= (code > 127) ? 127 : (code < -128) ? -128 : code;
      end
      n++;
      cycle++;

      if (cycle == WINDOW) begin
        g_min = 1e9;
        g_max = -1e9;
        $write("window %2d  g_eff:", window);
        for (int i = 0; i < N_CHANNELS; i++) begin
          g_eff = acc_ys[i] / acc_ss[i];
          $write(" %.5f", g_eff);
          if (g_eff < g_min) g_min = g_eff;
          if (g_eff > g_max) g_max = g_eff;
          acc_ys[i] = 0;
          acc_ss[i] = 0;
        end
        spread = g_max / g_min - 1.0;
        $display("  spread %.4f %%", 100.0 * spread);
        if (window == 0) spread_first = spread;
        cycle = 0;
        window++;

        if (window == N_WINDOWS) begin
          if (spread < TOL && spread < spread_first)
            $display("PASS: gain spread %.3f %% -> %.3f %% (tol %.3f %%)",
                     100.0 * spread_first, 100.0 * spread, 100.0 * TOL);
          else
            $display("FAIL: gain spread %.3f %% -> %.3f %% (tol %.3f %%)",
                     100.0 * spread_first, 100.0 * spread, 100.0 * TOL);
          $finish;
        end
      end
    end
  end

endmodule: tb_gain_full

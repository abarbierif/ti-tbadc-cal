`timescale 1ns/1ps

// Drives a sine through N_CHANNELS time-interleaved channels with different gains
// and offsets and checks that gain_offset_top equalizes both. For every channel and
// window, the corrected sample before the output rounding (dut.o_corrected_sample,
// S17.8) is fitted (least squares) as y = g*s + b, with s the ideal sample (no
// mismatch). Gain spread = max(g)/min(g) - 1, offset spread = max(b) - min(b) in LSB.
// The fit is not done on the 8-bit output: each channel rounds a*code + b with its own
// a and b, and that rounding error is a slow sawtooth over the code that the fit reads
// as ~0.5 % gain / ~0.25 LSB offset error. The 8-bit output is checked separately: it
// must be within 1/2 LSB of the wide sample unless it saturates.
// PASS/FAIL uses g and b averaged over the last N_AVG windows: the offset follows the
// (non zero) batch mean of the sine, so single windows jitter.

module tb_gain_offset_top;

  localparam N_CHANNELS = 4;
  localparam ADC_WORD_W = 8;
  localparam MU_G = 3;
  localparam BATCH_S = 1024;
  localparam OUPUT_W = 8;

  localparam N_WINDOWS = 120;         // ~1 batch each (mu = 1/8 needs ~60 batches)
  localparam N_AVG = 10;              // last windows averaged for the final check
  localparam WINDOW = BATCH_S + 16;
  localparam real AMP = 0.8 * 127.0;
  localparam real FREQ = 0.1137;      // fraction of the total fs (0.45 of each channel's fs)
  localparam real G_TOL = 0.002;      // final max/min gain - 1
  localparam real B_TOL = 0.1;        // final max - min offset [LSB]
  localparam real PI = 3.14159265358979;

  real gain [N_CHANNELS] = '{0.976, 1.024, 0.990, 1.012};
  real offs [N_CHANNELS] = '{-3.6, 3.8, 1.3, -4.0};

  logic clk = 0;
  logic rst_n = 0;
  logic signed [ADC_WORD_W-1:0] adc [N_CHANNELS];
  logic signed [OUPUT_W-1:0] y [N_CHANNELS];

  real s, s_d1 [N_CHANNELS], s_d2 [N_CHANNELS], s_d3 [N_CHANNELS];
  real acc_s [N_CHANNELS], acc_y [N_CHANNELS], acc_ss [N_CHANNELS], acc_ys [N_CHANNELS];
  real g_avg [N_CHANNELS], b_avg [N_CHANNELS];
  real g_fit, b_fit, g_min, g_max, b_min, b_max, g_spread, b_spread, g_first, b_first;
  real yw;
  integer n, cycle, window, code, out_err;

  gain_offset_top #(
    .N_CHANNELS (N_CHANNELS ),
    .ADC_WORD_W (ADC_WORD_W ),
    .MU_G       (MU_G       ),
    .BATCH_S    (BATCH_S    ),
    .OUPUT_W    (OUPUT_W    )
  ) dut (
    .clk                    (clk   ),
    .rst_n                  (rst_n ),
    .valid_i                (1'b1  ),
    .ready_o                (      ),
    .adc_sample_i           (adc   ),
    .valid_o                (      ),
    .ready_i                (1'b1  ),
    .g_o_corrected_sample_o (y     )
  );

  always #5 clk = ~clk;

  initial begin
    n = 0;
    cycle = 0;
    window = 0;
    out_err = 0;
    for (int i = 0; i < N_CHANNELS; i++) begin
      adc[i] = '0;
      s_d1[i] = 0;
      s_d2[i] = 0;
      s_d3[i] = 0;
      acc_s[i] = 0;
      acc_y[i] = 0;
      acc_ss[i] = 0;
      acc_ys[i] = 0;
      g_avg[i] = 0;
      b_avg[i] = 0;
    end
    repeat (4) @(posedge clk);
    rst_n <= 1;
  end

  always @(posedge clk) begin
    if (rst_n) begin
      // yw / y now are the sample driven three edges ago (TB, gain and offset registers)
      for (int i = 0; i < N_CHANNELS; i++) begin
        yw = dut.o_corrected_sample[i] / 256.0;
        if ((yw - y[i] > 0.5 || y[i] - yw > 0.5) && !(y[i] == 127 && yw > 127) && !(y[i] == -128 && yw < -128))
          out_err++;
        acc_s[i] += s_d3[i];
        acc_y[i] += yw;
        acc_ss[i] += s_d3[i] * s_d3[i];
        acc_ys[i] += yw * s_d3[i];
        s_d3[i] = s_d2[i];
        s_d2[i] = s_d1[i];
        s = AMP * $sin(2.0 * PI * FREQ * (n * N_CHANNELS + i));
        s_d1[i] = s;
        code = $rtoi($floor(gain[i] * s + offs[i] + 0.5));
        adc[i] <= (code > 127) ? 127 : (code < -128) ? -128 : code;
      end
      n++;
      cycle++;

      if (cycle == WINDOW) begin
        g_min = 1e9;
        g_max = -1e9;
        b_min = 1e9;
        b_max = -1e9;
        $write("window %2d  g:", window);
        for (int i = 0; i < N_CHANNELS; i++) begin
          g_fit = (WINDOW * acc_ys[i] - acc_y[i] * acc_s[i]) / (WINDOW * acc_ss[i] - acc_s[i] * acc_s[i]);
          b_fit = (acc_y[i] - g_fit * acc_s[i]) / WINDOW;
          $write(" %.5f", g_fit);
          if (g_fit < g_min) g_min = g_fit;
          if (g_fit > g_max) g_max = g_fit;
          if (b_fit < b_min) b_min = b_fit;
          if (b_fit > b_max) b_max = b_fit;
          if (window >= N_WINDOWS - N_AVG) begin
            g_avg[i] += g_fit / N_AVG;
            b_avg[i] += b_fit / N_AVG;
          end
          acc_s[i] = 0;
          acc_y[i] = 0;
          acc_ss[i] = 0;
          acc_ys[i] = 0;
        end
        g_spread = g_max / g_min - 1.0;
        b_spread = b_max - b_min;
        $display("  gain spread %.4f %%  offset spread %.4f LSB (%.3f .. %.3f)",
                 100.0 * g_spread, b_spread, b_min, b_max);
        if (window == 0) begin
          g_first = g_spread;
          b_first = b_spread;
        end
        cycle = 0;
        window++;

        if (window == N_WINDOWS) begin
          g_min = 1e9;
          g_max = -1e9;
          b_min = 1e9;
          b_max = -1e9;
          for (int i = 0; i < N_CHANNELS; i++) begin
            if (g_avg[i] < g_min) g_min = g_avg[i];
            if (g_avg[i] > g_max) g_max = g_avg[i];
            if (b_avg[i] < b_min) b_min = b_avg[i];
            if (b_avg[i] > b_max) b_max = b_avg[i];
          end
          g_spread = g_max / g_min - 1.0;
          b_spread = b_max - b_min;
          $display("last %0d windows averaged: gain spread %.4f %%  offset spread %.4f LSB",
                   N_AVG, 100.0 * g_spread, b_spread);
          $display("8-bit output samples off by more than 1/2 LSB (not saturated): %0d", out_err);
          if (g_spread < G_TOL && g_spread < g_first && b_spread < B_TOL && b_spread < b_first && out_err == 0)
            $display("PASS: gain spread %.3f %% -> %.3f %%, offset spread %.3f -> %.3f LSB",
                     100.0 * g_first, 100.0 * g_spread, b_first, b_spread);
          else
            $display("FAIL: gain spread %.3f %% -> %.3f %% (tol %.3f %%), offset spread %.3f -> %.3f LSB (tol %.3f), output errors %0d",
                     100.0 * g_first, 100.0 * g_spread, 100.0 * G_TOL, b_first, b_spread, B_TOL, out_err);
          $finish;
        end
      end
    end
  end

endmodule: tb_gain_offset_top

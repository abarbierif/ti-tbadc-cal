`timescale 1ns/1ps

// Self-checking pure SystemVerilog testbench for skew_estimator.
// Verifies:
//   1. Reset state (VDL codes initialized to mid-scale 128, valid_o = 0)
//   2. DC / constant input hold + valid_i=0 bubbles (no drift, exact window count)
//   3. Closed-loop timing-skew convergence with non-zero reference skew & bubbles
//   4. Saturation bounds at 0 and 255 (no wrap-around)

module tb_skew_estimator;

  localparam int N_CHANNELS   = 4;
  localparam int DATA_W       = 8;
  localparam int VDL_W        = 8;
  localparam int WIN_LOG2     = 10;

  localparam int WIN_LEN = 1 << WIN_LOG2;
  localparam logic [VDL_W-1:0] VDL_MID = {1'b1, {(VDL_W-1){1'b0}}};
  localparam logic [VDL_W-1:0] VDL_MAX = {VDL_W{1'b1}};
  localparam logic [VDL_W-1:0] VDL_MIN = {VDL_W{1'b0}};

  localparam real PI          = 3.14159265358979323846;
  localparam real TS_PS       = 1000.0;       // 1 GS/s overall sample rate
  localparam real FREQ        = 0.137;        // fin / fs (137 MHz, odd Nyquist, away from 0, fs/4, fs/2)
  localparam real AMP         = 0.85 * 127.0; // 85% full scale
  localparam real VDL_STEP_PS = 0.5;          // 0.5 ps per VDL LSB

  logic                                    clk = 1'b0;
  logic                                    rst_n;
  logic                                    valid_i;
  logic signed [DATA_W-1:0]                sample_i [N_CHANNELS];
  logic        [N_CHANNELS-1:0][DATA_W-1:0] sample_drv;
  logic        [N_CHANNELS-2:0][VDL_W-1:0] vdl_code_o;
  logic                                    valid_o;

  for (genvar m_g = 0; m_g < N_CHANNELS; m_g++) begin : gen_sample_drv
    assign sample_i[m_g] = sample_drv[m_g];
  end

  int err_cnt = 0;
  longint unsigned frame_idx = 0;

  skew_estimator #(
    .N_CHANNELS (N_CHANNELS),
    .DATA_W     (DATA_W),
    .VDL_W      (VDL_W),
    .WIN_LOG2   (WIN_LOG2)
  ) dut (
    .clk        (clk),
    .rst_n      (rst_n),
    .valid_i    (valid_i),
    .sample_i   (sample_i),
    .vdl_code_o (vdl_code_o),
    .valid_o    (valid_o)
  );

  // 25 MHz clock (40 ns period, matches constraints.sdc)
  initial begin
    clk = 1'b0;
    forever #20 clk = ~clk;
  end

  function automatic logic signed [DATA_W-1:0] quantize_sample(input real val);
    int q;
    q = $rtoi($floor(val + 0.5));
    if (q > 127)  return DATA_W'(127);
    if (q < -128) return DATA_W'(-128);
    return DATA_W'(q);
  endfunction

  function automatic real vdl_delay_ps(input int ch);
    if (ch == 0) return 0.0;
    return (real'(int'(vdl_code_o[ch-1])) - real'(int'(VDL_MID))) * VDL_STEP_PS;
  endfunction

  task automatic reset_dut();
    @(negedge clk);
    rst_n   = 1'b0;
    valid_i = 1'b0;
    for (int m = 0; m < N_CHANNELS; m++) begin
      sample_drv[m] = '0;
    end
    repeat (4) @(posedge clk);
    #1;
    for (int p = 0; p < N_CHANNELS - 1; p++) begin
      if (vdl_code_o[p] !== VDL_MID) begin
        $display("FAIL [reset]: vdl_code_o[%0d] = %0d (expected %0d)", p, vdl_code_o[p], VDL_MID);
        err_cnt++;
      end
    end
    if (valid_o !== 1'b0) begin
      $display("FAIL [reset]: valid_o = %b (expected 0)", valid_o);
      err_cnt++;
    end

    @(negedge clk);
    rst_n = 1'b1;
    repeat (2) @(posedge clk);
    #1;
    if (valid_o !== 1'b0) begin
      $display("FAIL [idle post-reset]: valid_o = %b (expected 0)", valid_o);
      err_cnt++;
    end
  endtask

  task automatic run_window(
    input  bit  is_first_window,
    input  bit  const_zero,
    input  int  bubble_period,
    input  real skew_ps [N_CHANNELS]
  );
    int expected_valid_cycles;
    int valid_cnt;
    int cyc_cnt;
    int valid_o_pulses;
    real t_eff_ps;
    real phase;

    expected_valid_cycles = is_first_window ? (WIN_LEN + 1) : WIN_LEN;
    valid_cnt             = 0;
    cyc_cnt               = 0;
    valid_o_pulses        = 0;

    while (valid_cnt < expected_valid_cycles) begin
      @(negedge clk);
      if ((bubble_period > 0) && ((cyc_cnt % bubble_period) == 3)) begin
        valid_i = 1'b0;
        for (int m = 0; m < N_CHANNELS; m++) begin
          sample_drv[m] = '0;
        end
      end else begin
        valid_i = 1'b1;
        for (int m = 0; m < N_CHANNELS; m++) begin
          if (const_zero) begin
            sample_drv[m] = '0;
          end else begin
            t_eff_ps = (real'(frame_idx * N_CHANNELS + longint'(m)) * TS_PS)
                     + skew_ps[m] + vdl_delay_ps(m);
            phase = 2.0 * PI * (FREQ / TS_PS) * t_eff_ps;
            sample_drv[m] = quantize_sample(AMP * $sin(phase));
          end
        end
        frame_idx++;
        valid_cnt++;
      end
      cyc_cnt++;

      @(posedge clk);
      #1;
      if (valid_o === 1'b1) begin
        valid_o_pulses++;
        $display("FAIL [timing]: premature valid_o at valid_cnt=%0d (expected after %0d + 2 pipeline cycles)",
                 valid_cnt, expected_valid_cycles);
        err_cnt++;
      end
    end

    // Flush pipeline cycles after the last valid_i of the window (Stage 1 + Stage 3a(2) + Stage 3b(N_CHANNELS))
    for (int pipe_c = 0; pipe_c < 3 + N_CHANNELS; pipe_c++) begin
      @(negedge clk);
      valid_i = 1'b0;
      for (int m = 0; m < N_CHANNELS; m++) begin
        sample_drv[m] = '0;
      end
      @(posedge clk);
      #1;
      if (valid_o === 1'b1) begin
        valid_o_pulses++;
        if (pipe_c != 2 + N_CHANNELS) begin
          $display("FAIL [timing]: valid_o arrived at pipe_c=%0d (expected pipe_c=%0d)", pipe_c, 2 + N_CHANNELS);
          err_cnt++;
        end
      end
    end

    if (valid_o_pulses != 1) begin
      $display("FAIL [timing]: observed %0d valid_o pulses in window (expected 1)", valid_o_pulses);
      err_cnt++;
    end
  endtask

  initial begin
    real skew_p3 [N_CHANNELS];
    real skew_p4 [N_CHANNELS];
    real rel_avg [N_CHANNELS - 1];
    real rel_skew;
    localparam int P3_WINDOWS = 100;
    localparam int P3_AVG     = 10;
    localparam int P4_WINDOWS = 145;

    // -------------------------------------------------------------------------
    // Phase 1: Reset check
    // -------------------------------------------------------------------------
    $display("=== Phase 1: Reset check ===");
    reset_dut();
    $display("Phase 1 OK: codes=[%0d, %0d, %0d], valid_o=%0b",
             vdl_code_o[0], vdl_code_o[1], vdl_code_o[2], valid_o);

    // -------------------------------------------------------------------------
    // Phase 2: Constant DC input hold + valid_i=0 bubbles
    // -------------------------------------------------------------------------
    $display("=== Phase 2: DC hold + valid_i=0 bubbles ===");
    frame_idx = 0;
    skew_p3   = '{0.0, 0.0, 0.0, 0.0};
    run_window(1'b1, 1'b1, 7, skew_p3);
    for (int p = 0; p < N_CHANNELS - 1; p++) begin
      if (vdl_code_o[p] !== VDL_MID) begin
        $display("FAIL [DC hold]: vdl_code_o[%0d] drifted to %0d (expected %0d)",
                 p, vdl_code_o[p], VDL_MID);
        err_cnt++;
      end
    end
    $display("Phase 2 OK: codes remained at [%0d, %0d, %0d]",
             vdl_code_o[0], vdl_code_o[1], vdl_code_o[2]);

    // -------------------------------------------------------------------------
    // Phase 3: Closed-loop convergence with non-zero reference skew & bubbles
    // -------------------------------------------------------------------------
    $display("=== Phase 3: Closed-loop skew convergence (100 windows) ===");
    reset_dut();
    frame_idx = 0;
    skew_p3   = '{5.0, 23.0, -9.0, 27.0}; // rel to ch0: {0, +18, -14, +22} ps -> targets [92, 156, 84]
    for (int p = 0; p < N_CHANNELS - 1; p++) begin
      rel_avg[p] = 0.0;
    end

    for (int w = 0; w < P3_WINDOWS; w++) begin
      run_window((w == 0), 1'b0, 13, skew_p3);
      if ((w < 5) || (w % 10 == 9) || (w >= P3_WINDOWS - P3_AVG)) begin
        $display("  win %3d: codes=[%3d, %3d, %3d]  rel_skew_ps=[%6.2f, %6.2f, %6.2f]",
                 w, vdl_code_o[0], vdl_code_o[1], vdl_code_o[2],
                 (skew_p3[1] + vdl_delay_ps(1)) - skew_p3[0],
                 (skew_p3[2] + vdl_delay_ps(2)) - skew_p3[0],
                 (skew_p3[3] + vdl_delay_ps(3)) - skew_p3[0]);
      end
      if (w >= P3_WINDOWS - P3_AVG) begin
        for (int p = 0; p < N_CHANNELS - 1; p++) begin
          rel_skew = (skew_p3[p+1] + vdl_delay_ps(p+1)) - skew_p3[0];
          rel_avg[p] += rel_skew / real'(P3_AVG);
        end
      end
    end

    for (int p = 0; p < N_CHANNELS - 1; p++) begin
      if ((rel_avg[p] > (2.0 * VDL_STEP_PS)) || (rel_avg[p] < -(2.0 * VDL_STEP_PS))) begin
        $display("FAIL [convergence]: ch%0d avg residual skew = %.3f ps (tol +/-%.2f ps)",
                 p + 1, rel_avg[p], 2.0 * VDL_STEP_PS);
        err_cnt++;
      end
    end
    $display("Phase 3 avg residual rel skew (last %0d windows): [%.3f, %.3f, %.3f] ps",
             P3_AVG, rel_avg[0], rel_avg[1], rel_avg[2]);

    // -------------------------------------------------------------------------
    // Phase 4: Saturation bounds (0 and 255)
    // -------------------------------------------------------------------------
    $display("=== Phase 4: Saturation bounds ===");
    reset_dut();
    frame_idx = 0;
    skew_p4   = '{0.0, 200.0, -200.0, 0.0};
    for (int w = 0; w < P4_WINDOWS; w++) begin
      run_window((w == 0), 1'b0, 0, skew_p4);
    end
    if (vdl_code_o[0] !== VDL_MIN) begin
      $display("FAIL [sat min]: vdl_code_o[0] = %0d (expected %0d)", vdl_code_o[0], VDL_MIN);
      err_cnt++;
    end
    if (vdl_code_o[1] !== VDL_MAX) begin
      $display("FAIL [sat max]: vdl_code_o[1] = %0d (expected %0d)", vdl_code_o[1], VDL_MAX);
      err_cnt++;
    end
    $display("Phase 4 OK: codes=[%0d, %0d, %0d]", vdl_code_o[0], vdl_code_o[1], vdl_code_o[2]);

    // -------------------------------------------------------------------------
    // Summary
    // -------------------------------------------------------------------------
    if (err_cnt == 0) begin
      $display("PASS: All skew_estimator verification checks succeeded.");
    end else begin
      $display("FAIL: %0d error(s) detected.", err_cnt);
      $fatal(1, "skew_estimator testbench failed");
    end
    $finish;
  end

endmodule

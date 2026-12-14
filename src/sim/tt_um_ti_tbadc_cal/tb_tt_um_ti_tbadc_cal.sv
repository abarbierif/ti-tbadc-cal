`timescale 1ns/1ps

// Full-system closed-loop SystemVerilog testbench for tt_um_ti_tbadc_cal.
// Interacts strictly through Tiny Tapeout pins (ui_in, uo_out, uio_in, uio_out, uio_oe)
// modeling:
//   - 4-channel 8-bit TI-ADC with simultaneous gain, offset, and timing-skew mismatches
//   - 3 external Variable Delay Lines (channels 1..3; channel 0 is reference)
//   - External MCU protocol: writes raw frames via frame_buffer_i (in_ready),
//     reads calibrated samples (out_sel=0), and reads 3-byte VDL codes when
//     vdl_ovalid=1 (out_sel=1) to close the timing-skew calibration loop.

module tb_tt_um_ti_tbadc_cal;

  localparam int NUM_ADC      = 4;
  localparam int SAMPLE_WIDTH = 8;
  localparam int VDL_W        = 8;
  localparam int VDL_MID      = 128;

  localparam real PI          = 3.14159265358979323846;
  localparam real TS_PS       = 1000.0;       // 1 GS/s overall ADC sample rate
  localparam real FREQ        = 0.137;        // fin / fs (137 MHz, odd Nyquist)
  localparam real AMP         = 0.80 * 127.0; // 80% full scale
  localparam real VDL_STEP_PS = 0.5;          // 0.5 ps per VDL LSB

  localparam int N_VDL_UPDATES = 140;
  localparam int N_AVG_WIN     = 10;
  localparam int WIN_FRAMES    = 1024;
  localparam int MAX_CYCLES    = 2000000;

  // Mismatches applied to the analog 4-channel TI-ADC
  real gain_ch [NUM_ADC] = '{0.976, 1.024, 0.990, 1.012};
  real offs_ch [NUM_ADC] = '{-3.6,  3.8,   1.3,  -4.0};
  real skew_ps [NUM_ADC] = '{5.0,   20.0, -9.0,  23.0}; // rel to ch0: {0, +15, -14, +18} ps

  // Tiny Tapeout top-level pins
  logic [7:0] ui_in;
  logic [7:0] uo_out;
  logic [7:0] uio_in;
  logic [7:0] uio_out;
  logic [7:0] uio_oe;
  logic       ena;
  logic       clk;
  logic       rst_n;

  // Convenience aliases for uio outputs/inputs
  wire in_ready      = uio_out[4];
  wire sample_ovalid = uio_out[6];
  wire vdl_ovalid    = uio_out[7];

  tt_um_ti_tbadc_cal dut (
    .ui_in   (ui_in),
    .uo_out  (uo_out),
    .uio_in  (uio_in),
    .uio_out (uio_out),
    .uio_oe  (uio_oe),
    .ena     (ena),
    .clk     (clk),
    .rst_n   (rst_n)
  );

  // 25 MHz digital clock (40 ns period, matches constraints.sdc)
  initial begin
    clk = 1'b0;
    forever #20 clk = ~clk;
  end

  function automatic logic [7:0] quantize_s8(input real val);
    int q;
    logic signed [7:0] s;
    q = $rtoi($floor(val + 0.5));
    if (q > 127)       s = 8'sd127;
    else if (q < -128) s = -8'sd128;
    else               s = 8'(q);
    return $unsigned(s);
  endfunction

  function automatic real vdl_delay_ps(input int ch, input int vdl_reg [NUM_ADC-1]);
    if (ch == 0) return 0.0;
    return (real'(vdl_reg[ch-1]) - real'(VDL_MID)) * VDL_STEP_PS;
  endfunction

  // Statistics helper state
  int err_cnt = 0;

  initial begin
    // Analog / MCU state
    int  vdl_code_ext [NUM_ADC-1];
    int  mcu_vdl_buf  [NUM_ADC-1];
    logic [7:0] wr_frame_bytes [NUM_ADC];
    real s_ideal_ring [32][NUM_ADC];
    real s_raw_ring   [32][NUM_ADC];

    longint unsigned wr_frame_idx;
    longint unsigned rd_frame_idx;
    int  wr_ch;

    bit  vdl_rd_active;
    int  vdl_rd_idx;
    bit  samp_rd_active;
    int  samp_rd_idx;
    logic signed [7:0] samp_rd_buf [NUM_ADC];

    int  vdl_updates;
    int  cycles;
    bit  out_sel_drv;
    bit  read_drv;
    bit  write_drv;
    bit  ivalid_drv;
    logic [7:0] ui_in_drv;

    // Metrics: first window vs last N_AVG_WIN windows
    real first_raw_mse, first_cal_mse;
    int  first_cnt;
    real final_cal_mse;
    int  final_cnt;
    real acc_s [NUM_ADC], acc_y [NUM_ADC], acc_ss [NUM_ADC], acc_ys [NUM_ADC];
    int  fit_cnt;
    real rel_skew_avg [NUM_ADC-1];

    real t_ideal_ps, t_eff_ps, phase_id, phase_eff, s_id, s_raw;
    real y_val, s_ref;
    real g_fit, b_fit, g_min, g_max, b_min, b_max, g_spread, b_spread;
    real raw_rms, first_cal_rms, final_cal_rms;
    int  frame_diff;

    // Initialize state
    ena     = 1'b1;
    rst_n   = 1'b0;
    ui_in   = 8'h00;
    uio_in  = 8'h00;
    wr_frame_idx   = 0;
    rd_frame_idx   = 0;
    wr_ch          = 0;
    vdl_rd_active  = 1'b0;
    vdl_rd_idx     = 0;
    samp_rd_active = 1'b0;
    samp_rd_idx    = 0;
    vdl_updates    = 0;
    cycles         = 0;

    first_raw_mse  = 0.0;
    first_cal_mse  = 0.0;
    first_cnt      = 0;
    final_cal_mse  = 0.0;
    final_cnt      = 0;
    fit_cnt        = 0;
    for (int m = 0; m < NUM_ADC; m++) begin
      vdl_code_ext[m < NUM_ADC-1 ? m : 0] = VDL_MID;
      acc_s[m]  = 0.0;
      acc_y[m]  = 0.0;
      acc_ss[m] = 0.0;
      acc_ys[m] = 0.0;
      wr_frame_bytes[m] = 8'h00;
    end
    for (int p = 0; p < NUM_ADC - 1; p++) begin
      vdl_code_ext[p] = VDL_MID;
      mcu_vdl_buf[p]  = VDL_MID;
      rel_skew_avg[p] = 0.0;
    end

    // -------------------------------------------------------------------------
    // Phase 1: Reset & Pinout check
    // -------------------------------------------------------------------------
    $display("=== Phase 1: Reset & Pinout check ===");
    repeat (4) @(posedge clk);
    #1;
    if (uio_oe !== 8'b1111_0000) begin
      $display("FAIL [reset]: uio_oe = %b (expected 11110000)", uio_oe);
      err_cnt++;
    end
    if ({vdl_ovalid, sample_ovalid, uio_out[5], uio_out[3:0]} !== 7'b0) begin
      $display("FAIL [reset]: unexpected uio_out = %b", uio_out);
      err_cnt++;
    end

    @(negedge clk);
    rst_n = 1'b1;
    // Wait up to 4 cycles for frame_buffer_i to enter WRITE (in_ready=1)
    repeat (2) @(posedge clk);
    #1;
    if (in_ready !== 1'b1) begin
      $display("FAIL [post-reset]: in_ready (uio_out[4]) = %b (expected 1)", in_ready);
      err_cnt++;
    end
    $display("Phase 1 OK: uio_oe=%b, in_ready=%b", uio_oe, in_ready);

    // -------------------------------------------------------------------------
    // Phase 2: Full Closed-Loop Calibration (Gain + Offset + Skew via TT pins)
    // -------------------------------------------------------------------------
    $display("=== Phase 2: Full closed-loop calibration (%0d VDL windows) ===", N_VDL_UPDATES);

    while ((vdl_updates < N_VDL_UPDATES) && (cycles < MAX_CYCLES)) begin
      @(negedge clk);

      // Verify unused output pins remain clean
      if ((uio_out[5] !== 1'b0) || (uio_out[3:0] !== 4'b0000)) begin
        $display("FAIL [pins]: uio_out[5]=%b uio_out[3:0]=%b", uio_out[5], uio_out[3:0]);
        err_cnt++;
      end

      // 1) Write interface to frame_buffer_i
      if (in_ready === 1'b1) begin
        if (wr_ch == 0) begin
          // Sample all 4 channels of the analog TI-ADC with current VDL settings
          for (int m = 0; m < NUM_ADC; m++) begin
            t_ideal_ps = (real'(wr_frame_idx * longint'(NUM_ADC) + longint'(m)) * TS_PS) + skew_ps[0];
            t_eff_ps   = (real'(wr_frame_idx * longint'(NUM_ADC) + longint'(m)) * TS_PS)
                       + skew_ps[m] + vdl_delay_ps(m, vdl_code_ext);
            phase_id   = 2.0 * PI * (FREQ / TS_PS) * t_ideal_ps;
            phase_eff  = 2.0 * PI * (FREQ / TS_PS) * t_eff_ps;
            s_id       = AMP * $sin(phase_id);
            s_raw      = gain_ch[m] * (AMP * $sin(phase_eff)) + offs_ch[m];
            s_ideal_ring[wr_frame_idx[4:0]][m] = s_id;
            s_raw_ring[wr_frame_idx[4:0]][m]   = s_raw;
            wr_frame_bytes[m]                  = quantize_s8(s_raw);
          end
        end
        ui_in_drv  = wr_frame_bytes[wr_ch];
        write_drv  = 1'b1;
        ivalid_drv = 1'b1;
      end else begin
        ui_in_drv  = 8'h00;
        write_drv  = 1'b0;
        ivalid_drv = 1'b0;
      end

      // 2) Read arbitration between vdl_buffer_o (priority when idle) and frame_buffer_o
      if (!vdl_rd_active && !samp_rd_active) begin
        if (vdl_ovalid === 1'b1) begin
          vdl_rd_active = 1'b1;
          vdl_rd_idx    = 0;
        end else if (sample_ovalid === 1'b1) begin
          samp_rd_active = 1'b1;
          samp_rd_idx    = 0;
        end
      end

      if (vdl_rd_active) begin
        out_sel_drv = 1'b1;
        read_drv    = 1'b1;
      end else if (samp_rd_active) begin
        out_sel_drv = 1'b0;
        read_drv    = 1'b1;
      end else begin
        out_sel_drv = 1'b0;
        read_drv    = 1'b0;
      end

      ui_in     = ui_in_drv;
      uio_in[0] = write_drv;
      uio_in[1] = ivalid_drv;
      uio_in[2] = read_drv;
      uio_in[3] = out_sel_drv;

      // Sample uo_out combinational mux output BEFORE posedge clk shifts addr_sel
      #1;
      if (vdl_rd_active) begin
        mcu_vdl_buf[vdl_rd_idx] = int'(uo_out);
      end else if (samp_rd_active) begin
        samp_rd_buf[samp_rd_idx] = $signed(uo_out);
      end

      @(posedge clk);
      #1;
      cycles++;

      // Advance write pointer when byte was accepted
      if (write_drv && ivalid_drv) begin
        if (wr_ch == NUM_ADC - 1) begin
          wr_ch = 0;
          wr_frame_idx++;
        end else begin
          wr_ch++;
        end
      end

      // Advance VDL read state
      if (vdl_rd_active) begin
        if (vdl_rd_idx == NUM_ADC - 2) begin
          // All 3 VDL bytes read; update external VDLs
          for (int p = 0; p < NUM_ADC - 1; p++) begin
            vdl_code_ext[p] = mcu_vdl_buf[p];
          end
          vdl_rd_active = 1'b0;
          vdl_rd_idx    = 0;

          if ((vdl_updates < 4) || (vdl_updates % 20 == 19) || (vdl_updates >= N_VDL_UPDATES - N_AVG_WIN)) begin
            $display("  vdl_upd %3d (cyc %7d): vdl=[%3d, %3d, %3d]  rel_skew_ps=[%6.2f, %6.2f, %6.2f]",
                     vdl_updates, cycles,
                     vdl_code_ext[0], vdl_code_ext[1], vdl_code_ext[2],
                     (skew_ps[1] + vdl_delay_ps(1, vdl_code_ext)) - skew_ps[0],
                     (skew_ps[2] + vdl_delay_ps(2, vdl_code_ext)) - skew_ps[0],
                     (skew_ps[3] + vdl_delay_ps(3, vdl_code_ext)) - skew_ps[0]);
          end

          if (vdl_updates >= N_VDL_UPDATES - N_AVG_WIN) begin
            for (int p = 0; p < NUM_ADC - 1; p++) begin
              rel_skew_avg[p] += ((skew_ps[p+1] + vdl_delay_ps(p+1, vdl_code_ext)) - skew_ps[0])
                               / real'(N_AVG_WIN);
            end
          end
          vdl_updates++;
        end else begin
          vdl_rd_idx++;
        end
      end

      // Advance calibrated sample read state
      if (samp_rd_active) begin
        if (samp_rd_idx == NUM_ADC - 1) begin
          for (int m = 0; m < NUM_ADC; m++) begin
            y_val = real'(int'(samp_rd_buf[m]));
            s_ref = s_ideal_ring[rd_frame_idx[4:0]][m];

            if (rd_frame_idx < longint'(WIN_FRAMES)) begin
              first_raw_mse += (s_raw_ring[rd_frame_idx[4:0]][m] - s_ref)
                             * (s_raw_ring[rd_frame_idx[4:0]][m] - s_ref);
              first_cal_mse += (y_val - s_ref) * (y_val - s_ref);
              first_cnt++;
            end

            if (vdl_updates >= N_VDL_UPDATES - N_AVG_WIN) begin
              final_cal_mse += (y_val - s_ref) * (y_val - s_ref);
              final_cnt++;
              acc_s[m]  += s_ref;
              acc_y[m]  += y_val;
              acc_ss[m] += s_ref * s_ref;
              acc_ys[m] += y_val * s_ref;
            end
          end
          if (vdl_updates >= N_VDL_UPDATES - N_AVG_WIN) begin
            fit_cnt++;
          end

          rd_frame_idx++;
          samp_rd_active = 1'b0;
          samp_rd_idx    = 0;
        end else begin
          samp_rd_idx++;
        end
      end
    end

    // Clear read/write lines and verify no stuck valid flags
    @(negedge clk);
    uio_in = 8'h00;
    ui_in  = 8'h00;
    repeat (2) @(posedge clk);
    #1;

    // -------------------------------------------------------------------------
    // Phase 3: Final Assertions
    // -------------------------------------------------------------------------
    if (vdl_updates < N_VDL_UPDATES) begin
      $display("FAIL [timeout]: only %0d/%0d VDL updates completed in %0d cycles (deadlock?)",
               vdl_updates, N_VDL_UPDATES, cycles);
      err_cnt++;
    end

    if (vdl_ovalid !== 1'b0) begin
      $display("FAIL [vdl_ovalid]: remained high after reading 3 VDL bytes");
      err_cnt++;
    end

    frame_diff = int'(wr_frame_idx - rd_frame_idx);
    if ((frame_diff < 0) || (frame_diff > 6)) begin
      $display("FAIL [frame balance]: wr_frames=%0d rd_frames=%0d (diff=%0d)",
               wr_frame_idx, rd_frame_idx, frame_diff);
      err_cnt++;
    end

    // Skew residual check
    for (int p = 0; p < NUM_ADC - 1; p++) begin
      if ((rel_skew_avg[p] > (2.5 * VDL_STEP_PS)) || (rel_skew_avg[p] < -(2.5 * VDL_STEP_PS))) begin
        $display("FAIL [skew]: ch%0d avg residual skew = %.3f ps (tol +/-%.2f ps)",
                 p + 1, rel_skew_avg[p], 2.5 * VDL_STEP_PS);
        err_cnt++;
      end
    end

    // Gain / Offset / RMS checks on 8-bit pin outputs
    raw_rms       = $sqrt(first_raw_mse / real'(first_cnt));
    first_cal_rms = $sqrt(first_cal_mse / real'(first_cnt));
    final_cal_rms = $sqrt(final_cal_mse / real'(final_cnt));

    g_min = 1e9; g_max = -1e9;
    b_min = 1e9; b_max = -1e9;
    for (int m = 0; m < NUM_ADC; m++) begin
      g_fit = (real'(fit_cnt) * acc_ys[m] - acc_y[m] * acc_s[m])
            / (real'(fit_cnt) * acc_ss[m] - acc_s[m] * acc_s[m]);
      b_fit = (acc_y[m] - g_fit * acc_s[m]) / real'(fit_cnt);
      if (g_fit < g_min) g_min = g_fit;
      if (g_fit > g_max) g_max = g_fit;
      if (b_fit < b_min) b_min = b_fit;
      if (b_fit > b_max) b_max = b_fit;
    end
    g_spread = g_max / g_min - 1.0;
    b_spread = b_max - b_min;

    $display("Summary | frames wr=%0d rd=%0d | cycles=%0d | vdl_updates=%0d",
             wr_frame_idx, rd_frame_idx, cycles, vdl_updates);
    $display("Summary | RMS error vs ideal: raw=%.3f LSB -> first_cal=%.3f LSB -> final_cal=%.3f LSB",
             raw_rms, first_cal_rms, final_cal_rms);
    $display("Summary | Final 8-bit spread: gain=%.3f %%  offset=%.3f LSB",
             100.0 * g_spread, b_spread);
    $display("Summary | Final avg rel skew (last %0d win): [%.3f, %.3f, %.3f] ps",
             N_AVG_WIN, rel_skew_avg[0], rel_skew_avg[1], rel_skew_avg[2]);

    if (final_cal_rms >= 0.6 * raw_rms) begin
      $display("FAIL [rms]: insufficient calibrated RMS reduction (%.3f -> %.3f LSB)",
               raw_rms, final_cal_rms);
      err_cnt++;
    end
    if (g_spread >= 0.015) begin
      $display("FAIL [gain]: spread %.3f %% >= 1.5 %%", 100.0 * g_spread);
      err_cnt++;
    end
    if (b_spread >= 0.6) begin
      $display("FAIL [offset]: spread %.3f LSB >= 0.6 LSB", b_spread);
      err_cnt++;
    end

    if (err_cnt == 0) begin
      $display("PASS: Full closed-loop tt_um_ti_tbadc_cal verification succeeded.");
    end else begin
      $display("FAIL: %0d error(s) detected.", err_cnt);
      $fatal(1, "tt_um_ti_tbadc_cal testbench failed");
    end
    $finish;
  end

endmodule

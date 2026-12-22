// Blind timing-skew estimator based on Mean Absolute Difference (MAD)
// Algorithm: Gu et al., IEEE JSSC, Feb 2025 (baseband, multiplier-less, divider-less).
//
// Pipelined architecture (375 MHz+ FPGA / ASIC):
//   Stage 1: Adjacent |x_{p+1} - x_p| pairs -> mad_q
//   Stage 2: Window accumulation (2^WIN_LOG2 valid frames) -> acc_win
//   Stage 3a: 2-cycle registered tree sum -> sum_all_q
//   Stage 3b: Serialized (N_CHANNELS-1 cycles) shift-read + registered error -> vdl_code_o

module skew_estimator #(
  parameter int N_CHANNELS = 4,   // M: interleaved channels (>= 2)
  parameter int DATA_W     = 8,   // Signed input sample width (S8.0)
  parameter int VDL_W      = 8,   // n: unsigned VDL control code width
  parameter int WIN_LOG2   = 10   // Window W = 2^WIN_LOG2 valid cycles (default 1024)
) (
  input  logic                                    clk,
  input  logic                                    rst_n,
  input  logic                                    valid_i,
  input  logic signed [DATA_W-1:0]                sample_i [N_CHANNELS],
  output logic        [N_CHANNELS-2:0][VDL_W-1:0] vdl_code_o,
  output logic                                    valid_o
);

  localparam int ACC_W  = DATA_W + WIN_LOG2;
  localparam int SUM_W  = ACC_W + $clog2(N_CHANNELS);
  localparam int ERR_W  = ACC_W + (2 * $clog2(N_CHANNELS)) + 1;
  localparam int CH_W   = (N_CHANNELS > 2) ? $clog2(N_CHANNELS - 1) : 1;
  localparam int GRP_SZ = (N_CHANNELS + 3) / 4;

  localparam logic [WIN_LOG2-1:0] WIN_LAST = {WIN_LOG2{1'b1}};
  localparam logic [VDL_W-1:0]    VDL_MID  = {1'b1, {(VDL_W-1){1'b0}}};
  localparam logic [VDL_W-1:0]    VDL_MAX  = {VDL_W{1'b1}};
  localparam logic [VDL_W-1:0]    VDL_MIN  = {VDL_W{1'b0}};
  localparam logic [VDL_W-1:0]    VDL_ONE  = {{(VDL_W-1){1'b0}}, 1'b1};
  localparam logic [CH_W-1:0]     CH_LAST  = CH_W'(N_CHANNELS - 2);

  // Stage 1: MAD pairs
  logic signed [DATA_W-1:0]                 x_last_prev;
  logic                                     has_prev;
  logic        [N_CHANNELS-1:0][DATA_W-1:0] mad_pair;
  logic        [N_CHANNELS-1:0][DATA_W-1:0] mad_q;
  logic                                     mad_valid_q;

  // Stage 2: Window accumulators
  logic        [WIN_LOG2-1:0]               win_cnt;
  logic        [N_CHANNELS-1:0][ACC_W-1:0]  acc;
  logic        [N_CHANNELS-1:0][ACC_W-1:0]  acc_next;
  logic        [N_CHANNELS-1:0][ACC_W-1:0]  acc_win;
  logic                                     win_done_q;

  // Stage 3a: 2-cycle registered tree sum
  logic        [3:0][SUM_W-1:0]             sum_grp_next;
  logic        [3:0][SUM_W-1:0]             sum_grp_q;
  logic                                     sum_s1_v;
  logic        [SUM_W-1:0]                  sum_all_q;

  // Stage 3b: Serialized cumulative error (shift-register) + registered VDL update
  logic                                     upd_active;
  logic                                     err_valid_q;
  logic        [CH_W-1:0]                   ch_idx;
  logic        [CH_W-1:0]                   ch_idx_d;
  (* use_dsp = "no" *) logic signed [ERR_W-1:0] running_err_q;
  (* use_dsp = "no" *) logic signed [ERR_W-1:0] err_next;
  logic        [VDL_W-1:0]                  vdl_next_ch;

  function automatic logic [DATA_W-1:0] abs_diff(
    input logic signed [DATA_W-1:0] a,
    input logic signed [DATA_W-1:0] b
  );
    logic signed [DATA_W:0] diff;
    diff = $signed({a[DATA_W-1], a}) - $signed({b[DATA_W-1], b});
    return diff[DATA_W] ? (~diff[DATA_W-1:0] + {{(DATA_W-1){1'b0}}, 1'b1}) : diff[DATA_W-1:0];
  endfunction

  // Stage 1: Combinational MAD pairs + registers
  for (genvar p = 0; p < N_CHANNELS - 1; p++) begin : gen_mad_adj
    assign mad_pair[p] = abs_diff(sample_i[p+1], sample_i[p]);
  end
  assign mad_pair[N_CHANNELS-1] = abs_diff(sample_i[0], x_last_prev);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      x_last_prev <= '0;
      has_prev    <= 1'b0;
      mad_q       <= '0;
      mad_valid_q <= 1'b0;
    end else begin
      mad_valid_q <= 1'b0;
      if (valid_i) begin
        x_last_prev <= sample_i[N_CHANNELS-1];
        if (!has_prev) begin
          has_prev <= 1'b1;
        end else begin
          mad_q       <= mad_pair;
          mad_valid_q <= 1'b1;
        end
      end
    end
  end

  // Stage 2: Window accumulation
  always_comb begin
    for (int p = 0; p < N_CHANNELS; p++) begin
      acc_next[p] = acc[p] + ACC_W'(mad_q[p]);
    end
  end

  // Stage 3a: Partial group sums
  always_comb begin
    for (int g = 0; g < 4; g++) begin
      sum_grp_next[g] = '0;
      for (int j = 0; j < GRP_SZ; j++) begin
        if ((g * GRP_SZ + j) < N_CHANNELS) begin
          sum_grp_next[g] = sum_grp_next[g] + SUM_W'(acc_win[g * GRP_SZ + j]);
        end
      end
    end
  end

  // Stage 3b: Error accumulator (reads acc_win[0] only) & VDL update from registered running_err_q
  always_comb begin
    err_next = running_err_q
             + ($signed(ERR_W'(acc_win[0])) <<< $clog2(N_CHANNELS))
             - $signed(ERR_W'(sum_all_q));

    if (running_err_q == '0) begin
      vdl_next_ch = vdl_code_o[ch_idx_d];
    end else if (running_err_q[ERR_W-1]) begin
      vdl_next_ch = (vdl_code_o[ch_idx_d] == VDL_MAX) ? VDL_MAX : (vdl_code_o[ch_idx_d] + VDL_ONE);
    end else begin
      vdl_next_ch = (vdl_code_o[ch_idx_d] == VDL_MIN) ? VDL_MIN : (vdl_code_o[ch_idx_d] - VDL_ONE);
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      win_cnt       <= '0;
      acc           <= '0;
      acc_win       <= '0;
      win_done_q    <= 1'b0;
      sum_grp_q     <= '0;
      sum_s1_v      <= 1'b0;
      sum_all_q     <= '0;
      upd_active    <= 1'b0;
      err_valid_q   <= 1'b0;
      ch_idx        <= '0;
      ch_idx_d      <= '0;
      running_err_q <= '0;
      valid_o       <= 1'b0;
      for (int p = 0; p < N_CHANNELS - 1; p++) begin
        vdl_code_o[p] <= VDL_MID;
      end
    end else begin
      win_done_q  <= 1'b0;
      sum_s1_v    <= 1'b0;
      err_valid_q <= 1'b0;
      valid_o     <= 1'b0;

      // Stage 2 window counter & capture
      if (mad_valid_q) begin
        if (win_cnt == WIN_LAST) begin
          win_cnt    <= '0;
          acc_win    <= acc_next;
          win_done_q <= 1'b1;
          acc        <= '0;
        end else begin
          win_cnt <= win_cnt + 1'b1;
          acc     <= acc_next;
        end
      end

      if (upd_active) begin
        // Shift acc_win so Stage 3b always reads acc_win[0] without a 16:1 mux
        for (int p = 0; p < N_CHANNELS - 1; p++) begin
          acc_win[p] <= acc_win[p+1];
        end
      end

      // Stage 3a
      if (win_done_q) begin
        sum_grp_q <= sum_grp_next;
        sum_s1_v  <= 1'b1;
      end

      // Stage 3b cycle 1: accumulate error
      if (sum_s1_v) begin
        sum_all_q     <= sum_grp_q[0] + sum_grp_q[1] + sum_grp_q[2] + sum_grp_q[3];
        running_err_q <= '0;
        ch_idx        <= '0;
        upd_active    <= 1'b1;
      end else if (upd_active) begin
        running_err_q <= err_next;
        err_valid_q   <= 1'b1;
        ch_idx_d      <= ch_idx;
        if (ch_idx == CH_LAST) begin
          upd_active <= 1'b0;
        end else begin
          ch_idx <= ch_idx + 1'b1;
        end
      end

      // Stage 3b cycle 2: update VDL from registered running_err_q
      if (err_valid_q) begin
        vdl_code_o[ch_idx_d] <= vdl_next_ch;
        if (ch_idx_d == CH_LAST) begin
          valid_o <= 1'b1;
        end
      end
    end
  end

endmodule

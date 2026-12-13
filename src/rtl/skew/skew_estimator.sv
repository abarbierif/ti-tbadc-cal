// Blind timing-skew estimator based on Mean Absolute Difference (MAD)
// Algorithm: Gu et al., IEEE JSSC, Feb 2025 (multiplier-less, divider-less).
//
// Channel 0 is the fixed reference; channels 1 .. N_CHANNELS-1 output unsigned
// VDL control codes initialized at mid-scale (2^(VDL_W-1)) and updated by
// +/-1 LSB (saturated) at the end of each 2^WIN_LOG2 valid-cycle window.

module skew_estimator #(
  parameter int N_CHANNELS   = 4,   // M: number of interleaved channels (>= 2)
  parameter int DATA_W       = 8,   // Signed input sample width (S8.0)
  parameter int VDL_W        = 8,   // n: unsigned VDL control code width
  parameter int WIN_LOG2     = 10,  // Window W = 2^WIN_LOG2 valid cycles (default 1024)
  parameter int NYQUIST_EVEN = 0    // 0: odd Nyquist zone (baseband), 1: even Nyquist zone
) (
  input  logic                                    clk,
  input  logic                                    rst_n,
  input  logic                                    valid_i,
  input  logic signed [DATA_W-1:0]                sample_i [N_CHANNELS],
  output logic        [N_CHANNELS-2:0][VDL_W-1:0] vdl_code_o,
  output logic                                    valid_o
);

  localparam int ACC_W = DATA_W + WIN_LOG2;
  localparam int SUM_W = ACC_W + $clog2(N_CHANNELS);
  localparam int ERR_W = ACC_W + (2 * $clog2(N_CHANNELS)) + 1;

  localparam logic [WIN_LOG2-1:0] WIN_LAST = {WIN_LOG2{1'b1}};
  localparam logic [VDL_W-1:0]    VDL_MID  = {1'b1, {(VDL_W-1){1'b0}}};
  localparam logic [VDL_W-1:0]    VDL_MAX  = {VDL_W{1'b1}};
  localparam logic [VDL_W-1:0]    VDL_MIN  = {VDL_W{1'b0}};
  localparam logic [VDL_W-1:0]    VDL_ONE  = {{(VDL_W-1){1'b0}}, 1'b1};

  // Registers
  logic signed [DATA_W-1:0]                x_last_prev;
  logic                                    has_prev;
  logic        [WIN_LOG2-1:0]              win_cnt;
  logic        [N_CHANNELS-1:0][ACC_W-1:0] acc;

  // Combinational signals
  logic        [N_CHANNELS-1:0][DATA_W-1:0] mad_pair;
  logic        [N_CHANNELS-1:0][ACC_W-1:0]  acc_next;
  logic        [SUM_W-1:0]                  sum_all;
  logic signed [ERR_W-1:0]                  running_err;
  logic        [N_CHANNELS-2:0][VDL_W-1:0]  vdl_code_next;
  logic                                     inc_step;

  function automatic logic [DATA_W-1:0] abs_diff(
    input logic signed [DATA_W-1:0] a,
    input logic signed [DATA_W-1:0] b
  );
    logic signed [DATA_W:0] diff;
    diff = $signed({a[DATA_W-1], a}) - $signed({b[DATA_W-1], b});
    return diff[DATA_W] ? (~diff[DATA_W-1:0] + {{(DATA_W-1){1'b0}}, 1'b1}) : diff[DATA_W-1:0];
  endfunction

  // Continuous assignments for unpacked input array elements ensure full sensitivity in all tools
  for (genvar p = 0; p < N_CHANNELS - 1; p++) begin : gen_mad_adj
    assign mad_pair[p] = abs_diff(sample_i[p+1], sample_i[p]);
  end
  assign mad_pair[N_CHANNELS-1] = abs_diff(sample_i[0], x_last_prev);

  always_comb begin
    // Accumulate phase MADs and compute total MAD sum
    sum_all = '0;
    for (int p = 0; p < N_CHANNELS; p++) begin
      acc_next[p] = acc[p] + ACC_W'(mad_pair[p]);
      sum_all     = sum_all + SUM_W'(acc_next[p]);
    end

    // Cumulative error without division: err[i] = sum_{p=0..i-1} (M * acc[p] - sum_all)
    running_err   = '0;
    vdl_code_next = vdl_code_o;
    inc_step      = 1'b0;

    for (int p = 0; p < N_CHANNELS - 1; p++) begin
      running_err = running_err
                  + ($signed(ERR_W'(acc_next[p])) * $signed(ERR_W'(N_CHANNELS)))
                  - $signed(ERR_W'(sum_all));

      if (running_err == '0) begin
        vdl_code_next[p] = vdl_code_o[p];
      end else begin
        // Odd Nyquist: MAD'(Ts) > 0 -> err < 0 means channel is early -> increase VDL delay (+1)
        inc_step = (NYQUIST_EVEN == 0) ? running_err[ERR_W-1] : ~running_err[ERR_W-1];
        if (inc_step) begin
          vdl_code_next[p] = (vdl_code_o[p] == VDL_MAX) ? VDL_MAX : (vdl_code_o[p] + VDL_ONE);
        end else begin
          vdl_code_next[p] = (vdl_code_o[p] == VDL_MIN) ? VDL_MIN : (vdl_code_o[p] - VDL_ONE);
        end
      end
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      x_last_prev <= '0;
      has_prev    <= 1'b0;
      win_cnt     <= '0;
      valid_o     <= 1'b0;
      for (int p = 0; p < N_CHANNELS; p++) begin
        acc[p] <= '0;
      end
      for (int p = 0; p < N_CHANNELS - 1; p++) begin
        vdl_code_o[p] <= VDL_MID;
      end
    end else begin
      valid_o <= 1'b0;
      if (valid_i) begin
        x_last_prev <= sample_i[N_CHANNELS-1];
        if (!has_prev) begin
          // Prime x_last_prev on the first valid cycle so window 0 wrap-around pair is exact
          has_prev <= 1'b1;
        end else if (win_cnt == WIN_LAST) begin
          win_cnt    <= '0;
          vdl_code_o <= vdl_code_next;
          valid_o    <= 1'b1;
          for (int p = 0; p < N_CHANNELS; p++) begin
            acc[p] <= '0;
          end
        end else begin
          win_cnt <= win_cnt + 1'b1;
          for (int p = 0; p < N_CHANNELS; p++) begin
            acc[p] <= acc_next[p];
          end
        end
      end
    end
  end

endmodule

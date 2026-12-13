

module reference #(
  parameter N_CHANNELS = 4,
  parameter ESTIMATION_W = 24,
  parameter REFERENCE_W = 26,
  parameter SIGNED = 0
)(
  input logic clk_i,
  input logic rst_ni,
  input logic ce_i,
  input logic batch_strobe_i,
  input logic [ESTIMATION_W-1:0] estimation_i [N_CHANNELS], // gain U24.9, offset S27.18

  output logic [REFERENCE_W-1:0] reference_o, // gain U26.11, offset S29.20
  output logic done_o
);

  localparam LOCAL_REFERENCE_W = ESTIMATION_W + $clog2(N_CHANNELS);
  localparam ADD_STAGES = $clog2(N_CHANNELS);
  localparam ADDER_N = N_CHANNELS / 2;
  localparam STAGE_W = $clog2(ADD_STAGES + 1);

  logic [LOCAL_REFERENCE_W-1:0] partial_q [ADDER_N]; // gain U26.9, offset S29.18
  logic [LOCAL_REFERENCE_W-1:0] partial_d [ADDER_N]; // gain U26.9, offset S29.18

  logic [LOCAL_REFERENCE_W-1:0] reference_d; // gain U26.11, offset S29.20

  logic [LOCAL_REFERENCE_W-1:0] operand_a [ADDER_N]; // gain U26.9, offset S29.18
  logic [LOCAL_REFERENCE_W-1:0] operand_b [ADDER_N]; // gain U26.9, offset S29.18

  logic [STAGE_W-1:0] stage_q, stage_d; 
  logic idle_d, idle_q;
  logic add_done_q, add_done_d;
  logic done_d;

  for (genvar i = 0; i < ADDER_N; i++) begin
    assign partial_d[i] = operand_a[i] + operand_b[i];

    always_ff @(posedge clk_i) begin
      if (!rst_ni) begin
        partial_q[i] <= '0;
      end else if (ce_i) begin
        partial_q[i] <= partial_d[i];
      end
    end
  end

  always_comb begin
    stage_d = stage_q;
    idle_d = idle_q;
    add_done_d  = 1'b0;
    done_d = 1'b0;
    reference_d = '0;
    operand_a = '{default: '0};
    operand_b = '{default: '0};

    if (batch_strobe_i) begin
      for (int i = 0; i < ADDER_N; i++) begin
        operand_a[i] = SIGNED ? LOCAL_REFERENCE_W'($signed(estimation_i[i*2])) : LOCAL_REFERENCE_W'(estimation_i[i*2]);
        operand_b[i] = SIGNED ? LOCAL_REFERENCE_W'($signed(estimation_i[(i*2)+1])) : LOCAL_REFERENCE_W'(estimation_i[(i*2)+1]);
      end
      stage_d = 1;
      add_done_d  = (ADD_STAGES == 1);
      idle_d = (ADD_STAGES == 1);
    end else if (!idle_q)begin
      for (int i = 0; i < ADDER_N/2; i++) begin
        if (i < (ADDER_N >> stage_q)) begin
          operand_a[i] = partial_q[i*2];
          operand_b[i] = partial_q[(i*2)+1];
        end
      end
      stage_d = stage_q + 1'b1;

      if (stage_q == ADD_STAGES - 1) begin
        add_done_d = 1'b1;
        idle_d = 1'b1;
      end
    end

    if (add_done_q) begin
      reference_d = partial_q[0];
      done_d = 1'b1;
    end
  end

  always_ff @(posedge clk_i) begin
    if (!rst_ni) begin
      stage_q <= '0;
      idle_q <= 1'b1;      
      add_done_q  <= 1'b0;
      reference_o <= '0;
      done_o <= 1'b0;
    end else if (ce_i) begin
      stage_q <= stage_d;
      idle_q <= idle_d;
      add_done_q  <= add_done_d;
      reference_o <= reference_d;
      done_o <= done_d;
    end
  end

endmodule: reference

module frame_buffer_fsm #(
)(
  input clk,
  input rst,
  input write,
  input valid,
  input frame_ready,
  output logic shift,
  output logic ovalid
);

  typedef enum [1:0] {IDLE, FILL, OVALID} state_t;
  state_t current_state, next_state;

  always_ff @(posedge clk) begin
    if(rst) current_state <= IDLE;
    else    current_state <= next_state;
  end

  always_comb begin
    next_state = current_state;

    case(current_state)
      IDLE: next_state = FILL;
      FILL: begin
        if(frame_ready) next_state = OVALID;
      end
      OVALID: next_state = FILL;
    endcase
  end

  always_comb begin
    shift = 0;
    ovalid = 0;

    case(current_state)
      IDLE: begin
        shift = 0;
	ovalid = 0;
      end
      FILL: begin
        if(write & valid) begin
	  shift = 1;
        end else begin
          shift = 0;
	end
	ovalid = 0;
      end
      OVALID: begin
        shift = 1;
	ovalid = 1;
      end
    endcase
  end

endmodule

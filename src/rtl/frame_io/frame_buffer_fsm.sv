module frame_buffer_fsm #(
)(
  input clk,
  input rst,
  input write,
  input valid,
  input fill_ready,
  input flush_ready,
  output logic shift,
  output logic flush
);

  typedef enum [1:0] {IDLE, FILL, FLUSH} state_t;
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
        if(fill_ready) next_state = FLUSH;
      end
      FLUSH: begin
        if(flush_ready) next_state = FILL;
      end
    endcase
  end

  always_comb begin
    shift = 0;
    flush = 0;
    case(current_state)
      IDLE: begin
        shift = 0;
	flush = 0;
      end
      FILL: begin
        if(write & valid) begin
	  shift = 1;
        end else begin
          shift = 0;
	end
	flush = 0;
      end
      FLUSH: begin
        shift = 1;
	flush = 1;
      end
    endcase
  end

endmodule

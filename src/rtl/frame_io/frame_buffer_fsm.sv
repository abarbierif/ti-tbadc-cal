module frame_buffer_fsm #(
)(
  input clk,
  input rst,
  input write,
  input valid,
  input fill_ready,
  input flush_ready,
  output logic shift,
  output logic sel_din,
  output logic sel_valid
);

  typedef enum {IDLE, FILL, FLUSH} state_t;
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
    case(current_state)
      IDLE: begin
        shift = 0;
	sel_din = 0;
	sel_valid = 0;
      end
      FILL: begin
        if(write & valid) begin
	  shift = 1;
        end else begin
            shift = 0;
	end
	sel_din = 0;
	sel_valid = 0;
      end
      FLUSH: begin
        shift = 1;
	sel_din = 1;
	sel_valid = 1;
      end
    endcase
  end

endmodule

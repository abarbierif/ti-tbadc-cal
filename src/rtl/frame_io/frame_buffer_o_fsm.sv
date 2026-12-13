module frame_buffer_o_fsm #(
)(
  input logic clk,
  input logic rst,
  input logic read,
  input logic frame_ready,
  output logic shift,
  input logic ivalid,
  input logic iready,
  output logic ovalid,
  output logic oready,
  output logic clear
);

  typedef enum [1:0] {IDLE, READ, OREADY, CLEAR} state_t;
  state_t current_state, next_state;

  always_ff @(posedge clk) begin
    if(rst) current_state <= IDLE;
    else    current_state <= next_state;
  end

  always_comb begin
    next_state = current_state;

    case(current_state)
      IDLE: next_state = OREADY;
      OREADY: begin
        if(ivalid) next_state = READ;
      end
      READ: begin
        if(frame_ready) next_state = CLEAR;
      end
      CLEAR: next_state = OREADY;
    endcase
  end

  always_comb begin
    shift = 0;
    ovalid = 0;
    oready = 0;
    clear = 0;

    case(current_state)
      IDLE: begin
        shift = 0;
	ovalid = 0;
	oready = 0;
        clear = 0;
      end
      OREADY: begin
        shift  = 0;
	ovalid = 0;
	oready = 1;
        clear  = 0;
      end
      READ: begin
        if(read && iready) begin
	  shift = 1;
        end else begin
          shift = 0;
	end
	ovalid = 1;
	oready = 0;
        clear = 0;
      end
      CLEAR: begin
        shift = 0;
	ovalid = 0;
	oready = 0;
        clear = 1;
       end
    endcase
  end

endmodule

module frame_buffer_i_fsm #(
)(
  input logic clk,
  input logic rst,
  input logic write,
  input logic frame_ready,
  output logic shift,
  input logic ivalid,
  input logic iready,
  output logic ovalid,
  output logic oready,
  output logic clear
);

  typedef enum [1:0] {IDLE, WRITE, OVALID, CLEAR} state_t;
  state_t current_state, next_state;

  always_ff @(posedge clk) begin
    if(rst) current_state <= IDLE;
    else    current_state <= next_state;
  end

  always_comb begin
    next_state = current_state;

    case(current_state)
      IDLE: next_state = WRITE;
      WRITE: begin
        if(frame_ready) next_state = OVALID;
      end
      OVALID: begin
        if(iready) next_state = CLEAR;
      end
      CLEAR: next_state = WRITE;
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
      WRITE: begin
        if(write && ivalid) begin
	  shift = 1;
        end else begin
          shift = 0;
	end
	ovalid = 0;
	oready = 1;
        clear = 0;
      end
      OVALID: begin
        shift = 0;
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

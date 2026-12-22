# TTSKY26c: 80.0 MHz / 12.50 ns
set TT_CLK_PERIOD 12.50
set TT_IO_DELAY [expr {0.1 * ${TT_CLK_PERIOD}}]

create_clock -name clk -period ${TT_CLK_PERIOD} [get_ports clk]

set_clock_uncertainty -setup 0.25 [get_clocks clk]
set_clock_uncertainty -hold  0.25 [get_clocks clk]

set_max_transition 0.30 [current_design]

set_input_delay  -clock clk ${TT_IO_DELAY} [remove_from_collection [all_inputs] [get_ports {clk}]]
set_output_delay -clock clk ${TT_IO_DELAY} [all_outputs]
set_driving_cell -lib_cell sky130_fd_sc_hd__inv_2 [all_inputs]

set_load 0.03 [all_outputs]

# TTSKY26c: 25 MHz / 40 ns
create_clock -name clk -period 40.0 [get_ports clk]
set_clock_uncertainty 0.25 [get_clocks clk]
set_input_delay  -clock clk 4.0 [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set_output_delay -clock clk 4.0 [all_outputs]
set_driving_cell -lib_cell sky130_fd_sc_hd__inv_2 [all_inputs]
set_load 0.03 [all_outputs]

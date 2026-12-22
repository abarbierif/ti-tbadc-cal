set SCRIPT_DIR   [file dirname [file normalize [info script]]]
set PROJECT_ROOT [file normalize [file join $SCRIPT_DIR .. ..]]
set DESIGN_NAME  "tt_um_ti_tbadc_cal"
set CORNER       $::env(CORNER)

set INPUTS_DIR   "${PROJECT_ROOT}/flow/fc/outputs"
set OUTPUTS_DIR  "${SCRIPT_DIR}/outputs/${CORNER}"

file mkdir       ${OUTPUTS_DIR}

set SDC          "${PROJECT_ROOT}/src/const/constraints.sdc"
set SPEF         "${INPUTS_DIR}/${DESIGN_NAME}.spef"
set NETLIST_NL   "${INPUTS_DIR}/${DESIGN_NAME}_post_routing.nl.v"
set DB           "/opt/eda/pdks/synopsys/db/sky130_fd_sc_hd__${CORNER}.db"

set_app_var search_path [list . [file dirname $DB]]
set_app_var link_path [list * ${DB}]                                   
set_app_var timing_remove_clock_reconvergence_pessimism true        

read_verilog ${NETLIST_NL}                                                 
current_design ${DESIGN_NAME}                                                
read_parasitics -format spef ${SPEF}
source ${SDC}                                                        
report_annotated_parasitics -check -list_not_annotated > $OUTPUTS_DIR/annotated_parasitics.rpt
set_propagated_clock [all_clocks]
update_timing -full

check_timing -verbose > $OUTPUTS_DIR/check_timing.rpt
report_timing -delay_type max -max_paths 10 -slack_lesser_than 1000 -path_type full_clock_expanded -nosplit > $OUTPUTS_DIR/timing_setup.rpt
report_timing -delay_type min -max_paths 10 -slack_lesser_than 1000 -path_type full_clock_expanded -nosplit > $OUTPUTS_DIR/timing_hold.rpt
report_global_timing > $OUTPUTS_DIR/global_timing.rpt
report_constraint -all_violators -nosplit > $OUTPUTS_DIR/all_violators.rpt
report_analysis_coverage > $OUTPUTS_DIR/analysis_coverage.rpt
write_sdf -version 3.0 -context verilog -include {SETUPHOLD RECREM} -input_port_nets $OUTPUTS_DIR/${DESIGN_NAME}.${CORNER}.sdf

exit                                   

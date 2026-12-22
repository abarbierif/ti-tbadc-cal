puts "SYNTHESIS"

compile_fusion -from initial_map -to logic_opto

#synth reports
report_resources -hier > ${REPORTS_DIR}/synth_resources.rpt
report_constraints -all_violators > ${REPORTS_DIR}/synth_constraints.rpt
report_reference > ${REPORTS_DIR}/synth_cells.rpt
report_qor > ${REPORTS_DIR}/synth_qor.rpt
report_timing -max_paths 10 > ${REPORTS_DIR}/synth_timing.rpt
report_timing -delay_type min -max_paths 10 > ${REPORTS_DIR}/synth_timing_hold.rpt
report_area > ${REPORTS_DIR}/synth_area.rpt
report_power > ${REPORTS_DIR}/synth_power.rpt

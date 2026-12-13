puts "COARSE PLACEMENT"

compile_fusion -from initial_place -to initial_place

# coarse placement reports
report_resources -hier > ${REPORTS_DIR}/coarse_placement_resources.rpt
report_constraints -all_violators > ${REPORTS_DIR}/coarse_placement_constraints.rpt
report_reference > ${REPORTS_DIR}/coarse_placement_cells.rpt
report_qor > ${REPORTS_DIR}/coarse_placement_qor.rpt
report_timing > ${REPORTS_DIR}/coarse_placement_timing.rpt
report_area > ${REPORTS_DIR}/coarse_placement_area.rpt
report_power > ${REPORTS_DIR}/coarse_placement_power.rpt
report_utilization > ${REPORTS_DIR}/coarse_placement_utilization.rpt
report_congestion > ${REPORTS_DIR}/coarse_placement_congestion.rpt

puts "DETAILED PLACEMENT"

compile_fusion -from initial_drc -to final_opto

# detailed placement reports
report_resources -hier > ${REPORTS_DIR}/detailed_placement_resources.rpt
report_constraints -all_violators > ${REPORTS_DIR}/detailed_placement_constraints.rpt
report_reference > ${REPORTS_DIR}/detailed_placement_cells.rpt
report_qor > ${REPORTS_DIR}/detailed_placement_qor.rpt
report_timing > ${REPORTS_DIR}/detailed_placement_timing.rpt
report_area > ${REPORTS_DIR}/detailed_placement_area.rpt
report_power > ${REPORTS_DIR}/detailed_placement_power.rpt
report_utilization > ${REPORTS_DIR}/detailed_placement_utilization.rpt
report_congestion > ${REPORTS_DIR}/detailed_placement_congestion.rpt
check_legality > ${REPORTS_DIR}/detailed_placement_legality.rpt
report_activity -driver > ${REPORTS_DIR}/detailed_placement_activity.rpt

# outputs
write_def ${OUTPUTS_DIR}/${DESIGN_NAME}_place.def 
write_verilog ${OUTPUTS_DIR}/${DESIGN_NAME}_mapped.v
save_block
save_lib

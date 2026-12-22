puts "CTS"

clock_opt

# cts report
report_qor > ${REPORTS_DIR}/cts_qor.rpt
report_clock_qor > ${REPORTS_DIR}/cts_clock_qor.rpt
report_clock_qor -type structure > ${REPORTS_DIR}/cts_clock_qor_structure.rpt
report_timing -max_paths 10 > ${REPORTS_DIR}/cts_timing.rpt
report_timing -delay_type min -max_paths 10 > ${REPORTS_DIR}/cts_timing_hold.rpt

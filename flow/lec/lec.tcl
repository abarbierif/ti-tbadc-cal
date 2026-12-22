set SCRIPT_DIR    [file dirname [file normalize [info script]]]
set PROJECT_ROOT  [file normalize [file join $SCRIPT_DIR .. ..]]
set DESIGN_NAME   "tt_um_ti_tbadc_cal"
set FC_OUTPUT_DIR "${PROJECT_ROOT}/flow/fc/outputs"
set RTL_DIR       "${PROJECT_ROOT}/src/rtl"
set REPORTS_DIR   "${SCRIPT_DIR}/reports"
set DB_DIR        "/opt/eda/pdks/synopsys/db"
set SVF           "${FC_OUTPUT_DIR}/${DESIGN_NAME}.svf"

set STAGE         $::env(STAGE)
if {$STAGE eq "SYNTH"} {
    set IMPL ${FC_OUTPUT_DIR}/${DESIGN_NAME}.nl.v
} elseif {$STAGE eq "ROUTE"} {
    set IMPL ${FC_OUTPUT_DIR}/${DESIGN_NAME}_post_routing.nl.v
}

file mkdir        "${REPORTS_DIR}"

foreach d [lsort [glob -nocomplain -type d $RTL_DIR/*]] {
    lappend RTL_FILES {*}[lsort [glob -nocomplain $d/*.sv $d/*.v]]
}

set synopsys_auto_setup true
set_svf -append ${SVF}

read_sverilog -container r -libname WORK ${RTL_FILES}
set_top r:/WORK/${DESIGN_NAME}

read_verilog -container i -libname WORK -05 ${IMPL}
read_db [ glob "${DB_DIR}/*.db" ]
set_top i:/WORK/${DESIGN_NAME}

match
verify

# reports
report_status            > ${REPORTS_DIR}/${STAGE}_lec_status.rpt
report_passing_points    > ${REPORTS_DIR}/${STAGE}_lec_passing_points.rpt
report_failing_points    > ${REPORTS_DIR}/${STAGE}_lec_failling_points.rpt
report_aborted_points    > ${REPORTS_DIR}/${STAGE}_lec_aborted_points.rpt
report_unverified_points > ${REPORTS_DIR}/${STAGE}_lec_unverified_points.rpt

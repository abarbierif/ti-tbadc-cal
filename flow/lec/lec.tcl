set SCRIPT_DIR   [file dirname [file normalize [info script]]]
set PROJECT_ROOT [file normalize [file join $SCRIPT_DIR .. ..]]
set DESIGN_NAME  "tt_um_ti_tbadc_cal"
set FC_OUTPUT_DIR "${PROJECT_ROOT}/flow/fc/outputs"
set RTL_DIR       "${PROJECT_ROOT}/src/rtl"
set DB_DIR        "/opt/eda/pdks/synopsys/db"
set SVF           "${FC_OUTPUT_DIR}/${DESIGN_NAME}.svf"
set IMPL          "${FC_OUTPUT_DIR}/${DESIGN_NAME}.v"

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

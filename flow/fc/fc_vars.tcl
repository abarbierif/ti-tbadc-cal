set_app_var sh_continue_on_error false

set SCRIPT_DIR   [file dirname [file normalize [info script]]]
set PROJECT_ROOT [file normalize [file join $SCRIPT_DIR .. ..]]
set DESIGN_NAME  "tt_um_ti_tbadc_cal"
set RUNS_DIR     "${PROJECT_ROOT}/runs"
set RUN_DIR      [clock format [clock seconds] -format "RUN_%Y-%m-%d_%Hh%Mm"]
set REPORTS_DIR  "${RUNS_DIR}/${RUN_DIR}/reports" 
set OUTPUTS_DIR  "${PROJECT_ROOT}/flow/fc/outputs"

file mkdir ${RUNS_DIR}/${RUN_DIR} ${REPORTS_DIR} ${OUTPUTS_DIR}

set TECHNOLOGY_FILE "/opt/eda/pdks/synopsys/tech/sky130A_fd_sc_hd.tf"
set NDM             "/opt/eda/pdks/synopsys/ndm/sky130_fd_sc_hd.ndm"
set NDM_PHYSICAL    "/opt/eda/pdks/synopsys/ndm/sky130_fd_sc_hd_phys.ndm"
set RTL_DIR         "${PROJECT_ROOT}/src/rtl"
set SDC             "${PROJECT_ROOT}/src/const/constraints.sdc"
set DONT_USE        "${PROJECT_ROOT}/src/const/dont_use.tcl"
set DEF             "${PROJECT_ROOT}/def/tt_block_4x4_pg.def"
set GMAP            "/opt/eda/pdks/synopsys/tech/sky130A.ndm_gds.write.map"
set TLUP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.nominal.tluplus"
set TMAP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.mw2itf.map"
set CONFIG          "${SCRIPT_DIR}/fc_config.tcl"

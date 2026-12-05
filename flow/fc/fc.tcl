set_app_var sh_continue_on_error false

set PROJECT_ROOT "/home/abarbieri/projects/tt_titbadccal"
set DESIGN_NAME  "TT_TITBADCCAL"
set RUNS_DIR     "${PROJECT_ROOT}/runs"
set RUN_DIR      [clock format [clock seconds] -format "RUN_%Y-%m-%d_%Hh%Mm"]
set REPORTS_DIR  "${RUNS_DIR}/${RUN_DIR}/reports" 
set OUTPUTS_DIR  "${RUNS_DIR}/${RUN_DIR}/outputs"

file mkdir       "${RUNS_DIR}/${RUN_DIR}"
file mkdir       "${REPORTS_DIR}"
file mkdir       "${OUTPUTS_DIR}"

set TECHNOLOGY_FILE "/opt/eda/pdks/synopsys/tech/sky130A_fd_sc_hd.tf"
set NDM             "/opt/eda/pdks/synopsys/ndm/sky130_fd_sc_hd.ndm"
set RTL_DIR         "${PROJECT_ROOT}/rtl"
set SDC             "${PROJECT_ROOT}/constraints.sdc"
set DEF             "${PROJECT_ROOT}/../def/tt_block_3x3_pgvdd.def"
set GMAP            "/opt/eda/pdks/synopsys/tech/sky130A.ndm_gds.write.map"
set TLUP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.nominal.tluplus"
set TMAP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.mw2itf.map"

set rtl_files [glob -directory $RTL_DIR -types f *.sv]

proc tt_warn {msg} {puts "WARN: $msg"}

puts "SETTING DONE"
exit

puts "CREATING LIB"
create_lib -technology $TECHNOLOGY_FILE -ref_libs $NDM "${DESIGN_NAME}_LIB"
analyze -format sverilog $rtl_files
elaborate gain_full
set_top_module gain_full
current_design gain_full

puts "CONSTRAINTS"
source $SDC

#pre-compile reports
report_clock > ${REPORTS_DIR}/pre-synth_report_clock.rpt
analyze_datapath_extraction > ${REPORTS_DIR}/pre-synth_analyze_datapath_extraction.rpt

puts "PARASITICS"
read_parasitic_tech -tlup $TLUP -layermap $TMAP -name "${DESIGN_NAME}_TLU"
if {[catch {set_parasitics_parameters -early_spec "${DESIGN_NAME}_TLU" -late_spec "${DESIGN_NAME}_TLU"} err] } {
	tt_warn "set_parasitics_parameters: $err"
        if {[catch {set_parasitics_parameters -early_spec "${DESIGN_NAME}_TLU" -late_spec "${DESIGN_NAME}_TLU"} err2] } {
        	tt_warn "set_parasitics_parameters: $err2"
	}
}

puts "COMPILING..."
compile -no_autoungroup

#post-compile reports
#analyze_datapath > ${REPORTS_DIR}/post-synth_analyze_datapath.rpt
report_resources -hier > ${REPORTS_DIR}/post-synth_report_resources.rpt
report_qor > ${REPORTS_DIR}/post-synth_report_qor.rpt
report_timing > ${REPORTS_DIR}/post-synth_report_timing.rpt
report_area > ${REPORTS_DIR}/post-synth_report_area.rpt
report_power > ${REPORTS_DIR}/post-synth_report_power.rpt

puts "EXITING..."
#exit

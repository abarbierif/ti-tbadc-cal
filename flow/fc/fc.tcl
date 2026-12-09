set_app_var sh_continue_on_error false
set SCRIPT_DIR   [file dirname [file normalize [info script]]]
set PROJECT_ROOT [file normalize [file join $SCRIPT_DIR .. ..]]
set DESIGN_NAME  "tt_um_ti_tbadc_cal"
set RUNS_DIR     "${PROJECT_ROOT}/runs"
set RUN_DIR      [clock format [clock seconds] -format "RUN_%Y-%m-%d_%Hh%Mm"]
set REPORTS_DIR  "${RUNS_DIR}/${RUN_DIR}/reports" 
set OUTPUTS_DIR  "${RUNS_DIR}/${RUN_DIR}/outputs"
set LIBS_DIR     "${RUNS_DIR}/${RUN_DIR}/libs"

file mkdir       "${RUNS_DIR}/${RUN_DIR}"
file mkdir       "${REPORTS_DIR}"
file mkdir       "${OUTPUTS_DIR}"
file mkdir       "${LIBS_DIR}"

set TECHNOLOGY_FILE "/opt/eda/pdks/synopsys/tech/sky130A_fd_sc_hd.tf"
set NDM             "/opt/eda/pdks/synopsys/ndm/sky130_fd_sc_hd.ndm"
set RTL_DIR         "${PROJECT_ROOT}/src/rtl"
set SDC             "${PROJECT_ROOT}/src/const/constraints.sdc"
set DEF             "${PROJECT_ROOT}/def/tt_block_4x4_pg.def"
set GMAP            "/opt/eda/pdks/synopsys/tech/sky130A.ndm_gds.write.map"
set TLUP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.nominal.tluplus"
set TMAP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.mw2itf.map"

foreach d [lsort [glob -nocomplain -type d $RTL_DIR/*]] {
    lappend rtl_files {*}[lsort [glob -nocomplain $d/*.sv $d/*.v]]
}
puts "RTL files:\n[join $rtl_files \n]"

proc tt_warn {msg} {puts "WARN: $msg"}

puts "SETTING DONE"

puts "READING DESIGN..."
puts "creating lib..."
create_lib -technology ${TECHNOLOGY_FILE} -ref_libs ${NDM} "${LIBS_DIR}/${DESIGN_NAME}_LIB"
define_hdl_library "${DESIGN_NAME}_HDL_LIB" -path ${LIBS_DIR}
analyze -format sverilog -hdl_library "${DESIGN_NAME}_HDL_LIB" ${rtl_files}
elaborate -hdl_library "${DESIGN_NAME}_HDL_LIB" ${DESIGN_NAME}
set_top_module ${DESIGN_NAME}
# current_design tt_um_ti_tbadc_cal

puts "reading parasitics..."
read_parasitic_tech -tlup ${TLUP} -layermap ${TMAP} -name "${DESIGN_NAME}_TLU"
if {[catch {set_parasitics_parameters -early_spec "${DESIGN_NAME}_TLU" -late_spec "${DESIGN_NAME}_TLU"} err] } {
	tt_warn "set_parasitics_parameters: $err"
        if {[catch {set_parasitics_parameters -early_spec "${DESIGN_NAME}_TLU" -late_spec "${DESIGN_NAME}_TLU"} err2] } {
        	tt_warn "set_parasitics_parameters: $err2"
	}
}

puts "FLOORPLAN (tt 4x4 sky130 die)"
initialize_floorplan -control_type die -coincident_boundary false -boundary {{0 0} {682640 511360}} -core_offset {2.76 2.72} -site_def unithd -flip_first_row true

read_def ${DEF}

puts "READING DESIGN DONE"

puts "SYNTHESIZING..."
puts "reading constraints..."
source $SDC

#pre-compile reports
#report_clock > ${REPORTS_DIR}/pre-synth_report_clock.rpt
#analyze_datapath_extraction > ${REPORTS_DIR}/pre-synth_analyze_datapath_extraction.rpt

#puts "compiling..."
#compile -no_autoungroup
#
##post-compile reports
##analyze_datapath > ${REPORTS_DIR}/post-synth_analyze_datapath.rpt
#report_resources -hier > ${REPORTS_DIR}/post-synth_report_resources.rpt
#report_qor > ${REPORTS_DIR}/post-synth_report_qor.rpt
#report_timing > ${REPORTS_DIR}/post-synth_report_timing.rpt
#report_area > ${REPORTS_DIR}/post-synth_report_area.rpt
#report_power > ${REPORTS_DIR}/post-synth_report_power.rpt
#
#puts "SAVIG LIB..."
#save_lib
#
#puts "EXITING..."
#exit

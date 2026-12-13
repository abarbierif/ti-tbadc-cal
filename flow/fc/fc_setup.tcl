set_app_var sh_continue_on_error false

set SCRIPT_DIR   [file dirname [file normalize [info script]]]
set PROJECT_ROOT [file normalize [file join $SCRIPT_DIR .. ..]]
set DESIGN_NAME  "tt_um_ti_tbadc_cal"
set RUNS_DIR     "${PROJECT_ROOT}/runs"
set RUN_DIR      [clock format [clock seconds] -format "RUN_%Y-%m-%d_%Hh%Mm"]
set REPORTS_DIR  "${RUNS_DIR}/${RUN_DIR}/reports" 
set OUTPUTS_DIR  "${PROJECT_ROOT}/flow/fc/outputs"

file mkdir       "${RUNS_DIR}/${RUN_DIR}"
file mkdir       "${REPORTS_DIR}"
file mkdir       "${OUTPUTS_DIR}"

set TECHNOLOGY_FILE "/opt/eda/pdks/synopsys/tech/sky130A_fd_sc_hd.tf"
set NDM             "/opt/eda/pdks/synopsys/ndm/sky130_fd_sc_hd.ndm"
set RTL_DIR         "${PROJECT_ROOT}/src/rtl"
set SDC             "${PROJECT_ROOT}/src/const/constraints.sdc"
set DONT_USE        "${PROJECT_ROOT}/src/const/dont_use.tcl"
set DEF             "${PROJECT_ROOT}/def/tt_block_4x4_pg.def"
set GMAP            "/opt/eda/pdks/synopsys/tech/sky130A.ndm_gds.write.map"
set TLUP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.nominal.tluplus"
set TMAP            "/opt/eda/pdks/synopsys/tech/star_rcxt/skywater130.mw2itf.map"

# formality guidance
set_svf ${OUTPUTS_DIR}/${DESIGN_NAME}.svf

foreach d [lsort [glob -nocomplain -type d $RTL_DIR/*]] {
    lappend rtl_files {*}[lsort [glob -nocomplain $d/*.sv $d/*.v]]
}
puts "RTL files:\n[join $rtl_files \n]"

#proc tt_warn {msg} {puts "WARN: $msg"}

puts "SETTING DONE"

puts "READING DESIGN..."
puts "creating lib..."
create_lib -technology ${TECHNOLOGY_FILE} -ref_libs ${NDM} "${DESIGN_NAME}_LIB"
#define_hdl_library "${DESIGN_NAME}_HDL_LIB" -path ${LIBS_DIR}

analyze -format sverilog ${rtl_files}
elaborate ${DESIGN_NAME}
set_top_module ${DESIGN_NAME}
# current_design tt_um_ti_tbadc_cal

# cell policy
source ${DONT_USE}

# parasitics
read_parasitic_tech -tlup ${TLUP} -layermap ${TMAP} -name "${DESIGN_NAME}_TLU"
set_parasitics_parameters -early_spec "${DESIGN_NAME}_TLU" -late_spec "${DESIGN_NAME}_TLU"

# floorplan
puts "FLOORPLAN (tt 4x4 sky130 die)"
initialize_floorplan -control_type die -coincident_boundary false -boundary {{0 0} {682640 511360}} -core_offset {2.76 2.72} -site_def unithd -flip_first_row true

read_def ${DEF}

# set constraints
source $SDC

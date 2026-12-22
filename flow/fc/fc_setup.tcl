foreach d [lsort [glob -nocomplain -type d $RTL_DIR/*]] {
    lappend rtl_files {*}[lsort [glob -nocomplain $d/*.sv $d/*.v]]
}
puts "RTL files:\n[join $rtl_files \n]"

#proc tt_warn {msg} {puts "WARN: $msg"}

puts "SETTING DONE"

puts "READING DESIGN..."
puts "creating lib..."
create_lib -technology ${TECHNOLOGY_FILE} -ref_libs [list ${NDM} ${NDM_PHYSICAL}] "${DESIGN_NAME}_LIB"
#define_hdl_library "${DESIGN_NAME}_HDL_LIB" -path ${LIBS_DIR}

set_app_options -name hdlin.elaborate.ff_infer_sync_set_reset -value true

analyze -format sverilog ${rtl_files}
elaborate ${DESIGN_NAME}
set_top_module ${DESIGN_NAME}
#current_design tt_um_ti_tbadc_cal

# cell policy
source ${DONT_USE}

# parasitics
read_parasitic_tech -tlup ${TLUP} -layermap ${TMAP} -name "${DESIGN_NAME}_TLU"
set_parasitics_parameters -early_spec "${DESIGN_NAME}_TLU" -late_spec "${DESIGN_NAME}_TLU"

# read saif
read_saif ${SCRIPT_DIR}/activity.saif -strip_path ${DESIGN_NAME} -report
report_activity -rtl > ${REPORTS_DIR}/activity_rtl.rpt

# set constraints
source $SDC

# app options
source $CONFIG

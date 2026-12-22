set SCRIPT_DIR [file dirname [file normalize [info script]]]
source ${SCRIPT_DIR}/fc_vars.tcl

set STAGES {place cts route}
set FROM [expr {[info exists ::env(FROM)] ? $::env(FROM) : ""}]

if {$FROM eq ""} {
    set_svf ${OUTPUTS_DIR}/${DESIGN_NAME}.svf
    source ${SCRIPT_DIR}/fc_setup.tcl
    source ${SCRIPT_DIR}/fc_config.tcl
    source ${SCRIPT_DIR}/fc_synth.tcl
    source ${SCRIPT_DIR}/fc_floor.tcl
    save_block -as ${DESIGN_NAME}/floor
    set FROM place
} else {
    set prev [dict get {place floor cts place route cts} $FROM]
    open_lib ${SCRIPT_DIR}/${DESIGN_NAME}_LIB
    copy_block -from_block ${DESIGN_NAME}/$prev -to_block ${DESIGN_NAME} -force
    open_block ${DESIGN_NAME}
    set_svf -append ${OUTPUTS_DIR}/${DESIGN_NAME}.svf
}

foreach stage [lrange $STAGES [lsearch $STAGES $FROM] end] {
    source fc_$stage.tcl
    save_block -as ${DESIGN_NAME}/$stage
}

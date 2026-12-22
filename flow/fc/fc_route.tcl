puts "ROUTE"

route_opt

# write parasitics
write_parasitics -output ${OUTPUTS_DIR}/${DESIGN_NAME}

# loop to add decap cells
foreach {prefix cells} {DECAP {decap_12 decap_8 decap_6 decap_4 decap_3}} {
	set decaps {}
	foreach cell $cells {
		append_to_collection decaps [get_lib_cells */sky130_fd_sc_hd__$cell]
	}
	create_stdcell_fillers -lib_cells $decaps -prefix $prefix
	connect_pg_net -automatic
	remove_stdcell_fillers_with_violation
}

# loop to add filler cells
foreach {prefix cells} {FILL {fill_8 fill_4 fill_2 fill_1}} {
	set fillers {}
	foreach cell $cells {
		append_to_collection fillers [get_lib_cells */sky130_fd_sc_hd__$cell]
       	}
	create_stdcell_fillers -lib_cells $fillers -prefix $prefix
	connect_pg_net -automatic
	remove_stdcell_fillers_with_violation
}

# reports routing
#report_resources -hier > ${REPORTS_DIR}/routing_resources.rpt
report_constraints -all_violators > ${REPORTS_DIR}/routing_constraints.rpt
report_reference > ${REPORTS_DIR}/routing_cells.rpt
report_qor > ${REPORTS_DIR}/routing_qor.rpt
report_timing -max_paths 10 > ${REPORTS_DIR}/routing_timing.rpt
report_timing -delay_type min -max_paths 10 > ${REPORTS_DIR}/routing_timing_hold.rpt
report_area > ${REPORTS_DIR}/routing_area.rpt
report_power > ${REPORTS_DIR}/routing_power.rpt
report_utilization > ${REPORTS_DIR}/routing_utilization.rpt
report_congestion > ${REPORTS_DIR}/routing_congestion.rpt
# check_legality > ${REPORTS_DIR}/routing_legality.rpt
# report_activity -driver > ${REPORTS_DIR}/routing_activity.rpt
check_routes > ${REPORTS_DIR}/routing_check_routes.rpt
check_lvs -max_errors 100 > ${REPORTS_DIR}/routing_check_lvs.rpt
check_pg_connectivity > ${REPORTS_DIR}/routing_pg_connectivity.rpt

# tt ask for GDS and LEF, it is necessary to extract PG stripes information at this point for LEF
set lef_data [open ${OUTPUTS_DIR}/lef_data.txt w]
foreach net {VPWR VGND} {
	foreach_in_collection shape [get_shapes -quiet -of_objects [get_nets $net] -filter "layer_name==met4"] {
		puts $lef_data "$net [join [get_attribute $shape bbox]]"
	}
}
close $lef_data

# outputs
write_gds -layer_map $GMAP -layer_map_format icc2 -output_pin geometry ${OUTPUTS_DIR}/${DESIGN_NAME}.raw.gds
write_verilog -include {pg_netlist all_physical_cells} ${OUTPUTS_DIR}/${DESIGN_NAME}_post_routing.v
write_verilog -exclude {pg_netlist all_physical_cells} ${OUTPUTS_DIR}/${DESIGN_NAME}_post_routing.nl.v
write_def ${OUTPUTS_DIR}/${DESIGN_NAME}_post_routing.def
write_sdc -output ${OUTPUTS_DIR}/${DESIGN_NAME}_post_routing.sdc
save_block -as ${DESIGN_NAME}/route
save_lib

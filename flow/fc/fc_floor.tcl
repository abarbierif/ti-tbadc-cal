# tile die
puts "FLOORPLAN (tt 4x4 sky130 die)"
initialize_floorplan -control_type die \
  -coincident_boundary false \
  -boundary {{0 0} {682640 511360}} \
  -core_offset {2.76 2.72} \
  -site_def unithd \
  -flip_first_row true

# pins
read_def ${DEF}
set n_pins [sizeof_collection [get_terminals -quiet -filter "port.port_type!=power && port.port_type!=ground"]]
puts "signal terminals from template DEF: $n_pins"
if {$n_pins != 43} { error "expected 43 signal terminals from $DEF, got $n_pins" }

# pg and ports
foreach {net type} {VPWR power VGND ground} {
    if {[sizeof_collection [get_nets -quiet $net]] == 0} { create_net -$type $net }
    if {[sizeof_collection [get_ports -quiet $net]] == 0} {
        create_port -direction inout -port_type $type $net
    }
    connect_pg_net -net $net [get_ports $net]
}
connect_pg_net -automatic

# well taps
# sky130 latch-up: every point within 15 um of a tap; LibreLane uses 13 um.
create_tap_cells -lib_cell [get_lib_cells */sky130_fd_sc_hd__tapvpwrvgnd_1] \
  -distance 13 -pattern every_row -prefix TAP -skip_fixed_cells
connect_pg_net -automatic

# pg rails, m4 straps
# met4 straps stay inside the core so they never touch the top-edge signal pins.
# TT power-pin rules: met4, >= 1.2 um wide, within 10 um of top and bottom edges.
create_pg_std_cell_conn_pattern tt_std_rail -layers {met1} -rail_width {0.48 0.48}
set_pg_strategy tt_std_rail_s -core -pattern {{name: tt_std_rail} {nets: {VPWR VGND}}}
create_pg_mesh_pattern tt_m4_mesh \
  -layers {{{vertical_layer: met4} {width: 1.6} {spacing: 1.6} {pitch: 38.87} {offset: 13.0}}}
set_pg_strategy tt_m4_s -core -pattern {{name: tt_m4_mesh} {nets: {VPWR VGND}}}
compile_pg -strategies {tt_std_rail_s tt_m4_s}
check_pg_connectivity > ${REPORTS_DIR}/pg_connectivity.rpt
check_pg_drc > ${REPORTS_DIR}/pg_drc.rpt

# routing layers
set_ignored_layers -min_routing_layer met1 -max_routing_layer met4

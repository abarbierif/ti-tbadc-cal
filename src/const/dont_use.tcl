# sky130_fd_sc_hd cell policy for a Tiny Tapeout tile.
# 1) drc_exclude.cells: cells LibreLane never uses because their layouts fail DRC.
# 2) Cells we keep out of a first-silicon tile: spare/probe macros, scan and
#    clock-gating flops, latches, tristates and low-power cells.
#    The 2026-08-23 run picked macro_sparecell (mcon.CON.10, li.6) and sdfxtp.
set _exclude /opt/eda/pdks/sky130A/libs.tech/openlane/sky130_fd_sc_hd/drc_exclude.cells
set _fh [open $_exclude r]
set _cells [split [string trim [read $_fh]] "\n"]
close $_fh
foreach pat {macro_sparecell probe_p_* probec_p_* sdf* sedf* sdlclkp_* dlclkp_*
             dlrb* dlrt* dlxb* dlxt* einv* ebuf* lpflow_* edfx*} {
    lappend _cells sky130_fd_sc_hd__$pat
}
set _n 0
foreach c $_cells {
    set lc [get_lib_cells -quiet */[string trim $c]]
    if {[sizeof_collection $lc]} {
        set_dont_use $lc
        incr _n [sizeof_collection $lc]
    }
}
puts "dont_use: $_n lib cells"
# conb_1 is the only tie cell in the HD library.
set_attribute [get_lib_cells */sky130_fd_sc_hd__conb_1] dont_use false
unset _exclude _fh _cells _n

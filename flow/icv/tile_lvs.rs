// IC Validator LVS for a Tiny Tapeout tile (sky130A, sky130_fd_sc_hd), VLSI 2026-2.
// Layout:     the final GDS (official HD cell layouts + FC routing, met1-met4).
// Schematic:  the powered netlist <top>.v (Verilog, VPWR/VGND) over the HD cell
//             CDL (sky130_fd_sc_hd.cdl). run_icv.sh lvs sets the env vars below.
// Teaching deck, same device recognition as the course labs extended to the
// routing stack: nfet_01v8 / pfet_01v8_hvt (special_* cells map to the same
// devices), bulk pins ignored, W/L mismatch = warning. Not a foundry deck.

#include "icv.rh"

#pragma envvar default LVS_TOP     "tt_um_top"
#pragma envvar default LVS_SCH_V   "top.v"
#pragma envvar default LVS_CELL_CDL "/opt/eda/pdks/sky130A/libs.ref/sky130_fd_sc_hd/cdl/sky130_fd_sc_hd.cdl"

error_options(error_limit_per_check = 10000);

schematic_netlist = schematic(
    schematic_file = {{$LVS_SCH_V, VERILOG}},
    schematic_library_file = {{$LVS_CELL_CDL, SPICE}},
    cell = $LVS_TOP
);

NWELL  = assign({{64, 20}});
DIFF   = assign({{65, 20}});
TAP    = assign({{65, 44}});
POLYD  = assign({{66, 20}});
POLYRM = assign({{66, 15}});   // poly resistor marker (conb_1 tie cells)
LICON  = assign({{66, 44}});
NPLUS  = assign({{93, 44}});
PPLUS  = assign({{94, 20}});
LI1    = assign({{67, 20}});
MCON   = assign({{67, 44}});
MET1   = assign({{68, 20}});
VIA1   = assign({{68, 44}});
MET2   = assign({{69, 20}});
VIA2   = assign({{69, 44}});
MET3   = assign({{70, 20}});
VIA3   = assign({{70, 44}});
MET4   = assign({{71, 20}});
M4PIN  = assign({{71, 16}});
M4TEXT = assign_text({{71, 5}});

POLY    = POLYD not POLYRM;   // conducting poly
resbody = POLYD and POLYRM;
psub    = buildsub(NWELL);
ptap    = (TAP and PPLUS) not NWELL;
ntap    = TAP and NPLUS and NWELL;
gate    = POLY and DIFF;
ngate   = gate and NPLUS not NWELL;
pgate   = gate and PPLUS and NWELL;
ndiff1  = DIFF and NPLUS not NWELL not POLY;
pdiff1  = DIFF and PPLUS and NWELL not POLY;
ndiff   = ndiff1 interacting ngate;
pdiff   = pdiff1 interacting pgate;
dcont   = LICON and (DIFF or TAP);
pcont   = POLY and LICON;
m4all   = MET4 or M4PIN;

GBL = connect({
    {{LI1, ndiff, pdiff, ntap, ptap}, dcont},
    {{LI1, POLY}, pcont},
    {{ngate, pgate}, POLY},
    {{ptap}, psub},
    {{ntap}, NWELL},
    {{LI1, MET1}, MCON},
    {{MET1, MET2}, VIA1},
    {{MET2, MET3}, VIA2},
    {{MET3, m4all}, VIA3}
});

GBL = text_net(
    connect_sequence = GBL,
    text_layer_items = {{m4all, M4TEXT}},
    use_text = ALL,
    attach_text = TOP,
    shorts = KEEP_ONE,
    opens = MERGE_CONNECTED_AND_TOP
);

width_length_fn : function (void) returning void {
    calc_mos_properties();
    w : double = mos_width_avg();
    l : double = mos_length_avg();
    dev_save_double_properties({{"w", w}, {"l", l}});
}

all_devices = init_device_matrix(GBL);

nmos(
    matrix = all_devices,
    device_name = "nfet_01v8",
    gate = ngate, source = ndiff, drain = ndiff,
    optional_pins = {{psub, "b"}},
    property_function = width_length_fn,
    schematic_devices = {
        {device_name = "nfet_01v8", ignore_pins = {"b", "B", "BULK"}},
        {device_name = "special_nfet_01v8", ignore_pins = {"b", "B", "BULK"}}
    }
);

pmos(
    matrix = all_devices,
    device_name = "pfet_01v8_hvt",
    gate = pgate, source = pdiff, drain = pdiff,
    optional_pins = {{NWELL, "b"}},
    property_function = width_length_fn,
    schematic_devices = {
        {device_name = "pfet_01v8_hvt", ignore_pins = {"b", "B", "BULK"}},
        {device_name = "special_pfet_01v8_hvt", ignore_pins = {"b", "B", "BULK"}}
    }
);

resistor(
    matrix = all_devices,
    device_name = "sky130_fd_pr__res_generic_po",
    device_body = resbody,
    terminal_a = POLY,
    terminal_b = POLY
);

devices_db = extract_devices(all_devices);
layout_netlist = netlist(devices_db);

cmp = init_compare_matrix();
match(cmp,
    detect_permutable_ports = true,
    match_by_net_name = true,
    match_condition = {property_mismatch = WARNING}
);
// Series merging: the HD CDL writes some stacks as m=2 devices sharing one
// middle node (a21oi_2: sndA1), while the layout has two separate stacks.
// Same circuit; merging series stacks makes the two netlists comparable.
merge_series(cmp, NMOS, {"nfet_01v8"});
merge_series(cmp, PMOS, {"pfet_01v8_hvt"});
merge_parallel(cmp, NMOS, {"nfet_01v8"});
merge_parallel(cmp, PMOS, {"pfet_01v8_hvt"});

compare(
    state = cmp,
    schematic = schematic_netlist,
    layout = layout_netlist,
    action_on_error = EXPLODE
);

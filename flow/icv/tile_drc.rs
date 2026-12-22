// IC Validator DRC for a Tiny Tapeout tile (sky130A, sky130_fd_sc_hd), VLSI 2026-2.
// Teaching deck: minimum width/spacing of every layer the flow draws (front end
// as in the course labs, plus li1, met1-met4 and their cuts) and the TT rule that
// met5 stays empty. Values from the SkyWater 130 nm rule manual (um).
// NOT a sign-off deck: no wide-metal, density, antenna or end-of-line rules.
// The authoritative DRC is the Tiny Tapeout precheck (Magic + KLayout).
// Input: icv -f GDSII -i <tile>.gds -c <top> tile_drc.rs   (run_icv.sh drc)

#include "icv.rh"

error_options(error_limit_per_check = 10000);

NWELL = assign({{64, 20}});
DIFF  = assign({{65, 20}});
POLY  = assign({{66, 20}});
LICON = assign({{66, 44}});
NPLUS = assign({{93, 44}});
PPLUS = assign({{94, 20}});
LI1   = assign({{67, 20}});
MCON  = assign({{67, 44}});
MET1  = assign({{68, 20}});
VIA1  = assign({{68, 44}});
MET2  = assign({{69, 20}});
VIA2  = assign({{69, 44}});
MET3  = assign({{70, 20}});
VIA3  = assign({{70, 44}});
MET4  = assign({{71, 20}});
VIA4  = assign({{71, 44}});
MET5  = assign({{72, 20}});

PDIFF = DIFF and PPLUS and NWELL;

{ @ "nwell.1: nwell width < 0.84";      internal1(NWELL, distance < 0.84, extension = NONE); }
{ @ "nwell.2a: nwell spacing < 1.27";   external1(NWELL, distance < 1.27, extension = RADIAL); }
{ @ "difftap.1: diff width < 0.15";     internal1(DIFF, distance < 0.15, extension = NONE); }
{ @ "difftap.3: diff spacing < 0.27";   external1(DIFF, distance < 0.27, extension = RADIAL); }
{ @ "poly.1a: poly width < 0.15";       internal1(POLY, distance < 0.15, extension = NONE); }
{ @ "poly.2: poly spacing < 0.21";      external1(POLY, distance < 0.21, extension = RADIAL); }
{ @ "licon.1: licon1 width < 0.17";     internal1(LICON, distance < 0.17, extension = NONE); }
{ @ "licon.2: licon1 spacing < 0.17";   external1(LICON, distance < 0.17, extension = RADIAL); }
{ @ "li.1: li1 width < 0.17";           internal1(LI1, distance < 0.17, extension = NONE); }
{ @ "li.3: li1 spacing < 0.17";         external1(LI1, distance < 0.17, extension = RADIAL); }
{ @ "ct.1: mcon width < 0.17";          internal1(MCON, distance < 0.17, extension = NONE); }
{ @ "ct.2: mcon spacing < 0.19";        external1(MCON, distance < 0.19, extension = RADIAL); }
{ @ "m1.1: met1 width < 0.14";          internal1(MET1, distance < 0.14, extension = NONE); }
{ @ "m1.2: met1 spacing < 0.14";        external1(MET1, distance < 0.14, extension = RADIAL); }
{ @ "via.1a: via width < 0.15";         internal1(VIA1, distance < 0.15, extension = NONE); }
{ @ "via.2: via spacing < 0.17";        external1(VIA1, distance < 0.17, extension = RADIAL); }
{ @ "m2.1: met2 width < 0.14";          internal1(MET2, distance < 0.14, extension = NONE); }
{ @ "m2.2: met2 spacing < 0.14";        external1(MET2, distance < 0.14, extension = RADIAL); }
{ @ "via2.1a: via2 width < 0.20";       internal1(VIA2, distance < 0.20, extension = NONE); }
{ @ "via2.2: via2 spacing < 0.20";      external1(VIA2, distance < 0.20, extension = RADIAL); }
{ @ "m3.1: met3 width < 0.30";          internal1(MET3, distance < 0.30, extension = NONE); }
{ @ "m3.2: met3 spacing < 0.30";        external1(MET3, distance < 0.30, extension = RADIAL); }
{ @ "via3.1: via3 width < 0.20";        internal1(VIA3, distance < 0.20, extension = NONE); }
{ @ "via3.2: via3 spacing < 0.20";      external1(VIA3, distance < 0.20, extension = RADIAL); }
{ @ "m4.1: met4 width < 0.30";          internal1(MET4, distance < 0.30, extension = NONE); }
{ @ "m4.2: met4 spacing < 0.30";        external1(MET4, distance < 0.30, extension = RADIAL); }
{ @ "nwell.en.pdiff: nwell enclosure of pdiff < 0.18"; enclose(PDIFF, NWELL, distance < 0.18, extension = NONE); }
{ @ "ct.4: met1 must cover mcon";       MCON not MET1; }
{ @ "via.4: met1 must cover via";       VIA1 not MET1; }
{ @ "via.5: met2 must cover via";       VIA1 not MET2; }
{ @ "via2.4: met2 must cover via2";     VIA2 not MET2; }
{ @ "via2.5: met3 must cover via2";     VIA2 not MET3; }
{ @ "via3.4: met3 must cover via3";     VIA3 not MET3; }
{ @ "via3.5: met4 must cover via3";     VIA3 not MET4; }
{ @ "m1.6: met1 area < 0.083 um2";          area(MET1, value < 0.083); }
{ @ "m1.7: met1 hole area < 0.14 um2";     donut_holes(MET1, area < 0.14); }
{ @ "m2.6: met2 area < 0.0676 um2";        area(MET2, value < 0.0676); }
{ @ "m2.7: met2 hole area < 0.14 um2";     donut_holes(MET2, area < 0.14); }
{ @ "m3.6: met3 area < 0.24 um2";          area(MET3, value < 0.24); }
{ @ "m4.4a: met4 area < 0.24 um2";         area(MET4, value < 0.24); }
{ @ "TT: no met5 in a tile";            copy(MET5); }
{ @ "TT: no via4 in a tile";            copy(VIA4); }

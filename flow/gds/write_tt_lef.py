#!/usr/bin/env python3
"""Write the abstract LEF Tiny Tapeout's pin check expects.

Signal pins are copied from the template DEF (one met4 rectangle each), power
pins are the FC met4 stripes, and li1-met3 are blocked over the core.
Usage: write_tt_lef.py <top> <template.def> <pg_stripes.txt> <out.lef>
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from tt_template import read_stripes, read_template  # noqa: E402

CORE = (2760, 2720)  # core inset in nm (see fc_tt.tcl initialize_floorplan)


def um(v):
    return f"{v / 1000:.3f}"


def rect(r):
    return f"        RECT {um(r[0])} {um(r[1])} {um(r[2])} {um(r[3])} ;"


def main(top, pins_def, stripes_txt, out):
    die_w, die_h, pins = read_template(pins_def)
    stripes = read_stripes(stripes_txt)
    lines = [
        "VERSION 5.7 ;",
        'BUSBITCHARS "[]" ;',
        'DIVIDERCHAR "/" ;',
        f"MACRO {top}",
        "  CLASS BLOCK ;",
        f"  FOREIGN {top} ;",
        "  ORIGIN 0.000 0.000 ;",
        f"  SIZE {um(die_w)} BY {um(die_h)} ;",
    ]
    for name, (direction, layer, *r) in sorted(pins.items()):
        lines += [f"  PIN {name}", f"    DIRECTION {direction} ;",
                  f"    USE {'CLOCK' if name == 'clk' else 'SIGNAL'} ;",
                  "    PORT", f"      LAYER {layer} ;", rect(r), "    END", f"  END {name}"]
    for net, use in (("VPWR", "POWER"), ("VGND", "GROUND")):
        lines += [f"  PIN {net}", "    DIRECTION INOUT ;", f"    USE {use} ;",
                  "    PORT", "      LAYER met4 ;"]
        lines += [rect(r) for r in sorted(stripes[net])]
        lines += ["    END", f"  END {net}"]
    core = (CORE[0], CORE[1], die_w - CORE[0], die_h - CORE[1])
    lines += ["  OBS"]
    for layer in ("li1", "met1", "met2", "met3"):
        lines += [f"      LAYER {layer} ;", rect(core)]
    lines += ["  END", f"END {top}", "END LIBRARY", ""]
    Path(out).write_text("\n".join(lines))
    print(f"write_tt_lef: {len(pins)} signal pins, "
          f"{sum(len(v) for v in stripes.values())} power stripes -> {out}")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    main(*sys.argv[1:])

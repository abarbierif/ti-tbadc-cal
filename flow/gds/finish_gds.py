# Turn the Fusion Compiler stream-out into a Tiny Tapeout GDS (run with klayout -b -r).
#   1. Replace the NDM frame cells with the official sky130_fd_sc_hd GDS cells.
#   2. Add the prBoundary (235/4) rectangle over the whole die.
#   3. Add met4 pin shapes (71/16) and labels (71/5) for every template pin and
#      every VPWR/VGND stripe, on top of the met4 drawing (71/20).
# Variables (-rd): fc_raw, pdk_gds, out, pins_def, stripes, top, flow.
import sys

import pya

sys.path.insert(0, flow)  # noqa: F821  (klayout -rd)
from tt_template import read_stripes, read_template  # noqa: E402

MET4, MET4_PIN, MET4_LABEL, BOUNDARY = (71, 20), (71, 16), (71, 5), (235, 4)

fc = pya.Layout()
fc.read(fc_raw)  # noqa: F821
pdk = pya.Layout()
pdk.read(pdk_gds)  # noqa: F821
topc = fc.cell(top)  # noqa: F821
if topc is None:
    raise SystemExit(f"top cell {top} not in {fc_raw}")  # noqa: F821

replaced, missing = 0, []
for cell in fc.each_cell():
    if cell.cell_index() == topc.cell_index() or cell.name.startswith("$$"):
        continue  # FC via cells stay as written
    src = pdk.cell(cell.name)
    if src is None:
        missing.append(cell.name)
        continue
    cell.clear()
    cell.copy_tree(src)
    replaced += 1
if missing:
    raise SystemExit(f"cells missing from the PDK GDS: {sorted(missing)}")

dbu = fc.dbu


def box(rect_nm):
    lx, by, rx, ty = rect_nm
    return pya.Box(round(lx / 1000 / dbu), round(by / 1000 / dbu),
                   round(rx / 1000 / dbu), round(ty / 1000 / dbu))


li = {k: fc.layer(*k) for k in (MET4, MET4_PIN, MET4_LABEL, BOUNDARY)}
die_w, die_h, pins = read_template(pins_def)  # noqa: F821
topc.shapes(li[BOUNDARY]).insert(box((0, 0, die_w, die_h)))

shapes = [(name, rect[2:]) for name, rect in pins.items()]
for net, rects in read_stripes(stripes).items():  # noqa: F821
    shapes += [(net, r) for r in rects]
for name, rect in shapes:
    b = box(rect)
    topc.shapes(li[MET4]).insert(b)
    topc.shapes(li[MET4_PIN]).insert(b)
    topc.shapes(li[MET4_LABEL]).insert(pya.Text(name, pya.Trans(b.center())))

fc.write(out)  # noqa: F821
print(f"finish_gds: replaced {replaced} cells, {len(shapes)} pin shapes, wrote {out}")  # noqa: F821

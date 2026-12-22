# KLayout batch: fill small holes in met1..met4 of the final tile GDS.
# FC's technology file has no minimum-hole rule (sky130 m1.7/m2.7: hole area
# >= 0.14 um2), so routing can leave a tiny hole between a route and a cell
# shape of the same net (seen on the systolic 2x2 tile, 2026-11-09; Magic and
# KLayout precheck both flag it). A hole is enclosed by ONE merged polygon,
# i.e. one net, so filling it changes no connectivity and cannot reduce the
# spacing to anything else. Shapes are added to the top cell.
#   klayout -b -r fix_metal_holes.py -rd gds=<in/out.gds> -rd top=<top>
import klayout.db as db
LAYERS = {"met1": (68, 20), "met2": (69, 20), "met3": (70, 20), "met4": (71, 20)}
MIN_HOLE_UM2 = 0.14
ly = db.Layout()
ly.read(gds)
topc = ly.cell(top)
dbu = ly.dbu
total = 0
for name, (l, d) in LAYERS.items():
    li = ly.find_layer(l, d)
    if li is None:
        continue
    reg = db.Region(topc.begin_shapes_rec(li)).merged()
    holes = db.Region()
    for poly in reg.each():
        for h in range(poly.holes()):
            hp = db.Polygon(list(poly.each_point_hole(h)))
            if hp.area() * dbu * dbu < MIN_HOLE_UM2:
                holes.insert(hp)
    n = holes.count()
    if n:
        topc.shapes(li).insert(holes)
        for hp in holes.each():
            b = hp.bbox()
            print(f"fix_metal_holes: {name} hole filled at ({b.left*dbu:.3f},{b.bottom*dbu:.3f};{b.right*dbu:.3f},{b.top*dbu:.3f}) area {hp.area()*dbu*dbu:.4f} um2")
    total += n
if total:
    ly.write(gds)
print(f"fix_metal_holes: {total} hole(s) filled")

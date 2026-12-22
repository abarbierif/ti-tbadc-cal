# KLayout batch: close nwell gaps narrower than nwell.2a (1.27 um) in the top cell.
# Only gaps free of diff/tap are filled (all nwells are VPWR, so no connectivity change).
#   klayout -b -r fix_nwell_gaps.py -rd gds=<in/out.gds> -rd top=<top>
import klayout.db as db
NWELL, DIFF, TAP = (64, 20), (65, 20), (65, 44)
MIN_SPACE_UM = 1.27

ly = db.Layout()
ly.read(gds)
topc = ly.cell(top)
dbu = ly.dbu

def region(ld):
    li = ly.find_layer(*ld)
    return db.Region(topc.begin_shapes_rec(li)) if li is not None else db.Region()

nwell = region(NWELL).merged()
devices = region(DIFF) + region(TAP)

# area between nwell edges closer than MIN_SPACE_UM = the gaps that violate nwell.2a
gaps = nwell.space_check(int(round(MIN_SPACE_UM / dbu))).polygons().merged()
blocked = gaps.interacting(devices)
safe = gaps.not_interacting(devices)

for p in blocked.each():
    b = p.bbox()
    print(f"fix_nwell_gaps: NOT filled (diff/tap inside) at ({b.left*dbu:.3f},{b.bottom*dbu:.3f};{b.right*dbu:.3f},{b.top*dbu:.3f})")
for p in safe.each():
    b = p.bbox()
    print(f"fix_nwell_gaps: filled ({b.left*dbu:.3f},{b.bottom*dbu:.3f};{b.right*dbu:.3f},{b.top*dbu:.3f})")

if safe.count():
    topc.shapes(ly.layer(*NWELL)).insert(safe)
    ly.write(gds)
print(f"fix_nwell_gaps: {safe.count()} gap(s) filled, {blocked.count()} left for review")

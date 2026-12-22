"""Read the Tiny Tapeout template DEF and the FC power-stripe dump (shared by
finish_gds.py and write_tt_lef.py). Coordinates are integer nanometres."""
import re

_UNITS = re.compile(r"UNITS DISTANCE MICRONS (\d+) ;")
_DIE = re.compile(r"DIEAREA \( (\S+) (\S+) \) \( (\S+) (\S+) \) ;")
_PIN = re.compile(r" *- (\S+) \+ NET (\S+) \+ DIRECTION (\S+) \+ USE (\S+)")
_LAYER = re.compile(r" *\+ LAYER (\S+) \( (\S+) (\S+) \) \( (\S+) (\S+) \)")
_PLACED = re.compile(r" *\+ PLACED \( (\S+) (\S+) \) (\S+) ;")


def read_template(path):
    """Return (die_w, die_h, pins); pins maps name -> (direction, layer, lx, by, rx, ty)."""
    dbu = 1000
    die = None
    pins = {}
    lines = open(path).read().splitlines()
    i = 0
    while i < len(lines):
        line = lines[i]
        m = _UNITS.match(line)
        if m:
            dbu = int(m.group(1))
        m = _DIE.match(line)
        if m:
            die = [int(v) * 1000 // dbu for v in m.groups()]
        m = _PIN.match(line)
        if m and i + 3 < len(lines):
            name, _, direction, _use = m.groups()
            lay = _LAYER.match(lines[i + 2])
            plc = _PLACED.match(lines[i + 3])
            if lay and plc:
                layer = lay.group(1)
                lx, by, rx, ty = (int(v) * 1000 // dbu for v in lay.groups()[1:])
                ox, oy = (int(v) * 1000 // dbu for v in plc.groups()[:2])
                pins[name] = (direction, layer, ox + lx, oy + by, ox + rx, oy + ty)
                i += 4
                continue
        i += 1
    if die is None or die[:2] != [0, 0]:
        raise SystemExit(f"{path}: no DIEAREA with origin (0, 0)")
    return die[2], die[3], pins


def read_stripes(path):
    """pg_stripes.txt lines: '<net> lx by rx ty' in microns -> {net: [(lx, by, rx, ty) nm]}."""
    stripes = {}
    for line in open(path):
        f = line.split()
        if len(f) != 5:
            continue
        rect = tuple(round(float(v) * 1000) for v in f[1:])
        stripes.setdefault(f[0], []).append(rect)
    for net in ("VPWR", "VGND"):
        if not stripes.get(net):
            raise SystemExit(f"{path}: no met4 stripes for {net}")
    return stripes

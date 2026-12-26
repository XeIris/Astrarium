"""The trams and their stops, the power station and the wind: model_sources/campus/build.sh town works [name ...]

The tram's measures are those of sim/expedition/trams.gd and tram_view.gd: it is in its own metres, the rails at 0 and its length
along z. What is painted in a line's own colour is grey here, in tram_skin and tram_leaf, and TramView multiplies it."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_kit import *
import town_kit
from town_kit import _part

_SET = town_kit._up
def lying(f):
    """For what has floors and ceilings on both sides of its z = 0: the shader takes the street's light off a level face whose UV runs below 0,
    so all of this one's are moved up."""
    def go():
        town_kit._up = lambda u, v: _SET(u, v+16.); return f()
    go.__name__ = f.__name__; return go
def _standing(f):
    def go(): town_kit._up = _SET; return f()
    go.__name__ = f.__name__; return go

def shell(faces, ref, mat, smooth=50., inward=False, grain=None):
    """Loose polygons, each turned to face away from the point `ref`, or toward it."""
    ref = Vector(ref); out = []
    for f in faces:
        ps = [Vector(p) for p in f]; mid = sum(ps, Vector())/len(ps); n = Vector()
        for a, b in zip(ps, ps[1:]+ps[:1]): n += (a-mid).cross(b-mid)
        out.append(f if (n.dot(mid-ref) > 0) != inward else f[::-1])
    return _part(out, mat, grain, smooth)

def hole(x0, x1, y0, y1, r=.09, steps=3):
    return [(x+(x0+x1)/2, y+(y0+y1)/2) for x, y in rounded(x1-x0, y1-y0, r, steps)]

def run(profile, z0, z1, mat, smooth=40.):
    """`profile`, points of (x, y) seen from +z and going clockwise, drawn along z: its outside is on the left of its direction."""
    return _part([[(a[0], a[1], z0), (a[0], a[1], z1), (b[0], b[1], z1), (b[0], b[1], z0)] for a, b in zip(profile, profile[1:])], mat, Z, smooth)

# ---- the tram

W, L, NOSE, FLOOR, TOP = 1.25, 14.2, 13.1, .36, 2.60
DOORS, LEAF = (-8.1, -2.7, 2.7, 8.1), .68
SPANS = [(-NOSE, -8.1-LEAF), (-8.1+LEAF, -2.7-LEAF), (-2.7+LEAF, 2.7-LEAF), (2.7+LEAF, 8.1-LEAF), (8.1+LEAF, NOSE)]
BOGIES, RIB, FOLD, BLACK, PALE = (4.7, 11.35), 6.95, .23, "enamel#1b1e21", "enamel#e2dccb"
STEEL, YELLOW, LINING = "steel#aeb4b7", "enamel#d79a22", "enamel#cfcdc4"
# The windows of a span, round corners and all, and where its joint is.
def windows(a, b):
    if b-a > 4.2: return [(a+.10, a+2.06), (a+2.20, b-.10)] if a > 0 else [(a+.10, b-2.20), (b-2.06, b-.10)]
    if a > 0: return [(a+.10, RIB-.36)]
    if b < 0: return [(-RIB+.36, b-.10)]
    return [(a+.10, -.07), (.07, b-.10)]

def sides(make):
    """What `make` gives, its wall looking along +z with x along the tram, on both sides of the tram."""
    return [moved(make(s), s*W, 0, 0, 90*s) for s in (-1, 1)]

# The end: at a height, how far it stands out before the last frame and how wide it is.
BOW = [(.13, .90, 1.22), (.34, 1.03, 1.25), (.66, 1.09, 1.25), (1.12, 1.10, 1.25), (1.18, 1.09, 1.25), (1.62, .98, 1.25), (2.10, .80, 1.25), (2.46, .62, 1.248), (2.62, .53, 1.245), (2.76, .43, 1.235), (2.85, .34, 1.19), (2.92, .24, 1.10), (2.965, .15, .95)]
def bow(y, a, out=0.):
    """A point of the end that looks along +z, at a height and `a` degrees round it from the middle."""
    for (y0, d0, w0), (y1, d1, w1) in zip(BOW, BOW[1:]):
        if y <= y1 or y1 == BOW[-1][0]: t = min(max((y-y0)/(y1-y0), 0), 1); d, w = d0+(d1-d0)*t+out, w0+(w1-w0)*t+out; break
    s, c = math.sin(math.radians(a)), max(math.cos(math.radians(a)), 0); k = 2/2.9
    return (w*math.copysign(abs(s)**k, s), y, NOSE+d*c**k)

def patch(ys, angles, mat, out=0., inward=False, smooth=60.):
    return shell([[bow(y0, a, out), bow(y0, b, out), bow(y1, b, out), bow(y1, a, out)] for y0, y1 in zip(ys, ys[1:]) for a, b in zip(angles, angles[1:])], (0, 1.5, 12.), mat, smooth, inward)

ROUND = [-90, -82, -72, -62, -50, -38, -24, -10, 10, 24, 38, 50, 62, 72, 82, 90]
FEW = [-90, -62, -30, 30, 62, 90]
WIDE = [-54, -40, -26, -10, 10, 26, 40, 54]
SCREEN = [1.20, 1.62, 2.10, 2.40]
def both(near, mid): return fine(near)+coarse(mid)
def ends(parts): return [q for p in flat(parts) for q in (p, _behind(p))]
def _behind(p):
    q = p.copy(piece=p.piece); q.turn(180)
    return q

def tube(path, r, mat, sides=7): return sweep(path, [(r*math.cos(2*math.pi*i/sides), r*math.sin(2*math.pi*i/sides)) for i in range(sides)], mat)

def louvres(x, y0, y1, z0, z1, mat, count, out=.02):
    """Slats on a face at x that looks along its own sign."""
    s = 1 if x > 0 else -1; h = (y1-y0)/count
    return shell([[(x, y0+h*i, z0), (x, y0+h*i, z1), (x+s*out, y0+h*(i+.25), z1), (x+s*out, y0+h*(i+.25), z0)] for i in range(count)]+[[(x+s*out, y0+h*(i+.25), z0), (x+s*out, y0+h*(i+.25), z1), (x, y0+h*(i+1), z1), (x, y0+h*(i+1), z0)] for i in range(count)], (x-s, (y0+y1)/2, (z0+z1)/2), mat, 10.)

def cut(p, z, keep):
    """What of a part lies beyond z along the tram (`keep` 1) or before it (-1), or None."""
    q = p.copy(piece=p.piece)
    for one in (q, getattr(q, "mid", None)):
        if one is None: continue
        bmesh.ops.bisect_plane(one.bm, geom=one.bm.verts[:]+one.bm.edges[:]+one.bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, keep), clear_inner=True)
    if hasattr(q, "mid") and not q.mid.bm.faces: del q.mid; q.fine = True
    return q if q.bm.faces else None

def section(parts, end):
    """The middle of a tram between its joints, or the `end` beyond the one at +z. The folds between are TramView's (tram_fold)."""
    out = []
    for p in flat(parts):
        rows = ((RIB+FOLD, 1),) if end else ((RIB-FOLD, -1), (-RIB+FOLD, 1))
        for z, keep in rows: p = p and cut(p, z, keep)
        if p: out.append(p)
    return out

def tram_shape():
    """Only what throws shade inside and under it."""
    return [box((2.4, .1, 26.4), (0, 2.68, 0), BLACK, bevel=0), box((2.4, .1, 26.4), (0, .30, 0), BLACK, bevel=0)]+[box((.03, .84, 26.4), (s*1.19, .74, 0), BLACK, bevel=0) for s in (-1, 1)]+[box((.89, .08, .42), (s*.715, .80, z+w), BLACK, bevel=0) for s in (-1, 1) for z in (-10.9, -5.4, 0, 5.4, 10.9) for w in (-.82, .82) if not (abs(z) > 10 and w*z > 0)]

def _tram():
    out = []
    # The band of windows: black glass-like enamel outside, a pale lining inside, and panes between them (tram_glass).
    def wall(s):
        got = []
        for a, b in SPANS:
            holes = [(p, q) for p, q in windows(a, b)]
            near = sheet(rect(a, b, 1.14, TOP), [hole(p, q, 1.22, 2.42) for p, q in holes], BLACK, -.012, .035)
            inner = moved(sheet(rect(-b, -a, 1.14, 2.44), [hole(-q, -p, 1.22, 2.42) for p, q in holes], LINING, 0, .04), 0, 0, -.085, 180)
            got += both(near+inner, sheet(rect(a, b, 1.14, TOP), [rect(p, q, 1.22, 2.42) for p, q in holes], BLACK, -.012, 0)+moved(sheet(rect(-b, -a, 1.14, 2.44), [rect(-q, -p, 1.22, 2.42) for p, q in holes], LINING, 0, 0), 0, 0, -.085, 180))
            # Its sill, on which an elbow lies, the lining under it, a skirting and a heater's grille.
            got += [box((b-a, .035, .05), ((a+b)/2, 1.165, -.105), "enamel#a9aba6", bevel=.012, segments=1)]+moved([_part([[(-b, FLOOR, 0), (-a, FLOOR, 0), (-a, 1.15, 0), (-b, 1.15, 0)]], "enamel#b7bab4")], 0, 0, -.085, 180)
            got += fine([box((b-a, .11, .02), ((a+b)/2, FLOOR+.055, -.095), "enamel#3a3e41", bevel=.004, segments=1)])
            got += [box((b-a, .030, .014), ((a+b)/2, 1.123, .001), PALE, bevel=.004, segments=1)]
            for p, q in holes:
                # A light that tips open over each window, its rail and its catch.
                got += fine([box((q-p-.01, .026, .03), ((p+q)/2, 2.13, -.055), BLACK, bevel=.004, segments=1), box((.07, .03, .025), ((p+q)/2, 2.140, -.080), STEEL, bevel=.006, segments=1)])
        for d in DOORS:
            # The portal: posts, the header over the leaves with its lamp, a sill with a yellow edge.
            got += [box((.10, TOP-FLOOR, .13), (d+k*(LEAF+.05), (TOP+FLOOR)/2, -.095), LINING, bevel=.02, segments=1) for k in (-1, 1)]
            got += [box((2*LEAF, .20, .16), (d, 2.52, -.12), LINING, bevel=.02, segments=2), box((2*LEAF, .06, .05), (d, .245, -.03), "enamel#33373a", bevel=.006, segments=1)]
            got += fine([box((2*LEAF-.1, .012, .11), (d, FLOOR+.004, -.06), YELLOW, bevel=.003, segments=1), box((.55, .035, .012), (d, 2.52, -.203), "lamp#ffe2b8", bevel=0)]+[box((2*LEAF-.1, .006, .012), (d, FLOOR+.003, -.16-.04*i), STEEL, bevel=0) for i in range(4)])
            for k in (-1, 1): got += fine([lathe([(.034, 0), (.034, .012), (.026, .016), (.024, .010), (0, .010)], STEEL, 14).turn(90, X).move(d+k*(LEAF+.05), 1.30, -.16).turn(0), box((.10, .022, .012), (d+k*(LEAF+.05), 1.36, -.162), "enamel#c9c7be", bevel=0)])
            # Outside, the rail that the leaves slide on.
            got += [box((2*LEAF+.02, .05, .03), (d, 2.625, .004), BLACK, bevel=.006, segments=1)]
        return got
    out += sides(wall)
    # The roof: a cream shoulder that rounds into it, and the packs of batteries and coolers on top.
    shoulder = [(1.245, TOP), (1.25, 2.66), (1.235, 2.76), (1.19, 2.85), (1.10, 2.92), (.95, 2.965)]
    for s in (-1, 1):
        k = [(s*x, y) for x, y in shoulder]; k = k[::-1] if s < 0 else k
        out += both([run(k[::-1], -NOSE, NOSE, PALE, 70.)], [run([k[0], k[2], k[4], k[5]][::-1], -NOSE, NOSE, PALE, 70.)])
        out += fine([box((.03, .025, 2*NOSE), (s*1.243, 2.655, 0), "enamel#8f918c", bevel=0)])
    out += [run([(-.95, 2.965), (0, 3.0), (.95, 2.965)], -NOSE, NOSE, "enamel#a5a49e")]
    packs = [(-11.9, -8.9, "cool"), (-6.4, -3.5, "cell"), (-3.2, 3.2, "cell"), (3.5, 6.4, "cell"), (8.9, 11.9, "cool")]
    for a, b, kind in packs:
        prof = [(-.93, 2.95), (-.90, 3.22), (-.80, 3.32), (0, 3.35), (.80, 3.32), (.90, 3.22), (.93, 2.95)]; mat = "enamel#8c8e8b"; out += [run(prof, a, b, mat, 30.)]+[_part([[(x, y, z) for x, y in (prof if e else prof[::-1])]][:1], mat) for z, e in ((a, True), (b, False))]
        if kind == "cool":
            out += fine([louvres(s*.905, 3.0, 3.19, a+.2, b-.2, "enamel#4d5152", 6) for s in (-1, 1)])
            for z in (a+.85, b-.85): out += fine([lathe([(.36, 0), (.36, .03), (.32, .03), (.31, -.05), (0, -.05)], "enamel#3a3e40", 20).move(0, 3.36, z), cyl((0, 3.31, z), (0, 3.38, z), .07, "enamel#5a5e60", sides=10)]+[box((.62, .008, .035), (0, 3.345, z), "enamel#5a5e60", bevel=0).turn(45*i, Y, (0, 3.345, z)) for i in range(4)])
        else:
            n = round((b-a)/.65); out += fine([box((1.88, .02, .03), (0, 3.352, a+(b-a)*i/n), "enamel#767875", bevel=0) for i in range(1, n)]+[box((.02, .30, .03), (s*.925, 3.09, a+(b-a)*i/n), "enamel#767875", bevel=0) for i in range(1, n) for s in (-1, 1)])
    out += fine([cyl((s*.99, 2.985, -4.3), (s*.99, 2.985, 4.3), .02, "enamel#5c605f", sides=6, bevel=0) for s in (-1, 1)])
    # Under it: the floor's own pan, and two bogies between their arches.
    out += [box((2.30, .05, 2*NOSE), (0, .15, 0), "enamel#202326", bevel=0), _floor([-1.21, -.75, -.30], "felt#b3a894"), _floor([.30, .75, 1.21], "felt#b3a894")]
    for z in [s*b for b in BOGIES for s in (-1, 1)]:
        out += [box((1.9, .16, 2.1), (0, .26, z), "enamel#33383b", bevel=.02, segments=1)]
        for s in (-1, 1):
            out += [box((.12, .15, 2.2), (s*1.03, .30, z), "enamel#3d4346", bevel=.02, segments=1)]+fine([box((.07, .07, .62), (s*.7175, .075, z), "steel#6d6a66", bevel=.01, segments=1), cyl((s*1.03, .36, z), (s*1.03, .50, z), .10, "enamel#1d2022", sides=12)])
            for w in (-.8, .8):
                rim = [(.0, .06), (.10, .06), (.12, .03), (.24, .025), (.26, .055), (.295, .055), (.30, -.05), (.325, -.055), (.32, -.075), (0, -.075)]
                out += both([lathe(rim, "steel#77736e", 20).turn(-90*s, Z).move(s*.7475, .30, z+w), lathe([(0, .09), (.07, .085), (.085, .05), (0, .05)], "enamel#4a5053", 12).turn(-90*s, Z).move(s*.80, .30, z+w)], [_cyl_plain((s*.68, .30, z+w), (s*.80, .30, z+w), .30, "steel#77736e", 10)])
                out += fine([cyl((s*1.02, .30, z+w), (s*1.11, .30, z+w), .085, "enamel#2a2e30", sides=12)])
    # The ends: a black mask round the glass, a cream brow, and the dark board where a name goes.
    mask = [patch([1.14, SCREEN[0]], ROUND, BLACK, .002), patch([SCREEN[-1], 2.62], ROUND, BLACK, .002)]+[patch(SCREEN, [k*a for a in p], BLACK, .002) for k in (-1, 1) for p in ((54, 58, 62), (82, 86, 90))]
    out += both(ends(mask), ends([patch([1.14, SCREEN[0]], FEW, BLACK, .002), patch([SCREEN[-1], 2.62], FEW, BLACK, .002)]+[patch([SCREEN[0], SCREEN[-1]], [k*a for a in p], BLACK, .002) for k in (-1, 1) for p in ((54, 62), (82, 90))]))
    out += both(ends([patch([2.62, 2.76, 2.85, 2.92, 2.965], ROUND, PALE)]), ends([patch([2.62, 2.80, 2.965], FEW, PALE)]))
    out += ends([shell([[bow(2.965, a) for a in ROUND]+[(-.95, 2.965, NOSE), (.95, 2.965, NOSE)][:0]], (0, 1.5, 12.), "enamel#a5a49e")])
    out += both(ends([patch([1.14, 1.55, 2.10, 2.62], [k*a for a in p], "enamel#3a3f42", -.035, True) for k in (-1, 1) for p in ((54, 58, 62), (82, 90))]+[patch([.36, .8, 1.20], ROUND, "enamel#3a3f42", -.035, True), patch([2.40, 2.62], ROUND, "enamel#3a3f42", -.035, True)]), [])
    out += both(ends([patch([1.108, 1.138], ROUND, PALE, .008)]), ends([patch([1.108, 1.138], FEW, PALE, .010)]))
    out += fine(ends([patch([.30, .312], [-30, -18, -6, 6, 18, 30], BLACK, .006)]+[patch([.312, .645], [k*30, k*31.2], BLACK, .006) for k in (-1, 1)]+[patch([.40, .43], [-20, -10, 0, 10, 20], "enamel#3a3f42", .006)]))
    lamps = [patch([.70, .775], [k*a for a in (30, 36, 42, 48, 54, 60)], "lamp#fff0d8", .012) for k in (-1, 1)]+[patch([.60, .66], [k*a for a in (42, 48, 54, 60)], "enamel#7d1712", .010) for k in (-1, 1)]+[patch([.575, .80], [k*a for a in (27, 36, 42, 48, 54, 63)], BLACK, .006) for k in (-1, 1)]
    out += both(ends(lamps), ends([patch([.70, .775], [k*a for a in (30, 45, 60)], "lamp#fff0d8", .014) for k in (-1, 1)]+[patch([.575, .80], [k*a for a in (27, 45, 63)], BLACK, .008) for k in (-1, 1)]))
    # A wiper laid across the glass, cameras where mirrors were, a step at the coupler.
    a, b, c = Vector(bow(1.17, 8, .03)), Vector(bow(1.24, -20, .035)), Vector(bow(2.05, -30, .03))
    arm = [cyl(a, Vector(bow(1.70, -14, .035)), .010, BLACK, sides=6, bevel=0), cyl(Vector(bow(1.32, -8, .02)), Vector(bow(2.12, -19, .02)), .012, BLACK, sides=6, bevel=0), cyl(Vector(bow(1.17, 8, -.01)), a, .022, BLACK, sides=8)]
    cams = [q for s in (-1, 1) for q in (box((.16, .05, .06), (s*1.30, 2.50, NOSE+.05), BLACK, bevel=.015, segments=2), box((.05, .09, .10), (s*1.375, 2.48, NOSE+.05), BLACK, bevel=.02, segments=2))]
    out += fine(ends(arm+cams+[patch([.155, .20], [-34, -20, -6, 6, 20, 34], "steel#8d9193", .012)]))
    return out+_aboard()

@prop
@lying
def tram_body(): return section(_tram(), False), {"around": tram_shape(), "reach": 1.7}

@prop
@lying
def tram_body_end(): return section(_tram(), True), {"around": tram_shape(), "reach": 1.7}

@prop
@lying
def tram_fold():
    """One fold of the bellows at a joint, all round and out into its neighbours, as they slide over one another when the tram bends."""
    out = []; d = .075
    outer = [(1.232, .14), (1.232, 2.60), (1.215, 2.76), (1.08, 2.90), (.92, 2.95)]; outer += [(-x, y) for x, y in outer[::-1]]
    inner = [(1.10, FLOOR+.004), (1.10, 2.36), (1.04, 2.52), (.84, 2.575)]; inner += [(-x, y) for x, y in inner[::-1]]
    def ring_(line, deep, rows, facing):
        """`rows` of (how far along, how far drawn in)."""
        c = Vector((0, 1.45, 0)); at = lambda p, k: (p[0]*(1-k*deep), c.y+(p[1]-c.y)*(1-k*deep*.6))
        return shell([[(*at(p, k), z), (*at(q, k), z), (*at(q, m), w), (*at(p, m), w)] for p, q in zip(line, line[1:]) for (z, k), (w, m) in zip(rows, rows[1:])], (0, 1.45, 0), "felt#2c2f32", 20., facing)
    fold = [(-d, 1), (-.018, 0), (.018, 0), (d, 1)]
    out += both([ring_(outer, .035, fold, False), ring_(inner, -.035, fold, True)], [ring_(outer[::2]+outer[-1:], 0, [(-d, 0), (d, 0)], False), ring_(inner[::3]+inner[-1:], 0, [(-d, 0), (d, 0)], True)])
    # Plates lap over one another for the floor.
    return out+[box((2.18, .008, 2*d), (0, FLOOR+.004, 0), "steel#7d8183", bevel=0)]+fine(box((2.18, .004, .012), (0, FLOOR+.010, 0), "steel#5d6163", bevel=0)), {"around": [], "reach": .1}

def _floor(xs, mat, n=24): return shell([[(a, FLOOR, z), (b, FLOOR, z), (b, FLOOR, z+2*NOSE/n), (a, FLOOR, z+2*NOSE/n)] for a, b in zip(xs, xs[1:]) for z in [-NOSE+2*NOSE*i/n for i in range(n)]], (0, 0, 0), mat)

def _cyl_plain(a, b, r, mat, sides): p = cyl(a, b, r, mat, sides=sides, bevel=0); p.__dict__.pop("mid", None); return p

def _aboard():
    out = []
    # The floor is flecked sheet, darker down the aisle, with a line let in to either side of it.
    out += [_floor([-.30, .30], "felt#8f8d86")]+fine([box((.018, .008, 2*12.7), (s*.31, FLOOR+.002, 0), "enamel#b8b6ac", bevel=0) for s in (-1, 1)])
    # The ceiling: a middle panel with a slot for the air, a strip of light to either side, and coves down to the windows.
    cove = [(1.165, 2.43), (1.13, 2.50), (1.03, 2.565), (.86, 2.592), (.565, 2.600)]
    for s in (-1, 1):
        k = [(s*x, y) for x, y in cove]; out += both([shell(_run(k), (0, 1.5, 0), "enamel#d9d7ce", 60., True)], [shell(_run([k[0], k[2], k[4]]), (0, 1.5, 0), "enamel#d9d7ce", 60., True)])
        out += [shell([[(s*.50+.07, 2.602, -12.6), (s*.50+.07, 2.602, 12.6), (s*.50-.07, 2.602, 12.6), (s*.50-.07, 2.602, -12.6)]], (0, 1.5, 0), "lamp#ffeacb", inward=True)]
        out += fine([box((.014, .022, 25.6), (s*(.50+k_*.077), 2.60, 0), STEEL, bevel=0) for k_ in (-1, 1)])
    out += [shell([[(.42, 2.598, z), (-.42, 2.598, z), (-.42, 2.598, z+2.58), (.42, 2.598, z+2.58)] for z in [-12.9+2.58*i for i in range(10)]], (0, 1.5, 0), "enamel#cbc9c0", inward=True)]
    out += fine([box((.10, .012, 1.5), (0, 2.592, z), "enamel#4b4f51", bevel=0) for z in range(-12, 13, 3)]+[box((.012, .014, 1.46), (x, 2.586, z), "enamel#8c8e8a", bevel=0) for z in range(-12, 13, 3) for x in (-.03, 0, .03)])
    # The seats' frames and shells. Their cushions are in the line's colour (tram_skin).
    for x, z, way in seats():
        t = lambda parts: moved(parts, x, 0, z, 0 if way > 0 else 180)
        out += fine(t([_shell_seat(k) for k in (-.225, .225)]))+coarse(t([box((.88, .05, .42), (0, FLOOR+.40, .0), "joinery#b48a58", bevel=0), box((.88, .60, .05), (0, FLOOR+.74, -.21), "joinery#b48a58", bevel=0)]))
        out += [q for q in t([box((.30, .36, .16), (0, FLOOR+.18, -.04), "enamel#5a6063", bevel=.02, segments=1)])]
    # Poles stand at the aisle's end of each seat, bend into the ceiling, and rails run between them overhead.
    for x, z, way in seats():
        s = 1 if x > 0 else -1; back = z-way*.27; a = s*.285
        out += fine([tube(bend([(a, FLOOR+.42, back), (a, 2.12, back), (s*.36, 2.60, back)], .16, 4), .017, YELLOW), cyl((s*.36, 2.585, back), (s*.36, 2.602, back), .04, STEEL, sides=10, bevel=0), tube(bend([(a, FLOOR+1.0, back), (a+s*.05, FLOOR+1.10, back), (a+s*.18, FLOOR+1.10, back)], .04, 3), .014, YELLOW, 6)])
    for d in DOORS:
        for s in (-1, 1):
            z0, z1 = d-.95, d+.95
            out += fine([tube(bend([(s*.40, 2.60, z0), (s*.40, 2.16, z0+.06), (s*.40, 2.16, z1-.06), (s*.40, 2.60, z1)], .10, 3), .016, YELLOW)])
            for i in range(3):
                z = d-.50+.50*i; out += fine([box((.030, .20, .008), (s*.40, 2.07, z), "felt#2c2f32", bevel=0), cyl((s*.40, 2.16, z-.012), (s*.40, 2.16, z+.012), .024, BLACK, sides=8, bevel=0), sweep([(s*.40+.062*math.sin(a_), 1.925-.055*math.cos(a_)*(1.25 if math.cos(a_) > 0 else 1), z) for a_ in [2*math.pi*j/10 for j in range(10)]], [(.009*math.cos(b), .009*math.sin(b)) for b in [2*math.pi*j/4 for j in range(4)]], "enamel#e4e1d6", closed=True)])
            # A validator on its pole by the door, and a bar to lean on across the way.
            if s*d > 0:
                out += fine([cyl((s*1.02, FLOOR, d-.80), (s*1.02, 2.50, d-.80), .017, YELLOW, sides=8, bevel=0), box((.11, .24, .10), (s*1.0, 1.45, d-.80), "enamel#3b4144", bevel=.02, segments=2), box((.075, .09, .004), (s*1.0, 1.49, d-.80+.052), "lamp#7fd0c8", bevel=0)])
    # By each cab a locker with a rail round it for bags, and an extinguisher on its side.
    for e in (-1, 1):
        for s in (-1, 1):
            z = e*11.52; out += [box((.86, .86, .74), (s*.72, FLOOR+.43, z), "enamel#b7bab4", bevel=.03, segments=2), box((.88, .03, .78), (s*.72, FLOOR+.875, z), "enamel#4b5154", bevel=.01, segments=1)]
            out += fine([sweep(bend([(s*.31, FLOOR+.88, z-.33), (s*.31, FLOOR+1.08, z-.33), (s*.31, FLOOR+1.08, z+.33), (s*.31, FLOOR+.88, z+.33)], .07, 4), .013, YELLOW)]+[box((.012, .66, .012), (s*.285, FLOOR+.43, z+.02), "enamel#7c807e", bevel=0), box((.012, .05, .09), (s*.283, FLOOR+.50, z-.12), STEEL, bevel=.004, segments=1)])
        out += fine([cyl((.34, FLOOR+.90, e*11.72), (.34, FLOOR+.90, e*11.72+.001), .01, BLACK, sides=6, bevel=0)])
        # The cab, for whoever has to drive it by hand: a frame with glass in it, a desk and what is on it.
        z = e*12.80; bar = "enamel#33383b"
        out += [box((.09, TOP-FLOOR, .07), (s*1.10, (TOP+FLOOR)/2, z), bar, bevel=.01, segments=1) for s in (-1, 1)]+[box((2.2, .16, .07), (0, 2.51, z), bar, bevel=.01, segments=1), box((2.2, .50, .05), (0, FLOOR+.25, z), bar, bevel=.01, segments=1)]
        out += fine([box((.05, 1.75, .06), (s*.36, 1.60, z), bar, bevel=.008, segments=1) for s in (-1, 1)]+[box((.03, .28, .03), (.30, 1.35, z-e*.04), STEEL, bevel=.008, segments=1)])
        desk = [box((1.9, .62, .36), (0, FLOOR+.31, 13.62), "enamel#2c3134", bevel=.04, segments=2), slab([(-1.02, -.18), (1.02, -.18), (.80, .30), (-.80, .30)][::1], .05, "enamel#3b4144", bevel=.015, segments=2).turn(14, X).move(0, FLOOR+.68, 13.58)]
        desk += fine([box((.34, .20, .03), (x, FLOOR+.80, 13.74), BLACK, bevel=.012, segments=1).turn(-24, X, (0, FLOOR+.80, 13.74)) for x in (-.40, 0, .40)]+[box((.30, .16, .004), (x, FLOOR+.807, 13.725), "lamp#5a8f9a", bevel=0).turn(-24, X, (0, FLOOR+.80, 13.74)) for x in (-.40, 0, .40)]+[cyl((-.55, FLOOR+.70, 13.52), (-.55, FLOOR+.84, 13.50), .014, STEEL, sides=8), lathe([(0, .05), (.028, .035), (.03, .01), (.012, 0)], BLACK, 12).move(-.55, FLOOR+.83, 13.50)]+[lathe([(.016, 0), (.016, .012), (0, .014)], ["enamel#a8281e", "enamel#d79a22", "enamel#3f7a4a"][i % 3], 10).move(.30+.06*i, FLOOR+.715, 13.49) for i in range(5)])
        out += desk if e > 0 else [_behind(p) for p in flat(desk)]
    return out

def _run(line, z0=-12.9, z1=12.9): return [[(a[0], a[1], z0), (a[0], a[1], z1), (b[0], b[1], z1), (b[0], b[1], z0)] for a, b in zip(line, line[1:])]

def seats():
    """[middle across, middle of the pad along, which way it looks along z] of each pair."""
    return [(s*.715, z+w, -1 if w > 0 else 1) for z in (-10.9, -5.4, 0, 5.4, 10.9) for s in (-1, 1) for w in (-.82, .82) if not (abs(z) > 10 and w*z > 0)]

def _shell_seat(x):
    """A shell of bent sheet for one, whoever sits in it looking along +z."""
    side = bend([(0, FLOOR+.375, .205), (0, FLOOR+.39, -.13), (0, FLOOR+1.02, -.255)], .07, 3); w = .215; faces = []
    for off in (0, 1):
        pts = [(p.y-(.018 if off else 0), p.z-(.014 if off else 0)) for p in side]; faces.append([[(x-w, y0, z0), (x+w, y0, z0), (x+w, y1, z1), (x-w, y1, z1)][::1 if off == 0 else -1] for (y0, z0), (y1, z1) in zip(pts, pts[1:])])
    a, b = [[(p.y-(.018 if off else 0), p.z-(.014 if off else 0)) for p in side] for off in (0, 1)]
    rims = [[(x+s*w, *a[i]), (x+s*w, *a[i+1]), (x+s*w, *b[i+1]), (x+s*w, *b[i])][::s] for i in range(len(a)-1) for s in (-1, 1)]+[[(x-w, *a[-1]), (x+w, *a[-1]), (x+w, *b[-1]), (x-w, *b[-1])], [(x+w, *a[0]), (x-w, *a[0]), (x-w, *b[0]), (x+w, *b[0])]]
    return _part(faces[0]+faces[1]+rims, "joinery#b48a58", X, 30.)

def _painted():
    """What a line paints in its own colour: panels, the lower half of either end, and the seats' cloth. Greys only."""
    out = []; FULL, SHADE = "enamel#ffffff", "enamel#e6e6e6"
    def wall(s):
        got = []
        for a, b in SPANS:
            cuts = [a]+[c for c in (-9.6, -6.02, 6.02, 9.6) if a < c < b]+[b]
            for p, q in zip(cuts, cuts[1:]):
                bogie = min(abs(abs((p+q)/2)-b_) for b_ in BOGIES) < .4
                got += [box((q-p-.012, .44, .03), ((p+q)/2, .885, -.015), FULL, bevel=.008, segments=1)]
                if bogie:
                    m = (p+q)/2; outline = [(p+.006, .13), (m-1.22, .13), (m-1.20, .33), (m-1.08, .45), (m+1.08, .45), (m+1.20, .33), (m+1.22, .13), (q-.006, .13), (q-.006, .655), (p+.006, .655)]
                    got += [slab(outline, .03, SHADE, bevel=.006, segments=1, plane="xy").move(0, 0, -.015)]
                else: got += [box((q-p-.012, .525, .03), ((p+q)/2, .3925, -.015), SHADE, bevel=.008, segments=1)]
                got += fine([box((.07, .018, .008), ((p+q)/2+k*(q-p)*.36, .60, .002), "enamel#9a9a9a", bevel=.003, segments=1) for k in (-1, 1)])
        return got
    out += sides(wall)
    low = [.13, .34, .655]; high = [.665, .90, 1.14]
    out += both(ends([patch(low, ROUND, SHADE), patch(high, ROUND, FULL)]), ends([patch([.13, .655], FEW, SHADE), patch([.655, 1.14], FEW, FULL)]))
    for x, z, way in seats():
        for k in (-.225, .225):
            soft = [cushion((.405, .055, .37), (k, FLOOR+.42, .01), "felt#d2d2d2", puff=.012, round_=.024, cuts=2, dish=.010), cushion((.385, .50, .05), (k, FLOOR+.745, -.165), "felt#d2d2d2", puff=.0, round_=.022, cuts=2).turn(-11, X, (0, FLOOR+.745, -.165)), box((.24, .10, .055), (k, FLOOR+.965, -.205), "felt#a4a4a4", bevel=.02, segments=1).turn(-11, X, (0, FLOOR+.965, -.205))]
            out += fine(moved(soft, x, 0, z, 0 if way > 0 else 180))
        out += coarse(moved([box((.82, .03, .37), (0, FLOOR+.44, .01), "felt#d2d2d2", bevel=0), box((.82, .56, .02), (0, FLOOR+.74, -.175), "felt#d2d2d2", bevel=0)], x, 0, z, 0 if way > 0 else 180))
    return out

@prop
@lying
def tram_skin(): return section(_painted(), False), {"around": tram_shape(), "reach": 1.4}

@prop
@lying
def tram_skin_end(): return section(_painted(), True), {"around": tram_shape(), "reach": 1.4}

def _panes():
    """All its panes but the doors'. Only the blue of their colour counts, by which each stands a little out of true (glazing.gdshader)."""
    out = []; n = [0]
    def mat(): n[0] += 37; return "glass#0000%02x" % (60+n[0] % 190)
    def wall(s):
        got = []
        for a, b in SPANS:
            for p, q in windows(a, b):
                m = mat(); got += [_part([[(p-.01, 1.21, -.03), (q+.01, 1.21, -.03), (q+.01, 2.43, -.03), (p-.01, 2.43, -.03)]], m)]+fine([_part([[(q+.01, 1.21, -.034), (p-.01, 1.21, -.034), (p-.01, 2.43, -.034), (q+.01, 2.43, -.034)]], m)])
        return got
    out += sides(wall)
    m = mat(); out += both(ends([patch(SCREEN, WIDE, m), patch(SCREEN, WIDE, m, -.006, True)]+[patch(SCREEN, [k*a for a in (62, 72, 82)], mat()) for k in (-1, 1)]), ends([patch(SCREEN, [-54, -26, 26, 54], m)]+[patch([SCREEN[0], SCREEN[-1]], [k*62, k*82], mat()) for k in (-1, 1)]))
    # The cab's own.
    for e in (-1, 1): z = e*12.80; m = mat(); out += fine([_part([[(-1.05, .85, z), (1.05, .85, z), (1.05, 2.44, z), (-1.05, 2.44, z)][::k]], m) for k in (-1, 1)])
    return out

@prop
def tram_glass(): return section(_panes(), False)
@prop
def tram_glass_end(): return section(_panes(), True)

LEAF_HOLE = (-LEAF/2+.075, LEAF/2-.075, .66, 2.42)
@prop
def tram_leaf():
    """One leaf of a door, its middle at 0 and its face along +x either way."""
    out = []; a, b = -LEAF/2+.004, LEAF/2-.004
    for k in (1, -1):
        for part in (both(sheet(rect(a, b, .17, 2.60), [hole(*LEAF_HOLE, .07)], BLACK, .018, .018), sheet(rect(a, b, .17, 2.60), [rect(*LEAF_HOLE)], BLACK, .018, 0))): out += [part.turn(90*k)]
        for part in [box((b-a-.05, .42, .012), (0, .40, .018), "enamel#ffffff", bevel=.005, segments=2)]+fine([box((.022, .5, .02), (LEAF/2-.05, 1.35, .024), STEEL, bevel=.006, segments=1), box((b-a-.10, .03, .006), (0, .575, .026), "steel#aeb4b7", bevel=0)] if k < 0 else [box((b-a-.10, .012, .004), (0, .585, .025), "enamel#e2dccb", bevel=0)]): out += [part.turn(90*k)]
    out += fine([box((.044, 2.42, .012), (0, 1.385, z), "felt#1a1c1e", bevel=.003, segments=1) for z in (a, b)])
    return out

@prop
def tram_leaf_glass():
    x0, x1, y0, y1 = LEAF_HOLE; return [_part([[(0, y0-.01, -x0+.01), (0, y0-.01, -x1-.01), (0, y1+.01, -x1-.01), (0, y1+.01, -x0+.01)][::k]], "glass#000096") for k in (1, -1)]

# ---- a tram's stop

@prop
@lying
def stop_shelter():
    """A platform and what stands on it, in its own metres: x across it from its edge at the track, z along it, its top at 0
    (Trams.STAND). TramView hangs the names and the board in the line's colour."""
    WIDE, HALF = 2.4, 15.; out = []; dark, wood = "enamel#2b2f33", "boards#b48f66"
    # Flags between granite kerbs, and ribs along the edge that a stick or a sole feels.
    out += [box((WIDE-.02, .6, 2*HALF), (WIDE/2, -.31, 0), "concrete#8f8b83", bevel=0)]
    cuts = [-HALF+.3+(2*HALF-.6)*i/12 for i in range(13)]; flags = lambda a, b: [(.32, 0, a), (.32, 0, b), (WIDE-.16, 0, b), (WIDE-.16, 0, a)]
    out += both([_part([flags(a, b) for a, b in zip(cuts, cuts[1:])], "ashlar#b9b2a4")], [_part([flags(cuts[0], cuts[-1])], "ashlar#b9b2a4")])
    kerb = lambda x, w, z, l: box((w, .22, l), (x, -.106, z), "granite#aaa69e", bevel=.014, segments=1)
    n = 16; long = 2*HALF/n; caps = [kerb(1.28, 1.93, s*(HALF-.15), .30) for s in (-1, 1)]
    out += caps+both([kerb(x, w, -HALF+long*(i+.5), long-.006) for i in range(n) for x, w in ((.16, .31), (WIDE-.08, .155))], [kerb(.16, .32, 0, 2*HALF), kerb(WIDE-.08, .16, 0, 2*HALF)])
    out += [box((.40, .012, 2*HALF-.6), (.54, .002, 0), "render#c4a04a", bevel=0)]+fine([box((.034, .010, 2*HALF-.64), (.39+.075*i, .011, 0), "render#d2ae56", bevel=.004, segments=1) for i in range(5)])
    # Four posts, each carrying a tapered arm; a soffit of boards between; grass on top, held in by a steel rim.
    for z in (-4.6, -1.55, 1.55, 4.6):
        out += [slab([(2.08, 0), (2.21, 0), (2.21, 2.66), (2.10, 2.60)], .10, dark, bevel=.008, segments=1, plane="xy").move(z=z), slab([(2.56, 2.70), (.56, 2.70), (.56, 2.665), (2.12, 2.55), (2.56, 2.63)], .09, dark, bevel=.006, segments=1, plane="xy").move(z=z)]
        out += fine([box((.24, .016, .22), (2.145, .010, z), "steel#8b9093", bevel=.004, segments=1)]+[cyl((2.145+a*.085, .016, z+b*.075), (2.145+a*.085, .034, z+b*.075), .012, "steel#8b9093", sides=6, bevel=0) for a in (-1, 1) for b in (-1, 1)])
    out += both([box((.124, .018, 10.72), (.62+.139*i, 2.712, 0), wood, bevel=.004, segments=1) for i in range(14)]+[_part([[(.53, 2.724, -5.36), (2.57, 2.724, -5.36), (2.57, 2.724, 5.36), (.53, 2.724, 5.36)]], "enamel#1a1c1e")], [_part([[(.53, 2.703, -5.36), (2.57, 2.703, -5.36), (2.57, 2.703, 5.36), (.53, 2.703, 5.36)]], wood)])
    out += [box((.035, .17, 10.8), (x, 2.785, 0), dark, bevel=.005, segments=1) for x in (.5185, 2.5815)]+[box((2.03, .17, .035), (1.55, 2.785, z), dark, bevel=.005, segments=1) for z in (-5.3825, 5.3825)]
    out += [_part([[(.53, 2.845, 5.37), (2.57, 2.845, 5.37), (2.57, 2.845, -5.37), (.53, 2.845, -5.37)]], "leaves#7d8a4c")]
    r = random.Random(3); out += fine([blob((r.uniform(.6, 2.5), 2.86, r.uniform(-5.2, 5.2)), r.uniform(.07, .13), r.choice(["leaves#7d8a4c", "leaves#97984f", "leaves#8a6a4c"]), .5) for i in range(12)])
    # A strip of light let into the boards.
    out += [box((.10, .022, 10.2), (.96, 2.700, 0), "lamp#ffd9a0", bevel=0)]+fine([box((.012, .026, 10.24), (.96+k*.056, 2.700, 0), "steel#8b9093", bevel=0) for k in (-1, 1)])
    # The frame of the glass behind it (stop_glass), its clamps, and an end that keeps the wind off.
    for a, b in ((-4.55, -1.60), (-1.50, 1.50), (1.60, 4.55)): out += [box((.045, .04, b-a), (2.14, y, (a+b)/2), dark, bevel=0) for y in (.14, 2.36)]+fine([box((.035, 2.2, .018), (2.14, 1.25, (a+b)/2), "steel#8b9093", bevel=0)])
    for z in (-4.6, 4.6): out += [box((.66, .04, .045), (1.76, y, z), dark, bevel=0) for y in (.14, 1.98)]+[box((.045, 1.88, .045), (1.43, 1.06, z), dark, bevel=.006, segments=1), box((.05, .14, .05), (1.43, .06, z), dark, bevel=0)]
    # A seat of slats on brackets with arms between places, a rail to lean on, a bin.
    slats = [box((.085, .032, 4.6), (1.715+.098*i, .44, 0), "boards#a07a52", bevel=.008, segments=1) for i in range(4)]+[box((.028, .085, 4.6), (2.07+.012*i, .66+.115*i, 0), "boards#a07a52", bevel=.008, segments=1) for i in range(2)]
    out += both(slats, [box((.38, .04, 4.6), (1.86, .435, 0), "boards#a07a52", bevel=0), box((.03, .20, 4.6), (2.08, .72, 0), "boards#a07a52", bevel=0)])
    for z in (-2.0, -.68, .68, 2.0): out += [slab([(1.72, .415), (1.72, .385), (1.84, .34), (1.86, 0), (1.94, 0), (1.94, .34), (2.06, .40), (2.11, .82), (2.085, .82), (2.03, .425)][::-1], .045, dark, bevel=.006, segments=1, plane="xy").move(z=z)]
    out += fine([tube(bend([(1.74, .44, z), (1.74, .64, z), (2.05, .64, z)], .05, 3), .013, "steel#8b9093", 6) for z in (-1.34, 0, 1.34)])
    out += [box((.13, .05, 1.36), (1.93, .82, 3.62), "boards#a07a52", bevel=.012, segments=1).turn(-14, Z, (1.93, .82, 3.62))]+fine([box((.22, .035, .035), (2.04, .80, z), dark, bevel=0) for z in (3.15, 4.09)])
    out += bin_(1.90, 0, -3.55)
    # The post of its name, with the works that hold the board, and a help point.
    out += [cyl((2.09, 0, 8.41), (2.09, 3.22, 8.41), .05, dark, sides=14, bevel=.01), box((.16, .035, 1.06), (2.09, 3.018, 8.41), dark, bevel=0), box((.16, .035, 1.06), (2.09, 2.232, 8.41), dark, bevel=0)]
    out += fine([box((.12, .34, .20), (2.03, 1.28, 8.41), "enamel#3d4448", bevel=.02, segments=2), cyl((1.970, 1.33, 8.41), (1.958, 1.33, 8.41), .032, "steel#b4b9bc", sides=14), box((.004, .05, .09), (1.968, 1.21, 8.41), "enamel#16181a", bevel=0), cyl((2.09, 0, 8.41), (2.09, .02, 8.41), .10, "steel#8b9093", sides=14)])
    return out, {"reach": 1.8}

def bin_(x, y, z, mat="enamel#3b4447"):
    """A round bin with a hood over its mouth."""
    out = both([lathe([(0, .02), (.19, .02), (.20, .05), (.20, .72), (.185, .74), (.17, .74), (.165, .60), (0, .60)], mat, 18), lathe([(.20, .90), (.205, .92), (.17, .965), (0, .985)], mat, 18), lathe([(.17, .88), (.20, .90)], mat, 18)]+[box((.03, .18, .012), (.186*math.cos(a), .81, .186*math.sin(a)), mat, bevel=0).turn(-math.degrees(a), Y, (.186*math.cos(a), .81, .186*math.sin(a))) for a in (.5, 2.1, 3.7, 5.3)]+[lathe([(.203, .66), (.207, .67), (.207, .695), (.203, .705)], "steel#b4b9bc", 18)], [_cyl_plain((0, 0, 0), (0, .97, 0), .20, mat, 8)])
    return moved(out, x, y, z)

@prop
def stop_glass():
    out = []; n = 0
    for a, b in ((-4.55, -1.60), (-1.50, 1.50), (1.60, 4.55)):
        for p, q in ((a, (a+b)/2-.012), ((a+b)/2+.012, b)): n += 41; out += [_part([[(2.14+k*.004, .16, p), (2.14+k*.004, .16, q), (2.14+k*.004, 2.34, q), (2.14+k*.004, 2.34, p)][::-k]], "glass#0000%02x" % (50+n % 200)) for k in (1, -1)]
    for z in (-4.6, 4.6): out += [_part([[(1.45, .16, z+k*.004), (2.09, .16, z+k*.004), (2.09, 1.96, z+k*.004), (1.45, 1.96, z+k*.004)][::k]], "glass#000070") for k in (1, -1)]
    return out

# ---- the power station, in the metres of TownWorks._power

CONC, CAST, GALV, DEEP_, MIST, PALE_, HOOD = "concrete#bdb7aa", "concrete#8f8a80", "enamel#a9adab", "@PANEL#6b706c", "@PANEL#b4b8b0", "enamel#dcdad2", "enamel#5d676b"
MIDDLE = "@PANEL#959b94"

def bx(x0, x1, y0, y1, z0, z1, mat, bevel=0): return box((x1-x0, y1-y0, z1-z0), ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), mat, bevel=bevel, segments=1)

def sticks(lines, r, mat, sides=3):
    """Bars from point to point, open at their ends, as one part: for lattices, wires and rails."""
    faces = []
    for a, b in lines:
        a, b = Vector(a), Vector(b); d = (b-a).normalized(); u = (X if abs(d.x) < .7 else Y).cross(d).normalized(); v = d.cross(u)
        k = [u*r*math.cos(2*math.pi*i/sides)+v*r*math.sin(2*math.pi*i/sides) for i in range(sides)]
        faces += [[tuple(a+k[i]), tuple(a+k[(i+1) % sides]), tuple(b+k[(i+1) % sides]), tuple(b+k[i])] for i in range(sides)]
    return _part(faces, mat, None, 80.)

def ground(x0, x1, z0, z1, y, mat): return _part([[(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)]], mat)

def clad(x0, x1, y0, y1, z0, z1, mat):
    """Four walls of ribbed sheet."""
    return _part([[(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], [(x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)], [(x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1)], [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)]], mat)

def shed(x0, x1, y1, z0, z1, mat, foot=1.2, cap=PALE_, top="felt#9b978d"):
    """A flat-roofed shed: a kerb of concrete, sheeting, corner angles, a coping and gutter outlets."""
    e = .07; out = [clad(x0, x1, 0, y1, z0, z1, mat), ground(x0, x1, z0, z1, y1-.05, top)]
    out += [bx(x0-e, x1+e, -.6, foot, z1-.02, z1+e, CAST), bx(x0-e, x1+e, -.6, foot, z0-e, z0+.02, CAST), bx(x0-e, x0+.02, -.6, foot, z0, z1, CAST), bx(x1-.02, x1+e, -.6, foot, z0, z1, CAST)]
    out += [bx(x0-.12, x1+.12, y1-.32, y1+.18, z1-.10, z1+.12, cap), bx(x0-.12, x1+.12, y1-.32, y1+.18, z0-.12, z0+.10, cap), bx(x0-.12, x0+.10, y1-.32, y1+.18, z0, z1, cap), bx(x1-.10, x1+.12, y1-.32, y1+.18, z0, z1, cap)]
    out += fine([bx(x-.14, x+.14, foot, y1-.3, z-.14, z+.14, cap) for x in (x0+.05, x1-.05) for z in (z0+.05, z1-.05)])
    return out

def slats(w, y0, y1, n, mat, dark="enamel#22272a"):
    """A bank of louvres on a wall at z = 0, round x = 0."""
    h = (y1-y0)/n; out = [_part([[(-w/2, y0, .03), (w/2, y0, .03), (w/2, y1, .03), (-w/2, y1, .03)]], dark)]
    out += fine(_part([f for i in range(n) for f in ([(-w/2, y0+h*i, .16), (w/2, y0+h*i, .16), (w/2, y0+h*(i+.72), .04), (-w/2, y0+h*(i+.72), .04)],)], mat))
    out += coarse(_part([[(-w/2, y0+h*i, .05), (w/2, y0+h*i, .05), (w/2, y0+h*(i+.6), .05), (-w/2, y0+h*(i+.6), .05)] for i in range(0, n, 2)], mat))
    return out+fine([bx(-w/2-.12, w/2+.12, y, y+.12, 0, .20, mat) for y in (y0-.12, y1)]+[bx(x-.06, x+.06, y0, y1, 0, .20, mat) for x in (-w/2-.06, w/2+.06)])

def roller(w, h, mat="enamel#7c878b", frame_=PALE_, n=None):
    """A roller door in its frame on a wall at z = 0, a bollard either side and a lamp over it."""
    n = n or int(h/.32); d = h/n; f = []
    for i in range(n): a, b, c = d*i, d*(i+.5), d*(i+1); f += [[(-w/2, a, .05), (w/2, a, .05), (w/2, b, .11), (-w/2, b, .11)], [(-w/2, b, .11), (w/2, b, .11), (w/2, c, .05), (-w/2, c, .05)]]
    out = both(_part(f, mat, None, 10.), _part([[(-w/2, 0, .08), (w/2, 0, .08), (w/2, h, .08), (-w/2, h, .08)]], mat))
    out += [bx(s*(w/2+.15)-.15, s*(w/2+.15)+.15, 0, h, 0, .20, frame_) for s in (-1, 1)]+[bx(-w/2-.3, w/2+.3, h, h+.5, 0, .28, frame_), bx(-w/2, w/2, 0, .14, .06, .14, "enamel#c79a2a")]
    return out+fine([bx(-.45, .45, h+.95, h+1.05, 0, .55, HOOD), bx(-.38, .38, h+.93, h+.95, .16, .52, "lamp")])

def way_in(mat="enamel#4d6a73"):
    """A door for people, and its lamp."""
    return [bx(-.62, .62, 0, 2.3, 0, .06, PALE_), bx(-.52, .52, .02, 2.2, .05, .09, mat)]+fine([bx(-.20, .20, 1.35, 1.95, .09, .10, "glass"), bx(.32, .44, 1.0, 1.05, .09, .16, "steel#b4b9bc"), bx(-.75, .75, 2.55, 2.62, 0, .8, HOOD), bx(-.2, .2, 2.52, 2.55, .2, .5, "lamp")])

def unit(x, y, z, w=3.2, d=2.2, h=1.7):
    """What a roof carries: a fan unit on its curb."""
    out = [bx(x-w/2, x+w/2, y+.25, y+h, z-d/2, z+d/2, GALV), bx(x-w/2+.15, x+w/2-.15, y-.1, y+.25, z-d/2+.15, z+d/2-.15, CAST)]
    for k in (-1, 1): out += fine([lathe([(.62, 0), (.62, .16), (.5, .05), (0, .05)], "enamel#33393c", 8).move(x+k*w*.24, y+h, z)])
    return out+fine([_part([[(x-w/2+.1, y+.4+.16*i, z+d/2+.05), (x+w/2-.1, y+.4+.16*i, z+d/2+.05), (x+w/2-.1, y+.52+.16*i, z+d/2+.01), (x-w/2+.1, y+.52+.16*i, z+d/2+.01)] for i in range(7)], HOOD)])

def around(r, y, n, x, z): return [(x+r*math.cos(2*math.pi*i/n), y, z+r*math.sin(2*math.pi*i/n)) for i in range(n)]
def loop_(ps): return list(zip(ps, ps[1:]+ps[:1]))
def guard(ps, h=1.1, closed=True):
    """A rail of tubes over the points of a walkway's edge."""
    up = lambda k: [(x, y+k, z) for x, y, z in ps]; pairs = loop_ if closed else lambda q: list(zip(q, q[1:]))
    return [sticks([(p, q) for p, q in zip(ps, up(h))]+pairs(up(h))+pairs(up(h*.55)), .035, GALV)]
def ladder(x, y0, y1, z, out_, wide=.5):
    """Rungs and hoops on a wall that looks along `out_`."""
    o = Vector(out_); s = Vector((-o.z, 0, o.x))*wide/2; c = Vector((x, 0, z))+o*.25; hoop = lambda y: [c+Y*y+s*math.cos(a)*1.4+o*math.sin(a)*.75 for a in [math.pi*k/4 for k in range(5)]]
    rungs = [(c-s+Y*(y0+.9*i), c+s+Y*(y0+.9*i)) for i in range(int((y1-y0)/.9))]; hoops = [q for i in range(int((y1-y0-2.4)/4.8)) for h in [hoop(y0+2.4+4.8*i)] for q in zip(h, h[1:])]
    return [sticks([(c+k*s+Y*y0, c+k*s+Y*(y1+1.)) for k in (-1, 1)], .035, GALV)]+fine([sticks(rungs, .018, GALV), sticks(hoops, .022, GALV)])

def reactor(x, z=-250., r=23.):
    """The containment: a wall drawn together by the cables in its buttresses, a dome with ribs, a walk round its foot, a lock for people."""
    out = []; dome = lambda n: [(r*math.cos(math.pi/2*i/n), 44+15*math.sin(math.pi/2*i/n)) for i in range(1, n)]+[(0, 59)]
    out += both([lathe([(r, -1), (r, 44)], CONC, 48), lathe([(r, 44)]+dome(8), "concrete#cbc6ba", 48)], [lathe([(r, -1), (r, 44)], CONC, 24), lathe([(r, 44)]+dome(5), "concrete#cbc6ba", 24)])
    out += both(lathe([(r-.1, 42.6), (r+.75, 43.3), (r+.75, 45.2), (r-1.0, 45.2)], CAST, 48), lathe([(r-.1, 42.6), (r+.75, 43.3), (r+.75, 45.2), (r-1.0, 45.2)], CAST, 24))
    for k in range(6):
        a = 60*k+30; out += [bx(r-.6, r+.62, -1, 43, -1.9, 1.9, "concrete#b2ac9f").turn(a)]+fine([bx(r+.6, r+.70, y, y+1.1, -.9, .9, CAST).turn(a) for y in (10, 23, 36)])
    out += fine([lathe([(r-.02, y), (r+.07, y+.05), (r+.07, y+.30), (r-.02, y+.35)], "concrete#a8a295", 40) for y in (9, 20, 31)])
    # Ribs up to the crown, a plate there with its vent and what takes the lightning.
    rib = lambda n: [(( r*math.cos(t)+.10), 44+15*math.sin(t)+.10, 0) for t in [math.pi/2*(.02+.90*i/n) for i in range(n+1)]]
    out += both([sweep(rib(5), [(-.32, -.16), (.32, -.16), (.32, .16), (-.32, .16)], "concrete#b2ac9f").turn(22.5*k) for k in range(16)], [sweep(rib(3), [(-.32, -.16), (.32, -.16), (.32, .16), (-.32, .16)], "concrete#b2ac9f").turn(45*k) for k in range(8)])
    out += [lathe([(3.2, 58.4), (3.2, 59.3), (2.9, 59.5), (0, 59.5)], CAST, 20), lathe([(1.1, 59.4), (1.1, 60.6), (1.5, 60.8), (1.5, 61.1), (0, 61.5)], GALV, 14)]
    out += [sticks([((2.4*math.cos(a), 59.4, 2.4*math.sin(a)), (2.4*math.cos(a), 63.4, 2.4*math.sin(a))) for a in (0, 2.09, 4.19)], .05, GALV)]+fine(guard(around(3.0, 59.4, 10, 0, 0)), guard(around(r+.62, 45.2, 26, 0, 0)))
    out += ladder(r*.866, 2.4, 44, r*.5, (.866, 0, .5))
    # The lock, and the wide hatch that the great pieces go in by.
    out += [cyl((-9, 2.4, r-3.2), (-9, 2.4, r+.9), 1.8, PALE_, sides=20, bevel=0), cyl((-9, 2.4, r+.86), (-9, 2.4, r+.98), 1.35, "enamel#c79a2a", sides=20, bevel=0), bx(-10.4, -7.6, 0, .9, r-3, r+2.2, CAST)]
    out += [cyl((6, 6.4, r-3.6), (6, 6.4, r+.8), 4.2, "concrete#a8a295", sides=28, bevel=0), cyl((6, 6.4, r+.7), (6, 6.4, r+1.1), 3.7, HOOD, sides=28, bevel=0)]+fine([lathe([(0, 0), (.16, 0), (.16, .2), (0, .22)], GALV, 6).turn(90, X).move(6+3.95*math.cos(a), 6.4+3.95*math.sin(a), r+.8) for a in [2*math.pi*k/12 for k in range(12)]])
    # Steam to the hall, in lagged pipes.
    for k in (-6., -2.6, 2.6, 6.): out += both(tube(bend([(k, 31, r-2.6), (k, 31, r+4.2), (k, 27.5, r+4.2), (k, 27.5, r+13.4)], 1.5, 4), .72, "steel#b9bcba", 9), tube([(k, 31, r-2.6), (k, 31, r+4.2), (k, 27.5, r+4.2), (k, 27.5, r+13.4)], .72, "steel#b9bcba", 5))
    moved(out, x, 0, z)
    # What stands against it: fuel, safeguards and controls, each in its own sheeting.
    for x0, x1, y1, z0, z1, m in ((x-46, x-22, 26, -262, -228, MIDDLE), (x+22, x+46, 20, -262, -228, MIDDLE), (x-20, x+20, 18, -302, -272, DEEP_)):
        out += shed(x0, x1, y1, z0, z1, m); c = (x0+x1)/2
        for dx in (-6, 0, 6): out += moved(slats(4.2, y1-6, y1-2.4, 9, HOOD), c+dx, 0, z1)
        out += moved(roller(4.4, 5), c-4, 0, z1)+moved(way_in(), c+3, 0, z1)+moved(roller(4.4, 5), c+4, 0, z0, 180)
        out += unit(c-5, y1, (z0+z1)/2-6)+unit(c+4, y1, (z0+z1)/2+5, 4.4, 2.6)+fine(unit(c+5, y1, (z0+z1)/2-7, 2.4))
    # The stack, with rings to climb to and its bands of red.
    sx, sz = x-34, -232
    out += moved(both(lathe([(1.5, 25), (1.2, 77), (.95, 77), (.95, 75)], PALE_, 18), lathe([(1.5, 25), (1.2, 77), (0, 77)], PALE_, 9)), sx, 0, sz)
    for y in (62, 69.5): q = 1.5-.3*(y-25)/52+.015; out += [lathe([(q, y), (q-.02, y+3.6)], "enamel#a63a28", 18).move(sx, 0, sz)]
    for y in (42, 60, 74): out += [lathe([(1.2, y-.12), (2.4, y-.12), (2.4, y), (1.2, y)], GALV, 14).move(sx, 0, sz)]+(fine(guard(around(2.35, y, 10, sx, sz))) if y != 60 else [])
    out += ladder(sx, 27, 74, sz+1.40, (0, 0, 1))+[box((.5, .5, .5), (sx, 77.4, sz), "beacon", bevel=0), lathe([(2.6, 25.9), (2.6, 26.6), (1.7, 28.2)], CAST, 14).move(sx, 0, sz)]
    return out

def turbine_hall():
    x0, x1, z0, z1, top = -130., 130., -214., -170., 34.; out = []
    rows = [(0, 7, DEEP_), (9.2, 21.5, MIDDLE), (21.5, top, MIST)]
    out += [clad(x0, x1, a, b, z0, z1, m) for a, b, m in rows]+[bx(x0-.12, x1+.12, 7, 9.2, z0-.12, z1+.12, PALE_), bx(x0-.08, x1+.08, 21.35, 21.65, z0-.08, z1+.08, PALE_)]
    zc = (z0+z1)/2; up = 5.
    for x, s in ((x0, -1), (x1, 1)): out += [_part([[(x, top, z0), (x, top, z1), (x, top+up, zc)][::s*-1]], MIST)]
    # The roof: long sheets with raised seams, a ridge that breathes, gutters.
    for s in (-1, 1):
        zz = zc+s*22.6; out += [_part([[(x0-.3, top-.14, zz), (x1+.3, top-.14, zz), (x1+.3, top+up, zc), (x0-.3, top+up, zc)][::s]], "enamel#a4a8a5")]
        out += fine([sticks([((x0+5.*i, top-.10, zz), (x0+5.*i, top+up+.04, zc)) for i in range(53)], .06, "enamel#939895")])
        out += [bx(x0-.3, x1+.3, top-.55, top-.05, min(zz, zz+s*.4), max(zz, zz+s*.4), PALE_)]
        out += fine([sticks([((x0+10.5+20*i, .3, zc+s*22.42), (x0+10.5+20*i, top-.4, zc+s*22.42)) for i in range(13)], .13, PALE_, 6)])
    for i in range(12):
        x = -121+22*i; out += [bx(x-8, x+8, top+up-.6, top+up+1.1, zc-1.5, zc+1.5, GALV)]+fine([bx(x-8.3, x+8.3, top+up+1.1, top+up+1.35, zc-2.1, zc+2.1, PALE_)])
    # Both long sides, bay by bay: a column, glass low down, louvres high up.
    big = (-75., 55.); small = (-95., -25., 35., 105.)
    for s in (1, -1):
        side = []
        side += [bx(x0-.1, x1+.1, -.6, 1.3, 0, .10, CAST)]+fine([bx(-130+10*i-.22, -130+10*i+.22, 0, top-.5, 0, .30, HOOD) for i in range(27)])+coarse([bx(-130+20*i-.22, -130+20*i+.22, 0, top-.5, 0, .30, HOOD) for i in range(14)])
        for i in range(26):
            c = -125.+10*i
            if i % 2: side += moved(slats(8.4, 25.5, 31, 12 if s > 0 else 6, GALV), c)
            side += [_part([[(c-4.3, 14, .04), (c+4.3, 14, .04), (c+4.3, 18.6, .04), (c-4.3, 18.6, .04)]], "glass")]+fine([bx(c-4.4, c+4.4, y, y+.14, 0, .14, PALE_) for y in (13.9, 18.5)])
            if s > 0: side += fine([sticks([((c-4.3+8.6*k/5, 14, .09), (c-4.3+8.6*k/5, 18.6, .09)) for k in range(6)]+[((c-4.3, 16.3, .09), (c+4.3, 16.3, .09))], .05, PALE_, 4)])
        if s > 0:
            for c in big: side += moved(roller(8.6, 11., "enamel#5f7a83"), c)
            for c in small: side += moved(way_in(), c)
            side += [sign("Power Station", 2., 26., 9.9, 12.1, .06, "enamel#2f4a54")]
        out += moved(side, 0, 0, z1 if s > 0 else z0, 0 if s > 0 else 180)
    for s in (-1, 1): out += moved(roller(12., 14., "enamel#5f7a83")+sum([moved(slats(6.4, 25.5, 31, 12, GALV), c) for c in (-12, 0, 12)], [])+[bx(-22.1, 22.1, -.6, 1.3, 0, .10, CAST)], s*130, 0, zc, 90*s)
    # Vents of steam relief along the foot of the roof.
    out += [cyl((x, top+1.2, zc+12), (x, top+4.6, zc+12), .55, "steel#b9bcba", sides=12) for x in (-88, -80, -64, -56, 56, 64, 80, 88)]
    return out

def insulator(a, b, r, n, mat="enamel#7a4a38", sides=6):
    """Sheds of porcelain on a rod from a to b."""
    a, b = Vector(a), Vector(b); d = b-a; l = d.length; prof = [(.05, 0)]
    for i in range(n): y = l*(i+.2)/n; prof += [(r, y), (r*.45, y+l*.35/n)]
    p = lathe(prof+[(.05, l)], mat, sides); q = lathe([(r*.7, l*.05), (r*.7, l*.95)], mat, 4)
    m = Y.rotation_difference(d.normalized()).to_matrix(); out = both([p], [q])
    for w in out: bmesh.ops.rotate(w.bm, verts=w.bm.verts, cent=(0, 0, 0), matrix=m); w.move(*a)
    return out

def transformer(x):
    """A tank on a bund, fins for its oil to cool in, a drum over it that the oil swells into, and three bushings."""
    out = [bx(0, 12, -1, .5, -8, 0, CAST), bx(3., 9., .5, 5.0, -5.8, -2.2, HOOD), bx(2.8, 9.2, 4.7, 5.0, -6.0, -2.0, "enamel#6e787b")]
    out += fine([bx(3.+.75*i-.06, 3.+.75*i+.06, .7, 4.7, -2.25, -2.0, "enamel#6e787b") for i in range(9)])
    for z in (-7.2, -1.2):
        out += fine([bx(2.6+.46*i, 2.6+.46*i+.09, 1.1, 4.5, z-.62, z+.62, "enamel#6e787b") for i in range(15)])+coarse(bx(2.6, 9.2, 1.1, 4.5, z-.6, z+.6, "enamel#6e787b"))
        out += [bx(2.5, 9.3, 4.35, 4.6, z-.16, z+.16, HOOD), bx(2.5, 9.3, 1.0, 1.25, z-.16, z+.16, HOOD)]+fine([lathe([(.50, 0), (.50, .10), (.42, .10), (.42, .02), (0, .02)], "enamel#33393c", 12).turn(90 if z > -4 else -90, X).move(c, 2.3, z+(.64 if z > -4 else -.64)) for c in (4., 6., 8.)])
    out += [cyl((9.6, 6.1, -5.6), (9.6, 6.1, -2.4), .62, HOOD, sides=14, bevel=0), bx(9.4, 9.8, 4.9, 5.6, -5.2, -4.9, HOOD), bx(9.4, 9.8, 4.9, 5.6, -3.1, -2.8, HOOD), bx(9.9, 11.4, .5, 2.4, -5.2, -3.4, GALV)]
    for k in (3.9, 5.7, 7.5): out += insulator((k, 5., -4.), (k, 7.5, -4.), .26, 6, sides=8)+fine([lathe([(.10, 0), (.10, .3), (0, .32)], "steel#b4b9bc", 8).move(k, 7.5, -4.)])
    out += [bx(-.02, 12.02, .5, .62, -.12, .02, "enamel#c79a2a"), bx(-.02, 12.02, .5, .62, -8.02, -7.88, "enamel#c79a2a")]
    return moved(out, x, 0, -158)

def lattice(a, b, w, n, r, mat=GALV, taper=1.):
    """A square mast of angles from a to b, laced."""
    a, b = Vector(a), Vector(b); d = b-a; u = (Z if abs(d.normalized().y) > .7 else Y); v = d.normalized().cross(u).normalized(); u = v.cross(d.normalized())
    at = lambda t, i: a+d*t+(u*(1 if i in (0, 1) else -1)+v*(1 if i in (0, 3) else -1))*w/2*(1+(taper-1)*t)
    lace = [(at(j/n, i), at((j+1)/n, (i+1) % 4)) if j % 2 else (at(j/n, (i+1) % 4), at((j+1)/n, i)) for j in range(n) for i in range(4)]
    return slender([sticks([(at(0, i), at(1, i)) for i in range(4)], r, mat, 4)]+both(sticks(lace, r*.6, mat), sticks([(at(j/4, i), at((j+1)/4, (i+1) % 4)) for j in range(4) for i in (0, 2)], r*.6, mat)))

def switchyard():
    out = [ground(-128, 108, -156, -123, -.023, "@GRAVEL#a09a8e")]
    for i in range(4): out += transformer(-116+66*i)
    xs = [-121.65+44*i for i in range(6)]; back, front = -149.65, -127.65
    for z in (back, front):
        for i, x in enumerate(xs):
            out += lattice((x, 0, z), (x, 14.2, z), .72, 9, .055)+[bx(x-.5, x+.5, -.6, .35, z-.5, z+.5, CAST), sticks([((x, 14.8, z), (x, 17.2, z))], .05, GALV)]
            if i < 5: out += lattice((x, 14.5, z), (x+44, 14.5, z), .72, 13, .05)
    wire = "enamel#6c7275"
    for i in range(5):
        for k in (11., 22., 33.):
            x = xs[i]+k; m = -138.65
            # From beam to beam over what breaks and measures the current, and down to it.
            for z, s in ((back, 1), (front, -1)): out += insulator((x, 14.2, z+s*.3), (x, 13.5, z+s*2.6), .19, 6)
            sag = [(x, 13.5-1.1*math.sin(math.pi*t), back+2.6+(front-back-5.2)*t) for t in (0, .25, .5, .75, 1)]
            # Not in the light model, which throws the shadows: a wire's would break up into dashes.
            out += fine([sticks(list(zip(sag, sag[1:])), .035, wire), sticks([((x, 12.4, m), (x, 5.35, m))], .03, wire)])
            out += [bx(x-.28, x+.28, -.4, .30, m-.28, m+.28, CAST), sticks([((x+p, .3, m+q), (x+p*.6, 2.5, m+q*.6)) for p in (-.22, .22) for q in (-.22, .22)], .04, GALV), bx(x-.3, x+.3, 2.45, 2.75, m-.3, m+.3, HOOD)]+insulator((x, 2.75, m), (x, 5.2, m), .24, 6)+fine([bx(x-.35, x+.35, 5.2, 5.35, m-.10, m+.10, "steel#b4b9bc")])
    # Down to the transformers, and what the hall sends them.
    for i in range(4):
        for k in (3.9, 5.7, 7.5):
            x = -116+66*i+k; a, b = (x, 14.1, back-.4), (x, 7.85, -162.); mid = [(x, 14.1+(7.85-14.1)*t-1.2*math.sin(math.pi*t), a[2]+(b[2]-a[2])*t) for t in (0, .33, .66, 1)]
            out += fine([sticks(list(zip(mid, mid[1:])), .035, wire)])+[cyl((x, 5.6, -166), (x, 5.6, -170), .20, GALV, sides=8, bevel=0)]
    return out

def mesh_fence(a, b, rods, high=2.95, inner=False):
    """Posts, welded mesh between them, whose rods are flat strips, and arms that lean out with barbed wire."""
    a, b = Vector(a), Vector(b); d = b-a; l = d.length; n = max(1, round(l/3.)); u = d/l; o = Vector((u.z, 0, -u.x))*.32; dark = "enamel#4c5653"
    at = lambda t, y: a+d*t+Y*y; out = both(sticks([(at(i/n, -.2), at(i/n, high+.1)) for i in range(n+1)], .045, dark, 4), sticks([(at(i/n, 0), at(i/n, high+.1)) for i in range(0, n+1, 2)], .05, dark))
    strip = lambda ts, w: _part([f for t in ts for p, q, r, s in [(at(t, .08)-u*w, at(t, .08)+u*w, at(t, high-.05)+u*w, at(t, high-.05)-u*w)] for f in ([tuple(k) for k in (p, q, r, s)], [tuple(k-o*.01) for k in (s, r, q, p)])], dark, None, 5.)
    levels = [.10+(high-.15)*i/14 for i in range(15)]; out += [sticks([(at(0, y), at(1, y)) for y in (levels[0], levels[-1])], .025, dark)]
    m = round(l/rods); out += fine([strip([(i+.5)/m for i in range(m)], .0085 if rods < .3 else .014), sticks([(at(0, y), at(1, y)) for y in levels[1:-1]], .009, dark)])
    if rods < .3: m = round(l/1.2); out += coarse(strip([(i+.5)/m for i in range(m)], .016))
    if not inner: out += fine([sticks([(at(i/n, high+.05), at(i/n, high+.40)+o) for i in range(n+1)], .025, dark), sticks([(at(0, high+.05+.35*t)+o*t, at(1, high+.05+.35*t)+o*t) for t in (.4, .7, 1.)], .010, "enamel#8d9391")])
    return out

def lamp_(x, z, turn=0, high=7.):
    return moved([sticks([((0, 0, 0), (0, high, 0)), ((0, high-.05, 0), (0, high+.15, 1.3))], .07, HOOD, 6), lathe([(.16, 0), (.16, .5), (.08, .55)], HOOD, 8), bx(-.16, .16, high+.05, high+.17, .9, 1.7, HOOD), bx(-.12, .12, high+.03, high+.05, 1.0, 1.62, "lamp")], x, 0, z, turn)

def offices():
    """Three floors of desks over a glazed ground floor, in bands of pale concrete."""
    x0, x1, z0, z1 = -150., -96., -92., -74.; out = []
    for w, x, z, turn, front in ((54., -123., z1, 0, True), (54., -123., z0, 180, False), (18., x0, -83., -90, False), (18., x1, -83., 90, False)):
        wall = Wall("RIBBON", w, "office"); side = []; b = wall.bay; f = wall.floor
        rows = [wall.window(0, j)[2:] for j in range(3)]
        for lo, hi in ((3.7, rows[0][0]), (rows[0][1], rows[1][0]), (rows[1][1], 13.2)): side += [bx(-w/2, w/2, lo, hi, -.20, .0, "render#d9d3c5")]
        side += [bx(-w/2-.02, w/2+.02, 13.2, 15.5, -.25, .02, "render#d9d3c5"), bx(-w/2, w/2, -.6, .45, -.2, .02, CAST)]
        side += fine([bx(-w/2, w/2, y-.10, y, .0, .16, PALE_) for lo, y in rows[:2]]+[bx(-w/2+b*3*i-.02, -w/2+b*3*i+.02, 3.72, rows[0][0], .001, .006, CAST) for i in range(1, wall.bays//3)])
        for lo, hi in rows[:2]:
            side += [pane(rect(-w/2+b*i, -w/2+b*(i+1), lo, hi), wall, -.14) for i in range(wall.bays)]
            side += fine([sticks([((-w/2+b*i, lo, -.08), (-w/2+b*i, hi, -.08)) for i in range(wall.bays+1)], .045, "enamel#3b4448", 4), bx(-w/2, w/2, hi-.62, hi-.55, -.13, -.05, "enamel#3b4448")])
        low = Wall("own", w, "lobby", cell=(3.6 if w > 20 else 3.0, 3.25), foot=.45, on=(0, 1, 0, 1)); lb = low.bay
        for i in range(low.bays):
            side += [pane(rect(-w/2+lb*i, -w/2+lb*(i+1), .45, 3.7), low, -.55), bx(-w/2+lb*i-.18, -w/2+lb*i+.18, 0, 3.7, -.5, -.05, "render#d9d3c5")]+fine([sticks([((-w/2+lb*(i+.5), .45, -.5), (-w/2+lb*(i+.5), 3.7, -.5))], .04, "enamel#3b4448", 4)])
        side += [_part([[(-w/2, .44, -.55), (-w/2, .44, 0), (w/2, .44, 0), (w/2, .44, -.55)]], CAST), _part([[(-w/2, 3.71, 0), (-w/2, 3.71, -.55), (w/2, 3.71, -.55), (w/2, 3.71, 0)]], "render#d9d3c5")]
        if front: side += [bx(-2.4, 2.4, 3.2, 3.42, -.2, 2.6, HOOD), bx(-2.2, 2.2, 3.17, 3.2, 0, 2.4, "lamp"), bx(-1.5, 1.5, 0, 3.1, -.45, -.02, "enamel#3b4448"), sign("Reception", -1.9, 1.9, 3.47, 3.82, .03, "enamel#2f4a54")]+[bx(s*.72-.66, s*.72+.66, .05, 2.4, -.02, .0, "glass") for s in (-1, 1)]+fine([bx(s*.12-.02, s*.12+.02, .9, 1.7, .0, .06, "steel#b4b9bc") for s in (-1, 1)])
        out += moved(side, x, 0, z, turn)
    out += [ground(x0, x1, z0, z1, 15., "felt#9b978d"), bx(-131, -115, 15, 16.1, -88, -80, HOOD)]+unit(-140, 15, -84)+unit(-106, 15, -83, 4.)
    return out

def stores():
    x0, x1, z0, z1, y = -60., -22., -88., -64., 8.; out = shed(x0, x1, y, z0, z1, "@PANEL#b9b9b0")
    for c in (-12., 0., 12.): out += moved(roller(4.6, 4.8, "enamel#5f7a83"), -41+c, 0, z1)
    out += moved(way_in(), -35, 0, z1)+moved(way_in(), -47, 0, z1)+[moved(slats(5., 5.4, 7.0, 5, HOOD), c, 0, z0, 180) for c in (-52, -41, -30)]+[moved([sign("Deliveries", -3.4, 3.4, 6.25, 6.87, .04, "enamel#2f4a54")], -41, 0, z1)]
    for c in (-52, -41, -30): out += [bx(c-2.6, c+2.6, y-.1, y+.35, -80, -72, "glass"), bx(c-2.7, c+2.7, y-.1, y+.22, -80.1, -71.9, GALV)]
    out += fine([q for c in (-53, -41, -29) for s in (-2.75, 2.75) for q in both(cyl((c+s, 0, z1+.16), (c+s, 1.05, z1+.16), .08, "enamel#c79a2a", sides=10), cyl((c+s, 0, z1+.16), (c+s, 1.05, z1+.16), .08, "enamel#c79a2a", sides=5, bevel=0))])
    return out

def visitors():
    """Where people are shown round from: larch, glass along the front, a roof that shelters the seats before it."""
    x0, x1, z0, z1, y = 60., 104., -60., -40., 7.; larch = "boards#a9825c"; out = []
    # Boards with a batten over each second joint on three sides.
    out += [bx(x0, x1, -.6, y-.4, z0, z0+.2, larch), bx(x0, x0+.2, -.6, y-.4, z0, z1, larch), bx(x1-.2, x1, -.6, y-.4, z0, z1, larch)]
    out += fine([sticks([((x0+.7+.71*i, .3, z0-.02), (x0+.7+.71*i, y-.4, z0-.02)) for i in range(61)]+[((x, .3, z0+.7+.71*i), (x, y-.4, z0+.7+.71*i)) for i in range(27) for x in (x0-.02, x1+.02)], .035, "boards#8f6b49", 4)])
    wall = Wall("own", 44., "cafe", cell=(4.4, 4.9), foot=.25, on=(0, 1, 0, 1)); hall = Wall("own", 44., "lobby", cell=(4.4, 4.9), foot=.25, on=(0, 1, 0, 1)); side = []
    for i in range(10):
        a, b = -22+4.4*i, -17.6+4.4*i; side += [pane(rect(a, b, .25, 5.15), wall if i > 5 else hall, -.35), bx(a-.14, a+.14, 0, 6.6, -.45, .05, "boards#8a6646")]
        side += fine([sticks([((a+4.4*k/3, .25, -.30), (a+4.4*k/3, 5.15, -.30)) for k in (1, 2)]+[((a, 3.0, -.30), (b, 3.0, -.30))], .045, "enamel#3b4448", 4)])
    side += [bx(21.86, 22.14, 0, 6.6, -.45, .05, "boards#8a6646"), bx(-22, 22, -.6, .25, -.45, .04, CAST), bx(-22, 22, 5.15, 6.7, -.40, -.05, larch), sign("Visitor Centre", -3.0, 7.4, 5.44, 6.38, -.03, "boards#8a6646")]
    side += moved([bx(-1.6, 1.6, 0, 2.7, -.36, -.08, "enamel#3b4448")]+[bx(s*.78-.7, s*.78+.7, .06, 2.55, -.08, -.05, "glass") for s in (-1, 1)]+fine([bx(s*.14-.02, s*.14+.02, .9, 1.7, -.05, .02, "steel#b4b9bc") for s in (-1, 1)]), 2.2)
    out += moved(side, 82, 0, z1)
    # The roof, planted, on posts before the front.
    out += [bx(x0-1.0, x1+1.0, y-.42, y+.10, z0-.6, z1+3.6, "boards#8a6646"), ground(x0-.6, x1+.6, z0-.2, z1+3.2, y+.14, "@GRAVEL#7f8f56"), _part([[(x0-.9, y-.43, z1+3.5), (x0-.9, y-.43, z1), (x1+.9, y-.43, z1), (x1+.9, y-.43, z1+3.5)]], "boards#b8916a")]
    out += [bx(x0+4+9*i-.09, x0+4+9*i+.09, 0, y-.42, z1+3.0, z1+3.18, "boards#8a6646") for i in range(5)]+fine([bx(x0+4+9*i-.35+4.5, x0+4+9*i+.35+4.5, y-.46, y-.43, z1+1.4, z1+1.9, "lamp") for i in range(4)])
    out += [bx(x0-.5, x1+.5, -.5, .06, z1+.04, z1+3.6, "boards#9a8266")]
    for c in (66.5, 73.5, 91., 98.): out += [bx(c-1.4, c+1.4, .40, .46, z1+1.1, z1+1.6, larch)]+fine([bx(c+s*1.1-.05, c+s*1.1+.05, 0, .40, z1+1.15, z1+1.55, HOOD) for s in (-1, 1)])
    for c in (62.2, 78.2, 88.0, 101.6): out += [bx(c-.7, c+.7, 0, .62, z1+2.1, z1+2.9, CAST)]+fine([blob((c-.4+.27*k, .80, z1+2.5), .28, "leaves#6d8a45") for k in range(4)])+coarse(bx(c-.6, c+.6, .6, .95, z1+2.2, z1+2.8, "leaves#6d8a45"))
    # An old rotor of the turbines, set out on the grass to be walked round.
    c = Vector((36., 2.5, -46.)); out += [bx(29.2, 42.8, -.4, .45, -48., -44., CAST), cyl((29.6, 2.5, -46), (42.4, 2.5, -46), .34, "steel#a9adab", sides=16, bevel=0)]+[bx(x-.35, x+.35, .45, 2.3, -46.5, -45.5, HOOD) for x in (30.2, 41.8)]
    for k in range(9):
        x = 32.+k; r = .95+.20*abs(k-4); out += [cyl((x-.16, 2.5, -46), (x+.16, 2.5, -46), r*.62, "enamel#8c8d87", sides=12, bevel=0)]
        out += fine([_part([[(x-.10+.008*q, 2.5+r*.6*math.cos(a), -46+r*.6*math.sin(a)), (x+.10+.008*q, 2.5+r*.6*math.cos(a+.17), -46+r*.6*math.sin(a+.17)), (x+.05+.008*q, 2.5+r*math.cos(a+.25), -46+r*math.sin(a+.25)), (x-.05+.008*q, 2.5+r*math.cos(a+.02), -46+r*math.sin(a+.02))][::q] for a in [2*math.pi*j/24 for j in range(24)] for q in (1, -1)], "steel#b9b2a2")])
        out += coarse(cyl((x-.05, 2.5, -46), (x+.05, 2.5, -46), r, "steel#b9b2a2", sides=12, bevel=0))
    return out

def tanks():
    out = []
    for z in (-196., -222.):
        t = both(lathe([(8.5, -1), (8.5, 12.4), (8.3, 12.6), (0, 14.2)], PALE_, 28), lathe([(8.5, -1), (8.5, 12.4), (0, 14.2)], PALE_, 16))+fine([lathe([(8.5, y), (8.56, y+.03), (8.56, y+.12), (8.5, y+.15)], GALV, 24) for y in (6.3,)], guard(around(8.4, 12.5, 18, 0, 0)))+[lathe([(9.2, -.5), (9.2, .25), (8.4, .25)], CAST, 28)]
        n = 30; a = lambda i: math.radians(20+5.3*i); stair = [((8.5*math.cos(a(i)), .3+12.2*i/n, 8.5*math.sin(a(i))), (9.3*math.cos(a(i)), .3+12.2*i/n, 9.3*math.sin(a(i)))) for i in range(n+1)]
        t += fine([sticks(stair, .09, GALV), sticks([(p[1], q[1]) for p, q in zip(stair, stair[1:])]+[((p[1][0], p[1][1]+1., p[1][2]), (q[1][0], q[1][1]+1., q[1][2])) for p, q in zip(stair, stair[1:])]+[(p[1], (p[1][0], p[1][1]+1., p[1][2])) for p in stair[::3]], .03, GALV)])
        out += moved(t, -160, 0, z)
    # Pipes on frames from the tanks to the hall.
    for x in (-149., -141., -133.5): out += [bx(x-.12, x+.12, 0, 5.2, z-.12, z+.12, HOOD) for z in (-208.4, -205.6)]+[bx(x-.12, x+.12, y, y+.2, -208.8, -205.2, HOOD) for y in (3.9, 5.1)]
    for k, (z, y, m) in enumerate(((-208., 5.55, "steel#b9bcba"), (-207., 5.5, "enamel#4d7a5a"), (-206., 5.55, "steel#b9bcba"), (-207.6, 4.3, "enamel#c79a2a"), (-206.4, 4.35, "steel#b9bcba"))): out += both(tube(bend([(-160+2*k, y, z), (-130, y, z)], .5, 2), .26-.03*(k % 2), m, 10), tube([(-160+2*k, y, z), (-130, y, z)], .24, m, 4))
    out += [cyl((-160, y, z0), (-160, y, z1), .26, "steel#b9bcba", sides=10, bevel=0) for y, z0, z1 in ((5.55, -213.6, -204.4),)]
    return out

def seaward():
    """The pump house and the water between its walls."""
    x0, x1, z0, z1, y = -60., 60., -540., -520., 9.; out = shed(x0, x1, y, z0, z1, DEEP_)
    for i in range(10): c = -54+12*i; out += moved(slats(7., 4.6, 7.6, 7, GALV), c, 0, z1)+[bx(c+6-.3, c+6+.3, 0, y, z1, z1+.5, CAST)]
    out += moved(roller(5., 6.), -30, 0, z0, 180)+unit(-40, y, -530, 5., 3.)+unit(40, y, -530, 5., 3.)
    for x in (-46., -20., 20., 46.): out += [bx(x-.6, x+.6, -1, 1.2, -520, -314, CONC), bx(x-.72, x+.72, 1.2, 1.36, -520, -314, CAST)]
    for x in (-45.4, 20.6): out += [ground(x, x+24.8, -520, -314, .35, "enamel#16282d")]+fine([bx(x, x+24.8, 1.05, 1.3, z-.15, z+.15, GALV) for z in (-505, -480, -455, -430, -405, -380, -355, -330)])
    return out

@prop
@_standing
def power():
    out = reactor(-72.)+reactor(72.)+turbine_hall()+switchyard()+offices()+stores()+visitors()+tanks()+seaward()
    # The ground: a road in from the gate, grass on either side, a yard for whoever comes to look round.
    grass, tar, line_ = "@GRAVEL#69703c", "@GRAVEL#55585b", "enamel#cfcdc4"
    out += [ground(-7, 7, -122, 0, -0.020, tar), ground(-126, 128, -122, -108, -0.021, tar), ground(-94, -84, -108, -20, -0.021, tar), ground(-84, -7, -30, -20, -0.022, tar), ground(7, 56, -36, -26, -0.021, tar), ground(56, 108, -36, -14, -0.019, tar)]
    out += [ground(-182, -98, -70, -13, -.024, grass), ground(-80, -11, -58, -34, -.024, grass), ground(-80, -11, -16.5, -13, -.024, grass), ground(11, 54, -92, -40, -.024, grass), ground(112, 182, -104, -13, -.024, grass), ground(11, 54, -22, -13, -.024, grass)]
    out += [ground(a, b, c, d, -.024, grass) for a, b, c, d in ((-184, -70, -538, -312), (70, 184, -538, -312), (-18, 18, -516, -318))]
    out += fine([ground(-.08, .08, -118+8*i, -114+8*i, -.012, line_) for i in range(14)]+[ground(58+3*i, 58.12+3*i, -20, -14.6, -.011, line_) for i in range(17)])
    kerbs = [(-7.3, -7, -104, -36), (7, 7.3, -104, -40)]; out += [bx(a, b, -.2, .15, c, d, CAST) for a, b, c, d in kerbs]
    # Two fences, a gate with a hut on its island, its arms up.
    out += mesh_fence((-190, 0, -3.94), (-14, 0, -3.94), .21)+mesh_fence((14, 0, -3.94), (190, 0, -3.94), .21)+mesh_fence((190.06, 0, -3.94), (190.06, 0, -546), 1.6)+mesh_fence((190, 0, -545.94), (-190, 0, -545.94), 2.4)+mesh_fence((-189.94, 0, -546), (-189.94, 0, -3.94), 1.6)
    out += mesh_fence((-184, 0, -10), (-16, 0, -10), 1.2, 2.35, True)+mesh_fence((16, 0, -10), (184, 0, -10), 1.2, 2.35, True)
    for s in (-1, 1): out += [bx(s*14-.35, s*14+.35, -.5, 3.3, -4.3, -3.6, CONC), bx(s*3.4-.25, s*3.4+.25, 0, 1.15, -6.2, -5.7, "enamel#c79a2a"), sticks([((s*3.4, 1.0, -5.6), (s*4.9, 9.0, -5.6))], .07, "enamel#e2dccb", 4)]+fine([sticks([((s*(3.4+1.5*t), 1.+8*t, -5.6), (s*(3.4+1.5*(t+.08)), 1.+8*(t+.08), -5.6))], .078, "enamel#a63a28", 4) for t in (.15, .35, .55, .75)])
    out += [bx(-2.6, 2.6, -.3, .14, -13.6, -4.6, CAST), bx(-1.6, 1.6, .14, 1.05, -11.6, -7.8, CONC), bx(-1.55, 1.55, 1.05, 2.45, -11.55, -7.85, "glass"), bx(-2.1, 2.1, 2.45, 2.72, -12.1, -7.3, PALE_), bx(-1.3, 1.3, 2.42, 2.45, -11.2, -8.2, "lamp")]+[bx(x-.07, x+.07, 1.05, 2.45, z-.07, z+.07, "enamel#3b4448") for x in (-1.55, 1.55) for z in (-11.55, -7.85, -9.7)]
    out += [q for x, z, t in ((-9., -24., 90), (9., -46., -90), (-9., -68., 90), (9., -90., -90), (-9., -106., 90), (54.6, -32., 90), (109.4, -32., -90), (-95.6, -60., 90), (-95.6, -100., 90), (60., -105.6, 180), (-44., -105.6, 180), (118., -105.6, 180)) for q in lamp_(x, z, t)]
    return out, {"reach": 2.6, "rays": 16}

@prop
@_standing
def turbine():
    """A tower of three lengths, a door at the head of its steps, a cabinet beside it; far overhead the nacelle."""
    white, hub = "enamel#dcdcd6", 92.; R = lambda y: 2.3-.9*(y+3)/93; out = []
    seam = [30., 61.]; ys = [-1., 30., 61., 90.]
    out += both(lathe([(R(y), y) for y in ys], white, 36), lathe([(R(y), y) for y in (-1., 90.)], white, 12))+fine([lathe([(R(y)-.01, y-.10), (R(y)+.03, y-.09), (R(y)+.03, y+.09), (R(y)-.01, y+.10)], "enamel#c4c6c2", 36) for y in seam])
    out += [lathe([(3.4, -1), (3.4, .16), (3.3, .22), (0, .22)], CAST, 28), lathe([(2.55, .2), (2.55, .28), (2.2, .30)], GALV, 28)]+fine([cyl((2.42*math.cos(a), .24, 2.42*math.sin(a)), (2.42*math.cos(a), .347, 2.42*math.sin(a)), .035, "steel#9da1a0", sides=6, bevel=0) for a in [2*math.pi*k/28 for k in range(28)]])
    moved(out, 0, 0, -4)
    # Most of them stand in the sea, as deep as 12 m: a band that is seen from a boat, a landing with a ladder down, and a door up there.
    up = 16.5; q = lambda y: R(y)+.025
    out += moved(both(lathe([(q(11.8), 11.8), (q(up), up)], "enamel#c99a26", 36), lathe([(q(11.8), 11.8), (q(up), up)], "enamel#c99a26", 12))+[lathe([(2.1, up-.22), (4.2, up-.22), (4.2, up), (2.1, up)], GALV, 24)]+fine(guard(around(4.12, up, 16, 0, 0)), sticks([((2.2*math.cos(a), up-2.2, 2.2*math.sin(a)), (4.0*math.cos(a), up-.2, 4.0*math.sin(a))) for a in [2*math.pi*k/8 for k in range(8)]], .07, "enamel#c99a26", 5)), 0, 0, -4)
    out += [bx(-.55, .55, up, up+2.35, -4+R(up)-.3, -4+R(up)+.07, "enamel#c4c6c2"), bx(-.43, .43, up+.08, up+2.2, -4+R(up)+.07, -4+R(up)+.10, "enamel#6d8790")]+moved([bx(s*.75-.13, s*.75+.13, 2.4, up-.3, 1.05, 1.31, "enamel#c99a26") for s in (-1, 1)]+[bx(s*.75-.06, s*.75+.06, y, y+.12, -.1, 1.1, "enamel#c99a26") for s in (-1, 1) for y in (3., 9.4, 15.4)]+ladder(0, 2.4, up, .72, (0, 0, 1), .56), -2.2, 0, -4, -90)
    # The door, its frame bent out of the wall, five steps up to it and a grid to stand on.
    z = -4+R(1.6); door_ = hole(-.45, .45, 1.10, 3.25, .40, 4)
    out += [_part([[(x, y, z+.10) for x, y in hole(-.60, .60, .95, 3.40, .52, 4)]], "enamel#c4c6c2"), _part([[(x, y, z+.13) for x, y in door_]], "enamel#6d8790")]
    rim = hole(-.60, .60, .95, 3.40, .52, 4); out += [_part([[(a[0], a[1], z+.10), (a[0], a[1], z-.4), (b[0], b[1], z-.4), (b[0], b[1], z+.10)] for a, b in zip(rim, rim[1:]+rim[:1])], "enamel#c4c6c2")]
    out += fine([bx(.24, .34, 2.0, 2.05, z+.13, z+.20, "steel#9da1a0")]+[bx(-.28, .28, 1.45+.09*i, 1.49+.09*i, z+.13, z+.155, "enamel#4f646b") for i in range(5)]+[bx(-.16, .16, 3.55, 3.66, z-.05, z+.32, HOOD), bx(-.12, .12, 3.53, 3.55, z+.08, z+.28, "lamp")])
    out += [bx(-.75, .75, 1.00, 1.06, z+.0, z+1.15, GALV)]+[bx(-.55, .55, .17*(i+1)-.03, .17*(i+1), z+1.15+.27*(4-i), z+1.44+.27*(4-i), GALV) for i in range(5)]
    for s in (-1, 1):
        x = s*.72; o = s*.57; out += [sticks([((x, .0, z+1.1), (x, 2.1, z+1.1)), ((x, 2.1, z+.0), (x, 2.1, z+1.1)), ((x, 1.6, z+.0), (x, 1.6, z+1.1)), ((o, 0, z+2.45), (o, 1.05, z+2.45)), ((o, 1.05, z+2.45), (x, 2.1, z+1.1)), ((o, .14, z+2.45), (x, 1.03, z+1.12)), ((x, 0, z+.3), (x, 1.0, z+.3))], .024, GALV, 6)]
    # What the current leaves by: a cabinet on its own slab.
    out += [bx(2.6, 3.8, -.4, .14, -3.2, -1.4, CAST), bx(2.7, 3.7, .14, 1.75, -3.0, -1.6, "enamel#7d8a80"), bx(2.62, 3.78, 1.72, 1.80, -3.08, -1.5, "enamel#6b776e")]+fine([bx(2.8+.45*i, 3.18+.45*i, .3, 1.6, -1.6, -1.58, "enamel#738076") for i in range(2)]+[bx(2.85+.45*i, 3.13+.45*i, 1.2+.06*k, 1.23+.06*k, -1.58, -1.565, "enamel#4d574f") for i in range(2) for k in range(5)])
    # The nacelle: a rounded shell, vents along its cheeks, a cooler and a mast on its back.
    prof = rounded(3.8, 3.9, .75, 4); at = lambda k, z_: [(x*k, 91.95+y*k, z_) for x, y in prof]
    rings = [at(.80, -9.6), at(.97, -8.9), at(1., -7.5), at(1., -.2), at(.90, .9), at(.66, 1.45)]; faces = [[a[i], a[(i+1) % len(a)], b[(i+1) % len(a)], b[i]] for a, b in zip(rings, rings[1:]) for i in range(len(prof))]
    out += both([shell(faces+[rings[0], rings[-1]], (0, 92, -4), white, 40.)], [bx(-1.9, 1.9, 90, 93.9, -9.5, 1.4, white)])
    for s in (-1, 1): out += fine([shell([[(s*1.9, 91.6+.17*i, -8.6), (s*1.9, 91.6+.17*i, -5.6), (s*1.98, 91.6+.17*i+.02, -5.6), (s*1.98, 91.6+.17*i+.02, -8.6)] for i in range(8)]+[[(s*1.98, 91.62+.17*i, -8.6), (s*1.98, 91.62+.17*i, -5.6), (s*1.905, 91.6+.17*(i+.8), -5.6), (s*1.905, 91.6+.17*(i+.8), -8.6)] for i in range(8)], (0, 92, -7), HOOD, 10.)])
    out += [bx(-1.5, 1.5, 93.9, 95.1, -8.9, -8.5, GALV), sticks([((s*.9, 93.8, -7.6), (s*.9, 95.4, -7.6)) for s in (-1, 1)], .035, GALV), bx(-.3, .3, 93.8, 94.3, -6.6, -6.0, "beacon")]+fine(guard([(-1.6, 93.85, -8.2), (-1.6, 93.85, -1.), (1.6, 93.85, -1.), (1.6, 93.85, -8.2)], .7, False))
    return out, {"reach": 1.2}

if __name__ == "__main__": main()

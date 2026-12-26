"""Modelling a town's buildings as they are from near by, on top of kit.py.

    model_sources/campus/build.sh town homes [name ...]     the buildings of town_homes.py

A building is in the metres that sim/expedition/town_kit.gd has it in: x along the street, y up from the ground at its door, z out to
the street with its front at 0. It takes the place of the plain model of the same name when she is near, so its walls, its
roof and its windows are where that one has them: `Wall` lays windows out by the same numbers, which it reads from the shader.

All of a building is one surface of one material. What a part is made of is said by its finish:

    brick render ashlar rubble pantile slate boards joinery concrete enamel steel setts encaustic granite felt leaves

    "wall"             whatever the house at hand is built of: brick, render or stone, in its own colour
    "render:wall"      that tile in the house's own colour; "joinery:accent" in the colour of its doors and shutters
    "joinery#e6e1d6"   a colour of its own (sRGB); "render:wall#d0d0d0" is the house's colour, made darker
    "glass" "lamp"     clear dark glass for rails and canopies; what is lit after dark
    "@CURTAIN"         a wall whose windows the shader draws, as it does on the plain model, for what is far overhead

fine(part) is left out of the lighter model, which is what most of a street is drawn with, and coarse(part) is only in that.
What box() and cyl() round off is square there by itself. Budgets are in AGENTS.md.
"""
import re
from kit import *
from kit import _hemisphere
from mathutils.geometry import tessellate_polygon
import town_signs
from tighten import tighten
from lined import line

HERE = pathlib.Path(__file__).parent
LAYERS = re.findall(r'"(\w+)"', re.search(r"LAYERS = \[(.*?)\]", (HERE/"town.py").read_text(), re.S).group(1))
SHADER = (HERE/"../../shaders/expedition/town.gdshader").read_text()
CLASSES = {k: int(v) for k, v in re.findall(r"\b([A-Z]+) = (\d+)", re.search(r"const int PLAIN.*?;", SHADER, re.S).group(0))}
NEAR, ROOM, SIGN, PANE, SKIN = 128, 192, 193, 194, 195
MODES = {None: 0, "wall": 1, "accent": 2, "trim": 3}
# What is seen through a window: homes, a shop, an office, a lobby, a laboratory, a stair behind frosted glass, a dim store,
# and books or a café whatever the building's trade is.
KINDS = {"home": 0, "shop": 1, "office": 2, "lobby": 3, "lab": 4, "frosted": 5, "store": 6, "library": 7, "cafe": 8}
WHITE_, STONE_, DARK_ = "e9e5da", "bdb3a0", "2b2f33"

def _styles():
    out = {}
    for name, body in re.findall(r"of==([A-Z]+)\)\{ (cell = .*?)\}", SHADER):
        num = lambda key, n: [float(v) for v in re.search(key+r" = (?:vec\d\()?([-\d.,]+)", body).group(1).split(",")][:n]
        out[name] = dict(cell=num("cell", 2), foot=num("foot", 1)[0], on=num("on", 4))
    return out
STYLES = _styles()

class Wall:
    """A flat wall of a style that the shader knows: `wide` metres along x round 0. window(i, j) is where the window of its bay i and
    floor j is, and the glass that goes in it takes the number of that bay and floor, by which its blinds are down and its lights
    on in the plain model too. A wall of another kind gives its own `cell` (bay, floor height), `foot` and `on`."""
    def __init__(self, style, wide, kind="home", **own):
        self.__dict__.update(STYLES.get(style, {})); self.__dict__.update(own); self.style, self.wide, self.kind = style, wide, kind
        self.bays = max(int(wide/self.cell[0]+.5), 1); self.bay, self.floor = wide/self.bays, self.cell[1]

    def window(self, i, j):
        """(x0, x1, y0, y1) of a window."""
        x, y = -self.wide/2+i*self.bay, self.foot+j*self.floor; a, b, c, d = self.on
        return x+a*self.bay, x+b*self.bay, y+c*self.floor, y+d*self.floor

    def windows(self, floors, first=0, skip=()):
        return [(i, j) for j in range(first, floors) for i in range(self.bays) if (i, j) not in skip]

# ---- shapes

def rect(x0, x1, y0, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

def arch(x0, x1, y0, y1, rise=None, steps=10):
    """An opening whose head is a curve `rise` high: a half round if that is not said."""
    half = (x1-x0)/2; rise = half if rise is None else rise; r = (half*half+rise*rise)/(2*rise); a = math.asin(min(half/r, 1.)); a = math.pi-a if rise > half else a
    return [(x0, y0), (x1, y0)]+[((x0+x1)/2+r*math.sin(a-2*a*i/steps), y1-r+r*math.cos(a-2*a*i/steps)) for i in range(steps+1)]

def pointed(x0, x1, y0, y1, steps=6):
    """A pointed arch, its springing as far under its top as it is wide, times .866."""
    w = x1-x0; y = y1-w*.866
    return [(x0, y0), (x1, y0)]+[(x0+w*math.cos(math.radians(60*i/steps)), y+w*math.sin(math.radians(60*i/steps))) for i in range(steps+1)]+[(x1-w*math.cos(math.radians(60*(1-i/steps))), y+w*math.sin(math.radians(60*(1-i/steps)))) for i in range(1, steps+1)]

def _part(faces, mat, grain=None, smooth=40.):
    """A part of loose polygons, each a list of points. Shared corners are joined, and it faces as they say."""
    bm = bmesh.new(); index = {}
    def at(p):
        k = tuple(round(c, 4) for c in p)
        if k not in index: index[k] = bm.verts.new(Vector(p))
        return index[k]
    for f in faces:
        vs = []
        for p in f:
            v = at(p)
            if v not in vs: vs.append(v)
        if len(vs) < 3: continue
        was = bm.faces.get(vs)
        if was:
            # The back of something thin has the same corners as its front, which one part cannot hold twice, so it gets its own.
            old = list(was.verts)
            if old[(old.index(vs[0])+1) % len(old)] is vs[1]: continue
            vs = [bm.verts.new(v.co) for v in vs]
        bm.faces.new(vs)
    return Part(bm, mat, grain, smooth)

def sheet(outline, holes=(), mat="wall", z=0., deep=.14, reveal=None, split=0.):
    """A wall face looking along +z with openings cut in it, and the sides of those going `deep` in. `reveal` is what the sides are
    made of, if not the same. `split` breaks a tall wall every so many metres, so that baked shade has corners to live on."""
    outline = _round_(outline); holes = [_round_(h) for h in holes]; bands = [outline]
    lines = [[Vector((x, y, 0.)) for x, y in outline]]+[[Vector((x, y, 0.)) for x, y in reversed(h)] for h in holes]
    flat = [p for l in lines for p in l]; faces = []
    for a, b, c in tessellate_polygon(lines):
        p, q, r = flat[a], flat[b], flat[c]
        if abs((q-p).cross(r-p).z) < 1e-7: continue
        if (q-p).cross(r-p).z < 0: q, r = r, q
        faces.append([(v.x, v.y, z) for v in (p, q, r)])
    front = _part(faces, mat)
    if split: bmesh.ops.dissolve_limit(front.bm, angle_limit=.01, verts=front.bm.verts, edges=front.bm.edges); bmesh.ops.triangulate(front.bm, faces=front.bm.faces)
    if not holes or not deep: return [front]
    sides = []
    for h in holes:
        for (x0, y0), (x1, y1) in zip(h, h[1:]+h[:1]): sides.append([(x0, y0, z), (x1, y1, z), (x1, y1, z-deep), (x0, y0, z-deep)])
    return [front, _part(sides, reveal or mat)]

def _round_(line): return [(round(x, 4), round(y, 4)) for x, y in line]

def slope(a, b, c, d, mat="pantile", thick=.08, under="joinery#6b5a48"):
    """One side of a roof, `a` to `b` along its eaves and `c` over `b`, `d` over `a`: its tiles, the board along its edge and what is under it."""
    a, b, c, d = [Vector(p) for p in (a, b, c, d)]; n = (b-a).cross(d-a).normalized(); low = -n*thick
    if n.y < 0: a, b, c, d = b, a, d, c; n = -n; low = -n*thick
    tri = (c-d).length < 1e-4
    top = _part([[a, b, c] if tri else [a, b, c, d]], mat); rim = [[a, a+low, b+low, b], [b, b+low, c+low, c], [d, d+low, a+low, a]]
    return [top, _part(rim+[[b+low, a+low, d+low] if tri else [b+low, a+low, d+low, c+low]], under)]

def mould(profile, x0, x1, y=0., z=0., mat="joinery#"+WHITE_, ends=(0, 0)):
    """A moulding run along x: `profile` is (out, up) points from its foot to its top, against a wall at z. `ends` returns it round the
    corners of the wall by its own depth."""
    faces = []; pts = profile
    for (p, q), (r, s) in zip(pts, pts[1:]):
        l0, l1 = (p if ends[0] else 0.), (r if ends[0] else 0.); m0, m1 = (p if ends[1] else 0.), (r if ends[1] else 0.)
        faces.append([(x0-l0, y+q, z+p), (x1+m0, y+q, z+p), (x1+m1, y+s, z+r), (x0-l1, y+s, z+r)])
        for e, x, k in ((0, x0, -1), (1, x1, 1)):
            if ends[e]:
                f = [(x+k*p, y+q, z+p), (x+k*p, y+q, z-.02), (x+k*r, y+s, z-.02), (x+k*r, y+s, z+r)]; faces.append(f if k > 0 else f[::-1])
    for e, x, k in ((0, x0, -1), (1, x1, 1)):
        if not ends[e]:
            f = [(x, y+q, z+p) for p, q in pts]+[(x, y+pts[-1][1], z), (x, y+pts[0][1], z)]; faces.append(f if k > 0 else f[::-1])
    return _part(faces, mat, None, 25.)

# Profiles, as (out, up).
CORNICE = [(0, 0), (.05, 0), (.05, .05), (.09, .09), (.12, .16), (.20, .18), (.20, .24), (.26, .27), (.30, .33), (.30, .38), (0, .40)]
STRING = [(0, 0), (.05, .02), (.07, .05), (.07, .12), (0, .15)]
SILL = [(0, 0), (.05, .01), (.09, .03), (.09, .08), (0, .11)]
PLINTH = [(.06, 0), (.06, .30), (.03, .34), (0, .36)]
def scaled(profile, k, up=None): return [(p*k, q*(k if up is None else up)) for p, q in profile]

# ---- glass

def pane(outline, wall, z=0., kind=None):
    """Glass with a room behind it, whose bay and floor are those of the wall it is on. `outline` is in the wall's own x and y."""
    p = _part([[(x, y, z) for x, y in outline]], "room"); xs, ys = [x for x, _ in outline], [y for _, y in outline]
    p.glass = (wall, KINDS[kind or wall.kind], (min(xs), max(xs), min(ys), max(ys))); return _flat(p, lambda v: (v.x, v.y))

def _flat(p, told):
    """Note what each corner has to tell the shader now, before the part is turned and moved into its place."""
    p.bm.verts.index_update(); p.bm.verts.ensure_lookup_table(); p.told = [told(v.co) for v in p.bm.verts]; return p

# A part may carry a plainer one that stands for it in the lighter model, which goes where it goes.
_copy, _turn, _move, _as = Part.copy, Part.turn, Part.move, Part.as_
def _copied(self, x=0., y=0., z=0., piece=None):
    q = _copy(self, 0., 0., 0., piece)
    for key in ("glass", "told", "fine", "coarse", "indoors", "slender"):
        if hasattr(self, key): setattr(q, key, getattr(self, key))
    if hasattr(self, "mid"): q.mid = _copied(self.mid, piece=q.piece)
    return q.move(x, y, z)
def _too(act):
    def go(self, *a, **k):
        if hasattr(self, "mid"): act(self.mid, *a, **k)
        return act(self, *a, **k)
    return go
Part.copy, Part.turn, Part.move, Part.as_ = _copied, _too(_turn), _too(_move), _too(_as)

_box, _cyl, _lathe = box, cyl, lathe
def box(size, at=(0, 0, 0), mat="metal", bevel=.004, segments=2, grain=None):
    """kit.box, square in the lighter model."""
    p = _box(size, (0, 0, 0), mat, bevel, segments, grain)
    if bevel: p.mid = _box(size, (0, 0, 0), mat, 0, 1, grain); p.mid.piece = p.piece
    return p.move(*at)

def cyl(a, b, radius, mat="metal", end=None, sides=20, bevel=.002, grain=None):
    """kit.cyl, five-sided in the lighter model."""
    p = _cyl(a, b, radius, mat, end, sides, bevel, grain)
    if sides > 6 and radius < .4: p.mid = _cyl(a, b, radius, mat, end, 5, 0, grain); p.mid.piece = p.piece
    return p

def coarse(*parts):
    """Only in the lighter model, for what fine() left out."""
    out = flat(parts)
    for p in out: p.coarse = True
    return out

def ring(x0, x1, y0, y1, z, wide, mat):
    """A flat frame."""
    a, b = rect(x0, x1, y0, y1), rect(x0+wide, x1-wide, y0+wide, y1-wide)
    return _part([[(*a[i], z), (*a[(i+1) % 4], z), (*b[(i+1) % 4], z), (*b[i], z)] for i in range(4)], mat)

def fine(*parts):
    """Only in the full model."""
    out = flat(parts)
    for p in out: p.fine = True
    return out

def indoors(*parts):
    """In a hall that is lit after dark, whose lamps reach them at any height."""
    out = flat(parts)
    for p in out: p.indoors = True
    return out

def slender(*parts):
    """Thin bars that stand by themselves. A shadow map a few metres off has no dot as fine as they are, so the shader thickens their shadow
    along the normals, which their corners share for that."""
    out = flat(parts)
    for p in out:
        p.slender = True
        for q in (p, getattr(p, "mid", p)): q.smooth = 180.
    return out

def flat(parts):
    return [parts] if isinstance(parts, Part) else [q for p in parts for q in flat(p)]

def moved(parts, x=0., y=0., z=0., turn=0.):
    """All of them turned about y, then moved."""
    for p in flat(parts): p.turn(turn).move(x, y, z)
    return parts

def bars(x0, x1, y0, y1, z, mat, wide=.05, deep=.05, cols=1, rows=1, bar=.022):
    """A frame with glazing bars between: `cols` by `rows` panes."""
    out = [box((wide, y1-y0, deep), (x+(wide/2 if x == x0 else -wide/2), (y0+y1)/2, z), mat, bevel=0) for x in (x0, x1)]
    out += [box((x1-x0-2*wide, wide, deep), ((x0+x1)/2, y+(wide/2 if y == y0 else -wide/2), z), mat, bevel=0) for y in (y0, y1)]
    out = fine(out)+coarse(ring(x0, x1, y0, y1, z+deep/2, wide, mat))
    out += fine([box((bar, y1-y0-2*wide, deep*.7), (x0+(x1-x0)*i/cols, (y0+y1)/2, z), mat, bevel=0) for i in range(1, cols)])
    out += fine([box((x1-x0-2*wide, bar, deep*.7), ((x0+x1)/2, y0+(y1-y0)*i/rows, z), mat, bevel=0) for i in range(1, rows)])
    return out

def sash(wall, at, z=-.10, mat="joinery#"+WHITE_, cols=2, rows=2, hole=None):
    """A sliding sash: the upper light stands before the lower."""
    x0, x1, y0, y1 = hole or wall.window(*at); m = (y0+y1)/2
    return bars(x0, x1, m-.02, y1, z, mat, .045, .05, cols, rows)+bars(x0, x1, y0, m+.02, z-.04, mat, .045, .05, cols, rows)+[pane(rect(x0, x1, y0, y1), wall, z-.045)]

def casement(wall, at, z=-.08, mat="joinery#"+WHITE_, leaves=2, rows=3, hole=None):
    x0, x1, y0, y1 = hole or wall.window(*at); w = (x1-x0)/leaves
    return [bars(x0+w*i, x0+w*(i+1), y0, y1, z, mat, .045, .045, 1, rows) for i in range(leaves)]+[pane(rect(x0, x1, y0, y1), wall, z-.03)]

def shutters(hole, mat="joinery:accent", wide=None, z=.03, slats=14, ajar=0.):
    """A pair of louvred shutters standing open against the wall on either side of an opening."""
    x0, x1, y0, y1 = hole; w = wide or (x1-x0)/2-.01; out = []
    for s in (-1, 1):
        leaf = fine(box((w, y1-y0, .02), (s*w/2, (y0+y1)/2, -.012), mat+"#9a9a9a" if ":" in mat else mat, bevel=0))+coarse(box((w, y1-y0, .05), (s*w/2, (y0+y1)/2, 0), mat+"#d0d0d0" if ":" in mat else mat, bevel=0))
        leaf += fine([box((.05, y1-y0, .04), (s*x, (y0+y1)/2, .005), mat, bevel=.004, segments=1) for x in (.025, w-.025)]+[box((w-.1, .06, .04), (s*w/2, y, .005), mat, bevel=0) for y in (y0+.03, (y0+y1)/2, y1-.03)])
        slat = (y1-y0-.16)/slats
        leaf += fine([_part([[(s*w/2-w/2+.05, y0+.08+slat*i, .022), (s*w/2+w/2-.05, y0+.08+slat*i, .022), (s*w/2+w/2-.05, y0+.08+slat*(i+1), .002), (s*w/2-w/2+.05, y0+.08+slat*(i+1), .002)] for i in range(slats) if abs((i+.5)/slats-.5) > .03], mat, X)])
        for p in leaf: p.turn(-s*ajar).move((x1 if s > 0 else x0)+s*.02, 0, z)
        out += leaf
    return out

def sill(x0, x1, y, mat="ashlar#"+STONE_, out=.09, high=.09):
    return box((x1-x0, high, out+.12), ((x0+x1)/2, y-high/2, out/2-.06), mat, bevel=.012, segments=1)

def flowerbox(x0, x1, y, z=.14, mat="joinery:accent", seed=0):
    r = random.Random(seed+int(x0*100)); w = x1-x0
    out = [box((w, .17, .18), ((x0+x1)/2, y+.085, z), mat, bevel=.006, segments=1)]
    for i in range(max(3, int(w/.13))):
        x = x0+.07+(w-.14)*i/max(1, int(w/.13)-1); out.append(blob((x, y+.22+r.uniform(-.02, .05), z+r.uniform(-.03, .05)), r.uniform(.07, .11), r.choice(["leaves#6d8a45", "leaves#6d8a45", "leaves#a8444a", "leaves#d08a3c", "leaves#b8587a"])))
    return fine(out)

def blob(at, r, mat="leaves#5f7d40", squash=.8, detail=1):
    """A clump of leaves."""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r); w = random.Random(int(at[0]*977+at[1]*313+at[2]*71))
    for v in bm.verts: v.co *= w.uniform(.84, 1.14); v.co.y *= squash
    return Part(bm, mat, None, 180.).move(*at)

# ---- doors, shops and ironwork

def door(x, y, w, h, z=-.10, mat="joinery:accent", panels=((.08, .44), (.52, .92)), light=0., wall=None, knob=1):
    """A panelled door whose sill is at y, with a light over it `light` high if it has one."""
    out = [box((w, h, .05), (x, y+h/2, z), mat, bevel=.004, segments=1)]
    for lo, hi in panels:
        for s in (-1, 1):
            cx, cy, pw, ph = x+s*w*.23, y+h*(lo+hi)/2, w*.34, h*(hi-lo); out += fine([box((pw, ph, .02), (cx, cy, z+.022), mat+"#c8c8c8" if ":" in mat and "#" not in mat else mat, bevel=.012, segments=1)])
    out += fine([lathe([(0, 0), (.012, 0), (.012, .03), (.028, .04), (.030, .055), (.018, .07), (0, .072)], "steel#a98c52", 10).turn(90, X).move(x+knob*w*.38, y+h*.46, z+.025), box((w*.32, .05, .012), (x, y+h*.50, z+.03), "steel#a98c52", bevel=.004, segments=1), box((w-.06, .16, .006), (x, y+.12, z+.028), "steel#a98c52", bevel=0)])
    if light and wall: out += bars(x-w/2, x+w/2, y+h+.05, y+h+light, z, "joinery#"+WHITE_, .04, .05, 3, 1)+[pane(rect(x-w/2, x+w/2, y+h, y+h+light), wall, z-.02)]
    return out

def sign(what, x0, x1, y0, y1, z=0., board="joinery:accent", names=town_signs):
    """A board with lettering: "shop" for the name of whatever is sold there, "trade" for its emblem, "laboratory" for one of
    four by the building's number, an emblem's own name, or one of town_signs.NAMES. The line is as long as the board is high, so a board 8 to 11 times as long as high takes a name."""
    mid = ((x0+x1)/2, (y0+y1)/2); W, H = names.W, names.H; p = _part([[(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]], "sign|"+board); w, h = x1-x0, y1-y0
    if what == "trade" or what in names.EMBLEMS: (x, y), (a, b), flag = names.emblem_box(0 if what == "trade" else names.EMBLEMS.index(what)), (names.ICON, names.ICON), 2 if what == "trade" else 0
    elif what == "shop": (x, y), (a, b), flag = names.line_box(0), names.LINE, 1
    elif what == "laboratory": (x, y), (a, b), flag = names.name_line(names.NAMES.index("Propulsion")-1), names.LINE, 3
    else: (x, y), (a, b), flag = names.name_line(names.NAMES.index(what)), names.LINE, 0
    # The lettering keeps its shape on a board of any shape.
    k = min(w/a, h/b); return _flat(p, lambda v: ((x+a/2+(v.x-mid[0])/k)/W, (y+b/2-(v.y-mid[1])/k)/H, flag))

def steps(x0, x1, count, rise=.17, going=.30, mat="ashlar#"+STONE_, z=0., nose=.02):
    """Steps down from a door sill at `count` risers over the ground, out along +z."""
    out = []
    for i in range(count): d = going*(count-i); out.append(box((x1-x0, rise-.004, d+nose), ((x0+x1)/2, rise*(i+.5), z+(d+nose)/2), mat, bevel=.012, segments=1))
    return out

def rail(a, b, high=.95, mat="enamel#"+DARK_, every=.12, bar=.016, top=.03, foot=.08, heads=False):
    """A railing of upright bars from a to b, points on the floor it guards."""
    a, b = Vector(a), Vector(b); d = b-a; long = d.length; u = d/long; out = [cyl(a+Y*high, b+Y*high, top*.6, mat, sides=8, bevel=0), cyl(a+Y*foot, b+Y*foot, bar*.7, mat, sides=6, bevel=0)]
    n = max(1, round(long/every)); posts = [box((.035, high, .035), tuple(p+Y*high/2), mat, bevel=0) for p in (a, b)]
    out += posts+fine([box((bar, high-foot, bar), tuple(a+d*i/n+Y*(high+foot)/2), mat, bevel=0) for i in range(1, n)])
    # From further off the bars are one thin veil.
    if heads: out += fine([lathe([(0, .10), (.016, .05), (.010, .02), (.018, 0)], mat, 6).move(*(a+d*i/n+Y*high)) for i in range(n+1)])
    return out

def glass_rail(a, b, high=1.0, mat="steel#b9bfc2"):
    a, b = Vector(a), Vector(b); d = b-a; n = Vector((-d.z, 0, d.x)).normalized(); w = n*.008
    return [cyl(a+Y*high, b+Y*high, .02, mat, sides=8, bevel=0), box_between(a+Y*.06, b+Y*.06, high-.12, .014, "glass")]+fine([box((.03, high, .03), tuple(a+d*i/max(1, round(d.length/1.3))+Y*high/2), mat, bevel=0) for i in range(max(1, round(d.length/1.3))+1)])

def box_between(a, b, high, thick, mat, bevel=0.):
    """A box standing on the line from a to b."""
    a, b = Vector(a), Vector(b); d = b-a; p = box((d.length, high, thick), (0, high/2, 0), mat, bevel=bevel, segments=1)
    return p.turn(math.degrees(math.atan2(-d.z, d.x))).move(*((a+b)/2))

def downpipe(x, y0, y1, z=.09, mat="enamel#"+DARK_, r=.04):
    out = [cyl((x, y0+.12, z), (x, y1, z), r, mat, sides=8, bevel=0)]
    return out+fine([box((.14, .03, .11), (x, y0+.3+(y1-y0-.4)*i/3, z-.03), mat, bevel=0) for i in range(4)]+[sweep(bend([(x, y0+.22, z), (x, y0+.10, z), (x, y0+.04, z+.16)], .07, 3), r, mat), box((.20, .20, .17), (x, y1, z), mat, bevel=.01, segments=1)])

def gutter(x0, x1, y, z, mat="enamel#"+DARK_, r=.06):
    prof = [(r*math.cos(a), r*math.sin(a)) for a in [math.pi+math.pi*i/6 for i in range(7)]]
    return _part([f for (p, q), (s, t) in zip(prof, prof[1:]) for f in ([(x0, y+q, z+p), (x1, y+q, z+p), (x1, y+t, z+s), (x0, y+t, z+s)][::-1], [(x0, y+q+.004, z+p*.9), (x1, y+q+.004, z+p*.9), (x1, y+t+.004, z+s*.9), (x0, y+t+.004, z+s*.9)])], mat, None, 60.)

def ridge(x0, x1, y, z=0., mat="pantile", r=.11):
    """Half-round tiles over a ridge along x."""
    out = []; n = max(1, round((x1-x0)/.42))
    for i in range(n): a, b = x0+(x1-x0)*i/n, x0+(x1-x0)*(i+1)/n; out.append(_part([[(a, y+r*math.sin(p), z+r*1.15*math.cos(p)), (b+.02, y+(r+.012)*math.sin(p), z+(r+.012)*1.15*math.cos(p)), (b+.02, y+(r+.012)*math.sin(q), z+(r+.012)*1.15*math.cos(q)), (a, y+r*math.sin(q), z+r*1.15*math.cos(q))][::-1] for p, q in zip([math.pi*k/5 for k in range(5)], [math.pi*(k+1)/5 for k in range(5)])], mat, X, 60.))
    for p in out: p.bm.normal_update()
    return out

def chimney(x, y0, y1, z, w=.8, d=.6, mat="brick#8a4a35", pots=2):
    out = [box((w, y1-y0, d), (x, (y0+y1)/2, z), mat, bevel=0), box((w+.12, .08, d+.12), (x, y1-.30, z), mat, bevel=0), box((w+.18, .10, d+.18), (x, y1, z), mat, bevel=0), box((w+.06, .05, d+.06), (x, y1+.07, z), "render#8f8a80", bevel=0)]
    for i in range(pots): out.append(lathe([(.13, 0), (.13, .06), (.10, .10), (.095, .42), (.125, .46), (.125, .52), (.09, .52), (.08, .30)], "render#b0603c", 10).move(x+(i-(pots-1)/2)*.34, y1+.08, z))
    return out

def lantern(x, y, z, mat="enamel#"+DARK_, out_=.28):
    """A lamp on a bracket from a wall at z."""
    return fine([box((.10, .22, .02), (x, y, z+.01), mat, bevel=.004, segments=1), sweep(bend([(x, y+.02, z), (x, y+.12, z+out_*.6), (x, y+.02, z+out_)], .08, 3), .012, mat), box((.17, .02, .17), (x, y-.02, z+out_), mat, bevel=0), box((.13, .22, .13), (x, y-.14, z+out_), "lamp", bevel=0), box((.16, .02, .16), (x, y-.26, z+out_), mat, bevel=0), lathe([(.11, 0), (.03, .08), (.012, .13), (0, .14)], mat, 8).move(x, y-.01, z+out_)])

def awning(x0, x1, y, z=0., out=1.3, drop=.55, stripes=("render:accent", "render#ece7da"), valance=.20, wide=.30):
    """A striped awning let down from y on a wall at z."""
    n = max(2, round((x1-x0)/wide)); a = Vector((0, y, z)); b = Vector((0, y-drop, z+out)); parts = {m: [] for m in stripes}
    for i in range(n):
        p, q = x0+(x1-x0)*i/n, x0+(x1-x0)*(i+1)/n; f = parts[stripes[i % len(stripes)]]
        top = [(p, b.y, b.z), (q, b.y, b.z), (q, a.y, a.z), (p, a.y, a.z)]; hang = [(p, b.y-valance, b.z), (q, b.y-valance, b.z), (q, b.y, b.z), (p, b.y, b.z)]
        f += [top, [(x, yy-.006, zz) for x, yy, zz in reversed(top)], hang, [(x, yy, zz-.006) for x, yy, zz in reversed(hang)]]
    arms = [cyl((x, y-drop*.95-.02, z+out*.97), (x, y-drop*.8, z), .014, "enamel#"+DARK_, sides=6, bevel=0) for x in (x0+.05, x1-.05)]
    return [_part(f, m) for m, f in parts.items()]+fine(arms)

def shopfront(x0, x1, y0, y1, z, door_at=0, mat="joinery:accent", fascia=.52, riser=.55, lights=3, wall=None, transom=.42, projecting=True):
    """A shop's front: a panelled riser, tall lights with a transom over them, the door in light `door_at`, pilasters at its ends and its
    name above. All of it is one room deep."""
    w = x1-x0; wall = wall or Wall("own", w, "shop", cell=(w, y1-y0), foot=y0, on=(0, 1, 0, 1)); top = y1-fascia; out = []; cx = (x0+x1)/2
    glass_ = lambda a, b, c, d: pane(rect(a-cx, b-cx, c, d), wall).move(cx, 0, z-.06)
    for s in (x0, x1): out += [box((.16, top-y0, .16), (s+(.08 if s == x0 else -.08), (y0+top)/2, z+.02), mat, bevel=.008, segments=1)]+fine([box((.10, top-y0-.7, .02), (s+(.08 if s == x0 else -.08), (y0+top)/2+.1, z+.105), mat, bevel=.008, segments=1), box((.20, .22, .20), (s+(.08 if s == x0 else -.08), y0+.11, z+.03), mat, bevel=.01, segments=1)])
    a, b = x0+.16, x1-.16; n = lights; wd = (b-a)/n
    for i in range(n):
        p, q = a+wd*i, a+wd*(i+1)
        if i == door_at:
            out += [bars(p+.03, q-.03, y0+.03, top-transom, z-.05, mat, .09, .05), glass_(p, q, y0, top), bars(p, q, top-transom, top, z, mat, .05, .07)]
            out += fine([cyl((q-.17, y0+.85, z+.03), (q-.17, y0+1.35, z+.03), .012, "steel#a98c52", sides=8), box((q-p-.1, .18, .008), ((p+q)/2, y0+.16, z-.022), "steel#a98c52", bevel=0)])
        else:
            out += [box((wd, riser, .10), ((p+q)/2, y0+riser/2, z), mat, bevel=0), glass_(p, q, y0+riser, top), bars(p, q, y0+riser, top-transom, z, mat, .05, .07), bars(p, q, top-transom, top, z, mat, .05, .07, 2, 1)]
            out += fine([box((wd-.24, riser-.2, .03), ((p+q)/2, y0+riser/2, z+.05), mat, bevel=.012, segments=1), box((wd+.02, .05, .16), ((p+q)/2, y0+riser, z+.03), mat, bevel=.006, segments=1)])
    out += [box((w, fascia, .10), (cx, top+fascia/2, z+.03), mat, bevel=0), sign("shop", x0+.1, x1-.1, top+.05, y1-.08, z+.084, mat), mould(scaled(CORNICE, .5), x0, x1, y1-.06, z+.06, mat)]
    return out

# ---- writing it

# What a tile's colour is where a finish gives none, as the plain models have it.
PLAIN = {"brick": "8a5240", "render": "ddd8cc", "ashlar": "bdb3a0", "rubble": "a89c88", "pantile": "85523f", "slate": "50555c", "boards": "8a6a4a", "joinery": "e6e1d6", "concrete": "a29d94",
         "enamel": "2b2f33", "steel": "b4b9bc", "setts": "8d887f", "encaustic": "d8d2c4", "granite": "8a8782", "felt": "8c8880", "leaves": "5f7d40"}

def _finish(mat):
    """Class number and linear colour of a finish."""
    name, _, tint = mat.partition("#"); name, _, mode = name.partition(":")
    if not tint and not mode: tint = PLAIN.get(name, "")
    c = [int(tint[i:i+2], 16)/255. for i in (0, 2, 4)] if tint else [1., 1., 1.]
    lin = tuple(v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in c)
    if name == "wall": return SKIN, lin
    if name == "lamp": return CLASSES["LAMP"], lin if tint else (1., .70, .40)
    if name == "beacon": return CLASSES["BEACON"], (.6, .02, .01)
    if name == "glass": return PANE, lin if tint else (.10, .14, .15)
    if name.startswith("@"): return CLASSES[name[1:]], lin
    return NEAR+LAYERS.index(name)+16*MODES[mode or None], lin

def _up(u, v): return u, 1.-v    # Blender's glTF writer turns v over, for pictures whose first row is their top.

def frame(n):
    """How a tile lies on a face that looks along n: along the wall, and up it. The shader has the same rule."""
    t = X.copy() if abs(n.y) > .98 else Y.cross(n).normalized()
    return t, n.cross(t)

def _shades(p):
    """Whether a part shades others in the baked light. What lies thin against a wall would darken every corner of the wall behind it, and with
    them all of the wall, which has corners only round its openings. The sun's own shadow draws those."""
    if getattr(p, "fine", False) or getattr(p, "coarse", False): return False
    size = sorted((max(v.co[i] for v in p.bm.verts)-min(v.co[i] for v in p.bm.verts), i) for i in range(3))
    return size[0][0] < .001 or size[0][0] > .13 or size[0][1] == 1 and size[1][0] > .5

def write_model(name, parts, out, floor=True, reach=1.1, rays=26, shade=.80, around=(), lift=0.):
    """NAME.glb with the meshes `near` and `mid`. COLOR is the finish's colour and class, UV metres (or a pane's bay and floor, or where on the
    sheet a sign is), UV2 how open the corner is and which piece it is, with 2 more where its tile is turned, 4 indoors and 8 if it is slender."""
    parts = flat(parts); bpy.ops.wm.read_factory_settings(use_empty=True); told = []
    def solid(of):
        everything = bmesh.new()
        for p in of:
            index = {v: everything.verts.new(v.co) for v in p.bm.verts}
            for f in p.bm.faces:
                try: everything.faces.new([index[v] for v in f.verts])
                except ValueError: pass
        everything.normal_update(); return BVHTree.FromBMesh(everything)
    shading = [p for p in parts if _shades(p)]; dirs = _hemisphere(rays)
    def open_(at, n):
        key = (tuple(round(c, 2) for c in at), tuple(round(c, 1) for c in n)); got = seen.get(key)
        if got is None:
            t = (X if abs(n.x) < .7 else Y).cross(n).normalized(); b = n.cross(t); hit = 0.
            for x, y, z in dirs:
                d = t*x+b*y+n*z; far = tree.ray_cast(at, d, reach)[3]
                if floor and d.y < -1e-3 and at.y >= 0 and at.y/-d.y < (reach if far is None else far): far = at.y/-d.y
                if far is not None: hit += 1.-far/reach
            got = seen[key] = 1.-shade*hit/rays
        return got
    for which in ("near", "mid"):
        # Each is shaded by its own shape: the flat sides of a round thing's lighter model lie inside the full one, and would be dark all over.
        tree = solid([getattr(p, "mid", p) if which == "mid" else p for p in shading]+flat(around)); seen = {}
        whole = bmesh.new(); uv = whole.loops.layers.uv.new("UVMap"); uv2 = whole.loops.layers.uv.new("Open"); col = whole.loops.layers.float_color.new("Color")
        for p in parts:
            if getattr(p, "fine" if which == "mid" else "coarse", False): continue
            inside = (4. if getattr(p, "indoors", False) else 0.)+(8. if getattr(p, "slender", False) else 0.)
            if which == "mid": p = getattr(p, "mid", p)
            glass = getattr(p, "glass", None); letters = p.mat.startswith("sign|"); mat = p.mat.split("|")[-1]
            number, tint = (ROOM, None) if glass else _finish(mat); accent = ":accent" in mat
            if letters: number = SIGN
            p.bm.normal_update(); index = {v: whole.verts.new(v.co) for v in p.bm.verts}
            lo = Vector([min(v.co[i] for v in p.bm.verts) for i in range(3)]); hi = Vector([max(v.co[i] for v in p.bm.verts) for i in range(3)]); size = hi-lo
            layer = LAYERS[(number-NEAR) % 16] if NEAR <= number < ROOM else ""
            grain = Vector(p.grain).normalized() if p.grain is not None else (X, Y, Z)[max(range(3), key=lambda i: size[i])]
            whole_tile = layer in ("brick", "ashlar", "rubble", "pantile", "slate", "encaustic", "setts") or number == SKIN
            for f in p.bm.faces:
                try: q = whole.faces.new([index[v] for v in f.verts])
                except ValueError: continue
                q.smooth = True; n = f.normal; t, b = frame(n); turned = not whole_tile and layer in ("boards", "joinery", "steel") and abs(grain.dot(b)) > abs(grain.dot(t))
                mid = f.calc_center_median()
                for loop, was in zip(q.loops, f.loops):
                    v = was.vert.co
                    if glass:
                        wall, kind, (x0, x1, y0, y1) = glass; a, c = p.told[was.vert.index]
                        loop[uv].uv = _up((a+wall.wide/2)/wall.bay, (c-wall.foot)/wall.floor); loop[uv2].uv = _up((a-x0)/(x1-x0), (c-y0)/(y1-y0))
                        loop[col] = (min(wall.bay/16., 1.), min(wall.floor/16., 1.), (kind*10+5)/255., ROOM/255.)
                        continue
                    if letters:
                        s, r, flag = p.told[was.vert.index]
                        loop[uv].uv = _up(s, r); loop[uv2].uv = _up(open_(v.lerp(mid, .02)+n*.004, n), flag+(4 if accent else 0)); loop[col] = (*tint, SIGN/255.); continue
                    if number < NEAR: e = [t.dot(Vector((x, y, z))) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]; loop[uv].uv = _up(v.dot(t)-(max(e)+min(e))/2, max(e)-min(e) if number not in (CLASSES["ROOF"], CLASSES["GRAVEL"], CLASSES["SOLAR"]) else -v.dot(b))
                    else: loop[uv].uv = _up(v.dot(t)+(0. if whole_tile else p.piece*7.3), v.dot(b))
                    loop[uv2].uv = _up(open_(v.lerp(mid, .02)+n*.004, n), p.piece*.9+(2. if turned else 0.)+inside); loop[col] = (*tint, number/255.)
            for e in p.bm.edges:
                if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(p.smooth):
                    k = whole.edges.get([index[v] for v in e.verts])
                    if k: k.smooth = False
        for v in whole.verts: v.co = Vector((v.co.x, -v.co.z, v.co.y+lift))
        mesh = bpy.data.meshes.new(which); whole.to_mesh(mesh); mesh.materials.append(bpy.data.materials.new("town"))
        mesh.color_attributes.active_color = mesh.color_attributes["Color"]; mesh.color_attributes.render_color_index = 0
        obj = bpy.data.objects.new(which, mesh); bpy.context.scene.collection.objects.link(obj); bpy.context.view_layer.objects.active = obj; obj.select_set(True)
        w = obj.modifiers.new("w", 'WEIGHTED_NORMAL'); w.keep_sharp = True; w.weight = 80; tri = obj.modifiers.new("t", 'TRIANGULATE'); tri.keep_custom_normals = True
        told.append(sum(len(p.vertices)-2 for p in mesh.polygons)); xs, ys, zs = [[v.co[i] for v in mesh.vertices] for i in range(3)]
    path = pathlib.Path(out).resolve()/f"{name}.glb"; path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_apply=True, export_yup=True, export_normals=True, export_tangents=False, export_vertex_color='ACTIVE',
        export_all_vertex_colors=False, export_animations=False, export_skins=False, export_materials='PLACEHOLDER')
    line(path); tighten(path)
    # Packed, a corner's place on its sheet is told in 65535ths of the widest wall's metres, so letters on something wide would shift by some pixels.
    wide = max(max(xs)-min(xs), max(ys)-min(ys)) > 20. and any(p.mat.startswith("sign|") for p in parts)
    note = path.with_suffix(".glb.import"); was = note.read_text() if note.exists() else IMPORT
    said = was.replace("disable_compression=false", "disable_compression=true") if wide else was
    if said != was or not note.exists(): note.write_text(said)
    print("PROP %s near %d mid %d tris, x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f, %d KB" % (name, *told, min(xs), max(xs), min(zs), max(zs), -max(ys), -min(ys), path.stat().st_size//1024), flush=True)

# No tangents, which the shader works out, and no coarser levels, which `mid` is.
IMPORT = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

meshes/ensure_tangents=false
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/force_disable_compression=false
animation/import=false
"""

def main():
    argv = sys.argv[sys.argv.index("--")+1:]; out = argv[0]
    for name in argv[1:] or list(PROPS):
        random.seed(name); made = PROPS[name](); extra = {}
        if isinstance(made, tuple): made, extra = made
        write_model(name, made, out, **extra)

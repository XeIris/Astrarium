"""Downtown and Eastside: offices, towers, flats, and what a city has one of: model_sources/campus/build.sh town centre [name ...]

Plans, levels and colours are those of sim/expedition/town_centre.gd, whose plain solids these take the place of. The lowest storeys have
real windows with rooms behind them; over those the glass is a sheet that the shader draws (`@CURTAIN`), coated as the plain model's is,
and what is modelled is the frame, the fins and the stone that stand before it on the same bays.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_kit import *
from town_kit import _part, _cyl, _box
import town_kit

# As the plain solids have them.
PALE, BRONZE, PLANT, LAWN, RAIL = "enamel#c8c6bf", "enamel#735940", "enamel#959797", "leaves#6f8f4c", "enamel#3a4043"
FRAME, SPANDREL, STEEL, GOLD, OAK, SOFFIT = "enamel#33383b", "enamel#737a7e", "steel#b9bfc2", "steel#b08d57", "joinery#9a7046", "boards#b08a5e"
STONE, SOIL, HEDGE, DARKEST = "ashlar#b9b2a2", "felt#5a4636", "leaves#5c7f3a", "enamel#23272a"

# The baked shade lives on corners. A pier or a ledge would darken the far ends of whatever wall it crosses, and with them all of it, so here only
# what is told to throws it: ceilings, and what stands on a pavement.
def shading(*parts):
    out = flat(parts)
    for p in out: p.dims = True
    return out
town_kit._shades = lambda p: getattr(p, "dims", False)

# How far down a wall goes: a plot is level only on the average, and the pavement at a door may lie under it.
LOW_ = -2.

# ---- plans, as _plan and _shaft of the plain solids have them

def plan_(w, d, cx=0., cz=0., cut=0., steps=1):
    """Corners in x and z from the front's left end on to its right and so round, `cut` off or rounded in `steps`."""
    out = []
    for k in range(4):
        mx, mz = cx+(w/2-cut)*(1 if k in (1, 2) else -1), cz+(d/2-cut)*(1 if k < 2 else -1)
        out += [(mx, mz)] if cut <= 0 else [(mx+cut*math.cos(a), mz+cut*math.sin(a)) for a in [math.pi-(k+i/steps)*math.pi/2 for i in range(steps+1)]]
    return out

class Edge:
    """One wall of a plan: how long it is, and what puts parts that were made round x = 0 with their face at z = 0 where it stands."""
    def __init__(self, a, b):
        self.a, self.b = a, b; dx, dz = b[0]-a[0], b[1]-a[1]; self.long = math.hypot(dx, dz)
        self.mid = ((a[0]+b[0])/2, (a[1]+b[1])/2); self.turn = math.degrees(math.atan2(-dz, dx)); self.out = (-dz/self.long, dx/self.long)
    def put(self, *parts, y=0.): return moved(flat(parts), self.mid[0], y, self.mid[1], self.turn)

def edges(plan): return [Edge(a, b) for a, b in zip(plan, plan[1:]+plan[:1]) if math.hypot(b[0]-a[0], b[1]-a[1]) > .02]

def lid(plan, y, mat, down=False):
    """A flat floor or roof over a plan, or what is seen of it from under."""
    f = [(x, y, z) for x, z in plan]; return _part([f[::-1] if down else f], mat)

def shell(plan, y0, y1, mat, top=None, under=None):
    """Plain walls round a plan, each its own, and lids of other stuff if they are given."""
    out = [e.put(_part([[(-e.long/2, y0, 0), (e.long/2, y0, 0), (e.long/2, y1, 0), (-e.long/2, y1, 0)]], mat)) for e in edges(plan)]
    return out+([lid(plan, y1, top)] if top else [])+([lid(plan, y0, under, True)] if under else [])

def ledge(plan, y0, y1, mat, top=None, under=None):
    """A band round a plan, its walls one part so that their shading runs on round the corners."""
    n = len(plan); f = [[(*_at(plan[i], y0),), (*_at(plan[(i+1) % n], y0),), (*_at(plan[(i+1) % n], y1),), (*_at(plan[i], y1),)] for i in range(n)]
    return [_part(f, mat, None, 35.), lid(plan, y1, top or mat), lid(plan, y0, under or mat, True)]
def _at(p, y): return (p[0], y, p[1])

def block(x0, x1, y0, y1, z0, z1, mat, bevel=0.):
    return box((x1-x0, y1-y0, z1-z0), ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), mat, bevel=bevel, segments=1)

def round_(x, z, y0, y1, r, mat, sides=20, light=8, end=None):
    """A round column with a plainer one for the lighter model."""
    p = _cyl((x, y0, z), (x, y1, z), r, mat, end, sides, 0); p.mid = _cyl((x, y0, z), (x, y1, z), r, mat, end, light, 0); p.mid.piece = p.piece; return p

def swap(near, far):
    """What the full model has, and what the lighter one has in its place."""
    return fine(near)+coarse(far)

# ---- walls of glass

def lines(xs, y0, y1, z, wide, deep, mat):
    """Uprights on a wall: three sides of each near by, their fronts alone from further off."""
    a, b, h = [], [], wide/2
    for x in xs:
        front = [(x-h, y0, z+deep), (x+h, y0, z+deep), (x+h, y1, z+deep), (x-h, y1, z+deep)]; b.append(front)
        a += [front, [(x-h, y0, z), (x-h, y0, z+deep), (x-h, y1, z+deep), (x-h, y1, z)], [(x+h, y0, z+deep), (x+h, y0, z), (x+h, y1, z), (x+h, y1, z+deep)]]
    return swap([_part(a, mat, Y, 20.)], [_part(b, mat, Y, 20.)]) if xs else []

def strips(wall, j0, j1, z=-.06, spandrel=SPANDREL, bar=FRAME, kind="office", wide=.06, deep=.13, each=1, sill_=.05, cap=None):
    """Floors j0 to j1 of a wall of glass: a pane to a floor, which shows a room to every bay, the band between two floors, and the mullions."""
    L, (a, b, c, d), h = wall.wide/2, wall.on, wall.floor; out = []; bands = []
    for j in range(j0, j1):
        y = wall.foot+j*h; out.append(pane(rect(-L, L, y+c*h, y+d*h), wall, z, kind)); lo = y if j == j0 else y+(d-1)*h
        bands.append([(-L, lo, z+.03), (L, lo, z+.03), (L, y+c*h, z+.03), (-L, y+c*h, z+.03)])
        if sill_: out += fine([box((2*L, .05, sill_+.06), (0, y+c*h, z+.03+sill_/2), bar, bevel=0)])
    y = wall.foot+j1*h; bands.append([(-L, y+(d-1)*h, z+.03), (L, y+(d-1)*h, z+.03), (L, y, z+.03), (-L, y, z+.03)])
    return out+[_part(bands, spandrel)]+lines([-L+i*wall.bay for i in range(0 if cap is None else 1, wall.bays+(1 if cap is None else 0), each)], wall.foot+j0*h, wall.foot+j1*h, z, wide, deep, bar)

def drawn(e, y0, y1, of):
    """A wall whose windows the shader draws."""
    return e.put(drawn_(e.long/2, y0, y1, of))[0]
def drawn_(L, y0, y1, of): return face(-L, L, y0, y1, 0., "@"+of)

def opening(x0, x1, y0, y1, holes, mat, z=0., deep=.2, reveal=None): return sheet(rect(x0, x1, y0, y1), [rect(*h) for h in holes], mat, z, deep, reveal)

def cells(wall, per, j0, j1, side, mat, of, deep=.28, frame_=FRAME, sill_mat=None, reveal=None, arched=0.):
    """Floors j0 to j1 of windows let into a thick wall, `per` of its bays to an opening and `side` metres of wall to either side of each. The glass
    is one drawn sheet behind it, which from further off stands at the front."""
    a, b, c, d = wall.on; h = wall.floor; n = wall.bays//per; w = per*wall.bay; L = wall.wide/2; out = []; y0, y1 = wall.foot+j0*h, wall.foot+j1*h
    for j in range(j0, j1):
        y = wall.foot+j*h
        for i in range(n):
            x0 = -L+i*w; hole = (x0+side, x0+w-side, y+c*h, y+d*h); out += opening(x0, x0+w, y, y+h, [hole], mat, 0., deep, reveal)+[ring(*hole, -deep+.05, .06, frame_)]
            if per > 1: out += lines([x0+k*wall.bay for k in range(1, per)], hole[2], hole[3], -deep, .07, .07, frame_)[:1]
            if sill_mat: out += [box((hole[1]-hole[0]+.10, .07, deep+.05), ((hole[0]+hole[1])/2, hole[2]-.01, -deep/2+.05), sill_mat, bevel=0)]
    return fine(out, face(-L, L, y0, y1, -deep, "@"+of))+coarse(face(-L, L, y0, y1, 0., "@"+of))

def face(x0, x1, y0, y1, z, mat): return _part([[(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]], mat)

def post(x0, x1, y0, y1, z0, z1, mat, bevel=.0):
    """A pier cut across near its foot and its head, so that the shade there stays there."""
    size, at = (x1-x0, y1-y0, z1-z0), ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2); p = _box(size, at, mat, bevel, 1); p.mid = _box(size, at, mat, 0, 1); p.mid.piece = p.piece
    if y1-y0 > 2.:
        for y in (y0+.75, y1-.6): bmesh.ops.bisect_plane(p.bm, geom=p.bm.verts[:]+p.bm.edges[:]+p.bm.faces[:], plane_co=(0, y, 0), plane_no=(0, 1, 0))
    return p

def flank(wide, high, z=0., mat="wall", kind="office", floors=1, skip=(), base="granite#6d6a65", light=True):
    """The side of a ground floor: the shader's shop windows in a wall, `high` metres from the pavement."""
    wall = Wall("SHOP", wide, kind); holes = [wall.window(i, j) for i, j in wall.windows(floors, 0, skip)]; out = []
    out += fine(opening(-wide/2, wide/2, LOW_, high, holes, mat, z, .16))
    for h in holes: out += fine([pane(rect(*h), wall, z-.14), ring(*h, z-.09, .06, FRAME), box((h[1]-h[0]+.1, .07, .22), ((h[0]+h[1])/2, h[2]-.01, z-.05), STONE, bevel=0)])
    out += coarse([_part([[(-wide/2, LOW_, z), (wide/2, LOW_, z), (wide/2, high, z), (-wide/2, high, z)]], "@SHOP")])
    return out+fine([block(-wide/2, wide/2, LOW_, .28, z-.1, z+.035, base)])

# ---- green

def bush(x, y, z, r, seed=0, mat=HEDGE, leaves=26, squash=.85):
    """A shrub: a clump, and leaves that stand out of it."""
    w = random.Random(seed*131+int(x*53)+int(z*37)); core = blob((x, y+r*squash*.8, z), r, mat, squash); out = [core]; f = []
    for i in range(leaves):
        a, t = w.uniform(0, math.tau), w.uniform(-.2, 1.); up = math.sqrt(max(0., 1-t*t)); n = Vector((math.cos(a)*up, t, math.sin(a)*up)); c = Vector((x, y+r*squash*.8, z))+Vector((n.x, n.y*squash, n.z))*r*w.uniform(.94, 1.10)
        side = n.cross(Vector((w.uniform(-1, 1), w.uniform(-1, 1), w.uniform(-1, 1)))).normalized(); tip = (n+side.cross(n)*w.uniform(-.8, .8)).normalized(); s = r*w.uniform(.20, .32)
        q = [c-tip*s*.3, c+side*s*.42+tip*s*.4, c+tip*s*1.3, c-side*s*.42+tip*s*.4]; f += [[tuple(p) for p in q], [tuple(p) for p in reversed(q)]]
    return out+(fine([_part(f, mat, None, 180.)]) if f else [])

def grass(x0, x1, z0, z1, y, n, high=.6, mat="leaves#8a9a55", seed=0):
    """Blades that bow outward, seen from both sides."""
    w = random.Random(seed*17+int(x0*100)+n); f = []
    for i in range(n):
        p = Vector((w.uniform(x0, x1), y, w.uniform(z0, z1))); a = w.uniform(0, math.tau); d = Vector((math.cos(a), 0, math.sin(a))); s = Vector((-d.z, 0, d.x))*w.uniform(.010, .018); h = high*w.uniform(.6, 1.1); m = p+d*h*.12+Y*h*.62; t = p+d*h*w.uniform(.3, .6)+Y*h
        for q in ([p-s, p+s, m+s*.8, m-s*.8], [m-s*.8, m+s*.8, t]): f += [[tuple(v) for v in q], [tuple(v) for v in reversed(q)]]
    return _part(f, mat, None, 180.)

def sprays(at, r, n, mat, w, squash=.85, size=.36):
    """Leafy twigs over a clump: ragged chips of leaves, turned mostly outward, seen from both sides."""
    f = []; c = Vector(at)
    for i in range(n):
        t = 1-2*(i+.5)/n; a = i*2.39996+w.uniform(-.3, .3); k = math.sqrt(1-t*t); d = Vector((math.cos(a)*k, t*squash, math.sin(a)*k)); p = c+d*r*w.uniform(.72, 1.06)
        u = d.cross(Vector((w.uniform(-1, 1), w.uniform(-.4, 1), w.uniform(-1, 1)))).normalized(); v = (d.cross(u)+d*w.uniform(-.7, .7)).normalized(); s = size*r*w.uniform(.7, 1.25)
        q = [tuple(p+(u*math.cos(math.tau*j/5+.3)+v*math.sin(math.tau*j/5+.3))*s*w.uniform(.62, 1.15)) for j in range(5)]; f += [q, q[::-1]]
    return _part(f, mat, None, 180.)

def tree(x, y, z, high=4.4, r=1.5, seed=0, full=True):
    """A small tree of a terrace: a stem that forks, and a crown of a few clumps. The lighter model has one clump."""
    w = random.Random(seed*71+int(x*13)+int(z*29)); tone = w.choice(["leaves#5f8038", "leaves#6f8f42", "leaves#54753a", "leaves#7d9a4a"]); dark = "leaves#41592a"; mid = y+high*.64; out = []
    if full:
        fork = Vector((x+w.uniform(-.08, .08), y+high*.36, z+w.uniform(-.08, .08))); out += [_cyl((x, y, z), tuple(fork), .075, "joinery#6a5a48", .055, 7, 0)]
        for k in range(5):
            a = math.tau*k/5+w.random(); d = r*w.uniform(.42, .60); c = (x+d*math.cos(a), mid+w.uniform(-.35, .25)*r, z+d*math.sin(a)); q = r*w.uniform(.44, .56)
            out += [_cyl(tuple(fork), c, .035, "joinery#6a5a48", .015, 5, 0), blob(c, q*.72, dark, .8, 0), sprays(c, q, 34, tone, w)]
        out += [blob((x, mid+r*.42, z), r*.40, dark, .8, 0), sprays((x, mid+r*.42, z), r*.56, 40, tone, w)]
    else: out += [_cyl((x, y, z), (x, y+high*.55, z), .06, "joinery#6a5a48", None, 5, 0), blob((x, mid, z), r*.62, dark, .8, 0), sprays((x, mid, z), r*.92, 36, tone, w, .8, .46)]
    return fine(out)+coarse([blob((x, mid, z), r*.70, dark, .8, 1), sprays((x, mid, z), r*.86, 15, tone, w, .8, .62), _cyl((x, y, z), (x, mid, z), .07, "joinery#6a5a48", None, 3, 0)])

def planter(x0, x1, z0, z1, high=.55, mat="concrete#a9a59c", y=0., what="mixed", seed=0, seat=0., rich=1.):
    """A trough of plants. `seat` is how wide a bench of boards runs along its front."""
    w = random.Random(seed+int(x0*10)); out = [_part([[(x0+.02, LOW_, z1-.02), (x1-.02, LOW_, z1-.02), (x1-.02, .02, z1-.02), (x0+.02, .02, z1-.02)], [(x1-.02, LOW_, z1-.02), (x1-.02, LOW_, z0), (x1-.02, .02, z0), (x1-.02, .02, z1-.02)], [(x0+.02, LOW_, z0), (x0+.02, LOW_, z1-.02), (x0+.02, .02, z1-.02), (x0+.02, .02, z0)]], mat)] if y == 0. else []; t = .07; long = x1-x0; deep = z1-z0
    out += [block(x0, x1, y, y+high, z1-t, z1, mat, .012), block(x0, x1, y, y+high, z0, z0+t, mat, .012), block(x0, x0+t, y, y+high, z0+t, z1-t, mat), block(x1-t, x1, y, y+high, z0+t, z1-t, mat), _part([[(x0+t, y+high-.06, z1-t), (x1-t, y+high-.06, z1-t), (x1-t, y+high-.06, z0+t), (x0+t, y+high-.06, z0+t)]], SOIL)]
    out += coarse([block(x0+.12, x1-.12, y+high-.05, y+high+.34, z0+.12, z1-.12, HEDGE)])
    if what == "hedge": out += fine([block(x0+.10, x1-.10, y+high-.06, y+high+.5, z0+.10, z1-.10, HEDGE, .06)])
    else:
        n = max(2, round(long*rich/.55)); out += fine([bush(x0+.25+(long-.5)*(i+.5)/n, y+high-.08, (z0+z1)/2+w.uniform(-.1, .1)*deep, w.uniform(.18, .27), seed+i, w.choice([HEDGE, "leaves#7c9450", "leaves#4f7040", "leaves#a65a72", "leaves#c9a04a"]), 16) for i in range(n)])
        out += fine([grass(x0+.12, x1-.12, z0+.12, z1-.12, y+high-.07, int(46*long*min(deep, 1.)*rich), .62, seed=seed)])
    if seat:
        n = max(2, round(seat/.10)); out += [box((long-.06, .04, seat/n-.012), ((x0+x1)/2, y+.44, z1+seat*(i+.5)/n), "boards#a37c52", bevel=.006, segments=1) for i in range(n)]
        out += fine([block(x-.03, x+.03, y, y+.42, z1, z1+seat-.05, "enamel#"+DARK_) for x in (x0+.3, (x0+x1)/2, x1-.3)])
    return out

# ---- the way in

def glazed(x0, x1, y0, y1, z, kind="shop", mat=FRAME, cols=3, transom=.0, door_at=None, wall=None, wide=.06, deep=.10, fill=True):
    """A front of glass one room wide, in `cols` lights: slim posts, a rail over the doors at `transom`, and double doors in light `door_at`."""
    w, cx = x1-x0, (x0+x1)/2; wall = wall or Wall("own", w, kind, cell=(w, y1-y0), foot=y0, on=(0, 1, 0, 1)); out = [pane(rect(-w/2, w/2, y0, y1), wall, 0., kind).move(cx, 0, z-.05)] if fill else []
    xs = [x0+w*i/cols for i in range(cols+1)]
    out += lines(xs[1:-1], y0, y1, z-.05, wide, deep, mat)+[block(x0, x0+wide, y0, y1, z-.05, z+.05, mat), block(x1-wide, x1, y0, y1, z-.05, z+.05, mat), block(x0+wide, x1-wide, y1-wide, y1, z-.05, z+.05, mat), block(x0+wide, x1-wide, y0, y0+.10, z-.05, z+.06, mat)]
    if y0 == 0.: out += [face(x0, x1, LOW_, .02, z+.055, STONE)]
    if transom: out += [block(x0+wide, x1-wide, y0+transom, y0+transom+wide, z-.05, z+.045, mat)]
    if door_at is not None: out += doors(xs[door_at]+wide/2, xs[door_at+1]-wide/2, y0, transom or 2.5, z, mat)
    return out

def doors(x0, x1, y, high, z, mat=FRAME, pull=STEEL):
    """A pair of glass doors: their leaves' frames, long pulls, and a mat before them."""
    m = (x0+x1)/2; out = []
    for a, b, k in ((x0, m-.006, 1), (m+.006, x1, -1)): out += fine(bars(a, b, y+.02, y+high, z-.005, mat, .075, .055)[:4]+[box((b-a-.15, .16, .05), ((a+b)/2, y+.16, z-.005), mat, bevel=0)])+fine([cyl((x, y+.75, z+.08), (x, y+1.75, z+.08), .016, pull, sides=10) for x in ((b-.12) if k > 0 else (a+.12),)]+[cyl((x, h, z), (x, h, z+.08), .010, pull, sides=6, bevel=0) for x in ((b-.12) if k > 0 else (a+.12),) for h in (y+.85, y+1.65)])
    return out+coarse([_part([[(m-.05, y, z+.02), (m+.05, y, z+.02), (m+.05, y+high, z+.02), (m-.05, y+high, z+.02)]], mat)])+fine([block(x0-.05, x1+.05, y-.02, y+.022, z+.06, z+1.15, "felt#4b4a48")])

def revolving(x, z, y=0., r=1.35, high=2.55, mat=FRAME):
    """The street's half of a revolving door that stands in a wall of glass at z: its drum's posts and hood, and two of its four leaves."""
    out = swap(_turn_of([(0, 0), (r+.05, 0), (r+.05, .42), (0, .42)], mat, 24, 180.).move(x, y+high, z), _turn_of([(0, 0), (r+.05, 0), (r+.05, .42), (0, .42)], mat, 8, 180.).move(x, y+high, z))
    out += [_turn_of([(r+.02, LOW_), (r+.02, .01), (0, .01)], STONE, 12, 180.).move(x, y, z)]+fine([_turn_of([(r+.05, 0), (r+.05, .10), (r-.06, .10)], mat, 24, 180.).move(x, y, z), _turn_of([(r-.12, .012), (0, .012)], "felt#4b4a48", 24, 180.).move(x, y, z)])
    out += [cyl((x+r*math.cos(a), y, z+r*math.sin(a)), (x+r*math.cos(a), y+high, z+r*math.sin(a)), .03, mat, sides=8, bevel=0) for a in (math.radians(v) for v in (0, 52, 128, 180))]
    for a in (40, 130):
        leaf = bars(.05, r-.08, y+.06, y+high-.03, 0, mat, .05, .04)[:4]+[cyl((.25, y+1.05, .06), (r-.25, y+1.05, .06), .014, STEEL, sides=8, bevel=0), block(.1, r-.13, y+.10, y+.30, -.02, .02, mat)]
        out += fine(moved(leaf, x, 0, z, -a))
    return out+[cyl((x, y, z), (x, y+high, z), .04, STEEL, sides=8, bevel=0)]

def _turn_of(profile, mat, sides, sweep_):
    """Part of a turned shape, from +x round by +z."""
    f = []; at = lambda r, h, i: (r*math.cos(math.radians(sweep_*i/sides)), h, r*math.sin(math.radians(sweep_*i/sides)))
    for (r, h), (s, k) in zip(profile, profile[1:]):
        for i in range(sides): f.append([at(r, h, i), at(s, k, i), at(s, k, i+1), at(r, h, i+1)])
    return _part(f, mat, Y, 40.)

def canopy(x0, x1, y, z0, z1, thick=.32, edge=PALE, under=SOFFIT, lamps=True, rods=(), every=2.2):
    """A slab over a door, lined with boards beneath, its lights let into them. `rods` are where ties go up to the wall, from x."""
    out = [block(x0, x1, y, y+thick, z0, z1, edge, .015), _part([[(x0+.08, y-.012, z0), (x1-.08, y-.012, z0), (x1-.08, y-.012, z1-.08), (x0+.08, y-.012, z1-.08)]], under, X)]
    if lamps: n = max(1, round((x1-x0)/every)); m = max(1, round((z1-z0)/2.6)); out += [spot(x0+(x1-x0)*(i+.5)/n, y-.016, z0+(z1-z0)*(j+.5)/m) for i in range(n) for j in range(m)]
    for x in rods: out += fine([cyl((x, y+thick, z1-.35), (x, y+thick+(z1-z0)*.55, z0), .022, STEEL, sides=8, bevel=0), box((.12, .10, .12), (x, y+thick+.03, z1-.35), STEEL, bevel=0)])
    return out

def spot(x, y, z, s=.09):
    """A light let into a ceiling, a square that looks down."""
    return _part([[(x-s, y, z-s), (x+s, y, z-s), (x+s, y, z+s), (x-s, y, z+s)]], "lamp")

def soffit(x0, x1, y, z0, z1, mat=SOFFIT, every=2.4, rows=1):
    out = [_part([[(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]], mat, X)]; n = max(1, round((x1-x0)/every))
    return out+[spot(x0+(x1-x0)*(i+.5)/n, y-.006, z0+(z1-z0)*(j+.5)/rows) for i in range(n) for j in range(rows)]

def shop(x0, x1, y1, z, cols=4, door_at=1, mat="joinery:accent", board=.62, awn=0., seed=0):
    """A shop in an office's ground floor: lights on a low sill, its name on a board over them, its emblem on a bracket, an awning if it has one."""
    top = y1-board; w = x1-x0; out = glazed(x0, x1, 0., top, z, "shop", mat, cols, 2.35, door_at, wide=.08)
    out += [block(x0, x1, top, y1, z-.06, z+.10, mat), sign("shop", x0+.2, x1-.2, top+.07, y1-.09, z+.105, mat)]
    xs = [x0+w*i/cols for i in range(cols+1)]
    out += [block(xs[i]+(.08 if i == 0 else .04), xs[i+1]-(.08 if i == cols-1 else .04), .10, .46, z-.04, z+.03, mat) for i in range(cols) if i != door_at]
    if awn: out += awning(x0+.1, x1-.1, top+.02, z+.10, awn, .5, wide=.42)
    for s in (-1, 1): out += fine([sign("trade", -.30, .30, -.22, .22).turn(90*s).move(x0+.35+s*.022, top-.35, z+.52)])
    return out+fine([block(x0+.33, x0+.37, top-.60, top-.10, z+.20, z+.84, mat, .006), cyl((x0+.35, top-.07, z), (x0+.35, top-.07, z+.84), .014, "enamel#"+DARK_, sides=6, bevel=0)])

def parapet(x0, x1, z0, z1, y, high, mat, cap=PALE, wide=.30, caps=True):
    """A low wall round a roof, with a coping."""
    out = [block(x0, x1, y, y+high, z1-wide, z1, mat), block(x0, x1, y, y+high, z0, z0+wide, mat), block(x0, x0+wide, y, y+high, z0+wide, z1-wide, mat), block(x1-wide, x1, y, y+high, z0+wide, z1-wide, mat)]
    return out+([block(x0-.05, x1+.05, y+high, y+high+.07, z1-wide-.05, z1+.05, cap), block(x0-.05, x1+.05, y+high, y+high+.07, z0-.05, z0+wide+.05, cap), block(x0-.05, x0+wide+.05, y+high, y+high+.07, z0+wide+.05, z1-wide-.05, cap), block(x1-wide-.05, x1+.05, y+high, y+high+.07, z0+wide+.05, z1-wide-.05, cap)] if caps else [])

def screen(x0, x1, z0, z1, y0, y1, mat=PLANT, slats=0):
    """Louvres round what stands on a roof, and the fans over it."""
    out = [_part([[(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]], "@PANEL#c9cbcb"), _part([[(x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)]], "@PANEL#c9cbcb"), _part([[(x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1)]], "@PANEL#c9cbcb"), _part([[(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)]], "@PANEL#c9cbcb"), lid([(x0, z1), (x1, z1), (x1, z0), (x0, z0)], y1-.3, "felt")]
    n = max(1, int((x1-x0)/3.2)); return out+fine([p for i in range(n) for p in (_cyl((x0+(x1-x0)*(i+.5)/n, y1-.3, (z0+z1)/2), (x0+(x1-x0)*(i+.5)/n, y1+.25, (z0+z1)/2), 1.05, mat, None, 14, 0), _cyl((x0+(x1-x0)*(i+.5)/n, y1+.2, (z0+z1)/2), (x0+(x1-x0)*(i+.5)/n, y1+.27, (z0+z1)/2), .85, DARKEST, None, 14, 0))])

def back_doors(x, z=0., wide=3.2, high=3.4):
    """Where things are delivered: a shutter of slats, a steel door beside it, and what says so."""
    out = [ring(x-wide/2, x+wide/2, 0., high, z+.05, .12, FRAME), _part([[(x-wide/2+.1, .02, z+.02), (x+wide/2-.1, .02, z+.02), (x+wide/2-.1, high-.1, z+.02), (x-wide/2+.1, high-.1, z+.02)]], "@PANEL#a9adad", X)]
    out += fine([block(x-wide/2+.12, x+wide/2-.12, .3+.32*k, .33+.32*k, z+.02, z+.035, "enamel#8b9092") for k in range(int((high-.5)/.32))])
    return out+[door(x+wide/2+1.1, 0, 1., 2.15, z+.03, "enamel#5b6468", ((.1, .9),))]+fine([sign("Deliveries", x-wide/2, x+wide/2, high+.12, high+.42, z+.03, "enamel#2b2f33")])

# ---- offices, their floors 3.8 m from 5 m up

def _ribbon(wide): return Wall("RIBBON", wide, "office")

@prop
def mid_7():
    """Precast concrete: frames three windows wide, a walk behind its columns, and a pavilion among plants on its roof."""
    W, D, TOP, Z = 33.2, 28.8, 24., -14.8; WALL = "concrete:wall"; out = []
    for e in edges(plan_(W, D, 0, Z)):
        wall = _ribbon(e.long); n = wall.bays//3; w = e.long/n; L = e.long/2; real = 0 if abs(e.turn) > 170 else 5 if e.turn == 0 else 3
        parts = (cells(wall, 3, 0, real, .30, WALL+"#d8d8d8", "RIBBON", .30, sill_mat=WALL) if real else [])+([drawn_(L, 5+3.8*real, TOP, "RIBBON")] if real < 5 else [])
        # The frames that stand before it, each a unit as it was craned in: a joint at every storey.
        parts += [box((.6, TOP-4.4, .45), (max(-L-.1, min(L+.1, -L+w*i)), (TOP+5.6)/2, .2), WALL, bevel=.03, segments=1) for i in range(n+1)]
        parts += [box((e.long+.6, .6, .40), (0, 5+3.8*k, .19), WALL, bevel=.03, segments=1) for k in range(6)]
        parts += fine([face(max(-L-.4, -L+w*i-.3), min(L+.4, -L+w*i+.3), 5.29+3.8*k, 5.31+3.8*k, .43, "concrete:wall#6a6a6a") for i in range(n+1) for k in range(5)])
        out += e.put(parts)
    # The walk: columns, a ceiling of boards, and what is behind it.
    X_ = [-16.6+33.2*i/7 for i in range(8)]; cl = lambda x: max(-16.7, min(16.7, x))
    for x in X_: out += [post(cl(x)-.28, cl(x)+.28, LOW_, 4.70, -.63, -.07, WALL, .04), box((.62, .16, .62), (cl(x), .06, -.35), "granite#5f5d59", bevel=.02, segments=1)]
    z = -2.8; out += shading(block(-16.98, 16.98, 4.69, 4.98, -29.58, -.02, WALL))+soffit(-15.6, 15.6, 4.60, -2.86, -.70, every=2.4)
    b, d = X_[2], X_[5]
    out += [post(x-.25, x+.25, LOW_, 4.7, z-.23, z+.11, WALL, .012) for x in (-15.35, b, d, 15.35)]+[block(-15.6, 15.6, 4.05, 4.70, z-.2, z-.02, WALL+"#c8c8c8")]
    out += shop(-15.1, b-.25, 4.05, z, 5, 3, seed=1)
    # The lobby, in a frame of oak that stands out.
    m = (b+d)/2; out += glazed(b+.95, d-.95, 0., 3.75, z-.05, "lobby", GOLD, 5, 2.5)+doors(m-1.2, m+1.2, 0., 2.5, z-.05, GOLD, GOLD)
    for x in (b+.6, d-.6): out += [box((.70, 4.05, .62), (x, 2.02, z+.10), OAK, bevel=.02, segments=1, grain=Y)]
    out += [box((d-b-.5, .42, .62), (m, 3.86, z+.10), OAK, bevel=.02, segments=1), sign("Reception", m-1.7, m+1.7, 3.70, 4.02, z+.416, OAK)]
    out += glazed(d+.25, 15.1, 0., 4.05, z, "office", FRAME, 4, 2.6)+fine([block(d+.3, 15.05, .10, .42, z-.04, z+.02, OAK)])
    # Its other sides, and the yard behind.
    for x, turn in ((15.6, 90), (-15.6, -90)): out += moved(flank(25.2, 4.75, mat=WALL), x, 0, -15.4, turn)
    out += moved(flank(31.2, 4.75, mat=WALL, skip=[(4, 0), (5, 0), (6, 0)])+back_doors(-.4), 0, 0, -28., 180)+[post(s*16.7-.28, s*16.7+.28, LOW_, 4.7, -29.55, -29.05, WALL) for s in (-1, 1)]
    # On the roof: a pavilion of glass under a thin lid, plants along the edge.
    out += [lid([(-17, 0), (17, 0), (17, -29.6), (-17, -29.6)], TOP+.12, "boards#a08a6e")]+parapet(-17, 17, -29.6, 0, TOP+.1, .55, WALL, caps=False)
    for e in edges(plan_(25.6, 19.2, 0, -15.8)): out += [drawn(e, TOP, TOP+3.8, "RIBBON")]
    out += [block(-14.6, 14.6, TOP+3.8, TOP+4.2, -27.2, -3.8, PALE), lid([(-13.6, -4.8), (13.6, -4.8), (13.6, -26.2), (-13.6, -26.2)], TOP+4.23, LAWN)]
    out += [_part([[(-14.4, TOP+3.78, -27), (14.4, TOP+3.78, -27), (14.4, TOP+3.78, -4), (-14.4, TOP+3.78, -4)]], SOFFIT, X)]+fine([cyl((x, TOP+.1, -4.6), (x, TOP+3.8, -4.6), .07, PALE, sides=6, bevel=0) for x in (-13.6, -6.8, 0, 6.8, 13.6)])
    out += screen(-6, 6, -24, -15, TOP+4.2, TOP+6.8)
    for i in range(7): out += tree(-15+5*i, TOP+.6, -2., 2.6, 1.0, i, False)
    out += [block(-16.4, 16.4, TOP+.12, TOP+.72, -2.7, -1.3, "concrete#8d8a82"), lid([(-16.3, -1.4), (16.3, -1.4), (16.3, -2.6), (-16.3, -2.6)], TOP+.74, HEDGE)]
    return out

# Openings of brick with a bent head.
def arches(x0, x1, y0, y1, holes, mat, z=0., deep=.4, ring_="brick#6e4434"):
    """A wall with arched openings, (left, right, foot, head, rise), whose heads are turned in bricks on edge."""
    lines_ = [arch(a, b, c, d, rise, 8) for a, b, c, d, rise in holes]; out = sheet(rect(x0, x1, y0, y1), lines_, mat, z, deep); heads = []
    for l, (a, b, c, d, rise) in zip(lines_, holes):
        half = (b-a)/2; big = (half*half+rise*rise)/(2*rise); top = l[2:]; far = [((a+b)/2+(x-(a+b)/2)*(big+.42)/big, d-big+(y-d+big)*(big+.42)/big) for x, y in top]
        heads += [[(*top[i+1], z+.03), (*top[i], z+.03), (*far[i], z+.03), (*far[i+1], z+.03)] for i in range(len(top)-1)]+[[(*far[i+1], z+.03), (*far[i], z+.03), (*far[i], z), (*far[i+1], z)] for i in range(len(top)-1)]
    return out+[_part(heads, ring_)]

def in_arch(hole, z, kind, mat=FRAME, cols=4, door=False, high=3.1):
    """What fills one: a front of glass with a rail where the arch springs, all of it one room."""
    a, b, c, d, rise = hole; w, m = b-a, (a+b)/2; wall = Wall("own", w, kind, cell=(w, d-c), foot=c, on=(0, 1, 0, 1)); l = arch(a, b, c, d, rise, 8)
    out = [pane([(x-m, y) for x, y in l], wall, 0., kind).move(m, 0, z-.05)]; half = w/2; big = (half*half+rise*rise)/(2*rise); at = lambda x: d-big+math.sqrt(max(0, big*big-(x-m)**2))
    for i in range(1, cols): x = a+w*i/cols; out += lines([x], c, at(x)+.02, z-.05, .07, .10, mat)
    out += [block(a, b, high, high+.09, z-.05, z+.06, mat), block(a, b, c, c+.10, z-.05, z+.05, mat), block(a, a+.07, c, d-rise, z-.05, z+.05, mat), block(b-.07, b, c, d-rise, z-.05, z+.05, mat)]
    out += [face(a, b, LOW_, c+.02, z+.055, STONE)]
    if door: out += doors(m-w/cols/2 if cols % 2 else m-w/cols, m+w/cols/2 if cols % 2 else m+w/cols, c, 2.5, z, mat)+[block(a, b, 2.5, 2.58, z-.05, z+.05, mat)]
    return out

def wall_lamp(x, y, z, mat="steel#b08d57"):
    """A cylinder on a wall that is lit above and below."""
    return fine([cyl((x, y-.20, z+.11), (x, y+.20, z+.11), .06, mat, sides=10, bevel=0), block(x-.03, x+.03, y-.05, y+.05, z, z+.08, mat), _cyl((x, y-.215, z+.11), (x, y-.203, z+.11), .05, "lamp", None, 8, 0), _cyl((x, y+.203, z+.11), (x, y+.215, z+.11), .05, "lamp", None, 8, 0)])

@prop
def mid_10():
    """Piers of brick with deep windows between, arches over the pavement, and two floors that stand back behind a garden."""
    W, D, STEP, TOP, Z = 32.6, 28.8, 31.6, 39.2, -14.75; WALL, STRING_ = "brick:wall", "ashlar#cbc4b2"; out = []
    for e in edges(plan_(W, D, 0, Z)):
        wall = _ribbon(e.long); n = wall.bays//2; w = e.long/n; L = e.long/2; front = e.turn == 0; back = abs(e.turn) > 170
        real = 0 if back else 7 if front else 1
        parts = (cells(wall, 2, 0, real, .44, WALL+"#d6d2ce", "RIBBON", .26, sill_mat=STRING_) if real else [])+([drawn_(L, 5+3.8*real, STEP, "RIBBON")] if real < 7 else [])
        for i in range(n+1):
            x = max(-L+.07, min(L-.07, -L+w*i)); low = LOW_ if not front or i % 2 == 0 else 4.7
            parts += [post(x-.42, x+.42, low, STEP+.8, -.02, .35, WALL)]
        # Bands of bricks on end over each window, and the floor's line in the second and the fifth.
        parts += fine([face(-L, L, 5+3.8*j-.33, 5+3.8*j-.05, .012, WALL+"#b9aaa2") for j in range(1, real)])
        parts += [block(-L-.6, L+.6, y-a, y+b, -.1, .55, STRING_, .03) for y, a, b in ((4.8, .25, .25), (STEP+.05, .25, .25))]+fine([block(-L-.45, L+.45, y-.09, y+.09, 0, .42, STRING_) for y in (12.5, 23.9)])
        if front:
            hole = [(-L+w*2*i+.62, -L+w*2*(i+1)-.62, 0., 4.12, .95) for i in range(5)]
            parts += arches(-L, L, LOW_, 4.7, hole, WALL, ring_=WALL+"#b9aaa2")
            parts += [p for i, k in enumerate(("shop", "shop", "lobby", "cafe", "cafe")) for p in in_arch(hole[i], -.36, k, FRAME if i != 2 else GOLD, 4, i in (1, 2, 3))]
            for i in (0, 1, 3, 4): parts += awning(hole[i][0]+.05, hole[i][1]-.05, 3.35, .02, 1.45, .55, ("render:accent", "render#e9e3d4") if i < 2 else ("render#4f6b54", "render#e9e3d4"), wide=.45)
            parts += canopy(hole[2][0]-.3, hole[2][1]+.3, 3.22, .0, 1.7, .16, GOLD, SOFFIT, rods=(hole[2][0]+.1, hole[2][1]-.1), every=1.8)+[sign("Reception", -1.5, 1.5, 3.23, 3.55, 1.71, GOLD)]
            for i in range(6): parts += wall_lamp(max(-L+.1, min(L-.1, -L+w*2*i)), 2.75, .35)
            parts += [sign("shop", hole[0][0]+.8, hole[0][1]-.8, 4.24, 4.60, .035, WALL+"#5a5a5a")]
        elif back: parts += fine([_part([[(-L, LOW_, .0), (L, LOW_, 0), (L, 5, 0), (-L, 5, 0)]], WALL)])+coarse([drawn_(L, LOW_, 5, "RIBBON")])+moved(back_doors(-1.6, .0, 2.4), 0)+moved(back_doors(8.2, .0, 2.4), 0)
        else:
            holes = [(-L+w*i+.60, -L+w*(i+1)-.60, .75, 3.9) for i in range(n)]; own = Wall("own", e.long, "office", cell=(w, 4.4), foot=0., on=(0, 1, 0, 1))
            parts += fine(opening(-L, L, LOW_, 5, holes, WALL, 0., .3))+fine([p for h in holes for p in [pane(rect(*h), own, -.28, "office" if h[0] < 0 else "cafe"), ring(*h, -.24, .07, FRAME), block(h[0]-.05, h[1]+.05, h[2]-.12, h[2], -.28, .06, STRING_)]+lines([(h[0]+h[1])/2], h[2], h[3], -.28, .07, .07, FRAME)[:1]])+coarse([drawn_(L, LOW_, 5, "RIBBON")])
        parts += [block(-L, L, LOW_, .42, -.05, .06, "granite#6d6a65")] if not front else []
        out += e.put(parts)
    # The garden on the setback, and what stands on the roof.
    out += [lid([(-16.3, -.4), (16.3, -.4), (16.3, -29.1), (-16.3, -29.1)], STEP+.10, "boards#a08a6e")]+parapet(-16.62, 16.62, -29.48, -.02, STEP+.3, .75, WALL, "ashlar#cbc4b2")
    for e in edges(plan_(26, 22.4, 0, -15.75)): out += [drawn(e, STEP, TOP, "RIBBON")]+fine(e.put(lines([-e.long/2+6.5*i for i in range(5)], STEP, TOP, 0, .5, .16, WALL)[:1]))
    out += [block(-13.4, 13.4, TOP-.2, TOP+.4, -27.35, -4.15, STRING_), lid([(-13, -4.6), (13, -4.6), (13, -26.9), (-13, -26.9)], TOP+.42, "felt")]
    for i in range(4): out += tree(-13.5+9.*i, STEP+.3, -2.4, 2.8, 1.05, i, False)
    out += [block(-15.8, 15.8, STEP+.1, STEP+.75, -3.0, -1.6, "concrete#8d8a82"), lid([(-15.7, -1.7), (15.7, -1.7), (15.7, -2.9), (-15.7, -2.9)], STEP+.77, HEDGE), block(6.4, 12.4, TOP, TOP+4.6, -20, -12, WALL), block(6.3, 12.5, TOP+4.5, TOP+4.75, -20.1, -11.9, STRING_)]
    out += swap(round_(-5, -17, TOP+1.6, TOP+5.2, 2.3, "boards#7d5f45", 24), round_(-5, -17, TOP+1.6, TOP+5.2, 2.3, "boards#7d5f45", 10))+[_cyl((-5, TOP+5.2, -17), (-5, TOP+6.5, -17), 2.55, "enamel#4a4f52", .08, 12, 0)]
    out += fine([_cyl((-5+1.7*x, TOP+.3, -17+1.7*z), (-5+1.7*x, TOP+1.6, -17+1.7*z), .1, "enamel#4a4f52", None, 5, 0) for x in (-1, 1) for z in (-1, 1)]+[ledge([(-5+2.33*math.cos(-a*math.tau/16), -17+2.33*math.sin(-a*math.tau/16)) for a in range(16)], TOP+y, TOP+y+.07, "enamel#4a4f52")[0] for y in (2.1, 3.3, 4.6)])
    return out

def fins_(plan):
    """Where a wall of glass has its fins: at every other mullion of a plan's longer sides and at each corner, with the way each looks."""
    out = []
    for e in edges(plan):
        bays = max(1, int(e.long/1.6+.5)); each = 2 if bays > 3 else 1
        out += [(e, -e.long/2+e.long*k/bays) for k in range(0, bays, each)]
    return out

@prop
def mid_14():
    """Glass behind bronze fins over a garden that is open to the street, and under that a lobby, a shop and somewhere to eat."""
    TOP, Z = 53.9, -15.7; plan = plan_(33, 30, 0, Z, 5, 3); out = []; z = -1.6; e14 = 15.6
    # The street: piers of stone, glass between.
    a, b = -5., 5.
    out += [post(x-.35, x+.35, LOW_, 4.55, z-.35, z+.12, STONE, .015) for x in (-15.25, a, b, 15.25)]
    out += shop(-14.9, a-.35, 4.35, z, 4, 2, "joinery:accent", .60)+glazed(b+.35, 14.9, 0., 3.75, z, "cafe", OAK, 4, 2.45, 1)+[block(b+.35, 14.9, 3.75, 4.35, z-.06, z+.08, OAK), sign("Garden Restaurant", b+.9, 14.3, 3.80, 4.30, z+.085, OAK)]
    out += glazed(a+.35, b-.35, 0., 4.35, z, "lobby", BRONZE, 5, 2.7)+revolving(-1.6, z, mat=BRONZE)+doors(.95, 2.75, 0., 2.7, z, BRONZE, GOLD)+[block(-15.6, 15.6, 4.35, 4.58, z-.3, z+.05, BRONZE)]
    out += canopy(-4.4, 4.4, 3.42, z, .55, .24, BRONZE, SOFFIT, rods=(-3.9, 3.9))+[sign("Reception", -2.2, 2.2, 3.44, 3.64, .556, BRONZE)]
    out += shading(block(-16.6, 16.6, 4.60, 5.15, -31, 0, PALE, .03))+soffit(-15.6, 15.6, 4.585, z+.1, -.12, "concrete#c4c1ba", 2.6)
    for x, turn in ((15.6, 90), (-15.6, -90)): out += moved(flank(28.4, 4.6, mat=STONE), x, 0, -15.8, turn)
    out += moved(flank(31.2, 4.6, mat="concrete#a9a59c", skip=[(4, 0), (5, 0), (6, 0)])+back_doors(-.4), 0, 0, -30, 180)
    # The garden: columns, planting along the edge, a hall of glass set back, and a warm ceiling over all of it.
    out += [lid([(-16.5, -.1), (16.5, -.1), (16.5, -30.9), (-16.5, -30.9)], 5.17, "boards#a08a6e")]+[round_(x, -3.4, 5.15, 10.6, .45, PALE, 20) for x in (-13.4, -4.5, 4.5, 13.4)]+[round_(s*14.2, k, 5.15, 10.6, .45, PALE, 16) for s in (-1, 1) for k in (-12, -21, -28)]
    out += [face(-11.2, 11.2, 5.15, 10.6, -4.5, "@CURTAIN")]+moved([face(-11.2, 11.2, 5.15, 10.6, 0, "@CURTAIN"), face(-11.2, 11.2, 5.15, 10.6, 22.4, "@CURTAIN"), face(-11.2, 11.2, 5.15, 10.6, 0, "@CURTAIN")][:1], 11.2, 0, -15.7, 90)+moved([face(-11.2, 11.2, 5.15, 10.6, 0, "@CURTAIN")], -11.2, 0, -15.7, -90)+moved([face(-11.2, 11.2, 5.15, 10.6, 0, "@CURTAIN")], 0, 0, -26.9, 180)
    out += [block(-16.3, 16.3, 5.15, 5.75, -1.5, -.35, "concrete#8d8a82")]+coarse([block(-16.1, 16.1, 5.7, 6.1, -1.35, -.5, HEDGE)])
    out += fine([bush(-15.8+1.05*i, 5.62, -.95+.12*(i % 3-1), .42+.08*(i*7 % 3), i, ["leaves#5c7f3a", "leaves#7c9450", "leaves#4f7040"][i % 3], 10) for i in range(31)])+fine([grass(-16.2, 16.2, -.55, -.32, 5.6, 150, .7, "leaves#7c9450", 3)])
    for i in range(6): out += tree(-14.5+5.8*i, 5.15, -1.9 if i % 2 else -2.6, 4.7, 1.5, i, i in (1, 4))
    out += [lid(plan_(32.6, 29.6, 0, Z, 5, 3), 10.58, SOFFIT, True)]+[spot(x, 10.565, k, .14) for x in (-12, -6, 0, 6, 12) for k in (-2.2, -3.9)]
    # The glass above, its fins, and over the roof only those.
    for e in edges(plan): out += [drawn(e, 11, TOP, "CURTAIN")]
    for y in (10.6, TOP-.3): out += ledge(plan_(33.6, 30.6, 0, Z, 5.3, 3), y, y+.6, BRONZE, under=SOFFIT if y < 12 else BRONZE)
    for e, x in fins_(plan): out += e.put(_part([[(x-.09, 11, 0), (x-.09, 11, .5), (x-.09, TOP+3.2, .5), (x-.09, TOP+3.2, 0)], [(x-.09, 11, .5), (x+.09, 11, .5), (x+.09, TOP+3.2, .5), (x-.09, TOP+3.2, .5)], [(x+.09, 11, .5), (x+.09, 11, 0), (x+.09, TOP+3.2, 0), (x+.09, TOP+3.2, .5)], [(x+.09, TOP, 0), (x-.09, TOP, 0), (x-.09, TOP+3.2, 0), (x+.09, TOP+3.2, 0)]], BRONZE, Y, 20.))
    for e in edges(plan):
        if e.long > 5: out += fine(e.put([block(-e.long/2, e.long/2, 11+3.9*j-.05, 11+3.9*j+.05, 0, .20, BRONZE) for j in range(1, 11)]))
    out += [lid(plan, TOP+.1, "felt")]+screen(-9, 9, -23, -9, TOP, TOP+2.8)+[ledge(plan_(33.4, 30.4, 0, Z, 5.2, 3), TOP+3.0, TOP+3.2, BRONZE)[0]]
    return out

# ---- towers, their curtain walls 3.9 m to a floor from 11 m up

def hall(x0, x1, z, n, mat=FRAME, high=4.4, over=0., door=None, lights=4, kind="lobby", fin=.22):
    """A tall lobby in `n` rooms along its front, posts of glass's own depth between, and over them a second row up to `over` that is drawn as
    coated glass. `door` is which room has the doors."""
    out = []; w = (x1-x0)/n
    for i in range(n):
        a = x0+w*i; out += glazed(a, a+w, 0., high, z, kind, mat, lights, 2.7)
        if door is not None and i in (door if isinstance(door, (list, tuple)) else (door,)): m = a+w/2; out += doors(m-w/lights+.04, m+w/lights-.04, 0., 2.7, z, mat, GOLD)
    out += [block(x0, x1, high, high+.35, z-.1, z+.16, mat)]
    if over:
        k = max(1, round((x1-x0)/1.6)); wall = Wall("own", x1-x0, kind, cell=((x1-x0)/n, over-high), foot=high, on=(0, 1, 0, 1)); out += [pane(rect(-(x1-x0)/2, (x1-x0)/2, high+.35, over), wall, 0.).move((x0+x1)/2, 0, z-.05)]
        out += lines([x0+(x1-x0)*i/k for i in range(1, k)], high+.35, over, z-.05, .06, .14, mat)
    return out+lines([x0+w*i for i in range(1, n)], 0., over or high, z, .10, fin, mat)

def foot(L, high, rows, mat="enamel#4c5357", base=.45):
    """What stands out from a drawn wall of glass at the pavement's height: its posts, its rails, and a kerb of stone."""
    n = max(1, int(2*L/1.6+.5)); return fine(lines([-L+2*L*i/n for i in range(n+1)], 0., high, 0, .08, .13, mat)[:1], [block(-L, L, y-.06, y+.06, 0, .11, mat) for y in rows], block(-L-.06, L+.06, LOW_, base, -.05, .18, "granite#6d6a65"))

def mullions(plan, y0, y1, floor=3.9, foot=11., mat="enamel#4c5357", ledge_=.16):
    """The frame of a curtain wall as it stands out from its glass, for the storeys that are seen from the pavement."""
    out = []
    for e in edges(plan):
        n = max(1, int(e.long/1.6+.5)); L = e.long/2; j = math.ceil((y0-foot)/floor)
        parts = lines([-L+e.long*i/n for i in range(n+1)], y0, y1, 0, .07, .13, mat)[:1]
        while foot+j*floor < y1+.1: parts += [block(-L, L, foot+j*floor-.06, foot+j*floor+.06, 0, ledge_, mat)]; j += 1
        out += e.put(parts)
    return fine(out)

def mast(x, y, z, high, r=.45):
    out = [round_(x, z, y, y+high, r, "enamel#d0d0cc", 10, 6, r*.3), box((.7, .7, .7), (x, y+high+.35, z), "beacon", bevel=0)]
    return out+fine([_cyl((x, y+high*k, z), (x, y+high*k+.12, z), r*(1.5-k), "enamel#8d9193", None, 10, 0) for k in (.25, .5, .75)])

def bed(x0, x1, z0, z1, seed=0, trees=1, seat=.45, mat="granite#a5a29b", high=.52):
    """A raised bed on a plaza, with a bench along the side to the street and a tree or two."""
    out = planter(x0, x1, z0, z1, high, mat, seed=seed, seat=seat)
    for i in range(trees): out += tree(x0+(x1-x0)*(i+.5)/trees, high-.05, (z0+z1)/2, 4.6, 1.45, seed+i)
    return out

def lawn(x0, x1, z0, z1, seed=0, high=.44):
    """A raised lawn in a kerb of stone that is as high as a seat, flowers along its edges, trees on it and a bench to each long side."""
    t = .34; w = random.Random(seed); out = [block(x0, x1, LOW_, high, z1-t, z1, STONE, .02), block(x0, x1, LOW_, high, z0, z0+t, STONE, .02), block(x0, x0+t, LOW_, high, z0+t, z1-t, STONE), block(x1-t, x1, LOW_, high, z0+t, z1-t, STONE), lid([(x0+t, z1-t), (x1-t, z1-t), (x1-t, z0+t), (x0+t, z0+t)], high-.05, LAWN)]
    for z in (z0+t+.35, z1-t-.35):
        n = round((x1-x0-1)/.62); out += fine([bush(x0+.6+(x1-x0-1.2)*i/(n-1), high-.10, z, w.uniform(.20, .30), seed+i, w.choice([HEDGE, "leaves#7c9450", "leaves#a65a72", "leaves#c9a04a", "leaves#8f7fae"]), 12) for i in range(n)], grass(x0+.4, x1-.4, z-.25, z+.25, high-.06, 130, .5, seed=seed))+coarse([block(x0+.45, x1-.45, high-.06, high+.28, z-.25, z+.25, HEDGE)])
    m = (x0+x1)/2; out += [box((2.2, .05, .30), (m, high+.03, z1-t/2), "boards#a37c52", bevel=.008, segments=1), box((2.2, .05, .30), (m, high+.03, z0+t/2), "boards#a37c52", bevel=.008, segments=1)]
    return out+tree(x0+(x1-x0)*.27, high-.05, (z0+z1)/2+.3, 5.2, 1.8, seed)+tree(x0+(x1-x0)*.75, high-.05, (z0+z1)/2-.3, 4.2, 1.4, seed+1)

@prop
def tower_a():
    """Two slabs of glass either side of a core of concrete, over a plaza, and a garden on the lower one's roof."""
    LOW, TALL = 77.3, 104.6; CORE = "concrete#c3bfb5"; out = []; z = -13.
    # The core, cast in lifts between boards.
    out += [e.put(face(-e.long/2, e.long/2, LOW_, 110, 0, CORE))[0] for e in edges(plan_(6, 26, 0, -21.6))]+[lid(plan_(6, 26, 0, -21.6), 110, CORE)]
    front = edges(plan_(6, 26, 0, -21.6))[0]; out += fine(front.put([face(-3, 3, y-.02, y+.02, .008, "concrete#6f6c66") for y in [3.9*k for k in range(1, 28)]]+[_cyl((x, 3.9*k+1.95, .003), (x, 3.9*k+1.95, .012), .05, "concrete#6f6c66", None, 6, 0) for k in range(0, 4) for x in (-2, 0, 2)]))
    out += [sign("Harbour Exchange", -2.7, 2.7, 5.35, 5.90, -8.57, CORE)]+fine([block(-2.2, 2.2, 0, 2.9, -8.62, -8.50, OAK), block(-1.9, 1.9, .5, 2.3, -8.50, -8.46, "enamel#2b2f33")])
    # The lobby under the slabs, on either side of it.
    for a, b, d in ((-16., -3., 1), (3., 16., 0)): out += hall(a, b, z, 2, BRONZE, 4.4, 8.8, None)
    out += revolving(-9.5, z, mat=BRONZE)+revolving(9.5, z, mat=BRONZE)+[face(-16, 16, 8.8, 11, z, SPANDREL)]
    for s in (-1, 1): out += canopy(min(s*13.5, s*5.5), max(s*13.5, s*5.5), 4.42, z, z+3.6, .30, BRONZE, SOFFIT, rods=(s*13., s*6.))
    for a, b in (((16, -13), (16, -35)), ((16, -35), (-16, -35)), ((-16, -35), (-16, -13))): out += Edge(a, b).put(drawn_(Edge(a, b).long/2, LOW_, 11, "CURTAIN"), foot(Edge(a, b).long/2, 8.8, (.88, 4.6, 8.8)))
    out += moved(back_doors(6, .03, 4., 3.6), 0, 0, -35, 180)
    for x0, z0, top in ((-19., -37.2, LOW), (3., -33.2, TALL)):
        c, z1 = x0+8, z0+28.8; plan = plan_(16, 28.8, c, z0+14.4)
        out += [drawn(e, 11, top, "CURTAIN") for e in edges(plan)]+mullions(plan, 11, 38.3)+[lid(plan, top+.05, "felt" if top == TALL else LAWN)]
        out += [_part([[(x0-.3, 10.18, z0-.4), (x0+16.3, 10.18, z0-.4), (x0+16.3, 10.18, z1+.4), (x0-.3, 10.18, z1+.4)]], SOFFIT, X)]+[spot(x0+2+4*i, 10.165, z1-1.2-3.2*j, .13) for i in range(4) for j in range(3 if top == TALL else 2)]
        for y in (10.2, top-.2): out += [block(x0-.4, x0+16.4, y, y+1., k, k+.8, PALE) for k in (z0-.5, z1-.3)]+[block(k, k+.8, y, y+1., z0+.3, z1-.3, PALE) for k in (x0-.4, x0+15.6)]
        for x in (x0-.4, x0+15.6):
            for k in (z0-.7, z1-.3): out += [block(x, x+.8, 10.2, top+2.8, k, k+1., PALE)]
        out += fine([block(x0+1.6*i-.05, x0+1.6*i+.05, 11, top, z1, z1+.34, PALE) for i in range(2, 10, 2)])
        for x in (x0+1.2, x0+14.8): out += [round_(x, z1-1.6, .28, 10.2, .55, PALE, 28), round_(x, z1-1.6, LOW_, .30, .62, "granite#5f5d59", 28)]+fine([_cyl((x, y, z1-1.6), (x, y+.03, z1-1.6), .556, "enamel#6b7074", None, 28, 0) for y in (3.4, 6.8)])
    for i, (x, k) in enumerate(((-16.6, -12.), (-11., -11.), (-6., -13.), (-15., -20.), (-7., -22.), (-16., -29.), (-10., -33.), (-5.4, -30.))): out += tree(x, LOW, k, 4.6, 1.9, i, False)
    out += screen(5.4, 16.6, -29, -9, TALL, TALL+3.6)+mast(0, 110, -14, 13)
    return out+bed(-17., -7., -3.5, -1.95, 3, 2)+bed(7., 17., -3.5, -1.95, 5, 2)

@prop
def tower_b():
    """Round at its corners and banded in white, two gardens in the sky, on a base of shops as round as it is."""
    y = lambda k: 5+3.8*k; out = []; base = plan_(40, 37, 0, -20, 7, 3); z = -1.5
    for e in edges(base):
        front = e.turn == 0 and e.long > 20; L = e.long/2; side = abs(e.turn) < 80 and not front
        if front:
            parts = shop(-13, -4.6, 4.35, 0, 4, 1, "joinery:accent", .60)+hall(-4.4, 4.4, 0, 1, GOLD, 4.2, 0, None, 6)+glazed(4.6, 13, 0., 4.35, 0, "cafe", OAK, 4, 2.5, 2)+[post(x-.2, x+.2, LOW_, 4.55, -.2, .14, STONE) for x in (-13, -4.6, 4.6, 13)]
            parts += revolving(0, 0, mat=GOLD)
        elif side: parts = glazed(-L, L, 0., 4.35, 0, "cafe" if e.mid[0] > 0 else "shop", FRAME, 2, 2.5)+[block(-L, L, 0, .40, -.04, .06, STONE)]
        else: parts = [drawn_(L, LOW_, 4.6, "RIBBON")]+foot(L, 4.4, (.4, 4.))+([p for p in back_doors(-6, .03, 4., 3.6)] if abs(e.turn) > 170 and e.long > 20 else [])
        out += e.put(parts, drawn_(L, 5, y(1), "RIBBON"), fine([block(-L, L, y0, y0+.08, 0, .10, PALE) for y0 in (6.10, 8.30)]))
    out += ledge(plan_(41.2, 38.2, 0, -20, 7.6, 3), 4.5, 5.16, PALE, under="concrete#c4c1ba")+ledge(plan_(40.5, 37.5, 0, -20, 7.25, 3), y(1)-.2, y(1)+.35, PALE, LAWN)
    out += [spot(-12+3*i, 4.485, -1.05, .10) for i in range(9)]
    # Over the doors a disc of white, lined with wood, that carries the name.
    disc = [(3.9*math.cos(-math.tau*i/28), -1.2+2.1*math.sin(-math.tau*i/28)) for i in range(28)]; out += ledge(disc, 3.62, 3.98, PALE, under=SOFFIT)+[spot(x, 3.6, -.55, .09) for x in (-2.4, -.8, .8, 2.4)]+[block(-2.1, 2.1, 3.97, 4.56, .56, .64, PALE, .01), sign("Tycho House", -2., 2., 4.10, 4.50, .645, PALE)]
    inner = plan_(23, 23, 0, -21, 4, 1); out += [drawn(e, y(1), y(31), "RIBBON") for e in edges(inner)]
    whole, lip = plan_(31, 31, 0, -21, 7.5, 4), plan_(32.2, 32.2, 0, -21, 8.1, 4)
    for lo, hi in ((2, 10), (12, 21), (23, 31)):
        out += [drawn(e, y(lo), y(hi), "RIBBON") for e in edges(whole)]
        for at, top in ((y(lo)-.55, PALE), (y(hi)-.1, LAWN)): out += ledge(lip, at, at+.65, PALE, top, SOFFIT if top == PALE else PALE)
        for k in range(lo+1, hi): out += fine(ledge(plan_(31.9, 31.9, 0, -21, 7.95, 4), y(k)-.10, y(k)+.12, PALE)) if k < 10 else fine([ledge(plan_(31.7, 31.7, 0, -21, 7.85, 4), y(k)-.10, y(k)+.12, PALE)[0]])
    out += [round_(12.4*math.cos(a), -21+12.4*math.sin(a), y(lo), y(lo+hi), .38, PALE, 14, 6) for lo, hi in ((1, 1), (10, 2), (21, 2)) for a in [math.tau*(k+.5)/8 for k in range(8)]]
    n = 0
    for at in (y(10), y(21)):
        for k in range(8): a = math.tau*(k+.5)/8+.2; n += 1; out += tree(13.4*math.cos(a), at+.5, -21+13.4*math.sin(a), 5.2, 1.7, n, False)
        out += fine([_part([[(14.9*math.cos(math.tau*i/24), at+.55, -21+14.9*math.sin(math.tau*i/24)), (14.9*math.cos(math.tau*(i+1)/24), at+.55, -21+14.9*math.sin(math.tau*(i+1)/24)), (14.9*math.cos(math.tau*(i+1)/24), at+1.6, -21+14.9*math.sin(math.tau*(i+1)/24)), (14.9*math.cos(math.tau*i/24), at+1.6, -21+14.9*math.sin(math.tau*i/24))][::-1] for i in range(24)], "glass")])
    for k in range(6): out += tree(-15+6*k, y(1)+.3, -4.6 if k % 5 else -7, 4., 1.5, 40+k, k in (1, 2, 3, 4))
    crown = plan_(26, 26, 0, -21, 6, 3); out += [e.put(face(-e.long/2, e.long/2, y(31), y(31)+5, 0, "@PANEL#c8c6bf"))[0] for e in edges(crown)]+[lid(crown, y(31)+4.6, "felt")]
    return out+mast(4, y(31)+5, -23, 9)

def between(a, b, t): return [(p[0]+(q[0]-p[0])*t, p[1]+(q[1]-p[1])*t) for p, q in zip(a, b)]
def leaning(low, high, y0, y1, of):
    """Walls from one plan to another over it, each one piece so that its windows run on."""
    out = []
    for i in range(len(low)):
        j = (i+1) % len(low); out.append(_part([[(low[i][0], y0, low[i][1]), (low[j][0], y0, low[j][1]), (high[j][0], y1, high[j][1]), (high[i][0], y1, high[i][1])]], of))
    return out

@prop
def tower_c():
    """A square that is cut at its corners the more the higher it goes, eight long facets of glass that meet in thin bright edges."""
    TOP = 159.2; low, high = plan_(33, 33, 0, -20, 3), plan_(25, 25, 0, -20, 9); out = []; at = lambda y: between(low, high, (y+1.5)/(TOP+1.5)); z = -3.52
    walls = leaning(at(LOW_), high, LOW_, TOP, "@CURTAIN"); mid = at(8.8); walls[1] = leaning(mid, high, 8.8, TOP, "@CURTAIN")[1]; out += walls+[lid(high, TOP, "felt")]
    # The front is open to the street for two storeys: a lobby behind tall lights, a stone portal round the doors.
    out += hall(-13.4, 13.4, z, 4, FRAME, 4.4, 8.8, None)+[block(-13.6, 13.6, 8.75, 9.0, z-.3, z+.12, FRAME)]+revolving(-2.1, z, mat=GOLD)+revolving(2.1, z, mat=GOLD)
    out += [post(x-.35, x+.35, LOW_, 5.4, z-.2, z+.9, STONE, .02) for x in (-9., 9.)]+canopy(-9, 9, 5.4, -3.8, -.4, .45, PALE, SOFFIT, rods=(-8, -2.7, 2.7, 8))+[sign("Apogee Tower", -3.4, 3.4, 5.44, 5.82, -.395, PALE)]
    for i, e in enumerate(edges(at(.5))):
        if i != 1: out += e.put(foot(e.long/2-.1, 8.8, (.88, 4.6, 8.8)))
    # Thin edges up the corners, and the frame of the glass as far up as it is seen well.
    for p, q in zip(plan_(33.3, 33.3, 0, -20, 3.1), plan_(25.3, 25.3, 0, -20, 9.1)):
        a, b = Vector((p[0], LOW_, p[1])), Vector((q[0], TOP+1.4, q[1])); o = Vector((p[0], 0, p[1]+20)).normalized(); s = Vector((o.z, 0, -o.x))*.28
        out += [_part([[tuple(a+s), tuple(a+o*.4), tuple(b+o*.4), tuple(b+s)][::-1], [tuple(a+o*.4), tuple(a-s), tuple(b-s), tuple(b+o*.4)][::-1]], PALE, Y, 20.)]
    for j in range(0, 8): y = 11+3.9*j; out += fine([ledge(at(y), y-.05, y+.07, "enamel#4c5357")[0].turn(0)] if j == 0 else [])+fine([_part([[(a[0]*1.008, y-.06, -20+(a[1]+20)*1.008), (b[0]*1.008, y-.06, -20+(b[1]+20)*1.008), (b[0]*1.008, y+.06, -20+(b[1]+20)*1.008), (a[0]*1.008, y+.06, -20+(a[1]+20)*1.008)] for a, b in zip(at(y), at(y)[1:]+at(y)[:1])], "enamel#4c5357")])
    return out+mast(0, TOP, -20, 27, 1.)+moved(back_doors(-6, .05, 4., 3.6), 0, 0, -36.48, 180)+bed(-13., -9.6, -2.7, -1.2, 2, 1, .42)+bed(9.6, 13., -2.7, -1.2, 4, 1, .42)

def half_(x): return 3.4+7.2*(1-(x/18)**2)
def crest(x): return 171+8*x/18
@prop
def tower_d():
    """A lens between two white blades, its top cut on the slant, over two storeys of shops with a garden for a roof."""
    Z, DECK, N = -21., 8.2, 8; out = []; z = -1.6
    piers = [-19.7, -9.9, -1., 9., 19.7]
    out += [post(x-.3, x+.3, LOW_, DECK-.25, z-.35, z+.16, STONE, .015) for x in piers]
    out += shop(-19.4, -10.2, 3.80, z, 5, 2, "joinery:accent", .58)+glazed(-9.6, -1.3, 0., 3.8, z, "cafe", OAK, 4, 2.45, 1)+hall(-.7, 8.7, z, 1, GOLD, 3.8, 0, None, 6)+revolving(2.4, z, mat=GOLD)+doors(5.2, 7.2, 0., 2.7, z, GOLD, GOLD)+glazed(9.3, 19.4, 0., 3.8, z, "library", FRAME, 5, 2.45, 2)
    for a, b, k in ((-19.4, -10.2, "cafe"), (-9.6, -1.3, "cafe"), (-.7, 8.7, "lobby"), (9.3, 19.4, "library")): out += glazed(a, b, 4.55, 7.75, z, k, FRAME, 5)+fine(rail((a, 4.28, z+.55), (b, 4.28, z+.55), 1.0, "enamel#4a4f52", .16))
    out += shading(block(-20.5, 20.5, 3.85, 4.25, -39.5, 0, PALE, .03))+soffit(-19.7, 19.7, 3.835, z+.1, -.15, SOFFIT, 2.4)+[sign("Kepler Place", .6, 7.4, 3.865, 4.235, .012, PALE)]
    out += [block(-20.3, 20.3, DECK-.25, DECK+.30, -39.3, -1.3, PALE, .02), lid([(-19.8, -1.8), (19.8, -1.8), (19.8, -38.8), (-19.8, -38.8)], DECK+.33, LAWN), block(-20, 20, 7.75, 7.95, z-.2, z+.02, STONE)]
    for x, turn in ((20, 90), (-20, -90)): out += moved(flank(37.4, DECK-.25, mat=STONE, floors=2), x, 0, -20.3, turn)
    out += moved(flank(40, DECK-.25, mat="concrete#a9a59c", floors=2, skip=[(5, 0), (6, 0), (7, 0), (8, 0)])+back_doors(-.6, 0, 4.), 0, 0, -39, 180)
    # The lens.
    xs = [-18+36*i/N for i in range(N+1)]; plan = [(x, Z+half_(x)) for x in xs]+[(-x, Z-half_(x)) for x in xs]; tops = [crest(x) for x in xs]+[crest(-x) for x in xs]
    for i in range(len(plan)):
        j = (i+1) % len(plan); p, q = plan[i], plan[j]; out.append(_part([[(p[0], DECK, p[1]), (q[0], DECK, q[1]), (q[0], tops[j], q[1]), (p[0], tops[i], p[1])]], "@CURTAIN"))
    out += [_part([[(x, y, k) for (x, k), y in zip(plan, tops)]], "felt")]
    for x in xs[1:-1]: out += [block(x-.17, x+.17, DECK, crest(x)+1.2, k, k+.6, PALE) for k in (Z-half_(x)-.45, Z+half_(x)-.15)]
    for x in (-18.9, 18.): out += [block(x, x+.9, DECK, crest(x)+4, Z-4.9, Z+4.9, PALE)]+fine([block(x-.012, x+.912, 11+3.9*j-.03, 11+3.9*j+.03, Z-4.915, Z+4.915, "enamel#8f918d") for j in range(0, 8)])
    for e in edges(plan[:N+1]+plan[N+1:]):
        if e.long < 6.5: out += fine(e.put([block(-e.long/2, e.long/2, 11+3.9*j-.06, 11+3.9*j+.06, 0, .16, "enamel#4c5357") for j in range(0, 8)]+lines([-e.long/2+e.long*i/3 for i in (1, 2)], DECK, 42.2, 0, .06, .12, "enamel#4c5357")[:1]))
    # Its garden: trees, a pergola, seats among the planting.
    for k in range(9): out += tree(-17.6+4.4*k, DECK+.3, -5.2 if k in (0, 1, 7, 8) else -4., 4.2, 1.5, k, k in (1, 2, 6, 7))
    for k in range(6): out += tree(-17+6.8*k, DECK+.3, -36., 4.6, 1.7, 20+k, False)
    out += [block(-19.6, 19.6, DECK+.3, DECK+.85, -2.5, -1.75, "concrete#8d8a82")]+coarse([block(-19.4, 19.4, DECK+.8, DECK+1.2, -2.4, -1.85, HEDGE)])+fine([bush(-19.1+1.12*i, DECK+.72, -2.12, .40+.07*(i*5 % 3), i, ["leaves#5c7f3a", "leaves#7c9450", "leaves#4f7040"][i % 3], 12) for i in range(35)])
    return out+mast(15, 177, Z, 14)

def stacks(): return eval(re.search(r"const STACKS := (.*)", (HERE/"../../sim/expedition/town_centre.gd").read_text()).group(1))
@prop
def tower_e():
    """Timber and glass in stacks that stand out over one another, and a garden wherever one steps back."""
    out = []; rows = stacks(); LARCH, PALE_ = "joinery#8a5f3c", PALE; z = -4.
    for i, (lo, hi, w, d, x, k) in enumerate(rows):
        y0, y1 = .2+3.9*lo, .2+3.9*hi; plan = plan_(w, d, x, k)
        for e in edges(plan):
            n = max(1, int(e.long/1.5+.5)); L = e.long/2
            if i == 0 and e.turn == 0: out += e.put([drawn_(L, 4.1, y1, "TIMBER")])
            else: out += e.put([drawn_(L, LOW_ if i == 0 else y0, y1, "TIMBER")])
            # Posts of laminated larch before every third light, and the floors' edges.
            if i < 4: out += fine(e.put(lines([-L+e.long*j/n for j in range(0, n+1, 2 if i < 2 else 3)], 4.1 if i == 0 else y0, y1, 0, .16, .30, LARCH)[:1]+[block(-L, L, .2+3.9*j-.07, .2+3.9*j+.07, 0, .20, LARCH) for j in range(lo+1, hi) if i or j > 1]))
        for y in ([y1-.3] if i == 0 else [y0-.3, y1-.3]): out += [block(x-w/2-.7, x+w/2+.7, y, y+.55, k-d/2-.7, k+d/2+.7, PALE_), _part([[(x-w/2-.6, y-.015, k-d/2-.6), (x+w/2+.6, y-.015, k-d/2-.6), (x+w/2+.6, y-.015, k+d/2+.6), (x-w/2-.6, y-.015, k+d/2+.6)]], SOFFIT, X)]
        out += [lid(plan_(w+.8, d+.8, x, k), y1+.27, LAWN if i < 5 else "felt")]
        if i == 5: continue
        on = rows[i+1]; s = -1 if i == 0 else (1 if x > on[4] else -1); a = x+s*(w/2-1.8)
        for j in range(4): out += tree(a, y1+.25, k-d/2+d*(j+.5)/4, 4.4, 1.5, i*7+j, i == 0 and j == 3)
        if on[5] < k or i == 0:
            for j in range(3): out += tree(x+(j-1)*8, y1+.25, k+d/2-1.4, 3.8, 1.3, i*7+4+j, i == 0)
        out += fine([box_between((x+p*(w/2+.5), y1+.27, k+q*(d/2+.5)), (x+r*(w/2+.5), y1+.27, k+t*(d/2+.5)), 1.0, .03, "glass") for p, q, r, t in ((-1, 1, 1, 1), (1, 1, 1, -1), (-1, -1, -1, 1))])
    # The street: a colonnade of timber, a canopy as long as the front, and what is behind it.
    out += shop(-17.6, -7.2, 4.0, z, 5, 2, "joinery:accent", .58)+hall(-6.8, 6.8, z, 2, OAK, 3.9, 0, None, 5)+revolving(0, z, mat=OAK)+glazed(7.2, 17.6, 0., 4.0, z, "cafe", OAK, 5, 2.45, 2)+[post(x-.2, x+.2, LOW_, 4.1, z-.2, z+.2, LARCH) for x in (-17.8, -7., 7., 17.8)]
    out += canopy(-18.6, 18.6, 4.1, -4.6, -1.8, .35, PALE, SOFFIT, every=3.1)+[post(x-.17, x+.17, LOW_, 4.1, -2.34, -2., LARCH, .01) for x in (-18, -12, -6, 6, 12, 18)]+fine([p for x in (-18, -12, -6, 6, 12, 18) for p in (cyl((x, 3.0, -2.17), (x-1.05*(1 if x > 0 else -1), 4.08, -2.17), .06, LARCH, sides=6, bevel=0), box((.38, .22, .38), (x, .05, -2.17), "steel#6f767a", bevel=.01, segments=1))])
    out += [sign("Longshore House", -3.8, 3.8, 4.12, 4.43, -1.795, PALE)]
    return out+screen(-3, 6, -24, -15, 105.5, 108.9)+mast(-5, 105.5, -14, 10, .35)

@prop
def tower_f():
    """Square and slender behind white fins, which lean in over its roof, and at its foot stand on the pavement as columns."""
    W, TOP, Z = 25.6, 139.7, -20.; out = []; body = plan_(W, W, 0, Z); inner = plan_(19.2, 19.2, 0, Z)
    for e in edges(inner):
        if e.turn == 0: out += e.put(hall(-9.6, 9.6, 0, 2, GOLD, 4.6, 9.4, None, 5), revolving(0, 0, mat=GOLD), face(-9.6, 9.6, 9.4, 11, 0, SPANDREL))
        elif abs(e.turn) > 170: out += e.put(drawn_(9.6, LOW_, 11, "CURTAIN"), foot(9.6, 8.8, (.88, 4.6, 8.8)), back_doors(0, .03, 4., 3.6))
        else: out += e.put(hall(-9.6, 9.6, 0, 2, GOLD, 4.6, 9.4, None, 5), face(-9.6, 9.6, 9.4, 11, 0, SPANDREL))
    out += [drawn(e, 11, TOP, "CURTAIN") for e in edges(body)]+mullions(body, 11, 38.3)+[lid(body, 10.98, SOFFIT, True), lid(body, TOP+.05, "felt")]+[spot(x, 10.965, k, .15) for x in (-9.6, -3.2, 3.2, 9.6) for k in (Z+11.2, Z-11.2)]+[spot(s*11.2, 10.965, Z+k, .15) for s in (-1, 1) for k in (-6.4, 0, 6.4)]
    for e in edges(body):
        for i in range(9):
            a = (-1+.25*i)*W/2; low = LOW_ if i % 2 == 0 else 10.6; parts = [block(a-.2, a+.2, low, TOP, -.1, .75, PALE)]
            # Over the roof it leans in: a bar between two sections.
            p, q = Vector((a, TOP, .4)), Vector((a*.52, TOP+15, (W/2+.4)*.52-W/2)); d = (q-p).normalized(); n = Vector((0, d.z, -d.y)).normalized()*-.4; h = Vector((.2, 0, 0)); c0 = [p-h+n, p+h+n, p+h-n, p-h-n]; c1 = [q-h+n, q+h+n, q+h-n, q-h-n]
            parts += [_part([[tuple(c0[k]), tuple(c0[(k+1) % 4]), tuple(c1[(k+1) % 4]), tuple(c1[k])] for k in range(4)]+[[tuple(v) for v in c1]], PALE, Y, 20.)]
            if i % 2 == 0: parts += [box((.62, .26, 1.1), (a, .06, .33), "granite#5f5d59", bevel=.02, segments=1)]
            out += e.put(parts)
        out += e.put([block(-6.9, 6.9, TOP+14.6, TOP+15.4, (W/2+.4)*.52-W/2-.3, (W/2+.4)*.52-W/2+.1, PALE), block(-W/2-.4, W/2+.4, 10.35, 10.98, -.1, .60, PALE)])
    out += canopy(-3.6, 3.6, 3.55, Z+9.6, Z+W/2+1.6, .28, GOLD, SOFFIT)+[sign("Meridian House", -2.5, 2.5, 3.57, 3.82, Z+W/2+1.605, GOLD)]
    for e in edges(plan_(16, 16, 0, Z)): out += [drawn(e, TOP, TOP+8, "CURTAIN")]
    return out+[lid(plan_(16, 16, 0, Z), TOP+8, "felt")]+mast(0, TOP+8, Z, 17)+bed(-12., -4.6, -3.8, -2.2, 6, 1)+bed(4.6, 12., -3.8, -2.2, 8, 1)

# ---- flats, their floors 3.1 m from 4.2 m up

def flat_bars(a, b, y0, y1, every, wide, mat):
    """Upright bars from a to b as strips that are seen from both sides."""
    a, b = Vector(a), Vector(b); d = b-a; n = max(2, round(d.length/every)); u = d.normalized()*wide/2; f = []
    for i in range(n+1):
        p = a+d*i/n; q = [p-u+Y*y0, p+u+Y*y0, p+u+Y*y1, p-u+Y*y1]; f += [[tuple(v) for v in q], [tuple(v) for v in reversed(q)]]
    return _part(f, mat, Y, 20.)

def rods(points, y, rows, mat, both=True):
    """Bars along a rail, (height, thickness) each, as strips: seen from both sides, or only from the side that is on the left going along."""
    f = []
    for (x0, z0), (x1, z1) in zip(points, points[1:]):
        for h, t in rows: q = [(x0, y+h, z0), (x1, y+h, z1), (x1, y+h+t, z1), (x0, y+h+t, z0)]; f += [q, q[::-1]] if both else [q[::-1]]
    return _part(f, mat)

def balustrade(points, mat, y=0., high=1.0, every=.135, level=False):
    """A rail round a balcony through `points` (x, z): upright bars, or if it is `level` rods along it, as on a ship."""
    P = [(x, y, z) for x, z in points]; pairs = list(zip(P, P[1:])); top = [box_between((a[0], y+high-.035, a[2]), (b[0], y+high-.035, b[2]), .035, .055, mat) for a, b in pairs]
    if level: return fine(top, rods(points, y, [(.14, .022), (.30, .022), (.46, .022), (.62, .022), (.78, .022)], mat), [flat_bars(a, b, 0, high-.02, 1.7, .045, mat) for a, b in pairs])+coarse(rods(points, y, [(.20, .05), (.55, .05), (high-.06, .06)], mat))
    return fine(top, rods(points, y, [(.07, .035)], mat), [flat_bars(a, b, .08, high-.02, every, .018, mat) for a, b in pairs])+coarse(rods(points, y, [(.05, .05), (high-.05, .05)], mat), [flat_bars(a, b, .05, high-.02, .34, .045, mat) for a, b in pairs])

def lived(x0, x1, y, z0, z1, seed):
    """What people leave on a balcony: a chair and a table, washing on a rack, pots, or a screen drawn across."""
    r = random.Random(seed*7919+13); out = []; what = r.choice(["chair", "wash", "pots", "chair", "pots", "screen", "none"]); w = x1-x0
    if what == "chair":
        x, z = x0+w*r.uniform(.3, .7), (z0+z1)/2; c = r.choice(["joinery#b5763f", "enamel#3f6a72", "enamel#c9b27a"])
        out += [box((.42, .03, .40), (x, y+.44, z), c, bevel=0), box((.42, .34, .03), (x, y+.70, z-.20), c, bevel=0)]+[box((.03, .44, .03), (x+i*.18, y+.22, z+k*.17), c, bevel=0) for i in (-1, 1) for k in (-1, 1)]
        out += [_cyl((x+.62, y, z), (x+.62, y+.66, z), .02, FRAME, None, 5, 0), _cyl((x+.62, y+.66, z), (x+.62, y+.69, z), .26, c, None, 10, 0)]
    elif what == "wash":
        x = x0+w*r.uniform(.35, .65); z = (z0+z1)/2; f = []
        for k in range(4): q = [(x-.55, y+.55, z-.3+.2*k), (x+.55, y+.55, z-.3+.2*k), (x+.55, y+.98, z-.3+.2*k), (x-.55, y+.98, z-.3+.2*k)]
        for k in range(4):
            c = r.choice(["render#e8e4da", "render#7f9fb5", "render#c98f7a", "render#d9c48a", "render#8fa58a"]); a = x-.5+r.uniform(0, .3); q = [(a, y+.98-r.uniform(.45, .7), z-.3+.2*k), (a+.55, y+.40, z-.3+.2*k), (a+.55, y+.98, z-.3+.2*k), (a, y+.98, z-.3+.2*k)]; out.append(_part([q, q[::-1]], c))
        out += [flat_bars((x-.6, 0, z-.32), (x+.6, 0, z-.32), y, y+1.0, 1.2, .02, STEEL), flat_bars((x-.6, 0, z+.32), (x+.6, 0, z+.32), y, y+1.0, 1.2, .02, STEEL)]
    elif what == "pots":
        for k in range(r.choice([2, 3])):
            x, z, h = x0+.35+(w-.7)*r.random(), z1-.28, r.uniform(.22, .34); out += [_cyl((x, y, z), (x, y+h, z), .11, r.choice(["render#b0603c", "render#d8d2c4", "enamel#3f5a66"]), .15, 7, 0)]+bush(x, y+h-.06, z, r.uniform(.20, .30), seed+k, r.choice([HEDGE, "leaves#7c9450", "leaves#a65a72"]), 9)
    elif what == "screen": x = r.choice([x0+.55, x1-.55]); out += [box((1.0, 2.2, .05), (x, y+1.12, z1-.14), "boards#b08a5e", bevel=0, grain=Y)]
    return fine(out)

def homes(wall, j0, j1, seed, balcony, mat="wall", deep=.16):
    """Floors of a wall of flats: each window with its sides, a frame of two lights, a sill, and where there is a balcony a pair of doors onto it.
    From further off the shader draws them."""
    out = []; L = wall.wide/2; a, b, c, d = wall.on; h = wall.floor
    for j in range(j0, j1):
        for i in range(wall.bays):
            x0 = -L+i*wall.bay; y = wall.foot+j*h; hole = wall.window(i, j); m = (hole[0]+hole[1])/2; out += opening(x0, x0+wall.bay, y, y+h, [hole], mat, 0., deep)+[pane(rect(*hole), wall, -deep+.02), ring(*hole, -deep+.07, .07, "joinery:trim")]
            out += lines([m], hole[2], hole[3], -deep+.02, .09, .055, "joinery:trim")[:1]
            if j > 2: continue
            if not balcony(i, j): out += [box((hole[1]-hole[0]+.14, .06, deep+.08), (m, hole[2]-.02, -deep/2+.06), PALE, bevel=0), box_between((hole[0], hole[2]+.86, .03), (hole[1], hole[2]+.86, .03), .035, .03, RAIL), box_between((hole[0], hole[2]+.46, .03), (hole[1], hole[2]+.46, .03), .02, .02, RAIL)]
    return fine(out)+coarse([drawn_(L, wall.foot+j0*h, wall.foot+j1*h, "FLATS")])

def garden_front(wide, storeys, seed, mat="wall", rail=True):
    """The side of a block of flats that has no shops: big windows on the ground, a kerb, and as many floors over it as are near the eye."""
    wall = Wall("FLATS", wide); L = wide/2; n = wall.bays; w = wall.bay; own = Wall("own", wide, "home", cell=(w, 4.2), foot=0., on=(.06, .94, .08, .80)); holes = [own.window(i, 0) for i in range(n)]
    out = opening(-L, L, LOW_, 4.2, holes, mat, 0., .16)+[p for h in holes for p in [pane(rect(*h), own, -.14), ring(*h, -.09, .08, "joinery:trim"), face((h[0]+h[1])/2-.04, (h[0]+h[1])/2+.04, h[2], h[3], -.085, "joinery:trim")]]+[block(-L, L, LOW_, .30, -.05, .05, STONE)]
    return fine(out)+coarse([drawn_(L, LOW_, 4.2, "FLATS")])+(homes(wall, 0, storeys, seed, lambda i, j: not rail, mat) if storeys else [])

def slab_block(floors, seed):
    """A slab in two wings either side of its stair, shops at its foot, its balconies changing places from floor to floor."""
    top = 4.2+3.1*(floors-1); out = []; r = random.Random(seed); wall = Wall("FLATS", 14.4)
    for s in (-1, 1):
        cx = s*8.8; has = lambda i, j: ((i if s < 0 else 3-i) in ((0, 2) if j % 2 == 0 else (1, 3)))
        out += moved(homes(wall, 0, min(4, floors-1), seed, has), cx, 0, 0)+(moved([drawn_(7.2, 4.2+3.1*4, top, "FLATS")], cx, 0, 0) if floors > 5 else [])+moved(garden_front(14.4, 0, seed)+[drawn_(7.2, 4.2, top, "FLATS")], cx, 0, -14, 180)+moved(garden_front(14, 0, seed)+[drawn_(7, 4.2, top, "FLATS")], s*16, 0, -7, 90*s)
        for j in range(floors-1):
            y = 4.2+3.1*j
            for bay in ((0, 2) if j % 2 == 0 else (1, 3)):
                x = s*(14.2-3.6*bay)-1.75; k = seed*100+j*10+bay*2+(s > 0)
                out += [block(x, x+3.5, y-.18, y, 0, 1.5, "concrete#c4c1ba")]+fine([block(x-.02, x+3.52, y-.20, y-.13, 1.46, 1.53, PALE)] if j < 3 else [], [spot(x+1.75, y-.19, .7, .08), lid([(x+.05, 1.42), (x+3.45, 1.42), (x+3.45, .02), (x+.05, .02)], y+.006, "boards#9a8468")])
                out += balustrade([(x+.03, .02), (x+.03, 1.46), (x+3.47, 1.46), (x+3.47, .02)], RAIL if floors < 7 else "enamel#dcdad2", y, 1.02, .15 if j < 3 else .21, floors > 5)+(lived(x+.1, x+3.4, y, .1, 1.4, k) if j < (4 if floors < 6 else 3) else [])
                if j < 4 and r.random() < (.22 if floors < 6 else .06): out += flowerbox(x+.4, x+1.9, y+.80, 1.56, "joinery:accent", k)
        # Its roof: a coping, planting, and on one side somewhere to sit.
        out += [block(s*8.8-7.3, s*8.8+7.3, top-.15, top+.40, -14.1, .2, PALE, .02), lid([(s*8.8-7, -.1), (s*8.8+7, -.1), (s*8.8+7, -13.8), (s*8.8-7, -13.8)], top+.43, LAWN if s < 0 else "boards#a08a6e")]
        # The foot of it under a canopy that runs along both wings.
        out += [block(cx-7.2, cx+7.2, 3.45, 3.67, 0, 1.7, "enamel#4a5054", .01), _part([[(cx-7.1, 3.44, .02), (cx+7.1, 3.44, .02), (cx+7.1, 3.44, 1.62), (cx-7.1, 3.44, 1.62)]], SOFFIT, X), block(cx-7.2, cx+7.2, 3.67, 4.22, -.2, 0, "wall")]
        out += [spot(cx-5.4+3.6*i, 3.43, .85, .10) for i in range(4)]+[post(x-.17, x+.17, LOW_, 3.45, -.2, .06, "wall") for x in (cx-7.03, cx+7.03)]
    out += shop(-15.8, -5.4, 3.45, -.06, 5, 2, "joinery:accent", .52)+[post(-5.4, -5.05, LOW_, 3.45, -.2, .06, "wall")]+glazed(-5.05, -1.95, 0., 3.45, -.06, "store", FRAME, 2, 2.35, 0)+fine([sign("Bicycle Parking", -4.9, -2.1, 3.0, 3.30, .0, FRAME)])
    out += glazed(1.95, 5.2, 0., 3.45, -.06, "frosted", FRAME, 2, 2.35, 1)+fine([sign("Laundry", 2.1, 5.05, 3.0, 3.30, .0, FRAME)])+[post(5.2, 5.55, LOW_, 3.45, -.2, .06, "wall")]+glazed(5.55, 15.8, 0., 3.45, -.06, "library", OAK, 5, 2.45, 2)
    # The stair: a tall slot of glass between fins of render, and the way in to it under a slab.
    face_ = .35; own = Wall("own", 1.9, "frosted", cell=(1.9, 1.55), foot=4.4, on=(0, 1, 0, 1)); n = int((top-3.7+.01)/1.55)
    out += [_part([[(-1.6, LOW_, face_), (-.95, LOW_, face_), (-.95, top+2.5, face_), (-1.6, top+2.5, face_)], [(.95, LOW_, face_), (1.6, LOW_, face_), (1.6, top+2.5, face_), (.95, top+2.5, face_)], [(-.95, 2.95, face_), (.95, 2.95, face_), (.95, 4.4, face_), (-.95, 4.4, face_)], [(-.95, top+.7, face_), (.95, top+.7, face_), (.95, top+2.5, face_), (-.95, top+2.5, face_)],
                   [(1.6, LOW_, face_), (1.6, LOW_, -14.2), (1.6, top+2.5, -14.2), (1.6, top+2.5, face_)], [(-1.6, LOW_, -14.2), (-1.6, LOW_, face_), (-1.6, top+2.5, face_), (-1.6, top+2.5, -14.2)], [(1.6, LOW_, -14.2), (-1.6, LOW_, -14.2), (-1.6, top+2.5, -14.2), (1.6, top+2.5, -14.2)]], "wall"), lid([(-1.6, face_), (1.6, face_), (1.6, -14.2), (-1.6, -14.2)], top+2.5, "felt")]
    out += [pane(rect(-.95, .95, 4.4, top+.7), own, face_-.13), block(-1.72, 1.72, top+2.42, top+2.62, -14.3, face_+.12, PALE)]+fine([block(-.95, .95, 4.4+1.55*i-.04, 4.4+1.55*i+.04, face_-.14, face_-.05, FRAME) for i in range(n+1)]+[block(k-.03, k+.03, 4.4, top+.7, face_-.14, face_-.04, FRAME) for k in (-.92, 0, .92)])
    door_ = Wall("own", 1.9, "lobby", cell=(1.9, 2.95), foot=0., on=(0, 1, 0, 1)); out += [pane(rect(-.95, .95, 0, 2.95), door_, face_-.25)]+fine(doors(-.92, .92, 0, 2.35, face_-.18, OAK, GOLD))+[block(-.95, .95, 2.35, 2.45, face_-.24, face_-.12, OAK)]
    out += fine([face(-1.58, -.98, 0., 2.95, face_+.012, "encaustic"), face(.98, 1.58, 0., 2.95, face_+.012, "encaustic")])+canopy(-1.7, 1.7, 2.95, face_, 1.75, .16, PALE, SOFFIT)+wall_lamp(-1.28, 2.1, face_+.012)+wall_lamp(1.28, 2.1, face_+.012)
    out += planter(-4.6, -1.95, .55, 1.15, .50, "concrete#a9a59c", seed=seed, rich=.5)+planter(1.95, 4.6, .55, 1.15, .50, "concrete#a9a59c", seed=seed+3, rich=.5)
    # On the roof, a frame with something growing over it, a table, washing in the wind.
    y = top+.43; out += [block(x-.08, x+.08, top, top+2.7, z-.08, z+.08, OAK) for x in (4., 11.6) for z in (-10., -4.)]+[block(3.4, 12.2, top+2.7, top+2.86, z, z+.1, OAK) for z in (-10.6, -9.4, -8.2, -7., -5.8, -4.6, -3.4)]
    w = random.Random(seed); out += fine([sprays((4.6+1.5*i, top+2.95, -9.6+.4*(i % 3)), .8, 16, "leaves#6f8f42", w, .4, .5) for i in range(5)])
    for i, (x, z) in enumerate(((-13.6, -3.), (-8., -10.6), (-4.6, -4.), (14., -11.6))): out += tree(x, y-.03, z, 2.6, 1.1, i, False)
    return out

@prop
def flats_5(): return slab_block(5, 5)
@prop
def flats_7(): return slab_block(7, 7)

@prop
def flats_12():
    """As deep as it is wide, a balcony round each corner with rails like a ship's, and the highest floor standing back."""
    H, Z, floors, seed = 10.2, -11., 12, 12; top = 4.2+3.1*(floors-2); out = []; wall = Wall("FLATS", 2*H); mat = "wall"
    for e in edges(plan_(2*H, 2*H, 0, Z)):
        front = e.turn == 0
        if front:
            out += e.put(homes(wall, 0, 7, seed, lambda i, j: i in (0, 5), mat), drawn_(H, 4.2+3.1*7, top, "FLATS"))
        else: out += e.put(garden_front(2*H, 1, seed, mat, False), drawn_(H, 7.3, top, "FLATS"))
    # The ground floor to the street: brick piers, a hall in the middle, homes that have a hedge before them, a shop.
    out += [post(x-.24, x+.24, LOW_, 4.2, Z+H-.3, Z+H+.12, mat) for x in (-9.96, -6.8, -3.2, 3.2, 6.8, 9.96)]+[block(-H, H, 3.5, 4.2, Z+H-.3, Z+H, mat)]
    out += [p.move(0, 0, Z+H) for p in flat(shop(-9.7, -3.45, 3.5, -.08, 4, 2, "joinery:accent", .5)+glazed(-2.95, 2.95, 0., 3.5, -.08, "lobby", OAK, 4, 2.45)+doors(-1.3, 1.3, 0., 2.45, -.08, OAK, GOLD)+glazed(3.45, 9.7, 0., 3.5, -.08, "library", FRAME, 4, 2.45)+[block(3.5, 9.65, .1, .5, -.12, -.02, OAK)])]
    out += canopy(-3., 3., 3.5, Z+H, Z+H+2.2, .25, PALE, SOFFIT)+wall_lamp(-3.2, 2.3, Z+H+.12)+wall_lamp(3.2, 2.3, Z+H+.12)
    out += planter(-3.0, -1.7, Z+H+.35, Z+H+.95, .5, "concrete#a9a59c", seed=2)+planter(1.7, 3.0, Z+H+.35, Z+H+.95, .5, "concrete#a9a59c", seed=4)
    for k in range(1, floors):
        y = 4.2+3.1*(k-1)
        for sx in (-1, 1):
            for sz in (-1, 1):
                x0, x1 = sorted((sx*(H-3.4), sx*(H+1.4))); z0, z1 = sorted((Z+sz*H, Z+sz*(H+1.4))); u0, u1 = sorted((sx*H, sx*(H+1.4))); v0, v1 = sorted((Z+sz*(H-3.4), Z+sz*H))
                p = [(sx*(H-3.4), Z+sz*H), (sx*(H-3.4), Z+sz*(H+1.4)), (sx*(H+1.4), Z+sz*(H+1.4)), (sx*(H+1.4), Z+sz*(H-3.4)), (sx*H, Z+sz*(H-3.4)), (sx*H, Z+sz*H)]; q = p if sx*sz > 0 else p[::-1]
                out.append(_part([[(*_at(q[i], y-.18),), (*_at(q[i+1], y-.18),), (*_at(q[i+1], y),), (*_at(q[i], y),)] for i in range(5) if (i if sx*sz > 0 else 4-i) < 4]+[[_at(v, y) for v in q], [_at(v, y-.18) for v in reversed(q)]], "concrete#c4c1ba", None, 20.))
                if k == floors-1: continue
                a = [(sx*(H-3.38), Z+sz*H), (sx*(H-3.38), Z+sz*(H+1.36)), (sx*(H+1.36), Z+sz*(H+1.36)), (sx*(H+1.36), Z+sz*(H-3.38)), (sx*H, Z+sz*(H-3.38))]; out += balustrade(a if sx*sz < 0 else a[::-1], "enamel#dcdad2", y, 1.02, level=True)
                if sz > 0 and k < 6: out += lived(x0+.2, x1-.2, y, z0+.05, z1-.05, k*10+(sx > 0))+(fine([spot(sx*(H+.4), y-.19, Z+H+.5, .09)]) if k < 3 else [])
    pent = plan_(2*H-3.4, 2*H-3.4, 0, Z); out += [drawn(e, top, top+3.1, "FLATS") for e in edges(pent)]
    for y in (top-.15, top+3.): out += [block(-H-.2, H+.2, y, y+.45, Z-H-.2, Z+H+.2, PALE, .02)]
    out += [_part([[(-H, top+2.985, Z-H), (H, top+2.985, Z-H), (H, top+2.985, Z+H), (-H, top+2.985, Z+H)]], SOFFIT, X), lid(plan_(2*H, 2*H, 0, Z), top+.32, "boards#a08a6e"), lid(plan_(2*H, 2*H, 0, Z), top+3.47, LAWN)]
    out += balustrade([(-H, Z-H), (-H, Z+H), (H, Z+H), (H, Z-H)], "enamel#dcdad2", top+.3, 1.02, level=True)
    return out+screen(-4, 4, Z-4, Z+4, top+3.4, top+6.)

# ---- what there is one of

SHELLS = [((-17.5, -27.), 16.5, 26., -68.), ((17., -23.), 20., 32., -71.), ((-2., -10.5), 10.5, 14.5, -38.)]; DECK = 4.6
def shell_(row, u, t, out_=0.):
    """A point of a concert hall's shell, as _shell of the plain solids has it: `u` round its mouth from -1 to 1, `t` from its foot to its rim."""
    (mx, mz), half, high, back = row; c = math.sin(u*math.pi/2); wide = (half+out_)*math.sin(t*1.45)/math.sin(1.45); up = (high+out_)*math.sin(t*1.25)/math.sin(1.25)*max(1-abs(c)**1.45, 0)**.62
    return (mx+wide*c, DECK+up, back+(mz-back)*t+.17*t*t*up)

@prop
def concert():
    """Three shells of white tile on ribs, lined with wood where they open to the street, over a foyer that is glass all along."""
    out = []; TILE, RIB, LINING = "slate#efeadf", "enamel#e4dfd2", "boards#b9824e"; z = -10.
    for k, row in enumerate(SHELLS):
        (mx, mz), half, high, back = row; n, m = (28, 12) if k < 2 else (20, 9); at = lambda i, j, n=n, m=m, o=0.: shell_(row, -1+2*i/n, j/m, o)
        skin = lambda n, m: _part([[at(i, j, n, m), at(i, j+1, n, m), at(i+1, j+1, n, m), at(i+1, j, n, m)] for i in range(n) for j in range(m)], TILE, X, 60.)
        out += swap([skin(n, m)], [skin(14, 5)])
        # Ribs that rise from where it springs, and stand a little out of the tiles.
        for i in range(2, n-1, 2):
            f = []
            for j in range(1, m):
                a, b = at(i, j), at(i, j+1); p, q = at(i, j, n, m, .24), at(i, j+1, n, m, .24); w = Vector(at(min(i+1, n), j+1))-Vector(at(max(i-1, 0), j+1)); w = w.normalized()*.16; g = lambda v, s: tuple(Vector(v)+w*s)
                f += [[g(a, -1), g(b, -1), g(q, 0), g(p, 0)], [g(p, 0), g(q, 0), g(b, 1), g(a, 1)]]
            out += fine([_part(f, RIB, None, 60.)])
        # Its rim is as thick as a wall, and under it are boards back to the glass.
        g = 2*n; lip = [shell_(row, -1+2*i/g, 1., .12) for i in range(g+1)]; inn = [tuple(Vector(p).lerp(Vector((mx, DECK, mz)), .048)) for p in lip]; far = [tuple(Vector(shell_(row, -1+2*i/g, .84)).lerp(Vector((mx, DECK, mz-(mz-back)*.16)), .05)) for i in range(g+1)]
        lip = [(x, y, z_+.12) for x, y, z_ in lip]; inn = [(x, y, z_+.12) for x, y, z_ in inn]
        out += [_part([[lip[i+1], lip[i], inn[i], inn[i+1]] for i in range(g)], RIB, None, 60.), _part([[inn[i+1], inn[i], far[i], far[i+1]] for i in range(g)], LINING, None, 60.), _part([[lip[i], lip[i+1], tuple(Vector(shell_(row, -1+2*(i+1)/g, .985))), tuple(Vector(shell_(row, -1+2*i/g, .985)))] for i in range(g)], RIB, None, 60.)]
        # Behind clear glass, the drum of the hall itself in slats of wood that are lit from between, galleries round it and lamps hung in the dark.
        gz = shell_(row, 0, .90)[2]-1.2; top = [shell_(row, -1+2*i/40, .90) for i in range(41)]; reach = lambda x: next((a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0]) for a, b in zip(top, top[1:]) if a[0] <= x <= b[0]), DECK)
        W = top[-1][0]-top[0][0]; bays = round(W/1.6); xs = [top[0][0]+W*i/bays for i in range(1, bays)]
        tb = .70; edge = [shell_(row, -1+2*i/40, tb, -.15) for i in range(41)]; bz = edge[0][2]-.1; under = lambda x: next((a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0]) for a, b in zip(edge, edge[1:]) if a[0] <= x <= b[0]), DECK)
        bow = lambda x: bz+2.2*(1-((x-mx)/(edge[-1][0]-mx))**2); wide = edge[-1][0]-edge[0][0]; k_ = max(12, round(wide/.62)); us = [edge[0][0]+wide*i/k_ for i in range(k_+1)]; wood, lit = [], []
        for a, b in zip(us, us[1:]):
            c = a+(b-a)*.80; wood.append([(a, DECK, bow(a)), (c, DECK, bow(c)), (c, max(under(c), DECK+.01), bow(c)), (a, max(under(a), DECK+.01), bow(a))]); lit.append([(c, DECK, bow(c)-.05), (b, DECK, bow(b)-.05), (b, max(under(b), DECK+.01), bow(b)-.05), (c, max(under(c), DECK+.01), bow(c)-.05)])
        out += [_part(wood, "boards#8f5f38", Y), _part(lit, "lamp#c98a4e"), lid([(top[0][0], gz), (top[-1][0], gz), (edge[-1][0], bz), (edge[0][0], bz)], DECK+.03, "boards#a5764a")]
        out += [_part([[tuple(Vector(shell_(row, -1+2*i/g, t0, -.25))) for i, t0 in ((i_, .86), (i_+1, .86), (i_+1, .69), (i_, .69))][::-1] for i_ in range(g)], LINING, None, 60.)]
        for y in [DECK+4.4*i for i in range(1, 7)]:
            on = [x for x in us if under(x) > y+1.2]
            if len(on) < 4: continue
            f = [(x, bow(x)+2.6) for x in on]; n_ = len(f); out += [_part([[_at(f[i], y), _at(f[i+1], y), _at(f[i+1], y+.28), _at(f[i], y+.28)] for i in range(n_-1)]+[[(on[i], y, bow(on[i])), (on[i+1], y, bow(on[i+1])), _at(f[i+1], y), _at(f[i], y)] for i in range(n_-1)], RIB, X, 60.)]
            out += fine([rods(f, y+.28, [(.95, .05), (.3, .02), (.6, .02)], GOLD)])+[_part([[(on[i], y-.02, bow(on[i])+1.2), (on[i+1], y-.02, bow(on[i+1])+1.2), (on[i+1], y-.02, bow(on[i+1])+1.35), (on[i], y-.02, bow(on[i])+1.35)] for i in range(n_-1)], "lamp")]
        w = random.Random(k)
        for i in range(int(half*1.3)):
            x = mx+w.uniform(-.72, .72)*half; hi = reach(x); y = DECK+(hi-DECK)*w.uniform(.42, .72); q = gz-w.uniform(1., 2.6)
            out += [blob((x, y, q), .26, "lamp#ffd9a0", 1., 2 if k < 2 else 1)]+fine([_cyl((x, y+.2, q), (x, hi-.6, q), .012, FRAME, None, 3, 0)])
        out += [p for x in xs for p in lines([x], DECK, reach(x)+.1, gz, .09, .34, RIB)]
        for y in [DECK+.02]+[DECK+3.8*i for i in range(1, 8)]:
            on = [p[0] for p in top if p[1] > y+.3]
            if len(on) > 1: out += [block(min(on)-.2, max(on)+.2, y, y+.16, gz-.05, gz+.16, RIB)]
        out += fine([_part([[(top[i][0], top[i][1]-.05, gz+.2), (top[i+1][0], top[i+1][1]-.05, gz+.2), (top[i+1][0], top[i+1][1]+.9, gz+.2), (top[i][0], top[i][1]+.9, gz+.2)] for i in range(40)], RIB)])
    # The foyer's roof, which is a terrace, on slender columns; its ceiling of boards goes on through the glass.
    out += shading(block(-39.6, 39.6, DECK-.45, DECK+.05, -73.6, -6.8, PALE))+[lid([(-39.3, -7.1), (39.3, -7.1), (39.3, -73.3), (-39.3, -73.3)], DECK+.07, "granite#b9b4a8")]+soffit(-38, 38, DECK-.465, z, -6.95, SOFFIT, 2.8, 1)
    xs = [-37.8+8.4*i for i in range(10)]; out += [round_(x, -7.7, .02, DECK-.45, .13, "enamel#e4dfd2", 16, 6) for x in xs]+[round_(x, -7.7, -.5, .06, .22, "granite#5f5d59", 16, 6) for x in xs]
    out += balustrade([(-39.3, -30), (-39.3, -7.05), (39.3, -7.05), (39.3, -30)][::-1], "enamel#dcdad2", DECK+.06, 1.05, level=True)
    # All along the street: a café at one end, the box office at the other, and the way in under the greatest shell.
    out += glazed(-38, -21.2, 0., DECK-.5, z, "cafe", GOLD, 9, 2.7, 6)+hall(-21.2, 21, z, 5, GOLD, DECK-.5, 0, (1, 2, 3), 5)+hall(21, 38, z, 2, GOLD, DECK-.5, 0, None, 5)
    out += [box((9., .75, .12), (0, 3.35, z+.42), "enamel#2b2f33", bevel=.02, segments=1), sign("Concert Hall", -4.2, 4.2, 3.02, 3.68, z+.484, "enamel#2b2f33")]+fine([block(x-.03, x+.03, 3.7, DECK-.45, z+.36, z+.48, GOLD) for x in (-4, 4)])
    out += [box((5.2, .5, .10), (25.6, 3.3, z+.3), OAK, bevel=.02, segments=1), sign("Box Office", 23.2, 28., 3.1, 3.5, z+.354, OAK), box((5.2, .5, .10), (-29.6, 3.3, z+.3), OAK, bevel=.02, segments=1), sign("cup", -30., -29.2, 3.1, 3.5, z+.354, OAK)]
    out += [block(23.2, 28., .0, 1.05, z+.02, z+.24, OAK), block(23.1, 28.1, 1.05, 1.10, z+.0, z+.38, "granite#d2cdc2")]
    for x, turn, w in ((38, 90, 62), (-38, -90, 62)): out += moved(flank(w, DECK-.4, mat=STONE, kind="lobby", light=True), x, 0, -41, turn)
    out += moved(flank(76, DECK-.4, mat="concrete#a9a59c", skip=[(i, 0) for i in range(8, 20)])+back_doors(-6, 0, 4.)+back_doors(6, 0, 4.), 0, 0, -72, 180)
    # The square before it: beds with benches, posters of what is on, and lamps low down.
    for i, x in enumerate((-34., -20., 10., 24.)): out += bed(x, x+10, -4.6, -3., 10+i, 2, .46)
    for i, x in enumerate((-6.4, 5.4)):
        out += [block(x, x+1., 0., 3.1, -3.9, -3.7, "enamel#2b2f33", .015)]
        for turn, dz in ((0, -3.69), (180, -3.91)): out += moved([sign("note" if i == 0 else "star", -.42, .42, 1.75, 2.75, 0, ("enamel#a8473a", "enamel#2f5c68")[i]), sign("Concert Hall", -.44, .44, 1.45, 1.62, 0, ("enamel#a8473a", "enamel#2f5c68")[i]), sign("Tickets", -.44, .44, .5, .66, 0, "enamel#2b2f33"), face(-.46, .46, .72, 2.92, -.004, ("enamel#a8473a", "enamel#2f5c68")[i])], x+.5, 0, dz, turn)
    return out

def arc_(x, back=0.): return (x, -35.-back+x*x/160.)
@prop
def hotel():
    """A crescent of rooms with a balcony to each, over a garden with a pool, a restaurant and a porch where cars set down."""
    BASE, TOP, N, z = 7.3, 60., 10, -4.; out = []; xs = [-34+6.8*i for i in range(N+1)]; WHITEST = "enamel#dcdad2"
    # The rooms.
    for i in range(N):
        a, b = arc_(xs[i]), arc_(xs[i+1]); e, far = Edge(a, b), Edge(arc_(xs[i+1], 15), arc_(xs[i], 15)); wall = Wall("FLATS", e.long); L = e.long/2
        out += e.put(homes(wall, 1, 18, i, lambda i, j: True))+[drawn(far, BASE, TOP, "FLATS")]
        n = e.out; p, q = (a[0]+n[0]*1.5, a[1]+n[1]*1.5), (b[0]+n[0]*1.5, b[1]+n[1]*1.5)
        out += [_part([[_at(a, y), _at(p, y), _at(q, y), _at(b, y)], [_at(p, y-.2), _at(q, y-.2), _at(q, y), _at(p, y)], [_at(a, y-.2), _at(b, y-.2), _at(q, y-.2), _at(p, y-.2)]], "render#dcd8cc") for y in [BASE+3.1*k for k in range(1, 18)]]
        for k in range(0, 17):
            y = BASE+3.1*k+.01; out += balustrade([(p[0], p[1]), (q[0], q[1])], WHITEST if k else RAIL, y, 1.04, .15, level=k > 0)
            out += fine(e.put(block(-L-.03, -L+.03, y, y+2.2, .05, 1.42, "enamel#cfccc2"), block(-.02, .02, y, y+2.0, .05, 1.35, "enamel#cfccc2")))
            if k < 6: out += e.put(lived(-L+.3, -.3, y, .15, 1.35, i*31+k))+(e.put(lived(.3, L-.3, y, .15, 1.35, i*37+k+5)) if (i+k) % 2 else [])
    for x, k in ((-34.9, -1), (34., 1)): out += [block(x, x+.9, BASE, TOP+2, -43.6, -26, PALE)]+fine([block(x-.012, x+.912, BASE+3.1*j-.025, BASE+3.1*j+.025, -43.61, -25.99, "enamel#8f918d") for j in range(1, 18)])
    out += [lid([arc_(x) for x in xs]+[arc_(x, 15) for x in reversed(xs)], TOP+.05, LAWN)]+screen(-12, 12, -47, -38, TOP, TOP+3.6)
    out += [box((13., 1.5, .16), (0, TOP+1.6, -35.6), "enamel#2b2f33", bevel=.02, segments=1), sign("Crescent Hotel", -6.3, 6.3, TOP+.95, TOP+2.25, -35.515, "enamel#2b2f33")]
    # Two storeys to the street, of pale stone: a restaurant, the hall in the middle, a gallery and a shop.
    out += [post(x-.35, x+.35, LOW_, BASE-.3, z-.3, z+.14, STONE, .02) for x in (-39.65, -29.4, -19.2, -9., 9., 19.2, 29.4, 39.65)]+[block(-40, 40, 3.85, 4.45, z-.25, z+.02, STONE)]
    out += glazed(-39.3, -29.75, 0., 3.85, z, "cafe", BRONZE, 5, 2.6)+glazed(-29.05, -19.55, 0., 3.85, z, "cafe", BRONZE, 5, 2.6, 2)+[sign("Garden Restaurant", -28.3, -20.3, 3.95, 4.38, z+.025, STONE)]+glazed(-18.85, -9.35, 0., 3.85, z, "library", BRONZE, 5, 2.6)
    out += hall(-8.65, 8.65, z, 2, GOLD, 3.85, 0, None, 5)+revolving(0, z, mat=GOLD)+doors(-6., -3.8, 0., 2.7, z, GOLD, GOLD)+doors(3.8, 6., 0., 2.7, z, GOLD, GOLD)
    out += glazed(9.35, 18.85, 0., 3.85, z, "lobby", BRONZE, 5, 2.6)+shop(19.55, 29.05, 3.85, z, 5, 2, "joinery:accent", .56)+glazed(29.75, 39.3, 0., 3.85, z, "library", BRONZE, 5, 2.6, 2)+[sign("Gallery", 32., 37., 3.95, 4.38, z+.025, STONE)]
    for i, (a, b) in enumerate(((-39.3, -29.75), (-29.05, -19.55), (-18.85, -9.35), (-8.65, 8.65), (9.35, 18.85), (19.55, 29.05), (29.75, 39.3))): out += glazed(a, b, 4.45, 6.85, z, ("cafe", "cafe", "lobby", "lobby", "lobby", "library", "library")[i], BRONZE, 5 if i != 3 else 9)+fine(rods([(a, z+.16), (b, z+.16)], 4.45, [(.95, .045), (.5, .022), (.72, .022), (.28, .022)], GOLD))
    for x, turn in ((40, 90), (-40, -90)): out += moved(flank(46.5, BASE-.3, mat=STONE, floors=1), x, 0, -27.25, turn)
    out += moved(flank(80, BASE-.3, mat="concrete#a9a59c", floors=1, skip=[(i, 0) for i in range(11, 18)])+back_doors(-4, 0, 4.)+back_doors(4, 0, 4.), 0, 0, -50.5, 180)
    # The porch.
    out += canopy(-9, 9, 4.3, z+.02, -.1, .5, PALE, SOFFIT, every=2.25)+[sign("Crescent Hotel", -3.6, 3.6, 4.33, 4.77, -.095, PALE)]+[round_(x, -.75, .02, 4.3, .24, BRONZE, 20, 8) for x in (-8.2, -2.9, 2.9, 8.2)]+[round_(x, -.75, -.5, .05, .34, "granite#5f5d59", 20, 8) for x in (-8.2, -2.9, 2.9, 8.2)]
    for i, x in enumerate((-37., -26.5, 11., 27.)): out += planter(x, x+7., -3.3, -2.3, .52, STONE, seed=i+30)
    # The garden on its roof: the pool, boards round it, beds to lie on, shade.
    y = BASE+.42; out += [block(-40.5, 40.5, BASE-.3, BASE+.40, -51, -3.5, PALE, .02), lid([(-39.5, -4.5), (39.5, -4.5), (39.5, -34), (-39.5, -34)], y, LAWN), block(-27, 9, y, y+.14, -25.4, -8.6, "boards#b08a5e"), block(-24.3, 6.3, y+.14, y+.24, -22.3, -11.7, "granite#cfc9bb"), lid([(-24, -12), (6, -12), (6, -22), (-24, -22)], y+.26, "glass#2f8f9c")]
    out += balustrade([(-40.2, -30), (-40.2, -3.7), (40.2, -3.7), (40.2, -30)][::-1], WHITEST, BASE+.4, 1.05, level=True)
    for k in range(10): x = -23+3.1*k; out += fine([box((.66, .08, 1.35), (x, y+.42, -10.4), "render#e8e4da", bevel=0), box((.66, .06, .66), (x, y+.62, -11.25), "render#e8e4da", bevel=0).turn(-35, X, (x, y+.45, -11.1)), box((.60, .28, 1.5), (x, y+.24, -10.5), OAK, bevel=0)])
    for k in range(5):
        x = -21.4+6.2*k; cone = [(1.6*math.cos(-math.tau*i/8), 1.6*math.sin(-math.tau*i/8)) for i in range(8)]; cloth = ("render#e8e4da", "render#c98f7a")[k % 2]
        out += [_part([[(x+cone[i][0], y+2.3, -10.4+cone[i][1]), (x+cone[(i+1) % 8][0], y+2.3, -10.4+cone[(i+1) % 8][1]), (x, y+2.95, -10.4)] for i in range(8)]+[[(x+cone[(i+1) % 8][0], y+2.29, -10.4+cone[(i+1) % 8][1]), (x+cone[i][0], y+2.29, -10.4+cone[i][1]), (x, y+2.93, -10.4)] for i in range(8)], cloth), _cyl((x, y, -10.4), (x, y+2.9, -10.4), .03, OAK, None, 5, 0)]
    for i, (x, k) in enumerate(((14., -10.), (20., -15.), (27., -9.), (33., -14.), (16., -22.), (30., -20.), (-33., -9.), (-36., -16.), (-32., -22.))): out += tree(x, y, k, 4.8, 1.9, 60+i, k > -12)
    out += fine([bush(-38+2.05*i, y-.05, -4.7, .55+.1*(i % 3), i, ["leaves#5c7f3a", "leaves#7c9450", "leaves#4f7040"][i % 3], 12) for i in range(38)])+coarse([block(-38.8, 38.8, y, y+.7, -5.1, -4.3, HEDGE)])
    return out

@prop
def hospital():
    """Wards round a garden, the way in under a roof of wood, ambulances to one side, and a place for a helicopter on top."""
    out = []; WALL = "wall"; z = -16.
    parts = ((-32, 32, -98, -78, 31.5, "FLATS"), (-32, -8, -78, -32, 19.5, "FLATS"), (-8, 32, -60, -16, 8.8, "RIBBON"))
    for i, (x0, x1, z0, z1, top, of) in enumerate(parts):
        for e in edges(plan_(x1-x0, z1-z0, (x0+x1)/2, (z0+z1)/2)):
            L = e.long/2; front = e.turn == 0
            if i == 2 and front: out += e.put(cells(_ribbon(e.long), 5, 0, 1, .35, WALL, "RIBBON", .22, sill_mat=PALE))
            elif i == 1 and front: out += e.put(homes(Wall("FLATS", e.long), 0, 5, 3, lambda i, j: False), face(-L, L, 19.5, 19.6, 0, WALL))
            elif i == 2: out += e.put(drawn_(L, LOW_, top, of), foot(L, 4.6, (.45, 2.7, 4.4)))
            elif i == 0 and not front or i == 1 and e.mid[0] < -31: out += e.put(garden_front(e.long, 0, 3+i), drawn_(L, 4.2, top, of))
            else: out += e.put(drawn_(L, LOW_, top, of))
        out += [block(x0-.25, x1+.25, top-.2, top+.4, z0-.25, z1+.25, PALE, .02), lid([(x0+.3, z1-.3), (x1-.3, z1-.3), (x1-.3, z0+.3), (x0+.3, z0+.3)], top+.43, LAWN)]
    # Shades over the wards' windows, in three quiet colours, and seats for flowers under them.
    tones = ("enamel#c9b27a", "enamel#8fa58a", "enamel#9db4bd")
    for k in range(1, 9): out += [block(-7.8, 32, 4.2+3.1*k-.6, 4.2+3.1*k-.48, -78, -77.1, PALE)]
    for k in range(1, 6): out += [block(-32, -8, 4.2+3.1*k-.6, 4.2+3.1*k-.48, -32, -31.1, PALE)]+fine([block(-32+24*(i+.88)/7-.05, -32+24*(i+.88)/7+.55, 4.2+3.1*(k-1)+.19, 4.2+3.1*(k-1)+2.42, -31.98, -31.93, tones[(i+k) % 3]) for i in range(7)])
    out += [sign("cross", -3, 3, 24, 30, -77.94, "enamel#1f6b4a")]
    # The street front: the hall between piers of pale stone, a chemist, and at the other end where ambulances come.
    out += [post(x-.3, x+.3, LOW_, 5., z-.3, z+.12, STONE, .015) for x in (-7.7, 1.6, 22.4, 31.7)]+[block(-8, 32, 4.2, 5., z-.25, z+.02, STONE)]
    out += glazed(-7.4, 1.3, 0., 4.2, z, "lab", OAK, 4, 2.6, 2)+[sign("Pharmacy", -6., -.1, 4.35, 4.85, z+.025, STONE)]
    out += hall(1.9, 22.1, z, 3, OAK, 4.1, 0, 1, 5, "lobby")+glazed(22.7, 31.4, 0., 4.2, z, "lobby", FRAME, 3, 3., 1)
    out += canopy(2, 22, 4.2, z, -6, .5, OAK, SOFFIT, every=3.2)+[box((9.4, .9, .12), (12, 5.25, -6.02), OAK, bevel=.02, segments=1), sign("Hospital", 7.8, 15.4, 4.88, 5.62, -5.955, OAK), sign("cross", 15.6, 16.4, 4.85, 5.65, -5.955, OAK), sign("Main Entrance", 9.4, 14.6, 4.22, 4.66, -5.995, OAK)]
    for x in (2.8, 21.2): out += [round_(x, -6.4, .02, 4.2, .2, OAK, 18, 8), round_(x, -6.4, -.5, .10, .30, "granite#5f5d59", 18, 8)]+fine([cyl((x, 2.9, -6.4), (x+k*1.1, 4.18, -6.4), .07, OAK, sides=8, bevel=0) for k in ((1,) if x < 9 else (-1,))])
    RED = "enamel#b23a30"; out += canopy(23.4, 31.4, 3.75, z, -11, .42, RED, "enamel#e4e1d8", every=2.6)+[sign("Emergency", 24.6, 30.2, 3.78, 4.14, -10.995, RED)]+[round_(x, -11.35, -.5, 3.75, .13, "enamel#d8d5cb", 14, 6) for x in (23.8, 31.)]
    # Beds of flowers and somewhere to sit on the way in, and before the wards a garden of its own.
    out += planter(4., 8.6, -8.4, -7.2, .5, STONE, seed=3, seat=.44)+planter(15.4, 20., -8.4, -7.2, .5, STONE, seed=5, seat=.44)
    for i, (x0, x1, z0, z1) in enumerate(GARDEN): out += lawn(x0, x1, z0, z1, 20+i)
    # Up on the roofs.
    for i, (x, k, y) in enumerate(((-3, -50, 8.8), (4, -22, 8.8), (12, -30, 8.8), (24, -24, 8.8), (27, -48, 8.8), (10, -52, 8.8), (-28, -70, 19.5), (-14, -44, 19.5), (-26, -38, 19.5), (-12, -62, 19.5))): out += tree(x, y+.4, k, 3.4, 1.4, 80+i, k > -31 and k > -39)
    out += [round_(0, -88, 31.9, 32.5, 8., "enamel#565b5e", 40, 20)]+[block(a, b, 32.5, 32.52, c, d, "enamel#e8e5dc") for a, b, c, d in ((-2.2, -1.3, -90.6, -85.4), (1.3, 2.2, -90.6, -85.4), (-1.3, 1.3, -88.45, -87.55))]
    out += [_part([[(r*math.cos(a), 32.515, -88+r*math.sin(a)) for r, a in ((6.6, math.tau*(i+1)/32), (6.6, math.tau*i/32), (7., math.tau*i/32), (7., math.tau*(i+1)/32))][::-1] for i in range(32)], "enamel#c9b27a")]+fine([_cyl((7.7*math.cos(a), 32.5, -88+7.7*math.sin(a)), (7.7*math.cos(a), 32.62, -88+7.7*math.sin(a)), .10, "lamp", None, 6, 0) for a in [math.tau*i/12 for i in range(12)]])
    return out+screen(14, 26, -94, -84, 31.5, 34.2)

# Beds in the garden before the wards, from the plain solids: from and to along x, and from and to in z.
GREEN = 4.6
GARDEN = [(x, x+w, z, z+GREEN) for x, z, w in eval(re.search(r"const BEDS := (.*)", (HERE/"../../sim/expedition/town_centre.gd").read_text()).group(1))]

if __name__ == "__main__": main()

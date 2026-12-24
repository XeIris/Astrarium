"""The train's models, in the metres of a car: the middle one in pieces, an end car, and what carries them.

The car's skin is a surface to put things on: Skin(u, v, h) is a point u metres along the car, v metres up its
side round the profile, and h metres out from it. The right side is made and the left is its mirror image.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import kit
from kit import *

LONG, DOOR, WIDE = 12.4, 6.5, .8
# The right half of the outside, from the skirt up. carriage.gd's shadow follows the same line.
HALF = [(1.50, -.80), (1.64, -.50), (1.725, -.15), (1.758, .20), (1.775, .50), (1.765, .84), (1.70, 1.50), (1.585, 2.10),
        (1.45, 2.42), (1.20, 2.68), (.80, 2.86), (.38, 2.94), (0., 2.96)]
STRIPE, PIN = (.560, .632), (.522, .538)
HEAD = 2.08
# How deep the lining stands behind the skin at the windows, and a door's leaf at its face and back.
LINING, LEAF, INNER = -.115, -.045, -.082
ROWS = (2.2, 3.3, 4.4, 8.7, 9.8, 10.9)

# ---- surfaces

class Skin:
    """A profile of (x, y) drawn along z, h out to the right of the way it runs. `whole` goes on over the
    middle and down the other side."""
    def __init__(self, points, whole=False):
        p = [Vector((x, y)) for x, y in points]
        if whole: p = p+[Vector((-q.x, q.y)) for q in p[-2::-1]]
        ends = [p[0]*2-p[1]]+p+[p[-1]*2-p[-2]]
        self.line = []
        for a, b, c, d in zip(ends, ends[1:], ends[2:], ends[3:]):
            for k in range(24):
                t = k/24
                self.line.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
        self.line.append(p[-1])
        self.arc = [0.]
        for a, b in zip(self.line, self.line[1:]): self.arc.append(self.arc[-1]+(b-a).length)
        self.long = self.arc[-1]

    def at(self, v):
        v = min(max(v, 0.), self.long); lo, hi = 0, len(self.arc)-2
        while lo < hi:
            m = (lo+hi+1)//2
            if self.arc[m] <= v: lo = m
            else: hi = m-1
        a, b = self.line[lo], self.line[lo+1]
        return a.lerp(b, (v-self.arc[lo])/max(self.arc[lo+1]-self.arc[lo], 1e-9))

    def up(self, y):
        """v where the profile first reaches height y."""
        for i, q in enumerate(self.line):
            if q.y >= y:
                if i == 0: return 0.
                a = self.line[i-1]
                return self.arc[i-1]+(y-a.y)/max(q.y-a.y, 1e-9)*(self.arc[i]-self.arc[i-1])
        return self.long

    def __call__(self, u, v, h=0.):
        e = .004; q = self.at(v); d = self.at(v+e)-self.at(v-e); d.normalize()
        return Vector((q.x+d.y*h, q.y-d.x*h, u))

class Flat:
    """A plane through `at`: u along `right`, v along `up`, h toward whoever faces it."""
    def __init__(self, at, right=X, up=Y): self.o, self.r, self.t, self.n = Vector(at), Vector(right), Vector(up), Vector(right).cross(Vector(up))
    def __call__(self, u, v, h=0.): return self.o+self.r*u+self.t*v+self.n*h

NOSE, START, TIP = 10.5, -1.9, (-.55, .02)
class Front(Skin):
    """The end car's skin: straight, then drawn in to a nose at -z."""
    def __init__(self): super().__init__(HALF, True)

    def point(self, u, v):
        t = min(max((START-u)/NOSE, 0.), 1.); q = self.at(v)
        thin = max(1.-t**2.5, 0.)**.5; k = min(max((t-.32)/.28, 0.), 1.); k = k*k*(3-2*k)
        lo = -.80+(TIP[0]+.80)*k; hi = TIP[1]+(2.96-TIP[1])*max(1.-t**1.7, 0.)**.8
        return Vector((q.x*thin, lo+(q.y+.80)*(hi-lo)/3.76, u))

    def __call__(self, u, v, h=0.):
        p = self.point(u, v)
        if h == 0.: return p
        e = .01; w = max(u, START-NOSE+.012)
        a = self.point(w+e, v)-self.point(w-e, v); b = self.point(w, min(v+e, self.long))-self.point(w, max(v-e, 0.))
        return p-a.cross(b).normalized()*h

class Seen:
    """A side of the car as whoever stands before it reads it, u to their right. `s` is 1 for the car's right
    side and -1 for its left; `inside` faces the cabin, `h` behind the skin."""
    def __init__(self, S, s, inside=False, h=0.): self.S, self.s, self.i, self.h = S, s, inside, h
    def __call__(self, u, v, h=0.):
        p = self.S(-u if (self.s > 0) != self.i else u, v, self.h-h if self.i else self.h+h)
        return Vector((p.x*self.s, p.y, p.z))

class Swap:
    """The other side of a whole skin."""
    def __init__(self, S): self.S = S
    def __call__(self, u, v, h=0.): return self.S(u, self.S.long-v, h)

def turned(S, u=0., v=.5):
    """Whether (u, v) runs clockwise seen from outside S."""
    e = .01; o = S(u, v)
    return (S(u+e, v)-o).cross(S(u, v+e)-o).dot(S(u, v, e)-o) < 0

# ---- things laid on a surface

def run(a, b, step=.3, ends=(1, 1), gap=.003, deep=0., extra=()):
    """Lines across a panel from a to b as (place, depth): its ends stop `gap` short, and turn in by `deep` where its
    thickness shows. A joint is dark because of what lies behind it: a lit edge in it only glitters."""
    lo, hi = a+(gap if ends[0] else 0.), b-(gap if ends[1] else 0.)
    marks = sorted({lo, hi, *[e for e in extra if lo+1e-4 < e < hi-1e-4]}); out = []
    for p, q in zip(marks, marks[1:]):
        n = max(1, math.ceil((q-p)/step-1e-6)); out += [(p+(q-p)*i/n, 0.) for i in range(n)]
    out.append((hi, 0.))
    if ends[0] and deep: out = [(lo, deep)]+out
    if ends[1] and deep: out += [(hi, deep)]
    return out

def plain(a, b, step=30.): return run(a, b, step, (0, 0))

def panel(S, us, vs, mat, h=0., holes=(), inward=False, grain=Z, smooth=60.):
    """A panel over lines from run(), less whatever lies in `holes`, (u0, u1, v0, v1)."""
    bm = bmesh.new(); back = 1. if inward else -1.
    grid = [[bm.verts.new(S(u, v, h+back*max(du, dv))) for v, dv in vs] for u, du in us]
    flip = turned(S, (us[0][0]+us[-1][0])*.5, (vs[0][0]+vs[-1][0])*.5) != inward
    for i in range(len(us)-1):
        for j in range(len(vs)-1):
            mu, mv = (us[i][0]+us[i+1][0])*.5, (vs[j][0]+vs[j+1][0])*.5
            if any(a < mu < b and c < mv < d for a, b, c, d in holes): continue
            f = (grid[i][j], grid[i+1][j], grid[i+1][j+1], grid[i][j+1])
            bm.faces.new(f[::-1] if flip else f)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    return Part(bm, mat, grain, smooth)

def outline(rect, r, grow=0., k=4, nv=5):
    """A rectangle with round corners, anticlockwise in (u, v), `grow` bigger all round. `nv` cuts its uprights."""
    a, b, c, d = rect[0]-grow, rect[1]+grow, rect[2]-grow, rect[3]+grow; r = max(r+grow, .0005); out = []
    for cu, cv, a0, n, dv in ((b-r, d-r, 0, 1, 0), (a+r, d-r, 90, nv, -1), (a+r, c+r, 180, 1, 0), (b-r, c+r, 270, nv, 1)):
        for i in range(k+1):
            t = math.radians(a0+90*i/k); out.append((cu+r*math.cos(t), cv+r*math.sin(t)))
        p = out[-1]; out += [(p[0], p[1]+dv*(d-c-2*r)*i/n) for i in range(1, n)]
    return out

def rings(S, loops, mat, inward=False, close=False, smooth=60.):
    """Bands between outlines, each (outline, h), from the outside of an opening in."""
    bm = bmesh.new(); all_ = [[bm.verts.new(S(u, v, h)) for u, v in o] for o, h in loops]
    flip = turned(S, *loops[0][0][0]) != inward; n = len(all_[0])
    for a, b in zip(all_, all_[1:]):
        for i in range(n):
            f = (a[i], a[(i+1) % n], b[(i+1) % n], b[i])
            bm.faces.new(f[::-1] if flip else f)
    if close: bm.faces.new(all_[-1][::-1] if flip else all_[-1])
    return Part(bm, mat, Z, smooth)

def fillets(S, rect, r, mat, h=0., inward=False, k=4):
    """What is left in the corners of a square hole when its opening is round."""
    bm = bmesh.new(); o = outline(rect, r, 0., k, 1); flip = turned(S, rect[0], rect[2]) != inward
    for q, (u, v) in enumerate(((rect[1], rect[3]), (rect[0], rect[3]), (rect[0], rect[2]), (rect[1], rect[2]))):
        hub = bm.verts.new(S(u, v, h)); arc = [bm.verts.new(S(a, b, h)) for a, b in o[q*(k+1):(q+1)*(k+1)]]
        for a, b in zip(arc, arc[1:]): bm.faces.new((hub, b, a) if not flip else (hub, a, b))
    return Part(bm, mat, Z)

def onto(part, S, u=0., v=0., h=0.):
    """Lay a flat part, its x along u, y along v and z outward, on a surface."""
    bad = turned(S, u, v)
    for w in part.bm.verts: w.co = S(u+w.co.x, v+w.co.y, h+w.co.z)
    if bad: bmesh.ops.reverse_faces(part.bm, faces=part.bm.faces)
    return part

def bar(S, u, v, h, mat, bevel=.002, step=.16, grain=None):
    """A bar over ranges of u, v and h."""
    size = (u[1]-u[0], v[1]-v[0], h[1]-h[0]); p = box(size, (0, 0, 0), mat, bevel, 1)
    if size[1] > step: refine(p, step*1.5)
    p = onto(p, S, (u[0]+u[1])*.5, (v[0]+v[1])*.5, (h[0]+h[1])*.5)
    p.grain = grain or (Z if size[0] >= size[1] else Y); return p

def strip(points, z, mat, n=1, grain=Z, smooth=50.):
    """A sheet drawn along z through (x, y) points, facing the left of the way it runs, cut n times for the bake."""
    bm = bmesh.new(); rows = [[bm.verts.new((x, y, z[0]+(z[1]-z[0])*i/n)) for x, y in points] for i in range(n+1)]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(points)-1): bm.faces.new((a[i], b[i], b[i+1], a[i+1]))
    return Part(bm, mat, grain, smooth)

def peg(a, b, r, mat, sides=10, rim=0.):
    """A round bar with one flat end, at b: cheaper than cyl() where its foot is not seen."""
    a, b = Vector(a), Vector(b); y = b-a
    p = lathe([(r, 0), (r, y.length-rim), (r-rim, y.length), (0, y.length)] if rim else [(r, 0), (r, y.length), (0, y.length)], mat, sides, y.normalized())
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Vector((0, 1, 0)).rotation_difference(y.normalized()).to_matrix())
    return p.move(*a)

def words(text, size, mat="car_ink", bold=0.):
    """Flat lettering `size` tall, its middle at the origin, in Blender's own font."""
    c = bpy.data.curves.new("t", 'FONT'); c.body = text; c.size = size/.72; c.align_x = 'CENTER'; c.resolution_u = 2; c.offset = bold*size; c.space_character = 1.06
    o = bpy.data.objects.new("t", c); bpy.context.scene.collection.objects.link(o)
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new(); bm.from_mesh(me); bpy.data.objects.remove(o)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, -size*.5, 0)); p = Part(bm, mat, X)
    return refine(p, .05) if size > .15 else p

def mark(points, mat):
    """A flat shape from its corners, anticlockwise."""
    bm = bmesh.new(); bm.faces.new([bm.verts.new((x, y, 0)) for x, y in points]); return Part(bm, mat, X)

def oblong(w, h, mat): return mark([(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)], mat)

def disc(r, mat, inner=0., sides=20):
    """A flat round mark, or a ring."""
    at = lambda k: [(k*math.cos(2*math.pi*i/sides), k*math.sin(2*math.pi*i/sides)) for i in range(sides)]
    if not inner: return mark(at(r), mat)
    bm = bmesh.new(); a, b = [[bm.verts.new((x, y, 0)) for x, y in at(k)] for k in (r, inner)]
    for i in range(sides): bm.faces.new((a[i], a[(i+1) % sides], b[(i+1) % sides], b[i]))
    return Part(bm, mat, X)

def listed(parts):
    out = []
    def walk(p):
        if isinstance(p, Part): out.append(p)
        else:
            for q in p: walk(q)
    walk(parts); return out

def other(parts): return [p.mirror() for p in listed(parts)]

B = Skin(HALF)
Y0 = B.up
LOW = Skin([(1.572, .235), (1.580, .5), (1.584, .801)])
COVE = Skin([(1.452, 2.100), (1.425, 2.190), (1.345, 2.300), (1.215, 2.404)])
FIELD = Skin([(1.030, 2.428), (.55, 2.446), (.095, 2.452)])

# Where the mullions stand: ten even panes on the right, and on the left what the two doors and their pockets leave.
RIGHT = [(-11.7+2.34*i, -9.36+2.34*i) for i in range(10)]
LEFT = [(-11.7, -9.9), (-9.9, -8.1), (-4.9, -2.45), (-2.45, 0.), (0., 2.45), (2.45, 4.9), (8.1, 9.9), (9.9, 11.7)]
POCKETS = [(-8.1, -7.3), (-5.7, -4.9), (4.9, 5.7), (7.3, 8.1)]

def clear(a, b):
    """The see-through part of the pane between two mullions."""
    return (a+.075, b-.075, Y0(.84)+.045, Y0(HEAD)-.045)

# ---- the middle car's sides

def skirt(S, a, b, vent, v0, v1):
    """A hatch in the skirt, with a vent if asked, and a quarter-turn latch near each corner."""
    mid = (a+b)*.5; hole = (mid-.42, mid+.42, v0+.20, v0+.42); out = []
    out.append(panel(S, run(a, b, 2.2, extra=hole[:2] if vent else ()), run(v0, v1, .24, gap=.004, extra=hole[2:] if vent else ()), "car_skirt", holes=[hole] if vent else ()))
    if vent:
        o = lambda g: outline(hole, .03, g, 2, 1)
        out += [fillets(S, hole, .03, "car_skirt", k=2), rings(S, [(o(0.), 0.), (o(-.004), -.004), (o(-.004), -.05)], "car_skirt"),
                panel(S, plain(*hole[:2]), plain(*hole[2:]), "car_rubber", -.05)]
        for i in range(6): out.append(onto(box((.836, .034, .004), (0, 0, 0), "car_under", 0.).turn(-38, X), S, mid, hole[2]+.022+.034*i, -.018))
    for u in (a+.10, b-.10):
        for v in (v1-.07, v0+.10): out += [onto(disc(.016, "car_alu", 0., 8), S, u, v, .0012), onto(oblong(.020, .004, "car_rubber").turn(35, Z), S, u, v, .0018)]
    return out

def flank(doors):
    """The outside of one side: skirt, painted body with its stripe, glass band and cantrail."""
    out = []; L = LONG; seam, sill, head, top = Y0(-.13), Y0(.84), Y0(HEAD), Y0(2.44); s0, s1 = Y0(STRIPE[0]), Y0(STRIPE[1])
    for i in range(12): out += skirt(B, -L+.02+i*2.063, -L+.02+(i+1)*2.063, i in (1, 4, 7, 10), 0., seam-.004)
    for a, b in ([(-L, -7.3), (-5.7, 0.), (0., 5.7), (7.3, L)] if doors else [(-L, -5.7), (-5.7, 0.), (0., 5.7), (5.7, L)]):
        # An open doorway shows how thick the wall is.
        us = run(a, b, 1.6, gap=.0022, deep=.04 if doors else 0.)
        out += [panel(B, us, run(seam, s0, .15, (1, 0), gap=.006), "car_body"), panel(B, us, plain(s0, s1), "car_stripe"),
                panel(B, us, run(s1, sill, .11, (0, 1)), "car_body"), panel(B, us, plain(Y0(PIN[0]), Y0(PIN[1])), "car_ink", .0006)]
    if doors:
        for a, b in ((-7.3, -5.7), (5.7, 7.3)): out.append(panel(B, plain(a, b), run(seam, Y0(-.035), .1, (1, 1), gap=.006), "car_body"))
    for a, b in (LEFT if doors else RIGHT):
        c = clear(a, b)
        out += [panel(B, run(a, b, 2.5, extra=c[:2]), run(sill, head, .2, extra=c[2:]), "car_tint", holes=[c]), fillets(B, c, .07, "car_tint"),
                rings(B, [(outline(c, .07), 0.), (outline(c, .07), -.010)], "car_tint")]
    for e in sorted({e for p in (LEFT if doors else RIGHT) for e in p}): out.append(panel(B, plain(e-.03, e+.03), plain(sill, head, .2), "car_rubber", -.0115))
    if doors:
        for a, b in POCKETS: out += [panel(B, run(a, b, 1.), run(sill, head, .2), "car_tint"), panel(B, plain(a+.004, b-.004), plain(sill, head, .2), "car_rubber", -.0115)]
    for a, b in ((-L, -11.7), (11.7, L)): out.append(panel(B, run(a, b, 1.), run(sill, head, .2), "car_body"))
    for i in range(8): out.append(panel(B, run(-L+3.1*i, -L+3.1*(i+1), 1.6, gap=.0022), run(head, top, .09), "car_body"))
    # Behind every joint, and a gutter over the glass.
    out.append(panel(B, plain(-L+.01, L-.01), plain(.02, seam+.03, .2), "car_rubber", -.062))
    for a, b in ([(-L+.01, -7.31), (-5.69, 5.69), (7.31, L-.01)] if doors else [(-L+.01, L-.01)]): out.append(panel(B, plain(a, b), plain(seam-.02, sill+.02, .15), "car_rubber", -.0115))
    out.append(panel(B, plain(-L+.01, L-.01), plain(head+.01, top+.02, .1), "car_rubber", -.0125))
    out.append(bar(B, (-L+.03, L-.03), (Y0(2.20), Y0(2.20)+.012), (-.002, .012), "car_body", .003))
    return out

def lining(doors):
    """The inside of the same side: kick strip, warm-air grille, panels, sill, window surrounds, air slot and cove."""
    out = []; L = LONG-.2
    kick = [(1.502, .001), (1.520, .003), (1.538, .010), (1.551, .022), (1.559, .040), (1.562, .062), (1.563, .134), (1.566, .139), (1.580, .140)]
    slot = [(1.580, .140), (1.612, .150), (1.612, .226), (1.580, .234)]
    nose = [(1.583, .794), (1.566, .796), (1.553, .801), (1.546, .810), (1.544, .821), (1.547, .832), (1.556, .840), (1.570, .845), (1.612, .850), (1.660, .856)]
    vent = [(1.478, 2.062), (1.520, 2.066), (1.520, 2.090), (1.464, 2.093), (1.455, 2.096), (1.452, 2.102)]
    panes = LEFT if doors else RIGHT; first, last = panes[0], panes[-1]
    bays = [(-L if p == first else p[0], L if p == last else p[1], p) for p in panes]
    if doors: bays = sorted(bays+[(-8.1, -7.34, None), (-5.66, -4.9, None), (4.9, 5.66, None), (7.34, 8.1, None)])
    for a, b in ([(-L, -7.34), (-5.66, 5.66), (7.34, L)] if doors else [(-L, L)]):
        n = max(2, round((b-a)/.8))
        out += [strip(kick, (a, b), "car_sill", n), strip(slot, (a, b), "car_rubber", n), strip(nose, (a, b), "car_sill", n), strip(vent, (a, b), "car_poly", 2)]
        for y in (.166, .188, .210): out.append(box((.022, .005, b-a), (1.588, y, (a+b)*.5), "car_poly", 0.))
        k = round((b-a)/.62); out += [box((.026, .076, .008), (1.592, .188, a+(b-a)*i/k), "car_poly", 0.) for i in range(1, k)]
        # Closed at a doorway, or its slats end in a comb against the jamb.
        out += [box((.046, .092, .008), (1.592, .187, e), "car_rubber", 0.) for e in (a+.010, b-.010)]
        k = round((b-a)/.45); out += [box((.040, .026, .004), (1.494, 2.078, a+(b-a)*i/k), "car_poly", 0.) for i in range(1, k)]
    lo, hi = Y0(.858), Y0(2.084)
    for a, b, pane in bays:
        out += [panel(LOW, run(a, b, .8), plain(0., LOW.long, .28), "car_low", inward=True), panel(LOW, plain(a-.02, a+.02), plain(0., LOW.long), "car_rubber", .010, inward=True),
                panel(B, plain(a-.02, a+.02), plain(lo, hi, .25), "car_rubber", LINING+.010, inward=True)]
        if pane is None:
            out.append(panel(B, run(a, b, .4), run(lo, hi, .2), "car_wall", LINING, inward=True)); continue
        c = clear(*pane); w = (c[0]-.028, c[1]+.028, c[2]-.028, c[3]+.028); o = lambda g: outline(c, .07, g)
        out += [panel(B, run(a, b, 1.2, extra=w[:2]), run(lo, hi, .2, extra=w[2:]), "car_wall", LINING, [w], True), fillets(B, w, .098, "car_wall", LINING, True),
                rings(B, [(o(.028), LINING), (o(.022), LINING+.003), (o(.018), LINING+.010), (o(.002), -.030)], "car_wall", True),
                rings(B, [(o(.003), -.034), (o(-.004), -.036), (o(-.010), -.028), (o(-.012), -.010)], "car_rubber", True)]
    # The skin is not drawn for whoever is inside, so what shows at a joint is this.
    out += [panel(B, plain(-L, L), plain(Y0(2.068), Y0(2.30), .12), "car_rubber", -.040, inward=True)]+[panel(B, plain(a, b), plain(Y0(.76), Y0(.872)), "car_rubber", -.040, inward=True) for a, b in ([(-L, -7.30), (-5.70, 5.70), (7.30, L)] if doors else [(-L, L)])]
    marks = [-L, -9.9, -7.34, -5.66, -2.45, 0., 2.45, 5.66, 7.34, 9.9, L] if doors else [-L, -9.36, -7.02, -4.68, -2.34, 0., 2.34, 4.68, 7.02, 9.36, L]
    for a, b in zip(marks, marks[1:]): out.append(panel(COVE, run(a, b, 1.2), plain(0., COVE.long, .09), "car_wall", inward=True))
    out.append(panel(COVE, plain(-L, L), plain(0., COVE.long, .12), "car_rubber", .010, inward=True))
    return out

def portal(at):
    """A doorway in the right side: jambs, a head, the leaves' seals, the hatch over it and a plate for the line."""
    out = []; lo, hi = at-WIDE, at+WIDE; face = lambda y, h: tuple(B(0, Y0(y), h).xy)
    inner = [(1.548, 0.), (1.548, .80), (1.560, .86)]+[face(y, LINING-.014) for y in (.95, 1.2, 1.5, 1.8, 2.08)]
    outer = [face(y, -.090) for y in (2.08, 1.8, 1.5, 1.2, .95, .7, .4, .1, 0.)]
    for z in (lo-.022, hi+.022): out.append(slab((inner+outer)[::-1], .044, "car_alu", .005, 2, "xy", Y).move(z=z))
    for z in (lo-.004, hi+.004): out.append(bar(B, (z-.012, z+.060) if z > at else (z-.060, z+.012), (Y0(0.), Y0(2.085)), (-.041, -.012), "car_rubber", 0.))
    out.append(slab([(1.500, 2.075), (1.500, 2.120), (1.452, 2.120), (1.440, 2.108), (1.440, 2.082), (1.455, 2.075)], 2*WIDE+.088, "car_alu", .003, 2, "xy", Z).move(z=at))
    out.append(box((.10, .05, 2*WIDE), (1.545, 2.112, at), "car_rubber", 0.))
    C = Seen(COVE, 1, True)
    for u in (-at-.68, -at+.68): out += [onto(disc(.011, "car_alu", 0., 12), C, u, .26, .0012), onto(oblong(.014, .003, "car_rubber").turn(20, Z), C, u, .26, .0018)]
    out.append(onto(refine(box((1.10, .105, .005), (0, 0, .0025), "car_ink", 0.), .06), C, -at, .125))
    return out

@prop
def car_signs():
    """What is read or pressed beside a door, on the car's left side, the door's middle at z 0."""
    out = []; wall = Seen(B, -1, True, LINING); cove = Seen(COVE, -1, True);
    at_wall = lambda p, u, y, h=0.: out.append(onto(p, wall, u, Y0(y), h))
    # The line: two stops, and Launch is that way.
    out.append(onto(refine(oblong(.62, .009, "car_sign"), .1), cove, 0., .112, .0062))
    for s, name in ((-1, "ACADEMIC"), (1, "LAUNCH")):
        out += [onto(disc(.017, "car_sign", 0., 16), cove, .31*s, .112, .0066), onto(disc(.0100, "car_stripe", 0., 12), cove, .31*s, .112, .0070), onto(words(name, .027, "car_sign"), cove, .31*s, .148, .0068)]
    # A button in a cast plate, its ring green.
    u = -1.02
    at_wall(box((.078, .150, .012), (0, 0, .006), "car_alu", .006, 2), u, 1.14)
    at_wall(lathe([(.027, 0), (.027, .004), (.025, .006), (.021, .006)], "car_go", 20).turn(90, X), u, 1.16, .012)
    at_wall(lathe([(.020, 0), (.020, .007), (.017, .009), (0, .008)], "car_alu", 20).turn(90, X), u, 1.16, .012)
    at_wall(words("DOOR", .012), u, 1.104, .0124)
    # The notice above it.
    u = -1.20
    at_wall(refine(box((.27, .19, .003), (0, 0, .0015), "car_sign", 0.), .07), u, 1.52)
    for text, size, y in (("STAND CLEAR", .0185, 1.568), ("when the doors move", .0140, 1.536), ("MIND THE GAP", .0185, 1.474)): at_wall(words(text, size), u, y, .0034)
    at_wall(oblong(.22, .0030, "car_stripe"), u, 1.507, .0034)
    # The emergency release: a red handle in a dark recess.
    u = 1.06
    at_wall(box((.15, .20, .010), (0, 0, .005), "car_red", .005, 2), u, 1.36)
    at_wall(oblong(.112, .112, "car_ink"), u, 1.36-.028, .0106)
    at_wall(words("EMERGENCY", .0135, "car_sign"), u, 1.36+.066, .0106); at_wall(words("TURN TO OPEN", .0095, "car_sign"), u, 1.36+.044, .0106)
    at_wall(box((.020, .085, .014), (0, 0, .022), "car_red", .005, 2).turn(28, Z), u, 1.36-.028)
    at_wall(lathe([(.017, 0), (.017, .014), (.014, .016), (0, .016)], "car_alu", 16).turn(90, X), u, 1.36-.028, .008)
    # Which car it is.
    at_wall(words("2", .085, "car_ink", .012), 1.22, 1.72, .0012); at_wall(words("CAR", .020), 1.22, 1.655, .0012)
    return out, {"floor": False, "reach": .06, "rays": 24}

@prop
def car_skin_r(): return flank(False), {"floor": False, "reach": .30, "rays": 24}
@prop
def car_skin_l(): return other(flank(True)), {"floor": False, "reach": .30, "rays": 24}

def inside(parts):
    """A side's inside, shaded by the floor and by the seats against it."""
    around = [box((3.0, .02, 25.), (0, -.01, 0), bevel=0.)]
    for r in ROWS:
        for z in (-r, r): around.extend(box((.40, .14, .46), (s*1.27, .34, z), bevel=0.) for s in (-1, 1))
    return parts, {"floor": False, "reach": .35, "rays": 32, "around": around}

@prop
def car_lining_r(): return inside(lining(False))
@prop
def car_lining_l(): return inside(other([lining(True), portal(-DOOR), portal(DOOR)]))

@prop
def car_leaf():
    """One leaf of a door on the left side, the same either way round, hung inside the skin."""
    out = []; seam, sill, head = Y0(-.012), Y0(.84), Y0(2.085); s0, s1 = Y0(STRIPE[0]), Y0(STRIPE[1])
    us = lambda extra=(): run(-.385, .385, .5, gap=0., deep=.018, extra=extra); c = (-.285, .285, sill+.075, head-.085); w = (c[0]-.012, c[1]+.012, c[2]-.012, c[3]+.012)
    o = lambda g: outline(c, .07, g)
    out += [panel(B, us(), run(seam, s0, .13, (1, 0), gap=0.), "car_body", LEAF), panel(B, us(), plain(s0, s1), "car_stripe", LEAF), panel(B, us(), plain(s1, sill, .11), "car_body", LEAF),
            panel(B, plain(-.38, .38), plain(Y0(PIN[0]), Y0(PIN[1])), "car_ink", LEAF+.0006),
            panel(B, us(c[:2]), run(sill, head, .16, (0, 1), gap=0., extra=c[2:]), "car_tint", LEAF, [c]), fillets(B, c, .07, "car_tint", LEAF), rings(B, [(o(0.), LEAF), (o(0.), LEAF-.010)], "car_tint")]
    # Its back: a plate where feet go, a panel, and the glass in its gasket.
    foot = Y0(.30)
    out += [panel(B, us(), run(seam, foot, .15, gap=0.), "car_low", INNER-.001, inward=True), panel(B, us((w[0]-.025, *w[:2], w[1]+.025)), run(foot, head, .2, (0, 1), gap=0., extra=(w[2]-.025, *w[2:], w[3]+.025)), "car_wall", INNER, [w], True),
            fillets(B, w, .082, "car_wall", INNER, True), rings(B, [(o(.013), INNER-.001), (o(.008), INNER-.006), (o(-.002), INNER-.006), (o(-.010), INNER+.002), (o(-.011), LEAF-.010)], "car_rubber", True)]
    # Finger guards, soft, along both upright edges, and a brush below.
    for s in (-1, 1): out.append(bar(B, (s*.392-.008, s*.392+.008), (seam+.004, head), (INNER+.002, LEAF-.003), "car_rubber", .006, .14, Y))
    out.append(bar(B, (-.384, .384), (Y0(-.004), Y0(.018)), (INNER+.008, LEAF-.010), "car_rubber", 0.))
    # Keep your hands away, on the glass.
    S = Seen(B, -1, True, LEAF-.012); v = c[2]+.13
    hand = [(-.016, -.020), (.008, -.020), (.012, -.006), (.012, .018), (.007, .018), (.006, .002), (.004, .022), (-.001, .022), (-.002, .003), (-.004, .021), (-.009, .020), (-.009, .001), (-.012, .013), (-.017, .011), (-.017, -.008)]
    sign = [onto(disc(.040, "car_red", .031, 24), S, 0., v, .0012), onto(mark(hand, "car_ink"), S, 0., v, .0010), onto(oblong(.064, .007, "car_red").turn(-45, Z), S, 0., v, .0014)]
    return [other(out), sign], {"floor": False, "reach": .10, "rays": 32}

def glazing(c, h): return panel(B, plain(c[0]-.004, c[1]+.004), plain(c[2]-.004, c[3]+.004, .16), "car_pane", h)

@prop
def car_panes(): return [[glazing(clear(*p), -.009) for p in RIGHT], other([glazing(clear(*p), -.009) for p in LEFT])], {"floor": False, "rays": 1}
@prop
def car_leaf_pane(): return other([glazing((-.285, .285, Y0(.84)+.075, Y0(2.085)-.085), LEAF-.009)]), {"floor": False, "rays": 1}

# ---- overhead

def ceiling():
    """Perforated panels between two lines of light, and what is set in the spine between them."""
    half = []; L = LONG-.2; n = 20; step = 2*L/n
    for i in range(n): half.append(panel(FIELD, run(-L+i*step, -L+(i+1)*step, 1.3, gap=.004), run(0., FIELD.long, .5, gap=.004), "car_ceil", inward=True))
    half.append(panel(FIELD, plain(-L, L), plain(0., FIELD.long), "car_rubber", .013, inward=True))
    # The lamp's channel, its lens a little proud, joined every other panel.
    half += [strip([(1.215, 2.404), (1.207, 2.400), (1.198, 2.401), (1.193, 2.407), (1.191, 2.424), (1.166, 2.426)], (-L, L), "car_alu", 12),
             strip([(1.168, 2.428), (1.166, 2.416), (1.150, 2.411), (1.110, 2.411), (1.094, 2.416), (1.092, 2.428)], (-L, L), "car_lamp"),
             strip([(1.094, 2.426), (1.069, 2.424), (1.067, 2.407), (1.062, 2.401), (1.050, 2.400), (1.040, 2.404), (1.034, 2.430)], (-L, L), "car_alu", 12)]
    half += [box((.082, .018, .006), (1.130, 2.418, -L+2*i*step), "car_alu", 0.) for i in range(1, n//2)]
    out = [half, other(half), strip([(.095, 2.452), (.090, 2.444), (.082, 2.441), (0., 2.440), (-.082, 2.441), (-.090, 2.444), (-.095, 2.452)], (-L, L), "car_wall", 24)]
    down = lambda p, z: p.turn(180, X).move(0, 2.441, z)
    for z in (-10.98, -3.66, 3.66, 10.98): out += [down(lathe([(.062, 0), (.062, .005), (.058, .008), (.050, .008)], "car_poly", 24), z), down(lathe([(.050, .006), (0, .006)], "car_grille", 24), z)]
    for z in (-8.54, 0., 8.54): out.append(down(lathe([(.052, 0), (.050, .010), (.042, .012), (.034, .022), (.022, .032), (0, .034)], "car_sign", 20), z))
    for z in (-DOOR, DOOR): out += [down(lathe([(.056, 0), (.052, .010), (.038, .012)], "car_poly", 24), z), down(lathe([(.038, .010), (.031, .027), (.018, .037), (0, .040)], "car_tint", 20), z)]
    return out

def tube(r, n): return [(r*math.cos(2*math.pi*i/n), r*math.sin(2*math.pi*i/n)) for i in range(n)]

def rail():
    """A rail over the seats each side on brackets from the ceiling, with straps where people stand."""
    half = [sweep(bend([(.80, 2.436, -11.35), (.80, 2.215, -11.35), (.80, 2.215, 11.35), (.80, 2.436, 11.35)], .07, 4), tube(.0145, 10), "car_steel", grain=Z)]
    for z in (-11.35, -8.9, -6.5, -4.1, -1.4, 1.4, 4.1, 6.5, 8.9, 11.35):
        half.append(lathe([(.036, 0), (.036, .010), (.032, .013), (.010, .015)], "car_steel", 14).turn(180, X).move(.80, 2.440, z))
        if abs(z) < 11.: half += [lathe([(.0095, 0), (.0095, .22)], "car_steel", 8).move(.80, 2.215, z), lathe([(.0145, -.024), (.0185, -.021), (.0185, .021), (.0145, .024)], "car_steel", 10, Z).turn(90, X).move(.80, 2.215, z)]
    for d in (-DOOR, DOOR):
        for z in (d-.45, d+.45):
            loop = [(.804, 2.232, z), (.818, 2.215, z), (.803, 2.045, z), (.797, 2.045, z), (.782, 2.215, z), (.796, 2.232, z)]
            half.append(sweep(loop, [(-.0012, -.012), (.0012, -.012), (.0012, .012), (-.0012, .012)], "car_poly", True))
            grip = bend([(.80, 2.050, z), (.80, 2.050, z+.034), (.80, 1.950, z+.068), (.80, 1.950, z-.068), (.80, 2.050, z-.034), (.80, 2.050, z)], .020, 2)
            half.append(sweep(grip, tube(.0075, 6), "car_poly"))
    return [half, other(half)]

@prop
def car_ceiling(): return inside([ceiling(), rail()])

FAIR = [(.98, 2.785), (.955, 2.850), (.86, 2.935), (.66, 2.995), (.34, 3.030), (0., 3.040)]
def fairing(a, b, units, slats=13):
    """A low cover along the roof from a to b, with the air conditioning's grilles at `units`."""
    S = Skin(FAIR, True); out = []; W = S.long; marks = sorted({a, b, *[q for u in units for q in u]}); long = []
    for p, q in zip(marks, marks[1:]):
        n = 1 if (p, q) in units else max(1, round((q-p)/3.3)); long += [(p+(q-p)*i/n, p+(q-p)*(i+1)/n, (p, q) in units) for i in range(n)]
    for p, q, unit in long:
        mid = (p+q)*.5; holes = [(p+.16, mid-.06, W*.5-.52, W*.5+.52), (mid+.06, q-.16, W*.5-.52, W*.5+.52)] if unit else []
        us = run(p, q, 1.8, extra=[e for h in holes for e in h[:2]])
        # Its ends slope down to the roof.
        if p == a: us = [(p, .24), (p+.12, .17), (p+.35, .06), (p+.60, .008)]+run(p+.9, q, 1.8, (0, 1))
        if q == b: us = run(p, q-.9, 1.8, (1, 0))+[(q-.60, .008), (q-.35, .06), (q-.12, .17), (q, .24)]
        out.append(panel(S, us, run(0., W, .22, (0, 0), extra=[e for h in holes[:1] for e in h[2:]]), "car_roof", holes=holes, smooth=50.))
        for h in holes:
            o = lambda g: outline(h, .05, g, 3, 6)
            out += [fillets(S, h, .05, "car_roof", k=3), rings(S, [(o(0.), 0.), (o(-.006), -.006), (o(-.006), -.07)], "car_under"), panel(S, plain(*h[:2]), plain(h[2], h[3], .35), "car_rubber", -.07)]
            for i in range(slats): out.append(onto(refine(box((.034, h[3]-h[2]-.012, .004), (0, 0, 0), "car_under", 0.), .6).turn(35, Y), S, h[0]+(h[1]-h[0])*(i+.5)/slats, (h[2]+h[3])*.5, -.020))
    out.append(panel(S, plain(a+.9, b-.9), plain(.02, W-.02, .4), "car_rubber", -.075))
    return out

@prop
def car_roof():
    """The roof between the cantrails."""
    S = Skin(HALF, True); L = LONG; lo = S.up(2.44); hi = S.long-lo
    out = [panel(S, run(-L+3.1*i, -L+3.1*(i+1), 1.6, gap=.0022), run(lo, hi, .20), "car_roof") for i in range(8)]
    return [out, panel(S, plain(-L+.01, L-.01), plain(lo, hi, .3), "car_rubber", -.012), fairing(-9.6, 9.6, [(-6.6, -4.6), (4.6, 6.6)])], {"floor": False, "reach": .3, "rays": 24}

# ---- underfoot

@prop
def car_floor():
    """Carpet up the aisle, sheet under the seats, studs where the doors are, and the rails the seats bolt to."""
    out = []; around = []; L = LONG-.2
    for a, b in ((-L, -8.30), (-4.98, 4.98), (8.30, L)):
        n = round((b-a)/.40)
        out.append(strip([(-.425, .003), (0., .003), (.425, .003)], (a, b), "car_carpet", n))
        for s in (-1, 1):
            xs = [1.51, 1.27, 1.045, .82, .60, .440]
            out.append(strip([(x, 0.) for x in (xs[::-1] if s > 0 else [-x for x in xs])], (a, b), "car_sheet", n))
            out.append(box((.022, .008, b-a), (s*.4325, 0., (a+b)*.5), "car_alu", .003, 1))
    for s in (-1, 1):
        out.append(strip([(-1.51, 0.), (-1.0, 0.), (0., 0.), (1.0, 0.), (1.51, 0.)], (min(s*5.0, s*8.28), max(s*5.0, s*8.28)), "car_studs", 10))
        for z in (s*4.99, s*8.29): out.append(box((3.02, .008, .030), (0, 0., z), "car_alu", .003, 1))
        # The way out: a line to see, then a ribbed step over the sill.
        z = s*DOOR
        out += [box((.050, .006, 1.60), (-1.485, .0005, z), "car_nosing", .002, 1), box((.300, .030, 1.60), (-1.662, -.0135, z), "car_alu", .003, 1, Z), box((.016, .034, 1.60), (-1.814, -.016, z), "car_nosing", .004, 1)]
        out += [box((.010, .005, 1.56), (-1.545-.0285*i, .0025, z), "car_alu", .0018, 1) for i in range(9)]
        out += screws([(-1.530, .0015, z+k) for k in (-.7, -.23, .23, .7)], (0, 1, 0), .006, "car_steel", 8)
        for x in (-1.27, -.80, .80, 1.27):
            for a, b in ((1.86, 4.80), (8.34, 11.32)): out += [box((.036, .010, b-a), (x, .003, s*(a+b)*.5), "car_alu", 0.), box((.012, .003, b-a-.02), (x, .0075, s*(a+b)*.5), "car_rubber", 0.)]
        around.append(box((.05, 1., 24.), (s*1.60, .5, 0), bevel=0.))
        for r in ROWS:
            for x in (-1.045, 1.045): around.extend([box((.88, .14, .46), (x, .34, s*r), bevel=0.), box((.88, .70, .08), (x, .76, s*(r+.31)), bevel=0.)])
    out.append(box((3.44, .05, 2*LONG-.02), (0, -.045, 0), "car_under", 0.))
    return out, {"floor": False, "reach": .50, "rays": 64, "shade": .6, "around": around}

@prop
def car_pole():
    """A stainless pole from floor to ceiling, each end in a flange."""
    foot = [(.0495, 0.), (.0490, .007), (.0290, .0135), (.0250, .032), (.0175, .035)]
    out = [lathe([(.0175, .03), (.0175, 2.41)], "car_steel", 14, Y), lathe(foot, "car_steel", 18), lathe(foot, "car_steel", 18).turn(180, X).move(y=2.442)]
    return out, {"reach": .12}

# ---- the seats

def pad(rows, mat, to, smooth=70.):
    """Upholstery as rings one inside the next: (half width, half depth, corner, height), closed over the last.
    `to` puts (across, along, height) in place."""
    bm = bmesh.new(); rings_ = [[bm.verts.new(to(x, y, h)) for x, y in rounded(2*w, 2*d, c, 2)] for w, d, c, h in rows]
    for a, b in zip(rings_, rings_[1:]):
        for i in range(len(a)): k = (i+1) % len(a); bm.faces.new((a[i], a[k], b[k], b[i]))
    hub = bm.verts.new(to(0., 0., rows[-1][3]))
    for i in range(len(a)): bm.faces.new((rings_[-1][i], rings_[-1][(i+1) % len(a)], hub))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, X, smooth)

def piped(w, d, c, h, to):
    """A corded seam round a pad."""
    return pad_band([(w, d, c, h-.0042), (w+.0040, d+.0040, c, h-.0012), (w+.0018, d+.0018, c, h+.0036), (w-.0035, d-.0035, c, h+.0040)], to)

def pad_band(rows, to):
    p = pad(rows, "car_piping", to); bmesh.ops.delete(p.bm, geom=[v for v in p.bm.verts if len(v.link_faces) > 6], context='VERTS'); return p

def cushioned():
    """The seat: a firm border, a corded seam, and a top that dips where people sit."""
    to = lambda x, y, h: Vector((x, h, y-.010))
    return [pad([(.200, .222, .030, .314), (.2035, .2265, .032, .345), (.2035, .2265, .032, .391), (.193, .216, .030, .4125), (.150, .172, .030, .4205), (.075, .085, .020, .4155)], "car_cloth", to),
            piped(.2035, .2265, .032, .391, to)]

def backshell():
    """The shell behind: a shallow tray whose edges turn forward round the cushion."""
    bm = bmesh.new(); W, H, NU, NV = .216, .735, 8, 7
    def at(i, j, off):
        a = -1+2*i/NU; a = math.copysign(abs(a)**.6, a); b = 1-(1-j/NV)**1.25; edge = abs(a)**9; top = max(b-.80, 0.)/.20
        n = Vector((a*edge*.9, .25*top, 1.)).normalized()
        return Vector((a*W*(1.-.12*top*top*abs(a)), .37+H*b-.030*edge*top, .262-.052*edge-.020*top*top+.010*math.sin(math.pi*b)))+n*off
    g = [[bm.verts.new(at(i, j, 0.)) for j in range(NV+1)] for i in range(NU+1)]
    for i in range(NU):
        for j in range(NV): bm.faces.new((g[i][j], g[i+1][j], g[i+1][j+1], g[i][j+1]))
    # Its edge, 10 mm thick, and a hand's breadth of the inside.
    loop = [(i, 0) for i in range(NU)]+[(NU, j) for j in range(NV)]+[(i, NV) for i in range(NU, 0, -1)]+[(0, j) for j in range(NV, 0, -1)]
    lip = [bm.verts.new(at(i, j, -.010)) for i, j in loop]; deep = [bm.verts.new(at(i+(0. if 0 < i < NU else .9 if i == 0 else -.9), j+(0. if 0 < j < NV else .9 if j == 0 else -.9), -.010)) for i, j in loop]
    for k, (i, j) in enumerate(loop):
        m = (k+1) % len(loop); c, d = loop[m]
        bm.faces.new((g[i][j], lip[k], lip[m], g[c][d])); bm.faces.new((lip[k], deep[k], deep[m], lip[m]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, "car_shell", Y, 50.)

def squab():
    """The back's upholstery: bolsters at the sides, two sewn channels, a corded edge, and a pad for the head."""
    bm = bmesh.new(); W, NU, Y1, Y2 = .188, 8, .425, .925; seams = (.36, .70)
    bs = sorted({0., .05, .16, .53, .86, .95, 1., *[c+d for c in seams for d in (-.030, 0., .030)]})
    def at(i, b):
        a = -1+2*i/NU; a = math.copysign(abs(a)**.75, a); rim = (1-abs(a)**8)*(1-abs(2*b-1)**12)
        z = .250-(.018+.040*rim)-.012*math.exp(-((b-.28)/.20)**2)*(1-a*a)-.012*math.exp(-((abs(a)-.80)/.14)**2)*rim
        # A crease at each seam, and not a dent.
        if b in seams: z += .009*(1.-abs(a)**6)
        return Vector((a*W, Y1+(Y2-Y1)*b, z))
    grid = [[bm.verts.new(at(i, b)) for b in bs] for i in range(NU+1)]; n = len(bs)
    for i in range(NU):
        for j in range(n-1): bm.faces.new((grid[i][j], grid[i][j+1], grid[i+1][j+1], grid[i+1][j]))
    rim = [g[0] for g in grid]+[grid[-1][j] for j in range(1, n)]+[g[-1] for g in grid[-2::-1]]+[grid[0][j] for j in range(n-2, 0, -1)]
    back = [bm.verts.new((v.co.x*1.01, v.co.y, .243)) for v in rim]
    for i in range(len(rim)): k = (i+1) % len(rim); bm.faces.new((rim[i], rim[k], back[k], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    to = lambda x, y, h: Vector((x, y+(Y1+Y2)*.5, -h))
    # Its sides come forward and its middle is fuller at the neck.
    head = lambda x, y, h: Vector((x, 1.004+y, .240-h*(1.+.35*max(0., 1.-((y+.012)/.06)**2)*(1.-(x/.17)**2))-.022*abs(x/.165)**2.4))
    return [Part(bm, "car_cloth", X, 80.), piped(W-.002, (Y2-Y1)*.5-.002, .012, -.234, to),
            pad([(.156, .066, .020, 0.), (.165, .075, .024, .012), (.165, .075, .024, .030), (.152, .062, .022, .046), (.085, .028, .015, .050)], "car_vinyl", head)]

@prop
def car_seat():
    """Two places facing -z with the aisle at -x: moulded shells on cast legs, .45 m from middle to middle."""
    out = []; back = lambda parts: [p.turn(9.7, X, (0, .40, .215)) for p in parts]
    for x in (-.225, .225):
        tray = pad([(.150, .150, .030, .284), (.205, .210, .045, .290), (.2125, .2175, .050, .298), (.2125, .2175, .050, .310), (.195, .200, .040, .316)], "car_shell", lambda x, y, h: Vector((x, h, y-.005)))
        # Behind, a table folded up for whoever sits in the next row.
        table = [box((.300, .220, .014), (0, .78, .279), "car_poly", .005, 1), box((.050, .018, .010), (0, .906, .283), "car_alu", 0.), box((.19, .010, .012), (0, .664, .277), "car_alu", 0.)]
        for p in [tray, *cushioned()]+back([backshell(), *squab(), *table]): p.piece = random.random(); out.append(p.move(x))
    # Arms: a pad on a moulded cheek at each side.
    cheek = [(-.075, .600), (.020, .565), (.075, .500), (.085, .410), (.060, .300), (.205, .300), (.232, .420), (.250, .560), (.215, .602)]
    for x in (-.446, 0., .446):
        out += [box((.038, .026, .300), (x, .614, .062), "car_vinyl", .009, 1), slab(cheek[::-1], .014, "car_poly", .004, 1, "zy", Y).move(x)]
    # A handle on the aisle shoulder.
    grip = bend([(-.436, .80, .272), (-.470, .82, .280), (-.470, 1.075, .325), (-.430, 1.105, .331), (-.365, 1.105, .331)], .03, 2)
    out.append(sweep(grip, tube(.0095, 7), "car_alu"))
    # What it stands on: a beam, two cast legs bolted to the floor's rails.
    out.append(box((.900, .055, .075), (.03, .252, .035), "car_alu", .010, 1, X))
    leg = [(-.150, .0), (.190, .0), (.190, .014), (.120, .030), (.085, .070), (.075, .240), (-.010, .240), (-.040, .080), (-.075, .030), (-.150, .014)]
    for x in (-.245, .225):
        out.append(slab([(z, y) for z, y in leg[::-1]], .046, "car_alu", .007, 1, "zy", Y).move(x, .010, 0))
        for z in (-.115, .155): out.append(peg((x, .022, z), (x, .034, z), .011, "car_alu", 6))
    return out, {"reach": .30, "rays": 40}

@prop
def car_seat_far():
    """The same pair from eight metres and more."""
    out = []; back = lambda parts: [p.turn(9.7, X, (0, .40, .215)) for p in parts]
    for x in (-.225, .225):
        base = pad([(.205, .222, .040, .300), (.2055, .2285, .034, .391), (.180, .200, .030, .420)], "car_cloth", lambda x, y, h: Vector((x, h, y-.010)))
        rest = pad([(.186, .250, .014, -.243), (.186, .250, .014, -.226), (.160, .215, .014, -.186)], "car_cloth", lambda x, y, h: Vector((x, y+.675, -h)))
        head = pad([(.160, .072, .020, -.243), (.160, .072, .020, -.212), (.120, .045, .020, -.190)], "car_vinyl", lambda x, y, h: Vector((x, y+1.004, -h)))
        shell = pad([(.200, .355, .060, -.232), (.214, .365, .070, -.236), (.205, .355, .060, -.262)], "car_shell", lambda x, y, h: Vector((x, y+.735, -h)))
        out += [p.move(x) for p in [base, *back([rest, head, shell, box((.300, .220, .014), (0, .78, .272), "car_poly", 0.)])]]
    for x in (-.446, 0., .446): out += [box((.038, .026, .300), (x, .614, .062), "car_poly", 0.), box((.014, .30, .13), (x, .45, .15), "car_poly", 0.)]
    out.append(sweep([(-.436, .80, .272), (-.470, .83, .283), (-.470, 1.075, .325), (-.440, 1.105, .331), (-.365, 1.105, .331)], tube(.0095, 4), "car_alu"))
    out.append(box((.900, .055, .075), (.03, .252, .035), "car_alu", 0., 1, X))
    for x in (-.245, .225): out += [box((.046, .24, .085), (x, .13, .033), "car_alu", 0.), box((.046, .016, .34), (x, .018, .02), "car_alu", 0.)]
    return out, {"reach": .30, "rays": 40}

# ---- the ends

@prop
def car_end():
    """The wall at the +z end of the middle car, and its door."""
    out = []; L = LONG; z = L-.2; F = Flat((0, 0, z), -X, Y); lay = lambda p, u, v, h=0.: out.append(onto(p, F, u, v, h))
    lower = [(.572, .145), (1.590, .145), (1.590, .792), (.572, .792)]
    upper = [(.572, .800), (1.600, .800), (1.655, .862), (1.625, 1.30), (1.560, 1.75), (1.496, 2.062), (1.458, 2.140), (1.362, 2.306), (1.235, 2.415), (1.235, 2.480), (.572, 2.480)]
    for s in (-1, 1):
        for shape, mat in ((lower, "car_low"), (upper, "car_wall")):
            pts = [(s*x, y) for x, y in shape]; out.append(slab(pts if s > 0 else pts[::-1], .020, mat, .003, 2, "xy", X).move(z=z+.010))
        # Kick strip, the door's frame, and the seal its leaf shuts against.
        out += [box((1.06, .145, .024), (s*1.05, .070, z+.010), "car_sill", .004, 2), box((.062, 2.03, .058), (s*.533, 1.015, z-.004), "car_alu", .008, 2, Y), box((.012, 1.98, .030), (s*.500, .992, z+.002), "car_rubber", .003, 1, Y)]
        # Low on each side, where the air goes back.
        lay(oblong(.46, .13, "car_rubber"), s*1.07, .30, .0008)
        for i in range(7): out.append(box((.46, .009, .012), (s*1.07, .245+.0185*i, z-.004), "car_low", 0.))
        for x in (-.236, .236): out.append(box((.012, .145, .014), (s*1.07+x, .30, z-.004), "car_low", .003, 1))
    out += [slab([(-.565, 2.030), (.565, 2.030), (.565, 2.480), (-.565, 2.480)], .020, "car_wall", .003, 2, "xy", X).move(z=z+.010), box((1.128, .055, .058), (0, 2.000, z-.004), "car_alu", .008, 2, X), box((3.1, 2.40, .010), (0, 1.22, z+.026), "car_rubber", 0.)]
    # The leaf: a tall window, a plate for feet, a pull, a button.
    c = (-.265, .265, .86, 1.78); o = lambda g: outline(c, .06, g, 5, 1)
    out += [panel(F, run(-.494, .494, .5, gap=0., extra=[c[0]-.03, *c[:2], c[1]+.03]), run(.012, 1.972, .5, gap=0., extra=[c[2]-.03, *c[2:], c[3]+.03]), "car_sill", -.006, [c], grain=Y), fillets(F, c, .06, "car_sill", -.006, k=5),
            rings(F, [(o(.010), -.006), (o(.007), .000), (o(-.004), .001), (o(-.010), -.004), (o(-.010), -.012)], "car_rubber"), rings(F, [(o(-.008), -.011), (o(-.03), -.011)], "car_tint", close=True)]
    out.append(box((.972, .235, .003), (0, .140, z+.0045), "car_alu", .001, 1, X)); out += screws([(x, y, z+.003) for x in (-.46, 0., .46) for y in (.040, .240)], (0, 0, -1), .005, "car_steel", 8)
    out.append(sweep(bend([(-.385, .90, z+.006), (-.385, .90, z-.044), (-.385, 1.26, z-.044), (-.385, 1.26, z+.006)], .022, 4), .0105, "car_steel", grain=Y))
    out += [box((.070, .130, .014), (.655, 1.08, z-.006), "car_alu", .006, 2), peg((.655, 1.095, z-.012), (.655, 1.095, z-.019), .025, "car_go", 20, .002), peg((.655, 1.095, z-.017), (.655, 1.095, z-.024), .018, "car_alu", 20, .002)]
    # The board: a dark screen in a shallow case, which the lettering stands on.
    out += [box((1.300, .225, .030), (0, 2.115, z-.012), "car_poly", .009, 3, X), box((1.230, .165, .004), (0, 2.115, z-.0285), "car_tint", .001, 1, X)]
    # An extinguisher behind a door on one side, what the car is on the other.
    out += [panel(F, run(.70, 1.08, 1.), run(.96, 1.50, 1.), "car_wall", .006, grain=X), box((.386, .546, .002), (-.89, 1.23, z-.0006), "car_rubber", 0.)]
    bottle = [(-.022, -.055), (.022, -.055), (.022, .020), (.014, .032), (.006, .034), (.006, .044), (.030, .050), (.028, .057), (-.006, .050), (-.006, .034), (-.014, .032), (-.022, .020)]
    lay(oblong(.17, .17, "car_red"), .89, 1.31, .0068); lay(mark(bottle, "car_sign"), .885, 1.31, .0076); lay(words("EXTINGUISHER", .014), .89, 1.19, .0068); lay(disc(.016, "car_alu", 0., 16), .735, 1.23, .0072)
    lay(words("CAR", .030), -1.02, 1.545, .0006); lay(words("2", .150, "car_ink", .012), -1.02, 1.42, .0006)
    return out, {"floor": False, "reach": .22, "rays": 40}

@prop
def car_gangway():
    """Outside the same end: its frame, and folds of rubber to the next car."""
    out = []; L = LONG
    S = Skin(HALF, True); ring = [tuple(S(0, S.long*i/44, -.003).xy) for i in range(45)]
    out.append(slab(ring[::-1], .16, "car_under", .010, 2, "xy", X).move(z=L-.082))
    bm = bmesh.new(); rows = []; shape = rounded(2.86, 2.86, .42, 5)
    for w, b in [(L+.078*k+a, b) for k in range(6) for a, b in ((0, .0), (.02, .045), (.045, .045), (.07, .0))]+[(L+.478, .0)]:
        rows.append([bm.verts.new((x*(1.+b/1.43), 1.20+y*(1.+b/1.43), w)) for x, y in shape])
    for a, b in zip(rows, rows[1:]):
        for i in range(len(shape)): k = (i+1) % len(shape); bm.faces.new((a[i], a[k], b[k], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); out.append(Part(bm, "car_bellows", X, 25.))
    return out, {"floor": False, "reach": .22, "rays": 40}

# ---- the end car

def ribbon(S, line, wide, h=.0011, mat="car_rubber", closed=False):
    """A joint drawn on a surface."""
    bm = bmesh.new(); n = len(line); pts = [S(u, v, h) for u, v in line]; rows = []
    for i, (u, v) in enumerate(line):
        d = pts[(i+1) % n if closed else min(i+1, n-1)]-pts[(i-1) % n if closed else max(i-1, 0)]; s = d.cross(S(u, v, h+.01)-pts[i]).normalized()*wide*.5
        rows.append((bm.verts.new(pts[i]+s), bm.verts.new(pts[i]-s)))
    for a, b in list(zip(rows, rows[1:]))+([(rows[-1], rows[0])] if closed else []): bm.faces.new((a[0], b[0], b[1], a[1]))
    bm.normal_update(); u, v = line[0]
    if bm.faces[:][0].normal.dot(S(u, v, .01)-S(u, v)) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return Part(bm, mat, Z, 80.)

def patch(S, u0, u1, half, mat, h, edge, nu, nv, power):
    """A rounded patch across the middle of a whole skin, its rim turned down to `edge`."""
    bm = bmesh.new(); v = S.long*.5; sn = lambda i, n: math.sin(math.pi*.5*(-1+2*i/n)); grid = []
    for i in range(nu+1):
        a = sn(i, nu); w = max(1.-abs(a)**power, 0.)**(1./power)*half*(1.-.05*(a+1))
        grid.append([bm.verts.new(S(u0+(u1-u0)*(a+1)*.5, v+sn(j, nv)*w, edge if i in (0, nu) or j in (0, nv) else h)) for j in range(nv+1)])
    flip = turned(S, (u0+u1)*.5, v)
    for a, b in zip(grid, grid[1:]):
        for j in range(nv): f = (a[j], b[j], b[j+1], a[j+1]); bm.faces.new(f[::-1] if flip else f)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return Part(bm, mat, X, 80.)

@prop
def car_nose():
    """An end car, its nose at -z: the same skin, its windows dark, a door each side for the crew."""
    S = Front(); W = S.long; L = LONG; out = []; seam, sill, head = S.up(-.13), S.up(.84), S.up(HEAD); s0, s1 = S.up(STRIPE[0]), S.up(STRIPE[1])
    nose = [START-NOSE*(1-(1-i/22)**1.9) for i in range(23)]; crew = (10.75, 11.50); front = -3.4
    lines = lambda a, b, ends=(1, 1), step=2.4, extra=(): run(a, b, step, ends, gap=.0022, extra=[z for z in nose if a < z < b]+list(extra))
    for T in (S, Swap(S)):
        for a, b in ((front, 1.1), (1.1, 5.85), (5.85, crew[0]), crew, (crew[1], L)):
            us = lines(a, b, (a != front, 1))
            out += [panel(T, us, run(seam, s0, .16, (1, 0)), "car_body"), panel(T, us, plain(s0, s1), "car_stripe"), panel(T, us, plain(s1, sill, .12), "car_body"), panel(T, us, plain(S.up(PIN[0]), S.up(PIN[1])), "car_ink", .0007)]
        hatch = (L-.02-front)/8
        for i in range(8): out += skirt(T, L-.02-hatch*(i+1), L-.02-hatch*i, i in (1, 4, 6), 0., seam-.004)
        a = front+.35; step = (crew[0]-a)/6
        for i in range(6): out.append(panel(T, lines(a+step*i, a+step*(i+1)), run(sill, head, .33), "car_tint"))
        # The crew's door, with a small window and a recessed handle.
        w = (crew[0]+.16, crew[1]-.16, S.up(1.12), S.up(1.90)); g = lambda k: outline(w, .06, k, 4, 4)
        out += [panel(T, run(*crew, .5, extra=w[:2]), run(sill, head, .16, (0, 1), extra=w[2:]), "car_body", holes=[w]), fillets(T, w, .06, "car_body"),
                rings(T, [(g(0.), 0.), (g(-.008), .001), (g(-.014), -.006)], "car_rubber"), panel(T, plain(*w[:2]), plain(*w[2:], .2), "car_tint", -.007),
                onto(oblong(.035, .150, "car_rubber"), T, crew[0]+.07, S.up(1.02), .0015), panel(T, lines(crew[1], L), run(sill, head, .16, (0, 1)), "car_body"),
                panel(T, lines(front, a, (0, 0)), plain(sill, head, .16), "car_body"), panel(T, lines(front, L-.01, (0, 0), 30.), plain(seam-.02, head+.02, .2), "car_rubber", -.013),
                panel(T, lines(front, L-.01, (0, 0), 30.), plain(.02, seam+.03, .3), "car_rubber", -.062)]
    for a, b in ((front, 1.1), (1.1, 5.85), (5.85, L)): out.append(panel(S, lines(a, b, (a != front, 1)), run(head, W-head, .17, (0, 0)), "car_body"))
    out.append(panel(S, lines(front, L-.01, (0, 0), 30.), plain(head, W-head, .3), "car_rubber", -.013))
    # The nose itself, with a hole each side for a lamp.
    lamp = LAMP(S); holes = [lamp, (lamp[0], lamp[1], W-lamp[3], W-lamp[2])]
    us = sorted({(z, 0.) for z in nose if z < front-.02} | {(front, 0.), (lamp[0], 0.), (lamp[1], 0.)})
    for a, b, mat in ((0., seam, "car_skirt"), (seam, s0, "car_body"), (s0, s1, "car_stripe"), (s1, W-s1, "car_body"), (W-s1, W-s0, "car_stripe"), (W-s0, W-seam, "car_body"), (W-seam, W, "car_skirt")):
        out.append(panel(S, us, plain(a, b, .17) if mat != "car_body" or b-a < 1. else run(a, b, .20, (0, 0), extra=[*lamp[2:], *holes[1][2:]]), mat, holes=holes, smooth=70.))
    for T in (S, Swap(S)): out += [fillets(T, lamp, .10, "car_body", k=5), panel(T, us, plain(S.up(PIN[0]), S.up(PIN[1])), "car_ink", .0009), ribbon(T, [(z, seam) for z, _ in us], .009)]
    # Behind, the end frame; beneath, a tray, so that nothing shows through.
    ring = [tuple(S(L, W*i/36, -.003).xy) for i in range(37)]; out.append(slab(ring[::-1], .05, "car_under", .010, 1, "xy", X).move(z=L-.027))
    bm = bmesh.new(); rows = [[bm.verts.new(S(z, v, -.002)) for v in (0., W)] for z in [L]+[q for q in nose if q > START-NOSE+.05]]
    for a, b in zip(rows, rows[1:]): bm.faces.new((a[0], a[1], b[1], b[0]))
    bm.normal_update()
    if bm.faces[:][0].normal.y > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    out.append(Part(bm, "car_under", Z)); out += fairing(1.6, 11.6, [(7.2, 9.2)], 9)
    out.append(slab([(2.35, 3.02), (2.62, 3.24), (2.74, 3.25), (2.86, 3.02)][::-1], .035, "car_rubber", .012, 2, "zy", Z))
    return out, {"floor": False, "reach": .3, "rays": 24}

LAMP = lambda S: (-10.55, -9.95, S.up(.98), S.up(1.42))

@prop
def car_face():
    """What is set in the nose: its glass, wipers and lamps, and the joints of what opens."""
    S = Front(); W = S.long; out = []; lamp = LAMP(S); seam = S.up(-.13)
    # The windscreen: a black mask, and in it two panes that meet at a post, each with its wiper.
    zf, zb = -8.55, -5.15
    out += [patch(S, zf-.10, zb+.42, 1.48, "car_tint", .014, -.020, 18, 20, 3.2), patch(S, zf+.02, zb+.02, 1.34, "car_screen", .022, .0130, 14, 16, 3.4), ribbon(S, [(zf+.05+(zb-zf-.08)*i/12, W*.5) for i in range(13)], .022, .0242, "car_tint")]
    for s in (-1, 1):
        arm = [(zf+.02, W*.5+s*.16), (zf+.20, W*.5+s*.24), (zf+.42, W*.5+s*.62), (zf+.50, W*.5+s*.98)]
        out += [sweep([S(u, v, .038) for u, v in arm], [(.008, 0.), (0., .008), (-.008, 0.), (0., -.008)], "car_rubber"), onto(peg((0, 0, 0), (0, 0, .046), .022, "car_rubber", 10), S, *arm[0])]
    # Lamps, each in a bowl: two white over a red bar.
    for T in (S, Swap(S)):
        o = lambda g: outline(lamp, .10, g, 5, 2); vm = (lamp[2]+lamp[3])*.5
        out += [rings(T, [(o(0.), 0.), (o(-.006), .002), (o(-.014), -.004), (o(-.040), -.075)], "car_rubber"), rings(T, [(o(-.040), -.075), (o(-.09), -.080)], "car_tint", close=True)]
        for u in (lamp[0]+.17, lamp[0]+.34):
            out += [onto(lathe([(.052, .030), (.050, .012), (.036, -.010), (0, -.016)], "car_alu", 16).turn(90, X), T, u, vm+.045, -.055), onto(lathe([(.040, 0), (.030, .014), (0, .020)], "car_head", 14).turn(90, X), T, u, vm+.045, -.066)]
        out.append(onto(box((.40, .036, .014), (0, 0, 0), "car_tail", .005, 1), T, lamp[0]+.27, vm-.075, -.066))
    # The joint round the nose's moulding, and a cover over the coupler.
    out += [ribbon(S, [(-9.35, seam+(W-2*seam)*i/48) for i in range(49)], .008), ribbon(S, [(-11.55-.40*math.cos(2*math.pi*i/32), W*.5+1.02*math.sin(2*math.pi*i/32)) for i in range(32)], .008, closed=True)]
    return out, {"floor": False, "reach": .12, "rays": 32}

# ---- shadows

def cast(S, a, b, v0, v1, step=.35, thick=.08):
    """A coarse piece of a side with a back to it, for the sun's shadow only."""
    return [panel(S, plain(a, b, 2.5), plain(v0, v1, step), "car_shade", -.02), panel(S, plain(a, b, 2.5), plain(v0, v1, step), "car_shade", -.02-thick, inward=True)]

@prop
def car_shade():
    """What the middle car throws a shadow with."""
    L = LONG; right, left = [], []; sill, head, top = Y0(.84), Y0(HEAD)-.045, B.long
    for side, doors in ((right, False), (left, True)):
        for a, b in ([(-L, -7.3), (-5.7, 5.7), (7.3, L)] if doors else [(-L, L)]): side += cast(B, a, b, 0., sill+.045)
        side += cast(B, -L, L, head, top)
        panes = LEFT if doors else RIGHT; ends = [(-L, panes[0][0]+.075), (panes[-1][1]-.075, L)]
        for a, b in ends+(POCKETS if doors else []): side += cast(B, a, b, sill, head, .7)
        for a, b in panes: side += [bar(B, (e-.075, e+.075), (sill, head), (-.11, -.01), "car_shade", 0., .7) for e in (a, b)]
        for r in ROWS:
            for z in (-r, r):
                s = 1 if z > 0 else -1
                side += [box((.89, .12, .46), (1.045, .36, z), "car_shade", 0.), box((.87, .72, .07), (1.045, .76, 0), "car_shade", 0.).turn(9.7*s, X, (1.045, .40, 0)).move(z=z+.245*s)]
    ends = [box((3.2, 2.5, .15), (0, 1.25, s*(L-.12)), "car_shade", 0.) for s in (-1, 1)]
    return [right, other(left), ends], {"floor": False, "rays": 1}

@prop
def car_leaf_shade():
    v = (Y0(0.), Y0(.84)+.08, Y0(2.0), Y0(2.085)); h = (INNER, LEAF)
    return other([bar(B, u, (a, b), h, "car_shade", 0., .7) for u, a, b in (((-.43, .43), v[0], v[1]), ((-.43, .43), v[2], v[3]), ((-.43, -.29), v[1], v[2]), ((.29, .43), v[1], v[2]))]), {"floor": False, "rays": 1}

@prop
def car_nose_shade():
    S = Front(); us = plain(-1.9, LONG, 5.)[::1]; nose = [(START-NOSE*(1-(1-i/8)**1.9), 0.) for i in range(9)][::-1]
    return [panel(S, nose[:-1]+us, plain(0., S.long, .45), "car_shade", -.03), box((2.6, .05, 14.), (0, -.70, 5.2), "car_shade", 0.)], {"floor": False, "rays": 1}

def number(k):
    """What is lettered on a car's sides."""
    out = []; S = B if k == 2 else Front()
    for s in (-1, 1):
        T = Seen(S, s)
        for z in ((11.98,) if k != 2 else (-12.05, 12.05)): out.append(onto(words(str(k), .26, "car_ink", .010), T, -s*z, B.up(1.46), .002))
        # Beside each door, on the glass: which it is, and a button.
        if k == 2 and s < 0:
            for z, name in ((-5.3, "A"), (7.7, "B")):
                out.append(onto(words("2"+name, .095, "car_sign", .008), T, z, B.up(1.52), .0012))
                out += [onto(lathe([(.040, 0), (.040, .005), (.037, .008), (.029, .008)], "car_alu", 24).turn(90, X), T, z, B.up(1.16)), onto(lathe([(.029, .006), (.027, .009), (.022, .009)], "car_go", 24).turn(90, X), T, z, B.up(1.16)),
                        onto(lathe([(.022, .008), (.020, .011), (0, .012)], "car_alu", 20).turn(90, X), T, z, B.up(1.16)), onto(words("DOOR", .016, "car_sign"), T, z, B.up(1.085), .0012)]
        if k != 2: out.append(onto(words("CRESCENT", .20, "car_ink", .012), T, -s*3.2, B.up(.31), .0012))
    return out, {"floor": False, "rays": 1}

@prop
def car_no1(): return number(1)
@prop
def car_no2(): return number(2)
@prop
def car_no3(): return number(3)

# ---- what carries it

@prop
def car_bogie():
    """Three metres of the running gear: arms that reach under the guideway's edge, the magnets that lift it and those that guide
    it. The beam's edge is at x 1.24 from y -.76 to -1.12, and slopes in under that."""
    half = [box((.10, .22, 3.00), (1.42, -.72, 0), "car_under", .012, 1), box((.075, .270, 2.96), (1.315, -.940, 0), "car_magnet", .008, 1)]
    # A long cover over the magnets that guide it, in the skirt's line, stiffened along its middle.
    cover = [(1.462, -.80), (1.478, -.90), (1.478, -1.10), (1.440, -1.185)]
    half.append(strip([(x, y) for x, y in cover[::-1]][::-1], (-1.49, 1.49), "car_under", 1)); half.append(box((.012, .030, 2.94), (1.482, -1.0, 0), "car_under", 0.))
    arm = [(1.375, -.62), (1.455, -.62), (1.492, -.90), (1.492, -1.12), (1.440, -1.33), (1.300, -1.475), (.960, -1.640), (.905, -1.600), (.930, -1.545), (1.215, -1.405), (1.350, -1.265), (1.385, -1.10)]
    for z in (-1.13, 0., 1.13): half.append(slab(arm[::-1], .16, "car_under", .014, 1, "xy", Y).move(z=z))
    for z in (-.75, .75): half += [p.turn(-30, Z).move(1.075, -1.375, 0) for p in [box((.400, .095, 1.40), (0, 0, z), "car_magnet", .010, 1)]+[box((.350, .022, .10), (0, .052, z-.52+.26*k), "car_under", 0.) for k in range(5)]]
    return [half, other(half)], {"floor": False, "reach": .25, "rays": 32}

main()

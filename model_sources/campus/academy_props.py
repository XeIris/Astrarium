"""What stands in the library, the lecture hall, the planetarium, her own room and the grounds between them.

A part faces +z, toward whoever uses it; what hangs on a wall has its back at z = 0. A chair's sitter
faces +z too. The books and what is printed are academy.py's pictures.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *

TAU = math.tau
OAK, STEEL, DARK, PALE = "room_oak", "room_steel", "room_dark", "room_solid"

def b(size, at, mat=OAK, bevel=.004, grain=None):
    """A box with one cut to its edges, or none where nobody could see it."""
    return box(size, at, mat, bevel=bevel if min(size) > .009 else 0, segments=1, grain=grain)

def ngon(r, n=6): return [(r*math.cos(TAU*k/n), r*math.sin(TAU*k/n)) for k in range(n)]

def flat(w, h): return [(-w/2, -h/2), (w/2, -h/2), (w/2, h/2), (-w/2, h/2)]

def bar(a, z, r, mat=STEEL, sides=8):
    """A thin rod, its ends cut square."""
    a, z = Vector(a), Vector(z); y = z-a; p = lathe([(0, 0), (r, 0), (r, y.length), (0, y.length)], mat, sides, y.normalized())
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(y.normalized()).to_matrix())
    return p.move(*a)

def wire(path, r, mat=STEEL, n=6, closed=False): return sweep(path, ngon(r, n), mat, closed)

def loft(rings, mat, caps=True, grain=None, smooth=60.):
    """A skin over closed rings of as many points each."""
    bm = bmesh.new(); rows = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rows[0])
    for lo, hi in zip(rows, rows[1:]):
        for i in range(n): bm.faces.new((lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]))
    if caps: bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, grain, smooth)

def oval(y, rx, rz, x=0., z=0., sides=14, power=2.3):
    out = []
    for i in range(sides):
        c, s = math.cos(TAU*i/sides), math.sin(TAU*i/sides)
        out.append((x+rx*math.copysign(abs(c)**(2/power), c), y, z+rz*math.copysign(abs(s)**(2/power), s)))
    return out

def shape(part, f):
    for v in part.bm.verts: v.co = Vector(f(v.co))
    return part

def seats(parts, at=(0, 0, 0), turn=0.):
    return [p.turn(turn).move(*at) for p in parts]

# ---- pictures

class Picture(Part):
    """A rectangle of a picture, `corner` its top left there in metres. It stays on it however it is moved or turned."""
    def __init__(self, bm, mat, corner): self.corner = corner; super().__init__(bm, mat); self.piece = .5
    def _axes(self): self.bm.verts.ensure_lookup_table(); a, q, _, d = [v.co for v in self.bm.verts]; return d, (q-a).normalized(), (d-a).normalized()
    @property
    def grain(self): return self._axes()[1]
    @grain.setter
    def grain(self, _): pass
    @property
    def shift(self): at, right, up = self._axes(); return self.corner[0]-at.dot(right), 1.-self.corner[1]-at.dot(up)

def picture(corner, size, at, right=X, up=Y, mat="acad_print", scale=1.):
    at, right, up = Vector(at), Vector(right).normalized(), Vector(up).normalized(); bm = bmesh.new()
    bm.faces.new([bm.verts.new(at+right*(size[0]*.5*p)+up*(size[1]*.5*q)) for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    return Picture(bm, mat, corner)

def cover(k, at, right=X, up=Y): return picture(((k % 4)*.25+.0215, (k//4)*.2803+.002), (.206, .276), at, right, up)
def spread(k, at, turn=0.):
    a = math.radians(turn); return picture((k*.3125+.001, .8448), (.302, .152), at, (math.cos(a), 0, -math.sin(a)), (-math.sin(a), 0, -math.cos(a)))
def note(k, at, right=X, up=Y): return picture((.6328+.0898*k, .8448), (.080, .069), at, right, up)

# ---- books

_space = {}
def runs():
    import numpy as np
    if not _space:
        src = (pathlib.Path(__file__).parent/"academy.py").read_text(); _space["np"] = np
        exec(src[src.index("BOOK_ROWS"):src.index("CLOTHS")], _space)
    return _space["runs"]()

def books(x0, y, row, side=1, back=0., upto=1.2, since=0.):
    """Row `row` of the picture's books from x0 on a shelf at height y, whose back is at z = `back`. `side` -1 faces them to -z."""
    out = []; deep = .27
    for r, a, z, tall, d, _ in runs():
        if r != row or z > upto+1e-6 or a < since-1e-6: continue
        l, h = x0+a+.0006, x0+z-.0006; f, k = back+max(d, .16), back+.012; top = y+tall-.002; bm = bmesh.new()
        v = [bm.verts.new(p) for p in ((l, y, f), (h, y, f), (h, top, f), (l, top, f))]; bm.faces.new(v); p = Part(bm, "acad_books", X); p.shift = (-x0, row*.3-.2-y); out.append(p)
        bm = bmesh.new(); q = [bm.verts.new(p) for p in ((l, top, f), (h, top, f), (h, top, k), (l, top, k))]; bm.faces.new(q)
        e = [bm.verts.new(p) for p in ((l, y, f), (l, top, f), (l, top, k), (l, y, k))]; bm.faces.new(e); e = [bm.verts.new(p) for p in ((h, y, k), (h, top, k), (h, top, f), (h, y, f))]; bm.faces.new(e); out.append(Part(bm, "room_paper", X))
    if side < 0:
        for p in out:
            p.turn(180); p.grain = -X
    return out

def closed_book(at, turn=0., mat="room_accent", size=(.16, .028, .23)):
    w, t, d = size; out = [b((w, .003, d), (0, .0015, 0), mat, 0), b((w, .003, d), (0, t-.0015, 0), mat, 0), b((.004, t, d), (-w/2+.002, t/2, 0), mat, 0), b((w-.010, t-.006, d-.010), (.001, t/2, 0), "room_paper", 0)]
    return seats(out, at, turn)

def open_book(k, at, turn=0.):
    """Lying open: two leaves of pages that rise to the fold."""
    out = [b((.312, .004, .162), (0, .002, 0), "room_weave", 0), b((.300, .016, .150), (0, .012, 0), "room_paper", .006)]
    return seats(out, at, turn)+[spread(k, (at[0], at[1]+.0206, at[2]), turn)]

def mug(x, y, z, mat=PALE):
    return [lathe([(0, .004), (.036, 0), (.040, .088), (.036, .088), (.034, .070), (0, .070)], mat, 14).move(x, y, z), sweep([(x+.037, y+.074, z), (x+.062, y+.066, z), (x+.060, y+.032, z), (x+.037, y+.022, z)], ngon(.005, 5), mat)]

def stone(at, r, seed, mat="room_rock"):
    rnd = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.)
    cuts = [(Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized(), rnd.uniform(.6, .88)) for _ in range(10)]+[(Vector((0, -1, 0)), .5)]
    for v in bm.verts:
        for n, d in cuts:
            over = v.co.dot(n)-d
            if over > 0: v.co -= n*over*.92
    bmesh.ops.scale(bm, verts=bm.verts, vec=(r*rnd.uniform(1., 1.4), r, r))
    return Part(bm, mat, X, 28.).move(at[0], at[1]+r*.5, at[2])

# ---- the library

ROWS = (.115, .445, .775, 1.105, 1.435, 1.765)

def bookcase(seed, high=6, two=True):
    r = random.Random(seed); out = []; top = ROWS[high-1]+.33 if high < 7 else 0
    out += [b((2.34, .10, .44 if two else .30), (0, .05, 0 if two else .17), DARK, 0)]
    for x in (-1.185, 0, 1.185): out.append(b((.030, top-.02, .56 if two else .33), (x, top/2+.01, 0 if two else .165), OAK, .003, Y))
    for i, y in enumerate(ROWS[:high]): out.append(b((2.36, .024, .54 if two else .32), (0, y-.012, 0 if two else .163), OAK, .002, X))
    out.append(b((2.44, .032, .60 if two else .35), (0, top+.008, 0 if two else .172), OAK, .004, X)); out.append(b((2.34, top-.12, .012), (0, top/2+.05, 0 if two else .008), OAK, 0, X))
    # A run of books on every shelf but where some are out, and there a bookend.
    for side in ((1, -1) if two else (1,)):
        for i in range(high):
            for bay in (0, 1):
                k = r.randrange(4); fill = r.random(); x0 = -1.168+1.186*bay; a, z = (0., 1.2) if fill < .5 else ((0., r.uniform(.6, 1.)) if fill < .82 else (r.uniform(.2, .5), 1.2))
                got = books(x0-.014, ROWS[i], k, side, .010 if two else .014, min(z, 1.17), a if a else 0.); out += got
                if fill >= .5 and got:
                    end = x0-.014+(max([q for w, p, q, *_ in runs() if w == k and q <= min(z, 1.17)], default=0) if not a else min([p for w, p, q, *_ in runs() if w == k and p >= a], default=1.))
                    c = b((.004, .15, .11), (end+(.004 if not a else -.004), ROWS[i]+.075, .13), STEEL, 0); out.append(c.turn(180) if side < 0 else c)
    return out, top

@prop
def acad_case_a():
    """A double bookcase 2.4 m long, .56 deep and 2.1 high, with what it holds written at each end."""
    out, _ = bookcase(3)
    for s in (-1, 1): out += [b((.006, .15, .20), (s*1.203, 1.55, 0), DARK, 0), b((.004, .012, .13), (s*1.207, 1.57, 0), PALE, 0), b((.004, .008, .09), (s*1.207, 1.545, .02*s), PALE, 0)]
    return out, {"reach": .28, "rays": 32}

@prop
def acad_case_b():
    out, _ = bookcase(8); return out, {"reach": .28, "rays": 32}

@prop
def acad_low():
    """A double bookcase to lean on, 1.12 m high, with books stood on it to be picked up."""
    out, top = bookcase(5, 3); y = top+.024
    for x, k, t in ((-.72, 1, -8), (.10, 6, 5), (.78, 9, -3)):
        out += [cover(k, (0, .138, .011)).turn(-14, X).turn(t).move(x, y+.004, .02), b((.21, .28, .018), (0, .138, 0), "room_paper", 0).turn(-14, X).turn(t).move(x, y+.004, .02), b((.10, .012, .11), (0, .006, .0), STEEL, .001).turn(t).move(x, y, 0)]
    return out, {"reach": .28, "rays": 32}

@prop
def acad_wallcase():
    """A bookcase built in against a wall, 2.4 m wide and 3 high, with cupboards below and a rail for the ladder."""
    out = [b((2.34, .08, .40), (0, .04, .22), DARK, 0), b((2.40, .034, .47), (0, .80, .235), OAK, .004, X)]
    for k in range(4): out += [b((.585, .69, .022), (-.885+.59*k, .435, .445), OAK, .002, Y), b((.012, .10, .014), (-.885+.59*k+(.25 if k % 2 == 0 else -.25), .70, .462), STEEL, .002)]
    out += [b((2.36, .70, .42), (0, .43, .222), OAK, 0, X), b((2.36, 2.16, .012), (0, 1.90, .008), OAK, 0, X), b((2.44, .05, .37), (0, 3.0, .185), OAK, .004, X)]
    for x in (-1.185, 0, 1.185): out.append(b((.030, 2.16, .33), (x, 1.90, .165), OAK, .003, Y))
    r = random.Random(12)
    for i in range(6):
        y = .85+.355*i
        if i: out.append(b((2.36, .024, .32), (0, y-.012, .163), OAK, .002, X))
        for bay in (0, 1):
            upto = 1.17 if r.random() < .6 else r.uniform(.5, 1.)
            out += books(-1.182+1.186*bay, y, r.randrange(4), 1, .014, upto)
    out += [bar((-1.2, 2.62, .40), (1.2, 2.62, .40), .013, "brass", 10)]+[b((.018, .03, .09), (x, 2.62, .36), "brass", .002) for x in (-1.05, 0, 1.05)]
    return out, {"reach": .3, "rays": 32}

@prop
def acad_ladder():
    """The ladder that goes with it, leaning on the rail at y = 2.62, z = .40."""
    out = []; foot, head = Vector((0, .05, .95)), Vector((0, 2.66, .43)); way = (head-foot).normalized()
    for s in (-1, 1):
        a = foot+X*s*.22; out.append(sweep([a, head+X*s*.20], flat(.030, .065), OAK)); out += [cyl((s*.22-.014, .045, .955), (s*.22+.014, .045, .955), .045, "room_gasket", sides=14), wire([head+X*s*.20-Y*.03, head+X*s*.20+Vector((0, .02, -.04)), head+X*s*.20+Vector((0, -.05, -.06))], .008, "brass")]
    for k in range(8): c = foot+way*(.22+.30*k); out.append(b((.42, .026, .085), c, OAK, .003, X))
    return out, {"reach": .15}

@prop
def acad_table():
    """A reading table 4.8 m by 1.25: an oak top on three trestles, a spine of sockets, and a lamp to every two readers."""
    out = [refine(b((4.8, .036, .605), (0, .732, s*.3125), OAK, .005, X), 1.2) for s in (-1, 1)]
    out += [b((4.70, .014, .012), (0, .738, 0), DARK, 0), b((3.4, .040, .070), (0, .766, 0), OAK, .006, X), b((4.4, .07, .035), (0, .30, 0), OAK, .004, X), b((4.5, .06, .04), (0, .68, .42), OAK, 0, X), b((4.5, .06, .04), (0, .68, -.42), OAK, 0, X)]
    for x in (-2.05, 0, 2.05):
        for s in (-1, 1): out.append(sweep([(x, 0, s*.46), (x, .68, s*.34)], flat(.045, .075), OAK, grain=Y))
        out += [b((.05, .07, .98), (x, .67, 0), OAK, .004, Z), b((.045, .06, .84), (x, .22, 0), OAK, .004, Z)]
    for x in (-1.2, 1.2): out += [b((.16, .006, .045), (x-.42, .788, 0), DARK, .001)]
    for x in (-1.2, 1.2):
        out += [lathe([(0, 0), (.075, 0), (.075, .010), (.030, .022), (.012, .05), (.011, .36), (0, .36)], "brass", 18).move(x, .786, 0), bar((x-.26, 1.146, 0), (x+.26, 1.146, 0), .008, "brass", 8)]
        for s in (-1, 1):
            out += [shape(cyl((x+s*.20-.13, 1.13, 0), (x+s*.20+.13, 1.13, 0), .072, "acad_shade", sides=16, bevel=0), lambda v: (v.x, max(v.y, 1.115), v.z)), b((.22, .004, .10), (x+s*.20, 1.113, 0), "lamp", 0)]
    return out, {"reach": .4, "rays": 32}

@prop
def acad_study_a():
    """What a reader has left on the table before them: the edge is at z = 0, the table beyond it toward -z."""
    return open_book(0, (0, .751, -.17), 4)+closed_book((-.30, .751, -.22), 12)+closed_book((-.295, .779, -.215), -6, "room_weave", (.15, .022, .21))+mug(.27, .751, -.26)+[b((.15, .012, .21), (.24, .757, -.12), "room_locker", .002).turn(-9, Y, (.24, .757, -.12)), bar((.17, .768, -.06), (.28, .768, -.13), .004, "room_accent", 6)], {"floor": False, "reach": .1}

@prop
def acad_study_b():
    """A computer, its lid open, and a pad of notes."""
    lid = [b((.32, .215, .006), (0, .1075, 0), DARK, .002), picture((.3135, .8448), (.302, .152), (0, .115, .0035))]
    out = [b((.32, .014, .22), (0, .758, -.17), "room_powder", .003), b((.28, .002, .10), (0, .7655, -.20), DARK, 0), b((.09, .001, .05), (0, .7655, -.10), PALE, 0)]+[p.turn(-16, X).move(0, .764, -.285) for p in lid]
    return out+[note(1, (.27, .7535, -.13), (1, 0, .12), (.12, 0, -1)), note(0, (.30, .754, -.22), (1, 0, -.2), (-.2, 0, -1))]+mug(-.26, .751, -.24, "room_accent"), {"floor": False, "reach": .1}

@prop
def acad_chair():
    """A reading chair in oak with a wool seat."""
    out = [cushion((.45, .055, .43), (0, .445, .01), "acad_seat", .012, .022, 4, .010), b((.44, .05, .025), (0, .405, .21), OAK, .003), b((.42, .05, .025), (0, .405, -.19), OAK, .003)]
    for s in (-1, 1):
        out += [sweep([(s*.215, 0, .225), (s*.205, .42, .205)], ngon(.017, 8), OAK, grain=Y), sweep([(s*.215, 0, -.235), (s*.200, .42, -.19), (s*.195, .62, -.215), (s*.185, .84, -.27)], ngon(.017, 8), OAK, grain=Y), b((.022, .045, .39), (s*.205, .405, .008), OAK, .003, Z)]
    for y, h in ((.80, .10), (.62, .045)):
        z = -.215-.055*(y-.62)/.22; out.append(shape(refine(b((.40, h, .020), (0, 0, 0), OAK, .004, X), .11), lambda v, y=y, z=z: (v.x, v.y+y, v.z+z-.028*(1-(v.x/.2)**2))))
    return out, {"reach": .25, "rays": 32}

@prop
def acad_easy():
    """An armchair to stay in: a bent oak frame and deep loose cushions."""
    out = []
    for s in (-1, 1):
        x = s*.355; out.append(sweep(bend([(x, 0, .30), (x, .56, .34), (x, .60, -.12), (x, .30, -.36), (x, 0, -.46)], .09, 4), flat(.030, .048), OAK)); out.append(b((.062, .022, .44), (x, .592, .08), OAK, .008, Z))
    out += [b((.70, .05, .03), (0, .27, .30), OAK, .004, X), b((.70, .05, .03), (0, .24, -.22), OAK, .004, X)]
    out.append(cushion((.62, .15, .62), (0, .345, .04), "acad_wool_a", .030, .045, 5, .030).turn(-4, X, (0, .34, 0)))
    out.append(cushion((.61, .14, .62), (0, 0, 0), "acad_wool_a", .028, .045, 5).turn(90, X).turn(-17, X).move(0, .70, -.265)); out.append(b((.60, .56, .016), (0, .66, -.365), OAK, .004, X).turn(-17, X, (0, .66, -.365)))
    out.append(cushion((.38, .11, .28), (0, 0, 0), "room_accent_cloth", .02, .04, 5).turn(90, X).turn(-14, X).move(.03, .56, -.12))
    return out, {"reach": .35, "rays": 32}

@prop
def acad_side():
    """A small round table with a book and a cup on it."""
    out = [lathe([(0, .485), (.250, .485), (.262, .492), (.262, .504), (.254, .510), (0, .510)], OAK, 28, X)]
    for k in range(3): a = TAU*k/3+.4; out.append(sweep([(.19*math.cos(a), 0, .19*math.sin(a)), (.11*math.cos(a), .487, .11*math.sin(a))], ngon(.014, 7), OAK, grain=Y))
    return out+closed_book((-.06, .511, .03), 24, "room_locker")+closed_book((-.055, .539, .025), 8, "room_accent", (.14, .02, .20))+mug(.13, .511, -.06), {"reach": .25, "rays": 32}

@prop
def acad_lamp():
    """A reading lamp that stands on the floor and leans over a chair."""
    out = [lathe([(0, 0), (.15, 0), (.15, .012), (.03, .022), (0, .022)], DARK, 24), sweep(bend([(0, .02, 0), (0, 1.62, 0), (.10, 1.80, .10), (.24, 1.70, .24)], .12, 5), ngon(.010, 8), "brass")]
    out += [lathe([(.05, .10), (.13, -.06), (.135, -.06), (.055, .108), (0, .108)], "acad_shade", 20).move(.245, 1.64, .245), lathe([(0, 0), (.05, 0)], "lamp", 12).move(.245, 1.60, .245)]
    return out, {"reach": .2, "rays": 24}

@prop
def acad_window():
    """A window seat 3.8 m long and .72 deep, back at z = 0 where the glass is: a mattress on drawers between two low cheeks, and cushions."""
    out = [b((3.72, .07, .60), (0, .035, .32), DARK, 0), b((3.76, .30, .68), (0, .22, .35), OAK, .003, X)]
    for k in range(3): out += [b((1.20, .24, .020), (-1.235+1.235*k, .215, .70), OAK, .003, X), b((.20, .014, .010), (-1.235+1.235*k, .30, .714), DARK, .002)]
    for s in (-1, 1): out.append(b((.04, .74, .74), (s*1.90, .37, .37), OAK, .006, Y))
    for k in range(2): out.append(cushion((1.86, .10, .68), (-.935+1.87*k, .420, .355), "acad_seat", .012, .030, 5, .006))
    for x, m, t, l in ((-1.62, "acad_wool_a", 60, 16), (-1.30, "room_accent_cloth", 24, 20), (1.58, "acad_wool", -64, 14), (.32, "room_weave", 6, 22)):
        out.append(cushion((.44, .13, .40), (0, 0, 0), m, .03, .055, 5).turn(90, X).turn(-l, X).turn(t).move(x, .665, .20 if abs(t) < 40 else .36))
    return out+open_book(1, (.86, .474, .40), -24), {"reach": .35, "rays": 32}

@prop
def acad_atlas():
    """The atlas table, 3.7 by 2.1 m and .84 high: a dark glass top in a rim of oak, on a plan chest open to all sides."""
    out = [b((3.10, .08, 1.50), (0, .04, 0), DARK, 0), b((3.20, .62, 1.60), (0, .40, 0), OAK, .004, X), b((3.62, .05, 2.02), (0, .765, 0), DARK, .004)]
    for s in (-1, 1):
        out += [refine(b((3.70, .085, .13), (0, .8, s*.985), OAK, .016, X), 1.), b((.13, .085, 1.84), (s*1.785, .8, 0), OAK, .016, Z)]
        for i in range(2):
            for k in range(5): out += [b((1.55, .108, .018), (-.79+1.58*i, .155+.118*k, s*.803), OAK, .002, X), b((.12, .012, .016), (-1.19+1.58*i, .172+.118*k, s*.818), "brass", .002), b((.12, .012, .016), (-.39+1.58*i, .172+.118*k, s*.818), "brass", .002), b((.09, .032, .003), (-.79+1.58*i, .165+.118*k, s*.8135), PALE, 0)]
    out.append(b((3.44, .010, 1.84), (0, .795, 0), "ctrl_black", 0))
    return out, {"reach": .4, "rays": 32}

@prop
def acad_desk():
    """The issue desk, 3.6 m by .8: slats under an oak counter, one end let down for whoever sits, and a slot for books that come back."""
    out = [b((2.30, .10, .62), (-.65, .05, 0), DARK, 0), b((2.36, .94, .66), (-.65, .55, -.02), OAK, .003, X), b((2.44, .045, .80), (-.65, 1.04, 0), OAK, .006, X)]
    for k in range(33): out.append(b((.042, .88, .020), (-1.80+.0719*k, .56, .325), OAK, .003, Y))
    out += [b((1.26, .040, .76), (1.18, .745, 0), OAK, .006, X), b((.04, .73, .70), (1.79, .365, 0), OAK, .004, Y), b((1.20, .30, .018), (1.17, .575, -.20), OAK, .002, X)]
    # The slot, its flap a little open, and a sign over it.
    out += [b((.46, .20, .03), (-1.36, .83, .335), DARK, .004), b((.40, .13, .012), (-1.36, .83, .350), STEEL, .003).turn(12, X, (-1.36, .77, .35))]
    out += [b((.34, .015, .24), (-.35, 1.07, -.05), "room_powder", .003)]+closed_book((-1.10, 1.063, .02), 14)+closed_book((-1.10, 1.091, .025), 4, "room_weave", (.17, .034, .24))+closed_book((-1.09, 1.125, .02), 22, "acad_moss", (.15, .024, .22))
    out += [lathe([(0, 0), (.07, 0), (.07, .010), (.02, .02), (.010, .04), (.010, .34), (0, .34)], "brass", 16).move(.32, 1.063, -.14), lathe([(.03, .10), (.105, .0), (.110, .0), (.036, .106), (0, .106)], "acad_shade", 18).move(.32, 1.33, -.14)]
    # Behind the low part: a screen, its keys, a date stamp and a jar of pencils.
    out += [b((.52, .31, .018), (1.20, 1.03, -.20), DARK, .004), b((.05, .20, .02), (1.20, .86, -.22), STEEL, .002), b((.22, .010, .16), (1.20, .77, -.20), STEEL, .002), b((.40, .014, .12), (1.18, .772, .12), PALE, .003)]
    out += [lathe([(0, 0), (.038, 0), (.038, .10), (.034, .10), (.034, .02), (0, .02)], "room_accent", 14).move(.70, .765, .04)]+[bar((.70+.01*k, .78, .04-.008*k), (.70+.024*k-.02, .93, .04+.012*k), .0035, "brass" if k % 2 else "acad_moss", 5) for k in range(4)]
    return out, {"reach": .4, "rays": 32}

@prop
def acad_trolley():
    """A trolley of books to go back to their shelves."""
    out = [b((.74, .020, .40), (0, y, 0), OAK, .003, X) for y in (.20, .56, .92)]
    for s in (-1, 1):
        out.append(b((.022, .92, .42), (s*.38, .60, 0), OAK, .006, Y)); out.append(sweep(bend([(s*.38, 1.02, -.14), (s*.45, 1.02, -.14), (s*.45, 1.02, .14), (s*.38, 1.02, .14)], .03, 3), ngon(.011, 7), STEEL))
        for z in (-.15, .15): out += [cyl((s*.34-.012, .05, z), (s*.34+.012, .05, z), .05, "room_gasket", sides=14), b((.03, .06, .03), (s*.34, .12, z), STEEL, .003)]
    for y, k in ((.211, 0), (.571, 2)): out += books(-.36, y, k, 1, 0., .70)+books(-.36, y, k+1, -1, 0., .70)
    return out+closed_book((-.18, .931, .02), 8)+closed_book((-.175, .959, .02), -12, "room_weave", (.17, .034, .24))+closed_book((.16, .931, -.03), 82, "acad_moss"), {"reach": .3, "rays": 32}

@prop
def acad_globe():
    """The stand of the Moon's globe, which turns in it: a brass meridian .47 m across, tilted 1.5 degrees, on three oak legs. The globe's middle is 1.16 m up."""
    c = Vector((0, 1.16, 0)); out = [wire([c+Vector((.47*math.sin(TAU*k/48), .47*math.cos(TAU*k/48), 0)) for k in range(48)], .010, "brass", 6, True)]
    out += [bar(c+Y*.44, c+Y*.50, .012, "brass"), bar(c-Y*.50, c-Y*.44, .012, "brass")]
    out += [lathe([(.53, -.012), (.60, -.012), (.60, .012), (.53, .012), (.53, -.012)], OAK, 40, X).move(0, 1.16, 0)]
    for k in range(3):
        a = TAU*k/3+.5; u = Vector((math.cos(a), 0, math.sin(a))); out.append(sweep([u*.46, u*.40+Y*.45, u*.565+Y*1.15], ngon(.020, 8), OAK, grain=Y))
    out += [wire([(.40*math.cos(TAU*k/18), .45, .40*math.sin(TAU*k/18)) for k in range(18)], .010, "brass", 6, True), bar((0, .45, 0), (0, .67, 0), .012, "brass")]+[bar((0, .45, 0), (.40*math.cos(TAU*k/3+.5), .45, .40*math.sin(TAU*k/3+.5)), .008, "brass", 6) for k in range(3)]
    return out, {"reach": .3}

@prop
def acad_ring():
    """A lamp over the reading tables: a hoop of oak 2.6 m across, lit from inside its rim, on three wires 2.4 m long. Hung at the origin."""
    out = [lathe([(1.22, -2.52), (1.30, -2.52), (1.30, -2.38), (1.22, -2.38), (1.22, -2.52)], OAK, 56, X), lathe([(1.19, -2.505), (1.218, -2.505), (1.218, -2.40), (1.19, -2.40), (1.19, -2.505)], "lamp", 56)]
    for k in range(3): a = TAU*k/3; out.append(bar((0, -.04, 0), (1.26*math.cos(a), -2.38, 1.26*math.sin(a)), .004, DARK, 5))
    return out+[cyl((0, -.05, 0), (0, 0, 0), .07, DARK, sides=18)], {"floor": False, "reach": .1, "rays": 16}

@prop
def acad_bar():
    """The coffee corner, 3.4 m along a wall: cupboards, a sink, a machine, a kettle, and cups on a shelf over them."""
    out = [b((3.36, .09, .56), (0, .045, .30), DARK, 0), b((3.40, .78, .60), (0, .48, .30), "acad_moss", .003), b((3.44, .040, .66), (0, .90, .33), PALE, .006, X), b((3.40, .62, .020), (0, 1.23, .010), "acad_tile", .001)]
    for k in range(5): out += [b((.655, .74, .020), (-1.34+.67*k, .485, .612), "acad_moss", .003), b((.14, .012, .016), (-1.34+.67*k, .80, .628), "brass", .002)]
    # A sink let in, a tap, the machine with its two spouts, and what goes with it.
    out += [b((.50, .006, .38), (1.12, .9225, .33), STEEL, .002), b((.42, .010, .30), (1.12, .921, .33), DARK, .002), sweep(bend([(1.12, .92, .09), (1.12, 1.20, .09), (1.12, 1.20, .27), (1.12, 1.13, .27)], .06, 5), ngon(.011, 8), STEEL), b((.05, .014, .014), (1.17, .97, .09), STEEL, .003)]
    out += [b((.62, .34, .40), (-.55, 1.12, .28), STEEL, .020), b((.62, .05, .46), (-.55, .945, .31), DARK, .008), b((.58, .10, .012), (-.55, 1.22, .483), DARK, .004), b((.54, .012, .30), (-.55, 1.30, .28), "brass", .002)]
    for x in (-.69, -.41): out += [cyl((x, 1.13, .49), (x, 1.07, .49), .032, STEEL, sides=14), sweep([(x, 1.085, .50), (x, 1.075, .62)], ngon(.011, 7), DARK), cyl((x+.03, 1.22, .487), (x+.03, 1.22, .497), .022, "brass", sides=12)]
    for x in (-.74, -.62, -.50, -.38): out += [p for p in mug(x, 1.306, .28)]
    out += [lathe([(0, 0), (.085, 0), (.095, .02), (.085, .16), (.05, .19), (0, .195)], STEEL, 20).move(.25, .925, .30), sweep(bend([(.17, 1.09, .30), (.12, 1.19, .30), (.35, 1.19, .30), (.335, 1.02, .30)], .05, 4), ngon(.010, 7), DARK), sweep([(.33, .99, .30), (.41, 1.08, .30)], ngon(.014, 7), STEEL)]
    for x, h, m in ((-1.52, .20, "acad_moss"), (-1.38, .16, "room_accent"), (-1.25, .16, PALE)): out += [cyl((x, .92, .16), (x, .92+h, .16), .055, m, sides=16, bevel=.005), cyl((x, .92+h, .16), (x, .935+h, .16), .050, OAK, sides=16)]
    out += [lathe([(.05, 0), (.06, 0), (.15, .07), (.145, .07), (.05, .012), (0, .012)], OAK, 24).move(.68, .92, .34)]+[stone((.66+.07*math.cos(k*2.1), .945, .34+.06*math.sin(k*2.1)), .038, 40, "room_accent" if k % 2 else "acad_moss") for k in range(4)]
    out.append(b((3.0, .034, .24), (-.1, 1.66, .13), OAK, .004, X))
    for x in (-1.3, 0, 1.1): out.append(b((.016, .14, .20), (x, 1.58, .11), "brass", .002))
    for k in range(11): out += mug(-1.42+.17*k, 1.677, .13, (PALE, "room_accent", PALE, "acad_moss")[k % 4])
    for k in range(3): out.append(lathe([(0, 0), (.09, 0), (.125, .022), (.120, .026), (.085, .008), (0, .008)], PALE, 20).move(.90, 1.677+.012*k, .13))
    return out, {"reach": .35, "rays": 32}

@prop
def acad_round():
    """A cafe table .76 m across on one leg."""
    return [lathe([(0, .708), (.366, .708), (.380, .716), (.380, .732), (.372, .738), (0, .738)], OAK, 36, X), bar((0, .02, 0), (0, .71, 0), .028, DARK, 14), lathe([(0, 0), (.22, 0), (.22, .010), (.05, .026), (0, .026)], DARK, 28), lathe([(0, .680), (.16, .680), (.16, .708), (0, .708)], DARK, 18)]+mug(.14, .738, .09)+closed_book((-.12, .738, -.04), 30, "room_locker"), {"reach": .3, "rays": 32}

@prop
def acad_rack():
    """A stand of new books and journals, covers out: four sloping shelves 1.1 m wide."""
    out = [b((1.14, .05, .46), (0, .025, 0), DARK, .003)]
    for s in (-1, 1): out.append(slab([(-.22, .05), (.22, .05), (.20, .30), (-.10, 1.52), (-.22, 1.52)][::-1], .024, OAK, .004, 1, "zy").move(x=s*.565))
    for i in range(4):
        y = .28+.33*i; z = .165-.072*i
        out += [b((1.10, .018, .15), (0, y-.01, z-.02), OAK, .002, X), b((1.10, .30, .012), (0, y+.145, z-.085), OAK, 0, X).turn(-13, X, (0, y, z-.05)), bar((-.55, y+.045, z+.052), (.55, y+.045, z+.052), .005, "brass", 6)]
        for k in range(4):
            if (i, k) in ((1, 2), (3, 0)): continue
            q = [cover((i*4+k) % 12, (0, .139, .011)), b((.205, .275, .014), (0, .139, .003), "room_paper", 0)]
            out += [p.turn(-13, X).move(-.40+.268*k, y, z-.022) for p in q]
    return out, {"reach": .25, "rays": 32}

@prop
def acad_plant():
    """A fig in a clay pot, 1.9 m."""
    out = [lathe([(0, .02), (.17, .02), (.175, 0), (.19, .01), (.235, .36), (.250, .37), (.250, .42), (.232, .42), (.225, .38), (0, .38)], "acad_clay", 28), lathe([(0, .385), (.226, .384)], "soil", 18)]; r = random.Random(31)
    stems = [((.02, .38, 0), (.05, .9, .03), (-.02, 1.35, .05)), ((-.03, .38, .02), (-.12, .8, -.05), (-.20, 1.20, -.02)), ((0, .38, -.03), (.10, .85, -.10), (.24, 1.12, -.14))]
    for s in stems: out.append(sweep(bend(s, .3, 4), ngon(.013, 6), "green_bark", scale=lambda t: 1.-.5*t))
    bm = bmesh.new()
    for i in range(78):
        a, m, z = [Vector(p) for p in stems[i % 3]]; t = r.uniform(.30, 1.); p = a.lerp(m, t*2) if t < .5 else m.lerp(z, t*2-1); ang = r.random()*TAU
        way = Vector((math.cos(ang), r.uniform(.1, .9), math.sin(ang))).normalized(); side = way.cross(Y).normalized(); l = r.uniform(.17, .29); w = l*r.uniform(.30, .38); last = None
        for k in range(5):
            u = k/4; c = p+way*(.05+l*u)-Y*(.16*l*u*u*3); half = w*math.sin(math.pi*min(.06+u*.94, 1.))**.8*(1.25-.35*u)+.001; row = [bm.verts.new(c-side*half+Y*half*.22), bm.verts.new(c), bm.verts.new(c+side*half+Y*half*.22)]
            if last: [bm.faces.new((last[j], last[j+1], row[j+1], row[j])) for j in (0, 1)]
            last = row
    back = bmesh.ops.duplicate(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces)); bmesh.ops.reverse_faces(bm, faces=[f for f in back["geom"] if isinstance(f, bmesh.types.BMFace)])
    out.append(Part(bm, "room_leaf", Y, 80.)); return out, {"reach": .3, "rays": 24}

# ---- the lecture hall

def tablet(out_, s=1):
    p = b((.30, .018, .26), (.09, .665, .28), OAK, .006) if out_ else b((.018, .30, .26), (.285, .50, .06), OAK, .006)
    return [p, bar((.275, .40, .02), (.275, .655 if out_ else .52, .12), .011, STEEL, 7)]

def lecture(down):
    out = [b((.045, .40, .30), (.30, .24, -.02), DARK, .006), b((.09, .012, .34), (.30, .006, -.02), DARK, .002), b((.05, .20, .34), (.30, .53, .02), DARK, .010), b((.052, .024, .34), (.30, .64, .02), OAK, .006, Z)]
    back = cushion((.52, .075, .52), (0, 0, 0), "acad_seat", .012, .030, 4).turn(90, X); shell = b((.53, .56, .018), (0, 0, -.045), OAK, .006, Y)
    out += [p.turn(-14, X).move(0, .70, -.20) for p in (back, shell)]
    pan = [cushion((.50, .085, .44), (0, 0, .20), "acad_seat", .014, .030, 4, .012), b((.49, .016, .43), (0, -.050, .20), OAK, .005, X)]
    out += [p.turn(0 if down else -74, X).move(0, .425, -.12) for p in pan]
    return out+tablet(down)+[b((.05, .030, .003), (0, .955, -.265), "brass", 0)]

@prop
def acad_seat():
    """A lecture seat, .6 m from its neighbours, its pan tipped up and its tablet folded down."""
    return lecture(False), {"reach": .3, "rays": 24}

@prop
def acad_seat_b():
    """The same with the pan down, the tablet out and someone's notes on it."""
    return lecture(True)+[note(1, (.06, .6755, .27), (1, 0, .1), (.1, 0, -1)), b((.15, .010, .20), (.10, .680, .29), "room_locker", .002).turn(8, Y, (.10, .68, .29)), bar((.14, .690, .22), (.20, .690, .34), .004, "room_accent", 5)], {"reach": .3, "rays": 24}

@prop
def acad_lectern():
    """The lectern: a slatted front that whoever speaks stands behind, facing +z. A shelf, a lamp, a microphone."""
    out = [b((.70, .06, .50), (0, .03, 0), DARK, .004), b((.66, .98, .035), (0, .55, .20), DARK, .003)]
    for k in range(9): out.append(b((.044, .98, .022), (-.30+.075*k, .55, .226), OAK, .003, Y))
    for s in (-1, 1): out.append(b((.035, 1.02, .40), (s*.335, .56, 0), OAK, .005, Y))
    out += [b((.74, .030, .50), (0, 1.115, -.01), OAK, .006, X).turn(12, X, (0, 1.1, 0)), b((.64, .020, .36), (0, .72, -.01), OAK, .002, X), b((.70, .022, .020), (0, 1.09, -.255), OAK, .004, X)]
    out += [open_book(1, (0, 0, 0))[i].turn(180).turn(12, X).move(-.10, 1.135, -.03) for i in range(2)]
    out += [sweep(bend([(.26, 1.13, .17), (.26, 1.36, .12), (.16, 1.46, -.03)], .10, 5), ngon(.005, 6), DARK), cyl((.165, 1.455, -.022), (.145, 1.475, -.055), .011, DARK, sides=10)]
    return out+[lathe([(0, 0), (.032, 0), (.034, .11), (.030, .11), (.029, .02), (0, .02)], "acad_glass", 14).move(.22, .73, -.05)], {"reach": .35}

@prop
def acad_demo():
    """The demonstration bench, 3.4 m by .85: a row of swinging balls, a prism on its stand, and the Earth and the Moon on a cranked arm round a lamp."""
    out = [b((3.30, .08, .66), (0, .04, 0), DARK, 0), b((3.40, .045, .85), (0, .905, 0), DARK, .006, X), b((3.30, .80, .70), (0, .48, 0), OAK, .003, X)]
    for k in range(4): out += [b((.81, .76, .020), (-1.236+.824*k, .48, .355), OAK, .003, Y), b((.81, .76, .020), (-1.236+.824*k, .48, -.355), OAK, .003, Y), b((.012, .12, .016), (-1.236+.824*k+(.34 if k % 2 == 0 else -.34), .74, -.370), STEEL, .002)]
    y = .928
    # Five steel balls, one drawn aside against a peg.
    x = -1.15; out += [b((.40, .022, .22), (x, y+.011, 0), OAK, .004, X)]
    for s in (-1, 1): out.append(wire(bend([(x-.17, y+.02, s*.08), (x-.17, y+.32, s*.08), (x+.17, y+.32, s*.08), (x+.17, y+.02, s*.08)], .02, 2), .006, STEEL))
    for k in range(5):
        c = Vector((x-.088+.044*k, y+.105, 0)); a = Vector((c.x, y+.32, 0))
        if k == 0: c = Vector((x-.088-.11, y+.135, 0))
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=.0215); out.append(Part(bm, STEEL, X, 80.).move(*c)); out += [bar(c, (a.x, a.y, s*.08), .0012, DARK, 3) for s in (-1, 1)]
    # A prism and the card its colours fall on.
    x = -.35; out += [lathe([(0, 0), (.06, 0), (.06, .010), (.010, .020), (.010, .16), (0, .16)], DARK, 18).move(x, y, .05), slab([(0, .045), (-.040, -.024), (.040, -.024)], .16, "acad_glass", .002, 1, "xy").turn(90).move(x, y+.20, .05), b((.22, .26, .006), (x+.36, y+.13, .10), "room_paper", 0).turn(-60, Y, (x+.36, 0, .10))]
    for k, m in enumerate(("room_accent", "room_safety", "acad_moss", "seat")): out.append(b((.028, .09, .002), (x+.31+.026*k, y+.15, .10), m, 0).turn(-60, Y, (x+.36, 0, .10)).move(-.006, 0, .003))
    # A lamp for the Sun, and an arm with the Earth on its tilted axis and the Moon beside it.
    x = .85; out += [lathe([(0, 0), (.12, 0), (.12, .016), (.02, .030), (.012, .05), (.012, .22), (0, .22)], "brass", 24).move(x, y, 0)]
    for r, c, m in ((.055, (x, y+.26, 0), "acad_shade"), (.040, (x+.42, y+.22, .05), "seat"), (.011, (x+.50, y+.23, .09), "room_moon")): bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r); out.append(Part(bm, m, X, 80.).move(*c))
    out += [sweep([(x, y+.12, 0), (x+.42, y+.12, .05)], flat(.022, .008), "brass"), bar((x+.42, y+.12, .05), (x+.42, y+.16, .05), .010, "brass"), bar((x+.402, y+.172, .05), (x+.438, y+.268, .05), .003, "brass", 6), wire([(x+.42, y+.15, .05), (x+.50, y+.16, .09), (x+.50, y+.22, .09)], .0025, "brass", 5), lathe([(.060, 0), (.066, 0), (.066, .006), (.060, .006), (.060, 0)], "brass", 26).move(x+.42, y+.13, .05)]
    return out+closed_book((1.42, y, -.08), 16)+[lathe([(0, 0), (.032, 0), (.034, .11), (.030, .11), (.029, .02), (0, .02)], "acad_glass", 14).move(.42, y, -.20)], {"reach": .35, "rays": 32}

def coat(x, long, mat, turn=0., wide=1., top=1.60, hood=False):
    """A coat hanging by its loop, its sleeves down its sides."""
    k = [(0, .030, .050, .02), (.03, .10, .060, .02), (.09, .185, .075, .02), (.20, .20, .085, .03), (.55, .19, .090, .03), (.85, .215, .100, .03), (1., .222, .100, .03)]
    out = [loft([oval(top-t*long, rx*wide, rz, 0, z+.055+.012*math.sin(9*t+x*7), 14, 2.2) for t, rx, rz, z in k], mat, grain=Y, smooth=70.)]
    for s in (-1, 1): out.append(loft([oval(top-.10-t*long*.62, .052-.012*t, .050-.010*t, s*(.200+.050*t)*wide, .085+.02*t, 9) for t in (0, .15, .5, .8, 1.)], mat, grain=Y, smooth=70.))
    if hood: out.append(cushion((.24, .20, .10), (0, top-.05, .13), mat, .02, .045, 4))
    return [p.turn(turn).move(x, 0, 0) for p in out]

@prop
def acad_coats():
    """Hooks along a wall under a shelf, 2.4 m, and what people came in: coats, a scarf, a bag, hats and an umbrella."""
    out = [b((2.40, .14, .024), (0, 1.66, .012), OAK, .004, X), b((2.40, .024, .28), (0, 1.90, .14), OAK, .004, X)]
    for x in (-1.1, 0, 1.1): out.append(b((.022, .20, .22), (x, 1.80, .115), "brass", .003))
    for k in range(9): x = -1.08+.27*k; out.append(wire([(x, 1.67, .024), (x, 1.63, .07), (x, 1.66, .10)], .006, "brass", 6))
    out += coat(-1.08, 1.02, "room_weave", 4)+coat(-.54, .82, "acad_moss", -5, .95, hood=True)+coat(-.24, 1.05, "cloth", 3, 1.04)+coat(.54, .78, "room_accent_cloth", -3, .95, hood=True)+coat(1.08, .98, "seat", 6)
    # A scarf over a hook, a satchel by its strap.
    for s in (-1, 1): out.append(sweep([(.27+s*.008, 1.665, .075), (.27+s*.035, 1.50, .085), (.27+s*.040, 1.02+.10*s, .075)], flat(.13, .018), "acad_wool", grain=Y))
    out += [wire([(.81-.12, 1.10, .06), (.80, 1.655, .09), (.81+.12, 1.10, .06)], .008, "room_rail", 6), cushion((.34, .26, .11), (.81, .98, .075), "room_rail", 0, .03, 3), b((.33, .17, .014), (.81, 1.03, .137), "room_rail", .006), b((.03, .05, .02), (.81, .95, .142), "brass", .003)]
    # Hats and gloves on the shelf, an umbrella in the corner.
    out += [lathe([(.17, 0), (.18, .004), (.095, .014), (.090, .09), (.070, .115), (0, .118)], "room_cloth", 22).move(-.70, 1.913, .15), cushion((.24, .12, .22), (.10, 1.97, .14), "acad_wool_a", .03, .05, 5), closed_book((.72, 1.913, .13), 86)[0]]
    out += [bar((1.27, .02, .07), (1.24, .86, .05), .022, DARK, 9), wire(bend([(1.24, .86, .05), (1.238, .94, .046), (1.19, .96, .046), (1.185, .91, .046)], .03, 3), .008, OAK)]
    return out, {"reach": .3, "rays": 32}

@prop
def acad_fount():
    """A drinking fountain: a bowl at two heights on a slab of cast stone, and a tap to fill a bottle under."""
    out = [b((.34, .92, .30), (-.10, .46, 0), "hall_cast", .020), b((.30, .70, .28), (.26, .35, 0), "hall_cast", .020), b((.90, .03, .46), (.02, .015, 0), "court_kerb", .008)]
    for x, y in ((-.10, .92), (.26, .70)): out += [lathe([(0, .012), (.05, .010), (.125, .046), (.140, .050), (.145, .040), (.13, 0), (0, 0)], STEEL, 26).move(x, y, .01), sweep(bend([(x, y+.03, -.11), (x, y+.12, -.11), (x, y+.115, -.05)], .03, 4), ngon(.008, 7), STEEL), cyl((x, y-.05, .15), (x, y-.05, .165), .020, STEEL, sides=14)]
    return out+[b((.10, .30, .03), (-.10, 1.10, -.12), STEEL, .006), sweep(bend([(-.10, 1.22, -.11), (-.10, 1.22, 0), (-.10, 1.17, 0)], .025, 3), ngon(.010, 7), STEEL)], {"reach": .3}

# ---- the planetarium

@prop
def acad_recline():
    """A seat that leans back to look up, facing +z."""
    out = [lathe([(0, 0), (.17, 0), (.17, .012), (.05, .03), (.045, .24), (0, .24)], DARK, 18), b((.40, .04, .34), (0, .25, .02), DARK, .006)]
    out.append(cushion((.54, .11, .52), (0, .335, .10), "acad_dusk", .016, .035, 4, .014).turn(-9, X, (0, .33, 0)))
    back = [cushion((.54, .11, .78), (0, 0, 0), "acad_dusk", .014, .035, 4).turn(90, X), b((.53, .76, .018), (0, 0, -.060), DARK, .006, Y), cushion((.34, .07, .16), (0, .30, .075), "acad_dusk", .01, .028, 3)]
    out += [p.turn(-43, X).move(0, .615, -.385) for p in back]
    for s in (-1, 1): out += [b((.06, .030, .40), (s*.315, .555, .0), OAK, .008, Z), b((.030, .30, .06), (s*.315, .40, .04), DARK, .004)]
    return out, {"reach": .3, "rays": 24}

@prop
def acad_star():
    """The projector: two globes of lenses on a yoke that turns with the sky, with the planets' lamps between them. Its axis lies along z; the middle is 1.55 m up."""
    out = [lathe([(0, 0), (.62, 0), (.62, .05), (.56, .08), (.50, .42), (.42, .46), (0, .46)], DARK, 40), lathe([(.625, .012), (.632, .012), (.632, .034), (.625, .034)], "acad_cove", 40)]
    for s in (-1, 1): out += [sweep(bend([(s*.20, .44, 0), (s*.46, .70, 0), (s*.46, 1.55, 0)], .16, 5), flat(.07, .16), DARK), cyl((s*.40, 1.55, 0), (s*.52, 1.55, 0), .11, STEEL, sides=20)]
    out += [cyl((0, 1.55, -.42), (0, 1.55, .42), .17, DARK, sides=24, bevel=.01), cyl((-.42, 1.55, 0), (.42, 1.55, 0), .06, STEEL, sides=14)]
    for k in range(5):
        z = -.28+.14*k; out.append(lathe([(.170, -.018), (.186, -.018), (.186, .018), (.170, .018)], STEEL, 24).turn(90, X).move(0, 1.55, z))
        for j in range(4): a = TAU*j/4+k*.7; u = Vector((math.cos(a), math.sin(a), 0)); c = Vector((0, 1.55, z)); out += [cyl(c+u*.16, c+u*.235, .024, DARK, sides=9, end=.020, bevel=0), cyl(c+u*.233, c+u*.237, .014, "acad_glass", sides=7, bevel=0)]
    for s in (-1, 1):
        c = Vector((0, 1.55, s*.66)); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=.27); out.append(Part(bm, DARK, X, 80.).move(*c)); out.append(cyl((0, 1.55, s*.38), (0, 1.55, s*.46), .20, STEEL, sides=24))
        for k in range(22):
            y = 1-2*(k+.5)/22; a = k*2.39996; q = Vector((math.sqrt(1-y*y)*math.cos(a), math.sqrt(1-y*y)*math.sin(a), y))
            if q.z*s < -.62: continue
            out += [cyl(c+q*.262, c+q*.292, .034, STEEL, sides=9, end=.030, bevel=0), cyl(c+q*.290, c+q*.294, .021, "acad_glass", sides=8, bevel=0)]
    return out, {"reach": .3, "rays": 24}

@prop
def acad_console():
    """Where the show is given from: a sloping desk 1.7 m wide with a screen's place in it, faders, and a small red lamp. Whoever sits there faces -z."""
    out = [b((1.70, .70, .05), (0, .36, -.32), DARK, .004), b((1.76, .035, .46), (0, .735, .06), OAK, .005, X), b((1.70, .10, .02), (0, .78, -.16), DARK, .002)]
    for s in (-1, 1): out.append(slab([(-.36, 0), (.26, 0), (.28, .75), (-.16, .80), (-.36, .98)][::-1], .035, OAK, .005, 1, "zy", Y).move(x=s*.87))
    out += [b((1.70, .024, .30), (0, .885, -.245), DARK, .003).turn(40, X, (0, .885, -.245))]
    for i in range(12): out += [b((.012, .004, .11), (.18+.05*i, .7545, .02), "room_gasket", 0), b((.022, .016, .030), (.18+.05*i, .762, -.01+.05*math.sin(i*1.9)), PALE if i % 4 else "room_accent", .003)]
    for i in range(6): out.append(b((.030, .008, .030), (.20+.055*i, .757, .16), "acad_cove" if i == 2 else PALE, .002))
    out += [cyl((-.72, .752, -.02), (-.72, .765, -.02), .045, DARK, sides=14), sweep(bend([(-.72, .76, -.02), (-.72, 1.06, -.05), (-.58, 1.10, .02)], .06, 4), ngon(.006, 6), DARK), cyl((-.585, 1.10, .018), (-.555, 1.075, .036), .018, DARK, end=.034, sides=12), cyl((-.5545, 1.0745, .0364), (-.5535, 1.0735, .0370), .028, "acad_cove", sides=12)]
    return out+mug(-.62, .752, .16, "room_locker"), {"reach": .3}

@prop
def acad_curtain():
    """A curtain drawn aside, .7 m of it gathered and 2.4 long, from its rail at the origin."""
    n = 40; out = []; rows = []
    for y, k in ((-.03, .8), (-.10, 1.), (-1.2, 1.12), (-2.38, 1.22)): rows.append([(-.35+.70*i/n+.006*math.sin(i*1.7+y), y, .055*k*math.sin(i*TAU/5.)+.012*math.sin(i*.9+y*3)) for i in range(n+1)])
    bm = bmesh.new(); v = [[bm.verts.new(p) for p in r] for r in rows]
    for a, z in zip(v, v[1:]):
        for i in range(n): bm.faces.new((a[i], z[i], z[i+1], a[i+1]))
    front = Part(bm, "acad_drape", Y, 80.); rear = front.copy(); bmesh.ops.reverse_faces(rear.bm, faces=rear.bm.faces); rear.move(z=-.004)
    return [front, rear]+[wire([(-.32+.16*i+.018*math.cos(TAU*k/8), -.004+.018*math.sin(TAU*k/8), 0) for k in range(8)], .003, "brass", 4, True) for i in range(5)], {"floor": False, "reach": .1}

# ---- her own room

@prop
def acad_bed():
    """A bed 1.3 m by 2.06 in oak, its head at z = 0: slept in, a wool blanket turned back over it."""
    out = [b((1.34, .78, .035), (0, .51, .0175), OAK, .008, X), b((1.34, .22, .035), (0, .30, 2.06), OAK, .008, X)]
    for s in (-1, 1): out += [b((.030, .16, 2.02), (s*.655, .30, 1.03), OAK, .004, Z)]+[b((.055, z_, .055), (s*.635, z_/2, z), OAK, .006, Y) for z, z_ in ((.03, .24), (2.05, .24))]
    out.append(cushion((1.26, .19, 1.98), (0, .385, 1.04), PALE, .01, .05, 5))
    duvet = cushion((1.38, .13, 1.42), (0, .485, 1.34), "acad_linen", .02, .055, 8); out.append(shape(duvet, lambda v: (v.x, v.y-.16*max(0., abs(v.x)-.60)/.09*.5+.012*math.sin(v.x*11+v.z*4)*math.cos(v.z*7), v.z)))
    rug = cushion((1.40, .035, .74), (0, .585, 1.64), "acad_wool", .008, .017, 8); out.append(shape(rug, lambda v: (v.x*1.01, v.y-.20*max(0., abs(v.x)-.60)/.09*.5+.012*math.sin(v.x*11+v.z*4)*math.cos(v.z*7), v.z)))
    out.append(cushion((1.34, .07, .22), (0, .565, .70), "acad_linen", .012, .033, 6))
    for x, t in ((-.30, 5), (.32, -4)): out.append(cushion((.56, .15, .38), (0, 0, 0), PALE, .045, .06, 6).turn(18, X).turn(t).move(x, .575, .27))
    return out+closed_book((.36, .615, 1.30), 24, "room_weave"), {"reach": .4}

@prop
def acad_work():
    """Her desk, 1.7 m by .72, its back at z = 0, with her work on it: a log open, samples to sort, a lamp, a computer shut."""
    out = [refine(b((1.70, .034, .72), (0, .735, .36), OAK, .006, X), .6)]
    for s in (-1, 1):
        for z in (.07, .65): out.append(sweep([(s*.80, 0, z+(.02 if z > .3 else -.02)), (s*.77, .72, z)], ngon(.021, 8), OAK, grain=Y))
    out += [b((1.52, .09, .022), (0, .672, .10), OAK, .003, X), b((.50, .085, .50), (.46, .672, .39), OAK, .003, X), b((.14, .012, .016), (.46, .675, .648), "brass", .002)]
    y = .752; out += open_book(1, (-.04, y, .47), 176)+closed_book((-.50, y, .30), 80, "room_locker", (.22, .018, .32))+closed_book((-.50, y+.018, .30), 84, "room_accent", (.15, .024, .21))
    out += [b((.36, .014, .24), (.52, y+.007, .42), "room_powder", .003)]+[b((.004, .020, .24), (.34+.12*k, y+.016, .42), "room_powder", 0) for k in range(4)]+[stone((x, y+.014, z), r, k, "room_moon" if k % 2 else "room_rock") for k, (x, z, r) in enumerate(((.40, .37, .028), (.41, .47, .022), (.52, .42, .032), (.64, .38, .024), (.63, .47, .027)))]
    out += [lathe([(0, .018), (.075, .018), (.085, .012), (.085, 0)], DARK, 22).move(-.66, y, .18), bar((-.66, y+.01, .18), (-.72, y+.32, .16), .006, "brass"), bar((-.72, y+.32, .16), (-.46, y+.46, .26), .006, "brass"), lathe([(.012, .06), (.028, .05), (.070, -.04), (.066, -.04), (.024, .044), (0, .046)], "room_accent", 20).move(-.44, y+.45, .268), lathe([(0, 0), (.040, 0)], "lamp", 12).move(-.44, y+.418, .268)]
    out += [lathe([(0, 0), (.038, 0), (.038, .10), (.034, .10), (.034, .02), (0, .02)], PALE, 14).move(.12, y, .12)]+[bar((.12+.008*k, y+.02, .12), (.10+.022*k, y+.17, .11+.014*k), .0035, ("brass", "room_accent", "seat")[k % 3], 5) for k in range(5)]
    return out+mug(-.30, y, .16, "room_accent")+[note(0, (.24, y+.001, .56), (1, 0, .15), (.15, 0, -1)), wire([(.80+.05*math.cos(k*.5), y+.004+.0012*k, .14+.05*math.sin(k*.5)) for k in range(26)], .003, DARK, 4)], {"reach": .3}

@prop
def acad_galley():
    """Her kitchen, 1.9 m along a wall: a counter with a hob and a sink, a kettle on, and a shelf of what she eats from."""
    out = [b((1.86, .09, .54), (0, .045, .29), DARK, 0), b((1.90, .78, .58), (0, .48, .29), "acad_white", .003), b((1.94, .036, .63), (0, .888, .315), OAK, .005, X), b((1.90, .46, .016), (0, 1.14, .008), "acad_tile", .001)]
    for k in range(3): out += [b((.62, .74, .018), (-.63+.63*k, .485, .589), "acad_white", .003), b((.012, .13, .014), (-.63+.63*k+.24, .74, .604), "brass", .002)]
    out += [b((.44, .34, .02), (.62, .905, .32), STEEL, .002).turn(-90, X, (.62, .905, .32)), b((.38, .008, .28), (.62, .912, .32), DARK, .002), sweep(bend([(.62, .90, .09), (.62, 1.16, .09), (.62, 1.16, .25), (.62, 1.10, .25)], .06, 5), ngon(.010, 8), "brass")]
    out += [b((.54, .008, .44), (-.52, .910, .32), "ctrl_black", .002)]+[lathe([(.070, 0), (.076, 0), (.076, .003), (.070, .003)], STEEL, 22).move(x, .9145, .32) for x in (-.65, -.39)]
    out += [lathe([(0, 0), (.085, 0), (.098, .020), (.090, .11), (.055, .155), (.020, .165), (0, .180)], "room_accent", 22).move(-.39, .918, .32), wire(bend([(-.465, 1.03, .32), (-.455, 1.16, .32), (-.325, 1.16, .32), (-.315, 1.03, .32)], .05, 4), .007, DARK), sweep([(-.31, .98, .32), (-.235, 1.045, .32)], ngon(.012, 7), "room_accent", scale=lambda t: 1.1-.4*t)]
    out += [b((1.70, .030, .22), (0, 1.52, .12), OAK, .004, X)]+[b((.014, .12, .18), (x, 1.45, .10), "brass", .002) for x in (-.7, .7)]
    for k in range(4): out += mug(-.70+.14*k, 1.536, .12, (PALE, "room_accent", "room_locker", PALE)[k])
    for k in range(4): out.append(lathe([(0, 0), (.075, 0), (.115, .018), (.110, .022), (.070, .007), (0, .007)], PALE, 20).move(-.02, 1.536+.011*k, .12))
    for x, h, m in ((.26, .16, "acad_moss"), (.39, .13, "room_accent"), (.51, .18, PALE), (.66, .11, OAK)): out += [cyl((x, 1.536, .12), (x, 1.536+h, .12), .050, m, sides=16, bevel=.005), cyl((x, 1.536+h, .12), (x, 1.55+h, .12), .046, OAK, sides=14)]
    # A cloth over the tap end, a board, a loaf under it.
    return out+[b((.30, .018, .20), (.12, .915, .42), OAK, .006, X), cushion((.20, .085, .105), (.12, .965, .42), "acad_clay", .02, .040, 5), sweep([(.90, .93, .60), (.90, .92, .640), (.90, .62, .645)], flat(.20, .006), "acad_wool", grain=Y)], {"reach": .3, "rays": 32}

@prop
def acad_hooks():
    """By her door: a board of pegs 1.2 m wide with a coat, a scarf and a hat, and boots under it on a low bench."""
    out = [b((1.20, .12, .022), (0, 1.70, .011), OAK, .004, X), b((1.16, .030, .30), (0, .44, .17), OAK, .005, X)]+[b((.030, .43, .28), (s*.53, .215, .17), OAK, .004, Y) for s in (-1, 1)]
    for k in range(5): out.append(cyl((-.48+.24*k, 1.70, .020), (-.48+.24*k, 1.715, .10), .010, OAK, sides=10, grain=Z))
    out += coat(-.28, .98, "room_safety", 4, 1., 1.64, True)
    for s in (-1, 1): out.append(sweep([(.24+s*.008, 1.725, .08), (.24+s*.034, 1.56, .09), (.24+s*.040, 1.10+.08*s, .08)], flat(.13, .018), "acad_wool", grain=Y))
    out.append(shape(cushion((.23, .17, .21), (.48, 1.68, .13), "room_weave", .03, .075, 5), lambda v: (v.x, v.y, v.z)))
    for x, t in ((-.30, 4), (-.17, -6)):
        boot = [loft([oval(.012, .046, .135, 0, .03, 12, 2.8), oval(.06, .050, .135, 0, .03, 12, 2.8), oval(.10, .045, .095, 0, -.01, 12), oval(.17, .044, .058, 0, -.04, 12), oval(.27, .050, .062, 0, -.04, 12)], "room_rail", smooth=70.), slab([(p[0], p[2]) for p in oval(0, .050, .140, 0, .03, 12, 2.8)][::-1], .016, "room_gasket", .003, 1).move(y=.008)]
        out += seats(boot, (x, 0, .18), t)
    return out+closed_book((.22, .456, .17), 12, "room_weave")+[cushion((.34, .07, .27), (-.20, .49, .17), "acad_wool_a", .01, .03, 4)], {"reach": .3}

@prop
def acad_pin():
    """The pin-board, 2.6 m by 1.24, cork in an oak frame, its back at z = 0 and its middle the origin. Two notes in a corner; the rest is clear."""
    out = [b((2.52, 1.16, .014), (0, 0, .012), "acad_cork", 0)]
    for s in (-1, 1): out += [b((2.60, .045, .032), (0, s*.5975, .016), OAK, .004, X), b((.045, 1.15, .032), (s*1.2775, 0, .016), OAK, .004, Y)]
    out += [note(0, (1.10, .46, .0205), (1, .05, 0), (-.05, 1, 0)), note(3, (1.12, .36, .0208), (1, -.07, 0), (.07, 1, 0))]
    for k in range(9): out.append(cyl((-1.18+.045*k, -.53, .019), (-1.18+.045*k, -.53, .032), .0055, ("room_accent", "brass", "seat")[k % 3], sides=8, bevel=.001))
    return out+[cyl((x, y, .019), (x, y, .031), .0055, "room_accent", sides=8, bevel=.001) for x, y in ((1.102, .488), (1.122, .388))], {"floor": False, "reach": .1}

@prop
def acad_shelf():
    """The shelf for what she brings back, 2.6 m by .28: eight felted stands with a card before each, and nothing on them yet. Its back is z = 0 and its top the origin."""
    out = [b((2.60, .034, .28), (0, -.017, .14), OAK, .005, X), b((2.60, .05, .018), (0, .025, .009), OAK, .003, X)]
    for x in (-1.1, 0, 1.1): out.append(b((.018, .16, .22), (x, -.114, .11), "brass", .003))
    for k in range(8): x = -1.12+.32*k; out += [lathe([(0, .030), (.056, .030), (.060, .024), (.060, 0), (0, 0)], OAK, 20, X).move(x, 0, .125), lathe([(0, .0335), (.052, .0335), (.052, .030)], "room_weave", 18).move(x, 0, .125), b((.075, .040, .0025), (x, .020, .225), PALE, 0).turn(-24, X, (x, 0, .225))]
    return out, {"floor": False, "reach": .1}

@prop
def acad_stove():
    """A small iron stove on a slate, its pipe going up 3.6 m, and a basket of logs."""
    out = [b((.92, .030, .78), (0, .015, 0), "acad_slate", .004)]
    for s in (-1, 1):
        for z in (-.13, .13): out.append(sweep([(s*.20, .03, z*1.15), (s*.17, .24, z)], ngon(.018, 8), "ctrl_black"))
    out += [b((.46, .46, .36), (0, .47, 0), "ctrl_black", .020), b((.50, .030, .40), (0, .715, 0), "ctrl_black", .008), b((.36, .30, .020), (0, .48, .186), "ctrl_black", .010), b((.27, .20, .006), (0, .49, .198), "acad_ember", .002), b((.05, .014, .03), (.15, .36, .205), "brass", .004)]
    out += [cyl((0, .73, -.08), (0, 3.6, -.08), .062, "ctrl_black", sides=18, bevel=0), lathe([(.063, 0), (.075, 0), (.075, .02), (.063, .02)], "ctrl_black", 18).move(0, 1.72, -.08)]
    x = .62; out += [lathe([(0, .01), (.15, 0), (.19, .26), (.20, .27), (.18, .27), (.145, .02), (0, .02)], "room_rug", 20).move(x, 0, .06)]
    for k in range(6): a = k*1.1; out.append(cyl((x+.08*math.cos(a), .05, .06+.07*math.sin(a)), (x+.10*math.cos(a+.3), .36+.03*(k % 3), .06+.09*math.sin(a+.2)), .036, "green_bark", sides=9))
    return out+[lathe([(0, 0), (.075, 0), (.088, .02), (.080, .10), (.045, .14), (0, .150)], "room_locker", 20).move(-.08, .73, .04), wire(bend([(-.15, .83, .04), (-.14, .94, .04), (-.02, .94, .04), (-.01, .83, .04)], .04, 3), .006, DARK)], {"reach": .3}

# ---- out of doors

@prop
def acad_cafe():
    """A slatted table for four and its chairs, one of them pushed back. 2.1 m either way."""
    out = [bar((0, .02, 0), (0, .70, 0), .030, DARK, 12), lathe([(0, 0), (.26, 0), (.26, .010), (.05, .028), (0, .028)], DARK, 26), lathe([(.425, .700), (.440, .700), (.440, .728), (.425, .728), (.425, .700)], DARK, 32)]
    for k in range(9): x = -.36+.09*k; h = math.sqrt(max(.42**2-x*x, .01)); out.append(b((.078, .022, 2*h), (x, .727, 0), "court_oak", .003, Z))
    for a, r in ((8, .74), (97, .72), (181, .86), (266, .73)):
        c = [b((.40, .020, .062), (0, .438, -.155+.078*k), "court_oak", .003, X) for k in range(5)]+[b((.40, .050, .016), (0, .66+.085*k, -.225-.022*k), "court_oak", .003, X) for k in range(3)]
        for s in (-1, 1): c += [wire(bend([(s*.20, 0, .22), (s*.20, .425, .18), (s*.20, .425, -.18), (s*.20, 0, -.25)], .05, 3), .011, DARK), wire([(s*.20, .425, -.17), (s*.20, .86, -.275)], .011, DARK)]
        for p in c: p.turn(180).move(0, 0, r).turn(a); out.append(p)
    return out, {"reach": .3, "rays": 24}

@prop
def acad_bike():
    """A bicycle leaning on its stand, along z, its front wheel toward +z: mudguards, a basket, a bell."""
    out = []; tyre, frame = "room_gasket", "acad_bikepaint"
    for z in (-.52, .54):
        out += [sweep([(0, .34+.325*math.cos(TAU*k/24), z+.325*math.sin(TAU*k/24)) for k in range(24)], ngon(.017, 5), tyre, True), sweep([(0, .34+.305*math.cos(TAU*k/24), z+.305*math.sin(TAU*k/24)) for k in range(24)], flat(.018, .010), STEEL, True), cyl((-.035, .34, z), (.035, .34, z), .020, STEEL, sides=9)]
        for k in range(9): a = TAU*k/9; out.append(bar(((-1)**k*.022, .34, z), (0, .34+.30*math.cos(a), z+.30*math.sin(a)), .0011, STEEL, 3))
        out.append(sweep([(0, .34+.352*math.cos(math.radians(a)), z+.352*math.sin(math.radians(a))) for a in range(-105 if z < 0 else -88, 50 if z < 0 else 36, 22)], flat(.046, .003), frame))
    bb, seat, head, low = Vector((0, .29, -.08)), Vector((0, .80, -.26)), Vector((0, .86, .33)), Vector((0, .68, .385))
    for p, q, r in ((bb, seat, .015), (seat-Y*.03, head, .014), (bb, low, .017), (head+Y*.02, low-Y*.02, .018)): out.append(bar(p, q, r, frame, 9))
    for s in (-1, 1): out += [bar(bb+X*s*.02, (s*.05, .34, -.52), .009, frame, 7), bar(seat+X*s*.012, (s*.05, .34, -.52), .007, frame, 7), wire([low-Y*.02+X*s*.03, (s*.045, .52, .45), (s*.045, .34, .54)], .010, frame, 7)]
    out += [bar(seat, (0, .92, -.30), .012, STEEL, 9), shape(cushion((.17, .06, .27), (0, .945, -.30), "room_rail", .012, .026, 4), lambda v: (v.x*(1. if v.z < -.28 else 1.-2.4*(v.z+.28)), v.y, v.z)), bar(head, (0, 1.00, .29), .012, STEEL, 9)]
    out.append(sweep(bend([(-.29, 1.02, .10), (-.27, 1.03, .22), (-.06, 1.01, .31), (.06, 1.01, .31), (.27, 1.03, .22), (.29, 1.02, .10)], .06, 3), ngon(.010, 7), STEEL))
    for s in (-1, 1): out.append(bar((s*.292, 1.02, .09), (s*.282, 1.026, .20), .015, "room_rail", 8))
    out += [cyl((.05, .29, -.08), (.062, .29, -.08), .09, STEEL, sides=20), bar((.075, .29, -.08), (.075, .15, -.02), .008, STEEL, 6), bar((-.075, .29, -.08), (-.075, .43, -.14), .008, STEEL, 6), b((.09, .018, .06), (.12, .15, -.02), tyre, .003), b((.09, .018, .06), (-.12, .43, -.14), tyre, .003), bar((-.04, .28, -.16), (-.15, .0, -.24), .008, STEEL, 6)]
    # A wicker basket over the front wheel.
    for y, k in ((.82, .9), (.90, .96), (.98, 1.)): out.append(sweep([(x*k, y, .52+z*k) for x, z in rounded(.32, .22, .04, 2)], ngon(.009, 5), "room_rug", True))
    out.append(loft([[(x*k, y, .52+z*k) for x, z in rounded(.31, .21, .04, 2)] for y, k in ((.80, .86), (.98, .98))], "room_rug", False)); out.append(b((.27, .010, .18), (0, .80, .52), "room_rug", 0))
    return out, {"reach": .2, "rays": 16}

@prop
def acad_dial():
    """A sundial on a drum of stone, for 28.6 degrees north: its style points along -z, which is laid toward true north."""
    lat = math.radians(28.6); out = [lathe([(0, 0), (.62, 0), (.62, .10), (.58, .13), (.40, .13), (.36, .18), (.34, .86), (.42, .92), (.44, .98), (0, .98)], "green_granite", 40), lathe([(0, .98), (.40, .98), (.40, .996), (.395, 1.0), (0, 1.0)], "green_bronze", 48)]
    c = Vector((0, 1.0, .12)); tip = c+Vector((0, .40*math.sin(lat), -.40*math.cos(lat))); bm = bmesh.new()
    f = [bm.verts.new(p) for p in (c, tip, (0, 1.0, tip.z+.02))]; g = [bm.verts.new(v.co+X*.010) for v in f]; bm.faces.new(f); bm.faces.new(g[::-1]); [bm.faces.new((f[i], g[i], g[(i+1) % 3], f[(i+1) % 3])) for i in range(3)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    out.append(Part(bm, "green_bronze", Z, 30.).move(x=-.005))
    # The hour lines: tan(line) = sin(latitude) tan(hour angle).
    for h in range(-6, 7):
        a = math.radians(15*h); t = math.atan2(math.sin(lat)*math.sin(a), math.cos(a)); u = Vector((math.sin(t), 0, -math.cos(t)))
        out.append(sweep([c+u*.13+Y*.001, c+u*(.33 if abs(h) > 4 else .26 if h % 3 else .30)+Y*.001], flat(.006 if h % 3 else .011, .003), "room_dark"))
    return out, {"reach": .3}

@prop
def acad_paint():
    """A small easel by a window with the sea half painted on it."""
    out = []
    for s in (-1, 1): out.append(sweep([(s*.27, 0, .12), (s*.05, 1.62, -.10)], flat(.028, .020), OAK, grain=Y))
    out += [sweep([(0, 0, -.46), (0, 1.45, -.10)], flat(.026, .020), OAK, grain=Y), b((.52, .030, .055), (0, .82, .045), OAK, .003, X)]
    q = [b((.50, .38, .018), (0, .19, 0), "room_paper", .002), b((.48, .15, .002), (0, .085, .010), "seat", 0), b((.48, .11, .002), (0, .215, .010), "room_powder", 0), b((.30, .035, .002), (.08, .165, .011), "acad_moss", 0)]
    return out+[p.turn(-8, X).move(0, .84, .05) for p in q], {"reach": .2}

main()

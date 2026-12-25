"""What stands at Research and on the summit: the covered walk, the lab's and the shop's benches and machines, the
dish, the telescope, the refuge's stove, and the pines.

    model_sources/campus/build.sh props research [name ...]

What someone uses faces +z. What stands in both places is made of finishes that are there from the start.
"""
import sys, json, struct, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *
import kit
import numpy as np
import scenery_props as scenery
from research import CELLS

PROPS.clear()
TAU = math.tau
UP = Vector((0, 1, 0))

def b(size, at, mat="metal", bevel=.004, grain=None):
    """A box with one cut to its edges, or none where nobody could see it."""
    return box(size, at, mat, bevel=bevel if min(size) > .036 else 0, segments=1, grain=grain)

def hexed(r, n=6): return [(r*math.cos(TAU*k/n), r*math.sin(TAU*k/n)) for k in range(n)]

def bar(a, z, r, mat, sides=8, end=None):
    """A thin rod, its ends cut square."""
    a, z = Vector(a), Vector(z); y = z-a; e = r if end is None else end; p = lathe([(0, 0), (r, 0), (e, y.length), (0, y.length)], mat, sides, y.normalized())
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(y.normalized()).to_matrix())
    return p.move(*a)

_sweep = sweep
def sweep(path, shape, *more, **named):
    """The kit's, with no more sides to a round section than its size can show."""
    return _sweep(path, hexed(shape, 5 if shape < .006 else 6 if shape < .011 else 8 if shape < .03 else 12) if isinstance(shape, (int, float)) else shape, *more, **named)

def beam(a, z, w, h, mat, bevel=.004, up=UP):
    """A squared timber from a to z, `w` across and `h` deep."""
    a, z = Vector(a), Vector(z); y = (z-a).normalized(); side = y.cross(up).normalized() if abs(y.dot(up)) < .999 else X; top = side.cross(y)
    p = b((w, h, (z-a).length), (0, 0, 0), mat, bevel, Z); m = Matrix((side, top, -y)).transposed()
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=m); p.grain = y
    return p.move(*((a+z)/2))

def loft(rings, mat, caps=True, grain=None, smooth=50.):
    """A skin over closed rings of as many points each."""
    bm = bmesh.new(); rows = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rows[0])
    for lo, hi in zip(rows, rows[1:]):
        for i in range(n): bm.faces.new((lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]))
    if caps: bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, grain, smooth)

def oval(y, rx, rz, x=0., z=0., sides=14, power=2.4):
    """A level ring, squarer than an ellipse as `power` grows."""
    out = []
    for i in range(sides):
        c, s = math.cos(TAU*i/sides), math.sin(TAU*i/sides)
        out.append((x+rx*math.copysign(abs(c)**(2/power), c), y, z+rz*math.copysign(abs(s)**(2/power), s)))
    return out

def ring(at, way, radius, wide, thick, mat, sides=18):
    """A collar round an axis."""
    p = lathe([(radius-thick, -wide/2), (radius, -wide/2), (radius, wide/2), (radius-thick, wide/2), (radius-thick, -wide/2)], mat, sides)
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(Vector(way).normalized()).to_matrix())
    return p.move(*at)

def quad(w, h, at, mat, axis="z"):
    """One flat face looking along +z, or up with axis "y"."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x*w/2, y*h/2, 0) if axis == "z" else (x*w/2, 0, -y*h/2)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    return Part(bm, mat, X).move(*at)

def sheet(cell, at, k=1., mat="pine_print", up=UP, right=X):
    """A picture from research.py's sheet, `k` times its own size, its middle at `at`."""
    cx, cy, w, h = [v/1024*k for v in CELLS[cell]]; at, right, up = Vector(at), Vector(right).normalized(), Vector(up).normalized(); bm = bmesh.new()
    bm.faces.new([bm.verts.new(at+right*(w*.5*a)+up*(h*.5*c)) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    p = Part(bm, mat, right); a = at-right*w*.5+up*h*.5; p.shift = (cx-a.dot(right), 1.-cy-a.dot(up))
    return p

def mug(x, y, z, mat="suit_shell", turn=0.):
    return [lathe([(0, .006), (.030, .006), (.034, 0), (.036, .004), (.038, .088), (.034, .088), (.032, .020), (0, .020)], mat, 14).move(x, y, z), lathe([(0, .070), (.0335, .070)], "ctrl_tea", 12).move(x, y, z),
        sweep([(x+.036*math.cos(turn), y+.070, z+.036*math.sin(turn)), (x+.062*math.cos(turn), y+.058, z+.062*math.sin(turn)), (x+.060*math.cos(turn), y+.030, z+.060*math.sin(turn)), (x+.036*math.cos(turn), y+.020, z+.036*math.sin(turn))], .0045, mat)]

def book(x, y, z, w=.16, d=.22, h=.022, mat="room_accent", turn=0.):
    return [q.turn(turn).move(x, y, z) for q in (b((w, h, d), (0, h/2, 0), mat, .002), b((w-.006, h-.008, d-.006), (.005, h/2, 0), "room_paper", 0))]

def lamp_(x, y, z, turn=0., mat="room_accent"):
    """A desk lamp on two sprung arms."""
    p = [cyl((0, 0, 0), (0, .022, 0), .075, mat, sides=20), bar((0, .02, 0), (-.10, .32, 0), .0065, "court_steel", 6), bar((.012, .02, 0), (-.088, .325, 0), .004, "court_steel", 6), cyl((-.094, .32, -.014), (-.094, .32, .014), .014, mat, sides=10), bar((-.10, .32, 0), (.16, .46, 0), .0065, "court_steel", 6),
        cyl((.155, .47, 0), (.185, .425, 0), .030, mat, end=.072, sides=18), cyl((.1845, .4258, 0), (.1855, .4243, 0), .060, "lamp", sides=14)]
    return [q.turn(turn).move(x, y, z) for q in p]

def drawer(x, y, z, w, h, mat, pull="court_steel"):
    return [b((w-.006, h-.006, .018), (x, y, z), mat, .003), sweep(bend([(x-.06, y+h*.14, z+.008), (x-.06, y+h*.14, z+.032), (x+.06, y+h*.14, z+.032), (x+.06, y+h*.14, z+.008)], .010, 2), .005, pull)]

# ---- the covered walk, and what hangs and stands by any door

def walk(posts=True):
    """Three metres of covered walk along x, open both sides: a post at its -x end each side, tied, braced and
    raftered in larch, with split shingles over boards. The next length brings the next posts."""
    out = []; W, E, T, R = 1.6, 2.12, 2.46, 3.34; oak = "pine_beam"
    rise = (R-T-.05)/W; slope = Vector((0, -rise, 1)).normalized()
    for s in (-1, 1):
        if posts:
            out += [b((.15, T-.20, .15), (-1.5, .10+(T-.20)/2, s*W), oak, .008, Y), b((.24, .07, .24), (-1.5, .035, s*W), "court_base", .012), b((.17, .10, .012), (-1.5, .16, s*W+.080), "room_dark", .002), b((.17, .10, .012), (-1.5, .16, s*W-.080), "room_dark", .002)]
            out += screws([(-1.5-.05, .17, s*(W+.086)), (-1.5+.05, .17, s*(W+.086))], (0, 0, s), .009, "room_dark", 6)
            for k in (-1, 1): out.append(beam((-1.5+k*.06, T-.62, s*W), (-1.5+k*.56, T-.13, s*W), .06, .10, oak, .004))
            out.append(beam((-1.5, T-.58, s*(W-.06)), (-1.5, T-.06, s*(W-.58)), .06, .10, oak, .004, X))
        out.append(b((2.996, .19, .12), (0, T, s*W), oak, .006, X))
        for x in (-1.5, -.75, 0., .75): out.append(beam((x, T+.10-(E-W)*rise, s*E), (x, R, s*.02), .06, .11, oak, .003, X))
        # Boards, then shingles that run past them, then the gutter on its brackets.
        mid = lambda off: Vector((0, (T+.16-(E-W)*rise+R+.06)/2, s*E/2))+Vector((0, slope.z, s*-slope.y))*off
        long = math.hypot(E+.02, (E)*rise)
        for off, thick, wide, mat in ((.012, .022, long, "pine_boards"), (.046, .044, long+.10, "pine_shake")):
            p = b((2.998, thick, wide), (0, 0, 0), mat, .004, X*s).turn(math.degrees(math.atan(rise))*s, X); out.append(p.move(*(mid(off)+Vector((0, slope.y, s*slope.z))*(.05 if mat == "pine_shake" else 0))))
        g = [(.06*math.cos(a), .06*math.sin(a)) for a in [math.pi*(1+k/6) for k in range(7)]]; g += [(q[0]*.9, q[1]*.9) for q in g[::-1]]
        out.append(sweep([(-1.499, T-.06-(E-W)*rise+.10, s*(E+.10)), (1.499, T-.06-(E-W)*rise+.10, s*(E+.10))], g, "room_zinc"))
    if posts: out += [b((.12, .17, 2*W-.10), (-1.5, T-.02, 0), oak, .006, Z), b((.10, R-T-.15, .12), (-1.5, (R+T)/2-.02, 0), oak, .005, Y)]
    out += [b((2.996, .16, .05), (0, R-.02, 0), oak, .004, X), sweep([(-1.499, R+.115, 0), (1.499, R+.115, 0)], [(-.16, -.066), (0, .004), (.16, -.066), (.16, -.056), (0, .018), (-.16, -.056)], "room_zinc")]
    return out, {"reach": .6, "rays": 32}

@prop
def pine_bay(): return walk()

@prop
def pine_knuckle():
    """Where two covered walks meet at a corner: a square hipped roof over both their ends, its one free post, a finial."""
    oak = "pine_beam"; out = [b((.18, 2.62, .18), (-1.6, 1.31, -1.6), oak, .010, Y), b((.28, .07, .28), (-1.6, .035, -1.6), "court_base", .012)]; E, y0, y1 = 2.75, 2.46, 4.55
    for s in (-1, 1): out += [b((3.4, .20, .14), (0, 2.62, s*1.6), oak, .006, X), b((.14, .20, 3.4), (s*1.6, 2.62, 0), oak, .006, Z)]
    for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)): out.append(beam((sx*E, y0-.06, sz*E), (sx*.03, y1-.10, sz*.03), .09, .14, oak, .004))
    for k in range(4):
        for off, mat, more in ((.0, "pine_boards", 0.), (.055, "pine_shake", .06)):
            e = E+more; bm = bmesh.new(); f = [bm.verts.new(q) for q in ((-e, y0+off-more*.7, e), (e, y0+off-more*.7, e), (0, y1+off, 0))]; bm.faces.new(f if off else f[::-1]); p = Part(bm, mat, Vector((0, y1-y0, -E)).normalized() if off else X); out.append(p.turn(90*k))
        g = [(.06*math.cos(a), .06*math.sin(a)) for a in [math.pi*(1+j/6) for j in range(7)]]; g += [(q[0]*.9, q[1]*.9) for q in g[::-1]]
        out += [b((2*E+.12, .10, .03), (0, y0+.02, E+.04), oak, 0, X).turn(90*k), sweep([(-E-.16, y0+.02, E+.13), (E+.16, y0+.02, E+.13)], g, "room_zinc").turn(90*k), bar((-E, y0+.09, E), (0, y1+.09, 0), .035, "room_zinc", 6).turn(90*k)]
    return out+[lathe([(.10, 0), (.12, .02), (.05, .10), (.03, .34), (0, .36)], "room_zinc", 12).move(0, y1+.04, 0)], {"reach": .8, "rays": 32}

@prop
def pine_gate():
    """A gabled gateway 7.2 m wide that is walked through along z, 3.2 m deep: a porch before a door, or the way out of
    the court. The covered walks come in under its eaves at either side."""
    oak = "pine_beam"; W, D, T, R, E = 3.6, 1.6, 3.02, 5.35, 4.25; out = []; rise = (R-T-.1)/W; a = math.atan(rise); long = math.hypot(E+.06, E*rise)
    for sx in (-1, 1):
        for sz in (-1, 1): out += [b((.20, T, .20), (sx*W, T/2, sz*D), oak, .010, Y), b((.32, .08, .32), (sx*W, .04, sz*D), "court_base", .012), beam((sx*W, T-.75, sz*D), (sx*(W-.75), T-.02, sz*D), .08, .13, oak, .005)]
        out += [b((.18, .24, 2*D+1.5), (sx*W, T+.02, 0), oak, .008, Z)]
        mid = Vector((sx*E/2, (T+.12-(E-W)*rise+R+.06)/2, 0)); n = Vector((sx*math.sin(a), math.cos(a), 0))
        for off, thick, wide, mat, end in ((.0, .024, long, "pine_boards", 0.), (.04, .05, long+.12, "pine_shake", .06)):
            out.append(b((wide, thick, 2*D+1.9+end), (0, 0, 0), mat, .004, Z if mat == "pine_boards" else X).turn(-sx*math.degrees(a), Z).move(*(mid+n*off)))
        out.append(sweep([(sx*(E+.12), T-(E-W)*rise+.10, -D-.98), (sx*(E+.12), T-(E-W)*rise+.10, D+.98)], [(.07*math.cos(math.pi*(1+k/6)), .07*math.sin(math.pi*(1+k/6))) for k in range(7)]+[(.062*math.cos(math.pi*(2-k/6)), .062*math.sin(math.pi*(2-k/6))) for k in range(7)], "room_zinc"))
        for sz in (-1, 1): out.append(beam((sx*(E+.05), T+.10-(E-W)*rise, sz*(D+.96)), (0, R+.06, sz*(D+.96)), .04, .24, oak, .004))
    for z in (-D, 0., D):
        out += [b((2*W+.10, .24, .16), (0, T+.02, z), oak, .008, X), b((.16, R-T-.2, .16), (0, (R+T)/2, z), oak, .006, Y)]
        for sx in (-1, 1): out += [beam((sx*E, T+.02-(E-W)*rise, z), (0, R-.04, z), .10, .18, oak, .005), beam((sx*.10, T+.35, z), (sx*W*.55, R-.24-W*.55*rise, z), .08, .12, oak, .004)]
    return out+[b((.10, .22, 2*D+1.9), (0, R-.12, 0), oak, .006, Z), sweep([(0, R+.12, -D-.99), (0, R+.12, D+.99)], [(-.18, -.10), (0, .0), (.18, -.10), (.18, -.088), (0, .014), (-.18, -.088)], "room_zinc")], {"reach": .8, "rays": 24}

@prop
def pine_fount():
    """Spring water, to drink: a block of stone with a bowl worn in its top, a spout that runs, a cup on a chain."""
    out = [scenery.stone_(301, (.34, .50, .30), 13).as_("green_rock").move(0, .40, 0), lathe([(0, .0), (.10, .006), (.17, .05), (.19, .062), (.22, .058), (.22, .03), (.20, .0)], "green_granite", 24).move(0, .83, .02), lathe([(0, .034), (.150, .034)], "ctrl_tea", 20).move(0, .83, .02)]
    out += [b((.12, .62, .10), (0, .95, -.22), "wood", .012, Y), sweep(bend([(0, 1.16, -.20), (0, 1.20, -.06), (0, 1.12, .0)], .04, 4), .013, "brass"), bar((0, 1.115, 0), (0, .868, .004), .006, "room_edge", 6)]
    return out+[lathe([(0, 0), (.032, 0), (.038, .07), (.035, .07), (.029, .006), (0, .006)], "room_zinc", 14).move(.13, 1.02, -.15), sweep([(.095, 1.06, -.165), (.08, .98, -.16), (.06, 1.05, -.17)], .003, "room_steel")], {"reach": .3}

@prop
def pine_lantern():
    """A lantern on a rod, its foot at y = 0 and the hook .5 m over it."""
    out = [cyl((0, .06, 0), (0, .262, 0), .034, "lamp", sides=12), lathe([(0, 0), (.062, 0), (.070, .010), (.070, .022), (.030, .030), (0, .030)], "metal", 16), lathe([(0, .335), (.024, .335), (.030, .312), (.088, .272), (.092, .262), (.030, .262), (0, .262)], "metal", 16), bar((0, .33, 0), (0, .50, 0), .006, "metal", 6)]
    for k in range(4): a = TAU*(k+.5)/4; out.append(bar((.064*math.cos(a), .02, .064*math.sin(a)), (.064*math.cos(a), .27, .064*math.sin(a)), .004, "metal", 5))
    out.append(ring((0, .15, 0), UP, .067, .006, .004, "metal", 16))
    return out

def boot(x, z, y=0., mat="room_rail", lean=0., turn=0.):
    """A walking boot, its toe toward +z."""
    sole = slab([(a*.046*(1. if c > 0 else .84), c) for a, c in ((1, -.09), (1, .0), (1, .08), (.7, .15), (.2, .168), (-.2, .168), (-.7, .15), (-1, .08), (-1, 0), (-1, -.09), (-.6, -.116), (.6, -.116))][::-1], .026, "court_rubber", bevel=.004, segments=1).move(y=.013)
    rows = [oval(.026, .043, .132, 0, .026, 12, 2.8), oval(.066, .044, .126, 0, .020, 12, 2.6), oval(.098, .040, .094, 0, -.008, 12), oval(.140, .038, .064, 0, -.036, 12), oval(.200, .044, .058, 0, -.040, 12), oval(.208, .040, .054, 0, -.040, 12), oval(.180, .034, .046, 0, -.040, 12)]
    out = [sole, loft(rows, mat, smooth=70.), loft([oval(.196, .047, .062, 0, -.040, 12), oval(.214, .046, .061, 0, -.040, 12)], "room_cloth", smooth=70.)]
    for k in range(4): out.append(b((.052, .005, .006), (0, .105+.026*k, .062-.018*k), "room_paper", 0).turn(12*(1 if k % 2 else -1), Z, (0, .105+.026*k, 0)))
    return [q.turn(lean, X, (0, 0, -.1)).turn(turn).move(x, y, z) for q in out]

@prop
def pine_boots():
    """Where boots come off: a slatted seat over a shelf of them, some dry and some not, and poles in a stand."""
    out = []
    for x in (-.74, .74): out += [b((.05, .43, .05), (x, .215, z), "wood", .005, Y) for z in (-.15, .15)]+[b((.045, .05, .26), (x, .36, 0), "wood", .004), b((.045, .04, .26), (x, .09, 0), "wood", .004)]
    for k in range(4): out += [b((1.60, .026, .082), (0, .443, -.135+.09*k), "wood", .005), b((1.44, .020, .070), (0, .120, -.120+.08*k), "wood", .004)]
    r = random.Random(4)
    for k, m in enumerate(("room_rail", "room_dark", "room_accent", "room_case")): out += boot(-.60+.36*k, -.02+r.uniform(-.01, .02), .130, m, 0, r.uniform(-7, 7))+boot(-.60+.36*k+.112, -.02+r.uniform(-.01, .02), .130, m, 0, r.uniform(-7, 7))
    out += boot(-.36, .30, 0, "room_rail", 0, 12)+boot(-.22, .33, 0, "room_rail", 0, -28)
    out += [lathe([(0, 0), (.10, 0), (.11, .01), (.11, .42), (.102, .42), (.102, .02), (0, .02)], "room_zinc", 16).move(.94, 0, -.03)]
    for k in range(3): a = 1.1+k*2.1; q = (.94+.04*math.cos(a), .03, -.03+.04*math.sin(a)); t = (.94+.085*math.cos(a), 1.14+.05*k, -.03+.085*math.sin(a)); out += [bar(q, t, .008, ("room_steel", "wood", "room_steel")[k], 6), bar(Vector(q).lerp(Vector(t), .88), t, .014, "court_rubber", 7)]
    return out

def coat(x, long, mat, seed, open_=.0):
    """A coat on its hook, hanging in folds from the neck."""
    r = random.Random(seed); n = 14; rings = []; ph = [r.random()*TAU for _ in range(4)]
    for k in range(7):
        t = k/6; y = 1.58-long*t; w = .055+.155*min(1., (t*3.2)**.7)+.030*t; d = .040+.060*min(1., t*3)+.012*t; ro = []
        for i in range(n):
            a = TAU*i/n; f = 1.+(.05+.12*t)*math.sin(4*a+ph[0]+.7*t)+.07*t*math.sin(7*a+ph[1]); ro.append((x+w*f*math.cos(a), y-.012*math.sin(3*a+ph[2])*t, .115+d*f*math.sin(a)))
        rings.append(ro)
    out = [loft(rings, mat, smooth=80.)]
    for s in (-1, 1):
        a = [(x+s*.13, 1.50, .13), (x+s*.215, 1.34, .14), (x+s*.225, 1.10, .15+.02*s), (x+s*.205, 1.58-min(long, .74), .16)]
        out.append(sweep(bend(a, .10, 3), hexed(.050, 7), mat, scale=lambda t: 1.05-.22*t+.05*math.sin(9*t+ph[3])))
    out.append(sweep([(x-.085, 1.54, .16), (x-.05, 1.60, .10), (x+.05, 1.60, .10), (x+.085, 1.54, .16)], hexed(.026, 7), mat))
    return out

@prop
def pine_coats():
    """A board of hooks on the wall, two metres long, a shelf over it, and what five people took off."""
    out = [b((2.0, .13, .024), (0, 1.62, .012), "wood", .004), b((2.0, .024, .28), (0, 1.80, .14), "wood", .005)]
    for x in (-.9, 0, .9): out.append(b((.024, .10, .20), (x, 1.74, .11), "wood", .003))
    for k in range(7): x = -.84+.28*k; out += [sweep(bend([(x, 1.60, .02), (x, 1.575, .085), (x, 1.625, .100)], .02, 3), .006, "metal"), sweep(bend([(x, 1.65, .02), (x, 1.67, .125), (x, 1.71, .135)], .02, 3), .006, "metal"), b((.028, .10, .006), (x, 1.62, .027), "metal", .002)]
    out += coat(-.84, .82, "room_accent_cloth", 3)+coat(-.28, 1.0, "cloth", 5)+coat(.28, .78, "room_case", 7)+coat(.84, .90, "ctrl_seat", 9)
    # A scarf, a hat, a rope and a day sack.
    out += [sweep(bend([(0, 1.12, .10), (-.02, 1.60, .08), (.05, 1.62, .12), (.06, .98, .13)], .03, 3), [(-.05, -.012), (.05, -.012), (.05, .012), (-.05, .012)], "room_accent_cloth")]
    out += [lathe([(0, .10), (.05, .10), (.088, .075), (.098, .02), (.092, 0), (0, 0)], "cloth", 18).move(-.62, 1.812, .14), sweep([(-.05+.105*math.cos(TAU*k/12), 1.822+.0022*k, .14+.105*math.sin(TAU*k/12)) for k in range(37)], .010, "pad_hosing"), cushion((.30, .19, .22), (.50, 1.912, .14), "room_case", .02, .05, 4)]
    return out, {"reach": .3}

@prop
def pine_kitchen():
    """Where the kettle is: three metres of counter with a sink let in, a shelf of mugs, somebody's lunch."""
    out = [b((3.0, .04, .64), (0, .88, 0), "wood", .006), b((2.96, .09, .52), (0, .045, -.02), "room_dark", .003)]
    for k in range(5):
        x = -1.2+.6*k
        if k == 3: out += [b((.592, .74, .57), (x, .47, -.01), "room_powder", .006), sweep([(x-.24, .55, .285), (x-.24, .55, .325), (x-.24, .76, .325), (x-.24, .76, .285)], .008, "court_steel")]; continue
        out += [b((.596, .75, .56), (x, .47, -.02), "suit_case", .004), b((.586, .74, .018), (x, .47, .270), "room_locker", .003), sweep(bend([(x+.22, .70, .278), (x+.22, .70, .304), (x+.22, .80, .304), (x+.22, .80, .278)], .01, 2), .005, "court_steel")]
    # The sink is a tray under a hole nobody looks into: a dark floor and a steel rim.
    out += [b((.52, .006, .40), (-.62, .9025, .02), "court_steel", 0), b((.44, .004, .32), (-.62, .9065, .02), "room_dark", 0), cyl((-.62, .9086, .02), (-.62, .911, .02), .034, "court_steel", sides=14)]
    out += [cyl((-.62, .90, -.22), (-.62, .935, -.22), .026, "court_steel", sides=14), sweep(bend([(-.62, .93, -.22), (-.62, 1.20, -.22), (-.62, 1.20, -.02), (-.62, 1.12, -.02)], .08, 5), .012, "court_steel"), bar((-.62, .96, -.22), (-.54, .975, -.20), .007, "court_steel")]
    # A rack with plates and a cup drying.
    out += [b((.42, .012, .34), (-1.20, .910, .02), "room_steel", .003)]+[bar((-1.38+.05*k, .915, -.10), (-1.38+.05*k, 1.0, -.10), .003, "room_steel", 5) for k in range(8)]
    for k in range(4): out.append(lathe([(0, 0), (.06, 0), (.10, .014), (.10, .018), (.058, .006), (0, .006)], "suit_shell", 18).turn(82, X).turn(90).move(-1.355+.05*k, 1.02, -.02))
    out += mug(-1.08, .918, .08, "room_accent", 1.2)
    # The kettle on its foot, tea, a jar of spoons, a loaf on a board.
    out += [cyl((.02, .90, -.08), (.02, .922, -.08), .085, "ctrl_black", sides=20), lathe([(0, 0), (.078, 0), (.082, .01), (.070, .14), (.052, .185), (.030, .196), (.012, .200), (.012, .214), (0, .216)], "court_steel", 24).move(.02, .922, -.08), sweep(bend([(.094, 1.08, -.08), (.15, 1.10, -.08), (.145, .96, -.08), (.098, .945, -.08)], .03, 4), .010, "ctrl_black"), cyl((-.045, 1.06, -.08), (-.088, 1.095, -.08), .018, "court_steel", end=.009, sides=10)]
    out += [b((.09, .12, .09), (.24, .96, -.18), "room_case", .010), b((.09, .12, .09), (.35, .96, -.18), "room_accent", .010), lathe([(0, 0), (.04, 0), (.043, .11), (.039, .11), (.036, .01), (0, .01)], "suit_shell", 14).move(.47, .90, -.16)]+[bar((.47, .92, -.16), (.47+.02*math.cos(k*2.1), 1.07, -.16+.02*math.sin(k*2.1)), .004, "court_steel", 5) for k in range(4)]
    out += [b((.36, .022, .22), (.98, .911, .06), "room_oak", .006), cushion((.20, .10, .115), (.93, .972, .06), "room_rail", .016, .045, 4), b((.20, .004, .022), (1.10, .926, .12), "court_steel", 0).turn(20, Y, (1.10, .926, .12)), b((.11, .10, .12), (1.36, .95, -.10), "cloth", .02)]
    # Tiles behind, and the shelf.
    out += [b((3.0, .52, .012), (0, 1.16, -.314), "suit_shell", .002, X)]+[b((.004, .52, .002), (-1.35+.15*k, 1.16, -.3075), "stone", 0) for k in range(19)]+[b((3.0, .004, .002), (0, 1.03+.13*k, -.3075), "stone", 0) for k in range(3)]
    out += [b((2.6, .028, .22), (-.1, 1.52, -.21), "wood", .005)]+[b((.02, .12, .18), (x, 1.45, -.22), "metal", .003) for x in (-1.2, -.1, 1.0)]
    r = random.Random(8)
    for k in range(9): out += mug(-1.28+.135*k+r.uniform(-.012, .012), 1.534, -.20+r.uniform(-.02, .03), r.choice(("suit_shell", "suit_shell", "room_accent", "room_locker", "room_case")), r.random()*TAU)
    for k in range(6): h = .13+.05*(k*5 % 3); x = .10+.16*k; out += [lathe([(0, 0), (.046, 0), (.05, .008), (.05, h), (.042, h+.01), (0, h+.01)], ("room_paper", "room_accent", "soil", "brass", "room_paper", "room_leaf")[k], 14).move(x, 1.534, -.21), lathe([(0, h+.01), (.046, h+.01), (.046, h+.03), (0, h+.03)], "wood", 14).move(x, 1.534, -.21)]
    return out, {"reach": .35}

@prop
def pine_stool():
    """A turned seat on four legs, for a bench of .9 m."""
    out = [lathe([(0, .630), (.150, .630), (.172, .642), (.174, .658), (.158, .668), (.05, .662), (0, .660)], "wood", 24)]
    for k in range(4): a = TAU*(k+.5)/4; c, s = math.cos(a), math.sin(a); out += [bar((.205*c, 0, .205*s), (.115*c, .635, .115*s), .015, "metal", 8, .013), cyl((.206*c, 0, .206*s), (.204*c, .02, .204*s), .018, "court_rubber", sides=8)]
    return out+[ring((0, .24, 0), UP, .182, .016, .016, "metal", 24)]

@prop
def pine_chair():
    """An oak chair with a slatted back, its seat dished."""
    out = [cushion((.42, .030, .42), (0, .445, 0), "wood", 0, .012, 5, .010)]
    for s in (-1, 1): out += [beam((s*.175, 0, .17), (s*.165, .435, .165), .036, .036, "wood", .006, Z), sweep(bend([(s*.18, 0, -.19), (s*.17, .44, -.175), (s*.165, .84, -.255)], .3, 5), rounded(.034, .036, .008, 1), "wood"), beam((s*.17, .20, -.17), (s*.17, .20, .16), .020, .030, "wood")]
    for y, z in ((.60, -.200), (.70, -.222), (.80, -.243)): out.append(sweep([(-.17, y, z), (-.08, y, z-.020), (.08, y, z-.020), (.17, y, z)], rounded(.012, .062, .004, 1), "wood"))
    out.append(beam((-.17, .20, .0), (.17, .20, .0), .020, .030, "wood"))
    return out

@prop
def pine_table():
    """A trestle table two metres long: four boards, two trestles, a wedge through each."""
    out = [refine(b((2.0, .036, .205), (0, .732, -.315+.21*k), "wood", .005), .6) for k in range(4)]
    for s in (-1, 1): out += [b((.09, .05, .74), (s*.72, .69, 0), "wood", .006), b((.10, .06, .70), (s*.72, .03, 0), "wood", .008), b((.065, .62, .24), (s*.72, .37, 0), "wood", .006, Y), b((.030, .10, .030), (s*.80, .34, 0), "wood", .004)]
    return out+[b((1.72, .11, .036), (0, .33, 0), "wood", .005)]

@prop
def pine_lamp(): return lamp_(0, 0, 0)

@prop
def pine_logs():
    """A metre and a half of split logs between two stakes, their ends out."""
    r = random.Random(12); out = []; y = .075
    for row in range(9):
        x = -.70+(.045 if row % 2 else 0)
        while x < .70:
            w = r.uniform(.055, .085); n = 5+r.randrange(3); a0 = r.random()*TAU; z = r.uniform(-.02, .02); pts = [(w*(.72+.28*r.random())*math.cos(a0+TAU*k/n), w*(.72+.28*r.random())*.86*math.sin(a0+TAU*k/n)) for k in range(n)]
            p = sweep([(x, y, -.18+z), (x, y, .18+z)], pts, "green_bark", grain=Z); out.append(p); bm = bmesh.new(); bm.faces.new([bm.verts.new((-q[0]*.93+x, q[1]*.93+y, .1815+z)) for q in pts][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if list(bm.faces)[0].normal.z < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
            out.append(Part(bm, "room_soffit" if r.random() < .3 else "wood", X)); x += w*1.82
        y += .117
    for s in (-1, 1): out.append(b((.07, 1.16, .07), (s*.80, .58, 0), "wood", .008, Y))
    return out+[b((1.70, .06, .07), (0, .02, z), "wood", .006) for z in (-.12, .12)], {"reach": .25, "rays": 24}

# ---- the field lab

def bottle(x, y, z, r, h, mat, cap="ctrl_black"):
    return [lathe([(0, 0), (r, 0), (r, h*.62), (r*.36, h*.80), (r*.36, h*.90), (0, h*.90)], mat, 12).move(x, y, z), cyl((x, y+h*.88, z), (x, y+h, z), r*.46, cap, sides=10)]

@prop
def pine_bench():
    """A lab bench three metres long, worked at from +z: a stone top on steel, drawers at both ends, power and a rail of
    bottles along the back."""
    out = [refine(b((3.0, .032, .76), (0, .884, 0), "room_solid", .006), .7), b((2.92, .05, .66), (0, .845, 0), "court_frame", .003)]
    for x in (-1.10, 1.10):
        out.append(b((.62, .70, .58), (x, .47, -.03), "room_powder", .005))
        for y, h in ((.735, .13), (.590, .15), (.350, .32)): out += drawer(x, y, .268, .61, h, "room_locker")
        out.append(b((.58, .10, .50), (x, .06, -.03), "room_dark", .002))
    for x in (-.76, .76): out.append(b((.04, .82, .04), (x, .41, .30), "court_frame", .003, Y))
    out.append(b((1.54, .04, .03), (0, .20, -.28), "court_frame", .003))
    # The rail behind: posts, two shelves with a lip, sockets.
    for x in (-1.44, 0, 1.44): out.append(b((.035, .66, .05), (x, 1.22, -.34), "court_steel", .003, Y))
    for y in (1.20, 1.50): out += [b((2.96, .020, .20), (0, y, -.29), "wood", .004), b((2.96, .022, .006), (0, y+.018, -.193), "court_steel", 0)]
    out.append(b((2.96, .09, .05), (0, .95, -.35), "room_powder", .004)); out += [b((.075, .050, .006), (-1.2+.34*k, .952, -.323), "suit_shell", .003) for k in range(8)]
    r = random.Random(21); x = -1.34
    while x < 1.34:
        if abs(x) < .06: x += .10; continue
        k = r.random()
        if k < .55: s = r.uniform(.026, .044); out += bottle(x+s, 1.21, -.29+r.uniform(-.03, .03), s, r.uniform(.11, .21), r.choice(("room_rail", "room_locker", "suit_shell", "room_edge")), r.choice(("ctrl_black", "room_accent", "suit_shell"))); x += 2*s+.012
        elif k < .75: out.append(b((.12, .12, .14), (x+.06, 1.27, -.29), r.choice(("suit_case", "room_case", "room_accent")), .006)); x += .135
        else: x += r.uniform(.05, .16)
    x = -1.36
    while x < 1.30:
        w = r.uniform(.14, .30)
        if r.random() < .7 and abs(x+w/2) > w/2+.03: out += [b((w, .13, .16), (x+w/2, 1.576, -.29), r.choice(("suit_case", "room_paper", "room_case")), .006), b((.07, .035, .002), (x+w/2, 1.576, -.209), "room_paper", 0)]
        x += w+.02
    return out, {"reach": .4}

@prop
def pine_micro():
    """A microscope for two eyes, its box of slides, a notebook with a pencil across it and a cold mug."""
    w, k = "suit_shell", "ctrl_black"
    out = [b((.18, .035, .25), (0, .0175, .02), w, .012), b((.11, .05, .11), (0, .055, -.04), w, .012), loft([oval(.035, .045, .032, 0, -.075, 12), oval(.15, .036, .030, 0, -.095, 12), oval(.26, .036, .034, 0, -.085, 12), oval(.32, .040, .050, 0, -.050, 12)], w, smooth=70.),
        b((.15, .012, .14), (0, .150, .035), k, .003), b((.030, .002, .075), (.01, .157, .035), "room_edge", 0), cyl((0, .042, .035), (0, .062, .035), .030, k, sides=16), cyl((0, .061, .035), (0, .063, .035), .020, "lamp", sides=14), cyl((0, .10, .035), (0, .143, .035), .022, k, sides=14),
        b((.085, .05, .13), (0, .325, .0), w, .014), cyl((0, .285, .035), (0, .312, .035), .036, k, sides=16)]
    for a in range(3): t = TAU*a/3; q = Vector((.016*math.cos(t), 0, .016*math.sin(t))); out.append(cyl((q.x, .286, .035+q.z), (q.x*1.7, .235 if a == 1 else .248, .035+q.z*1.7), .0095, "court_steel", sides=10))
    for s in (-1, 1): out += [cyl((s*.028, .335, .045), (s*.032, .405, .115), .015, w, sides=12), cyl((s*.032, .403, .113), (s*.033, .425, .135), .0185, k, sides=12), cyl((s*.046, .085, -.080), (s*.075, .085, -.080), .024, k, sides=14), cyl((s*.074, .085, -.080), (s*.086, .085, -.080), .013, k, sides=12)]
    out += [b((.19, .032, .11), (.27, .016, -.02), "wood", .004)]+[b((.004, .010, .080), (.20+.010*j, .034, -.02), "room_paper" if j % 4 else "room_edge", 0) for j in range(15)]
    out += [b((.30, .008, .21), (-.36, .006, .08), "room_accent", .002), b((.145, .006, .20), (-.436, .012, .08), "room_paper", .001), b((.145, .006, .20), (-.285, .012, .08), "room_paper", .001), bar((-.32, .019, .03), (-.22, .019, .16), .0035, "room_safety", 6)]
    out += [b((.10, .0012, .003), (-.436+.004*(j % 3), .0157, .0+.018*j), "room_dark", 0) for j in range(8)]
    return out+mug(-.17, 0, -.16, "room_accent", 2.2)

@prop
def pine_glove():
    """A glove box a metre and a half wide on its stand: a sloped window, two ports with black gloves in them, an airlock
    at its right and the gauge that says how little of the island's air is inside."""
    out = []; s, k = "room_steel", "ctrl_black"
    for x in (-.68, .68):
        for z in (-.30, .30): out += [b((.045, .86, .045), (x, .44, z), "court_frame", .004, Y), cyl((x, 0, z), (x, .02, z), .03, "court_rubber", sides=10)]
        out.append(b((.04, .04, .60), (x, .16, 0), "court_frame", .003))
    out += [b((1.40, .04, .04), (0, .16, -.30), "court_frame", .003), b((1.48, .05, .70), (0, .885, 0), "court_frame", .004)]
    side = [(.36, .91), (.36, 1.22), (.12, 1.72), (-.34, 1.72), (-.34, .91)]
    out.append(slab([(z, y) for z, y in side], 1.44, s, bevel=.012, segments=1, plane="zy"))
    # The window lies on the slope: a frame, a dark room behind the pane, a strip lamp and some samples seen through it.
    n = Vector((0, .24, .50)).normalized(); mid = Vector((0, 1.47, .24)); tilt = -math.degrees(math.atan2(.24, .50))
    lay = lambda p, up=0.: p.turn(tilt, X).move(*(mid+n*up))
    out += [lay(b((1.24, .46, .018), (0, 0, 0), k, .004), .004), lay(b((1.14, .37, .004), (0, 0, 0), "room_dark", 0), .015), lay(b((1.05, .020, .004), (0, .15, 0), "lamp", 0), .018), lay(quad(1.16, .39, (0, 0, 0), "glass"), .026)]
    for j in range(5): out.append(lay(b((.05+.02*(j % 3), .05+.02*(j*2 % 3), .006), (-.40+.19*j, -.09, 0), "room_rock" if j % 2 else "room_moon", .002), .019))
    for x in (-.30, .30):
        out += [ring((x, 1.075, .375), Z, .130, .040, .026, s, 26), ring((x, 1.075, .398), Z, .112, .016, .012, k, 26)]
        g = [(x, 1.075, .37), (x+.01, 1.070, .43), (x+.03*(1 if x > 0 else -1), 1.03, .49), (x+.04*(1 if x > 0 else -1), .97, .52)]
        out.append(sweep(bend(g, .05, 3), hexed(.095, 12), k, scale=lambda t: 1.-.50*t)); f = Vector(g[-1])
        for j in range(4): out.append(sweep([f+Vector((-.034+.022*j, .02, 0)), f+Vector((-.040+.026*j, -.045, .008)), f+Vector((-.038+.025*j, -.085, .022))], hexed(.013, 6), k, scale=lambda t: 1-.25*t))
        out.append(sweep([f+Vector((-.04 if x > 0 else .04, .03, 0)), f+Vector((-.075 if x > 0 else .075, -.01, .02)), f+Vector((-.080 if x > 0 else .080, -.045, .03))], hexed(.014, 6), k))
    out += [cyl((.72, 1.16, -.02), (1.02, 1.16, -.02), .17, s, sides=28), ring((1.02, 1.16, -.02), X, .195, .03, .03, s, 28), cyl((1.03, 1.16, -.02), (1.055, 1.16, -.02), .165, k, sides=28), beam((1.075, 1.16, -.18), (1.075, 1.16, .14), .03, .03, "court_steel"), cyl((1.05, 1.16, -.02), (1.10, 1.16, -.02), .030, "court_steel", sides=14)]
    out += [cyl((-.55, 1.74, -.15), (-.55, 1.80, -.15), .055, k, sides=20), cyl((-.55, 1.795, -.15), (-.55, 1.802, -.15), .046, "suit_shell", sides=20), bar((-.55, 1.72, -.15), (-.55, 1.76, -.15), .012, "brass"), sweep(bend([(-.72, 1.55, -.25), (-.86, 1.55, -.25), (-.86, .30, -.25), (-.86, .02, -.25)], .08, 4), .020, "room_gasket"), sweep(bend([(.45, 1.72, -.22), (.45, 1.90, -.22), (.20, 1.90, -.22), (.20, 1.72, -.22)], .06, 4), .014, "court_steel")]
    return out, {"reach": .4}

@prop
def pine_saw():
    """The rock saw: a wet blade under a hood, a vice on rails, a tray that catches the slurry, all of it splashed."""
    out = []; y0 = "room_safety"
    for x in (-.46, .46):
        for z in (-.30, .30): out.append(beam((x*1.06, 0, z*1.08), (x*.94, .72, z*.92), .05, .05, "room_case", .004, Z))
    out += [b((1.10, .16, .78), (0, .78, 0), "room_case", .012), b((1.02, .02, .70), (0, .858, 0), "court_steel", .003), b((1.16, .05, .84), (0, .86, 0), "room_case", .010)]
    out += [b((.92, .010, .60), (0, .888, 0), "court_grating", 0)]+[bar((-.44, .905, z), (.44, .905, z), .012, "court_steel") for z in (.08, .28)]
    out += [b((.26, .05, .28), (.12, .935, .18), "room_dark", .006), b((.05, .10, .26), (.0, 1.0, .18), "room_dark", .005), b((.05, .10, .26), (.24, 1.0, .18), "room_dark", .005), bar((.26, 1.0, .18), (.40, 1.0, .18), .011, "court_steel"), sweep([(.40, .95, .18), (.40, 1.05, .18)], .008, "court_steel"), scenery.stone_(3, (.095, .07, .11), 11).as_("room_rock").move(.12, 1.02, .18)]
    out += [cyl((-.032, 1.03, -.10), (-.028, 1.03, -.10), .205, "court_steel", sides=36), cyl((-.06, 1.03, -.10), (.02, 1.03, -.10), .045, "room_dark", sides=16)]
    hood = [(-.24*math.cos(math.radians(a)), .24*math.sin(math.radians(a))) for a in range(-10, 191, 15)]
    out += [loft([[(x, 1.04+v*1.06, -.10+z*1.06) for z, v in hood]+[(x, 1.04+v, -.10+z) for z, v in hood[::-1]] for x in (-.085, .035)], y0, smooth=40.), slab([(z, v) for z, v in hood], .006, y0, .001, 1, "zy").move(-.088, 1.04, -.10)]
    out += [b((.30, .22, .24), (-.30, 1.03, -.14), "room_locker", .02)]+[b((.09, .13, .05), (-.36, 1.03, .02), "room_dark", .006), cyl((-.385, 1.06, .045), (-.385, 1.06, .058), .015, "court_red", sides=12), cyl((-.335, 1.06, .045), (-.335, 1.06, .056), .012, "room_edge", sides=12)]
    out += [sweep(bend([(.0, 1.27, -.10), (.0, 1.40, -.14), (.0, 1.40, -.40), (.2, .5, -.42), (.25, .30, -.20)], .08, 4), .010, "room_gasket"), lathe([(0, 0), (.13, 0), (.15, .28), (.142, .28), (.124, .015), (0, .015)], "room_case", 20).move(.24, .02, -.02), lathe([(0, .19), (.138, .19)], "ctrl_tea", 20).move(.24, .02, -.02)]
    return out+[scenery.stone_(5+k, (.09, .06, .08), 10).as_("room_rock").move(-.42+.10*k, .915, .28-.03*k) for k in range(2)], {"reach": .4}

@prop
def pine_hood():
    """A fume cupboard 1.8 m wide: a sash half up on its weights, a stone floor with a retort stand and flasks, a duct away."""
    w, s = "room_powder", "court_steel"
    out = [b((1.80, .80, .78), (0, .44, -.03), "room_locker", .006), b((1.74, .08, .70), (0, .04, -.03), "room_dark", .003), b((1.80, .035, .86), (0, .90, 0), "room_solid", .006)]
    for x in (-.45, .45): out += [b((.87, .70, .016), (x, .46, .366), "room_locker", .003), sweep(bend([(x-.36, .70, .372), (x-.36, .70, .400), (x-.24, .70, .400), (x-.24, .70, .372)], .01, 2), .005, s)]
    for x in (-.84, .84): out.append(b((.12, 1.50, .84), (x, 1.665, -.01), w, .008, Y))
    out += [b((1.80, .42, .84), (0, 2.21, -.01), w, .010), b((1.56, 1.10, .02), (0, 1.46, -.40), "suit_shell", .002), b((1.56, .02, .70), (0, 1.995, -.05), "suit_shell", .002), b((1.30, .012, .05), (0, 1.978, .10), "lamp", 0)]
    out += [b((1.56, .05, .035), (0, 1.43, .375), s, .005), b((1.50, .55, .008), (0, 1.73, .375), "glass", 0), b((.34, .018, .03), (0, 1.405, .400), s, .004)]+[b((.035, .57, .03), (x, 1.72, .375), s, .003, Y) for x in (-.765, .765)]
    for k in range(3): out += [cyl((-.84, 1.10+.12*k, .412), (-.84, 1.10+.12*k, .435), .020, ("room_safety", "room_locker", "court_red")[k], sides=12)]
    out += [b((.09, .13, .008), (.84, 1.30, .414), "ctrl_black", .002), b((.07, .035, .004), (.84, 1.33, .419), "ctrl_lit", 0), cyl((0, 2.42, -.06), (0, 3.20, -.06), .15, "room_zinc", sides=24), ring((0, 2.80, -.06), UP, .162, .03, .012, "room_zinc", 24)]
    # Inside.
    out += [b((.26, .016, .16), (-.34, .926, -.10), "metal", .004), bar((-.40, .93, -.12), (-.40, 1.50, -.12), .007, s), bar((-.40, 1.34, -.12), (-.28, 1.34, -.08), .005, s), lathe([(0, 0), (.05, .004), (.066, .05), (.050, .09), (.018, .115), (.018, .17), (.014, .17), (.014, .115), (0, .11)], "room_edge", 16).move(-.27, 1.18, -.08), cyl((-.27, .926, -.08), (-.27, 1.05, -.08), .022, s, sides=12, end=.012)]
    out += bottle(.20, .918, -.16, .045, .20, "room_rail")+bottle(.32, .918, -.20, .040, .24, "suit_shell", "room_accent")+bottle(.42, .918, -.12, .034, .15, "room_rail")
    out += [lathe([(0, 0), (.055, 0), (.055, .008), (.020, .10), (.020, .13), (.016, .13), (.016, .10), (0, .02)], "suit_shell", 16).move(.04, .918, -.02), b((.20, .012, .14), (.30, .924, .10), "suit_shell", .004)]
    return out, {"reach": .5}

@prop
def pine_drawers():
    """A cabinet of shallow drawers full of rock, one of them left open, a tray and a hand lens on its top."""
    out = [b((1.20, 1.00, .60), (0, .56, 0), "room_case", .006), b((1.24, .030, .64), (0, 1.075, 0), "wood", .006), b((1.12, .06, .52), (0, .03, 0), "room_dark", .002)]
    for i in range(2):
        for k in range(8):
            x, y = -.295+.59*i, .125+.120*k
            if (i, k) == (1, 6): continue
            out += [b((.578, .112, .014), (x, y, .303), "room_case", .003), b((.10, .040, .003), (x-.14, y+.006, .3112), "room_paper", 0), b((.11, .050, .002), (x-.14, y+.006, .3105), "court_steel", 0), cyl((x+.14, y, .308), (x+.14, y, .330), .013, "court_steel", sides=10)]
    y = .125+.72; z = .52
    out += [b((.578, .112, .014), (.295, y, .72), "room_case", .003), b((.56, .008, .44), (.295, y-.045, z), "wood", 0), b((.008, .08, .44), (.015, y-.010, z), "wood", 0), b((.008, .08, .44), (.575, y-.010, z), "wood", 0), cyl((.435, y, .725), (.435, y, .748), .013, "court_steel", sides=10)]
    r = random.Random(31)
    for a in range(5):
        for c in range(4): out.append(scenery.stone_(40+a*4+c, (r.uniform(.026, .042), r.uniform(.020, .032), r.uniform(.026, .042)), 9).as_(r.choice(("room_rock", "room_moon", "green_rock", "rust"))).move(.075+.11*a, y-.022, .36+.10*c))
        if a: out.append(b((.005, .05, .43), (.020+.11*a, y-.020, z), "room_paper", 0))
    for c in range(3): out.append(b((.55, .05, .005), (.295, y-.020, .41+.10*c), "room_paper", 0))
    out += [b((.44, .012, .30), (-.24, 1.096, .02), "court_steel", .003)]+[scenery.stone_(70+k, (.05, .035, .045), 10).as_("room_rock" if k % 2 else "stone").move(-.36+.12*k, 1.13, .02+.03*(k % 2)) for k in range(3)]
    out += [ring((.22, 1.100, .12), UP, .040, .012, .006, "room_dark", 20), lathe([(0, .003), (.034, .003)], "room_edge", 16).move(.22, 1.096, .12), beam((.25, 1.100, .15), (.31, 1.100, .21), .016, .010, "room_dark")]+book(.42, 1.09, -.12, .20, .27, .03, "room_locker", 12)
    return out, {"reach": .3, "rays": 32}

@prop
def pine_rack():
    """A rack of drilled cores in flat boxes, 2.4 m wide: ten shelves of rock from under the island, each box marked with
    how far down it was."""
    out = []
    for x in (-1.2, 0, 1.2):
        for z in (-.26, .26): out.append(b((.05, 2.24, .05), (x, 1.12, z), "shed_steel", .004, Y))
        out += [b((.03, .03, .47), (x, y, 0), "shed_steel", 0) for y in (.12, 1.12, 2.18)]
    r = random.Random(41)
    for k in range(9):
        y = .20+.235*k
        for s in (-1, 1): out.append(b((1.14, .025, .05), (s*.60, y-.012, .262), "shed_steel", .002)); out.append(b((1.14, .025, .05), (s*.60, y-.012, -.262), "shed_steel", .002))
        for s in (-1, 1):
            if r.random() < .10: continue
            d = r.uniform(-.012, .03); q = b((1.09, .085, .54), (s*.60, y+.044, d), "wood", .003); out.append(q)
            top = quad(1.06, .50, (s*.60, y+.0875, d), "pine_core", "y"); top.shift = (r.random(), .1*r.randrange(10)); out.append(top)
            out += [b((.17, .050, .003), (s*.60-.34, y+.040, d+.2715), "room_paper", 0), b((.05, .030, .003), (s*.60+.40, y+.040, d+.2715), r.choice(("room_accent", "room_locker", "room_safety")), 0)]
    return out, {"reach": .3, "rays": 24}

@prop
def pine_tray():
    """The table where a core is read: three boxes on a slope toward whoever stands there, a lens on an arm, a log."""
    out = []
    for x in (-1.08, 1.08): out += [beam((x, 0, .34), (x, .80, .30), .07, .05, "wood", .005, X), beam((x, 0, -.36), (x, 1.02, -.32), .07, .05, "wood", .005, X), beam((x, .30, .33), (x, .30, -.35), .04, .06, "wood")]
    out += [beam((-1.08, .30, 0), (1.08, .30, 0), .05, .09, "wood")]; t = 16.; lay = lambda p, up=0.: p.turn(t, X).move(0, .925+up*math.cos(math.radians(t)), up*math.sin(math.radians(t)))
    out += [lay(b((2.34, .030, .80), (0, 0, 0), "wood", .005)), lay(b((2.34, .05, .02), (0, .035, .39), "wood", .004))]
    for k in range(2):
        x = -.575+1.15*k; out += [lay(b((1.10, .07, .56), (x, .05, .04), "wood", .003))]; q = quad(1.06, .50, (x, .0855, .04), "pine_core", "y"); q.shift = (.3+.4*k, .5*k); out.append(lay(q))
    out += [cyl((.98, .97, -.30), (.98, 1.0, -.30), .05, "metal", sides=16), sweep(bend([(.98, 1.0, -.30), (.98, 1.38, -.30), (.52, 1.34, .02)], .08, 4), .009, "court_steel"), ring((.46, 1.33, .06), (0, 1, .25), .095, .022, .010, "ctrl_black", 24), lathe([(0, .004), (.086, .004)], "room_edge", 20).turn(14, X).move(.46, 1.33, .06), ring((.46, 1.32, .063), (0, 1, .25), .090, .006, .02, "lamp", 24)]
    p = sheet("log", (-.92, 1.055, -.29), 1., up=(0, .35, -.94)); return out+[p]+[bar((-.60, .985, .36), (-.44, .985, .38), .005, "room_safety", 6)], {"reach": .4}

def slate(cell, w, h, k, wide):
    """A chalkboard on two posts, its middle 1.35 m up, a ledge with chalk and a cloth."""
    out = [b((w+.10, h+.10, .04), (0, 1.45, 0), "wood", .006, X), sheet(cell, (0, 1.45, .0215), k, "pine_slate")]
    for s in (-1, 1): out += [b((.09, 1.45+h/2+.18, .09), (s*(w/2+.10), (1.45+h/2+.18)/2, 0), "wood", .010, Y), b((.16, .05, .70), (s*(w/2+.10), .025, 0), "wood", .008), beam((s*(w/2+.10), .05, .30), (s*(w/2+.10), .52, .03), .05, .05, "wood", .004, X), beam((s*(w/2+.10), .05, -.30), (s*(w/2+.10), .52, -.03), .05, .05, "wood", .004, X)]
    y = 1.45-h/2-.065; out += [b((w, .020, .10), (0, y, .060), "wood", .004), b((w, .025, .010), (0, y+.012, .108), "wood", .002)]
    for i in range(5): out.append(cyl((-w*.3+.09*i, y+.018, .07+.01*(i % 2)), (-w*.3+.09*i+.05+.012*(i % 3), y+.018, .072), .006, ("room_paper", "room_paper", "room_accent", "room_paper", "room_safety")[i], sides=7))
    return out+[cushion((.13, .035, .07), (w*.28, y+.028, .065), "room_cloth", .004, .014, 3)]

@prop
def pine_slate_a(): return slate("sun", 2.6, 1.1426, 1.3, 2.6)
@prop
def pine_slate_b(): return slate("wave", 1.559, 1.040, 1.3, 1.56)

@prop
def pine_notice():
    """A cork board, 1.7 m by 1.1 m, that hangs with its back at z = 0: the week, the map, what was lost."""
    out = [b((1.70, 1.10, .020), (0, 0, .010), "room_rail", .002), b((1.66, 1.06, .004), (0, 0, .0215), "rust", 0)]
    for s in (-1, 1): out += [b((1.74, .035, .034), (0, s*.55, .017), "wood", .004), b((.035, 1.13, .034), (s*.855, 0, .017), "wood", .004, Y)]
    pins = []
    for cell, x, y, turn in (("paths", -.40, .16, 0), ("week", .24, .24, -1.5), ("lost", .60, .33, 3), ("hike", .62, -.06, -2), ("log", -.60, -.36, 2), ("talk", -.24, -.36, -3), ("saw", .10, -.32, 1), ("week", .40, -.30, 4)):
        if cell == "week" and y < 0: continue
        q = sheet(cell, (x, y, .0245+.0006*len(pins))); out.append(q); pins.append((x, y, cell))
    H = {"paths": .29, "week": .19, "lost": .136, "hike": .163, "log": .131, "talk": .131, "saw": .131}
    for x, y, c in pins: out.append(cyl((x, y+H[c]-.012, .024), (x, y+H[c]-.012, .036), .0065, "court_red" if len(c) % 2 else "room_safety", sides=8))
    return out

# ---- the instrument shop

@prop
def pine_optic():
    """An optical table three metres long on four air legs: a beam's way through mirrors, lenses and a splitter to a
    detector, under a rail for the curtain."""
    k = "ctrl_black"; out = [b((3.0, .22, 1.2), (0, .79, 0), k, .010), b((2.98, .006, 1.18), (0, .903, 0), "court_steel", 0)]
    for x in (-1.15, 1.15):
        for z in (-.40, .40): out += [cyl((x, .0, z), (x, .56, z), .11, "room_powder", sides=20, bevel=.006), cyl((x, .56, z), (x, .68, z), .075, k, sides=18), cyl((x, 0, z), (x, .03, z), .14, k, sides=20)]
        out.append(b((.06, .08, .60), (x, .30, 0), "room_powder", .004))
    def post(x, z, high, what, turn=0.):
        y = .906; q = [b((.05, .010, .075), (0, .005, .015), k, .002), cyl((0, .008, 0), (0, high*.62, 0), .013, k, sides=10), bar((0, high*.5, 0), (0, high, 0), .0064, "court_steel", 8)]
        if what == "mirror": q += [ring((0, high+.026, 0), Z, .030, .016, .008, k, 18), cyl((0, high+.026, -.004), (0, high+.026, .005), .024, "mirror", sides=18), b((.062, .062, .010), (0, high+.026, -.014), k, .003), cyl((.02, high+.046, -.03), (.02, high+.046, -.018), .006, "brass", sides=8), cyl((-.02, high+.006, -.03), (-.02, high+.006, -.018), .006, "brass", sides=8)]
        if what == "lens": q += [ring((0, high+.026, 0), Z, .034, .014, .007, k, 20), lathe([(0, .004), (.02, .003), (.027, 0), (.02, -.003), (0, -.004)], "room_edge", 18).turn(90, X).move(0, high+.026, 0)]
        if what == "split": q += [b((.045, .008, .045), (0, high+.002, 0), k, .002), b((.032, .032, .032), (0, high+.022, 0), "room_edge", .002)]
        if what == "eye": q += [b((.055, .055, .040), (0, high+.026, -.02), k, .004), cyl((0, high+.026, 0), (0, high+.026, .004), .012, "court_red", sides=12), sweep(bend([(0, high+.026, -.04), (0, high+.02, -.12), (.10, .01, -.20), (.35, .006, -.22)], .05, 4), .004, "room_gasket")]
        if what == "iris": q += [ring((0, high+.026, 0), Z, .030, .008, .024, k, 18)]
        return [p.turn(turn).move(x, y, z) for p in q]
    out += [b((.46, .09, .11), (-1.12, .906+.115, -.34), "room_powder", .006), b((.40, .06, .08), (-1.12, .906+.035, -.34), k, .003), cyl((-.89, 1.021, -.34), (-.86, 1.021, -.34), .014, "court_steel", sides=12), b((.05, .03, .003), (-1.26, 1.03, -.283), "ctrl_warn", 0)]
    out += post(-.62, -.34, .089, "iris", 90)+post(-.34, -.34, .089, "lens", 90)+post(.18, -.34, .089, "split", 45)+post(.96, -.34, .089, "mirror", -45)+post(.96, .26, .089, "mirror", -135)+post(.18, .26, .089, "mirror", 45)+post(-.20, .26, .089, "lens", 90)+post(-.80, .26, .089, "eye", 90)+post(.50, -.34, .089, "lens", 90)
    # Its own beam, seen where dust crosses it.
    for a, z in (((-.86, -.34), (.96, -.34)), ((.96, -.34), (.96, .26)), ((.96, .26), (-.80, .26)), ((.18, -.34), (.18, .26))): out.append(bar((a[0], 1.021, a[1]), (z[0], 1.021, z[1]), .0011, "court_red", 4))
    out += [b((.30, .10, .22), (1.26, .956, .42), "suit_case", .008), b((.11, .055, .003), (1.20, .965, .532), "ctrl_lit", 0)]+[cyl((1.30+.035*j, .965, .53), (1.30+.035*j, .965, .545), .010, k, sides=10) for j in range(3)]
    out += [b((.20, .012, .15), (-1.20, .912, .40), "room_paper", .001), bar((-1.25, .922, .36), (-1.15, .922, .44), .004, "room_safety", 6)]+book(-.94, .906, .46, .21, .28, .03, "room_accent", 8)
    return out, {"reach": .35, "rays": 24}

@prop
def pine_lathe():
    """An instrument maker's lathe on its cabinet: a bed not a metre long, a chuck, a cross slide, a lamp, brass curls."""
    g, s = "room_locker", "court_steel"
    out = [b((1.30, .74, .52), (0, .41, 0), g, .010), b((1.24, .08, .46), (0, .04, 0), "room_dark", .003), b((1.44, .05, .62), (0, .80, .02), "room_dark", .010), b((1.40, .014, .58), (0, .822, .02), s, .002)]
    for x in (-.33, .33): out += [b((.60, .62, .014), (x, .42, .262), g, .003), cyl((x+.22, .62, .268), (x+.22, .62, .285), .014, s, sides=12)]
    out += [b((1.12, .055, .14), (.04, .905, -.02), "room_dark", .004)]+[b((1.12, .018, .022), (.04, .940, z), s, .002) for z in (-.07, .03)]+[b((.14, .06, .16), (x, .855, -.02), "room_dark", .006) for x in (-.44, .52)]
    out += [b((.30, .26, .24), (-.42, 1.05, -.03), g, .018), b((.31, .05, .25), (-.42, 1.20, -.03), g, .016), cyl((-.27, 1.06, -.02), (-.235, 1.06, -.02), .055, s, sides=24), cyl((-.235, 1.06, -.02), (-.165, 1.06, -.02), .062, "room_steel", sides=28, bevel=.004), cyl((-.165, 1.06, -.02), (.12, 1.06, -.02), .016, "brass", sides=16), cyl((-.165, 1.06, -.02), (-.02, 1.06, -.02), .024, "brass", sides=18)]
    for k in range(3): a = TAU*k/3+.4; out.append(b((.030, .030, .018), (-.155, 1.06+.036*math.cos(a), -.02+.036*math.sin(a)), s, .002).turn(-math.degrees(a), X, (-.155, 1.06+.036*math.cos(a), -.02+.036*math.sin(a))))
    out += [b((.15, .035, .20), (.02, .965, .00), "room_dark", .004), b((.08, .03, .20), (.02, .995, .02), s, .003), b((.055, .045, .055), (.02, 1.028, .02), "room_steel", .003), b((.012, .012, .09), (.02, 1.045, -.005), "room_dark", .001), cyl((.02, .985, .12), (.02, .985, .155), .035, s, sides=18), bar((.045, .985, .15), (.045, .985, .185), .007, "ctrl_black")]
    out += [b((.13, .11, .13), (.44, 1.005, -.02), g, .012), cyl((.30, 1.06, -.02), (.50, 1.06, -.02), .028, s, sides=16), cyl((.26, 1.06, -.02), (.30, 1.06, -.02), .004, "room_steel", end=.018, sides=12), cyl((.50, 1.06, -.02), (.52, 1.06, -.02), .048, s, sides=20), bar((.53, 1.09, -.02), (.57, 1.09, -.02), .008, "ctrl_black"), b((.10, .12, .05), (.24, .885, .115), "room_dark", .006), cyl((.24, .885, .14), (.24, .885, .160), .050, s, sides=20), bar((.275, .885, .155), (.275, .885, .20), .008, "ctrl_black")]
    out += [cyl((-.50+.06*k, 1.06, .092), (-.50+.06*k, 1.06, .108), .016, ("ctrl_black", "room_edge", "court_red")[k], sides=12) for k in range(3)]
    r = random.Random(51)
    for k in range(14): x, z, a = r.uniform(-.10, .25), r.uniform(.06, .24), r.random()*6; out.append(sweep([(x+.010*math.cos(a+t*1.3)+.006*t*math.cos(a), .834+.006*math.sin(t*1.3)+.004, z+.006*t*math.sin(a)) for t in range(7)], .0022, "brass"))
    out += [bar((.62, .82, -.22), (.62, 1.22, -.22), .011, s), sweep(bend([(.62, 1.22, -.22), (.62, 1.46, -.20), (.22, 1.52, -.05)], .10, 5), .009, "ctrl_black"), cyl((.22, 1.53, -.05), (.17, 1.45, -.04), .030, "ctrl_black", end=.060, sides=16), cyl((.171, 1.451, -.04), (.170, 1.449, -.04), .050, "lamp", sides=14)]
    return out, {"reach": .35}

@prop
def pine_drill():
    """A pillar drill, its chuck over a small vice."""
    g, s = "room_locker", "court_steel"; out = [b((.42, .06, .56), (0, .03, .04), "room_dark", .010), cyl((0, .06, -.14), (0, 1.72, -.14), .042, s, sides=20), b((.14, .10, .14), (0, .11, -.14), "room_dark", .012)]
    out += [b((.12, .14, .16), (0, .88, -.12), "room_dark", .012), b((.36, .045, .36), (0, .955, .10), "room_dark", .008), b((.30, .004, .012), (0, .979, .10), s, 0), b((.10, .06, .14), (0, 1.005, .10), g, .006), b((.03, .03, .05), (0, 1.045, .10), "brass", .002), bar((0, 1.0, .17), (0, 1.0, .26), .007, s)]
    out += [loft([oval(1.46, .11, .22, 0, .02, 18, 3.4), oval(1.50, .13, .27, 0, .02, 18, 3.4), oval(1.66, .13, .27, 0, .02, 18, 3.4), oval(1.76, .12, .26, 0, .01, 18, 3.4), oval(1.79, .10, .23, 0, .01, 18, 3.4)], g, smooth=50.), cyl((0, 1.30, .10), (0, 1.47, .10), .030, s, sides=16), cyl((0, 1.24, .10), (0, 1.30, .10), .022, "room_steel", end=.026, sides=14), cyl((0, 1.12, .10), (0, 1.24, .10), .004, "room_steel", sides=8)]
    for k in range(3): a = TAU*k/3+.5; q = Vector((.15, 1.54, .10)); e = q+Vector((.02, .15*math.cos(a), .15*math.sin(a))); out += [bar(q, e, .007, s), cyl(e-Vector((.012, 0, 0)), e+Vector((.012, 0, 0)), .016, "ctrl_black", sides=10)]
    return out+[cyl((.12, 1.54, .10), (.165, 1.54, .10), .026, s, sides=14), cyl((-.05, 1.62, .285), (-.05, 1.62, .30), .013, "room_edge", sides=10), cyl((.05, 1.62, .285), (.05, 1.62, .302), .018, "court_red", sides=12)], {"reach": .3}

@prop
def pine_grind():
    """A telescope mirror being ground by hand and by turning: 1.2 m of glass on its table, the tool that rides over it on
    an arm, a trough for the slurry, pails and a sponge."""
    s = "court_steel"; out = [lathe([(0, 0), (.52, 0), (.54, .02), (.46, .06), (.40, .52), (0, .52)], "room_locker", 36), lathe([(.70, .50), (.86, .50), (.90, .54), (.90, .74), (.88, .74), (.88, .56), (.70, .55)], "room_zinc", 40), lathe([(0, .56), (.66, .56), (.68, .58), (.68, .64), (0, .64)], "room_dark", 40)]
    for k in range(9): a = TAU*k/9; out.append(b((.05, .06, .05), (.62*math.cos(a), .67, .62*math.sin(a)), "room_dark", .004).turn(0))
    out += [lathe([(0, .70), (.597, .70), (.603, .706), (.603, .812), (.597, .820), (.45, .812), (.25, .803), (0, .800)], "pine_blank", 56)]
    # A film of grit in water, thin in the middle.
    out += [lathe([(0, .8015), (.24, .8045), (.40, .8110)], "pine_slurry", 28).move(.10, 0, .08)]
    out += [lathe([(0, .822), (.24, .826), (.25, .832), (.25, .870), (.22, .882), (.05, .884), (.05, .94), (0, .94)], "wood", 30).move(.22, 0, .14)]
    out += [cyl((-1.02, 0, -.20), (-1.02, 1.30, -.20), .07, "room_locker", sides=20), cyl((-1.02, 0, -.20), (-1.02, .04, -.20), .20, "room_dark", sides=24), beam((-1.02, 1.22, -.20), (.26, 1.06, .15), .07, .09, "room_locker", .008), cyl((-1.02, 1.28, -.20), (-1.02, 1.36, -.20), .10, s, sides=20), bar((.22, .93, .14), (.22, 1.12, .14), .016, s, 10), sweep(bend([(.22, 1.08, .14), (.42, 1.08, .20), (.60, 1.0, .30)], .05, 3), .012, "wood")]
    out += [lathe([(0, 0), (.13, 0), (.155, .27), (.147, .27), (.124, .012), (0, .012)], "room_zinc", 20).move(1.16, 0, .28), lathe([(0, .20), (.140, .20)], "pine_slurry", 20).move(1.16, 0, .28), cushion((.15, .06, .10), (1.13, .235, .27), "room_accent_cloth", .006, .025, 3), lathe([(0, 0), (.10, 0), (.115, .22), (.108, .22), (.094, .012), (0, .012)], "suit_shell", 18).move(1.02, 0, -.10)]
    return out, {"reach": .4}

@prop
def pine_solder():
    """An electronics bench two metres long: an oscilloscope, a power supply, an iron in its coil, a lens with a lamp,
    a board half built, reels and boxes over it."""
    k = "ctrl_black"; out = [refine(b((2.0, .032, .78), (0, .744, 0), "wood", .005), .5), b((1.10, .004, .50), (.05, .762, .10), "room_locker", 0)]
    for x in (-.95, .95):
        for z in (-.34, .34): out.append(b((.045, .73, .045), (x, .365, z), "court_frame", .003, Y))
        out.append(b((.045, .84, .04), (x, 1.18, -.36), "court_frame", .003, Y))
    out += [b((1.9, .04, .03), (0, .68, .32), "court_frame", .002), b((1.9, .04, .03), (0, .20, -.34), "court_frame", .002), b((1.94, .022, .30), (0, 1.18, -.24), "wood", .004), b((1.94, .022, .24), (0, 1.58, -.27), "wood", .004), b((1.90, .05, .03), (0, .82, -.37), "room_powder", .003)]+[b((.06, .034, .004), (-.8+.32*j, .82, -.353), "suit_shell", .002) for j in range(6)]
    # The oscilloscope: its trace is a line of light, the grid behind it dark.
    x = -.62; out += [b((.36, .19, .15), (x, 1.292, -.20), "suit_case", .010), b((.20, .13, .004), (x-.06, 1.300, -.124), k, .001), b((.18, .11, .002), (x-.06, 1.300, -.1212), "ctrl_black", 0), sweep([(x-.145+.0085*j, 1.300+.032*math.sin(j*.75)*math.exp(-j*.05), -.1195) for j in range(21)], .0016, "court_letterlit")]
    for i in range(2):
        for j in range(3): out.append(cyl((x+.085+.045*i, 1.345-.045*j, -.126), (x+.085+.045*i, 1.345-.045*j, -.112), .012, k, sides=10))
    out += [cyl((x-.12+.05*j, 1.216, -.126), (x-.12+.05*j, 1.216, -.108), .007, "brass", sides=8) for j in range(3)]
    out += [b((.24, .15, .20), (-.18, 1.268, -.24), "room_powder", .006), b((.09, .035, .003), (-.22, 1.30, -.139), "ctrl_warn", 0), b((.09, .035, .003), (-.12, 1.30, -.139), "ctrl_lit", 0)]+[cyl((-.24+.045*j, 1.225, -.141), (-.24+.045*j, 1.225, -.125), .009, ("court_red", k, "room_safety")[j], sides=8) for j in range(3)]
    # The iron in its stand, the lens, the board in its clamp.
    out += [b((.12, .08, .15), (.62, .802, -.02), "room_locker", .008), b((.05, .022, .003), (.62, .815, .056), "ctrl_warn", 0), sweep([(.80+.022*math.cos(j*2.1), .775+.009*j, .08+.022*math.sin(j*2.1)-.008*j) for j in range(13)], .0026, "court_steel"), cyl((.80, .84, .02), (.80, .93, -.05), .012, "room_accent", sides=10), sweep(bend([(.80, .93, -.05), (.80, 1.0, -.10), (.70, .80, -.12), (.62, .79, -.09)], .05, 4), .004, "room_gasket")]
    out += [b((.22, .016, .16), (.12, .772, .12), "metal", .004)]+[bar((.12+s_*.09, .78, .12), (.12+s_*.09, .86, .12), .006, "court_steel") for s_ in (-1, 1)]+[b((.17, .003, .12), (.12, .862, .12), "room_leaf", 0).turn(12, X, (.12, .862, .12))]+[b((.018, .010, .012), (.07+.026*j, .870-.003*(j % 2), .10+.03*(j % 2)), k, 0) for j in range(5)]
    out += [cyl((.42, .76, -.26), (.42, .79, -.26), .035, "metal", sides=14), sweep(bend([(.42, .78, -.26), (.42, 1.12, -.24), (.20, 1.10, .06)], .06, 4), .008, "court_steel"), ring((.14, 1.09, .12), (0, 1, .15), .092, .030, .014, "room_powder", 14), lathe([(0, .004), (.080, .004)], "room_edge", 12).move(.14, 1.09, .12), ring((.14, 1.078, .12), (0, 1, .15), .088, .005, .018, "lamp", 26)]
    out += [lathe([(.012, 0), (.045, 0), (.045, .004), (.020, .006), (.020, .034), (.045, .036), (.045, .040), (.012, .040), (.012, 0)], m, 9).turn(90, X).move(.30+.075*j, 1.236, -.24) for j, m in enumerate(("brass", "room_accent", "room_locker", "court_steel", "room_safety", "court_red"))]
    for j in range(7): out += [b((.20, .12, .17), (-.84+.28*j, 1.652, -.27), ("suit_case", "room_case", "room_paper")[j % 3], .005), b((.08, .035, .002), (-.84+.28*j, 1.655, -.184), "room_paper", 0)]
    return out+mug(-.80, .76, .18, "suit_shell", .6)+[b((.22, .006, .30), (-.46, .764, .12), "room_paper", .001), bar((-.52, .772, .06), (-.42, .772, .18), .004, "room_dark", 6)], {"reach": .35}

@prop
def pine_bins():
    """Shelves of small parts in open bins, 1.8 m wide and two high, labelled, some nearly empty."""
    out = []; r = random.Random(61)
    for x in (-.90, .90):
        for z in (-.18, .18): out.append(b((.04, 2.0, .04), (x, 1.0, z), "shed_steel", .003, Y))
    for k in range(9):
        y = .12+.215*k; out.append(b((1.78, .018, .40), (0, y, 0), "room_powder", .002)); n = (6, 6, 4)[k % 3]; w = 1.74/n
        if k == 8: break
        for i in range(n):
            x = -.87+w*(i+.5); m = ("room_accent", "room_locker", "room_case", "room_safety")[(k+(i//2)) % 4]; h = .13
            out += [b((w-.012, .006, .33), (x, y+.013, .02), m, 0), b((.006, h, .33), (x-w/2+.009, y+.010+h/2, .02), m, 0), b((.006, h, .33), (x+w/2-.009, y+.010+h/2, .02), m, 0), b((w-.012, h*.55, .006), (x, y+.010+h*.275, .185), m, 0), b((w*.5, .026, .002), (x, y+.048, .1895), "room_paper", 0)]
            if r.random() < .82: out.append(b((w-.03, .006, .26), (x, y+.03+r.random()*.05, .02), r.choice(("court_steel", "brass", "ctrl_black", "room_paper")), 0))
    return out, {"reach": .22, "rays": 24}

@prop
def pine_vice():
    """A joiner's and fitter's bench, 2.4 m: a beech top gone dark, a vice, and the tools on their board, each in its place."""
    out = [refine(b((2.4, .070, .72), (0, .865, 0), "wood", .008), .6)]+[b((.09, .83, .09), (x, .415, z), "wood", .008, Y) for x in (-1.08, 1.08) for z in (-.27, .27)]+[b((2.1, .10, .04), (0, .30, z), "wood", .005) for z in (-.27, .27)]+[b((2.2, .024, .56), (0, .36, 0), "wood", .004), b((2.2, .14, .03), (0, .76, .29), "wood", .005)]
    out += [b((2.4, .92, .024), (0, 1.40, -.34), "room_case", .003)]
    v = -.78; out += [b((.17, .05, .22), (v, .922, .22), "room_locker", .010), b((.11, .10, .20), (v, .985, .22), "room_locker", .014), b((.20, .06, .035), (v, 1.055, .315), "room_dark", .004), b((.20, .06, .035), (v, 1.055, .375), "room_dark", .004), b((.12, .09, .10), (v, .995, .42), "room_locker", .012), cyl((v, .985, .46), (v, .985, .52), .016, "court_steel", sides=10), bar((v-.11, .985, .51), (v+.11, .985, .51), .008, "court_steel")]
    for j in range(7): x = -1.05+.10*j; h = .16+.022*j; out += [b((.022, h, .008), (x, 1.72-h/2, -.318), "court_steel", .002, Y), ring((x, 1.72, -.318), Z, .020, .009, .009, "court_steel", 12)]
    for j in range(5): x = -.98+.12*j; out += [cyl((x, 1.34, -.312), (x, 1.24, -.312), .015, ("room_accent", "room_safety")[j % 2], sides=10), bar((x, 1.25, -.312), (x, 1.12, -.312), .0045, "court_steel", 6)]
    out += [b((.20, .03, .035), (-.18, 1.70, -.305), "room_dark", .004), bar((-.18, 1.70, -.305), (-.18, 1.42, -.305), .013, "wood", 8, .015), beam((.02, 1.36, -.310), (.44, 1.48, -.310), .006, .075, "court_steel", 0, Z), b((.12, .10, .024), (.50, 1.50, -.308), "wood", .010)]
    out += [b((.34, .010, .012), (.24, 1.70, -.312), "room_dark", 0), b((.012, .10, .012), (.08, 1.66, -.312), "room_dark", 0), b((.012, .10, .012), (.40, 1.66, -.312), "room_dark", 0), b((.32, .012, .004), (.24, 1.612, -.312), "court_steel", 0)]
    for j in range(6): x = .66+.075*j; out += [cyl((x, 1.70, -.31), (x, 1.62, -.31), .013, "wood", sides=8), b((.010+.003*j, .12, .004), (x, 1.56, -.312), "court_steel", 0)]
    for j in range(4): out.append(ring((.70+.13*j, 1.30, -.318), Z, .045+.004*j, .016, .012, ("pad_hosing", "room_gasket", "room_safety", "room_gasket")[j], 18))
    out += [b((.46, .16, .28), (.70, .98, -.10), "room_case", .012), b((.46, .012, .28), (.70, 1.066, -.10), "room_dark", .003), sweep(bend([(.60, 1.06, -.10), (.60, 1.12, -.10), (.80, 1.12, -.10), (.80, 1.06, -.10)], .02, 3), .008, "court_steel"), b((.34, .05, .10), (.05, .925, .10), "room_solid", .004), b((.12, .03, .08), (.02, .965, .10), "brass", .003)]
    return out+[b((.36, .26, .34), (-.6, .505, 0), "room_rail", .008), b((.44, .20, .36), (.3, .472, 0), "suit_case", .010)], {"reach": .4}

def case(inside):
    """A glass case a metre square on an oak plinth, its label on the slope."""
    out = [b((1.0, .74, 1.0), (0, .40, 0), "wood", .006, Y), b((.94, .06, .94), (0, .03, 0), "room_dark", .003), b((1.04, .035, 1.04), (0, .785, 0), "metal", .005), b((.92, .012, .92), (0, .808, 0), "room_moon", .001)]
    for x, z, w, d in ((0, .49, .98, .008), (0, -.49, .98, .008), (.49, 0, .008, .98), (-.49, 0, .008, .98)): out.append(b((w, .82, d), (x, 1.21, z), "glass", 0))
    out += [b((.024, .82, .024), (x, 1.21, z), "metal", .003, Y) for x in (-.49, .49) for z in (-.49, .49)]+[b((1.02, .04, 1.02), (0, 1.64, 0), "metal", .005), b((.80, .006, .80), (0, 1.617, 0), "lamp", 0)]
    out += [b((.50, .012, .14), (0, .735, .545), "court_letter", .002).turn(35, X, (0, .735, .545))]
    return out+[q.move(0, .814, 0) for q in inside], {"reach": .5}

@prop
def pine_show_a():
    """A seismometer as InSight set down: a copper-coloured dome with a skirt, its feet, its flat cable."""
    out = [lathe([(0, .235), (.06, .232), (.12, .212), (.165, .172), (.185, .12), (.190, .07), (.190, .055), (0, .055)], "room_foil", 28), lathe([(.19, .072), (.215, .066), (.33, .012), (.335, .004), (.325, .004), (.205, .056), (.19, .058)], "room_foil", 30), cyl((0, .23, 0), (0, .262, 0), .018, "court_steel", sides=12), ring((0, .272, 0), X, .022, .010, .006, "court_steel", 14)]
    out += [q for k in range(3) for q in (cyl((.150*math.cos(TAU*k/3), 0, .150*math.sin(TAU*k/3)), (.150*math.cos(TAU*k/3), .06, .150*math.sin(TAU*k/3)), .014, "court_steel", sides=10),)]
    return case(out+[sweep(bend([(.18, .03, -.02), (.30, .02, -.05), (.36, .010, -.20), (.36, .008, -.42)], .06, 5), rounded(.055, .006, .002, 1), "brass")])

@prop
def pine_show_b():
    """A panel of glass corners that sends a laser home, as Apollo 14 left, tilted at the Earth: a quarter of its hundred."""
    out = [b((.46, .035, .46), (0, 0, 0), "room_foil", .004)]
    for i in range(5):
        for j in range(5): out += [lathe([(.030, .010), (.034, .016), (.038, .010), (.038, 0)], "court_steel", 12).move(-.176+.088*i, .018, -.176+.088*j), lathe([(0, .0), (.031, .008)], "mirror", 6).move(-.176+.088*i, .018, -.176+.088*j)]
    out = [q.turn(26, X).move(0, .19, 0) for q in out]
    return case(out+[beam((x, 0, -.20), (x, .26, -.17), .018, .018, "court_steel", 0, X) for x in (-.2, .2)]+[beam((x, 0, .20), (x, .08, .20), .018, .018, "court_steel", 0, X) for x in (-.2, .2)]+[bar((-.2, .01, -.2), (-.2, .01, .2), .007, "court_steel"), bar((.2, .01, -.2), (.2, .01, .2), .007, "court_steel")])

@prop
def pine_show_c():
    """A pair of cameras on their mast head, as a rover looks about with."""
    w, k = "suit_shell", "ctrl_black"; out = [cyl((0, 0, 0), (0, .30, 0), .028, "court_steel", sides=16), cyl((0, 0, 0), (0, .012, 0), .11, k, sides=24), cyl((0, .28, 0), (0, .36, 0), .050, w, sides=20), b((.44, .16, .16), (0, .44, 0), w, .014), b((.45, .012, .17), (0, .526, 0), "room_foil", .002)]
    for x, r in ((-.145, .040), (.145, .040), (-.055, .022), (.055, .022)): out += [cyl((x, .44, .07), (x, .44, .125), r+.008, w, sides=20), ring((x, .44, .126), Z, r+.010, .012, .010, k, 20), cyl((x, .44, .10), (x, .44, .122), r, "suit_visor", sides=18)]
    return case(out+[sweep(bend([(.05, .30, -.03), (.14, .24, -.06), (.10, .03, -.12), (.28, .010, -.20)], .06, 5), .009, "room_gasket")])

# ---- the dish: a 26 m reflector on a wheel-and-track mount, so an azimuth turn and a tilt

@prop
def pine_dish_foot():
    """The ring wall it turns on, 4.6 m across the track, with its rail, its door, a ladder and the cable's way in."""
    out = [lathe([(4.0, 0), (4.9, 0), (4.9, .30), (4.72, .34), (4.72, 2.30), (4.60, 2.42), (4.0, 2.42), (4.0, 0)], "court_wall", 48), lathe([(4.20, 2.42), (4.20, 2.50), (4.24, 2.56), (4.34, 2.56), (4.38, 2.50), (4.38, 2.42)], "room_steel", 64), cyl((0, 0, 0), (0, 2.62, 0), .9, "court_wall", sides=24, bevel=.03), cyl((0, 2.62, 0), (0, 2.82, 0), .7, "shed_steel", sides=24)]
    for k in range(24): a = TAU*k/24; out.append(b((.16, .05, .30), (4.29*math.cos(a), 2.445, 4.29*math.sin(a)), "room_dark", .004).turn(-math.degrees(a), Y, (4.29*math.cos(a), 2.445, 4.29*math.sin(a))))
    out += [b((1.06, 2.04, .06), (0, 1.02, 4.70), "metal", .008), b((1.22, 2.16, .10), (0, 1.08, 4.66), "court_frame", .008), cyl((.38, 1.0, 4.735), (.38, 1.0, 4.775), .02, "court_steel", sides=10), b((.30, .22, .03), (0, 1.55, 4.735), "room_safety", .004)]
    a = math.radians(38); out += [bar((4.86*math.cos(a)+s*.21*math.sin(a), 0, 4.86*math.sin(a)-s*.21*math.cos(a)), (4.86*math.cos(a)+s*.21*math.sin(a), 3.5, 4.86*math.sin(a)-s*.21*math.cos(a)), .022, "room_safety") for s in (-1, 1)]
    out += [bar((4.86*math.cos(a)-.21*math.sin(a), .3+.28*k, 4.86*math.sin(a)+.21*math.cos(a)), (4.86*math.cos(a)+.21*math.sin(a), .3+.28*k, 4.86*math.sin(a)-.21*math.cos(a)), .014, "room_safety", 6) for k in range(9)]
    return out, {"reach": 1.2, "rays": 32}

def girder(a, z, r, mat="pine_white", sides=8): return bar(a, z, r, mat, sides)

@prop
def pine_dish_yoke():
    """What turns: a square frame on four bogies over the rail, two towers to the elevation bearings, a deck with a hand
    rail and the drives. Its origin is the ring's middle at the rail's top and the axle lies along x, 12 m over it."""
    H = 12.; w = "pine_white"; out = []
    c = [(sx*3.03, sz*3.03) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for (x, z), (x1, z1) in zip(c, c[1:]+c[:1]): out.append(beam((x, .62, z), (x1, .62, z1), .34, .52, w, .02))
    for x, z in c:
        t = math.degrees(math.atan2(x, z)); q = [b((1.0, .34, .40), (0, .36, 0), "shed_steel", .02)]+[cyl((s*.30, .20, -.07), (s*.30, .20, .07), .20, "room_steel", sides=24) for s in (-1, 1)]+[b((.30, .30, .44), (0, .52, .42), "works_yellow", .03), cyl((0, .52, .62), (0, .52, .86), .13, "room_locker", sides=16)]
        out += [p.turn(t).move(x, 0, z) for p in q]
    out += [beam((-3.0, .62, 0), (3.0, .62, 0), .30, .46, w, .02), beam((0, .62, -3.0), (0, .62, 3.0), .30, .46, w, .02), cyl((0, .1, 0), (0, .95, 0), .75, "shed_steel", sides=28)]
    for s in (-1, 1):
        top = Vector((s*3.5, H, 0))
        for z in (-3.03, 3.03): out += [girder((s*3.03, .8, z), top+Vector((0, -.5, math.copysign(.35, z))), .20, w, 12)]
        for y in (3.6, 6.4, 9.0):
            k = (y-.8)/(H-.5-.8); x = s*(3.03+.47*k); z = 3.03+(.35-3.03)*k; out.append(girder((x, y, -z), (x, y, z), .10))
            k2 = min(1., (y+2.6-.8)/(H-.5-.8)); z2 = 3.03+(.35-3.03)*k2
            if y < 9: out.append(girder((x, y, -z), (s*(3.03+.47*k2), y+2.6, z2), .075))
        out.append(girder((s*3.03, .85, -3.03), (s*3.12, 3.6, 2.42), .085))
        out += [b((.80, 1.1, 1.2), (s*3.55, H-.05, 0), w, .05), cyl((s*3.0, H, 0), (s*4.12, H, 0), .42, "shed_steel", sides=28, bevel=.02), cyl((s*4.10, H, 0), (s*4.20, H, 0), .30, "works_yellow", sides=24)]
    for y in (4.5, 8.2): k = (y-.8)/(H-1.3); x = 3.03+.47*k; z = 3.03+(.35-3.03)*k; out += [girder((-x, y, -z), (x, y, -z), .11), girder((-x, y, -z), (0, y+(1.8 if y < 5 else -1.8), -z*.9), .07), girder((x, y, -z), (0, y+(1.8 if y < 5 else -1.8), -z*.9), .07)]
    # The deck where the receiver's cabinets stand, and the stair that goes up to it with the mount.
    out += [b((6.6, .05, 2.2), (0, .92, -1.9), "court_grating", .004), b((6.6, .05, 1.2), (0, .92, 2.3), "court_grating", .004), b((1.5, 1.9, .8), (-1.5, 1.90, -2.3), "pine_white", .03), b((1.1, 1.5, .8), (.4, 1.70, -2.3), "room_powder", .03)]
    for z in (-3.0, 2.9):
        for y in (1.45, 1.98): out.append(bar((-3.2, y, z), (3.2, y, z), .022, "room_safety"))
        out += [bar((-3.2+1.28*k, .94, z), (-3.2+1.28*k, 1.98, z), .022, "room_safety") for k in range(6)]
    # The drive that tilts it, a screw jack from the frame, and the ladder up one tower.
    x = 3.03; out += [bar((x-.9+s*.20, .95, -3.1), (x-.55+s*.20, H-1.6, -.70), .022, "room_safety") for s in (-1, 1)]
    out += [bar((x-.9+.35*k/34-.20, .95+(H-2.55)*k/34, -3.1+2.4*k/34), (x-.9+.35*k/34+.20, .95+(H-2.55)*k/34, -3.1+2.4*k/34), .013, "room_safety", 6) for k in range(1, 34)]
    return out, {"reach": 2., "rays": 20, "floor": False}

@prop
def pine_dish_bowl():
    """What tilts: the bowl of panels, 26 m across, looking along +z, its ribs and rings, the box they stand on, the
    counterweights and the feed on four legs. Its origin is the axle, along x."""
    D0 = 1.9; f = 10.4; w = "pine_white"; out = []
    z = lambda q: D0+q*q/(4*f)
    # The bowl's face in four rings of panels, each a hair apart in tone.
    rings = [1.0, 4.2, 7.3, 10.3, 13.0]; N = [12, 24, 36, 48]
    for (a, c), n in zip(zip(rings, rings[1:]), N):
        for i in range(n):
            t0, t1 = TAU*i/n+.0015*6/a, TAU*(i+1)/n-.0015*6/a; bm = bmesh.new(); rows = []
            for q in (a+.012, (a+c)/2, c-.012): rows.append([bm.verts.new((q*math.cos(t), q*math.sin(t), z(q))) for t in (t0, (t0+t1)/2, t1)] if n == 12 else [bm.verts.new((q*math.cos(t), q*math.sin(t), z(q))) for t in (t0, t1)])
            for lo, hi in zip(rows, rows[1:]):
                for j in range(len(lo)-1): bm.faces.new((lo[j], hi[j], hi[j+1], lo[j+1]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if sum(g.normal.z for g in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
            out.append(Part(bm, "pine_panel", X, 70.))
    # Its back, one skin darker, and the rim.
    back = lathe([(1.0, 0), (4.2, z(4.2)-z(1)), (7.3, z(7.3)-z(1)), (10.3, z(10.3)-z(1)), (13.0, z(13)-z(1))], "shed_steel", 48); bmesh.ops.recalc_face_normals(back.bm, faces=back.bm.faces)
    if sum(g.normal.y for g in back.bm.faces) > 0: bmesh.ops.reverse_faces(back.bm, faces=back.bm.faces)
    back.turn(90, X).move(0, 0, z(1)-.05); back.mat = "pine_back"; back.smooth = 70.; out.append(back)
    out.append(_sweep([(13.02*math.cos(TAU*k/64), 13.02*math.sin(TAU*k/64), z(13)-.06) for k in range(64)], [(-.07, -.11), (.07, -.11), (.07, .11), (-.07, .11)], w, closed=True))
    # Sixteen ribs, deep at the hub and nothing at the rim, tied by three rings.
    deep = lambda q: 2.5*(1-(q/13.1)**1.5)+.12
    for i in range(16):
        t = TAU*(i+.5)/16; p = lambda q, d: (q*math.cos(t), q*math.sin(t), z(q)-.10-d)
        out += [bar(p(2.0, deep(2.0)), p(7.3, deep(7.3)), .075, w, 6), bar(p(7.3, deep(7.3)), p(12.8, .12), .060, w, 6), bar(p(2.0, .06), p(7.3, .06), .05, w, 5), bar(p(7.3, .06), p(12.8, .06), .05, w, 5)]
        for q, d in ((2.0, 0), (4.2, 1), (5.7, 0), (7.3, 1), (8.8, 0), (10.3, 1)):
            q1 = {2.0: 4.2, 4.2: 5.7, 5.7: 7.3, 7.3: 8.8, 8.8: 10.3, 10.3: 11.8}[q]; out.append(bar(p(q, deep(q) if d == 0 else .06), p(q1, .06 if d == 0 else deep(q1)), .036, w, 5))
    for q in (4.2, 7.3, 10.3): out.append(_sweep([(q*math.cos(TAU*(k+.5)/16), q*math.sin(TAU*(k+.5)/16), z(q)-.10-deep(q)) for k in range(16)], hexed(.05, 5), w, closed=True))
    # The hub, the box behind it with the gear sector, and the weights that balance it all over the axle.
    out += [cyl((0, 0, -.6), (0, 0, z(1)-.02), 2.1, w, sides=32, bevel=.05), b((5.4, 1.5, 1.3), (0, 0, 0), w, .06), cyl((-2.9, 0, 0), (2.9, 0, 0), .34, "shed_steel", sides=20)]
    for s in (-1, 1): out += [beam((s*1.9, 0, -.2), (s*1.9, -.4, -4.0), .36, .60, w, .02, X), b((1.5, 2.4, 1.1), (s*1.9, -.5, -4.3), "works_yellow", .06), b((1.52, .10, 1.12), (s*1.9, -.5, -4.3), "room_dark", 0)]
    # The feed: a cone from the hub, a small mirror facing it, and four legs that hold the mirror.
    out += [cyl((0, 0, z(1)-.1), (0, 0, 4.4), .95, "pine_panel", end=.55, sides=24), cyl((0, 0, 4.4), (0, 0, 5.0), .42, "room_zinc", end=.30, sides=20), cyl((0, 0, 5.0), (0, 0, 5.04), .28, "ctrl_black", sides=20)]
    m = lathe([(0, 0), (.5, .05), (1.0, .20), (1.35, .38), (1.38, .46), (.6, .60), (0, .62)], w, 32).turn(90, X); out += [m.move(0, 0, 10.9), cyl((0, 0, 11.5), (0, 0, 12.0), .55, "room_powder", sides=20)]
    for k in range(4): t = TAU*(k+.5)/4; a = Vector((7.3*math.cos(t), 7.3*math.sin(t), z(7.3))); e = Vector((1.1*math.cos(t), 1.1*math.sin(t), 11.5)); out += [bar(a, e, .10, w, 8), bar(a.lerp(e, .12)+Vector((.22*math.sin(t), -.22*math.cos(t), 0)), e+Vector((.10*math.sin(t), -.10*math.cos(t), .1)), .05, w, 6)]
    return out, {"reach": 1.6, "rays": 16, "floor": False}

# ---- the summit

@prop
def pine_mount():
    """What turns with the big telescope: a turntable, two arms, bearings at their tops. Its origin is the pier's top and
    the axle lies along x, 2.6 m over it."""
    s, w = "shed_steel", "pine_white"; out = [cyl((0, 0, 0), (0, .16, 0), 1.75, s, sides=48, bevel=.02), cyl((0, .16, 0), (0, .52, 0), 1.62, w, sides=48, bevel=.03), lathe([(1.50, .52), (1.62, .52), (1.62, .56), (1.50, .56), (1.50, .52)], "room_safety", 48)]
    for k in (-1, 1):
        prof = [(-.95, .50), (.95, .50), (.62, 1.5), (.46, 2.5), (.46, 2.78), (.28, 3.02), (-.28, 3.02), (-.46, 2.78), (-.46, 2.5), (-.62, 1.5)]
        out += [slab([(z, y) for z, y in prof], .42, w, bevel=.03, segments=2, plane="zy").move(x=k*1.62), slab([(z*.6, .9+(y-.9)*.62) for z, y in prof if y > .4], .43, "room_powder", bevel=.01, segments=1, plane="zy").move(x=k*1.62), cyl((k*1.36, 2.6, 0), (k*1.95, 2.6, 0), .30, s, sides=28), cyl((k*1.95, 2.6, 0), (k*2.0, 2.6, 0), .22, "works_yellow", sides=24)]
        out += screws([(k*1.835, 2.6+.24*math.sin(TAU*j/8), .24*math.cos(TAU*j/8)) for j in range(8)], (k, 0, 0), .022, "metal", 6)
    out += [b((.55, .62, .40), (-1.0, .84, -.95), "room_powder", .02), b((.30, .10, .01), (-1.0, .98, -1.155), "ctrl_lit", 0), sweep(bend([(-1.62, 2.2, .50), (-1.62, 1.6, .80), (-1.4, .7, .92), (-1.2, .55, .70)], .2, 5), .035, "room_gasket")]
    return out, {"reach": .8, "floor": False}

@prop
def pine_tube():
    """The telescope itself, looking along +z: a 2 m mirror in its cell under petals, an open frame, the ring that holds
    the second mirror on thin vanes, the instrument at the back and a finder along its side. Its origin is the axle."""
    w, k, s = "pine_white", "ctrl_black", "shed_steel"; out = []
    out += [loft([[(1.02*x, 1.02*y, z) for x, y in rounded(2., 2., .45, 4)] for z in (-.55, .55)], w, caps=False, smooth=40.), loft([[(.96*x, .96*y, z) for x, y in rounded(2., 2., .45, 4)][::-1] for z in (-.55, .55)], k, caps=False, smooth=40.)]
    for z in (-.55, .55): out.append(_sweep([(1.0*x, 1.0*y, z) for x, y in rounded(2., 2., .45, 4)], [(-.05, -.05), (.05, -.05), (.05, .05), (-.05, .05)], w, closed=True))
    out += [cyl((x*1.0, 0, 0), (x*1.40, 0, 0), .26, s, sides=24) for x in (-1, 1)]
    # The mirror in its cell.
    z0 = -1.85; out += [cyl((0, 0, z0-.42), (0, 0, z0+.02), 1.16, w, sides=48, bevel=.03), ring((0, 0, z0+.10), Z, 1.14, .24, .10, s, 48)]
    m = lathe([(.20, .05), (.55, .068), (1.0, .125), (1.0, .02), (.20, .02), (.20, .05)], "mirror", 56).turn(90, X).move(0, 0, z0+.02); m.smooth = 60.; out.append(m)
    for i in range(12):
        t = TAU*(i+.5)/12; p = slab([(-.27, 0), (.27, 0), (.16, .56), (-.16, .56)], .02, "room_steel", .002, 1, "xy"); p.turn(72, X).move(0, 0, 0); p.turn(-90, Z).move(1.05, 0, z0+.24).turn(math.degrees(t), Z); out.append(p)
    q = [(1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0), (1.0, -1.0)]
    for i in range(4):
        a, c = q[i], q[(i+1) % 4]; md = ((a[0]+c[0])/2, (a[1]+c[1])/2); n = math.hypot(*md); mb = (md[0]/n*1.10, md[1]/n*1.10)
        for e in (a, c): out += [bar((e[0]*.93, e[1]*.93, -.55), (mb[0], mb[1], z0+.12), .045, w, 10), bar((e[0]*.93, e[1]*.93, .55), (mb[0]*.98, mb[1]*.98, 3.3), .045, w, 10)]
    out += [ring((0, 0, 3.32), Z, 1.16, .26, .07, w, 48), ring((0, 0, 3.45), Z, 1.18, .03, .10, s, 48)]
    for i in range(4): t = TAU*i/4; out.append(b((.84, .012, .16), (.68, 0, 3.32), k, 0, X).turn(math.degrees(t), Z))
    out += [cyl((0, 0, 3.16), (0, 0, 3.62), .27, w, sides=28, bevel=.02), lathe([(0, .0), (.24, .012), (.25, .03), (0, .03)], "mirror", 28).turn(-90, X).move(0, 0, 3.155)]
    # What stands at its focus: a camera and its cryostat, their leads led round.
    out += [cyl((0, 0, z0-.70), (0, 0, z0-.42), .62, s, sides=32, bevel=.02), b((.70, .60, .55), (0, .02, z0-1.0), "room_powder", .03), cyl((.55, -.05, z0-1.05), (.55, -.05, z0-.55), .17, "room_foil", sides=20), b((.16, .05, .01), (.10, .12, z0-1.278), "ctrl_lit", 0).turn(180, Y, (.10, .12, z0-1.278)), sweep(bend([(-.35, .1, z0-1.0), (-.80, .3, z0-.9), (-1.12, .55, z0-.2), (-1.08, .60, -.4)], .2, 5), .035, "room_gasket")]
    out += [cyl((-.72, 1.16, -1.2), (-.72, 1.16, .9), .095, w, sides=20), cyl((-.72, 1.16, .88), (-.72, 1.16, .94), .12, k, sides=20), cyl((-.72, 1.16, -1.38), (-.72, 1.16, -1.2), .05, k, sides=14)]+[ring((-.72, 1.16, z), Z, .13, .05, .035, s, 18) for z in (-.8, .5)]+[b((.05, .20, .05), (-.72, 1.02, z), s, .004) for z in (-.8, .5)]
    return out, {"reach": .7, "floor": False}

@prop
def pine_watch():
    """The observer's chair: a saddle seat that slides up a ladder on a wheeled foot, a blanket over its back."""
    out = [b((.66, .05, .08), (0, .06, z), "wood", .006) for z in (-.62, .34)]+[b((.06, .06, 1.02), (x, .10, -.14), "wood", .006) for x in (-.29, .29)]
    for x in (-.24, .24): out += [beam((x, .10, .30), (x, 1.72, -.42), .05, .07, "wood", .005, X), beam((x, .10, -.58), (x, 1.40, -.30), .04, .05, "wood", .004, X), cyl((x*1.45, .035, -.64), (x*1.62, .035, -.64), .035, "court_rubber", sides=14), cyl((x*1.45, .035, .36), (x*1.62, .035, .36), .035, "court_rubber", sides=14)]
    for k in range(7): t = (k+1)/8; out.append(bar((-.24, .10+1.62*t, .30-.72*t), (.24, .10+1.62*t, .30-.72*t), .016, "wood", 8))
    out += [cushion((.42, .07, .30), (0, .80, .12), "room_accent_cloth", .010, .03, 4), b((.44, .03, .30), (0, .755, .12), "wood", .006), beam((-.18, .74, .24), (-.18, .56, .09), .03, .03, "metal", 0, X), beam((.18, .74, .24), (.18, .56, .09), .03, .03, "metal", 0, X), b((.52, .03, .22), (0, .38, .30), "wood", .005)]
    return out+[cushion((.50, .32, .035), (0, 1.30, -.20), "cloth", .004, .014, 4).turn(-24, X, (0, 1.30, -.20))], {"reach": .35}

@prop
def pine_stove():
    """The refuge's stove on its hearth: a cast box with a fire behind glass, a kettle on top, a flue to the roof."""
    k = "room_dark"; out = [b((1.70, .08, 1.20), (0, .04, .05), "green_granite", .012), b((.86, .60, .56), (0, .58, 0), k, .018), b((.94, .045, .64), (0, .90, 0), k, .012), b((.94, .04, .64), (0, .265, 0), k, .012)]
    for x in (-.36, .36):
        for z in (-.22, .22): out.append(sweep([(x, .28, z), (x*1.10, .18, z*1.12), (x*1.12, .08, z*1.16)], hexed(.026, 8), k))
    out += [b((.62, .42, .030), (0, .60, .286), k, .008), b((.48, .28, .008), (0, .62, .303), "ctrl_warn", 0)]
    for j in range(5): x = -.17+.085*j; h = .10+.07*((j*3) % 4)/3; out.append(loft([[(x+c*.030*(1-t)+.012*math.sin(5*t+j), .49+h*t, .309+s*.004*(1-t)) for c, s in ((-1, 0), (0, 1), (1, 0), (0, -1))] for t in (0, .35, .7, .98)], "lamp", smooth=70.))
    out += [bar((-.18, .505, .311), (.14, .535, .313), .022, "green_bark", 7), bar((-.12, .50, .315), (.20, .492, .315), .020, "green_bark", 7), b((.50, .006, .012), (0, .765, .306), "court_steel", 0), sweep(bend([(.285, .66, .30), (.285, .66, .345), (.285, .54, .345), (.285, .54, .30)], .015, 3), .009, "court_steel")]+[b((.09, .022, .010), (-.12+.12*j, .34, .288), "ctrl_black", .003) for j in range(3)]
    out += [cyl((0, .92, -.12), (0, 3.22, -.12), .080, k, sides=20), ring((0, 2.0, -.12), UP, .088, .03, .010, k, 20), ring((0, .94, -.12), UP, .110, .035, .03, k, 22), ring((0, 3.19, -.12), UP, .17, .02, .09, "metal", 24)]
    out += [q.move(.26, .925, .10) for q in (lathe([(0, 0), (.10, 0), (.115, .02), (.112, .11), (.075, .155), (.035, .165), (0, .180)], "room_zinc", 20), cyl((0, .175, 0), (0, .20, 0), .012, "ctrl_black", sides=8), cyl((-.09, .08, 0), (-.165, .145, 0), .020, "room_zinc", end=.011, sides=10), sweep(bend([(-.07, .14, 0), (-.05, .26, 0), (.05, .26, 0), (.07, .14, 0)], .04, 4), .007, "wood"))]
    out += [lathe([(0, 0), (.16, 0), (.18, .30), (.172, .30), (.152, .012), (0, .012)], "room_zinc", 20).move(-.64, .08, .20)]+[bar((-.64+.06*math.cos(2.2*j), .12, .20+.06*math.sin(2.2*j)), (-.64+.11*math.cos(2.2*j), .52+.03*j, .20+.11*math.sin(2.2*j)), .030, "wood", 7) for j in range(4)]
    return out+[bar((.62, .10, .32), (.60, .72, .20), .008, "metal", 6), bar((.70, .10, .28), (.63, .72, .18), .008, "metal", 6)], {"reach": .4}

@prop
def pine_bar():
    """The refuge's counter, four metres: an urn of soup on its ring, bowls, bread under a cloth, an honesty box, a slate."""
    out = [refine(b((4.0, .05, .72), (0, .955, 0), "wood", .008), .6), b((3.92, .86, .56), (0, .50, -.04), "wood", .004, Y), b((3.86, .08, .50), (0, .04, -.04), "room_dark", .003)]
    for j in range(25): out.append(b((.150, .80, .014), (-1.90+.1585*j, .51, .246), "wood", .003, Y))
    x = -1.35; out += [cyl((x, .98, -.05), (x, 1.03, -.05), .17, "ctrl_black", sides=24), lathe([(0, 0), (.150, 0), (.158, .01), (.158, .30), (.166, .305), (.166, .318), (.14, .345), (.03, .365), (0, .365)], "court_steel", 32).move(x, 1.03, -.05), cyl((x, 1.39, -.05), (x, 1.425, -.05), .022, "wood", sides=12), cyl((x+.09, 1.36, .05), (x+.20, 1.56, .11), .007, "court_steel", sides=6)]
    out += [q for k in range(5) for q in (lathe([(0, .004), (.045, 0), (.080, .040), (.088, .062), (.083, .062), (.074, .040), (.04, .010), (0, .010)], "suit_shell" if k % 2 else "room_accent", 18).move(-.95, .98+.022*k, .02),)]+[q for k in range(4) for q in (lathe([(0, .004), (.045, 0), (.080, .040), (.088, .062), (.083, .062), (.074, .040), (.04, .010), (0, .010)], "suit_shell", 18).move(-.72, .98+.022*k, -.02),)]
    out += [b((.52, .025, .30), (-.20, .993, .02), "room_oak", .006), cushion((.30, .12, .15), (-.24, 1.063, .02), "room_rail", .02, .05, 4), cushion((.13, .06, .13), (.0, 1.035, .06), "room_safety", .004, .02, 3)]
    out += [b((.16, .14, .12), (.42, 1.05, .10), "wood", .006), b((.06, .005, .010), (.42, 1.121, .10), "ctrl_black", 0), cyl((.92, .98, -.08), (.92, 1.0, -.08), .12, "ctrl_black", sides=20), lathe([(0, 0), (.10, 0), (.10, .24), (.075, .28), (.02, .29), (0, .30)], "court_steel", 24).move(.92, 1.0, -.08), cyl((.92, 1.06, .02), (.92, 1.06, .07), .012, "ctrl_black", sides=8)]
    r = random.Random(3)
    for k in range(8): out += mug(1.20+.11*(k % 4)+r.uniform(-.01, .01), .98, -.10+.12*(k//4), r.choice(("suit_shell", "room_locker", "room_accent", "room_case")), r.random()*TAU)
    out += [b((.46, .34, .030), (1.72, 1.16, .02), "wood", .004).turn(-14, X, (1.72, .99, .02))]
    return out+[sheet("soup", (1.72, 1.151, .0), 1., "pine_card", up=(0, math.cos(math.radians(14)), -math.sin(math.radians(14))))], {"reach": .4}

@prop
def pine_screen():
    """A louvred box for the thermometers, on legs, its door to the north, as weather stations have had for a century."""
    w = "pine_white"; out = []
    for x in (-.30, .30):
        for z in (-.22, .22): out.append(b((.05, 1.22, .05), (x, .61, z), w, .004, Y))
    out += [b((.70, .03, .54), (0, 1.22, 0), w, .004), b((.70, .02, .54), (0, 1.76, 0), w, .004), b((.82, .03, .66), (0, 1.82, 0), w, .006).turn(4, X, (0, 1.82, 0))]
    for x in (-.33, .33):
        for z in (-.25, .25): out.append(b((.04, .52, .04), (x, 1.49, z), w, .003, Y))
    for k in range(9):
        y = 1.27+.055*k
        for s in (-1, 1): out += [b((.62, .006, .055), (0, y, s*.25), w, 0).turn(s*38, X, (0, y, s*.25)), b((.055, .006, .46), (s*.33, y, 0), w, 0).turn(-s*38, Z, (s*.33, y, 0))]
    return out+[beam((-.30, .30, -.22), (.30, .30, .22), .03, .04, w), b((.05, .26, .02), (0, 1.48, .02), "wood", 0), bar((0, 1.36, .035), (0, 1.60, .035), .004, "court_red", 6)], {"reach": .25}

@prop
def pine_mast():
    """A guyed lattice mast, 11 m, with cups and a vane at its head, a second pair half way, a rain gauge at its foot."""
    H = 11.; g = "room_zinc"; out = [b((.90, .16, .90), (0, .06, 0), "court_base", .02)]; c = [(.16*math.cos(TAU*k/3+.5), .16*math.sin(TAU*k/3+.5)) for k in range(3)]
    for x, z in c: out.append(bar((x, .12, z), (x, H, z), .020, g, 6))
    n = 30
    for k in range(n):
        y0, y1 = .2+(H-.3)*k/n, .2+(H-.3)*(k+1)/n
        for i in range(3): a, e = c[i], c[(i+1) % 3]; out.append(bar((a[0], y0, a[1]), (e[0], y1, e[1]), .008, g, 4))
    for i in range(3):
        a = TAU*i/3+.5
        for y in (5.2, 10.2): out.append(bar((.16*math.cos(a), y, .16*math.sin(a)), (3.0*math.cos(a), .06, 3.0*math.sin(a)), .005, "court_steel", 4))
        out.append(b((.34, .22, .34), (3.0*math.cos(a), .04, 3.0*math.sin(a)), "court_base", .02))
    def wind(y, x):
        q = [bar((0, y, 0), (x, y, 0), .016, g, 6), bar((-x, y, 0), (0, y, 0), .016, g, 6), bar((x, y, 0), (x, y+.30, 0), .014, "ctrl_black", 8), bar((-x, y, 0), (-x, y+.26, 0), .014, "ctrl_black", 8)]
        for k in range(3): a = TAU*k/3; e = Vector((x+.17*math.cos(a), y+.31, .17*math.sin(a))); q += [bar((x, y+.31, 0), e, .005, "ctrl_black", 5), lathe([(0, .045), (.03, .036), (.045, 0), (.041, 0), (.027, .032), (0, .041)], "ctrl_black", 10).turn(90, X).turn(-math.degrees(a)).move(*e)]
        return q+[bar((-x-.20, y+.27, 0), (-x+.26, y+.27, 0), .007, "ctrl_black", 6), b((.20, .17, .006), (-x-.24, y+.29, 0), "ctrl_black", .001)]
    out += wind(H, .8)+wind(5.6, .7)+[bar((0, H, 0), (0, H+1.2, 0), .008, "brass", 6), b((.36, .46, .20), (0, 1.35, .24), "room_powder", .014), lathe([(.10, 0), (.105, 0), (.105, .42), (.10, .42), (.05, .30), (0, .28)], "room_zinc", 20).move(.9, .0, .5)]
    return out, {"reach": .4, "rays": 16}

@prop
def pine_dial():
    """A round table of slate on a drum of field stone, 1.8 m across: the ways to what can be seen are cut in it."""
    return [lathe([(0, 0), (.74, 0), (.74, .06), (.66, .10), (.62, .80), (.66, .84), (0, .84)], "green_granite", 32), lathe([(0, .84), (.89, .84), (.90, .85), (.90, .905), (.885, .92), (0, .92)], "room_dark", 56), ring((0, .9205, 0), UP, .84, .003, .012, "brass", 56), ring((0, .9205, 0), UP, .30, .003, .008, "brass", 40), cyl((0, .92, 0), (0, .932, 0), .035, "brass", sides=20)]

@prop
def pine_cairn():
    """Stones piled up by whoever came past, 1.5 m high."""
    r = random.Random(71); out = []; y = 0.; k = 0
    while y < 1.42:
        w = .52*(1-y/1.65)**.8; h = r.uniform(.16, .23)*(1.1-.4*y/1.5); n = max(1, round(TAU*w/.44)) if w > .16 else 1
        for i in range(n): a = TAU*(i+.5*(k % 2))/n+r.uniform(-.1, .1); q = w-.10 if n > 1 else 0; out.append(scenery.stone_(80+k*9+i, ((.20 if n > 1 else w)*r.uniform(.9, 1.15), h*.72, .17*r.uniform(.9, 1.2)), 5).turn(-math.degrees(a)).move(q*math.cos(a), y+h*.5, q*math.sin(a)))
        if n > 3: out.append(scenery.stone_(200+k, (w*.8, h*.7, w*.8), 5).move(0, y+h*.4, 0))
        y += h*.92; k += 1
    return out, {"reach": .3, "rays": 32}

# ---- the pines

def write(name, t, out): scenery.write_plant(name, t, out)

def pine(seed, detail):
    """A tall pine: a bare red bole and needles in flat clouds near the top."""
    c = [(0, 10.3, 0, .85, .75), (.85, 9.5, .35, 1.0, .60), (-.80, 9.4, -.45, 1.0, .60), (.10, 9.0, 1.15, 1.0, .55), (.15, 8.9, -1.25, 1.05, .55), (1.75, 8.3, -.45, 1.05, .52), (-1.70, 8.2, .55, 1.10, .52), (-.65, 7.7, -1.75, 1.05, .50),
        (.85, 7.6, 1.75, 1.05, .50), (2.05, 6.9, .85, .95, .45), (-2.05, 6.7, -.65, 1.0, .45), (.70, 6.4, -2.0, .90, .42), (-.95, 6.1, 1.80, .85, .40), (1.45, 5.4, -.75, .70, .34)]
    t = scenery.broadleaf(seed, "pine_bark", "green_needle", (3,), c, .17, 9.8, 4.6, 56 if detail > .9 else 50, .54, .02, detail, core=.05)
    return t

def dwarf(seed, detail):
    """A pine the wind has kept to the ground, all of it leaning one way."""
    t = scenery.shrub(seed, detail, 1.15, .44, (3,)); t.leaf = "green_needle"; return t

PLANTS = {"pine_tree_a": lambda d: pine(61, d), "pine_tree_b": lambda d: pine(67, d), "pine_dwarf": lambda d: dwarf(63, d)}

def slim(path):
    """Normals and shades in fewer bytes than Blender writes them, which is a fifth of the file."""
    raw = path.read_bytes(); n = struct.unpack("<I", raw[12:16])[0]; doc = json.loads(raw[20:20+n]); data = raw[28+n:]; views = doc["bufferViews"]; out = bytearray()
    kinds = {p["attributes"][k]: k for m in doc["meshes"] for p in m["primitives"] for k in ("NORMAL", "COLOR_0")}
    for i, a in enumerate(doc["accessors"]):
        v = views[a["bufferView"]]; part = data[v["byteOffset"]:v["byteOffset"]+v["byteLength"]]; kind = kinds.get(i)
        if kind == "NORMAL" and a["componentType"] == 5126:
            q = np.zeros((a["count"], 4), "<i2"); q[:, :3] = np.round(np.frombuffer(part, "<f4").reshape(-1, 3)*32767); part = q.tobytes(); v["byteStride"] = 8; a.update(componentType=5122, normalized=True); a.pop("min", 0); a.pop("max", 0)
        elif kind == "COLOR_0" and a["componentType"] == 5123: part = np.round(np.frombuffer(part, "<u2")/257.).astype(np.uint8).tobytes(); a.update(componentType=5121, normalized=True)
        out += bytes(-len(out) % 4); v.update(byteOffset=len(out), byteLength=len(part)); out += part
    out += bytes(-len(out) % 4); doc["buffers"][0]["byteLength"] = len(out); head = json.dumps(doc, separators=(",", ":")).encode(); head += b" "*(-len(head) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(head)+len(out))+struct.pack("<I4s", len(head), b"JSON")+head+struct.pack("<I4s", len(out), b"BIN\0")+out)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]
    for name in argv[1:] or [*PLANTS, *PROPS]:
        if name in PLANTS:
            write(name, PLANTS[name](1.), argv[0])
            if name.startswith("pine_tree"): write(name+"_mid", PLANTS[name](.34), argv[0])
            continue
        random.seed(name); made = PROPS[name](); extra = {}
        if isinstance(made, tuple): made, extra = made
        export(name, made, argv[0], **extra); slim(pathlib.Path(argv[0])/f"{name}.glb")

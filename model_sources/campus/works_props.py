"""What stands in the Manufacturing area: the assembly hall's steel, the hardware in the yards, and what people
work, sit and eat at.

A thing that is used from one side faces +z. Steel that nobody comes near is cut from plain bars.
"""
import json, struct, sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from launch_props import *
PROPS.clear()

_box, _b, _lathe, _hexed = box, b, lathe, hexed
def box(size, at=(0, 0, 0), mat="metal", bevel=.004, grain=None):
    """The kit's, with one cut to its edges, and none where it is a bar too thin to show it."""
    if sorted(size)[1] < .07: bevel = 0
    return _box(size, at, mat, bevel=bevel, segments=1, grain=grain)

def b(size, at, mat, bevel=.004, grain=None):
    return _b(size, at, mat, 0 if sorted(size)[1] < .07 else bevel, grain)

def lathe(profile, mat="metal", sides=32, grain=None, sweep_=360.):
    """The kit's, no rounder than its size asks for."""
    r = max(p[0] for p in profile)
    return _lathe(profile, mat, min(sides, 9 if r < .04 else 12 if r < .08 else 16 if r < .16 else 24 if r < .5 else 99), grain, sweep_)

def hexed(r, n=6): return _hexed(r, min(n, 5 if r < .015 else 6 if r < .04 else 8 if r < .12 else 99))

def cyl(a, z, radius, mat="metal", end=None, sides=20, bevel=0.):
    """The kit's, its rims left sharp."""
    a, z = Vector(a), Vector(z); d = z-a; r = radius if end is None else end
    p = lathe([(0, 0), (radius, 0), (r, d.length), (0, d.length)], mat, sides, d.normalized())
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(d.normalized()).to_matrix())
    return p.move(*a)

def beam(a, z, w, mat, h=None):
    """A square bar from a to z, `w` across and `h` the other way, its edges left sharp."""
    a, z = Vector(a), Vector(z); d = z-a
    p = box((w, d.length, h or w), (0, 0, 0), mat, bevel=0, grain=Y)
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(d.normalized()).to_matrix())
    return p.move(*((a+z)/2))

def fence(points, mat, every=2., high=1.1, foot=0., thick=.05, kick=True):
    """A handrail of three bars on posts along a line of (x, z)."""
    out = []
    for (x0, z0), (x1, z1) in zip(points, points[1:]):
        for y in (high, high*.55): out.append(beam((x0, foot+y, z0), (x1, foot+y, z1), thick, mat))
        if kick: out.append(beam((x0, foot+.08, z0), (x1, foot+.08, z1), .02, mat, .16))
        n = max(1, round(math.hypot(x1-x0, z1-z0)/every))
        for i in range(n+1): out.append(beam((x0+(x1-x0)*i/n, foot, z0+(z1-z0)*i/n), (x0+(x1-x0)*i/n, foot+high, z0+(z1-z0)*i/n), thick, mat))
    return out

def hoop(r, thick, wide, mat, at=(0, 0, 0), way=Y, sides=32, through=False):
    """A flat band round an axis: `thick` through, `wide` along it. Its inner side is left out unless one can see `through`."""
    p = lathe([(r-thick, -wide/2), (r, -wide/2), (r, wide/2), (r-thick, wide/2)]+([(r-thick, -wide/2)] if through else []), mat, sides)
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(Vector(way)).to_matrix())
    return p.move(*at)

def lump(size, at, mat, turn=0., puff=.01, round_=.014, cuts=1):
    """Something soft of no exact shape, turned where it lies."""
    return cushion(size, (0, 0, 0), mat, puff=puff, round_=round_, cuts=cuts).turn(turn).move(*at)

# ---- the assembly hall's steel, whose finishes know its light (works_inside.gdshader)

STEEL, RED, PALE = "works_steel", "works_red", "works_pale"

@prop
def works_bay():
    """One bay of the hall's wall, 19.8 m wide and as high as it is: a column at x = 0, girts to the next, three galleries. It stands out along +z."""
    out = [box((.12, 157, 1.5), (0, 78.5, .95), STEEL, 0), box((1.0, 157, .14), (0, 78.5, .27), STEEL, 0), box((1.0, 157, .14), (0, 78.5, 1.65), STEEL, 0)]
    for k in range(1, 22): out.append(box((19.8, .34, .5), (9.9, 7.1*k, .45), STEEL, 0))
    for k in (4.95, 9.9, 14.85): out.append(box((.16, 146, .16), (k, 84, .3), STEEL, 0))
    for k in range(5):
        y = 14.2+28.4*k
        for a, c in ((0, 14.2), (14.2, 0)): out.append(beam((.4, y+a, 1.2), (19.4, y+c, 1.2), .28, STEEL))
    for y in (35.5, 71., 113.6):
        out += [box((19.8, .10, 1.9), (9.9, y, 1.7), STEEL, 0)]+fence([(0, 2.6), (19.8, 2.6)], "works_gold", 2.83, 1.1, y+.05, .07)
        for x in (4.95, 9.9, 14.85): out.append(beam((x, y-1.7, .5), (x, y-.1, 2.5), .14, STEEL))
    return out, {"reach": 4., "rays": 24}

@prop
def works_truss():
    """A length of roof truss, 19.75 m along x and 5 m deep, hanging from y = 0."""
    out = [box((19.75, .5, .5), (9.875, -.25, 0), STEEL, 0), box((19.75, .44, .44), (9.875, -4.9, 0), STEEL, 0)]
    for k in range(4):
        x = 4.94*k
        out += [beam((x, -.4, 0), (x, -4.8, 0), .26, STEEL), beam((x, -.4, 0), (x+4.94, -4.8, 0) if k % 2 else (x, -4.8, 0), .3, STEEL)]
        out.append(beam((x, -4.8 if k % 2 == 0 else -.4, 0), (x+4.94, -.4 if k % 2 == 0 else -4.8, 0), .3, STEEL))
    return out, {"reach": 3., "rays": 24, "floor": False}

def tower(w, high, floors, mat, col, brace, rail, open_=()):
    """A square lattice tower `w` across and `high` tall: columns, floors, crossed braces and rails. Its middle is the origin. `open_` sides have no braces."""
    h = w/2; out = []; step = high/floors
    for x in (-h, h):
        for z in (-h, h): out.append(box((col, high, col), (x, high/2, z), mat, 0))
    for k in range(floors):
        y = step*k
        for s in (-1, 1):
            out += [box((w, col*.8, col*.5), (0, y+step-.2, s*h), mat, 0), box((col*.5, col*.8, w), (s*h, y+step-.2, 0), mat, 0)]
            if ("z", s) not in open_: out += [beam((-h, y, s*h), (h, y+step, s*h), brace, mat), beam((h, y, s*h), (-h, y+step, s*h), brace, mat)]
            if ("x", s) not in open_: out += [beam((s*h, y, -h), (s*h, y+step, h), brace, mat), beam((s*h, y, h), (s*h, y+step, -h), brace, mat)]
        out.append(box((w-.1, .09, w-.1), (0, y+step+.02, 0), "works_mesh", 0))
        out += fence([(-h, -h), (h, -h), (h, h), (-h, h), (-h, -h)], rail, w/4, 1.1, y+step+.06, .06, False)
    return out

@prop
def works_frame():
    """19.5 m of the towers that carry the work platforms, 9 m square, with the stairs people climb them by."""
    out = tower(9., 19.5, 6, STEEL, .62, .20, "works_gold", (("x", 1),))
    for k in range(6):
        y = 3.25*k; s = 1 if k % 2 else -1
        for z in (1.6, 2.6): out.append(beam((-s*2.9, y+.05, z), (s*2.9, y+3.3, z), .07, "works_gold", .28))
        out.append(beam((-s*2.9, y+.10, 2.1), (s*2.9, y+3.35, 2.1), .95, "works_mesh", .07))
        out.append(beam((-s*2.9, y+1.1, 2.6), (s*2.9, y+4.35, 2.6), .06, "works_gold"))
    return out+[box((2.0, .06, .22), (0, 3.25*k-.16, 0), "lamp", 0) for k in (2, 4, 6)], {"reach": 2.5, "rays": 24, "floor": False}

@prop
def works_lut():
    """9 m of the red tower that stands on the platform beside a rocket and goes to the pad with it: 10.7 m square, a lift in its middle, pipes up one side."""
    out = tower(10.7, 9., 2, RED, .62, .26, RED, ())
    out += [box((3.0, 9., 3.0), (0, 4.5, 0), "works_pale", 0)]
    for y in (0., 4.5): out += [box((1.4, 2.3, .06), (0, y+1.25, 1.52), "works_steel", 0), box((.5, .06, .3), (0, y+2.75, 1.7), "lamp", 0)]
    for i, (r, m) in enumerate(((.24, PALE), (.17, PALE), (.17, "works_steel"), (.11, PALE), (.11, "works_gold"))):
        x = -3.7+.62*i; out.append(bar((x, 0, 4.75), (x, 9, 4.75), r, m, 8))
    for y in (2.2, 6.7): out.append(box((3.6, .16, .16), (-2.5, y, 4.95), RED, 0))
    return out, {"reach": 2.5, "rays": 24, "floor": False}

@prop
def works_swing():
    """A swing arm: a truss 10 m long that a rocket's lines and people cross by. It leaves its tower at x = 0 along +x, its walkway at y = 0."""
    out = []; L = 9.6
    for z in (-.75, .75):
        out += [box((L, .16, .16), (L/2, 2.35, z), RED, 0), box((L, .22, .16), (L/2, -.10, z), RED, 0)]
        for k in range(6): out += [box((.11, 2.4, .11), (.05+1.9*k, 1.15, z), RED, 0)]+([beam((.05+1.9*k, 0, z), (1.95+1.9*k, 2.3, z), .09, RED)] if k < 5 else [])
        out.append(beam((-.3, 5.2, z), (5.5, 2.4, z), .10, RED))
    for k in range(6): out.append(box((.11, .11, 1.5), (.05+1.9*k, 2.35, 0), RED, 0))
    out.append(box((L, .06, 1.4), (L/2, .02, 0), "works_mesh", 0))
    for i, z in enumerate((-.45, -.15, .2, .5)): out.append(sweep([(.0, 2.62, z), (6.8, 2.62, z), (8.8, 2.45, z), (9.7, 1.5+.2*i, z), (9.95, 1.0+.3*i, z)], hexed(.09+.03*(i % 2), 7), PALE if i % 2 else "works_steel"))
    out += [box((.35, 2.2, 1.7), (9.7, 1.15, 0), "works_steel", 0), box((.10, 2.5, 1.9), (9.93, 1.15, 0), "works_dark", 0)]
    return out, {"reach": 1.5, "rays": 24, "floor": False}

def half(r, wide, deep, thick):
    """Half a work platform: it reaches to +z from the rocket's axis, which it stands round at `r`. Its floor is y = 0."""
    n = 14; arc = [(r*math.cos(math.pi*i/n), r*math.sin(math.pi*i/n)) for i in range(n+1)]; h = wide/2
    out = [slab([(h, 0), (h, deep), (-h, deep), (-h, 0)]+arc[::-1], .12, "works_mesh", 0, 1).move(y=-.06)]
    # A lip of rubber that closes the last hand's breadth, and the steel ring behind it.
    lip = lambda rr, y0, y1, m: loft([[(rr*x/r, y0, rr*z/r) for x, z in arc]+[((rr+.10)*x/r, y0, (rr+.10)*z/r) for x, z in arc[::-1]], [(rr*x/r, y1, rr*z/r) for x, z in arc]+[((rr+.10)*x/r, y1, (rr+.10)*z/r) for x, z in arc[::-1]]], m, smooth=20.)
    out += [lip(r-.22, -.03, .04, "court_rubber"), lip(r, -1.5, .02, "works_gold")]
    for x in (-h+.2, h-.2): out.append(box((.4, thick, deep), (x, -thick/2-.12, deep/2), STEEL, 0))
    for z in (deep-.2, r+1.2): out.append(box((wide, thick, .4), (0, -thick/2-.12, z), STEEL, 0))
    for s in (-1, 1): out += [box((h-r-.2, thick*.6, .4), (s*(h+r)/2, -thick*.3-.12, .3), STEEL, 0), box((.3, thick*.55, r+1.2), (s*(r+.7), -thick*.28-.12, (r+1.2)/2), STEEL, 0)]
    for k in range(1, 6):
        x = -h+wide*k/6; out.append(box((.18, .7, deep-r-1.2), (x, -.47, (deep+r+1.2)/2), STEEL, 0))
    out += fence([(-r-.3, .12), (-h+.1, .12), (-h+.1, deep-.1), (h-.1, deep-.1), (h-.1, .12), (r+.3, .12)], "works_gold", 2.4, 1.1, 0., .055)
    # Lamps let into its underside, and what the crew keeps up there.
    for x in (-h*.62, h*.62):
        for z in (r*.9, r+4.2): out.append(box((2.6, .06, .20), (x, -.9, z), "lamp", 0))
    out += [box((1.4, .92, .6), (-h*.7, .46, deep-1.2), "suit_dark", .01), box((1.5, .05, .7), (-h*.7, .94, deep-1.2), "court_oak", .008), box((.7, 1.6, .5), (h*.75, .8, deep-.9), "works_blue", .01), box((.9, .6, .6), (h*.45, .3, deep-1.5), "works_gold", .01)]
    return out, {"reach": 1.6, "rays": 24, "floor": False}

@prop
def works_half(): return half(5.55, 27., 21., 3.2)

@prop
def works_half_s(): return half(3.75, 20., 14., 2.4)

@prop
def works_clamp():
    """One of the four arms a rocket stands on and is held down by until it has thrust. The rocket is toward -z, its rim at y = 2.6."""
    out = [loft([[(-1.1, 0, -.6), (1.1, 0, -.6), (1.1, 0, 1.9), (-1.1, 0, 1.9)], [(-.75, 2.3, -.7), (.75, 2.3, -.7), (.75, 2.3, .5), (-.75, 2.3, .5)]], "works_steel", smooth=20.)]
    out += [box((1.5, .30, .9), (0, 2.45, -.45), "works_dark", .02), beam((0, .5, 1.5), (0, 3.2, .2), .42, "works_gold"), box((.7, .5, .9), (0, 3.25, -.25), "works_gold", .03), cyl((-.55, 2.95, .35), (.55, 2.95, .35), .16, "court_steel", sides=12)]
    for s in (-1, 1): out += [cyl((s*.72, .2, 1.2), (s*.72, 1.7, .55), .09, "court_steel", sides=10), box((.3, .3, .3), (s*.72, .15, 1.25), "works_gold", 0)]
    return out, {"reach": .8}

@prop
def works_hook():
    """The crane's hook block and the ring that spreads its pull to a stage's rim, 7 m across: the ring is y = 0, the block 7 m over it."""
    out = [hoop(3.35, .35, .42, "works_gold", sides=36, through=True), box((1.7, 1.3, 1.1), (0, 8.1, 0), "works_gold", .06), box((1.74, .3, 1.14), (0, 8.1, 0), "works_dark", 0), cyl((-.95, 8.35, 0), (.95, 8.35, 0), .55, "works_dark", sides=20)]
    out += [sweep(bend([(0, 7.5, 0), (0, 7.1, 0), (.34, 6.85, 0), (.26, 6.5, 0), (-.12, 6.42, 0), (-.36, 6.7, 0)], .2, 3), hexed(.15, 8), "court_steel")]
    for k in range(4):
        a = math.pi*(k+.5)/2; out += [bar((0, 6.55, 0), (3.18*math.cos(a), .15, 3.18*math.sin(a)), .045, "court_steel", 6), box((.35, .5, .35), (3.18*math.cos(a), .15, 3.18*math.sin(a)), "works_dark", 0)]
    return out, {"floor": False, "reach": 1.}

@prop
def works_ring():
    """What a stage stands on upright, its engine clear of the floor: a ring 7 m across and 3.7 m up on six legs, a walkway round it and a ladder."""
    G = "works_yellow"; out = [hoop(3.45, .45, .34, G, (0, 3.5, 0), sides=40, through=True), hoop(3.45, .34, .30, G, (0, .22, 0), sides=40, through=True), hoop(4.35, .85, .08, "works_mesh", (0, 2.6, 0), sides=40, through=True)]
    for k in range(6):
        a, c = TAU*(k+.5)/6, TAU*(k+1.5)/6; P = lambda t, r, y: (r*math.cos(t), y, r*math.sin(t))
        out += [beam(P(a, 3.28, .2), P(a, 3.28, 3.4), .34, G), beam(P(a, 3.28, .5), P(c, 3.28, 3.2), .13, G), beam(P(a, 3.3, 1.7), P(a, 4.3, 2.56), .12, G), box((.5, .06, .5), (0, 0, 0), "works_dark", .01).turn(-math.degrees(a)).move(*P(a, 3.28, .05))]
    ring_ = [(4.3*math.cos(TAU*k/18), 4.3*math.sin(TAU*k/18)) for k in range(18)]
    out += fence(ring_, G, 9., 1.1, 2.64, .045)
    for s in (-1, 1): out.append(beam((4.0, 0, s*.28), (4.32, 3.7, s*.28), .05, G))
    for k in range(9): out.append(beam((4.03+.028*k, .3+.28*k, -.28), (4.03+.028*k, .3+.28*k, .28), .035, G))
    return out, {"reach": 1.}

# ---- the hardware

@prop
def works_f1():
    """A first-stage engine, 5.6 m from its gimbal to the lip of its nozzle extension, standing on the lip. Its shell
    is a wall of tubes; the turbopump hangs beside the chamber and its exhaust goes round the nozzle in a wrap of duct."""
    N, T, S, I = "works_nozzle", "works_tubes", "works_metal", "works_iron"
    R = lambda y: 1.77-.62*((y-0.)/2.30)**1.25 if y < 2.3 else 1.15-.60*((y-2.3)/1.35)**1.1        # out to the throat at 3.65
    out = []
    # The extension, and the joint where the tubes begin.
    prof = [(R(.0)-.03, .0), (R(0), .0)]+[(R(y), y) for y in (.35, .7, 1.05, 1.4, 1.75)]+[(R(1.75)-.03, 1.75), (R(.9)-.03, .9), (R(.0)-.03, .0)]
    out.append(lathe(prof, N, 34))
    for y in (.05, .52, 1.0, 1.45): out.append(hoop(R(y)+.035, .06, .055, N, (0, y, 0), sides=28))
    out.append(lathe([(R(y)-(.03 if i else .0), y) for i, y in enumerate((1.80, 1.80))]+[(R(y)+.004, y) for y in (1.80, 2.05, 2.3, 2.6, 2.9, 3.2, 3.45, 3.65)]+[(.555, 3.80), (.60, 3.98), (.64, 4.15), (.64, 4.62)]+[(.60, 4.62), (.50, 3.65), (1.10, 2.3), (R(1.80)-.03, 1.80)], T, 34))
    for y, w in ((1.84, .09), (2.62, .05), (2.95, .05), (3.25, .05), (3.50, .06)): out.append(hoop(R(y)+.045, .06, w, S, (0, y, 0), sides=28))
    out += [hoop(.72, .10, .10, S, (0, 4.05, 0), sides=36), hoop(.72, .10, .12, S, (0, 4.50, 0), sides=36)]
    # The wrap: widest where the turbine's exhaust comes in, and thinning as it feeds the nozzle.
    ring_ = [(math.cos(a), math.sin(a)) for a in (TAU*k/32 for k in range(33))]; rows = []
    for i, (c, s) in enumerate(ring_):
        r = .34*(1.-.62*abs(i-16)/16.) if i not in (0, 32) else .13; mid = R(2.12)+r*.86; row = []
        for k in range(9):
            q = TAU*k/9; row.append(((mid+r*math.cos(q))*c*-1, 2.12+r*1.15*math.sin(q), (mid+r*math.cos(q))*s*-1))
        rows.append(row)
    out.append(loft(rows, N, caps=False, smooth=60.))
    # The injector's dome and its two inlets, the gimbal block over it.
    out += [lathe([(.70, 4.62), (.76, 4.66), (.76, 4.80), (.66, 4.84), (.60, 5.00), (.42, 5.14), (.24, 5.18), (0, 5.18)], I, 32), hoop(.80, .06, .07, S, (0, 4.72, 0), sides=28)]
    out += screws([(.785*math.cos(TAU*k/20), 4.80, .785*math.sin(TAU*k/20)) for k in range(20)], (0, 1, 0), .024, S, 5)
    out += [lathe([(0, 5.16), (.30, 5.16), (.30, 5.24), (.20, 5.30), (.20, 5.40), (0, 5.40)], I, 24), box((.42, .16, .42), (0, 5.44, 0), S, .03), cyl((-.30, 5.46, 0), (.30, 5.46, 0), .075, S, sides=14), box((.60, .05, .60), (0, 5.56, 0), I, .01)]
    # The turbopump: oxidizer inlet at its head, two volutes, the turbine at its foot.
    X_, Z_ = 1.22, .0
    out.append(lathe([(0, 5.02), (.27, 5.02), (.29, 4.99), (.29, 4.92), (.24, 4.90), (.22, 4.72), (.40, 4.66), (.44, 4.52), (.40, 4.38), (.24, 4.34), (.24, 4.14), (.42, 4.08), (.46, 3.92), (.42, 3.76), (.26, 3.70), (.25, 3.50), (.46, 3.44), (.48, 3.18), (.40, 3.10), (.28, 2.98), (0, 2.96)], I, 24).move(X_, 0, Z_))
    for y in (4.96, 4.40, 4.10, 3.72, 3.47): out.append(hoop(.31 if y > 4.9 else .37 if y > 3.6 else .50, .06, .05, S, (X_, y, Z_), sides=20))
    for y, r in ((4.52, .15), (3.92, .14)):
        turn = [(X_+(.36+.10*k/14)*math.cos(TAU*k/14), y, (.36+.10*k/14)*math.sin(TAU*k/14)) for k in range(15)]
        out.append(sweep(turn, hexed(r, 9), I, scale=lambda t: .55+.45*t))
    # High-pressure lines from it to the dome and to the jacket, two of each.
    for s in (-1, 1):
        out.append(sweep(bend([(X_-.05, 4.52, s*.42), (X_-.10, 4.52, s*.80), (.62, 4.78, s*.86), (.34, 5.02, s*.58), (.20, 5.05, s*.30)], .22, 3), hexed(.115, 9), I))
        out.append(sweep(bend([(X_-.05, 3.92, s*.42), (X_-.10, 3.92, s*.74), (.80, 4.05, s*.72), (.52, 4.28, s*.56)], .2, 3), hexed(.105, 8), I))
        out += [ring((.62, 4.78, s*.86), (-.6, .55, -.35*s), .16, .06, .05, S, 12), ring((X_-.08, 3.92, s*.62), (0, 0, 1), .15, .06, .05, S, 12)]
        # The two rods that aim it, and the struts they push on.
        out += [cyl((s*.30, 5.36, .62), (s*.62, 3.45, .90), .055, S, sides=12), cyl((s*.42, 4.75, .70), (s*.55, 3.95, .82), .10, "works_yellow", sides=14), box((.20, .16, .16), (s*.63, 3.42, .90), I, .02)]
    # The gas generator, and its duct down into the turbine and out to the wrap through a heat exchanger.
    out += [lathe([(0, 0), (.16, 0), (.19, .04), (.19, .30), (.14, .36), (0, .36)], I, 24).turn(90, Z).move(X_+.82, 3.62, .34), sweep(bend([(X_+.64, 3.62, .34), (X_+.64, 3.30, .34), (X_+.38, 3.28, .20)], .16, 3), hexed(.13, 9), N)]
    out += [lathe([(.30, 2.98), (.40, 2.90), (.42, 2.70), (.42, 2.45), (.36, 2.34), (.30, 2.20)], N, 28).move(X_, 0, 0), hoop(.45, .05, .07, S, (X_, 2.86, 0), sides=28), hoop(.45, .05, .07, S, (X_, 2.48, 0), sides=28), sweep(bend([(X_, 2.34, 0), (X_+.06, 2.12, 0), (X_+.10, 2.06, .1)], .1, 3), hexed(.32, 12), N)]
    # Small lines, clipped along the chamber, and the harness.
    r = random.Random(5)
    for k in range(7):
        a = 1.9+.42*k; m = (S, "works_copper", "works_dark")[k % 3]; rr = lambda y: (R(y) if y < 3.65 else .64)+.075
        out.append(sweep([(rr(y)*math.cos(a+.10*math.sin(y*2+k)), y, rr(y)*math.sin(a+.10*math.sin(y*2+k))) for y in (2.5, 2.9, 3.3, 3.65, 4.0, 4.4, 4.7)], hexed(.022 if k % 3 else .034, 6), m))
    for a in (2.2, 3.4, 4.3): out.append(box((.26, .34, .16), (.86*math.cos(a), 4.28, .86*math.sin(a)), I, .02).turn(-math.degrees(a)+90, Y, (.86*math.cos(a), 4.28, .86*math.sin(a))))
    return out, {"reach": .7, "rays": 32}

@prop
def works_j2():
    """An upper-stage engine, 3.4 m tall and 2 m across its lip, its fuel pump on one side and its oxygen pump on the other, on a stand with castors."""
    N, T, S, I = "works_nozzle", "works_tubes", "works_metal", "works_iron"; b0 = .62
    R = lambda y: 1.02-.72*(y/1.75)**1.7 if y < 1.75 else .30
    out = [lathe([(R(0)-.02, 0), (R(0), 0)]+[(R(y), y) for y in (.2, .45, .7, .95, 1.2, 1.45, 1.65, 1.75)]+[(.27, 1.86), (.33, 2.02), (.33, 2.35), (.28, 2.35), (.24, 1.80), (R(.6)-.03, .6), (R(0)-.02, 0)], T, 38)]
    for y in (.03, .34, .64, .92, 1.18): out.append(hoop(R(y)+.03, .045, .045, S, (0, y, 0), sides=30))
    out += [lathe([(.38, 2.35), (.42, 2.38), (.42, 2.46), (.36, 2.50), (.28, 2.62), (0, 2.66)], I, 26), box((.26, .22, .26), (0, 2.74, 0), S, .03), box((.44, .04, .44), (0, 2.86, 0), I, .01), sweep([(1.0*R(1.0)*1.12*math.cos(TAU*k/28), 1.02, R(1.0)*1.12*math.sin(TAU*k/28)) for k in range(29)], hexed(.10, 8), N)]
    for s, w in ((-1, .20), (1, .25)):
        x = s*.74
        out += [lathe([(0, 2.48), (w*.7, 2.48), (w*.8, 2.40), (w*.6, 2.30), (w, 2.22), (w*1.12, 2.10), (w, 1.98), (w*.7, 1.92), (w*1.05, 1.86), (w*1.05, 1.64), (w*.6, 1.56), (0, 1.55)], I, 24).move(x, 0, 0), hoop(w*1.16, .05, .05, S, (x, 1.88, 0), sides=20),
                sweep(bend([(x, 2.10, w), (x*.8, 2.14, .42), (s*.22, 2.42, .36), (s*.10, 2.52, .20)], .12, 4), hexed(.065, 9), I), sweep(bend([(x, 1.60, 0), (x, 1.30, .06), (s*.60, 1.06, .20)], .12, 4), hexed(.10, 9), N)]
    out += [lathe([(0, -.2), (.06, -.19), (.19, -.09), (.215, 0), (.19, .09), (.06, .19), (0, .2)], "works_foil", 20).move(0, 2.02, -.62), bar((0, 2.0, -.42), (0, 2.1, -.30), .03, S)]
    for k in range(5):
        a = 1.2+.55*k; out.append(sweep([(((R(y) if y < 1.75 else .33)+.05)*math.cos(a), y, ((R(y) if y < 1.75 else .33)+.05)*math.sin(a)) for y in (.95, 1.2, 1.5, 1.75, 2.0, 2.3)], hexed(.018, 5), "works_copper" if k % 2 else S))
    for p in out: p.move(y=b0)
    # The stand: a ring under the lip, three legs, a frame on castors.
    G = "works_yellow"
    out += [hoop(1.09, .16, .10, G, (0, b0-.05, 0), sides=36, through=True)]
    for s in (-1, 1): out += [box((2.4, .12, .12), (0, .22, s*.95), G, .01), box((.12, .12, 1.8), (s*1.1, .22, 0), G, .01)]
    for x in (-.78, .78):
        for z in (-.74, .74): out += [beam((x*1.28, .28, z*1.22), (x, b0-.08, z), .09, G), cyl((x*1.4-.04, .09, z*1.3), (x*1.4+.04, .09, z*1.3), .09, "court_rubber", sides=16), box((.14, .10, .12), (x*1.4, .17, z*1.3), S, .01)]
    return out, {"reach": .5, "rays": 32}

@prop
def works_stand():
    """What a first-stage engine stands on in the yard: a ring of oak blocks on a steel frame, 4.4 m across, .4 m high."""
    G = "works_yellow"; out = [hoop(1.98, .5, .10, G, (0, .28, 0), sides=40, through=True)]
    for s in (-1, 1): out += [box((4.4, .20, .26), (0, .11, s*1.35), G, .012), box((.26, .20, 4.4), (s*1.35, .11, 0), G, .012)]
    for k in range(12):
        a = TAU*k/12; out.append(box((.34, .09, .22), (1.74*math.cos(a), .365, 1.74*math.sin(a)), "court_oak", .008).turn(-math.degrees(a), Y, (1.74*math.cos(a), 0, 1.74*math.sin(a))))
    for x in (-2.05, 2.05):
        for z in (-1.35, 1.35): out.append(ring((x, .24, z), (0, 0, 1), .10, .05, .03, "court_steel", 14))
    return out, {"reach": .5}

def cradle(r, axis, wide):
    """A saddle for a stage on its side: a padded arc under it, webs, feet. The stage lies along z, its middle `axis` up."""
    G = "works_yellow"; out = []; n = 16; lo, hi = math.radians(-148), math.radians(-32)
    arc = [(math.cos(lo+(hi-lo)*i/n), math.sin(lo+(hi-lo)*i/n)) for i in range(n+1)]
    foot = r*.93
    for s in (-1, 1):
        line = [(x*r*1.03, axis+y*r*1.03) for x, y in arc]
        out.append(slab([(-foot, .35), (foot, .35)]+line[::-1], .10, G, .01, 1, "xy").move(z=s*wide*.42))
    rows = [[(x*rr, axis+y*rr, z) for x, y in arc] for rr, z in ((r*1.0, -wide/2), (r*1.0, wide/2), (r*1.045, wide/2), (r*1.045, -wide/2))]
    out.append(loft([[row[i] for row in rows] for i in range(n+1)], G, smooth=30.))
    pad = [[(x*rr, axis+y*rr, z) for x, y in arc] for rr, z in ((r*.996, -wide*.4), (r*.996, wide*.4), (r*1.002, wide*.4), (r*1.002, -wide*.4))]
    out.append(loft([[row[i] for row in pad] for i in range(n+1)], "court_rubber", smooth=30.))
    for k in range(5): x = foot*(-.8+.4*k); out.append(box((.10, max(.3, axis-math.sqrt(max(r*r*1.06-x*x, 0))-.35), wide*.84), (x, .35+max(.3, axis-math.sqrt(max(r*r*1.06-x*x, 0))-.35)/2, 0), G, 0))
    out += [box((foot*2.05, .24, wide*1.1), (0, .28, 0), G, .015)]
    for x in (-foot*.92, -foot*.3, foot*.3, foot*.92):
        for z in (-wide*.4, wide*.4): out += [cyl((x, 0, z), (x, .03, z), .22, "works_dark", sides=16), bar((x, .02, z), (x, .2, z), .08, "court_steel", 10)]
    for s in (-1, 1): out += [box((.34, .9, wide*.8), (s*r*.86, axis-r*.42, 0), G, .015), ring((s*(r*.86+.2), axis-r*.30, 0), (1, 0, 0), .14, .05, .035, "court_steel", 14)]
    return out, {"reach": 1.2}

@prop
def works_cradle(): return cradle(5.03, 5.75, 1.5)

@prop
def works_cradle_s(): return cradle(3.30, 4.05, 1.2)

# ---- out of doors, for whoever passes

@prop
def works_basin():
    """A round pool 12.4 m across in a coping one can sit on, and in it the plinth for a piece of old hardware."""
    out = [lathe([(6.20, 0), (6.20, .36), (6.24, .36), (6.24, .44), (6.22, .46), (5.72, .46), (5.70, .44), (5.70, .10)], "court_kerb", 56)]
    for k in range(28):
        a = TAU*k/28; out.append(box((.012, .104, .56), (0, .412, 5.97), "court_gasket", 0).turn(math.degrees(a)))
    out += [lathe([(5.71, .30), (0, .30)], "works_pool", 40), lathe([(2.75, .10), (2.75, .50), (2.71, .54), (0, .54)], "court_wall", 40)]
    # Lamps under the lip, and four low jets round the plinth.
    for k in range(4):
        a = TAU*(k+.5)/4; out += [cyl((4.2*math.cos(a), .2, 4.2*math.sin(a)), (4.2*math.cos(a), .36, 4.2*math.sin(a)), .05, "court_steel", sides=12)]
    return out, {"reach": .6}

@prop
def works_canopy():
    """Four metres of covered walk along x, 3.4 m wide: posts down its -z side, arms that taper out from them, a folded roof over boards, a gutter behind and a lamp let in along it."""
    out = [bar((.06, 0, -1.42), (.06, 3.02, -1.42), .07, "court_frame", 14), lathe([(0, 0), (.13, 0), (.13, .014), (.085, .022), (.072, .05), (0, .05)], "court_frame", 18).move(.06, 0, -1.42)]
    out.append(slab([(-1.66, 2.96), (1.62, 2.99), (1.62, 2.93), (-1.30, 2.76), (-1.66, 2.80)], .07, "court_frame", .006, 1, "zy").move(x=.06))
    out += [box((4., .022, 3.02), (2., 2.985, .06), "court_soffit", 0, grain=X)]
    # The roof falls a little to the gutter, its sheet turned up over the front edge.
    out.append(slab([(-1.62, 3.03), (1.72, 3.10), (1.72, 3.145), (-1.62, 3.07)], 4., "court_flash", 0, 1, "zy", grain=X).move(x=2.))
    out += [b((4., .16, .035), (2., 3.075, 1.72), "court_flash", .006, X), b((4., .13, .14), (2., 3.02, -1.70), "court_flash", .012, X)]
    for x in (0., 1.333, 2.667): out.append(b((.010, .165, .040), (x+.005, 3.075, 1.722), "court_gasket", 0))
    out += [b((3.7, .030, .07), (2.06, 2.968, .62), "court_frame", .004), b((3.6, .006, .045), (2.06, 2.952, .62), "lamp", 0)]
    return out, {"reach": .7}

@prop
def works_down():
    """The pipe that takes a covered walk's water down its post."""
    return [sweep(bend([(0, 2.96, -.26), (0, 2.80, -.26), (0, 2.62, -.11), (0, .16, -.11), (0, .08, .0)], .06, 3), hexed(.036, 10), "court_flash")]+[b((.10, .03, .05), (0, y, -.075), "court_frame", .003) for y in (.7, 1.8)]


def cloth(rows, mat, smooth=60.):
    """A sheet of cloth through rows of points."""
    bm = bmesh.new(); v = [[bm.verts.new(p) for p in r] for r in rows]
    for lo, hi in zip(v, v[1:]):
        for i in range(len(lo)-1): bm.faces.new((lo[i], lo[i+1], hi[i+1], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, X, smooth)

@prop
def works_table():
    """A table for eating out of doors, 1.9 m, its two benches on the same steel frame."""
    out = [refine(b((1.9, .036, .105), (0, .742, -.33+.11*i), "court_oak", .006, X), .9) for i in range(7)]
    for s in (-1, 1):
        out += [refine(b((1.9, .036, .115), (0, .452, s*(.66+.125*k)), "court_oak", .006, X), .9) for k in (0, 1)]
        out += [sweep(bend([(s*.62, .43, -.84), (s*.62, .03, -.84+.0), (s*.62, .03, .84), (s*.62, .43, .84)], .06, 2), hexed(.024, 6), "court_frame")]
        for z in (-1, 1): out += [beam((s*.62, .03, z*.42), (s*.62, .715, z*.26), .045, "court_frame"), b((.05, .03, .30), (s*.62, .425, z*.72), "court_frame", .004)]
        out.append(b((.05, .03, .74), (s*.62, .712, 0), "court_frame", .004))
    return out, {"reach": .4}

@prop
def works_parasol():
    """A parasol over a table: an oak pole in a cast foot, eight ribs, canvas drawn tight between them. Its rim is 2.18 m up."""
    out = [lathe([(0, 0), (.30, 0), (.31, .02), (.30, .06), (.06, .09), (.05, .28), (0, .28)], "court_cast", 24), bar((0, .1, 0), (0, 2.78, 0), .026, "court_oak", 10), lathe([(.045, 2.12), (.05, 2.20), (.03, 2.24), (0, 2.24)], "court_steel", 12), cyl((0, 2.76, 0), (0, 2.86, 0), .035, "court_oak", end=.012, sides=10)]
    rim = [(1.52*math.cos(TAU*k/8), 2.20, 1.52*math.sin(TAU*k/8)) for k in range(9)]; rows = []
    for t in (0., .35, .7, 1.):
        row = []
        for k in range(8):
            for j in range(4):
                p = Vector(rim[k]).lerp(Vector(rim[k+1]), j/4.); sag = .05*math.sin(math.pi*j/4)*t
                row.append(Vector((0, 2.76, 0)).lerp(p, max(t, .02))+Vector((0, -sag-.03*math.sin(math.pi*t), 0)))
        rows.append(row+[row[0]])
    out.append(cloth(rows, "works_canvas"))
    for k in range(8): out += [bar((0, 2.72, 0), tuple(Vector(rim[k])+Vector((0, -.02, 0))), .010, "court_oak", 5), bar((0, 2.18, 0), tuple(Vector((0, 2.70, 0)).lerp(Vector(rim[k]), .52)), .008, "court_oak", 5)]
    return out, {"reach": .5}

@prop
def works_valance():
    """What hangs from a parasol's rim and moves in the wind; its top is y = 0."""
    rows = []
    for y in (0., -.09, -.18):
        row = []
        for k in range(8):
            a, z = Vector((math.cos(TAU*k/8), 0, math.sin(TAU*k/8)))*1.52, Vector((math.cos(TAU*(k+1)/8), 0, math.sin(TAU*(k+1)/8)))*1.52
            for j in range(3): row.append(a.lerp(z, j/3.)+Vector((0, y, 0)))
        rows.append(row+[row[0]])
    return [cloth(rows, "works_flutter")], {"floor": False}

@prop
def works_tap():
    """A drinking fountain: a steel bowl on a post, a spout over it, a place to fill a bottle lower down, a dish for a dog."""
    S = "court_steel"; out = [b((.30, .92, .22), (0, .46, -.05), S, .02), lathe([(0, .90), (.16, .92), (.20, .98), (.205, 1.0), (.19, 1.0), (.14, .955), (0, .94)], S, 28).move(0, 0, .06)]
    out += [sweep(bend([(-.10, .97, -.06), (-.10, 1.08, -.06), (-.05, 1.10, .02)], .04, 3), hexed(.010, 8), S), cyl((.10, .985, -.05), (.10, 1.02, -.05), .022, S, sides=14), b((.16, .30, .05), (0, .60, .07), "metal", .01), b((.18, .018, .14), (0, .45, .12), S, .004), lathe([(0, .06), (.10, .07), (.13, .12), (.12, .12), (.09, .09), (0, .085)], S, 20).move(0, 0, .20), b((.40, .02, .34), (0, .01, 0), S, .004)]
    return out

@prop
def works_pong():
    """A table-tennis table meant for out of doors, two bats and a ball left on it."""
    out = [b((2.74, .035, 1.525), (0, .7425, 0), "works_blue", .008, X)]
    for z in (-.752, 0, .752): out.append(b((2.74, .002, .02 if z else .005), (0, .7612, z), "suit_shell", 0))
    for x in (-1.36, 1.36): out.append(b((.02, .002, 1.525), (x, .7612, 0), "suit_shell", 0))
    out += [b((.012, .15, 1.72), (0, .836, 0), "court_steel", .003), b((.02, .012, 1.74), (0, .915, 0), "suit_shell", .003)]
    for s in (-1, 1): out += [sweep(bend([(s*.95, .02, -.62), (s*.95, .72, -.52), (s*.95, .72, .52), (s*.95, .02, .62)], .08, 3), hexed(.03, 8), "court_frame"), b((.10, .02, 1.36), (s*.95, .01, 0), "court_frame", .004)]
    for x, z, t, m in ((.62, .36, 30, "court_red"), (.86, .20, -40, "suit_dark")):
        out += [lathe([(0, 0), (.076, 0), (.076, .012), (0, .012)], m, 18).turn(t).move(x, .762, z), b((.10, .02, .028), (.115, .772, 0), "court_oak", .006).turn(t).move(x, 0, z)]
    out.append(lathe([(0, -.02), (.014, -.014), (.02, 0), (.014, .014), (0, .02)], "suit_shell", 12).move(.48, .782, .10))
    return out, {"reach": .5}

@prop
def works_lectern():
    """A sign by a piece of hardware, its face raked toward the reader, .86 m by .46 m; what it says is lettered on by WorksDress."""
    out = [slab([(-.12, 0), (.12, 0), (.05, .02), (.05, .80), (-.05, .86), (-.05, .02)][::1], .05, "court_frame", .004, 1, "zy")]
    out += [b((.92, .030, .52), (0, 0, 0), "court_dim", .006, X).turn(38, X).move(0, .93, .02), b((.96, .012, .56), (0, -.02, 0), "court_steel", .003, X).turn(38, X).move(0, .93, .02), b((.30, .012, .30), (0, .006, 0), "court_frame", .003)]
    return out

@prop
def works_totem():
    """A sign at a parting of the ways: a dark slab 2.5 m high on a steel foot. Its face is z = .05."""
    return [b((.72, 2.42, .09), (0, 1.27, 0), "court_dim", .008, Y), b((.76, .10, .14), (0, .05, 0), "court_steel", .006), b((.72, .05, .094), (0, 2.45, 0), "trim", .004), b((.90, .02, .34), (0, .01, 0), "court_frame", .004)]

@prop
def works_herbs():
    """A raised bed of sleepers, 2.4 m by 1 m and .56 m high, with what the kitchen grows in it."""
    out = []; r = random.Random(41)
    for k in range(3):
        y = .095+.188*k
        for s in (-1, 1): out += [refine(b((2.4, .18, .09), (0, y, s*.455), "court_oak", .010, X), .8), b((.09, .18, .82), (s*1.155, y, 0), "court_oak", .010, Z)]
    out.append(b((2.22, .02, .82), (0, .50, 0), "court_mulch", 0))
    for i in range(7):
        x = -.95+.316*i; kind = ("court_blade", "court_leaf", "court_blade", "court_leaf")[i % 4]
        for z in (-.2, .2): out += [q.move(x+r.uniform(-.05, .05), .51, z) for q in [blades(16 if kind == "court_blade" else 22, r.uniform(.18, .34), .13, .012 if kind == "court_blade" else .034, 60+i, kind, .07)]]
        out.append(b((.05, .10, .004), (x, .57, .37), "suit_shell", 0).turn(-14, X, (x, .53, .37)))
    return out, {"reach": .3}

@prop
def works_pole():
    """A flagpole, 9 m, on its hinge, a cleat at the height of a hand."""
    return [lathe([(0, 0), (.17, 0), (.17, .03), (.07, .05), (.062, .10), (.052, 5.), (.034, 8.94), (.05, 8.97), (.055, 9.02), (.03, 9.07), (0, 9.08)], "court_steel", 14), b((.02, .16, .03), (0, 1.15, .07), "metal", .004), bar((0, 1.2, .072), (0, 8.8, .05), .005, "suit_shell", 4)]

def flag(mat, second):
    rows = [[(x*.17, -y*.20, 0) for x in range(11)] for y in range(7)]
    p = cloth(rows, mat); q = cloth([[(x*.17, -y*.20+.001, .002) for x in range(11)] for y in (2.4, 3.6)], second)
    return [p, q], {"floor": False}

@prop
def works_flag_a(): return flag("works_flag_sea", "works_flag_pale")
@prop
def works_flag_b(): return flag("works_flag_pale", "works_flag_ember")
@prop
def works_flag_c(): return flag("works_flag_ember", "works_flag_pale")

# ---- about the yards and the floors

@prop
def works_steps():
    """Steps on wheels up to a platform 2.4 m off the ground, for reaching into something."""
    Y_ = "works_yellow"; out = []; n = 9
    for s in (-1, 1): out += [beam((s*.42, .16, 1.55), (s*.42, 2.36, -.45), .05, Y_, .14), beam((s*.42, .14, -1.25), (s*.42, 2.36, -1.25), .06, Y_), beam((s*.42, .14, 1.5), (s*.42, .14, -1.25), .06, Y_), beam((s*.42, .2, .2), (s*.42, 2.3, -1.2), .035, Y_), beam((s*.42, .14, -.45), (s*.42, 2.36, -.45), .05, Y_)]
    for k in range(n): t = (k+.6)/n; out.append(b((.82, .03, .22), (0, .16+2.2*t, 1.55-2.0*t), "court_grating", .003, X))
    out.append(b((.88, .05, .88), (0, 2.38, -.85), "court_grating", .004))
    for s in (-1, 1):
        out += [sweep(bend([(s*.44, .55, 1.62), (s*.44, 1.15, 1.42), (s*.44, 3.42, -.55), (s*.44, 3.45, -1.27), (s*.44, 2.40, -1.27)], .12, 2), hexed(.022, 6), Y_), beam((s*.44, 2.9, -.45), (s*.44, 2.9, -1.27), .03, Y_), beam((s*.44, 2.38, -.45), (s*.44, 3.42, -.5), .035, Y_)]
        for z in (1.35, -1.15): out += [cyl((s*.42-.03, .10, z), (s*.42+.03, .10, z), .10, "court_rubber", sides=14)]
    out += [beam((-.44, 3.45, -1.27), (.44, 3.45, -1.27), .035, Y_), beam((-.44, 2.9, -1.27), (.44, 2.9, -1.27), .03, Y_)]
    return out, {"reach": .5}

@prop
def works_ladder():
    """A pair of steps, 2 m, stood open."""
    out = []; A = "works_metal"
    for s in (-1, 1): out += [beam((s*.26, .02, .48), (s*.18, 2.0, .02), .03, A, .07), beam((s*.24, .02, -.52), (s*.18, 1.95, -.04), .03, A, .04)]
    for k in range(7): t = (k+.7)/7.3; out.append(b((.52-.14*t, .025, .10), (0, .02+1.98*t, .48-.46*t), A, .003))
    out += [b((.42, .03, .20), (0, 2.0, 0), "works_yellow", .006), b((.44, .02, .03), (0, .8, -.35), A, .003), b((.44, .02, .03), (0, .3, -.46), A, .003)]
    return out

@prop
def works_bottles():
    """Eight gas bottles chained in a cage on a pallet base."""
    out = [b((1.5, .10, .80), (0, .07, 0), "works_yellow", .008)]
    for x in (-.72, .72):
        for z in (-.37, .37): out.append(b((.05, 1.5, .05), (x, .85, z), "works_yellow", .004))
    for y in (.55, 1.15, 1.58):
        for z in (-.37, .37): out.append(b((1.44, .04, .03), (0, y, z), "works_yellow", .003))
        for x in (-.72, .72): out.append(b((.03, .04, .74), (x, y, 0), "works_yellow", .003))
    for i in range(4):
        for k in range(2):
            m = ("works_blue", "suit_shell", "court_red", "works_blue", "works_metal")[(i*2+k*3) % 5]
            out += [q.move(-.51+.34*i, .12, -.17+.34*k) for q in [lathe([(0, 0), (.112, 0), (.115, .02), (.115, 1.18), (.09, 1.29), (.04, 1.35), (.04, 1.40), (0, 1.40)], m, 14), b((.035, .09, .035), (0, 1.44, 0), "brass", .003), b((.07, .016, .016), (0, 1.48, 0), "works_dark", 0)]]
    return out, {"reach": .4}

@prop
def works_crate():
    """A shipping case of ply on battens, 2 m by 1.3 m by 1.25 m, with its arrows and its number."""
    out = [b((1.94, 1.06, 1.24), (0, .67, 0), "works_ply", .006, X), b((2.0, .05, 1.3), (0, 1.225, 0), "works_ply", .006, X)]
    for x in (-.85, 0, .85): out.append(b((.12, .10, 1.3), (x, .05, 0), "works_ply", .008, Z))
    for s in (-1, 1):
        for x in (-.92, 0, .92): out.append(b((.10, 1.06, .03), (x, .67, s*.635), "works_ply", .005, Y))
        for y in (.20, 1.14): out.append(b((1.74, .10, .03), (0, y, s*.635), "works_ply", .005, X))
        for k in range(2): out += [b((.02, .16, .003), (-.60+.12*k, .82, s*.6215), "suit_dark", 0), b((.07, .02, .003), (-.60+.12*k, .90, s*.6215), "suit_dark", 0).turn(0)]
        out.append(b((.32, .20, .003), (.46, .80, s*.6215), "suit_shell", 0))
    return out, {"reach": .3}

@prop
def works_pallet():
    """A pallet of cartons under a strap, a torn wrap round them."""
    out = []
    for z in (-.42, 0, .42): out.append(b((1.2, .078, .10), (0, .061, z), "works_ply", .004, X))
    for k in range(5): out += [b((.12, .022, 1.0), (-.54+.27*k, .111, 0), "works_ply", .003, Z)]
    for k in range(3): out.append(b((.12, .022, 1.0), (-.54+.54*k, .011, 0), "works_ply", .003, Z))
    r = random.Random(8)
    for j, n in enumerate((6, 6, 4)):
        for i in range(n): out.append(b((.375, .29, .46), (-.39+.39*(i % 3)+r.uniform(-.008, .008), .27+.295*j, -.235+.47*(i//3)), "works_card", .006).turn(r.uniform(-1.6, 1.6), Y, (-.39+.39*(i % 3), 0, -.235+.47*(i//3))))
    for x in (-.35, .2): out.append(b((.03, .003, .98), (x, .714+.0, 0), "works_blue", 0))
    return out, {"reach": .3}

@prop
def works_drums():
    """Four drums on a tray that catches their drips, a pump in one."""
    out = [b((1.3, .16, 1.3), (0, .08, 0), "works_yellow", .02), b((1.2, .01, 1.2), (0, .165, 0), "court_grating", 0)]
    for i, m in enumerate(("works_blue", "works_blue", "court_red", "works_dark")):
        x, z = -.31+.62*(i % 2), -.31+.62*(i//2)
        out += [lathe([(0, 0), (.285, 0), (.295, .012), (.285, .024), (.285, .28), (.297, .30), (.285, .32), (.285, .56), (.297, .58), (.285, .60), (.285, .86), (.295, .875), (.28, .88), (.275, .86), (0, .86)], m, 24).move(x, .17, z), cyl((x+.18, 1.03, z), (x+.18, 1.05, z), .035, "works_metal", sides=12)]
    out += [bar((-.13, 1.04, -.31), (-.13, 1.46, -.31), .022, "works_metal", 8), sweep(bend([(-.13, 1.40, -.31), (.02, 1.42, -.31), (.05, 1.28, -.31)], .05, 3), hexed(.014, 6), "works_metal"), bar((-.13, 1.46, -.31), (-.30, 1.56, -.31), .012, "works_dark", 6)]
    return out, {"reach": .3}

@prop
def works_power():
    """A ground power unit on a towing bar, its cable coiled on hooks."""
    out = [b((1.7, .86, 1.0), (0, .78, 0), "works_yellow", .03), b((1.74, .06, 1.04), (0, 1.23, 0), "works_dark", .01), b((1.8, .10, .9), (0, .30, 0), "works_dark", .01)]
    for k in range(7): out.append(b((.62, .025, .012), (-.42, .55+.07*k, .506), "works_dark", 0))
    out += [b((.56, .40, .014), (.46, .86, .506), "works_dark", .003), b((.20, .13, .006), (.36, .93, .515), "works_scope", 0)]
    for k in range(4): out.append(cyl((.55+.09*(k % 2), .82+.10*(k//2), .512), (.55+.09*(k % 2), .82+.10*(k//2), .535), .022, "court_steel", sides=10))
    for x in (-.55, .55):
        for z in (-.46, .46): out += [cyl((x, .20, z-.05), (x, .20, z+.05), .20, "van_tyre", sides=18), cyl((x, .20, z-.055), (x, .20, z+.055), .10, "van_rim", sides=12)]
    out += [beam((.85, .28, 0), (1.95, .34, 0), .06, "works_dark"), ring((2.0, .34, 0), (0, 1, 0), .07, .03, .025, "court_steel", 12)]
    coil = [(-.92-.02*(i % 3), .84+.22*math.cos(TAU*i/14), .22*math.sin(TAU*i/14)) for i in range(43)]
    return out+[sweep(coil, hexed(.022, 5), "court_rubber"), cyl((.62, 1.26, -.3), (.62, 1.5, -.3), .04, "works_dark", sides=10)], {"reach": .4}

@prop
def works_cabin():
    """A site office, 6 m by 2.5 m: a steel box with a door and two windows along its front (+z), a lamp and a step."""
    W = "works_white"; out = [b((6.0, 2.5, 2.44), (0, 1.41, 0), W, .02, X), b((6.06, .10, 2.5), (0, 2.71, 0), "works_slate_flat", .01, X), b((6.06, .14, 2.5), (0, .15, 0), "works_slate_flat", .01, X)]
    for x in (-2.98, 2.98):
        for z in (-1.2, 1.2): out.append(b((.16, 2.6, .16), (x, 1.4, z), "works_slate_flat", .01))
    for k in range(11): out += [b((.03, 2.28, .012), (-2.7+.54*k, 1.42, -1.226), W, .004)]
    for x in (-1.75, .15):
        out += [b((1.5, 1.05, .05), (x, 1.62, 1.225), "works_slate_flat", .006), b((1.38, .93, .012), (x, 1.62, 1.252), "van_glass", .002), b((.04, .93, .02), (x, 1.62, 1.258), "works_slate_flat", 0), b((1.6, .04, .16), (x, 1.07, 1.27), W, .005)]
    out += [b((.98, 2.06, .05), (2.05, 1.24, 1.225), "works_slate_flat", .005), b((.86, 1.98, .03), (2.05, 1.22, 1.245), "works_blue", .004), b((.30, .60, .012), (2.05, 1.72, 1.262), "van_glass", .002), b((.12, .03, .05), (2.38, 1.18, 1.28), "court_steel", .004)]
    out += [b((1.1, .03, .60), (2.05, .20, 1.56), "court_grating", .003), b((1.1, .05, .05), (2.05, .17, 1.84), "works_slate_flat", 0), b((.05, .17, .05), (1.52, .085, 1.84), "works_slate_flat", 0), b((.05, .17, .05), (2.58, .085, 1.84), "works_slate_flat", 0)]
    out += [b((.30, .10, .12), (2.05, 2.45, 1.29), "metal", .01), b((.24, .012, .08), (2.05, 2.395, 1.29), "lamp", 0), b((.60, .90, .02), (1.18, 1.55, 1.235), "court_oak", .003), b((.52, .80, .006), (1.18, 1.55, 1.246), "works_cork", 0)]
    for i in range(5): out.append(b((.15, .20, .002), (1.02+.17*(i % 3), 1.74-.26*(i//3), 1.2505), "suit_shell", 0).turn((-3, 2, 4, -2, 1)[i], Z, (1.02+.17*(i % 3), 1.74, 0)))
    out += [b((.80, .55, .30), (-2.3, .62, -1.38), W, .02), ring((-2.3, .62, -1.535), (0, 0, 1), .20, .02, .03, "works_dark", 18)]
    return out, {"reach": .5}

@prop
def works_dome():
    """The end of a propellant tank, 10 m across, dish up on its welding stand: sixteen gores and a cap, bright along the seams."""
    out = []; R = lambda t: (4.9*math.cos(t), 3.3*math.sin(t)); n = 6
    prof = [(R(math.pi/2*i/n)[0], 1.5+R(math.pi/2*i/n)[1]) for i in range(n)]+[(1.0, 1.5+3.3*math.sqrt(1-(1/4.9)**2))]
    skin = lathe(prof, "works_metal", 48); skin.smooth = 60.; out.append(skin)
    out += [lathe([(1.02, prof[-1][1]-.02), (1.02, prof[-1][1]+.05), (.8, prof[-1][1]+.09), (0, prof[-1][1]+.11)], "works_metal", 32), hoop(.42, .4, .16, "works_iron", (0, prof[-1][1]+.18, 0), sides=24, through=True)]
    for k in range(16):
        a = TAU*k/16; rim = [(r*1.004*math.cos(a), y*1.0+.006, r*1.004*math.sin(a)) for r, y in prof]
        out.append(sweep(rim, [(-.05, -.004), (.05, -.004), (.05, .012), (-.05, .012)], "works_iron"))
    out += [hoop(4.96, .16, .30, "works_iron", (0, 1.44, 0), sides=48, through=True), hoop(5.05, .34, .16, "works_yellow", (0, 1.22, 0), sides=48, through=True), hoop(5.0, .26, .14, "works_yellow", (0, .10, 0), sides=48, through=True)]
    for k in range(12): a = TAU*k/12; out.append(beam((4.9*math.cos(a), .1, 4.9*math.sin(a)), (4.9*math.cos(a), 1.2, 4.9*math.sin(a)), .16, "works_yellow"))
    return out, {"reach": .8}

@prop
def works_chain():
    """A post with a foot and the two chains to the next, 2 m along +x."""
    out = [lathe([(0, 0), (.17, 0), (.17, .02), (.03, .04), (0, .04)], "works_dark", 16), bar((0, .03, 0), (0, .98, 0), .022, "works_yellow", 8), lathe([(0, .97), (.032, .98), (.032, 1.01), (0, 1.03)], "works_yellow", 10)]
    for y in (.95, .55): out.append(sweep([(2.*t, y-.20*(1-(2*t-1)**2)+.0, 0) for t in [k/12 for k in range(13)]], [(-.010, -.005), (.010, -.005), (.010, .005), (-.010, .005)], "works_yellow"))
    return out

# ---- the machine shop

G1, G2 = "works_mach", "works_mach_dark"

def wheel(at, way, r, mat="works_metal", handle=True, spokes=3):
    """A handwheel: a rim, spokes and the handle a hand turns it by."""
    a = Vector(at); w = Vector(way).normalized(); side = w.cross(Y if abs(w.y) < .9 else X).normalized(); top = side.cross(w)
    out = [sweep([tuple(a+side*r*math.cos(TAU*k/16)+top*r*math.sin(TAU*k/16)) for k in range(17)], hexed(r*.10+.003, 6), mat), cyl(tuple(a-w*.02), tuple(a+w*.025), r*.24, mat, sides=12)]
    for k in range(spokes): t = TAU*k/spokes; out.append(bar(tuple(a), tuple(a+side*r*math.cos(t)+top*r*math.sin(t)), r*.06+.002, mat, 5))
    if handle: q = a+side*r*.86; out.append(bar(tuple(q), tuple(q+w*(.05+r*.3)), .010, "works_dark", 8))
    return out

def desk_lamp(at, turn=0., reach=.42):
    """A task lamp on two jointed arms, lit."""
    x, y, z = at; out = [cyl((0, 0, 0), (0, .03, 0), .045, "works_dark", sides=12), sweep(bend([(0, .03, 0), (0, .36, -.06), (0, .52, reach*.5), (0, .46, reach)], .05, 2), hexed(.010, 6), "court_steel"), lathe([(.030, .06), (.085, 0), (.080, 0), (.026, .055)], "works_dark", 14).move(0, .39, reach), cyl((0, .398, reach), (0, .402, reach), .070, "lamp", sides=14)]
    return [q.turn(turn).move(x, y, z) for q in out]

@prop
def works_lathe():
    """An engine lathe that takes 1.5 m between centres, whoever works it stood at +z: headstock at -x, carriage, tailstock, a shaft half turned in its chuck."""
    M = "works_metal"; out = [b((.62, .66, .56), (-.98, .33, -.04), G1, .03), b((.50, .60, .50), (.98, .30, -.04), G1, .03), b((2.5, .10, .60), (0, .64, -.02), G2, .02), b((1.5, .04, .52), (0, .47, 0), G2, .01)]
    for z in (-.16, .08): out += [b((2.1, .16, .11), (.18, .80, z), G2, .008), b((2.1, .02, .07), (.18, .89, z), M, .004)]
    # Headstock, its levers, its plate of speeds, the chuck.
    out += [b((.60, .52, .50), (-.98, 1.02, -.04), G1, .035), b((.64, .04, .54), (-.98, 1.30, -.04), G2, .012), b((.34, .16, .010), (-1.0, 1.16, .214), "works_dark", .002), b((.30, .12, .004), (-1.0, 1.16, .221), "suit_shell", 0)]
    for x in (-1.14, -.98, -.82): out += [cyl((x, .96, .20), (x, .96, .25), .035, "works_dark", sides=12), bar((x, .96, .24), (x+.03, 1.06, .27), .009, M, 6), cyl((x+.03, 1.06, .27), (x+.034, 1.085, .276), .016, "court_red", sides=8)]
    out += [lathe([(0, 0), (.13, 0), (.13, .03), (.155, .035), (.155, .13), (.04, .135), (.04, .12), (0, .12)], M, 28).turn(-90, Z).move(-.68, 1.05, -.04)]
    for k in range(3): out.append(b((.05, .055, .10), (-.525, 1.115, -.04), M, .006).turn(120*k, X, (0, 1.05, -.04)))
    out += [lathe([(0, 0), (.040, 0), (.040, .36), (.028, .36), (.028, .62), (.034, .62), (.034, .84), (.02, .84), (0, .86)], M, 18).turn(-90, Z).move(-.50, 1.05, -.04)]
    # Carriage: apron, cross slide, tool post, wheels; tailstock with its own.
    out += [b((.34, .06, .56), (-.02, .93, -.02), G1, .01), b((.34, .26, .06), (-.02, .80, .24), G1, .015), b((.14, .05, .42), (-.02, .985, .02), M, .006), b((.12, .04, .16), (-.02, 1.025, .06), M, .005), b((.08, .07, .08), (-.02, 1.06, .02), "works_dark", .006), b((.14, .02, .02), (-.05, 1.07, -.03), M, .002)]
    out += wheel((-.10, .80, .285), Z, .085)+wheel((-.02, .985, .245), Z, .055)+wheel((.09, 1.03, .13), X, .035)
    out += [b((.22, .20, .20), (.92, 1.0, -.04), G1, .02), cyl((.62, 1.05, -.04), (.84, 1.05, -.04), .030, M, sides=14), cyl((.40, 1.05, -.04), (.62, 1.05, -.04), .001, M, end=.028, sides=12), b((.26, .06, .26), (.92, .92, -.04), G2, .008)]+wheel((1.06, 1.05, -.04), X, .085)
    for y in (.70, .755): out.append(bar((-.68, y, .20), (1.2, y, .20), .013, M, 8))
    # Splash back, chip tray with curls in it, lamp, what hangs about.
    out += [b((2.1, .52, .02), (.20, 1.16, -.33), G1, .004), b((2.3, .05, .52), (.10, .60, .02), M, .006)]
    r = random.Random(3)
    for k in range(9): x = r.uniform(-.5, .8); z = r.uniform(-.1, .18); out.append(sweep([(x+.03*math.cos(i*1.3)+.006*i, .635+.006*(i % 3), z+.03*math.sin(i*1.3)) for i in range(8)], [(-.004, 0), (.004, 0), (.004, .001), (-.004, .001)], M))
    out += [q for q in desk_lamp((.30, .96, -.30), 0, .30)]+[b((.36, .02, .24), (1.0, 1.36-.1, -.04), "court_rubber", .003).move(0, -.24, 0)]
    out += [cyl((-1.22, 0, .22), (-1.22, .02, .22), .05, "court_rubber", sides=10), b((.9, .05, .30), (-.02, .05, .50), "court_oak", .008)]
    return out, {"reach": .4}

@prop
def works_mill():
    """A knee mill, worked from +z: a column with a ram over it, a head and its motor, a table that three wheels move, a vice with a block of metal in it."""
    M = "works_metal"; out = [b((.66, .14, 1.05), (0, .07, -.10), G2, .02), b((.42, 1.30, .46), (0, .78, -.40), G1, .05), b((.36, .24, .34), (0, 1.50, -.38), G1, .03), b((.24, .20, .94), (0, 1.70, -.18), G1, .03)]
    out += [b((.32, .20, .12), (0, .82, -.13), G2, .01), b((.36, .30, .50), (0, .74, .10), G1, .03), cyl((0, .14, .12), (0, .60, .12), .045, M, sides=14), b((.42, .10, .44), (0, .94, .10), G2, .012), b((1.25, .09, .27), (0, 1.03, .10), M, .008)]
    for z in (.03, .10, .17): out.append(b((1.24, .012, .016), (0, 1.071, z), "works_dark", 0))
    out += wheel((-.66, 1.02, .10), -X, .085)+wheel((.66, 1.02, .10), X, .085)+wheel((0, .93, .355), Z, .065)+[bar((.16, .70, .33), (.16, .70, .43), .018, M, 8), bar((.16, .70, .42), (.30, .62, .43), .010, M, 6)]
    # The head: quill, spindle, a cutter, the motor over them with its pulley cover, the lever that feeds it.
    out += [b((.22, .34, .22), (0, 1.62, .38), G1, .03), b((.26, .16, .34), (0, 1.86, .34), G1, .035), lathe([(0, 0), (.095, 0), (.10, .02), (.10, .26), (.08, .30), (0, .31)], G2, 20).move(0, 1.94, .36), cyl((0, 1.30, .40), (0, 1.46, .40), .042, M, sides=16), cyl((0, 1.24, .40), (0, 1.30, .40), .026, "works_dark", sides=12), cyl((0, 1.17, .40), (0, 1.24, .40), .010, M, sides=8)]
    out += [bar((.12, 1.62, .40), (.17, 1.62, .40), .020, M, 8)]+[bar((.16, 1.62, .40), (.17, 1.62+.16*math.cos(TAU*k/3+.4), .40+.16*math.sin(TAU*k/3+.4)), .008, M, 6) for k in range(3)]
    out += [b((.16, .06, .20), (.05, 1.105, .12), G2, .008), b((.16, .07, .05), (.05, 1.165, .05), M, .005), b((.16, .07, .05), (.05, 1.165, .19), M, .005), b((.13, .05, .09), (.05, 1.18, .12), M, .003)]
    # The figures of where it is, on an arm, and a tray of cutters.
    out += [bar((.20, 1.66, -.2), (.52, 1.62, .05), .014, "court_steel", 8), b((.30, .20, .06), (.55, 1.62, .10), "works_dark", .01), b((.24, .12, .004), (.55, 1.64, .132), "works_scope", 0), b((.40, .03, .30), (-.52, 1.20, -.30), G2, .006), bar((-.36, 1.2, -.38), (-.2, 1.2, -.38), .014, M, 6)]
    for k in range(4): out.append(cyl((-.64+.08*k, 1.215, -.30), (-.64+.08*k, 1.27+.02*(k % 2), -.30), .018, M, sides=8))
    return out+desk_lamp((-.18, 1.42, -.12), 25, .34)+[b((.9, .05, .42), (0, .025, .68), "court_oak", .008)], {"reach": .4}

@prop
def works_drill():
    """A pillar drill, its table clamped at the height of an elbow."""
    M = "works_metal"; out = [b((.46, .07, .66), (0, .035, 0), G2, .012), cyl((0, .07, -.18), (0, 1.78, -.18), .050, M, sides=18), b((.34, .05, .34), (0, .96, .06), M, .008), cyl((0, .92, -.18), (0, 1.02, -.18), .080, G2, sides=16), b((.28, .30, .62), (0, 1.62, -.02), G1, .04), b((.26, .14, .56), (0, 1.83, -.04), G1, .03)]
    out += [cyl((0, 1.38, .18), (0, 1.48, .18), .034, M, sides=14), cyl((0, 1.30, .18), (0, 1.38, .18), .024, "works_dark", end=.03, sides=12), cyl((0, 1.18, .18), (0, 1.30, .18), .007, M, sides=6), lathe([(0, 0), (.10, 0), (.10, .20), (0, .21)], G2, 18).turn(90, X).move(0, 1.60, -.56), b((.10, .12, .09), (.02, 1.04, .06), G2, .008), b((.10, .02, .12), (.02, 1.0, .06), M, .004)]
    out += [bar((.14, 1.56, .10), (.19, 1.56, .10), .022, M, 8)]+[bar((.18, 1.56, .10), (.20, 1.56+.20*math.cos(TAU*k/3), .10+.20*math.sin(TAU*k/3)), .008, M, 6) for k in range(3)]+[b((.10, .06, .01), (0, 1.62, .296), "suit_shell", .001), cyl((.08, 1.68, .29), (.08, 1.68, .31), .016, "court_red", sides=10), cyl((-.08, 1.68, .29), (-.08, 1.68, .31), .016, "court_go", sides=10)]
    return out, {"reach": .35}

def tools_on(back, z, seed):
    """Spanners by size, screwdrivers, hammers and pliers on a board's hooks."""
    r = random.Random(seed); out = []
    for k in range(8): h = .24-.018*k; x = -.95+.085*k; out += [b((.018, h, .006), (x, back+.20-h/2, z), "works_metal", .002), ring((x, back+.21, z), (0, 0, 1), .019, .007, .009, "works_metal", 8), b((.034, .03, .007), (x, back+.19-h, z), "works_metal", .004)]
    for k in range(6): x = -.12+.07*k; out += [cyl((x, back+.10, z), (x, back+.21, z), .014, ("court_red", "works_yellow", "works_blue")[k % 3], sides=8), bar((x, back-.06-.02*(k % 3), z), (x, back+.10, z), .004, "works_metal", 5)]
    for k in range(2): x = .42+.16*k; out += [cyl((x, back-.10, z+.01), (x, back+.18, z+.01), .012, "court_oak", sides=8), b((.11, .035, .035), (x, back+.18, z+.01), "works_iron", .008)]
    for k in range(3): x = .76+.09*k; out += [beam((x-.012, back+.19, z), (x+.012, back+.02, z), .012, ("court_red", "works_blue", "works_yellow")[k]), beam((x+.012, back+.19, z), (x-.012, back+.02, z), .012, ("court_red", "works_blue", "works_yellow")[k]), b((.024, .05, .010), (x, back+.0, z), "works_metal", .003)]
    return out

def bench_frame(lower=True):
    out = [refine(b((2.4, .062, .74), (0, .879, 0), "court_oak", .010, X), .6), b((2.3, .10, .03), (0, .80, .30), "works_blue", .003), b((2.3, .10, .03), (0, .80, -.32), "works_blue", .003)]
    for x in (-1.12, 1.12):
        for z in (-.31, .31): out += [b((.06, .82, .06), (x, .43, z), "works_blue", .004), b((.10, .012, .10), (x, .006, z), "works_dark", .002)]
    if lower: out.append(b((2.18, .03, .58), (0, .20, 0), "works_ply", .004, X))
    # A stack of drawers at the right hand, and the board of tools at the back with a light over it.
    out.append(b((.52, .56, .60), (.80, .55, 0), "works_blue", .006))
    for i, (y, h) in enumerate(((.775, .09), (.67, .10), (.555, .11), (.39, .20))): out += [b((.49, h-.006, .02), (.80, y, .305), "works_blue", .005), b((.20, .014, .022), (.80, y+h*.24, .322), "works_metal", .004), b((.08, .025, .003), (.66, y-.01, .3165), "suit_shell", 0)]
    out += [b((2.4, .66, .025), (0, 1.36, -.37), "works_peg", .003, X), b((2.4, .05, .05), (0, 1.71, -.37), "works_blue", .004)]
    for x in (-1.18, 1.18): out.append(b((.04, .86, .04), (x, 1.31, -.37), "works_blue", .003))
    out += [b((1.9, .035, .10), (0, 1.74, -.20), "works_white", .008), b((1.8, .006, .06), (0, 1.722, -.20), "lamp", 0)]+[beam((x, 1.74, -.36), (x, 1.74, -.2), .02, "works_blue") for x in (-.8, .8)]
    return out

def vice(x, z=.30):
    M = "works_iron"; return [q.move(x, .91, z) for q in [cyl((0, 0, 0), (0, .05, 0), .085, M, sides=16), b((.13, .10, .16), (0, .10, -.04), "works_blue", .012), b((.15, .07, .035), (0, .165, .02), M, .006), b((.15, .07, .035), (0, .165, .075), M, .006), b((.09, .08, .10), (0, .10, .12), "works_blue", .012), cyl((0, .10, .16), (0, .10, .26), .014, "works_metal", sides=8), bar((-.09, .10, .245), (.09, .10, .245), .007, "works_metal", 6)]]

@prop
def works_bench_a():
    """A fitter's bench, 2.4 m: a vice, drawers, tools on their board, and a bracket being made, with its drawing."""
    out = bench_frame()+tools_on(1.42, -.35, 1)+vice(-.72)
    out += [b((.42, .002, .30), (.12, .912, .10), "suit_shell", 0).turn(7, Y, (.12, 0, .10))]+[b((.24-.05*(k % 3), .0008, .003), (.10, .9136, .0+.03*k), "suit_dark", 0).turn(7, Y, (.12, 0, .10)) for k in range(7)]
    # The bracket, its twin still in the rough, a file, callipers, a tin of brushes.
    out += [slab([(-.12, 0), (.12, 0), (.12, .03), (.03, .03), (.03, .16), (-.03, .16), (-.03, .03), (-.12, .03)], .09, "works_metal", .004, 1, "xy").move(.52, .911, .14), b((.24, .17, .09), (.52, .996, -.10), "works_metal", .003), b((.30, .010, .022), (-.30, .917, .20), "works_iron", .003).turn(20, Y, (-.30, 0, .2)), cyl((-.44, .92, .25), (-.52, .92, .28), .014, "court_oak", sides=8)]
    out += [b((.19, .006, .016), (.24, .916, .28), "works_metal", .001), b((.05, .006, .06), (.16, .917, .295), "works_metal", .001), lathe([(0, 0), (.045, 0), (.045, .11), (.040, .11), (.040, .01), (0, .01)], "court_red", 14).move(-1.0, .91, -.18)]+[bar((-1.0+.012*k, .93, -.18), (-1.02+.03*k, 1.10, -.19+.01*k), .005, "court_oak", 5) for k in range(4)]
    out += crate((.44, .20, .34), (-.55, .215, 0), "works_blue")+crate((.40, .24, .34), (.10, .215, .02), "suit_case")+[q.move(0, .1515, 0) for q in mug(.95, .20, "suit_ring")]
    return out, {"reach": .4}

@prop
def works_bench_b():
    """The same bench under another pair of hands: a pump in pieces on a cloth, trays of its screws, a radio."""
    out = bench_frame()+tools_on(1.42, -.35, 2)+vice(.42)
    out += [b((.95, .004, .52), (-.42, .912, .06), "works_rag", .001).turn(-3, Y, (-.42, 0, .06))]
    M = "works_metal"; out += [lathe([(0, 0), (.11, 0), (.12, .02), (.12, .10), (.07, .13), (.07, .20), (0, .20)], "works_iron", 24).move(-.66, .914, -.02), lathe([(.03, 0), (.10, 0), (.10, .02), (.03, .035), (.03, 0)], M, 20).move(-.40, .914, .16), cyl((-.30, .93, -.06), (-.02, .93, -.02), .016, M, sides=12)]
    for k in range(9): a = TAU*k/9; out.append(b((.006, .03, .045), (-.40+.075*math.cos(a), .945, .16+.075*math.sin(a)), M, 0).turn(-math.degrees(a)+30, Y, (-.40+.075*math.cos(a), 0, .16+.075*math.sin(a))))
    for k in range(3): out += [b((.10, .025, .10), (-.20+.115*k, .924, .24), "suit_dark", .004)]+[cyl((-.225+.115*k+.022*j, .937, .23+.02*(j % 2)), (-.225+.115*k+.022*j, .946, .23+.02*(j % 2)), .007, "brass" if k == 1 else M, sides=6) for j in range(3)]
    out += [b((.30, .17, .08), (.92, 1.0, -.22), "suit_dark", .012), cyl((.86, 1.0, -.178), (.86, 1.0, -.172), .055, "ctrl_mesh", sides=16), b((.10, .03, .004), (.99, 1.04, -.178), "court_go", 0), bar((1.05, 1.08, -.24), (1.10, 1.36, -.24), .003, M, 5)]
    out += [q for q in desk_lamp((-1.05, .91, -.24), 35, .40)]+crate((.46, .26, .36), (-.5, .215, 0), "suit_dark")+[b((.34, .20, .30), (.10, .32, 0), "works_card", .008)]
    return out, {"reach": .4}

@prop
def works_stool():
    """A round oak stool on a screw, a ring for the feet."""
    out = [lathe([(0, .60), (.165, .60), (.175, .615), (.170, .635), (.12, .628), (0, .624)], "court_oak", 22), cyl((0, .34, 0), (0, .60, 0), .020, "works_metal", sides=10)]
    for k in range(4): a = TAU*(k+.5)/4; out.append(sweep([(.03*math.cos(a), .42, .03*math.sin(a)), (.15*math.cos(a), .36, .15*math.sin(a)), (.21*math.cos(a), .0, .21*math.sin(a))], hexed(.013, 6), "works_blue"))
    return out+[ring((0, .20, 0), Y, .195, .018, .012, "works_metal", 20)], {"reach": .3}

@prop
def works_plate():
    """A surface plate: 1.6 m of black granite ground flat, on its stand, with a height gauge, blocks, and a fitting being measured."""
    out = [b((1.6, .20, 1.0), (0, .80, 0), "works_granite", .008, X), b((1.5, .06, .9), (0, .67, 0), "works_blue", .008)]
    for x in (-.68, .68):
        for z in (-.38, .38): out += [b((.08, .64, .08), (x, .32, z), "works_blue", .005), cyl((x, 0, z), (x, .03, z), .05, "works_dark", sides=10)]
    out += [b((1.3, .05, .05), (0, .18, .38), "works_blue", .004), b((1.3, .05, .05), (0, .18, -.38), "works_blue", .004)]
    M = "works_metal"; out += [b((.12, .045, .18), (-.46, .9225, -.05), "works_iron", .008), b((.022, .52, .036), (-.46, 1.18, -.10), M, .003), b((.05, .07, .07), (-.46, 1.12, -.08), "works_dark", .005), b((.02, .010, .16), (-.46, 1.10, .02), M, .002)]
    for x in (-.08, .20): out.append(slab([(-.05, 0), (.05, 0), (.05, .08), (.03, .08), (0, .045), (-.03, .08), (-.05, .08)], .07, M, .003, 1, "xy").move(x, .901, .0))
    out += [cyl((-.16, .975, 0), (.36, .975, 0), .036, M, sides=18), cyl((.02, .975, 0), (.08, .975, 0), .072, M, sides=22), b((.26, .05, .18), (.56, .926, .26), "court_oak", .006)]
    for k in range(5): out.append(b((.03, .012+.006*k, .03), (.47+.045*k, .958+.003*k, .26), M, .001))
    return out+[b((.21, .004, .30), (-.10, .903, .34), "works_blue", .001).turn(12, Y, (-.1, 0, .34)), b((.20, .002, .28), (-.10, .906, .34), "suit_shell", 0).turn(12, Y, (-.1, 0, .34))], {"reach": .35}

@prop
def works_bars():
    """A rack of bar, tube and sheet, 4 m long, taken from its +z side."""
    out = []; r = random.Random(6)
    for x in (-1.5, 0, 1.5):
        out += [b((.12, 2.1, .12), (x, 1.05, -.30), "works_blue", .006), b((.14, .10, .95), (x, .05, .05), "works_blue", .006)]
        for y in (.42, .80, 1.18, 1.56, 1.94): out += [beam((x, y, -.26), (x, y+.03, .40), .06, "works_blue"), b((.05, .10, .03), (x, y+.05, .40), "works_yellow", .003)]
    for j, y in enumerate((.42, .80, 1.18, 1.56, 1.94)):
        z = -.18
        while z < .33:
            q = r.uniform(.016, .042); m = r.choice(("works_metal", "works_iron", "works_metal", "works_copper", "works_metal")); l = r.uniform(3.2, 4.); z += q; x = r.uniform(-.2, .2)*(4-l)
            out.append(cyl((x-l/2, y+.035+q+z*.045, z), (x+l/2, y+.035+q+z*.045, z), q, m, sides=8 if q < .03 else 12) if r.random() < .7 else b((l, q*1.7, q*1.8), (x, y+.035+q+z*.045, z), m, .002, X)); z += q+.006
    for k in range(6): out.append(b((2.6, 1.05, .006+.003*(k % 2)), (-.1+.05*k, .66, .52+.022*k), ("works_metal", "works_ply")[k == 3], 0, X).turn(-3, X, (0, .1, .5)))
    return out, {"reach": .3}

@prop
def works_shelf():
    """Shelving 1.8 m wide: bins of small parts below eye height, boxes and a few finished pieces over and under them."""
    out = []; r = random.Random(14)
    for x in (-.89, .89):
        for z in (-.21, .21): out.append(b((.04, 2.0, .04), (x, 1.0, z), "works_blue", .003))
    ys = (.12, .56, .92, 1.24, 1.56, 1.98)
    for y in ys: out.append(b((1.78, .03, .46), (0, y, 0), "works_metal", .003, X))
    for j, y in enumerate((.92, 1.24)):
        for i in range(8):
            m = ("works_blue", "court_red", "works_yellow", "works_blue")[(i//2+j) % 4]; x = -.77+.22*i
            out += [slab([(-.19, 0), (.21, 0), (.21, .09), (.13, .16), (-.19, .16)][::-1], .195, m, 0, 1, "zy").move(x, y+.017, 0), b((.10, .03, .002), (x, y+.06, .212), "suit_shell", 0), b((.17, .012, .20), (x, y+.158, -.03), "works_iron", .004)]
    out += crate((.60, .30, .38), (-.52, .135, 0), "suit_dark")+crate((.50, .24, .36), (.10, .135, 0), "suit_case")+[b((.40, .28, .34), (.63, .275, 0), "works_card", .006)]
    out += [lathe([(.06, 0), (.13, 0), (.13, .05), (.08, .07), (.08, .16), (.06, .16), (.06, 0)], "works_metal", 20).move(-.62, .577, 0), lathe([(0, 0), (.10, 0), (.10, .12), (.04, .15), (.04, .24), (0, .24)], "works_iron", 18).move(-.30, .577, .02), b((.36, .20, .30), (.10, .677, 0), "works_card", .006), b((.40, .16, .32), (.58, .657, 0), "works_ply", .006)]
    for i in range(4): out.append(b((.34, r.uniform(.18, .30), .32), (-.66+.43*i, 1.578+.13, 0), "works_card" if i % 2 else "suit_case", .006))
    out += [b((.34, .22, .30), (.45, 2.11, 0), "works_card", .006), b((.50, .16, .34), (-.4, 2.08, 0), "suit_dark", .010)]
    return out, {"reach": .3}

@prop
def works_sink():
    """Two basins in a steel top, soap, paper and a mirror over them."""
    S = "court_steel"; out = [b((1.5, .04, .56), (0, .86, 0), S, .008, X), b((1.44, .72, .48), (0, .47, -.02), "works_white", .008), b((1.5, .56, .02), (0, 1.16, -.27), "works_white", .003, X)]
    for x in (-.36, .36): out += [slab(rounded(.46, .34, .06, 3), .006, "metal", 0, 1).move(x, .883, .03), sweep(bend([(x, .88, -.20), (x, 1.12, -.20), (x, 1.14, -.02), (x, 1.07, .0)], .05, 3), hexed(.013, 8), S), bar((x-.09, .90, -.20), (x-.09, .94, -.20), .014, S, 8), bar((x+.09, .90, -.20), (x+.09, .94, -.20), .014, S, 8), b((.36, .50, .006), (x, .47, .223), "works_white", .003), b((.12, .014, .02), (x, .66, .236), S, .003)]
    return out+[b((1.0, .60, .012), (0, 1.70, -.262), "suit_glass", .003), b((.09, .18, .09), (.0, 1.06, -.20), "suit_shell", .015), b((.28, .36, .12), (.66, 1.30, -.20), "works_white", .012), b((.22, .10, .08), (.66, 1.10, -.18), "suit_shell", .006), b((1.0, .02, .03), (0, 2.01, -.26), "lamp", 0)], {"reach": .35}

@prop
def works_specs():
    """Eye protection by the way in: goggles and muffs on a green board, wipes under them, a first-aid box beside. Its back is z = 0."""
    out = [b((1.3, .90, .02), (0, 1.45, .01), "works_green", .004, X), b((1.2, .10, .004), (0, 1.80, .022), "suit_shell", 0), b((.90, .012, .002), (-.05, 1.81, .0245), "works_green", 0), b((.60, .010, .002), (-.2, 1.785, .0245), "works_green", 0)]
    for j in range(2):
        for i in range(4):
            x, y = -.48+.26*i, 1.60-.22*j; out += [bar((x, y+.05, .02), (x, y+.05, .07), .005, "court_steel", 5)]
            if (i+j) % 4 == 3: continue
            for s in (-1, 1): out += [slab(rounded(.072, .05, .018, 2), .006, "suit_visor", 0, 1, "xy").move(x+s*.040, y, .075), bar((x+s*.075, y+.005, .07), (x+s*.070, y+.04, .035), .004, "suit_dark", 5)]
            out.append(b((.16, .010, .012), (x, y+.025, .074), "suit_dark", .002))
    for x in (.40, .56): out += [sweep([(x+.075*math.cos(math.pi*k/8), 1.18+.09*math.sin(math.pi*k/8), .07) for k in range(9)], hexed(.007, 5), "suit_dark")]+[cyl((x+s*.085, 1.17, .07), (x+s*.045, 1.17, .07), .036, "works_yellow", sides=12) for s in (-1, 1)]
    out += [b((.24, .13, .11), (-.45, 1.12, .075), "suit_shell", .008), b((.10, .02, .02), (-.45, 1.19, .08), "suit_cloth", 0), b((.38, .30, .13), (.98, 1.50, .065), "works_green", .012), b((.14, .035, .004), (.98, 1.50, .132), "suit_shell", 0), b((.035, .14, .004), (.98, 1.50, .1325), "suit_shell", 0)]
    return out, {"floor": False, "reach": .25}

@prop
def works_pins():
    """A noticeboard, 1.5 m by 1 m, that people do use: rotas, a cutting, a bicycle for sale. Its back is z = 0, its middle 1.55 m up."""
    r = random.Random(17); out = [b((1.5, 1.0, .02), (0, 1.55, .012), "works_cork", .002, X)]
    for s in (-1, 1): out += [b((1.56, .035, .03), (0, 1.55+s*.505, .015), "court_oak", .004, X), b((.035, 1.0, .03), (s*.765, 1.55, .015), "court_oak", .004, Y)]
    for i in range(11):
        w, h = r.choice(((.21, .297), (.297, .21), (.15, .10), (.21, .297))); x, y = -.60+.24*(i % 6)+r.uniform(-.03, .03), 1.78-.44*(i//6)+r.uniform(-.05, .05); t = r.uniform(-4, 4)
        out.append(b((w, h, .0015), (x, y, .0235+.0006*i), ("suit_shell", "suit_shell", "works_blue", "suit_shell", "works_card")[i % 5], 0).turn(t, Z, (x, y, 0)))
        for k in range(5): out.append(b((w*(.74-.12*(k % 3)), .0045, .0006), (x-w*.05, y+h*.30-h*.14*k, .0246+.0006*i), "suit_dark", 0).turn(t, Z, (x, y, 0)))
        out.append(cyl((x, y+h*.42, .024), (x, y+h*.42, .034), .006, ("court_red", "works_blue", "works_yellow")[i % 3], sides=8))
    return out, {"floor": False, "reach": .1}

@prop
def works_coats():
    """A row of hooks with a shelf over it, 2 m: jackets, a satchel, a scarf, helmets and somebody's lunch. Its back is z = 0."""
    r = random.Random(29); out = [b((2.0, .12, .025), (0, 1.66, .013), "court_oak", .004, X), refine(b((2.0, .025, .30), (0, 1.86, .15), "court_oak", .005, X), .7)]
    for x in (-.9, 0, .9): out.append(b((.03, .16, .24), (x, 1.78, .12), "court_frame", .003))
    for i in range(9): x = -.88+.22*i; out.append(sweep(bend([(x, 1.67, .025), (x, 1.64, .07), (x, 1.68, .085)], .02, 2), hexed(.006, 5), "court_steel"))
    for x, m, long in ((-.86, "suit_dark", .80), (-.42, "works_ember", .74), (-.20, "works_blue_cloth", .92), (.46, "ctrl_seat", .78), (.88, "suit_cloth", .86)):
        rows = [oval(1.64-t*long, rx, rz, x, z, 12, 2.2) for t, rx, rz, z in ((0, .035, .025, .06), (.05, .11, .05, .075), (.12, .17, .07, .085), (.4, .16, .075, .09), (.7, .18, .08, .09), (1., .19, .075, .085))]
        q = loft(rows, m); q.turn(r.uniform(-14, 14), Y, (x, 0, .08)); out.append(q)
        for s in (-1, 1): out.append(sweep([(x+s*.15, 1.52, .085), (x+s*.18, 1.38, .11), (x+s*.195, 1.20, .12), (x+s*.18, 1.52-long*.72, .11)], hexed(.048, 7), m, scale=lambda t: 1.05-.25*t))
    out += [b((.34, .26, .10), (.12, 1.20, .09), "works_leather", .025), sweep([(.0, 1.33, .08), (.06, 1.55, .07), (.0+.0, 1.66, .07)], [(-.014, -.003), (.014, -.003), (.014, .003), (-.014, .003)], "works_leather"), sweep([(.24, 1.33, .08), (.16, 1.55, .07), (.0, 1.66, .07)], [(-.014, -.003), (.014, -.003), (.014, .003), (-.014, .003)], "works_leather")]
    for x, m in ((-.7, "works_yellow"), (-.38, "suit_shell"), (.55, "works_ember")): out += [q.move(x, 1.873, .15) for q in hat(m)]
    return out+crate((.26, .14, .18), (.14, 1.873, .14), "court_red"), {"floor": False, "reach": .3}

def hat(m):
    """A hard hat, its brim to the front, resting on its rim."""
    shell = lathe([(.130, .02), (.128, .06), (.112, .105), (.075, .138), (.03, .150), (0, .152)], m, 18); shape(shell, lambda v: (v.x*.88, v.y, v.z))
    brim = lathe([(.128, .02), (.150, .012), (.150, .006), (.126, .014)], m, 18); shape(brim, lambda v: (v.x*.88, v.y-(.010 if v.z > .08 else 0), v.z+(.035 if v.z > .08 else 0)))
    return [shell, brim, b((.022, .010, .20), (0, .150, -.01), m, .004)]

@prop
def works_hats():
    """Hard hats to borrow on a stand by the rail, three to a shelf, and a mirror to put them straight in."""
    out = [b((.90, .03, .40), (0, .02, 0), "court_frame", .004)]
    for x in (-.42, .42): out.append(b((.03, 1.50, .03), (x, .76, -.12), "court_frame", .003))
    for j, y in enumerate((.42, .80, 1.18)):
        out += [refine(b((.84, .022, .34), (0, y, .02), "court_oak", .005, X), .5)]
        for i in range(3):
            if (i, j) in ((1, 2), (2, 0)): continue
            out += [q.move(-.27+.27*i, y+.011, .03) for q in hat(("works_yellow", "suit_shell", "works_yellow", "works_ember")[(i+j) % 4])]
    return out+[b((.78, .30, .012), (0, 1.38, -.10), "suit_glass", .002), b((.84, .06, .016), (0, 1.56, -.115), "court_dim", .003)], {"reach": .3}

@prop
def works_counter():
    """Where tools are signed out: an oak counter 3.2 m long with drawers behind, a book, a bell, trays. It is served from -z."""
    out = [refine(b((3.2, .05, .70), (0, 1.04, 0), "court_oak", .010, X), .6), b((3.1, .94, .03), (0, .54, .26), "works_blue", .003, X), b((3.1, .08, .06), (0, .05, .24), "works_dark", .003)]
    for x in (-1.56, -.52, .52, 1.56): out.append(b((.04, .98, .56), (x, .51, 0), "works_blue", .003))
    for k in range(6): out.append(b((.44, .80, .008), (-1.30+.52*k, .56, .279), "works_blue", .004))
    for i in range(3):
        for j in range(5): out += [b((.96, .16, .02), (-1.04+1.04*i, .94-.178*j, -.27), "works_white", 0), b((.24, .014, .02), (-1.04+1.04*i, .97-.178*j, -.286), "works_metal", .003)]
    out += [b((.30, .03, .40), (-.9, 1.08, .06), "ctrl_blue", .003), b((.56, .012, .38), (.0, 1.071, .05), "suit_shell", .002), b((.008, .014, .38), (0, 1.073, .05), "suit_dark", 0), bar((.10, 1.085, .16), (.24, 1.085, .10), .004, "works_dark", 6), lathe([(0, 0), (.05, 0), (.05, .01), (.038, .03), (.012, .048), (0, .052)], "brass", 16).move(.45, 1.065, .16)]
    for k in range(3): out += [b((.30, .05, .40), (.80+.33*k, 1.09, .0), ("suit_dark", "court_red", "works_yellow")[k], .008)]+[cyl((.72+.33*k+.06*j, 1.11, -.05+.05*(j % 2)), (.72+.33*k+.06*j, 1.11, .12), .012, "works_metal", sides=6) for j in range(4)]
    return out, {"reach": .4}

@prop
def works_drawing():
    """A drawing stood on a sloping board under a lamp, rolled ones in the rack beneath."""
    out = []
    for s in (-1, 1): out += [beam((s*.62, .02, .30), (s*.62, 1.02, -.02), .05, "court_oak"), beam((s*.62, .02, -.34), (s*.62, 1.10, -.10), .05, "court_oak"), beam((s*.62, .30, .24), (s*.62, .30, -.30), .04, "court_oak")]
    face = [refine(b((1.5, .025, .98), (0, 0, 0), "court_oak", .006, X), .5), b((1.18, .002, .80), (0, .014, -.03), "suit_shell", 0), b((1.5, .03, .04), (0, .02, .47), "court_oak", .004)]
    for x0, z0, x1, z1 in ((-.55, -.38, .55, -.38), (-.55, .33, .55, .33), (-.55, -.38, -.55, .33), (.55, -.38, .55, .33), (.25, .20, .55, .20), (.25, .20, .25, .33), (-.40, .0, .40, .0)): face.append(b((abs(x1-x0)+.004, .001, abs(z1-z0)+.004), ((x0+x1)/2, .0155, (z0+z1)/2), "suit_dark", 0))
    face += [ring((-.22, .0155, 0), Y, .17, .001, .005, "suit_dark", 28), ring((-.22, .0155, 0), Y, .09, .001, .004, "suit_dark", 22), b((.28, .001, .005), (.24, .0155, -.12), "suit_dark", 0), b((.28, .001, .005), (.24, .0155, .10), "suit_dark", 0), b((.005, .001, .22), (.10, .0155, -.01), "suit_dark", 0), b((.005, .001, .22), (.38, .0155, -.01), "suit_dark", 0)]
    out += [p.turn(16, X).move(0, 1.07, -.04) for p in face]
    for k in range(5): out.append(cyl((-.60, .335+.0*k, -.20+.09*k), (.62-.05*k, .335, -.20+.09*k), .034, "suit_shell", sides=10))
    return out+[q.move(0, .26, 0) for q in desk_lamp((.66, .93, -.34), -20, .40)], {"reach": .4}

# ---- the payload hall

def prism(n, r, y0, y1, mat, bevel=.0, turn=0.):
    return slab([(r*math.cos(TAU*k/n+turn), r*math.sin(TAU*k/n+turn)) for k in range(n)], y1-y0, mat, bevel, 1).move(y=(y0+y1)/2)

@prop
def works_probe():
    """A deep-space probe on its turning stand, 4.4 m to the rim of its dish: a ten-sided body wrapped in foil with louvres and a hatch off,
    a dish 3.4 m across, its cameras on one boom and its power source on the other, both folded."""
    F, M, W = "works_foil", "works_metal", "works_white"; y0 = 1.55; out = []
    # The stand: a ring on a column that turns, four feet, a wheel to turn it by.
    out += [hoop(.86, .16, .10, "works_blue", (0, y0-.10, 0), sides=32, through=True), cyl((0, .22, 0), (0, y0-.3, 0), .16, "works_blue", sides=18), cyl((0, y0-.34, 0), (0, y0-.24, 0), .30, "works_blue", sides=20)]
    for k in range(4):
        a = TAU*(k+.5)/4; c, s_ = math.cos(a), math.sin(a)
        out += [beam((.1*c, .20, .1*s_), (1.15*c, .12, 1.15*s_), .12, "works_blue"), beam((.12*c, .95, .12*s_), (.95*c, .16, .95*s_), .06, "works_blue"), cyl((1.12*c, 0, 1.12*s_), (1.12*c, .10, 1.12*s_), .08, "court_rubber", sides=12), beam((.24*c, y0-.28, .24*s_), (.80*c, y0-.13, .80*s_), .07, "works_blue")]
    out += wheel((0, .95, .22), Z, .16, M)
    # The body.
    out += [prism(10, .92, y0, y0+.52, F, .012), prism(10, .95, y0-.05, y0+.0, M), prism(10, .95, y0+.52, y0+.56, M)]
    for k in range(10):
        a = TAU*(k+.5)/10; r = .92*math.cos(math.pi/10); at = lambda y, d=0.: (r+d)*math.cos(a); turn = -math.degrees(a)+90
        P = lambda part: part.turn(turn).move((r+.0)*math.cos(a), y0+.26, (r+.0)*math.sin(a))
        if k in (2, 5, 8):
            out.append(P(b((.44, .38, .02), (0, 0, .008), M, .003)))
            for j in range(8): out.append(P(b((.40, .034, .008), (0, -.155+.044*j, .026), W, 0).turn(-18, X, (0, -.155+.044*j, .026))))
        elif k == 3:
            # The hatch that is off: boards and their plugs.
            out.append(P(b((.46, .40, .02), (0, 0, .004), "suit_dark", .002)))
            for j in range(6): out += [P(b((.026, .32, .05), (-.17+.068*j, 0, .02), "works_green", 0)), P(b((.020, .10, .03), (-.17+.068*j, .06, .05), M, 0))]
            for j in range(3): out.append(P(sweep([(-.17+.136*j, -.08, .05), (-.12+.136*j, -.15, .10), (-.05+.12*j, -.05, .05)], hexed(.008, 5), ("court_red", W, "works_yellow")[j])))
        else: out += [P(b((.30, .22, .03), (0, .02, .012), W if k % 4 == 0 else F, .006))]
    # The dish on its struts, the feed over it.
    dish = [(.10, 0)]+[(1.70*t, .42*t*t) for t in (.15, .35, .55, .75, .9, 1.)]; back = [(1.70*t, .42*t*t-.03) for t in (1., .75, .5, .2)]
    out.append(lathe(dish+back, W, 44).move(y=y0+.95)); out += [hoop(1.715, .03, .05, W, (0, y0+1.36, 0), sides=44), cyl((0, y0+.56, 0), (0, y0+.98, 0), .34, W, sides=24)]
    for k in range(6): a = TAU*k/6; out.append(bar((.80*math.cos(a), y0+.55, .80*math.sin(a)), (1.05*math.cos(a+.25), y0+1.08, 1.05*math.sin(a+.25)), .018, M, 6))
    for k in range(3): a = TAU*(k+.3)/3; out.append(bar((1.18*math.cos(a), y0+1.16, 1.18*math.sin(a)), (.10*math.cos(a), y0+2.12, .10*math.sin(a)), .016, W, 6))
    out += [lathe([(0, 0), (.20, .03), (.22, .06), (.10, .10), (0, .11)], W, 24).move(y=y0+2.10), cyl((0, y0+.98, 0), (0, y0+1.36, 0), .07, M, end=.10, sides=16)]
    # The booms: a truss with cameras on a turret, and three finned cans that make heat into power.
    for z in (-.12, .12): out += [bar((.80, y0+.30+z, z), (2.05, y0+.42+z*.8, z), .014, M, 6)]
    for j in range(5): x = .85+.24*j; out.append(bar((x, y0+.20+.03*j, -.12), (x+.24, y0+.44+.03*j, .12), .008, M, 5))
    out += [b((.30, .30, .34), (2.15, y0+.42, 0), F, .03), cyl((2.20, y0+.46, .10), (2.20, y0+.46, .52), .11, W, sides=20), cyl((2.20, y0+.46, .50), (2.20, y0+.46, .525), .085, "van_glass", sides=18), cyl((2.12, y0+.22, .12), (2.12, y0+.22, .40), .06, "suit_dark", sides=14), b((.16, .22, .20), (2.34, y0+.40, -.12), M, .01)]
    for j in range(3):
        x = -1.20-.40*j; out += [cyl((x-.18, y0+.26, 0), (x+.18, y0+.26, 0), .13, "suit_dark", sides=16)]
        for k in range(6): a = TAU*k/6; out.append(b((.34, .11, .008), (x, y0+.26+.17*math.sin(a), .17*math.cos(a)), "suit_dark", 0).turn(math.degrees(-a)+90, X, (x, y0+.26+.17*math.sin(a), .17*math.cos(a))))
    out += [bar((-.85, y0+.26, 0), (-2.2, y0+.26, 0), .03, M, 8), bar((0, y0+.2, -.9), (0, y0+.2, -2.0), .012, W, 6)]
    for s in (-1, 1): out += [b((.10, .08, .10), (s*.60, y0-.02, .74), M, .006)]+[lathe([(.012, 0), (.030, .05), (.026, .05), (.008, 0)], "works_nozzle", 10).turn(90*s, Z).move(s*(.65+.0), y0-.02, .70+.08*k) for k in range(2)]
    return out, {"reach": .5, "rays": 32}

@prop
def works_rover():
    """A six-wheeled rover up on stands with its near middle wheel off: a warm box under a flat deck, cameras on a mast, a finned can behind that keeps it warm."""
    M, W = "works_metal", "works_white"; out = []; y = 1.05
    out += [b((1.62, .46, 1.10), (0, y, 0), W, .03), b((1.86, .04, 1.30), (0, y+.26, 0), W, .008), b((1.50, .30, .012), (0, y-.02, .556), "works_foil", .004), b((1.50, .30, .012), (0, y-.02, -.556), "works_foil", .004)]
    for x, z, w, h, d, m in ((-.55, .30, .40, .10, .40, "works_foil"), (.15, -.30, .50, .07, .36, M), (.60, .25, .26, .12, .26, W), (-.05, .30, .30, .05, .30, "suit_dark"), (-.62, -.35, .24, .16, .24, M)): out.append(b((w, h, d), (x, y+.28+h/2, z), m, .010))
    # The mast, folded up; its two eyes and the one over them.
    out += [cyl((.70, y+.28, -.42), (.70, y+.40, -.42), .075, M, sides=16), bar((.70, y+.38, -.42), (.70, y+1.06, -.42), .042, W, 14), b((.22, .16, .46), (.72, y+1.18, -.42), W, .02), cyl((.82, y+1.20, -.30), (.87, y+1.20, -.30), .040, "van_glass", sides=16), cyl((.82, y+1.20, -.54), (.87, y+1.20, -.54), .040, "van_glass", sides=16), cyl((.80, y+1.34, -.42), (.88, y+1.34, -.42), .062, "van_glass", sides=18), b((.18, .14, .18), (.72, y+1.33, -.42), M, .012)]
    # The dish that talks home, tilted, and a whip.
    d = lathe([(0, 0), (.10, .005), (.22, .03), (.21, .035), (.10, .012), (0, .008)], W, 24); d.turn(-35, Z).move(-.30, y+.56, -.40); out += [d, bar((-.30, y+.30, -.40), (-.30, y+.56, -.40), .016, M, 8), bar((-.80, y+.28, .45), (-.80, y+1.0, .45), .008, "suit_dark", 5)]
    # The can behind.
    out += [cyl((-1.02, y+.05, 0), (-1.62, y+.32, 0), .15, "suit_dark", sides=18)]
    for k in range(8): a = TAU*k/8; q = b((.56, .13, .010), (0, .19, 0), W, 0).turn(math.degrees(a), X).turn(-24, Z).move(-1.32, y+.185, 0); out.append(q)
    for s in (-1, 1):
        z = s*.80
        # Rocker and bogie, and a wheel at each end of them but one.
        out += [beam((.02, y+.02, s*.60), (.98, y-.30, z), .075, M), beam((.02, y+.02, s*.60), (-.58, y-.18, z), .075, M), beam((-.58, y-.18, z), (-1.02, y-.42, z), .065, M), beam((-.58, y-.18, z), (-.10, y-.42, z), .065, M), cyl((0, y+.02, s*.55), (0, y+.02, s*.68), .06, M, sides=14)]
        for x in (.98, -.10, -1.02):
            wy = .60
            out += [bar((x, y-.35, z), (x, wy, z), .030, M, 8), bar((x, wy, z-.02*s), (x, wy, s*1.16), .028, M, 10)]
            if s > 0 and x == -.10: out += [cyl((x, wy, z+.10), (x, wy, z+.14), .09, M, sides=16)]; continue
            tyre = lathe([(.245, -.19), (.255, -.18), (.262, 0), (.255, .18), (.245, .19), (.235, .18), (.24, 0), (.235, -.18), (.245, -.19)], "works_metal", 26).turn(90, X).move(x, wy, s*1.06); out.append(tyre)
            for k in range(12): a = TAU*k/12; out.append(b((.014, .014, .37), (.262, 0, 0), M, 0).turn(math.degrees(a), Z).move(x, wy, s*1.06))
            for k in range(5): a = TAU*k/5; out.append(sweep([(x+.05*math.cos(a), wy+.05*math.sin(a), s*1.06), (x+.16*math.cos(a+.5), wy+.16*math.sin(a+.5), s*1.08), (x+.236*math.cos(a+.6), wy+.236*math.sin(a+.6), s*1.06)], [(-.015, -.003), (.015, -.003), (.015, .003), (-.015, .003)], M))
            out.append(cyl((x, wy, s*1.0), (x, wy, s*1.14), .055, M, sides=14))
    # Stands at the corners of the box, and the wheel that is off, on a cloth on the floor.
    for x in (-.60, .60):
        for z in (-.36, .36): out += [b((.16, .80-.04, .16), (x, .40, z), "works_blue", .006), b((.30, .02, .30), (x, .01, z), "works_blue", .004), b((.18, .03, .18), (x, .80, z), "court_rubber", .003)]
    out += [b((.85, .004, .70), (-.35, .002, 1.75), "works_rag", 0).turn(8, Y, (-.35, 0, 1.75)), lathe([(.245, 0), (.262, .19), (.245, .38), (.235, .37), (.24, .19), (.235, .01), (.245, 0)], M, 26).move(-.40, .006, 1.75), cyl((-.02, .006, 1.62), (-.02, .06, 1.62), .05, M, sides=12)]
    return out, {"reach": .5, "rays": 32}

@prop
def works_lab():
    """An electronics bench 2.4 m long: instruments on a shelf at eye height, a board under a lens, reels, leads on hooks, tea."""
    W, S = "works_white", "court_steel"; out = [b((2.4, .045, .80), (0, .765, 0), "ctrl_top", .008, X), b((2.4, .03, .32), (0, 1.24, -.22), W, .006, X), b((2.36, .30, .015), (0, .60, -.36), W, .003, X)]
    for x in (-1.16, 1.16): out += [b((.05, .74, .70), (x, .37, 0), W, .006), b((.04, .50, .04), (x, 1.01, -.35), W, .003), b((.04, .50, .04), (x, 1.50, -.35), W, .003)]
    out += [b((2.36, .03, .05), (0, 1.74, -.35), W, .003), b((2.0, .02, .09), (0, 1.73, -.26), W, .004), b((1.9, .005, .05), (0, 1.718, -.26), "lamp", 0)]
    def unit(x, w, h, d, m, face):
        out.append(b((w, h, d), (x, 1.256+h/2, -.23), m, .010)); z = -.23+d/2+.003
        for kind, cx, cy, cw, ch in face:
            X_, Y_ = x+cx, 1.256+cy
            if kind == "s": out.extend([b((cw+.02, ch+.02, .006), (X_, Y_, z), "suit_dark", .002), quad(cw, ch, (X_, Y_, z+.0042), "works_scope")])
            elif kind == "k":
                for j in range(int(ch)): out.append(cyl((X_+cw*j, Y_, z), (X_+cw*j, Y_, z+.02), .013, "suit_dark", sides=10))
            else:
                for j in range(int(ch)): out.append(cyl((X_+cw*j, Y_, z), (X_+cw*j, Y_, z+.016), .009, ("court_red", "suit_dark", "works_yellow")[j % 3], sides=8))
    unit(-.86, .42, .24, .28, W, (("s", -.06, .14, .22, .15), ("k", .10, .18, .05, 2), ("k", .10, .12, .05, 2), ("p", -.12, .03, .07, 4)))
    unit(-.38, .36, .15, .28, "suit_case", (("s", -.09, .09, .12, .06), ("k", .04, .09, .06, 2), ("p", -.10, .03, .06, 4)))
    unit(-.38+.0, .36, .001, .28, "suit_case", ())
    unit(.16, .50, .20, .28, "suit_dark", (("s", -.12, .12, .20, .10), ("k", .06, .14, .055, 3), ("k", .06, .07, .055, 3)))
    unit(.80, .34, .26, .26, W, (("s", 0, .17, .20, .12), ("k", -.10, .06, .066, 4)))
    # Leads on a comb, and what is being worked on: a board in a clamp under a lens with a ring of light.
    for k in range(7): out.append(sweep([(1.02+.02*k, 1.60, -.33), (1.02+.02*k+.01, 1.35-.02*(k % 3), -.31), (1.03+.02*k, 1.58, -.30)], hexed(.004, 4), ("court_red", "suit_dark", "works_yellow", "works_blue")[k % 4]))
    out += [b((.70, .004, .46), (-.10, .790, .12), "works_blue", .001), b((.26, .008, .18), (-.10, .84, .10), "works_green", .001), b((.05, .05, .03), (-.24, .815, .10), S, .003), b((.05, .05, .03), (.04, .815, .10), S, .003)]
    r = random.Random(9)
    for k in range(16): out.append(b((r.uniform(.012, .035), .008, r.uniform(.010, .03)), (-.10+r.uniform(-.11, .11), .848, .10+r.uniform(-.07, .07)), ("suit_dark", "suit_dark", S)[k % 3], 0))
    out += [cyl((.42, .79, -.20), (.42, .82, -.20), .06, "suit_dark", sides=14), sweep(bend([(.42, .82, -.20), (.42, 1.18, -.10), (.02, 1.14, .10)], .08, 3), hexed(.012, 6), S), ring((-.08, 1.12, .12), (0, .97, .25), .095, .03, .025, W, 20), ring((-.08, 1.108, .117), (0, .97, .25), .085, .006, .012, "lamp", 18), cyl((-.08, 1.117, .119), (-.08, 1.121, .120), .070, "van_glass", sides=18)]
    out += [b((.16, .05, .10), (.56, .81, .16), "suit_dark", .006), sweep([(.56, .84, .16), (.60, .94, .20), (.50, .84, .30), (.40, .80, .30)], hexed(.005, 5), "suit_dark"), cyl((.40, .80, .30), (.30, .81, .26), .010, "works_blue", sides=8)]
    for k in range(4): out.append(lathe([(.012, 0), (.035, 0), (.035, .004), (.022, .006), (.022, .028), (.035, .030), (.035, .034), (.012, .034), (.012, 0)], ("court_red", "suit_shell", "works_yellow", "works_blue")[k], 14).move(.80+.08*k, .788, .05+.03*(k % 2)))
    return out+[q.move(0, .030, 0) for q in mug(-.92, .20, "suit_shell")+sheet(-.60, .20, 6)+binder(.86, .24, -8, "ctrl_blue", .03)], {"reach": .4}

@prop
def works_gown():
    """Where one dresses for the clean room: a bench to swing the feet over, white suits on hooks behind it, boots under them, overshoes in a bin."""
    W = "works_white"; out = [b((3.6, .05, .36), (0, .45, .55), "court_steel", .008, X)]
    for x in (-1.6, 0, 1.6): out.append(b((.05, .43, .32), (x, .215, .55), "court_steel", .004))
    out += [b((3.6, 2.3, .03), (0, 1.15, -.42), W, .003, X), b((3.6, .025, .34), (0, 2.0, -.25), W, .004, X), bar((-1.75, 1.86, -.22), (1.75, 1.86, -.22), .014, "court_steel", 10), b((3.6, .025, .34), (0, .12, -.25), "court_steel", .004, X)]
    r = random.Random(33)
    for i in range(7):
        x = -1.45+.42*i+r.uniform(-.03, .03)
        if i == 4: continue
        rows = [oval(1.80-t*1.34, rx, rz, x, -.22, 12, 2.2) for t, rx, rz in ((0, .02, .03), (.03, .06, .13), (.07, .08, .19), (.35, .08, .17), (.55, .07, .15), (.75, .08, .16), (1., .06, .13))]
        out += [loft(rows, "suit_cloth").turn(r.uniform(-12, 12), Y, (x, 0, -.22)), sweep(bend([(x, 1.80, -.22), (x, 1.88, -.22), (x+.02, 1.89, -.20)], .01, 2), hexed(.004, 4), "court_steel"), sweep([(x, 1.70, -.06), (x+.01, 1.58, -.02), (x+.02, 1.42, .0), (x+.01, 1.26, .0), (x, 1.12, -.02)], hexed(.046, 7), "suit_cloth", scale=lambda t: 1.05-.25*t)]
        for s in (-1, 1): out.append(cushion((.09, .16, .26), (x+s*.055, .21, -.25), "suit_cloth", puff=.01, round_=.03, cuts=1))
    out += [b((.36, .34, .30), (1.55, .64, .55), W, .008), b((.30, .02, .24), (1.55, .815, .55), "works_blue", .006)]+[b((.30, .16, .20), (-1.5+.36*k, 2.095, -.25), ("suit_shell", "works_blue", "suit_shell")[k % 3], .008) for k in range(6)]
    return out+[lump((.22, .08, .30), (-.55, .515, .55), "suit_cloth", 8, .012, .03, 2)], {"reach": .4}

# ---- the hangar

def airfoil(chord, thick, n=9):
    """An aerofoil's outline from its trailing edge over the top and back, as (x behind the nose, y)."""
    f = lambda u: thick*5*chord*(.2969*math.sqrt(u)-.126*u-.3516*u*u+.2843*u**3-.1036*u**4)
    us = [.5*(1+math.cos(math.pi*k/n)) for k in range(n+1)]
    return [(chord*u, f(u)*1.15) for u in us]+[(chord*u, -f(u)*.75) for u in us[::-1][1:-1]]

def wing(stations, mat, thick=.13):
    """A wing panel through stations of (span, nose z, chord, height): the nose toward -z."""
    return loft([[(x, h+y, z+c) for c, y in airfoil(ch, thick)] for x, z, ch, h in stations], mat, smooth=50.)

def body(rows, mat, sides=20):
    """A fuselage through rows of (z, half width, half height, middle height, squareness)."""
    out = []
    for z, w, h, y, p in rows:
        ring_ = []
        for k in range(sides):
            c, s = math.cos(TAU*k/sides), math.sin(TAU*k/sides); ring_.append((w*math.copysign(abs(c)**(2/p), c), y+h*math.copysign(abs(s)**(2/p), s), z))
        out.append(ring_)
    return loft(out, mat, smooth=60.)

@prop
def works_plane():
    """A two-seat light aircraft in for its yearly check, nose toward -z, 9.6 m span: the cowling off its engine, a hatch open behind the seats, a bung in the air intake."""
    W, R, M = "works_gloss", "works_ember", "works_metal"; out = []; y = 1.18
    out.append(body([(-2.02, .36, .30, y-.02, 2.6), (-1.5, .46, .40, y, 2.8), (-.8, .54, .52, y+.05, 3.), (.2, .55, .56, y+.08, 2.8), (1.2, .44, .46, y+.10, 2.5), (2.6, .24, .27, y+.18, 2.2), (4.3, .08, .13, y+.27, 2.)], W, 20))
    # A band of colour along each side, the glass, its frames.
    for s in (-1, 1): out.append(loft([[(s*(w+.006), yy-.05, z), (s*(w+.006), yy+.05, z), (s*(w-.02), yy+.05, z), (s*(w-.02), yy-.05, z)] for z, w, yy in ((-1.5, .46, y), (-.8, .54, y+.05), (.2, .55, y+.08), (1.2, .44, y+.10), (2.6, .24, y+.18), (4.1, .10, y+.26))], R))
    out.append(body([(-1.02, .30, .06, y+.50, 2.2), (-.70, .46, .34, y+.50, 2.4), (-.2, .49, .50, y+.52, 2.4), (.5, .46, .48, y+.52, 2.4), (1.1, .34, .30, y+.48, 2.3), (1.7, .16, .10, y+.44, 2.2)], "van_glass", 20))
    for z, w, h in ((-.42, .487, .455), (.62, .452, .465)): out.append(sweep([((w+.006)*math.cos(math.pi*k/10), y+.52+(h+.006)*math.sin(math.pi*k/10), z) for k in range(11)], [(-.03, -.006), (.03, -.006), (.03, .008), (-.03, .008)], W))
    # The engine: a flat four on its mount, finned cylinders, pipes, plugs' leads.
    out += [b((.30, .28, .62), (0, y-.02, -2.42), M, .04)]
    for s in (-1, 1):
        for z in (-2.60, -2.28):
            out.append(cyl((s*.14, y, z), (s*.46, y, z), .085, "works_iron", sides=14))
            for k in range(5): out.append(cyl((s*(.20+.05*k), y, z), (s*(.215+.05*k), y, z), .12, M, sides=14))
            out += [sweep(bend([(s*.40, y-.08, z), (s*.38, y-.26, z), (s*.12, y-.34, z+.35)], .10, 3), hexed(.028, 7), "works_copper"), sweep([(s*.46, y+.03, z), (s*.44, y+.20, z+.06), (s*.10, y+.22, -2.30)], hexed(.007, 4), "court_red")]
        for q in (.22, -.20): out.append(bar((s*.12, y+q*.5, -2.16), (s*.30, y+q, -1.98), .016, M, 6))
    out += [cyl((0, y, -2.73), (0, y, -2.86), .07, M, sides=14), lathe([(0, .34), (.05, .32), (.12, .20), (.155, 0), (.155, -.03), (0, -.03)], W, 20).turn(-90, X).move(0, y, -2.88)]
    for s in (-1, 1): out.append(loft([[(s*r, y+c*math.cos(t)*k, -2.90+c*math.sin(t)*k+.012*q) for k, q in ((-1, 0), (0, 1), (1, 0), (0, -1))] for r, c, t in ((.12, .05, .9), (.30, .085, .65), (.60, .080, .42), (.86, .055, .30), (.93, .02, .28))], "suit_dark", smooth=60.))
    # Wings low on the body, flaps let down a little, a lamp at each tip.
    for s in (-1, 1):
        w = wing([(s*.40, -.95, 1.55, y-.34), (s*2.4, -.80, 1.32, y-.24), (s*4.55, -.62, 1.05, y-.12), (s*4.80, -.45, .70, y-.10)], W); out.append(w)
        out += [loft([[(s*x, h+.012+(.0 if k else 0), z0+c) for c, k in ((0, 0), (.30, 1))]+[(s*x, h+.004, z0+c) for c in (.30, 0)] for x, z0, h in ((2.9, .20, y-.21), (4.4, .10, y-.125))], R), b((.10, .05, .16), (s*4.84, y-.10, -.12), "court_red" if s < 0 else "court_go", .015)]
        out += [bar((s*1.35, y-.36, -.40), (s*1.42, .34, -.28), .040, M, 10), cyl((s*1.36, .20, -.28), (s*1.50, .20, -.28), .20, "van_tyre", sides=20), cyl((s*1.35, .20, -.28), (s*1.51, .20, -.28), .09, M, sides=14), b((.10, .28, .42), (s*1.43, .40, -.28), W, .06), b((.10, .08, .20), (s*1.56, .04, -.48), "works_yellow", .01), b((.10, .08, .20), (s*1.56, .04, -.08), "works_yellow", .01)]
    out += [wing([(s*.05, 3.55, .86, y+.30), (s*1.55, 3.72, .60, y+.32)], W, .09) for s in (-1, 1)]
    fin = loft([[(yy2, h, z+c) for c, yy2 in ((0, 0), (.35*ch, .045), (ch, .0), (.35*ch, -.045))] for h, z, ch in ((y+.36, 3.25, 1.15), (y+.90, 3.65, .84), (y+1.42, 3.98, .55))], W, smooth=50.); out.append(fin)
    out.append(loft([[(yy2, h, z+c) for c, yy2 in ((0, .034), (.22, .02), (.22, -.02), (0, -.034))] for h, z in ((y+.95, 4.06), (y+1.25, 4.22))], R))
    out += [bar((0, y-.30, -1.75), (0, .24, -1.86), .032, M, 10), cyl((-.06, .17, -1.86), (.06, .17, -1.86), .17, "van_tyre", sides=18), cyl((-.065, .17, -1.86), (.065, .17, -1.86), .08, M, sides=12)]
    # The hatch, hanging by its strap, and the dark behind it.
    out += [b((.02, .32, .50), (.462, y+.12, 1.02), "suit_dark", 0).turn(8, Y, (.462, 0, 1.02)), b((.018, .32, .50), (.62, y-.13, 1.02), W, .004).turn(-64, Z, (.47, y-.05, 1.02))]
    return out, {"reach": .7, "rays": 32}

@prop
def works_cowl():
    """The two halves of an engine cowling on a padded trestle."""
    out = []
    for s in (-1, 1): out += [beam((s*.55, .02, .30), (s*.55, .74, 0), .045, "court_oak"), beam((s*.55, .02, -.30), (s*.55, .74, 0), .045, "court_oak")]
    out += [b((1.3, .08, .10), (0, .76, 0), "court_oak", .01, X), b((1.3, .03, .12), (0, .81, 0), "works_rag", .01)]
    for s, z in ((1, .05), (-1, -.36)): out.append(loft([[(x, .83+r*math.sin(math.pi*k/9), z+r*.9*math.cos(math.pi*k/9)) for k in range(10)]+[(x, .83+(r-.012)*math.sin(math.pi*k/9), z+(r-.012)*.9*math.cos(math.pi*k/9)) for k in range(9, -1, -1)] for x, r in ((-.45, .22), (0, .27), (.45, .30))], "works_gloss"))
    return out, {"reach": .4}

@prop
def works_glider():
    """A sailplane rigged for flying, nose toward -z, 15 m from tip to tip, one wing down on its wheel, its canopy up."""
    W = "works_gloss"; out = []; y = .86
    out.append(body([(-2.55, .03, .03, y-.10, 2.), (-2.3, .15, .16, y-.06, 2.), (-1.7, .27, .30, y-.02, 2.1), (-.9, .31, .39, y+.02, 2.2), (.0, .28, .36, y+.05, 2.2), (.8, .15, .20, y+.10, 2.), (1.8, .09, .11, y+.13, 2.), (4.1, .055, .075, y+.18, 2.)], W, 18))
    can = body([(-1.86, .14, .05, y+.22, 2.), (-1.5, .235, .17, y+.24, 2.), (-1.0, .27, .24, y+.27, 2.), (-.55, .24, .20, y+.29, 2.), (-.36, .16, .09, y+.30, 2.)], "van_glass", 16); out.append(can.turn(-52, Z, (-.27, y+.24, 0)))
    out += [body([(-1.80, .13, .03, y+.21, 2.), (-1.0, .25, .05, y+.27, 2.), (-.40, .16, .03, y+.29, 2.)], "suit_dark", 14), cushion((.36, .10, .60), (0, y+.32, -.86), "ctrl_seat", puff=.01, round_=.04, cuts=3).turn(-28, X, (0, y+.32, -.86)), b((.40, .16, .04), (0, y+.36, -1.42), "suit_dark", .02)]
    for k in (-.1, 0, .1): out.append(cyl((k, y+.38, -1.40), (k, y+.38, -1.392), .034, "suit_shell", sides=12))
    roll = .075
    for s in (-1, 1):
        w = wing([(s*.10, -.52, .92, y+.36), (s*3.6, -.44, .78, y+.42), (s*6.4, -.30, .52, y+.52), (s*7.5, -.12, .28, y+.60)], W, .14); w.turn(-math.degrees(roll)*1., Z, (0, y+.36, 0)); out.append(w)
    out.append(loft([[(d, h, z+c) for c, d in ((0, 0), (.3*ch, .035), (ch, 0), (.3*ch, -.035))] for h, z, ch in ((y+.14, 3.45, .95), (y+1.25, 3.70, .62))], W, smooth=50.))
    out += [wing([(s*.0, 3.60, .52, y+1.27), (s*1.35, 3.72, .30, y+1.29)], W, .10) for s in (-1, 1)]
    out += [cyl((-.05, .19, -.30), (.05, .19, -.30), .19, "van_tyre", sides=18), cyl((-.055, .19, -.30), (.055, .19, -.30), .08, "works_metal", sides=12), b((.12, .28, .48), (0, .48, -.30), W, .05), cyl((-.03, .10, 3.95), (.03, .10, 3.95), .10, "van_tyre", sides=14), b((.05, .75, .16), (0, .52, 3.95), W, .02)]
    out += [b((.40, .05, .26), (0, .025, -.62), "works_yellow", .01), b((.40, .05, .26), (0, .025, .02), "works_yellow", .01)]
    return out, {"reach": .6, "rays": 32}

@prop
def works_capsule():
    """A crew capsule under test, 3.9 m across, on a frame .9 m up: its hatch swung open, three panels off with their looms showing, a seal being fitted."""
    out = []; W, M, F = "works_hull", "works_metal", "works_foil"; y0 = 1.0
    out.append(lathe([(0, y0-.32), (.9, y0-.28), (1.6, y0-.14), (1.92, y0+.02), (1.95, y0+.10), (1.93, y0+.18)], "works_ablate", 40))
    out.append(lathe([(1.93, y0+.18), (1.92, y0+.24), (.98, y0+2.55), (.92, y0+2.66), (.66, y0+2.70), (.62, y0+3.02), (0, y0+3.05)], W, 40))
    R = lambda h: 1.92-(h-.24)*.407; lean = math.degrees(math.atan(.407))
    def on(a, h, part, off=.0):
        """Lay a part made facing +z on the cone's side at angle `a`, height `h`."""
        r = R(h)+off; return part.turn(-lean, X).turn(math.degrees(a)).move(r*math.sin(a), y0+h, r*math.cos(a))
    for k in range(12): a = TAU*(k+.5)/12; out.append(on(a, 1.38, b((.02, 2.36, .004), (0, 0, 0), "suit_dark", 0), .003))
    for h in (.62, 1.40, 2.05): out.append(hoop(R(h)+.004, .02, .016, "suit_dark", (0, y0+h, 0), sides=40))
    # The hatch: a frame, the dark of the cabin, the door on its hinge.
    out += [on(0, 1.30, slab(rounded(.80, .86, .14, 4), .05, M, .004, 1, "xy"), .0), on(0, 1.30, slab(rounded(.70, .76, .11, 4), .06, "suit_dark", 0, 1, "xy"), .0), on(0, 1.30, b((.22, .10, .02), (0, -.12, 0), "ctrl_seat", .01), .032)]
    door = [slab(rounded(.74, .80, .12, 4), .07, W, .006, 1, "xy"), slab(rounded(.60, .66, .10, 4), .02, M, .003, 1, "xy").move(z=-.045), slab(rounded(.26, .26, .08, 4), .08, "van_glass", 0, 1, "xy").move(y=.12)]+[bar((-.2, -.2, -.06), (.2, -.2, -.06), .014, "works_yellow", 6)]
    for q in door: out.append(q.move(.37, 0, 0).turn(100, Y).turn(-lean, X).move(.40, y0+1.30, R(1.30)+.03))
    # Two round windows and the panels that are off.
    for a in (-.62, .72): out += [on(a, 1.66, ring((0, 0, 0), Z, .17, .05, .05, M, 22), .0), on(a, 1.66, cyl((0, 0, -.01), (0, 0, .012), .13, "van_glass", sides=20), .0)]
    r = random.Random(12)
    for a, h, w, t in ((-1.25, 1.0, .62, .56), (1.45, .90, .70, .60), (2.6, 1.2, .52, .70)):
        out += [on(a, h, b((w, t, .02), (0, 0, 0), "suit_dark", .002), .004), on(a, h, b((w+.05, t+.05, .012), (0, 0, 0), M, .003), .0)]
        for k in range(4): out.append(on(a, h, b((w*.2, t*r.uniform(.3, .8), .06), (-w*.36+w*.24*k, r.uniform(-.04, .04), .02), ("works_green", M, "suit_case", F)[k], .004), .0))
        for k in range(3): out.append(on(a, h, sweep([(-w*.4, -t*.3+t*.3*k, .05), (-w*.1, -t*.38+t*.3*k, .09), (w*.2, -t*.2+t*.28*k, .06), (w*.42, -t*.3+t*.3*k, .04)], hexed(.010, 5), ("court_red", "suit_shell", "works_yellow")[k]), .0))
    for k in range(4):
        a = TAU*(k+.5)/4
        for j in (-1, 1): out.append(on(a, .42, cyl((j*.09, 0, -.02), (j*.09, 0, .03), .045, "works_nozzle", end=.06, sides=12), .0))
    out += [lathe([(.62, y0+3.0), (.72, y0+3.02), (.72, y0+3.10), (.55, y0+3.14), (.50, y0+3.10), (.50, y0+3.0)], M, 32)]
    # The frame it sits in, on castors.
    out += [hoop(1.86, .20, .16, "works_blue", (0, y0-.06, 0), sides=34, through=True), hoop(1.86, .16, .10, "works_blue", (0, .26, 0), sides=34, through=True)]
    for k in range(6): a = TAU*k/6; out += [beam((1.76*math.cos(a), .24, 1.76*math.sin(a)), (1.76*math.cos(a), y0-.1, 1.76*math.sin(a)), .10, "works_blue"), cyl((1.76*math.cos(a)-.04, .10, 1.76*math.sin(a)), (1.76*math.cos(a)+.04, .10, 1.76*math.sin(a)), .10, "court_rubber", sides=14)]
    return out, {"reach": .6, "rays": 32}

# ---- the canteen

O, C_ = "court_oak", "works_china"

def plate(x, z, y, food=None, r=.13):
    out = [lathe([(r*.62, 0), (r, .018), (r, .022), (r*.62, .006), (0, .006)], C_, 16).move(x, y, z)]
    if food: out.append(lump((r*.95, .026, r*.75), (x, y+.018, z), food, 33*x*7, .012, .012, 2))
    return out

def glass_(x, z, y, h=.11): return [lathe([(0, 0), (.028, 0), (.034, h), (.031, h), (.026, .008), (0, .008)], "works_glassy", 12).move(x, y, z)]

def diner(laid):
    out = [refine(b((1.8, .034, .82), (0, .735, 0), O, .012, X), .5)]
    for x in (-.78, .78):
        for z in (-.31, .31): out.append(beam((x, .0, z*1.12), (x*.95, .72, z), .045, O))
        out.append(b((.05, .06, .62), (x*.95, .688, 0), O, .006, Z))
    out.append(b((1.5, .06, .025), (0, .688, 0), O, .006, X))
    out += [lathe([(0, 0), (.04, 0), (.05, .05), (.035, .11), (.025, .15), (.03, .16), (.022, .15), (0, .02)], ("works_blue", C_)[laid % 2], 14).move(.05, .752, 0)]
    r = random.Random(laid)
    for k in range(5): a = r.uniform(0, TAU); q = Vector((.05+.07*math.cos(a), 1.02+.05*r.random(), .07*math.sin(a))); out += [bar((.05, .90, 0), tuple(q), .002, "works_greens", 4), lathe([(0, 0), (.018, .004), (.026, .012), (0, .016)], ("works_ember", "works_yellow", "suit_shell")[k % 3], 8).move(*q)]
    if laid == 1:
        for x in (-.45, .45):
            for s in (-1, 1):
                out += plate(x, s*.24, .752)+glass_(x+.19, s*.12, .752)+[b((.018, .003, .20), (x-.17, .754, s*.24), "works_metal", 0), b((.018, .003, .20), (x+.17, .754, s*.24), "works_metal", 0), b((.09, .008, .16), (x-.23, .756, s*.24), "works_napkin", .003)]
        out += [lathe([(0, 0), (.06, 0), (.065, .14), (.045, .20), (.05, .22), (.044, .22), (.04, .19), (0, .01)], "works_glassy", 16).move(-.12, .752, .05)]
    else:
        out += [b((.42, .018, .31), (-.40, .762, .16), "works_tray", .010)]+plate(-.46, .16, .773, "works_bread")+glass_(-.27, .10, .771)+[b((.018, .003, .19), (-.30, .775, .22), "works_metal", 0), b((.09, .02, .13), (.55, .76, -.18), "ctrl_blue", .003), b((.21, .002, .29), (.42, .753, .16), "suit_shell", 0).turn(12, Y, (.42, 0, .16))]
        out += [q.move(0, -.0065, 0) for q in mug(.20, -.22, "works_ember")]+[lathe([(0, 0), (.03, 0), (.03, .07), (.02, .085), (0, .085)], "suit_shell", 10).move(-.08, .752, -.08), lathe([(0, 0), (.03, 0), (.03, .07), (.02, .085), (0, .085)], "suit_dark", 10).move(-.0, .752, -.11)]
    return out, {"reach": .4}

@prop
def works_diner_a(): return diner(1)
@prop
def works_diner_b(): return diner(2)

@prop
def works_chair():
    """An oak chair with a woven seat, for a table .75 m high. It faces +z."""
    out = [cushion((.42, .035, .40), (0, .445, .0), "works_cane", puff=.004, round_=.014, cuts=3, dish=.012)]
    for s in (-1, 1): out += [beam((s*.19, 0, .19), (s*.18, .44, .17), .034, O), sweep([(s*.19, 0, -.22), (s*.18, .44, -.19), (s*.18, .82, -.27)], [(-.017, -.014), (.017, -.014), (.017, .014), (-.017, .014)], O), beam((s*.187, .22, .18), (s*.187, .22, -.205), .022, O)]
    out += [beam((-.18, .20, .18), (.18, .20, .18), .022, O)]+[sweep([(-.18, y, -.23-(y-.6)*.2), (0, y, -.27-(y-.6)*.2), (.18, y, -.23-(y-.6)*.2)], [(-.008, -h), (.008, -h), (.008, h), (-.008, h)], O, grain=X) for y, h in ((.62, .025), (.78, .045))]
    return out, {"reach": .35}

@prop
def works_servery():
    """The canteen's counter, 5.6 m, whoever is hungry along +z: a rail for trays, dishes kept hot under a glass, salads, bread, and trays to take."""
    out = [refine(b((5.6, .045, .62), (0, .90, -.02), "works_stone", .008, X), .8), b((5.5, .80, .04), (0, .46, .20), O, .003, X), b((5.5, .10, .06), (0, .05, .16), "works_dark", .003)]
    for k in range(38): out.append(b((.10, .74, .018), (-2.70+.146*k, .48, .232), O, .005, Y))
    for x in (-2.78, 2.78): out.append(b((.04, .88, .58), (x, .44, -.02), O, .004, Y))
    for z in (.36, .43, .50): out.append(bar((-2.75, .87, z), (2.75, .87, z), .011, "court_steel", 8))
    for x in (-2.6, -1.3, 0, 1.3, 2.6): out.append(sweep(bend([(x, .80, .22), (x, .84, .40), (x, .855, .53)], .04, 2), hexed(.012, 6), "court_steel"))
    # Hot dishes in their wells, each with its spoon.
    for i, m in enumerate(("works_stew", "works_rice", "works_greens", "works_bread", "works_soup")):
        x = -1.95+.50*i; out += [b((.46, .02, .40), (x, .925, -.04), "court_steel", .006), b((.40, .012, .34), (x, .932, -.04), m, .004), bar((x+.10, .94, .02), (x+.20, 1.06, .20), .006, "court_steel", 6)]
        r = random.Random(40+i)
        if m != "works_soup":
            for k in range(5): out.append(lump((.13, .035, .11), (x-.13+.065*k+r.uniform(-.02, .02), .945, -.04+r.uniform(-.10, .10)), m, r.uniform(0, 90), .010))
    for k in range(4):
        x = .62+.34*k; out.append(lathe([(0, 0), (.07, 0), (.14, .09), (.135, .09), (.066, .008), (0, .008)], C_, 20).move(x, .923, -.05)); r = random.Random(50+k)
        for j in range(4): out.append(lump((.09, .03, .08), (x+r.uniform(-.05, .05), .985+r.uniform(0, .02), -.05+r.uniform(-.05, .05)), ("works_greens", "works_ember", "works_rice", "works_greens")[(k+j) % 4], r.uniform(0, 90), .006, .012))
    out += [b((.52, .07, .34), (2.05, .96, -.03), "works_cane", .02)]+[lump((.13, .07, .09), (1.88+.115*(k % 4), 1.01+.03*(k//4), -.10+.12*(k//2 % 2)), "works_bread", 20*k, .02, .03, 2) for k in range(8)]
    for k in range(9): out.append(b((.42, .012, .31), (2.52, .93+.013*k, -.04), "works_tray", .006))
    # The glass over them on its posts, with a lamp along it.
    for x in (-2.25, .35): out.append(sweep(bend([(x, .92, -.26), (x, 1.38, -.26), (x, 1.40, .10)], .06, 3), hexed(.013, 7), "court_steel"))
    out += [b((2.7, .008, .36), (-.95, 1.415, -.06), "works_glassy", 0), b((2.7, .30, .006), (-.95, 1.25, .13), "works_glassy", 0).turn(-14, X, (-.95, 1.40, .12)), b((2.6, .025, .05), (-.95, 1.39, -.20), "metal", .004), b((2.5, .005, .03), (-.95, 1.375, -.20), "lamp", 0)]
    return out, {"reach": .4}

@prop
def works_brew():
    """The back counter, 3.6 m: a coffee machine, a kettle, cups on their saucers, a cake under a dome, a sink's tap, cupboards under."""
    S = "court_steel"; out = [refine(b((3.6, .04, .60), (0, .92, 0), "works_stone", .006, X), .8), b((3.56, .82, .54), (0, .49, -.02), O, .004, X), b((3.56, .08, .50), (0, .04, -.03), "works_dark", 0)]
    for k in range(6): out += [b((.575, .74, .016), (-1.475+.59*k, .50, .256), O, .004, Y), b((.02, .12, .014), (-1.475+.59*k+(.23 if k % 2 == 0 else -.23), .74, .27), S, .003)]
    out += [b((.72, .36, .46), (-1.1, 1.14, 0), S, .02), b((.74, .05, .48), (-1.1, 1.345, 0), "metal", .008), b((.66, .10, .012), (-1.1, 1.24, .236), "metal", .003), b((.62, .02, .14), (-1.1, .955, .22), "metal", .004)]
    for k in range(2): x = -1.26+.32*k; out += [cyl((x, 1.08, .22), (x, 1.13, .22), .035, S, sides=14), bar((x, 1.10, .24), (x, 1.09, .38), .012, "suit_dark", 8), lathe([(0, 0), (.025, 0), (.035, .06), (.031, .06), (.022, .006), (0, .006)], C_, 14).move(x, .967, .22)]
    for k in range(9): out.append(lathe([(.026, 0), (.038, .062), (.034, .062), (0, .02)], C_, 9).move(-1.36+.085*(k % 7)+.02*(k//7), 1.372+.0*(k//7), -.10+.12*(k//7)))
    out += [lathe([(0, 0), (.09, 0), (.095, .02), (.08, .16), (.05, .20), (0, .205)], S, 20).move(-.42, .94, .02), sweep(bend([(-.35, .98, .02), (-.28, 1.04, .02), (-.25, 1.11, .02)], .03, 2), hexed(.013, 6), S), sweep(bend([(-.50, 1.10, .02), (-.52, 1.20, .02), (-.34, 1.20, .02), (-.35, 1.10, .02)], .04, 3), hexed(.009, 5), "suit_dark")]
    out += [lathe([(0, 0), (.09, 0), (.03, .02), (.025, .08), (.17, .09), (.17, .10), (0, .10)], C_, 24).move(.12, .94, 0), lathe([(0, 0), (.12, 0), (.12, .075), (0, .08)], "works_cake", 22).move(.12, 1.04, 0), lathe([(.145, 0), (.145, .10), (.10, .17), (.02, .19), (.02, .215), (0, .215)], "works_glassy", 22).move(.12, 1.042, 0)]
    out += [b((.40, .012, .32), (1.0, .944, .02), "metal", .003), sweep(bend([(1.0, .94, -.18), (1.0, 1.22, -.18), (1.0, 1.22, .02), (1.0, 1.14, .02)], .07, 4), hexed(.012, 8), S)]
    for k in range(5): out.append(lathe([(0, 0), (.05, 0), (.05, .13), (.035, .15), (0, .155)], ("works_rice", "works_bread", "works_stew", "works_greens", "works_cane")[k], 14).move(.50+.115*(k % 5)*.62, .94, -.16+.06*(k % 2)))
    for k in range(7): out += plate(1.50, .0, .94+.011*k, None, .135)
    return out, {"reach": .4}

@prop
def works_dresser():
    """Two oak shelves on brackets, 3 m long: plates on edge, jugs, a plant, books of recipes. Its back is z = 0 and its lower shelf 1.5 m up."""
    out = []; r = random.Random(61)
    for y in (1.50, 1.90): out.append(refine(b((3.0, .034, .26), (0, y, .13), O, .006, X), .7))
    for x in (-1.2, 0, 1.2): out += [b((.025, .56, .02), (x, 1.68, .012), "court_frame", .003), b((.025, .03, .22), (x, 1.475, .12), "court_frame", .003), b((.025, .03, .22), (x, 1.875, .12), "court_frame", .003)]
    for k in range(9): out.append(lathe([(0, 0), (.08, 0), (.125, .016), (.08, .006), (0, .006)], C_, 14).turn(78, X).move(-1.32+.10*k, 1.64, .05+.004*k))
    for k in range(4): out.append(lathe([(0, 0), (.05, 0), (.07, .07), (.045, .15), (.055, .19), (.048, .19), (0, .02)], ("works_blue", C_, "works_ember", "works_yellow")[k], 16).move(-.20+.20*k, 1.517, .13))
    x = .74
    for k in range(9): w = r.uniform(.022, .045); h = r.uniform(.20, .28); out.append(b((w, h, .19), (x+w/2, 1.517+h/2, .13), ("ctrl_blue", "works_ember", "suit_shell", "works_green", "suit_dark")[k % 5], .003)); x += w+.002
    for k in range(6): out.append(lathe([(0, 0), (.035, 0), (.042, .12), (.038, .12), (0, .01)], "works_glassy", 12).move(-1.3+.11*k, 1.917, .13))
    out += [lathe([(0, 0), (.07, 0), (.09, .12), (.08, .12), (0, .10)], "works_ember", 16).move(.55, 1.917, .13)]+[blades(34, .34, .26, .030, 71, "court_leaf", .05).move(.55, 2.02, .13)]
    return out+crate((.40, .22, .22), (1.1, 1.917, .13), "works_cane", "trim"), {"floor": False, "reach": .3}

@prop
def works_pendant():
    """A lamp of spun metal over a table, 1.35 m under the ceiling its cord hangs from, which is y = 0."""
    return [bar((0, 0, 0), (0, -1.12, 0), .005, "suit_dark", 5), lathe([(.045, 0), (.045, -.025), (0, -.025)], "suit_dark", 14), lathe([(0, -1.10), (.045, -1.11), (.055, -1.16), (.14, -1.21), (.225, -1.33), (.232, -1.35), (.226, -1.35), (.13, -1.225), (0, -1.19)], "works_ember", 28), lathe([(0, -1.30), (.045, -1.27), (.05, -1.24), (.03, -1.20), (0, -1.20)], "lamp", 14)], {"floor": False}

# ---- on the assembly hall's floor

@prop
def works_lift():
    """A scissor lift that two people work from, its basket down."""
    out = [b((2.3, .34, 1.1), (0, .42, 0), "works_yellow", .03)]
    for x in (-.8, .8):
        for z in (-.5, .5): out += [cyl((x, .22, z-.09), (x, .22, z+.09), .22, "van_tyre", sides=20), cyl((x, .22, z-.10), (x, .22, z+.10), .11, "van_rim", sides=14)]
    for k in range(4):
        y = .64+.155*k
        for z in (-.36, .36): out += [beam((-.95, y, z), (.95, y+.15, z), .05, "works_dark", .07), beam((.95, y, z*.86), (-.95, y+.15, z*.86), .05, "works_dark", .07)]
    out += [b((2.34, .08, 1.14), (0, 1.30, 0), "works_yellow", .01), b((2.26, .012, 1.06), (0, 1.345, 0), "court_grating", 0)]
    out += fence([(-1.14, -.54), (1.14, -.54), (1.14, .54), (-1.14, .54), (-1.14, -.54)], "works_yellow", 1.1, 1.05, 1.34, .035)
    return out+[b((.26, .30, .14), (.92, 2.30, .48), "works_dark", .01), cyl((.86, 2.46, .48), (.86, 2.50, .48), .02, "court_red", sides=10), b((.5, .22, .3), (-.6, 1.46, -.25), "court_red", .02), b((.20, .10, .004), (.4, .45, .553), "suit_shell", 0)], {"reach": .5}

@prop
def works_truck():
    """A fork lift, parked with its forks on the floor, a seat and a wheel for its driver. It faces +x."""
    Y_, D = "works_yellow", "works_dark"; out = [b((1.5, .50, 1.05), (-.10, .55, 0), Y_, .06), b((.62, .62, 1.02), (-.66, .86, 0), Y_, .10), b((.5, .08, .95), (.40, .42, 0), D, .02)]
    for x, r in ((.52, .32), (-.62, .26)):
        for z in (-.47, .47): out += [cyl((x, r, z-.10), (x, r, z+.10), r, "van_tyre", sides=22), cyl((x, r, z-.105), (x, r, z+.105), r*.52, "van_rim", sides=16)]
    out += [cushion((.46, .12, .46), (-.28, .96, 0), "suit_vinyl", puff=.01, round_=.04, cuts=3), cushion((.12, .50, .44), (-.52, 1.22, 0), "suit_vinyl", puff=.0, round_=.05, cuts=3), bar((.28, .80, 0), (.12, 1.20, 0), .025, D, 8)]+wheel((.11, 1.21, 0), (-.37, .93, 0), .16, D, False)
    for x, z in ((.34, -.46), (.34, .46), (-.72, -.46), (-.72, .46)): out.append(beam((x, .80, z), (x-.05 if x > 0 else x, 2.10, z*.94), .055, D))
    out += [b((1.22, .04, 1.0), (-.20, 2.12, 0), D, .01)]+[b((.03, .03, .96), (-.7+.2*k, 2.12, 0), Y_, 0) for k in range(6)]
    for z in (-.30, .30): out += [b((.10, 2.0, .08), (.86, 1.08, z), D, .006), b((.08, 1.9, .06), (.94, 1.05, z*.8), "works_iron", .004), b((1.05, .04, .12), (1.52, .05, z*.8), "works_iron", .006), b((.05, .50, .12), (1.01, .28, z*.8), "works_iron", .006)]
    out += [b((.08, .10, .80), (.90, 2.04, 0), D, .006), b((.07, .08, .80), (.95, .30, 0), D, .006), b((.07, .08, .80), (.95, .60, 0), D, .006), bar((.90, .4, 0), (.90, 1.9, 0), .04, "court_steel", 10), lathe([(0, 0), (.05, 0), (.05, .07), (0, .09)], "van_amber", 14).move(-.6, 2.14, 0), cyl((-.97, .95, -.3), (-.985, .95, -.3), .05, "van_tail", sides=12), cyl((-.97, .95, .3), (-.985, .95, .3), .05, "van_tail", sides=12)]
    return out, {"reach": .5}

@prop
def works_crib():
    """A caged store for tools that must not be mislaid, 4 m by 2.4 m by 2.4 m: mesh on a frame, a sliding gate half open, racks inside."""
    out = []; F = "works_blue"
    for x in (-2, 0, 2):
        for z in (-1.2, 1.2): out.append(b((.06, 2.4, .06), (x, 1.2, z), F, .004))
    for y in (.06, 1.2, 2.38):
        for z in (-1.2, 1.2):
            if z > 0 and y < 2: out.append(b((2.0, .05, .05), (-1.0, y, z), F, .003))
            else: out.append(b((4.0, .05, .05), (0, y, z), F, .003))
        for x in (-2, 2): out.append(b((.05, .05, 2.4), (x, y, 0), F, .003))
    def mesh(w, h, at, turn):
        got = []
        for k in range(1, round(w/.16)): got.append(b((.008, h, .008), (-w/2+.16*k, 0, 0), "court_steel", 0))
        for k in range(1, round(h/.16)): got.append(b((w, .008, .008), (0, -h/2+.16*k, 0), "court_steel", 0))
        return [q.turn(turn).move(*at) for q in got]
    out += mesh(2.0, 2.3, (-1.0, 1.22, 1.2), 0)+mesh(4.0, 2.3, (0, 1.22, -1.2), 0)+mesh(2.4, 2.3, (-2, 1.22, 0), 90)+mesh(2.4, 2.3, (2, 1.22, 0), 90)+mesh(1.0, 2.2, (.52, 1.2, 1.28), 0)
    out += [b((1.0, .05, .04), (.52, y, 1.28), F, .003) for y in (.1, 1.2, 2.3)]+[b((.05, 2.24, .04), (.52+s*.5, 1.2, 1.28), F, .003) for s in (-1, 1)]+[b((.70, .36, .012), (-1.0, 1.9, 1.24), "suit_dark", .003)]
    for y in (.4, .9, 1.4, 1.9): out.append(b((3.7, .03, .5), (0, y, -.85), "works_metal", .003, X))
    r = random.Random(18)
    for y in (.4, .9, 1.4):
        x = -1.75
        while x < 1.55: w = r.uniform(.24, .5); h = r.uniform(.14, .32); out.append(b((w, h, .36), (x+w/2, y+.015+h/2, -.86), r.choice(("suit_dark", "court_red", "works_yellow", "works_blue", "suit_case", "works_card")), .008)); x += w+r.uniform(.03, .14)
    return out, {"reach": .4}

@prop
def works_tier():
    """Three broad steps of oak to sit on and look up from, 6 m long, the lowest toward +z."""
    out = []
    for k in range(3):
        y, z = .42*(k+1), .55-.62*k
        for j in range(4): out.append(refine(b((6.0, .035, .145), (0, y-.018, z+.225-.15*j), O, .006, X), 1.))
        out.append(b((5.96, .38, .025), (0, y-.23, z+.27), O, .003, X))
    for s in (-1, 1): out.append(slab([(-1.02, 0), (.84, 0), (.84, .385), (.20, .385), (.20, .805), (-.42, .805), (-.42, 1.225), (-1.02, 1.225)], .04, O, .004, 1, "zy", grain=X).move(x=s*2.985))
    return out+[b((5.9, 1.2, .03), (0, .61, -1.01), O, .003, X), b((.44, .05, .34), (-1.6, .445, .54), "works_ember", .02), b((.44, .05, .34), (1.9, .865, -.08), "ctrl_seat", .02)], {"reach": .4}

@prop
def works_case():
    """What a big screen stands in, 2.5 m by 1.5 m on two feet: the middle of its glass is the origin, the floor 1.65 m under it."""
    out = [b((2.56, 1.50, .09), (0, 0, -.05), "ctrl_black", .010, X), b((2.60, .03, .11), (0, .76, -.045), "court_steel", .003), b((2.60, .03, .11), (0, -.76, -.045), "court_steel", .003)]
    for s in (-1, 1): out += [b((.09, 1.10, .05), (s*.85, -1.10, -.06), "court_frame", .005), b((.14, .03, .80), (s*.85, -1.632, -.05), "court_frame", .005)]
    for k in range(6): out.append(b((1.6, .012, .006), (0, .32-.03*k, -.097), "works_dark", 0))
    return out, {"floor": False}

@prop
def works_panel():
    """The case of a screen on a wall, 1.6 m by .95 m; the middle of its glass is the origin and the wall .09 m behind."""
    return [b((1.64, .97, .06), (0, 0, -.035), "ctrl_black", .008, X), b((.5, .4, .03), (0, 0, -.078), "metal", .003)], {"floor": False}
def slim(path):
    """Keep a model's baked shading in bytes, which is all it needs, where Blender writes it twice as wide."""
    raw = path.read_bytes(); size = struct.unpack("<I", raw[12:16])[0]; doc = json.loads(raw[20:20+size]); data = raw[28+size:]
    shades = {p["attributes"]["COLOR_0"] for m in doc["meshes"] for p in m["primitives"]}; out = b""
    for i, view in enumerate(doc["bufferViews"]):
        part = data[view.get("byteOffset", 0):][:view["byteLength"]]
        for k in shades:
            if doc["accessors"][k]["bufferView"] == i and doc["accessors"][k]["componentType"] == 5123: part = part[1::2]; doc["accessors"][k]["componentType"] = 5121
        view["byteOffset"], view["byteLength"] = len(out), len(part); out += part+bytes(-len(part) % 4)
    doc["buffers"][0]["byteLength"] = len(out); text = json.dumps(doc, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(text)+len(out))+struct.pack("<II", len(text), 0x4E4F534A)+text+struct.pack("<II", len(out), 0x004E4942)+out)

if __name__ == "__main__":
    main()
    argv = sys.argv[sys.argv.index("--")+1:]
    for name in argv[1:] or list(PROPS): slim(pathlib.Path(argv[0])/f"{name}.glb")

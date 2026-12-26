"""The airport's models (sim/expedition/air_park.gd): airliners and what serves them, the control tower, and what is in the hall."""
import json, struct, sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import numpy as np
from kit import *

WHITE, GREY, ALU, DARK, TYRE, PANE = "air_white", "air_grey", "air_alu", "air_dark", "court_rubber", "car_screen"
LIVERIES = "abcde"

def loose(faces, mat, ref=None, smooth=40., grain=None):
    """Polygons of points with shared corners joined; with `ref` each is turned to face away from that point."""
    bm = bmesh.new(); at = {}
    for f in faces:
        ps = [Vector(p) for p in f]
        if ref is not None:
            mid = sum(ps, Vector())/len(ps); n = sum(((a-mid).cross(b-mid) for a, b in zip(ps, ps[1:]+ps[:1])), Vector())
            if n.dot(mid-Vector(ref)) < 0: ps.reverse()
        vs = []
        for p in ps:
            k = tuple(round(c, 4) for c in p)
            if k not in at: at[k] = bm.verts.new(p)
            if at[k] not in vs: vs.append(at[k])
        if len(vs) > 2:
            try: bm.faces.new(vs)
            except ValueError: bm.faces.new([bm.verts.new(v.co) for v in vs])      # the back of one that is there, which needs corners of its own
    return Part(bm, mat, grain, smooth)

def loft(rings, mat, caps=(True, True), smooth=40., grain=None, only=None):
    """A skin over rings of as many points each. `only(i, k)` says which of its cells to make."""
    bm = bmesh.new(); vs = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rings[0])
    for i, (a, b) in enumerate(zip(vs, vs[1:])):
        for k in range(n):
            if only is None or only(i, k): bm.faces.new((a[k], a[(k+1) % n], b[(k+1) % n], b[k]))
    if caps[0]: bm.faces.new(vs[0][::-1])
    if caps[1]: bm.faces.new(vs[-1])
    if only is None: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
    return Part(bm, mat, grain, smooth)

def rod(a, b, r, mat, sides=8): return cyl(a, b, r, mat, sides=sides, bevel=0)
def b1(size, at, mat, bevel=.01): return box(size, at, mat, bevel, 1)
ROUND_RAIL = [(.021*math.cos(math.pi*k/4), .021*math.sin(math.pi*k/4)) for k in range(8)]

# ---- an airliner of 37 m, its nose along +z, on its wheels

HULL = [(16.62, 2.95, .03), (16.45, 2.97, .38), (16.1, 3.0, .72), (15.5, 3.06, 1.05), (14.7, 3.17, 1.36), (13.6, 3.32, 1.66), (12.4, 3.43, 1.85), (11., 3.5, 1.95), (4., 3.5, 1.95), (-3., 3.5, 1.95), (-8.5, 3.5, 1.95),
        (-11., 3.58, 1.86), (-14., 3.80, 1.58), (-17., 4.12, 1.18), (-19.3, 4.42, .78), (-20.6, 4.62, .42), (-20.9, 4.66, .30)]
def hull(z, a, out=0.):
    """A point of the hull's skin, `a` degrees round from the left wing's side by way of the top."""
    zs = [h[0] for h in HULL][::-1]; y, r = (float(np.interp(z, zs, [h[k] for h in HULL][::-1])) for k in (1, 2)); r += out
    return Vector((r*math.cos(math.radians(a)), y+r*math.sin(math.radians(a)), z))

def on_hull(z0, z1, a0, a1, mat, out=.012, cut=.25):
    """A pane or a panel that lies on the skin, its corners cut."""
    zm, am, dz, da = (z0+z1)/2, (a0+a1)/2, (z1-z0)/2, (a1-a0)/2; c = 1-cut
    return loose([[hull(zm+dz*u, am+da*v, out) for u, v in ((-c, -1), (c, -1), (1, -c), (1, c), (c, 1), (-c, 1), (-1, c), (-1, -c))]], mat, (0, 3.4, zm))

def pane(corners, mat=PANE, out=.018, n=5):
    """A pane over a curve too tight for one flat piece: four (z, angle) corners, the grid between them laid on the skin."""
    a, b, c, d = corners; mix = lambda p, q, t: (p[0]+(q[0]-p[0])*t, p[1]+(q[1]-p[1])*t); at = lambda i, k: hull(*mix(mix(a, b, i/n), mix(d, c, i/n), k/n), out)
    return loose([[at(i, k), at(i+1, k), at(i+1, k+1), at(i, k+1)] for i in range(n) for k in range(n)], mat, (0, 3., 14.), 180.)

def outline(z0, z1, a0, a1, mat, wide=.022, out=.006):
    w = math.degrees(wide/1.95); return [on_hull(z0, z1, a, a+w, mat, out, 0.) for a in (a0, a1-w)]+[on_hull(z, z+wide, a0, a1, mat, out, 0.) for z in (z0, z1-wide)]

def foil(le, te, y, t, x=None, up=Y, n=7):
    """A wing's section: from its leading edge at z = le back to te, `t` of its length thick."""
    c = le-te; us = [(1-math.cos(math.pi*i/n))/2 for i in range(n+1)]
    thick = lambda u: 5*t*c*(.2969*math.sqrt(u)-.1260*u-.3516*u*u+.2843*u**3-.1036*u**4)
    top = [(u, thick(u)*1.08+.018*c*math.sin(math.pi*u)) for u in us]; low = [(u, -thick(u)*.92+.018*c*math.sin(math.pi*u)) for u in us[1:-1]]
    return [(le-u*c, h) for u, h in top+low[::-1]]

def wing(sections, mat, edge=ALU, across=False):
    """Skins over sections of (x, y, leading edge, trailing edge, thickness), the first stretch of each in bare metal. `across` stands it up."""
    rings = []
    for x, y, le, te, t in sections: rings.append([Vector((h, y, z)) if across else Vector((x, y+h, z)) for z, h in foil(le, te, y, t)])
    n = len(rings[0]); lead = lambda i, k: k in (0, n-1)
    parts = [loft(rings, mat, (False, True), 60., X if not across else Y, lambda i, k: not lead(i, k)), loft(rings, edge, (False, False), 60., X if not across else Y, lead)]
    # Which way round a loft faces depends on which side it is on.
    probe = parts[0]; probe.bm.normal_update(); ref = sum((v.co for v in probe.bm.verts), Vector())/len(probe.bm.verts)
    score = sum((f.calc_center_median()-ref).dot(f.normal)*f.calc_area() for f in probe.bm.faces)
    if score < 0:
        for p in parts: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    return parts

def wheel(x, y, z, r, w):
    return [lathe([(0, -w*.30), (r*.52, -w*.30), (r*.56, -w*.44), (r*.86, -w*.5), (r, -w*.28), (r, w*.28), (r*.86, w*.5), (r*.56, w*.44), (r*.52, w*.30), (0, w*.30)], TYRE, 18).turn(90, Z).move(x, y, z),
            lathe([(0, -w*.34), (r*.42, -w*.33), (r*.50, -w*.29), (r*.50, w*.29), (r*.42, w*.33), (0, w*.34)], ALU, 12).turn(90, Z).move(x, y, z)]

def inward(p):
    """What is seen from inside: a duct, or the back of a cup."""
    bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces); return p

def engine():
    """All of an engine but its cowl, its axis along z: a bright lip, a pale duct, 24 broad blades that all but close it, a cone with the mark that
    tells those on the ground it is turning; behind, the ring the fan's air leaves by, round the hot core and its plug."""
    e = lambda prof, mat, n=48: lathe(prof, mat, n).turn(90, X)
    out = [e([(.885, 4.66), (.882, 4.80), (.90, 4.90), (.93, 4.955), (.985, 4.93), (1.035, 4.78)], ALU), inward(e([(.885, 4.66), (.905, 4.42), (.905, 4.02)], GREY)), e([(.905, 4.02), (0, 4.02)], DARK, 24)]
    if out[-1].bm.faces: out[-1].bm.normal_update(); out[-1] = out[-1] if next(iter(out[-1].bm.faces)).normal.z > 0 else inward(out[-1])
    # A blade stands along the flow at its root and nearly across it at its tip.
    STEPS = [(.22, .17, 22., .020), (.40, .20, 38., .015), (.64, .235, 52., .010), (.893, .25, 62., .005)]
    for i in range(24):
        rings = []
        for r, chord, lean, thick in STEPS:
            q = math.radians(lean); ring = []
            for u, v in ((-.5, 0), (-.1, thick), (.5, 0), (-.1, -thick*.4)):
                t = (u*chord*math.sin(q)+v*math.cos(q))/r+2*math.pi*i/24; ring.append(Vector((r*math.cos(t), r*math.sin(t), 4.24-u*chord*math.cos(q)+v*math.sin(q))))
            rings.append(ring)
        out.append(loft(rings, "air_blade", (True, True), 50., X))
    cone = [(0, 4.74), (.045, 4.71), (.12, 4.60), (.19, 4.46), (.235, 4.30), (.24, 4.14)]; out.append(e(cone, DARK, 28))
    at = lambda r, t: Vector((r*math.cos(t), r*math.sin(t), float(np.interp(r, [c[0] for c in cone], [c[1] for c in cone]))+.004))
    turn = [(.035+.115*k/14, 5.2*k/14, .034*math.sin(math.pi*min(1., .25+.75*k/14))+.004) for k in range(15)]
    out.append(loose([[at(r0-w0/2, t0), at(r1-w1/2, t1), at(r1+w1/2, t1), at(r0+w0/2, t0)] for (r0, t0, w0), (r1, t1, w1) in zip(turn, turn[1:])], "air_white", (0, 0, 4.2)))
    out += [inward(e([(.86, 1.9), (.83, 2.4), (.80, 2.9)], DARK)), e([(.56, 2.92), (.60, 2.2), (.57, 1.5), (.44, .62), (.415, .62)], "air_burnt", 32), inward(e([(.415, .62), (.40, 1.1)], DARK, 32)), e([(.27, 1.12), (.24, .62), (.12, .16), (0, -.02)], "air_burnt", 24)]
    # What closes the two rings, facing back.
    for r0, r1, z in ((.54, .82, 2.9), (.24, .42, 1.1)):
        k = 32; out.append(loose([[(r0*math.cos(a), r0*math.sin(a), z), (r1*math.cos(a), r1*math.sin(a), z), (r1*math.cos(c), r1*math.sin(c), z), (r0*math.cos(c), r0*math.sin(c), z)] for a, c in [(2*math.pi*i/k, 2*math.pi*(i+1)/k) for i in range(k)]], DARK, (0, 0, 9.)))
    return out

@prop
def air_liner():
    out = [loft([[hull(z, 360*k/24) for k in range(24)] for z, _, _ in HULL], WHITE, (True, True), 60., Z)]
    # The belly fairing between the wings.
    ring = lambda z, w, h, y: [Vector((w*math.copysign(abs(math.cos(a))**.6, math.cos(a)), y+h*math.copysign(abs(math.sin(a))**.7, math.sin(a)), z)) for a in [2*math.pi*k/16 for k in range(16)]]
    out.append(loft([ring(6.6, .5, .22, 1.86), ring(5.2, 1.45, .50, 1.98), ring(2.5, 1.95, .66, 2.12), ring(-3.6, 1.95, .66, 2.12), ring(-5.6, 1.45, .50, 2.0), ring(-7.4, .5, .22, 1.86)], GREY, (True, True), 60., Z))
    for s in (0, 1):
        m = lambda a: 180-a if s else a
        def lay(z0, z1, a0, a1, mat, **k): return on_hull(z0, z1, *sorted((m(a0), m(a1))), mat, **k)
        # Cabin windows, leaving out where the doors are; the doors' edges, their panes, a step of wear under each.
        for i in range(41):
            z = 10.35-.535*i
            if min(abs(z-c) for c in (12.1, 1.3, -10.6)) > .62: out.append(lay(z-.125, z+.125, 8., 18.4, PANE, cut=.45))
        for z, w, lo, hi in ((12.1, .84, -18, 32), (1.3, .52, -2, 27), (-10.6, .84, -18, 32)):
            out += outline(z-w/2, z+w/2, *sorted((m(lo), m(hi))), "air_seam")+[lay(z-.09, z+.09, 13., 19., PANE, cut=.45)]
        # The flight deck's panes.
        out += [pane([(z, m(a)) for z, a in q]) for q in (((14.35, 88), (15.32, 88), (15.22, 53), (14.45, 61)), ((14.38, 59), (15.14, 50), (14.98, 27), (14.18, 32)), ((14.10, 31), (14.86, 26), (14.32, 22), (13.75, 26)))]
        x = -1 if s else 1
        # Wings with a kink at the engines and a blade at the tip, the tailplane, and the flaps' fairings.
        out += wing([(x*1.5, 2.30, 4.3, -4.5, .13), (x*5.6, 2.66, 1.9, -3.7, .115), (x*11., 3.12, -1.35, -5.0, .105), (x*16.4, 3.58, -4.55, -6.25, .10)], GREY)
        out += wing([(x*16.4, 3.58, -4.55, -6.25, .10), (x*17.0, 3.78, -5.0, -6.45, .09), (x*17.35, 4.35, -5.55, -6.7, .08), (x*17.75, 5.85, -6.65, -7.35, .07)], WHITE)
        out += wing([(x*.5, 4.62, -15.4, -19.3, .10), (x*6.4, 5.05, -18.9, -20.6, .09)], GREY)
        for px, y, z, l in ((4.1, 2.28, -3.6, 2.6), (7.9, 2.62, -4.1, 2.2), (11.2, 2.92, -5.0, 1.8)): out.append(lathe([(0, 0), (.10, .25), (.17, .8), (.17, l*.5), (.08, l*.9), (0, l)], GREY, 8).turn(-90, X).move(x*px, y, z+l*.5))
        out += [p.move(x*5.6, 1.72, 0) for p in engine()]
        out.append(slab([(3.9, 2.70), (1.2, 2.96), (-2.4, 2.72), (-2.0, 2.45), (1.3, 1.95), (3.2, 2.55)], .26, GREY, .05, 1, "zy").move(x*5.6))
        # Main gear.
        out += [rod((x*2.62, .56, -1.0), (x*2.48, 2.2, -1.0), .11, ALU, 12), rod((x*2.55, 1.1, -1.0), (x*1.7, 1.95, -1.0), .055, ALU), rod((x*2.24, .52, -1.0), (x*2.94, .52, -1.0), .07, ALU), b1((.05, .80, .72), (x*2.86, 1.62, -1.0), GREY)]
        for dx in (-.24, .24): out += wheel(x*(2.59+dx), .52, -1.0, .52, .32)
    # The nose wheel, its doors and lamps; aerials along the back, the tail's exhaust.
    out += [rod((0, .38, 10.96), (0, 1.75, 11.1), .075, ALU, 12), rod((0, .95, 11.0), (0, 1.75, 11.8), .035, ALU), rod((-.26, .37, 10.96), (.26, .37, 10.96), .045, ALU)]+[q for x in (-.165, .165) for q in wheel(x, .37, 10.96, .37, .20)]
    out += [b1((.03, .46, 1.3), (x, 1.44, 11.3), WHITE) for x in (-.34, .34)]+[lathe([(0, .02), (.07, 0), (.075, -.05), (0, -.08)], "lamp", 10).turn(90, X).move(x, 1.18, 11.17) for x in (-.12, .12)]
    out += [slab([(0, 0), (.34, .02), (.20, .30), (.05, .30)], .025, WHITE, .006, 1, "zy").move(0, 5.42, z) for z in (8.6, 2.2, -5.4)]+[slab([(0, 0), (.30, 0), (.20, -.24), (.06, -.24)], .02, WHITE, .005, 1, "zy").move(0, 1.58, 7.6)]
    out += [lathe([(.26, 0), (.24, .02), (.20, -.3), (0, -.3)], DARK, 14).turn(-90, X).move(0, 4.66, -20.9), lathe([(.07, 0), (.05, .06), (0, .08)], "air_red", 8).move(0, 5.445, .4)]
    return out, {"reach": 1.4}

def livery(mat):
    """What an airline paints: the fin, the cowls, and a band that sweeps down from the fin's foot."""
    out = wing([(0, 5.0, -11.6, -19.0, .06), (0, 5.9, -13.6, -19.3, .085), (0, 11.3, -18.3, -21.0, .08)], mat, ALU, True)
    # Forward of the fin the hull's skin rises into it.
    out.append(loose([[(0, 5.42, -8.6), (x*.02, 5.40, -9.4), (x*.16, 5.52, -12.6), (0, 6.02, -12.9)][::d] for x in (1, -1) for d in (1,)], mat, (0, 4., -11.)))
    front = lambda a: -10.4-4.2*(1-math.sin(math.radians(a)))*.5; k = 24
    for i in range(k):
        a, c = -30+240*i/k, -30+240*(i+1)/k
        for j in range(4):
            p, q = [front(a)+(-16.6-front(a))*t/4 for t in (j, j+1)], [front(c)+(-16.6-front(c))*t/4 for t in (j, j+1)]
            out.append(loose([[hull(p[0], a, .007), hull(q[0], c, .007), hull(q[1], c, .007), hull(p[1], a, .007)]], mat, (0, 3.9, -14.), 180.))
    band = out.pop(); joined = [band]+[out.pop() for _ in range(4*k-1)]; whole = bmesh.new(); at = {}
    for p in joined:
        for f in p.bm.faces:
            vs = []
            for v in f.verts:
                key = tuple(round(c, 3) for c in v.co)
                if key not in at: at[key] = whole.verts.new(v.co)
                if at[key] not in vs: vs.append(at[key])
            if len(vs) > 2: whole.faces.new(vs)
    out.append(Part(whole, mat, Z, 60.))
    for x in (-5.6, 5.6):
        out.append(lathe([(1.035, 4.78), (1.075, 4.4), (1.085, 3.7), (1.05, 2.8), (.95, 2.05), (.885, 1.86), (.86, 1.9)], mat, 48).turn(90, X).move(x, 1.72, 0))
        for s in (-1, 1): out.append(slab([(3.9, 0), (3.3, .22), (3.0, .22), (2.9, 0)], .02, mat, .005, 1, "zy").turn(s*38, Z).move(x-s*1.045*math.sin(math.radians(38)), 1.72+1.045*math.cos(math.radians(38)), 0))
    return out, {"reach": .6}
def _livery(k): return lambda: livery("air_livery_"+k)
for k in LIVERIES: f = _livery(k); f.__name__ = "air_paint_"+k; prop(f)

# ---- what serves it

# How high a bridge's floor is along it, [z, y]: level at the gate and in its drum, one in ten between, and level again at the airliner's sill.
# AirPark.RISES has the same numbers.
CLIMB = [(-1., 0.), (1.4, 0.), (10.4, .926), (13.4, .926), (32.6, 2.9), (40., 2.9)]
def floor_at(z): return float(np.interp(z, [c[0] for c in CLIMB], [c[1] for c in CLIMB]))

def climbs(parts, z0, z1):
    """Parts made on the level, laid along the slope between two places of a bridge, and level past its top. What is upright stays so."""
    a, b = floor_at(z0), floor_at(z1)
    for p in parts:
        for v in p.bm.verts: v.co.y += a+(b-a)*min((v.co.z-z0)/(z1-z0), 1.)
    return parts

def tunnel(z0, z1, half, h, floor=None, ends=(True, True)):
    """A length of a bridge as one walks through it: carpet, white panels to the rail, glass between the posts of its trusses, a lit ceiling;
    ribbed outside. `floor` is where its own begins, if it slides in another's. Made on the level with its floor at 0."""
    out = []; zm, l = (z0+z1)/2, z1-z0; f0 = z0 if floor is None else floor; fm, fl = (f0+z1)/2, z1-f0
    out += [b1((2*half, .20, fl), (0, -.112, fm), "air_grey", 0), b1((2*half-.14, .012, fl), (0, -.006, fm), "air_carpet", 0), b1((2*half+.10, .10, l), (0, h+.06, zm), "air_grey", 0), b1((2*half-.10, .02, l), (0, h, zm), "air_white", 0)]
    n = max(1, round(l/1.5)); step = l/n
    for i in range(n): out.append(b1((.20, .03, step*.72), (0, h-.02, z0+step*(i+.5)), "lamp", 0))
    for s in (-1, 1):
        x = s*half
        out += [b1((.04, 1.10, l), (x, .34, zm), "air_ribbed", 0), b1((.02, .86, l), (x-s*.035, .43, zm), "air_white", 0), b1((.03, .10, l), (x-s*.055, .05, zm), "air_dark", 0), b1((.012, 1.26, l), (x, 1.51, zm), "glass", 0),
                b1((.10, .07, l), (x-s*.01, .90, zm), "air_grey", 0), b1((.10, .07, l), (x-s*.01, 2.12, zm), "air_grey", 0), b1((.04, h-2.10, l), (x, (h+2.14)/2, zm), "air_ribbed", 0), b1((.02, h-2.14, l), (x-s*.035, (h+2.14)/2, zm), "air_white", 0)]
        out += [b1((.09, 1.2, .07), (x, 1.51, z0+step*i), "air_grey", 0) for i in range(1, n)]
        for i in range(n):
            a, b = (z0+step*i+.05, z0+step*(i+1)-.05)[::1 if i % 2 else -1]; out.append(rod((x+s*.035, .95, a), (x+s*.035, 2.08, b), .020, "air_grey", 5))
        # A rail for the hand, clear of the glass.
        rx = x-s*.115; out += [rod((rx, .97, z0+.12), (rx, .97, z1-.12), .021, STEEL, 8)]+[rod((rx, .95, z0+step*(i+.5)), (x-s*.03, .90, z0+step*(i+.5)), .009, STEEL, 4) for i in range(n)]
    for on, z in zip(ends, (z0+.07, z1-.07)):
        if on: out += [b1((.16, h+.32, .14), (s*half, h/2-.06, z), "air_grey", 0) for s in (-1, 1)]+[b1((2*half+.16, .16, .14), (0, h+.05, z), "air_grey", 0), b1((2*half+.16, .16, .14), (0, -.13, z), "air_grey", 0)]
    return out

@prop
def air_bridge():
    """From a gate in the terminal's wall (z = 0) up to an airliner's door at z = 34.6, whose hull is at x = 2.65. One walks up it: the gate, a ramp,
    the drum it turns on, two tunnels one inside the other, and the cab at the airliner's side, with the crew's stair down to the apron."""
    out = tunnel(.0, 1.4, 1.36, 2.46, ends=(False, False))+climbs(tunnel(1.4, 10.4, 1.36, 2.46, ends=(False, True)), 1.4, 10.4)
    out += climbs(tunnel(13.4, 25.4, 1.50, 2.66), 13.4, 32.6)+climbs(tunnel(23.4, 32.6, 1.30, 2.46, floor=25.4, ends=(True, False))+tunnel(32.6, 32.98, 1.30, 2.46, ends=(False, True)), 13.4, 32.6)
    # A collar on the terminal's wall, and what the ramp stands on while it is low.
    out += [b1((.24, 3.36, .34), (s*1.50, 1.62, .17), "air_white", .02) for s in (-1, 1)]+[b1((3.24, .70, .34), (0, 2.95, .17), "air_white", .02), b1((3.4, .08, .46), (0, 3.33, .22), "air_grey", .01)]
    out.append(slab([(0, 0), (8.6, 0), (8.6, floor_at(8.6)-.21), (1.4, -.02), (0, -.02)][1:4]+[(1.4, 0)], 2.5, "air_base", 0, 1, "zy"))
    out += [b1((2.2, .16, .16), (0, floor_at(z)-.29, z), "air_grey", 0) for z in (9.4, 15.2, 18.2, 21.2, 24.2, 27.2, 30.2)]
    # The drum: floor, two curved sides with a band of glass, a lid with a ring of light, all on one foot.
    y, c = floor_at(12.), 11.9; arc = lambda prof, mat, s, n=9: lathe(prof, mat, n, sweep_=94.).turn(47+(180 if s < 0 else 0), Y).move(0, y, c)
    band = lambda r0, r1, y0, y1: [(r0, y0), (r1, y0), (r1, y1), (r0, y1), (r0, y0)]
    out += [lathe([(0, -.212), (1.95, -.212), (1.95, -.012), (0, -.012)], "air_grey", 24).move(0, y, c), lathe([(0, -.012), (1.90, -.012), (1.90, .0), (0, .0)], "air_carpet", 24).move(0, y, c)]
    for s in (-1, 1):
        out += [arc(band(1.92, 1.96, -.2, .88), "air_ribbed", s), arc(band(1.89, 1.91, 0, .86), "air_white", s), arc(band(1.87, 1.90, 0, .10), "air_dark", s), arc(band(1.93, 1.942, .88, 2.14), "glass", s), arc(band(1.89, 1.99, .87, .94), "air_grey", s), arc(band(1.89, 1.99, 2.09, 2.16), "air_grey", s), arc(band(1.92, 1.96, 2.14, 2.70), "air_ribbed", s), arc(band(1.89, 1.91, 2.14, 2.70), "air_white", s)]
        out += [rod((s*1.94*math.cos(a), y-.2, c+1.94*math.sin(a)), (s*1.94*math.cos(a), y+2.72, c+1.94*math.sin(a)), .05, "air_grey", 6) for a in (-.82, -.28, .28, .82)]
        out.append(sweep([(s*1.80*math.cos(a), y+.97, c+1.80*math.sin(a)) for a in [-.70+1.40*k/8 for k in range(9)]], ROUND_RAIL, STEEL))
    out += [lathe([(0, 2.70), (2.02, 2.70), (2.04, 2.84), (0, 3.02)], "air_grey", 24).move(0, y, c), lathe([(0, 2.66), (1.90, 2.66), (1.90, 2.70), (0, 2.70)], "air_white", 24).move(0, y, c), lathe([(.92, 2.63), (1.12, 2.63), (1.12, 2.66), (.92, 2.66), (.92, 2.63)], "lamp", 24).move(0, y, c)]
    out += [lathe([(1.0, y-.2), (.66, y-.42), (.60, .28), (.82, .26), (.82, 0), (0, 0)], "air_grey", 16).move(0, 0, c)]+[cyl((.70*math.cos(a), .26, c+.70*math.sin(a)), (.70*math.cos(a), .32, c+.70*math.sin(a)), .035, "air_dark", sides=6, bevel=0) for a in [math.pi*k/4 for k in range(8)]]
    # The legs it drives itself on: two rams, a beam, and wheels in pairs.
    z = 28.4; f = floor_at(z)
    for s in (-1, 1): out += [b1((.34, 1.75, .40), (s*1.62, 1.55, z), "works_yellow", .03), b1((.24, 1.0, .28), (s*1.62, .85, z), ALU, .02), b1((.36, .34, .6), (s*1.55, f-.20, z), "air_grey", .02)]
    out += [b1((3.6, .30, .5), (0, .80, z), "works_yellow", .03), b1((1.0, .46, .7), (0, .62, z), "air_dark", .04), rod((-1.2, .46, z), (1.2, .46, z), .10, ALU, 10)]+[q for x in (-1.05, -.55, .55, 1.05) for q in wheel(x, .47, z, .47, .34)]+[b1((3.3, .18, .3), (0, f-.36, z), "air_grey")]
    out += cab()
    # A stair down to the apron for the crew.
    n, top = 16, floor_at(34.); up = lambda i: top*i/n; along = lambda i: 28.0+5.1*i/n
    for i in range(n): out += [b1((.96, .035, .33), (-2.42, up(i+1)-.018, along(i+.5)), "air_grate", 0), b1((.96, .03, .02), (-2.42, up(i+1)-.018, along(i)+.01), "works_yellow", 0)]
    for x in (-2.92, -1.94):
        out += [slab([(27.86, .0), (28.10, .0), (33.12, top-.20), (33.12, top+.03), (32.98, top+.03)], .04, "works_yellow", .004, 1, "zy").move(x)]
        out += [rod((x, up(i), along(i)), (x, up(i)+.98, along(i)), .018, "works_yellow", 6) for i in (0, 4, 8, 12)]+[rod((x, .98, 28.0), (x, top+.98, 33.1), .022, "works_yellow", 6), rod((x, .52, 28.0), (x, top+.52, 33.1), .014, "works_yellow", 6)]
    out += [b1((1.10, .06, 1.62), (-2.40, top-.03, 33.9), "air_grate", 0), b1((1.10, .12, .06), (-2.40, top-.10, 34.70), "works_yellow", .01), b1((.06, .12, 1.62), (-2.93, top-.10, 33.9), "works_yellow", .01)]
    for y1, r in ((.98, .022), (.52, .014)): out += [rod((-2.92, top+y1, 33.1), (-2.92, top+y1, 34.68), r, "works_yellow", 6), rod((-2.92, top+y1, 34.68), (-1.88, top+y1, 34.68), r, "works_yellow", 6)]
    out += [rod((-2.92, top, z), (-2.92, top+.98, z), .02, "works_yellow", 6) for z in (33.1, 34.68)]
    return out, {"reach": .8, "shade": .62}

def cab():
    """The end of a bridge at an airliner's side: a room with a doorway to the stair, the desk it is steered from, and a hood of folds to the hull."""
    y, z = floor_at(34.6), 34.6; out = []
    out += [b1((4.42, .20, 3.44), (.36, y-.112, z), "air_grey", 0), b1((4.0, .012, 3.36), (.17, y-.006, z), "air_carpet", 0), b1((.40, .02, 3.30), (2.37, y-.004, z), "court_rubber", 0), b1((.05, .024, 3.30), (2.14, y-.004, z), "works_yellow", 0),
            b1((3.62, .14, 3.72), (-.10, y+2.62, z), "air_grey", .04), b1((3.30, .02, 3.34), (-.14, y+2.54, z), "air_white", 0), b1((.62, .03, .62), (-.2, y+2.52, z), "lamp", 0), b1((.62, .03, .62), (-.2, y+2.52, z+1.1), "lamp", 0)]
    def wall(a, b, across, end, window=False):
        """A length of wall from a to b, on the x = across side or, at an `end`, the z = across one."""
        m, l = (a+b)/2, b-a; put = lambda t, h, at, off, mat, bev=0.: b1((l, h, t) if end else (t, h, l), (m, at, across+off) if end else (across+off, at, m), mat, bev); o = (1 if across > (z if end else 0) else -1)
        if not window: return [put(.05, 2.72, y+1.18, o*.03, "air_ribbed"), put(.02, 2.54, y+1.27, -o*.01, "air_white"), put(.03, .10, y+.05, -o*.03, "air_dark")]
        return [put(.05, 1.10, y+.35, o*.03, "air_ribbed"), put(.02, .88, y+.44, -o*.01, "air_white"), put(.03, .10, y+.05, -o*.03, "air_dark"), put(.10, .07, y+.91, 0, "air_grey", 0), put(.012, 1.16, y+1.50, 0, "glass"), put(.10, .07, y+2.08, 0, "air_grey", 0), put(.05, .44, y+2.32, o*.03, "air_ribbed"), put(.02, .44, y+2.32, -o*.01, "air_white")]
    out += wall(-1.82, 1.55, z+1.70, True, True)+wall(-1.82, -1.30, z-1.66, True)+wall(1.30, 1.55, z-1.66, True)+wall(z-1.66, z-1.10, -1.82, False)+wall(z-.02, z+1.70, -1.82, False, True)
    # Over the doorway, and its frame.
    out += [b1((.06, .36, 1.08), (-1.84, y+2.36, z-.56), "air_white", 0), b1((.10, .06, 1.08), (-1.83, y+2.17, z-.56), "air_grey", 0)]+[b1((.10, 2.2, .05), (-1.83, y+1.09, z-.56+s*.53), "air_grey", 0) for s in (-1, 1)]
    out += [b1((.10, 2.62, .10), (x, y+1.25, z+w), "air_grey", .015) for x in (-1.83, 1.56) for w in (-1.66, 1.70)]
    # The desk: a slanted face with two rows of keys, a lever, a red stop, a picture from under the cab.
    dx, dz = .92, z+1.36; out += [b1((.92, .84, .42), (dx, y+.42, dz+.06), "ctrl_case", .02), slab([(-.24, 0), (.24, 0), (.24, .20), (-.24, .05)], .92, "ctrl_case", .01, 1, "zy").move(dx, y+.84, dz+.03), b1((.44, .30, .03), (dx-.12, y+1.24, dz+.20), "ctrl_black", .008), b1((.40, .26, .006), (dx-.12, y+1.24, dz+.182), "ctrl_lit", 0), b1((.05, .16, .05), (dx-.12, y+1.04, dz+.22), "ctrl_black", 0)]
    tilt = math.atan2(.15, .48); face = lambda a, b, h=.0: Vector((dx+a, y+.965+b*math.sin(tilt)+h, dz+.03+b*math.cos(tilt)))
    out += [cyl(face(-.36+.08*i, b, -.004), face(-.36+.08*i, b, .012), .018, "works_yellow" if (i+k) % 3 == 0 else "air_white", sides=10, bevel=0) for k, b in enumerate((-.12, -.03)) for i in range(5)]
    out += [cyl(face(.30, -.10, -.004), face(.30, -.10, .03), .034, "air_red", sides=14), cyl(face(.16, -.08, -.004), face(.16, -.10, .13), .012, STEEL, sides=8), lathe([(0, 0), (.024, .01), (.026, .035), (0, .05)], "ctrl_black", 12).move(*face(.16, -.10, .12))]
    # The hood.
    for i in range(6):
        k = i/5; w, h, x = 1.55+.12*k, 2.45+.1*k, 1.60+.21*i
        out += [b1((.10, .10, 2*w), (x, y+.05+h, z), "air_dark", 0)]+[b1((.10, h, .10), (x, y+.05+h/2, z+s*w), "air_dark", 0) for s in (-1, 1)]
        if i < 5: out += [b1((.14, h, .02), (x+.105, y+h/2, z+s*(w+.03)), "air_folds", 0) for s in (-1, 1)]+[b1((.14, .02, 2*w), (x+.105, y+.08+h, z), "air_folds", 0)]
    out.append(lathe([(.10, 0), (.10, .10), (.07, .17), (0, .19)], "works_yellow", 10).move(-1.2, y+2.69, z+1.3))
    return out

@prop
def air_shutter():
    """What closes a bridge's cab while no airliner is at it, in the bridge's own metres: a roller shutter, its box over it, a striped foot."""
    y, z, x = floor_at(34.6), 34.6, 1.70; out = [b1((.045, .10, 3.06), (x, y+.17+.107*i, z), "air_ribbed", .012) for i in range(21)]+[b1((.30, .30, 3.10), (x, y+2.40, z), "air_grey", .02), b1((.07, .12, 3.06), (x, y+.06, z), "air_dark", .01)]
    out += [b1((.074, .10, .14), (x, y+.06, z-1.40+.28*i), "works_yellow", 0) for i in range(11)]+[b1((.10, 2.3, .07), (x, y+1.15, z+s*1.55), "air_grey", .01) for s in (-1, 1)]
    return out, {"reach": .3, "floor": False}

@prop
def air_gate():
    """A gate as the hall sees it from the -z side: an oak portal round the way through the glass wall, whose sliding doors stand .43 behind it, and
    a desk beside it for whoever checks passes."""
    out = [b1((.42, 3.1, .50), (s*1.55, 1.55, 0), OAK, .012) for s in (-1, 1)]+[b1((3.52, .72, .50), (0, 3.44, 0), OAK, .012), b1((3.56, .06, .56), (0, 3.83, 0), "air_dark", .008), b1((2.68, .04, .10), (0, 3.06, -.10), "lamp", 0)]
    # The way through the wall is lined too, and a card is held to a post before it.
    out += [b1((.02, 3.08, .40), (s*1.335, 1.54, .45), OAK, 0) for s in (-1, 1)]+[b1((2.68, .02, .40), (0, 3.07, .45), OAK, 0)]
    out += [b1((.10, 1.02, .16), (-1.18, .51, -.62), "ctrl_case", .012), slab([(-.12, 0), (.12, 0), (.12, .10), (-.12, .02)], .14, "ctrl_case", .008, 1, "zy").move(-1.18, 1.02, -.62), b1((.10, .006, .10), (-1.18, 1.085, -.62), "ctrl_lit", 0).turn(-18, X, (-1.18, 1.085, -.62))]
    x = 2.75; out += [b1((1.30, 1.02, .60), (x, .51, -1.35), OAK, .012), b1((1.40, .04, .70), (x, 1.045, -1.38), STONE, .012), b1((1.24, .08, .54), (x, .04, -1.36), "air_dark", 0), b1((.44, .28, .03), (x-.2, 1.26, -1.18), "air_dark", .008), b1((.05, .10, .05), (x-.2, 1.10, -1.18), "air_dark", 0), b1((.40, .24, .008), (x-.2, 1.26, -1.162), "ctrl_lit", 0), b1((.14, .12, .16), (x+.42, 1.12, -1.45), "ctrl_case", .02), b1((1.28, .16, .02), (x, .80, -1.655), "air_livery_a", 0)]
    return out

@prop
def air_tug():
    """A tractor for carts of bags, its nose along +z."""
    out = [b1((1.24, .34, 2.5), (0, .52, 0), "air_vehicle", .05), slab([(1.25, .66), (1.25, .92), (.62, 1.04), (.40, 1.02), (.40, .66)], 1.20, "air_vehicle", .05, 2, "zy"), b1((1.20, .50, .72), (0, .92, -.88), "air_vehicle", .06), b1((1.30, .10, .10), (0, .42, 1.27), "air_dark", .03), b1((1.30, .10, .10), (0, .42, -1.27), "air_dark", .03)]
    out += [q for x in (-.52, .52) for z in (-.82, .82) for q in wheel(x, .30, z, .30, .22)]
    out += [b1((.50, .10, .46), (x, .80, -.28), "suit_dark", .04) for x in (-.30, .30)]+[b1((.50, .42, .09), (x, 1.04, -.50), "suit_dark", .04) for x in (-.30, .30)]
    out += [b1((.05, 1.0, .06), (x*.57, 1.45, z), "air_dark", .012) for x in (-1, 1) for z in (.44, -.60)]+[b1((1.26, .06, 1.36), (0, 1.96, -.08), "air_white", .025), b1((1.10, .55, .02), (0, 1.36, .46), PANE, 0)]
    out += [sweep([(-.28+.16*math.cos(a), 1.06+.13*math.sin(a), .19-.10*math.sin(a)) for a in [2*math.pi*k/12 for k in range(12)]], .013, "air_dark", closed=True), rod((-.28, 1.06, .19), (-.28, .86, .42), .02, "air_dark")]
    out += [lathe([(0, .02), (.07, 0), (0, -.02)], "lamp", 10).turn(90, X).move(x, .72, 1.255) for x in (-.44, .44)]+[b1((.12, .07, .02), (x, .80, -1.25), "air_red", 0) for x in (-.50, .50)]+[lathe([(.06, 0), (.06, .08), (.04, .12), (0, .13)], "works_yellow", 10).move(0, 1.99, -.3), rod((0, .42, -1.3), (0, .42, -1.46), .03, "air_dark")]
    return out

@prop
def air_cart():
    """A covered cart: a curtain drawn half over bags on two shelves."""
    out = [b1((1.44, .12, 2.7), (0, .50, 0), "air_dark", .02), b1((1.50, .05, 2.76), (0, 1.98, 0), "air_white", .03), b1((1.44, .03, 2.6), (0, 1.24, 0), "air_grate", 0), rod((0, .40, 1.35), (0, .40, 2.10), .035, "air_dark")]
    out += [q for x in (-.60, .60) for z in (-.90, .90) for q in wheel(x, .22, z, .22, .16)]+[b1((.05, 1.45, .05), (x*.70, 1.24, z*1.32), "air_grey", .008) for x in (-1, 1) for z in (-1, 1)]+[b1((1.40, 1.40, .03), (0, 1.25, z), "air_grey", .006) for z in (-1.31, 1.31)]
    r = random.Random(4)
    for y in (.56, 1.26):
        z = -1.16
        while z < 1.0:
            l = r.uniform(.24, .42); h = r.uniform(.40, .58); out.append(b1((r.uniform(.9, 1.2), h, l), (r.uniform(-.08, .08), y+h/2, z+l/2), r.choice(["air_case_red", "air_case_blue", "air_dark", "suit_dark", "air_case_sand"]), .04)); z += l+.03
    for s in (-1, 1): out.append(loose([[(s*(.715+.018*(i % 2)), .55, -1.28+.085*i), (s*(.715+.018*((i+1) % 2)), .55, -1.28+.085*(i+1)), (s*(.715+.018*((i+1) % 2)), 1.95, -1.28+.085*(i+1)), (s*(.715+.018*(i % 2)), 1.95, -1.28+.085*i)][::d] for i in range(13) for d in (1, -1)], "air_vehicle", None, 20.))
    return out

@prop
def air_loader():
    """A belt that reaches up to a hold's door, its high end along +z."""
    out = [b1((1.5, .40, 3.8), (-.0, .62, -.6), "air_vehicle", .05), b1((.72, .36, .9), (-.62, 1.0, -1.7), "air_vehicle", .05), b1((.50, .10, .44), (-.62, 1.20, -1.55), "suit_dark", .04), b1((.50, .40, .08), (-.62, 1.42, -1.80), "suit_dark", .04)]
    out += [q for x in (-.66, .66) for z in (-1.9, .7) for q in wheel(x, .36, z, .36, .24)]
    a = Vector((.36, 1.02, -3.3)); c = Vector((.36, 2.62, 3.6)); d = (c-a).normalized(); up = d.cross(X)*-1; up = up if up.y > 0 else -up
    tilt = math.degrees(math.atan2(c.y-a.y, c.z-a.z)); mid = (a+c)/2; l = (c-a).length
    out += [box((.80, .20, l), (0, 0, 0), "air_white", .03, 1).turn(-tilt, X).move(*mid), box((.62, .02, l-.1), (0, .115, 0), "court_rubber", .004, 1).turn(-tilt, X).move(*mid)]+[box((.04, .10, l), (s*.40, .14, 0), "works_yellow", .01, 1).turn(-tilt, X).move(*mid) for s in (-1, 1)]
    out += [rod(p-X*.35, p+X*.35, .07, ALU, 10) for p in (a+up*.02, c+up*.02)]+[rod((s*.30+.36, .8, .9), (s*.30+.36, 1.95, 1.1), .06, ALU, 10) for s in (-1, 1)]+[rod((s*.30+.36, .8, -1.2), (s*.30+.36, 1.45, -1.5), .05, ALU, 10) for s in (-1, 1)]
    out.append(lathe([(.06, 0), (.06, .08), (.04, .12), (0, .13)], "works_yellow", 10).move(-.62, 1.18, -2.05))
    return out

@prop
def air_bowser():
    """A lorry of fuel, its cab along +z."""
    out = [b1((.90, .24, 8.4), (0, .84, -.2), "air_dark", .02)]+[q for x in (-1.0, 1.0) for z in (2.9, -1.9, -3.1) for q in wheel(x, .50, z, .50, .30)]
    ring = lambda z, s: [Vector((1.18*s*math.copysign(abs(math.cos(a))**.75, math.cos(a)), 1.98+.95*s*math.copysign(abs(math.sin(a))**.8, math.sin(a)), z)) for a in [2*math.pi*k/20 for k in range(20)]]
    out += [loft([ring(1.55, .86), ring(1.42, .97), ring(1.2, 1.), ring(-4.0, 1.), ring(-4.22, .97), ring(-4.35, .86)], "air_white", (True, True), 50., Z)]+[loft([ring(z-.04, 1.012), ring(z+.04, 1.012)], "air_grey", (False, False), 40.) for z in (.4, -1.0, -2.4)]
    out += [loose([[ring(z0, 1.006)[k], ring(z0, 1.006)[(k+1) % 20], ring(z1, 1.006)[(k+1) % 20], ring(z1, 1.006)[k]] for k in (19, 0, 9, 10)], "air_livery_b", (0, 1.98, (z0+z1)/2), 180.) for z0, z1 in ((-3.95, 1.15),)]
    out += [slab([(4.35, .60), (4.40, 1.50), (4.15, 2.62), (3.95, 2.74), (2.20, 2.74), (2.05, 2.60), (2.05, .60)], 2.30, "air_white", .07, 2, "zy"), box((2.06, .92, .03), (0, 2.06, 4.30), PANE, .01, 1).turn(-12.5, X, (0, 2.06, 4.30)), b1((2.34, .30, .16), (0, .62, 4.36), "air_dark", .04)]
    out += [b1((.02, .74, 1.05), (s*1.155, 2.06, 3.30), PANE, 0) for s in (-1, 1)]+[b1((.06, .36, .22), (s*1.36, 2.05, 4.10), "air_dark", .02) for s in (-1, 1)]+[b1((.30, .13, .03), (s*.86, .96, 4.42), "lamp", .01) for s in (-1, 1)]
    out += [b1((.70, .90, 1.3), (s*.88, .98, .7), "air_grey", .03) for s in (-1, 1)]+[b1((.60, .04, 4.6), (0, 2.96, -1.4), "air_grate", 0)]+[lathe([(.24, 0), (.24, .06), (.20, .10), (0, .11)], ALU, 14).move(0, 2.96, z) for z in (.2, -1.4, -3.0)]
    out += [rod((-.60, 1.0, -4.42), (-.60, 2.98, -4.42), .02, ALU, 6), rod((-.20, 1.0, -4.42), (-.20, 2.98, -4.42), .02, ALU, 6)]+[rod((-.60, y, -4.42), (-.20, y, -4.42), .015, ALU, 6) for y in (1.2, 1.5, 1.8, 2.1, 2.4, 2.7)]+[lathe([(.07, 0), (.07, .08), (.04, .13), (0, .14)], "works_yellow", 10).move(0, 2.74, 2.6)]
    return out, {"reach": .8}

@prop
def air_stairs():
    """Steps on wheels up to a door 2.7 m up, their top along +z."""
    n = 14; h = 2.72; out = []
    for i in range(n): out += [b1((1.30, .03, .30), (0, h*(i+1)/n, -2.6+.29*i), "air_grate", 0), b1((1.30, .14, .012), (0, h*(i+1)/n-.08, -2.745+.29*i), "air_white", 0)]
    out += [b1((1.36, .05, 1.2), (0, h, 1.9), "air_grate", .01)]
    for x in (-.70, .70):
        out += [slab([(-2.85, .10), (-2.62, .10), (1.35, h-.16), (2.5, h-.16), (2.5, h+.04), (1.25, h+.04)], .06, "air_vehicle", .01, 1, "zy").move(x), rod((x, 1.10, -2.7), (x, h+1.05, 1.35), .025, ALU), rod((x, h+1.05, 1.35), (x, h+1.05, 2.45), .025, ALU), rod((x, .66, -2.7), (x, h+.58, 1.35), .016, ALU), rod((x, h+.58, 1.35), (x, h+.58, 2.45), .016, ALU)]
        out += [rod((x, h*i/n+.05, -2.7+.29*i), (x, h*i/n+1.06, -2.7+.29*i), .018, ALU, 6) for i in (0, 4, 8, 12)]+[rod((x, h, z), (x, h+1.05, z), .018, ALU, 6) for z in (1.35, 2.45)]+[rod((x, .30, 1.9), (x, h-.1, 1.9), .05, "air_vehicle", 8), rod((x, .32, -.6), (x, 1.55, .0), .04, "air_vehicle", 8), rod((x, .34, 1.9), (x, 1.55, .0), .03, "air_vehicle", 8), b1((.10, .10, 4.2), (x, .32, -.2), "air_vehicle", .01)]
        out += wheel(x*1.15, .24, 1.8, .24, .14)+wheel(x*1.15, .24, -1.6, .24, .14)
    return out

@prop
def air_cone():
    return [b1((.36, .03, .36), (0, .015, 0), "air_dark", .008), lathe([(.13, .03), (.028, .70), (0, .705)], "air_orange", 14), lathe([(.103, .24), (.073, .43)], "air_white", 14)]

@prop
def air_mast():
    """A mast of floodlights over the apron."""
    out = [lathe([(.42, 0), (.42, .06), (.24, .08), (.22, 1.2), (.10, 19.6), (0, 19.62)], "air_grey", 14), b1((.62, 1.0, .5), (0, .5, 0), "air_grey", .03)]
    out += [b1((3.4, .12, .12), (0, 19.2, .16), "air_grey"), b1((2.6, .12, .12), (0, 18.4, .16), "air_grey")]
    for y, xs in ((19.2, (-1.4, -.5, .5, 1.4)), (18.4, (-1.0, 0., 1.0))):
        for x in xs: out += [box((.62, .40, .16), (x, y-.08, .42), "air_dark", .03, 1).turn(35, X, (x, y, .3)), box((.54, .32, .012), (x, y-.08, .507), "lamp", 0, 1).turn(35, X, (x, y, .3))]
    out += [rod((-.16, 1.4, .24), (-.10, 18.6, .16), .014, ALU, 5), rod((.16, 1.4, .24), (.10, 18.6, .16), .014, ALU, 5)]+[rod((-.15, 1.5+.6*i, .24-.005*i), (.15, 1.5+.6*i, .24-.005*i), .010, ALU, 4) for i in range(28)]
    return out

# ---- the control tower

@prop
def air_tower():
    """A fluted shaft with a stair's slot of glass, a cab whose panes lean out, and a low building at its foot. Its door looks along +z."""
    out = []; n = 16
    # The building: a base course, piers between panes, a deep eave.
    out += [b1((22., .5, 14.), (0, .25, 0), "air_base", .03), b1((22.8, .34, 14.8), (0, 4.45, 0), "air_white", .05), b1((21.6, .22, 13.6), (0, 4.72, 0), "air_grey", .02)]
    for s in (-1, 1):
        for along, half, off in ((X, 11., 7.), (Z, 7., 11.)):
            k = 7 if along is X else 4; step = 2*half/k
            for i in range(k+1): c = along*(-half+.24+(2*half-.48)*i/k)+(Z if along is X else X)*s*(off-.16); out.append(b1((.46, 3.8, .32) if along is X else (.32, 3.8, .46), (c.x, 2.4, c.z), "air_pale", .02))
            size = lambda h, d: (2*half-.4, h, d) if along is X else (d, h, 2*half-.4); at = lambda y, d: ((0, y, s*(off-d)) if along is X else (s*(off-d), y, 0))
            out += [b1(size(2.6, .05), at(2.55, .30), PANE, 0), b1(size(.75, .10), at(.88, .26), "air_pale", .01), b1(size(.45, .10), at(4.1, .26), "air_pale", .01)]
            for i in range(k*3): t = -half+.2+(2*half-.4)*(i+.5)/(k*3); c = along*t+(Z if along is X else X)*s*(off-.27); out.append(b1((.05, 2.6, .07) if along is X else (.07, 2.6, .05), (c.x, 2.55, c.z), "air_dark", 0))
    out += [b1((2.2, 2.5, .10), (0, 1.25, 6.93), "air_dark", .01), b1((.94, 2.3, .04), (-.5, 1.22, 6.99), PANE, 0), b1((.94, 2.3, .04), (.5, 1.22, 6.99), PANE, 0), b1((3.4, .16, 1.2), (0, 2.75, 7.35), "air_white", .02)]
    # The shaft.
    flute = lambda y, r: [Vector(((r-(.14 if k % 2 else 0))*math.cos(2*math.pi*k/32), y, (r-(.14 if k % 2 else 0))*math.sin(2*math.pi*k/32))) for k in range(32)]
    ys = [4.6, 10., 16., 22., 28., 34.2]; out += [loft([flute(y, 3.45-.55*(y-4.6)/29.6) for y in ys], "air_shaft", (False, False), 25., Y)]
    for i in range(9): r = 3.45-.55*(3.2*i+2)/29.6; out += [b1((1.10, 2.5, .10), (0, 6.6+3.2*i, r-.03), PANE, .01), b1((1.26, .14, .22), (0, 7.95+3.2*i, r-.02), "air_pale", .02)]
    out += [b1((.14, 28.8, .24), (s*.62, 19.6, 3.13), "air_pale", .02).turn(-1.05, X, (0, 19.6, 3.13)) for s in (-1, 1)]
    # The flare, a gallery with a rail, the cab.
    out += [lathe([(2.95, 34.0), (3.1, 34.8), (3.9, 36.3), (5.5, 37.4), (6.3, 37.6), (6.3, 37.95), (0, 37.95)], "air_shaft", 32), lathe([(4.7, 37.95), (4.75, 38.85), (4.62, 38.85)], "air_pale", 32)]
    pts = lambda y, r, m=n: [Vector((r*math.cos(2*math.pi*(k+.5)/m), y, r*math.sin(2*math.pi*(k+.5)/m))) for k in range(m)]
    low, high = pts(38.85, 4.62), pts(42.0, 5.45)
    out += [loose([[low[k], low[(k+1) % n], high[(k+1) % n], high[k]][::d] for k in range(n) for d in (1, -1)], "glass"), loose([[p*1.0 for p in pts(38.9, 4.5)]], "air_carpet", (0, 30, 0))]
    out += [rod(low[k], high[k], .05, "air_dark", 6) for k in range(n)]+[rod(high[k], high[(k+1) % n], .06, "air_dark", 6) for k in range(n)]
    out += [lathe([(5.2, 42.0), (6.2, 42.15), (6.3, 42.35), (6.2, 42.6), (3.2, 43.05), (0, 43.1)], "air_white", 32), lathe([(0, 41.93), (5.3, 41.93), (5.3, 42.0)], "air_pale", 32)]
    for k in range(32): a = 2*math.pi*k/32; p = Vector((6.18*math.cos(a), 37.95, 6.18*math.sin(a))); q = Vector((6.18*math.cos(a+math.pi/16), 37.95, 6.18*math.sin(a+math.pi/16))); out += [rod(p, p+Y*1.05, .02, "air_grey", 4)]+[rod(p+Y*h, q+Y*h, .018, "air_grey", 4) for h in (.55, 1.05)]
    # Desks round the glass, seats at them, a drum of radar and aerials on the roof.
    for k in range(10): a = 2*math.pi*(k+.5)/10; out += [box((1.9, .80, .62), (0, 39.25, 3.85), "air_dark", .03, 1).turn(math.degrees(a)), box((.62, .40, .05), (-.4, 39.9, 4.0), "ctrl_lit", .01, 1).turn(-14, X, (0, 39.9, 4.0)).turn(math.degrees(a)), box((.62, .40, .05), (.4, 39.9, 4.0), "ctrl_lit", .01, 1).turn(-14, X, (0, 39.9, 4.0)).turn(math.degrees(a)), box((.5, .9, .5), (0, 39.35, 2.7), "suit_dark", .08, 1).turn(math.degrees(a))]
    out += [lathe([(.7, 43.0), (.7, 43.9), (.62, 44.1), (0, 44.15)], "air_white", 20).move(1.4, 0, .8), b1((2.6, .5, .16), (1.4, 44.5, .8), "air_grey", .05), rod((0, 43., 0), (0, 49.4, 0), .07, "air_grey", 8), rod((-1.5, 43., -1.2), (-1.5, 46.8, -1.2), .035, "air_grey", 6), rod((-2.0, 43., 1.0), (-2.0, 46.2, 1.0), .035, "air_grey", 6), rod((-.7, 47.2, 0), (.7, 47.2, 0), .03, "air_grey", 6), lathe([(.14, 49.4), (.14, 49.62), (.08, 49.72), (0, 49.74)], "air_beacon", 10)]
    # Someone is up there at night too: a ring of light over the desks, and lamps under the eaves below.
    out += [b1((1.5, .05, .12), (0, 41.90, 3.3), "lamp", 0).turn(36*k) for k in range(10)]+[b1((2.6, .03, .10), (0, 2.655, 7.6), "lamp", 0)]+[b1((20.6, .03, .10), (0, 4.265, s*7.16), "lamp", 0) for s in (-1, 1)]+[b1((.10, .03, 12.8), (s*11.16, 4.265, 0), "lamp", 0) for s in (-1, 1)]
    return out, {"reach": 1.6}

# ---- the hall

SPAN, EAVES, RISE, BAY = 46., 12.5, 3.6, 12.     # AirPark
R = ((SPAN/2)**2+RISE**2)/(2*RISE); LIGHT = 2.6  # the arch's radius, and half the glass along its crown, by its length
def arc(s, off=0.):
    """(z, y) of a point `s` along the vault from its crown, `off` under its skin."""
    a = s/R; return SPAN/2+(R-off)*math.sin(a), EAVES+RISE-R+(R-off)*math.cos(a)
EDGE, INNER = R*math.asin((SPAN/2+1.3)/R), R*math.asin((SPAN/2-.1)/R)      # where the roof ends, and its lining, inside the wall
def steps(a, b, n): return [a+(b-a)*i/n for i in range(n+1)]

def bent(ss, x0, x1, o0, o1, mat, smooth=40.):
    """A member along the vault from x0 to x1, between two depths under its skin."""
    f = lambda o, s: o(s) if callable(o) else o; rings = []
    for s in ss:
        (za, ya), (zb, yb) = arc(s, f(o0, s)), arc(s, f(o1, s)); rings.append([Vector((x0, ya, za)), Vector((x1, ya, za)), Vector((x1, yb, zb)), Vector((x0, yb, zb))])
    return loft(rings, mat, (True, True), smooth, X)

def sheet(ss, xs, off, mat, up):
    faces = []
    for s, t in zip(ss, ss[1:]):
        (z0, y0), (z1, y1) = arc(s, off), arc(t, off); faces += [[(a, y0, z0), (b, y0, z0), (b, y1, z1), (a, y1, z1)] for a, b in zip(xs, xs[1:])]
    return loose(faces, mat, (0, -200., SPAN/2) if up else (0, 200., SPAN/2), 60., X)

@prop
def air_rib():
    """An arch of glued larch from wall to wall in steel shoes, on a column at either end."""
    deep = lambda s: .16+.55+.50*math.cos(math.pi*s/(2*EDGE)); out = [bent(steps(-EDGE+.5, EDGE-.5, 32), -.15, .15, .16, deep, "hall_lam")]
    for e in (-1, 1):
        z, y = arc(e*(SPAN/2-.75), .16+.55); out += [b1((.34, .62, .42), (0, y-.05, z), "air_dark", .012), b1((.10, .34, .30), (0, y-.45, z), "air_dark", .012), lathe([(.17, 0), (.17, .03), (.115, .05), (.115, y-.60), (.09, y-.56)], "air_pale", 16).move(0, 0, z), lathe([(.24, 0), (.24, .02), (0, .02)], "hall_steel", 16).move(0, 0, z)]
        out += [cyl((s*.17, y+dy, z+dz), (s*.19, y+dy, z+dz), .022, "hall_steel", sides=6, bevel=0) for s in (-1, 1) for dy in (.05, .17) for dz in (-.13, .13)]
    out += [b1((.12, .30, .20), (s*.24, arc(q, .75)[1], arc(q, .75)[0]), "air_dark", .03) for s in (-1, 1) for q in (-11., 11.)]
    return out, {"reach": .5}

@prop
def air_bay():
    """The vault between two arches: a shell with white planks under it, and glass along its crown."""
    half = BAY/2; h = half-.15; out = []
    for e in (-1, 1):
        ss = steps(e*LIGHT, e*EDGE, 14); out += [sheet(ss, [-half, 0, half], 0., "air_roof", True), sheet([e*min(abs(s), INNER) for s in ss], [-h, -4, -1.5, 1.5, 4, h], .16, "air_lining", False)]
        out += [bent(ss, x-.02, x+.02, -.06, 0., "air_roof") for x in steps(-half, half, 10)[:-1]]
        z, y = arc(e*EDGE); out += [b1((BAY-.01, .42, .10), (0, y-.12, z+e*.02), "air_white", .02), b1((BAY-.01, .03, 1.5), (0, arc(e*(EDGE-.7), .24)[1]-.08, arc(e*(EDGE-.7))[0]), "court_soffit", 0)]
        z, y = arc(e*LIGHT, .10); out.append(b1((2*h, .52, .14), (0, y-.02, z), "air_white", .02))
        out += [bent(steps(e*.05, e*LIGHT, 3), x-.035, x+.035, -.03, .16, "air_white") for x in steps(-half, half, 6)[1:-1]]
    out += [b1((2*h, .22, .12), (0, arc(0, .08)[1], SPAN/2), "air_white", .02), sheet(steps(-LIGHT, LIGHT, 6), [-half, half], -.02, "hall_roof", True), sheet(steps(-LIGHT, LIGHT, 6), [-half, half], -.012, "hall_roof", False)]
    return out, {"reach": .5, "floor": False}

@prop
def air_gable():
    """What closes the vault over an end wall: panes between white bars, seen from both sides."""
    w = SPAN/2-.05; k = 24; edge = [arc(R*math.asin(-w/R+2*w/R*i/k), .10) for i in range(k+1)]; out = []
    for i in range(1, k): out.append(b1((.12, edge[i][1]-EAVES+.02, .07), (0, (edge[i][1]+EAVES)/2, edge[i][0]), "air_white", .008))
    for i in range(k): (z0, y0), (z1, y1) = edge[i], edge[i+1]; out += [loose([[(0, EAVES, z0), (0, EAVES, z1), (0, y1, z1), (0, y0, z0)][::d] for d in (1, -1)], "hall_roof")]
    out += [bent([R*math.asin(-w/R+2*w/R*i/k) for i in range(k+1)], -.18, .18, .02, .34, "air_white"), b1((.36, .24, SPAN), (0, EAVES+.02, SPAN/2), "air_white", .01)]
    return out, {"reach": .5, "floor": False}

def lay_along(path):
    """Lay the planks' tile by how far they are from the crown, which the shader wants (lining.gdshader)."""
    raw = bytearray(path.read_bytes()); size = struct.unpack_from("<I", raw, 12)[0]; doc = json.loads(raw[20:20+size]); start = 20+size+8
    def view(i, wide):
        a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; at = start+v.get("byteOffset", 0)+a.get("byteOffset", 0); return np.frombuffer(memoryview(raw)[at:at+a["count"]*wide*4], np.float32).reshape(-1, wide)
    for p in doc["meshes"][0]["primitives"]:
        if doc["materials"][p["material"]]["name"] != "air_lining": continue
        pos, uv = view(p["attributes"]["POSITION"], 3), view(p["attributes"]["TEXCOORD_0"], 2); uv[:] = np.stack([pos[:, 0], np.abs(R*np.arcsin((pos[:, 2]-SPAN/2)/(R-.16)))], -1)
    path.write_bytes(raw)

OAK, STONE, STEEL = "air_oak", "room_solid", "hall_steel"

@prop
def air_desk():
    """One desk of a check-in island, whoever travels on the -z side: a counter with a lower part for a wheelchair, a scale and a belt that
    takes a bag back to the one behind."""
    out = [refine(b1((1.72, .98, .10), (-.72, .50, -.62), OAK, .008), .6), b1((1.80, .04, .40), (-.72, 1.075, -.56), STONE, .012), b1((1.72, .07, .06), (-.72, .035, -.60), "air_dark", .004), b1((.06, 1.04, .78), (-1.55, .52, -.24), "air_white", .01), b1((.06, 1.04, .78), (.11, .52, -.24), "air_white", .01), b1((1.62, .035, .62), (-.72, .74, -.24), "air_white", .008)]
    out += [b1((.42, .27, .025), (-.92, 1.02, -.18), "air_dark", .008), b1((.05, .18, .05), (-.92, .84, -.16), "air_dark", .006), b1((.40, .02, .14), (-.92, .77, -.02), "ctrl_key", .005), b1((.20, .16, .24), (-.28, .84, -.20), "ctrl_case", .02), b1((.16, .09, .20), (-.52, .80, -.24), "ctrl_case", .015)]
    out += [b1((1.60, .012, .012), (-.72, y, -.673), STEEL, 0) for y in (.34, .66)]+[b1((.34, .02, .24), (-.35, 1.10, -.56), "air_livery_a", .004)]
    # Scale, belt and collector.
    out += [b1((.86, .20, 2.0), (.62, .16, -.12), "air_dark", .02), b1((.70, .03, .86), (.62, .285, -.66), STEEL, .008), b1((.66, .02, .92), (.62, .280, .26), "court_rubber", .004)]+[b1((.06, .46, 1.94), (.62+s*.44, .29, -.12), "air_white", .012) for s in (-1, 1)]+[b1((.09, .035, 1.96), (.62+s*.44, .535, -.12), STEEL, .008) for s in (-1, 1)]
    out += [rod((.30, .29, z), (.94, .29, z), .03, STEEL, 8) for z in (-.20, .74)]+[b1((.14, .10, .04), (.62, .62, -1.08), "air_dark", .01), b1((.04, .34, .04), (.62, .42, -1.08), STEEL, .004)]
    out += [b1((3.4, .20, .86), (0, .20, 1.30), "air_dark", .02), b1((3.4, .02, .70), (0, .31, 1.30), "court_rubber", 0)]+[b1((3.4, .26, .05), (0, .38, 1.30+s*.41), STEEL, .008) for s in (-1, 1)]
    return out

@prop
def air_board():
    """The wall behind an island: oak battens on a dark back, a shelf of light, a clear band overhead for a name."""
    w = 13.6; out = [b1((w, 3.5, .10), (0, 1.75, 0), "air_dark", .01), b1((w+.10, .10, .34), (0, 3.55, 0), OAK, .012), b1((w-.2, .03, .06), (0, 3.485, -.13), "lamp", 0)]
    out += [b1((.055, 2.56, .05), (-w/2+.05+(w-.1)*i/96, 1.42, -.07), OAK, .008) for i in range(97)]+[b1((w, .12, .07), (0, .06, -.07), "air_dark", 0), b1((w, .58, .05), (0, 3.08, -.075), "air_livery_a", .006)]
    out += [b1((w, 3.3, .03), (0, 1.70, .06), "air_pale", .006)]+[b1((.055, 2.42, .04), (-w/2+.05+(w-.1)*i/96, 1.34, .092), OAK, 0) for i in range(97)]
    return out

@prop
def air_kiosk():
    """Where people print their own passes: a leaning screen on a slim oak body."""
    return [slab([(-.19, .02), (.17, .02), (.15, 1.02), (-.02, 1.02), (-.13, .92)], .46, OAK, .02, 2, "zy", Y), b1((.52, .02, .46), (0, .01, 0), STEEL, .006), box((.50, .66, .055), (0, 1.22, -.02), "air_white", .025, 2).turn(16, X, (0, 1.0, -.02)), box((.41, .52, .006), (0, 1.25, -.051), "air_dark", .002, 1).turn(16, X, (0, 1.0, -.02)), b1((.22, .05, .03), (0, .84, -.115), "air_dark", .008), b1((.10, .06, .05), (.15, .97, -.10), "ctrl_case", .01), b1((.10, .012, .012), (0, .84, -.133), "ctrl_lit", 0)]

@prop
def air_seats():
    """Four seats and a table on a beam, looking along +z."""
    out = [b1((2.66, .06, .10), (0, .30, 0), "air_grey", .012)]+[slab([(-.27, 0), (.27, 0), (.27, .03), (.05, .07), (.04, .30), (-.04, .30), (-.05, .07), (-.27, .03)], .06, "air_alu", .012, 1, "zy").move(x) for x in (-.86, .86)]
    for x in (-1.05, -.48, .48, 1.05):
        out += [box((.50, .075, .46), (x, .415, .05), "suit_dark", .028, 2), box((.50, .50, .065), (x, .70, -.235), "suit_dark", .028, 2).turn(-13, X, (0, .45, -.2)), b1((.46, .025, .40), (x, .365, .04), "air_alu", .01)]
    out += [slab([(-.19, .37), (-.16, .37), (-.16, .60), (.17, .60), (.17, .37), (.20, .37), (.20, .63), (-.19, .63)], .045, "air_alu", .008, 1, "zy").move(x) for x in (-1.32, -.765, -.195, .195, .765, 1.32)]+[b1((.32, .025, .42), (0, .42, .02), OAK, .008), rod((0, .33, .02), (0, .42, .02), .03, "air_alu")]
    return out

def case(size, mat, at=(0, 0, 0), turn=0., lying=False):
    """A hard case on wheels, or on its side."""
    w, h, d = size; out = [box((w, h, d), (0, h/2+.05, 0), mat, .05, 2)]+[b1((w*.98, .012, d*1.012), (0, .05+h*k, 0), mat, .004) for k in (.2, .35, .5, .65, .8)]+[b1((.012, h*.98, d+.006), (0, h/2+.05, 0), "air_dark", 0), sweep(bend([(-.09, h+.05, 0), (-.09, h+.10, 0), (.09, h+.10, 0), (.09, h+.05, 0)], .02, 2), .010, "air_dark"), b1((.03, .05, .16), (w/2+.012, h*.55, 0), "air_dark", .008)]
    out += [lathe([(0, -.012), (.025, -.010), (.025, .010), (0, .012)], "court_rubber", 8).turn(90, Z).move(x*(w/2-.05), .026, z*(d/2-.05)) for x in (-1, 1) for z in (-1, 1)]
    for p in out:
        if lying: p.turn(90, X).move(0, d/2, -h/2)
        p.turn(turn).move(*at)
    return out

@prop
def air_case(): return case((.46, .66, .27), "air_case_blue")
@prop
def air_cases():
    """A family's bags, stood together."""
    out = case((.44, .62, .26), "air_case_red", (-.42, 0, 0), 8)+case((.38, .50, .22), "air_case_sand", (.10, 0, .06), -14)
    return out+[cushion((.50, .30, .28), (.62, .16, .0), "room_accent_cloth", .03, .07, 4), sweep(bend([(.46, .26, .02), (.50, .46, .02), (.74, .46, .02), (.78, .26, .02)], .06, 3), .012, "air_dark")]

@prop
def air_trolley():
    """A trolley for bags, pushed along +z."""
    tube = lambda pts, r=.014: sweep(bend(pts, .06, 3), r, STEEL); out = []
    for x in (-.27, .27): out += [tube([(x, .14, .44), (x, .14, -.30), (x*.95, .98, -.46)]), rod((x*.98, .42, -.355), (x*.96, .62, -.392), .012, STEEL, 6)]
    out += [rod((-.262, .985, -.46), (.262, .985, -.46), .021, "air_dark", 10)]+[rod((-.27, .14, z), (.27, .14, z), .010, STEEL, 6) for z in (-.28, -.10, .08, .26, .43)]+[rod((-.262, y, -.30-(y-.14)*.19), (.262, y, -.30-(y-.14)*.19), .009, STEEL, 6) for y in (.32, .50, .68)]
    out += [b1((.50, .20, .24), (0, .84, -.34), "air_grate", .01)]+[lathe([(0, -.018), (.062, -.016), (.065, 0), (.062, .016), (0, .018)], "court_rubber", 12).turn(90, Z).move(x, .065, z) for x, z in ((-.25, -.22), (.25, -.22), (0, .40))]
    return out

@prop
def air_rope():
    """A post with a belt drawn to the next, 1.8 m along x."""
    return [lathe([(.17, 0), (.17, .012), (.05, .035), (.027, .05), (.027, .92), (.036, .93), (.036, 1.0), (.02, 1.012), (0, 1.012)], STEEL, 16).move(x, 0, 0) for x in (0, 1.8)]+[b1((1.76, .05, .003), (.9, .955, 0), "air_livery_a", 0)]

@prop
def air_carousel():
    """Where bags come round: a steel skirt, scales of rubber on a slope, and a garden in the middle where the belt goes round."""
    L, W_ = 4.2, 2.5; k = 40; out = []
    ring = lambda r, y: [Vector((math.copysign(L-W_, math.cos(a)) * (1 if abs(math.cos(a)) > 1e-6 else 0)+r*math.cos(a), y, r*math.sin(a))) for a in [2*math.pi*(i+.5)/k for i in range(k)]]
    out += [loft([ring(2.50, 0), ring(2.50, .08)], "air_dark", (False, False), 40.), loft([ring(2.56, .08), ring(2.56, .34), ring(2.52, .37), ring(2.44, .37)], STEEL, (False, False), 40.), loft([ring(1.40, .62), ring(1.36, .66), ring(1.28, .66), ring(1.28, .50)], STEEL, (False, False), 40.)]
    # The scales, each lying over the next.
    n = 58; total = 4*(L-W_)+2*math.pi*1.92
    def at(s, r):
        s = s % total; st = 2*(L-W_); arc_ = math.pi*1.92
        if s < st: return Vector((-(L-W_)+s, 0, -r))
        s -= st
        if s < arc_: a = -math.pi/2+s/1.92; return Vector((L-W_+r*math.cos(a), 0, r*math.sin(a)))
        s -= arc_
        if s < st: return Vector((L-W_-s, 0, r))
        s -= st; a = math.pi/2+s/1.92; return Vector((-(L-W_)+r*math.cos(a), 0, r*math.sin(a)))
    faces = []
    for i in range(n):
        a, b = total*i/n, total*(i+1.12)/n; q = [at(a, 1.38)+Y*.615, at(a, 2.46)+Y*.345, at((a+b)/2, 2.50)+Y*.343, at(b, 2.46)+Y*.375, at(b, 1.38)+Y*.645]; faces.append(q)
    out.append(loose(faces, "court_rubber", (0, -9., 0), 10.))
    out += [loose([ring(1.29, .60)], "hall_soil", (0, -5, 0))]
    r = random.Random(8)
    for i in range(46):
        x, z = r.uniform(-2.6, 2.6), r.uniform(-1.0, 1.0); bm = bmesh.new()
        for j in range(7):
            a = r.uniform(0, math.tau); l = r.uniform(.34, .72); way = Vector((math.cos(a), 0, math.sin(a))); side = Vector((-way.z, 0, way.x))*r.uniform(.035, .06); p = Vector((x, .58, z)); m = p+way*l*.45+Y*l*.75; e = p+way*l*.9+Y*l*.78
            for d in (1, -1): vs = [bm.verts.new(v) for v in ([p, m-side, e, m+side] if d > 0 else [p, m+side, e, m-side])]; bm.faces.new(vs)
        out.append(Part(bm, "room_leaf", Y, 180.))
    return out, {"reach": .5}

@prop
def air_coffee():
    """A bar for coffee, 6 m long: oak and stone before, a machine, glasses of cake, and shelves behind. Whoever is served stands on the -z side."""
    out = [refine(b1((6.0, 1.0, .12), (0, .54, -.70), OAK, .008), .7), b1((6.12, .05, .62), (0, 1.065, -.52), STONE, .015), b1((5.9, .10, .10), (0, .05, -.64), "air_dark", 0)]+[b1((.05, .94, .03), (-2.94+.14*i, .55, -.775), OAK, .008) for i in range(43)]+[b1((.12, 1.04, .70), (s*2.94, .52, -.42), OAK, .01) for s in (-1, 1)]+[rod((-2.8, .20, -.86), (2.8, .20, -.86), .022, "brass", 10)]+[rod((x, .20, -.86), (x, .20, -.74), .014, "brass", 6) for x in (-2.6, 0, 2.6)]
    # The machine, two grinders, cups in stacks.
    m = Vector((-1.7, 1.09, -.48)); out += [box((.86, .20, .50), m+Y*.17, STEEL, .03, 2), box((.86, .22, .46), m+Y*.42, STEEL, .04, 2), b1((.80, .03, .30), m+Vector((0, .05, .05)), "air_dark", .006)]+[lathe([(.045, 0), (.05, .05), (.03, .08), (0, .08)], STEEL, 12).move(*(m+Vector((x, .22, .28)))) for x in (-.22, .22)]+[rod(m+Vector((x, .24, .28)), m+Vector((x, .22, .46)), .014, "air_dark", 6) for x in (-.22, .22)]+[rod(m+Vector((s*.38, .32, .22)), m+Vector((s*.42, .12, .30)), .008, STEEL, 6) for s in (-1, 1)]
    out += [q for x in (-1.05, -.82) for q in (b1((.16, .30, .20), m+Vector((x+1.7, .15, .02)), "air_dark", .02), lathe([(.06, .30), (.095, .50), (.095, .53), (0, .54)], "car_tint", 12).move(*(m+Vector((x+1.7, 0, .02)))))]
    out += [lathe([(0, 0), (.028, 0), (.042, .055), (.038, .055), (.026, .008), (0, .008)], "room_paper", 10).move(-2.05+.10*i, 1.61+.045*j, -.50+.09*k_) for i in range(7) for k_ in (0, 1) for j in range(2 if (i+k_) % 3 else 1)]
    # Cakes under glass.
    out += [b1((1.5, .03, .50), (.55, 1.105, -.52), STEEL, .006), b1((1.5, .02, .46), (.55, 1.30, -.50), "hall_pane", 0), b1((1.52, .03, .52), (.55, 1.52, -.50), STEEL, .006), b1((1.48, .40, .012), (.55, 1.31, -.75), "hall_pane", 0)]+[b1((.02, .42, .50), (.55+s*.75, 1.31, -.50), STEEL, 0) for s in (-1, 1)]
    r = random.Random(2)
    for y in (1.12, 1.31):
        for i in range(9): x = -.08+.157*i; out.append(r.choice([lambda: lathe([(0, 0), (.05, 0), (.058, .05), (.05, .075), (0, .085)], "air_bake", 10), lambda: box((.11, .055, .08), (0, .028, 0), "air_cake", .014, 1), lambda: lathe([(.02, 0), (.055, .02), (.02, .042)], "air_bake", 10)])().move(x, y, -.56+r.uniform(-.02, .10)))
    out += [b1((.26, .20, .03), (1.75, 1.22, -.46), "air_dark", .01), b1((.20, .06, .16), (1.75, 1.12, -.44), "ctrl_case", .01)]+[lathe([(0, 0), (.07, 0), (.085, .14), (.07, .20), (.05, .21), (.05, .24), (0, .245)], "hall_pane", 12).move(2.3+.22*i, 1.09, -.52) for i in range(2)]
    # Behind: a low bench, a dark wall, shelves.
    out += [b1((6.0, .90, .60), (0, .45, .95), OAK, .01), b1((6.0, .04, .64), (0, .92, .95), STONE, .01), b1((6.0, 2.9, .08), (0, 1.45, 1.29), "air_livery_c", .01)]+[b1((4.6, .04, .26), (0, y, 1.13), OAK, .008) for y in (1.50, 1.95)]+[b1((4.4, .02, .03), (0, y-.03, 1.03), "lamp", 0) for y in (1.50, 1.95)]
    for y in (1.52, 1.97):
        for i in range(18): out.append(r.choice([lambda: lathe([(0, 0), (.05, 0), (.055, .13), (.045, .16), (0, .165)], "room_paper", 8), lambda: b1((.10, .20, .08), (0, .10, 0), "air_bag", .012), lambda: lathe([(0, 0), (.045, 0), (.045, .16), (.018, .22), (.018, .27), (0, .275)], "air_bottle", 8)])().move(-2.15+.25*i+r.uniform(-.04, .04), y, 1.12))
    out += [q for x in (-2.0, 0, 2.0) for q in (rod((x, 2.38, -.5), (x, 3.0, -.5), .006, "air_dark", 5), lathe([(.03, .24), (.05, .20), (.19, .02), (.20, 0), (.185, .015), (.04, .19)], "air_livery_c", 16).move(x, 2.16, -.5), lathe([(0, 0), (.05, .03), (0, .09)], "lamp", 8).move(x, 2.20, -.5))]+[b1((6.1, .12, 2.1), (0, 3.05, .30), OAK, .012)]+[b1((.10, 3.0, .10), (s*2.98, 1.5, -.66), "air_dark", .008) for s in (-1, 1)]
    return out, {"reach": .7}

@prop
def air_table():
    return [lathe([(0, .712), (.34, .712), (.35, .722), (.35, .735), (.34, .742), (0, .742)], OAK, 28), lathe([(.24, 0), (.24, .012), (.05, .03), (.03, .05), (.03, .70), (.12, .712)], "air_dark", 18), lathe([(0, 0), (.028, 0), (.042, .055), (.038, .055), (.026, .008), (0, .008)], "room_paper", 12).move(.12, .742, .06), lathe([(0, 0), (.065, .006), (.07, .012), (0, .008)], "room_paper", 14).move(.12, .740, .06)]

@prop
def air_chair():
    """A light chair of bent oak, looking along +z: a round seat, a back in one hoop with a splat."""
    out = [lathe([(0, .430), (.19, .430), (.205, .440), (.205, .452), (.19, .462), (.10, .456), (0, .454)], OAK, 24)]
    for x in (-1, 1): out += [sweep(bend([(x*.15, .435, .13), (x*.17, .40, .15), (x*.19, 0, .19)], .02, 2), .014, OAK)]
    out += [sweep(bend([(-.18, 0, -.235), (-.165, .44, -.165), (-.175, .80, -.235), (.175, .80, -.235), (.165, .44, -.165), (.18, 0, -.235)], .10, 5), .014, OAK)]
    out += [sweep([(.150*math.cos(a), .25, .150*math.sin(a)) for a in [2*math.pi*k/18 for k in range(18)]], .009, OAK, closed=True), slab([(-.05, .455), (.05, .455), (.035, .62), (.06, .79), (-.06, .79), (-.035, .62)], .012, OAK, .004, 1, "xy").turn(-10, X, (0, .455, -.168)).move(0, 0, -.168)]
    return out

@prop
def air_fig():
    """A fig in a round oak tub that one can sit on the edge of, 4 m high."""
    r = random.Random(12); out = [lathe([(.70, .02), (.70, .08), (.98, .08), (.98, .40), (.96, .44), (.74, .44), (.72, .38), (0, .38)], "hall_cast", 28), lathe([(.99, .13), (1.0, .13), (1.0, .36), (.99, .36)], OAK, 28)]
    tips = []
    for i in range(4):
        a = i*1.7+.3; p = [Vector((.08*math.cos(a), .36, .08*math.sin(a)))]
        for j in range(4): p.append(p[-1]+Vector((.10*math.cos(a+j*.7)+.05*math.cos(a), .62-.05*j, .10*math.sin(a+j*.7)+.05*math.sin(a))))
        out.append(sweep(p, [(.034*math.cos(b), .034*math.sin(b)) for b in [2*math.pi*k/7 for k in range(7)]], "green_birch", scale=lambda t: 1.15-.75*t)); tips += p[2:]
        for t in p[2:]:
            for _ in range(2): b = r.uniform(0, math.tau); q = t+Vector((.45*math.cos(b), r.uniform(.15, .45), .45*math.sin(b))); out.append(rod(t, q, .009, "green_birch", 4)); tips += [q, t.lerp(q, .6)]
    bm = bmesh.new()
    for t in tips*7:
        c = t+Vector((r.gauss(0, .17), r.gauss(.06, .15), r.gauss(0, .17))); c.y = max(c.y, 1.82); a = r.uniform(0, math.tau); l = r.uniform(.13, .21); way = Vector((math.cos(a), r.uniform(-.7, .15), math.sin(a))).normalized(); side = way.cross(Y).normalized()*l*.24; sag = Y*-.02
        pts = [c, c+way*l*.45+side, c+way*l+sag, c+way*l*.45-side]
        for d in (1, -1): bm.faces.new([bm.verts.new(v) for v in pts[::d]])
    out.append(Part(bm, "room_leaf", Y, 180.)); out += [Part(_moss(r), "room_leaf", Y, 180.)]
    return out, {"reach": .7, "rays": 24}
def _moss(r):
    bm = bmesh.new()
    for i in range(90):
        a, q = r.uniform(0, math.tau), .66*math.sqrt(r.random()); c = Vector((q*math.cos(a), .38, q*math.sin(a))); b = r.uniform(0, math.tau); l = r.uniform(.08, .20); way = Vector((math.cos(b), 1.2, math.sin(b))).normalized(); side = Vector((-math.sin(b), 0, math.cos(b)))*l*.2
        for d in (1, -1): bm.faces.new([bm.verts.new(v) for v in [c, c+way*l*.6+side, c+way*l+Vector((math.cos(b), 0, math.sin(b)))*l*.3, c+way*l*.6-side][::d]])
    return bm

@prop
def air_stand():
    """What the three live screens hang in: two posts and a beam, 15 m long, its middle at 0."""
    return [b1((.16, 5.4, .16), (x, 2.7, 0), "air_dark", .012) for x in (-9.6, 9.6)]+[b1((19.4, .22, .16), (0, 5.42, 0), "air_dark", .012)]

if __name__ == "__main__":
    main(); argv = sys.argv[sys.argv.index("--")+1:]
    if "air_bay" in (argv[1:] or PROPS): lay_along(pathlib.Path(argv[0]).resolve()/"air_bay.glb")

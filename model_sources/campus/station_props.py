"""The station's models. x runs along the platform, y up from its floor, z from the track to the street,
as in Station's plot; what hangs from the vault or stands under it has the plot's own w as its z."""
import json, struct, sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import numpy as np
import kit
from kit import *

BAY = 92/15     # Station.RIB
TRACK_BEAM, STREET_BEAM = 3.6, 3.92     # tops of the beams the arches stand on
DEEP = .15                              # from the skin to the back of an arch: bars, then purlins

# ---- the vault's line (Station._arch), by distance along it from the track

def _arch(t):
    a = math.pi*t
    return (4.4-7.8*math.cos(a), 3.55+4.1*max(math.sin(a), 0.)**.82*(1+.10*math.cos(a)))

FINE = np.array([_arch(i/6000) for i in range(6001)])
RUN = np.concatenate([[0.], np.cumsum(np.hypot(*np.diff(FINE, axis=0).T))])
CROWN = float(RUN[3000]); SLOT = float(RUN[2400])

def on(s, off=0.):
    """The point `off` inside the skin at `s`."""
    p = np.array([np.interp(s, RUN, FINE[:, k]) for k in (0, 1)]); n = into(s)
    return p+n*off

def into(s):
    a, b = (np.array([np.interp(min(max(s+e, 0.), RUN[-1]), RUN, FINE[:, k]) for k in (0, 1)]) for e in (-.05, .05))
    d = (b-a)/np.linalg.norm(b-a)
    return np.array([d[1], -d[0]])

def where(y, street):
    """How far along the arch is at height y on one side."""
    half = slice(3000, 6001) if street else slice(0, 3001)
    h, r = FINE[half, 1], RUN[half]
    return float(np.interp(y, h[::-1], r[::-1]) if street else np.interp(y, h, r))

FOOT, TOE = where(TRACK_BEAM+.12, False), where(STREET_BEAM+.12, True)
ROWS = [CROWN+.10+(TOE+.02-CROWN-.10)*i/6 for i in range(7)]      # where the panes meet
LANE = float(on(ROWS[1])[0])                                      # what hangs, hangs from the first purlin
HOOK = float(on(ROWS[1], .185)[1])

def flight(ss, x0, x1, o0, o1, mat, chamfer=0., smooth=40., flat=False):
    """A member bent along the arch: from x0 to x1, its outer face `o0(s)` inside the skin and its inner `o1(s)`.
    `flat` takes the panes' facets instead of the curve."""
    f = lambda o, s: o(s) if callable(o) else o
    c = chamfer; bm = bmesh.new(); rings = []
    for i, s in enumerate(ss):
        p, n = on(s), into(s)
        if flat:
            a, b = on(ss[max(i-1, 0)]), on(ss[min(i+1, len(ss)-1)]); u = (p-a)/(np.linalg.norm(p-a) or 1.); v = (b-p)/(np.linalg.norm(b-p) or 1.)
            d = u+v; d /= np.linalg.norm(d); n = np.array([d[1], -d[0]])
        a, b = f(o0, s), f(o1, s)
        shape = [(x0+c, a), (x1-c, a), (x1, a+c), (x1, b-c), (x1-c, b), (x0+c, b), (x0, b-c), (x0, a+c)] if c else [(x0, a), (x1, a), (x1, b), (x0, b)]
        rings.append([bm.verts.new((x, p[1]+n[1]*o, p[0]+n[0]*o)) for x, o in shape])
    k = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(k): bm.faces.new((a[i], a[(i+1) % k], b[(i+1) % k], b[i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, X if len(ss) < 3 else None, smooth)

def skin(ss, xs, off, mat, out=False, smooth=60.):
    """One face of a sheet along the arch, seen from under it or, with `out`, from above."""
    bm = bmesh.new(); rows = [[bm.verts.new((x, on(s, off)[1], on(s, off)[0])) for x in xs] for s in ss]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(xs)-1):
            f = [a[i], a[i+1], b[i+1], b[i]]
            bm.faces.new(f if out else f[::-1])
    bm.normal_update(); mid = bm.faces[:][0] if bm.faces.ensure_lookup_table() is None else None
    s = (ss[0]+ss[1])*.5; n = into(s); want = Vector((0, n[1], n[0]))*(-1 if out else 1)
    if mid.normal.dot(want) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return Part(bm, mat, X, smooth)

def across(s, off, size, mat="hall_bar", x=0., bevel=.004, segments=1):
    """A bar along the hall: `size` is its length, its width along the arch and its depth, centred `off` inside the skin."""
    p, n = on(s, off), into(s)
    b = box((size[0], size[2], size[1]), (0, 0, 0), mat, bevel, segments, grain=X)
    b.turn(math.degrees(math.atan2(n[0], n[1])), X)
    return b.move(x, p[1], p[0])

def bolts(points, normal, radius, mat="hall_case"):
    """Hexagon heads, for where nobody comes nearer than a few metres."""
    n = Vector(normal).normalized(); out = []
    for p in points:
        b = lathe([(radius, 0), (radius, radius*.7), (0, radius*.7)], mat, 6, n)
        bmesh.ops.rotate(b.bm, verts=b.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(n).to_matrix()); out.append(b.move(*p))
    return out

def steps(a, b, n): return [a+(b-a)*i/n for i in range(n+1)]

def depth_of(s):
    """An arch is deepest over the platform and lightest at its pins."""
    return .24+.17*math.sin(math.pi*min(max((s-FOOT)/(TOE-FOOT), 0.), 1.))**.8

@prop
def hall_rib():
    """An arch of glued larch between steel shoes, the glazing bar that rides on it, a loudspeaker and a lamp."""
    out = [flight(steps(FOOT, TOE, 30), -.08, .08, DEEP, lambda s: DEEP+depth_of(s), "hall_lam", .010)]
    out.append(flight(ROWS, -.03, .03, .004, DEEP+.01, "hall_bar", flat=True))
    out.append(flight(ROWS, -.034, .034, -.016, -.004, "hall_bar", flat=True))
    for s, top in ((FOOT, TRACK_BEAM), (TOE, STREET_BEAM)):
        mid = on(s, DEEP+depth_of(s)*.5); z = float(mid[0])
        out.append(box((.34, .022, .22), (0, top+.011, z), "hall_case", 0.))
        for x in (-.088, .088):
            out.append(box((.014, .34, .20), (x, top+.185, z), "hall_case", 0.))
            out += bolts([(x*1.08, top+y, z+e) for y in (.22, .31) for e in (-.055, .055)], (x, 0, 0), .013)
        out.append(cyl((-.115, top+.085, z), (.115, top+.085, z), .026, "hall_case", sides=10, bevel=0))
        out += bolts([(x, top+.022, z+e) for x in (-.135, .135) for e in (-.07, .07)], (0, 1, 0), .014)
    # Plates where the two halves were joined on site.
    for x in (-.084, .084):
        s = CROWN+.9; p, n = on(s, DEEP+depth_of(s)*.5), into(s)
        plate = box((.010, .22, .62), (0, 0, 0), "hall_case", .003, 1).turn(math.degrees(math.atan2(n[0], n[1])), X)
        out.append(plate.move(x, float(p[1]), float(p[0])))
        d = np.array([-n[1], n[0]])
        spots = [p+d*a+n*b for a in (-.24, -.12, .12, .24) for b in (-.06, .06)]
        out += bolts([(x*1.05, float(q[1]), float(q[0])) for q in spots], (x, 0, 0), .012)
    s = where(5.15, True); p = on(s, DEEP+.12); y, z = float(p[1]), float(p[0])
    out.append(box((.05, .06, .06), (.10, y, z), "hall_case", .004, 1))
    out.append(cyl((.17, y+.09, z+.03), (.17, y-.12, z-.05), .062, "hall_case", sides=12, bevel=.006))
    out.append(cyl((.17, y-.115, z-.048), (.17, y-.125, z-.052), .052, "hall_bar", sides=12, bevel=0))
    out.append(box((.05, .06, .06), (-.10, y, z), "hall_case", .004, 1))
    horn = box((.15, .26, .13), (-.195, y, z-.02), "hall_case", .014, 2).turn(-18, X, (-.195, y, z)); out.append(horn)
    out.append(box((.115, .20, .004), (-.195, y-.01, z-.088), "hall_case", .002, 1).turn(-18, X, (-.195, y, z)))
    return out, {"reach": .35}

@prop
def hall_bay():
    """The vault between two arches: a white shell with planks and a slot of light under it, then six rows of panes."""
    half = BAY/2; in_ = half-.082; out = []
    base = where(TRACK_BEAM, False)
    out.append(skin(steps(base, CROWN, 14), [-half, half], -.012, "hall_bar", True))
    for i in range(7): out.append(flight(steps(base, CROWN-.12, 7), -half+BAY*(i+.5)/7-.010, -half+BAY*(i+.5)/7+.010, -.055, -.010, "hall_bar"))
    out.append(skin(steps(FOOT-.10, CROWN-.13, 15), [-in_, -1.9, -.8, .8, 1.9, in_], .13, "hall_lining"))
    # The lips of the slot the lining's shader lights.
    for e in (-1, 1): out.append(across(SLOT+e*.074, .134, (2*in_, .012, .028), bevel=.003))
    # The beam under the ridge, where the panes begin.
    out.append(across(CROWN-.02, .115, (2*in_, .22, .20), "hall_bar", bevel=.010))
    out.append(across(CROWN-.03, -.030, (BAY, .34, .030), "hall_bar", bevel=.004))
    for x in (-BAY/6, BAY/6):
        out.append(flight(ROWS, x-.025, x+.025, .004, .080, "hall_bar", flat=True))
        out.append(flight(ROWS, x-.027, x+.027, -.016, -.004, "hall_bar", flat=True))
    for s in ROWS[1:6]:
        out.append(across(s, .040, (BAY-.06, .05, .072), bevel=0.)); out.append(across(s, -.010, (BAY-.06, .054, .012), bevel=0.))
        out.append(across(s, .130, (2*in_, .07, .11), bevel=.007))
        for e in (-1, 1): out.append(across(s, .135, (.008, .13, .15), "hall_bar", x=e*(in_+.001), bevel=0.))
    # The gutter along the street, and the sill the panes stand on.
    z = float(on(ROWS[6])[0])
    out.append(box((BAY-.012, .10, .16), (0, STREET_BEAM+.05, z+.07), "hall_bar", .008, 1, X))
    out.append(box((2*in_, .115, .05), (0, STREET_BEAM+.0575, z-.03), "hall_bar", .005, 1, X))
    for j in range(6):
        for a, b in ((-half+.03, -BAY/6-.025), (-BAY/6+.025, BAY/6-.025), (BAY/6+.025, half-.03)):
            for up in (True, False): out.append(skin([ROWS[j], ROWS[j+1]], [a, b], .001 if up else .002, "hall_roof", up))
    return out, {"reach": .35}

@prop
def hall_verge():
    """The trim that closes the vault's ends."""
    ss = steps(where(TRACK_BEAM, False), where(STREET_BEAM, True), 32)
    return [flight(ss, -.055, .055, -.05, .20, "hall_bar", .012), flight(ss, -.07, .07, -.066, -.046, "hall_bar")], {"reach": .3}

# ---- the platform

def clean(outline): return [p for i, p in enumerate(outline) if p != outline[i-1]]

@prop
def hall_planter():
    """A cast trough on a recessed foot, with a coping and a steel edge to the soil."""
    out = [box((4.44, .05, .79), (0, .025, 0), "hall_soil", .002, 1)]
    for i in range(3): out.append(refine(box((1.525, .40, .93), (-1.533+1.533*i, .25, 0), "hall_cast", .010, 2, X), .5))
    for z in (-.42, .42):
        for i in range(3): out.append(box((1.527, .065, .11), (-1.533+1.533*i, .482, z), "hall_cast", .009, 2, X))
    for x in (-2.245, 2.245): out.append(box((.11, .065, .73), (x, .482, 0), "hall_cast", .009, 2, Z))
    for z in (-.362, .362): out.append(box((4.38, .075, .005), (0, .485, z), "hall_steel", .001, 1, X))
    for x in (-2.187, 2.187): out.append(box((.005, .075, .72), (x, .485, 0), "hall_steel", .001, 1, Z))
    out.append(refine(box((4.37, .02, .72), (0, .468, 0), "hall_soil", .0, 1), .4))
    return out

@prop
def hall_sedge():
    """Two kinds of sedge in clumps, and a low creeping one between them: every blade a strip folded over."""
    r = random.Random(4); out = []
    def tuft(x, z, n, tall, spread, wide, y0=.47):
        bm = bmesh.new()
        for _ in range(n):
            a = r.uniform(0, math.tau); h = tall*r.uniform(.6, 1.1); lean = spread*r.uniform(.25, 1.); w = wide*r.uniform(.7, 1.2)
            way = Vector((math.cos(a), 0, math.sin(a))); side = Vector((-way.z, 0, way.x)); foot = Vector((x, y0, z))+way*r.uniform(0, .035)
            pts = [foot+way*lean*t**1.8+Y*h*(t-.38*(lean/tall)*t**3) for t in (0, .4, .75, 1.)]
            for p in pts: p.x = max(-2.2, min(2.2, p.x)); p.z = max(-.45, min(.45, p.z))
            rows = [(bm.verts.new(p-side*w*k), bm.verts.new(p+side*w*k)) for p, k in zip(pts[:3], (.8, 1., .65))]; tip = bm.verts.new(pts[3])
            for (a0, a1), (b0, b1) in zip(rows, rows[1:]): bm.faces.new((a0, a1, b1, b0))
            bm.faces.new((rows[2][0], rows[2][1], tip))
        return Part(bm, "hall_sedge", Y, 180.)
    for i in range(27):
        x = -2.08+4.16*i/26+r.uniform(-.06, .06); z = r.choice((-1, 1))*r.uniform(.02, .21)
        out.append(tuft(x, z, 17, r.uniform(.30, .44), r.uniform(.18, .30), .0044))
    for i in range(26): out.append(tuft(-2.12+4.24*i/25+r.uniform(-.05, .05), (-1)**i*r.uniform(.20, .31), 9, .13, .15, .0065))
    return out, {"reach": .16, "rays": 24, "shade": .8}

def door(n):
    """What a pair of screen doors has besides its jambs: a ribbed sill, and the cover of its machinery with its number."""
    out = [refine(box((1.72, .008, .52), (0, .004, -.02), "hall_tread", .002, 1, X), .5)]
    for z in (-.285, .245): out.append(box((1.72, .010, .012), (0, .005, z), "hall_steel", .002, 1))
    out.append(box((1.94, .40, .30), (0, 2.49, 0), "hall_case", .012, 2))
    out.append(box((1.90, .012, .31), (0, 2.335, 0), "hall_case", .002, 1))
    for z in (-1, 1):
        out.append(box((1.72, .30, .008), (0, 2.51, .153*z), f"hall_number_{n}", .001, 1))
        out += screws([(x, y, .151*z) for x in (-.92, .92) for y in (2.36, 2.64)], (0, 0, z), .006, "hall_steel", 8)
    return out

@prop
def hall_door_1(): return door(1)

@prop
def hall_door_2(): return door(2)

@prop
def hall_map():
    """The island on a board between two posts."""
    out = []
    for x in (-.47, .47):
        out.append(box((.05, 2.02, .07), (x, 1.01, 0), "hall_case", .008, 2)); out.append(box((.14, .012, .20), (x, .006, 0), "hall_case", .003, 1))
        out += screws([(x+a, .012, b) for a in (-.05, .05) for b in (-.08, .08)], (0, 1, 0), .008, "hall_case", 6)
    out.append(box((.89, 1.46, .045), (0, 1.24, 0), "hall_case", .006, 2))
    for z in (-1, 1): out.append(box((.80, 1.30, .004), (0, 1.24, .024*z), "hall_map", .0, 1))
    for x in (-.408, .408): out.append(box((.016, 1.332, .014), (x, 1.24, .026), "hall_case", .003, 1))
    for y in (.582, 1.898): out.append(box((.80, .016, .014), (0, y, .026), "hall_case", .003, 1))
    out.append(box((.89, .03, .11), (0, 1.985, .02), "hall_case", .008, 2))
    return out

@prop
def hall_help():
    """A post to call the station desk from."""
    out = [box((.34, .014, .26), (0, .007, 0), "hall_case", .003, 1), box((.26, 1.52, .15), (0, .774, 0), "hall_case", .022, 3)]
    out += screws([(x, .014, z) for x in (-.15, .15) for z in (-.105, .105)], (0, 1, 0), .008, "hall_case", 6)
    out.append(box((.176, .40, .004), (0, 1.27, .076), "hall_help", .001, 1))
    out.append(box((.19, .20, .010), (0, .94, .076), "hall_case", .004, 2))
    for i in range(5): out.append(box((.10, .006, .004), (0, .965+.014*i, .082), "hall_case", .001, 1))
    out.append(cyl((0, .895, .080), (0, .895, .089), .023, "hall_help", sides=20, bevel=.003)); out.append(cyl((0, .895, .080), (0, .895, .084), .030, "hall_case", sides=20))
    out.append(cyl((.055, 1.02, .080), (.055, 1.02, .083), .008, "hall_case", sides=12))
    return out

@prop
def hall_bins():
    """Three bins in one steel case, each with its own mouth."""
    out = [box((.98, .05, .34), (0, .025, 0), "hall_case", .003, 1)]
    for i in range(3):
        x = -.335+.335*i
        out.append(refine(box((.327, .70, .40), (x, .405, 0), "hall_frame", .006, 2, X), .4))
        out.append(box((.040, .010, .006), (x+.10, .70, .203), "hall_case", .002, 1))
        out.append(box((.256, .110, .004), (x, .835, .186), "hall_labels", .001, 1))
        out.append(box((.327, .15, .372), (x, .835, 0), "hall_case", .004, 2))
        mouth = rounded(.20, .10, .049, 5) if i != 1 else rounded(.13, .13, .0649, 7)
        out.append(slab([(a, b) for a, b in mouth], .012, "hall_case", .001, 1, "xz").move(x, 1.004, -.02))
        ring = [(a*1.10, b*1.18) for a, b in mouth]
        out.append(sweep([(x+a, 1.006, -.02+b) for a, b in ring], .006, "hall_steel", True))
    out.append(box((1.0, .09, .42), (0, .955, 0), "hall_steel", .010, 2, X))
    return out

def hangers(xs, z, top, foot, y0=0.):
    out = []
    for x in xs:
        out.append(cyl((x, foot, z), (x, HOOK, z), .011, "hall_case", sides=10)); out.append(cyl((x, foot, z), (x, foot+.05, z), .022, "hall_case", sides=12))
        out.append(box((.09, .014, .09), (x, HOOK-.005, z), "hall_case", .002, 1))
    return out

def board(name):
    """What leaves next, on both sides of a case hung over the way in."""
    out = [box((2.08, .52, .15), (0, 3.06, 0), "hall_case", .016, 3), box((1.94, .425, .158), (0, 3.06, 0), "hall_case", .004, 1)]
    for z in (-1, 1): out.append(box((1.90, .401, .004), (0, 3.06, .080*z), name, 0., 1))
    return out+hangers((-.85, .85), 0, HOOK, 3.32)

@prop
def hall_next_launch(): return board("hall_next_launch")

@prop

@prop
def hall_ways():
    """Where the trains and the way out are, for someone coming along the platform, and on its back the station's name."""
    return [box((1.58, .56, .07), (0, 3.02, 0), "hall_case", .012, 2), box((1.50, .497, .004), (0, 3.02, .036), "hall_ways", 0., 1), box((1.50, .497, .004), (0, 3.02, -.036), "hall_here", 0., 1)]+hangers((-.6, .6), 0, HOOK, 3.30)

@prop
def hall_clock():
    out = [cyl((0, 3.12, -.055), (0, 3.12, .055), .33, "hall_case", sides=40, bevel=.012), cyl((0, 3.12, -.066), (0, 3.12, .066), .305, "hall_case", sides=40, bevel=.004)]
    out.append(cyl((0, 3.12, -.068), (0, 3.12, .068), .290, "hall_clock", sides=40, bevel=.0))
    return out+hangers((0,), 0, HOOK, 3.44)

# ---- the guideway: x across the track, y up from the car's floor, z along it

def tee():
    half = [(0, -.62), (.74, -.62), (.76, -.64), (.82, -.64), (.84, -.62), (1.12, -.62), (1.215, -.70), (1.215, -1.02), (1.15, -1.09), (.98, -1.09), (.72, -1.38), (.72, -1.92)]
    return (half+[(-x, y) for x, y in half[:0:-1]])[::-1]

@prop
def hall_girder():
    """Twelve metres of guideway: a concrete T, slide rails, side rails that guide, and the motor's stator under its edges."""
    out = [slab(tee(), 11.965, "hall_beam", .014, 1, "xy", Z)]
    for s in (-1, 1):
        out.append(box((.20, .014, 11.95), (.97*s, -.614, 0), "hall_rail", .003, 1, Z))
        out.append(box((.022, .25, 11.95), (1.224*s, -.86, 0), "hall_rail", .004, 1, Z))
        for i in range(8): out.append(box((.16, .075, 1.46), (1.065*s, -1.127, -5.25+1.5*i), "dark", 0., 1, Z))
        for i in range(8): out.append(box((.17, .02, .05), (1.065*s, -1.085, -5.98+1.5*i), "hall_rail", 0.))
    # Power and signals along one side, on brackets; the drain of the deck through the other.
    out.append(box((.15, .17, 11.96), (.815, -1.62, 0), "hall_rail", .008, 1, Z)); out.append(box((.17, .022, 11.96), (.815, -1.527, 0), "hall_rail", .004, 1, Z))
    for i in range(8): out.append(box((.15, .03, .06), (.80, -1.72, -5.25+1.5*i), "hall_rail", 0.))
    for z in (-3., 3.): out.append(cyl((-.70, -1.50, z), (-.86, -1.54, z), .035, "hall_rail", sides=10))
    for i in range(10): out.append(box((.46, .035, 1.18), (0, -.607, -5.4+1.2*i), "hall_beam", .008, 1, Z))
    return out, {"floor": False, "reach": .45}

@prop
def hall_girder_far():
    """The same from more than a hundred metres off."""
    out = [slab([p for p in tee() if abs(p[0]) not in (.76, .82, .74, .84, 1.15)], 12., "hall_beam", 0., 1, "xy", Z)]
    for s in (-1, 1): out.append(box((.03, .33, 12.), (1.215*s, -.93, 0), "hall_rail", 0., 1, Z))
    return out, {"floor": False, "reach": .45}

@prop
def hall_pier():
    """A hammerhead on a shaft long enough for the deepest water under the line."""
    head = [(-1.30, -2.06), (-1.30, -2.42), (-.86, -3.10), (.86, -3.10), (1.30, -2.42), (1.30, -2.06)]
    out = [slab(head, 1.36, "hall_pier", .04, 1, "xy", X)]
    shaft = [(-.74, -.55), (.74, -.55), (.86, -.43), (.86, .43), (.74, .55), (-.74, .55), (-.86, .43), (-.86, -.43)]
    out.append(refine(slab(shaft, 16.9, "hall_pier", .0, 1, "xz", Y).move(y=-3.08-8.45), 9.))
    for x in (-.52, .52):
        out.append(box((.52, .07, .62), (x, -2.03, 0), "hall_pier", .01, 1)); out.append(box((.40, .055, .46), (x, -1.965, 0), "dark", .01, 1))
        out.append(box((.44, .012, .50), (x, -1.93, 0), "dark", .002, 1))
    return out, {"floor": False, "reach": .6}

@prop
def hall_bed():
    """The floor of the cutting: ballast between a cable trough and a drain. Its top is .9 m below the beam's."""
    out = [refine(box((5.0, .30, 12.), (0, -1.80, 0), "hall_ballast", 0., 1, Z), 3.)]
    for i in range(10):
        out.append(box((.46, .30, 1.186), (2.35, -1.70, -5.4+1.2*i), "hall_cast", .008, 1, Z)); out.append(box((.40, .05, 1.180), (2.35, -1.535, -5.4+1.2*i), "hall_cast", .010, 1, Z))
    for x in (-2.18, -2.62): out.append(box((.09, .36, 11.98), (x, -1.70, 0), "hall_cast", .012, 1, Z))
    out.append(box((.36, .02, 12.), (-2.40, -1.66, 0), "hall_ballast", 0., 1, Z))
    return out, {"floor": False, "reach": .4}

@prop
def hall_mouth():
    """Where the line goes into the hill. z = 0 is the face, the hill toward +z, the station toward -z."""
    out = []
    def wall(outline, z0, z1, bevel=.03): return slab(outline, z1-z0, "hall_form", bevel, 2, "xy", X).move(z=(z0+z1)*.5)
    for s in (-1, 1):
        w = [(3.0*s, -2.2), (3.0*s, 3.55), (2.35*s, 4.2), (0, 4.2), (0, 5.9), (6.1*s, 5.9), (6.1*s, -2.2)]
        out.append(refine(wall(w if s > 0 else w[::-1], 0., .9), 1.6))
        out.append(box((6.32, .30, 1.24), (3.16*s, 6.05, .40), "hall_cast", .03, 2, X)); out.append(box((.16, .30, .9), (6.0*s, 6.05, .40), "hall_cast", .03, 2))
        # A band of trim round the mouth, the walls of the first rings, and the wing that holds back the hill.
        rim = [(3.0*s, -2.2, -.02), (3.0*s, 3.55, -.02), (2.35*s, 4.2, -.02), (0, 4.2, -.02)]
        out.append(sweep(rim, [(-.02, -.05), (.24, -.05), (.24, .05), (-.02, .05)] if s > 0 else [(-.24, -.05), (.02, -.05), (.02, .05), (-.24, .05)], "hall_cast"))
        for i in range(3):
            z0 = .9+1.2*i
            out.append(box((.30, 5.75, 1.18), (3.15*s, .67, z0+.59), "hall_form", .01, 1, Z)); out.append(box((.92, .30, 1.18), (2.80*s, 3.98, z0+.59), "hall_form", .01, 1, Z).turn(-45*s, Z, (2.80*s, 3.98, z0+.59)))
        out.append(box((.10, .16, .30), (2.93*s, 2.6, 1.9), "hall_steel", .01, 2)); out.append(box((.02, .10, .24), (2.875*s, 2.6, 1.9), "lamp", .004, 1))
        out.append(cyl((2.92*s, 1.55, .3), (2.92*s, 1.55, 4.4), .05, "hall_steel", sides=10)); out.append(cyl((2.92*s, 1.40, .3), (2.92*s, 1.40, 4.4), .035, "hall_steel", sides=10))
        wing = [(0, -2.4), (8.2, -2.4), (8.2, .55), (7.2, .55), (1.2, 5.2), (0, 5.2)]
        q = refine(slab(wing[::-1], .45, "hall_form", .03, 2, "xy", X), 1.6)
        top = sweep([(0, 5.24, 0), (1.22, 5.24, 0), (7.22, .59, 0), (8.28, .59, 0)], [(-.30, -.07), (.30, -.07), (.30, .07), (-.30, .07)], "hall_cast")
        for part in (q, top): out.append(part.turn(66, Y).move(6.0, 0, .2) if s > 0 else part.turn(114, Y).move(-6.0, 0, .2))
    for i in range(3): out.append(box((4.9, .30, 1.18), (0, 4.35, 1.49+1.2*i), "hall_form", .01, 1, X))
    out.append(box((12.0, .30, 9.), (0, 5.75, 5.2), "hall_form", .02, 1, Z))
    for s in (-1, 1): out.append(box((.30, 8., 9.), (5.9*s, 1.8, 5.2), "hall_form", .02, 1, Z))
    # A rail for whoever clears the drain above.
    for i in range(9): out.append(cyl((-5.8+1.45*i, 6.2, .5), (-5.8+1.45*i, 7.25, .5), .024, "hall_steel", sides=8))
    for y in (6.72, 7.25): out.append(cyl((-5.85, y, .5), (5.85, y, .5), .024, "hall_steel", sides=8))
    return out, {"floor": False, "reach": 1.4}

# ---- surfaces that follow the arch

def lay_along(path, mats):
    """Give a model's bent surfaces the arch's own measure: u along the timber for the arches, v along the
    arch for the planks. The kit measures along straight lines only."""
    raw = bytearray(path.read_bytes()); n = struct.unpack_from("<I", raw, 12)[0]; doc = json.loads(raw[20:20+n]); start = 28+n
    def view(i, wide):
        a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; at = start+v.get("byteOffset", 0)+a.get("byteOffset", 0)
        return np.frombuffer(memoryview(raw)[at:at+a["count"]*wide*4], np.float32).reshape(-1, wide)
    for p in doc["meshes"][0]["primitives"]:
        name = doc["materials"][p["material"]]["name"]
        if name not in mats: continue
        pos, nor, uv = (view(p["attributes"][k], w) for k, w in (("POSITION", 3), ("NORMAL", 3), ("TEXCOORD_0", 2)))
        zy = pos[:, [2, 1]]; near = np.array([np.argmin(((FINE-q)**2).sum(1)) for q in zy]); s = RUN[near]
        off = np.hypot(*(zy-FINE[near]).T); side = np.abs(nor[:, 0]) > .7
        uv[:] = np.stack([s, np.where(side, off, pos[:, 0])] if name == "hall_lam" else [pos[:, 0], s], -1)
    path.write_bytes(raw)

if __name__ == "__main__":
    main(); argv = sys.argv[sys.argv.index("--")+1:]
    for name in argv[1:] or PROPS:
        if name in ("hall_rib", "hall_bay"): lay_along(pathlib.Path(argv[0]).resolve()/f"{name}.glb", ("hall_lam", "hall_lining"))
    print("PROP vault: slot %.4f, lane %.4f, hook %.4f, feet %.4f %.4f" % (SLOT, LANE, HOOK, on(FOOT, DEEP)[0], on(TOE, DEEP)[0]))

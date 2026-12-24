"""What stands in the Launch area: the suit-up building, launch control, the forecourt, the van and the pads.

In a hall's plot +z here is turned toward whoever uses the thing, so a bay, a bench or a console
faces +z. A screen's middle is its model's origin, which display.gdshader measures from.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *

TAU = math.tau

def b(size, at, mat="metal", bevel=.004, grain=None):
    """A box with one cut to its edges, or none where nobody could see it."""
    return box(size, at, mat, bevel=bevel if min(size) > .009 else 0, segments=1, grain=grain)

def hexed(r, n=6):
    """The section of a thin rod, for sweep()."""
    return [(r*math.cos(TAU*k/n), r*math.sin(TAU*k/n)) for k in range(n)]

def bar(a, z, r, mat, sides=8):
    """A thin rod, its ends cut square."""
    a, z = Vector(a), Vector(z); y = z-a; p = lathe([(0, 0), (r, 0), (r, y.length), (0, y.length)], mat, sides, y.normalized())
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(y.normalized()).to_matrix())
    return p.move(*a)

_sweep = sweep
def sweep(path, shape, *more, **named):
    """The kit's, with no more sides to a round section than its size can show."""
    return _sweep(path, hexed(shape, 6 if shape < .009 else 8 if shape < .02 else 10) if isinstance(shape, (int, float)) else shape, *more, **named)

def shape(part, f):
    """Move every corner by f(Vector)."""
    for v in part.bm.verts: v.co = Vector(f(v.co))
    return part

def loft(rings, mat, caps=True, grain=None, smooth=50.):
    """A skin over closed rings of as many points each."""
    bm = bmesh.new(); rows = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rows[0])
    for lo, hi in zip(rows, rows[1:]):
        for i in range(n): bm.faces.new((lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]))
    if caps: bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, grain, smooth)

def oval(y, rx, rz, x=0., z=0., sides=20, power=2.4):
    """A level ring, squarer than an ellipse as `power` grows."""
    out = []
    for i in range(sides):
        c, s = math.cos(TAU*i/sides), math.sin(TAU*i/sides)
        out.append((x+rx*math.copysign(abs(c)**(2/power), c), y, z+rz*math.copysign(abs(s)**(2/power), s)))
    return out

def soft(path, radius, mat, sides=11, flat=1., fold=.006, every=.055, step=.026, seed=0):
    """An empty sleeve or leg: `radius(t)` along the path, creased across every so often."""
    r = random.Random(seed); pts = [Vector(p) for p in path]; run = [0.]
    for p, q in zip(pts, pts[1:]): run.append(run[-1]+(q-p).length)
    n = max(3, round(run[-1]/step)); rings = []; ph = [r.random()*TAU for _ in range(6)]
    side = None
    for k in range(n+1):
        s = run[-1]*k/n; i = max(j for j in range(len(pts)-1) if run[j] <= s+1e-9)
        p = pts[i].lerp(pts[i+1], (s-run[i])/(run[i+1]-run[i])); way = (pts[min(i+1, len(pts)-1)]-pts[max(i, 0)]).normalized()
        side = ((side or X)-way*way.dot(side or X)).normalized(); top = side.cross(way); ring = []
        ease = min(1., 4*k/n, 4*(n-k)/n)
        for j in range(sides):
            a = TAU*j/sides
            c = math.sin(TAU*s/every+ph[0]+.9*math.sin(a+ph[1]))+.6*math.sin(TAU*s/(every*1.7)+ph[2]+1.4*math.sin(a+ph[3]))
            d = radius(k/n)+fold*ease*(c+.8*math.sin(TAU*s/(every*4.1)+ph[4]+2.*math.sin(a+ph[5])))
            ring.append(p+side*math.cos(a)*d+top*math.sin(a)*d*flat)
        rings.append(ring)
    return loft(rings, mat, grain=(pts[-1]-pts[0]).normalized(), smooth=70.)

def hose(path, radius, mat, rib=.018, sides=7, round_=.08):
    """A ribbed hose along a path whose corners are rounded."""
    pts = bend(path, round_, 5); run = [0.]
    for p, q in zip(pts, pts[1:]): run.append(run[-1]+(q-p).length)
    n = max(2, round(run[-1]/rib)); out = []; i = 0
    for k in range(n+1):
        s = run[-1]*k/n
        while i < len(pts)-2 and run[i+1] < s: i += 1
        out.append(pts[i].lerp(pts[i+1], (s-run[i])/max(run[i+1]-run[i], 1e-6)))
    ring = [(radius*math.cos(TAU*j/sides), radius*math.sin(TAU*j/sides)) for j in range(sides)]
    count = [-1]
    def ribbed(_):
        count[0] += 1
        return 1. if count[0] % 2 else .86
    p = sweep(out, ring, mat, scale=ribbed); p.smooth = 60.
    return p

def quad(w, h, at, mat, axis="z"):
    """One flat face looking along +z, or up with axis "y"."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x*w/2, y*h/2, 0) if axis == "z" else (x*w/2, 0, -y*h/2)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    return Part(bm, mat, X).move(*at)

def text(words, high, thick, mat, at=(0, 0, 0), middle=True, gap=1., fine=2):
    """Cut-out letters `high` tall in capitals, standing on z = at.z. Blender's own Inter."""
    c = bpy.data.curves.new("t", 'FONT'); c.body = words
    c.font = bpy.data.fonts.load(bpy.utils.system_resource('DATAFILES', path='fonts')+'/Inter.woff2', check_existing=True)
    c.size = high/.523; c.extrude = thick/2; c.resolution_u = fine; c.space_character = gap; c.align_x = 'CENTER' if middle else 'LEFT'
    o = bpy.data.objects.new("t", c); bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.to_mesh()); o.to_mesh_clear(); bpy.data.objects.remove(o)
    if thick <= 0: bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < .5], context='FACES')
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return Part(bm, mat, X).move(at[0], at[1], at[2]+max(thick, 0.)/2)

def ring(at, way, radius, wide, thick, mat, sides=18):
    """A collar round an axis."""
    a = Vector(at); w = Vector(way).normalized()
    p = lathe([(radius-thick, -wide/2), (radius, -wide/2), (radius, wide/2), (radius-thick, wide/2)] if radius < .07 else [(radius-thick, -wide/2), (radius-.002, -wide/2), (radius, -wide/2+.002), (radius, wide/2-.002), (radius-.002, wide/2), (radius-thick, wide/2)], mat, sides)
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(w).to_matrix())
    return p.move(*a)

# ---- the suit-up building

def helmet(at, tilt=0.):
    """A shell with a visor that turns up over it, on its neck ring; `at` is the ring's middle."""
    out = []
    def cap(r, a0, a1, mat, steps):
        prof = []
        for i in range(steps+1):
            a = math.radians(a0+(a1-a0)*i/steps); prof.append((r*math.sin(a), r*math.cos(a)))
        p = lathe(prof, mat, 20, X); p.smooth = 80.
        p.turn(90, X)
        return shape(p, lambda v: (v.x*.93, v.y*1.06, v.z*1.02 if v.z > 0 else v.z*1.10))
    shell = cap(.142, 58, 180, "suit_shell", 6)
    # Cut it off level where the neck ring goes on.
    bmesh.ops.bisect_plane(shell.bm, geom=shell.bm.verts[:]+shell.bm.edges[:]+shell.bm.faces[:], plane_co=(0, -.112, 0), plane_no=(0, -1, 0), clear_outer=True)
    visor = cap(.146, 0, 64, "suit_visor", 5)
    bmesh.ops.bisect_plane(visor.bm, geom=visor.bm.verts[:]+visor.bm.edges[:]+visor.bm.faces[:], plane_co=(0, -.108, 0), plane_no=(0, -1, 0), clear_outer=True)
    rim = []
    for i in range(21):
        a = math.radians(-42+264*i/20); s = math.radians(65); r = .1475
        rim.append((r*math.sin(s)*math.cos(a)*.93, r*math.sin(s)*math.sin(a)*1.06, r*math.cos(s)*1.02))
    rim = [p for p in rim if p[1] > -.112]
    out += [shell, visor, sweep(rim, [(-.006, -.004), (.006, -.004), (.006, .004), (-.006, .004)], "suit_dark")]
    for s in (-1, 1): out += [cyl((s*.130, .0, -.004), (s*.152, .0, -.004), .024, "suit_ring", sides=12)]
    out += [ring((0, -.118, 0), (0, 1, 0), .122, .022, .03, "suit_ring"), ring((0, -.134, 0), (0, 1, 0), .128, .012, .03, "suit_dark")]
    for p in out:
        if tilt: p.turn(tilt, X)
        p.move(at[0], at[1]+.139, at[2])
    return out

def glove(at, s, down=(0, -1, 0), mat="suit_dark"):
    """A limp glove hanging from its cuff ring; `s` the side its thumb is not on."""
    x, y, z = at; out = []
    out.append(loft([oval(y, .040, .036, x, z, 12), oval(y-.03, .043, .036, x, z, 12), oval(y-.07, .046, .022, x, z+.006, 12), oval(y-.105, .046, .019, x, z+.012, 12)], mat, smooth=70.))
    for i in range(4):
        fx = x+(-.034+.0225*i); l = (.066, .078, .074, .058)[i]
        out.append(sweep([(fx, y-.10, z+.012), (fx, y-.10-l*.5, z+.018), (fx, y-.10-l, z+.034)], hexed(.0115, 5), mat, scale=lambda t: 1-.22*t))
    out.append(sweep([(x-s*.040, y-.045, z+.010), (x-s*.062, y-.085, z+.026), (x-s*.060, y-.115, z+.042)], hexed(.013, 5), mat, scale=lambda t: 1-.2*t))
    return out

def boot(x, z=0., mat="suit_dark"):
    sole = slab([(x+a*.054*(1.05 if c > 0 else .86), z+c) for a, c in ((1, -.10), (1, -.02), (.92, .06), (1, .13), (.72, .175), (.3, .192), (-.3, .192), (-.72, .175), (-1, .13), (-.92, .06), (-1, -.02), (-1, -.10), (-.7, -.132), (.7, -.132))][::-1], .026, "court_rubber", bevel=.005, segments=1)
    rows = [oval(.026, .050, .150, x, z+.030, 16, 2.8), oval(.060, .053, .150, x, z+.029, 16, 2.8), oval(.095, .049, .125, x, z+.010, 16), oval(.130, .046, .088, x, z-.022, 16),
            oval(.175, .047, .068, x, z-.036, 16), oval(.24, .053, .064, x, z-.036, 16), oval(.30, .057, .066, x, z-.034, 16)]
    out = [sole.move(y=.013), loft(rows, mat, smooth=70.)]
    for y, k in ((.115, .1), (.19, .06)): out.append(loft([oval(y-.012, .051, .092-k*.3, x, z-.022-k*.2, 16), oval(y+.012, .051, .088-k*.3, x, z-.026-k*.2, 16)], "suit_cloth", caps=False))
    return out

@prop
def suit_stand():
    """A pressure suit on its stand, empty: hard torso, ringed joints, soft limbs hanging in their folds."""
    out = [lathe([(0, 0), (.24, 0), (.25, .006), (.25, .016), (.235, .024), (.05, .030), (0, .030)], "metal", 28), bar((0, .02, -.06), (0, 1.02, -.06), .018, "court_steel", 10)]
    white, dark = "suit_cloth", "suit_dark"
    for s in (-1, 1):
        out += [p.move(y=.030) for p in boot(s*.105, .02)]
        out.append(ring((s*.105, .335, -.012), (0, 1, 0), .068, .022, .014, "suit_ring", 20))
        out.append(soft([(s*.105, .34, -.012), (s*.108, .60, .004), (s*.098, .90, -.004)], lambda t: .058+.018*t, white, flat=.86, fold=.0060, every=.074, seed=3+s))
        # Pads over the knees.
        knee = cushion((.105, .15, .03), (0, 0, 0), dark, puff=0., round_=.012, cuts=3)
        out.append(shape(knee, lambda v: (v.x, v.y, v.z-6.*v.x*v.x)).move(s*.107, .585, .074))
    out.append(loft([oval(.845, .13, .070, 0, -.004, 20), oval(.875, .165, .090, 0, -.006, 20, 2.8), oval(.92, .174, .098, 0, .002, 20, 2.8), oval(.955, .160, .094, 0, -.004, 20, 2.8), oval(.985, .170, .102, 0, .004, 20, 2.6), oval(1.012, .160, .102, 0, 0, 20, 2.6), oval(1.045, .172, .114, 0, 0, 20)], white, smooth=70.))
    for y, w, m in ((1.055, .020, "suit_ring"), (1.079, .026, dark)):
        out.append(loft([oval(y-w/2, .178, .121, 0, 0, 28), oval(y-w/2+.003, .182, .125, 0, 0, 28), oval(y+w/2-.003, .182, .125, 0, 0, 28), oval(y+w/2, .178, .121, 0, 0, 28)], m))
    # The torso, moulded in one piece and split at the sides.
    torso = [(1.09, .172, .116, 0), (1.13, .180, .126, .004), (1.20, .196, .137, .008), (1.28, .212, .143, .010), (1.36, .222, .141, .006), (1.42, .213, .131, .000), (1.465, .178, .121, -.004), (1.495, .140, .116, -.006), (1.512, .124, .112, -.006)]
    out.append(loft([oval(y, rx, rz, 0, z, 28, 2.7) for y, rx, rz, z in torso], "suit_shell", smooth=70.))
    for s in (-1, 1):
        out.append(b((.006, .30, .010), (s*.2075, 1.235, 0.01), dark, .002).turn(-s*7, Z, (s*.2075, 1.235, 0)))
        out.append(ring((s*.222, 1.385, -.004), (s*.86, -.42, .05), .083, .030, .02, "suit_ring", 18))
        arm = [(s*.215, 1.385, -.004), (s*.292, 1.315, .0), (s*.312, 1.14, .012), (s*.306, .955, .050)]
        out.append(soft(bend(arm, .09, 5), lambda t: .072-.024*t, white, flat=.80, fold=.0058, every=.066, seed=11+s))
        out.append(ring((s*.306, .945, .052), (0, -1, .2), .052, .024, .014, "suit_ring", 20))
        out += glove((s*.306, .935, .054), s)
        # A dark yoke strap over the shoulder, and a pocket on the thigh.
        out.append(sweep([(s*.115, 1.495, .062), (s*.128, 1.478, .110), (s*.135, 1.40, .142), (s*.135, 1.26, .150), (s*.128, 1.13, .134)], [(-.016, -.003), (.016, -.003), (.016, .004), (-.016, .004)], dark))
        out.append(b((.085, .12, .022), (s*.150, .775, .066), dark, .008).turn(-s*20, Y, (s*.15, .775, .066)))
    # The chest: a panel with two couplings and a gauge, and the name over it.
    out.append(b((.190, .115, .030), (0, 1.205, .148), "suit_case", .008))
    for x, m in ((-.055, "suit_ring"), (.055, "trim")):
        out += [cyl((x, 1.20, .158), (x, 1.20, .190), .024, "metal", sides=16), ring((x, 1.20, .182), (0, 0, 1), .028, .010, .006, m, 18)]
    out += [cyl((0, 1.235, .160), (0, 1.235, .168), .014, "suit_dark", sides=14), b((.10, .022, .004), (0, 1.338, .148), dark, .001), b((.034, .034, .004), (-.115, 1.40, .126), "trim", .012).turn(-14, Y, (-.115, 1.40, .126))]
    out.append(hose([(-.055, 1.20, .188), (-.055, 1.17, .26), (-.10, .95, .24), (-.30, .78, .06), (-.42, .64, -.16), (-.44, .45, -.24)], .015, "suit_hose", .019, 6))
    return out+helmet((0, 1.515, -.004), -4), {"reach": .35}

def bay(suit_side):
    """An open bay 2.6 m wide: a frame of extrusions, a space for a stand and shelves beside it."""
    s = suit_side; out = []; al, case = "court_steel", "suit_case"
    for x in (-1.275, 1.275):
        for z in (-.375, .375): out.append(b((.045, 2.30, .045), (x, 1.15, z), al, .004))
        out.append(b((.012, 2.10, .70), (x, 1.17, 0), case, .002, Y))
        for y in (.085, 2.275): out.append(b((.045, .045, .705), (x, y, 0), al, .004))
    for z in (-.375, .375): out.append(b((2.505, .045, .045), (0, 2.275, z), al, .004))
    out += [b((2.505, .022, .795), (0, .095, 0), case, .004, X), b((2.50, .084, .02), (0, .042, .33), "ctrl_black", .002, X), b((2.505, 2.14, .012), (0, 1.18, -.375), case, .002, Y)]
    # Joints and fixings in the back, and the light behind the front rail.
    for x in (-.625, .625): out.append(b((.006, 2.10, .003), (x*1., 1.18, -.3685), "ctrl_black", 0))
    out += [b((2.44, .028, .05), (0, 2.243, .335), al, .003), b((2.36, .008, .030), (0, 2.226, .335), "lamp", 0)]
    out.append(b((.022, 2.14, .74), (0, 1.17, -.005), case, .003, Y))
    m = -s*.6375
    for y in (.62, 1.04, 1.46, 1.88): out += [b((1.225, .020, .68), (m, y, -.02), case, .003, X), b((1.225, .034, .014), (m, y-.004, .327), al, .003)]
    # Two drawers below, their pulls let into the top edge.
    for y in (.225, .465): out += [b((1.20, .222, .60), (m, y, .02), case, .005, X), b((.34, .018, .010), (m, y+.092, .322), "ctrl_black", .004), b((.10, .030, .004), (m-.42, y+.05, .322), "suit_dark", .001)]
    # The stand's space: a fan unit with its dial, a boot tray and a hanger for the undersuit.
    n = s*.6375
    out += [b((.98, .012, .56), (n, .112, .04), "court_rubber", .003), bar((n-.58, 1.98, -.10), (n+.58, 1.98, -.10), .013, al)]
    f = n-.44
    out += [b((.30, .34, .22), (f, .29, -.24), "suit_shell", .018), cyl((f, .34, -.134), (f, .34, -.122), .040, "ctrl_black", sides=20), b((.16, .018, .008), (f, .21, -.129), "ctrl_black", .001), ring((f, .465, -.24), (0, 1, 0), .026, .03, .010, "metal", 14)]
    for k in range(4): out.append(b((.22, .007, .006), (f, .165-.014*k, -.129), "ctrl_black", 0))
    # Whose bay it is.
    out += [b((.42, .075, .010), (n, 2.165, .392), "suit_dark", .003)]
    return out, m

def folded(at, w, mat, n=3, seed=0):
    """Undersuits, folded and stacked."""
    r = random.Random(seed); out = []; y = at[1]
    for i in range(n):
        h = r.uniform(.036, .052)
        out.append(cushion((w*r.uniform(.94, 1.), h, .30*r.uniform(.95, 1.)), (0, 0, 0), mat if i % 2 else "suit_cloth", puff=.005, round_=h*.42, cuts=3).turn(r.uniform(-4, 4)).move(at[0], y+h/2, at[2])); y += h*.93
    return out

def crate(size, at, mat="suit_case", tag="trim"):
    """A lidded case with two catches and a label."""
    w, h, d = size; x, y, z = at
    out = [b((w, h*.70, d), (x, y+h*.35, z), mat, .012), b((w+.008, h*.27, d+.008), (x, y+h*.855, z), mat, .012), b((.09, .035, .004), (x-w*.22, y+h*.38, z+d/2+.001), "suit_shell", 0), b((.012, .035, .005), (x-w*.22-.039, y+h*.38, z+d/2+.001), tag, 0)]
    for s in (-.28, .28): out.append(b((.030, .046, .012), (x+s*w, y+h*.69, z+d/2+.006), "court_steel", .003))
    out.append(sweep(bend([(x-.055, y+h*.44, z+d/2+.002), (x-.055, y+h*.44, z+d/2+.026), (x+.055, y+h*.44, z+d/2+.026), (x+.055, y+h*.44, z+d/2+.002)], .012, 2), .006, "ctrl_black"))
    return out

@prop
def suit_bay_a():
    out, m = bay(-1)
    out += folded((m-.30, 1.05, .02), .40, "suit_dark", 3, 1)+folded((m+.26, 1.05, .0), .38, "suit_hose", 2, 2)
    out += crate((.46, .24, .36), (m-.30, .63, .02))+crate((.34, .17, .30), (m+.26, .63, .04), "suit_dark")
    out += [q.move(m-.28, 1.47, .06) for q in [lathe([(.075, 0), (.105, 0), (.112, .010), (.106, .030), (.080, .034), (.075, 0)], "suit_dark", 20)]+helmet((0, .036, 0))]
    out += crate((.42, .20, .34), (m+.24, 1.47, .02), "suit_case", "suit_ring")
    return out, {"reach": .4}

@prop
def suit_bay_b():
    out, m = bay(1)
    out += folded((m+.28, .63, .02), .42, "suit_hose", 4, 5)+crate((.44, .26, .36), (m-.28, .63, .02), "suit_dark")
    out += crate((.50, .22, .36), (m+.24, 1.05, .02), "suit_case", "suit_ring")
    for i in range(3): out += [cyl((m-.44+.17*i, 1.05, .02), (m-.44+.17*i, 1.05+.21, .02), .058, "suit_case", sides=16, bevel=.008), cyl((m-.44+.17*i, 1.26, .02), (m-.44+.17*i, 1.285, .02), .040, "suit_dark", sides=14)]
    # A spare hose, coiled.
    coil = [(m+.26+.145*math.cos(TAU*i/16), 1.478+.0021*i, .02+.145*math.sin(TAU*i/16)) for i in range(40)]
    out.append(sweep(coil, hexed(.017, 8), "suit_hose")); out += folded((m-.30, 1.47, .0), .40, "suit_dark", 3, 8)
    return out, {"reach": .4}

@prop
def suit_chair():
    """The chair a suit is fitted in: lying back, legs up, with an air unit at its left hand."""
    out = []; skin = "suit_vinyl"
    # A frame of oval tube on four adjustable feet, and the column that lifts it.
    for s in (-1, 1):
        out.append(sweep(bend([(s*.24, .05, -.50), (s*.24, .05, .42), (s*.24, .05, .46)], .03, 2), [(.022*math.cos(TAU*k/10), .014*math.sin(TAU*k/10)) for k in range(10)], "court_steel"))
        for z in (-.48, .42): out += [cyl((s*.24, 0, z), (s*.24, .012, z), .032, "court_rubber", sides=14), bar((s*.24, .01, z), (s*.24, .05, z), .010, "metal")]
    out += [b((.44, .035, .10), (0, .05, -.05), "court_steel", .006), b((.20, .28, .24), (0, .20, -.04), "suit_case", .02), b((.36, .05, .44), (0, .355, .0), "metal", .012)]
    out.append(cushion((.54, .11, .52), (0, .435, .03), skin, puff=.012, round_=.040, cuts=5, dish=.018).turn(-7, X, (0, .43, 0)))
    def pad(w, l, t, at, tilt, puff=.014):
        p = cushion((w, t, l), (0, 0, 0), skin, puff=puff, round_=t*.42, cuts=4)
        return p.turn(tilt, X).move(*at)
    # Back in two pads with the seam between, and wings at the shoulder.
    out += [pad(.52, .36, .10, (0, .575, -.335), 47), pad(.50, .36, .095, (0, .835, -.580), 47), pad(.30, .20, .085, (0, 1.045, -.775), 47, .01)]
    out += [b((.40, .82, .022), (0, .755, -.555), "metal", .008).turn(-43, X, (0, .755, -.555))]
    for s in (-1, 1):
        out.append(pad(.075, .34, .13, (s*.262, .845, -.555), 47, .004))
        # Arm: a post, a padded rest, a small keypad on the right one.
        out += [b((.030, .30, .05), (s*.315, .50, -.02), "metal", .006), cushion((.095, .05, .40), (s*.325, .665, .03), skin, puff=.004, round_=.02, cuts=3), b((.05, .02, .34), (s*.322, .636, .03), "metal", .004)]
    # Legs up: a rest in two rolls and a plate for the heels.
    out += [pad(.48, .26, .085, (0, .355, .400), 22), pad(.46, .24, .080, (0, .250, .640), 26), b((.46, .018, .20), (0, .175, .800), "metal", .005).turn(-52, X, (0, .175, .80)), b((.42, .006, .16), (0, .180, .808), "court_rubber", 0).turn(-52, X, (0, .175, .80))]
    for s in (-1, 1): out.append(bar((s*.15, .34, .20), (s*.15, .16, .74), .013, "court_steel"))
    # The air unit on its own post, two hoses parked over the arm.
    x = -.50
    out += [b((.24, .36, .30), (x, .34, -.12), "suit_shell", .022), b((.26, .035, .32), (x, .10, -.12), "ctrl_black", .010), b((.18, .20, .012), (x, .37, .036), "ctrl_black", .006)]
    for k, m_ in ((-.045, "suit_ring"), (.045, "trim")): out += [cyl((x+k, .325, .036), (x+k, .325, .066), .026, "metal", sides=14), ring((x+k, .325, .058), (0, 0, 1), .030, .008, .006, m_, 16)]
    out += [cyl((x-.04, .43, .040), (x-.04, .43, .048), .026, "suit_case", sides=16), b((.05, .030, .006), (x+.045, .43, .044), "lamp", 0)]
    for sx, sz in ((-.09, -.24), (.09, -.24), (-.09, .0), (.09, .0)): out += [cyl((x+sx-.010, .040, sz), (x+sx+.010, .040, sz), .040, "court_rubber", sides=14)]
    for k, m_ in ((-.045, "suit_ring"), (.045, "trim")):
        end = (-.33+k*.5, .705, .10+k*1.2)
        out.append(hose([(x+k, .325, .066), (x+k, .30, .20), (x+k+.02, .58, .27), (end[0]-.02, .80, end[2]+.10), end], .015, "suit_hose", .019, 6))
        out += [cyl((end[0], .69, end[2]), (end[0], .735, end[2]), .021, "metal", sides=14), ring((end[0], .705, end[2]), (0, 1, 0), .025, .010, .006, m_, 16)]
    # A lamp on an arm over the chest.
    out += [bar((.40, .10, -.44), (.40, 1.42, -.44), .014, "court_steel", 10), cyl((.40, 0, -.44), (.40, .03, -.44), .13, "metal", sides=20, bevel=.006), sweep(bend([(.40, 1.41, -.44), (.40, 1.52, -.42), (.24, 1.56, -.10)], .08, 5), .010, "court_steel"), cyl((.24, 1.575, -.10), (.22, 1.525, -.07), .075, "suit_case", end=.095, sides=20), cyl((.2195, 1.524, -.0695), (.219, 1.5228, -.069), .080, "lamp", sides=20)]
    return out, {"reach": .4}

@prop
def suit_table():
    """The technicians' bench, 2.4 m: drawers, a rubber mat, and two helmets being gone over."""
    out = [b((2.40, .035, .80), (0, .902, 0), "suit_case", .006), b((2.30, .06, .70), (0, .855, 0), "court_steel", .004)]
    for x in (-1.13, 1.13):
        for z in (-.33, .33): out += [b((.05, .84, .05), (x, .43, z), "court_steel", .004), cyl((x, 0, z), (x, .014, z), .026, "court_rubber", sides=12)]
        out.append(b((.04, .04, .61), (x, .12, 0), "court_steel", .004))
    out.append(b((2.21, .020, .62), (0, .148, 0), "suit_case", .004, X))
    # A stack of drawers under one end, their fronts a little proud.
    out.append(b((.56, .60, .60), (-.76, .52, 0), "metal", .004))
    for i, (y, h) in enumerate(((.755, .10), (.640, .11), (.500, .15), (.320, .19))): out += [b((.535, h-.006, .020), (-.76, y, .305), "suit_case", .004), sweep(bend([(-.88, y+h*.18, .314), (-.88, y+h*.18, .340), (-.64, y+h*.18, .340), (-.64, y+h*.18, .314)], .012, 2), .006, "court_steel")]
    out += crate((.50, .26, .40), (.20, .158, 0))+crate((.36, .20, .32), (.72, .158, .02), "suit_dark")+crate((.42, .18, .34), (.22, .43, -.01), "suit_dark", "suit_ring")
    out += [b((1.15, .006, .52), (.36, .9225, .06), "court_rubber", .002)]
    for x, t in ((.02, 24), (.58, -16)):
        for q in [lathe([(.075, 0), (.105, 0), (.112, .010), (.106, .030), (.080, .034), (.075, 0)], "suit_dark", 24)]+helmet((0, .036, 0)): out.append(q.turn(t).move(x, .926, .04))
    # Gloves laid flat, a rule, a roll of tape, a tray of couplings.
    for s, x in ((-1, .27), (1, .345)):
        for q in glove((0, 0, 0), s, mat="suit_cloth"): out.append(q.turn(-90, X).turn(6*s).move(x, .952, -.02))
    out += [b((.36, .035, .26), (-.42, .937, .12), "ctrl_black", .008), lathe([(.028, 0), (.045, 0), (.045, .022), (.028, .022), (.028, 0)], "trim", 20).move(-.12, .920, .27)]
    for i in range(5): out.append(cyl((-.53+.055*i, .945, .10+.03*(i % 2)), (-.53+.055*i, .975, .10+.03*(i % 2)), .018, ("metal", "suit_ring", "trim")[i % 3], sides=12))
    # A back rail with a power strip and the lamp that swings over the mat.
    out += [b((2.30, .10, .022), (0, .99, -.385), "court_steel", .003)]
    for i in range(6): out.append(b((.060, .044, .006), (-.95+.30*i, .99, -.372), "suit_shell", .004))
    out += [cyl((1.02, .92, -.30), (1.02, .945, -.30), .055, "metal", sides=18), sweep(bend([(1.02, .94, -.30), (1.02, 1.36, -.30), (.62, 1.50, -.12)], .03, 3), .010, "court_steel"), b((.42, .026, .075), (.55, 1.492, -.09), "suit_case", .010).turn(8, Z, (.55, 1.492, -.09)), b((.38, .004, .050), (.55, 1.477, -.09), "lamp", 0).turn(8, Z, (.55, 1.492, -.09))]
    return out, {"reach": .4}

@prop
def suit_cart():
    """A tool trolley: a tray over five drawers, on castors."""
    out = [b((.66, .70, .44), (0, .47, 0), "suit_dark", .010), b((.70, .022, .48), (0, .835, 0), "suit_case", .008)]
    for s in (-1, 1): out += [b((.70, .045, .012), (0, .865, s*.234), "suit_case", .004), b((.012, .045, .46), (s*.344, .865, 0), "suit_case", .004), sweep(bend([(s*.35, .80, -.17), (s*.395, .80, -.17), (s*.395, .80, .17), (s*.35, .80, .17)], .03, 3), .010, "court_steel")]
    y = .80
    for h in (.075, .075, .10, .13, .20):
        y -= h; out += [b((.625, h-.008, .016), (0, y+h/2, .222), "suit_case", .004), b((.56, .012, .012), (0, y+h-.018, .232), "court_steel", .003), b((.07, .020, .003), (-.22, y+h*.4, .2305), "suit_shell", 0)]
    for x in (-.27, .27):
        for z in (-.16, .16):
            out += [cyl((x-.012, .045, z), (x+.012, .045, z), .045, "court_rubber", sides=16), b((.044, .05, .05), (x, .095, z), "metal", .006)]
    # What was put down on it.
    out += [cyl((-.20, .846, .02), (-.20, .93, .02), .032, "suit_ring", sides=16), b((.20, .012, .14), (.12, .853, .05), "court_rubber", .003).turn(12), bar((.04, .866, .03), (.21, .866, .09), .008, "metal"), bar((.05, .866, .07), (.20, .866, .02), .006, "metal"), b((.05, .02, .03), (.05, .866, .06), "trim", .006)]
    return out, {"reach": .3}

@prop
def suit_rack():
    """A rail on wheels, 1.6 m long, with what is worn under a suit hanging on it."""
    out = [bar((-.78, 1.66, 0), (.78, 1.66, 0), .014, "court_steel", 10), bar((-.78, .22, 0), (.78, .22, 0), .011, "court_steel", 8), b((1.50, .012, .36), (0, .235, 0), "suit_case", .003)]
    for s in (-1, 1):
        out += [bar((s*.78, .12, 0), (s*.78, 1.67, 0), .014, "court_steel", 10), b((.030, .030, .50), (s*.78, .12, 0), "court_steel", .004)]
        for z in (-.22, .22): out += [cyl((s*.78-.011, .045, z), (s*.78+.011, .045, z), .045, "court_rubber", sides=14, bevel=.004), b((.034, .05, .034), (s*.78, .092, z), "ctrl_black", .004)]
    r = random.Random(23)
    for i, mat in enumerate(("suit_cloth", "suit_cloth", "suit_dark", "suit_cloth", "suit_dark", "suit_dark")):
        x = -.62+.225*i+r.uniform(-.025, .025); turn = r.uniform(-9, 9); long = r.uniform(.98, 1.10)
        rings = [oval(1.545-t*long, rx, rz, x, z, 12, 2.2) for t, rx, rz, z in ((0, .018, .060, 0), (.03, .030, .170, 0), (.07, .040, .215, 0), (.28, .045, .190, .01), (.50, .034, .150, .005), (.60, .044, .175, 0), (.82, .038, .150, -.01), (1., .030, .140, -.005))]
        out.append(loft(rings, mat).turn(turn, Y, (x, 0, 0)))
        out.append(sweep(bend([(x, 1.545, 0), (x, 1.63, 0), (x, 1.690, .012), (x, 1.672, -.024)], .012, 2), .003, "court_steel"))
        out.append(b((.052, .040, .10), (x, 1.545-.20*long, .13), "suit_ring" if i % 2 else "trim", .002).turn(turn, Y, (x, 0, 0)))
    return out+crate((.32, .16, .26), (-.42, .245, 0))+crate((.26, .14, .24), (.30, .245, 0), "suit_dark"), {"reach": .3}

@prop
def suit_mirror():
    """A fitting mirror lit down both sides, between two oak panels to hang things on. 2.8 m wide."""
    out = [b((2.80, 2.26, .030), (0, 1.17, -.030), "suit_dark", .006), b((1.30, 2.14, .010), (0, 1.17, -.010), "suit_glass", .003, Y)]
    for s in (-1, 1):
        out += [b((.030, 2.16, .034), (s*.672, 1.17, 0), "court_steel", .004), b((.014, 2.04, .004), (s*.672, 1.17, .019), "lamp", 0), b((.050, 2.26, .060), (s*1.372, 1.17, -.004), "court_steel", .005)]
        for k in range(5): out.append(b((.126, 2.14, .014), (s*(.756+.132*k), 1.17, -.008), "court_oak", .003, Y))
        for k in range(3): out += [b((.040, .075, .008), (s*(.80+.22*k), 1.72, .003), "court_steel", .002), sweep(bend([(s*(.80+.22*k), 1.725, .006), (s*(.80+.22*k), 1.700, .044), (s*(.80+.22*k), 1.735, .054)], .012, 3), .005, "court_steel")]
    out.append(b((.21, .297, .002), (1.02, 1.36, .0), "suit_shell", 0))
    for k in range(6): out.append(b((.15 if k else .09, .005 if k else .011, .001), (1.02-(0 if k else .03), 1.47-.036*k, .0015), "ctrl_black", 0))
    out += [b((2.80, .040, .060), (0, 2.30, -.004), "court_steel", .005), b((2.80, .055, .060), (0, .045, -.004), "court_steel", .005)]
    return out

@prop
def suit_checklist():
    """A screen on an arm from a floor post, for the steps of getting dressed. Its middle is the origin."""
    out = [quad(.52, .305, (0, 0, .0135), "ctrl_screen"), slab(rounded(.545, .330, .010, 2), .026, "ctrl_black", .003, 1, "xy"), b((.12, .12, .03), (0, 0, -.026), "metal", .008), b((.05, .05, .10), (0, 0, -.07), "metal", .006)]
    out += [bar((0, .06, -.13), (0, -1.36, -.13), .020, "court_steel", 12), cyl((0, -1.385, -.13), (0, -1.355, -.13), .20, "metal", sides=28, bevel=.008), b((.16, .14, .05), (0, -.42, -.10), "suit_case", .012), hose([(0, -.10, -.10), (.03, -.24, -.09), (.0, -.36, -.10)], .006, "ctrl_black", .02, 6)]
    return out, {"floor": False}

# ---- launch control

def keys(w, d, at, tilt=0., rows=5, mat="ctrl_black"):
    """A keyboard: a low wedge and its rows of keys, each row one bar cut across."""
    x, y, z = at; out = [b((w, .014, d), (x, y+.007, z), mat, .004)]
    for r in range(rows):
        zz = z-d/2+.012+(d-.024)*(r+.5)/rows; n = 5 if r < rows-1 else 3
        for i in range(n):
            ww = (w-.024)/n; out.append(b((ww-.004, .008, (d-.024)/rows-.004), (x-w/2+.012+ww*(i+.5), y+.016, zz), "ctrl_key", .0015))
    for p in out:
        if tilt: p.turn(tilt, X, (x, y, z))
    return out

@prop
def ctrl_console():
    """One place at a row of consoles, 1.75 m of it: a carcass on a kick plate, a work surface with
    a soft front edge, and a raked instrument shelf behind which the monitors' rail stands."""
    out = []; case = "ctrl_case"; w = 1.75
    # Cheeks cut from board, between which everything hangs.
    side = [(-.43, 0), (-.43, .98), (-.40, 1.01), (-.27, 1.01), (-.04, .79), (.30, .79), (.33, .76), (.33, .70), (.10, .62), (.06, .10), (.06, 0)]
    for s in (-1, 1): out.append(slab(side[::-1], .034, "court_oak", bevel=.005, segments=1, plane="zy", grain=Y).move(x=s*(w/2-.018)))
    inner = w-.072
    out += [b((inner, .60, .018), (0, .41, -.02), case, .003, X), b((inner, .09, .03), (0, .045, -.05), "ctrl_black", .002, X), b((inner, .86, .018), (0, .55, -.415), case, .003, X), b((inner, .09, .03), (0, .045, -.39), "ctrl_black", .002, X)]
    for i in range(3): out.append(b((.004, .58, .003), (-w/4+w/4*i, .41, -.0105), "ctrl_black", 0))
    for k in range(5):
        for x in (-.55, .55): out.append(b((.36, .014, .006), (x, .30+.031*k, -.425), "ctrl_black", 0))
    # The work surface and its rolled nose.
    out += [b((inner, .028, .47), (0, .744, .165), "ctrl_top", .002, X), cyl((-inner/2, .742, .408), (inner/2, .742, .408), .021, "ctrl_black", sides=12, bevel=.003)]
    # Raked panel: keys that light, a row of dials, a grille to hear the loops through.
    rake = lambda p: p.turn(43, X, (0, 0, 0)).move(0, .890, -.150)
    out.append(rake(b((inner, .018, .335), (0, 0, 0), case, .003, X)))
    out.append(rake(b((.47, .006, .19), (-.52, .011, 0), "ctrl_black", .003)))
    r = random.Random(4)
    for i in range(9):
        for j in range(4): out.append(rake(b((.036, .008, .030), (-.52-.196+.049*i, .017, -.066+.044*j), r.choices(["ctrl_key", "ctrl_lit", "ctrl_warn"], (28, 3, 1))[0], .003)))
    out.append(rake(b((.40, .006, .19), (.55, .011, 0), "ctrl_black", .003)))
    for i in range(4): out += [rake(cyl((.40+.098*i, .012, -.045), (.40+.098*i, .032, -.045), .017, case, end=.014, sides=14)), rake(b((.020, .008, .012), (.40+.098*i, .017, .02), "ctrl_lit" if i % 2 else "ctrl_key", .002))]
    for k in range(5): out.append(rake(b((.36, .004, .006), (.55, .015, .045+.011*k), "ctrl_black", 0)))
    out.append(rake(b((.44, .003, .18), (-.02, .010, 0), "ctrl_top", .001)))
    out.append(b((inner, .022, .165), (0, .995, -.335), "ctrl_top", .003, X))
    # The rail the monitors hang from, and a grommet with its cables going down.
    out += [bar((-inner/2, 1.10, -.36), (inner/2, 1.10, -.36), .019, "court_steel", 12)]
    for x in (-.80, 0, .80): out.append(b((.035, .11, .035), (x, 1.055, -.36), "court_steel", .004))
    out += [cyl((.0, .757, -.02), (.0, .762, -.02), .032, "ctrl_black", sides=16)]
    return out, {"reach": .4}

@prop
def ctrl_monitor():
    """A 24 inch monitor and the arm from a console's rail. The screen's middle is the origin; the rail is .17 m below and .1 m behind."""
    out = [quad(.528, .298, (0, 0, .0132), "ctrl_screen")]
    out += [slab(rounded(.548, .322, .008, 2), .024, "ctrl_black", .003, 1, "xy"), b((.548, .012, .003), (0, -.1555, .0128), "ctrl_black", .001)]
    out += [b((.34, .20, .030), (0, -.01, -.022), "ctrl_black", .012), b((.10, .10, .018), (0, 0, -.044), "court_steel", .004)]
    for k in range(5): out.append(b((.24, .004, .004), (0, .045+.008*k, -.0375), "ctrl_black", 0))
    out += [b((.036, .15, .022), (0, -.075, -.058), "court_steel", .005), b((.030, .030, .05), (0, -.145, -.078), "court_steel", 0), ring((0, -.17, -.10), (1, 0, 0), .028, .045, .010, "court_steel", 10)]
    out.append(sweep(bend([(.08, -.07, -.036), (.08, -.14, -.05), (.05, -.20, -.11)], .03, 3), .0035, "ctrl_black"))
    return out, {"floor": False, "reach": .2}

def headset(at, lay=False):
    x, y, z = at
    arc = [(x+.078*math.cos(math.radians(a)), y+.085*math.sin(math.radians(a)), z) for a in range(-10, 191, 20)]
    out = [sweep(arc, [(-.004, -.010), (.004, -.010), (.004, .010), (-.004, .010)], "ctrl_black")]
    for s in (-1, 1): out += [cyl((x+s*.066, y-.020, z), (x+s*.092, y-.020, z), .034, "ctrl_black", sides=10, bevel=.005), bar((x+s*.052, y-.020, z), (x+s*.066, y-.020, z), .030, "ctrl_black", 10)]
    out.append(sweep(bend([(x-.088, y-.03, z), (x-.085, y-.07, z+.05), (x-.030, y-.095, z+.095)], .03, 3), .0035, "ctrl_black"))
    if lay:
        for p in out: p.turn(-90, X, (x, y, z))
    return out

def lamp_(x, z, s):
    """A reading light on a gooseneck."""
    return [cyl((x, .758, z), (x, .772, z), .038, "ctrl_black", sides=16, bevel=.004), sweep(bend([(x, .77, z), (x, 1.02, z-.01), (x-s*.10, 1.10, z+.06), (x-s*.20, 1.02, z+.11)], .07, 5), .0055, "court_steel"),
            cyl((x-s*.195, 1.025, z+.108), (x-s*.225, .985, z+.123), .015, "ctrl_black", end=.027, sides=14), cyl((x-s*.2245, .9855, z+.1228), (x-s*.2255, .9845, z+.1235), .022, "lamp", sides=12)]

def mouse(x, z):
    return [b((.058, .032, .100), (x, .775, z), "ctrl_black", .012), b((.22, .003, .19), (x, .7595, z), "ctrl_black", 0)]

def binder(x, z, turn, mat, thick=.045):
    out = [b((.25, thick, .31), (0, thick/2, 0), mat, .004), b((.236, thick-.010, .30), (.010, thick/2, .008), "suit_shell", .001), b((.10, .002, .05), (0, thick+.0005, -.06), "suit_shell", 0)]
    return [p.turn(turn).move(x, .7585, z) for p in out]

def sheet(x, z, turn):
    out = [b((.215, .002, .30), (0, .001, 0), "suit_shell", 0)]
    for k in range(9): out.append(b((.15-.02*(k % 3), .0006, .004), (-.01-.01*(k % 3), .0023, -.10+.022*k), "ctrl_black", 0))
    return [p.turn(turn).move(x, .7585, z) for p in out]

def mug(x, z, mat):
    return [lathe([(0, .004), (.036, .004), (.036, .088), (.040, .090), (.040, .002), (.036, 0), (0, 0)], mat, 18).move(x, .7585, z), lathe([(0, 0), (.035, 0)], "ctrl_tea", 18).move(x, .836, z),
            sweep([(x+.039, .826, z), (x+.062, .820, z), (x+.066, .800, z), (x+.058, .780, z), (x+.038, .776, z)], .005, mat)]

@prop
def ctrl_desk_a():
    return keys(.44, .135, (-.10, .7585, .27), 3)+mouse(.29, .27)+headset((.60, .772, .20), True)+lamp_(-.74, .02, -1)+binder(-.58, .22, 6, "ctrl_blue")+sheet(.62, .02, -4), {"floor": False, "reach": .15}

@prop
def ctrl_desk_b():
    return keys(.44, .135, (.04, .7585, .28), 3)+mouse(.40, .28)+mug(-.42, .08, "suit_shell")+sheet(-.36, .28, 9)+sheet(-.62, .26, 3)+binder(.66, .06, -86, "suit_dark", .03)+lamp_(.76, .02, 1), {"floor": False, "reach": .15}

@prop
def ctrl_desk_c():
    out = keys(.44, .135, (-.24, .7585, .27), 3)+keys(.30, .12, (.36, .7585, .28), 3, 4)+headset((-.66, .772, .14), True)+binder(.70, .22, 4, "ctrl_blue", .03)
    for i, m in enumerate(("suit_dark", "ctrl_blue", "suit_dark")): out += [b((.045, .31, .25), (.52+.052*i, .913, -.02), m, .004), b((.030, .05, .002), (.52+.052*i, .98, .106), "suit_shell", 0)]
    return out+mug(.02, .06, "ctrl_blue"), {"floor": False, "reach": .15}

@prop
def ctrl_chair():
    """A task chair: five legs on castors, a gas column, a foam seat and a mesh back in a bent frame."""
    out = []; blk = "ctrl_black"
    for i in range(5):
        a = TAU*i/5+.3; c, s = math.cos(a), math.sin(a)
        out.append(sweep([(c*.03, .115, s*.03), (c*.16, .110, s*.16), (c*.30, .080, s*.30)], [(-.021, -.012), (.021, -.012), (.016, .014), (-.016, .014)], blk, scale=lambda t: 1.-.35*t))
        for k in (-1, 1): out.append(cyl((c*.30-s*k*.010, .030, s*.30+c*k*.010), (c*.30-s*k*.030, .030, s*.30+c*k*.030), .030, blk, sides=9, bevel=0))
        out.append(bar((c*.30, .030, s*.30), (c*.30, .080, s*.30), .008, "metal", 8))
    out += [cyl((0, .085, 0), (0, .145, 0), .045, blk, sides=16, end=.034), bar((0, .14, 0), (0, .30, 0), .026, blk, 14), bar((0, .30, 0), (0, .40, 0), .015, "court_steel", 12), b((.19, .045, .24), (0, .415, -.02), blk, .010)]
    out.append(sweep([(.09, .415, .03), (.20, .410, .03), (.245, .412, .035)], .005, blk))
    out.append(shape(cushion((.50, .075, .47), (0, .480, .01), "ctrl_seat", puff=.012, round_=.032, cuts=4, dish=.012), lambda v: (v.x, v.y-.9*max(0, v.z-.13)**2*3+.35*v.x*v.x, v.z)))
    # The back: a frame bent to a spine's line, mesh stretched across it.
    def spine(x, y): return -.235-.035*math.sin((y-.55)/.55*math.pi)*-1-.05*(y-.60)+.55*x*x
    edge = [(px, .82+py) for px, py in rounded(.45, .56, .09, 3)]
    out.append(sweep([(x*(1.-.10*max(0, (y-.82)/.28)), y, spine(x, y)) for x, y in edge], hexed(.011, 5), blk, closed=True))
    bm = bmesh.new(); n, m = 5, 5
    def inside(x, y):
        # Pull a corner of the square in onto the frame's round one.
        cx, cy = math.copysign(.135, x), math.copysign(.19, y); dx, dy = x-cx, y-cy
        if abs(x) > .135 and abs(y) > .19:
            k = max(abs(dx), abs(dy))/max(math.hypot(dx, dy), 1e-6); return cx+dx*k, cy+dy*k
        return x, y
    grid = [[bm.verts.new((x*(1.-.10*max(0, y/.28)), .82+y, spine(x, .82+y)+.003)) for x, y in [inside(-.225+.45*i/n, -.28+.56*j/m) for i in range(n+1)]] for j in range(m+1)]
    for j in range(m):
        for i in range(n): bm.faces.new((grid[j][i], grid[j][i+1], grid[j+1][i+1], grid[j+1][i]))
    back = Part(bm, "ctrl_mesh", X, 80.); rear = back.copy(); bmesh.ops.reverse_faces(rear.bm, faces=rear.bm.faces); rear.move(z=-.006)
    out += [back, rear]
    out.append(sweep(bend([(0, .42, -.12), (0, .43, -.275), (0, .62, -.292), (0, .80, -.262)], .06, 4), [(-.030, -.008), (.030, -.008), (.030, .008), (-.030, .008)], blk))
    out.append(b((.34, .05, .016), (0, .70, -.255), blk, .006))
    for s in (-1, 1): out += [sweep(bend([(s*.18, .43, -.03), (s*.285, .43, -.03), (s*.285, .655, -.03)], .04, 4), [(-.020, -.009), (.020, -.009), (.020, .009), (-.020, .009)], blk), b((.085, .028, .25), (s*.283, .668, .0), blk, .010)]
    return out, {"reach": .3}

@prop
def ctrl_wall():
    """One of the wall's displays, 5.4 m by 2.5 m in six panels: a frame, its bracket and vents. The middle of its glass is the origin."""
    out = [b((5.40, 2.48, .10), (0, 0, -.065), "ctrl_black", .008, X)]
    for s in (-1, 1): out += [b((.090, 2.50, .125), (s*2.660, 0, -.055), "ctrl_case", .006), b((5.41, .095, .125), (0, s*1.205, -.055), "ctrl_case", .006, X)]
    for x in (-1.6, 1.6): out += [b((.12, 2.2, .06), (x, 0, -.14), "metal", .006)]
    for k in range(22): out.append(b((.14, .010, .004), (-2.35+.2238*k, 1.205, .009), "ctrl_black", 0))
    out += [b((.05, .012, .003), (2.45, -1.205, .009), "ctrl_lit", 0), b((.34, .040, .003), (0, -1.205, .009), "ctrl_black", 0)]
    return out, {"floor": False}

@prop
def ctrl_clock():
    """The countdown over the wall of displays. The middle of its glass is the origin."""
    return [quad(1.90, .34, (0, 0, .001), "ctrl_count"), b((1.98, .42, .08), (0, 0, -.045), "ctrl_black", .006), b((2.0, .035, .10), (0, .20, -.035), "ctrl_case", .005), b((2.0, .035, .10), (0, -.20, -.035), "ctrl_case", .005),
            b((.035, .42, .10), (-.985, 0, -.035), "ctrl_case", .005), b((.035, .42, .10), (.985, 0, -.035), "ctrl_case", .005)], {"floor": False}

@prop
def ctrl_rail():
    """Two metres of handrail: steel posts on plates, three wires and an oak rail worn by hands."""
    out = []
    for s in (-1, 1):
        x = s*.50; out += [b((.012, 1.0, .055), (x, .50, 0), "court_steel", .003), b((.11, .010, .11), (x, .005, 0), "court_steel", .003)]+screws([(x+a, .010, c) for a in (-.038, .038) for c in (-.038, .038)], (0, 1, 0), .007, "court_steel", 6)
        out += [b((.05, .006, .040), (x, 1.0, 0), "court_steel", .002)]
    for y in (.22, .42, .62, .82): out.append(bar((-.995, y, 0), (.995, y, 0), .004, "court_steel", 6))
    out.append(cyl((-.999, 1.026, 0), (.999, 1.026, 0), .024, "court_oak", sides=14, bevel=.002, grain=X))
    return out

@prop
def ctrl_table():
    """The briefing table, 2.8 m: an oak top in two boards on a steel trestle, cables coming up through its middle."""
    out = [refine(b((2.8, .030, .60), (0, .735, s*.302), "court_oak", .006, X), .8) for s in (-1, 1)]
    for x in (-1.02, 1.02): out += [b((.07, .045, 1.0), (x, .696, 0), "metal", .005), b((.07, .69, .07), (x, .36, 0), "metal", .006), b((.08, .04, .86), (x, .02, 0), "metal", .008)]
    out += [b((2.0, .05, .05), (0, .655, 0), "metal", .005), b((.42, .008, .12), (0, .7535, 0), "ctrl_black", .003), b((.36, .004, .07), (0, .758, 0), "court_steel", .001)]
    return out+sheet(-.70, -.25, 8)+sheet(-.52, -.22, -14)+binder(.62, .24, 170, "ctrl_blue", .03)+sheet(.95, -.24, 186)+mug(.30, -.34, "suit_shell"), {"reach": .4}

@prop
def ctrl_rack():
    """A cabinet of machines behind a perforated door, its lamps showing through."""
    out = [b((.60, 2.02, .86), (0, 1.05, -.02), "ctrl_black", .006), b((.56, .06, .80), (0, .02, -.02), "ctrl_black", .003), b((.575, 1.96, .022), (0, 1.05, .424), "ctrl_case", .005, Y), b((.49, 1.84, .004), (0, 1.05, .4365), "ctrl_mesh", 0)]
    out += [b((.022, .22, .022), (.255, 1.08, .446), "court_steel", .005), b((.20, .030, .002), (-.13, 1.985, .4365), "suit_shell", 0)]
    r = random.Random(11)
    for i in range(12):
        y = .26+.145*i; out.append(b((.44, .003, .002), (0, y+.06, .439), "ctrl_black", 0))
        for k in range(r.randint(2, 6)): out.append(quad(.009, .006, (-.19+.022*k, y, .4395), "ctrl_warn" if r.random() < .12 else "ctrl_lit"))
    return out, {"reach": .3}

# ---- what a hall has whoever works in it

@prop
def court_door():
    """A door to a room beyond: a flush leaf with a slot of glass, in a steel frame. Its back is z = 0."""
    out = [b((.93, 2.06, .040), (0, 1.035, .036), "court_oak", .003, Y)]
    for s in (-1, 1): out.append(b((.065, 2.095, .075), (s*.5035, 1.0475, .0375), "metal", .004))
    out += [b((1.072, .065, .075), (0, 2.1275, .0375), "metal", .004), b((.93, .012, .06), (0, .006, .03), "court_steel", .002)]
    out += [b((.15, .92, .006), (.27, 1.42, .0575), "metal", .002), b((.115, .885, .008), (.27, 1.42, .0580), "court_dim", 0)]
    out += [b((.88, .26, .002), (0, .155, .0572), "court_steel", 0), b((.055, .24, .008), (.395, 1.02, .059), "court_steel", .002), sweep(bend([(.395, 1.06, .062), (.395, 1.06, .108), (.27, 1.06, .108)], .014, 3), .009, "court_steel")]
    out += [cyl((.395, .97, .060), (.395, .97, .070), .011, "court_steel", sides=12)]
    for y in (.25, 1.05, 1.85): out.append(bar((-.472, y-.05, .064), (-.472, y+.05, .064), .008, "court_steel", 8))
    # A closer over the leaf.
    out += [b((.26, .055, .045), (-.27, 2.02, .080), "court_steel", .008), sweep([(-.20, 2.055, .080), (.02, 2.075, .125), (-.05, 2.125, .080)], [(-.010, -.003), (.010, -.003), (.010, .003), (-.010, .003)], "court_steel")]
    return out, {"reach": .15}

@prop
def court_ext():
    """A fire extinguisher on its bracket, and the plate that says so. Its back is z = 0."""
    out = [lathe([(0, 0), (.066, 0), (.075, .010), (.075, .42), (.066, .465), (.036, .492), (.022, .500), (.022, .52), (0, .52)], "court_red", 24).move(0, .48, .10)]
    out += [b((.10, .52, .012), (0, .74, .006), "metal", .003), b((.17, .022, .10), (0, .62, .055), "metal", .003), cyl((0, .99, .10), (0, 1.03, .10), .016, "brass", sides=12), b((.022, .014, .15), (0, 1.045, .125), "ctrl_black", .004), b((.022, .012, .13), (0, 1.075, .130), "ctrl_black", .004).turn(8, X, (0, 1.075, .06))]
    out += [cyl((.018, 1.01, .10), (.040, 1.01, .10), .016, "suit_shell", sides=14), hose([(-.016, 1.005, .10), (-.075, 1.0, .10), (-.092, .90, .12), (-.090, .66, .14)], .010, "ctrl_black", .03, 7), cyl((-.090, .66, .14), (-.090, .58, .142), .011, "ctrl_black", end=.017, sides=10)]
    out += [b((.115, .16, .002), (0, .74, .1745), "suit_shell", 0), b((.20, .20, .004), (0, 1.50, .002), "court_red", .002), b((.030, .10, .002), (-.012, 1.49, .0048), "suit_shell", 0), b((.050, .014, .002), (.005, 1.55, .0048), "suit_shell", 0)]
    return out, {"reach": .15}

@prop
def court_exit():
    """The sign over a door. It hangs from its top, y = 0."""
    out = [b((.40, .17, .030), (0, -.145, 0), "court_steel", .004)]
    for s in (-1, 1): out += [b((.375, .145, .002), (0, -.145, s*.0155), "court_go", 0), bar((s*.12, -.06, 0), (s*.12, 0, 0), .005, "court_steel", 6)]
    for t in (0, 180): out.append(text("EXIT", .072, .002, "court_letterlit", (0, -.181, .0165), gap=1.08).turn(t))
    return out, {"floor": False}

@prop
def court_vent():
    """A square ceiling diffuser of four rings, .59 m. It hangs from y = 0."""
    out = [b((.592, .006, .592), (0, .001, 0), "ctrl_black", 0)]
    for k in range(4):
        r = .285-.066*k
        for s in (-1, 1):
            out += [b((2*r, .003, .040), (0, -.006, 0), "suit_shell", 0).turn(-32*s, X).move(0, -.004, s*(r-.016)), b((.040, .003, 2*r), (0, -.006, 0), "suit_shell", 0).turn(32*s, Z).move(s*(r-.016), -.004, 0)]
    return out, {"floor": False, "reach": .1}

@prop
def court_head():
    """A sprinkler head and its rose, hanging from y = 0."""
    return [lathe([(.036, 0), (.034, -.006), (.014, -.010), (.010, -.024), (.004, -.026), (0, -.026)], "court_steel", 14), cyl((0, -.045, 0), (0, -.043, 0), .015, "court_steel", sides=12, bevel=0), bar((0, -.044, 0), (0, -.024, 0), .003, "court_red", 6)], {"floor": False}

@prop
def court_dial():
    """A plain wall clock, .36 m. Its back is z = 0."""
    out = [lathe([(0, 0), (.172, 0), (.180, .008), (.180, .040), (.172, .046), (.166, .040), (.166, .030), (0, .030)], "court_steel", 36).turn(90, X), cyl((0, 0, .028), (0, 0, .0305), .166, "suit_shell", sides=36, bevel=0)]
    for i in range(12):
        l = .028 if i % 3 == 0 else .016; out.append(b((.007 if i % 3 == 0 else .004, l, .001), (0, .150-l/2, .0315), "ctrl_black", 0).turn(-30*i, Z))
    out += [b((.009, .100, .002), (0, .035, .0335), "ctrl_black", .0005).turn(-192, Z), b((.006, .150, .002), (0, .055, .0355), "ctrl_black", .0005).turn(-140, Z), cyl((0, 0, .032), (0, 0, .040), .008, "ctrl_black", sides=12)]
    return out, {"floor": False}

# ---- the forecourt

@prop
def court_bollard():
    """A steel bollard .95 m high with a domed cap and two bands a van's lamps find."""
    out = [lathe([(.066, 0), (.082, 0), (.082, .006), (.060, .012), (.060, 0)], "court_steel", 20), lathe([(.057, 0), (.057, .905), (.052, .928), (.036, .942), (0, .948)], "court_steel", 20)]
    for y in (.74, .82): out.append(lathe([(.0572, y), (.0585, y+.002), (.0585, y+.038), (.0572, y+.040)], "suit_shell", 20))
    return out

@prop
def court_bin():
    """A litter bin of oak slats round a steel liner, under a lid with a slot each side."""
    out = [lathe([(0, .03), (.205, .03), (.205, .80), (.198, .80), (.198, .05), (0, .05)], "metal", 24), lathe([(0, 0), (.17, 0), (.17, .035), (0, .035)], "ctrl_black", 20)]
    for i in range(20):
        a = 360*i/20; out.append(b((.058, .70, .018), (0, .42, .222), "court_oak", .004, Y).turn(a))
    for y in (.13, .70): out.append(ring((0, y, 0), (0, 1, 0), .214, .035, .008, "metal", 24))
    out += [lathe([(.236, .985), (.246, .990), (.246, 1.005), (.20, 1.040), (0, 1.055)], "metal", 24), lathe([(.236, .985), (0, .985)], "ctrl_black", 24)]
    for i in range(4): out.append(b((.05, .19, .010), (0, .895, .228), "metal", .003).turn(45+90*i))
    out.append(ring((0, .795, 0), (0, 1, 0), .235, .022, .030, "metal", 24))
    return out

@prop
def court_scope():
    """A viewing glass on a post, free to use: a cast body in a yoke, two eyepieces and a step for the short."""
    out = [lathe([(0, 0), (.20, 0), (.205, .008), (.205, .022), (.10, .040), (.075, .060), (.062, .12), (.058, .80), (.075, .86), (.075, .90), (0, .90)], "court_paint", 24)]+screws([(.165*math.cos(TAU*i/6), .024, .165*math.sin(TAU*i/6)) for i in range(6)], (0, 1, 0), .012, "court_steel", 6)
    out += [lathe([(0, .90), (.060, .90), (.060, .93), (0, .93)], "court_steel", 20)]
    yoke = bend([(-.165, 1.27, 0), (-.165, .955, 0), (.165, .955, 0), (.165, 1.27, 0)], .11, 6)
    out.append(sweep(yoke, [(-.028, -.012), (.028, -.012), (.028, .012), (-.028, .012)], "court_paint"))
    for s in (-1, 1): out.append(cyl((s*.150, 1.25, 0), (s*.195, 1.25, 0), .038, "court_steel", sides=16))
    # The head: two barrels in one casting, wider at the far glass. It looks along -z.
    body = [(.20, .100, .070), (.16, .125, .085), (.02, .135, .100), (-.14, .140, .105), (-.26, .145, .108), (-.285, .138, .100)]
    head = loft([[(x, 1.25+y, z) for x, _, y in oval(0, rx, ry, sides=24, power=3.2)] for z, rx, ry in body], "court_paint", smooth=50.); out.append(head)
    for s in (-1, 1):
        out += [cyl((s*.068, 1.25, -.27), (s*.068, 1.25, -.315), .058, "court_steel", sides=20), cyl((s*.068, 1.25, -.314), (s*.068, 1.25, -.316), .050, "court_dim", sides=20)]
        out += [cyl((s*.034, 1.262, .19), (s*.034, 1.262, .245), .022, "court_steel", end=.026, sides=16), cyl((s*.034, 1.262, .244), (s*.034, 1.262, .262), .029, "court_rubber", sides=16), sweep(bend([(s*.10, 1.20, .15), (s*.19, 1.17, .20), (s*.24, 1.17, .23)], .03, 3), .011, "court_steel"), cyl((s*.225, 1.17, .222), (s*.28, 1.17, .253), .016, "court_rubber", sides=12)]
    out += [b((.13, .05, .003), (0, 1.335, .02), "suit_shell", .001).turn(-90, X, (0, 1.335, .02)).move(y=.021), b((.10, .06, .004), (0, .60, .060), "court_steel", .001)]
    # A step at its foot.
    out += [b((.40, .018, .24), (0, .17, .32), "court_steel", .004)]+[b((.018, .165, .20), (s*.17, .0825, .32), "court_paint", .003) for s in (-1, 1)]+[b((.34, .004, .012), (0, .1805, .24+.032*k), "ctrl_black", 0) for k in range(6)]
    return out

@prop
def court_board():
    """A lectern with a printed plan of the island and its pads, its face raked toward the reader."""
    out = []
    for s in (-1, 1):
        out += [b((.012, .80, .09), (s*.52, .41, -.02), "court_paint", .003), b((.13, .010, .16), (s*.52, .005, -.02), "court_paint", .003), slab([(-.30, 1.075), (.26, .777), (.25, .757), (.02, .80), (-.06, .80), (-.30, 1.05)], .012, "court_paint", .002, 1, "zy").move(x=s*.52)]
    face = [b((1.50, .026, .80), (0, 0, 0), "court_paint", .006, X), b((1.52, .034, .018), (0, .002, .400), "court_steel", .003), b((1.52, .034, .018), (0, .002, -.400), "court_steel", .003), b((.018, .034, .80), (-.752, .002, 0), "court_steel", .003), b((.018, .034, .80), (.752, .002, 0), "court_steel", .003)]
    # Its print is laid from the middle, a tile to 1.6 m.
    plan = quad(1.48, .78, (0, .0142, 0), "court_plan", "y"); plan.piece = 0.; face.append(plan)
    return out+[p.turn(28, X).move(0, .955, .02) for p in face]

@prop
def court_hoop():
    """A hoop to lock a bicycle to."""
    return [sweep(bend([(-.375, 0, 0), (-.375, .78, 0), (.375, .78, 0), (.375, 0, 0)], .15, 7), .024, "court_steel"), bar((-.375, .36, 0), (.375, .36, 0), .012, "court_steel")]+[lathe([(0, 0), (.055, 0), (.055, .006), (.030, .012), (0, .012)], "court_steel", 16).move(x=s*.375) for s in (-1, 1)]

@prop
def court_cover():
    """An iron cover in its frame, .7 m, flush with the paving but for its tread."""
    out = []
    for s in (-1, 1): out += [b((.72, .010, .035), (0, .001, s*.3425), "court_cast", .002), b((.035, .010, .65), (s*.3425, .001, 0), "court_cast", .002)]
    out.append(b((.640, .008, .640), (0, 0, 0), "court_cast", .001))
    for i in range(9):
        for k in range(9):
            if (i+k) % 2: continue
            x, z = -.264+.066*i, -.264+.066*k
            if abs(x) > .19 and abs(z) < .05: continue
            out.append(quad(.050, .018, (0, .0056, 0), "court_cast", "y").turn(45 if i % 2 else -45).move(x, 0, z))
    for s in (-1, 1): out.append(b((.05, .003, .022), (s*.24, .0045, 0), "ctrl_black", 0))
    return out, {"floor": False}

@prop
def court_seat():
    """Oak slats on steel brackets, 2.4 m, let down over a planter's coping: y = 0 is the stone."""
    out = []
    for i in range(4): out.append(refine(b((2.4, .032, .088), (0, .046, -.147+.098*i), "court_oak", .006), .8))
    for x in (-1.0, 0, 1.0): out += [b((.045, .030, .40), (x, .015, 0), "court_steel", .003)]+screws([(x, .061, -.147+.098*i) for i in range(4)], (0, 1, 0), .006, "court_steel", 6)
    return out, {"reach": .15}

@prop
def court_boom():
    """A road barrier, down: its cabinet, a banded arm 7 m long and the post that catches it. The arm runs along +x from the cabinet."""
    out = [b((.30, 1.02, .34), (0, .53, 0), "pad_yellow", .014), b((.36, .02, .40), (0, .01, 0), "metal", .003), b((.32, .05, .36), (0, 1.06, 0), "metal", .008), b((.24, .62, .006), (0, .48, .172), "pad_yellow", .003), b((.016, .05, .012), (.085, .56, .178), "metal", .003)]
    out += [cyl((0, .92, .17), (0, .92, .235), .075, "metal", sides=18), b((.46, .10, .05), (-.36, .92, .215), "metal", .008), b((.20, .20, .07), (-.55, .92, .215), "ctrl_black", .010)]
    n = 14; w = 6.72/n
    for i in range(n): out.append(b((w, .10-.030*i/n, .034), (.10+w*(i+.5), .92, .215), "pad_red" if i % 2 else "suit_shell", .003, X))
    out += [b((.10, .80, .10), (6.98, .40, .215), "metal", .006), b((.20, .014, .20), (6.98, .007, .215), "metal", .003)]+[b((.012, .16, .10), (6.98+a, .90, .215), "metal", .003) for a in (-.044, .044)]
    out += [b((.012, .20, .20), (3.4, .92, .236), "suit_shell", .002).turn(90, Y, (3.4, .92, .236)), cyl((3.4, .92, .2345), (3.4, .92, .2395), .12, "pad_red", sides=24), b((.16, .036, .003), (3.4, .92, .241), "suit_shell", 0)]
    return out

def blades(count, high, lean, wide, seed, mat="court_blade", spread=.10):
    """Arching leaves from one crown."""
    r = random.Random(seed); bm = bmesh.new()
    for i in range(count):
        a = r.random()*TAU; h = high*r.uniform(.65, 1.1); l = lean*r.uniform(.35, 1.15); c, s = math.cos(a), math.sin(a); d = spread*math.sqrt(r.random()); a0 = r.random()*TAU
        ox, oz = d*math.cos(a0), d*math.sin(a0); prev = None; n = 4
        for k in range(n+1):
            t = k/n; w = wide*(1.-t**1.6)*.5+.0008; out = l*t**1.8; y = h*(t-.30*(l/max(h, .01))*t**3)
            p = (bm.verts.new((ox+c*out-s*w, y, oz+s*out+c*w)), bm.verts.new((ox+c*out+s*w, y, oz+s*out-c*w)))
            if prev: bm.faces.new((prev[0], prev[1], p[1], p[0]))
            prev = p
    return Part(bm, mat, Y, 180.)

@prop
def court_grass():
    """A tussock of feather grass, .8 m, with its seed heads standing out of it."""
    out = [blades(46, .56, .40, .016, 5)]
    r = random.Random(9)
    for i in range(9):
        a = r.random()*TAU; l = r.uniform(.10, .26); h = r.uniform(.66, .86); c, s = math.cos(a), math.sin(a)
        out.append(sweep([(0, .1, 0), (c*l*.4, h*.55, s*l*.4), (c*l, h, s*l)], [(.0025, 0), (-.00125, .0022), (-.00125, -.0022)], "court_straw"))
        out.append(sweep([(c*l, h-.02, s*l), (c*l*1.12, h+.06, s*l*1.12), (c*l*1.35, h+.12, s*l*1.35)], [(.009, 0), (-.0045, .0078), (-.0045, -.0078)], "court_straw", scale=lambda t: (.5, 1., .15)[round(t*2)]))
    return out, {"reach": .3}

@prop
def court_shrub():
    """A low rounded shrub, .8 m across: small leaves over a dark middle."""
    r = random.Random(21); bm = bmesh.new()
    for i in range(560):
        y = r.uniform(.02, 1.); a = r.random()*TAU; k = math.sqrt(1-y*y); n = Vector((k*math.cos(a), y, k*math.sin(a)))
        lump = 1.+.12*math.sin(3*a+1.)+.09*math.sin(5*a+4*y)+r.uniform(-.10, .06); at = Vector((n.x*.36, n.y*.46, n.z*.36))*lump
        way = (n+Vector((r.gauss(0, .5), r.gauss(.25, .5), r.gauss(0, .5)))).normalized(); side = way.cross(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1)))).normalized(); l = r.uniform(.070, .110); w = l*.27
        tip = at+way*l; mid = at+way*l*.45+n*.006
        bm.faces.new([bm.verts.new(p) for p in (at, mid+side*w, tip)]); bm.faces.new([bm.verts.new(p) for p in (at, tip, mid-side*w)])
    core = loft([oval(y, .29*math.sqrt(max(0, 1-(y/.40)**2)), .29*math.sqrt(max(0, 1-(y/.40)**2)), sides=9, power=2) for y in (0, .14, .27, .36, .395)], "court_leaf", smooth=80.)
    return [Part(bm, "court_leaf", Y, 180.), core], {"reach": .16}

@prop
def court_ahu():
    """An air handler for a roof: louvred box, two fan cowls, a duct down."""
    out = [b((2.4, 1.05, 1.3), (0, .72, 0), "suit_case", .012), b((2.46, .08, 1.36), (0, .16, 0), "metal", .006), b((2.46, .04, 1.36), (0, 1.265, 0), "suit_case", .006)]
    for x in (-1.0, 0, 1.0): out.append(b((.12, .12, 1.3), (x, .06, 0), "ctrl_black", .004))
    for s in (-1, 1):
        for x in (-.60, .62):
            out.append(b((1.04, .82, .008), (x, .74, s*.652), "ctrl_black", 0))
            for k in range(9): out.append(b((1.04, .012, .055), (x, .38+.088*k, s*.668), "suit_case", 0).turn(s*38, X, (x, .38+.088*k, s*.668)))
    for x in (-.58, .58):
        out += [lathe([(.40, 1.27), (.42, 1.27), (.40, 1.44), (.42, 1.47), (.40, 1.48), (.37, 1.44), (.37, 1.27)], "suit_case", 24).move(x=x), lathe([(0, 1.32), (.38, 1.32)], "ctrl_black", 24).move(x=x)]
        for k in range(3): out.append(bar((x-.40*math.cos(k*math.pi/3), 1.47, -.40*math.sin(k*math.pi/3)), (x+.40*math.cos(k*math.pi/3), 1.47, .40*math.sin(k*math.pi/3)), .006, "metal", 6))
    out.append(b((.62, .46, .9), (1.50, .50, 0), "court_steel", .006)); out.append(b((.50, .36, .7), (1.98, .18, 0), "court_steel", .006))
    return out

def sign(words, high):
    """A building's name in cut letters on pins, its back at z = 0."""
    p = text(words, high, .035, "court_letter", (0, 0, .030), gap=1.10); lo = min(v.co.x for v in p.bm.verts); hi = max(v.co.x for v in p.bm.verts)
    pins = []; x = lo+high*.25
    while x < hi: pins.append(bar((x, high*.5, 0), (x, high*.5, .034), .006, "court_steel", 6)); x += high*.9
    return [p, *pins], {"floor": False, "reach": .08}

@prop
def court_name_suits(): return sign("CREW PREPARATION", .32)

@prop
def court_name_control(): return sign("LAUNCH CONTROL", .32)

# ---- the van

class Van:
    """The body as a surface: h metres round it from the middle of the nose, + along its right side, y up."""
    ZS, ZE, NF, NR = -1.90, 2.60, 3.6, 4.4
    def __init__(self):
        self.front = self.quarter(self.wide(1.), self.ZS-self.nose(1.), self.NF); self.rear = self.quarter(self.wide(1.), self.tail(1.)-self.ZE, self.NR)
        self.A = self.front[-1][0]; self.B = self.A+self.ZE-self.ZS; self.H = self.B+self.rear[-1][0]
    @staticmethod
    def wide(y): return 1.075-(.05*((1.-y)/.7)**2 if y < 1. else .105*((y-1.)/1.1)**1.7)
    @staticmethod
    def nose(y):
        if y < .85: return -3.20+.10*((.85-y)/.5)**2
        t = max(0., (y-1.02)/1.1); return -3.20+.012*(y-.85)/.17*min(1, (y-.85)/.17)+.66*t**1.22
    @staticmethod
    def tail(y): return 3.20-.16*max(0., (y-1.)/1.1)**1.5-.05*max(0., (.8-y)/.45)**2
    @staticmethod
    def quarter(a, l, n):
        pts = []; m = 240; edge = 2**(-1/n)
        for i in range(m+1): x = edge*i/m; pts.append((x, (1-x**n)**(1/n)))
        for i in range(1, m+1): z = edge*(1-i/m); pts.append(((1-z**n)**(1/n), z))
        run = 0.; out = [(0., *pts[0])]
        for p, q in zip(pts, pts[1:]): run += math.hypot((q[0]-p[0])*a, (q[1]-p[1])*l); out.append((run, *q))
        return out
    @staticmethod
    def look(table, s):
        lo, hi = 0, len(table)-1
        while hi-lo > 1:
            m = (lo+hi)//2
            if table[m][0] <= s: lo = m
            else: hi = m
        a, z = table[lo], table[hi]; t = (s-a[0])/max(z[0]-a[0], 1e-9); t = min(max(t, 0.), 1.)
        return a[1]+(z[1]-a[1])*t, a[2]+(z[2]-a[2])*t
    def at(self, h, y):
        s = -1. if h < 0 else 1.; k = abs(h); w = self.wide(y)
        if k < self.A: x, z = self.look(self.front, k); return Vector((s*w*x, y, self.ZS-(self.ZS-self.nose(y))*z))
        if k <= self.B: return Vector((s*w, y, self.ZS+k-self.A))
        x, z = self.look(self.rear, self.H-k); return Vector((s*w*x, y, self.ZE+(self.tail(y)-self.ZE)*z))
    def out(self, h, y):
        d = self.at(h+.004, y)-self.at(h-.004, y); u = self.at(h, y+.004)-self.at(h, y-.004); n = u.cross(d).normalized(); p = self.at(h, y)
        return n if n.dot(Vector((p.x, 0, p.z*.33))) > 0 else -n
    def h(self, z, side): return side*(self.A+z-self.ZS)

def van_skin(v, outline, mat, off=0., clip=(), fine=.11, tall=.17):
    """Cover part of the body: `outline` in (h, y), or a list of convex pieces of one; `clip` keeps what is above each line (point, normal)."""
    bm = bmesh.new()
    for piece in (outline if isinstance(outline[0], list) else [outline]): bm.faces.new([bm.verts.new((h, y, 0)) for h, y in piece])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    whole = lambda: bm.verts[:]+bm.edges[:]+bm.faces[:]
    for (ph, py), (nh, ny) in clip: bmesh.ops.bisect_plane(bm, geom=whole(), plane_co=(ph, py, 0), plane_no=(nh, ny, 0), clear_inner=True)
    if not bm.faces: return Part(bm, mat, X)
    hs, ys = [q.co.x for q in bm.verts], [q.co.y for q in bm.verts]
    y = math.ceil(min(ys)/tall)*tall
    while y < max(ys)-.01: bmesh.ops.bisect_plane(bm, geom=whole(), plane_co=(0, y, 0), plane_no=(0, 1, 0)); y += tall
    k = math.ceil(min(hs)/fine)*fine
    while k < max(hs)-.01:
        if not (v.A+.02 < abs(k) < v.B-.02): bmesh.ops.bisect_plane(bm, geom=whole(), plane_co=(k, 0, 0), plane_no=(1, 0, 0))
        k += fine
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); spot = [(q, q.co.x, q.co.y) for q in bm.verts]; way = {}
    for q, h, y in spot: way[q] = v.out(h, y); q.co = v.at(h, y)+way[q]*off
    bm.normal_update(); bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(way[f.verts[0]]) < 0])
    return Part(bm, mat, Z, 60.)

def van_lip(v, outline, mat, deep=.016, off=0.):
    """The turned edge round a panel."""
    pts = []
    for (h0, y0), (h1, y1) in zip(outline, outline[1:]+outline[:1]):
        n = max(1, math.ceil(max(abs(h1-h0)/.12 if min(abs(h0), abs(h1)) < v.A or max(abs(h0), abs(h1)) > v.B else 1, abs(y1-y0)/.15)))
        pts += [(h0+(h1-h0)*i/n, y0+(y1-y0)*i/n) for i in range(n)]
    bm = bmesh.new(); rim = [(bm.verts.new(v.at(h, y)+v.out(h, y)*off), bm.verts.new(v.at(h, y)+v.out(h, y)*(off-deep))) for h, y in pts]
    for a, z in zip(rim, rim[1:]+rim[:1]): bm.faces.new((a[0], z[0], z[1], a[1]))
    mid = sum((q[0].co for q in rim), Vector())/len(rim); bm.normal_update()
    # They face away from the panel, into the gap.
    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(f.calc_center_median()-mid) < 0])
    return Part(bm, mat, Z, 50.)

def patch(h0, h1, y0, y1, r=.012, steps=3):
    """A rectangle in (h, y) with round corners."""
    return [(x+(h0+h1)/2, y+(y0+y1)/2) for x, y in rounded(abs(h1-h0), y1-y0, r, steps)]

@prop
def van_crew():
    """The crew van, 6.4 m: a one-box body in lacquered panels, flush dark glass, a sliding door on its left. Nose toward -z."""
    v = Van(); out = []; g = .004; sill, waist, head = .40, 1.10, 2.10; axle, wheel, arch = (-2.16, 1.92), .37, .455
    white, slate, line, glass, black = "van_body", "van_lower", "van_line", "van_glass", "van_trim"
    livery = lambda z: .60+max(0., z+.15)*.172
    def panel(o, side, z0, z1, pieces=None):
        """A body panel in three colours: slate below, a line, white above, cut along the livery's rise."""
        a, c = livery(z0), livery(z1); h0, h1 = v.h(z0, side), v.h(z1, side); n = Vector((-(c-a), h1-h0)).normalized(); q = pieces or o
        if n.y < 0: n = -n
        up = (n.x, n.y); down = (-n.x, -n.y)
        parts = [van_skin(v, q, white, clip=[((h0, a+.030), up)]), van_skin(v, q, line, clip=[((h0, a), up), ((h0, a+.030), down)]), van_skin(v, q, slate, clip=[((h0, a), down)])]
        return [p for p in parts if len(p.bm.faces)]+[van_lip(v, o, white)]
    def arched(z0, z1, z, side):
        """A side panel with the wheel cut out of it: its outline, and the columns that fill it."""
        a0 = math.asin((sill-.37)/arch); rim = [(z-arch*math.cos(a0+(math.pi-2*a0)*i/12), .37+arch*math.sin(a0+(math.pi-2*a0)*i/12)) for i in range(13)]
        low = [(z0, sill), *rim, (z1, sill)]; on = lambda q: [(v.h(p, side), y) for p, y in q]
        return on([(z0, waist), *low, (z1, waist)]), [on([a, c, (c[0], waist), (a[0], waist)]) for a, c in zip(low, low[1:])]
    F = v.A-.62   # where the nose's panels end
    for s in (-1, 1):
        H = lambda z: v.h(z, s)
        runs = [(-1.62, -.20 if s < 0 else 1.36)]+([(.98, 1.36)] if s < 0 else [])
        o, fill = arched(-1.90-(v.A-F)+g, -1.62-g, axle[0], s); out += panel(o, s, -2.6, -1.62, fill)
        o, fill = arched(1.36+g, 2.60+.10, axle[1], s); out += panel(o, s, 1.36, 2.60, fill)
        for a, c in runs: out += panel(patch(H(a+g), H(c-g), sill, waist, .006, 1), s, a, c)
        # Glass from the windscreen's pillar to the tail, in leaves with a finger's gap.
        for a, c in [(-2.42, -1.62), (-1.62, -.20)]+([(.98, 2.62)] if s < 0 else [(-.20, 1.20), (1.20, 2.62)]):
            o = patch(H(a+g), H(c-g), waist+g*2, head, .035, 3); out += [van_skin(v, o, glass), van_lip(v, o, black)]
        # Wheel, its liner and the wall behind it.
        for z in axle:
            arc = [math.radians(-6+192*i/14) for i in range(15)]; bm = bmesh.new()
            rows = [[bm.verts.new((s*x, .37+(arch-.004)*math.sin(t), z+(arch-.004)*math.cos(t))) for t in arc] for x in (1.055, .70)]
            for i in range(14): bm.faces.new((rows[0][i], rows[0][i+1], rows[1][i+1], rows[1][i]))
            bm.normal_update(); bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(Vector((0, .37, z))-f.calc_center_median()) < 0])
            out.append(Part(bm, black, X)); out.append(b((.02, .62, .92), (s*.70, .55, z), black, 0))
            turn = -90*s; tyre = [(.350, -.110), (.370, -.070), (.370, .070), (.362, .096), (.338, .114), (.295, .118), (.235, .105)]
            rim = [(0, .070), (.060, .072), (.066, .052), (.110, .040), (.180, .050), (.205, .072), (.226, .102), (.238, .108)]
            made = [lathe(tyre, "van_tyre", 24), lathe(rim, "van_rim", 20)]
            for i in range(10): made.append(quad(.030, .052, (0, .0475, .146), "ctrl_black", "y").turn(36*i))
            for i in range(5): made.append(quad(.014, .014, (0, .0725, .042), "ctrl_black", "y").turn(72*i))
            out += [p.turn(turn, Z).move(s*.925, .370, z) for p in made]
        # The tail: a lamp up each corner, a door each side of the middle.
        o = [(s*(v.B+.105), sill), (s*(v.H-g), sill), (s*(v.H-g), waist), (s*(v.B+.105), waist)]; out += [van_skin(v, o, slate, clip=[((0, 1.045), (0, -1))]), van_skin(v, o, line, clip=[((0, 1.045), (0, 1)), ((0, 1.075), (0, -1))]), van_skin(v, o, white, clip=[((0, 1.075), (0, 1))]), van_lip(v, o, slate)]
        o = patch(s*(v.B+.36), s*(v.H-g), waist+g*2, head, .05, 3); out += [van_skin(v, o, glass), van_lip(v, o, black)]
        o = patch(s*(v.B+.06), s*(v.B+.345), waist+.02, head, .03, 3); out += [van_skin(v, o, glass), van_lip(v, o, black)]
        for y, h, m in ((1.20, .10, "van_lamp"), (1.32, .16, "van_amber"), (1.50, .40, "van_tail")): out.append(van_skin(v, patch(s*(v.B+.115), s*(v.B+.29), y, y+h, .012, 2), m, .0015))
        # Lamps in the nose: a long lens, a turn signal under it.
        for k in range(2): out.append(van_skin(v, patch(s*(.72+.17*k), s*(.86+.17*k), .815, .885, .012, 2), "van_lamp", .0045))
        out += [van_skin(v, patch(s*.60, s*(F+.13), .905, .920, .006, 1), "van_lamp", .0045), van_skin(v, patch(s*(F-.03), s*(F+.12), .820, .880, .010, 2), "van_amber", .0045)]
        # A mirror on its arm from the pillar.
        a = v.at(s*(v.A-.52), 1.98); out += [sweep(bend([a, a+Vector((s*.10, .05, -.12)), a+Vector((s*.17, -.03, -.16))], .05, 3), hexed(.014), black), b((.17, .27, .085), a+Vector((s*.19, -.16, -.165)), black, .025), quad(.145, .24, a+Vector((s*.19, -.16, -.1215)), "mirror")]
        # A handle on each tail door, a wiper on each half of the glass.
        q = v.at(s*(v.H-.10), 1.02); out.append(b((.11, .022, .022), q+Vector((0, 0, .012)), black, .006))
        w0 = [v.at(s*(.70-.16*i), 1.155+.010*i)+v.out(s*(.70-.16*i), 1.155+.010*i)*.014 for i in range(5)]; out.append(sweep(w0, hexed(.006, 4), black))
        # Words, and a ring with something in orbit on it, on the white above the line.
        w = text("CREW TRANSFER", .078, 0., "van_word", middle=False, fine=1); wide = max(q.co.x for q in w.bm.verts); z0 = -1.23 if s < 0 else -.62+wide
        for q in w.bm.verts: h = H(z0+q.co.x if s < 0 else z0-q.co.x); y = .865+q.co.y; q.co = v.at(h, y)+v.out(h, y)*.0012
        w.bm.normal_update(); bmesh.ops.reverse_faces(w.bm, faces=[f for f in w.bm.faces if f.normal.x*s < 0]); out.append(w)
        zm = -1.38; ring_ = [(math.cos(t), math.sin(t)) for t in [TAU*k/24 for k in range(24)]]
        for k in range(24): (a, c), (d, e) = ring_[k], ring_[(k+1) % 24]; out.append(van_skin(v, [(H(zm+x*q), .905+y*q) for x, y, q in ((a, c, .085), (d, e, .085), (d, e, .072), (a, c, .072))], "van_word", .0012, fine=.5, tall=.5))
        out.append(van_skin(v, [(H(zm+.055+x*.026), .960+y*.026) for x, y in ring_[::2]], "van_line", .0016, fine=.5, tall=.5))
    # The nose: bumper, a plain face with a slot of grille, and the windscreen.
    o = [(-F+g, sill), (F-g, sill), (F-g, .70), (-F+g, .70)]; out += [van_skin(v, o, slate), van_lip(v, o, slate)]
    o = [(-F+g, .708), (F-g, .708), (F-g, waist), (-F+g, waist)]; out += [van_skin(v, o, white), van_lip(v, o, white)]
    out += [van_skin(v, patch(-.52, .52, .50, .62, .03, 3), black, .002)]+[van_skin(v, patch(-.50, .50, .515+.024*k, .523+.024*k, .003, 1), "metal", .004) for k in range(4)]
    o = patch(-F-.17, F+.17, .79, .935, .05, 4); out += [van_skin(v, o, glass, .003), van_lip(v, o, black, .012, .003)]
    lim = v.A-.56; o = patch(-lim, lim, waist+.012, head, .10, 5); out += [van_skin(v, o, glass, 0., (), .08), van_lip(v, o, black)]
    # A plate on the tail, under its lamp.
    out += [b((.42, .11, .008), (0, .62, 3.205), "suit_shell", .002), b((.30, .022, .03), (0, .705, 3.215), black, .006)]
    # The door: glass nearly to the floor in a frame, proud of the side it slides along.
    H = lambda z: v.h(z, -1); a, c = -.20+g, .98-g
    o = patch(H(a), H(c), sill-.02, head, .03, 3); hole = patch(H(a+.09), H(c-.09), .74, head-.06, .05, 4)
    out += [van_skin(v, o, black, .003), van_lip(v, o, black, .022, .006)]
    out += [van_skin(v, hole, glass, .0075), van_lip(v, hole, black, .006, .0075)]
    low = patch(H(a+.012), H(c-.012), sill, .725, .012, 2); out += [van_skin(v, low, slate, .006), van_lip(v, low, slate, .006, .006)]
    out += [van_skin(v, patch(H(.385), H(.395), .74, head-.06, .003, 1), black, .009)]
    for z in (.33, .45):
        lo, hi = v.at(H(z), 1.05), v.at(H(z), 1.50); up = Vector((-.045, 0, 0)); out += [bar(lo+up-Vector((0, .03, 0)), hi+up+Vector((0, .03, 0)), .010, "court_steel"), bar(lo, lo+up, .007, "court_steel", 6), bar(hi, hi+up, .007, "court_steel", 6)]
    out += [van_skin(v, patch(H(1.04), H(1.10), 1.16, 1.24, .012, 2), "van_amber", .003)]
    out += [b((.34, .030, 1.06), (-1.03, .315, .39), "court_steel", .006), b((.05, .034, 1.07), (-1.185, .315, .39), "pad_yellow", .004)]+[b((.006, .003, .98), (-1.05-.026*k, .3315, .39), "ctrl_black", 0) for k in range(5)]
    # What shows in the gaps, the skirt, and what is slung under the floor.
    N = 44; rows = []
    for y in (waist-.02, 1.45, 1.80, head+.03): rows.append([v.at(k, y)-v.out(k, y)*.020 for k in [-v.H+2*v.H*(i+.5)/N for i in range(N)]])
    out.append(loft(rows, black, caps=False, smooth=80.))
    for z0, z1 in ((None, axle[0]-arch), (axle[0]+arch, axle[1]-arch), (axle[1]+arch, None)):
        for s in ((-1, 1) if None not in (z0, z1) else (0,)):
            # Round the nose, along a side between the wheels, or round the tail.
            if s: hs = [s*(v.A+z0-v.ZS), s*(v.A+z1-v.ZS)]
            else: e = v.A+(z1 if z0 is None else z0)-v.ZS; hs = [-e+2*e*i/18 for i in range(19)] if z0 is None else [e+2*(v.H-e)*i/14 for i in range(15)]
            bm = bmesh.new(); wrap = lambda h: h if h <= v.H else h-2*v.H
            grid = [[bm.verts.new(v.at(wrap(h), y)-v.out(wrap(h), y)*k) for h in hs] for y, k in ((.30, .035), (.40, .020), (.75, .020), (waist, .020))]
            for lo, hi in zip(grid, grid[1:]):
                for i in range(len(hs)-1): bm.faces.new((lo[i], lo[i+1], hi[i+1], hi[i]))
            bm.normal_update(); bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(f.calc_center_median()-Vector((0, .6, f.calc_center_median().z*.8))) < 0])
            out.append(Part(bm, black, X, 60.))
    out += [b((1.36, .30, 5.9), (0, .42, 0), black, .02), b((.90, .16, 1.3), (.1, .26, -.4), "metal", .03)]
    for z in axle: out.append(bar((-.80, .37, z), (.80, .37, z), .05, black, 10))
    # The roof: a rail turning in over the glass, then a shallow crown.
    rows = []; count = 60; hs = [-v.H+2*v.H*(i+.5)/count for i in range(count)]
    for inset, y in ((0, head+.012), (.004, head+.05), (.022, head+.09), (.058, head+.125), (.12, head+.150), (.24, head+.168)):
        rows.append([(lambda p, n: Vector((p.x, y, p.z))-Vector((n.x, 0, n.z)).normalized()*inset)(v.at(k, head+.012), v.out(k, head+.012)) for k in hs])
    rows.append([Vector((p.x*.45, head+.190, .1+(p.z-.1)*.75)) for p in rows[-1]])
    out.append(loft(rows, white, smooth=80.))
    # On it: the air conditioner, a beacon and an aerial.
    ac = [oval(y, rx, rz, 0, .75, 28, 5) for y, rx, rz in ((2.25, .66, .78), (2.36, .66, .78), (2.42, .62, .73), (2.445, .52, .62))]; out.append(loft(ac, white, smooth=60.))
    for z in (.42, 1.08): out += [lathe([(0, 2.447), (.17, 2.447), (.19, 2.452), (.19, 2.440)], black, 20).move(z=z)]+[b((.34, .006, .008), (0, 2.452, z-.12+.048*k), "metal", 0) for k in range(6)]
    out += [cyl((0, 2.27, -1.55), (0, 2.31, -1.55), .085, black, sides=18), lathe([(.070, 2.31), (.070, 2.38), (.058, 2.405), (0, 2.415)], "van_amber", 18).move(z=-1.55), bar((.42, 2.27, -1.3), (.42, 2.52, -1.18), .004, black, 6), cyl((.42, 2.26, -1.31), (.42, 2.30, -1.30), .022, black, sides=10)]
    return out, {"reach": .3, "rays": 40}

# ---- the pads

@prop
def pad_fence():
    """2.95 m of barrier: galvanised posts on plates, two painted rails and a toe board."""
    out = []; steel = "court_steel"
    out += [bar((-1.475, .006, 0), (-1.475, 1.04, 0), .026, steel, 12), b((.16, .012, .16), (-1.475, .006, 0), steel, .003), cyl((-1.475, 1.04, 0), (-1.475, 1.055, 0), .028, steel, sides=12, bevel=.006)]
    out += screws([(-1.475+a, .012, c) for a in (-.055, .055) for c in (-.055, .055)], (0, 1, 0), .009, steel, 6)
    for y, m in ((.98, "pad_yellow"), (.54, "pad_yellow")): out += [cyl((-1.475, y, 0), (1.475, y, 0), .022, m, sides=12, bevel=0), ring((-1.475, y, 0), (1, 0, 0), .028, .07, .006, steel, 12)]
    return out+[b((2.95, .12, .008), (0, .09, .018), steel, .002, X)]

@prop
def pad_flood():
    """A floodlight mast on a skid: four lamp heads turned down at the deck, a generator at its foot."""
    out = [b((1.10, .10, .10), (0, .05, s*.36), "pad_yellow", .008) for s in (-1, 1)]+[b((.10, .08, .72), (x, .06, 0), "pad_yellow", .006) for x in (-.48, .48)]
    out += [b((.78, .58, .60), (-.10, .41, 0), "pad_yellow", .022), b((.80, .03, .62), (-.10, .715, 0), "metal", .008), b((.30, .28, .006), (-.26, .46, .303), "ctrl_black", 0), b((.16, .20, .010), (.14, .46, .303), "suit_case", .004)]
    for k in range(8): out.append(b((.30, .012, .020), (-.26, .345+.033*k, .308), "metal", 0))
    out += [cyl((.40, .10, 0), (.40, 2.0, 0), .048, "court_steel", sides=16), cyl((.40, 1.95, 0), (.40, 3.9, 0), .036, "court_steel", sides=14), ring((.40, 1.98, 0), (0, 1, 0), .058, .08, .02, "metal", 16), b((1.24, .05, .05), (.40, 3.88, 0), "court_steel", .004)]
    for x in (-.46, -.15, .15, .46):
        head = [b((.27, .24, .09), (0, 0, 0), "metal", .014), b((.235, .205, .004), (0, 0, .0465), "lamp", 0), b((.010, .14, .03), (-.142, .06, -.01), "court_steel", .002), b((.010, .14, .03), (.142, .06, -.01), "court_steel", .002)]
        out += [p.turn(28, X).move(.40+x, 3.74, .05) for p in head]
    out += [sweep([(.40+.055*math.cos(TAU*i/7), .75+.034*i, .055*math.sin(TAU*i/7)) for i in range(33)], .008, "ctrl_black"), sweep(bend([(.30, .60, .1), (.36, .62, .12), (.455, .75, 0)], .04, 3), .008, "ctrl_black")]
    for x in (-.52, .52):
        for s in (-1, 1): out.append(cyl((x, 0, s*.36), (x, .03, s*.36), .07, "metal", sides=14))
    return out

@prop
def pad_hose():
    """A fire point: a cabinet open at the front, its hose wound on a reel."""
    red = "pad_red"; out = [b((1.0, .06, .42), (0, .36, 0), red, .006), b((1.0, .05, .42), (0, 1.27, 0), red, .006), b((.94, .855, .02), (0, .8175, -.20), red, .004)]
    for s in (-1, 1): out += [b((.03, .855, .42), (s*.485, .8175, 0), red, .005), b((.06, .33, .06), (s*.44, .165, -.12), "metal", .004), b((.06, .33, .06), (s*.44, .165, .12), "metal", .004), b((.14, .012, .36), (s*.44, .006, 0), "metal", .003)]
    # Reel: two cheeks and the hose between them.
    c = (-.10, .80, .02)
    for z in (-.09, .11): out += [lathe([(.325, -.006), (.335, 0), (.325, .006), (.300, .006), (.300, -.006), (.325, -.006)], red, 28).turn(90, X).move(c[0], c[1], z)]+[b((.62, .028, .006), (0, 0, 0), red, .002).turn(60*k, Z).move(c[0], c[1], z) for k in range(3)]
    for k in range(5):
        for r in (.27, .235, .20):
            if r < .22 and k in (0, 4): continue
            out.append(lathe([(r-.017, -.017), (r+.012, -.012), (r+.017, 0), (r+.012, .012), (r-.017, .017)], "pad_hosing", 24).turn(90, X).move(c[0], c[1], -.060+.036*k))
    out += [cyl((c[0], c[1], -.18), (c[0], c[1], .15), .035, "court_steel", sides=14), cyl((.30, .60, .0), (.30, .60, .13), .055, "court_steel", sides=16), sweep(bend([(.30, .39, 0), (.30, .60, 0), (.10, .66, -.02)], .05, 4), .024, "court_steel")]
    for i in range(6): out.append(bar((.30, .60, .125), (.30+.070*math.cos(TAU*i/6), .60+.070*math.sin(TAU*i/6), .135), .006, red, 6))
    out.append(ring((.30, .60, .135), (0, 0, 1), .078, .014, .014, red, 20))
    out += [cyl((.34, .96, .08), (.34, 1.18, .08), .016, "brass", end=.024, sides=12), b((.34, .16, .004), (0, 1.38, .19), "suit_shell", .002), b((.90, .20, .02), (0, 1.38, .175), red, .004), text("FIRE HOSE", .046, 0., red, (0, 1.357, .1925))]
    return out

def notice(rows, band, high=.52):
    """A plate for a barrier: a coloured head and what it says. It hangs by its back, its middle at the origin."""
    out = [b((.62, high, .004), (0, 0, .002), "suit_shell", .002), b((.60, .15, .001), (0, high/2-.085, .0045), band, 0)]
    out += [text(rows[0], .074, 0., "suit_shell" if band != "pad_yellow" else "ctrl_black", (0, high/2-.125, .0058))]
    for i, r in enumerate(rows[1:]): out.append(text(r, .034, 0., "ctrl_black", (0, high/2-.235-.075*i, .0050)))
    return out+screws([(x, y, .004) for x in (-.285, .285) for y in (-high/2+.022, high/2-.022)], (0, 0, 1), .007, "court_steel", 6), {"floor": False}

@prop
def pad_sign_a(): return notice(("DANGER", "PAD CLEARS AT T-3 H", "FOLLOW YOUR ESCORT", "NO OPEN FLAME"), "pad_red")

@prop
def pad_sign_b(): return notice(("CAUTION", "OVERHEAD WORK", "HARD HAT BEYOND", "THIS BARRIER"), "pad_yellow")

@prop
def pad_post():
    """A telephone and warning light on a post, with a cabinet under them."""
    out = [b((.10, 2.20, .10), (0, 1.10, 0), "metal", .008), b((.26, .014, .26), (0, .007, 0), "metal", .003), b((.44, .62, .20), (0, .72, .13), "suit_case", .010), b((.40, .58, .006), (0, .72, .232), "suit_case", .003), b((.022, .09, .016), (.16, .72, .240), "court_steel", .004)]
    out += [b((.12, .09, .002), (-.08, .90, .236), "pad_yellow", 0), b((.20, .012, .002), (-.04, .56, .236), "ctrl_black", 0), b((.24, .32, .16), (0, 1.42, .10), "pad_yellow", .014), b((.19, .26, .006), (0, 1.42, .182), "ctrl_black", .003), b((.050, .21, .045), (-.045, 1.42, .20), "ctrl_black", .012)]
    for i in range(12): out.append(b((.016, .014, .006), (.028+.024*(i % 3), 1.49-.024*(i//3), .187), "suit_shell", .002))
    out += [hose([(-.045, 1.32, .20), (-.045, 1.24, .22), (.03, 1.22, .20), (.03, 1.32, .185)], .006, "ctrl_black", .012, 6), cyl((0, 2.20, 0), (0, 2.23, 0), .060, "metal", sides=16), lathe([(.050, 2.23), (.050, 2.33), (.040, 2.36), (0, 2.37)], "van_amber", 16)]
    for y in (0.2, 2.0): out.append(sweep(bend([(.05, .02, -.02), (.09, .06, -.02), (.09, .40, .06)], .03, 3), .012, "ctrl_black"))
    return out[:-1]

if __name__ == "__main__": main()

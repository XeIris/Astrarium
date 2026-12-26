"""What stands in Trade and Recreation: on the square, along the harbour and its boats, on the beach, in the market
and in the gallery. A model's +z is toward whoever uses it, and a boat's is its bow, its origin at the waterline.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *

TAU = math.tau

def b(size, at, mat="metal", bevel=.004, grain=None):
    """A box with one cut to its edges, or none where it is too thin for that to be seen."""
    return box(size, at, mat, bevel=bevel if min(size) > .046 else 0, segments=1, grain=grain)

def bar(a, z, r, mat, sides=6):
    """A thin rod, its ends cut square."""
    a, z = Vector(a), Vector(z); y = z-a; p = lathe([(0, 0), (r, 0), (r, y.length), (0, y.length)], mat, sides, y.normalized())
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(y.normalized()).to_matrix())
    return p.move(*a)

def hexed(r, n=6):
    return [(r*math.cos(TAU*k/n), r*math.sin(TAU*k/n)) for k in range(n)]

def tube(path, r, mat, sides=6, closed=False):
    return sweep(path, hexed(r, sides), mat, closed=closed)

def strut(a, z, w, d, mat, bevel=.004):
    """A squared timber or flat from a to z, `w` across and `d` deep."""
    return sweep([a, z], [(-w/2, -d/2), (w/2, -d/2), (w/2, d/2), (-w/2, d/2)], mat)

def shape(part, f):
    """Move every corner by f(Vector)."""
    for v in part.bm.verts: v.co = Vector(f(v.co))
    return part

def skin(rows, mat, grain=None, smooth=50., both=0., closed=False):
    """A sheet through rows of as many points each. With `both` it has a back that far behind it."""
    bm = bmesh.new(); grid = [[bm.verts.new(p) for p in r] for r in rows]; n = len(grid[0])
    for lo, hi in zip(grid, grid[1:]):
        for i in range(n if closed else n-1): bm.faces.new((lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]))
    p = Part(bm, mat, grain, smooth)
    if not both: return p
    bm.normal_update(); ns = {v: v.normal.copy() for v in bm.verts}
    back = bm.copy(); back.verts.ensure_lookup_table(); bm.verts.ensure_lookup_table()
    for v, w in zip(back.verts, bm.verts): v.co -= ns[w]*both
    bmesh.ops.reverse_faces(back, faces=back.faces)
    return [p, Part(back, mat, grain, smooth)]

def loft(rings, mat, caps=True, grain=None, smooth=50.):
    """A closed skin over rings of as many points each."""
    p = skin(rings, mat, grain, smooth, closed=True)
    if caps:
        p.bm.verts.ensure_lookup_table(); n = len(rings[0]); m = len(p.bm.verts)
        for ids in (range(n-1, -1, -1), range(m-n, m)):
            try: p.bm.faces.new([p.bm.verts[i] for i in ids])
            except ValueError: pass
    bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
    return p

def ball(r, at, mat, seg=8, rings=5, squash=1.):
    """A small round thing: fruit, a pebble, a bead."""
    return lathe([(r*math.sin(math.pi*k/rings), -r*squash*math.cos(math.pi*k/rings)) for k in range(rings+1)], mat, seg).move(*at)

def dome(r, at, mat, seg=7, rings=3, squash=1.):
    """The half of one that shows."""
    return lathe([(r*math.cos(math.pi/2*k/rings), r*squash*math.sin(math.pi/2*k/rings)) for k in range(rings+1)], mat, seg).move(*at)

def text(words, high, thick, mat, at=(0, 0, 0), middle=True, gap=1.05):
    """Cut-out letters `high` tall in capitals, standing on z = at.z. Blender's own Inter."""
    c = bpy.data.curves.new("t", 'FONT'); c.body = words
    c.font = bpy.data.fonts.load(bpy.utils.system_resource('DATAFILES', path='fonts')+'/Inter.woff2', check_existing=True)
    c.size = high/.523; c.extrude = thick/2; c.resolution_u = 1; c.space_character = gap; c.align_x = 'CENTER' if middle else 'LEFT'
    o = bpy.data.objects.new("t", c); bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.to_mesh()); o.to_mesh_clear(); bpy.data.objects.remove(o)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return Part(bm, mat, X).move(at[0], at[1], at[2]+thick/2)

def blades(count, high, lean, wide, seed, mat, spread=.10, arc=TAU):
    """Arching leaves from one crown."""
    r = random.Random(seed); bm = bmesh.new()
    for i in range(count):
        a = r.random()*arc; h = high*r.uniform(.6, 1.1); l = lean*r.uniform(.3, 1.15); c, s = math.cos(a), math.sin(a); d = spread*math.sqrt(r.random()); a0 = r.random()*TAU
        ox, oz = d*math.cos(a0), d*math.sin(a0); prev = None; n = 3
        for k in range(n+1):
            t = k/n; w = wide*(1.-t**1.6)*.5+.0008; o = l*t**1.8; y = h*(t-.30*(l/max(h, .01))*t**3)
            p = (bm.verts.new((ox+c*o-s*w, y, oz+s*o+c*w)), bm.verts.new((ox+c*o+s*w, y, oz+s*o-c*w)))
            if prev: bm.faces.new((prev[0], prev[1], p[1], p[0]))
            prev = p
    return Part(bm, mat, Y, 180.)

def leafy(count, size, half, seed, mat="court_leaf", up=0.):
    """Loose leaves in a rounded mass `half` across, from y = `up`."""
    r = random.Random(seed); bm = bmesh.new()
    for i in range(count):
        y = r.uniform(.05, 1.); a = r.random()*TAU; k = math.sqrt(1-y*y); n = Vector((k*math.cos(a), y, k*math.sin(a))); at = Vector((n.x*half[0], up+n.y*half[1], n.z*half[2]))*1.
        way = (n+Vector((r.gauss(0, .5), r.gauss(.2, .5), r.gauss(0, .5)))).normalized(); side = way.cross(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1)))).normalized(); l = size*r.uniform(.8, 1.2); w = l*.28; tip = at+way*l; mid = at+way*l*.45+n*.006
        bm.faces.new([bm.verts.new(p) for p in (at, mid+side*w, tip)]); bm.faces.new([bm.verts.new(p) for p in (at, tip, mid-side*w)])
    return Part(bm, mat, Y, 180.)

def blossom(at, r, seed, mat="quay_petal", petals=5):
    """One flower: petals round an eye, facing up and a little out."""
    q = random.Random(seed); bm = bmesh.new(); tilt = Matrix.Rotation(q.uniform(-.7, .7), 3, 'X') @ Matrix.Rotation(q.uniform(-.7, .7), 3, 'Z')
    mid = bm.verts.new(tilt @ Vector((0, -r*.15, 0))); a0 = q.random()*TAU; rim = []
    for k in range(petals*2):
        a = a0+TAU*k/(petals*2); d = r if k % 2 == 0 else r*.55
        rim.append(bm.verts.new(tilt @ Vector((d*math.cos(a), r*(.18 if k % 2 == 0 else .02), d*math.sin(a)))))
    for k in range(petals*2): bm.faces.new((mid, rim[(k+1) % (petals*2)], rim[k]))
    p = Part(bm, mat, X, 180.); p.piece = q.random(); return p.move(*at)

def flowers(count, high, half, seed, r=.032):
    """Heads on stalks over a mat of leaves."""
    q = random.Random(seed); out = [blades(int(count*1.3), high*.8, high*.35, .018, seed, "court_blade", half)]
    # A drift is mostly of one colour.
    main = q.random()
    for i in range(count):
        a, d = q.random()*TAU, half*math.sqrt(q.random()); x, z = d*math.cos(a), d*math.sin(a); y = high*q.uniform(.75, 1.08)
        f = blossom((x*1.15, y, z*1.15), r*q.uniform(.8, 1.2), seed*97+i); f.piece = main if q.random() < .7 else q.random(); out.append(f)
    return out

# ---- sitting outside

@prop
def quay_chair():
    """A folding chair: two bent steel frames, slats for a seat and a back."""
    out = []
    for s in (-1, 1):
        out += [strut((s*.185, 0, .20), (s*.185, .86, -.24), .012, .026, "court_frame"), strut((s*.165, 0, -.21), (s*.165, .45, .19), .012, .024, "court_frame")]
    out += [bar((-.18, .12, .138), (.18, .12, .138), .006, "court_frame"), bar((-.165, .13, -.095), (.165, .13, -.095), .006, "court_frame")]
    for i in range(6): out.append(b((.40, .014, .054), (0, .452+.004*abs(i-2.5), .185-.066*i), "quay_paint", .003, X))
    for y in (.64, .72, .80): out.append(b((.39, .058, .012), (0, y, -.128-(y-.64)*.512), "quay_paint", .003, X).turn(-27, X, (0, y, -.128-(y-.64)*.512)))
    return out, {"reach": .25}

def cup(x, z, y):
    return [lathe([(0, 0), (.030, .002), (.062, .010), (.064, .013), (.03, .007), (0, .006)], "pine_white", 14).move(x, y, z),
            lathe([(0, .012), (.024, .012), (.037, .040), (.040, .062), (.037, .062), (.034, .042), (.0, .040)], "pine_white", 12).move(x, y, z), lathe([(0, .050), (.036, .050)], "ctrl_tea", 12).move(x, y, z)]

def top(y, r=.36):
    return [lathe([(0, y-.022), (r-.010, y-.022), (r, y-.014), (r, y-.004), (r-.004, y), (0, y)], "quay_marble", 28), lathe([(r-.03, y-.030), (r+.004, y-.030), (r+.004, y-.004), (r, y-.004), (r, y-.026), (r-.03, y-.026)], "court_steel", 28)]

@prop
def quay_table():
    """A round café table on a cast foot, somebody's cup and the menu on it."""
    out = top(.74)+[lathe([(0, .02), (.030, .02), (.026, .10), (.022, .60), (.040, .70), (.10, .715), (0, .715)], "court_frame", 14)]
    for k in range(4):
        a = TAU*(k+.5)/4; c, s = math.cos(a), math.sin(a)
        out.append(sweep([(c*.02, .085, s*.02), (c*.13, .060, s*.13), (c*.27, .012, s*.27)], [(-.018, -.010), (.018, -.010), (.012, .012), (-.012, .012)], "court_frame", scale=lambda t: 1.-.3*t))
    return out+cup(.14, .10, .74)+cup(-.17, -.08, .74)+[b((.10, .15, .004), (-.02, .815, .02), "court_oak", 0).turn(12, X, (0, .74, .02)), b((.12, .014, .05), (-.02, .747, .03), "court_oak", .003)], {"reach": .3}

@prop
def quay_parasol():
    """A square market parasol, 2.9 m, on a slab: a pole of oak, eight ribs, and canvas that sags between them."""
    H, L, E = 3.02, 2.42, 1.45; out = [b((.70, .075, .70), (0, .0375, 0), "court_kerb", .010), cyl((0, .075, 0), (0, .34, 0), .038, "court_steel", sides=12), cyl((0, .10, 0), (0, H+.02, 0), .025, "court_oak", sides=10, grain=Y), ball(.036, (0, H+.05, 0), "court_oak")]
    ends = [(E, E), (0, E*1.0), (-E, E), (-E, 0), (-E, -E), (0, -E), (E, -E), (E, 0)]
    for x, z in ends:
        lip = L+(.0 if x and z else .035); out += [bar((0, H-.06, 0), (x*.985, lip-.03, z*.985), .009, "court_oak"), bar((x*.02, 2.16, z*.02), (x*.5, (H+lip)/2-.07, z*.5), .007, "court_oak")]
    out.append(cyl((0, 2.10, 0), (0, 2.18, 0), .045, "court_oak", sides=10))
    for q in range(4):
        n = 6; rows = []
        for j in range(5):
            t = .015+.985*j/4; row = []
            for i in range(n+1):
                u = -1+2*i/n; lip = L+.035*(1-abs(u)); y = H-(H-lip)*t-.045*math.sin(math.pi*t)*(math.sin(math.pi*abs(u))**2)*1.
                row.append((u*E*t, y, E*t))
            rows.append(row)
        out.append(skin(rows, "quay_awning", X, 30.).turn(90*q))
        val = [[(u*E, L+.035*(1-abs(u))-d, E+.004) for u in [-1+2*i/12 for i in range(13)]] for d in (0, .10)]+[[(-E+2*E*i/12, L+.035*(1-abs(-1+2*i/12))-(.17 if i % 2 else .13), E+.006) for i in range(13)]]
        out.append(skin(val, "quay_awning", X, 30.).turn(90*q))
    for p in out:
        if p.mat == "quay_awning": p.shift = (0., .10)
    return out, {"reach": .5, "shade": .6}

@prop
def quay_picnic():
    """A picnic table with its benches on the same frame, 1.9 m."""
    out = []
    for i in range(5): out.append(b((1.9, .038, .135), (0, .741, -.29+.145*i), "quay_plank", .006, X))
    for s in (-1, 1):
        for i in range(2): out.append(b((1.9, .038, .135), (0, .441, s*(.62+.145*i)), "quay_plank", .006, X))
        x = s*.66
        for k in (-1, 1): out.append(strut((x, 0, k*.62), (x, .722, k*.20), .045, .10, "quay_plank"))
        out += [b((.045, .09, 1.55), (x, .378, 0), "quay_plank", .005, Z), b((.045, .08, .70), (x, .682, 0), "quay_plank", .005, Z), strut((x, .39, 0), (s*.16, .70, 0), .05, .07, "quay_plank")]
    return out, {"reach": .5}

@prop
def quay_chess():
    """A stone table with a board let into it and two stools, a game left half way."""
    out = [lathe([(0, 0), (.24, 0), (.24, .05), (.13, .10), (.11, .60), (.20, .68), (0, .68)], "court_kerb", 20), b((.86, .07, .86), (0, .715, 0), "court_kerb", .012), b((.47, .004, .47), (0, .7515, 0), "court_steel", 0)]
    r = random.Random(6)
    out.append(b((.444, .006, .444), (0, .7525, 0), "ctrl_black", 0))
    for i in range(8): out += [b((.054, .0015, .054), ((i-3.5)*.0555, .7560, (j-3.5)*.0555), "quay_marble", 0) for j in range(8) if (i+j) % 2]
    for side, mat in ((-1, "quay_marble"), (1, "ctrl_black")):
        for n in range(9):
            i, j = r.randrange(8), int(3.5+side*r.uniform(.6, 3.5)); tall = r.choice((.045, .045, .06, .08))
            out.append(lathe([(.017, 0), (.017, .006), (.008, .014), (.007, tall*.65), (.012, tall*.75), (.009, tall), (0, tall+.004)], mat, 8).move((i-3.5)*.0555, .7565, (j-3.5)*.0555))
        out += [lathe([(0, 0), (.16, 0), (.16, .04), (.11, .08), (.10, .36), (.17, .42), (.175, .46), (0, .465)], "court_kerb", 18).move(0, 0, side*.78)]
    return out, {"reach": .4}

@prop
def quay_tub():
    """An oak planter on feet, 1.1 m by .5, with a lining, and flowers over its edge."""
    out = [b((1.06, .40, .46), (0, .26, 0), "ctrl_black", 0)]
    for s in (-1, 1):
        for i in range(4): out += [b((1.10, .098, .022), (0, .115+.102*i, s*.240), "quay_plank", .004, X), b((.022, .098, .46), (s*.540, .115+.102*i, 0), "quay_plank", .004, Z)]
        for k in (-1, 1): out.append(b((.05, .50, .05), (s*.545, .25, k*.245), "court_frame", .004, Y))
    out += [b((1.0, .01, .42), (0, .470, 0), "court_mulch", 0)]
    for i in range(3): out += [p.move((i-1)*.34, .44, 0) for p in [leafy(34, .085, (.20, .20, .20), 40+i)]+flowers(11, .30, .15, 60+i, .036)]
    return out, {"reach": .25}

def bed(seed):
    return flowers(22, .42, .26, seed, .036)+[leafy(40, .09, (.27, .16, .27), seed+5)]

@prop
def quay_flowers():
    """A drift of garden flowers, half a metre across."""
    return bed(3), {"reach": .25}

@prop
def quay_flowers_b():
    return bed(8), {"reach": .25}

@prop
def quay_marram():
    """Dune grass: a stiff pale tussock, its blades rolled against the wind."""
    return [blades(38, .74, .46, .011, 15, "quay_marram", .13), blades(12, .56, .50, .012, 16, "court_straw", .13)], {"reach": .3}

@prop
def quay_bike():
    """A bicycle for town: a bent frame, guards, a basket, leaning on its stand."""
    R = .335; out = []; f = "quay_paint"; blk = "ctrl_black"
    for z in (-.53, .53):
        out += [lathe([(R-.028, -.014), (R, -.017), (R+.012, 0), (R, .017), (R-.028, .014)], "van_tyre", 26).turn(90, Z).move(0, R+.012, z), lathe([(R-.040, -.008), (R-.026, -.012), (R-.026, .012), (R-.040, .008)], "court_steel", 26).turn(90, Z).move(0, R+.012, z), cyl((-.035, R+.012, z), (.035, R+.012, z), .022, "court_steel", sides=10)]
        for k in range(10):
            a = TAU*k/10; out.append(bar((.02*(1 if k % 2 else -1), R+.012, z), (0, R+.012+.30*math.sin(a), z+.30*math.cos(a)), .0012, "court_steel", 3))
        out.append(sweep([(0, R+.012+(R+.03)*math.sin(math.radians(a)), z+(R+.03)*math.cos(math.radians(a))) for a in range(15, 176, 20)], [(-.026, 0), (0, .010), (.026, 0), (.024, -.004), (0, .006), (-.024, -.004)], f))
    hub = lambda z: (0, R+.012, z); bb, seat, head, fork = (0, .29, -.08), (0, .80, -.26), (0, .90, .33), (0, .70, .39)
    for a, z, r in ((bb, seat, .016), (bb, fork, .017), ((0, .52, -.163), head, .014), (head, fork, .019)): out.append(bar(a, z, r, f, 8))
    for s in (-1, 1): out += [bar((s*.045, R+.012, -.53), (s*.02, .29, -.08), .009, f), bar((s*.045, R+.012, -.53), (s*.02, .70, -.225), .008, f), tube([(s*.02, .70, .39), (s*.045, .62, .42), (s*.045, R+.012, .53)], .010, f)]
    out += [bar(seat, (0, .94, -.31), .013, "court_steel", 8), bar(head, (0, 1.03, .285), .013, "court_steel", 8), tube(bend([(-.29, 1.02, .10), (-.24, 1.05, .22), (0, 1.03, .285), (.24, 1.05, .22), (.29, 1.02, .10)], .05, 3), .011, "court_steel"), shape(cushion((.18, .06, .26), (0, .965, -.32), blk, puff=.01, round_=.025, cuts=3), lambda v: (v.x*(1.-.55*max(0, (v.z+.34)/.18)), v.y, v.z))]
    for s in (-1, 1): out += [bar((s*.29, 1.02, .10), (s*.295, 1.012, .02), .016, "quay_hide", 8), bar((s*.04, .29+s*.02, -.08), (s*.055, .29+s*.15, -.08+s*.06), .009, "court_steel"), b((.09, .02, .06), (s*.10, .29+s*.15, -.08+s*.06), blk, .004)]
    out += [lathe([(.075, -.004), (.085, -.004), (.085, .004), (.075, .004)], "court_steel", 16).turn(90, Z).move(.04, .29, -.08), b((.012, .075, .42), (.046, .31, -.31), f, .005)]
    # A wicker basket before the bars.
    ring = lambda y, k: [(x*k, y, .47+z*k) for x, z in rounded(.34, .25, .05, 3)]
    out += skin([ring(.78, .82), ring(.86, .90), ring(1.0, 1.)], "quay_wicker", X, 40., both=.008, closed=True)+[skin([ring(.78, .82), [(0, .78, .47)]*len(ring(0, 1))], "quay_wicker", X)]
    out.append(bar((.03, .29, -.12), (.17, .004, -.10), .008, "court_steel"))
    return [p.turn(-5, Z) if isinstance(p, Part) else p for p in out], {"reach": .25}

@prop
def quay_mast():
    """A pole that strings of lamps hang from, 4.3 m."""
    return [b((.22, .016, .22), (0, .008, 0), "court_frame", .003), lathe([(0, .016), (.050, .016), (.050, .10), (.040, .14), (.030, 4.22), (.034, 4.24), (.034, 4.30), (0, 4.32)], "court_frame", 12), lathe([(.034, 4.10), (.050, 4.105), (.050, 4.12), (.034, 4.125)], "court_steel", 12)]+screws([(sx*.08, .016, sz*.08) for sx in (-1, 1) for sz in (-1, 1)], (0, 1, 0), .010, "court_steel", 6), {"reach": .2}

@prop
def quay_festoon():
    """Eight metres of cable from pole to pole, x 0 to 8 and hung at y = 0, a bulb every two thirds of a metre."""
    sag = lambda x: -.62*(1-((x-4)/4)**2); out = [tube([(x*.5, sag(x*.5), 0) for x in range(17)], .006, "court_gasket", 4)]
    for i in range(12):
        x = .335+.667*i; y = sag(x)
        out += [cyl((x, y-.005, 0), (x, y-.055, 0), .016, "court_gasket", sides=5, bevel=0), lathe([(0, -.082), (.018, -.076), (.030, -.056), (.031, -.040), (.020, -.014), (.012, 0), (0, 0)], "lamp", 7).move(x, y-.052, 0)]
    return out, {"floor": False, "shade": 0.}

@prop
def quay_bunting():
    """Eight metres of cord hung with pennants, for the wind."""
    out = [tube([(x*.8, -.45*(1-((x*.8-4)/4)**2), 0) for x in range(11)], .004, "quay_pennant_a", 3)]
    for i in range(22):
        x = .18+.36*i; y = -.45*(1-((x-4)/4)**2); g = bmesh.new(); vs = [g.verts.new(p) for p in ((x-.12, y-.45*((x-.12-4)**2-(x-4)**2)/-16-.002, 0), (x+.12, y-.45*((x+.12-4)**2-(x-4)**2)/-16-.002, 0), (x, y-.30, 0))]
        g.faces.new(vs[::-1]); out.append(Part(g, "quay_pennant_"+"abc"[i % 3], X))
    return out, {"floor": False, "shade": 0.}

@prop
def quay_pole():
    """A flagpole, 8 m of tapered white, its cleat and halyard and a gilt ball."""
    return [lathe([(0, 0), (.16, 0), (.16, .03), (.085, .06), (.070, .30), (.030, 7.9), (.045, 7.92), (.045, 7.95), (0, 7.95)], "pine_white", 16), ball(.075, (0, 8.02, 0), "brass", 14, 8), tube([(.075, .95, 0), (.055, 4., 0), (.040, 7.88, 0)], .005, "quay_rope", 4), b((.02, .13, .03), (.078, 1.0, 0), "court_steel", .004)]

@prop
def quay_flag():
    """A flag 1.8 m by 1.1 for the pole, in two fields, its hoist at x = 0."""
    out = []; n = 14
    for lo, hi, mat in ((0, .55, "quay_flag_a"), (.55, 1.1, "quay_flag_b")): out.append(skin([[(1.8*i/n, y, 0) for i in range(n+1)] for y in (lo, (lo+hi)/2, hi)], mat, X))
    return out, {"floor": False, "shade": 0.}

@prop
def quay_banner():
    """Cloth on a front, .9 m by 4, hung from a rod at y = 0."""
    return [skin([[(-.45+.15*i, -4.*j/16, 0) for i in range(7)] for j in range(17)], "quay_banner", X), cyl((-.50, 0, 0), (.50, 0, 0), .016, "court_steel", sides=8)], {"floor": False, "shade": 0.}

@prop
def quay_kiosk():
    """A timber kiosk, 3 m by 2.4: boarded below, a shutter up over the counter, light over the board within, a zinc roof
    with deep eaves."""
    W, D = 3.0, 2.4; out = [b((W, .12, D), (0, .06, 0), "court_base", .006), b((W-.06, .06, D-.06), (0, 2.63, 0), "quay_green", 0)]
    def boards(x0, x1, y0, y1, z, turn):
        n = max(1, round((x1-x0)/.125)); w = (x1-x0)/n
        return [b((w-.004, y1-y0, .024), (x0+w*(k+.5), (y0+y1)/2, z), "quay_green", 0, Y).turn(turn) for k in range(n)]
    out += boards(-W/2, W/2, .12, 1.0, D/2-.012, 0)+boards(-W/2, W/2, .12, 2.6, D/2-.012, 180)+boards(-D/2, D/2, .12, 2.6, W/2-.012, 90)+boards(-D/2, D/2, .12, 1.0, W/2-.012, -90)+boards(-D/2, -.5, 1.0, 2.6, W/2-.012, -90)
    for sx in (-1, 1):
        for sz in (-1, 1): out.append(b((.10, 2.50, .10), (sx*(W/2-.03), 1.36, sz*(D/2-.03)), "pine_white", .006, Y))
    out += [b((W+.16, .045, .52), (0, 1.03, D/2+.06), "court_oak", .008, X), b((W, .16, .05), (0, 2.52, D/2-.02), "pine_white", .004, X), b((.05, .16, 1.7), (-W/2+.02, 2.52, .33), "pine_white", .004, Z), b((.52, .045, 1.75), (-W/2-.06, 1.03, .32), "court_oak", .008, Z)]
    # The shutter, propped, and the back of the shop: shelves, tins, a machine.
    out += [b((W-.20, .035, .86), (0, 2.62, D/2+.36), "quay_green", .006, X).turn(-16, X, (0, 2.62, D/2-.05)), bar((-1.30, 2.40, D/2), (-1.30, 2.70, D/2+.62), .010, "court_steel"), bar((1.30, 2.40, D/2), (1.30, 2.70, D/2+.62), .010, "court_steel")]
    for y in (1.35, 1.72, 2.09): out.append(b((W-.2, .025, .26), (0, y, -D/2+.16), "court_oak", .003, X))
    r = random.Random(3)
    for y in (1.3625, 1.7325, 2.1025):
        x = -1.28
        while x < 1.25:
            w = r.uniform(.07, .13); h = r.uniform(.12, .25)
            if r.random() < .82: p = lathe([(0, 0), (w*.48, 0), (w*.48, h*.9), (w*.36, h), (0, h)], "quay_tin", 6).move(x+w/2, y, -D/2+.16); p.piece = r.random(); out.append(p)
            x += w+.045
    out += [b((.62, .46, .42), (-.70, 1.28, .52), "court_steel", .02), b((.56, .03, .36), (-.70, 1.52, .52), "ctrl_black", .004), b((.30, .26, .30), (.95, 1.18, .60), "court_frame", .02)]+[cyl((-.86+.16*k, 1.22, .74), (-.86+.16*k, 1.13, .78), .026, "ctrl_black", sides=8) for k in range(3)]
    out += [b((2.4, .03, .05), (0, 2.45, -.1), "lamp", .004, X)]
    # The roof: a low hip of standing seams, its gutter all round.
    e, h = .55, .62; x, z = W/2+e, D/2+e; ridge = W/2-D/2+.25; lo = 2.66
    top_ = [((-x, lo, z), (x, lo, z), (ridge, lo+h, 0), (-ridge, lo+h, 0)), ((x, lo, -z), (-x, lo, -z), (-ridge, lo+h, 0), (ridge, lo+h, 0)), ((x, lo, z), (x, lo, -z), (ridge, lo+h, 0), (ridge, lo+h, 0)), ((-x, lo, -z), (-x, lo, z), (-ridge, lo+h, 0), (-ridge, lo+h, 0))]
    for a, c, d, f in top_:
        a, c, d, f = map(Vector, (a, c, d, f)); g = bmesh.new(); vs = [g.verts.new(p) for p in ((a, c, d, f) if (d-f).length > .01 else (a, c, d))]; g.faces.new(vs); out.append(Part(g, "quay_zinc", (d+f)/2-(a+c)/2)); n = round((c-a).length/.45)
        for k in range(1, n):
            p = a.lerp(c, k/n); mid = (a+c)/2; t = k/n
            half = (c-a).length/2; into = 1. if (d-f).length > .01 and abs(t-.5)*2*half < ridge else (1-abs(t-.5)*2)/(1-(ridge/half if (d-f).length > .01 else 0)); q = p+((d+f)/2-mid)*max(.02, into)
            out.append(strut(p+Vector((0, .008, 0)), q+Vector((0, .008, 0)), .012, .028, "quay_zinc"))
    out += [b((2*x+.04, .09, .05), (0, lo-.02, s*z), "quay_zinc", .008, X) for s in (-1, 1)]+[b((.05, .09, 2*z), (s*x, lo-.02, 0), "quay_zinc", .008, Z) for s in (-1, 1)]+[b((2*x-.06, .02, 2*z-.06), (0, lo-.03, 0), "court_soffit", 0, X), b((2*ridge+.1, .05, .12), (0, lo+h+.01, 0), "quay_zinc", .01, X)]
    return out, {"reach": .7}

@prop
def quay_post():
    """A signpost for four arms: a square of oak on an iron shoe."""
    return [b((.20, .02, .20), (0, .01, 0), "court_cast", .004), b((.13, .30, .13), (0, .17, 0), "court_cast", .008), b((.10, 2.75, .10), (0, 1.55, 0), "court_oak", .008, Y), lathe([(0, 0), (.075, 0), (.075, .02), (0, .07)], "court_cast", 4).turn(45).move(y=2.925)]

@prop
def quay_arm():
    """One arm of it, 1.05 m toward +x from the post, pointed at its end."""
    return [slab([(.055, -.075), (.99, -.075), (1.08, 0), (.99, .075), (.055, .075)], .026, "court_letter", bevel=.003, segments=1, plane="xy", grain=X), b((.03, .16, .06), (.050, 0, 0), "court_cast", .004)], {"floor": False}

# ---- the harbour

@prop
def quay_bitt():
    """A mooring post of cast iron, worn bright where ropes have run, on a plate let into the stone."""
    return [lathe([(0, 0), (.30, 0), (.30, .03), (.21, .05), (.17, .12), (.155, .34), (.20, .42), (.235, .46), (.235, .51), (.19, .555), (0, .575)], "quay_iron", 28)]+screws([(.255*math.cos(TAU*k/6), .03, .255*math.sin(TAU*k/6)) for k in range(6)], (0, 1, 0), .022, "quay_iron", 6)+[
        tube([(.21*math.cos(a), .17+.030*a/TAU, .21*math.sin(a)) for a in [TAU*k/16 for k in range(38)]]+[(.30, .10, .30), (.36, .02, .60), (.38, .02, .95)], .019, "quay_rope", 6)], {"reach": .3}

@prop
def quay_ladder():
    """A ladder down the wall to the water, its hoops over the coping. The top of the wall is y = 0 and its face z = 0."""
    out = []
    for s in (-1, 1): out.append(tube(bend([(s*.21, -.02, -.52), (s*.21, .86, -.52), (s*.21, .86, .10), (s*.21, -6.6, .10)], .22, 5), .022, "court_steel", 8))
    for k in range(20): out.append(bar((-.21, -.34-.31*k, .10), (.21, -.34-.31*k, .10), .014, "court_steel"))
    for k in range(5):
        for s in (-1, 1): out.append(b((.05, .05, .10), (s*.21, -.5-1.4*k, .05), "court_steel", .004))
    return out, {"floor": False, "reach": .3}

@prop
def quay_ring():
    """A ring on its plate in the wall's face, z = 0, and the rust it has let down the stone."""
    return [b((.20, .20, .02), (0, 0, .01), "quay_iron", .004), tube([(0, .04, .02), (0, .05, .055), (0, .02, .06), (0, 0, .02)], .014, "quay_iron"), sweep([(.11*math.sin(TAU*k/16), -.10+.11*math.cos(TAU*k/16), .055-.02*math.cos(TAU*k/16)) for k in range(16)], hexed(.014), "quay_iron", closed=True)], {"floor": False}

@prop
def quay_fender():
    """A timber fender the height of the wall, its face shod, for what comes alongside. The wall's face is z = 0."""
    return [b((.32, 7.0, .26), (0, -3.6, .13), "quay_pile", .02, Y), b((.22, 5.2, .03), (0, -3.0, .275), "court_rubber", .008, Y)]+[cyl((0, y, .25), (0, y, .295), .035, "quay_iron", sides=8) for y in (-.6, -1.9, -3.2, -4.5)], {"floor": False}

@prop
def quay_pontoon():
    """Six metres of floating walkway, 2.4 m wide, its deck at y = 0: boards over a steel frame on floats, a rubbing strake,
    cleats."""
    out = []; n = 41
    for i in range(n): out.append(b((.138, .032, 2.36), (-2.93+5.86*i/(n-1), -.016, 0), "quay_afloat", 0, Z))
    for s in (-1, 1): out += [b((6.0, .16, .06), (0, -.10, s*1.18), "court_steel", .006, X), b((5.98, .09, .06), (0, -.07, s*1.235), "court_rubber", .012, X)]+[p.move(x, 0, s*1.02) for x in (-2., 2.) for p in (b((.24, .03, .05), (0, .055, 0), "court_steel", .010, X), b((.06, .055, .04), (0, .024, 0), "court_steel", .004))]
    for x in (-2.1, 0, 2.1): out.append(b((1.5, .60, 2.0), (x, -.42, 0), "quay_float", .05))
    return out, {"floor": False, "reach": .4}

@prop
def quay_pile():
    """What holds the pontoon: a steel pile out of the bed with a white cap, y = 0 the water."""
    return [cyl((0, -5.5, 0), (0, 2.9, 0), .19, "quay_pile", sides=18), lathe([(.20, 2.86), (.21, 2.90), (.16, 3.05), (0, 3.18)], "pine_white", 18), ring_((0, .75, 0), .27, .12, "quay_iron")], {"floor": False}

def ring_(at, r, high, mat, thick=.03, sides=18):
    return lathe([(r-thick, -high/2), (r, -high/2), (r, high/2), (r-thick, high/2), (r-thick, -high/2)], mat, sides).move(*at)

def stations(L, B, draft, sheer, n=14, m=8, bow=2.2, stern=.72, rake=.5, flare=0., full=.5):
    """A hull's skin as rows from stern to bow, each from the port gunwale round the keel to the starboard one:
    (height of the gunwale there, points as a function of a list of levels)."""
    def row(t):
        z = (t-.5)*L; f = (1-(max(0., t-.42)/.58)**bow)*(stern+(1-stern)*math.sin(min(t/.42, 1.)*math.pi/2)); top_ = sheer(t); dr = draft*(1-max(0., (t-.72)/.28)**2*.95)
        def side(y):
            u = max(0., min(1., (y+dr)/(top_+dr))); x = B/2*max(f, .012)*(u**full) if u > 0 else 0.
            x *= 1+flare*max(0, t-.6)*(u-.6); return (x, y, z+rake*max(0., t-.55)/.45*(u-.35)*1.)
        return top_, dr, side
    return row

def hull(row, levels, mat, n=16, lo=0., hi=1.):
    """The skin of it between two heights, given by functions of t, on both sides."""
    out = []
    for s in (-1, 1):
        rows = []
        for i in range(n+1):
            t = lo+(hi-lo)*i/n; top_, dr, side = row(t); a, c = levels(t, top_, dr); rows.append([(s*x, y, z) for x, y, z in (side(a+(c-a)*k/5) for k in range(6))])
        p = skin(rows, mat, Z, 60.); bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
        c = sum((f.normal.x for f in p.bm.faces))
        if c*s < 0: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
        out.append(p)
    return out

def transom(row, mat, lo=None):
    top_, dr, side = row(0.); pts = [side(-dr+(top_+dr)*k/8) for k in range(9)]
    bm = bmesh.new(); vs = [bm.verts.new((-x, y, z)) for x, y, z in pts[::-1]]+[bm.verts.new((x, y, z)) for x, y, z in pts[1:]]
    f = bm.faces.new(vs); f.normal_update()
    if f.normal.z > 0: f.normal_flip()
    return Part(bm, mat, X)

def deck(row, down, mat, n=16, lo=0., hi=1., inset=.02, camber=.05):
    rows = []
    for i in range(n+1):
        t = lo+(hi-lo)*i/n; top_, dr, side = row(t); x, y, z = side(top_-down); x = max(.004, x-inset); rows.append([(k*x, top_-down+camber*(1-k*k)*x, z) for k in (-1, -.5, 0, .5, 1)])
    p = skin(rows, mat, Z, 40.); p.bm.normal_update()
    if sum(f.normal.y for f in p.bm.faces) < 0: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    return p

@prop
def quay_yacht():
    """A cruising yacht, 8.8 m, laid up for the week: her sail under its cover on the boom, the jib rolled, fenders out."""
    L, B = 8.8, 2.9; sheer = lambda t: .86+.34*max(0, t-.35)**2*2+.10*max(0, .35-t); row = stations(L, B, .50, sheer, rake=.75, stern=.74, full=.42)
    out = hull(row, lambda t, a, d: (-d, .05), "quay_deep")+hull(row, lambda t, a, d: (.05, .13), "quay_gelcoat")+hull(row, lambda t, a, d: (.13, a), "quay_hull")+[transom(row, "quay_hull"), deck(row, .03, "quay_gelcoat")]
    for s in (-1, 1): out.append(sweep([(s*(row(t)[2](row(t)[0])[0]-.012), row(t)[0]+.012, row(t)[2](row(t)[0])[2]) for t in [k/14 for k in range(15)]], [(-.022, -.016), (.022, -.016), (.018, .016), (-.018, .016)], "quay_teak"))
    y0 = .93
    # Coachroof, its ports, a hatch; the cockpit with seats, a tiller and coamings.
    def house(z, hw, h): return [(x*hw, y0-.10+h*y, z) for x, y in ((-1, 0), (-.93, .62), (-.80, .92), (-.4, 1.), (.4, 1.), (.80, .92), (.93, .62), (1, 0))]
    out.append(loft([house(-1.35, .92, .56), house(-1.25, .92, .60), house(.4, .86, .56), house(1.55, .66, .46), house(2.05, .52, .20)], "quay_gelcoat", smooth=35.))
    for s in (-1, 1):
        for z, w in ((-.85, .62), (-.05, .62), (.72, .50)): out.append(b((.012, .13, w), (s*(.895-.035*max(0, z)), y0+.17, z), "quay_port", .003, Z).turn(s*8, Z, (s*.88, y0+.17, z)))
        out += [b((.10, .30, 2.1), (s*.80, y0+.08, -2.45), "quay_gelcoat", .02, Z), b((.36, .03, 2.0), (s*.56, y0+.05, -2.45), "quay_teak", .005, Z), bar((s*.70, y0+.60, -1.2), (s*.60, y0+.58, 1.1), .012, "quay_teak")]
        out += [lathe([(0, 0), (.065, 0), (.055, .05), (.06, .11), (0, .12)], "quay_spar", 12).move(s*.83, y0+.23, -1.9)]
    out += [b((.80, .012, 2.0), (0, y0-.16, -2.45), "quay_teak", 0, Z), b((.62, .06, .62), (0, y0+.47, .75), "quay_port", .012), b((.60, .50, .03), (0, y0+.20, -1.37), "quay_teak", .004), b((.66, .05, .75), (0, y0+.50, -1.05), "quay_gelcoat", .012), strut((0, y0+.12, -3.9), (.10, y0+.34, -2.7), .035, .045, "quay_teak"), b((.05, 1.3, .30), (0, .35, -4.62), "quay_gelcoat", .015, Y)]
    # Spars and rigging.
    mz, H = .85, 11.4
    out += [lathe([(0, y0+.40), (.062, y0+.40), (.060, H*.8), (.040, H), (0, H)], "quay_spar", 10).move(z=mz), cyl((0, y0+1.10, mz), (0, y0+1.02, mz-3.75), .045, "quay_spar", sides=10)]
    cover = [[(.13*k*math.cos(a), y0+1.25-.02*i+.17*k*math.sin(a)*(1.25 if math.sin(a) > 0 else .7)+(.10*k if i < 2 else 0), mz-.10-3.55*i/9) for a in [TAU*q/10 for q in range(10)]] for i, k in enumerate((.95, 1.05, 1., .98, .92, .88, .82, .74, .66, .45))]
    out.append(loft(cover, "quay_cover", smooth=70.))
    for s in (-1, 1):
        out += [bar((0, H*.55, mz), (s*.62, H*.56, mz-.10), .016, "quay_spar"), tube([(s*1.28, y0+.02, mz-.05), (s*.62, H*.56, mz-.10), (0, H-.2, mz)], .0035, "quay_spar", 3), tube([(s*1.22, y0+.02, mz-.5), (0, H*.55, mz)], .0035, "quay_spar", 3)]
        rail = [(s*(row(t)[2](row(t)[0])[0]-.05), row(t)[0], row(t)[2](row(t)[0])[2]) for t in (.02, .18, .36, .54, .72, .86)]
        for x, y, z in rail: out.append(bar((x, y, z), (x, y+.62, z), .011, "quay_spar", 5))
        for h in (.32, .61): out.append(tube([(x, y+h, z) for x, y, z in rail], .003, "quay_spar", 3))
        x, y, z = rail[-1]; out.append(tube([(x, y+.61, z), (s*.16, y+.74, L/2+.05), (0, y+.75, L/2+.14)], .013, "quay_spar"))
        for z_ in (-2.2, .0, 2.0): t = z_/L+.5; w = row(t)[2](.5)[0]; out += [lathe([(0, -.30), (.05, -.28), (.105, -.20), (.11, .15), (.05, .27), (0, .30)], "quay_buoy", 12).move(s*(w+.11), .48, z_), bar((s*(w+.10), .75, z_), (s*(w-.02), row(t)[0]+.05, z_), .006, "quay_line", 3)]
    out += [tube([(0, 1.36, L/2+.02), (0, H-.35, mz+.09)], .046, "quay_cover", 7), tube([(0, .98, -L/2), (0, H, mz)], .0035, "quay_spar", 3), b((.05, .30, .03), (0, H+.13, mz), "quay_spar", .004), tube([(-.55, 1.42, -4.3), (-.55, 1.62, -4.32), (.55, 1.62, -4.32), (.55, 1.42, -4.3)], .013, "quay_spar"), lathe([(0, 0), (.21, 0), (.21, .28), (.16, .34), (0, .35)], "quay_buoy", 12).move(.42, .80, -4.05)]
    out.append(b((.04, .42, .62), (.0, 1.75, -4.55), "quay_cover", 0))
    return out, {"floor": False, "reach": .5}

@prop
def quay_dinghy():
    """A rowing boat, 3.6 m, clinker built: her lands show down each side, thwarts, oars laid along them."""
    L, B = 3.6, 1.44; row = stations(L, B, .16, lambda t: .40+.18*max(0, t-.3)**2*1.6+.05*max(0, .3-t), rake=.26, bow=2.0, stern=.70, full=.46); out = []
    # Seven strakes a side, each lapping the one below.
    for k in range(6):
        out += [shape(p, lambda v, q=k: (v.x*(1+.010*q), v.y, v.z)) for p in hull(row, lambda t, a, d, q=k: (-d+(a+d)*q/6, -d+(a+d)*(q+1)/6+.006), "quay_hull" if k > 1 else "quay_deep", 10)]
    out += [transom(row, "quay_teak"), deck(row, .30, "quay_teak", 10, .02, .93, .03, -.05)]
    ins = [shape(p, lambda v: (v.x*.955, v.y, v.z*.985)) for p in hull(row, lambda t, a, d: (a-.34, a), "quay_teak", 10)]
    for p in ins: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    out += ins
    for s in (-1, 1): out.append(sweep([(s*(row(t)[2](row(t)[0])[0]), row(t)[0]+.01, row(t)[2](row(t)[0])[2]) for t in [k/10 for k in range(11)]], [(-.030, -.018), (.022, -.018), (.022, .018), (-.030, .018)], "quay_teak"))
    for z, w in ((-1.25, 1.02), (-.30, 1.28), (.62, 1.14)): out.append(b((w, .026, .23), (0, .31, z), "quay_teak", .005, X))
    for s in (-1, 1): out += [bar((s*.20, .345, -1.35), (s*.30, .36, .75), .020, "quay_teak", 6), b((.13, .02, .55), (s*.33, .365, 1.02), "quay_teak", .006, Z)]
    return out+[lathe([(0, 0), (.12, 0), (.14, .20), (.13, .20), (.11, .02), (0, .02)], "quay_buoy", 12).move(.16, .12, -.8), tube([(.05*math.cos(a)*(3-a/9), .335+.004*a, 1.30+.05*math.sin(a)*(3-a/9)) for a in [k*.7 for k in range(18)]], .012, "quay_line", 4)], {"floor": False, "reach": .4}

@prop
def quay_launch():
    """The harbour's working boat, 7 m: a high bow, a small wheelhouse forward and an open well for pots."""
    L, B = 7.2, 2.6; row = stations(L, B, .45, lambda t: .78+.75*max(0, t-.35)**2*1.7, rake=.65, bow=2.4, stern=.82, flare=.35, full=.40)
    out = hull(row, lambda t, a, d: (-d, .07), "quay_deep")+hull(row, lambda t, a, d: (.07, .16), "quay_gelcoat")+hull(row, lambda t, a, d: (.16, a), "quay_hull")+[transom(row, "quay_hull"), deck(row, .02, "quay_gelcoat", 10, .56, 1.), deck(row, .42, "quay_teak", 8, .01, .60, .10)]
    ins = [shape(p, lambda v: (v.x*.95, v.y, v.z*.985)) for p in hull(row, lambda t, a, d: (a-.45, a), "quay_gelcoat", 10, .0, .60)]
    for p in ins: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    out += ins
    for s in (-1, 1): out += [sweep([(s*(row(t)[2](row(t)[0])[0]), row(t)[0]+.015, row(t)[2](row(t)[0])[2]) for t in [k/12 for k in range(13)]], [(-.05, -.025), (.035, -.025), (.03, .025), (-.05, .025)], "quay_teak"), sweep([(s*(row(t)[2](row(t)[0]-.24)[0]+.01), row(t)[0]-.24, row(t)[2](row(t)[0]-.24)[2]) for t in [k/12 for k in range(12)]], hexed(.035), "quay_line")]
    # The wheelhouse: raked glass on three sides, a roof with a lip, a light and an aerial.
    def ring4(y, w, z0, z1): return [(-w, y, z0), (w, y, z0), (w, y, z1), (-w, y, z1)]
    out += [loft([ring4(.62, .80, .40, 1.95), ring4(1.55, .78, .40, 1.92)], "quay_gelcoat", smooth=20.), loft([ring4(1.55, .74, .44, 1.86), ring4(2.18, .70, .44, 1.62)], "quay_port", smooth=20.), loft([ring4(2.18, .84, .20, 1.86), ring4(2.27, .84, .20, 1.86)], "quay_gelcoat", smooth=20.)]
    for x, z0, z1 in ((-.75, .42, .42), (.75, .42, .42), (-.75, 1.89, 1.64), (.75, 1.89, 1.64), (0, 1.89, 1.64), (-.75, 1.15, 1.05), (.75, 1.15, 1.05)): out.append(strut((x, 1.55, z0), (x*.945, 2.19, z1), .05, .05, "quay_gelcoat"))
    out += [bar((0, 2.27, .6), (0, 3.3, .55), .018, "quay_spar"), bar((.5, 2.27, .4), (.5, 3.9, .3), .006, "quay_spar", 4), lathe([(0, 0), (.05, 0), (.05, .10), (0, .13)], "quay_buoy", 10).move(0, 3.3, .55), b((.62, .34, .40), (0, .55, -2.9), "quay_port", .04), b((.40, .9, .30), (0, .05, -3.75), "quay_port", .05)]
    for k, (x, z) in enumerate(((-.62, -1.3), (.55, -1.6), (-.1, -1.2))): out += [b((.62, .36, .42), (x, .56, z), "quay_buoy" if k == 1 else "quay_teak", .02)]
    for s in (-1, 1): out += [lathe([(0, -.26), (.09, -.18), (.10, .15), (0, .26)], "quay_buoy", 10).move(s*(row(.3)[2](.4)[0]+.10), .42, -1.4)]
    return out, {"floor": False, "reach": .5}

SHIP = 36., 8.8
def ship_row():
    L, B = SHIP; return stations(L, B, 1.1, lambda t: 3.35+1.9*max(0, t-.5)**2*2.4+.45*max(0, .3-t), rake=2.6, bow=2.7, stern=.86, flare=.55, full=.30)

@prop
def quay_ship_hull():
    """The ferry's hull, 36 m by 8.8: a sheer that lifts to a flared bow, a rubbing strake, freeing ports, her name."""
    row = ship_row(); L, B = SHIP
    out = hull(row, lambda t, a, d: (-d, .22), "quay_ship_deep", 17)+hull(row, lambda t, a, d: (.22, .40), "quay_ship_white", 17)+hull(row, lambda t, a, d: (.40, a-1.05), "quay_ship_blue", 17)+hull(row, lambda t, a, d: (a-1.05, a), "quay_ship_white", 17)
    out += [transom(row, "quay_ship_blue"), deck(row, 1.0, "quay_ship_deck", 17, 0, 1, .06, .02)]
    ins = [shape(p, lambda v: (v.x-math.copysign(.09, v.x) if abs(v.x) > .1 else v.x, v.y, v.z-.05*(v.z > 15))) for p in hull(row, lambda t, a, d: (a-1.0, a), "quay_ship_white", 17, .0, .985)]
    for p in ins: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    out += ins; at = lambda t, y: row(t)[2](y)
    for s in (-1, 1):
        # A timber cap to the bulwark, the strake that meets the quay, tyres on chains along it.
        out.append(sweep([(s*(at(t, row(t)[0])[0]-.04), row(t)[0]+.03, at(t, row(t)[0])[2]) for t in [k/24 for k in range(25)]], [(-.11, -.035), (.09, -.035), (.09, .035), (-.11, .035)], "quay_ship_teak"))
        out.append(sweep([(s*(at(t, row(t)[0]-1.10)[0]+.03), row(t)[0]-1.10, at(t, row(t)[0]-1.10)[2]) for t in [k/24 for k in range(24)]], [(-.08, -.10), (.08, -.06), (.08, .06), (-.08, .10)], "quay_ship_dark"))
        for t in (.16, .30, .44, .58):
            y = row(t)[0]-1.55; x, _, z = at(t, y); out += [lathe([(.17, -.10), (.37, -.11), (.42, 0), (.37, .11), (.17, .10)], "quay_ship_dark", 10).turn(90, Z).move(s*(x+.14), y, z), bar((s*(x+.12), y+.38, z), (s*(x+.10), y+1.42, z), .014, "quay_ship_dark", 4)]
        for t in (.10, .24, .38, .52, .66): x, y, z = at(t, row(t)[0]-.86); out.append(b((.03, .16, .62), (s*(x+.005), y, z), "quay_ship_dark", .004, Z))
        for t in (.70, .77, .84): x, y, z = at(t, row(t)[0]-1.75); out.append(lathe([(0, .02), (.15, .02), (.19, .035), (.20, 0), (0, 0)], "quay_ship_dark", 16).turn(-90*s, Z).move(s*x, y, z))
        # Her name each side of the bow, on the hull's own curve, and an anchor under it.
        name = text("TERN", .46, .02, "quay_ship_white")
        def onto(v, s=s):
            t = .845-s*v.x/L; y = row(t)[0]-1.62+v.y; x, _, z = at(t, y); return (s*(x+.012+v.z), y, z)
        shape(name, onto)
        bmesh.ops.recalc_face_normals(name.bm, faces=name.bm.faces); out.append(name)
        x, y, z = at(.915, 2.7); out += [b((.10, .72, .12), (s*(x+.07), y, z), "quay_ship_dark", .02, Y).turn(-s*12, Z, (s*x, y, z)), b((.09, .13, .66), (s*(x+.02), y-.32, z), "quay_ship_dark", .03, Z)]
    out += [text("THE CRESCENT", .22, .02, "quay_ship_white").turn(180).move(0, 2.05, -L/2-.02), b((.9, .30, .9), (0, 3.45, 15.1), "quay_ship_dark", .05), cyl((-.62, 3.85, 15.1), (.62, 3.85, 15.1), .24, "quay_ship_dark", sides=14)]
    for s in (-1, 1):
        for z, y in ((14., 3.35), (-16.6, 2.85), (-13.6, 2.7)): out += [cyl((s*1.75, y-.2, z+q), (s*1.75, y+.42, z+q), .11, "quay_ship_dark", sides=8, bevel=0) for q in (-.24, .24)]
    return out, {"floor": False, "reach": 1.2}

def windows(z0, z1, y0, y1, n, x, mat="quay_ship_glass", frame="quay_ship_white"):
    """Round-cornered panes in a wall that faces +x or -x, each in its raised frame."""
    out = []; w = (z1-z0)/n
    for k in range(n):
        z = z0+w*(k+.5); pw, ph = w*.78, y1-y0; s = 1 if x > 0 else -1
        out += [slab([(a, c) for a, c in rounded(pw+.10, ph+.10, .16, 1)], .05, frame, bevel=0, segments=1, plane="zy").move(x, (y0+y1)/2, z), slab(rounded(pw, ph, .12, 1), .05, mat, bevel=0, segments=1, plane="zy").move(x+s*.008, (y0+y1)/2, z)]
    return out

def rail_(path, y, mat="quay_ship_white", high=1.05, every=1.5):
    """A ship's rail: stanchions, two rods and a capping."""
    out = []; pts = [Vector((x, y, z)) for x, z in path]
    for a, c in zip(pts, pts[1:]):
        n = max(1, round((c-a).length/every))
        for k in range(n+1): p = a.lerp(c, k/n); out.append(bar(p, p+Y*high, .020, mat, 5))
        for h in (.36, .70): out.append(bar(a+Y*h, c+Y*h, .011, mat, 4))
    out.append(sweep([p+Y*(high+.01) for p in pts], [(-.035, -.018), (.035, -.018), (.035, .018), (-.035, .018)], "quay_ship_teak")); return out

def plan(z0, z1, hw, r, y):
    """A house's outline, its corners round."""
    return [(x, y, (z0+z1)/2+z) for x, z in rounded(2*hw, z1-z0, r, 4)]

@prop
def quay_ship_house():
    """What stands on the ferry's deck: the saloon with its big windows, the deck over it, a wheelhouse raked forward."""
    y1, y2, y3 = 2.45, 5.10, 7.75; W = "quay_ship_white"; out = []
    out.append(loft([plan(-13.4, 8.6, 3.55, .5, y1-.3), plan(-13.4, 8.6, 3.55, .5, y2)], W, smooth=30.))
    for s in (-1, 1): out += windows(-9.6, 7.6, y1+.95, y1+2.05, 9, s*3.55)+[b((.05, 2.0, .95), (s*3.555, y1+1.02, -11.4), "quay_ship_blue", .01, Y), b((.03, .45, .40), (s*3.585, y1+1.55, -11.4), "quay_ship_glass", .01)]
    for k in range(5): out += [slab(rounded(1.02, 1.0, .14, 1), .05, "quay_ship_glass", bevel=0, segments=1, plane="xy").move(-2.4+1.2*k, y1+1.65, 8.61)]
    # The boat deck: it reaches over the side decks, on a coaming, planked.
    out += [loft([plan(-14.6, 9.6, 4.15, 1.0, y2), plan(-14.6, 9.6, 4.15, 1.0, y2+.16)], W, smooth=30.), loft([plan(-14.5, 9.5, 4.05, .95, y2+.16), plan(-14.5, 9.5, 4.05, .95, y2+.185)], "quay_ship_teak", smooth=30., grain=Z)]
    for s in (-1, 1):
        for z in (-13.8, -8., -2., 4., 8.8): out.append(cyl((s*3.95, y1, z), (s*3.95, y2, z), .045, W, sides=8))
    out.append(loft([plan(-2.8, 8.0, 2.85, .5, y2+.18), plan(-2.8, 7.7, 2.85, .5, y3)], W, smooth=30.))
    for s in (-1, 1): out += windows(-1.8, 6.6, y2+1.05, y2+2.05, 5, s*2.85)
    out += [slab(rounded(1.0, 1.0, .14, 1), .05, "quay_ship_glass", bevel=0, segments=1, plane="xy").move(-1.8+1.2*k, y2+1.55, 7.87) for k in range(4)]+[b((.95, 2.0, .05), (0, y2+1.2, -2.81), "quay_ship_blue", .01, Y)]
    out += [loft([plan(-3.4, 8.7, 3.15, .7, y3), plan(-3.4, 8.7, 3.15, .7, y3+.14)], W, smooth=30.)]
    # The wheelhouse, its glass leaning out over the bow so that no light is thrown back in it.
    a, c = y3+.14, y3+2.35
    def wheel(y, z1): return plan(3.1, z1, 2.05, .35, y)
    out += [loft([wheel(a, 7.1), wheel(a+.95, 7.2)], W, smooth=30.), loft([wheel(a+.95, 7.16), wheel(c-.25, 7.46)], "quay_ship_glass", smooth=30.), loft([wheel(c-.25, 7.5), wheel(c, 7.55)], W, smooth=30.), loft([plan(2.7, 8.05, 2.35, .5, c), plan(2.7, 8.05, 2.35, .5, c+.12)], W, smooth=30.)]
    for x in (-1.4, -.7, 0, .7, 1.4): out.append(strut((x, a+.93, 7.21), (x, c-.24, 7.52), .07, .06, W))
    for s in (-1, 1):
        for z in (3.3, 4.6, 5.9): out.append(b((.06, 1.05, .07), (s*2.06, a+1.45, z), W, .005, Y))
    return out, {"floor": False, "reach": 1.4, "around": hull(ship_row(), lambda t, a, d: (.4, a), W, 12)}

@prop
def quay_ship_fit():
    """What is fitted to her: rails, boats in their davits, a funnel, seats on the open deck, mast and lamps."""
    y2, y3 = 5.285, 7.89; out = []; W = "quay_ship_white"; D = "quay_ship_dark"
    # The deck's rail, open where the brow comes in from the pier: -x is that side.
    out += rail_([(-4.0, -10.2), (-4.0, -13.6), (-3.1, -14.45), (3.1, -14.45), (4.0, -13.6), (4.0, 8.6), (3.1, 9.45), (-3.1, 9.45), (-4.0, 8.6), (-4.0, -8.6)], y2)+rail_([(-3.0, 1.9), (-3.0, -3.25), (3.0, -3.25), (3.0, 1.9)], y3)
    for s in (-1, 1):
        # A boat each side, closed over, on its falls.
        c = Vector((s*3.35, y2+1.55, -5.6)); r = []
        for k in range(11):
            t = k/10; f = max(.06, math.sin(math.pi*min(.985, max(.015, t)))**.55); r.append([(c.x+.86*f*math.cos(q)*(1. if math.sin(q) < 0 else .92), c.y+(.78 if math.sin(q) < 0 else .62)*f*math.sin(q), c.z-2.35+4.7*t) for q in [TAU*n/14 for n in range(14)]])
        out += [loft(r, "quay_ship_orange", smooth=60.), sweep([(c.x+s*.87*max(.06, math.sin(math.pi*t)**.55), c.y, c.z-2.3+4.6*t) for t in [k/10 for k in range(1, 10)]], [(-.03, -.05), (.05, -.05), (.05, .05), (-.03, .05)], W)]
        for q in (-1, 0, 1): out.append(b((.02, .20, .42), (c.x+s*.78, c.y+.22, c.z+q*.8), "quay_ship_glass", .004, Z).turn(s*24, Z, (c.x+s*.78, c.y+.22, c.z+q*.8)))
        for z in (-1.75, 1.75): out += [sweep(bend([(s*2.30, y2, c.z+z), (s*2.30, y2+2.75, c.z+z), (s*3.35, y2+3.05, c.z+z)], .5, 5), [(-.07, -.09), (.07, -.09), (.07, .09), (-.07, .09)], W), bar((s*3.35, y2+3.0, c.z+z), (s*3.35, c.y+.45, c.z+z), .016, D, 4)]
        for k in range(3): out.append(cyl((s*2.55, y3+.42, -.9+1.0*k), (s*2.55, y3+.42, -.15+1.0*k), .27, W, sides=8))
    # Benches on the after deck, under an awning.
    for z in (-13., -11.6, -10.2, -8.8):
        for x in (-1.05, 1.05): out += [b((1.85, .05, .44), (x, y2+.44, z), "quay_ship_teak", .01, X), b((1.85, .46, .05), (x, y2+.74, z+.24), "quay_ship_teak", .01, X)]+[b((.05, .42, .42), (x+q*.8, y2+.21, z), W, .005) for q in (-1, 1)]
    for x in (-2.35, 2.35):
        for z in (-13.9, -10.9, -7.9): out.append(bar((x, y2, z), (x, y2+2.45, z), .028, W))
    out += skin([[(-2.45+4.9*i/6, y2+2.46+.22*(1-abs(-1+2*i/6)**2), z) for i in range(7)] for z in (-14.1, -12.4, -10.9, -9.4, -7.8)], "quay_ship_cloth", Z, both=.02)
    # The funnel, its band, a mast that carries radar, lamps and aerials.
    f = lambda y, k, z=0: [(x*.95*k, y, -1.1-z+q*1.35*k) for x, q in rounded(2., 2., .7, 4)]
    out += [loft([f(y3, 1.), f(y3+1.1, .96, .12)], W, smooth=40.), loft([f(y3+1.1, .965, .12), f(y3+2.0, .93, .22)], "quay_ship_blue", smooth=40.), loft([f(y3+2.0, .925, .22), f(y3+2.55, .90, .28)], W, smooth=40.), loft([f(y3+2.55, .84, .28), f(y3+2.75, .84, .30)], D, smooth=40.)]+[cyl((x, y3+2.7, -1.5), (x, y3+3.15, -1.6), .13, D, sides=8) for x in (-.3, .3)]
    m = 10.3; out += [bar((0, m, 5.0), (0, m+4.2, 4.6), .07, W, 8), bar((-1.1, m+2.3, 4.8), (1.1, m+2.3, 4.8), .03, W), b((1.7, .11, .16), (0, m+1.62, 5.2), W, .03, X), cyl((0, m+1.35, 5.2), (0, m+1.60, 5.2), .15, W, sides=9), bar((0, m+1.38, 4.85), (0, m+1.38, 5.25), .05, W)]
    for x, y in ((-1.1, m+2.36), (1.1, m+2.36), (0, m+4.2)): out.append(lathe([(0, 0), (.07, 0), (.07, .14), (0, .18)], "quay_ship_orange" if x < 0 else D, 10).move(x, y, 4.75))
    out += [bar((1.4, m, 4.2), (1.5, m+3.3, 4.0), .010, D, 4), bar((-1.4, m, 4.2), (-1.5, m+2.6, 4.0), .010, D, 4), lathe([(0, 0), (.30, 0), (.40, .25), (.40, .45), (.22, .72), (0, .80)], W, 16).move(-1.3, m, 5.9)]
    return out, {"floor": False, "reach": .8}

@prop
def quay_brow():
    """The gangway from the pier to the ferry, 3 m, sloping down .30 m toward +z: a ribbed tread between rails, a chain over it."""
    y = lambda z: -.30*max(0, z)/3.; out = [skin([[(-.55, y(z)+.02, z), (.55, y(z)+.02, z)] for z in (-.25, 0, 3.)], "court_grating", Z)]
    for s in (-1, 1):
        out += [strut((s*.58, -.06, 0), (s*.58, -.36, 3.), .06, .18, "court_steel"), tube(bend([(s*.58, .0, .05), (s*.58, 1.02, .05), (s*.58, .72, 2.95), (s*.58, -.30, 2.95)], .12, 3), .022, "court_steel"), bar((s*.58, .55, .05), (s*.58, .25, 2.95), .012, "court_steel")]+[bar((s*.58, y(z), z), (s*.58, y(z)+1.02, z), .014, "court_steel") for z in (.9, 1.7, 2.5)]
    for k in range(7): out.append(b((1.08, .012, .03), (0, y(.3+.4*k)+.028, .3+.4*k), "court_steel", 0, X))
    return out+[b((.06, .06, .06), (.58, 1.06, .05), "trim", .01), sweep([(-.58+1.16*k/8, .80-.12*math.sin(math.pi*k/8), .05) for k in range(9)], hexed(.010, 4), "trim")], {"floor": False}

@prop
def quay_lamp_house():
    """The light at the end of the mole, 11 m: a rendered tower with one broad band, a door, a gallery, the lantern under its
    copper."""
    out = [lathe([(0, 0), (2.75, 0), (2.75, .55), (2.68, .62), (2.30, .62)], "court_wall", 26)]
    r = lambda y: 1.95-.55*(y/8.2)**.8
    for a, c, mat in ((.55, 3.4, "quay_render"), (3.4, 5.6, "quay_band"), (5.6, 8.2, "quay_render")): out.append(lathe([(r(a+(c-a)*k/4), a+(c-a)*k/4) for k in range(5)], mat, 26))
    out += [lathe([(r(.62)+.10, .55), (r(.62)+.10, .85), (r(.9), .92)], "court_wall", 26), lathe([(1.40, 7.95), (1.62, 8.12), (2.02, 8.22), (2.02, 8.40), (0, 8.40)], "court_wall", 26)]
    # The door and two small windows on the stair, each in stone.
    out += [b((1.16, 2.30, .30), (0, 1.75, 1.83), "court_kerb", .03), b((.86, 2.02, .06), (0, 1.63, 1.985), "quay_band", .008, Y), b((.05, .14, .06), (.32, 1.62, 2.03), "brass", .01)]+[b((.86, .012, .008), (0, .9+.42*k, 2.02), "court_gasket", 0) for k in range(4)]
    for k in range(3): out.append(b((1.7-.1*k, .19, .42), (0, .095+.19*k, 3.10-.40*k), "court_kerb", .012, X))
    for y, a in ((4.4, 0), (6.6, 0), (4.0, 180), (6.2, 90)): z = r(y)-.06; out += [p.turn(a) for p in (b((.62, .92, .16), (0, y, z), "court_kerb", .02), b((.40, .70, .05), (0, y, z+.085), "quay_black", .004), b((.03, .70, .02), (0, y, z+.115), "pine_white", 0), b((.40, .03, .02), (0, y, z+.115), "pine_white", 0))]
    for k in range(18): a = TAU*k/18; out.append(bar((1.92*math.cos(a), 8.40, 1.92*math.sin(a)), (1.92*math.cos(a), 9.40, 1.92*math.sin(a)), .018, "court_frame", 4))
    for y in (8.75, 9.08, 9.42): out.append(tube([(1.92*math.cos(TAU*k/24), y, 1.92*math.sin(TAU*k/24)) for k in range(24)], .016 if y < 9.4 else .026, "court_frame", 4, True))
    out += [lathe([(1.12, 8.40), (1.12, 8.95), (1.16, 9.0), (1.0, 9.0)], "quay_render", 24), lathe([(1.02, 9.0), (1.02, 10.30)], "quay_lens", 12, None), lathe([(0, 9.05), (.34, 9.05), (.42, 9.3), (.46, 9.65), (.42, 10.0), (.34, 10.25), (0, 10.25)], "quay_beam", 16)]
    for k in range(12): a = TAU*k/12; out.append(bar((1.04*math.cos(a), 9.0, 1.04*math.sin(a)), (1.04*math.cos(a), 10.30, 1.04*math.sin(a)), .024, "court_frame", 4))
    out += [lathe([(1.20, 10.28), (1.24, 10.32), (1.22, 10.42), (1.02, 10.72), (.62, 11.02), (.22, 11.18), (.16, 11.32), (.20, 11.44), (.10, 11.56), (0, 11.58)], "green_patina", 24), bar((0, 11.5, 0), (0, 12.6, 0), .022, "court_frame"), slab([(-.45, -.03), (.30, -.03), (.30, -.09), (.52, 0), (.30, .09), (.30, .03), (-.28, .03), (-.45, .16)], .012, "court_frame", bevel=0, plane="xy").move(0, 12.25, 0)]
    return out, {"reach": 1.}

@prop
def quay_pots():
    """Lobster pots stacked to dry, their nets over bent hoops, floats and a coil of rope."""
    out = []; r = random.Random(4)
    for x, y, z, a in ((-.45, 0, 0, 3), (.35, 0, .05, -6), (-.05, .40, .02, 8), (1.15, 0, -.1, 14)):
        part = [b((.72, .035, .45), (0, .02, 0), "quay_plank", .004, X)]
        for q in (-.33, 0, .33): part.append(tube([(q, .03, -.21), (q, .24, -.20), (q, .37, -.09), (q, .37, .09), (q, .24, .20), (q, .03, .21)], .012, "quay_plank", 5))
        for h, w in ((.10, .208), (.18, .206), (.27, .175), (.34, .115), (.375, .04)): part += [bar((-.34, h, s*w), (.34, h, s*w), .005, "quay_rope", 3) for s in (-1, 1)]
        for k in range(5): q = -.30+.15*k; part.append(tube([(q, .04, -.21), (q, .24, -.198), (q, .37, -.085), (q, .37, .085), (q, .24, .198), (q, .04, .21)], .0035, "quay_net", 3))
        part.append(skin([[(q, h, w) for q in (-.33, .33)] for h, w in ((.04, -.205), (.24, -.193), (.365, -.08), (.365, .08), (.24, .193), (.04, .205))], "quay_mesh", X))
        out += [p.turn(a).move(x, y, z) for p in part]
    out += [lathe([(0, 0), (.10, .03), (.13, .14), (.08, .27), (.03, .30), (0, .30)], "quay_floats", 12).turn(70, X).move(x, .13, z) for x, z in ((-.9, .32), (-.72, .46), (-1.02, .10))]
    out.append(tube([((.22+.03*math.sin(a*.37))*math.cos(a), .03+.0042*a, (.22+.03*math.sin(a*.37))*math.sin(a)) for a in [k*.70 for k in range(52)]], .013, "quay_rope", 4).move(1.0, 0, .62))
    return out, {"reach": .3}

# ---- the beach

@prop
def quay_hut():
    """A beach hut, 2 m by 2.2 under a steep little roof: painted boards, double doors on strap hinges, a step, a number."""
    W, D, H, P = 2.0, 2.2, 2.05, .85; out = [b((W, .10, D), (0, .16, 0), "quay_plank", .006)]+[b((.12, .16, .12), (sx*.85, .06, sz*.95), "quay_plank", .004) for sx in (-1, 1) for sz in (-1, 1)]
    def wall(w, high, z, turn, gable):
        n = round(w/.11); q = w/n; ps = []
        for k in range(n):
            x = -w/2+q*(k+.5); h = high+(P*(1-abs(x)/(W/2)) if gable else 0)-.02; ps.append(b((q-.004, h-.21, .022), (x, .21+(h-.21)/2, z), "quay_hut", 0, Y).turn(turn))
        return ps
    out += wall(W, H, D/2, 0, True)+wall(W, H, D/2, 180, True)+wall(D, H, W/2, 90, False)+wall(D, H, W/2, -90, False)
    for sx in (-1, 1):
        for sz in (-1, 1): out.append(b((.07, H-.18, .07), (sx*W/2, .21+(H-.18)/2, sz*D/2), "pine_white", .005, Y))
        a, c = Vector((sx*(W/2+.20), H-.17, 0)), Vector((0, H+P+.03, 0)); n = 9
        out += [strut(a+Vector((0, .02, z)), c+Vector((0, .02, z)), .11, .035, "pine_white") for z in (D/2+.16, -D/2-.16)]
        for k in range(n): p0 = a.lerp(c, k/n); p1 = a.lerp(c, (k+1.25)/n) if k < n-1 else c; out.append(skin([[(p0.x, p0.y+.055, z), (p1.x, p1.y+.035, z)] for z in (-D/2-.20, D/2+.20)], "quay_felt", Z)); out.append(b((.012, .02, D+.40), (p0.x, p0.y+.045, 0), "quay_felt", 0, Z))
        out.append(skin([[(a.x, a.y+.005, z), (c.x, c.y+.005, z)] for z in (-D/2-.20, D/2+.20)], "quay_plank", Z))
        # Doors.
        out += [b((.60, 1.74, .030), (sx*.305, 1.10, D/2+.028), "pine_white", .004, Y)]+[b((.54, .055, .012), (sx*.32, y, D/2+.048), "quay_hut", .002, X) for y in (.42, 1.10, 1.78)]+[bar((sx*.607, y-.05, D/2+.045), (sx*.607, y+.05, D/2+.045), .012, "court_steel") for y in (.45, 1.75)]
    out += [b((1.40, .07, .05), (0, 2.02, D/2+.025), "pine_white", .004, X), b((.014, .12, .03), (.035, 1.12, D/2+.055), "brass", .003), b((1.3, .05, .42), (0, .20, D/2+.24), "quay_plank", .006, X), b((1.2, .05, .30), (0, .06, D/2+.56), "quay_plank", .006, X), lathe([(0, 0), (.13, 0), (.13, .014), (0, .02)], "quay_hut", 18).turn(90, X).move(0, 2.38, D/2+.012)]
    return out, {"reach": .5}

@prop
def quay_deckchair():
    """A deckchair: two crossed frames of beech and a sling of striped canvas."""
    out = []
    for s in (-1, 1): out += [strut((s*.27, 0, .46), (s*.27, .92, -.42), .024, .045, "quay_plank"), strut((s*.235, 0, -.44), (s*.235, .46, .40), .024, .045, "quay_plank"), strut((s*.295, .02, -.72), (s*.295, .60, -.13), .020, .035, "quay_plank")]
    out += [bar((-.29, y, z), (.29, y, z), .014, "quay_plank") for y, z in ((.90, -.40), (.45, .385), (.06, -.38), (.05, .41), (.04, -.70))]
    pts = [(.915, -.415), (.62, -.30), (.38, -.14), (.27, .02), (.29, .18), (.38, .31), (.465, .39)]
    sl = skin([[(x*.215, y, z) for x in (-1, -.5, 0, .5, 1)] for y, z in pts], "quay_awning", X, 60.); sl.turn(0); sl.grain = Vector((0, 1, -1)); sl.shift = (0., .06)
    return out+[sl], {"reach": .3}

@prop
def quay_lounger():
    """A slatted lounger, 2 m, its back up two notches, a cushion rolled at its foot."""
    out = []
    for s in (-1, 1): out += [b((.045, .07, 1.92), (s*.30, .30, 0), "quay_plank", .006, Z)]+[b((.05, .27, .05), (s*.30, .135, z), "quay_plank", .005, Y) for z in (-.82, .82)]
    for k in range(11): out.append(b((.56, .022, .075), (0, .345, .88-.095*k), "quay_plank", .004, X))
    for k in range(8): out.append(b((.56, .022, .075), (0, .345, -.20-.095*k), "quay_plank", .004, X).turn(32, X, (0, .345, -.16)))
    out += [strut((0, .30, -.62), (0, .60, -.62), .30, .03, "quay_plank")]
    c = [cushion((.54, .06, 1.02), (0, .392, .36), "quay_canvas", puff=.012, round_=.028, cuts=4), cushion((.54, .06, .76), (0, .392, -.56), "quay_canvas", puff=.012, round_=.028, cuts=4).turn(32, X, (0, .345, -.16))]
    return out+c, {"reach": .3}

@prop
def quay_guard():
    """A lifeguard's chair: a tall white frame with rungs, a boarded seat under a little roof, a float hung ready."""
    out = []; W = "pine_white"
    for s in (-1, 1): out += [strut((s*.72, -.3, .75), (s*.44, 2.25, .32), .08, .08, W), strut((s*.72, -.3, -.80), (s*.44, 3.35, -.36), .08, .08, W), b((.06, .09, .95), (s*.50, 1.72, -.03), W, .006, Z), strut((s*.67, .28, -.70), (s*.50, 1.66, .38), .05, .07, W), b((.06, .05, .72), (s*.45, 2.12, 0), "court_oak", .008, Z)]
    for k in range(6): y = .22+.27*k; f = (y+.3)/2.55; out.append(b((1.44-.56*f, .045, .07), (0, y, .75-.43*f+.02), W, .006, X))
    for k in range(6): out.append(b((.92, .025, .105), (0, 1.78, .30-.115*k), W, .004, X))
    for y in (2.05, 2.22, 2.39): out.append(b((.88, .12, .022), (0, y, -.30-.05*(y-2)), W, .004, X))
    out += [b((1.36, .035, 1.10), (0, 3.36, -.12), "quay_band", .008, X).turn(6, X, (0, 3.36, -.12)), strut((-.44, 2.25, .32), (-.44, 3.28, .30), .05, .05, W), strut((.44, 2.25, .32), (.44, 3.28, .30), .05, .05, W)]
    out += [sweep([(.60, 1.20+.27*math.sin(TAU*k/20), .10+.27*math.cos(TAU*k/20)) for k in range(20)], hexed(.055, 8), "quay_bright", closed=True), b((.05, .34, .50), (-.62, 1.15, .1), "quay_bright", .02)]
    return out, {"reach": .5}

@prop
def quay_volley():
    """A beach volleyball net between two padded posts, 9 m: its tapes, its cord, guys to pegs in the sand."""
    out = []
    for s in (-1, 1): out += [cyl((s*4.75, -.4, 0), (s*4.75, 2.55, 0), .045, "court_steel", sides=12), cyl((s*4.75, .02, 0), (s*4.75, 1.85, 0), .115, "quay_paint", sides=14, bevel=.02), bar((s*4.75, 2.45, 0), (s*6.3, -.05, 0), .006, "quay_rope", 3)]
    sag = lambda x: -.05*(1-(x/4.75)**2)
    for y, w in ((2.43, .07), (1.43, .05)): out.append(skin([[(x, y+sag(x)-w/2, 0) for x in [-4.7+9.4*k/12 for k in range(13)]], [(x, y+sag(x)+w/2, 0) for x in [-4.7+9.4*k/12 for k in range(13)]]], "quay_linen", X, both=.004))
    out = [q for p in out for q in (p if isinstance(p, list) else [p])]
    out.append(skin([[(x, y+sag(x), 0) for x in [-4.7+9.4*k/12 for k in range(13)]] for y in (1.45, 1.93, 2.41)], "quay_mesh", X))
    return out, {"reach": .3}

@prop
def quay_shower():
    """Two showers off one oak post over a grating, a foot tap, hooks."""
    out = [b((.16, 2.35, .16), (0, 1.175, 0), "court_oak", .012, Y), b((1.9, .05, 1.3), (0, .0, 0), "court_grating", .004, X), b((.20, .10, .20), (0, 2.38, 0), "court_steel", .012)]
    for s in (-1, 1): out += [tube(bend([(s*.095, .9, 0), (s*.095, 2.20, 0), (s*.52, 2.20, 0), (s*.52, 2.10, 0)], .07, 4), .014, "court_steel"), lathe([(0, .04), (.03, .04), (.075, .0), (0, 0)], "court_steel", 14).move(s*.52, 2.06, 0), cyl((s*.08, 1.05, 0), (s*.135, 1.05, 0), .035, "court_steel", sides=12), tube([(s*.05, 1.6, .08), (s*.05, 1.58, .13), (s*.05, 1.62, .15)], .006, "court_steel")]
    return out+[tube(bend([(0, .30, .08), (0, .30, .20), (0, .22, .20)], .04, 3), .013, "court_steel")], {"reach": .3}

def board_(L, W, at, turn, mat, thick=.06, nose=.55):
    """A surfboard standing on its tail."""
    rows = []
    for k in range(13):
        t = k/12; w = W/2*max(.02, math.sin(math.pi*min(1, t**.8*.93+.05))**nose); y = L*t; z = .16*max(0, t-.6)**2*4
        rows.append([(w*math.cos(a), y, z+thick/2*math.sin(a)*(1-.6*abs(2*t-1)**3)) for a in [TAU*q/10 for q in range(10)]])
    return loft(rows, mat, smooth=70.).turn(turn).move(*at)

@prop
def quay_boards():
    """A timber rack with surfboards for hire standing in it."""
    out = [b((3.2, .08, .08), (0, .62, -.16), "quay_plank", .008, X), b((3.2, .08, .08), (0, 1.35, -.22), "quay_plank", .008, X), b((3.2, .06, .50), (0, .06, .08), "quay_plank", .008, X)]
    for x in (-1.55, 1.55): out += [b((.09, 1.6, .09), (x, .80, -.22), "quay_plank", .008, Y), strut((x, .03, .30), (x, 1.0, -.20), .07, .07, "quay_plank")]
    for k in range(7):
        for y in (.62, 1.35): out.append(bar((-1.33+.445*k, y, -.12), (-1.33+.445*k, y+.02, .10), .020, "quay_plank"))
    r = random.Random(12)
    for k, L in enumerate((2.5, 2.05, 2.75, 1.95, 2.4, 2.1)): p = board_(L, r.uniform(.50, .56), (-1.11+.445*k, .10, .03), 74+r.uniform(-6, 6), "quay_glaze").turn(-5, X, (0, .1, 0)); p.piece = r.random(); out.append(p)
    return out, {"reach": .4}

@prop
def quay_kayak():
    """A kayak lying on two trestles, 4.3 m along x, its paddle beside it."""
    rows = []
    for k in range(19):
        t = k/18; f = max(.03, math.sin(math.pi*t)**.62); x = -2.15+4.3*t; lift = .20*abs(2*t-1)**3
        rows.append([(x, .62+lift+.17*f*math.sin(a)*(1. if math.sin(a) > 0 else .9), .31*f*math.cos(a)) for a in [TAU*q/12 for q in range(12)]])
    out = [loft(rows, "quay_paint", smooth=70.), sweep([(.42*math.cos(TAU*k/18)-.12, .815, .20*math.sin(TAU*k/18)) for k in range(18)], hexed(.016, 5), "ctrl_black", closed=True), lathe([(.42, .0), (.42, .085), (.405, .085), (.405, .068), (0, .068)], "ctrl_black", 18)]
    shape(out[2], lambda v: (v.x-.12, .73+v.y, v.z*.476))
    for x in (-1.2, 1.15): out += [strut((x, 0, s*.36), (x, .46, s*.10), .05, .06, "quay_plank") for s in (-1, 1)]+[b((.09, .06, .62), (x, .455, 0), "quay_plank", .008, Z)]
    out += [bar((-1.0, .02, .47), (1.0, .05, .47), .015, "ctrl_black")]+[b((.46, .012, .17), (s*1.2, .035, .47), "quay_bright", .004, X) for s in (-1, 1)]
    return out, {"reach": .4}

@prop
def quay_windbreak():
    """A windbreak, five poles and 3.6 m of canvas in a shallow curve."""
    at = lambda t: (-1.8+3.6*t, .42*(1-(2*t-1)**2)); out = [bar((at(k/4)[0], -.25, -at(k/4)[1]), (at(k/4)[0], 1.32, -at(k/4)[1]), .018, "quay_plank") for k in range(5)]
    p = skin([[(at(k/16)[0], y-.02*math.sin(math.pi*4*k/16)**2*(y > .5), -at(k/16)[1]) for k in range(17)] for y in (.05, .45, .85, 1.22)], "quay_awning", Y, 70.); p.shift = (0., 0.); return out+[p], {"reach": .3}

@prop
def quay_towel():
    """A towel spread on the sand, somebody's bag and hat on its corner."""
    r = random.Random(3); out = [skin([[(-.45+.9*i/6, .015+.012*math.sin(i*1.3+j*.9), -.85+1.7*j/9) for i in range(7)] for j in range(10)], "quay_awning", Z, 70.)]
    if sum(f.normal.y for f in out[0].bm.faces) < 0: bmesh.ops.reverse_faces(out[0].bm, faces=out[0].bm.faces)
    out[0].shift = (0., 0.)
    return out+[cushion((.42, .30, .20), (.28, .16, -.68), "quay_canvas", puff=.05, round_=.07), lathe([(0, .15), (.09, .14), (.10, .03), (.20, .015), (.21, .02), (.10, .045), (.105, .15), (0, .165)], "quay_wicker", 20).move(-.12, .015, -.62)], {"reach": .3}

# ---- play

@prop
def quay_rocket():
    """A climbing rocket, 6.2 m: three decks of a round timber hull inside, a slide down its side, a net up the other, fins to sit
    under."""
    R = 1.15; out = []; n = 16
    r = lambda y: R*(1. if y < 3.6 else max(.02, 1-((y-3.6)/2.5)**1.9))
    for k in range(n):
        a = TAU*(k+.5)/n; gap = k in (3, 4) or k in (11, 12)
        for lo, hi in (((.0, .35), (2.62, 3.6)) if gap else ((.0, 3.6),)):
            out.append(b((TAU*R/n-.015, hi-lo, .05), (0, (lo+hi)/2, R), "quay_play", .006, Y).turn(math.degrees(a)))
        rows = [[(r(y)*math.sin(q), y, r(y)*math.cos(q)) for q in (a-math.pi/n*.96, a+math.pi/n*.96)] for y in (3.6, 4.1, 4.6, 5.1, 5.55, 5.85, 6.05)]
        p = skin(rows, "quay_play_nose", Y); p.piece = .5; bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces); p.bm.normal_update()
        f = max(p.bm.faces, key=lambda f: f.calc_area()); c = f.calc_center_median()
        if f.normal.x*c.x+f.normal.z*c.z < 0: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
        out.append(p)
    for y in (.36, 3.58): out.append(sweep([(R*1.02*math.cos(TAU*k/32), y, R*1.02*math.sin(TAU*k/32)) for k in range(32)], [(-.03, -.05), (.04, -.05), (.04, .05), (-.03, .05)], "court_steel", closed=True))
    for y in (.30, 1.45, 2.60): out.append(lathe([(0, y-.05), (R-.05, y-.05), (R-.05, y), (0, y)], "quay_plank", 20))
    for k in range(4):
        q = 45+90*k; out.append(slab([(0, 0), (1.05, 0), (1.05, .45), (.62, 1.25), (0, 1.95)], .07, "quay_play_fin", bevel=.015, plane="xy").move(R-.02, 0, 0).turn(q))
    out.append(lathe([(0, 6.0), (.05, 6.02), (.05, 6.35), (0, 6.40)], "court_steel", 10))
    # The slide out of the second deck toward +x, on its leg.
    path = [(R-.05, 1.50, 0), (1.5, 1.46, 0), (2.5, .92, 0), (3.5, .42, 0), (4.0, .30, 0), (4.4, .28, 0)]
    out += [sweep(path, [(-.26, .20), (-.22, 0), (.22, 0), (.26, .20), (.235, .20), (.20, .025), (-.20, .025), (-.235, .20)], "court_steel"), bar((2.6, 0, -.26), (2.6, .95, -.26), .025, "court_steel"), bar((2.6, 0, .26), (2.6, .95, .26), .025, "court_steel"), bar((4.2, 0, 0), (4.2, .28, 0), .03, "court_steel")]
    # A net to climb on the far side, and a wheel of a porthole.
    for k in range(7): z = -.60+.20*k; out.append(tube([(-R-.95, 0, z*1.1), (-R, 1.52, z*.8)], .012, "quay_rope", 5))
    for k in range(7): t = (k+.5)/7; out.append(tube([(-R-.95*(1-t), 1.52*t, -.66+.18*t), (-R-.95*(1-t), 1.52*t, .66-.18*t)], .012, "quay_rope", 5))
    for q in (0, 90, 180): out += [ring_((0, 0, 0), .27, .06, "court_steel", .06, 20).turn(90, X).move(0, 3.05, R+.02).turn(q), lathe([(0, 0), (.22, 0)], "court_dim", 16).turn(90, X).move(0, 3.05, R+.035).turn(q)]
    return out, {"reach": .7}

@prop
def quay_swing():
    """A frame of larch with two swings on chains, one a cradle for the small."""
    out = [cyl((-2.2, 2.42, 0), (2.2, 2.42, 0), .075, "quay_plank", sides=12, grain=X)]
    for s in (-1, 1):
        out += [cyl((s*2.0, 2.44, 0), (s*2.3, -.1, k*.95), .065, "quay_plank", sides=10, grain=Y) for k in (-1, 1)]+[b((.05, .16, .16), (s*2.0, 2.42, 0), "court_steel", .01), bar((s*2.18, .92, -.58), (s*2.18, .92, .58), .035, "quay_plank", 8)]
    for x in (-.85, .85):
        for s in (-1, 1): out += [bar((x+s*.24, 2.36, 0), (x+s*.21, .52, .04), .007, "court_steel", 4), b((.05, .07, .05), (x+s*.24, 2.36, 0), "court_steel", .004)]
    out.append(sweep([(-.85+.23*q, .50-.05*(1-q*q), .04) for q in (-1, -.5, 0, .5, 1)], [(-.10, -.012), (.10, -.012), (.10, .012), (-.10, .012)], "court_rubber"))
    out.append(loft([[(.85+w*math.cos(TAU*k/12), y, .04+w*.8*math.sin(TAU*k/12)) for k in range(12)] for y, w in ((.40, .10), (.44, .17), (.62, .21), (.63, .185), (.48, .15), (.45, .05))], "court_rubber"))
    return out, {"reach": .4}

@prop
def quay_rocker():
    """A gull on a spring, to rock on."""
    out = [lathe([(0, 0), (.20, 0), (.20, .02), (0, .03)], "court_steel", 16), tube([(.085*math.cos(a), .03+.0125*a, .085*math.sin(a)) for a in [k*.55 for k in range(58)]], .014, "quay_play_fin", 5)]
    body = [(-.62, .62), (-.45, .50), (-.15, .42), (.20, .42), (.42, .55), (.50, .74), (.62, .80), (.80, .77), (.70, .87), (.56, .96), (.40, .94), (.28, .80), (.05, .68), (-.25, .66)]
    out += [slab(body, .045, "pine_white", bevel=.010, plane="xy").move(z=s*.10) for s in (-1, 1)]+[b((.34, .04, .26), (-.02, .64, 0), "quay_play_fin", .012), slab([(-.35, .58), (.12, .56), (.02, .70), (-.30, .68)], .02, "quay_grey", bevel=.004, plane="xy").move(z=.135), slab([(-.35, .58), (.12, .56), (.02, .70), (-.30, .68)], .02, "quay_grey", bevel=.004, plane="xy").move(z=-.135), slab([(.64, .80), (.80, .772), (.68, .855)], .055, "trim", bevel=.004, plane="xy"), bar((.30, .80, -.24), (.30, .80, .24), .016, "court_steel", 8), bar((.02, .40, -.24), (.02, .40, .24), .018, "court_steel", 8), b((.10, .10, .22), (.02, .42, 0), "court_steel", .01)]
    return out, {"reach": .3}

# ---- the market

def drum(profile, at, mat, sides=14):
    return lathe(profile, mat, sides).move(*at)

@prop
def quay_stall():
    """A market stall, 5.2 m of counter at z = 0 and 2.9 m deep: oak posts, a boarded front, shelves behind, and striped canvas
    that comes forward over whoever is choosing."""
    out = []; W = 2.6; o = "quay_plank"
    for x in (-W, 0, W): out += [b((.09, 2.36, .09), (x, 1.18, -.06), o, .008, Y), b((.09, 3.02, .09), (x, 1.51, -2.85), o, .008, Y), strut((x, 2.95, -2.85), (x, 2.33, .62), .07, .09, o), strut((x, 1.95, -.06), (x, 2.36, -.52), .06, .06, o)]
    out += [b((2*W+.09, .11, .06), (0, 2.38, -.06), o, .006, X), b((2*W+.09, .11, .06), (0, 2.96, -2.85), o, .006, X), b((2*W+.3, .07, .05), (0, 2.31, .64), o, .006, X)]
    # The counter: boards upright, a top with a lip, a shelf inside.
    n = 38
    for k in range(n): out.append(b((2*W/n-.004, .70, .020), (-W+2*W/n*(k+.5), .42, -.02), "quay_stand", 0, Y))
    out += [b((2*W+.06, .10, .05), (0, .05, -.03), "court_frame", .004, X), refine(b((2*W+.10, .045, .92), (0, .80, -.40), "court_oak", .008, X), .9), b((2*W, .03, .70), (0, .36, -.44), o, .004, X)]+[b((.04, .75, .80), (x, .40, -.42), o, .004, Y) for x in (-W+.05, 0, W-.05)]
    for y in (.45, .95, 1.45, 1.95): out += [b((2*W-.06, .030, .36), (0, y, -2.66), o, .004, X)]
    for x in (-W+.06, -.87, .87, W-.06): out.append(b((.030, 2.0, .36), (x, 1.0, -2.66), o, .004, Y))
    for k in range(20): out.append(b((2*W/20-.004, 2.06, .014), (-W+2*W/20*(k+.5), 1.05, -2.86), "quay_stand", 0, Y))
    # The canvas, laced over three rails, and its scalloped edge.
    a, c = (3.03, -3.05), (2.36, .72); m = 14; rows = []
    for j in range(7):
        t = j/6; rows.append([(-W-.12+(2*W+.24)*i/m, a[0]+(c[0]-a[0])*t+.02-.035*math.sin(math.pi*t)*(math.sin(math.pi*2*i/m)**2), a[1]+(c[1]-a[1])*t) for i in range(m+1)])
    sheet_ = skin(rows, "quay_awning", Z); edge = skin([[(-W-.12+(2*W+.24)*i/36, y if not (d and i % 2) else y-.05, c[1]+.004) for i in range(37)] for d, y in ((0, c[0]+.02), (1, c[0]-.17))], "quay_awning", Y)
    sheet_.shift = edge.shift = (0., 0.); return out+[sheet_, edge], {"reach": .7}

def crate_(w=.56, h=.17, d=.38):
    out = [b((w-.02, .010, d-.02), (0, .012, 0), "quay_pale", 0, X)]
    for s in (-1, 1): out += [b((w, .060, .010), (0, .040+.075*k, s*d/2), "quay_pale", 0, X) for k in range(2)]+[b((.010, .060, d), (s*w/2, .040+.075*k, 0), "quay_pale", 0, Z) for k in range(2)]
    return out+[b((.025, h, .025), (sx*(w/2-.018), h/2, sz*(d/2-.018)), "quay_pale", 0, Y) for sx in (-1, 1) for sz in (-1, 1)]

def tilted(parts, a=14):
    return [p.turn(a, X, (0, 0, .19)).move(y=.03) for p in parts]

@prop
def quay_fruit():
    """A crate of round fruit, heaped and tipped toward the aisle."""
    r = random.Random(2); out = crate_()+[b((.52, .06, .34), (0, .10, 0), "quay_fruit", 0)]
    for i in range(7):
        for j in range(5): x, z = -.235+.078*i+(.02 if j % 2 else -.02), -.14+.071*j; out.append(dome(.038*r.uniform(.94, 1.06), (x+r.uniform(-.004, .004), .125+.035*(1-(x/.27)**2)*(1-(z/.18)**2)+r.uniform(0, .010), z), "quay_fruit", 8, 3))
    return tilted(out), {"reach": .12}

@prop
def quay_roots():
    """A crate of long things laid side by side: carrots, cucumbers, aubergines, by the crate."""
    r = random.Random(5); out = crate_()+[b((.52, .07, .34), (0, .09, 0), "quay_roots", 0)]
    for k in range(13): x = -.235+.039*k; out.append(cyl((x+r.uniform(-.01, .01), .145+r.uniform(0, .025), -.15), (x+r.uniform(-.01, .01), .145+r.uniform(0, .025), .14), .023, "quay_roots", end=.011, sides=7, bevel=.008, grain=Z))
    for k in range(5): out.append(blades(6, .10, .07, .012, k, "quay_leafy", .03).turn(-70, X).move(-.2+.1*k, .15, -.15))
    return tilted(out), {"reach": .12}

@prop
def quay_greens():
    """A crate of lettuces and cabbages, wet."""
    out = crate_()
    for k, (x, z) in enumerate(((-.18, -.08), (0, -.09), (.18, -.07), (-.17, .09), (.01, .08), (.18, .09))): out += [leafy(34, .085, (.075, .085, .075), 60+k, "quay_leafy").move(x, .10, z), dome(.062, (x, .11, z), "quay_leafy", 8, 3, 1.1)]
    return tilted(out), {"reach": .12}

def loaf(at, l, w, turn, h=.8):
    rows = [[(l/2*(2*k/8-1), w*h*(.12+.88*max(0, math.sin(a)))*f if math.sin(a) > 0 else -.004, w/2*math.cos(a)*f) for a in [TAU*q/8 for q in range(8)]] for k in range(9) for f in [max(.12, (1-abs(2*k/8-1)**2.6)**.5)]]
    p = loft(rows, "quay_crust", smooth=80.); cuts = [b((.012, .008, w*.75), (l*(-.28+.19*k), w*h*.97*(1-abs(-.56+.38*k)**2.6)**.5, 0), "quay_flour", 0).turn(28, Y, (l*(-.28+.19*k), 0, 0)) for k in range(4)]
    return [q.turn(turn).move(*at) for q in [p]+cuts]

@prop
def quay_loaves():
    """A board of the morning's bread, 1.1 m: tins, rounds, rolls in a basket, long loaves on end."""
    r = random.Random(8); out = [b((1.1, .02, .62), (0, .01, 0), "quay_plank", .004, X)]
    for k in range(4): out += loaf((-.40+.02*k, .02, -.20+.135*k), .26, .12, r.uniform(-6, 6))
    for k in range(3): out += loaf((-.10, .02, -.18+.19*k), .20, .17, r.uniform(0, 90), .62)
    for k in range(2): out += loaf((-.10+.02, .125, -.09+.19*k), .20, .16, r.uniform(0, 90), .62)
    out += [lathe([(.13, .02), (.155, .16), (.165, .165), (.145, .15), (.12, .04), (0, .04)], "quay_wicker", 18).move(.22, 0, .12)]+[dome(.045, (.22+.07*math.cos(a), .115+.02*(k % 2), .12+.07*math.sin(a)), "quay_crust", 8, 3, .8) for k, a in enumerate([TAU*q/6 for q in range(6)])]+[dome(.048, (.22, .155, .12), "quay_crust", 8, 3, .8)]
    out += [lathe([(.10, .02), (.115, .34), (.125, .345), (.105, .33), (.09, .03), (0, .03)], "quay_wicker", 16).move(.42, 0, -.16)]
    for k in range(7): a = TAU*k/7; out.append(cyl((.42+.03*math.cos(a), .04, -.16+.03*math.sin(a)), (.42+.075*math.cos(a), .62+.03*(k % 3), -.16+.075*math.sin(a)), .028, "quay_crust", end=.017, sides=8, bevel=.015))
    return out, {"reach": .15}

@prop
def quay_icebed():
    """Fish on crushed ice in a steel tray, 1.5 m, lemons and weed between them."""
    r = random.Random(9); out = [b((1.5, .06, .74), (0, .03, 0), "court_steel", .010, X)]
    bm = bmesh.new(); n, m = 13, 7; g = [[bm.verts.new((-.72+1.44*i/n, .055+.035*(1-abs(2*i/n-1)**4)*(1-abs(2*j/m-1)**4)+r.uniform(-.007, .011), -.34+.68*j/m)) for i in range(n+1)] for j in range(m+1)]
    for j in range(m):
        for i in range(n): bm.faces.new((g[j][i], g[j+1][i], g[j+1][i+1], g[j][i+1]))
    out.append(Part(bm, "quay_ice", X, 12.))
    def fish(at, L, turn, mat):
        rows = []
        for k in range(7):
            t = k/6; w = .17*L*math.sin(math.pi*min(1, t*.86+.06))**.8; rows.append([(L*(t-.5), .30*w*math.sin(a), .5*w*math.cos(a)) for a in [TAU*q/6 for q in range(6)]])
        ps = [loft(rows, mat, smooth=80.), slab([(L*.46, 0), (L*.62, -.075*L), (L*.585, 0), (L*.62, .075*L)], .004, mat, bevel=0), slab([(-.05*L, .08*L), (.12*L, .075*L), (.05*L, .125*L)], .003, mat, bevel=0), dome(.010*L*2, (-L*.40, .028*L, .015*L), "ctrl_black", 6, 2)]
        return [p.turn(turn).move(*at) for p in ps]
    for k in range(6): out += fish((-.52+.05*k, .115+.004*k, -.22+.085*k), .40, 8+r.uniform(-4, 4), "quay_scale")
    for k in range(4): out += fish((.02+.03*k, .115, -.22+.125*k), .46, 172+r.uniform(-5, 5), "quay_scale_b")
    for k in range(9): out += fish((.40+.045*(k % 3)+.03, .115+.012*(k//3), -.22+.055*k), .22, 90+r.uniform(-12, 12), "quay_scale")
    for x, z in ((-.62, .22), (-.05, .28), (.30, -.28), (.62, .25)): out += [dome(.034, (x, .10, z), "quay_lemon", 8, 3), dome(.034, (x+.07, .10, z-.02), "quay_lemon", 8, 3), leafy(12, .07, (.07, .04, .05), int(x*50), "quay_leafy").move(x-.06, .10, z)]
    return out, {"reach": .15}

@prop
def quay_blooms():
    """Zinc buckets of cut flowers on a stepped stand, 1.6 m."""
    out = []; r = random.Random(10)
    for k in range(3): out.append(b((1.6, .025, .30), (0, .22*k+.02, .32-.30*k), "quay_plank", .004, X))
    for k in range(1, 3): out += [b((.03, .22*k, .26), (s*.75, .11*k, .32-.30*k), "quay_plank", .003, Y) for s in (-1, 1)]
    for k in range(3):
        for i in range(4):
            x, y, z = -.58+.385*i+.03*(k % 2), .22*k+.035, .32-.30*k
            out.append(lathe([(0, 0), (.085, 0), (.115, .22), (.120, .225), (.108, .215), (.08, .02)], "quay_zinc", 14).move(x, y, z)); main = r.random()
            out.append(blades(10, .30, .10, .016, k*7+i, "court_blade", .06).move(x, y+.12, z))
            for q in range(8):
                a, d = r.random()*TAU, .15*math.sqrt(r.random()); f = blossom((x+d*math.cos(a), y+.42+.07*(1-(d/.15)**2)+r.uniform(-.02, .02), z+d*math.sin(a)), .036*r.uniform(.85, 1.25), r.randrange(9999), petals=4); f.piece = main if r.random() < .85 else r.random(); out.append(f)
    return out, {"reach": .25}

def books(x0, x1, y, z, r, d=.16, mat="quay_book", lean=True):
    """A row of them on a shelf, spines to +z."""
    out = []; x = x0
    while x < x1-.02:
        w = r.uniform(.022, .054); h = r.uniform(.17, .25)
        if r.random() < .06: x += .05; continue
        p = b((w-.003, h, d), (x+w/2, y+h/2, z), mat, 0, Y); p.piece = r.random()
        if lean and r.random() < .07: p.turn(-9, Z, (x, y, z))
        out.append(p); x += w
    return out

@prop
def quay_booktray():
    """Second-hand books in trays, spines up, and charts rolled in a tub, 1.5 m."""
    r = random.Random(13); out = []
    for k, z in enumerate((-.17, .17)):
        out += [b((1.12, .13, .014), (-.18, .075, z+s*.13), "quay_pale", 0, X) for s in (-1, 1)]+[b((.014, .13, .26), (-.18+s*.555, .075, z), "quay_pale", 0, Z) for s in (-1, 1)]
        x = -.72
        while x < .34:
            w = r.uniform(.022, .050); h = r.uniform(.17, .23); p = b((w-.002, h, r.uniform(.12, .17)), (x+w/2, h/2+.01, z), "quay_book", 0, Y); p.piece = r.random(); out.append(p.turn(r.uniform(-5, 3), Z, (x, 0, z))); x += w+.002
    out.append(lathe([(0, 0), (.13, 0), (.14, .32), (.13, .32), (.12, .02), (0, .02)], "quay_wicker", 16).move(.56, 0, 0))
    for k in range(8): a = TAU*k/8; p = cyl((.56+.05*math.cos(a), .03, .05*math.sin(a)), (.56+.10*math.cos(a), r.uniform(.45, .62), .10*math.sin(a)), .020, "quay_flour", sides=8, bevel=0); out.append(p)
    return out, {"reach": .15}

@prop
def quay_mender():
    """A mender's counter: a vice, a lamp radio open, boots to be soled, a wheel being trued, drawers of small parts."""
    r = random.Random(15); out = [b((.10, .10, .22), (-.95, .10, .10), "court_paint", .012), b((.05, .14, .10), (-.95, .16, .16), "court_paint", .008), b((.05, .14, .10), (-.95, .16, .27), "court_paint", .008), bar((-.95, .12, .22), (-.95, .12, .42), .012, "court_steel"), bar((-1.03, .12, .41), (-.87, .12, .41), .007, "court_steel")]
    out += [lathe([(.28, -.012), (.31, -.015), (.32, 0), (.31, .015), (.28, .012)], "van_tyre", 22).turn(90, X).move(-.42, .36, -.12), lathe([(.265, -.010), (.282, -.012), (.282, .012), (.265, .010)], "court_steel", 22).turn(90, X).move(-.42, .36, -.12), cyl((-.42, .36, -.17), (-.42, .36, -.07), .022, "court_steel", sides=10), b((.03, .40, .03), (-.42, .20, -.19), "court_frame", .004), b((.18, .02, .16), (-.42, .01, -.16), "court_frame", .004)]+[bar((-.42+.02*math.cos(TAU*k/10), .36+.02*math.sin(TAU*k/10), -.12+(.03 if k % 2 else -.03)), (-.42+.27*math.cos(TAU*k/10+.2), .36+.27*math.sin(TAU*k/10+.2), -.12), .0012, "court_steel", 3) for k in range(10)]
    def boot(x, z, t):
        rows = [[(.045*w*math.cos(a), y, zz+.5*l*math.sin(a)) for a in [TAU*q/12 for q in range(12)]] for y, w, l, zz in ((.0, 1., .28, .04), (.022, 1.05, .285, .04), (.055, 1.05, .27, .035), (.085, .95, .19, 0), (.12, .92, .125, -.025), (.23, .98, .13, -.03))]
        return [loft(rows[:2], "ctrl_black", smooth=40.).turn(t).move(x, 0, z), loft(rows[1:], "quay_hide", smooth=70.).turn(t).move(x, 0, z)]
    out += boot(.02, .08, 20)+boot(.16, .05, 12)+boot(.36, -.05, -12)
    out += [b((.34, .22, .16), (.72, .11, -.12), "court_oak", .010), b((.20, .13, .005), (.68, .12, -.037), "quay_linen", 0)]+[cyl((.84, y, -.04), (.84, y, -.02), .018, "brass", sides=10) for y in (.07, .15)]
    for i in range(5):
        for j in range(3): x, y = 1.02+.115*i-.0, .06+.095*j; out += [b((.105, .086, .20), (x, y, -.20), "quay_tin", .003), ball(.008, (x, y, -.095), "brass", 6, 4)]
    for k in range(5): x = .0+.09*k; out += [bar((x, .012, .22), (x+.03, .012, .40+.03*(k % 2)), .006, "court_steel", 5), cyl((x-.005, .014, .20), (x, .014, .29), .013, "quay_band", sides=7, bevel=.003)]
    return out, {"reach": .2}

@prop
def quay_teas():
    """The tea stall's counter: tins, a brass urn, pots and cups set out to try, sacks folded open."""
    r = random.Random(16); out = [lathe([(0, 0), (.12, 0), (.10, .04), (.145, .10), (.15, .36), (.11, .42), (.05, .44), (.03, .48), (0, .49)], "brass", 18).move(-.95, 0, -.12), bar((-.95, .13, .02), (-.95, .12, .10), .010, "brass")]
    for k in range(10):
        p = lathe([(0, 0), (.052, 0), (.052, .15), (.048, .155), (.048, .185), (0, .19)], "quay_tin", 10).move(-.62+.125*(k % 5), .19*(k//5), -.24); p.piece = r.random(); out.append(p)
    for x, c in ((.16, .3), (.42, .7)):
        q = [lathe([(0, 0), (.055, 0), (.085, .045), (.080, .085), (.040, .110), (.042, .115), (.012, .128), (.014, .145), (0, .15)], "quay_paint", 14).move(x, 0, .05), tube([(x+.07, .05, .05), (x+.12, .07, .05), (x+.135, .105, .05)], .010, "quay_paint", 7), tube([(x-.07, .09, .05), (x-.12, .095, .05), (x-.12, .045, .05), (x-.075, .035, .05)], .007, "quay_paint", 6)]
        out += q
    for k in range(6): out += [lathe([(0, 0), (.020, 0), (.036, .035), (.038, .055), (.034, .055), (.020, .008), (0, .008)], "pine_white", 9).move(-.02+.11*k, 0, .26), lathe([(0, .040), (.033, .040)], "ctrl_tea", 10).move(-.02+.11*k, 0, .26)]
    for k in range(3): x = .80+.24*k; out += [lathe([(0, 0), (.09, 0), (.11, .10), (.10, .17), (.115, .20), (.10, .21), (.085, .15), (0, .145)], "quay_rope", 14).move(x, 0, -.10), dome(.085, (x, .14, -.10), "court_mulch" if k % 2 else "quay_leafy", 10, 2, .4)]
    return out, {"reach": .15}

@prop
def quay_cheeses():
    """Wheels and wedges on boards, a wire to cut them, honey in jars."""
    r = random.Random(18); out = [b((.62, .025, .44), (-.75, .0125, 0), "quay_plank", .005, X), b((.50, .02, .40), (.02, .010, .02), "ctrl_black", .004, X)]
    for x, y, z, q, h in ((-.90, .025, -.06, .14, .11), (-.90, .135, -.06, .135, .10), (-.58, .025, -.02, .13, .09), (-.10, .02, .0, .11, .07)): out.append(lathe([(0, 0), (q-.008, 0), (q, .010), (q, h-.010), (q-.008, h), (0, h)], "quay_cheese", 18).move(x, y, z))
    def wedge(x, z, t, q=.13, h=.09):
        bm = bmesh.new(); pts = [(0, 0)]+[(q*math.cos(a), q*math.sin(a)) for a in [math.radians(k*11) for k in range(6)]]; lo = [bm.verts.new((u, 0, v)) for u, v in pts]; hi = [bm.verts.new((u, h, v)) for u, v in pts]
        bm.faces.new(lo[::-1]); bm.faces.new(hi)
        for k in range(len(pts)): bm.faces.new((lo[k], lo[(k+1) % 7], hi[(k+1) % 7], hi[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return Part(bm, "quay_flour", X).turn(t).move(x, .02, z)
    out += [wedge(.08, .08, 20), wedge(.20, -.06, 200), wedge(-.62, .14, 80)]
    for k in range(12): x, z = .50+.085*(k % 6), -.10+.10*(k//6); out += [lathe([(0, 0), (.032, 0), (.034, .01), (.034, .075), (.026, .085), (0, .085)], "quay_honey", 8).move(x, 0, z), lathe([(0, .085), (.030, .085), (.030, .105), (0, .108)], "brass", 8).move(x, 0, z)]
    return out, {"reach": .15}

@prop
def quay_scales():
    """A dial balance with a pan, .44 m."""
    return [b((.26, .05, .22), (0, .025, 0), "quay_band", .012), b((.10, .22, .08), (0, .15, -.02), "quay_band", .014), lathe([(0, 0), (.115, 0), (.12, .01), (.12, .05), (.115, .06), (0, .06)], "court_steel", 24).turn(90, X).move(0, .30, 0), lathe([(0, .0), (.105, .0)], "quay_linen", 24).turn(90, X).move(0, .30, .062), bar((0, .30, .066), (.045, .375, .066), .003, "trim", 4), bar((0, .40, 0), (0, .45, 0), .014, "court_steel"), lathe([(0, .45), (.10, .455), (.155, .485), (.16, .485), (.10, .447), (0, .44)], "court_steel", 24)], {"reach": .15}

@prop
def quay_crates():
    """Empty crates stacked by the back, and a basket on them."""
    out = []; r = random.Random(20)
    for x, y, t in ((0, 0, 2), (0, .175, -4), (0, .35, 3), (.60, 0, 6), (.60, .175, -3)): out += [p.turn(t).move(x, y, 0) for p in crate_()]
    out.append(lathe([(0, .0), (.14, .0), (.18, .20), (.19, .21), (.17, .19), (.13, .02), (0, .02)], "quay_wicker", 20).move(0, .53, 0)); out.append(sweep([(.18*math.cos(a), .73+.20*math.sin(a), 0) for a in [math.pi*k/12 for k in range(13)]], hexed(.010), "quay_wicker"))
    return out, {"reach": .25}

@prop
def quay_shade():
    """An enamel shade on its cable, the bulb seen under its rim. The rim's middle is the origin."""
    return [lathe([(.30, 0), (.305, .012), (.27, .06), (.17, .15), (.075, .20), (.06, .24), (.06, .30), (0, .31)], "quay_green", 28), lathe([(.29, .006), (.255, .056), (.155, .143), (.05, .19), (0, .19)], "pine_white", 28), lathe([(0, -.0), (.035, .01), (.055, .05), (.045, .10), (.025, .14), (0, .14)], "lamp", 14), bar((0, .30, 0), (0, 4.2, 0), .006, "court_gasket", 4)], {"floor": False, "shade": .3}

@prop
def quay_long():
    """A long table to share, 3.4 m of oak planks on trestles, with jugs, bowls and a lamp."""
    out = [refine(b((3.4, .045, .235), (0, .735, -.36+.24*k), "court_oak", .008, X), 1.) for k in range(4)]
    for x in (-1.25, 1.25): out += [strut((x+s*.05, .71, s*.10), (x+s*.05, 0, s*.38), .07, .07, "quay_plank") for s in (-1, 1)]+[b((.07, .07, .86), (x, .68, 0), "quay_plank", .006, Z), b((.05, .05, .50), (x, .30, 0), "quay_plank", .006, Z)]
    out.append(b((2.5, .07, .05), (0, .30, 0), "quay_plank", .006, X)); y = .7575
    for x in (-1.1, .2, 1.15): out += [lathe([(0, 0), (.05, 0), (.062, .06), (.045, .13), (.04, .17), (.048, .19), (.040, .185), (.034, .14), (0, .02)], "quay_paint", 16).move(x, y, .05), blades(9, .22, .09, .014, int(x*9), "court_blade", .02).move(x, y+.12, .05)]
    for x, z in ((-.7, -.24), (-.35, .25), (.65, .22), (.95, -.26), (1.45, .24)): out.append(lathe([(0, 0), (.035, 0), (.085, .045), (.09, .06), (.083, .058), (.034, .010), (0, .010)], "pine_white", 18).move(x, y, z))
    return out, {"reach": .4}

@prop
def quay_counter():
    """A café's counter, 4.2 m: oak fronted, marble topped, a case of pastries lit within, the machine, a grinder, cups."""
    out = [b((4.2, .10, .62), (0, .05, -.36), "court_frame", .004, X), refine(b((4.3, .035, .80), (0, 1.035, -.36), "quay_marble", .006, X), .9), b((4.16, .92, .60), (0, .56, -.38), "ctrl_black", 0)]
    for k in range(38): out.append(b((.095, .92, .022), (-2.05+4.1*k/37, .56, -.065), "court_oak", 0, Y))
    # The case, on the left; what it has in it.
    out += [b((1.30, .03, .52), (-1.30, 1.07, -.38), "court_steel", .003, X), b((1.30, .012, .40), (-1.30, 1.24, -.42), "glass", 0, X), b((1.30, .02, .44), (-1.30, 1.45, -.42), "court_steel", .003, X), b((1.24, .012, .02), (-1.30, 1.435, -.24), "lamp", 0, X)]+[b((.008, .38, .50), (-1.30+s*.646, 1.265, -.40), "glass", 0) for s in (-1, 1)]+[skin([[(-1.95, 1.085, -.125), (-.65, 1.085, -.125)], [(-1.95, 1.30, -.130), (-.65, 1.30, -.130)], [(-1.95, 1.445, -.21), (-.65, 1.445, -.21)]], "glass", X)]
    r = random.Random(23)
    for y, z in ((1.087, -.28), (1.087, -.46), (1.248, -.38)):
        for k in range(8): x = -1.84+.155*k; p = dome(.052, (x, y, z), "quay_crust", 7, 2, .62+.3*(k % 2)); p.piece = r.random(); out.append(p)
    # The machine.
    c = (.35, 1.05, -.46); out += [b((.92, .10, .50), (c[0], c[1]+.06, c[2]), "court_steel", .012), b((.92, .22, .42), (c[0], c[1]+.40, c[2]-.02), "quay_band", .03), b((.90, .30, .10), (c[0], c[1]+.24, c[2]-.18), "court_steel", .006), b((.94, .03, .44), (c[0], c[1]+.525, c[2]-.02), "court_steel", .006)]
    for q in (-.24, .24): out += [cyl((c[0]+q, c[1]+.28, c[2]+.14), (c[0]+q, c[1]+.20, c[2]+.14), .036, "court_steel", sides=12), bar((c[0]+q, c[1]+.215, c[2]+.16), (c[0]+q, c[1]+.20, c[2]+.33), .012, "ctrl_black")]
    for k in range(10): out.append(lathe([(0, 0), (.022, 0), (.034, .05), (.036, .06), (.031, .058), (0, .010)], "pine_white", 7).move(c[0]-.36+.08*k, c[1]+.542, c[2]-.02))
    out += [b((.16, .20, .20), (1.05, 1.16, -.46), "ctrl_black", .015), lathe([(.045, 0), (.085, .16), (.085, .18), (0, .18)], "quay_honey", 14).move(1.05, 1.26, -.46), b((.30, .012, .22), (1.62, 1.06, -.22), "court_oak", .003)]+cup(1.58, -.22, 1.066)+cup(1.84, -.36, 1.052)
    return out, {"reach": .4}

@prop
def quay_backbar():
    """What stands behind it, 4.2 m: a worktop with a sink, two shelves of cups and tins on brackets."""
    out = [b((4.2, .86, .56), (0, .43, 0), "quay_green", .004, X), b((4.24, .04, .60), (0, .88, .01), "court_oak", .006, X), b((.52, .02, .36), (1.2, .905, .02), "court_steel", .004), tube(bend([(1.2, .90, -.18), (1.2, 1.18, -.18), (1.2, 1.18, .0), (1.2, 1.10, .0)], .07, 4), .012, "court_steel")]
    for k in range(7): out.append(b((.56, .72, .018), (-1.77+.59*k, .45, .285), "quay_green", .004, Y)); out.append(b((.12, .015, .02), (-1.77+.59*k, .76, .302), "brass", .003))
    r = random.Random(25)
    for y in (1.42, 1.80):
        out += [b((4.0, .035, .26), (0, y, -.12), "court_oak", .005, X)]+[b((.03, .16, .20), (x, y-.09, -.14), "court_frame", .003) for x in (-1.8, -.6, .6, 1.8)]; x = -1.9
        while x < 1.85:
            if r.random() < .5: out.append(lathe([(0, 0), (.028, 0), (.040, .06), (.042, .075), (.036, .07), (0, .010)], "pine_white", 8).move(x+.05, y+.018, -.12)); x += .125
            else: h = r.uniform(.14, .24); p = lathe([(0, 0), (.05, 0), (.05, h*.85), (.042, h*.9), (.042, h), (0, h)], "quay_tin", 8).move(x+.06, y+.018, -.12); p.piece = r.random(); out.append(p); x += .18
    return out, {"reach": .3}

# ---- the gallery

@prop
def quay_case():
    """A museum case, 1.3 m by .7: a painted base with a shadow gap, a bed of linen, glass over it held at its corners."""
    out = [b((1.24, .08, .64), (0, .04, 0), "court_frame", .003), b((1.30, .76, .70), (0, .47, 0), "room_solid", .006), b((1.22, .02, .62), (0, .86, 0), "quay_linen", .004), b((1.30, .03, .70), (0, .855, 0), "court_frame", .003)]
    for s in (-1, 1): out += [b((1.28, .70, .010), (0, 1.22, s*.342), "glass", 0, X), b((.010, .70, .68), (s*.642, 1.22, 0), "glass", 0, Z)]
    return out+[b((1.30, .012, .70), (0, 1.576, 0), "glass", 0, X), b((1.28, .02, .02), (0, 1.562, -.33), "court_frame", 0, X), b((1.28, .02, .02), (0, 1.562, .33), "court_frame", 0, X)], {"reach": .4}

@prop
def quay_basalt():
    """A cast of a lunar basalt, .27 m, on three brass pins: grey-brown, one side broken clean, small holes that gas left."""
    r = random.Random(31); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.)
    lumps = [(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized(), r.uniform(.05, .18)) for _ in range(14)]; pits = [(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized(), r.uniform(.05, .11)) for _ in range(46)]; cut = Vector((.3, .55, .78)).normalized()
    for v in bm.verts:
        n = v.co.normalized(); d = 1.+sum(h*max(0, n.dot(c)-.55)*1.6 for c, h in lumps)-.10*sum(max(0, 1-((n-c).length/w)**2) for c, w in pits); d += .018*math.sin(17*n.x+3*n.y)*math.sin(15*n.y)*math.sin(19*n.z)
        k = n.dot(cut)*d
        if k > .74: d *= .74/k
        v.co = Vector((n.x*.135*d, n.y*.085*d, n.z*.10*d))
    out = [Part(bm, "quay_basalt", X, 60.).move(0, .125, 0)]
    return out+[bar((.05*math.cos(a), 0, .05*math.sin(a)), (.045*math.cos(a), .055, .045*math.sin(a)), .003, "brass", 6) for a in (.4, 2.5, 4.6)]+[lathe([(0, 0), (.13, 0), (.13, .012), (0, .012)], "ctrl_black", 28)], {"reach": .12}

@prop
def quay_sputnik():
    """Sputnik 1 at its own size: a polished sphere .58 m across bolted round its middle, four whips 2.4 and 2.9 m swept back.
    The sphere's middle is the origin and it flies toward +z."""
    out = [lathe([(.29*math.sin(math.pi*k/20), -.29*math.cos(math.pi*k/20)) for k in range(21)], "quay_silver", 26).turn(90, X), lathe([(.288, -.016), (.301, -.014), (.301, .014), (.288, .016)], "quay_silver", 26).turn(90, X)]
    for k in range(12): a = TAU*k/12; out.append(cyl((.297*math.cos(a), .297*math.sin(a), .014), (.297*math.cos(a), .297*math.sin(a), .021), .0055, "court_steel", sides=6, bevel=0))
    for a, l, tilt in ((45, 2.4, 35), (225, 2.4, 35), (135, 2.9, 35), (315, 2.9, 35)):
        q = math.radians(a); d = Vector((math.cos(q), math.sin(q), 0)); foot = d*.215+Z*.19; way = (d*math.sin(math.radians(tilt))-Z*math.cos(math.radians(tilt)))
        out += [cyl(d*.225+Z*.165, d*.285+Z*.10, .034, "court_steel", end=.022, sides=12), bar(d*.27+Z*.12, d*.27+Z*.12+way*l, .006, "quay_silver", 7)]
    return out, {"floor": False, "shade": .3}

@prop
def quay_engine():
    """An F-1 at a third of its size on a steel stand: tube-walled chamber, the turbine's exhaust wrapped round the bell, the
    skirt below it, the pump at its side, feed lines and actuators."""
    out = []; prof = [(.62, .30), (.585, .52), (.52, .80), (.415, 1.06), (.27, 1.25), (.165, 1.345), (.15, 1.40), (.175, 1.46), (.20, 1.54), (.20, 1.70)]
    # The skirt is shingled; above the manifold are the tubes the fuel runs through.
    out.append(lathe([(.615, .30), (.625, .30), (.588, .53), (.53, .80), (.52, .80)], "quay_nozzle", 32)); out.append(lathe([(.61, .30), (.575, .53), (.51, .80), (.40, 1.06), (.25, 1.25), (.15, 1.36)], "court_dim", 28))
    for k in range(5): y = .36+.085*k; q = .62-(y-.30)*.17; out.append(ring_((0, y, 0), q+.006, .012, "quay_nozzle", .012, 36))
    n = 30
    for k in range(n):
        a = TAU*k/n; c, s = math.cos(a), math.sin(a); out.append(sweep([(q*c, y, q*s) for q, y in prof[2:]], [(-.060, -.004), (0, .016), (.060, -.004)], "quay_nozzle", scale=lambda t: [.99, .82, .56, .36, .33, .37, .42, .42][min(7, round(t*7))]))
    out.append(sweep([(.565*math.cos(TAU*k/28), .83, .565*math.sin(TAU*k/28)) for k in range(28)], hexed(.062, 8), "quay_nozzle", closed=True))
    for y, q in ((1.02, .455), (1.17, .355), (1.40, .185), (1.52, .222)): out.append(ring_((0, y, 0), q, .030, "court_steel", .03, 24))
    out += [lathe([(.20, 1.70), (.27, 1.70), (.27, 1.76), (.235, 1.80), (.20, 1.90), (.09, 1.96), (0, 1.97)], "court_steel", 24)]+screws([(.255*math.cos(TAU*k/8), 1.76, .255*math.sin(TAU*k/8)) for k in range(8)], (0, 1, 0), .010, "court_steel", 6)
    # The pump, its turbine and volutes, and what joins them to the injector.
    px, pz = .46, .10
    out += [cyl((px, 1.06, pz), (px, 1.20, pz), .15, "quay_nozzle", sides=18), cyl((px, 1.20, pz), (px, 1.34, pz), .085, "court_steel", sides=20), cyl((px, 1.34, pz), (px, 1.46, pz), .135, "court_steel", sides=18), cyl((px, 1.46, pz), (px, 1.60, pz), .07, "court_steel", sides=18), cyl((px, 1.60, pz), (px, 1.74, pz), .125, "court_steel", sides=18), cyl((px, 1.74, pz), (px, 2.02, pz), .10, "court_steel", sides=16), ring_((px, 2.0, pz), .125, .03, "court_steel", .04, 24)]
    out += [tube(bend([(px, 1.67, pz-.12), (px-.05, 1.67, -.24), (.05, 1.84, -.26), (.0, 1.84, -.16)], .10, 6), .055, "court_steel", 12), tube(bend([(px-.10, 1.40, pz+.10), (.18, 1.40, .32), (-.02, 1.62, .30), (-.02, 1.73, .22)], .10, 6), .045, "court_steel", 12), tube(bend([(px+.02, 1.08, pz), (px+.12, .94, pz), (px+.13, .83, .02)], .08, 5), .075, "quay_nozzle", 14), tube(bend([(px+.14, 1.40, pz), (px+.24, 1.40, pz), (px+.24, 1.95, pz)], .07, 4), .040, "court_steel", 10)]
    for a in (150, 240): q = math.radians(a); d = Vector((math.cos(q), 0, math.sin(q))); out += [cyl(d*.50+Y*.98, d*.36+Y*1.42, .034, "quay_foil", sides=12), cyl(d*.36+Y*1.42, d*.26+Y*1.72, .018, "court_steel", sides=10)]
    out += [lathe([(.62, .20), (.66, .20), (.66, .30), (.60, .30), (.60, .26)], "court_frame", 40)]
    for k in range(4): a = TAU*(k+.5)/4; c, s = math.cos(a), math.sin(a); out += [strut((.64*c, .25, .64*s), (.80*c, .0, .80*s), .06, .06, "court_frame"), b((.16, .012, .16), (.80*c, .006, .80*s), "court_frame", .003)]
    return out, {"reach": .35}

@prop
def quay_label():
    """A slim stand with a raked plate for a small screen, .40 by .27 m."""
    return [lathe([(0, 0), (.15, 0), (.15, .012), (.02, .016), (0, .016)], "court_frame", 24), bar((0, .01, 0), (0, .98, 0), .016, "court_frame", 12), b((.43, .30, .022), (0, 1.02, .0), "court_frame", .006, X).turn(-38, X, (0, 1.02, 0))], {"reach": .3}

@prop
def quay_guardrail():
    """Two metres of low rail round a thing not to be touched: steel uprights, one taut cord."""
    out = []
    for s in (-1, 1): out += [lathe([(0, 0), (.11, 0), (.11, .010), (.015, .014), (.012, .60), (.018, .61), (.018, .64), (0, .645)], "court_frame", 16).move(s*1.0)]
    return out+[tube([(-1.0+.25*k, .615-.03*(1-(k/4-1)**2), 0) for k in range(9)], .008, "quay_cord", 6)], {"reach": .2}

@prop
def quay_bookshop():
    """A run of shelves, 2.4 m by 2.2: books for sale, some face out, globes on top."""
    r = random.Random(33); out = [b((2.4, 2.2, .02), (0, 1.1, -.15), "court_oak", 0, X), b((2.4, .10, .32), (0, .05, 0), "court_frame", .003, X)]
    for x in (-1.19, -.40, .40, 1.19): out.append(b((.025, 2.2, .32), (x, 1.1, 0), "court_oak", .003, Y))
    for y in (.11, .50, .86, 1.22, 1.58, 1.94, 2.2): out.append(b((2.4, .025, .32), (0, y, 0), "court_oak", .003, X))
    for i, y in enumerate((.1225, .5125, .8725, 1.2325, 1.5925, 1.9525)):
        for j, x in enumerate((-1.17, -.385, .415)):
            if (i*3+j) % 5 == 2:
                for k in range(2): p = b((.19, .25, .022), (x+.14+.30*k, y+.13, .02), "quay_book", .002, Y).turn(-9, X, (0, y, .02)); p.piece = r.random(); out.append(p)
            else: out += books(x, x+.76*r.uniform(.45, .85), y, .02, r, .17)
    for x, q in ((-.8, .13), (.75, .10)): out += [ball(q, (x, 2.23+q+.05, 0), "quay_paint", 18, 10), lathe([(0, 0), (q*.6, 0), (q*.6, .015), (.012, .02), (.012, .06), (0, .06)], "brass", 14).move(x, 2.21, 0)]
    return out, {"reach": .2}

@prop
def quay_desk():
    """The desk where tickets and books are paid for, 3 m: a front of oak battens, a low end for a wheelchair, postcards, a
    bell."""
    out = [b((2.0, 1.02, .70), (-.5, .53, -.40), "ctrl_black", 0), b((1.0, .70, .70), (1.0, .37, -.40), "ctrl_black", 0), refine(b((2.08, .05, .84), (-.5, 1.065, -.38), "quay_marble", .008, X), .9), b((1.02, .05, .84), (1.03, .745, -.38), "court_oak", .008, X), b((3.0, .10, .60), (0, .05, -.38), "court_frame", .003, X)]
    for k in range(40): x = -1.48+2.96*k/39; h = .95 if x < .5 else .64; out.append(b((.045, h, .03), (x, .10+h/2, -.035), "court_oak", 0, Y))
    r = random.Random(35)
    for i in range(4):
        for j in range(3): p = b((.105, .15, .006), (-1.30+.125*i, 1.17+.13*j, -.20-.07*j), "quay_book", 0, Y).turn(-16, X, (0, 1.1+.13*j, -.2-.07*j)); p.piece = r.random(); out.append(p)
    out += [b((.52, .36, .02), (-1.11, 1.26, -.43), "court_frame", .003).turn(-16, X, (0, 1.09, -.43)), lathe([(0, 0), (.04, 0), (.045, .02), (.012, .045), (0, .05)], "brass", 14).move(.20, 1.09, -.15), b((.46, .30, .02), (-.25, 1.30, -.55), "ctrl_black", .004).turn(10, X, (0, 1.1, -.55)), b((.05, .18, .05), (-.25, 1.17, -.57), "ctrl_black", .004), b((.18, .01, .13), (-.25, 1.095, -.57), "ctrl_black", .002)]
    for k in range(5): p = b((.17, .024, .24), (.85+.01*(k % 2), .782+.024*k, -.40), "quay_book", .002, Z).turn(r.uniform(-7, 7), Y, (.85, 0, -.4)); p.piece = r.random(); out.append(p)
    return out+[lathe([(0, 0), (.05, 0), (.06, .10), (.045, .16), (.05, .17), (.04, .165), (.035, .10), (0, .02)], "quay_paint", 14).move(.38, 1.09, -.55), leafy(30, .07, (.11, .13, .11), 3).move(.38, 1.24, -.55)], {"reach": .3}

@prop
def quay_crayons():
    """The children's table: paper, crayons in a tin, wooden planets on a string of pegs, two stools."""
    r = random.Random(37); out = [lathe([(0, .50), (.60, .50), (.61, .51), (.61, .53), (.60, .54), (0, .54)], "quay_pale", 32)]+[bar((.36*math.cos(a), .50, .36*math.sin(a)), (.50*math.cos(a), 0, .50*math.sin(a)), .020, "quay_pale", 8) for a in (.8, 2.37, 3.94, 5.5)]
    for k in range(4): a = 1.2+1.57*k; out.append(b((.21, .002, .29), (.36*math.cos(a), .5415+.001*k, .36*math.sin(a)), "quay_flour", 0, X).turn(r.uniform(-30, 30), Y, (.36*math.cos(a), 0, .36*math.sin(a))))
    out.append(lathe([(0, 0), (.045, 0), (.045, .10), (.042, .10), (.042, .01), (0, .01)], "court_steel", 14).move(0, .54, 0))
    for k in range(9): a = TAU*k/9; p = bar((.015*math.cos(a), .56, .015*math.sin(a)), (.040*math.cos(a), .69+.01*(k % 3), .040*math.sin(a)), .0045, "quay_play", 5); p.piece = r.random(); out.append(p)
    for k in range(6): a = r.random()*TAU; x, z = .30*math.cos(a), .30*math.sin(a); p = bar((x, .547, z), (x+.05, .547, z+.05), .0045, "quay_play", 5); p.piece = r.random(); out.append(p)
    for k, (q, x) in enumerate(((.018, -.10), (.026, -.04), (.028, .03), (.022, .09), (.052, .19))): p = ball(q, (x-.05, .54+q, -.17), "quay_play", 10, 6); p.piece = r.random(); out.append(p)
    for a in (.0, 2.2, 4.3): p = cushion((.34, .34, .34), (.86*math.cos(a), .17, .86*math.sin(a)), "quay_play_seat", puff=.02, round_=.04, cuts=2).turn(20*a, Y, (.86*math.cos(a), 0, .86*math.sin(a))); out.append(p)
    return out, {"reach": .3}

@prop
def quay_bricks():
    """Big soft bricks half built into a rocket."""
    r = random.Random(39); out = []
    def brick(size, at, t=0.): p = b(size, at, "quay_play", .018).turn(t, Y, at); p.piece = r.random(); out.append(p)
    for y in (0, 1, 2, 3): [brick((.28, .27, .28), (-.15+.30*(k % 2), .14+.28*y, -.15+.30*(k//2)), r.uniform(-4, 4)) for k in range(4) if not (y == 3 and k == 2)]
    out.append(lathe([(0, 0), (.24, 0), (.24, .02), (.02, .42), (0, .43)], "quay_play_nose", 20).move(.02, 1.13, 0))
    for at, t in (((.70, .14, .30), 30), ((-.72, .14, .10), 12), ((-.60, .14, -.42), 50), ((.55, .14, -.52), 75)): brick((.28, .27, .28), at, t)
    return out, {"reach": .3}

@prop
def quay_puff():
    """A bag to sink into."""
    rows = [[(q*math.cos(a)*(1+.05*math.sin(3*a+y*7)), y, q*math.sin(a)*(1+.05*math.cos(2*a+y*5))+.10*y) for a in [TAU*k/18 for k in range(18)]] for q, y in ((.20, 0), (.40, .03), (.46, .14), (.43, .28), (.33, .42), (.20, .54), (.07, .62))]
    return [loft(rows, "quay_play_seat", smooth=80.)], {"reach": .3}

@prop
def quay_board():
    """The case of a small hanging screen, .66 by .50: the middle of its glass is the origin, the bracket behind."""
    return [b((.72, .56, .035), (0, 0, -.021), "court_frame", .006, X), b((.12, .12, .05), (0, .12, -.06), "court_frame", .004)]+[bar((s*.28, .27, -.02), (s*.28, .60, -.02), .006, "court_steel") for s in (-1, 1)], {"floor": False}

@prop
def quay_totem():
    """An upright case for a screen .90 by 1.60 m: folded steel on a plinth, its screen's middle 1.35 m up at z = .075."""
    return [b((1.14, .12, .30), (0, .06, 0), "court_kerb", .010, X), b((1.04, 2.20, .13), (0, 1.22, 0), "court_frame", .012, Y), b((.94, 1.64, .008), (0, 1.35, .067), "ctrl_black", 0, Y), b((1.05, .05, .15), (0, 2.34, 0), "trim", .006, X)], {"reach": .3}

# ---- edges and water

@prop
def quay_rail():
    """Three metres of harbour rail: two cast posts, three round bars through them, a hand rail of oak."""
    out = []
    for x in (-.75, .75): out += [lathe([(0, 0), (.075, 0), (.075, .012), (.045, .03), (.030, .06), (.026, .50), (.034, .52), (.034, .56), (.026, .58), (.022, .98), (.030, 1.0), (0, 1.02)], "quay_iron", 10).move(x)]+screws([(x+a, .012, c) for a in (-.05, .05) for c in (-.05, .05)], (0, 1, 0), .009, "quay_iron", 5)
    for y in (.20, .54, .80): out.append(bar((-1.5, y, 0), (1.5, y, 0), .012, "quay_iron"))
    return out+[b((3.0, .045, .085), (0, 1.04, 0), "court_oak", .012, X)], {"reach": .25}

@prop
def quay_sail():
    """A sail of canvas over a stage, 9 m by 8, two corners high and two low, wires to its masts. y = 0 is the floor."""
    c = {(-1, -1): 4.6, (1, -1): 3.1, (1, 1): 4.6, (-1, 1): 3.1}; n = 10; rows = []
    for j in range(n+1):
        row = []
        for i in range(n+1):
            u, v = -1+2*i/n, -1+2*j/n; y = sum(h*(1+u*a)*(1+v*d)/4 for (a, d), h in c.items()); pull = .10; row.append((4.5*u*(1-pull*(1-v*v)), y, 4.*v*(1-pull*(1-u*u))))
        rows.append(row)
    p = skin(rows, "quay_canvas", X, 80.); out = [p]
    for (a, d), h in c.items(): out += [cyl((a*4.75, 0, d*4.25), (a*4.95, h+.35, d*4.45), .055, "court_frame", sides=12), bar((a*4.5, h, d*4.), (a*4.93, h+.22, d*4.43), .010, "court_steel", 5), b((.24, .02, .24), (a*4.75, .01, d*4.25), "court_frame", .003)]
    return out, {"shade": .2}

@prop
def quay_jet():
    """One jet of the basin, a metre and a bit high: the water going up, and round it what comes down."""
    ring = lambda q, y, n: [(q*math.cos(a), y, q*math.sin(a)) for a in [TAU*k/n for k in range(n+1)]]
    return [skin([ring(q, y, 8) for q, y in ((.018, 0), (.020, .35), (.026, .75), (.040, 1.05), (.055, 1.18), (.03, 1.25))], "quay_jet", Y, 180.),
        skin([ring(q, y, 10) for q, y in ((.05, 1.21), (.11, 1.10), (.16, .75), (.20, .0))], "quay_jet", Y, 180.)], {"floor": False, "shade": 0.}

main()

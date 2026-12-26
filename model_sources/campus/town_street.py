"""What stands in the towns' streets, squares, gardens and parks: model_sources/campus/build.sh town street [name ...]

Most of it is seen from standing height at arm's length and there is a lot of it, so a thing keeps its silhouette in the
light model and has everything else in fine(). TownStreet.about says where each stands, and has the boxes that stop her.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_kit import *
from town_kit import _part, _cyl
from mathutils import noise

IRON, BRASS, GALV, BARK = "enamel#"+DARK_, "steel#c8a254", "steel#a9afb2", "boards#8a6a4a"
LEAF, LEAF2, LEAF3 = "leaves#5d7a3c", "leaves#7f9a4c", "leaves#48653a"
BLOOMS = ["render#c4464e", "render#e0a02e", "render#d98aa6", "render#efe9da", "render#8a6fb0", "render#e2703a"]
FRUIT = ["render#c23a2c", "render#e08a24", "render#7da23a", "render#d8b83a", "render#8c2f4a", "render#5f7a34"]

# ---- shapes

def with_mid(p, mid):
    mid.piece = p.piece; p.mid = mid; return p

def rod(a, b, r, mat, sides=8, end=None, mid=4, caps=False):
    """A plain bar with no ends, which is all that most ironwork shows: 2 triangles a side."""
    A, B = Vector(a), Vector(b); d = (B-A).normalized(); u = (Y if abs(d.y) < .9 else X).cross(d).normalized(); v = d.cross(u)
    def make(n):
        lo, hi = [[tuple(p+(u*math.cos(math.tau*i/n)+v*math.sin(math.tau*i/n))*k) for i in range(n)] for p, k in ((A, r), (B, r if end is None else end))]
        return _part([[lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]] for i in range(n)]+([lo[::-1], hi] if caps else []), mat, tuple(d), 60.)
    return with_mid(make(sides), make(mid)) if mid and mid < sides else make(sides)

def tube(path, r, mat, sides=6, closed=False, mid=3, skip=2):
    """A bent bar, with fewer bends in the lighter model."""
    ring = lambda n: [(r*math.cos(math.tau*i/n), r*math.sin(math.tau*i/n)) for i in range(n)]
    path = [tuple(p) for p in path]; few = path[::skip]+([path[-1]] if not closed and (len(path)-1) % skip else [])
    p = sweep(path, ring(sides), mat, closed); p.smooth = 60.
    return with_mid(p, sweep(few, ring(mid), mat, closed)) if mid and len(few) > 1 else p

def hoop(c, R, r, mat, axis=Z, n=24, m=6, mid=(10, 3)):
    """A ring of round bar about `axis`."""
    w = Vector(axis).normalized(); u = (Y if abs(w.y) < .9 else X).cross(w).normalized(); v = w.cross(u); c = Vector(c)
    def make(n, m):
        at = lambda i, k: tuple(c+(u*math.cos(math.tau*i/n)+v*math.sin(math.tau*i/n))*(R+r*math.cos(math.tau*k/m))+w*r*math.sin(math.tau*k/m))
        return _part([[at(i, k), at(i+1, k), at(i+1, k+1), at(i, k+1)] for i in range(n) for k in range(m)], mat, None, 70.)
    return with_mid(make(n, m), make(*mid)) if mid else make(n, m)

def spun(profile, mat, sides):
    """kit.lathe for a surface that is open: its outside is on the right hand of whoever follows the profile, up an outer side, in over the
    top and down within."""
    at = lambda r, y, i: (r*math.cos(math.tau*i/sides), y, r*math.sin(math.tau*i/sides))
    return _part([[at(*a, i), at(*b, i), at(*b, i+1), at(*a, i+1)] for a, b in zip(profile, profile[1:]) for i in range(sides)], mat, Y, 35.)

def turned(profile, mat, sides=16, mid=7, at=(0, 0, 0), smooth=50.):
    """A turned thing, and without the triangles that nobody sees in the lighter model."""
    p = spun(profile, mat, sides); p.smooth = smooth
    return with_mid(p, spun(profile[::2]+([profile[-1]] if len(profile) % 2 == 0 else []) if len(profile) > 5 else profile, mat, mid)).move(*at)

def dish(profile, mat, sides=20, down=False):
    """An open turned surface, whose outside is the side that looks up."""
    p = lathe(profile, mat, sides); p.bm.normal_update(); p.smooth = 50.
    if (sum(f.normal.y*f.calc_area() for f in p.bm.faces) < 0) != down: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    return p

def card(p, q, r, s, mat, both=True):
    """A leaf of cloth or paper seen from both sides."""
    return _part([[p, q, r, s]]+([[tuple(Vector(c)-(Vector(q)-Vector(p)).cross(Vector(s)-Vector(p)).normalized()*.004) for c in (s, r, q, p)]] if both else []), mat)

def leafy(at, r, n, mat, squash=.8, size=.07, seed=0, up=0.):
    """Leaves that stand out of a bush, each folded along its middle."""
    w = random.Random(seed+int(at[0]*91+at[2]*37)); faces = []; at = Vector(at)
    for _ in range(n):
        a, h = w.uniform(0, math.tau), w.uniform(-.35+up, 1.); k = math.sqrt(max(0, 1-h*h)); d = Vector((k*math.cos(a), h, k*math.sin(a)))
        p = at+Vector((d.x*r, d.y*r*squash, d.z*r))*w.uniform(.88, 1.02); t = d.cross(Vector((w.uniform(-1, 1), w.uniform(-1, 1), w.uniform(-1, 1)))).normalized(); b = (d*.7+d.cross(t)*w.uniform(-1, 1)+Y*.3).normalized(); s = size*w.uniform(.7, 1.3)
        tip, l, m_ = p+b*s*1.5, p+b*s*.7+t*s*.42, p+b*s*.7-t*s*.42; fold = p+b*s*.7-t.cross(b)*s*.12
        faces += [[p, l, tip, fold], [p, fold, tip, m_], [p, fold, tip, l], [p, m_, tip, fold]]
    q = _part([[tuple(c) for c in f] for f in faces], mat, None, 10.); q.fine = True; return q

def bush(at, r, mat=LEAF, squash=.85, n=40, size=.07, seed=0):
    p = with_mid(blob(at, r, mat, squash, 2), blob(at, r*1.04, mat, squash, 1)); return [p, leafy(at, r, n, mat, squash, size, seed)]

def blossoms(at, r, n, mat, squash=.85, size=.035, seed=0, up=.2):
    """Flowers on a bush or a bed: five petals round a hollow."""
    w = random.Random(seed*7+int(at[0]*53+at[2]*17)); faces = []; at = Vector(at)
    for _ in range(n):
        a, h = w.uniform(0, math.tau), w.uniform(up, 1.); k = math.sqrt(max(0, 1-h*h)); d = Vector((k*math.cos(a), h, k*math.sin(a))); p = at+Vector((d.x*r, d.y*r*squash, d.z*r))*1.05
        t = (X if abs(d.x) < .7 else Z).cross(d).normalized(); b = d.cross(t); s = size*w.uniform(.75, 1.25); z = w.uniform(0, 2)
        rim = [p+(t*math.cos(z+math.tau*i/5)+b*math.sin(z+math.tau*i/5))*s+d*s*.35 for i in range(5)]
        faces += [[tuple(p), tuple(rim[i]), tuple(rim[(i+1) % 5])] for i in range(5)]
    q = _part(faces, mat, None, 10.); q.fine = True; return q

def hedge_(x0, x1, high, deep, z, mat=LEAF, step=.20, seed=0, foot=-.3, n=0):
    """A clipped hedge: flat sides that a season's growth has blurred. `n` is how many leaves a metre stand out of it."""
    long = x1-x0; w = random.Random(seed); shift = Vector((w.uniform(0, 50), w.uniform(0, 50), 0))
    def make(step, rough):
        nx, ny, nz = max(1, round(long/step)), max(1, round(high/step)), max(1, round(deep/step)); side = [foot]+[high*i/ny for i in range(ny+1)]
        prof = [(deep/2, y) for y in side]+[(deep/2-deep*i/nz, high) for i in range(1, nz)]+[(-deep/2, y) for y in reversed(side)]
        def at(i, k):
            dz, y = prof[k]; p = Vector((x0+long*i/nx, y, dz)); q = noise.noise_vector(p*3.1+shift)*.055+noise.noise_vector(p*9.+shift)*.035
            edge = .05 if y > high-.01 and abs(dz) > deep/2-.01 else 0.; loose = rough if y > 0 else 0.
            return (p.x+q.x*loose*(0 < i < nx), y+q.y*loose-edge, z+dz*(1-edge/deep)+q.z*loose)
        rows = range(len(prof)-1)
        return _part([[at(i, k), at(i+1, k), at(i+1, k+1), at(i, k+1)] for i in range(nx) for k in rows]+[[at(nx, k) for k in range(len(prof))], [at(0, k) for k in range(len(prof))][::-1]], mat, X, 80.)
    out = [with_mid(make(step, 1.), make(1.3, .5))]
    if n:
        faces = []
        for _ in range(int(n*long)):
            s = w.choice([-1, 1, 0]); p = Vector((w.uniform(x0, x1), high*w.uniform(.1, 1.) if s else high, z+(s*deep/2 if s else w.uniform(-.5, .5)*deep))); d = Vector((0, 0, s)) if s else Y
            p -= d*.07
            t = Vector((w.uniform(-1, 1), w.uniform(-.3, 1), w.uniform(-1, 1))).normalized(); b = (d+Y*.5+t*.6).normalized(); t = b.cross(d+t*.1).normalized(); k = .055*w.uniform(.7, 1.3)
            tip, l, m_ = p+b*k*1.5, p+b*k*.7+t*k*.45, p+b*k*.7-t*k*.45; faces += [[tuple(c) for c in f] for f in ([p, l, tip, m_], [p, m_, tip, l])]
        q = _part(faces, mat, None, 10.); q.fine = True; out.append(q)
    return out

def lying(faces, mat, grain=None):
    """Flat things on the ground, whichever way round their corners come."""
    p = _part(faces, mat, grain); p.bm.normal_update()
    bmesh.ops.reverse_faces(p.bm, faces=[f for f in p.bm.faces if f.normal.y < 0]); return p

def annulus(r0, r1, n, y, mat):
    at = lambda r, i: (r*math.cos(math.tau*i/n), y, r*math.sin(math.tau*i/n))
    return lying([[at(r0, i), at(r0, i+1), at(r1, i+1), at(r1, i)] for i in range(n)], mat)

def both(faces, mat, *more):
    """Faces to be seen from either side: a part for each, since one part will not hold the same corners twice."""
    return [_part(faces, mat, *more), _part([list(reversed(f)) for f in faces], mat, *more)]

def letters(words, high, mat, at=(0, 0, 0), both=0.):
    """Capitals cut out flat, looking along +z and `both` behind it along -z as well."""
    out = []
    c = bpy.data.curves.new("t", 'FONT'); c.body = words
    try: c.font = bpy.data.fonts.load("/System/Library/Fonts/Supplemental/GillSans.ttc", check_existing=True)
    except RuntimeError: pass
    c.size = high/.68; c.resolution_u = 1; c.space_character = 1.08; c.align_x = 'CENTER'
    o = bpy.data.objects.new("t", c); bpy.context.scene.collection.objects.link(o); bm = bmesh.new(); bm.from_mesh(o.to_mesh()); o.to_mesh_clear(); bpy.data.objects.remove(o)
    if sum(f.normal.z for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p = Part(bm, mat, X); out.append(p.copy(*at))
    if both: out.append(p.copy().turn(180).move(at[0], at[1], at[2]-both))
    return fine(out)

def slats(x0, x1, y0, y1, z, n, mat, gap=.02, thick=.02):
    h = (y1-y0)/n; return [box((x1-x0, h-gap, thick), ((x0+x1)/2, y0+h*(i+.5), z), mat, bevel=0) for i in range(n)]

def crate(at, w=.5, h=.26, d=.36, mat="boards#a98a60", turn=0.):
    """A slatted crate."""
    out = [_box_open(w, h, d, mat)]
    out += fine([box((w, h/3-.02, .012), (0, h*(i+.5)/3, s*(d/2+.006)), mat, bevel=0) for i in range(3) for s in (-1, 1)]+[box((.03, h, .03), (s*(w/2-.02), h/2, t*(d/2-.02)), mat, bevel=0) for s in (-1, 1) for t in (-1, 1)])
    return moved(out, *at, turn)

def _box_open(w, h, d, mat):
    a, b, y = w/2, d/2, h; f = [[(-a, 0, b), (a, 0, b), (a, y, b), (-a, y, b)], [(a, 0, -b), (-a, 0, -b), (-a, y, -b), (a, y, -b)], [(a, 0, b), (a, 0, -b), (a, y, -b), (a, y, b)], [(-a, 0, -b), (-a, 0, b), (-a, y, b), (-a, y, -b)]]
    k = .015; f += [[(p[0]*(1-k/a), p[1], p[2]*(1-k/b)) for p in reversed(q)] for q in f[:4]]+[[(-a, h*.35, b), (a, h*.35, b), (a, h*.35, -b), (-a, h*.35, -b)]]
    return _part(f, mat)

def heap(at, w, d, mat, r=.045, high=.10, seed=0, detail=1):
    """Fruit heaped in a crate: balls over a mound."""
    g = random.Random(seed); out = []; at = Vector(at); nx, nz = max(2, int(w/(1.9*r))), max(2, int(d/(1.9*r))); bm = bmesh.new()
    for i in range(nx):
        for j in range(nz):
            u, v = (i+.5)/nx*2-1, (j+.5)/nz*2-1; y = high*(1-u*u)*(1-v*v)+g.uniform(-.2, .2)*r; one = bmesh.new(); bmesh.ops.create_icosphere(one, subdivisions=detail, radius=r*g.uniform(.9, 1.08), matrix=Matrix.Translation((u*w/2*.92+g.uniform(-.2, .2)*r, y, v*d/2*.92+g.uniform(-.2, .2)*r)))
            index = {q: bm.verts.new(q.co) for q in one.verts}
            for f in one.faces:
                if f.calc_center_median().y > y-r*.35: bm.faces.new([index[q] for q in f.verts])
            one.free()
    bmesh.ops.delete(bm, geom=[q for q in bm.verts if not q.link_faces], context='VERTS')
    out = fine([Part(bm, mat, None, 80.)]); a, b = w/2, d/2
    top = lambda x, z: (x, high*.95 if abs(x) < a*.6 and abs(z) < b*.6 else 0., z); k = [(-a, 0, b), (a, 0, b), (a, 0, -b), (-a, 0, -b)]; t = [(x*.45, high, z*.45) for x, _, z in k]
    out += [_part([[k[i], k[(i+1) % 4], t[(i+1) % 4], t[i]] for i in range(4)]+[t], mat if ":" in mat else mat, None, 80.)]
    return moved(out, *at)

# ---- on the pavement

@prop
def bench():
    """A street bench: seven slats over two cast ends, a low back. Its front is at z = 0."""
    out = []
    for i in range(4): out.append(box((1.86, .03, .085), (0, .44, -.10-.105*i), BARK, bevel=.008, segments=1))
    for i in range(3): out.append(box((1.86, .085, .028), (0, .56+.11*i, -.50-.035*i), BARK, bevel=.008, segments=1))
    for x in (-.74, .74):
        out.append(slab([(-.58, .42), (-.54, -.12), (-.44, -.12), (-.42, .34), (-.14, .34), (-.12, -.12), (-.02, -.12), (-.05, .42), (-.44, .42), (-.545, .86), (-.60, .85), (-.52, .42)][::-1], .05, IRON, bevel=.006, segments=1, plane="zy").move(x=x))
        out += fine([box((.05, .03, .46), (x, .62, -.28), IRON, bevel=.008, segments=1), cyl((x, .42, -.08), (x, .62, -.08), .014, IRON, sides=8, bevel=0)])
    return out

def bicycle(paint="enamel:accent", basket=True, seed=0):
    """A town bicycle along x, its front wheel at +x, standing on its wheels at z = 0."""
    R, xr, xf = .335, -.52, .53; out = []; tyre, rim = "felt#26272a", GALV; bb, seat, head, fork = (-.08, .29, 0), (-.20, .80, 0), (.33, .80, 0), (.36, .66, 0)
    for x in (xr, xf):
        out += [hoop((x, R, 0), R-.018, .018, tyre, Z, 26, 5, (11, 3))]+fine([hoop((x, R, 0), R-.044, .008, rim, Z, 22, 4, None), rod((x, R, -.035), (x, R, .035), .022, rim, 8, mid=0, caps=True)])
        faces = []
        for i in range(14):
            a = math.tau*i/14; s = .022 if i % 2 else -.022; u = Vector((math.cos(a), math.sin(a), 0)); t = Vector((-u.y, u.x, 0))*.0016; p, q = Vector((x, R, s))+u*.015, Vector((x, R, 0))+u*(R-.045); faces += [[p-t, p+t, q+t, q-t], [q-t, q+t, p+t, p-t]]
        out += fine([_part([[tuple(c) for c in f] for f in faces], rim)])
    bars_ = [(bb, (.35, .70, 0), .017), ((-.17, .68, 0), (.34, .76, 0), .014), (bb, seat, .015), ((xr, R, .045), (-.17, .68, .012), .008), ((xr, R, -.045), (-.17, .68, -.012), .008), ((xr, R, .045), bb, .010), ((xr, R, -.045), bb, .010), (head, fork, .019), (fork, (xf, R, .045), .011), (fork, (xf, R, -.045), .011)]
    out += [rod(a, b, r, paint, 7, mid=3 if r > .012 else 0) for a, b, r in bars_]
    out += coarse(rod((xr, R, 0), (-.17, .68, 0), .010, paint, 3, mid=0), rod((xr, R, 0), bb, .010, paint, 3, mid=0), rod(fork, (xf, R, 0), .012, paint, 3, mid=0))
    out += [box((.24, .055, .15), (-.23, .86, 0), "joinery#4a3022", bevel=.03, segments=2), rod(seat, (-.215, .84, 0), .012, rim, 6, mid=0)]
    out += [tube(bend([(.16, 1.0, .27), (.30, 1.02, .22), (.345, .98, .05), (.345, .98, -.05), (.30, 1.02, -.22), (.16, 1.0, -.27)], .05, 3), .011, rim, 6, skip=5), rod(head, (.345, .98, 0), .012, rim, 6, mid=3)]
    out += fine([rod((.12, .998, s*.283), (.235, 1.011, s*.243), .017, "felt#3a2a20", 7, mid=0, caps=True) for s in (-1, 1)])
    # Mudguards, the chain's case, pedals and a stand.
    for x, a0, a1 in ((xr, 20, 190), (xf, 40, 175)):
        pts = [(x+(R+.022)*math.cos(math.radians(a0+(a1-a0)*i/9)), R+(R+.022)*math.sin(math.radians(a0+(a1-a0)*i/9))) for i in range(10)]
        out += fine([_part([f for (p, q), (s, t) in zip(pts, pts[1:]) for f in ([(p, q, .026), (p, q, -.026), (s, t, -.026), (s, t, .026)], [(s, t-.003, .026), (s, t-.003, -.026), (p, q-.003, -.026), (p, q-.003, .026)])], paint, None, 80.)])
    out += fine([slab([(-.56, .30), (-.06, .22), (.02, .29), (-.06, .36), (-.54, .37)], .02, paint, bevel=0, plane="xy").move(z=.055), box((.10, .02, .07), (.08, .36, .10), "felt#26272a", bevel=0), box((.10, .02, .07), (-.24, .22, -.10), "felt#26272a", bevel=0), rod((-.08, .29, .06), (.08, .36, .07), .009, rim, 5, mid=0), rod((-.08, .29, -.06), (-.24, .22, -.07), .009, rim, 5, mid=0), rod((-.20, .30, -.03), (-.26, .02, -.14), .009, rim, 5, mid=0), box((.03, .05, .05), (.40, .86, 0), "steel", bevel=.01, segments=1), box((.02, .04, .04), (-.40, .66, 0), "enamel#a01c18", bevel=0)])
    if basket:
        b = [(.40, .74), (.62, .74), (.66, .94), (.38, .94)]; o = [(x, y, s) for s in (-.15, .15) for x, y in b]
        f = [[(b[0][0], b[0][1], .13), (b[1][0], b[1][1], .13), (b[2][0], b[2][1], .17), (b[3][0], b[3][1], .17)], [(b[1][0], b[1][1], -.13), (b[0][0], b[0][1], -.13), (b[3][0], b[3][1], -.17), (b[2][0], b[2][1], -.17)], [(b[1][0], b[1][1], .13), (b[1][0], b[1][1], -.13), (b[2][0], b[2][1], -.17), (b[2][0], b[2][1], .17)], [(b[0][0], b[0][1], -.13), (b[0][0], b[0][1], .13), (b[3][0], b[3][1], .17), (b[3][0], b[3][1], -.17)], [(b[0][0], b[0][1], -.13), (b[1][0], b[1][1], -.13), (b[1][0], b[1][1], .13), (b[0][0], b[0][1], .13)][::-1]]
        out += both(f, "boards#a8824e")+fine([tube([(.38, .945, .17), (.66, .945, .17), (.66, .945, -.17), (.38, .945, -.17)], .009, "boards#8f6c3e", 5, True, 0)])
    return out

@prop
def bike_rack():
    """Three hoops of tube in the pavement and two bicycles locked to them. They stand across the kerb."""
    out = []
    for x in (-.80, 0, .80): out += [tube(bend([(x, -.25, -.50), (x, .80, -.50), (x, .80, -1.25), (x, -.25, -1.25)], .16, 4), .024, "steel#8f979b", 8, skip=3)]+fine([turned([(.05, 0), (.05, .008), (.03, .012)], "steel#8f979b", 10, at=(x, 0, z)) for z in (-.50, -1.25)])
    a = moved(bicycle(), 0, 0, 0, -90); b = moved(bicycle("enamel#d9d4c6", False), 0, 0, 0, 90)
    for p in flat(a): p.turn(5, Z).move(-.68, 0, -.88)
    for p in flat(b): p.turn(-5, Z).move(.68, 0, -.90)
    return out+a+b

@prop
def bike():
    """One left leaning against a pillar."""
    out = bicycle()
    for p in flat(out): p.turn(-9, X).move(0, 0, -.20)
    return out

@prop
def bin():
    """A litter bin of iron staves with a brass band and a lid."""
    out = [turned([(.0, .06), (.21, .06), (.225, .12), (.225, .78), (.0, .78)], "enamel#1f2a27", 18, 8, (0, 0, -.28))]
    out += fine([box((.045, .70, .014), (0, .46, .234), "enamel#23443b", bevel=.004, segments=1).turn(360*i/16).move(z=-.28) for i in range(16)])
    out += [turned([(.245, .80), (.25, .84), (.24, .87), (.10, .87)], "enamel#23443b", 20, 8, (0, 0, -.28)), turned([(.26, 1.10), (.25, 1.13), (.15, 1.19), (.05, 1.22), (0, 1.23)], "enamel#23443b", 20, 8, (0, 0, -.28)), dish([(0, 1.095), (.26, 1.10)], "enamel#1f2a27", 12, True).move(0, 0, -.28)]
    out += [rod((.20*math.cos(a), .86, -.28+.20*math.sin(a)), (.20*math.cos(a), 1.11, -.28+.20*math.sin(a)), .013, "enamel#23443b", 6, mid=3) for a in (.8, 2.4, 3.9, 5.5)]
    out += fine([turned([(.238, .66), (.244, .665), (.244, .695), (.238, .70)], BRASS, 20, at=(0, 0, -.28)), turned([(.235, .10), (.25, .11), (.25, .15), (.235, .16)], "enamel#23443b", 20, at=(0, 0, -.28))])
    return out+[turned([(.17, -.2), (.17, .02), (.13, .07)], "enamel#1f2a27", 14, 6, (0, 0, -.28))]

@prop
def planter():
    """A square tub of cast stone, planted for the season round a clipped ball."""
    out = [_part([[(a[0]*w0, y0, a[1]*w0-.46), (b[0]*w0, y0, b[1]*w0-.46), (b[0]*w1, y1, b[1]*w1-.46), (a[0]*w1, y1, a[1]*w1-.46)] for (w0, y0), (w1, y1) in zip([(.36, -.2), (.36, .06), (.33, .10), (.42, .50), (.46, .52), (.46, .60), (.39, .60)], [(.36, .06), (.33, .10), (.42, .50), (.46, .52), (.46, .60), (.39, .60), (.39, .54)]) for a, b in zip([(-1, 1), (1, 1), (1, -1), (-1, -1)], [(1, 1), (1, -1), (-1, -1), (-1, 1)])]+[[(-.39, .54, -.07), (.39, .54, -.07), (.39, .54, -.85), (-.39, .54, -.85)]], "ashlar#c2b9a6")]
    out += bush((0, .92, -.46), .30, LEAF3, .95, 90, .055, 3)+[rod((0, .5, -.46), (0, .75, -.46), .03, BARK, 6)]
    for i in range(12):
        a = math.tau*i/12; k = .31 if i % 3 else .40; x, z = max(-.33, min(.33, k*1.15*math.cos(a))), max(-.33, min(.33, k*1.15*math.sin(a)))
        out += [with_mid(blob((x, .62, z-.46), .10, LEAF2, .9, 1), blob((x, .62, z-.46), .10, [LEAF2, BLOOMS[1], BLOOMS[0]][i % 3], .9, 0)) if i % 2 == 0 else fine(blob((x, .61, z-.46), .09, LEAF, .9, 1)), blossoms((x, .62, z-.46), .10, 7, [BLOOMS[0], BLOOMS[1], BLOOMS[3]][i % 3], .9, .032, i, -.1), leafy((x, .62, z-.46), .10, 5, LEAF2, .9, .05, i)]
    out += fine([box((.5, .22, .02), (0, .32, -.075), "ashlar#b3aa97", bevel=.01, segments=1).turn(-13, X, (0, .32, -.075)).move(z=.01)])
    return out

@prop
def trough():
    """A long timber trough of grasses and lavender, for wider pavements."""
    out = [box((1.90, .50, .54), (0, .25, -.30), "boards#6e5640", bevel=0)]
    out += fine(slats(-.97, .97, .03, .52, -.022, 4, BARK, .012, .02)+slats(-.97, .97, .03, .52, -.578, 4, BARK, .012, .02)+[box((.02, .48, .56), (s*.965, .27, -.30), BARK, bevel=0) for s in (-1, 1)]+[box((.07, .56, .07), (s*.95, .26, z), "enamel#33383b", bevel=.006, segments=1) for s in (-1, 1) for z in (-.03, -.57)])
    w = random.Random(4); faces = []; tips = []
    for i in range(130):
        x, z = w.uniform(-.88, .88), w.uniform(-.50, -.10); a = w.uniform(0, math.tau); lean = Vector((math.cos(a), 0, math.sin(a)))*w.uniform(.05, .20); h = w.uniform(.28, .55); p = Vector((x, .48, z)); t = Vector((-math.sin(a), 0, math.cos(a)))*.009
        mid, top = p+Y*h*.6+lean*.35, p+Y*h+lean; faces += [[p-t, p+t, mid+t, mid-t], [mid-t, mid+t, top], [mid-t, mid+t, p+t, p-t], [top, mid+t, mid-t]]
        if i % 3 == 0: tips += [[top-Y*.10-t*1.2, top-Y*.10+t*1.2, top+Y*.03], [top+Y*.03, top-Y*.10+t*1.2, top-Y*.10-t*1.2]]
    out += fine([_part([[tuple(c) for c in f] for f in faces], "leaves#8a9a5c", None, 10.), _part([[tuple(c) for c in f] for f in tips], BLOOMS[4], None, 10.)])
    for i in range(4): out += [with_mid(blob((-.66+.44*i, .56, -.30), .24, LEAF if i % 2 else LEAF2, .8, 1), blob((-.66+.44*i, .60, -.30), .27, "leaves#7d8a5c" if i % 2 else LEAF2, 1., 0))]
    return out

@prop
def bollards():
    """Four cast posts in a row that keep cars off."""
    prof = [(.095, -.2), (.095, .06), (.075, .10), (.065, .14), (.055, .70), (.075, .72), (.075, .76), (.050, .78), (.070, .84), (.060, .90), (.03, .935), (0, .94)]
    return [turned(prof, IRON, 14, 6, (x, 0, -.10)) for x in (-2.25, -.75, .75, 2.25)]+[fine(turned([(.0765, .725), (.079, .74), (.0765, .755)], "steel#d8d4c8", 14, at=(x, 0, -.10))) for x in (-2.25, -.75, .75, 2.25)]

@prop
def post_box():
    """A pillar box, in the island's blue."""
    c = "enamel#24507a"; z = -.27
    out = [turned([(.27, -.2), (.27, .10), (.235, .13), (.225, .16), (.225, 1.22), (.25, 1.25), (.265, 1.28), (.265, 1.33), (.24, 1.36), (.12, 1.42), (0, 1.44)], c, 24, 10, (0, 0, z)), turned([(.272, -.1), (.272, .10)], "enamel#20262a", 24, 10, (0, 0, z))]
    out += [box((.22, .034, .03), (0, 1.10, z+.222), "enamel#101214", bevel=.004, segments=1)]+fine([box((.28, .018, .05), (0, 1.128, z+.232), c, bevel=.004, segments=1), box((.27, .60, .02), (0, .62, z+.219), c, bevel=.006, segments=1), box((.17, .13, .008), (0, .78, z+.232), "enamel#e9e5da", bevel=.002, segments=1), cyl((.10, .56, z+.225), (.10, .56, z+.240), .014, BRASS, sides=10)])
    out += fine([sign("Post Office", -.105, .105, .98, 1.03, z+.236, c), sign("star", -.05, .05, .46, .56, z+.234, c)]+[box((.12, .008, .004), (0, .81-.022*i, z+.237), "enamel#5b6064", bevel=0) for i in range(4)])
    return out

STREETS = ["Perigee Street", "Harbour Street", "Solstice Street", "Tidewater Street", "Lantern Street", "Equinox Street", "Saltmarsh Lane", "Foxglove Lane", "Gannet Lane", "Orchard Lane", "Meridian Lane", "Chandler's Lane"]
def _name(k):
    # A cast post with the street's name on a plate, to be read from either side.
    def make():
        words = STREETS[k].upper(); W = .115*len(words)*.62+.16; z = -.05
        out = [turned([(.055, -.25), (.055, .30), (.036, .36), (.034, 2.22), (.05, 2.24), (.05, 2.28), (.032, 2.30), (.032, 2.325), (0, 2.325)], IRON, 10, 5, (0, 0, z)), fine(turned([(.016, 2.515), (.030, 2.55), (.026, 2.59), (0, 2.61)], IRON, 8, 0, (0, 0, z))), box((W, .20, .03), (0, 2.42, z), "enamel#1d4f49", bevel=.006, segments=1)]
        out += fine([ring(-W/2+.012, W/2-.012, 2.332, 2.508, z+.0165, .007, "enamel#e9e5da"), ring(-W/2+.012, W/2-.012, 2.332, 2.508, z+.0165, .007, "enamel#e9e5da").turn(180, Y, (0, 0, z))])
        return out+letters(words, .085, "enamel#e9e5da", (0, 2.392, z+.0175), .035)
    return make
for k in range(len(STREETS)): PROPS["name_%d" % k] = _name(k)

@prop
def drink():
    """A granite drinking fountain: a bowl with a low bubbler, and one near the ground for dogs."""
    z = -.30; out = [turned([(.26, -.2), (.26, .08), (.20, .12), (.15, .20), (.135, .55), (.16, .68), (.27, .78), (.30, .82), (.30, .88), (.27, .90), (.24, .87), (.10, .83), (0, .825)], "granite#9b968c", 24, 9, (0, 0, z)), dish([(.235, .866), (0, .866)], "glass", 14).move(0, 0, z)]
    out += fine([tube(bend([(0, .82, z-.22), (0, 1.0, z-.22), (0, 1.02, z-.10), (0, .97, z-.07)], .05, 4), .013, BRASS, 8, mid=0), cyl((.0, .88, z-.22), (0, .91, z-.22), .024, BRASS, sides=12), box((.05, .012, .02), (.03, .985, z-.22), BRASS, bevel=.003, segments=1)])
    out += [turned([(0, .10), (.12, .10), (.16, .14), (.16, .17), (.14, .17), (.12, .145), (0, .14)], "granite#9b968c", 16, 7, (.0, 0, z+.24-.10))]
    return out

def chair(mat="enamel:accent", slat=BARK):
    """A folding garden chair looking along +z."""
    out = [rod((s*.20, 0, .20), (s*.20, .84, -.20), .010, mat, 6, mid=3) for s in (-1, 1)]+[rod((s*.18, 0, -.20), (s*.18, .45, .20), .010, mat, 6, mid=3) for s in (-1, 1)]
    out += fine([box((.40, .018, .055), (0, .455, .17-.072*i), slat, bevel=.004, segments=1) for i in range(6)]+[box((.42, .07, .016), (0, .66+.10*i, -.118-.048*i), slat, bevel=.004, segments=1).turn(-24, X, (0, .66+.10*i, -.118-.048*i)) for i in range(2)]+[rod((-.18, .10, -.115), (.18, .10, -.115), .008, mat, 5, mid=0), rod((-.20, .20, .11), (.20, .20, .11), .008, mat, 5, mid=0)])
    out += coarse(_part([[(-.20, .455, .20), (.20, .455, .20), (.20, .455, -.22), (-.20, .455, -.22)], [(-.20, .455, -.22), (.20, .455, -.22), (.20, .455, .20), (-.20, .455, .20)], [(-.20, .62, -.10), (.20, .62, -.10), (.20, .82, -.19), (-.20, .82, -.19)], [(-.20, .82, -.19), (.20, .82, -.19), (.20, .62, -.10), (-.20, .62, -.10)]], slat))
    return out

def parasol(at, R=1.25, y=2.12, stripes=("render:accent", "render#ece7da"), n=8):
    x, _, z = at; top = Vector((x, y+.46, z)); parts = {m: [] for m in stripes}; ribs = []
    for i in range(n):
        a, b = math.tau*(i+.5)/n, math.tau*(i+1.5)/n; p, q = [Vector((x+R*math.cos(t), y, z+R*math.sin(t))) for t in (a, b)]; f = parts[stripes[i % len(stripes)]]; mp, mq = p.lerp(top, .5)+Y*.03, q.lerp(top, .5)+Y*.03
        for quad_ in ([q, p, mp, mq], [mq, mp, top]): f += [[tuple(c) for c in quad_], [tuple(c-Y*.012) for c in reversed(quad_)]]
        dp, dq = p-Y*.15, q-Y*.15; m_ = p.lerp(q, .5)-Y*.19; f += [[tuple(c) for c in (dp, p, q, dq, m_)], [tuple(c*.997+Vector((x, 0, z))*.003) for c in (m_, dq, q, p, dp)]]
        ribs.append(rod(p-Y*.02, top-Y*.03, .007, BARK, 4, mid=0))
    return [_part(f, m, None, 25.) for m, f in parts.items()]+[rod((x, 0, z), (x, y+.56, z), .021, BARK, 8, mid=4), fine(ribs), fine(turned([(.03, y+.44), (.04, y+.48), (.03, y+.54), (.012, y+.62), (0, y+.63)], BARK, 8, at=(x, 0, z))), turned([(.26, -.05), (.26, .04), (.22, .07), (.05, .08), (.04, .28), (.02, .29)], IRON, 16, 8, (x, 0, z))]

def cup(x, y, z): return fine([lathe([(.0, .004), (.055, .010), (.058, .014)], "enamel#efece4", 10).move(x, y, z), lathe([(.018, .008), (.030, .020), (.036, .055), (.032, .055), (.026, .046), (0, .046)], "enamel#efece4", 10).move(x, y, z), lathe([(.030, .048), (0, .048)], "enamel#3a2216", 8).move(x, y, z)])

def cafe_table(r=.34, top="enamel#e6e0d2"):
    return [turned([(0, .72), (r, .72), (r+.006, .73), (r, .745), (0, .745)], top, 22, 9), rod((0, .02, 0), (0, .72, 0), .022, IRON, 8), turned([(.21, -.02), (.21, .02), (.05, .06), (.025, .12)], IRON, 14, 6)]+fine([hoop((0, .725, 0), r+.004, .008, BRASS, Y, 22, 4, None)])

@prop
def cafe():
    """A table for two under a parasol, coffee on it, along the kerb."""
    z = -.80; out = moved(cafe_table(), 0, 0, z)+parasol((.0, 0, z-.001), 1.18)
    out += moved(chair(), -.62, 0, z+.03, 82)+moved(chair(), .64, 0, z-.02, -98)
    out += cup(-.15, .745, z+.10)+cup(.16, .745, z-.08)+fine([lathe([(.03, 0), (.036, .05), (.028, .09)], "enamel#efece4", 10).move(.02, .745, z-.19), blob((.02, .86, z-.19), .045, LEAF2, 1., 1), blossoms((.02, .86, z-.19), .05, 5, BLOOMS[2], 1., .022, 1), box((.13, .004, .19), (.10, .748, z+.17), "render#efe9da", bevel=0).turn(20)])
    return out

@prop
def board():
    """A sandwich board with the shop's own name and trade on it."""
    out = []
    for s in (1, -1):
        leaf = [box((.56, .98, .022), (0, .49, 0), "joinery#1c2220", bevel=0), *[box((.05, 1.02, .034), (x, .50, 0), "joinery:accent", bevel=.005, segments=1) for x in (-.29, .29)], *[box((.56, .055, .034), (0, y, 0), "joinery:accent", bevel=.005, segments=1) for y in (.09, .985)]]
        leaf += [sign("shop", -.25, .25, .80, .87, .0165, "joinery#1c2220"), sign("trade", -.15, .15, .46, .76, .0165, "joinery#1c2220")]+fine([box((w, .012, .002), (0, .38-.055*i, .0165), "render#d8d2bf", bevel=0) for i, w in enumerate((.30, .36, .22, .32))])
        for p in flat(leaf): p.turn(-12, X, (0, 1.0, 0))
        out += moved(leaf, 0, 0, 0, 0 if s > 0 else 180)
    return moved(out, 0, 0, -.24)

def stand(w=1.15, d=.48):
    """A stepped stand on trestles, for what a shop puts out."""
    m = "joinery:accent"; out = [box((w, .03, d*.52), (0, .46, -d*.27), "boards#9a7b55", bevel=0), box((w, .03, d*.48), (0, .74, -d*.75), "boards#9a7b55", bevel=0), box((w, .24, .02), (0, .60, -d*.51), m, bevel=0), box((w, .44, .02), (0, .22, -.02), m, bevel=0)]
    out += [box((.04, .74, d), (s*(w/2-.02), .36, -d/2), m, bevel=0) for s in (-1, 1)]
    return out

@prop
def crates():
    """What the grocer has put out: fruit in crates on a stepped stand, a sack and a price on each."""
    out = stand(); g = random.Random(3)
    for j, (y, z) in enumerate(((.475, -.13), (.755, -.36))):
        for i in range(3):
            x = -.37+.37*i; out += [q for q in crate((x, y, z), .34, .14, .23)]+heap((x, y+.10, z), .30, .19, FRUIT[(i*2+j*3) % 6], .034 if (i+j) % 2 else .042, .07, i+j*5)
            out += fine([box((.09, .06, .004), (x+.02, y+.25, z+.09), "render#efe9da", bevel=0), box((.05, .010, .002), (x+.02, y+.255, z+.0935), "render#3a3a38", bevel=0), rod((x+.02, y+.12, z+.09), (x+.02, y+.22, z+.088), .003, BARK, 4, mid=0)])
    return out

@prop
def blooms():
    """The florist's: tin pails of cut flowers on a stepped stand, and more on the ground."""
    out = stand(); k = 0
    for y, z, n in ((.475, -.13, 3), (.755, -.36, 3)):
        for i in range(n): out += pail((-.38+.38*i, y, z), .10, .19, k); k += 1
    return out

def pail(at, r, h, k):
    x, y, z = at; c = BLOOMS[(k*5+1) % 6]; out = [turned([(r*.72, 0), (r, h), (r*.9, h), (r*.8, h-.03), (0, h-.03)], "steel#98a0a2", 14, 6, at)]
    out += [with_mid(blob((x, y+h+.10, z), r*1.35, LEAF, 1., 1), blob((x, y+h+.13, z), r*1.5, c.replace("render", "leaves"), .9, 1))]
    return out+[blossoms((x, y+h+.12, z), r*1.45, 26, c, .95, .036, k, -.1), blossoms((x, y+h+.13, z), r*1.5, 8, BLOOMS[(k*5+3) % 6], .95, .028, k+9, .1), leafy((x, y+h+.08, z), r*1.35, 14, LEAF2, 1., .075, k)]

@prop
def books():
    """A barrow of second-hand books: two sloping trays on wheels, with the box to pay into."""
    m = "joinery:accent"; g = random.Random(8); out = []; cloth = ["render#7a2f2a", "render#2f4a5c", "render#b58a3a", "render#3f5a3c", "render#d8ccb0", "render#5a3a52", "render#a85a34", "render#2a2f38"]
    out += [box((1.24, .05, .52), (0, .62, -.27), m, bevel=.008, segments=1), box((1.24, .22, .03), (0, .73, -.02), m, bevel=0), box((1.24, .46, .03), (0, .85, -.52), m, bevel=0)]+[box((.03, .34, .52), (s*.61, .78, -.27), m, bevel=0) for s in (-1, 1)]
    for y, z in ((.65, -.13), (.78, -.38)):
        x = -.58; k = 0; out += [coarse(box((1.16, .20, .16), (0, y+.10, z), cloth[4], bevel=0))]
        while x < .56:
            w = g.uniform(.018, .045); h = g.uniform(.16, .23); out += fine([box((w-.002, h, .14), (x+w/2, y+h/2, z), g.choice(cloth), bevel=0)]+([box((w-.012, h-.012, .13), (x+w/2, y+h/2+.004, z), "render#e6dcc2", bevel=0)] if k % 3 == 0 else [])); x += w; k += 1
    for s in (-1, 1): out += [hoop((s*.40, .24, .0-.03), .22, .018, IRON, Z, 20, 5, (9, 3)), rod((s*.40, .24, -.03), (s*.40, .24, -.50), .016, IRON, 6, mid=3), hoop((s*.40, .24, -.50), .22, .018, IRON, Z, 20, 5, None), rod((s*.40, .24, -.27), (s*.40, .60, -.27), .022, IRON, 6, mid=3)]+fine([rod((s*.40, .24, z), (s*.40+.21*math.cos(a), .24+.21*math.sin(a), z), .008, IRON, 4, mid=0) for a in [math.tau*i/8 for i in range(8)] for z in (-.03, -.50)])
    return out+[sign("trade", -.12, .12, .865, 1.06, -.50, "joinery:accent")]+fine([box((.12, .09, .09), (.50, .885, -.10), "enamel#7a2f2a", bevel=.006, segments=1)])

@prop
def grille():
    """The iron grating round the foot of a tree, with room for it to grow. The tree is at 0."""
    m = "enamel#4a4a47"; R = .62; out = [lying([[(-R, .002, R), (R, .002, R), (R, .002, -R), (-R, .002, -R)]], "felt#3a2f26")]
    out += [box((2*R, .03, .05), (0, .006, s*(R-.025)), "granite#8d877b", bevel=0) for s in (-1, 1)]+[box((.05, .03, 2*R-.1), (s*(R-.025), .006, 0), "granite#8d877b", bevel=0) for s in (-1, 1)]
    faces = []
    for i in range(40):
        a = math.tau*i/40; u = Vector((math.cos(a), 0, math.sin(a))); t = Vector((-u.z, 0, u.x))*.010; far = min((R-.05)/max(abs(u.x), abs(u.z)), .80); p, q = u*.26+Y*.014, u*far+Y*.014; faces.append([tuple(c) for c in (p-t, p+t, q+t, q-t)])
    return out+fine(lying(faces, m), annulus(.24, .275, 24, .016, m), annulus(.40, .425, 28, .016, m), annulus(.545, .57, 32, .016, m))+coarse(lying([[(-.57, .012, .57), (.57, .012, .57), (.57, .012, -.57), (-.57, .012, -.57)]], "enamel#413f3a"))

@prop
def kiosk():
    """A poster column with a crown of copper. What it tells of is by its emblems: what plays, what is shown."""
    out = [turned([(.74, -.3), (.74, .22), (.70, .26), (.66, .30), (.62, .34)], "granite#8a8782", 28, 12, (0, 0, -.74)), turned([(.60, .34), (.60, 2.62)], "render#d9d2c0", 28, 12, (0, 0, -.74)), turned([(.62, 2.60), (.68, 2.64), (.68, 2.80), (.78, 2.86), (.80, 2.92), (.76, 2.95)], "enamel#1d4f49", 28, 12, (0, 0, -.74)), turned([(.76, 2.95), (.66, 3.10), (.44, 3.30), (.24, 3.42), (.10, 3.50), (.10, 3.58), (.05, 3.62), (.08, 3.70), (0, 3.80)], "render#7fa592", 24, 10, (0, 0, -.74))]
    g = random.Random(2); looks = [("moon", "render#22304a"), ("note", "render#8a3230"), ("star", "render#d08a2c"), ("flower", "render#4a6a4a"), ("cup", "render#d8cba8"), ("book", "render#6a4a6a"), ("bicycle", "render#c9c2ae"), ("leaf", "render#2f5a5a")]
    for i, (what, paper) in enumerate(looks):
        a = 360/8*i+8; w = .40; y0 = .62+(i % 3)*.10; h = .92-.18*(i % 2)
        # A sheet follows the column in three bends.
        bend_ = [(-w/2+w*j/3) for j in range(4)]; at = lambda s, y: (.606*math.sin(s/.60), y, .606*math.cos(s/.60))
        sheet_ = [_part([[at(p, y0), at(q, y0), at(q, y0+h), at(p, y0+h)] for p, q in zip(bend_, bend_[1:])], paper, X, 80.), fine(sign(what, -.13, .13, y0+h-.40, y0+h-.10, .612, paper)), fine([_part([[(-wd/2, y0+.10+.07*j, .612), (wd/2, y0+.10+.07*j, .612), (wd/2, y0+.125+.07*j, .612), (-wd/2, y0+.125+.07*j, .612)]], "render#efe9da" if paper not in ("render#d8cba8", "render#c9c2ae") else "render#2f3438") for j, wd in enumerate((.18, .24, .12, .22)[:3 if h < .8 else 4])])]
        out += moved(sheet_, 0, 0, 0, a) and [q.move(0, 0, -.74) for q in flat(sheet_)]
        if i % 2 == 0:
            up = [_part([[at(p, 1.72), at(q, 1.72), at(q, 2.42), at(p, 2.42)] for p, q in zip(bend_, bend_[1:])], looks[(i+3) % 8][1], X, 80.), fine(sign(looks[(i+3) % 8][0], -.12, .12, 2.06, 2.34, .612, looks[(i+3) % 8][1]))]
            out += [q.move(0, 0, -.74) for q in flat(moved(up, 0, 0, 0, a+14))]
    out += fine([turned([(.605, .56), (.62, .57), (.62, .59), (.605, .60)], BRASS, 28, at=(0, 0, -.74)), turned([(.605, 2.50), (.62, 2.51), (.62, 2.53), (.605, 2.54)], BRASS, 28, at=(0, 0, -.74))])
    return out

@prop
def notice():
    """The neighbourhood's notice board under a shingled roof, with slips of paper pinned to it."""
    out = [box((.09, 2.35, .09), (s*.72, .95, -.30), BARK, bevel=.01, segments=1) for s in (-1, 1)]+[box((1.36, .95, .05), (0, 1.42, -.30), "boards#7a5c3e", bevel=0), box((1.24, .83, .012), (0, 1.42, -.268), "felt#b08a5c", bevel=0)]
    out += slope((-.95, 2.02, .06), (.95, 2.02, .06), (.95, 2.32, -.30), (-.95, 2.32, -.30), "slate", .03, BARK)+slope((.95, 2.02, -.66), (-.95, 2.02, -.66), (-.95, 2.32, -.30), (.95, 2.32, -.30), "slate", .03, BARK)
    out += fine([box((1.46, .07, .07), (0, y, -.30), BARK, bevel=.008, segments=1) for y in (.93, 1.92)]+[rod((s*.68, 1.80, -.30), (s*.68, 2.02, -.06), .025, BARK, 5, mid=0) for s in (-1, 1)])
    g = random.Random(5); papers = ["render#efe9da", "render#e6cf8a", "render#a9c4b4", "render#e4b3a2", "render#efe9da", "render#c8d3e0"]
    for i in range(12):
        x, y = -.50+.20*(i % 6)+g.uniform(-.03, .03), 1.62-.36*(i//6)+g.uniform(-.05, .05); w, h = g.uniform(.12, .17), g.uniform(.15, .24); t = g.uniform(-6, 6); c = papers[(i*5) % 6]
        slip = [box((w, h, .003), (0, 0, 0), c, bevel=0)]+fine([box((w*k, .008, .002), (0, h*.25-.026*j, .003), "render#4a4e52", bevel=0) for j, k in enumerate((.7, .5, .72, .4))]+[box((.012, .012, .008), (0, h/2-.015, .004), "enamel#a8322c", bevel=0)])
        if i == 3 or i == 8: slip += fine(sign(["bicycle", "leaf"][i == 8], -.05, .05, -.06, .03, .005, c))
        for p in slip: p.turn(t, Z)
        out += moved(slip, x, y, -.259)
    return out


# ---- before and behind the houses

STONE = "ashlar#b7ae9c"
def railing(x0, x1, z=-.11, high=.86, every=.14, plinth=.24, ends=(1, 1), turn=0., at=(0, 0, 0)):
    """Iron spears on a low stone wall, from x0 to x1."""
    out = [box((x1-x0, plinth+.35, .20), ((x0+x1)/2, plinth/2-.175, z), STONE, bevel=0)]+fine([box((x1-x0+.02, .05, .25), ((x0+x1)/2, plinth+.01, z), STONE, bevel=.012, segments=1)])
    top = plinth+high; out += [box((x1-x0, .022, .032), ((x0+x1)/2, y, z), IRON, bevel=0) for y in (plinth+.10, top-.10)]
    n = max(1, round((x1-x0)/every)); at_ = [x0+(x1-x0)*i/n for i in range(n+1)]
    out += fine([rod((x, plinth, z), (x, top-.03, z), .009, IRON, 3, mid=0) for x in at_[1:-1]]+[rod((x, top-.03, z), (x, top+.05, z), .019, IRON, 3, .001, mid=0) for x in at_[1:-1]])
    out += coarse([rod((x, plinth, z), (x, top, z), .012, IRON, 3, mid=0) for x in at_[1:-1:3]])
    out += [box((.04, top+.02, .04), (x, (top+.02)/2, z), IRON, bevel=0) for x, k in ((x0+.02, ends[0]), (x1-.02, ends[1])) if k]+fine([turned([(0, .08), (.030, .05), (.034, .03), (.02, 0)][::-1], IRON, 8, at=(x, top+.02, z)) for x, k in ((x0+.02, ends[0]), (x1-.02, ends[1])) if k])
    return moved(out, *at, turn)

def iron_gate(w, high=1.02, open_=86.):
    """A leaf hung at x = 0 and folded right back, so that the way in is as wide as a door."""
    out = [box((.03, high, .03), (x, high/2+.06, 0), "enamel:accent", bevel=0) for x in (.02, w-.02)]+[box((w, .025, .025), (w/2, y, 0), "enamel:accent", bevel=0) for y in (.12, high*.55, high)]
    out += fine([rod((w*i/7, .12, 0), (w*i/7, high+.06*math.sin(math.pi*i/7), 0), .007, "enamel:accent", 4, mid=0) for i in range(1, 7)]+[hoop((w/2, high*.78, 0), .085, .008, "enamel:accent", Z, 14, 4, None), box((.06, .02, .05), (w-.04, high*.6, .02), BRASS, bevel=0)])
    return moved(out, 0, 0, 0, open_)

def flags(x, z0, z1, w=1.1, seed=0, step=.56, mat="ashlar#b9b0a0"):
    """A path of stone flags."""
    g = random.Random(seed); n = max(1, round(abs(z1-z0)/step)); out = []
    for i in range(n):
        a, b = z0+(z1-z0)*i/n, z0+(z1-z0)*(i+1)/n; k = g.uniform(.38, .62)
        for lo, hi in ((0, k), (k, 1)): out += fine(box((w*(hi-lo)-.018, .10, abs(b-a)-.018), (x-w/2+w*(lo+hi)/2, -.032+g.uniform(-.004, .004), (a+b)/2), mat, bevel=.006, segments=1))
    return out+[lying([[(x-w/2, .008, z0), (x+w/2, .008, z0), (x+w/2, .008, z1), (x-w/2, .008, z1)]], "ashlar#8f8778")]

def bed(x0, x1, z0, z1, seed=0, tall=.30, colours=None, every=.42):
    """A flower bed: dug earth, clumps of leaves and what is out."""
    g = random.Random(seed); out = [lying([[(x0, .012, z0), (x1, .012, z0), (x1, .012, z1), (x0, .012, z1)]], "felt#4a3728")]; n = max(1, round((x1-x0)/every))
    for i in range(n):
        x = x0+(x1-x0)*(i+.5)/n; z = (z0+z1)/2+g.uniform(-.25, .25)*abs(z1-z0); r = g.uniform(.6, 1.)*tall; c = (colours or BLOOMS)[(i*3+seed) % len(colours or BLOOMS)]
        out += [with_mid(blob((x, r*.45, z), r*.85, g.choice([LEAF, LEAF2, LEAF3]), .9, 1), blob((x, r*.5, z), r*.95, c.replace("render", "leaves") if i % 2 else LEAF2, .9, 0)), leafy((x, r*.45, z), r*.85, 12, LEAF2, .9, .06, i), blossoms((x, r*.45, z), r*.9, 9, c, .95, .032, i+seed)]
    return out

def _front(houses, width):
    """Before a row of tall houses: railings, a gate and flags to each door's steps, a strip of planting."""
    out = []; doors = [-width/2+7*i+3.5-2.0 for i in range(houses)]; at = -width/2
    for i, x in enumerate(doors):
        out += railing(at, x-.66); at = x+.66
        out += moved(iron_gate(1.16), x-.62, 0, -.16)+flags(x, -.02, -1.62, 1.16, i)
        out += bed(x+.75, x+4.6, -.38, -.95, i+houses, .34)
        out += bush((x-1.05, .30, -.62), .36, LEAF3, .9, 34, .07, i)
        # A tub by the steps, and a bicycle's worth of room left.
        out += pail((x+.82, 0, -1.40), .17, .30, i+2)
    out += railing(at, width/2)
    out += moved(railing(.24, 2.40, 0., ends=(0, 1)), -width/2+.11, 0, 0, 90)
    return out

@prop
def front_row(): return _front(2, 14.)
@prop
def front_one(): return _front(1, 7.)

def pier(x, z, high=1.25, w=.34, mat="brick#8a5240"):
    return [box((w, high+.3, w), (x, high/2-.15, z), mat, bevel=0), box((w+.10, .07, w+.10), (x, high+.03, z), STONE, bevel=.012, segments=1)]+fine(turned([(.07, .0), (.05, .05), (.10, .10), (.13, .18), (.10, .27), (0, .31)], STONE, 12, at=(x, high+.06, z)))

def _semi(drive):
    """Before a pair of houses: a clipped hedge, a gate between brick piers to each, flags to the doors, and the way in for a car to the
    next pair's side: two strips of concrete with grass between."""
    out = hedge_(-4.95, 4.95, .92, .56, -.40, LEAF, .32, 3, n=17)
    for s in (-1, 1):
        out += pier(s*5.16, -.30)+pier(s*6.72, -.30)+moved(iron_gate(1.14, 1.0, 94. if s > 0 else 86.), s*6.53, 0, -.32)+flags(s*5.94, -.10, -5.3, 1.05, 4+s)+bed(s*3.2-1.3, s*3.2+1.3, -3.75, -4.25, 7+s, .205, every=.40)
    if drive:
        for x in (9.18, 10.62): out += [box((.72, .10, 6.6), (x, -.034, -3.3), "concrete#a7a196", bevel=0)]+fine([box((.70, .012, .02), (x, .012, -1.1-1.1*i), "concrete#6f6a61", bevel=0) for i in range(5)])
        out += pier(8.28, -.30, 1.05)+hedge_(7.0, 8.08, .92, .56, -.40, LEAF, .32, 1, n=10)+pier(11.52, -.30, 1.05)+hedge_(11.72, 12.5, .92, .56, -.40, LEAF, .32, 2, n=10)
    return out+moved(hedge_(-1.6, 1.6, .74, .40, 0, LEAF3, .32, 9, n=10), 0, 0, -2.3, 90)

@prop
def front_semi(): return _semi(False)
@prop
def front_pair(): return _semi(True)

@prop
def front_villa():
    """A garden wall of field stone under a coping, with roses over it, a gate, and a drive to the garage."""
    out = []
    for a, b in ((-5.5, -.85), (.85, 5.75), (8.85, 9.25)): out += [box((b-a, 1.02, .30), ((a+b)/2, .21, -.18), "rubble#a89c88", bevel=0), box((b-a+.04, .07, .38), ((a+b)/2, .75, -.18), STONE, bevel=.014, segments=1)]
    for x in (-.86, .86, 5.70, 8.90): out += [box((.42, 1.45, .42), (x, .425, -.20), "rubble#a89c88", bevel=0), box((.52, .09, .52), (x, 1.19, -.20), STONE, bevel=.016, segments=1)]
    out += moved(iron_gate(1.18, 1.0), -.61, 0, -.24)+flags(0, -.05, -3.72, 1.3, 2)
    out += [box((2.7, .10, 6.3), (7.3, -.034, -3.2), "setts#8d887f", bevel=0)]
    g = random.Random(6)
    for i in range(8):
        x = -5.0+i*.62 if i < 6 else 1.6+(i-6)*2.4; r = g.uniform(.26, .42); c = BLOOMS[0] if i % 3 else BLOOMS[3]
        out += [with_mid(blob((x, .55+r*.4, -.52), r, LEAF, .9, 1), blob((x, .55+r*.4, -.52), r, LEAF, .9, 0)), leafy((x, .55+r*.4, -.52), r, 26, LEAF, .9, .07, i), blossoms((x, .55+r*.4, -.52), r, 14, c, .9, .045, i, -.1)]
    return out+bed(1.1, 5.2, -4.55, -5.05, 3, .205)+bed(-5.2, -1.9, -4.55, -5.05, 4, .205)

def pickets(x0, x1, z=-.10, high=.88, mat="joinery#e6e1d6"):
    n = max(1, round((x1-x0)/.125)); w = .075; out = [box((x1-x0, .06, .03), ((x0+x1)/2, y, z-.03), mat, bevel=0) for y in (.24, .66)]
    def pale(x, w, h): return _part([[(x-w/2, .04, z), (x+w/2, .04, z), (x+w/2, h-.07, z), (x, h, z), (x-w/2, h-.07, z)], [(x+w/2, .04, z-.016), (x-w/2, .04, z-.016), (x-w/2, h-.07, z-.016), (x, h, z-.016), (x+w/2, h-.07, z-.016)], [(x+w/2, .04, z), (x+w/2, .04, z-.016), (x+w/2, h-.07, z-.016), (x+w/2, h-.07, z)], [(x-w/2, .04, z-.016), (x-w/2, .04, z), (x-w/2, h-.07, z), (x-w/2, h-.07, z-.016)]], mat, Y)
    out += fine([pale(x0+(x1-x0)*(i+.5)/n, w, high+.02*math.sin(i*1.7)) for i in range(n)])+coarse([pale(x0+(x1-x0)*(i+.5)/(n//3+1), .20, high) for i in range(n//3+1)])
    return out+[box((.09, high+.42, .09), (x, high/2-.13, z-.03), mat, bevel=0) for x in (x0+.05, x1-.05)]

@prop
def front_cottage():
    """A picket fence, an arch of roses over the gate, and the kind of border that is never finished."""
    out = pickets(-4.8, -.72)+pickets(.72, 4.8); w = "joinery#e6e1d6"
    out += [box((.08, 2.35, .08), (s*.66, .95, z), w, bevel=0) for s in (-1, 1) for z in (-.08, -.62)]
    arch_ = [(-.66, 2.06), (-.50, 2.32), (-.20, 2.46), (.20, 2.46), (.50, 2.32), (.66, 2.06)]
    out += [tube([(x, y, z) for x, y in arch_], .032, w, 4, mid=0) for z in (-.08, -.62)]+fine([box((.03, .03, .62), (x, y+.02, -.35), w, bevel=0) for x, y in arch_[1:-1]]+[box((.025, .025, .56), (s*.66, .35+.32*i, -.35), w, bevel=0) for s in (-1, 1) for i in range(5)])
    g = random.Random(9)
    for i in range(11):
        k = i/10; x, y = (-.70, .5+1.5*k*2) if k < .34 else ((.70, 2.0-1.5*(k-.7)*3) if k > .72 else (-.6+1.2*(k-.34)/.38, 2.42)); r = g.uniform(.18, .27)
        out += [with_mid(blob((x, y, -.35), r, LEAF, .9, 1), blob((x, y, -.35), r, LEAF, .9, 0)), leafy((x, y, -.35), r, 24, LEAF2, .9, .06, i), blossoms((x, y, -.35), r, 12, BLOOMS[2] if i % 4 else BLOOMS[3], .9, .045, i, -.6)]
    leaf = pickets(0, 1.12, 0, .80); out += moved(leaf, -.60, 0, -.14, 88)
    for i in range(12): out.append(with_mid(box((g.uniform(.62, .80), .09, .40), (g.uniform(-.05, .05), -.026, -.35-.55*i), "ashlar#b4ab9a", bevel=.02, segments=1).turn(g.uniform(-7, 7), Y, (0, 0, -.35-.55*i)), box((.7, .09, .40), (0, -.026, -.35-.55*i), "ashlar#b4ab9a", bevel=0)))
    return out+bed(-4.6, -.95, -.35, -1.15, 1, .46, every=.46)+bed(.95, 4.6, -.35, -1.15, 5, .46, every=.46)

@prop
def hedge(): return hedge_(-5.7, 5.7, .95, .60, -.32, LEAF, .24, 2, n=34)

@prop
def shed():
    """A garden shed of boards: a door with a hasp, a window, a barrel for the rain and a spade left out."""
    W, D, H = 2.4, 1.8, 1.95; out = []; m = "boards#8b8c78"
    out += [box((W, H+.2, .04), (0, H/2-.1, z), m, bevel=0, grain=X) for z in (-.10, -D-.08)]+[_part([[(x, -.1, -.10), (x, -.1, -D-.08), (x, H, -D-.08), (x, H+.42, -D/2-.09), (x, H, -.10)][::(1 if x > 0 else -1)]], m, Z) for x in (-W/2, W/2)]
    out += slope((-W/2-.12, H-.06, .02), (W/2+.12, H-.06, .02), (W/2+.12, H+.44, -D/2-.09), (-W/2-.12, H+.44, -D/2-.09), "felt#5a5a58", .04, "joinery:trim")+slope((W/2+.12, H-.06, -D-.20), (-W/2-.12, H-.06, -D-.20), (-W/2-.12, H+.44, -D/2-.09), (W/2+.12, H+.44, -D/2-.09), "felt#5a5a58", .04, "joinery:trim")
    out += [box((.80, 1.80, .03), (-.55, .93, -.065), "boards:accent", bevel=0, grain=Y)]+fine([box((.74, .08, .02), (-.55, y, -.045), "joinery:accent", bevel=0) for y in (.30, 1.55)]+[box((.05, 1.95, .03), (x, .95, -.065), "joinery:trim", bevel=0) for x in (-W/2+.02, W/2-.02, -.98, -.12)]+[box((.26, .03, .01), (-.82, y, -.028), IRON, bevel=0) for y in (.30, 1.55)]+[box((.05, .09, .03), (-.22, .95, -.04), IRON, bevel=.004, segments=1)])
    wall = Wall("own", .62, "store", cell=(.62, .56), foot=0, on=(0, 1, 0, 1)); out += [pane(rect(-.31, .31, 0, .56), wall).move(.62, 1.05, -.072)]+bars(.31, .93, 1.05, 1.61, -.055, "joinery:trim", .045, .03, 2, 2)
    out += [turned([(.24, -.05), (.27, .25), (.285, .45), (.27, .70), (.24, .90), (0, .90)], "boards#6f563c", 16, 7, (W/2+.34, 0, -.55))]+fine([hoop((W/2+.34, y, -.55), r, .010, IRON, Y, 16, 4, None) for y, r in ((.18, .262), (.45, .287), (.74, .268))]+[rod((W/2+.06, H-.1, -.10), (W/2+.18, .95, -.50), .025, IRON, 6, mid=0)])
    return out+fine([rod((.10, .30, -.0), (.14, 1.12, -.055), .015, BARK, 6, mid=0), box((.19, .28, .012), (.095, .16, .012), "steel#7d8488", bevel=.004, segments=1).turn(-3, X, (.1, .3, 0)), box((.14, .03, .03), (.142, 1.13, -.055), BARK, bevel=.006, segments=1)])

@prop
def washing():
    """A washing line between two posts, on a good drying day."""
    out = []
    for s in (-1, 1): out += [rod((s*2.7, -.2, -.45), (s*2.7, 1.98, -.45), .035, GALV, 8, mid=4), rod((s*2.7, 1.90, .0), (s*2.7, 1.90, -.90), .022, GALV, 6, mid=3)]
    sag = lambda x: 1.88-.10*(1-(x/2.7)**2)
    for z in (-.02, -.88): out += fine([rod((x0, sag(x0), z), (x0+.9, sag(x0+.9), z), .004, "render#e8e4da", 3, mid=0) for x0 in (-2.7, -1.8, -.9, 0, .9, 1.8)])
    g = random.Random(11)
    def cloth(pts, z, mat, sway):
        """An outline hung by its top edge, blown a little out."""
        f = [(x, y, z+sway*max(0, 1.86-y)**1.5+.012*math.sin(x*21)) for x, y in pts]; return _part([f, [(x, y, q-.006) for x, y, q in reversed(f)]], mat)
    def shirt(x, z, mat, sway): y = sag(x); return cloth([(x-.21, y-.68), (x+.21, y-.68), (x+.21, y-.24), (x+.38, y-.40), (x+.47, y-.30), (x+.24, y-.02), (x+.08, y), (x-.08, y), (x-.24, y-.02), (x-.47, y-.30), (x-.38, y-.40), (x-.21, y-.24)], z, mat, sway)
    def towel(x, w, h, z, mat, sway):
        y0, y1 = sag(x-w/2), sag(x+w/2); k = 4
        pts = lambda i, j: (x-w/2+w*j/3, (y0+(y1-y0)*j/3)-h*i/k, z+sway*(h*i/k)**1.5+.03*math.sin(j*2.1+i*.8+x)*(i/k))
        f = [[pts(i+1, j), pts(i+1, j+1), pts(i, j+1), pts(i, j)] for i in range(k) for j in range(3)]; return _part(f+[[tuple(Vector(p)-Z*.005) for p in reversed(q)] for q in f], mat, None, 80.)
    def trousers(x, z, mat, sway): y = sag(x); return cloth([(x-.20, y-.98), (x-.04, y-.98), (x, y-.36), (x+.04, y-.98), (x+.20, y-.98), (x+.19, y), (x-.19, y)], z, mat, sway)
    out += [towel(-1.75, 1.35, 1.30, -.02, "render#e9e4d8", .10), shirt(-.45, -.02, "render#6f94ac", .12), shirt(.55, -.02, "render#d9a53c", .12), towel(1.65, .62, .95, -.02, "render#b8574a", .10), trousers(-1.9, -.88, "render#3f5068", .10), towel(-.95, .55, .62, -.88, "render#8fae9c", .10), shirt(.05, -.88, "render#e9e4d8", .13), towel(1.55, 1.45, 1.25, -.88, "render#c9d3dc", .09)]
    out += fine([box((.012, .06, .012), (x, sag(x)+.005, z), "boards#c9a877", bevel=0) for z, xs in ((-.02, (-2.38, -1.12, -.6, -.3, .4, .7, 1.38, 1.92)), (-.88, (-2.05, -1.75, -1.2, -.7, -.1, .2, .85, 2.25))) for x in xs])
    out += [_box_open(.55, .30, .38, "boards#a8824e").move(-.2, 0, -.45), with_mid(blob((-.2, .27, -.45), .22, "render#e9e4d8", .5, 1), blob((-.2, .27, -.45), .22, "render#e9e4d8", .5, 0))]
    return out

@prop
def patio():
    """A table laid under the apple tree: four chairs, a jug, and pots on the flags."""
    z = -1.5; out = []; g = random.Random(3)
    for i in range(5):
        for j in range(5): out += fine(box((.59, .08, .59), (-1.2+.6*i, -.022+g.uniform(-.003, .003), z-1.2+.6*j), "ashlar#b9ad98" if g.random() < .7 else "ashlar#a89d8a", bevel=0))
    out += coarse(box((3.0, .08, 3.0), (0, -.022, z), "ashlar#b2a793", bevel=0))
    out += [box((1.5, .04, .85), (0, .72, z), BARK, bevel=0)]+fine([box((1.5, .02, .10), (0, .75, z-.36+.12*i), BARK, bevel=.004, segments=1) for i in range(7)])+[box((.06, .72, .06), (s*.66, .36, z+t*.34), BARK, bevel=0) for s in (-1, 1) for t in (-1, 1)]
    for s in (-1, 1): out += moved(chair("enamel#e2dccd"), s*.36, 0, z+.72, 180+6*s)+moved(chair("enamel#e2dccd"), s*.36, 0, z-.74, 5*s)
    out += fine([lathe([(.0, 0), (.055, 0), (.07, .07), (.045, .16), (.055, .20), (.048, .20), (.04, .16)], "enamel#7aa0a8", 12).move(.1, .765, z), lathe([(0, .0), (.14, .02), (.17, .05), (.15, .05), (0, .03)], "enamel#efece4", 14).move(-.32, .765, z+.05)]+heap((-.32, .79, z+.05), .22, .22, FRUIT[0], .04, .04, 3)[:1])
    for x, zz, k in ((-1.25, z-1.2, 2), (1.22, z+1.18, 4)): out += [turned([(.15, 0), (.21, .32), (.225, .36), (.19, .36), (.17, .30), (0, .30)], "render#b0603c", 14, 7, (x, 0, zz))]+[with_mid(blob((x, .46, zz), .22, LEAF2, 1., 1), blob((x, .46, zz), .24, LEAF2, 1., 0)), leafy((x, .46, zz), .22, 26, LEAF, 1., .08, k), blossoms((x, .46, zz), .24, 14, BLOOMS[k], 1., .04, k)]
    return out

@prop
def beds():
    """Two raised beds: cabbages and leeks in one, beans on canes over the other, a can by them."""
    out = []; g = random.Random(2)
    for s in (-1, 1):
        x = s*.95; out += [_box_open(1.3, .32, 2.5, "boards#7a6248").move(x, 0, -1.3), lying([[(x-.62, .27, -.08), (x+.62, .27, -.08), (x+.62, .27, -2.52), (x-.62, .27, -2.52)]], "felt#46352a")]+fine([box((.06, .38, .06), (x+a*.62, .17, -1.3+b*1.22), "boards#6a543c", bevel=0) for a in (-1, 1) for b in (-1, 1)])
    for i in range(3):
        for j in range(5):
            p = (-1.35+.40*i, .33, -.38-.46*j); c = ["leaves#6f9460", "leaves#8fa86a", "leaves#7a5a70"][(i+j//2) % 3]
            out += [with_mid(blob(p, .13, c, .75, 1), blob(p, .15, c, .75, 0)) if (i+j) % 2 == 0 else fine(blob(p, .13, c, .75, 1)), leafy(p, .13, 10, c, .6, .10, i*5+j)]
    for j in range(5):
        z = -.35-.48*j; out += [rod((.95+s*.50, .2, z), (.95-s*.06, 2.05, z), .010, "boards#b59a62", 4, mid=3 if j % 2 == 0 else 0) for s in (-1, 1)]
        for s in (-1, 1):
            for k in range(5): q = (.95+s*(.50-.10*k), .45+.32*k, z+g.uniform(-.08, .08)); out += [leafy(q, .14, 9, LEAF, 1., .10, j*10+k, -.4)]+([coarse(blob(q, .20, LEAF, 1., 0))] if (j+k) % 2 == 0 else [])
        out += [blossoms((.95, 1.3, z), .32, 5, "render#c4464e", 1.6, .025, j, -1.)]
    out += [rod((.95, 2.0, -.25), (.95, 2.0, -2.4), .010, "boards#b59a62", 4, mid=3)]
    return out+[turned([(.11, 0), (.12, .02), (.11, .24), (.05, .27), (0, .27)], "steel#8e9a98", 12, 6, (.0, 0, -.35))]+fine([rod((.10, .08, -.35), (.27, .30, -.35), .012, "steel#8e9a98", 6, .02, mid=0), tube(bend([(-.10, .05, -.35), (-.19, .16, -.35), (-.02, .38, -.35), (.05, .27, -.35)], .06, 3), .009, "steel#8e9a98", 5, mid=0)])

@prop
def swing():
    """A swing of larch poles with two seats, and the bare earth under them."""
    p = "boards#a07c54"; out = [rod((-1.75, 2.15, -.9), (1.75, 2.15, -.9), .055, p, 9, mid=5)]
    for s in (-1, 1): out += [rod((s*1.62, 2.18, -.9), (s*1.85, -.2, -.9+t*.88), .05, p, 8, mid=4) for t in (-1, 1)]+fine([rod((s*1.75, .75, -.32), (s*1.75, .75, -1.48), .03, p, 6, mid=0)])
    for x, tilt in ((-.65, 9), (.65, -4)):
        seat = [box((.46, .035, .19), (0, .44, 0), "boards:accent", bevel=.008, segments=1)]+[rod((s*.21, .45, 0), (s*.21, 2.11, 0), .009, "render#cdbf9a", 5, mid=3) for s in (-1, 1)]
        for q in seat: q.turn(tilt, X, (0, 2.11, 0))
        out += moved(seat, x, 0, -.9)+[lying([[(x+.42*math.cos(math.tau*i/9)*(1+.15*math.sin(i*2.2)), .010, -.9+.62*math.sin(math.tau*i/9)) for i in range(9)]], "felt#8a7050")]
    return out

@prop
def picnic():
    """A table with its benches, for a park."""
    out = [box((1.8, .04, .72), (0, .74, -.80), BARK, bevel=0)]+[box((1.8, .04, .27), (0, .43, z), BARK, bevel=0) for z in (-.14, -1.46)]
    out += fine([box((1.82, .012, .135), (0, .765, -.80+.145*i), BARK, bevel=.004, segments=1) for i in range(-2, 3)]+[box((1.82, .012, .12), (0, .456, z+.065*k), BARK, bevel=.004, segments=1) for z in (-.14, -1.46) for k in (-1, 1)])
    for s in (-1, 1): out += [box((.045, .10, 1.52), (s*.66, .38, -.80), BARK, bevel=0), box((.045, .09, .70), (s*.66, .68, -.80), BARK, bevel=0)]+[box((.045, .92, .10), (s*.70, .36, -.80+t*.42), BARK, bevel=0).turn(t*-24, X, (0, .36, -.80+t*.42)) for t in (-1, 1)]
    return out

# ---- what is parked

DARKER, RUBBER, CHROME = "enamel#1b1d1f", "felt#2b2c2e", "steel#d5dadd"
# One flat pane a hundred metres off can throw the whole sun back, so a light model's are matt.
FAR_GLASS = "render#4d5c64"

class Shell:
    """A car's skin, worked out from the lines of its side and its plan: x forward, z out to its left and right alike. A point of it is told
    by how far along the car it is and by its row: 0 the sill, 2 to 3 the crease, 5 the foot of the windows, 6 the edge of the roof, 8 its middle."""
    def __init__(self, long, wide, top, belt, axles, wheel, sill=.20, lean=.17, nose=.62, pinch=.20):
        self.long, self.wide, self.axles, self.wheel, self.sill, self.lean, self.nose, self.pinch = long, wide, axles, wheel, sill, lean, nose, pinch
        self.top_, self.belt_ = top, belt; self.tall = max(y for _, y in top)-.93
    def line(self, pts, x, soft=.07):
        def one(q):
            if q <= pts[0][0]: return pts[0][1]
            for (a, b), (c, d) in zip(pts, pts[1:]):
                if q <= c: return b+(d-b)*(q-a)/(c-a)
            return pts[-1][1]
        return sum(one(x+soft*k/2) for k in range(-2, 3))/5
    def low(self, x):
        r = self.wheel+.055; y = self.sill+.05*max(0, abs(x)/(self.long/2)-.75)*4*.5
        for a in self.axles:
            if abs(x-a) < r: y = max(y, self.wheel+math.sqrt(r*r-(x-a)**2))
        return y
    def rows(self, x):
        t = max(0., (abs(x)-(self.long/2-self.nose))/self.nose); w = self.wide/2*(1-self.pinch*t**2.6); y0, yb, yt = self.low(x), self.line(self.belt_, x), self.line(self.top_, x)
        yb = min(yb, yt-.012); y0 = min(y0, yb-.06); h = yt-yb; s = min(1., max(0., (h-.05)/self.tall)); d = yb-y0; r = w-.055-(self.lean-.055)*s-(1-s)*.13
        return [(y0, w-.035), (y0+d*.28, w-.006), (y0+d*.60, w), (y0+d*.65, w-.014), (yb-.022, w-.030), (yb, w-.052), (yb+h*(.86+.07*s), r), (yb+h*.985, r*.66), (yt, 0.)]
    def at(self, x, v):
        rows = self.rows(x); k = min(int(v), 7); (a, b), (c, d) = rows[k], rows[k+1]; f = v-k; return Vector((x, a+(c-a)*f, b+(d-b)*f))
    def out(self, x, v, off):
        """The same point `off` metres over the skin."""
        e = .02; u = self.at(min(x+e, self.long/2), v)-self.at(max(x-e, -self.long/2), v); w = self.at(x, min(v+.12, 8.))-self.at(x, max(v-.12, 0.)); n = u.cross(w)
        return self.at(x, v)+(n.normalized() if n.length > 1e-9 else Y)*off
    def stations(self, step, arch_):
        L = self.long/2; xs = {round(-L+2*L*i/round(2*L/step), 3) for i in range(round(2*L/step)+1)}|{x for x, _ in self.top_ if abs(x) < L}; r = self.wheel+.055
        xs = {x for x in xs if all(abs(abs(x-a)-r) > .05 and abs(x-a) > r or abs(x) > L-.001 for a in self.axles)}
        for a in self.axles: xs |= {round(a+r*math.cos(math.pi*i/arch_)*(1. if i else 1.0001), 3) for i in range(arch_+1)}
        out = []
        for x in sorted(xs):
            if abs(x) <= L and (not out or x-out[-1] > .012): out.append(x)
        return out
    def loft(self, mat, xs, rows=range(9)):
        rows = list(rows); faces = []; pts = {(x, k): self.rows(x)[k] for x in xs for k in rows}
        for a, b in zip(xs, xs[1:]):
            for k, m in zip(rows, rows[1:]):
                f = [(a, *pts[a, k]), (b, *pts[b, k]), (b, *pts[b, m]), (a, *pts[a, m])]; faces += [f, [(x, y, -z) for x, y, z in reversed(f)]]
        # The ends are drawn in a little and closed.
        for x, s in ((xs[0], -1), (xs[-1], 1)):
            ring_ = [(y, z) for y, z in (pts[x, k] for k in rows)]; ring_ += [(y, -z) for y, z in reversed(ring_[:-1])]; mid = sum(y for y, _ in ring_)/len(ring_)
            inner = [(x+s*.045, mid+(y-mid)*.90, z*.94) for y, z in ring_]; outer = [(x, y, z) for y, z in ring_]; n = len(ring_)
            band_ = [[outer[i], inner[i], inner[(i+1) % n], outer[(i+1) % n]] for i in range(n)]; faces += [f if s > 0 else f[::-1] for f in band_]+[inner[::-1] if s > 0 else inner]
        p = _part(faces, mat, X, 34.); bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces); return p
    def patch(self, bottom, top, v0, v1, mat, off=.012, nx=4, nv=2, sides=(1, -1), at=None):
        """A piece of the skin, from `bottom` (x0, x1) on row v0 to `top` on row v1, laid `off` over it. `at` are the shares of its length
        where it bends, if they are not even."""
        at = at or [i/nx for i in range(nx+1)]; nx = len(at)-1
        out = []
        for s in sides:
            g = []
            for j in range(nv+1):
                t = j/nv; a, b = [bottom[k]+(top[k]-bottom[k])*t for k in (0, 1)]; g.append([self.out(a+(b-a)*at[i], v0+(v1-v0)*t, off) for i in range(nx+1)])
            f = [[tuple(q) for q in (g[j][i], g[j][i+1], g[j+1][i+1], g[j+1][i])] for j in range(nv) for i in range(nx)]
            out += f if s > 0 else [[(x, y, -z) for x, y, z in reversed(q)] for q in f]
        return _part(out, mat, X, 60.)

def wheel(x, z, r, side, spokes=5, wide=.19, cover=False):
    """A road wheel; `side` is the way its face looks."""
    prof = [(r*.62, -wide/2), (r*.93, -wide/2), (r, -wide/2+.025), (r, wide/2-.025), (r*.93, wide/2), (r*.66, wide/2), (r*.62, wide/2-.02)]
    tyre = with_mid(lathe(prof, RUBBER, 22), lathe([(r, -wide/2), (r, wide/2), (r*.64, wide/2)], RUBBER, 10)); tyre.smooth = 50.; out = [tyre]
    out += fine([dish([(r*.63, wide/2-.012), (r*.57, wide/2-.02), (r*.55, wide/2-.07), (0, wide/2-.075)], "enamel#33373a", 20), dish([(.045, wide/2-.045), (.035, wide/2-.018), (0, wide/2-.014)], CHROME, 10)])
    faces = []
    for i in range(spokes):
        a = math.tau*i/spokes; u = Vector((math.cos(a), 0, math.sin(a))); t = Vector((-u.z, 0, u.x)); h0, h1 = Y*(wide/2-.028), Y*(wide/2-.018); p, q = u*.02, u*r*.60; k0, k1 = .045, (.028 if not cover else .062)
        faces += [[p-t*k0+h0, p+t*k0+h0, q+t*k1+h1, q-t*k1+h1], [p+t*k0+h0, p+t*k0+h0-Y*.035, q+t*k1+h1-Y*.035, q+t*k1+h1], [p-t*k0+h0-Y*.035, p-t*k0+h0, q-t*k1+h1, q-t*k1+h1-Y*.035]]
    hub = _part([[tuple(c) for c in f] for f in faces], "steel#767d81", X, 20.); bmesh.ops.reverse_faces(hub.bm, faces=[f for f in hub.bm.faces if f.normal.y < -.3]); out += fine(hub)
    out += coarse(dish([(r*.64, wide/2-.01), (0, wide/2-.02)], "steel#5d6467", 8))
    for p in out: p.turn(90*side, X).move(x, r, z)
    return out

def plate_(x, y, s, w=.46, h=.10):
    """A number plate, with something on it that reads as a number from where anybody stands."""
    p = [box((.012, h, w), (x, y, 0), "enamel#e4e0d2", bevel=.003, segments=1)]; k = -w*.36
    for wide in (.030, .030, .030, 0, .030, .030, .030): p += [box((.004, h*.55, .012), (x+s*.007, y, k), DARKER, bevel=0), box((.004, .010, wide), (x+s*.007, y+h*(.22 if len(p) % 3 else -.2), k+.012), DARKER, bevel=0)] if wide else []; k += .052
    return fine(p[1:])+[p[0]]

def car(o, windows, screen, back, seams=(), handles=(), lamps=((.33, 3.2, 4.8), (.20, 3.2, 4.85)), roof=None, mirror=None, paint="enamel:accent", bumper=1.05, grille=(.92, .17, .34), extra=()):
    """`windows` are (bottom, top) along the side, `screen` and `back` the same across the middle."""
    L, W = o.long/2, o.wide/2; full, few = o.stations(.17, 9), o.stations(.42, 4)
    body = with_mid(o.loft(paint, full), o.loft(paint, few, (0, 2, 5, 6, 8))); out = [body]
    for bottom, top in windows:
        (a, b), (c, d) = bottom, top; e = .028
        out += fine(o.patch((a-e, b+e), (c-e, d+e), 5.02, 6.0, DARKER, .005, 5, 2))+[with_mid(o.patch(bottom, top, 5.08, 5.93, "glass", .010, 5, 2), o.patch(bottom, top, 5.08, 5.93, FAR_GLASS, .014, 2, 1))]
    for bottom, top in (screen, back):
        if not bottom: continue
        s = 1 if bottom[1] > 0 else -1; e = .03
        out += fine(o.patch((bottom[0]-e, bottom[1]+e), (top[0]-e, top[1]+e), 6.03, 8., DARKER, .005, 4, 4))+[with_mid(o.patch(bottom, top, 6.14, 8., "glass", .010, 4, 4), o.patch(bottom, top, 6.14, 8., FAR_GLASS, .014, 2, 1))]
    if roof:
        bends = lambda xs: [0.]+[(x-roof[0])/(roof[1]-roof[0]) for x in xs if roof[0]+.02 < x < roof[1]-.02]+[1.]
        out += [with_mid(o.patch(roof, roof, 6., 8., "enamel#e4dfd2", .008, 0, 2, at=bends(full)), o.patch(roof, roof, 6., 8., "enamel#e4dfd2", .020, 0, 1, at=bends(few)))]
    out += fine([o.patch((x-.004, x+.004), (x2-.004, x2+.004), v0, v1, "felt#0c0d0e", .0035, 1, 8) for x, x2, v0, v1 in seams])
    # Lamps, bumpers and what is between them.
    f, r = lamps; out += [with_mid(o.patch((L-f[0], L-.004), (L-f[0]*.8, L-.004), f[1], f[2], CHROME, .008, 4, 2), o.patch((L-f[0], L-.004), (L-f[0]*.8, L-.004), f[1], f[2], CHROME, .012, 1, 1)), with_mid(o.patch((-L+.004, -L+r[0]), (-L+.004, -L+r[0]), r[1], r[2], "enamel#9c1a15", .008, 3, 2), o.patch((-L+.004, -L+r[0]), (-L+.004, -L+r[0]), r[1], r[2], "enamel#9c1a15", .012, 1, 1))]
    yb = o.rows(L)[0][0]
    for s in (-1, 1): out += [box((.035, .15, 2*W*.72), (s*(L+.048), yb+.10, 0), "enamel#2c2f32", bevel=.012, segments=1)]
    out += [box((.03, grille[1], grille[0]), (L+.040, grille[2]+grille[1]/2, 0), DARKER, bevel=.010, segments=1)]+fine([box((.012, .012, grille[0]-.06), (L+.056, grille[2]+grille[1]*k/4, 0), "steel#6d7376", bevel=0) for k in (1, 2, 3)])
    out += plate_(L+.066, yb+.13, 1)+plate_(-L-.060, max(yb+.30, .52), -1)
    out += fine(o.patch((o.axles[0]+o.wheel+.09, o.axles[1]-o.wheel-.09), (o.axles[0]+o.wheel+.09, o.axles[1]-o.wheel-.09), .02, .75, "enamel#2c2f32", .006, 6, 1))
    # Lids of the front lamps, handles, mirrors, wipers and an aerial.
    for x in handles:
        for s in (-1, 1): p = o.out(x, 4.0, .018); out += fine(box((.15, .022, .022), (p.x, p.y, s*p.z), paint, bevel=.008, segments=1))
    if mirror:
        p = o.at(mirror, 5.2)
        for s in (-1, 1): out += [box((.10, .12, .17), (p.x+.02, p.y+.075, s*(p.z+.115)), paint, bevel=.03, segments=2)]+fine(box((.05, .03, .10), (p.x+.03, p.y+.02, s*(p.z+.03)), DARKER, bevel=0), box((.004, .085, .13), (p.x-.034, p.y+.075, s*(p.z+.118)), "glass", bevel=0))
    a = screen[0][1] if screen[0][1] > 0 else 0
    out += fine([rod(tuple(o.out(a-.02, 8., .02)+Z*z), tuple(o.out(a-.24, 7.4, .022)+Z*(z-.42 if z > 0 else z-.30)), .007, DARKER, 4, mid=0) for z in (.38, .02)])
    # Wheels in their arches, and a floor that hides the road beyond.
    for x in o.axles:
        for s in (-1, 1):
            out += wheel(x, s*(W-.115), o.wheel, s); R = o.wheel+.055; pts = [(x+R*math.cos(math.pi*i/8), o.wheel+R*math.sin(math.pi*i/8)) for i in range(9)]; z0, z1 = s*(W-.045), s*(W-.30)
            well = [[(p, q, z0), (p, q, z1), (t, u, z1), (t, u, z0)] for (p, q), (t, u) in zip(pts, pts[1:])]; g = _part(well, "felt#141516", X, 60.); g.bm.normal_update(); mid = Vector((x, o.wheel, 0))
            bmesh.ops.reverse_faces(g.bm, faces=[f_ for f_ in g.bm.faces if f_.normal.dot(mid-f_.calc_center_median()) < 0]); out += fine(g)
            disc = [(p, q, z1) for p, q in [(x-R, .12)]+pts[::-1]+[(x+R, .12)]]; h = _part([disc], "felt#141516", X); h.bm.normal_update(); (bmesh.ops.reverse_faces(h.bm, faces=h.bm.faces) if h.bm.faces[:][0].normal.z*s < 0 else None); out += [h]
    out += [box((2*L-.5, .26, 2*W-.62), (0, .30, 0), "felt#141516", bevel=0)]
    out += list(extra)
    # Parked as traffic goes here, on the right: its nose toward -x, its road side at z = 0.
    return moved(flat(out), 0, 0, -W, 180)

@prop
def car_a():
    """A small hatchback, five years old and looked after."""
    o = Shell(3.92, 1.74, [(-1.96, .96), (-1.90, 1.02), (-1.42, 1.41), (-.95, 1.455), (-.15, 1.47), (.35, 1.43), (1.06, .985), (1.70, .84), (1.96, .69)], [(-1.96, .90), (-1.2, .945), (.6, .905), (1.05, .905), (1.70, .775), (1.96, .60)], (-1.20, 1.25), .305)
    return car(o, [((-1.42, -.98), (-1.20, -.94)), ((-.90, -.14), (-.86, -.14)), ((-.06, .76), (-.06, .36))], ((.52, .97), (.45, .97)), ((-1.84, -1.50), (-1.84, -1.50)), seams=((-.10, -.10, .15, 6.0), (.86, .80, .25, 5.0), (-.92, -.90, 2.2, 6.0), (1.07, 1.02, 4.9, 8.)), handles=(-.02+.12, -.76), mirror=.62)

@prop
def car_b():
    """A trader's van with a shop's name on its side."""
    o = Shell(4.24, 1.80, [(-2.12, 1.74), (-2.06, 1.80), (-1.6, 1.86), (.45, 1.87), (.72, 1.82), (1.36, 1.10), (1.84, .96), (2.12, .78)], [(-2.12, 1.05), (.6, 1.02), (1.34, .99), (1.84, .87), (2.12, .68)], (-1.32, 1.36), .325, .22, .115, .5, .16)
    name = []
    for s in (1, -1):
        side = [sign("shop", -.98, .98, 1.30, 1.49, 0, "enamel:accent").turn(-7, X, (0, 1.30, 0)).move(z=.832), sign("trade", -.13, .13, .70, .96, .908, "enamel:accent")]
        name += moved(moved(side, -.95*s, 0, 0), 0, 0, 0, 0 if s > 0 else 180)
    return car(o, [((.05, 1.02), (.05, .66))], ((.80, 1.28), (.80, 1.28)), (None, None), seams=((-.02, -.02, .15, 6.1), (1.12, 1.06, .3, 5.0), (-1.90, -1.90, .8, 6.1), (1.38, 1.34, 4.9, 8.)), handles=(.10, -.16), mirror=.90, lamps=((.30, 3.1, 4.9), (.05, 2.2, 5.4)), grille=(1.0, .20, .42),
        extra=name+[box((.02, .46, .56), (-2.160, 1.36, s*.36), "glass#2d383c", bevel=.004, segments=1) for s in (-1, 1)]+fine([box((.010, 1.40, .012), (-2.168, 1.02, 0), DARKER, bevel=0), box((.03, .03, .16), (-2.18, .98, .13), DARKER, bevel=.006, segments=1)]+[box((2.3, .02, .03), (-.75, 1.885, s*.62), GALV, bevel=0) for s in (-1, 1)]+[box((.03, .03, 1.30), (-.75+.75*k, 1.905, 0), GALV, bevel=0) for k in (-1, 0, 1)]))

@prop
def car_c():
    """A two-seat electric city car, all cabin, with a pale roof."""
    o = Shell(2.72, 1.52, [(-1.36, 1.00), (-1.31, 1.08), (-1.02, 1.46), (-.55, 1.55), (.10, 1.56), (.42, 1.50), (.98, .97), (1.24, .84), (1.36, .72)], [(-1.36, .90), (-.9, .95), (.5, .90), (.97, .885), (1.24, .77), (1.36, .64)], (-.90, .93), .285, .20, .15, .5, .22)
    return car(o, [((-.92, -.52), (-.84, -.52)), ((-.44, .74), (-.44, .42))], ((.55, .90), (.50, .90)), ((-1.27, -1.08), (-1.27, -1.08)), seams=((-.48, -.48, .15, 6.0), (.82, .78, .25, 5.0)), handles=(-.34,), roof=(-.96, .38), mirror=.58, lamps=((.24, 3.1, 4.9), (.16, 3.1, 4.9)), grille=(.62, .09, .34))

@prop
def boat():
    """A clinker dinghy on its trailer, the oars in it."""
    L, B = 3.9, .78; N_ = 9; z0 = -.95
    def section(t):
        """The keel, bilge, strakes and gunwale at t from the stern (0) to the stem (1)."""
        w = B*(1-.16*(1-t)**2)*math.cos(math.pi/2*max(0, (t-.25)/.75)**1.7); k = .10*t**2+.46*max(0, t-.78)**2*9; top = .58+.20*t**2
        return [(k+(top-k)*q, w*r) for q, r in ((0, .04), (.10, .42), (.28, .72), (.50, .88), (.74, .97), (1., 1.))]
    def hull(n, rows, lap):
        faces = []; pts = [[(-L/2+L*i/n, y, z) for y, z in [section(i/n)[k] for k in rows]] for i in range(n+1)]
        for a, b in zip(pts, pts[1:]):
            for k in range(len(rows)-1):
                f = [a[k], b[k], b[k+1], a[k+1]]; f = [(x, y, z+(lap if j in (0, 1) and k else 0)) for j, (x, y, z) in enumerate(f)]; faces += [f, [(x, y, -z) for x, y, z in reversed(f)], [(x, y+.012, z*.97) for x, y, z in reversed(f)], [(x, y+.012, -z*.97) for x, y, z in f]]
        s = [(-L/2, y, z) for y, z in section(0)]; faces += [[*[(x, y, -z) for x, y, z in s], *reversed(s)][::-1], [*[(x+.02, y, -z) for x, y, z in s], *reversed([(x+.02, y, z) for x, y, z in s])]]
        return _part(faces, "joinery:accent", X, 25.)
    h = with_mid(hull(12, range(6), .014), hull(5, (0, 2, 5), 0.)); rim = lambda s: [(-L/2+L*i/12, section(i/12)[-1][0]+.01, s*section(i/12)[-1][1]) for i in range(13)]
    out = [h]+[tube(rim(s), .024, "boards#b08a56", 5, skip=4) for s in (-1, 1)]+[box((.05, .40, 2*section(0)[-1][1]-.06), (-L/2+.02, .38, 0), "boards#b08a56", bevel=0)]
    for t in (.12, .42, .70): w = section(t)[4][1]; out += [box((.24, .03, 2*w-.02), (-L/2+L*t, .44+.06*t, 0), "boards#b08a56", bevel=0)]
    out += fine([box((.03, .02, 2*section(t)[2][1]), (-L/2+L*t, section(t)[1][0]+.03, 0), "boards#a07c4c", bevel=0) for t in [.08*k for k in range(1, 10)]]+[box((2.6, .015, .10), (-.35, .16, z), "boards#a07c4c", bevel=0) for z in (-.24, -.12, 0, .12, .24)])
    for z in (-.16, .20): out += [rod((-1.3, .54, z), (.95, .60, z+.05), .022, "boards#c49c64", 6, mid=3)]+fine(box((.55, .02, .13), (1.2, .605, z+.055), "boards#c49c64", bevel=.006, segments=1))
    out += [box((.24, .26, .20), (-L/2-.12, .66, 0), "enamel#3a4145", bevel=.05, segments=2), box((.09, .62, .08), (-L/2-.12, .25, 0), "enamel#3a4145", bevel=.01, segments=1)]+fine([tube([(-.7+.16*math.cos(a), .235+.004*a, .0+.16*math.sin(a)) for a in [math.tau*i/10 for i in range(25)]], .013, "render#d8cfae", 5, mid=0)])
    for p in flat(out): p.move(0, .42, 0)
    out += [rod((-1.8, .40, s*.45), (1.2, .40, s*.45), .03, GALV, 6, mid=4) for s in (-1, 1)]+[rod((1.2, .40, s*.45), (2.35, .42, 0), .03, GALV, 6, mid=4) for s in (-1, 1)]+[rod((x, .40, -.62), (x, .40, .62), .03, GALV, 6, mid=4) for x in (-1.5, .9)]+[box((.10, .12, .22), (x, .44, s*.24), "felt#2b2c2e", bevel=0) for x in (-1.3, .8) for s in (-1, 1)]
    out += [q for s in (-1, 1) for q in wheel(-.45, s*.80, .27, s, 4, .15)]+[rod((-.45, .27, -.8), (-.45, .27, .8), .03, GALV, 6, mid=3), rod((2.0, .40, 0), (2.0, .02, .0), .025, GALV, 6, mid=3)]+fine([hoop((2.0, .07, 0), .05, .022, RUBBER, Z, 12, 5, None)])+[box((.06, .05, 1.5), (-1.92, .42, 0), GALV, bevel=0)]+fine([box((.02, .07, .12), (-1.96, .42, s*.62), "enamel#9c1a15", bevel=0) for s in (-1, 1)])
    return moved(out, 0, 0, z0, 180)

@prop
def pots():
    """What lies about by a boat: creels, a heap of net, floats and boxes for the fish."""
    out = []; r = random.Random(7)
    def creel(at, t):
        W, H, D = .66, .40, .44; arc_ = [(D/2*math.cos(a), .06+(H-.06)*math.sin(a)) for a in [math.pi*i/6 for i in range(7)]]; m = "boards#7c6247"
        c = [box((W, .04, D), (0, .03, 0), m, bevel=0)]+[tube([(x, y, z) for z, y in arc_], .013, m, 5, skip=2) for x in (-W/2+.02, 0, W/2-.02)]
        net = []
        for (z, y), (q, p) in zip(arc_, arc_[1:]):
            for k in range(6): x = -W/2+W*k/6; net += [[(x, y, z), (x+.012, y, z), (x+W/6+.012, p, q), (x+W/6, p, q)], [(x+W/6, y, z), (x+W/6+.012, y, z), (x+.012, p, q), (x, p, q)]]
        c += fine(both(net, "render#4f7a86"))+coarse(both([[(-W/2, y, z), (W/2, y, z), (W/2, p, q), (-W/2, p, q)] for (z, y), (q, p) in zip(arc_[::3], arc_[3::3])], "render#5c6c66"))
        return moved(c, *at, t)
    out += creel((-.75, 0, -.35), 4)+creel((-.05, 0, -.38), -6)+creel((-.40, .40, -.36), 9)+creel((-.75, 0, -.95), -3)
    for i, (x, z, c) in enumerate(((.62, -.22, "render#d8622c"), (.88, -.38, "render#efe6d2"), (.70, -.52, "render#d8622c"))): out += [with_mid(blob((x, .15, z), .15, c, 1., 2), blob((x, .15, z), .16, c, 1., 0))]
    out += [box((.72, .20, .44), (.62, .10+.21*k, -1.0), ["enamel#c9d2d4", "enamel#3f7391"][k % 2], bevel=.02, segments=1).turn(5*k, Y, (.62, 0, -1.0)) for k in range(3)]
    out += [with_mid(blob((-.02, .10, -.98), .36, "render#4a6f62", .5, 2), blob((-.02, .10, -.98), .36, "render#4a6f62", .5, 1))]+fine([tube([(-.02+(.30-.02*k)*math.cos(a), .20+.03*k+.01*math.sin(3*a), -.98+(.30-.02*k)*math.sin(a)) for a in [math.tau*i/14 for i in range(14)]], .012, "render#d8cfae", 4, True, 0) for k in range(4)])
    return out

@prop
def bales():
    """Round bales, two abreast and one on top, in their net."""
    out = []; r = random.Random(3); straw = "boards#c9a75e"
    for x, y, z, t in ((-.72, .62, -.70, 0), (.72, .62, -.72, 5), (.02, 1.68, -.71, -4), (2.35, .62, -.9, 38)):
        one = [with_mid(lathe([(0, .58), (.30, .595), (.60, .585), (.625, .55), (.635, 0), (.625, -.55), (.60, -.585), (.30, -.595), (0, -.58)], straw, 26), lathe([(0, .58), (.62, .58), (.62, -.58), (0, -.58)], straw, 9))]
        one += fine([lathe([(.10+.09*k, .600-.006*(k % 2)), (.13+.09*k, .604), (.16+.09*k, .600-.006*(k % 2))], "boards#b8934c", 20) for k in range(5)])
        wisps = []
        for _ in range(46): a = r.uniform(0, math.tau); h = r.uniform(-.58, .58); u = Vector((math.cos(a), 0, math.sin(a))); p = u*.625+Y*h; q = p+u*.05+Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1)))*.10; k = Y.cross(u)*.006; wisps += [[tuple(p-k), tuple(p+k), tuple(q)], [tuple(q), tuple(p+k), tuple(p-k)]]
        one += fine(_part(wisps, "boards#d9bd78"))
        for p in one: p.turn(90, X)
        out += moved(one, x, y, z, t)
    return out

@prop
def tractor():
    """A tractor of an older make, muddy to the axles."""
    p = "enamel:accent"; z = -.95; out = []
    def big(x, zz, r, wide, side, n):
        prof = [(r*.55, -wide/2), (r*.90, -wide/2), (r*.95, -wide/2+.03), (r*.95, wide/2-.03), (r*.90, wide/2), (r*.60, wide/2)]
        w = [with_mid(lathe(prof, RUBBER, 24), lathe([(0, -wide/2), (r, -wide/2), (r, wide/2), (r*.6, wide/2)], RUBBER, 11)), with_mid(dish([(r*.61, wide/2-.02), (r*.52, wide/2-.05), (r*.48, wide/2-.14), (.12, wide/2-.16), (.10, wide/2-.06), (0, wide/2-.05)], "enamel#c9b26a", 20), dish([(r*.61, wide/2-.02), (.12, wide/2-.14), (0, wide/2-.05)], "enamel#c9b26a", 9)), fine(dish([(r*.6, -wide/2+.02), (0, -wide/2+.02)], RUBBER, 12, True))[0]]
        w += fine([box((.05, wide*.52, .06), (0, s*wide*.24, -r*.965), RUBBER, bevel=0).turn(s*24, Z, (0, 0, -r*.965)).turn(360*(i+(.5 if s > 0 else 0))/n) for i in range(n) for s in (-1, 1)])
        for q in w: q.turn(90*side, X).move(x, r, zz)
        return w
    for s in (-1, 1): out += big(-.85, s*.72, .76, .40, s, 18)+big(1.25, s*.66, .44, .24, s, 14)
    out += [box((1.55, .52, .60), (.95, 1.08, 0), p, bevel=.06, segments=2), box((1.5, .30, .44), (.90, .70, 0), "enamel#2c2f32", bevel=0), box((.9, .5, .70), (-.6, .78, 0), "enamel#2c2f32", bevel=.02, segments=1), box((.05, .40, .46), (1.74, 1.06, 0), DARKER, bevel=.01, segments=1)]+fine([box((.03, .03, .44), (1.765, .92+.07*k, 0), "steel#777d80", bevel=0) for k in range(5)]+[cyl((1.74, 1.26, s*.17), (1.78, 1.26, s*.17), .06, CHROME, sides=12) for s in (-1, 1)]+[box((.5, .02, .012), (.95, 1.0+.07*k, s*.304), DARKER, bevel=0) for k in range(4) for s in (-1, 1)])
    out += [rod((-1.4, .76, 0), (-.3, .76, 0), .10, "enamel#2c2f32", 8, mid=4), rod((-.85, .76, -.8), (-.85, .76, .8), .09, "enamel#2c2f32", 8, mid=4), rod((1.25, .44, -.7), (1.25, .44, .7), .05, "enamel#2c2f32", 8, mid=4), rod((.55, 1.3, .18), (.55, 2.05, .18), .035, "steel#6a6058", 8, mid=4)]
    # The cab: four posts, glass, a pale roof, and wings over the wheels.
    P = [(-1.25, -.55), (.12, -.52), (.12, .52), (-1.25, .55)]; out += [rod((x, 1.05, zz), (x*.94, 2.36, zz*.94), .035, DARKER, 6, mid=4) for x, zz in P]+[box((1.62, .10, 1.30), (-.56, 2.42, 0), "enamel#e4dfd2", bevel=.04, segments=2)]
    for (a, b), (c, d) in zip(P, P[1:]+P[:1]):
        n = (Vector((c, 0, d))-Vector((a, 0, b))).cross(Y)*-1; f = [(a, 1.36, b), (c, 1.36, d), (c*.94, 2.36, d*.94), (a*.94, 2.36, b*.94)]; g = _part([f], "glass"); g.bm.normal_update(); m = Vector((-.56, 1.8, 0))
        if g.bm.faces[:][0].normal.dot(g.bm.faces[:][0].calc_center_median()-m) < 0: bmesh.ops.reverse_faces(g.bm, faces=g.bm.faces)
        out.append(g)
    out += [box((1.36, .36, 1.08), (-.56, 1.18, 0), p, bevel=.03, segments=1)]
    for s in (-1, 1):
        a_ = [(-.85+.84*math.cos(math.radians(k)), .76+.84*math.sin(math.radians(k))) for k in range(25, 166, 20)]; f = [[(a, b, s*.52), (a, b, s*.94), (c, d, s*.94), (c, d, s*.52)] for (a, b), (c, d) in zip(a_, a_[1:])]; f = f if s < 0 else [q[::-1] for q in f]; w = _part(f+[[(x, y-.012, zz) for x, y, zz in reversed(q)] for q in f], p, X, 50.); out.append(w)
        out += fine([box((.34, .03, .26), (.05, y, s*.62), "enamel#2c2f32", bevel=0) for y in (.52, .82)]+[box((.06, .08, .05), (-1.28, 1.5, s*.8), "enamel#c97a1c", bevel=0)])
    return moved(flat(out), 0, 0, z, 180)

# ---- the market

GREEN_, ZINC, CREAM = "enamel#3d6457", "enamel#64857d", "boards#ddd5c3"

def arc(c, r, a0, a1, n, plane="xy"):
    pts = [(c[0]+r*math.cos(math.radians(a0+(a1-a0)*i/n)), c[1]+r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
    return [(x, y, c[2]) if plane == "xy" else (c[2], y, x) for x, y in pts]

def flat_ring(c, R, wide, mat, axis=Z, n=10):
    """A ring cast flat, for ironwork that there is a lot of."""
    w = Vector(axis); u = (Y if abs(w.y) < .9 else X).cross(w).normalized(); v = w.cross(u); c = Vector(c); at = lambda r, i, o: tuple(c+(u*math.cos(math.tau*i/n)+v*math.sin(math.tau*i/n))*r+w*o)
    return _part([f for i in range(n) for f in ([at(R-wide, i, .006), at(R+wide, i, .006), at(R+wide, i+1, .006), at(R-wide, i+1, .006)], [at(R-wide, i+1, -.006), at(R+wide, i+1, -.006), at(R+wide, i, -.006), at(R-wide, i, -.006)])], mat, None, 20.)

def bracket(at, way, r, mat=GREEN_):
    """A cast bracket in the corner of a post and a beam: a quarter ring, and rings that grow smaller in the corner behind it.
    `way` is the turn about y from +x. `at` is the corner."""
    b = [tube(arc((r, -r, 0), r, 90, 180, 6), .022, mat, 5, mid=3, skip=3)]+fine([flat_ring((r*.20, -r*.20, 0), r*.155, .012, mat, Z, 10), flat_ring((r*.50, -r*.105, 0), r*.075, .010, mat, Z, 7), flat_ring((r*.105, -r*.50, 0), r*.075, .010, mat, Z, 7)])
    return moved(b, *at, way)

def loaf(at, long, r, mat="render#b9783a", turn=0., seed=0):
    b = with_mid(blob((0, 0, 0), r, mat, .8, 1), blob((0, 0, 0), r, mat, .8, 0))
    for q in (b, b.mid): bmesh.ops.scale(q.bm, verts=q.bm.verts, vec=(long/(2*r), 1, 1))
    return fine([b.turn(turn).move(*at)]+[box((.012, .012, r*1.1), (0, r*.70, 0), "render#e8cf9c", bevel=0).turn(24).move(x=(k-1)*long*.2).turn(turn).move(*at) for k in range(3)])

def fish(at, long, mat="steel#9fb0b8", turn=0.):
    prof = [(0, 0), (long*.075, long*.08), (long*.115, long*.28), (long*.09, long*.55), (long*.03, long*.80), (long*.02, long*.84)]
    b = lathe(prof, mat, 7); b.smooth = 80.; b.turn(-90, Z); bmesh.ops.scale(b.bm, verts=b.bm.verts, vec=(1, .55, 1))
    t = card((long*.82, .0, 0), (long, .002, -long*.10), (long*.95, .002, 0), (long, .002, long*.10), mat); return fine([q.turn(turn).move(*at) for q in (b, t)])

STALLS = {"fruit": ("render#b83a34", 3), "bread": ("render#c98a2e", 5), "flowers": ("render#4b7a62", 7), "veg": ("render#5b7f3a", 9), "cheese": ("render#d2a63a", 11), "pottery": ("render#3f6d86", 13),
          "fish": ("render#35688c", 15), "citrus": ("render#d2702e", 17), "plants": ("render#56785a", 19), "honey": ("render#c08a2a", 21), "roots": ("render#8c4a3a", 23), "cloth": ("render#7a4a72", 25)}
def stall(kind):
    """A stall 3.6 m long, its customers at z = 0 and whoever keeps it behind: what it sells on a slope, a striped awning, a lamp."""
    tint, seed = STALLS[kind]; g = random.Random(seed); W, D = 3.6, 1.5; out = []; high = .84
    out += [box((W-.10, high-.06, .03), (0, (high-.06)/2, -.06), "boards#8f7250", bevel=0), box((W, .05, D), (0, high-.03, -D/2), "boards#a4845c", bevel=0)]+[box((.03, high-.06, D-.12), (s*(W/2-.07), (high-.06)/2, -D/2), "boards#8f7250", bevel=0) for s in (-1, 1)]+[box((W-.1, .03, D-.3), (0, .22, -D/2), "boards#7a6146", bevel=0)]
    out += [rod((s*(W/2-.05), 0, z), (s*(W/2-.05), y, z), .026, GREEN_, 7, mid=4) for s in (-1, 1) for z, y in ((-.04, 2.42), (-D+.04, 2.74))]
    out += [q for q in awning(-W/2-.05, W/2+.05, 2.80, -D-.02, 1.95, .46, (tint, "render#ece7da"), .22, .33)]
    # Goods on two steps that lean toward whoever is buying.
    slopes = [(-.24, high+.02, .44), (-.76, high+.17, .44)]
    if kind in ("fruit", "citrus", "veg", "roots"):
        mix_ = {"fruit": FRUIT, "citrus": ["render#e08a24", "render#e6c22e", "render#dd6f22", "render#a8b83a"], "veg": ["leaves#7da24a", "render#b8392c", "leaves#55803e", "render#4a2c4e", "leaves#94ae5c", "render#e07a26"], "roots": ["render#d8702a", "render#b48a5a", "render#8a2f4a", "render#c9b48a", "render#a8603a", "render#dcd2b4"]}[kind]
        for j, (z, y, d) in enumerate(slopes):
            for i in range(5):
                x = -1.36+.68*i; m = mix_[(i*2+j*3) % len(mix_)]; r = .058 if m.startswith("leaves") else (.036 if (i+j) % 3 == 0 else .046)
                out += fine(_box_open(.64, .15, d, "boards#b3925f").move(x, y, z))+coarse(box((.64, .13, d), (x, y+.065, z), "boards#b3925f", bevel=0))+heap((x, y+.11, z), .58, d-.05, m, r, .08, i+7*j)
                if (i+j) % 2 == 0: out += fine([box((.14, .10, .005), (x+.1, y+.30, z+d/2-.06), "render#22282a", bevel=0), rod((x+.1, y+.10, z+d/2-.06), (x+.1, y+.26, z+d/2-.06), .004, BARK, 4, mid=0), box((.08, .012, .002), (x+.1, y+.31, z+d/2-.056), "render#efe9da", bevel=0), box((.05, .012, .002), (x+.1, y+.285, z+d/2-.056), "render#efe9da", bevel=0)])
    elif kind == "bread":
        out += [coarse(box((3.2, .12, d), (0, y+.06, z), "render#b9783a", bevel=0)) for z, y, d in slopes]
        for j, (z, y, d) in enumerate(slopes):
            out += fine([box((3.4, .02, d+.02), (0, y+.01, z), "render#e9e2d0", bevel=0)])
            for i in range(9): k = (i+j) % 3; out += loaf((-1.5+.375*i, y+.09, z+g.uniform(-.04, .04)), (.30, .24, .34)[k], (.075, .11, .06)[k], ["render#b9783a", "render#9a5a2a", "render#cf9450"][k], 90+g.uniform(-14, 14) if k != 1 else 0, i)
        for i in range(2): out += [turned([(.13, 0), (.19, .34), (.18, .34), (.15, .20), (0, .20)], "boards#a87e48", 14, 6, (1.15+.36*i, high, -1.20))]+fine([rod((1.15+.36*i+g.uniform(-.09, .09), high+.15, -1.2+g.uniform(-.09, .09)), (1.15+.36*i+g.uniform(-.17, .17), high+.72, -1.2+g.uniform(-.12, .12)), .030, "render#c08444", 7, .018, mid=0, caps=True) for _ in range(7)])
    elif kind in ("flowers", "plants"):
        for j, (z, y, d) in enumerate(slopes):
            for i in range(6 if kind == "flowers" else 7):
                x = (-1.45+.58*i) if kind == "flowers" else (-1.5+.5*i)
                if kind == "flowers": out += pail((x, y, z), .11, .20, i+3*j)
                else: out += [turned([(.07, 0), (.10, .15), (.11, .16), (.11, .18), (.09, .18), (0, .16)], "render#b0603c", 11, 6, (x, y, z)), with_mid(blob((x, y+.28, z), .13, [LEAF, LEAF2, "leaves#6c8f7a"][(i+j) % 3], 1.1, 1), blob((x, y+.28, z), .15, LEAF2, 1.1, 0)), leafy((x, y+.28, z), .13, 20, [LEAF2, LEAF, "leaves#8fae9a"][(i+j) % 3], 1.2, .09, i+j)]+([blossoms((x, y+.28, z), .15, 7, BLOOMS[(i+j) % 6], 1.1, .03, i)] if i % 2 else [])
    elif kind == "fish":
        out += [_part([[(-1.66, high+.04, -.02), (1.66, high+.04, -.02), (1.66, high+.20, -1.05), (-1.66, high+.20, -1.05)]], "render#dfe9ec"), box((3.4, .07, .03), (0, high+.03, -.015), GALV, bevel=0), box((3.4, .20, .03), (0, high+.10, -1.07), GALV, bevel=0)]
        out += fine([blob((g.uniform(-1.6, 1.6), high+.05+.155*k, -.05-1.0*k), g.uniform(.03, .055), "render#eef4f5", .7, 0) for k in [g.random() for _ in range(48)]])
        for j in range(3):
            for i in range(9): x = -1.45+.36*i+.08*j; z = -.24-.32*j; out += fish((x, high+.075+.05*j, z+.10), (.34, .42, .28)[(i+j) % 3], ["steel#9fb0b8", "steel#c0766a", "steel#7f949c"][(i//3+j) % 3], 78+g.uniform(-8, 8))
        out += coarse([box((.9, .04, .24), (-1.05+1.05*i, high+.10+.05*j, -.24-.34*j), ["steel#9fb0b8", "steel#c0766a", "steel#7f949c"][(i+j) % 3], bevel=0) for i in range(3) for j in range(3)])+heap((1.35, high+.20, -.95), .4, .2, "render#e6c22e", .034, .05, 2)
    elif kind == "cheese":
        for j, (z, y, d) in enumerate(slopes):
            out += fine([box((3.4, .02, d), (0, y+.01, z), "boards#c2a06a", bevel=0)]); x = -1.5
            for i in range(7):
                r = (.17, .12, .15)[(i+j) % 3]; h = (.12, .09, .16)[(i*2+j) % 3]; c = ["render#e2b84a", "render#ecdcae", "render#b8603a", "render#d8cfae"][(i+j) % 4]; k = (i+2*j) % 3 == 0
                out += [with_mid(lathe([(0, 0), (r-.01, 0), (r, .015), (r, h-.015), (r-.01, h), (0, h)], c, 16, None, 270. if k else 360.), lathe([(0, 0), (r, 0), (r, h), (0, h)], c, 7)).move(x+.5*i-.02, y+.02, z)]
    elif kind == "honey":
        for j, (z, y, d) in enumerate(slopes):
            for i in range(13):
                for k in range(2): out += fine(cyl((-1.56+.26*i, y+.02, z+.10-.18*k), (-1.56+.26*i, y+.15, z+.10-.18*k), .045, ["glass#b8701c", "glass#8a2a24", "glass#c99a34"][(i//4+j) % 3], sides=9, bevel=0), cyl((-1.56+.26*i, y+.15, z+.10-.18*k), (-1.56+.26*i, y+.175, z+.10-.18*k), .048, ["render#efe9da", "render#b8433a"][(i//4) % 2], sides=9, bevel=0))
            out += coarse(box((3.3, .15, .28), (0, y+.085, z), "glass#b8701c", bevel=0), box((3.3, .02, .28), (0, y+.172, z), "render#efe9da", bevel=0))
    elif kind == "pottery":
        for j, (z, y, d) in enumerate(slopes):
            for i in range(8):
                x = -1.5+.43*i; r = (.09, .14, .07)[(i+j) % 3]; h = (.24, .11, .16)[(i+j) % 3]; c = ["enamel#7fa2a8", "enamel#d9cdb2", "enamel#b5683e", "enamel#4c6a74"][(i*3+j) % 4]
                out += [turned([(r*.55, 0), (r, h*.45), (r*.75, h*.85), (r*.9, h), (r*.8, h), (r*.6, h*.8), (0, h*.4)] if h > .12 else [(r*.4, 0), (r, h), (r*.95, h), (0, h*.35)], c, 14, 6, (x, y+.01, z))]
    else:
        cloth = ["render#7a2f3a", "render#d8a53c", "render#3f6d6a", "render#e6dcc2", "render#4c5a86", "render#b8674a", "render#6f8a5a", "render#c9a0a8"]
        for j, (z, y, d) in enumerate(slopes):
            for i in range(7):
                for k in range(3): out += fine(box((.40, .055, d-.08), (-1.45+.485*i, y+.04+.058*k, z), cloth[(i*3+k+j) % 8], bevel=.018, segments=2))
            out += coarse([box((.44, .17, d-.08), (-1.45+.485*i, y+.09, z), cloth[(i*3+j+1) % 8], bevel=0) for i in range(7)])
        for i in range(5): x = -1.3+.62*i; f = [[(x-.22, 2.42, -1.44), (x+.22, 2.42, -1.44), (x+.20, 1.62, -1.40), (x-.20, 1.62, -1.40)][::-1]]; out += [_part(f+[[(p, q, r-.006) for p, q, r in reversed(f[0])]], cloth[(i*3+2) % 8])]
    # A lamp, a balance, paper bags on a hook, and what came in this morning stacked behind.
    for x in (-.9, .9): out += [rod((x, 2.52, -.80), (x, 2.24, -.80), .006, IRON, 4, mid=0), with_mid(dish([(.17, 2.13), (.10, 2.20), (.035, 2.24), (0, 2.25)], "enamel#2f5a50", 14), dish([(.17, 2.13), (0, 2.25)], "enamel#2f5a50", 6)).move(x, 0, -.80), dish([(.17, 2.128), (0, 2.225)], "enamel#efe9da", 10, True).move(x, 0, -.80), blob((x, 2.13, -.80), .055, "lamp", 1., 1 if x < 0 else 0)]
    if kind not in ("cloth", "flowers", "plants"):
        x = 1.38; out += fine([rod((x, 2.40, -.30), (x, 1.98, -.30), .005, IRON, 4, mid=0), cyl((x, 1.86, -.33), (x, 1.86, -.27), .115, "enamel#e4e0d2", sides=16), cyl((x, 1.86, -.27), (x, 1.86, -.262), .10, "render#f2eee2", sides=16, bevel=0), box((.006, .08, .004), (x+.012, 1.885, -.258), "render#a8322c", bevel=0).turn(-18, Z, (x, 1.86, 0)), dish([(.15, 1.50), (.12, 1.44), (0, 1.42)], GALV, 14, True).move(x, 0, -.30), dish([(.15, 1.502), (.12, 1.443), (0, 1.424)], GALV, 14).move(x, 0, -.30)]+[rod((x, 1.75, -.30), (x+.14*math.cos(a), 1.50, -.30+.14*math.sin(a)), .004, IRON, 3, mid=0) for a in (.5, 2.6, 4.7)])
    for i in range(3): out += fine(crate((-1.35+.05*(i % 2), .27*i, -D-.32), .56, .25, .38, "boards#a98a60", 6*i-4))
    out += coarse(box((.58, .78, .40), (-1.33, .40, -D-.32), "boards#8f7450", bevel=0))
    return out

@prop
def market():
    """The hall: cast columns with brackets of rings, arched ribs, a roof of zinc in two spans each with a raised light along its ridge."""
    X_, Z_ = [-19.4, -9.7, 0., 9.7, 19.4], [-.4, -11.0, -21.6]; out = []; E_, UP, H = 20.4, 2.6, 5.6
    for x in X_:
        for z in Z_:
            out += [turned([(.24, -.5), (.24, .10), (.20, .14), (.20, .52), (.15, .60), (.115, .74), (.10, 3.70), (.14, 3.76), (.12, 3.84), (.19, 4.10), (.21, 4.14), (.21, 4.24)], GREEN_, 16, 7, (x, 0, z)), box((.44, .12, .44), (x, 4.30, z), GREEN_, bevel=0)]
            out += fine([box((.42, .10, .42), (x, .05, z), "granite#8a8782", bevel=.01, segments=1)]+[box((.018, 2.9, .012), (0, 2.15, .108), GREEN_, bevel=0).turn(45*k).move(x, 0, z) for k in range(8)]+[hoop((x, 3.60, z), .125, .016, BRASS, Y, 14, 4, None), hoop((x, .78, z), .135, .018, GREEN_, Y, 14, 4, None)])
            for way, ok in ((0, x < 19), (180, x > -19)):
                if ok: out += bracket((x+(.12 if way == 0 else -.12), 4.24, z), way, 1.15)
            for way, ok in ((-90, z < -1), (90, z > -21)):      # Toward +z and toward -z.
                if ok: out += bracket((x, 4.24, z+(.12 if way == -90 else -.12)), way, 1.15)
    for z in Z_: out += [box((2*E_-.3, .26, .16), (0, 4.42, z), GREEN_, bevel=0)]+fine([box((2*E_-.3, .05, .24), (0, y, z), GREEN_, bevel=0) for y in (4.28, 4.56)])
    for zc in (-H, -3*H):
        # The ribs, and the purlins that they carry.
        for x in X_:
            out += [tube([(x, 4.55+1.10*math.sin(math.pi*i/10), zc+5.05*math.cos(math.pi*i/10)) for i in range(11)], .045, GREEN_, 5, mid=3, skip=2)]+[rod((x, 4.70, zc+s*5.35), (x, 6.78, zc+s*.95), .04, GREEN_, 5, mid=3) for s in (-1, 1)]
            out += fine([rod((x, 5.62, zc), (x, 7.2, zc), .03, GREEN_, 5, mid=0), rod((x, 6.60, zc-1.25), (x, 6.60, zc+1.25), .028, GREEN_, 5, mid=0)]+[flat_ring((x, y, zc+s*d), r, .020, GREEN_, X, 14) for s in (-1, 1) for d, y, r in ((.46, 6.10, .40), (1.32, 6.02, .36), (2.10, 5.86, .28), (2.75, 5.70, .20), (3.25, 5.57, .13))])
        slope_ = lambda z: 4.8+UP*(1-abs(z-zc)/H)
        out += fine([box((2*E_-.4, .10, .06), (0, slope_(zc+s*d)-.14, zc+s*d), "boards#b9ab90", bevel=0) for s in (-1, 1) for d in (1.4, 2.8, 4.2)])
        for s in (-1, 1):
            a, b = zc+s*(H+(.5 if (s > 0) == (zc > -8) else 0.)), zc+s*.95
            out += slope((-E_-.25, slope_(a), a), (E_+.25, slope_(a), a), (E_+.25, slope_(b), b), (-E_-.25, slope_(b), b), ZINC, .07, CREAM)
            n = 44; faces = []; up_ = Vector((0, H, s*UP)).normalized()*.035
            for i in range(n+1): x = -E_-.2+(2*E_+.4)*i/n; p, q = Vector((x, slope_(a), a)), Vector((x, slope_(b), b)); w = Vector((.014, 0, 0)); faces += [[tuple(c) for c in (p-w, q-w, q-w+up_, p-w+up_)], [tuple(c) for c in (q+w, p+w, p+w+up_, q+w+up_)], [tuple(c) for c in (p-w+up_, q-w+up_, q+w+up_, p+w+up_)]]
            r_ = _part(faces, ZINC); r_.bm.normal_update()
            for f in r_.bm.faces:
                c = f.calc_center_median(); k = round((c.x+E_+.2)/((2*E_+.4)/n)); o = Vector((c.x-(-E_-.2+(2*E_+.4)*k/n), 0, 0)) if abs(f.normal.x) > .5 else up_
                if f.normal.dot(o) < 0: f.normal_flip()
            out += fine(r_)
            # The raised light: louvres under a little roof of its own.
            yl = slope_(b)+.62; out += [box((2*E_-1.6, .05, .05), (0, yl-.03, b-s*.06), GREEN_, bevel=0)]+[box((.07, .66, .07), (x, yl-.33, b-s*.06), GREEN_, bevel=0) for x in [-E_+.8+(2*E_-1.6)*i/8 for i in range(9)]]
            out += fine([box((2*E_-1.6, .018, .13), (0, yl-.54+.13*k, b-s*.06), "enamel#c9cdbf", bevel=0).turn(s*40, X, (0, yl-.54+.13*k, b-s*.06)) for k in range(4)])
            out += coarse(both([[(-E_+.8, yl-.60, b-s*.08), (E_-.8, yl-.60, b-s*.08), (E_-.8, yl-.04, b-s*.08), (-E_+.8, yl-.04, b-s*.08)]], "enamel#a5a99c"))
            out += slope((-E_+.4, yl-.05, b+s*.28), (E_-.4, yl-.05, b+s*.28), (E_-.4, yl+.55, zc), (-E_+.4, yl+.55, zc), ZINC, .05, CREAM)
        for s in (-1, 1): yl = slope_(zc+.95)+.62; out += both([[(s*(E_-.78), y, zc+z) for z, y in ((-.92, yl-.62), (.92, yl-.62), (.92, yl), (0, yl+.52), (-.92, yl))]], "boards#c9c2ae")
        # The ends: a fan of glass in iron.
        for s in (-1, 1):
            f = [(s*(E_-.05), 4.62, zc+H-.1), (s*(E_-.05), 4.62, zc-H+.1), (s*(E_-.05), slope_(zc-.95), zc-.95), (s*(E_-.05), slope_(zc+.95), zc+.95)]; out += [_part([f if s > 0 else f[::-1]], "glass#5a7478"), _part([[(x-s*.02, y, z) for x, y, z in (f[::-1] if s > 0 else f)]], "glass#5a7478")]
            spokes = [(math.cos(math.radians(a)), math.sin(math.radians(a))) for a in range(12, 180, 13)]
            out += fine([rod((s*E_, 4.62, zc), (s*E_, 4.62+q*k, zc+p*k), .022, GREEN_, 4, mid=0) for p, q in spokes for k in [min(H/max(abs(p), .01), UP/(q+UP*abs(p)/H))*.96]]+[tube([(s*E_, 4.62+k*math.sin(math.pi*i/14)*.55, zc+k*math.cos(math.pi*i/14)) for i in range(15)], .022, GREEN_, 4, mid=0) for k in (1.6, 3.2)])
            out += coarse([rod((s*E_, 4.62, zc), (s*E_, 4.62+q*k, zc+p*k), .03, GREEN_, 3, mid=0) for p, q in spokes[::3] for k in [min(H/max(abs(p), .01), UP/(q+UP*abs(p)/H))*.96]])
            out += [box((.12, .22, 2*H), (s*E_, 4.60, zc), GREEN_, bevel=0)]
            for t in (-1, 1): a, b = Vector((s*(E_+.24), slope_(zc+t*(H+.05))-.10, zc+t*(H+.05))), Vector((s*(E_+.24), slope_(zc+t*.95)-.10, zc+t*.95)); out += [_part([[tuple(c) for c in q] for q in ([a-Y*.10, b-Y*.10, b+Y*.13, a+Y*.13], [a+Y*.13-X*s*.05, b+Y*.13-X*s*.05, b-Y*.10-X*s*.05, a-Y*.10-X*s*.05])], "joinery#e6e1d6")]; g_ = out[-1]; g_.bm.normal_update(); bmesh.ops.reverse_faces(g_.bm, faces=[q for q in g_.bm.faces if (q.normal.x > 0) != (abs(q.calc_center_median().x) > E_+.215) and s > 0 or (q.normal.x < 0) != (abs(q.calc_center_median().x) > E_+.215) and s < 0])
    # A pointed valance along either front, and the name in the middle of the one on the square.
    for z, turn in ((.12, 0), (-22.52, 180)):
        n = 136; w = 2*E_/n; v = []
        for i in range(n): x = -E_+w*i; v += [[(x+.01, 4.40, 0), (x+.01, 4.18, 0), (x+w/2, 4.08, 0), (x+w-.01, 4.18, 0), (x+w-.01, 4.40, 0)], [(x+w-.01, 4.40, -.015), (x+w-.01, 4.18, -.015), (x+w/2, 4.08, -.015), (x+.01, 4.18, -.015), (x+.01, 4.40, -.015)]]
        out += moved([fine(_part(v, "joinery#e6e1d6"))[0], coarse(_part([[(-E_, 4.13, 0), (E_, 4.13, 0), (E_, 4.40, 0), (-E_, 4.40, 0)], [(E_, 4.13, -.01), (-E_, 4.13, -.01), (-E_, 4.40, -.01), (E_, 4.40, -.01)]], "joinery#d8d2c5"))[0], box((2*E_, .16, .07), (0, 4.46, 0), "joinery#e6e1d6", bevel=0)], 0, 0, z, turn)
    out += [box((6.4, .86, .10), (0, 4.62, .60), "joinery#234a41", bevel=0), sign("Market", -3.1, 3.1, 4.30, 4.94, .665, "joinery#234a41")]+[ring(-3.2, 3.2, 4.19, 5.05, .658, .05, "joinery#d8c48a")]
    out += [slab([(-3.3, 5.05), (3.3, 5.05), (0, 5.85)], .10, "joinery#234a41", bevel=0, plane="xy").move(z=.60), sign("apple", -.26, .26, 5.12, 5.62, .657, "joinery#234a41")]+[box((.06, .06, .42), (x, y, .36), IRON, bevel=0) for x in (-2.9, 2.9) for y in (4.36, 4.92)]
    # Lamps over the ways between the stalls.
    for x in (-14.5, -4.85, 4.85, 14.5): out += [rod((x, 4.30, -11.0), (x, 3.55, -11.0), .010, IRON, 4, mid=3), with_mid(dish([(.34, 3.28), (.20, 3.42), (.06, 3.50), (0, 3.55)], "enamel#2f5a50", 18), dish([(.34, 3.28), (0, 3.55)], "enamel#2f5a50", 7)).move(x, 0, -11.0), dish([(.34, 3.276), (0, 3.50)], "enamel#efe9da", 12, True).move(x, 0, -11.0), blob((x, 3.30, -11.0), .10, "lamp", 1., 1)]
    front, back = ["fruit", "bread", "flowers", "veg", "cheese", "pottery"], ["fish", "citrus", "plants", "honey", "roots", "cloth"]
    # Every other one of the front row looks out over the square, the rest and the back row in to the way between.
    for i in range(6):
        x = -15.4+6.2*i; one = stall(front[i]); out += moved(one, x, 0, -4.5) if i % 2 == 0 else moved(one, x, 0, -6.0, 180)
        out += moved(stall(back[i]), x, 0, -15.0)
    return out, {"reach": 1.6, "rays": 18}

# ---- the fountain, the bandstand, the field

def ripples(r0, r1, y, mat, n=40, m=8, amp=.012, seed=0):
    """Water that has been fallen into: rings that cross, each corner at its own height."""
    g = random.Random(seed); w = [(g.uniform(0, math.tau), g.uniform(1.6, 3.2)) for _ in range(5)]
    def make(n, m, amp):
        def at(j, i):
            r, a = r0+(r1-r0)*j/m, math.tau*(i % n)/n; x, z = r*math.cos(a), r*math.sin(a)
            return (x, y+amp*(sum(math.sin((x*math.cos(t)+z*math.sin(t))*k*2.2+t*5) for t, k in w)/2.2+math.sin(r*9.)*.6), z)
        return lying([[at(j, i), at(j, i+1), at(j+1, i+1), at(j+1, i)] for j in range(m) for i in range(n)], mat)
    p = with_mid(make(n, m, amp), make(16, 2, 0.)); p.smooth = p.mid.smooth = 80.; return p

def stream(a, b, rise, r=.014, mat="glass#dcebee", n=7):
    """A thread of falling water from a to b."""
    a, b = Vector(a), Vector(b); pts = [a.lerp(b, i/n)+Y*(4*rise*(i/n)*(1-i/n)) for i in range(n+1)]
    p = sweep(pts, [(math.cos(math.tau*i/5), math.sin(math.tau*i/5)) for i in range(5)], mat, scale=lambda t: r*(1+.9*t)); p.smooth = 80.
    return with_mid(p, sweep(pts[::3]+([pts[-1]] if n % 3 else []), [(math.cos(math.tau*i/3), math.sin(math.tau*i/3)) for i in range(3)], mat, scale=lambda t: r*(1.2+t)))

def fluted(prof, mat, lobes=18, sides=54, deep=.10):
    """A bowl whose side is gathered into lobes."""
    p = spun(prof, mat, sides); hi = max(r for r, _ in prof)
    for v in p.bm.verts:
        r = math.hypot(v.co.x, v.co.z)
        if r > .05: k = 1-deep*abs(math.sin(lobes/2*math.atan2(v.co.z, v.co.x)))**.7*min(1., r/hi)*(1 if v.co.y < max(y for _, y in prof)-.03 else .45); v.co.x *= k; v.co.z *= k
    p.smooth = 60.; return with_mid(p, spun(prof[::2]+([prof[-1]] if len(prof) % 2 == 0 else []), mat, 14))

def dolphin(at, turn, tall=1.15):
    """A dolphin on its chin, its tail in the air, as masons have always carved them."""
    path = [(.34, .10, 0), (.14, .06, 0), (-.06, .14, 0), (-.20, .34, 0), (-.18, .60, 0), (-.02, .82, 0), (.06, 1.02, 0)]; size = [.05, .13, .19, .175, .13, .075, .04]
    pts = [Vector(p)*tall for p in path]; k = lambda t: size[min(6, round(t*6))]*tall
    b = sweep(pts, [(math.cos(math.tau*i/9), math.sin(math.tau*i/9)*1.05) for i in range(9)], STONE, scale=k); b.smooth = 70.
    out = [with_mid(b, sweep(pts[::2]+[pts[-1]] if len(pts) % 2 == 0 else pts[::2], [(math.cos(math.tau*i/5), math.sin(math.tau*i/5)) for i in range(5)], STONE, scale=lambda t: size[min(6, round(t*3)*2)]*tall))]
    fin = lambda pts_, z0, z1: _part([[(p*tall, q*tall, z0+(z1-z0)*k_) for p, q, k_ in pts_], [(p*tall, q*tall, (z0+(z1-z0)*k_)-.012) for p, q, k_ in reversed(pts_)]], STONE, None, 20.)
    out += [fin([(.03, .96, 0), (.24, 1.10, 1.), (.12, 1.20, .6), (.05, 1.08, 0)], 0, s*.30*tall) for s in (-1, 1)]+fine([fin([(.05, .30, 0), (.20, .10, 1.), (-.05, .12, .3)], s*.14*tall, s*.36*tall) for s in (-1, 1)]+[fin([(-.36, .30, 0), (-.44, .52, 0), (-.28, .50, 0)], 0, 0)]+[blob((.17*tall, .16*tall, s*.12*tall), .022, STONE, 1., 1) for s in (-1, 1)])
    return moved(flat(out), *at, turn)

WATER = "glass#10292a"
@prop
def fountain():
    """Three basins of limestone. Water stands to within a hand of the rim of the lowest, which is a seat; four dolphins play into it."""
    zc = -6.; out = []
    out += [turned([(5.62, -.5), (5.62, .06), (5.52, .10), (5.50, .33), (5.58, .36), (5.62, .40), (5.60, .45), (5.10, .46), (5.06, .42), (5.06, .10)], STONE, 48, 20), annulus(5.60, 6.25, 40, .010, "setts#8d887f")]
    out += fine([box((.62, .17, .05), (0, .205, 5.50), "ashlar#c4bba9", bevel=.015, segments=1).turn(360*(i+.5)/36) for i in range(36)]+[box((.07, .25, .08), (0, .21, 5.50), "ashlar#a79e8c", bevel=.01, segments=1).turn(360*i/36) for i in range(36)])
    out += [ripples(.70, 5.06, .335, WATER, 40, 8, .030, 1)]
    out += [turned([(1.05, -.1), (1.05, .42), (.95, .48), (.78, .52), (.74, .66), (.50, .80), (.38, 1.02), (.34, 1.30), (.46, 1.55), (.50, 1.66), (.36, 1.86), (.33, 2.16), (.44, 2.36), (.62, 2.46)], STONE, 24, 9)]
    out += fine([slab([(-.07, .0), (.07, 0), (.10, .30), (.04, .46), (-.04, .46), (-.10, .30)], .05, "ashlar#c4bba9", bevel=.02, segments=1, plane="xy").move(0, .98, .40).turn(-6, X, (0, 1.2, .4)).turn(45*i) for i in range(8)])
    out += [fluted([(.40, 2.40), (.95, 2.46), (1.50, 2.62), (1.82, 2.78), (1.90, 2.84), (1.88, 2.89), (1.74, 2.86), (1.40, 2.74), (.40, 2.70)], STONE, 18, 54), ripples(.30, 1.78, 2.835, WATER, 28, 4, .008, 2)]
    out += [turned([(.40, 2.70), (.40, 2.90), (.26, 2.98), (.17, 3.12), (.15, 3.34), (.22, 3.50), (.30, 3.56)], STONE, 18, 8), fluted([(.20, 3.52), (.52, 3.58), (.80, 3.72), (.88, 3.79), (.86, 3.83), (.74, 3.79), (.20, 3.68)], STONE, 14, 42), ripples(.12, .80, 3.785, WATER, 20, 3, .006, 3)]
    out += [turned([(.13, 3.68), (.13, 3.86), (.09, 3.92), (.15, 4.02), (.17, 4.14), (.12, 4.26), (.04, 4.33), (0, 4.34)], STONE, 14, 7)]+fine([box((.02, .26, .03), (0, 4.12, .155), "ashlar#a79e8c", bevel=0).turn(360*i/12) for i in range(12)])
    for i in range(9): a = math.tau*(i+.5)/9; out += [stream((.84*math.cos(a), 3.80, .84*math.sin(a)), (1.18*math.cos(a), 2.85, 1.18*math.sin(a)), .10, .010)]
    for i in range(16):
        a = math.tau*(i+.5)/16; far = 2.62; out += [stream((1.86*math.cos(a), 2.87, 1.86*math.sin(a)), (far*math.cos(a), .34, far*math.sin(a)), .22, .013)]
        out += fine([blob((far*math.cos(a)+dx, .345, far*math.sin(a)+dz), r, "render#e6f0f1", .25, 1) for dx, dz, r in ((0, 0, .10), (.10, .05, .055), (-.06, .10, .05))])
    out += fine([stream((0, 4.33, 0), (.34*math.cos(a), 3.80, .34*math.sin(a)), .42, .008) for a in [math.tau*i/6 for i in range(6)]])
    for k in range(4):
        a = 90*k+45; u = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a)))); out += dolphin(tuple(u*3.95), 180-a)+[turned([(.62, .0), (.62, .34), (.50, .44), (0, .46)], STONE, 14, 7, tuple(u*3.95))]
        p = u*3.52+Y*.62; out += [stream(tuple(p), tuple(u*1.55+Y*.34), .75, .014)]
    g = random.Random(4)
    for i in range(9):
        a = g.uniform(0, math.tau); r = g.uniform(4.0, 4.7); x, z = r*math.cos(a), r*math.sin(a); k = g.uniform(.13, .20); t = g.uniform(0, math.tau)
        out += [with_mid(lying([[(x+k*math.cos(t+math.tau*j/11), .352, z+k*math.sin(t+math.tau*j/11)) for j in range(11)]+[(x, .352, z)]], "leaves#5f8a48"), lying([[(x+k*math.cos(math.tau*j/5), .356, z+k*math.sin(math.tau*j/5)) for j in range(5)]], "leaves#5f8a48"))]
        if i % 3 == 0: out += [blossoms((x, .36, z), .05, 7, "render#e6b9c6", .5, .05, i, .3)]
    return moved(out, 0, 0, zc)

def octagon(r, y): return [(r*math.cos(math.radians(22.5+45*k)), y, r*math.sin(math.radians(22.5+45*k))) for k in range(8)]
def prism(rows, mat, cap=False):
    """An eight-sided thing, from (radius, height) pairs, with its sides square to x and z."""
    faces = [[a, b, c, d] for (r, y), (s, z) in zip(rows, rows[1:]) for lo, hi in [(octagon(r, y), octagon(s, z))] for a, d, c, b in [(lo[k], lo[(k+1) % 8], hi[(k+1) % 8], hi[k]) for k in range(8)]]
    return _part(faces+([octagon(*rows[-1])[::-1]] if cap else []), mat, None, 20.)

@prop
def bandstand():
    """Eight cast columns on a plinth of stone, lace between them, and a roof of old copper that turns up at its eaves."""
    zc = -4.5; out = []; w, n_ = "enamel#e4dfd0", 8; ang = [22.5+45*k for k in range(8)]; at = lambda r, a, y=0.: Vector((r*math.cos(math.radians(a)), y, r*math.sin(math.radians(a))))
    out += [prism([(4.46, -.6), (4.46, .10), (4.36, .14), (4.36, .44), (4.46, .48), (4.46, .60)], STONE), prism([(4.44, .597), (4.45, .603)], "boards#a08a68", True)]
    out += fine([box((2.3, .20, .03), (0, .29, 4.36*math.cos(math.pi/8)+.005), "ashlar#c4bba9", bevel=.012, segments=1).turn(45*k) for k in range(8)])
    # Up from the front.
    for i in range(3): out.append(box((2.1, .148, .34*(3-i)), (0, .075+.15*i, 4.10+.17*(3-i)), STONE, bevel=.012, segments=1))
    for a in ang:
        p = at(3.95, a); out += [turned([(.15, .6), (.15, .66), (.11, .70), (.11, .92), (.075, 1.0), (.055, 1.14), (.050, 3.05), (.08, 3.09), (.065, 3.14), (.11, 3.30), (.11, 3.36)], w, 9, 5, tuple(p))]
        for s in (-1, 1): b = bracket((0, 0, 0), 0, .62, w); out += moved(b, *tuple(p+Y*3.36), -(a+s*112.5))
    for k in range(8):
        a, b = at(3.95, ang[k]), at(3.95, ang[(k+1) % 8]); d = b-a; mid = a.lerp(b, .5); turn = math.degrees(math.atan2(-d.z, d.x)); long = d.length; front = abs(mid.x) < .1 and mid.z > 0
        lace = [box((long, .07, .07), (0, y, 0), w, bevel=0) for y in (3.40, 3.72)]+fine([flat_ring((-long/2+long*(i+.5)/9, 3.56, 0), .125, .015, w, Z, 8) for i in range(8)]+[box((.02, .28, .02), (-long/2+long*i/8, 3.56, 0), w, bevel=0) for i in range(1, 8)])+coarse(_part([[(-long/2, 3.50, .0), (long/2, 3.50, .0), (long/2, 3.62, .0), (-long/2, 3.62, .0)], [(long/2, 3.50, -.01), (-long/2, 3.50, -.01), (-long/2, 3.62, -.01), (long/2, 3.62, -.01)]], w))
        if not front: lace += [rod((-long/2, 1.50, 0), (long/2, 1.50, 0), .028, w, 7, mid=4), rod((-long/2, .74, 0), (long/2, .74, 0), .016, w, 5, mid=3)]+fine([rod((-long/2+long*i/12, .74, 0), (-long/2+long*i/12, 1.50, 0), .010, w, 3, mid=0) for i in range(1, 12)]+[flat_ring((-long/2+long*(i+.5)/6, 1.38, 0), .085, .010, w, Z, 8) for i in range(6)])+coarse([rod((-long/2+long*i/6, .74, 0), (-long/2+long*i/6, 1.50, 0), .012, w, 3, mid=0) for i in range(1, 6)])
        out += moved(lace, *tuple(mid), turn)
    cu = "render#7fa592"; prof = [(4.78, 3.66), (4.30, 3.86), (3.30, 4.34), (2.20, 4.78), (1.30, 5.12), (.62, 5.44), (.50, 5.62)]
    out += [prism([(4.70, 3.56), (4.78, 3.60), (4.78, 3.66)], cu), prism(prof, cu), prism([(4.72, 3.70), (3.30, 4.24), (.7, 5.2)][::-1], CREAM), prism([(.50, 5.62), (.42, 5.66), (.42, 5.96), (.62, 6.02), (.30, 6.26), (.06, 6.44)], cu)]
    for q in out[-2:-1]: q.bm.normal_update(); bmesh.ops.reverse_faces(q.bm, faces=[f for f in q.bm.faces if f.normal.y > 0])
    for k in range(8):
        for t in (0., 1/3, 2/3):
            pts = []
            for r, y in prof: a, b = Vector(octagon(r, y)[k]), Vector(octagon(r, y)[(k+1) % 8]); pts.append(a.lerp(b, t)+Y*.012)
            if t: pts = pts[:5]
            out += [tube(pts, .030 if t == 0 else .014, cu, 5 if t == 0 else 4, mid=3 if t == 0 else 0)] if t == 0 else fine(tube(pts, .014, cu, 3, mid=0))
    out += [turned([(.05, 6.40), (.09, 6.50), (.05, 6.60), (.02, 6.66), (.015, 7.0), (0, 7.04)], BRASS, 10, 5)]+fine([turned([(.13, 3.60), (.10, 3.64)], cu, 8, at=tuple(at(4.76, a))) for a in ang])
    # A lamp, and what the band has left out for tonight.
    out += [rod((0, 5.1, 0), (0, 3.22, 0), .012, IRON, 5, mid=3), blob((0, 3.06, 0), .17, "lamp", 1., 2), turned([(.03, 3.24), (.12, 3.20), (.14, 3.16)], BRASS, 12, 6)]
    for x, z, t in ((-1.5, -1.3, 150), (0., -1.9, 180), (1.5, -1.2, 208)):
        out += moved(chair("enamel#2b2f33"), x, .6, z, t+180)
        s_ = [rod((0, 0, 0), (0, 1.05, 0), .012, IRON, 5, mid=3), box((.46, .32, .012), (0, 1.16, 0), IRON, bevel=0).turn(-24, X, (0, 1.05, 0)), *fine([box((.36, .26, .004), (0, 1.17, .012), "render#efe9da", bevel=0).turn(-24, X, (0, 1.05, 0))]+[rod((0, .10, 0), (.24*math.cos(a), 0, .24*math.sin(a)), .009, IRON, 4, mid=0) for a in (.4, 2.5, 4.6)])]
        for q in s_: q.turn(180, Y)
        u = Vector((0, 0, .62)); u.rotate(Matrix.Rotation(math.radians(t+180), 3, 'Y')); out += moved(s_, x+u.x, .6, z+u.z, t+180)
    return moved(out, 0, 0, zc)

@prop
def goals():
    """A field's two goals in their nets, its flags, the pavilion with a veranda along it, and three steps of benches beside."""
    out = []; w = "enamel#ece9e0"; net = "render#dcd8cc"
    for s in (-1, 1):
        x, z0, z1 = s*45., -33.7, -26.3; back = x+s*1.84
        out += [rod((x, -1.2, z), (x, 2.44, z), .06, w, 10, mid=5) for z in (z0, z1)]+[rod((x, 2.44, z0-.06), (x, 2.44, z1+.06), .06, w, 10, mid=5, caps=True)]+[rod((x, 2.44, z), (x+s*.85, 2.40, z), .025, w, 6, mid=3) for z in (z0, z1)]+[rod((x+s*.85, 2.40, z), (back, -.3, z), .025, w, 6, mid=3) for z in (z0, z1)]
        f = []; t = .008; line = lambda p, q, n: [[tuple(Vector(p)-Vector(n)*t), tuple(Vector(q)-Vector(n)*t), tuple(Vector(q)+Vector(n)*t), tuple(Vector(p)+Vector(n)*t)]]
        for i in range(31): z = z0+(z1-z0)*i/30; f += line((x+s*.85, 2.38, z), (back, 0, z), (0, 0, 1))+line((x, 2.42, z), (x+s*.85, 2.38, z), (0, 0, 1))
        for i in range(11): k = i/10; f += line((x+s*(.85+0.99*k), 2.38*(1-k), z0), (x+s*(.85+0.99*k), 2.38*(1-k), z1), (s*.5, .9, 0))
        for i in range(1, 4): f += line((x+s*.85*i/4, 2.41, z0), (x+s*.85*i/4, 2.41, z1), (1, 0, 0))
        for z in (z0, z1):
            for i in range(10): k = i/10; f += line((x, 2.38*k, z), (x+s*(.85+0.99*(1-k)), 2.38*k, z), (0, 1, 0))
            for i in range(1, 8): d = 1.84*i/8; f += line((x+s*d, 0, z), (x+s*d, 2.38*min(1., (1.84-d)/0.99), z), (1, 0, 0))
        out += fine(both(f, net))
    for x in (-45.5, 45.5):
        for z in (-51., -9.): out += [rod((x, -1., z), (x, 1.5, z), .016, w, 6, mid=3), card((x, 1.20, z), (x+.25, 1.29, z+.04), (x+.25, 1.42, z+.04), (x, 1.5, z), "render#c8452e")]
    # The pavilion: boards under a pitched roof, windows along the front, a veranda to watch from.
    W, Zf, Zb, H = 24., -53., -59., 3.4; front = Wall("TIMBER", W, "lobby"); b_ = "boards#d9d2c0"
    holes = {}
    for i in range(front.bays):
        x0, x1, y0, y1 = front.window(i, 0); holes[i] = (x0, x1, .92, 2.55)
    doors = (3, 8, 12); out += [box((W, 1.8, 6.0), (0, -.9, (Zf+Zb)/2), "brick#8a5240", bevel=0)]
    for z, turn in ((Zf, 0), (Zb, 180)):
        side = sheet(rect(-W/2, W/2, 0, H), [rect(a, b, .0 if i in doors and turn == 0 else c, d) for i, (a, b, c, d) in holes.items() if turn == 0 or i % 3 == 1], b_, 0., .10, "joinery#e6e1d6")
        for i, (a, b, c, d) in holes.items():
            if turn == 0 and i in doors: side += door((a+b)/2, .02, b-a, 2.5, -.07, "joinery:accent")
            elif turn == 0 or i % 3 == 1: side += bars(a, b, c, d, -.06, "joinery#e6e1d6", .05, .05, 2, 2)+[pane(rect(a, b, c, d), front, -.085)]+fine(box((b-a+.12, .05, .12), ((a+b)/2, c-.02, .04), "joinery#e6e1d6", bevel=0))
        out += moved(side, 0, 0, z, turn)
    G = 1.75
    for s in (-1, 1): p = [(s*W/2, 0, Zf), (s*W/2, 0, Zb), (s*W/2, H, Zb), (s*W/2, H+G, (Zf+Zb)/2), (s*W/2, H, Zf)]; out += [_part([p if s > 0 else p[::-1]], b_, Z)]
    m = (Zf+Zb)/2; out += slope((-W/2-.4, H-.18, Zf+.6), (W/2+.4, H-.18, Zf+.6), (W/2+.4, H+G, m), (-W/2-.4, H+G, m), "slate", .10)+slope((W/2+.4, H-.18, Zb-.6), (-W/2-.4, H-.18, Zb-.6), (-W/2-.4, H+G, m), (W/2+.4, H+G, m), "slate", .10)+ridge(-W/2-.4, W/2+.4, H+G, m, "slate", .10)
    out += slope((-W/2-.2, 2.62, Zf+2.65), (W/2+.2, 2.62, Zf+2.65), (W/2+.2, 3.20, Zf+.02), (-W/2-.2, 3.20, Zf+.02), "slate", .07, "boards#e4ddcc")+[box((W, .16, 2.5), (0, -.045, Zf+1.25), "boards#a08a68", bevel=0), box((W, 1.2, 2.4), (0, -.65, Zf+1.22), "brick#8a5240", bevel=0)]
    for i in range(9):
        x = -W/2+.15+(W-.3)*i/8; out += [box((.10, 2.66, .10), (x, 1.30, Zf+2.42), "joinery#e6e1d6", bevel=0)]
        for s, ok in ((0, i < 8), (180, i > 0)): out += moved(fine(tube(arc((.42, -.42, 0), .42, 90, 180, 5), .02, "joinery#e6e1d6", 4, mid=0)), x+(.05 if s == 0 else -.05), 2.60, Zf+2.42, s) if ok else []
        if i < 8 and i not in (1, 4, 6): x1 = -W/2+.15+(W-.3)*(i+1)/8; out += [box((x1-x-.1, .06, .07), ((x+x1)/2, 1.02, Zf+2.42), "joinery#e6e1d6", bevel=0), box((x1-x-.1, .05, .05), ((x+x1)/2, .28, Zf+2.42), "joinery#e6e1d6", bevel=0)]+fine([box((.045, .70, .02), (x+.05+(x1-x-.1)*(j+.5)/18, .65, Zf+2.42), "joinery#e6e1d6", bevel=0) for j in range(18)])
        elif i in (1, 4, 6): x1 = -W/2+.15+(W-.3)*(i+1)/8; out += [box((x1-x-.3, .10, .40), ((x+x1)/2, -.035, Zf+2.70), STONE, bevel=0)]
    # A clock in a gable of its own.
    out += [box((2.2, 1.1, 1.8), (0, 4.0, Zf-.55), b_, bevel=0)]+[_part([[(-1.1, 4.55, Zf+.35), (1.1, 4.55, Zf+.35), (0, 5.45, Zf+.35)]], b_)]+slope((-1.35, 4.36, Zf-1.6), (-1.35, 4.36, Zf+.6), (0, 5.50, Zf+.6), (0, 5.50, Zf-1.6), "slate", .06)+slope((1.35, 4.36, Zf+.6), (1.35, 4.36, Zf-1.6), (0, 5.50, Zf-1.6), (0, 5.50, Zf+.6), "slate", .06)
    out += [cyl((0, 4.42, Zf+.34), (0, 4.42, Zf+.40), .46, "enamel#2b2f33", sides=24), cyl((0, 4.42, Zf+.40), (0, 4.42, Zf+.412), .41, "enamel#efece2", sides=24, bevel=0)]+fine([box((.018, .07, .006), (0, .35, 0), DARKER, bevel=0).turn(30*k, Z).move(0, 4.42, Zf+.415) for k in range(12)]+[box((.028, .24, .006), (0, .10, 0), DARKER, bevel=0).turn(-58, Z).move(0, 4.42, Zf+.42), box((.020, .34, .006), (0, .15, 0), DARKER, bevel=0).turn(64, Z).move(0, 4.42, Zf+.43)])
    # Benches in three steps to either side.
    for s in (-1, 1):
        for k in range(3):
            z = Zf+1.6-.85*k; y = .44+.40*k; out += [box((7.4, .05, .34), (s*17.4, y-.02, z), BARK, bevel=0)]+[box((.10, y+1.1, .28), (s*17.4+dx, (y-1.1)/2-.02, z), "concrete#a29d94", bevel=0) for dx in (-3.4, 0, 3.4)]
            if k: out += [box((7.4, .05, .50), (s*17.4, y-.44, z+.42), "boards#93836a", bevel=0)]
        out += [rod((s*17.4-3.7, 2.35, Zf-.45), (s*17.4+3.7, 2.35, Zf-.45), .025, GALV, 6, mid=3)]+[rod((s*17.4+dx, .2, Zf-.45), (s*17.4+dx, 2.35, Zf-.45), .025, GALV, 6, mid=3) for dx in (-3.7, 0, 3.7)]
    return out

if __name__ == "__main__": main()

"""Modelling for the campus's props, in the game's own axes: metres, +x right, +y up, +z toward the viewer.

A prop is a list of parts, each a bmesh made by box(), lathe(), sweep() ... with a finish (a name in
sim/expedition/finishes.gd or an area's FINISHES) and a grain direction. export() joins them, rounds
shading by face area, lays UVs in metres with u along the grain, bakes how open each corner is into
COLOR.r, and writes assets/campus/props/NAME.glb with one surface to a finish.

    import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
    from kit import *

    @prop
    def bench():
        return [box((1.8, .05, .4), (0, .43, 0), "wood", bevel=.006)]

    main()
"""
import math, random, sys, pathlib, zlib
import bmesh, bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from lined import line

PROPS = {}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

def prop(f):
    PROPS[f.__name__] = f
    return f

class Part:
    """A bmesh in game axes with a finish. `grain` None follows the part's longest side. `shift` is where its
    UVs start, None for a place of its own on the tile."""
    shift = None
    def __init__(self, bm, mat, grain=None, smooth=40.):
        self.bm, self.mat, self.grain, self.smooth = bm, mat, grain, smooth
        self.piece = random.Random(len(bm.verts)*7919+zlib.crc32(mat.encode()) % 997).random()

    def move(self, x=0., y=0., z=0.):
        bmesh.ops.translate(self.bm, verts=self.bm.verts, vec=(x, y, z)); return self

    def turn(self, degrees, axis=Y, about=(0, 0, 0)):
        bmesh.ops.rotate(self.bm, verts=self.bm.verts, cent=about, matrix=Matrix.Rotation(math.radians(degrees), 3, axis)); return self

    def copy(self, x=0., y=0., z=0., piece=None):
        p = Part(self.bm.copy(), self.mat, self.grain, self.smooth)
        p.piece = random.random() if piece is None else piece
        return p.move(x, y, z)

    def mirror(self, axis=X):
        """A copy mirrored in the plane through the origin."""
        p = self.copy()
        bmesh.ops.scale(p.bm, verts=p.bm.verts, vec=[-1. if axis[i] else 1. for i in range(3)])
        bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
        return p

    def as_(self, mat, grain=None):
        self.mat = mat; self.grain = grain or self.grain; return self

def bevelled(bm, width, segments=2, angle=30.):
    """Round every edge sharper than `angle`."""
    if width <= 0: return bm
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(angle)]
    bmesh.ops.bevel(bm, geom=edges, offset=width, segments=segments, profile=.5, affect='EDGES', clamp_overlap=True)
    return bm

def box(size, at=(0, 0, 0), mat="metal", bevel=.004, segments=2, grain=None):
    """A box `size` with its middle at `at`."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.)
    bmesh.ops.scale(bm, verts=bm.verts, vec=size)
    bevelled(bm, min(bevel, min(size)*.45), segments)
    return Part(bm, mat, grain).move(*at)

def cushion(size, at=(0, 0, 0), mat="cloth", puff=.02, round_=.03, cuts=5, dish=0.):
    """Upholstery: a soft-edged box whose top swells by `puff`, less a `dish` for whoever sits there."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=cuts, use_grid_fill=True)
    h = Vector(size)*.5
    for v in bm.verts:
        c = Vector((v.co.x*2, v.co.y*2, v.co.z*2))
        p = Vector((c.x*h.x, c.y*h.y, c.z*h.z))
        core = Vector([max(-h[i]+round_, min(h[i]-round_, p[i])) for i in range(3)])
        d = p-core
        v.co = core+(d.normalized()*round_ if d.length > 1e-6 else d)
        if c.y > .5:
            swell = (1-c.x**4)*(1-c.z**4)
            v.co.y += puff*swell-dish*math.exp(-3.5*(c.x**2+c.z**2))
    return Part(bm, mat, None, 80.).move(*at)

def cyl(a, b, radius, mat="metal", end=None, sides=20, bevel=.002, grain=None):
    """A round bar from a to b, `end` its radius at b, its rims eased."""
    a, b = Vector(a), Vector(b); y = b-a; long = y.length; r1 = radius if end is None else end
    e = min(bevel, radius*.4, long*.3)
    prof = [(0, 0), (max(radius-e, 0), 0), (radius, e), (r1, long-e), (max(r1-e, 0), long), (0, long)]
    prof = [q for q, was in zip(prof, [None]+prof) if q != was]
    p = lathe(prof, mat, sides, grain or y.normalized())
    rot = Vector((0, 1, 0)).rotation_difference(y.normalized()).to_matrix()
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=rot)
    return p.move(*a)

def lathe(profile, mat="metal", sides=32, grain=None, sweep_=360.):
    """Turn (radius, height) points about +y."""
    bm = bmesh.new(); n = sides if sweep_ == 360. else sides+1; rings = []
    for r, y in profile:
        if r < 1e-6: rings.append([bm.verts.new((0, y, 0))]*n)
        else: rings.append([bm.verts.new((r*math.cos(math.radians(sweep_)*i/sides), y, r*math.sin(math.radians(sweep_)*i/sides))) for i in range(n)])
    for lo, hi in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i+1) % n
            f = []
            for v in (lo[i], hi[i], hi[j], lo[j]):
                if v not in f: f.append(v)
            if len(f) > 2: bm.faces.new(f)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, grain or Y, 35.)

def sweep(path, shape, mat="metal", closed=False, grain=None, scale=None):
    """Draw `shape`, a radius or a closed list of (x, y), along `path`; joints are mitred. `scale(t)`
    sizes it on the way. Round bends come from bend()."""
    if isinstance(shape, (int, float)):
        n = 12; shape = [(shape*math.cos(2*math.pi*i/n), shape*math.sin(2*math.pi*i/n)) for i in range(n)]
    pts = [Vector(p) for p in path]; m = len(pts); bm = bmesh.new(); rings = []
    way = [(pts[(i+1) % m]-pts[i]).normalized() for i in range(m if closed else m-1)]
    if not closed: way.append(way[-1])
    up = Y if abs(way[0].y) < .9 else X
    side = way[0].cross(up).normalized()
    for i in range(m):
        into = way[i-1] if (i > 0 or closed) else way[0]; out = way[i]
        mid = (into+out).normalized()
        side = (side-out*side.dot(out)).normalized(); top = side.cross(out)
        k = scale(i/(m-1)) if scale else 1.
        ring = []
        for x, y in shape:
            d = (side*x+top*y)*k
            d -= out*(d.dot(mid)/max(out.dot(mid), .3))
            ring.append(bm.verts.new(pts[i]+d))
        rings.append(ring)
    n = len(shape)
    for a, b in list(zip(rings, rings[1:]))+([(rings[-1], rings[0])] if closed else []):
        for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    if not closed: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, mat, grain, 35.)

def bend(points, radius, steps=6):
    """Points of a path with its corners rounded to `radius`, for sweep()."""
    pts = [Vector(p) for p in points]; out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, v = (a-b).normalized(), (c-b).normalized(); half = u.angle(v)/2
        d = min(radius/math.tan(half), (a-b).length*.5, (c-b).length*.5)
        p, q = b+u*d, b+v*d
        for i in range(steps+1):
            t = i/steps; out.append(p.lerp(b, t).lerp(b.lerp(q, t), t))
    return out+[pts[-1]]

def slab(outline, thick, mat="metal", bevel=.003, segments=2, plane="xz", grain=None):
    """A flat shape cut from sheet: `outline` (anticlockwise) in the named plane, centred on it."""
    axes = {"xz": (X, Z, Y), "xy": (X, Y, Z), "zy": (Z, Y, X)}[plane]; bm = bmesh.new()
    lo = [bm.verts.new(axes[0]*a+axes[1]*b-axes[2]*thick*.5) for a, b in outline]
    face = bm.faces.new(lo)
    top = bmesh.ops.extrude_face_region(bm, geom=[face])
    bmesh.ops.translate(bm, verts=[v for v in top["geom"] if isinstance(v, bmesh.types.BMVert)], vec=axes[2]*thick)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bevelled(bm, min(bevel, thick*.45), segments)
    return Part(bm, mat, grain)

def rounded(w, h, r, steps=5):
    """The outline of a rectangle with round corners, for slab() and sweep()."""
    out = []
    for cx, cy, a0 in ((w/2-r, h/2-r, 0), (-w/2+r, h/2-r, 90), (-w/2+r, -h/2+r, 180), (w/2-r, -h/2+r, 270)):
        for i in range(steps+1):
            a = math.radians(a0+90*i/steps); out.append((cx+r*math.cos(a), cy+r*math.sin(a)))
    return out

def screws(points, normal, radius=.006, mat="metal", sides=10):
    """Button heads standing on a surface."""
    n = Vector(normal)
    return [cyl(Vector(p)-n*radius*.2, Vector(p)+n*radius*.55, radius, mat, end=radius*.7, sides=sides, bevel=radius*.2) for p in points]

def refine(part, longest):
    """Cut a part's long faces up so that baked shading has corners to live on."""
    for _ in range(6):
        edges = [e for e in part.bm.edges if e.calc_length() > longest]
        if not edges: break
        bmesh.ops.subdivide_edges(part.bm, edges=edges, cuts=1, use_grid_fill=True)
    return part

def _grain(part):
    if part.grain is not None: return Vector(part.grain).normalized()
    lo = [min(v.co[i] for v in part.bm.verts) for i in range(3)]; hi = [max(v.co[i] for v in part.bm.verts) for i in range(3)]
    size = [hi[i]-lo[i] for i in range(3)]
    return (X, Y, Z)[size.index(max(size))]

def _hemisphere(n):
    out = []
    for i in range(n):
        u = (i+.5)/n; a = i*2.399963; r = math.sqrt(u)
        out.append((r*math.cos(a), r*math.sin(a), math.sqrt(1-u)))
    return out

def export(name, parts, out, floor=True, reach=.5, rays=48, shade=.85, around=()):
    """Write the prop. `floor` darkens what is close to the ground it stands on; `reach` is how far
    (m) one part shades another. The parts `around` it shade it too and are not written."""
    flat = []
    def walk(p):
        if isinstance(p, Part): flat.append(p)
        else:
            for q in p: walk(q)
    walk(parts)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = sorted({p.mat for p in flat}); whole = bmesh.new()
    uv = whole.loops.layers.uv.new("UVMap"); col = whole.loops.layers.float_color.new("Color")
    for p in flat:
        g = _grain(p); p.bm.normal_update(); index = {}
        shift = p.shift or (p.piece*7.3, (p.piece*91.7) % 1*5.1)
        for v in p.bm.verts: index[v] = whole.verts.new(v.co)
        for f in p.bm.faces:
            try: q = whole.faces.new([index[v] for v in f.verts])
            except ValueError: continue
            q.smooth = True; q.material_index = mats.index(p.mat); n = f.normal
            t = g-n*g.dot(n)
            if t.length < .2:
                o = Y if abs(n.y) < .7 else X; t = o-n*o.dot(n)
            t.normalize(); b = n.cross(t)
            for loop in q.loops:
                loop[uv].uv = (loop.vert.co.dot(t)+shift[0], loop.vert.co.dot(b)+shift[1]); loop[col] = (1, 1, p.piece, 1)
        for e in p.bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(p.smooth):
                k = whole.edges.get([index[v] for v in e.verts])
                if k: k.smooth = False
    whole.normal_update(); whole.verts.index_update()
    near = whole.copy()
    for p in around:
        index = {v: near.verts.new(v.co) for v in p.bm.verts}
        for f in p.bm.faces: near.faces.new([index[v] for v in f.verts])
    tree = BVHTree.FromBMesh(near); dirs = _hemisphere(rays); seen = {}
    for f in whole.faces:
        for loop in f.loops:
            key = (loop.vert.index, tuple(round(c, 1) for c in f.normal)); ao = seen.get(key)
            if ao is None:
                n = f.normal; t = (X if abs(n.x) < .7 else Y).cross(n).normalized(); b = n.cross(t)
                at = loop.vert.co.lerp(f.calc_center_median(), .02)+n*.0015; hit = 0.
                for x, y, z in dirs:
                    d = t*x+b*y+n*z; far = tree.ray_cast(at, d, reach)[3]
                    if floor and d.y < -1e-3 and at.y >= 0:
                        down = at.y/-d.y
                        if down < reach and (far is None or down < far): far = down
                    if far is not None: hit += 1.-far/reach
                ao = seen[key] = 1.-shade*hit/rays
            c = loop[col]; loop[col] = (ao, 1, c[2], 1)
    for v in whole.verts: v.co = Vector((v.co.x, -v.co.z, v.co.y))
    mesh = bpy.data.meshes.new(name); whole.to_mesh(mesh)
    for m in mats: mesh.materials.append(bpy.data.materials.new(m))
    mesh.color_attributes.active_color = mesh.color_attributes["Color"]; mesh.color_attributes.render_color_index = 0
    obj = bpy.data.objects.new(name, mesh); bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj; obj.select_set(True)
    w = obj.modifiers.new("w", 'WEIGHTED_NORMAL'); w.keep_sharp = True; w.weight = 80
    tri = obj.modifiers.new("t", 'TRIANGULATE'); tri.keep_custom_normals = True
    path = pathlib.Path(out).resolve()/f"{name}.glb"; path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_apply=True, export_yup=True, export_normals=True,
        export_tangents=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_skins=False)
    more = line(path)
    tris = sum(len(p.vertices)-2 for p in mesh.polygons)
    lo = [min(v.co[i] for v in mesh.vertices) for i in range(3)]; hi = [max(v.co[i] for v in mesh.vertices) for i in range(3)]
    print("PROP %s %d tris, %d lined, %s, x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f, %d KB" % (name, tris, more, "+".join(mats),
        lo[0], hi[0], lo[2], hi[2], -hi[1], -lo[1], path.stat().st_size//1024), flush=True)

def main():
    argv = sys.argv[sys.argv.index("--")+1:]; out = argv[0]
    for name in argv[1:] or list(PROPS):
        random.seed(name); made = PROPS[name](); extra = {}
        if isinstance(made, tuple): made, extra = made
        export(name, made, out, **extra)

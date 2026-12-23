"""Shared helpers for the instrument sites (radio_sites.py and any later site script).

Importing this has no side effect. Author in Godot axes: x WEST, y UP, z NORTH, metres,
the structure's datum at y = 0. P() is the one place they become Blender's.

Two layers:
  P, nm, pivot        frames and names.
  Kit                 a mesh writer bound to a node. It appends straight into one mesh per
                      (node, material), because a lattice is thousands of members and one
                      Blender object each makes the join take minutes.

A Kit's solids are closed and wound outward; `solid` measures the signed volume and turns
the faces if they were given inside out, so a mirrored part needs no thought.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import empty, material, reset_scene
from common import M as PALETTE
from common import build_materials, export, optimise, out_path, srgb

TAU = math.tau
_count = [0]


def nm(p='p'):
    _count[0] += 1
    return f'{p}_{_count[0]}'


def P(x, y, z):
    """Godot (x, up, z) to Blender (x, -z, up)."""
    return (x, -z, y)


def stage(name):
    return empty(f'stage_{name}', (0, 0, 0))


def pivot(name, x, y, z, parent):
    """A driven node at a Godot position, carrying identity rotation."""
    return empty(name, P(x, y, z), parent)


def polar(r, a, y=0.0):
    """A point on a circle about +Y: a = 0 is +Z and grows toward +X."""
    return (r * math.sin(a), y, r * math.cos(a))


def mirror_x():
    return Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))


def yaw(a, x=0.0, y=0.0, z=0.0):
    """Turn about +Y by a, then move: local +Z ends up along polar(1, a)."""
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(a, 4, 'Y')


def arc(cu, cv, r, a0, a1, n):
    """n + 1 points (u, v) of an arc in a drawing plane, angles from +u toward +v."""
    return [(cu + r * math.cos(a0 + (a1 - a0) * i / n), cv + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


class _Batch:
    def __init__(self, par, mat):
        self.par, self.mat = par, mat
        self.verts, self.faces, self.smooth, self.normals = [], [], [], {}


_batches = {}


class Kit:
    def __init__(self, par, M, xf=None):
        self.par, self.M = par, M
        self.xf = xf or Matrix()
        self.flip = self.xf.to_3x3().determinant() < 0

    def at(self, m):
        """The same node seen through another transform (Godot axes)."""
        return Kit(self.par, self.M, self.xf @ m)

    def add(self, mat, verts, faces, smooth=False, normals=None):
        b = _batches.setdefault((self.par.name, mat), _Batch(self.par, self.M[mat]))
        base = len(b.verts)
        xf = self.xf
        b.verts.extend(P(*(xf @ Vector(v))) for v in verts)
        rot = xf.to_3x3()
        for i, f in enumerate(faces):
            idx = [base + k for k in f]
            ns = None
            if normals is not None:
                ns = [P(*(rot @ Vector(normals[k]))) for k in f]
            if self.flip:
                idx.reverse()
                if ns:
                    ns.reverse()
            if ns:
                b.normals[len(b.faces)] = ns
            b.faces.append(tuple(idx))
            b.smooth.append(smooth if isinstance(smooth, bool) else smooth[i])

    def solid(self, mat, verts, faces, smooth=False):
        """A closed shape, turned outward whichever way its faces were listed."""
        vol = 0.0
        o = Vector(verts[0])
        for f in faces:
            a = Vector(verts[f[0]]) - o
            for i in range(1, len(f) - 1):
                vol += a.dot((Vector(verts[f[i]]) - o).cross(Vector(verts[f[i + 1]]) - o))
        if vol < 0:
            faces = [tuple(reversed(f)) for f in faces]
        self.add(mat, verts, faces, smooth)

    def box(self, w, h, d, x, y, z, mat, a=0.0):
        """w along x, h up, d along z, STANDING on (x, y, z), turned by a about +Y."""
        c, s = math.cos(a), math.sin(a)
        vs = []
        for dy in (0.0, h):
            for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                u, v = sx * w * 0.5, sz * d * 0.5
                vs.append((x + u * c + v * s, y + dy, z - u * s + v * c))
        self.solid(mat, vs, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])

    def beam(self, a, b, w, mat, d=None, up=(0, 1, 0)):
        """A square member. w lies across `up`, d along it."""
        a, b = Vector(a), Vector(b)
        t = b - a
        if t.length < 1e-3:
            return
        t.normalize()
        u = Vector(up)
        if abs(t.dot(u.normalized())) > 0.98:
            u = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        s = t.cross(u).normalized() * (w * 0.5)
        n = s.cross(t).normalized() * ((d or w) * 0.5)
        vs = [tuple(p + s * i + n * j) for p in (a, b) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.solid(mat, vs, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])

    def rod(self, a, b, r, mat, seg=6, r1=None, caps=True):
        """A round member from a to b, radius r to r1."""
        a, b = Vector(a), Vector(b)
        t = b - a
        if t.length < 1e-3:
            return
        t.normalize()
        u = t.cross(Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))).normalized()
        v = t.cross(u)
        r1 = r if r1 is None else r1
        vs = [tuple(p + (u * math.cos(TAU * k / seg) + v * math.sin(TAU * k / seg)) * q) for p, q in ((a, r), (b, r1)) for k in range(seg)]
        fs = [(k, (k + 1) % seg, seg + (k + 1) % seg, seg + k) for k in range(seg)]
        sm = [seg > 4] * seg
        if caps:
            fs += [tuple(range(seg - 1, -1, -1)), tuple(range(seg, 2 * seg))]
            sm += [False, False]
        self.add(mat, vs, fs, sm)

    def path(self, pts, r, mat, seg=6):
        for p, q in zip(pts, pts[1:]):
            self.rod(p, q, r, mat, seg)

    def poly_beam(self, pts, w, mat, d=None, up=(0, 1, 0)):
        for p, q in zip(pts, pts[1:]):
            self.beam(p, q, w, mat, d, up)

    def rev(self, profile, mat, x=0.0, y=0.0, z=0.0, seg=48, sm=30.0, a0=0.0, a1=TAU, flat=False, axis=None):
        """A lathe about +Y (or `axis`) through (x, y, z). `profile` is (r, height), running
        up the outside, so its left hand is the inside. Corners past `sm` degrees stay sharp."""
        full = abs(a1 - a0 - TAU) < 1e-6
        n = seg if full else seg + 1
        m = Matrix.Translation((x, y, z))
        if axis is not None:
            m = m @ Vector((0, 1, 0)).rotation_difference(Vector(axis)).to_matrix().to_4x4()
        kit = self.at(m)
        # One run of rows per smooth stretch of the profile.
        runs, cur = [], [profile[0]]
        for i in range(1, len(profile)):
            cur.append(profile[i])
            if i + 1 < len(profile):
                p, q, s = (Vector(profile[k]) for k in (i - 1, i, i + 1))
                if (q - p).length < 1e-9 or (s - q).length < 1e-9 or math.degrees((q - p).angle(s - q)) > sm:
                    runs.append(cur)
                    cur = [profile[i]]
        runs.append(cur)
        for run in runs:
            vs, rows = [], []
            for r, h in run:
                if abs(r) < 1e-6:
                    rows.append((len(vs), True))
                    vs.append((0.0, h, 0.0))
                else:
                    rows.append((len(vs), False))
                    vs += [polar(r, a0 + (a1 - a0) * k / seg, h) for k in range(n)]
            fs = []
            for (i0, c0), (i1, c1) in zip(rows, rows[1:]):
                if c0 and c1:
                    continue
                for k in range(seg):
                    k2 = (k + 1) % n
                    if c0:
                        fs.append((i0, i1 + k2, i1 + k))
                    elif c1:
                        fs.append((i0 + k, i0 + k2, i1))
                    else:
                        fs.append((i0 + k, i0 + k2, i1 + k2, i1 + k))
            kit.add(mat, vs, fs, not flat)

    def cyl(self, r, a, b, mat, seg=24, r1=None):
        """A closed drum between two points."""
        self.rod(a, b, r, mat, seg, r1)

    def prism(self, section, c0, c1, mat, axis='x', smooth=False):
        """A closed outline drawn in the plane across `axis` and pushed from c0 to c1.
        x: (z, y).  z: (x, y).  y: (x, z)."""
        put = {'x': lambda u, v, c: (c, v, u), 'z': lambda u, v, c: (u, v, c), 'y': lambda u, v, c: (u, c, v)}[axis]
        n = len(section)
        vs = [put(u, v, c) for c in (c0, c1) for u, v in section]
        fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        fs += [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
        self.solid(mat, vs, fs, [False, False] + [smooth] * n)

    def hull(self, pts, mat, smooth=0.0):
        """The convex hull of a cloud, for tapered castings. Faces that meet at under
        `smooth` degrees are shaded as one surface."""
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(p)
        res = bmesh.ops.convex_hull(bm, input=bm.verts)
        inner = [g for g in res['geom_interior'] + res['geom_unused'] if isinstance(g, bmesh.types.BMVert)]
        bmesh.ops.delete(bm, geom=list(set(inner)), context='VERTS')
        bmesh.ops.dissolve_limit(bm, angle_limit=0.01, verts=bm.verts, edges=bm.edges)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.faces.ensure_lookup_table()
        # Round patches are found by flooding across shallow edges; each gets its own
        # vertices so its shading stops at the sharp ones.
        seen, limit = set(), math.radians(smooth)
        for f in bm.faces:
            if f.index in seen:
                continue
            patch, todo = [], [f]
            seen.add(f.index)
            while todo:
                g = todo.pop()
                patch.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen and smooth > 0.0 and e.calc_face_angle(4.0) < limit:
                            seen.add(h.index)
                            todo.append(h)
            ids, vs, fs = {}, [], []
            for g in patch:
                for v in g.verts:
                    if v.index not in ids:
                        ids[v.index] = len(vs)
                        vs.append(tuple(v.co))
                fs.append(tuple(ids[v.index] for v in g.verts))
            self.add(mat, vs, fs, len(patch) > 1)
        bm.free()

    def frustum(self, r0, y0, r1, y1, mat, n=8, a=0.0, x=0.0, z=0.0, sx=1.0, sz=1.0):
        """An n-sided tapered block, circumradius r0 at y0 to r1 at y1, a flat toward a."""
        pts = []
        for r, y in ((r0, y0), (r1, y1)):
            for k in range(n):
                px, _, pz = polar(r, a + TAU * (k + 0.5) / n)
                pts.append((x + px * sx, y, z + pz * sz))
        fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
        fs += [(k, n + k, n + (k + 1) % n, (k + 1) % n) for k in range(n)]
        self.solid(mat, pts, fs)

    def quad(self, a, b, c, d, mat):
        """One flat plate face, no thickness: only for skins backed by something."""
        self.add(mat, [a, b, c, d], [(0, 1, 2, 3)])

    def plate(self, pts, t, mat):
        """A flat polygon given a thickness t along its own normal, centred on it."""
        ps = [Vector(p) for p in pts]
        n = Vector((0, 0, 0))
        for i in range(1, len(ps) - 1):
            n += (ps[i] - ps[0]).cross(ps[i + 1] - ps[0])
        n = n.normalized() * (t * 0.5)
        k = len(ps)
        vs = [tuple(p + n) for p in ps] + [tuple(p - n) for p in ps]
        fs = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(i, k + i, k + (i + 1) % k, (i + 1) % k) for i in range(k)]
        self.solid(mat, vs, fs)

    def hoop(self, r, y, w, mat, n=48, a0=0.0, a1=TAU, d=None, x=0.0, z=0.0):
        """A square-section ring about +Y, w radially by d up."""
        d = d or w
        self.rev([(r - w / 2, y - d / 2), (r + w / 2, y - d / 2), (r + w / 2, y + d / 2), (r - w / 2, y + d / 2), (r - w / 2, y - d / 2)],
                 mat, x=x, z=z, seg=n, a0=a0, a1=a1)

    def railing(self, pts, mat, h=1.05, w=0.04, gap=1.5, mid=True):
        """Posts and two rails following a walkway edge."""
        for p, q in zip(pts, pts[1:]):
            p, q = Vector(p), Vector(q)
            n = max(1, round((q - p).length / gap))
            up = Vector((0, h, 0))
            self.beam(p + up, q + up, w, mat)
            if mid:
                self.beam(p + up * 0.52, q + up * 0.52, w * 0.8, mat)
            for i in range(n + 1):
                c = p.lerp(q, i / n)
                self.beam(c, c + up, w, mat)

    def ladder(self, a, b, mat, w=0.42, side=(1, 0, 0), step=0.3, t=0.04):
        a, b, s = Vector(a), Vector(b), Vector(side).normalized() * (w * 0.5)
        self.beam(a - s, b - s, t, mat)
        self.beam(a + s, b + s, t, mat)
        n = max(1, round((b - a).length / step))
        for i in range(1, n):
            c = a.lerp(b, i / n)
            self.beam(c - s, c + s, t * 0.7, mat)

    def stairs(self, a, b, w, mat, rail=None, step=0.24):
        """A flight from a up to b: stringers, treads, and rails if a material is given."""
        a, b = Vector(a), Vector(b)
        run = Vector((b.x - a.x, 0, b.z - a.z)).normalized()
        s = run.cross(Vector((0, 1, 0))).normalized() * (w * 0.5)
        for k in (-1, 1):
            self.beam(a + s * k, b + s * k, 0.06, mat, 0.22)
            if rail:
                up = Vector((0, 1.0, 0))
                self.beam(a + s * k + up, b + s * k + up, 0.04, rail)
                self.beam(a + s * k + up * 0.5, b + s * k + up * 0.5, 0.035, rail)
                n = max(1, round((b - a).length / 1.4))
                for i in range(n + 1):
                    c = a.lerp(b, i / n) + s * k
                    self.beam(c, c + up, 0.04, rail)
        n = max(1, round((b.y - a.y) / step))
        for i in range(n):
            c = a.lerp(b, (i + 0.5) / n)
            self.beam(c - s, c + s, 0.26, mat, 0.04)

    def louvre(self, w, h, x, y, z, a, mat, back, n=6, t=0.06):
        """A framed louvre on a wall facing polar(1, a), its foot at y."""
        k = self.at(yaw(a, x, y, z))
        k.box(w, h, 0.03, 0, 0, 0.0, back)
        for i in range(n):
            yy = h * (i + 0.5) / n
            k.beam((-w / 2, yy, 0.04), (w / 2, yy, 0.04), t, mat, h / n * 0.62, up=(0, 1, 0.8))
        for s in (-1, 1):
            k.box(0.06, h, 0.1, s * w / 2, 0, 0.03, mat)

    def panes(self, w, h, x, y, z, a, glass, frame, cols=1, rows=1, t=0.05):
        """A window on a wall facing polar(1, a): a pane with its frame standing proud."""
        k = self.at(yaw(a, x, y, z))
        k.box(w, h, 0.03, 0, 0, 0.015, glass)
        for i in range(cols + 1):
            k.box(t, h + t, 0.07, -w / 2 + w * i / cols, -t / 2, 0.03, frame)
        for j in range(rows + 1):
            k.box(w + t, t, 0.07, 0, h * j / rows - t / 2, 0.03, frame)

    def lattice(self, a, b, w0, w1, axis, n, mat, chord=0.16, web=0.09, cross=False):
        """A four-chord lattice column from a to b, w0 to w1 across; `axis` faces its sides."""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = Vector(axis).cross(d).normalized()
        v = d.cross(u).normalized()
        st = []
        for i in range(n + 1):
            hw = (w0 + (w1 - w0) * i / n) * 0.5
            c = a.lerp(b, i / n)
            st.append([c + u * (s * hw) + v * (q * hw) for s, q in ((1, 1), (-1, 1), (-1, -1), (1, -1))])
        for k in range(4):
            self.beam(st[0][k], st[-1][k], chord, mat)
        for i in range(n):
            for k in range(4):
                self.beam(st[i + 1][k], st[i + 1][(k + 1) % 4], web, mat)
                self.beam(st[i][k], st[i + 1][(k + 1) % 4], web, mat)
                if cross:
                    self.beam(st[i][(k + 1) % 4], st[i + 1][k], web, mat)

    def panels(self, rings, f, y, mats, gap=0.012, seed=1, sides=48, rad=1, lift=0.0, centre=0.0):
        """Reflector panels of a paraboloid with its vertex at (0, y, 0) and focal length f.
        `rings` is (r0, r1, count, phase). Every panel is its own piece with the true
        surface normals, so the seams show and the reflection still runs across them. Each
        ring is cut to at least `sides` chords, or rings of unlike counts part at the joint."""
        rnd = random.Random(seed)
        for r0, r1, n, phase in rings:
            ang = max(1, math.ceil(sides / n))
            for k in range(n):
                a0, a1 = TAU * (k + phase) / n, TAU * (k + 1 + phase) / n
                self.sector(r0 + gap / 2, r1 - gap / 2, a0, a1, f, y + lift, rnd.choice(mats), gap, ang, rad, centre)

    def sector(self, r0, r1, a0, a1, f, y, mat, gap=0.0, ang=1, rad=1, centre=0.0):
        """One panel: rho is measured from an axis `centre` metres along +Z of the panels'
        own centre, which is what an offset dish needs (0 for a symmetric one)."""
        vs, ns = [], []
        for i in range(rad + 1):
            r = r0 + (r1 - r0) * i / rad
            g = gap * 0.5 / max(r, 0.05)
            for j in range(ang + 1):
                a = a0 + g + (a1 - a0 - 2 * g) * j / ang
                px, _, pz = polar(r, a)
                rz = pz - centre
                vs.append((px, y + (px * px + rz * rz) / (4 * f), pz))
                ns.append(tuple(Vector((-px / (2 * f), 1.0, -rz / (2 * f))).normalized()))
        w = ang + 1
        fs = [(i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1) for i in range(rad) for j in range(ang)]
        self.add(mat, vs, fs, True, ns)


def flush():
    """Write every batch out as a mesh. Called once, before optimise()."""
    for (par, mat), b in _batches.items():
        me = bpy.data.meshes.new(nm('mesh'))
        me.from_pydata(b.verts, [], b.faces)
        me.polygons.foreach_set('use_smooth', b.smooth)
        me.materials.append(b.mat)
        me.update()
        if b.normals:
            loops = [Vector(n.vector) for n in me.corner_normals]
            for i, ns in b.normals.items():
                start = me.polygons[i].loop_start
                for k, n in enumerate(ns):
                    loops[start + k] = Vector(n)
            me.normals_split_custom_set(loops)
        ob = bpy.data.objects.new(me.name, me)
        bpy.context.collection.objects.link(ob)
        ob.parent = b.par
    _batches.clear()


def make_materials(table):
    """(name, sRGB hex, roughness, metalness[, glow]) on top of the shared palette."""
    for name, color, rough, metal, *glow in table:
        PALETTE[name] = material(name, srgb(color), rough, metal, emit=srgb(color) if glow else None, emit_strength=glow[0] if glow else 1.0)
    return PALETTE


def triangles():
    """Triangles under each stage."""
    out = {}
    for ob in bpy.context.scene.objects:
        if ob.type != 'MESH':
            continue
        p = ob
        while p.parent:
            p = p.parent
        ob.data.calc_loop_triangles()
        out[p.name] = out.get(p.name, 0) + len(ob.data.loop_triangles)
    return out


def build_site(label, fn, default_out, rename=None):
    """Reset, materials, build, optimise, export. common.build() checks a label against the
    vehicle catalogue, which a site is not in. `rename` gives a joined mesh a public name."""
    reset_scene()
    build_materials()
    fn(PALETTE)
    flush()
    bpy.ops.object.select_all(action='DESELECT')
    optimise()
    for old, new in (rename or {}).items():
        if old in bpy.data.objects:
            bpy.data.objects[old].name = new
    for name, n in sorted(triangles().items()):
        print(f'[{label}] {name} {n}')
    if default_out:
        export(out_path(default_out), label)

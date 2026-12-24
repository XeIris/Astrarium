"""THE GRAVITATIONAL-WAVE SITES: LIGO, Advanced Virgo and the instrument inside.

One library, assets/sites/gw_sites.glb, one `stage_<name>` per structure. Metres,
Godot axes x WEST, y UP, z NORTH, authored through P(). `-- --stages a,b` builds a few.

Arms. In every corner stage the vertex (the beam splitter) is x = z = 0, the first arm
(LIGO X, Virgo North) leaves along +Z and the second (LIGO Y, Virgo West) along +X.
Seen from above, +Z to +X is 90° COUNTER-CLOCKWISE (north to west), as at Hanford
(324° and 234° azimuth), Livingston (252°, 162°) and Cascina (19°, 289°). Turn a corner
stage about +Y by minus the first arm's azimuth. Arm sections run from z = 0 to 200
with +Z outward; turned +90° about +Y they serve the second arm.

Beam axis above y = 0: LIGO_BEAM in the outdoor LIGO stages, VIRGO_BEAM in the Virgo
ones, HALL_BEAM in quad, bsc, bsc_cut and beamsplitter_table (y = 0 is the hall floor),
0 in beamtube. quad and bsc_cut share one datum: place both with the same transform.

Published numbers:
  Beam tube: 1.2 m bore, 3 mm steel, 20 m lengths, stiffener rings (ligo.caltech.edu,
    "Ultra-High Vacuum"); centreline 1070 mm above the slab (LIGO-E970033 abstract).
  Enclosure: over 2,700 precast segments and 14,000 cubic yards at Hanford (DJC 1998):
    3 m a segment and about 1.3 m² of section, so 0.17 m thick at 3.66 m wide.
  Test mass: 34 × 20 cm, 40 kg, four 0.4 mm fibres; main and reaction chains of four
    (ligo.caltech.edu, "Seismic Isolation"); fibre ends 0.8 mm (LIGO-T1000337), 60 cm long.
  Virgo: 3 km arms, 1.2 m tubes, 11 m towers, 142 m mode-cleaner tube (arXiv:1408.3978).
  HAM port 1.7 m above the hall floor (LIGO-D1800238), taken for the beam height indoors.
  The LIGO-E, -T and -D numbers and DJC's were read in search excerpts, not in the documents.

Estimates, never a survey: the BSC is drawn 2.65 m in bore and 5.5 m tall, where
arXiv:1502.06300 rounds it to 2.5 m by 4.5 m; building plans were scaled off satellite imagery (about 1 m);
wall heights, the enclosure's height, everything of Virgo's galleries, the suspension's
upper stages and cage, the chamber's fittings and the vertex optics come from photographs
against the sizes above. The vertex optics are drawn closer together than they stand.
Fibres are drawn 1.2 mm across so that they survive at 2 m.

Budget: arm sections repeat, so ligo_arm stays under 12k triangles, virgo_arm under 16k.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common
from common import build_materials, export, optimise, out_path, srgb
from lib import _obj, empty, material, reset_scene, smooth

# The suspended masses are driven one by one, so each is a join boundary of its own.
common.NODE_PREFIXES += ('mass_',)

TAU = math.tau
LIGO_BEAM = 1.22          # slab top 0.15 above grade, tube centreline 1.07 above that
VIRGO_DECK = 0.8          # the embankment under Virgo's galleries
VIRGO_BEAM = 2.1
HALL_BEAM = 1.70
_count = [0]


def nm(p='g'):
    _count[0] += 1
    return f'{p}_{_count[0]}'


def P(x, y, z):
    """Godot (x, up, z) to Blender (x, -z, up)."""
    return (x, -z, y)


def lerp(a, b, t):
    return a + (b - a) * t


def on_axis(axis, c, r, t, a):
    """A point at radius r, angle a and distance t along `axis` through c. About y the
    angle runs from +z towards +x."""
    s, k = r * math.sin(a), r * math.cos(a)
    if axis == 'y':
        return (c[0] + s, c[1] + t, c[2] + k)
    if axis == 'z':
        return (c[0] + k, c[1] + s, c[2] + t)
    return (c[0] + t, c[1] + s, c[2] + k)


class Batch:
    """Many closed solids of one material in one mesh. Points are Godot coordinates less
    `off`, so a part of a pivoted mass can be written in its stage's frame."""

    def __init__(self, par, mat, off=(0, 0, 0), sm=38.0, recalc=True):
        self.par, self.mat, self.off, self.sm, self.recalc = par, mat, off, sm, recalc
        self.v, self.f = [], []

    def add(self, pts, faces):
        o = len(self.v)
        self.v += [tuple(p) for p in pts]
        self.f += [tuple(i + o for i in f) for f in faces]

    def ext(self, pts, vec):
        """A planar outline swept along vec."""
        n = len(pts)
        q = [(p[0] + vec[0], p[1] + vec[1], p[2] + vec[2]) for p in pts]
        self.add(list(pts) + q, [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
                 + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)])

    def loft(self, rings, caps=True):
        """Rings of equal count joined in order, closed at both ends."""
        n = len(rings[0])
        pts = [p for r in rings for p in r]
        faces = []
        for k in range(len(rings) - 1):
            a, b = k * n, (k + 1) * n
            faces += [(a + i, a + (i + 1) % n, b + (i + 1) % n, b + i) for i in range(n)]
        if caps:
            e = (len(rings) - 1) * n
            faces += [tuple(range(n - 1, -1, -1)), tuple(range(e, e + n))]
        self.add(pts, faces)

    def box(self, x, y, z, w, h, d, yaw=0.0, rot=None):
        """A box about its centre: w along x, h up, d along z; yaw is about +y."""
        m = rot or (Matrix.Rotation(yaw, 3, 'Y') if yaw else None)
        pts = []
        for sy in (-0.5, 0.5):
            for sx, sz in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)):
                p = Vector((sx * w, sy * h, sz * d))
                if m:
                    p = m @ p
                pts.append((x + p.x, y + p.y, z + p.z))
        self.add(pts, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])

    def blk(self, w, h, d, x, y, z, yaw=0.0):
        """A box standing on (x, y, z)."""
        self.box(x, y + h * 0.5, z, w, h, d, yaw)

    def member(self, a, b, w, d=None, ch=0.0, up=(0, 1, 0)):
        """A bar from a to b, w across and d deep (along `up`), long edges chamfered by ch."""
        a, b = Vector(a), Vector(b)
        t = b - a
        if t.length < 1e-6:
            return
        t.normalize()
        up = Vector(up)
        if abs(t.dot(up)) > 0.98:
            up = Vector((0, 0, 1))
        s = up.cross(t).normalized()
        u = t.cross(s)
        hw, hd = w * 0.5, (d or w) * 0.5
        if ch:
            o = [(hw, hd - ch), (hw - ch, hd), (ch - hw, hd), (-hw, hd - ch),
                 (-hw, ch - hd), (ch - hw, -hd), (hw - ch, -hd), (hw, ch - hd)]
        else:
            o = [(hw, hd), (-hw, hd), (-hw, -hd), (hw, -hd)]
        self.ext([tuple(a + s * p + u * q) for p, q in o], tuple(b - a))

    def rod(self, a, b, r, n=10, r1=None):
        a, b = Vector(a), Vector(b)
        t = (b - a)
        if t.length < 1e-7:
            return
        t.normalize()
        s = t.orthogonal().normalized()
        u = t.cross(s)
        ring = lambda c, q: [tuple(c + s * (q * math.cos(TAU * i / n)) + u * (q * math.sin(TAU * i / n))) for i in range(n)]
        self.loft([ring(a, r), ring(b, r if r1 is None else r1)])

    def sweep(self, path, r, n=6):
        """A round wire along a polyline, on transported frames."""
        p = [Vector(q) for q in path]
        tan = [(p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized() for i in range(len(p))]
        nor = tan[0].orthogonal().normalized()
        rings = []
        for i, c in enumerate(p):
            if i:
                nor = (tan[i - 1].rotation_difference(tan[i]) @ nor).normalized()
            bi = tan[i].cross(nor)
            rings.append([tuple(c + nor * (r * math.cos(TAU * j / n)) + bi * (r * math.sin(TAU * j / n))) for j in range(n)])
        self.loft(rings)

    def lathe(self, prof, c=(0, 0, 0), axis='y', n=32, a0=0.0, a1=TAU, closed=False, cap=None):
        """A profile of (r, t) turned about `axis` through c. `closed` joins its last point
        to its first (a ring); `cap` is the batch that takes the faces of a partial sweep."""
        full = abs(a1 - a0 - TAU) < 1e-9
        m = n if full else n + 1
        pts, rows = [], []
        for r, t in prof:
            if r < 1e-9:
                rows.append((len(pts), 1))
                pts.append(on_axis(axis, c, 0, t, 0))
            else:
                rows.append((len(pts), m))
                pts += [on_axis(axis, c, r, t, a0 + (a1 - a0) * j / n) for j in range(m)]
        faces = []
        pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
        for (i0, n0), (i1, n1) in pairs:
            for j in range(n):
                k = (j + 1) % m
                if n0 == 1 and n1 == 1:
                    break
                if n0 == 1:
                    faces.append((i0, i1 + k, i1 + j))
                elif n1 == 1:
                    faces.append((i0 + j, i0 + k, i1))
                else:
                    faces.append((i0 + j, i0 + k, i1 + k, i1 + j))
        self.add(pts, faces)
        if not full and cap:
            for a, vec in ((a0, -1), (a1, 1)):
                cap.add([on_axis(axis, c, r, t, a) for r, t in prof], [tuple(range(len(prof)))[::vec]])

    def disc(self, c, axis, r, h, n=32):
        """A solid cylinder from c along `axis`."""
        self.lathe([(0, 0), (r, 0), (r, h), (0, h)], c, axis, n)

    def bolts(self, c, axis, rad, r, h, count, keep=None, n=6):
        """A bolt circle standing h proud of the plane at c."""
        for i in range(count):
            a = TAU * (i + 0.5) / count
            if keep and not keep(a):
                continue
            p, q = on_axis(axis, c, rad, 0, a), on_axis(axis, c, rad, h, a)
            self.rod(p, q, r, n)

    def strip(self, la, lb):
        """Quads between two polylines of equal length."""
        n = len(la)
        self.add(list(la) + list(lb), [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)])

    def done(self):
        if not self.f:
            return
        ox, oy, oz = self.off
        ob = _obj(nm(), [P(x - ox, y - oy, z - oz) for x, y, z in self.v], self.f, self.mat, self.par)
        if self.recalc:
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(ob.data)
            bm.free()
        smooth(ob, self.sm)


class Kit:
    """One batch per material under a node: kit['steel'].box(...)."""

    def __init__(self, par, M, off=(0, 0, 0), sm=38.0):
        self.par, self.M, self.off, self.sm, self.b = par, M, off, sm, {}

    def __getitem__(self, name):
        if name not in self.b:
            self.b[name] = Batch(self.par, self.M[name], self.off, self.sm)
        return self.b[name]

    def sheet(self, name):
        """A batch whose faces are already wound outward: open skins the solver can't judge."""
        key = name + '|sheet'
        if key not in self.b:
            self.b[key] = Batch(self.par, self.M[name], self.off, self.sm, recalc=False)
        return self.b[key]

    def done(self):
        for b in self.b.values():
            b.done()


def merged(M, **same):
    """The palette with some names drawn in another's material, to save draw calls."""
    return {**M, **{a.replace('_', '-'): M[b] for a, b in same.items()}}


# WALLS AND ROOFS
def edges_out(poly):
    """Each edge of a plan polygon [(x, z)] as (a, b, unit along, unit outward)."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))
    s = 1.0 if area > 0 else -1.0
    out = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        dx, dz = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dz)
        t = (dx / length, dz / length)
        out.append((a, b, t, (t[1] * s, -t[0] * s), length))
    return out


def ribbed(sheet, poly, y0, y1, pitch=0.6, depth=0.05, rib=0.14):
    """Metal siding with vertical ribs, folded rather than stuck on."""
    for a, b, t, n, length in edges_out(poly):
        cnt = max(1, int(length / pitch))
        prof = [(0.0, 0.0)]
        for i in range(cnt):
            c = length * (i + 0.5) / cnt
            prof += [(c - rib * 0.5 - depth * 0.6, 0.0), (c - rib * 0.5, depth), (c + rib * 0.5, depth), (c + rib * 0.5 + depth * 0.6, 0.0)]
        prof.append((length, 0.0))
        lo = [(a[0] + t[0] * s + n[0] * d, y0, a[1] + t[1] * s + n[1] * d) for s, d in prof]
        hi = [(p[0], y1, p[2]) for p in lo]
        # t × up points outward for one sense of travel only.
        if (-t[1] * n[0] + t[0] * n[1]) > 0:
            sheet.strip(lo, hi)
        else:
            sheet.strip(lo[::-1], hi[::-1])


def band(b, poly, y, h, proud, back=0.05):
    """A flashing round a plan polygon, mitred at the corners."""
    e = edges_out(poly)
    k = len(e)
    for i, (a, c, t, n, _l) in enumerate(e):
        pn, nn = e[i - 1][3], e[(i + 1) % k][3]
        cor = lambda p, m, d: (p[0] + (n[0] + (m[0] if m != n else 0)) * d, p[1] + (n[1] + (m[1] if m != n else 0)) * d)
        a0, a1, c0, c1 = cor(a, pn, -back), cor(a, pn, proud), cor(c, nn, -back), cor(c, nn, proud)
        b.ext([(a0[0], y, a0[1]), (a1[0], y, a1[1]), (c1[0], y, c1[1]), (c0[0], y, c0[1])], (0, h, 0))


def gable(kit, x0, x1, z0, z1, eave, rise, ridge='x', over=0.35, mat='roof', seams=3.0, thick=0.3):
    """A low-pitched roof over a rectangle, its ridge along `ridge`, with standing seams."""
    if ridge == 'x':
        zm = (z0 + z1) * 0.5
        out = [(x0 - over, eave - thick, z0 - over), (x0 - over, eave, z0 - over), (x0 - over, eave + rise, zm),
               (x0 - over, eave, z1 + over), (x0 - over, eave - thick, z1 + over)]
        kit[mat].ext(out, (x1 - x0 + 2 * over, 0, 0))
        n = int((x1 - x0) / seams)
        for i in range(n + 1):
            x = lerp(x0, x1, i / n)
            for z in (z0 - over, z1 + over):
                kit[mat].member((x, eave + 0.02, z), (x, eave + rise + 0.02, zm), 0.09, 0.07)
    else:
        xm = (x0 + x1) * 0.5
        out = [(x0 - over, eave - thick, z0 - over), (x0 - over, eave, z0 - over), (xm, eave + rise, z0 - over),
               (x1 + over, eave, z0 - over), (x1 + over, eave - thick, z0 - over)]
        kit[mat].ext(out, (0, 0, z1 - z0 + 2 * over))
        n = int((z1 - z0) / seams)
        for i in range(n + 1):
            z = lerp(z0, z1, i / n)
            for x in (x0 - over, x1 + over):
                kit[mat].member((x, eave + 0.02, z), (xm, eave + rise + 0.02, z), 0.09, 0.07)


class Wall:
    """Places things on one vertical face: s along it, y up, d out of it."""

    def __init__(self, a, b, out):
        self.a = a
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        self.t = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
        self.n, self.length = out, length
        self.yaw = math.atan2(out[0], out[1])

    def at(self, s, d=0.0):
        return self.a[0] + self.t[0] * s + self.n[0] * d, self.a[1] + self.t[1] * s + self.n[1] * d

    def box(self, b, s, y, w, h, d0, d1):
        """w wide about s, standing on y, from d0 to d1 out of the wall."""
        x, z = self.at(s, (d0 + d1) * 0.5)
        b.blk(w, h, d1 - d0, x, y, z, self.yaw)


def door(kit, w, s, y=0.0, wide=1.0, high=2.15, mat='trim', proud=0.09):
    w.box(kit['steel-dark'], s, y, wide + 0.16, high + 0.08, 0.0, proud - 0.02)
    w.box(kit[mat], s, y + 0.02, wide, high, 0.0, proud)
    w.box(kit['steel-dark'], s + wide * 0.36, y + 1.0, 0.05, 0.16, proud, proud + 0.05)


def rollup(kit, w, s, wide, high, y=0.0, mat='trim', slats=None):
    """A roll-up freight door: frame, hood and slats."""
    w.box(kit['steel-dark'], s, y, wide + 0.4, high + 0.2, 0.0, 0.1)
    w.box(kit[mat], s, y + 0.02, wide, high, 0.0, 0.14)
    n = slats or int(high / 0.3)
    for i in range(1, n):
        w.box(kit['steel-dark'], s, y + high * i / n, wide, 0.025, 0.14, 0.155)
    w.box(kit['trim'], s, y + high, wide + 0.6, 0.55, 0.0, 0.5)
    for k in (-1, 1):
        x, z = w.at(s + k * (wide * 0.5 + 0.55), 0.7)
        kit['yellow'].rod((x, y, z), (x, y + 1.1, z), 0.1)


def glazing(kit, w, s0, s1, y, h, bay=1.4, sill=True):
    """A window strip with mullions."""
    w.box(kit['glass'], (s0 + s1) * 0.5, y, s1 - s0, h, 0.0, 0.08)
    n = max(1, round((s1 - s0) / bay))
    for i in range(n + 1):
        w.box(kit['trim'], lerp(s0, s1, i / n), y, 0.07, h, 0.0, 0.13)
    w.box(kit['trim'], (s0 + s1) * 0.5, y + h, s1 - s0 + 0.2, 0.09, 0.0, 0.15)
    if sill:
        w.box(kit['trim'], (s0 + s1) * 0.5, y - 0.09, s1 - s0 + 0.2, 0.09, 0.0, 0.18)


def rtu(kit, x, y, z, w=2.6, h=1.5, d=1.8):
    """A packaged roof unit: curb, casing, louvred face, fan."""
    kit['steel-dark'].blk(w * 0.9, 0.25, d * 0.9, x, y, z)
    kit['trim'].blk(w, h, d, x, y + 0.25, z)
    for i in range(5):
        kit['steel-dark'].blk(w * 0.8, 0.07, 0.05, x, y + 0.45 + i * h * 0.16, z + d * 0.5)
    kit['steel-dark'].disc((x - w * 0.2, y + 0.25 + h, z), 'y', d * 0.3, 0.12, 16)


def railing(b, pts, h=1.07, post=1.5, r=0.022):
    """A pipe rail along a polyline of (x, y, z) feet."""
    for a, c in zip(pts, pts[1:]):
        length = math.dist(a, c)
        n = max(1, round(length / post))
        for i in range(n + 1):
            p = [lerp(a[k], c[k], i / n) for k in range(3)]
            b.rod(p, (p[0], p[1] + h, p[2]), r, 6)
        for q in (h, h * 0.55):
            b.rod((a[0], a[1] + q, a[2]), (c[0], c[1] + q, c[2]), r, 6)


def car(kit, x, y, z, yaw, mat):
    c, s = math.cos(yaw), math.sin(yaw)
    T = lambda u, h, v: (x + u * c + v * s, y + h, z - u * s + v * c)
    side = [(-2.2, 0.35), (2.2, 0.35), (2.25, 0.75), (1.2, 0.92), (0.55, 1.42), (-1.1, 1.45), (-1.9, 0.98), (-2.25, 0.9)]
    vec = T(0, 0, 1.7)
    o = T(0, 0, 0)
    kit[mat].ext([T(u, h, -0.85) for u, h in side], tuple(vec[i] - o[i] for i in range(3)))
    glass = [(1.05, 0.95), (0.5, 1.36), (-1.05, 1.38), (-1.7, 1.0)]
    vec = T(0, 0, 1.74)
    kit['glass'].ext([T(u, h, -0.87) for u, h in glass], tuple(vec[i] - o[i] for i in range(3)))
    for u in (-1.35, 1.35):
        for v in (-0.88, 0.88):
            kit['asphalt'].rod(T(u, 0.32, v - 0.1), T(u, 0.32, v + 0.1), 0.32, 10)


def dewar(kit, x, z, h=13.2, r=1.5, face=1.0, axis='z'):
    """A vertical liquid-nitrogen tank on legs, with its vaporiser and pipework."""
    prof = [(0, 1.0), (r * 0.6, 1.1), (r, 1.7), (r, h - 0.7), (r * 0.86, h - 0.3), (r * 0.45, h - 0.05), (0, h)]
    kit['roof'].lathe(prof, (x, 0, z), 'y', 32)
    kit['concrete'].blk(4.6, 0.25, 4.2, x, 0, z)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        px, pz = x + r * 0.8 * math.sin(a), z + r * 0.8 * math.cos(a)
        kit['roof'].member((px, 0.2, pz), (px, 1.9, pz), 0.22)
    for y in (4.2, 8.0, h - 1.4):
        kit['trim'].lathe([(r + 0.001, y), (r + 0.05, y), (r + 0.05, y + 0.12), (r + 0.001, y + 0.12)], (x, 0, z), 'y', 32, closed=True)
    # The ladder up the side away from the building.
    for s in (-0.22, 0.22):
        kit['trim'].rod((x + s, 0.4, z + face * (r + 0.18)), (x + s, h - 0.6, z + face * (r + 0.18)), 0.025, 6)
    for i in range(28):
        y = 0.7 + i * (h - 1.6) / 28
        kit['trim'].rod((x - 0.22, y, z + face * (r + 0.18)), (x + 0.22, y, z + face * (r + 0.18)), 0.015, 6)
    # Finned vaporiser tubes beside it.
    for i in range(5):
        for j in range(2):
            vx, vz = x + 2.7 + i * 0.4, z - 0.4 + j * 0.8
            kit['trim'].rod((vx, 0.3, vz), (vx, 3.4, vz), 0.04, 6)
            kit['trim'].box(vx, 1.9, vz, 0.26, 2.8, 0.02)
            kit['trim'].box(vx, 1.9, vz, 0.02, 2.8, 0.26)
    kit['concrete'].blk(2.6, 0.25, 1.9, x + 3.5, 0, z)
    kit['trim'].sweep([(x, 1.0, z), (x, 0.7, z), (x + 1.6, 0.7, z), (x + 2.7, 0.7, z - 0.4)], 0.06)


# THE LIGO ENCLOSURE
ARCH_W, ARCH_H, ARCH_T = 1.83, 2.95, 0.17      # half width, crown, thickness


def arch(grow=0.0, n=16, y0=0.15):
    """The enclosure's section: nearly straight flanks under a round crown."""
    a, h, e = ARCH_W + grow, ARCH_H + grow - y0, 2 / 2.35
    pts = []
    for i in range(n + 1):
        t = math.pi * i / n
        c, s = math.cos(t), max(0.0, math.sin(t))
        pts.append((math.copysign(a * abs(c) ** e, c), y0 + h * s ** e))
    return pts


def portal(kit, T):
    """The weather collar where the enclosure meets a building. T maps (across, y, along)."""
    out, inn = arch(0.42, 16, 0.0), arch(0.03, 16, 0.0)
    b = kit['steel-dark']
    for i in range(16):
        q = [out[i], out[i + 1], inn[i + 1], inn[i]]
        a, c = [T(x, y, -0.1) for x, y in q], [T(x, y, 0.55) for x, y in q]
        b.add(a + c, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (2, 6, 7, 3)])


def ligo_arm(M):
    st = empty('stage_ligo_arm', (0, 0, 0))
    k = Kit(st, M)
    # 66 segments make a whole number in 200 m: 3.03 m each against the real 10 ft.
    n, L, g = 66, 200.0 / 66, 0.045
    prof, rim, inner = arch(), arch(-0.05), arch(-ARCH_T)
    m = len(prof)
    ring = lambda sec, z: [(x, y, z) for x, y in sec]
    tones = ('concrete', 'concrete-pale', 'concrete', 'concrete-stain')
    for i in range(n):
        z0, z1 = i * L, (i + 1) * L
        # A fixed scramble, so neighbours differ in weathering and the section repeats.
        b = k.sheet(tones[(i * 7 + i * i * 3) % 4])
        b.strip(ring(prof, z1 - g / 2)[::1], ring(prof, z0 + g / 2)[::1])
        d = k.sheet('joint')
        d.strip(ring(prof, z0 + g / 2), ring(rim, z0 + g / 2))
        d.strip(ring(rim, z1 - g / 2), ring(prof, z1 - g / 2))
        d.strip(ring(rim, z0 + g / 2), ring(rim, z0))
        d.strip(ring(rim, z1), ring(rim, z1 - g / 2))
    k.sheet('concrete').strip(ring(inner, 0.0), ring(inner, 200.0))
    k.sheet('concrete').strip(ring(rim, 0.0), ring(inner, 0.0))
    k.sheet('concrete').strip(ring(inner, 200.0), ring(rim, 200.0))
    # The slab: its top is 1.07 m below the beam; it runs on into the ground.
    k['concrete'].blk(4.5, 0.55, 200.0, 0, -0.4, 100.0)
    # The service road, on gravel, along the side away from the L's inside.
    k['gravel'].blk(9.4, 0.42, 200.0, -7.0, -0.4, 100.0)
    k['asphalt'].blk(4.4, 0.46, 200.0, -8.6, -0.4, 100.0)
    # A conduit along the foot, and the access housings: a steel box round a door.
    k['trim'].rod((-2.05, 0.24, 0.0), (-2.05, 0.24, 200.0), 0.05, 8)
    for z in (48.5, 151.5):
        k['steel-dark'].blk(1.5, 2.45, 1.7, -2.05, 0.1, z)
        k['steel-dark'].blk(1.8, 0.1, 2.0, -2.1, 2.55, z)
        k['trim'].blk(0.06, 2.05, 0.95, -2.82, 0.15, z)
        k['steel-dark'].blk(0.06, 0.14, 0.05, -2.86, 1.15, z + 0.34)
        k['yellow'].blk(0.03, 0.3, 0.42, -2.855, 1.6, z)
        k['concrete'].blk(1.3, 0.12, 1.8, -3.4, 0.0, z)
        k['trim'].blk(0.3, 0.3, 0.3, -2.95, 2.2, z)
    for i in range(8):
        k['yellow'].rod((-5.9, 0.0, 12.5 + 25 * i), (-5.9, 0.95, 12.5 + 25 * i), 0.05, 8)
    k.done()


# THE LIGO BUILDINGS
def lvea_shell(kit, poly, eave, blue):
    """The stations' common dress: a blue band under white siding, flashed at the joint."""
    ribbed(kit.sheet('clad-blue'), poly, 0.3, blue)
    ribbed(kit.sheet('clad-white'), poly, blue, eave)
    band(kit['concrete'], poly, 0.0, 0.32, 0.12)
    band(kit['trim'], poly, blue - 0.07, 0.14, 0.09)
    band(kit['roof'], poly, eave - 0.42, 0.44, 0.13)
    for a, *_ in edges_out(poly):
        kit['clad-blue'].blk(0.2, blue - 0.3, 0.2, a[0], 0.3, a[1])
        kit['clad-white'].blk(0.2, eave - blue, 0.2, a[0], blue, a[1])


def ligo_corner(M):
    st = empty('stage_ligo_corner', (0, 0, 0))
    k = Kit(st, M)
    E, B = 12.2, 6.2
    # Plan scaled from satellite imagery of Hanford about the crossing of the two arms:
    # the X wing is on +z, the Y wing on +x, the shared block behind both.
    X0, X1, XZ = -6.5, 18.8, 46.0
    Z0, Z1, YX = -10.5, 16.5, 49.5
    BX, BZ = -36.7, 27.7
    poly = [(YX, Z0), (YX, Z1), (X1, Z1), (X1, XZ), (X0, XZ), (X0, BZ), (BX, BZ), (BX, Z0)]
    lvea_shell(k, poly, E, B)
    gable(k, -8.0, YX, Z0, Z1, E, 0.62, 'x')
    gable(k, BX, X0, Z0, BZ, E, 0.85, 'x')
    gable(k, X0, X1, 2.0, XZ, E, 0.6, 'z')
    # A concrete apron all round, wide where trucks back up.
    k['concrete-pale'].blk(94.0, 0.38, 31.0, 6.4, -0.3, 3.0)
    k['concrete-pale'].blk(29.0, 0.37, 30.0, 6.2, -0.3, 33.0)
    k['concrete-pale'].blk(34.0, 0.37, 16.0, -21.5, -0.3, 23.0)
    k['concrete-pale'].blk(16.0, 0.36, 26.0, -15.0, -0.3, 43.0)

    portal(k, lambda u, y, v: (u, y, XZ + v))
    portal(k, lambda u, y, v: (YX + v, y, -u))
    dewar(k, -4.6 - 2.6, XZ + 1.95)
    dewar(k, YX + 2.0, -11.4, face=-1.0)

    # The wall faces, for doors and plant.
    xe = Wall((X0, BZ), (X0, XZ), (-1, 0))
    xn = Wall((X0, XZ), (X1, XZ), (0, 1))
    xw = Wall((X1, Z1), (X1, XZ), (1, 0))
    bn = Wall((BX, BZ), (X0, BZ), (0, 1))
    be = Wall((BX, Z0), (BX, BZ), (-1, 0))
    yn = Wall((X1, Z1), (YX, Z1), (0, 1))
    yw = Wall((YX, Z0), (YX, Z1), (1, 0))
    ys = Wall((8.0, Z0), (YX, Z0), (0, -1))
    rollup(k, xe, 7.0, 5.0, 5.0)
    door(k, xe, 13.6)
    door(k, xn, 14.0)
    door(k, bn, 5.0)
    rollup(k, bn, 13.0, 3.6, 4.2)
    door(k, bn, 24.0)
    door(k, be, 12.0)
    door(k, be, 30.0)
    door(k, yn, 9.0)
    door(k, yn, 26.0)
    door(k, yw, 20.0)
    rollup(k, ys, 24.0, 5.0, 5.0)
    door(k, ys, 32.0)
    door(k, xw, 22.0)
    # Louvred intakes, wall lights and downpipes break up the siding.
    for w, s in ((bn, 9.0), (yn, 17.0), (xw, 12.0), (ys, 12.0), (be, 20.0)):
        w.box(k['steel-dark'], s, 3.4, 2.2, 1.5, 0.0, 0.1)
        for i in range(7):
            w.box(k['trim'], s, 3.48 + i * 0.2, 2.1, 0.06, 0.08, 0.16)
    for w in (xe, xn, xw, bn, yn, yw, ys, be):
        for q in (0.2, 0.5, 0.8):
            w.box(k['trim'], w.length * q, 5.55, 0.42, 0.24, 0.0, 0.3)
    for w, every in ((yn, 7.6), (ys, 8.2), (xw, 7.2), (bn, 9.8)):
        for i in range(1, int(w.length / every)):
            x, z = w.at(i * every, 0.14)
            k['roof'].member((x, 0.35, z), (x, E - 0.4, z), 0.14)
    # Condensers and pads along the block's north wall.
    for i in range(3):
        x = -31.0 + i * 3.1
        k['concrete'].blk(2.6, 0.16, 2.0, x, 0.05, BZ + 2.4)
        k['trim'].blk(2.0, 1.5, 1.3, x, 0.2, BZ + 2.4)
        k['steel-dark'].disc((x, 1.7, BZ + 2.4), 'y', 0.5, 0.08, 16)
        for j in range(6):
            k['steel-dark'].blk(1.8, 0.08, 0.04, x, 0.45 + j * 0.2, BZ + 3.06)

    ligo_lab(k, E, Z0)
    ligo_parking(k)
    k.done()


def ligo_lab(k, eave, z_lvea):
    """The laboratory wing, the offices and the entrance behind the vertex."""
    h = 5.4
    lab = [(6.7, -49.0), (6.7, z_lvea), (-29.3, z_lvea), (-29.3, -49.0)]
    ribbed(k.sheet('panel'), lab, 0.2, h, 1.5, 0.03, 0.05)
    band(k['trim'], lab, h - 0.35, 0.5, 0.1)
    band(k['concrete'], lab, 0.0, 0.25, 0.1)
    k['roof-grey'].blk(35.7, 0.2, 38.2, -11.3, h - 0.25, -29.8)
    south = Wall((6.7, -49.0), (-29.3, -49.0), (0, -1))
    west = Wall((6.7, z_lvea), (6.7, -49.0), (1, 0))
    glazing(k, south, 3.0, 15.0, 1.1, 1.3)
    glazing(k, south, 18.5, 27.0, 1.1, 1.3)
    door(k, south, 30.5, wide=1.9)
    for s in (6.0, 13.0):
        rollup(k, west, s, 3.4, 3.4, 0.0)
    glazing(k, west, 20.0, 34.0, 1.1, 1.3)
    door(k, west, 17.6)
    k['concrete'].blk(9.0, 0.3, 16.0, 11.2, -0.24, -20.0)
    # The mechanical penthouse and the plant on the lab roof.
    pent = [(-3.0, -24.0), (-3.0, z_lvea), (-19.0, z_lvea), (-19.0, -24.0)]
    ribbed(k.sheet('clad-white'), pent, h - 0.1, 8.6, 0.6, 0.04, 0.12)
    band(k['roof'], pent, 8.4, 0.35, 0.1)
    k['roof-grey'].blk(15.7, 0.2, 13.2, -11.0, 8.35, -17.3)
    for x, z in ((1.8, -30.0), (1.8, -36.0), (-8.0, -34.0), (-15.0, -40.0), (-23.0, -20.0), (-23.0, -31.0)):
        rtu(k, x, h, z)
    for x in (-7.0, -12.0):
        k['trim'].blk(1.2, 0.9, 13.0, x, h + 0.25, -32.0)
        k['trim'].blk(1.2, 2.0, 1.0, x, h + 0.25, -25.0)
    for x, z in ((4.0, -43.0), (-3.0, -44.0), (-26.0, -44.0), (-20.0, -27.0)):
        k['steel-dark'].rod((x, h, z), (x, h + 0.9, z), 0.12, 10)
    # The steel stair from the lab roof up to the high bay's, seen in every photograph.
    foot, head, z = -24.0, -14.0, z_lvea - 1.2
    for s in (-0.5, 0.5):
        k['steel-dark'].member((foot, h, z + s), (head, eave + 0.1, z + s), 0.08, 0.26)
        railing(k['steel-dark'], [(foot, h, z + s), (head, eave + 0.1, z + s)])
    for i in range(24):
        t = (i + 0.5) / 24
        k['steel-dark'].blk(0.3, 0.04, 1.0, lerp(foot, head, t), lerp(h, eave + 0.05, t), z)
    k['steel-dark'].blk(3.0, 0.08, 2.2, head + 1.5, eave + 0.05, z + 0.3)
    railing(k['steel-dark'], [(head, eave + 0.1, z - 0.7), (head + 3.0, eave + 0.1, z - 0.7), (head + 3.0, eave + 0.6, z + 1.5)])

    # The office wing.
    off = [(-29.3, -43.0), (-29.3, -31.0), (-66.0, -31.0), (-66.0, -43.0)]
    ho = 4.6
    ribbed(k.sheet('panel'), off, 0.2, ho, 1.5, 0.03, 0.05)
    band(k['trim'], off, ho - 0.35, 0.5, 0.1)
    band(k['concrete'], off, 0.0, 0.25, 0.1)
    k['roof-grey'].blk(36.4, 0.2, 11.7, -47.6, ho - 0.25, -37.0)
    for z, o in ((-31.0, 1), (-43.0, -1)):
        w = Wall((-31.0, z), (-65.0, z), (0, o))
        for i in range(5):
            glazing(k, w, 1.2 + i * 6.6, 6.4 + i * 6.6, 1.0, 1.35)
    for i in range(4):
        rtu(k, -34.5 - i * 8.0, ho, -37.0, 2.2, 1.1, 1.5)

    # The entrance: a glazed lobby under a canopy, behind a dark blue wall that sweeps up.
    lob = [(-66.0, -56.0), (-66.0, -31.0), (-79.0, -31.0), (-79.0, -56.0)]
    ribbed(k.sheet('panel'), lob, 0.2, ho + 0.6, 1.5, 0.03, 0.05)
    band(k['trim'], lob, ho + 0.25, 0.5, 0.1)
    k['roof-grey'].blk(12.7, 0.2, 24.7, -72.5, ho + 0.35, -43.5)
    e = Wall((-79.0, -31.0), (-79.0, -56.0), (-1, 0))
    glazing(k, e, 2.0, 15.0, 0.3, 3.9, 1.3, False)
    s = Wall((-66.0, -56.0), (-79.0, -56.0), (0, -1))
    glazing(k, s, 1.0, 12.4, 0.3, 3.9, 1.3, False)
    top = [(-60.0 - 24.0 * i / 16, 4.9 + 4.6 * (1 - i / 16) ** 1.8) for i in range(17)]
    fin = [(-60.0, 0.0, -57.4)] + [(x, y, -57.4) for x, y in top] + [(-84.0, 0.0, -57.4)]
    # The wall parts round the doors, so it is two leaves joined by a lintel.
    k['clad-blue'].ext([p if p[1] > 0 else (p[0], 4.0, p[2]) for p in fin], (0, 0, -0.45))
    for x0, x1 in ((-60.0, -66.5), (-79.5, -84.0)):
        k['clad-blue'].ext([(x0, 0, -57.4), (x0, 4.05, -57.4), (x1, 4.05, -57.4), (x1, 0, -57.4)], (0, 0, -0.45))
    k['trim'].blk(17.0, 0.3, 4.4, -73.0, 4.0, -59.6)
    for x in (-66.0, -80.0):
        k['red'].rod((x, 0.0, -61.2), (x, 4.0, -61.2), 0.22, 16)
    k['concrete-pale'].blk(24.0, 0.36, 12.0, -72.0, -0.26, -62.0)


def ligo_parking(k):
    """The car park's edge: asphalt, kerbs, stalls, lamps and a few cars for scale."""
    x0, x1, z0, z1 = -86.0, -46.0, -96.0, -72.0
    k['asphalt'].blk(x1 - x0, 0.36, z1 - z0, (x0 + x1) / 2, -0.28, (z0 + z1) / 2)
    k['asphalt'].blk(9.0, 0.36, 40.0, -50.5, -0.29, -116.0)
    k['asphalt'].blk(9.0, 0.36, 55.0, -90.5, -0.29, -73.0)
    for z in (z0, z1):
        k['concrete-pale'].blk(x1 - x0 - 10, 0.2, 0.3, (x0 + x1) / 2 - 5, 0.05, z)
    for i in range(13):
        x = x0 + 2.0 + i * 2.75
        for z, d in ((z0 + 2.9, 5.2), (z1 - 2.9, 5.2)):
            k['paint'].blk(0.12, 0.02, d, x, 0.075, z)
    cars = ((0, 0, 'panel'), (1, 0, 'red'), (3, 0, 'trim'), (4, 0, 'clad-blue'), (7, 0, 'panel'), (2, 1, 'steel-dark'),
            (5, 1, 'panel'), (6, 1, 'trim'), (9, 1, 'red'))
    for i, side, mat in cars:
        x = x0 + 2.0 + (i + 0.5) * 2.75
        z = z1 - 2.8 if side else z0 + 2.8
        car(k, x, 0.08, z, math.pi / 2 * (1 if side else -1), mat)
    for x in (-80.0, -58.0):
        k['steel-dark'].rod((x, 0, -84.0), (x, 7.0, -84.0), 0.08, 10, 0.05)
        k['steel-dark'].blk(0.5, 0.12, 1.6, x, 7.0, -84.0)


def vea(M, name, z0, z1):
    """A mid or end station: a high hall on the beam with its plant room alongside. Both
    have the same building at Hanford; the enclosure runs through a mid station."""
    st = empty(f'stage_{name}', (0, 0, 0))
    k = Kit(st, M)
    E, B, EM = 10.4, 5.2, 8.4
    x0, x1, xm = -9.2, 4.5, -18.7
    hall = [(x1, z0), (x1, z1), (x0, z1), (x0, z0)]
    lvea_shell(k, hall, E, B)
    gable(k, x0, x1, z0, z1, E, 0.4, 'z')
    zp = z1 - 20.5
    plant = [(x0, zp), (x0, z1 - 0.6), (xm, z1 - 0.6), (xm, zp)]
    lvea_shell(k, plant, EM, B)
    gable(k, xm, x0, zp, z1 - 0.6, EM, 0.3, 'z')
    # The low link along the hall's side.
    link = [(x0, z0 + 1.0), (x0, zp), (x0 - 3.4, zp), (x0 - 3.4, z0 + 1.0)]
    lvea_shell(k, link, 4.0, 3.0)
    k['roof'].blk(3.8, 0.2, zp - z0 - 0.8, x0 - 1.7, 4.0, (z0 + 1 + zp) / 2)
    k['concrete-pale'].blk(34.0, 0.38, z1 - z0 + 9.0, -9.0, -0.3, (z0 + z1) / 2)
    front = Wall((x0, z0), (x1, z0), (0, -1))
    back = Wall((xm, z1), (x1, z1), (0, 1))
    side = Wall((x1, z0), (x1, z1), (1, 0))
    yard = Wall((xm, zp), (xm, z1), (-1, 0))
    portal(k, lambda u, y, v: (u, y, z0 - v))
    if name == 'ligo_mid':
        portal(k, lambda u, y, v: (u, y, z1 + v))
    door(k, front, 2.0)
    rollup(k, yard, 5.0, 4.2, 4.6)
    door(k, yard, 10.0)
    rollup(k, yard, 15.0, 3.0, 3.4)
    door(k, back, 12.5)
    door(k, back, 5.0)
    door(k, side, 8.0)
    door(k, side, 21.0)
    for w, s in ((side, 14.0), (yard, 18.6), (back, 2.4)):
        w.box(k['steel-dark'], s, 3.0, 1.8, 1.5, 0.0, 0.1)
        for i in range(7):
            w.box(k['trim'], s, 3.08 + i * 0.2, 1.7, 0.06, 0.08, 0.16)
    for w in (front, back, side, yard):
        for q in (0.25, 0.75):
            w.box(k['trim'], w.length * q, 4.6, 0.42, 0.24, 0.0, 0.3)
    for i in range(1, 4):
        x, z = side.at(i * 6.9, 0.14)
        k['roof'].member((x, 0.35, z), (x, E - 0.4, z), 0.14)
    dewar(k, -5.4, z0 - 2.4, 11.4, 1.3, face=-1.0)
    if name == 'ligo_mid':
        dewar(k, -4.6, z1 + 2.4, 11.4, 1.3)
    rtu(k, xm + 3.0, EM + 0.15, z1 - 6.0)
    rtu(k, xm + 3.0, EM + 0.15, z1 - 11.0)
    # A met mast stands beside each outlying station.
    mx, mz = x1 + 9.0, z1 - 3.0
    k['trim'].member((mx, 0, mz), (mx, 11.0, mz), 0.16)
    k['trim'].member((mx - 0.9, 10.6, mz), (mx + 0.9, 10.6, mz), 0.06)
    k['steel-dark'].rod((mx - 0.9, 10.6, mz), (mx - 0.9, 11.1, mz), 0.05, 8)
    k['steel-dark'].rod((mx + 0.9, 10.6, mz), (mx + 0.9, 11.1, mz), 0.05, 8)
    k.done()


# VIRGO
def rrect(x0, x1, z0, z1, r, n=6):
    """A rounded plan rectangle as [(x, z, nx, nz)]."""
    pts = []
    for cx, cz, a0 in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 1), (x0 + r, z0 + r, 2), (x1 - r, z0 + r, 3)):
        for i in range(n + 1):
            a = math.pi / 2 * (a0 + i / n)
            c, s = math.cos(a), math.sin(a)
            pts.append((cx + r * c, cz + r * s, c, s))
    return pts


def lapped(sheet, plan, y0, y1, pitch=0.42, depth=0.06, top=None):
    """Virgo's siding: horizontal corrugations run round rounded corners. `top` lifts the
    upper edge as a function of x and z, for a curved eave."""
    rows = [(y0, 0.0)]
    n = int((y1 - y0) / pitch)
    p = (y1 - y0) / n
    for i in range(n):
        y = y0 + i * p
        rows += [(y + p * 0.35, 0.0), (y + p * 0.45, depth), (y + p * 0.85, depth), (y + p * 0.95, 0.0)]
    rows.append((y1, 0.0))
    m = len(plan)
    rings = []
    for y, d in rows:
        ring = []
        for x, z, nx, nz in plan:
            yy = y
            if top:
                yy = y0 + (y - y0) * (top(x, z) - y0) / (y1 - y0)
            ring.append((x + nx * d, yy, z + nz * d))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        a, b = a + a[:1], b + b[:1]
        sheet.strip(b, a)
    return m


GAL_W, GAL_WALL, GAL_H = 3.35, 1.7, 4.7       # Virgo's arm gallery: half width, eave, crown


def gallery(k, T, length, w, wall, crown, rib=1.0, vents=0, deck=VIRGO_DECK):
    """A corrugated blue vault on low concrete walls. T maps (across, y, along)."""
    n = 14
    vault = lambda g: [((w + g) * math.cos(math.pi * i / n), deck + wall + (crown - wall + g) * math.sin(math.pi * i / n)) for i in range(n + 1)]
    ring = lambda sec, z: [T(x, y, z) for x, y in sec]
    outer, inner = vault(0.0), vault(-0.12)
    k.sheet('virgo-blue').strip(ring(outer, length), ring(outer, 0.0))
    k.sheet('interior').strip(ring(inner, 0.0), ring(inner, length))
    for z, a, b in ((0.0, outer, inner), (length, inner, outer)):
        k.sheet('virgo-blue').strip(ring(a, z), ring(b, z))
    hi, lo = vault(0.055), vault(0.004)
    cnt = round(length / rib)
    for i in range(cnt):
        z = (i + 0.5) * length / cnt
        k.sheet('virgo-blue').strip(ring(hi, z), ring(lo, z - 0.11))
        k.sheet('virgo-blue').strip(ring(lo, z + 0.11), ring(hi, z))
    for s in (-1, 1):
        q = [(s * (w - 0.22), deck - 0.6), (s * (w - 0.02), deck - 0.6), (s * (w - 0.02), deck + wall), (s * (w - 0.22), deck + wall)]
        a, b = [T(x, y, 0.0) for x, y in q], [T(x, y, length) for x, y in q]
        k['concrete-pale'].add(a + b, [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)])
        g = [(s * (w - 0.02), deck + wall - 0.1), (s * (w + 0.16), deck + wall - 0.1), (s * (w + 0.16), deck + wall + 0.1), (s * (w - 0.02), deck + wall + 0.1)]
        a, b = [T(x, y, 0.0) for x, y in g], [T(x, y, length) for x, y in g]
        k['virgo-dark'].add(a + b, [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)])
    # Ridge vents: a shallow eyebrow over a dark louvre, one every 14 m or so.
    for i in range(vents):
        z = (i + 0.5) * length / vents
        y0 = deck + crown
        # The underside is bowed so that it stays inside the vault's skin.
        sec = [(-1.25, -0.24), (-0.7, 0.14), (0.0, 0.3), (0.7, 0.14), (1.25, -0.24), (0.0, -0.05)]
        m = len(sec)
        for mat, f, dz in (('virgo-blue', 1.0, 0.8), ('interior', 0.72, 0.83)):
            a = [T(x * f, y0 + y * f, z - dz) for x, y in sec]
            b = [T(x * f, y0 + y * f - (0.02 if f == 1.0 else 0.0), z + dz) for x, y in sec]
            k[mat].add(a + b, [tuple(range(m))[::-1], tuple(range(m, 2 * m))] + [(j, (j + 1) % m, m + (j + 1) % m, m + j) for j in range(m)])


def virgo_arm(M):
    st = empty('stage_virgo_arm', (0, 0, 0))
    k = Kit(st, M)
    # The embankment: a grass bank carrying the gallery and the service road.
    k['grass'].ext([(-15.5, -0.4, 0), (-13.5, VIRGO_DECK, 0), (6.5, VIRGO_DECK, 0), (8.6, -0.4, 0)], (0, 0, 200.0))
    k['gravel'].blk(4.2, 0.5, 200.0, -9.2, VIRGO_DECK - 0.44, 100.0)
    k['concrete'].blk(6.4, 0.4, 200.0, 0, VIRGO_DECK - 0.25, 100.0)
    gallery(k, lambda x, y, z: (x, y, z), 200.0, GAL_W, GAL_WALL, GAL_H, 1.0, 14)
    for i in range(39):
        for s in (-1, 1):
            k['concrete'].blk(0.05, GAL_WALL - 0.12, 0.09, s * (GAL_W - 0.01), VIRGO_DECK, 5.0 * (i + 1))
    # Side doors with a hooded landing and steps, on the road side.
    for z in (52.0, 152.0):
        k['virgo-blue'].ext([(-3.0, VIRGO_DECK, z - 0.9), (-3.0, VIRGO_DECK + 2.9, z - 0.9), (-4.15, VIRGO_DECK + 2.55, z - 0.9),
                             (-4.15, VIRGO_DECK, z - 0.9)], (0, 0, 1.8))
        k['trim'].blk(0.05, 2.1, 1.0, -4.17, VIRGO_DECK + 0.05, z)
        k['steel-dark'].blk(0.05, 0.14, 0.05, -4.21, VIRGO_DECK + 1.05, z + 0.36)
        k['concrete'].blk(1.4, 0.1, 2.2, -4.8, VIRGO_DECK, z)
        railing(k['steel-dark'], [(-5.4, VIRGO_DECK + 0.1, z - 1.0), (-4.3, VIRGO_DECK + 0.1, z - 1.0)], 1.0, 1.1)
    k.done()


def flat_roof(k, plan, y, mat='roof-grey', thick=0.25):
    k[mat].ext([(x, y - thick, z) for x, z, *_ in plan], (0, thick, 0))


def windows_grid(k, w, s0, s1, ys, wide, high, bay):
    n = max(1, int((s1 - s0) / bay))
    for y in ys:
        for i in range(n):
            s = s0 + (s1 - s0) * (i + 0.5) / n
            w.box(k['trim'], s, y - 0.06, wide + 0.16, high + 0.12, 0.0, 0.1)
            w.box(k['glass'], s, y, wide, high, 0.0, 0.13)


def virgo_corner(M):
    st = empty('stage_virgo_corner', (0, 0, 0))
    k = Kit(st, merged(M, gravel='concrete-pale', paint='clad-white', roof='clad-white', red='virgo-blue', interior='steel-dark'))
    top, cx, cz = 4.8, -1.2, -1.5
    # The mound the central building stands on; the galleries run into it at floor level.
    k['grass'].lathe([(0, -0.4), (55.0, -0.4), (54.0, 0.0), (48.0, 2.4), (41.0, 4.4), (37.0, top - 0.06), (0, top - 0.06)], (cx, 0, cz), 'y', 72)
    k['concrete-pale'].lathe([(0, top - 0.3), (35.0, top - 0.3), (35.0, top + 0.02), (0, top + 0.02)], (cx, 0, cz), 'y', 72)
    k['asphalt'].lathe([(18.0, top - 0.2), (33.0, top - 0.2), (33.0, top + 0.06), (18.0, top + 0.06)], (cx, 0, cz), 'y', 40, math.pi * 0.72, math.pi * 1.45, True, k['asphalt'])

    # THE CENTRAL BUILDING: white corrugated walls round soft corners, a low vaulted roof.
    x0, x1, z0, z1 = -17.0, 14.6, -18.6, 15.2
    H, lift = 11.4, 1.6
    xm, half = (x0 + x1) / 2, (x1 - x0) / 2
    eave = lambda x, z: top + H + lift * (1 - ((x - xm) / half) ** 2)
    plan = rrect(x0, x1, z0, z1, 3.0, 7)
    lapped(k.sheet('clad-white'), plan, top, top + H, 0.46, 0.07, eave)
    # The roof sheet, its paler middle bays, and the dark line of the eave.
    dense = []
    for a, b in zip(plan, plan[1:] + plan[:1]):
        m = max(1, int(math.dist(a[:2], b[:2]) / 2.0))
        dense += [tuple(lerp(a[i], b[i], j / m) for i in range(4)) for j in range(m)]
    rim = lambda g, dy: [(x + nx * g, eave(x, z) + dy, z + nz * g) for x, z, nx, nz in dense]
    k['steel-dark'].loft([rim(-0.3, -0.1), rim(0.28, -0.1), rim(0.28, 0.16), rim(-0.3, 0.16)], caps=False)
    nx = 16
    for i in range(nx):
        a, b = lerp(x0, x1, i / nx), lerp(x0, x1, (i + 1) / nx)
        inset = lambda x: 3.0 - math.sqrt(max(0.0, 9.0 - max(0.0, abs(x - xm) - (half - 3.0)) ** 2))
        mat = 'roof' if 6 <= i <= 9 else 'roof-grey'
        q = [(a, eave(a, 0) + 0.1, z0 + inset(a)), (a, eave(a, 0) + 0.1, z1 - inset(a)), (b, eave(b, 0) + 0.1, z1 - inset(b)), (b, eave(b, 0) + 0.1, z0 + inset(b))]
        k[mat].ext(q, (0, 0.1, 0))
        k['trim'].member((a, eave(a, 0) + 0.22, z0 + inset(a) + 0.1), (a, eave(a, 0) + 0.22, z1 - inset(a) - 0.1), 0.08, 0.06)
    south = Wall((x1 - 3, z0), (x0 + 3, z0), (0, -1))
    west = Wall((x1, z1 - 3), (x1, z0 + 3), (1, 0))
    east = Wall((x0, z0 + 3), (x0, z1 - 3), (-1, 0))
    for w, items in ((west, ((6.0, 4.4, 4.2), (20.0, 4.0, 4.6))), (south, ((5.0, 4.0, 3.2),)), (east, ((14.0, 4.0, 4.2),))):
        for s, wide, high in items:
            w.box(k['steel-dark'], s, top, wide + 0.3, high + 0.15, 0.0, 0.12)
            for q in (-1, 1):
                w.box(k['trim'], s + q * wide * 0.25, top + 0.03, wide * 0.5 - 0.04, high, 0.0, 0.17)
    for w, s in ((west, 13.0), (west, 25.5), (south, 12.0), (south, 20.0), (east, 6.0)):
        door(k, w, s, top, 1.1, 2.3, proud=0.17)
    for w in (south, west, east):
        for q in (0.2, 0.5, 0.8):
            w.box(k['steel-dark'], w.length * q, top + H - 0.7, 0.5, 0.3, 0.0, 0.9)
    # Air-handling plant in its walled yard on the south-east.
    for i, (w, h, d) in enumerate(((6.0, 2.6, 2.6), (4.0, 3.2, 2.4), (5.0, 2.2, 2.4))):
        k['trim'].blk(w, h, d, x0 - 0.5 + i * 6.4, top + 0.05, z0 - 3.4)
        for j in range(6):
            k['steel-dark'].blk(w * 0.8, 0.08, 0.05, x0 - 0.5 + i * 6.4, top + 0.5 + j * 0.25, z0 - 3.4 - d / 2)
        k['steel-dark'].disc((x0 - 0.5 + i * 6.4, top + 0.05 + h, z0 - 3.4), 'y', 0.8, 0.15, 16)
        k['trim'].blk(1.0, 1.0, 2.6, x0 - 0.5 + i * 6.4, top + 1.0, z0 - 1.2)

    # The gallery mouths: a concrete headwall and the raking walls that hold the bank back.
    for T in (lambda x, y, z: (x, y, z), lambda x, y, z: (z, y, -x)):
        q = [(-5.0, VIRGO_DECK - 1.0), (-5.0, 6.3), (5.0, 6.3), (5.0, VIRGO_DECK - 1.0)]
        a, b = [T(x, y, 30.0) for x, y in q], [T(x, y, 31.0) for x, y in q]
        k['concrete'].add(a + b, [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)])
        for s in (-1, 1):
            q = [(30.5, -0.4), (30.5, 5.7), (38.0, 5.5), (57.0, 1.3), (57.0, -0.4)]
            a, b = [T(s * 4.3, y, z) for z, y in q], [T(s * 4.7, y, z) for z, y in q]
            k['concrete'].add(a + b, [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)])
        q = [T(-4.3, -0.4, 31), T(4.3, -0.4, 31), T(4.3, VIRGO_DECK, 31), T(-4.3, VIRGO_DECK, 31)]
        v = T(0, 0, 1)
        k['concrete'].ext(q, (v[0] * 27, 0, v[2] * 27))

    # The mode cleaner's own gallery, beside the west arm, and the building at its end.
    gallery(k, lambda x, y, z: (30.0 + z, y, -9.4 - x), 108.0, 2.35, 1.7, 3.3, 1.0, 0)
    k['grass'].ext([(30.0, -0.4, 5.0), (30.0, VIRGO_DECK, 4.0), (30.0, VIRGO_DECK, -14.0), (30.0, -0.4, -16.0)], (122.0, 0, 0))
    mc = rrect(138.0, 149.0, -16.4, -5.4, 1.2, 5)
    lapped(k.sheet('clad-white'), mc, VIRGO_DECK, 12.4, 0.46, 0.07)
    flat_roof(k, mc, 12.6)
    k['trim'].loft([[(x + a * g, y, z + b * g) for x, z, a, b in mc] for g, y in ((-0.2, 12.3), (0.2, 12.3), (0.2, 12.7), (-0.2, 12.7))], caps=False)
    door(k, Wall((149.0, -6.6), (149.0, -15.2), (1, 0)), 4.0, VIRGO_DECK, 1.6, 2.6, proud=0.17)

    virgo_campus(k)
    k.done()


def virgo_campus(k):
    """The offices round their courtyard, the control building against them, the plant block."""
    # Offices: a low square ring.
    cx, cz, a, c = 126.0, -64.0, 17.5, 8.0
    outer, inner = rrect(cx - a, cx + a, cz - a, cz + a, 2.4, 6), rrect(cx - c, cx + c, cz - c, cz + c, 1.0, 6)
    h = 7.2
    lapped(k.sheet('clad-white'), outer, 0.0, h, 0.46, 0.06)
    lapped(k.sheet('panel'), [(x, z, -p, -q) for x, z, p, q in inner][::-1], 0.0, h, 0.9, 0.03)
    ring = lambda p, g, y: [(x + u * g, y, z + v * g) for x, z, u, v in p]
    k['roof'].loft([ring(outer, 0.35, h - 0.25), ring(outer, 0.35, h + 0.1), ring(inner, -0.2, h - 0.5), ring(inner, -0.2, h - 0.85), ring(outer, 0.35, h - 0.25)], caps=False)
    k['gravel'].blk(16.0, 0.2, 16.0, cx, -0.05, cz)
    for w in (Wall((cx - a, cz + a), (cx + a, cz + a), (0, 1)), Wall((cx + a, cz + a), (cx + a, cz - a), (1, 0)),
              Wall((cx + a, cz - a), (cx - a, cz - a), (0, -1)), Wall((cx - a, cz - a), (cx - a, cz + a), (-1, 0))):
        windows_grid(k, w, 3.4, 31.6, (1.1, 4.4), 1.9, 1.3, 3.1)
    for i in range(2):
        for j in range(3):
            k['glass'].box(cx - 5.0 + j * 4.0, h + 0.35, cz + 11.0 + i * 3.2, 3.6, 0.08, 2.6, rot=Matrix.Rotation(-0.16, 3, 'X'))
            k['steel-dark'].blk(3.4, 0.35, 0.1, cx - 5.0 + j * 4.0, h - 0.1, cz + 12.0 + i * 3.2)

    # The control building: three storeys, one tall glazed stair.
    x0, x1, z0, z1, hc = 81.0, 99.0, -79.0, -61.5, 10.2
    p = rrect(x0, x1, z0, z1, 2.2, 6)
    lapped(k.sheet('clad-white'), p, 0.0, hc, 0.46, 0.06)
    flat_roof(k, p, hc + 0.1)
    k['steel-dark'].loft([[(x + u * g, y, z + v * g) for x, z, u, v in p] for g, y in ((-0.3, hc - 0.05), (0.25, hc - 0.05), (0.25, hc + 0.4), (-0.3, hc + 0.4), (-0.3, hc - 0.05))], caps=False)
    s = Wall((x1, z0), (x0, z0), (0, -1))
    s.box(k['steel-dark'], 11.5, 0.05, 2.9, 8.3, 0.0, 0.12)
    s.box(k['glass'], 11.5, 0.2, 2.6, 8.0, 0.0, 0.17)
    for i in range(1, 5):
        s.box(k['trim'], 11.5, 0.2 + i * 1.6, 2.6, 0.1, 0.0, 0.22)
    s.box(k['trim'], 10.7, 0.2, 0.09, 8.0, 0.0, 0.22)
    s.box(k['trim'], 9.0, 2.6, 2.4, 0.15, 0.0, 1.6)
    door(k, s, 9.0, 0.0, 1.8, 2.3, proud=0.17)
    windows_grid(k, s, 2.5, 7.0, (1.2, 4.4, 7.4), 1.4, 1.2, 2.2)
    windows_grid(k, Wall((x0, z0), (x0, z1), (-1, 0)), 2.6, 15.0, (1.2, 4.4, 7.4), 1.5, 1.2, 2.6)
    windows_grid(k, Wall((x1, z1), (x1, z0), (1, 0)), 2.6, 15.0, (4.4, 7.4), 1.5, 1.2, 2.6)
    rtu(k, 86.0, hc + 0.1, -74.0)
    rtu(k, 91.0, hc + 0.1, -74.0)
    k['trim'].blk(5.0, 2.2, 4.0, 88.0, hc + 0.1, -66.5)
    k['clad-white'].blk(9.0, 3.4, 4.6, 104.0, 0.0, -67.0)
    k['roof-grey'].blk(9.0, 0.2, 5.0, 104.0, 3.4, -67.0)

    # The plant block by the gate, its roof full of chillers behind a parapet.
    p = rrect(14.0, 28.0, -93.0, -79.0, 1.4, 5)
    lapped(k.sheet('clad-white'), p, 0.0, 9.0, 0.46, 0.06)
    flat_roof(k, p, 8.2)
    for x in (17.5, 21.0, 24.5):
        rtu(k, x, 8.2, -86.0, 2.6, 1.6, 6.0)
    door(k, Wall((14.0, -91.0), (14.0, -81.0), (-1, 0)), 5.0, 0.0, 3.0, 3.2, proud=0.17)
    # Roads and the forecourt between them.
    k['asphalt'].blk(66.0, 0.34, 22.0, 62.0, -0.26, -86.0)
    k['asphalt'].blk(60.0, 0.33, 12.0, 118.0, -0.26, -91.0)
    k['asphalt'].blk(7.0, 0.35, 60.0, 34.0, -0.26, -66.0)
    for i in range(10):
        k['paint'].blk(0.12, 0.02, 5.0, 100.0 + i * 2.8, 0.07, -94.0)
    for i, mat in ((0, 'panel'), (1, 'virgo-dark'), (3, 'red'), (4, 'trim'), (6, 'panel'), (8, 'steel-dark')):
        car(k, 101.4 + i * 2.8, 0.07, -94.0, math.pi / 2, mat)
    # The white barrel store beside the mode cleaner's gallery.
    n = 12
    arc = lambda r: [(r * math.cos(math.pi * i / n), r * math.sin(math.pi * i / n)) for i in range(n + 1)]
    sec = arc(2.8) + arc(2.65)[::-1]
    k['clad-white'].ext([(84.0, y, -21.0 + x) for x, y in sec], (17.0, 0, 0))
    k['steel-dark'].ext([(94.0, y, -21.0 + x) for x, y in arc(2.64)], (0.1, 0, 0))


def virgo_end(M):
    st = empty('stage_virgo_end', (0, 0, 0))
    k = Kit(st, M)
    d = VIRGO_DECK
    k['grass'].ext([(-26.0, -0.4, -13), (-23.0, d - 0.02, -13), (14.0, d - 0.02, -13), (17.0, -0.4, -13)], (0, 0, 56.0))
    k['grass'].ext([(-15.5, -0.4, -40), (-13.5, d - 0.02, -40), (6.5, d - 0.02, -40), (8.6, -0.4, -40)], (0, 0, 27.0))
    # The hall's plan bows out like a hull and narrows to the plant sheds behind.
    half = lambda z: 9.6 * math.sqrt(max(0.0, 1 - ((z - 1.5) / 24.0) ** 2)) - 0.012 * (z + 13) ** 1.2
    side = [(-half(z), z) for z in [lerp(-11.0, 11.5, i / 14) for i in range(15)]]
    right = [(-x, z) for x, z in side[::-1]]
    c0, c1 = side[0][0], side[-1][0]
    arc = lambda x, z, a0, a1, r: [(x + r * math.cos(lerp(a0, a1, i / 5)), z + r * math.sin(lerp(a0, a1, i / 5))) for i in range(6)]
    pts = right + arc(-c0 - 2.0, -11.0, 0, -math.pi / 2, 2.0)[1:] + arc(c0 + 2.0, -11.0, -math.pi / 2, -math.pi, 2.0)[:-1] + side
    pts += arc(c1 + 2.0, 11.5, math.pi, math.pi / 2, 2.0)[1:] + arc(-c1 - 2.0, 11.5, math.pi / 2, 0, 2.0)[:-1]
    plan = []
    for i, p in enumerate(pts):
        a, b = pts[i - 1], pts[(i + 1) % len(pts)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        n = Vector((-t.y, t.x))
        if n.dot(Vector((p[0], p[1] - 0.5))) < 0:
            n = -n
        plan.append((p[0], p[1], n.x, n.y))
    H = 12.6
    # lapped() winds for a plan running the way rrect's does.
    plan = plan if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(plan, plan[1:] + plan[:1])) > 0 else plan[::-1]
    lapped(k.sheet('clad-white'), plan, d, H, 0.46, 0.07)
    flat_roof(k, plan, H + 0.1)
    k['steel-dark'].loft([[(x + u * g, y, z + v * g) for x, z, u, v in plan] for g, y in ((-0.3, H - 0.05), (0.25, H - 0.05), (0.25, H + 0.45), (-0.3, H + 0.45), (-0.3, H - 0.05))], caps=False)
    railing(k['trim'], [(-6.0, H + 0.1, 8.0), (-6.0, H + 0.1, -8.0), (6.0, H + 0.1, -8.0), (6.0, H + 0.1, 8.0)], 1.1, 2.0)
    rtu(k, -3.0, H + 0.1, 5.0)
    rtu(k, 3.0, H + 0.1, 3.0)
    # The blue hood that joins the gallery to the hall.
    k['virgo-blue'].ext([(-5.8, d, -18.5), (-5.8, d + 4.7, -18.5), (-5.8, d + 7.2, -11.5), (-5.8, d, -11.5)], (11.6, 0, 0))
    for i in range(13):
        x = -5.6 + i * 11.2 / 12
        k['virgo-blue'].member((x, d + 4.73, -18.45), (x, d + 7.23, -11.5), 0.09, 0.07)
    portal_w = [(-GAL_W - 0.5, d), (-GAL_W - 0.5, d + 5.0), (GAL_W + 0.5, d + 5.0), (GAL_W + 0.5, d)]
    k['virgo-dark'].ext([(x, y, -18.9) for x, y in portal_w], (0, 0, 0.45))
    # The plant sheds: transverse vaults shrinking to a point, behind the hall.
    zs = [13.6, 18.2, 22.8, 27.4, 32.0]
    hw = lambda z: 7.6 * (1 - ((z - 13.0) / 24.0) ** 1.4)
    for z0, z1 in zip(zs, zs[1:]):
        w0, w1 = hw(z0), hw(z1)
        k['panel'].ext([(-w0, d, z0), (w0, d, z0), (w1, d, z1), (-w1, d, z1)], (0, 3.6, 0))
        n = 8
        zc, r = (z0 + z1) / 2, (z1 - z0) / 2
        a = [(-lerp(w1, w0, (1 + math.cos(math.pi * i / n)) / 2) - 0.2, d + 3.6 + 1.3 * math.sin(math.pi * i / n), zc - r * math.cos(math.pi * i / n)) for i in range(n + 1)]
        a = [(-lerp(w0, w1, (z - z0) / (z1 - z0)) - 0.2, y, z) for _x, y, z in a]
        b = [(-x, y, z) for x, y, z in a]
        k['roof-grey'].add(a + b, [tuple(range(n + 1)), tuple(range(2 * n + 1, n, -1))] + [(i, n + 1 + i, n + 2 + i, i + 1) for i in range(n)] + [(0, n, 2 * n + 1, n + 1)])
    k['concrete-pale'].ext([(-1.6, d - 0.3, 32.0), (1.6, d - 0.3, 32.0), (0.3, d - 0.3, 38.0), (-0.3, d - 0.3, 38.0)], (0, 0.4, 0))
    # The yard, the horizontal nitrogen tank on its pad, a site cabin.
    k['asphalt'].ext([(-3.4, d - 0.3, -24.0), (-9.0, d - 0.3, -26.0), (-21.5, d - 0.3, -10.0), (-21.0, d - 0.3, 14.0), (-9.0, d - 0.3, 24.0), (-5.0, d - 0.3, 14.0)], (0, 0.36, 0))
    k['concrete'].blk(5.2, 0.3, 10.0, -7.4, d - 0.05, -27.0)
    k['roof'].lathe([(0, 0), (0.7, 0.12), (1.1, 0.55), (1.1, 6.6), (0.7, 7.05), (0, 7.2)], (-7.4, d + 1.75, -30.6), 'z', 24)
    for z in (-29.0, -25.2):
        k['trim'].blk(1.9, 1.0, 0.3, -7.4, d + 0.2, z)
    railing(k['trim'], [(-9.8, d + 0.2, -31.8), (-9.8, d + 0.2, -22.2), (-5.0, d + 0.2, -22.2), (-5.0, d + 0.2, -31.8), (-9.8, d + 0.2, -31.8)], 1.9, 1.6)
    k['panel'].blk(2.5, 2.6, 6.2, -19.0, d + 0.05, -8.0, 0.3)
    e = Wall((-half(-4.0), -4.0), (-half(6.0), 6.0), (-1, 0))
    e.box(k['steel-dark'], 5.0, d, 4.4, 4.7, -0.3, 0.3)
    e.box(k['trim'], 5.0, d + 0.03, 4.0, 4.5, -0.3, 0.36)
    w = Wall((half(-4.0), -4.0), (half(6.0), 6.0), (1, 0))
    w.box(k['steel-dark'], 4.0, d, 1.3, 2.4, -0.3, 0.3)
    w.box(k['trim'], 4.0, d + 0.03, 1.1, 2.25, -0.3, 0.36)
    k.done()


# THE QUADRUPLE SUSPENSION
# Heights over the hall floor. The fibre stage is 0.602 m; the others are read from the
# labelled drawing against the 34 cm mass.
TM_R, TM_FLAT = 0.170, 0.1632
Y_TEST, Y_PUM, Y_UIM, Y_TOP, Y_TIP = HALL_BEAM, HALL_BEAM + 0.602, HALL_BEAM + 0.942, HALL_BEAM + 1.252, HALL_BEAM + 1.70
Y_TABLE = 3.72            # underside of the optics table the cage bolts to
RC = -0.170               # the reaction chain's axis: 5 mm behind the main chain's


def flatted(yc, z, inset=0.0, n=96, r=TM_R, flat=TM_FLAT):
    """The masses' outline: a circle with a flat down each side."""
    q, f = r - inset, flat - inset
    return [(max(-f, min(f, q * math.cos(TAU * i / n))), yc + q * math.sin(TAU * i / n), z) for i in range(n)]


def optic(b, yc, z0, z1, ch=0.0025, r=TM_R, flat=TM_FLAT):
    b.loft([flatted(yc, z0, ch, r=r, flat=flat), flatted(yc, z0 + ch, 0, r=r, flat=flat),
            flatted(yc, z1 - ch, 0, r=r, flat=flat), flatted(yc, z1, ch, r=r, flat=flat)])


def bosem(k, tip, d, flange=0.044):
    """An optical sensor and coil: d is the unit direction it points along."""
    t, d = Vector(tip), Vector(d)
    k['copper'].rod(t, t - d * 0.012, 0.0135, 14)
    k['steel'].rod(t - d * 0.012, t - d * 0.046, 0.0195, 16)
    c = t - d * 0.026
    side = Vector((0, 1, 0)) if abs(d.y) < 0.5 else Vector((1, 0, 0))
    k['steel-dark'].member(c - d * 0.003, c + d * 0.003, flange, flange, 0.004, up=side)
    k['steel'].rod(t - d * 0.046, t - d * 0.058, 0.009, 12)


def metal_mass(k, yc, zc, kind):
    """An upper mass: two waisted plates round crossed blade springs. `kind` is top or uim."""
    s = k['steel']
    hx, hz = 0.245, 0.062
    plan = [(-hx, -0.034), (-0.215, -0.048), (-0.115, -hz), (0.115, -hz), (0.215, -0.048), (hx, -0.034),
            (hx, 0.034), (0.215, 0.048), (0.115, hz), (-0.115, hz), (-0.215, 0.048), (-hx, 0.034)]
    for y0, y1 in ((-0.042, -0.029), (0.029, 0.042)):
        ins = lambda q, y: [(x * (1 - q / hx), yc + y, zc + z * (1 - q / hz)) for x, z in plan]
        s.loft([ins(0.0012, y0), ins(0, y0 + 0.0012), ins(0, y1 - 0.0012), ins(0.0012, y1)])
    # The spine, end clamps and spacers between the plates.
    k['steel-dull'].box(0, yc, zc, 0.10, 0.058, 0.074)
    for e in (-1, 1):
        k['steel-dull'].box(e * 0.205, yc, zc, 0.05, 0.058, 0.05)
        for z in (-0.036, 0.036):
            k['steel-dull'].rod((e * 0.11, yc - 0.029, zc + z), (e * 0.11, yc + 0.029, zc + z), 0.007, 12)
        # The wire clamp on top, holding the wire that carries this mass.
        k['steel-dark'].box(e * 0.200, yc + 0.052, zc, 0.034, 0.020, 0.022)
        s.rod((e * 0.200, yc + 0.062, zc), (e * 0.200, yc + 0.070, zc), 0.006, 12)
    # Two blades, root to tip in opposite directions.
    for e in (-1, 1):
        q = [(-e * 0.185, e * 0.006), (-e * 0.185, e * 0.054), (e * 0.165, e * 0.030), (e * 0.165, e * 0.018)]
        k['blade'].ext([(x, yc + 0.004 + (0.006 if x * e > 0 else 0), zc + z) for x, z in q], (0, 0.004, 0))
    # Cap screws round the plates.
    for x, z in ((0.225, 0.022), (0.225, -0.022), (0.175, 0.040), (0.175, -0.040), (0.11, 0.048), (0.11, -0.048), (0.04, 0.050), (0.04, -0.050)):
        for e in (-1, 1):
            k['steel-dark'].rod((e * x, yc + 0.042, zc + z), (e * x, yc + 0.047, zc + z), 0.0045, 10)
            k['steel-dark'].rod((e * x, yc - 0.047, zc + z), (e * x, yc - 0.042, zc + z), 0.0045, 10)
    if kind == 'top':
        # Trim masses: knurled stacks on the plate, with the pitch adjuster between them.
        for x, z in ((-0.062, 0.018), (0.062, -0.018)):
            for i in range(3):
                s.rod((x, yc + 0.043 + i * 0.012, zc + z), (x, yc + 0.053 + i * 0.012, zc + z), 0.023, 14)
            s.rod((x, yc + 0.078, zc + z), (x, yc + 0.092, zc + z), 0.005, 10)
        s.rod((0, yc + 0.056, zc - 0.05), (0, yc + 0.056, zc + 0.05), 0.006, 12)
        s.rod((0, yc + 0.056, zc - 0.012), (0, yc + 0.056, zc + 0.012), 0.013, 16)
        k['steel-dull'].box(0, yc + 0.049, zc, 0.03, 0.014, 0.05)
    else:
        for x in (-0.05, 0.05):
            s.rod((x - 0.03, yc + 0.058, zc), (x + 0.03, yc + 0.058, zc), 0.014, 16)
            k['steel-dull'].box(x, yc + 0.046, zc, 0.03, 0.010, 0.03)


def fibre(b, x, z, y0, y1):
    """A silica fibre between two horns: 3 mm stock, 0.8 mm neck, thin middle (drawn 1.2 mm)."""
    half = [(0, 0), (0.0016, 0), (0.0016, 0.014), (0.0009, 0.019), (0.0009, 0.036), (0.0006, 0.046)]
    length = y1 - y0
    b.lathe(half + [(r, length - t) for r, t in half[::-1]], (x, y0, z), 'y', 10)


def ears(b, yc, zc, up):
    """The bonded silica ears on each flat, two horns apiece."""
    for e in (-1, 1):
        x0, x1 = e * (TM_FLAT - 0.0005), e * 0.1755
        d = 1 if up else -1
        b.ext([(x0, yc - d * 0.024, zc - 0.032), (x1, yc - d * 0.014, zc - 0.032), (x1, yc - d * 0.002, zc - 0.032), (x0, yc + d * 0.004, zc - 0.032)], (0, 0, 0.064))
        for z in (-0.015, 0.015):
            b.rod((e * 0.1712, yc - d * 0.004, zc + z), (e * 0.1712, yc + d * 0.004, zc + z), 0.0042, 10, 0.0017)


def wire_loop(b, yc, zc, y_top, r=TM_R, dz=0.012):
    """Two steel loops cradling a mass: down one flat, under it, up the other."""
    for z in (-dz, dz):
        path = [(-0.1712, y_top, zc + z), (-0.1712, yc + 0.02, zc + z)]
        path += [((r + 0.0012) * math.cos(math.pi * (1 + i / 28)), yc + (r + 0.0012) * math.sin(math.pi * (1 + i / 28)), zc + z) for i in range(1, 28)]
        path += [(0.1712, yc + 0.02, zc + z), (0.1712, y_top, zc + z)]
        # Between the corner of each flat and the round the wire bridges, never cuts.
        path = [(math.copysign(max(abs(x), 0.0), x), y, q) for x, y, q in path]
        b.sweep(path, 0.0008, 6)


def quad_chain(M, st, zc, names, reaction):
    """One chain, nested so that each mass turns about the point its wires hang from."""
    ys = (Y_TIP, Y_TOP, Y_UIM, Y_PUM)
    par, prev, nodes = st, (0, 0, 0), []
    for name, y in zip(names, ys):
        p = (0, y, zc)
        node = empty(name, P(p[0] - prev[0], p[1] - prev[1], p[2] - prev[2]), par)
        nodes.append(Kit(node, M, p))
        par, prev = node, p
    top, uim, pum, test = nodes

    for e in (-1, 1):
        top['wire'].rod((e * 0.25, Y_TIP, zc), (e * 0.200, Y_TOP + 0.045, zc), 0.0009, 8)
        for z in (-0.02, 0.02):
            uim['wire'].rod((e * 0.150, Y_TOP + 0.006, zc + z), (e * 0.1762, Y_UIM + 0.03, zc + z), 0.0008, 8)
    metal_mass(top, Y_TOP, zc, 'top')
    metal_mass(uim, Y_UIM, zc, 'uim')

    if not reaction:
        optic(pum['fused_silica'], Y_PUM, zc - 0.1, zc + 0.1)
        ears(pum['fused_silica'], Y_PUM, zc, False)
        wire_loop(pum['wire'], Y_PUM, zc, Y_UIM - 0.042)
        for e in (-1, 1):
            pum['steel'].box(e * 0.1722, Y_PUM + 0.03, zc, 0.012, 0.012, 0.05)
        # The flags the reaction chain's coils push on, bonded to the back face.
        for a in range(4):
            x, y = 0.078 * (1 if a in (0, 3) else -1), 0.078 * (1 if a < 2 else -1)
            pum['steel-dark'].disc((x, Y_PUM + y, zc - 0.1035), 'z', 0.010, 0.0035, 16)
        optic(test['fused_silica'], Y_TEST, zc - 0.1, zc + 0.1)
        # The coated face, a film a hair proud of the glass.
        face = lambda z, i: flatted(Y_TEST, z, i)
        test['mirror_coating'].loft([face(zc + 0.1002, 0.0045), face(zc + 0.1006, 0.0045)])
        ears(test['fused_silica'], Y_TEST, zc, True)
        for e in (-1, 1):
            for z in (-0.015, 0.015):
                fibre(test['fused_silica'], e * 0.1712, zc + z, Y_TEST + 0.004, Y_PUM - 0.004)
    else:
        # The penultimate reaction mass is metal, with four coils and a clear bore.
        d = 0.065
        ring = [(0.045, -d), (0.155, -d), (TM_R - 0.003, -d + 0.012), (TM_R - 0.003, d - 0.012), (0.155, d), (0.045, d)]
        pum['steel-dull'].lathe(ring, (0, Y_PUM, zc), 'z', 72, closed=True)
        for t in (-0.028, 0.028):
            pum['steel-dark'].lathe([(TM_R - 0.004, t - 0.003), (TM_R - 0.0015, t - 0.003), (TM_R - 0.0015, t + 0.003), (TM_R - 0.004, t + 0.003)], (0, Y_PUM, zc), 'z', 72, closed=True)
        for a in range(4):
            x, y = 0.078 * (1 if a in (0, 3) else -1), 0.078 * (1 if a < 2 else -1)
            for z, h in ((zc + d, 0.0015), (zc - d - 0.006, 0.006)):
                pum['copper'].lathe([(0.012, 0), (0.026, 0), (0.026, h), (0.012, h)], (x, Y_PUM + y, z), 'z', 24, closed=True)
                pum['steel-dark'].lathe([(0.0262, 0), (0.031, 0), (0.031, h), (0.0262, h)], (x, Y_PUM + y, z), 'z', 24, closed=True)
        pum['steel-dark'].bolts((0, Y_PUM, zc + d), 'z', 0.142, 0.0045, 0.002, 16, n=10)
        pum['steel-dark'].bolts((0, Y_PUM, zc - d), 'z', 0.142, 0.0045, -0.005, 16, n=10)
        wire_loop(pum['wire'], Y_PUM, zc, Y_UIM - 0.042)
        # The reaction mass: silica 13 cm thick, gold electrodes on the face by the mirror.
        optic(test['fused_silica'], Y_TEST, zc - 0.065, zc + 0.065)
        g, z = test['gold_esd'], zc + 0.0652
        trace = lambda r0, r1, n=96: g.lathe([(r0, 0), (r1, 0), (r1, 0.0006), (r0, 0.0006)], (0, Y_TEST, z), 'z', n, closed=True)
        for r in (0.034, 0.042, 0.148, 0.156):
            trace(r, r + 0.0034)
        for i in range(8):
            a = TAU * (i + 0.5) / 8
            for s in (-0.0035, 0.0035):
                p, q = on_axis('z', (0, Y_TEST, z), 0.046, 0.0003, a), on_axis('z', (0, Y_TEST, z), 0.1475, 0.0003, a)
                o = (-math.sin(a) * s, math.cos(a) * s)
                g.member((p[0] + o[0], p[1] + o[1], p[2]), (q[0] + o[0], q[1] + o[1], q[2]), 0.0026, 0.0006, up=(0, 0, 1))
        wire_loop(test['wire'], Y_TEST, zc, Y_PUM, dz=0.015)
    for n in nodes:
        n.done()


def octagon(cx, cy, hw, hh, cut):
    return [(cx - hw, cy - hh + cut), (cx - hw, cy + hh - cut), (cx - hw + cut, cy + hh), (cx + hw - cut, cy + hh),
            (cx + hw, cy + hh - cut), (cx + hw, cy - hh + cut), (cx + hw - cut, cy - hh), (cx - hw + cut, cy - hh)]


def quad_cage(k):
    """The structure: an aluminium lower cage with an octagonal window round each silica
    mass, widening to carry the metal masses and the blades, bolted to the table above."""
    a, ch = k['alu'], 0.003
    zf, zm, zb = 0.158, RC + 0.0675, -0.292
    xl, xu = 0.226, 0.318
    y0, y1, y2, y3 = 1.468, 1.932, 2.072, 2.506
    w, d = 0.032, 0.024
    bar = lambda p, q, ww=w, dd=d, up=(0, 0, 1): a.member(p, q, ww, dd, ch, up)
    for z in (zf, zb):
        for lo, hi in ((y0, y1), (y2, y3)):
            o = octagon(0, (lo + hi) / 2, xl, (hi - lo) / 2, 0.105)
            for p, q in zip(o, o[1:] + o[:1]):
                # Overlap the mitres so the corners close.
                t = Vector((q[0] - p[0], q[1] - p[1])).normalized() * 0.006
                bar((p[0] - t.x, p[1] - t.y, z), (q[0] + t.x, q[1] + t.y, z))
            # The square corners behind the 45° pieces carry the uprights through.
            for s in (-1, 1):
                bar((s * xl, lo + 0.05 if lo == y0 else lo - 0.01, z), (s * xl, hi + 0.01, z))
        for s in (-1, 1):
            bar((s * xl, y1 - 0.02, z), (s * xl, y2 + 0.02, z))
            bar((s * 0.07, y1, z), (s * 0.07, y2, z), 0.02)
            # The shoulder out to the upper structure, and its posts.
            bar((s * xl, y3 - 0.03, z), (s * xl, y3 + 0.012, z))
            bar((s * xl, y3, z), (s * xu, y3 + 0.094, z))
            bar((s * xu, y3 + 0.082, z), (s * xu, Y_TABLE - 0.02, z), 0.036)
            bar((s * xu, 3.10, z), (s * 0.06, 3.33, z), 0.026)
        bar((-xu, 3.09, z), (xu, 3.09, z), 0.028)
        bar((-xu, 3.345, z), (xu, 3.345, z), 0.040, 0.030)
        bar((-xu, 3.60, z), (xu, 3.60, z), 0.028)
        for s in (-1, 1):
            bar((s * xu, 3.36, z), (s * 0.05, 3.60, z), 0.022)
    # The middle uprights: the cage is two halves, one per chain, bolted face to face.
    for s in (-1, 1):
        a.member((s * xl, y0 + 0.08, zm), (s * xl, y3, zm), 0.030, 0.034, ch, (0, 0, 1))
        for y in (y0 + 0.10, y1, y2, y3 - 0.012):
            a.member((s * xl, y, zb), (s * xl, y, zf), 0.022, 0.026, ch)
        for y in (2.62, 3.09, 3.345, 3.60):
            a.member((s * xu, y, zb), (s * xu, y, zf), 0.024, 0.028, ch)
        # Side bracing.
        for (za, ya), (zc, yc) in (((zf, y1), (zm, y0 + 0.10)), ((zm, y1), (zb, y0 + 0.10)), ((zf, y2), (zm, y3)), ((zm, y3), (zb, y2)),
                                   ((zf, 2.62), (zb, 3.09)), ((zb, 3.09), (zf, 3.345)), ((zf, 3.345), (zb, 3.60))):
            a.member((s * xl if ya < 2.6 else s * xu, ya, za), (s * xl if ya < 2.6 else s * xu, yc, zc), 0.012, 0.022, 0.002)
        for z in (zf, zb):
            a.member((s * 0.12, y0, zb), (s * 0.12, y0, zf), 0.024, 0.020, ch)
        # Splice plates and their screws where the halves and the upper structure join.
        for z in (zf + 0.0135, zb - 0.0135):
            o = 0.003 if z > 0 else -0.003
            for y in (y1 + 0.07, y3 - 0.004):
                k['steel'].box(s * xl, y, z, 0.046, 0.085, 0.005)
                for dx in (-0.012, 0.012):
                    for dy in (-0.030, -0.010, 0.010, 0.030):
                        k['steel-dark'].rod((s * xl + dx, y + dy, z + o * 0.8), (s * xl + dx, y + dy, z + o * 2.0), 0.0045, 10)
    # The mounting ring, dogged to the table.
    for z in (zf, zb):
        a.box(0, Y_TABLE - 0.011, z, 0.76, 0.022, 0.075)
    for s in (-1, 1):
        a.box(s * 0.345, Y_TABLE - 0.0112, (zf + zb) / 2, 0.07, 0.0216, zf - zb)
        for z in (zf + 0.055, zb - 0.055, zf - 0.13, zb + 0.13):
            k['steel'].box(s * 0.385, Y_TABLE - 0.030, z, 0.05, 0.016, 0.028)
            k['steel-dark'].rod((s * 0.398, Y_TABLE - 0.050, z), (s * 0.398, Y_TABLE - 0.038, z), 0.009, 12)
    # Tapped holes down the uprights, both faces.
    for s in (-1, 1):
        for z, o in ((zf + d / 2, 0.0005), (zb - d / 2, -0.0005)):
            for i in range(9):
                y = y0 + 0.13 + i * 0.105
                if abs(y - (y1 + 0.07)) > 0.055:
                    k['hole'].rod((s * xl, y, z - o), (s * xl, y, z + o), 0.0045, 10)
            for i in range(10):
                k['hole'].rod((s * xu, 2.68 + i * 0.1, z - o), (s * xu, 2.68 + i * 0.1, z + o), 0.005, 10)

    # THE TOP BLADES, a pair a chain, clamped to cross-beams at opposite ends.
    for zc in (0.0, RC):
        for e in (-1, 1):
            q = [(-e * 0.262, e * 0.004), (-e * 0.262, e * 0.058), (e * 0.250, e * 0.016), (e * 0.250, -e * 0.003)]
            k['blade'].ext([(x, Y_TIP + 0.004, zc + z) for x, z in q], (0, 0.0045, 0))
            k['steel'].box(-e * 0.275, Y_TIP + 0.018, zc + e * 0.031, 0.056, 0.018, 0.060)
            k['steel'].box(-e * 0.275, Y_TIP - 0.010, zc + e * 0.031, 0.056, 0.026, 0.060)
            for dx in (-0.014, 0.014):
                for dz in (0.012, 0.031, 0.050):
                    k['steel-dark'].rod((-e * 0.275 + dx, Y_TIP + 0.027, zc + e * dz), (-e * 0.275 + dx, Y_TIP + 0.034, zc + e * dz), 0.0048, 10)
            k['steel-dark'].box(e * 0.250, Y_TIP + 0.002, zc, 0.022, 0.018, 0.020)
            a.member((-e * 0.300, Y_TIP - 0.034, zb), (-e * 0.300, Y_TIP - 0.034, zf), 0.040, 0.024, ch)

    # The tablecloth: a frame round the top masses carrying their sensors.
    yt = Y_TOP
    for z, o in ((zf - 0.012, -1), (zb + 0.012, 1)):
        a.box(0, yt, z, 0.636, 0.060, 0.010)
        for x in (-0.110, 0.0, 0.110):
            bosem(k, (x, yt, (0.066 if o < 0 else RC - 0.066)), (0, 0, o))
    for s in (-1, 1):
        for zc in (0.0, RC):
            bosem(k, (s * 0.250, yt, zc), (-s, 0, 0))
        a.member((s * xu, yt, zb), (s * xu, yt, zf), 0.010, 0.060, 0.002)

    # EARTHQUAKE STOPS: screws from the cage to within a few millimetres of each mass.
    def stop(tip, dirn, length):
        t, u = Vector(tip), Vector(dirn).normalized()
        k['peek'].rod(t, t + u * 0.007, 0.0045, 12)
        k['steel'].rod(t + u * 0.007, t + u * length, 0.0032, 10)
        k['steel-dark'].rod(t + u * (length - 0.016), t + u * (length - 0.010), 0.0068, 6)

    for yc in (Y_TEST, Y_PUM):
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * 0.105, yc + sy * 0.112
                bx, by = sx * 0.168, yc + sy * 0.176
                a.member((bx + sx * 0.008, by + sy * 0.008, zf), (x - sx * 0.006, y - sy * 0.006, zf), 0.020, 0.010, 0.002, (0, 0, 1))
                stop((x, y, 0.1035), (0, 0, 1), 0.085)
                a.member((bx + sx * 0.008, by + sy * 0.008, zb), (x - sx * 0.006, y - sy * 0.006, zb), 0.020, 0.010, 0.002, (0, 0, 1))
                stop((x, y, RC - 0.0685), (0, 0, -1), 0.080)
        for z in (-0.055, 0.055, RC):
            a.member((-0.12, yc - 0.226, z), (0.12, yc - 0.226, z), 0.020, 0.012, 0.002) if yc == Y_TEST else None
            for ang in (-0.62, 0.62):
                p = (0.1735 * math.sin(ang), yc - 0.1735 * math.cos(ang), z)
                stop(p, (math.sin(ang) * 0.25, -1, 0), 0.100)
    # Signal ribbons down the back upright, tied off with clamps.
    for s, xoff in ((-1, 0.0), (1, 0.012)):
        path = [(s * 0.30, Y_TABLE - 0.02, zb + 0.05), (s * 0.292, 3.45, zb + 0.030), (s * 0.292, 3.02, zb + 0.026), (s * 0.27, yt + 0.02, zb + 0.030), (s * 0.12, yt + 0.012, zb + 0.006)]
        k['kapton'].sweep(smooth_path(path), 0.0028, 6)
        path = [(s * 0.296, Y_TABLE - 0.02, zf - 0.05), (s * 0.290, 3.40, zf - 0.034), (s * 0.288, 3.05, zf - 0.030), (s * 0.24, yt + 0.022, zf - 0.030), (s * 0.115, yt + 0.010, zf - 0.030)]
        k['kapton'].sweep(smooth_path(path), 0.0028, 6)
        for y in (3.42, 3.2):
            k['peek'].box(s * 0.297, y, zb + 0.030, 0.016, 0.012, 0.014)
            k['peek'].box(s * 0.297, y, zf - 0.033, 0.016, 0.012, 0.014)


def smooth_path(pts, per=6):
    """Catmull-Rom through the points."""
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for j in range(per):
            t = j / per
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out + [tuple(p[-2])]


def quad(M):
    st = empty('stage_quad', (0, 0, 0))
    k = Kit(st, M)
    quad_cage(k)
    k.done()
    quad_chain(M, st, 0.0, ('mass_top', 'mass_uim', 'mass_pum', 'mass_test'), False)
    quad_chain(M, st, RC, ('mass_rtop', 'mass_ruim', 'mass_rpum', 'mass_rtest'), True)


# THE BSC CHAMBER
BSC_R, BSC_WALL = 1.325, 0.030            # bore radius; the wall is 13 mm, drawn 30 to read
BSC_BASE, BSC_LID, BSC_TOP = 0.45, 2.95, 5.5
NOZ_R = 0.76


def bsc_panel(k, shell, facing, cut):
    """One quarter of the barrel, facing 0 = +z, 1 = +x, 2 = -z, 3 = -x, with its nozzle's
    hole: a fan of quads from the hole's rim to the panel's edge, so the steel shades true.
    `cut` keeps only the half away from the removed quarter."""
    y0, y1 = BSC_BASE, BSC_LID
    base = facing * math.pi / 2
    half = math.pi / 4
    corner = math.atan2(y1 - HALL_BEAM, BSC_R * half)
    ang = sorted({round(TAU * i / 64, 9) for i in range(65)} | {round(a, 9) for a in (corner, math.pi - corner, math.pi + corner, TAU - corner)})
    if cut:
        # The lost half lies towards +x for the +z panel and towards +z for the +x one.
        keep = (lambda c: c < 1e-6) if facing == 0 else (lambda c: c > -1e-6)
        ang = [a for a in ang if keep(math.cos(a))]
        if facing == 1:
            ang = sorted(((a + math.pi) % TAU - math.pi for a in ang[:-1] if True))
            ang = sorted(set(round(a, 9) for a in ang))
    surf = {}
    for side, r, rn in (('out', BSC_R + BSC_WALL, NOZ_R + 0.012), ('in', BSC_R, NOZ_R)):
        rows = []
        for j in range(5):
            row = []
            for a in ang:
                c, s = math.cos(a), math.sin(a)
                th0, h0 = math.asin(rn * c / r), rn * s
                q = min(half / max(1e-9, abs(c)) * BSC_R, (y1 - HALL_BEAM) / max(1e-9, abs(s)))
                th1, h1 = q * c / BSC_R, q * s
                t = (j / 4) ** 0.85
                th, h = base + lerp(th0, th1, t), HALL_BEAM + lerp(h0, h1, t)
                row.append((r * math.sin(th), h, r * math.cos(th)))
            rows.append(row)
        surf[side] = rows
    for a, b in zip(surf['out'], surf['out'][1:]):
        k.sheet(shell).strip(a, b)
    for a, b in zip(surf['in'], surf['in'][1:]):
        k.sheet('steel-bare').strip(b, a)
    if cut:
        for i in (0, -1):
            k['section'].strip([r[i] for r in surf['out']], [r[i] for r in surf['in']])
    return ang, surf


def bsc_nozzle(k, facing, ang, surf, reach, cut):
    """The stub from the barrel's opening out to `reach`, welded on the real saddle curve."""
    base = facing * math.pi / 2
    sn, cs = math.sin(base), math.cos(base)
    T = lambda u, y, v: (u * cs + v * sn, y, -u * sn + v * cs)     # u across, v outward
    ro, ri = NOZ_R + 0.012, NOZ_R
    end_o = [T(ro * math.cos(a), HALL_BEAM + ro * math.sin(a), reach) for a in ang]
    end_i = [T(ri * math.cos(a), HALL_BEAM + ri * math.sin(a), reach) for a in ang]
    k.sheet('steel-bare').strip(end_o, surf['out'][0])
    k.sheet('steel-bare').strip(surf['in'][0], end_i)
    if cut:
        for i in (0, -1):
            k['section'].strip([surf['out'][0][i], end_o[i]], [surf['in'][0][i], end_i[i]])
    return T


def flange(k, c, axis, r0, r1, t0, t1, bolts, mat='steel-bare', n=64, a0=0.0, a1=TAU, keep=None, bolt=0.018):
    """A ring flange with its bolt circle, both sides."""
    k[mat].lathe([(r0, t0), (r1, t0), (r1, t1), (r0, t1)], c, axis, n, a0, a1, True, k['section'])
    if bolts:
        lo = on_axis(axis, c, 0, t0, 0)
        hi = on_axis(axis, c, 0, t1, 0)
        rb = r1 - bolt * 2.1
        k['bolt'].bolts(hi, axis, rb, bolt, bolt * 1.1, bolts, keep)
        k['bolt'].bolts(lo, axis, rb, bolt, -bolt * 1.1, bolts, keep)


def cf_port(k, p, d, r, length=0.16, blank=True):
    """A small flanged port: tube, flange pair, bolts."""
    p, d = Vector(p), Vector(d).normalized()
    s = k['steel-bare']
    s.rod(p - d * 0.06, p + d * length, r * 0.72, 20)
    s.rod(p + d * (length - 0.035), p + d * (length - 0.0135), r, 24)
    s.rod(p + d * (length - 0.0115), p + d * (length + 0.010), r, 24)
    u = d.orthogonal().normalized()
    v = d.cross(u)
    for i in range(12):
        a = TAU * i / 12
        q = p + (u * math.cos(a) + v * math.sin(a)) * (r * 0.86)
        k['bolt'].rod(q + d * (length + 0.010), q + d * (length + 0.018), r * 0.075, 6)
    if not blank:
        k['glass'].rod(p + d * (length + 0.010), p + d * (length + 0.013), r * 0.55, 20)


def bsc_body(M, name, cut):
    st = empty(f'stage_{name}', (0, 0, 0))
    k = Kit(st, M)
    a0, a1 = (math.pi / 2, TAU) if cut else (0.0, TAU)
    seg = 54 if cut else 72
    # An angle about +y survives the cut unless it looks into the front quarter.
    keep_y = (lambda a: not (0.0 < a % TAU < math.pi / 2)) if cut else None
    sec = k['section']
    R, W = BSC_R, BSC_WALL
    turn = lambda b, prof, closed=True: k[b].lathe(prof, (0, 0, 0), 'y', seg, a0, a1, closed, sec)

    # The bottom head and its skirt on the floor plates.
    head = [(R, BSC_BASE), (R * 0.93, 0.33), (R * 0.7, 0.24), (R * 0.35, 0.20), (0, 0.19)]
    out = [(0, 0.16), (R * 0.35, 0.17), (R * 0.72, 0.21), (R * 0.965, 0.31), (R + W, BSC_BASE)]
    k['steel-bare'].lathe(head, (0, 0, 0), 'y', seg, a0, a1)
    k['steel-baked'].lathe(out, (0, 0, 0), 'y', seg, a0, a1)
    if cut:
        for a in (a0, a1):
            sec.add([on_axis('y', (0, 0, 0), r, t, a) for r, t in head + out], [tuple(range(len(head) + len(out)))])
    turn('steel-dark', [(1.02, 0.02), (1.06, 0.02), (1.06, 0.30), (1.02, 0.30)])

    reach = {0: 1.86, 2: 1.86, 1: 1.74, 3: 1.74}
    for f in range(4):
        half = cut and f in (0, 1)
        ang, surf = bsc_panel(k, 'steel-baked', f, half)
        T = bsc_nozzle(k, f, ang, surf, reach[f], half)
        lo, hi = (0.0, TAU) if not half else ((math.pi / 2, math.pi * 1.5) if f == 0 else (math.pi / 2, math.pi * 1.5))
        nozzle_fittings(k, f, reach[f], half)

    # The spool that takes the support tubes, and the domed lid.
    keep = keep_y
    z = (0, 0, 0)
    flange(k, z, 'y', R, R + 0.13, BSC_LID - 0.035, BSC_LID + 0.002, 72, n=seg, a0=a0, a1=a1, keep=keep)
    flange(k, z, 'y', R, R + 0.13, BSC_LID + 0.004, BSC_LID + 0.041, 0, n=seg, a0=a0, a1=a1)
    turn('steel-bare', [(R, BSC_LID + 0.0415), (R + W, BSC_LID + 0.0415), (R + W, 4.46), (R, 4.46)])
    flange(k, z, 'y', R, R + 0.13, 4.462, 4.499, 72, n=seg, a0=a0, a1=a1, keep=keep)
    flange(k, z, 'y', R, R + 0.13, 4.501, 4.538, 0, n=seg, a0=a0, a1=a1)
    lid = lambda r, h, y: [(r * math.cos(t) ** 0.72, y + h * math.sin(t)) for t in [math.pi / 2 * i / 12 for i in range(12)]] + [(0, y + h)]
    outer, inner = lid(R + W, 0.80, 4.539), lid(R, 0.77, 4.539)
    k['steel-bare'].lathe(outer, z, 'y', seg, a0, a1)
    k['steel-bare'].lathe(inner[::-1], z, 'y', seg, a0, a1)
    if cut:
        for a in (a0, a1):
            sec.add([on_axis('y', z, r, t, a) for r, t in outer + inner[::-1]], [tuple(range(len(outer) + len(inner)))])
    for y in (0.80, 3.78, 4.20):
        # Stiffening hoops, clear of the nozzles.
        if y > 1:
            turn('steel-bare', [(R + W - 0.002, y - 0.012), (R + W + 0.05, y - 0.012), (R + W + 0.05, y + 0.012), (R + W - 0.002, y + 0.012)])
    # Lifting lugs and the top port.
    cf_port(k, (0, 5.33, 0), (0, 1, 0), 0.20, 0.14) if not cut else cf_port(k, (-0.42, 5.27, -0.42), (0, 1, 0), 0.17, 0.16)
    for a in (0.785, 2.356, 3.927, 5.498):
        if cut and a < 1.5:
            continue
        x, y, w = on_axis('y', z, 1.05, 5.08, a)
        k['steel-bare'].box(x, y, w, 0.03, 0.22, 0.14, yaw=a)
    # Instrument ports round the spool and between the nozzles.
    for a, y, r, blank in ((0.42, 3.95, 0.13, True), (1.15, 3.95, 0.10, False), (2.0, 3.95, 0.13, True), (2.75, 3.95, 0.10, True), (3.55, 3.95, 0.13, False),
                           (4.3, 3.95, 0.10, True), (5.05, 3.95, 0.13, True), (5.8, 3.95, 0.10, True),
                           (0.785, 2.62, 0.10, True), (2.356, 2.62, 0.10, True), (3.927, 2.62, 0.10, False), (5.498, 2.62, 0.10, True),
                           (2.356, 0.86, 0.12, True), (3.927, 0.86, 0.12, True), (5.498, 0.86, 0.12, True), (0.785, 0.86, 0.12, True)):
        if cut and a < 1.6:
            continue
        cf_port(k, on_axis('y', z, R + W - 0.01, y, a), (math.sin(a), 0, math.cos(a)), r, 0.15, blank)

    bsc_support(k, cut)
    if cut:
        bsc_platform(k)
    k.done()


def nozzle_fittings(k, f, reach, half):
    """What bolts to each nozzle: bellows and an adapter to the beam tube on ±z, a dished
    access door with viewports on ±x."""
    sgn = 1 if f in (0, 1) else -1
    axis = 'z' if f in (0, 2) else 'x'
    c = (0, HALL_BEAM, 0)
    # The angle about z runs from +x to +y, about x from +z to +y: the cut takes x > 0
    # from the +z nozzle and z > 0 from the +x one, so both keep the same half turn.
    a0, a1 = (math.pi / 2, math.pi * 1.5) if half else (0.0, TAU)
    seg = 32 if half else 64
    keep = (lambda a: math.cos(a) < 0.0) if half else None
    s = k['steel-bare']
    t = lambda v: sgn * v
    ro = NOZ_R + 0.012
    ring = lambda r0, r1, p, q, mat='steel-bare': k[mat].lathe([(r0, t(p)), (r1, t(p)), (r1, t(q)), (r0, t(q))], c, axis, seg, a0, a1, True, k['section'])
    flg = lambda r0, r1, p, q, n: flange(k, c, axis, r0, r1, t(p), t(q), 0, n=seg, a0=a0, a1=a1)
    def studs(p, h, rad, n, r=0.015):
        k['bolt'].bolts(on_axis(axis, c, 0, t(p), 0), axis, rad, r, t(h), n, keep)
    flg(NOZ_R, ro + 0.10, reach - 0.032, reach, 0)
    studs(reach - 0.032, -0.018, ro + 0.064, 44)
    if axis == 'z':
        # Bellows, then the step down to the tube's bore.
        flg(NOZ_R, ro + 0.10, reach + 0.002, reach + 0.034, 0)
        studs(reach + 0.034, 0.018, ro + 0.064, 44)
        prof, back = [], []
        n = 7
        for i in range(n * 2 + 1):
            v = reach + 0.036 + 0.30 * i / (n * 2)
            bump = 0.045 if i % 2 else 0.0
            prof.append((NOZ_R - 0.02 + bump, t(v)))
            back.append((NOZ_R - 0.032 + bump, t(v)))
        s.lathe(prof + back[::-1], c, axis, seg, a0, a1, True, k['section'])
        e = reach + 0.336
        flg(0.66, ro + 0.06, e, e + 0.03, 0)
        s.lathe([(0.72, t(e + 0.03)), (0.732, t(e + 0.03)), (0.632, t(e + 0.20)), (0.632, t(2.56)), (0.62, t(2.56)), (0.62, t(e + 0.20))], c, axis, seg, a0, a1, True, k['section'])
        flg(0.62, 0.735, 2.56, 2.60, 0)
        studs(2.56, -0.018, 0.70, 40)
        return
    # The access door: a shallow dish, a ring of bolts, viewports and a lifting davit.
    flg(0.70, ro + 0.10, reach + 0.002, reach + 0.036, 0)
    studs(reach + 0.036, 0.020, ro + 0.064, 44)
    dish = [(0.74 * math.cos(q) ** 0.8, reach + 0.03 + 0.17 * math.sin(q)) for q in [math.pi / 2 * i / 8 for i in range(8)]] + [(0, reach + 0.20)]
    inner = [(r * 0.985, v - 0.014) for r, v in dish]
    s.lathe([(r, t(v)) for r, v in dish], c, axis, seg, a0, a1)
    s.lathe([(r, t(v)) for r, v in inner[::-1]], c, axis, seg, a0, a1)
    if half:
        for a in (a0, a1):
            k['section'].add([on_axis(axis, c, r, t(v), a) for r, v in dish + inner[::-1]], [tuple(range(18))])
    for (y, z, r) in ((0.0, 0.0, 0.17), (0.34, 0.30, 0.085), (0.34, -0.30, 0.085), (-0.34, 0.30, 0.085), (-0.34, -0.30, 0.085)):
        if half and z > -0.1:
            continue
        depth = reach + 0.03 + 0.17 * (1 - (math.hypot(y, z) / 0.74) ** 2) ** 0.6
        cf_port(k, (t(depth - 0.02), HALL_BEAM + y, z), (sgn, 0, 0), r, 0.10, False)


PIER = (1.92, 1.42)


def bsc_support(k, cut):
    """Four blue piers, the crossbeams on them and the two tubes that carry the isolation
    platform through the spool on bellows."""
    px, pz = PIER
    blue = k['paint-blue']
    ytube, ztube = 3.42, 0.72
    for sx in (-1, 1):
        for sz in (-1, 1):
            if cut and sx > 0 and sz > 0:
                continue
            x, z = sx * px, sz * pz
            k['grout'].blk(0.92, 0.05, 0.92, x, 0.0, z)
            blue.lathe([(0, 0.05), (0.33, 0.05), (0.33, 0.09), (0.215, 0.10), (0.215, 2.72), (0.30, 2.74), (0.30, 2.79), (0, 2.79)], (x, 0, z), 'y', 32)
            k['bolt'].bolts((x, 0.09, z), 'y', 0.285, 0.02, 0.035, 8)
            # Gussets at the foot, dark hand-holes, the actuator housing on top.
            for i in range(8):
                a = TAU * i / 8
                p = on_axis('y', (x, 0, z), 0.262, 0.17, a)
                blue.box(p[0], p[1], p[2], 0.016, 0.16, 0.10, yaw=a)
            for a in (0.0, math.pi / 2, math.pi, -math.pi / 2):
                p, q = on_axis('y', (x, 0, z), 0.20, 0.36, a), on_axis('y', (x, 0, z), 0.217, 0.36, a)
                k['hole'].rod(p, q, 0.05, 16)
            k['steel'].blk(0.42, 0.10, 0.42, x, 2.79, z)
            blue.blk(0.36, 0.20, 0.36, x, 2.89, z)
            k['steel'].blk(0.13, 0.34, 0.26, x + sx * 0.28, 2.80, z)
            k['steel-dark'].rod((x + sx * 0.28, 3.14, z), (x + sx * 0.28, 3.26, z), 0.045, 14)
        # The crossbeam along z; the cutaway stops the near one at the section plane.
        z1 = pz + 0.30
        z1 = -0.30 if cut and sx > 0 else z1
        z0 = -pz - 0.30
        length = z1 - z0
        x = sx * px
        for y, h, w in ((3.09, 0.035, 0.34), (3.535, 0.035, 0.34)):
            blue.blk(w, h, length, x, y, (z0 + z1) / 2)
        for w in (-0.12, 0.12):
            blue.blk(0.022, 0.42, length, x + w, 3.12, (z0 + z1) / 2)
        if cut and sx > 0:
            for bx, by, bw, bh in ((0.0, 3.09, 0.34, 0.035), (0.0, 3.535, 0.34, 0.035), (-0.12, 3.12, 0.022, 0.42), (0.12, 3.12, 0.022, 0.42)):
                k['section'].blk(bw, bh, 0.004, x + bx, by, z1 + 0.002)
        n = 7 if length > 2 else 3
        for i in range(n):
            z = lerp(z0 + 0.05, z1 - 0.05, i / (n - 1))
            for w in (-1, 1):
                blue.blk(0.036, 0.41, 0.016, x + w * 0.151, 3.125, z)
    for sz in (-1, 1):
        # The tubes run through, whole: the platform still stands on both in the cutaway.
        x1 = px + 0.16
        s = k['steel-bare']
        x_cut = 1.02 if cut and sz > 0 else x1
        s.lathe([(0.125, -x1), (0.15, -x1), (0.15, x_cut), (0.125, x_cut)], (0, ytube, sz * ztube), 'x', 32, closed=True)
        if cut and sz > 0:
            k['section'].lathe([(0.125, x_cut), (0.15, x_cut), (0.15, x_cut + 0.004), (0.125, x_cut + 0.004)], (0, ytube, sz * ztube), 'x', 32, closed=True)
        for sx in (-1, 1):
            if cut and sz > 0 and sx > 0:
                continue
            c = (0, ytube, sz * ztube)
            xw = math.sqrt((BSC_R + BSC_WALL) ** 2 - ztube ** 2)
            t = lambda v: sx * v
            s.lathe([(0.225, t(xw - 0.22)), (0.24, t(xw - 0.22)), (0.24, t(xw + 0.12)), (0.225, t(xw + 0.12))], c, 'x', 32, closed=True)
            s.lathe([(0.225, t(xw + 0.12)), (0.29, t(xw + 0.12)), (0.29, t(xw + 0.15)), (0.225, t(xw + 0.15))], c, 'x', 32, closed=True)
            prof = [(0.185 + (0.04 if i % 2 else 0.0), t(xw + 0.15 + 0.25 * i / 14)) for i in range(15)]
            s.lathe(prof + [(r - 0.008, v) for r, v in prof[::-1]], c, 'x', 32, closed=True)
            s.lathe([(0.15, t(xw + 0.40)), (0.27, t(xw + 0.40)), (0.27, t(xw + 0.43)), (0.15, t(xw + 0.43))], c, 'x', 32, closed=True)
            k['bolt'].bolts(on_axis('x', c, 0, t(xw + 0.43), 0), 'x', 0.24, 0.012, t(0.014), 16)
            blue.blk(0.30, 0.10, 0.44, sx * px, 3.57 - 0.45, sz * ztube)


def bsc_platform(k):
    """The active platform inside: a frame on the support tubes, a stage hung in it, and
    the optics table face down with its hole pattern."""
    y0 = Y_TABLE
    t = k['alu']
    n = 8
    ring = lambda r, y: [(r * math.sin(TAU * (i + 0.5) / n), y, r * math.cos(TAU * (i + 0.5) / n)) for i in range(n)]
    t.loft([ring(0.945, y0), ring(0.95, y0 + 0.005), ring(0.95, y0 + 0.075), ring(0.945, y0 + 0.08)])
    # The hole grid, clear of the suspension's flange.
    for i in range(-11, 12):
        for j in range(-11, 12):
            x, z = i * 0.0762, j * 0.0762
            if math.hypot(x, z) > 0.84 or (abs(x) < 0.40 and -0.36 < z < 0.22):
                continue
            k['hole'].rod((x, y0 - 0.0008, z), (x, y0 + 0.001, z), 0.0075, 8)
    # Ribs and pods over the table: sensors, actuators, the hexagonal middle stage.
    for i in range(6):
        a = TAU * i / 6
        p, q = on_axis('y', (0, y0 + 0.16, 0), 0.10, 0, a), on_axis('y', (0, y0 + 0.16, 0), 0.88, 0, a)
        t.member(p, q, 0.035, 0.16, 0.004)
        c = on_axis('y', (0, y0 + 0.08, 0), 0.58, 0, a + TAU / 12)
        k['steel'].lathe([(0, 0), (0.10, 0), (0.115, 0.02), (0.115, 0.24), (0.10, 0.26), (0, 0.27)], c, 'y', 24)
        k['steel-dark'].lathe([(0.1155, 0.12), (0.119, 0.12), (0.119, 0.14), (0.1155, 0.14)], c, 'y', 24, closed=True)
        d = on_axis('y', (0, y0 + 0.26, 0), 0.80, 0, a + TAU / 12)
        k['steel-dull'].box(d[0], d[1], d[2], 0.20, 0.20, 0.10, yaw=a + TAU / 12)
        k['copper'].box(d[0], d[1] - 0.005, d[2], 0.13, 0.11, 0.118, yaw=a + TAU / 12)
    for r0, r1, y, h in ((0.72, 0.95, y0 + 0.40, 0.06), (0.30, 0.46, y0 + 0.40, 0.06)):
        t.lathe([(r0, y), (r1, y), (r1, y + h), (r0, y + h)], (0, 0, 0), 'y', 6, closed=True)
    for i in range(6):
        a = TAU * i / 6
        t.member(on_axis('y', (0, y0 + 0.43, 0), 0.40, 0, a), on_axis('y', (0, y0 + 0.43, 0), 0.86, 0, a), 0.05, 0.05, 0.004)
        k['blade'].member(on_axis('y', (0, y0 + 0.50, 0), 0.42, 0, a + 0.3), on_axis('y', (0, y0 + 0.50, 0), 0.92, 0, a + 0.12), 0.09, 0.006)
    # Stage 0: the outer frame, on feet that straddle the tubes.
    t.lathe([(1.02, y0 + 0.20), (1.12, y0 + 0.20), (1.12, y0 + 0.62), (1.02, y0 + 0.62)], (0, 0, 0), 'y', 12, closed=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            t.box(sx * 0.83, 3.75, sz * 0.72, 0.13, 0.36, 0.13)
            t.box(sx * 0.83, 3.585, sz * 0.72, 0.17, 0.03, 0.20)


# THE BEAM TUBE
def beamtube(M):
    """20 m of beam tube on its supports, axis at y = 0, the slab 1.07 m below."""
    st = empty('stage_beamtube', (0, 0, 0))
    k = Kit(st, M)
    R, w, n = 0.62, 0.006, 64
    s = k['steel-bare']
    j0, j1 = 18.9, 19.45                                # the expansion joint
    c = (0, 0, 0)
    for a, b in ((0.0, j0), (j1, 20.0)):
        s.lathe([(R + w / 2, a), (R + w, a), (R + w, b), (R + w / 2, b)], c, 'z', n, closed=True)
        # The bore is oxidised by the bake-out; its own material keeps an open end readable.
        k['bore'].lathe([(R, a + 0.001), (R + w / 2, a + 0.001), (R + w / 2, b - 0.001), (R, b - 0.001)], c, 'z', n, closed=True)
    prof = [(R + 0.004 + (0.055 if i % 2 else 0.0), lerp(j0 - 0.01, j1 + 0.01, i / 18)) for i in range(19)]
    s.lathe(prof + [(r - 0.004, z) for r, z in prof[::-1]], c, 'z', n, closed=True)
    for z in (j0 - 0.05, j1 + 0.05):
        s.lathe([(R + 0.004, z - 0.012), (R + 0.09, z - 0.012), (R + 0.09, z + 0.012), (R + 0.004, z + 0.012)], c, 'z', n, closed=True)
    # Shipping rods across the joint.
    for i in range(4):
        a = TAU * (i + 0.5) / 4
        p, q = on_axis('z', c, R + 0.072, j0 - 0.10, a), on_axis('z', c, R + 0.072, j1 + 0.10, a)
        k['bolt'].rod(p, q, 0.011, 10)
        for z in (j0 - 0.085, j1 + 0.085):
            k['bolt'].rod(on_axis('z', c, R + 0.072, z - 0.010, a), on_axis('z', c, R + 0.072, z + 0.010, a), 0.02, 6)
    # Stiffener rings: 4.8 mm plate, 44 mm deep, every 0.76 m.
    z = 0.38
    while z < 18.7:
        s.lathe([(R + 0.005, z - 0.004), (R + 0.050, z - 0.004), (R + 0.050, z + 0.004), (R + 0.005, z + 0.004)], c, 'z', n, closed=True)
        z += 0.76
    # The spiral weld of the strip the tube is rolled from.
    pts = [on_axis('z', c, R + w + 0.0005, 0.02 + i * (j0 - 0.08) / 900, TAU * i / 48) for i in range(901)]
    k['steel-dull'].sweep(pts, 0.004, 4)
    # Baffles: serrated cones that catch stray light, dark with oxide, open to 1.05 m.
    for z in (4.2, 14.6):
        m = 96
        o = [on_axis('z', c, R - 0.001, z, TAU * i / m) for i in range(m + 1)]
        e = [on_axis('z', c, 0.525 + (0.012 if i % 2 else 0.0), z + 0.16, TAU * i / m) for i in range(m + 1)]
        e2 = [(x, y, q - 0.004) for x, y, q in e]
        o2 = [(x, y, q - 0.006) for x, y, q in o]
        k.sheet('baffle').strip(o, e)
        k.sheet('baffle').strip(e, e2)
        k.sheet('baffle').strip(e2, o2)
    # A pump-out port, blanked.
    k['steel-bare'].rod((0.55, 0.0, 9.88), (0.86, 0.0, 9.88), 0.125, 24)
    k['steel-bare'].rod((0.80, 0.0, 9.88), (0.825, 0.0, 9.88), 0.17, 28)
    k['steel-bare'].rod((0.828, 0.0, 9.88), (0.856, 0.0, 9.88), 0.17, 28)
    k['bolt'].bolts((0.856, 0.0, 9.88), 'x', 0.148, 0.009, 0.012, 16)
    # Supports: a fixed frame near one end, a guided one near the other.
    for z in (2.28, 16.72):
        k['steel-dark'].lathe([(R + 0.052, -0.05), (R + 0.075, -0.05), (R + 0.075, 0.05), (R + 0.052, 0.05)], (0, 0, z), 'z', n, closed=True)
        for e in (-1, 1):
            g = k['paint-grey']
            g.member((e * 0.76, -1.07, z), (e * 0.76, 0.12, z), 0.10, 0.10, 0.008, (0, 0, 1))
            g.member((e * 0.76, 0.06, z), (e * 0.66, 0.06, z), 0.09, 0.05)
            g.blk(0.24, 0.02, 0.26, e * 0.76, -1.07, z)
            g.member((e * 0.76, -0.85, z), (e * 0.30, -0.66, z), 0.05, 0.05)
            for x in (-0.09, 0.09):
                for dz in (-0.10, 0.10):
                    k['bolt'].rod((e * 0.76 + x, -1.05, z + dz), (e * 0.76 + x, -1.02, z + dz), 0.012, 6)
        k['paint-grey'].member((-0.76, -0.86, z), (0.76, -0.86, z), 0.08, 0.08, 0.006)
    k.done()


# THE VERTEX OPTICS
def breadboard(k, x0, x1, z0, z1, y, mat='anodised', thick=0.20, pitch=0.10):
    """An optical table's slab: dark top with its tapped holes, steel edge."""
    k[mat].blk(x1 - x0, 0.012, z1 - z0, (x0 + x1) / 2, y - 0.012, (z0 + z1) / 2)
    k['steel-dark'].blk(x1 - x0 - 0.004, thick - 0.014, z1 - z0 - 0.004, (x0 + x1) / 2, y - thick, (z0 + z1) / 2)
    k['steel'].blk(x1 - x0, 0.012, z1 - z0, (x0 + x1) / 2, y - thick - 0.012, (z0 + z1) / 2)
    nx, nz = int((x1 - x0) / pitch), int((z1 - z0) / pitch)
    for i in range(nx):
        for j in range(nz):
            x, z = x0 + (i + 0.5) * (x1 - x0) / nx, z0 + (j + 0.5) * (z1 - z0) / nz
            k['hole'].add([(x + 0.005 * math.cos(TAU * q / 6), y + 0.0006, z + 0.005 * math.sin(TAU * q / 6)) for q in range(6)], [(5, 4, 3, 2, 1, 0)])


def mount(k, x, y, z, beam, yaw, r=0.0254, glass='mirror'):
    """A mirror or lens in a kinematic mount on a post, facing `yaw`."""
    d = Vector((math.sin(yaw), 0, math.cos(yaw)))
    k['steel-dark'].blk(0.06, 0.012, 0.09, x, y, z, yaw)
    k['steel'].rod((x, y + 0.012, z), (x, beam - r - 0.012, z), 0.0095, 14)
    c = Vector((x, beam, z))
    k['anodised'].member(c - d * 0.022, c - d * 0.008, r * 2.6, r * 2.6, 0.006)
    k['anodised'].rod(c - d * 0.008, c, r * 1.16, 24)
    k[glass].rod(c - d * 0.004, c + d * 0.0015, r, 28)
    s = Vector((0, 1, 0)).cross(d)
    for a, b in ((1, 1), (-1, -1), (1, -1)):
        p = c - d * 0.022 + s * (a * r) + Vector((0, b * r, 0))
        k['brass'].rod(p, p - d * 0.026, 0.0045, 10)
        k['steel'].rod(p - d * 0.026, p - d * 0.036, 0.0075, 12)


# The beam's path, for the app: the laser's aperture, the periscope's two mirrors, the
# splitter's centre and the photodiode, in stage coordinates.
PSL_Z, PSL_Y, PSL_BEAM = -4.3, 1.02, 1.17
BEAM_POINTS = {
    'laser': (0.0, PSL_BEAM, -4.62), 'periscope_low': (0.0, PSL_BEAM, -3.18), 'periscope_high': (0.0, HALL_BEAM, -3.18),
    'splitter': (0.0, HALL_BEAM, 0.0), 'photodiode': (-3.36, HALL_BEAM, 0.0),
}


def beamsplitter_table(M):
    st = empty('stage_beamsplitter_table', (0, 0, 0))
    k = Kit(st, {**merged(M, blade='steel-dull', wire='steel-dull', steel='alu', trim='alu', peek='alu', copper='brass', kapton='brass',
                          lens='fused_silica', floor='panel-dark'), 'gold_esd': M['brass']})
    laser_table(k)
    detection_bench(k)
    splitter(k)
    # The floor plate they stand on: dark, so that a drawn beam reads against it.
    k['floor'].blk(8.6, 0.04, 8.0, -1.1, -0.04, -2.0)
    k.done()


def laser_table(k):
    y = PSL_Y
    x0, x1, z0, z1 = -0.75, 0.75, -6.0, -2.95
    breadboard(k, x0, x1, z0, z1, y)
    for x in (x0 + 0.22, x1 - 0.22):
        for z in (z0 + 0.35, z1 - 0.35):
            k['anodised'].blk(0.24, y - 0.212 - 0.10, 0.24, x, 0.06, z)
            k['steel'].rod((x, 0.0, z), (x, 0.06, z), 0.10, 20)
            k['steel'].rod((x, y - 0.252, z), (x, y - 0.212, z), 0.085, 20)
    # The laser: seed, amplifier and power stage in black housings, water lines behind.
    k['anodised'].blk(0.34, 0.24, 0.62, 0.0, y + 0.02, -4.95)
    for x in (-0.13, 0.13):
        for z in (-5.18, -4.72):
            k['steel'].rod((x, y, z), (x, y + 0.02, z), 0.018, 12)
    for i in range(12):
        k['steel-dark'].blk(0.30, 0.012, 0.012, 0.0, y + 0.26, -5.21 + i * 0.045)
    k['steel'].rod((0.0, PSL_BEAM, -4.64), (0.0, PSL_BEAM, -4.615), 0.020, 20)
    k['hole'].rod((0.0, PSL_BEAM, -4.6155), (0.0, PSL_BEAM, -4.6145), 0.008, 14)
    k['yellow'].blk(0.005, 0.07, 0.10, 0.1725, y + 0.12, -4.80)
    k['anodised'].blk(0.26, 0.16, 0.44, -0.42, y + 0.02, -5.35)
    k['anodised'].blk(0.24, 0.20, 0.36, 0.45, y + 0.02, -5.40)
    k['steel-dark'].blk(0.18, 0.10, 0.30, 0.47, y + 0.02, -4.75)
    for x in (-0.05, 0.05):
        k['paint-blue'].sweep(smooth_path([(x, y + 0.10, -5.26), (x * 1.6, y + 0.12, -5.42), (x * 3 + 0.1, y + 0.05, -5.62), (0.35 + x, y + 0.03, -5.90), (0.40 + x, y - 0.06, -6.06), (0.42 + x, 0.10, -6.08)]), 0.009, 8)
    k['yellow'].sweep(smooth_path([(-0.42, y + 0.10, -5.13), (-0.40, y + 0.10, -5.02), (-0.24, y + 0.10, -4.92), (-0.17, y + 0.12, -4.92)]), 0.004, 8)
    # The beam's own optics, down the middle, with pick-offs to either side.
    for z, r in ((-4.36, 0.0254), (-3.98, 0.0254)):
        mount(k, 0.0, y, z, PSL_BEAM, 0.0, r, 'lens')
    for x, z, yaw in ((-0.34, -4.36, 2.4), (-0.34, -3.70, 0.7), (0.36, -3.98, -2.4), (0.36, -3.52, -0.8), (-0.52, -4.02, 1.5)):
        mount(k, x, y, z, PSL_BEAM, yaw)
    # The pre-mode cleaner: a short metal bow-tie cavity in its tank.
    k['steel'].blk(0.26, 0.14, 0.46, 0.42, y + 0.02, -4.30)
    k['steel-dark'].blk(0.28, 0.012, 0.48, 0.42, y + 0.16, -4.30)
    for x, z in ((-0.56, -3.40), (0.56, -3.20), (-0.56, -4.75)):
        k['steel-dark'].blk(0.09, 0.09, 0.09, x, y + 0.09, z)
        k['steel'].rod((x, y, z), (x, y + 0.09, z), 0.0095, 12)
    # The periscope that lifts the beam to the interferometer's height.
    z = BEAM_POINTS['periscope_low'][2]
    k['steel-dark'].blk(0.20, 0.016, 0.20, 0.0, y, z + 0.075)
    for x in (-0.062, 0.062):
        k['anodised'].blk(0.026, HALL_BEAM + 0.08 - y, 0.045, x, y + 0.016, z + 0.055)
    for yy, s in ((PSL_BEAM, 1), (HALL_BEAM, -1)):
        d = Vector((0, s, -1)).normalized() if s > 0 else Vector((0, -1, 1)).normalized()
        c = Vector((0.0, yy, z))
        k['mirror'].rod(c - d * 0.010, c, 0.032, 32)
        k['anodised'].rod(c - d * 0.022, c - d * 0.010, 0.040, 32)
        for x in (-1, 1):
            k['steel-dark'].member((x * 0.034, yy, z + (0.010 if s > 0 else -0.010)), (x * 0.054, yy, z + 0.045), 0.012, 0.03)
    # The enclosure: aluminium posts, dark panels behind and on one side, an open front.
    ex0, ex1, ez0, ez1, top = -1.05, 1.05, -6.25, -2.72, 2.42
    fr = k['alu']
    for x in (ex0, ex1):
        for zz in (ez0, (ez0 + ez1) / 2, ez1):
            fr.member((x, 0, zz), (x, top, zz), 0.06, 0.06, 0.005)
        for yy in (0.10, top - 0.03):
            fr.member((x, yy, ez0), (x, yy, ez1), 0.05, 0.05, 0.005)
    for zz in (ez0, (ez0 + ez1) / 2, ez1):
        fr.member((ex0, top - 0.03, zz), (ex1, top - 0.03, zz), 0.05, 0.05, 0.005)
    for yy in (0.10,):
        fr.member((ex0, yy, ez0), (ex1, yy, ez0), 0.05, 0.05, 0.005)
    k['panel-dark'].blk(ex1 - ex0 - 0.06, top - 0.19, 0.012, 0, 0.13, ez0)
    for i in range(2):
        a, b = lerp(ez0, ez1, i / 2) + 0.03, lerp(ez0, ez1, (i + 1) / 2) - 0.03
        k['panel-dark'].blk(0.012, top - 0.19, b - a, ex0, 0.13, (a + b) / 2)
    # Filter units over the back bay.
    k['trim'].blk(1.9, 0.22, 1.5, 0, top + 0.01, -5.35)
    for i in range(3):
        k['steel-dark'].disc((-0.6 + i * 0.6, top + 0.23, -5.35), 'y', 0.20, 0.04, 24)


def detection_bench(k):
    y, beam = 1.48, HALL_BEAM
    x0, x1, z0, z1 = -3.95, -2.35, -0.75, 0.75
    breadboard(k, x0, x1, z0, z1, y, thick=0.12)
    # Like the output tables: the slab floats on a stiff frame over a pedestal.
    k['steel'].blk(1.30, 0.06, 1.20, -3.15, y - 0.26, 0)
    for x in (-3.60, -2.70):
        for z in (-0.48, 0.48):
            k['steel'].rod((x, y - 0.20, z), (x, y - 0.13, z), 0.055, 16)
            k['paint-blue'].blk(0.16, y - 0.30, 0.16, x, 0.04, z)
            k['steel-dark'].blk(0.28, 0.04, 0.28, x, 0.0, z)
    for z in (-0.48, 0.48):
        k['paint-blue'].member((-3.60, 0.45, z), (-2.70, 0.45, z), 0.08, 0.08)
    for x in (-3.60, -2.70):
        k['paint-blue'].member((x, 0.45, -0.48), (x, 0.45, 0.48), 0.08, 0.08)
    mount(k, -2.62, y, 0.0, beam, math.pi / 2, 0.036, 'lens')
    # The output mode cleaner: a glass block on its bench, the beam passing above centre.
    k['steel'].blk(0.52, 0.025, 0.20, -2.98, y + 0.05, 0.0)
    for x in (-3.18, -2.78):
        for z in (-0.07, 0.07):
            k['steel'].rod((x, y, z), (x, y + 0.05, z), 0.010, 12)
    k['fused_silica'].blk(0.45, 0.039, 0.15, -2.98, y + 0.077, 0.0)
    for x in (-3.17, -2.79):
        for z in (-0.045, 0.045):
            k['steel-dull'].rod((x, y + 0.116, z), (x, y + 0.136, z), 0.013, 16)
    # The photodiode: a gold can with its window at the beam, a heatsink and a cable.
    px = BEAM_POINTS['photodiode'][0]
    k['steel'].rod((px - 0.03, y, 0.0), (px - 0.03, beam - 0.045, 0.0), 0.0095, 14)
    k['steel-dark'].blk(0.09, 0.014, 0.07, px - 0.03, y, 0.0)
    k['anodised'].box(px - 0.035, beam, 0.0, 0.034, 0.095, 0.095)
    k['gold_esd'].rod((px - 0.018, beam, 0), (px, beam, 0), 0.020, 28)
    k['hole'].rod((px, beam, 0), (px + 0.0008, beam, 0), 0.013, 24)
    for i in range(6):
        k['anodised'].box(px - 0.066, beam - 0.040 + i * 0.016, 0.0, 0.030, 0.006, 0.090)
    k['kapton'].sweep(smooth_path([(px - 0.08, beam - 0.02, 0.0), (px - 0.16, beam - 0.05, 0.02), (px - 0.24, y + 0.03, 0.10), (px - 0.42, y + 0.012, 0.22), (px - 0.60, y - 0.02, 0.26), (px - 0.62, y - 0.6, 0.28)]), 0.004, 8)
    # Side optics and beam dumps.
    for x, z, yaw in ((-2.62, 0.42, 2.3), (-3.40, 0.46, 0.8), (-3.62, -0.40, 0.4), (-2.70, -0.46, -0.9)):
        mount(k, x, y, z, beam, yaw)
    for x, z in ((-3.75, 0.55), (-3.05, -0.55)):
        k['anodised'].blk(0.10, 0.14, 0.06, x, y + 0.10, z, 0.5)
        k['steel'].rod((x, y, z), (x, y + 0.10, z), 0.0095, 12)


def splitter(k):
    """The beam splitter: 37 × 6 cm of silica at 45°, third stage of a triple pendulum in
    its cage. It sends +z light to +x, and returning light to the bench on -x."""
    n = Vector((1, 0, -1)).normalized()              # the coated face looks at laser and Y arm
    s = Vector((1, 0, 1)).normalized()               # along the glass
    c = Vector((0, HALL_BEAM, 0))
    r = 0.185
    at = lambda a, y, d: tuple(s * a + Vector((0, y, 0)) + n * d)
    face = lambda d, i, q=r: [tuple(c + s * ((q - i) * math.cos(TAU * j / 80)) + Vector((0, (q - i) * math.sin(TAU * j / 80), 0)) + n * d) for j in range(80)]
    k['fused_silica'].loft([face(-0.030, 0.002), face(-0.028, 0), face(0.028, 0), face(0.030, 0.002)])
    k['mirror_coating'].loft([face(0.0302, 0.004), face(0.0306, 0.004)])
    # The two masses above it and the wires between.
    ym, yt = HALL_BEAM + 0.50, HALL_BEAM + 0.80
    ring = lambda yc, d, i=0.0: [(p[0], p[1] + yc - HALL_BEAM, p[2]) for p in face(d, i, 0.165)]
    k['steel'].loft([ring(ym, -0.035, 0.003), ring(ym, -0.032), ring(ym, 0.032), ring(ym, 0.035, 0.003)])
    k['steel-dull'].rod(at(0, ym, 0.034), at(0, ym, 0.037), 0.055, 32)
    k['steel'].member(at(-0.21, yt, 0), at(0.21, yt, 0), 0.10, 0.075, 0.005)
    for a in (-0.16, 0.16):
        k['steel-dark'].member(at(a - 0.02, yt + 0.05, 0), at(a + 0.02, yt + 0.05, 0), 0.03, 0.024, 0.003)
        k['wire'].rod(at(a, yt + 0.05, 0), at(a * 1.1, yt + 0.40, 0), 0.0008, 8)
        k['blade'].member(at(a * 1.1, yt + 0.405, 0), at(-a * 0.9, yt + 0.42, 0.045 if a > 0 else -0.045), 0.05, 0.004)
    for q, y0, y1, rad in ((0.166, ym, yt - 0.03, 0.166), (0.186, HALL_BEAM, ym, 0.186)):
        for d in (-0.012, 0.012):
            path = [at(-q, y1, d)] + [at(rad * 1.004 * math.cos(math.pi * (1 + i / 24)), y0 + rad * 1.004 * math.sin(math.pi * (1 + i / 24)), d) for i in range(25)] + [at(q, y1, d)]
            k['wire'].sweep(path, 0.0008, 6)
    # The cage, on a floor stand here in place of the chamber's table.
    a = k['alu']
    w, dp, top = 0.255, 0.115, HALL_BEAM + 1.30
    lo = HALL_BEAM - 0.235
    up = tuple(n)
    for d in (-dp, dp):
        for e in (-1, 1):
            a.member(at(e * w, 0.02, d), at(e * w, top, d), 0.034, 0.026, 0.003, up)
        for y in (lo, HALL_BEAM + 0.255, HALL_BEAM + 0.70, HALL_BEAM + 1.05, top - 0.015):
            a.member(at(-w, y, d), at(w, y, d), 0.030, 0.022, 0.003, up)
        for e in (-1, 1):
            # Corner pieces keep the window round the optic octagonal, clear of the beam.
            a.member(at(e * w, lo + 0.10, d), at(e * (w - 0.10), lo, d), 0.026, 0.020, 0.003, up)
            a.member(at(e * w, HALL_BEAM + 0.155, d), at(e * (w - 0.10), HALL_BEAM + 0.255, d), 0.026, 0.020, 0.003, up)
            a.member(at(e * w, HALL_BEAM + 1.05, d), at(0, top - 0.02, d), 0.022, 0.018, 0.002, up)
            a.member(at(e * w, 0.30, d), at(-e * w, 1.15, d + (0.012 if e > 0 else -0.012)), 0.024, 0.010, 0.002, up)
            k['steel-dark'].member(at(e * w - 0.07, 0.01, d), at(e * w + 0.07, 0.01, d), 0.10, 0.02, 0.0, (0, 1, 0))
    for e in (-1, 1):
        for y in (0.30, lo, HALL_BEAM + 0.255, HALL_BEAM + 0.70, HALL_BEAM + 1.05, top - 0.015):
            a.member(at(e * w, y, -dp), at(e * w, y, dp), 0.026, 0.026, 0.003)
        for y in (HALL_BEAM - 0.13, HALL_BEAM + 0.13):
            for d in (-1, 1):
                p, q = at(e * 0.125, y, d * 0.034), at(e * 0.125, y, d * (dp + 0.03))
                k['peek'].rod(p, at(e * 0.125, y, d * 0.042), 0.005, 12)
                k['steel'].rod(at(e * 0.125, y, d * 0.042), q, 0.0034, 10)
                m = HALL_BEAM + (0.205 if y > HALL_BEAM else -0.205)
                a.member(at(e * 0.21, m, d * dp), at(e * 0.118, y + (0.01 if y < HALL_BEAM else -0.01) * 0, d * dp), 0.018, 0.010, 0.002, up)
    for sgn in (-1, 1):
        for x in (-0.09, 0.09):
            t, d = Vector(at(x, yt, sgn * 0.054)), n * -sgn
            bosem(k, tuple(t), tuple(d))
        a.member(at(-w, yt, sgn * dp), at(w, yt, sgn * dp), 0.050, 0.010, 0.002, up)


# THE PALETTE. Low metalness throughout: the renderer has no reflections to give a metal.
PALETTE = (
    ('clad-white', 0xe4e7e6, 0.55, 0.05), ('clad-blue', 0x1f3d72, 0.52, 0.06), ('panel', 0xd6d7d3, 0.7, 0.03),
    ('roof', 0xeceeec, 0.6, 0.04), ('roof-grey', 0xa9acab, 0.8, 0.03), ('trim', 0xb4b9bb, 0.5, 0.12),
    ('concrete', 0xaca595, 0.93, 0.0), ('concrete-pale', 0xc3bdae, 0.92, 0.0), ('concrete-stain', 0x98917f, 0.95, 0.0),
    ('joint', 0x4d4a43, 0.95, 0.0), ('asphalt', 0x4a4947, 0.95, 0.0), ('gravel', 0x968c7a, 0.98, 0.0),
    ('grass', 0x5f6e37, 0.98, 0.0), ('paint', 0xe6e4da, 0.8, 0.0), ('yellow', 0xd9a91e, 0.6, 0.0),
    ('steel-dark', 0x3b4147, 0.55, 0.18), ('interior', 0x15181c, 0.95, 0.0),
    ('virgo-blue', 0x2b4c99, 0.48, 0.08), ('virgo-dark', 0x1d3264, 0.55, 0.06),
    ('steel', 0xc3c8cc, 0.24, 0.34), ('steel-dull', 0x9ca2a7, 0.42, 0.28), ('steel-bare', 0xb9bab6, 0.30, 0.32),
    ('steel-baked', 0x948069, 0.46, 0.22), ('bore', 0x554c43, 0.5, 0.12), ('alu', 0xcdd1d4, 0.36, 0.26), ('blade', 0x8f9396, 0.22, 0.36),
    ('wire', 0x6f757a, 0.3, 0.35), ('bolt', 0x7d8286, 0.35, 0.3), ('hole', 0x0d0f11, 0.9, 0.0),
    ('copper', 0xb0683a, 0.38, 0.32), ('brass', 0xb8923e, 0.36, 0.32), ('kapton', 0xb06a24, 0.45, 0.05),
    ('peek', 0xcbb892, 0.6, 0.0), ('gold_esd', 0xd9a441, 0.26, 0.4), ('paint-blue', 0x1a4fae, 0.4, 0.05),
    ('paint-grey', 0x7f8a8c, 0.5, 0.1), ('grout', 0x8c8f8d, 0.9, 0.0), ('section', 0xb4472f, 0.7, 0.0),
    ('baffle', 0x33302f, 0.6, 0.12), ('anodised', 0x1c1f23, 0.5, 0.12), ('panel-dark', 0x23282e, 0.7, 0.05),
    ('floor', 0x2a2d31, 0.8, 0.0), ('mirror', 0xc9d2da, 0.06, 0.55), ('lens', 0x9fb7c4, 0.05, 0.2),
    # The app gives these two their transparency by name.
    ('fused_silica', 0xdcebee, 0.03, 0.0), ('mirror_coating', 0xa8748a, 0.05, 0.35),
)

STAGES = {
    'ligo_corner': ligo_corner, 'ligo_arm': ligo_arm,
    'ligo_mid': lambda M: vea(M, 'ligo_mid', -14.0, 14.0), 'ligo_end': lambda M: vea(M, 'ligo_end', -22.0, 6.0),
    'virgo_corner': virgo_corner, 'virgo_arm': virgo_arm, 'virgo_end': virgo_end,
    'quad': quad, 'bsc': lambda M: bsc_body(M, 'bsc', False), 'bsc_cut': lambda M: bsc_body(M, 'bsc_cut', True),
    'beamtube': beamtube, 'beamsplitter_table': beamsplitter_table,
}


def report():
    """Triangles, draw calls and extent of each stage, in Godot axes."""
    for name in STAGES:
        root = bpy.data.objects.get(f'stage_{name}')
        if root is None:
            continue
        tris, pts, mats = 0, [], set()
        for o in root.children_recursive:
            if o.type == 'MESH':
                o.data.calc_loop_triangles()
                tris += len(o.data.loop_triangles)
                mats |= {m.name for m in o.data.materials if m}
                pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = [min(p[i] for p in pts) for i in range(3)]
        hi = [max(p[i] for p in pts) for i in range(3)]
        print(f'[gw_sites] {name}: {tris} tris, {len(mats)} materials, x {lo[0]:.2f}..{hi[0]:.2f} '
              f'y {lo[2]:.2f}..{hi[2]:.2f} z {-hi[1]:.2f}..{-lo[1]:.2f}')


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    names = argv[argv.index('--stages') + 1].split(',') if '--stages' in argv else list(STAGES)
    reset_scene()
    M = build_materials()
    for name, color, rough, metal in PALETTE:
        if name in M:
            bpy.data.materials.remove(M[name])
        M[name] = material(name, srgb(color), rough, metal)
    for name in names:
        STAGES[name](M)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    optimise()
    bpy.context.view_layer.update()
    report()
    export(out_path('assets/sites/gw_sites.glb'), 'gw_sites')


main()

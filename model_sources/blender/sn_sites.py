"""SUPERNOVA 1987A — the places and instruments that caught it.

One library, assets/sites/sn_sites.glb, one `stage_<name>` per structure. Names, axes and
pivots follow observatories.py: metres, x WEST, y UP, z NORTH, datum y = 0 on the ground,
except the two detectors, whose datum is the CENTRE OF THE INNER VOLUME (y = 0 there).
Nodes the app may hide: `rock_kamiokande` / `rock_imb` (cavern), their `_front` children
(the part a cutaway removes), and `door_<detector>_front` (that sector of the tank).

Equatorial mounts: a fixed `mount_` parent is tilted by the site latitude so its +Y is the
south celestial pole; `door_<stage>_ha` turns about +Y by +hour angle (west positive) and
`door_<stage>_dec` about +X by 90° + declination.

Sources (photographs are references only; nothing from them is in this file's output):
  Kamiokande: Suzuki 2022, arXiv 2203.10457: cavity 19 m across, 23 m high at the centre
    and 20 m at the edges; tank 16 m high, steel, black epoxy inside; PMTs on a matrix frame
    bolted to the wall, "48 tubes in one row on the side wall"; fig. 6 the 20-inch tube's
    outline (508 mm bulb, 254 mm neck, 82 mm base, 640 mm long); fig. 11 the coils against
    the Earth's field; figs. 12, 13 the tunnels, huts, top truss and staggered wall plates.
    Hatakeyama et al., hep-ex/9806038: tank 15.6 m, inner volume 14.4 × 13.1 m, 948 inner
    and 123 outer tubes, outer water 1500 t (which is the annulus out to the rock).
    Derived: 948 − 13 rows × 48 = 324, so 162 on each end; the end grid's row lengths, the
    split of the 123 outer tubes and everything on the deck are estimates.
  IMB: Vander Velde, "IMB Proton Decay Experiment" (Univ. of Michigan): 2048 tubes on six
    faces, double black liner backed by poured concrete, water 70 ft deep, a catwalk round
    the top, electronics and filters in the tunnel; the event display's panels are 8 × 8
    tubes, three by two by two, which gives 24 × 16 × 16. Tube box 22.8 × 17.8 × 16.9 m, and
    20 cm tubes in 60 cm wavelength-shifter plates on nylon line (IMB papers). Deck beams
    and the hall's proportions are read from the 1981 drawing: estimates.
  Las Campanas: photographs (Wikimedia Commons; lco.cl; Carnegie's paper model of the Swope,
    which shows its mount part by part). The astrograph's mount, plate end and slide-roof
    building are from the ASAS gallery (Univ. of Warsaw), "The 10-inch astrograph dome".
    Magellan: telescopes 60 m apart (lco.cl), octagonal, open under the lower drum (GMT
    project, SPIE 2018). du Pont: fork mount, 2.5 m f/3 primary, 95 cm secondary (lco.cl).
    No dome or building size was found published: the Swope's 10 m, the du Pont's 21 m, the
    Magellans' 22 m, and the astrograph's building and tube are estimates from photographs.
  Blink comparator: the Carl Zeiss Jena instrument at Tautenburg and She Shan (Wikimedia
    Commons), sized from its 8 × 10 inch plate openings.

Triangle budget: detectors and enclosures ≤ 250k; `pmt20`, `pmt8` ≤ 3k and their `_lod` ≤ 200,
because the app draws 948 and 2048 of them; `blink` ≤ 25k. No part is a survey.
"""
import math
import os
import sys
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common
from lib import empty, smooth, material, reset_scene, _obj
from common import build_materials, optimise, export, out_path, srgb

# The cavern shells must stay separate nodes through the optimiser.
common.NODE_PREFIXES = common.NODE_PREFIXES + ('rock_',)

TAU = math.tau
rad = math.radians
LATITUDE = -29.01          # Las Campanas, degrees

_buf = {}
_count = [0]


def P(x, y, z):
    """Godot (x, up, z) to Blender (x, -z, up)."""
    return (x, -z, y)


class Frame:
    """A node plus a rigid transform inside it, so tilted parts need no extra empties."""
    __slots__ = ('node', 'm')

    def __init__(self, node, m):
        self.node, self.m = node, m


def _fr(par):
    return (par.node, par.m) if isinstance(par, Frame) else (par, Matrix())


def at(par, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0):
    node, m = _fr(par)
    m = m @ Matrix.Translation((x, y, z))
    if ry:
        m = m @ Matrix.Rotation(ry, 4, 'Y')
    if rx:
        m = m @ Matrix.Rotation(rx, 4, 'X')
    if rz:
        m = m @ Matrix.Rotation(rz, 4, 'Z')
    return Frame(node, m)


def add(par, mat, verts, faces, sm=40):
    """Append geometry to its node and material's one mesh: thousands of members as
    separate Blender objects would take minutes to join."""
    node, m = _fr(par)
    vs, fs = _buf.setdefault((node.name, mat.name, sm), ([], []))
    o = len(vs)
    vs.extend(P(*(m @ Vector(v))) for v in verts)
    fs.extend(tuple(i + o for i in f) for f in faces)


def solid(par, mat, verts, faces, sm=40):
    """A closed shape, turned outside-out by its signed volume if its faces look inward."""
    vol = 0.0
    a0 = Vector(verts[0])
    for f in faces:
        p = Vector(verts[f[0]]) - a0
        for i in range(1, len(f) - 1):
            vol += p.dot((Vector(verts[f[i]]) - a0).cross(Vector(verts[f[i + 1]]) - a0))
    if vol < 0:
        faces = [tuple(reversed(f)) for f in faces]
    add(par, mat, verts, faces, sm)


def flush(merge):
    """Make the meshes. `merge` folds near-equal finishes together, one draw call each."""
    for (node, mat, sm), (vs, fs) in _buf.items():
        mat = merge.get(mat, mat)
        _count[0] += 1
        ob = _obj(f'g_{_count[0]}', vs, fs, bpy.data.materials[mat], bpy.data.objects[node])
        smooth(ob, sm)
    _buf.clear()


_HEX = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]


def hexa(par, corners, mat, sm=20):
    """Eight corners: four round the bottom, then the four above them."""
    solid(par, mat, corners, _HEX, sm)


def blk(par, w, h, d, x, y, z, mat, yaw=0.0):
    """A box standing on (x, y, z): w along x, h up, d along z."""
    f = at(par, x, y, z, ry=yaw) if yaw else at(par, x, y, z)
    a, b = w * 0.5, d * 0.5
    hexa(f, [(-a, 0, -b), (a, 0, -b), (a, 0, b), (-a, 0, b), (-a, h, -b), (a, h, -b), (a, h, b), (-a, h, b)], mat)


def beam(par, a, b, w, mat, d=None, up=(0, 1, 0)):
    """A member from a to b, w across and d deep; `up` says which way deep is."""
    p, q = Vector(a), Vector(b)
    t = q - p
    if t.length < 1e-4:
        return
    t.normalize()
    u = Vector(up)
    if abs(t.dot(u)) > 0.98:
        u = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    s = t.cross(u).normalized() * (w * 0.5)
    v = s.cross(t).normalized() * ((d or w) * 0.5)
    hexa(par, [tuple(c) for c in (p - s - v, p + s - v, p + s + v, p - s + v,
                                 q - s - v, q + s - v, q + s + v, q - s + v)], mat)


def ibeam(par, a, b, h, w, mat):
    """An I section, web vertical."""
    p, q = Vector(a), Vector(b)
    for dy in (-h * 0.5, h * 0.5):
        o = Vector((0, dy, 0))
        beam(par, p + o, q + o, w, mat, d=h * 0.09)
    beam(par, a, b, w * 0.1, mat, d=h * 0.9)


def cyl(par, a, b, r, mat, seg=12, r2=None, caps=True, sm=50):
    """A cylinder or cone from a to b."""
    p, q = Vector(a), Vector(b)
    t = (q - p).normalized()
    u = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
    s = t.cross(u).normalized()
    v = t.cross(s)
    verts = []
    for c, rr in ((p, r), (q, r if r2 is None else r2)):
        verts += [tuple(c + s * (rr * math.cos(TAU * j / seg)) + v * (rr * math.sin(TAU * j / seg))) for j in range(seg)]
    side = [(j, (j + 1) % seg, seg + (j + 1) % seg, seg + j) for j in range(seg)]
    if caps:
        solid(par, mat, verts, side + [tuple(range(seg - 1, -1, -1)), tuple(range(seg, 2 * seg))], sm)
    else:
        add(par, mat, verts, side, sm)


def tube(par, pts, r, mat, seg=6, sm=70):
    """A round section swept along a polyline on transported frames."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    tan = [(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(n)]
    u = Vector((0, 1, 0)) if abs(tan[0].y) < 0.9 else Vector((1, 0, 0))
    u = (u - tan[0] * u.dot(tan[0])).normalized()
    verts = []
    for i in range(n):
        if i:
            u = tan[i - 1].rotation_difference(tan[i]) @ u
        v = tan[i].cross(u)
        verts += [tuple(pts[i] + u * (r * math.cos(TAU * j / seg)) + v * (r * math.sin(TAU * j / seg))) for j in range(seg)]
    faces = [(i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j)
             for i in range(n - 1) for j in range(seg)]
    faces += [tuple(range(seg - 1, -1, -1)), tuple(range((n - 1) * seg, n * seg))]
    solid(par, mat, verts, faces, sm)


def rev(par, prof, mat, x=0.0, y=0.0, z=0.0, seg=48, a0=0.0, a1=TAU, loop=False, sm=40, flip=False):
    """A body of revolution about the vertical; `prof` is (r, height), outward when it
    rises. `loop` closes the profile, for walls with thickness; a partial sweep of a loop
    gets end faces. Angle a stands at (cos a, sin a) in (x, z)."""
    full = abs((a1 - a0) - TAU) < 1e-9
    n = seg if full else seg + 1
    verts, rows = [], []
    for r, h in prof:
        if abs(r) < 1e-9:
            rows.append((len(verts), 1))
            verts.append((x, y + h, z))
        else:
            rows.append((len(verts), n))
            for j in range(n):
                a = a0 + (a1 - a0) * j / seg
                verts.append((x + r * math.cos(a), y + h, z + r * math.sin(a)))
    faces = []
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if loop else [])
    for (i0, n0), (i1, n1) in pairs:
        for j in range(seg):
            k = (j + 1) % n
            if n0 == 1 and n1 == 1:
                continue
            if n0 == 1:
                faces.append((i0, i1 + j, i1 + k))
            elif n1 == 1:
                faces.append((i0 + j, i1, i0 + k))
            else:
                faces.append((i0 + j, i1 + j, i1 + k, i0 + k))
    if loop and not full:
        first = [i for i, _ in rows]
        faces.append(tuple(reversed(first)))
        faces.append(tuple(i + (seg if c > 1 else 0) for i, c in rows))
    if loop:
        solid(par, mat, verts, faces, sm)
    else:
        add(par, mat, verts, [tuple(reversed(f)) for f in faces] if flip else faces, sm)


def hoop(par, r, y, w, h, mat, seg=48, x=0.0, z=0.0, a0=0.0, a1=TAU, sm=40):
    """A flat ring of rectangular section, w wide outward from r, h tall upward from y."""
    rev(par, [(r, y), (r + w, y), (r + w, y + h), (r, y + h)], mat, x=x, z=z, seg=seg, a0=a0, a1=a1, loop=True, sm=sm)


def disc(par, r, y0, y1, mat, x=0.0, z=0.0, seg=32, sm=40):
    rev(par, [(0, y0), (r, y0), (r, y1), (0, y1)], mat, x=x, z=z, seg=seg, sm=sm)


def extrude(par, poly, a, b, mat, plane='xy', sm=20):
    """A polygon pushed from a to b along the axis its plane leaves out."""
    put = {'xy': lambda u, v, w: (u, v, w), 'zy': lambda u, v, w: (w, v, u), 'xz': lambda u, v, w: (u, w, v)}[plane]
    n = len(poly)
    verts = [put(u, v, a) for u, v in poly] + [put(u, v, b) for u, v in poly]
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    solid(par, mat, verts, faces, sm)


def on(r, a, y=0.0):
    return (r * math.cos(a), y, r * math.sin(a))


def railing(par, pts, mat, h=1.05, gap=1.6, w=0.045, rails=2, closed=False):
    """A handrail with posts along a polyline of floor points."""
    pts = [Vector(p) for p in pts]
    if closed:
        pts.append(pts[0].copy())
    up = Vector((0, h, 0))
    for p, q in zip(pts, pts[1:]):
        n = max(1, round((q - p).length / gap))
        for i in range(n):
            c = p.lerp(q, i / n)
            beam(par, c, c + up, w, mat)
        for k in range(1, rails + 1):
            o = up * (k / rails)
            beam(par, p + o, q + o, w, mat)
    if not closed:
        beam(par, pts[-1], pts[-1] + up, w, mat)


def ladder(par, a, b, side, mat, w=0.42, cage=False, out=(0, 0, 1)):
    """Two stringers and rungs from a to b; `side` points along the rungs."""
    a, b, s = Vector(a), Vector(b), Vector(side).normalized() * (w * 0.5)
    for k in (-1, 1):
        beam(par, a + s * k, b + s * k, 0.05, mat)
    n = max(2, int((b - a).length / 0.3))
    for i in range(1, n):
        c = a.lerp(b, i / n)
        beam(par, c - s, c + s, 0.03, mat)
    if cage:
        o = Vector(out).normalized()
        t = (b - a).normalized()
        m = max(2, int((b - a).length / 0.9))
        arc = [(math.cos(math.pi * j / 5), math.sin(math.pi * j / 5)) for j in range(6)]
        hoops = []
        for i in range(m + 1):
            c = a + t * ((b - a).length * (0.25 + 0.75 * i / m))
            ring = [c + s.normalized() * (0.36 * u) + o * (0.72 * v) for u, v in arc]
            hoops.append(ring)
            for p, q in zip(ring, ring[1:]):
                beam(par, p, q, 0.04, mat)
        for j in (1, 2, 3, 4):
            beam(par, hoops[0][j], hoops[-1][j], 0.03, mat)


def stairs(par, a, b, w, mat, side=(0, 0, 1)):
    """A flight with treads, stringers and one rail each side."""
    a, b, s = Vector(a), Vector(b), Vector(side).normalized() * (w * 0.5)
    n = max(2, round(abs(b.y - a.y) / 0.19))
    for k in (-1, 1):
        beam(par, a + s * k, b + s * k, 0.06, mat, d=0.24)
        up = Vector((0, 1.0, 0))
        beam(par, a + s * k + up, b + s * k + up, 0.045, mat)
        for i in range(0, n + 1, 4):
            c = a.lerp(b, i / n) + s * k
            beam(par, c, c + up, 0.04, mat)
    for i in range(1, n):
        c = a.lerp(b, i / n)
        beam(par, c - s, c + s, 0.26, mat, d=0.04)


def louvre(par, x, y, z, w, h, frame, dark, n=9, yaw=0.0, slat=None):
    """A louvred vent in a wall looking along +z of its own frame, foot at (x, y, z)."""
    f = at(par, x, y, z, ry=yaw)
    blk(f, w, h, 0.05, 0, 0, 0.0, dark)
    for s in (-1, 1):
        blk(f, 0.12, h + 0.12, 0.16, s * w * 0.5, -0.06, 0.03, frame)
    for yy in (-0.06, h - 0.06):
        blk(f, w + 0.12, 0.12, 0.16, 0, yy, 0.03, frame)
    for i in range(n):
        c = h * (i + 0.5) / n
        beam(f, (-w * 0.5, c, 0.06), (w * 0.5, c, 0.06), 0.12, slat or frame, d=0.025, up=(0, 0.6, 0.8))


def door(par, x, y, z, w, h, frame, leaf, yaw=0.0):
    """A plain door with its frame, standing in a wall looking along +z."""
    f = at(par, x, y, z, ry=yaw)
    blk(f, w, h, 0.08, 0, 0, 0.0, leaf)
    for s in (-1, 1):
        blk(f, 0.09, h + 0.09, 0.14, s * (w * 0.5 + 0.045), 0, 0.0, frame)
    blk(f, w + 0.18, 0.09, 0.14, 0, h, 0.0, frame)
    blk(f, 0.05, 0.16, 0.08, w * 0.36, h * 0.46, 0.06, frame)


def window(par, x, y, z, w, h, frame, glass, yaw=0.0):
    f = at(par, x, y, z, ry=yaw)
    blk(f, w, h, 0.06, 0, 0, 0.0, glass)
    for s in (-1, 1):
        blk(f, 0.08, h + 0.08, 0.12, s * w * 0.5, -0.04, 0.0, frame)
    for yy in (-0.04, h - 0.04):
        blk(f, w + 0.08, 0.08, 0.12, 0, yy, 0.0, frame)


def _clip(poly, fn):
    """The part of a polygon where fn(point) >= 0."""
    out = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        fp, fq = fn(p), fn(q)
        if fp >= 0:
            out.append(p)
        if (fp > 0) != (fq > 0) and abs(fp - fq) > 1e-12:
            out.append(p.lerp(q, fp / (fp - fq)))
    return out if len(out) > 2 else []


def dome_shell(par, R, slit, phi0, phi1, gores, mat, low=0.0, lats=12, sm=40, flip=False):
    """A sphere above `low` (an elevation), its slit cut cleanly: |x| < slit from elevation
    phi0 at the front (+z) over the zenith to phi1. Centred on the frame's origin."""
    s0, c0, s1, c1 = math.sin(phi0), math.cos(phi0), math.sin(phi1), math.cos(phi1)
    verts, faces = [], []

    def emit(poly):
        if len(poly) > 2:
            faces.append(tuple(range(len(verts), len(verts) + len(poly))))
            verts.extend(tuple(p) for p in poly)

    for i in range(lats):
        e0, e1 = (low + (math.pi / 2 - low) * k / lats for k in (i, i + 1))
        for j in range(gores):
            a, b = TAU * j / gores, TAU * (j + 1) / gores
            quad = [Vector((R * math.cos(e) * math.cos(t), R * math.sin(e), R * math.cos(e) * math.sin(t)))
                    for e, t in ((e0, a), (e1, a), (e1, b), (e0, b))]
            if i == lats - 1:
                quad = [quad[0], quad[1], quad[3]]
            if flip:
                quad.reverse()
            emit(_clip(quad, lambda p: p.x - slit))
            emit(_clip(quad, lambda p: -slit - p.x))
            mid = _clip(_clip(quad, lambda p: slit - p.x), lambda p: p.x + slit)
            if mid:
                emit(_clip(mid, lambda p: s0 * p.z - c0 * p.y))
                emit(_clip(mid, lambda p: c1 * p.y - s1 * p.z))
    # Clipped cells do not share vertices; weld them so the shading runs across.
    seen, remap, vs = {}, [], []
    for v in verts:
        k = tuple(round(c, 4) for c in v)
        if k not in seen:
            seen[k] = len(vs)
            vs.append(v)
        remap.append(seen[k])
    fs = []
    for f in faces:
        g = []
        for i in f:
            if remap[i] not in g:
                g.append(remap[i])
        if len(g) > 2:
            fs.append(tuple(g))
    add(par, mat, vs, fs, sm)


def slit_leaf(par, r0, r1, x0, x1, phi0, phi1, mat, nx=6, nphi=24, sm=40):
    """A curved shell between radii r0 and r1, |x| from x0 to x1, elevation phi0 to phi1."""
    verts = []
    for r in (r0, r1):
        for i in range(nphi + 1):
            phi = phi0 + (phi1 - phi0) * i / nphi
            for j in range(nx + 1):
                x = x0 + (x1 - x0) * j / nx
                rho = math.sqrt(max(0.0, r * r - x * x))
                verts.append((x, rho * math.sin(phi), rho * math.cos(phi)))
    n, w = (nx + 1) * (nphi + 1), nx + 1
    faces = []
    for i in range(nphi):
        for j in range(nx):
            a = i * w + j
            faces.append((a, a + 1, a + w + 1, a + w))
            faces.append((n + a, n + a + w, n + a + w + 1, n + a + 1))
        for a, b in ((i * w, (i + 1) * w), ((i + 1) * w + nx, i * w + nx)):
            faces.append((a, b, n + b, n + a))
    for j in range(nx):
        for a, b in ((j + 1, j), (nphi * w + j, nphi * w + j + 1)):
            faces.append((a, b, n + b, n + a))
    solid(par, mat, verts, faces, sm)


def arch_rail(par, R, x, phi0, phi1, w, h, mat, n=28):
    """A curved girder along the slit, h deep outward from radius R at offset x."""
    slit_leaf(par, R, R + h, x - w * 0.5, x + w * 0.5, phi0, phi1, mat, nx=1, nphi=n, sm=30)


# KAMIOKANDE-II
K_R, K_H = 7.2, 13.1 / 2          # inner volume: radius and half height
K_TANK = 7.8                      # tank radius
K_BOT, K_TOP = -8.1, 7.9          # tank floor and rim: 16 m
K_CAVE = 9.5                      # cavity radius
K_COLS, K_ROWS = 48, 13
K_FRONT = (rad(37.5), rad(142.5))   # the removable sector, on frame lines: columns 5 to 18
K_END_PITCH = 0.965
K_END_ROWS = (2, 8, 10, 12, 14, 14, 14, 14, 14, 14, 14, 12, 10, 8, 2)      # sums to 162


def kamiokande_layout():
    """(position, inward normal) of the 948 inner tubes' bulb equators."""
    out = []
    for i in range(K_ROWS):
        for k in range(K_COLS):
            a = TAU * (k + 0.5) / K_COLS
            out.append(((K_R * math.cos(a), float(i - 6), K_R * math.sin(a)), (-math.cos(a), 0, -math.sin(a))))
    for s in (-1, 1):
        for j, n in enumerate(K_END_ROWS):
            for m in range(n):
                out.append((((j - 7) * K_END_PITCH, s * K_H, (m - (n - 1) / 2) * K_END_PITCH), (0, -s, 0)))
    return out


# The 20-inch tube's outline, (radius, height along the boresight), equator at 0.
_PMT20_REAR = [(0.0, -0.444), (0.026, -0.444), (0.026, -0.415), (0.041, -0.415), (0.041, -0.352)]
_PMT20_NECK = [(0.041, -0.352), (0.072, -0.343), (0.105, -0.322), (0.123, -0.288), (0.127, -0.245), (0.127, -0.175)]
_PMT20_FLARE = [(0.127, -0.175), (0.136, -0.155), (0.160, -0.133), (0.194, -0.108), (0.225, -0.073), (0.246, -0.035), (0.254, 0.0)]


def _pmt20_front(n):
    return [(0.254 * math.cos(math.pi / 2 * i / n), 0.196 * math.sin(math.pi / 2 * i / n)) for i in range(n)] + [(0.0, 0.196)]


def pmt20_lod_mesh(par, M, seg=12):
    rev(par, _pmt20_front(4), M['pmt-gold-far'], seg=seg, sm=60)
    rev(par, [(0.0, -0.444), (0.041, -0.415), (0.125, -0.29), (0.127, -0.17), (0.254, 0.0)], M['pmt-silver'], seg=seg, sm=60)


def pmt20(M):
    st = empty('stage_pmt20', (0, 0, 0))
    seg = 28
    rev(st, _pmt20_front(8), M['pmt-gold'], seg=seg, sm=60)
    rev(st, _PMT20_FLARE, M['pmt-silver'], seg=seg, sm=60)
    rev(st, _PMT20_NECK, M['pmt-glass'], seg=seg, sm=60)
    rev(st, _PMT20_REAR, M['pvc-black'], seg=16, sm=30)
    # Inside: the aluminised flare, the focusing electrode and the Venetian-blind dynodes.
    rev(st, [(r * 0.97, y + 0.004) for r, y in _PMT20_FLARE], M['pmt-metal'], seg=20, sm=60, flip=True)
    rev(st, [(0.052, -0.125), (0.112, -0.125), (0.112, -0.170), (0.106, -0.170), (0.106, -0.131), (0.052, -0.131)], M['pmt-metal'], seg=20, loop=True, sm=30)
    for i in range(13):
        blk(st, 0.075, 0.006, 0.075, 0, -0.150 - i * 0.0115, 0, M['pmt-metal'])
    for x, z in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        beam(st, (x * 0.042, -0.13, z * 0.042), (x * 0.042, -0.35, z * 0.042), 0.006, M['pvc-black'])
    # The mounting band at the equator, its lugs and the cable off the base.
    hoop(st, 0.2545, -0.020, 0.010, 0.040, M['frame'], seg=seg)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        blk(st, 0.075, 0.012, 0.05, *on(0.295, a, -0.022), M['frame'], yaw=-a)
    tube(st, [(0, -0.43, 0), (0, -0.47, 0.0), (0.03, -0.51, 0.0), (0.09, -0.53, 0.0)], 0.009, M['cable'], seg=5)


def pmt20_lod(M):
    st = empty('stage_pmt20_lod', (0, 0, 0))
    pmt20_lod_mesh(st, M)


def _facing(par, p, d):
    """A frame at p whose +Y looks along d."""
    node, m = _fr(par)
    q = Vector((0, 1, 0)).rotation_difference(Vector(d).normalized())
    return Frame(node, m @ Matrix.Translation(p) @ q.to_matrix().to_4x4())


def rock_grid(par, mat, nu, nv, pos, amp, keep=None, scale=0.45, seed=0.0, inward=True, sm=12):
    """A displaced grid: pos(u, v) gives a point and its outward normal for u, v in 0..1.
    Faces whose centre fails `keep` are left out (tunnel mouths). `mat` may be a function
    of the face's centre, for bedded rock."""
    verts = []
    for i in range(nu + 1):
        for j in range(nv + 1):
            p, n = pos(i / nu, j / nv)
            p, n = Vector(p), Vector(n)
            q = p * scale + Vector((seed, seed * 1.7, -seed))
            d = noise.noise(q) + 0.5 * noise.noise(q * 2.7) + 0.28 * noise.noise(q * 6.1)
            verts.append(tuple(p + n * (amp * d)))
    faces = {}
    for i in range(nu):
        for j in range(nv):
            a, b, c, d = i * (nv + 1) + j, (i + 1) * (nv + 1) + j, (i + 1) * (nv + 1) + j + 1, i * (nv + 1) + j + 1
            m = sum((Vector(verts[k]) for k in (a, b, c, d)), Vector()) / 4
            if keep and not keep(m):
                continue
            face_mat = mat(m) if callable(mat) else mat
            faces.setdefault(face_mat.name, []).append((a, b, c, d) if inward else (d, c, b, a))
    for name, fs in faces.items():
        # Each material keeps only the vertices it uses.
        used = {k: n for n, k in enumerate(sorted({i for f in fs for i in f}))}
        add(par, bpy.data.materials[name], [verts[k] for k in used], [tuple(used[i] for i in f) for f in fs], sm)


def tunnel(par, M, x0, x1, y, hw, h, seed, z=0.0, end=True):
    """A horseshoe tunnel along x from x0 (the cavity) to x1: rough walls, a flat floor."""
    n = 14
    sec = [(hw, 0.0)] + [(hw, (h - hw * 0.72) * 0.6)]
    sec += [(hw * math.cos(t), (h - hw * 0.72) + hw * 0.72 * math.sin(t)) for t in [math.pi * i / 8 for i in range(9)]]
    sec += [(-hw, (h - hw * 0.72) * 0.6), (-hw, 0.0)]
    n = len(sec) - 1
    length = abs(x1 - x0)
    nx = max(2, int(length / 0.9))

    def pos(u, v):
        t = v * n
        i = min(n - 1, int(t))
        a, b = sec[i], sec[i + 1]
        f = t - i
        pz, py = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f
        nr = Vector((0, py - h * 0.4, pz)).normalized() if py > 0.01 else Vector((0, 0, math.copysign(1, pz)))
        return (x0 + (x1 - x0) * u, y + py, z + pz), nr

    rock_grid(par, M['shotcrete'], nx, n * 2, pos, 0.16, seed=seed, inward=x1 > x0)
    blk(par, length, 0.3, hw * 2 + 0.5, (x0 + x1) * 0.5, y - 0.3, z, M['concrete'])
    if end:
        extrude(at(par, 0, y, z), [(a * 1.05, b * 1.05) for a, b in sec], x1 - 0.1, x1 + 0.1, M['rock'], plane='zy')


def _k_wall_profile(r_extra=0.0):
    """The cavity's outline from floor to crown, (r, y): 20 m at the edge, 23 m mid-roof."""
    pts = [(K_CAVE + r_extra, K_BOT + 16.9 * i / 14) for i in range(15)]
    for i in range(1, 13):
        t = math.pi / 2 * i / 12
        pts.append(((K_CAVE + r_extra) * math.cos(t) ** 0.86, K_BOT + 16.9 + (6.1 + r_extra) * math.sin(t) ** 0.92))
    return pts


def kamiokande_rock(M, st):
    rock = empty('rock_kamiokande', (0, 0, 0), st)
    front = empty('rock_kamiokande_front', (0, 0, 0), rock)
    prof = _k_wall_profile()
    outer = _k_wall_profile(2.6)
    outer = [(r + 1.5 * noise.noise(Vector((i * 0.43, 7.3, 1.9))), y) for i, (r, y) in enumerate(outer)]
    n = len(prof) - 1
    f0, f1 = K_FRONT[0] - rad(7.5), K_FRONT[1] + rad(7.5)

    def field(pts, a0, a1):
        def pos(u, v):
            t = v * n
            i = min(n - 1, int(t))
            f = t - i
            r = pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f
            y = pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f
            a = a0 + (a1 - a0) * u
            nr = Vector((pts[i + 1][1] - pts[i][1], -(pts[i + 1][0] - pts[i][0])))
            nr.normalize()
            # The ends stay put so both halves and the cut faces meet.
            return (r * math.cos(a), y, r * math.sin(a)), (nr.x * math.cos(a), nr.y, nr.x * math.sin(a))
        return pos

    def mouth(p):
        """False inside the two tunnel mouths, which open toward -x (east)."""
        if p.x > 0:
            return True
        return not ((abs(p.z) < 2.3 and 8.9 < p.y < 13.0) or (abs(p.z) < 2.0 and K_BOT + 0.2 < p.y < K_BOT + 3.9))

    for node, a0, a1, nu in ((rock, f1, f0 + TAU, 84), (front, f0, f1, 42)):
        rock_grid(node, M['rock'], nu, n * 2, field(prof, a0, a1), 0.30, keep=mouth, seed=3.0)
        rock_grid(node, M['rock'], nu // 2, n, field(outer, a0, a1), 0.9, keep=mouth, seed=9.0, inward=False)
        # The sawn faces of the cutaway, a hair apart so the closed cavern does not flicker.
        e = 0.004 if node is rock else -0.004
        for a in (a0 + e, a1 - e):
            ring = [on(r + 0.05, a, y) for r, y in prof] + [on(r, a, y) for r, y in reversed(outer)]
            f = tuple(range(len(ring)))
            add(node, M['rock-cut'], ring, [f, tuple(reversed(f))][:1], 20)
    # The floor slab under the tank and the annulus.
    rev(rock, [(0, K_BOT - 1.2), (K_CAVE + 0.4, K_BOT - 1.2), (K_CAVE + 0.4, K_BOT - 0.02), (0, K_BOT - 0.02)], M['concrete'], seg=64)
    # Rock bolts with their plates, and the current network that cancels the Earth's field.
    for node, a0, a1 in ((rock, f1, f0 + TAU), (front, f0, f1)):
        for i, (r, y) in enumerate(prof):
            if i % 3 or r < 1.5 or i == 0:
                continue
            m = max(3, int(r * 2.4 * (a1 - a0) / TAU))
            for k in range(m):
                a = a0 + (a1 - a0) * (k + 0.5 + 0.25 * (i % 2)) / m
                p = Vector(on(r - 0.12, a, y))
                if not mouth(p):
                    continue
                f = _facing(node, p, (-math.cos(a), -0.4 * max(0, y - 9), -math.sin(a)))
                blk(f, 0.24, 0.02, 0.24, 0, 0, 0, M['frame'])
                cyl(f, (0, 0, 0), (0, 0.09, 0), 0.022, M['frame'], seg=6)
        for y in (-7.4, -4.0, -0.6, 2.8, 6.2):
            tube(node, [on(K_CAVE - 0.38, a0 + (a1 - a0) * i / 40, y) for i in range(41)], 0.03, M['cable'], seg=5)
    for k in range(18):
        a = TAU * (k + 0.5) / 18
        node = front if f0 < a < f1 else rock
        pts = [on(r - 0.40, a, y) for r, y in prof[1:22]]
        if any(not mouth(Vector(p)) for p in pts):
            continue
        tube(node, pts, 0.025, M['cable'], seg=5)
    # The upper tunnel to the electronics hut, the lower one to the water plant.
    tunnel(rock, M, -K_CAVE + 0.35, -34.0, 9.05, 2.3, 4.2, 5.0)
    tunnel(rock, M, -K_CAVE + 0.35, -30.0, K_BOT + 0.1, 2.0, 3.8, 8.0)


def _hut(par, M, x0, x1, y, w, h, wall, roof, z=0.0):
    """A prefabricated cabin along x, its door in the end toward the detector (+x)."""
    L = x1 - x0
    xm = (x0 + x1) * 0.5
    blk(par, L, 0.16, w, xm, y, z, M['frame'])
    blk(par, L - 0.06, h, w - 0.06, xm, y + 0.16, z, wall)
    blk(par, L + 0.16, 0.12, w + 0.16, xm, y + h + 0.16, z, roof)
    k = max(2, int(L / 1.2))
    for i in range(k + 1):
        for s in (-1, 1):
            blk(par, 0.06, h, 0.05, x0 + 0.05 + (L - 0.1) * i / k, y + 0.16, z + s * (w * 0.5 - 0.015), roof)
    for i in range(k - 1):
        for s in (-1, 1):
            window(par, x0 + L * (i + 1) / k + 0.3, y + 1.15, z + s * (w * 0.5 - 0.01), 0.7, 0.7, roof, M['glass'])
    door(par, x1 - 0.01, y + 0.2, z - w * 0.22, 0.85, 2.0, roof, M['hut-door'], yaw=math.pi / 2)
    window(par, x1 - 0.01, y + 1.15, z + w * 0.2, 0.9, 0.75, roof, M['glass'], yaw=math.pi / 2)
    blk(par, 0.7, 0.5, 0.45, x0 + 0.9, y + h + 0.28, z, M['frame'])


def kamiokande(M):
    st = empty('stage_kamiokande', (0, 0, 0))
    front = empty('door_kamiokande_front', (0, 0, 0), st)
    steel, black, frame = M['tank'], M['black-sheet'], M['frame']
    f0, f1 = K_FRONT
    sectors = ((st, f1, f0 + TAU, 34), (front, f0, f1, 14))
    for node, a0, a1, seg in sectors:
        # The tank wall, its welded plates in staggered courses, and three stiffening rings.
        rev(node, [(K_TANK, K_BOT), (K_TANK + 0.012, K_BOT), (K_TANK + 0.012, K_TOP), (K_TANK, K_TOP)], steel, seg=seg * 3, a0=a0, a1=a1, loop=True, sm=30)
        course = (K_TOP - K_BOT) / 10
        for i in range(11):
            y = K_BOT + course * i
            tall = i in (0, 10)
            hoop(node, K_TANK + 0.012, y - (0 if i == 0 else 0.03 if not tall else 0.16), 0.03 if not tall else 0.10, 0.05 if not tall else 0.16, steel if not tall else frame, seg=seg * 3, a0=a0, a1=a1)
            if i < 10:
                for k in range(8):
                    a = TAU * (k + (0.5 if i % 2 else 0.0)) / 8 + rad(7.5)
                    a = a0 + (a - a0) % TAU
                    if a0 + 0.02 < a < a1 - 0.02:
                        beam(node, on(K_TANK + 0.02, a, y + 0.03), on(K_TANK + 0.02, a, y + course - 0.03), 0.05, steel, d=0.03, up=(math.cos(a), 0, math.sin(a)))
        # Black epoxy, then the black sheet the tubes look out of, then its frame.
        rev(node, [(K_TANK - 0.008, K_BOT + 0.05), (K_TANK - 0.008, K_TOP - 0.03)], black, seg=seg * 2, a0=a0, a1=a1, flip=True)
        rev(node, [(K_R + 0.03, -K_H - 0.03), (K_R + 0.045, -K_H - 0.03), (K_R + 0.045, K_H + 0.03), (K_R + 0.03, K_H + 0.03)], black, seg=seg, a0=a0, a1=a1, loop=True)
        n = round((a1 - a0) / TAU * K_COLS)
        for k in range(n + 1):
            a = a0 + (a1 - a0) * k / n
            a += 0.0035 if k == 0 else -0.0035 if k == n else 0.0
            u = (math.cos(a), 0, math.sin(a))
            beam(node, on(K_R + 0.015, a, -K_H), on(K_R + 0.015, a, K_H), 0.055, frame, d=0.03, up=u)
            beam(node, on(K_R + 0.33, a, -K_H), on(K_R + 0.33, a, K_H), 0.07, frame, d=0.10, up=u)
        for i in range(K_ROWS + 1):
            y = i - 6.5
            hoop(node, K_R + 0.002, y - 0.0275, 0.028, 0.055, frame, seg=seg, a0=a0, a1=a1, sm=5)
            hoop(node, K_R + 0.28, y - 0.035, 0.09, 0.07, frame, seg=seg, a0=a0, a1=a1, sm=5)
            for k in range(0, n + 1, 2):
                a = a0 + (a1 - a0) * k / n + (0.006 if k == 0 else -0.006 if k == n else 0)
                beam(node, on(K_R + 0.05, a, y), on(K_TANK - 0.01, a, y), 0.05, frame)

    # Floor and roof of the inner volume: a square 0.965 m grid of bars on black sheet.
    for s in (-1, 1):
        y = s * (K_H + 0.03)
        lo, hi = sorted((y, y + s * 0.02))
        rev(st, [(0, lo), (K_R + 0.03, lo), (K_R + 0.03, hi), (0, hi)], black, seg=96)
        for i in range(-8, 9):
            for turn in (0, 1):
                c = (i + (0.5 if turn == 0 else 0.0)) * K_END_PITCH
                if abs(c) > K_R - 0.2:
                    continue
                half = math.sqrt((K_R - 0.01) ** 2 - c * c)
                p, q = ((c, y - s * 0.015, -half), (c, y - s * 0.015, half)) if turn == 0 else ((-half, y - s * 0.017, c), (half, y - s * 0.017, c))
                beam(st, p, q, 0.055, frame, d=0.03)
                yy = y + s * 0.42
                beam(st, (p[0], yy, p[2]), (q[0], yy, q[2]), 0.09, frame, d=0.14)
    # Legs carrying the lower grid, and the trusses under the deck that hold the upper one.
    for i in range(-3, 4):
        for j in range(-3, 4):
            if math.hypot(i, j) * 2.1 < K_R - 0.3:
                beam(st, (i * 2.1, K_BOT, j * 2.1), (i * 2.1, -K_H - 0.4, j * 2.1), 0.12, frame)
    lo, hi = K_H + 0.50, K_TOP - 0.02
    for i in range(-3, 4):
        c = i * 2.2
        half = math.sqrt((K_TANK - 0.05) ** 2 - c * c)
        for turn in (0, 1):
            pt = (lambda t, y: (t, y, c)) if turn == 0 else (lambda t, y: (c, y, t))
            beam(st, pt(-half, lo), pt(half, lo), 0.10, frame)
            beam(st, pt(-half, hi - 0.06), pt(half, hi - 0.06), 0.12, frame)
            m = max(2, 2 * round(half / 1.1))
            for k in range(m):
                a, b = -half + 2 * half * k / m, -half + 2 * half * (k + 1) / m
                beam(st, pt(a, lo if k % 2 else hi), pt(b, hi if k % 2 else lo), 0.07, frame)

    # The anticounter's 123 tubes: 75 look out from the wall into the annulus, 24 at each end.
    for i in range(5):
        for k in range(15):
            a = TAU * (k + (0.5 if i % 2 else 0.0)) / 15 + 0.02
            y = K_BOT + 1.6 + i * 3.1
            node = front if f0 < a % TAU < f1 else st
            p = on(K_TANK + 0.50, a, y)
            f = _facing(node, p, (math.cos(a), 0, math.sin(a)))
            pmt20_lod_mesh(f, M)
            hoop(f, 0.255, -0.03, 0.03, 0.06, frame, seg=12)
            for q in range(3):
                t = TAU * q / 3
                beam(f, on(0.265, t, 0.0), on(0.265, t, -0.485), 0.035, frame)
            tube(node, [on(K_TANK + 0.05, a + 0.03, y), on(K_TANK + 0.05, a + 0.035, y + 0.5), on(K_TANK + 0.05, a + 0.035, K_TOP - 0.1)], 0.018, M['cable'], seg=4)
    for s, y in ((-1, -K_H - 0.62), (1, K_H + 0.62)):
        for r, m in ((2.6, 8), (6.0, 16)):
            for k in range(m):
                a = TAU * (k + 0.5) / m
                pmt20_lod_mesh(_facing(st, on(r, a, y), (0, s, 0)), M)

    # THE DECK: chequer plate on the trusses, cable penetrations, trays, a railing.
    dk = K_TOP + 0.06
    rev(st, [(0, K_TOP), (K_TANK + 0.25, K_TOP), (K_TANK + 0.25, dk), (0, dk)], M['deck'], seg=96)
    hoop(st, K_TANK + 0.14, dk, 0.05, 0.12, M['hazard'], seg=96)
    for i in range(-3, 4):
        c = i * 2.2
        half = math.sqrt(K_TANK ** 2 - c * c)
        for p, q in (((c, dk, -half), (c, dk, half)), ((-half, dk, c), (half, dk, c))):
            beam(st, p, q, 0.06, M['frame'], d=0.03)
    gate = 0.30
    posts = [on(K_TANK + 0.16, math.pi + gate + (TAU - 2 * gate) * i / 40, dk) for i in range(41)]
    railing(st, posts, M['rail'], gap=1.3)
    # Cables come up through sleeves in rows and run in trays to the hut on the east side.
    for i in range(-3, 4):
        z = i * 1.95
        half = math.sqrt((K_TANK - 0.7) ** 2 - z * z)
        beam(st, (-half, dk + 0.30, z), (half, dk + 0.30, z), 0.34, M['frame'], d=0.03)
        for e in (-0.17, 0.17):
            beam(st, (-half, dk + 0.35, z + e), (half, dk + 0.35, z + e), 0.02, M['frame'], d=0.12)
        for e in range(4):
            tube(st, [(-half + 0.1, dk + 0.36, z - 0.10 + e * 0.065), (half * 0.3, dk + 0.365, z - 0.09 + e * 0.062), (half - 0.3 * e, dk + 0.36, z - 0.10 + e * 0.065)], 0.028, M['cable'] if e % 2 else M['cable-grey'], seg=5)
        m = max(2, int(half * 2 / 1.0))
        for k in range(m + 1):
            x = -half + 0.15 + (2 * half - 0.3) * k / m
            beam(st, (x, dk, z), (x, dk + 0.29, z), 0.04, M['frame'])
            if math.hypot(x, z - 0.48) < 0.75:
                continue                       # the calibration port and its hoist stand here
            cyl(st, (x, dk, z + 0.42), (x, dk + 0.22, z + 0.42), 0.075, M['pipe'], seg=10)
            tube(st, [(x, dk + 0.18, z + 0.42), (x, dk + 0.42, z + 0.40), (x - 0.06, dk + 0.46, z + 0.24), (x - 0.12, dk + 0.40, z + 0.1)], 0.022, M['cable'], seg=5)
    trunk = -K_TANK + 0.55
    beam(st, (trunk, dk + 0.52, -5.2), (trunk, dk + 0.52, 5.2), 0.50, M['frame'], d=0.04)
    for e in (-0.25, 0.25):
        beam(st, (trunk + e, dk + 0.60, -5.2), (trunk + e, dk + 0.60, 5.2), 0.02, M['frame'], d=0.18)
    for e in range(6):
        tube(st, [(trunk - 0.18 + e * 0.07, dk + 0.60, -5.0), (trunk - 0.18 + e * 0.07, dk + 0.62, 0), (trunk - 0.18 + e * 0.07, dk + 0.60, 5.0)], 0.032, M['cable'] if e % 2 else M['cable-grey'], seg=5)
    for z in (-1.2, 1.2):
        # Two trays climb from the deck to the hut's floor and roof.
        pts = [(trunk, dk + 0.75, z), (-9.4, 11.2, z), (-13.55, 11.55, z)]
        for p, q in zip(pts, pts[1:]):
            beam(st, p, q, 0.42, M['frame'], d=0.03)
        for e in range(5):
            tube(st, [(x, y + 0.05, zz - 0.14 + e * 0.07) for x, y, zz in pts], 0.032, M['cable'] if e % 2 else M['cable-grey'], seg=5)
    # The bridge to the tunnel: a short stair up 1.1 m, since the hut's floor is above the rim.
    blk(st, 1.5, 0.05, 1.5, -9.25, 9.02, 0, M['deck'])
    stairs(st, (-7.55, dk, 0), (-8.5, 9.04, 0), 1.1, M['rail'], side=(0, 0, 1))
    for s in (-1, 1):
        railing(st, [(-8.55, 9.05, s * 0.74), (-9.95, 9.05, s * 0.74)], M['rail'], gap=0.8)
        beam(st, (-8.55, 9.0, s * 0.6), (-8.0, K_TOP - 0.3, s * 0.6), 0.09, M['frame'])
    # The calibration port at the centre with its tripod hoist, and four lamps.
    rev(st, [(0.30, dk), (0.42, dk), (0.42, dk + 0.45), (0.50, dk + 0.45), (0.50, dk + 0.52), (0, dk + 0.52)], M['pipe'], z=0.9, seg=24)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        beam(st, (0.95 * math.cos(a), dk, 0.9 + 0.95 * math.sin(a)), (0.12 * math.cos(a), dk + 2.9, 0.9 + 0.12 * math.sin(a)), 0.08, M['hazard'])
    blk(st, 0.34, 0.42, 0.26, 0, dk + 2.42, 0.9, M['hazard'])
    cyl(st, (0, dk + 0.7, 0.9), (0, dk + 2.45, 0.9), 0.012, M['frame'], seg=5)
    for k in range(6):
        a = TAU * (k + 0.5) / 6
        x, _, z = on(K_TANK - 0.1, a)
        beam(st, (x, dk, z), (x, dk + 3.0, z), 0.07, M['rail'])
        blk(st, 1.25, 0.09, 0.22, x * 0.965, dk + 2.97, z * 0.965, M['frame'], yaw=-a + math.pi / 2)
        blk(st, 1.15, 0.05, 0.14, x * 0.965, dk + 2.92, z * 0.965, M['lamp'], yaw=-a + math.pi / 2)
    # THE ELECTRONICS HUT in the upper tunnel.
    _hut(st, M, -24.0, -13.5, 9.06, 2.9, 2.6, M['hut'], M['pipe'])
    for i in range(5):
        blk(st, 1.0, 0.09, 0.2, -11.5 - i * 4.4, 13.0 if i == 0 else 12.6, 0, M['frame'])
        blk(st, 0.9, 0.04, 0.12, -11.5 - i * 4.4, 12.96 if i == 0 else 12.56, 0, M['lamp'])
    blk(st, 0.7, 1.7, 0.6, -11.6, 9.06, 1.45, M['hut-door'])
    # THE WATER PLANT in the lower tunnel, behind the bulkhead that holds back the annulus.
    by = K_BOT + 0.12
    extrude(at(st, 0, K_BOT, 0), [(-2.35, 0), (2.35, 0), (2.35, 3.2), (1.2, 4.2), (-1.2, 4.2), (-2.35, 3.2)], -10.2, -9.55, M['concrete'], plane='zy')
    _hut(st, M, -28.0, -22.5, by, 2.3, 2.3, M['hut'], M['pipe'])
    for i, (x, r, h, mat) in enumerate(((-12.2, 0.55, 2.1, 'tank'), (-13.9, 0.55, 2.1, 'tank'), (-15.5, 0.36, 1.9, 'pipe'), (-16.6, 0.36, 1.9, 'pipe'), (-18.3, 0.62, 2.3, 'tank'), (-20.4, 0.30, 1.6, 'pipe'))):
        rev(st, [(0, 0.22), (r * 0.6, 0.24), (r, 0.42), (r, h - 0.25), (r * 0.6, h - 0.05), (0, h)], M[mat], x=x, y=by, z=0.95, seg=20, sm=60)
        for k in range(3):
            a = TAU * k / 3
            beam(st, (x + r * 0.8 * math.cos(a), by, 0.95 + r * 0.8 * math.sin(a)), (x + r * 0.8 * math.cos(a), by + 0.5, 0.95 + r * 0.8 * math.sin(a)), 0.06, M['frame'])
        tube(st, [(x, by + h - 0.02, 0.95), (x, by + h + 0.18, 0.95), (x, by + h + 0.25, 0.7), (x, by + 2.65, 0.15)], 0.05, M['pipe'], seg=8)
    for z, r in ((0.15, 0.09), (-0.15, 0.09)):
        tube(st, [(-21.0, by + 2.68, z), (-9.4, by + 2.68, z), (-8.9, by + 2.68, z), (-8.75, by + 2.5, z), (-8.75, by + 0.7, z), (-8.6, by + 0.55, z), (-K_TANK, by + 0.55, z)], r, M['pipe'], seg=10)
    for x in (-13.0, -16.0, -19.2):
        blk(st, 0.9, 0.12, 0.5, x, by, -0.95, M['frame'])
        cyl(st, (x - 0.35, by + 0.34, -0.95), (x + 0.1, by + 0.34, -0.95), 0.17, M['pipe'], seg=12)
        cyl(st, (x + 0.1, by + 0.34, -0.95), (x + 0.36, by + 0.34, -0.95), 0.22, M['hut-door'], seg=12)
        tube(st, [(x + 0.25, by + 0.5, -0.95), (x + 0.25, by + 1.4, -0.95), (x + 0.25, by + 2.55, -0.25)], 0.045, M['pipe'], seg=8)
    kamiokande_rock(M, st)


# IMB-3
I_X, I_Y, I_Z = 16.9 / 2, 17.8 / 2, 22.8 / 2        # half sizes of the box the tubes stand on
I_NX, I_NY, I_NZ = 16, 16, 24
I_PX, I_PZ = 9.15, 12.2                              # the pool: 60 × 80 ft
I_FLOOR, I_DECK = -10.4, 11.4                        # 70 ft of water, then freeboard


def imb_layout():
    """(position, inward normal) of the 2048 tubes, plate centres."""
    x = [(i - 7.5) * 2 * I_X / I_NX for i in range(I_NX)]
    y = [(i - 7.5) * 2 * I_Y / I_NY for i in range(I_NY)]
    z = [(i - 11.5) * 2 * I_Z / I_NZ for i in range(I_NZ)]
    out = []
    for s in (-1, 1):
        out += [((s * I_X, b, c), (-s, 0, 0)) for b in y for c in z]
        out += [((a, s * I_Y, c), (0, -s, 0)) for a in x for c in z]
        out += [((a, b, s * I_Z), (0, 0, -s)) for a in x for b in y]
    return out


_PMT8 = [(0.0, -0.225), (0.040, -0.225), (0.040, -0.120), (0.044, -0.095), (0.062, -0.075), (0.086, -0.050), (0.099, -0.020), (0.101, 0.0)]


def _pmt8_front(n):
    return [(0.101 * math.cos(math.pi / 2 * i / n), 0.090 * math.sin(math.pi / 2 * i / n)) for i in range(n)] + [(0.0, 0.090)]


def pmt8(M):
    st = empty('stage_pmt8', (0, 0, 0))
    seg = 24
    # Opaque, unlike the 20-inch: a clear bulb inside a clear plate would sort wrongly.
    rev(st, _pmt8_front(6), M['pmt-gold-far'], seg=seg, sm=60)
    rev(st, _PMT8[2:], M['pmt-silver'], seg=seg, sm=60)
    # The black base housing with its lid and cable.
    rev(st, [(0, -0.270), (0.050, -0.270), (0.060, -0.262), (0.060, -0.092), (0.045, -0.092)], M['pvc-black'], seg=20, sm=30)
    hoop(st, 0.060, -0.140, 0.008, 0.020, M['frame'], seg=20)
    tube(st, [(0, -0.265, 0), (0, -0.30, 0), (0.03, -0.33, 0), (0.12, -0.34, 0)], 0.007, M['cable'], seg=5)
    # The 60 cm wavelength-shifter plate, open at the centre where it meets the glass.
    n, r, h, t = 32, 0.104, 0.30, 0.0065
    verts, faces, edge = [], [], []
    for y in (-t, t):
        for k in range(n):
            a = TAU * k / n
            c, s = math.cos(a), math.sin(a)
            verts.append((r * c, y, r * s))
            q = h / max(abs(c), abs(s))
            verts.append((q * c, y, q * s))
    for k in range(n):
        a, b = 2 * k, 2 * ((k + 1) % n)
        faces += [(2 * n + a, 2 * n + b, 2 * n + b + 1, 2 * n + a + 1), (a, a + 1, b + 1, b), (a, b, 2 * n + b, 2 * n + a)]
        edge.append((a + 1, 2 * n + a + 1, 2 * n + b + 1, b + 1))
    add(st, M['wls'], verts, [tuple(reversed(f)) for f in faces], 20)
    # The shifted light leaves by the edges: a bright lip round the square.
    for s in (-1, 1):
        beam(st, (s * (h + 0.003), 0, -h - 0.006), (s * (h + 0.003), 0, h + 0.006), 0.006, M['wls-edge'], d=0.014)
        beam(st, (-h, 0, s * (h + 0.003)), (h, 0, s * (h + 0.003)), 0.006, M['wls-edge'], d=0.014)
    # Four standoffs tie the plate to the housing; corner clips take the nylon lines.
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        beam(st, on(0.062, a, -0.115), on(0.19, a, -0.010), 0.012, M['pvc-black'])
        blk(st, 0.030, 0.030, 0.030, *on(0.40, a, -0.015), M['pvc-black'])


def pmt8_lod(M):
    st = empty('stage_pmt8_lod', (0, 0, 0))
    rev(st, _pmt8_front(3), M['pmt-gold-far'], seg=10, sm=60)
    rev(st, [(0, -0.27), (0.060, -0.27), (0.060, -0.10), (0.101, 0.0)], M['pvc-black'], seg=8, sm=60)
    blk(st, 0.60, 0.013, 0.60, 0, -0.0065, 0, M['wls'])


def imb_rock(M, st):
    rock = empty('rock_imb', (0, 0, 0), st)
    front = empty('rock_imb_front', (0, 0, 0), rock)
    bx, bz = I_PX + 0.75, I_PZ + 0.75         # the mined pool, liner and backing inside it
    hx, z0, z1 = I_PX + 2.0, -20.0, I_PZ + 2.0
    roof = I_DECK + 5.8
    amp = 0.22

    # Dark partings between the beds of salt: foot and thickness, invented.
    beds = ((-12.6, 0.30), (-10.9, 0.16), (-8.3, 0.45), (-5.6, 0.18), (-4.9, 0.12), (-1.8, 0.36), (1.4, 0.16),
            (3.0, 0.30), (3.8, 0.12), (6.9, 0.40), (9.6, 0.18), (12.1, 0.28), (13.9, 0.28), (15.7, 0.30), (18.4, 0.26))

    def dark_bed(y):
        return any(a <= y < a + t for a, t in beds)

    def salt(p):
        return M['salt-band' if dark_bed(p.y) else 'salt']

    def face(node, o, u, v, nrm, nu, nv, keep=None, a=amp, mat=salt, inward=True):
        o, u, v = Vector(o), Vector(u), Vector(v)
        # The noise fades to nothing at a face's edges so neighbours meet.
        def pos(s, t):
            fade = min(1.0, 8 * min(s, 1 - s, t, 1 - t) + 0.02)
            return tuple(o + u * s + v * t), tuple(Vector(nrm) * fade)
        flip = u.cross(v).dot(Vector(nrm)) > 0
        rock_grid(node, mat, nu, nv, pos, a, keep=keep, scale=0.35, seed=2.0, inward=flip == inward)

    deck = I_DECK - 0.1
    fl = I_FLOOR - 0.6
    for s, node in ((-1, rock), (1, front)):
        face(node, (s * bx, fl, -bz), (0, 0, 2 * bz), (0, deck - fl, 0), (s, 0, 0), 26, 22)
        face(node, (s * hx, deck, z0), (0, 0, z1 - z0), (0, roof - deck, 0), (s, 0, 0), 60, 22)
        face(node, (s * bx, deck, z0), (0, 0, z1 - z0), (s * (hx - bx), 0, 0), (0, -1, 0), 36, 2, a=0.02)
    half = (((-hx, 0.0), rock), ((0.0, hx), front))
    for (xa, xb), node in half:
        face(node, (xa, roof, z0), (0, 0, z1 - z0), (xb - xa, 0, 0), (0, 1, 0), 48, 16, mat=M['salt'])
        x0, x1 = max(xa, -bx), min(xb, bx)
        for s in (-1, 1):
            face(node, (x0, fl, s * bz), (x1 - x0, 0, 0), (0, deck - fl, 0), (0, 0, s), 10, 22)
        face(node, (x0, deck, -bz), (x1 - x0, 0, 0), (0, 0, z0 + bz), (0, -1, 0), 10, 7, a=0.02)
        face(node, (x0, deck, bz), (x1 - x0, 0, 0), (0, 0, z1 - bz), (0, -1, 0), 10, 2, a=0.02)
        face(node, (xa, deck, z1), (xb - xa, 0, 0), (0, roof - deck, 0), (0, 0, 1), 18, 22)
        face(node, (xa, deck, z0), (xb - xa, 0, 0), (0, roof - deck, 0), (0, 0, -1), 22, 24, keep=lambda p: not (abs(p.x) < 3.0 and p.y < deck + 4.4))
        # The outer block, and the sawn section where the two halves part.
        w, lo, hi = hx + 2.6, fl - 2.2, roof + 2.6
        za, zb = z0 - 0.02, z1 + 2.6
        sx = -1 if node is rock else 1
        face(node, (sx * w, lo, za), (0, 0, zb - za), (0, hi - lo, 0), (sx, 0, 0), 22, 18, a=0.7, mat=M['salt-far'], inward=False)
        face(node, (min(0, sx * w), hi, za), (w, 0, 0), (0, 0, zb - za), (0, 1, 0), 9, 22, a=0.7, mat=M['salt-far'], inward=False)
        face(node, (min(0, sx * w), lo, zb), (w, 0, 0), (0, hi - lo, 0), (0, 0, 1), 9, 18, a=0.7, mat=M['salt-far'], inward=False)
        e = -0.01 if node is rock else 0.01
        parts = ((lo, fl, za, zb), (fl, deck, za, -bz), (fl, deck, bz, zb), (deck, roof, z1, zb), (roof, hi, za, zb))
        for y0, y1, zc, zd in parts:
            cuts = [y0] + [y for a, t in beds for y in (a, a + t) if y0 < y < y1] + [y1]
            for ya, yb in zip(cuts, cuts[1:]):
                q = [(e, ya, zc), (e, yb, zc), (e, yb, zd), (e, ya, zd)]
                add(node, M['salt-band' if dark_bed((ya + yb) / 2) else 'salt-cut'], q, [(0, 1, 2, 3) if node is front else (3, 2, 1, 0)], 20)
        # Rock bolts in rows across the roof and down the hall, with bright square plates.
        for i in range(12):
            for j in range(5):
                x, z = sx * (1.1 + j * 2.1), z0 + 1.4 + i * (z1 - z0 - 2.4) / 11
                blk(node, 0.2, 0.03, 0.2, x, roof - 0.16, z, M['frame'])
            for j in range(3):
                blk(node, 0.03, 0.2, 0.2, sx * (hx - 0.13), deck + 1.4 + j * 1.6, z0 + 1.4 + i * (z1 - z0 - 2.4) / 11, M['frame'])
        for z in (-13.0, -5.0, 3.0, 11.0):
            blk(node, hx - 0.1, 0.2, 0.2, sx * hx * 0.5, roof - 0.42, z, M['frame'])
    # The tunnel back to the mine.
    ln = 16.0
    for s in (-1, 1):
        face(rock, (s * 3.0, deck, z0), (0, 0, -ln), (0, 4.4, 0), (s, 0, 0), 26, 16)
    face(rock, (-3.0, deck + 4.4, z0), (0, 0, -ln), (6.0, 0, 0), (0, 1, 0), 20, 8, mat=M['salt'])
    face(rock, (-3.0, deck, z0), (0, 0, -ln), (6.0, 0, 0), (0, -1, 0), 14, 6, a=0.02, mat=M['salt'])
    face(rock, (-3.0, deck, z0 - ln), (6.0, 0, 0), (0, 4.4, 0), (0, 0, -1), 4, 4, mat=M['salt-far'])


def imb(M):
    st = empty('stage_imb', (0, 0, 0))
    front = empty('door_imb_front', (0, 0, 0), st)
    black, frame, line = M['black-sheet'], M['frame'], M['nylon']
    top = I_DECK - 0.35
    # THE POOL: double black liner with welded seams, light concrete poured behind it.
    for s, node in ((-1, st), (1, front)):
        blk(node, 0.05, top - I_FLOOR, 2 * I_PZ, s * (I_PX + 0.025), I_FLOOR, 0, black)
        blk(node, 0.55, top - I_FLOOR, 2 * I_PZ, s * (I_PX + 0.33), I_FLOOR, 0, M['concrete'])
        for i in range(12):
            z = (i - 5.5) * 2.2
            beam(node, (s * (I_PX - 0.012), I_FLOOR + 0.05, z), (s * (I_PX - 0.012), top - 0.05, z), 0.024, M['liner-seam'], d=0.09, up=(0, 0, 1))
        blk(node, 0.24, 0.10, 2 * I_PZ, s * (I_PX + 0.10), top, 0, frame)
        # The backing went up in lifts, one for each stage of filling.
        for i in range(1, 9):
            blk(node, 0.03, 0.06, 2 * I_PZ, s * (I_PX + 0.615), I_FLOOR + i * 2.4, 0, M['concrete-line'])
        for i in range(I_NZ):
            z = (i - 11.5) * 2 * I_Z / I_NZ
            for e in (-0.27, 0.27):
                beam(node, (s * (I_X + 0.03), I_FLOOR + 0.12, z + e), (s * (I_X + 0.03), I_DECK - 0.3, z + e), 0.012, line)
            tube(node, [(s * (I_X + 0.34), -I_Y, z + 0.08), (s * (I_X + 0.36), 0, z + 0.10), (s * (I_X + 0.34), I_DECK - 0.4, z + 0.08)], 0.022, M['cable'], seg=4)
        beam(node, (s * (I_X + 0.03), I_FLOOR + 0.08, -I_Z), (s * (I_X + 0.03), I_FLOOR + 0.08, I_Z), 0.10, frame)
    for s in (-1, 1):
        blk(st, 2 * I_PX, top - I_FLOOR, 0.05, 0, I_FLOOR, s * (I_PZ + 0.025), black)
        blk(st, 2 * I_PX + 1.2, top - I_FLOOR, 0.55, 0, I_FLOOR, s * (I_PZ + 0.33), M['concrete'])
        blk(st, 2 * I_PX, 0.10, 0.24, 0, top, s * (I_PZ + 0.10), frame)
        for i in range(8):
            x = (i - 3.5) * 2.2
            beam(st, (x, I_FLOOR + 0.05, s * (I_PZ - 0.012)), (x, top - 0.05, s * (I_PZ - 0.012)), 0.024, M['liner-seam'], d=0.09, up=(1, 0, 0))
        for i in range(I_NX):
            x = (i - 7.5) * 2 * I_X / I_NX
            for e in (-0.27, 0.27):
                beam(st, (x + e, I_FLOOR + 0.12, s * (I_Z + 0.03)), (x + e, I_DECK - 0.3, s * (I_Z + 0.03)), 0.012, line)
            tube(st, [(x + 0.08, -I_Y, s * (I_Z + 0.34)), (x + 0.10, 0, s * (I_Z + 0.36)), (x + 0.08, I_DECK - 0.4, s * (I_Z + 0.34))], 0.022, M['cable'], seg=4)
        beam(st, (-I_X, I_FLOOR + 0.08, s * (I_Z + 0.03)), (I_X, I_FLOOR + 0.08, s * (I_Z + 0.03)), 0.10, frame)
    blk(st, 2 * I_PX + 1.2, 0.5, 2 * I_PZ + 1.2, 0, I_FLOOR - 0.5, 0, M['concrete'])
    blk(st, 2 * I_PX, 0.04, 2 * I_PZ, 0, I_FLOOR, 0, black)
    # Floor and roof tubes sit on taut lines along x, one pair to a row.
    for s in (-1, 1):
        for i in range(I_NZ):
            z = (i - 11.5) * 2 * I_Z / I_NZ
            for e in (-0.27, 0.27):
                beam(st, (-I_PX + 0.05, s * (I_Y + 0.03), z + e), (I_PX - 0.05, s * (I_Y + 0.03), z + e), 0.012, line)
                if s > 0:
                    for x in (-6.3, -2.1, 2.1, 6.3):
                        beam(st, (x, I_Y + 0.03, z + e), (x, I_DECK - 0.3, z + e), 0.010, line)
            tube(st, [(-I_PX + 0.1, s * (I_Y + 0.34), z + 0.08), (I_PX - 0.1, s * (I_Y + 0.34), z + 0.08)], 0.022, M['cable'], seg=4)
    for x in (-6.3, -2.1, 2.1, 6.3):
        beam(st, (x, I_FLOOR + 0.04, -I_Z - 0.4), (x, I_FLOOR + 0.04, I_Z + 0.4), 0.10, frame)
        for i in range(0, I_NZ, 3):
            z = (i - 11.5) * 2 * I_Z / I_NZ
            beam(st, (x, I_FLOOR + 0.05, z), (x, -I_Y - 0.04, z), 0.05, frame)

    # THE DECK: beams across the pool that carry the lines, a catwalk round it and one along
    # the middle.
    y = I_DECK
    for i in range(13):
        ibeam(st, (-I_PX - 1.6, y - 0.18, (i - 6) * 1.9), (I_PX + 1.6, y - 0.18, (i - 6) * 1.9), 0.34, 0.17, frame)
    for x in (-8.7, -6.3, -2.1, 2.1, 6.3, 8.7):
        beam(st, (x, y - 0.40, -I_PZ + 0.1), (x, y - 0.40, I_PZ - 0.1), 0.10, frame)
    walks = [(-I_PX - 0.35, 1.5, 0, 2 * I_PZ + 3.0), (I_PX + 0.35, 1.5, 0, 2 * I_PZ + 3.0), (0, 1.3, 0, 2 * I_PZ + 0.8)]
    for x, w, z, d in walks:
        blk(st, w, 0.05, d, x, y, z, M['deck'])
    for s in (-1, 1):
        blk(st, 2 * I_PX - 0.85, 0.05, 1.5, 0, y + 0.002, s * (I_PZ + 0.75), M['deck'])
    rx, rz = I_PX - 0.38, I_PZ + 0.02
    for s in (-1, 1):
        railing(st, [(s * rx, y + 0.05, -rz), (s * rx, y + 0.05, rz)], M['rail'], gap=1.7)
        for t in (-1, 1):
            railing(st, [(t * 0.68, y + 0.05, s * rz), (t * rx, y + 0.05, s * rz)], M['rail'], gap=1.7)
            railing(st, [(t * 0.62, y + 0.05, -rz), (t * 0.62, y + 0.05, rz)], M['rail'], gap=1.7) if s > 0 else None
    # Cable trays along both catwalks gather the lines' cables, climb at the end wall and
    # run over to the tunnel and the cabin.
    def tray(pts, cables=6):
        for p, q in zip(pts, pts[1:]):
            beam(st, p, q, 0.5, frame, d=0.03)
        for c in range(cables):
            o = -0.19 + c * 0.075
            along = [Vector(q) - Vector(p) for p, q in zip(pts, pts[1:])]
            path = []
            for k, p in enumerate(pts):
                t = (along[max(0, k - 1)].normalized() + along[min(k, len(along) - 1)].normalized()).normalized()
                side = Vector((0, 1, 0)).cross(t).normalized()
                path.append(tuple(Vector(p) + side * o + Vector((0, 0.05, 0))))
            tube(st, path, 0.034, M['cable'] if c % 2 else M['cable-grey'], seg=5)

    for s in (-1, 1):
        x = s * (I_PX + 0.80)
        tray([(x, y + 0.45, I_PZ + 0.8), (x, y + 0.45, -16.8), (x, y + 3.35, -18.6), (x, y + 3.35, -19.3), (s * 2.55, y + 3.35, -19.35), (s * 2.55, y + 3.35, -26.0)])
        for i in range(11):
            z = I_PZ + 0.5 - i * 2.85
            for e in (-0.22, 0.22):
                beam(st, (x + e, y - 0.05, z), (x + e, y + 0.44, z), 0.045, frame)
        for hx_, hz_ in ((x, -18.9), (x * 0.62, -19.33), (s * 2.55, -19.6), (s * 2.55, -22.6), (s * 2.55, -25.7)):
            top_y = y + (5.6 if hz_ > -20 else 4.2)
            for e in (-0.22, 0.22):
                p = (hx_ + e, y + 3.33, hz_) if abs(hx_) < 9 and hz_ < -19.5 else (hx_, y + 3.33, hz_ + e)
                beam(front if s > 0 else st, p, (p[0], top_y, p[2]), 0.018, frame)
        for i in range(I_NZ):
            z = (i - 11.5) * 2 * I_Z / I_NZ + 0.1
            tube(st, [(s * (I_X + 0.34), y - 0.42, z), (s * (I_X + 0.45), y + 0.10, z), (x - s * 0.36, y + 0.42, z), (x - s * 0.20, y + 0.54, z)], 0.02, M['cable'], seg=4)
    # Racks and the counting-room cabin at the tunnel end; filter vessels opposite.
    _hut(at(st, 0, 0, 0, ry=-math.pi / 2), M, -34.0, -25.0, y + 0.02, 2.8, 2.6, M['hut'], M['pipe'], z=1.3)
    for i in range(6):
        fx = -8.0 + i * 0.95
        rev(st, [(0, 0.2), (0.24, 0.25), (0.3, 0.45), (0.3, 1.75), (0.2, 1.95), (0, 2.0)], M['tank' if i % 2 else 'pipe'], x=fx, y=y - 0.1, z=-18.6, seg=16, sm=60)
        for k in (-1, 1):
            beam(st, (fx + k * 0.2, y - 0.1, -18.6), (fx + k * 0.2, y + 0.25, -18.6), 0.05, frame)
        tube(st, [(fx, y + 1.88, -18.6), (fx, y + 2.08, -18.6), (fx, y + 2.1, -18.35)], 0.04, M['pipe'], seg=7)
    tube(st, [(-8.4, y + 2.1, -18.3), (-2.4, y + 2.1, -18.3), (-1.9, y + 1.9, -18.0), (-1.9, y + 0.35, -17.0), (-1.9, y + 0.2, -13.0), (-1.9, y - 0.2, -12.0), (-1.9, y - 2.4, -11.9)], 0.07, M['pipe'], seg=9)
    for i in range(7):
        x = 3.4 + i * 0.72
        blk(st, 0.62, 2.0, 0.75, x, y - 0.1, -18.8, M['hut-door'])
        blk(st, 0.52, 1.8, 0.03, x, y, -18.42, M['pvc-black'])
        for k in range(5):
            blk(st, 0.48, 0.05, 0.03, x, y + 0.2 + k * 0.34, -18.40, M['cable-grey'])
    # The end of the hall has a poured floor of its own, which outlives the cutaway.
    blk(st, 2 * I_PX + 3.9, 0.36, 7.2, 0, I_DECK - 0.40, -16.4, M['concrete'])
    for x in (-5.2, 5.2):
        for z in (-15.0, -7.5, 0.0, 7.5):
            node = front if x > 0 else st
            blk(node, 0.24, 0.09, 1.3, x, y + 5.0, z, frame)
            blk(node, 0.16, 0.05, 1.2, x, y + 4.95, z, M['lamp'])
            for e in (-0.5, 0.5):
                beam(node, (x, y + 5.09, z + e), (x, y + 5.65, z + e), 0.015, frame)
    imb_rock(M, st)


# LAS CAMPANAS
def polar_mount(st, name, x, y, z):
    """The fixed tilt and its two pivots, whose local +Y is the south celestial pole."""
    mount = empty(f'mount_{name}_polar', P(x, y, z), st)
    mount.rotation_euler = (-rad(90 + LATITUDE), 0, 0)
    ha = empty(f'door_{name}_ha', (0, 0, 0), mount)
    dec = empty(f'door_{name}_dec', (0, 0, 0), ha)
    return at(st, x, y, z, rx=-rad(90 + LATITUDE)), ha, dec


def lco_astrograph(M):
    st = empty('stage_lco_astrograph', (0, 0, 0))
    wall, blue, dark = M['block'], M['mount-blue'], M['pvc-black']
    X, Z, H, T = 2.5, 3.1, 2.25, 0.19          # half width, half length, wall height, thickness
    # THE BUILDING: painted concrete block on a slab, a steel door, no windows.
    blk(st, 2 * X + 1.0, 0.16, 2 * Z + 1.0, 0, 0, 0, M['concrete'])
    y0 = 0.16
    for s in (-1, 1):
        blk(st, T, H - y0, 2 * Z, s * (X - T / 2), y0, 0, wall)
    blk(st, 2 * X - 2 * T, H - y0, T, 0, y0, -(Z - T / 2), wall)
    for x0, x1, h0 in ((-X + T, 0.9, y0), (1.85, X - T, y0), (0.9, 1.85, 2.18)):
        blk(st, x1 - x0, H - h0, T, (x0 + x1) / 2, h0, Z - T / 2, wall)
    door(st, 1.375, y0, Z - 0.09, 0.95, 2.02, M['rail'], M['hut-door'])
    # Mortar courses every 20 cm, a hair proud, inside and out.
    for i in range(1, 10):
        y = y0 + i * 0.2
        for s in (-1, 1):
            blk(st, 0.006, 0.012, 2 * Z, s * X, y, 0, M['mortar'])
            blk(st, 0.006, 0.012, 2 * Z - 2 * T, s * (X - T), y, 0, M['mortar'])
        blk(st, 2 * X, 0.012, 0.006, 0, y, -Z, M['mortar'])
        blk(st, 2 * X - 2 * T, 0.012, 0.006, 0, y, -Z + T, M['mortar'])
        blk(st, X + 0.80, 0.012, 0.006, (-X + 0.80) / 2, y, Z, M['mortar'])
    # The rails run on over the north wall on posts, as far again as the building is long.
    travel = 2 * Z + 0.35
    for s in (-1, 1):
        x = s * (X - T / 2)
        beam(st, (x, H + 0.05, -Z), (x, H + 0.05, Z + travel), 0.13, M['frame'], d=0.10)
        beam(st, (x, H + 0.12, -Z), (x, H + 0.12, Z + travel), 0.035, M['rail'], d=0.05)
        blk(st, 0.16, 0.22, 0.06, x, H + 0.09, Z + travel - 0.03, M['hazard'])
        for i in range(1, 4):
            z = Z + travel * i / 3 - 0.08
            beam(st, (x, 0, z), (x, H, z), 0.11, M['frame'])
            blk(st, 0.4, 0.12, 0.4, x, 0, z, M['concrete'])
            beam(st, (x, 0.35, z), (x, H - 0.05, z - travel / 3 + 0.1), 0.05, M['frame'])
    for i in range(1, 4):
        z = Z + travel * i / 3 - 0.08
        beam(st, (-X + 0.1, H - 0.10, z), (X - 0.1, H - 0.10, z), 0.08, M['frame'])

    # THE ROOF: a gabled steel cover on wheels, lattice trusses inside, a gable at each end.
    roof = empty('door_lco_astrograph_roof', (0, 0, 0), st)
    e, r, ov = H + 0.28, H + 1.50, X + 0.16
    slope = math.atan2(r - e, ov)
    for s in (-1, 1):
        L = math.hypot(ov, r - e)
        sheet = at(roof, s * ov / 2, (e + r) / 2, 0, rz=-s * slope)
        blk(sheet, L + 0.02, 0.035, 2 * Z + 0.36, 0, 0, 0, M['roof-sheet'])
        for i in range(17):
            beam(sheet, (-L / 2, 0.05, -Z - 0.14 + i * (2 * Z + 0.28) / 16), (L / 2, 0.05, -Z - 0.14 + i * (2 * Z + 0.28) / 16), 0.04, M['roof-sheet'], d=0.035)
        # The skirt that overlaps the wall, and the wheels under it.
        blk(roof, 0.03, 0.55, 2 * Z + 0.36, s * (ov - 0.01), H - 0.24, 0, M['roof-sheet'])
        beam(roof, (s * (X - T / 2), H + 0.31, -Z - 0.1), (s * (X - T / 2), H + 0.31, Z + 0.1), 0.09, M['frame'], d=0.07)
        for z in (-Z + 0.3, -Z / 3, Z / 3, Z - 0.3):
            cyl(roof, (s * (X - T / 2) - 0.03, H + 0.205, z), (s * (X - T / 2) + 0.03, H + 0.205, z), 0.06, M['pvc-black'], seg=14)
            for k in (-1, 1):
                beam(roof, (s * (X - T / 2) + k * 0.045, H + 0.19, z), (s * (X - T / 2) + k * 0.045, H + 0.31, z), 0.012, M['frame'], d=0.07, up=(0, 0, 1))
        for i in range(5):
            z = -Z + 0.12 + i * (2 * Z - 0.24) / 4
            a, b = Vector((s * (X - 0.12), e + 0.02, z)), Vector((0, r - 0.07, z))
            down = Vector((-s * math.sin(slope), -math.cos(slope), 0)) * 0.17
            beam(roof, a, b, 0.05, M['truss'])
            beam(roof, a + down * 0.9, b + down, 0.04, M['truss'])
            for k in range(8):
                p, q = a.lerp(b, k / 8), a.lerp(b, (k + 1) / 8)
                beam(roof, p + (down if k % 2 else Vector()), q + (Vector() if k % 2 else down), 0.02, M['truss'])
    beam(roof, (0, r + 0.05, -Z - 0.18), (0, r + 0.05, Z + 0.18), 0.30, M['roof-sheet'], d=0.05)
    for s in (-1, 1):
        extrude(roof, [(-ov + 0.03, H + 0.17), (ov - 0.03, H + 0.17), (ov - 0.03, e - 0.02), (0, r - 0.05), (-ov + 0.03, e - 0.02)], s * (Z + 0.10), s * (Z + 0.125), M['roof-sheet'])
        for i in range(9):
            x = (i - 4) * 0.55
            top = r - 0.10 - abs(x) * math.tan(slope)
            beam(roof, (x, H + 0.2, s * (Z + 0.135)), (x, top, s * (Z + 0.135)), 0.03, M['roof-sheet'], d=0.03)
    # The hand winch that pulls it along.
    blk(st, 0.24, 0.30, 0.2, -X + T + 0.13, 1.1, Z - 0.8, M['frame'])
    cyl(st, (-X + T + 0.25, 1.25, Z - 0.8), (-X + T + 0.36, 1.25, Z - 0.8), 0.11, M['rail'], seg=14)

    # THE INSTRUMENT. The blue knee column stands north of the head and bends to the pole.
    oy = 1.62
    mt, ha, dec = polar_mount(st, 'lco_astrograph', 0, oy, 0)
    up = Vector((0, math.sin(rad(-LATITUDE)), -math.cos(rad(-LATITUDE))))
    foot, bend, head = Vector((0, y0, 0.98)), Vector((0, 1.05, 0.93)), Vector((0, oy, 0)) - up * 0.26
    rows = []
    for i in range(13):
        t = i / 12
        c = foot * (1 - t) ** 2 + bend * (2 * t * (1 - t)) + head * t ** 2
        d = ((bend - foot) * (1 - t) + (head - bend) * t).normalized()
        rows.append((c, d, 0.225 - 0.085 * t, 0.36 - 0.20 * t))
    verts, faces = [], []
    for c, d, hw, hd in rows:
        side, n = Vector((1, 0, 0)), Vector((1, 0, 0)).cross(d)
        for a, b in ((-1, -0.8), (-0.8, -1), (0.8, -1), (1, -0.8), (1, 0.8), (0.8, 1), (-0.8, 1), (-1, 0.8)):
            verts.append(tuple(c + side * (a * hw) + n * (b * hd)))
    for i in range(len(rows) - 1):
        faces += [(i * 8 + k, i * 8 + (k + 1) % 8, (i + 1) * 8 + (k + 1) % 8, (i + 1) * 8 + k) for k in range(8)]
    faces += [tuple(range(7, -1, -1)), tuple(range(len(verts) - 8, len(verts)))]
    solid(st, blue, verts, faces, 32)
    blk(st, 0.66, 0.06, 0.92, 0, y0, 0.98, blue)
    for x in (-0.27, 0.27):
        for z in (0.60, 1.36):
            cyl(st, (x, y0 + 0.06, z), (x, y0 + 0.10, z), 0.025, M['frame'], seg=6)
    for s in (-1, 1):
        blk(st, 0.02, 0.34, 0.24, s * 0.218, 0.50, 0.93, dark)
        blk(st, 0.012, 0.40, 0.30, s * 0.212, 0.47, 0.93, blue)
    cyl(mt, (0, -0.42, 0), (0, -0.10, 0), 0.155, blue, seg=24)
    cyl(mt, (0, -0.46, 0), (0, -0.42, 0), 0.17, M['frame'], seg=24)
    tube(st, [(0.10, 1.52, 0.45), (0.30, 1.35, 0.72), (0.30, 0.7, 1.12), (0.28, 0.25, 1.30)], 0.018, M['cable'], seg=6)
    # Hour circle, declination sleeve, and eight discs on the counterweight shaft.
    cyl(ha, (0, -0.095, 0), (0, -0.055, 0), 0.205, M['circle'], seg=40)
    blk(ha, 0.30, 0.26, 0.24, 0, -0.055, 0, blue)
    cyl(ha, (-0.34, 0.075, 0), (0.24, 0.075, 0), 0.085, blue, seg=20)
    cyl(ha, (-1.02, 0.075, 0), (-0.34, 0.075, 0), 0.030, M['frame'], seg=12)
    for i in range(8):
        x = -0.98 + i * 0.062
        cyl(ha, (x, 0.075, 0), (x + 0.052, 0.075, 0), 0.165, blue, seg=28)
    cyl(ha, (0.24, 0.075, 0), (0.265, 0.075, 0), 0.15, M['circle'], seg=32)
    cam = at(dec, 0.52, 0.075, 0)
    # The camera's axis is offset from the pivot in +x only: +Y stays the boresight.
    cyl(dec, (0.265, 0.075, 0), (0.36, 0.075, 0), 0.13, blue, seg=20)
    rev(cam, [(0.185, -0.42), (0.185, 0.62), (0.195, 0.62), (0.195, 0.70), (0.178, 0.72), (0.178, 1.08), (0.186, 1.08), (0.186, 1.11), (0.170, 1.11), (0.170, 0.74), (0.127, 0.73)], blue, seg=32, sm=30)
    rev(cam, [(0.127, 0.725), (0.10, 0.742), (0.06, 0.755), (0, 0.76)], M['glass'], seg=28, sm=60)
    for y in (-0.10, 0.25):
        hoop(cam, 0.184, y, 0.022, 0.05, M['frame'], seg=32)
    hexa(cam, [(-0.23, -0.72, -0.23), (0.23, -0.72, -0.23), (0.23, -0.72, 0.23), (-0.23, -0.72, 0.23),
               (-0.17, -0.40, -0.17), (0.17, -0.40, -0.17), (0.17, -0.40, 0.17), (-0.17, -0.40, 0.17)], blue)
    blk(cam, 0.50, 0.10, 0.50, 0, -0.82, 0, blue)
    # The plate end: a frame with four corner knobs and the 8 × 10 inch holder in it.
    for s in (-1, 1):
        blk(cam, 0.05, 0.025, 0.42, s * 0.185, -0.845, 0, M['circle'])
        blk(cam, 0.32, 0.025, 0.05, 0, -0.845, s * 0.185, M['circle'])
        for t in (-1, 1):
            cyl(cam, (s * 0.215, -0.885, t * 0.215), (s * 0.215, -0.82, t * 0.215), 0.024, dark, seg=10)
        cyl(cam, (s * 0.25, -0.77, 0), (s * 0.31, -0.77, 0), 0.030, M['circle'], seg=12)
        cyl(cam, (0, -0.77, s * 0.25), (0, -0.77, s * 0.31), 0.030, M['circle'], seg=12)
    blk(cam, 0.25, 0.030, 0.30, 0, -0.850, 0, dark)
    blk(cam, 0.06, 0.012, 0.03, 0, -0.862, 0.135, M['circle'])
    # The guide telescope and a finder, on saddles.
    g = at(cam, 0.0, 0, 0.275)
    cyl(g, (0, -0.62, 0), (0, 0.80, 0), 0.055, blue, seg=18)
    cyl(g, (0, 0.80, 0), (0, 0.98, 0), 0.066, blue, seg=18)
    cyl(g, (0, 0.975, 0), (0, 0.984, 0), 0.054, M['glass'], seg=18)
    cyl(g, (0, -0.76, 0), (0, -0.62, 0), 0.034, dark, seg=14)
    cyl(g, (0, -0.84, 0), (0, -0.76, 0), 0.020, M['circle'], seg=12)
    for y in (-0.10, 0.27):
        blk(g, 0.10, 0.05, 0.07, 0, y, -0.062, blue)
    f = at(cam, 0.20, 0, 0.17)
    cyl(f, (0, -0.45, 0), (0, 0.12, 0), 0.027, dark, seg=12)
    blk(f, 0.05, 0.04, 0.05, -0.028, -0.20, -0.028, blue)
    blk(f, 0.05, 0.04, 0.05, -0.028, 0.02, -0.028, blue)
    # Beside it, the bench the log was kept on and a red dark-lamp.
    blk(st, 0.55, 0.04, 1.3, -X + T + 0.29, 0.86, -Z + 1.2, M['wood'])
    for x in (-X + T + 0.06, -X + T + 0.52):
        for z in (-Z + 0.6, -Z + 1.8):
            beam(st, (x, y0, z), (x, 0.86, z), 0.045, M['frame'])
    blk(st, 0.24, 0.02, 0.32, -X + T + 0.30, 0.90, -Z + 1.1, M['block'])


def gore_ribs(dome, R, n, clear, phi0, top, mat, w, turn=0.5):
    """Standing seams down a dome's gores, stopping short of the slit's arches."""
    for k in range(n):
        a = TAU * (k + turn) / n
        pts = []
        for i in range(17):
            e = rad(1) + (top - rad(1)) * i / 16
            p = Vector((R * math.cos(e) * math.cos(a), R * math.sin(e), R * math.cos(e) * math.sin(a)))
            pts.append(None if abs(p.x) < clear and phi0 - 0.3 < math.atan2(p.y, p.z) < math.pi * 0.75 else p * 1.002)
        for p, q in zip(pts, pts[1:]):
            if p and q:
                beam(dome, p, q, w, mat, d=w * 1.1, up=tuple(p.normalized()))


def ribbed_drum(par, M, r, y0, y1, mat, n, seg=96):
    """A round wall in vertical profiled sheet: a smooth shell with n standing ribs."""
    rev(par, [(r, y0), (r, y1)], mat, seg=seg, sm=30)
    for k in range(n):
        a = TAU * k / n
        beam(par, on(r + 0.012, a, y0), on(r + 0.012, a, y1), 0.06, mat, d=0.05, up=(math.cos(a), 0, math.sin(a)))


def lco_swope(M):
    st = empty('stage_lco_swope', (0, 0, 0))
    R, rd, H = 5.0, 4.85, 6.2
    white, alu, blue = M['siding'], M['dome-alu'], M['swope-blue']
    cy = H + 0.55
    disc(st, rd + 0.9, 0, 0.14, M['concrete'], seg=64)
    ribbed_drum(st, M, rd, 0.14, H, white, 60)
    rev(st, [(rd - 0.16, 0.14), (rd - 0.16, H)], M['liner-pale'], seg=64, flip=True)
    hoop(st, rd - 0.02, 0.14, 0.09, 0.30, M['concrete'], seg=64)
    hoop(st, rd - 0.18, H - 0.10, 0.36, 0.14, M['frame'], seg=96)
    door(st, *on(rd + 0.05, rad(200), 0.14), 1.0, 2.1, M['frame'], M['hut-door'], yaw=math.pi / 2 - rad(200))
    door(st, *on(rd + 0.05, rad(300), 0.14), 2.2, 2.7, M['frame'], M['roof-sheet'], yaw=math.pi / 2 - rad(300))
    for a in (165, 225, 330):
        window(st, *on(rd + 0.04, rad(a), 1.5), 0.9, 0.7, M['frame'], M['glass'], yaw=math.pi / 2 - rad(a))
    for a in (20, 75, 130):
        louvre(st, *on(rd + 0.03, rad(a), 4.7), 1.2, 0.8, M['frame'], M['pvc-black'], n=6, yaw=math.pi / 2 - rad(a), slat=white)
    blk(st, 0.9, 1.3, 0.5, *on(rd + 0.45, rad(255), 0.14), M['roof-sheet'], yaw=math.pi / 2 - rad(255))
    ladder(st, on(rd + 0.22, rad(270), 0.2), on(rd + 0.22, rad(270), H + 0.3), (1, 0, 0), M['rail'], cage=True, out=(0, 0, -1))
    # The observing floor and the pier under the telescope, which touches neither.
    fl = 3.9
    rev(st, [(0.95, fl - 0.2), (rd - 0.17, fl - 0.2), (rd - 0.17, fl), (0.95, fl)], M['deck'], seg=48, loop=True)
    cyl(st, (0, 0, 0.75), (0, fl - 0.02, 0.75), 0.90, M['concrete'], seg=28)
    disc(st, 0.94, fl - 0.04, fl + 0.02, M['deck'], z=0.0)

    # THE DOME, silver sheet in raised gores; the slit looks along +z at dome 0.
    dome = empty('door_lco_swope_dome', P(0, cy, 0), st)
    slit, p0, p1 = 1.05, rad(16), rad(101)
    hoop(dome, R - 0.20, -0.42, 0.26, 0.42, alu, seg=96)
    hoop(dome, R + 0.055, -0.62, 0.03, 0.42, alu, seg=96)
    low = 0.0
    dome_shell(dome, R, slit, p0, p1, 72, alu, low=low, lats=14)
    dome_shell(dome, R - 0.14, slit, p0, p1, 48, M['dome-panel'], low=low, lats=10, flip=True, sm=10)
    gore_ribs(dome, R, 36, slit + 0.22, p0, rad(84), alu, 0.05)
    for s in (-1, 1):
        arch_rail(dome, R - 0.18, s * (slit + 0.10), rad(3), rad(181), 0.20, 0.42, alu, n=36)
        arch_rail(dome, R - 0.42, s * (slit + 0.14), rad(2), rad(178), 0.14, 0.24, M['pvc-black'], n=30)
    slit_leaf(dome, R - 0.10, R + 0.02, -slit, slit, rad(1), p0 + rad(0.5), alu, nphi=5)
    # One shutter rolls up over the top and down the back: 0 closed, −80° about +X open.
    leaf = empty('door_lco_swope_shutter', (0, 0, 0), dome)
    slit_leaf(leaf, R + 0.06, R + 0.13, -slit + 0.01, slit - 0.01, p0 - rad(1), p1 + rad(1), alu, nphi=26)
    for i in range(8):
        phi = p0 + (p1 - p0) * i / 7
        slit_leaf(leaf, R + 0.12, R + 0.17, -slit + 0.01, slit - 0.01, phi - rad(0.35), phi + rad(0.35), alu, nphi=1)

    # THE TELESCOPE on its single pier, as Carnegie's paper model draws it.
    oy = 6.95
    mt, ha, dec = polar_mount(st, 'lco_swope', 0, oy, 0)
    blk(st, 1.35, 0.10, 1.9, 0, fl + 0.02, 0.98, blue)
    hexa(st, [(-0.55, fl + 0.1, 0.12), (0.55, fl + 0.1, 0.12), (0.55, fl + 0.1, 1.84), (-0.55, fl + 0.1, 1.84),
              (-0.40, oy - 0.62, 0.22), (0.40, oy - 0.62, 0.22), (0.40, oy - 0.20, 1.16), (-0.40, oy - 0.20, 1.16)], blue)
    for x in (-0.6, 0.6):
        for z in (0.2, 0.98, 1.76):
            cyl(st, (x, fl + 0.12, z), (x, fl + 0.18, z), 0.04, M['frame'], seg=6)
    cyl(mt, (0, -1.35, 0), (0, -0.62, 0), 0.40, blue, seg=28)
    cyl(mt, (0, -0.62, 0), (0, -0.44, 0), 0.84, blue, seg=48)
    cyl(mt, (0, -1.46, 0), (0, -1.35, 0), 0.30, M['frame'], seg=24)
    blk(mt, 0.42, 0.34, 0.5, 0.0, -1.05, -0.62, blue)
    cyl(ha, (0, -0.42, 0), (0, -0.36, 0), 0.80, M['circle'], seg=48)
    cyl(ha, (0, -0.36, 0), (0, 0.10, 0), 0.46, blue, seg=32)
    # Counterweight housing on one side, the tapered declination arm on the other.
    hexa(ha, [(-1.45, -0.42, -0.40), (-0.30, -0.34, -0.36), (-0.30, -0.34, 0.36), (-1.45, -0.42, 0.40),
              (-1.45, 0.42, -0.40), (-0.30, 0.38, -0.36), (-0.30, 0.38, 0.36), (-1.45, 0.42, 0.40)], blue)
    blk(ha, 0.30, 0.62, 0.62, -1.60, -0.31, 0, blue)
    cyl(ha, (-0.32, 0, 0), (0.44, 0, 0), 0.40, blue, seg=32)
    cyl(ha, (0.44, 0, 0), (0.98, 0, 0), 0.36, blue, seg=32, r2=0.30)
    cyl(ha, (0.86, 0, 0), (0.99, 0, 0), 0.47, blue, seg=36)
    cyl(dec, (1.00, 0, 0), (1.05, 0, 0), 0.50, M['circle'], seg=40)
    cyl(dec, (1.05, 0, 0), (1.22, 0, 0), 0.42, blue, seg=32)
    tb = at(dec, 1.80, 0, 0)
    w = M['tube-white']
    rev(tb, [(0.70, -0.85), (0.735, -0.85), (0.735, 0.36), (0.72, 0.38), (0.665, 0.42), (0.665, 2.16), (0.70, 2.16), (0.70, 2.24), (0.645, 2.24), (0.645, -0.80), (0.70, -0.80)], w, seg=48, loop=True, sm=30)
    rev(tb, [(0.64, -0.78), (0.64, 2.22)], M['black-sheet'], seg=36, flip=True)
    for y in (-0.62, -0.05):
        hoop(tb, 0.733, y, 0.02, 0.05, w, seg=48)
    # Cell, primary, secondary on its four vanes, standing out above the tube.
    disc(tb, 0.72, -1.22, -0.85, M['pvc-black'], seg=36)
    for k in range(12):
        a = TAU * k / 12
        blk(tb, 0.10, 0.26, 0.26, *on(0.735, a, -1.17), M['pvc-black'], yaw=-a)
    rev(tb, [(0, -0.77), (0.2, -0.767), (0.5, -0.745)], M['mirror'], seg=36, sm=60)
    cyl(tb, (0, -0.76, 0), (0, 0.35, 0), 0.15, M['pvc-black'], seg=20, caps=False)
    cyl(tb, (0, 1.92, 0), (0, 2.42, 0), 0.24, M['pvc-black'], seg=24)
    cyl(tb, (0, 2.42, 0), (0, 2.46, 0), 0.245, w, seg=24)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        beam(tb, on(0.2, a, 2.08), on(0.65, a, 2.08), 0.02, M['pvc-black'], d=0.22)
    # Instrument base, filter box and the CCD camera's brass dewar at the Cassegrain focus.
    disc(tb, 0.46, -1.36, -1.22, M['pvc-black'], seg=28)
    blk(tb, 0.62, 0.16, 0.40, 0.08, -1.52, 0, M['frame'])
    cyl(tb, (0, -1.62, 0), (0, -1.52, 0), 0.16, M['frame'], seg=18)
    cyl(tb, (0, -2.02, 0), (0, -1.62, 0), 0.125, M['brass'], seg=20)
    cyl(tb, (0, -2.05, 0), (0, -2.02, 0), 0.10, M['brass'], seg=20)
    # Two finders, the balance tube, the round hatch and the electronics on the lower tube.
    for a, r, y0, y1 in ((rad(60), 0.075, -0.35, 0.85), (rad(120), 0.05, -0.45, 0.35)):
        x, _, z = on(0.735 + r + 0.05, a)
        f = at(tb, x, 0, z)
        cyl(f, (0, y0, 0), (0, y1, 0), r, w, seg=16)
        cyl(f, (0, y1, 0), (0, y1 + 0.02, 0), r * 0.85, M['glass'], seg=14)
        cyl(f, (0, y0 - 0.2, 0), (0, y0, 0), r * 0.6, M['pvc-black'], seg=12)
        for yy in (y0 + 0.12, y1 - 0.45):
            hoop(f, r - 0.005, yy, 0.02, 0.05, M['pvc-black'], seg=16)
            beam(f, (0, yy + 0.025, 0), (-(r + 0.09) * math.cos(a), yy + 0.025, -(r + 0.09) * math.sin(a)), 0.05, w)
    a = rad(-60)
    x, _, z = on(0.86, a)
    cyl(at(tb, x, 0, z), (0, -0.6, 0), (0, 1.45, 0), 0.085, w, seg=16)
    for yy in (-0.3, 0.32):
        beam(tb, on(0.70, a, yy), on(0.80, a, yy), 0.06, w)
    cyl(tb, on(0.72, rad(90), 0.12), on(0.80, rad(90), 0.12), 0.15, M['circle'], seg=22)
    for k, a in enumerate((rad(20), rad(150), rad(185))):
        blk(tb, 0.20, 0.34, 0.30, *on(0.84, a, -0.45 + 0.1 * k), M['swope-blue'] if k else M['frame'], yaw=-a)
    tube(tb, [(-0.55, -1.2, 0.2), (-0.8, -1.55, 0.25), (-1.0, -1.35, 0.1), (-1.25, -0.6, 0)], 0.035, M['cable'], seg=6)
    # On the floor: the control rack, a step ladder and the rail round the pier.
    blk(st, 0.8, 1.9, 0.7, -3.2, fl, -1.9, blue)
    blk(st, 0.64, 1.6, 0.03, -3.2, fl + 0.15, -1.54, M['pvc-black'])
    for k in (-1, 1):
        ladder(st, (3.0 + k * 0.45, fl, -1.8), (3.0 + k * 0.04, fl + 1.9, -1.8), (0, 0, 1), M['rail'], w=0.5)


def lco_dupont(M):
    st = empty('stage_lco_dupont', (0, 0, 0))
    wall, alu, frame = M['cream'], M['dome-cream'], M['frame']
    rw, R = 10.45, 10.4
    yw, cy = 8.1, 9.2
    # THE FIXED WALL, in tall flat panels, and the catwalk that rings it 5.4 m up.
    disc(st, rw + 1.6, 0, 0.15, M['concrete'], seg=72)
    rev(st, [(rw, 0.15), (rw, yw), (rw - 0.35, yw), (rw - 0.35, 0.15)], wall, seg=48, loop=True, sm=5)
    for k in range(48):
        a = TAU * k / 48
        beam(st, on(rw + 0.01, a, 0.3), on(rw + 0.01, a, yw - 0.1), 0.05, wall, d=0.05, up=(math.cos(a), 0, math.sin(a)))
    hoop(st, rw, 0.15, 0.06, 0.35, M['concrete'], seg=96)
    hoop(st, rw - 0.05, yw - 0.12, 0.22, 0.16, frame, seg=96)
    hoop(st, rw + 0.02, 5.36, 1.12, 0.07, M['deck'], seg=96)
    hoop(st, rw + 1.10, 5.16, 0.06, 0.34, wall, seg=96)
    for k in range(48):
        a = TAU * k / 48
        beam(st, on(rw, a, 4.75), on(rw + 1.08, a, 5.30), 0.09, wall)
    railing(st, [on(rw + 1.08, TAU * k / 48, 5.43) for k in range(48)], M['rail-white'], gap=1.5, closed=True)
    # Tall plant door, a personnel door and vents.
    for a, w, h in ((rad(20), 4.4, 4.2), (rad(48), 1.0, 2.1)):
        door(st, *on(rw + 0.03, a, 0.15), w, h, frame, alu, yaw=math.pi / 2 - a)
    for i in range(1, 5):
        beam(at(st, *on(rw + 0.08, rad(20), 0.15 + i * 0.84), ry=math.pi / 2 - rad(20)), (-2.2, 0, 0), (2.2, 0, 0), 0.04, frame)
    for d in (90, 130, 170, 250, 290):
        louvre(st, *on(rw + 0.03, rad(d), 6.2), 1.9, 1.3, frame, M['pvc-black'], n=8, yaw=math.pi / 2 - rad(d), slat=wall)
    # THE ANNEX: a plain block against the drum, toward the south-west in the photographs.
    ax = at(st, ry=rad(45))
    x0, x1 = rw - 1.6, rw + 9.4
    blk(ax, x1 - x0, 8.4, 11.0, (x0 + x1) / 2, 0.15, 0, wall)
    blk(ax, x1 - x0 + 0.3, 0.22, 11.3, (x0 + x1) / 2, 8.5, 0, alu)
    for s in (-1, 1):
        for i in range(8):
            beam(ax, (x0 + 1.9 + i * 1.3, 0.3, s * 5.52), (x0 + 1.9 + i * 1.3, 8.4, s * 5.52), 0.05, wall)
        for i in range(3):
            window(ax, x0 + 4.0 + i * 2.6, 1.5, s * 5.52, 1.3, 1.0, frame, M['glass'], yaw=0 if s > 0 else math.pi)
            window(ax, x0 + 4.0 + i * 2.6, 5.4, s * 5.52, 1.3, 1.0, frame, M['glass'], yaw=0 if s > 0 else math.pi)
    door(ax, x1 + 0.02, 0.15, 1.6, 1.1, 2.2, frame, alu, yaw=math.pi / 2)
    door(ax, x1 + 0.02, 0.15, -2.4, 2.8, 3.0, frame, alu, yaw=math.pi / 2)
    blk(ax, 1.8, 1.1, 1.8, x1 - 2.4, 8.72, -2.6, M['roof-sheet'])
    blk(ax, 1.2, 0.8, 1.2, x1 - 5.6, 8.72, 2.6, M['roof-sheet'])
    ladder(ax, (rw + 1.2, 5.45, 5.72), (rw + 1.2, 9.8, 5.72), (1, 0, 0), M['hazard'], cage=True)
    railing(ax, [(x0 + 1.8, 8.72, -5.4), (x1 - 0.1, 8.72, -5.4), (x1 - 0.1, 8.72, 5.4), (x0 + 1.8, 8.72, 5.4)], M['rail-white'], gap=2.2)

    # THE DOME: 28 flat gores on a cylindrical skirt.
    dome = empty('door_lco_dupont_dome', P(0, cy, 0), st)
    slit, p0, p1 = 2.15, rad(11), rad(103)
    rev(dome, [(R - 0.02, -1.04), (R + 0.08, -1.04), (R + 0.08, 0.02), (R - 0.02, 0.02)], alu, seg=56, loop=True, sm=5)
    hoop(dome, R + 0.06, -0.10, 0.10, 0.16, alu, seg=56)
    hoop(dome, R - 0.45, -1.04, 0.45, 0.20, frame, seg=56)
    dome_shell(dome, R, slit, p0, p1, 28, alu, lats=16, sm=11)
    dome_shell(dome, R - 0.45, slit, p0, p1, 28, M['dome-panel'], lats=10, flip=True, sm=11)
    gore_ribs(dome, R, 28, slit + 0.45, p0, rad(80), alu, 0.07, turn=0.0)
    # The slit's deep arch girders, carried on behind the crown to a small platform.
    for s in (-1, 1):
        arch_rail(dome, R - 0.50, s * (slit + 0.20), rad(-2), rad(122), 0.40, 1.15, alu, n=40)
        arch_rail(dome, R - 0.75, s * (slit + 0.18), rad(0), rad(170), 0.30, 0.30, M['tan'], n=32)
    slit_leaf(dome, R - 0.18, R + 0.05, -slit, slit, rad(-2), p0 + rad(0.5), alu, nphi=5)
    slit_leaf(dome, R + 0.54, R + 0.64, -slit - 0.4, slit + 0.4, rad(119), rad(121.5), alu, nphi=1)
    # Up and over like the Swope's, to −75°; further, its tail would meet the wall.
    leaf = empty('door_lco_dupont_shutter', (0, 0, 0), dome)
    slit_leaf(leaf, R + 0.20, R + 0.42, -slit + 0.02, slit - 0.02, p0 - rad(1), p1 + rad(1), alu, nphi=30)
    for i in range(9):
        phi = p0 + (p1 - p0) * i / 8
        slit_leaf(leaf, R + 0.41, R + 0.50, -slit + 0.02, slit - 0.02, phi - rad(0.3), phi + rad(0.3), alu, nphi=1)
    pl = at(dome, 0, math.sin(rad(112)) * (R + 0.75), math.cos(rad(112)) * (R + 0.75))
    blk(pl, 5.2, 0.08, 1.7, 0, 0, -0.4, M['deck'])
    railing(pl, [(2.55, 0.08, 0.40), (2.55, 0.08, -1.2), (-2.55, 0.08, -1.2), (-2.55, 0.08, 0.40)], M['rail'], gap=1.3)
    for x in (-2.4, 2.4):
        # Brackets down to the shell, clear of the shutter's path between them.
        zb = math.cos(rad(112)) * (R + 0.75) - 1.15
        yb = math.sqrt(R * R - x * x - zb * zb)
        yp = math.sin(rad(112)) * (R + 0.75)
        beam(dome, (x, yb - 0.1, zb), (x, yp + 0.02, zb), 0.10, alu)
        beam(dome, (x, yb - 0.1, zb), (x, yp + 0.02, zb + 1.1), 0.10, alu)
    # Rungs and a rail climb the back of the dome to it.
    back = [Vector((3.1, (R + 0.10) * math.sin(e), -(R + 0.10) * math.cos(e))) * 0.985 for e in [rad(3) + rad(62) * i / 14 for i in range(15)]]
    for p, q in zip(back, back[1:]):
        ladder(dome, p, q, (1, 0, 0), M['rail'], w=0.5)

    # INSIDE: observing floor, gallery, the pier, the fork and the open tube.
    fl = 5.4
    rev(st, [(0, fl - 0.35), (rw - 0.36, fl - 0.35), (rw - 0.36, fl), (0, fl)], M['tan'], seg=48)
    oy = 10.1
    mt, ha, dec = polar_mount(st, 'lco_dupont', 0, oy, 0)
    fb, yel, dk = M['fork-blue'], M['tube-yellow'], M['pvc-black']
    cyl(st, (0, 0.1, 3.6), (0, fl - 0.36, 3.6), 3.0, M['concrete'], seg=32)
    hexa(st, [(-2.0, fl, 1.7), (2.0, fl, 1.7), (2.0, fl, 6.6), (-2.0, fl, 6.6),
              (-1.35, 6.7, 2.5), (1.35, 6.7, 2.5), (1.35, 7.9, 5.4), (-1.35, 7.9, 5.4)], fb)
    # The polar shaft in its two bearings.
    cyl(mt, (0, -6.6, 0), (0, -5.9, 0), 0.95, fb, seg=32)
    cyl(mt, (0, -5.9, 0), (0, -4.7, 0), 0.80, M['circle'], seg=32)
    cyl(mt, (0, -4.75, 0), (0, -4.25, 0), 1.75, fb, seg=48)
    cyl(ha, (0, -4.22, 0), (0, -3.95, 0), 1.65, M['circle'], seg=48)
    hexa(ha, [(-1.7, -3.95, -1.05), (1.7, -3.95, -1.05), (1.7, -3.95, 1.05), (-1.7, -3.95, 1.05),
              (-2.75, -2.7, -1.15), (2.75, -2.7, -1.15), (2.75, -2.7, 1.15), (-2.75, -2.7, 1.15)], fb)
    for s in (-1, 1):
        hexa(ha, [(s * 1.98, -2.75, -1.15), (s * 2.78, -2.75, -1.15), (s * 2.78, -2.75, 1.15), (s * 1.98, -2.75, 1.15),
                  (s * 2.02, 0.75, -0.55), (s * 2.70, 0.75, -0.55), (s * 2.70, 0.75, 0.55), (s * 2.02, 0.75, 0.55)], fb)
        cyl(ha, (s * 2.70, 0, 0), (s * 2.86, 0, 0), 0.52, fb, seg=28)
        # Anti-slip strips on the outer face, which people climb.
        for i in range(7):
            y = -2.6 + i * 0.25
            hw = 1.0 - (y + 2.75) / 3.5 * 0.55
            blk(ha, 0.03, 0.09, 2 * hw, s * (2.79 - (y + 2.75) / 3.5 * 0.08), y, 0, dk)
        cyl(dec, (s * 1.74, 0, 0), (s * 2.02, 0, 0), 0.42, M['circle'], seg=28)
    # The centre section: an open eight-sided box with the cell below it.
    oct8 = lambda r, y: [on(r / math.cos(math.pi / 8), TAU * (k + 0.5) / 8, y) for k in range(8)]
    lo_o, hi_o, lo_i, hi_i = oct8(1.75, -0.75), oct8(1.75, 0.62), oct8(1.48, -0.75), oct8(1.48, 0.62)
    faces = []
    for k in range(8):
        n = (k + 1) % 8
        faces += [(k, n, 8 + n, 8 + k), (16 + n, 16 + k, 24 + k, 24 + n), (8 + k, 8 + n, 24 + n, 24 + k), (n, k, 16 + k, 16 + n)]
    solid(dec, yel, lo_o + hi_o + lo_i + hi_i, faces, 20)
    disc(dec, 1.62, -1.72, -0.75, yel, seg=40)
    for k in range(12):
        a = TAU * k / 12
        beam(dec, on(0.7, a, -1.74), on(1.6, a, -1.74), 0.07, yel, d=0.12)
    rev(dec, [(0.32, -0.95), (0.8, -0.93), (1.25, -0.897), (1.27, -0.897), (1.27, -0.74)], M['mirror'], seg=48, sm=30)
    cyl(dec, (0, -0.95, 0), (0, 1.0, 0), 0.40, dk, seg=24, r2=0.30, caps=False)
    disc(dec, 0.7, -2.15, -1.74, dk, seg=28)
    blk(dec, 0.9, 0.42, 0.6, 0, -2.57, 0, M['circle'])
    # The truss to the top ring, four broad vanes, and the secondary's black drum.
    top = 3.55
    hoop(dec, 1.55, top, 0.32, 0.42, yel, seg=48)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        for d in (-1, 1):
            cyl(dec, on(1.72, a + d * rad(4), 0.55), on(1.70, a + d * rad(41), top + 0.05), 0.085, yel, seg=10)
        b = TAU * k / 4
        beam(dec, on(0.40, b, top + 0.2), on(1.57, b, top + 0.2), 0.05, dk, d=0.38)
        blk(dec, 0.26, 0.5, 0.5, *on(1.73, b, top - 0.04), dk, yaw=-b)
    cyl(dec, (0, 2.95, 0), (0, 4.35, 0), 0.50, dk, seg=28)
    cyl(dec, (0, 2.90, 0), (0, 2.95, 0), 0.475, M['mirror'], seg=28)
    cyl(dec, (0, 3.35, 0), (0, 3.42, 0), 0.53, dk, seg=28)
    # A gallery inside the wall and the orange crane on the dome.
    hoop(st, rw - 1.5, yw - 0.65, 1.1, 0.07, M['deck'], seg=72)
    railing(st, [on(rw - 1.48, TAU * k / 40, yw - 0.58) for k in range(40)], M['rail-white'], gap=1.5, closed=True)
    beam(dome, (-6.8, 6.6, -3.0), (6.8, 6.6, -3.0), 0.30, M['crane'], d=0.60)
    blk(dome, 0.9, 0.55, 0.8, 2.6, 5.75, -3.0, M['crane'])
    cyl(dome, (2.6, 3.9, -3.0), (2.6, 5.75, -3.0), 0.02, dk, seg=5)


def octagon(r, y, turn=0.5):
    """Corners of an octagon r across its half-flats; a flat faces +z."""
    c = r / math.cos(math.pi / 8)
    return [(c * math.cos(TAU * (k + turn) / 8), y, c * math.sin(TAU * (k + turn) / 8)) for k in range(8)]


def oct_wall(par, r0, r1, y0, y1, mat, thick=0.25, sm=10):
    """An octagonal wall ring with thickness."""
    v = octagon(r0, y0) + octagon(r1, y1) + octagon(r0 - thick, y0) + octagon(r1 - thick, y1)
    f = []
    for k in range(8):
        n = (k + 1) % 8
        f += [(k, n, 8 + n, 8 + k), (16 + n, 16 + k, 24 + k, 24 + n), (8 + k, 8 + n, 24 + n, 24 + k), (n, k, 16 + k, 16 + n)]
    solid(par, mat, v, f, sm)


def magellan_enclosure(M, st, name, cx, service):
    """One 6.5 m enclosure. `service` is the side (±1 along x) facing the shared building."""
    white, alu, frame = M['siding'], M['dome-alu'], M['frame']
    g = at(st, cx, 0, 0)
    y0, y1, y2, y3 = 3.7, 8.5, 14.6, 19.3          # soffit, dome base, eaves, flat top
    r = 10.4
    # THE OPEN UNDERCROFT: posts and crossed braces round the telescope's concrete pier.
    disc(g, 12.4, 0, 0.12, M['concrete'], seg=48)
    rev(g, [(5.0, 0.12), (5.0, y0 + 0.1)], M['concrete'], seg=40)
    base = octagon(r - 0.35, 0.12)
    for k in range(8):
        p, q = Vector(base[k]), Vector(base[(k + 1) % 8])
        for t in (0.0, 0.5):
            c = p.lerp(q, t)
            cyl(g, c, c + Vector((0, y0 - 0.12, 0)), 0.17, white, seg=12)
            cyl(g, c, c + Vector((0, 0.10, 0)), 0.34, white, seg=12)
            d = p.lerp(q, t + 0.5)
            beam(g, c + Vector((0, 0.35, 0)), d + Vector((0, y0 - 0.3, 0)), 0.14, white)
            beam(g, d + Vector((0, 0.35, 0)), c + Vector((0, y0 - 0.3, 0)), 0.14, white)
    # The fixed drum, two bays to a face, with louvres in every other bay.
    v = octagon(r + 0.25, y0)
    add(g, white, v, [tuple(range(8))], 10)
    oct_wall(g, r, r, y0 - 0.02, y1 - 0.25, white)
    oct_wall(g, r + 0.12, r + 0.12, y0 - 0.12, y0 + 0.10, white, thick=0.4)
    hoop(g, r - 0.6, y1 - 0.30, 0.75, 0.22, frame, seg=64)
    side = 2 * r * math.tan(math.pi / 8)
    for k in range(8):
        a = TAU * (k + 1) / 8
        yaw = math.pi / 2 - a
        for b in (-1, 1):
            f = at(g, *on(r, a, 0), ry=yaw)
            if (k + (b > 0)) % 2 and abs(math.cos(a) - service) > 0.3:
                louvre(f, b * side * 0.24, 4.7, 0.03, 2.5, 2.7, white, M['pvc-black'], n=10, slat=M['roof-sheet'])
            else:
                louvre(f, b * side * 0.24, 4.15, 0.02, 1.0, 0.4, white, M['pvc-black'], n=4, slat=M['roof-sheet'])
            for i in range(4):
                blk(f, 0.035, y1 - y0 - 0.5, 0.035, b * side * (0.03 + 0.147 * i), y0 + 0.12, 0.012, white)

    # THE ROTATING PART: bare aluminium, overhanging the drum.
    dome = empty(f'door_lco_magellan_{name}', P(cx, y1, 0), st)
    ru, rt = 11.0, 5.6
    h2, h3 = y2 - y1, y3 - y1
    slit = 3.7
    oct_wall(dome, ru, ru, 0.0, h2, alu)
    add(dome, frame, octagon(ru - 0.1, 0.03), [tuple(range(8))], 10)
    lo, hi = octagon(ru, h2), octagon(rt, h3)
    add(dome, alu, lo + hi, [(k, 8 + k, 8 + (k + 1) % 8, (k + 1) % 8) for k in range(8)], 10)
    add(dome, alu, hi, [tuple(reversed(range(8)))], 10)
    oct_wall(dome, ru + 0.10, ru + 0.10, h2 - 0.10, h2 + 0.10, alu, thick=0.3)
    s2 = 2 * ru * math.tan(math.pi / 8)
    pitch = math.atan2(h3 - h2, ru - rt)
    for k in range(8):
        a = TAU * (k + 1) / 8
        f = at(dome, *on(ru, a, 0), ry=math.pi / 2 - a)
        facing = abs(a - math.pi / 2) < 0.01
        if not facing:
            for b in (-1, 1):
                louvre(f, b * s2 * 0.245, 2.0, 0.03, 2.9, 2.6, alu, M['pvc-black'], n=9, slat=frame)
            for i in range(-3, 4):
                blk(f, 0.05, h2 - 0.2, 0.04, i * s2 / 7.0, 0.05, 0.015, alu)
            slope = at(f, 0, h2, 0, rx=-(math.pi / 2 - pitch))
            L = math.hypot(h3 - h2, ru - rt)
            for i in range(-4, 5):
                x = i * s2 / 9.0
                run = L * min(1.0, (s2 / 2 - abs(x)) / (s2 / 2 - rt * math.tan(math.pi / 8)))
                if run > 0.4:
                    blk(slope, 0.05, run - 0.1, 0.05, x, 0.05, 0.02, alu)
            if k % 2:
                for b in (-1, 1):
                    louvre(slope, b * 1.9, 1.6, 0.03, 2.2, 1.1, alu, M['pvc-black'], n=6, slat=frame)
    # THE SHUTTERS: two leaves standing off the front, folded over it from the drum's top to
    # behind the crown. They part sideways: `_shutter_l` slides −x, `_shutter_r` +x.
    off, th = 0.45, 0.85
    # The aperture behind them is a dark skin: there is no telescope inside to show.
    gap = [(ru, 0.6), (ru, h2 + 0.05), (rt, h3), (-rt + 1.8, h3)]
    extrude(dome, gap + [(z + 0.14, y + 0.14) for z, y in gap[::-1]], -slit + 0.1, slit - 0.1, M['pvc-black'], plane='zy')
    prof = [(ru + off, -0.7), (ru + off, h2 + 0.25), (rt + off * 0.75, h3 + off), (-rt + 0.2, h3 + off)]
    outer = [(ru + off + th, -0.7), (ru + off + th, h2 + 0.55), (rt + off + 0.35, h3 + off + th), (-rt + 0.2, h3 + off + th)]
    for s, side_name in ((-1, 'l'), (1, 'r')):
        leaf = empty(f'door_lco_magellan_{name}_shutter_{side_name}', (0, 0, 0), dome)
        poly = prof + outer[::-1]
        xa, xb = sorted((s * 0.02, s * (slit + 0.3)))
        # Hollow behind its outer skin, so the open leaf shows ribs as the photographs do.
        extrude(leaf, poly, xb - 0.12 if s > 0 else xa, xb if s > 0 else xa + 0.12, alu, plane='zy')
        extrude(leaf, poly, xa if s > 0 else xb - 0.08, xa + 0.08 if s > 0 else xb, alu, plane='zy')
        skin = [(z - 0.06, y - 0.06) for z, y in outer]
        extrude(leaf, outer + skin[::-1], xa, xb, alu, plane='zy')
        for (z0, ya), (z1, yb) in zip(outer, outer[1:]):
            m = max(2, int(math.hypot(z1 - z0, yb - ya) / 1.7))
            for i in range(1, m):
                z, y = z0 + (z1 - z0) * i / m, ya + (yb - ya) * i / m
                beam(leaf, (xa + 0.05, y + 0.02, z + 0.02), (xb - 0.05, y + 0.02, z + 0.02), 0.07, alu)
                beam(leaf, (xa + 0.1, y - 0.22, z - 0.22), (xb - 0.1, y - 0.22, z - 0.22), 0.16, M['oxide'])
    # The rails the leaves run on, right across the roof and the front.
    for y, z in ((h2 - 0.4, ru + 0.22), (0.35, ru + 0.22), (h3 + 0.2, rt - 0.9), (h3 + 0.2, -rt + 0.9)):
        w = s2 * 0.5 if z > ru else 2 * slit + 0.5
        beam(dome, (-w, y, z), (w, y, z), 0.24, frame, d=0.30)
        if z < ru:
            # Props from the overhanging ends down to the sloping roof.
            for k in (-1, 1):
                x = w - 0.5
                foot = h3 - (x - 0.3 - rt) * (h3 - h2) / (ru - rt)
                beam(dome, (k * x, y, z), (k * (x - 0.3), foot - 0.05, z), 0.16, frame)
    # Service platform behind the crown, stairs down the back and a caged ladder.
    blk(dome, 6.0, 0.08, 1.5, 0, h3 + 0.02, -rt + 0.1, M['deck'])
    railing(dome, [(-3.0, h3 + 0.1, -rt + 0.75), (-3.0, h3 + 0.1, -rt - 0.6), (3.0, h3 + 0.1, -rt - 0.6), (3.0, h3 + 0.1, -rt + 0.75)], M['rail-white'], gap=1.2)
    stairs(dome, (1.4, h2 + 0.35, -ru - 0.05), (1.4, h3 + 0.1, -rt - 0.55), 0.8, M['rail-white'], side=(1, 0, 0))
    blk(dome, 2.2, 0.08, 1.1, 1.4, h2 + 0.22, -ru - 0.45, M['deck'])
    railing(dome, [(0.3, h2 + 0.3, -ru - 0.98), (2.5, h2 + 0.3, -ru - 0.98)], M['rail-white'], gap=0.8)
    ladder(dome, (2.75, 0.3, -ru - 0.35), (2.75, h2 + 1.3, -ru - 0.35), (1, 0, 0), M['rail-white'], w=0.5, cage=True, out=(0, 0, -1))

    # THE SERVICE BLOCK against the drum: two storeys, chamfered corners, a few windows.
    b = at(st, cx, 0, 0)
    xa, xb, zz, h = 7.6, 14.4, 8.6, 8.2
    zc = -7.4
    side_yaw = service * math.pi / 2

    def ring(grow):
        pts = [(xa, zc - zz / 2), (xb - 1.2, zc - zz / 2), (xb, zc - zz / 2 + 1.2), (xb, zc + zz / 2 - 1.2), (xb - 1.2, zc + zz / 2), (xa, zc + zz / 2)]
        return [(service * (x + (grow if x > 8 else 0)), z + grow * (1 if z > zc else -1)) for x, z in pts]

    extrude(b, ring(0), 0.0, h, white, plane='xz', sm=10)
    extrude(b, ring(0.12), h, h + 0.18, white, plane='xz', sm=10)
    extrude(b, ring(0.08), 0.0, 0.7, M['concrete'], plane='xz', sm=10)
    for z in (-2.2, 0.0, 2.2):
        window(b, service * (xb + 0.01), 5.4, zc + z, 1.2, 1.3, white, M['glass'], yaw=side_yaw)
    window(b, service * (xb + 0.01), 1.6, zc + 1.6, 1.3, 1.5, white, M['glass'], yaw=side_yaw)
    door(b, service * (xb + 0.02), 0.1, zc - 1.2, 1.0, 2.1, white, frame, yaw=side_yaw)
    for x in (9.6, 11.8):
        window(b, service * x, 5.4, zc - zz / 2 - 0.01, 1.1, 1.3, white, M['glass'], yaw=math.pi)
        window(b, service * x, 1.6, zc - zz / 2 - 0.01, 1.1, 1.3, white, M['glass'], yaw=math.pi)


def lco_magellan(M):
    st = empty('stage_lco_magellan', (0, 0, 0))
    white, frame = M['siding'], M['frame']
    magellan_enclosure(M, st, 'baade', -30.0, 1)
    magellan_enclosure(M, st, 'clay', 30.0, -1)
    # THE AUXILIARY BUILDING, where the mirrors are aluminised, midway between.
    w, h, d = 21.0, 9.2, 13.0
    blk(st, w, h, d, 0, 0, 0, white)
    blk(st, w + 0.3, 0.3, d + 0.3, 0, h, 0, white)
    blk(st, w + 0.2, 0.6, d + 0.2, 0, 0, 0, M['concrete'])
    for s in (-1, 1):
        for i in range(22):
            blk(st, 0.05, h - 0.7, 0.05, (i - 10.5) * 0.95, 0.65, s * (d / 2 + 0.015), white)
        for i in range(13):
            blk(st, 0.05, h - 0.7, 0.05, s * (w / 2 + 0.015), 0.65, (i - 6) * 0.95, white)
        # The mirror cart's door, on the walkway that joins each enclosure at 3.6 m.
        door(st, s * (w / 2 + 0.05), 3.75, 1.0, 5.4, 5.0, frame, M['roof-sheet'], yaw=s * math.pi / 2)
        x0, x1 = s * (w / 2 + 0.1), s * 19.9
        blk(st, abs(x1 - x0), 0.18, 8.4, (x0 + x1) / 2, 3.52, 0, M['deck'])
        for z in (-4.1, 4.1):
            beam(st, (x0, 3.35, z), (x1, 3.35, z), 0.22, white, d=0.34)
            for t in (0.12, 0.55, 0.95):
                x = x0 + (x1 - x0) * t
                cyl(st, (x, 0, z), (x, 3.3, z), 0.16, white, seg=12)
            railing(st, [(x0, 3.7, z), (x1, 3.7, z)], M['rail-white'], gap=1.5)
        stairs(st, (s * 12.5, 0.05, 10.3), (s * 12.5, 3.62, 4.75), 1.2, M['rail-white'], side=(1, 0, 0))
        for i, y in ((0, 1.6), (1, 1.6), (0, 5.9), (1, 5.9)):
            window(st, -6.5 + i * 3.2, y, s * (d / 2 + 0.02), 1.3, 1.1, white, M['glass'], yaw=0 if s > 0 else math.pi)
        louvre(st, 6.0, 6.4, s * (d / 2 + 0.02), 1.8, 1.2, white, M['pvc-black'], n=7, yaw=0 if s > 0 else math.pi)
    door(st, 1.5, 0.1, d / 2 + 0.02, 3.6, 3.8, frame, M['roof-sheet'])
    door(st, -9.0, 0.1, d / 2 + 0.02, 1.0, 2.1, frame, M['roof-sheet'])
    blk(st, 3.2, 1.5, 2.2, 5.5, h + 0.3, -2.8, M['roof-sheet'])
    blk(st, 1.4, 1.0, 1.4, 1.0, h + 0.3, -3.2, M['roof-sheet'])
    railing(st, [(-w / 2, h + 0.3, -d / 2), (w / 2, h + 0.3, -d / 2), (w / 2, h + 0.3, d / 2), (-w / 2, h + 0.3, d / 2)], M['rail-white'], gap=2.4, closed=True)
    # The nitrogen tank beside it, and the pair of masts.
    rev(st, [(0, 0.4), (0.8, 0.5), (1.1, 0.9), (1.1, 5.2), (0.8, 5.6), (0, 5.8)], white, x=14.4, z=-6.2, seg=24, sm=60)
    for k in range(3):
        beam(st, (14.4 + 0.8 * math.cos(TAU * k / 3), 0, -6.2 + 0.8 * math.sin(TAU * k / 3)), (14.4 + 0.8 * math.cos(TAU * k / 3), 0.9, -6.2 + 0.8 * math.sin(TAU * k / 3)), 0.12, frame)
    for x, z in ((-13.6, 8.5), (13.6, -9.4)):
        cyl(st, (x, 0, z), (x, 9.5, z), 0.07, white, seg=10)
        beam(st, (x - 0.6, 9.2, z), (x + 0.6, 9.2, z), 0.04, white)


# PLATES
def plate_mesh(par, M, w, h, name):
    """One 8 × 10 inch plate face up: glass, and the emulsion as its own quad carrying
    UVs over the whole face, for the app to put a photograph on."""
    blk(par, w, 0.0011, h, 0, 0, 0, M['plate-glass'])
    node, m = _fr(par)
    a, b, y = w / 2 - 0.0015, h / 2 - 0.0015, 0.0014
    quad = [(-a, y, b), (a, y, b), (a, y, -b), (-a, y, -b)]
    ob = _obj(name, [P(*(m @ Vector(v))) for v in quad], [(0, 1, 2, 3)], M['plate-emulsion'], node)
    uv = ob.data.uv_layers.new(name='UVMap')
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = c


def plate(M):
    """The plate lies in its open wooden holder, face up, 254 mm along x; datum under it."""
    st = empty('stage_plate', (0, 0, 0))
    wood, dark = M['wood'], M['pvc-black']
    W, D, t = 0.254, 0.2032, 0.022
    blk(st, W + 0.052, 0.006, D + 0.052, 0, 0, 0, wood)
    blk(st, W + 0.004, 0.0015, D + 0.004, 0, 0.006, 0, dark)
    for s in (-1, 1):
        blk(st, W + 0.052, t - 0.006, 0.024, 0, 0.006, s * (D / 2 + 0.014), wood)
        blk(st, 0.024, t - 0.0062, D + 0.004, s * (W / 2 + 0.014), 0.006, 0, wood)
        # Grooves for the dark slide, spring clips, and brass corners.
        blk(st, W, 0.0012, 0.004, 0, t, s * (D / 2 + 0.010), dark)
        blk(st, 0.012, 0.0015, 0.030, s * (W / 2 - 0.004), 0.0090, 0, M['brass'])
        for z in (-1, 1):
            blk(st, 0.020, 0.0012, 0.020, s * (W / 2 + 0.0155), t, z * (D / 2 + 0.0155), M['brass'])
            cyl(st, (s * (W / 2 + 0.0155), t + 0.001, z * (D / 2 + 0.0155)), (s * (W / 2 + 0.0155), t + 0.0024, z * (D / 2 + 0.0155)), 0.0028, M['brass'], seg=10)
    plate_mesh(at(st, 0, 0.0076, 0), M, W, D, 'plate_face')
    # The dark slide, drawn out and laid alongside.
    blk(st, W + 0.034, 0.0022, D + 0.018, W + 0.10, 0.0, 0.012, dark, yaw=rad(-4))
    blk(at(st, W + 0.10, 0, 0.012, ry=rad(-4)), 0.010, 0.012, D + 0.026, W / 2 + 0.02, 0.0, 0, wood)


def blink(M):
    """The Zeiss blink comparator on its desk. The observer sits at −z looking toward +z.
    `door_blink_lever` turns about +X, ±18°: the two views. Plates belong on the two
    `interior_blink_plate_l` / `_r` anchors, face along their +Y."""
    st = empty('stage_blink', (0, 0, 0))
    g, dk, met, wood = M['zeiss'], M['pvc-black'], M['circle'], M['wood']
    # THE DESK: oak top, two pedestals of drawers.
    top = 0.74
    blk(st, 1.70, 0.035, 0.90, 0, top - 0.035, 0, wood)
    for s in (-1, 1):
        x = s * 0.62
        blk(st, 0.42, top - 0.115, 0.78, x, 0.08, 0.02, wood)
        blk(st, 0.38, 0.08, 0.70, x, 0, 0.03, dk)
        for i in range(4):
            blk(st, 0.38, 0.135, 0.018, x, 0.10 + i * 0.148, -0.376, M['wood-pale'])
            blk(st, 0.12, 0.014, 0.018, x, 0.165 + i * 0.148, -0.392, met)
    blk(st, 0.82, 0.10, 0.018, 0, top - 0.14, -0.35, M['wood-pale'])
    blk(st, 0.82, 0.40, 0.018, 0, 0.30, 0.36, wood)
    blk(st, 1.16, 0.008, 0.58, 0, top, 0.10, M['felt'])
    # THE BASE: a cast box with knobs, and the long guide tubes out to each side.
    b = top + 0.008
    blk(st, 1.02, 0.105, 0.42, 0, b, 0.16, g)
    for s in (-1, 1):
        cyl(st, (s * 0.50, b + 0.150, 0.0), (s * 0.80, b + 0.150, 0.0), 0.036, g, seg=20)
        cyl(st, (s * 0.80, b + 0.150, 0.0), (s * 0.812, b + 0.150, 0.0), 0.038, met, seg=20)
        blk(st, 0.29, 0.004, 0.030, s * 0.655, b + 0.184, 0.0, met)
        cyl(st, (s * 0.30, b + 0.05, -0.050), (s * 0.30, b + 0.05, -0.085), 0.024, dk, seg=16)
        cyl(st, (s * 0.44, b + 0.05, -0.050), (s * 0.44, b + 0.05, -0.053), 0.016, dk, seg=14)
    # THE STAGES lean back 40°; everything on them lives in this frame, +Y out of the plates.
    lean = rad(-50)
    f = at(st, 0, b + 0.36, 0.13, rx=lean)
    # In it, −z is up the slope toward the back and +z down toward the observer.
    f = at(f, 0, 0, 0, ry=math.pi)
    hexa(f, [(-0.52, -0.045, -0.30), (0.52, -0.045, -0.30), (0.56, -0.045, 0.30), (-0.56, -0.045, 0.30),
             (-0.52, 0.0, -0.30), (0.52, 0.0, -0.30), (0.56, 0.0, 0.30), (-0.56, 0.0, 0.30)], g)
    for s, side in ((-1, 'l'), (1, 'r')):
        c = at(f, s * 0.305, 0, -0.01)
        # The rotating ring, graduated, round a lit window a little larger than a plate.
        hx, hz, ro = 0.112, 0.137, 0.235
        n = 48
        inner = []
        for k in range(n):
            a = TAU * k / n
            q = min(hx / max(1e-6, abs(math.cos(a))), hz / max(1e-6, abs(math.sin(a))))
            inner.append((q * math.cos(a), q * math.sin(a)))
        for x, z in ((hx, hz), (-hx, hz), (-hx, -hz), (hx, -hz)):
            inner[round(math.atan2(z, x) / TAU * n) % n] = (x, z)
        verts = [on(ro, TAU * k / n, y) for y in (0.0, 0.022) for k in range(n)] + [(x, y, z) for y in (0.0, 0.022) for x, z in inner]
        faces = []
        for k in range(n):
            m = (k + 1) % n
            faces += [(k, m, n + m, n + k), (2 * n + m, 2 * n + k, 3 * n + k, 3 * n + m), (n + k, n + m, 3 * n + m, 3 * n + k), (m, k, 2 * n + k, 2 * n + m)]
        solid(c, g, verts, faces, 30)
        for k in range(72):
            a = TAU * k / 72
            beam(c, on(ro - (0.016 if k % 6 else 0.026), a, 0.0226), on(ro - 0.004, a, 0.0226), 0.0014, dk, d=0.001)
        blk(c, 2 * hx - 0.002, 0.006, 2 * hz - 0.002, 0, 0.001, 0, M['light-box'])
        # Clamps at the corners and thumbscrews round the ring.
        for x, z in ((-1, -0.7), (1, -0.7), (-1, 0.7), (1, 0.7)):
            blk(c, 0.034, 0.008, 0.026, x * (hx + 0.022), 0.022, z * hz, met)
            cyl(c, (x * (hx + 0.022), 0.03, z * hz), (x * (hx + 0.022), 0.044, z * hz), 0.007, met, seg=10)
        for k in range(4):
            a = TAU * (k + 0.5) / 4 + 0.35
            cyl(c, on(ro - 0.028, a, 0.022), on(ro - 0.028, a, 0.036), 0.010, met, seg=12)
        anchor = empty(f'interior_blink_plate_{side}', (0, 0, 0), st)
        _, m = _fr(at(c, 0, 0.0085, 0, ry=math.pi / 2))
        conv = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        anchor.matrix_basis = conv @ m @ conv.inverted()
        # Slow-motion heads at the foot of each stage.
        for dx, r in ((0.12, 0.034), (0.21, 0.028)):
            cyl(f, (s * (0.305 + dx), 0.0, 0.265), (s * (0.305 + dx), 0.045, 0.265), r, g, seg=20)
            cyl(f, (s * (0.305 + dx), 0.045, 0.265), (s * (0.305 + dx), 0.062, 0.265), r * 0.9, met, seg=20)
    # THE OPTICAL BRIDGE: a carriage on two polished columns up the middle, periscope arms
    # reaching over each plate, and the box they feed.
    for s in (-1, 1):
        cyl(f, (s * 0.048, 0.055, -0.40), (s * 0.048, 0.055, 0.27), 0.015, met, seg=16)
    cyl(f, (0, 0.055, 0.04), (0, 0.055, 0.27), 0.010, dk, seg=12)
    blk(f, 0.20, 0.10, 0.05, 0, 0.0, -0.42, g)
    blk(f, 0.17, 0.05, 0.05, 0, 0.0, 0.26, g)
    blk(f, 0.225, 0.085, 0.24, 0, 0.075, -0.13, g)
    for s in (-1, 1):
        hexa(f, [(s * 0.012, 0.16, -0.235), (s * 0.112, 0.16, -0.235), (s * 0.112, 0.16, -0.075), (s * 0.012, 0.16, -0.075),
                 (s * 0.012, 0.215, -0.215), (s * 0.112, 0.215, -0.215), (s * 0.112, 0.190, -0.090), (s * 0.012, 0.190, -0.090)], g)
        cyl(f, (s * 0.110, 0.150, -0.155), (s * 0.290, 0.150, -0.155), 0.023, g, seg=18)
        cyl(f, (s * 0.300, 0.172, -0.155), (s * 0.300, 0.105, -0.155), 0.031, g, seg=20)
        cyl(f, (s * 0.300, 0.105, -0.155), (s * 0.300, 0.075, -0.155), 0.021, dk, seg=18)
        cyl(f, (s * 0.062, 0.150, -0.085), (s * 0.062, 0.150, -0.045), 0.030, g, seg=20)
        cyl(f, (s * 0.062, 0.150, -0.045), (s * 0.062, 0.150, -0.030), 0.022, dk, seg=18)
        # Filter wheels, four coloured glasses in each, on a bar across the columns.
        blk(f, 0.07, 0.016, 0.03, s * 0.055, 0.069, 0.215, g)
        cyl(f, (s * 0.075, 0.085, 0.215), (s * 0.075, 0.091, 0.215), 0.062, g, seg=28)
        for k in range(4):
            a = TAU * (k + 0.5) / 4
            x, _, z = on(0.034, a)
            cyl(f, (s * 0.075 + x, 0.091, 0.215 + z), (s * 0.075 + x, 0.0925, 0.215 + z), 0.017, M['glass'] if (k + s) % 2 else M['filter-red'], seg=14)
    cyl(f, (0, 0.20, -0.125), (0, 0.245, -0.125), 0.008, met, seg=10)
    cyl(f, (0, 0.245, -0.125), (0, 0.262, -0.125), 0.024, met, seg=18)
    # THE EYEPIECE BOX in front, its round head and binocular tubes tipped to the observer.
    fx = at(st, 0, 0, -0.205)
    extrude(fx, [(-0.115, b), (0.135, b), (0.135, b + 0.20), (0.02, b + 0.275), (-0.115, b + 0.165)], -0.12, 0.12, g, plane='zy')
    for s in (-1, 1):
        cyl(fx, (s * 0.12, b + 0.150, 0.03), (s * 0.150, b + 0.150, 0.03), 0.052, g, seg=26)
        # Focus wheels with a ball crank.
        beam(fx, (s * 0.154, b + 0.150, 0.03), (s * 0.154, b + 0.105, -0.005), 0.012, met)
        cyl(fx, (s * 0.150, b + 0.105, -0.005), (s * 0.186, b + 0.105, -0.005), 0.007, met, seg=8)
        rev(at(fx, s * 0.194, b + 0.105, -0.005), [(0, -0.014), (0.010, -0.010), (0.014, 0), (0.010, 0.010), (0, 0.014)], met, seg=14, sm=70)
    head = at(fx, 0, b + 0.205, -0.055, rx=rad(-50))
    rev(head, [(0.088, 0.0), (0.088, 0.018), (0.070, 0.034), (0.048, 0.078), (0.042, 0.098), (0, 0.098)], g, seg=32, sm=30)
    blk(head, 0.122, 0.040, 0.046, 0, 0.096, 0, g)
    for s in (-1, 1):
        cyl(head, (s * 0.032, 0.13, 0), (s * 0.032, 0.185, 0), 0.0155, g, seg=18)
        cyl(head, (s * 0.032, 0.185, 0), (s * 0.032, 0.215, 0), 0.0185, dk, seg=18)
        cyl(head, (s * 0.032, 0.215, 0), (s * 0.032, 0.2165, 0), 0.012, M['glass'], seg=14)
    cyl(fx, (0.055, b + 0.055, -0.115), (0.055, b + 0.055, -0.145), 0.020, dk, seg=16)
    cyl(fx, (-0.05, b + 0.055, -0.115), (-0.05, b + 0.055, -0.118), 0.016, met, seg=16)
    cyl(fx, (-0.05, b + 0.055, -0.118), (-0.05, b + 0.060, -0.140), 0.004, met, seg=8)
    # THE BLINK LEVER on the box's right hand side.
    lever = empty('door_blink_lever', P(-0.128, b + 0.215, -0.17), st)
    cyl(lever, (0.012, 0, 0), (-0.020, 0, 0), 0.015, met, seg=16)
    beam(lever, (-0.014, 0, 0), (-0.014, 0.085, -0.02), 0.009, met)
    rev(at(lever, -0.014, 0.094, -0.022), [(0, -0.013), (0.009, -0.009), (0.013, 0), (0.009, 0.009), (0, 0.013)], dk, seg=14, sm=70)
    # The mains lead and the lamp transformer behind.
    tube(st, [(0.46, b + 0.05, 0.37), (0.56, b + 0.02, 0.42), (0.70, b + 0.0, 0.34), (0.79, b - 0.02, 0.40), (0.80, 0.45, 0.47), (0.78, 0.02, 0.50)], 0.005, dk, seg=6)
    blk(st, 0.13, 0.10, 0.10, 0.70, b - 0.008, -0.22, M['circle'])
    blk(st, 0.10, 0.004, 0.07, 0.70, b + 0.092, -0.22, dk)


STAGES = {
    'kamiokande': kamiokande, 'pmt20': pmt20, 'pmt20_lod': pmt20_lod, 'imb': imb, 'pmt8': pmt8, 'pmt8_lod': pmt8_lod,
    'lco_astrograph': lco_astrograph, 'lco_swope': lco_swope, 'lco_dupont': lco_dupont, 'lco_magellan': lco_magellan,
    'blink': blink, 'plate': plate,
}


# At most 14 finishes to a structure.
MERGE = {
    'kamiokande': {'cable-grey': 'frame', 'rail': 'pipe', 'rock-cut': 'shotcrete', 'hut-door': 'tank', 'site-glass': 'black-sheet'},
    'imb': {'cable-grey': 'frame', 'concrete-line': 'salt-band', 'site-glass': 'black-sheet', 'hut-door': 'tank', 'liner-seam': 'pvc-black',
            'rail': 'pipe', 'nylon': 'pipe', 'salt-cut': 'concrete', 'salt-far': 'salt'},
    'lco_astrograph': {'cable': 'pvc-black'},
    'lco_swope': {'black-sheet': 'pvc-black', 'cable': 'pvc-black', 'liner-pale': 'dome-panel', 'rail': 'circle', 'roof-sheet': 'siding'},
    'lco_dupont': {'rail': 'circle', 'roof-sheet': 'dome-cream', 'site-glass': 'pvc-black', 'hazard': 'tube-yellow'},
}


def sn_materials(M):
    for name, color, rough, metal in (
        ('concrete', 0xb1ada3, 0.92, 0.0), ('concrete-line', 0x8f8b82, 0.95, 0.0), ('frame', 0x6c747a, 0.62, 0.15),
        ('deck', 0x858b8e, 0.72, 0.12), ('rail', 0xb9bec2, 0.5, 0.15), ('rail-white', 0xe6e7e4, 0.6, 0.03),
        ('hazard', 0xd9a820, 0.62, 0.02), ('tank', 0x86aaa4, 0.6, 0.06), ('pipe', 0xa9b4bb, 0.45, 0.15),
        ('black-sheet', 0x0b0c0e, 0.5, 0.0), ('liner-seam', 0x1c1e22, 0.45, 0.0), ('rock', 0x575049, 0.97, 0.0),
        ('rock-cut', 0x6f665c, 0.95, 0.0), ('shotcrete', 0x79736a, 0.96, 0.0), ('salt', 0xa09a92, 0.7, 0.0),
        ('salt-far', 0x857f78, 0.85, 0.0), ('salt-cut', 0xb8b2a9, 0.75, 0.0), ('salt-band', 0x7d766f, 0.85, 0.0), ('nylon', 0xd5dde2, 0.4, 0.0),
        ('cable', 0x1b1c1f, 0.7, 0.0), ('cable-grey', 0x787f84, 0.7, 0.0), ('hut', 0xd6d0bd, 0.75, 0.0),
        ('hut-door', 0x5d7f8c, 0.6, 0.05), ('pvc-black', 0x17181a, 0.5, 0.0), ('pmt-gold-far', 0xb9822e, 0.18, 0.35),
        ('pmt-silver', 0xb7a27c, 0.22, 0.35), ('pmt-metal', 0xc3c7ca, 0.35, 0.35), ('brass', 0xb98f3d, 0.35, 0.35),
        ('mirror', 0xc8d0d8, 0.08, 0.7), ('circle', 0xc9cdd0, 0.38, 0.25), ('block', 0xd8cfb6, 0.9, 0.0),
        ('mortar', 0xbcb39b, 0.95, 0.0), ('mount-blue', 0x4f82bd, 0.5, 0.05), ('roof-sheet', 0xdfe0dc, 0.55, 0.08),
        ('truss', 0xb7ab86, 0.7, 0.03), ('wood', 0x9a6d3a, 0.55, 0.0), ('wood-pale', 0xb38548, 0.55, 0.0),
        ('siding', 0xeceae3, 0.6, 0.03), ('dome-alu', 0xc3c9ce, 0.32, 0.35), ('dome-panel', 0xcfcbc0, 0.8, 0.0),
        ('liner-pale', 0xd2cdbf, 0.85, 0.0), ('swope-blue', 0x2c5f7d, 0.45, 0.08), ('tube-white', 0xe9e6da, 0.38, 0.03),
        ('cream', 0xe9e2cd, 0.62, 0.02), ('dome-cream', 0xf0ebdb, 0.5, 0.04), ('tan', 0xa98f70, 0.8, 0.0),
        ('fork-blue', 0x8dbad0, 0.5, 0.04), ('tube-yellow', 0xdcc75a, 0.5, 0.03), ('crane', 0xc7702a, 0.55, 0.05),
        ('oxide', 0x7c3527, 0.8, 0.02), ('zeiss', 0xa3ad98, 0.48, 0.05), ('felt', 0x3a2626, 0.98, 0.0),
        ('filter-red', 0x8a2536, 0.15, 0.1), ('plate-emulsion', 0xcfcabb, 0.35, 0.0),
    ):
        M[name] = material(name, srgb(color), rough, metal)
    M['glass'] = material('site-glass', srgb(0x1b2c36), 0.12, 0.2)
    M['lamp'] = material('lamp', srgb(0xfff2d8), 0.5, 0.0, emit=srgb(0xffe9c4), emit_strength=6.0)
    M['light-box'] = material('light-box', srgb(0xdfe6ea), 0.6, 0.0, emit=srgb(0xe8f0ff), emit_strength=1.2)
    M['pmt-gold'] = material('pmt-gold', srgb(0xb87c28), 0.10, 0.35, alpha=0.80)
    M['pmt-glass'] = material('pmt-glass', srgb(0xcfd8d2), 0.06, 0.05, alpha=0.30)
    M['plate-glass'] = material('plate-glass', srgb(0xbfd0c8), 0.05, 0.0, alpha=0.45)
    M['wls'] = material('wls', srgb(0x9fc4e6), 0.12, 0.0, alpha=0.32)
    M['wls-edge'] = material('wls-edge', srgb(0xa9d3ff), 0.3, 0.0, emit=srgb(0x6fb4ff), emit_strength=0.8)


def main():
    out = out_path('assets/sites/sn_sites.glb')
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    only = argv[argv.index('--only') + 1].split(',') if '--only' in argv else list(STAGES)
    if len(kamiokande_layout()) != 948 or len(imb_layout()) != 2048:
        raise ValueError('sn_sites: a tube layout does not add up')
    reset_scene()
    M = build_materials()
    sn_materials(M)
    for name in only:
        STAGES[name](M)
        flush(MERGE.get(name, {}))
    bpy.ops.object.select_all(action='DESELECT')
    optimise()
    for st in sorted(o.name for o in bpy.context.scene.objects if o.name.startswith('stage_')):
        tris, mats = 0, set()
        for ob in bpy.data.objects[st].children_recursive:
            if ob.type == 'MESH':
                ob.data.calc_loop_triangles()
                tris += len(ob.data.loop_triangles)
                mats.update(m.name for m in ob.data.materials if m)
        print(f'[sn_sites] {st}: {tris} triangles, {len(mats)} materials')
    export(out, 'sn_sites')


if __name__ == '__main__':
    main()

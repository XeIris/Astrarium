"""THE OBSERVATORY SPACECRAFT: Hubble and Galileo as they were in July 1994, and Fermi.

One library, assets/sites/observatory_craft.glb, with `stage_hubble`, `stage_galileo` and
`stage_fermi`, metres, each with its origin at about the centre of mass. The stage names and
the `door_<stage>_<part>` pivots are an interface; pivots carry identity rotation.
Every hull is authored in Godot axes (x, y up, z) and converted once, in `flush`.

FRAMES
  hubble   +V1 (boresight) = +Y, +V3 (sunward side, aperture-door hinge) = +Z, +V2 = -X.
  galileo  spin axis = +Y with the high-gain antenna up; the PDS rotor frame is +Zr = -Y,
           +Yr (science boom) = +Z, +Xr = +X. The RTG booms stand at 120 deg either side of +Z.
  fermi    +Z (LAT boresight) = +Y, +X (Sun side) = +Z, +Y (array axis) = +X, so a direction at
           zenith t, azimuth p (from +X towards +Y) is (sin t sin p, cos t, sin t cos p) here.

PIVOTS (radians about the axis named; 0 is the exported pose)
  door_hubble_aperture  about +X: 0 open (105 deg from closed), -105 deg closed.
  door_hubble_sa_l/_r   about X: cells face +Z at 0, (0, -sin a, cos a) at a. l is +V2 (-X).
  door_galileo_despun   about +Y: the scan platform's azimuth, +Z at 0.
  door_galileo_scan     about +X, child of despun: the cone angle; line of sight (0, cos a, sin a).
  door_fermi_sa_l/_r    about X, as Hubble's. l is Fermi -Y (-X).

SOURCES (read, and photographs looked at; nothing from them is in this file's output)
  Hubble: NASA/Lockheed "HST Servicing Mission 3B Media Reference Guide" section 5: light shield
    and forward shell 13 ft long and 10 ft across, equipment section 5 ft deep, aft shroud
    11.5 ft x 14 ft, door 10 ft opening 105 deg, the bay order clockwise from +V3 (Fig. 5-7);
    13.2 m x 4.2 m and the 2.4 m primary (ESA, NASA); SA-2 wings 12.1 m long. STS-61 and STS-82
    survey photographs (Wikimedia Commons) for everything attached to the hull.
  Galileo: PDS "GO_SPACECRAFT_DESC_INST" (4.8 m antenna, 3 m science boom, 11 m magnetometer
    boom, two banks of six thrusters, frames); the launch press kit's 5.3 m from the top of the
    low-gain antenna to the bottom of the probe; NASA's labelled orbiter diagram; KSC-89PC and
    PIA23616 photographs. Probe: nose radius 0.222 m, 44.86 deg half angle (Milos), 1.25 m.
  Fermi: the detector directions of Meegan et al. 2009, ApJ 702, 791, Table 1, as listed by NASA's
    HESPERIA archive; 2.8 m tall and 15 m across the arrays (NASA); 2008 Astrotech photographs.
    The LAT's 1.8 m x 0.72 m is the commonly quoted size, not checked against a drawing.

ESTIMATES (read from photographs against the sizes above; no part is a survey)
  Hubble: centre of mass 5.4 m from the aft bulkhead, all fittings, masts, rails and blankets,
    and the optics' spacing (4.9 m from primary to secondary).
  Galileo: the shape of the jammed antenna (free ribs 40 deg from the tower, three held 9 deg
    from it) and the azimuth of the held ribs, the 3.9 m bus shade, the 120 deg boom spacing,
    every instrument box, and the second low-gain antenna folded along its RTG boom.
  Fermi: detector positions on the bus (their directions are the published ones), panel sizes,
    the high-gain antenna and its boom, the 0.92 m height of the LAT's outer blanket.

Under 250k triangles a craft.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import empty, material, reset_scene, smooth
from common import M, build_materials, export, optimise, out_path, srgb

TAU = math.tau
RAD = math.radians


class Fr:
    """A pivot node and a placement inside it. Primitives append to one mesh per node and
    material, so thousands of rivets and rods cost no Blender objects."""

    def __init__(self, node, m=None):
        self.node, self.m = node, m or Matrix.Identity(4)

    def at(self, o=(0, 0, 0), x=(1, 0, 0), y=(0, 1, 0)):
        """A child placement whose local x and y axes point along the vectors given."""
        X = Vector(x).normalized()
        Y = Vector(y)
        Y = (Y - X * X.dot(Y)).normalized()
        m = Matrix((X, Y, X.cross(Y))).transposed().to_4x4()
        m.translation = Vector(o)
        return Fr(self.node, self.m @ m)

    def aim(self, o, d, side=(0, 1, 0)):
        """A child placement with local +y along d and local x square to `side`."""
        D, S = Vector(d).normalized(), Vector(side)
        if abs(D.dot(S.normalized())) > 0.98:
            S = Vector((0, 0, 1)) if abs(D.z) < 0.9 else Vector((1, 0, 0))
        return self.at(o, D.cross(S), D)


BATCH = {}
FOIL_TILE = 1.1            # metres covered by one repeat of the crumpled-foil relief


def pivot(name, o, parent):
    return Fr(empty(name, (o[0], -o[2], o[1]), parent.node if parent else None))


def add(fr, verts, faces, mat, uvs=None, soft=False):
    """uvs: one (u, v) per vertex, or None for a box projection where the material needs one."""
    key = (fr.node.name, mat, soft)
    V, F, U = BATCH.setdefault(key, ([], [], []))
    base = len(V)
    m = fr.m
    V.extend((m @ Vector(p))[:] for p in verts)
    for f in faces:
        # Tangents are only exported for triangles and quads; every n-gon here is convex.
        fan = [f] if len(f) < 5 else [(f[0], f[i], f[i + 1]) for i in range(1, len(f) - 1)]
        F.extend(tuple(base + i for i in q) for q in fan)
    U.extend(uvs if uvs is not None else [None] * len(verts))


def flush():
    for (node, mat, soft), (V, F, U) in BATCH.items():
        me = bpy.data.meshes.new(f'{node}_{mat}_{soft}')
        me.from_pydata([(x, -z, y) for x, y, z in V], [], F)
        me.validate()
        me.update()
        me.materials.append(M[mat])
        ob = bpy.data.objects.new(me.name, me)
        bpy.context.collection.objects.link(ob)
        ob.parent = bpy.data.objects[node]
        if soft:
            for p in me.polygons:
                p.use_smooth = True
        else:
            smooth(ob, 38)
        if mat in TEXTURED:
            layer = me.uv_layers.new(name='UVMap')
            for p in me.polygons:
                n = p.normal
                k = max(range(3), key=lambda i: abs(n[i]))
                for li in p.loop_indices:
                    vi = me.loops[li].vertex_index
                    uv = U[vi]
                    if uv is None:
                        c = me.vertices[vi].co
                        uv = [(c.y, c.z), (c.x, c.z), (c.x, c.y)][k]
                        uv = (uv[0] / FOIL_TILE, uv[1] / FOIL_TILE)
                    layer.data[li].uv = uv
    BATCH.clear()


def convex(fr, verts, faces, mat):
    """Faces of a convex solid, wound outward whatever order they are listed in."""
    c = sum((Vector(v) for v in verts), Vector()) / len(verts)
    out = []
    for f in faces:
        a, b, d = (Vector(verts[i]) for i in f[:3])
        out.append(f if (b - a).cross(d - a).dot(a - c) > 0 else f[::-1])
    add(fr, verts, out, mat)


def box(fr, w, h, d, x, y, z, mat, c=0.0):
    """Centred at (x, y, z); `c` chamfers every edge so corners catch the Sun."""
    H = (w * 0.5, h * 0.5, d * 0.5)
    S = [(a, b, e) for a in (-1, 1) for b in (-1, 1) for e in (-1, 1)]
    if c <= 0:
        verts = [(x + s[0] * H[0], y + s[1] * H[1], z + s[2] * H[2]) for s in S]
        faces = [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]
        return convex(fr, verts, faces, mat)
    c = min(c, min(H) * 0.8)
    verts, idx = [], {}
    for s in S:
        for k in range(3):
            q = [s[i] * (H[i] - (0 if i == k else c)) for i in range(3)]
            idx[s, k] = len(verts)
            verts.append((x + q[0], y + q[1], z + q[2]))
    faces = [tuple(idx[s, k] for k in range(3)) for s in S]
    for k in range(3):
        i, j = [q for q in range(3) if q != k]
        for sg in (-1, 1):
            loop = []
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                s = [0, 0, 0]
                s[k], s[i], s[j] = sg, a, b
                loop.append(idx[tuple(s), k])
            faces.append(tuple(loop))
        for a in (-1, 1):
            for b in (-1, 1):
                s0, s1 = [0, 0, 0], [0, 0, 0]
                s0[k], s1[k] = -1, 1
                s0[i] = s1[i] = a
                s0[j] = s1[j] = b
                s0, s1 = tuple(s0), tuple(s1)
                faces.append((idx[s0, i], idx[s0, j], idx[s1, j], idx[s1, i]))
    convex(fr, verts, faces, mat)


def rev(fr, prof, mat, seg=48, a0=0.0, a1=360.0, soft=False, cx=0.0, cz=0.0):
    """Revolved about local +y from (radius, y) pairs; outward where the profile climbs.
    Angles run from +z towards +x, in degrees."""
    full = abs(a1 - a0) > 359.99
    n = seg if full else seg + 1
    verts, rows, faces = [], [], []
    for r, y in prof:
        if r < 1e-7:
            rows.append((True, len(verts)))
            verts.append((cx, y, cz))
        else:
            rows.append((False, len(verts)))
            for j in range(n):
                a = RAD(a0 + (a1 - a0) * j / seg)
                verts.append((cx + r * math.sin(a), y, cz + r * math.cos(a)))
    for (p0, i0), (p1, i1) in zip(rows, rows[1:]):
        for j in range(seg):
            k = (j + 1) % n
            if p0 and p1:
                continue
            if p0:
                faces.append((i0, i1 + k, i1 + j))
            elif p1:
                faces.append((i0 + j, i0 + k, i1))
            else:
                faces.append((i0 + j, i0 + k, i1 + k, i1 + j))
    add(fr, verts, faces, mat, soft=soft)


def rod(fr, a, b, r, mat, n=8, r2=None):
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    if L < 1e-4:
        return
    rev(fr.aim(a, b - a), [(0, 0), (r, 0), (r if r2 is None else r2, L), (0, L)], mat, n)


def pipe(fr, pts, r, mat, n=6):
    """A bent tube: rods with a ball at each bend would show facets, so rings are mitred."""
    Q = [Vector(p) for p in pts]
    verts, faces = [], []
    up = Vector((0, 1, 0))
    prev = None
    for i, p in enumerate(Q):
        t = (Q[min(i + 1, len(Q) - 1)] - Q[max(i - 1, 0)]).normalized()
        if prev is None:
            s = up if abs(t.dot(up)) < 0.9 else Vector((1, 0, 0))
        else:
            s = prev
        u = (s - t * s.dot(t)).normalized()
        prev = u
        v = t.cross(u)
        for j in range(n):
            a = TAU * j / n
            verts.append(tuple(p + u * (r * math.cos(a)) + v * (r * math.sin(a))))
    for i in range(len(Q) - 1):
        for j in range(n):
            k = (j + 1) % n
            faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    faces.append(tuple(range(n - 1, -1, -1)))
    faces.append(tuple(range((len(Q) - 1) * n, len(Q) * n)))
    add(fr, verts, faces, mat)


def cp(r, th, y):
    """A point at radius r, `th` degrees from +z towards +x."""
    a = RAD(th)
    return (r * math.sin(a), y, r * math.cos(a))


def crumple(p, scale, seed=3):
    """Folded-foil relief in 0..1: triangle waves along random directions with bent phases, which
    gives flat facets meeting in creases where smooth noise gives lumps."""
    rng = np.random.default_rng(seed)
    h, total = np.zeros(p.shape[:-1]), 0.0
    for k in range(9):
        d, e, g = (q / np.linalg.norm(q) for q in rng.normal(size=(3, 3)))
        lam = scale * (2.6 * 0.80 ** k)
        w = 0.86 ** k
        t = (p @ d / lam + rng.random() + 0.75 * np.sin(p @ e * 2.1 / lam + rng.random() * 6)
             + 0.35 * np.sin(p @ g * 4.3 / lam + rng.random() * 6))
        h += w * np.abs((t % 1.0) * 2 - 1)
        total += w
    return h / total


def surf(fr, fn, nu, nv, mat, amp=0.0, scale=0.3, pin=0.06, away=(0, None, 0), seed=3, uv=None, soft=True):
    """A sheet fn(u, v) over the unit square, crumpled along its normal and pinned flat at its
    edges. `away` is a point the outside faces away from (None in y: from the axis)."""
    u, v = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1), indexing='ij')
    p = np.stack(np.broadcast_arrays(*fn(u, v)), axis=-1).astype(float)
    n = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
    flip = False
    if away is not None:
        c = np.array([away[0], 0 if away[1] is None else away[1], away[2]], float)
        d = p - c
        if away[1] is None:
            d[..., 1] = 0
        flip = float((n * d).sum()) < 0
    du = np.linalg.norm(np.diff(p, axis=0), axis=-1).sum(axis=0).mean()
    dv = np.linalg.norm(np.diff(p, axis=1), axis=-1).sum(axis=1).mean()
    if amp:
        edge = np.minimum(np.minimum(u, 1 - u) * du, np.minimum(v, 1 - v) * dv)
        w = np.clip(edge / pin, 0, 1)
        p += n * ((-1 if flip else 1) * amp * w * (0.35 + crumple(p, scale, seed) * 1.3))[..., None]
    verts = [tuple(q) for q in p.reshape(-1, 3)]
    faces = []
    for i in range(nu):
        for j in range(nv):
            a = i * (nv + 1) + j
            f = (a, a + nv + 1, a + nv + 2, a + 1)
            faces.append(f[::-1] if flip else f)
    # Projecting a crumpled sheet facet by facet would break the relief into blocks.
    # 'box' keeps the projection, for a polar sheet whose own parameters would swirl it.
    uv = uv or (0.37 * seed, 0.61 * seed, 0.37 * seed + du / FOIL_TILE, 0.61 * seed + dv / FOIL_TILE)
    uvs = None if uv == 'box' else [(uv[0] + (uv[2] - uv[0]) * a, uv[1] + (uv[3] - uv[1]) * b) for a, b in zip(u.ravel(), v.ravel())]
    add(fr, verts, faces, mat, uvs, soft)


def foil_box(fr, w, h, d, x, y, z, mat, amp=0.012, scale=0.25, cell=0.07, seed=3, skip=()):
    """A box wrapped in foil: six crumpled sheets sharing pinned edges."""
    H = (w * 0.5, h * 0.5, d * 0.5)
    for k in range(3):
        i, j = [q for q in range(3) if q != k]
        for sg in (-1, 1):
            if (k, sg) in skip:
                continue

            def fn(u, v, k=k, i=i, j=j, sg=sg):
                q = [None] * 3
                q[k] = np.full_like(u, sg * H[k])
                q[i], q[j] = (u * 2 - 1) * H[i], (v * 2 - 1) * H[j]
                return q[0] + x, q[1] + y, q[2] + z
            surf(fr, fn, max(2, int(2 * H[i] / cell)), max(2, int(2 * H[j] / cell)), mat, amp, scale,
                 min(0.05, min(H) * 0.5), (x, y, z), seed + k * 2 + sg)


def rail(fr, pts, feet, mat='oc_yellow', r=0.016):
    """An EVA handrail: the bar and its stand-offs. `feet` pairs a point index with its foot."""
    pipe(fr, pts, r, mat, 6)
    for i, foot in feet:
        rod(fr, pts[i], foot, r * 0.95, mat, 5)


def rail_arc(fr, R, y, a0, a1, off=0.075, mat='oc_yellow'):
    n = max(2, int(abs(a1 - a0) / 5))
    A = [a0 + (a1 - a0) * i / n for i in range(n + 1)]
    step = max(1, n // max(1, int(abs(a1 - a0) * RAD(1) * R / 0.55)))
    rail(fr, [cp(R + off, a, y) for a in A], [(i, cp(R - 0.01, A[i], y)) for i in sorted({*range(0, n + 1, step), n})], mat)


def rail_long(fr, R, th, y0, y1, off=0.075, mat='oc_yellow'):
    n = max(1, round(abs(y1 - y0) / 0.6))
    Y = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
    rail(fr, [cp(R + off, th, y) for y in Y], [(i, cp(R - 0.01, th, Y[i])) for i in range(n + 1)], mat)


def hoop(fr, R, y, w, h, mat, a0=0.0, a1=360.0, seg=72):
    """A flat ring standing h proud of radius R, centred on y."""
    rev(fr, [(R - 0.004, y - w / 2), (R + h, y - w / 2), (R + h, y + w / 2), (R - 0.004, y + w / 2)], mat, seg, a0, a1)


def strip(fr, R, th, y0, y1, w, h, mat):
    """A flat strip up a cylinder at `th`."""
    f = fr.at(cp(R, th, (y0 + y1) / 2), cp(1, th + 90, 0))
    box(f, w, abs(y1 - y0), h, 0, 0, h * 0.5 - 0.002, mat)


def rivets(fr, pts, normals, mat, s=0.011):
    """Four-sided studs: at orbit distance they read as the dotted lines of the riveted skin."""
    V, F = [], []
    for p, n in zip(pts, normals):
        n = Vector(n).normalized()
        t = n.cross(Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
        b = n.cross(t)
        k = len(V)
        p = Vector(p)
        V += [tuple(p + t * s), tuple(p + b * s), tuple(p - t * s), tuple(p - b * s), tuple(p + n * s * 0.8)]
        F += [(k, k + 1, k + 4), (k + 1, k + 2, k + 4), (k + 2, k + 3, k + 4), (k + 3, k, k + 4)]
    add(fr, V, F, mat)


def rivet_ring(fr, R, y, mat, pitch=0.06, a0=0.0, a1=360.0):
    n = int(RAD(a1 - a0) * R / pitch)
    A = [a0 + (a1 - a0) * i / n for i in range(n)]
    rivets(fr, [cp(R, a, y) for a in A], [cp(1, a, 0) for a in A], mat)


def rivet_line(fr, R, th, y0, y1, mat, pitch=0.06):
    n = int(abs(y1 - y0) / pitch)
    rivets(fr, [cp(R, th, y0 + (y1 - y0) * i / n) for i in range(n + 1)], [cp(1, th, 0)] * (n + 1), mat)


TEXTURED = set()


def _image(name, rgb, space):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=False)
    im.colorspace_settings.name = space
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = rgb
    im.pixels.foreach_set(px.ravel())
    im.update()
    im.pack()
    return im


def _foil_normal(size=512):
    """The crumple relief on a torus, so one tile repeats without a seam."""
    y, x = np.mgrid[0:size, 0:size] / size
    rng = np.random.default_rng(11)
    h = np.zeros((size, size))
    for k in range(16):
        kx, ky = rng.integers(-2 - k // 2, 3 + k // 2, 2)
        if kx == 0 and ky == 0:
            kx = 1
        ex, ey = rng.integers(-3, 4, 2)
        t = kx * x + ky * y + rng.random() + 0.22 * np.sin(TAU * (ex * x + ey * y) + rng.random() * 6)
        h += 0.9 ** k / math.hypot(kx, ky) * np.abs((t % 1) * 2 - 1)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * size * 0.036
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * size * 0.036
    n = np.stack((-dx, -dy, np.ones_like(dx)), -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return _image('foil_relief', n * 0.5 + 0.5, 'Non-Color')


def _hex(c):
    return np.array([(c >> 16 & 255) / 255, (c >> 8 & 255) / 255, (c & 255) / 255])


def _cells(name, cell, grid, bus, nx, ny, w=512, h=512, strings=0, seed=5):
    """One solar module: nx by ny cells, their gaps, and the bus strips joining the strings."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w]
    u, v = (x + 0.5) / w, (y + 0.5) / h
    tone = rng.uniform(0.86, 1.12, (ny, nx))[(v * ny).astype(int), (u * nx).astype(int)]
    rgb = _hex(cell)[None, None] * tone[..., None]
    fu, fv = (u * nx) % 1, (v * ny) % 1
    gap = np.maximum(np.clip((np.abs(fu - 0.5) - 0.40) / 0.08, 0, 1), np.clip((np.abs(fv - 0.5) - 0.455) / 0.04, 0, 1))
    rgb = rgb * (1 - gap[..., None]) + _hex(grid) * gap[..., None]
    # The strings snake up and down the blanket, which draws the brick pattern of the photographs.
    line = np.zeros((h, w))
    for k in range(strings):
        c, at = (k + 0.5) / strings, (0.32, 0.62, 0.47, 0.78)[k % 4]
        side = c + (0.5 if k % 2 else -0.5) / strings
        line[(np.abs(u - c) < 0.0035) & (v < at)] = 1
        line[(np.abs(u - side) < 0.0035) & (v >= at)] = 1
        line[(np.abs(v - at) < 0.007) & (u > min(c, side)) & (u < max(c, side))] = 1
    rgb = rgb * (1 - line[..., None]) + _hex(bus) * line[..., None]
    return _image(name, np.clip(rgb, 0, 1), 'sRGB')


def textured(key, color, rough, metal, normal=None, strength=1.0, albedo=None):
    m = M[key] = material(key, srgb(color), rough, metal)
    nt, bsdf = m.node_tree, m.node_tree.nodes['Principled BSDF']
    if albedo:
        t = nt.nodes.new('ShaderNodeTexImage')
        t.image = albedo
        nt.links.new(t.outputs['Color'], bsdf.inputs['Base Color'])
    if normal:
        t, c = nt.nodes.new('ShaderNodeTexImage'), nt.nodes.new('ShaderNodeNormalMap')
        t.image = normal
        c.inputs['Strength'].default_value = strength
        nt.links.new(t.outputs['Color'], c.inputs['Color'])
        nt.links.new(c.outputs['Normal'], bsdf.inputs['Normal'])
    TEXTURED.add(key)


def materials():
    foil = _foil_normal()
    textured('oc_silver', 0xcfd4d9, 0.30, 0.42, foil, 0.7)
    textured('oc_kapton', 0xc9711f, 0.30, 0.34, foil, 1.0)
    textured('oc_gold', 0xe0ab3c, 0.28, 0.40, foil, 1.0)
    textured('oc_blanket', 0x1d1b22, 0.36, 0.12, foil, 0.8)
    textured('oc_fosr', 0xc3ccd6, 0.20, 0.46, foil, 0.10)
    for key, color, rough, metal in (
            ('oc_alu', 0xb9bfc5, 0.42, 0.26), ('oc_yellow', 0xe0a41c, 0.50, 0.04), ('oc_black', 0x0a0b0d, 0.96, 0.0),
            ('oc_dark', 0x2b2e33, 0.62, 0.10), ('oc_white', 0xe8e7e2, 0.58, 0.02), ('oc_mirror', 0xdde5ec, 0.06, 0.75),
            ('oc_red', 0xc22f1e, 0.60, 0.02), ('oc_glass', 0x101a26, 0.10, 0.25), ('oc_ablator', 0x4b3b31, 0.90, 0.02),
            ('oc_wire', 0xd9a63c, 0.40, 0.35)):
        M[key] = material(key, srgb(color), rough, metal)
    M['oc_net'] = material('oc_net', srgb(0xc9983a), 0.45, 0.25, alpha=0.42)


HST_COM = 5.4                     # centre of mass, metres forward of the aft bulkhead
R_AFT, R_FWD = 2.10, 1.56
EYES = ((156, 1.72, 0.34, 0.47), (204, 1.72, 0.34, 0.47))    # star-tracker openings: deg, station, half axes
NOSE = (180, 2.38, 0.21, 0.21)


def st(s):
    """Station along V1 from the aft bulkhead to local y."""
    return s - HST_COM


def pierced(fr, R, th0, th1, s0, s1, hole, mat):
    """A cylindrical panel with an elliptical opening, and the dark shade behind it."""
    th, sc, a, b = hole
    A0, A1 = RAD(th0 - th) * R, RAD(th1 - th) * R
    ang = sorted({*(TAU * k / 40 for k in range(40)),
                  *(math.atan2(y, x) % TAU for x in (A0, A1) for y in (s0 - sc, s1 - sc))})
    V, F, n = [], [], len(ang)
    for t in (0.0, 0.3, 1.0):
        for q in ang:
            c, s = math.cos(q), math.sin(q)
            k = min((A1 if c > 0 else A0) / c if abs(c) > 1e-9 else 1e9, ((s1 if s > 0 else s0) - sc) / s if abs(s) > 1e-9 else 1e9)
            e = 1 / math.hypot(c / a, s / b)
            r = e + (k - e) * t
            V.append(cp(R, th + math.degrees(r * c / R), st(sc + r * s)))
    for i in range(2):
        for j in range(n):
            k = (j + 1) % n
            F.append((i * n + j, (i + 1) * n + j, (i + 1) * n + k, i * n + k))
    add(fr, V, F, mat, soft=True)
    # The shade: a cone running in to the tracker's lens.
    f = fr.at(cp(R, th, st(sc)), cp(1, th + 90, 0))
    W, G, m = [], [], 32
    for d, w in ((0.012, 1.05), (0.012, 1.0), (-0.12, 0.97), (-0.62, 0.42), (-0.62, 0.0)):
        for j in range(m):
            q = TAU * j / m
            x, y = a * w * math.cos(q), b * w * math.sin(q)
            if d < -0.5:
                y *= a / b
            W.append((x, y, d + math.sqrt(max(R * R - x * x, 0)) - R))
    for i in range(4):
        for j in range(m):
            k = (j + 1) % m
            G.append((i * m + j, i * m + k, (i + 1) * m + k, (i + 1) * m + j))
    add(f, W, G, 'oc_black')
    rev(f.at((0, 0, -0.60), (1, 0, 0), (0, 0, 1)), [(a * 0.30, 0), (a * 0.36, 0.02), (a * 0.36, 0.05), (a * 0.30, 0.05)], 'oc_dark', 24)
    rev(f.at((0, 0, -0.59), (1, 0, 0), (0, 0, 1)), [(a * 0.30, 0.0), (a * 0.15, 0.015), (0, 0.02)], 'oc_glass', 20)


def outline(fr, R, a0, a1, s0, s1, mat='oc_dark', w=0.012, latches=0):
    """A door drawn on the skin: its gap, and its latches down both sides."""
    for s in (s0, s1):
        hoop(fr, R, st(s), w, 0.004, mat, a0, a1, max(4, int(abs(a1 - a0) / 5)))
    for a in (a0, a1):
        strip(fr, R, a, st(s0), st(s1), w, 0.006, mat)
    for k in range(latches):
        s = s0 + (s1 - s0) * (k + 0.5) / latches
        for a, sg in ((a0, 1), (a1, -1)):
            f = fr.at(cp(R, a + sg * 1.6, st(s)), cp(1, a + 90, 0))
            box(f, 0.09, 0.05, 0.03, 0, 0, 0.014, 'oc_alu', 0.006)
            rod(f, (0, 0, 0.02), (0, 0, 0.05), 0.012, 'oc_yellow', 6)


def hubble_aft(fr):
    skin = 'oc_fosr'
    R = R_AFT
    y = lambda s: st(s)
    rev(fr, [(R, y(0)), (R, y(1.15))], skin, 120, soft=True)
    rev(fr, [(R, y(2.62)), (R, y(3.50))], skin, 120, soft=True)
    rev(fr, [(R, y(1.15)), (R, y(2.15))], skin, 93, 220, 500, soft=True)
    rev(fr, [(R, y(2.15)), (R, y(2.62))], skin, 112, 192, 528, soft=True)
    pierced(fr, R, 140, 180, 1.15, 2.15, EYES[0], skin)
    pierced(fr, R, 180, 220, 1.15, 2.15, EYES[1], skin)
    pierced(fr, R, 168, 192, 2.15, 2.62, NOSE, skin)
    for a0, a1 in ((140, 180), (180, 220)):
        outline(fr, R, a0, a1, 1.15, 2.15)
    outline(fr, R, 168, 192, 2.15, 2.61)
    # Riveted joints: rings, and a longeron every 22.5 degrees.
    for s in (0.10, 0.62, 1.12, 2.18, 2.72, 3.36):
        clear = s in (2.72, 3.36)
        rivet_ring(fr, R, y(s), 'oc_white', 0.055, 216 if clear else 0, 504 if clear else 360)
    for k in range(16):
        th = 22.5 * k
        if abs(th - 180) > 50:
            for d in (-0.7, 0.7):
                rivet_line(fr, R, th + d, y(0.12), y(3.36), 'oc_white', 0.06)
        else:
            rivet_line(fr, R, th + 0.7, y(0.12), y(1.1), 'oc_white', 0.06)
    # The axial instruments' doors, then the three fine-guidance-sensor doors.
    for a in (48, 312):
        outline(fr, R, a - 21, a + 21, 0.30, 3.30, latches=6)
        strip(fr, R, a, y(0.30), y(3.30), 0.012, 0.006, 'oc_dark')
    for a in (0, 90, 270):
        outline(fr, R, a - 17, a + 17, 2.50, 3.28, latches=3)
        foil_patch(fr, R + 0.004, a - 13, a + 13, 2.62, 3.16, 'oc_silver', 0.008)
    outline(fr, R, 112, 134, 0.35, 3.2, latches=5)
    outline(fr, R, 226, 248, 0.35, 3.2, latches=5)
    # WFPC2's radiator: a white curved plate standing off the hull over its bay at -V3.
    rev(fr, [(R + 0.015, y(2.63)), (R + 0.055, y(2.63)), (R + 0.055, y(3.43)), (R + 0.015, y(3.43))], 'oc_white', 28, 145, 215)
    for a in (145, 215):
        strip(fr, R, a, y(2.63), y(3.43), 0.03, 0.056, 'oc_alu')
    f = fr.at(cp(R + 0.055, 180, y(3.0)), cp(1, 270, 0))
    for sx in (-1, 1):
        box(f, 0.012, 0.42, 0.006, sx * 0.21, 0, 0.002, 'oc_dark')
        box(f, 0.42, 0.012, 0.006, 0, sx * 0.21, 0.002, 'oc_dark')
        rev(f.at((sx * 0.72, 0.05, 0), (1, 0, 0), (0, 0, 1)), [(0.03, -0.02), (0.03, 0.006), (0, 0.006)], 'oc_dark', 10)
    rev(f.at((0.0, 0.0, 0), (1, 0, 0), (0, 0, 1)), [(0.018, -0.02), (0.018, 0.008), (0, 0.008)], 'oc_dark', 10)

    # Rings closing each end; the aft trunnions stand on the forward one.
    hoop(fr, R, y(0.03), 0.06, 0.018, 'oc_alu', seg=96)
    hoop(fr, R, y(3.50), 0.07, 0.022, 'oc_alu', seg=96)
    for th in (90, 270):
        f = fr.at(cp(R, th, y(3.42)), cp(1, th + 90, 0))
        box(f, 0.34, 0.26, 0.12, 0, 0, 0.05, 'oc_alu', 0.02)
        rod(f, (0, 0, 0.10), (0, 0, 0.44), 0.042, 'oc_alu', 14)
        for sx in (-1, 1):
            rod(f, (sx * 0.3, -0.16, 0.0), (0, 0, 0.26), 0.018, 'oc_yellow', 6)
    # Handrails, from the STS-61 and STS-82 surveys: the aft ring, then uprights and arcs.
    for k in range(12):
        rail_arc(fr, R, y(0.10), 30 * k + 3, 30 * k + 27)
    for k in range(8):
        a = 45 * k + 5
        if abs(a - 180) > 45:
            rail_arc(fr, R, y(3.40), a, a + 34)
    rail_long(fr, R, 180, y(0.45), y(2.05))
    for a, s0, s1 in ((106, 0.4, 3.1), (254, 0.4, 3.1), (74, 0.5, 2.3), (286, 0.5, 2.3), (22, 0.4, 2.4), (338, 0.4, 2.4), (0, 0.5, 2.3),
                      (137, 0.3, 1.0), (223, 0.3, 1.0)):
        rail_long(fr, R, a, y(s0), y(s1))
    for a in (140, 208):
        rail_arc(fr, R, y(2.56), a, a + 11)
    aft_bulkhead(fr)


def foil_patch(fr, R, a0, a1, s0, s1, mat, amp, cell=0.055, scale=0.3, R1=None, seed=3):
    """A crumpled blanket on a cylinder or cone between two stations."""
    R1 = R if R1 is None else R1
    fn = lambda u, v: (lambda a, r: (r * np.sin(a), st(s0) + (s1 - s0) * v, r * np.cos(a)))(np.radians(a0 + (a1 - a0) * u), R + (R1 - R) * v)
    surf(fr, fn, max(3, int(RAD(abs(a1 - a0)) * R / cell)), max(3, int(abs(s1 - s0) / cell)), mat, amp, scale, seed=seed)


def aft_bulkhead(fr):
    R, y = R_AFT, st(0)
    b = fr.at((0, y, 0), (1, 0, 0), (0, -1, 0))      # local +y points aft; local z is -z
    fn = lambda u, v: ((0.02 + (R - 0.05) * v) * np.sin(TAU * u), 0 * u + 0.01, (0.02 + (R - 0.05) * v) * np.cos(TAU * u))
    surf(b, fn, 84, 24, 'oc_silver', 0.010, 0.45, away=(0, -5, 0), seed=9, uv='box')
    rev(b, [(R, 0), (R, 0.03), (R - 0.07, 0.03), (R - 0.07, 0.0)], 'oc_alu', 96)
    # Three support beams carry the pins the Shuttle's berthing ring latched on to.
    for a in (0, 120, 240):
        g = b.at((0, 0, 0), cp(1, a + 90, 0))
        box(g, 0.15, 0.07, 1.72, 0, 0.035, 1.12, 'oc_alu', 0.012)
        for z in (0.45, 0.85, 1.25, 1.65):
            box(g, 0.2, 0.012, 0.04, 0, 0.072, z, 'oc_white')
        box(g, 0.24, 0.12, 0.24, 0, 0.06, 1.62, 'oc_alu', 0.02)
        rod(g, (-0.17, 0.20, 1.62), (0.17, 0.20, 1.62), 0.032, 'oc_alu', 12)
        for s in (-1, 1):
            box(g, 0.035, 0.18, 0.10, s * 0.15, 0.14, 1.62, 'oc_alu', 0.008)
    rev(b, [(0.26, 0.0), (0.26, 0.09), (0.19, 0.10), (0, 0.10)], 'oc_alu', 32)
    # The aft low-gain antenna, a spiral on a cone.
    g = b.at((0.0, 0.10, 0.0))
    rev(g, [(0.10, 0), (0.10, 0.03), (0.085, 0.05), (0.03, 0.30), (0, 0.32)], 'oc_white', 20)
    for k in range(5):
        r = 0.09 - 0.011 * k
        rev(g, [(r - 0.004, 0.07 + 0.045 * k), (r + 0.004, 0.075 + 0.045 * k), (r - 0.004, 0.085 + 0.045 * k)], 'oc_dark', 16)
    # Vents, umbilical plates, sun sensors and the harness between them.
    for a, r, q in ((28, 1.35, 0.24), (-28, 1.35, 0.24), (150, 1.30, 0.24), (92, 1.30, 0.24), (208, 1.30, 0.24), (268, 1.30, 0.24), (60, 0.62, 0.12), (180, 0.66, 0.12)):
        c = cp(r, a, 0.0)
        g = b.at(c)
        rev(g, [(q, 0), (q, 0.035), (q - 0.03, 0.045), (q - 0.03, 0.028), (0, 0.028)], 'oc_alu', 28)
        rivets(g, [cp(q - 0.05, 30 * k, 0.029) for k in range(12)], [(0, 1, 0)] * 12, 'oc_dark', 0.012)
    for a, r in ((12, 0.85), (132, 0.95)):
        g = b.at(cp(r, a, 0), cp(1, a + 90, 0))
        box(g, 0.42, 0.06, 0.26, 0, 0.03, 0, 'oc_alu', 0.01)
        for i in range(4):
            for j in range(2):
                rev(g.at((-0.14 + 0.095 * i, 0.06, -0.06 + 0.12 * j)), [(0.032, 0), (0.032, 0.03), (0.022, 0.03), (0.022, 0.012), (0, 0.012)], 'oc_dark', 12)
    for a in (75, 195, 315):
        g = b.at(cp(1.92, a, 0), cp(1, a + 90, 0))
        box(g, 0.14, 0.10, 0.10, 0, 0.05, 0, 'oc_alu', 0.01)
        box(g, 0.07, 0.006, 0.05, 0, 0.103, 0, 'oc_glass')
    for pts in ([cp(0.85, 20, .05), cp(1.1, 48, .05), cp(1.0, 80, .04), cp(0.62, 100, .04), cp(0.3, 60, .05)],
                [cp(0.95, 140, .05), cp(1.05, 165, .04), cp(0.8, 188, .04), cp(0.4, 170, .05)],
                [cp(1.92, 75, .05), cp(1.7, 58, .035), cp(1.2, 62, .035), cp(0.9, 30, .05)],
                [cp(1.92, 195, .05), cp(1.72, 220, .035), cp(1.75, 262, .035), cp(1.92, 315, .05)]):
        P2 = [tuple(Vector(p).lerp(Vector(q), t)) for p, q in zip(pts, pts[1:]) for t in (0, .33, .66)] + [pts[-1]]
        pipe(b, P2, 0.014, 'oc_white', 6)


def hubble_bays(fr):
    """The equipment section: ten bays and two trunnion bays, clockwise from +V3 seen from aft."""
    ap, half = 2.03, 2.03 * math.tan(RAD(15))
    s0, s1 = 3.54, 5.00
    h, mid = s1 - s0, (s0 + s1) / 2
    names = {15: 8, 45: 9, 75: 10, 105: 0, 135: 1, 165: 2, 195: 3, 225: 4, 255: 0, 285: 5, 315: 6, 345: 7}
    ring = [cp(ap / math.cos(RAD(15)), 30 * k, 0) for k in range(12)]
    V = [(p[0], st(s), p[2]) for s in (s0, s1) for p in ring]
    add(fr, V, [(k, (k + 1) % 12, 12 + (k + 1) % 12, 12 + k) for k in range(12)], 'oc_dark')
    for th, bay in names.items():
        f = fr.at(cp(ap, th, st(mid)), cp(1, th + 90, 0))
        W = half * 2
        # The machined frame round each door.
        for sx in (-1, 1):
            box(f, 0.075, h, 0.05, sx * (half - 0.03), 0, 0.02, 'oc_alu', 0.01)
        for sy in (-1, 1):
            box(f, W, 0.075, 0.05, 0, sy * (h / 2 - 0.03), 0.02, 'oc_alu', 0.01)
        dw, dh = W - 0.17, h - 0.17
        if bay in (2, 3):
            # The battery bays: a bare plate forward of a bank of slatted radiator louvres.
            box(f, dw, dh, 0.03, 0, 0, 0.022, 'oc_fosr', 0.008)
            box(f, dw * 0.86, dh * 0.42, 0.02, 0, dh * 0.24, 0.045, 'oc_white', 0.004)
            for k in range(14):
                g = f.at(((k - 6.5) * dw * 0.058, dh * 0.24, 0.062), (0.94, 0, 0.34))
                box(g, dw * 0.055, dh * 0.38, 0.006, 0, 0, 0, 'oc_mirror')
            for sx in (-1, 1):
                box(f, 0.02, dh * 0.46, 0.035, sx * dw * 0.44, dh * 0.24, 0.05, 'oc_alu')
            for sy in (0.45, 0.03):
                box(f, dw * 0.9, 0.02, 0.035, 0, dh * sy, 0.05, 'oc_alu')
            rows, cols = 3, 6
        elif bay == 4:
            box(f, dw, dh, 0.03, 0, 0, 0.022, 'oc_fosr', 0.008)
            rows, cols = 7, 6
        else:
            fn = lambda u, v, f=f: ((u - 0.5) * dw, (v - 0.5) * dh, 0.03 + 0.03 * (1 - (2 * u - 1) ** 4) * (1 - (2 * v - 1) ** 4))
            surf(f, fn, 22, 28, 'oc_silver', 0.018, 0.33, away=(0, 0, -5), seed=20 + bay * 3 + th)
            rows = cols = 0
        for i in range(cols):
            for j in range(rows):
                y = (-0.42 + 0.84 * j / (rows - 1)) * dh if bay == 4 else (-0.42 + 0.36 * j / (rows - 1)) * dh
                rivets(f, [((i - (cols - 1) / 2) * dw * 0.17, y, 0.037)], [(0, 0, 1)], 'oc_dark', 0.014)
        if bay in (6, 9):
            # The reaction wheels are too deep for the bay: their door bulges.
            for sx in (-1, 1):
                rev(f.at((sx * 0.22, 0.12 * sx, 0.05), (1, 0, 0), (0, 0, 1)), [(0.24, 0), (0.21, 0.06), (0.12, 0.095), (0, 0.105)], 'oc_silver', 28)
        # Door bolts, a hinge pair and the door's own handrail.
        for sx in (-1, 1):
            for t in (-0.38, 0, 0.38):
                g = f.at((sx * (half - 0.095), t * h, 0.045), (1, 0, 0), (0, 0, 1))
                rev(g, [(0.022, -0.01), (0.022, 0.018), (0, 0.018)], 'oc_yellow' if t else 'oc_alu', 8)
        if bay in (0, 1, 5, 7, 8, 10):
            x = half - 0.16
            rail(f, [(x, -0.4, 0.11), (x, 0.4, 0.11)], [(0, (x, -0.4, 0.03)), (1, (x, 0.4, 0.03))])
    hoop(fr, 2.045, st(5.00), 0.06, 0.05, 'oc_alu', seg=96)
    for a in range(8, 360, 60):
        rail_arc(fr, 2.09, st(5.0), a, a + 44, 0.06)
    # The forward frame, closing the ring in to the shell on the +V3 half.
    rev(fr, [(2.05, st(5.0)), (1.75, st(5.06)), (1.58, st(5.30))], 'oc_silver', 60, -92, 92)


def hubble_ota_bays(fr):
    """The telescope's own electronics: a half ring of blanketed boxes on the -V3 side of the
    forward shell, where every survey photograph shows it."""
    s0, s1 = 5.03, 5.76
    for k in range(6):
        th = 105 + 30 * k
        a0, a1 = 2.00, 1.93
        f = fr.at((0, 0, 0), cp(1, th + 90, 0))
        w0, w1 = a0 * math.tan(RAD(15)), a1 * math.tan(RAD(15))
        fn = lambda u, v: ((2 * u - 1) * (w0 + (w1 - w0) * v), st(s0) + (s1 - s0) * v, a0 + (a1 - a0) * v)
        surf(f, fn, 20, 14, 'oc_silver', 0.022, 0.30, seed=40 + k)
        # The deck in to the shell, and the frame between boxes.
        V = [((w1), st(s1), a1), (-w1, st(s1), a1), (-0.40, st(s1 + 0.05), 1.55), (0.40, st(s1 + 0.05), 1.55)]
        add(f, V, [(1, 0, 3, 2)], 'oc_silver')
        for sx in (-1, 1):
            rod(f, (sx * w0, st(s0), a0 + 0.012), (sx * w1, st(s1), a1 + 0.012), 0.016, 'oc_alu', 6)
        rod(f, (-w1, st(s1), a1 + 0.01), (w1, st(s1), a1 + 0.01), 0.018, 'oc_yellow' if k % 2 else 'oc_alu', 6)
        box(f, 0.26, 0.10, 0.03, 0.05, st(5.40), 1.985, 'oc_alu', 0.006)
        for i in range(4):
            box(f, 0.02, 0.02, 0.012, -0.04 + 0.06 * i, st(5.40), 2.003, 'oc_dark')
    for th in (90, 270):
        f = fr.at((0, 0, 0), cp(1, th + 90, 0))
        V = [(0, st(s0), 1.55), (0, st(s0), 2.07), (0, st(s1), 2.0), (0, st(s1 + 0.05), 1.55)]
        add(f, V, [(0, 1, 2, 3)] if th == 90 else [(3, 2, 1, 0)], 'oc_silver')


def hubble_shell(fr):
    """The forward shell and the light shield, blanketed between external hoops."""
    R = R_FWD
    hoops = [5.12, 5.78, 6.42, 7.06, 7.70, 8.34, 8.98]
    for i, (a, b) in enumerate(zip(hoops, hoops[1:])):
        for k in range(4):
            foil_patch(fr, R, 90 * k + 8 * i, 90 * k + 90 + 8 * i, a, b, 'oc_silver', 0.016, 0.056, 0.48, seed=60 + 7 * i + k)
    for s in hoops[1:]:
        hoop(fr, R + 0.012, st(s), 0.035, 0.016, 'oc_alu', seg=80)
    shield = [8.98, 9.66, 10.34, 11.02, 11.70, 12.38, 12.94]
    for i, (a, b) in enumerate(zip(shield, shield[1:])):
        for k in range(3):
            a0 = 120 * k + 15 * (i % 2)
            foil_patch(fr, R + 0.01, a0, a0 + 120, a, b, 'oc_silver', 0.011, 0.056, 0.55, seed=90 + 7 * i + k)
    for s in shield[1:-1]:
        hoop(fr, R + 0.02, st(s), 0.02, 0.008, 'oc_white', seg=80)
    for th in (30, 100, 150, 210, 260, 330):
        strip(fr, R + 0.02, th, st(5.9), st(12.9), 0.03, 0.012, 'oc_white')
    hoop(fr, R, st(8.98), 0.09, 0.05, 'oc_alu', seg=80)
    rev(fr, [(R + 0.01, st(12.92)), (R + 0.045, st(12.92)), (R + 0.045, st(13.0)), (R - 0.06, st(13.0)), (R - 0.06, st(12.92))], 'oc_alu', 96)

    # Four magnetic torquers: 2.5 m bars held off the shell, tilted across it.
    for th in (45, 135, 225, 315):
        f = fr.at(cp(R + 0.20, th, st(7.35)), cp(1, th + 90, 0))
        c, s = math.cos(RAD(24)), math.sin(RAD(24))
        rod(f, (-1.25 * c, -1.25 * s, 0), (1.25 * c, 1.25 * s, 0), 0.030, 'oc_white', 12)
        for t in (-1.25, 1.25):
            rod(f, (t * c, t * s, 0), (t * c * 1.02, t * s * 1.02, 0), 0.038, 'oc_dark', 10)
        for t in (-0.5, 0.5):
            zz = math.sqrt(R * R - (t * c) ** 2) - R - 0.20
            rod(f, (t * c, t * s, 0), (t * c, t * s, zz), 0.022, 'oc_alu', 6)
            box(f, 0.09, 0.09, 0.05, t * c, t * s, 0, 'oc_alu', 0.01)
    # Grapple fixtures, where the arm took hold.
    for th in (128, 232):
        f = fr.at(cp(R + 0.22, th, st(6.12)), cp(1, th + 90, 0)).at((0, 0, 0), (1, 0, 0), (0, 0, 1))
        rev(f, [(0, -0.02), (0.28, -0.02), (0.28, 0.0), (0, 0.0)], 'oc_white', 36)
        for k in range(3):
            g = f.at((0, 0, 0), cp(1, 120 * k + 90, 0))
            box(g, 0.05, 0.035, 0.18, 0, 0.018, 0.13, 'oc_alu', 0.006)
        rod(f, (0, 0, 0), (0, 0.24, 0), 0.012, 'oc_alu', 8)
        rev(f.at((0, 0.24, 0)), [(0, 0), (0.024, 0.004), (0.024, 0.02), (0, 0.024)], 'oc_alu', 12)
        box(f, 0.05, 0.10, 0.012, 0, 0.05, 0.31, 'oc_white')
        for k in range(3):
            rod(f, cp(0.2, 120 * k + 60, -0.02), cp(0.12, 120 * k + 60, -0.24), 0.018, 'oc_alu', 6)
    # Scuff plates on their yellow struts, and the array latches beside them.
    for th in (90, 270):
        for s, L in ((9.35, 0.74), (6.35, 0.52)):
            f = fr.at(cp(R + 0.02, th, st(s)), cp(1, th + 90, 0))
            tips = [(-0.16, 0, L), (0.16, 0, L)]
            for sx in (-1, 1):
                for sy in (-1, 1):
                    zz = math.sqrt(R * R - (sx * 0.30) ** 2) - R
                    rod(f, (sx * 0.30, sy * 0.42, zz), tips[0 if sx < 0 else 1], 0.017, 'oc_yellow', 6)
                rod(f, (sx * 0.30, 0.42, -0.02), tips[1 if sx < 0 else 0], 0.013, 'oc_yellow', 6)
            box(f, 0.46, 0.30, 0.02, 0, 0, L + 0.005, 'oc_alu', 0.006)
            rod(f, tips[0], tips[1], 0.02, 'oc_yellow', 6)
        for s in (7.9, 11.3):
            f = fr.at(cp(R + 0.02, th, st(s)), cp(1, th + 90, 0))
            box(f, 0.24, 0.20, 0.14, 0, 0, 0.06, 'oc_alu', 0.02)
            box(f, 0.08, 0.26, 0.10, 0.05, 0, 0.17, 'oc_dark', 0.015)
            rod(f, (-0.10, 0.0, 0.10), (-0.10, 0.0, 0.26), 0.025, 'oc_yellow', 8)
    # High-gain antenna latches on the +-V3 lines of the light shield.
    for th in (0, 180):
        for s in (9.9, 11.0):
            f = fr.at(cp(R + 0.02, th, st(s)), cp(1, th + 90, 0))
            for sx in (-1, 1):
                box(f, 0.05, 0.12, 0.12, sx * 0.09, 0, 0.05, 'oc_alu', 0.01)
            rod(f, (-0.12, 0, 0.09), (0.12, 0, 0.09), 0.014, 'oc_dark', 6)
    # Handrails.
    for a in (62, 118, 242, 298):
        rail_long(fr, R + 0.03, a, st(5.95), st(8.8))
        rail_long(fr, R + 0.03, a, st(9.2), st(12.6))
    for a in (24, 336):
        rail_long(fr, R + 0.03, a, st(6.0), st(12.2))
    for s in (8.55, 12.72):
        for a in (15, 75, 135, 195, 255, 315):
            rail_arc(fr, R + 0.03, st(s), a, a + 32)
    # Magnetometers under the foil caps fitted in December 1993, sun sensors, the forward
    # low-gain antenna on its waveguide.
    for th in (150, 210):
        f = fr.at(cp(R + 0.02, th, st(12.35)), cp(1, th + 90, 0))
        foil_box(f, 0.30, 0.34, 0.24, 0, 0, 0.11, 'oc_silver', 0.02, 0.16, 0.05, seed=int(th))
        rod(f, (0, -0.17, 0.05), (0, -0.7, 0.03), 0.014, 'oc_white', 6)
    for th in (40, 320):
        f = fr.at(cp(R + 0.03, th, st(12.75)), cp(1, th + 90, 0))
        box(f, 0.14, 0.12, 0.09, 0, 0, 0.04, 'oc_alu', 0.01)
        box(f, 0.06, 0.05, 0.006, 0, 0, 0.088, 'oc_glass')
    f = fr.at(cp(R + 0.10, 285, st(12.98)))
    rev(f, [(0, 0), (0.09, 0), (0.09, 0.03), (0.03, 0.27), (0, 0.29)], 'oc_white', 20)
    strip(fr, R + 0.035, 285, st(9.1), st(12.98), 0.05, 0.04, 'oc_alu')
    worm(fr, R + 0.045, 180, 11.62)


def worm(fr, R, th, s, h=0.46):
    """The red NASA logotype of the light shield, upright with +V1 up, read from -V3."""
    def arc(cx, cy, r, a0, a1, n=8):
        return [(cx + r * math.cos(RAD(a0 + (a1 - a0) * i / n)), cy + r * math.sin(RAD(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    q = 0.16
    N = [(0, 0), (0, 1 - q)] + arc(q, 1 - q, q, 180, 20) + [(0.62 - q * 1.94, q * 0.66)] + arc(0.62 - q, q, q, 200, 360) + [(0.62, 1)]
    A = [(0, 0), (0.24, 1 - q)] + arc(0.38, 1 - q, 0.14, 180, 0) + [(0.76, 0)]
    S = [(0, 0), (0.44, 0)] + arc(0.44, 0.25, 0.25, -90, 90) + [(0.24, 0.5)] + arc(0.24, 0.75, 0.25, 270, 90) + [(0.62, 1.0)]
    x = 0.0
    letters = []
    for L, w in ((N, 0.62), (A, 0.76), (S, 0.69), (A, 0.76)):
        letters.append([(px + x, py) for px, py in L])
        x += w + 0.17
    x -= 0.17
    t = 0.075
    for L in letters:
        L = [(((px - x / 2) * h), py * h) for px, py in L]
        V, F = [], []
        for i, p in enumerate(L):
            a, b = Vector(L[max(i - 1, 0)]), Vector(L[min(i + 1, len(L) - 1)])
            d = (b - a).normalized()
            n = Vector((-d.y, d.x)) * (t / 2)
            for sg in (1, -1):
                # Text runs towards -x for a reader at -z.
                u = p[0] + sg * n.x
                V.append(cp(R, th + math.degrees(u / R), st(s) + p[1] + sg * n.y))
        for i in range(len(L) - 1):
            F.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
        a, b, c = (Vector(V[i]) for i in F[0][:3])
        if (b - a).cross(c - a).dot(Vector((a.x, 0, a.z))) < 0:
            F = [f[::-1] for f in F]
        add(fr, V, F, 'oc_red')


def hubble_optics(fr):
    """What shows down the tube: ten baffles, the main baffle, the secondary and the mirror."""
    Ri = R_FWD - 0.05
    rev(fr, [(Ri, st(13.0)), (Ri, st(9.0)), (1.36, st(8.95)), (1.36, st(4.1)), (0, st(4.05))], 'oc_black', 72)
    for k in range(10):
        s = 9.25 + 0.38 * k
        rev(fr, [(Ri, st(s)), (Ri - 0.10, st(s + 0.03)), (Ri, st(s + 0.012))], 'oc_dark', 72)
    for k in range(14):
        s = 4.7 + 0.30 * k
        rev(fr, [(1.36, st(s)), (1.29, st(s + 0.03)), (1.36, st(s + 0.012))], 'oc_dark', 64)
    # The 2.4 m primary, radius of curvature 11.04 m, with its central hole.
    prof = [(0.30 + 0.90 * i / 14, st(4.35) + (0.30 + 0.90 * i / 14) ** 2 / 22.08) for i in range(15)]
    rev(fr, prof[::-1], 'oc_mirror', 72, soft=True)
    rev(fr, [(1.2, st(4.12)), (1.2, prof[-1][1])], 'oc_alu', 64)
    # The central baffle, then the secondary on its four vanes 4.9 m in front of the primary.
    rev(fr, [(0.31, st(4.35)), (0.20, st(7.3)), (0.185, st(7.3)), (0.29, st(4.35))], 'oc_dark', 32)
    for k in range(9):
        s = 4.6 + 0.3 * k
        r = 0.31 - 0.11 * (s - 4.35) / 2.95
        rev(fr, [(r, st(s)), (r + 0.03, st(s + 0.015)), (r, st(s + 0.03))], 'oc_dark', 28)
    s = 9.25
    rev(fr, [(0.33, st(s - 0.45)), (0.22, st(s - 0.02)), (0.22, st(s + 0.32)), (0.12, st(s + 0.40)), (0, st(s + 0.40))], 'oc_dark', 32)
    rev(fr, [(0.0, st(s)), (0.155, st(s - 0.01)), (0.17, st(s))], 'oc_mirror', 28)
    for k in range(4):
        f = fr.at((0, st(s + 0.13), 0), cp(1, 45 + 90 * k + 90, 0))
        box(f, 0.016, 0.24, 1.26, 0, 0, 0.83, 'oc_dark')
    rev(fr, [(1.44, st(s)), (1.38, st(s)), (1.38, st(s + 0.26)), (1.44, st(s + 0.26))], 'oc_dark', 64)


def hubble_door(root):
    """Hinged at +V3: the open door is a sunshade on the sunward side."""
    node = pivot('door_hubble_aperture', (0, st(13.06), R_FWD + 0.20), root)
    open_ = RAD(105)
    f = node.at((0, 0, 0), (1, 0, 0), (0, math.cos(open_), math.sin(open_)))
    r, zc = 1.62, -(R_FWD + 0.20)
    prof = [(r, -0.06), (r, zc)] + [(r * math.cos(a), zc - r * math.sin(a)) for a in (math.pi * i / 40 for i in range(1, 40))] + [(-r, zc), (-r, -0.06)]
    n = len(prof)
    t = 0.05
    V = [(x, t, z) for x, z in prof] + [(x, 0, z) for x, z in prof]
    add(f, V[:n], [tuple(range(n))], 'oc_fosr')
    add(f, V[n:], [tuple(range(n - 1, -1, -1))], 'oc_black')
    add(f, V, [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], 'oc_alu')
    # Taped quilting over the outer face, stiffeners and the hinge arms.
    for k in range(-2, 3):
        x = k * 0.54
        z1 = zc - math.sqrt(max(r * r - x * x, 0)) + 0.03
        box(f, 0.02, 0.006, abs(z1 + 0.08), x, t + 0.001, (z1 - 0.08) / 2, 'oc_white')
    for z in (-0.6, -1.2, -1.8, -2.4, -2.9):
        w = r if z > zc else math.sqrt(max(r * r - (z - zc) ** 2, 0))
        box(f, 2 * w - 0.05, 0.006, 0.02, 0, t + 0.002, z, 'oc_white')
    for sx in (-1, 1):
        box(f, 0.09, 0.07, 0.62, sx * 0.62, t + 0.03, -0.30, 'oc_alu', 0.012)
        rod(f, (sx * 0.62 - 0.09, 0, 0), (sx * 0.62 + 0.09, 0, 0), 0.045, 'oc_alu', 14)
    rail(f, [(-0.35, t + 0.08, -0.5), (0.35, t + 0.08, -0.5)], [(0, (-0.35, t, -0.5)), (1, (0.35, t, -0.5))])
    # Fixed side: hinge supports, the drive motor and its blanket.
    y, z = st(13.06), R_FWD + 0.20
    for sx in (-1, 1):
        for dx in (-0.12, 0.12):
            box(root, 0.03, 0.42, 0.24, sx * 0.62 + dx, y - 0.16, z - 0.07, 'oc_alu', 0.008)
        box(root, 0.30, 0.10, 0.16, sx * 0.62, y - 0.36, z - 0.09, 'oc_alu', 0.012)
    foil_box(root, 0.52, 0.30, 0.22, 0, y - 0.20, z - 0.04, 'oc_silver', 0.02, 0.18, 0.05, seed=77)
    rod(root, (-0.62, y, z), (0.62, y, z), 0.022, 'oc_alu', 10)


def dish(fr, r, depth, mat_in, mat_out, seg=40, thick=0.02):
    """A paraboloid opening along local +y from its vertex."""
    prof = [(r * i / 12, depth * (i / 12) ** 2) for i in range(13)]
    rev(fr, prof[::-1], mat_in, seg)
    rev(fr, [(q, y - thick) for q, y in prof] + [(r, depth)], mat_out, seg)


def hubble_hga(fr, th, look):
    """A high-gain antenna deployed on its mast, square to V1."""
    y0 = st(6.08)
    f = fr.at(cp(R_FWD, th, y0), cp(1, th + 90, 0)).at((0, 0, 0), (1, 0, 0), (0, 0, 1))    # local +y outward
    box(f, 0.34, 0.24, 0.30, 0, 0.12, 0, 'oc_alu', 0.02)
    rod(f, (-0.26, 0.20, 0), (0.26, 0.20, 0), 0.085, 'oc_alu', 18)
    foil_box(f, 0.44, 0.20, 0.36, 0, 0.06, 0, 'oc_silver', 0.02, 0.2, 0.06, seed=int(th) + 5)
    L0, L1 = 0.24, 4.02
    box(f, 0.075, L1 - L0, 0.075, 0, (L0 + L1) / 2, 0, 'oc_white', 0.012)
    for k in range(11):
        box(f, 0.105, 0.03, 0.105, 0, L0 + 0.1 + (L1 - L0 - 0.2) * k / 10, 0, 'oc_alu', 0.006)
    pipe(f, [(0.055, L0, 0.02), (0.058, 1.6, 0.03), (0.058, 2.9, 0.03), (0.055, L1, 0.02)], 0.012, 'oc_dark', 6)
    # The twin-axis gimbal, then the dish it aims.
    box(f, 0.17, 0.16, 0.17, 0, L1 + 0.05, 0, 'oc_alu', 0.02)
    rod(f, (-0.16, L1 + 0.10, 0), (0.16, L1 + 0.10, 0), 0.06, 'oc_dark', 14)
    rod(f, (0, L1 + 0.10, 0), (0, L1 + 0.36, 0), 0.055, 'oc_alu', 12)
    box(f, 0.15, 0.13, 0.15, 0, L1 + 0.34, 0, 'oc_kapton', 0.015)
    pipe(f, [(0.10, L1 - 0.05, 0.05), (0.20, L1 + 0.10, 0.10), (0.17, L1 + 0.26, 0.10), (0.07, L1 + 0.34, 0.05)], 0.012, 'oc_white', 6)
    hub = Vector((0, L1 + 0.34, 0))
    g = f.aim(hub, look)
    rod(g, (0, 0, 0), (0, 0.17, 0), 0.045, 'oc_alu', 12)
    d = g.at((0, 0.17, 0))
    rev(d, [(0, 0), (0.16, 0.0), (0.12, 0.06)], 'oc_alu', 24)
    dish(d.at((0, 0.03, 0)), 0.65, 0.27, 'oc_dark', 'oc_dark', 48)
    rev(d.at((0, 0.30, 0)), [(0.655, -0.008), (0.665, 0), (0.655, 0.008), (0.645, 0)], 'oc_alu', 48)
    rod(d, (0, 0.03, 0), (0, 0.36, 0), 0.014, 'oc_white', 8)
    rev(d.at((0, 0.36, 0)), [(0, 0), (0.05, 0.0), (0.055, 0.03), (0, 0.04)], 'oc_white', 16)


def bellows(fr, a, b, r, mat):
    """The aluminised-Teflon sleeves added to SA-2's booms to stop their thermal snap."""
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    n = int(L / 0.075)
    prof = [(r * (1.0 if i % 2 else 0.68), L * i / n) for i in range(n + 1)]
    rev(fr.aim(a, b - a), [(0, 0)] + prof + [(0, L)], mat, 7)


def hubble_wing(root, sx):
    """An ESA SA-2 wing: two flexible blankets unrolled from a drum between bi-stem booms."""
    name = 'door_hubble_sa_' + ('l' if sx < 0 else 'r')
    X0 = 2.16
    node = pivot(name, (sx * X0, st(4.72), 0), root)
    # Mirror by a half turn about y so +x always runs outboard, and undo it for the cells' side.
    f = node if sx > 0 else node.at((0, 0, 0), (-1, 0, 0))
    front = 1 if sx > 0 else -1
    xi, xo = 3.45 - X0, 6.30 - X0                       # the booms, inboard and outboard
    b0, b1 = xi + 0.22, xo - 0.24                       # blanket edges: 2.39 m
    # The mast: a tube through its clamps, cable loop and swing handle.
    rod(f, (0.02, 0, 0), (xi, 0, 0), 0.045, 'oc_alu', 14)
    for x, r in ((0.06, 0.12), (0.17, 0.10), (0.36, 0.065), (0.55, 0.065), (0.74, 0.065), (0.98, 0.085)):
        rod(f, (x, 0, 0), (x + 0.055, 0, 0), r, 'oc_alu', 16)
    box(f, 0.16, 0.22, 0.16, 0.24, 0, 0, 'oc_alu', 0.02)
    pipe(f, [(0.30, -0.10, 0.04), (0.42, -0.19, 0.05), (0.80, -0.20, 0.05), (1.02, -0.17, 0.05), (1.08, -0.05, 0.04)], 0.017, 'oc_white', 7)
    pipe(f, [(0.72, 0.06, 0), (0.74, 0.20, 0), (1.08, 0.20, 0), (1.10, 0.06, 0)], 0.013, 'oc_white', 6)
    # The drum: storage roller, cushion roller and their end plates.
    rod(f, (b0 - 0.04, 0, 0), (b1 + 0.04, 0, 0), 0.105, 'oc_kapton', 24)
    rod(f, (b0 - 0.04, 0, -front * 0.15), (b1 + 0.04, 0, -front * 0.15), 0.05, 'oc_dark', 14)
    for y in (-0.135, 0.135):
        box(f, b1 - b0 + 0.06, 0.035, 0.05, (b0 + b1) / 2, y, 0, 'oc_wire', 0.008)
    for x in (b0 - 0.06, b1 + 0.06):
        box(f, 0.035, 0.36, 0.34, x, 0, -front * 0.05, 'oc_alu', 0.02)
    for x in (xi, xo):
        # Boom cassettes and their motors.
        box(f, 0.15, 0.30, 0.17, x, 0, 0, 'oc_alu', 0.02)
        rod(f, (x, 0, -front * 0.08), (x, 0, -front * 0.24), 0.05, 'oc_dark', 14)
        for s in (-1, 1):
            rod(f, (x, s * 0.15, 0), (x, s * 0.24, 0), 0.042, 'oc_dark', 12)
            bellows(f, (x, s * 0.24, 0), (x, s * 6.0, 0), 0.029, 'oc_white')
    pipe(f, [(xo + 0.08, -0.12, 0), (xo + 0.20, -0.10, 0), (xo + 0.20, 0.10, 0), (xo + 0.08, 0.12, 0)], 0.013, 'oc_yellow', 6)
    for s in (-1, 1):
        # Five panel assemblies a side; the face towards +z carries cells, the back is Kapton.
        y0, y1 = 0.155, 5.80
        for k in range(5):
            a, b = y0 + (y1 - y0) * k / 5, y0 + (y1 - y0) * (k + 1) / 5
            for side, mat, dz in ((1, 'oc_cell_front', 0.004), (-1, 'oc_cell_back', -0.004)):
                fn = lambda u, v: (b0 + (b1 - b0) * u, s * (a + 0.012 + (b - a - 0.024) * v),
                                   front * (dz + 0.035 * np.sin(np.pi * (a + (b - a) * v - y0) / (y1 - y0))
                                            + 0.010 * np.sin(np.pi * v) * (2 * u - 1)))
                surf(f, fn, 6, 4, mat, away=(0, 0, -front * side * 50), uv=(0, 0, 1, 1))
            z = front * 0.035 * math.sin(math.pi * k / 5)
            if k:
                box(f, b1 - b0, 0.026, 0.012, (b0 + b1) / 2, s * a, z, 'oc_wire')
        # The tensioned end bar, its springs, and the spreader joining the boom tips.
        box(f, b1 - b0 + 0.02, 0.05, 0.03, (b0 + b1) / 2, s * 5.82, 0, 'oc_wire', 0.006)
        for q in (0.28, 0.70):
            box(f, (b1 - b0) * 0.30, 0.13, 0.012, b0 + (b1 - b0) * q, s * 5.92, 0, 'oc_wire')
        for q in (0.04, 0.09, 0.47, 0.51, 0.91, 0.96):
            x = b0 + (b1 - b0) * q
            rod(f, (x, s * 5.84, 0), (x, s * 6.0, 0), 0.011, 'oc_dark', 6)
            box(f, 0.045, 0.05, 0.04, x, s * 5.95, 0, 'oc_dark', 0.006)
        box(f, xo - xi + 0.05, 0.028, 0.045, (xi + xo) / 2, s * 6.02, 0, 'oc_alu', 0.006)
        for x in (xi, xo):
            box(f, 0.06, 0.07, 0.07, x, s * 6.01, 0, 'oc_alu', 0.01)
    # The drive housing on the hull, inboard of the pivot.
    y = st(4.72)
    box(root, 0.22, 0.40, 0.40, sx * 2.05, y, 0, 'oc_alu', 0.03)
    foil_box(root, 0.16, 0.52, 0.52, sx * 2.03, y, 0, 'oc_silver', 0.02, 0.2, 0.06, seed=30 + sx)


def hubble():
    fr = pivot('stage_hubble', (0, 0, 0), None)
    hubble_aft(fr)
    hubble_bays(fr)
    hubble_ota_bays(fr)
    hubble_shell(fr)
    hubble_optics(fr)
    hubble_door(fr)
    hubble_hga(fr, 0, (0.75, 0.35, 0.45))
    hubble_hga(fr, 180, (-0.55, 0.30, 0.70))
    hubble_wing(fr, -1)
    hubble_wing(fr, 1)


GAL_BOOM_Y = 0.72                 # science boom height
STUCK = 200.0                     # azimuth of the ribs still held to the tower


def rib_angle(th):
    """A rib's angle from the tower, degrees: three held near it, their neighbours dragged."""
    d = abs((th - STUCK + 180) % 360 - 180)
    return 9 + 31 * min(1.0, max(0.0, (d - 22) / 62)) ** 0.7


def rib_point(th, t, f=2.1, r0=0.36, y0=1.50):
    """A point t of the way along a rib: the deployed paraboloid's meridian swung up on its hinge."""
    r, y = (2.4 - r0) * t, ((r0 + (2.4 - r0) * t) ** 2 - r0 ** 2) / (4 * f)
    chord = math.degrees(math.atan2((2.4 ** 2 - r0 ** 2) / (4 * f), 2.4 - r0))
    a = RAD(90 - rib_angle(th) - chord)
    return cp(r0 + r * math.cos(a) - y * math.sin(a), th, y0 + r * math.sin(a) + y * math.cos(a))


def galileo_antenna(fr):
    """The 4.8 m umbrella as it jammed in April 1991."""
    rev(fr, [(0.0, 1.30), (0.52, 1.30), (0.52, 1.36), (0.42, 1.42), (0.42, 1.52), (0.30, 1.56), (0.30, 1.60)], 'oc_dark', 40)
    A = [20.0 * k for k in range(18)]
    for i, th in enumerate(A):
        P = [Vector(rib_point(th, t / 12)) for t in range(13)]
        pipe(fr, P, 0.021, 'oc_dark', 6)
        rod(fr, cp(0.36, th - 3, 1.50), cp(0.36, th + 3, 1.50), 0.035, 'oc_alu', 8)
        # The push rod from the ballscrew carrier, and the stand-off pins up the rib.
        rod(fr, cp(0.27, th, 1.58), rib_point(th, 0.10), 0.010, 'oc_alu', 6)
        for t in (0.3, 0.55, 0.8):
            q = Vector(rib_point(th, t))
            rod(fr, q, q + Vector(cp(-0.05, th, 0.03)), 0.012, 'oc_alu', 5)
        th1 = A[(i + 1) % 18] + (360 if i == 17 else 0)
        P1 = [Vector(rib_point(th1, t / 12)) for t in range(13)]
        a0 = np.array([p[:] for p in P])
        a1 = np.array([p[:] for p in P1])

        def web(u, v, a0=a0, a1=a1, i=i):
            """Slack gauze: it hangs in from the chord by what the closed ribs leave spare."""
            t = v * 12
            k = np.minimum(t.astype(int), 11)
            w = (t - k)[..., None]
            p = (a0[k] * (1 - w) + a0[k + 1] * w) * (1 - u[..., None]) + (a1[k] * (1 - w) + a1[k + 1] * w) * u[..., None]
            r = np.hypot(p[..., 0], p[..., 2])
            sag = np.sin(np.pi * u) * v ** 1.3 * (0.17 + 0.035 * np.sin(9 * v + i * 2.1))
            s = np.maximum(r - sag, 0.30) / np.maximum(r, 1e-6)
            y = p[..., 1] - 0.10 * np.sin(np.pi * u) * v ** 4
            return p[..., 0] * s, y, p[..., 2] * s
        surf(fr, web, 8, 14, 'oc_net', 0.02, 0.35, away=None, seed=i)
        # The cord net that shaped it.
        for t in (0.22, 0.38, 0.54, 0.69, 0.84, 1.0):
            u = np.linspace(0, 1, 7)
            q = np.stack(web(u, np.full(7, t)), -1)
            pipe(fr, [tuple(x) for x in q], 0.0055 if t < 1 else 0.009, 'oc_wire', 4)
        for c in (0.33, 0.67):
            v = np.linspace(0.12, 1, 9)
            q = np.stack(web(np.full(9, c), v), -1)
            pipe(fr, [tuple(x) for x in q], 0.0045, 'oc_wire', 4)
    # The tower in its black wrap, the subreflector, the tip shade and the first low-gain antenna.
    surf(fr, lambda u, v: ((0.215 - 0.055 * v) * np.sin(TAU * u), 1.58 + 1.30 * v, (0.215 - 0.055 * v) * np.cos(TAU * u)),
         30, 22, 'oc_blanket', 0.010, 0.18, seed=5)
    for y in (1.62, 2.25, 2.88):
        hoop(fr, 0.215 - 0.055 * (y - 1.58) / 1.30, y, 0.03, 0.012, 'oc_alu', seg=28)
    for k in range(4):
        rod(fr, cp(0.15, 90 * k + 45, 2.88), cp(0.13, 90 * k + 45, 3.16), 0.014, 'oc_dark', 6)
        rod(fr, cp(0.15, 90 * k + 45, 2.88), cp(0.13, 90 * k + 135, 3.16), 0.009, 'oc_dark', 6)
    rev(fr, [(0, 2.90), (0.05, 2.90), (0.10, 2.99), (0.10, 3.02), (0, 3.02)], 'oc_white', 24)
    for k in range(18):
        rev(fr.at(cp(0.17, 20 * k, 3.06)), [(0, -0.02), (0.012, -0.02), (0.012, 0.03), (0, 0.03)], 'oc_alu', 6)
    rev(fr, [(0, 3.10), (0.19, 3.10), (0.19, 3.16), (0, 3.16)], 'oc_dark', 28)
    rev(fr.at((0, 0, 0)), [(0, 3.17), (0.27, 3.17), (0.275, 3.185), (0.27, 3.20), (0.10, 3.23), (0, 3.23)], 'oc_blanket', 8)
    rod(fr, (0, 3.22, 0), (0, 3.36, 0), 0.045, 'oc_alu', 14)
    rev(fr, [(0, 3.35), (0.075, 3.35), (0.075, 3.41), (0.05, 3.44), (0.05, 3.50), (0.065, 3.51), (0.065, 3.535), (0, 3.55)], 'oc_white', 20)


def lattice(fr, a, b, w, bays, mat, r=0.012, sides=3, r_web=None):
    """A straight lattice boom with `sides` longerons a distance w from its axis."""
    a, b = Vector(a), Vector(b)
    f, L = fr.aim(a, b - a), (b - a).length
    C = [cp(w, 360 * k / sides, 0) for k in range(sides)]
    for k in range(sides):
        p, q = C[k], C[(k + 1) % sides]
        rod(f, p, (p[0], L, p[2]), r, mat, 5)
        for i in range(bays + 1):
            y = L * i / bays
            rod(f, (p[0], y, p[2]), (q[0], y, q[2]), r_web or r * 0.7, mat, 4)
            if i < bays:
                y1 = L * (i + 1) / bays
                s, e = (p, q) if (i + k) % 2 else (q, p)
                rod(f, (s[0], y, s[2]), (e[0], y1, e[2]), (r_web or r * 0.7) * 0.8, mat, 4)
    return f, L


def galileo_rtg(fr, th):
    """A general-purpose heat source generator, 1.14 m by 0.42 m, at the end of its boom."""
    y = 0.05
    d = cp(1, th, 0)
    for dy in (-0.30, 0.42):
        for da in (-11, 11):
            rod(fr, cp(1.10, th + da, y + dy), cp(1.62, th + da * 0.45, y + (0.16 if dy > 0 else -0.16)), 0.024, 'oc_dark', 8)
    box(fr.at(cp(1.64, th, y), cp(1, th + 90, 0)), 0.36, 0.40, 0.08, 0, 0, 0, 'oc_alu', 0.02)
    lattice(fr, cp(1.68, th, y), cp(3.62, th, y), 0.20, 6, 'oc_dark', 0.016, 4)
    f = fr.aim(cp(3.66, th, y), d)
    box(f, 0.40, 0.05, 0.40, 0, -0.01, 0, 'oc_alu', 0.015)
    rev(f, [(0, 0.04), (0.105, 0.04), (0.125, 0.10), (0.125, 1.12), (0.105, 1.18), (0, 1.18)], 'oc_white', 32)
    for k in range(8):
        g = f.at((0, 0, 0), cp(1, 45 * k + 90, 0))
        box(g, 0.008, 0.98, 0.095, 0, 0.61, 0.168, 'oc_white')
        for yy in (0.16, 0.61, 1.06):
            box(g, 0.03, 0.05, 0.03, 0, yy, 0.135, 'oc_alu', 0.006)
    for yy in (0.10, 0.61, 1.12):
        hoop(f, 0.125, yy, 0.03, 0.014, 'oc_alu', seg=32)
    rev(f, [(0.0, 1.18), (0.05, 1.18), (0.05, 1.23), (0, 1.24)], 'oc_alu', 14)
    # The foil shade that keeps the generator's heat off the instruments, hung from the boom.
    s = fr.at(cp(3.25, th, y), cp(1, th + 90, 0))
    surf(s, lambda u, v: ((2 * u - 1) * (0.42 - 0.17 * v), 0.40 - 1.05 * v, 0 * u + 0.02), 16, 18, 'oc_gold', 0.014, 0.22, away=(0, 0, -5), seed=8)
    surf(s, lambda u, v: ((2 * u - 1) * (0.42 - 0.17 * v), 0.40 - 1.05 * v, 0 * u - 0.02), 16, 18, 'oc_gold', 0.014, 0.22, away=(0, 0, 5), seed=9)
    E = [(-0.42, 0.40, 0), (0.42, 0.40, 0), (0.25, -0.65, 0), (-0.25, -0.65, 0)]
    for p, q in zip(E, E[1:] + E[:1]):
        rod(s, p, q, 0.024, 'oc_dark', 6)
    pipe(fr, [cp(1.2, th + 7, y - 0.10), cp(1.7, th + 5, y - 0.23), cp(2.6, th + 3.5, y - 0.17), cp(3.62, th + 2, y - 0.16)], 0.014, 'oc_white', 6)


def galileo_thrusters(fr, sx):
    """Six 10 N thrusters on a cantilever, with the plume shields that face the antenna and RTGs."""
    c = Vector((sx * 2.02, 0.06, 0))
    for y, z in ((0.34, 0.42), (0.34, -0.42), (-0.30, 0.36), (-0.30, -0.36)):
        rod(fr, (sx * 1.06, y, z), c + Vector((-sx * 0.10, 0.10 if y > 0 else -0.10, 0.10 if z > 0 else -0.10)), 0.022, 'oc_dark', 8)
    f = fr.at(c, (0, 0, -sx), (0, 1, 0))                      # local z points outboard
    foil_box(f, 0.34, 0.40, 0.24, 0, 0, 0, 'oc_blanket', 0.012, 0.14, 0.05, seed=4 + sx)
    for x, y, d in ((-0.17, 0.12, (-1, 0.1, 0.25)), (0.17, 0.12, (1, 0.1, 0.25)), (-0.17, -0.10, (-1, -0.2, 0.25)),
                    (0.17, -0.10, (1, -0.2, 0.25)), (0.0, 0.20, (0, 1, 0.35)), (0.0, -0.20, (0, -1, 0.2))):
        g = f.aim((x, y, 0.02), d)
        rev(g, [(0, 0), (0.030, 0), (0.030, 0.05), (0.013, 0.07), (0.036, 0.15), (0.032, 0.15), (0.010, 0.08), (0, 0.08)], 'oc_alu', 14)
    box(f, 0.62, 0.012, 0.50, 0, 0.44, -0.02, 'oc_blanket')
    for x in (-0.24, -0.08, 0.08, 0.24):
        box(f, 0.02, 0.016, 0.50, x, 0.445, -0.02, 'oc_white')
    for x in (-0.14, 0.14):
        rod(f, (x, 0.18, -0.06), (x, 0.44, -0.06), 0.012, 'oc_alu', 6)


def galileo_rotor(fr):
    """The spun section: propulsion module, electronics bus and its black sunshade."""
    lobe = lambda a: 1.03 + 0.17 * np.abs(np.cos(2 * (a - math.pi / 4))) ** 1.4
    for k in range(8):
        a0, a1 = RAD(45 * k), RAD(45 * k + 45)

        def wall(u, v, a0=a0, a1=a1):
            a = a0 + (a1 - a0) * u
            r = lobe(a) - 0.15 * np.abs(2 * v - 1) ** 3.0
            return r * np.sin(a), -0.44 + 0.88 * v, r * np.cos(a)
        surf(fr, wall, 16, 16, 'oc_blanket', 0.020, 0.26, seed=10 + k)
        # The lace follows the wall's own bulge.
        lace = []
        for v in np.linspace(0, 1, 9):
            x, y, z = (float(q) for q in wall(np.array(0.0), np.array(v)))
            k = 1 + 0.008 / math.hypot(x, z)
            lace.append((x * k, y, z * k))
        pipe(fr, lace, 0.010, 'oc_white', 5)
    for y0, y1, s in ((-0.44, -0.47, 1), (0.44, 0.47, -1)):
        cap = lambda u, v: ((0.40 + (lobe(TAU * u) - 0.15 - 0.40) * v) * np.sin(TAU * u), y1 + (y0 - y1) * v, (0.40 + (lobe(TAU * u) - 0.15 - 0.40) * v) * np.cos(TAU * u))
        surf(fr, cap, 64, 8, 'oc_blanket', 0.010, 0.25, away=(0, 40 * s, 0), seed=22)
    # The electronics bus: eight bays behind louvred doors.
    ap, half = 0.76, 0.76 * math.tan(RAD(22.5))
    V = [cp(ap / math.cos(RAD(22.5)), 45 * k + 22.5, y) for y in (0.45, 1.02) for k in range(8)]
    add(fr, V, [(k, (k + 1) % 8, 8 + (k + 1) % 8, 8 + k) for k in range(8)] + [tuple(range(8, 16))], 'oc_dark')
    for k in range(8):
        f = fr.at(cp(ap, 45 * k, 0.735), cp(1, 45 * k + 90, 0))
        box(f, half * 1.84, 0.50, 0.03, 0, 0, 0.012, 'oc_blanket' if k in (0, 4) else 'oc_alu', 0.008)
        if k not in (0, 4):
            for j in range(9):
                g = f.at((0, -0.20 + 0.05 * j, 0.036), (1, 0, 0), (0, 0.9, 0.35))
                box(g, half * 1.55, 0.042, 0.005, 0, 0, 0, 'oc_mirror')
            for x in (-half * 0.81, 0, half * 0.81):
                box(f, 0.016, 0.44, 0.03, x, 0, 0.04, 'oc_alu')
    # The shade: gores between eight battens, open over the science boom's canister.
    prof = [(0.50, 1.10), (1.18, 1.17), (1.95, 1.30)]
    for k in range(16):
        a0 = 22.5 * k
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            for up in (1, -1):
                fn = lambda u, v: ((r0 + (r1 - r0) * v) * np.sin(np.radians(a0 + 22.5 * u)), y0 + (y1 - y0) * v + 0.012 * up, (r0 + (r1 - r0) * v) * np.cos(np.radians(a0 + 22.5 * u)))
                surf(fr, fn, 8, 9, 'oc_blanket', 0.012, 0.30, away=(0, -60 * up, 0), seed=30 + k)
        rod(fr, cp(0.50, a0, 1.118), cp(1.18, a0, 1.188), 0.009, 'oc_white', 5)
        rod(fr, cp(1.18, a0, 1.188), cp(1.95, a0, 1.318), 0.009, 'oc_white', 5)
        for r, y in prof[1:]:
            rod(fr, cp(r, a0, y + 0.012), cp(r, a0 + 22.5, y + 0.012), 0.016 if r > 1.5 else 0.009, 'oc_dark' if r > 1.5 else 'oc_white', 6)
        if k % 2 == 0:
            rod(fr, cp(0.80, a0, 0.98), cp(1.18, a0, 1.15), 0.012, 'oc_dark', 6)
            rod(fr, cp(1.02, a0, 0.42), cp(1.80, a0, 1.255), 0.012, 'oc_dark', 6)
    rev(fr, [(0.72, 1.02), (0.50, 1.10), (0.50, 1.31)], 'oc_blanket', 32)
    # Star scanner, sun sensors and the harness on the bus's upper edge.
    g = fr.aim(cp(1.02, 45, 0.62), cp(1, 45, 0.25))
    rev(g, [(0, 0), (0.09, 0), (0.09, 0.22), (0.13, 0.42), (0.12, 0.42), (0.08, 0.22), (0, 0.22)], 'oc_blanket', 20)
    rod(fr, cp(0.76, 45, 0.60), cp(1.04, 45, 0.62), 0.03, 'oc_alu', 8)


def galileo_boom(fr):
    """The science boom out to 3 m, and the magnetometer boom unfurled from its canister to 11 m."""
    y = GAL_BOOM_Y
    for sx in (-1, 1):
        rod(fr, (sx * 0.30, y + 0.16, 0.74), (sx * 0.17, y + 0.16, 2.55), 0.020, 'oc_dark', 8)
        rod(fr, (sx * 0.30, y - 0.16, 0.74), (sx * 0.17, y - 0.16, 2.55), 0.020, 'oc_dark', 8)
        rod(fr, (sx * 0.55, 0.30, 1.0), (sx * 0.17, y - 0.16, 2.1), 0.018, 'oc_dark', 8)
        for i in range(4):
            z0, z1 = 0.74 + 0.45 * i, 0.74 + 0.45 * (i + 1)
            x0, x1 = 0.30 - 0.032 * i, 0.30 - 0.032 * (i + 1)
            rod(fr, (sx * x0, y - 0.16, z0), (sx * x1, y + 0.16, z1), 0.012, 'oc_dark', 6)
            rod(fr, (sx * x1, y - 0.16, z1), (sx * x1, y + 0.16, z1), 0.012, 'oc_dark', 6)
    for i in range(5):
        x, z = 0.30 - 0.032 * i, 0.74 + 0.45 * i
        for dy in (-0.16, 0.16):
            rod(fr, (-x, y + dy, z), (x, y + dy, z), 0.012, 'oc_dark', 6)
    # Dust detector, plasma analyser, energetic-particle detector and heavy-ion counter.
    g = fr.aim((0.36, y - 0.02, 1.55), (0.85, -0.45, 0.3))
    rev(g, [(0, 0), (0.15, 0.02), (0.215, 0.12), (0.215, 0.36), (0.20, 0.36), (0.20, 0.14), (0, 0.06)], 'oc_gold', 32)
    rod(fr, (0.24, y - 0.02, 1.52), (0.38, y - 0.02, 1.56), 0.04, 'oc_alu', 10)
    foil_box(fr, 0.34, 0.30, 0.34, -0.42, y, 1.70, 'oc_blanket', 0.012, 0.14, 0.05, seed=3)
    for k in range(3):
        rev(fr.aim((-0.59, y - 0.08 + 0.08 * k, 1.70), (-1, 0, 0)), [(0.05, -0.02), (0.05, 0.03), (0.035, 0.03), (0, 0.0)], 'oc_alu', 14)
    foil_box(fr, 0.30, 0.26, 0.36, 0.38, y + 0.02, 2.25, 'oc_blanket', 0.012, 0.14, 0.05, seed=6)
    rev(fr.aim((0.53, y + 0.02, 2.25), (1, 0.2, 0)), [(0, 0), (0.085, 0), (0.085, 0.12), (0.06, 0.12), (0.05, 0.02), (0, 0.02)], 'oc_alu', 20)
    box(fr, 0.20, 0.20, 0.16, -0.31, y, 2.30, 'oc_gold', 0.02)
    rev(fr.aim((-0.41, y, 2.30), (-1, 0, 0)), [(0, 0), (0.06, 0), (0.06, 0.06), (0.04, 0.06), (0, 0.02)], 'oc_dark', 16)
    # The canister and the boom.
    f = fr.aim((0, y, 2.50), (0, 0, 1))
    rev(f, [(0, 0), (0.235, 0), (0.235, 0.46), (0.255, 0.46), (0.255, 0.50), (0.19, 0.50), (0.19, 0.44), (0, 0.44)], 'oc_blanket', 36)
    for q in (0.03, 0.25, 0.44):
        hoop(f, 0.235, q, 0.03, 0.01, 'oc_alu', seg=36)
    lattice(fr, (0, y, 2.94), (0, y, 11.0), 0.125, 42, 'oc_white', 0.0075, 3, 0.0055)
    for z in (6.75, 10.9):
        foil_box(fr, 0.20, 0.17, 0.20, 0, y + (0.0 if z > 10 else 0.20), z, 'oc_silver', 0.010, 0.10, 0.035, seed=int(z))
    # The plasma-wave dipole at the tip, 6.6 m from end to end.
    box(fr, 0.16, 0.12, 0.10, 0, y, 11.04, 'oc_alu', 0.015)
    for sx in (-1, 1):
        rod(fr, (sx * 0.06, y, 11.04), (sx * 0.20, y, 11.04), 0.022, 'oc_white', 8)
        rod(fr, (sx * 0.20, y, 11.04), (sx * 3.30, y, 11.04), 0.0085, 'oc_alu', 6, 0.004)
    pipe(fr, [(0.0, y + 0.13, 2.98), (0.0, y + 0.135, 7.0), (0.0, y + 0.13, 10.9)], 0.007, 'oc_dark', 5)


def galileo_probe(fr):
    """The entry probe: a 44.86 deg sphere-cone, nose down, in its adapter."""
    rn, ha, R, nose = 0.222, RAD(44.86), 0.625, -1.75
    prof = [(rn * math.sin(a), nose + rn * (1 - math.cos(a))) for a in np.linspace(0, math.pi / 2 - ha, 9)]
    r1, y1 = prof[-1]
    ys = y1 + (R - 0.02 - r1) / math.tan(ha)
    prof += [(r1 + (R - 0.02 - r1) * t, y1 + (ys - y1) * t) for t in (0.33, 0.66, 1.0)]
    prof += [(R, ys + 0.025), (R, ys + 0.06), (R - 0.02, ys + 0.075)]
    rev(fr, prof, 'oc_ablator', 72)
    back = [(R - 0.02, ys + 0.075), (0.57, ys + 0.10), (0.46, ys + 0.20), (0.30, ys + 0.285), (0, nose + 0.86)]
    rev(fr, back, 'oc_gold', 48)
    top = ys + 0.10
    rev(fr, [(0.60, top - 0.03), (0.665, top - 0.03), (0.665, top + 0.03), (0.60, top + 0.03)], 'oc_alu', 64)
    for k in range(6):
        a = 60 * k + 15
        for d in (-22, 22):
            rod(fr, cp(0.635, a, top + 0.02), cp(0.56, a + d, -0.78), 0.016, 'oc_dark', 7)
        box(fr.at(cp(0.65, a, top), cp(1, a + 90, 0)), 0.09, 0.08, 0.07, 0, 0, 0.01, 'oc_alu', 0.012)
    for k in range(3):
        rod(fr, cp(0.632, 120 * k + 75, ys + 0.03), cp(0.655, 120 * k + 75, ys + 0.03), 0.02, 'oc_alu', 8)


def galileo_despun(root):
    d = pivot('door_galileo_despun', (0, 0, 0), root)
    # The bearing, then the despun electronics in gold and black.
    rev(d, [(0.0, -0.46), (0.50, -0.46), (0.50, -0.52), (0.42, -0.53), (0.42, -0.58), (0.60, -0.60)], 'oc_alu', 48)
    for k in range(8):
        f = d.at((0, 0, 0), cp(1, 45 * k + 90, 0))
        ap = 0.60 * math.cos(RAD(22.5))
        w = ap * math.tan(RAD(22.5))
        surf(f, lambda u, v: ((2 * u - 1) * w, -0.80 + 0.20 * v, ap + 0 * u), 9, 5, 'oc_gold' if k % 2 else 'oc_blanket', 0.012, 0.15, pin=0.03, seed=50 + k)
    add(d, [cp(0.60, 45 * k + 22.5, -0.80) for k in range(8)], [tuple(range(7, -1, -1))], 'oc_dark')
    add(d, [cp(0.60, 45 * k + 22.5, -0.60) for k in range(8)], [tuple(range(8))], 'oc_dark')
    galileo_probe(d)
    # The scan platform's arm.
    sy, sz = -0.80, 1.78
    for sx in (-1, 1):
        rod(d, (sx * 0.24, -0.64, 0.50), (sx * 0.10, sy + 0.05, 1.42), 0.024, 'oc_dark', 8)
        rod(d, (sx * 0.24, -0.78, 0.50), (sx * 0.10, sy - 0.05, 1.42), 0.024, 'oc_dark', 8)
        rod(d, (sx * 0.24, -0.78, 0.50), (sx * 0.17, sy + 0.02, 0.96), 0.014, 'oc_dark', 6)
    box(d, 0.30, 0.17, 0.10, 0, sy, 1.44, 'oc_alu', 0.02)
    # The yoke: a fork round the platform, its actuator on the +x side.
    box(d, 1.10, 0.07, 0.06, 0, sy, 1.44, 'oc_alu', 0.012)
    for sx in (-1, 1):
        box(d, 0.05, 0.12, 0.40, sx * 0.55, sy, 1.62, 'oc_alu', 0.012)
        rod(d, (sx * 0.52, sy, sz), (sx * 0.66, sy, sz), 0.075, 'oc_dark', 18)
    s = pivot('door_galileo_scan', (0, sy, sz), d)
    rod(s, (-0.52, 0, 0), (0.52, 0, 0), 0.035, 'oc_alu', 12)
    box(s, 0.92, 0.42, 0.045, 0, 0.02, 0.045, 'oc_alu', 0.01)
    # Imaging: the Voyager-type 1500 mm telescope, its white sunshade and the camera head behind.
    t = s.at((-0.24, 0, 0.215))
    surf(t, lambda u, v: (0.135 * np.sin(TAU * u), -0.25 + 0.55 * v, 0.135 * np.cos(TAU * u)), 30, 18, 'oc_gold', 0.009, 0.13, pin=0.03, seed=61)
    rev(t, [(0, -0.25), (0.135, -0.25)], 'oc_dark', 30)
    rev(t, [(0.135, 0.30), (0.145, 0.30), (0.145, 0.52), (0.132, 0.52), (0.132, 0.20), (0, 0.20)], 'oc_white', 32)
    rev(t, [(0, 0.23), (0.05, 0.23), (0.05, 0.30), (0, 0.30)], 'oc_dark', 16)
    rev(t, [(0.125, 0.205), (0.055, 0.215)], 'oc_glass', 28)
    foil_box(t, 0.24, 0.20, 0.22, 0, -0.35, 0, 'oc_blanket', 0.010, 0.12, 0.045, seed=62)
    # The near-infrared spectrometer: a boxed telescope and the white cone of its cooler.
    t = s.at((0.17, 0, 0.22))
    foil_box(t, 0.28, 0.50, 0.26, 0, -0.06, 0, 'oc_blanket', 0.012, 0.14, 0.05, seed=63)
    rev(t, [(0, 0.18), (0.115, 0.18), (0.115, 0.36), (0.105, 0.36), (0.105, 0.22), (0, 0.22)], 'oc_white', 26)
    g = t.aim((0.02, -0.12, 0.12), (0, -0.25, 1))
    rev(g, [(0.07, 0.0), (0.17, 0.15), (0.165, 0.15), (0.065, 0.02), (0, 0.02)], 'oc_white', 28)
    # Ultraviolet spectrometer and photopolarimeter.
    t = s.at((0.415, 0, 0.17))
    box(t, 0.17, 0.34, 0.17, 0, -0.10, 0, 'oc_gold', 0.018)
    rev(t, [(0, 0.06), (0.065, 0.06), (0.065, 0.27), (0.055, 0.27), (0.055, 0.10), (0, 0.10)], 'oc_dark', 20)
    t = s.at((-0.03, 0, -0.115))
    rod(t, (0, -0.24, 0), (0, 0.26, 0), 0.072, 'oc_blanket', 22)
    rev(t, [(0.072, 0.26), (0.085, 0.26), (0.085, 0.36), (0.075, 0.36), (0.07, 0.28), (0, 0.28)], 'oc_white', 22)
    box(t, 0.16, 0.10, 0.13, 0, -0.22, 0, 'oc_gold', 0.015)
    # The probe relay antenna opposite, on its own arm.
    for sx in (-1, 1):
        rod(d, (sx * 0.24, -0.64, -0.50), (sx * 0.05, -0.88, -1.30), 0.018, 'oc_dark', 8)
        rod(d, (sx * 0.24, -0.78, -0.50), (sx * 0.05, -0.94, -1.30), 0.018, 'oc_dark', 8)
    box(d, 0.20, 0.16, 0.14, 0, -0.91, -1.34, 'oc_alu', 0.02)
    g = d.aim((0, -0.93, -1.38), (0, -0.62, -0.78))
    rod(g, (0, 0, 0), (0, 0.12, 0), 0.05, 'oc_alu', 14)
    dish(g.at((0, 0.12, 0)), 0.55, 0.17, 'oc_white', 'oc_dark', 48)
    rod(g, (0, 0.13, 0), (0, 0.42, 0), 0.022, 'oc_alu', 10)
    rev(g.at((0, 0.42, 0)), [(0, 0), (0.07, 0.0), (0.07, 0.02), (0, 0.03)], 'oc_alu', 18)


def galileo():
    fr = pivot('stage_galileo', (0, 0, 0), None)
    galileo_rotor(fr)
    galileo_antenna(fr)
    galileo_boom(fr)
    for sx in (-1, 1):
        galileo_thrusters(fr, sx)
        galileo_rtg(fr, 120 * sx)
    # The second low-gain antenna, stowed along the boom at -120 deg.
    a = Vector(cp(1.75, -120, 0.36))
    b = Vector(cp(3.35, -120, 0.36))
    rod(fr, a, b, 0.020, 'oc_alu', 8)
    for t in (0.06, 0.94):
        q = a.lerp(b, t)
        rod(fr, q, q - Vector((0, 0.19, 0)), 0.014, 'oc_alu', 6)
    rev(fr.aim(b, b - a), [(0, 0), (0.05, 0), (0.065, 0.10), (0.02, 0.13), (0, 0.20)], 'oc_white', 18)
    galileo_despun(fr)


# Meegan et al. 2009, Table 1: azimuth and zenith angle of each detector's axis, degrees.
GBM_NAI = ((45.9, 20.6), (45.1, 45.3), (58.4, 90.2), (314.9, 45.2), (303.2, 90.3), (3.4, 89.8),
           (224.9, 20.4), (224.6, 46.2), (236.6, 90.0), (135.2, 45.6), (123.7, 90.4), (183.7, 90.3))
# Where each sits on the bus, metres (x, y, z), three to a corner: estimated.
GBM_AT = ((0.70, -0.27, 0.98), (0.70, -0.72, 0.98), (0.74, -1.17, 0.92), (-0.70, -0.27, 0.98), (-0.74, -0.72, 0.92), (-0.66, -1.17, 0.94),
          (-0.70, -0.27, -0.98), (-0.70, -0.72, -0.98), (-0.74, -1.17, -0.92), (0.70, -0.27, -0.98), (0.74, -0.72, -0.92), (0.66, -1.17, -0.94))


def gbm_dir(az, zen):
    a, z = RAD(az), RAD(zen)
    return Vector((math.sin(z) * math.sin(a), math.cos(z), math.sin(z) * math.cos(a)))


def fermi_gbm(fr):
    for i, ((az, zen), at) in enumerate(zip(GBM_NAI, GBM_AT)):
        c, d = Vector(at), gbm_dir(az, zen)
        # The crystal's housing leads, the phototube follows; `at` is their middle.
        g = fr.aim(c - d * 0.13, d)
        rev(g, [(0, 0), (0.040, 0), (0.044, 0.01), (0.044, 0.15), (0.062, 0.165), (0.082, 0.185), (0.082, 0.232), (0.090, 0.235), (0.090, 0.262), (0.072, 0.262)], 'oc_white', 28)
        rev(g, [(0.072, 0.262), (0.070, 0.256), (0, 0.256)], 'oc_mirror', 28)
        for k in range(8):
            rev(g.at(cp(0.081, 45 * k, 0.262)), [(0.005, -0.002), (0.005, 0.004), (0, 0.004)], 'oc_dark', 6)
        hoop(g, 0.044, 0.05, 0.02, 0.006, 'oc_alu', seg=24)
        # A bracket back to the bus corner.
        q = c - d * 0.06
        foot = Vector((math.copysign(0.62, c.x), c.y - 0.05, math.copysign(0.71, c.z)))
        for off in (-0.05, 0.05):
            rod(fr, q, foot + Vector((off, off * 0.8, 0)), 0.013, 'oc_alu', 7)
        box(fr, 0.17, 0.15, 0.03, foot.x, foot.y, foot.z + math.copysign(0.012, c.z), 'oc_alu', 0.006)
        pipe(fr, [c - d * 0.13, c - d * 0.18, foot + Vector((0, -0.09, math.copysign(0.10, c.z))), foot + Vector((0, -0.12, 0))], 0.008, 'oc_dark', 5)
    for s in (1, -1):
        # A BGO crystal 12.7 cm across and long, a phototube at each end.
        f = fr.at((0, -1.22, s * 0.93), (1, 0, 0), (0, 1, 0)).aim((-0.31, 0, 0), (1, 0, 0))
        rev(f, [(0, 0), (0.060, 0), (0.066, 0.01), (0.066, 0.17), (0.100, 0.20), (0.100, 0.235), (0.082, 0.24), (0.082, 0.38), (0.100, 0.385),
                (0.100, 0.42), (0.066, 0.45), (0.066, 0.61), (0.060, 0.62), (0, 0.62)], 'oc_white', 32)
        for y in (0.217, 0.402):
            rivets(f, [cp(0.10, 30 * k, y) for k in range(12)], [cp(1, 30 * k, 0) for k in range(12)], 'oc_dark', 0.006)
        for x in (-0.16, 0.16):
            box(fr, 0.03, 0.16, 0.22, x, -1.27, s * 0.82, 'oc_alu', 0.006)
            box(fr, 0.05, 0.03, 0.20, x, -1.335, s * 0.90, 'oc_alu', 0.006)


def fermi_wing(root, sx):
    name = 'door_fermi_sa_' + ('l' if sx < 0 else 'r')
    X0, y = 1.02, -0.62
    node = pivot(name, (sx * X0, y, 0), root)
    f = node if sx > 0 else node.at((0, 0, 0), (-1, 0, 0))
    front = 1 if sx > 0 else -1
    rod(f, (-0.02, 0, 0), (0.12, 0, 0), 0.075, 'oc_alu', 20)
    box(f, 0.10, 0.16, 0.10, 0.15, 0, 0, 'oc_dark', 0.015)
    x0, W, L, gap = 1.17, 1.55, 1.72, 0.035
    for s in (-1, 1):
        rod(f, (0.16, s * 0.05, 0), (x0, s * 0.60, 0), 0.022, 'oc_dark', 8)
        rod(f, (0.16 + 0.55 * (x0 - 0.16), s * (0.05 + 0.55 * 0.55), 0), (x0, s * 0.08, 0), 0.013, 'oc_dark', 6)
        box(f, 0.05, 0.10, 0.05, x0, s * 0.60, 0, 'oc_alu', 0.01)
    rod(f, (0.16 + 0.55 * (x0 - 0.16), -0.352, 0), (0.16 + 0.55 * (x0 - 0.16), 0.352, 0), 0.014, 'oc_dark', 6)
    pipe(f, [(0.15, 0.03, 0.05), (0.5, 0.20, 0.035), (0.9, 0.42, 0.035), (x0 + 0.05, 0.53, 0.03)], 0.010, 'oc_white', 5)
    box(f, 0.045, 1.30, 0.035, x0 + 0.012, 0, 0, 'oc_dark', 0.006)
    for k in range(3):
        a = x0 + 0.03 + k * (L + gap)
        box(f, L, W, 0.024, a + L / 2, 0, 0, 'oc_dark', 0.004)
        for side, mat in ((1, 'oc_cell_fermi'), (-1, None)):
            z = front * side * 0.0135
            if mat:
                surf(f, lambda u, v: (a + 0.02 + (L - 0.04) * u, (2 * v - 1) * (W / 2 - 0.02), z + 0 * u), 2, 2, mat, away=(0, 0, -front * side * 50), uv=(0, 0, 1, 1), soft=False)
        # The back: harness, stiffener lines and hold-down fittings.
        zb = -front * 0.016
        for t in (0.02, 0.5, 0.98):
            box(f, 0.03, W - 0.04, 0.012, a + L * t, 0, zb, 'oc_alu')
        for t in (-0.25, 0.25):
            box(f, L - 0.03, 0.022, 0.010, a + L / 2, t * W, zb, 'oc_white')
            for q in (0.25, 0.75):
                rev(f.aim((a + L * q, t * W, 0), (0, 0, -front)), [(0.045, 0.01), (0.045, 0.03), (0.02, 0.035), (0, 0.035)], 'oc_alu', 14)
        for s in (-1, 1):
            rod(f, (a - gap / 2, s * 0.60 - 0.05, 0), (a - gap / 2, s * 0.60 + 0.05, 0), 0.020, 'oc_alu', 10)
    # The array drive, reached through the notch in the radiator.
    box(root, 0.18, 0.24, 0.24, sx * 0.80, y, 0, 'oc_alu', 0.02)
    rod(root, (sx * 0.88, y, 0), (sx * 1.0, y, 0), 0.09, 'oc_dark', 20)


def fermi():
    fr = pivot('stage_fermi', (0, 0, 0), None)
    # The LAT under its outer blanket: a soft-cornered silver box, taped at its seams.
    y0, y1, H = 0.08, 1.00, 0.90
    rc = 0.07
    for k in range(4):
        f = fr.at((0, 0, 0), cp(1, 90 * k + 90, 0))
        w = H - rc
        surf(f, lambda u, v: ((2 * u - 1) * w, y0 + (y1 - rc - y0) * v, H + 0 * u), 44, 22, 'oc_silver', 0.011, 0.45, seed=70 + k)
        cor = lambda u, v: (w + rc * np.sin(np.pi / 2 * u), y0 + (y1 - rc - y0) * v, w + rc * np.cos(np.pi / 2 * u))
        surf(f, cor, 5, 20, 'oc_silver', 0.006, 0.2, pin=0.02, seed=75 + k)
        edge = lambda u, v: ((2 * u - 1) * w, y1 - rc + rc * np.sin(np.pi / 2 * v), w + rc * np.cos(np.pi / 2 * v))
        surf(f, edge, 40, 5, 'oc_silver', 0.006, 0.2, pin=0.02, away=(0, 0, 0), seed=80 + k)
        ball = lambda u, v: (w + rc * np.cos(np.pi / 2 * v) * np.sin(np.pi / 2 * u), y1 - rc + rc * np.sin(np.pi / 2 * v), w + rc * np.cos(np.pi / 2 * v) * np.cos(np.pi / 2 * u))
        surf(f, ball, 5, 5, 'oc_silver', away=(0, 0, 0))
        for x in (-0.44, 0.0, 0.44):
            box(f, 0.030, y1 - rc - y0 - 0.02, 0.026, x, (y0 + y1 - rc) / 2, H + 0.003, 'oc_white')
        for x in np.linspace(-0.80, 0.80, 11):
            rev(f.at((x, y0 + 0.05, H + 0.004), (1, 0, 0), (0, 0, 1)), [(0.018, -0.01), (0.018, 0.012), (0, 0.012)], 'oc_alu', 8)
        # The grid's skirt and the copper blanket below it.
        surf(f, lambda u, v: ((2 * u - 1) * 0.86, -0.13 + 0.17 * v, 0.86 + 0 * u), 40, 5, 'oc_kapton', 0.014, 0.16, pin=0.03, seed=85 + k)
    top = lambda u, v: ((2 * u - 1) * (H - rc), y1 + 0 * u, (2 * v - 1) * (H - rc))
    surf(fr, top, 44, 44, 'oc_silver', 0.011, 0.45, away=(0, -50, 0), seed=90)
    for t in (-0.44, 0.0, 0.44):
        box(fr, 0.030, 0.024, 2 * (H - rc), t, y1 + 0.004, 0, 'oc_white')
        box(fr, 2 * (H - rc), 0.024, 0.030, 0, y1 + 0.004, t, 'oc_white')
    box(fr, 1.80, 0.05, 1.80, 0, 0.055, 0, 'oc_alu', 0.01)
    box(fr, 1.70, 0.03, 1.70, 0, -0.135, 0, 'oc_alu', 0.008)
    # The bus: crumpled Kapton on the Sun and anti-Sun faces.
    b0, b1, hx, hz = -1.60, -0.15, 0.78, 0.70
    foil_box(fr, 2 * hx, b1 - b0, 2 * hz, 0, (b0 + b1) / 2, 0, 'oc_kapton', 0.024, 0.30, 0.055, seed=95, skip=((1, 1),))
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(fr, 0.05, b1 - b0, 0.05, sx * hx, (b0 + b1) / 2, sz * hz, 'oc_alu', 0.01)
            for q in (0, 1, 2):
                rod(fr, (sx * 0.70, -0.15, sz * 0.66), (sx * (0.83), 0.03, sz * (0.62 + 0.09 * q)), 0.016, 'oc_dark', 6)
    # Avionics boxes, white on the Kapton.
    for s, items in ((1, ((-0.22, -0.55, 0.42, 0.34, 0.16), (0.24, -0.48, 0.30, 0.24, 0.13), (0.20, -0.85, 0.36, 0.26, 0.15), (-0.24, -0.92, 0.26, 0.20, 0.12))),
                     (-1, ((0.0, -0.78, 0.52, 0.32, 0.16), (-0.30, -1.02, 0.20, 0.16, 0.10), (0.30, -1.02, 0.20, 0.16, 0.10)))):
        for i, (x, y, w, h, t) in enumerate(items):
            z = s * (hz + t / 2 + 0.01)
            box(fr, w, h, t, x, y, z, 'oc_white', 0.012)
            box(fr, w + 0.04, 0.02, 0.03, x, y - h / 2, s * (hz + 0.025), 'oc_alu')
            n = max(2, int(w / 0.09))
            for k in range(n):
                rev(fr.aim((x - w / 2 + w * (k + 0.5) / n, y + h * 0.28, z + s * t / 2), (0, 0, s)), [(0.022, -0.005), (0.022, 0.025), (0.014, 0.025), (0, 0.010)], 'oc_dark', 12)
            pipe(fr, [(x, y - h / 2 + 0.03, z), (x + 0.03, y - h / 2 - 0.05, z), (x + 0.10, y - h / 2 - 0.10, s * (hz + 0.03)), (x + 0.12, b0 + 0.03, s * (hz + 0.03))], 0.011, 'oc_dark', 6)
    # The LAT's two radiators, notched for the array drives.
    for sx in (-1, 1):
        x = sx * 0.915
        r0, r1, ym, n = -1.56, -0.02, -0.62, 0.17
        for z0, z1, a, b in ((-0.88, 0.88, r0, ym - n), (-0.88, 0.88, ym + n, r1), (-0.88, -n, ym - n, ym + n), (n, 0.88, ym - n, ym + n)):
            box(fr, 0.034, b - a, z1 - z0, x, (a + b) / 2, (z0 + z1) / 2, 'oc_white')
        for z in np.linspace(-0.80, 0.80, 9):
            if abs(z) > n:
                box(fr, 0.008, r1 - r0 - 0.04, 0.006, x + sx * 0.018, (r0 + r1) / 2, z, 'oc_alu')
        for y in (r0 + 0.02, -1.06, -0.28, r1 - 0.02):
            box(fr, 0.008, 0.012, 1.74, x + sx * 0.018, y, 0, 'oc_alu')
        for z in (-0.6, 0.6):
            for y in (-1.40, -0.95, -0.30):
                rod(fr, (sx * 0.77, y, z), (sx * 0.91, y, z), 0.018, 'oc_alu', 8)
    # The launch adapter, thrusters and the deck beneath.
    rev(fr, [(0.0, b0 - 0.012), (0.56, b0 - 0.012), (0.56, b0 - 0.02)][::-1], 'oc_silver', 48)
    rev(fr, [(0.47, b0), (0.47, b0 - 0.20), (0.53, b0 - 0.20), (0.53, b0 - 0.17), (0.50, b0 - 0.16), (0.50, b0 - 0.03), (0.54, b0)][::-1], 'oc_alu', 72)
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = (sx * 0.62, b0 - 0.05, sz * 0.55)
            box(fr, 0.14, 0.09, 0.14, *c, 'oc_alu', 0.012)
            for o in (-0.035, 0.035):
                rev(fr.aim((c[0] + o, b0 - 0.09, c[2]), (0.25 * sx, -1, 0.25 * sz)), [(0, 0), (0.016, 0), (0.010, 0.02), (0.030, 0.085), (0.026, 0.085), (0, 0.03)], 'oc_dark', 14)
    # Star trackers in their conical shades, on the anti-Sun face.
    for x, d in ((-0.17, (-0.42, 0.30, -0.86)), (0.17, (0.42, 0.30, -0.86))):
        c = Vector((x, -0.42, -0.74))
        box(fr, 0.17, 0.17, 0.12, x, -0.44, -0.75, 'oc_alu', 0.015)
        rev(fr.aim(c, d), [(0, 0), (0.070, 0), (0.070, 0.10), (0.085, 0.12), (0.135, 0.34), (0.130, 0.34), (0.080, 0.13), (0, 0.13)], 'oc_white', 28)
        rev(fr.aim(c, d), [(0.075, 0.135), (0, 0.145)], 'oc_glass', 20)
    # The high-gain antenna below the bus on its two-axis gimbal.
    a, b = Vector((0.30, b0 + 0.02, -0.60)), Vector((0.30, -2.30, -0.98))
    rod(fr, a, b, 0.030, 'oc_dark', 12)
    rod(fr, (0.30, b0 + 0.02, -0.25), a.lerp(b, 0.5), 0.016, 'oc_dark', 8)
    box(fr, 0.16, 0.05, 0.16, a.x, b0 - 0.02, a.z, 'oc_alu', 0.01)
    box(fr, 0.13, 0.13, 0.13, *b, 'oc_alu', 0.02)
    rod(fr, b + Vector((-0.12, 0, 0)), b + Vector((0.12, 0, 0)), 0.05, 'oc_dark', 14)
    g = fr.aim(b, (0.10, -0.62, -0.75))
    rod(g, (0, 0, 0), (0, 0.13, 0), 0.040, 'oc_alu', 12)
    dish(g.at((0, 0.13, 0)), 0.375, 0.115, 'oc_white', 'oc_alu', 44, 0.014)
    for k in range(3):
        rod(g, cp(0.26, 120 * k, 0.185), cp(0.02, 120 * k, 0.40), 0.006, 'oc_alu', 5)
    rev(g.at((0, 0.39, 0)), [(0, 0), (0.045, 0), (0.045, 0.02), (0, 0.03)], 'oc_alu', 14)
    # Omni antennas, one up beside the LAT and one down.
    for p, d in (((0.55, -1.55, 0.80), (0, -0.4, 1)), ((-0.45, -0.24, -0.84), (0, 0.4, -1))):
        rev(fr.aim(p, d), [(0, -0.14), (0.02, -0.14), (0.02, 0), (0.05, 0.01), (0.05, 0.05), (0, 0.08)], 'oc_white', 16)
    fermi_gbm(fr)
    fermi_wing(fr, -1)
    fermi_wing(fr, 1)


def main():
    out = out_path('assets/sites/observatory_craft.glb')
    only = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else ['hubble', 'galileo', 'fermi']
    reset_scene()
    build_materials()
    materials()
    textured('oc_cell_front', 0x141a36, 0.30, 0.18, albedo=_cells('hst_cells', 0x151b38, 0x6f6a5a, 0xc9a45a, 112, 28, 1024, 512, 9))
    textured('oc_cell_back', 0xb0702c, 0.46, 0.18, albedo=_cells('hst_backs', 0x9a6430, 0x553513, 0xd8ad62, 112, 28, 1024, 512, 9))
    textured('oc_cell_fermi', 0x16204a, 0.24, 0.20, albedo=_cells('fermi_cells', 0x152050, 0x8d939c, 0xb9bec6, 24, 38, 512, 512, 0, 8))
    for name in only:
        globals()[name]()
    flush()
    for name in only:
        tris = 0
        for ob in bpy.data.objects[f'stage_{name}'].children_recursive:
            if ob.type == 'MESH':
                ob.data.calc_loop_triangles()
                tris += len(ob.data.loop_triangles)
        print(f'[observatory_craft] {name}: {tris} triangles')
    optimise()
    export(out, 'observatory_craft')


main()

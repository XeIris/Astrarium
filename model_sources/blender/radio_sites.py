"""The eight stations of the Event Horizon Telescope as they stood in April 2017, and the
rack that recorded them. Original meshes, shaped by eye from public photographs (Wikimedia
Commons, ESO, NOIRLab, INAOE, EAO, SPT); nothing here is a survey.

Frames: metres, Godot axes x WEST, y UP, z NORTH, y = 0 on the ground. `door_<stage>_az`
turns about +Y by -azimuth, its child `door_<stage>_el` about +X by 90 deg - elevation, and
the boresight is +Y at the zenith. `door_jcmt_dome` and `door_smt_dome` follow azimuth.

Stage (elevation axis height, top at the zenith)
  alma12a, alma12b, alma12c   7.0, 14.6-14.8   Vertex, AEM and Mitsubishi 12 m antennas
  alma7                       6.6, 11.5        Mitsubishi 7 m antenna of the Morita array
  apex                        7.0, 14.6        with its containers and fence
  iram30                     17.5, 33.9        with its control building
  jcmt                       11.3, 24.9        `membrane_jcmt` is the screen, hidden to look in
  sma                         4.6, 8.6         one of eight
  lmt                        26.0, 51.6
  smt                        14.2, 22.8        doors about +Y, roof halves about +Z
  spt                        10.8, 21.4        with the Dark Sector Laboratory
  alma_aos, sma_hangar, maser_rack             buildings and the recording rack
Below 10 deg of elevation some backs touch their mounts.

Published sizes
  ALMA: 12 m f/0.4 and 7 m dishes, 0.75 m secondary, 14.7 m overall (ESO). Vertex: 264
    panels in 8 rings, 24 sectors; AEM: 120 panels in 5 rings, 16 sectors (Mangum et al.
    2006, astro-ph/0609329).
  APEX: 12 m, 264 panels, built from the Vertex prototype, two Nasmyth cabins (MPIfR).
  IRAM: 30 m f/0.35, 420 panels, 2 m secondary, steel on a concrete pedestal (IRAM).
  JCMT: 15 m f/0.36, 276 panels, behind a woven PTFE screen (EAO).
  SMA: 6 m, 72 panels in 4 rings, carbon frame under an aluminium skin (Ho et al. 2004,
    astro-ph/0406352). The mount is a clad steel box in every photograph seen.
  LMT: 50 m, 180 segments in rings of 12, 24, 48, 48, 48; only the inner three, 32.5 m
    across, reflected in 2017 (EHT Collaboration 2019, 1906.11239). M2 is 2.6 m.
  SMT: 10 m, 0.69 m secondary (EHT Collaboration 2019, 1906.11239; Wikipedia).
  SPT: 10 m aperture, f = 7 m, offset so the prime focus is 0.3 m clear of the edge; 218
    panels, 24 wedges, 1 m secondary, 5.5 x 2.1 x 3.4 m cabin (Carlstrom et al. 2011,
    0907.4445).
  Recording: R2DBE back ends feeding Mark 6 recorders, 32 disks each, off a hydrogen maser
    (1906.11240). Four of each are the full 64 Gbps set; the 2017 run took 32 Gbps.

Recalled, not checked against a source: the SMT's 60 panels, the focal ratios of the SMT, SMA
and LMT (0.35-0.4), the Mitsubishi panel counts, the LMT's track and the maser's case.

Estimates, from proportions in photographs: every elevation axis height, all mounts, cabins,
pedestals, cladding depths and buildings, the split of panels between rings (except where a
count per ring is given above), the bare outer frame of the LMT, the SPT boom and shields,
and all colours.

Budget: the ALMA and SMA antennas repeat, so each stays under 11 000 triangles; the largest
hero is the LMT at 43 000.
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from site_lib import Kit, TAU, arc, build_site, make_materials, mirror_x, pivot, polar, stage, yaw

RAD = math.radians


# Pieces every dish shares. `el` kits are centred on the elevation axis with the boresight
# on +Y; v is the vertex's height above that axis and f the focal length.

def _surface(k, R, f, v, hole, seg=48, under='shadow', drop=0.025):
    """The dark skin the panel gaps show, and the shutter ring round the vertex hole."""
    n = 8
    rs = [hole + (R - hole) * i / n for i in range(n + 1)]
    k.rev([(r, v + r * r / (4 * f) - drop) for r in reversed(rs)], under, seg=seg, sm=60)


def _hub(k, v, hole, mat='dark', deep=0.2):
    k.rev([(hole - 0.05, v - 0.35), (hole + 0.03, v - 0.35), (hole + 0.03, v + 0.05), (hole - 0.05, v + 0.05), (hole - 0.05, v - 0.35)], mat, seg=24)
    k.rev([(hole - 0.04, v - deep), (0.0, v - deep)], 'shadow', seg=24)


def _subreflector(k, y, r, mat='panel', body='paint', h=0.8, seg=24):
    """The convex secondary, its vertex at y facing down, and the mechanism behind it."""
    n = 5
    k.rev([(r * i / n, y + 0.32 * r * (i / n) ** 2) for i in range(n + 1)] + [(r, y + 0.32 * r + 0.05), (r * 0.8, y + 0.32 * r + 0.09)], mat, seg=seg, sm=50)
    k.rev([(r * 0.8, y + 0.32 * r + 0.06), (r * 0.62, y + 0.32 * r + 0.16), (r * 0.62, y + h * 0.6), (r * 0.86, y + h * 0.6), (r * 0.86, y + h), (0.0, y + h)], body, seg=seg)


def _seams(k, profile, n, mat='seam', w=0.03, phase=0.0, lift=0.012):
    """Joints running down a shell of revolution: strips standing just proud of it."""
    pts = [Vector(p) for p in profile]
    for i in range(n):
        a = TAU * (i + phase) / n
        for p, q in zip(pts, pts[1:]):
            d = (q - p).normalized()
            out = Vector((d.y, -d.x)) * lift
            s = Vector((math.cos(a), 0.0, -math.sin(a))) * (w * 0.5)
            a0, b0 = Vector(polar(p.x + out.x, a, p.y + out.y)), Vector(polar(q.x + out.x, a, q.y + out.y))
            k.add(mat, [a0 - s, a0 + s, b0 + s, b0 - s], [(0, 1, 2, 3)])


def _arch_leg(k, a, v, outer, inner, foot, r=0.045, mat='paint', w=0.0):
    """A feed leg as a trussed arch: an outer chord from the rim and an inner one from two
    splayed feet on the surface, webbed together. Points are (radius, height over vertex)."""
    q = k.at(yaw(a))
    O = [(0.0, v + h, z) for z, h in outer]
    I = [(0.0, v + h, z) for z, h in inner]
    q.path(O, r * 1.15, mat)
    q.path(I, r, mat)
    for s in (-1, 1):
        q.rod((s * foot[2], v + foot[1], foot[0]), I[0], r * 0.9, mat)
        q.rod((s * foot[2], v + foot[1], foot[0]), (s * foot[2], v + foot[1] + 0.03, foot[0]), 0.09, 'galv', 8)
    for i in range(min(len(O), len(I))):
        q.rod(O[i + 1 if len(O) > len(I) else i], I[i], r * 0.75, mat, 5)
        if i + 1 < min(len(O), len(I)):
            q.rod(O[i + 1 if len(O) > len(I) else i], I[i + 1], r * 0.7, mat, 5)


def _antenna_pad(k):
    """An ALMA station: the clipped triangle of concrete with its three steel seats."""
    pts = []
    for i in range(3):
        c = Vector(polar(3.75, TAU * i / 3))
        t = Vector(polar(1.0, TAU * i / 3 + TAU / 4)) * 0.75
        pts += [tuple(c + t), tuple(c - t)]
    k.hull([(x, y, z) for x, _, z in pts for y in (-0.35, 0.12)], 'concrete')
    for i in range(3):
        x, _, z = polar(2.95, TAU * i / 3)
        k.box(0.62, 0.05, 0.62, x, 0.12, z, 'galv', TAU * i / 3)
        for s in (-1, 1):
            t = Vector(polar(1.0, TAU * i / 3 + TAU / 4)) * (0.55 * s)
            k.box(0.12, 0.045, 0.5, x + t.x, 0.12, z + t.z, 'yellow', TAU * i / 3)
    # The vault with the station's power and fibre, at the pad's edge.
    k.box(0.9, 0.5, 0.7, 2.2, 0.05, -2.6, 'paint2')


def _pedestal(k, r_top, y_top, r_foot, mat='paint', y0=0.17, foot_w=0.62, lip=0.32):
    """Three feet drawn up into a round bearing: the hull gives the flat triangular faces
    between the feet and the cone patches down to them that the real castings have."""
    pts = [polar(r_top, TAU * i / 36, y_top) for i in range(36)]
    for i in range(3):
        a = TAU * i / 3
        c, t = Vector(polar(r_foot, a)), Vector(polar(1.0, a + TAU / 4)) * foot_w
        pts += [(c.x + s * t.x, y, c.z + s * t.z) for s in (-1, 1) for y in (y0, y0 + lip)]
    k.hull(pts, mat, smooth=16.0)


def _flared_pedestal(k, r_top, y_top, r_foot, mat='paint', y0=0.17):
    """The Vertex casting: a round neck that sweeps out into three feet, so the flanks
    between them arch."""
    seg, rows = 60, 7
    vs = []
    for j in range(rows + 1):
        t = j / rows
        for i in range(seg):
            a = TAU * i / seg
            d = abs((a + TAU / 6) % (TAU / 3) - TAU / 6)
            # The foot's plan is a clipped triangle: the flat end, or the flank.
            r = min(r_foot / max(math.cos(d), 0.1), 1.92 / math.cos(TAU / 6 - d))
            reach = (1 - t) ** (1.25 + 1.6 * (d / (TAU / 6)))
            vs.append(polar(r_top + (r - r_top) * reach, a, y0 + 0.3 + (y_top - y0 - 0.3) * t))
    fs = [(j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i) for j in range(rows) for i in range(seg)]
    k.add(mat, vs, fs, True)
    k.prism([(x, z) for x, _, z in vs[:seg]], y0, y0 + 0.3, mat, axis='y')


def _fork_arm(k, x0, x1, xb, y_axis, r, y_base, zb0, zb1, mat='paint'):
    """One arm at +x: a round head on the elevation axis widening to its foot."""
    head = arc(0.0, y_axis, r, 0.0, math.pi, 12)
    pts = [(x, y, z) for z, y in head for x in (x0, x1)]
    pts += [(x, y_base, z) for z in (zb0, zb1) for x in (x0, xb)]
    k.hull(pts, mat, smooth=20.0)


def _lug(k, x, y, w, mat='paint'):
    """The ledge the transporter lifts by."""
    k.hull([(x - 0.05, y, -w), (x - 0.05, y, w), (x + 0.55, y + 0.34, -w), (x + 0.55, y + 0.34, w), (x - 0.05, y + 0.62, -w), (x - 0.05, y + 0.62, w), (x + 0.55, y + 0.6, -w), (x + 0.55, y + 0.6, w)], mat)
    k.box(0.5, 0.02, 2 * w, x + 0.28, y + 0.62, 0, 'yellow')


ALMA_EL = 7.0
ALMA_R, ALMA_F = 6.0, 4.8


def alma12a(M):
    """Vertex (DV): 24 flat-sided sectors with a deep rim skirt, trussed arches in a +."""
    st = stage('alma12a')
    k = Kit(st, M)
    _antenna_pad(k)
    _flared_pedestal(k, 1.95, 2.35, 2.95)
    for i in range(3):
        a = TAU * (i + 0.5) / 3
        k.box(0.8, 1.0, 0.05, *polar(1.75, a, 0.7), 'paint2', a)
    k.rev([(2.0, 2.35), (2.12, 2.35), (2.12, 2.52), (0, 2.52)], 'galv', seg=32)

    az = pivot('door_alma12a_az', 0, 0, 0, st)
    z = Kit(az, M)
    _vertex_yoke(z, 2.52, 5.1)
    # Rear service deck: the stair, the upper walkway at the cabin door, the cabinets.
    z.box(5.2, 0.14, 2.6, 0, 2.95, -3.6, 'galv')
    for s in (-1, 1):
        z.beam((s * 2.4, 2.95, -4.7), (s * 1.7, 3.3, -1.6), 0.18, 'paint')
        z.beam((s * 2.4, 2.95, -4.7), (s * 2.2, 2.2, -1.5), 0.14, 'paint')
    z.box(1.5, 2.0, 1.6, 1.75, 3.09, -3.9, 'paint')
    z.box(1.3, 1.2, 0.04, 1.75, 3.5, -4.72, 'paint2')
    z.box(1.1, 1.4, 1.4, -1.9, 3.09, -3.9, 'paint2')
    z.louvre(0.9, 1.0, -1.9, 3.25, -4.61, math.pi, 'galv', 'dark', 6)
    z.box(3.4, 0.1, 1.5, 0, 5.75, -3.4, 'galv')
    for x, zz in ((-1.6, -4.1), (1.6, -4.1), (-1.6, -2.7), (1.6, -2.7)):
        z.beam((x, 3.09, zz), (x, 5.75, zz), 0.1, 'paint')
    z.railing([(-1.7, 5.85, -2.7), (-1.7, 5.85, -4.1), (1.7, 5.85, -4.1), (1.7, 5.85, -2.7)], 'galv', gap=1.4)
    z.railing([(-2.55, 3.09, -2.4), (-2.55, 3.09, -4.85), (2.55, 3.09, -4.85), (2.55, 3.09, -2.4)], 'galv', gap=1.3)
    z.stairs((0.75, 3.09, -4.4), (-1.35, 5.85, -4.4), 0.6, 'galv', 'galv')

    el = pivot('door_alma12a_el', 0, ALMA_EL, 0, az)
    _vertex_dish(Kit(el, M), 2.1)


def _vertex_yoke(z, y0, y_box):
    """The steel fork of the Vertex design (and of APEX, built from its prototype)."""
    z.rev([(1.5, y0), (2.2, y0), (2.45, y0 + 0.45), (0, y0 + 0.45)], 'paint', seg=32)
    base = [(-2.55, -1.5), (-1.7, -2.1), (1.7, -2.1), (2.55, -1.5), (2.55, 1.35), (1.7, 1.75), (-1.7, 1.75), (-2.55, 1.35)]
    z.hull([(x * 0.86, y0 + 0.4, zz * 0.9) for x, zz in base] + [(x, y0 + 0.95, zz) for x, zz in base] + [(x, y_box - 0.35, zz * 0.98) for x, zz in base] + [(x, y_box, zz * 0.8) for x, zz in base], 'paint')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        _fork_arm(q, 1.72, 2.5, 2.62, ALMA_EL, 0.74, y_box - 0.9, -1.75, 1.45)
        q.cyl(0.62, (2.5, ALMA_EL, 0), (2.56, ALMA_EL, 0), 'paint2', 24)
        # The paired round vents in each arm, side by side under the bearing.
        for zz in (-0.36, 0.36):
            q.cyl(0.3, (2.5, ALMA_EL - 1.25, zz), (2.6, ALMA_EL - 1.25, zz), 'galv', 20)
            q.cyl(0.24, (2.52, ALMA_EL - 1.25, zz), (2.615, ALMA_EL - 1.25, zz), 'shadow', 20)
        q.box(0.05, 0.7, 0.9, 2.57, y0 + 1.15, 0.0, 'paint2')
        _lug(q, 2.55, y0 + 0.9, 0.95)
    # The elevation drive's sector and the cable loop on one side.
    pts = [(2.72, ALMA_EL + 0.55 * math.cos(t) + 0.1, -0.9 - 0.55 * math.sin(t)) for t in [math.pi * i / 8 for i in range(9)]]
    for d in (0.0, 0.14, 0.28):
        z.path([(x, y, zz - d) for x, y, zz in pts] + [(2.72, ALMA_EL - 1.6, -0.9 - d)], 0.05, 'cable')


def _vertex_dish(e, v, seg=24, skirt=1.05, nasmyth=False):
    R, f = ALMA_R, ALMA_F
    yr = v + R * R / (4 * f)
    rr = [0.4 + (R - 0.4) * i / 8 for i in range(9)]
    counts = (12, 12, 24, 24, 48, 48, 48, 48)
    e.panels([(rr[i], rr[i + 1], counts[i], 0) for i in range(8)], f, v, ('panel', 'panel', 'panel2'), 0.014, 3)
    _surface(e, R, f, v, 0.4)
    _hub(e, v, 0.4)
    shell = [(3.0, v - 0.62), (R + 0.04, yr - skirt), (R + 0.16, yr - 0.02), (R + 0.02, yr + 0.05), (R - 0.02, yr - 0.02)]
    e.rev([(1.95, v - 1.15), (2.25, v - 0.92), (3.0, v - 0.75)], 'paint', seg=32, sm=50)
    e.rev(shell, 'clad', seg=seg, flat=True)
    e.hoop(3.05, v - 0.7, 0.16, 'paint', 32, d=0.14)
    _seams(e, shell[:3], seg, w=0.035)
    e.hoop(R + 0.12, yr - 0.35, 0.03, 'seam', seg, d=0.03)
    # Clips along the skirt's joints.
    for i in range(seg):
        for h in (0.15, 0.9):
            e.box(0.12, 0.06, 0.05, *polar(R + 0.13, TAU * i / seg, yr - h), 'galv', TAU * i / seg)
    # The invar receiver cabin between the fork arms, its door toward the rear deck.
    e.rev([(0, -1.55), (1.0, -1.55), (1.62, -0.95), (1.62, 0.8), (1.95, v - 1.15), (0, v - 1.1)], 'paint', seg=32)
    for s in (-1, 1):
        e.cyl(0.75, (s * 1.4, 0, 0), (s * 1.74, 0, 0), 'paint2', 24)
    if not nasmyth:
        e.box(1.1, 1.4, 0.5, 0, -0.85, -1.65, 'paint')
        e.box(0.8, 1.2, 0.05, 0, -0.75, -1.92, 'paint2')
    e.rev([(0.8, -1.59), (0.8, -1.55)], 'seam', seg=24)
    outer = [(5.97, 1.9), (5.5, 2.95), (4.55, 3.95), (3.2, 4.72), (1.75, 5.12), (0.42, 5.2)]
    inner = [(4.15, 2.3), (3.35, 3.35), (2.35, 4.1), (1.35, 4.55), (0.42, 4.72)]
    s0 = 3.3
    for i in range(4):
        _arch_leg(e, TAU * i / 4, v, outer, inner, (s0, s0 * s0 / (4 * f), 0.42))
        e.box(0.4, 0.26, 0.3, *polar(R - 0.02, TAU * i / 4, yr - 0.08), 'paint', TAU * i / 4)
        q = e.at(yaw(TAU * i / 4))
        q.rod((0, v + 1.9, 5.97), (0, v + 2.3, 4.15), 0.036, 'paint', 5)
    _subreflector(e, v + 4.5, 0.375, h=0.95)
    e.rev([(0.3, v + 4.75), (0.45, v + 4.75), (0.45, v + 5.25), (0.3, v + 5.25)], 'paint', seg=16)


def alma12b(M):
    """AEM (DA): 16 sectors with a smooth closed back, a drum cabin, straight legs in an x."""
    st = stage('alma12b')
    k = Kit(st, M)
    _antenna_pad(k)
    # A faceted truncated cone on six feet.
    k.hull([polar(2.35, TAU * i / 12, 2.15) for i in range(12)] + [polar(3.15 if i % 2 else 3.0, TAU * i / 12, y) for i in range(12) for y in (0.17, 0.42)], 'paint', smooth=0)
    for i in range(6):
        a = TAU * (i + 0.5) / 6
        k.box(0.7, 0.45, 0.45, *polar(3.0, a, 0.14), 'paint', a)
    _seams(k, [(3.12, 0.42), (2.35, 2.15)], 12, w=0.04, lift=0.02)
    k.rev([(2.2, 2.15), (2.48, 2.15), (2.48, 2.27), (0, 2.27)], 'galv', seg=32)

    az = pivot('door_alma12b_az', 0, 0, 0, st)
    z = Kit(az, M)
    # The open cage round the azimuth bearing and cable wrap.
    z.rev([(2.05, 2.27), (2.05, 3.1)], 'dark', seg=24)
    z.hoop(2.15, 2.6, 0.12, 'galv', 32, d=0.16)
    z.hoop(2.15, 2.86, 0.08, 'galv', 32)
    for i in range(12):
        a = TAU * (i + 0.5) / 12
        z.box(0.09, 0.8, 0.09, *polar(2.42, a, 2.3), 'paint', a)
    z.hoop(2.42, 2.34, 0.14, 'paint', 32)
    oct_ = [(-3.3, -1.1), (-2.2, -2.35), (2.2, -2.35), (3.3, -1.1), (3.3, 1.0), (2.2, 1.95), (-2.2, 1.95), (-3.3, 1.0)]
    z.hull([polar(2.5, TAU * i / 24, 3.1) for i in range(24)] + [(x, 3.75, d) for x, d in oct_] + [(x, 4.6, d * 0.95) for x, d in oct_], 'paint', smooth=12)
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        _fork_arm(q, 2.38, 2.98, 3.32, ALMA_EL, 0.82, 4.55, -1.75, 1.4)
        q.cyl(0.7, (2.98, ALMA_EL, 0), (3.06, ALMA_EL, 0), 'paint2', 24)
        q.box(0.16, 0.85, 0.75, 3.2, 4.75, 0.9, 'paint2')
        q.box(0.7, 0.8, 0.12, 2.75, 4.75, 1.44, 'paint2')
        _lug(q, 3.25, 3.75, 0.9)
    # Front splay plates below the cabin.
    z.hull([(x, y, d) for x, y in ((-1.0, 3.3), (1.0, 3.3), (-0.6, 3.8), (0.6, 3.8)) for d in (1.8, 2.12)], 'paint')
    # Three hoses looping from the arm to the cabin.
    for d in (0.0, 0.16, 0.32):
        z.path([(3.0, ALMA_EL + 0.35, -0.2 - d), (3.35, ALMA_EL + 0.42, -0.2 - d), (3.55, ALMA_EL + 0.1, -0.2 - d), (3.5, ALMA_EL - 1.0, -0.2 - d), (3.3, ALMA_EL - 1.5, -0.2 - d)], 0.06, 'galv')
    _aem_deck(z)

    el = pivot('door_alma12b_el', 0, ALMA_EL, 0, az)
    e = Kit(el, M)
    R, f, v = ALMA_R, ALMA_F, 2.4
    yr = v + R * R / (4 * f)
    rr = (0.4, 1.5, 2.7, 3.85, 4.95, 6.0)
    e.panels([(rr[i], rr[i + 1], n, 0) for i, n in enumerate((8, 16, 32, 32, 32))], f, v, ('panel', 'panel', 'panel2'), 0.014, 5)
    _surface(e, R, f, v, 0.4)
    _hub(e, v, 0.4)
    shell = [(2.85, 1.5), (3.6, 1.95), (4.5, 2.55), (5.4, 3.2), (6.12, 3.76)]
    e.rev(shell + [(6.17, 3.8), (6.17, yr + 0.02), (6.02, yr + 0.06), (5.98, yr - 0.02)], 'clad', seg=48, sm=25)
    _seams(e, shell, 16, w=0.03)
    e.hoop(6.165, 3.79, 0.03, 'seam', 48)
    e.hull([polar(2.86, TAU * i / 28, y) for i in range(28) for y in (1.5, 1.32)] + [(x, 0.7, d) for x in (-2.15, 2.15) for d in (-1.85, 1.85)], 'paint', smooth=25)
    # The cabin: a drum about the elevation axis with the toothed drive sector round it.
    e.rev([(0, -2.2), (2.0, -2.2), (2.12, -2.05), (2.12, 2.05), (2.0, 2.2), (0, 2.2)], 'paint', seg=48, axis=(1, 0, 0), sm=40)
    e.rev([(2.12, -0.16), (2.24, -0.16), (2.24, 0.16), (2.12, 0.16)], 'dark', seg=30, axis=(1, 0, 0), a0=RAD(-30), a1=RAD(205))
    for x in (-0.2, 0.2):
        e.rev([(2.12, x - 0.03), (2.2, x - 0.03), (2.2, x + 0.03), (2.12, x + 0.03)], 'paint', seg=30, axis=(1, 0, 0), a0=RAD(-30), a1=RAD(205))
    for s in (-1, 1):
        e.cyl(0.62, (s * 2.15, 0, 0), (s * 2.4, 0, 0), 'galv', 24)
        e.box(0.7, 0.35, 0.4, s * 1.1, -1.95, 1.05, 'paint2')
    # The cabin door's porch, met by the rear deck at the zenith.
    e.box(1.5, 1.9, 0.55, -0.95, -1.05, -2.15, 'paint')
    e.box(0.95, 1.6, 0.05, -0.95, -0.92, -2.43, 'paint2')
    e.box(1.3, 0.9, 0.35, 1.0, -0.6, -2.1, 'paint2')
    for i in range(4):
        a = TAU * (i + 0.5) / 4
        q = e.at(yaw(a))
        q.box(0.42, 0.75, 0.4, 0, yr - 0.62, 6.12, 'paint')
        q.beam((0, yr + 0.02, 6.05), (0, v + 5.0, 0.36), 0.15, 'paint', 0.24)
        q.box(0.24, 0.3, 0.26, 0.3, yr - 0.3, 6.2, 'paint2')
    _subreflector(e, v + 4.5, 0.375, h=0.85)
    e.rev([(0.3, v + 4.8), (0.44, v + 4.8), (0.44, v + 5.2), (0.0, v + 5.28)], 'paint', seg=16)
    for a in (0.55, 0.85):
        r = 4.35
        x, _, d = polar(r, a)
        e.cyl(0.3, (x, 2.36, d), (x * 0.99, 2.52, d * 0.99), 'shadow', 20)


def _aem_deck(z):
    """The AEM's rear: a cabinet tray, the electronics hut, a stair and the upper landing."""
    z.box(6.4, 0.16, 2.5, 0, 2.75, -3.75, 'paint')
    for x in (-3.1, 0, 3.1):
        z.beam((x, 2.7, -2.4), (x * 0.7, 3.6, -1.6), 0.2, 'paint')
    for x in (-2.3, -1.2):
        z.box(1.0, 0.62, 0.6, x, 2.12, -4.6, 'paint')
        z.box(0.4, 0.45, 0.03, x - 0.22, 2.2, -4.92, 'paint2')
        z.box(0.4, 0.45, 0.03, x + 0.22, 2.2, -4.92, 'paint2')
    z.beam((-3.1, 2.12, -4.9), (-0.6, 2.12, -4.9), 0.08, 'paint')
    for x in (-3.1, -0.6):
        z.beam((x, 2.12, -4.9), (x, 2.75, -4.9), 0.08, 'paint')
    z.box(2.0, 2.1, 1.9, 2.1, 2.91, -3.95, 'paint')
    z.box(0.75, 1.75, 0.04, 1.95, 2.98, -4.92, 'pane')
    z.box(2.1, 0.08, 2.0, 2.1, 5.01, -3.95, 'paint2')
    z.box(0.95, 1.15, 1.0, -2.75, 2.91, -4.2, 'dark')
    z.louvre(0.85, 1.05, -2.75, 2.95, -4.72, math.pi, 'galv', 'dark', 7)
    z.box(1.15, 0.7, 1.15, -2.75, 4.06, -4.2, 'paint')
    z.box(3.9, 0.12, 1.55, 0.25, 5.65, -3.55, 'paint')
    for x in (-1.6, 1.0):
        z.beam((x, 2.91, -4.25), (x, 5.65, -4.25), 0.11, 'paint')
    z.beam((-1.6, 2.91, -4.25), (1.0, 5.65, -4.25), 0.07, 'paint')
    z.beam((1.0, 2.91, -4.25), (-1.6, 5.65, -4.25), 0.07, 'paint')
    for x in (-1.6, 2.1):
        z.beam((x, 5.65, -4.0), (x * 0.9, 4.5, -2.0), 0.1, 'paint')
    z.railing([(-1.65, 5.77, -2.85), (-1.65, 5.77, -4.28), (2.15, 5.77, -4.28), (2.15, 5.77, -2.85)], 'paint', gap=1.3, w=0.05)
    z.railing([(-3.15, 2.91, -4.95), (1.0, 2.91, -4.95)], 'paint', gap=1.4, w=0.05)
    z.stairs((-0.2, 2.91, -3.0), (-2.3, 5.7, -3.0), 0.62, 'paint', 'paint')


def _melco_base(k, r_top=1.95, y_top=2.3, r_foot=3.0):
    """The Mitsubishi pedestal: three wedge legs with equipment cabinets set between them."""
    _pedestal(k, r_top, y_top - 0.12, r_foot, foot_w=0.7, lip=0.3)
    for i in range(3):
        a = TAU * (i + 0.5) / 3
        q = k.at(yaw(a))
        q.box(1.7, 1.55, 0.9, 0, 0.35, 1.75, 'paint')
        q.box(0.78, 1.35, 0.04, -0.41, 0.45, 2.21, 'paint2')
        q.box(0.78, 1.35, 0.04, 0.41, 0.45, 2.21, 'paint2')
        for s in (-1, 1):
            q.box(0.05, 0.16, 0.05, s * 0.09, 1.05, 2.24, 'dark')
    k.rev([(1.7, y_top - 0.12), (r_top + 0.12, y_top - 0.12), (r_top + 0.12, y_top), (0, y_top)], 'galv', seg=32)


def _melco_deck(z, y_axis, w=2.7, zb=-1.9):
    """The Mitsubishi rear structure: dark walkways stacked round white cabinets."""
    z.box(2 * w, 0.14, 2.7, 0, 2.7, zb - 1.55, 'dark')
    for x in (-w + 0.2, w - 0.2):
        z.beam((x, 2.7, zb - 2.6), (x * 0.8, 3.4, zb + 0.2), 0.16, 'paint')
    z.box(1.6, 2.0, 1.5, -w + 1.0, 2.84, zb - 1.5, 'paint')
    z.box(0.7, 1.7, 0.04, -w + 0.7, 2.94, zb - 2.27, 'paint2')
    z.box(0.7, 1.7, 0.04, -w + 1.42, 2.94, zb - 2.27, 'paint2')
    z.box(1.2, 1.5, 1.1, w - 0.8, 2.84, zb - 1.3, 'paint')
    z.box(0.55, 0.4, 0.04, w - 1.1, 3.6, zb - 1.87, 'paint2')
    z.louvre(1.0, 0.6, w - 0.8, 2.95, zb - 1.86, math.pi, 'galv', 'shadow', 5)
    y2 = y_axis - 1.55
    z.box(2 * w - 1.2, 0.1, 1.4, 0, y2, zb - 1.1, 'dark')
    for x in (-w + 0.75, 0.3, w - 0.75):
        z.beam((x, 2.84, zb - 1.7), (x, y2, zb - 1.7), 0.1, 'dark')
        z.beam((x, y2, zb - 1.0), (x * 0.9, y2 - 0.9, zb + 0.3), 0.1, 'dark')
    z.railing([(-w + 0.6, y2 + 0.1, zb - 0.45), (-w + 0.6, y2 + 0.1, zb - 1.8), (w - 0.6, y2 + 0.1, zb - 1.8), (w - 0.6, y2 + 0.1, zb - 0.45)], 'dark', gap=1.2, w=0.05)
    z.railing([(-w, 2.84, zb - 0.4), (-w, 2.84, zb - 2.88), (w, 2.84, zb - 2.88), (w, 2.84, zb - 0.4)], 'dark', gap=1.3, w=0.05)
    z.stairs((-0.35, 2.84, zb - 2.25), (1.2, y2 + 0.05, zb - 2.25), 0.6, 'dark', 'dark')
    z.box(0.9, 0.75, 0.6, -0.5, y2 + 0.12, zb - 1.4, 'paint')


def _melco_shell(e, R, v, yr, r_hub, y_hub, n, clips=True):
    """A plain cone from hub to rim with a ring joint part way, the joints clipped."""
    r_mid = r_hub + (R - r_hub) * 0.4
    y_mid = y_hub + (yr - 0.2 - y_hub) * 0.46
    shell = [(r_hub, y_hub), (r_mid, y_mid), (R + 0.08, yr - 0.2)]
    e.rev([(0, y_hub - 0.06), (r_hub, y_hub)] + shell[1:] + [(R + 0.1, yr + 0.02), (R + 0.02, yr + 0.05), (R - 0.02, yr - 0.02)], 'clad', seg=48, sm=20)
    _seams(e, shell, n, w=0.028)
    e.hoop(r_mid + 0.01, y_mid, 0.035, 'seam', 48)
    if clips:
        for i in range(n):
            a = TAU * i / n
            for t in (0.12, 0.88):
                r, y = r_mid + (R - r_mid) * t, y_mid + (yr - 0.2 - y_mid) * t
                e.box(0.16, 0.05, 0.06, *polar(r + 0.02, a, y - 0.03), 'dark', a)
    return shell


def _melco_arm(q, x0, x1, xb, h, r, y_foot, zb):
    _fork_arm(q, x0, x1, xb, h, r, y_foot, -zb, zb)
    q.cyl(r * 0.72, (x1, h, 0), (x1 + 0.07, h, 0), 'paint2', 24)
    q.box(0.3, 0.34, 0.5, x1 + 0.12, h - r * 1.95, 0.0, 'paint')
    q.path([(x1 + 0.2, h - r * 1.95, 0.0), (x1 + 0.34, h - r * 2.6, 0.05), (x1 + 0.42, y_foot + 0.5, -0.5)], 0.07, 'galv')


def alma12c(M):
    """MELCO total-power antenna (PM): a plain ribbed cone, polygonal arches in a +."""
    st = stage('alma12c')
    k = Kit(st, M)
    _antenna_pad(k)
    _melco_base(k)
    az = pivot('door_alma12c_az', 0, 0, 0, st)
    z = Kit(az, M)
    h = ALMA_EL
    z.rev([(1.9, 2.3), (2.4, 2.3), (2.4, 2.75), (0, 2.75)], 'paint', seg=32)
    z.box(1.6, 0.35, 0.5, 0, 2.35, 2.2, 'paint')
    ft = [(-3.0, -1.9), (3.0, -1.9), (3.0, 1.55), (-3.0, 1.55)]
    z.hull([(x * 0.86, 2.7, d) for x, d in ft] + [(x * 1.06, 4.2, d) for x, d in ft] + [(x * 1.0, 4.65, d * 0.95) for x, d in ft], 'paint')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        _melco_arm(q, 2.2, 2.9, 3.05, h, 0.72, 4.4, 1.45)
        _lug(q, 3.05, 3.7, 0.9)
        q.box(0.06, 0.6, 0.8, 3.0, 3.0, 0.0, 'paint2')
    _melco_deck(z, h)

    el = pivot('door_alma12c_el', 0, h, 0, az)
    e = Kit(el, M)
    R, f, v = ALMA_R, ALMA_F, 2.2
    yr = v + R * R / (4 * f)
    rr = [0.4 + (R - 0.4) * i / 7 for i in range(8)]
    e.panels([(rr[i], rr[i + 1], n, 0) for i, n in enumerate((12, 24, 24, 36, 36, 36, 36))], f, v, ('panel', 'panel', 'panel2'), 0.014, 7)
    _surface(e, R, f, v, 0.4)
    _hub(e, v, 0.4)
    _melco_shell(e, R, v, yr, 2.75, 1.3, 24)
    _melco_cabin(e, 1.95, 2.0, 1.3)
    outer = [(5.55, 1.75), (5.25, 3.0), (3.6, 4.4), (1.75, 5.05), (0.42, 5.1)]
    inner = [(4.5, 2.75), (3.1, 3.85), (1.6, 4.5), (0.42, 4.62)]
    for i in range(4):
        _arch_leg(e, TAU * i / 4, v, outer, inner, (2.9, 2.9 ** 2 / (4 * f), 0.3), r=0.05)
        q = e.at(yaw(TAU * i / 4))
        q.rod((0, v + 1.62, 5.55), (0, v + 2.75, 4.5), 0.04, 'paint', 5)
    _subreflector(e, v + 4.5, 0.375, h=0.85)
    e.rev([(0.3, v + 4.62), (0.46, v + 4.62), (0.46, v + 5.12), (0.0, v + 5.12)], 'paint', seg=16)


def _melco_cabin(e, hw, r, y_hub):
    """A many-sided drum with twin drive sectors, and the stepped boxes at its rear."""
    e.rev([(0, -hw), (r, -hw), (r, hw), (0, hw)], 'paint', seg=16, axis=(1, 0, 0), flat=True)
    e.box(2 * hw, y_hub - r * 0.55, 2 * r * 0.8, 0, r * 0.55, 0, 'paint')
    for x in (-hw * 0.45, hw * 0.45):
        e.rev([(r - 0.05, x - 0.07), (r + 0.1, x - 0.07), (r + 0.1, x + 0.07), (r - 0.05, x + 0.07)], 'dark', seg=24, axis=(1, 0, 0), a0=RAD(-25), a1=RAD(150))
    for s in (-1, 1):
        e.cyl(0.55, (s * hw, 0, 0), (s * (hw + 0.3), 0, 0), 'galv', 24)
    n = 5
    w = 2 * hw * 0.98 / n
    for i in range(n):
        x = -hw * 0.98 + w * (i + 0.5)
        d = 0.75 + 0.16 * (i % 2)
        e.box(w * 0.95, 1.0, d, x, 0.2, -r * 0.93 - d * 0.5 + 0.12, 'paint')
        e.box(w * 0.6, 0.05, d * 0.5, x, 0.14, -r * 0.95 - 0.3, 'dark')
    e.box(1.1, 1.5, 0.35, -0.4, -1.4, -r * 0.86, 'paint')
    e.box(0.8, 1.3, 0.05, -0.4, -1.3, -r * 0.86 - 0.2, 'paint2')
    e.cyl(0.28, (0.9, 0.0, -r * 0.8), (0.9, 0.0, -r * 0.98 - 0.12), 'yellow', 16)


def alma7(M):
    """The 7 m antenna of the Morita array: the same mount under a smaller dish."""
    st = stage('alma7')
    k = Kit(st, M)
    _antenna_pad(k)
    _melco_base(k, 1.75, 2.2, 2.75)
    az = pivot('door_alma7_az', 0, 0, 0, st)
    z = Kit(az, M)
    h = 6.6
    z.rev([(1.75, 2.2), (2.15, 2.2), (2.15, 2.6), (0, 2.6)], 'paint', seg=32)
    z.box(2.3, 0.35, 0.6, 0, 2.3, 2.0, 'paint')
    ft = [(-2.75, -1.75), (2.75, -1.75), (2.75, 1.5), (-2.75, 1.5)]
    z.hull([(x * 0.96, 2.55, d) for x, d in ft] + [(x, 4.35, d) for x, d in ft] + [(x * 0.97, 4.55, d * 0.9) for x, d in ft], 'paint')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        _melco_arm(q, 1.8, 2.4, 2.72, h, 0.7, 4.3, 1.35)
        _lug(q, 2.7, 3.75, 0.8)
        q.box(0.45, 0.35, 0.3, 2.35, 3.85, 1.55, 'paint2')
    _melco_deck(z, h, 2.5, -1.75)

    el = pivot('door_alma7_el', 0, h, 0, az)
    e = Kit(el, M)
    R, f, v = 3.5, 2.572, 1.95
    yr = v + R * R / (4 * f)
    rr = (0.38, 1.1, 1.75, 2.35, 2.95, R)
    e.panels([(rr[i], rr[i + 1], n, 0) for i, n in enumerate((8, 16, 16, 24, 24))], f, v, ('panel', 'panel', 'panel2'), 0.012, 11)
    _surface(e, R, f, v, 0.38)
    _hub(e, v, 0.38, deep=0.1)
    _melco_shell(e, R, v, yr, 2.35, 1.4, 20)
    _melco_cabin(e, 1.6, 1.8, 1.4)
    # Flat, plated legs in a +, stepped down on to the surface part way out.
    for i in range(4):
        q = e.at(yaw(TAU * i / 4))
        q.beam((0, v + 2.62, 0.32), (0, v + 1.75, 2.62), 0.07, 'paint', 0.24)
        q.beam((0, v + 1.86, 2.55), (0, v + 0.76, 2.78), 0.07, 'paint', 0.2)
        q.box(0.3, 0.05, 0.34, 0, v + 0.72, 2.78, 'galv')
    _subreflector(e, v + 2.38, 0.229, h=0.62, seg=20)
    e.rev([(0.2, v + 2.52), (0.36, v + 2.52), (0.36, v + 2.86), (0.0, v + 2.9)], 'paint', seg=16)


def alma_aos(M):
    """The AOS Technical Building: a vaulted hall behind a curved glazed front, concrete
    fins, and an arched vehicle canopy. Its front looks toward +Z."""
    st = stage('alma_aos')
    k = Kit(st, M)
    k.box(62.0, 0.3, 34.0, -3.0, -0.25, 0.0, 'concrete')
    # The correlator hall.
    k.box(22.0, 7.6, 24.0, 9.0, 0, -4.0, 'render')
    _vault(k, -2.0, 20.0, 8.0, 1.5, -16.6, 8.6, ribs=26)
    for s in (0, 1):
        k.box(22.3, 1.0, 0.1, 9.0, 7.1, -16.05 if s else 8.05, 'galv')
    k.box(9.5, 1.2, 0.12, 3.4, 5.9, 8.07, 'pane')
    # The lower wings either side of it, running back.
    k.box(11.0, 4.2, 12.6, 25.4, 0, -9.2, 'render')
    _vault(k, 19.9, 31.0, 4.2, 1.0, -15.9, -2.6, ribs=9)
    k.box(14.0, 4.0, 11.6, -8.9, 0, -9.2, 'render')
    _vault(k, -16.0, -1.9, 4.0, 1.0, -15.4, -3.1, ribs=10)
    # The glazed front: a shallow arc in plan, tilted roof rising back to the hall.
    r, cx, cz = 34.0, 8.0, -20.0
    a0, a1, n = RAD(-38), RAD(36), 20
    at = lambda q, a, y: (cx + q * math.sin(a), y, cz + q * math.cos(a))
    for i in range(n):
        b0, b1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        k.plate([at(r, b0, 0.35), at(r, b1, 0.35), at(r, b1, 3.3), at(r, b0, 3.3)], 0.05, 'glass-blue')
        k.beam(at(r + 0.04, b0, 0.0), at(r + 0.04, b0, 3.3), 0.1, 'paint2')
        k.plate([at(r + 0.02, b0, 0.0), at(r + 0.02, b1, 0.0), at(r + 0.02, b1, 0.36), at(r + 0.02, b0, 0.36)], 0.12, 'concrete')
        k.plate([at(r + 0.5, b0, 3.25), at(r + 0.5, b1, 3.25), at(r + 0.5, b1, 4.0), at(r + 0.5, b0, 4.0)], 0.12, 'galv')
        k.plate([at(r + 0.5, b0, 4.0), at(r + 0.5, b1, 4.0), at(22.0, b1, 5.4), at(22.0, b0, 5.4)], 0.1, 'galv')
        for t in (0.17, 0.5, 0.83):
            b = b0 + (b1 - b0) * t
            k.beam(at(r + 0.45, b, 4.09), at(22.0, b, 5.49), 0.16, 'galv', 0.07)
        k.plate([at(r, b0, 3.3), at(r, b1, 3.3), at(r + 0.5, b1, 3.25), at(r + 0.5, b0, 3.25)], 0.06, 'paint2')
    for b, s in ((a0, -1), (a1, 1)):
        k.plate([at(22.0, b, 0.0), at(r, b, 0.0), at(r, b, 4.0), at(22.0, b, 5.4)], 0.25, 'render')
    for i in range(5):
        b = a0 + (a1 - a0) * i / 4
        q = k.at(yaw(b, cx, 0, cz))
        q.prism([(r - 0.6, -0.2), (r + 1.9, -0.2), (r + 0.95, 4.9), (r - 0.2, 4.9)], -0.34, 0.34, 'render')
    # The canopy: a barrel roof on tapered piers, each braced by a white quarter arch.
    x0, x1 = -36.0, -14.5
    zc = 9.5
    prof = arc(0, -4.2, 8.2, RAD(118), RAD(62), 14)
    for (u0, w0), (u1, w1) in zip(prof, prof[1:]):
        k.plate([(x0, w0, zc + u0), (x1, w0, zc + u0), (x1, w1, zc + u1), (x0, w1, zc + u1)], 0.09, 'galv')
    for i in range(22):
        x = x0 + (x1 - x0) * i / 21
        for (u0, w0), (u1, w1) in zip(prof[::2], prof[2::2]):
            k.beam((x, w0 + 0.07, zc + u0), (x, w1 + 0.07, zc + u1), 0.14, 'galv', 0.05)
    for i in range(4):
        x = x0 + 1.5 + (x1 - x0 - 3.0) * i / 3
        k.prism([(zc - 2.2, -0.2), (zc + 0.4, -0.2), (zc - 0.4, 3.72), (zc - 1.6, 3.66)], x - 0.3, x + 0.3, 'render')
        ar = [(zc + 6.4 * math.sin(t), 0.35 + 3.4 * math.cos(t)) for t in [RAD(4) + RAD(84) * j / 9 for j in range(10)]]
        k.poly_beam([(x, y, u) for u, y in ar], 0.34, 'paint', 0.4)
        k.box(0.8, 0.7, 0.9, x, -0.2, zc + 6.5, 'concrete')
        k.poly_beam([(x, w - 0.16, zc + u) for u, w in prof], 0.2, 'paint2', 0.26)
    # Antennas and the heat rejection plant on the hall's roof.
    k.rod((-0.6, 9.0, 0.0), (-0.6, 13.4, 0.0), 0.05, 'galv')
    k.rev([(0, 0.0), (0.45, 0.14), (0.6, 0.3)], 'paint', x=1.0, y=10.2, z=0.0, seg=16)
    k.rod((1.0, 9.1, 0.0), (1.0, 10.25, 0.0), 0.06, 'galv')
    for i in range(3):
        k.box(3.0, 2.2, 2.4, 14.0 - 4.2 * i, 0, -18.4, 'paint2')
        k.louvre(2.4, 1.5, 14.0 - 4.2 * i, 0.35, -19.63, math.pi, 'galv', 'dark', 8)
    k.box(3.6, 3.4, 0.12, 27.6, 0, -2.86, 'galv')
    k.box(1.2, 2.2, 0.12, 30.2, 0, -2.86, 'paint2')
    for x in (5.0, 13.0):
        k.box(3.2, 3.6, 0.12, x, 0, -16.06, 'galv')
    # Panel joints on the hall and wings, the entrance, and containers under the canopy.
    for i in range(1, 9):
        z = -16.0 + 24.0 * i / 9
        for x in (-2.02, 20.02):
            k.box(0.04, 7.1, 0.08, x, 0, z, 'seam')
    for i in range(1, 8):
        k.box(0.08, 7.1, 0.04, -2.0 + 22.0 * i / 8, 0, -16.02, 'seam')
    q = k.at(yaw(RAD(-9), cx, 0, cz))
    q.box(3.4, 2.7, 0.14, 0, 0, r + 0.1, 'pane')
    q.box(4.0, 0.22, 1.7, 0, 2.75, r + 0.75, 'galv')
    for x in (-1.7, 0.0, 1.7):
        q.box(0.09, 2.7, 0.2, x, 0, r + 0.12, 'galv')
    k.box(2.6, 1.7, 0.45, 17.0, 0, 15.6, 'render')
    k.box(2.0, 0.9, 0.05, 17.0, 0.6, 15.84, 'paint2')
    _container(k, -30.0, 9.0, 0.0, 6.06, 2.3, 2.4, mat='paint2')
    _container(k, -21.5, 9.0, 0.0, 6.06, 2.3, 2.4, mat='paint2', door=False)


def _vault(k, x0, x1, y, rise, z0, z1, ribs=20, mat='galv'):
    """A shallow corrugated barrel roof whose crown runs along z."""
    c, hw = (x0 + x1) * 0.5, (x1 - x0) * 0.5 + 0.35
    r = (hw * hw + rise * rise) / (2 * rise)
    t = math.asin(hw / r)
    pts = [(c + r * math.sin(-t + 2 * t * i / 12), y + rise - r + r * math.cos(-t + 2 * t * i / 12)) for i in range(13)]
    k.prism(pts + [(c + hw, y - 0.25), (c - hw, y - 0.25)], z0, z1, mat, axis='z')
    for i in range(ribs):
        z = z0 + 0.2 + (z1 - z0 - 0.4) * i / (ribs - 1)
        for p, q in zip(pts[::2], pts[2::2]):
            k.beam((p[0], p[1] + 0.03, z), (q[0], q[1] + 0.03, z), 0.22, mat, 0.07)


def _container(k, x, z, a, w=6.06, d=2.44, h=2.6, y=0.0, mat='paint', door=True, rib=0.4):
    """An ISO container: ribbed sides between corner posts, w along its own x."""
    q = k.at(yaw(a, x, y, z))
    q.box(w - 0.12, h - 0.1, d - 0.12, 0, 0.05, 0, mat)
    n = int(w / rib)
    for i in range(1, n):
        u = -w / 2 + w * i / n
        for s in (-1, 1):
            q.box(rib * 0.42, h - 0.34, 0.05, u, 0.17, s * (d / 2 - 0.045), mat)
    for sx in (-1, 1):
        for sz in (-1, 1):
            q.box(0.16, h, 0.16, sx * (w / 2 - 0.08), 0, sz * (d / 2 - 0.08), 'paint2')
        for yy in (0.0, h - 0.14):
            q.box(0.14, 0.14, d, sx * (w / 2 - 0.07), yy, 0, 'paint2')
    for sz in (-1, 1):
        for yy in (0.0, h - 0.14):
            q.box(w, 0.14, 0.12, 0, yy, sz * (d / 2 - 0.06), 'paint2')
    if door:
        q.box(0.85, 2.05, 0.06, w * 0.28, 0.14, d / 2 + 0.01, 'paint2')
        q.box(0.9, 0.7, 0.06, -w * 0.2, 1.15, d / 2 + 0.01, 'pane')


def apex(M):
    """APEX: the Vertex prototype's design with two Nasmyth cabins, its rear stair tower and
    the fenced compound of containers beside it."""
    st = stage('apex')
    k = Kit(st, M)
    k.box(15.0, 0.4, 15.0, 0, -0.25, 0, 'concrete')
    _flared_pedestal(k, 2.05, 2.4, 2.95, y0=0.14)
    k.cyl(0.24, (0, 1.35, 2.02), (0, 1.35, 2.12), 'galv', 16)
    k.rev([(2.0, 2.4), (2.2, 2.4), (2.2, 2.52), (0, 2.52)], 'galv', seg=32)
    az = pivot('door_apex_az', 0, 0, 0, st)
    z = Kit(az, M)
    _vertex_yoke(z, 2.52, 5.1)
    z.box(8.6, 0.2, 0.4, 0, 3.0, 1.3, 'paint')
    z.box(8.6, 0.2, 0.4, 0, 3.0, -1.7, 'paint')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        # A Nasmyth cabin: ribbed white box with its outer top edge cut off, on a braced stand.
        sec = [(2.95, 5.35), (5.35, 5.35), (5.35, 7.2), (4.55, 7.85), (2.95, 7.85)]
        q.prism(sec, -3.0, 0.85, 'paint', axis='z')
        for i in range(11):
            u = -2.85 + 3.55 * i / 10
            q.box(0.05, 1.72, 0.2, 5.36, 5.42, u, 'paint')
            q.beam((5.37, 7.2, u), (4.55, 7.87, u), 0.2, 'paint', 0.05, up=(1, 1, 0))
        for i in range(6):
            u = 3.15 + 2.0 * i / 5
            q.box(0.2, 2.1, 0.05, u, 5.42, 0.86, 'paint')
            q.box(0.2, 2.1, 0.05, u, 5.42, -3.01, 'paint')
        q.box(0.4, 0.5, 0.05, 3.5, 6.0, 0.88, 'dark')
        q.box(2.6, 0.18, 4.05, 4.15, 5.17, -1.07, 'paint2')
        for x in (3.0, 5.25):
            for d in (-2.8, 0.65):
                q.beam((x, 3.05, d), (x, 5.2, d), 0.14, 'paint')
        for d in (-2.8, 0.65):
            q.beam((3.0, 3.05, d), (5.25, 5.2, d), 0.1, 'paint')
            q.beam((5.25, 3.05, d), (3.0, 5.2, d), 0.1, 'paint')
        for x in (5.25,):
            q.beam((x, 3.05, -2.8), (x, 5.2, -1.05), 0.1, 'paint')
            q.beam((x, 3.05, 0.65), (x, 5.2, -1.05), 0.1, 'paint')
        q.box(2.7, 0.12, 4.4, 4.15, 2.95, -0.85, 'galv')
        q.beam((5.3, 3.0, 1.3), (2.3, 2.75, 1.3), 0.16, 'paint')
        q.box(1.3, 1.5, 1.6, 4.0, 3.07, -1.1, 'paint2')
        q.box(0.9, 1.2, 0.7, 3.6, 1.65, 0.6, 'dark')
        for x in (3.0, 4.6):
            q.beam((x, 1.6, 0.2), (x, 3.0, 0.2), 0.09, 'paint')
            q.beam((x, 1.6, 1.1), (x, 3.0, 1.1), 0.09, 'paint')
        q.box(1.8, 0.1, 1.1, 3.8, 1.55, 0.65, 'paint')
    # The stair tower and landing behind.
    z.box(7.8, 0.12, 1.7, 0, 5.25, -3.7, 'galv')
    z.box(7.8, 0.12, 1.7, 0, 2.95, -3.7, 'galv')
    for x in (-3.8, -1.3, 1.3, 3.8):
        z.beam((x, 2.95, -4.45), (x, 5.25, -4.45), 0.12, 'paint')
    for x in (-3.8, 1.3):
        z.beam((x, 3.0, -4.45), (x + 2.5, 5.25, -4.45), 0.08, 'paint')
        z.beam((x + 2.5, 3.0, -4.45), (x, 5.25, -4.45), 0.08, 'paint')
    z.box(2.3, 2.1, 0.1, 2.55, 3.1, -4.35, 'dark')
    z.railing([(-3.85, 5.37, -2.9), (-3.85, 5.37, -4.5), (3.85, 5.37, -4.5), (3.85, 5.37, -2.9)], 'galv')
    z.stairs((-0.6, 0.35, -5.1), (2.6, 3.05, -5.1), 0.8, 'galv', 'galv')
    z.stairs((1.2, 3.07, -3.35), (-1.6, 5.3, -3.35), 0.7, 'galv', 'galv')
    z.box(1.5, 0.12, 1.3, 3.2, 2.95, -5.0, 'galv')

    el = pivot('door_apex_el', 0, ALMA_EL, 0, az)
    e = Kit(el, M)
    _vertex_dish(e, 2.1, nasmyth=True)

    # The compound: laboratory containers, the vaulted canopy over the vehicles, the
    # generators, inside a fence with outward cranks.
    _container(k, 20.0, 3.0, RAD(90), 12.2)
    _container(k, 22.6, 3.0, RAD(90), 12.2, door=False)
    _vault_x(k, 18.6, 24.0, 2.7, 1.0, -3.6, 9.4)
    _container(k, 20.0, -13.0, RAD(90), 6.06)
    _container(k, 22.6, -13.0, RAD(90), 6.06, door=False)
    _vault_x(k, 18.4, 24.2, 3.3, 1.0, -9.6, -3.9)
    for z0 in (-9.4, -6.8, -4.1):
        for x in (18.6, 24.0):
            k.rod((x, 0, z0), (x, 3.2, z0), 0.07, 'galv')
    _container(k, 3.5, -19.5, 0.0, 6.06)
    _container(k, -4.5, -20.0, 0.0, 6.06, mat='green')
    _container(k, -20.5, 2.0, RAD(90), 6.06, mat='paint')
    k.box(2.2, 1.5, 1.2, 9.5, 0, -19.6, 'yellow')
    k.rod((17.0, 0, 11.0), (17.0, 7.0, 11.0), 0.06, 'galv')
    x0, x1, z0, z1 = -26.0, 28.0, -25.0, 25.0
    edge = [(x0, z0), (x1, z0), (x1, z1), (x0, z1), (x0, z0)]
    c = Vector(((x0 + x1) / 2, 0, (z0 + z1) / 2))
    for i, (p, q) in enumerate(zip(edge, edge[1:])):
        p, q = Vector((p[0], 0, p[1])), Vector((q[0], 0, q[1]))
        n = round((q - p).length / 3.0)
        out = ((p + q) * 0.5 - c).normalized() * 0.35
        for j in range(n):
            s = p.lerp(q, j / n)
            if i == 2 and 7 <= j <= 8:
                continue
            k.beam(s, s + Vector((0, 2.2, 0)), 0.07, 'paint2')
            k.beam(s + Vector((0, 2.2, 0)), s + out + Vector((0, 2.6, 0)), 0.06, 'paint2')
        gap = [(0.0, 1.0)] if i != 2 else [(0.0, 7 / n), (9 / n, 1.0)]
        for t0, t1 in gap:
            for y in (0.12, 0.62, 1.12, 1.62, 2.15):
                k.beam(p.lerp(q, t0) + Vector((0, y, 0)), p.lerp(q, t1) + Vector((0, y, 0)), 0.035, 'galv')


def _vault_x(k, x0, x1, y, rise, z0, z1):
    _vault(k, x0, x1, y, rise, z0, z1, ribs=max(6, int((z1 - z0) / 0.7)), mat='paint')


def _facade(k, w, y0, cols, rows, dx, dy, ww, wh, x, z, a, mat='pane', frame='paint2', off=0.0):
    """A grid of windows on a wall that faces polar(1, a) through (x, z)."""
    q = k.at(yaw(a, x, 0, z))
    for i in range(cols):
        for j in range(rows):
            u = (i - (cols - 1) / 2) * dx + off
            q.box(ww, wh, 0.06, u, y0 + j * dy, 0.0, mat)
            q.box(ww + 0.16, 0.08, 0.16, u, y0 + j * dy - 0.08, 0.03, frame)
            q.box(0.05, wh, 0.1, u, y0 + j * dy, 0.02, frame)


def _tube_leg(k, a, r0, y0, r1, y1, r, mat='paint', seg=12):
    p, q = Vector(polar(r0, a, y0)), Vector(polar(r1, a, y1))
    k.rod(p, q, r, mat, seg)
    k.rod(p - Vector((0, 0.05, 0)), p + (q - p).normalized() * r * 2.2, r * 1.6, mat, seg)


def iram30(M):
    """The IRAM 30 m on Pico Veleta: a clad concrete cone, a counterweight box that hangs
    astride the tower, and the white control building beside it."""
    st = stage('iram30')
    k = Kit(st, M)
    n = 16
    k.frustum(8.9, -0.6, 8.9, 0.15, 'concrete', n)
    k.frustum(8.5, 0.1, 8.5, 3.5, 'clad', n)
    k.frustum(8.5, 3.5, 3.35, 11.0, 'clad', n)
    for i in range(n):
        a = TAU * (i + 0.5) / n
        k.beam(polar(8.5, a, 0.1), polar(8.5, a, 3.5), 0.07, 'seam')
        k.beam(polar(8.5, a, 3.5), polar(3.35, a, 11.0), 0.07, 'seam')
    ap = math.cos(TAU / n / 2)
    for y, r in ((3.5, 8.5), (6.0, 6.783), (8.5, 5.067)):
        for i in range(n):
            a = TAU * (i + 0.5) / n
            k.beam(polar(r, a, y), polar(r, a + TAU / n, y), 0.05, 'seam')
    # Doors, the steps up to them and the ventilators in the base wall.
    for a, mat in ((TAU * 2 / n, 'oxide'), (TAU * 9 / n, 'paint2')):
        q = k.at(yaw(a, 0, 0, 0))
        r = 8.5 * ap
        q.box(1.5, 2.3, 0.1, 0, 0.35, r + 0.02, mat)
        q.box(1.7, 0.12, 0.2, 0, 2.65, r + 0.05, 'paint2')
        q.box(2.4, 0.35, 1.6, 0, 0, r + 0.8, 'concrete')
        q.stairs((0, 0.0, r + 2.6), (0, 0.35, r + 1.6), 2.0, 'concrete', step=0.18)
    for i in (4, 6, 12, 14):
        k.louvre(1.4, 1.0, *polar(8.5 * ap, TAU * i / n, 1.6), TAU * i / n, 'galv', 'dark', 6)
    k.ladder(polar(8.62, TAU * 11 / n, 0.2), polar(8.62, TAU * 11 / n, 3.6), 'galv', side=(math.cos(TAU * 11 / n), 0, -math.sin(TAU * 11 / n)))
    k.rev([(3.35, 11.0), (3.5, 11.0), (3.5, 11.25), (0, 11.25)], 'galv', seg=48)

    az = pivot('door_iram30_az', 0, 0, 0, st)
    z = Kit(az, M)
    z.rev([(3.0, 11.25), (3.0, 11.5), (2.85, 11.5), (2.85, 11.75), (0, 11.75)], 'dark', seg=48)
    h = 17.5
    # The tower is a slab, thin in front so the elevating box can swing down past it.
    pts = [(x, 11.75, d) for x in (-2.5, 2.5) for d in (-2.0, 1.6)]
    pts += [(x, h - 2.2, d) for x in (-2.35, 2.35) for d in (-2.0, 1.45)]
    pts += [(x, h + v, u) for x in (-2.35, 2.35) for u, v in arc(0, 0, 1.3, 0, math.pi, 8)]
    z.hull(pts, 'clad', smooth=25)
    for s in (-1, 1):
        z.cyl(1.0, (s * 2.35, h, 0), (s * 3.1, h, 0), 'galv', 32)
        z.cyl(1.25, (s * 2.35, h, 0), (s * 2.6, h, 0), 'paint2', 32)
    z.box(3.0, 0.12, 1.1, 0, 12.6, -2.55, 'galv')
    z.railing([(-1.5, 12.72, -2.05), (-1.5, 12.72, -3.05), (1.5, 12.72, -3.05), (1.5, 12.72, -2.05)], 'galv')
    z.box(0.9, 2.0, 0.08, 0.6, 12.75, -2.03, 'paint2')

    el = pivot('door_iram30_el', 0, h, 0, az)
    e = Kit(el, M)
    R, f, v = 15.0, 10.5, 3.5
    yr = v + R * R / (4 * f)
    rr = (0.75, 2.8, 4.8, 6.8, 8.8, 10.9, 12.95, R)
    e.panels([(rr[i], rr[i + 1], c, 0) for i, c in enumerate((20, 40, 40, 80, 80, 80, 80))], f, v, ('white-panel', 'white-panel', 'white-panel2'), 0.022, 13, sides=80)
    _surface(e, R, f, v, 0.75, seg=80, drop=0.035)
    e.rev([(0.68, v - 0.7), (0.8, v - 0.7), (0.8, v + 0.12), (0.68, v + 0.12), (0.68, v - 0.7)], 'dark', seg=32)
    e.rev([(0.7, v - 0.12), (0, v - 0.12)], 'shadow', seg=32)
    m = 24
    c = 1 / math.cos(TAU / m / 2)
    rim = [(15.25 * c, yr - 2.5), (15.25 * c, yr + 0.02), (15.05 * c, yr + 0.08), (14.98, yr - 0.03)]
    e.rev(rim, 'clad', seg=m, flat=True)
    cone = [(8.6 * c, 3.3), (15.25 * c, yr - 2.5)]
    e.rev(cone, 'clad', seg=m, flat=True)
    _seams(e, cone + [(15.25 * c, yr)], m, w=0.06, lift=0.02)
    for t in (0.33, 0.66, 1.0):
        r, y = 8.6 + 6.65 * t, 3.3 + (yr - 2.5 - 3.3) * t
        for i in range(m):
            a = TAU * i / m
            e.beam(polar(r * c + 0.02, a, y), polar(r * c + 0.02, a + TAU / m, y), 0.05, 'seam')
    # Facets carry the round cone into the square counterweight box.
    e.hull([polar(8.6 * c, TAU * i / m, 3.3) for i in range(m)] + [(x, 1.5, d) for x in (-6.7, 6.7) for d in (-4.2, 4.2)], 'clad')
    sec = [(-4.2, 1.5), (-4.2, -4.3), (-2.4, -5.75), (2.4, -5.75), (4.2, -4.3), (4.2, 1.5)]
    for s in (-1, 1):
        e.prism(sec, s * 3.15, s * 6.7, 'clad')
        for u in (-2.1, 0.0, 2.1):
            for x in (s * 6.7,):
                e.beam((x, 1.5, u), (x, -5.75 if abs(u) < 2.3 else -4.3, u), 0.06, 'seam')
        for y in (-0.6, -2.5, -4.3):
            e.beam((s * 6.7, y, -4.2), (s * 6.7, y, 4.2), 0.06, 'seam')
            e.beam((s * 3.15, y, 4.2), (s * 6.7, y, 4.2), 0.06, 'seam')
        for x in (3.15, 4.9, 6.7):
            e.beam((s * x, 1.5, 4.2), (s * x, -4.3, 4.2), 0.06, 'seam')
        e.beam((s * 6.7, 1.5, -4.2), (s * 6.7, -4.3, -4.2), 0.06, 'seam')
        e.beam((s * 6.7, -4.3, -4.2), (s * 6.7, -5.75, -2.4), 0.06, 'seam')
        e.cyl(1.35, (s * 6.7, 0, 0), (s * 6.85, 0, 0), 'paint2', 32)
        e.cyl(0.5, (s * 6.85, 0, 0), (s * 6.95, 0, 0), 'galv', 24)
    e.box(6.4, 5.7, 0.3, 0, -4.2, -4.05, 'clad')
    e.plate([(-3.2, -4.3, -4.2), (3.2, -4.3, -4.2), (3.2, -5.2, -3.1), (-3.2, -5.2, -3.1)], 0.2, 'clad')
    e.box(6.4, 5.9, 0.05, 0, -4.4, -3.86, 'shadow')
    for y in (-0.6, -2.5):
        e.beam((-6.7, y, -4.21), (6.7, y, -4.21), 0.06, 'seam')
    for x in (-4.7, -3.1, -1.05, 1.05, 3.1, 4.7):
        e.beam((x, 1.5, -4.21), (x, -4.2, -4.21), 0.06, 'seam')
    e.box(1.0, 1.9, 0.06, 2.1, -4.1, -4.24, 'paint2')
    for i in range(4):
        a = TAU * (i + 0.5) / 4
        r0 = 10.6
        _tube_leg(e, a, r0, v + r0 * r0 / (4 * f), 1.05, v + 11.1, 0.21)
    _subreflector(e, v + 10.15, 1.0, mat='white-panel', h=1.9, seg=40)
    e.rev([(1.0, v + 10.95), (1.18, v + 10.95), (1.18, v + 12.0), (0, v + 12.0)], 'paint', seg=32)
    e.rod((0.5, v + 12.0, 0.3), (0.5, v + 12.9, 0.3), 0.04, 'galv')
    e.cyl(0.35, polar(6.0, 0.9, v + 0.9), polar(5.98, 0.9, v + 1.12), 'shadow', 20)

    # The control building, its long side toward the telescope's road.
    bx, bz, bw, bd, bh = -30.0, -7.0, 27.0, 13.0, 8.6
    k.box(bw + 1.0, 0.9, bd + 1.0, bx, -0.6, bz, 'concrete')
    k.box(bw, bh, bd, bx, 0, bz, 'clad')
    k.box(bw + 0.5, 0.35, bd + 0.5, bx, bh, bz, 'paint2')
    k.box(bw - 0.4, 0.05, bd - 0.4, bx, bh + 0.36, bz, 'galv')
    _facade(k, bw, 1.1, 5, 1, 2.5, 2.8, 1.1, 1.6, bx - bw / 2, bz, -TAU / 4)
    _facade(k, bw, 3.95, 5, 2, 2.5, 2.7, 1.1, 1.6, bx - bw / 2, bz, -TAU / 4)
    for zz, a in ((bz + bd / 2, 0.0), (bz - bd / 2, math.pi)):
        _facade(k, bw, 3.95, 9, 2, 2.75, 2.7, 1.3, 1.5, bx, zz, a)
        _facade(k, bw, 1.1, 4, 1, 2.75, 2.7, 1.3, 1.4, bx, zz, a, off=5.0)
    k.box(3.0, 2.7, 0.1, bx - 6.5, 0.1, bz + bd / 2 + 0.02, 'galv')
    k.box(1.4, 2.4, 0.1, bx - 2.2, 0.1, bz + bd / 2 + 0.02, 'oxide')
    k.box(2.4, 0.15, 1.4, bx - 2.2, 2.7, bz + bd / 2 + 0.7, 'paint2')
    k.box(5.0, 2.7, 5.0, bx + 6.0, bh + 0.3, bz, 'clad')
    k.box(5.4, 0.25, 5.4, bx + 6.0, bh + 3.0, bz, 'paint2')
    _facade(k, 5, bh + 1.4, 3, 1, 1.5, 1, 1.2, 1.0, bx + 6.0, bz + 2.5, 0.0)
    _facade(k, 5, bh + 1.4, 3, 1, 1.5, 1, 1.2, 1.0, bx + 3.5, bz, -TAU / 4)
    _facade(k, 5, bh + 1.4, 3, 1, 1.5, 1, 1.2, 1.0, bx + 8.5, bz, TAU / 4)
    for x, d, hh in ((-9.0, 2.0, 4.2), (-8.0, -3.0, 2.8), (1.0, 3.0, 3.4)):
        k.rod((bx + x, bh + 0.3, bz + d), (bx + x, bh + 0.3 + hh, bz + d), 0.05, 'galv')
    k.railing([(bx - bw / 2 + 0.4, bh + 0.35, bz + bd / 2 - 0.4), (bx + bw / 2 - 0.4, bh + 0.35, bz + bd / 2 - 0.4), (bx + bw / 2 - 0.4, bh + 0.35, bz - bd / 2 + 0.4), (bx - bw / 2 + 0.4, bh + 0.35, bz - bd / 2 + 0.4), (bx - bw / 2 + 0.4, bh + 0.35, bz + bd / 2 - 0.4)], 'galv', gap=2.4)
    k.box(9.0, 3.1, 3.2, bx + bw / 2 + 4.0, 0, bz + 1.0, 'clad')
    k.box(9.0, 0.2, 3.6, bx + bw / 2 + 4.0, 3.1, bz + 1.0, 'paint2')
    _facade(k, 9, 1.2, 4, 1, 1.9, 1, 1.2, 1.1, bx + bw / 2 + 4.0, bz + 2.6, 0.0)


def _site_ladder(k, x, y0, y1, z, mat='galv', side=(1, 0, 0), out=(0, 0, 1)):
    """A caged ladder up a wall."""
    k.ladder((x, y0, z), (x, y1, z), mat, side=side)
    o, s = Vector(out), Vector(side)
    c = Vector((x, 0, z))
    n = max(2, round((y1 - y0 - 2.2) / 1.1))
    if y1 - y0 < 3.5:
        return
    hoops = []
    for i in range(n + 1):
        y = y0 + 2.2 + (y1 - y0 - 2.2) * i / n
        ps = [c + s * (0.36 * math.cos(t)) + o * (0.75 * math.sin(t)) + Vector((0, y, 0)) for t in [math.pi * j / 6 for j in range(7)]]
        k.poly_beam([tuple(p) for p in ps], 0.03, mat, 0.06)
        hoops.append(ps)
    for j in (1, 3, 5):
        k.beam(tuple(hoops[0][j]), tuple(hoops[-1][j]), 0.03, mat)


def jcmt(M):
    """The JCMT: the carousel turns with the telescope behind its woven screen. The frame
    of the open side looks along +Z at azimuth 0."""
    st = stage('jcmt')
    k = Kit(st, M)
    ns = 32
    # The fixed ring: a low cream wall with a dark skirt under the carousel's rail.
    k.rev([(14.9, -0.5), (14.9, 0.15), (14.25, 0.15)], 'concrete', seg=ns, flat=True)
    k.rev([(14.25, 0.0), (14.25, 2.7), (14.45, 2.7), (14.45, 3.0), (12.6, 3.0)], 'cream', seg=ns, flat=True)
    k.rev([(12.6, 3.0), (12.6, 0.0)], 'dark', seg=ns, flat=True)
    k.rev([(14.27, 1.35), (14.27, 1.42)], 'seam', seg=ns, flat=True)
    k.rev([(13.3, 3.0), (13.3, 3.18), (13.05, 3.18), (13.05, 3.0)], 'galv', seg=64)
    for a, w, mat in ((0.6, 1.2, 'paint2'), (2.4, 3.2, 'galv'), (-0.9, 1.2, 'paint2'), (-2.2, 2.4, 'galv')):
        q = k.at(yaw(a))
        q.box(w, 2.35, 0.12, 0, 0.1, 14.22, mat)
        q.box(w + 0.3, 0.12, 0.35, 0, 2.47, 14.3, 'paint2')
    for i in range(14):
        a = 0.95 + 0.2 * i
        if abs(a - 2.4) > 0.22:
            _facade(k, 1, 1.55, 1, 1, 1, 1, 1.1, 0.7, *[polar(14.22, a)[j] for j in (0, 2)], a)
    # Entrance porch and plant room.
    q = k.at(yaw(-1.45))
    q.box(6.0, 3.1, 5.0, 0, 0, 16.2, 'cream')
    q.box(6.6, 0.25, 5.6, 0, 3.1, 16.3, 'galv')
    q.box(1.6, 2.2, 0.1, 1.2, 0.1, 18.72, 'pane')
    q.box(1.2, 1.0, 0.1, -1.5, 1.2, 18.72, 'pane')
    q.box(3.0, 0.14, 1.8, 1.2, 2.5, 19.4, 'galv')
    for x in (-0.1, 2.5):
        q.rod((x, 0, 20.1), (x, 2.5, 20.1), 0.05, 'galv')
    q = k.at(yaw(2.95))
    q.box(4.4, 2.6, 3.0, 0, 0, 16.3, 'cream')
    q.prism([(14.5, 2.6), (18.1, 2.6), (18.1, 2.75), (14.5, 3.3)], -2.4, 2.4, 'galv')
    q.louvre(1.8, 1.3, -0.9, 0.6, 17.82, 0.0, 'galv', 'dark', 7)
    q.box(1.0, 2.1, 0.08, 1.2, 0.05, 17.82, 'paint2')
    # The telescope's own pier and track, separate from the building's floor.
    k.box(27.0, 0.2, 27.0, 0, -0.3, 0, 'concrete')
    k.rev([(5.6, 0.0), (5.6, 3.3), (4.4, 3.3), (4.4, 0.0)], 'concrete', seg=48)
    k.rev([(5.25, 3.3), (5.25, 3.44), (4.8, 3.44), (4.8, 3.3)], 'galv', seg=64)
    k.rev([(1.2, 0.0), (1.2, 3.6), (0, 3.6)], 'concrete', seg=32)

    dome = pivot('door_jcmt_dome', 0, 0, 0, st)
    _jcmt_carousel(Kit(dome, M))

    az = pivot('door_jcmt_az', 0, 0, 0, st)
    el = pivot('door_jcmt_el', 0, JCMT_EL, 0, az)
    _jcmt_telescope(Kit(az, M), Kit(el, M))


JCMT_EL = 11.3


def _jcmt_carousel(d):
    R, y0, y1 = 13.0, 3.2, 21.0
    jam = 8.6
    aj = math.asin(jam / R)
    # Walls: flat bays of vertical ribbed sheet with an inner lining.
    n = 24
    at = lambda i: aj + (TAU - 2 * aj) * i / n
    d.rev([(R - 0.25, y0), (R, y0), (R, y1), (R - 0.25, y1), (R - 0.25, y0)], 'clad', seg=n, a0=aj, a1=TAU - aj, flat=True)
    for i in range(n):
        p, q = Vector(polar(R, at(i))), Vector(polar(R, at(i + 1)))
        a = (at(i) + at(i + 1)) / 2
        for j in range(8):
            c = p.lerp(q, (j + 0.5) / 8)
            d.box(0.16, y1 - y0 - 0.5, 0.05, c.x, y0 + 0.4, c.z, 'paint2', a)
        for y in (y0 + 0.02, 9.2, 15.2):
            d.beam(p + Vector((0, y + 0.14, 0)), q + Vector((0, y + 0.14, 0)), 0.1, 'paint2', 0.28)
    for i in range(0, n + 1, 2):
        d.beam(polar(R - 0.45, at(i), y0), polar(R - 0.45, at(i), y1), 0.28, 'dark')
    for y in (8.0, 13.0, 18.0):
        for i in range(0, n, 2):
            d.beam(polar(R - 0.45, at(i), y), polar(R - 0.45, at(i + 2), y), 0.18, 'dark')
    for i in range(0, n, 4):
        d.beam(polar(R - 0.45, at(i), 8.0), polar(R - 0.45, at(i + 2), 13.0), 0.12, 'dark')
        d.beam(polar(R - 0.45, at(i + 2), 13.0), polar(R - 0.45, at(i + 4), 8.0), 0.12, 'dark')
    # The carousel's floor and the gallery ring.
    d.rev([(6.2, y0), (R - 0.2, y0), (R - 0.2, y0 + 0.2), (6.2, y0 + 0.2), (6.2, y0)], 'galv', seg=32)
    d.railing([polar(6.4, TAU * i / 20, y0 + 0.2) for i in range(21)], 'yellow', gap=2.2, w=0.05)
    d.rev([(11.2, 13.0), (12.4, 13.0), (12.4, 13.12), (11.2, 13.12), (11.2, 13.0)], 'galv', seg=20, a0=aj + 0.1, a1=TAU - aj - 0.1)
    d.railing([polar(11.25, aj + 0.1 + (TAU - 2 * aj - 0.2) * i / 18, 13.12) for i in range(19)], 'galv', gap=3.6)
    # Side roof caps with their deep faceted brim, and the roof panel between them.
    for s in (-1, 1):
        q = d if s > 0 else d.at(mirror_x())
        aa = [aj + (math.pi - 2 * aj) * i / 8 for i in range(9)]
        plan = [polar(14.0, a) for a in aa]
        plan = [(jam, plan[0][2])] + [(max(p[0], jam), p[2]) for p in plan] + [(jam, plan[-1][2])]
        k2 = [(x, zz) for x, zz in plan]
        low, high = 20.6, 23.4
        q.hull([(x, low, zz) for x, zz in k2] + [(x, high - 0.6, zz) for x, zz in k2] + [(jam + (x - jam) * 0.8, high, zz * 0.86) for x, zz in k2], 'clad')
        for i in range(9):
            x, _, zz = polar(14.02, aa[i])
            if x > jam + 0.2:
                q.beam((x, low, zz), (x, high - 0.6, zz), 0.08, 'seam')
        q.box(0.5, 1.0, 21.5, jam - 0.1, high, 0, 'paint2')
    top = [(-11.6, 20.6), (-11.6, 23.0), (-10.4, 24.0), (-0.5, 24.8), (1.2, 24.8), (1.2, 24.2), (-10.0, 23.4), (-10.9, 22.8), (-10.9, 20.6)]
    d.prism(top, -jam + 0.35, jam - 0.35, 'clad')
    for i in range(12):
        x = -jam + 0.9 + (2 * jam - 1.8) * i / 11
        d.poly_beam([(x, 23.05, -11.62), (x, 24.05, -10.4), (x, 24.85, -0.5)], 0.14, 'paint2', 0.06)
    # The arch that carries the screen, and the door leaves parked at the jambs.
    zj = R * math.cos(aj)
    for s in (-1, 1):
        q = d if s > 0 else d.at(mirror_x())
        q.beam((jam, y0, zj), (jam, 23.4, zj), 0.55, 'dark', 0.7)
        q.beam((jam - 0.1, y0, zj + 0.75), (jam - 0.1, 20.0, zj + 0.75), 0.2, 'paint2')
        for i in range(22):
            q.box(0.5, 0.42, 0.1, jam, y0 + 0.4 + 0.8 * i, zj + 0.4, 'galv')
        for j in range(3):
            a0, a1 = aj + 0.05 + 0.02 * j, aj + 0.3 + 0.02 * j
            r = R + 0.42 + 0.24 * j
            q.rev([(r, y0 + 0.3), (r + 0.12, y0 + 0.3), (r + 0.12, 20.4), (r, 20.4), (r, y0 + 0.3)], 'clad', seg=2, a0=a0, a1=a1, flat=True)
            for t in (0.15, 0.4, 0.65, 0.9):
                a = a0 + (a1 - a0) * t
                q.beam(polar(r + 0.16, a, y0 + 0.5), polar(r + 0.16, a, 20.2), 0.1, 'paint2')
        q.rev([(R + 0.3, 20.3), (R + 1.3, 20.3), (R + 1.3, 20.6), (R + 0.3, 20.6), (R + 0.3, 20.3)], 'dark', seg=6, a0=aj - 0.02, a1=aj + 0.75)
        q.rev([(R + 0.2, y0), (R + 1.2, y0), (R + 1.2, y0 + 0.25), (R + 0.2, y0 + 0.25), (R + 0.2, y0)], 'dark', seg=6, a0=aj - 0.02, a1=aj + 0.75)
    d.beam((-jam, 24.0, 1.4), (jam, 24.0, 1.4), 0.5, 'dark', 0.7)
    d.box(2 * jam, 0.5, 0.8, 0, y0, zj, 'dark')
    prof = _jcmt_screen(zj)
    for s in (-1, 1):
        d.poly_beam([(s * (jam - 0.32), y, zz) for zz, y in prof], 0.22, 'galv', 0.3)
    # The screen itself: a single skin that bows outward, seamed where the cloth is joined.
    nx = 16
    vs, ns_, fs = [], [], []
    w = jam - 0.42
    for i, (zz, y) in enumerate(prof):
        for j in range(nx + 1):
            u = -1 + 2 * j / nx
            bow = 0.35 * (1 - u * u)
            p0, p1 = prof[max(i - 1, 0)], prof[min(i + 1, len(prof) - 1)]
            t = Vector((p1[0] - p0[0], p1[1] - p0[1])).normalized()
            nz, nyy = t.y, -t.x
            vs.append((u * w, y + nyy * bow, zz + nz * bow))
    m = nx + 1
    for i in range(len(prof) - 1):
        for j in range(nx):
            fs.append((i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j))
    back = [tuple(Vector(p) - Vector((0, 0.02, 0.02))) for p in vs]
    k0 = len(vs)
    d.add('membrane', vs + back, fs + [tuple(k0 + q for q in reversed(f)) for f in fs], True)


def _jcmt_screen(zj):
    """The screen's side profile (z, y): up the opening, then over to the roof."""
    pts = [(zj - 0.1, 3.7), (zj + 0.2, 9.0), (zj, 14.5), (zj - 0.9, 18.6)]
    c = (zj - 5.2, 18.4)
    pts += [(c[0] + 4.2 * math.cos(t), c[1] + 5.0 * math.sin(t)) for t in [RAD(14 + 12.5 * i) for i in range(6)]]
    return pts + [(2.0, 23.9)]


def _jcmt_telescope(z, e):
    h = JCMT_EL
    # Alidade: four wheel boxes on the track, an A-frame each side up to the bearing.
    for sx in (-1, 1):
        for sz in (-1, 1):
            z.box(1.0, 0.7, 1.5, sx * 4.2, 3.5, sz * 2.7, 'dark', -RAD(33) * sx * sz)
            z.cyl(0.32, (sx * 3.7, 3.76, sz * 2.38), (sx * 4.7, 3.76, sz * 3.02), 'galv', 16)
            z.beam((sx * 4.2, 4.2, sz * 2.7), (sx * 3.8, h - 0.6, sz * 0.4), 0.42, 'mount')
            z.beam((sx * 4.2, 4.2, sz * 2.7), (sx * 3.98, 7.6, 0), 0.2, 'mount')
        z.beam((sx * 4.2, 4.3, -2.7), (sx * 4.2, 4.3, 2.7), 0.4, 'mount', 0.5)
        z.beam((sx * 3.99, 7.6, -1.45), (sx * 3.99, 7.6, 1.45), 0.26, 'mount')
        z.box(0.8, 1.1, 1.3, sx * 3.8, h - 0.7, 0, 'mount')
        z.cyl(0.45, (sx * 2.7, h, 0), (sx * 4.3, h, 0), 'galv', 24)
    for sz in (-1, 1):
        z.beam((-4.2, 4.3, sz * 2.7), (4.2, 4.3, sz * 2.7), 0.4, 'mount', 0.5)
    z.beam((-4.2, 4.3, -2.7), (4.2, 4.3, 2.7), 0.25, 'mount')
    z.beam((4.2, 4.3, -2.7), (-4.2, 4.3, 2.7), 0.25, 'mount')
    z.cyl(0.8, (0, 3.6, 0), (0, 4.6, 0), 'galv', 24)
    for sx in (-1, 1):
        # Nasmyth platforms: the instruments hang outboard of the bearings.
        z.box(2.6, 0.14, 4.6, sx * 5.5, 8.9, -1.2, 'galv')
        z.railing([(sx * 4.3, 9.04, -3.45), (sx * 6.75, 9.04, -3.45), (sx * 6.75, 9.04, 1.05), (sx * 4.3, 9.04, 1.05)], 'yellow')
        z.beam((sx * 6.5, 8.9, -3.0), (sx * 4.15, 6.0, -1.9), 0.18, 'mount')
        z.beam((sx * 4.4, 8.9, -3.2), (sx * 4.05, 7.0, -1.5), 0.18, 'mount')
        z.beam((sx * 6.5, 8.9, 0.8), (sx * 4.12, 6.2, 1.8), 0.18, 'mount')
        z.box(1.5, 1.9, 1.9, sx * 5.7, 9.04, -0.3, 'paint2' if sx > 0 else 'cream')
        z.cyl(0.6, (sx * 4.5, h, 0), (sx * 5.0, h, 0), 'galv', 24)
    _site_ladder(z, 5.2, 3.5, 9.9, -3.58, out=(0, 0, -1))

    R, f, v = 7.5, 5.4, 2.2
    yr = v + R * R / (4 * f)
    rr = (0.55, 1.55, 2.55, 3.55, 4.55, 5.55, 6.55, R)
    e.panels([(rr[i], rr[i + 1], c, 0) for i, c in enumerate((12, 24, 24, 48, 48, 60, 60))], f, v, ('panel', 'panel', 'panel2'), 0.016, 17, sides=60)
    _surface(e, R, f, v, 0.55, seg=60)
    _hub(e, v, 0.55)
    # The backing frame: an open space truss of tubes on ball joints.
    nb = 24
    front = [(r, v + r * r / (4 * f) - 0.12) for r in (2.0, 3.8, 5.6, 7.35)]
    rear = [(2.0, 0.75), (3.7, 1.25), (5.5, 2.35)]
    for i in range(nb):
        a, b, m = TAU * i / nb, TAU * (i + 1) / nb, TAU * (i + 0.5) / nb
        for (r0, y0), (r1, y1) in zip(front, front[1:]):
            e.rod(polar(r0, a, y0), polar(r1, a, y1), 0.045, 'mount', 5, caps=False)
        for (r0, y0), (r1, y1) in zip(rear, rear[1:]):
            e.rod(polar(r0, m, y0), polar(r1, m, y1), 0.045, 'mount', 5, caps=False)
        for r, y in front[1:]:
            e.rod(polar(r, a, y), polar(r, b, y), 0.04, 'mount', 5, caps=False)
        for r, y in rear:
            e.rod(polar(r, m, y), polar(r, m + TAU / nb, y), 0.04, 'mount', 5, caps=False)
            e.rod(polar(r, m, y - 0.07), polar(r, m, y + 0.07), 0.09, 'galv', 6)
        for j, (r, y) in enumerate(rear):
            for t in (a, b):
                e.rod(polar(r, m, y), polar(front[j][0], t, front[j][1]), 0.035, 'mount', 5, caps=False)
                e.rod(polar(r, m, y), polar(front[j + 1][0], t, front[j + 1][1]), 0.035, 'mount', 5, caps=False)
    e.rev([(R - 0.06, yr - 0.12), (R + 0.06, yr - 0.12), (R + 0.06, yr + 0.03), (R - 0.02, yr + 0.03)], 'galv', seg=60)
    # The receiver cabin and the counterweight arms behind the bearings.
    e.box(4.6, 2.5, 4.4, 0, -2.4, 0, 'paint2')
    e.box(1.2, 1.9, 0.08, 0.4, -2.2, -2.22, 'paint2')
    e.rev([(1.95, 0.05), (1.95, v - 0.9), (0.62, v - 0.4)], 'mount', seg=24)
    for s in (-1, 1):
        e.box(0.5, 0.9, 5.4, s * 2.55, -0.45, 0, 'mount')
        for q in (-1, 1):
            e.beam((s * 2.55, 0.2, q * 2.6), (s * 2.62, 1.2, q * 2.62), 0.3, 'mount')
        e.box(0.7, 1.3, 1.6, s * 2.6, -3.3, -1.3, 'dark')
        e.beam((s * 2.6, -0.3, -1.3), (s * 2.6, -2.2, -1.3), 0.35, 'mount')
    for i in range(4):
        a = TAU * (i + 0.5) / 4
        r0 = 5.55
        q = e.at(yaw(a))
        for s in (-1, 1):
            q.rod((s * 0.28, v + r0 * r0 / (4 * f), r0), (s * 0.1, v + 5.3, 0.62), 0.05, 'mount', 6)
        for t in (0.25, 0.5, 0.75):
            p = Vector((0.28, v + r0 * r0 / (4 * f), r0)).lerp(Vector((0.1, v + 5.3, 0.62)), t)
            q.rod((-p.x, p.y, p.z), tuple(p), 0.03, 'mount', 5)
        q.beam((-0.62, v + 5.3, 0.62), (0.62, v + 5.3, 0.62), 0.09, 'mount')
        q.beam((-0.62, v + 6.1, 0.62), (0.62, v + 6.1, 0.62), 0.09, 'mount')
        e.beam(polar(0.88, a + TAU / 8, v + 5.3), polar(0.88, a + TAU / 8, v + 6.1), 0.09, 'mount')
    _subreflector(e, v + 5.05, 0.375, h=0.95, body='paint2')


def sma(M):
    """One 6 m antenna of the Submillimeter Array on its pad. The openwork carbon frame is
    behind an aluminium skin, and the mount is a clad steel box, as photographs show."""
    st = stage('sma')
    k = Kit(st, M)
    k.frustum(3.5, -0.4, 3.5, 0.1, 'concrete', 8)
    k.rev([(1.95, 0.1), (1.95, 0.32), (1.55, 0.32), (0, 0.32)], 'oxide', seg=32)
    for i in range(3):
        a = TAU * i / 3
        k.box(0.5, 0.26, 0.6, *polar(1.95, a, 0.1), 'galv', a)
    k.box(0.7, 0.9, 0.45, -2.6, 0.1, -1.4, 'galv')
    k.path([(-2.4, 0.2, -1.3), (-1.7, 0.18, -0.9)], 0.06, 'cable')
    k.rev([(1.62, 0.32), (1.62, 0.62), (1.4, 0.62), (0, 0.62)], 'galv', seg=40)

    az = pivot('door_sma_az', 0, 0, 0, st)
    z = Kit(az, M)
    h = SMA_EL
    z.rev([(1.5, 0.62), (1.55, 0.62), (1.55, 0.85), (0, 0.85)], 'paint', seg=40)
    # The cabin: raked in front, upright behind, narrower at the top.
    z.hull([(s * 1.45, 0.85, d) for s in (-1, 1) for d in (-2.0, 0.95)] + [(s * 1.45, 1.5, d) for s in (-1, 1) for d in (-2.05, 0.98)]
           + [(s * 1.15, 3.85, d) for s in (-1, 1) for d in (-2.0, 0.3)], 'paint')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        q.hull([(x, 3.7, d) for x in (0.85, 1.2) for d in (-0.62, 0.3)] + [(x, h + v, u) for x in (0.85, 1.2) for u, v in arc(0, 0, 0.32, 0, math.pi, 8)], 'paint', smooth=25)
        q.cyl(0.2, (1.2, h, 0), (1.36, h, 0), 'galv', 20)
        # Lift points for the transporter.
        q.box(0.5, 0.35, 0.5, 1.6, 0.95, 0.35, 'galv')
        q.box(0.5, 0.35, 0.5, 1.6, 0.95, -1.5, 'galv')
        q.box(0.3, 0.12, 0.3, 1.68, 1.3, 0.35, 'yellow')
        q.box(0.3, 0.12, 0.3, 1.68, 1.3, -1.5, 'yellow')
        for y in (1.55, 2.75):
            t = 1.45 - (y - 1.5) * 0.3 / 2.45
            q.beam((t + 0.005, y, -2.0), (t + 0.005, y, 0.6), 0.03, 'seam')
        q.beam((1.37, 1.55, -0.7), (1.17, 3.9, -0.7), 0.03, 'seam')
    z.hull([(s * 0.95, 3.8, d) for s in (-1, 1) for d in (-2.0, -0.98)] + [(s * 0.95, 4.65, -2.0) for s in (-1, 1)] + [(s * 0.95, 4.35, -0.98) for s in (-1, 1)], 'paint')
    z.box(1.1, 0.5, 0.05, 0, 4.0, -2.03, 'paint2')
    z.box(0.8, 1.75, 0.06, -0.35, 1.3, -2.06, 'paint2')
    z.box(0.05, 0.16, 0.06, -0.05, 2.1, -2.1, 'dark')
    z.box(0.75, 1.5, 0.45, 0.75, 1.0, -2.25, 'paint2')
    z.louvre(0.6, 0.55, 0.75, 1.75, -2.49, math.pi, 'galv', 'dark', 6)
    # The elevation drive: a ball screw in its black sleeve down the front.
    z.box(0.75, 0.7, 0.35, 0, 0.9, 1.05, 'paint2')
    z.louvre(0.6, 0.5, 0, 1.0, 1.23, 0.0, 'galv', 'dark', 5)
    z.rod((0, 1.6, 0.98), (0, 3.0, 0.62), 0.09, 'cable', 12)
    z.box(0.34, 0.25, 0.3, 0, 1.55, 0.95, 'galv')
    z.box(1.3, 0.08, 0.95, -0.35, 1.18, -2.55, 'galv')
    z.stairs((-0.35, 0.12, -3.75), (-0.35, 1.22, -3.0), 0.8, 'galv', 'galv')
    z.railing([(-0.98, 1.26, -2.15), (-0.98, 1.26, -3.0)], 'galv', gap=0.8)

    el = pivot('door_sma_el', 0, h, 0, az)
    e = Kit(el, M)
    R, f, v = 3.0, 2.52, 1.2
    yr = v + R * R / (4 * f)
    rr = (0.35, 1.05, 1.7, 2.35, R)
    e.panels([(rr[i], rr[i + 1], c, 0) for i, c in enumerate((12, 12, 24, 24))], f, v, ('panel', 'panel', 'panel2'), 0.01, 19)
    _surface(e, R, f, v, 0.35)
    _hub(e, v, 0.35)
    m = 24
    c = 1 / math.cos(TAU / m / 2)
    e.rev([(3.06 * c, yr - 0.68), (3.06 * c, yr + 0.01), (2.99 * c, yr + 0.02)], 'clad', seg=m, flat=True)
    e.rev([(0.0, 0.42), (0.95, 0.42), (1.1, 0.62), (3.06 * c, yr - 0.68)], 'clad', seg=m, flat=True)
    _seams(e, [(1.1, 0.62), (3.06 * c, yr - 0.68), (3.06 * c, yr)], m, w=0.022)
    for i in range(m):
        a = TAU * i / m
        p, q = polar(2.1 * c, a, 0.62 + (yr - 1.3) * 0.505), polar(2.1 * c, a + TAU / m, 0.62 + (yr - 1.3) * 0.505)
        e.beam(p, q, 0.022, 'seam')
    e.rev([(0.66, -0.2), (0.66, 0.42)], 'paint', seg=32)
    e.rev([(0, -0.2), (0.66, -0.2)], 'paint2', seg=32)
    for s in (-1, 1):
        q = e if s > 0 else e.at(mirror_x())
        # The bent arms that carry the counterweights down either side of the cabin.
        q.box(0.42, 0.36, 0.42, 1.6, -0.18, 0.0, 'paint')
        q.beam((1.0, 0.66, 0.0), (1.72, 0.24, 0.0), 0.3, 'paint', 0.2)
        q.beam((1.7, 0.18, 0.0), (1.72, -0.95, -0.12), 0.2, 'paint', 0.34, up=(0, 0, 1))
        q.box(0.4, 0.8, 0.75, 1.74, -1.65, -0.14, 'paint2')
        q.box(0.42, 0.06, 0.77, 1.74, -1.3, -0.14, 'seam')
    ap = v + 2.42
    for i in range(4):
        q = e.at(yaw(TAU * i / 4))
        r0 = 2.15
        y0 = v + r0 * r0 / (4 * f)
        w = (0.05, 0.2) if i % 2 else (0.045, 0.09)
        q.poly_beam([(0, y0, r0), (0, y0 + 1.25, 1.65), (0, ap, 0.17)], w[0], 'paint', w[1])
        q.box(0.16, 0.05, 0.26, 0, y0 - 0.01, r0, 'galv')
    _subreflector(e, v + 2.26, 0.175, h=0.55, seg=20)


SMA_EL = 4.6


def _walls(k, x, z, w, d, y0, h, mat, seam='seam', pitch=1.2, a=0.0):
    """A box of standing-seam sheet, its joints drawn every `pitch` metres."""
    q = k.at(yaw(a, x, 0, z))
    q.box(w, h, d, 0, y0, 0, mat)
    for s in (-1, 1):
        for i in range(1, int(w / pitch)):
            q.box(0.05, h, 0.04, -w / 2 + i * pitch, y0, s * d / 2, seam)
        for i in range(1, int(d / pitch)):
            q.box(0.04, h, 0.05, s * w / 2, y0, -d / 2 + i * pitch, seam)
    return q


def sma_hangar(M):
    """The SMA's assembly hall and control building: a tall gabled hall with one great
    door, and lower wings with lean-to roofs. Its door looks toward +Z."""
    st = stage('sma_hangar')
    k = Kit(st, M)
    k.box(36.0, 0.3, 24.0, -3.0, -0.25, 2.0, 'concrete')
    _walls(k, 0, 0, 14.0, 16.0, 0, 9.0, 'cream', 'paint2')
    k.prism([(-7.0, 9.0), (7.0, 9.0), (0, 11.6)], -8.0, 8.0, 'cream', axis='z')
    for s in (-1, 1):
        k.plate([(0, 11.75, -8.5), (0, 11.75, 8.5), (s * 7.6, 8.93, 8.5), (s * 7.6, 8.93, -8.5)], 0.14, 'galv')
        for i in range(14):
            u = -8.2 + 16.4 * i / 13
            k.beam((0, 11.86, u), (s * 7.6, 9.04, u), 0.08, 'paint2', 0.08)
        k.box(0.15, 1.6, 16.1, s * 6.98, 0, 0, 'galv')
    k.box(7.4, 7.6, 0.16, 0, 0, 8.02, 'brown')
    for i in range(1, 19):
        k.box(7.3, 0.05, 0.06, 0, 0.4 * i, 8.12, 'dark')
    for s in (-1, 1):
        k.box(0.3, 7.8, 0.3, s * 3.85, 0, 8.05, 'galv')
    k.box(8.0, 0.5, 0.5, 0, 7.6, 8.1, 'galv')
    k.box(6.0, 1.0, 0.1, 0, 8.75, 8.02, 'pane')
    for i in range(6):
        k.box(0.08, 1.0, 0.14, -3.0 + 1.2 * i, 8.75, 8.03, 'paint2')
    # Wings: laboratory to one side, control room to the other.
    _walls(k, -13.0, -1.0, 12.0, 12.0, 0, 3.6, 'cream', 'paint2')
    k.prism([(-19.6, 3.6), (-7.0, 3.6), (-7.0, 5.4), (-19.6, 3.8)], -7.5, 5.5, 'galv', axis='z')
    _facade(k, 12, 1.2, 4, 1, 2.6, 1, 1.5, 1.2, -13.4, 5.0, 0.0)
    _facade(k, 12, 1.2, 4, 1, 2.6, 1, 1.5, 1.2, -19.0, -1.0, -TAU / 4)
    k.box(1.1, 2.2, 0.1, -7.9, 0, 5.02, 'brown')
    _walls(k, 11.0, -2.5, 8.0, 10.0, 0, 3.4, 'galv', 'paint2')
    k.prism([(7.0, 3.4), (15.5, 3.4), (15.5, 3.55), (7.0, 4.8)], -7.9, 2.9, 'paint2', axis='z')
    k.box(3.2, 2.8, 0.12, 11.5, 0, 2.52, 'brown')
    k.box(1.0, 2.1, 0.1, 8.3, 0, 2.52, 'paint2')
    _container(k, -14.0, 9.8, 0.0, 6.06, mat='paint')
    _container(k, 9.0, 8.6, RAD(90), 6.06, mat='blue-paint', door=False)
    k.rev([(1.3, 0), (1.3, 2.6), (0.0, 2.95)], 'paint', x=13.8, z=-9.6, seg=24)
    k.rod((-6.0, 9.3, -7.0), (-6.0, 14.0, -7.0), 0.05, 'galv')
    for i in range(2):
        k.box(1.6, 1.2, 1.2, -15.0 + 3.0 * i, 4.45, -3.0, 'paint2')


def lmt(M):
    """The LMT as it observed in April 2017: segments on the inner 32.5 m only, with the
    outer two rings of the frame still bare."""
    st = stage('lmt')
    k = Kit(st, M)
    k.rev([(24.5, -0.5), (24.5, 0.1), (21.6, 0.1), (21.6, 0.5), (18.4, 0.5), (18.4, 0.1), (0, 0.1)], 'concrete', seg=96, sm=20)
    k.rev([(20.35, 0.5), (20.35, 0.68), (19.65, 0.68), (19.65, 0.5)], 'galv', seg=96)
    k.railing([polar(24.0, TAU * i / 48, 0.1) for i in range(49)], 'galv', gap=3.2)
    k.rev([(2.6, 0.1), (2.6, 1.6), (0, 1.6)], 'concrete', seg=32)
    az = pivot('door_lmt_az', 0, 0, 0, st)
    z = Kit(az, M)
    h = LMT_EL
    b = 13.4
    for sx in (-1, 1):
        for sz in (-1, 1):
            # Two bogies to a corner, standing on the rail along its curve.
            for da in (-0.09, 0.09):
                a = math.atan2(sx, sz) + da
                q = z.at(yaw(a))
                q.box(2.3, 1.0, 1.0, 0, 1.25, 20.0, 'dark')
                for u in (-0.62, 0.62):
                    q.cyl(0.48, (u, 1.17, 19.74), (u, 1.17, 20.26), 'galv', 24)
            q = z.at(yaw(math.atan2(sx, sz)))
            q.hull([(x, y, d) for x in (-2.6, 2.6) for y, d in ((2.2, 18.2), (2.2, 21.0), (3.4, 18.2), (3.4, 20.6))], 'paint')
    # Skirt, then the clad pyramid up to the foot of the tower.
    base = [(-b, -b), (b, -b), (b, b), (-b, b)]
    z.hull([(x, 1.5, d) for x, d in base] + [(x, 3.6, d) for x, d in base], 'clad')
    ti = [(-5.6, -6.4), (5.6, -6.4), (5.6, 4.6), (-5.6, 4.6)]
    z.hull([(x, 3.6, d) for x, d in base] + [(x, 13.0, d) for x, d in ti], 'clad')
    top = [(x, h - 4.0, d) for x in (-5.5, 5.5) for d in (-6.4, 2.3)] + [(x, h + v, u) for x in (-5.5, 5.5) for u, v in arc(0, 0, 2.1, 0, math.pi, 10)]
    z.hull([(x, 13.0, d) for x, d in ti] + top, 'clad', smooth=22)
    for i in range(1, 8):
        t = i / 8
        for (x0, d0), (x1, d1), (u0, w0), (u1, w1) in zip(base, base[1:] + base[:1], ti, ti[1:] + ti[:1]):
            p, q = Vector((x0, 3.6, d0)).lerp(Vector((x1, 3.6, d1)), t), Vector((u0, 13.0, w0)).lerp(Vector((u1, 13.0, w1)), t)
            z.beam(p, q, 0.08, 'seam')
            z.beam((p.x, 1.5, p.z), (p.x, 3.6, p.z), 0.08, 'seam')
    for t in (0.25, 0.5, 0.75):
        for (x0, d0), (x1, d1), (u0, w0), (u1, w1) in zip(base, base[1:] + base[:1], ti, ti[1:] + ti[:1]):
            z.beam(Vector((x0, 3.6, d0)).lerp(Vector((u0, 13, w0)), t), Vector((x1, 3.6, d1)).lerp(Vector((u1, 13, w1)), t), 0.08, 'seam')
    for y in (15.0, 17.5, 20.0, 22.0):
        z.beam((-5.6, y, -6.42), (5.6, y, -6.42), 0.08, 'seam')
        for s in (-1, 1):
            z.beam((s * 5.58, y, -6.4), (s * 5.58, y, 3.6 - (y - 13) * 0.14), 0.07, 'seam')
    for x in (-3.4, -1.1, 1.1, 3.4):
        z.beam((x, 13.0, -6.42), (x, 22.0, -6.42), 0.08, 'seam')
    # The service gallery round the tower, doors, stairs from the ground.
    z.box(17.0, 0.2, 3.0, 0, 13.3, -7.9, 'galv')
    z.railing([(-8.5, 13.5, -6.5), (-8.5, 13.5, -9.4), (8.5, 13.5, -9.4), (8.5, 13.5, -6.5)], 'galv', gap=2.0, w=0.06)
    for x in (-7.8, -2.6, 2.6, 7.8):
        z.beam((x, 13.3, -9.2), (x * 0.9, 11.0, -7.3), 0.2, 'paint')
    z.box(1.3, 2.3, 0.1, -2.2, 13.5, -6.45, 'paint2')
    z.box(1.3, 2.3, 0.1, 5.0, 1.6, -b - 0.02, 'paint2')
    z.box(4.0, 1.9, 0.1, -4.0, 1.6, -b - 0.02, 'galv')
    fl = [((8.8, 1.7, -12.8), (12.0, 5.5, -12.8)), ((12.0, 5.5, -11.6), (8.4, 9.5, -11.6)), ((8.4, 9.5, -10.2), (11.4, 13.4, -10.2))]
    for p, q in fl:
        z.stairs(p, q, 1.0, 'galv', 'galv')
    for x, y, d in ((12.6, 5.4, -12.2), (7.9, 9.4, -10.9), (11.9, 13.3, -9.7)):
        z.box(1.5, 0.12, 2.6, x, y, d, 'galv')
    for x in (7.6, 13.0):
        for d in (-13.4, -9.6):
            z.beam((x, 1.6, d), (x, 13.4, d), 0.16, 'paint')
    z.box(5.6, 0.12, 1.0, 9.8, 13.3, -8.9, 'galv')
    for s in (-1, 1):
        z.cyl(2.0, (s * 5.5, h, 0), (s * 6.6, h, 0), 'paint2', 40)
        z.cyl(1.2, (s * 6.6, h, 0), (s * 7.2, h, 0), 'galv', 32)

    el = pivot('door_lmt_el', 0, h, 0, az)
    _lmt_dish(Kit(el, M))


LMT_EL = 26.0


def _lmt_dish(e):
    R, Ri, f, v = 25.0, 16.25, 17.5, 5.0
    at = lambda r: v + r * r / (4 * f)
    ed = (1.75, 6.58, 11.42, Ri)
    rings = []
    for i, n in enumerate((12, 24, 48)):
        w = (ed[i + 1] - ed[i]) / 4
        rings += [(ed[i] + w * j, ed[i] + w * (j + 1), 2 * n, 0) for j in range(4)]
    e.panels(rings, f, v, ('panel', 'panel', 'panel2'), 0.03, 23, sides=96)
    _surface(e, Ri, f, v, 1.75, seg=96, drop=0.05)
    for i, n in enumerate((12, 24, 48)):
        for j in range(n):
            a = TAU * j / n
            e.beam(polar(ed[i], a, at(ed[i]) - 0.03), polar(ed[i + 1], a, at(ed[i + 1]) - 0.03), 0.09, 'shadow', 0.05)
    e.rev([(1.6, v - 0.6), (1.8, v - 0.6), (1.8, v + 0.15), (1.6, v + 0.15), (1.6, v - 0.6)], 'galv', seg=40)
    e.rev([(1.62, v - 0.1), (0, v - 0.02)], 'blue-paint', seg=40)
    # Outside the segments the backup truss stands bare: 48 radial frames, their rings,
    # and the posts the missing segments' actuators would sit on.
    nb = 48
    node = [16.45, 18.6, 20.75, 22.9, 24.8]
    top = [(r, at(r) - 0.75) for r in node]
    low = [(r, 7.12 + (r - 16.45) * 0.503) for r in node]
    for i in range(nb):
        a, b = TAU * i / nb, TAU * (i + 1) / nb
        for j in range(len(node)):
            e.beam(polar(top[j][0], a, top[j][1]), polar(top[j][0], b, top[j][1]), 0.11, 'mount')
            e.beam(polar(low[j][0], a, low[j][1]), polar(top[j][0], a, top[j][1]), 0.1, 'mount')
            e.rod(polar(top[j][0], a, top[j][1]), polar(top[j][0], a, top[j][1] + 0.5), 0.07, 'galv', 6)
            if j + 1 < len(node):
                e.beam(polar(top[j][0], a, top[j][1]), polar(top[j + 1][0], a, top[j + 1][1]), 0.15, 'mount')
                e.beam(polar(low[j][0], a, low[j][1]), polar(top[j + 1][0], a, top[j + 1][1]), 0.09, 'mount')
                p, q = (a, b) if (i + j) % 2 else (b, a)
                e.beam(polar(top[j][0], p, top[j][1]), polar(top[j + 1][0], q, top[j + 1][1]), 0.08, 'mount')
    # The cladding: rim band, the shallow cone with its radial joints, and the hub.
    yr = at(R)
    e.rev([(16.3, 6.98), (24.9, yr - 2.62)], 'mount', seg=96, sm=20)
    e.rev([(24.9, yr - 2.62), (24.9, yr - 0.1)], 'mount', seg=96)
    outer = [(6.4, 2.9), (14.0, 5.6), (25.1, yr - 2.75)]
    e.rev([(0, 2.5), (6.2, 2.5), (6.4, 2.9)], 'clad', seg=48, sm=20)
    e.rev(outer + [(25.1, yr - 0.05), (24.9, yr - 0.05)], 'clad', seg=96, sm=24)
    _in = [(25.1, yr - 2.75), (25.1, yr - 0.05)]
    _seams(e, outer + _in[1:], 48, w=0.08, lift=0.02)
    for r, y in ((10.0, 4.18), (14.0, 5.6), (19.5, 5.6 + 5.5 * (yr - 8.35) / 11.1), (25.1, yr - 2.75)):
        for i in range(96):
            e.beam(polar(r + 0.01, TAU * i / 96, y - 0.015), polar(r + 0.01, TAU * (i + 1) / 96, y - 0.015), 0.07, 'seam')
    e.rev([(16.2, 6.5), (16.35, 6.5), (16.35, at(16.35) - 0.12), (16.2, at(16.2) - 0.12)], 'mount', seg=96)
    # Ballast wheels: half discs whose rims carry the elevation rack.
    for s in (-1, 1):
        q = e if s > 0 else e.at(mirror_x())
        half = [(u, w) for u, w in arc(0, 0.0, 9.8, math.pi, TAU, 32)]
        q.prism([(-9.8, 0.9)] + half + [(9.8, 0.9)], 7.3, 9.3, 'clad')
        rim = arc(0, 0, 9.95, math.pi, TAU, 32)
        for (u0, w0), (u1, w1) in zip(rim, rim[1:]):
            q.beam((8.3, w0, u0), (8.3, w1, u1), 0.7, 'dark', 0.34, up=(0, (w0 + w1) / 2, (u0 + u1) / 2))
        for i in range(1, 8):
            t = math.pi + math.pi * i / 8
            q.beam((9.32, 1.9 * math.sin(t), 1.9 * math.cos(t)), (9.32, 9.7 * math.sin(t), 9.7 * math.cos(t)), 0.08, 'seam')
        ar = arc(0, 0, 5.6, math.pi, TAU, 20)
        q.poly_beam([(9.32, w, u) for u, w in ar], 0.08, 'seam')
        q.cyl(1.7, (9.3, 0, 0), (9.45, 0, 0), 'paint2', 32)
        # Gussets up to the dish.
        q.hull([(x, 0.9, d) for x in (7.3, 9.3) for d in (-9.8, 9.8)] + [polar(12.6, TAU / 4 + t, 5.0) for t in (-0.75, -0.4, 0, 0.4, 0.75)] + [(6.2, 3.0, d) for d in (-5.5, 5.5)], 'clad')
        for d in (-4.9, 0.0, 4.9):
            q.beam((9.32, 0.9, d), (12.0, 4.55, d * 0.95), 0.08, 'seam')
    for i in range(4):
        a = TAU * (i + 0.5) / 4
        _tube_leg(e, a, 15.6, at(15.6), 1.75, v + 18.0, 0.42, seg=16)
        for t in (0.35, 0.7):
            p = Vector(polar(15.6, a, at(15.6))).lerp(Vector(polar(1.75, a, v + 18.0)), t)
            e.cyl(0.47, p, p + Vector((0, 0.15, 0)), 'galv', 16)
    _subreflector(e, v + 16.9, 1.3, h=2.5, seg=40)
    e.rev([(1.35, v + 17.7), (1.9, v + 17.7), (1.9, v + 18.3), (1.35, v + 18.3)], 'paint', seg=32)
    e.railing([polar(1.85, TAU * i / 12, v + 18.3) for i in range(13)], 'galv', gap=1.2)
    e.rod((0.6, v + 19.4, 0), (0.6, v + 20.6, 0), 0.05, 'galv')


def smt(M):
    """The Heinrich Hertz telescope: a gabled house that turns on a concrete drum and
    opens like a cupboard, two door leaves in front and a roof in two halves."""
    st = stage('smt')
    k = Kit(st, M)
    y0 = 8.0
    k.rev([(8.5, -0.8), (8.5, y0 - 0.9), (8.95, y0 - 0.5), (8.95, y0), (0, y0)], 'concrete', seg=48, sm=20)
    for y in (1.2, 2.4, 3.6, 4.8, 6.0):
        k.hoop(8.5, y, 0.05, 'seam', 48, d=0.04)
    for i in range(12):
        k.beam(polar(8.51, TAU * i / 12, 0), polar(8.51, TAU * i / 12, y0 - 0.9), 0.05, 'seam')
    for a in (0.7, 2.2, 3.5, 5.4):
        _facade(k, 1, 4.9, 2, 1, 1.7, 1, 1.0, 0.9, *[polar(8.46, a)[j] for j in (0, 2)], a)
    k.louvre(2.2, 1.6, *polar(8.46, 4.1, 1.0), 4.1, 'galv', 'dark', 8)
    q = k.at(yaw(1.45))
    q.box(4.2, 3.6, 3.0, 0, 0, 9.4, 'concrete')
    q.box(4.8, 0.25, 3.6, 0, 3.6, 9.5, 'galv')
    q.box(1.4, 2.3, 0.1, 0.7, 0.05, 10.92, 'oxide')
    q.box(1.0, 1.0, 0.1, -1.1, 1.2, 10.92, 'pane')
    # The support building and its covered way.
    q = _walls(k, 20.0, -7.0, 15.0, 9.0, 0, 5.2, 'cream', 'paint2')
    q.prism([(-8.0, 5.2), (8.0, 5.2), (8.0, 5.4), (0, 6.9), (-8.0, 5.4)], -5.0, 5.0, 'galv', axis='z')
    _facade(q, 15, 1.1, 5, 2, 2.6, 2.3, 1.2, 1.1, 0, 4.5, 0.0)
    _facade(q, 15, 1.1, 5, 2, 2.6, 2.3, 1.2, 1.1, 0, -4.5, math.pi)
    q.box(1.2, 2.2, 0.1, 6.6, 0, 4.52, 'oxide')
    k.box(5.0, 2.8, 2.6, 10.6, 0, -4.2, 'cream')
    k.box(5.2, 0.2, 3.0, 10.6, 2.8, -4.2, 'galv')

    dome = pivot('door_smt_dome', 0, 0, 0, st)
    d = Kit(dome, M)
    W, ye, yk = 6.7, 20.4, 22.6
    fl = y0 + 0.25
    d.rev([(8.3, y0 + 0.02), (8.3, fl), (0, fl)], 'galv', seg=48)
    d.railing([polar(8.1, 1.05 + 0.18 * i, fl) for i in range(6)], 'yellow', gap=1.5)
    d.railing([polar(8.1, -1.05 - 0.18 * i, fl) for i in range(6)], 'yellow', gap=1.5)
    for s in (-1, 1):
        q = d if s > 0 else d.at(mirror_x())
        q.box(0.25, ye - fl, 2 * W, W - 0.12, fl, 0, 'clad')
        for i in range(27):
            q.box(0.07, ye - fl - 0.3, 0.16, W + 0.02, fl + 0.1, -W + 0.25 + 0.496 * i, 'paint2')
        for y in (fl + 0.05, 14.2, ye - 0.3):
            q.box(0.16, 0.3, 2 * W + 0.1, W + 0.04, y, 0, 'galv')
        _facade(q, 9, 10.0, 3, 1, 2.6, 1, 1.0, 0.9, W + 0.06, -1.5, TAU / 4)
        # The frame inside, and the receiver room against the wall.
        for zz in (-6.2, -2.2, 1.8, 6.3):
            q.beam((W - 0.4, fl, zz), (W - 0.4, ye - 0.2, zz), 0.22, 'mount')
        for y in (14.0, 17.2, ye - 0.35):
            q.beam((W - 0.4, y, -6.3), (W - 0.4, y, 6.3), 0.18, 'mount')
        q.beam((W - 0.4, 14.0, 1.8), (W - 0.4, ye - 0.35, 6.3), 0.12, 'mount')
        q.beam((W - 0.4, 14.0, -2.2), (W - 0.4, ye - 0.35, -6.3), 0.12, 'mount')
        q.box(1.7, 4.2, 5.4, W - 1.35, fl, -3.4, 'cream')
        _facade(q, 5, fl + 1.3, 2, 1, 2.2, 1, 1.0, 1.1, W - 2.2, -3.4, -TAU / 4)
        q.railing([(W - 2.15, fl + 4.2, -6.0), (W - 2.15, fl + 4.2, -0.75), (W - 0.5, fl + 4.2, -0.75)], 'yellow', gap=1.4)
        q.ladder((W - 0.6, fl, -0.45), (W - 0.6, fl + 5.2, -0.45), 'galv')
    d.box(2 * W, ye - fl, 0.25, 0, fl, -W + 0.12, 'clad')
    d.prism([(-W, ye), (W, ye), (0, yk)], -W, -W + 0.25, 'clad', axis='z')
    for i in range(27):
        d.box(0.16, ye - fl - 0.3, 0.07, -W + 0.25 + 0.496 * i, fl + 0.1, -W - 0.02, 'paint2')
    d.box(1.1, 2.2, 0.12, 2.5, fl, -W - 0.04, 'oxide')
    d.box(3.4, 0.12, 1.4, 2.5, fl - 0.1, -W - 0.6, 'galv')
    d.railing([(0.85, fl, -W - 0.1), (0.85, fl, -W - 1.25), (4.15, fl, -W - 1.25), (4.15, fl, -W - 0.1)], 'yellow', gap=1.2)
    d.louvre(2.0, 1.4, -3.0, 16.0, -W - 0.02, math.pi, 'galv', 'dark', 8)
    d.box(2 * W, 0.35, 0.3, 0, fl - 0.05, W - 0.15, 'dark')
    for name, s in (('l', 1), ('r', -1)):
        # A leaf hangs from its front corner and follows the gable; ribs show inside.
        p = pivot(f'door_smt_door_{name}', s * W, 0, W, dome)
        q = Kit(p, M) if s > 0 else Kit(p, M, mirror_x())
        w = W - 0.02
        q.prism([(0.0, fl + 0.32), (0.0, ye), (-w, yk), (-w, fl + 0.32)], 0.02, 0.2, 'clad', axis='z')
        for i in range(13):
            x = -0.25 - 0.51 * i
            q.box(0.16, ye - fl - 0.6 - x * (yk - ye) / W * 0.9, 0.06, x, fl + 0.4, 0.22, 'paint2')
        for x in (-0.2, -2.2, -4.4, -6.5):
            q.beam((x, fl + 0.4, -0.06), (x, ye - x * (yk - ye) / W - 0.15, -0.06), 0.16, 'mount')
        for y in (9.6, 12.2, 14.8, 17.4, 20.0):
            q.beam((-0.1, y, -0.06), (-w + 0.1, y, -0.06), 0.14, 'mount')
        q.ladder((-1.2, fl + 0.4, -0.2), (-1.2, ye - 0.4, -0.2), 'galv')
        for y in (9.5, 13.0, 16.5, 19.8):
            q.cyl(0.12, (0, y - 0.25, 0.1), (0, y + 0.25, 0.1), 'galv', 12)
    roof = pivot('door_smt_roof', 0, 0, 0, dome)
    for name, s in (('l', 1), ('r', -1)):
        p = pivot(f'door_smt_roof_{name}', s * W, ye, 0, roof)
        q = Kit(p, M) if s > 0 else Kit(p, M, mirror_x())
        rise = yk - ye
        q.plate([(0.25, -0.02, -W - 0.2), (0.25, -0.02, W + 0.15), (-W + 0.02, rise + 0.08, W + 0.15), (-W + 0.02, rise + 0.08, -W - 0.2)], 0.16, 'clad')
        for i in range(17):
            u = -W + 2 * W * i / 16
            q.beam((0.25, 0.09, u), (-W + 0.05, rise + 0.19, u), 0.12, 'paint2', 0.07)
        for i in range(5):
            u = -W + 0.5 + (2 * W - 1.0) * i / 4
            q.beam((-0.4, -0.02, u), (-W + 0.1, rise - 0.12, u), 0.14, 'mount', 0.2)

    az = pivot('door_smt_az', 0, 0, 0, st)
    z = Kit(az, M)
    h = SMT_EL
    z.rev([(1.7, fl), (1.7, fl + 0.5), (1.35, fl + 0.9), (1.35, 10.3), (0, 10.3)], 'mount', seg=32)
    z.hull([(x, 10.3, u) for x in (-2.75, 2.75) for u in (-1.1, 0.8)] + [(x, 11.2, u) for x in (-2.85, 2.85) for u in (-1.2, 0.8)], 'clad')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        q.hull([(x, 11.1, u) for x in (2.1, 2.85) for u in (-1.2, 0.8)] + [(x, h + v, u) for x in (2.2, 2.8) for u, v in arc(0, 0, 0.5, 0, math.pi, 8)], 'clad', smooth=25)
        q.cyl(0.42, (2.8, h, 0), (3.1, h, 0), 'galv', 24)
        q.box(0.9, 0.1, 2.2, 3.3, 11.1, -0.3, 'galv')
        q.railing([(3.7, 11.2, -1.35), (3.7, 11.2, 0.75)], 'yellow', gap=1.0)
        q.box(0.7, 0.9, 0.9, 3.25, 11.2, -0.75, 'dark')
    z.box(2.0, 0.95, 0.7, 0, 11.2, -0.85, 'paint2')

    el = pivot('door_smt_el', 0, h, 0, az)
    e = Kit(el, M)
    R, f, v = 5.0, 3.5, 1.3
    yr = v + R * R / (4 * f)
    rr = (0.45, 1.7, 3.35, R)
    e.panels([(rr[i], rr[i + 1], c, 0) for i, c in enumerate((12, 24, 24))], f, v, ('panel', 'panel', 'panel2'), 0.012, 29)
    _surface(e, R, f, v, 0.45)
    _hub(e, v, 0.45)
    m = 24
    c = 1 / math.cos(TAU / m / 2)
    sh = [(1.9, 0.45), (5.08 * c, yr - 0.95), (5.08 * c, yr + 0.02), (4.99 * c, yr + 0.03)]
    e.rev([(0, 0.45)] + sh, 'clad', seg=m, flat=True)
    _seams(e, sh[:3], m, w=0.03)
    e.box(3.9, 1.3, 1.5, 0, -0.85, 0, 'clad')
    e.box(3.4, 0.7, 2.4, 0, 0.0, 0, 'clad')
    e.box(1.5, 0.9, 1.3, 0, -1.7, 0, 'dark')
    for s in (-1, 1):
        e.cyl(0.35, (s * 1.95, 0, 0), (s * 2.2, 0, 0), 'galv', 24)
    ap = v + 3.35
    for i in range(4):
        q = e.at(yaw(TAU * (i + 0.5) / 4))
        r0 = 4.55
        q.beam((0, v + r0 * r0 / (4 * f) - 0.02, r0), (0, ap + 0.32, 0.5), 0.09, 'clad', 0.34)
        q.box(0.3, 0.12, 0.4, 0, v + r0 * r0 / (4 * f) - 0.06, r0, 'galv')
    e.rev([(0.42, ap + 0.1), (0.6, ap + 0.1), (0.6, ap + 0.55), (0.42, ap + 0.55), (0.42, ap + 0.1)], 'clad', seg=24)
    for i in range(6):
        e.rod(polar(0.44, TAU * (i // 2 * 2 + 0.5) / 6, ap + 0.45), polar(0.25, TAU * (i + 0.5) / 6, ap - 0.02), 0.025, 'dark', 6)
    _subreflector(e, ap - 0.16, 0.345, h=0.35, body='dark')


SMT_EL = 14.2


SPT_EL = 10.8


def _spt_rim(r, a, y=0.0):
    """A point over the offset aperture: r and a are about the dish's own centre, 5.3 m
    from the parent paraboloid's axis; y is height above the reflecting surface."""
    x, _, z = polar(r, a)
    return (x, 3.6 + (x * x + (z - 5.3) ** 2) / 28.0 + y, z - 1.9)


def _shell(k, rows, mat, smooth=False):
    """Quads between rows of points; sheet metal, seen from both sides."""
    n = len(rows[0])
    vs = [p for row in rows for p in row]
    fs = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(len(rows) - 1) for i in range(n - 1)]
    k.add(mat, vs, fs, smooth)


def spt(M):
    """The South Pole Telescope: an offset dish with nothing in its beam, the receiver
    cabin on the long arm of an L, and the Dark Sector Laboratory it is joined to."""
    st = stage('spt')
    k = Kit(st, M)
    # Control room on steel legs under the telescope, its walls drawn in at the corners.
    k.rev([(4.05, 2.5), (4.22, 2.5), (4.22, 2.9), (4.05, 2.9)], 'green', seg=12, flat=True)
    k.frustum(4.1, 2.5, 4.1, 5.7, 'blue-dark', 12)
    for i in range(12):
        a = TAU * (i + 0.5) / 12
        k.beam(polar(4.13, a, 2.5), polar(4.13, a, 5.7), 0.1, 'galv')
    k.frustum(4.4, 5.7, 4.4, 5.95, 'galv', 12)
    k.railing([polar(4.25, TAU * (i + 0.5) / 12, 5.95) for i in range(13)], 'yellow', gap=1.3, w=0.05)
    k.rev([(2.6, 5.95), (2.2, 7.1), (0, 7.1)], 'paint', seg=32, sm=20)
    for i in range(6):
        a = TAU * (i + 0.5) / 6
        k.rod(polar(3.4, a, 2.55), polar(5.2, a + 0.12, 0.0), 0.16, 'paint', 12)
        k.rod(polar(3.4, a, 2.55), polar(3.2, a - 0.35, 0.0), 0.12, 'paint', 12)
        k.box(1.0, 0.2, 1.0, *polar(5.2, a + 0.12, -0.05), 'wood', a)
        k.box(0.8, 0.2, 0.8, *polar(3.2, a - 0.35, -0.05), 'wood', a)
    k.rev([(1.4, 0), (1.4, 2.5)], 'paint', seg=24)
    k.stairs((-2.0, 0.0, -8.6), (-2.0, 2.6, -5.4), 1.1, 'wood', 'wood', step=0.2)
    k.box(2.6, 0.14, 1.7, -1.6, 2.5, -4.7, 'wood')
    k.box(1.0, 2.0, 0.1, -1.05, 2.65, -3.98, 'paint')
    for a in (2.0, 4.6, 5.4):
        k.box(0.9, 0.6, 0.08, *polar(4.1 * math.cos(TAU / 24) + 0.01, TAU * round(a / TAU * 12) / 12, 4.2), 'pane', TAU * round(a / TAU * 12) / 12)
    # The covered way to the laboratory.
    k.box(10.8, 2.1, 2.3, 9.2, 2.6, -1.0, 'blue-dark')
    k.box(10.4, 0.16, 2.6, 9.4, 4.7, -1.0, 'galv')
    for x in (6.4, 9.6, 12.8):
        for s in (-1, 1):
            k.rod((x, 0, -1.0 + s * 1.3), (x, 2.75, -1.0 + s * 0.8), 0.1, 'paint', 8)
    _dsl(k.at(Matrix.Translation((24.0, 0, -1.0))))

    az = pivot('door_spt_az', 0, 0, 0, st)
    z = Kit(az, M)
    h = SPT_EL
    z.rev([(1.75, 7.1), (1.75, 7.35), (0, 7.35)], 'galv', seg=40)
    z.box(7.0, 0.55, 3.6, 0, 7.35, -0.2, 'green')
    for s in (-1, 1):
        q = z if s > 0 else z.at(mirror_x())
        sec = [(-1.45, 7.6)] + [(-u, w) for u, w in arc(0, h, 1.2, 0, math.pi, 14)] + [(1.45, 7.6)]
        q.prism(sec, 2.55, 3.35, 'green')
        for y in (8.2, 8.9, 9.6):
            q.box(0.96, 0.12, 2.75, 2.95, y, 0, 'green')
        q.cyl(0.75, (3.35, h, 0), (3.6, h, 0), 'galv', 32)
        q.cyl(0.5, (2.3, h, 0), (2.55, h, 0), 'galv', 32)
        q.box(0.9, 1.1, 0.9, 3.0, 7.9, -1.85, 'paint')
        q.box(0.7, 0.12, 3.8, 3.85, 7.8, -0.2, 'galv')
        q.railing([(4.15, 7.92, -2.05), (4.15, 7.92, 1.65)], 'yellow', gap=1.3)
        q.beam((3.9, 7.8, -1.6), (3.3, 7.45, -1.6), 0.12, 'galv')
        q.beam((3.9, 7.8, 1.2), (3.3, 7.45, 1.2), 0.12, 'galv')

    el = pivot('door_spt_el', 0, h, 0, az)
    _spt_dish(Kit(el, M))


def _spt_dish(e):
    d = e.at(Matrix.Translation((0, 0, -1.9)))
    rr = (0.0, 0.8, 1.65, 2.5, 3.35, 4.2, 5.0)
    rnd = random.Random(31)
    for i, n in enumerate((6, 12, 30, 42, 60, 66)):
        ang = max(1, math.ceil(60 / n))
        for j in range(n):
            d.sector(max(rr[i], 0.0) + 0.006, rr[i + 1] - 0.006, TAU * j / n, TAU * (j + 1) / n, 7.0, 3.6, rnd.choice(('panel', 'panel', 'panel2')), 0.012, ang, 1, 5.3)
    n = 72
    ang = [TAU * i / n for i in range(n + 1)]
    _shell(e, [[_spt_rim(max(r, 0.02), a, -0.03) for a in reversed(ang)] for r in (0.0, 1.7, 3.4, 5.02)], 'shadow')
    # Backing cone in 24 wedges: a level hub ring below, the tilted rim above.
    m = 24
    A = [TAU * i / m for i in range(m + 1)]
    hub = lambda a: polar(2.0, a, 1.05)
    rim = [Vector(_spt_rim(5.08, a, -0.55)) for a in A]
    base = [Vector(hub(a)) + Vector((0, 0, -1.9)) for a in A]
    _shell(e, [[tuple(p) for p in base], [tuple(p) for p in rim]], 'clad')
    _shell(e, [[tuple(p) for p in rim], [_spt_rim(5.08, a, 0.02) for a in A], [_spt_rim(5.0, a, 0.02) for a in A]], 'dark')
    for i in range(m):
        out = Vector(polar(1.0, A[i])) * 0.015
        e.beam(base[i] + out, rim[i] + out, 0.05, 'seam')
        # The black sawtooth edge.
        p, q, t = Vector(_spt_rim(5.09, A[i], -0.5)), Vector(_spt_rim(5.09, A[i + 1], -0.5)), Vector(_spt_rim(5.09, (A[i] + A[i + 1]) / 2, -1.0))
        w = Vector(polar(0.04, (A[i] + A[i + 1]) / 2))
        e.solid('dark', [tuple(p - w), tuple(q - w), tuple(t - w), tuple(p + w), tuple(q + w), tuple(t + w)], [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])
    d.rev([(0, -0.75), (1.75, -0.75), (2.0, -0.5), (2.0, 1.05)], 'paint', seg=32)
    d.cyl(0.7, (0, 0.1, -1.95), (0, 0.1, -2.08), 'dark', 24)
    for i in range(5):
        d.box(1.2 - 0.12 * abs(i - 2), 0.06, 0.06, 0, -0.3 + 0.2 * i, -2.1, 'galv')
    web = [(-3.4, -0.55), (-3.4, 0.6), (0.1, 0.82), (3.3, 2.8), (3.75, 4.9), (6.9, 4.9), (6.7, 4.4), (4.7, 3.65), (0.7, -0.75), (-0.4, -0.95)]
    for s in (-1, 1):
        q = e if s > 0 else e.at(mirror_x())
        # The L: a plate girder under the dish and out to the cabin, then up beside it.
        q.prism(web, 1.62, 1.93, 'paint')
        for a, b in zip(web, web[1:] + web[:1]):
            q.beam((1.78, a[1], a[0]), (1.78, b[1], b[0]), 0.62, 'paint', 0.1, up=(0, a[0] - b[0], b[1] - a[1]))
        for u, lo, hi in ((-2.2, -0.65, 0.65), (-1.0, -0.8, 0.75), (1.5, 0.0, 1.7), (2.6, 1.2, 2.4), (3.6, 2.35, 4.0), (4.6, 3.45, 4.85), (5.6, 3.95, 4.85)):
            q.beam((1.96, lo, u), (1.96, hi, u), 0.1, 'paint', 0.06)
        q.cyl(0.85, (1.95, 0, 0), (2.25, 0, 0), 'galv', 32)
        # The elevation rack.
        ar = arc(0, 0, 2.55, RAD(180), RAD(318), 18)
        for (u0, w0), (u1, w1) in zip(ar, ar[1:]):
            q.beam((2.22, w0, u0), (2.22, w1, u1), 0.28, 'dark', 0.22, up=(0, (w0 + w1) / 2, (u0 + u1) / 2))
        for t in (180, 214, 249, 283, 318):
            q.beam((2.22, 0.5 * math.sin(RAD(t)), 0.5 * math.cos(RAD(t))), (2.22, 2.5 * math.sin(RAD(t)), 2.5 * math.cos(RAD(t))), 0.16, 'paint')
        q.box(0.7, 1.5, 1.2, 1.35, -2.1, -2.6, 'dark')
        q.beam((1.6, -0.5, -2.6), (1.35, -0.75, -2.6), 0.4, 'paint')
        # Tubes that brace the dish and the cabin off the girder.
        q.rod((1.9, 1.3, 1.2), tuple(Vector(_spt_rim(4.7, 0.95, -0.6))), 0.09, 'paint', 8)
        q.rod((1.8, 0.7, -3.2), tuple(Vector(_spt_rim(4.4, 2.3, -1.3))), 0.09, 'paint', 8)
        q.rod((1.8, 4.9, 5.2), (1.12, 8.4, 5.2), 0.1, 'paint', 8)
        q.rod((1.8, 4.9, 6.4), (1.12, 8.4, 6.7), 0.1, 'paint', 8)
    e.box(3.3, 0.35, 0.4, 0, 4.45, 6.3, 'paint')
    e.box(3.3, 0.5, 0.35, 0, -0.5, -3.1, 'paint')
    # Receiver cabin, 5.5 by 2.1 by 3.4 m, its long side along the beam.
    zc, y0 = 5.35, 5.0
    e.box(2.1, 5.5, 3.4, 0, y0, zc, 'paint')
    for y in (6.35, 7.7, 9.05):
        for s in (-1, 1):
            e.box(0.03, 0.05, 3.4, s * 1.055, y, zc, 'seam')
        e.box(2.1, 0.05, 0.03, 0, y, zc + 1.705, 'seam')
    e.box(3.7, 0.3, 3.2, 0, y0 - 0.25, 5.2, 'galv')
    e.box(1.2, 1.2, 0.08, 0, 8.9, zc - 1.72, 'shadow')
    e.box(1.4, 0.1, 0.5, 0, 10.2, zc - 1.9, 'galv')
    _site_ladder(e, 0.55, y0 + 0.2, y0 + 5.4, zc + 1.82)
    for a, b in (((-1.0, 1.25), (1.0, 1.25)), ((-1.0, -1.35), (1.0, -1.35))):
        e.beam((a[0], y0 + 5.55, zc + a[1]), (b[0], y0 + 5.55, zc + b[1]), 0.12, 'green')
    e.box(2.3, 0.14, 0.3, 0, y0 + 0.02, zc + 1.75, 'green')
    # Guard ring and side shields, plain aluminium sheet with trusses behind.
    a0, a1, ns = 0.85, TAU - 0.85, 20
    aa = [a0 + (a1 - a0) * i / ns for i in range(ns + 1)]
    inner = [_spt_rim(5.12, a, 0.05) for a in aa]
    outer = [_spt_rim(6.6, a, 0.55) for a in aa]
    _shell(e, [inner, outer], 'panel')
    for i, a in enumerate(aa):
        o = Vector(outer[i])
        e.beam(Vector(inner[i]), o, 0.07, 'galv')
        e.rod(o, _spt_rim(5.1, a, -0.6), 0.045, 'paint', 6)
        if i:
            e.beam(outer[i - 1], o, 0.08, 'galv')
    for s, i in ((1, 0), (-1, -1)):
        p, q = Vector(inner[i]), Vector(outer[i])
        c0, c1 = Vector((s * 1.12, 5.4, 3.75)), Vector((s * 1.9, 9.6, 3.9))
        rows = [[tuple(p.lerp(c0, t / 5)) for t in range(6)], [tuple(q.lerp(c1, t / 5)) for t in range(6)]]
        _shell(e, rows, 'panel')
        for t in range(6):
            e.beam(rows[0][t], rows[1][t], 0.07, 'galv')
        e.beam(p, c0, 0.08, 'galv')
        e.beam(q, c1, 0.1, 'galv')
        e.beam(c1, (s * 1.05, 9.5, 4.4), 0.09, 'paint')
        m0 = (p + q + c0 + c1) / 4
        e.rod(m0, (s * 1.78, 4.4, 4.6), 0.06, 'paint', 6)


def _dsl(k):
    """The Dark Sector Laboratory: a blue two-storey box on legs, clear of drifting snow,
    with the conical ground shield of the BICEP receiver on its roof."""
    w, d, y0, y1, c = 19.0, 9.6, 3.0, 10.4, 1.3
    plan = [(-w / 2 + c, -d / 2), (w / 2 - c, -d / 2), (w / 2, -d / 2 + c), (w / 2, d / 2 - c), (w / 2 - c, d / 2), (-w / 2 + c, d / 2), (-w / 2, d / 2 - c), (-w / 2, -d / 2 + c)]
    k.prism(plan, y0, y1, 'blue-paint', axis='y')
    k.prism([(x * 1.015, z * 1.03) for x, z in plan], y1, y1 + 0.25, 'galv', axis='y')
    k.prism([(x * 1.008, z * 1.015) for x, z in plan], y0 - 0.2, y0, 'galv', axis='y')
    k.prism([(x * 1.003, z * 1.006) for x, z in plan], 6.62, 6.78, 'galv', axis='y')
    for s in (-1, 1):
        for i in range(1, 14):
            k.box(0.05, y1 - y0, 0.04, -w / 2 + c + (w - 2 * c) * i / 14, y0, s * d / 2, 'blue-dark')
        for i in range(1, 6):
            k.box(0.04, y1 - y0, 0.05, s * w / 2, y0, -d / 2 + c + (d - 2 * c) * i / 6, 'blue-dark')
        for x in (-6.0, -2.0, 2.0, 6.0):
            for y in (4.4, 8.1):
                _oval(k, x, y, s * d / 2, 0.0 if s > 0 else math.pi)
        for zz in (-1.6, 1.6):
            for y in (4.4, 8.1):
                _oval(k, s * w / 2, y, zz, s * TAU / 4)
    for x in (-7.4, -2.5, 2.5, 7.4):
        for s in (-1, 1):
            k.rod((x, 0, s * 4.4), (x, y0 - 0.2, s * 3.6), 0.16, 'paint', 10)
            k.rod((x, 0, s * 4.4), (x + (2.2 if x < 0 else -2.2), y0 - 0.2, s * 3.6), 0.1, 'paint', 8)
            k.box(0.9, 0.2, 0.9, x, -0.05, s * 4.4, 'wood')
        k.beam((x, y0 - 0.3, -3.6), (x, y0 - 0.3, 3.6), 0.25, 'paint')
        k.rod((x, 0.3, -4.3), (x, y0 - 0.4, 3.4), 0.07, 'paint', 6)
    # Stairs and landings on the end away from the telescope.
    ex = w / 2
    for y in (y0, 6.7):
        k.box(1.8, 0.14, 4.6, ex + 0.95, y - 0.14, 0.0, 'wood')
        k.box(0.08, 2.1, 1.0, ex + 0.03, y, 0.0, 'paint')
        k.railing([(ex + 0.1, y, -2.3), (ex + 1.85, y, -2.3), (ex + 1.85, y, 2.3), (ex + 0.1, y, 2.3)], 'wood', gap=1.2, w=0.06)
    k.stairs((ex + 1.0, 0.0, 6.6), (ex + 1.0, y0 - 0.05, 2.4), 1.2, 'wood', 'wood', step=0.2)
    k.stairs((ex + 1.2, y0, -2.1), (ex + 1.2, 6.65, 2.0), 0.9, 'wood', 'wood', step=0.2)
    for z in (-2.2, 2.2):
        k.beam((ex + 1.75, 0, z), (ex + 1.75, 6.6, z), 0.16, 'wood')
    k.railing([(-w / 2 + 0.3, y1 + 0.25, -d / 2 + 0.3), (w / 2 - 0.3, y1 + 0.25, -d / 2 + 0.3), (w / 2 - 0.3, y1 + 0.25, d / 2 - 0.3), (-w / 2 + 0.3, y1 + 0.25, d / 2 - 0.3), (-w / 2 + 0.3, y1 + 0.25, -d / 2 + 0.3)], 'yellow', gap=1.8, w=0.05)
    k.rev([(1.7, y1 + 0.25), (1.8, y1 + 1.0), (4.3, y1 + 4.4), (4.2, y1 + 4.45), (1.7, y1 + 1.05), (0, y1 + 1.0)], 'paint', x=3.6, seg=16, flat=True)
    for i in range(16):
        a = TAU * i / 16
        p, q = Vector(polar(1.82, a, y1 + 1.0)), Vector(polar(4.34, a, y1 + 4.4))
        o = Vector((3.6, 0, 0))
        k.beam(p + o, q + o, 0.09, 'galv')
        k.beam(q + o, Vector(polar(4.34, a + TAU / 16, y1 + 4.4)) + o, 0.1, 'galv')
    k.rod((-6.5, y1 + 0.2, -2.0), (-6.5, y1 + 2.4, -2.0), 0.18, 'galv', 12)
    k.rod((-7.5, y1 + 0.2, 2.0), (-7.5, y1 + 4.2, 2.0), 0.05, 'galv', 6)
    k.box(1.6, 1.1, 1.2, -4.2, y1 + 0.25, 1.5, 'paint')


def _oval(k, x, y, z, a):
    """A window with half-round ends."""
    q = k.at(yaw(a, x, y, z))
    for r, d0, d1, mat in ((0.52, -0.05, 0.05, 'galv'), (0.4, -0.05, 0.075, 'pane')):
        pts = [(u, w + 0.35) for u, w in arc(0, 0, r, 0, math.pi, 8)] + [(u, w - 0.35) for u, w in arc(0, 0, r, math.pi, TAU, 8)]
        q.prism(pts, d0, d1, mat, axis='z')


RACK_U = 0.04445


def maser_rack(M):
    """The recording equipment of one station, front toward +Z: a hydrogen maser and two
    19-inch racks with four Mark 6 recorders and four R2DBE digital back ends."""
    st = stage('maser_rack')
    k = Kit(st, M)
    _maser(k.at(Matrix.Translation((-0.78, 0, 0))))
    for n, x in enumerate((0.1, 0.78)):
        _rack(k.at(Matrix.Translation((x, 0, 0))), n)
    # The maser's 10 MHz and one pulse per second run overhead to both racks.
    for i, z in enumerate((-0.16, -0.22)):
        k.path([(-0.62 + 0.04 * i, 1.0, -0.36), (-0.62 + 0.04 * i, 1.5, -0.4), (-0.5, 2.06, z), (0.1 + 0.05 * i, 2.09, z), (0.78, 2.09, z)], 0.006, 'cable-blue' if i else 'cable', 6)


def _maser(k):
    w, h, d = 0.46, 1.07, 0.76
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl(0.035, (sx * 0.18 - 0.012, 0.035, sz * 0.31), (sx * 0.18 + 0.012, 0.035, sz * 0.31), 'cable', 12)
            k.box(0.05, 0.03, 0.05, sx * 0.18, 0.055, sz * 0.31, 'galv')
    k.box(w, h - 0.085, d, 0, 0.085, 0, 'rack-black')
    k.box(w + 0.012, 0.02, d + 0.012, 0, h - 0.02, 0, 'dark')
    k.box(w + 0.01, 0.32, 0.12, 0, 0.085, -d / 2 - 0.06, 'rack-black')
    f = d / 2
    for s in (-1, 1):
        k.path([(s * (w / 2 + 0.002), 0.8, 0.16), (s * (w / 2 + 0.035), 0.8, 0.14), (s * (w / 2 + 0.035), 0.8, -0.14), (s * (w / 2 + 0.002), 0.8, -0.16)], 0.008, 'galv', 8)
        for i in range(9):
            k.box(0.004, 0.008, 0.36, s * (w / 2 + 0.002), 0.22 + 0.022 * i, 0, 'shadow')
    # Header with the display, then the hinged control panels under it.
    k.box(0.42, 0.16, 0.014, 0, 0.88, f + 0.006, 'alu-panel')
    k.box(0.17, 0.062, 0.008, -0.09, 0.945, f + 0.014, 'shadow')
    for j in range(4):
        k.box(0.13 - 0.02 * (j % 2), 0.005, 0.004, -0.1 - 0.01 * (j % 2), 0.955 + 0.012 * j, f + 0.019, 'led-green')
    for i in range(4):
        for j in range(3):
            k.box(0.014, 0.012, 0.008, 0.06 + 0.022 * i, 0.945 + 0.021 * j, f + 0.015, 'dark')
    for i in range(6):
        k.rod((-0.16 + 0.045 * i, 0.91, f + 0.012), (-0.16 + 0.045 * i, 0.91, f + 0.017), 0.004, 'led-green' if i != 4 else 'led-amber', 8)
    k.box(0.42, 0.012, 0.02, 0, 0.862, f + 0.008, 'dark')
    for y, hh in ((0.62, 0.23), (0.37, 0.23), (0.12, 0.23)):
        k.box(0.42, hh, 0.012, 0, y, f + 0.005, 'dark')
        for s in (-1, 1):
            k.rod((s * 0.19, y + hh - 0.025, f + 0.01), (s * 0.19, y + hh - 0.025, f + 0.018), 0.008, 'galv', 10)
    for i in range(8):
        k.box(0.012, 0.02, 0.012, -0.155 + 0.044 * i, 0.74, f + 0.014, 'galv')
        k.rod((-0.155 + 0.044 * i, 0.785, f + 0.01), (-0.155 + 0.044 * i, 0.785, f + 0.015), 0.004, 'led-green', 8)
        k.rod((-0.155 + 0.044 * i, 0.675, f + 0.01), (-0.155 + 0.044 * i, 0.675, f + 0.024), 0.009, 'cable', 10)
    for i in range(11):
        k.box(0.32, 0.007, 0.004, 0, 0.17 + 0.014 * i, f + 0.012, 'shadow')
    k.box(0.12, 0.03, 0.004, 0.1, 0.55, f + 0.012, 'paint2')
    for i in range(6):
        k.rod((-0.15 + 0.06 * i, 0.93, -f), (-0.15 + 0.06 * i, 0.93, -f - 0.018), 0.008, 'gold', 10)


def _rack(k, n):
    w, h, d = 0.6, 2.05, 0.9
    U = RACK_U
    f = d / 2 - 0.06
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box(0.045, h - 0.06, 0.045, sx * (w / 2 - 0.0225), 0.04, sz * (d / 2 - 0.0225), 'rack-black')
        k.box(0.012, h - 0.12, d - 0.09, sx * (w / 2 - 0.008), 0.06, 0, 'rack-black')
        k.box(0.03, 42 * U + 0.02, 0.012, sx * 0.247, 0.075, f - 0.014, 'galv')
        k.box(0.02, 0.05, 0.05, sx * 0.25, 0.0, d / 2 - 0.08, 'dark')
        k.box(0.02, 0.05, 0.05, sx * 0.25, 0.0, -d / 2 + 0.08, 'dark')
    k.box(w, 0.04, d, 0, 0.04, 0, 'rack-black')
    k.box(w, 0.05, d, 0, h - 0.05, 0, 'rack-black')
    k.box(0.53, h - 0.14, 0.012, 0, 0.07, -d / 2 + 0.03, 'shadow')
    y = 0.085
    # Two recorders to a rack, each a system chassis with its expansion chassis.
    for r in range(2):
        for part in range(2):
            _mark6(k, y, f, part == 0, seed=4 * n + 2 * r + part)
            y += 5 * U
        k.box(0.4826, U - 0.003, 0.006, 0, y, f, 'rack-black')
        y += U
    for r in range(2):
        _r2dbe(k, y, f, r)
        y += U
        k.box(0.4826, U - 0.003, 0.006, 0, y, f, 'rack-black')
        for i in range(24):
            k.box(0.012, 0.022, 0.003, -0.207 + 0.018 * i, y + 0.01, f + 0.002, 'shadow')
        y += U
    # The two coax pairs from the down-converter to each back end.
    top = y + 0.02
    if n == 0:
        _downconverter(k, y, f)
        y += 3 * U
    else:
        _timing(k, y, f)
        y += 4 * U
    for r in range(2):
        yy = 0.085 + (22 + 2 * r) * U + 0.021
        for i in range(2):
            x0 = 0.12 + 0.03 * i
            k.path([(x0, yy, f + 0.014), (x0, yy, f + 0.045), (x0 + 0.06, yy + 0.03, f + 0.06), (0.235, yy + 0.09, f + 0.045), (0.235, top + 0.02, f + 0.03), (0.21 - 0.03 * i - 0.06 * r, top + 0.02, f + 0.025), (0.21 - 0.03 * i - 0.06 * r, top + 0.02, f + 0.005)], 0.0035, 'cable-blue' if i else 'cable', 6)
    while y + U < 0.085 + 42 * U:
        g = 3 if y + 3 * U < 0.085 + 42 * U else 1
        k.box(0.4826, g * U - 0.003, 0.005, 0, y, f, 'rack-black')
        for s in (-1, 1):
            k.rod((s * 0.233, y + 0.02, f + 0.002), (s * 0.233, y + 0.02, f + 0.006), 0.005, 'galv', 8)
        y += g * U


def _mark6(k, y, f, system, seed):
    """One 5U chassis: two bays of eight-disk modules over a perforated grille, with the
    SAS cables looped from each module to the connectors under it."""
    U = RACK_U
    H = 5 * U - 0.004
    k.box(0.434, H, 0.66, 0, y, f - 0.33, 'dark')
    k.box(0.4826, H, 0.006, 0, y, f, 'rack-black')
    for s in (-1, 1):
        k.path([(s * 0.226, y + 0.05, f + 0.003), (s * 0.226, y + 0.05, f + 0.034), (s * 0.226, y + H - 0.05, f + 0.034), (s * 0.226, y + H - 0.05, f + 0.003)], 0.005, 'galv', 8)
    for i, s in enumerate((-1, 1)):
        x = s * 0.103
        yb, hb = y + 0.066, H - 0.074
        k.box(0.2, hb + 0.006, 0.004, x, yb - 0.003, f + 0.004, 'shadow')
        k.box(0.192, hb, 0.024, x, yb, f + 0.012, 'module')
        k.box(0.1, 0.03, 0.003, x - 0.03, yb + hb - 0.045, f + 0.0255, 'paint2')
        for j in range(2):
            k.box(0.07 - 0.02 * j, 0.003, 0.002, x - 0.035, yb + hb - 0.026 - 0.009 * j, f + 0.0275, 'shadow')
        k.rod((x + 0.04, yb + hb - 0.03, f + 0.024), (x + 0.04, yb + hb - 0.03, f + 0.027), 0.008, ('oxide', 'yellow', 'led-green', 'cable-blue')[(seed + i) % 4], 12)
        k.poly_beam([(x - 0.05, yb + 0.035, f + 0.024), (x - 0.05, yb + 0.035, f + 0.05), (x + 0.05, yb + 0.035, f + 0.05), (x + 0.05, yb + 0.035, f + 0.024)], 0.009, 'galv')
        k.box(0.016, 0.03, 0.008, x + 0.08, yb + hb - 0.05, f + 0.027, 'galv')
        for j in range(8):
            k.box(0.004, 0.003, 0.002, x - 0.076 + 0.0075 * j, yb + 0.066, f + 0.0248, 'led-green')
        for j in range(2):
            cx = x + (0.02 + 0.035 * j)
            k.box(0.022, 0.011, 0.014, cx, yb + 0.012, f + 0.029, 'cable-blue')
            k.path([(cx, yb + 0.017, f + 0.036), (cx, yb + 0.012, f + 0.062), (cx + 0.004, yb - 0.02, f + 0.066), (cx - 0.004, y + 0.03, f + 0.04), (cx - 0.004, y + 0.03, f + 0.012)], 0.0045, 'cable', 6)
            k.box(0.022, 0.011, 0.014, cx - 0.004, y + 0.0245, f + 0.01, 'cable-blue')
        for a in range(3):
            for b in range(8):
                k.box(0.005, 0.006, 0.002, x - 0.085 + 0.0095 * b, y + 0.014 + 0.013 * a, f + 0.0035, 'shadow')
    if system:
        k.rod((-0.002, y + 0.02, f + 0.003), (-0.002, y + 0.02, f + 0.008), 0.006, 'galv', 12)
        k.box(0.004, 0.004, 0.003, -0.002, y + 0.036, f + 0.004, 'led-green')
        k.box(0.004, 0.004, 0.003, -0.002, y + 0.046, f + 0.004, 'led-amber')


def _r2dbe(k, y, f, r):
    U = RACK_U
    k.box(0.434, U - 0.006, 0.5, 0, y + 0.001, f - 0.25, 'galv')
    k.box(0.4826, U - 0.003, 0.006, 0, y, f, 'alu-panel')
    for a in range(3):
        for b in range(16):
            k.box(0.006, 0.006, 0.002, -0.2 + 0.0105 * b, y + 0.01 + 0.01 * a, f + 0.0035, 'shadow')
    for i in range(6):
        k.rod((0.0 + 0.03 * i, y + 0.021, f + 0.003), (0.0 + 0.03 * i, y + 0.021, f + 0.014), 0.0035, 'gold', 8)
    for i in range(3):
        k.box(0.004, 0.004, 0.002, 0.19 + 0.01 * i, y + 0.03, f + 0.0035, 'led-green')
    k.rod((0.2, y + 0.015, f + 0.003), (0.2, y + 0.015, f + 0.007), 0.006, 'cable', 10)
    for s in (-1, 1):
        k.rod((s * 0.233, y + 0.02, f + 0.003), (s * 0.233, y + 0.02, f + 0.007), 0.005, 'galv', 8)


def _downconverter(k, y, f):
    U = RACK_U
    k.box(0.434, 3 * U - 0.006, 0.4, 0, y + 0.001, f - 0.2, 'dark')
    k.box(0.4826, 3 * U - 0.003, 0.006, 0, y, f, 'alu-panel')
    for i in range(8):
        k.rod((-0.15 + 0.03 * i, y + 0.035, f + 0.003), (-0.15 + 0.03 * i, y + 0.035, f + 0.014), 0.004, 'gold', 8)
        k.rod((-0.15 + 0.03 * i, y + 0.075, f + 0.003), (-0.15 + 0.03 * i, y + 0.075, f + 0.016), 0.008, 'cable', 12)
        k.box(0.004, 0.004, 0.002, -0.15 + 0.03 * i, y + 0.1, f + 0.0035, 'led-green')
    k.box(0.07, 0.035, 0.004, 0.16, y + 0.07, f + 0.004, 'shadow')
    k.box(0.05, 0.012, 0.002, 0.16, y + 0.082, f + 0.0065, 'led-green')


def _timing(k, y, f):
    """The GPS receiver and the scope that compares its pulse with the maser's."""
    U = RACK_U
    k.box(0.434, U - 0.006, 0.3, 0, y + 0.001, f - 0.15, 'dark')
    k.box(0.4826, U - 0.003, 0.006, 0, y, f, 'paint2')
    k.box(0.12, 0.022, 0.003, -0.1, y + 0.01, f + 0.004, 'shadow')
    k.box(0.09, 0.009, 0.002, -0.1, y + 0.016, f + 0.006, 'led-green')
    for i in range(5):
        k.box(0.012, 0.01, 0.005, 0.02 + 0.02 * i, y + 0.016, f + 0.005, 'dark')
    y += U
    k.box(0.4826, 0.004, 0.4, 0, y, f - 0.2, 'rack-black')
    k.box(0.32, 3 * U - 0.02, 0.14, -0.05, y + 0.006, f - 0.08, 'paint2')
    k.box(0.17, 0.09, 0.004, -0.11, y + 0.019, f - 0.009, 'shadow')
    for i in range(5):
        k.box(0.16, 0.0007, 0.001, -0.11, y + 0.028 + 0.018 * i, f - 0.0065, 'dark')
    k.box(0.07, 0.002, 0.002, -0.155, y + 0.04, f - 0.0062, 'led-amber')
    k.box(0.002, 0.045, 0.002, -0.12, y + 0.04, f - 0.0062, 'led-amber')
    k.box(0.09, 0.002, 0.002, -0.075, y + 0.085, f - 0.0062, 'led-amber')
    for a in range(3):
        for b in range(4):
            k.rod((0.0 + 0.026 * b, y + 0.03 + 0.028 * a, f - 0.01), (0.0 + 0.026 * b, y + 0.03 + 0.028 * a, f + 0.0), 0.007, 'dark', 10)
    for b in range(4):
        k.rod((-0.17 + 0.06 * b, y + 0.012, f - 0.01), (-0.17 + 0.06 * b, y + 0.012, f + 0.006), 0.004, 'gold', 8)


# (name, sRGB, roughness, metalness). Bare panels are milled or etched to scatter sunlight,
# so they read as pale matt metal and never as a mirror.
MATERIALS = [
    ('paint', 0xe9e9e6, 0.55, 0.02),
    ('paint2', 0xd3d5d4, 0.62, 0.03),
    ('clad', 0xe4e5e2, 0.5, 0.03),
    ('panel', 0xc9ced2, 0.42, 0.3),
    ('panel2', 0xbfc5ca, 0.42, 0.3),
    ('seam', 0x7d8387, 0.8, 0.02),
    ('shadow', 0x16181a, 0.95, 0.0),
    ('dark', 0x3a3f44, 0.7, 0.1),
    ('galv', 0xa3a9ac, 0.55, 0.15),
    ('cable', 0x23252a, 0.8, 0.0),
    ('concrete', 0xb5b0a5, 0.92, 0.0),
    ('render', 0x77756c, 0.9, 0.0),
    ('yellow', 0xd2a520, 0.6, 0.02),
    ('green', 0x4f6d58, 0.65, 0.02),
    ('white-panel', 0xdfe2e3, 0.45, 0.05),
    ('white-panel2', 0xd6dadc, 0.45, 0.05),
    ('cream', 0xd9d3c0, 0.8, 0.0),
    ('mount', 0x9fa9b0, 0.6, 0.1),
    ('membrane', 0xf1f1ec, 0.85, 0.0),
    ('oxide', 0x9c3428, 0.65, 0.02),
    ('blue-paint', 0x2f5f94, 0.6, 0.02),
    ('blue-dark', 0x26415f, 0.6, 0.03),
    ('wood', 0x7a5638, 0.9, 0.0),
    ('brown', 0x5d4636, 0.7, 0.02),
    ('rack-black', 0x1b1c1f, 0.55, 0.08),
    ('module', 0x2d3136, 0.5, 0.12),
    ('alu-panel', 0xb9bdc1, 0.38, 0.3),
    ('cable-blue', 0x2456a8, 0.5, 0.0),
    ('led-green', 0x37e06a, 0.5, 0.0, 2.2),
    ('led-amber', 0xffb03a, 0.5, 0.0, 2.2),
    ('pane', 0x1c2a33, 0.15, 0.2),
    ('glass-blue', 0x355a72, 0.18, 0.2),
]

STAGES = [alma12a, alma12b, alma12c, alma7, alma_aos, apex, iram30, jcmt,
          sma, sma_hangar, lmt, smt, spt, maser_rack]

# The app switches the screen off to show the telescope behind it.
RENAME = {'m_door_jcmt_dome_membrane': 'membrane_jcmt'}


def build_all(M, only=None):
    make_materials(MATERIALS)
    for fn in STAGES:
        if not only or fn.__name__ in only:
            fn(M)


if __name__ == '__main__':
    build_site('radio_sites', build_all, 'assets/sites/radio_sites.glb', RENAME)

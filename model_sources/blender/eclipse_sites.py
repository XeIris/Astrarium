"""The two camps of the eclipse of 29 May 1919: Sobral in Brazil and Roça Sundy on Príncipe.

Frames: metres, Godot axes x WEST, y UP, z NORTH, y = 0 on the ground. The cameras lie along
local +z, from the mirror at z = 0 to the plate; facilities.gd turns them to where a coelostat
can send the Sun. `door_<stage>_mirror` turns with the Sun, its reflecting face local +z.

Stage (top)
  ecl_astrograph   2.9   16-inch coelostat, the 13-inch astrographic lens in its steel tube, a canvas hut
  ecl_four         2.5   8-inch coelostat, the 4-inch lens in its square wooden tube, a canvas cover
  ecl_table        1.1   chronometer, metronome, plate boxes
  ecl_grandstand   6.4   the Jockey Club's covered stand at Sobral
  ecl_roca         9.0   the plantation house

From Dyson, Eddington & Davidson 1920: the mirrors' sizes, both focal lengths (3.43 m and 19 feet),
the 8-inch stop, the steel tube and the square wooden one, 16 cm and 10 x 8 inch plates, the canvas,
the metronome, and that the racecourse had a covered stand they used for unpacking.
Estimates: every other size, the coelostats' castings, the huts, both buildings and all colours.
"""
import math
import os
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from site_lib import Kit, TAU, build_site, make_materials, pivot, polar, stage, yaw

MIRROR = 1.15           # height of the mirrors and of the tubes' axes


def materials():
    return make_materials((
        ('canvas', 0xd8cfb8, 0.95, 0.0), ('canvas-shade', 0xb8ae96, 0.97, 0.0), ('timber', 0x8a6a45, 0.85, 0.0),
        ('timber-pale', 0xb08e60, 0.85, 0.0), ('tube-steel', 0x59605f, 0.55, 0.12), ('casting', 0x23302a, 0.5, 0.12),
        ('brass', 0xb8923e, 0.34, 0.34), ('silvered', 0xd3dae0, 0.06, 0.6), ('brick', 0x96543c, 0.92, 0.0),
        ('mortar', 0xb9ab95, 0.95, 0.0), ('inside', 0x100f0e, 0.95, 0.0), ('lens', 0x6f8f9c, 0.05, 0.2),
        ('rope', 0xa8946c, 0.95, 0.0), ('iron', 0x3a3d3e, 0.6, 0.2), ('whitewash', 0xe5dfd0, 0.9, 0.0),
        ('ochre', 0xc9a25e, 0.9, 0.0), ('tile', 0xa65a3c, 0.9, 0.0), ('tile-dark', 0x874630, 0.92, 0.0),
        ('shutter', 0x3f6b57, 0.75, 0.0), ('dark-window', 0x181d20, 0.35, 0.05), ('stone', 0x8d857a, 0.95, 0.0),
        ('paper', 0xe9e4d4, 0.9, 0.0),
    ))


def coelostat(k, st, name, r, M):
    """A silvered mirror in a cell on a cast frame, on a brick pier; its clock turns it once in 48 hours."""
    w = 0.42 + r * 1.6
    k.box(w + 0.16, 0.10, w + 0.16, 0, 0, 0, 'mortar')
    rows = 7
    top = MIRROR - r - 0.24
    for i in range(rows):
        h = (top - 0.1) / rows
        s = w - 0.012 * (i % 2)
        k.box(s, h - 0.008, s, 0, 0.1 + i * h, 0, 'brick')
        k.box(w - 0.02, 0.008, w - 0.02, 0, 0.1 + (i + 1) * h - 0.008, 0, 'mortar')
    k.box(w * 0.92, 0.045, w * 0.92, 0, top, 0, 'casting')
    # Uprights to the polar axis, which lies nearly level this close to the equator: north and south.
    for s in (-1, 1):
        z = s * (r + 0.075)
        k.prism([(-0.10, top + 0.045), (0.10, top + 0.045), (0.035, MIRROR + 0.03), (-0.035, MIRROR + 0.03)], z - 0.018, z + 0.018, 'casting', axis='z')
        k.cyl(0.032, (0, MIRROR, z - 0.03), (0, MIRROR, z + 0.03), 'brass', 16)
    # The driving sector, the clock's box and its falling weight.
    k.rev([(0.0, -0.008), (r * 0.62, -0.008), (r * 0.62, 0.008), (0.0, 0.008)], 'brass', 0, MIRROR, r + 0.13, seg=40, axis=(0, 0, 1))
    k.box(0.17, 0.2, 0.13, 0.0, top + 0.045, r + 0.15, 'timber')
    k.rod((0.05, top + 0.1, r + 0.23), (0.05, 0.24, r + 0.34), 0.004, 'rope')
    k.cyl(0.055, (0.05, 0.08, r + 0.34), (0.05, 0.26, r + 0.34), 'iron', 16)
    m = pivot(f'door_{name}_mirror', 0, MIRROR, 0, st)
    q = Kit(m, M)
    q.rev([(0.0, -0.055), (r + 0.022, -0.055), (r + 0.022, 0.006), (r + 0.002, 0.006), (r + 0.002, 0.0)], 'casting', seg=48, axis=(0, 0, 1))
    q.rev([(r + 0.002, 0.0), (0.0, 0.0)], 'silvered', seg=48, axis=(0, 0, 1))
    q.cyl(0.016, (0, -r - 0.06, -0.03), (0, r + 0.06, -0.03), 'casting', 12)


def trestle(k, z, half, top):
    for s in (-1, 1):
        k.beam((s * (half + 0.16), 0, z - 0.2), (s * half, top, z), 0.06, 'timber')
        k.beam((s * (half + 0.16), 0, z + 0.2), (s * half, top, z), 0.06, 'timber')
        k.beam((s * (half + 0.10), 0.35, z - 0.13), (s * (half + 0.10), 0.35, z + 0.13), 0.04, 'timber')
    k.box(2 * half + 0.24, 0.07, 0.12, 0, top - 0.07, z, 'timber')
    k.beam((-half - 0.1, 0.4, z), (half + 0.1, 0.4, z), 0.04, 'timber')


def hut(k, z0, z1, half, eave, ridge, hole):
    """Canvas over a timber frame, ridge along z. `hole` is the half-width of the way in for the tube at z0."""
    for z in (z0, (z0 + z1) / 2, z1):
        for s in (-1, 1):
            k.beam((s * half, 0, z), (s * half, eave, z), 0.07, 'timber')
            k.beam((s * half, eave, z), (0, ridge, z), 0.06, 'timber')
    for s in (-1, 1):
        k.beam((s * half, eave, z0), (s * half, eave, z1), 0.06, 'timber')
        # Sides, sagging a little between the posts.
        n = 8
        for i in range(n):
            a, b = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
            sag = lambda z: 0.035 * abs(math.sin(TAU * (z - z0) / (z1 - z0)))
            x0, x1 = s * (half + 0.045 - sag(a)), s * (half + 0.045 - sag(b))
            k.plate([(x0, 0.03, a), (x1, 0.03, b), (x1, eave + 0.03, b), (x0, eave + 0.03, a)], 0.012, 'canvas')
            y = lambda z, u: eave + (ridge - eave) * u + 0.09 - 0.045 * abs(math.sin(TAU * (z - z0) / (z1 - z0))) * math.sin(math.pi * u)
            for j in range(3):
                u, v = j / 3, (j + 1) / 3
                e = half + 0.12
                k.plate([(s * e * (1 - u), y(a, u), a), (s * e * (1 - u), y(b, u), b), (s * e * (1 - v), y(b, v), b), (s * e * (1 - v), y(a, v), a)], 0.012, 'canvas')
        # Guy ropes and pegs.
        for z in (z0 + 0.1, z1 - 0.1):
            k.rod((s * half, eave, z), (s * (half + 1.25), 0.05, z), 0.006, 'rope')
            k.rod((s * (half + 1.3), -0.05, z), (s * (half + 1.2), 0.14, z), 0.014, 'timber')
    k.beam((0, ridge, z0 - 0.1), (0, ridge, z1 + 0.1), 0.06, 'timber')
    # Ends: a slot for the tube in front, a flap tied back behind.
    lo, hi = MIRROR - hole, MIRROR + hole
    f = z0 - 0.03
    for s in (-1, 1):
        k.plate([(s * hole, 0.03, f), (s * (half + 0.04), 0.03, f), (s * (half + 0.04), eave, f), (s * hole, hi, f)], 0.012, 'canvas-shade')
    k.plate([(-hole, 0.03, f), (hole, 0.03, f), (hole, lo, f), (-hole, lo, f)], 0.012, 'canvas-shade')
    k.plate([(-half - 0.04, eave, f), (-hole, hi, f), (hole, hi, f), (half + 0.04, eave, f), (0, ridge, f)], 0.012, 'canvas-shade')
    g = z1 + 0.03
    k.plate([(half * 0.25, 0.03, g), (half + 0.04, 0.03, g), (half + 0.04, eave, g), (half * 0.25, eave, g)], 0.012, 'canvas-shade')
    k.plate([(-half - 0.04, eave, g), (half + 0.04, eave, g), (0, ridge, g)], 0.012, 'canvas-shade')
    k.plate([(-half - 0.04, 0.03, g), (-half * 0.75, 0.03, g + 0.12), (-half * 0.6, eave, g + 0.05), (-half - 0.04, eave, g)], 0.02, 'canvas')


def astrograph(M):
    st = stage('ecl_astrograph')
    k = Kit(st, M)
    coelostat(k, st, 'ecl_astrograph', 0.203, M)
    z0, f = 1.35, 3.43
    # Steel tube in three lengths, flanged; the 13-inch lens behind its 8-inch stop.
    r = 0.205
    k.rev([(r, 0.0), (r, f)], 'tube-steel', 0, MIRROR, z0, seg=40, axis=(0, 0, 1))
    k.rev([(r, f), (0.0, f)], 'tube-steel', 0, MIRROR, z0, seg=40, axis=(0, 0, 1))
    for z in (0.0, f / 3, 2 * f / 3, f):
        k.rev([(r, z - 0.014), (r + 0.026, z - 0.014), (r + 0.026, z + 0.014), (r, z + 0.014)], 'tube-steel', 0, MIRROR, z0, seg=40, axis=(0, 0, 1))
    k.rev([(r + 0.004, 0.10), (r + 0.004, -0.13), (r - 0.012, -0.13), (r - 0.012, -0.06), (0.1016, -0.06), (0.1016, 0.0)], 'brass', 0, MIRROR, z0, seg=40, axis=(0, 0, 1))
    k.rev([(0.1016, 0.0), (0.05, -0.012), (0.0, -0.016)], 'lens', 0, MIRROR, z0, seg=32, axis=(0, 0, 1))
    for z in (z0 + 0.75, z0 + 2.75):
        trestle(k, z, 0.24, MIRROR - r)
    zp = z0 + f
    k.box(0.36, 0.36, 0.10, 0, MIRROR - 0.18, zp + 0.05, 'timber-pale')
    k.box(0.20, 0.20, 0.035, 0, MIRROR - 0.10, zp + 0.118, 'timber')
    k.rod((0.13, MIRROR - 0.05, zp - 0.12), (0.13, MIRROR - 0.05, zp + 0.17), 0.008, 'brass')
    hut(k, zp - 1.15, zp + 1.85, 1.25, 1.95, 2.8, 0.27)
    # Boxes of plates beside the camera.
    for i, (x, y) in enumerate(((0.85, 0.0), (0.85, 0.27), (0.42, 0.0))):
        k.box(0.40, 0.25, 0.32, x, y, zp + 1.25, 'timber-pale' if i % 2 else 'timber')


def four(M):
    st = stage('ecl_four')
    k = Kit(st, M)
    coelostat(k, st, 'ecl_four', 0.1016, M)
    z0, f = 1.05, 5.79
    h = 0.15
    # Boards screwed to battens: a square tube 19 feet long.
    for s in (-1, 1):
        k.box(0.022, 2 * h, f, s * (h - 0.011), MIRROR - h, z0 + f / 2, 'timber-pale')
        k.box(2 * h, 0.022, f, 0, MIRROR + s * (h - 0.011) - 0.011, z0 + f / 2, 'timber-pale')
    for i in range(8):
        z = z0 + 0.03 + (f - 0.06) * i / 7
        for s in (-1, 1):
            k.box(0.03, 2 * h + 0.06, 0.06, s * (h + 0.015), MIRROR - h - 0.03, z, 'timber')
            k.box(2 * h, 0.03, 0.06, 0, MIRROR + s * (h + 0.015) - 0.015, z, 'timber')
    k.box(2 * h - 0.04, 2 * h - 0.04, 0.02, 0, MIRROR - h + 0.02, z0 + 0.03, 'inside')
    k.rev([(0.068, 0.06), (0.068, -0.12), (0.0508, -0.12), (0.0508, -0.02)], 'brass', 0, MIRROR, z0, seg=32, axis=(0, 0, 1))
    k.rev([(0.0508, -0.02), (0.0, -0.028)], 'lens', 0, MIRROR, z0, seg=24, axis=(0, 0, 1))
    for z in (z0 + 0.6, z0 + 2.7, z0 + 4.5):
        trestle(k, z, 0.17, MIRROR - h - 0.03)
    zp = z0 + f
    k.box(0.33, 0.40, 0.08, 0, MIRROR - 0.20, zp + 0.04, 'timber')
    k.box(0.24, 0.29, 0.03, 0, MIRROR - 0.145, zp + 0.095, 'inside')
    hut(k, zp - 0.75, zp + 1.55, 1.0, 1.75, 2.45, 0.22)


def table(M):
    st = stage('ecl_table')
    k = Kit(st, M)
    k.box(1.2, 0.035, 0.65, 0, 0.74, 0, 'timber-pale')
    for x in (-0.54, 0.54):
        for z in (-0.27, 0.27):
            k.beam((x, 0, z), (x * 0.96, 0.74, z * 0.96), 0.05, 'timber')
    k.box(1.08, 0.08, 0.02, 0, 0.66, 0.27, 'timber')
    # A metronome, whose beats were called aloud, and the chronometer in its box.
    k.frustum(0.085, 0.775, 0.035, 0.995, 'timber', n=4, x=0.36, z=0.05)
    k.rod((0.36, 0.80, -0.02), (0.385, 0.985, -0.01), 0.004, 'brass')
    k.box(0.19, 0.11, 0.19, -0.05, 0.775, 0.03, 'timber')
    k.rev([(0.075, 0.0), (0.075, 0.012), (0.0, 0.012)], 'brass', -0.05, 0.885, 0.03, seg=28)
    k.rev([(0.062, 0.013), (0.0, 0.013)], 'paper', -0.05, 0.885, 0.03, seg=28)
    k.box(0.30, 0.02, 0.21, -0.38, 0.775, 0.0, 'paper', 0.25)
    k.box(0.42, 0.45, 0.42, 0.15, 0, 0.72, 'timber')
    k.box(0.55, 0.38, 0.40, -0.75, 0, 0.62, 'timber-pale', 0.4)


def roof_gable(k, w, d, y, rise, over, mat, dark, z=0.0):
    """Tiles on a gable with its ridge along x."""
    rows = 9
    for s in (-1, 1):
        run = d / 2 + over
        for i in range(rows):
            u, v = i / rows, (i + 1) / rows
            a = (y - rise * over / (d / 2) + (rise * run / (d / 2)) * u, s * run * (1 - u))
            b = (y - rise * over / (d / 2) + (rise * run / (d / 2)) * v + 0.02, s * run * (1 - v))
            x = w / 2 + over
            k.plate([(-x, a[0] + 0.05, z + a[1]), (x, a[0] + 0.05, z + a[1]), (x, b[0], z + b[1]), (-x, b[0], z + b[1])], 0.05, mat if i % 2 else dark)


def grandstand(M):
    st = stage('ecl_grandstand')
    k = Kit(st, M)
    w, d = 18.0, 5.4
    steps = 6
    for i in range(steps):
        k.box(w, 0.42 * (i + 1), d / steps, 0, 0, -d / 2 + d * (i + 0.5) / steps, 'whitewash' if i == 0 else 'timber-pale')
        k.box(w - 0.1, 0.05, 0.34, 0, 0.42 * (i + 1) + 0.36, -d / 2 + d * (i + 0.62) / steps, 'timber')
        for j in range(10):
            k.box(0.05, 0.36, 0.28, -w / 2 + 0.6 + (w - 1.2) * j / 9, 0.42 * (i + 1), -d / 2 + d * (i + 0.62) / steps, 'timber')
    for j in range(7):
        x = -w / 2 + 0.15 + (w - 0.3) * j / 6
        k.beam((x, 0, -d / 2 - 0.1), (x, 5.0, -d / 2 - 0.1), 0.16, 'timber')
        k.beam((x, 0, d / 2 + 0.05), (x, 5.0, d / 2 + 0.05), 0.16, 'timber')
        k.beam((x, 5.0, -d / 2 - 0.1), (x, 5.0, d / 2 + 0.05), 0.14, 'timber')
        for s in (-1, 1):
            k.beam((x, 4.2, s * d / 2), (x, 5.0, s * (d / 2 - 0.8)), 0.09, 'timber')
    k.box(w, 4.9, 0.14, 0, 0, d / 2 + 0.16, 'whitewash')
    k.railing([(-w / 2, 0.42, -d / 2 - 0.02), (w / 2, 0.42, -d / 2 - 0.02)], 'timber-pale', 0.95, 0.06, 1.5)
    roof_gable(k, w, d, 5.0, 1.3, 0.7, 'tile', 'tile-dark')


def roca(M):
    st = stage('ecl_roca')
    k = Kit(st, M)
    w, d = 21.0, 9.0
    k.box(w + 0.5, 0.6, d + 0.5, 0, 0, 0, 'stone')
    k.box(w, 6.0, d, 0, 0.6, 0, 'whitewash')
    k.box(w + 0.12, 0.22, d + 0.12, 0, 3.55, 0, 'ochre')
    k.box(w + 0.2, 0.25, d + 0.2, 0, 6.35, 0, 'ochre')
    for y, h in ((0.95, 2.1), (4.05, 1.9)):
        for i in range(8):
            x = -w / 2 + w * (i + 0.5) / 8
            for s, a in ((-1, math.pi), (1, 0.0)):
                k.panes(1.0, h, x, y, s * (d / 2 + 0.01), a, 'dark-window', 'whitewash', 2, 3, 0.05)
                q = k.at(yaw(a, x, y, s * (d / 2 + 0.01)))
                for t in (-1, 1):
                    q.box(0.5, h, 0.05, t * 0.79, 0, 0.05, 'shutter')
    # The veranda on the side of the yard.
    v = -d / 2 - 2.6
    k.box(w, 0.18, 2.6, 0, 3.5, -d / 2 - 1.3, 'timber-pale')
    for i in range(9):
        x = -w / 2 + 0.15 + (w - 0.3) * i / 8
        k.beam((x, 0, v + 0.1), (x, 6.2, v + 0.1), 0.18, 'timber')
    k.railing([(-w / 2, 3.68, v + 0.1), (w / 2, 3.68, v + 0.1)], 'timber', 0.95, 0.06, 1.3)
    k.plate([(-w / 2 - 0.3, 6.15, v - 0.3), (w / 2 + 0.3, 6.15, v - 0.3), (w / 2 + 0.3, 6.95, -d / 2), (-w / 2 - 0.3, 6.95, -d / 2)], 0.08, 'tile')
    k.stairs((-w / 2 + 2.2, 0.0, v - 0.7), (-w / 2 + 6.2, 3.6, v - 0.7), 1.1, 'timber', 'timber')
    roof_gable(k, w, d, 6.6, 2.35, 0.6, 'tile', 'tile-dark')
    for s in (-1, 1):
        k.prism([(-d / 2, 6.5), (d / 2, 6.5), (0, 8.85)], s * w / 2 - 0.1, s * w / 2 + 0.1, 'whitewash')
    # The yard's wall, which broke the wind.
    k.box(30.0, 1.9, 0.4, 0, 0, 13.0, 'whitewash')
    k.box(30.2, 0.12, 0.55, 0, 1.9, 13.0, 'tile-dark')


def build(M):
    materials()
    for fn in (astrograph, four, table, grandstand, roca):
        fn(M)


build_site('eclipse_sites', build, 'assets/sites/eclipse_sites.glb')

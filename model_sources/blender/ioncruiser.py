# ION CRUISER (Dawn-class): 237 mN held for months, and 19.7 m of solar array
# carrying a 1.64 m bus, since the power system is the propulsion system. The arrays
# go in `array_*` (held folded until the flight state asks); radiators and dishes
# must not.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from math import pi, cos, sin
from lib import (revolve, cyl, box, torus_z, dish, disc, empty, finish, smooth,
                 strut, solar_array, ball, TAU)
from common import build, stage, vehicle_stages
from craft_materials import palette, assign_craft_uvs

S = vehicle_stages("ioncruiser")

BUS_W, BUS_H = S["bus"]["D"], 1.36          # the bus is 1.64 x 1.36 x 1.64 m
BUS_Z = 0.9                                 # its centre, matching the procedural build


def build_ioncruiser(_M):
    M = palette(
        keys=('gold', 'silver', 'alu', 'dirty', 'steel', 'black', 'nozzle', 'hot', 'solar', 'mesh'),
        density_scale={'gold': 1.15, 'solar': 0.90, 'mesh': 1.10, 'alu': 1.40},
    )
    root = stage('bus')

    # ---- spacecraft bus: crinkled gold Kapton MLI blanket with corner structural longerons.
    bus = box('bus', (BUS_W, BUS_W, BUS_H), (0, 0, BUS_Z), M['gold'], parent=root)
    finish(bus, 0.03, 2, 40)
    # Quilted MLI tension straps and top/bottom deck frame rims.
    for i in (-1, 0, 1):
        for ax in (0, 1):
            sz = (BUS_W * 1.012, 0.032, 0.032) if ax else (0.032, BUS_W * 1.012, 0.032)
            box(f'seam{ax}{i}', sz, (0, 0, BUS_Z + i * BUS_H * 0.30),
                M['dirty'], parent=root)
    for sgn in (-1, 1):
        rim = box(f'deckrim{sgn}', (BUS_W * 1.03, BUS_W * 1.03, 0.055),
                  (0, 0, BUS_Z + sgn * (BUS_H * 0.5 - 0.02)), M['alu'], parent=root)
        finish(rim, 0.012, 2, 40)
    for sx in (-1, 1):
        for sy in (-1, 1):
            lg = box(f'long{sx}{sy}', (0.075, 0.075, BUS_H * 1.02),
                     (sx * BUS_W * 0.5, sy * BUS_W * 0.5, BUS_Z), M['alu'], parent=root)
            finish(lg, 0.012, 2, 40)
            # Four corner RCS attitude pods.
            pod = box(f'rcs_pod{sx}{sy}', (0.11, 0.11, 0.14),
                      (sx * BUS_W * 0.53, sy * BUS_W * 0.53, BUS_Z - BUS_H * 0.38), M['dirty'], parent=root)
            finish(pod, 0.01, 2, 40)
            n = revolve(f'rcs_n{sx}{sy}', [(0, 0), (0.028, 0), (0.014, 0.07)], M['nozzle'], seg=8, parent=root)
            n.location = (sx * BUS_W * 0.58, sy * BUS_W * 0.58, BUS_Z - BUS_H * 0.38)
            n.rotation_euler = (0, sx * pi / 2, 0)

    # Thermal radiator louver panels on the +Y and -Y faces (offset clear of -Y framing camera).
    for sgn in (-1, 1):
        rx = -BUS_W * 0.17 if sgn < 0 else 0.0
        rw = BUS_W * 0.40 if sgn < 0 else BUS_W * 0.56
        rad = box(f'rad_bay{sgn}', (rw, 0.04, BUS_H * 0.42),
                  (rx, sgn * (BUS_W * 0.505), BUS_Z - BUS_H * 0.10), M['silver'], parent=root)
        finish(rad, 0.008, 2, 40)
        for k in range(5):
            box(f'rad_louv{sgn}_{k}', (rw - 0.06, 0.06, 0.025),
                (rx, sgn * (BUS_W * 0.515), BUS_Z - BUS_H * 0.24 + k * 0.11), M['alu'], parent=root)

    # ---- launch adapter cone under the bus with bolted separation flange at z = 0.
    ad = cyl('adapter', BUS_W * 0.30, BUS_W * 0.46, 0.0, BUS_Z - BUS_H / 2,
             M['alu'], seg=36, parent=root)
    finish(ad, 0.02, 2, 45)
    smooth(torus_z('adapter_flange', BUS_W * 0.31, 0.025, 0.025, M['dirty'], seg=36, minor=8, parent=root), 30)

    # ---- solar arrays: 19.7 m tip to tip, 36.4 m^2, photovoltaic silicon cells + structural yoke truss.
    for k, sgn in enumerate((1, -1)):
        arm = empty(f'array_bus_{k}', (sgn * (BUS_W / 2 + 0.10), 0, BUS_Z), root)
        # Solar Array Drive Assembly (SADA) drum + twin triangular truss yoke.
        sada = cyl(f'sada{k}', 0.12, 0.12, -0.08, 0.18, M['dirty'], seg=18, parent=arm)
        sada.rotation_euler = (0, sgn * pi / 2, 0)
        finish(sada, 0.01, 2, 40)
        strut(f'yoke_c{k}', (0, 0, 0), (sgn * 0.55, 0, 0), 0.042, M['alu'], seg=10, parent=arm)
        for sy in (-1, 1):
            strut(f'yoke_d{k}_{sy}', (sgn * 0.06, 0, 0), (sgn * 0.55, sy * 0.85, 0),
                  0.032, M['alu'], seg=8, parent=arm)
        pan = solar_array(f'panel{k}', 8.3, 2.2, M['solar'], M['alu'], parent=arm)
        pan.location = (sgn * (0.55 + 8.3 / 2), 0, 0)
        # Substrate hinge joints & edge frames along each wing.
        for i in range(4):
            box(f'gap{k}_{i}', (0.06, 2.24, 0.075),
                (sgn * (0.55 + 8.3 * (i + 1) / 5), 0, 0), M['alu'], parent=arm)
        for sy in (-1, 1):
            box(f'rail{k}_{sy}', (8.28, 0.045, 0.068),
                (sgn * (0.55 + 8.3 / 2), sy * 1.07, 0), M['alu'], parent=arm)

    # ---- high-gain antenna on +Z: 1.64 m woven mesh dish with backing ribs & tripod feed horn.
    hga_z = BUS_Z + BUS_H / 2
    ped = cyl('hga_ped', 0.16, 0.22, hga_z - 0.02, hga_z + 0.10, M['dirty'], seg=20, parent=root)
    finish(ped, 0.01, 2, 40)
    d = dish('hga', 0.82, M['mesh'], seg=44, parent=root)
    d.location = (0, 0, hga_z)
    finish(d, 0.012, 2, 40)
    for k in range(8):
        a = k / 8 * TAU
        strut(f'hga_rib{k}', (0, 0, hga_z + 0.02),
              (cos(a) * 0.78, sin(a) * 0.78, hga_z + 0.16), 0.016, M['alu'], seg=6, parent=root)
    for k in range(3):
        a = k / 3 * TAU + 0.4
        strut(f'hga_leg{k}', (cos(a) * 0.64, sin(a) * 0.64, hga_z + 0.13),
              (0, 0, hga_z + 0.56), 0.016, M['alu'], seg=6, parent=root)
    fd = revolve('hga_horn', [(0, 0), (0.09, 0.02), (0.11, 0.10), (0.06, 0.14), (0, 0.14)],
                 M['dirty'], seg=18, parent=root)
    fd.location = (0, 0, hga_z + 0.52)
    smooth(fd, 30)
    # Two low-gain backup horns.
    for sgn in (-1, 1):
        lg = revolve(f'lga{sgn}', [(0.05, 0), (0.05, 0.16), (0.12, 0.30)],
                     M['dirty'], seg=16, parent=root)
        lg.location = (sgn * BUS_W * 0.34, BUS_W * 0.52, BUS_Z + BUS_H * 0.30)
        lg.rotation_euler = (-pi / 2, 0, 0)

    # ---- titanium xenon tank with equatorial weld belt on the -Y bay.
    xt = ball('xenon', 0.44, (0, -BUS_W * 0.10, BUS_Z), M['steel'], seg=32, rings=18, parent=root)
    smooth(xt, 30)
    smooth(torus_z('xenon_belt', 0.445, 0.018, BUS_Z, M['alu'], seg=32, minor=8, parent=root), 30)

    # ---- three NEXT gridded ion thrusters on an aft gimbal ring.
    for i in range(S["bus"]["count"]):
        a = i / S["bus"]["count"] * TAU
        piv = empty(f'gimbal_bus_{i}', (cos(a) * 0.42, sin(a) * 0.42, 0.10), root)
        ch = cyl(f'ion{i}_ch', 0.18, 0.16, -0.32, 0.0, M['nozzle'], seg=28, parent=piv)
        finish(ch, 0.008, 2, 45)
        gr = disc(f'ion{i}_grid', 0.17, -0.33, M['black'], seg=28, parent=piv)
        smooth(gr, 20)
        rg = torus_z(f'ion{i}_ring', 0.185, 0.022, -0.30, M['alu'], seg=28, minor=8, parent=piv)
        smooth(rg, 30)
        rg2 = torus_z(f'ion{i}_ring2', 0.175, 0.016, -0.14, M['hot'], seg=28, minor=8, parent=piv)
        smooth(rg2, 30)
        nc = cyl(f'ion{i}_neut', 0.03, 0.03, -0.30, -0.10, M['dirty'], seg=10, parent=piv)
        nc.location = (0.22, 0, 0)

    # ---- baffled star trackers and framing camera science deck.
    for sgn in (-1, 1):
        st = box(f'startracker{sgn}', (0.18, 0.18, 0.24),
                 (sgn * BUS_W * 0.30, -BUS_W * 0.52, BUS_Z + BUS_H * 0.36),
                 M['black'], parent=root)
        finish(st, 0.01, 2, 40)
        sh = cyl(f'st_baffle{sgn}', 0.06, 0.11, 0.0, 0.16, M['hot'], seg=16, parent=root)
        sh.location = (sgn * BUS_W * 0.30, -BUS_W * 0.61, BUS_Z + BUS_H * 0.36)
        sh.rotation_euler = (pi / 2, 0, 0)
        lens = disc(f'st_lens{sgn}', 0.055, 0.02, M['glass'], seg=16, parent=root)
        lens.location = (sgn * BUS_W * 0.30, -BUS_W * 0.62, BUS_Z + BUS_H * 0.36)
        lens.rotation_euler = (pi / 2, 0, 0)
    cam = cyl('camera', 0.13, 0.13, 0, 0.34, M['black'], seg=24, parent=root)
    cam.location = (BUS_W * 0.30, -BUS_W * 0.62, BUS_Z)
    cam.rotation_euler = (pi / 2, 0, 0)
    cam_hood = cyl('cam_hood', 0.13, 0.17, 0.32, 0.46, M['alu'], seg=24, parent=root)
    cam_hood.location = (BUS_W * 0.30, -BUS_W * 0.62, BUS_Z)
    cam_hood.rotation_euler = (pi / 2, 0, 0)
    cam_lens = disc('cam_lens', 0.11, 0.33, M['glass'], seg=24, parent=root)
    cam_lens.location = (BUS_W * 0.30, -BUS_W * 0.62, BUS_Z)
    cam_lens.rotation_euler = (pi / 2, 0, 0)

    assign_craft_uvs(cyl_prefixes=('adapter', 'ion', 'camera', 'xenon'), bake_modifiers=True)


build('ioncruiser', build_ioncruiser)

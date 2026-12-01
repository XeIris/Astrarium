# FALCON 9 BLOCK 5, the Blender build: booster, second stage, fairing, payload. The
# booster separates at ~65 km with a third of its Δv left, and its recovery hardware
# is what distinguishes it: grid fins, four stowed legs as dark strakes, a carbon
# composite interstage, the octaweb.
#
# Dimensions from vehicles.gd: booster 41.2 m × 3.66 m, second stage 13.8 m, fairing
# 13.1 m × 5.2 m, payload mounted at 61 m inside the shroud.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from math import pi, cos, sin
from lib import (revolve, cyl, lathe, tank, box, torus_z, dish, disc, empty,
                 finish, smooth, strut, bell, ball, ogive, grid_fin,
                 landing_leg, solar_array, stripe, rcs_ring, TAU)
from common import build, stage, hinge, ring_radius, vehicle_stages
from craft_materials import palette, assign_craft_uvs, bell_contour

S = vehicle_stages("falcon9")

S1_L, S1_D = S["f9s1"]["L"], S["f9s1"]["D"]
S1_IS = S["f9s1"]["look"]["interstage"]
S2_L, S2_D = S["f9s2"]["L"], S["f9s2"]["D"]
FR_L, FR_D = S["f9fair"]["L"], S["f9fair"]["D"]
PL_L, PL_D = S["f9pl"]["L"], S["f9pl"]["D"]


# STAGE 1
def build_s1(M, root):
    g = stage('f9s1', root)
    r = S1_D / 2

    # Flight-proven booster skin with RP-1 re-entry soot streaking over riveted white panels.
    body = tank('s1_body', S1_L, S1_D, M['white_soot'], dome_top=0.0, dome_bot=0.02,
                seg=64, parent=g)
    finish(body, 0.02, 2, 40)

    # Heavy soot band at the base of the flight-proven booster, plus upper LOX tank trim.
    stripe('soot', S1_D, 0.0, S1_L * 0.14, M['soot'], seg=64, parent=g)
    stripe('s1_upper_clean', S1_D, S1_L * 0.72, S1_L * 0.28, M['white'], seg=64, parent=g, grow=1.002)
    # LOX/RP-1 common bulkhead weld ring and tank circumferential splices.
    for k, fz in enumerate((0.32, 0.63, 0.88)):
        j = torus_z(f'domejoint{k}', r * 1.007, S1_D * 0.006, S1_L * fz, M['dirty'],
                    seg=64, minor=8, parent=g)
        smooth(j, 30)
    # Full-length avionics/helium raceway with clamp brackets.
    ray = box('raceway', (S1_D * 0.10, S1_D * 0.07, S1_L * 0.92),
              (0, -r * 1.02, S1_L * 0.50), M['dirty'], parent=g)
    finish(ray, 0.015, 2, 40)
    for k in range(7):
        br = box(f'rayclamp{k}', (S1_D * 0.14, S1_D * 0.09, 0.14),
                 (0, -r * 1.02, S1_L * (0.14 + k * 0.12)), M['alu'], parent=g)
        finish(br, 0.01, 2, 40)

    # ---- octaweb: black composite/machined base structure with thermal ribs.
    ow = revolve('octaweb', [(0, 0), (r * 0.97, 0), (r * 1.01, S1_D * 0.26),
                             (0, S1_D * 0.26)], M['carbon'], seg=8, parent=g)
    ow.rotation_euler = (0, 0, pi / 8)
    finish(ow, 0.02, 2, 40)

    # ---- nine Merlin 1Ds, eight around one (the centre one lands the stage).
    spread = max(S1_D * 0.30, ring_radius(S["f9s1"]["count"] - 1, S["f9s1"]["engine"]["exitD"], centre=True))
    exd = S['f9s1']['engine']['exitD']
    def place(i, x, y):
        piv = empty(f'gimbal_f9s1_{i}', (x, y, -0.02), g)
        b = bell(f'merlin{i}', exd, M['nozzle'], ratio=16, seg=26, parent=piv)
        finish(b, 0.006, 2, 50)
        # Stiffening hoop on lib.bell()'s rotated (-Z) contour, strictly inside exit_d.
        r_h, z_h = bell_contour(exd, 16, 0.48)
        smooth(torus_z(f'merlin{i}_hp', r_h, 0.016, z_h,
                       M['hot'], seg=24, minor=6, parent=piv), 30)
        return piv
    place(0, 0, 0)
    for i in range(S["f9s1"]["count"] - 1):
        a = i / (S["f9s1"]["count"] - 1) * TAU + 0.39
        place(i + 1, cos(a) * spread, sin(a) * spread)
    cyl('thruststruct', r * 0.80, r * 0.92, S1_D * 0.13, S1_D * 0.21,
        M['soot'], seg=40, parent=g)

    # ---- four woven carbon-fiber leg bay fairings.
    for i in range(4):
        a = i / 4 * TAU + 0.78
        holder = empty(f'legbay{i}', (0, 0, 0), g)
        holder.rotation_euler = (0, 0, a)
        bay_l = S1_D * 1.15
        fair = cyl(f'legfair{i}', S1_D * 0.075, S1_D * 0.075,
                   S1_D * 0.14, S1_D * 0.14 + bay_l, M['carbon'], seg=14,
                   parent=holder, t0=-pi / 2, t1=pi / 2)
        fair.location = (r * 0.985, 0, 0)
        tip = revolve(f'legtip{i}', [(S1_D * 0.075, 0), (S1_D * 0.050, S1_D * 0.14),
                                     (0, S1_D * 0.20)], M['carbon'], seg=14, parent=holder)
        tip.location = (r * 0.985, 0, S1_D * 0.14 + bay_l)
        finish(tip, 0.012, 2, 45)

    # ---- four carbon-fiber landing legs with titanium/alu piston hardware.
    leg_cant = -1.047 - 1.15
    for i in range(4):
        a = i / 4 * TAU + 0.78
        h, _ = hinge(f'leg_f9s1_{i}',
                     (cos(a) * r * 0.92, sin(a) * r * 0.92, S1_L * 0.055), a, g)
        leg = landing_leg(f'f9leg{i}', S1_D * 0.82, S1_D * 0.10, M['carbon'], M['alu'],
                          parent=h)
        leg.rotation_euler = (0, leg_cant, 0)

    # ---- black carbon-fiber composite interstage & separation hardware.
    isg = cyl('interstage', r, r, S1_L, S1_L + S1_IS, M['carbon'], seg=64, parent=g)
    finish(isg, 0.02, 2, 40)
    for k, z in enumerate((S1_L + 0.04, S1_L + S1_IS)):
        band = torus_z(f'sepband{k}', r * 1.006, S1_D * 0.007, z, M['dirty'],
                       seg=64, minor=8, parent=g)
        smooth(band, 30)
    for i in range(4):
        a = i * pi / 2 + 0.4
        box(f'pusher{i}', (0.20, 0.22, 0.48),
            (cos(a) * r * 0.92, sin(a) * r * 0.92, S1_L + S1_IS - 0.28),
            M['alu'], rot=(0, 0, a), parent=g)

    # ---- four cast titanium waffle grid fins.
    fin_z = S1_L + S1_IS * 0.72
    for i in range(4):
        a = i / 4 * TAU + 0.4
        h, _ = hinge(f'fin_f9s1_{i}', (cos(a) * r, sin(a) * r, fin_z), a, g)
        arm = empty(f'gfarm{i}', (0, 0, 0), h)
        arm.rotation_euler = (0, -1.35, 0)
        gf = grid_fin(f'gf{i}', S1_D * 0.42, M['hot'], parent=arm)
        gf.location = (S1_D * 0.22, 0, 0)
        strut(f'finhinge{i}', (0, 0, 0), (S1_D * 0.16, 0, 0), 0.11, M['hot'],
              seg=10, parent=arm)
        # Actuator turret housing on the interstage wall.
        tur = cyl(f'fintur{i}', 0.22, 0.18, -0.15, 0.16, M['dirty'], seg=14, parent=g)
        tur.location = (cos(a) * (r - 0.02), sin(a) * (r - 0.02), fin_z)
        tur.rotation_euler = (0, pi / 2, a)
        finish(tur, 0.015, 2, 40)

    rcs_ring('rcs_s1', S1_D, S1_L + S1_IS * 0.30, M['dirty'], M['nozzle'], 4, parent=g)
    return g


# STAGE 2
def build_s2(M, root):
    g = stage('f9s2', root)
    r = S2_D / 2
    body = tank('s2_body', S2_L, S2_D, M['white'], dome_top=0.0, dome_bot=0.02,
                seg=64, parent=g)
    finish(body, 0.02, 2, 40)
    j = torus_z('s2_joint', r * 1.008, S2_D * 0.008, S2_L * 0.52, M['dirty'],
                seg=64, minor=8, parent=g)
    smooth(j, 30)
    ray = box('s2_raceway', (S2_D * 0.09, S2_D * 0.06, S2_L * 0.86),
              (0, -r * 1.02, S2_L * 0.48), M['dirty'], parent=g)
    finish(ray, 0.012, 2, 40)

    # ---- MVac: radiatively cooled niobium skirt extension with stiffening rings.
    piv = empty('gimbal_f9s2_0', (0, 0, -0.02), g)
    b = bell('mvac', S['f9s2']['engine']['exitD'], M['nozzle'], ratio=165, seg=36, parent=piv)
    finish(b, 0.010, 2, 50)
    ext = cyl('mvac_ext', 1.30, 1.65, -4.0, -2.2, M['hot'], seg=36, parent=piv)
    smooth(ext, 30)
    for k, (rr, zz) in enumerate(((1.34, -3.85), (1.49, -3.05), (1.63, -2.30))):
        smooth(torus_z(f'mvac_ring{k}', rr, 0.025, zz, M['hot'], seg=36, minor=8, parent=piv), 30)
    sk = cyl('s2_skirt', r, r * 0.62, 0.0, S2_L * 0.06, M['dirty'], seg=48, parent=g)
    finish(sk, 0.015, 2, 45)
    rcs_ring('rcs_s2', S2_D, S2_L * 0.90, M['dirty'], M['nozzle'], 4, parent=g)
    return g


# FAIRING
def build_fairing(M, root):
    g = stage('f9fair', root)
    r = FR_D / 2
    prof = []
    for i in range(21):
        u = i / 20
        if u < 0.55:
            rr = r
        else:
            t = (u - 0.55) / 0.45
            rr = r * (max(1 - t * t, 0.0) ** 0.5)
        prof.append((max(rr, 0.02), u * FR_L))
    for k, sgn in enumerate((1, -1)):
        h = empty(f'half_f9fair_{k}', (0, 0, 0), g)
        t0 = (-pi / 2) if sgn > 0 else (pi / 2)
        sh = lathe(f'fairhalf{k}', prof, M['white'], seg=36, t0=t0, t1=t0 + pi, parent=h)
        smooth(sh, 25)
        for s2 in (0, 1):
            ang = t0 + s2 * pi
            box(f'fairlong{k}{s2}', (0.10, 0.16, FR_L * 0.54),
                (cos(ang) * r * 0.99, sin(ang) * r * 0.99, FR_L * 0.27),
                M['dirty'], rot=(0, 0, ang), parent=h)
            # Fairing separation latch housings along the split rail.
            for lj in range(4):
                box(f'fairlatch{k}{s2}_{lj}', (0.16, 0.18, 0.28),
                    (cos(ang) * r * 1.005, sin(ang) * r * 1.005, FR_L * (0.08 + lj * 0.14)),
                    M['alu'], rot=(0, 0, ang), parent=h)
        for b_ in range(3):
            zz = FR_L * (0.12 + b_ * 0.16)
            lathe(f'fairband{k}{b_}', [(r * 1.004, zz), (r * 1.004, zz + FR_L * 0.02)],
                  M['dirty'], seg=32, t0=t0, t1=t0 + pi, parent=h)
    return g


# PAYLOAD — rides inside the fairing at 61 m.
def build_payload(M, root):
    g = stage('f9pl', root)
    bus = box('satbus', (2.4, 2.4, 3.0), (0, 0, 1.5), M['gold'], parent=g)
    finish(bus, 0.03, 2, 40)
    for i in (0, 1, 2):
        box(f'satseam{i}', (2.44, 2.44, 0.045), (0, 0, 0.6 + i * 0.9),
            M['dirty'], parent=g)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f'satlong{sx}{sy}', (0.08, 0.08, 3.04), (sx * 1.20, sy * 1.20, 1.5), M['alu'], parent=g)
    ad = cyl('padapter', 0.94, 0.66, 0.0, 0.55, M['alu'], seg=32, parent=g)
    finish(ad, 0.015, 2, 45)

    for k, sgn in enumerate((1, -1)):
        arm = empty(f'array_f9pl_{k}', (sgn * 1.2, 0, 1.6), g)
        strut(f'satyoke{k}', (0, 0, 0), (sgn * 0.4, 0, 0), 0.05, M['alu'],
              seg=10, parent=arm)
        pan = solar_array(f'satpanel{k}', 7.5, 2.0, M['solar'], M['alu'], parent=arm)
        pan.location = (sgn * 4.0, 0, 0)

    d = dish('satdish', 1.1, M['mesh'], seg=32, parent=g)
    d.location = (0, 0, 3.1)
    finish(d, 0.012, 2, 40)
    for i in range(3):
        a = i / 3 * TAU
        strut(f'satfeed{i}', (cos(a) * 0.62, sin(a) * 0.62, 3.16), (0, 0, 3.74), 0.018, M['alu'], seg=6, parent=g)
    ball('sathorn', 0.08, (0, 0, 3.76), M['dirty'], seg=12, rings=8, parent=g)
    return g


def build_falcon9(_M):
    M = palette(
        keys=('white', 'white_soot', 'carbon', 'dirty', 'alu', 'hot', 'nozzle',
              'soot', 'gold', 'solar', 'mesh'),
        density_scale={'white': 1.15, 'white_soot': 1.05, 'carbon': 1.20, 'solar': 0.85},
    )
    root = empty('Falcon9', (0, 0, 0))
    build_s1(M, root)
    build_s2(M, root)
    build_fairing(M, root)
    build_payload(M, root)
    assign_craft_uvs(
        cyl_prefixes=('s1_body', 'soot', 's1_upper_clean', 'interstage',
                      's2_body', 's2_skirt', 'padapter'),
        cyl_axes={'fairhalf': (0.0, 0.0)},
        bake_modifiers=True,
    )


build('falcon9', build_falcon9)

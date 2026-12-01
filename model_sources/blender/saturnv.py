# SATURN V / APOLLO, the Blender build: S-IC, S-II, S-IVB and the spacecraft,
# 110 m on the pad.
#   · The roll pattern: asymmetric quarter panels so tracking cameras could read roll.
#   · It narrows: 10.06 m, 6.6 m, 3.9 m, through two conical interstages and the SLA.
#   · The fins: 18.8 m across the tips against a 10.06 m tank.
# The escape tower is mostly air.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from math import pi, cos, sin, atan2
from lib import (revolve, cyl, lathe, tank, box, torus_z, dish, disc, empty,
                 finish, smooth, strut, bell, ball, ogive, lattice, wing,
                 stripe, rcs_ring, TAU)
from common import build, stage, ring_radius, vehicle_stages
from craft_materials import palette, assign_craft_uvs, bell_contour

S = vehicle_stages("saturnv")

SIC_L, SIC_D = S["sic"]["L"], S["sic"]["D"]
SII_L = S["sii"]["L"]
SIVB_L, SIVB_D = S["sivb"]["L"], S["sivb"]["D"]
CSM_L, CSM_D = S["csm"]["L"], S["csm"]["D"]


def engines(M, g, key, count, spread, exit_d, ratio, z=-0.02, seg=32, f1_detail=False):
    """
    One centre plus a ring — the F-1 and J-2 quincunx. The four outboard
    engines gimbal; the centre one is fixed on the real vehicle, and on the
    S-IC it also shuts down early to hold the stack under 4 g.
    """
    if count > 1:
        spread = max(spread, ring_radius(count - 1, exit_d, centre=True))
    def place(i, x, y, fixed):
        nm = f'gimbal_{key}_{i}' + ('_fixed' if fixed else '')
        piv = empty(nm, (x, y, z), g)
        b = bell(f'{key}_e{i}', exit_d, M['nozzle'], ratio=ratio, seg=seg, parent=piv)
        finish(b, 0.012, 2, 50)
        # Place manifold/hoops on lib.bell()'s rotated (-Z) contour, strictly inside exit_d.
        if f1_detail:
            # Iconic F-1 turbine exhaust manifold wrapping mid-bell plus regenerative hoop rings.
            r_m, z_m = bell_contour(exit_d, ratio, 0.50)
            man = torus_z(f'{key}_e{i}_man', r_m, exit_d * 0.036, z_m, M['hot'],
                          seg=seg, minor=10, parent=piv)
            smooth(man, 30)
            for k, u in enumerate((0.25, 0.78)):
                r_h, z_h = bell_contour(exit_d, ratio, u)
                hp = torus_z(f'{key}_e{i}_hp{k}', r_h, exit_d * 0.015, z_h,
                             M['hot'], seg=seg, minor=8, parent=piv)
                smooth(hp, 30)
            # Gas-generator turbopump exhaust duct feeding the manifold outside the upper bell.
            r_top, z_top = bell_contour(exit_d, ratio, 0.08)
            ang = pi + (i * pi * 0.5) if i > 0 else 0.4
            strut(f'{key}_e{i}_gg',
                  (cos(ang) * max(r_top + exit_d * 0.08, r_m * 0.86), sin(ang) * max(r_top + exit_d * 0.08, r_m * 0.86), z_top),
                  (cos(ang) * r_m, sin(ang) * r_m, z_m),
                  exit_d * 0.036, M['hot'], seg=10, parent=piv)
        else:
            for k, u in enumerate((0.30, 0.70)):
                r_h, z_h = bell_contour(exit_d, ratio, u)
                hp = torus_z(f'{key}_e{i}_hp{k}', r_h, exit_d * 0.013, z_h,
                             M['alu'], seg=seg, minor=8, parent=piv)
                smooth(hp, 30)
        return piv
    if count == 1:
        place(0, 0, 0, False)
        return
    place(0, 0, 0, True)
    for i in range(count - 1):
        a = i / (count - 1) * TAU
        place(i + 1, cos(a) * spread, sin(a) * spread, False)


# S-IC
def build_sic(M, root):
    g = stage('sic', root)
    L, D = SIC_L, SIC_D
    r = D / 2

    body = tank('sic_body', L, D, M['white'], dome_top=0.0, dome_bot=0.02,
                seg=72, parent=g)
    finish(body, 0.03, 2, 40)

    # Corrugated structural intertank and forward skirt bands.
    stripe('sic_intertank', D, L * 0.42, L * 0.125, M['corrugated'], seg=72, parent=g, grow=1.003)
    # ---- the roll pattern.
    stripe('sic_aft', D, 0.0, L * 0.075, M['black'], seg=72, parent=g)
    stripe('sic_fwd', D, L * 0.955, L * 0.045, M['black'], seg=72, parent=g)
    for bi, (z, h) in enumerate(((L * 0.075, L * 0.115), (L * 0.545, L * 0.105))):
        for k in (0, 2):
            stripe(f'sic_q{bi}{k}', D, z, h, M['black'], seg=20, parent=g,
                   t0=k * pi / 2, t1=(k + 1) * pi / 2)
    # UNITED STATES vertical panel down one side, and the US flag opposite it.
    stripe('sic_usa', D, L * 0.78, L * 0.19, M['black'], seg=14, parent=g,
           t0=-0.32, t1=0.32, grow=1.006)
    stripe('sic_flag_r', D, L * 0.80, L * 0.075, M['red'], seg=12, parent=g,
           t0=pi - 0.24, t1=pi + 0.24, grow=1.006)
    stripe('sic_flag_b', D, L * 0.838, L * 0.037, M['blue'], seg=8, parent=g,
           t0=pi - 0.24, t1=pi - 0.02, grow=1.009)
    # Tank circumferential structural splice rings.
    for k, fz in enumerate((0.19, 0.42, 0.545, 0.65, 0.955)):
        ring = torus_z(f'sic_ring{k}', r * 1.005, D * 0.005, L * fz, M['dirty'],
                       seg=72, minor=8, parent=g)
        smooth(ring, 30)

    # ---- five F-1s: 7.77 MN each, 3.53 m bells; the four outboard gimbal 5.15°.
    engines(M, g, 'sic', S['sic']['count'], D * 0.30, S['sic']['engine']['exitD'], 16,
            seg=36, f1_detail=True)
    ts = cyl('sic_thrust', r * 0.80, r * 0.92, D * 0.02, D * 0.13, M['soot'],
             seg=48, parent=g)
    hs = disc('sic_base', r * 0.94, D * 0.14, M['soot'], seg=48, parent=g)

    # ---- four fins, conical F-1 fairings, and hold-down arm post pads.
    for i in range(4):
        a = i / 4 * TAU + pi / 4
        bay = empty(f'finbay{i}', (0, 0, 0), g)
        bay.rotation_euler = (0, 0, a)
        fair = cyl(f'fair{i}', D * 0.165, D * 0.055, L * 0.042, L * 0.257,
                   M['white'], seg=28, parent=bay)
        fair.location = (r * 0.90, 0, 0)
        finish(fair, 0.02, 2, 45)
        # Clean non-overlapping black thermal skirt collar at the foot of each F-1 fairing.
        cap = cyl(f'faircap{i}', D * 0.172, D * 0.156, L * 0.040, L * 0.072,
                  M['black'], seg=28, parent=bay)
        cap.location = (r * 0.90, 0, 0)
        finish(cap, 0.015, 2, 45)
        fil = cyl(f'fillet{i}', D * 0.075, D * 0.075, L * 0.042, L * 0.257,
                  M['white'], seg=16, parent=bay, t0=pi / 2, t1=3 * pi / 2)
        fil.location = (r * 0.99, 0, 0)
        # Fin: a clipped swept delta with a real leading edge, not a slab.
        wing(f'fin{i}', [
            {'x': D * 0.48, 'zLE': L * 0.150, 'chord': L * 0.128, 'thick': 0.09},
            {'x': D * 0.68, 'zLE': L * 0.098, 'chord': L * 0.105, 'thick': 0.10},
            {'x': D * 0.93, 'zLE': L * 0.030, 'chord': L * 0.072, 'thick': 0.12},
        ], M['black'], M['black'], parent=bay)
        # Hold-down post block between the fin fairings.
        ha = a + pi / 4
        hd = box(f'holddown{i}', (D * 0.07, D * 0.08, D * 0.14),
                 (cos(ha) * r * 1.01, sin(ha) * r * 1.01, D * 0.08),
                 M['alu'], rot=(0, 0, ha), parent=g)
        finish(hd, 0.015, 2, 40)

    # ---- systems tunnels and external LOX pressurisation lines.
    for i in range(4):
        a = i / 4 * TAU
        tun = box(f'sic_tun{i}', (D * 0.055, D * 0.09, L * 0.62),
                  (cos(a) * r * 1.01, sin(a) * r * 1.01, L * 0.54),
                  M['white'], rot=(0, 0, a), parent=g)
        finish(tun, 0.015, 2, 40)
        # Parallel helium/LOX conduit beside each systems tunnel.
        pa = a + 0.12
        strut(f'sic_pipe{i}', (cos(pa) * r * 1.015, sin(pa) * r * 1.015, L * 0.24),
              (cos(pa) * r * 1.015, sin(pa) * r * 1.015, L * 0.86),
              D * 0.014, M['dirty'], seg=10, parent=g)

    return g


# The S-II's aft interstage: corrugated structural ring carrying 8 ullage motors.
def build_sii_aft_is(M, root):
    g = stage('sii_aft_is', root)
    L, D = S["sii_aft_is"]["L"], S["sii_aft_is"]["D"]
    r = D / 2
    isg = cyl('sii_aft_ring', r, r, 0.0, L, M['corrugated'], seg=72, parent=g)
    finish(isg, 0.02, 2, 40)
    # Separation flange rings at top and bottom.
    for k, z in enumerate((0.08, L)):
        bd = torus_z(f'sii_aft_band{k}', r * 1.006, D * 0.008, z, M['black'],
                     seg=64, minor=8, parent=g)
        smooth(bd, 30)
    # Eight solid-fuel ullage motor fairings spaced around the interstage.
    for i in range(8):
        a = i / 8 * TAU + pi / 8
        u = cyl(f'ullage{i}', 0.20, 0.08, L * 0.24, L * 0.78, M['dirty'], seg=12, parent=g)
        u.location = (cos(a) * r * 1.01, sin(a) * r * 1.01, 0.0)
        finish(u, 0.01, 2, 45)
        no = revolve(f'ullage_n{i}', [(0.06, 0.0), (0.14, 0.0), (0.09, 0.28)],
                     M['nozzle'], seg=10, parent=g)
        no.location = (cos(a) * r * 1.02, sin(a) * r * 1.02, L * 0.20)
        no.rotation_euler = (pi, 0, a)
    return g


# S-II
def build_sii(M, root):
    g = stage('sii', root)
    L, D = SII_L, SIC_D
    r = D / 2
    body = tank('sii_body', L, D, M['white'], dome_top=0.0, dome_bot=0.02,
                seg=72, parent=g)
    finish(body, 0.03, 2, 40)
    # Forward skirt corrugated band and common-bulkhead splice line.
    stripe('sii_fwd_corr', D, L * 0.89, L * 0.11, M['corrugated'], seg=72, parent=g, grow=1.003)
    j = torus_z('sii_dome', r * 1.008, D * 0.009, L * 0.28, M['dirty'],
                seg=72, minor=8, parent=g)
    smooth(j, 30)
    for i in range(3):
        a = i / 3 * TAU + 0.3
        tun = box(f'sii_tun{i}', (D * 0.05, D * 0.08, L * 0.86),
                  (cos(a) * r * 1.01, sin(a) * r * 1.01, L * 0.50),
                  M['white'], rot=(0, 0, a), parent=g)
        finish(tun, 0.015, 2, 40)

    engines(M, g, 'sii', S['sii']['count'], D * 0.30, S['sii']['engine']['exitD'], 28, seg=30)
    cyl('sii_thrust', r * 0.80, r * 0.92, D * 0.02, D * 0.13, M['soot'],
        seg=48, parent=g)
    disc('sii_base', r * 0.94, D * 0.14, M['soot'], seg=48, parent=g)
    rcs_ring('sii_rcs', D, L * 0.88, M['dirty'], M['nozzle'], 4, parent=g)

    # ---- interstage to the S-IVB: 10.06 m down to 6.6 m, corrugated aluminum cone.
    isg = cyl('sii_is', r, SIVB_D / 2, L, L + 2.0, M['corrugated'], seg=72, parent=g)
    finish(isg, 0.02, 2, 40)
    for k, (rr, z) in enumerate(((r * 1.005, L + 0.05), (SIVB_D / 2 * 1.005, L + 1.98))):
        smooth(torus_z(f'sii_is_ring{k}', rr, 0.05, z, M['black'], seg=64, minor=8, parent=g), 30)
    return g


# S-IVB
def build_sivb(M, root):
    g = stage('sivb', root)
    L, D = SIVB_L, SIVB_D
    r = D / 2
    body = tank('sivb_body', L, D, M['white'], dome_top=0.0, dome_bot=0.02,
                seg=64, parent=g)
    finish(body, 0.03, 2, 40)
    stripe('sivb_band', D, L * 0.62, L * 0.10, M['black'], seg=64, parent=g)
    # Instrument Unit (IBM guidance ring) at the top of S-IVB.
    stripe('sivb_iu', D, L * 0.92, L * 0.08, M['dirty'], seg=64, parent=g, grow=1.004)
    smooth(torus_z('sivb_iu_ring', r * 1.008, 0.04, L * 0.92, M['black'], seg=64, minor=8, parent=g), 30)
    # Corrugated aft skirt.
    sk = cyl('sivb_skirt', r * 1.02, r, 0.0, L * 0.14, M['corrugated'], seg=64, parent=g)
    finish(sk, 0.02, 2, 45)
    # External LH2 systems tunnel along S-IVB.
    tun = box('sivb_tun', (D * 0.045, D * 0.07, L * 0.76), (0, -r * 1.01, L * 0.52),
              M['white'], parent=g)
    finish(tun, 0.012, 2, 40)

    # One J-2, restartable.
    engines(M, g, 'sivb', S['sivb']['count'], 0, S['sivb']['engine']['exitD'], 28, seg=32)

    # Two auxiliary propulsion modules, on opposite sides.
    for sgn in (-1, 1):
        apsm = box(f'aps{sgn}', (0.62, 0.90, 1.60),
                   (sgn * r * 1.06, 0, L * 0.16), M['dirty'], parent=g)
        finish(apsm, 0.015, 2, 40)
        for k in range(3):
            n = revolve(f'apsn{sgn}{k}', [(0, 0), (0.075, 0), (0.04, 0.18)],
                        M['nozzle'], seg=10, parent=g)
            n.location = (sgn * r * 1.14, 0, L * 0.16 + (k - 1) * 0.55)
            n.rotation_euler = (0, sgn * pi / 2, 0)

    # ---- spacecraft-LM adapter: 6.6 m to 3.9 m, four hinged panels.
    sla = cyl('sla', r, CSM_D / 2, L, L + 6.5, M['white'], seg=64, parent=g)
    finish(sla, 0.02, 2, 40)
    for i in range(4):
        a = i / 4 * TAU + pi / 4
        lathe(f'slahinge{i}', [(r * 1.004, L), (CSM_D / 2 * 1.004, L + 6.5)],
              M['dirty'], seg=2, t0=a - 0.02, t1=a + 0.02, parent=g)
    return g


# CSM + LAUNCH ESCAPE SYSTEM
def build_csm(M, root):
    g = stage('csm', root)
    sm_d, sm_l = CSM_D, 4.70
    r = sm_d / 2

    # ---- service module: brushed aluminum cylinder with 6 white thermal radiator bays.
    sm = cyl('sm', r, r, 0.0, sm_l, M['alu'], seg=56, parent=g)
    finish(sm, 0.02, 2, 40)
    disc('sm_aft', r * 0.999, 0.0, M['soot'], seg=48, parent=g)
    for i in range(6):
        a = i / 6 * TAU
        box(f'sm_seam{i}', (0.05, 0.14, sm_l * 0.96),
            (cos(a) * r, sin(a) * r, sm_l / 2), M['dirty'], rot=(0, 0, a), parent=g)
        # White radiator panels inset on alternating bays.
        if i % 2 == 0:
            stripe(f'sm_rad{i}', sm_d, sm_l * 0.16, sm_l * 0.56, M['white'], seg=10,
                   parent=g, t0=a + 0.10, t1=a + TAU / 6 - 0.10, grow=1.008)
    # Forward & aft SM bulkhead collars.
    for k, z in enumerate((0.06, sm_l - 0.06)):
        smooth(torus_z(f'sm_col{k}', r * 1.005, 0.04, z, M['dirty'], seg=56, minor=8, parent=g), 30)
    # Four RCS quads, canted, at the top of the drum (4 nozzles per quad).
    for i in range(4):
        a = i / 4 * TAU + pi / 4
        q = empty(f'sm_rcs{i}', (cos(a) * r, sin(a) * r, sm_l * 0.84), g)
        q.rotation_euler = (0, 0, a)
        blk = box(f'sm_rcsb{i}', (0.30, 0.44, 0.48), (0.06, 0, 0), M['dirty'], parent=q)
        finish(blk, 0.015, 2, 40)
        for k, (dy, dz, rx, ry) in enumerate((
            (0.0, 0.16, 0.0, 0.0), (0.0, -0.16, pi, 0.0),
            (0.16, 0.0, -pi / 2, 0.0), (-0.16, 0.0, pi / 2, 0.0),
        )):
            n = revolve(f'sm_rcsn{i}_{k}', [(0, 0), (0.05, 0), (0.025, 0.13)],
                        M['nozzle'], seg=10, parent=q)
            n.location = (0.18, dy, dz)
            n.rotation_euler = (rx, ry, 0)

    # The SPS: one deep-space bell with stiffening hoops.
    piv = empty('gimbal_csm_0', (0, 0, 0.0), g)
    b = bell('sps', S['csm']['engine']['exitD'], M['nozzle'], ratio=62, seg=36, parent=piv)
    b.scale = (1.15, 1.15, 1.15)
    finish(b, 0.012, 2, 50)
    # High-gain antenna: four woven-mesh dishes on a boom, folded against the SM at launch.
    hga = empty('hga', (r * 1.15, 0, sm_l * 0.24), g)
    hga.rotation_euler = (0, 1.15, 0)
    strut('hga_boom', (0, 0, -0.5), (0, 0, 0.0), 0.04, M['alu'], seg=8, parent=hga)
    for k, (dx, dy) in enumerate(((-0.44, 0), (0.44, 0), (0, -0.44), (0, 0.44))):
        d = dish(f'hga{k}', 0.40, M['mesh'], seg=22, parent=hga)
        d.location = (dx, dy, 0)
        strut(f'hga_fd{k}', (dx, dy, 0.05), (dx, dy, 0.28), 0.015, M['alu'], seg=6, parent=hga)

    # ---- command module: 33° cone on its Avcoat ablative heat shield.
    cm_z, cm_h, cm_r = sm_l, 3.20, 1.955
    cm = cyl('cm', cm_r, cm_r * 0.28, cm_z, cm_z + cm_h, M['alu'], seg=56, parent=g)
    finish(cm, 0.02, 2, 40)
    shield = revolve('cm_shield',
                     [(cm_r * (1 - (i / 12) ** 2) ** 0.5 if i < 12 else 0.0,
                       cm_z + cm_r * 0.42 * (1 - (i / 12) ** 2) ** 0.5 - cm_r * 0.42)
                      for i in range(13)][::-1],
                     M['ablator'], seg=56, parent=g)
    smooth(shield, 30)
    tun = cyl('cm_tunnel', cm_r * 0.28, cm_r * 0.26, cm_z + cm_h, cm_z + cm_h + 0.42,
              M['alu'], seg=28, parent=g)
    finish(tun, 0.012, 2, 45)
    # Crew hatch frame and three recessed windows seated flush on the CM cone slope.
    cm_tilt = atan2(cm_r * 0.72, cm_h)
    r_hatch = cm_r * (1.0 - 0.72 * 0.34) - 0.01
    hf = box('cm_hatch', (0.72, 0.08, 0.72), (0, -r_hatch, cm_z + cm_h * 0.34),
             M['dirty'], rot=(-cm_tilt, 0, 0), parent=g)
    finish(hf, 0.012, 2, 40)
    r_win = cm_r * (1.0 - 0.72 * 0.52) - 0.01
    for k, a in enumerate((-0.52, 0.0, 0.52)):
        box(f'cm_win{k}', (0.38, 0.08, 0.34),
            (sin(a) * r_win, -cos(a) * r_win, cm_z + cm_h * 0.52),
            M['glass'], rot=(-cm_tilt, 0, a), parent=g)

    # ---- launch escape system: tower, motor, canted nozzles, Q-ball tip.
    tow_z, tow_h = cm_z + cm_h + 0.40, 3.05
    lattice('les_tower', tow_h, cm_r * 1.05, cm_r * 0.62, M['dirty'], parent=g).location = (0, 0, tow_z)
    motor_z, motor_l = tow_z + tow_h, 4.75
    mot = cyl('les_motor', 0.33, 0.33, motor_z, motor_z + motor_l, M['white'],
              seg=28, parent=g)
    finish(mot, 0.015, 2, 45)
    for i in range(4):
        a = i / 4 * TAU + pi / 4
        n = revolve(f'les_n{i}', [(0, 0), (0.17, 0), (0.09, 0.42)],
                    M['nozzle'], seg=14, parent=g)
        n.location = (cos(a) * 0.33, sin(a) * 0.33, motor_z + motor_l * 0.30)
        n.rotation_euler = (sin(a) * 0.45, -cos(a) * 0.45, 0)
    nose = ogive('les_nose', 1.55, 0.66, M['white'], seg=24, parent=g,
                 z0=motor_z + motor_l)
    finish(nose, 0.012, 2, 45)
    return g


def build_saturnv(_M):
    M = palette(
        keys=('white', 'black', 'corrugated', 'dirty', 'alu', 'nozzle', 'hot',
              'soot', 'ablator', 'mesh', 'red', 'blue'),
        density_scale={'white': 0.85, 'black': 0.85, 'corrugated': 1.15},
    )
    root = empty('SaturnV', (0, 0, 0))
    build_sic(M, root)
    build_sii_aft_is(M, root)
    build_sii(M, root)
    build_sivb(M, root)
    build_csm(M, root)
    assign_craft_uvs(
        cyl_prefixes=('sic_body', 'sic_intertank', 'sic_aft', 'sic_fwd',
                      'sii_aft_ring', 'sii_body', 'sii_fwd_corr', 'sii_is',
                      'sivb_body', 'sivb_band', 'sivb_iu', 'sivb_skirt',
                      'sla', 'sm', 'cm', 'les_motor'),
        cyl_axes={'sic_q': (0.0, 0.0), 'sic_usa': (0.0, 0.0), 'sic_flag': (0.0, 0.0), 'sm_rad': (0.0, 0.0)},
        bake_modifiers=True,
    )


build('saturnv', build_saturnv)

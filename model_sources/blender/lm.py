# APOLLO LUNAR MODULE, the high-fidelity Blender build with baked crinkled Kapton MLI,
# riveted Grumman ascent-stage aluminum skin, triangular canted windows, RCS plume
# deflectors, and gold-foil-wrapped landing gear.
#   · z = 0 is the footpad bearing plane; GEAR is the descent stage's height above
#     it, and the ascent stage carries the same offset so build_craft's stacking
#     lands it on the descent stage's roof.
#   · Each footpad is part of its leg, with the cant derived from where the pad
#     must land. The gear is built deployed and named `gear_`, not `leg_`, so
#     update() doesn't collect it (it deployed in lunar orbit).
#   · Height & datum match CraftModel.build_lm_* within HEIGHT_TOLERANCE (0.02 m).
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import math
from math import pi, cos, sin, atan2
from lib import (revolve, cyl, lathe, box, torus_z, dish, disc, empty, group, finish,
                 smooth, strut, bell, ball, ring_on, _obj, TAU)
from common import build, stage, vehicle_stages
from lm_materials import palette, assign_uvs

S = vehicle_stages("lm")

DES_L, DES_D = S["des"]["L"], S["des"]["D"]
ASC_L, ASC_D = S["asc"]["L"], S["asc"]["D"]

# THE STANCE: ~1.5 m clear of the surface on a gear 9.4 m across the pads.
GEAR = 1.52                         # descent stage underside above the pads
PAD_R = 4.30                        # footpad centre radius — 9.4 m span
HINGE_R = DES_D / 2 * 0.96          # primary strut root, on the top outrigger
HINGE_Z = GEAR + DES_L * 0.90
LEG_LEN = math.hypot(PAD_R - HINGE_R, HINGE_Z)
LEG_CANT = -atan2(PAD_R - HINGE_R, HINGE_Z)
OCT = pi / 8                        # so a flat face is centred on +X


def _tri_prism(name, pts2d, thickness, mat, parent=None):
    """Extrude a 2D polygon along local Y for canted Grumman triangular windows."""
    n = len(pts2d)
    hy = thickness * 0.5
    verts = [(p[0], -hy, p[1]) for p in pts2d] + [(p[0], hy, p[1]) for p in pts2d]
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, j + n, i + n))
    return _obj(name, verts, faces, mat, parent)


def _apollo_leg(name, length, foot_r, mat_foil, mat_alu, mat_amber, parent=None, probe=0.0):
    """Detailed Apollo LM landing leg: crinkled gold-foil primary strut & crushable
    cartridge, brushed aluminum secondary drag struts, trunnion yoke, ribbed dish
    footpad on a ball joint, and optional 5-ft lunar surface sensing probe.
    Exact bearing face at z = -length matching lib.landing_leg."""
    g = empty(name, (0, 0, 0), parent)
    # Upper primary strut + tapered foil-wrapped crushable honeycomb cartridge.
    revolve(f'{name}_upper', [
        (length * 0.052, 0.0),
        (length * 0.044, -length * 0.56),
        (length * 0.064, -length * 0.60),
    ], mat_foil, seg=18, parent=g)
    revolve(f'{name}_cart', [
        (length * 0.068, -length * 0.60),
        (length * 0.068, -length * 0.952),
        (length * 0.042, -length * 0.975),
    ], mat_amber, seg=18, parent=g)
    # Clamping collars where the secondary struts meet the cartridge.
    for zf in (-0.04, -0.59, -0.94):
        ring_on((0, 0, length * zf), (0, 0, 1), length * (0.056 if zf > -0.2 else 0.072),
                length * 0.011, mat_alu, f'{name}_col{zf:.2f}', seg=18, minor=8, parent=g)
    # Ball joint at the ankle.
    ball(f'{name}_joint', length * 0.054, (0, 0, -length * 0.972), mat_alu,
         seg=16, rings=10, parent=g)
    # Dish-shaped crushable footpad (exact same z bounds as lib.landing_leg).
    pad = revolve(f'{name}_pad', [
        (0.0, -length + foot_r * 0.16),
        (foot_r * 0.42, -length + foot_r * 0.16),
        (foot_r * 0.85, -length + foot_r * 0.07),
        (foot_r, -length),
        (foot_r * 0.94, -length - foot_r * 0.13),
        (0.0, -length - foot_r * 0.13),
    ], mat_foil, seg=28, parent=g)
    smooth(pad, 35)
    ring_on((0, 0, -length - foot_r * 0.02), (0, 0, 1), foot_r * 0.97, foot_r * 0.028,
            mat_alu, f'{name}_padrim', seg=28, minor=8, parent=g)
    # Secondary drag struts (splayed in +/-Y) + lower lock-down A-frame braces.
    for s in (-1, 1):
        strut(f'{name}_sec{"p" if s > 0 else "m"}',
              (0.0, s * length * 0.145, length * 0.02),
              (0.0, s * length * 0.032, -length * 0.60),
              length * 0.023, mat_alu, seg=10, parent=g)
        strut(f'{name}_drag{"p" if s > 0 else "m"}',
              (-length * 0.16, s * length * 0.10, -length * 0.36),
              (0.0, s * length * 0.032, -length * 0.60),
              length * 0.019, mat_alu, seg=8, parent=g)
    # Crossbar linking the two secondary drag struts.
    strut(f'{name}_xbar',
          (-length * 0.14, -length * 0.095, -length * 0.37),
          (-length * 0.14, length * 0.095, -length * 0.37),
          length * 0.016, mat_alu, seg=8, parent=g)
    # Surface sensing probe (identical length & tip to lib.landing_leg for exact datum parity).
    if probe > 0:
        revolve(f'{name}_probe', [(length * 0.010, -length), (length * 0.010, -length - probe)],
                mat_alu, seg=8, parent=g)
        revolve(f'{name}_probetip', [(0, -length - probe), (length * 0.026, -length - probe),
                                     (0, -length - probe - length * 0.03)],
                mat_alu, seg=10, parent=g)
    return g


# DESCENT STAGE
def build_descent(M, root):
    g = stage('des', root)
    r = DES_D / 2.0
    z0, z1 = GEAR, GEAR + DES_L
    apothem = r * cos(OCT)  # distance from centre to each flat octagon face

    # ---- Primary octagonal hull wrapped in crinkled gold Kapton MLI foil.
    body = cyl('box', r, r, z0, z1, M['gold'], seg=8, parent=g, t0=OCT, t1=TAU + OCT)
    finish(body, 0.035, 2, 40)
    # Upper and lower octagonal decks (amber-gold thermal foil on bottom blast zone, gold on top).
    for name_d, z, mat_d in (('deck_bot', z0, M['amber']), ('deck_top', z1, M['gold'])):
        d = revolve(name_d, [(0, z), (r * 0.999, z)], mat_d, seg=8, parent=g)
        d.rotation_euler = (0, 0, OCT)
        smooth(d, 20)

    # ---- Four diagonal equipment-quadrant bays: flush dark charcoal-black Inconel / Kapton
    # blankets framed by brushed aluminum trim (local X is radial thickness, Y is tangential width!).
    for i in range(4):
        a = i / 4.0 * TAU + pi / 4.0
        # Recessed dark thermal blanket flush on the diagonal octagon face.
        p = box(f'quad{i}', (0.06, DES_D * 0.35, DES_L * 0.78),
                (cos(a) * (apothem + 0.015), sin(a) * (apothem + 0.015), (z0 + z1) * 0.5),
                M['black'], rot=(0, 0, a), parent=g)
        finish(p, 0.012, 2, 40)
        # Amber/copper Kapton thermal sub-patch at the bottom of each quadrant (engine exhaust shield).
        ap = box(f'quad_amb{i}', (0.072, DES_D * 0.31, DES_L * 0.24),
                 (cos(a) * (apothem + 0.018), sin(a) * (apothem + 0.018), z0 + DES_L * 0.20),
                 M['amber'], rot=(0, 0, a), parent=g)
        finish(ap, 0.010, 2, 40)

    # ---- Primary faces (+X, -X, +Y, -Y): layered silver/amber thermal foil blankets & bay vents.
    for i in range(4):
        a = i / 4.0 * TAU
        if i == 0:
            # Forward face under porch: alternating amber & silver Kapton foil blankets.
            p = box('fwd_foil', (0.05, DES_D * 0.33, DES_L * 0.68),
                    (apothem + 0.012, 0.0, (z0 + z1) * 0.5), M['amber'], parent=g)
            finish(p, 0.010, 2, 40)
        else:
            p = box(f'card_foil{i}', (0.05, DES_D * 0.32, DES_L * 0.58),
                    (cos(a) * (apothem + 0.012), sin(a) * (apothem + 0.012), z0 + DES_L * 0.54),
                    M['silver'] if i == 2 else M['amber'], rot=(0, 0, a), parent=g)
            finish(p, 0.010, 2, 40)

    # ---- Structural aluminum tie-down frames at the deck lines and vertical corner stanchions.
    for z in (z0 + DES_L * 0.04, z1 - DES_L * 0.09):
        fr = lathe(f'frame{z:.2f}', [(r * 1.014, z), (r * 1.014, z + DES_L * 0.055)],
                   M['alu'], seg=8, parent=g, t0=OCT, t1=TAU + OCT)
        smooth(fr, 28)
    for k in range(8):
        a = OCT + k * TAU / 8.0
        strut(f'corner_post{k}', (cos(a) * r * 1.005, sin(a) * r * 1.005, z0 + 0.05),
              (cos(a) * r * 1.005, sin(a) * r * 1.005, z1 - 0.05), 0.036, M['alu'], seg=8, parent=g)

    # ---- Interstage umbilical fittings & ascent-stage separation pedestals on the roof deck.
    for i in range(4):
        a = i / 4.0 * TAU + pi / 4.0
        box(f'sep_pad{i}', (0.20, 0.20, 0.10),
            (cos(a) * r * 0.66, sin(a) * r * 0.66, z1 + 0.04), M['alu'], rot=(0, 0, a), parent=g)

    # ---- The DPS: 47.5:1 throttleable columbium bell with circumferential stiffening ribs,
    # gimbal actuators, foil skirt and dark soot-stained blast shield.
    piv = empty('gimbal_des_0', (0, 0, z0), g)
    b = bell('dps', S['des']['engine']['exitD'], M['nozzle'], ratio=47.5, chamber=True, seg=44, parent=piv)
    b.scale = (1.0, 1.0, 0.70)
    finish(b, 0.010, 2, 50)
    exit_r = S['des']['engine']['exitD'] * 0.5
    for zf, rf in ((-0.18, 0.68), (-0.42, 0.84), (-0.65, 0.96)):
        ring_on((0, 0, zf * 1.05), (0, 0, 1), exit_r * rf, 0.022, M['alu'],
                f'dps_rib{zf:.2f}', seg=36, minor=8, parent=piv)
    sk = cyl('dps_skirt', 0.62, 1.08, z0, z0 + DES_L * 0.22, M['amber'], seg=32, parent=g)
    finish(sk, 0.015, 2, 45)
    bs = lathe('dps_shield', [(1.06, z0 + 0.015), (r * 0.93, z0 + 0.015)], M['soot'], seg=32, parent=g)
    smooth(bs, 25)

    # ---- Four Apollo landing gear assemblies + inward structural outrigger trusses (FIXED:
    # outriggers now connect inward from the hull to the leg hinge instead of floating outside!).
    for i in range(4):
        a = i / 4.0 * TAU
        h = group(f'gear_des_{i}', g, (cos(a) * HINGE_R, sin(a) * HINGE_R, HINGE_Z), a)
        leg = _apollo_leg(f'leg{i}', LEG_LEN, 0.47, M['gold'], M['alu'], M['amber'],
                          parent=h, probe=(0.0 if i == 0 else 1.7))
        leg.rotation_euler = (0, LEG_CANT, 0)
        # Upper & lower A-frame outrigger truss connecting the hinge inward into the octagonal hull.
        for sgn in (-1, 1):
            strut(f'out_hi{i}_{sgn}', (-0.46, sgn * 0.34, 0.04), (0.0, 0.0, 0.0),
                  0.048, M['alu'], seg=8, parent=h)
            strut(f'out_lo{i}_{sgn}', (-0.42, sgn * 0.38, -0.82), (-0.04, sgn * 0.14, -0.52),
                  0.036, M['alu'], seg=8, parent=h)
        # Trunnion yoke bracket at the primary strut root.
        box(f'yoke{i}', (0.24, 0.36, 0.20), (-0.06, 0.0, 0.0), M['alu'], parent=h)

        # ---- THE LADDER on the forward (+X) leg: nine rungs, curved rails & standoffs.
        if i == 0:
            for sgn in (-1, 1):
                strut(f'lad_rail{sgn}', (0.34, sgn * 0.25, LEG_LEN * 0.03),
                      (0.34, sgn * 0.25, -LEG_LEN * 0.80), 0.026, M['alu'], seg=8, parent=leg)
                for zf in (0.01, -0.38, -0.76):
                    strut(f'lad_stand{sgn}_{zf:.2f}', (0.12, sgn * 0.16, LEG_LEN * zf),
                          (0.34, sgn * 0.25, LEG_LEN * zf), 0.018, M['alu'], seg=6, parent=leg)
            for k in range(9):
                u = k / 8.0
                r_z = LEG_LEN * 0.03 - LEG_LEN * 0.83 * u
                rung = box(f'rung{k}', (0.075, 0.52, 0.028), (0.34, 0, r_z), M['alu'], parent=leg)
                finish(rung, 0.005, 1, 40)

    # ---- Forward egress porch above the ladder: framed aluminum deck + handrails + stanchions.
    porch = box('porch', (0.86, 1.02, 0.065), (r * 0.86, 0, z1 - 0.03), M['alu'], parent=g)
    finish(porch, 0.012, 2, 40)
    for k in range(5):
        box(f'porch_rib{k}', (0.82, 0.04, 0.022), (r * 0.86, -0.40 + k * 0.20, z1 + 0.01), M['hull'], parent=g)
    for sgn in (-1, 1):
        strut(f'porch_rail{sgn}', (r * 0.54, sgn * 0.48, z1 + 0.06),
              (r * 1.18, sgn * 0.48, z1 + 0.06), 0.026, M['alu'], seg=8, parent=g)
        strut(f'porch_post_f{sgn}', (r * 1.16, sgn * 0.48, z1 - 0.02),
              (r * 1.16, sgn * 0.48, z1 + 0.24), 0.022, M['alu'], seg=8, parent=g)

    # ---- MESA (Modularized Equipment Stowage Assembly) on the +Y quadrant beside the ladder.
    mesa = box('mesa', (0.72, 1.16, 1.02), (-0.12, apothem * 0.90, z0 + DES_L * 0.58),
               M['hull_light'], rot=(0, 0, pi / 2), parent=g)
    finish(mesa, 0.018, 2, 40)
    # Recessed gold thermal curtain & TV camera housing inside the MESA bay.
    box('mesa_foil', (0.06, 0.96, 0.80), (-0.12, apothem * 0.90 + 0.35, z0 + DES_L * 0.58),
        M['gold'], rot=(0, 0, pi / 2), parent=g)
    # Aft Landing Radar phased-array panel under the -X face.
    lr = box('landing_radar', (0.68, 0.68, 0.14), (-r * 0.56, 0, z0 - 0.06), M['black'], parent=g)
    finish(lr, 0.014, 2, 40)
    for sx in (-0.17, 0.17):
        for sy in (-0.17, 0.17):
            cyl(f'lr_ant_{sx:.2f}_{sy:.2f}', 0.11, 0.12, z0 - 0.14, z0 - 0.08, M['alu'], seg=14, parent=g).location = (-r * 0.56 + sx, sy, 0)
    return g


# ASCENT STAGE
def build_ascent(M, root):
    """Authentic Grumman faceted aluminum ascent stage (matte grey/silver aluminum skin &
    black Inconel thermal blankets — NOT yellow!), triangular canted windows, forward hatch,
    asymmetric side tank fairings, RCS quads with plume deflectors, S-band mesh dish &
    rendezvous radar. Top datum at B + 3.70 matches CraftModel exactly."""
    g = stage('asc', root)
    B = GEAR

    # ---- Forward crew cabin: horizontal pressurized cylinder in riveted silver-grey aluminum
    # with black thermal micrometeoroid bumper panels and faceted front cheeks.
    cab = revolve('cabin', [
        (0.0, -1.04), (0.86, -1.10), (1.14, -0.94),
        (1.18, -0.50), (1.18, 0.65), (1.02, 0.96), (0.0, 1.04)
    ], M['hull_light'], seg=24, parent=g)
    cab.location = (0, -0.28, B + 2.02)
    cab.rotation_euler = (pi / 2, 0, 0)
    finish(cab, 0.025, 2, 38)

    # Faceted forward faceplate housing the windows & egress hatch (Grumman's signature "bug face").
    face = box('front_face', (1.88, 0.32, 1.62), (0, -1.16, B + 1.84), M['hull'], parent=g)
    finish(face, 0.035, 2, 40)
    # Dark black thermal blanket over the upper brow & lower chin around the hatch.
    brow = box('front_brow', (1.66, 0.14, 0.44), (0, -1.27, B + 2.66), M['black'], rot=(0.24, 0, 0), parent=g)
    finish(brow, 0.014, 2, 40)
    chin = box('front_chin', (1.58, 0.24, 0.72), (0, -1.19, B + 0.92), M['black'], parent=g)
    finish(chin, 0.018, 2, 40)

    # ---- Midsection equipment & ascent engine bay: dark gunmetal grey riveted hull +
    # black thermal blankets + gold foil strips along the lower interstage seam.
    mid = box('midsection', (2.44, 2.26, 1.84), (0, 0.24, B + 0.98), M['hull'], parent=g)
    finish(mid, 0.035, 2, 40)
    # Subtle recessed light-grey access panels & gold thermal seam tape along the midsection sides.
    for sgn in (-1, 1):
        sp = box(f'mid_panel{sgn}', (0.06, 1.65, 1.25), (sgn * 1.22, 0.22, B + 1.06), M['hull_light'], parent=g)
        finish(sp, 0.012, 2, 40)
        box(f'mid_seam{sgn}', (0.07, 1.90, 0.16), (sgn * 1.21, 0.22, B + 0.16), M['gold'], parent=g)

    # ---- Aft equipment bay: black thermal blanket box with aluminum radiator louvers & helium tanks.
    aft = box('aftbay', (1.92, 0.86, 1.32), (0, 1.32, B + 1.32), M['black'], parent=g)
    finish(aft, 0.025, 2, 40)
    # Ribbed thermal radiator panel on the rear face.
    rad = box('aft_rad', (1.36, 0.06, 0.86), (0, 1.76, B + 1.34), M['alu'], parent=g)
    finish(rad, 0.010, 2, 40)
    for k in range(6):
        box(f'aft_louver{k}', (1.28, 0.04, 0.045), (0, 1.80, B + 1.00 + k * 0.135), M['hull'], parent=g)

    # ---- Asymmetric side propellant tank fairings (spherical oxidizer/fuel blisters in light-grey
    # riveted fairing shells + black thermal wrap + structural mounting collars).
    for sgn, r_tank, mat_t in ((-1, 0.72, M['hull_light']), (1, 0.74, M['hull'])):
        t = ball(f'tank{sgn}', r_tank, (sgn * 1.34, 0.28, B + 1.02), mat_t, seg=28, rings=16, parent=g)
        smooth(t, 35)
        # Circumferential aluminum mounting collar & gold thermal wrap band.
        fr = revolve(f'tankfair{sgn}', [(r_tank + 0.02, 0.0), (r_tank + 0.02, 0.28), (0.30, 0.62)],
                     M['alu'], seg=24, parent=g)
        fr.rotation_euler = (0, sgn * pi / 2, 0)
        fr.location = (sgn * 1.34, 0.28, B + 1.02)
        smooth(fr, 30)
        ring_on((sgn * 1.34, 0.28, B + 1.02), (sgn, 0, 0), r_tank + 0.015, 0.028,
                M['black'], f'tankband{sgn}', seg=28, minor=8, parent=g)
        # Small helium/water pressurized sphere tucked beside each tank fairing.
        ball(f'he_tank{sgn}', 0.26, (sgn * 1.12, 1.06, B + 0.78), M['gold'], seg=18, rings=12, parent=g)

    # ---- Iconic Canted Triangular Grumman Windows (recessed beveled triangular frames +
    # dark blue-gold anti-reflective glass panes + overhead sunshades).
    for sgn in (-1, 1):
        wg = empty(f'win_grp{sgn}', (sgn * 0.48, -1.32, B + 2.34), g)
        wg.rotation_euler = (0.36, 0, sgn * -0.14)
        # Outer triangular frame (wider at top outboard, tapering down inboard for landing visibility).
        outer_pts = [(sgn * -0.26, 0.22), (sgn * 0.34, 0.22), (sgn * -0.14, -0.26)]
        inner_pts = [(sgn * -0.19, 0.16), (sgn * 0.24, 0.16), (sgn * -0.10, -0.18)]
        if sgn < 0:
            outer_pts = list(reversed(outer_pts))
            inner_pts = list(reversed(inner_pts))
        fr_w = _tri_prism(f'winsurr{sgn}', outer_pts, 0.10, M['black'], parent=wg)
        finish(fr_w, 0.012, 2, 40)
        gl_w = _tri_prism(f'window{sgn}', inner_pts, 0.125, M['glass'], parent=wg)
        finish(gl_w, 0.006, 2, 40)
        # Aluminum brow visor above each window.
        box(f'win_brow{sgn}', (0.58, 0.16, 0.035), (sgn * 0.03, -0.08, 0.24), M['alu'], parent=wg)

    # ---- Forward egress hatch (square 32" hatch with recessed frame, hinges, latch handle & crew handrails).
    h_frame = box('hatch_frame', (0.94, 0.12, 0.94), (0, -1.29, B + 1.02), M['hull_light'], parent=g)
    finish(h_frame, 0.015, 2, 40)
    hatch = box('hatch', (0.80, 0.15, 0.80), (0, -1.31, B + 1.02), M['black'], parent=g)
    finish(hatch, 0.010, 2, 40)
    # Hatch handle & hinge bar.
    box('hatch_handle', (0.18, 0.06, 0.04), (0.24, -1.40, B + 1.02), M['alu'], parent=g)
    strut('hatch_hinge', (-0.42, -1.39, B + 0.68), (-0.42, -1.39, B + 1.36), 0.022, M['alu'], seg=8, parent=g)
    # Crew EVA handrails flanking the forward hatch.
    for sgn in (-1, 1):
        strut(f'eva_rail{sgn}', (sgn * 0.62, -1.39, B + 0.62), (sgn * 0.62, -1.39, B + 1.48), 0.018, M['alu'], seg=8, parent=g)
        for z_off in (0.64, 1.46):
            strut(f'eva_st{sgn}_{z_off:.2f}', (sgn * 0.62, -1.26, B + z_off), (sgn * 0.62, -1.39, B + z_off), 0.015, M['alu'], seg=6, parent=g)

    # ---- Overhead docking tunnel & drogue (exact top height B + 3.70 for parity!).
    tun = cyl('tunnel', 0.48, 0.48, B + 2.90, B + 3.22, M['alu'], seg=28, parent=g)
    smooth(tun, 30)
    ring_on((0, 0, B + 3.22), (0, 0, 1), 0.50, 0.032, M['hull'], 'tun_flange', seg=28, minor=8, parent=g)
    dr = revolve('drogue', [
        (0.44, B + 3.22), (0.56, B + 3.56), (0.58, B + 3.64),
        (0.58, B + 3.70), (0.50, B + 3.70), (0.44, B + 3.45), (0.0, B + 3.45)
    ], M['hull_light'], seg=28, parent=g)
    finish(dr, 0.012, 2, 45)
    # Overhead docking alignment window on the forward roof.
    box('dock_win_fr', (0.36, 0.30, 0.06), (-0.36, -0.68, B + 2.98), M['black'], parent=g)
    box('dock_win', (0.28, 0.22, 0.075), (-0.36, -0.68, B + 2.98), M['glass'], parent=g)

    # ---- Steerable S-Band parabolic mesh dish (with tripod feed horn & gimbal yoke) and
    # Rendezvous Radar dish (kept cleanly below B + 3.70!).
    arm = empty('sband', (1.16, 0.48, B + 2.96), g)
    arm.rotation_euler = (0, 0.85, 0)
    strut('sband_boom', (0, 0, -0.58), (0, 0, -0.05), 0.042, M['alu'], seg=10, parent=arm)
    box('sband_gimbal', (0.16, 0.16, 0.14), (0, 0, -0.04), M['hull'], parent=arm)
    d = dish('sband_dish', 0.62, M['mesh'], seg=36, parent=arm)
    finish(d, 0.008, 2, 40)
    ring_on((0, 0, 0.62 * 0.34), (0, 0, 1), 0.62, 0.018, M['alu'], 'sband_rim', seg=36, minor=8, parent=arm)
    # Tripod feed horn inside the S-band dish.
    cyl('sband_feed', 0.045, 0.055, 0.24, 0.34, M['alu'], seg=12, parent=arm)
    for k in range(3):
        a = k * TAU / 3.0
        strut(f'sband_leg{k}', (cos(a) * 0.44, sin(a) * 0.44, 0.10), (0, 0, 0.29), 0.012, M['alu'], seg=6, parent=arm)

    rr = empty('rrmount', (0, -0.84, B + 3.02), g)
    rr.rotation_euler = (1.15, 0, 0)
    strut('rr_boom', (0, 0, -0.44), (0, 0, -0.02), 0.042, M['alu'], seg=10, parent=rr)
    box('rr_gimbal', (0.16, 0.18, 0.16), (0, 0, -0.04), M['black'], parent=rr)
    rd = dish('rr_dish', 0.40, M['white'], seg=28, parent=rr)
    finish(rd, 0.008, 2, 40)
    ring_on((0, 0, 0.40 * 0.34), (0, 0, 1), 0.40, 0.014, M['alu'], 'rr_rim', seg=28, minor=8, parent=rr)
    cyl('rr_feed', 0.035, 0.045, 0.16, 0.24, M['black'], seg=10, parent=rr)

    # VHF whip antennas + S-band omni cones (all tips strictly <= B + 3.45 < B + 3.70).
    for sgn in (-1, 1):
        strut(f'vhf{sgn}', (sgn * 0.72, 0.28, B + 2.70), (sgn * 1.28, 0.56, B + 3.42),
              0.018, M['alu'], seg=8, parent=g)
        cyl(f'vhf_base{sgn}', 0.05, 0.06, B + 2.66, B + 2.76, M['black'], seg=10, parent=g).location = (sgn * 0.72, 0.28, 0)

    # ---- The APS (fixed Ascent Propulsion System bell).
    piv = empty('gimbal_asc_0', (0, 0, B + 0.06), g)
    b = bell('aps', S['asc']['engine']['exitD'], M['nozzle'], ratio=45, chamber=True, seg=36, parent=piv)
    finish(b, 0.008, 2, 50)

    # ---- Four RCS thruster quads on tubular outriggers with 16 dual-cone nozzles AND
    # authentic Inconel plume deflectors / blast shields underneath!
    for i in range(4):
        a = i / 4.0 * TAU + pi / 4.0
        q = empty(f'rcsq{i}', (cos(a) * 1.76, sin(a) * 1.76, B + 2.48), g)
        q.rotation_euler = (0, 0, a)
        # Tubular A-frame outrigger bracket.
        strut(f'rcsq{i}_arm_u', (-0.64, 0.14, 0.08), (-0.18, 0.0, 0.0), 0.036, M['alu'], seg=8, parent=q)
        strut(f'rcsq{i}_arm_l', (-0.64, -0.14, -0.08), (-0.18, 0.0, 0.0), 0.036, M['alu'], seg=8, parent=q)
        bxx = box(f'rcsq{i}_box', (0.42, 0.42, 0.42), (0, 0, 0), M['hull_light'], parent=q)
        finish(bxx, 0.016, 2, 40)
        # Curved dark thermal blast deflector beneath each downward-firing RCS thruster.
        deflect = box(f'rcsq{i}_deflect', (0.38, 0.46, 0.03), (-0.10, 0, -0.44), M['black'], rot=(0, 0.28, 0), parent=q)
        finish(deflect, 0.008, 2, 40)
        for k, (loc, rot) in enumerate((
            ((0, 0, 0.28), (0, 0, 0)),
            ((0, 0, -0.28), (pi, 0, 0)),
            ((0.28, 0, 0), (0, pi / 2, 0)),
            ((0, 0.28, 0), (-pi / 2, 0, 0)),
        )):
            n = revolve(f'rcsq{i}_n{k}', [
                (0.0, 0.0), (0.042, 0.0), (0.024, 0.045), (0.062, 0.16), (0.056, 0.16), (0.020, 0.05)
            ], M['nozzle'], seg=14, parent=q)
            n.location = loc
            n.rotation_euler = rot
    return g


def build_lm(_shared):
    m = palette()
    root = empty('LM', (0, 0, 0))
    build_descent(m, root)
    build_ascent(m, root)
    assign_uvs(bake_modifiers=True)


build('lm', build_lm)

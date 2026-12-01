"""Shared procedural aerospace PBR finishes for authored spacecraft and launchers.

Generates tileable albedo, roughness and tangent-space normal maps packed into
each model's .glb, plus seamless cylindrical and world-box UV projection.
Request only the material keys a vehicle uses via ``palette(keys=...)`` so each
exported .glb carries no unused textures.
"""
import math
from zlib import crc32
import bmesh
import bpy
import numpy as np

from common import build_materials, srgb
from evapod_materials import DENSITY, image
from lib import material


def _fft_noise(rng, size, sx, sy):
    fx = np.fft.rfftfreq(size)[None, :]
    fy = np.fft.fftfreq(size)[:, None]
    spec = np.fft.rfft2(rng.standard_normal((size, size)))
    spec *= np.exp(-2.0 * np.pi ** 2 * ((sx * fx) ** 2 + (sy * fy) ** 2))
    field = np.fft.irfft2(spec, s=(size, size), axes=(0, 1))
    return field / max(float(field.std()), 1e-8)


def _crinkle_field(rng, size):
    c1 = np.abs(_fft_noise(rng, size, size / 18.0, size / 18.0))
    c2 = np.abs(_fft_noise(rng, size, size / 38.0, size / 32.0))
    c3 = np.abs(_fft_noise(rng, size, size / 78.0, size / 74.0))
    c4 = _fft_noise(rng, size, size / 140.0, size / 140.0)
    broad = _fft_noise(rng, size, size / 7.0, size / 7.0)
    height = -0.45 * c1 - 0.30 * c2 - 0.16 * c3 + 0.08 * c4 + 0.32 * broad
    yy, xx = np.mgrid[0:size, 0:size]
    u, v = xx / size, yy / size
    seam_x = np.exp(-((np.minimum(u % 0.5, 0.5 - (u % 0.5))) / 0.008) ** 2)
    seam_y = np.exp(-((np.minimum(v % 0.5, 0.5 - (v % 0.5))) / 0.008) ** 2)
    seam = np.maximum(seam_x, seam_y)
    height -= 0.22 * seam
    return height, c1, c2, seam, broad


def _hex_tiles(rng, size, nx=12, ny=14):
    """Exact periodic hexagonal TPS tile lattice (even nx, ny for seamless wrap)."""
    yy, xx = np.mgrid[0:size, 0:size]
    px = (xx / size) * nx
    py = (yy / size) * ny
    aspect = (nx / ny) * (math.sqrt(3.0) * 0.5)
    # Closest and second-closest hex centers on the periodic staggered grid.
    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)
    best_id = np.zeros((size, size), dtype=np.int32)
    j0 = np.floor(py).astype(np.int32)
    for dj in (-1, 0, 1):
        jr = (j0 + dj) % ny
        shift = (jr & 1) * 0.5
        i0 = np.floor(px - shift).astype(np.int32)
        dy = (py - (j0 + dj + 0.5)) * aspect
        for di in (-1, 0, 1):
            ir = (i0 + di) % nx
            cx = (i0 + di) + shift + 0.5
            dx = px - cx
            dist = np.sqrt(dx * dx + dy * dy).astype(np.float32)
            closer = dist < d1
            d2 = np.where(closer, d1, np.minimum(d2, dist))
            d1 = np.where(closer, dist, d1)
            best_id = np.where(closer, jr * nx + ir, best_id)
    edge = d2 - d1
    gap = np.exp(-((edge / 0.072) ** 2))
    bevel = np.clip(edge / 0.16, 0.0, 1.0)
    tile_tone = rng.uniform(0.76, 1.24, nx * ny).astype(np.float32)[best_id]
    tile_rough = rng.uniform(-0.08, 0.08, nx * ny).astype(np.float32)[best_id]
    # Subtle micro-pitting and soot mottling across the ceramic shield.
    pit = _fft_noise(rng, size, 1.2, 1.2)
    scorch = _fft_noise(rng, size, size / 7.0, size / 9.0)
    shade = tile_tone * (1.0 + 0.05 * scorch + 0.03 * pit) * (1.0 - 0.72 * gap)
    spread = tile_rough + 0.14 * gap + 0.04 * scorch + 0.025 * pit
    relief = 0.42 * bevel - 0.54 * gap + 0.03 * pit
    return shade, spread, relief


def _fields(name, kind, size):
    rng = np.random.default_rng(crc32(name.encode()))
    yy, xx = np.mgrid[0:size, 0:size]
    x, y = xx / size, yy / size

    if kind in ('aerospace_paint', 'soot_booster'):
        cols, rows = 4, 6
        u, v = (x * cols) % 1.0, (y * rows) % 1.0
        cid = (xx * cols // size) % cols
        rid = (yy * rows // size) % rows
        panel = rng.uniform(0.94, 1.05, (rows, cols))[rid, cid]
        edge = np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v))
        seam = np.exp(-(edge / 0.016) ** 2)
        in_band = (edge > 0.038) & (edge < 0.070)
        riv = in_band * np.exp(-(np.minimum(np.abs(((u * 14.0) % 1.0) - 0.5),
                                            np.abs(((v * 14.0) % 1.0) - 0.5)) / 0.13) ** 2) * 0.48
        grain = _fft_noise(rng, size, 1.0, 1.0)
        cloud = _fft_noise(rng, size, size / 11.0, size / 11.0)
        shade = panel + 0.022 * cloud + 0.012 * grain - 0.22 * seam - 0.06 * riv
        spread = 0.03 * cloud + 0.11 * seam + 0.02 * grain
        relief = 0.015 * grain - 0.26 * seam + 0.075 * riv
        if kind == 'soot_booster':
            # Vertical RP-1 re-entry soot streaks running down the flight-proven booster.
            streak_broad = _fft_noise(rng, size, size / 16.0, size / 2.6)
            streak_fine = _fft_noise(rng, size, size / 55.0, size / 4.0)
            soot = np.clip(0.32 + 0.22 * streak_broad + 0.12 * streak_fine, 0.0, 0.72)
            shade = shade * (1.0 - 0.54 * soot)
            spread = spread + 0.22 * soot
            relief = relief + 0.02 * streak_fine
        return shade, spread, relief

    if kind == 'stainless_steel':
        # 304L stainless steel rings: horizontal weld seams, brushed mill grain, subtle oil-canning.
        rows = 4
        v = (y * rows) % 1.0
        rid = (yy * rows // size) % rows
        ring_tone = rng.uniform(0.92, 1.08, rows)[rid]
        weld_d = np.minimum(v, 1.0 - v)
        weld = np.exp(-(weld_d / 0.014) ** 2)
        haz = np.exp(-(weld_d / 0.065) ** 2)  # heat-affected zone along weld bead
        # Vertical seam every 1/3 circumference where sheet steel coils join.
        vseam_d = np.minimum((x * 3.0) % 1.0, 1.0 - ((x * 3.0) % 1.0))
        vseam = np.exp(-(vseam_d / 0.008) ** 2)
        oilcan = _fft_noise(rng, size, size / 7.5, size / 11.0)
        brush = _fft_noise(rng, size, size / 22.0, 0.85)
        fine = _fft_noise(rng, size, 1.0, 1.0)
        shade = ring_tone + 0.055 * brush + 0.035 * oilcan - 0.14 * haz - 0.20 * weld - 0.14 * vseam + 0.012 * fine
        spread = 0.04 * oilcan + 0.05 * brush + 0.16 * haz + 0.20 * weld + 0.02 * fine
        relief = 0.14 * oilcan + 0.045 * brush + 0.16 * weld - 0.10 * vseam
        return shade, spread, relief

    if kind == 'hex_tiles':
        return _hex_tiles(rng, size, nx=12, ny=14)

    if kind == 'shuttle_tiles':
        # Staggered brick-bond HRSI black silica thermal tiles.
        cols, rows = 10, 20
        rid = (yy * rows // size) % rows
        u = ((x * cols) + (rid & 1) * 0.5) % 1.0
        v = (y * rows) % 1.0
        cid = (np.floor(x * cols + (rid & 1) * 0.5).astype(np.int32)) % cols
        tile_tone = rng.uniform(0.74, 1.28, (rows, cols))[rid, cid]
        tile_r = rng.uniform(-0.07, 0.08, (rows, cols))[rid, cid]
        eu = np.minimum(u, 1.0 - u)
        ev = np.minimum(v, 1.0 - v)
        gap = np.maximum(np.exp(-(eu / 0.032) ** 2), np.exp(-(ev / 0.045) ** 2))
        pit = _fft_noise(rng, size, 1.1, 1.1)
        char = _fft_noise(rng, size, size / 8.0, size / 10.0)
        shade = tile_tone * (1.0 + 0.06 * char + 0.025 * pit) * (1.0 - 0.58 * gap)
        spread = tile_r + 0.10 * gap + 0.04 * char
        relief = -0.34 * gap + 0.03 * pit + 0.04 * (tile_tone - 1.0)
        return shade, spread, relief

    if kind == 'shuttle_blanket':
        # FRSI/AFRSI quilted white silica thermal blankets & LRSI panel seams.
        cols, rows = 10, 10
        u, v = (x * cols) % 1.0, (y * rows) % 1.0
        cid = (xx * cols // size) % cols
        rid = (yy * rows // size) % rows
        tile_tone = rng.uniform(0.92, 1.06, (rows, cols))[rid, cid]
        pillow = np.sin(np.pi * u) * np.sin(np.pi * v)
        edge = np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v))
        stitch = np.exp(-(edge / 0.036) ** 2)
        grime = _fft_noise(rng, size, size / 9.0, size / 12.0)
        weave = _fft_noise(rng, size, 1.1, 1.1)
        shade = tile_tone + 0.035 * grime + 0.02 * weave - 0.18 * stitch + 0.03 * pillow
        spread = 0.04 * grime + 0.09 * stitch + 0.025 * weave
        relief = 0.14 * pillow - 0.18 * stitch + 0.02 * weave
        return shade, spread, relief

    if kind == 'sofi_foam':
        # Sprayed-on polyurethane SOFI foam (Space Shuttle External Tank): bumpy orange cellular crust.
        coarse = _fft_noise(rng, size, size / 10.0, size / 14.0)
        mid = _fft_noise(rng, size, size / 32.0, size / 36.0)
        bump = _fft_noise(rng, size, size / 95.0, size / 95.0)
        fine = _fft_noise(rng, size, 1.2, 1.2)
        # Circumferential spray bands & barrel weld ridges.
        band = np.sin(2.0 * np.pi * 6.0 * y + 0.4 * coarse)
        ridge = np.exp(-((np.minimum((y * 4.0) % 1.0, 1.0 - (y * 4.0) % 1.0)) / 0.022) ** 2)
        shade = 1.02 + 0.065 * coarse + 0.04 * mid + 0.035 * band - 0.055 * ridge + 0.02 * bump
        spread = 0.035 * coarse + 0.03 * bump
        relief = 0.14 * coarse + 0.20 * mid + 0.24 * bump + 0.08 * fine + 0.18 * ridge
        return shade, spread, relief

    if kind == 'carbon_fiber':
        # 2x2 diagonal twill carbon-fiber composite weave.
        n = 36.0
        gx = (x * n) % 4.0
        gy = (y * n) % 4.0
        phase = (np.floor(gx) + np.floor(gy)) % 4.0
        warp = (phase < 2.0).astype(np.float32)
        fx = np.sin(np.pi * (gx % 1.0))
        fy = np.sin(np.pi * (gy % 1.0))
        weave = warp * fx + (1.0 - warp) * fy
        cloud = _fft_noise(rng, size, size / 12.0, size / 12.0)
        shade = 0.86 + 0.26 * weave + 0.06 * warp + 0.03 * cloud
        spread = -0.10 * weave + 0.06 * (1.0 - warp) + 0.03 * cloud
        relief = 0.22 * weave + 0.06 * warp
        return shade, spread, relief

    if kind == 'corrugated':
        # Vertical structural aluminum stringer flutes (Saturn V interstages & skirts).
        flutes = np.cos(2.0 * np.pi * 32.0 * x)
        band_d = np.minimum((y * 3.0) % 1.0, 1.0 - ((y * 3.0) % 1.0))
        hoop = np.exp(-(band_d / 0.026) ** 2)
        cloud = _fft_noise(rng, size, size / 12.0, size / 10.0)
        grain = _fft_noise(rng, size, 1.0, 1.0)
        shade = 0.96 + 0.14 * flutes * (1.0 - hoop) - 0.12 * hoop + 0.03 * cloud + 0.015 * grain
        spread = 0.04 * cloud + 0.06 * (1.0 - flutes) + 0.05 * hoop
        relief = 0.36 * flutes * (1.0 - 0.7 * hoop) + 0.22 * hoop + 0.02 * grain
        return shade, spread, relief

    if kind in ('gold_foil', 'silver_foil'):
        height, c1, c2, seam, broad = _crinkle_field(rng, size)
        shade = 1.0 + 0.12 * broad - 0.16 * np.clip(c1 - 0.5, 0.0, 2.0) + 0.06 * c2 - 0.18 * seam
        spread = -0.06 * np.clip(1.0 - c1, 0.0, 1.0) + 0.10 * seam + 0.04 * c2
        return shade, spread, height * 1.25

    if kind == 'nozzle':
        # Regenerative cooling channels (vertical ribs) + circumferential hoops + heat tarnish.
        chan = np.cos(2.0 * np.pi * 64.0 * x) * 0.5 + 0.5
        hoop = np.exp(-((np.minimum((y * 8.0) % 1.0, 1.0 - (y * 8.0) % 1.0)) / 0.045) ** 2)
        tarnish = _fft_noise(rng, size, size / 9.0, size / 12.0)
        fine = _fft_noise(rng, size, 0.8, 0.8)
        shade = 0.94 + 0.10 * chan + 0.10 * tarnish + 0.08 * hoop + 0.02 * fine
        spread = 0.06 * tarnish + 0.05 * (1.0 - chan) - 0.04 * hoop
        relief = 0.18 * chan + 0.22 * hoop + 0.02 * fine
        return shade, spread, relief

    if kind == 'titanium':
        # Heat-tempered cast titanium / niobium (grid fins, RCS brackets, MVac extension).
        mottle = _fft_noise(rng, size, size / 10.0, size / 10.0)
        cast = _fft_noise(rng, size, size / 60.0, size / 60.0)
        fine = _fft_noise(rng, size, 1.0, 1.0)
        shade = 0.96 + 0.12 * mottle + 0.05 * cast + 0.03 * fine
        spread = 0.07 * mottle + 0.04 * cast + 0.03 * fine
        relief = 0.08 * mottle + 0.10 * cast + 0.05 * fine
        return shade, spread, relief

    if kind == 'solar':
        # Monocrystalline silicon photovoltaic array with silver busbars & cell frames.
        cols, rows = 8, 16
        u, v = (x * cols) % 1.0, (y * rows) % 1.0
        cid = (xx * cols // size) % cols
        rid = (yy * rows // size) % rows
        cell_tone = rng.uniform(0.86, 1.16, (rows, cols))[rid, cid]
        eu = np.minimum(u, 1.0 - u)
        ev = np.minimum(v, 1.0 - v)
        border = np.maximum(np.exp(-(eu / 0.028) ** 2), np.exp(-(ev / 0.045) ** 2))
        busbar = np.exp(-((np.abs(u - 0.5)) / 0.018) ** 2)
        fingers = np.exp(-((np.minimum((v * 8.0) % 1.0, 1.0 - (v * 8.0) % 1.0)) / 0.06) ** 2) * 0.25
        shade = cell_tone * (1.0 - 0.55 * border) + 0.55 * busbar + 0.18 * fingers
        spread = 0.16 * border - 0.06 * busbar
        relief = -0.22 * border + 0.08 * busbar + 0.03 * fingers
        return shade, spread, relief

    if kind == 'mesh_dish':
        wx = np.cos(2.0 * np.pi * 48.0 * x)
        wy = np.cos(2.0 * np.pi * 48.0 * y)
        weave = 0.5 * (wx + wy) + 0.35 * wx * wy
        rib = np.exp(-((np.minimum((x * 4.0) % 1.0, 1.0 - (x * 4.0) % 1.0)) / 0.025) ** 2)
        cloud = _fft_noise(rng, size, size / 14.0, size / 14.0)
        shade = 0.94 + 0.12 * weave + 0.08 * rib + 0.03 * cloud
        spread = 0.08 * (1.0 - weave) - 0.06 * rib
        relief = 0.24 * weave + 0.18 * rib
        return shade, spread, relief

    if kind in ('soot', 'ablator'):
        coarse = _fft_noise(rng, size, size / 10.0, size / 10.0)
        mid = _fft_noise(rng, size, size / 40.0, size / 40.0)
        fine = _fft_noise(rng, size, 1.2, 1.2)
        shade = 0.96 + 0.12 * coarse + 0.07 * mid + 0.03 * fine
        spread = 0.05 * coarse + 0.04 * mid
        relief = 0.12 * coarse + 0.16 * mid + 0.06 * fine
        return shade, spread, relief

    # Brushed aerospace aluminum (struts, frames, adapters, Service Module).
    brush = _fft_noise(rng, size, size / 12.0, 0.7)
    cloud = _fft_noise(rng, size, size / 12.0, size / 12.0)
    seam_d = np.minimum((y * 4.0) % 1.0, 1.0 - ((y * 4.0) % 1.0))
    seam = np.exp(-(seam_d / 0.012) ** 2)
    shade = 1.0 + 0.035 * cloud + 0.07 * brush - 0.16 * seam
    spread = 0.03 * cloud + 0.055 * brush + 0.09 * seam
    relief = 0.07 * brush - 0.18 * seam
    return shade, spread, relief


def _make_pbr(name, color, roughness, metalness, kind, density, norm_strength=0.95, size=512):
    shade, spread, height = _fields(name, kind, size)
    mat = material(name, srgb(color), roughness, metalness)
    bsdf = mat.node_tree.nodes['Principled BSDF']
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgb = np.array([(color >> n & 255) / 255.0 for n in (16, 8, 0)], dtype=np.float32)
    if kind == 'gold_foil':
        tint = np.stack([np.clip(shade * 1.03, 0.0, 1.35),
                         np.clip(shade * 0.99, 0.0, 1.35),
                         np.clip(shade * 0.87, 0.0, 1.35)], axis=2)
        rgba[:, :, :3] = np.clip(tint * rgb, 0.0, 1.0)
    elif kind == 'sofi_foam':
        # Subtle rusty-ochre vs burnt-sienna spray mottling across the External Tank.
        tint = np.stack([np.clip(shade * 1.04, 0.0, 1.35),
                         np.clip(shade * 0.95, 0.0, 1.35),
                         np.clip(shade * 0.84, 0.0, 1.35)], axis=2)
        rgba[:, :, :3] = np.clip(tint * rgb, 0.0, 1.0)
    elif kind == 'solar':
        # Silver busbars shift toward cool silver-grey rather than bright blue.
        base = np.clip(shade[:, :, None] * rgb, 0.0, 1.0)
        silver_mask = np.clip((shade - 1.22) * 2.5, 0.0, 0.85)[:, :, None]
        rgba[:, :, :3] = np.clip(base * (1.0 - silver_mask) + np.array([0.74, 0.78, 0.84]) * silver_mask, 0.0, 1.0)
    else:
        rgba[:, :, :3] = np.clip(shade[:, :, None] * rgb, 0.0, 1.0)
    albedo = image(name + ' colour', rgba, 'sRGB')

    rgba[:, :, :3] = np.clip(roughness + spread, 0.12, 0.97)[:, :, None]
    rough = image(name + ' roughness', rgba)

    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * norm_strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * norm_strength
    normal = np.stack((-dx, -dy, np.ones_like(dx)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    rgba[:, :, :3] = 0.5 + 0.5 * normal
    normal_map = image(name + ' relief', rgba)

    for socket, bitmap in [('Base Color', albedo), ('Roughness', rough), ('Normal', normal_map)]:
        tex = mat.node_tree.nodes.new('ShaderNodeTexImage')
        tex.image = bitmap
        if socket == 'Normal':
            conv = mat.node_tree.nodes.new('ShaderNodeNormalMap')
            mat.node_tree.links.new(tex.outputs['Color'], conv.inputs['Color'])
            mat.node_tree.links.new(conv.outputs['Normal'], bsdf.inputs[socket])
        else:
            mat.node_tree.links.new(tex.outputs['Color'], bsdf.inputs[socket])
    DENSITY[name] = density
    return mat


# (mat_name, hex_srgb, roughness, metalness, kind, uv_density_per_m, norm_strength, size)
# Metalness stays in 0.04-0.46 so finishes stay luminous under directional lights without IBL.
_SPEC = {
    'white':           ('craftWhite',          0xe6e7e9, 0.56, 0.05, 'aerospace_paint', 0.22, 0.75, 512),
    'white_soot':      ('craftWhiteSoot',      0xdcdce0, 0.66, 0.05, 'soot_booster',    0.20, 0.80, 512),
    'dirty':           ('craftDirty',          0xb3b5ba, 0.72, 0.08, 'aerospace_paint', 0.28, 0.78, 256),
    'black':           ('craftBlack',          0x1e2026, 0.56, 0.10, 'aerospace_paint', 0.26, 0.70, 256),
    'carbon':          ('craftCarbon',         0x23262d, 0.42, 0.20, 'carbon_fiber',    0.85, 0.90, 256),
    'corrugated':      ('craftCorrugated',     0xd6dae0, 0.56, 0.14, 'corrugated',      0.24, 1.35, 512),
    'steel':           ('craftSteel',          0xc4ccd4, 0.30, 0.42, 'stainless_steel', 0.14, 0.90, 512),
    'hex_tiles':       ('craftHexTiles',       0x2f3138, 0.62, 0.10, 'hex_tiles',       0.26, 1.65, 512),
    'shuttle_tiles':   ('craftShuttleTiles',   0x282a30, 0.68, 0.08, 'shuttle_tiles',   0.46, 1.45, 512),
    'shuttle_blanket': ('craftShuttleBlanket', 0xe4e2dc, 0.76, 0.04, 'shuttle_blanket', 0.42, 1.05, 512),
    'foam':            ('craftSofiFoam',       0xd26c3a, 0.92, 0.02, 'sofi_foam',       0.20, 1.15, 512),
    'gold':            ('craftGoldFoil',       0xdba032, 0.30, 0.44, 'gold_foil',       1.25, 1.50, 512),
    'silver':          ('craftSilverFoil',     0xc8ccd0, 0.28, 0.46, 'silver_foil',     1.30, 1.35, 256),
    'alu':             ('craftAlu',            0xb6bdc4, 0.38, 0.36, 'alu',             0.45, 0.72, 256),
    'hot':             ('craftTitanium',       0x433b36, 0.48, 0.34, 'titanium',        0.55, 0.90, 256),
    'nozzle':          ('craftNozzle',         0x6a6762, 0.38, 0.40, 'nozzle',          0.70, 0.95, 256),
    'soot':            ('craftSoot',           0x2e2d32, 0.90, 0.05, 'soot',            0.40, 0.85, 256),
    'ablator':         ('craftAblator',        0x685042, 0.92, 0.03, 'ablator',         0.65, 1.00, 256),
    'solar':           ('craftSolar',          0x1c2f6e, 0.26, 0.26, 'solar',           0.55, 0.85, 512),
    'mesh':            ('craftDishMesh',       0xd4d6d2, 0.42, 0.32, 'mesh_dish',       1.80, 0.85, 256),
    'red':             ('craftRed',            0xa42c24, 0.62, 0.05, 'aerospace_paint', 0.26, 0.55, 256),
    'blue':            ('craftBlue',           0x1f3d7e, 0.62, 0.05, 'aerospace_paint', 0.26, 0.55, 256),
}


def palette(keys=None, density_scale=None):
    """Build textured PBR materials for the requested keys, keeping fallback materials for the rest."""
    mats = dict(build_materials())
    want = list(_SPEC.keys()) if keys is None else list(keys)
    scales = density_scale or {}
    for k in want:
        if k not in _SPEC:
            continue
        name, color, rough, metal, kind, dens, norm, sz = _SPEC[k]
        dens = dens * scales.get(k, 1.0)
        mats[k] = _make_pbr(name, color, rough, metal, kind, dens, norm_strength=norm, size=sz)
    mats['glass'] = material('craftGlass', srgb(0x0f1c28), 0.10, 0.26)
    return mats


def bell_contour(exit_d, ratio, u):
    """Exact (radius, z) in the gimbal pivot frame along lib.bell()'s rotated (-Z) expansion."""
    re = exit_d * 0.5
    rt = re / math.sqrt(ratio)
    return rt + (re - rt) * (u ** 0.62), -re * 2.6 * u


def assign_craft_uvs(cyl_prefixes=(), cyl_axes=None, bake_modifiers=True):
    """Assign metre-scaled UVs: seamless cylindrical wrap on listed prefixes, box projection elsewhere.

    For partial cylindrical sweeps (stripes, fairing halves, tiled half-shells), pass
    ``cyl_axes={prefix: (cx, cy)}`` or ``(cx, cy, r_ref)`` so angle and circumference scale
    use the supporting cylinder's revolution axis rather than the strip's own bounding box.
    """
    if bake_modifiers:
        bpy.ops.object.select_all(action='DESELECT')
        meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
        for ob in meshes:
            ob.select_set(True)
        if meshes:
            bpy.context.view_layer.objects.active = meshes[0]
            bpy.ops.object.convert(target='MESH')
        bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.update()

    axes = cyl_axes or {}
    for ob in bpy.context.scene.objects:
        if ob.type != 'MESH' or not ob.data.materials:
            continue
        mat_name = ob.data.materials[0].name.split('.')[0]
        density = DENSITY.get(mat_name)
        if density is None:
            continue
        if bake_modifiers:
            bm = bmesh.new()
            bm.from_mesh(ob.data)
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-7)
            bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=1e-7)
            bad = [f for f in bm.faces if f.calc_area() < 1e-14]
            if bad:
                bmesh.ops.delete(bm, geom=bad, context='FACES_ONLY')
            bmesh.ops.triangulate(bm, faces=list(bm.faces))
            bm.normal_update()
            bm.to_mesh(ob.data)
            bm.free()

        uv = ob.data.uv_layers.active or ob.data.uv_layers.new(name='UVMap')
        uv.name = 'UVMap'
        uv.active_render = True
        mw = ob.matrix_world
        normal_matrix = mw.to_3x3().inverted().transposed()
        axis_spec = next((spec for p, spec in axes.items() if ob.name.startswith(p)), None)
        use_cyl = axis_spec is not None or any(ob.name.startswith(p) for p in cyl_prefixes)

        if use_cyl and len(ob.data.vertices) > 0:
            pts = [mw @ v.co for v in ob.data.vertices]
            if axis_spec is not None:
                cx, cy = axis_spec[0], axis_spec[1]
                r_ref = axis_spec[2] if len(axis_spec) > 2 else max(math.hypot(p.x - cx, p.y - cy) for p in pts)
            else:
                cx = 0.5 * (min(p.x for p in pts) + max(p.x for p in pts))
                cy = 0.5 * (min(p.y for p in pts) + max(p.y for p in pts))
                r_ref = max(math.hypot(p.x - cx, p.y - cy) for p in pts)
            n_tiles = max(1, int(round(2.0 * math.pi * max(r_ref, 0.2) * density)))
            for face in ob.data.polygons:
                normal = (normal_matrix @ face.normal).normalized()
                if abs(normal.z) > 0.78:
                    for li in face.loop_indices:
                        p = mw @ ob.data.vertices[ob.data.loops[li].vertex_index].co
                        uv.data[li].uv = (p.x * density, p.y * density)
                else:
                    thetas = []
                    wpts = []
                    for li in face.loop_indices:
                        p = mw @ ob.data.vertices[ob.data.loops[li].vertex_index].co
                        wpts.append(p)
                        thetas.append(math.atan2(p.y - cy, p.x - cx))
                    # Unwrap polygons crossing the +/-pi seam so tile wrap is 100% seamless.
                    wrap = (max(thetas) - min(thetas)) > math.pi
                    for li, p, th in zip(face.loop_indices, wpts, thetas):
                        if wrap and th < 0.0:
                            th += 2.0 * math.pi
                        u = (th / (2.0 * math.pi)) * n_tiles
                        v = p.z * density
                        uv.data[li].uv = (u, v)
        else:
            for face in ob.data.polygons:
                normal = normal_matrix @ face.normal
                axis = max(range(3), key=lambda k: abs(normal[k]))
                for li in face.loop_indices:
                    p = mw @ ob.data.vertices[ob.data.loops[li].vertex_index].co
                    if axis == 0:
                        u, v = p.y * (1.0 if normal.x >= 0.0 else -1.0), p.z
                    elif axis == 1:
                        u, v = p.x * (1.0 if normal.y <= 0.0 else -1.0), p.z
                    else:
                        u, v = p.x, p.y
                    uv.data[li].uv = (u * density, v * density)


__all__ = ['palette', 'assign_craft_uvs', 'bell_contour']

"""Self-contained procedural PBR finishes for the Apollo Lunar Module.

Generates tileable albedo, roughness and tangent-space normal maps packed inside
lm.glb so crinkled Kapton MLI foil, black Inconel thermal blankets, riveted Grumman
ascent-stage aluminum hull plating, brushed struts, woven antenna mesh and heat-
tarnished columbium engine nozzles look photorealistic at every quality setting.
"""
from zlib import crc32
import numpy as np

from evapod_materials import DENSITY, assign_uvs, image
from common import build_materials, srgb
from lib import material


def _fft_noise(rng, size, sx, sy):
    fx = np.fft.rfftfreq(size)[None, :]
    fy = np.fft.fftfreq(size)[:, None]
    spec = np.fft.rfft2(rng.standard_normal((size, size)))
    spec *= np.exp(-2.0 * np.pi ** 2 * ((sx * fx) ** 2 + (sy * fy) ** 2))
    field = np.fft.irfft2(spec, s=(size, size), axes=(0, 1))
    return field / max(float(field.std()), 1e-8)


def _crinkle_field(rng, size):
    """Multi-scale faceted Kapton MLI crinkles (sharp creases + folded facets)."""
    # Absolute values of band-limited Gaussian fields create crisp crease folds
    # resembling hand-wrapped Kapton foil rather than smooth sine pillows.
    c1 = np.abs(_fft_noise(rng, size, size / 18.0, size / 18.0))
    c2 = np.abs(_fft_noise(rng, size, size / 38.0, size / 32.0))
    c3 = np.abs(_fft_noise(rng, size, size / 78.0, size / 74.0))
    c4 = _fft_noise(rng, size, size / 140.0, size / 140.0)
    # Sharp fold ridges + broad pillowing of blanket sheets.
    broad = _fft_noise(rng, size, size / 7.0, size / 7.0)
    height = -0.45 * c1 - 0.30 * c2 - 0.16 * c3 + 0.08 * c4 + 0.32 * broad
    # Diagonal tape/seam creases occasionally crossing the blanket.
    yy, xx = np.mgrid[0:size, 0:size]
    u = xx / size
    v = yy / size
    seam_x = np.exp(-((np.minimum(u % 0.5, 0.5 - (u % 0.5))) / 0.008) ** 2)
    seam_y = np.exp(-((np.minimum(v % 0.5, 0.5 - (v % 0.5))) / 0.008) ** 2)
    seam = np.maximum(seam_x, seam_y)
    height -= 0.22 * seam
    return height, c1, c2, seam, broad


def _fields(name, kind, size):
    rng = np.random.default_rng(crc32(name.encode()))
    yy, xx = np.mgrid[0:size, 0:size]
    x, y = xx / size, yy / size

    if kind in ('gold_foil', 'amber_foil', 'silver_foil', 'black_mli'):
        height, c1, c2, seam, broad = _crinkle_field(rng, size)
        # Creases darken slightly (micro-cavity) while flat facets catch crisp highlights.
        shade = 1.0 + 0.12 * broad - 0.16 * np.clip(c1 - 0.5, 0.0, 2.0) + 0.06 * c2 - 0.18 * seam
        spread = -0.06 * np.clip(1.0 - c1, 0.0, 1.0) + 0.10 * seam + 0.04 * c2
        relief = height * (1.25 if kind != 'black_mli' else 0.90)
        return shade, spread, relief

    if kind == 'hull_plate':
        # Grumman riveted aluminum skin: panel grid, staggered rivet rows, subtle anodize variation.
        grain = _fft_noise(rng, size, 1.1, 1.1)
        brush = _fft_noise(rng, size, size / 10.0, 0.9)
        cloud = _fft_noise(rng, size, size / 12.0, size / 14.0)
        cols, rows = 6, 8
        u = (x * cols) % 1.0
        v = (y * rows) % 1.0
        col_id = (xx * cols // size) % cols
        row_id = (yy * rows // size) % rows
        panel_tint = rng.uniform(0.92, 1.07, (rows, cols))[row_id, col_id]
        edge = np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v))
        seam = np.exp(-(edge / 0.018) ** 2)
        # Rivets running just inside each panel edge.
        in_band = (edge > 0.045) & (edge < 0.085)
        riv_u = np.abs(((u * 12.0) % 1.0) - 0.5)
        riv_v = np.abs(((v * 12.0) % 1.0) - 0.5)
        riv_d = np.minimum(riv_u, riv_v)
        rivet = in_band * np.exp(-(riv_d / 0.14) ** 2) * 0.55
        shade = panel_tint + 0.025 * cloud + 0.022 * brush - 0.22 * seam - 0.07 * rivet
        spread = 0.03 * cloud + 0.12 * seam + 0.025 * grain + 0.04 * (1.0 - panel_tint)
        relief = 0.02 * grain + 0.03 * brush - 0.28 * seam + 0.09 * rivet
        return shade, spread, relief

    if kind == 'mesh_dish':
        # Woven metallic parabolic reflector mesh with radial/circumferential ribs.
        wx = np.cos(2.0 * np.pi * 48.0 * x)
        wy = np.cos(2.0 * np.pi * 48.0 * y)
        weave = 0.5 * (wx + wy) + 0.35 * wx * wy
        rib = np.exp(-((np.minimum((x * 4.0) % 1.0, 1.0 - (x * 4.0) % 1.0)) / 0.025) ** 2)
        cloud = _fft_noise(rng, size, size / 14.0, size / 14.0)
        shade = 0.94 + 0.12 * weave + 0.08 * rib + 0.03 * cloud
        spread = 0.08 * (1.0 - weave) - 0.06 * rib
        relief = 0.24 * weave + 0.18 * rib
        return shade, spread, relief

    if kind == 'nozzle':
        # Circumferentially lathe-turned columbium/titanium engine bell with heat tarnish & soot.
        ribs = np.cos(2.0 * np.pi * 36.0 * y) * 0.5 + 0.5
        brush = _fft_noise(rng, size, size / 18.0, 0.7)
        tarnish = _fft_noise(rng, size, size / 9.0, size / 14.0)
        fine = _fft_noise(rng, size, 0.6, 0.6)
        shade = 0.96 + 0.07 * brush + 0.09 * tarnish - 0.08 * (1.0 - ribs) + 0.02 * fine
        spread = 0.05 * tarnish + 0.04 * brush + 0.03 * fine
        relief = 0.14 * ribs + 0.06 * brush + 0.02 * fine
        return shade, spread, relief

    # Brushed aerospace aluminum (struts, ladder, porch, frames).
    brush = _fft_noise(rng, size, size / 11.0, 0.65)
    scuff = np.maximum(_fft_noise(rng, size, size / 20.0, 0.5) - 1.05, 0.0)
    cloud = _fft_noise(rng, size, size / 12.0, size / 12.0)
    shade = 1.0 + 0.035 * cloud + 0.065 * brush + 0.04 * scuff
    spread = 0.03 * cloud + 0.055 * brush - 0.04 * scuff
    relief = 0.065 * brush + 0.045 * scuff
    return shade, spread, relief


def _make_pbr(name, color, roughness, metalness, kind, density, norm_strength=0.95, size=512):
    shade, spread, height = _fields(name, kind, size)
    mat = material(name, srgb(color), roughness, metalness)
    bsdf = mat.node_tree.nodes['Principled BSDF']
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgb = np.array([(color >> n & 255) / 255.0 for n in (16, 8, 0)], dtype=np.float32)
    # Give gold/amber foil a richer warm crease shift (amber-copper in folds, bright gold on peaks).
    if kind == 'gold_foil':
        tint = np.stack([
            np.clip(shade * 1.03, 0.0, 1.35),
            np.clip(shade * 0.99, 0.0, 1.35),
            np.clip(shade * 0.88, 0.0, 1.35),
        ], axis=2)
        rgba[:, :, :3] = np.clip(tint * rgb, 0.0, 1.0)
    else:
        rgba[:, :, :3] = np.clip(shade[:, :, None] * rgb, 0.0, 1.0)
    albedo = image(name + ' colour', rgba, 'sRGB')

    rgba[:, :, :3] = np.clip(roughness + spread, 0.12, 0.96)[:, :, None]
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


def palette():
    """Return full LM PBR material dictionary with packed crinkled foils & riveted hull maps."""
    mats = dict(build_materials())
    # Keep metalness moderate (0.35-0.48) so foil & alloy read rich and luminous both on the
    # airless Moon (with no sky reflection cube) and in the Craft Studio.
    mats['gold'] = _make_pbr('lmGoldFoil', 0xdca032, 0.30, 0.44, 'gold_foil', 1.35, norm_strength=1.55, size=512)
    mats['amber'] = _make_pbr('lmAmberFoil', 0xb86622, 0.34, 0.42, 'amber_foil', 1.55, norm_strength=1.45, size=512)
    mats['silver'] = _make_pbr('lmSilverFoil', 0xc8ccd0, 0.28, 0.46, 'silver_foil', 1.50, norm_strength=1.35, size=512)
    mats['black'] = _make_pbr('lmBlackMLI', 0x202226, 0.48, 0.14, 'black_mli', 1.40, norm_strength=1.10, size=512)
    mats['hull'] = _make_pbr('lmHullGrey', 0x73787e, 0.46, 0.28, 'hull_plate', 0.95, norm_strength=0.90, size=512)
    mats['hull_light'] = _make_pbr('lmHullLight', 0xb2b6ba, 0.48, 0.22, 'hull_plate', 0.95, norm_strength=0.85, size=512)
    mats['alu'] = _make_pbr('lmAlu', 0xbfc5cb, 0.36, 0.42, 'alu', 2.40, norm_strength=0.65, size=256)
    mats['dirty'] = _make_pbr('lmDirty', 0x9fa2a4, 0.62, 0.16, 'hull_plate', 1.25, norm_strength=0.75, size=256)
    mats['white'] = _make_pbr('lmWhite', 0xdeddd8, 0.56, 0.06, 'hull_plate', 1.10, norm_strength=0.55, size=256)
    mats['mesh'] = _make_pbr('lmMeshDish', 0xd4d6d2, 0.42, 0.32, 'mesh_dish', 2.20, norm_strength=0.85, size=256)
    mats['nozzle'] = _make_pbr('lmNozzle', 0x5d5752, 0.42, 0.40, 'nozzle', 2.60, norm_strength=0.80, size=256)
    mats['soot'] = _make_pbr('lmSoot', 0x2b2928, 0.88, 0.08, 'nozzle', 2.00, norm_strength=0.60, size=256)
    mats['glass'] = material('lmGlass', srgb(0x0b1724), 0.10, 0.28)
    mats['red'] = material('lmAccentRed', srgb(0x9b2a22), 0.55, 0.06)
    return mats


__all__ = ['palette', 'assign_uvs']

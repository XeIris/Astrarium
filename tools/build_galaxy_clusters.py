#!/usr/bin/env python3
"""Fit finite 3D luminosity components to published optical observations.

Run with the five full-resolution JPEGs credited in THIRD_PARTY.md.
Requires NumPy, SciPy and Pillow. See docs/physics/galaxies.md.
"""
import argparse
import hashlib
import struct
import zlib
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.sparse import csr_matrix

# Source, optical centre (pixels), width (kpc), north clockwise from up, PA,
# inclination, model radius (kpc), fit resolution, vertical dispersion (kpc),
# reference exposure and component seed. Distances follow GalModels.
FIELDS = {
    "m51": ("m51", 1550, 1340, 23.86, 91.9, 169, 24, 12, 1280, .15, 3.83, 51),
    "ngc5195": ("m51", 3346, 933, 23.96, 91.9, 91, 43, 4.8, 576, .32, 3.83, 5195),
    "m33": ("m33", 2054, 1666, 16.0, -90, 23, 53.84, 9, 1152, .115, 4.64, 33),
    "m31": ("m31", 2034, 1288, 82.44, -1.9, 38, 77.5, 31, 1344, .23, 3.76, 31),
    "lmc": ("large", 1674, 1313, 8.66, 89, 149.23, 25.86, 5.2, 960, .24, 4.68, 197),
    "smc": ("smc", 1410, 1310, 4.04, -178.1, 0, 0, 3.3, 896, .48, 5.80, 198),
}
SHA256 = {
    "m51": "7b13a932bcf54653c591d369e8d1c4cbdbeb693ecc468242facb239fde52e4c2",
    "m31": "b2f56235d2b2df514eba9d7840898e60e8006cdc4cd82412de30367456e811bb",
    "m33": "24b3d51ec8f2d1ad998bb5bb6f83111f251df0b64b21bcaafd1c2213a5d00853",
    "large": "d6bacfc86b9a525f3ab1971e06f80a545a88517ce3f4ecffd837c39073827f05",
    "smc": "4be56a40d18702568282d4912b7603d7be70f7c8c18b94ad45a695737c84d24d",
}


def ramp(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def observation(key, directory):
    name, cx, cy, width, north, pa, inc, radius, n, _, exposure, _ = FIELDS[key]
    path = directory / (name + ".jpg")
    if hashlib.sha256(path.read_bytes()).hexdigest() != SHA256[name]:
        raise ValueError(f"{path}: expected the unmodified publication crop")
    field = Image.open(path)
    # Fit in the sky tangent plane, where a spherical cluster subtends a circle.
    pitch = 2 * radius / n
    x = np.arange(n, dtype='f') - (n - 1) / 2
    m = round(n * np.cos(np.radians(inc)))
    y = np.arange(m, dtype='f') - (m - 1) / 2
    a = np.radians(north - pa)
    k = pitch * field.width / width
    u = cx + k * (x * np.sin(a) + y[:, None] * np.cos(a))
    v = cy + k * (-x * np.cos(a) + y[:, None] * np.sin(a))
    r = np.hypot(x * 2 / n, y[:, None] * 2 / m)
    power = 4 if name == "m51" or key == "m33" else 2
    border = ((2 * u / field.width - 1)**power + (2 * v / field.height - 1)**power)**(1/power)
    mask = ramp((1 - border) * 6) * ramp((1 - r) * 5)
    if key in ("lmc", "smc"):
        mask = ramp((1 - border) * 4.6) * ramp((1 - r) * 4.1)
    if key == "m33":
        mask *= ramp((1 - r) * 2.8)
    if key == "m51":
        # The outer arm stays luminous through the overlap with NGC 5195.
        arm = ramp((u - 2060) / 570) * ramp((1090 - v) / 390)
        mask *= 1 - (.91 - .89 * arm) * ramp((r - .64) / .205)
        mask = np.maximum(mask, arm * ramp((1.055 - r) * 8) * ramp((1 - border) * 9))
    if key in ("m51", "ngc5195"):
        companion = ramp((np.hypot(u - 3346, v - 933) - 395) / 165)
        if key == "m51":
            # A circular cut around the companion would leave a hole in the
            # arm when seen in isolation. Let the tidal extension taper along it.
            arm_end = ramp((3380 - u) / 740) * ramp((920 - v) / 450)
            mask *= np.maximum(ramp((np.hypot(u - 3346, v - 933) - 350) / 600), arm_end)
        else:
            mask *= 1 - companion
    if key == "smc":
        # The bright foreground globular 47 Tucanae is outside the SMC.
        mask *= ramp((np.hypot(u - 2171, v - 3803) - 212) / 140)
    if key == "m31":
        # Let the spheroid carry the unresolved nucleus. Deprojecting bulge
        # light as disc light would stretch it into a long bar at 77.5 degrees.
        mask *= .25 + .75 * ramp((np.hypot(x, y[:, None]) * pitch - .53) / 2.6)
        # M32 and M110 have separate profiles. Also reject the three
        # brightest foreground stars before inclination stretches them.
        for px, py, size in [(2048, 1553, 37), (2317, 999, 110),
                              (1154, 1433, 90), (2325, 1620, 46), (2724, 1879, 64)]:
            mask *= ramp(np.hypot(u - px, v - py) / size - .6)

    def band(channel):
        f = np.asarray(field.getchannel(channel), dtype='f')
        # Reject bright unresolved foreground stars without smearing nebulae.
        if name != "m51":
            f = np.minimum(f, nd.uniform_filter(f, 15) * 1.18 + 6)
        f = nd.gaussian_filter(f, max(.8, .4 * k))
        return nd.map_coordinates(f, [v, u], order=1, mode="nearest")

    # Invert the visible display response to fit positive, additive luminosities.
    rgb = np.stack([band(c) for c in "RGB"], axis=2) / 255
    # A foreground point source is much brighter than its local background.
    # Keep the colour of a compact line-emitting region when trimming its peak.
    level = rgb.mean(axis=2)
    floor = nd.gaussian_filter(nd.minimum_filter(nd.gaussian_filter(level, 1.1), 6), 2.)
    ceiling = floor * 1.62 + .04
    if key == "m33":
        ceiling = floor * 1.51 + .032
    rgb *= np.minimum(1., ceiling / np.maximum(level, .001))[:, :, None]
    rgb = np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055)**2.4)
    intensity = rgb @ np.array([.2126, .7152, .0722], dtype='f')
    flux = np.sinh(6.5 * intensity) / (2.2 * np.maximum(intensity, 1e-6))
    # Same normalization as GalaxyVisual.K / (4 pi) and SkyModel.STAR_FLUX.
    flux /= exposure * 2.2e-4 * .11695 * 1e-4
    target = rgb * flux[:, :, None]
    # Keep the diffuse population and its turbulent clouds in the model.
    smooth = nd.gaussian_filter(target, (n / 55, n / 55, 0))
    target = np.maximum(target - .12 * smooth, target * .15)
    if key == "ngc5195":
        # Compensate for the steep falloff of the bar behind its dust lane.
        target *= (1.09 + .46 * ramp((r - .085) / .23))[:, :, None]
    if key == "m31":
        target *= (1 + .32 * ramp((.32 - r) / .26))[:, :, None]
    if key == "m33":
        target *= (1 - .06 * ramp((.48 - r) / .23))[:, :, None]
    if key == "smc":
        target *= 1.24
    if key == "m51":
        # Partial compensation for extinction within the bright inner arms.
        target *= (1 + .29 * ramp((.53 - r) / .30))[:, :, None]
        target *= np.array([1., 1.026, 1.08], dtype='f')
    if key == "lmc":
        # The published wide field contains a diffuse sky pedestal as well
        # as the stellar disc. The model provides the old outer population.
        target = np.maximum(target - 8.0e5, .45 * target)
    return (target * mask[:, :, None]).astype('f'), pitch


def components(target, rng):
    """Fit nonnegative Gaussian mixtures, first the broad groups then their knots."""
    h, w = target.shape[:2]
    residual = target.reshape(-1, 3).copy()
    for sigma, fraction in ((7.8, .90), (3.6, .96), (1.65, 1.0), (.72, 1.0)):
        # A jittered triangular covering at the coarse scales, local maxima of
        # the residual at the finest. No fixed sampling grid is kept at runtime.
        light = np.max(residual, axis=1).reshape(h, w)
        if sigma > 1:
            step = 1.31 * sigma
            yy, xx = np.mgrid[0:h:step * .866, 0:w:step]
            xx[1::2] += step * .5
            centres = np.stack([yy.ravel(), xx.ravel()], axis=1)
            centres += rng.uniform(-.23, .23, centres.shape) * step
            centres = np.clip(centres, 0, [h - 1, w - 1])
            signal = nd.map_coordinates(nd.gaussian_filter(light, sigma), centres.T, order=1)
            centres = centres[signal > 8e4]
        else:
            peaks = (light > 7e5) & (nd.maximum_filter(light, 3) == light)
            centres = np.argwhere(peaks).astype(float)
            centres += rng.uniform(-.24, .24, centres.shape)
        # Sparse projection of the 3D kernels onto the detector. The integral
        # through a spherical Gaussian has the same transverse sigma.
        size = int(np.ceil(sigma * 3))
        offsets = np.arange(-size, size + 1)
        iy = np.floor(centres[:, 0]).astype(np.int32)
        ix = np.floor(centres[:, 1]).astype(np.int32)
        dy = (iy[:, None] + offsets - centres[:, 0, None]).astype('f')
        dx = (ix[:, None] + offsets - centres[:, 1, None]).astype('f')
        kernel = np.exp(-.5 / sigma**2 * (dy[:, :, None]**2 + dx[:, None, :]**2))
        index = ((iy[:, None, None] + offsets[None, :, None]) * w + ix[:, None, None] + offsets)
        valid = (index >= 0) & (index < h*w) & (np.abs(index % w - ix[:, None, None]) <= size)
        kernel[~valid] = 0
        stride = kernel.shape[1]**2
        A = csr_matrix((kernel.ravel(), np.clip(index.ravel(), 0, h*w-1).astype(np.int32),
                        np.arange(len(centres)+1, dtype=np.int32) * stride), shape=(len(centres), h*w))
        A.eliminate_zeros()
        norm = np.asarray(A.sum(axis=1))
        # Protect unresolved peaks from the broad components, which otherwise
        # spread all of a compact source's light over a whole association.
        limited = residual
        if sigma > 1:
            background = nd.minimum_filter(nd.gaussian_filter(light, sigma / 4), int(1.5 * sigma))
            limit = 1.27 * nd.gaussian_filter(background, sigma / 2) + 2e5
            limited = residual * np.minimum(1., limit / np.maximum(light, 1.)).reshape(-1, 1)
        aim = A @ limited
        weight = aim / norm * .4
        for _ in range(6):
            weight *= aim / np.maximum(A @ (A.T @ weight), 1)
        weight *= fraction
        residual = np.maximum(0, residual - A.T @ weight)
        keep = np.max(weight, axis=1) > 9e4
        yield centres[keep], sigma, weight[keep]


def catalogue(key, directory):
    inc, radius, _, thickness, _, seed = FIELDS[key][6:]
    rng = np.random.default_rng(seed)
    target, pitch = observation(key, directory)
    i = np.radians(inc)
    clouds = []
    # Neighbouring young clusters share the warp of their parent gas layer.
    warp = rng.standard_normal((24, 24))
    for centres, sigma, peak in components(target, rng):
        x = (centres[:, 1] - .5 * (target.shape[1] - 1)) * pitch
        z = (centres[:, 0] - .5 * (target.shape[0] - 1)) * pitch / np.cos(i)
        w = nd.map_coordinates(warp, [(z / radius + 1) * 11, (x / radius + 1) * 11], order=1)
        # Along a nearly edge-on line of sight several associations can
        # overlap. Distribute the broad groups through the stellar layer.
        if key == "m31" and sigma > 1:
            x, z, w = (np.repeat(a, 3) for a in (x, z, w))
            peak = np.repeat(peak / 3, 3, axis=0)
        scale = min(1., .23 + .096 * sigma)
        y = thickness * (.44 * w + scale * rng.normal(size=x.shape))
        if key == "smc":
            y += .35 * (.66 * x - .75 * z)
        # The measured position fixes two coordinates. A depth draw moves the
        # cluster along the observed ray, preserving both transverse coordinates.
        z += y * np.tan(i)
        if key == "m31":
            # Pull young associations toward the HELGA rings within the depth
            # uncertainty. Moving along the ray preserves the observed position.
            for ring in (10.5, 15.5):
                r = np.hypot(x, z)
                shift = (ring - r) * np.exp(-.5 * ((ring - r) / 1.35)**2) * z / np.maximum(r, .01)
                z += shift * .62
                y += shift * .62 / np.tan(i)
        size = sigma * pitch
        light = peak * (2 * np.pi * size**2)
        # Godot MultiMesh 3x4 transforms and integrated stellar RGB plus sigma.
        data = np.zeros((len(x), 16), dtype='<f4')
        data[:, [0, 5, 10]] = 1
        data[:, 3], data[:, 7], data[:, 11] = x, y, z
        data[:, 12:15] = light
        data[:, 15] = size
        clouds.append(data)
    result = np.concatenate(clouds)
    if not np.all(np.isfinite(result)) or not np.all(result[:, 12:] >= 0):
        raise ValueError(f"{key}: invalid component")
    return struct.pack("<4sI", b"GC01", len(result)) + zlib.compress(result.tobytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", type=Path)
    parser.add_argument("--only", choices=list(FIELDS))
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "assets/galaxy")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    for galaxy in ([args.only] if args.only else FIELDS):
        data = catalogue(galaxy, args.sources)
        path = args.out / (galaxy + "_clusters.bin")
        path.write_bytes(data)
        print(galaxy, struct.unpack_from("<I", data, 4)[0], "components", len(data), "bytes", flush=True)

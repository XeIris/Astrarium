#!/usr/bin/env python3
"""Extract disc-plane contrast and colour indices from optical surveys.

Run with the directory of source JPEGs listed in THIRD_PARTY.md.
Requires numpy, scipy and Pillow. The maps contain no surface brightness scale.
"""
import argparse
import hashlib
import struct
import zlib
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

# File, nucleus (px), field width (kpc), north clockwise from up, PA, inclination,
# model half-width (kpc), grid size. See docs/physics/galaxies.md for registration.
FIELDS = {
    "m51": ("m51", 1550, 1340, 23.86, 91.9, 169, 24, 12, 1536),
    "ngc5195": ("m51", 3346, 933, 23.96, 91.9, 91, 43, 6.2, 640),
    "m33": ("m33", 2054, 1666, 16.0, -90, 23, 53.84, 9, 1024),
    "m31": ("m31", 2034, 1288, 82.44, -1.9, 38, 77.5, 31, 1024),
    "lmc": ("large", 1674, 1313, 8.66, 89, 149.23, 25.86, 5.2, 1024),
    "smc": ("smc", 1410, 1310, 4.04, -178.1, 0, 0, 3.3, 768),
}
SHA256 = {
    "m51": "7b13a932bcf54653c591d369e8d1c4cbdbeb693ecc468242facb239fde52e4c2",
    "m31": "b2f56235d2b2df514eba9d7840898e60e8006cdc4cd82412de30367456e811bb",
    "m33": "24b3d51ec8f2d1ad998bb5bb6f83111f251df0b64b21bcaafd1c2213a5d00853",
    "large": "d6bacfc86b9a525f3ab1971e06f80a545a88517ce3f4ecffd837c39073827f05",
    "smc": "4be56a40d18702568282d4912b7603d7be70f7c8c18b94ad45a695737c84d24d",
}


def measure(key, directory):
    name, cx, cy, width, north, pa, inc, half, n = FIELDS[key]
    src = directory / (name + ".jpg")
    if hashlib.sha256(src.read_bytes()).hexdigest() != SHA256[name]:
        raise ValueError(f"{src}: expected the publication size and crop in THIRD_PARTY.md")
    field = Image.open(src)
    x = ((np.arange(n, dtype=np.float32) + .5) / n * 2 - 1)[None, :]
    z = x.T
    a = np.radians(north - pa)
    across = z * np.cos(np.radians(inc))
    k = half * field.width / width
    u = cx + k * (x * np.sin(a) + across * np.cos(a))
    v = cy + k * (-x * np.cos(a) + across * np.sin(a))
    radius = np.hypot(x, z)
    # Feather over an ellipse inside the usable field. A rectangular crop remains
    # visible against the smooth halo even when its boundary is blurred.
    border = np.hypot(2 * u / field.width - 1, 2 * v / field.height - 1)
    weight = np.clip((1 - border) * 3, 0, 1) * np.clip((1 - radius) * 3, 0, 1)
    if key in ("m51", "ngc5195"):
        # The tidal bridge extends into one corner of the ACS mosaic.
        border = ((2 * u / field.width - 1)**4 + (2 * v / field.height - 1)**4)**.25
        weight = np.clip((1 - border) * 6, 0, 1) * np.clip((1 - radius) * 4, 0, 1)
    if key == "m51":
        # The companion has its own volume, behind the spiral.
        weight *= np.clip((np.hypot(u - 3346, v - 933) - 315) / 150, 0, 1)
    def sample(band):
        f = np.asarray(field.getchannel(band), np.float32)
        if key == "m31":
            # The satellites have their own profiles. Interpolate the background
            # across them in image space before stretching the inclined disc.
            for cx0, cy0, size in [(2048, 1553, 37), (2317, 999, 110)]:
                cut = slice(-2 * size, 2 * size + 1)
                yy, xx = np.mgrid[cut, cut]
                area = np.s_[cy0 - 2*size:cy0 + 2*size + 1, cx0 - 2*size:cx0 + 2*size + 1]
                keep = np.clip((np.hypot(xx, yy) / size - .8) * 2, 0, 1)
                local = nd.gaussian_filter(f[area] * keep, size / 2)
                background = local / nd.gaussian_filter(keep, size / 2)
                f[area] = f[area] * keep + background * (1 - keep)
        # Limit foreground stars before deprojection stretches them along the minor axis.
        if key != "m51" and key != "ngc5195":
            f = np.minimum(f, nd.uniform_filter(f, 13) * 1.25 + 6)
        f = nd.gaussian_filter(f, max(.85, .45 * k * 2 / n))
        return nd.map_coordinates(f, [v, u], order=1, mode="nearest")

    r, g, b = [sample(c) for c in "RGB"]
    brightness = (.213 * r + .715 * g + .072 * b) + 10
    ring = (radius * 128).astype(int)

    def mean(values):
        den = np.bincount(ring.ravel(), weights=weight.ravel())
        num = np.bincount(ring.ravel(), weights=(values * weight).ravel())
        return (nd.gaussian_filter1d(num, 2) / np.maximum(nd.gaussian_filter1d(den, 2), 1))[ring]

    # Remove the unknown radial stretch. Keep local contrast on scales below an arm width.
    contrast = np.log2(brightness / np.maximum(mean(brightness), 1))
    contrast += .5 * (contrast - nd.gaussian_filter(contrast, n / 90))
    blue = np.log2((b + 18) / (r + 18))
    # Red above the local continuum is a proxy for nebulae, not calibrated H-alpha.
    excess = r - g - .32 * (r - b)
    line = np.clip((excess - nd.gaussian_filter(excess, n / 50) - 5) / 55, 0, 1)
    weight = weight * weight * (3 - 2 * weight)
    # Extend the irregular clouds statistically beyond the survey, avoiding a
    # hard transition to a smooth spheroid. Fixed seed, spatially correlated.
    if key in ("smc", "lmc"):
        rng = np.random.default_rng(1729)
        fluctuations = np.zeros_like(x + z)
        for sigma in (1, 3, 9, 27):
            noise = nd.gaussian_filter(rng.standard_normal((n, n)), sigma)
            fluctuations += noise * (.16 / noise.std())
        contrast = contrast * weight + (1 - weight) * (fluctuations - .95 * radius - .25)
        blue = blue * weight + (1 - weight) * .20
        line *= weight
        weight = np.clip((1 - radius) * 3, 0, 1)
        if key == "smc":
            # A diffuse envelope along the bar.
            major = .79 * x - .61 * z
            minor = .61 * x + .79 * z
            contrast -= np.minimum(1.5, 10 * minor**2 + 1.7 * major**2) * .65
    else:
        # Channels outside the footprint are neutral even in the last mip.
        contrast *= np.minimum(1, weight * 6)
        line *= np.minimum(1, weight * 6)
        blue *= np.minimum(1, weight * 6)
    if key == "ngc5195":
        # Recover the silhouette of the foreground arm over the old stellar halo.
        contrast = 1.45 * contrast + .36 - .88 * np.minimum(1, radius * 1.8)
    data = np.stack([.5 + contrast / 5, .5 + blue / 3, line, weight], axis=-1)
    return struct.pack("<If", n, half) + zlib.compress(np.rint(np.clip(data, 0, 1) * 255).astype('u1').tobytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", type=Path)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[1] / "assets/galaxy")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    for galaxy in FIELDS:
        target = args.out / f"{galaxy}.bin"
        target.write_bytes(measure(galaxy, args.sources))
        print(target, target.stat().st_size)

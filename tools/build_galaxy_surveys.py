#!/usr/bin/env python3
"""Build the Milky Way, Sombrero and M87 volumes. Inputs and credits in THIRD_PARTY.md."""
import argparse
import hashlib
import struct
import zlib
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from astropy.io import fits
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.optimize import nnls

HASHES = {
    "clcfa.tsv": "ea4d1bc48c6c5758c322bcf2e319b4d3f7f68674960d5c91882123d64b6b6548",
    "gccfa.tsv": "408a240c9363d761b815be857dd1cb8214fb6913997246db5f23705cc8fe3d80",
    "cepheids.dat": "d5a9890d5d7f922cd7c6f58fb3d9bf95254a81535ccbb49c5817041830ad39dc",
    "W1.fits": "49b1fc9893ef083a9feda6b1ab3c1eb2d936db92ff042ba4f05f61468686c93f",
    "W3.fits": "5101eba604c2109355c9123d75c4979621f38cd93cd454d86a180417fdebbc77",
    "jet.jpg": "f2fe1a038220cd8f22fbc0b3c61d64d9fb102b5fa105f62e2c6f79fad7d485cb",
}


def verify(path):
    data = path.read_bytes()
    if path.suffix == ".tsv":
        # VizieR headers include a different request timestamp on each download.
        data = b"".join(l for l in data.splitlines(True) if l.strip() and not l.startswith(b"#"))
    if hashlib.sha256(data).hexdigest() != HASHES[path.name]:
        raise ValueError(f"Unexpected survey input {path}")
    return data


def vizier(path, columns):
    rows = verify(path).decode().splitlines()
    names = rows[0].split("\t")
    ids = [names.index(key) for key in columns.split()]
    return np.array([[float(r[i]) for i in ids] for r in (s.split("\t") for s in rows[3:])]).T


def pack(path, header, a):
    if not np.isfinite(a).all():
        raise ValueError(f"Non-finite values in {path}")
    path.write_bytes(header + zlib.compress(a.tobytes(), 9))
    print(path.name, a.shape, path.stat().st_size, "bytes")


def groups(out, key, p, rgb, sigma):
    # GC01 is a Godot 3x4 transform followed by INSTANCE_CUSTOM.
    a = np.zeros((len(p), 16), "<f4")
    a[:, [0, 5, 10]] = 1
    a[:, 3:12:4], a[:, 12:15], a[:, 15] = p, rgb, sigma
    if np.any(sigma <= 0) or np.any(rgb < 0) or np.any(rgb.sum(axis=1) <= 0):
        raise ValueError(key)
    pack(out / f"{key}_clusters.bin", struct.pack("<4sI", b"GC01", len(p)), a)


def dust(out, key, radius, density):
    ny, nz, nx = density.shape
    if nx != nz or ny != 24 or not np.isfinite(density).all():
        raise ValueError(key)
    a = np.rint(255 * np.sqrt(np.clip(density / 16, 0, 1))).astype("u1")
    pack(out / f"{key}_dust.bin", struct.pack("<4sIIf", b"GD01", nx, ny, radius), a)


def galactic(lon, lat, d):
    l, b = np.deg2rad([lon, lat])
    return np.column_stack((d * np.cos(b) * np.cos(l) - 8, 0.0208 + d * np.sin(b), -d * np.cos(b) * np.sin(l)))


def milky_way(src, out):
    rng = np.random.default_rng(83457)
    l, b, far, dn, df, rn, rf, mn, mf = vizier(
        src / "clcfa.tsv", "GLON GLAT INF Dnear Dfar Rnear Rfar Mnear Mfar")
    # The CO distances use R0 = 8.5 kpc. Keep angular positions in the 8 kpc scene.
    scale = 8 / 8.5
    d = np.where(far, df, dn) * scale
    radius = np.where(far, rf, rn) * scale / 1000
    mass = np.where(far, mf, mn) * scale**2
    p = galactic(l, b, d)
    # Mass per voxel in four size classes, convolved in kpc. A softer envelope
    # spreads the uncertain kinematic distances without erasing the dense cores.
    shape = (24, 512, 512)
    size = np.array([1, 36, 36])
    field = np.zeros(shape)
    bins = np.digitize(radius, [0.03, 0.065, 0.12])
    for i, width in enumerate([0.036, 0.060, 0.093, 0.155]):
        hit = bins == i
        grid = np.histogramdd(p[hit][:, [1, 2, 0]], shape, np.column_stack((-size, size)) / 2,
                              weights=mass[hit])[0]
        field += gaussian_filter(grid, width * np.array(shape) / size, mode="constant")
    density = (0.60 * field + 0.40 * gaussian_filter(field, (1.2, 3.4, 3.4))) / np.prod(size / shape)
    dust(out, "milky_way", 18, 16 * (1 - np.exp(-density / 2.6e8)))

    verify(src / "cepheids.dat")
    l, b, pc, err, age = np.loadtxt(src / "cepheids.dat", usecols=(2, 3, 4, 5, 6), unpack=True)
    ok = (pc > 0) & (err < 0.15 * pc) & (age > 0)
    ceph = galactic(l[ok], b[ok], pc[ok] / 1000)
    print("CO clouds", len(p), "Cepheid tracers", len(ceph))
    # Selection favours the Sun's vicinity. Use clusters of young light around
    # the tracers, never interpret a non-detection as an empty spiral arm.
    seeds = np.vstack((p, ceph))
    r = np.hypot(seeds[:, 0], seeds[:, 2])
    w = np.r_[(mass / 1e5)**0.72, 3.0 * np.exp(-age[ok] / 150)]
    w *= np.clip((r - 2) / 3, 0, 1) * np.clip((18 - r) / 3, 0, 1)
    w *= np.clip((r / 7)**1.2, 0.4, 3)
    solar = np.hypot(seeds[:, 0] + 8, seeds[:, 2])
    w *= np.clip((solar / 9)**1.1, 0.25, 1.4)
    n = 46000
    idx = rng.choice(len(w), n, p=w / w.sum())
    spread = np.r_[radius + 0.055, np.clip(err[ok] / 2500, 0.1, 0.45)][idx]
    pos = seeds[idx] + rng.normal(size=(n, 3)) * spread[:, None] * [1, 0.43, 1]
    sigma = np.exp(rng.uniform(np.log(0.009), np.log(0.085), n))
    power = 6.0e4 * (sigma / 0.036)**1.25 * np.exp(rng.normal(-0.35, 0.75, n))
    hii = (idx < len(p)) & (rng.random(n) < 0.105)
    rgb = np.where(hii[:, None], [2.55, 0.48, 0.56], [0.68, 1.04, 1.87])
    groups(out, "milky_way", pos, power[:, None] * rgb, sigma)


def sombrero(src, out):
    rng = np.random.default_rng(42407)
    for band in ("W1.fits", "W3.fits"):
        verify(src / band)
    w1, h = fits.getdata(src / "W1.fits", header=True)
    w3 = fits.getdata(src / "W3.fits")
    px = np.deg2rad(h["CD2_2"]) * 9550
    cy, cx = h["CRPIX2"] - 1, h["CRPIX1"] - 1
    y, x = np.indices(w1.shape)
    x, y = (x - cx) * px, (y - cy) * px
    # Learn the stellar continuum from above and below the lane, then fit
    # the direction of the line of nodes outside the nuclear point source.
    off = (abs(y) > 1.5) & (abs(y) < 3) & (abs(x) < 5)
    residual = np.maximum(w3 - w1 * np.median(w3[off] / w1[off]), 0)
    ring = residual * ((abs(x) < 10) & (abs(y) < 1.6) & (abs(x) > 3))
    angle = np.arctan(np.sum(x * y * ring) / np.sum(x * x * ring))
    print("W3 slope", np.rad2deg(angle), "deg")
    axis = (np.arange(384) + 0.5) / 16 - 12
    x, z = np.meshgrid(axis, axis)
    y = -z * np.cos(np.deg2rad(84))
    c, s = np.cos(angle), np.sin(angle)
    uv = [cy + (x * s + y * c) / px, cx + (x * c - y * s) / px]
    ir = map_coordinates(residual, uv, order=1)
    # The beam is strongly stretched across the minor axis. Retain the
    # measured radial ring widths instead of interpreting blur as dust.
    r = np.hypot(x, z)
    ir *= np.clip((r - 3) / 2, 0, 1) * np.clip((10.4 - r) / 1.3, 0, 1)
    ir /= np.percentile(ir[ir > 0], 95)
    height = ((np.arange(24) + 0.5) / 200 - 0.06)[:, None, None]
    dust(out, "m104", 12, 10 * ir / np.cosh(height / 0.010)**2)
    n = 18500
    idx = rng.choice(ir.size, n, p=ir.ravel() / ir.sum())
    p = np.column_stack((x.flat[idx], np.zeros(n), z.flat[idx]))
    p += rng.normal(size=(n, 3)) * [0.045, 0.055, 0.070]
    sigma = rng.uniform(0.009, 0.056, n)
    rgb = rng.uniform(0.5, 1.5, (n, 1)) * [0.87, 1.0, 1.34]
    groups(out, "m104", p, 0.9e5 * rgb * (sigma[:, None] / 0.03)**1.3, sigma)

    # Prugniel-Simien 3D approximation to the projected GC fit of Kang et al.
    index, re = 2.70, 9550 * np.deg2rad(7.59 / 60)
    slope = 1 - 0.6097 / index + 0.05463 / index**2
    radii = re * (rng.gamma((3 - slope) * index, size=2000) / (2 * index - 1/3))**index
    dirs = rng.normal(size=(len(radii), 3))
    pos = dirs * (radii / np.linalg.norm(dirs, axis=1))[:, None]
    mv = rng.normal(-7.4, 1.2, len(pos)).clip(-11, -3)
    globulars(out, "m104", pos, mv, rng.random(len(pos)))


def globulars(out, key, pos, mv, blue):
    rgb = np.array([1.36, 0.95, 0.65]) + blue[:, None] * [-0.62, 0.02, 0.8]
    a = np.column_stack((pos, rgb, 10**(0.4 * (4.83 - mv)))).astype("<f4")
    pack(out / f"{key}_halo.bin", struct.pack("<4sI", b"GH01", len(a)), a)


def virgo(src, out):
    rng = np.random.default_rng(455820)
    ra, dec, g, i, red, blue = vizier(src / "gccfa.tsv", "RAJ2000 DEJ2000 gmag imag p(red) p(blue)")
    distance = 17220
    lon = np.deg2rad(ra - 187.7059308)
    dec, d0 = np.deg2rad(dec), np.deg2rad(12.39112326)
    x = -distance * np.cos(dec) * np.sin(lon)
    y = distance * (np.sin(dec) * np.cos(d0) - np.cos(dec) * np.sin(d0) * np.cos(lon))
    r = np.hypot(x, y)
    keep = (red + blue >= 0.8) & (r < 320)
    r = r[keep]
    # A spherical Gaussian projects to a Rayleigh radius distribution.
    # Fit counts in annuli and draw depth conditional on each measured radius.
    edges = np.r_[0, np.geomspace(2, 320, 48)]
    widths = np.geomspace(1.6, 200, 14)
    profile = np.exp(-0.5 * (edges[:, None] / widths)**2)
    counts = np.histogram(r, edges)[0]
    mix = nnls(-np.diff(profile, axis=0), counts)[0]
    weights = np.exp(-0.5 * (r[:, None] / widths)**2) * mix / widths**2
    cdf = weights.cumsum(axis=1)
    component = (cdf < rng.random((len(r), 1)) * cdf[:, -1:]).sum(axis=1)
    z = widths[component] * rng.standard_normal(len(r))
    # The short-exposure Hubble orientation is north up, west right.
    c, s = np.cos(1.2), np.sin(1.2)
    pos = np.column_stack((x[keep], s*y[keep] + c*z, -c*y[keep] + s*z))
    mv = g[keep] - 0.42 * (g[keep] - i[keep]) - 5 * np.log10(distance * 100)
    colour = blue[keep] / (red[keep] + blue[keep])
    print("M87 selected candidates", len(pos))
    # Populate the faint end of the existing 13,000-cluster halo statistically.
    n = 13000 - len(pos)
    faint = rng.normal(size=(n, 3)) * rng.choice(widths, (n, 1), p=mix / mix.sum())
    globulars(out, "m87", np.vstack((pos, faint)), np.r_[mv, rng.normal(-6.6, 0.8, n)],
              np.r_[colour, rng.choice(colour, n)])
    jet(src, out)


def jet(src, out):
    verify(src / "jet.jpg")
    a = np.array(Image.open(src / "jet.jpg"), dtype=float)
    # heic2411b spans 1.55 arcmin. Measure the ridge and its transverse
    # substructure in westward cuts. Off-jet strips estimate the local halo.
    px = 17220 * np.deg2rad(1.55 / 60) / a.shape[1]
    u = np.arange(6, 343)
    v = np.arange(-44, 45)[:, None]
    mid = np.minimum(np.rint(0.385 * u), 101).astype(int)
    strip = a[513 - mid - v, 609 + u]
    bg = np.median(strip[abs(v[:, 0]) > 35], axis=0)
    excess = np.maximum(strip[:, :, 2] - bg[:, 2] - 7, 0)
    weight = excess * np.clip((strip[:, :, 2] - strip[:, :, 0] + 12) / 40, 0, 1)
    width = np.minimum(4 + 0.092 * u, 25)
    weight *= abs(v) <= width
    form = gaussian_filter(weight, (1.0, 0.6))
    # Sample a bundle of finite emitters with an inclined axis and
    # transverse depth dispersion. The display colours are not fluxes.
    rng = np.random.default_rng(2411)
    n = 24
    cdf = np.cumsum(form + 1e-6, axis=0)
    j = np.stack([(cdf < t * cdf[-1]).sum(axis=0) for t in (np.arange(n) + 0.5) / n])
    x = np.broadcast_to(u, j.shape) + rng.uniform(-0.5, 0.5, j.shape)
    y = mid + v[:, 0][j]
    z = x * np.hypot(1, 0.385) / np.tan(np.deg2rad(17)) + rng.normal(size=j.shape) * width / 3
    c, s = np.cos(1.2), np.sin(1.2)
    p = px * np.stack([x, s*y + c*z, -c*y + s*z], axis=2)
    sigma = px * np.broadcast_to(np.clip(width * 0.065, 0.68, 1.30), j.shape)
    peak = form[j, np.arange(len(u))]
    rgb = np.array([0.23, 0.57, 1.68]) + np.clip((peak - 145) / 100, 0, 1)[..., None] * [1.55, 1.27, 0.1]
    power = 1.1e9 * px**2 * (form.sum(axis=0) / (n * 160)) * (0.035 + (peak / 153)**2.7)
    power *= 1 + 6.5 * np.clip((152 - u) / 76, 0, 1)
    power *= np.clip((350 - u) / 74, 0, 1) * (1 + 3 * np.clip((u - 278) / 35, 0, 1))
    ok = power > 1
    groups(out, "m87", p[ok], (power[..., None] * rgb)[ok], sigma[ok])


if __name__ == "__main__":
    models = {"milky_way": milky_way, "m104": sombrero, "m87": virgo}
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sources", type=Path)
    parser.add_argument("--out", type=Path, default=Path("assets/galaxy"))
    parser.add_argument("--only", choices=models)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    # Keep the installed models intact if a later input or fit fails.
    with TemporaryDirectory(dir=args.out, prefix=".survey-") as tmp:
        staged = Path(tmp)
        for name, build in models.items():
            if args.only is None or args.only == name:
                build(args.sources, staged)
        for asset in staged.glob("*.bin"):
            asset.replace(args.out / asset.name)

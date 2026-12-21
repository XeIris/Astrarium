#!/usr/bin/env python3
"""Validate a Godot --export-pack ZIP without relying on the source checkout."""
import re
import struct
import sys
import zlib
from pathlib import Path
from zipfile import BadZipFile, ZipFile


# An include wildcard cannot tell us which models were absent at export time.
PHOTO_ASSETS = {
    "clusters": ("milky_way", "m31", "m33", "m51", "ngc5195", "lmc", "smc", "m104", "m87"),
    "dust": ("milky_way", "m31", "m33", "m51", "lmc", "smc", "m104"),
    "halo": ("m104", "m87"),
}


def valid_photo_asset(data: bytes, galaxy: str, component: str) -> bool:
    """Check the header and compressed payload against the runtime record sizes."""
    if len(data) < 8:
        return False
    tag, n = struct.unpack_from("<4sI", data)
    if component == "dust":
        if tag != b"GD01" or len(data) < 16:
            return False
        layers, radius = struct.unpack_from("<If", data, 8)
        max_side, depth = (128, 96) if galaxy in ("lmc", "smc") else (512, 24)
        if not 0 < n <= max_side or layers != depth or not 0 < radius < float("inf"):
            return False
        size, payload = n * n * layers, data[16:]
    elif component == "halo":
        if tag != b"GH01" or n != (13000 if galaxy == "m87" else 2000):
            return False
        size, payload = n * 28, data[8:]
    else:
        if tag != b"GC01" or not 0 < n <= 500000:
            return False
        size, payload = n * 64, data[8:]
    stream = zlib.decompressobj()
    try:
        return len(stream.decompress(payload, size + 1)) == size and stream.eof and not stream.unused_data
    except zlib.error:
        return False


def check(path: Path) -> int:
    failures = []
    with ZipFile(path) as archive:
        names = set(archive.namelist())
        for name in sorted(names):
            if name.startswith(("tools/", "web/", "model_sources/", "docs/", "build/")):
                failures.append(f"development resource: {name}")
            if name.endswith((".import", ".remap")):
                text = archive.read(name).decode("utf-8").rstrip("\0")
                for target in re.findall(r'^path="res://([^"\n]+)"', text, re.MULTILINE):
                    if target not in names:
                        failures.append(f"missing remapped resource: {name} -> {target}")
        for name in ("project.binary", "main.tscn.remap", "main.gd.remap",
                     ".godot/global_script_class_cache.cfg", "native/astrarium_native.gdextension"):
            if name not in names:
                failures.append(f"missing boot resource: {name}")
        # Read as plain files at runtime, so only the include filter puts them in the pack.
        for site in ("jodrell", "maunakea", "paranal"):
            if f"assets/sites/{site}.terrain" not in names:
                failures.append(f"missing site terrain: assets/sites/{site}.terrain")
        if "assets/sky/neighbourhood.bin" not in names:
            failures.append("missing the stars around the Sun: assets/sky/neighbourhood.bin")
        for dust in ("local_dust.bin", "local_dust_grid.bin"):
            if f"assets/galaxy/{dust}" not in names:
                failures.append(f"missing the measured dust around the Sun: assets/galaxy/{dust}")
        for component, galaxies in PHOTO_ASSETS.items():
            for galaxy in galaxies:
                name = f"assets/galaxy/{galaxy}_{component}.bin"
                if name not in names:
                    failures.append(f"missing galaxy Photo asset: {name}")
                elif not valid_photo_asset(archive.read(name), galaxy, component):
                    failures.append(f"invalid galaxy Photo asset: {name}")
        for world in ("earth", "mars", "moon"):
            if f"assets/planet-relief/{world}.elev" not in names:
                failures.append(f"missing measured relief: assets/planet-relief/{world}.elev")
    for failure in failures:
        print(f"EXPORTCHECK FAIL {failure}", file=sys.stderr)
    print(f"EXPORTCHECK {'FAIL' if failures else 'PASS'}: {len(names)} entries, "
          f"{path.stat().st_size} bytes, {len(failures)} failures")
    return bool(failures)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: python3 tools/exportcheck.py /absolute/path/game.zip")
    try:
        sys.exit(check(Path(sys.argv[1])))
    except (OSError, ValueError, BadZipFile) as error:
        sys.exit(f"EXPORTCHECK FAIL: {error}")

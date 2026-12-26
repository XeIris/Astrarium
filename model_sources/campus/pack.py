"""Turn the makers' PNGs into the WebP the game keeps, with their import settings."""
import pathlib, sys
from PIL import Image

SETTINGS = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=true
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=1
detect_3d/compress_to=0
"""

def main(src, dst):
    for png in sorted(pathlib.Path(src).glob("*.png")):
        out = pathlib.Path(dst)/(png.stem+".webp")
        Image.open(png).save(out, quality=90 if png.stem.endswith("_a") else 94, method=6)
        settings = out.with_suffix(".webp.import")
        if not settings.exists(): settings.write_text(SETTINGS)
        print("PACKED", out.name, out.stat().st_size//1024, "KB")

if __name__ == "__main__": main(*sys.argv[1:3])

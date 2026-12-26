"""Put the towns' tiles and rooms, sixteen to a sheet, and their lettering where the game reads them: town_pack.py SRC DST"""
import io, os, pathlib, re, sys
from PIL import Image

HERE = pathlib.Path(__file__).parent
def listed(name, path): return re.findall(r'"(\w+)"', re.search(name+r" = \[(.*?)\]" if name == "LAYERS" else r"ORDER = \{\}, \[(.*?)\]", (HERE/path).read_text(), re.S).group(1))

ARRAY = """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[params]

compress/mode=2
compress/high_quality=true
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=4
slices/vertical=4
"""

def main(src, dst):
    src, dst = pathlib.Path(src), pathlib.Path(dst)
    for out, names in {"town_tiles": [n+"_a" for n in listed("LAYERS", "town.py")], "town_relief": [n+"_n" for n in listed("LAYERS", "town.py")], "town_rooms": ["room_"+n for n in listed("ORDER", "town_rooms.py")]}.items():
        files = [src/(n+".png") for n in names]
        if not all(f.exists() for f in files): print("PACKED nothing for", out, [f.stem for f in files if not f.exists()][:3]); continue
        n = Image.open(files[0]).width; sheet = Image.new("RGB", (4*n, 4*n))
        for k, f in enumerate(files): sheet.paste(Image.open(f).convert("RGB"), ((k % 4)*n, (k//4)*n))
        save(sheet, dst/(out+".webp"), 94 if out == "town_relief" else 88, ARRAY)
    if (src/"town_signs.png").exists():
        from pack import SETTINGS
        save(Image.open(src/"town_signs.png").convert("RGB"), dst/"town_signs.webp", 88, SETTINGS)

def save(image, out, quality, settings):
    # Put in place whole, and only if it is another picture: an editor that is open reads it at once, and keeps a half of one as broken.
    held = io.BytesIO(); image.save(held, "WEBP", quality=quality, method=6); told = out.with_suffix(".webp.import")
    if out.exists() and out.read_bytes() == held.getvalue(): return print("PACKED", out.name, "as it was")
    part = out.with_name(out.name+".part"); part.write_bytes(held.getvalue()); os.replace(part, out)
    if not told.exists(): told.write_text(settings)
    print("PACKED", out.name, out.stat().st_size//1024, "KB")

main(*sys.argv[1:3])

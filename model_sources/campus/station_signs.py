"""The station's lettering, one sheet for every sign: python3 model_sources/campus/station_signs.py

Each sign is a rectangle of the sheet; Station.FINISHES says which one a finish shows (`cut`, in
pixels) and where on its model (`on`, in metres). What changes is on a screen instead (screens.gd).
"""
import math, pathlib
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT/"assets/campus/surface/hall_signs.webp"
W, H, S = 1200, 640, 2
INK, PAPER = (38, 43, 52), (226, 222, 213)
FACES = ("/System/Library/Fonts/Avenir.ttc", "/System/Library/Fonts/Avenir Next.ttc")

sheet = Image.new("RGB", (W*S, H*S), INK); d = ImageDraw.Draw(sheet)

def face(size, weight="Medium"):
    for path in FACES:
        for i in range(12):
            try: f = ImageFont.truetype(path, size*S, index=i)
            except OSError: break
            if f.getname()[1] == weight: return f
    return ImageFont.load_default(size*S)

def box(x, y, w, h, fill, r=0): d.rounded_rectangle((x*S, y*S, (x+w)*S-1, (y+h)*S-1), r*S, fill)
def text(x, y, s, size, fill, weight="Medium", anchor="lm"): d.text((x*S, y*S), s, fill, face(size, weight), anchor)
def line(pts, fill, w): d.line([(x*S, y*S) for x, y in pts], fill, int(w*S), "curve")
def dot(x, y, r, fill): d.ellipse(((x-r)*S, (y-r)*S, (x+r)*S, (y+r)*S), fill)
def arrow(x, y, r, way, fill):
    """An arrow round (x, y): `way` in degrees, 0 to the right, 90 up."""
    c, s = math.cos(math.radians(way)), -math.sin(math.radians(way)); p = lambda a, b: (x+(a*c+b*s)*r, y+(a*s-b*c)*r)
    line([p(-1, 0), p(.9, 0)], fill, r*.26); line([p(.15, .8), p(.95, 0), p(.15, -.8)], fill, r*.26)

# The hanging signs' two faces.
box(0, 0, 900, 146, INK); arrow(70, 73, 34, 90, PAPER); text(140, 74, "Trains", 62, PAPER, "Medium"); box(390, 20, 3, 106, (86, 92, 102)); text(425, 74, "Doors 1 and 2", 44, PAPER, "Medium")
box(0, 152, 900, 146, INK); arrow(70, 225, 34, 90, PAPER); text(140, 226, "Way out", 62, PAPER, "Medium")

# Door numbers, the help point, and the bins, whose labels lie as far apart as their mouths do.
for y, n in ((430, "1"), (530, "2")):
    box(0, y, 516, 90, INK); text(258, y+45, n, 78, PAPER, "Heavy", "mm")
    for x in (30, 330): box(x, y+41, 156, 7, (255, 250, 236))
box(1000, 0, 176, 400, (36, 78, 128)); dot(1088, 80, 56, PAPER); text(1088, 80, "i", 84, (36, 78, 128), "Black", "mm"); text(1088, 182, "Help", 50, PAPER, "Heavy", "mm")
for k, s in enumerate(("Press to talk", "to the", "station desk")): text(1088, 250+30*k, s, 23, PAPER, "Medium", "mm")
for x, name, tint in ((0, "Paper", (58, 92, 122)), (335, "Bottles, cans", (74, 104, 74)), (670, "Waste", (62, 64, 68))): box(x, 310, 256, 110, tint); text(x+128, 366, name, 32, PAPER, "Heavy", "mm")

sheet.resize((W, H), Image.LANCZOS).save(OUT, quality=92, method=6)
settings = OUT.with_suffix(".webp.import")
if not settings.exists():
    settings.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\n'
        'mipmaps/generate=true\nmipmaps/limit=-1\ndetect_3d/compress_to=0\n')
print("SIGNS", OUT, OUT.stat().st_size//1024, "KB")

"""The station's lettering, one sheet for every sign: python3 model_sources/campus/station_signs.py

Each sign is a rectangle of the sheet; Station.FINISHES says which one a finish shows (`cut`, in
pixels) and where on its model (`on`, in metres). The island on the map is Crescent's own coast.
"""
import math, pathlib, re
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT/"assets/campus/surface/hall_signs.webp"
W, H, S = 2048, 1024, 2
INK, PAPER, ORANGE, SEA, LAND = (38, 43, 52), (226, 222, 213), (184, 82, 31), (172, 190, 197), (205, 198, 178)
NIGHT, GLOW, DIM = (12, 14, 18), (255, 196, 120), (150, 120, 80)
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

def island(x0, y0, w, h):
    """The Crescent with its line, east to the right, from the coast and corners in crescent.gd."""
    src = (ROOT/"sim/expedition/crescent.gd").read_text(); num = lambda s: [float(v) for v in re.findall(r"-?(?:\d+\.?\d*|\.\d+)", s)]
    coasts = [num(b) for b in re.findall(r"\[([-\d.,\s]+)\]", src.split("const COASTS")[1].split("## The shore")[0])]
    tx, ty = num(src.split("const TERRACE := Vector2(")[1].split(")")[0]); f = math.radians(145.)-math.pi
    corners = num(src.split("const CORNERS := [")[1].split("]\n")[0].replace("Vector2", ""))
    def km(x, z): return tx+(-x*math.cos(f)+z*math.sin(f))/1000., ty+(x*math.sin(f)+z*math.cos(f))/1000.
    way = [km(*corners[i:i+2]) for i in range(0, len(corners), 2)]
    lo = (-6.6, -9.8); k = min(w/9., h/18.6); at = lambda e, n: (x0+(e-lo[0])*k, y0+h-(n-lo[1])*k)
    for c in coasts:
        pts = [at(*c[i:i+2]) for i in range(0, len(c), 2)]
        d.polygon([(px*S, py*S) for px, py in pts], LAND, (150, 146, 130), 2*S)
    pts = [at(*p) for p in way]; line(pts, ORANGE, 7)
    return pts[0], pts[-1]

# The map by the door.
box(0, 0, 600, 976, PAPER); box(0, 92, 600, 690, SEA)
def clipped():
    keep = sheet.crop((600*S, 0, W*S, H*S)); ends = island(28, 112, 544, 650); sheet.paste(keep, (600*S, 0)); return ends
a, b = clipped()
box(0, 0, 600, 92, INK); text(34, 47, "The Crescent", 40, PAPER, "Heavy"); arrow(548, 46, 20, 90, PAPER); text(548, 82, "N", 13, PAPER, "Heavy", "mm")
for (x, y), name in ((a, "Academic"), (b, "Launch")):
    dot(x, y, 13, INK); dot(x, y, 8, PAPER); w = d.textlength(name, face(25, "Heavy"))/S; box(x+22, y-19, w+20, 38, PAPER, 5); text(x+32, y, name, 25, INK, "Heavy")
box(0, 782, 600, 194, PAPER); line([(60, 846), (540, 846)], ORANGE, 9)
for x, name, way in ((60, "Academic", "la"), (540, "Launch", "ra")): dot(x, 846, 14, INK); dot(x, 846, 8, PAPER); d.text(((x-14 if way == "la" else x+14)*S, 872*S), name, INK, face(26, "Heavy"), way)
text(300, 822, "8 km, 2½ min", 20, INK, "Medium", "mm"); text(300, 942, "Trains run all day. Wait behind the raised paving.", 19, INK, "Medium", "mm")

# What leaves next, at either end.
for y, to in ((0, "Launch"), (200, "Academic")):
    box(620, y, 900, 190, NIGHT); text(650, y+34, "Next train", 24, DIM); text(1490, y+34, "Platform 1", 24, DIM, "Medium", "rm"); line([(650, y+60), (1490, y+60)], (60, 52, 42), 2)
    text(650, y+104, to, 58, GLOW, "Medium"); text(1490, y+106, "Boarding", 36, GLOW, "Medium", "rm"); text(650, y+162, "8 km, 2½ min. Doors 1 and 2", 22, DIM)

# The hanging signs' two faces.
box(620, 400, 900, 146, INK); arrow(690, 473, 34, 90, PAPER); text(760, 474, "Trains", 62, PAPER, "Medium"); box(1010, 420, 3, 106, (86, 92, 102)); text(1045, 474, "Doors 1 and 2", 44, PAPER, "Medium")
box(620, 552, 900, 146, INK); arrow(690, 625, 34, 90, PAPER); text(760, 626, "Way out", 62, PAPER, "Medium")

# The clock.
box(1540, 0, 400, 400, INK); dot(1740, 200, 198, (232, 229, 221))
for i in range(60):
    c, s = math.sin(math.tau*i/60), -math.cos(math.tau*i/60); r = 150 if i % 5 == 0 else 172
    line([(1740+c*r, 200+s*r), (1740+c*186, 200+s*186)], INK, 11 if i % 5 == 0 else 4)
for turn, long_, w in ((6.4/12, 112, 17), (24/60, 164, 12)):
    c, s = math.sin(math.tau*turn), -math.cos(math.tau*turn); line([(1740-c*30, 200-s*30), (1740+c*long_, 200+s*long_)], INK, w)
dot(1740, 200, 13, INK)

# Door numbers, the help point, and the bins, whose labels lie as far apart as their mouths do.
for y, n in ((830, "1"), (926, "2")):
    box(620, y, 516, 90, INK); text(878, y+45, n, 78, PAPER, "Heavy", "mm")
    for x in (650, 950): box(x, y+41, 156, 7, (255, 250, 236))
box(1820, 410, 176, 400, (36, 78, 128)); dot(1908, 490, 56, PAPER); text(1908, 490, "i", 84, (36, 78, 128), "Black", "mm"); text(1908, 592, "Help", 50, PAPER, "Heavy", "mm")
for k, s in enumerate(("Press to talk", "to the", "station desk")): text(1908, 660+30*k, s, 23, PAPER, "Medium", "mm")
for x, name, tint in ((620, "Paper", (58, 92, 122)), (955, "Bottles, cans", (74, 104, 74)), (1290, "Waste", (62, 64, 68))): box(x, 710, 256, 110, tint); text(x+128, 766, name, 32, PAPER, "Heavy", "mm")

sheet.resize((W, H), Image.LANCZOS).save(OUT, quality=92, method=6)
settings = OUT.with_suffix(".webp.import")
if not settings.exists():
    settings.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\n'
        'mipmaps/generate=true\nmipmaps/limit=-1\ndetect_3d/compress_to=0\n')
print("SIGNS", OUT, OUT.stat().st_size//1024, "KB")

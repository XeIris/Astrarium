"""The towns' lettering, one sheet that says only where paint is: python3 model_sources/campus/town_signs.py OUT.png

The shader paints it, light on a dark board and dark on a light one. The first 32 lines are the shops', four names to each of
the eight trades of town_rooms.ROOMS, and a shop's number picks the trade, its room and its name at once. Then a row of eight
trades' emblems and eight for the public, then the names of buildings that there is one of. A line is LINE pixels and stands in one
of two columns. town_kit.sign() finds them by name.
"""
import math, sys
# Blender's own Python has no Pillow, and asks only where a line is.
try: from PIL import Image, ImageDraw, ImageFont
except ImportError: pass

W, H, LINE, ICON = 2048, 4096, (1024, 96), 256
SHOPS = [
    ["Morning Loaf", "Harbour Bakery", "Crumb & Crust", "The Flour Room"],
    ["Second Star Books", "The Reading Lamp", "Perihelion Books", "Page & Quire"],
    ["Café Perigee", "Slow Orbit Coffee", "The Quiet Cup", "Lantern Café"],
    ["Old Town Greengrocer", "The Green Basket", "Field & Vine", "Daily Harvest"],
    ["Needle & Thread", "Warp & Weft", "Tailor on the Corner", "Good Cloth"],
    ["Kiln & Clay", "The Potter's Shelf", "Glaze", "Earth & Water"],
    ["Petal & Stem", "Wild Garden", "The Bloom Room", "The Flower Cart"],
    ["Spoke & Chain", "Freewheel Cycles", "Two Wheels", "Old Town Cycles"]]
SHOP_FACES = [("Baskerville.ttc", 0), ("Didot.ttc", 0), ("Futura.ttc", 0), ("GillSans.ttc", 0)]
# The four from Propulsion on take turns on the laboratories (flag 3 in town.gdshader), so their places stay.
NAMES = ["Museum of Spaceflight", "Crescent Hotel", "Concert Hall", "Library", "Great Hall", "Students' Union", "Hospital", "Emergency", "Clinic", "School",
         "Market", "Propulsion", "Materials", "Biology", "Geology", "Workshop", "Visitor Centre", "Power Station", "Moon Yard", "Mars Yard",
         "Reception", "Harbour Exchange", "Tycho House", "Kepler Place", "Apogee Tower", "Longshore House", "Post Office", "Pharmacy", "Garden Restaurant", "Box Office",
         "Hall of Rockets", "Hall of Worlds", "Bicycle Parking", "Bakery", "Meridian House", "Gallery", "Laundry", "Deliveries", "Main Entrance", "Exit", "Tickets", "Way Out"]
EMBLEMS = ["bread", "book", "cup", "apple", "scissors", "vase", "flower", "wheel", "cross", "star", "bed", "note", "leaf", "moon", "arrow", "bicycle"]

def font(name, index, size):
    for root in ("/System/Library/Fonts/Supplemental/", "/System/Library/Fonts/"):
        try: return ImageFont.truetype(root+name, size, index=index)
        except OSError: pass
    return ImageFont.load_default(size)

def line_box(i): return (i % 2)*LINE[0], (i//2)*LINE[1]
def shop_line(trade, which): return trade*4+which
def emblem_box(k): return (k % 8)*ICON, 16*LINE[1]+(k//8)*ICON
def name_line(k):
    x, y = line_box(k); return x, 16*LINE[1]+2*ICON+y

def spell(d, x, y, words, face, index, size, spacing):
    """A line of words in the middle of its place, let out by `spacing` between the letters and drawn in if it is too long."""
    while True:
        f = font(face, index, size); wide = sum(f.getlength(ch)+spacing for ch in words)-spacing
        if wide < LINE[0]-60: break
        size -= 2
    at = x+(LINE[0]-wide)/2
    for ch in words:
        d.text((at, y+LINE[1]/2+2), ch, 255, f, "lm"); at += f.getlength(ch)+spacing

def emblem(d, k, x, y):
    c = lambda u, v: (x+ICON/2+u*ICON/2, y+ICON/2+v*ICON/2)
    def poly(*p, fill=255): d.polygon([c(*q) for q in p], fill)
    def oval(u, v, a, b, fill=255): d.ellipse((*c(u-a, v-b), *c(u+a, v+b)), fill)
    def bar(p, w=.08, fill=255): d.line([c(*q) for q in p], fill, int(w*ICON/2), "curve")
    what = EMBLEMS[k]
    if what == "bread":
        oval(0, .05, .72, .42)
        for u in (-.36, 0, .36): bar([(u-.10, .25), (u+.10, -.18)], .07, 0)
    elif what == "book": poly((-.7, -.38), (-.04, -.22), (-.04, .5), (-.7, .34)); poly((.7, -.38), (.04, -.22), (.04, .5), (.7, .34))
    elif what == "cup":
        poly((-.5, -.12), (.36, -.12), (.26, .42), (-.40, .42)); oval(.42, .10, .20, .18); oval(.42, .10, .11, .09, 0); bar([(-.62, .54), (.5, .54)], .07)
        for u in (-.25, .05): bar([(u, -.24), (u+.08, -.36), (u, -.48), (u+.08, -.60)], .06)
    elif what == "apple": oval(-.20, .10, .34, .40); oval(.20, .10, .34, .40); bar([(0, -.18), (.06, -.48)], .08); oval(.24, -.44, .18, .09)
    elif what == "scissors":
        for s in (-1, 1): bar([(s*.42, -.62), (-s*.22, .30)], .11); oval(-s*.30, .44, .20, .20); oval(-s*.30, .44, .10, .10, 0)
    elif what == "vase": poly((-.18, -.62), (.18, -.62), (.12, -.38), (.42, .0), (.36, .36), (.20, .60), (-.20, .60), (-.36, .36), (-.42, .0), (-.12, -.38)); bar([(-.36, .02), (.36, .02)], .06, 0)
    elif what == "flower":
        for i in range(8): a = i*math.pi/4; oval(.38*math.cos(a), .38*math.sin(a), .19, .19)
        oval(0, 0, .24, .24, 0); oval(0, 0, .15, .15)
    elif what in ("wheel", "bicycle"):
        for u, r in (((0, .62),) if what == "wheel" else ((-.44, .32), (.44, .32))):
            v = 0 if what == "wheel" else .22; oval(u, v, r, r); oval(u, v, r-.09, r-.09, 0)
            for i in range(8 if what == "wheel" else 0): a = i*math.pi/4; bar([(u, v), (u+(r-.05)*math.cos(a), v+(r-.05)*math.sin(a))], .035)
            oval(u, v, .08, .08)
        if what == "bicycle": bar([(-.44, .22), (-.18, -.26), (.26, -.26), (0, .22), (-.44, .22)], .06); bar([(0, .22), (-.24, -.40)], .06); bar([(.44, .22), (.22, -.44), (.40, -.48)], .06); bar([(-.36, -.42), (-.12, -.42)], .08)
    elif what == "cross": poly((-.16, -.6), (.16, -.6), (.16, .6), (-.16, .6)); poly((-.6, -.16), (.6, -.16), (.6, .16), (-.6, .16))
    elif what == "star": poly(*[((.70 if i % 2 == 0 else .29)*math.sin(i*math.pi/5), -(.70 if i % 2 == 0 else .29)*math.cos(i*math.pi/5)) for i in range(10)])
    elif what == "bed": poly((-.7, -.36), (-.58, -.36), (-.58, .10), (.7, .10), (.7, .46), (.58, .46), (.58, .32), (-.58, .32), (-.58, .46), (-.7, .46)); oval(-.36, -.04, .16, .12); poly((-.14, -.14), (.5, -.14), (.7, .04), (-.14, .04))
    elif what == "note": oval(-.24, .42, .24, .18); bar([(-.03, .40), (-.03, -.6)], .08); poly((-.03, -.62), (.46, -.40), (.46, -.14), (-.03, -.36))
    elif what == "leaf": poly(*[(.62*math.sin(math.pi*t)*(1 if s > 0 else -1)*.62, -.66+1.2*t) for s in (1, -1) for t in ([i/16 for i in range(17)] if s > 0 else [1-i/16 for i in range(17)])]); bar([(0, -.4), (0, .72)], .05, 0); bar([(0, .5), (0, .74)], .07)
    elif what == "moon": oval(0, 0, .62, .62); oval(.26, -.10, .52, .52, 0)
    elif what == "arrow": poly((-.6, -.12), (.10, -.12), (.10, -.42), (.64, 0), (.10, .42), (.10, .12), (-.6, .12))

def sheet():
    im = Image.new("L", (W, H), 0); d = ImageDraw.Draw(im)
    for t, names in enumerate(SHOPS):
        for i, words in enumerate(names):
            x, y = line_box(shop_line(t, i)); face, index = SHOP_FACES[(i+t) % 4]
            spell(d, x, y, words if (i+t) % 4 != 2 else words.upper(), face, index, 70 if (i+t) % 4 != 2 else 56, 2 if (i+t) % 4 != 2 else 9)
    for k in range(len(EMBLEMS)): emblem(d, k, *emblem_box(k))
    for k, words in enumerate(NAMES): x, y = name_line(k); spell(d, x, y, words.upper(), "GillSans.ttc", 0, 60, 10)
    return im

if __name__ == "__main__": sheet().save(sys.argv[1]); print("SURFACE signs")

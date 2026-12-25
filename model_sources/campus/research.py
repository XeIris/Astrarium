"""Research's own tiles, and the summit's: moss, needle litter, dry-stone walling, split shingles, rock cores.
And one sheet of what is written by hand or printed there: the chalkboards, the notices, a map of the paths.

    model_sources/campus/build.sh maps research [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
import room, surfaces

MAKERS.clear()

@surface(1.6)
def pine_moss():
    """Moss that has run together over stones and roots: soft swellings, tiny rosettes all over them, a brown patch."""
    lump = 1.-np.abs(warp(band(301, 2, 9, 1.1), 14*band(302, 2, 8), 14*band(303, 2, 8)))/1.4; small = 1.-np.abs(band(304, 8, 34, .9))/1.4; cloud = band(305, 1, 5, 1.2)
    d, _, who = cells(306, 150, .9); star = np.clip(1.-1.5*d, 0, 1); fine = band(307, 120, 500, .1); h = .55*lump+.30*small
    dry = step(.7, 1.8, band(308, 3, 14, 1.3)); low = step(.25, -.5, h)
    c = grey(np.maximum(.74+.30*h+.34*star+.07*fine+.06*per(who, 309, -1, 1)-.30*low, .2))*np.stack([1.+.14*dry+.04*cloud+.03*per(who, 310, -1, 1), 1.-.01*dry, .92-.14*dry-.03*cloud], -1)
    return c, .030*h+.0016*star+.0004*fine, .05*low-.02*h+.03*fine

def strokes(seed, count, long, wide, tones, out, high, lift):
    """Needles thrown down at random over the tile `out`, the last on top."""
    r = rng(seed)
    for k in range(count):
        x, y, a, l = r.random()*N, r.random()*N, r.random()*2*np.pi, long*r.uniform(.6, 1.15); t = np.arange(0, l, .6); bend = r.uniform(-.5, .5)
        # Pine needles come in pairs from one sheath.
        for s in (-1, 1):
            b = a+s*.06+bend*t/l*.5; xs, ys = x+np.cumsum(np.cos(b))*.6, y+np.cumsum(np.sin(b))*.6; tone = tones[r.integers(len(tones))]*r.uniform(.8, 1.2)
            for o in range(-(wide//2), wide-wide//2):
                ix, iy = (xs-np.sin(a)*o).astype(int) % N, (ys+np.cos(a)*o).astype(int) % N
                out[iy, ix] = tone*(1.+.12*o); high[iy, ix] = k/count*lift+lift*.3
    return out, high

@surface(.9)
def pine_litter():
    """Fallen needles over dark mould."""
    mould = band(311, 6, 120, .7); c = np.ones((N, N, 3))*np.array([.42, .34, .28])*(1.+.22*mould)[..., None]; high = np.zeros((N, N))
    tones = np.array([[1.45, 1.0, .62], [1.70, 1.22, .78], [1.15, .80, .52], [.92, .66, .46], [1.30, 1.12, .70]])
    c, high = strokes(312, 2600, 86, 3, tones, c, high, .0030)
    c = np.stack([blur(c[..., k], .6) for k in range(3)], -1)
    return c, blur(high, .8)+.0012*mould, .06*mould

@surface(2.)
def pine_rubble():
    """Field stone laid dry in rough courses: long faces, small stones pinned between, deep dark joints."""
    ys = 11; r = rng(321); edges = np.sort((np.arange(ys)+r.uniform(-.26, .26, ys))/ys); y, x = np.mgrid[0:N, 0:N]/N
    wob = .008*band(322, 2, 14, 1.); v = (y+wob-edges[0]) % 1.; e = np.append(edges-edges[0], 1.); row = np.clip(np.searchsorted(e, v, "right")-1, 0, ys-1)
    h = np.zeros((N, N)); tone = np.zeros((N, N)); warm = np.zeros((N, N)); push = np.zeros((N, N)); tilt = np.zeros((N, N))
    for k in range(ys):
        n = int(r.integers(5, 9)); cut = np.sort((np.arange(n)+r.uniform(-.3, .3, n))/n); m = row == k; u = (x+.010*band(330+k, 2, 20, 1.)-cut[0]) % 1.; q = np.append(cut-cut[0], 1.)
        i = np.clip(np.searchsorted(q, u, "right")-1, 0, n-1); a = np.minimum(u-q[i], q[i+1]-u); t = np.minimum(v-e[k], e[k+1]-v)
        # Round corners: the distance to the nearer edge, eased where two meet.
        edge = -.006*np.log(np.exp(-np.clip(a, 0, .2)/.006)+np.exp(-np.clip(t, 0, .2)/.006)); h = np.where(m, edge, h)
        for f, lo, hi in ((tone, -1, 1), (warm, -1, 1), (push, 0, 1), (tilt, -1, 1)): f[:] = np.where(m, r.uniform(lo, hi, n)[i], f)
    mid = band(323, 6, 60, .9); fine = band(324, 60, 460, .3); lichen = step(.9, 1.6, band(325, 6, 50, 1.))
    face = step(.0015, .013, h); joint = step(.007, .001, h)
    c = grey(np.maximum(1.+.20*tone+.09*mid+.05*fine-.70*joint+.22*lichen*(1-joint), .12))*(1.+.05*warm[..., None]*np.array([1., .1, -1.]))
    return c, .030*face*(.75+.4*push)+.0032*mid*face+.0007*fine+.010*tilt*(y*ys % 1.-.5)*face, .06*mid-.04*lichen+.10*joint

@surface(1.6)
def pine_shake():
    """Split shingles in ten courses, their butts along +v, silvered and no two as wide."""
    R = 10; y, x = np.mgrid[0:N, 0:N]/N; v = (y*R) % 1.; row = np.floor(y*R).astype(int); r = rng(341)
    gap = np.zeros((N, N)); tone = np.zeros((N, N)); lift = np.zeros((N, N)); jag = np.zeros((N, N))
    for k in range(R):
        n = int(r.integers(11, 16)); cut = np.sort((np.arange(n)+r.uniform(-.34, .34, n))/n); u = (x-cut[0]) % 1.; q = np.append(cut-cut[0], 1.); i = np.clip(np.searchsorted(q, u, "right")-1, 0, n-1); m = row == k
        a = np.minimum(u-q[i], q[i+1]-u); gap = np.where(m, step(.0030, .0012, a), gap)
        for f, lo, hi in ((tone, -1, 1), (lift, 0, 1), (jag, -.05, .02)): f[:] = np.where(m, r.uniform(lo, hi, n)[i], f)
    # A shingle is split along its length, which is up the roof.
    grain = streaks(342, 5, 420, .25).T; long_ = streaks(343, 2, 60, .6).T; rot = band(344, 2, 20, 1.)
    butt = step(.965+jag*.6, .985+jag*.6, v); under = step(.16, .0, v)
    c = grey(np.maximum(1.+.17*tone+.05*grain+.06*long_-.62*gap-.50*butt-.30*under+.05*rot, .15))*(1.+.05*tone[..., None]*np.array([1., 0., -1.]))
    return c, .012*(v*(.8+.5*lift))*(1-butt)-.006*gap+.0005*grain+.0006*long_, .05*rot+.05*grain+.1*gap

@surface(1.)
def pine_cores():
    """Ten drilled cores lying side by side along u: beds of one rock after another, broken here and there."""
    K = 10; y, x = np.mgrid[0:N, 0:N]/N; v = (y*K) % 1.; row = np.floor(y*K).astype(int); r = rng(351)
    c = np.zeros((N, N, 3)); round_ = np.sqrt(np.clip(1.-((v-.5)/.41)**2, 0, 1)); inside = step(.43, .40, np.abs(v-.5)); breaks = np.zeros((N, N)); fleck = band(352, 40, 460, .2); mid = band(353, 4, 60, .8)
    hues = np.array([[.98, .92, .82], [.60, .58, .57], [1.25, 1.18, 1.05], [.95, .66, .50], [.42, .42, .44], [1.10, .98, .74], [.72, .76, .74]])
    for k in range(K):
        m = row == k; at = 0.; bed = np.zeros((N, N, 3)); hue = hues[r.integers(len(hues))]; slant = r.uniform(-.5, .5)
        u = (x+slant*(v-.5)*.12+.004*mid) % 1.
        while at < 1.:
            w = r.uniform(.02, .16); s = (u >= at) & (u < at+w); bed[s] = hue*r.uniform(.86, 1.1); at += w
            if r.random() < .55: hue = hues[r.integers(len(hues))]
        c[m] = bed[m]
        for b in r.random(int(r.integers(2, 6))): breaks = np.where(m, np.maximum(breaks, step(.0045, .0015, np.abs((x+.012*(v-.5)*r.uniform(-1, 1)+.002*mid-b+.5) % 1.-.5))), breaks)
    c = c*(1.+.10*fleck+.06*mid)[..., None]*(.55+.45*round_)[..., None]*(1.-.7*breaks)[..., None]*inside[..., None]+(1-inside)[..., None]*np.array([.62, .46, .32])*(1.+.05*fleck)[..., None]
    return c, .036*round_*inside-.012*breaks*inside, .04*mid+.05*breaks

# ---- the sheet of what is written and printed. 1024 pixels to a metre, as room.py's.

CELLS = {"sun": (0, 0, 2048, 900), "wave": (0, 912, 1228, 819), "paths": (1240, 912, 800, 640), "week": (1240, 1564, 300, 420), "lost": (1552, 1564, 216, 300), "hike": (1780, 1564, 260, 360),
    "soup": (0, 1744, 420, 290), "saw": (432, 1744, 220, 290), "log": (664, 1744, 340, 290), "talk": (1016, 1744, 210, 290)}
room.CELLS.update(CELLS)
# Letters the draughtsman of room.py has no use for.
room.GLYPHS.update({"Φ": "20 27|11 03 05 16 36 45 43 31 11", "Δ": "36 15 14 32 41 30 10 01 02 13 33", "Π": "11 14|31 34|04 44", "(": "36 24 22 30", ")": "16 24 22 10", "²": "05 16 26 25 03 23", "→": "03 43|25 43 21", "?": "05 16 36 45 44 23 22|20 21", "×": "11 35|15 31", "±": "24 22|13 33|11 31"})
CHALK, WARM, SLATE = (.80, .80, .76), (.84, .66, .40), (.085, .105, .100)
INK, RED, BLUE, PAPER = room.INK, room.RED, room.BLUE, room.PAPER

class Board(room.Page):
    """A slate written on by hand: strokes that skip over its grain, and what was rubbed out before."""
    def __init__(self, sheet, name, seed):
        super().__init__(sheet, name, SLATE); self.r = rng(seed); self.grain = np.tile(band(seed, 60, 480, .2), (1, 3))[:self.h, :self.w]
        haze = np.tile(streaks(seed+1, 3, 14, .8)+.7*band(seed+2, 1, 9, 1.), (1, 3))[:self.h, :self.w]; self.a += np.clip(.018+.016*haze, 0, .08)[..., None]

    def cover(self, box, dist, colour, alpha=1.):
        x0, y0, x1, y1 = box; t = np.clip(.8-dist, 0., 1.)*alpha*np.clip(.74+.34*self.grain[y0:y1, x0:x1], .10, 1.); t = t[..., None]
        self.a[y0:y1, x0:x1] = self.a[y0:y1, x0:x1]*(1-t)+np.array(colour)*t

    def line(self, points, wide, colour, alpha=1., dash=0.):
        if len(points) < 2: return
        pts = []
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            n = max(1, int(np.hypot(bx-ax, by-ay)/38))
            for i in range(n): pts.append((ax+(bx-ax)*i/n+self.r.normal(0, 1.1), ay+(by-ay)*i/n+self.r.normal(0, 1.1)))
        super().line(pts+[points[-1]], wide, colour, alpha, dash)

    def write(self, x, y, words, size, colour=CHALK, alpha=1.):
        for i, ch in enumerate(words): self.text(x+i*5.4*size/6.+self.r.normal(0, size*.02), y+self.r.normal(0, size*.035), ch, size*self.r.uniform(.94, 1.05), colour, alpha, wide=max(3., size*.10))

def _sun(s):
    """How high the Sun stands over a place on the Moon, which is what the light sensor measures."""
    p = Board(s, "sun", 361)
    p.write(70, 110, "LIGHT ON A LEVEL PLATE", 44); p.line([(70, 128), (920, 132)], 4, WARM)
    p.write(90, 220, "S = 1361 W/M² × COS Z", 46); p.write(90, 306, "COS Z = SIN φ SIN δ", 38); p.write(260, 378, "+ COS φ COS δ COS H", 38); p.write(90, 470, "φ = 24.3°   δ = ±1.5°", 38); p.write(90, 552, "ONE DAY THERE = 29.53 D", 38); p.write(130, 624, "→ SUN UP 14.8 D", 38, WARM)
    p.write(90, 730, "NOON:  Z = 24°", 38); p.write(130, 812, "1361 × 0.913 = 1243 W/M²", 38, WARM)
    # The curve a level plate should give, and one with a hill in the way.
    x0, y0, w, h = 1130, 760, 820, 500; p.line([(x0, y0-h-30), (x0, y0), (x0+w+20, y0)], 5, CHALK); t = np.linspace(0, 1, 60); p.line([(x0+w*(.06+.80*u), y0-h*np.sin(np.pi*u)*.9) for u in t], 6, CHALK)
    p.line([(x0+w*(.06+.80*u), y0-h*np.sin(np.pi*u)*.9-9) for u in t if u < .80]+[(x0+w*(.06+.80*.80), y0-6), (x0+w*.90, y0-6)], 5, WARM, 1., 16); p.write(x0+w*.70, y0-h*.74, "HILL?", 38, WARM); p.line([(x0+w*.80, y0-h*.70), (x0+w*.715, y0-h*.56)], 4, WARM)
    p.write(x0-34, y0-h-44, "W/M²", 30); p.write(x0+w*.42, y0+56, "DAYS", 30); p.write(x0+w*.05, y0+52, "0", 30); p.write(x0+w*.82, y0+52, "14.8", 30)

def _wave(s):
    """How much of a far transmitter's power this dish catches, and whether that stands out of its own noise: 22.4 W and
    48 dB are Voyager's at X band, 25 K a cooled receiver's."""
    p = Board(s, "wave", 371)
    p.write(50, 90, "HOW FAINT IS VOYAGER 1 ?", 40); p.line([(50, 108), (900, 110)], 4, WARM)
    p.write(60, 190, "P = PT GT A / 4π R²", 42); p.write(60, 266, "PT = 22 W   GT = 48 DB", 34); p.write(60, 336, "A = 0.6 × 531 M² = 319 M²", 34)
    c = (930, 560)
    a = np.linspace(-1, 1, 40); p.line([(c[0]+(-60+130*(u*u)), c[1]+u*190) for u in a], 6, CHALK); p.line([(c[0]+70, c[1]-190), (c[0]+110, c[1]), (c[0]+70, c[1]+190)], 4, CHALK); p.dot(c[0]+110, c[1], 11, WARM)
    for u in (-.75, -.35, .35, .75): p.line([(c[0]+260, c[1]+u*190), (c[0]-60+130*u*u, c[1]+u*190), (c[0]+110, c[1])], 3.4, WARM, .9)
    p.write(60, 426, "R = 76 AU:", 34); p.write(60, 496, "P = 3 × 10", 34); p.write(370, 478, "-19", 20); p.write(430, 496, "W", 34); p.write(60, 576, "NOISE 3 × 10", 34); p.write(430, 558, "-22", 20); p.write(490, 576, "W/HZ", 34)
    p.write(60, 670, "→ 800 IN ONE HERTZ", 34, WARM); p.write(60, 758, "WE CAN HEAR IT", 44, WARM)

def _paths(s):
    """The ways round Research and up the mountain, as sim/expedition/research_park.gd lays them."""
    p = room.Page(s, "paths", (.80, .81, .72)); z = room._ground(381, p.w, p.h); room._contours(p, z, .30, (.52, .44, .30), 1.)
    to = lambda x, y: (430+(x-60)*2.35, 330+(y-212)*2.1); grey_, wood = (.42, .40, .38), (.42, .30, .20)
    p.line([to(122, 100), to(122, 330)], 13, (.35, .36, .38)); p.fill(*to(20, 152), *to(118, 274), (.62, .68, .50)); p.fill(*to(140, 166), *to(156, 258), (.88, .88, .86))
    for a, b, c_, d in ((30, 98, 102, 144), (31, 280, 101, 324), (-35, 203, -13, 221)): p.fill(*to(a, b), *to(c_, d), wood)
    p.line([to(118, 212), to(-10, 212)], 8, PAPER); p.line([to(102, 146), to(23, 146), to(23, 278), to(101, 278)], 6, wood); p.line([to(107, 150), to(107, 70)], 6, PAPER); p.dot(*to(88, 52), 17, (.9, .9, .88)); p.ring(*to(88, 52), 17, 2, INK)
    p.line([to(-24, 212), to(-104, 212)], 3, RED, 1., 9)
    for x, y, t in ((66, 124, "FIELD LAB"), (66, 299, "INSTRUMENT"), (66, 312, "SHOP"), (92, 36, "DISH")): p.text(*to(x-26, y), t, 15, PAPER if t != "DISH" else INK, wide=2.4)
    p.text(*to(-46, 194), "CABLE CAR", 14, INK, wide=2.2); p.text(24, 312, "SUMMIT 1800 M", 13, RED, wide=2.); p.text(*to(126, 216), "TRAIN", 14, INK, wide=2.2); x, y = to(6, 232); p.dot(x, y, 9, RED); p.text(x-52, y+30, "YOU ARE HERE", 13, RED, wide=2.2)
    p.fill(0, 0, p.w, 54, (.20, .23, .22)); p.text(24, 39, "RESEARCH  PATHS AND BUILDINGS", 23, PAPER, wide=3.2)

def _notes(s):
    def paper(name, head, tint=(.90, .885, .84), bar=None):
        p = room.Page(s, name, tint)
        if bar: p.fill(0, 0, p.w, 52, bar); p.text(16, 38, head, 22, PAPER, wide=3.2)
        else: p.text(18, 44, head, 22, INK, wide=2.8); p.line([(18, 56), (p.w-18, 56)], 2, RED)
        return p
    p = paper("week", "THIS WEEK", bar=(.22, .30, .34))
    for k, (d, t) in enumerate((("MON", "SAW: LIN"), ("TUE", "CORE LOG 4"), ("WED", "TALK 16:00"), ("THU", "DISH: OILING"), ("FRI", "MIRROR TEST"), ("SAT", "WALK TO THE TOP"))): p.text(16, 104+54*k, d, 15, RED, wide=2.2); p.text(82, 104+54*k, t, 14, INK, wide=1.9); p.line([(14, 122+54*k), (p.w-14, 122+54*k)], 1, INK, .3)
    p = paper("lost", "LOST", (.92, .88, .70)); p.text(18, 92, "ONE GLOVE", 15, INK, wide=2.); p.text(18, 122, "GREY, LEFT", 15, INK, wide=2.); p.text(18, 250, "ASK IN THE SHOP", 11, INK, wide=1.6); p.line([(70, 210), (64, 168), (80, 172), (84, 150), (96, 170), (106, 146), (112, 170), (128, 152), (126, 180), (142, 176), (128, 212), (70, 210)], 2.6, INK)
    p = paper("hike", "ON FOOT", (.84, .87, .80)); p.text(18, 90, "1755 M UP", 16, INK, wide=2.2); p.text(18, 120, "5 HOURS", 16, INK, wide=2.2); p.line([(20, 300), (60, 270), (104, 262), (140, 200), (176, 176), (204, 150), (240, 142)], 3.4, RED); p.line([(20, 302), (240, 302)], 2, INK); p.text(18, 336, "TAKE WATER", 14, INK, wide=2.)
    p = room.Page(s, "soup", (.12, .14, .13)); p.text(26, 58, "TODAY", 32, CHALK, wide=4.2)
    for k, t in enumerate(("LENTIL SOUP", "BREAD, CHEESE", "TEA, COFFEE")): p.text(26, 126+56*k, t, 25, (CHALK, WARM, CHALK)[k], wide=3.2)
    p = paper("saw", "ROCK SAW", bar=(.62, .42, .10)); [p.text(16, 92+44*k, t, 13, INK, wide=1.9) for k, t in enumerate(("WATER ON", "HOOD DOWN", "GLASSES", "NO GLOVES"))]
    p = paper("log", "CORE LOG 4", (.93, .92, .885)); r = rng(391)
    for k in range(8): h = 24; y = 70+k*h; p.fill(20, y, 74, y+h, ((.66, .60, .50), (.44, .42, .40), (.74, .52, .38), (.55, .58, .55))[int(r.integers(4))]); p.line([(20, y+h), (74, y+h)], 1.4, INK); p.lines_of_text(92, y+12, 200+int(r.integers(30)), 1, 9, 5, INK, 392+k)
    p = paper("talk", "TALK", (.86, .80, .72)); p.text(16, 92, "WED 16:00", 15, INK, wide=2.2); p.text(16, 122, "THE COURT", 13, INK, wide=1.9); p.ring(105, 200, 46, 3, BLUE); p.ring(105, 200, 22, 2, BLUE); p.dot(151, 200, 7, RED); p.dot(105, 200, 9, (.86, .60, .22))

def pine_print():
    s = np.full((room.SHEET, room.SHEET, 3), .5)
    for f in (_sun, _wave, _paths, _notes): f(s)
    return s

# Soft ground and rough stone need no finer slopes than these, and litter takes the moss's: how many pixels go into one.
SMALL = {"pine_moss_n": 2, "pine_rubble_n": 2, "pine_litter_n": 128, "pine_litter_a": 2}

def smaller(path, rgb):
    k = SMALL.get(path.stem, 1); n = len(rgb)//k; png(path, rgb.reshape(n, k, n, k, 3).mean((1, 3)) if k > 1 else rgb)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]; out = pathlib.Path(argv[0]); surfaces.png = smaller
    for name in argv[1:] or [*MAKERS, "pine_print"]:
        if name in MAKERS: write(name, out); continue
        png(out/f"{name}_a.png", pine_print()); png(out/f"{name}_n.png", np.full((8, 8, 3), .5)); print("SURFACE", name)

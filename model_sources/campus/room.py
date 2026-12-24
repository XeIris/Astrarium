"""The planning room's own tiles: board-marked concrete and tread plate. And two pictures: a shelf of
books, and one sheet that holds everything printed or shown on a screen there, drawn at its own size.

    model_sources/campus/build.sh maps room [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *

MAKERS.clear()

@surface(2.4)
def room_board():
    """Concrete cast against sawn boards that run along u: 16 to a tile, with the ties between them."""
    B = 16; y, x = np.mgrid[0:N, 0:N]; row = y*B//N; v = (y*B/N) % 1.
    r = rng(201); cloud = band(202, 1, 9, 1.4); fine = band(203, 60, 420, .5)
    # Each board is another length of the same timber.
    grain = streaks(204, 5, 300, .35); long_ = streaks(205, 2, 60, .7)
    push = r.integers(0, N, B)[row]
    g = grain[y, (x+push) % N]+.8*long_[y, (x+push) % N]
    lift = r.uniform(-1., 1., B)[row]; tone = r.uniform(-1., 1., B)[row]
    # A board ends somewhere along the row, where the next begins.
    butt = np.minimum(np.abs(x-r.integers(0, N, B)[row]), N-np.abs(x-r.integers(0, N, B)[row]))
    fin = np.maximum(step(.045, .012, np.minimum(v, 1.-v)), step(3.5, 1.2, butt)*.7)
    d, _, who = cells(206, 80); pit = step(.17, .06, d)*(per(who, 207) > .84)
    ty, tx = np.meshgrid((np.arange(2)+.5)*N/2+N/B*.5, (np.arange(2)+.5)*N/2, indexing="ij"); tie = np.full((N, N), 1e9)
    for cy, cx in zip(ty.ravel(), tx.ravel()): tie = np.minimum(tie, np.hypot(x-cx, y-cy))
    hole = step(7.5, 6., tie)
    c = grey(1.+.045*cloud+.045*tone+.022*g+.02*fine-.13*fin-.30*pit-.42*hole)*np.array([1.01, 1., .98])
    return c, .0007*lift+.00022*g+.00012*fine+.0009*fin-.0020*pit-.006*hole, .04*cloud+.03*fine+.04*g*.5+.08*hole

@surface(.24)
def room_tread():
    """Tread plate: short raised bars, each pair at right angles to the next."""
    K = 8; y, x = np.mgrid[0:N, 0:N]*K/N
    i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x-i-.5, y-j-.5
    s = np.where((i+j) % 2, 1., -1.); a, b = (u+s*v)*np.sqrt(.5), (v-s*u)*np.sqrt(.5)
    bar = step(1., .72, np.hypot(a/.50, b/.135)); fine = band(211, 40, 420, .4); cut = scratches(212, 160, 120)
    return grey(1.+.10*bar+.03*fine-.05*cut), .0011*bar+.000012*fine, -.10*bar+.05*fine+.06*cut

# ---- the printed sheet. 1024 pixels to a metre; `at` is a sheet's corner in pixels from the top left.

SHEET = 2048
CELLS = {"site": (0, 0, 1200, 820), "lander": (1216, 0, 560, 820), "transfer": (1216, 836, 560, 820), "stars": (0, 836, 760, 760),
    "plan": (776, 836, 424, 600), "wall": (0, 1612, 776, 366), "desk": (792, 1672, 640, 366),
    "note": (1792, 0, 215, 304), "list": (1792, 320, 215, 304), "graph": (1792, 640, 215, 304), "names": (0, 1992, 776, 48), "notice": (1792, 960, 240, 150),
    "sign": (1448, 1672, 580, 92), "case": (1448, 1780, 200, 120), "plate": (1664, 1780, 160, 100), "numbers": (1448, 1916, 240, 60), "stand": (1792, 1126, 240, 240)}
GLYPHS = {"A": "00 26 40|12 32", "B": "00 06 36 45 44 33 03|33 42 41 30 00", "C": "45 36 16 05 01 10 30 41", "D": "00 06 26 44 42 20 00", "E": "40 00 06 46|03 33", "F": "00 06 46|03 33",
    "G": "45 36 16 05 01 10 30 41 43 23", "H": "00 06|40 46|03 43", "I": "10 30|20 26|16 36", "J": "01 10 20 31 36", "K": "00 06|46 02|13 40", "L": "06 00 40", "M": "00 06 23 46 40", "N": "00 06 40 46",
    "O": "10 01 05 16 36 45 41 30 10", "P": "00 06 36 45 44 33 03", "Q": "10 01 05 16 36 45 41 30 10|22 40", "R": "00 06 36 45 44 33 03|23 40", "S": "01 10 30 41 42 33 13 04 05 16 36 45", "T": "20 26|06 46",
    "U": "06 01 10 30 41 46", "V": "06 20 46", "W": "06 10 24 30 46", "X": "00 46|06 40", "Y": "06 23 46|23 20", "Z": "06 46 00 40", "0": "10 01 05 16 36 45 41 30 10|11 35", "1": "15 26 20|10 30",
    "2": "05 16 36 45 44 00 40", "3": "05 16 36 45 44 33 13|33 42 41 30 10 01", "4": "30 36 02 42", "5": "46 06 04 34 43 41 30 10 01", "6": "36 16 04 01 10 30 41 42 33 03", "7": "06 46 10",
    "8": "13 04 05 16 36 45 44 33 13 02 01 10 30 41 42 33", "9": "10 30 42 45 36 16 05 04 13 43", "-": "13 33", ".": "20 21", "/": "00 46", ":": "21 22|24 25", "+": "13 33|22 24", "%": "00 46|05 16|30 41", ",": "10 21", "°": "15 26 35 24 15", "=": "12 32|14 34", " ": ""}

class Page:
    """A corner of the sheet to draw on, in pixels from its own top left."""
    def __init__(self, sheet, name, ground):
        x, y, self.w, self.h = CELLS[name]; self.a = sheet[y:y+self.h, x:x+self.w]; self.a[:] = ground

    def cover(self, box, dist, colour, alpha=1.):
        """Lay colour where a distance field over `box` is below zero, its edge a pixel soft."""
        x0, y0, x1, y1 = box; t = np.clip(.5-dist, 0., 1.)[..., None]*alpha
        self.a[y0:y1, x0:x1] = self.a[y0:y1, x0:x1]*(1.-t)+np.array(colour)*t

    def _box(self, x0, y0, x1, y1):
        b = (max(int(x0), 0), max(int(y0), 0), min(int(x1)+2, self.w), min(int(y1)+2, self.h))
        if b[0] >= b[2] or b[1] >= b[3]: return None, None, None
        gy, gx = np.mgrid[b[1]:b[3], b[0]:b[2]]; return b, gx+.5, gy+.5

    def line(self, points, wide, colour, alpha=1., dash=0.):
        run = 0.
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            long_ = float(np.hypot(bx-ax, by-ay))
            if long_ < 1e-6: continue
            b, x, y = self._box(min(ax, bx)-wide-1, min(ay, by)-wide-1, max(ax, bx)+wide+1, max(ay, by)+wide+1)
            if b is None: continue
            t = np.clip(((x-ax)*(bx-ax)+(y-ay)*(by-ay))/long_**2, 0., 1.)
            d = np.hypot(x-ax-t*(bx-ax), y-ay-t*(by-ay))-wide*.5
            if dash: d = np.where(((run+t*long_) % (2*dash)) < dash, d, 9.)
            self.cover(b, d, colour, alpha); run += long_

    def ring(self, cx, cy, r, wide, colour, alpha=1., start=0., end=360., dash=0.):
        n = max(8, int(r*.5)); a = np.radians(np.linspace(start, end, n+1))
        self.line(list(zip(cx+r*np.cos(a), cy-r*np.sin(a))), wide, colour, alpha, dash)

    def dot(self, cx, cy, r, colour, alpha=1.):
        b, x, y = self._box(cx-r-1, cy-r-1, cx+r+1, cy+r+1)
        if b: self.cover(b, np.hypot(x-cx, y-cy)-r, colour, alpha)

    def fill(self, x0, y0, x1, y1, colour, alpha=1.):
        b, x, y = self._box(x0-1, y0-1, x1+1, y1+1)
        if b: self.cover(b, np.maximum(np.maximum(x0-x, x-x1), np.maximum(y0-y, y-y1)), colour, alpha)

    def frame(self, x0, y0, x1, y1, wide, colour, alpha=1.):
        self.line([(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)], wide, colour, alpha)

    def text(self, x, y, words, size, colour, alpha=1., wide=None, middle=False, turned=False):
        """Draughtsman's capitals, `size` tall, their foot at y."""
        k = size/6.; wide = wide or max(1.1, size*.11)
        if middle: x -= (len(words)*5.6-1.6)*k*.5
        for i, ch in enumerate(words.upper()):
            for run in GLYPHS.get(ch, "").split("|"):
                pts = [(int(p[0])*k+i*5.6*k, -int(p[1])*k) for p in run.split()]
                self.line([(x+q, y-p) if turned else (x+p, y+q) for p, q in pts], wide, colour, alpha)

    def label(self, x, y, words, size, colour, paper, wide=None):
        """Text on a patch of bare paper, to be read over a map."""
        self.fill(x-4, y-size-4, x+(len(words)*5.6-1.6)*size/6.+4, y+4, paper, .82); self.text(x, y, words, size, colour, wide=wide)

    def lines_of_text(self, x, y, wide, rows, pitch, size, colour, seed, alpha=.8):
        """Body text at a size nobody reads: words as bars."""
        r = rng(seed)
        for k in range(rows):
            at = x; end = x+wide*(r.uniform(.4, .8) if k % 6 == 5 else r.uniform(.9, 1.))
            while at < end:
                w = r.uniform(2., 7.)*size*.6; self.line([(at, y+k*pitch), (min(at+w, end), y+k*pitch)], size*.5, colour, alpha*r.uniform(.6, 1.)); at += w+size*.7

INK, RED, BLUE, PAPER = (.13, .14, .18), (.62, .20, .12), (.13, .27, .45), (.90, .875, .815)

def _ground(seed, w, h):
    """Cratered ground to draw a map of, w x h pixels."""
    z = 1.5*band(seed, 1, 8, 1.8)+.10*band(seed+1, 6, 26, 1.6); r = rng(seed+2); y, x = np.mgrid[0:N, 0:N]
    for _ in range(120):
        cx, cy, k = r.random()*N, r.random()*N, 9.*r.random()**-.62
        k = min(k, 105.); d = np.hypot((x-cx+N/2) % N-N/2, (y-cy+N/2) % N-N/2)/k
        z = z+np.where(d < 1., -.028*k*(1.-d*d), 0.)*.8+.0085*k*np.exp(-((d-1.)/.22)**2)
    z = np.tile(z, (1, 2)); return z[:h, :w]

def _contours(p, z, every, colour, wide=1.1):
    gy, gx = np.gradient(z); g = np.hypot(gx, gy)+1e-6
    for k, (gap, thick) in enumerate(((every, wide), (every*5, wide*1.9))):
        d = np.abs((z/gap+.5) % 1.-.5)*gap/g
        t = np.clip(thick*.5+.5-d, 0, 1)*np.clip(gap/g/5.-.2, 0, 1)*(.55 if k == 0 else .85); p.a[:] = p.a*(1-t[..., None])+np.array(colour)*t[..., None]
    return gx, gy

def _border(p, title, sub, ink=INK, inset=26):
    p.frame(inset, inset, p.w-inset, p.h-inset, 2.4, ink); p.frame(inset+7, inset+7, p.w-inset-7, p.h-inset-7, 1., ink)
    p.text(inset+22, p.h-inset-34, title, 21, ink, wide=2.6); p.text(inset+22, p.h-inset-16, sub, 9, ink)

def _site(s):
    p = Page(s, "site", PAPER); z = _ground(231, p.w, p.h); gx, gy = np.gradient(z)[1], np.gradient(z)[0]
    shade = np.clip(-gx*2.6-gy*2.0, -1, 1); p.a[:] *= (1.+.23*shade)[..., None]; p.a[:] *= np.array([1., .985, .95])
    _contours(p, z, .17, (.45, .30, .18))
    for k in range(1, 12): p.line([(k*100, 34), (k*100, p.h-34)], 1., BLUE, .35); p.text(k*100-12, 50, "%02d" % (k+20), 9, BLUE)
    for k in range(1, 8): p.line([(34, k*100), (p.w-34, k*100)], 1., BLUE, .35); p.text(40, k*100-4, "%02d" % (48-k), 9, BLUE)
    way = [(410, 520), (452, 470), (520, 452), (560, 390), (640, 352), (700, 372), (770, 330), (842, 262), (812, 420), (720, 498), (600, 560), (490, 560), (410, 520)]
    p.line(way, 3.2, RED, .95, 9.)
    for k, (x, y) in enumerate(way[2:-2:2]): p.dot(x, y, 8, PAPER); p.ring(x, y, 8, 2.2, RED); p.label(x+16, y-8, "STATION %d" % (k+1), 12, RED, PAPER, wide=1.8)
    x, y = way[0]; p.line([(x, y-15), (x+13, y+9), (x-13, y+9), (x, y-15)], 2.8, RED); p.label(x-66, y+34, "LANDING POINT", 13, RED, PAPER, wide=2.)
    p.ring(x, y, 150, 1.4, RED, .7, dash=12); p.ring(x, y, 300, 1.4, RED, .55, dash=12)
    p.fill(34, p.h-108, 470, p.h-34, PAPER); p.frame(34, p.h-108, 470, p.h-34, 1.2, INK)
    _border(p, "LANDING SITE 3", "TRAVERSE PLAN   SCALE 1:5000   CONTOURS 10 M")
    for k in range(4): p.fill(p.w-330+k*70, p.h-60, p.w-260+k*70, p.h-52, INK if k % 2 == 0 else PAPER); p.text(p.w-334+k*70, p.h-66, str(k*100), 8, INK)
    p.frame(p.w-330, p.h-60, p.w-50, p.h-52, 1., INK)

def _lander(s):
    p = Page(s, "lander", (.885, .885, .87)); c = p.w/2; line = lambda *a, w=1.7, k=1.: p.line(list(a), w, BLUE, k)
    for k in range(1, 28): p.line([(26, k*30), (p.w-26, k*30)], 1., BLUE, .10); p.line([(k*20+0, 26), (k*20, p.h-26)], 1., BLUE, .10)
    def body(cx, y, k):
        q = lambda x, v: (cx+x*k, y-v*k)
        for m in (-1, 1):
            o = lambda *pts: line(*[q(m*x, v) for x, v in pts], w=2.)
            o((0, 60), (74, 60), (74, 122), (0, 122)); o((60, 122), (74, 150), (62, 196), (34, 216), (0, 216)); o((16, 216), (20, 234), (0, 236))
            o((74, 118), (148, 14), (150, 4)); o((74, 66), (128, 40)); o((134, 4), (166, 4), (160, 0), (140, 0), (134, 4)); o((16, 60), (30, 24), (0, 24)); o((34, 150), (52, 158), (48, 184), (24, 190), (34, 150))
            o((74, 91), (0, 91)); o((74, 138), (92, 146), (92, 162), (70, 160))
        line(q(0, -14), q(0, 262), w=1., k=.7)
    body(c, 330, 1.18)
    for x0, x1, y, t in ((c-196, c+196, 356, "9.4 M"), (c-88, c+88, 40, "4.2 M")):
        line((x0, y), (x1, y), w=1.2); line((x0, y-6), (x0, y+6), w=1.4); line((x1, y-6), (x1, y+6), w=1.4); p.text(c, y-6, t, 11, BLUE, middle=True)
    cy = 530
    for r in (40, 88, 104): p.ring(c, cy, r, 1.8, BLUE)
    for k in range(4):
        a = np.radians(45+90*k); u, v = np.cos(a), np.sin(a); line((c+88*u, cy+88*v), (c+150*u, cy+150*v), w=3.); p.ring(c+150*u, cy+150*v, 15, 1.8, BLUE)
    for k in range(8): a = np.radians(45*k+22.5); line((c, cy), (c+104*np.cos(a), cy+104*np.sin(a)), w=1., k=.5)
    line((c-190, cy), (c+190, cy), w=1., k=.7); line((c, cy-170), (c, cy+170), w=1., k=.7)
    p.text(c+110, 700, "PLAN", 10, BLUE); p.text(c+130, 210, "FRONT", 10, BLUE)
    _border(p, "TWO-STAGE LANDER", "GENERAL ARRANGEMENT   SHEET 2 OF 9", BLUE)

def _transfer(s):
    navy, cream, rust, pale = (.085, .125, .19), (.87, .82, .70), (.82, .42, .20), (.45, .60, .68)
    p = Page(s, "transfer", navy); c, y = p.w/2, 356; d = np.hypot(*np.mgrid[-y:p.h-y, -c:p.w-c]); p.a[:] += (np.array([.10, .09, .07])*np.exp(-d/120.)[..., None])
    p.dot(c, y, 17, (.95, .74, .36)); [p.line([(c+24*np.cos(a), y+24*np.sin(a)), (c+(31 if k % 2 else 37)*np.cos(a), y+(31 if k % 2 else 37)*np.sin(a))], 2., (.95, .74, .36)) for k, a in enumerate(np.linspace(0, 2*np.pi, 25)[:-1])]
    for r, h, w in ((62, cream, 1.2), (98, cream, 1.2), (142, pale, 2.2), (216, rust, 2.2)): p.ring(c, y, r, w, h, .8)
    # Half an ellipse from the third orbit to the fourth, the Sun at its focus.
    a_, e_ = (142+216)/2, (216-142)/(216+142); t = np.linspace(0, np.pi, 90); r = a_*(1-e_*e_)/(1+e_*np.cos(t)); p.line(list(zip(c+r*np.cos(t+.6), y-r*np.sin(t+.6))), 3.6, cream, 1., 11.)
    for ang, r, k, h in ((.6, 142, 11, pale), (.6+np.pi, 216, 9, rust), (2.2, 62, 5, cream), (4.4, 98, 8, cream)): p.dot(c+r*np.cos(ang), y-r*np.sin(ang), k, h)
    for k in range(72): a = 2*np.pi*k/72; q = 246 if k % 6 else 238; p.line([(c+q*np.cos(a), y+q*np.sin(a)), (c+252*np.cos(a), y+252*np.sin(a))], 1.2, cream, .7)
    for k in range(5):
        x = 60+k*92; p.line([(x, 700), (x, 660-22*((k*7) % 5)), (x+60, 660-22*((k*7) % 5)), (x+60, 700)], 1.6, pale, .9); p.text(x+4, 716, str(2031+2*k+k//2), 10, cream)
    p.text(c, 78, "THE LONG WAY", 30, cream, wide=3.6, middle=True); p.text(c, p.h-52, "259 DAYS", 24, rust, wide=3., middle=True); p.frame(22, 22, p.w-22, p.h-22, 1.6, cream, .8)

def _stars(s):
    navy, cream = (.075, .10, .155), (.84, .81, .70); p = Page(s, "stars", (.86, .835, .77)); c = p.w/2; gy, gx = np.mgrid[0:p.h, 0:p.w]
    d = np.hypot(gx-c, gy-c); milky = np.exp(-((gx-c)*.55-(gy-c)*.83+50*np.sin(gx/90.))**2/5200.)*np.clip(.6+.35*band(241, 3, 60, 1.)[:p.h, :p.w], 0, 2)
    t = np.clip(335.5-d, 0, 1)[..., None]; p.a[:] = p.a*(1-t)+t*(np.array(navy)+milky[..., None]*np.array([.11, .12, .135]))
    for r in (84, 168, 252): p.ring(c, c, r, 1.1, cream, .35)
    for k in range(24): a = 2*np.pi*k/24; p.line([(c+28*np.cos(a), c+28*np.sin(a)), (c+335*np.cos(a), c+335*np.sin(a))], 1., cream, .22); p.text(c+350*np.cos(a), c+350*np.sin(a)+4, str(k), 9, INK, middle=True)
    r = rng(242); at = []
    for k in range(620):
        q, a, m = 330*np.sqrt(r.random()), r.random()*2*np.pi, r.random()**5; x, y = c+q*np.cos(a), c+q*np.sin(a); p.dot(x, y, .7+3.4*m, (.95, .93, .86), .55+.45*m)
        if m > .28: at.append((x, y))
    for k, a in enumerate(at):
        near = sorted(at, key=lambda b: (a[0]-b[0])**2+(a[1]-b[1])**2)[1:2+k % 2]
        for b in near:
            if np.hypot(a[0]-b[0], a[1]-b[1]) < 86: p.line([a, b], 1.2, (.62, .70, .74), .6)
    p.ring(c, c, 336, 2.6, INK); p.ring(c, c, 364, 1.4, INK); [p.line([(c+336*np.cos(a), c+336*np.sin(a)), (c+342*np.cos(a), c+342*np.sin(a))], 1., INK) for a in np.linspace(0, 2*np.pi, 145)]
    p.text(26, 40, "SOUTHERN SKY", 13, INK, wide=1.8); p.text(p.w-116, p.h-22, "EPOCH 2050", 9, INK)

def _papers(s):
    p = Page(s, "plan", PAPER); z = _ground(251, p.w, p.h); _contours(p, z, .20, (.30, .38, .42), 1.); p.line([(80, 470), (150, 400), (170, 300), (260, 250), (300, 150)], 2.6, RED, 1., 8.); p.fill(14, p.h-72, 210, p.h-14, PAPER); _border(p, "APPROACH", "SHEET 4", inset=14)
    for name, head, seed in (("note", "CREW NOTES", 252), ("list", "BEFORE LEAVING", 253), ("graph", "POWER BUDGET", 254)):
        p = Page(s, name, (.93, .92, .885)); p.text(18, 34, head, 11, INK, wide=1.8); p.line([(18, 42), (p.w-18, 42)], 1.2, RED)
        if name == "note": p.lines_of_text(18, 60, p.w-36, 24, 9.5, 5, INK, seed)
        elif name == "list":
            for k in range(14): p.frame(18, 58+k*16, 26, 66+k*16, 1., INK); p.lines_of_text(36, 62+k*16, 60+(k*37) % 90, 1, 9, 5, INK, seed+k); [p.line([(18, 61+k*16), (22, 66+k*16), (29, 54+k*16)], 1.6, BLUE)] if k < 9 else None
        else:
            r = rng(seed); y = 190-95*np.linspace(0, 1, 34)**.7+np.cumsum(r.normal(0, 4, 34)); p.frame(28, 60, p.w-18, 220, 1., INK); [p.line([(28, 60+k*32), (p.w-18, 60+k*32)], 1., INK, .25) for k in range(1, 5)]
            p.line([(28+k*5, float(np.clip(v, 66, 214))) for k, v in enumerate(y)], 2., RED); p.lines_of_text(18, 240, p.w-36, 6, 9.5, 5, INK, seed)
    p = Page(s, "notice", (.88, .87, .83)); p.fill(0, 0, p.w, 34, (.72, .50, .12)); p.text(p.w/2, 25, "SEA EDGE", 17, INK, wide=2.6, middle=True); p.text(p.w/2, 62, "LIFE RING", 15, INK, wide=2.2, middle=True); p.lines_of_text(22, 82, p.w-44, 5, 10, 6, INK, 256)

def _screens(s):
    ground, line, warm, white = (.012, .030, .045), (.10, .42, .55), (.95, .52, .20), (.75, .86, .90)
    p = Page(s, "wall", ground); z = _ground(261, p.w, p.h); gx = np.gradient(z)[1]; m = np.zeros((p.h, p.w, 1)); m[40:-34, 12:512] = 1.
    keep = p.a.copy(); p.a[:] += np.clip(.05-gx*.9, 0, .5)[..., None]*np.array([.10, .22, .28]); _contours(p, z, .24, line, 1.); p.a[:] = keep*(1-m)+p.a*m
    p.line([(70, 290), (130, 250), (180, 170), (270, 150), (330, 96), (430, 120)], 2.6, warm); [p.ring(x, y, 7, 2., warm) for x, y in ((70, 290), (180, 170), (330, 96), (430, 120))]
    p.text(200, 168, "ST 2", 11, white); p.text(346, 90, "ST 4", 11, white); p.frame(12, 40, 512, p.h-34, 1.2, line)
    p.text(14, 28, "SURFACE PLAN", 14, white, wide=1.9); p.text(526, 28, "RANGE 6.2 KM", 11, warm, wide=1.5); p.text(14, p.h-12, "SUN 11.4° AT ARRIVAL", 9, line)
    r = rng(262)
    for k in range(3):
        y0 = 48+k*92; p.frame(526, y0, p.w-12, y0+78, 1., line, .7); y = np.cumsum(r.normal(0, 4., 58)); y = y-y.mean(); p.line([(528+j*4., float(y0+39-np.clip(v, -30, 30))) for j, v in enumerate(y)], 1.8, (line, warm, (.30, .72, .52))[k]); p.text(532, y0+14, ("HEART", "OXYGEN", "CHARGE")[k], 8, white, .8)
    p.text(526, p.h-12, "T-06:14:20", 15, white, wide=2.)
    p = Page(s, "desk", ground); p.fill(0, 0, p.w, 24, (.03, .10, .14)); p.text(12, 18, "DESCENT", 11, white); c = 60, 330
    p.line([(20, 330), (300, 330)], 1.4, line); t = np.linspace(0, 1, 60); p.line([(24+270*u, 60+270*u**2.6) for u in t], 2.4, warm); p.line([(24+250*u, 76+254*u**2.2) for u in t], 1.2, line, 1., 6.)
    for k in range(6): p.line([(20, 60+k*54), (300, 60+k*54)], 1., line, .22); p.line([(20+k*56, 40), (20+k*56, 330)], 1., line, .22)
    for k in range(13): v = r.random(); p.text(330, 58+k*22, ("ALT", "RATE", "FUEL", "PITCH", "YAW", "ROLL", "THRUST", "TILT", "WIND", "MASS", "TEMP", "LINK", "CLOCK")[k], 9, line); p.fill(390, 50+k*22, 390+150*v, 58+k*22, warm if k in (2, 9) else line, .8); p.text(560, 58+k*22, "%05.1f" % (v*999), 9, white)

def _signs(s):
    dark, pale = (.17, .19, .22), (.88, .87, .83)
    p = Page(s, "sign", dark); p.text(30, 64, "PLANNING ROOM", 37, pale, wide=5.2)
    p.line([(530, 28), (552, 46), (530, 64)], 4.4, pale); p.line([(506, 46), (550, 46)], 4.4, pale)
    p = Page(s, "case", pale); p.fill(0, 0, p.w, 30, (.70, .30, .12)); p.text(12, 23, "HELMET 1", 15, pale, wide=2.4); p.lines_of_text(12, 46, 110, 5, 11, 6, INK, 281); p.frame(134, 42, 188, 104, 2., INK); p.text(149, 88, "S", 34, INK, wide=4.6)
    p = Page(s, "plate", (.80, .60, .14)); p.line([(80, 14), (124, 86), (36, 86), (80, 14)], 5., INK); p.line([(86, 34), (72, 58), (88, 58), (76, 78)], 4.4, INK)
    p = Page(s, "numbers", pale)
    for k in range(4): p.text(8+k*60, 46, "%02d" % (k+1), 25, dark, wide=3.8)
    p = Page(s, "stand", (.17, .19, .22)); p.ring(120, 120, 104, 9., (.83, .62, .16)); p.text(86, 168, "1", 96, (.83, .62, .16), wide=17.)

PLANETS = ["MERCURY", "VENUS", "EARTH", "MARS", "JUPITER", "SATURN", "URANUS", "NEPTUNE"]
def _names(s):
    p = Page(s, "names", (0., 0., 0.))
    for k, n in enumerate(PLANETS): p.text(4+k*97, 32, n, 13.5, (1., 1., 1.), wide=2.)

BOOK_ROWS = 3
def books(seed=221, width=1.):
    """Three rows of spines across a metre: (row, left, right, height, colour, band)."""
    r = np.random.default_rng(seed); out = []
    cloths = [(.17, .22, .30), (.37, .17, .14), (.60, .55, .46), (.20, .27, .23), (.66, .62, .55), (.44, .35, .21), (.24, .24, .27), (.50, .29, .17), (.30, .37, .42), (.68, .66, .62)]
    for row in range(BOOK_ROWS):
        x = 0.
        while x < width-.012:
            # A run of one series now and then.
            n = int(r.integers(3, 6)) if r.random() < .12 else 1
            w, h, c, k = r.uniform(.014, .046), r.uniform(.19, .285), cloths[r.integers(len(cloths))], r.random()
            for _ in range(n):
                e = min(x+w, width)
                if width-e < .012: e = width
                out.append((row, x, e, h, tuple(np.array(c)*r.uniform(.9, 1.1)), k)); x = e
                if x >= width: break
    return out

def shelf():
    """Those spines a metre across, along u, a row to each third of a metre of v."""
    c = np.full((N, N, 3), .6); weave = band(222, 120, 480, .1); r = rng(223)
    for row, a, b, tall, hue, k in books():
        x0, x1 = int(a*N), max(int(b*N), int(a*N)+4); foot = N-int(row*N/BOOK_ROWS); top = foot-N//BOOK_ROWS
        s = np.s_[top:foot, x0:x1]; c[s] = hue; w = x1-x0; high = int(tall*N)
        ink = np.array([.66, .60, .42]) if sum(hue) < 1.35 else np.array([.16, .17, .20])
        for at, t in ((.07, 3), (.86, 3), (.88, 2)) if k < .6 else ((.12, 14),): y = foot-int(at*high); c[y-t:y, x0+1:x1-1] = c[y-t:y, x0+1:x1-1]*.25+ink*.75
        # A title too small to read: a broken bar up the spine.
        lo, hi = foot-int(.78*high), foot-int(.30*high)
        for y in range(lo, hi, 2):
            if r.random() < .72 and w > 11:
                m = (x0+x1)//2; q = max(1, int(w*.13)); c[y:y+2, m-q:m+q] = c[y:y+2, m-q:m+q]*.3+ink*.7
        round_ = np.clip(np.abs(np.arange(w)-(w-1)/2)/(w/2), 0, 1)
        c[s] *= (1.-.35*round_**6)[None, :, None]
    return c*(1.+.025*weave)[..., None]

def sheet():
    s = np.full((SHEET, SHEET, 3), .5)
    for f in (_site, _lander, _transfer, _stars, _papers, _screens, _names, _signs): f(s)
    return s

# These keep the colours they are drawn in: shaders/expedition/print.gdshader reads them, not a finish.
PRINTS = {"room_print": sheet, "room_books": shelf}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]; out = pathlib.Path(argv[0])
    for name in argv[1:] or [*MAKERS, *PRINTS]:
        if name in MAKERS: write(name, out); continue
        png(out/f"{name}_a.png", PRINTS[name]()); png(out/f"{name}_n.png", np.full((8, 8, 3), .5)); print("SURFACE", name)

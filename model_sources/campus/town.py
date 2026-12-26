"""What the towns' buildings are made of near by: sixteen tiles that one texture array holds, so that a whole
building is one surface of one material (shaders/expedition/town_near.gdshaderinc).

    model_sources/campus/build.sh town tiles [name ...]

A tile's rows go up the wall, or up the slope of a roof: v is height here, where the campus's other tiles count it
down. LAYERS is the order they have in the array. town_kit.py gives a part one of them by name, and the shader's
tables (how large a tile is, how rough) are in the same order.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
from surfaces import concrete as _concrete, paint as _paint, brushed as _brushed, stone as _stone, asphalt as _asphalt
MAKERS.clear()

LAYERS = ["render", "brick", "ashlar", "rubble", "pantile", "slate", "boards", "joinery",
          "concrete", "enamel", "steel", "setts", "encaustic", "granite", "felt", "leaves"]

def courses(seed, heights, widths, size, wobble=0.):
    """Blocks laid in rows. `heights` are the rows' in metres from the bottom, `widths(r, row)` a row's blocks', which are
    drawn out to fill the tile. Gives each pixel its block's number, how far it is from the block's nearest side and end (m),
    where it is in it (m from its lower left), and the block's own size."""
    r = rng(seed); y, x = np.mgrid[0:N, 0:N]*size/N
    if wobble:
        x = x+wobble*band(seed+900, 3, 40, .8); y = y+wobble*band(seed+901, 3, 40, .8)
    x, y = x % size, y % size
    tops = np.cumsum(heights); tops = tops*size/tops[-1]; lows = np.concatenate([[0.], tops[:-1]])
    row = np.clip(np.searchsorted(tops, y, side="right"), 0, len(tops)-1)
    who = np.zeros((N, N), int); u = np.zeros((N, N)); wide = np.zeros((N, N)); count = 0
    for k in range(len(tops)):
        w = np.asarray(widths(r, k), float); w = w*size/w.sum(); ends = np.cumsum(w); from_ = r.random()*size if len(w) else 0.
        on = row == k; at = (x[on]-from_) % size; i = np.clip(np.searchsorted(ends, at, side="right"), 0, len(w)-1)
        who[on] = count+i; u[on] = at-(ends[i]-w[i]); wide[on] = w[i]; count += len(w)
    v = y-lows[row]; high = (tops-lows)[row]
    return who, np.minimum(u, wide-u), np.minimum(v, high-v), u, v, wide, high

def hues(who, seed, how):
    """A slight turn of each block's colour, warm to cold."""
    t = per(who, seed, -1., 1.)[..., None]*how
    return 1.+t*np.array([1., .1, -1.1])

@surface(2.2)
def render():
    """Lime render, floated by hand and painted more than once: long sweeps of the float, hair cracks, and patches made good."""
    sweep = warp(band(701, 2, 22, 1.1), 40*band(702, 1, 5), 40*band(703, 1, 5)); fine = band(704, 60, 420, .5); slow = band(705, 1, 4, 1.)
    d, e, who = cells(706, 7, .95); crack = step(.012, 0., (e-d)+.010*band(707, 8, 90, .6))*(per(who, 708) > .55)
    patch = step(.9, 1.3, band(709, 1, 6, 1.3))
    c = grey(1.+.022*sweep+.020*slow+.014*fine-.16*crack-.035*patch)
    return c, .0007*sweep+.00016*fine-.0009*crack+.0005*patch, .05*sweep+.03*fine-.05*patch

@surface(2.7)
def brick():
    """Flemish bond: a stretcher and a header by turns, 215 and 102 by 65 mm, in a lime mortar struck back a little."""
    def lay(r, k): return [.225, .1125]*8
    r = rng(711); y, x = np.mgrid[0:N, 0:N]*2.7/N
    x = x+.0011*band(712, 6, 120, .7); y = y+.0009*band(713, 6, 120, .7)
    row = np.floor((y % 2.7)/.075).astype(int); at = ((x-.0) % 2.7-(row % 2)*.16875) % 2.7
    pair = np.floor(at/.3375).astype(int); u = at-pair*.3375; head = u >= .225; u = np.where(head, u-.225, u); wide = np.where(head, .1125, .225)
    who = row*32+pair*2+head; v = (y % 2.7)-row*.075
    side = np.minimum(np.minimum(u, wide-u), np.minimum(v, .075-v)); on = step(.0035, .0065, side); edge = step(.012, .005, side)*on
    tone = per(who, 714); burnt = (per(who, 715) > .93); fine = band(716, 60, 460, .4); mid = band(717, 12, 70, .6)
    kiss = step(.6, 1.6, band(718, 10, 60, .7))
    b = grey(.86+.30*tone-.34*burnt+.035*fine+.05*mid-.10*kiss-.10*edge)*hues(who, 719, .055)*np.array([1.05, .97, .93])
    m = grey(1.42+.06*fine+.06*band(720, 2, 30))*np.array([.90, 1.02, 1.16])
    return mix(m, b, on), (.0040+.0009*per(who, 721, -1, 1))*on+.00030*fine*on+.0005*mid*on+.00025*fine, .05*fine-.05*burnt*on+.05*(1-on)

@surface(2.4)
def ashlar():
    """Sawn limestone in courses of 300 mm, its joints a few millimetres and its arrises softened by weather."""
    who, side, bed, u, v, wide, high = courses(731, [.3]*8, lambda r, k: r.uniform(.45, .85, 4), 2.4)
    near = np.minimum(side, bed); on = step(.0016, .0036, near); soft = step(.014, .003, near)*on
    bedding = streaks(732, 2, 60, .7); fine = band(733, 60, 440, .4); pit = step(1.9, 2.8, band(734, 30, 160, .5)); slow = band(735, 1, 6, 1.)
    c = grey(1.+.10*(per(who, 736)-.5)+.022*bedding+.018*fine+.02*slow-.12*pit)*hues(who, 737, .022)
    return mix(grey(.80+.05*fine), c, on), .0022*on-.0007*soft+.00010*fine-.0009*pit*on, .03*fine+.05*pit

@surface(2.6)
def rubble():
    """Field stone squared with a hammer and brought to rough courses, in a wide lime joint."""
    who, side, bed, u, v, wide, high = courses(741, [.17, .24, .13, .21, .18, .26, .14, .22, .16, .25, .15, .20, .29], lambda r, k: r.uniform(.16, .52, 8), 2.6, .011)
    near = np.minimum(side, bed); on = step(.005, .014, near); dome = step(.0, .05, near)
    chip = band(742, 8, 60, .8); fine = band(743, 60, 440, .4)
    face_ = per(who, 744, -1, 1)*(u-.5*wide)+per(who, 745, -1, 1)*(v-.5*high)
    c = grey(.96+.28*(per(who, 746)-.5)+.05*chip+.03*fine)*hues(who, 747, .07)
    return mix(grey(1.16+.05*fine)*np.array([1.02, 1., .94]), c, on), (.010*dome+.0022*chip+.05*face_)*on+.0005*fine, .04*fine+.04*(1-on)

def lapped(seed, rows, cols, size, wobble=0.):
    """A roof's courses: each tile's number, and where in it a point is, from 0 to 1 across and up from its lower edge."""
    y, x = np.mgrid[0:N, 0:N]/N
    y = (y+wobble*band(seed, 3, 60, .7)/size) % 1.
    row = np.floor(y*rows).astype(int); v = y*rows-row; at = x*cols
    return row, v, at

@surface(2.1)
def pantile():
    """Clay pantiles: a roll and a trough to each, every course lapping the one under it."""
    row, v, at = lapped(751, 7, 10, 2.1, .003); i = np.floor(at).astype(int); u = at-i; who = row*10+i
    roll = np.where(u < .42, np.sin(np.pi*u/.42), -.55*np.sin(np.pi*(u-.42)/.58))
    butt = step(.0, .05, v); under = step(.80, 1., v); fine = band(752, 50, 440, .4); mid = band(753, 5, 40, .8)
    lichen = step(1.5, 2.3, band(754, 8, 90, .6))
    c = grey(.98+.34*(per(who, 755)-.5)+.05*mid+.03*fine-.34*under*(1-.5*np.clip(roll, 0, 1))-.16*np.clip(-roll, 0, 1))*hues(who, 756, .06)
    c = mix(c, grey(np.full((N, N), 1.05))*np.array([.92, 1.12, 1.05]), .35*lichen)
    return c, .017*roll+.014*(1-v)*butt+per(who, 757, 0., .003)+.0004*fine, .06*fine+.10*lichen

@surface(2.4)
def slate():
    """Welsh slates, 250 wide and laid to 200, each split a little unlike the next."""
    row, v, at = lapped(761, 12, 9.6, 2.4, .0015); y, x = np.mgrid[0:N, 0:N]/N
    at = (x*10+.5*(row % 2)) % 10; i = np.floor(at).astype(int); u = at-i; who = row*10+i
    gap = step(.006, .016, np.minimum(u, 1-u)); butt = step(0., .03, v); under = step(.86, 1., v)
    cleft = streaks(762, 8, 60, .7); fine = band(763, 50, 440, .4); lichen = step(1.7, 2.4, band(764, 10, 90, .6))
    c = grey((.98+.36*(per(who, 765)-.5)+.03*cleft+.02*fine-.36*under)*(.55+.45*gap))*hues(who, 766, .05)
    c = mix(c, grey(np.full((N, N), 1.5))*np.array([1., 1.04, .92]), .30*lichen)
    return c, (.0065*(1-v)*butt+.0012*per(who, 767))*gap+.0004*cleft+.00012*fine, .08*fine-.10+.16*lichen+.04*per(who, 768, -1, 1)

@surface(1.6)
def boards():
    """Planed boards 160 mm wide with a shadow gap, along u, silvering a little."""
    K = 10; y, x = np.mgrid[0:N, 0:N]; v = (y*K/N) % 1.; row = y*K//N; r = rng(771)
    a, b, tone_ = streaks(772, 5, 380, .35), streaks(773, 1.5, 50, .8), streaks(774, 1.2, 12, .8); push = r.integers(0, N, K)[row]
    on = step(.018, .040, np.minimum(v, 1-v)); tone = r.uniform(-1, 1, K)[row]; at = (x+push) % N
    ky, kx = r.random(26)*N, r.random(26)*N; knot = np.zeros((N, N))
    for q, w in zip(ky, kx):
        dy, dx = np.abs(y-q), np.abs((x-w+N/2) % N-N/2); knot = np.maximum(knot, np.exp(-((dx/11.)**2+(dy/6.)**2)))
    c = grey((1.+.16*tone+.05*a[y, at]+.07*b[y, at]+.04*tone_[y, at]-.35*knot)*(.22+.78*on))*(1.+.02*tone[..., None]*np.array([1., 0., -1.]))
    return c, .007*on+.00012*a[y, at]+.0002*b[y, at], .05*a[y, at]+.05*(1-on)

@surface(1.2)
def joinery():
    """Gloss paint laid on wood by brush: the strokes run along u."""
    s = streaks(781, 7, 260, .3); long_ = streaks(782, 2, 40, .7); haze = band(783, 1, 12, 1.2); chip = step(2.9, 3.4, band(784, 20, 160, .5))
    return grey(1.+.018*long_+.02*haze-.10*chip), .00006*s+.00010*long_-.0003*chip, .05*s+.05*haze+.20*chip

@surface(2.4)
def concrete(): return _concrete()

@surface(1.1)
def enamel(): return _paint()

@surface(.8)
def steel(): return _brushed()

@surface(1.6)
def setts():
    """Granite setts in rows across the way, their tops worn round and sand between."""
    who, side, bed, u, v, wide, high = courses(791, [.1]*16, lambda r, k: r.uniform(.11, .19, 11), 1.6, .003)
    near = np.minimum(side, bed); on = step(.002, .010, near); dome = step(0., .045, near); fine = band(792, 60, 460, .3); mid = band(793, 10, 60, .7)
    c = grey(.98+.34*(per(who, 794)-.5)+.06*fine+.03*mid)*hues(who, 795, .04)
    return mix(grey(.70+.06*fine), c, on), (.009*dome+per(who, 796, 0., .003))*on+.0003*fine, .06*fine-.10*dome

@surface(.8)
def encaustic():
    """Pressed tiles 200 mm square, glazed: a flower of eight petals in a ring, and a quarter ring at each corner. Laid as a frieze
    of two patterns."""
    y, x = np.mgrid[0:N, 0:N]*4./N; i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x-i-.5, y-j-.5
    r = np.hypot(u, v); a = np.arctan2(v, u); w = .006
    cream, teal, rose, ochre = np.array([1.55, 1.50, 1.34]), np.array([.38, .82, .84]), np.array([1.30, .52, .48]), np.array([1.45, 1.04, .42])
    inside = lambda f: step(w, -w, f)
    c = np.ones((N, N, 3))*cream
    petal = r-(.10+.17*np.abs(np.cos(4*a))**.6); corner = np.hypot(np.abs(u)-.5, np.abs(v)-.5)
    c = mix(c, np.ones((N, N, 3))*teal, inside(np.abs(r-.36)-.035)); c = mix(c, np.ones((N, N, 3))*rose, inside(petal)); c = mix(c, np.ones((N, N, 3))*ochre, inside(r-.075))
    c = mix(c, np.ones((N, N, 3))*teal, inside(corner-.19)); c = mix(c, np.ones((N, N, 3))*cream, inside(corner-.13)); c = mix(c, np.ones((N, N, 3))*rose, inside(corner-.075))
    who = j*4+i; joint = step(.485, .492, np.maximum(np.abs(u), np.abs(v))); fine = band(801, 40, 300, .5); slow = band(802, 1, 12, 1.)
    c = mix(c*(1.+.10*(per(who, 803)-.5)+.02*slow)[..., None], grey(np.full((N, N), .72)), joint)
    raised = inside(petal)*.0010+inside(np.abs(r-.36)-.035)*.0008
    return c, blur(raised, 1.5)-.0016*joint+per(who, 804, 0., .0005), -.02+.03*slow+.35*joint+.02*fine

@surface(1.2)
def granite(): return _stone()

@surface(1.4)
def felt(): return _asphalt()

@surface(.9)
def leaves():
    """Clipped leaves, a few in flower."""
    import scenery
    s = scenery.Sheet(N, True); r = rng(811)
    for layer, count in ((.42, 900), (.70, 900), (1., 1000)):
        for _ in range(count):
            q = layer*r.uniform(.8, 1.2)
            s.leaf(r.random()*N, r.random()*N, r.random()*2*np.pi, r.uniform(48, 84), r.uniform(15, 26), np.array([.75, 1.15, .42])*q*r.uniform(.85, 1.15), (r.uniform(-.5, .5), r.uniform(-.5, .5)))
    c = np.where(s.a[..., None] > .01, s.rgb/np.maximum(s.a, .01)[..., None], np.array([.12, .16, .08]))
    lum = blur(c.mean(-1), 3)
    return c, .010*lum/lum.max()+.002*c.mean(-1)/c.mean(), .02*band(812, 40, 300, .5)

if __name__ == "__main__":
    MAKERS.pop("green_hedge", None)
    argv = sys.argv[sys.argv.index("--")+1:]; out = pathlib.Path(argv[0])
    for name in argv[1:] or LAYERS: write(name, out)

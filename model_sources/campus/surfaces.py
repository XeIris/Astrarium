"""Tileable surfaces for the campus: colour, relief and roughness, from noise and geometry.

    model_sources/campus/build.sh surfaces [name ...]

Every surface is an N x N tile whose edges meet, because the
noise is shaped in the frequency domain and everything placed on it wraps. A maker returns
(colour, height, rough): colour is relative, 1 where the finish's own tint should show
unchanged; height is in metres over a tile of `size` metres; rough is a difference from the
finish's roughness. Two files come out: NAME_a (colour, halved) and NAME_n (normal x and y,
roughness round .5). shaders/expedition/finish.gdshaderinc reads them back.
"""
import sys, zlib, struct, pathlib
import numpy as np

N = 1024
MAKERS = {}

def surface(size):
    """Register a maker for a tile `size` metres across."""
    def wrap(f):
        MAKERS[f.__name__] = (f, size)
        return f
    return wrap

def rng(seed):
    return np.random.default_rng(seed)

_f = np.fft.fftfreq(N)*N
FX, FY = np.meshgrid(_f, _f)

def norm(a):
    a = a-a.mean()
    return a/(a.std()+1e-12)

def shaped(seed, gain):
    """Noise whose spectrum is `gain`, zero mean and unit deviation. Tiles."""
    spec = np.fft.fft2(rng(seed).standard_normal((N, N)))*gain
    return norm(np.real(np.fft.ifft2(spec)))

def band(seed, low, high, slope=1.):
    """Noise with features between N/high and N/low pixels, falling as 1/f^slope."""
    f = np.hypot(FX, FY)
    g = np.where((f >= low) & (f <= high), 1./np.maximum(f, 1.)**slope, 0.)
    return shaped(seed, g)

def streaks(seed, along, across, slope=.6):
    """Noise drawn out along x: up to `along` cycles a tile that way, `across` the other."""
    g = np.exp(-(FX/along)**2)*np.where(np.abs(FY) <= across, 1., 0.)/np.maximum(np.abs(FY), 1.)**slope
    g[0, :] = 0.
    return shaped(seed, g)

def blur(a, px):
    return np.real(np.fft.ifft2(np.fft.fft2(a)*np.exp(-2.*(np.pi*px*np.hypot(FX, FY)/N)**2)))

def warp(a, dx, dy):
    """Sample `a` at an offset in pixels, wrapping."""
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x, y = x+dx, y+dy
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    u, v = x-x0, y-y0
    s = lambda i, j: a[j % N, i % N]
    return (s(x0, y0)*(1-u)+s(x0+1, y0)*u)*(1-v)+(s(x0, y0+1)*(1-u)+s(x0+1, y0+1)*u)*v

def cells(seed, across, jitter=1.):
    """Voronoi over `across` x `across` cells: nearest and second distance in cells, and the cell's id."""
    r = rng(seed)
    c = np.stack([r.random((across, across)), r.random((across, across))], -1)*jitter+(1-jitter)*.5
    y, x = np.mgrid[0:N, 0:N]*across/N
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    d1 = np.full((N, N), 9.); d2 = np.full((N, N), 9.); who = np.zeros((N, N), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jx, jy = (ix+ox) % across, (iy+oy) % across
            p = c[jy, jx]
            d = np.hypot(ix+ox+p[..., 0]-x, iy+oy+p[..., 1]-y)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            who = np.where(near, jy*across+jx, who)
            d1 = np.where(near, d, d1)
    return d1, d2, who

def per(who, seed, low=0., high=1.):
    """A random value for each cell."""
    return rng(seed).uniform(low, high, who.max()+1)[who]

def step(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3-2*t)

def grey(v):
    return np.repeat(v[..., None], 3, -1)

def mix(a, b, t):
    return a+(b-a)*(t[..., None] if np.ndim(a) == 3 and np.ndim(t) == 2 else t)

def scratches(seed, count, length, width=.7):
    """Fine straight hairlines, 0 to 1. Lengths in pixels."""
    out = np.zeros((N, N)); r = rng(seed)
    for _ in range(count):
        x, y, a, l = r.random()*N, r.random()*N, r.random()*np.pi, length*r.uniform(.3, 1.)
        t = np.arange(0, l, .5); k = r.uniform(.3, 1.)*np.sin(np.pi*t/l)
        xs, ys = (x+t*np.cos(a)).astype(int) % N, (y+t*np.sin(a)).astype(int) % N
        out[ys, xs] = np.maximum(out[ys, xs], k)
    return np.clip(blur(out, width)*2., 0., 1.)

# ---- the shared set

@surface(2.4)
def concrete():
    cloud = band(1, 1, 12, 1.4); mid = band(2, 8, 60, 1.); fine = band(3, 60, 420, .5)
    d, _, who = cells(4, 90)
    pit = step(.16, .05, d)*(per(who, 5) > .80)
    c = grey(1.+.055*cloud+.035*mid+.03*fine-.30*pit)*np.array([1.01, 1., .985])
    return c, .0006*mid+.00016*fine-.0024*pit, .05*cloud+.03*fine+.1*pit

@surface(1.6)
def plaster():
    sweep = warp(band(11, 3, 26, 1.2), 26*band(12, 1, 6), 26*band(13, 1, 6)); fine = band(14, 90, 400, .4)
    return grey(1.+.018*sweep+.012*fine), .00035*sweep+.00010*fine, .03*sweep+.02*fine

@surface(1.2)
def stone():
    """Honed granite: pale and dark grains, a few of them glassy."""
    d, e, who = cells(21, 170); v = per(who, 22); cloud = band(23, 1, 9, 1.3); fine = band(24, 100, 480, .3)
    grain = np.where(v > .90, -.36, np.where(v < .28, .13, 0.))*step(0., .22, e-d)
    c = grey(1.+grain+.035*cloud+.03*fine)*(1.+.02*per(who, 25, -1, 1)[..., None]*np.array([1., 0., -1.]))
    return c, .00012*fine-.00025*step(.10, 0., e-d), np.where(v > .90, -.10, .02)+.03*cloud

@surface(1.)
def terrazzo():
    """Marble chips of three sizes ground flush in a pale cement."""
    c = np.ones((N, N, 3))*(1.+.02*band(31, 40, 400, .4))[..., None]; rough = np.full((N, N), .05); h = np.zeros((N, N))
    hues = np.array([[.62, .60, .58], [1.16, 1.12, 1.06], [.92, .72, .60], [.70, .76, .78], [1.05, .96, .80], [.42, .42, .44]])
    for k, (across, share) in enumerate([(64, .35), (30, .42), (15, .40)]):
        d, e, who = cells(32+k, across, .9)
        size = per(who, 40+k, .24, .50)+.022*band(44+k, 20, 120, .8)
        edge = 1.6*across/N
        chip = step(size+edge, size-edge, d)*(per(who, 48+k) < share)
        tint = hues[(per(who, 52+k)*len(hues)).astype(int)]*per(who, 56+k, .90, 1.10)[..., None]
        c = mix(c, tint*(1.+.05*band(60+k, 10, 90, .8))[..., None], chip)
        rough = mix(rough, np.full((N, N), -.06), chip); h = mix(h, np.full((N, N), .00006), chip)
    return c, h, rough

@surface(1.3)
def wood():
    """Flat-sawn oak: u runs along the grain."""
    y, x = np.mgrid[0:N, 0:N]/N
    bend = blur(streaks(71, 1.2, 4, .9), 8); f = 34.
    ring = (f*y+2.1*bend+.10*streaks(75, 5, 60, .8)) % 1.
    # Late wood darkens slowly and stops at once.
    late = step(.25, .92, ring)*step(1., .94, ring)*(.55+.45*step(-1., 1., streaks(76, 2, 30, .5))); pores = step(.9, 2.6, streaks(72, 26, 420, 0.)); fibre = streaks(73, 7, 460, .25)
    tone = streaks(74, 1.5, 10, .8)
    v = 1.+.05*tone-.16*late+.035*fibre-.24*pores*(.35+.65*late)
    c = grey(v)*np.stack([1.+.02*late, 1.-.02*late, 1.-.075*late], -1)
    return c, .00005*fibre-.00022*pores+.00006*late, .05*fibre+.08*pores-.04*late

@surface(.2)
def cloth():
    """A two-over-two twill in a mixed yarn. 64 threads each way."""
    T = 64; y, x = np.mgrid[0:N, 0:N]*T/N
    wx, wy = x+.10*band(81, 6, 50), y+.10*band(82, 6, 50)
    i, j = np.floor(wx).astype(int), np.floor(wy).astype(int); u, v = wx-i-.5, wy-j-.5
    over = ((i+j) % 4) < 2
    warp_, weft = np.sqrt(np.clip(1.-(2*u)**2, 0, 1)), np.sqrt(np.clip(1.-(2*v)**2, 0, 1))
    h = np.where(over, .62*warp_+.38*np.cos(np.pi*v)*warp_, .62*weft+.38*np.cos(np.pi*u)*weft)
    yarn = np.where(over, rng(83).uniform(-1, 1, T)[i % T], rng(84).uniform(-1, 1, T)[j % T])
    fuzz = band(85, 150, 500, .1)
    c = grey(.70+.42*h+.06*yarn+.04*fuzz+.03*band(86, 2, 14))
    return c/c.mean(), .00026*h+.00002*fuzz, .02*fuzz

@surface(.9)
def carpet():
    """Loop pile in a flecked yarn."""
    d, e, who = cells(91, 150, .75); h = np.clip(1.-(1.5*d)**2, 0, 1)
    fleck = per(who, 92); v = .66+.46*h+np.where(fleck > .82, .16, np.where(fleck < .16, -.15, 0.))+.035*band(93, 1, 12)
    c = grey(v); return c/c.mean(), .0016*h, .03*band(94, 60, 400, .2)

@surface(.8)
def brushed():
    """Metal ground along u."""
    s = streaks(101, 6, 500, .12); long_ = streaks(102, 2, 90, .4)
    return grey(1.+.05*s+.035*long_), .000022*s, .10*s+.05*long_

@surface(1.1)
def paint():
    """Sprayed enamel: a fine peel, and a little dust and handling."""
    peel = band(111, 60, 190, .4); haze = band(112, 1, 14, 1.2); cut = scratches(113, 90, 160)
    return grey(1.+.012*haze+.006*peel), .000022*peel-.00001*cut, .05*haze+.12*cut

@surface(.5)
def rubber():
    d, _, who = cells(121, 26, 0.); stud = step(.36, .24, d); fine = band(122, 80, 480, .2)
    return grey(1.+.05*stud+.03*fine), .0011*stud+.00004*fine, -.06*stud+.04*fine

@surface(.6)
def vinyl():
    """Grained hide."""
    d, e, who = cells(131, 62, .95); crease = step(.13, 0., e-d); fine = band(132, 60, 420, .4)
    return grey(1.-.13*crease+.02*fine+.02*band(133, 1, 10)), -.00030*blur(crease, 1.2)+.00002*fine, .10*crease+.02*fine

@surface(1.4)
def asphalt():
    d, e, who = cells(141, 120); v = per(who, 142); s = step(.52, .30, d)*(v > .25); fine = band(143, 60, 480, .3)
    c = grey(.80+s*(.16+.42*per(who, 144))+.06*fine+.05*band(145, 1, 10, 1.2))*(1.+.03*per(who, 146, -1, 1)[..., None]*np.array([1., 0., -1.]))
    return c/c.mean(), .0019*s*(.6+.4*v)+.00015*fine, -.08*s+.05*fine

@surface(.6)
def acoustic():
    """A ceiling board perforated on a 25 mm grid."""
    d, _, _ = cells(151, 24, 0.); hole = step(.21, .16, d); fine = band(152, 90, 480, .3)
    return grey(1.-.82*hole+.008*fine), -.0022*hole+.00003*fine, .2*hole

def png(path, rgb):
    a = (np.clip(rgb, 0., 1.)*255.+.5).astype(np.uint8)
    raw = b"".join(b"\0"+row.tobytes() for row in a)
    chunk = lambda t, d: struct.pack(">I", len(d))+t+d+struct.pack(">I", zlib.crc32(t+d))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB", a.shape[1], a.shape[0], 8, 2, 0, 0, 0))+chunk(b"IDAT", zlib.compress(raw, 1))+chunk(b"IEND", b""))

def write(name, out):
    make, size = MAKERS[name]
    colour, height, rough = make()
    # Every tile's colour averages 1, so a finish's tint is what it measures from a distance.
    colour = colour/colour.reshape(-1, 3).mean(0)
    px = size/N
    dx = (np.roll(height, -1, 1)-np.roll(height, 1, 1))/(2*px)
    dy = (np.roll(height, -1, 0)-np.roll(height, 1, 0))/(2*px)
    k = 1./np.sqrt(dx*dx+dy*dy+1.)
    png(out/f"{name}_a.png", colour*.5)
    png(out/f"{name}_n.png", np.stack([-dx*k*.5+.5, dy*k*.5+.5, .5+rough], -1))
    print("SURFACE", name, "slope %.2f" % np.hypot(dx, dy).std(), "colour %.2f..%.2f" % (colour.min(), colour.max()))

def main(argv):
    out = pathlib.Path(argv[0]); names = argv[1:] or list(MAKERS)
    for name in names: write(name, out)

if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--")+1:])

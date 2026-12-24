"""The green's own tiles: leaves, bark, turf, gravel, rock, clouds and ripples.

    model_sources/campus/build.sh maps scenery [name ...]

Leaves, blades and needles are painted one by one, so that what the shaders cut out is a leaf and not
a noise. A painted tile has alpha, and its _n holds how much light comes through in blue. The far
trees (green_far) are pictures of the models in scenery_props.py, which writes them.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
import surfaces
MAKERS.clear()

def png4(path, rgba):
    a = (np.clip(rgba, 0., 1.)*255.+.5).astype(np.uint8)
    raw = b"".join(b"\0"+row.tobytes() for row in a)
    chunk = lambda t, d: struct.pack(">I", len(d))+t+d+struct.pack(">I", zlib.crc32(t+d))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", struct.pack(">IIBBBBB", a.shape[1], a.shape[0], 8, 6, 0, 0, 0))+chunk(b"IDAT", zlib.compress(raw, 1))+chunk(b"IEND", b""))

def half(a):
    return .25*(a[0::2, 0::2]+a[1::2, 0::2]+a[0::2, 1::2]+a[1::2, 1::2])

def spread(rgb, a, rounds=9):
    """Carry the colour of what is painted out over what is not, so that a mipmap has no fringe."""
    out, w = rgb*a[..., None], a.copy()
    lo, wl = out, w
    stack = []
    while min(lo.shape[:2]) > 1:
        stack.append((lo, wl)); lo, wl = half(lo), half(wl)
    fill = lo/np.maximum(wl, 1e-6)[..., None]
    for lo, wl in reversed(stack):
        fill = np.repeat(np.repeat(fill, 2, 0), 2, 1)
        own = lo/np.maximum(wl, 1e-6)[..., None]; k = np.clip(wl*4., 0., 1.)[..., None]
        fill = fill*(1-k)+own*k
    return fill

class Sheet:
    """Something to paint leaves on, `n` pixels square. With `wrap` its edges meet."""
    def __init__(self, n, wrap=False):
        self.n, self.wrap = n, wrap
        self.rgb = np.zeros((n, n, 3)); self.a = np.zeros((n, n)); self.nx = np.zeros((n, n)); self.ny = np.zeros((n, n))
        self.through = np.zeros((n, n))

    def patch(self, x, y, r):
        n = self.n; x0, x1, y0, y1 = int(x-r), int(x+r)+2, int(y-r), int(y+r)+2
        if not self.wrap: x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, n), min(y1, n)
        if x1 <= x0 or y1 <= y0: return None
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        return gx, gy, gy % n, gx % n

    def leaf(self, x, y, angle, long, wide, tone, tilt=(0., 0.), kind="ovate", veins=.14, shade=.34):
        """One leaf whose stalk is at x, y and whose tip points along `angle`. `tone` is its colour."""
        got = self.patch(x+.5*long*np.cos(angle), y+.5*long*np.sin(angle), .62*long+3)
        if got is None: return
        gx, gy, iy, ix = got; c, s = np.cos(angle), np.sin(angle)
        u = ((gx-x)*c+(gy-y)*s)/long; v = (-(gx-x)*s+(gy-y)*c)/wide
        t = np.clip(u, 0., 1.)
        w = np.sin(np.pi*t**(.72 if kind == "ovate" else .9))**(.75 if kind == "ovate" else 1.)
        if kind == "ovate": w = w*(1.+.05*np.abs((t*13.) % 1.-.5))
        d = (w-np.abs(v))*wide; ok = (u > 0) & (u < 1)
        cover = np.clip(d+.5, 0., 1.)*ok
        # It darkens what it lies over.
        drop = np.clip(.5+(w*1.1+.16-np.abs(v-.10))*2.2, 0., 1.)*np.clip(1.6-np.abs(u-.5)*2.2, 0., 1.)*shade
        self.rgb[iy, ix] *= (1.-drop*(1.-cover))[..., None]
        rib = np.exp(-(v*wide/1.5)**2); side = np.abs(((t*8.-np.abs(v)*1.7) % 1.)-.5)*2.
        v_ = np.exp(-((1.-side)/.16)**2)*(np.abs(v) < w*.92)
        lum = 1.+veins*(1.6*rib+.55*v_)-.10*np.clip(np.abs(v)/np.maximum(w, .05), 0, 1)+.10*(t-.5)
        col = np.asarray(tone)*lum[..., None]
        k = cover[..., None]
        self.rgb[iy, ix] = self.rgb[iy, ix]*(1-k)+col*k
        fold = np.sign(v)*.30+.10*np.sin(t*8.*2*np.pi)*np.sign(v)*0.
        nx = tilt[0]-s*fold; ny = tilt[1]+c*fold
        self.nx[iy, ix] = self.nx[iy, ix]*(1-cover)+nx*cover; self.ny[iy, ix] = self.ny[iy, ix]*(1-cover)+ny*cover
        under = self.a[iy, ix]
        self.through[iy, ix] = self.through[iy, ix]*(1-cover)+cover*np.clip((1.-.62*under)*(1.-.45*rib), 0., 1.)
        self.a[iy, ix] = np.maximum(under, cover)

    def stem(self, points, r0, r1, tone):
        """A twig through points, r0 to r1 pixels thick."""
        m = len(points)-1
        for i in range(m):
            (ax, ay), (bx, by) = points[i], points[i+1]; l = np.hypot(bx-ax, by-ay)
            if l < 1e-6: continue
            got = self.patch((ax+bx)/2, (ay+by)/2, l/2+r0+2)
            if got is None: continue
            gx, gy, iy, ix = got; ux, uy = (bx-ax)/l, (by-ay)/l
            t = np.clip(((gx-ax)*ux+(gy-ay)*uy)/l, 0, 1); r = r0+(r1-r0)*(i+t)/m
            off = -(gx-ax)*uy+(gy-ay)*ux
            d = np.hypot(gx-ax-t*l*ux, gy-ay-t*l*uy); cover = np.clip(r-d+.5, 0, 1); k = cover[..., None]
            self.rgb[iy, ix] = self.rgb[iy, ix]*(1-k)+np.asarray(tone)*(1.1-.5*np.clip(d/np.maximum(r, .1), 0, 1))[..., None]*k
            q = np.clip(off/np.maximum(r, .1), -1, 1)*.7
            self.nx[iy, ix] = self.nx[iy, ix]*(1-cover)-uy*q*cover; self.ny[iy, ix] = self.ny[iy, ix]*(1-cover)+ux*q*cover
            self.through[iy, ix] *= 1-cover
            self.a[iy, ix] = np.maximum(self.a[iy, ix], cover)

    def done(self):
        """(RGBA with colour halved, normal and light through), at half the size painted."""
        a = half(self.a); rgb = half(self.rgb*self.a[..., None])/np.maximum(a, 1e-4)[..., None]
        rgb = spread(rgb, a); w = np.maximum(a, 1e-4)
        nx, ny, th = half(self.nx*self.a)/w, half(self.ny*self.a)/w, half(self.through*self.a)/w
        n = np.stack([.5+.5*np.clip(nx, -1, 1), .5-.5*np.clip(ny, -1, 1), th], -1)
        return rgb, a, n

def arc(x, y, angle, long, bend, n=12, sag=0.):
    """Points of a twig starting at x, y toward `angle`, turning by `bend` on the way."""
    out = [(x, y)]
    for i in range(n):
        a = angle+bend*(i+.5)/n
        x, y = x+long/n*np.cos(a), y+long/n*np.sin(a)+sag*(i/n)**2; out.append((x, y))
    return out

GREENS = np.array([[.97, 1.0, .86], [1.03, 1.03, .86], [.91, .99, .90], [1.09, 1.07, .80], [.96, 1.01, .94]])

def tone_of(r, spread_=.13):
    g = GREENS[r.integers(len(GREENS))]
    return g*(1.+spread_*r.standard_normal())*(1.+.012*r.standard_normal(3))

def spray(seed, size, leaves, long, wide, twigs, sag, kind="ovate"):
    """A leafy branch end growing up from the bottom middle of a square of `size` pixels. y is down."""
    s = Sheet(size); r = rng(seed); bark = np.array([.62, .50, .38])
    main = arc(size*.5, size*.995, -np.pi/2+r.uniform(-.12, .12), size*.80, r.uniform(-.35, .35))
    spots = []
    for k in range(twigs):
        f = .10+.86*k/(twigs-1); p = main[min(int(f*12), 12)]; side = 1 if k % 2 else -1
        a = -np.pi/2+side*r.uniform(.55, 1.15)*(1.-.35*f)
        l = size*(.44*np.sin(np.pi*(.16+.74*f))+.05)*r.uniform(.85, 1.1)
        t = arc(p[0], p[1], a, l, side*r.uniform(.1, .6), sag=sag)
        s.stem(t, size*.0042, size*.0016, bark)
        for i in range(2, len(t)): spots.append((t[i], t[i-1], i/len(t)))
    s.stem(main, size*.0085, size*.002, bark)
    for i in range(3, len(main)): spots.append((main[i], main[i-1], i/len(main)))
    # The lowest are painted first and are the darkest.
    order = r.permutation(leaves)
    for n, k in enumerate(order):
        p, q, f = spots[k % len(spots)]; way = np.arctan2(p[1]-q[1], p[0]-q[0])
        a = way+(1 if r.random() < .5 else -1)*r.uniform(.25, 1.25)+.35*sag/10.
        up = n/leaves; g = tone_of(r)*(.52+.56*up)
        l = long*r.uniform(.72, 1.18)
        s.leaf(p[0]+r.normal(0, size*.012), p[1]+r.normal(0, size*.012), a, l, wide*l/long*r.uniform(.75, 1.05), g,
            (r.normal(0, .28), r.normal(0, .28)), kind)
    return s.done()

def bough(seed, size):
    """A spruce branch seen from above, its tip at the top, its twigs clothed in needles."""
    s = Sheet(size); r = rng(seed); bark = np.array([.50, .36, .26]); needles = []
    main = arc(size*.5, size*.995, -np.pi/2, size*.95, r.uniform(-.1, .1), 24)
    twigs = [(main, 1.)]
    for k in range(34):
        f = .05+.90*k/33; p = main[min(int(f*24), 24)]; side = 1 if k % 2 else -1
        l = size*(.40*(1.-f)**.72+.045)*r.uniform(.82, 1.1)
        t = arc(p[0], p[1], -np.pi/2+side*r.uniform(.86, 1.12), l, -side*r.uniform(.15, .45), 12); twigs.append((t, .7))
        for m in range(2, 11, 2):
            q = t[m]; w = 1 if m % 4 else -1; a = np.arctan2(t[m][1]-t[m-1][1], t[m][0]-t[m-1][0])
            twigs.append((arc(q[0], q[1], a+w*r.uniform(.6, .9), l*.34*(1.-m/13), 0., 6), .5))
    for t, w in twigs: s.stem(t, size*.006*w, size*.0016, bark)
    for t, w in twigs:
        for i in range(1, len(t)):
            (ax, ay), (bx, by) = t[i-1], t[i]; l = np.hypot(bx-ax, by-ay); way = np.arctan2(by-ay, bx-ax)
            for k in range(int(l/(size*.0015))):
                f = r.random(); side = 1 if r.random() < .5 else -1
                needles.append((ax+(bx-ax)*f, ay+(by-ay)*f, way+side*r.uniform(.35, 1.0), size*.024*r.uniform(.7, 1.15), (i-1+f)/len(t)))
    order = r.permutation(len(needles))
    for n, k in enumerate(order):
        x, y, a, l, f = needles[k]; up = n/len(needles)
        g = np.array([.80, 1.02, .82])*(.50+.55*up+.18*f*f)*(1.+.12*r.standard_normal())
        s.stem([(x, y), (x+l*np.cos(a), y+l*np.sin(a))], size*.0019, size*.0011, g)
        got = s.patch(x+.5*l*np.cos(a), y+.5*l*np.sin(a), 2)
        if got: s.through[got[2], got[3]] = .5
    return s.done()

@surface(1.)
def green_leaves():
    """Four branch ends: two broad, one small-leaved, and a spruce bough."""
    S = 2048
    parts = [spray(201, S, 230, 200, 74, 13, 26.), spray(202, S, 250, 176, 62, 15, 14.), spray(203, S, 720, 92, 36, 21, 44.), bough(204, S)]
    out = np.zeros((2048, 2048, 4)); nrm = np.zeros((2048, 2048, 3))
    for k, (rgb, a, n) in enumerate(parts):
        y, x = (k//2)*1024, (k % 2)*1024
        # A clear margin, or neighbours show at the edges of the coarser mipmaps.
        m = np.zeros((1024, 1024)); m[10:1018, 10:1014] = 1.; m[1000:, 480:544] = 1.
        lum = (rgb*(a > .5)[..., None]).sum()/3./max((a > .5).sum(), 1)
        out[y:y+1024, x:x+1024] = np.dstack([rgb/lum*.5, np.maximum(a*m, .008)]); nrm[y:y+1024, x:x+1024] = n
    return out, nrm

@surface(.7)
def green_hedge():
    """The face of a clipped hedge: small leaves over dark gaps, a few of them cut across."""
    s = Sheet(2048, True); r = rng(211); s.rgb[:] = np.array([.16, .17, .11]); s.a[:] = 1.; n = 2600
    for k in range(n):
        up = k/n; g = tone_of(r, .15)*(.26+.86*up**.8); l = 112*r.uniform(.6, 1.15)
        s.leaf(r.random()*2048, r.random()*2048, r.random()*6.283, l, l*.33, g, (r.normal(0, .38), r.normal(0, .38)), shade=.42)
        if k % 9 == 0: s.stem(arc(r.random()*2048, r.random()*2048, r.random()*6.283, 150, r.uniform(-.6, .6), 5), 4., 2., np.array([.42, .34, .24])*(.4+.6*up))
    rgb, a, nr = s.done()
    v = rgb.mean(-1)
    # Alpha is how far out the leaves stand, which is what the outline is cut by.
    return np.dstack([rgb/rgb.mean()*.5, np.clip(.5+.28*norm(blur(v, 2.5)), 0., 1.)]), nr

@surface(1.1)
def green_bark():
    """Furrowed bark, u up the stem: ridges that part and join again."""
    y, x = np.mgrid[0:N, 0:N]/N
    wander = blur(streaks(221, 5, 7, .6), 5)*.0085+blur(streaks(222, 12, 18, .5), 3)*.0030
    # Ridges are the cells of a stretched mesh, so that a furrow forks round each.
    d1, d2, who = stretched(223, 6, 24, wander*N)
    furrow = step(.30, .0, d2-d1+.05*band(228, 20, 120, .8)); plate = per(who, 224)
    grain = streaks(225, 26, 240, .3); flake = band(226, 16, 120, .8); moss = step(.3, 1.6, band(227, 2, 14, 1.2))
    h = .0085*(1.-furrow)*(.7+.5*plate)+.0011*grain+.0010*flake
    c = grey(1.04+.10*(plate-.5)+.06*grain+.06*flake-.62*furrow)*np.array([1.03, 1., .95])
    c = mix(c, c*np.array([.90, 1.03, .84]), moss*.5)
    return c, h, .05*flake+.06*furrow

def stretched(seed, along, across, push):
    """Voronoi over `along` x `across` cells in u and v, sampled `push` pixels to the side."""
    r = rng(seed); c = r.random((across, along, 2))
    y, x = np.mgrid[0:N, 0:N].astype(float); y = (y+push)*across/N; x = x*along/N
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    d1 = np.full((N, N), 9.); d2 = np.full((N, N), 9.); who = np.zeros((N, N), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jx, jy = (ix+ox) % along, (iy+oy) % across; p = c[jy, jx]
            d = np.hypot((ix+ox+p[..., 0]-x)*.8, iy+oy+p[..., 1]-y)
            near = d < d1; d2 = np.where(near, d1, np.minimum(d2, d)); who = np.where(near, jy*along+jx, who); d1 = np.where(near, d, d1)
    return d1, d2, who

def splat(n, x, y, z, *values):
    """Draw points on an n x n tile, the highest on top. Returns z and each value where they fell, else None's zero."""
    order = np.argsort(z, kind="stable"); i = (np.floor(y[order]).astype(int) % n)*n+np.floor(x[order]).astype(int) % n
    out = []
    for v in (z, *values):
        a = np.zeros((n*n,)+v.shape[1:]); a[i] = v[order]; out.append(a.reshape((n, n)+v.shape[1:]))
    hit = np.zeros(n*n); hit[i] = 1.
    return hit.reshape(n, n), out

def blades(seed, count, long, wide, lean, n):
    """Points on `count` grass blades seen from above: x, y, height, colour, normal."""
    r = rng(seed); A, B = 44, 7
    x, y = r.random(count)*n, r.random(count)*n; a = r.random(count)*6.283; l = long*r.uniform(.5, 1.25, count); up = r.uniform(.25, 1., count)
    bend = r.normal(0, .5, count); t = np.linspace(0, 1, A)[None, :, None]; s = np.linspace(-1, 1, B)[None, None, :]
    e = lambda v: v[:, None, None]
    way = e(a)+e(bend)*t; w = wide*np.sqrt(1.-t*.96)*e(r.uniform(.7, 1.2, count))
    px = e(x)+e(l)*t*np.cos(way)-w*s*np.sin(way)+lean*t*t; py = e(y)+e(l)*t*np.sin(way)+w*s*np.cos(way)
    # Highest where it arches over, so that tips lie on the neighbours' feet.
    z = e(up)*(1.-(t*1.25-.55)**2)+.04*(1.-s*s)
    hue = np.array([[.92, 1.03, .62], [1.10, 1.08, .70], [.78, .98, .66], [1.45, 1.26, .86]])[np.searchsorted([.52, .80, .965], r.random(count))]
    c = hue[:, None, None, :]*(.30+.78*np.clip(z, 0, 1.1))[..., None]*(1.+.12*r.standard_normal(count))[:, None, None, None]*(1.+.10*(1.-np.abs(s))*0.+.06*np.sign(s))[..., None]
    nx = -np.sin(way)*s*.55+np.cos(way)*(t*1.25-.55)*.8; ny = np.cos(way)*s*.55+np.sin(way)*(t*1.25-.55)*.8
    flat = lambda v: np.broadcast_to(v, z.shape).reshape(-1)
    return flat(px), flat(py), flat(z), c.reshape(-1, 3), np.stack([flat(nx), flat(ny)], -1)

def sward(seed, count, long, extra=()):
    n = 2048; x, y, z, c, m = blades(seed, count, long, 3.4, 0., n)
    for p in extra: x, y, z, c, m = [np.concatenate(q) for q in zip((x, y, z, c, m), p)]
    hit, (h, col, nr) = splat(n, x, y, z, c, m)
    soil = np.array([.30, .25, .17])*(1.+.2*rng(seed+1).standard_normal((n, n)))[..., None]*.55
    col = np.where(hit[..., None] > 0, col, soil)
    col, h, nr = half(col), half(h), half(nr)
    return col, h, nr

def clover(seed, patches, n):
    """Trefoils lying over the grass, each with its pale chevron."""
    r = rng(seed); out = [[], [], [], [], []]
    g = np.linspace(-1, 1, 30); gx, gy = np.meshgrid(g, g); on = gx**2+gy**2 < 1.
    gx, gy = gx[on], gy[on]
    for k in range(patches):
        x, y, a, big, up = r.random()*n, r.random()*n, r.random()*6.283, r.uniform(15., 26.), r.uniform(.7, 1.15); tone = np.array([.70, 1.0, .62])*(1.+.12*r.standard_normal())
        for j in range(3):
            b = a+j*2.094; cx, cy = x+big*np.cos(b), y+big*np.sin(b); u = gx*np.cos(b)+gy*np.sin(b)
            rad = np.hypot(gx+np.cos(b)*.5, gy+np.sin(b)*.5); mark = np.exp(-((rad-.95)/.13)**2)
            for q, v in zip(out, (cx+gx*big, cy+gy*big, np.full(gx.shape, up)+.02*u, (tone*(.80+.12*u)[:, None])*(1.+.45*mark)[:, None], np.stack([gx*.35, gy*.35], -1))): q.append(v)
    return [np.concatenate(q) for q in out]

@surface(.8)
def green_turf():
    """Mown grass from above. Alpha is height, and _n has slow noise in blue for whatever is laid by place."""
    col, h, nr = sward(231, 26000, 74.); slow = .5+.19*band(235, 1, 14, 1.25)
    return np.dstack([col/col.mean()*.5, np.clip(h, 0, 1)]), np.dstack([.5+.5*nr[..., 0], .5-.5*nr[..., 1], slow])

@surface(.8)
def green_clover():
    """Grass with clover through it."""
    col, h, nr = sward(241, 19000, 80., (clover(243, 620, 2048),))
    return np.dstack([col/col.mean()*.5, np.clip(h, 0, 1)]), np.dstack([.5+.5*nr[..., 0], .5-.5*nr[..., 1], .5+.0*h])

@surface(1.)
def green_gravel():
    """Rounded stones of three sizes bedded in their own fines. Alpha is height."""
    h = np.zeros((N, N)); c = np.ones((N, N, 3))*(.74+.07*band(251, 60, 480, .3)+.05*band(252, 2, 20, 1.))[..., None]*np.array([1.02, 1., .95]); rough = np.full((N, N), .06)
    h += .0004*band(251, 60, 480, .3)
    hues = np.array([[1.0, .96, .88], [1.16, 1.10, .98], [.80, .79, .78], [1.30, 1.27, 1.20], [.98, .84, .68], [.62, .62, .64]])
    for k, (across, share, tall) in enumerate([(150, .90, .0016), (84, .62, .0034), (46, .26, .0058)]):
        d, e, who = cells(253+k, across, .95); size = per(who, 260+k, .30, .54)
        # Nearest the edge between two stones it falls away, so none of them is a disc.
        edge = np.minimum((e-d)*1.7, (size-d)*2.6)+.10*band(265+k, 30, 200, .6); on = step(0., .13, edge)*(per(who, 270+k) < share)
        dome = np.sqrt(np.clip(edge*2.4, 0., 1.))
        tone = hues[(per(who, 275+k)*len(hues)).astype(int)]*per(who, 280+k, .82, 1.14)[..., None]
        top = h+0.; new = tall*(.25+.75*dome)
        take = on*(new > top*.6); h = mix(h, new, take)
        c = mix(c*(1.-.30*step(.35, 0., np.abs(edge))*(per(who, 270+k) < share))[..., None], tone*(.72+.34*dome+.03*band(285+k, 40, 300, .4))[..., None], take); rough = mix(rough, np.full((N, N), -.05), take)
    z = h/h.max(); px = 1./N
    return pack4(c, h, rough, z, px)

def pack4(c, h, rough, alpha, px):
    dx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))/(2*px); dy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))/(2*px); k = 1./np.sqrt(dx*dx+dy*dy+1.)
    c = c/c.reshape(-1, 3).mean(0).mean()
    return np.dstack([c*.5, alpha]), np.stack([-dx*k*.5+.5, dy*k*.5+.5, .5+rough], -1)

@surface(4.)
def green_rock():
    """Bedded rock in section: v is up. Hard beds stand out as ledges, joints cut them into blocks.
    Alpha is how far each point stands out."""
    y, x = np.mgrid[0:N, 0:N]/N
    bend = .030*blur(band(291, 1, 5, 1.3), 6)+.007*band(292, 5, 26, 1.); v = (y+bend) % 1.
    r = rng(293); cuts = np.sort(r.random(17)); bed = np.searchsorted(cuts, v) % 17
    lo = np.concatenate([[cuts[-1]-1.], cuts]); hi = np.concatenate([cuts, [cuts[0]+1.]]); j = np.searchsorted(cuts, v)
    into = np.minimum(v-lo[j], hi[j]-v); hard = r.uniform(0., 1., 17)[bed]; tone = r.uniform(-1., 1., 17)[bed]
    d1, d2, who = stretched(294, 9, 11, 5*band(295, 3, 30, 1.)); joint = step(.050, 0., d2-d1)*per(bed, 290, .15, 1.); block = per(who, 296)
    fine = band(297, 40, 420, .5); mid = band(298, 6, 60, .9); lichen = step(1.0, 2.0, band(299, 4, 60, .8))
    seam = step(.010, .0, into)
    h = .13*hard+.05*block+.020*mid+.0045*fine-.05*seam-.06*joint+.03*np.clip(into*14., 0., 1.)
    c = grey(1.+.14*tone+.10*(block-.5)+.10*mid+.08*fine-.34*np.maximum(seam, joint))*(1.+.05*tone[..., None]*np.array([1., 0., -1.2]))
    c = mix(c, c*np.array([1.18, 1.16, .92]), lichen*.7)
    return pack4(c, h, .04*fine, norm(h)*.18+.5, 4./N)

@surface(1.)
def green_sky():
    """Two cloud decks, red a fibrous cirrus and green a field of small cells; blue is their broad cover.
    _n holds how each is lit from the low sun, which is toward -u."""
    # Fibres: drawn out one way, combed by a slower field, thickest in the middle of each patch.
    wx, wy = 46*band(302, 1, 4, 1.6), 46*band(303, 1, 4, 1.6)
    fibre = norm(warp(streaks(301, 5, 90, 1.15), wx, wy)); hair = norm(warp(streaks(314, 10, 260, .7), wx, wy))
    patch = step(-.9, 2.0, warp(streaks(304, 3, 9, 1.2), 1.4*wx, 1.4*wy))
    cirrus = np.clip(patch*(.62+.26*fibre+.10*hair)-.06, 0., 1.)
    # Cells ranked in rolls, split again by finer ones.
    d1, d2, who = cells(306, 26, .9); e1, e2, _ = cells(307, 58, .95)
    sx, sy = 9*band(308, 2, 16, 1.2), 9*band(309, 2, 16, 1.2)
    puff = warp(np.clip(1.15-1.45*d1, 0., 1.)*.72+np.clip(1.-1.5*e1, 0., 1.)*.42, sx, sy)+.13*band(310, 14, 220, 1.)
    rolls = .5+.5*np.sin(2*np.pi*(5*np.mgrid[0:N, 0:N][1]/N+2*np.mgrid[0:N, 0:N][0]/N)+.9*band(311, 1, 5, 1.3))
    field = step(-.7, 1.1, band(312, 1, 6, 1.5)); alto = np.clip((blur(puff, 1.6)-.22)*1.5, 0., 1.)*(.45+.55*rolls)*field
    broad = np.clip(.5+.22*band(313, 1, 5, 1.6), 0., 1.)
    def lit(a, reach):
        far = sum(np.roll(blur(a, 1.5+.35*k), k, 1) for k in reach)/len(reach)
        return np.clip(.55+1.5*(blur(a, 1.)-far)+.25*(1.-a), 0., 1.)
    return np.dstack([cirrus, alto, broad]), np.dstack([lit(cirrus, (6, 14, 26)), lit(alto, (4, 9, 16)), broad])

@surface(20.)
def green_ripple():
    """A square of sea under a fresh breeze blowing along u. _n is its slope with crests in blue; _a has
    height in red and the lace of old foam in green."""
    f = np.maximum(np.hypot(FX, FY), 1e-6); way = np.clip(FX/f, 0, 1)**5*.95+.05
    h = shaped(321, np.where((f > 1.5) & (f < 400), way*f**-2.05*np.exp(-(3./f)**2), 0.))
    dx, dy = np.roll(h, -1, 1)-np.roll(h, 1, 1), np.roll(h, -1, 0)-np.roll(h, 1, 0); s = np.hypot(dx, dy).std()
    # A crest is where the surface bunches up.
    lap = blur(np.roll(h, 1, 1)+np.roll(h, -1, 1)+np.roll(h, 1, 0)+np.roll(h, -1, 0)-4*h, 1.2)
    crest = step(1.0, 3.2, -norm(lap))
    a1, a2, _ = cells(322, 22, .95); b1, b2, _ = cells(323, 60, .95); wx, wy = 14*band(324, 2, 20, 1.2), 14*band(325, 2, 20, 1.2)
    lace = np.maximum(step(.20, .02, warp(a2-a1, wx, wy)), .8*step(.22, .02, warp(b2-b1, wx, wy)))*(.6+.4*step(-1., 1., band(326, 20, 200, .8)))
    return np.dstack([.5+.17*h, lace, crest]), np.dstack([.5-.13*dx/s, .5+.13*dy/s, crest])

def write_(name, out):
    make, size = MAKERS[name]; made = make()
    if len(made) == 3: surfaces.MAKERS[name] = (lambda: made, size); surfaces.write(name, out); return
    a, n = made
    (png4 if a.shape[2] == 4 else png)(out/f"{name}_a.png", a); png(out/f"{name}_n.png", n)
    print("SURFACE", name, a.shape, "mean", a.reshape(-1, a.shape[2]).mean(0).round(2), "n", n.reshape(-1, 3).std(0).round(3))

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]; out = pathlib.Path(argv[0])
    for name in argv[1:] or list(MAKERS): write_(name, out)

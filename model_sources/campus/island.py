"""The Crescent's country as one grid of heights and what grows on it: model_sources/campus/build.sh island

Writes assets/campus/island.elev, which sim/expedition/country.gd reads: "CRES", columns and rows (int32), the
kilometres east and north of its south-west corner and metres between points (float32), then rows from
the south of heights (float32, m on the terrace's level) and of cover (4 bytes: woods, dry ground, bare
ground, water's reach) and of how open the water there is to the swell (1 byte).

The line, the road, the stations and the pads are the island's map's own (Crescent, by island_plan.gd), and
the country is shaped to them: a broad level valley along the line, a shelf at each area that the area's
own ground covers, flat ground at the pads and the runway.
"""
import json, struct, sys
import numpy as np

plan = json.load(open(sys.argv[sys.argv.index("--")+1])); to = sys.argv[sys.argv.index("--")+2]
STEP = 64.
E0, N0, E1, N1 = -19.4, -11.7, 2.96, 17.1
W, H = int((E1-E0)*1000/STEP)+1, int((N1-N0)*1000/STEP)+1
e, n = np.meshgrid(E0+np.arange(W)*STEP/1000, N0+np.arange(H)*STEP/1000)
LOW, WATER = plan["country"], plan["water"]
ramp = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))

def field(seed, long, rough=1.):
    """Smooth noise about 0 with a spread of 1, whose largest swells are `long` metres across."""
    rng = np.random.default_rng(seed); w = np.fft.fft2(rng.standard_normal((H*2, W*2)))
    fy, fx = np.meshgrid(np.fft.fftfreq(H*2, STEP), np.fft.fftfreq(W*2, STEP), indexing="ij"); f = np.hypot(fx, fy)*long
    out = np.fft.ifft2(w*(f/(1+f*f))**.5/(1+f*f)**(.5+.5/rough)).real[:H, :W]; return (out-out.mean())/out.std()

def near(pts, reach=1e9):
    """Distance to a run of points, m, the value each carries, and which side it lies: + to the right of it."""
    p = np.asarray(pts, float); best = np.full(e.shape, 1e12); val = np.zeros(e.shape); side = np.zeros(e.shape)
    for k in range(0, len(p)-1, 24):
        q = p[k:k+25]; lo, hi = q[:, :2].min(0)-reach/1000, q[:, :2].max(0)+reach/1000
        i0, i1 = np.searchsorted(e[0], lo[0]), np.searchsorted(e[0], hi[0]); j0, j1 = np.searchsorted(n[:, 0], lo[1]), np.searchsorted(n[:, 0], hi[1])
        if i0 >= i1 or j0 >= j1: continue
        E, N = e[j0:j1, i0:i1], n[j0:j1, i0:i1]; B, V, S = best[j0:j1, i0:i1], val[j0:j1, i0:i1], side[j0:j1, i0:i1]
        for a, b in zip(q, q[1:]):
            d = b-a; l = d[0]**2+d[1]**2
            if l == 0: continue
            t = np.clip(((E-a[0])*d[0]+(N-a[1])*d[1])/l, 0, 1); dx, dy = E-a[0]-t*d[0], N-a[1]-t*d[1]; r = np.hypot(dx, dy)*1000; m = r < B
            B[m] = r[m]; S[m] = (dx*d[1]-dy*d[0])[m]
            if p.shape[1] > 2: V[m] = (a[2]+t*d[2])[m]
    return best, val, side

def shore(c):
    """How far inland of a closed coast, m, below 0 at sea."""
    p = [c[i:i+2] for i in range(0, len(c), 2)]; p.append(p[0]); d, _, _ = near(p, 30000.)
    odd = np.zeros(e.shape, bool)
    for a, b in zip(p, p[1:]):
        if a[1] == b[1]: continue
        odd ^= ((a[1] > n) != (b[1] > n)) & (e < a[0]+(n-a[1])*(b[0]-a[0])/(b[1]-a[1]))
    return np.where(odd, d, -d)

main, launch = (shore(c) for c in plan["coasts"])
inland = np.maximum(main, launch)
track = [p for leg in plan["legs"] for p in leg["points"]]
off, floor, _ = near(track, 1600.)
road_off, _, _ = near(plan["road"], 700.)
stops = []
for s in plan["stops"]:
    # Metres in the area's own axes, from the middle of its docked train.
    de, dn = (e-s["at"][0])*1000, (n-s["at"][1])*1000; l = np.hypot(*s["left"]); u = (s["left"][0]/l, s["left"][1]/l)
    stops.append((s, -de*u[0]-dn*u[1], de*-u[1]+dn*u[0]))

# The low country: swells that grow inland, higher toward the middle, and a lagoon in the south.
swell, fine, broad = field(3, 2600.), field(5, 700.), field(8, 6500.)
grown = ramp(250., 2600., main)
y = LOW+(24.+15.*broad+15.*swell+3.*fine)*grown
y = np.where(launch > 0, LOW+1.1*np.maximum(0, fine)*ramp(150., 700., launch), y)
lake = np.hypot((e+9.4)*1000+260*swell, ((n-1.9)*1000+200*fine)*1.35)
y = np.where(main > 0, y+(WATER-3.5-y)*(1-ramp(900., 1650., lake)), y)

# The mountain: ridges that run down from the top and branch as they widen.
se, sn, sy = plan["summit"]; dx, dy = (e-se)*1000, (n-sn)*1000; r = np.hypot(dx, dy); a = np.arctan2(dy, dx)
warp = 420*field(11, 3000.); arm = np.zeros(e.shape)
rng = np.random.default_rng(21); turns = np.sort(rng.uniform(0, 2*np.pi, 9))
for k, turn in enumerate(turns):
    bend = turn+.22*np.sin(r/1500+k)+warp/6000; away = np.abs((a-bend+np.pi) % (2*np.pi)-np.pi)*r
    arm = np.maximum(arm, np.exp(-(away/(300+.17*r))**1.4))
crag = 1-np.abs(field(13, 2300., .7))/1.5; small = 1-np.abs(field(17, 700., .7))/1.5
t = np.clip(1-r/(4300.+900*arm), 0, 1)
up = sy*1000*t**1.36
up *= 1-ramp(0, 900, r)*(.42-.50*arm)*ramp(0, .10, t)
up += (110*crag+22*small)*ramp(.05, .30, t)*(1-ramp(.80, .97, t))*ramp(200, 900, r)
y = np.where(main > 0, y+np.maximum(up, 0), y)

# Under a town the slopes are eased: what is left is the slow part of them, less steep, and it runs out into the country round it.
def slow(v, wide):
    """Its heights spread over `wide` metres, evenly."""
    p = int(4*wide/STEP); v = np.pad(v, p, mode="edge"); fy, fx = np.meshgrid(np.fft.fftfreq(v.shape[0], STEP), np.fft.fftfreq(v.shape[1], STEP), indexing="ij")
    return np.fft.ifft2(np.fft.fft2(v)*np.exp(-2*(np.pi*wide)**2*(fx*fx+fy*fy))).real[p:-p, p:-p]
def beside(corners):
    """How far outside of a closed run of corners, m, 0 within."""
    p = [tuple(c) for c in corners]; p.append(p[0]); d, _, _ = near(p, 700.); odd = np.zeros(e.shape, bool)
    for a, b in zip(p, p[1:]):
        if a[1] != b[1]: odd ^= ((a[1] > n) != (b[1] > n)) & (e < a[0]+(n-a[1])*(b[0]-a[0])/(b[1]-a[1]))
    return np.where(odd, 0, d)
calm = np.maximum(slow(y, 170.), WATER+3.4); town = np.full(e.shape, 1e9); full = np.zeros(e.shape); most = np.zeros(e.shape); sums = np.zeros(e.shape)
for t in plan["towns"]:
    d = beside(t["corners"]); m = 1-ramp(60., 420., d); mean = float(calm[d == 0].mean()) if (d == 0).any() else float(calm.flat[np.argmin(d)])
    sums += m*(mean+(calm-mean)*t["ease"]); full += m; most = np.maximum(most, m)
    if t["clear"]: town = np.minimum(town, d)
y = np.where((main > 0) & (full > 0), y+(sums/np.maximum(full, 1e-9)-y)*most, y)

# A valley as level as the line, whose sides are eased so that they never cut across it, with
# dips beside it here and there that the road and the track go over.
# It runs at the ground's level through a station and a storey above it in the open.
apart = np.minimum.reduce([np.hypot(u, v) for s, u, v in stops if s["id"] != "summit"])
dip = 5.5*ramp(.6, 1.6, field(23, 1300.))*ramp(700., 2200., apart)
want = floor-1.-2.4*ramp(560., 1300., apart)-dip
keep = ramp(70., 760., np.minimum(off, road_off+30.))
y = np.where((inland > 0) & (off < 1500.), want+(y-want)*keep, y)
# Each area has a shelf as wide as what is built there, and the summit a small one.
beyond = lambda b, u, v: np.maximum(np.maximum(b[0]-u, u-b[2]), np.maximum(b[1]-v, v-b[3]))
for s, u, v in stops:
    s["out"] = beyond(s["own"], u, v); top = s["id"] == "summit"
    core = np.hypot(u+220., v)-70. if top else beyond(s["core"], u, v)
    base = s["up"]+LOW; y = np.where(inland > -400, base+(y-base)*(ramp(0., 260., core) if top else ramp(-20., 420., core)), y)
for p in plan["pads"]: y = np.where(launch > 0, np.minimum(y, LOW+4*ramp(200., 700., np.hypot(e-p[0], n-p[1])*1000)), y)
for way in plan["rockets"]:
    d, _, _ = near(way, 500.); y = np.where(inland > 0, LOW-.2+(y-LOW+.2)*ramp(50., 420., d), y)
re, rn, heads, long, wide = plan["runway"]; h = np.radians(heads); half = long/2000
strip, _, _ = near([(re-np.sin(h)*half, rn-np.cos(h)*half), (re+np.sin(h)*half, rn+np.cos(h)*half)], 900.)
rise = float(np.mean(y[strip < 150.])); y = rise+(y-rise)*ramp(130., 800., strip)
# What stands on level ground gets it back where the line's valley and the shelves have since reached in, though not under the line or a road.
for t in plan["towns"]:
    if t["ease"] > 0: continue
    d = beside(t["corners"]); rise = float(np.mean(y[d == 0])); free = ramp(40., 110., np.minimum(off, road_off+20.))
    y = y+(rise-y)*(1-ramp(20., 240., d))*free
# Beaches, and the sea's floor.
beach = ramp(-110., 95., inland+16*fine)
deep = WATER-4.-34.*ramp(0., 900., -inland)
y = np.where(inland > 160., y, deep+(np.maximum(y, LOW)-deep)*beach)

# Under an area's own ground the country keeps out of the way, though not so low that the sea shows.
for s, _, _ in stops: y = np.where(inland > -60., y-2.4*ramp(-70., -130., s["out"]), y)

# Woods where the ground is neither steep, wet, high nor in somebody's way.
gy, gx = np.gradient(y, STEP); steep = np.hypot(gx, gy)
clear = np.minimum.reduce([ramp(28., 90., off), ramp(18., 60., road_off), ramp(150., 500., strip)])
for s, _, _ in stops: clear = np.minimum(clear, ramp(-70., 40., s["out"]))
grow = field(31, 1700.)*.8+field(37, 420.)*.45+.35*ramp(20., 200., y)
clear = np.minimum(clear, ramp(20., 120., town))
woods = ramp(-.25, .45, grow)*clear*ramp(80., 300., inland)*(1-ramp(.55, .9, steep))*(1-ramp(950., 1250., y))*ramp(.6, 2.5, y-WATER-2.5)*np.where(launch > 0, .15, 1.)
dry = np.clip(.5+.28*field(41, 2100.)+.15*field(43, 300.), 0, 1)*(1-.5*ramp(100, 500, y))
bare = np.maximum(ramp(.55, .95, steep), ramp(1050., 1450., y+120*fine))
wet = ramp(WATER+3.2, WATER+.6, y)

# How open each stretch of water is to the swell: of the ways it comes, mostly from the west and less from the north-east, how much
# is water for 7 km. In a lake or the bay it is none. The first cells of the land have their shore's.
land = y > WATER; swell = np.zeros(e.shape); weigh = 0.
for turn in np.radians(np.arange(0., 360., 15.)):
    off_ = lambda at, wide: np.exp(-(np.angle(np.exp(1j*(turn-np.radians(at))))/np.radians(wide))**2)
    much = off_(272., 48.)+.6*off_(48., 30.)
    if much < .03: continue
    free = np.ones(e.shape, bool); j, i = np.indices(e.shape)
    for k in range(1, 56):
        a = np.round(i+np.sin(turn)*k*2).astype(int); b = np.round(j+np.cos(turn)*k*2).astype(int)
        in_ = (a >= 0) & (b >= 0) & (a < W) & (b < H)
        free &= ~(in_ & land[np.clip(b, 0, H-1), np.clip(a, 0, W-1)])
    swell += much*free; weigh += much*(1. if np.cos(turn-np.radians(272.)) > 0 else .3)
swell = np.where(land, 0, np.clip(swell/weigh*1.25, 0, 1)); known = ~land
for k in range(6):
    total = np.zeros(e.shape); many = np.zeros(e.shape)
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1): total += np.roll(swell*known, (dj, di), (0, 1)); many += np.roll(known, (dj, di), (0, 1))
    swell = np.where(known, swell, total/np.maximum(many, 1)); known |= many > 0

with open(to, "wb") as f:
    f.write(b"CRES"+struct.pack("<iifff", W, H, E0, N0, STEP)); f.write(y.astype("<f4").tobytes())
    f.write((np.stack([woods, dry, bare, wet], -1)*255+.5).astype(np.uint8).tobytes()); f.write((swell*255+.5).astype(np.uint8).tobytes())
print("SURFACE island %d x %d, %.0f to %.0f m, %.0f%% wooded" % (W, H, y.min(), y.max(), 100*woods[inland > 0].mean()))
if len(sys.argv) > sys.argv.index("--")+3:
    # A picture to look at: lit from the north-west, sea below the water's level.
    lit = np.clip(.62+(-gx*.7+gy*.7)*2.2, .2, 1.2)[..., None]; c = np.stack([150-90*woods+40*dry, 160-60*woods+10*dry, 100-55*woods], -1)
    c = c+(np.array([140, 132, 122])-c)*bare[..., None]; c = np.where((y < WATER)[..., None], np.array([70, 110, 140])+np.clip(y-WATER, -30, 0)[..., None]*1.2, c*lit)
    c[off < 40] = (30, 30, 40); c[(road_off < 40) & (off >= 40)] = (200, 120, 40); c[strip < 40] = (60, 60, 60)
    np.clip(c, 0, 255).astype(np.uint8)[::-1].tofile(sys.argv[-1]); print("SURFACE preview %d %d" % (W, H))

"""Heads and hair. A face's features are painted by shaders/expedition/folk.gdshader, from where a point is on it."""
from math import pi

import numpy as np

from kit import SLOTS, TAU, Part, bell, body, head_weights, neck_weights, one, path_ring, power, smooth, table, trunk_weights

# Where the eyes are, over the ground and barefoot; the painted face is measured from here.
EYES = 1.544
MIDDLE = -.008
CROWN = 1.6655

# Height in front, height behind, half width, front, back and how square, from under the jaw to the crown.
JAW = [
    (1.4440, 1.468, .024, .036, .046, 2.), (1.4335, 1.467, .037, .060, .060, 1.9), (1.4315, 1.469, .045, .0685, .069, 1.85), (1.4350, 1.472, .0505, .0735, .074, 1.85),
    (1.4450, 1.479, .0575, .0765, .080, 1.9), (1.4600, 1.489, .0635, .0785, .086, 1.95), (1.4760, 1.500, .0675, .0795, .091, 2.), (1.4920, 1.511, .0700, .0800, .095, 2.05),
    (1.5100, 1.524, .0718, .0795, .099, 2.05), (1.5300, 1.539, .0732, .0785, .102, 2.1), (1.5500, 1.555, .0742, .0785, .1045, 2.1), (1.5700, 1.572, .0750, .0810, .106, 2.1),
    (1.5900, 1.590, .0750, .0820, .106, 2.1), (1.6100, 1.610, .0733, .0800, .103, 2.1), (1.6280, 1.628, .0690, .0745, .096, 2.05), (1.6430, 1.643, .0610, .0650, .084, 2.),
    (1.6550, 1.655, .0465, .0490, .064, 2.), (1.6620, 1.662, .0290, .0300, .040, 2.), (1.6655, 1.6655, .006, .006, .008, 2.)]

# Each head: how wide the skull, the cheeks and the jaw are, how long and how square the chin, the nose, and the brow.
HEADS = {
    "soft": {"build": "slight", "skull": 1., "cheek": 1., "jaw": .97, "chin": 0., "square": 0., "nose": .0105, "brow": 0.},
    "round": {"build": "slight", "skull": 1.01, "cheek": 1.055, "jaw": 1.08, "chin": -.004, "square": .15, "nose": .0100, "brow": 0.},
    "long": {"build": "slight", "skull": .985, "cheek": .97, "jaw": .98, "chin": .007, "square": .15, "nose": .0135, "brow": .001},
    "firm": {"build": "broad", "skull": 1.03, "cheek": 1.02, "jaw": 1.13, "chin": .006, "square": .55, "nose": .0150, "brow": .0030},
    "lean": {"build": "broad", "skull": 1.01, "cheek": .985, "jaw": 1.02, "chin": .010, "square": .35, "nose": .0165, "brow": .0035},
    "full": {"build": "broad", "skull": 1.03, "cheek": 1.085, "jaw": 1.21, "chin": .003, "square": .45, "nose": .0145, "brow": .0020},
}


def shaped(head):
    rows = np.array(JAW)
    h = HEADS[head]
    y = rows[:, 0]
    low = smooth(1.520, 1.450, y)
    mid = bell((y-1.505)/.030)
    grow = h["skull"]*(1+(h["jaw"]-1)*low+(h["cheek"]-1)*mid)
    rows[:, 2] *= grow
    rows[:, 0] -= h["chin"]*smooth(1.500, 1.440, y)
    rows[:, 3] += .3*h["chin"]*low
    rows[:, 5] += h["square"]*low
    rows[:, 4] *= .5+.5*h["skull"]
    return rows


def face(head, v, a, detail=True):
    """The point at row `v`, 0 to 1 from under the jaw to the crown, and angle a, pi in front."""
    rows = shaped(head)
    h = HEADS[head]
    at = np.linspace(0, 1, len(rows))
    yf, yb, w, f, b, p = table(np.column_stack((at, rows)), v).T
    s, c = np.sin(a), -np.cos(a)
    x = -w*power(s, p)
    y = yb+(yf-yb)*(.5+.5*c)
    z = np.where(c > 0, f, b)*power(c, p)+MIDDLE
    if detail:
        ahead = smooth(.0, .5, c)
        nose = h["nose"]*bell(x/.0088)*np.where(y > 1.5000, bell((y-1.5000)/.0125), bell((y-1.5000)/.0052))+.0045*bell(x/.0085)*bell((y-1.5270)/.0165)
        wings = .0028*bell((np.abs(x)-.0090)/.0045)*bell((y-1.4985)/.0052)
        socket = -.0040*bell((np.abs(x)-.0340)/.0190)*bell((y-1.5450)/.0125)
        ridge = h["brow"]*bell((np.abs(x)-.030)/.022)*bell((y-1.5650)/.0080)
        lips = .0024*bell(x/.0150)*bell((y-1.4705)/.0062)-.0016*bell(x/.020)*bell((y-1.4625)/.0040)
        cheek = .0020*bell((np.abs(x)-.040)/.016)*bell((y-1.510)/.018)
        z = z+ahead*(nose+wings+socket+ridge+lips+cheek)
    return np.stack((x, y, z), -1)


def skull(head, y, a, lift=0.):
    """The head's surface at a height, without its features, `lift` further out."""
    rows = shaped(head)[4:]
    y = np.asarray(y, dtype=float)
    a = np.asarray(a, dtype=float)
    y, a, lift = np.broadcast_arrays(y, a, lift)
    w, f, b, p = table(rows[:, [0, 2, 3, 4, 5]], np.clip(y, 1.46, 1.6655).ravel()).T.reshape((4,)+y.shape)
    s, c = np.sin(a), -np.cos(a)
    # Near the crown the way out is up.
    up = smooth(1.600, 1.664, y)
    k = lift*np.sqrt(1-up*up*.92)
    return np.stack((-(w+k)*power(s, p), y+lift*up, (np.where(c > 0, f, b)+k)*power(c, p)+MIDDLE), -1)


def head(name):
    build = HEADS[name]["build"]
    p = Part("head_"+name, build)
    v = np.concatenate((np.linspace(0, .22, 6), np.linspace(.26, .345, 4), np.linspace(.365, .475, 11), np.linspace(.50, 1., 13)))
    # Twice as many points across the front as round the back.
    t = np.linspace(0, 1, 45)[:-1]
    a = TAU*t+.62*np.sin(TAU*t)
    a = np.where(np.abs(t-.5) < 1e-9, pi, a)
    grid = np.stack([face(name, np.full(len(a), k), a) for k in v])[::-1]
    uv = np.stack((grid[..., 0]+np.where(grid[..., 2] < .012, 10., 0.), grid[..., 1]-EYES), -1)
    under_jaw = smooth(1.428, 1.447, grid[..., 1]+.18*np.minimum(grid[..., 2]-.05, 0))
    p.sheet(grid, "face", head_weights, True, uv, .62+.38*np.where(grid[..., 1] < 1.475, under_jaw, 1.))
    k = 1.03 if build == "slight" else 1.09
    for side in (1., -1.):
        rings = []
        for r, out in ((1.0, -.004), (1.08, .004), (.98, .0085), (.74, .0065), (.45, .001)):
            b = np.arange(12)*TAU/12
            c = np.array((side*(.0725*HEADS[name]["skull"]+out), 1.5255, -.014))
            egg = 1.+.16*np.sin(b)
            rings.append(c+np.stack((side*(.006*np.cos(b)*-1), np.sin(b)*.0235*r*k+.002, np.cos(b)*.0135*r*egg*k-.0055*np.sin(b)), -1))
        p.tube(np.stack(rings), "skin", head_weights, np.array((.8, 1., 1., .72, .55)), closed=(False, True), flip=side < 0)
    w, f, b = {"slight": (.0365, .034, .045), "broad": (.0485, .044, .053)}[build]
    rings = []
    for y, grow, z in ((1.360, 1.45, -.012), (1.378, 1.20, -.012), (1.395, 1.04, -.012), (1.415, .98, -.011), (1.440, .97, -.009), (1.468, 1.0, -.006), (1.490, 1.0, -.004)):
        a_ = np.arange(18)*TAU/18
        rings.append(np.stack((-w*grow*np.sin(a_), np.full(18, y), np.where(-np.cos(a_) > 0, f, b)*grow*-np.cos(a_)+z), -1))
    p.tube(np.stack(rings)[::-1], "skin", neck_weights, np.array((.55, .60, .78, .95, 1., 1., 1.)))
    # And what an open collar shows of the chest.
    a_ = np.arange(24)*TAU/24
    p.tube(np.stack([body(build, np.full(24, y), a_, -.002) for y in (1.396, 1.380, 1.364, 1.346, 1.325, 1.300)]), "skin", lambda q: trunk_weights(build, q))
    return p


# HAIR

def cap(p, name, edge, thick, clumps=(17, .16), hang=None, rows=13, cols=44, twist=.5, turn=.010, top=0., weigh=head_weights):
    """Hair as one mass: from the crown to `edge(a)`, `thick(a, t)` off the skull. `hang(a, y)` moves what is below it."""
    a = np.arange(cols)*TAU/cols
    low = np.array([edge(k) for k in a])
    s = np.linspace(0, 1, rows)
    grid = []
    for t in s:
        # Even steps over the top and then down the sides.
        y = low+(CROWN-low)*np.cos(t*pi/2)**(1. if t else 1.)
        lift = np.array([thick(k, t) for k in a])
        groove = 1.-clumps[1]*(1-np.abs(np.sin(.5*clumps[0]*(a+twist*t))))**1.5*smooth(.05, .5, t)
        q = skull(name, y, a, lift*groove+top*(1-t)**2)
        if hang is not None: q = hang(q, a, t)
        grid.append(q)
    grid = np.stack(grid)
    dark = np.stack([1.-.42*(1-np.abs(np.sin(.5*clumps[0]*(a+twist*t))))**3*smooth(.05, .5, t) for t in s])
    p.sheet(grid, "hair", weigh, True, np.stack((np.broadcast_to(a[None], grid.shape[:2])*.1, grid[..., 1]), -1), dark)
    last = grid[-1]
    centre = np.array((0, 0, MIDDLE))
    flat = (last-centre)*np.array((1, 0, 1))
    inward = flat/np.linalg.norm(flat, axis=1)[:, None]
    lift = np.array([thick(k, 1.) for k in a])[:, None]
    under = np.stack((last, last-inward*np.minimum(lift*.9, turn), grid[-3]-inward*lift*.92))
    p.sheet(under, "hair", weigh, True, None, np.array((.7, .35, .15)))
    return grid


def lock(p, name, root, tip, wide, fat, bulge=.006, n=8, lift=(.012, .004), curl=0., weigh=head_weights, sharp=.8):
    """A strand that lies over the skull from (angle, height) to (angle, height) and ends in a point."""
    t = np.linspace(0, 1, n)
    a = root[0]+(tip[0]-root[0])*t+curl*np.sin(pi*t)
    y = root[1]+(tip[1]-root[1])*t
    c = skull(name, y, a, lift[0]+(lift[1]-lift[0])*t+bulge*np.sin(pi*t))
    d = np.gradient(c, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    out = c-np.array((0, 1.555, MIDDLE))
    out -= (out*d).sum(1)[:, None]*d
    out /= np.linalg.norm(out, axis=1)[:, None]
    across = np.cross(d, out)
    w = wide*np.maximum(1-t**2.2, 0)**sharp*(.55+.45*np.minimum(1, t*4))
    f = fat*np.maximum(1-t**2.5, 0)**.8
    ring_ = [c-across*w[:, None], c-across*(w*.55)[:, None]+out*(f*.8)[:, None], c+out*f[:, None], c+across*(w*.55)[:, None]+out*(f*.8)[:, None], c+across*w[:, None], c-out*(f*.5)[:, None]]
    grid = np.stack(ring_, 1)
    p.sheet(grid, "hair", weigh, True, np.stack((np.broadcast_to(np.arange(6)[None]*.01, grid.shape[:2]), grid[..., 1]), -1), np.tile((.55, .92, 1., .92, .55, .3), (n, 1)))


def line(points, at):
    points = sorted(points)
    x, y = np.array(points).T
    return float(np.interp(at, x, y))


def hairline(front=1.622, temple=1.600, side=1.545, ear=1.560, nape=1.462):
    """The edge of short hair by angle from the middle of the forehead: over the brow, before the ear, over it, the nape."""
    rows = [(0., front), (.45, front-.002), (.80, temple), (1.05, side), (1.22, side-.004), (1.38, ear), (1.72, ear-.004), (1.98, nape+.040), (2.3, nape+.008), (pi, nape)]
    return lambda a: line(rows, abs((a-pi+pi) % TAU-pi))


def beside(a):
    """How far round from the front, 0 to pi."""
    return abs((a-pi+pi) % TAU-pi)


def crop(name):
    p = Part("crop", HEADS[name]["build"])
    cap(p, name, hairline(1.618, 1.604), lambda a, t: .006+.012*float(smooth(.75, .15, t))+.002*np.sin(9*a), (23, .22), twist=.9)
    rng = np.random.default_rng(4)
    for i, a in enumerate(np.linspace(-.80, .80, 9)):
        lock(p, name, (pi+a*.75, 1.652-.004*abs(a)), (pi+a*1.0+.16, 1.606+rng.uniform(-.004, .006)), .0125, .0075, .010, lift=(.012, .009))
    return p


def swept(name):
    """Short at the sides and brushed over from a parting."""
    p = Part("swept", HEADS[name]["build"])
    cap(p, name, hairline(1.622, 1.600), lambda a, t: .007+.017*float(smooth(.85, .25, t))*(1.+.18*np.sin(a+.6)), (19, .20), twist=-.7)
    for i, u in enumerate(np.linspace(0, 1, 9)):
        lock(p, name, (pi-.62+.42*u, 1.6500+.006*np.sin(pi*u)), (pi+.10+.95*u-.25*(u < .15), 1.612-.020*u+.012*np.sin(pi*u)), .0150, .0095, .015, lift=(.015, .010), curl=.05)
    return p


def bob(name):
    p = Part("bob", HEADS[name]["build"])
    low = lambda a: line([(0., 1.628), (.42, 1.622), (.72, 1.590), (.92, 1.500), (1.12, 1.448), (1.7, 1.440), (2.4, 1.444), (pi, 1.446)], beside(a))
    def fall(q, a, t):
        y = q[:, 1]
        k = smooth(1.545, 1.44, y)
        side = np.array([smooth(.75, 1.1, beside(r)) for r in a])
        wide = q-np.array((0, 0, MIDDLE))
        return q+wide*np.array((1, 0, 1))*(k*side*(.17-.10*smooth(1.475, 1.440, y)))[:, None]
    cap(p, name, low, lambda a, t: .016+.006*float(smooth(.2, .8, t)), (21, .16), fall, 17, twist=.25, turn=.016)
    for i, a in enumerate(np.linspace(-.78, .78, 9)):
        lock(p, name, (pi+a*.70-.10, 1.651-.004*abs(a)), (pi+a*1.02, 1.562-.012*abs(a)+.004*(i % 2)), .0135, .0070, .010, lift=(.016, .008))
    for s in (1., -1.): lock(p, name, (pi+s*.72, 1.630), (pi+s*1.02, 1.462), .0140, .0085, .008, lift=(.015, .016), n=10)
    return p


def draped(low):
    """Joint shares of long hair: the head's at the top and the chest's where it lies on the back."""
    def weigh(q):
        k = .85*smooth(1.46, 1.34, q[:, 1])[:, None]
        return one(q, "Head")*(1-k)+(one(q, "Chest")*.6+one(q, "Neck")*.4)*k
    return weigh


def flowing(name):
    """Long, parted in the middle and down the back."""
    p = Part("flowing", HEADS[name]["build"])
    broad = HEADS[name]["build"] == "broad"
    low = lambda a: line([(0., 1.640), (.30, 1.630), (.62, 1.592), (.86, 1.520), (1.05, 1.350), (1.5, 1.285), (2.2, 1.240), (pi, 1.225)], beside(a))
    def fall(q, a, t):
        y = q[:, 1]
        k = smooth(1.55, 1.42, y)
        out = q.copy()
        for i, r in enumerate(a):
            b = beside(r)
            if b < .8: continue
            # Down from the widest of the head and in to the neck, then over the shoulders' slope on to the back.
            drop = k[i]
            back = smooth(1.2, 2.4, b)
            x = out[i, 0]*(1-.18*drop+.16*drop*(1-back))
            z = out[i, 2]
            z = z-.022*drop*back-(.012+.040*smooth(1.42, 1.26, y[i]))*(back)*smooth(1.42, 1.34, y[i])-.050*smooth(1.40, 1.32, y[i])*(1-back)
            out[i] = (x*(1.+.05*smooth(1.40, 1.30, y[i])), y[i], z)
        return out
    cap(p, name, low, lambda a, t: .014+.008*float(smooth(.2, .7, t)), (23, .20), fall, 22, twist=.12, turn=.014, weigh=draped(1.2))
    for s in (1., -1.):
        lock(p, name, (pi+s*.05, 1.655), (pi+s*.98, 1.470), .0170, .0080, .012, lift=(.014, .016), n=11, curl=s*.18)
        lock(p, name, (pi+s*.10, 1.650), (pi+s*.78, 1.560), .0120, .0060, .008, lift=(.015, .010), n=8, curl=s*.12)
    return p


def tight(p, name, front=1.624):
    cap(p, name, hairline(front, 1.604, 1.548, 1.548, 1.474), lambda a, t: .0075+.004*float(smooth(.9, .3, t)), (31, .20), twist=.0)


def tail(name):
    p = Part("tail", HEADS[name]["build"])
    tight(p, name)
    root = np.array((0, 1.612, -.118))
    path = np.array([(0, 1.612, -.108), (0, 1.626, -.140), (.002, 1.612, -.172), (.004, 1.565, -.190), (.006, 1.500, -.190), (.004, 1.435, -.178), (0, 1.380, -.166), (-.004, 1.335, -.162)])
    t = np.linspace(0, 1, 15)
    c = np.stack([np.interp(t, np.linspace(0, 1, len(path)), path[:, i]) for i in range(3)], 1)
    c[1:-1] = (c[:-2]+2*c[1:-1]+c[2:])/4
    d = np.gradient(c, axis=0)
    r = .0135+.0225*np.sin(np.clip(t*1.12, 0, 1)*pi)**.8*(1-.25*t)
    r[0], r[-1] = .012, .003
    rings = [path_ring(q, e if abs(e[2]) < .95*np.linalg.norm(e) else e+np.array((0, .3, 0)), w*(1+.10*np.sin(20*u)), w*.82, 12) for q, e, w, u in zip(c, d, r, t)]
    p.tube(np.stack(rings), "hair", draped(1.3), 1.-.10*np.sin(24*t)**2, closed=(True, True))
    b = np.arange(12)*TAU/12
    tie = np.array((0, 1.618, -.118))
    p.tube(np.stack([tie+np.stack((np.cos(b)*r_, np.sin(b)*r_*.8, np.full(12, z)), -1) for r_, z in ((.010, .010), (.0175, .006), (.0175, -.006), (.012, -.010))]), "strap", head_weights, flip=False)
    for s in (1., -1.): lock(p, name, (pi+s*.62, 1.612), (pi+s*1.00, 1.500), .0085, .0050, .006, lift=(.008, .008), curl=s*.05)
    for a in (-.45, -.15, .15, .45): lock(p, name, (pi+a, 1.640), (pi+a*1.25+.12, 1.586), .0125, .0055, .008, lift=(.010, .006))
    return p


def bun(name):
    p = Part("bun", HEADS[name]["build"])
    tight(p, name)
    c = np.array((0, 1.628, -.112))
    a = np.arange(16)*TAU/16
    rings = []
    for k in np.linspace(-1, 1, 9):
        r = np.sqrt(max(0., 1-k*k))
        rings.append(c+np.stack((np.cos(a+.8*k)*r*.040*(1+.07*np.sin(5*a+4*k)), k*.026+0*a, np.sin(a+.8*k)*r*.038*(1+.07*np.sin(5*a+4*k))), -1)[:, [0, 2, 1]]*np.array((1, 1, -1)))
    p.tube(np.stack(rings), "hair", head_weights, closed=(True, True), flip=False)
    for s in (1., -1.): lock(p, name, (pi+s*.55, 1.616), (pi+s*1.02, 1.486), .0080, .0050, .006, lift=(.008, .010), curl=s*.08)
    return p


def curls(name):
    """Close curls that stand out from the head."""
    p = Part("curls", HEADS[name]["build"])
    broad = HEADS[name]["build"] == "broad"
    much = .030 if broad else .050
    knobs = lambda a, t: 1.+.14*np.sin(8*a+1.5*np.sin(9*t))*np.sin(15*t+.6)+.07*np.sin(15*a+3)*np.sin(27*t)
    low = hairline(1.622, 1.600, 1.545 if broad else 1.500, 1.552 if broad else 1.500, 1.470 if broad else 1.455)
    cap(p, name, low, lambda a, t: much*(.55+.45*float(smooth(1.05, .45, t)))*knobs(a, t)*(.55 if beside(a) < .55 and t > .8 else 1.), (1, 0.), None, 20, 52, 0., .018, .010)
    return p


def thinning(name):
    """Round the sides and the back only."""
    p = Part("thinning", HEADS[name]["build"])
    cols = 40
    b = np.linspace(.92, TAU-.92, cols)
    a = pi+b
    low = hairline(1.62, 1.60, 1.545, 1.555, 1.468)
    rows = []
    for t in np.linspace(0, 1, 8):
        up = np.array([line([(.92, 1.590), (1.4, 1.612), (2.2, 1.628), (pi, 1.632)], beside(k)) for k in a])
        y = up+(np.array([low(k) for k in a])-up)*t
        rows.append(skull(name, y, a, .0085*np.sin(pi*np.clip(t*.86+.10, 0, 1))**.6*(1+.12*np.sin(21*a))))
    p.sheet(np.stack(rows), "hair", head_weights, shade=.9+.1*np.sin(21*a)[None]*np.ones((8, 1)))
    return p


def wrapped(name):
    """A headscarf, drawn round under the chin and laid on the shoulders."""
    p = Part("wrapped", HEADS[name]["build"])
    build = HEADS[name]["build"]
    low = lambda a: line([(0., 1.628), (.40, 1.622), (.66, 1.598), (.80, 1.540), (.88, 1.470), (1.02, 1.428), (1.6, 1.405), (pi, 1.385)], beside(a))
    def fall(q, a, t):
        k = smooth(1.52, 1.42, q[:, 1])
        out = q.copy()
        out[:, 0] *= 1.+.16*k
        out[:, 2] += .012*k*smooth(1.7, 1.0, np.array([beside(r) for r in a]))
        return out
    cap(p, name, low, lambda a, t: .0125+.004*np.sin(5*a+6*t)*t+.006*float(beside(a) > 1.4)*t, (9, .10), fall, 18, 48, 1.1, .010)
    for block in p.slot: block[:, 0] = np.where(block[:, 0] == SLOTS.index("hair"), SLOTS.index("trim"), block[:, 0])
    rings = []
    b = np.arange(30)*TAU/30
    k = .0 if build == "slight" else .012
    for y, r, z in ((1.462, .050, .008), (1.446, .066, .008), (1.425, .071, .006), (1.402, .082, .002), (1.384, .106, -.002), (1.366, .136, -.004), (1.340, .160, -.004), (1.300, .166, .000)):
        fold = 1.+.05*np.sin(7*b+60*y)*smooth(1.47, 1.42, y)
        front = -np.cos(b)
        rings.append(np.stack((-(r+k)*np.sin(b)*fold, y-.030*np.clip(front, 0, 1)**3*smooth(1.40, 1.33, y), (r*.78+k)*front*fold+z), -1))
    p.tube(np.stack(rings), "trim", lambda q: neck_weights(q)*smooth(1.35, 1.40, q[:, 1])[:, None]+one(q, "Chest")*(1-smooth(1.35, 1.40, q[:, 1]))[:, None], turn=.008)
    return p


def hat(name):
    """A sun hat, over whatever hair shows under it."""
    p = Part("hat", HEADS[name]["build"])
    n = 34
    a = np.arange(n)*TAU/n
    rings, dark = [], []
    for t in np.linspace(0, 1, 7):
        y = 1.708-.012*t**4-(.088*np.clip((t-.45)/.55, 0, 1)**.9)
        r = np.array((.072, .086))*(min(1., t*2.1))**.5*(1+.10*t)
        rings.append(np.stack((-r[0]*np.sin(a)*1.06, np.full(n, y), -(r[1]*1.10)*np.cos(a)+MIDDLE-.006), -1))
        dark.append(1.)
    brim = rings[-1]
    c = np.array((0, 0, MIDDLE-.006))
    for r, dy in ((.004, -.004), (.040, -.010), (.078, -.020), (.080, -.024), (.040, -.0145), (-.004, -.012)):
        flat = (brim-c)*np.array((1, 0, 1))
        out = flat/np.linalg.norm(flat, axis=1)[:, None]
        rings.append(brim+out*r+np.stack((0*a, dy+.010*np.cos(2*a)*r/.08, 0*a), -1))
        dark.append(1. if r > .0 and len(rings) < 11 else .5)
    p.tube(np.stack(rings), "trim", head_weights, np.array(dark), closed=(True, False))
    ribbon = [np.stack((q[:, 0], q[:, 1]+h, q[:, 2]), -1)*1. for q, h in ((rings[6], .024), (rings[6], .022), (rings[6], .003), (rings[6], .001))]
    for i, k in enumerate((1.0, 1.035, 1.035, 1.0)): ribbon[i] = c+(ribbon[i]-c)*np.array((k, 1, k))
    p.tube(np.stack(ribbon), "strap", head_weights)
    return p


def beanie(name):
    p = Part("beanie", HEADS[name]["build"])
    low = lambda a: line([(0., 1.600), (.9, 1.590), (1.4, 1.560), (2.2, 1.540), (pi, 1.530)], beside(a))
    cap(p, name, low, lambda a, t: .016+.010*(1-t), (40, .10), None, 12, 40, 0., .010, .014)
    # Knitted, not hair.
    for block in p.slot: block[:, 0] = np.where(block[:, 0] == SLOTS.index("hair"), SLOTS.index("trim"), block[:, 0])
    a = np.arange(40)*TAU/40
    y = np.array([low(k) for k in a])
    rings = [skull(name, y+h, a, e) for h, e in ((.036, .018), (.034, .0245), (.004, .0245), (.000, .021), (.003, .014))]
    p.tube(np.stack(rings), "trim", head_weights, np.array((.6, 1., 1., .8, .4)))
    return p


def beard(name):
    p = Part("beard", HEADS[name]["build"])
    cols = 25
    a = pi+np.linspace(-1.42, 1.42, cols)
    rows = []
    v = np.linspace(.045, .40, 12)
    for i, k in enumerate(v):
        # From under the jaw up to the lip in front and to the ear at the sides.
        b = np.abs(a-pi)
        top = np.interp(b, [0., .16, .30, .55, .95, 1.42], [.305, .312, .345, .325, .40, .52])
        q = face(name, .045+(top-.045)*i/(len(v)-1), a)
        out = q-np.array((0, 1.49, MIDDLE))
        out /= np.linalg.norm(out, axis=1)[:, None]
        thick = .0062*np.sin(pi*np.clip(.12+.76*i/(len(v)-1), 0, 1))**.7*(1-.55*(b/1.42)**2)*(1+.12*np.sin(27*a+i))-.0006*(i in (0, len(v)-1))
        rows.append(q+out*thick[:, None])
    p.sheet(np.stack(rows)[::-1], "hair", head_weights, shade=.92)
    for s in (1., -1.):
        t = np.linspace(0, 1, 7)
        x = s*(.002+.026*t)
        y = 1.4835-.012*t**1.6
        ang = pi-np.arcsin(np.clip(x/.066, -1, 1))
        at = np.stack([face(name, np.array([.352-.045*u**1.6]), np.array([g]))[0] for u, g in zip(t, ang)])
        w = .0050*(1-t**3)
        grid = np.stack((at+np.stack((0*t, w, 0*t+.0015), -1), at+np.stack((0*t, 0*t, 0*t+.0065*(1-t**4)), -1), at-np.stack((0*t, w, 0*t-.0015), -1)), 1)
        p.sheet(grid, "hair", head_weights, flip=s > 0)
    return p


def glasses(name):
    p = Part("glasses", HEADS[name]["build"])
    for s in (1., -1.):
        b = np.arange(20)*TAU/20
        c = np.array((s*.0345, EYES-.002, .0))
        def rim(r, z): return np.stack((c[0]+.0215*r*np.sign(np.cos(b))*np.abs(np.cos(b))**.8, c[1]+.0165*r*np.sign(np.sin(b))*np.abs(np.sin(b))**.8, .0865-8.*(c[0]+.0215*r*np.cos(b))**2*.62+z), -1)
        p.tube(np.stack((rim(.95, 0), rim(1.0, .0016), rim(1.09, .0016), rim(1.13, 0), rim(1.0, -.0014), rim(.95, 0))), "metal", head_weights, flip=False)
        pts = np.stack([(s*(.058+.0165*min(1, t*3)), EYES+.004-.004*t, .066-.082*t) for t in np.linspace(0, 1, 6)])
        p.tube(np.stack([q+np.array([(0, .0016, 0), (s*.0014, 0, 0), (0, -.0016, 0), (-s*.0014, 0, 0)]) for q in pts]), "metal", head_weights, closed=(True, True), flip=s < 0)
    x = np.linspace(-.0135, .0135, 5)
    q = np.stack((x, EYES+.003+.002*(1-(x/.0135)**2), .0870+0*x), -1)
    p.tube(np.stack([k+np.array([(0, .0014, 0), (0, 0, .0014), (0, -.0014, 0), (0, 0, -.0014)]) for k in q]), "metal", head_weights, closed=(True, True))
    return p


def parts(build):
    """Hair is fitted to one head of each build and sits a little loose on the others."""
    own = [n for n, h in HEADS.items() if h["build"] == build]
    base = own[0]
    out = [head(n) for n in own]
    makes = [crop, swept, curls, wrapped, hat, beanie, glasses, thinning, bob, flowing, tail, bun]
    if build == "broad": makes += [beard]
    return out+[make(base) for make in makes]

"""What the people wear, each a part that goes with any other of its build."""
from math import pi

import bpy
import numpy as np

from kit import (ARM, HIPS, LEG, TAU, THICKER, WIDER, Part, arm_weights, at_joint, bell, body, leg_weights, neck_weights, one, path_ring, ring, skirt_weights,
                 smooth, table, trunk_weights)
# The explorer's own, which kit has put in reach.
import grade as g
from hands import shell

SIDES = (1., -1.)


def mirrored(p, side):
    return p*np.array((side, 1., 1.))


# THE TRUNK

def armhole(build, p):
    k = WIDER[build]
    return .38*smooth(.080+k, .122+k, np.abs(p[:, 0]))*smooth(1.21, 1.30, p[:, 1])


def hung(build):
    """Joint shares of a jacket or a shirt: the trunk's above the hips and a skirt's below them."""
    def weigh(p):
        y = p[:, 1]
        q = p.copy()
        q[:, 0] *= 1-.8*smooth(1.05, .97, y)
        down = smooth(.955, .74, y)[:, None]
        return trunk_weights(build, q, armhole(build, p))*(1-down)+skirt_weights(build, p)*down
    return weigh


def drape(y, a, hem, much=1.):
    """How cloth stands off the body: soft pulls from the shoulders, fuller toward the hem."""
    low = smooth(hem+.30, hem, y)
    return much*(.0035*low*np.sin(5*a+1.3+7*y)+.0025*low*np.sin(9*a-11*y)+.0030*bell((y-1.165)/.05)*np.sin(4*a+26*y)*smooth(.3, 1., np.abs(np.sin(a))))


def trunk(p, slot, ease, top, hem, cols=30, rows=18, open_=None, much=1., turn=.010, flare=0., shade=1., dip=.028):
    """A shell round the trunk from `top` down to `hem`. `ease` is how far it stands off at a height, `open_` half the
    angle it leaves open in front, and `dip` how much lower its neck is there."""
    build = p.build
    at = lambda y, a: body(build, y, a, ease(y)+drape(y, a, hem, much)+flare*smooth(1.0, hem, y), True)
    # Closer together where the shoulders turn over into the neck.
    down = np.linspace(0, 1, rows)**1.18
    if open_ is None:
        a = np.arange(cols)*TAU/cols
        high = top-dip*(.5-.5*np.cos(a))**2.2
        p.tube(np.stack([at(high+(hem-high)*k, a) for k in down]), slot, hung(build), shade, turn=turn)
        return at
    ys = top+(hem-top)*down
    t = np.linspace(0, 1, cols+1)
    grid = []
    for y in ys:
        gap = open_(y)
        a = pi+gap+t*(TAU-2*gap)
        grid.append(at(np.full(cols+1, y-dip*(1-smooth(top, top-.10, y))*float(np.cos(gap/2)**2)*0.), a))
    grid = np.stack(grid)
    p.sheet(grid, slot, hung(build), shade=shade)
    # The edges are turned in, and so is the hem.
    centre = np.array((0, 0, -.01))
    def inside(edge, by):
        flat = (edge-centre)*np.array((1, 0, 1))
        return edge-flat/np.linalg.norm(flat, axis=-1)[..., None]*by
    for col, flip in ((0, True), (-1, False)):
        edge = grid[:, col]
        p.sheet(np.stack((edge, inside(edge, .010), inside(grid[:, 3 if col == 0 else -4], .012)), 1), slot, hung(build), shade=np.tile((.9, .5, .15), (rows, 1)), flip=flip)
    edge = grid[-1]
    p.sheet(np.stack((edge, inside(edge, .010), inside(grid[-3], .012))), slot, hung(build), shade=np.array((.85, .4, .12)))
    return at


def panel(p, at, slot, y, a, lift=.004, n=(5, 5), weigh=None, shade=1., bow=0.):
    """A patch that lies on a shell: a pocket, a placket, a button."""
    ys, as_ = np.linspace(y[0], y[1], n[0]), np.linspace(a[0], a[1], n[1])
    grid = np.stack([at(np.full(n[1], h), as_) for h in ys])
    out = grid-np.array((0, 0, -.01))
    out[..., 1] = 0
    out /= np.linalg.norm(out, axis=-1)[..., None]
    u = np.abs(np.linspace(-1, 1, n[0]))[:, None]
    v = np.abs(np.linspace(-1, 1, n[1]))[None]
    rim = np.maximum(u, v) > .999
    p.sheet(grid+out*(np.where(rim, -.001, lift)+bow*(1-u*u)*(1-v*v))[..., None], slot, weigh or hung(p.build), shade=np.where(rim, .72, shade), flip=a[1] < a[0])


# ARMS

def arm_path(build, side, t):
    s, e, w = (at_joint(n, build)*np.array((side, 1, 1)) for n in ("UpperArm.L", "Forearm.L", "Hand.L"))
    t = float(t)
    line = lambda u: s+(e-s)*u if u < 1 else e+(w-e)*(u-1)
    here = line(t)
    # Round the elbow a little, where a sleeve does not make a corner.
    along = line(t+.12)-line(t-.12)
    return here, along/np.linalg.norm(along)


def sleeve(p, slot, ease, end=2., rows=15, n=14, cuff=None, folds=1., turn=.007, cap=.021):
    build = p.build
    thick = THICKER[build][0]
    for side in SIDES:
        rings, shade = [], []
        s, along = arm_path(build, side, 0.)
        w0, r0 = table(ARM, 0.)[0]*thick+ease(0.)
        # The top of it turns in under the shoulder of the trunk.
        for k in (.96, .84, .68, .48, .26, .06):
            q = path_ring(s-along*((cap+.012)*np.sin(k*pi/2)-.012)+np.array((-side*.010*k*k, 0, 0)), along, w0*np.cos(k*pi/2)**.95, r0*np.cos(k*pi/2)**.70, n)
            rings.append(q)
            shade.append(1.)
        for t in np.linspace(.12, end, rows):
            c, along = arm_path(build, side, t)
            w, r = table(ARM, t)[0]*thick+ease(t)
            ripple = folds*(.0042*np.sin(44*(t-1.))*bell((t-1.05)/.26)+.0030*np.sin(52*t)*bell((t-1.92)/.16)*(end > 1.7))
            q = path_ring(c, along, w+ripple, r+ripple, n)
            rings.append(q)
            shade.append(1.-.16*(ripple < -.0018))
        # Seen from outside the rings run the other way round on her other side only if they were mirrored, and they are not.
        p.tube(np.stack(rings), slot, lambda q: arm_weights(build, q), np.array(shade), closed=(True, False), turn=None if cuff else turn)
        if cuff:
            t = end
            c, along = arm_path(build, side, t)
            w, r = table(ARM, t)[0]*thick
            band = [path_ring(c-along*.012, along, w+ease(t)*.98, r+ease(t)*.98, n), path_ring(c-along*.004, along, w+.0085, r+.0085, n), path_ring(c+along*.016, along, w+.0075, r+.0075, n),
                    path_ring(c+along*.034, along, w+.0070, r+.0070, n)]
            p.tube(np.stack(band), cuff, lambda q: arm_weights(build, q), np.array((.75, .85, 1., .95)), turn=.004)


def forearm(p, start):
    """Skin from `start` along the arm to the wrist."""
    thick = 1.+(THICKER[p.build][0]-1.)*.9
    # One lies just inside the other where both are.
    less = .0015 if start > 1.4 else 0.
    for side in SIDES:
        rings = []
        for t in np.linspace(start, 1.98 if start > 1.4 else 1.74, 6 if start > 1.4 else 11):
            c, along = arm_path(p.build, side, t)
            w, r = table(ARM, t)[0]*thick-less
            rings.append(path_ring(c, along, w, r, 12))
        p.tube(np.stack(rings), "skin", lambda q: arm_weights(p.build, q))


_HAND = {}


def thin(points, quads, count):
    """Fewer triangles in the same shape."""
    data = bpy.data.meshes.new("hand")
    data.from_pydata([tuple(q) for q in points], [], [tuple(int(i) for i in q) for q in quads])
    it = bpy.data.objects.new("hand", data)
    bpy.context.collection.objects.link(it)
    less = it.modifiers.new("less", "DECIMATE")
    less.ratio = count/(2.*len(quads))
    done = it.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    out = np.array([v.co[:] for v in done.vertices]), np.array([t.vertices[:] for t in done.loop_triangles])
    bpy.data.objects.remove(it)
    return out


def hands(build):
    """Bare hands, relaxed."""
    p = Part("hands", build)
    forearm(p, 1.62)
    if "at" not in _HAND: _HAND["at"] = thin(*shell(False), 620)
    points, tris = _HAND["at"]
    x, h, z = points.T
    # The drafted hand's own place on the arm, then the explorer's proportions (hands.py, grade.py).
    drafted = np.column_stack((246+.825*x-.565*z+(910-h)*.047, h-34, 34+.565*x+.825*z+(886-h)*.089))*.001
    at = g.grade(drafted, np.ones(len(drafted)))
    wrist = at_joint("Hand.L", "slight")
    big = {"slight": 1., "broad": 1.13}[build]
    # Where it ends it goes up inside the arm.
    at = wrist+(at-wrist)*(np.array((big, big, big))*(1-.42*smooth(.016, .046, at[:, 1]-wrist[1]))[:, None]*np.array((1, 0, 1))+np.array((0, big, 0)))+np.array((WIDER[build], 0, 0))
    for side in SIDES:
        q = mirrored(at, side)
        n = 1. if side > 0 else -1.
        faces = tris if n > 0 else tris[:, ::-1]
        p.mesh(q, faces, "skin", lambda v: arm_weights(build, v), shade=.80+.20*smooth(.72, .86, q[:, 1]))
    return p


def arms(build):
    p = Part("arms", build)
    forearm(p, .30)
    return p


# LEGS

def leg_middle(build, y, side):
    y = np.asarray(y, dtype=float)
    x = np.interp(y, [.0, .071, .508, .936], [.0895, .089, .083, .077])+HIPS[build]
    z = np.interp(y, [.0, .071, .30, .508, .70, .936], [-.014, -.014, -.020, .000, -.006, -.014])
    return np.array((side*x, float(y), z))


def leg_ring(build, y, side, ease, n=16, more=0.):
    w, f, b = table(LEG, y)[0]*THICKER[build][1]
    return ring(leg_middle(build, y, side), (1, 0, 0), (0, 0, 1), w+ease, f+ease+more, b+ease+more*.4, n, 2.1)


def trousers(p, ease, hem=.040, slot="bottom", rows=20, folds=1., n=16, turn=.007, loose=.0, waist=1.045, band=True):
    build = p.build
    for side in SIDES:
        rings, shade = [], []
        ys = np.concatenate((np.linspace(.925, .62, 7), np.linspace(.585, .43, 6), np.linspace(.39, .16, 5), np.linspace(.13, hem, 5))) if hem < .1 else np.linspace(.925, hem, rows//2+1)
        for y in ys:
            fold = 0.
            if hem < .1:
                fold = folds*(.0055*np.sin((y-.03)*150.)*bell((y-hem-.045)/.05)+.0035*np.sin((y-.5)*105.)*bell((y-.495)/.07))
            q = leg_ring(build, y, side, ease(y)+fold, n)
            rings.append(q)
            shade.append(1.-.18*(fold < -.002))
        p.tube(np.stack(rings), slot, lambda v: leg_weights(build, v, loose), np.array(shade), turn=turn)
    a = np.arange(28)*TAU/28
    seat = [body(build, np.full(28, y), a, ease(y)*.4+.002) for y in (waist, 1.03, 1.0, .965, .93, .90, .872, .852)]
    low = seat[-1]*np.array((.55, 1, .8))+np.array((0, -.010, -.002))
    p.tube(np.stack(seat+[low]), slot, lambda v: trunk_weights(build, v), closed=(False, True))
    if band:
        belt = [body(build, np.full(28, y), a, ease(y)*.4+e) for y, e in ((waist+.004, .000), (waist+.003, .0050), (waist-.026, .0060), (waist-.028, .001))]
        p.tube(np.stack(belt), "belt", lambda v: trunk_weights(build, v), np.array((.6, 1., 1., .6)))


def bare_legs(build):
    p = Part("legs", build)
    for side in SIDES:
        p.tube(np.stack([leg_ring(build, y, side, 0., 14) for y in (.80, .72, .64, .575, .535, .505, .475, .44, .38, .32, .25, .18, .12, .08, .055)]), "skin", lambda v: leg_weights(build, v))
    return p


def socks(p, top=.16):
    for side in SIDES:
        p.tube(np.stack([leg_ring(p.build, y, side, e, 14) for y, e in ((top, .0045), (top-.004, .006), (top-.03, .005), (.10, .005), (.05, .006))]), "trim", lambda v: leg_weights(p.build, v))


def skirt(p, hem, flare, slot="bottom", waves=7, waist=1.055, rows=15, n=36, deep=.012, ease=.010, band=True):
    build = p.build
    a = np.arange(n)*TAU/n
    rings, shade = [], []
    for y in np.linspace(waist, hem, rows):
        down = smooth(.98, hem, y)
        out = ease+flare*np.clip((.99-y)/(.99-hem), 0, 1)**1.1
        wave = deep*down*np.sin(waves*a+.6*np.sin(2*a))
        rings.append(body(build, np.full(n, y), a, out+wave, True))
        shade.append(1.)
    weigh = lambda v: skirt_weights(build, v)*smooth(1.0, .95, v[:, 1])[:, None]+trunk_weights(build, v*np.array((.2, 1, 1)))*(1-smooth(1.0, .95, v[:, 1]))[:, None]
    rings = np.stack(rings)
    crease = np.sin(waves*a+.6*np.sin(2*a))
    tone = 1.-.22*np.clip(-crease, 0, 1)[None]*smooth(.98, hem, np.linspace(waist, hem, rows))[:, None]
    p.sheet(rings, slot, weigh, True, None, tone)
    edge = rings[-1]
    inner = np.stack((edge, edge*np.array((.96, 1, .96)), rings[-4]*np.array((.95, 1, .95))))
    p.sheet(inner, slot, weigh, True, None, np.array((.8, .4, .12)))
    if band:
        belt = [body(build, np.full(n, y), a, e+ease) for y, e in ((waist+.004, -.002), (waist+.003, .003), (waist-.030, .004), (waist-.032, .000))]
        p.tube(np.stack(belt), "belt", weigh, np.array((.6, 1., 1., .6)))


# ROUND THE NECK

NECK = {"slight": (.043, .036, .049), "broad": (.055, .046, .057)}


def neck_shape(build, a, more=0.):
    w, f, b = NECK[build]
    return np.stack((-(w+more)*np.sin(a), np.zeros_like(a), np.where(-np.cos(a) > 0, f+more, b+more)*-np.cos(a)-.010), -1)


def neck_line(a, back=1.397, front=1.366):
    return back+(front-back)*(.5-.5*np.cos(a))**1.5


def band(p, slot="trim", drop=0., tall=.012, out=.006):
    """The edge of a round neck, which lies on the shell where it ends."""
    a = np.arange(26)*TAU/26
    y = 1.392-(.028+drop)*(.5-.5*np.cos(a))**2.2
    rows = []
    for h, e in ((-.012, out+.0035), (-.004, out+.0060), (tall*.5, out+.0045), (tall*.8, out+.0005), (tall*.2, out-.004)):
        rows.append(body(p.build, y+h, a, e))
    p.tube(np.stack(rows)[::-1], slot, lambda v: trunk_weights(p.build, v), np.array((.35, .85, 1., 1., .8)))


def roll_neck(p, slot="top"):
    a = np.arange(22)*TAU/22
    rows = []
    for h, e in ((-.012, .014), (.004, .012), (.030, .010), (.052, .009), (.055, .004), (.040, .001)):
        rows.append(neck_shape(p.build, a, e)+np.stack((0*a, neck_line(a, 1.395, 1.378)+h, 0*a+.004*(h > .02)), -1))
    p.tube(np.stack(rows)[::-1], slot, lambda v: .5*neck_weights(v)+.5*trunk_weights(p.build, v), np.array((.3, .8, 1., 1., 1., .85)))


def collar(p, slot="top", gap=.16, leaf=.040, point=.022, stand=.022, out=.011):
    """A stand and the leaf that folds down over it, longer at its two points in front."""
    n = 25
    a = pi+gap+np.linspace(0, 1, n)*(TAU-2*gap)
    front = (.5-.5*np.cos(a))**4
    y = neck_line(a, 1.393, 1.367)
    rows = []
    for h, e, reach in ((-.006, out, 0.), (stand, out-.003, 0.), (stand+.005, out+.002, 0.), (stand-.002, out+.008, 0.), (stand-leaf, out+.016, 1.), (stand-leaf+.004, out+.011, 1.)):
        rows.append(neck_shape(p.build, a, e+reach*.010*front)+np.stack((0*a, y+h-reach*point*front, reach*.006*front), -1))
    p.lined(np.stack(rows)[::-1], slot, lambda v: trunk_weights(p.build, v), np.repeat(np.array((.5, .8, 1., 1., .92, .4))[:, None], n, 1))


def hood(p, slot="top"):
    """Down behind the neck, open and empty."""
    build = p.build
    n, m = 23, 10
    u = np.linspace(-1, 1, n)
    rings = []
    k = WIDER[build]
    for t in u:
        back = np.cos(t*pi/2)**.8 if abs(t) < 1 else 0.
        a = t*2.65
        centre = np.array(((.066+k*.5+.022*back)*np.sin(a), 1.352+.020*back-.010*abs(t)**3, -.012-(.060+k*.35+.018*back)*np.cos(a)))
        w = .015+.034*back
        along = np.array((np.cos(a), .0, np.sin(a)))
        out = np.array((np.sin(a), 0, -np.cos(a)))
        b = np.arange(m)*TAU/m
        # It sags down the back in a point.
        rings.append(centre+np.outer(np.cos(b)*(.012+.020*back), out)+np.outer(np.sin(b)*w, (0, 1, 0))-np.outer(np.clip(-np.sin(b), 0, 1)*.045*back, (0, 1, 0))+np.outer(np.clip(-np.sin(b), 0, 1)*.010*back, out))
    p.tube(np.stack(rings), slot, lambda v: trunk_weights(build, v), 1.-.35*np.cos(np.linspace(-1, 1, n)*pi/2)*0, closed=(True, True), flip=True)


def scarf(p, slot="trim"):
    build = p.build
    a = np.arange(26)*TAU/26
    b = np.arange(9)*TAU/9
    rings = []
    for t in a:
        c = neck_shape(build, np.array([t]), .022)[0]+np.array((0, neck_line(np.array([t]), 1.402, 1.374)[0]+.008+.006*np.sin(3*t), .002))
        out = np.array((-np.sin(t), 0, -np.cos(t)))
        fat = .019+.003*np.sin(5*t)
        rings.append(c+np.outer(np.cos(b)*fat*.85, out)+np.outer(np.sin(b)*(fat+.010), (0, 1, 0)))
    rings.append(rings[0])
    p.tube(np.stack(rings), slot, lambda v: trunk_weights(build, v), flip=True)
    at = lambda y, t: body(build, y, t, .030)
    for y0, y1, x in ((1.372, 1.12, .035),):
        ys = np.linspace(y0, y1, 9)
        grid = np.stack([np.stack([at(np.array([y]), np.array([pi-x/.11+d]))[0] for d in (-.30, -.15, 0., .15, .30)])+np.array((0, 0, .004*np.sin(18*y))) for y in ys])
        p.sheet(grid, slot, lambda v: trunk_weights(build, v))
        p.sheet(grid-np.array((0, 0, .008)), slot, lambda v: trunk_weights(build, v), shade=.4, flip=True)


def lapels(p, at, open_, low, slot="top", wide=.040):
    """The edges of an open jacket, folded back on it."""
    ys = np.linspace(1.352, low, 12)
    for s in (1., -1.):
        rows = []
        for i, y in enumerate(ys):
            t = i/(len(ys)-1)
            gap = open_(y)
            w = wide*(np.sin(pi*np.clip(.16+.84*(1-t), 0, 1))**.7 if t > .0 else .5)*(1.12 if 2 <= i <= 4 else 1.)
            r = .115
            a = pi+s*(gap+np.array((-.02, w*.35/r, w*.75/r, w/r, w/r)))
            q = at(np.full(5, y), a)
            out = q*np.array((1, 0, 1))
            out /= np.linalg.norm(out, axis=1)[:, None]
            rows.append(q+out*np.array((.001, .009, .0085, .006, .000))[:, None])
        p.sheet(np.stack(rows), slot, hung(p.build), shade=np.tile((1., 1., 1., .9, .5), (len(ys), 1)), flip=s < 0)


# TOPS

def shirt_front(p, at, top, low, slot="top", buttons=5, tone="trim"):
    panel(p, at, slot, (top, low), (pi-.12, pi+.12), .0032, (12, 5))
    for y in np.linspace(top-.03, low+.06, buttons): button(p, at, y, pi, tone)


def button(p, at, y, a, slot="trim", r=.0055, lift=.0065):
    c = at(np.array([y]), np.array([a]))[0]
    out = c*np.array((1, 0, 1))
    out /= np.linalg.norm(out)
    across = np.cross((0, 1, 0), out)
    b = np.arange(7)*TAU/7
    rim = c+out*lift+np.outer(np.cos(b)*r, across)+np.outer(np.sin(b)*r, (0, 1, 0))
    p.tube(np.stack((rim, rim-out*.004)), slot, hung(p.build), closed=(True, False))


def tee(build, tucked=False, name=None, polo=False):
    p = Part(name or ("tee_in" if tucked else "tee"), build)
    ease = lambda y: .010+.010*bell((y-1.10)/.09)*(0. if tucked else 1.)+(.004 if y < 1.05 and not tucked else 0.)-(.007*float(smooth(1.10, 1.05, y)) if tucked else 0.)
    ease = np.vectorize(ease)
    at = trunk(p, "top", ease, 1.392, 1.02 if tucked else .905, much=.8 if tucked else 1., dip=.016 if polo else .028)
    sleeve(p, "top", lambda t: .012+.012*t, .62, 6, folds=0., turn=.008)
    if polo:
        collar(p, "trim", .20, .036, .016, .018)
        shirt_front(p, at, 1.362, 1.235, buttons=2)
    else: band(p, "trim", .004, out=.010)
    return p


def shirt(build, name="shirt", tucked=False):
    p = Part(name, build)
    ease = np.vectorize(lambda y: .010+.010*bell((y-1.12)/.07)*(.4 if tucked else 1.)+(.006 if y < 1.02 and not tucked else 0.)-(.007*float(smooth(1.10, 1.05, y)) if tucked else 0.))
    at = trunk(p, "top", ease, 1.388, 1.02 if tucked else .880, dip=.014)
    sleeve(p, "top", lambda t: .010+.006*bell((t-.9)/.5), 1.93, 17, cuff="top")
    collar(p)
    shirt_front(p, at, 1.372, 1.04 if tucked else .895, buttons=6)
    if not tucked: panel(p, at, "top", (1.262, 1.185), (pi+.42, pi+.82) if build == "broad" else (pi+.50, pi+.95), .003)
    return p


def jumper(build):
    p = Part("jumper", build)
    ease = np.vectorize(lambda y: .017+.013*bell((y-1.08)/.08)-(.004 if y < .95 else 0.))
    at = trunk(p, "top", ease, 1.390, .945, much=1.5)
    hem(p, at, .945)
    sleeve(p, "top", lambda t: .016+.007*bell((t-1.5)/.5), 1.90, 17, cuff="trim", folds=1.4)
    band(p, "trim", .000, .018, .014)
    return p


def hem(p, at, y, slot="trim", tall=.045):
    """A knitted band that draws a jumper in."""
    a = np.arange(30)*TAU/30
    rings = [body(p.build, np.full(30, y+h), a, e, True) for h, e in ((.014, .021), (.000, .019), (-.012, .013), (-tall, .012))]
    p.tube(np.stack(rings), slot, hung(p.build), np.array((.7, .8, 1., 1.)), turn=.006)


def hoodie(build):
    p = Part("hoodie", build)
    ease = np.vectorize(lambda y: .021+.016*bell((y-1.06)/.08)-(.004 if y < .95 else 0.))
    at = trunk(p, "top", ease, 1.392, .935, much=1.8)
    hem(p, at, .935, "top")
    sleeve(p, "top", lambda t: .020+.010*bell((t-1.5)/.5), 1.90, 17, cuff="top", folds=1.7)
    band(p, "top", .004, .014, .018)
    hood(p)
    # One pocket across the front for both hands.
    panel(p, at, "top", (1.110, .955), (pi-.72, pi+.72), .006, (7, 9), bow=.006)
    for s in (1., -1.):
        x = s*.026
        c = np.array((x, 1.352, .058 if build == "slight" else .066))
        rings = [ring(c+np.array((s*.004*k, -.026*k, .0135*min(k, 2.4)+(.004*k if build == "broad" else .006*k))), (1, 0, 0), (0, 0, 1), .0028, .0028, .0028, 5) for k in range(5)]
        p.tube(np.stack(rings), "trim", hung(build), closed=(True, True))
    return p


def jacket(build):
    """A short zipped one, with a collar that stands."""
    p = Part("jacket", build)
    ease = np.vectorize(lambda y: .024+.016*bell((y-1.03)/.07))
    open_ = lambda y: .02+.30*float(smooth(1.24, 1.37, y))
    under(p)
    at = trunk(p, "top", ease, 1.386, .955, open_=open_, much=1.8, cols=32)
    hem(p, at, .955, "trim", .040)
    sleeve(p, "top", lambda t: .021+.008*bell((t-1.2)/.6), 1.92, 17, cuff="trim", folds=1.8)
    collar(p, "top", .42, .012, .0, .040, .016)
    for s in (1., -1.):
        panel(p, at, "trim", (1.085, 1.000), (pi+s*.62, pi+s*.70), .003, (6, 3))
    panel(p, at, "metal", (1.235, .930), (pi-.022, pi+.022), .0030, (10, 3))
    return p


def under(p, slot="under"):
    """What shows between the edges of something open."""
    ease = lambda y: np.full_like(np.asarray(y, dtype=float), .008)
    a = pi+np.linspace(-1.15, 1.15, 13)
    ys = np.linspace(1.390, .93, 13)
    p.sheet(np.stack([body(p.build, np.full(13, y), a, .008) for y in ys]), slot, hung(p.build))
    band(p, slot, .006)


def blazer(build):
    p = Part("blazer", build)
    ease = np.vectorize(lambda y: .019+.006*bell((y-1.3)/.05)+.010*float(smooth(1.0, .84, y)))
    open_ = lambda y: .035+.52*float(smooth(1.12, 1.375, y))+.10*float(smooth(1.0, .84, y))
    under(p)
    at = trunk(p, "top", ease, 1.384, .840, open_=open_, much=.7, cols=32, rows=20)
    sleeve(p, "top", lambda t: .017+.003*t, 1.93, 16, folds=1.1)
    lapels(p, at, open_, 1.120)
    collar(p, "top", .62, .040, .004, .020, .014)
    for s in (1., -1.): panel(p, at, "top", (.985, .955), (pi+s*.62, pi+s*1.15), .004, (3, 5))
    for y in (1.095, 1.03): button(p, at, y, pi+.09, "trim", .007, .006)
    return p


def cardigan(build):
    p = Part("cardigan", build)
    ease = np.vectorize(lambda y: .020+.012*bell((y-1.05)/.09))
    open_ = lambda y: .22+.30*float(smooth(1.10, 1.375, y))+.05*float(smooth(1.0, .82, y))
    under(p)
    at = trunk(p, "top", ease, 1.386, .850, open_=open_, much=1.6, cols=32)
    sleeve(p, "top", lambda t: .018+.008*bell((t-1.5)/.5), 1.90, 17, cuff="trim", folds=1.5)
    # The ribbed edge that runs up one side, round the neck and down the other.
    ys = np.linspace(1.380, .845, 15)
    for s in (1., -1.):
        rows = []
        for y in ys:
            gap = open_(y)
            q = at(np.full(4, y), pi+s*(gap+np.array((-.03, -.01, .16, .19))))
            out = q*np.array((1, 0, 1))
            rows.append(q+out/np.linalg.norm(out, axis=1)[:, None]*np.array((-.002, .006, .006, 0.))[:, None])
        p.sheet(np.stack(rows), "trim", hung(build), flip=s < 0)
    return p


def coat(build):
    p = Part("coat", build)
    ease = np.vectorize(lambda y: .028+.006*bell((y-1.3)/.05))
    low = .50
    open_ = lambda y: .030+.50*float(smooth(1.16, 1.375, y))+.14*float(smooth(.92, low, y))
    under(p)
    at = trunk(p, "top", ease, 1.384, low, open_=open_, much=1.2, cols=34, rows=26, flare=.040)
    sleeve(p, "top", lambda t: .024+.004*t, 1.94, 16, folds=1.4)
    lapels(p, at, open_, 1.165, wide=.050)
    collar(p, "top", .60, .050, .006, .026, .018)
    a = np.arange(34)*TAU/34
    p.tube(np.stack([at(np.full(34, y), a) for y in (1.100, 1.099, 1.066, 1.065)])*np.array((1.015, 1, 1.02)), "trim", hung(build), np.array((.5, 1., 1., .5)))
    for s in (1., -1.): panel(p, at, "top", (.985, .945), (pi+s*.62, pi+s*1.12), .005, (3, 5))
    for y in (1.13, 1.03, .96): button(p, at, y, pi+.13, "trim", .009, .006)
    return p


# BOTTOMS

def straight(build):
    p = Part("straight", build)
    trousers(p, np.vectorize(lambda y: .013+.012*float(smooth(.60, .10, y))), loose=.006)
    return p


def slim(build):
    p = Part("slim", build)
    trousers(p, np.vectorize(lambda y: .008+.004*float(smooth(.60, .10, y))), hem=.055, folds=.8)
    return p


def wide(build):
    p = Part("wide", build)
    trousers(p, np.vectorize(lambda y: .016+.034*float(smooth(.90, .20, y))), hem=.006, folds=.35, loose=.014, turn=.010)
    return p


def shorts(build):
    p = Part("shorts", build)
    trousers(p, np.vectorize(lambda y: .015+.016*float(smooth(.90, .60, y))), hem=.565, folds=0., turn=.010)
    return p


def midi(build):
    p = Part("midi", build)
    skirt(p, .395, .115, waves=8, deep=.013)
    return p


def pencil(build):
    p = Part("pencil", build)
    skirt(p, .530, .012, waves=4, deep=.003, ease=.012)
    return p


def dress(build):
    """All of a piece, with a tie at the waist."""
    p = Part("dress", build)
    ease = np.vectorize(lambda y: .010)
    trunk(p, "top", ease, 1.392, 1.04, much=.7, turn=None, dip=.055)
    sleeve(p, "top", lambda t: .013+.020*t, .70, 7, folds=0., turn=.008)
    band(p, "top", .027, .008, .008)
    skirt(p, .470, .105, "top", waves=7, deep=.014)
    return p


# ON THE FEET

# Along the foot: how far forward, half width, how high the upper is, where its middle lies.
SHOE = [(-.076, .010, .050, .0885), (-.070, .026, .060, .0885), (-.050, .036, .067, .0885), (-.020, .037, .071, .0885), (.015, .036, .070, .0890), (.045, .037, .059, .0905),
        (.075, .042, .045, .0930), (.105, .0455, .034, .0960), (.135, .043, .026, .0985), (.158, .035, .020, .1000), (.174, .022, .013, .1005), (.181, .008, .004, .1005)]


def shoes(build, kind="trainers"):
    p = Part(kind, build)
    big = 1. if build == "slight" else 1.09
    low = -.034
    lift = {"trainers": .024, "boots": .022, "flats": .008, "loafers": .016}[kind]
    tall = {"trainers": 1.0, "boots": 1.08, "flats": .62, "loafers": .86}[kind]
    weigh = lambda v: leg_weights(build, v)
    zs = np.linspace(-.076, .181, 17)
    rows = table(SHOE, zs)
    for side in SIDES:
        stations, outline = [], []
        for z, (w, h, x) in zip(zs, rows):
            a = np.linspace(0, pi, 13)
            up = (h*tall-low-lift)
            open_ = float(smooth(.050, .028, z)*smooth(-.066, -.056, z)) if kind in ("flats", "loafers") else 0.
            q = np.stack((np.cos(a)*w*big*np.abs(np.cos(a))**-.12 if 0 else np.sign(np.cos(a))*np.abs(np.cos(a))**.75*w*big, low+lift+np.sin(a)**.62*up*(1-.45*open_*np.sin(a)**4), np.full(13, z*big)), -1)
            q[:, 0] = side*(x+HIPS[build])+q[:, 0]
            stations.append(q)
            outline.append((w, x, z))
        p.sheet(np.stack(stations), "shoe", weigh, flip=False, shade=np.tile(.72+.28*np.sin(np.linspace(0, pi, 13)), (17, 1)))
        w, x, z = np.array(outline).T
        out = .0035
        rim = np.concatenate((np.stack((x+(w*big+out), 0*z, z*big), -1), np.stack((x-(w*big+out), 0*z, z*big), -1)[::-1]))
        rim[:, 0] = side*(rim[:, 0]+HIPS[build])
        rim[:, 2] += np.where(z.tolist()+z[::-1].tolist() > np.array(.1), .004, -.003)
        rounds = [rim*np.array((1, 0, 1))+np.array((0, y, 0)) for y in (low+lift+.004, low+lift+.001, low+.003, low)]
        middle = rounds[0].mean(0)
        rounds[0] = middle+(rounds[0]-middle)*np.array((.90, 1, .97))
        rounds[3] = rounds[3]*1.
        # Toe spring: the sole curves up in front.
        for q in rounds: q[:, 1] += .010*smooth(.120, .190, q[:, 2])
        p.tube(np.stack(rounds), "sole", weigh, np.array((.8, 1., .9, .5)), closed=(False, True), flip=side > 0)
        if kind == "trainers":
            for i, z0 in enumerate((.030, .047, .064, .081)):
                w0, h0, x0 = table(SHOE, z0)[0]
                a = np.linspace(pi*.32, pi*.68, 5)
                line = lambda dz, e: np.stack((side*(x0+HIPS[build])+np.cos(a)*(w0*big+.002), low+lift+np.sin(a)**.62*(h0*tall-low-lift)+e, np.full(5, (z0+dz)*big)), -1)
                p.sheet(np.stack((line(-.004, .000), line(-.002, .0035), line(.002, .0030), line(.004, -.002))), "trim", weigh)
        if kind == "boots":
            p.tube(np.stack([leg_ring(build, y, side, e, 14) for y, e in ((.150, .002), (.149, .008), (.120, .009), (.085, .010), (.050, .006))]), "shoe", weigh, np.array((.4, 1., 1., 1., .9)))
        if kind in ("trainers", "loafers", "flats"):
            p.tube(np.stack([leg_ring(build, y, side, e, 12) for y, e in ((.100, -.001), (.070, .002), (.045, .002))]), "skin", weigh)
    return p


# TO CARRY

def box(centre, half, n=20, m=9, p=5.):
    """A soft-cornered box as rings from its top down."""
    v = np.linspace(-1, 1, m)
    k = (1-np.abs(v)**7)**(1/4.)
    k[0] = k[-1] = .55
    return np.stack([ring(np.asarray(centre)+np.array((0, -t*half[1], 0)), (1, 0, 0), (0, 0, 1), half[0]*(.80+.20*s), half[2]*(.70+.30*s), half[2]*(.70+.30*s), n, p) for t, s in zip(v, k)])


def strap(p, points, wide, slot="strap", thick=.006, weigh=None):
    points = np.asarray(points, dtype=float)
    d = np.gradient(points, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    out = points*np.array((1, 0, 1))-np.array((0, 0, -.01))
    out[:, 1] = np.where(points[:, 1] > 1.33, .9*np.abs(out[:, 0]).max()+.05, 0.)
    out -= (out*d).sum(1)[:, None]*d
    out /= np.linalg.norm(out, axis=1)[:, None]
    across = np.cross(d, out)
    rows = np.stack((points-across*wide, points-across*wide+out*thick, points+across*wide+out*thick, points+across*wide), 1)
    p.sheet(rows, slot, weigh or (lambda v: trunk_weights(p.build, v)), shade=np.tile((.6, 1., 1., .6), (len(points), 1)), flip=True)


def backpack(build):
    p = Part("backpack", build)
    back = .128 if build == "slight" else .148
    chest = lambda v: one(v, "Chest")*.65+one(v, "Ribs")*.35
    p.tube(box((0, 1.185, -back-.062), (.125, .185, .066)), "bag", chest, closed=(True, True))
    p.tube(box((0, 1.120, -back-.128), (.095, .085, .022)), "bag", chest, np.linspace(1, .8, 9), closed=(True, True))
    k = WIDER[build]*.7
    for s in (1., -1.):
        front = .128 if build == "slight" else .138
        pts = [(s*(.055+k), 1.345, -back+.012), (s*(.064+k), 1.383, -.052), (s*(.070+k), 1.391, -.010), (s*(.076+k), 1.372, .045), (s*(.083+k), 1.320, front-.036), (s*(.090+k), 1.250, front+.004), (s*(.103+k), 1.180, front-.022),
               (s*(.124+k), 1.120, .040), (s*(.128+k), 1.090, -.030), (s*(.108+k), 1.075, -back+.012)]
        t = np.linspace(0, 1, 22)
        strap(p, np.stack([np.interp(t, np.linspace(0, 1, len(pts)), np.array(pts)[:, i]) for i in range(3)], 1), .018)
    return p


def satchel(build):
    """A small bag at one hip, its strap over the other shoulder."""
    p = Part("satchel", build)
    k = WIDER[build]
    hip = lambda v: one(v, "Pelvis")*.75+one(v, "Spine")*.25
    x, z = .112+k*.3, -.158-k*.3
    turned = lambda q: np.stack(((q[..., 0]*np.cos(.5)-q[..., 2]*np.sin(.5))+x, q[..., 1], (q[..., 0]*np.sin(.5)+q[..., 2]*np.cos(.5))+z), -1)
    p.tube(turned(box((0, .955, 0), (.105, .082, .033))), "bag", hip, closed=(True, True))
    p.tube(turned(box((0, .985, -.030), (.100, .050, .009))), "strap", hip, closed=(True, True))
    t = np.linspace(0, 1, 17)
    a0 = np.array([(.188+k*.4, 1.000, -.066), (.146+k*.7, 1.075, .068), (.040, 1.190, .148), (-.048-k*.4, 1.290, .130), (-.080-k*.6, 1.362, .052), (-.080-k*.6, 1.390, -.014)])
    a1 = np.array([(-.080-k*.6, 1.390, -.014), (-.078-k*.6, 1.355, -.082), (-.050, 1.270, -.126), (-.022, 1.180, -.128), (.006, 1.090, -.134), (.030+k*.2, 1.015, -.150)])
    grow = 1.+.08*(build == "broad")
    for pts in (a0, a1):
        q = np.stack([np.interp(t, np.linspace(0, 1, 6), pts[:, i]) for i in range(3)], 1)
        q[:, 2] *= grow
        strap(p, q, .011)
    return p


def phone(build):
    """In her right hand as it hangs, its face to the palm's side."""
    p = Part("phone", build)
    wrist = at_joint("Hand.R", build)
    big = {"slight": 1., "broad": 1.13}[build]
    # The palm of a hanging hand faces in and a little back; the thumb is in front.
    inward = np.array((.825, 0, -.565))
    fore = np.array((.565, 0, .825))
    down = np.array((.0, -1., .06))
    down /= np.linalg.norm(down)
    long = down*np.cos(.30)+fore*np.sin(.30)
    across = np.cross(long, inward)
    centre = wrist+(down*.088+inward*.030+fore*.010)*big
    def slab(half, lift, thick, slot, shade=1.):
        b = np.arange(16)*TAU/16
        rim = np.sign(np.cos(b))[:, None]*(np.abs(np.cos(b))**.28)[:, None]*half[0]*across+np.sign(np.sin(b))[:, None]*(np.abs(np.sin(b))**.28)[:, None]*half[1]*long
        top = centre+inward*(lift+thick)+rim
        p.tube(np.stack((top, top-inward*thick)), slot, lambda v: one(v, "Hand.R"), shade, closed=(True, True))
    slab((.0365, .0755), -.0045, .0085, "phone")
    slab((.0335, .0715), .0040, .0006, "screen")
    return p


def cup(build):
    """Held upright by a hand whose palm faces in: its sides are square to the fingers."""
    p = Part("cup", build)
    wrist = at_joint("Hand.R", build)
    big = {"slight": 1., "broad": 1.13}[build]
    inward, fore, down = np.array((.825, 0, -.565)), np.array((.565, 0, .825)), np.array((0, -1., 0))
    c = wrist+(down*.080+inward*.046)*big
    rings = [ring(c+fore*h, inward, down, r, r, r, 14) for h, r in ((.062, .030), (.063, .037), (.055, .0385), (.0545, .036), (-.040, .028), (-.041, .024))]
    p.tube(np.stack(rings), "trim", lambda v: one(v, "Hand.R"), np.array((.3, 1., 1., .9, 1., .7)), closed=(True, True))
    return p


def parts(build):
    out = [hands(build), arms(build), bare_legs(build), tee(build), tee(build, True), tee(build, name="polo", polo=True), shirt(build), shirt(build, "shirt_in", True), jumper(build), hoodie(build),
           jacket(build), blazer(build), cardigan(build), coat(build), straight(build), slim(build), wide(build), shorts(build), midi(build), pencil(build), dress(build),
           shoes(build, "trainers"), shoes(build, "boots"), shoes(build, "loafers"), shoes(build, "flats"), backpack(build), satchel(build), phone(build), cup(build)]
    for name, make in (("scarf", scarf), ("roll", roll_neck), ("socks", socks)):
        p = Part(name, build)
        make(p)
        out.append(p)
    return out

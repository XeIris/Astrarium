"""The runabout and the minibus: nose toward -z, the origin on the ground midway between the axles.

A body is a solid, f(p) < 0 inside it, made from the lines a stylist draws: how wide it is at each height, where its nose
and tail are, the line of its top. Panels are cut from its skin, and every corner of one takes its normal from
the solid and not from its triangles. So a reflection runs over a shut line as if it were not there, and a
panel needs few triangles. This is also why the models are written here and not by kit.export().

Built for the right side, +x, and mirrored. In a cabin the driver sits on the left.
"""
import json, struct, sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import numpy as np
import kit
from kit import *
from launch_props import Van, bar, hexed, loft, quad, sweep, text, b as brick
from mathutils.geometry import delaunay_2d_cdt
kit.PROPS.clear()

TAU = math.tau

# ---- lines and solids

class Curve:
    """A line of even curvature through (x, y) points, straight beyond its ends."""
    def __init__(self, *points):
        self.x, self.y = np.array(points, float).T; x, y, n = self.x, self.y, len(points); h = np.diff(x); a = np.eye(n); r = np.zeros(n)
        for i in range(1, n-1):
            a[i, i-1:i+2] = h[i-1], 2*(h[i-1]+h[i]), h[i]; r[i] = 6*((y[i+1]-y[i])/h[i]-(y[i]-y[i-1])/h[i-1])
        self.m = np.linalg.solve(a, r)
    def __call__(self, at):
        x, y, m = self.x, self.y, self.m; at = np.asarray(at, float); q = np.clip(at, x[0], x[-1]); i = np.clip(np.searchsorted(x, q)-1, 0, len(x)-2)
        h = x[i+1]-x[i]; t = (q-x[i])/h; u = 1-t
        slope = (y[i+1]-y[i])/h+h/6*((3*t*t-1)*m[i+1]-(3*u*u-1)*m[i])
        return u*y[i]+t*y[i+1]+h*h/6*((u**3-u)*m[i]+(t**3-t)*m[i+1])+slope*(at-q)

def ease(a, b_, x): t = np.clip((x-a)/(b_-a), 0, 1); return t*t*(3-2*t)
def least(a, b_, k): h = np.maximum(k-np.abs(a-b_), 0)/k; return np.minimum(a, b_)-h**3*k/6
def most(a, b_, k): return -least(-a, -b_, k)

class Solid:
    """f(p) for an (n, 3) array is about the distance outside the skin."""
    def way(self, p, e=.0012):
        """The raw slope of f."""
        return np.stack([(self.f(p+d)-self.f(p-d))/(2*e) for d in np.eye(3)*e], -1)
    def out(self, p):
        g = self.way(p); return g/np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    def settle(self, p, times=7):
        """The skin's point nearest to one already close to it."""
        for _ in range(times): g = self.way(p); p = p-g*np.clip(self.f(p)/np.maximum((g*g).sum(1), 1e-6), -.05, .05)[:, None]
        return p
    def cast(self, p, way, far):
        """Where a line from inside leaves the solid."""
        way = np.asarray(way, float); lo = np.zeros(len(p)); hi = np.full(len(p), float(far))
        for _ in range(26): m = (lo+hi)/2; inside = self.f(p+way*m[:, None]) < 0; lo = np.where(inside, m, lo); hi = np.where(inside, hi, m)
        return p+way*lo[:, None]

class Ring:
    """A wall that goes round: h metres round it from the middle of the nose, + along the right side, at height y.
    In plan each end is a rounded quarter `front` or `rear` deep, squarer as its power grows."""
    def __init__(self, wide, nose, tail, front, rear, powers=(2.8, 3.2), y0=.6, belly=None):
        self.wide, self.nose, self.tail, self.front, self.rear, self.n = wide, nose, tail, front, rear, powers
        self.belly = belly or (lambda z: 1.)
        w = float(wide(np.array([y0]), np.array([0.]))[0]); self.y0 = y0
        self.t = [np.array(Van.quarter(w, l, n)) for l, n in ((front, powers[0]), (rear, powers[1]))]
        self.A = self.t[0][-1, 0]; self.B = self.A+float(tail(y0)-nose(y0))-front-rear; self.H = self.B+self.t[1][-1, 0]
    def at(self, h, y):
        h, y = np.broadcast_arrays(np.asarray(h, float), np.asarray(y, float)); h = (h+self.H) % (2*self.H)-self.H; s = np.where(h < 0, -1., 1.); k = np.abs(h)
        zs, ze = self.nose(y)+self.front, self.tail(y)-self.rear; q = self.H-k; F, R = self.t
        a = np.where(k < self.A, np.interp(k, F[:, 0], F[:, 1]), np.where(k > self.B, np.interp(q, R[:, 0], R[:, 1]), 1.))
        z = np.where(k < self.A, zs-self.front*np.interp(k, F[:, 0], F[:, 2]), np.where(k > self.B, ze+self.rear*np.interp(q, R[:, 0], R[:, 2]), zs+(ze-zs)*(k-self.A)/(self.B-self.A)))
        return np.stack([s*a*self.wide(y, z)*self.belly(z), y, z], -1)
    def h(self, z, y=None):
        """How far round the right side z is."""
        z = np.asarray(z, float); y = self.y0 if y is None else y; zs, ze = self.nose(y)+self.front, self.tail(y)-self.rear; F, R = self.t
        return np.where(z < zs, np.interp((zs-z)/self.front, F[::-1, 2], F[::-1, 0]), np.where(z > ze, self.H-np.interp((z-ze)/self.rear, R[::-1, 2], R[::-1, 0]), self.A+(z-zs)/(ze-zs)*(self.B-self.A)))
    def f(self, x, y, z):
        """About the distance outside the wall."""
        no, ta = self.nose(y), self.tail(y); zs, ze = no+self.front, ta-self.rear; w = self.wide(y, z); a = np.abs(x)/self.belly(z)/w; fore = z < (zs+ze)/2
        c = np.where(fore, (zs-z)/self.front, (z-ze)/self.rear); c = np.maximum(c, 0); n = np.where(fore, *self.n); e = 2e-3
        lean = np.where(fore, self.nose(y+e)-self.nose(y-e), self.tail(y+e)-self.tail(y-e))/(2*e); l = np.where(fore, self.front, self.rear)/np.sqrt(1+lean*lean)
        u, v = np.maximum(a, 1e-6)**n, c**n; r = (u+v)**(1/n)
        return (r-1)*(w*u+l*v)/(u+v)

class Chart:
    """A way of laying (u, v) on a solid's skin."""
    def __init__(self, solid, lay): self.solid, self.lay = solid, lay
    def __call__(self, uv):
        uv = np.asarray(uv, float).reshape(-1, 2); return self.lay(uv[:, 0], uv[:, 1])
    def spot(self, u, v, off=0.):
        p = self([(u, v)]); return Vector((p+self.solid.out(p)*off)[0])
    def out(self, u, v): return Vector(self.solid.out(self([(u, v)]))[0])

class Body(Solid):
    """A wall round it, and a top over it that rounds into the wall over about `roll`."""
    def __init__(self, ring, top, roll):
        self.ring, self.top, self.roll = ring, top, roll
        self.round = Chart(self, lambda h, y: self.settle(ring.at(h, y)))
        self.side = Chart(self, lambda z, y: self.cast(np.stack([np.full_like(z, .3), y, z], -1), (1, 0, 0), 1.1))
        self.over = Chart(self, lambda x, z: self.cast(np.stack([x, np.full_like(x, ring.y0), z], -1), (0, 1, 0), 2.6))
    def f(self, p):
        x, y, z = p.T; e = 2e-3; t, lean = self.top(x, z), (self.top(x, z+e)-self.top(x, z-e))/(2*e)
        return most(self.ring.f(x, y, z), (y-t)/np.sqrt(1+lean*lean), self.roll)

# ---- flat outlines

def within(poly, p):
    """Whether each point is inside a polygon."""
    q = np.asarray(poly, float); r = np.roll(q, -1, 0); x, y = np.asarray(p, float).reshape(-1, 2).T; got = np.zeros(len(x), bool)
    for (x0, y0), (x1, y1) in zip(q, r):
        if y0 != y1: got ^= ((y0 > y) != (y1 > y)) & (x < (x1-x0)*(y-y0)/(y1-y0)+x0)
    return got

def off_line(loops, p):
    """How far each point is from the nearest of some closed lines."""
    p = np.asarray(p, float).reshape(-1, 2); best = np.full(len(p), 9.)
    for q in loops:
        a = np.asarray(q, float); d = np.roll(a, -1, 0)-a; n = np.maximum((d*d).sum(1), 1e-12)
        t = np.clip(((p[:, None]-a)*d).sum(-1)/n, 0, 1); best = np.minimum(best, np.linalg.norm(p[:, None]-a-d*t[..., None], axis=-1).min(1))
    return best

def eased(points, steps=4):
    """A closed outline with corners rounded: (u, v) or (u, v, radius)."""
    out = []; n = len(points)
    for i in range(n):
        q = points[i]; r = q[2] if len(q) > 2 else 0.; c = Vector(q[:2])
        if r <= 0: out.append(tuple(c)); continue
        u, v = Vector(points[i-1][:2])-c, Vector(points[(i+1) % n][:2])-c; lu, lv = u.length, v.length; u /= lu; v /= lv; half = u.angle(v)/2
        d = min(r/math.tan(half), lu*.49, lv*.49); p, w = c+u*d, c+v*d
        for k in range(steps+1): t = k/steps; out.append(tuple(p.lerp(c, t).lerp(c.lerp(w, t), t)))
    return out

def grown(loop, by):
    """An outline moved out by `by`, or in."""
    q = [Vector(p[:2]) for p in loop]; q = [p for i, p in enumerate(q) if (p-q[i-1]).length > 1e-6]; n = len(q); out = []; turn = sum(q[i-1].cross(q[i]) for i in range(n))
    s = by if turn > 0 else -by
    for i in range(n):
        a, z = (q[i]-q[i-1]).normalized(), (q[(i+1) % n]-q[i]).normalized(); m = Vector((a.y+z.y, -a.x-z.x)); l = m.length
        out.append(tuple(q[i]+m/l*s/max(l/2, .35)) if l > 1e-6 else tuple(q[i]))
    return out

def oblong(u0, u1, v0, v1, r=.012, steps=3):
    return eased([(u0, v0, r), (u1, v0, r), (u1, v1, r), (u0, v1, r)], steps)

def arc(c, r, a0, a1, n, squash=1.):
    """Points of an arc in (u, v), its angles in degrees."""
    return [(c[0]+r*math.cos(math.radians(a0+(a1-a0)*i/n)), c[1]+squash*r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]

# ---- parts

Part.skin = None      # The solid that a part's normals come from.
Part.fade = None      # How unworn each corner is, from its place.
Part.sunk = False     # Down in a joint, where little light comes: always matt.
Part.within = False   # Whether it faces into the solid.

def keep(p, q):
    p.skin, p.fade, p.shift, p.within, p.sunk = q.skin, q.fade, q.shift, q.within, q.sunk; return p

def listed(parts):
    out = []
    def walk(p):
        if isinstance(p, Part): out.append(p)
        elif p is not None:
            for q in p: walk(q)
    walk(parts); return out

def other(parts, **swap):
    """The left side's copy of what was made for the right, some of its finishes changed."""
    out = []
    for p in listed(parts): q = keep(p.mirror(), p); q.mat = swap.get(q.mat, q.mat); out.append(q)
    return out

def inward(parts):
    """Turn panels of a skin to face the cabin."""
    for p in listed(parts): bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces[:]); p.within = True
    return parts

def worn(part, f):
    """Mark how unworn a part is: a number, or a function of its corners."""
    for p in listed(part): p.fade = f if callable(f) else (lambda c, k=f: np.full(len(c), float(k)))
    return part

def fresh():
    """A mesh whose corners can be told where they lie. The layer comes first: making it drops corners already held."""
    bm = bmesh.new(); bm.verts.layers.float_vector.new("lie"); return bm

def told(bm, verts, uv):
    """Remember where corners lie on their tile, in metres."""
    l = bm.verts.layers.float_vector.get("lie") or bm.verts.layers.float_vector.new("lie")
    for v, (a, c) in zip(verts, uv): v[l] = (a, c, 1)

def web(rows, mat, closed=False, uv=None, smooth=60., flip=False, wrap=False):
    """A sheet over rows of as many points each; `closed` joins each row's ends, `wrap` the first row to the last."""
    bm = fresh(); g = [[bm.verts.new(p) for p in r] for r in rows]
    if uv is None:
        run = [0.]; up = [0.]
        for p, q in zip(rows[0], rows[0][1:]): run.append(run[-1]+(Vector(q)-Vector(p)).length)
        for p, q in zip(rows, rows[1:]): up.append(up[-1]+(Vector(q[len(q)//2])-Vector(p[len(p)//2])).length)
        uv = [[(a, c) for a in run] for c in up]
    told(bm, [v for r in g for v in r], [q for r in uv for q in r])
    n = len(g[0]); rows_ = list(zip(g, g[1:]))+([(g[-1], g[0])] if wrap else [])
    for lo, hi in rows_:
        for i in range(n if closed else n-1):
            q = []
            for v in (lo[i], lo[(i+1) % n], hi[(i+1) % n], hi[i]):
                if v not in q and all((v.co-w.co).length > 1e-7 for w in q): q.append(v)
            if len(q) > 2: bm.faces.new(q[::-1] if flip else q)
    return Part(bm, mat, None, smooth)

def sheet(on, outline, mat, rows=(), cols=(), holes=(), folds=(), off=0., lip=.013, clear=.02, open_=False, seams=()):
    """A panel cut from a skin along `outline` in a chart's (u, v), less its holes. It is cut across at `rows` and `cols`,
    or along the lines `folds` where the skin turns sharply. Its edge is turned in by `lip`, dark so that a joint reads
    as one, and those of its holes unless they are left `open_` for something else to line. `mat` may go by the place, f(u, v), changing along `seams`."""
    def cut(loop):
        out = []; n = len(loop)
        for i in range(n):
            a, z = loop[i][:2], loop[(i+1) % n][:2]; long = math.dist(a, z); ts = set()
            if long < 1e-6: continue
            for lines, k in ((cols, 0), (rows, 1)):
                if abs(z[k]-a[k]) > 1e-6: ts |= {round((c-a[k])/(z[k]-a[k]), 6) for c in lines}
            gap = .010/long; got = [0.]
            for t in sorted(t for t in ts if gap < t < 1-gap):
                if t-got[-1] > gap: got.append(t)
            out += [(a[0]+(z[0]-a[0])*t, a[1]+(z[1]-a[1])*t) for t in got]
        return out
    loops = [cut(q) for q in (outline, *holes)]; pts = [q for l in loops for q in l]; edges = []; k = 0
    for l in loops: edges += [(k+i, k+(i+1) % len(l)) for i in range(len(l))]; k += len(l)
    rim = len(pts)
    free = lambda p, room: within(outline, p) & ~np.any([within(h, p) for h in holes]+[np.zeros(len(p), bool)], 0) & (off_line(loops, p) > room)
    for line in folds:
        p = np.array(line, float); ok = free(p, .004); last = None
        for q, good in zip(p, ok):
            if good:
                pts.append(tuple(q))
                if last is not None: edges.append((last, len(pts)-1))
                last = len(pts)-1
            else: last = None
    k = len(pts)
    for line in seams: edges += [(len(pts)+i, len(pts)+i+1) for i in range(len(line)-1)]; pts += [tuple(q) for q in line]
    grid = np.array([(u, v) for u in cols for v in rows] or np.zeros((0, 2)), float)
    if len(grid):
        ok = free(grid, clear)
        if len(folds)+len(seams): ok &= np.linalg.norm(grid[:, None]-np.array(pts[rim:])[None], axis=-1).min(1) > clear*.8
        pts += [tuple(q) for q in grid[ok]]
    # A little noise keeps four points of a grid from lying on one circle.
    flat, _, faces, *_ = delaunay_2d_cdt([Vector(p) for p in pts], edges, [], 0, 1e-6)
    uv = np.array([tuple(v) for v in flat]); mid = np.array([uv[list(f)].mean(0) for f in faces]); ok = within(outline, mid)
    for h in holes: ok &= ~within(h, mid)
    p = on(uv); n = on.solid.out(p); p = p+n*off; out = []; faces = [(f, tuple(m)) for f, m, good in zip(faces, mid, ok) if good]; name = mat if callable(mat) else (lambda u, v: mat)
    for m in sorted({name(*q) for _, q in faces}):
        bm = fresh(); vs = [bm.verts.new(q) for q in p]; told(bm, vs, uv)
        for f, q in faces:
            if name(*q) == m: i, j, l = f[:3]; bm.faces.new([vs[c] for c in (f if np.cross(p[j]-p[i], p[l]-p[i]).dot(n[i]) > 0 else f[::-1])])
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); face = Part(bm, m, None, 60.); face.skin = on.solid; out.append(face)
    if lip:
        for l in loops[:1] if open_ else loops:
            q = on(l); m = on.solid.out(q); q = q+m*off; c = q.mean(0); turn = sum(np.cross(q[i-1]-c, q[i]-c).dot(m[i]) for i in range(len(q))); same = (turn > 0) == (l is loops[0]); n_ = len(l)
            by = {}
            for i in range(n_): by.setdefault(name((l[i][0]+l[(i+1) % n_][0])/2, (l[i][1]+l[(i+1) % n_][1])/2), []).append(i)
            for key in sorted(by):
                bm = bmesh.new(); a, z = [bm.verts.new(v) for v in q], [bm.verts.new(v) for v in q-m*lip]
                for i in by[key]: j = (i+1) % n_; f = (a[i], z[i], z[j], a[j]); bm.faces.new(f if same else f[::-1])
                bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); out.append(Part(bm, TRIM if key in PAINTED else key, None, 50.)); out[-1].sunk = out[-1].mat == TRIM
    return out

def ribbon(on, line, wide, mat, off=0.):
    """A flat strip along a line in a chart: the dark behind a joint, a seal."""
    a = np.array(line, float); d = np.gradient(a, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9); s = np.stack([-d[:, 1], d[:, 0]], -1)*wide/2
    p, q = on(a+s), on(a-s); m = on.solid.out(on(a)); p, q = p+m*off, q+m*off
    flip = np.cross(q[1]-q[0], p[0]-q[0]).dot(m[0]) < 0
    out = web([q.tolist(), p.tolist()], mat, flip=flip); out.skin = on.solid; out.sunk = True; return out

def kept_in(parts, *solids, by=.018):
    """Draw in whatever of an inside comes nearer than `by` to the skin of the solids it is in."""
    for p in listed(parts):
        vs = list(p.bm.verts); at = np.array([tuple(v.co) for v in vs])
        for _ in range(4):
            f = np.stack([s.f(at) for s in solids]); k = f.argmin(0); far = f.min(0)+by; n = np.stack([s.out(at) for s in solids])[k, np.arange(len(at))]; at = at-n*np.maximum(far, 0.)[:, None]
        for v, c in zip(vs, at): v.co = Vector(c)
    return parts

# ---- writing

def corner_normals(bm, limit):
    """Each face corner's normal: its faces' that meet it without a sharp edge, the large ones first."""
    out = {}
    for v in bm.verts:
        left = set(v.link_faces)
        while left:
            f = left.pop(); group = [f]; todo = [f]
            while todo:
                g = todo.pop()
                for e in v.link_edges:
                    if g in e.link_faces and len(e.link_faces) == 2 and e.calc_face_angle(0) <= limit:
                        o = e.link_faces[0] if e.link_faces[1] is g else e.link_faces[1]
                        if o in left: left.remove(o); group.append(o); todo.append(o)
            n = sum((g.normal*g.calc_area()**1.5 for g in group), Vector())
            n = n.normalized() if n.length > 1e-12 else f.normal.copy()
            for g in group: out[g.index, v.index] = n
    return out

def write(name, parts, out, floor=True, reach=.5, rays=48, shade=.85, around=()):
    """Write a model as kit.export() does, with the solids' normals. What is `around` it shades it and is not written."""
    flat = listed(parts); near_v, near_f = [], []
    for p in flat+listed(around):
        k = len(near_v); p.bm.verts.index_update(); near_v += [v.co.copy() for v in p.bm.verts]; near_f += [[k+v.index for v in f.verts] for f in p.bm.faces]
    tree = BVHTree.FromPolygons(near_v, near_f, all_triangles=False, epsilon=0.); dirs = kit._hemisphere(rays); by = {}
    def open_(at, n):
        """How much of what a point could see within `reach` is clear."""
        t = (X if abs(n.x) < .7 else Y).cross(n).normalized(); c = n.cross(t); hit = 0.
        for x, y, z in dirs:
            d = t*x+c*y+n*z; far = tree.ray_cast(at, d, reach)[3]
            if floor and d.y < -1e-3 and at.y >= 0:
                down = at.y/-d.y
                if down < reach and (far is None or down < far): far = down
            if far is not None: hit += 1.-far/reach
        return 1.-shade*hit/rays
    for i, p in enumerate(flat):
        bm = p.bm; bm.normal_update(); bm.verts.index_update(); bm.faces.index_update(); co = np.array([tuple(v.co) for v in bm.verts]).reshape(-1, 3)
        soft = corner_normals(bm, math.radians(p.smooth)); lie = bm.verts.layers.float_vector.get("lie"); exact = seen_ = None
        if p.skin:
            # From a little above the skin, so that a joint does not darken what is beside it, and evened out over it.
            exact = p.skin.out(co)*(-1 if p.within else 1); seen_ = np.array([open_(v.co+Vector(n)*.014, Vector(n)) for v, n in zip(bm.verts, exact)])
            for _ in range(2): seen_ = np.array([.4*seen_[v.index]+.6*np.mean([seen_[e.other_vert(v).index] for e in v.link_edges]) for v in bm.verts])
        g = kit._grain(p); s1 = (Y if abs(g.y) < .7 else X).cross(g).normalized(); s2 = g.cross(s1); piece = (i*.618034) % 1; shift = p.shift or ((piece*7.3, (piece*91.7) % 1*5.1))
        fade = np.ones(len(co)) if p.sunk else np.clip(p.fade(co), 0, 1) if p.fade else dusty(co) if p.mat in PAINTED else np.ones(len(co)); seen = {}; rows = by.setdefault(p.mat, [])
        for tri in bm.calc_loop_triangles():
            f = tri[0].face; n0 = f.normal; axis = max((g, -g, s1, -s1, s2, -s2), key=n0.dot); wide = s1 if abs(axis.dot(g)) > .5 else g; high = axis.cross(wide)
            for loop in tri:
                v = loop.vert; k = v.index
                if exact is not None and n0.dot(Vector(exact[k])) > .6: n, ao = exact[k], seen_[k]
                else:
                    n = soft[f.index, k]; key = (k, round(n0.x, 1), round(n0.y, 1), round(n0.z, 1))
                    if key not in seen: seen[key] = open_(v.co.lerp(f.calc_center_median(), .02)+n0*.0015, n0)
                    ao = seen[key]
                uv = (v[lie].x+shift[0], v[lie].y+shift[1]) if lie and v[lie].z else (v.co.dot(wide)+shift[0], v.co.dot(high)+shift[1])
                rows.append((*v.co, *n, *uv, ao*.3 if p.sunk else ao, fade[k], piece))
    blob, views, accs, prims, count = b"", [], [], [], 0
    def put(a, kind, comp, target, **more):
        nonlocal blob
        blob += b"\0"*(-len(blob) % 4); views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob += a.tobytes()
        accs.append({"bufferView": len(views)-1, "componentType": comp, "count": len(a) if kind != "SCALAR" else a.size, "type": kind, **more}); return len(accs)-1
    mats = sorted(by)
    for m in mats:
        a = np.array(by[m]); q = np.round(a*np.array([5e4]*3+[250]*3+[4e3]*2+[255]*3)).astype(np.int64)
        _, first, back = np.unique(q, axis=0, return_index=True, return_inverse=True); order = np.argsort(np.argsort(first)); back = order[back.reshape(-1)]; a = a[np.sort(first)]
        tri = back.reshape(-1, 3); tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]; count += len(tri)
        pos, nor = a[:, :3].astype("<f4"), a[:, 3:6]; nor = (nor/np.linalg.norm(nor, axis=1, keepdims=True)).astype("<f4")
        col = np.round(np.concatenate([a[:, 8:11], np.ones((len(a), 1))], 1)*255).astype(np.uint8); small = len(a) < 65535
        prims.append({"attributes": {"POSITION": put(pos, "VEC3", 5126, 34962, min=pos.min(0).tolist(), max=pos.max(0).tolist()), "NORMAL": put(nor, "VEC3", 5126, 34962),
            "TEXCOORD_0": put((a[:, 6:8]*(1, -1)).astype("<f4"), "VEC2", 5126, 34962), "COLOR_0": put(col, "VEC4", 5121, 34962, normalized=True)},
            "indices": put(tri.astype("<u2" if small else "<u4").reshape(-1), "SCALAR", 5123 if small else 5125, 34963), "material": len(prims)})
    blob += b"\0"*(-len(blob) % 4)
    head = json.dumps({"asset": {"version": "2.0", "generator": "motor_props.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": name}], "meshes": [{"name": name, "primitives": prims}],
        "materials": [{"name": m} for m in mats], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}, separators=(",", ":")).encode(); head += b" "*(-len(head) % 4)
    path = pathlib.Path(out).resolve()/f"{name}.glb"
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(head)+len(blob))+struct.pack("<I4s", len(head), b"JSON")+head+struct.pack("<I4s", len(blob), b"BIN\0")+blob)
    every = np.concatenate([np.array(r)[:, :3] for r in by.values()]); lo, hi = every.min(0), every.max(0)
    print("PROP %s %d tris, %s, x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f, %d KB" % (name, count, "+".join("%s:%d" % (m, len(by[m])//3) for m in mats), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2], path.stat().st_size//1024), flush=True)

kit.export = write

# ---- the runabout

AXLE, TYRE = 1.24, .31

def line(z): return .800+.016*z            # The height of the crease along its side, and of the bonnet's joint.

def _flank(y, z):
    """Half the lower body's width: a tuck above the sill, a hollow in the doors, a crease, a shoulder turning in."""
    t = y-(line(z)-.80); door = ease(-1.0, -.55, z)*ease(1.0, .60, z)
    tuck = .8515-.30*np.maximum(.415-t, 0)**1.25-.012*ease(.36, .20, t); mid = .8520+.030*(t-.80)-.0085*door*np.exp(-((t-.60)/.11)**2); high = .8560-.62*(t-.80)
    w = least(least(tuck, mid, .030), high, .016)
    for a in (-AXLE, AXLE):
        r = np.hypot(z-a, t-.325); w = w+.0120*ease(.475, .400, r)*ease(.20, .30, t)
    return w

_bonnet = Curve((-1.95, .728), (-1.85, .770), (-1.70, .815), (-1.50, .859), (-1.30, .899), (-1.10, .934), (-.80, .960), (0., .975), (1., .992), (1.8, 1.0))
LOW = Body(Ring(_flank, Curve((.10, -1.775), (.20, -1.838), (.32, -1.880), (.46, -1.900), (.60, -1.895), (.72, -1.868), (.80, -1.830), (.90, -1.765)), Curve((.14, 1.725), (.26, 1.795), (.40, 1.818), (.55, 1.820), (.70, 1.808), (.85, 1.788), (1.0, 1.765)),
    .48, .40, (2.7, 3.0), .6, lambda z: 1-.022*np.abs(z/1.5)**2.4), lambda x, z: _bonnet(z)-.052*np.abs(x/.80)**2.3, .085)
_waist = Curve((.80, .806), (.95, .786), (1.10, .756), (1.25, .719), (1.40, .674), (1.50, .640), (1.62, .595))
_roof = Curve((-.6, 1.466), (-.3, 1.524), (0., 1.566), (.35, 1.594), (.7, 1.600), (1.1, 1.584), (1.5, 1.544), (1.75, 1.512))
HIGH = Body(Ring(lambda y, z: _waist(y), Curve((.88, -1.262), (.95, -1.160), (1.10, -.940), (1.25, -.715), (1.40, -.478), (1.52, -.270), (1.64, -.03)), Curve((.90, 1.772), (1.05, 1.744), (1.2, 1.706), (1.4, 1.640), (1.5, 1.598), (1.62, 1.54)),
    .46, .36, (2.5, 3.0), 1.1, lambda z: 1-.030*np.abs((z-.1)/1.4)**2.2), lambda x, z: _roof(z)-.050*np.abs(x/.60)**2.2, .17)

def meet(low, high, z, lo=.84, hi=.99):
    """The height at which one body's side passes inside another's."""
    z = np.asarray(z, float); a, c = np.full(len(z), lo), np.full(len(z), hi)
    for _ in range(24):
        m = (a+c)/2; over = low.side(np.stack([z, m], -1))[:, 0] > high.side(np.stack([z, m], -1))[:, 0]; a = np.where(over, m, a); c = np.where(over, c, m)
    return a

_z = np.array([-1.02, -.95, -.87, -.758, -.5, -.2, .1, .4, .8, 1.05, 1.3, 1.5, 1.6])
belt = Curve(*zip(_z, meet(LOW, HIGH, _z)))

PAINT, TRIM, PLATE, HEAD, TAIL = "motor_paint", "motor_trim", "motor_plate", "motor_head", "motor_tail"
def dusty(co): return .45+.55*ease(.24, .60, co[:, 1])      # Dust, thickest at the sills: how unworn paint is.
PAINTED = (PAINT, "motor_coach", "motor_coach_low", "motor_coach_line")
GAP = .0036

def placed(part, at, way, up=Y):
    """Turn a part whose +z faces out and +y up to face `way`, and put it at a point."""
    n = Vector(way).normalized(); x = Vector(up).cross(n).normalized(); m = Matrix((x, n.cross(x), n)).transposed()
    for p in listed(part):
        for v in p.bm.verts: v.co = m @ v.co+Vector(at)
        if p.grain is not None: p.grain = m @ Vector(p.grain)
    return part

def knob(profile, mat, sides=20):
    """A turned part, (radius, how far it stands out)."""
    return lathe(profile, mat, sides, X).turn(90, X)

def rims(on, loops, mat, smooth=50.):
    """Bands between closed lines in a chart, each (line, how far out), from the outside in."""
    rows = []
    for l, off in loops: p = on(l); rows.append((p+on.solid.out(p)*off).tolist())
    return web(rows, mat, True, smooth=smooth, flip=not _turned(on, loops[0][0]))

def _turned(on, loop):
    q = on(loop); c = q.mean(0); return sum(np.cross(q[i-1]-c, q[i]-c).dot(on.solid.out(c[None])[0]) for i in range(len(q))) > 0

def lid(on, loop, off, mat):
    """A flat floor inside a closed line."""
    p = on(loop); p = p+on.solid.out(p)*off; bm = bmesh.new(); vs = [bm.verts.new(q) for q in p]; c = bm.verts.new(p.mean(0)); flip = _turned(on, loop)
    for i in range(len(vs)): bm.faces.new((c, vs[i-1], vs[i])[::1 if flip else -1])
    return Part(bm, mat)

ARCH, ARCH_Y = .372, .325
def side_h(z, y): return float(LOW.ring.h(z, y))
def seam_h(h):
    """The crease carried round the nose: its height at h."""
    y = np.full(np.shape(h), .78)
    for _ in range(4): y = line(LOW.ring.at(h, y)[..., 2])
    return y
def pillar(y): return HIGH.ring.nose(y)+.272      # The rear edge of the windscreen's pillar.
CANT = 1.452                                      # The roof's joint over the side windows.

DOOR = (-.754, .380)
HINGE = Vector((-.812, .30, -.728))
BACK = [(.836, .305), (.845, .45), (.888, .57), (.965, .69), (1.020, .775), (1.046, .85)]    # The rear door's trailing edge.
SIDE_ROWS = (.36, .46, .60, .70, .872); SIDE_COLS = (-1.45, -1.24, -1.03, -.45, -.15, .15, .6, .8, 1.0, 1.24, 1.42)
CORNER = [i*.140 for i in range(-9, 10)]

def crease(z0, z1, n=9): return [[(z, line(z)+d) for z in np.linspace(z0, z1, n)] for d in (-.009, 0., .009)]
def flare(at, a0, a1, on=lambda z, y: (z, y)): return [[on(*p) for p in arc((at, ARCH_Y), r, a0, a1, 12)] for r in (.398, .428, .470)]

def notched(loop, rows, k=1):
    """A closed line with a point wherever it crosses one of `rows`, or of columns for k 0, as sheet() cuts it."""
    out = []
    for a, z in zip(loop, [*loop[1:], loop[0]]):
        t = sorted((c-a[k])/(z[k]-a[k]) for c in rows if min(a[k], z[k])+.006 < c < max(a[k], z[k])-.006); out += [a, *[(a[0]+(z[0]-a[0])*q, a[1]+(z[1]-a[1])*q) for q in t]]
    return out

EDGE = (.46, .60, .70, .77, .80, .83, .86)      # Where an upright joint bends with the skin.

def door_skin(z0, z1, back=None):
    """A door below the glass, its joint already taken off."""
    g = GAP/2; hi = lambda z: float(belt(z))+.002
    if back is None: o = [(z0+g, .305, .022), (z1-g, .305, .022), (z1-g, hi(z1)), *[(z, hi(z)) for z in np.linspace(z1-g, z0+g, 6)[1:-1]], (z0+g, hi(z0))]
    else:
        e = [(z-g, y) for z, y in back]; o = [(z0+g, .305, .022), (e[0][0], .305, .03), *e[1:], (e[-1][0]+.004, hi(1.05)), *[(z, hi(z)) for z in np.linspace(1.05, z0+g, 5)[1:-1]], (z0+g, hi(z0))]
    return notched(eased(o, 3), EDGE)

def door_frame(z0, z1, back=None):
    """The black frame over it, and the opening in it."""
    g = GAP/2; top = CANT-g; lo = lambda z: float(belt(z))+.004
    if back is None:
        fore = [(float(pillar(y))+GAP, y) for y in np.linspace(top, 1.045, 7)]
        o = [(z0+g, lo(z0)), (z1-g, lo(z1)), (z1-g, top), *fore, (z0+g, 1.030)]
        hole = [(z0+.045, lo(z0)+.016, .02), (z1-.052, lo(z1)+.016, .02), (z1-.052, top-.036, .045), (float(pillar(top-.036))+.070, top-.036, .05), (z0+.045, 1.012, .03)]
    else:
        o = [(z0+g, lo(z0)), (1.048, lo(1.05)), (1.020, 1.15), (.978, top), (z0+g, top)]
        hole = [(z0+.052, lo(z0)+.016, .02), (1.000, lo(1.)+.016, .03), (.972, 1.15, .1), (.930, top-.036, .05), (z0+.052, top-.036, .045)]
    return o, eased(hole, 3)

GLASS_ROWS = (1.02, 1.14, 1.26, 1.36, 1.41); GLASS_COLS = (-.6, -.3, 0., .22, .6, .8, 1.2, 1.35)
def frame_(o, hole): return sheet(HIGH.side, o, TRIM, GLASS_ROWS, GLASS_COLS, [hole], lip=.010, clear=.03)
def gloss(parts): return worn(parts, 0.)

def lamp(on, u, v, w, h, r=.055, deep=.050):
    """The hole for a lamp, and a dish behind it: its outline, its parts, and where its middle is."""
    hole = oblong(u-w/2, u+w/2, v-h/2, v+h/2, r, 3); q = lambda by: grown(hole, by)
    return hole, [gloss(rims(on, [(hole, 0.), (q(-.004), -.006), (q(-.020), -deep)], TRIM)), gloss(lid(on, q(-.020), -deep, TRIM))]

def ringlight(on, hole, by, off, size, mat, start, end):
    """Part of a light guide that runs round inside a lamp, from one share of its way round to another."""
    q = grown(hole, by); n = len(q); a, z = round(start*n), round(end*n); p = on([q[i % n] for i in range(a, z+1)]); p = p+on.solid.out(p)*off
    return sweep([tuple(c) for c in p], [(-size, -size*.6), (size, -size*.6), (size*.75, size), (-size*.75, size)], mat)

FRONT_LAMP, FRONT_ROUND, LENSES = (.600, .648, .250, .168), .076, ((-.030, .036), (.052, .024))
REAR_LAMP = (LOW.ring.H-.735, .775, .150, .235)
SLOT, SLATS = (.46, .322, .402, .038), (.341, .362, .383)      # The slot for air under the plate, and what lies across it.
REAR_DOORS = True                                               # Without them the rear wing runs on to the front door.

def front_lamp():
    u, v, w, h = FRONT_LAMP; on = LOW.round; hole, out = lamp(on, u, v, w, h, FRONT_ROUND, .052); c = on.spot(u-.01, v, -.040); way = Vector((.10, .02, -1))
    out += [ringlight(on, hole, -.016, -.016, .0055, HEAD, .02, .72), ringlight(on, hole, -.016, -.016, .0055, "motor_blink_r", .74, 1.)]
    # A projector lens in its bezel, and a smaller one for the far beam.
    for dx, r in LENSES:
        at = c+Vector((dx*.93, 0, dx*.40))
        out += [placed(gloss(knob([(r*1.36, -.004), (r*1.36, .012), (r*1.05, .006)], TRIM, 14)), at, way), placed(knob([(r*1.05, .004), (r*.86, .019), (r*.48, .028), (0, .031)], HEAD, 14), at, way)]
    return hole, out

def rear_lamp():
    u, v, w, h = REAR_LAMP; on = LOW.round; hole, out = lamp(on, u, v, w, h, .060, .040)
    out += [ringlight(on, hole, -.015, -.012, .0065, TAIL, 0., 1.)]
    for y, d, mat in ((v+.052, .030, TAIL), (v+.012, .030, TAIL), (v-.028, .030, "motor_blink_r"), (v-.066, .026, PLATE)):
        p = sheet(on, oblong(u-.045, u+.045, y-d/2, y+d/2, .010, 1), mat, (), (u,), off=-.020, lip=.016)
        for q in p:
            if mat == PLATE: q.shift = (.30, .30-y)
        out += p
    return hole, out

def fascia():
    """The nose from arch to arch, in one piece: lamps, a slot for air, a place for the plate, the charging flap."""
    on = LOW.round; e = lambda z, y: (side_h(z, y), y)
    half = [(0., .236), *[(h, .236) for h in (.30, .60, .78)], e(-1.585, .232), *[e(*p) for p in arc((-AXLE, ARCH_Y), ARCH, 193, 146, 7)], e(-1.572, .62), e(-1.592, .70), (side_h(-1.606, .77), 0)]
    h1 = half[-1][0]; top = [(h, float(seam_h(np.array(h)))-GAP/2) for h in np.linspace(h1, 0., 9)]; right = half[:-1]+top
    o = right+[(-h, y) for h, y in right[-2:0:-1]]
    hole, bits = front_lamp(); slot = oblong(-SLOT[0], SLOT[0], *SLOT[1:], 3); flap = oblong(-.105, .105, .592, .706, .034, 3); out = [bits, other(bits, motor_blink_r="motor_blink_l")]
    fold = [[(h, float(seam_h(np.array(h)))-.020) for h in np.linspace(-h1+.02, h1-.02, 19)]]+[l for s in (1, -1) for l in [[(s*u, y) for u, y in f] for f in flare(-AXLE, 189, 150, e)[:2]]]
    out += sheet(on, o, PAINT, (.28, .45, .53, .60, .70), CORNER, [hole, [(-u, v) for u, v in hole[::-1]], slot, flap], fold, clear=.030, open_=True)
    out += sheet(on, grown(flap, -GAP), PAINT, (.65,), (-.05, .05), lip=.010)+[ribbon(on, flap+flap[:1], .03, TRIM, -.011)]
    # The campus's mark on the flap: a ring with something in orbit on it.
    c = (0., .649); ring_ = lambda r: arc(c, r, 0, 360, 18)[:-1]; band = rims(on, [(ring_(.0295), .0022), (ring_(.0220), .0022)], TRIM); out.append(band)
    a = math.radians(38); dot_ = placed(knob([(.0075, 0), (.0075, .002), (.0055, .003), (0, .0032)], TRIM, 10), on.spot(.026*math.cos(a), c[1]+.026*math.sin(a)), on.out(0, c[1])); out.append(dot_)
    # Behind the slot, its slats.
    out += [rims(on, [(slot, 0.), (grown(slot, -.004), -.006), (grown(slot, -.010), -.055)], TRIM), lid(on, grown(slot, -.010), -.055, TRIM)]
    for y in SLATS:
        p = on([(u, y) for u in np.linspace(.01-SLOT[0], SLOT[0]-.01, 8)]); p = p-on.solid.out(p)*.016; out.append(sweep([tuple(q) for q in p], [(-.011, -.0035), (.011, -.0035), (.011, .0035), (-.011, .0035)], TRIM))
    # A dark lip under it all.
    lip = [(h, .236) for h in np.linspace(-half[4][0], half[4][0], 19)]; p = on(lip); n = on.solid.out(p)*np.array([1, 0, 1]); n /= np.linalg.norm(n, axis=1, keepdims=True); rows = [p-n*.004, p+n*.010-[0, .012, 0], p+n*.008-[0, .050, 0], p-n*.16-[0, .062, 0]]
    out.append(web([r.tolist() for r in rows], TRIM, flip=False))
    return out

def plate(at, way, mat=PLATE):
    """A number plate on its holder, .42 by .11 m."""
    face = quad(.42, .11, (0, 0, .0085), mat); told(face.bm, face.bm.verts, [(v.co.x+.21, v.co.y+.055) for v in face.bm.verts]); face.shift = (0., 0.)
    return placed([brick((.436, .126, .008), (0, 0, .004), TRIM, .003), face], at, way)

def seal(zs, end=1.):
    """The rubber along the foot of the side glass, thinning to `end`."""
    return sweep([LOW.side.spot(z, float(belt(z)))+Vector((.001, .001, 0)) for z in zs], [(-.010, -.002), (.006, -.002), (.007, .005), (-.004, .008)], TRIM, scale=lambda t: 1.-(1.-end)*t*t)
def door_seal(): return seal((DOOR[0]+GAP/2, -.60, -.40, -.20, 0., .20, DOOR[1]-GAP/2))

def prow():
    """The outside as far back as the front doors, but for the driver's: its right side, then what is mirrored, then the middle."""
    JOINT = (-1.08, -1.15, -1.225, -1.30, -1.375, -1.45, -1.525); SHOULDER = (.792, .803, .815, .83, .852, .872)      # Points that wing and bonnet share.
    g = GAP/2; right, both, mid = [], [], []; mid += fascia(); e = lambda z, y: (side_h(z, y), y)
    # The wing.
    a, z1 = arc((-AXLE, ARCH_Y), ARCH, 146, -3.9, 16), DOOR[0]-g; up = [(z, float(belt(z))+.002) for z in (z1, -.81, -.87, -.93, -.98)]+[(-1.0144, y) for y in (.888, *SHOULDER[::-1])]
    o = [*a, (-.862, .305), (z1, .305), *up, *[(z, line(z)-g) for z in (-1.0144, *JOINT)], (-1.603, line(-1.6)-g), (-1.592+GAP, .70), (-1.572+GAP, .62)]
    both += sheet(LOW.side, notched(o, EDGE), PAINT, SIDE_ROWS, SIDE_COLS, folds=flare(-AXLE, 142, 4)+crease(-1.02, -.76, 4)+[[(z, float(belt(z))-d) for z in (-1.0, -.96, -.92, -.88, -.84, -.80, -.77)] for d in (.009, .026)])
    # The passenger's door, and the frame over it.
    right += sheet(LOW.side, door_skin(*DOOR), PAINT, SIDE_ROWS, SIDE_COLS, folds=crease(-.74, .37, 7)); right += gloss(frame_(*door_frame(*DOOR)))
    # What is seen in the joints.
    both += [upright(DOOR[1], .30, float(belt(.4))), upright(DOOR[0], .30, float(belt(-.75))), *gloss([upright(DOOR[0], .89, 1.03, HIGH), ribbon(HIGH.side, [(float(pillar(y))+g, y) for y in np.linspace(1.03, 1.45, 8)], .03, TRIM, -.0095), upright(DOOR[1], .90, 1.45, HIGH)]),
        ribbon(LOW.round, [e(-1.548, .533), e(-1.570, .62), e(-1.590, .70), e(-1.604, .78)], .034, TRIM, -.0125), ribbon(LOW.side, [(-1.016, y) for y in (.77, .80, .83, .86, .90)], .034, TRIM, -.0125)]
    both.append(seal((-1.016, -.99, -.96, -.93, -.90, -.86, -.80, DOOR[0]-g))); right.append(door_seal())
    # The windscreen's surround, its pillars, and the corner in front of each door.
    on = HIGH.round; k = lambda z, y: float(HIGH.ring.h(z, y)); foot = .905
    half = [(0., foot), (.45, foot), (.8, foot-.01), (k(-.93, .893), .893), (k(-.86, .887), .887), (k(DOOR[0]-g, .886), .886), (k(DOOR[0]-g, 1.032), 1.032), *[(k(float(pillar(y)), y), y) for y in np.linspace(1.046, 1.40, 6)], *[(h, float(_header(h))-g) for h in np.linspace(k(float(pillar(1.44)), 1.44), 0., 8)]]
    o = half+[(-h, y) for h, y in half[-2:0:-1]]
    mid += gloss(sheet(on, o, TRIM, (.93, 1.05, 1.2, 1.35, 1.44), [i*.15 for i in range(-6, 7)], [SCREEN], lip=.008, clear=.03))
    # The bonnet: from the crease up over the shoulder, back to the windscreen.
    on = LOW.round; fore = side_h(-1.60, .78); hs = np.linspace(-fore, fore, 19); side_ = [LOW.side.spot(z, line(z)+g) for z in (-1.018, *JOINT)]; s = [Vector(q) for q in on([(h, float(seam_h(np.array(h)))+g) for h in hs])]; s = side_+s[::-1]+[Vector((-q.x, q.y, q.z)) for q in side_[::-1]]
    back_ = [Vector(HIGH.ring.at(h, .925)) for h in np.linspace(-.93, .93, 15)]; out_ = [q+Vector((n.x, 0, n.z)).normalized()*.058 for q, n in ((q, Vector(HIGH.out(np.array([q]))[0])) for q in back_)]
    shoulder = [LOW.side.spot(-1.018, y) for y in (*SHOULDER, .888)]; rear = [Vector((-q.x, q.y, q.z)) for q in shoulder]+out_+shoulder[::-1]
    o = [(p[0], p[2]) for p in s]+[(q.x, q.z) for q in rear]; folds = []
    for d in (.003, .014, .036, .080): m = grown([(p[0], p[2]) for p in s], -d); folds.append([q for q in m[1:-1]])
    mid += sheet(LOW.over, o, PAINT, (-1.6, -1.45, -1.3, -1.17), (-.5, -.3, -.1, .1, .3, .5), folds=folds, clear=.035)
    hs = np.linspace(-1, 1, 17)*side_h(-1.018, .8); mid.append(ribbon(on, [(h, float(seam_h(np.array(h)))) for h in hs], .034, TRIM, -.0125))
    # The dark well before the glass, where the wipers live.
    o = [(q.x, q.z-.006) for q in out_]+[(q.x*.985, q.z+.02) for q in back_[::-1]]; mid += gloss(sheet(LOW.over, o, TRIM, (), (-.4, -.2, 0., .2, .4), off=-.012, lip=0.))
    return right, both, mid

def upright(z, a, c, body=None):
    """The dark behind an upright joint, from one height to another."""
    l = [(z, y) for y in (a, *[q for q in EDGE if a+.03 < q < c-.015], *([1.0, 1.15, 1.30] if c > 1.2 else []), c)]; return ribbon(LOW.side, l, .034, TRIM, -.0125) if body is None else ribbon(body.side, l, .03, TRIM, -.0095)

def stern():
    """The rest of it, from the front doors back, and the roof: what is mirrored, then the middle."""
    g = GAP/2; both, mid = [], []; door = [(z+g, y) for z, y in BACK] if REAR_DOORS else []; first = DOOR[1]+g
    # The rear wing: its arch, the lamp's place, up to the glass.
    on = LOW.round; H = LOW.ring.H; e = lambda z, y: (side_h(z, y), y); hole, bits = rear_lamp(); T = H-.640
    lead = [e(1.054, float(belt(1.05))+.002), *[e(*p) for p in door[:0:-1]]] if REAR_DOORS else [*[e(z, float(belt(z))+.002) for z in (1.05, .95, .85, .70, .55)], *[e(first, y) for y in (float(belt(first))+.002, .305)]]
    o = [*[e(*p) for p in arc((AXLE, ARCH_Y), ARCH, 183.5, 34, 16)], e(1.60, .536), *[(h, .536) for h in np.linspace(side_h(1.6, .536), T-g, 7)[1:]], (T-g, .70), (T-g, .90), (T-g, float(_shelf(T))),
         *[(h, float(_shelf(h))) for h in np.linspace(T-.05, side_h(1.52, .9), 8)], *[e(z, float(belt(z))+.002) for z in (1.5, 1.4, 1.25, 1.12)], *lead]
    both += sheet(on, notched(o, EDGE), PAINT, SIDE_ROWS, [side_h(z, .6) for z in ((.95, 1.1, 1.24, 1.38) if REAR_DOORS else (.55, .75, .95, 1.1, 1.24, 1.38))]+[H-k for k in (1.02, .94, .86, .78, .70)], [hole], [[e(*p) for p in f] for f in flare(AXLE, 176, 38)]+[[e(*p) for p in f] for f in (crease(1.04, 1.5, 6) if REAR_DOORS else crease(.41, 1.5, 9))], clear=.026, open_=True)+[bits]
    # The rear door, and the frame over it.
    if REAR_DOORS: both += sheet(LOW.side, door_skin(DOOR[1], 1.05, BACK), PAINT, SIDE_ROWS, SIDE_COLS, folds=crease(.39, 1.02, 5)); both += gloss(frame_(*door_frame(DOOR[1], 1.05, BACK)))
    # The rear quarter's black and its small window, back to where the tailgate's glass begins.
    G = HIGH.ring.H-.660; back = [(float(HIGH.ring.at(G-g, y)[2]), y) for y in np.linspace(_brim(G-g), CANT-g, 7)]
    o = [*([(1.052, float(belt(1.05))+.004)] if REAR_DOORS else [(z, float(belt(z))+.004) for z in (first, .55, .70, .85, 1.0, 1.05)]), *[(z, float(belt(z))+.004) for z in (1.15, 1.25)], *[(float(HIGH.ring.at(h, .93)[2]), _brim(h)) for h in np.linspace(HIGH.ring.H-.97, G-.04, 7)], *back, *([(.982, CANT-g), (1.024, 1.15)] if REAR_DOORS else [(first, CANT-g)])]
    both += gloss(sheet(HIGH.side, o, TRIM, GLASS_ROWS, GLASS_COLS, [QUARTER], lip=.010, clear=.03))
    # The sill, darker, to where the arches cut it.
    r = lambda z, y, s: z+s*math.sqrt(ARCH**2-(y-ARCH_Y)**2); o = [(r(-AXLE, .222, 1), .222), (r(AXLE, .222, -1), .222), (r(AXLE, .3, -1), .3), (r(-AXLE, .3, 1), .3)]
    both += sheet(LOW.side, o, TRIM, (.26,), (-.6, -.3, 0., .3, .6), off=.004, lip=.03)
    # What is seen in the joints.
    if REAR_DOORS: both += [ribbon(LOW.side, [(z-g, y) for z, y in door], .034, TRIM, -.0125), gloss(ribbon(HIGH.side, [(1.050, .92), (1.022, 1.15), (.980, 1.45)], .03, TRIM, -.0095))]
    both += [ribbon(LOW.round, [e(1.545, .538), *[(h, .538) for h in np.linspace(side_h(1.6, .54), H, 7)]], .034, TRIM, -.0125), ribbon(LOW.round, [(T, y) for y in np.linspace(.53, .945, 7)], .034, TRIM, -.0125)]
    both.append(gloss(ribbon(HIGH.round, [(G, y) for y in np.linspace(.91, 1.46, 7)], .034, TRIM, -.0095)))
    both += [seal((first, .60, .80, 1.0, 1.045)), seal((1.055, 1.15, 1.25, 1.35, 1.45, 1.52), .1)]
    # The tailgate and the bumper under it.
    o = [(T+g, .540), *[(h, .540) for h in np.linspace(T+.1, 2*H-T-.1, 7)], (2*H-T-g, .540), (2*H-T-g, float(_shelf(T))), *[(h, float(_shelf(h))) for h in np.linspace(2*H-T-.05, T+.05, 13)], (T+g, float(_shelf(T)))]; o = eased([(o[0][0], .540, .02), *o[1:8], (o[8][0], .540, .02), *o[9:]], 3)
    pull = oblong(H-.19, H+.19, .742, .790, .022, 3); mid += sheet(on, o, PAINT, (.60, .70, .86, .90, .925), [H-.5, H-.38, H-.13, H+.13, H+.38, H+.5], [pull], clear=.03, open_=True)
    mid += [rims(on, [(pull, 0.), (grown(pull, -.004), -.004), (grown(pull, -.006), -.030)], TRIM), lid(on, grown(pull, -.006), -.030, TRIM)]
    half = [*[e(*p) for p in arc((AXLE, ARCH_Y), ARCH, 32, -13, 7)], e(1.60, .236)]; o = [*half, *[(h, .236) for h in np.linspace(half[-1][0]+.1, 2*H-half[-1][0]-.1, 12)], *[(2*H-h, y) for h, y in half[::-1]], *[(h, .532) for h in np.linspace(2*H-side_h(1.6, .53), side_h(1.6, .53), 13)]]
    slot = oblong(H-.50, H+.50, .285, .372, .035, 3); mid += sheet(on, o, PAINT, (.28, .42, .48), [H+i*.12 for i in range(-9, 10)], [slot], [[(e(*p)[0] if s > 0 else 2*H-e(*p)[0], p[1]) for p in f] for s in (1, -1) for f in flare(AXLE, 28, -8, lambda z, y: (z, y))[:2]], clear=.03, open_=True)
    mid += [rims(on, [(slot, 0.), (grown(slot, -.004), -.005), (grown(slot, -.010), -.030)], TRIM), lid(on, grown(slot, -.010), -.030, TRIM)]
    p = on([(h, .236) for h in np.linspace(half[-1][0], 2*H-half[-1][0], 19)]); n = on.solid.out(p)*np.array([1, 0, 1]); n /= np.linalg.norm(n, axis=1, keepdims=True)
    mid.append(web([r.tolist() for r in (p-n*.004, p+n*.008-[0, .012, 0], p+n*.006-[0, .046, 0], p-n*.16-[0, .056, 0])], TRIM))
    # The tailgate's glass in its black, a lamp along its head.
    on = HIGH.round; K = HIGH.ring.H; half = [*[(h, _brim(h)) for h in (K, K-.18, K-.36, K-.46, K-.52, K-.57, K-.62, G+g)], *[(G+g, y) for y in np.linspace(.975, 1.44, 7)]]; top_ = [(h, float(_header(h))-g) for h in np.linspace(G+g, K, 7)]
    o = half[:0:-1]; o = o[::-1]+top_; o = [half[0]]+o; o = o+[(2*K-h, y) for h, y in o[-2:0:-1]]
    mid += gloss(sheet(on, o, TRIM, GLASS_ROWS, [K+i*.12 for i in range(-5, 6)], [BACKLIGHT], lip=.010, clear=.03))
    mid += sheet(on, oblong(K-.17, K+.17, 1.420, 1.434, .005, 2), TAIL, (), (K-.08, K, K+.08), off=.006, lip=.007)
    a = side_h(1.44, .92); mid.append(gloss(ribbon(LOW.round, [(h, float(_shelf(h))+.004) for h in np.linspace(a, 2*LOW.ring.H-a, 23)], .044, TRIM, -.012)))
    # The roof, over its joint.
    hs = np.linspace(-K, K, 47)[:-1]; s = on([(h, float(_header(h))+g) for h in hs]); o = [(p[0], p[2]) for p in s]; folds = [(lambda m: m+m[:1])(grown(o, -d)) for d in (.008, .036, .11)]
    mid += sheet(HIGH.over, o, PAINT, (0., .3, .6, .9, 1.2), (-.36, -.18, 0., .18, .36), folds=folds, clear=.05, lip=.012)
    mid.append(ribbon(on, [(h, float(_header(h))) for h in np.linspace(-K, K, 33)], .034, TRIM, -.011))
    return both, mid

def shell():
    """The runabout's outside but for the driver's door. Its right side, then what is mirrored, then the middle."""
    right, both, mid = prow(); more, rest = stern(); return right, both+more, mid+rest

def _header(h):
    """The height of the roof's joint, h round it: level over the doors, higher over the screens."""
    k = np.abs((np.asarray(h, float)+HIGH.ring.H) % (2*HIGH.ring.H)-HIGH.ring.H); return 1.452+.044*ease(1.0, .35, k)+.016*ease(HIGH.ring.H-.8, HIGH.ring.H-.3, k)
# Where the tail's glass comes out of the body, by the way round from the middle of the tail (LOW.f is 0 on HIGH there), but
# no higher than its shoulder.
RIM = Curve((0., .957), (.25, .957), (.494, .957), (.561, .951), (.628, .942), (.694, .9325), (.761, .9275), (.828, .9225), (.891, .9225), (.958, .9245), (1.021, .925))
def _shelf(h):
    """Where the tail's shoulder ends, h round the body."""
    return RIM(LOW.ring.H-np.minimum(h, 2*LOW.ring.H-np.asarray(h, float)))
def _brim(h):
    """Where the black round the glass begins, h round the glass, which is the shorter way round."""
    return min(float(RIM(1.102*(HIGH.ring.H-h)))+.003, .950)

# The clear parts of the glass that stays with the body.
QUARTER = eased([(1.105, 1.0, .03), (1.400, 1.005, .05), (1.345, 1.395, .05), (1.050, 1.395, .04), (1.082, 1.15, .1)], 3)
QUARTER_LINING = [(1.035, .95), (1.50, .955), (1.43, 1.42), (.965, 1.42)]
_k = lambda y, in_: float(HIGH.ring.h(pillar(y), y))-in_
_half = [(0., .955), (.45, .955), (float(HIGH.ring.h(-1.005, .955)), .955, .05), (_k(1.1, .092), 1.1), (_k(1.25, .092), 1.25), (_k(1.40, .092), 1.415, .06), (.42, 1.445), (0., 1.448)]
SCREEN = eased(_half+[(-q[0], *q[1:]) for q in _half[-2:0:-1]], 4)
BACKLIGHT = eased([(HIGH.ring.H+a, y, .06) for a, y in ((-.44, 1.045), (.44, 1.045), (.42, 1.385), (-.42, 1.385))], 4)

def pane(on, hole, mat, rows=(), cols=(), off=-.003, by=.006): return sheet(on, grown(hole, by), mat, rows, cols, off=off, lip=0.)[0]

def windows(mat):
    """The glass, each pane a little behind the black round it: what stays with the body, and the driver's."""
    K = HIGH.ring.H; right = pane(HIGH.side, door_frame(*DOOR)[1], mat, (1.1, 1.25), (-.3, 0.)); rear = pane(HIGH.side, door_frame(DOOR[1], 1.05, BACK)[1], mat, (1.1, 1.25), (.7,)) if REAR_DOORS else []; quarter = pane(HIGH.side, QUARTER, mat, (1.1, 1.25), (1.25,))
    front = pane(HIGH.round, SCREEN, mat, (1.0, 1.1, 1.2, 1.3, 1.38), [i*.13 for i in range(-7, 8)]); back = pane(HIGH.round, BACKLIGHT, mat, (1.12, 1.25), [K+i*.14 for i in range(-3, 4)])
    return [right, rear, quarter, other([rear, quarter]), front, back], other(right)[0]

@prop
def motor_panes():
    """Clear glass, and the lamps' covers over what is in them."""
    clear, _ = windows("motor_pane"); u, v, w, h = FRONT_LAMP; lens = pane(LOW.round, oblong(u-w/2, u+w/2, v-h/2, v+h/2, FRONT_ROUND, 3), "motor_pane", (v-.04, v+.04), (u-.06, u, u+.06), -.002, -.0005)
    u, v, w, h = REAR_LAMP; red = pane(LOW.round, oblong(u-w/2, u+w/2, v-h/2, v+h/2, .060, 3), "motor_pane_red", (v-.06, v, v+.06), (u,), -.002, -.0005)
    return [clear, lens, red, other([lens, red])], {"floor": False, "rays": 1}

@prop
def motor_shade(): return [windows("motor_glass")], {"floor": False, "rays": 1}
@prop
def motor_door_pane(): return [windows("motor_pane")[1].move(*-HINGE)], {"floor": False, "rays": 1}

# ---- wheels

class Dish(Solid):
    """A plate facing +z whose height goes by the distance from its middle."""
    def __init__(self, curve): self.curve = curve; self.flat = Chart(self, lambda x, y: np.stack([x, y, curve(np.hypot(x, y))], -1))
    def f(self, p): return p[:, 2]-self.curve(np.hypot(p[:, 0], p[:, 1]))

def round_(profile, mat, sides, long=1., inside=False):
    """A turned skin about x, from (radius, how far toward -x, v on its tile), with u `long` once round it the way it
    reads from outside. `inside` is one seen from its axis."""
    rows, lie = [], []
    for r, o, v in profile:
        a = [TAU*i/sides for i in range(sides+1)]; rows.append([(-o, r*math.cos(t), r*math.sin(t)) for t in a]); lie.append([(long*i/sides, v) for i in range(sides+1)])
    p = web(rows, mat, uv=lie, smooth=70., flip=inside); p.shift = (0., 0.); return p

def wheel(R, wide, rim, dish, holes, disc, nuts, hub_r, sides=30, repeats=4):
    """A tyre of radius R on a disc wheel, a brake behind it. Its outside is toward -x. `holes` is how many windows
    the wheel has, from which radius to which, and half the angle of each."""
    w, s = wide/2, R-rim
    out = [round_([(rim+.002, w*.86, .022), (rim+.30*s, w, .045), (rim+.70*s, w*.97, .088), (R-.010, w*.82, .112), (R-.0005, w*.58, .132), (R-.0005, -w*.58, .368), (R-.010, -w*.82, .388), (rim+.45*s, -w, .432), (rim+.002, -w*.86, .478)], "motor_tyre", sides, .5*repeats),
        round_([(rim+.004, w*.84, 0), (rim+.007, w*.90, .01), (rim-.002, w*.915, .02), (rim-.012, w*.80, .04)], "motor_rim", sides, 1.2, True), round_([(rim-.012, w*.80, .04), (rim-.020, -w*.8, .16)], "motor_rim", 18, 1.2, True)]
    D = Dish(dish); e = rim-.010; n, r0, r1, t = holes; t = math.radians(t); ring_ = [(e*math.cos(TAU*i/sides), e*math.sin(TAU*i/sides)) for i in range(sides)]; at = lambda p: placed(p, (0, 0, 0), (-1, 0, 0)); hub = float(dish(0))
    cut = [eased([(r*math.cos(a+k*t), r*math.sin(a+k*t), f) for r, k, f in ((r0, -.80, .012), (r1, -1, .018), (r1*1.02, 0, .09), (r1, 1, .018), (r0, .80, .012))], 1) for a in (TAU*i/n+TAU/4 for i in range(n))]
    out += at(sheet(D.flat, ring_, "motor_rim", (-disc*.5, disc*.5), (-disc*.5, disc*.5), cut, lip=.016, clear=.018))
    out.append(at(knob([(hub_r*q, hub+z) for q, z in ((1., .000), (.94, .008), (0, .008))], TRIM, 14))); mark = rims_flat(hub_r*.62, hub_r*.44, hub+.0088, PLATE, 14); mark.shift = (.30, .30); out.append(at(mark))
    for i in range(nuts[0]): a = TAU*(i+.5)/nuts[0]+TAU/4; out.append(at(knob([(.0095, hub+.0006), (0, hub+.0016)], TRIM, 6).move(nuts[1]*math.cos(a), nuts[1]*math.sin(a))))
    # The brake: a disc, and its caliper, and the dark behind them.
    out += [at(knob([(disc*1.62, -.008), (disc*1.62, .004), (disc*.9, .004)], "motor_rim", 18)), at(knob([(rim-.022, -.028), (rim-.022, -.020), (0, -.020)], TRIM, 12)), at(brick((disc*.55, disc*1.15, .050), (-disc*1.42, 0, .004), TRIM, .010))]
    return out, {"floor": False, "reach": .14, "rays": 40}

def rims_flat(r1, r0, z, mat, sides):
    return web([[(r*math.cos(TAU*i/sides), r*math.sin(TAU*i/sides), z) for i in range(sides)] for r in (r1, r0)], mat, True)

@prop
def motor_wheel(): return wheel(TYRE, .185, .197, Curve((0, .056), (.05, .057), (.10, .062), (.15, .070), (.19, .073)), (5, .088, .168, 23.), .078, (5, .056), .036)

# ---- its fittings

def hull(z, y):
    """How far out the body's side is, below or above the glass's foot."""
    q = np.stack([np.asarray(z, float), np.asarray(y, float)], -1); return np.maximum(LOW.side(q)[:, 0], HIGH.side(q)[:, 0])

def into(loop, steps, mat, smooth=50., flip=False):
    """Bands round an opening in the side: each step is how far the line has drawn in, and how deep in from the skin it lies."""
    base = np.array(loop); x = hull(base[:, 0], base[:, 1]); rows = [[(a-deep, y, z) for a, (z, y) in zip(x, grown(loop, -inset) if inset else loop)] for inset, deep in steps]
    return web(rows, mat, True, smooth=smooth, flip=flip)

def opening():
    """The front door's outline whole, its joint taken off, from the front corner of its foot round by the post."""
    low = [q for q in door_skin(*DOOR) if q[1] < .84]; k = next(i for i, q in enumerate(low) if q[0] > 0); back = [q for q in low if q[0] > 0]; fore = [q for q in low if q[0] < 0]; z0, z1 = DOOR[0]+GAP/2, DOOR[1]-GAP/2
    top = CANT-GAP/2; return [*fore, *back, *[(z1, y) for y in (.60, .88, 1.05, 1.25)], (z1, top), (.15, top), (-.02, top), *[(float(pillar(y))+GAP, y) for y in np.linspace(top, 1.045, 6)], (z0, 1.030), (z0, .88), (z0, .60)]

def jamb():
    """What the driver's door shuts against, painted, and its seal. Built on the right."""
    o = grown(opening(), GAP); x = hull(*np.array(o).T); out = [into(o, [(0., .0155), (.002, .050), (.030, .054)], PAINT, 30., True), into(o, [(.030, .054), (.034, .100)], LINER, 30., True),
        sweep([(a-.049, y, z) for a, (z, y) in list(zip(x, grown(o, -.020)))[::2]], hexed(.0070, 4), TRIM, closed=True)]
    # Two hinges at its front, and the striker on the post.
    for y in (.46, .74): out += [brick((.060, .062, .020), (-HINGE.x-.018, y, DOOR[0]+.012), PAINT, .003), bar((-HINGE.x, y-.036, HINGE.z), (-HINGE.x, y+.036, HINGE.z), .009, PAINT)]
    out.append(brick((.030, .055, .010), (float(hull([.37], [.66])[0])-.032, .66, DOOR[1]-.004), PLATE, .003)); out[-1].shift = (.30, .30); return out

def wells():
    """The dark inside of each arch."""
    out = []
    for at, deep in ((-AXLE, .445), (AXLE, .600)):
        a = [math.radians(-13.5+207*i/14) for i in range(15)]; skin = LOW.round([(side_h(at+ARCH*math.cos(t), ARCH_Y+ARCH*math.sin(t)), ARCH_Y+ARCH*math.sin(t)) for t in a])
        rows = [[(p[0]-.011, ARCH_Y+(ARCH+.001)*math.sin(t), at+(ARCH+.001)*math.cos(t)) for p, t in zip(skin, a)], [(deep, ARCH_Y+(ARCH+.004)*math.sin(t), at+(ARCH+.004)*math.cos(t)) for t in a], [(deep, ARCH_Y-.08, at+.30*math.cos(t)) for t in a]]
        p = web(rows, TRIM, smooth=40.); p.bm.normal_update(); eye = Vector((1.2, .25, at)); bmesh.ops.reverse_faces(p.bm, faces=[f for f in p.bm.faces if f.normal.dot(eye-f.calc_center_median()) < 0]); out.append(p)
    return out

MIRROR = Vector((.945, .985, -.640))
def _bowl(z, kx, ky, dx=0.): return [Vector((x*kx+dx, y*ky, z))+MIRROR for x, y in rounded(.190, .120, .046, 3)]

def mirror_housing():
    """The right door's mirror on its foot: a painted cap over a black bowl. Its glass is apart."""
    cap = [_bowl(.022, 1., 1.), _bowl(-.004, 1.02, 1.03), _bowl(-.034, .97, .96), _bowl(-.058, .82, .78, -.006), _bowl(-.070, .52, .46, -.012)]
    body = loft(cap, PAINT, True, smooth=70.); bmesh.ops.delete(body.bm, geom=[f for f in body.bm.faces if len(f.verts) > 4 and f.normal.z > .9], context='FACES')
    foot = LOW.side.spot(-.662, float(belt(-.66))-.004); a = MIRROR+Vector((-.055, -.040, -.018)); steps = ((foot+Vector((-.004, -.012, 0)), 1.25), (foot.lerp(a, .45)+Vector((0, .004, 0)), .85), (a, .95))
    return [body, web([[tuple(p) for p in r] for r in (_bowl(.004, .90, .86), _bowl(.022, .955, .93), _bowl(.0235, 1., 1.))], TRIM, True, flip=True), loft([[c+Vector((x*k, 0, z*k)) for x, z in rounded(.050, .070, .016, 2)] for c, k in steps], TRIM, False, smooth=70.)]

def mirror_glass():
    """Turned a little to the driver."""
    bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in _bowl(.0075, .925, .90)]); bm.normal_update()
    if bm.faces[:][0].normal.z < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return Part(bm, "mirror", X).turn(-5, Y, MIRROR).turn(3, X, MIRROR)

def handle(z0, z1, y):
    """A pull bar over a dark dish, on the right side between two places along it."""
    m = (z0+z1)/2; dish = sheet(LOW.side, oblong(m-.075, m+.075, y-.026, y+.026, .025, 4), TRIM, (y,), (m,), off=.0008, lip=.002); n = LOW.side.out(m, y); a, z = [LOW.side.spot(q, y, .003) for q in (z0, z1)]
    grip = [(.0045*c, .0105*s) for c, s in ((1, -.5), (1, .5), (0, 1), (-1, .5), (-1, -.5), (0, -1))]
    return gloss(dish)+[sweep(bend([a, a+n*.026+Vector((0, 0, .010)), z+n*.026-Vector((0, 0, .010)), z], .014, 2), grip, PAINT)]

def wiper(on, a, z, pivot, high=.012):
    """A blade lying on glass from a to z in its chart, and its arm from a pivot."""
    blade = [on.spot(a[0]+(z[0]-a[0])*t, a[1]+(z[1]-a[1])*t, high) for t in np.linspace(0, 1, 5)]; mid = blade[2]; n = on.out((a[0]+z[0])/2, (a[1]+z[1])/2); p = Vector(pivot)
    return [sweep(blade, [(-.004, -.010), (.004, -.010), (.007, .002), (0, .006), (-.007, .002)], TRIM), sweep([p, p.lerp(mid, .25)+n*.020, p.lerp(mid, .8)+n*.018, mid+n*.004], [(-.0075, -.003), (.0075, -.003), (.006, .004), (-.006, .004)], TRIM), placed(knob([(.016, -.006), (.016, .010), (.011, .017), (0, .018)], TRIM, 10), p, (0, 1, -.35), Z)]

def wipers():
    K, on = HIGH.ring.H, HIGH.round; return wiper(on, (-.64, .972), (-.03, .946), (.05, .915, -1.226))+wiper(on, (.10, .950), (.60, .968), (.62, .905, -1.105))+wiper(on, (K-.02, 1.060), (K-.30, 1.062), on.spot(K+.05, 1.010, .006), .010)

def middle():
    """A fin on the roof for the radio, number plates, the floor from below."""
    H = LOW.ring.H; out = []; c = HIGH.over.spot(0, 1.42); out.append(loft([[Vector((x*w, up, z*l+back))+c for x, z in rounded(.040, .16, .018, 3)] for up, back, w, l in ((-.004, 0, 1., 1.), (.016, .012, .62, .72), (.046, .044, .28, .26))], TRIM, smooth=70.))
    out += plate(LOW.round.spot(0, .466, .001), LOW.round.out(0, .466))+plate(LOW.round.spot(H, .655, .001), LOW.round.out(H, .655))
    return out+[brick((1.50, .10, 1.66), (0, .235, 0), TRIM, 0.), brick((.86, .08, 3.42), (0, .225, -.03), TRIM, 0.), brick((1.16, .08, .90), (0, .245, 1.22), TRIM, 0.)]

@prop
def motor_body():
    right, both, mid = shell(); right += mirror_housing()+handle(DOOR[1]-.175, DOOR[1]-.060, .765); both += wells()+(handle(.700, .815, .768) if REAR_DOORS else [])
    return [right, both, other(both, motor_blink_r="motor_blink_l"), mid, middle()], {"reach": .3, "rays": 40}

# ---- inside

TWEED, HIDE, PIPE, SOFT, HARD, OAK, LINER, CARPET, STEEL, BELT = "motor_tweed", "motor_hide", "motor_pipe", "motor_soft", "motor_panel", "motor_oak", "motor_liner", "motor_carpet", "motor_steel", "motor_belt"

def frames(path):
    """Along a line in the (y, z) plane: each point with the way it runs and the way it faces, up or toward -z."""
    p = [Vector((0, y, z)) for z, y in path]; out = []
    for i, q in enumerate(p): t = (p[min(i+1, len(p)-1)]-p[max(i-1, 0)]).normalized(); out.append((q, t, X.cross(t)))
    return out

def along(path):
    """A line cut evenly and eased through its corners: Catmull and Rom's."""
    p = [Vector(q) for q in path]; p = [p[0]*2-p[1]]+p+[p[-1]*2-p[-2]]; fine = []
    for a, b_, c, d in zip(p, p[1:], p[2:], p[3:]):
        for k in range(12): t = k/12; fine.append(.5*((2*b_)+(c-a)*t+(2*a-5*b_+4*c-d)*t*t+(3*b_-a-3*c+d)*t**3))
    fine.append(p[-2]); run = [0.]
    for a, b_ in zip(fine, fine[1:]): run.append(run[-1]+(b_-a).length)
    def at(s):
        i = min(max(j for j in range(len(run)) if run[j] <= s+1e-9), len(fine)-2); return fine[i].lerp(fine[i+1], (s-run[i])/max(run[i+1]-run[i], 1e-9))
    return at, run[-1]

def pad(path, wide, thick, bolster, pleats, insert=TWEED, sides=HIDE, crown=.012, ends=(.03, .03), seam=.62, up=1.):
    """Upholstery along a line in the (z, y) plane: a pleated middle between bolsters, sewn with piping. `wide` and
    `bolster` are half its width and how far its sides stand up, by how far along it is from 0 to 1; `pleats` is the gap between its cross seams. A line run
    from the front of a cushion's top to the back faces down: `up` -1 turns it over."""
    at, long = along([(z, y) for z, y in path]); marks = []; n = max(1, round(long/pleats)) if pleats else 5
    for i in range(n):
        a, z = long*i/n, long*(i+1)/n; marks += [(a, 0.), (a+.010, .8), ((a+z)/2, 1.), (z-.010, .8)] if pleats else [(a, 1.)]
    marks.append((long, 0. if pleats else 1.)); dip = .0065 if pleats else 0.; pts = [at(s) for s, _ in marks]; fr = frames([(q.x, q.y) for q in pts]); mid, side_, line_ = [], [], []
    for (q, t, o), (s, k) in zip(fr, marks):
        o = o*up; u = s/long; w, h = wide(u), bolster(u); e = min(1., (s+1e-6)/ends[0], (long-s+1e-6)/ends[1]); drop = (1-math.sqrt(max(0., 1-(1-e)**2)))*min(ends[0]+.012, thick*.8); f = lambda x, high: tuple(q+X*x+o*max(high-drop, -thick))
        m = w*seam; k_ = k in (0., 1.); row = [(x*m, crown*(1-x*x)-dip*(1-k)*(1-.3*abs(x))-.004*(abs(x) > .99)) for x in (-1, -.82, -.45, 0, .45, .82, 1)]; mid.append([f(*c) for c in row])
        r = w-m; prof = [(m, -.004), (m+r*.10, h*.25+.004), (m+r*.34, h*.85+.004), (m+r*.62, h+.002), (m+r*.86, h*.62), (w, -.012), (w+.002, -thick*.55), (w-.012, -thick)]
        if k_: side_.append([f(*c) for c in prof]); line_.append(f(m, .0015))
    turn = up < 0; out = [web(mid, insert, smooth=80., flip=turn), web(side_, sides, smooth=80., flip=turn), web([[(-x, y, z) for x, y, z in r] for r in side_], sides, smooth=80., flip=not turn)]
    return out+[sweep(q, hexed(.0032, 4), PIPE) for q in (line_, [(-x, y, z) for x, y, z in line_])]

def facing(part, away):
    """Turn each face of a sheet away from a point, or toward it."""
    for p in listed(part):
        p.bm.normal_update(); c = Vector(away); bmesh.ops.reverse_faces(p.bm, faces=[f for f in p.bm.faces if f.normal.dot(f.calc_center_median()-c) < 0])
    return part

def seat(hip, recline=.32, half=.245, high=.60, thick=.10, floor=.30):
    """A front seat about the hip point (y, z), its middle at x 0, with what holds it to the floor."""
    y, z = hip; top = y-.09; c, s = math.cos(recline), math.sin(recline); out = []
    q = [(z+.135, top-.012), (z+.05, top-.004), (z-.10, top+.012), (z-.26, top+.028), (z-.345, top+.020), (z-.385, top-.030), (z-.390, top-.085)]
    out += pad(q, lambda u: half-.012*u*u, thick, lambda u: .040*(1-.55*ease(.55, .95, u)), .086, ends=(.03, .012))
    foot = Vector((z+.132, y-.085)); up = lambda l, d=0.: (foot.x+s*l+c*d, foot.y+c*l-s*d); q = [up(0., -.004), up(.08, -.012), up(.20, -.014), up(.36, -.004), up(high-.07, .004), up(high-.018, .022), up(high-.002, .055)]
    out += pad(q, lambda u: half-.004-.050*ease(.55, 1., u), thick*.75, lambda u: .050*ease(.0, .12, u)*(1-.96*ease(.55, .90, u)), .086, ends=(.02, .02), up=-1.)
    # A hard shell behind the back, with a pocket for a map.
    def shell_(l, w, d, r=.05): o = Vector((0, *up(l, d)[::-1])); return [o+X*x+Vector((0, -s*k, c*k)) for x, k in rounded(2*w, .06, .022, 2)]
    rows = [shell_(l, w, d) for l, w, d in ((-.055, half-.05, .062), (-.02, half-.012, .070), (.20, half-.006, .074), (high-.10, half-.050, .072), (high-.02, half-.066, .058))]; out.append(loft(rows, HARD, smooth=60.))
    a = [up(l, .110) for l in (.03, .10, .27)]; out.append(web([[(x, q_[1], q_[0]) for x in np.linspace(-half+.045, half-.045, 6)] for q_ in (up(.03, .1055), up(.05, .1125), up(.22, .1140), up(.27, .1185))], HIDE, smooth=70., flip=True))
    # The headrest on its two posts.
    for x in (-.055, .055): out.append(bar((x, *up(high-.03, .045)[::-1]), (x, *up(high+.11, .036)[::-1]), .0055, STEEL, 8))
    rows = [];
    for l, w, k in ((.022, .60, .55), (.030, .88, .82), (.060, 1., 1.), (.150, .97, .95), (.182, .84, .78), (.192, .58, .50)): o = Vector((0, *up(high+l, .030)[::-1])); rows.append([o+X*x*w+Vector((0, -s*d*k, c*d*k)) for x, d in rounded(.262, .100, .036, 3)])
    out.append(loft(rows, HIDE, smooth=70.))
    # Rails, the frame's side shields, and the lever that moves it.
    for x in (-1, 1): out += [brick((.040, .022, .50), (x*.185, floor+.011, z-.10), TRIM, .004), brick((.030, .050, .36), (x*.185, floor+.045, z-.09), TRIM, .004), loft([[Vector((x*(half-.030+d), a_, b_)) for b_, a_ in eased([(z-.30*k, top-.118, .02), (z+.17*k, top-.110, .03), (z+.16*k, top-.045, .03), (z-.24*k, top-.066, .02)], 2)] for d, k in ((0, 1.), (.018, 1.), (.026, .96))], HARD, smooth=40.)]
    out.append(sweep(bend([(-half-.004, top-.090, z-.02), (-half-.016, top-.086, z-.05), (-half-.016, top-.070, z-.16)], .01, 2), [(-.004, -.010), (.004, -.010), (.004, .010), (-.004, .010)], TRIM))
    return out

def clipped(poly, y0, y1):
    """The part of an outline between two heights."""
    for lim, s in ((y0, 1), (y1, -1)):
        out = []
        for i in range(len(poly)):
            a, c = poly[i-1], poly[i]; u, v = s*(a[1]-lim), s*(c[1]-lim)
            if u*v < 0: t = u/(u-v); out.append((a[0]+(c[0]-a[0])*t, lim))
            if v >= 0: out.append(tuple(c[:2]))
        poly = out
    return poly

def door_inside(z0, z1, back=None, speaker=True):
    """A right door's trim: a hard foot with a pocket, cloth, a padded top, an armrest, and the back of its window's frame."""
    o = door_skin(z0, z1, back); frame, hole = door_frame(z0, z1, back); out = []; top = lambda z: float(belt(z)); mid = (z0+z1)/2 if back is None else (z0+.86)/2; long = (z1-z0)*.72 if back is None else .40
    body = grown(o, -.034)
    for a, c, off, mat in ((0, .575, -.074, HARD), (.578, .742, -.070, TWEED), (.745, 2, -.066, SOFT)):
        q = clipped(body, a, c); w = min(q, key=lambda p: p[1])[1], max(q, key=lambda p: p[1])[1]; cut_ = []
        if a == 0 and speaker: cut_ = [oblong(z0+.115, z0+.275, .372, .532, .079, 5)]
        out += inward(sheet(LOW.side, q, mat, (.36, .46, .66, .80, .85), np.arange(z0+.1, 1.05, .16), cut_, off=off, lip=.012))
        if cut_: out += inward(sheet(LOW.side, grown(cut_[0], -.001), "motor_grille", (.45,), (z0+.195,), off=off+.006, lip=0.)); out.append(inward([rims(LOW.side, [(grown(cut_[0], .007), off-.0005), (grown(cut_[0], .005), off-.004), (cut_[0], off-.004), (grown(cut_[0], -.002), off+.006)], STEEL)])[0])
    # Its painted edge, seen when it stands open, turned in to where the trim begins.
    edge = lambda ins, d: LOW.side(grown(o, -ins))-np.array([d, 0, 0]); rows = [edge(0., .015), edge(.003, .036), edge(.020, .042), edge(.034, .044), edge(.034, .072)]
    out.append(web([r.tolist() for r in rows], PAINT, True, smooth=30., flip=_turned(LOW.side, o)))
    # The ledge under the glass, and the back of the frame round it.
    zs = np.linspace(z0+.036, (z1 if back is None else 1.03)-.036, 8); x = LOW.side(np.stack([zs, belt(zs)-.036], -1))[:, 0]; g = HIGH.side(np.stack([zs, belt(zs)+.012], -1))[:, 0]
    out.append(facing(web([[tuple(LOW.side.spot(z, top(z)-.033, -.066)) for z in zs], [(a-.064, top(z)-.010, z) for a, z in zip(x, zs)], [(a-.052, top(z)+.006, z) for a, z in zip(x, zs)], [(a-.028, top(z)+.019, z) for a, z in zip(g, zs)], [(a-.003, top(z)+.0235, z) for a, z in zip(g, zs)]], SOFT, smooth=70.), (.95, .80, mid)))
    ring_ = grown(frame, -.012); out += inward(sheet(HIGH.side, ring_, HARD, GLASS_ROWS, GLASS_COLS, [grown(hole, .008)], off=-.034, lip=.022, clear=.03)); out.append(rims(HIGH.side, [(grown(hole, .008), -.034), (grown(hole, .003), -.030), (hole, -.006)], TRIM)); inward([out[-1]])
    # An armrest with a pull in it, and what works the windows.
    y = .640; a, c = mid-long/2, mid+long/2; bend_ = lambda z: float(LOW.side([(z, y)])[0, 0])-.068; rows = []
    for z, k in ((a, .30), (a+.02, .82), (a+.09, 1.), (mid, 1.), (c-.06, .92), (c-.015, .66), (c, .30)): rows.append([Vector((bend_(z)-u*k, y+v*(.6+.4*k), z)) for u, v in ((-.006, -.052), (.020, -.050), (.046, -.022), (.058, .006), (.056, .022), (.046, .030), (-.006, .031))])
    out.append(loft(rows, SOFT, smooth=60.)); out.append(sweep([Vector((bend_(z)-.0580, y+.004, z)) for z in np.linspace(a+.08, c-.07, 6)], hexed(.0016, 4), PIPE))
    out.append(brick((.036, .007, .13 if back is None else .06), (bend_(a+.16)-.026, y+.0325, a+.16), TRIM, .003))
    for k in range(2 if back is None else 1): out.append(brick((.014, .009, .030), (bend_(a+.16)-.026, y+.039, a+.135+.050*k), TRIM, .003))
    # The latch's lever in its cup.
    z = a+.045 if back is None else a+.03; p = LOW.side.spot(z, .795, -.0665); n = -LOW.side.out(z, .795); out += [placed(gloss(knob([(.034, 0), (.034, .003), (.029, .003), (.024, -.006)], TRIM, 14)), p, n), placed(brick((.062, .020, .010), (-.006, 0, .010), STEEL, .004), p, n)]
    # A pocket along the foot.
    if back is None:
        zs = np.linspace(z0+.33, z1-.09, 7); f = lambda y_, off: [tuple(LOW.side.spot(z_, y_, off)) for z_ in zs]; rows = [f(.345, -.074), f(.352, -.112), f(.470, -.122), f(.478, -.118), f(.472, -.113), f(.40, -.095)]
        out.append(facing(web(rows[:4], HARD, smooth=40.), (.9, .42, mid))); out.append(facing(web(rows[3:], TRIM, smooth=60.), (-.9, .30, mid)))
        for e in (0, -1): out.append(Part(_poly([r[e] for r in rows[:4]]), HARD)); facing(out[-1], (.8, .42, mid))
    return out

def _poly(points):
    bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in points]); return bm

@prop
def motor_door():
    """The driver's door about its hinge line."""
    g = GAP/2; right = sheet(LOW.side, door_skin(*DOOR), PAINT, SIDE_ROWS, SIDE_COLS, folds=crease(-.74, .37, 7))+gloss(frame_(*door_frame(*DOOR)))+mirror_housing()+[door_seal(), mirror_glass()]+handle(DOOR[1]-.175, DOOR[1]-.060, .765)+door_inside(*DOOR)
    out = other(right)
    for p in out:
        # The solid stays where it was: a panel's normals are asked for before it moves.
        if p.skin: p.skin = Shifted(p.skin, HINGE)
        if p.mat == PAINT: p.fade = lambda co: dusty(co+HINGE)
        p.move(*-HINGE)
    return out, {"floor": False, "reach": .25, "rays": 40}

class Shifted(Solid):
    def __init__(self, solid, by): self.solid, self.by = solid, np.array(by)
    def f(self, p): return self.solid.f(p+self.by)

def tilted(up, turn=0.):
    """The way a flat thing faces, toward +z, tipped up and turned to the driver at -x, in degrees."""
    u, t = math.radians(up), math.radians(turn); return Vector((-math.sin(t)*math.cos(u), math.sin(u), math.cos(t)*math.cos(u)))

# The live sheets hang 1 mm before these: middle, the way they face, width and height.
DIALS = (Vector((-.37, 1.02, -.52)), tilted(12), .26, .10)
MIDDLE = (Vector((0, .93, -.50)), tilted(15, 10), .24, .15)

def screen(at, way, w, h, deep=.020):
    """The case of a screen: a thin black slab with a raised rim, its face where the live sheet is hung."""
    ring_ = lambda gw, z, r: [Vector((x, y, z)) for x, y in rounded(w+gw, h+gw, r, 3)]
    case = loft([ring_(.004, -deep, .012), ring_(.020, -deep*.8, .014), ring_(.024, -.004, .015), ring_(.024, .0005, .015), ring_(.020, .0022, .013), ring_(.006, .0022, .008), ring_(.003, 0., .006)], TRIM, True, smooth=40.); gloss(case)
    return [placed(case, at, way)]

def dash():
    """A soft top, a slot of air right across, an oak rail, a padded front; the column with its stalks and the pedals."""
    out = []; xs = np.array([-.735, -.70, -.62, -.50, -.37, -.24, -.12, 0, .12, .24, .37, .50, .62, .70, .735])
    # As far forward as the glass lets it go.
    hs = np.linspace(-1.35, 1.35, 60); g = HIGH.ring.at(hs, .945); fore = np.interp(xs, g[:, 0], g[:, 2])+.035
    rows = lambda prof: [[(x, y, f+(z-f)*t) for t, z, y in prof] for x, f in zip(xs, fore)]      # Each (share of the way from the glass, z, y).
    top = [(0., 0, .930), (.12, -.60, .944), (.40, -.60, .9585), (.75, -.60, .966), (1, -.600, .966), (1, -.572, .9615), (1, -.557, .951), (1, -.5515, .938), (1, -.554, .926), (1, -.566, .9215), (1, -.590, .9215)]
    slot = [(1, -.590, .9215), (1, -.600, .918), (1, -.600, .872), (1, -.590, .868)]
    rail_ = [(1, -.590, .868), (1, -.560, .868), (1, -.5545, .865), (1, -.552, .858), (1, -.549, .826), (1, -.551, .819), (1, -.557, .816), (1, -.575, .816)]
    front = [(1, -.575, .816), (1, -.557, .8135), (1, -.548, .806), (1, -.545, .780), (1, -.551, .745), (1, -.568, .712), (1, -.600, .688), (1, -.700, .672), (1, -.800, .672)]
    for prof, mat, sm in ((top, SOFT, 70.), (slot, TRIM, 30.), (rail_, OAK, 50.), (front, HARD, 70.)): out.append(facing(web(rows(prof), mat, smooth=sm), (0, .80, -.75)) if mat != TRIM else facing_in(web(rows(prof), mat, smooth=sm), (0, .895, .5)))
    # Ends, the seams, the slot's slats and the louvres of its four outlets.
    for s in (-1, 1): out.append(facing(Part(_poly([(s*.735, y, z) for z, y in [(-.86, .95), (-.60, .966), (-.557, .951), (-.5515, .938), (-.566, .9215), (-.60, .9), (-.552, .858), (-.551, .819), (-.548, .806), (-.545, .78), (-.568, .712), (-.70, .672), (-.86, .672)]]), HARD), (0, .8, -.7)))
    for y, z in ((.9663, -.612),): out.append(sweep([(x, y, z) for x in xs[1:-1]], hexed(.0017, 4), PIPE))
    for y in (.884, .895, .906): out.append(brick((1.46, .0028, .016), (0, y, -.584), TRIM, 0.))
    for x in (-.655, -.13, .13, .655):
        out += [brick((.0045, .046, .030), (x+k*.062, .895, -.580), TRIM, .001) for k in (-1, 1)]+[brick((.0022, .040, .012), (x+k*.0155, .895, -.592), TRIM, 0.) for k in range(-3, 4)]+[brick((.016, .008, .010), (x, .895, -.573), STEEL, .002)]
    out += screen(*DIALS)+screen(*MIDDLE)
    # What the screens stand on.
    out += [loft([[Vector((-.37+x*k, y, z+d)) for x, d in rounded(.10, .030, .010, 2)] for y, k, z in ((.958, 1.2, -.548), (.985, .9, -.544), (1.00, .8, -.540))], TRIM, False), brick((.10, .08, .050), (.004, .905, -.545), TRIM, .008)]
    # A glove box's joint and its latch, hazard and lock keys under the middle screen.
    out += [sweep(bend([(.17, .806, -.5465), (.17, .722, -.5605), (.60, .722, -.5605), (.60, .806, -.5465)], .02, 3), hexed(.0014, 4), TRIM), brick((.070, .012, .010), (.385, .796, -.545), STEEL, .003)]
    for k in range(5): out.append(placed(brick((.030, .018, .008), (0, 0, .002), TRIM, .003), (-.076+.038*k, .775, -.5452), (0, -.05, 1)))
    out.append(placed(Part(_poly([(0, .0052, .0065), (-.0052, -.0038, .0065), (.0052, -.0038, .0065)]), "motor_red", X), (0, .775, -.5452), (0, -.05, 1)))
    # The column, its stalks: signals and lamps on the left, the drive's selector on the right.
    hub = Vector((-.37, .947, -.195)); n = tilted(24); up = Vector((0, n.z, -n.y)); box_ = lambda d, w, h, dy=0.: [hub-n*d+X*x+up*(y+dy) for x, y in rounded(w, h, min(w, h)*.32, 3)]
    out.append(loft([box_(.046, .074, .066), box_(.056, .092, .078), box_(.150, .100, .088, -.004), box_(.400, .118, .100, -.010)], SOFT, smooth=60.))
    for s, long, d in ((-1, .135, .085), (1, .125, .085)):
        a = hub-n*d+X*s*.044; z = a+X*s*long+up*.022+n*.012; way = (z-a).normalized(); out += [sweep([a, a.lerp(z, .55), z], [(.0055*math.cos(q), .0070*math.sin(q)) for q in np.linspace(0, TAU, 9)[:-1]], TRIM, scale=lambda t: 1.-.25*t), sweep([z-way*.004, z+way*.004, z+way*.030, z+way*.034], [(.0070*math.cos(q), .0095*math.sin(q)) for q in np.linspace(0, TAU, 11)[:-1]], TRIM, scale=lambda t: (.55, 1., 1., .6)[round(t*3)]), ring_mark(z+way*.017+n*.0072, n, .0035)]
    # Pedals: rubber on steel, hung from under the dash, and a rest for the other foot.
    for x, y, w, h in ((-.27, .42, .052, .105), (-.40, .42, .078, .058)):
        way = Vector((0, .38, 1)).normalized(); at = Vector((x, y, -.66)); out += [placed([brick((w, h, .008), (0, 0, -.007), STEEL, .003)]+[worn(brick((w-.010, .0070, .006), (0, k*.0125, -.0010), "motor_mat", .0015), .5) for k in range(-round(h/.030), round(h/.030)+1)], at, way), sweep(bend([at-way*.010, at+Vector((0, .05, -.055)), at+Vector((0, .27, -.10))], .05, 3), [(-.004, -.011), (.004, -.011), (.004, .011), (-.004, .011)], STEEL)]
    out.append(placed(brick((.085, .19, .016), (0, 0, 0), "motor_mat", .005), (-.575, .395, -.742), (0, .62, 1)))
    return out

def ring_mark(at, way, r, mat=PLATE): p = placed(rims_flat(r, r*.62, .0004, mat, 12), at, way); p.shift = (.30, .30); return p

def floor_():
    """Carpet from the toe board to the tail, rubber mats, sill plates scuffed by shoes."""
    out = []; w = .765; prof = [(-.865, .70), (-.850, .56), (-.800, .435), (-.700, .335), (-.640, .306), (-.560, .302), (-.2, .302), (.25, .302), (.60, .302), (.625, .308), (.632, .33), (.632, .425)]; xs = [-w, -.45, -.44, -.15, .15, .44, .45, w]
    rows = [[(x, y, max(z, -.83) if abs(x) > .445 else z) for x in xs] for z, y in prof]; out.append(facing_in(web(rows, CARPET, smooth=70.), (0, .95, -.1)))
    for x, z0, z1, wide in ((-.40, -.60, .0, .46), (.40, -.60, .0, .46), (-.34, .34, .60, .50), (.34, .34, .60, .50)):
        o = oblong(x-wide/2, x+wide/2, z0, z1, .04, 3); m = slab([(a, c) for a, c in o], .010, "motor_mat", .003, 1, "xz").move(y=.309); out.append(m); worn(m, lambda c, q=(x, z0): 1.-.8*np.exp(-((c[:, 0]-q[0])**2+(c[:, 2]-q[1]-.16)**2)/.016))
        out += [brick((wide-.10, .004, .006), (x, .3155, z0+.07+k*.030), "motor_mat", 0.) for k in range(int((z1-z0-.10)/.030))]
    for s in (-1, 1):
        for a, c in ((DOOR[0]+.005, DOOR[1]-.005), (.40, .80)):
            out.append(facing_in(web([[(s*x, y, z) for z in np.linspace(a, c, 6)] for x, y in ((.700, .300), (.712, .338), (.722, .343), (.768, .343), (.776, .338), (.780, .318))], HARD, smooth=30.), (s*.6, 1., (a+c)/2)))
            p = brick((.036, .003, c-a-.10), (s*.746, .3445, (a+c)/2), STEEL, .001); out.append(refine(p, .12)); worn(p, lambda q, m=(a+c)/2: 1.-.9*np.exp(-((q[:, 2]-m)/.22)**2)); out += [brick((.004, .0022, c-a-.14), (s*.746+k*.009, .3465, (a+c)/2), "motor_mat", 0.) for k in (-1, 0, 1)]
    for s in (-1, 1): out.append(facing_in(web([[(s*x, y, z) for y in (.30, .55, .80, .955)] for z, x in ((-.90, .60), (-.84, .690), (-.735, .728), (-.715, .775))], HARD, smooth=70.), (0, .6, -.5)))
    # The box between the seats: two cups, a tray, a socket.
    out.append(loft([[Vector((x, y, z-.09)) for x, z in rounded(2*w_, l, .03, 3)] for y, w_, l in ((.302, .080, .58), (.440, .084, .60), (.470, .086, .602), (.478, .082, .594))], HARD, False, smooth=50.))
    ring2 = lambda x, z, r, n=18: [(x+r*math.cos(TAU*i/n), z+r*math.sin(TAU*i/n)) for i in range(n)]; cups = [ring2(0, -.285, .038), ring2(0, -.190, .038)]; tray = oblong(-.060, .060, -.115, .165, .02, 3)
    class Lid(Solid):
        def f(self, p): return p[:, 1]-.478
    flat_ = Chart(Lid(), lambda x, z: np.stack([x, np.full_like(x, .478), z], -1)); out += sheet(flat_, [(x, z-.09) for x, z in rounded(.164, .594, .028, 3)], HARD, (), (), [*cups, tray], lip=.012)
    for q in cups: x, z = np.mean(q, 0); out += [web([[(a, y, c) for a, c in ring2(x, z, r)] for y, r in ((.479, .0395), (.4805, .0385), (.479, .0372), (.405, .034), (.402, .030), (.402, .0))], TRIM, True, smooth=50., flip=True)]
    out.append(brick((.118, .006, .276), (0, .452, .025), "motor_mat", .002)); out.append(facing_in(web([[(x, y, z) for x, z in tray] for y in (.478, .452)], TRIM, True, smooth=40.), (0, .465, .025)))
    return out

def facing_in(part, to):
    """Turn each face of a sheet toward a point."""
    p = facing(part, to); bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces[:]); return p

def rear_seat():
    """A bench for two under the back window."""
    y, z = .60, .98; out = []; c, s = math.cos(.36), math.sin(.36)
    for x in (-.292, .292):
        q = [(z+.14, y-.105), (z+.04, y-.092), (z-.12, y-.078), (z-.28, y-.068), (z-.345, y-.080), (z-.362, y-.125), (z-.362, y-.175)]; half = pad(q, lambda u: .283, .10, lambda u: .022*(1-.6*ease(.5, .95, u)), .086, ends=(.03, .012), seam=.70)
        f = (z+.140, y-.10); up = lambda l, d: (f[0]+s*l+c*d, f[1]+c*l-s*d); q = [up(0., 0.), up(.10, -.010), up(.25, -.010), up(.42, 0.), up(.535, .020), up(.555, .055), up(.550, .085)]; half += pad(q, lambda u: .283, .075, lambda u: .026*ease(0, .12, u)*(1-.95*ease(.6, .90, u)), .086, ends=(.02, .02), seam=.70, up=-1.)
        for px in (-.05, .05): half.append(bar((px, *up(.53, .045)[::-1]), (px, *up(.62, .040)[::-1]), .0055, STEEL, 6))
        rows = []
        for l, w, k in ((.585, .62, .6), (.597, .92, .9), (.640, 1., 1.), (.690, .97, .95), (.712, .60, .55)): o = Vector((0, *up(l, .040)[::-1])); rows.append([o+X*a*w+Vector((0, -s*d*k, c*d*k)) for a, d in rounded(.235, .090, .034, 3)])
        half.append(loft(rows, HIDE, smooth=70.)); out += [p.move(x=x) for p in half]
        out += [brick((.026, .042, .020), (x+.06*math.copysign(1, -x), y-.055, z+.105), TRIM, .004), brick((.018, .006, .012), (x+.06*math.copysign(1, -x), y-.033, z+.103), "motor_red", .001)]
    out.append(brick((1.20, .10, .56), (0, .375, .92), CARPET, .010)); return out

def tail_trim():
    """The shelf under the back window, the boxes over the wheels and what the tailgate shuts on."""
    out = []; k = [(1.34, .918), (1.45, .925), (1.60, .925), (1.655, .920), (1.665, .90)]; out.append(facing(web([[(x*w_, y_, z_) for x in (-1, -.6, 0, .6, 1) for w_ in (min(.67, float(HIGH.ring.at(HIGH.ring.h(z_, .95), .95)[0])-.045),)] for z_, y_ in k], LINER, smooth=50.), (0, .5, 1.5))); out.append(brick((1.36, .016, .012), (0, .913, 1.335), HARD, .003))
    for a in (-.45, .45): out += [brick((.18, .004, .11), (a, .9265, 1.52), "motor_grille", .001)]
    for q in (-1, 1):
        prof = [(.72, .30), (.70, .52), (.69, .74), (.68, .86), (.67, .915)]; rows = [[(q*min(x-(.095 if z_ > .80 else .0)*(1-ease(.70, .80, y_)), float(LOW.ring.at(LOW.ring.h(z_), .6)[0])-.07), y_, z_) for x, y_ in prof] for z_ in (.62, .80, .86, 1.0, 1.2, 1.45, 1.58, 1.66, 1.715)]; out.append(facing_in(web(rows, HARD, smooth=35.), (0, .7, 1.1)))
    out.append(facing_in(web([[(x, y_, z_) for x in (-.56, 0, .56)] for y_, z_ in ((.30, 1.735), (.70, 1.735), (.91, 1.715))], HARD, smooth=40.), (0, .6, 1.)))
    return out

def upper():
    """Roof lining, pillars, visors, the mirror, handles over the doors, the belts and a hook with nothing on it."""
    out = []; K = HIGH.ring.H; g = GAP
    # The lining: what the roof's skin is, 4 cm lower, out to the pillars.
    o = [(p[0], p[2]) for p in HIGH.round([(h, float(_header(h))-.012) for h in np.linspace(-K, K, 49)[:-1]])]; o = grown(o, -.040); lining = sheet(HIGH.over, o, LINER, (0., .4, .8, 1.2), (-.4, -.2, 0., .2, .4), folds=[grown(o, -.05)+[grown(o, -.05)[0]]], off=-.038, lip=0.); out += inward(lining)
    # A padded rail between it and the glass, all round.
    loop = [(h, float(_header(h))-.010) for h in np.linspace(-K, K, 49)[:-1]]; a = HIGH.round(loop); n = HIGH.out(a)
    base = np.array(a); m = np.array(n); flat_ = m*[1, 0, 1]; flat_ /= np.linalg.norm(flat_, axis=1, keepdims=True)
    rows = [base-m*.010-[0, .030, 0], base-m*.026-[0, .036, 0], base-m*.040-[0, .020, 0], base-flat_*.062+[0, .012, 0], base-flat_*.085+[0, .024, 0]]; out.append(facing_in(web([r.tolist() for r in rows], LINER, True, smooth=80.), (0, 1.1, .5)))
    # Pillars: a soft cover on each, wider at its foot.
    for s in (1, -1):
        post = lambda z0, z1, y0, y1, off, mat, w=lambda t: 1.: inward(sheet(HIGH.side, [((z0+z1)/2+(z-(z0+z1)/2)*w(y), y) for z, y in ((z0, y0), (z1, y0), (z1, (y0+y1)/2), (z1, y1), (z0, y1), (z0, (y0+y1)/2))], mat, (1.0, 1.1, 1.2, 1.3), (), off=off, lip=.020))
        got = post(.325, .435, .93, 1.425, -.036, LINER, lambda t: 1.-.15*(t-.9)); y = lambda z: float(belt(z))
        got += inward(sheet(LOW.side, [(.315, .345), (.445, .345), (.445, .88), (.315, .88)], HARD, (.5, .6, .7, .8), (), off=-.052, lip=.020))
        # Beside the windscreen, and behind the last window.
        got.append(facing_in(web([[tuple(p) for p in np.array([HIGH.round([(float(HIGH.ring.h(float(pillar(y_)), y_))-d, y_)])[0]-HIGH.out(HIGH.round([(float(HIGH.ring.h(float(pillar(y_)), y_))-d, y_)]))[0]*o_ for d, o_ in ((-.040, .100), (-.032, .058), (-.015, .044), (.02, .040), (.070, .034), (.098, .012))])] for y_ in np.linspace(.95, 1.43, 7)], LINER, smooth=70.), (0, 1.15, .1)))
        got += inward(sheet(HIGH.side, QUARTER_LINING, LINER, GLASS_ROWS, (1.2, 1.35, 1.5), [grown(QUARTER, .010)], off=-.034, lip=.020)); got.append(inward([rims(HIGH.side, [(grown(QUARTER, .010), -.034), (grown(QUARTER, .004), -.030), (QUARTER, -.006)], TRIM)])[0])
        # The belt from its ring on the post to the floor, with its tongue, and the buckle by the seat.
        r = HIGH.side.spot(.385, 1.165, -.050); f = Vector((.702, .37, .335)); got += [web([[tuple(p+Vector((0, 0, d))) for d in (-.023, .023)] for p in (r+Vector((-.004, 0, 0)), r.lerp(f, .5)+Vector((-.012, 0, 0)), f)], BELT, flip=True), web([[tuple(p+Vector((.0015, 0, d))) for d in (-.023, .023)] for p in (r+Vector((-.004, 0, 0)), r.lerp(f, .5)+Vector((-.012, 0, 0)), f)], BELT)]
        got += [brick((.012, .034, .068), r, TRIM, .005), brick((.006, .055, .034), r.lerp(f, .56)+Vector((-.014, 0, 0)), STEEL, .002), brick((.014, .030, .052), r.lerp(f, .53)+Vector((-.014, 0, 0)), TRIM, .005), brick((.030, .050, .046), f-Vector((0, .02, 0)), TRIM, .006), bar((.150, .40, .20), (.140, .53, .16), .008, TRIM, 6), brick((.030, .060, .022), (.138, .555, .153), TRIM, .006), brick((.020, .006, .012), (.137, .5855, .149), "motor_red", .001)]
        for z in ((-.02,) if s > 0 else ())+((.72,) if REAR_DOORS else ()):
            e = [HIGH.side.spot(z+d, 1.418, -.045) for d in (-.085, .085)]; got.append(sweep(bend([e[0], e[0]+Vector((-.030, -.026, .014)), e[1]+Vector((-.030, -.026, -.014)), e[1]], .022, 3), [(.009*math.cos(q), .0060*math.sin(q)) for q in np.linspace(0, TAU, 9)[:-1]], HARD))
        hook = HIGH.side.spot(.985, 1.385, -.038); got.append(sweep(bend([hook, hook+Vector((-.012, -.004, 0)), hook+Vector((-.014, -.028, 0)), hook+Vector((-.030, -.030, 0)), hook+Vector((-.034, -.014, 0))], .008, 2), hexed(.0042, 6), HARD))
        out += got if s > 0 else other(got)
        # A visor, folded up against the lining.
        c = Vector((s*.33, 1.436, -.165)); v = loft([[c+Vector((x*k, d, z*k-d*.0)) for x, z in rounded(.33, .135, .03, 3)] for d, k in ((-.011, .955), (-.007, .995), (.007, .995), (.011, .955))], LINER, smooth=60.).turn(13, X, c); out += [v, bar((s*.155, 1.426, -.235), (s*.515, 1.426, -.235), .0045, HARD, 6)]
    # The mirror on the glass, lamps in the lining between the visors.
    c = Vector((0, 1.345, -.300)); way = Vector((-.33, -.10, 1)); out += [placed(loft([[Vector((x*k, y*k, d)) for x, y in rounded(.215, .062, .026, 3)] for d, k in ((-.026, .55), (-.018, .90), (-.004, 1.), (.004, 1.), (.006, .97))], TRIM, smooth=60.), c, way), placed(slab(rounded(.203, .051, .022, 3), .002, "mirror", 0., plane="xy"), c+way.normalized()*.0066, way), bar(c+Vector((0, 0, -.02)), HIGH.round.spot(0, 1.392, -.012), .006, TRIM, 6), brick((.040, .034, .030), HIGH.round.spot(0, 1.396, -.020), TRIM, .008)]
    y = float(HIGH.over([(0, -.09)])[0, 1])-.046; out += [brick((.17, .018, .085), (0, y, -.09), HARD, .007)]+[brick((.050, .003, .040), (x, y-.0095, -.09), "motor_lamp", .001) for x in (-.045, .045)]+[brick((.014, .004, .022), (0, y-.0095, -.09), TRIM, .001)]
    return out

def left_behind():
    """On the back seat: a blanket folded in four, an umbrella."""
    out = []; r = random.Random(4)
    for k in range(4):
        w, l, y = .34-.006*k, .26-.008*k, .535+.021*k; ring_ = [Vector((x+.30+.004*math.sin(9*k+z*20), y, z+.93)) for x, z in rounded(w, l, .035, 3)]
        out.append(loft([[p+Vector((0, d, 0))+(p-Vector((.30, y, .93)))*q for p in ring_] for d, q in ((-.0095, -.05), (-.005, 0.), (.005, 0.), (.0098, -.05))], "motor_blanket", smooth=80.))
    a, z = Vector((-.52, .552, .80)), Vector((-.12, .560, 1.02)); way = (z-a).normalized(); rows = []
    for t, q in ((.0, .010), (.05, .020), (.30, .0245), (.62, .021), (.80, .012)): c = a.lerp(z, t); side = way.cross(Y).normalized(); rows.append([c+(side*math.cos(g)+Y*math.sin(g))*q*(1+.16*math.cos(5*g+t*3)) for g in np.linspace(0, TAU, 16)[:-1]])
    out += [loft(rows, "motor_umbrella", smooth=70.), bar(a-way*.05, a, .004, STEEL, 6), bar(a.lerp(z, .8), z+way*.03, .006, STEEL, 6), sweep(bend([z+way*.02, z+way*.12, z+way*.12+way.cross(Y)*.07, z+way*.06+way.cross(Y)*.075], .034, 5), hexed(.010, 8), OAK), ring_strap(a.lerp(z, .42), way, .0262)]
    return out

def ring_strap(at, way, r):
    p = lathe([(r, -.008), (r+.0012, -.006), (r+.0012, .006), (r, .008)], HIDE, 14); bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Y.rotation_difference(way).to_matrix()); return p.move(*at)

@prop
def motor_cabin():
    """The runabout's inside, and what only shows from close by: the wipers, the right mirror's glass, what the driver's door shuts on."""
    driver = [p.move(x=-.37) for p in seat((.60, .16))]; beside = [p.mirror() for p in driver]
    doors = [door_inside(*DOOR), door_inside(DOOR[1], 1.05, BACK, False)]; doors.append(other(doors[1]))
    right, both, mid = shell()
    return [driver, beside, kept_in(rear_seat()+tail_trim(), LOW, HIGH, by=.010), dash(), floor_(), upper(), doors, mirror_glass(), wipers(), other(jamb()), left_behind()], {"floor": False, "reach": .5, "rays": 40, "shade": .5, "around": [right, both, other(both), other(right), mid, brick((1.6, .02, 3.4), (0, .29, 0), TRIM, 0.)]}

@prop
def motor_helm():
    """The steering wheel, its hub at the origin and the driver toward +z."""
    out = []; n = 40; R, r = .175-.014, .014; rows = []; uv = []
    for i in range(n+1):
        a = TAU*i/n+TAU/4; grip = 1.+.07*sum(math.exp(-(((a-c+math.pi) % TAU-math.pi)/.16)**2) for c in (math.radians(28), math.radians(152))); rows.append([((R+r*grip*math.cos(q))*math.cos(a), (R+r*grip*math.cos(q))*math.sin(a), r*1.06*math.sin(q)) for q in np.linspace(0, TAU, 11)]); uv.append([(a*R, k*r*TAU/10) for k in range(11)])
    out.append(facing_out(web(rows, HIDE, uv=uv, smooth=80.), R)); out.append(sweep([((R-r*1.0)*math.cos(a), (R-r*1.0)*math.sin(a), 0) for a in np.linspace(0, TAU, 41)[:-1]], hexed(.0012, 4), PIPE, closed=True))
    # The hub's pad, three spokes, the keys under each thumb.
    hub = [(-.030, .60), (-.006, .92), (.004, .98), (.012, .94), (.017, .70)]; shape_ = eased([(-.074, .036, .02), (-.050, -.052, .03), (.050, -.052, .03), (.074, .036, .02), (.050, .054, .02), (-.050, .054, .02)], 3); out.append(loft([[Vector((x*k, y*k, z)) for x, y in shape_] for z, k in hub], SOFT, smooth=60.))
    for ang, w0, w1 in ((2, .048, .030), (178, .048, .030), (270, .050, .034)):
        a = math.radians(ang); d, t = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0)); out.append(loft([[d*q+t*(x*w)+Vector((0, 0, z+h)) for x, h in ((-.5, -.005), (.5, -.005), (.5, .003), (.36, .006), (-.36, .006), (-.5, .003))] for q, w, z in ((.045, w0*1.1, -.004), (.085, w0*.92, -.002), (.125, w1, -.002), (.160, w1*1.15, 0.))], TRIM, smooth=50.))
    for s in (-1, 1): out += [brick((.030, .024, .006), (s*.098, .006, .008), TRIM, .003), brick((.006, .012, .005), (s*.098, .006, .0115), STEEL, .002)]; gloss(out[-2])
    out.append(ring_mark((0, 0, .0172), Z, .012)); dot_ = knob([(.0026, 0), (.0026, .0008), (0, .0009)], PLATE, 8).move(.0075, .0075, .0172); dot_.shift = (.30, .30); out.append(dot_)
    out.append(cyl((0, 0, -.075), (0, 0, -.02), .036, TRIM, sides=16)); return out, {"floor": False, "reach": .10, "rays": 40}

def facing_out(part, R):
    """Turn a ring's faces away from its core, a circle of radius R about +z."""
    p = part; p.bm.normal_update(); flip = []
    for f in p.bm.faces: c = f.calc_center_median(); core = Vector((c.x, c.y, 0)).normalized()*R; flip += [f] if f.normal.dot(c-core) < 0 else []
    bmesh.ops.reverse_faces(p.bm, faces=flip); return p

# ---- the minibus

COACH, UNDER, STRIPE, YELLOW, NUMBER = "motor_coach", "motor_coach_low", "motor_coach_line", "motor_yellow", "motor_plate_coach"
BAY = 2.05            # Each axle's distance from the middle.
WAIST, HEAD_, SKY = .985, 2.300, 2.560      # Where the side glass begins and ends, and the roof's joint.
BOW, BOW_Y = .455, .400                     # The wheel arches.
ENTRY = (-.690, .490)                       # The doorway, and its height below.
STEP = (.300, 2.330)

def _hull(y, z):
    """Half the minibus's width: a tuck at its foot, a crease, sides that lean in above."""
    low = 1.076-.34*np.maximum(.52-y, 0)**1.5; mid = 1.0730+.010*(y-.70); high = 1.0800-.155*np.maximum(y-.98, 0)**1.35-.02*(y-.98)
    w = least(least(low, mid, .03), high, .06)
    for a in (-BAY, BAY): w = w+.010*ease(.560, .475, np.hypot(z-a, y-BOW_Y))*ease(.24, .34, y)
    return w
BUS = Body(Ring(_hull, Curve((.16, -3.590), (.30, -3.655), (.50, -3.692), (.75, -3.700), (1.0, -3.686), (1.4, -3.628), (1.9, -3.510), (2.3, -3.385), (2.6, -3.270)), Curve((.18, 3.545), (.35, 3.585), (.60, 3.600), (1.1, 3.592), (1.7, 3.560), (2.3, 3.505), (2.6, 3.460)),
    .56, .36, (2.7, 3.2), .7), lambda x, z: _crown(z)-.045*np.abs(x)**2.4, .20)
_crown = Curve((-3.4, 2.640), (-3.0, 2.690), (-2.0, 2.722), (0., 2.730), (2.6, 2.722), (3.2, 2.694), (3.5, 2.660))

def swoop(z): return .560+.250*ease(-1.0, 3.5, z)
def livery(h, y):
    """White above, slate below, an orange line between, from how far round it is."""
    z = float(BUS.ring.at(h, y)[2]); a = float(swoop(z)); return UNDER if y < a else STRIPE if y < a+.030 else COACH
def lined(h0, h1, n=7):
    """The two lines the paint changes along."""
    hs = np.linspace(h0, h1, n); z = BUS.ring.at(hs, .7)[:, 2]; return [[(h, float(swoop(q))+d) for h, q in zip(hs, z)] for d in (0., .030)]
def bh(z, y=.7): return float(BUS.ring.h(z, y))

BUS_ROWS = (.30, .42, .66, .80, .92); PANES_R = [(-2.96, -1.84), (-1.84, -.694), (.494, 1.86), (1.86, 3.14)]; PANES_L = [(-2.96, -1.96), (-1.96, -.65), (-.65, .66), (.66, 1.90), (1.90, 3.14)]

BUS_K = BUS.ring.H; FORE, AFT = bh(-2.96, 1.6), bh(3.14, 1.8)      # Where the side's black meets the screens', all the way up.
def leant(h, y): return float(BUS.ring.at(h, y)[2])

def skyline(h0, h1, d=0.):
    """The roof's joint from h0 to h1, at points that all it joins share, closest round its corners."""
    turn = lambda h: min(abs(h-.95), abs(BUS_K-1.0-h)) < .42; hs = [h for h in np.linspace(0, BUS_K, 65) if turn(h)]+list(np.linspace(0, BUS_K, 13)); hs = sorted({*np.round(hs, 4), *np.round(-np.array(hs), 4)})
    return [(h, SKY+d) for h in (h0, *[h for h in hs if h0+.02 < h < h1-.02], h1)]

def flank(breaks, panes):
    """One side of the minibus, built on the right: panels under the glass, the glass's black, the rail over it. A panel is (z0, z1),
    with the middle of its arch if it has one."""
    out = []; on = BUS.round; g = .002; e = lambda z, y: (bh(z, y), y)
    for z0, z1, at in breaks:
        a, c = z0+g, z1-g; top = [e(c, WAIST-g), e(a, WAIST-g)]
        if at is None: o = [e(a, .262), e(c, .262), *top]; folds = []
        else:
            q = arc((at, BOW_Y), BOW, 180+17.6, -17.6, 18); o = [e(a, .262), *[e(*p) for p in q], e(c, .262), *top]; folds = [[e(*p) for p in arc((at, BOW_Y), r, 186, -6, 14)] for r in (.490, .545)]
        out += sheet(on, o, livery, BUS_ROWS, [bh(z) for z in np.arange(-3.0, 3.3, .42) if a+.08 < z < c-.08], folds=folds, seams=lined(bh(z0-.05), bh(z1+.05)), clear=.035)
        out += [ribbon(on, [e(z, y) for y in np.linspace(.27, WAIST, 6)], .036, TRIM, -.0125) for z in (z0,)]
    for z0, z1 in panes:
        a, c = z0+g, z1-g; hole = bus_window(z0, z1); ys = np.linspace(WAIST+g, HEAD_-g, 5); fore, aft = [[(x if at is None else leant(at+d, y), y) for y in (ys if at is not None else ys[[0, -1]])] for x, at, d in ((a, FORE if (z0, z1) == panes[0] else None, g), (c, AFT if (z0, z1) == panes[-1] else None, -g))]
        out += gloss(sheet(BUS.side, fore[::-1][-1:]+aft+fore[:0:-1], TRIM, (1.2, 1.5, 1.8, 2.1), (), [hole], lip=.009, clear=.04))+[ribbon(BUS.side, [(z0 if (z0, z1) != panes[0] else leant(FORE, y), y) for y in np.linspace(WAIST, HEAD_, 6)], .034, TRIM, -.0085)]+([ribbon(BUS.side, [(leant(AFT, y), y) for y in np.linspace(WAIST, HEAD_, 6)], .034, TRIM, -.0085)] if (z0, z1) == panes[-1] else [])
    out.append(ribbon(BUS.side, [(z, WAIST) for z in np.linspace(-3.0, 3.16, 9)], .034, TRIM, -.0125) if len(panes) > 4 else [ribbon(BUS.side, [(z, WAIST) for z in np.linspace(*r, 5)], .034, TRIM, -.0125) for r in ((-3.0, ENTRY[0]), (ENTRY[1], 3.16))])
    return listed(out)

def bus_window(z0, z1):
    """The clear part of a side window; the first and the last lean with the screens."""
    lo, hi = WAIST+.045, HEAD_-.050; a = [(leant(FORE, y)+.045 if z0 == -2.96 else z0+.040, y) for y in (lo, hi)]; c = [(leant(AFT, y)-.045 if z1 == 3.14 else z1-.040, y) for y in (lo, hi)]
    return eased([(*a[0], .055), (*c[0], .055), (*c[1], .055), (*a[1], .055)], 4)

def eyebrow():
    """The windscreen's clear part, and the slot over it for where the bus is going."""
    k = bh(-3.075, 1.6); a = [(-k+.02, 1.090, .07), (k-.02, 1.090, .07), (k-.045, 2.185, .07), (-k+.045, 2.185, .07)]; return eased(a, 4), oblong(-.930, .930, 2.203, 2.498, .03, 3)
REAR_PANE = eased([(BUS_K-.72, 1.40, .07), (BUS_K+.72, 1.40, .07), (BUS_K+.70, 2.205, .07), (BUS_K-.70, 2.205, .07)], 4)
BUS_LAMP, BUS_TAIL = (.800, .735, .270, .180), (BUS_K-.885, 1.055, .150, .400)

def bus_front():
    """The nose: a panel from arch to arch with round-cornered lamps, the black of the windscreen, lamps, bumper."""
    on = BUS.round; g = .002; out = []; u, v, w, h = BUS_LAMP; hole, bits = lamp(on, u, v, w, h, .082, .055); way = Vector((.12, .02, -1)); c = on.spot(u-.012, v, -.044)
    bits += [ringlight(on, hole, -.017, -.017, .0060, HEAD, .02, .72), ringlight(on, hole, -.017, -.017, .0060, "motor_blink_r", .74, 1.)]
    for dx, r in ((-.034, .039), (.058, .028)):
        at = c+Vector((dx*.93, 0, dx*.38)); bits += [placed(gloss(knob([(r*1.36, -.004), (r*1.36, .012), (r*1.05, .006)], TRIM, 16)), at, way), placed(knob([(r*1.05, .004), (r*.86, .019), (r*.48, .029), (0, .032)], HEAD, 16), at, way)]
    out += [bits, other(bits, motor_blink_r="motor_blink_l")]; k = bh(-2.700); m = [(-a, b_) for a, b_ in hole[::-1]]; slot = oblong(-.62, .62, .330, .425, .044, 3); kk = [i*.125 for i in range(-10, 11)]
    o = [(-k+g, .262), *[(h_, .262) for h_ in np.linspace(-k+.2, k-.2, 9)], (k-g, .262), (k-g, WAIST-g), (-k+g, WAIST-g)]; out += sheet(on, o, livery, BUS_ROWS, kk, [hole, m, slot], seams=lined(-k-.03, k+.03, 21), clear=.035, open_=True)
    out += [rims(on, [(slot, 0.), (grown(slot, -.004), -.006), (grown(slot, -.012), -.050)], TRIM), lid(on, grown(slot, -.012), -.050, TRIM)]
    for y in (.352, .377, .402): p = on([(q, y) for q in np.linspace(-.60, .60, 9)]); p = p-on.solid.out(p)*.018; out.append(sweep([tuple(q) for q in p], [(-.012, -.004), (.012, -.004), (.012, .004), (-.012, .004)], TRIM))
    out.append(ribbon(on, [(q, WAIST) for q in np.linspace(-k, k, 17)], .034, TRIM, -.0125))
    k = FORE; o = [*[(q, WAIST+g) for q in np.linspace(-k, k, 17)], (k, 1.4), *skyline(-k, k, -g)[::-1], (-k, 1.4)]; out += gloss(sheet(on, o, TRIM, (1.3, 1.6, 1.9, 2.21), kk, list(eyebrow()), lip=.009, clear=.035))
    # Wide under the lamps, a dark foot; the plate; the mark.
    out += plate(on.spot(0, .500, .001), on.out(0, .500), NUMBER); ring_ = lambda r: arc((0, .840), r, 0, 360, 24)[:-1]; band = rims(on, [(ring_(.060), .0020), (ring_(.046), .0020)], STRIPE); out.append(band)
    a = math.radians(40); out.append(placed(knob([(.0150, 0), (.0150, .0025), (0, .0030)], STRIPE, 14), on.spot(.053*math.cos(a), .840+.053*math.sin(a)), on.out(0, .84))); return out

def bus_rear():
    """The tail: a hatch, lamps up its corners, a window over it."""
    on = BUS.round; g = .002; K = BUS_K; out = []; u, v, w, h = BUS_TAIL; hole, bits = lamp(on, u, v, w, h, .060, .042); bits.append(ringlight(on, hole, -.016, -.013, .0068, TAIL, 0., 1.))
    for y, d, mat in ((v+.130, .042, TAIL), (v+.070, .042, TAIL), (v+.010, .042, TAIL), (v-.055, .044, "motor_blink_r"), (v-.120, .040, NUMBER)):
        p = sheet(on, oblong(u-.044, u+.044, y-d/2, y+d/2, .012, 1), mat, (), (u,), off=-.021, lip=.016); [setattr(q, "shift", (.30-u, .30-y)) for q in p if mat == NUMBER]; out += [p, other(p, motor_blink_r="motor_blink_l")]
    out += [bits, other(bits)]; k = bh(2.700); kk = [K+i*.14 for i in range(-9, 10)]
    # The corners, each with its lamp; the hatch between them; the bumper.
    T = K-.760
    corner = [(k+g, .455), (T-g, .455), (T-g, 1.330), (AFT+g, 1.330), (AFT+g, WAIST-g), (k+g, WAIST-g)]; both = sheet(on, corner, livery, (*BUS_ROWS, 1.1, 1.24), kk, [hole], seams=lined(k-.03, T+.03, 7), clear=.035, open_=True); out += both+other(both)
    pull = oblong(K-.16, K+.16, .895, .945, .022, 3); hatch = [(T+g, .455), (2*K-T-g, .455), (2*K-T-g, 1.330), (T+g, 1.330)]; out += sheet(on, hatch, livery, (*BUS_ROWS, 1.1, 1.24), kk, [pull], seams=lined(T-.03, 2*K-T+.03, 9), clear=.035, open_=True)
    out += [rims(on, [(pull, 0.), (grown(pull, -.004), -.004), (grown(pull, -.006), -.030)], TRIM), lid(on, grown(pull, -.006), -.030, TRIM)]
    o = [(k+g, .262), *[(q, .262) for q in np.linspace(k+.2, 2*K-k-.2, 9)], (2*K-k-g, .262), (2*K-k-g, .451), (k+g, .451)]; out += sheet(on, o, UNDER, (.36,), kk, clear=.035)
    # Louvres in the hatch's foot, where the heat goes out.
    for i in range(5): p = sheet(on, oblong(K-.46, K+.46, .500+.034*i, .514+.034*i, .006, 1), TRIM, (), (K-.2, K, K+.2), off=.0012, lip=.0015); out += p
    s = AFT; half = [(h, y) for h, y in skyline(s+g, K, -g)]; rear_ = half+[(2*K-h, y) for h, y in half[-2::-1]]; o = [*[(q, 1.334) for q in np.linspace(s+g, 2*K-s-g, 9)], *rear_[::-1]]; out += gloss(sheet(on, o, TRIM, (1.6, 1.9, 2.21), kk, [REAR_PANE], lip=.009, clear=.035))
    out += sheet(on, oblong(K-.26, K+.26, 2.350, 2.372, .006, 1), TAIL, (), (K-.1, K+.1), off=.007, lip=.008)
    line_ = [[(q, y) for q in np.linspace(a, c, n)] for y, a, c, n in ((.453, k, 2*K-k, 15), (1.332, bh(3.12, 1.2), 2*K-bh(3.12, 1.2), 15))]+[[(q, y) for y in np.linspace(.44, 1.33, 5)] for q in (T, 2*K-T)]+[[(q, y) for y in np.linspace(.27, WAIST, 5)] for q in (k, 2*K-k)]
    out += [ribbon(on, l, .036, TRIM, -.0125) for l in line_]+plate(on.spot(K, .800, .001), on.out(K, .800), NUMBER); return out

def bus_top():
    """The rail over the side glass, the roof, and what stands on it."""
    on = BUS.round; g = .002; K = BUS_K; out = []; a, c = FORE, AFT
    rail_ = sheet(on, [*[(q, HEAD_+g) for q in np.linspace(a+g, c-g, 7)], *skyline(a+g, c-g, -g)[::-1]], COACH, (2.42,), (), clear=.03); out += [rail_, other(rail_)]
    r = ribbon(on, [(q, HEAD_) for q in np.linspace(a, c, 7)], .034, TRIM, -.0125); out += [r, other(r)]
    s = on(skyline(-K, K, g)[:-1]); o = [(p[0], p[2]) for p in s]; folds = [(lambda m: m+m[:1])(grown(o, -d)) for d in (.012, .045, .11, .22)]
    out += sheet(BUS.over, o, COACH, np.arange(-3., 3.1, .75), (-.5, 0., .5), folds=folds, clear=.08, lip=.012); out.append(ribbon(on, skyline(-K, K), .020, TRIM, -.014))
    # The air conditioner over the back, the batteries' cover before it, a hatch, a beacon, an aerial.
    pod = lambda z, w, l, y0, y1, mat, r=.12: loft([[Vector((x*f, y, q*f2+z)) for x, q in rounded(w, l, r, 3)] for y, f, f2 in ((y0, 1.02, 1.01), (y0+(y1-y0)*.55, 1., 1.), (y0+(y1-y0)*.86, .965, .975), (y1, .88, .93))], mat, smooth=60.)
    out += [pod(1.75, 1.36, 1.70, 2.660, 2.858, COACH), pod(-.30, 1.30, 1.90, 2.680, 2.802, COACH)]
    for z in (1.36, 2.14): out += [lathe([(.205, 2.852), (.205, 2.862), (.190, 2.8605), (.0, 2.8605)], TRIM, 20).move(z=z)]+[brick((.40, .005, .007), (0, 2.8635, z-.15+.060*k), "motor_rim", 0.) for k in range(6)]
    out += [brick((.62, .030, .62), (0, 2.735, -2.05), COACH, .012), cyl((0, 2.71, -2.72), (0, 2.735, -2.72), .070, TRIM, sides=14), bar((.35, 2.69, -2.75), (.35, 2.95, -2.62), .004, TRIM, 5)]
    return out

def portal():
    """The doorway in the right side: jambs, a head with the doors' gear, a yellow edge and a flap for a wheelchair."""
    out = []; z0, z1 = ENTRY; y0, y1 = STEP; x = lambda y: float(BUS.side([(0., y)])[0, 0]); ys = np.linspace(y0, y1, 7)
    for z, s in ((z0, 1), (z1, -1)): out.append(facing(web([[(x(y)-.004, y, z), (x(y)-.050, y, z), (x(y)-.056, y, z-s*.004), (x(y)-.150, y, z-s*.004)] for y in ys], TRIM, smooth=30.), (.95, 1.2, z-s*.5)))
    w = float(BUS.side([(0., y1)])[0, 0]); out.append(brick((.14, .030, z1-z0), (w-.080, y1+.012, (z0+z1)/2), TRIM, .004)); out.append(sheet(BUS.side, [(z0, y1), (z1, y1), (z1, HEAD_+.004), (z0, HEAD_+.004)], TRIM, (), (), lip=.02) if y1 < HEAD_ else [])
    out += [brick((.24, .030, z1-z0), (.940, .345, (z0+z1)/2), "motor_steel", .004), brick((.050, .034, z1-z0-.004), (1.042, .3445, (z0+z1)/2), YELLOW, .004)]
    out.append(sheet(BUS.side, [(z0+.002, .262), (z1-.002, .262), (z1-.002, .322), (z0+.002, .322)], UNDER, (), (), lip=.013))
    return out

def bus_wells():
    out = []
    for at, deep in ((-BAY, .566), (BAY, .755)):
        a = [math.radians(-17.5+215*i/14) for i in range(15)]; skin = BUS.round([(bh(at+BOW*math.cos(t), BOW_Y+BOW*math.sin(t)), BOW_Y+BOW*math.sin(t)) for t in a])
        rows = [[(p[0]-.011, BOW_Y+(BOW+.001)*math.sin(t), at+(BOW+.001)*math.cos(t)) for p, t in zip(skin, a)], [(deep, BOW_Y+(BOW+.004)*math.sin(t), at+(BOW+.004)*math.cos(t)) for t in a], [(deep, BOW_Y-.10, at+.38*math.cos(t)) for t in a]]; out.append(facing_in(web(rows, TRIM, smooth=40.), (1.5, .30, at)))
    return out

def bus_mirror():
    """The right mirror, on an arm from the windscreen's pillar."""
    on = BUS.round; p = on.spot(bh(-3.02, 2.0), 2.02); c = p+Vector((.175, -.290, -.190)); q = lambda z, k, m: [Vector((x*k, y*m, z))+c for x, y in rounded(.190, .330, .055, 3)]
    out = [sweep(bend([p-Vector((.02, 0, 0)), p+Vector((.11, .030, -.13)), c+Vector((0, .20, -.03)), c+Vector((0, .10, -.03))], .06, 3), hexed(.014, 7), TRIM), loft([q(.030, 1., 1.), q(-.010, 1.02, 1.01), q(-.052, .93, .95), q(-.072, .62, .74)], TRIM, True, smooth=60.)]
    bmesh.ops.delete(out[1].bm, geom=[f for f in out[1].bm.faces if len(f.verts) > 4 and f.normal.z > .9], context='FACES'); out.append(web([[tuple(v) for v in r] for r in (q(.012, .90, .94), q(.030, 1., 1.))], TRIM, True, flip=True)); gloss(out[1])
    bm = bmesh.new(); bm.faces.new([bm.verts.new(v) for v in q(.014, .91, .945)]); bm.normal_update(); bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.z < 0]); return out, Part(bm, "mirror", X)

def written(on, words_, high, u, v, mat, off=.0010, back=False):
    """Words lying on a skin from u, read from outside."""
    t = text(words_, high, 0., mat, middle=False, fine=1); long = max(q.co.x for q in t.bm.verts); t = refine(t, .5); s = -1 if not back else 1
    at = np.array([(u+s*(q.co.x-long/2), v+q.co.y) for q in t.bm.verts]); p = on(at); p = p+on.solid.out(p)*off
    for q, c in zip(t.bm.verts, p): q.co = Vector(c)
    t.bm.normal_update(); n = on.solid.out(p[:1])[0]; bmesh.ops.reverse_faces(t.bm, faces=[f for f in t.bm.faces if f.normal.dot(Vector(n)) < 0]); t.skin = on.solid; t.grain = Z; return t

@prop
def coach_body():
    """The minibus's outside but for the two leaves of its door."""
    right = flank([(-2.700, -1.40, -BAY), (-1.40, ENTRY[0]-.002, None), (ENTRY[1]+.002, 1.40, None), (1.40, 2.700, BAY)], PANES_R); left = flank([(-2.700, -1.40, -BAY), (-1.40, 0., None), (0., 1.40, None), (1.40, 2.700, BAY)], PANES_L)
    house, _ = bus_mirror(); foot = []
    # A dark skirt under the panels, and the frame between the wheels.
    for z0, z1 in ((-1.62, 1.62),): foot += [brick((2.02, .10, z1-z0), (0, .250, 0), TRIM, 0.), brick((1.10, .12, 6.9), (0, .270, 0), TRIM, 0.)]
    for z in (-3.08, 3.06): foot.append(brick((1.72, .10, .90), (0, .255, z), TRIM, .06))
    return [right, other(left), bus_front(), bus_rear(), bus_top(), portal(), bus_wells(), other(bus_wells()), house, other(house), foot, bus_words()], {"reach": .35, "rays": 40}

def bus_words():
    """The line's name on each side, and the bus's number over its lamps."""
    r = written(BUS.side, "CRESCENT CAMPUS", .056, .945, .850, UNDER); l = written(BUS.side, "CRESCENT CAMPUS", .080, .70, .845, UNDER, back=True); l = other(l)
    return [r, l]

def bus_panes(mat):
    front, sign_ = eyebrow(); K = BUS_K; cols = [i*.16 for i in range(-9, 10)]; ys = (1.2, 1.5, 1.8, 2.05)
    side_ = lambda panes: [pane(BUS.side, bus_window(*p), mat, (1.3, 1.65, 2.0), ((p[0]+p[1])/2,)) for p in panes]
    return [pane(BUS.round, front, mat, ys, cols), pane(BUS.round, sign_, mat, (2.36,), cols), pane(BUS.round, REAR_PANE, mat, (1.6, 1.9), [K+i*.2 for i in range(-4, 5)]), side_(PANES_R), other(side_(PANES_L))]

@prop
def coach_panes():
    u, v, w, h = BUS_LAMP; lens = pane(BUS.round, oblong(u-w/2, u+w/2, v-h/2, v+h/2, .082, 3), "motor_pane", (v-.04, v+.04), (u-.06, u, u+.06), -.002, -.0005); u, v, w, h = BUS_TAIL; red = pane(BUS.round, oblong(u-w/2, u+w/2, v-h/2, v+h/2, .060, 3), "motor_pane_red", (v-.1, v, v+.1), (u,), -.002, -.0005)
    return [bus_panes("motor_pane"), lens, red, other([lens, red]), screens_()], {"floor": False, "rays": 1}

def screens_():
    """Glass inside: behind the driver, and beside the doorway against the draught."""
    flat_ = lambda x0, x1, y0, y1, z: Part(_poly([(x, y, z) for x, y in oblong(x0, x1, y0, y1, .04, 3)]), "motor_pane", X); return [flat_(-.950, -.250, 1.300, 2.060, -1.925), flat_(.718, .950, .560, 1.900, -.765), flat_(.718, .950, .560, 1.900, .565)]

LEAF = (.5865, STEP[0]+.026, STEP[1]-.006)          # A leaf's width, foot and head.
def leaf_window(): w, y0, y1 = LEAF; return oblong(-w/2+.062, w/2-.062, y0+.30, y1-.085, .06, 4)

@prop
def coach_shade(): return [bus_panes("motor_glass"), [pane(BUS.side, grown([(a-.10+s*.2935, y) for a, y in leaf_window()], -.004), "motor_glass", (1.0, 1.5, 1.9), off=.004) for s in (-1, 1)]], {"floor": False, "rays": 1}

@prop
def coach_leaf():
    """One leaf of the door, both the same: a black frame round deep glass, a foot in the livery, rubber edges, a rail inside. Its
    middle is at z = 0, and its x and y are the minibus's."""
    w, y0, y1 = LEAF; on = BUS.side; o = eased([(-w/2+.010, y0, .012), (w/2-.010, y0, .012), (w/2-.010, y1, .012), (-w/2+.010, y1, .012)], 2); hole = leaf_window(); out = []; ys = (.7, 1.0, 1.4, 1.8, 2.1)
    out += gloss(sheet(on, o, TRIM, ys, (), [hole], off=.004, lip=.006, clear=.03)); foot = eased([(-w/2+.024, y0+.014, .010), (w/2-.024, y0+.014, .010), (w/2-.024, y0+.262, .010), (-w/2+.024, y0+.262, .010)], 2); out += sheet(on, foot, UNDER, (.45,), (), off=.0065, lip=.003)
    out += inward(sheet(on, o, HARD, ys, (), [grown(hole, .006)], off=-.036, lip=.005, clear=.03)); out.append(inward([rims(on, [(grown(hole, .006), -.036), (grown(hole, .002), -.032), (hole, .000)], TRIM)])[0])
    edge = np.array(o); p = on(edge); n = on.solid.out(p); out.append(web([(p+n*d).tolist() for d in (-.002, -.036)], TRIM, True, smooth=30., flip=_turned(on, o)))
    for s in (-1, 1): q = on([(s*(w/2-.006), y) for y in np.linspace(y0+.01, y1-.01, 6)]); n = on.solid.out(q); out.append(sweep([tuple(v) for v in q-n*.016], [(-.009, -.018), (.009, -.018), (.009, .018), (-.009, .018)], TRIM))
    at = [on.spot(-.200, y, d) for y, d in ((1.00, -.036), (1.02, -.092), (1.60, -.092), (1.62, -.036))]; out.append(sweep(bend(at, .03, 3), hexed(.013, 8), YELLOW))
    return out, {"floor": False, "reach": .12, "rays": 32}

@prop
def coach_leaf_pane(): return [pane(BUS.side, leaf_window(), "motor_pane", (1.0, 1.5, 1.9), off=.001)], {"floor": False, "rays": 1}

@prop
def coach_wheel(): return wheel(.38, .225, .235, Curve((0, .020), (.06, .022), (.12, .044), (.17, .062), (.23, .074)), (8, .118, .190, 13.), .100, (8, .072), .050, 32, 5)

# ---- inside the minibus

LOW_FLOOR, HIGH_FLOOR, RISE, CAB = .360, .560, 1.500, .520      # The floor, the back's, where it steps up, the driver's.
CEILING = 2.410
FLOOR, MOQUETTE = "motor_floor", "motor_moquette"
BUS_HUB = Vector((-.58, 1.280, -2.803))
# The live sheets hang 1 mm before these: middle, the way they face, width and height.
BUS_DIALS = (Vector((-.58, 1.305, -3.045)), tilted(20), .30, .11)
WHERE_TO = (Vector((0, 2.370, -3.120)), Vector((0, 0, -1)), 1.30, .22)
NEXT = (Vector((-.55, 2.235, -1.880)), Vector((0, 0, 1)), .55, .18)

def bench_seat(grip=1):
    """A passenger's seat: pads in a moulded shell, its hip over the origin, its floor at y = 0. `grip` puts a handle on one shoulder."""
    out = pad([(.150, .455), (.05, .452), (-.08, .456), (-.20, .462), (-.245, .450), (-.258, .425)], lambda u: .212, .035, lambda u: .012*(1-.7*ease(.6, 1., u)), .105, MOQUETTE, ends=(.02, .015), seam=.84)
    out += pad([(.178, .520), (.196, .62), (.222, .78), (.248, .94), (.262, 1.010), (.282, 1.030)], lambda u: .212-.022*ease(.7, 1., u), .035, lambda u: .014*ease(0, .15, u)*(1-.9*ease(.6, .95, u)), .125, MOQUETTE, ends=(.02, .02), seam=.84, up=-1.)
    line_ = [(-.262, .402), (-.20, .412), (.0, .405), (.150, .415), (.216, .470), (.244, .62), (.270, .78), (.296, .94), (.316, 1.030), (.310, 1.048)]; fr = frames(line_)
    out.append(loft([[q+X*x*k-o*(y+.011) for x, y in rounded(.448, .022, .009, 1)] for (q, t, o), k in zip(fr, (.94, .99, 1, 1.02, 1.02, 1.02, 1.02, 1.02, 1.0, .95))], HARD, smooth=60.))
    if grip: out.append(sweep(bend([(grip*.10, 1.030, .306), (grip*.10, 1.085, .318), (grip*.205, 1.085, .318), (grip*.205, .960, .300)], .030, 2), hexed(.0105, 6), YELLOW))
    return out

def at_floor(parts, x, y, z, turn_=0.):
    return [p.turn(turn_, Y).move(x, y, z) for p in listed(parts)]

def benches():
    out = []; leg = lambda x, z, y, h=.40: [bar((x, y, z), (x, y+h, z), .018, "motor_steel", 8), brick((.09, .010, .14), (x, y+.005, z), "motor_steel", .003)]
    beam = lambda x0, x1, z, y: [brick((x1-x0, .045, .050), ((x0+x1)/2, y+.375, z), "motor_steel", .006)]
    for z in (-1.28, 1.13):
        for x, g in ((-.76, 0), (-.31, 1)): out += at_floor(bench_seat(g), x, LOW_FLOOR, z)
        out += at_floor(bench_seat(-1), .755, LOW_FLOOR, z)+beam(-.975, -.12, z, LOW_FLOOR)+beam(.56, .975, z, LOW_FLOOR)+leg(-.19, z, LOW_FLOOR)+leg(.62, z, LOW_FLOOR)
    for s in (-1, 1):
        for z in (1.82, 2.28): out += at_floor(bench_seat(0), s*.690, .505, z, 90*s)
    for x in (-.70, -.235, .235, .70): out += at_floor(bench_seat(0), x, HIGH_FLOOR, 3.010)
    out.append(brick((1.86, .30, .10), (0, HIGH_FLOOR+.20, 2.93), HARD, .006))
    # The seat that tips up in the wheelchair's bay, folded against the wall, and the board behind the bay.
    tip = [brick((.055, .36, .42), (-.925, .830, .330), HARD, .014), brick((.022, .32, .38), (-.890, .835, .330), HIDE, .010), brick((.045, .42, .42), (-.945, 1.060+.10, .330), HARD, .014), brick((.020, .36, .38), (-.916, 1.165, .330), MOQUETTE, .010), brick((.03, .05, .46), (-.945, .640, .330), "motor_steel", .004)]
    return out+tip+[brick((.52, .92, .050), (-.62, 1.02, -.880), HARD, .018), brick((.44, .78, .030), (-.62, 1.04, -.850), HIDE, .014), *[brick((.44, .004, .004), (-.62, .84+.20*k, -.8345), PIPE, 0.) for k in range(3)]]

def bus_floor():
    """Hard sheet with coved edges, a step up at the back with a yellow nosing, boxes over the wheels, the bay marked out for a wheelchair."""
    out = []; cove = [(.0, 0.), (.880, 0.), (.930, .003), (.958, .018), (.970, .045), (.974, .085)]
    def strip_(y, z0, z1, x0=-1, x1=1, n=6):
        xs = [(-a, b_) for a, b_ in cove[:0:-1]]+cove; xs = [q for q in xs if x0 <= q[0] <= x1]; xs = ([(x0, 0.)] if x0 > -.88 else [])+xs+([(x1, 0.)] if x1 < .88 else [])
        return facing_in(web([[(x, y+h, z) for x, h in xs] for z in np.linspace(z0, z1, n)], FLOOR, smooth=60.), (0, 3., (z0+z1)/2))
    out += [strip_(LOW_FLOOR, -3.42, -2.54, n=4), strip_(LOW_FLOOR, -2.54, -1.56, -.555, .555, 4), strip_(LOW_FLOOR, -1.56, ENTRY[0], n=3), strip_(LOW_FLOOR, ENTRY[0], ENTRY[1], x1=.86, n=4), strip_(LOW_FLOOR, ENTRY[1], RISE, n=4)]
    out += [strip_(HIGH_FLOOR, RISE, 1.56, n=2), strip_(HIGH_FLOOR, 1.56, 2.54, -.745, .745, 4), strip_(HIGH_FLOOR, 2.54, 3.44, n=4)]
    out += [facing_in(web([[(x, y, RISE) for x in (-.97, -.4, 0, .4, .97)] for y in (LOW_FLOOR, HIGH_FLOOR)], FLOOR), (0, .5, 0.)), brick((1.93, .012, .055), (0, HIGH_FLOOR+.001, RISE+.022), YELLOW, .004), brick((1.93, .050, .008), (0, HIGH_FLOOR-.028, RISE-.002), YELLOW, .002)]
    # A cover over each wheel, open to the road side, where the wheel is.
    for s in (-1, 1):
        for z, x, y in ((-BAY, .550, .875), (BAY, .740, .905)):
            box_ = [[(s*a, h, z+d) for d in (-.49, -.465, 0., .465, .49)] for a, h in ((x, .34), (x, y-.03), (x+.006, y-.010), (x+.022, y), (.990, y))]; out.append(facing(web(box_, HARD, smooth=70.), (s*1.1, .3, z)))
            for d in (-.49, .49): out.append(facing(Part(_poly([(s*x, .34, z+d), (s*x, y-.03, z+d), (s*(x+.022), y, z+d), (s*.990, y, z+d), (s*.990, .34, z+d)]), HARD), (0, .6, z)))
    # What luggage stands on the right front box, behind rails.
    y = .875; out += [brick((.40, .008, .90), (.790, y+.005, -BAY), "motor_mat", .003)]+[brick((.36, .004, .006), (.790, y+.0105, -2.46+.068*k), "motor_mat", 0.) for k in range(13)]
    for h in (.16, .34): out.append(sweep(bend([(.975, y+h, -2.52), (.600, y+h, -2.52), (.600, y+h, -1.58), (.975, y+h, -1.58)], .07, 4), hexed(.0125, 8), "motor_steel"))
    for q in ((.600, -2.05), (.600, -2.42), (.600, -1.68)): out.append(bar((q[0], y, q[1]), (q[0], y+.34, q[1]), .0110, "motor_steel", 7))
    # The bay's line on the floor, and its sign on the wall.
    g = LOW_FLOOR+.0015; o = oblong(-.86, -.13, -.78, .62, .05, 3); p = web([[(x, g, z) for x, z in o], [(x, g, z) for x, z in grown(o, -.030)]], STRIPE, True); out.append(facing_in(p, (-.5, 2., 0.)))
    out += chair_sign(Vector((-.50, g+.0005, -.08)), Vector((0, 1, 0)), Vector((-1, 0, 0)), .46, STRIPE)
    # The driver's place, a step higher, cut round the wheel.
    out += [refine(brick((.760, CAB-.30, .845), (-.610, (CAB+.30)/2, -2.9675), FLOOR, .012), .4), refine(brick((.318, CAB-.30, .620), (-.389, (CAB+.30)/2, -2.240), FLOOR, .012), .4), brick((.016, .030, 1.44), (-.236, CAB-.008, -2.660), YELLOW, .003), facing_in(web([[(x, y, z) for x in (-.96, -.6, -.23)] for y, z in ((CAB, -3.27), (CAB+.05, -3.32), (CAB+.30, -3.46), (1.10, -3.50))], TRIM, smooth=60.), (-.6, 1.0, -2.8))]
    return out

def chair_sign(at, way, up, h, mat):
    """The mark for a wheelchair, flat, h tall."""
    k = h; flat_ = lambda pts: Part(_poly([(x*k, y*k, 0) for x, y in pts]), mat, X); band = lambda a, z, w: flat_([(a[0]+(z[1]-a[1])*w/(2*math.dist(a, z)), a[1]-(z[0]-a[0])*w/(2*math.dist(a, z))), (z[0]+(z[1]-a[1])*w/(2*math.dist(a, z)), z[1]-(z[0]-a[0])*w/(2*math.dist(a, z))), (z[0]-(z[1]-a[1])*w/(2*math.dist(a, z)), z[1]+(z[0]-a[0])*w/(2*math.dist(a, z))), (a[0]-(z[1]-a[1])*w/(2*math.dist(a, z)), a[1]+(z[0]-a[0])*w/(2*math.dist(a, z)))])
    wheel_ = web([[(-.06+r*math.cos(math.radians(t)), -.20+r*math.sin(math.radians(t)), 0) for t in np.linspace(115, 400, 17)] for r in (.27, .215)], mat)
    for v in wheel_.bm.verts: v.co *= k
    head = flat_([(-.07+.065*math.cos(TAU*i/12), .43+.065*math.sin(TAU*i/12)) for i in range(12)]); parts = [wheel_, head, band((-.07, .34), (-.03, .0), .085), band((-.04, .02), (.20, .02), .075), band((.17, .05), (.27, -.28), .075), band((.25, -.27), (.36, -.24), .06), band((-.05, .20), (.17, .20), .06)]
    for p in parts:
        p.bm.normal_update(); bmesh.ops.reverse_faces(p.bm, faces=[f for f in p.bm.faces if f.normal.z < 0])
    return placed(parts, at, way, up)

def bus_walls():
    """Panels under the windows, a ledge, covers round the glass, a cove with the ceiling."""
    out = []; ys = (.55, .75, .90)
    def side_(panes, spans):
        got = []
        for a, c in spans:
            low = {-2.54: .855, 1.56: .885}.get(a, .440)      # Over a wheel, only above its cover.
            got += inward(sheet(BUS.side, [(a+.003, low), (c-.003, low), (c-.003, .950), (a+.003, .950)], HARD, ys, np.arange(a+.5, c-.2, .55), off=-.082, lip=.010))
            zs = np.linspace(a, c, max(3, round((c-a)/.5))); b0 = [BUS.side.spot(z, .950) for z in zs]; w0 = [BUS.side.spot(z, WAIST+.046) for z in zs]
            got.append(facing_in(web([[(p.x-.080, .948, p.z) for p in b0], [(p.x-.092, .956, p.z) for p in b0], [(p.x-.092, .972, p.z) for p in b0], [(p.x-.080, .984, p.z) for p in b0], [(p.x-.004, WAIST+.042, p.z) for p in w0]], SOFT, smooth=60.), (.2, 1.6, (a+c)/2)))
        for z0, z1 in panes:
            hole = bus_window(z0, z1); fore = (lambda y: leant(FORE, y)+.03) if z0 == -2.96 else (lambda y: z0+.004); aft = (lambda y: leant(AFT, y)-.02) if z1 == 3.14 else (lambda y: z1-.004); t, d = HEAD_-.018, WAIST+.036
            got += inward(sheet(BUS.side, [(fore(d), d), (aft(d), d), (aft(t), t), (fore(t), t)], LINER, (1.3, 1.65, 2.0), (), [grown(hole, .012)], off=-.046, lip=.030, clear=.04)); got.append(inward([rims(BUS.side, [(grown(hole, .012), -.046), (grown(hole, .004), -.040), (hole, -.004)], TRIM)])[0])
        return got
    out += side_(PANES_R, [(-3.36, -2.54), (-2.54, -1.56), (-1.56, ENTRY[0]), (ENTRY[1], 1.56), (1.56, 2.54), (2.54, 3.40)]); out += other(side_(PANES_L, [(-3.36, -2.54), (-2.54, -1.56), (-1.56, 0.), (0., 1.56), (1.56, 2.54), (2.54, 3.40)]))
    # Overhead: a cove, two lines of light, a plain field with grilles.
    prof = [(.958, 2.255), (.955, 2.300), (.925, 2.345), (.870, 2.378), (.770, 2.396), (.690, 2.402)]; field = [(.560, 2.404), (.30, 2.412), (0., 2.415), (-.30, 2.412), (-.560, 2.404)]; zs = np.linspace(-3.08, 3.38, 9); c = (0, 1.3, 0)
    for s in (-1, 1): out += [kept_in(facing_in(web([[(s*x, y, z) for z in zs] for x, y in prof], LINER, smooth=70.), c), BUS), facing_in(web([[(s*x, y, z) for z in zs] for x, y in ((.690, 2.402), (.684, 2.394), (.676, 2.392))], "motor_steel", smooth=40.), c), facing_in(web([[(s*x, y, z) for z in zs] for x, y in ((.676, 2.3935), (.625, 2.390), (.574, 2.3935))], "motor_lamp", smooth=70.), c), facing_in(web([[(s*x, y, z) for z in zs] for x, y in ((.574, 2.392), (.566, 2.394), (.560, 2.404))], "motor_steel", smooth=40.), c)]
    out.append(facing_in(web([[(x, y, z) for z in zs] for x, y in field], LINER, smooth=70.), c)); out += [brick((.42, .006, .30), (0, 2.411, z), "motor_grille", .002) for z in (-1.0, 1.75)]+[brick((.60, .010, .60), (0, 2.412, -2.05), HARD, .006), brick((.20, .024, .030), (0, 2.402, -1.86), "motor_red", .008)]
    # The tail's inside, and the head over the windscreen with the case for the bus's name in it.
    K = BUS_K; tail = [[tuple(BUS.round.spot(q, y, -.060)) for q in np.linspace(AFT+.02, 2*K-AFT-.02, 13)] for y in (.60, 1.0, 1.33)]; out.append(facing_in(web(tail, HARD, smooth=70.), (0, 1., 2.)))
    o = [*[(q, 1.330) for q in np.linspace(AFT+.02, 2*K-AFT-.02, 9)], (2*K-AFT-.02, 2.380), *[(q, 2.380) for q in np.linspace(2*K-AFT-.02, AFT+.02, 9)[1:-1]], (AFT+.02, 2.380)]; out += inward(sheet(BUS.round, o, LINER, (1.6, 1.9, 2.2), [K+i*.2 for i in range(-5, 6)], [grown(REAR_PANE, .012)], off=-.046, lip=0., clear=.04)); out.append(inward([rims(BUS.round, [(grown(REAR_PANE, .012), -.046), (grown(REAR_PANE, .004), -.040), (REAR_PANE, -.004)], TRIM)])[0])
    out.append(facing_in(web([[(x*min(.955, float(BUS.side([(z, y)])[0, 0])-.035), y, z) for x in np.linspace(-1, 1, 7)] for y, z in ((2.192, -3.215), (2.178, -3.120), (2.195, -2.985), (2.420, -2.965))], HARD, smooth=60.), (0, 1.5, -2.)))
    for s in (-1, 1): # Beside the windscreen.
        out.append(facing_in(web([[(s*a, y, z) for a, y, z in (tuple(BUS.round.spot(FORE-d, y, -o_)) for d, o_ in ((-.030, .012), (-.022, .046), (.030, .052), (.095, .044), (.125, .012)))] for y in np.linspace(1.03, 2.26, 7)], LINER, smooth=70.), (0, 1.6, -2.4)))
    return out

def where_to():
    """The case behind the head of the windscreen where the bus's name is hung, and the one over the driver for the next stop."""
    out = []
    for (at, way, w, h), deep in ((WHERE_TO, .070), (NEXT, .045)): out += screen(at, way, w, h, deep)
    # A black throat from the slot in the windscreen's head back to it.
    slot = notched(eyebrow()[1], [i*.125 for i in range(-7, 8)], 0); at, _, w, h = WHERE_TO; fore = BUS.round(slot); back = [(min(max(x, -w/2), w/2), min(max(y, at.y-h/2), at.y+h/2), at.z) for x, y, _ in fore]; out.append(facing_in(web([fore.tolist(), back], "motor_dark", True, smooth=40.), (0, at.y, at.z-.12)))
    at = NEXT[0]; return out+[bar((at.x+d, at.y+.10, at.z-.022), (at.x+d, CEILING, at.z-.022), .009, "motor_steel", 6) for d in (-.18, .18)]

def poles():
    """Yellow posts and rails with straps, a stop button on each post, glass either side of the doorway."""
    out = []; posts = [(.700, -.765, 0), (.700, .565, 1), (-.075, -.985, 1), (-.075, 1.440, -1), (.525, 1.440, 0), (-.470, 2.590, 0), (.470, 2.590, 0), (-.110, .660, -1)]
    for x, z, _ in posts:
        y = HIGH_FLOOR if z > RISE else LOW_FLOOR; way = Vector((-.6 if x > 0 else .6, 0, .8 if z < 0 else -.8)).normalized(); out += [bar((x, y, z), (x, CEILING-.004, z), .0165, YELLOW, 10), cyl((x, y, z), (x, y+.012, z), .036, "motor_steel", sides=12), cyl((x, CEILING-.016, z), (x, CEILING, z), .034, "motor_steel", sides=12)]
        box_ = loft([[Vector((a, b_, d)) for a, b_ in rounded(.050*k, .092*k, .018, 2)] for d, k in ((-.024, .9), (-.018, 1.), (.024, 1.), (.031, .92))], TRIM, smooth=50.); parts = [box_, placed(knob([(.0165, .031), (.0165, .036), (.0150, .038), (0, .0385)], "motor_red", 12), (0, .012, 0), (0, 0, 1)), brick((.026, .006, .002), (0, -.026, .0315), NUMBER, 0.)]; parts[-1].shift = (.30, .30); out += placed(parts, (x, y+.92, z), way)
    for s in (-1, 1):
        x = s*.430; out.append(bar((x, 2.130, -1.62), (x, 2.130, 2.90), .0155, YELLOW, 9))
        for z in (-1.60, -.30, 1.00, 2.10, 2.88): out.append(bar((x, 2.130, z), (x, CEILING, z), .0105, "motor_steel", 7))
        for z in (-1.05, -.62, .10, .52, 1.62): out += [sweep([(x, 2.146, z-.022), (x, 1.985, z-.018), (x, 1.985, z+.018), (x, 2.146, z+.022)], [(-.0015, -.013), (.0015, -.013), (.0015, .013), (-.0015, .013)], BELT), sweep(bend([(x, 1.985, z-.020), (x, 1.965, z-.062), (x, 1.878, z-.062), (x, 1.878, z+.062), (x, 1.965, z+.062), (x, 1.985, z+.020)], .022, 2), hexed(.0085, 6), TRIM)]
    # Rails at the bay and beside the doorway.
    out += [sweep(bend([(-.975, 1.30, -.62), (-.905, 1.30, -.62), (-.905, 1.30, .02), (-.975, 1.30, .02)], .03, 3), hexed(.0150, 8), YELLOW)]+[sweep(bend([(.965, 1.02, z), (.710, 1.02, z)], .03, 3), hexed(.0130, 8), YELLOW) for z in (-.765, .565)]+[sweep(bend([(.965, .62, z), (.710, .62, z)], .03, 3), hexed(.0110, 8), "motor_steel") for z in (-.765, .565)]
    # Where a card is touched, by the door.
    c = Vector((.700, 1.360, -.765)); face = [loft([[Vector((a, b_, d)) for a, b_ in rounded(.105*k, .155*k, .022, 3)] for d, k in ((-.030, .92), (-.022, 1.), (.026, 1.), (.034, .94))], TRIM, smooth=50.)]; gloss(face); face += [ring_mark((0, .015, .0350), Z, .030, NUMBER), brick((.050, .006, .002), (0, -.050, .0345), "motor_lamp", 0.)]; out += placed(face, c+Vector((-.035, 0, .030)), (-.5, .45, .85)); return out

def cab():
    """The driver's place: seat, dash, wheel's column, pedals, the screen behind and the half door."""
    out = [p.move(x=-.58) for p in seat((.98, -2.42), .24, .240, .62, .10, CAB+.14)]
    # The seat stands half over the wheel: nothing of it comes through the arch.
    for v in (v for p in out for v in p.bm.verts if v.co.x < -.545):
        d = Vector((0, v.co.y-BOW_Y, v.co.z+BAY)); v.co += d.normalized()*max(BOW+.020-d.length, 0.)
    out += [refine(brick((.158, .15, .46), (-.459, CAB+.075, -2.49), TRIM, .02), .3)]
    # The dash: a cowl over the dials, falling away to a shelf on the right.
    xs = np.array([-.965, -.90, -.80, -.58, -.36, -.27, -.225]); g = lambda x: float(np.interp(abs(x), [0, .3, .6, .8, .9, .965], [-3.64, -3.625, -3.555, -3.44, -3.33, -3.20]))
    prof = lambda x: [(1.075, g(x)+.03), (1.120, -3.38), (1.205, -3.20), (1.222, -3.125), (1.215, -3.085), (1.190, -3.072), (1.10, -3.085), (.98, -3.120), (.90, -3.20), (.86, -3.34)]
    mats = [(0, 6, SOFT), (5, 10, HARD)]
    for a, c, m in mats: out.append(facing(web([[(x, y, max(z, g(x)+.02)) for y, z in prof(x)[a:c]] for x in xs], m, smooth=70.), (-.6, 1.02, -3.30)))
    out.append(facing(Part(_poly([(-.225, y, max(z, g(.225)+.02)) for y, z in prof(-.225)]), HARD), (-.6, 1.0, -3.3)))
    xs2 = np.linspace(-.225, .955, 8); out.append(facing(web([[(x, y, max(z, g(x)+d)) for y, z, d in ((1.060, -9, .03), (1.066, -9, .16), (1.050, -9, .20), (.80, -9, .215), (LOW_FLOOR, -9, .215))] for x in xs2], HARD, smooth=50.), (.3, .7, -4.2)))
    out += [sweep([(x, 1.2235, -3.122) for x in xs], hexed(.0018, 4), PIPE)]+screen(*BUS_DIALS)+[brick((.10, .09, .05), (-.58, 1.235, -3.075), TRIM, .008)]
    for x, m in ((-.90, TRIM), (-.862, TRIM), (-.824, TRIM), (-.350, TRIM), (-.312, "motor_red"), (-.274, TRIM)): out.append(placed(brick((.028, .040, .010), (0, 0, .003), m, .004), (x, 1.150, -3.0775), (0, .10, 1)))
    # The column and its stalks, the pedals.
    hub, n = BUS_HUB, tilted(35); up = Vector((0, n.z, -n.y)); box_ = lambda d, w, h, dy=0.: [hub-n*d+X*x+up*(y+dy) for x, y in rounded(w, h, min(w, h)*.32, 3)]; out.append(loft([box_(.050, .080, .070), box_(.062, .104, .086), box_(.190, .115, .100, -.01), box_(.490, .155, .135, -.034)], HARD, smooth=60.)); out.append(bar(hub-n*.47-up*.03, (-.58, CAB, -3.24), .036, TRIM, 10))
    for s, long, d in ((-1, .155, .100), (1, .140, .100)):
        a = hub-n*d+X*s*.050; z = a+X*s*long+up*.026+n*.012; way = (z-a).normalized(); out += [sweep([a, a.lerp(z, .55), z], [(.0060*math.cos(q), .0076*math.sin(q)) for q in np.linspace(0, TAU, 9)[:-1]], TRIM, scale=lambda t: 1.-.25*t), sweep([z-way*.004, z+way*.004, z+way*.034, z+way*.038], [(.0076*math.cos(q), .0104*math.sin(q)) for q in np.linspace(0, TAU, 11)[:-1]], TRIM, scale=lambda t: (.55, 1., 1., .6)[round(t*3)])]
    for x, w, h in ((-.46, .062, .150), (-.62, .092, .070)):
        way = Vector((0, .55, 1)).normalized(); at = Vector((x, .62, -3.16)); out += [placed([brick((w, h, .008), (0, 0, -.007), STEEL, .003)]+[worn(brick((w-.010, .0080, .006), (0, k*.0145, -.0010), "motor_mat", .0015), .5) for k in range(-round(h/.034), round(h/.034)+1)], at, way), sweep(bend([at-way*.010, at+Vector((0, .05, -.06)), at+Vector((0, .30, -.13))], .05, 3), [(-.005, -.013), (.005, -.013), (.005, .013), (-.005, .013)], STEEL)]
    # Behind: a panel to the shoulder, posts either side of the glass over it. At the aisle: a half door.
    out += [refine(brick((.745, .396, .034), (-.600, 1.072, -1.925), HARD, .010), .35), brick((.325, .530, .034), (-.390, .625, -1.925), HARD, .010), brick((.745, .030, .044), (-.600, 1.285, -1.925), YELLOW, .010), brick((.62, .26, .012), (-.600, 1.10, -1.904), MOQUETTE, .004)]+[bar((x, 1.27, -1.925), (x, CEILING, -1.925), .0150, YELLOW, 9) for x in (-.965, -.235)]
    out += [refine(brick((.030, .66, .600), (-.240, .870, -2.270), HARD, .014), .35), sweep(bend([(-.240, .60, -2.585), (-.240, 1.235, -2.585), (-.240, 1.235, -1.955)], .06, 4), hexed(.0150, 8), YELLOW), brick((.018, .030, .075), (-.262, 1.150, -2.500), "motor_steel", .004)]
    # An extinguisher and a first aid box on the panel.
    out += [cyl((-.895, .876, -1.835), (-.895, 1.206, -1.835), .055, "motor_red", sides=16, bevel=.018), cyl((-.895, 1.200, -1.835), (-.895, 1.260, -1.835), .016, TRIM, sides=10), brick((.030, .014, .085), (-.895, 1.260, -1.820), TRIM, .004), brick((.13, .020, .040), (-.895, 1.060, -1.888), TRIM, .003)]
    out += [brick((.240, .180, .050), (-.40, .730, -1.883), NUMBER, .012), brick((.024, .080, .003), (-.40, .730, -1.857), "motor_go", 0.), brick((.080, .024, .003), (-.40, .730, -1.857), "motor_go", 0.)]; out[-3].shift = (.30, .30)
    # Hammers for the glass, on the posts between the windows; the driver's mirror and visor.
    for s, z in ((1, 1.86), (-1, .66), (-1, -.65)): p = BUS.side.spot(z, 1.62, -.047); x = s*(p.x-.006); out += [brick((.012, .150, .046), (x, 1.62, z), HARD, .004), brick((.018, .110, .014), (x-s*.013, 1.612, z), "motor_red", .005), brick((.020, .018, .040), (x-s*.013, 1.672, z), "motor_red", .005)]
    c = Vector((-.16, 2.080, -3.080)); way = Vector((-.30, -.22, 1)); out += [placed(loft([[Vector((x*k, y*k, d)) for x, y in rounded(.300, .100, .036, 3)] for d, k in ((-.030, .55), (-.020, .92), (-.004, 1.), (.004, 1.), (.006, .97))], TRIM, smooth=60.), c, way), placed(slab(rounded(.284, .086, .030, 3), .002, "mirror", 0., plane="xy"), c+way.normalized()*.0066, way), bar(c+Vector((0, 0, -.02)), (-.16, 2.200, -3.13), .008, TRIM, 6)]
    out.append(brick((.62, .014, .170), (-.60, 2.168, -3.020), SOFT, .006).turn(18, X, (-.60, 2.168, -3.10))); return out

def bus_wipers():
    on = BUS.round; return wiper(on, (-.98, 1.135), (-.10, 1.120), on.spot(-.18, 1.050, .004), .012)+wiper(on, (.08, 1.120), (.96, 1.135), on.spot(.86, 1.050, .004), .012)

@prop
def coach_cabin():
    """The minibus's inside, and what only shows from close by: wipers, the mirrors' glass."""
    glass_ = bus_mirror()[1]; paper = [brick((.215, .012, .290), (.235, HIGH_FLOOR+.475, 2.955), NUMBER, .003).turn(24, Y, (.235, 0, 2.955)), brick((.213, .0015, .060), (.235, HIGH_FLOOR+.4818, 2.875), "motor_umbrella", 0.).turn(24, Y, (.235, 0, 2.955))]; paper[0].shift = (.30, .30)
    left = flank([], PANES_L); right = flank([], PANES_R); around = [right, other(left), bus_top(), brick((2.0, .02, 6.9), (0, .29, 0), TRIM, 0.)]
    return [kept_in([benches(), bus_floor(), poles(), cab()], BUS), kept_in(bus_walls(), BUS, by=.003), where_to(), bus_wipers(), glass_, other(glass_), paper], {"floor": False, "reach": .7, "rays": 32, "shade": .5, "around": around}

@prop
def coach_helm():
    """The minibus's wheel, as motor_helm()."""
    out = []; n = 40; R, r = .210-.015, .015; rows, uv = [], []
    for i in range(n+1): a = TAU*i/n; rows.append([((R+r*math.cos(q))*math.cos(a), (R+r*math.cos(q))*math.sin(a), r*1.05*math.sin(q)) for q in np.linspace(0, TAU, 10)]); uv.append([(a*R, k*r*TAU/9) for k in range(10)])
    out.append(facing_out(web(rows, HIDE, uv=uv, smooth=80.), R)); shape_ = eased([(-.080, .036, .02), (-.050, -.060, .03), (.050, -.060, .03), (.080, .036, .02), (.050, .056, .02), (-.050, .056, .02)], 3); out.append(loft([[Vector((x*k, y*k, z)) for x, y in shape_] for z, k in ((-.034, .60), (-.008, .92), (.004, .98), (.012, .94), (.017, .70))], SOFT, smooth=60.))
    for ang, w0, w1 in ((3, .046, .030), (177, .046, .030), (270, .050, .034)):
        a = math.radians(ang); d, t = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0)); out.append(loft([[d*q+t*(x*w)+Vector((0, 0, z+h)) for x, h in ((-.5, -.005), (.5, -.005), (.5, .003), (.36, .006), (-.36, .006), (-.5, .003))] for q, w, z in ((.050, w0*1.1, -.004), (.100, w0*.92, -.002), (.155, w1, -.002), (.194, w1*1.15, 0.))], TRIM, smooth=50.))
    out.append(ring_mark((0, 0, .0172), Z, .014, NUMBER)); out.append(cyl((0, 0, -.080), (0, 0, -.02), .040, TRIM, sides=16)); return out, {"floor": False, "reach": .10, "rays": 40}

if __name__ == "__main__": kit.main()

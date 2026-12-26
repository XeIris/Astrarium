"""The university, the research town, a school and a clinic: model_sources/campus/build.sh town college [name ...]

Where a wall has its doors, buttresses and gables is read from the tables in sim/expedition/town_college.gd, which the plain
solids are made from too.
"""
import ast, sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_kit import *
from town_kit import _part

GD = (HERE/"../../sim/expedition/town_college.gd").read_text()
def table(name): return ast.literal_eval(re.sub(r"Vector\d|AABB", "", re.search(r"const %s := ([\[{].*?[\]}])\n" % name, GD, re.S).group(1)))

STONE, DRESSED, SHADE = "ashlar:wall#f8e6cb", "ashlar:wall#fff9ee", "ashlar:wall#d6c4a6"
LEAD, OAK, IRON, FLAGS = "enamel#5c6165", "boards#6b4d33", "enamel#"+DARK_, "ashlar#b9ae98"
BRICKS, GOLDEN = "brick#a56f56", "steel#c8a254"

# ---- shapes that the kit has not

def prism(poly, a, b, mat, axis="x", smooth=40.):
    """A flat shape drawn out from a to b: `poly` is (z, y) for x, (x, y) for z and (x, z) for y."""
    at = {"x": lambda p, t: (t, p[1], p[0]), "z": lambda p, t: (p[0], p[1], t), "y": lambda p, t: (p[0], t, p[1])}[axis]
    lo, hi = [at(p, a) for p in poly], [at(p, b) for p in poly]; n = len(poly)
    p = _part([lo, hi[::-1]]+[[lo[i], hi[i], hi[(i+1) % n], lo[(i+1) % n]] for i in range(n)], mat, None, smooth)
    bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces); return p

def beam(a, b, wide, high, mat):
    """A square bar whose underside runs from a to b."""
    a, b = Vector(a), Vector(b); d = (b-a).normalized(); s = d.cross(Y if abs(d.y) < .98 else Z).normalized(); u = s.cross(d)
    c = [[p+s*wide/2*i+u*high*j for i, j in ((-1, 0), (1, 0), (1, 1), (-1, 1))] for p in (a, b)]
    p = _part([c[0], c[1][::-1]]+[[c[0][i], c[1][i], c[1][(i+1) % 4], c[0][(i+1) % 4]] for i in range(4)], mat, d)
    bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces); return p

def block(x0, x1, y0, y1, z0, z1, mat, bevel=0.): return box((x1-x0, y1-y0, z1-z0), ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2), mat, bevel=bevel, segments=1)

def face(x0, x1, y0, y1, z, mat, grain=None): return _part([[(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]], mat, grain)

def floor_(x0, x1, z0, z1, y, mat): return _part([[(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)]], mat)

def disc(x, y, z, r0, r1, n, mat):
    """A flat ring, or a disc if r0 is 0, that looks along +z."""
    at = lambda r, k: (x+r*math.cos(math.tau*k/n), y+r*math.sin(math.tau*k/n), z)
    return _part([[at(r0, k), at(r1, k), at(r1, k+1), at(r0, k+1)] if r0 else [(x, y, z), at(r1, k), at(r1, k+1)] for k in range(n)], mat)

def round_floor(x, y, z, r0, r1, n, mat): return disc(0, 0, 0, r0, r1, n, mat).turn(-90, X).move(x, y, z)

def wall_(x0, x1, y0, y1, z, mat, edge=1.2):
    """A plain wall with corners a little within its edges, so that what shades those does not darken all of it."""
    cut_ = lambda a, b: [a, a+edge, b-edge, b] if b-a > 3*edge else [a, b]; xs, ys = cut_(x0, x1), cut_(y0, y1)
    return _part([[(a, c, z), (b, c, z), (b, d, z), (a, d, z)] for a, b in zip(xs, xs[1:]) for c, d in zip(ys, ys[1:])], mat)

def head(u): return .86*max(1-u**2.6, 0.)**.55+.14*(1-u)
def tudor(x0, x1, y0, y1, rise=None, steps=8):
    """An opening under a four-centred arch, by the same curve as TownCollege._head."""
    half, cx = (x1-x0)/2, (x0+x1)/2; rise = rise or half*.62
    return [(x0, y0), (x1, y0)]+[(cx+half*math.cos(math.pi*i/steps), y1-rise+rise*head(abs(math.cos(math.pi*i/steps)))) for i in range(steps+1)]

def under(line): return line[1:]+line[:1]       # An opening's jambs and head, without its sill.
def loft(a, za, b, zb, mat, smooth=40.):
    """The strip between two such lines, seen from within the opening: a splay, a soffit or a step."""
    return _part([[(*a[i], za), (*a[i+1], za), (*b[i+1], zb), (*b[i], zb)] for i in range(len(a)-1)], mat, None, smooth)
def cut(outline, holes, mat, z=0., deep=0., reveal=None):
    """sheet(), with the sides of its openings `deep` in."""
    return sheet(outline, holes, mat, z, 0)+([loft(h+h[:1], z, h+h[:1], z-deep, reveal or mat) for h in holes] if deep else [])
def notched(x0, x1, y0, y1, hole):
    """A wall's outline with an opening that goes down to its foot."""
    return [(x0, y0), hole[0]]+hole[2:][::-1]+[hole[1], (x1, y0), (x1, y1), (x0, y1)]

def both(make, *full, **light):
    """What make() gives, once for each of the two models."""
    return fine(make(*full))+coarse(make(**light))

def crenels(x0, x1, y, z, deep, mat, n, high=.75, gap=.42):
    """A battlement along x: a low wall, and merlons with weathered tops."""
    w = (x1-x0)/(n+(n-1)*gap); out = [block(x0, x1, y, y+.45, z-deep, z, mat)]
    for i in range(n):
        a = x0+i*w*(1+gap); out += [block(a, a+w, y+.45, y+.45+high, z-deep, z, mat)]+fine(prism([(-deep-.05, 0), (.05, 0), (.05, .07), (-deep/2, .20), (-deep-.05, .07)], a-.04, a+w+.04, DRESSED).move(0, y+.45+high, z))
    return out

# ---- a college's stonework

SPLAY = .17
def surround(hole): x0, x1, y0, y1 = hole; return rect(x0-SPLAY, x1+SPLAY, y0-.12, y1+SPLAY)

def mullioned(wall, at=None, hole=None, lights=2, rows=2, lead=0, hood=True, mat=DRESSED, kind=None, arched=True, drops=True):
    """A stone window: a dressed frame let into the wall and splayed to the glass, mullions and a transom, the upper lights arched."""
    x0, x1, y0, y1 = hole or wall.window(*at); a, b = surround((x0, x1, y0, y1)), rect(x0, x1, y0, y1); c = rect(x0-.06, x1+.06, y0-.04, y1+.06); Q = range(4)
    out = [_part([[(*a[i], .02), (*a[(i+1) % 4], .02), (*c[(i+1) % 4], .02), (*c[i], .02)] for i in Q]+[[(*c[i], .02), (*c[(i+1) % 4], .02), (*b[(i+1) % 4], -.14), (*b[i], -.14)] for i in Q], mat)]
    if drops: out += fine(_part([[(*a[(i+1) % 4], .02), (*a[i], .02), (*a[i], 0), (*a[(i+1) % 4], 0)] for i in Q], mat))
    m, w, h = .10, (x1-x0-.10*(lights-1))/lights, (y1-y0-.10*(rows-1))/rows; lit = []
    for i in range(lights):
        for j in range(rows):
            p, q = x0+i*(w+m), y0+j*(h+m); up = q+h; top = arched and j == rows-1
            lit.append(tudor(p+.03, p+w-.03, q+.03, up-.05, min(w*.42, .5), 4) if top else rect(p+.03, p+w-.03, q+.03, up-.03))
    out += fine(cut(b, lit, mat, -.09, .05 if drops else 0))
    out += coarse([face(x0+i*(w+m)-m, x0+i*(w+m), y0, y1, -.10, mat) for i in range(1, lights)]+[face(x0, x1, y0+j*(h+m)-m, y0+j*(h+m), -.10, mat) for j in range(1, rows)])
    for i in range(lights if lead else 0):
        p = x0+i*(w+m); lines = [[(p, y, -.150), (p+w, y, -.150), (p+w, y+.012, -.150), (p, y+.012, -.150)] for y in [y0+(y1-y0)*(k+.5)/lead for k in range(lead)]]
        out += fine(_part(lines+[[(x, y0, -.151), (x+.012, y0, -.151), (x+.012, y1, -.151), (x, y1, -.151)] for x in (p+w*.33, p+w*.67)], "enamel#33383a"))
    out += [pane(b, wall, -.16, kind)]
    if hood:
        l, r, y = x0-SPLAY-.05, x1+SPLAY+.05, y1+SPLAY
        out += fine([mould([(0, 0), (.09, .03), (0, .12)], l, r, y, 0, mat)]+[_part([[(a, y-.4, .07), (b, y-.4, .07), (b, y+.03, .07), (a, y+.03, .07)], [(a, y-.4, 0), (a, y-.4, .07), (a, y+.03, .07), (a, y+.03, 0)], [(b, y-.4, .07), (b, y-.4, 0), (b, y+.03, 0), (b, y+.03, .07)]], mat) for a, b in (((l, l+.09), (r-.09, r)) if drops else ())])
    return out

def staircase(x, emblem, sill_=.51, steps_=3, wall=None):
    """The door of a staircase: an oak door in a moulded arch, a hood over it, a lantern, and steps that feet have hollowed."""
    a = tudor(-.86, .86, sill_, 3.12, .62); b = tudor(-.62, .62, sill_, 2.95, .55); r = rect(-1.02, 1.02, sill_, 3.55)
    out = []
    out += [_part([[(p[0], p[1], .05) for p in f] for f in _cells(notched(-1.02, 1.02, sill_, 3.55, a))], DRESSED), loft(under(a), .05, under(b), -.16, DRESSED), loft(under(b), -.16, under(b), -.32, SHADE)]
    out += fine(_part([[(1.02, sill_, .05), (1.02, sill_, 0), (1.02, 3.55, 0), (1.02, 3.55, .05)], [(-1.02, sill_, 0), (-1.02, sill_, .05), (-1.02, 3.55, .05), (-1.02, 3.55, 0)]], DRESSED))
    out += [mould([(0, 0), (.09, .03), (.09, .09), (0, .20)], -1.10, 1.10, 3.52, .02, DRESSED)]+fine([block(s*1.06-.06, s*1.06+.06, 3.05, 3.54, 0, .12, DRESSED) for s in (-1, 1)])
    leaf = _part([[(p[0], p[1], -.30) for p in f] for f in _cells(b)], OAK, Y); out += [leaf]
    out += fine([block(-.60, .60, y, y+.07, -.305, -.285, IRON) for y in (sill_+.35, sill_+1.75)]+[lathe([(.05, 0), (.07, .01), (.05, .02)], IRON, 10).turn(90, X).move(.36, sill_+1.05, -.29)])
    out += fine([block(x_-.012, x_+.012, sill_+.03, sill_+2.2, -.302, -.292, "boards#4c3622") for x_ in (-.31, 0, .31)])
    for i in range(steps_+3):
        t = sill_-.17*i; d = .05+.36+.32*i
        if t < -.25: break
        out += fine(prism([(-1.05, t-.5), (1.05, t-.5), (1.05, t), (.55, t), (.20, t-.022), (-.20, t-.022), (-.55, t), (-1.05, t)], -.32 if i == 0 else .05, d, "ashlar#b6aa92", "z", 25.))+coarse(block(-1.05, 1.05, t-.5, t, -.32 if i == 0 else .05, d, "ashlar#b6aa92"))
    out += moved(_hanging(0, 2.86, .30, .9), 1.42)+fine([block(1.37, 1.47, 2.80, 3.05, 0, .03, IRON), beam((1.42, 2.95, .02), (1.42, 2.86, .30), .03, .03, IRON)])
    out += fine([block(-1.62, -1.22, 2.16, 2.56, .0, .03, "joinery#23303a"), sign(emblem, -1.60, -1.24, 2.18, 2.54, .036, "joinery#23303a")])
    return moved(flat(out), x)

def _cells(outline):
    """A flat shape as triangles, for what sheet() would give a hole."""
    line = [Vector((x, y, 0.)) for x, y in outline]; out = []
    for a, b, c in tessellate_polygon([line]):
        p, q, r = line[a], line[b], line[c]
        if abs((q-p).cross(r-p).z) < 1e-7: continue
        out.append([(v.x, v.y) for v in ((p, q, r) if (q-p).cross(r-p).z > 0 else (p, r, q))])
    return out

def buttress(x, deep=.5, first=4.2, second=8.3, wide=.7, mat=STONE):
    """Two set-offs, each with a sloped top."""
    k = deep*.56; out = [prism([(-.02, -1.5), (deep, -1.5), (deep, first), (k, first+.5), (k, second), (-.02, second+.7)], x-wide/2, x+wide/2, mat)]
    return out+fine([prism([(-.02, first-.02), (deep+.05, first-.02), (deep+.05, first+.05), (k, first+.60), (-.02, first+.60)], x-wide/2-.04, x+wide/2+.04, DRESSED), prism([(0, second), (k+.05, second), (k+.05, second+.06), (0, second+.80)], x-wide/2-.04, x+wide/2+.04, DRESSED), block(x-wide/2-.06, x+wide/2+.06, -1.5, .62, -.02, deep+.06, DRESSED)])

def pipe(x, y0, y1, z=.11):
    """A downpipe of cast lead under its box."""
    c = cyl((x, y0, z), (x, y1, z), .055, LEAD, sides=6, bevel=0); return fine([c, prism([(-.10, 0), (.10, 0), (.17, .22), (.17, .34), (-.17, .34), (-.17, .22)], z-.10, z+.09, LEAD, "z").move(x, y1, 0)]+[block(x-.09, x+.09, y0+(y1-y0)*k, y0+(y1-y0)*k+.05, 0, z+.03, LEAD) for k in (.10, .52, .93)])

def flues(y0, y1, n, z=0.):
    """Tall brick chimneys, eight-sided, that stand together on one foot."""
    out = [block(-.32*n, .32*n, y0, y0+1.5, z-.42, z+.42, BRICKS), block(-.32*n-.06, .32*n+.06, y0+1.5, y0+1.62, z-.48, z+.48, "ashlar#b7a98c")]
    for i in range(n):
        x = (i-(n-1)/2)*.62; t = lathe([(.27, y0+1.6), (.27, y1-.42), (.36, y1-.30), (.36, y1-.08), (.16, y1)], BRICKS, 8).move(x, 0, z); t.mid = lathe([(.29, y0+1.6), (.29, y1), (0, y1)], BRICKS, 4).turn(45).move(x, 0, z); out.append(t)
        out += fine(lathe([(.14, y1-.05), (.11, y1+.38), (.15, y1+.42), (0, y1+.36)], "render#b0603c", 6).move(x, 0, z))
    return out

def breast(x):
    """An outside chimney: a stone breast against the wall, shouldered in under the eaves, with its flues over them."""
    out = [prism([(-1.3, -1.5), (1.3, -1.5), (1.3, 6.9), (.85, 8.1), (.85, 9.9), (-.85, 9.9), (-.85, 8.1), (-1.3, 6.9)], 0, .5, STONE, "z")]
    out += fine([beam((s*1.34, 6.86, .27), (s*.86, 8.12, .27), .56, .09, DRESSED) for s in (1, -1)]+[block(-1.36, 1.36, -1.5, .62, 0, .56, DRESSED)])+[block(-.85, .85, 9.9, 11.4, -.5, .5, STONE)]
    return moved(out+[p.move(0, 0, -.02) for p in flat(flues(11.3, 17.0, 3))], x)

def gablet(x):
    """A gabled dormer that stands on the wall's own face, cut through the parapet."""
    w = Wall("COLLEGE", 3.); hole = w.window(0, 2); y0, y1, top, back = 10., 12.75, 14.45, 1.02
    out = sheet([(-1.5, y0), (1.5, y0), (1.5, y1), (0, top), (-1.5, y1)], [surround(hole)], STONE, 0, 0)+mullioned(w, hole=hole)
    for s in (-1, 1):
        cheek = [(s*1.5, y0+.2, 0), (s*1.5, y1, 0), (s*1.5, y1, -(y1-y0-.2)*back-.3)]; out += [_part([cheek if s < 0 else cheek[::-1]], STONE)]
        out += slope((s*1.6, y1-.10, -.2), (s*1.6, y1-.10, -(y1-.3-y0)*back-.35), (0, top-.10, -(top-.3-y0)*back-.35), (0, top-.10, -.2), "slate", .06)[:1]
        out += [beam((s*1.72, y1-.18, -.10), (0, top+.10, -.10), .34, .16, DRESSED)]+fine(block(s*1.62-.17, s*1.62+.17, y1-.42, y1-.08, -.28, .10, DRESSED))
    out += fine([lathe([(.12, 0), (.07, .20), (.12, .36), (0, .72)], DRESSED, 6).move(0, top+.18, -.10), prism([(-1.5+.02, 0), (1.5-.02, 0), (1.42, .02)], 0, .01, DRESSED, "z").move(0, 9.9, -.02)])
    return moved(out, x)

def creeper(x0, x1, top, holes, seed=0):
    """What climbs a wall: a skin of leaves with a ragged edge that keeps off the windows."""
    r = random.Random(seed); C = .62; n, m = int((x1-x0)/C)+1, int(top/C)+1; faces = []; at = {}
    wave = [r.uniform(.55, 1.) for _ in range(n+2)]; wave = [(wave[max(i-1, 0)]+wave[i]+wave[min(i+1, n+1)])/3 for i in range(n+2)]
    def on(i, j):
        if not (0 <= i < n and 0 <= j < m): return False
        x, y = x0+(i+.5)*C, (j+.5)*C; e = min(i, n-1-i)/max(n/2, 1)
        if y > top*wave[i]*(.45+.75*min(e*1.6, 1.)): return False
        if y > 1.2 and (i*7+j*13+seed) % 11 == 0: return False
        return not any(a[0][0]-.12 < x < a[1][0]+.12 and a[0][1]-.05 < y < a[2][1]+.10 for a in holes)
    def p(i, j):
        if (i, j) not in at:
            rim = not all(on(a, b) for a in (i-1, i) for b in (j-1, j)); w = random.Random(seed*991+i*37+j*7919); y = max(j*C+w.uniform(-.2, .2), -.5 if j == 0 else 0.)
            # It lies on the plinth low down.
            at[i, j] = (x0+i*C+w.uniform(-.2, .2), y, (.12 if y < .8 else .02)+(0. if rim else w.uniform(.04, .11)))
        return at[i, j]
    for i in range(n):
        for j in range(m):
            if on(i, j): faces.append([p(i, j), p(i+1, j), p(i+1, j+1)]); faces.append([p(i, j), p(i+1, j+1), p(i, j+1)])
    # Loose sprays, most of them along its edge, some turned red.
    kinds = ["leaves#4a6630", "leaves#5f7a3a", "leaves#74843c", "leaves#8a5a34"]; sprays = {k: [] for k in kinds}
    def spray(x, y, z, big):
        s, a = r.uniform(.10, .19)*big, r.uniform(0, math.tau); c_, s_ = s*math.cos(a), s*math.sin(a); k = kinds[3] if w_(x, y, seed)+y*.13 > 1.45 else r.choice(kinds[:3]); z = min(z, .19)
        sprays[k].append([(x+c_, y+s_, z), (x-s_*.8, y+c_*.8, z+.045), (x-c_*.7, y-s_*.7, z+.02), (x+s_*.8, y-c_*.8, z-.01)])
    for f in faces:
        edge = [(a, b) for a, b in zip(f, f[1:]+f[:1]) if min(a[2], b[2]) < .035 or min(a[2], b[2]) < .125 and max(a[1], b[1]) < .8]
        for a, b in edge:
            for _ in range(1): u = r.random(); spray(a[0]*(1-u)+b[0]*u+r.uniform(-.10, .10), max(a[1]*(1-u)+b[1]*u+r.uniform(-.10, .10), .1), a[2]*(1-u)+b[2]*u+.02, 1.)
        if r.random() < .30: a, b = r.random(), r.random(); spray(*[f[0][i]*(1-a)+f[1][i]*a*(1-b)+f[2][i]*a*b+(.04 if i == 2 else 0) for i in range(3)], 1.2)
    return [_part(faces, "leaves#4f6b34", None, 180.)]+fine([_part(f, k, None, 60.) for k, f in sprays.items() if f])

def w_(x, y, seed): return random.Random(int(x*13)*7919+int(y*13)*104729+seed).uniform(-1, 1)

EMBLEMS_ = ["star", "moon", "leaf", "book", "flower", "note", "cup", "wheel"]

def college_range(row, k, green):
    """One wall of a college from its plinth to its parapet, in its own metres."""
    doors, breasts, butts, gables = row[4:8]; W = row[3]; w = Wall("COLLEGE", W); x = lambda i: -W/2+w.bay*(i+.5); out = []; holes = [[], []]; court = bool(doors)
    for j in (0, 1):
        for i in range(w.bays):
            if i in breasts or j == 0 and i in doors: continue
            out += mullioned(w, (i, j), lead=6 if j == 0 and k in (0, 1, 5, 6, 9) else 0, drops=k not in (2, 3, 4)); holes[j].append(surround(w.window(i, j)))
    for n, i in enumerate(doors): out += staircase(x(i), EMBLEMS_[(k*3+n) % 8]); holes[0].append(rect(x(i)-1.02, x(i)+1.02, .51, 3.55))
    out += sheet(rect(-W/2, W/2, 0, 4.9), holes[0], STONE, 0, 0)+sheet(rect(-W/2, W/2, 4.9, 10.), holes[1], STONE, 0, 0)
    ends = [-W/2]+[e for i in doors for e in (x(i)-1.05, x(i)+1.05)]+[W/2]
    for a, b in zip(ends[::2], ends[1::2]): out.append(mould([(.09, -1.5), (.09, .56), (.03, .68), (0, .70)], a, b, 0, 0, DRESSED))
    out += [mould(scaled(STRING, 1.25), -W/2, W/2, y, 0, DRESSED) for y in (4.82, 9.78)]
    ends = [-W/2]+[e for i in gables for e in (x(i)-1.5, x(i)+1.5)]+[W/2]
    for a, b in zip(ends[::2], ends[1::2]): out += [face(a, b, 10., 10.42, 0, STONE), prism([(-.40, 0), (.08, 0), (.08, .07), (-.16, .16), (-.40, .07)], a, b, DRESSED).move(0, 10.40, 0)]
    out += [buttress(-W/2+w.bay*i) for i in butts]+[breast(x(i)) for i in breasts]+[gablet(x(i)) for i in gables]
    pipes = [i for i in range(2, w.bays-1, 5) if i not in butts and i-1 not in breasts and i not in breasts and i not in doors and i-1 not in doors and k not in (2, 3, 4, 9)]
    out += [pipe(-W/2+w.bay*i, .1, 9.7) for i in pipes]
    for n, (_, a, b, top) in enumerate([g for g in green if g[0] == k]): out += creeper(a, b, top, holes[0]+holes[1], k*17+n)
    return moved(out, row[0], 0, row[1], row[2])

def college_end(row):
    w = Wall("COLLEGE", 12.5); out = []; holes = [[], []]
    for i, j in w.windows(2): out += mullioned(w, (i, j), lead=7 if j == 0 else 0); holes[j].append(surround(w.window(i, j)))
    out += sheet(rect(-6.25, 6.25, 0, 4.9), holes[0], STONE, 0, 0)+sheet(rect(-6.25, 6.25, 4.9, 10.), holes[1], STONE, 0, 0)
    up = Wall("COLLEGE", 3.9); hole = up.window(0, 2); out += sheet([(-6.25, 10.), (6.25, 10.), (0, 16.6)], [surround(hole)], STONE, 0, 0)+mullioned(up, hole=hole, lights=3)
    out += [mould([(.09, -1.5), (.09, .56), (.03, .68), (0, .70)], -6.25, 6.25, 0, 0, DRESSED)]+[mould(scaled(STRING, 1.25), -6.25, 6.25, y, 0, DRESSED) for y in (4.82, 9.78)]
    for s in (-1, 1): out += buttress(s*5.9, second=6.)+[beam((s*6.5, 9.86, -.20), (0, 16.72, -.20), .50, .20, DRESSED), block(s*6.3-.28, s*6.3+.28, 9.55, 10.15, -.48, .10, DRESSED)]
    out += [lathe([(.20, 0), (.20, .22), (.10, .30), (.17, .48), (.17, .60), (0, 1.15)], DRESSED, 8).move(0, 16.75, -.2)]
    out += fine([lathe([(.34, 0), (.52, 0), (.52, .06), (.40, .10), (.34, .05)], DRESSED, 14).turn(90, X).move(0, 14.3, 0), disc(0, 14.3, .01, 0, .36, 14, "enamel#23292c")]+[beam((-.36*math.cos(t), 14.3-.36*math.sin(t), .03), (.36*math.cos(t), 14.3+.36*math.sin(t), .03), .05, .03, DRESSED) for t in (.785, 2.356)])
    return moved(out, row[0], 0, row[1], row[2])

def gate():
    """The gate tower: a moulded arch, a vaulted way through it, an oriel, a battlement, and turrets under caps of lead."""
    TOP, D = 20.4, 13.5; out = []; big = tudor(-2.55, 2.55, -1.5, 5.62, 2.36, 12); arch_ = tudor(-2.2, 2.2, -1.5, 5.3, 2.1, 12); way = tudor(-2.6, 2.6, -1.5, 5.5, 2.3, 12); mid_ = tudor(-2.38, 2.38, -1.5, 5.46, 2.23, 12)
    great = Wall("own", 3.4, "library", cell=(3.4, 3.2), foot=13.2, on=(0, 1, 0, 1)); hole = (-1.7, 1.7, 13.2, 16.4)
    for back in (0, 1):
        f = sheet(notched(-5, 5, -1.5, 12.3, big), [], STONE)+sheet(rect(-5, 5, 12.3, TOP), [surround(hole)], STONE, 0, 0)+mullioned(great, hole=hole, lights=4, rows=2)
        f += [loft(under(big), 0, under(mid_), -.16, DRESSED), loft(under(mid_), -.16, under(mid_), -.30, DRESSED), loft(under(mid_), -.30, under(arch_), -.42, DRESSED), loft(under(arch_), -.42, under(arch_), -.9, DRESSED), loft(under(arch_), -.9, under(way), -.9, STONE)]
        f += [mould(scaled(STRING, 1.5), -5, 5, y, 0, DRESSED) for y in (5.95, 12.25, 19.55)]
        # The square label over the arch, and what is carved between them.
        f += [block(s*2.98-.09, s*2.98+.09, 3.2, 5.95, 0, .10, DRESSED) for s in (-1, 1)]
        f += fine([_shield(s*2.38, 5.10, .34) for s in (-1, 1)])
        f += crenels(-4.9, 4.9, TOP, 0, .45, STONE, 5)
        out += moved(f, 0, 0, -D*back, 180*back)
    # The way through: walls, a pointed vault on ribs, a lodge with its window, and boards of notices.
    lodge = Wall("own", 1.5, "lobby", cell=(1.5, 1.5), foot=1.2, on=(0, 1, 0, 1)); long = D-1.8; lit = (2.2, 3.7, 1.2, 2.7)
    door_ = tudor(-.55, .55, .08, 2.35, .45); right = sheet(rect(-long/2, long/2, -1.5, 3.2), [door_, surround(lit)], STONE, 0, 0)+[loft(door_+door_[:1], 0, door_+door_[:1], -.22, STONE)]+moved(mullioned(lodge, hole=(-.75, .75, 1.2, 2.7), lights=2, rows=1), 2.95)+[_part([[(p[0], p[1], -.2) for p in f] for f in _cells(door_)], OAK, Y)]
    right += fine([block(-.50, .50, y, y+.06, -.2, -.185, IRON) for y in (.5, 1.8)]+[lathe([(.05, 0), (.07, .01), (.05, .02)], IRON, 10).turn(90, X).move(-.34, 1.1, -.19), sign("Reception", 2.10, 3.80, 3.0, 3.17, .03, "joinery#23303a")])
    left = [face(-long/2, long/2, -1.5, 3.2, 0, STONE)]
    for a, wide in ((-2.4, 1.7), (.6, 2.3)):
        left += [block(a, a+wide, 1.05, 2.25, .0, .05, "joinery#3d4a3a", bevel=.01)]; r = random.Random(a)
        left += fine([block(a+.12+i*.36, a+.12+i*.36+r.uniform(.2, .3), 1.75-.55*j-r.uniform(0, .05), 1.75-.55*j+r.uniform(.27, .38), .05, .054+.002*i, r.choice(["render#efe9da", "render#e9d9a8", "render#c9d8dc", "render#e3b9a4"])) for i in range(int((wide-.2)/.36)) for j in (0, 1)])
    out += moved(right, 2.6, 0, -D/2, -90)+moved(left, -2.6, 0, -D/2, 90)
    vault = under(way)[1:-1]; out += [loft(vault, -.9, vault, -D+.9, SHADE, 60.)]
    rib = under(tudor(-2.44, 2.44, -1.5, 5.32, 2.12, 12)); wall_ = under(way)
    for i in range(5):
        z = -1.0-i*(D-2.3)/4; out += [loft(rib, z, rib, z-.3, DRESSED)]+[loft(wall_, z, rib, z, DRESSED), loft(rib, z-.3, wall_, z-.3, DRESSED)]
    out += [floor_(-1.9, 1.9, -D, 0, .03, "setts#8d877b")]+[floor_(s*2.25-.35, s*2.25+.35, -D, 0, .034, FLAGS) for s in (-1, 1)]
    # Its oak leaves stand open against the walls, and the lamp hangs in the middle.
    for s in (-1, 1):
        leaf = [block(0, 2.15, .08, 3.25, -.04, .04, OAK)]+fine([block(0, 2.15, y, y+.16, .04, .075, "boards#5a3f29") for y in (.12, 1.6, 3.05)]+[block(.04, 1.7, y+.05, y+.11, .075, .087, IRON) for y in (.12, 3.05)])
        leaf[0].grain = Y; leaf += fine([lathe([(.028, 0), (.028, .008), (0, .03)], IRON, 6).turn(90, X).move(.14+.27*i, y, .04) for i in range(8) for y in (.9, 2.35)])
        out += moved(leaf, s*2.52, 0, -1.42, 90 if s < 0 else -90) if s < 0 else moved(leaf, s*2.52, 0, -3.57, -90)
    out += [cyl((0, 4.45, -D/2), (0, 5.45, -D/2), .015, IRON, sides=6, bevel=0)]+_hanging(0, 4.45, -D/2, 1.5)
    # Over the roofs: the sides, a deck of lead, turrets.
    for s in (-1, 1):
        w = Wall("COLLEGE", 2.); h = (-.4, .4, 17.2+.35, 19.2-.35); side = sheet(rect(-6.75, 6.75, 9, TOP), [surround(h)], STONE, 0, 0)+mullioned(w, hole=h, lights=2, rows=1)+crenels(-6.6, 6.6, TOP, 0, .45, STONE, 6)+[mould(scaled(STRING, 1.5), -6.75, 6.75, 19.55, 0, DRESSED)]
        out += moved(side, s*5, 0, -D/2, s*90)
        out += moved(_turret(1.2, 23.5, (6.02, 12.32, 19.62, 22.6)), s*4.6, 0, -.72)
    out += moved(_turret(1.15, 25.5, (12.32, 19.62, 24.6)), -4.7, 0, -13.1)
    out += [floor_(-5, 5, -D, 0, TOP+.05, LEAD), cyl((1.2, TOP, -8), (1.2, 29.5, -8), .06, "joinery#e6e1d6", .035, sides=8, bevel=0), _flag(1.24, 27.4, -8)]
    out += moved(_oriel(), 0, 0, 0)
    return out

def _flag(x, y, z):
    """The college's flag, half filled by the wind."""
    n = 8; line = [(x+.3*i, y-.10*(i/n)**2, z+.16*math.sin(i*1.1)*(i/n+.2)) for i in range(n+1)]; faces = []
    for a, b in zip(line, line[1:]): q = [a, b, (b[0], b[1]+1.5, b[2]), (a[0], a[1]+1.5, a[2])]; faces += [q, [(p[0], p[1], p[2]-.004) for p in q[::-1]]]
    return _part(faces, "render#31507a", None, 60.)

def _shield(x, y, r):
    line = [(-r, r), (-r, -.1*r), (-.75*r, -.65*r), (0, -1.2*r), (.75*r, -.65*r), (r, -.1*r), (r, r)]
    star = [((.62 if i % 2 == 0 else .26)*r*math.sin(i*math.pi/5), (.62 if i % 2 == 0 else .26)*r*math.cos(i*math.pi/5)) for i in range(10)][::-1]
    return [slab(line, .07, DRESSED, bevel=.012, segments=1, plane="xy").move(x, y, .03), slab(star, .03, GOLDEN, bevel=0, plane="xy").move(x, y-.02, .075)]

def _hanging(x, y, z, k=1.):
    """A six-sided lantern hanging from y."""
    r = .16*k; h = .42*k; glow = lathe([(0, 0), (r*.80, 0), (r*.95, h), (0, h)], "lamp", 6); glow.mid = lathe([(0, 0), (r*.80, 0), (r*.95, h)], "lamp", 4)
    cap = lathe([(r*1.15, 0), (r*.4, .12*k), (.02, .16*k), (0, .16*k)], IRON, 6); cap.mid = lathe([(r*1.15, 0), (0, .16*k)], IRON, 4)
    return [glow.move(x, y-h-.10*k, z), cap.move(x, y-.10*k, z)]+fine([lathe([(0, -.06*k), (.02, -.05*k), (r*.5, -.02*k), (r*.86, 0), (r*.86, .02)], IRON, 6).move(x, y-h-.10*k, z)]+[cyl((x+r*.83*math.cos(t), y-h-.10*k, z+r*.83*math.sin(t)), (x+r*.98*math.cos(t), y-.10*k, z+r*.98*math.sin(t)), .010*k, IRON, sides=4, bevel=0) for t in [math.pi*i/3 for i in range(6)]])

def _turret(r, top, rings):
    """Eight sides of stone, bound by the tower's own courses, under a cap of lead with a gilded ball."""
    out = [lathe([(r+.10, -1.5), (r+.10, .6), (r, .8), (r, top), (0, top)], STONE, 8)]+[lathe([(r, y-.10), (r+.09, y-.04), (r+.09, y+.05), (r, y+.12)], DRESSED, 8) for y in rings]
    out += [lathe([(r, top-.05), (r+.16, top-.05), (r+.20, top+.10), (r*.80, top+.55), (r*.62, top+1.2), (r*.30, top+2.0), (.09, top+2.9), (.05, top+3.1)], LEAD, 8)]
    out += fine([lathe([(0, 0), (.13, .06), (.17, .17), (.13, .28), (0, .34)], GOLDEN, 10).move(0, top+3.05, 0), cyl((0, top+3.3, 0), (0, top+4.1, 0), .018, IRON, sides=6, bevel=0)])
    for y in [y for y in (4., 8.6, 14.6, 21.2) if y < top-1.5]: out += fine([block(-.10, .10, y-.5, y+.5, r*.924-.02, r*.924+.004, "enamel#1f2426"), ring(-.19, .19, y-.60, y+.60, r*.924+.012, .10, DRESSED)])
    return out

def _oriel():
    """A bay window of stone carried out over the arch on a moulded corbel."""
    plan = [(-1.9, 0), (-1.35, .85), (1.35, .85), (1.9, 0)]; out = []; Y0, Y1 = 6.35, 12.2
    lofts = [(.30, 5.62), (.52, 5.80), (.60, 5.95), (.82, 6.15), (1.04, 6.25), (1.04, Y0)]
    for (a, y), (b, v) in zip(lofts, lofts[1:]): out.append(_part([[(p[0]*a, y, p[1]*a), (q[0]*a, y, q[1]*a), (q[0]*b, v, q[1]*b), (p[0]*b, v, p[1]*b)] for p, q in zip(plan, plan[1:])], DRESSED))
    for n, (p, q) in enumerate(zip(plan, plan[1:])):
        wide = math.dist(p, q); w = Wall("own", wide, "library", cell=(wide, 1.7), foot=7.4, on=(0, 1, 0, 1)); half = wide/2-(.17 if n == 1 else .20); f = []; holes = []
        for y in (7.4, 9.6): h = (-half+.02, half-.02, y, y+1.6); holes.append(rect(h[0]-.10, h[1]+.10, h[2]-.12, h[3]+.12)); f += _light_window(w, h, 4 if n == 1 else 1)
        f += sheet(rect(-wide/2, wide/2, Y0, Y1), holes, DRESSED, 0, 0)+[mould(scaled(STRING, 1.), -wide/2, wide/2, y, 0, DRESSED) for y in (6.95, 9.22, 11.45)]
        f += [block(-wide/2+(wide-.42)*i/(3 if n == 1 else 1), -wide/2+(wide-.42)*i/(3 if n == 1 else 1)+.42, Y1+.22, Y1+.60, -.16, .02, DRESSED) for i in range(4 if n == 1 else 2)]+[block(-wide/2, wide/2, Y1, Y1+.24, -.16, .04, DRESSED)]
        if n == 1: f += fine(_shield(0, 6.66, .24))
        out += moved(f, (p[0]+q[0])/2, 0, (p[1]+q[1])/2, math.degrees(math.atan2(-(q[1]-p[1]), q[0]-p[0])))
    return out+[_part([[(p[0], Y1+.2, p[1]), (q[0], Y1+.2, q[1]), (0, Y1+.75, 0)] for p, q in zip(plan, plan[1:])], LEAD)]

def _light_window(wall, hole, lights):
    """A row of arched lights, close together."""
    x0, x1, y0, y1 = hole; w = (x1-x0)/lights; b = rect(x0-.10, x1+.10, y0-.12, y1+.12)
    lit = [tudor(x0+w*i+.05, x0+w*(i+1)-.05, y0, y1-.05, w*.4, 6) for i in range(lights)]
    return fine(cut(b, lit, DRESSED, -.06, .10))+coarse(sheet(b, [rect(x0+w*i+.06, x0+w*(i+1)-.06, y0, y1-.06) for i in range(lights)], DRESSED, -.06, 0))+[pane(rect(x0, x1, y0, y1), wall, -.15)]

def cloister():
    """Thirteen bays of tracery between buttresses, a lean-to roof on timbers, and flags underfoot."""
    ways = table("QUAD_WAYS"); out = []
    for i in range(13):
        open_ = i in ways; foot = -1.5 if open_ else .5; f = []
        for hole, keep in ((tudor(-2.2, 2.2, foot, 4.05, 1.55, 10), fine), (tudor(-2.2, 2.2, foot, 4.05, 1.55, 6), coarse)):
            def side(z, flip):
                s = sheet(notched(-3, 3, -1.5, 5., hole), [], STONE) if open_ else sheet(rect(-3, 3, -1.5, 5.), [hole], STONE, 0, 0)
                return moved(s, 0, 0, z, 180 if flip else 0)
            f += keep(side(0, False)+side(-.45, True)+[loft(hole+hole[:1] if not open_ else under(hole), 0, hole+hole[:1] if not open_ else under(hole), -.45, DRESSED)])
        if not open_:
            whole = tudor(-2.2, 2.2, .5, 4.05, 1.55, 10); w = 4.4/3; eye = lambda x, y, r: [(x+r*math.cos(math.tau*k/10), y+r*math.sin(math.tau*k/10)) for k in range(10)]
            lit = [tudor(-2.2+w*k+.07, -2.2+w*(k+1)-.07, .53, 2.92+(.12 if k == 1 else 0), .52, 6) for k in range(3)]+[eye(s*.74, 3.36, .26) for s in (-1, 1)]
            for flip in (0, 1): f += fine(moved(cut(whole, lit, DRESSED, .08, .16 if not flip else 0), 0, 0, -.22, 180*flip))
            f += coarse([block(x-.07, x+.07, .5, 3.7, -.27, -.17, DRESSED) for x in (-w/2, w/2)])
            f += [block(-2.35, 2.35, .47, .56, -.52, .07, DRESSED)]
        f += [prism([(-.40, 0), (.08, 0), (.08, .07), (-.16, .16), (-.40, .07)], -3, 3, DRESSED).move(0, 5., 0), mould(scaled(STRING, 1.), -3, 3, 4.55, 0, DRESSED)]
        f += [beam((x, 4.36, -.45), (x, 4.95, -4.2), .16, .20, "boards#7a5b3e") for x in (-3+.0001, -1, 1)]+[block(x-.13, x+.13, 4.62, 4.98, -4.2, -3.95, DRESSED) for x in (-3+.0001, -1, 1)]
        if i % 2: f += [cyl((0, 4.0, -2.3), (0, 4.8, -2.3), .012, IRON, sides=6, bevel=0)]+_hanging(0, 4.05, -2.3, 1.1)
        out += moved(f, -36+6.*i, 0, -76.8)
        if i: out += moved([prism([(-.02, -1.5), (.40, -1.5), (.40, 2.9), (.22, 3.4), (.22, 4.3), (-.02, 4.75)], -.30, .30, STONE)]+fine([block(-.35, .35, -1.5, .5, -.02, .46, DRESSED), prism([(0, 4.3), (.27, 4.3), (.27, 4.36), (0, 4.82)], -.34, .34, DRESSED), lathe([(.13, 0), (.13, .18), (.06, .24), (.11, .36), (0, .80)], DRESSED, 8).move(0, 5.08, -.1)]), -39+6.*i, 0, -76.8)
    out += slope((-39, 4.75, -77.0), (39, 4.75, -77.0), (39, 5.55, -81), (-39, 5.55, -81), "slate", .05, "boards#8a6a4a")
    return out+[floor_(-39, 39, -81, -76.4, .03, FLAGS), floor_(-39, 39, -77.25, -76.4, .034, "ashlar#8f8673")]

def seat():
    """A long oak seat with a carved back, its front at z = 0."""
    WOOD = "boards#8b7355"; out = [block(-.93, .93, .41, .45, -.54, -.02, WOOD, .008), block(-.93, .93, .86, .95, -.62, -.55, WOOD, .008)]
    out += [block(x-.035, x+.035, -.3, .64, -.10, -.03, WOOD, .006) for x in (-.88, .88)]+[beam((x, -.3, -.52), (x, .93, -.60), .07, .06, WOOD) for x in (-.88, .88)]
    return out+fine([block(x-.04, x+.04, .62, .66, -.60, .0, WOOD, .008) for x in (-.88, .88)]+[beam((-.78+.26*i, .47, -.555), (-.78+.26*i, .87, -.585), .12, .02, WOOD) for i in range(7)]+[block(-.86, .86, .16, .22, -.09, -.04, WOOD)])+coarse(face(-.86, .86, .52, .86, -.57, WOOD))

def lamp_post(high=3.2):
    """An iron lamp on a post."""
    post = lathe([(.13, -.8), (.13, .12), (.09, .22), (.07, .55), (.045, .70), (.035, high-.45), (.06, high-.40), (.03, high-.34), (.03, high-.30)], IRON, 10); post.mid = lathe([(.13, -.5), (.11, .22), (.045, .7), (.035, high-.30)], IRON, 5)
    return [post]+_hanging(0, high+.42, 0, 1.45)+fine([cyl((-.24, high-.62, 0), (.24, high-.62, 0), .012, IRON, sides=6, bevel=0)])

def armillary():
    """The rings of the sky on a stone foot, with the arrow that points to its pole."""
    out = [lathe([(.60, -.5), (.60, .16), (.52, .22), (.34, .30), (.26, .42), (.24, .95), (.36, 1.08), (.36, 1.16), (.10, 1.18)], "ashlar#c9bda4", 8)]; BRONZE = "steel#8f7a4a"
    circle = lambda r, n: [(r*math.cos(math.tau*k/n), 0, r*math.sin(math.tau*k/n)) for k in range(n)]
    for r, tilt, axis in ((.62, 90, X), (.60, 0, X), (.57, 23.4, X)):
        full = sweep(circle(r, 28), [(-.014, -.03), (.014, -.03), (.014, .03), (-.014, .03)], BRONZE, True); full.mid = sweep(circle(r, 9), [(-.02, -.03), (.02, -.03), (0, .03)], BRONZE, True)
        out.append(full.turn(tilt, axis).turn(-40, Z).move(0, 1.82, 0))
    d = Vector((math.cos(.87), math.sin(.87), 0)); c = Vector((0, 1.82, 0)); out += [cyl(c-d*.78, c+d*.78, .012, BRONZE, sides=6, bevel=0)]
    return out+fine([lathe([(0, -.07), (.05, -.05), (.07, 0), (.05, .05), (0, .07)], GOLDEN, 12).move(*c), cyl(c+d*.78, c+d*.95, .05, BRONZE, .002, sides=8, bevel=0)])

@prop
def quad():
    green = table("QUAD_GREEN"); out = [college_range(r, k, green) for k, r in enumerate(table("QUAD"))]+[college_end(r) for r in table("QUAD_ENDS")]
    TOP, RIDGE = 10.2, 16.2
    # Each roof runs on to the ridge of the wing it meets, so that they cut each other in a valley.
    for s in (-1, 1):
        for a, b in ((51.15, 45.25), (39.35, 45.25)):
            p, q, r, t = (s*a, TOP, -.6), (s*a, TOP, -93.4), (s*b, RIDGE, -93.4), (s*b, RIDGE, -.6); out += slope(p, q, r, t, "slate")[:1]
        for z in (-.85, -12.65): out += slope((s*4.9, TOP, z), (s*39.35, TOP, z), (s*45.25, RIDGE, -6.75), (s*4.9, RIDGE, -6.75), "slate")[:1]
        out += [prism([(-.17, -.12), (.17, -.12), (0, .10)], 4.9*s, 45.25*s, LEAD).move(0, RIDGE+.02, -6.75), prism([(-.17, -.12), (.17, -.12), (0, .10)], -.6, -93.4, LEAD, "z").move(s*45.25, RIDGE+.02, 0)]
    for z in (-81.35, -93.15): out += slope((-39.35, TOP, z), (39.35, TOP, z), (45.25, RIDGE, -87.25), (-45.25, RIDGE, -87.25), "slate")[:1]
    out += [prism([(-.17, -.12), (.17, -.12), (0, .10)], -45.25, 45.25, LEAD).move(0, RIDGE+.02, -87.25)]
    out += [moved(flues(14.6, 19.0, 3), x, 0, z, t) for x, z, t in table("QUAD_STACKS")]
    out += [gate(), cloister()]
    # The court.
    out += [floor_(-1.4, 1.4, -76.4, -52.4, .03, FLAGS), floor_(-1.4, 1.4, -41.6, -13.5, .03, FLAGS)]+[floor_(*sorted((s*5.4, s*37)), -48.2, -45.8, .028, FLAGS) for s in (-1, 1)]
    out += [floor_(*sorted((s*37, s*39)), -76.4, -13, .032, FLAGS) for s in (-1, 1)]+[floor_(*sorted((s*1.4, s*37)), -15, -13, .032, FLAGS) for s in (-1, 1)]
    out += [round_floor(0, .036, -47, 0, 3.2, 24, "ashlar#b4a992"), round_floor(0, .034, -47, 3.2, 5.6, 32, "setts#8d877b")]
    out += fine([lathe([(r, .02), (r, .055), (r+.14, .055), (r+.14, .02)], "ashlar#8f8673", 32).move(0, 0, -47) for r in (3.13, 5.5)]+[block(x-.07, x+.07, -.3, .055, a, b, "ashlar#8f8673") for x in (-1.45, 1.45) for a, b in ((-76.4, -52.6), (-41.4, -13.5))])
    out += moved(armillary(), 0, 0, -47)
    out += [moved(seat(), x, 0, z, t) for x, t, z in table("QUAD_SEATS")]
    out += [moved(lamp_post(), x, 0, z) for x, z in table("QUAD_LAMPS")]
    return out

# ---- the great hall and its tower

def lancet(x0, x1, y0, y1, steps=6): return pointed(x0, x1, y0, y1, steps)
def ring_of(x, y, r, n=10): return [(x+r*math.cos(math.tau*k/n), y+r*math.sin(math.tau*k/n)) for k in range(n)]

QUARRY = ["lamp#5d5c46", "lamp#676349", "lamp#54573f"]
JEWELS = ["lamp#6b2424", "lamp#23406b", "lamp#7a5a1f", "lamp#2c5a3c", "lamp#4a2a5e"]

def stained(x0, x1, y0, y1, cols, rows, seed, z):
    """Painted glass between leads: pale quarries inside a border of colours, and here and there a figure. It glows after dark."""
    r = random.Random(seed); w, h = (x1-x0)/cols, (y1-y0)/rows; sets = {}
    mid = r.choice(JEWELS)
    for i in range(cols):
        for j in range(rows):
            rim = i in (0, cols-1) or j == 0; k = JEWELS[(i+j+seed) % 5] if rim and (i+j) % 2 else mid if abs(j-rows*.55) < rows*.14 and not rim else QUARRY[(i*3+j*5) % 3]
            a, b = x0+w*i, y0+h*j; sets.setdefault(k, []).append([(a+.012, b+.012, z), (a+w-.012, b+.012, z), (a+w-.012, b+h-.012, z), (a+.012, b+h-.012, z)])
    return [_part(f, k) for k, f in sets.items()]

def traceried(half, sill_, top, lights, transom=None, seed=0, z=-.34):
    """A tall window under a pointed arch: splayed jambs, mullions that part into tracery, and painted glass."""
    out = []; L = lancet(-half, half, sill_, top); M = lancet(-half-.30, half+.30, sill_-.30, top+.30); spring = top-half*1.732; m = .13; w = (2*half-m*(lights-1))/lights
    shut = lambda l: l+l[:1]
    out += both(lambda n: [loft(shut(lancet(-half-.30, half+.30, sill_-.30, top+.30, n)), 0, shut(lancet(-half, half, sill_, top, n)), z, DRESSED)], 6, n=3)
    lit = []; foot = spring-.10
    for i in range(lights):
        a = -half+i*(w+m); lit.append(lancet(a+.04, a+w-.04, (transom or sill_)+.06, foot+w*.75, 3))
        if transom: lit.append(rect(a+.04, a+w-.04, sill_+.05, transom-.10))
    eyes = [(s*half*.46, spring+half*.60, half*.25) for s in (-1, 1)]+[(0, spring+half*1.12, half*.27)] if half < 3 else [(s*half*.54, spring+half*.52, half*.19) for s in (-1, 1)]+[(0, spring+half*.52, half*.22), (-half*.26, spring+half*.96, half*.17), (half*.26, spring+half*.96, half*.17), (0, spring+half*1.33, half*.15)]
    lit += [ring_of(x, y, r) for x, y, r in eyes]
    out += fine(cut(L, lit, DRESSED, z, .10)); plain = [lancet(-half+i*(w+m)+.04, -half+i*(w+m)+w-.04, y, foot+w*.75, 1) for i in range(lights) for y in ((transom or sill_)+.06,)]+[rect(-half+i*(w+m)+.04, -half+i*(w+m)+w-.04, sill_+.05, transom-.10) for i in range(lights if transom else 0)]+[ring_of(x, y, r, 5) for x, y, r in eyes]
    out += coarse(sheet(lancet(-half, half, sill_, top, 3), plain, DRESSED, z, 0))
    glass = z-.12
    for i in range(lights):
        a = -half+i*(w+m); out += fine(stained(a, a+w, sill_, foot+w*.8, 3, max(3, round((foot-sill_)/.62)), seed*7+i, glass))
    out += fine([disc(x, y, glass+.004, 0, r*.42, 8, JEWELS[(k+seed) % 5]) for k, (x, y, r) in enumerate(eyes)]+[disc(x, y, glass+.004, r*.46, r*1.1, 10, JEWELS[(k+seed+2) % 5]) for k, (x, y, r) in enumerate(eyes)])
    out += fine(_part([[(p[0], p[1], glass-.01) for p in f] for f in _cells(L)], "enamel#1c2022"))+coarse(_part([[(p[0], p[1], glass) for p in f] for f in _cells(lancet(-half, half, sill_, top, 3))], "lamp#565039"))
    # The hood over it, on two carved stops.
    def hood_(n): line = under(lancet(-half-.34, half+.34, spring-.2, top+.34, n)); far = under(lancet(-half-.50, half+.50, spring-.2, top+.50, n)); return [loft(far, .10, line, .10, DRESSED), loft(far[::-1], .10, far[::-1], 0, DRESSED)]
    out += fine(hood_(6))+fine([block(s*(half+.42)-.12, s*(half+.42)+.12, spring-.48, spring-.18, 0, .20, DRESSED, .03) for s in (-1, 1)])
    return out, M

def great_buttress():
    """Three set-offs, and a pinnacle that weighs it down."""
    out = [prism([(-.1, -1.5), (1.6, -1.5), (1.6, 6.2), (1.1, 7.), (1.1, 11.2), (.6, 12.), (.6, 14.8), (-.1, 15.8)], -.6, .6, STONE)]
    out += fine([prism([(0, y-.02), (a+.07, y-.02), (a+.07, y+.08), (b, y+h+.10), (0, y+h+.10)], -.66, .66, DRESSED) for y, a, b, h in ((6.2, 1.6, 1.1, .8), (11.2, 1.1, .6, .8), (14.8, .6, 0, 1.))]+[block(-.68, .68, -1.5, 1., -.1, 1.68, DRESSED), block(-.66, .66, 1., 1.14, -.1, 1.64, DRESSED)])
    return out+[block(-.42, .42, 15.4, 19.4, -.5, .34, STONE)]+_pinnacle(0, 19.4, -.08, .42)

def _pinnacle(x, y, z, r, high=2.6):
    """A square spirelet with crockets up its corners."""
    out = [_part([[(x+a*r*1.05, y, z+b*r*1.05), (x+c*r*1.05, y, z+d*r*1.05), (x, y+high, z)] for (a, b), (c, d) in zip(((-1, 1), (1, 1), (1, -1), (-1, -1)), ((1, 1), (1, -1), (-1, -1), (-1, 1)))], DRESSED)]
    out += [block(x-r*1.18, x+r*1.18, y-.12, y+.06, z-r*1.18, z+r*1.18, DRESSED)]
    return out+fine([lathe([(0, -.05), (.10, 0), (.12, .08), (0, .20)], DRESSED, 6).move(x+a*r*1.05*(1-k), y+high*k, z+b*r*1.05*(1-k)) for a in (-1, 1) for b in (-1, 1) for k in (.25, .5, .75)]+[lathe([(.05, 0), (.15, .10), (.13, .24), (0, .42)], DRESSED, 8).move(x, y+high-.18, z)])

def clock(r):
    """A dial of white glass in a ring of stone: strokes for the hours, longer at the quarters, and a pair of real hands."""
    turn = lambda p, a: (p[0]*math.cos(a)-p[1]*math.sin(a), p[0]*math.sin(a)+p[1]*math.cos(a))
    out = both(lambda n: [disc(0, 0, 0, 0, r, n, "lamp#c4bca4")], 40, n=16)
    out += [lathe([(r-.02, .0), (r-.02, .10), (r+.10, .16), (r+.30, .10), (r+.38, .0)], DRESSED, 32).turn(90, X)]+fine([disc(0, 0, .012, r*.68, r*.70, 40, GOLDEN), disc(0, 0, .012, r*.955, r*.975, 40, IRON)])
    marks = []
    for k in range(60):
        big = k % 15 == 0; hour = k % 5 == 0; w, a, b = (.095, .72, .94) if big else (.055, .77, .94) if hour else (.018, .89, .94); f = [(*turn(p, -math.tau*k/60), .016) for p in ((-w, a*r), (w, a*r), (w, b*r), (-w, b*r))]
        marks.append((f, hour))
    out += [_part([f for f, h in marks if h], "enamel#1d2226")]+fine(_part([f for f, h in marks if not h], "enamel#1d2226"))
    for a, long, w, z in ((-math.tau*(10/12+9/720), .60, .13, .07), (-math.tau*9/60, .88, .085, .11)):
        line = [(-w*.6, -.22*r), (w*.6, -.22*r), (w, .12*r), (w*.35, long*r*.93), (0, long*r), (-w*.35, long*r*.93), (-w, .12*r)]; out.append(slab([turn(p, a) for p in line], .025, "enamel#1d2226", bevel=0, plane="xy").move(0, 0, z))
    return out+fine(lathe([(0, .15), (.14, .13), (.18, .05), (.18, 0)], GOLDEN, 12).turn(90, X))

def bell(r):
    """A bronze bell on its headstock, mouth down."""
    return [lathe([(r*.86, .04), (r, 0), (r*.93, r*.16), (r*.72, r*.55), (r*.60, r*1.1), (r*.52, r*1.45), (r*.30, r*1.62), (0, r*1.66)], "steel#8a6a3a", 16), lathe([(r*.86, .04), (r*.55, r*1.1), (0, r*1.3)][::-1], "enamel#2a221a", 10), block(-r*1.3, r*1.3, r*1.66, r*2.05, -.14, .14, OAK)]+fine([lathe([(0, -.10), (r*.10, -.05), (r*.10, .05), (.02, .12), (.02, r)], IRON, 8)])

def bell_tower():
    """The tower that the whole of the north sees, about its own middle."""
    out = []; T = 6.5; deep = .38
    for q in range(4):
        f = [wall_(-T, T, -1.5, 7., T, STONE)] if q else []
        if q == 0:
            a = lancet(-1.2, 1.2, -1.4, 3.9, 5); b = lancet(-.85, .85, .51, 3.2, 5); f += [_part([[(p[0], p[1], T) for p in g] for g in _cells([(-T, -1.5), a[0]]+a[2:][::-1]+[a[1], (T, -1.5), (T, 7.), (-T, 7.)])], STONE), loft(under(a), T, under(b), T-.5, DRESSED), _part([[(p[0], p[1], T-.48) for p in g] for g in _cells(b)], OAK, Y), block(-1.1, 1.1, -1., .51, T-.5, T+.30, "ashlar#b6aa92"), block(-1.3, 1.3, -1., .34, T-.5, T+.62, "ashlar#b6aa92"), block(-1.5, 1.5, -1., .17, T-.5, T+.94, "ashlar#b6aa92")]
            f += fine([block(-.8, .8, y, y+.08, T-.48, T-.46, IRON) for y in (.9, 2.0)]+[block(-.02, .02, .51, 3.1, T-.482, T-.462, IRON)])
        # Corners of brick bound with stone, and between them two tall sunk panels with slits.
        f += [wall_(x, x+2.2, 7., 41., T, BRICKS) for x in (-T, T-2.2)]
        f += [_part([[(x, y0, T+.03), (x+w, y0, T+.03), (x+w, y0+.52, T+.03), (x, y0+.52, T+.03)] for k in range(37) for y0 in (7.7+.9*k,) for x, w in ((-T-.03, .62 if k % 2 else .95), (T+.03-(.62 if k % 2 else .95), .62 if k % 2 else .95)) if not 23.4 < y0 < 24.6], DRESSED)]
        holes = [lancet(x-1.75, x+1.75, 8.2, 39.6, 6) for x in (-2.15, 2.15)]; f += [_part([[(p[0], p[1], T) for p in g] for g in _tess(rect(-4.3, 4.3, 7., 41.), holes)], BRICKS)]+[loft(h+h[:1], T, h+h[:1], T-deep, "brick#8a5a45") for h in holes]
        for x in (-2.15, 2.15):
            slits = [lancet(-.55, .55, y, y+10., 4) for y in (10., 27.)]; panel = sheet(rect(-1.75, 1.75, 8.2, 39.7), [lancet(-.8, .8, y-.25, y+10.25, 4) for y in (10., 27.)], BRICKS, 0, 0)
            for y, s in zip((10., 27.), slits):
                o = lancet(-.8, .8, y-.25, y+10.25, 4); panel += [loft(o+o[:1], 0, s+s[:1], -.22, DRESSED), _part([[(p[0], p[1], -.21) for p in g] for g in _cells(s)], "enamel#1f2528")]+fine([block(-.55, .55, y+.55*k, y+.55*k+.05, -.20, -.10, "boards#5d564a") for k in range(1, 17)])
            f += [p.move(x, 0, T-deep) for p in panel]
        f += [mould(scaled(CORNICE, 1.5), -T, T, y, T, DRESSED, (1, 1)) for y in (6.75, 40.6)]+[mould(scaled(STRING, 2.), -T, T, 23.9, T, DRESSED, (1, 1))]
        # The clock's stage, of stone, with panels cut in it.
        f += [wall_(-T, T, 41., 52., T, STONE)]+[p.move(0, 46.3, T+.02) for p in clock(2.6)]+[ring(-4.6, 4.6, 41.9, 50.7, T+.06, .30, DRESSED)]+[_shield(s*3.7, y, .42).pop(0).move(0, 0, T+.02) for s in (-1, 1) for y in (43.1, 49.6)]
        f += [mould(scaled(CORNICE, 2.), -T, T, 51.2, T, DRESSED, (1, 1))]
        # The belfry: two open arches to a side, parted by a shaft, and slats of stone low in them.
        arches = lambda n: [lancet(x-1.35, x+1.35, 53.6, 60.6, n) for x in (-2.3, 2.3)]
        for keep, n in ((fine, 6), (coarse, 3)): f += keep(cut(rect(-5.4, 5.4, 51.9, 63.), arches(n), STONE, 5.4, .8, DRESSED)+moved(sheet(rect(-5.4, 5.4, 51.9, 63.), [[(-x, y) for x, y in h][::-1] for h in arches(n)], STONE, 0, 0), 0, 0, 4.6, 180))
        f += fine([loft(under(lancet(x-1.75, x+1.75, 57.6, 61.0, 6)), 5.52, under(lancet(x-1.55, x+1.55, 57.6, 60.8, 6)), 5.52, DRESSED) for x in (-2.3, 2.3)]+[cyl((x, 53.6, 5.0), (x, 58.2, 5.0), .11, DRESSED, sides=8, bevel=0) for x in (-2.3, 2.3)]+[block(x-1.35, x+1.35, 54.6+.1, 54.85, 4.75, 5.25, DRESSED) for x in (-2.3, 2.3)])
        f += [mould(scaled(STRING, 1.8), -5.4, 5.4, 53.0, 5.4, DRESSED), mould(scaled(CORNICE, 1.4), -5.4, 5.4, 62.4, 5.4, DRESSED)]+[p.move(0, 0, 5.75) for p in crenels(-4.2, 4.2, 63., 0, .35, STONE, 5, .6)]
        # A turret at the corner, with its own spirelet.
        f += [p.move(5.1, 0, 5.1) for p in [lathe([(.75, 51.9), (.75, 66.3)], STONE, 6), lathe([(.75, 66.2), (.95, 66.35), (.80, 66.6), (.04, 69.)], DRESSED, 6)]+[lathe([(.75, y), (.88, y+.10), (.75, y+.26)], DRESSED, 6) for y in (55.5, 59.5, 63.2)]]
        # The spire's little window, and the seams of its copper.
        f += fine([p.move(0, 66.6, 3.0) for p in [prism([(-.62, 0), (.62, 0), (.62, 1.5), (0, 2.5), (-.62, 1.5)], 0, 1.35, "concrete#86ab9c", "z"), block(-.36, .36, .35, 1.5, 1.33, 1.37, "enamel#1f2528")]]+[beam((-.72, 68.0, 4.42), (0, 69.25, 4.42), .22, .07, "concrete#94b8a9"), beam((.72, 68.0, 4.42), (0, 69.25, 4.42), .22, .07, "concrete#94b8a9")])
        out += moved(f, 0, 0, 0, 90*q)
    out += [floor_(-T, T, -T, T, 52., "felt#8c8880"), floor_(-5.4, 5.4, -5.4, 5.4, 53.5, "boards#6b5a48"), _part([[(-5.4, 62.3, -5.4), (5.4, 62.3, -5.4), (5.4, 62.3, 5.4), (-5.4, 62.3, 5.4)]], "boards#4a3a2c")]
    out += [block(x-.14, x+.14, 53.5, 62.3, -.14, .14, OAK) for x in (-3.2, 0, 3.2)]+[beam((-4.6, 58.9, 0), (4.6, 58.9, 0), .30, .34, OAK)]+[p.move(x, 58.9-r*2.05, 0) for x, r in ((-1.6, 1.05), (1.6, .82)) for p in flat(bell(r))]
    COPPER = "concrete#7fa899"; rings = [(4.9, 63.), (4.45, 63.7), (4.25, 64.6)]+[(4.3*(1-k/6)+.10, 64.6+14.4*k/6) for k in range(1, 7)]
    out += [lathe(rings, COPPER, 8)]+fine([beam((r0*math.cos(a), y0, r0*math.sin(a)), (r1*math.cos(a), y1, r1*math.sin(a)), .12, .07, "concrete#93b9aa") for a in [math.tau*k/8 for k in range(8)] for (r0, y0), (r1, y1) in ((rings[2], rings[-1]),)]+[lathe([(r+.01, y-.05), (r+.07, y), (r+.0, y+.07)], "concrete#93b9aa", 8) for r, y in rings[3:-1]])
    # A rocket for a weathercock.
    out += [lathe([(.10, 78.9), (.30, 79.15), (.34, 79.4), (.22, 79.68), (0, 79.8)], GOLDEN, 10), cyl((0, 79.7, 0), (0, 82.2, 0), .045, IRON, sides=6, bevel=0)]
    rocket = [(-1.15, 0), (-1.45, .38), (-1.05, .20), (.35, .20), (.75, .12), (1.05, 0), (.75, -.12), (.35, -.20), (-1.05, -.20), (-1.45, -.38)]
    return out+[slab(rocket[::-1], .05, GOLDEN, bevel=0, plane="xy").move(0, 81.6, 0)]+fine([cyl((-.45, 80.6, 0), (.45, 80.6, 0), .025, IRON, sides=6, bevel=0), cyl((0, 80.6, -.45), (0, 80.6, .45), .025, IRON, sides=6, bevel=0)])

def _tess(outline, holes):
    lines = [[Vector((x, y, 0.)) for x, y in outline]]+[[Vector((x, y, 0.)) for x, y in reversed(h)] for h in holes]; flat_ = [p for l in lines for p in l]; out = []
    for a, b, c in tessellate_polygon(lines):
        p, q, r = flat_[a], flat_[b], flat_[c]; k = (q-p).cross(r-p).z
        if abs(k) > 1e-7: out.append([(v.x, v.y) for v in ((p, q, r) if k > 0 else (p, r, q))])
    return out

@prop
def great_hall():
    sills = table("HALL_SILLS"); out = []; WALL = 17.4
    for back in (0, 1):
        f = []; holes = []
        for i in range(8):
            x = (-27.125+7.75*i)*(-1 if back else 1); s = sills[back][i]; w, hole = traceried(2.1, s, 14.8, 4, 8.2 if s < 5 else None, i+back*9); f += moved(w, x); holes.append([(p[0]+x, p[1]) for p in hole])
        f += sheet(rect(-32, 32, -1.5, WALL+.9), holes, STONE, 0, 0)
        f += [great_buttress_ for i in range(9) for great_buttress_ in moved(great_buttress(), -31.+7.75*i)]
        f += [mould([(.16, -1.5), (.16, .9), (.05, 1.1), (0, 1.12)], -32, 32, 0, 0, DRESSED), mould(scaled(STRING, 1.7), -32, 32, 3.5, 0, DRESSED), mould(scaled(CORNICE, .8), -32, 32, WALL-.1, 0, DRESSED), prism([(-.50, 0), (.10, 0), (.10, .09), (-.20, .22), (-.50, .09)], -32, 32, DRESSED).move(0, WALL+.88, 0)]
        f += fine([block(-31.+7.75*i+k*.62-.13, -31.+7.75*i+k*.62+.13, WALL-.42, WALL-.08, 0, .24, DRESSED) for i in range(8) for k in range(2, 12)])
        out += moved(f, -12, 0, -58 if back else -32, 180*back)
        out += slope((-44.05, WALL+.7, -32.4 if not back else -57.6), (20.05, WALL+.7, -32.4 if not back else -57.6), (20.05, 28.6, -45), (-44.05, 28.6, -45), "slate")[:1]
    # The west end's great window, and a smaller one in the east.
    for x, turn, win in ((-44, -90, (4.6, 6.4, 21.5, 7, 11.4)), (20, 90, (2.6, 15., 23., 5, None))):
        half, s, top, n, bar = win; w, hole = traceried(half, s, top, n, bar, 40+n); f = w+sheet([(-13, -1.5), (13, -1.5), (13, WALL+.7), (0, 29.3), (-13, WALL+.7)], [hole], STONE, 0, 0)+[mould([(.16, -1.5), (.16, .9), (.05, 1.1), (0, 1.12)], -12.2, 12.2, 0, 0, DRESSED), mould(scaled(STRING, 1.7), -12.2, 12.2, 3.5, 0, DRESSED)]
        for k in (-1, 1): f += [beam((k*13.3, WALL+.45, -.25), (0, 29.35, -.25), .62, .26, DRESSED)]+fine([lathe([(0, -.08), (.16, 0), (.18, .12), (0, .32)], DRESSED, 6).move(k*13.3*(1-u), WALL+.45+(28.9-WALL)*u+.26, -.25) for u in [.12*j+.06 for j in range(8)]])
        f += [lathe([(.26, 0), (.26, .4), (.12, .5), (.24, .8), (.24, 1.), (0, 2.)], DRESSED, 8).move(0, 29.4, -.25)]
        out += moved(f, x, 0, -45, turn)
        for z in (-57.4, -32.6): out += moved([lathe([(1.02, -1.5), (1.02, 1.), (.92, 1.2), (.92, 21.2), (0, 21.2)], STONE, 8)]+[lathe([(.92, y), (1.04, y+.10), (.92, y+.28)], DRESSED, 8) for y in (3.5, 9.8, WALL)]+[lathe([(.92, 21.1), (1.14, 21.25), (.95, 21.6), (.05, 25.4)], DRESSED, 8)], x, 0, z)
    # A lantern of lead astride the ridge, louvred.
    out += moved([lathe([(1.7, 25.), (1.7, 31.4)], "render#c9c2b2", 8), lathe([(1.7, 31.3), (2.1, 31.4), (1.5, 32.2), (.9, 34.), (.05, 40.8)], LEAD, 8), lathe([(0, 0), (.16, .12), (.16, .28), (0, .42)], GOLDEN, 8).move(0, 40.7, 0), cyl((0, 41., 0), (0, 42.6, 0), .03, IRON, sides=6, bevel=0)], -12, 0, -45)
    for q in range(8): out += moved([ring(-.60, .60, 28.4, 31.0, 1.59, .11, "joinery#d8d2c2"), face(-.5, .5, 28.5, 30.9, 1.578, "enamel#1f2528")]+fine([_part([[(-.49, y, 1.62), (.49, y, 1.62), (.49, y+.24, 1.582), (-.49, y+.24, 1.582)] for y in [28.52+.26*k for k in range(9)]], "enamel#5c6165")]), -12, 0, -45, 22.5+45*q)
    for x0, z0, x1, z1 in table("HALL_PATHS"): out += [floor_(x0, x1, z0, z1, .03, FLAGS)]+fine([block(x-.07, x+.07, -.3, .055, z0, z1, "ashlar#8f8673") for x in (x0, x1)] if z1-z0 > x1-x0 else [])
    out += [porch(), moved(bell_tower(), 34.5, 0, -45.5), moved(gateway(), 24, 0, -44)]
    return out

def porch():
    """The hall's own door, in a gabled porch with a bench down each side."""
    a = tudor(-1.85, 1.85, -1.5, 4.7, 2.1, 12); b = tudor(-1.5, 1.5, -1.5, 4.4, 1.8, 12); c = tudor(-1.2, 1.2, .2, 3.7, 1.2, 10)
    out = [_part([[(p[0], p[1], 0) for p in g] for g in _cells([(-3.1, -1.5), a[0]]+a[2:][::-1]+[a[1], (3.1, -1.5), (3.1, 5.6), (0, 9.), (-3.1, 5.6)])], STONE), loft(under(a), 0, under(b), -.40, DRESSED), loft(under(b), -.4, under(b), -1.1, SHADE), sheet(tudor(-1.5, 1.5, -1.5, 4.4, 1.8, 12), [c], STONE, -1.1, 0), loft(under(c), -1.1, under(c), -1.35, DRESSED)]
    out += [_part([[(p[0], p[1], -1.32) for p in g] for g in _cells(c)], OAK, Y)]+fine([block(s*.62-.52, s*.62+.52, y, y+.09, -1.32, -1.295, IRON) for s in (-1, 1) for y in (.75, 2.55)]+[block(-.02, .02, .2, 3.6, -1.33, -1.30, IRON)]+[lathe([(.07, 0), (.09, .012), (.07, .03)], IRON, 12).turn(90, X).move(s*.16, 1.35, -1.31) for s in (-1, 1)])
    for s in (-1, 1):
        side = [(s*3.1, -1.5, 0), (s*3.1, -1.5, -3.6), (s*3.1, 5.6, -3.6), (s*3.1, 5.6, 0)]; out += [_part([side if s > 0 else side[::-1]], STONE), beam((s*3.45, 5.32, -.2), (0, 9.12, -.2), .5, .22, DRESSED), block(s*2.75-.5, s*2.75+.5, -1.5, 5.2, -.02, .10, STONE)]+slope((s*3.3, 5.45, -.4), (s*3.3, 5.45, -3.6), (0, 9., -3.6), (0, 9., -.4), "slate")[:1]
    out += [lathe([(.18, 0), (.18, .3), (.08, .4), (.16, .6), (0, 1.3)], DRESSED, 8).move(0, 9.3, -.2)]+[sign("Great Hall", -1.7, 1.7, 5.05, 5.43, .02, "ashlar#c9bfa8")]+_shield(0, 6.9, .62)
    out += [block(-1.7, 1.7, -1., .20, -1.4, .10, "ashlar#b6aa92"), block(-1.95, 1.95, -1., .10, -1.4, .45, "ashlar#b6aa92")]+moved(_hanging(0, 3.9, .32, 1.2), 2.2)+moved(_hanging(0, 3.9, .32, 1.2), -2.2)+fine([beam((s*2.2, 3.98, .05), (s*2.2, 3.90, .34), .04, .04, IRON) for s in (-1, 1)])
    return moved(flat(out), -31.375, 0, -28.4)

def gateway():
    """The arch between the hall and the tower."""
    out = []; a = tudor(-2.25, 2.25, -1.5, 5.75, 2.25, 12); b = tudor(-1.9, 1.9, -1.5, 5.4, 2., 12)
    for back in (0, 1):
        f = [_part([[(p[0], p[1], 0) for p in g] for g in _cells([(-4, -1.5), a[0]]+a[2:][::-1]+[a[1], (4, -1.5), (4, 8.2), (-4, 8.2)])], STONE), loft(under(a), 0, under(b), -.35, DRESSED), loft(under(b), -.35, under(b), -1.2, SHADE), mould(scaled(STRING, 1.4), -4, 4, 6.6, 0, DRESSED)]+crenels(-3.9, 3.9, 8.2, 0, .45, STONE, 4)+_shield(0, 7.4, .36)
        out += moved(f, 0, 0, -2.4*back, 180*back)
    return out+[floor_(-1.9, 1.9, -2.4, 0, .03, "setts#8d877b"), floor_(-4, 4, -2.4, 0, 8.25, "ashlar#8f8673")]+_hanging(0, 5.2, -1.2, 1.2)

# ---- the library

BRONZE, BRONZE_DARK = "steel#80603f", "enamel#4a3f30"

def grille(x0, x1, y0, y1, z, cols, rows, mat, wide=.045):
    """Glazing bars as flat strips, for what is looked at from the street."""
    f = [(x, x+wide, y0, y1) for x in [x0+(x1-x0-wide)*i/cols for i in range(cols+1)]]+[(x0, x1, y, y+wide) for y in [y0+(y1-y0-wide)*j/rows for j in range(rows+1)]]
    return _part([[(a, c, z+.004*(k > cols)), (b, c, z+.004*(k > cols)), (b, d, z+.004*(k > cols)), (a, d, z+.004*(k > cols))] for k, (a, b, c, d) in enumerate(f)], mat)

def classic(wall, at, keyed=False):
    """A window in a moulded frame of stone, with a sill on brackets and bronze bars."""
    x0, x1, y0, y1 = wall.window(*at); a, b = surround((x0, x1, y0, y1)), rect(x0, x1, y0, y1); Q = range(4)
    out = [_part([[(*a[i], .06), (*a[(i+1) % 4], .06), (*b[(i+1) % 4], .06), (*b[i], .06)] for i in Q]+[[(*b[i], .06), (*b[(i+1) % 4], .06), (*b[(i+1) % 4], -.16), (*b[i], -.16)] for i in Q], DRESSED), pane(b, wall, -.17)]
    out += fine(_part([[(*a[(i+1) % 4], .06), (*a[i], .06), (*a[i], 0), (*a[(i+1) % 4], 0)] for i in Q], DRESSED), grille(x0, x1, y0, y1, -.13, 2, 4, BRONZE_DARK), mould(scaled(SILL, 1.3), x0-.22, x1+.22, y0-.22, .05, DRESSED))+coarse(grille(x0, x1, y0, y1, -.13, 2, 2, BRONZE_DARK, .07))
    if keyed: out += fine(prism([(-.13, 0), (.13, 0), (.19, .44), (-.19, .44)], 0, .13, DRESSED, "z").move((x0+x1)/2, y1-.04, 0))
    return out

def column(x, z, y0, y1, r0, r1, flutes=20):
    """A fluted shaft on a moulded base, under a capital of two scrolls."""
    lo, hi = y0+.62, y1-.80; rows = []
    for y, r in ((lo, r0), (lo+(hi-lo)*.34, r0*.985), (hi, r1)): rows.append([(r*k*math.cos(math.pi*i/flutes), y, r*k*math.sin(math.pi*i/flutes)) for i in range(2*flutes) for k in ((1. if i % 2 == 0 else .915),)])
    shaft = _part([[a[i], b[i], b[(i+1) % (2*flutes)], a[(i+1) % (2*flutes)]] for a, b in zip(rows, rows[1:]) for i in range(2*flutes)], DRESSED, Y, 15.); shaft.mid = lathe([(r0, lo), (r0*.985, lo+(hi-lo)*.34), (r1, hi)], DRESSED, 10); shaft.mid.piece = shaft.piece
    base = lathe([(r0*1.34, y0+.20), (r0*1.38, y0+.29), (r0*1.30, y0+.38), (r0*1.12, y0+.42), (r0*1.14, y0+.50), (r0*1.18, y0+.54), (r0*1.06, y0+.62)], DRESSED, 20); base.mid = lathe([(r0*1.36, y0+.2), (r0*1.05, y0+.62)], DRESSED, 8)
    out = [shaft, base, block(-r0*1.42, r0*1.42, y0-.05, y0+.20, -r0*1.42, r0*1.42, DRESSED), block(-r1*1.5, r1*1.5, y1-.16, y1, -r1*1.4, r1*1.4, DRESSED)]
    neck = lathe([(r1, hi), (r1*1.08, hi+.05), (r1, hi+.10), (r1*1.02, hi+.32), (r1*1.32, hi+.50), (r1*1.30, hi+.60)], DRESSED, 20); neck.mid = lathe([(r1, hi), (r1*1.3, hi+.55)], DRESSED, 8); out.append(neck)
    for s in (-1, 1):
        out.append(cyl((s*r1*1.28, y1-.44, -r1*1.30), (s*r1*1.28, y1-.44, r1*1.30), .30, DRESSED, sides=14, bevel=0))
        for e in (-1, 1): out += fine([p.turn(0 if e > 0 else 180).move(s*r1*1.28, y1-.44, e*(r1*1.30+.012)) for p in (disc(0, 0, 0, .21, .29, 14, DRESSED), disc(0, 0, .004, .09, .15, 10, DRESSED), disc(0, 0, .008, 0, .05, 8, DRESSED))])
    return moved(out, x, 0, z)

def leaves_(x0, x1, z0, z1, y, seed=0, r=.26, every=.42, kinds=("leaves#5b7a3a", "leaves#48672f", "leaves#7f8f45")):
    """What grows in a bed: clumps, a few in flower."""
    w = random.Random(seed+int(x0*10)); n = max(2, int((x1-x0)/every)); out = []
    for i in range(n):
        at = (x0+(x1-x0)*(i+.5)/n+w.uniform(-.06, .06), y+r*.55+w.uniform(-.04, .10), (z0+z1)/2+w.uniform(-.3, .3)*(z1-z0)*.7); k = w.uniform(.85, 1.3); mat = w.choice(kinds) if w.random() < .78 else w.choice(["leaves#b8587a", "leaves#d9b348", "leaves#e6e0d0", "leaves#8a6ab0"])
        b = blob(at, r*k, mat, .85, 2); b.mid = blob(at, r*k*1.1, mat, .85, 1); out.append(b if i % 2 == 0 else fine(b)[0])
    return out

def bed(row, seed=0, mat="boards#7a5f45"):
    """A planted bed in a box of timber."""
    (x, y, z), (w, h, d) = row; top = y+h; r = .06; long = w > d
    out = [block(x, x+w, y, top, z, z+d, mat), floor_(x+r, x+w-r, z+r, z+d-r, top+.004, "felt#4a3b2e")]+fine([block(x-.02, x+w+.02, top-.05, top+.02, a, b, mat, .008) for a, b in ((z-.02, z+.08), (z+d-.08, z+d+.02))]+[block(a, b, top-.05, top+.02, z+.08, z+d-.08, mat, .008) for a, b in ((x-.02, x+.08), (x+w-.08, x+w+.02))])
    if long: return out+leaves_(x+.2, x+w-.2, z+.1, z+d-.1, top, seed)
    g = leaves_(-d/2+.2, d/2-.2, -w/2+.1, w/2-.1, top, seed); return out+moved(g, x+w/2, 0, z+d/2, 90)

@prop
def library():
    out = []
    # The stacks: a foot of dark ashlar, tall pilasters over it, and a cornice.
    for k in (-1, 1):
        for x, z, turn, W in ((k*33, -16, 0, 26), (k*46, -41, k*90, 50), (k*33, -66, 180, 26)):
            w = Wall("COLLEGE", W, "library"); f = []; holes = [[], []]; front = turn == 0
            for i, j in w.windows(4): f += classic(w, (i, j), front and j == 0); holes[j > 0].append(surround(w.window(i, j)))
            f += sheet(rect(-W/2, W/2, 0, 4.9), holes[0], SHADE, 0, 0)+sheet(rect(-W/2, W/2, 4.9, 17.6), holes[1], STONE, 0, 0)+[face(-W/2, W/2, 17.6, 19., .12, STONE)]
            f += [mould([(.22, -1.5), (.22, .5), (.12, .72), (0, .75)], -W/2, W/2, 0, 0, DRESSED, (1, 1)), mould([(0, 0), (.10, .03), (.14, .10), (.30, .16), (.34, .24), (.34, .36), (0, .40)], -W/2, W/2, 4.68, 0, DRESSED, (1, 1)), mould(scaled(CORNICE, 1.7), -W/2, W/2, 17.0, 0, DRESSED, (1, 1)), prism([(-.40, 0), (.20, 0), (.20, .10), (-.10, .20), (-.40, .10)], -W/2-.12, W/2+.12, DRESSED).move(0, 19., 0)]
            for i in range(w.bays+1):
                p = min(max(-W/2+w.bay*i-.40, -W/2), W/2-.8); f += [_part([[(p, 5.0, .2), (p+.8, 5.0, .2), (p+.8, 17.1, .2), (p, 17.1, .2)], [(p, 5.0, 0), (p, 5.0, .2), (p, 17.1, .2), (p, 17.1, 0)], [(p+.8, 5.0, .2), (p+.8, 5.0, 0), (p+.8, 17.1, 0), (p+.8, 17.1, .2)]], DRESSED)]
                if W < 40: f += fine([block(p-.06, p+.86, 5.0, 5.36, 0, .28, DRESSED), block(p-.05, p+.85, 16.55, 16.68, 0, .27, DRESSED), block(p-.09, p+.89, 16.84, 17.05, 0, .32, DRESSED)])
            if front:
                for i in range(w.bays): x_ = -W/2+w.bay*(i+.5); f += fine([disc(x_, 9.35, .03, 0, .46, 20, DRESSED), disc(x_, 9.35, .035, .40, .46, 20, GOLDEN), sign(["book", "star", "leaf", "moon", "note", "vase", "flower"][i % 7], x_-.27, x_+.27, 9.08, 9.62, .042, "ashlar#c3b08f")])
            out += moved(f, x, 0, z, turn)
        out += moved([wall_(-25, 25, -1.5, 19., 0, STONE)], k*20, 0, -41, -90*k)
        out += [floor_(*sorted((k*20, k*46)), -66, -16, 18.2, "felt#8c8880")]
        for z in (-28, -41, -54): out += [prism([(-1.6, 18.2), (1.6, 18.2), (1.6, 18.7), (0, 19.9), (-1.6, 18.7)], *sorted((k*26, k*40)), "lamp#39444a").move(0, 0, z)]+fine([beam((k*26+k*1.75*i, 18.7, z+s*1.62), (k*26+k*1.75*i, 19.92, z), .10, .05, BRONZE_DARK) for i in range(9) for s in (-1, 1)])
    out += reading_room()+portico()
    return out

def reading_room():
    """One long room under glass, its gable all of glass too, in bars of bronze."""
    out = []; room = Wall("own", 40, "library", cell=(5, 5.6), foot=.68, on=(0, 1, 0, 1)); rise = lambda x: 23+7*(1-abs(x)/20)
    for back in (0, 1):
        f = [pane(rect(-20, 20, .60, 23), room, -.10), pane([(-20, 23), (20, 23), (0, 30)], room, -.10), face(-20, 20, -1.5, .62, 0, DRESSED)]
        f += [block(x-.10, x+.10, .6, rise(x)-.05, -.14, .16, BRONZE_DARK) for x in [-19.9+4.975*i for i in range(9)]]+[block(-20, 20, y, y+.30, -.12, .10, BRONZE_DARK) for y in (6.1, 11.7, 17.3, 22.8)]
        f += fine([block(x-.03, x+.03, .6, rise(x)-.05, -.09, .02, BRONZE_DARK) for x in [-19.9+4.975/4*i for i in range(33)] if abs((x+19.9)/4.975 % 1-.5) < .45]+[block(-20, 20, y, y+.06, -.09, .01, BRONZE_DARK) for y in (3.4, 8.9, 14.5, 20.0)]+[block(-13.9, 13.9, 25., 25.07, -.09, .01, BRONZE_DARK), block(-7.8, 7.8, 27.2, 27.27, -.09, .01, BRONZE_DARK)])
        for s in (-1, 1): f += [beam((s*20.4, 22.75, -.05), (0, 29.95, -.05), .5, .34, BRONZE_DARK)]
        out += moved(f, 0, 0, -62 if back else -20, 180*back)
    long = Wall("own", 42, "frosted", cell=(5.25, 11), foot=0, on=(0, 1, 0, 1)); L = math.hypot(20.4, 7.14); tilt = math.degrees(math.atan2(7.14, 20.4))
    for s in (-1, 1):
        clear = Wall("own", 42, "library", cell=(5.25, 5), foot=18, on=(0, 1, 0, 1))
        out += moved([pane(rect(-21, 21, 18, 23), clear, -.05)]+[block(x-.09, x+.09, 18, 23, -.08, .10, BRONZE_DARK) for x in [-21+5.25*i for i in range(9)]]+[block(-21.1, 21.1, 22.7, 23.05, -.1, .22, BRONZE_DARK)]+fine([block(x-.03, x+.03, 18, 22.8, -.05, .03, BRONZE_DARK) for x in [-21+1.3125*i for i in range(33)] if abs((x+21)/5.25 % 1) > .1]), s*20, 0, -41, s*90)
        slope_ = [pane(rect(-21, 21, 0, L), long, 0)]
        for p in slope_: p.turn(-(90-tilt), X).turn(s*90).move(s*20.4, 22.86, -41)
        out += slope_+[beam((s*20.4, 22.90, -20.2-5.2*i), (0, 30.04, -20.2-5.2*i), .20, .16, BRONZE_DARK) for i in range(9)]+fine([beam((s*20.4, 22.87, -20.2-1.3*i), (0, 30.01, -20.2-1.3*i), .06, .06, BRONZE_DARK) for i in range(33) if i % 4]+[beam((s*20.4*(1-u), 22.87+7.14*u, -20.1), (s*20.4*(1-u), 22.87+7.14*u, -61.9), .08, .06, BRONZE_DARK) for u in (.25, .5, .75)])
    return out+[prism([(-.5, 29.7), (.5, 29.7), (.35, 30.3), (-.35, 30.3)], -61.9, -20.1, BRONZE_DARK, "z")]

def portico():
    out = [block(-21, 21, -1.0, .17+.17*i, -20, -14.4-.36*i, "ashlar#c2b69e", .012) for i in range(4)]
    for i in range(6): out += column(-18.1+7.24*i, -17.1, .68, 16.4, .80, .68)
    # What the columns carry: two fasciae, a frieze with the name on it, dentils, a cornice.
    F = -15.95; out += [block(-20.5, 20.5, 16.4, 17.0, -20, F, DRESSED), block(-20.6, 20.6, 17.0, 17.45, -20, F+.08, DRESSED), block(-20.5, 20.5, 17.45, 18.75, -20, F, STONE)]
    out += [mould(scaled(CORNICE, 1.9, 1.7), -20.5, 20.5, 18.72, F, DRESSED, (1, 1)), prism([(-20, 19.38), (F+.40, 19.38), (F+.30, 19.55), (-20, 19.75)], -20.8, 20.8, LEAD)]
    out += fine([block(-20.4+.42*i, -20.4+.42*i+.22, 18.50, 18.74, F, F+.15, DRESSED) for i in range(98)])
    out += [sign("Library", -5.6, 5.6, 17.56, 18.62, F+.012, "ashlar#c3b08f")]
    out += fine([disc(x, 18.1, F+.02, 0, .42, 18, DRESSED) for x in [-18.1+7.24*i for i in range(6)] if abs(x) > 6]+[disc(x, 18.1, F+.03, .34, .40, 18, GOLDEN) for x in [-18.1+7.24*i for i in range(6)] if abs(x) > 6])
    # Its ceiling, coffered, and lamps in the bays.
    out += [_part([[(-20.5, 16.39, -20), (20.5, 16.39, -20), (20.5, 16.39, F), (-20.5, 16.39, F)]], "render#cfc4ac")]+fine([p.move(-14.48+7.24*i, 16.36, -18.) for i in range(5) for w, y in ((2.6, 0), (2.1, -.06)) for p in [block(-w, w, y, y+.08, a, b, DRESSED) for a, b in ((-1.45*w/2.6, -1.45*w/2.6+.16), (1.45*w/2.6-.16, 1.45*w/2.6))]+[block(a, b, y, y+.08, -1.45*w/2.6, 1.45*w/2.6, DRESSED) for a, b in ((-w, -w+.16), (w-.16, w))]])
    for i in range(5): out += [cyl((-14.48+7.24*i, 9.6, -17.9), (-14.48+7.24*i, 16.4, -17.9), .03, IRON, sides=6, bevel=0)]+_hanging(-14.48+7.24*i, 9.9, -17.9, 3.2)
    # The great door, of bronze, in a frame of its own.
    d = [block(s*2.05-.45, s*2.05+.45, .6, 6.3, -.35, .62, DRESSED) for s in (-1, 1)]+[block(-2.5, 2.5, 6.0, 6.75, -.35, .62, DRESSED), mould(scaled(CORNICE, 1.3), -2.5, 2.5, 6.7, .62, DRESSED, (1, 1)), block(-2.9, 2.9, 7.18, 7.30, -.35, .95, DRESSED)]
    d += [pane(rect(-1.6, 1.6, 5.05, 6.0), Wall("own", 5, "library", cell=(5, 5.6), foot=.68, on=(0, 1, 0, 1)), .10)]+fine(grille(-1.6, 1.6, 5.05, 6.0, .14, 6, 1, BRONZE, .05))
    for s in (-1, 1):
        leaf = [block(.004, 1.6, .68, 5.05, -.06, .06, BRONZE)]+fine([block(.17+.70*i, .17+.70*i+.58, .92+.82*j, .92+.82*j+.68, .06, .10, "steel#6b5037", .02) for i in (0, 1) for j in range(5)]+[block(.27+.70*i, .27+.70*i+.38, 1.02+.82*j, 1.02+.82*j+.48, .10, .125, BRONZE, .015) for i in (0, 1) for j in range(5)])
        if s < 0: leaf = [p.mirror() if not hasattr(p, "fine") else fine(p.mirror())[0] for p in flat(leaf)]
        leaf += fine([sweep([(s*.10+.055*math.cos(math.tau*k/12), 2.35+.10*math.sin(math.tau*k/12), .15) for k in range(12)], [(-.012, 0), (0, -.012), (.012, 0), (0, .012)], GOLDEN, True)])
        d += [p.move(0, 0, .14) for p in flat(leaf)]
    d += fine([disc(0, 6.38, .63, 0, .26, 16, GOLDEN)])
    for x in (-9.9, 9.9): d += [block(x-1.55, x+1.55, 3.15, 3.35, -.02, .30, BRONZE), block(x-1.55, x-1.43, .6, 3.2, -.02, .26, BRONZE), block(x+1.43, x+1.55, .6, 3.2, -.02, .26, BRONZE), block(x-.05, x+.05, .6, 3.2, -.02, .20, BRONZE)]+fine([cyl((x+s*.16, 1.3, .30), (x+s*.16, 2.1, .30), .022, GOLDEN, sides=8, bevel=0) for s in (-1, 1)]+[block(x-1.4, x+1.4, .72, .92, -.02, .08, BRONZE)])
    return out+moved(d, 0, 0, -20)

# ---- timber and glass

TIMBER_, GLULAM, SLIM = "boards#93765a", "boards#a5805a", "enamel#23282a"

def timber(wall, kinds, lo, hi, skip=(), boards=TIMBER_, over=()):
    """A wall of timber and glass: a pane to a storey, boards between the storeys, a post at each bay. `kinds` is what is behind the
    glass of each storey, `skip` the bays of the lowest that a door takes, `over` storeys that have a blade against the sun."""
    W, bay = wall.wide, wall.bay; js = sorted(kinds); out = []; edge = lo; first = js[0]
    for j in js:
        _, _, y0, y1 = wall.window(0, j); a = min(skip) if skip and j == first else None; b = max(skip)+1 if skip and j == first else None
        runs = [(-W/2, W/2)] if a is None else [(-W/2, -W/2+bay*a), (-W/2+bay*b, W/2)]
        for p, q in runs: out += [pane(rect(p, q, y0, y1), wall, -.11, kinds[j]), face(p, q, edge, y0, 0, boards, X)]+fine(_part([[(p, y0, 0), (q, y0, 0), (q, y0, -.11), (p, y0, -.11)]], SLIM), _part([[(p, y1, -.11), (q, y1, -.11), (q, y1, 0), (p, y1, 0)]], SLIM))
        if a is not None: out += [face(-W/2+bay*a, -W/2+bay*b, 2.9, y0, 0, boards, X)] if y0 > 2.9 else []
        out += fine(_part([[(-W/2+bay*(i+u), y0, -.095), (-W/2+bay*(i+u)+.045, y0, -.095), (-W/2+bay*(i+u)+.045, y1, -.095), (-W/2+bay*(i+u), y1, -.095)] for i in range(wall.bays) if not (j == first and i in skip) for u in (.06, .91)]+[[(p, y, -.093), (q, y, -.093), (q, y+.045, -.093), (p, y+.045, -.093)] for p, q in runs for y in (y0, y1-.045, y0+(y1-y0)*.72)], SLIM))
        if j in over: out += [block(-W/2, W/2, y1-.05-.24*k, y1-.02-.24*k, .30, .52, GLULAM) for k in range(3)]
        edge = y1
    out.append(face(-W/2, W/2, edge, hi, 0, boards, X))
    if skip: x0, x1 = -W/2+bay*min(skip), -W/2+bay*(max(skip)+1); y = wall.window(0, first)[3]
    # A post at each bay: a flat strip further off.
    k = .09
    for i in range(wall.bays+1):
        x = min(max(-W/2+bay*i, -W/2+k), W/2-k); y0 = lo if not (skip and min(skip) < i <= max(skip)) else wall.window(0, first)[3]
        out += fine(_part([[(x-k, y0, .07), (x+k, y0, .07), (x+k, hi, .07), (x-k, hi, .07)], [(x-k, y0, -.11), (x-k, y0, .07), (x-k, hi, .07), (x-k, hi, -.11)], [(x+k, y0, .07), (x+k, y0, -.11), (x+k, hi, -.11), (x+k, hi, .07)]], GLULAM, Y))
    out += coarse(_part([[(x-.13, lo, .03), (x+.13, lo, .03), (x+.13, hi, .03), (x-.13, hi, .03)] for x in [min(max(-W/2+bay*i, -W/2+.13), W/2-.13) for i in range(wall.bays+1) if not (skip and min(skip) < i <= max(skip))]], GLULAM, Y))
    return out

def eaves(x0, x1, z0, z1, y, high=.42, every=1.5, under_="boards#a98a66"):
    """A deep flat roof on rafters whose ends show: a board round its edge, a gutter, felt on top."""
    out = [_part([[(x0, y+high, z1), (x1, y+high, z1), (x1, y+high, z0), (x0, y+high, z0)]], "felt#8c8880"), _part([[(x0, y+.12, z0), (x1, y+.12, z0), (x1, y+.12, z1), (x0, y+.12, z1)]], under_, Z)]
    out += [block(x0, x1, y+.02, y+high, z, z+.05, GLULAM) for z in (z0, z1-.05)]+[block(x, x+.05, y+.02, y+high, z0+.05, z1-.05, GLULAM) for x in (x0, x1-.05)]
    return out+fine([block(x0-.02, x1+.02, y+high-.04, y+high+.03, z-.02, z+.07, "enamel#3a4043") for z in (z0, z1-.05)])

def rafters(x0, x1, z0, z1, y, every=1.5):
    n = max(1, round((x1-x0)/every)); return fine([block(x-.045, x+.045, y-.10, y+.12, z0, z1, GLULAM) for x in [x0+(x1-x0)*(i+.5)/n for i in range(n)]])

def glass_door(x, w, h, y, z=-.05, mat=SLIM, leaves=2):
    """Glass doors on a steel frame, with long pulls."""
    room = Wall("own", w, "lobby", cell=(w, h), foot=y, on=(0, 1, 0, 1)); out = [pane(rect(-w/2, w/2, y, y+h), room, -.05)]+[block(a, b, y, y+h, -.04, .06, mat) for a, b in ((-w/2, -w/2+.08), (w/2-.08, w/2))]+[block(-w/2, w/2, y+h-.10, y+h, -.04, .06, mat), block(-w/2, w/2, y, y+.12, -.04, .05, mat)]
    lw = w/leaves; out += [block(-w/2+lw*i-.04, -w/2+lw*i+.04, y, y+h, -.04, .05, mat) for i in range(1, leaves)]
    out += fine([cyl((-w/2+lw*i+s*.12, y+.75, .11), (-w/2+lw*i+s*.12, y+1.55, .11), .016, "steel#c9cdd0", sides=8, bevel=0) for i in range(1, leaves, 2 if leaves > 2 else 1) for s in (-1, 1)]+[block(-w/2+.08, w/2-.08, y+1.45, y+1.49, -.045, -.04, "render#e8e4d8")])
    return moved(out, x, 0, z)

def door_steps(x, w, sill_, z, mat="concrete#a39d92", going=.34, first=1.0):
    """A landing and steps before a door, that go on down into ground that falls away."""
    return [block(x-w/2, x+w/2, sill_-.17*i-.9, sill_-.17*i, z, z+first+going*i, mat, .01) for i in range(5)]

def round_table(x, y, z, parasol=None, seed=0):
    """A cafe table with its chairs, and a parasol over it if it stands in the sun."""
    r = random.Random(seed); METAL = "enamel#3a4145"; out = [cyl((0, .71, 0), (0, .74, 0), .37, "boards#a98a66", sides=16, bevel=.006), cyl((0, 0, 0), (0, .71, 0), .03, METAL, sides=8, bevel=0), cyl((0, 0, 0), (0, .03, 0), .22, METAL, sides=12, bevel=0)]
    for k in range(3):
        a = 120*k+r.uniform(-14, 14); c = [block(-.20, .20, .42, .45, -.19, .19, "boards#a98a66", .006)]+[_part([q, q[::-1]], "boards#a98a66") for q in [[(-.20, .62, .20), (.20, .62, .20), (.20, .84, .23), (-.20, .84, .23)]]]
        c += fine([beam((s*.18, 0, .19), (s*.18, .84, .215), .022, .022, METAL) for s in (-1, 1)]+[beam((s*.18, 0, -.17), (s*.18, .42, -.17), .022, .022, METAL) for s in (-1, 1)]); out += moved(moved(c, 0, 0, .56), 0, 0, 0, a)
    if parasol:
        n = 8; top = 2.85; rim = 2.30; R = 1.25; pts = [(R*math.cos(math.tau*(k+.5)/n), rim, R*math.sin(math.tau*(k+.5)/n)) for k in range(n)]; out.append(cyl((0, .7, 0), (0, top+.08, 0), .022, "boards#a98a66", sides=6, bevel=0))
        for m, pick in ((parasol, 0), ("render#ece7da", 1)):
            f = []
            for k in range(pick, n, 2): a, b = pts[(k+1) % n], pts[k]; f += [[a, b, (0, top, 0)], [b, a, (0, top-.02, 0)], [(a[0], rim-.16, a[2]), (b[0], rim-.16, b[2]), b, a]]
            out.append(_part(f, m))
    return moved(out, x, y, z)

def bicycle(colour="enamel#a5432f"):
    """A town bicycle, along x."""
    out = []
    for x in (-.52, .52):
        for s in (0, 180): out.append(disc(0, 0, .012, .285, .33, 14, "enamel#1c1f21").turn(s).move(x, .33, 0))
        out += [_part([[(x+.30*math.cos(a), .33+.30*math.sin(a), .002*s), (x-.30*math.cos(a), .33-.30*math.sin(a), .002*s), (x-.30*math.cos(a+.05), .33-.30*math.sin(a+.05), .002*s)][::s] for a in [math.pi*k/4 for k in range(4)] for s in (1, -1)], "steel")]
    tube = lambda a, b, r=.018, m=colour: cyl(a, b, r, m, sides=5, bevel=0)
    out += [tube((-.52, .33, 0), (-.16, .32, 0)), tube((-.16, .32, 0), (-.27, .84, 0)), tube((-.24, .74, 0), (.36, .80, 0)), tube((-.16, .32, 0), (.38, .72, 0)), tube((-.52, .33, 0), (-.25, .76, 0), .013), tube((.52, .33, 0), (.36, .92, 0)), tube((.35, .98, -.24), (.35, .98, .24), .014, "steel")]
    return out+[block(-.40, -.16, .86, .91, -.06, .06, "enamel#2a221c")]

def bicycles(x, z, n, seed=0, wide=.62):
    """Hoops of steel with bicycles leaning in most of them, seen from their ends."""
    r = random.Random(seed); out = []
    for i in range(n):
        u = x+wide*(i+.5); out += fine([sweep(bend([(u, -.4, z-.35), (u, .78, z-.35), (u, .78, z+.35), (u, -.4, z+.35)], .12, 3), [(.022*math.cos(math.tau*k/6), .022*math.sin(math.tau*k/6)) for k in range(6)], "steel")])
        if r.random() < .75: b = bicycle(r.choice(["enamel#a5432f", "enamel#2f6a73", "enamel#d0a13a", "enamel#4c5a45", "enamel#c9c5ba"])); out += fine(moved([p.turn(r.uniform(4, 8), X) for p in b], u+.09, 0, z, 90 if r.random() < .6 else -90))
    return out

@prop
def union():
    out = []; A = Wall("TIMBER", 50); side = Wall("TIMBER", 26); B = Wall("TIMBER", 48)
    # The long low box, its ground floor a cafe that opens on the deck.
    out += moved(timber(A, {0: "cafe", 1: "library"}, -1.5, 8., over=(1,)), -17, 0, -20)
    out += moved(timber(side, {0: "cafe", 1: "lobby"}, -1.5, 8.), -42, 0, -33, -90)+moved(timber(side, {0: "office", 1: "library"}, -1.5, 8.), 8, 0, -33, 90)+moved(timber(A, {0: "office", 1: "library"}, -1.5, 8.), -17, 0, -46, 180)
    out += eaves(-42.6, 8.6, -46.6, -19.4, 8.)+rafters(-42.5, 8.5, -20, -19.5, 8.)
    # The other laid across it, two storeys of study rooms.
    out += moved(timber(B, {2: "library", 3: "office"}, 8., 15.8, over=(2, 3)), 14, 0, -26)+moved(timber(B, {2: "library", 3: "office"}, 8., 15.8), 14, 0, -52, 180)
    for x, k in ((-10, -90), (38, 90)): out += moved(timber(side, {2: "library", 3: "lobby"}, 8., 15.8), x, 0, -39, k)
    out += eaves(-10.7, 38.7, -52.7, -25.3, 15.8)+rafters(-10.5, 38.5, -26, -25.4, 15.8)
    out += [_part([[(8, 7.98, -52), (38, 7.98, -52), (38, 7.98, -26), (8, 7.98, -26)]], "boards#a98a66", Z)]+[block(x-.45, x+.45, 7.93, 7.985, -26.95, -26.75, "lamp") for x in (10, 15, 20, 25, 30, 35)]
    out += [block(8, 38, 7.55, 8., -26.62, -26.34, GLULAM)]
    for x in (12, 22, 32, 37.5):
        out += [block(x-.19, x+.19, .3, 7.6, -26.64, -26.32, GLULAM, .02), block(x-.13, x+.13, -1.5, .32, -26.58, -26.38, "enamel#3a4043"), block(x-.25, x+.25, -1.5, .12, -26.72, -26.24, "concrete#a39d92", .015)]+fine([block(x-.22, x+.22, .28, .55, -26.66, -26.30, "enamel#3a4043", .006)])
        out += [beam((x+s*.12, 5.4, -26.48), (x+s*2.0, 7.55, -26.48), .22, .20, GLULAM) for s in ((-1, 1) if x < 37 else (-1,))]
    # The cafe under it: tall lights in dark green, an awning, and the union's name.
    out += moved(cafe_front(), 26, 0, -28)
    for k, W, x, z in ((90, 18, 38, -37), (-90, 18, 14, -37), (180, 24, 26, -46)):
        w = Wall("SHOP", W, "cafe"); f = [pane(rect(*w.window(0, j)[:1], w.window(w.bays-1, j)[1], *w.window(0, j)[2:]), w, -.08, "cafe" if j == 0 else "lobby") for j in (0, 1)]; ys = [-1.5, w.window(0, 0)[2], w.window(0, 0)[3], w.window(0, 1)[2], w.window(0, 1)[3], 8.]
        f += [face(-W/2, W/2, ys[i], ys[i+1], 0, "render#d9d2c2") for i in (0, 2, 4)]+[block(-W/2+w.bay*i-.10 if i else -W/2, -W/2+w.bay*i+.10 if i < w.bays else W/2, ys[1], ys[4], -.08, .02, "joinery#2f4a40") for i in range(w.bays+1)]
        out += moved(f, x, 0, z, k)
    # The deck, its beds and tables, and the stair to the terrace.
    out += [_part([[(-40, .4, -10), (6, .4, -10), (6, .4, -20), (-40, .4, -20)]], "boards#a08563", X), block(-40, 6, -.6, .395, -10.05, -10, "boards#7a5f45"), block(-40.05, -40, -.6, .395, -20, -10, "boards#7a5f45"), block(6, 6.05, -.6, .395, -20, -10, "boards#7a5f45"), block(-27.8, -6.2, -.6, .20, -10, -9.6, "boards#8f7455")]
    for i, b in enumerate(table("UNION_BEDS")): out += bed(b, 7+i)
    tones = ["render#c0503a", "render#2f6a73", "render#d0a13a"]
    for i, (x, z) in enumerate(table("UNION_TABLES")): out += round_table(x, .02 if i < 5 else .4, z, None if i < 5 else tones[i % 3], i)
    out += union_stair()
    # The terrace: rails of glass, beds of grasses, tables of its own.
    top = 8.42; foot, high, z = table("UNION_STAIR")
    out += glass_rail((high+.1, top, -19.75), (-10.8, top, -19.75))+glass_rail((-42.3, top, -46.2), (-42.3, top, -19.75))+glass_rail((-42.3, top, -19.75), (high-1.7, top, -19.75))+glass_rail((-10.8, top, -46.2), (-42.3, top, -46.2))
    out += [_part([[(-42, top+.01, -20.2), (-10.2, top+.01, -20.2), (-10.2, top+.01, -30), (-42, top+.01, -30)]], "boards#a08563", X)]
    for i, x in enumerate((-31, -24, -17)): out += bed(((x-1.9, top, -20.9), (3.8, .5, .7)), 30+i)+round_table(x+3.4, top+.01, -23.6, tones[(i+1) % 3], 40+i)
    # Plant on the roof, behind louvres.
    out += [block(-2, 12, 16.2, 18.4, -46, -38, "enamel#8f9594")]+fine([block(-2.05, 12.05, 16.35+.2*i, 16.42+.2*i, z0, z0+.05, "enamel#b0b5b3") for i in range(10) for z0 in (-46.05, -38.)])
    return out

def cafe_front():
    """The cafe's own front, one storey of tall lights and one of lower ones."""
    W = 24.; w = Wall("own", W, "cafe", cell=(3., 3.9), foot=.12, on=(0, 1, 0, 1)); GREEN_ = "joinery#2f4a40"; up = Wall("SHOP", W, "lobby"); out = []
    out += [pane(rect(-W/2, W/2, .12, 4.0), w, -.10), face(-W/2, W/2, -1.5, .14, .02, "ashlar#b7a98c"), block(-W/2, W/2, 4.0, 4.75, -.10, .06, GREEN_), pane(rect(-W/2, W/2, 4.75, 7.1), up, -.08), face(-W/2, W/2, 7.1, 8., 0, "render#d9d2c2")]
    for i in range(9):
        x = min(max(-W/2+3*i, -W/2+.1), W/2-.1); out.append(block(x-.10, x+.10, .1, 7.1, -.10, .05, GREEN_))
        if i < 8 and i not in (3, 4): out += [block(-W/2+3*i+.1, -W/2+3*i+2.9, .1, .62, -.09, .03, GREEN_)]+fine([block(-W/2+3*i+.25, -W/2+3*i+2.75, .2, .54, .03, .05, GREEN_, .012), block(-W/2+3*i+1.47, -W/2+3*i+1.53, .6, 4., -.09, .01, GREEN_)])
    out += [block(-W/2, W/2, 3.05, 3.13, -.09, .02, GREEN_)]+moved(glass_door(0, 2.8, 2.9, .12, .0, GREEN_), -1.5)+moved(glass_door(0, 2.8, 2.9, .12, .0, GREEN_), 1.5)
    out += [sign("Students' Union", -3.6, 3.6, 4.08, 4.70, .068, GREEN_)]+[p for x in (-7.9, 7.9) for p in flat(awning(x-3.6, x+3.6, 4.05, .06, 1.35, .55, ("render#c0503a", "render#ece7da"), .2, .40))]
    return out+fine([block(x-.35, x+.35, .85, 1.75, -.085, -.08, "enamel#2a3a34") for x in (-10.5,)]+[sign("cup", 4.75, 5.45, 3.2, 3.9, -.06, GREEN_)])

def union_stair():
    """One flight outside, from the deck to the terrace, on two beams of timber."""
    foot, high, z = table("UNION_STAIR"); y0, y1 = .4, 8.42; n = 44; out = []; at = lambda k: (foot+(high-foot)*k, y0+(y1-y0)*k)
    for s in (.06, 1.64): a, b = at(0), at(1); out.append(beam((a[0]+.2, a[1]-.22, z+s), (b[0], b[1]-.42, z+s), .10, .42, GLULAM))
    out += fine([block(foot-(foot-high)*(i+1)/n-.02, foot-(foot-high)*i/n+.0, y0+(y1-y0)*(i+1)/n-.05, y0+(y1-y0)*(i+1)/n, z+.11, z+1.59, "boards#a08563") for i in range(n)])+coarse(_part([[(foot, y0, z+1.6), (foot, y0, z+.1), (high, y1, z+.1), (high, y1, z+1.6)][::-1], [(foot, y0-.02, z+1.6), (foot, y0-.02, z+.1), (high, y1-.02, z+.1), (high, y1-.02, z+1.6)]], "boards#a08563"))
    out += [block(high-1.6, high, y1-.30, y1, z-.05, z+1.7, "boards#a08563"), block(high-1.5, high-1.26, .4, y1-.3, z+1.35, z+1.59, GLULAM), block(high-.34, high-.1, .4, y1-.3, z+1.35, z+1.59, GLULAM)]
    for s in (.02, 1.68):
        posts = [at(k/8) for k in range(9)]; out += [block(x-.02, x+.02, y-.1, y+1.02, z+s-.02, z+s+.02, "steel#9aa0a2") for x, y in posts]+[beam((foot, y0+.98, z+s), (high, y1+.98, z+s), .06, .045, GLULAM)]+fine([cyl((foot, y0+h, z+s), (high, y1+h, z+s), .006, "steel#9aa0a2", sides=4, bevel=0) for h in (.2, .36, .52, .68, .84)])
    return out+glass_rail((high-1.6, y1, z+1.68), (high, y1, z+1.68))+glass_rail((high-1.6, y1, z+.0), (high-1.6, y1, z+1.68))

# ---- the research town

def laboratory(floors, W, seed):
    """Laboratories behind a porch of glued timber as long as they are: a deep roof, blades against the sun, benches seen through the glass."""
    top = .2+3.9*floors; w = Wall("TIMBER", W, "lab"); d = table("LAB_DOOR")[W]; x = -W/2+w.bay*(d+.5); out = []; doors = (d-1, d, d+1)
    out += moved(timber(w, {j: "lab" if j != floors-1 else "office" for j in range(floors)}, -3., top, skip=doors, over=range(floors)), 0, 0, -2.6)
    out += moved([glass_door(x, w.bay*3-.18, 2.66, .2, -.05, SLIM, 4)]+[face(x-w.bay*1.5, x+w.bay*1.5, -3., .2, 0, "concrete#8f8a80")]+[pane(rect(x-w.bay*1.5, x+w.bay*1.5, 2.86, w.window(0, 0)[3]), w, -.11, "lab")]+[block(x-w.bay*1.5, x+w.bay*1.5, 2.83, 2.93, -.1, .04, SLIM)], 0, 0, -2.6)
    out += moved(timber(w, {j: "lab" for j in range(floors)}, -3., top), 0, 0, -20, 180)
    # Its ends are rendered, with a stair lit behind frosted glass.
    for s in (-1, 1):
        e = Wall("TIMBER", 3.); f = [wall_(a, b, -3., top, 0, "render:wall", 1.5) for a, b in ((-8.7, -1.5), (1.5, 8.7))]+timber(e, {j: "frosted" for j in range(floors)}, -3., top, boards=GLULAM)
        out += moved(f, s*W/2, 0, -11.3, s*90)
    # The porch.
    n = table("LAB_BAYS")[W]; out += eaves(-W/2-.8, W/2+.8, -20.8, 0, top)+rafters(-W/2-.6, W/2+.6, -2.6, -.05, top, 2.)
    for i in range(n+1):
        u = -W/2+(W-.24)*i/n+.12; out += [block(u-.12, u+.12, -.3, top+.02, -.62, -.36, GLULAM), block(u-.16, u+.16, -3., -.28, -.66, -.32, "concrete#a39d92")]
        out += fine([block(u-.045, u+.045, 3.9*j+3.2, 3.9*j+3.42, -2.6, -.5, GLULAM) for j in range(floors)]+[block(u-.14, u+.14, -.3, .18, -.64, -.34, "enamel#3a4043", .005)])
    out += [block(-W/2, W/2, top-.36, top+.02, -.60, -.38, GLULAM)]
    # The way in: steps, a canopy with the name of the place, a lamp under it.
    out += door_steps(x, 3.2, .2, -2.62)+[block(x-3.2, x+3.2, 3.36, 3.62, -2.6, -.05, "enamel#2f3a3e", .01), sign("laboratory", x-2.6, x+2.6, 3.66, 4.24, -.10, "enamel#2f3a3e"), block(x-2.6, x+2.6, 3.62, 4.28, -.16, -.11, "enamel#2f3a3e")]+[block(x+s*1.5-.35, x+s*1.5+.35, 3.33, 3.365, -1.6, -1.2, "lamp") for s in (-1, 1)]
    rack = table("LAB_RACK")[W]; out += bicycles(rack+.15, -1.6, 5, seed)
    # Shrubs along the foot of the glass, in beds of steel.
    for i, u in enumerate(table("LAB_BEDS")[W]): out += [block(u-2.1, u+2.1, -1., .30, -2.55, -2.0, "steel#8c5a3c")]+leaves_(u-2., u+2., -2.5, -2.05, .28, seed+i, .24, .62)
    # Plant, flues and a rail on the roof.
    out += [block(-W*.24, W*.16, top+.42, top+3.12, -15, -8, "enamel#9da2a0")]+fine([block(-W*.24-.03, W*.16+.03, top+.75+.30*k, top+.83+.30*k, -8.02, -7.95, "enamel#bcc1be") for k in range(7)])
    for i in range(3): out += [cyl((W*(.22+.05*i), top+.4, -11), (W*(.22+.05*i), top+4.6, -11), .32, "steel#aeb4b6", sides=10, bevel=0)]+fine([lathe([(.33, 0), (.36, .05), (.33, .10)], "steel", 10).move(W*(.22+.05*i), top+y, -11) for y in (1.4, 4.4)])
    return out

@prop
def lab_a(): return laboratory(3, 64., 1)
@prop
def lab_b(): return laboratory(4, 46., 2)

def ribbed(x0, x1, y0, y1, z, mat, every=.5):
    """Profiled steel: a rib each half metre."""
    n = max(1, round((x1-x0)/every)); s = (x1-x0)/n; f = []
    for i in range(n): a = x0+s*i; f += [[(a, y0, z), (a+s*.56, y0, z), (a+s*.56, y1, z), (a, y1, z)], [(a+s*.56, y0, z), (a+s*.66, y0, z+.05), (a+s*.66, y1, z+.05), (a+s*.56, y1, z)], [(a+s*.66, y0, z+.05), (a+s*.90, y0, z+.05), (a+s*.90, y1, z+.05), (a+s*.66, y1, z+.05)], [(a+s*.90, y0, z+.05), (a+s, y0, z), (a+s, y1, z), (a+s*.90, y1, z+.05)]]
    far = [[(x0+s*(i+.66), y0, z+.03), (x0+s*(i+.9), y0, z+.03), (x0+s*(i+.9), y1, z+.03), (x0+s*(i+.66), y1, z+.03)] for i in range(n)]
    return fine(_part(f, mat, Y, 20.))+coarse(face(x0, x1, y0, y1, z, mat, Y), _part(far, mat, Y))

@prop
def works():
    STEEL, YELLOW = "enamel#bfc6c4", "enamel#c9962e"; Z0 = -2.4; out = []; doors = table("SHED_DOORS"); ends = [-20.]+[e for x in doors for e in (x, x+5)]+[20.]
    for a, b in zip(ends[::2], ends[1::2]): out += moved(ribbed(a, b, -.1, 8., 0, STEEL), 0, 0, Z0)
    out += [block(a, b, -3., .5, Z0-.1, Z0+.09, "concrete#a39d92") for a, b in zip(ends[::2], ends[1::2])]
    for n, x in enumerate(doors):
        up = 3.1 if n == 1 else 0.; room = Wall("own", 5., "lab", cell=(5., 5.), foot=0., on=(0, 1, 0, 1))
        out += moved(ribbed(x, x+5, 5., 8., 0, STEEL), 0, 0, Z0)+[block(x-.12, x+.02, -.5, 5.1, Z0-.1, Z0+.12, YELLOW), block(x+4.98, x+5.12, -.5, 5.1, Z0-.1, Z0+.12, YELLOW), block(x-.12, x+5.12, 5., 5.42, Z0-.1, Z0+.30, "enamel#3f4b50")]
        out += fine([_part([q for k in range(int((5-up)/.20)) for y in (up+.20*k,) for q in ([(x, y, Z0-.10), (x+5, y, Z0-.10), (x+5, y+.15, Z0-.05), (x, y+.15, Z0-.05)], [(x, y+.15, Z0-.05), (x+5, y+.15, Z0-.05), (x+5, y+.20, Z0-.10), (x, y+.20, Z0-.10)])], "enamel#6f8086", X, 20.), block(x, x+5, up, up+.12, Z0-.12, Z0-.02, "enamel#3f4b50")])+coarse(face(x, x+5, up, 5, Z0-.07, "enamel#6f8086"))
        if up: out += [p.move(x+2.5, 0, Z0) for p in [pane(rect(-2.5, 2.5, 0, 5), room, -.35)]]+[floor_(x, x+5, Z0-.36, Z0+.1, .02, "concrete#8f8a80"), block(x-.12, x, 0, 5, Z0-.40, Z0-.1, "enamel#6f8086"), block(x+5, x+5.12, 0, 5, Z0-.40, Z0-.1, "enamel#6f8086")]
        out += [block(x, x+5, -3., .02, Z0-.12, Z0+.10, "concrete#8f8a80")]
    out += [block(-3.1, 3.1, 6.62, 7.42, Z0+.06, Z0+.12, "enamel#23303a"), sign("Workshop", -3., 3., 6.70, 7.34, Z0+.128, "enamel#23303a")]+[lathe([(0, 0), (.30, 0), (.16, .20), (.05, .26), (0, .26)], "enamel#3f4b50", 10).move(x, 5.05, -1.5) for x in (-7, 6.2)]+[lathe([(0, 0), (.22, 0)][::-1], "lamp", 8).move(x, 5.045, -1.5) for x in (-7, 6.2)]
    # The other walls, a band of windows high in each.
    for x, z, turn, W, skip in ((0, -26, 180, 40., 0), (-20, -14.2, -90, 23.6, 1), (20, -14.2, 90, 23.6, 1)):
        w = Wall("own", W-4, "lab", cell=(2., 1.5), foot=5.2, on=(0, 1, 0, 1)); f = ribbed(-W/2, W/2, .4, 5.2, 0, STEEL)+ribbed(-W/2, W/2, 6.7, 8., 0, STEEL)+[pane(rect(-W/2+2, W/2-2, 5.2, 6.7), w, -.05), face(-W/2, -W/2+2, 5.2, 6.7, 0, STEEL), face(W/2-2, W/2, 5.2, 6.7, 0, STEEL), block(-W/2, W/2, -3., .5, -.1, .09, "concrete#a39d92"), grille(-W/2+2, W/2-2, 5.2, 6.7, .0, round((W-4)/2), 1, SLIM, .07)]
        if skip: f += [_part([[(-W/2, 8., 0), (W/2, 8., 0), (0, 10.4, 0)]], STEEL, Y)]+fine([block(-1.3+.0, 1.3, 8.5+.17*k, 8.56+.17*k, 0, .06, "enamel#6f8086") for k in range(6)])+[block(-W/2+3, -W/2+4., 0, 2.2, 0, .06, "enamel:accent")]
        out += moved(f, x, 0, z, turn)
    # The roof: ribbed too, with ventilators on the ridge and the pipes of the dust collector.
    for s in (-1, 1):
        a, b = (-14.2+s*12.1, 7.95), (-14.2, 10.42); f = [slope((-20.15, a[1], a[0]), (20.15, a[1], a[0]), (20.15, b[1], b[0]), (-20.15, b[1], b[0]), "enamel#7d8483", .1, "enamel#5c6365")]; out += f
        out += fine([beam((-20+.8*i, a[1]+.01, a[0]), (-20+.8*i, b[1]+.01, b[0]), .09, .05, "enamel#868d8c") for i in range(51)])
    out += [block(x-1.4, x+1.4, 10.2, 11., -14.9, -13.5, "enamel#8f9695") for x in (-10, 0, 10)]+[prism([(-14.2-1., 11.), (-14.2+1., 11.), (-14.2, 11.45)], x-1.6, x+1.6, "enamel#7d8483") for x in (-10, 0, 10)]
    DUCT = "steel#aeb4b6"; out += [cyl((15, 9., -17.5), (15, 13.2, -17.5), .45, DUCT, sides=12, bevel=0), lathe([(.45, 0), (.70, .1), (.70, .3), (.08, .75), (0, .75)], DUCT, 12).move(15, 13.1, -17.5), sweep(bend([(15, 11.2, -17.5), (15, 11.2, -9.2), (15, 8.6, -6.8)], .8, 4), [(.28*math.cos(math.tau*k/8), .28*math.sin(math.tau*k/8)) for k in range(8)], DUCT)]
    # The canopy, a crane's rail under it, and its hoist.
    out += slope((-20, 5.55, 0), (20, 5.55, 0), (20, 6.35, Z0), (-20, 6.35, Z0), "enamel#7d8483", .08, "enamel#c4c8c4")+[block(-20.05, 20.05, 5.32, 5.56, -.08, .02, "enamel#3f4b50")]
    for i in range(6): x = -19.85+7.94*i; out += [block(x-.08, x+.08, -3., 5.5, -.25, -.09, "enamel#3f4b50"), beam((x, 5.3, -.15), (x, 6.1, Z0), .10, .14, "enamel#3f4b50")]
    out += [block(-19.4, 19.4, 4.78, 4.84, -1.13, -.97, YELLOW), block(-19.4, 19.4, 5.0, 5.06, -1.13, -.97, YELLOW), block(-19.4, 19.4, 4.84, 5.0, -1.07, -1.03, YELLOW), block(.7, 1.5, 4.3, 4.8, -1.25, -.85, "enamel#3f4b50", .02)]+fine([block(.75, 1.45, 4.35, 4.6, -.86, -.84, YELLOW), cyl((1.1, 2.9, -1.05), (1.1, 4.3, -1.05), .014, "steel", sides=6, bevel=0), cyl((1.0, 2.9, -1.05), (1.0, 4.3, -1.05), .014, "steel", sides=6, bevel=0), block(.95, 1.15, 2.7, 2.95, -1.12, -.98, YELLOW, .02), sweep([(1.05, 2.72, -1.05), (1.05, 2.58, -1.05), (1.13, 2.50, -1.05), (1.18, 2.58, -1.05)], [(.018*math.cos(math.tau*k/6), .018*math.sin(math.tau*k/6)) for k in range(6)], "steel")])
    # What waits by the door.
    for i, ((x, y, z), (a, b, c)) in enumerate(table("SHED_CRATES")[:2]): out += crate(x, x+a, y+1.05, y+b, z, z+c)
    (x, y, z), (a, b, c) = table("SHED_CRATES")[2]; out += bicycles(x+.1, z+c/2, 7, 5)
    return out

def crate(x0, x1, y0, y1, z0, z1):
    """A packing case of planks between battens."""
    PINE = "boards#b39468"; out = [block(x0+.03, x1-.03, y0, y1-.03, z0+.03, z1-.03, PINE)]; w, d = x1-x0, z1-z0
    out += fine([block(x, x+.09, y0, y1, z, z+.03, PINE) for x in (x0, x1-.09, (x0+x1)/2-.045) for z in (z0, z1-.03)]+[block(x, x+.03, y0, y1, z, z+.09, PINE) for z in (z0, z1-.09) for x in (x0, x1-.03)]+[block(x0+.09, x1-.09, y, y+.09, z1-.028, z1-.002, PINE) for y in (y0, y1-.09)])
    return out+fine([block(x0+.2, x0+.5, y1-.55, y1-.3, z1-.031, z1-.024, "render#e8e4d8")])

# ---- the school and the clinic

@prop
def school():
    out = []; W = Wall("BRICK", 68., "office"); hidden = lambda x: x < -21.6 or x > 13.6; BRICK_ = "brick#99604a"; CREAM = "render#f0dbae"; f = []; holes = []
    # The house, of render: wide windows, a panel of colour under each of the upper ones, and glass doors in the middle.
    for i, j in W.windows(2):
        h = W.window(i, j); x = (h[0]+h[1])/2
        if hidden(x) or j == 0 and abs(x) < 2.4: continue
        holes.append(rect(*h)); f += schoolroom(W, h, 3, i*3+j)+[sill(h[0]-.06, h[1]+.06, h[2], "render#ece7da")]
        if j: f.append(block(h[0], h[1], 4.0, h[2]-.12, -.02, .035, "render#"+table("SCHOOL_PANELS")[i % 3], .01))
    f += cut(rect(-34, 34, .3, 7.8), holes+[rect(-2.1, 2.1, .52, 3.02)], CREAM, 0, .12, "render#ece7da")+[face(-34, a, -1.5, .52, .03, BRICK_) if a < 0 else face(a, 34, -1.5, .52, .03, BRICK_) for a in (-2.1, 2.1)]+[face(-2.1, 2.1, -1.5, .3, .03, BRICK_), mould(scaled(STRING, 1.4), -22, 14, 7.42, 0, "render#ece7da")]
    f += glass_door(0, 4.2, 2.5, .52, -.05, "joinery:accent", 4)
    out += moved(f, 0, 0, -34)
    b = []; holes = []
    for i, j in W.windows(2): h = W.window(i, j); holes.append(rect(*h)); b += [bars(*h, -.08, "joinery:accent", .06, .05, 2, 2), pane(rect(*h), W, -.10)]
    out += moved(b+cut(rect(-34, 34, .5, 7.8), holes, CREAM, 0, .12, "render#ece7da")+[face(-34, 34, -1.5, .52, .03, BRICK_), gutter(-34.2, 34.2, 7.55, .42)], 0, 0, -46, 180)
    for s in (-1, 1): out += moved([wall_(-6, 6, -1.5, 7.8, 0, CREAM), _part([[(-6, 7.8, 0), (6, 7.8, 0), (0, 11.6, 0)]], CREAM), disc(0, 9.1, .02, 0, .55, 18, "enamel#2b3a40"), disc(0, 9.1, .04, .55, .72, 18, "render#ece7da")], s*34, 0, -40, s*90)
    for s in (-1, 1): z = -40+s*6.45; out += slope((-34.2, 7.52, z), (34.2, 7.52, z), (34.2, 11.62, -40), (-34.2, 11.62, -40), "pantile", .1, "joinery#ece7da")
    out += [prism([(-.18, -.10), (.18, -.10), (.08, .12), (-.08, .12)], -34.2, 34.2, "pantile").move(0, 11.62, -40)]
    # The porch, and the turret over it.
    out += [block(-3.2, 3.2, 3.5, 3.8, -34, -31.4, "joinery#ece7da", .02), block(-2.6, 2.6, 3.82, 4.46, -31.52, -31.46, "joinery:accent"), sign("School", -2.5, 2.5, 3.86, 4.42, -31.45, "joinery:accent")]+[block(x-.08, x+.08, -1.5, 3.5, -31.68, -31.52, "joinery#ece7da", .01) for x in (-2.8, 2.8)]+door_steps(0, 4.6, .51, -34.05, "ashlar#b7a98c", .32, 1.1)+moved(_hanging(0, 3.5, -32.6, 1.2), 0)
    t = []
    for q in range(4):
        g = [wall_(-1.9, 1.9, 9.6, 13.5, 1.9, "joinery#ece7da", .5), mould(scaled(CORNICE, .6), -1.9, 1.9, 13.25, 1.9, "joinery#ece7da", (1, 1)), mould(STRING, -1.9, 1.9, 10.6, 1.9, "joinery#ece7da", (1, 1))]+[p.move(0, 12., 1.91) for p in clock(.80)]
        g += [block(-1.5, -1.3, 13.6, 15.7, 1.3, 1.5, "joinery#ece7da"), block(-1.9, 1.9, 15.6, 15.82, 1.55, 1.95, "joinery#ece7da")]+fine(loft(under(tudor(-1.3, 1.3, 13.7, 15.6, .8)), 1.42, under(tudor(-1.3, 1.3, 13.7, 15.6, .8)), 1.38, "joinery#ece7da"), rail((-1.3, 13.62, 1.4), (1.3, 13.62, 1.4), .6, "joinery#ece7da", .3, .04))
        g += slope((-2.1, 15.7, 2.1), (2.1, 15.7, 2.1), (0, 18.4, 0), (0, 18.4, 0), "concrete#7fa899", .06, "joinery#ece7da"); t += moved(g, 0, 0, 0, 90*q)
    t += [floor_(-1.9, 1.9, -1.9, 1.9, 13.62, LEAD), lathe([(.10, 18.3), (.18, 18.5), (0, 18.7)], GOLDEN, 8), cyl((0, 18.6, 0), (0, 19.6, 0), .02, IRON, sides=6, bevel=0)]+[p.move(0, 14.15, 0) for p in bell(.52)]+[beam((-1.4, 15.28, 0), (1.4, 15.28, 0), .12, .14, OAK)]
    out += moved(t, 0, 0, -40)
    # A wing of brick to either side, its classrooms behind wide windows that the children have stuck paper on.
    for x0, x1, z0, z1 in ((-34, -22, -34, -10), (14, 34, -34, -14)):
        for (x, z, turn, w_wide) in (((x0+x1)/2, z1, 0, x1-x0), (x1, (z0+z1)/2, 90, z1-z0), (x0, (z0+z1)/2, -90, z1-z0)):
            w = Wall("BRICK", w_wide, "office"); g = []; hs = []
            for i, j in w.windows(2): h = w.window(i, j); hs.append(rect(*h)); g += schoolroom(w, h, 3, i*5+j+int(x))+[sill(h[0]-.08, h[1]+.08, h[2], "ashlar#c9bfa8")]+fine([_part([[(h[0]-.1+(h[1]-h[0]+.2)*k/9+.01, h[3], .012), (h[0]-.1+(h[1]-h[0]+.2)*(k+1)/9-.01, h[3], .012), (h[0]-.1+(h[1]-h[0]+.2)*(k+1)/9-.01, h[3]+.24, .012), (h[0]-.1+(h[1]-h[0]+.2)*k/9+.01, h[3]+.24, .012)] for k in range(9)], "brick#b0755a", Y)])
            H = w_wide/2; g += cut(rect(-H, H, -1.5, 8.9), hs, BRICK_, 0, .12)+[block(-H-.02, H+.02, 8.62, 9.02, -.36, .12, "ashlar#c9bfa8"), mould(STRING, -H, H, 4.06, 0, "ashlar#c9bfa8", (1, 1)), face(-H, H, -1.5, .35, .03, "ashlar#a79f90")]
            out += moved(g, x, 0, z, turn)
        out += [floor_(x0, x1, z0, z1, 8.75, "felt#8c8880"), downpipe(x0+.3 if x0 > 0 else x1-.3, 0, 8.5, z1+.09)]
        out += [block(x0+3, x0+7, 8.75, 9.9, z0+5, z0+8, "enamel#9da2a0")]
    out += school_yard()
    return out

def schoolroom(wall, hole, lights, seed):
    """A wide window in a painted frame, with cut paper stuck on the inside of the glass."""
    x0, x1, y0, y1 = hole; out = [bars(x0, x1, y0, y1, -.07, "joinery:accent", .07, .06, lights, 1)]+[pane(rect(x0, x1, y0, y1), wall, -.10)]+fine(block(x0, x1, y0+(y1-y0)*.68, y0+(y1-y0)*.68+.05, -.09, -.045, "joinery:accent"))
    r = random.Random(seed)
    if r.random() < (.75 if lights > 1 else .25):
        for _ in range(r.randint(2, 5)):
            x, y, s = r.uniform(x0+.2, x1-.2), r.uniform(y0+.15, y0+(y1-y0)*.55), r.uniform(.07, .12); c = r.choice(["render#d9503f", "render#e0b03a", "render#4a8fb0", "render#6aa05a", "render#e8e4d8"])
            n = r.choice([5, 8, 12]); star = [(x+s*(1 if k % 2 == 0 or n == 12 else .5)*math.sin(math.tau*k/(2*n if n != 12 else 12)), y+s*(1 if k % 2 == 0 or n == 12 else .5)*math.cos(math.tau*k/(2*n if n != 12 else 12))) for k in range(2*n if n != 12 else 12)][::-1]
            out += fine(_part([[(*p, -.094) for p in star]], c))
    return out

def yard_seat():
    """A plain bench of slats, its front at z = 0, whose legs go on down into the ground."""
    WOOD = "boards#a98a66"; return [block(-.92, .92, .41, .45, -.16-.15*i, -.03-.15*i, WOOD, .006) for i in range(4)]+[block(x-.03, x+.03, -.7, .42, -.58, -.05, "enamel#3a4145") for x in (-.7, .7)]

def school_yard():
    out = []; BRICK_ = "brick#99604a"; COPE = "ashlar#c9bfa8"
    for x0, x1 in ((-34, -3.2), (3.2, 34)):
        out += [block(x0, x1, -1.2, .82, -.58, -.22, BRICK_), prism([(-.66, .82), (-.14, .82), (-.14, .88), (-.40, .96), (-.66, .88)], x0, x1, COPE)]
        out += rail((x0+.1, .93, -.40), (x1-.1, .93, -.40), .62, "enamel:accent", .15, .018, .03, .06)
        n = round((x1-x0)/6); out += [block(x0+(x1-x0)*i/n-.24, x0+(x1-x0)*i/n+.24, -1.2, 1.05, -.66, -.14, BRICK_) for i in range(1, n)]+fine([block(x0+(x1-x0)*i/n-.28, x0+(x1-x0)*i/n+.28, 1.05, 1.13, -.70, -.10, COPE, .01) for i in range(1, n)])
    for s in (-1, 1):
        out += [block(s*3.4-.3, s*3.4+.3, -1.2, 1.95, -.70, -.10, BRICK_), block(s*3.4-.37, s*3.4+.37, 1.95, 2.07, -.77, -.03, COPE, .012), lathe([(.10, 0), (.08, .06), (.22, .22), (.22, .32), (.10, .50), (0, .54)], COPE, 12).move(s*3.4, 2.07, -.4)]
        # The gate stands open, back against the railings.
        g = rail((0, .05, 0), (2.6, .05, 0), 1.35, "enamel:accent", .13, .018, .035, .10); out += moved(g, s*3.15 if s > 0 else -3.15, 0, -.74, 0 if s > 0 else 180)
    for i, b in enumerate(table("SCHOOL_BEDS")): out += bed(b, 60+i)
    for x, turn, z in table("SCHOOL_SEATS"): out += moved(yard_seat(), x, 0, z, turn)
    # A hoop on a post, and a frame to climb.
    x, z = table("SCHOOL_HOOP")[0]; h = [cyl((0, -1., 0), (0, 3.3, 0), .07, "enamel#3a4145", sides=10, bevel=0), beam((0, 3.2, 0), (0, 3.2, .75), .08, .10, "enamel#3a4145"), block(-.60, .60, 2.95, 3.75, .75, .79, "render#ece7da"), ring(-.24, .24, 3.05, 3.40, .796, .04, "render#d9503f"), ring(-.60, .60, 2.95, 3.75, .794, .04, "render#d9503f")]
    hoop = lambda n: sweep([(.225*math.cos(math.tau*k/n), 3.05, 1.06+.225*math.sin(math.tau*k/n)) for k in range(n)], [(-.012, 0), (0, -.012), (.012, 0), (0, .012)], "enamel#d9662f", True); h += fine(hoop(16))+coarse(hoop(6))
    h += fine([_part([q for k in range(10) for a, b in ((math.tau*k/10, math.tau*(k+1)/10),) for q in ([(.21*math.cos(a), 3.04, 1.06+.21*math.sin(a)), (.21*math.cos(a)+.012, 3.04, 1.06+.21*math.sin(a)), (.13*math.cos(b)+.012, 2.66, 1.06+.13*math.sin(b)), (.13*math.cos(b), 2.66, 1.06+.13*math.sin(b))],) for q in (q, q[::-1])], "render#ece7da")])
    out += moved(h, x, 0, z, -90)
    (x, y, z), (a, b, c) = table("SCHOOL_FRAME")[0]; WOOD = "boards#a98a66"; m = z+c/2
    for u in (x+.1, x+a/2, x+a-.1): out += [beam((u, -.8, z+.1), (u, 2.15, m-.45), .11, .11, WOOD), beam((u, -.8, z+c-.1), (u, 2.15, m+.45), .11, .11, WOOD)]
    out += [beam((x, 2.1, m+k*.45), (x+a, 2.1, m+k*.45), .11, .12, WOOD) for k in (-1, 1)]+[cyl((x+.1+(a-.2)*i/12, 2.18, m-.45), (x+.1+(a-.2)*i/12, 2.18, m+.45), .02, "enamel#d0a13a", sides=6, bevel=0) for i in range(13)]
    out += [cyl((x+a/2+.05, .35+.38*i, z+.1+(m-.45-z-.1)*(.35+.38*i+.8)/2.95), (x+a-.1, .35+.38*i, z+.1+(m-.45-z-.1)*(.35+.38*i+.8)/2.95), .02, ["enamel#d9503f", "enamel#4a8fb0"][i % 2], sides=6, bevel=0) for i in range(5)]
    return out+fine([cyl((x+.8+.5*i, 2.1, m+.45), (x+.8+.5*i, .55, m+.7), .014, "boards#c9b48a", sides=5, bevel=0) for i in range(5)])

@prop
def clinic():
    out = []; TOP, LOW = 8.1, 4.3; CALM = "boards#a08568"; long, deep, low, side = Wall("TIMBER", 56.), Wall("TIMBER", 16.), Wall("TIMBER", 18.), Wall("TIMBER", 12.)
    out += moved(timber(long, {0: "lobby", 1: "office"}, -1.5, TOP, boards=CALM, over=(1,), skip=(17, 18, 19)), 0, 0, -14)+moved(timber(long, {0: "office", 1: "office"}, -1.5, TOP, boards=CALM), 0, 0, -30, 180)
    for s in (-1, 1): out += moved(timber(deep, {0: "office", 1: "frosted"}, -1.5, TOP, boards=CALM), s*28, 0, -22, s*90)
    out += moved(timber(low, {0: "office"}, -1.5, LOW, boards=CALM, over=(0,)), -19, 0, -2)+moved(timber(side, {0: "lobby"}, -1.5, LOW, boards=CALM), -10, 0, -8, 90)+moved(timber(side, {0: "frosted"}, -1.5, LOW, boards=CALM), -28, 0, -8, -90)
    out += eaves(-28.7, 28.7, -30.7, -13.3, TOP, .36)+rafters(-28.6, 28.6, -14, -13.35, TOP, 2.)+eaves(-28.7, -9.3, -14.7, -1.3, LOW, .36)+rafters(-28.6, -9.4, -2, -1.35, LOW, 2.)
    # A canopy on slim posts, wide enough for a car to set somebody down under it.
    H = long.bay*1.5; out += eaves(-7, 7, -14, -5.6, 3.5, .32)+fine([block(-6.9, 6.9, 3.34, 3.56, z-.05, z+.05, GLULAM) for z in (-6.4, -8.3, -10.2, -12.1)])
    for u, z in table("CLINIC_POSTS"): out += [block(u-.09, u+.09, .0, 3.5, z-.09, z+.09, GLULAM, .01), block(u-.13, u+.13, -1.5, .10, z-.13, z+.13, "concrete#a39d92")]
    out += [block(-3.2, 3.2, 3.84, 4.5, -5.72, -5.66, "render#ece7da"), sign("Clinic", -2.4, 3.1, 3.88, 4.46, -5.65, "render#ece7da")]+cross_(-2.75, 4.17, -5.65, .22)+[block(u-.4, u+.4, 3.47, 3.505, z-.12, z+.12, "lamp") for u in (-3.5, 0, 3.5) for z in (-9.2, -12.6)]
    out += moved([glass_door(0, H*2-.18, 2.66, .2, -.05, SLIM, 4), face(-H, H, -1.5, .2, 0, "concrete#8f8a80"), block(-H, H, 2.83, 2.93, -.1, .04, SLIM), pane(rect(-H, H, 2.86, long.window(0, 0)[3]), long, -.11)], 0, 0, -14)+door_steps(0, 4.6, .2, -14.02)
    out += [block(17, 19.4, 4.7, 7.1, -13.92, -13.84, "render#ece7da", .01)]+cross_(18.2, 5.9, -13.835, .95)
    for i, b in enumerate(table("CLINIC_BEDS")): out += bed(b, 80+i, "boards#8f7455")
    for u, turn, z in table("CLINIC_SEATS"): out += moved(yard_seat(), u, 0, z, turn)
    return out+[block(4, 14, TOP+.36, TOP+1.9, -25, -20, "enamel#9da2a0")]+fine([rail((-2.24, .2, -13.9), (-2.24, .2, -13.1), .9, "steel#9aa0a2", .4), rail((2.24, .2, -13.9), (2.24, .2, -13.1), .9, "steel#9aa0a2", .4)])

def cross_(x, y, z, r):
    w = r/3; return [_part([[(x-w, y-r, z+.02), (x+w, y-r, z+.02), (x+w, y+r, z+.02), (x-w, y+r, z+.02)], [(x-r, y-w, z+.025), (x+r, y-w, z+.025), (x+r, y+w, z+.025), (x-r, y+w, z+.025)]], "lamp#309468")]

if __name__ == "__main__": main()

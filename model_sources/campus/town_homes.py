"""Where people live, and the old town's shops: model_sources/campus/build.sh town homes [name ...]"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_kit import *
from town_kit import _part

WHITE = "render#e6e1d4"
STONE, GREY, IRON, SASH = "ashlar#cfc8ba", "ashlar#a39b8c", "enamel#"+DARK_, "joinery#"+WHITE_

# What a house's own details are made with.

def plate(outline, out, mat, z=0., thin=True):
    """A flat stone standing `out` from a wall at z, its outline anticlockwise. If it is thin, only its face is left further off."""
    face = [(x, y, z+out) for x, y in outline]; p = _part([face]+[[(*a, z), (*b, z), (*b, z+out), (*a, z+out)] for a, b in zip(outline, outline[1:]+outline[:1])], mat, None, 30.)
    if thin: p.mid = _part([face], mat); p.mid.piece = p.piece
    return p

def strips(rows, mat, grain=None):
    """Square bars of joinery without the sides that nobody sees: each (x0, x1, y0, y1, front, depth)."""
    faces = []
    for x0, x1, y0, y1, z, d in rows:
        faces.append([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)])
        if y1-y0 > x1-x0: faces += [[(x1, y0, z), (x1, y0, z-d), (x1, y1, z-d), (x1, y1, z)], [(x0, y0, z-d), (x0, y0, z), (x0, y1, z), (x0, y1, z-d)]]
        else: faces += [[(x0, y1, z), (x1, y1, z), (x1, y1, z-d), (x0, y1, z-d)], [(x0, y0, z-d), (x1, y0, z-d), (x1, y0, z), (x0, y0, z)]]
    return _part(faces, mat, grain, 30.)

def bars(x0, x1, y0, y1, z, mat, wide=.05, deep=.05, cols=1, rows=1, bar=.022, far=True):
    """town_kit.bars() at half the triangles: a frame round `cols` by `rows` panes, its middle at z."""
    f, w = z+deep/2, wide; up = [(x0, x0+w, y0, y1, f, deep), (x1-w, x1, y0, y1, f, deep)]; along = [(x0+w, x1-w, y0, y0+w, f, deep), (x0+w, x1-w, y1-w, y1, f, deep)]
    up += [(x-bar/2, x+bar/2, y0+w, y1-w, f-.008, deep-.016) for x in [x0+(x1-x0)*i/cols for i in range(1, cols)]]; along += [(x0+w, x1-w, y-bar/2, y+bar/2, f-.013, deep-.02) for y in [y0+(y1-y0)*i/rows for i in range(1, rows)]]
    return fine(strips(up, mat, Y), strips(along, mat, X))+(coarse(ring(x0, x1, y0, y1, f, w, mat)) if far else [])

def across(x0, x1, y0, y1, z, mat, ys=(), xs=(), w=.028):
    """The bars of a window that still show from further off."""
    return [] if not ys and not xs else coarse(_part([[(x0, y-w/2, z), (x1, y-w/2, z), (x1, y+w/2, z), (x0, y+w/2, z)] for y in ys]+[[(x-w/2, y0, z+.004), (x+w/2, y0, z+.004), (x+w/2, y1, z+.004), (x-w/2, y1, z+.004)] for x in xs], mat))

def casement(wall, at, z=-.08, mat="joinery:trim", leaves=2, rows=3, hole=None):
    """Windows that open like a door, side by side."""
    x0, x1, y0, y1 = hole or wall.window(*at); w = (x1-x0)/leaves; out = [bars(x0+w*i, x0+w*(i+1), y0, y1, z, mat, .048, .045, 1, rows, far=False) for i in range(leaves)]
    return out+coarse(ring(x0, x1, y0, y1, z+.022, .05, mat))+across(x0+.04, x1-.04, y0+.04, y1-.04, z+.016, mat, (), [x0+w*i for i in range(1, leaves)], .08)+[pane(rect(x0, x1, y0, y1), wall, z-.03)]

def ledge(x0, x1, y, mat=STONE, out=.09, high=.09):
    """A window sill."""
    f = sill(x0, x1, y, mat, out, high); f.mid = _part([[(x0, y-high, out), (x1, y-high, out), (x1, y, out), (x0, y, out)], [(x0, y, out), (x1, y, out), (x1, y, 0.), (x0, y, 0.)], [(x0, y-high, 0.), (x1, y-high, 0.), (x1, y-high, out), (x0, y-high, out)]], mat); f.mid.piece = f.piece
    return f if y < 3. else f.mid

def lathe(profile, mat="metal", sides=32, grain=None):
    """kit.lathe, which has to guess the outside of a shape that is open at an end and may guess wrong: here `profile` is told from the
    foot up, and what is on its right is outside."""
    if profile[-1][1] < profile[0][1]: profile = profile[::-1]
    at = lambda r, y, i: (r*math.cos(2*math.pi*i/sides), y, r*math.sin(2*math.pi*i/sides))
    return _part([[at(*a, i), at(*b, i), at(*b, i+1), at(*a, i+1)] for a, b in zip(profile, profile[1:]) for i in range(sides)], mat, grain or Y, 35.)

def rod(a, b, r, mat=IRON, sides=6, far=3):
    """A round bar without ends, on which cyl() spends most of its triangles."""
    a, b = Vector(a), Vector(b); u = (b-a).normalized(); s = u.cross(Y if abs(u.y) < .9 else X).normalized(); t = u.cross(s)
    def tube(n): ring_ = [(s*math.cos(2*math.pi*i/n)+t*math.sin(2*math.pi*i/n))*r for i in range(n)]; return _part([[a+p, a+q, b+q, b+p] for p, q in zip(ring_, ring_[1:]+ring_[:1])], mat, u, 80.)
    p = tube(sides); p.mid = tube(far); p.mid.piece = p.piece; return p

def wire(points, r, mat=IRON, closed=False, sides=4):
    """Bent iron."""
    pts = points+points[:1] if closed else points; return [rod(a, b, r, mat, sides) for a, b in zip(pts, pts[1:])]

def hoop(x, y, z, r, thick=.008, n=8, mat=IRON): return wire([(x+r*math.cos(2*math.pi*i/n), y+r*math.sin(2*math.pi*i/n), z) for i in range(n)], thick, mat, True, 3)

def surround(outline, hole, out, mat, deep=.20):
    """A wall face standing `out` before the wall, with one opening in it."""
    return sheet(outline, [hole], mat, out, deep)+[_part([[(*a, 0.), (*b, 0.), (*b, out), (*a, out)] for a, b in zip(outline, outline[1:]+outline[:1])], mat)]

def gauged(x0, x1, y, high=.27, splay=.10, n=9, mat="render:wall#e8e2dc", key=STONE):
    """A flat arch of rubbed bricks, splayed, round a keystone."""
    at = lambda f, up: (x0-splay*up+(x1-x0+2*splay*up)*f, y+high*up); out = []
    for i in range(n):
        a, b = i/n+.004, (i+1)/n-.004
        if i != n//2: out.append(plate([at(a, 0), at(b, 0), at(b, 1), at(a, 1)], .012, mat if i % 2 else mat.split("#")[0]+"#dad4ce"))
    k = n//2; stone = plate([at(k/n, 0), at((k+1)/n, 0), (at((k+1)/n+.015, 1)[0], y+high+.06), (at(k/n-.015, 1)[0], y+high+.06)], .04, key)
    return fine(out)+coarse(plate([at(0, 0), at(1, 0), at(1, 1), at(0, 1)], .012, mat).mid)+[stone]

def turned_head(x0, x1, y1, rise=.14, deep=.24, n=9, mat="render:wall#e8e2dc", key=None):
    """The voussoirs of a flat curve over an opening made with arch(x0, x1, .., y1, rise)."""
    half = (x1-x0)/2; r = (half*half+rise*rise)/(2*rise); a = math.asin(min(half/r, 1.)); cx, cy = (x0+x1)/2, y1-r
    at = lambda f, up: (cx+(r+deep*up)*math.sin(a*(2*f-1)), cy+(r+deep*up)*math.cos(a*(2*f-1))); out = []
    for i in range(n):
        p, q = i/n+.005, (i+1)/n-.005; middle = key and i == n//2; up = 1.25 if middle else 1.
        out.append(plate([at(p, 0), at(q, 0), at(q, up), at(p, up)], .035 if middle else .012, key if middle else mat if i % 2 else mat.split("#")[0]+"#dad4ce"))
    return fine(out)+coarse(plate([at(0, 0), at(.5, 0), at(1, 0), at(1, 1), at(.5, 1), at(0, 1)], .012, mat).mid)

def light(wall, at, hole=None, z=-.10, mat="joinery:trim", cols=3, rows=2):
    """A sliding sash, its upper light before the lower. The bars that the plain model has are there further off too."""
    x0, x1, y0, y1 = hole or wall.window(*at); m = (y0+y1)/2
    return bars(x0, x1, m-.02, y1, z, mat, .045, .05, cols, rows, far=False)+bars(x0, x1, y0, m+.02, z-.04, mat, .045, .05, cols, rows, far=False)+coarse(ring(x0, x1, y0, y1, z+.02, .045, mat))+across(x0+.04, x1-.04, y0+.04, y1-.04, z+.012, mat, (m,), ((x0+x1)/2,))+[pane(rect(x0, x1, y0, y1), wall, z-.045)]

def planter(x0, x1, y, z=0., deep=.18, high=.16, mat="joinery:accent", flowers=("a8444a", "c77a86"), seed=0):
    """A box of flowers on a sill or a balcony, its back at z."""
    r = random.Random(seed*31+int(x0*100)); w = x1-x0; cx = (x0+x1)/2; n = max(3, round(w/.17)); out = []
    out += fine(box((w, high, deep), (cx, y+high/2, z+deep/2), mat, bevel=.008, segments=1), box((w+.03, .025, deep+.03), (cx, y+high, z+deep/2), mat, bevel=0))
    for i in range(n):
        x = x0+.08+(w-.16)*i/(n-1); out += fine(blob((x, y+high+r.uniform(.03, .08), z+deep*.5), r.uniform(.085, .115), r.choice(["leaves#5f7d40", "leaves#6d8a45", "leaves#557339"]), .75))
    for i in range(n+2):
        x = x0+.05+(w-.10)*(i+r.uniform(.2, .8))/(n+2); out += fine(blob((x, y+high+r.uniform(.05, .17), z+deep*r.uniform(.45, 1.)), r.uniform(.034, .05), "leaves#"+r.choice(flowers)))
    top = y+high+.13
    return out+coarse(box((w, high, deep), (cx, y+high/2, z+deep/2), mat, bevel=0), _part([[(x0, y+high, z+deep), (x1, y+high, z+deep), (x1-.05, top, z+deep*.5), (x0+.05, top, z+deep*.5)], [(x1, y+high, z), (x0, y+high, z), (x0+.05, top, z+deep*.5), (x1-.05, top, z+deep*.5)]], "leaves#7a7a45"))

def pot(x, z, r=.17, high=.32, mat="render#a5603f", y=0., bush=.24, leaf="leaves#5f7d40", flowers=None, seed=0, some=11, sides=14):
    """A clay pot and what grows in it."""
    w = random.Random(seed+int(x*70)); out = [lathe([(r*.72, 0), (r*.95, high*.82), (r*1.08, high*.82), (r*1.08, high), (r*.92, high), (r*.88, high-.03), (0, high-.03)], mat, sides).move(x, y, z)]
    out[0].mid = rod((x, y, z), (x, y+high, z), r*.95, mat, 5, 5); clump = blob((x, y+high+bush*.55, z), bush, leaf, .95, 2); clump.mid = blob((x, y+high+bush*.55, z), bush, leaf, .95, 1); out.append(clump)
    if flowers: out += fine([blob((x+bush*.85*math.cos(a)*c, y+high+bush*.55+bush*.8*s, z+bush*.85*math.sin(a)*c), .035, "leaves#"+w.choice(flowers)) for a, s, c in [(w.uniform(0, 6.28), s, math.sqrt(1-s*s)) for s in [w.uniform(.0, .95) for _ in range(some)]]])
    return out

def ball_(x, y, z, r, leaf):
    """What shears have been over."""
    def make(detail): p = blob((0, 0, 0), r, leaf, 1., detail); w = random.Random(int(r*900)); [setattr(v, "co", v.co.normalized()*r*w.uniform(.955, 1.035)) for v in p.bm.verts]; return p.move(x, y, z)
    p = make(3); p.mid = make(1); p.mid.piece = p.piece; return p

def bay_tree(x, z, y=0., high=1.55, ball=.27, tub="joinery:accent"):
    """A clipped bay in a square tub."""
    out = [box((.36, .36, .36), (x, y+.20, z), tub, bevel=.008, segments=1)]+fine([box((.40, .035, .40), (x, y+.38, z), tub, bevel=.006, segments=1)]+[box((.05, .42, .05), (x+a*.17, y+.21, z+b*.17), tub, bevel=.004, segments=1) for a in (-1, 1) for b in (-1, 1)]+[box((.33, .02, .33), (x, y+.37, z), "leaves#4a3a2c", bevel=0)])
    head = ball_(x, y+high-ball, z, ball, "leaves#55743a")
    return out+[rod((x, y+.36, z), (x, y+high-ball*1.6, z), .018, "boards#6a5340"), head]

def coping(line, x0, x1, high=.12, mat=STONE):
    """Stones over a party wall between x0 and x1, along `line`, (z, y) from the street to the back."""
    out = []
    for (z0, y0), (z1, y1) in zip(line, line[1:]):
        out += [[(x0, y0+high, z0), (x1, y0+high, z0), (x1, y1+high, z1), (x0, y1+high, z1)], [(x1, y0, z0), (x1, y1, z1), (x1, y1+high, z1), (x1, y0+high, z0)], [(x0, y1, z1), (x0, y0, z0), (x0, y0+high, z0), (x0, y1+high, z1)]]
    (z0, y0), (z1, y1) = line[0], line[-1]
    return _part(out+[[(x0, y0, z0), (x1, y0, z0), (x1, y0+high, z0), (x0, y0+high, z0)], [(x1, y1, z1), (x0, y1, z1), (x0, y1+high, z1), (x1, y1+high, z1)]], mat)

def eased(p, by=.8):
    """A bare wall with corners inside its edge too: shade is kept at corners, and from those under the eaves alone it would darken all of it."""
    bmesh.ops.inset_individual(p.bm, faces=p.bm.faces[:], thickness=by, use_even_offset=True); return p

def side_wall(x, line, mat="wall"):
    """The end of a house, `line` its outline as (z, y) from its foot at the back, over its roof, to its foot at the street."""
    return eased(_part([[(x, y, z) for z, y in (line if x > 0 else line[::-1])]], mat))

def hips(x0, x1, y, z=0., mat="pantile", r=.11):
    """Ridge tiles, which are one length further off."""
    return fine(ridge(x0, x1, y, z, mat, r))+coarse(_part([[(x0, y+r*math.sin(p), z+r*1.15*math.cos(p)), (x1, y+r*math.sin(p), z+r*1.15*math.cos(p)), (x1, y+r*math.sin(q), z+r*1.15*math.cos(q)), (x0, y+r*math.sin(q), z+r*1.15*math.cos(q))] for p, q in ((0, math.pi/2), (math.pi/2, math.pi))], mat, X))

def stack(x, y0, y1, z, w=.8, d=1.2, pots=4, mat="brick#8a5645"):
    """A chimney with its pots in a row along z."""
    out = [box((w, y1-y0, d), (x, (y0+y1)/2, z), mat, bevel=0), box((w+.10, .07, d+.10), (x, y1-.34, z), mat, bevel=0), box((w+.18, .15, d+.18), (x, y1-.04, z), mat, bevel=0)]+fine(box((w+.04, .05, d+.04), (x, y1+.05, z), "render#8f8a80", bevel=0))
    out += fine(box((w+.06, .16, d+.06), (x, y0+.10+(y1-y0)*.42, z), "enamel#84898b", bevel=0)) if y1-y0 > 5 else []
    for i in range(pots):
        p = lathe([(.12, 0), (.095, .09), (.09, .40), (.12, .44), (.12, .50), (.08, .50), (.075, .36)], "render#b0603c", 7).move(x, y1+.05, z+(i-(pots-1)/2)*.27); p.mid = rod((x, y1+.03, z+(i-(pots-1)/2)*.27), (x, y1+.55, z+(i-(pots-1)/2)*.27), .11, "render#b0603c", 4, 4); out.append(p)
    return out

def spout(x, y0, y1, z=.08, mat=IRON):
    """A downpipe, its hopper, its brackets and its shoe."""
    return [rod((x, y0+.12, z), (x, y1, z), .04, mat, 8, 4)]+fine([box((.13, .03, .10), (x, y0+.4+(y1-y0-.8)*i/3, z-.03), mat, bevel=0) for i in range(4)]+wire(bend([(x, y0+.16, z), (x, y0+.09, z), (x, y0+.05, z+.12)], .06, 2), .04, mat, sides=8)+[box((.20, .18, .15), (x, y1, z), mat, bevel=.01, segments=1), box((.24, .03, .18), (x, y1+.09, z), mat, bevel=0)])

def plinth(x0, x1, top, lights_=(), mat=GREY, out=.05, wall=None):
    """The foot of a wall, which goes down past any slope of the ground, with barred lights to the cellar at each of `lights_`."""
    holes = [rect(x-.42, x+.42, .05, top-.10) for x in lights_]; wall = wall or Wall("own", x1-x0, "store", cell=(x1-x0, 3.), foot=-1.5, on=(0, 1, 0, 1))
    parts = sheet(rect(x0, x1, -1.5, top), holes, mat, out, .14)+[_part([[(x0, top, out), (x1, top, out), (x1, top+.03, 0.), (x0, top+.03, 0.)], [(x1, -1.5, out), (x1, -1.5, 0.), (x1, top+.03, 0.), (x1, top, out)], [(x0, -1.5, 0.), (x0, -1.5, out), (x0, top, out), (x0, top+.03, 0.)]], mat)]
    for x in lights_: parts += [pane(rect(x-.42, x+.42, .05, top-.10), wall, -.07)]+fine([rod((x-.42+.84*i/6, .05, .02), (x-.42+.84*i/6, top-.10, .02), .011, IRON, 4) for i in range(1, 6)])
    return parts

def stoop(x, wide, count, rise=.15, going=.29, mat=STONE):
    """Steps to a door, on a block that goes down past any slope."""
    return steps(x-wide/2, x+wide/2, count, rise, going, mat)+[box((wide-.06, 1.2, going*count-.03), (x, -.59, (going*count-.03)/2), GREY, bevel=0)]

def handrail(x, y, z, high=.92, n=3, scroll=1):
    """An iron rail down a flight, from the door's sill at (y, .10) to the foot at z."""
    a, b = Vector((x, y, .08)), Vector((x, .02, z)); up = Y*high
    out = [rod(b, b+up, .020, IRON, 8, 4), rod(a+up, b+up, .017, IRON, 6), rod(a+Y*.12, b+Y*.12, .010, IRON, 4), rod(a, a+up, .014, IRON, 6)]
    out += fine([rod(a.lerp(b, i/(n+1)), a.lerp(b, i/(n+1))+up, .009, IRON, 4) for i in range(1, n+1)]+[lathe([(0, .10), (.030, .075), (.038, .045), (.030, .015), (.016, 0), (.026, -.02), (0, -.02)], IRON, 8).move(*(b+up))])
    return out

def rear(W, top, floors, doors=(0,), sill_y=.45, mat="wall#dedad6", trim="joinery:trim", style="TERRACE"):
    """The back of a house, plainer: sashes of two panes, a door to the garden, and the pipes."""
    back = Wall(style, W); out, holes = [], []
    for i, j in back.windows(floors):
        x0, x1, y0, y1 = back.window(i, j)
        if j == 0 and i in doors:
            m = (x0+x1)/2; holes.append(rect(m-.48, m+.48, sill_y, y1)); out += [leaf(m, sill_y, .92, 2.05, -.08, ((.09, .40),), brass=False), bars(m-.46, m+.46, sill_y+2.05, y1, -.07, trim, .05, .06, 2, 1), pane(rect(m-.46, m+.46, sill_y+2.05, y1), back, -.09)]
            out += fine(bars(m-.36, m+.36, sill_y+1.0, sill_y+1.95, -.045, "joinery:accent", .04, .02, 2, 2))+[pane(rect(m-.36, m+.36, sill_y+1.0, sill_y+1.95), back, -.05, "frosted")]
            out += stoop(m, 1.3, max(1, round(sill_y/.15)), .15, .255, GREY)+fine(box((.20, .05, .14), (m+.70, sill_y+2.04, .07), IRON, bevel=0), box((.15, .15, .10), (m+.70, sill_y+1.94, .05), "lamp", bevel=0))
        else: holes.append(rect(x0, x1, y0, y1)); out += [light(back, (i, j), None, -.08, trim, 2, 1), ledge(x0-.05, x1+.05, y0, GREY, .06, .08)]
    return out+sheet(rect(-W/2, W/2, -1.5, top), holes, mat, 0., .13)+[spout(W/2-.42, 0, top-.40), rod((-W/2+back.bay, .2, .09), (-W/2+back.bay, top+.7, .09), .05, IRON, 8, 4)]

def set_on(hole, wall, mat="joinery:trim", cols=2, rows=2, head=True):
    """A window whose frame stands on the wall, which needs no opening in it."""
    x0, x1, y0, y1 = hole; m, t = (x0+x1)/2, (y0+y1)/2
    out = fine(bars(x0, x1, y0, y1, .012, mat, .05, .05, cols, rows, far=False), box((x1-x0+.16, .08, .10), (m, y0-.04, .05), GREY, bevel=0))+(fine(plate(rect(x0-.12, x1+.12, y1, y1+.20), .02, "render:wall#e8e2dc")) if head else [])
    return out+coarse(ring(x0-.02, x1+.02, y0-.02, y1+.02, .02, .07, mat))+across(x0, x1, y0, y1, .014, mat, (t,), (m,))+[pane(rect(x0, x1, y0, y1), wall, .008)]

def flank(W, D, floors, z=-3., first=(0, 0)):
    """A window to each landing in the ends of a house, for where it stands at a corner. Next door's wall hides them otherwise."""
    side = Wall("TERRACE", 2.4); all_ = []
    for j in range(floors):
        for s, low in zip((-1, 1), first): all_ += moved(set_on(side.window(0, j), side), s*W/2, 0, z, 90.*s) if j >= low else []
    return all_

# The old town.

def shophouse(floors):
    """A shop under a house: rooms over the pavement on pillars, a tiled roof, and at the back a yard. The three heights are three builders'
    work: small pediments and panelled shutters; tiles, flowers and curved heads; an iron balcony and a balustrade against the sky."""
    W, D, WALK, GROUND = 5.6, 14., 2.5, 3.9; top = GROUND+3.3*(floors-1); r = random.Random(floors); out = []; grand, tiled = floors == 4, floors == 3; BALCONY = GROUND+.10
    front = Wall("SHUTTERS", W); holes = []
    for i, j in front.windows(floors-1):
        x0, x1, y0, y1 = front.window(i, j); m = (x0+x1)/2; low = grand and j == 0
        if low: y0 = BALCONY+.03
        hole = (x0, x1, y0, y1); curved = j == 0 and floors > 2 or grand and j == 2; holes.append(arch(x0, x1, y0, y1, .16, 6) if curved else rect(*hole))
        out += casement(front, (i, j), -.09, "joinery:trim", 2, 4 if low else 3, hole)+([] if low else [ledge(x0-.06, x1+.06, y0, "ashlar#cfc8ba")])
        if floors == 2: out += panel_shutters(hole, wide=.38, ajar=(r.choice((0., 5.)), r.choice((0., 8.))))
        else: out += [louvred(hole, 0., r.choice((0., 0., 6., 12.)), wide=.36)] if grand else [shutters(hole, slats=16, ajar=r.choice((0., 0., 6., 14.)))]
        # What is over a window, by whose work it is.
        if floors == 2: out += [mould([(0, 0), (.05, 0), (.08, .05), (.14, .06), (0, .10)], x0-.10, x1+.10, y1+.10, 0., WHITE, (1, 1)), plate([(x0-.14, y1+.18), (x1+.14, y1+.18), (m, y1+.40)], .06, WHITE, thin=False)]+fine(plate(rect(x0-.05, x1+.05, y1, y1+.10), .03, WHITE), plate([(x0+.12, y1+.21), (x1-.12, y1+.21), (m, y1+.33)], .064, "render:wall#d8d8d8"))
        elif tiled: out += [mould(scaled(STRING, 1.1), x0-.10, x1+.10, y1+.10, 0., WHITE)]+fine([box((x1-x0+.10, .10, .05), (m, y1+.06, .02), WHITE, bevel=.01, segments=1)])
        elif curved: out += turned_head(x0, x1, y1, .16, .15, 9, WHITE, "render#d8d1c0")
        else: out += [mould(scaled(STRING, 1.), x0-.12, x1+.12, y1+.12, 0., WHITE, (1, 1))]+fine([box((.09, .16, .08), (m+s*.40, y1+.05, .04), WHITE, bevel=0) for s in (-1, 1)])
        if tiled and j == 0: out += planter(x0+.03, x1-.03, y0, .0, .17, .15, flowers=(("a8444a", "d08a3c"), ("b8587a", "e3ddd0"), ("d08a3c", "d8c46a"))[i], seed=i)
        if grand and j == 1: out += ironwork(x0-.03, x1+.03, y0+.01, .44, .08, .11)
    out += sheet(rect(-W/2, W/2, GROUND, top), holes, "render:wall", 0., .16, WHITE)
    # Tiles in a band between the floors, or a balcony along the first.
    if tiled: out += [plate(rect(-W/2+.18, W/2-.18, GROUND+3.3*j+.09, GROUND+3.3*j+.47), .014, "encaustic") for j in range(floors-1)]
    if grand:
        out += [box((W-.10, .11, .56), (0, BALCONY-.055, .28), "ashlar#cfc8ba", bevel=.01, segments=1)]+ironwork(-W/2+.09, W/2-.09, BALCONY, .92, .50, .115, True, .50)+[slab([(0, 0), (0, -.36), (.06, -.34), (.10, -.22), (.40, -.08), (.42, 0)], .12, WHITE, bevel=0, plane="zy").move(x, BALCONY-.11, .02) for x in (-2.45, -.82, .82, 2.45)]
        out += [p for i, x in enumerate((-2.5, -.93, 2.48)) for p in pot(x, .24, .12, .22, y=BALCONY, bush=.18, leaf="leaves#6d8a45" if i % 2 else "leaves#5f7d40", flowers=("a8444a", "d8c46a"), seed=i, some=6, sides=9)]
    # A cornice with brackets, and what stands against the sky.
    out += [mould(CORNICE, -W/2, W/2, top-.40, 0., WHITE)]+fine([slab([(0, 0), (0, -.24), (.05, -.22), (.20, -.03), (.20, 0)], .09, WHITE, bevel=0, plane="zy").move(-W/2+.35+(W-.7)*i/6, top-.36, 0) for i in range(7)])
    if grand:
        out += balusters((-W/2+.13, -.05), (W/2-.13, -.05), top+.0, .72, .21, WHITE)
        for x in (-W/2+.13, W/2-.13): out += [lathe([(.05, 0), (.10, .05), (.13, .14), (.09, .24), (.02, .29), (0, .30)], WHITE, 10).move(x, top+.80, -.05)]
    else:
        out += [box((W, .30, .26), (0, top+.12, -.05), "render:wall", bevel=0), mould(scaled(STRING, 1.), -W/2, W/2, top+.24, .08, WHITE)]
        if floors == 2:
            brow = arch(-1.05, 1.05, top+.30, top+1.02, .50, 8); out += [plate(brow, .22, "render:wall", -.14, thin=False), _part([[(-x, y, -.14) for x, y in brow]], "render:wall#d8d8d8")]+[_part([[(p, q+.0, .11), (s_, t+.0, .11), (s_*1.06, t+.07, .11), (p*1.06, q+.07, .11)][::1] for (p, q), (s_, t) in zip(brow[2:][::-1], brow[2:][::-1][1:])]+[[(p*1.06, q+.07, .11), (s_*1.06, t+.07, .11), (s_*1.06, t+.07, -.16), (p*1.06, q+.07, -.16)] for (p, q), (s_, t) in zip(brow[2:][::-1], brow[2:][::-1][1:])], WHITE)]
            out += [sign("trade", -.36, .36, top+.36, top+.84, .09, "render#e6e1d4")]
        else: out += [p for x in (-W/2+.16, W/2-.16) for p in [lathe([(.09, 0), (.05, .05), (.12, .13), (.13, .20), (.08, .29), (0, .32)], WHITE, 10).move(x, top+.38, -.02)]]
    out += [mould(STRING, -W/2, W/2, GROUND+3.3*j-.10, 0., WHITE) for j in range(1 if grand else 0, floors-1)]
    for s in (-1, 1): out += [box((.14, top-GROUND, .07), (s*(W/2-.07), (GROUND+top)/2, .03), "render:wall#d8d8d8", bevel=0)]+fine([box((.22, .16, .12), (s*(W/2-.09), y, .03), WHITE, bevel=.01, segments=1) for y in (GROUND+.10, top-.5)])
    # The walk under it: two pillars, a ceiling of boards, and the shop.
    for s in (-1, 1):
        x = s*(W/2-.21); out += [box((.42, GROUND, .46), (x, GROUND/2, -.23), "render:wall", bevel=.012, segments=1), box((.50, .30, .54), (x, .15, -.23), "ashlar#a79f90", bevel=.02, segments=1), box((.52, .10, .56), (x, GROUND-.55, -.23), WHITE, bevel=.012, segments=1)]
        if tiled: out += [box((.43, .60, .47), (x, .62, -.23), "encaustic", bevel=0)]+fine(box((.46, .04, .50), (x, .94, -.23), WHITE, bevel=0))
        elif grand: out += fine([box((.445, .30, .485), (x, .50+.36*i, -.23), "render:wall#e4e0da", bevel=.012, segments=1) for i in range(8)])
        else: out += [box((.44, .92, .48), (x, .76, -.23), "joinery:accent", bevel=0)]+fine([box((.30, .66, .496), (x, .77, -.23), "joinery:accent#c8c8c8", bevel=.01, segments=1), box((.456, .66, .30), (x, .77, -.23), "joinery:accent#c8c8c8", bevel=.01, segments=1), box((.48, .06, .52), (x, 1.25, -.23), WHITE, bevel=.008, segments=1)])
    out += [box((W-.84, .42, .34), (0, GROUND-.21, -.23), "render:wall", bevel=0), mould(scaled(STRING, .7), -W/2+.42, W/2-.42, GROUND-.42, -.06, WHITE)]
    out += [_part([[(-W/2, GROUND-.10, -WALK), (W/2, GROUND-.10, -WALK), (W/2, GROUND-.10, -.46), (-W/2, GROUND-.10, -.46)]], "boards#d9d2c2")]+[box((.12, .14, WALK-.46), (x, GROUND-.12, -(WALK+.46)/2), "joinery#d8d0bf", bevel=0) for x in (-1.4, 0, 1.4)]
    shop = shopfront(-W/2+.06, W/2-.06, 0., 3.35, -WALK+.06, {2: 1, 3: 0, 4: 2}[floors])
    for p in flat(shop): p.mat = "steel#8f7a4a" if p.mat == "steel#c8a254" else p.mat
    out += shop+[box((W, GROUND-3.35, .06), (0, (GROUND+3.35)/2, -WALK+.03), "render:wall", bevel=0)]+lantern(1.6, 3.62, -WALK+.06)
    # Its trade hangs from the ceiling over the walk, seen along it.
    for s in (-1, 1): out += fine([sign("trade", -.36, .36, -.24, .24).turn(90*s).move(s*.022, 2.78, -.75)])
    out += fine([box((.04, .50, .74), (0, 2.78, -.75), "joinery:accent", bevel=.006, segments=1)]+[rod((0, 3.03, z), (0, GROUND-.12, z), .008, IRON, 4) for z in (-1.0, -.5)])
    # Blinds let down between the pillars against the sun, and pots by a pillar, out of the way of people.
    if not tiled: out += blind(-W/2+.46, W/2-.46, GROUND-.44, 1.02 if grand else .72, -.13, ("render#ddd6c4", "render:accent") if grand else ("boards#b39a68", "boards#a78d5c"))
    s = -1 if grand else 1; out += pot(s*2.44, -.72, .17, .34, bush=.25, seed=floors, flowers=("b8587a", "e3ddd0") if tiled else None, leaf="leaves#5f7d40" if tiled else "leaves#6f8a4c")+pot(s*2.06, -.50, .13, .26, "render#8f9a98", bush=.17, leaf="leaves#7f8f6a", seed=floors+3)
    # The roof: pantiles both ways from the ridge, the party walls coped, and a lean-to of glass at the back.
    up, out_ = 2.3, .35; half = D/2; drop = out_*up/half
    e = W/2-.04; out += slope((-e, top-.02, -.05), (e, top-.02, -.05), (e, top+up, -half), (-e, top+up, -half))+slope((e, top-drop, -D-out_), (-e, top-drop, -D-out_), (-e, top+up, -half), (e, top+up, -half))
    out += hips(-e, e, top+up, -half)
    for x in (-W/2, W/2):
        k = 1 if x > 0 else -1; gable = [(-D, top-.1), (0, top-.1), (0, top+.30), (-half, top+up+.16), (-D, top+.12)]
        out += [_part([[(x-k*.10*f, y, z) for z, y in (gable if k*(1 if f == 0 else -1) < 0 else gable[::-1])] for f in (0, 1)]+[[(x, y0, z0), (x-k*.10, y0, z0), (x-k*.10, y1, z1), (x, y1, z1)][::k] for (z0, y0), (z1, y1) in zip(gable[2:], gable[3:])], "render:wall")]
        out += [eased(_part([[(x, -.6, -WALK), (x, -.6, -D), (x, top, -D), (x, top, 0), (x, GROUND, 0), (x, GROUND, -WALK)][::k]], "render:wall#dcdcdc"))]
    # The back, plainer.
    rear_ = Wall("SHUTTERS", W); holes = [rect(*rear_.window(i, j)) for i, j in rear_.windows(floors-1)]
    back = sheet(rect(-W/2, W/2, -.6, top), holes, "render:wall#e0e0e0", 0., .12)+[bars(*rear_.window(i, j), -.08, "joinery:trim", .045, .045, 2, 1)+[pane(rect(*rear_.window(i, j)), rear_, -.10), ledge(*rear_.window(i, j)[:2], rear_.window(i, j)[2], "ashlar#cfc8ba", .05)] for i, j in rear_.windows(floors-1)]
    back += [leaf(-1.2, .02, .95, 2.15, .03, ((.09, .40), (.47, .92)), brass=False), spout(W/2-.3, 0, top-.32), gutter(-W/2, W/2, top-drop-.02, out_+.05)]
    return out+moved(back, 0, 0, -D, 180.)+[spout(-W/2+.18, GROUND, top-.42, .10)]

def blind(x0, x1, y, drop, z, stripes, each=.26):
    """A roller blind let down from y: its roll, its cloth in stripes and the bar at its foot."""
    n = max(2, round((x1-x0)/each)); parts = {m: [] for m in stripes}
    for i in range(n): a, b = x0+(x1-x0)*i/n, x0+(x1-x0)*(i+1)/n; parts[stripes[i % 2]] += [[(a, y-drop, z), (b, y-drop, z), (b, y, z), (a, y, z)], [(b, y-drop, z-.008), (a, y-drop, z-.008), (a, y, z-.008), (b, y, z-.008)]]
    return [_part(f, m) for m, f in parts.items()]+[rod((x0, y+.0, z-.05), (x1, y+.0, z-.05), .055, stripes[0], 7, 4), rod((x0, y-drop, z), (x1, y-drop, z), .020, "boards#7d6246", 5)]

@prop
def shop_2(): return shophouse(2)
@prop
def shop_3(): return shophouse(3)
@prop
def shop_4(): return shophouse(4)

# Terraces: three houses of 7 m that most of the island lives in.

T_W, T_D, T_DOOR = 7., 11., -7/3.

def georgian():
    """town_a: a brick or painted house with six-over-six sashes under flat arches, a fanlight and pediment to its door, and two dormers."""
    W, D, x = T_W, T_D, T_DOOR; top = 10.; up = 3.5; k = up/(D/2); out = []; front = Wall("TERRACE", W); holes = [rect(x-.62, x+.62, .43, 3.06)]
    for i, j in front.windows(3):
        if (i, j) == (0, 0): continue
        hole = x0, x1, y0, y1 = front.window(i, j); holes.append(rect(*hole)); out += [light(front, (i, j)), ledge(x0-.08, x1+.08, y0), gauged(x0, x1, y1, .27 if j < 2 else .15)]
        if j == 0: out += planter(x0+.03, x1-.03, y0+.005, .0, seed=i)
    out += sheet(rect(-W/2, W/2, .40, top), holes, "wall", 0., .14, "render:trim")+plinth(-W/2, W/2, .40, (0., 7/3.), "render:trim#c4c0b8")
    out += [plate(rect(-W/2, W/2, 3.88, 4.05), .045, STONE, thin=False)]
    # The door: a half-round light over it in a painted surround, pilasters, and a pediment on them.
    hole = arch(x-.5, x+.5, .45, 3.04, steps=12); T = "render:trim"
    out += surround(rect(x-.74, x+.74, .43, 3.20), hole, .04, T)+[leaf(x, .45, .98, 2.05, -.13, ((.10, .34), (.41, .72), (.78, .93))), box((1.0, .07, .12), (x, 2.53, -.11), T, bevel=0), pane(arch(x-.5, x+.5, 2.55, 3.04, steps=12), front, -.14)]
    out += fine([rod((x+.16*math.cos(a), 2.56+.16*math.sin(a), -.12), (x+.49*math.cos(a), 2.56+.49*math.sin(a), -.12), .009, T, 4) for a in [math.pi*i/6 for i in range(1, 6)]]+wire([(x+.17*math.cos(math.pi*i/6), 2.56+.17*math.sin(math.pi*i/6), -.12) for i in range(7)], .010, T))
    out += turned_ring(x, 2.54, .50, .60, .055, T)
    for s in (-1, 1): out += [box((.15, 2.02, .06), (x+s*.655, 1.56, .06), T, bevel=0), box((.21, .20, .10), (x+s*.655, .55, .08), T, bevel=0), box((.21, .10, .10), (x+s*.655, 2.56, .08), T, bevel=0)]+fine([box((.07, 1.60, .012), (x+s*.655, 1.56, .094), T, bevel=0), slab([(0, 0), (0, -.30), (.05, -.28), (.14, -.05), (.14, 0)], .11, T, bevel=0, plane="zy").move(x+s*.655, 3.17, .04)])
    out += [mould([(0, 0), (.04, 0), (.06, .04), (.18, .05), (.20, .10), (0, .10)], x-.80, x+.80, 3.15, .0, T, (1, 1)), plate([(x-.96, 3.25), (x+.96, 3.25), (x, 3.62)], .06, T, thin=False)]
    out += [_part([[(x+s*1.0, 3.25, 0.), (x+s*1.0, 3.25, .20), (x, 3.66, .20), (x, 3.66, 0.)][::s], [(x+s*1.0, 3.25, .20), (x+s*.84, 3.25, .20), (x, 3.59, .20), (x, 3.66, .20)][::s], [(x+s*.84, 3.25, .20), (x+s*.84, 3.25, .05), (x, 3.59, .05), (x, 3.59, .20)][::s]], T) for s in (-1, 1)]
    out += stoop(x, 1.56, 3)+[handrail(x+s*.70, .45, .80) for s in (-1, 1)]+lantern(x+1.02, 2.62, 0.)+boot_scraper(x+.98, .14)+pot(x+1.02, .52, seed=3, flowers=("d8c46a", "e3ddd0"))
    # Its cornice, the gutter on that, the roof between coped party walls, and two dormers.
    out += [mould(CORNICE, -W/2, W/2, top-.42, 0., "render:trim"), dentils(-W/2, W/2, top-.36, .05, "render:trim"), gutter(-W/2, W/2, top+.04, .33), spout(W/2-.22, .40, top-.45)]
    out += slope((-W/2, top-.02, .34), (W/2, top-.02, .34), (W/2, top+up, -D/2), (-W/2, top+up, -D/2))+slope((W/2, top-.2, -D-.3), (-W/2, top-.2, -D-.3), (-W/2, top+up, -D/2), (W/2, top+up, -D/2))+hips(-W/2, W/2, top+up, -D/2)
    for s in (-1, 1): out += [side_wall(s*W/2, [(-D, -1.5), (-D, top), (-D/2, top+up), (0, top), (0, -1.5)]), coping([(0., top+.02), (-D/2, top+up), (-D, top)], s*W/2-(.17 if s > 0 else 0), s*W/2+(.17 if s < 0 else 0), .15, "wall#d0ccc6"), coping([(0., top+.17), (-D/2, top+up+.15), (-D, top+.15)], s*W/2-(.20 if s > 0 else 0), s*W/2+(.20 if s < 0 else 0), .05, GREY)]
    for dx in (-1.6, 1.6): out += moved(gabled_dormer(top, k, 3), dx)
    out += flank(W, D, 3)
    out += stack(2.65, top+1.2, top+4.55, -5.6)
    return out+moved(rear(W, top, 3)+[gutter(-W/2, W/2, top-.16, .34)], 0, 0, -D, 180.)

def turned_ring(x, y, r0, r1, out, mat, n=10):
    """Half a flat ring standing on a wall."""
    p = lambda r, i: (x+r*math.cos(math.pi*i/n), y+r*math.sin(math.pi*i/n)); faces = []
    for i in range(n): a, b, c, d = p(r0, i), p(r1, i), p(r1, i+1), p(r0, i+1); faces += [[(*a, out+.03), (*b, out+.03), (*c, out+.03), (*d, out+.03)], [(*b, out-.02), (*c, out-.02), (*c, out+.03), (*b, out+.03)][::1], [(*d, out-.02), (*a, out-.02), (*a, out+.03), (*d, out+.03)]]
    return fine(_part(faces, mat))

def dentils(x0, x1, y, z, mat, each=.20, size=(.10, .09, .07)):
    n = round((x1-x0)/each); w, h, d = size
    return fine(_part([f for i in range(n) for x in [x0+(x1-x0)*(i+.5)/n] for f in ([(x-w/2, y, z+d), (x+w/2, y, z+d), (x+w/2, y+h, z+d), (x-w/2, y+h, z+d)], [(x-w/2, y, z), (x+w/2, y, z), (x+w/2, y, z+d), (x-w/2, y, z+d)], [(x+w/2, y, z+d), (x+w/2, y, z), (x+w/2, y+h, z), (x+w/2, y+h, z+d)], [(x-w/2, y, z), (x-w/2, y, z+d), (x-w/2, y+h, z+d), (x-w/2, y+h, z)])], mat))

def leaf(x, y, w, h, z, rows, cols=2, mat="joinery:accent", knob=1, brass=True, ring_=True):
    """A front door: stiles and rails round sunk panels with raised fields, `rows` of them as shares of its height."""
    e, m, gold = .115, .09, "steel#a88a4c"; pw = (w-2*e-m*(cols-1))/cols; out = fine(box((w, h, .04), (x, y+h/2, z-.02), mat+"#b4b4b4", bevel=0))+coarse(box((w, h, .04), (x, y+h/2, z), mat, bevel=0))
    f = [box((e, h, .03), (x+s*(w-e)/2, y+h/2, z+.012), mat, bevel=0) for s in (-1, 1)]; edges = [0.]+[v for row in rows for v in row]+[1.]
    for a, b in zip(edges[::2], edges[1::2]): f.append(box((w-2*e, h*(b-a), .028), (x, y+h*(a+b)/2, z+.012), mat, bevel=0))
    for a, b in rows:
        for i in range(cols):
            cx = x-w/2+e+pw/2+i*(pw+m); f.append(box((pw-.05, h*(b-a)-.05, .022), (cx, y+h*(a+b)/2, z+.004), mat, bevel=.012, segments=1))
            if i: f.append(box((m, h*(b-a), .028), (cx-pw/2-m/2, y+h*(a+b)/2, z+.012), mat, bevel=0))
    knob_ = lathe([(0, 0), (.030, 0), (.030, .008), (.012, .014), (.012, .035), (.028, .045), (.030, .060), (.016, .074), (0, .076)], gold, 10).turn(90, X).move(x+knob*(w/2-.06), y+1.0, z+.026)
    f += [knob_]+([box((.26, .055, .012), (x, y+h*.375, z+.030), gold, bevel=.004, segments=1), lathe([(0, 0), (.032, 0), (.030, .012), (0, .016)], gold, 8).turn(90, X).move(x, y+1.52, z+.026)][:2 if ring_ else 1]+(hoop(x, y+1.44, z+.045, .052, .008, 8, gold) if ring_ else []) if brass else [])
    return out+fine(f)

def boot_scraper(x, z): return fine([box((.02, .20, .03), (x+s*.13, .10, z), IRON, bevel=0) for s in (-1, 1)]+[box((.26, .035, .012), (x, .15, z), IRON, bevel=0)])

def gabled_dormer(top, k, floor, half=.72, z=-.60, up=.70, roof="pantile", trim="joinery:trim", high=1.90, cols=2, face=None, wall=None):
    """A window standing in a roof that rises `k` for every metre back from the wall's top at `top`."""
    y0, y1 = top-k*z-.05, top+high; wall = wall or Wall("TERRACE", 2*half); w = half-.32; hole = (-w, w, y0+.26, y1-.12); back = lambda y: -(y-top)/k; out = []
    out += sheet(rect(-half, half, y0, y1), [rect(*hole)], face or trim, z, .10)+moved([light(wall, (0, floor), hole, -.07, trim, cols, 2)], 0, 0, z)+[box((2*w+.16, .06, .12), (0, y0+.23, z+.03), trim, bevel=0)]
    for s in (-1, 1): out += [_part([[(s*half, y0, z), (s*half, y1, back(y1)), (s*half, y1, z)][::s]], "slate"), box((.12, y1-y0-.05, .05), (s*(half-.06), (y0+y1)/2, z+.02), trim, bevel=0)]
    e, ye, yr, zf = half+.14, y1-.14*up/half, y1+up, z+.16
    out += [plate([(-half, y1), (half, y1), (0, y1+up)], .001, face or trim, z)]+slope((e, ye, zf), (e, ye, back(ye)), (0, yr, back(yr)), (0, yr, zf), roof, .05, trim)+slope((-e, ye, back(ye)), (-e, ye, zf), (0, yr, zf), (0, yr, back(yr)), roof, .05, trim)
    out += [box((2*half+.10, .07, .12), (0, y1-.01, z+.05), trim, bevel=0)]+fine([_part([[(s*e, ye-.12, zf+.01), (s*e, ye, zf+.01), (0, yr, zf+.01), (0, yr-.13, zf+.01)][::-s]], trim) for s in (-1, 1)])
    return out

@prop
def town_a(): return georgian()

def cross_window(wall, at, hole, z=-.10, mat="joinery:trim", split=.60):
    """Two casements under two fixed lights of small panes, parted by a cross of oak."""
    x0, x1, y0, y1 = hole; m, t = (x0+x1)/2, y0+(y1-y0)*split; lay = lambda a, b, c, d, q=.02: _part([[(a, c, z+q), (b, c, z+q), (b, d, z+q), (a, d, z+q)]], mat)
    out = [box((.075, y1-y0, .10), (m, (y0+y1)/2, z+.01), mat, bevel=0), box((x1-x0, .075, .10), (m, t, z+.012), mat, bevel=0)]; out = fine(out)+coarse(lay(m-.04, m+.04, y0, y1), lay(x0, x1, t-.04, t+.04, .026))
    for a, b in ((x0, m-.03), (m+.03, x1)): out += fine(bars(a, b, y0, t-.03, z-.01, mat, .045, .045, 1, 2), bars(a, b, t+.03, y1, z-.01, mat, .035, .04, 2, 2))
    return out+coarse(ring(x0, x1, y0, y1, z+.018, .05, mat))+[pane(rect(x0, x1, y0, y1), wall, z-.035)]

def panel_shutters(hole, mat="joinery:accent", z=.0, wide=.46, ajar=(4., 9.)):
    """Boarded shutters with two panels, open against the wall."""
    x0, x1, y0, y1 = hole; out = []; h = y1-y0
    for s, turn_ in ((-1, ajar[0]), (1, ajar[1])):
        leaf_ = [box((wide, h, .035), (s*wide/2, (y0+y1)/2, .025), mat, bevel=0)]+fine([box((wide-.14, h*k, .016), (s*wide/2, y0+h*c, .047), mat+"#c4c4c4", bevel=.007, segments=1) for k, c in ((.38, .27), (.38, .73))]+[box((wide*.8, .03, .008), (s*wide*.42, y0+h*c, .062), IRON, bevel=0) for c in (.06, .94)])
        out += [p.turn(-s*turn_).move((x0 if s < 0 else x1)+s*.015, 0, z) for p in leaf_]
    return out

def anchor(x, y, z=.012, high=.44): return fine([rod((x, y-high/2, z), (x, y+high/2, z), .014, IRON, 4)]+wire([(x, y+high/2, z), (x+.05, y+high/2+.05, z), (x+.09, y+high/2, z)], .012, sides=3)+wire([(x, y-high/2, z), (x-.05, y-high/2-.05, z), (x-.09, y-high/2, z)], .012, sides=3)+[box((.07, .07, .03), (x, y, z), IRON, bevel=0)])

def settle(x, wide=1.5, z=.08, mat="boards#8a6a4a"):
    """A garden bench against the wall."""
    out = [box((wide, .035, .125), (x, .44, z+.10+.135*i), mat, bevel=.006, segments=1) for i in range(3)]+[box((wide, .10, .03), (x, y, z+.015), mat, bevel=.006, segments=1) for y in (.62, .76)]
    for s in (-1, 1): out += [box((.05, .84, .05), (x+s*(wide/2-.10), .42, z+.02), mat, bevel=0), box((.05, .44, .05), (x+s*(wide/2-.10), .21, z+.40), mat, bevel=0)]+fine([box((.05, .05, .36), (x+s*(wide/2-.10), .39, z+.21), mat, bevel=0), box((.06, .035, .42), (x+s*(wide/2-.10), .64, z+.22), mat, bevel=.006, segments=1), box((.05, .20, .05), (x+s*(wide/2-.10), .53, z+.40), mat, bevel=0)])
    return out

def gable_house():
    """town_b: brick laid with bands of stone, cross windows, and a stepped gable to the street with a beam to hoist things up by."""
    W, D, x = T_W, T_D, T_DOOR; top = 10.; up = 3.6; front = Wall("TERRACE", W); out = []; S = "ashlar#d6cebc"
    steps_ = [(3.5-.7*k, top+.85*(k+1)) for k in range(5)]; line = [(-3.5, .40), (3.5, .40)]
    for w, y in steps_: line += [(w, y), (w-.7, y)] if w > .75 else [(w, y)]
    line += [(-a, b) for a, b in reversed(line[2:])]; attic = arch(-.46, .46, top+.78, top+2.15, .16, 6); eye = [(.20*math.cos(math.radians(30*i)), top+3.35+.20*math.sin(math.radians(30*i))) for i in range(12)]
    holes = [rect(x-.52, x+.52, .45, 3.24), attic, eye]
    for i, j in front.windows(3):
        x0, x1, y0, y1 = front.window(i, j)
        if (i, j) != (0, 0): holes.append(rect(x0, x1, y0, y1)); out += cross_window(front, (i, j), (x0, x1, y0, y1))
        if (i, j) != (0, 0): out += fine(plate([(x0+.02, y1+.13)]+[(x1-.02, y1+.13)]+[((x0+x1)/2+.44*math.cos(a), y1+.13+.15*math.sin(a)) for a in [math.pi*k/6 for k in range(1, 6)]], .006, "render:trim"))+turned_head(x0-.04, x1+.04, y1+.30, .165, .17, 9)
        if j == 0 and i: out += panel_shutters((x0, x1, y0, y0+1.08))
    out += sheet(line, holes, "wall", 0., .14, "render:trim")+plinth(-W/2, W/2, .40, (7/3.,), GREY)
    # Bands of stone run at the sills and over the windows, and are broken by the door.
    for j in range(3):
        y0, y1 = front.window(0, j)[2:]
        for a, b in ([(-W/2, W/2)] if j else [(-W/2, x-.74), (x+.74, W/2)]): out += [box((b-a, .10, .11), ((a+b)/2, y0-.05, .0), S, bevel=0), plate(rect(a, b, y1, y1+.13), .022, S)]
        out += [anchor(ax, y1+.62) for ax in (-3.2, -7/6., 7/6., 3.2)] if j < 2 else []
    # The door, with a light over it, in a stone frame with a hood.
    out += [leaf(x, .45, 1.0, 2.12, -.12, ((.09, .42),), 2, ring_=False), box((1.04, .08, .13), (x, 2.61, -.10), "joinery:trim", bevel=0)]+bars(x-.52, x+.52, 2.65, 3.24, -.09, "joinery:trim", .05, .06, 4, 2)+[pane(rect(x-.52, x+.52, 2.65, 3.24), front, -.12)]
    out += fine(bars(x-.34, x+.34, 1.50, 2.42, -.085, "joinery:accent", .035, .02, 3, 3))+[pane(rect(x-.34, x+.34, 1.50, 2.42), front, -.09, "frosted")]
    for s in (-1, 1): out += [plate(rect(x+s*.63-.11, x+s*.63+.11, .45, 3.24), .05, S, thin=False)]+fine([box((.27, .26, .09), (x+s*.63, y, .045), S, bevel=.01, segments=1) for y in (.58, 1.85, 3.10)]+[slab([(0, 0), (0, -.24), (.05, -.22), (.18, -.04), (.18, 0)], .13, S, bevel=0, plane="zy").move(x+s*.63, 3.50, .03)])
    out += [plate(rect(x-.74, x+.74, 3.24, 3.50), .05, S, thin=False), mould([(0, 0), (.12, .0), (.20, .05), (.24, .06), (.24, .11), (0, .17)], x-.80, x+.80, 3.50, 0., S, (1, 1))]
    out += fine(slab(rounded(.34, .16, .05, 3), .02, "enamel#20343f", bevel=.004, segments=1, plane="xy").move(x, 3.37, .06))+lantern(x+.98, 2.72, 0.)
    out += stoop(x, 1.56, 3)+[handrail(x+.70, .45, .80)]+settle(0., 1.55)+pot(1.12, .30, seed=5, flowers=("b8587a", "d8c46a"))+pot(-1.16, .28, .13, .26, bush=.17, leaf="leaves#7f8f6a", seed=9)
    # The gable: stones on its steps, an attic light, a round one, and the beam.
    for w, y in steps_:
        for s in (-1, 1) if w > .75 else (0,): out += [box((.78 if s else 1.56, .10, .46), (s*(w-.35), y+.05, -.15), S, bevel=0)]
    for k, (w, y) in enumerate(steps_):
        for s in (-1, 1): out += [_part([[(s*w, y-.85, -.32), (s*w, y, -.32), (s*w, y, 0.), (s*w, y-.85, 0.)][::s]], "wall")]
    out += [_part([[(-a, b, -.32) for a, b in line[2:]]], "wall#cfc9c4")]
    out += [casement(front, (1, 3), -.10, "joinery:trim", 2, 3, (-.46, .46, top+.78, top+2.15)), pane(eye, front, -.10, "store")]+turned_head(-.46, .46, top+2.15, .16, .22, 9, key=S)+[ledge(-.54, .54, top+.78, S)]
    out += fine(_part([[(.20*c0, top+3.35+.20*s0, .02), (.31*c0, top+3.35+.31*s0, .02), (.31*c1, top+3.35+.31*s1, .02), (.20*c1, top+3.35+.20*s1, .02)] for i in range(12) for c0, s0, c1, s1 in [(math.cos(math.radians(30*i)), math.sin(math.radians(30*i)), math.cos(math.radians(30*i+30)), math.sin(math.radians(30*i+30)))]], S))
    out += [box((.13, .17, .95), (0, top+2.72, .40), "boards#5f4a38", bevel=0)]+fine(box((.17, .03, 1.0), (0, top+2.82, .41), "enamel#84898b", bevel=0), wire([(0, top+2.63, .74), (0, top+2.52, .74)], .012), moved(hoop(0, 0, 0, .075, .014, 8), 0, top+2.44, .74, 90.), rod((0, top+2.36, .74), (0, top+2.22, .74), .010))
    out += [mould(scaled(CORNICE, .55), -W/2, W/2, top-.36, 0., S)]+[plate(rect(-a, a, y, y+.10), .02, S) for a, y in ((3.0, top+.72), (1.95, top+2.42))]
    out += fine(rod((0, top+4.35, -.15), (0, top+5.05, -.15), .018), lathe([(0, .16), (.06, .12), (.075, .07), (.05, .01), (0, 0)], "steel#a88a4c", 10).move(0, top+4.62, -.15), slab([(-.30, -.05), (.10, -.03), (.10, -.10), (.28, 0), (.10, .10), (.10, .03), (-.30, .05)], .012, IRON, bevel=0, plane="xy").move(0, top+4.95, -.15))
    # Behind it the roof runs back from the street to a plain gable over the garden.
    out += slope((W/2, top, -.30), (W/2, top, -D-.12), (0, top+up, -D-.12), (0, top+up, -.30), "slate", .06)+slope((-W/2, top, -D-.12), (-W/2, top, -.30), (0, top+up, -.30), (0, top+up, -D-.12), "slate", .06)
    out += moved(hips(-(D-.2)/2, (D-.2)/2, top+up-.02, 0., "slate#7d8288", .09), 0, 0, -.30-(D-.2)/2, 90.)
    for s in (-1, 1): out += [side_wall(s*W/2, [(-D, -1.5), (-D, top), (0, top), (0, -1.5)])]
    out += flank(W, D, 3)+stack(2.65, top+.7, top+4.5, -5.6, pots=3)+[spout(W/2-.20, .40, top-.45)]
    back = rear(W, top, 3)+[_part([[(-W/2, top, 0.), (W/2, top, 0.), (0, top+up-.03, 0.)]], "wall#dedad6")]
    return out+moved(back, 0, 0, -D, 180.)

@prop
def town_b(): return gable_house()

def architrave(x0, x1, y0, y1, w=.13, out=.035, mat=STONE, foot=True):
    """A stone frame round three sides of an opening."""
    return [plate(rect(x0-w, x0, y0, y1+w), out, mat), plate(rect(x1, x1+w, y0, y1+w), out, mat), plate(rect(x0, x1, y1, y1+w), out, mat)]

def rings_(at, z, r=.054, thick=.012, n=6, mat=IRON, back=True):
    """Rings of flat iron in a row, seen from before and, if anybody can stand there, from behind."""
    faces = []; p = lambda c, r_, i, dz: (c[0]+r_*math.cos(2*math.pi*i/n), c[1]+r_*math.sin(2*math.pi*i/n), z+dz)
    for c in at:
        for i in range(n): f = [p(c, r-thick, i, .004), p(c, r, i, .004), p(c, r, i+1, .004), p(c, r-thick, i+1, .004)]; faces += [f]+([[(x, y, z-.004) for x, y, _ in reversed(f)]] if back else [])
    return _part(faces, mat)

def ironwork(x0, x1, y, high, z, every=.115, rings=True, returns=0.):
    """A wrought-iron balcony front: a rail, a foot, thin bars, and a row of rings under the rail. Its bars are fewer further off."""
    n = max(2, round((x1-x0)/every)); band_ = .13 if rings else 0.; out = [rod((x0, y+high, z), (x1, y+high, z), .020, IRON, 6), rod((x0, y+.06, z), (x1, y+.06, z), .012, IRON, 4)]
    out += fine([rod((x0+(x1-x0)*i/n, y+.06, z), (x0+(x1-x0)*i/n, y+high-band_, z), .0085, IRON, 3) for i in range(n+1)], [rod((x0, y+high-band_, z), (x1, y+high-band_, z), .010, IRON, 4)] if rings else [])
    if rings: m = max(2, round((x1-x0)/.15)); out += fine(rings_([(x0+(x1-x0)*(i+.5)/m, y+high-band_/2) for i in range(m)], z, back=returns > 0))
    k = max(2, n//2); out += coarse(_part([[(x-.008, y+.06, z), (x+.008, y+.06, z), (x+.008, y+high, z), (x-.008, y+high, z)] for i in range(k+1) for x in [x0+(x1-x0)*i/k]], IRON))
    for x in (x0, x1) if returns else (): out += [rod((x, y+high, z), (x, y+high, z-returns), .020, IRON, 6), rod((x, y+.06, z), (x, y+.06, z-returns), .012, IRON, 4), rod((x, y, z), (x, y+high+.05, z), .022, IRON, 6, 4)]+fine([rod((x, y+.06, z-returns*i/5), (x, y+high, z-returns*i/5), .0075, IRON, 4) for i in range(1, 5)])
    return out

def quoins(x, y0, y1, side, mat=STONE, high=.40, wide=(.46, .30)):
    """Corner stones, long and short by turns; `side` is which way they run from the corner at x."""
    n = round((y1-y0)/high); h = (y1-y0)/n; w = lambda i: wide[i % 2]
    return fine([plate(rect(*sorted((x, x+side*w(i))), y0+h*i+.008, y0+h*(i+1)-.008), .028, mat) for i in range(n)])+coarse(plate(rect(*sorted((x, x+side*sum(wide)/2)), y0, y1), .028, mat).mid)

def bowed_dormer(top, k, floor, z=-.20, half=.56, roof="enamel#8b9498", trim="render:trim"):
    """A dormer with a curved head and a lead roof, in a mansard that rises `k` for every metre back."""
    y0, y1 = top-k*z-.06, top+2.12; rise = .20; wall = Wall("TERRACE", 2*half); hole = (-.36, .36, top+.64, y1-.20); back = lambda y: -(y-top)/k; n = 6
    out = sheet(arch(-half, half, y0, y1, rise, n), [arch(*hole, .11, 4)], trim, z, .10)+moved([casement(wall, (0, floor), -.06, "joinery:trim", 2, 3, hole)], 0, 0, z)+[box((.86, .06, .12), (0, hole[2]-.03, z+.04), trim, bevel=0)]
    for s in (-1, 1): out += [_part([[(s*half, y0, z), (s*half, y1-rise, back(y1-rise)), (s*half, y1-rise, z)][::s]], "slate"), box((.13, y1-rise-y0, .06), (s*(half-.065), (y0+y1-rise)/2, z+.02), trim, bevel=0)]+fine([box((.17, .09, .10), (s*(half-.065), y1-rise-.03, z+.03), trim, bevel=0)])
    e = half+.10; r = (e*e+rise*rise)/(2*rise); a = math.asin(e/r); pts = [(r*math.sin(a*(2*i/n-1)), y1+.05-r+r*math.cos(a*(2*i/n-1))) for i in range(n+1)]; zf = z+.13; faces = []
    for (p, q), (s_, t) in zip(pts, pts[1:]): faces += [[(p, q, zf), (s_, t, zf), (s_, t, back(t)), (p, q, back(q))], [(p, q-.09, zf), (s_, t-.09, zf), (s_, t, zf), (p, q, zf)], [(p, q-.09, z), (s_, t-.09, z), (s_, t-.09, zf), (p, q-.09, zf)]]
    faces += [[(p, q-.09, zf), (p, q, zf), (p, q, back(q)), (p, q-.09, back(q))][::s] for s, (p, q) in ((-1, pts[-1]), (1, pts[0]))]
    return out+[_part(faces, roof, None, 50.)]

def mansion():
    """town_c: four floors with a channelled ground floor, a stone balcony along the first, iron at the windows, and a mansard of slates."""
    W, D, x = T_W, T_D, T_DOOR; top = 13.1; up = 2.7; in_ = 1.15; k = up/in_; out = []; front = Wall("TERRACE", W); BALCONY = 4.06; S = STONE; gate = arch(x-.62, x+.62, .45, 3.244, .30, 8)
    upper, lower = [], [gate]
    for i, j in front.windows(4):
        x0, x1, y0, y1 = front.window(i, j); m = (x0+x1)/2
        if j == 0:
            if i: lower.append(arch(x0, x1, y0, y1, .14, 6)); out += [casement(front, (i, j), -.12, "joinery:trim", 2, 3), ledge(x0-.07, x1+.07, y0, S, .12)]+moved(turned_head(x0, x1, y1, .14, .30, 9, "wall", S), 0, 0, .045)+ironwork(x0+.02, x1-.02, y0+.01, .42, .035, .12, False)
            continue
        if j == 1: y0 = BALCONY+.03
        upper.append(rect(x0, x1, y0, y1)); out += [casement(front, (i, j), -.11, "joinery:trim", 2, 4 if j == 1 else 3, (x0, x1, y0, y1))]+architrave(x0, x1, y0, y1, .13 if j < 3 else .11)
        if j > 1: out.append(ledge(x0-.15, x1+.15, y0, S, .10))
        if j == 1: out += [mould([(0, 0), (.05, 0), (.08, .05), (.17, .06), (.19, .11), (0, .16)], x0-.17, x1+.17, y1+.20, 0., S, (1, 1))]+fine([slab([(0, 0), (0, -.26), (.05, -.24), (.13, -.03), (.13, 0)], .09, S, bevel=0, plane="zy").move(m+s*.60, y1+.21, .02) for s in (-1, 1)])
        if j == 2: out += ironwork(x0-.04, x1+.04, y0+.01, .46, .085, .105)+fine([box((.16, .20, .03), (m, y1+.09, .045), S, bevel=.008, segments=1)])
    out += sheet(rect(-W/2, W/2, 3.60, top), upper, "wall", 0., .15, "render:trim")+quoins(-W/2, BALCONY+.02, top-.55, 1)+quoins(W/2, BALCONY+.02, top-.55, -1)
    # The ground floor: courses with deep joints between them, broken by the openings. Further off it is one plain wall as far out.
    out += fine(sheet(rect(-W/2, W/2, .40, 3.60), lower, "wall#b8b2ac", 0., .16, S))+coarse(sheet(rect(-W/2, W/2, .40, 3.60), lower, "wall", .04, .20, S))+plinth(-W/2, W/2, .40, (0., 7/3.), GREY, .07)
    lines = [.40, .748, 1.096, 1.444]+[1.444+.36*i for i in range(1, 7)]
    for a, b in zip(lines, lines[1:]):
        gaps = [(x-.86, x+.86)]+([front.window(i, 0)[:2] for i in (1, 2)] if 1.4 < a < 3.2 else []); at = -W/2
        for p, q in gaps+[(W/2, W/2)]: out += fine(plate(rect(at, p, a+.014, b-.014), .045, "wall")) if p-at > .06 else []; at = q
    out += fine(_part([[(-W/2, 3.60, .045), (W/2, 3.60, .045), (W/2, 3.62, 0.), (-W/2, 3.62, 0.)]], S))
    # Its gate: two leaves with iron before their glass, in a stone arch with a mask over it.
    out += surround(rect(x-.86, x+.86, .43, 3.60), gate, .06, S)+moved(turned_head(x-.62, x+.62, 3.244, .30, .26, 7, "ashlar#dcd6c8", S), 0, 0, .06)
    for s in (-1, 1):
        c = x+s*.305; out += [leaf(c, .45, .60, 2.44, -.14, ((.05, .30),), 1, knob=-s, brass=False), pane(rect(c-.20, c+.20, 1.36, 2.74), front, -.095, "frosted")]+fine(bars(c-.215, c+.215, 1.345, 2.755, -.09, "joinery:accent", .03, .03, 1, 1), [rod((c-.20+.08*i, 1.36, -.075), (c-.20+.08*i, 2.74, -.075), .008, IRON, 4) for i in range(1, 5)], rings_([(c, 2.05)], -.066, .10, .016, 10, back=False), rings_([(c, 2.50), (c, 1.60)], -.066, .07, .013, 8, back=False))
    out += [box((1.24, .08, .14), (x, 2.92, -.11), "joinery:accent", bevel=0), pane([(x-.62, 2.95), (x+.62, 2.95)]+gate[2:], front, -.15)]+fine([rod((x+.30*s, 2.95, -.12), (x+.42*s, 3.20, -.12), .010, IRON, 4) for s in (-1, -.33, .33, 1)])
    out += [plate(rect(x-.13, x+.13, 3.16, 3.60), .13, S, thin=False)]+fine([blob((x, 3.42, .15), .10, S, 1.1, 1), box((.32, .06, .16), (x, 3.62, .08), S, bevel=0)])
    out += stoop(x, 1.60, 3)+[handrail(x+s*.72, .45, .80) for s in (-1, 1)]+[lantern(x+1.08, 2.70, .05)]+bay_tree(-1.17, .34)+bay_tree(7/6., .34)
    # The balcony on its brackets, with a rail along it and a few pots.
    out += [box((6.5, .12, .60), (0, BALCONY-.06, .30), S, bevel=.012, segments=1), mould([(0, 0), (.05, .02), (.10, .10), (.16, .12), (.16, .17), (0, .17)], -W/2, W/2, BALCONY-.29, 0., S)]
    out += [slab([(0, 0), (0, -.44), (.08, -.42), (.13, -.30), (.24, -.20), (.42, -.12), (.46, 0)], .16, S, bevel=0, plane="zy").move(cx, BALCONY-.12, .03) for cx in (-3.05, -7/6., 7/6., 3.05)]+ironwork(-3.18, 3.18, BALCONY, .92, .54, .12, True, .54)
    for i, px in enumerate((-2.98, -1.17, 1.17, 2.98)): out += pot(px, .27, .13, .24, y=BALCONY, bush=.21 if i % 3 else .17, leaf="leaves#5f7d40" if i % 2 else "leaves#7d8f52", flowers=("a8444a", "d8c46a", "e3ddd0"), seed=i, some=5, sides=8)
    # Cornice, mansard and dormers between party walls that carry the chimneys.
    out += [mould(scaled(CORNICE, 1.15, 1.2), -W/2, W/2, top-.50, 0., S), dentils(-W/2, W/2, top-.42, .06, S, .30, (.13, .13, .13)), mould(scaled(STRING, .8), -W/2, W/2, 10.42, 0., S), spout(W/2-.16, .45, top-.55, .13)]
    out += slope((-W/2, top-.02, .02), (W/2, top-.02, .02), (W/2, top+up, -in_), (-W/2, top+up, -in_), "slate", .06, S)+slope((W/2, top-.02, -D-.02), (-W/2, top-.02, -D-.02), (-W/2, top+up, -D+in_), (W/2, top+up, -D+in_), "slate", .06, S)
    out += slope((-W/2, top+up, -in_), (W/2, top+up, -in_), (W/2, top+up+.45, -D/2), (-W/2, top+up+.45, -D/2), "enamel#7f888c", .03, "enamel#7f888c")+slope((W/2, top+up, -D+in_), (-W/2, top+up, -D+in_), (-W/2, top+up+.45, -D/2), (W/2, top+up+.45, -D/2), "enamel#7f888c", .03, "enamel#7f888c")
    out += [rod((-W/2, top+up+.02, -in_+.03), (W/2, top+up+.02, -in_+.03), .075, "enamel#8b9498", 8, 4)]+fine([_part([[(sx-.02, top+up+.05, -in_), (sx+.02, top+up+.05, -in_), (sx+.02, top+up+.50, -D/2), (sx-.02, top+up+.50, -D/2)]], "enamel#8b9498") for sx in [-W/2+.7*i for i in range(1, 10)]])
    profile = [(.0, top+.02), (-in_, top+up), (-D/2, top+up+.45), (-D+in_, top+up), (-D, top)]
    for s in (-1, 1): out += [side_wall(s*W/2, [(-D, -1.5)]+profile[::-1]+[(0, -1.5)]), coping(profile, s*W/2-(.24 if s > 0 else 0), s*W/2+(.24 if s < 0 else 0), .20, "wall#d0ccc6"), coping([(a, b+.20) for a, b in profile], s*W/2-(.27 if s > 0 else 0), s*W/2+(.27 if s < 0 else 0), .05, GREY)]
    for dx in (-7/3., 0., 7/3.): out += moved(bowed_dormer(top, k, 4), dx)
    out += flank(W, D, 3)+stack(3.0, top+1.6, top+4.5, -5.6, .62, 1.9, 6)
    return out+moved(rear(W, top, 4)+[gutter(-W/2, W/2, top-.02, .07)], 0, 0, -D, 180.)

@prop
def town_c(): return mansion()

# Houses that stand by themselves.

def panel(a, b, make):
    """What make(its width) gives, set on the line from a to b on the ground, (x, z); it looks to the left of whoever walks from b to a."""
    dx, dz = b[0]-a[0], b[1]-a[1]; w = math.hypot(dx, dz); return moved(make(w), (a[0]+b[0])/2, 0, (a[1]+b[1])/2, math.degrees(math.atan2(-dz, dx)))

def climber(x, y0, y1, wide, seed=0, n=34, flowers=("b8587a",), z=0.):
    """What grows up a wall from a stem at x: a mat of leaves with a ragged edge, clumps standing out of it, and flowers."""
    r = random.Random(seed); cy, h, k = (y0+y1)/2, (y1-y0)/2, 22; edge = [(x+wide/2*math.cos(2*math.pi*i/k)*r.uniform(.72, 1.05), cy+h*math.sin(2*math.pi*i/k)*r.uniform(.82, 1.04)) for i in range(k)]
    out = [rod((x+.05, -.2, z+.04), (x, y0+.3, z+.04), .028, "boards#5d4a3a", 5), _part([[(px, py, z+.03) for px, py in edge]], "leaves#4f6e37")]; at = []
    for i in range(n):
        if i < k: px, py = edge[i]; f = r.uniform(.80, .98); at.append((x+(px-x)*f, cy+(py-cy)*f))
        else: a, f = r.uniform(0, 6.28), r.uniform(.05, .75); at.append((x+wide/2*math.cos(a)*f, cy+h*math.sin(a)*f))
    for px, py in at: c = blob((0, 0, 0), r.uniform(.11, .20), r.choice(["leaves#5f7d40", "leaves#6d8a45", "leaves#587a3c"]), 1.); bmesh.ops.scale(c.bm, verts=c.bm.verts, vec=(1.15, .95, .42)); out += fine(c.move(px, py, z+.04))
    for _ in range(n//2): px, py = r.choice(at); out += fine(blob((px+r.uniform(-.12, .12), py+r.uniform(-.12, .12), z+r.uniform(.09, .13)), r.uniform(.030, .048), "leaves#"+r.choice(flowers)))
    return out

def rafters(x0, x1, y, z, each=.55, mat="joinery:trim"):
    """The ends of rafters under an eaves, `z` the wall they come through; they slope down with the roof."""
    n = round((x1-x0)/each); w = .06; faces = []
    for i in range(n):
        x = x0+(x1-x0)*(i+.5)/n; a, b, c, d = (y, z), (y-.24, z+.34), (y-.33, z+.30), (y-.13, z)
        for sx in (-1, 1): faces.append([(x+sx*w/2, *p) for p in ((a, d, c, b) if sx > 0 else (a, b, c, d))])
        faces += [[(x-w/2, *d), (x+w/2, *d), (x+w/2, *c), (x-w/2, *c)][::-1], [(x-w/2, *c), (x+w/2, *c), (x+w/2, *b), (x-w/2, *b)]]
    return fine(_part(faces, mat))

def verge(D, top, up, x, s, out_=.35, mat="joinery:trim", wide=.20):
    """The boards along the edge of a gabled roof, at x and looking along it to the side s."""
    half = D/2; k = up/half; faces = []
    for a, b in ((out_, -half), (-half, -D-out_)):
        ya, yb = [top+up-abs(z+half)*k for z in (a, b)]; f = [(x, ya-wide, a), (x, yb-wide, b), (x, yb, b), (x, ya, a)]; faces.append(f if s > 0 else f[::-1])
    return [_part(faces, mat)]

def gabled_roof(W, D, top, up, out_=.35, over=.18, roof="pantile", trim="joinery:trim", cap=None):
    """Both slopes of a roof whose ridge runs along the street, its boards and its ridge tiles."""
    k = up/(D/2); x = W/2+over; y = top-out_*k
    return slope((-x, y, out_), (x, y, out_), (x, top+up, -D/2), (-x, top+up, -D/2), roof, .07, trim)+slope((x, y, -D-out_), (-x, y, -D-out_), (-x, top+up, -D/2), (x, top+up, -D/2), roof, .07, trim)+hips(-x, x, top+up, -D/2, cap or roof)+[p for s in (-1, 1) for p in verge(D, top, up, s*(x+.012), s, out_, trim)]

def gable_ends(W, D, top, up, mat="wall"):
    return [side_wall(s*W/2, [(-D, -1.5), (-D, top), (-D/2, top+up-.03), (0, top), (0, -1.5)], mat) for s in (-1, 1)]

def pair_of_houses():
    """semi: two houses under one tiled roof, each with a canted bay of two floors under a timbered gable, and a tiled hood over its door."""
    W, D, top, up = 14.4, 9.6, 6.7, 3.6; k = up/(D/2); out = []; T = "joinery:trim"; front = Wall("TERRACE", W); over = Wall("TERRACE", 2.6); holes = []; r = random.Random(4)
    for s in (-1, 1):
        x = s*5.9; x0, x1, y0, y1 = over.window(0, 1); holes += [rect(x-.52, x+.52, .15, 2.62), rect(x+x0, x+x1, y0, y1)]
        out += moved([light(over, (0, 1), None, -.10, T, 3, 2), ledge(x0-.07, x1+.07, y0, GREY), gauged(x0, x1, y1, .22, .08, 9)], x)
        # The door: glass over panels, with a light over it, and a tiled hood on two struts.
        out += [leaf(x, .15, 1.0, 2.05, -.11, ((.08, .30), (.35, .53)), 2, knob=-s, ring_=False), box((1.04, .06, .12), (x, 2.22, -.09), T, bevel=0)]+bars(x-.52, x+.52, 2.25, 2.62, -.09, T, .045, .05, 3, 1)+[pane(rect(x-.52, x+.52, 2.25, 2.62), front, -.11)]
        out += fine(bars(x-.36, x+.36, 1.30, 2.08, -.075, "joinery:accent", .04, .02, 3, 1))+[pane(rect(x-.36, x+.36, 1.30, 2.08), front, -.08, "frosted")]+architrave(x-.52, x+.52, .15, 2.62, .10, .03, "render:trim")
        a = x-.98; b = x+.98; ye, yr, zf = 2.66, 3.38, 1.02
        out += slope((b, ye, zf), (b, ye, 0.), (x, yr, 0.), (x, yr, zf), "pantile", .06, T)+slope((a, ye, 0.), (a, ye, zf), (x, yr, zf), (x, yr, 0.), "pantile", .06, T)+[plate([(x-.80, 2.72), (x+.80, 2.72), (x, 3.30)], .03, "render#e6e1d4", .82), box((1.70, .10, .10), (x, 2.70, .88), T, bevel=0)]
        out += [box((.09, .10, .92), (x+q*.80, 2.70, .46), T, bevel=0) for q in (-1, 1)]+[rod((x+q*.80, 1.95, .03), (x+q*.80, 2.64, .74), .045, T, 4, 4) for q in (-1, 1)]+fine([box((.10, 1.0, .06), (x+q*.80, 2.18, .03), T, bevel=0) for q in (-1, 1)])
        out += [box((1.7, .15, .95), (x, .075, .475), GREY, bevel=.012, segments=1), box((1.64, 1.2, .90), (x, -.61, .45), GREY, bevel=0)]+fine(box((.80, .02, .45), (x, .16, .42), "boards#7a5c3e", bevel=0), box((.24, .26, .12), (x-s*.86, 1.98, .06), "enamel#20343f", bevel=.006, segments=1))+lantern(x+s*1.12, 2.30, 0.)
        out += pot(x+s*1.02, .42, seed=6+s, flowers=("d8c46a", "a8444a"))
        # The bay: three faces with windows, tiles hung between the floors, and over it a gable of timber and plaster on brackets.
        cx = s*2.6; A, B = (cx-1.5, .1), (cx-1.0, 1.1); E_, F = (cx+1.0, 1.1), (cx+1.5, .1)
        def face_(w):
            wall = Wall("TERRACE", w); q = w/2-(.34 if w > 1.5 else .24); got = []; hs = [(-q, q, 1.05, 3.24), (-q, q, 4.544, 6.30)]
            for j, h in enumerate(hs): got += cross_window(wall, (0, j), h, -.08, T, .66)+[ledge(h[0]-.08, h[1]+.08, h[2], GREY, .07)] if w > 1.5 else casement(wall, (0, j), -.08, T, 1, 3, h)+across(h[0]+.03, h[1]-.03, h[2], h[3], -.05, T, (h[2]+(h[3]-h[2])*.66,), (), .07)+[ledge(h[0]-.05, h[1]+.05, h[2], GREY, .07)]
            return got+sheet(rect(-w/2, w/2, -1.5, top), [rect(*h) for h in hs], "wall", 0., .12, T)+[plate(rect(-w/2, w/2, 3.42, 4.40), .035, "pantile#a86f56"), box((w+.03, .07, .08), (0, 4.42, .03), T, bevel=0), box((w+.03, .06, .07), (0, 3.40, .03), T, bevel=0), box((w+.04, .10, .06), (0, .34, .02), GREY, bevel=0)]
        for p, q in ((A, B), (B, E_), (E_, F)): out += panel(p, q, face_)
        out += moved(timbered_gable(3.0, top-.02, 1.75, k), cx, 0, 1.12)
        out += fine([slab([(0, 0), (0, -.42), (.06, -.40), (.44, -.05), (.44, 0)], .08, T, bevel=0, plane="zy").move(cx+q*1.34, top-.05, .66) for q in (-1, 1)])
    out += sheet(rect(-W/2, W/2, -1.5, top), holes, "wall", 0., .14, "render:trim")+gable_ends(W, D, top, up)+gabled_roof(W, D, top, up)+rafters(-W/2, W/2, top-.06, 0.)
    out += [box((b-a, .12, .07), ((a+b)/2, .38, .02), GREY, bevel=0) for a, b in ((-W/2, -6.54), (-5.26, -4.1), (-1.1, 1.1), (4.1, 5.26), (6.54, W/2))]+[spout(0., .2, top-.40, .08)]+[gutter(a, b, top-.22, .38) for a, b in ((-W/2-.15, -4.3), (-.9, .9), (4.3, W/2+.15))]+flank(W, D, 2, -4.8)
    out += stack(0., top+1.4, top+4.75, -5.05, 1.2, .9, 3)+[p for s in (-1, 1) for p in stack(s*6.6, top+.7, top+4.2, -6.4, .62, .8, 2)]+climber(-.55, .3, 3.6, 1.0, 3, 22, ("c77a86", "e3ddd0"))
    for s in (-1, 1): out += fine([box((.03, .75, .75), (s*(W/2+.03), top+1.35, -D/2), T, bevel=0)]+[box((.02, .04, .66), (s*(W/2+.05), top+1.08+.13*i, -D/2), T+"#b0b0b0", bevel=0) for i in range(5)])
    return out+moved(rear(W, top, 2, (1, 4), .15)+[gutter(-W/2, W/2, top-.22, .38)], 0, 0, -D, 180.)

def timbered_gable(w, y, up, k):
    """A gable that stands forward over a bay, its foot at y and its roof running back to one that rises `k` for every metre: plaster between posts."""
    T, half, z = "joinery:trim", w/2, .0; e = half+.22; ye, yr = y-.22*up/half, y+up; back = lambda h: -(h-y)/k-1.1; out = [eased(_part([[(-half, y, .01), (half, y, .01), (0, y+up-.03, .01)]], "render#f8f4ea"), .36)]
    out += slope((e, ye, .16), (e, ye, back(ye)-.4), (0, yr, back(yr)), (0, yr, .16), "pantile", .06, T)+slope((-e, ye, back(ye)-.4), (-e, ye, .16), (0, yr, .16), (0, yr, back(yr)), "pantile", .06, T)
    out += [_part([[(s*e, ye-.17, .165), (s*e, ye, .165), (0, yr, .165), (0, yr-.19, .165)][::-s]], T) for s in (-1, 1)]+[box((w-.16, .20, .14), (0, y+.02, .02), "boards#4a3a2e", bevel=0)]
    out += fine([plate(rect(px-.05, px+.05, y+.10, y+up*(1-abs(px)/half)-.10), .045, "boards#4a3a2e", thin=False) for px in (-.78, -.26, .26, .78)]+[box((1.45, .12, .05), (0, y+.78, .035), "boards#4a3a2e", bevel=0)])+coarse(plate(rect(-.07, .07, y+.10, y+up-.12), .045, "boards#4a3a2e").mid, plate(rect(-.72, .72, y+.72, y+.84), .05, "boards#4a3a2e").mid)
    return out+moved([_part([[(-half, y, 0.), (half, y, 0.), (half, y, -1.2), (-half, y, -1.2)][::-1]], "render#cfcabd")], 0, -.08)+[_part([[(s*half, y-.1, 0.), (s*half, y-.1, -1.2), (s*half, y+.02, -1.2), (s*half, y+.02, 0.)][::s]], T) for s in (-1, 1)]

@prop
def semi(): return pair_of_houses()

def hipped(x0, x1, z0, z1, y, up, roof="pantile", trim="joinery:trim", caps=True):
    """Four slopes from eaves at y to a ridge along the longer way."""
    w, d = x1-x0, z1-z0; i = min(w, d)/2; a, b = ((x0+i, (z0+z1)/2), (x1-i, (z0+z1)/2)) if w >= d else (((x0+x1)/2, z0+i), ((x0+x1)/2, z1-i)); A, B = (a[0], y+up, a[1]), (b[0], y+up, b[1])
    front = (A, B) if w >= d else (B, B); back = (A, B) if w >= d else (A, A); left = (A, A) if w >= d else (A, B); right = (B, B) if w >= d else (A, B)
    out = slope((x0, y, z1), (x1, y, z1), front[1], front[0], roof, .07, trim)+slope((x1, y, z0), (x0, y, z0), back[0], back[1], roof, .07, trim)
    out += slope((x0, y, z0), (x0, y, z1), left[1], left[0], roof, .07, trim)+slope((x1, y, z1), (x1, y, z0), right[0], right[1], roof, .07, trim)
    if caps: out += [rod(p, q, .10, roof, 7, 4) for p, q in ((( x0, y, z1), front[0]), ((x1, y, z1), front[1]), ((x0, y, z0), back[0]), ((x1, y, z0), back[1]))]+([rod(A, B, .11, roof, 7, 4)] if (Vector(A)-Vector(B)).length > .1 else [])
    return out

def louvred(hole, z=0., ajar=0., mat="joinery:accent", wide=.42):
    """Louvred shutters whose slats lean out of a frame, plain boards further off."""
    x0, x1, y0, y1 = hole; h = y1-y0; out = []; n = 13
    for s in (-1, 1):
        leaf_ = fine(box((wide, h, .012), (s*wide/2, (y0+y1)/2, .006), mat+"#8e8e8e", bevel=0), strips([(min(s*a, s*b), max(s*a, s*b), y0, y1, .045, .04) for a, b in ((0., .05), (wide-.05, wide))]+[(min(s*.05, s*(wide-.05)), max(s*.05, s*(wide-.05)), y, y+.06, .043, .038) for y in (y0, (y0+y1)/2-.03, y1-.06)], mat))
        rows = [(y0+.07+(h-.14)*i/n, y0+.07+(h-.14)*(i+1)/n) for i in range(n) if i != n//2]; leaf_ += fine(_part([[(s*wide/2-wide/2+.05, a, .034), (s*wide/2+wide/2-.05, a, .034), (s*wide/2+wide/2-.05, b, .012), (s*wide/2-wide/2+.05, b, .012)] for a, b in rows], mat, X))
        leaf_ += coarse(box((wide, h, .045), (s*wide/2, (y0+y1)/2, .0225), mat+"#d8d8d8", bevel=0)); out += [p.turn(-s*ajar).move((x0 if s < 0 else x1)+s*.02, 0, z) for p in leaf_]
    return out

def balusters(a, b, y, high=.85, each=.19, mat="render#ded8ca", ends=(True, True)):
    """A balustrade of turned posts between piers, from a to b, (x, z)."""
    a, b = Vector((a[0], y, a[1])), Vector((b[0], y, b[1])); d = b-a; n = max(1, round(d.length/each)); u = d.normalized()*.14; out = [box_between(p+u*on, q-u*off, h, w, mat) for on, off in (ends,) for p, q, h, w in ((a+Y*(high-.10), b+Y*(high-.10), .10, .20), (a, b, .08, .17))]
    for p in out: refine(p, .9)
    out += [p for i in range(1, n) for p in [lathe([(.030, .08), (.050, .22), (.055, .30), (.028, .52), (.035, high-.10)], mat, 6).move(*(a+d*i/n))]]
    for p in out[2:]: q = p.bm; lo = min(v.co.y for v in q.verts); x, z = sum(v.co.x for v in q.verts)/len(q.verts), sum(v.co.z for v in q.verts)/len(q.verts); p.mid = rod((x, lo, z), (x, y+high-.10, z), .035, mat, 3, 3)
    return out+[box((.26, high+.06, .26), tuple(p+Y*(high+.06)/2), mat, bevel=0) for p, on in ((a, ends[0]), (b, ends[1])) if on]+fine([box((.32, .06, .32), tuple(p+Y*(high+.08)), mat, bevel=.008, segments=1) for p, on in ((a, ends[0]), (b, ends[1])) if on])

def italianate():
    """villa: five windows wide with louvred shutters, a hipped roof on brackets, a porch of four columns that carries a balcony, and a coach house beside it."""
    W, D, top = 11., 10., 6.75; T, S = "render#ded8ca", STONE; front = Wall("TERRACE", W); holes = []; out = []; FLOOR = .30; DECK = 3.42
    for i, j in front.windows(2):
        hole = x0, x1, y0, y1 = front.window(i, j); m = (x0+x1)/2
        if i == 2:
            if j == 0: holes.append(rect(m-.55, m+.55, FLOOR, 2.98))
            else: hole = (x0, x1, DECK+.08, y1); holes.append(rect(*hole)); out += [casement(front, (i, j), -.10, "joinery:trim", 2, 4, hole), louvred(hole, wide=.36)]+architrave(*hole, .10, .035, T)
            continue
        holes.append(arch(x0, x1, y0, y1, .12, 6) if j == 0 else rect(*hole)); out += [light(front, (i, j), None, -.10, "joinery:trim", 2, 2), louvred(hole, 0., 5. if (i+j) % 3 == 0 else 0., wide=.37), ledge(x0-.07, x1+.07, y0, S)]
        if j == 0: out += [mould([(0, 0), (.04, 0), (.06, .05), (.14, .06), (.15, .11), (0, .15)], x0-.16, x1+.16, y1+.14, 0., T, (1, 1))]+fine([box((.10, .20, .10), (m+s*.52, y1+.06, .05), T, bevel=0) for s in (-1, 1)])
        else: out += [plate(rect(x0-.06, x1+.06, y1+.02, y1+.16), .03, T)]
    out += planter(front.window(0, 0)[0], front.window(0, 0)[1], 1.45, .0, seed=2)+planter(front.window(4, 0)[0], front.window(4, 0)[1], 1.45, .0, seed=6)
    out += sheet(rect(-W/2, W/2, .40, top), holes, "wall", 0., .14, T)+plinth(-W/2, W/2, .40, (), GREY)+quoins(-W/2, .42, top-.35, 1, wide=(.20, .14))+quoins(W/2, .42, top-.35, -1, wide=(.20, .14))+[plate(rect(a, b, 3.72, 3.90), .045, S, thin=False) for a, b in ((-W/2, -1.62), (1.62, W/2))]
    # The door between side lights, behind the porch.
    out += [leaf(0., FLOOR, .92, 2.10, -.12, ((.08, .34), (.42, .92)), 2), box((1.10, .07, .12), (0, FLOOR+2.14, -.10), T, bevel=0)]+bars(-.55, .55, FLOOR+2.18, 2.98, -.10, "joinery:trim", .05, .05, 4, 1)+[pane(rect(-.55, .55, FLOOR+2.18, 2.98), front, -.12)]+architrave(-.55, .55, FLOOR, 2.98, .16, .04, T)
    out += fine([box((.09, 2.10, .05), (s*.505, FLOOR+1.05, -.10), "joinery:trim", bevel=0) for s in (-1, 1)])
    # The porch.
    out += [box((3.2, .14, 1.55), (0, FLOOR-.07, .775), S, bevel=.012, segments=1), box((3.12, 1.6, 1.48), (0, FLOOR-.93, .74), GREY, bevel=0), box((1.8, .15, .32), (0, .075, 1.70), S, bevel=.012, segments=1), box((1.72, 1.0, .28), (0, -.50, 1.68), GREY, bevel=0)]
    for x, z in ((-1.40, 1.38), (1.40, 1.38), (-1.40, .13), (1.40, .13)):
        c = lathe([(.17, 0), (.17, .10), (.13, .13), (.125, .16), (.13, .9), (.105, 2.56), (.12, 2.58), (.12, 2.62), (.17, 2.70)], T, 14).move(x, FLOOR, z); c.mid = rod((x, FLOOR, z), (x, FLOOR+2.7, z), .125, T, 6, 6); out += [c]+fine(box((.38, .06, .38), (x, FLOOR+.03, z), T, bevel=0), box((.36, .07, .36), (x, FLOOR+2.72, z), T, bevel=0))
    out += [box((3.24, .30, 1.60), (0, FLOOR+2.90, .80), T, bevel=0), box((3.44, .08, 1.72), (0, FLOOR+3.08, .85), S, bevel=0)]+dentils(-1.62, 1.62, FLOOR+2.94, 1.60, T, .16, (.08, .07, .05))
    out += balusters((-1.56, .12), (-1.56, 1.52), DECK, ends=(False, True))+balusters((-1.56, 1.52), (1.56, 1.52), DECK, ends=(False, True))+balusters((1.56, 1.52), (1.56, .12), DECK, ends=(False, False))
    out += [p for x in (-1.05, 1.05) for p in pot(x, 1.20, .15, .28, y=DECK, bush=.24, leaf="leaves#6d8a45", flowers=("c77a86", "e3ddd0"), seed=11, some=8, sides=10)]+fine(box((.90, .02, .50), (0, FLOOR+.01, .42), "boards#7a5c3e", bevel=0), rod((0, FLOOR+2.75, .75), (0, FLOOR+2.42, .75), .010), box((.20, .28, .20), (0, FLOOR+2.27, .75), "lamp", bevel=0), box((.26, .03, .26), (0, FLOOR+2.43, .75), IRON, bevel=0), box((.24, .03, .24), (0, FLOOR+2.12, .75), IRON, bevel=0))
    # The roof on its brackets.
    k = 3.3/5.5; out += hipped(-6., 6., -D-.5, .5, top-.30, 3.3)+[plate(rect(-W/2, W/2, top-.38, top-.08), .035, T)]
    for i in range(12): x = -W/2+.28+(W-.56)*(i//2)/5+(-.12 if i % 2 else .12); out += fine(slab([(0, 0), (0, -.30), (.05, -.28), (.10, -.14), (.36, -.05), (.36, 0)], .08, T, bevel=0, plane="zy").move(x, top-.20, .03))
    for s in (-1, 1): out += [side_wall(s*W/2, [(-D, -1.5), (-D, top), (0, top), (0, -1.5)])]
    out += [gutter(-6., 6., top-.34, .54), spout(-W/2+.16, .4, top-.42, .10), rod((-W/2+.16, top-.42, .10), (-W/2+.16, top-.36, .50), .04, IRON, 6, 4)]+flank(W, D, 2, -5., (0, 1))+stack(-3.4, top+.6, top+4.1, -5., .8, 1.0, 3)+stack(3.4, top+.6, top+4.1, -5., .8, 1.0, 3)
    # The coach house: boarded doors with lights in them under a hipped roof.
    X0, X1, Z0, Z1, H = 5.5, 9.1, -7., -1., 2.75; cx = (X0+X1)/2; gate = (cx-1.3, cx+1.3, .08, 2.25); own = Wall("own", 2.6, "store", cell=(2.6, 2.2), foot=.08, on=(0, 1, 0, 1)); yard = []
    yard += sheet(rect(X0, X1, -1.5, H), [rect(*gate)], "wall", 0., .14, T)+[plate(rect(gate[0]-.12, gate[1]+.12, 2.25, 2.45), .03, S), box((2.6, .10, .20), (cx, .03, -.04), GREY, bevel=0)]
    for s in (-1, 1):
        q = cx+s*.65; yard += fine(box((1.28, 2.12, .05), (q, 1.17, -.10), "joinery:accent#b8b8b8", bevel=0), strips([(q-.64+.16*i+.006, q-.64+.16*(i+1)-.006, .12, 1.55, -.06, .015) for i in range(8)], "joinery:accent", Y), strips([(q-.64, q-.54, .11, 2.23, -.045, .03), (q+.54, q+.64, .11, 2.23, -.045, .03), (q-.54, q+.54, 1.52, 1.64, -.047, .03), (q-.54, q+.54, .11, .27, -.047, .03), (q-.54, q+.54, 2.11, 2.23, -.047, .03)], "joinery:accent"), box((.05, .20, .03), (cx+s*.08, 1.10, -.03), IRON, bevel=0), [box((.70, .035, .012), (q+s*.27, y, -.036), IRON, bevel=0) for y in (.40, 1.58)])
        yard += coarse(box((1.29, 2.14, .05), (q, 1.17, -.08), "joinery:accent", bevel=0), ring(q-.54, q+.54, 1.60, 2.14, -.05, .03, "joinery:accent"))+[pane(rect(q-.54, q+.54, 1.64, 2.11), own, -.052)]+fine(strips([(q-.19, q-.17, 1.64, 2.11, -.044, .02), (q+.17, q+.19, 1.64, 2.11, -.044, .02)], "joinery:accent"))
    out += moved(yard, 0, 0, Z1)+[_part([[(X1, -1.5, Z1), (X1, -1.5, Z0), (X1, H, Z0), (X1, H, Z1)]], "wall"), _part([[(X1, -1.5, Z0), (X0, -1.5, Z0), (X0, H, Z0), (X1, H, Z0)]], "wall#dedad6")]
    out += hipped(X0-.02, X1+.25, Z0-.25, Z1+.25, H-.12, 1.15)+moved(climber(0., .5, 2.7, 1.05, 8, 34, ("8d6fae", "b79ac8")), X1-.62, 0, Z1)+[lantern(X0+.28, 2.35, Z1)]
    return out+moved(rear(W, top, 2, (2,), .30)+[gutter(-6., 6., top-.34, .54)], 0, 0, -D, 180.)

@prop
def villa(): return italianate()

def boarded(x0, x1, y0, y1, z, mat="joinery:accent", each=.15, straps=()):
    """A door of upright boards with its iron straps."""
    n = max(1, round((x1-x0)/each)); w = (x1-x0)/n
    return fine(box((x1-x0, y1-y0, .03), ((x0+x1)/2, (y0+y1)/2, z-.03), mat+"#8a8a8a", bevel=0), strips([(x0+w*i+.005, x0+w*(i+1)-.005, y0, y1, z, .02) for i in range(n)], mat, Y), [box(((x1-x0)*.78, .04, .012), (x0+(x1-x0)*.40, y, z+.006), IRON, bevel=0) for y in straps])+coarse(box((x1-x0, y1-y0, .05), ((x0+x1)/2, (y0+y1)/2, z-.025), mat, bevel=0))

def creel(x, y, z, turn=0., mat="boards#8a7152"):
    """A lobster pot: hoops of cane over a slatted foot, and cord round them."""
    out = fine([box((.62, .03, .06), (0, .03, -.16+.107*i), mat, bevel=0) for i in range(4)]); arc = [(.17*math.cos(math.pi*i/6)*1.1, .05+.29*math.sin(math.pi*i/6)) for i in range(7)]
    for q in (-.28, -.09, .09, .28): out += fine(wire([(q, b, a) for a, b in arc], .013, "boards#a58b63", sides=3))
    out += fine([rod((-.29, b, a), (.29, b, a), .010, mat, 3) for a, b in arc[1:-1]], _part([[(p, b*.96, a*.95), (q, b*.96, a*.95), (q, d*.96, c*.95), (p, d*.96, c*.95)][::-1] for p, q in ((-.28, .28),) for (a, b), (c, d) in zip(arc, arc[1:])], "felt#4f5a52"))
    return moved(out+coarse(_part([[(-.29, b, a), (.29, b, a), (.29, d, c), (-.29, d, c)][::-1] for (a, b), (c, d) in zip(arc[::2], arc[2::2])]+[[(q*.29, b, a) for a, b in (arc[::2] if q < 0 else arc[::-2])] for q in (-1, 1)], "boards#7a6950")), x, y, z, turn)

def barrel(x, z, r=.29, high=.86, y=0., mat="boards#7d6246"):
    p = lathe([(r*.86, -.4), (r*.86, .02), (r, high*.35), (r, high*.65), (r*.86, high), (r*.78, high), (r*.78, high-.06), (0, high-.06)], mat, 12).move(x, y, z); p.mid = rod((x, y-.4, z), (x, y+high, z), r*.95, mat, 6, 6); p.mid.mat = mat
    return [p]+fine([lathe([(r*k, h-.02), (r*k+.008, h-.02), (r*k+.008, h+.02), (r*k, h+.02)], IRON, 12).move(x, y, z) for h, k in ((.10, .905), (high*.33, .995), (high*.67, .995), (high-.09, .895))])

def fishers():
    """cottage: thick walls of whitened or coloured rubble with small windows, a slate roof with two dormers, a porch, and what a boat leaves at the door."""
    W, D, top, up = 9.6, 7.2, 3.2, 3.3; k = up/(D/2); M, E, L = "rubble:wall", "rubble#c8bfae", "render#e6e0d2"; T = "joinery:trim"; out = []; own = Wall("own", W, cell=(3.2, 3.), foot=0., on=(.35, .65, .32, .72))
    wins = [(x-.46, x+.46, .98, 2.14) for x in (-3.2, 3.2)]
    out += sheet(rect(-W/2, W/2, -1.5, top), [rect(*h) for h in wins], M, 0., .24, L)
    for n, h in enumerate(wins): out += [light(own, (0, 0), h, -.16, T, 2, 2), ledge(h[0]-.12, h[1]+.12, h[2], "ashlar#8f8b84", .10, .07)]+architrave(*h, .12, .015, L)+(planter(h[0]+.02, h[1]-.02, h[2]+.01, .0, .17, .15, seed=3, flowers=("d08a3c", "a8444a")) if n else [])
    # The porch, with a door in two halves.
    P, H, Z1 = 1.1, 2.3, 1.5; hole = rect(-.48, .48, .10, 2.10); gate = sheet([(-P, -1.), (P, -1.), (P, H), (0, H+1.08), (-P, H)], [hole], E, 0., .16, L)+architrave(-.48, .48, .10, 2.10, .12, .015, L)
    gate += boarded(-.47, .47, .11, 1.168, -.09, straps=(.28, 1.0))+boarded(-.47, .47, 1.176, 2.09, -.09, straps=(1.32, 1.96))+fine(rod((.33, 1.05, -.08), (.33, 1.05, -.02), .012), box((.10, .025, .02), (.30, 1.05, -.015), IRON, bevel=0))+[p for p in rings_mat((0, 1.66), -.082, .15, "joinery:accent")]+[pane([(.13*math.cos(math.pi*i/5), 1.66+.13*math.sin(math.pi*i/5)) for i in range(10)], own, -.075, "frosted")]
    gate += fine(box((.40, .05, .10), (0, 2.36, .04), L, bevel=0), box((.52, .16, .03), (0, 2.52, .02), "joinery:accent", bevel=.006, segments=1))
    out += moved(gate, 0, 0, Z1)+[_part([[(s*P, -1., 0.), (s*P, -1., Z1), (s*P, H, Z1), (s*P, H, 0.)][::-s]], E) for s in (-1, 1)]+[box((1.5, .10, .42), (0, .05, Z1+.21-.02), "ashlar#8f8b84", bevel=.01, segments=1), box((1.44, .9, .36), (0, -.45, Z1+.18), "ashlar#8f8b84", bevel=0)]
    e, ye, yr, zf = P+.18, H-.18*1.0, H+1.12, Z1+.14; back = -(yr-top)/k-.05
    out += slope((e, ye, zf), (e, ye, 0.), (0, yr, back), (0, yr, zf), "slate", .06, T)+slope((-e, ye, 0.), (-e, ye, zf), (0, yr, zf), (0, yr, back), "slate", .06, T)+[_part([[(s*e, ye-.13, zf+.01), (s*e, ye, zf+.01), (0, yr, zf+.01), (0, yr-.14, zf+.01)][::-s]], T) for s in (-1, 1)]
    # The roof, two dormers in it, and a stack at each end.
    out += gabled_roof(W, D, top, up, .32, .10, "slate", T, "slate#7d8288")+gable_ends(W, D, top, up, E)+rafters(-W/2, -P-.2, top-.05, 0., .5)+rafters(P+.2, W/2, top-.05, 0., .5)
    for n, dx in enumerate((-2.75, 2.75)): out += moved(gabled_dormer(top, k, 0, .60, -.42, .55, "slate", T, 1.52, 2, L, Wall("own", 1.2, cell=(1.2, 3.), foot=-3.*n, on=(0, 1, 0, 1))), dx)
    for s in (-1, 1): out += stack(s*3.95, top+1.9, top+4.15, -3.75, .85, .85, 2, "render#cbc4b4")+[p for p in moved(set_on((-.36, .36, 3.55, 4.45), Wall("own", 2.4, cell=(2.4, 3.), foot=-3.-3.*s, on=(0, 1, 0, 1)), head=False), s*W/2, 0, -D/2, 90.*s)]
    # At the door: creels, buoys on a line, a bench, a water butt under the spout, and oars on the end wall.
    out += creel(-2.15, .0, .34)+creel(-2.85, .0, .36, 8.)+creel(-2.45, .34, .35, -6.)+[box((1.5, 1., .44), (-2.5, -.49, .35), "ashlar#8f8b84", bevel=0)]
    for i, (h, c) in enumerate(((2.35, "c8542e"), (2.02, "e6e0d2"), (1.72, "3f6f8c"), (1.40, "d9a441"), (1.10, "c8542e"))): out += fine(lathe([(0, 0), (.055, .03), (.075, .10), (.055, .18), (.02, .21), (0, .21)], "enamel#"+c, 8).move(-1.62+.05*(i % 2), h-.10, .09))
    out += fine(rod((-1.60, .95, .07), (-1.60, 2.62, .05), .008, "felt#a89a80", 4))+settle(3.2, 1.35, .06, "boards#7f8a86")+barrel(4.42, .34)+[spout(4.42, .95, top-.52, .30)]+pot(1.45, .34, seed=4, flowers=("d8c46a", "e3ddd0"))+pot(1.86, .28, .13, .24, bush=.16, leaf="leaves#7f8f6a", seed=5)
    out += [gutter(a, b, top-.24, .34) for a, b in ((-W/2-.08, -P-.22), (P+.22, W/2+.08))]
    out += fine([rod((W/2+.07, 1.95+.12*i, -1.4), (W/2+.07, 1.95+.12*i, -4.6), .022, "boards#a8885c", 6) for i in (0, 1)], [slab([(-.35, -.05), (.35, -.075), (.35, .075), (-.35, .05)], .02, "boards#a8885c", bevel=0, plane="zy").move(W/2+.07, 1.95+.12*i, -4.8) for i in (0, 1)], [box((.12, .32, .03), (W/2+.06, 2.0, z), IRON, bevel=0) for z in (-2., -4.)])
    # The back.
    rows = [rect(*h) for h in wins]; back_ = sheet(rect(-W/2, W/2, -1.5, top), rows+[rect(-.47, .47, .10, 2.12)], M, 0., .20, L)+[q for h in wins for q in [light(own, (0, 0), h, -.12, T, 2, 1), ledge(h[0]-.10, h[1]+.10, h[2], "ashlar#8f8b84", .08, .07)]]
    back_ += boarded(-.46, .46, .11, 2.10, -.10, straps=(.40, 1.75))+architrave(-.47, .47, .10, 2.12, .11, .015, L)+stoop(0., 1.2, 1, .10, .26, "ashlar#8f8b84")+[gutter(-W/2, W/2, top-.24, .34), spout(-W/2+.2, 0., top-.42)]
    return out+moved(back_, 0, 0, -D, 180.)

def rings_mat(c, z, r, mat):
    """One ring of wood, as round a small window in a door."""
    p = rings_([c], z, r, .03, 10, mat, False); return [p.move(0, 0, .02)]

@prop
def cottage(): return fishers()

def farmyard():
    """farmhouse: a stone house, a red boarded barn with a broken roof and braced doors, two silos, and the wall and the clutter of the yard between."""
    out = []; T = "joinery:trim"; S, FLAG = STONE, "ashlar#8f8b84"
    # The house, 13 m by 8.
    W, D, top, up, F = 13., 8., 6.7, 3.4, .30; front = Wall("TERRACE", W); holes, home = [], []; gate = 2
    for i, j in front.windows(2):
        hole = x0, x1, y0, y1 = front.window(i, j); m = (x0+x1)/2
        if (i, j) == (gate, 0):
            holes.append(rect(m-.50, m+.50, F, 2.85)); home += [leaf(m, F, .98, 2.08, -.11, ((.09, .40), (.47, .92))), box((1.0, .06, .12), (m, F+2.11, -.09), T, bevel=0)]+bars(m-.5, m+.5, F+2.14, 2.85, -.09, T, .045, .05, 3, 1)+[pane(rect(m-.5, m+.5, F+2.14, 2.85), front, -.11)]+architrave(m-.5, m+.5, F, 2.85, .18, .05, S)
            home += slope((m-1.0, 3.02, .82), (m+1.0, 3.02, .82), (m+1.0, 3.50, 0.), (m-1.0, 3.50, 0.), "slate", .06, T)+[rod((m+s*.82, 2.25, .03), (m+s*.82, 2.98, .66), .05, T, 4, 4) for s in (-1, 1)]+[box((.10, .10, .80), (m+s*.82, 3.0, .40), T, bevel=0) for s in (-1, 1)]
            home += lantern(m+1.22, 2.45, 0.)+[box((1.5, F, .95), (m, F/2, .47), S, bevel=.012, segments=1)]
            continue
        holes.append(rect(*hole)); home += [light(front, (i, j), None, -.12, T, 2, 2), ledge(x0-.08, x1+.08, y0, S), gauged(x0, x1, y1, .24, .08, 7, "ashlar#c3b9a6")]
        if j == 0: home += louvred(hole, 0., 6. if i % 2 else 0., wide=.40)
    home += sheet(rect(-W/2, W/2, -1.5, top), holes, "wall", 0., .20, "render:trim")+quoins(-W/2, .2, top-.2, 1, wide=(.20, .14))+quoins(W/2, .2, top-.2, -1, wide=(.20, .14))+gable_ends(W, D, top, up)+gabled_roof(W, D, top, up, .32, .12, "slate", T, "slate#7d8288")+rafters(-W/2, W/2, top-.05, 0.)+[gutter(-W/2, W/2, top-.22, .36), spout(W/2-.20, .3, top-.42)]+flank(W, D, 2, -5.)+moved(climber(-.45, .3, 5.4, 1.5, 5, 34, ("b8587a", "e3ddd0"))+climber(.75, .3, 3.5, 1.5, 9, 26, ("b8587a", "e3ddd0")), W/2, 0, -2.2, 90.)
    home += [p for s in (-1, 1) for p in stack(s*5.75, top+2.2, top+4.7, -4.2, .8, 1.1, 3)]+[box((W, 1.66, 1.0), (0, -.67, .50), FLAG, bevel=0)]
    # On the flags before it: a bench, churns, a stack of logs, pots.
    home += settle(3.25, 1.6, .06, "boards#7d6a52")+moved([p for i, (x, z) in enumerate(((5.0, .36), (5.42, .44), (5.24, .74))) for p in churn(x, z)], 0, .15)+[p for i, x in enumerate((-.05, 1.15)) for p in pot(x, .62, y=.15, seed=i, flowers=("a8444a", "d8c46a"))]
    logs = random.Random(3); home += fine([lathe([(0, 0), (.075, 0), (.075, .42), (0, .42)], "boards#8d7252" if (i+j) % 3 else "boards#6f5a42", 7).turn(90, X).move(-5.9+.155*i+(.077 if j % 2 else 0)+logs.uniform(-.01, .01), .24+.135*j, .05) for j in range(6) for i in range(12-(j % 2))])+coarse(box((1.85, .82, .42), (-5.05, .56, .27), "boards#7d6549", bevel=0))
    back = rear(W, top, 2, (1,), F); out += moved(home, -14.5, 0, -1.)+moved(back+[gutter(-W/2, W/2, top-.22, .36)], -14.5, 0, -1.-D, 180.)
    out += moved(red_barn(), 11., 0, -8.)+silo(-14., -27., 13., "concrete#bdb7aa", "enamel#9aa3a6")+silo(-7., -27., 13., "enamel#48626f", "enamel#c9cdcc")
    # The yard's wall of field stones with a gate standing open, a trough, bales and a cart wheel.
    for (a, b), (c, d) in (((-7.7, -.25), (-4.7, -.25)), ((-1.3, -.25), (1.25, -.25)), ((1.25, -.1), (1.25, -7.9))):
        out += [box_between((a, -1.5, b), (c, -1.5, d), 2.48, .42, "rubble#a39a88")]; L = Vector((c-a, 0, d-b)).length; n = max(1, round(L/.42))
        out += coarse(box_between((a, .98, b), (c, .98, d), .14, .50, FLAG))+fine([box_between(p, q, .13+.03*(i % 3), .46+.03*(i % 2), FLAG, .015) for i in range(n) for p, q in [(Vector((a, .98, b)).lerp(Vector((c, .98, d)), (i+.02)/n), Vector((a, .98, b)).lerp(Vector((c, .98, d)), (i+.98)/n))]])
    for x in (-4.6, -1.4): out += [box((.50, 2.9, .50), (x, -.05, -.25), "ashlar#a79f90", bevel=.02, segments=1), box((.62, .10, .62), (x, 1.45, -.25), FLAG, bevel=.015, segments=1)]+fine(lathe([(.10, 0), (.18, .10), (.20, .20), (.14, .33), (0, .38)], FLAG, 10).move(x, 1.50, -.25))
    out += moved(field_gate(2.75), -4.36, 0, -.35, 68.)
    out += [box((.62, 1.6, 2.0), (.62, -.26, -3.6), "ashlar#9b9384", bevel=.02, segments=1), box((.46, .02, 1.84), (.62, .545, -3.6), "glass#2c3a3c", bevel=0)]+fine(rod((.62, .3, -4.75), (.62, 1.25, -4.75), .03, IRON, 6), rod((.62, 1.18, -4.75), (.62, 1.18, -4.45), .022, IRON, 6), rod((.62, 1.18, -4.45), (.62, 1.05, -4.42), .022, IRON, 6), box((.10, .10, .10), (.62, 1.22, -4.75), IRON, bevel=0))
    return out

def churn(x, z):
    p = lathe([(.15, 0), (.17, .02), (.17, .46), (.10, .58), (.10, .66), (.13, .68), (.13, .72), (.04, .76), (0, .76)], "steel#a7adb0", 12).move(x, 0, z); p.mid = rod((x, 0, z), (x, .72, z), .15, "steel#a7adb0", 5, 5); return [p]+fine([box((.03, .12, .07), (x+s*.13, .60, z), "steel#a7adb0", bevel=0) for s in (-1, 1)])

def field_gate(w, mat="boards#8f806a"):
    """A gate of five bars, hung at x = 0."""
    bars_ = [(.22, .10), (.42, .10), (.62, .10), (.84, .10), (1.10, .12)]
    return [box((w, h, .035), (w/2, y, 0), mat, bevel=0) for y, h in bars_]+[box((.09, 1.12, .06), (x, .68, 0), mat, bevel=0) for x in (.05, w-.05)]+fine([box((.07, .95, .03), (w*.52, .68, .03), mat, bevel=0), slab([(.08, .22), (.18, .22), (w-.10, 1.10), (w-.20, 1.10)], .03, mat, bevel=0, plane="xy").move(0, 0, .035)]+[box((.5, .05, .012), (.25, y, .04), IRON, bevel=0) for y in (.42, 1.10)])

BARN_X, BARN_D = [(9., 6.), (6.3, 9.3), (0., 11.1)], 24.

def red_barn():
    """18 m by 24, its front at z = 0: upright boards on a foot of stone, white trim, and a roof of two pitches."""
    R, T, D = "boards#8e4234", "joinery#ddd8cb", BARN_D; W = 9.; out = []; edge = [(-a, b) for a, b in BARN_X[:-1]]
    loft = rect(-.95, .95, 6.7, 8.8); wins = [(s*5.9-.55, s*5.9+.55, 1.9, 3.2) for s in (-1, 1)]; own = Wall("own", 18., "store", cell=(6., 5.), foot=0., on=(0, 1, 0, 1))
    face_ = sheet([(-W, .7), (-2.6, .7), (-2.6, 4.6), (2.6, 4.6), (2.6, .7), (W, .7)]+BARN_X+edge[::-1], [loft]+[rect(*h) for h in wins], R, 0., .16, T); face_[0].grain = Y; out += face_
    for a, b in ((-W, -2.6), (2.6, W)): out += [box((b-a, 2.2, .30), ((a+b)/2, -.40, -.10), "rubble#9a907f", bevel=0), box((b-a, .07, .36), ((a+b)/2, .72, -.10), T, bevel=0)]
    for h in wins: out += [light(own, (0, 0), h, -.08, T, 2, 2)]+architrave(*h, .13, .03, T)+[box((1.4, .10, .12), ((h[0]+h[1])/2, h[2]-.05, .04), T, bevel=0)]
    # Two doors that slide along a rail, not quite shut, crossed with white boards.
    out += [pane(rect(-2.6, 2.6, .05, 4.6), own, -.20), box((8.6, .12, .10), (0, 4.78, .14), IRON, bevel=0), box((8.8, .05, .30), (0, 4.90, .15), T, bevel=0)]+architrave(-2.6, 2.6, .0, 4.6, .16, .03, T)+[box((6., .5, 2.2), (0, -.20, 1.1), "concrete#a29d94", bevel=.02, segments=1)]
    for s, at in ((-1, -1.86), (1, 1.72)): out += moved(braced(2.7, 4.55, R, T), at, .10, .13)
    # The door of the loft, a beam over it, and a lamp on a bent pipe.
    out += moved(braced(.94, 2.06, R, T, once=True), -.475, 6.72, -.02)+moved(braced(.94, 2.06, R, T, once=True), .475, 6.72, -.02)+architrave(-.95, .95, 6.7, 8.8, .14, .035, T)+[box((2.3, .12, .12), (0, 6.64, .04), T, bevel=0), box((.20, .24, 1.7), (0, 9.55, .65), "boards#5f4a38", bevel=0)]+moved(fine(wire([(0, 9.42, 0.), (0, 9.02, 0.)], .02), box((.12, .18, .08), (0, 8.95, 0.), IRON, bevel=0)), 0, 0, 1.35)
    out += fine(wire(bend([(0, 5.35, .02), (0, 5.75, .25), (0, 5.75, .55), (0, 5.55, .62)], .15, 3), .025, sides=6), lathe([(.03, .16), (.06, .14), (.24, 0), (.22, -.01), (.05, .12)], "enamel#33564a", 12).move(0, 5.38, .62), blob((0, 5.40, .62), .07, "lamp", 1.))
    # Corner boards, the boards under the roof, and the sides with their small windows.
    out += [plate(rect(*sorted((s*W, s*(W-.20))), .72, 6.), .035, T) for s in (-1, 1)]; whole = edge+[BARN_X[2]]+BARN_X[:-1][::-1]
    for (a, b), (c, d) in zip(whole, whole[1:]): out += [_part([[(a, b-.24, .50), (c, d-.24, .50), (c, d+.07, .50), (a, b+.07, .50)]], T)]
    for s in (-1, 1):
        w = eased(_part([[(s*W, .7, 0.), (s*W, .7, -D), (s*W, 6., -D), (s*W, 6., 0.)][::s]], R, Y)); out += [w, _part([[(s*(W+.05), -1.5, .05), (s*(W+.05), -1.5, -D), (s*(W+.05), .7, -D), (s*(W+.05), .7, .05)][::s]], "rubble#9a907f"), _part([[(s*(W+.05), .7, .05), (s*(W+.05), .7, -D), (s*W, .76, -D), (s*W, .76, .05)][::s]], T)]
        for z in (-4., -9.3, -14.6, -19.9): out += moved(set_on((-.55, .55, 2.3, 3.5), Wall("own", 2., "store", cell=(2., 4.), foot=0., on=(0, 1, 0, 1)), T, head=False), s*W, 0, z, 90.*s)
        # Two pitches a side.
        (a, b), (c, d), (e, f) = [(x+(.45 if i == 0 else 0), y-(.55 if i == 0 else 0)) for i, (x, y) in enumerate(BARN_X)]; b_ = b; n = .06
        for (p, q), (t, u) in (((a, b_), (c+.12, d-.02)), ((c+.12, d+.02), (e, f+.02))):
            q0, q1 = (s*p, q+n, .50), (s*p, q+n, -D-.50); out += slope(*((q0, q1) if s > 0 else (q1, q0)), *((( s*t, u+n, -D-.50), (s*t, u+n, .50)) if s > 0 else ((s*t, u+n, .50), (s*t, u+n, -D-.50))), "slate#6c7074", .09, T)
        out += fine([box((.32, .14, .10), (s*(W+.16), 5.44, -.9-2.44*i), T, bevel=0) for i in range(10)])
    rear_ = [(-W, -1.5), (W, -1.5)]+BARN_X+edge[::-1]; r = eased(_part([[(-x, y, -D) for x, y in rear_]], R, Y)); out.append(r)
    out += moved(fine(ridge(-(D+.9)/2, (D+.9)/2, BARN_X[2][1]+.08, 0., "slate#7d8184", .10))+coarse(rod((-(D+.9)/2, BARN_X[2][1]+.08, 0.), ((D+.9)/2, BARN_X[2][1]+.08, 0.), .12, "slate#7d8184", 4, 4)), 0, 0, -D/2, 90.)
    # A turret on the ridge that lets the hay breathe.
    y = BARN_X[2][1]; out += [box((1.5, 1.7, 1.5), (0, y+.55, -D/2), T, bevel=0)]+fine([p for q in range(4) for p in moved([box((1.0, .05, .08), (0, y+.60+.13*i, .78), T, bevel=0) for i in range(6)]+[box((1.02, .82, .02), (0, y+.93, .755), "joinery#4d4a45", bevel=0)], 0, 0, -D/2, 90.*q)])
    out += moved(hipped(-1.0, 1.0, -1.0, 1.0, y+1.38, .95, "slate#6c7074", T, False), 0, 0, -D/2)+fine(rod((0, y+2.2, -D/2), (0, y+3.0, -D/2), .02), slab([(-.40, -.05), (.12, -.03), (.12, -.12), (.36, 0), (.12, .12), (.12, .03), (-.40, .06)], .015, IRON, bevel=0, plane="xy").move(0, y+2.85, -D/2), lathe([(0, .16), (.08, .08), (0, 0)], "steel#a88a4c", 10).move(0, y+2.45, -D/2))
    # Round bales on the slab beside the doors, and a ladder against the boards.
    for x, z in ((4.3, .95), (5.75, 1.05)): out += bale(x, z)
    return out+[rod((-4.6+q*.22, .72 if q < 0 else .72, .75), (-4.6+q*.22, 5.0, .12), .035, "boards#8f7a58", 4, 4) for q in (-1, 1)]+[box((.6, 1.7, .5), (-4.6, -.13, .70), "concrete#a29d94", bevel=0)]+fine([rod((-4.82, .95+.30*i, .72-.044*i), (-4.38, .95+.30*i, .72-.044*i), .018, "boards#8f7a58", 5) for i in range(14)])

def braced(w, h, mat, trim, once=False):
    """A door of boards in a white frame, crossed corner to corner."""
    out = [box((w, h, .05), (0, h/2, 0), mat, bevel=0, grain=Y)]; b = .16 if not once else .11; q = (w/2-b, b, h-b) ; rows = [(-w/2, -w/2+b, 0., h, .055, .03), (w/2-b, w/2, 0., h, .055, .03), (-w/2+b, w/2-b, 0., b, .053, .03), (-w/2+b, w/2-b, h-b, h, .053, .03)]
    spans = [(b, h-b)] if once else [(b, h/2-b/2), (h/2+b/2, h-b)]; rows += [] if once else [(-w/2+b, w/2-b, h/2-b/2, h/2+b/2, .053, .03)]
    out += [strips(rows, trim)]
    for y0, y1 in spans:
        for s in ((1,) if once else (1, -1)):
            a, c = Vector((-s*q[0], y0, 0)), Vector((s*q[0], y1, 0)); d = (c-a).normalized(); n = Vector((-d.y, d.x, 0))*b*.42; z = .046 if s > 0 else .051; f = [a+n, a-n, c-n, c+n]; f = f if (f[1]-f[0]).cross(f[2]-f[1]).z > 0 else f[::-1]; out.append(_part([[(p.x, p.y, z) for p in f]], trim))
    return out

def bale(x, z, r=.62, w=1.2):
    """A round bale lying on its side."""
    p = lathe([(0, .02), (r*.3, .0), (r*.32, .03), (r*.6, .01), (r*.63, .035), (r*.9, .0), (r, .06), (r, w-.06), (r*.9, w), (0, w)], "felt#c4a660", 18).turn(90, X).move(x, .05+r, z-w/2); p.mid = rod((x, .05+r, z-w/2), (x, .05+r, z+w/2), r, "felt#c4a660", 8, 8)
    return [p]+coarse(_part([[(x+r*math.cos(2*math.pi*i/8), .05+r+r*math.sin(2*math.pi*i/8), z+w/2) for i in range(8)]], "felt#c4a660"))+fine([lathe([(r, 0), (r+.006, 0), (r+.006, .03), (r, .03)], "felt#8f7d50", 18).turn(90, X).move(x, .05+r, z-w/2+.2+.27*i) for i in range(4)])

def silo(x, z, high, mat, cap, r=2.9):
    """A tower of staves held by hoops, with a dome, a chute down its side and a caged ladder."""
    n = 20; p = lathe([(r, -1.), (r, high-1.)], mat, n).move(x, 0, z); p.mid = lathe([(r, -1.), (r, high-1.)], mat, 14).move(x, 0, z); y = high-1.
    dome = [(r+.10, y-.02), (r+.10, y+.10), (r*.95, y+.52), (r*.74, y+1.05), (r*.42, y+1.42), (.35, y+1.56), (.35, y+1.75), (0, y+1.80)]; top = lathe(dome, cap, n).move(x, 0, z); top.mid = lathe([(r+.08, y), (r*.90, y+.6), (r*.5, y+1.35), (0, y+1.65)], cap, 12).move(x, 0, z)
    hoops = [lathe([(r, h-.05), (r+.045, h-.035), (r+.045, h+.035), (r, h+.05)], "enamel#7b8083", n).move(x, 0, z) for h in [.4+.80*i for i in range(int((y-.4)/.8)+1)]]
    out = [p, top]+fine(hoops); face = z+r
    # The chute, half a pipe up the side to the yard, and the ladder by it.
    c = lathe([(.42, -.6), (.42, y-.3)], cap, 10).move(x-.55, 0, face+.02); c.mid = rod((x-.55, -.6, face+.02), (x-.55, y-.3, face+.02), .42, cap, 5, 5); out += [c]
    lx = x+.45; out += [rod((lx+s*.21, -.3, face+.16), (lx+s*.21, y+.9, face+.16), .022, "enamel#8d9396", 5) for s in (-1, 1)]+fine([rod((lx-.21, .1+.32*i, face+.16), (lx+.21, .1+.32*i, face+.16), .013, "enamel#8d9396", 4) for i in range(int((y+.6)/.32))])
    cage = [(lx-.21, face+.16), (lx-.36, face+.45), (lx-.22, face+.74), (lx, face+.84), (lx+.22, face+.74), (lx+.36, face+.45), (lx+.21, face+.16)]
    out += fine([wire([(a, h, b) for a, b in cage], .012, "enamel#8d9396", sides=3) for h in [2.6+1.05*i for i in range(int((y-1.6)/1.05)+1)]], [rod((a, 2.6, b), (a, y+.6, b), .010, "enamel#8d9396", 3) for a, b in cage[1:-1]])
    return out

@prop
def farmhouse(): return farmyard()

if __name__ == "__main__": main()

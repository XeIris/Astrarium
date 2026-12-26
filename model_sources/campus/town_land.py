"""What stands along every street and out in the country: lamp posts, the villages' jetties, pylons.

    model_sources/campus/build.sh town land [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_kit import *
from town_kit import _part

IRON = "enamel#23282b"

@prop
def lamp_post():
    """A cast post 5.2 m high. Its head is a shade that shines down and nowhere else, for the observatory's sake."""
    out = [lathe([(.17, -.3), (.17, .10), (.15, .14), (.13, .16), (.12, .62), (.135, .66), (.135, .70), (.09, .78), (.075, .90), (.062, 1.0)], IRON, 12), cyl((0, 1.0, 0), (0, 4.62, 0), .058, IRON, end=.044, sides=10, bevel=0)]
    out += fine([lathe([(.075, 0), (.085, .03), (.075, .06)], IRON, 12).move(y=y) for y in (1.0, 2.6, 4.3)]+[box((.10, .34, .012), (0, .40, .128), IRON, bevel=.01, segments=1), box((.012, .05, .02), (.03, .40, .136), "steel", bevel=0)])
    out += fine([_part([[(.128*math.cos(a), .2, .128*math.sin(a)), (.128*math.cos(a+.12), .2, .128*math.sin(a+.12)), (.128*math.cos(a+.12), .6, .128*math.sin(a+.12)), (.128*math.cos(a), .6, .128*math.sin(a))][::-1] for a in [math.pi*(k+.5)/4 for k in range(8)]], IRON)])
    # The shade: a shallow bell, its lamp set up inside it.
    out += [lathe([(.05, 4.60), (.06, 4.72), (.10, 4.76), (.10, 4.80), (.20, 4.86), (.30, 4.79), (.315, 4.765), (.315, 4.75), (.29, 4.76), (.18, 4.83)], IRON, 14), lathe([(0, 4.86), (.10, 4.90), (.05, 4.97), (.02, 5.06), (0, 5.10)], IRON, 10)]
    out += [_part([[(.17*math.cos(-2*math.pi*k/8), 4.80, .17*math.sin(-2*math.pi*k/8)) for k in range(8)][::-1]], "lamp")]
    return out

def rope(x, y, z, r, turns, rise=0., thick=.021, inward=0.):
    """Rope wound round and round, each turn `rise` higher and `inward` nearer the middle."""
    n = int(12*turns); return sweep([((r-inward*i/12)*math.cos(2*math.pi*i/12)+x, y+thick+rise*i/12, (r-inward*i/12)*math.sin(2*math.pi*i/12)+z) for i in range(n+1)], thick, "render#b99d6c")

def boat(kind, tint, seed):
    """An open boat 5.6 m long, its bow at -z, its water at 0: a pulling boat, a motor launch or a small cabin boat."""
    L, B = 2.8, 1.12; r = random.Random(seed)
    # Half-breadth and height of keel, bilge, rubbing strake and gunwale at stations from stern to bow.
    rows = [(L, .86, .98), (L*.55, 1.0, .92), (0., 1.0, .90), (-L*.45, .90, .96), (-L*.80, .58, 1.06), (-L*1.10, .10, 1.18)]
    def ring(z, b, h): return [(0., -.42 if z > -L else .10, z), (b*B*.55, -.34 if z > -L else .2, z), (b*B*.92, .02, z), (b*B, .40, z), (b*B*1.02, h*.62, z)]
    sides = []; inner = []
    for (za, ba, ha), (zb, bb, hb) in zip(rows, rows[1:]):
        p, q = ring(za, ba, ha), ring(zb, bb, hb)
        for i in range(4):
            for s in (1, -1):
                f = [(s*p[i][0], *p[i][1:]), (s*p[i+1][0], *p[i+1][1:]), (s*q[i+1][0], *q[i+1][1:]), (s*q[i][0], *q[i][1:])]
                sides.append(f if s < 0 else f[::-1])
                g = [(s*max(abs(x)-.05, 0.), y+(.05 if i == 0 else 0.), z) for x, y, z in [p[i], p[i+1], q[i+1], q[i]]]; inner.append(g[::-1] if s < 0 else g)
    # Floorboards over the bilge, high enough that no swell shows through them.
    lies = [(b*B*(.92 if z > -L else .55), z) for z, b, h in rows[:-1]]+[(.03, -L*1.02)]
    deck = [[(-a, .21, za), (a, .21, za), (b, .21, zb), (-b, .21, zb)] for (a, za), (b, zb) in zip(lies, lies[1:])]
    t = ring(*rows[0]); stern = [(-x, y, z) for x, y, z in reversed(t[1:])]+t
    out = [_part(deck, "boards#9a7a52", Z), _part(sides, "joinery#"+tint, None, 50.), _part(inner, "boards#a88a62", None, 50.), _part([stern], "joinery#"+tint), _part([[(x*.95, y+.04, z-.05) for x, y, z in reversed(stern)]], "boards#a88a62")]
    for s in (1, -1):
        rim = [(s*ring(*q)[4][0], ring(*q)[4][1], q[0]) for q in rows]; out.append(sweep(rim, [(-.035, -.02), (.035, -.02), (.035, .025), (-.035, .025)], "boards#7a5636"))
        out += fine([sweep([(s*ring(*q)[3][0]*1.01, .40, q[0]) for q in rows], .018, "boards#7a5636")])
    out += [box((1.9, .035, .26), (0, .42, z), "boards#b08e62", bevel=.006, segments=1) for z in (1.9, .5, -.9)]
    if kind == "row": out += fine([cyl((x, .60, 1.7), (x*.7, .52, -1.6), .022, "boards#c4a274", sides=6, bevel=0) for x in (.45, -.4)]+[box((.12, .012, .55), (x*.66, .52, -1.8), "boards#c4a274", bevel=0) for x in (.45, -.4)]+[rope(.2, .22, -1.4, .16, 3, .012, .016, .02)])
    if kind in ("launch", "cabin"): out += [box((.26, .42, .30), (0, .82, L+.16), "enamel#31363a", bevel=.04, segments=2), box((.10, .75, .14), (0, .28, L+.18), "enamel#50575c", bevel=.02, segments=1)]+fine([cyl((0, .80, L), (.08, .88, L-.5), .018, "enamel#31363a", sides=6, bevel=0)])
    if kind == "cabin":
        w = Wall("own", 1.4, "store", cell=(1.4, .6), foot=.8, on=(0, 1, 0, 1)); hut = [box((1.44, .55, 1.6), (0, .66, -.35), "joinery#e4dfd2", bevel=.03, segments=1), box((1.52, .05, 1.8), (0, 1.52, -.38), "joinery#e4dfd2", bevel=.02, segments=1)]
        hut += [box((.06, .62, .06), (x, 1.22, z), "joinery#e4dfd2", bevel=0) for x in (-.68, .68) for z in (-1.1, .4)]+[_part([[(-.66, .93, -1.12), (.66, .93, -1.12), (.66, 1.5, -1.05), (-.66, 1.5, -1.05)][::-1]], "glass")]; out += hut
    if kind == "launch": out += [box((.7, .45, .30), (0, .64, -.2), "joinery#e4dfd2", bevel=.02, segments=1), _part([[(-.4, .86, -.38), (.4, .86, -.38), (.34, 1.18, -.22), (-.34, 1.18, -.22)][::-1]], "glass")]+fine([lathe([(.13, 0), (.145, .012), (.13, .024)], "enamel#23282b", 12).turn(70, X).move(0, .92, .02)])
    # A few things that make it somebody's.
    out += fine([box((.36, .26, .26), (r.uniform(-.4, .4), .35, 1.1), "joinery#"+r.choice(["3c6a72", "a8442f", "c98a3a"]), bevel=.02, segments=1), blob((r.uniform(-.4, .4), .30, -.2), .20, "render#7d8f7a", .5)]+[lathe([(.09, 0), (.12, .10), (.12, .26), (.09, .36), (.03, .40)], "render#d98a3c", 8).move(s*1.2, .25, z) for s in (-1, 1) for z in (-.6, 1.3)])
    return out

@prop
def jetty():
    """A plank jetty on tarred piles, 64 m out to sea and 12 back over the shore, its deck at 0 and the water 1.5 m under it."""
    W, L = 1.6, 64.; r = random.Random(5); out = []; PLANK, PILE = "boards#9a8468", "boards#4a3a2c"
    # The planks are drawn one by one near by, each a little off true.
    n = int((L+12)/.20)
    out += fine([_part([f for i in range(n) for z in [12-.20*(i+.5)] for a, y in [(r.uniform(-.03, .03), r.uniform(-.006, .004))] for f in ([(-W+a, y, z+.092), (W+a, y, z+.092), (W+a, y, z-.092), (-W+a, y, z-.092)], [(-W+a, y-.04, z+.092), (W+a, y-.04, z+.092), (W+a, y, z+.092), (-W+a, y, z+.092)])], PLANK, X)])
    out += coarse(_part([[(-W, 0, 12), (W, 0, 12), (W, 0, -L), (-W, 0, -L)]], PLANK, X))
    out += [box((.10, .24, L+12), (x, -.17, (12-L)/2), PILE, bevel=0, grain=Z) for x in (-W+.12, 0, W-.12)]+[box((2*W+.1, .20, .16), (0, -.38, -2.-7.6*i), PILE, bevel=0) for i in range(9)]
    out += [box((12., .05, 3.), (0, -.022, -L+1.5), PLANK, bevel=0), box((12., .24, .12), (0, -.17, -L+.1), PILE, bevel=0), box((12., .24, .12), (0, -.17, -L+2.9), PILE, bevel=0)]
    piles = [(x, -i*7.6-2.) for i in range(9) for x in (-W-.06, W+.06)]+[(x, z) for x in (-5.9, 5.9) for z in (-L+.2, -L+2.8)]
    for k, (x, z) in enumerate(piles):
        tall = 1.0 if k % 4 < 2 or k > 17 else .02; out += [cyl((x, -7., z), (x, tall, z), .15, PILE, end=.13, sides=10, bevel=0)]
        if tall > .5: out += fine([lathe([(.135, 0), (.15, .02), (.15, .05), (.06, .12), (0, .13)], "steel#8d9698", 10).move(x, tall, z), rope(x, tall-.34, z, .155, 3, .040, .019)])
        out += fine([box((.32, .02, .32), (x, -1.45, z), "leaves#4a5a34", bevel=0)])
    # Ladders, coils of rope, creels and a lifebelt.
    for x, z in ((-W-.10, -30.), (W+.10, -50.)): out += [cyl((x, -2.2, z+s), (x, .75, z+s), .022, "steel#8d9698", sides=6, bevel=0) for s in (-.22, .22)]+fine([cyl((x, -2.+.3*i, z-.22), (x, -2.+.3*i, z+.22), .014, "steel#8d9698", sides=6, bevel=0) for i in range(8)])
    for x, z in ((-1.2, -17.), (1.2, -41.), (-4.6, -62.4)): out += fine([rope(x, 0, z, .27, 4, .036, .02), rope(x, 0, z, .225, 4, .036, .02), rope(x, .10, z, .18, 2, .02, .02, .03)])
    for i, (x, z) in enumerate(((4.6, -62.8), (5.1, -62.2), (4.7, -62.4))): out += [box((.62, .38, .44), (x, .19+(.38 if i == 2 else 0), z), "boards#7a5636", bevel=.02, segments=1).turn(r.uniform(-20, 20), Y, (x, 0, z))]
    out += [box((.10, 1.15, .10), (W-.2, .57, -8.), PILE, bevel=0)]+fine([lathe([(.20, 0), (.30, 0), (.34, .04), (.30, .08), (.20, .08), (.18, .04)], "enamel#d0502c", 16).turn(90, X).move(W-.2, .92, -7.94)])
    for (x, z, turn, kind, tint) in ((-3.6, -22., 0, "launch", "e6e2d6"), (3.4, -38., 180, "row", "3a5f6f"), (-3.4, -52., 0, "row", "8c3528"), (26., -60., 28.6, "cabin", "2f5a55"), (-30., -74., 17., "cabin", "e6e2d6")):
        out += moved(boat(kind, tint, int(x*10)), x, -1.5, z, turn)
        if abs(x) < 10: out += fine([sweep([(x*.72, -.75, z-2.4), (x*.60, -.72, z-2.8), (x*.47, -.25, z-3.3)], .012, "render#c7ab7a")])
    return out, dict(floor=False, reach=.8, rays=18)

@prop
def pylon():
    """A lattice tower 42 m high of angle irons, bolted at gusset plates, with strings of insulators from its arms."""
    out = []; GREY = "enamel#8b9193"; LEVELS = [0., 4.5, 9., 13., 17., 20.5, 24., 27., 30., 33., 36., 39., 42.]; wide = lambda y: 3.1+(.7-3.1)*min(y/26., 1.)
    def iron(a, b, w, near=False):
        a, b = Vector(a), Vector(b); d = (b-a).normalized(); u = d.cross(Z if abs(d.z) < .8 else X).normalized(); v = d.cross(u)
        f = [[a, b, b+u*w, a+u*w], [a, a+u*w, b+u*w, b], [a, a+v*w, b+v*w, b], [a, b, b+v*w, a+v*w]]; p = _part([[tuple(q) for q in g] for g in f], GREY, d); return fine([p]) if near else [p]
    corner = lambda y, q: (wide(y)*(1 if q in (0, 3) else -1), y, wide(y)*(1 if q in (0, 1) else -1))
    for i, (y0, y1) in enumerate(zip(LEVELS, LEVELS[1:])):
        for q in range(4):
            if i % 2 == 0: y2 = LEVELS[i+2]; out += iron(corner(y0-(1. if i == 0 else 0), q), corner(y2, q), .17)
            out += iron(corner(y0, q), corner(y1, (q+1) % 4), .085, i % 2 == 1)+iron(corner(y0, (q+1) % 4), corner(y1, q), .085, True)+iron(corner(y1, q), corner(y1, (q+1) % 4), .08, True)
    for y, x in ((27.6, 8.6), (34.6, 6.4)):
        for s in (-1, 1):
            for z in (-.7, .7): out += iron((0, y+1.6, z), (s*x, y, 0), .12)+iron((0, y-.2, z), (s*x, y, 0), .12)
            for k in (.35, .65): out += iron((s*x*k, y+1.6*(1-k), 0), (s*x*k, y-.2*(1-k), 0), .07, True)
            out += [lathe([(.03, 0), (.03, .1)]+[p for j in range(9) for p in ((.14, .12+.16*j), (.05, .20+.16*j))]+[(.03, 1.6)], "enamel#5c4a3c", 8).move(s*(x-.2), y-1.6, 0)]
    out += [box((.8, .8, .8), (*(corner(0, q)[i] for i in (0,)), -.1, corner(0, q)[2]), "concrete", bevel=.03, segments=1) for q in range(4)]
    out += fine([box((.42, .30, .02), (0, 2.6, wide(2.6)+.05), "enamel#d9b13a", bevel=0)])
    return out, dict(reach=.6, rays=10)

if __name__ == "__main__": main()

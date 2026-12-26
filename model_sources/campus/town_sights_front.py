"""The Hall of Worlds, the roof over the way in, the ticket kiosk and the flags; and the small things of the hall and the garden."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_sights_hall import *
from town_sights_hall import _side, _normal_of, _facing
from town_kit import _part, _box

WORLDS_, GLOBES, FLAGS, BED, CAFE = told("WORLDS"), told("GLOBES"), told("FLAGS"), told("BED"), [(-5.6, -2.4), (0., -2.4), (5.6, -2.4), (-5.6, -7.4), (0., -7.4), (5.6, -7.4)]
STONE, SEAM, OAK, SEAT = "ashlar#b7aa94", "enamel#9b9ea1", "boards#b98a55", "boards#a87c4c"
def quad(a, b, c, d, mat, way): return _facing([a, b, c, d], way, mat)

def bench(x, z, wide=2.3, mat=SEAT, back=False):
    """Slats on two blocks of stone, their tops at .44."""
    out = [box((.34, .36, .52), (x+s*(wide/2-.32), .16, z), "granite#8f887c", bevel=.02, segments=1) for s in (-1, 1)]
    slats = [box((wide, .06, .085), (x, .41, z-.22+.11*i), mat, bevel=.012, segments=1, grain=X) for i in range(5)]
    return out+fine(slats)+coarse(_box((wide, .06, .53), (x, .41, z), mat, 0))

def tree(x, z, high, seed, foot=.35):
    """A light tree with its crown in tiers, a stem that forks, and sky between."""
    r = random.Random(seed); out = []; k = high/6.; lean = (r.uniform(-.12, .12)*k, r.uniform(-.12, .12)*k); top = (x+lean[0]*2, high*.80, z+lean[1]*2)
    out.append(pipe([(x, foot-.1, z), (x+lean[0], high*.36, z+lean[1]), top], .075*k, "boards#6d5a48", 8, .3, light=4)); tones = ["leaves#5e7d3c", "leaves#6f8c45", "leaves#4f6f37", "leaves#7f9a4e"]
    for tier, (up, wide, n) in enumerate(((.42, .20, 5), (.56, .21, 6), (.72, .15, 5), (.86, .07, 3))):
        for i in range(n):
            a = math.tau*i/n+tier*1.1+r.uniform(-.3, .3); d = high*wide*r.uniform(.7, 1.12); p = (x+lean[0]+d*math.sin(a), high*(up+r.uniform(-.035, .045)), z+lean[1]+d*math.cos(a)); size = high*r.uniform(.082, .125)
            leaf = blob(p, size, r.choice(tones), .62, 2 if size > high*.108 else 1); leaf.mid = blob(p, size*1.12, leaf.mat, .66, 0); leaf.mid.piece = leaf.piece; out += [leaf, sprigs(p, size, .62, leaf.mat, r)]
            if i % 2 == 0 and tier < 3: out += fine(strut((x+lean[0]*(up+.4), high*(up-.12), z+lean[1]*(up+.4)), p, .026*k, "boards#6d5a48", 5))
    return out

def sprigs(at, size, squash, mat, r, n=13):
    """Leaves that stand off a clump, so that its outline is not that of a stone."""
    f = []
    for i in range(n):
        d = Vector((r.gauss(0, 1), r.gauss(0, .7), r.gauss(0, 1))).normalized(); p = Vector(at)+Vector((d.x, d.y*squash, d.z))*size*.93; side = d.cross(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1)))).normalized(); tip = (d+Vector((0, -.35, 0))).normalized(); k = size*r.uniform(.26, .42)
        q = [tuple(p), tuple(p+tip*k*.55+side*k*.30), tuple(p+tip*k), tuple(p+tip*k*.55-side*k*.30)]; m = d.cross(side)*.004; f += [q, [tuple(Vector(c)-m) for c in q[::-1]]]
    return fine(_part(f, mat, None, 5.))[0]

@prop
def garden_bed():
    out = [box((16, .92, .22), (0, -.04, z), CONCRETE, bevel=.025, segments=1) for z in (-1.31, -6.49)]+[box((.22, .92, 4.96), (x, -.04, -3.9), CONCRETE, bevel=.025, segments=1) for x in (-7.89, 7.89)]
    r = random.Random(11); out.append(quad((-7.8, .34, -1.4), (7.8, .34, -1.4), (7.8, .34, -6.4), (-7.8, .34, -6.4), "felt#5b4a38", Y))
    # Low planting in drifts, each of one kind, so that it reads as laid out by somebody.
    kinds = [("leaves#6b8646", .20), ("leaves#8d9a5a", .16), ("leaves#8a6f9c", .17), ("leaves#5c7a42", .23), ("leaves#c9a55a", .14)]
    for i in range(16):
        for j in range(5):
            x, z = -7.45+.99*i+r.uniform(-.16, .16), -1.95-.98*j+r.uniform(-.16, .16); mat, size = kinds[int((x*.35+math.sin(z*1.3)*.9+9)) % 5]; p = blob((x, .40+size*.35, z), size*r.uniform(2.0, 2.7), mat, .46, 1); out += fine(p)
    out += coarse(quad((-7.8, .52, -1.4), (7.8, .52, -1.4), (7.8, .52, -6.4), (-7.8, .52, -6.4), "leaves#6b8646", Y))
    for i, (x, z, high) in enumerate(BED): out += tree(x, z, high, 31+i)
    for x in (-4.6, 4.6): out += bench(x, -.6)+[box((2.5, .03, 1.), (x, GROUND+.012, -.6), "granite#8a8378", bevel=0)]
    return out

@prop
def hall_seat():
    out = [box((4.8, .10, .92), (0, .03, -.5), "enamel#363c40", bevel=0), box((3.2, .10, 1.), (0, .39, -.5), SEAT, bevel=.02, segments=1, grain=X)]+[box((.10, .34, .80), (x, .20, -.5), "enamel#363c40", bevel=0) for x in (-1.2, 0, 1.2)]
    r = random.Random(5)
    for s in (-1, 1):
        out += [box((.80, .62, 1.), (s*2., .27, -.5), "render#c9c1b1", bevel=.03, segments=1), quad((s*2-.36, .585, -.04), (s*2+.36, .585, -.04), (s*2+.36, .585, -.96), (s*2-.36, .585, -.96), "felt#4a3c2e", Y)]
        for i in range(8):
            a = math.tau*i/8+s; q = (s*2+.20*math.sin(a), .72+.12*(i % 3), -.5+.26*math.cos(a)); p = blob(q, r.uniform(.17, .25), r.choice(["leaves#5f8048", "leaves#6f8f50", "leaves#4d6d3e"]), .8, 1); out += [p] if i % 2 else fine(p)
        for i in range(9): a = math.tau*i/9; out += fine(_blade((s*2+.05*math.sin(a), .6, -.5+.05*math.cos(a)), a, r.uniform(.7, 1.0), .055, "leaves#6d9150"))
    return out

def _blade(p, a, long, wide, mat):
    """A leaf that rises and bends over, seen from both sides."""
    at = lambda t: Vector(p)+Vector((math.sin(a)*long*.55*t*t, long*(t-.32*t*t*t), math.cos(a)*long*.55*t*t)); n = Vector((math.cos(a), 0, -math.sin(a))); f = []
    for i in range(3):
        u, v = i/3, (i+1)/3; wu, wv = wide*(1-u*u), wide*(1-v*v)+.002; q = [tuple(at(u)-n*wu), tuple(at(u)+n*wu), tuple(at(v)+n*wv), tuple(at(v)-n*wv)]; f += [q, [tuple(Vector(c)-Vector((math.sin(a), -.3, math.cos(a)))*.004) for c in q[::-1]]]
    return _part(f, mat, None, 70.)

def chair(x, z, turn, mat="render#c2954a"):
    out = [box((.42, .035, .42), (0, .445, 0), mat, bevel=.012, segments=1), box((.42, .24, .03), (0, .74, -.215), mat, bevel=.012, segments=1).turn(-8, X, (0, .45, -.2))]+[strut((sx*.18, .43, sz*.17), (sx*.21, GROUND+.01, sz*.21), .013, "enamel#363c40", 5) for sx in (-1, 1) for sz in (-1, 1)]+fine([strut((sx*.17, .44, -.19), (sx*.17, .80, -.235), .012, "enamel#363c40", 5) for sx in (-1, 1)])
    return moved(out, x, 0, z, turn)

@prop
def hall_cafe():
    out = []; r = random.Random(8)
    for i, (x, z) in enumerate(CAFE):
        top = turned([(0, .705), (.40, .705), (.415, .72), (.40, .74), (0, .74)], "boards#c09a68", 24, 10).move(x, 0, z); out += [top, cyl((x, 0, z), (x, .71, z), .035, "enamel#363c40", sides=10), turned([(.24, 0), (.23, .025), (.05, .04), (0, .04)], "enamel#363c40", 18, 8).move(x, GROUND+.012, z)]
        for s in (-1, 1): out += chair(x+s*.62, z+.02*s, -90*s+r.uniform(-14, 14), ("render#c2954a", "render#5f7f86", "render#a65a40")[i % 3])
        if i % 3 != 1:
            # Somebody has just been here.
            out += fine([turned([(.0, 0), (.055, .006), (.075, .018)], "enamel#e4e0d4", 14, 6).move(x+.16, .742, z+.05), turned([(.022, 0), (.040, .055), (.036, .056), (.02, .012), (0, .012)], "enamel#e4e0d4", 12, 6).move(x+.16, .75, z+.05), box((.15, .006, .21), (x-.12, .744, z-.08), "render#ddd6c4", bevel=0).turn(20, Y, (x-.12, .744, z-.08))])
        out += fine([turned([(.035, 0), (.045, .05), (.025, .11), (.02, .11), (0, .10)], "enamel#7fa0a4", 12, 6).move(x-.05, .742, z+.16)]+[blob((x-.05+.02*k, .88+.02*k, z+.16-.015*k), .028, "leaves#d9a648", .8, 0) for k in (-1, 0, 1)])
    # The counter: tiles below, stone above, cakes under a hood, the machine and its cups.
    c = -14.2; out += [box((7., 1.0, .74), (0, .46, c), "render#2f5a58", bevel=0), box((7.1, .06, .86), (0, 1.02, c+.02), "granite#d8d0c0", bevel=.012, segments=1), box((6.9, .10, .70), (0, .01, c), "enamel#2b2f33", bevel=0)]+fine([box((.018, .86, .02), (-3.4+.2*i, .52, c+.375), "render#3a6b68", bevel=.004, segments=1) for i in range(35)]+[box((6.7, .02, .02), (0, .985, c+.40), "lamp", bevel=0)])
    out += [box((2.0, .04, .5), (-1.9, 1.38, c-.02), "steel#b9bfc2", bevel=0), box((2.0, .02, .46), (-1.9, 1.20, c-.02), "steel#b9bfc2", bevel=0)]+[strut((-1.9+s*.98, 1.05, c+t), (-1.9+s*.98, 1.38, c+t), .012, "steel#b9bfc2", 5) for s in (-1, 1) for t in (-.24, .20)]
    for i in range(9): x = -2.75+.21*i; m = ("render#c99a5a", "render#8a4f34", "render#d9b48a", "render#b5564a")[i % 4]; out += fine([turned([(.055, 0), (.07, .02), (.065, .06), (.03, .085), (0, .09)], m, 8, 6).move(x, 1.055, c+.02), turned([(.05, 0), (.06, .02), (.055, .05), (.02, .075), (0, .08)], m, 8, 6).move(x+.06, 1.215, c-.02)])
    out += [box((.86, .44, .50), (1.0, 1.28, c-.08), "steel#b5babd", bevel=.03, segments=2), box((.90, .05, .54), (1.0, 1.52, c-.08), "enamel#363c40", bevel=.01, segments=1)]+fine([cyl((1.0+s*.2, 1.22, c+.17), (1.0+s*.2, 1.17, c+.17), .035, "enamel#363c40", sides=10), strut((1.0+s*.2, 1.20, c+.17), (1.0+s*.2, 1.19, c+.32), .013, "enamel#1f2224")] for s in (-1, 1))
    out += fine([turned([(.026, 0), (.038, .06), (.034, .06), (0, .01)], "enamel#e4e0d4", 7, 5).move(.68+.088*i, 1.545, c-.2+.09*j) for i in range(8) for j in range(3)])+[box((.30, .22, .24), (2.75, 1.16, c-.1), "enamel#363c40", bevel=.012, segments=1)]
    # Behind it a wall of oak with shelves and what there is to drink, under a slatted hood with lamps.
    b = -16.6; out += [box((7., 3.0, .56), (0, 1.48, -16.9), OAK, bevel=.01, segments=1, grain=Y)]+[box((3.0, .04, .26), (-1.9, y, b+.12), "boards#8a6440", bevel=0) for y in (1.35, 1.80, 2.25)]
    for y in (1.37, 1.82, 2.27): out += fine([turned([(.045, 0), (.05, .02), (.05, .15), (.02, .19), (.02, .23), (0, .23)] if i % 3 else [(.06, 0), (.065, .14), (.05, .17), (0, .17)], ("enamel#7a4a34", "enamel#4f6f5a", "enamel#d9cdb4", "enamel#2f4d68")[(i*3+int(y*10)) % 4], 7, 5).move(-3.25+.225*i, y, b+.12) for i in range(13)])
    out += [box((2.7, 1.25, .04), (1.75, 1.95, b+.03), "enamel#22292c", bevel=.006, segments=1)]+fine([letters("COFFEE AND CAKE", .10, "enamel#e2b46a", .55, 2.38, b+.058)]+[q for i, (a, p) in enumerate((("ESPRESSO", "2"), ("LONG BLACK", "3"), ("FLAT WHITE", "3"), ("POT OF TEA", "3"), ("CARROT CAKE", "4"), ("MOON PIE", "4"))) for q in (letters(a, .062, "enamel#e4e0d4", .55, 2.24-.135*i, b+.058), letters(p, .062, "enamel#e4e0d4", 2.85, 2.24-.135*i, b+.058))])
    out += [box((7.2, .08, 3.4), (0, 3.04, -15.5), OAK, bevel=.012, segments=1, grain=X)]+[box((.09, 3.0, .09), (s*3.5, 1.48, -13.86), OAK, bevel=.008, segments=1, grain=Y) for s in (-1, 1)]
    for x in (-2.6, -.9, .9, 2.6): out += [strut((x, 3.0, c), (x, 2.42, c), .006, "enamel#1f2224", 4), turned([(.16, 0), (.13, .07), (.03, .16), (0, .165)], "enamel#a65a40", 16, 7).move(x, 2.27, c), turned([(.0, .004), (.15, .005)][::-1], "lamp", 12, 6).move(x, 2.27, c)]
    return out+[sign("cup", -.42, .42, 3.12, 3.96, -13.90, "enamel#2f5a58"), box((.92, .92, .04), (0, 3.54, -13.93), "enamel#2f5a58", bevel=.01, segments=1)]

@prop
def hall_hung():
    pale = "enamel#e4e0d4"; z = -.056
    out = [box((1.4, 3.5, .32), (0, .75, -.24), "enamel#24323c", bevel=.02, segments=1), box((1.5, .10, .42), (0, .01, -.24), "enamel#1f2224", bevel=0)]
    out += fine([letters("HALL OF", .13, "enamel#e2b46a", -.58, 2.22, z), letters("ROCKETS", .13, "enamel#e2b46a", -.58, 2.03, z)]+lines(["WALK STRAIGHT THROUGH TO THE GARDEN,", "OR STAY UNDER THE BIGGEST ROCKET THAT", "EVER CARRIED ANYBODY.", "", "1  A MOON ROCKET, LYING DOWN", "2  AN ENGINE YOU COULD STAND IN", "3  TWO CAPSULES THAT CAME HOME", "4  THE MOON, 5 M ACROSS", "5  A LANDER AND ITS CAR", "6  SUITS, AND EIGHT STORIES", "7  COFFEE", "", "OPEN DAY AND NIGHT, AND FREE.", "PLEASE LOOK. PLEASE DO NOT CLIMB."], -.58, 1.92, .034, pale, 1.85, z))
    # A plan of it, by the numbers.
    plan = lambda x0, x1, y0, y1, m, d=0.: _part([[(x0, y0, z+d), (x1, y0, z+d), (x1, y1, z+d), (x0, y1, z+d)]], m)
    out += [plan(-.58, .58, .28, .93, "enamel#39505e", -.002)]; f = lambda u, v: (-.56+(u+80)/64*1.12, .29+(v+120)/100*.62)
    for u0, u1, v0, v1, m in ((-71, -61, -115, -26, pale), (-52, -44, -120, -20, "enamel#6f8794"), (-42.5, -36, -41, -36, "enamel#e2b46a"), (-42.5, -37, -54, -44, "enamel#e2b46a"), (-43, -36, -67, -60, "enamel#e2b46a"), (-41, -30, -86, -76, "enamel#e2b46a"), (-26, -22, -83, -79, "enamel#e2b46a"), (-21, -19, -69, -39, "enamel#e2b46a"), (-26, -20, -110, -102, "enamel#a65a40")): (a, b), (c, d) = f(u0, v0), f(u1, v1); out += fine(plan(a, c, b, d, m, .001))
    # The far traveller, its dish toward the way in: ten boxes in a ring, three generators on one arm, eyes on the other.
    c = Vector((29., 12.9, -54.)); body = []; W, D = "enamel#dcd9d2", "enamel#26282b"
    dish = lambda n, m: [turned([(.02, 0), (.7, .10), (1.3, .33), (1.83, .66)], W, n, m), turned([(1.83, .672), (1.3, .342), (.7, .112), (.02, .012)], W, n, m), turned([(1.83, .66), (1.86, .666), (1.83, .672)], W, n, m)]
    body += dish(32, 14)+[turned([(.89, -1.02), (.89, -.55)], "steel#b99a5a", 10, 10, smooth=1.), turned([(0, -.55+.005), (.89, -.55)][::-1], D, 10, 10), turned([(0, -1.02), (.89, -1.02)], D, 10, 10), ball(.36, "steel#c4c8ca", (0, -.72, 0), 14, 8)]+[strut((.8*math.sin(a), -.55, .8*math.cos(a)), (.95*math.sin(a), .16, .95*math.cos(a)), .03, W) for a in (.3, 1.35, 2.4, 3.44, 4.5, 5.55)]
    body += [turned([(.10, 1.42), (.24, 1.46), (.24, 1.50), (0, 1.50)], W, 16, 8)]+[strut((1.2*math.sin(a), .28, 1.2*math.cos(a)), (.12*math.sin(a), 1.44, .12*math.cos(a)), .016, W, 4) for a in (0, 2.09, 4.19)]
    arm = [strut((.8, -.8, 0), (3.6, -1.35, 0), .05, "steel#a9aeb2")]+[p for i in range(3) for p in [cyl((1.95+.56*i, -1.02-.11*i, 0), (2.45+.56*i, -1.12-.11*i, 0), .20, D, sides=16, bevel=0)]+fine([box((.46, .02, .56), (2.2+.56*i, -1.07-.11*i, 0), D, bevel=0).turn(60*k, X, (0, -1.07-.11*i, 0)) for k in range(3)])]
    eyes = [strut((-.8, -.8, 0), (-3.0, -.62, 0), .05, "steel#a9aeb2"), box((.5, .34, .34), (-1.5, -.60, .14), "steel#b99a5a", bevel=.02, segments=1), box((.44, .5, .5), (-3.05, -.40, 0), W, bevel=.02, segments=1)]+[cyl((-3.05, -.36+.22*k, .2), (-3.05, -.36+.22*k, .75-.18*k), .09+.03*(1-k), W, sides=12, bevel=0) for k in (0, 1)]
    body += [p.turn(34) for p in flat(arm+eyes)]+[strut((0, -.8, .8), (.6, -1.15, 7.6), .035, "steel#c9b070", 5)]+[strut((s*.4, -.9, -.7), (s*3.0, -1.6, -5.2), .02, "steel#b9bfc2", 4) for s in (-1, 1)]+[cyl((0, -.79, .90), (0, -.79, .94), .155, "steel#c8a254", sides=20, bevel=0)]
    out += [p.turn(34, X).turn(-28).move(*c) for p in body]+[strut((c.x+dx, 13.3, c.z+dz), (c.x+dx, 23.2, c.z+dz), .012, "enamel#363c40", 4) for dx, dz in ((-.9, .7), (.9, .7), (0, -1.3))]
    # And the ball that was first of all, over the way through.
    s = Vector((13.4, 7.2, -17.)); out += [ball(.29, "steel#c9ced1", tuple(s), 24, 12, 8), hoop(.292, .012, 0, "steel#9ba0a3", 24, 5).turn(70, X).move(*s), strut(tuple(s+Y*.29), (s.x, 25.0, s.z), .006, "enamel#363c40", 4)]
    for sx, long in ((-1, 2.4), (1, 2.4), (-1, 2.9), (1, 2.9)): d = Vector((sx*(.42 if long < 2.5 else .26), -.22 if long < 2.5 else -.36, -.9)).normalized(); out.append(strut(tuple(s+d*.27), tuple(s+d*long), .009, "steel#c9ced1", 5))
    return out

def wave(x0, x1, y0, y1, fields, seed, n=8):
    """A flag out in a light wind, in plain fields: [from, to along it, from, to up it, paint]."""
    at = lambda u, v: (x0+(x1-x0)*u*.97, y0+(y1-y0)*v-.16*u*u, .20*u*math.sin(u*7.+seed+v*.8)); out = []
    for k, (a, b, c, d, m) in enumerate(fields):
        lay = lambda n: _part([q for i in range(n) for q in (lambda u, v: [[(x, y, z+.005*k) for x, y, z in (at(u, c), at(v, c), at(v, d), at(u, d))], [(x, y, z-.012-.005*k) for x, y, z in (at(u, d), at(v, d), at(v, c), at(u, c))]])(a+(b-a)*i/n, a+(b-a)*(i+1)/n)], m, None, 70.)
        p = lay(max(2, round(n*(b-a)))); p.mid = lay(2 if b-a > .5 else 1); p.mid.piece = p.piece; out.append(p)
    return out

def planet(g):
    """A globe that hangs in the hall, with what one would know it by."""
    x, y, z, r, tone, ringed = g; out = []; steel = "enamel#363c40"; top = roof_at(x)-.4
    belts = {"b98f63": [(0, 24, "8f7a66"), (24, 52, "b79a78"), (52, 62, "d8c7ab"), (62, 74, "9a6242"), (74, 84, "d9c6a6"), (84, 97, "e4d8c0"), (97, 108, "a26a48"), (108, 120, "d5bd99"), (120, 134, "b08a66"), (134, 180, "93806c")],
             "c9ae7c": [(0, 30, "b39a70"), (30, 60, "cbb282"), (60, 82, "d9c395"), (82, 98, "e2cfa3"), (98, 124, "cdb486"), (124, 156, "bba276"), (156, 180, "9c8a6c")], "4c78a4": [(0, 50, "3f6690"), (50, 90, "4c78a4"), (90, 130, "5786b0"), (130, 180, "46709a")],
             "c8b48a": [(0, 60, "bfa87c"), (60, 120, "cfbc92"), (120, 180, "c4ae82")], "3f6a8c": [(0, 18, "dde2e2"), (18, 168, "2f5a80"), (168, 180, "dde2e2")], "a8583a": [(0, 12, "d8c9bc"), (12, 60, "96492f"), (60, 172, "b0603e"), (172, 180, "e0d6cc")]}.get(tone, [(0, 180, tone)])
    # Lit from inside after dark, as the hall has no light of its own.
    for a, b, c in belts: out.append(ball(1., "lamp#"+c, (0, 0, 0), 32, max(2, round((b-a)/11)), 12, a, b))
    at = lambda lat, lon, k=1.006: Vector((math.cos(math.radians(lat))*math.sin(math.radians(lon)), math.sin(math.radians(lat)), math.cos(math.radians(lat))*math.cos(math.radians(lon))))*k
    def patch(line, mat):
        c = sum((at(*p) for p in line), Vector((0, 0, 0))).normalized(); f = []
        for (a, b), (d, e) in zip(line, line[1:]+line[:1]):
            p, q = at(a, b), at(d, e); m = (p+q).normalized(); ring_ = lambda s: [(c+(v-c)*s).normalized()*1.008 for v in (p, m, q)]
            for s, t in ((0, .5), (.5, 1.)):
                i, o = ring_(s), ring_(t); f += [[tuple(v) for v in (o[k], o[k+1], i[k+1], i[k])] if s else [tuple(v) for v in (o[k], o[k+1], c*1.008)] for k in (0, 1)]
        p = _part(f, mat, None, 70.); return p if _normal_of(p).dot(c) > 0 else (bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces), p)[1]
    if tone == "3f6a8c":
        # The lands in a few strokes: Africa and Europe toward the glass, Asia, the Americas, Australia.
        lands = [([(36, -8), (37, 10), (31, 32), (12, 44), (11, 51), (-5, 40), (-20, 35), (-34, 20), (-17, 12), (4, 9), (5, -7), (15, -17)], "7d8a4e"), ([(37, -8), (43, -9), (48, -3), (58, 6), (70, 25), (68, 50), (45, 48), (40, 27), (38, 15), (44, 9)], "6f8650"), ([(68, 50), (73, 100), (66, 170), (55, 138), (38, 120), (22, 112), (10, 105), (22, 90), (8, 78), (24, 66), (28, 50), (45, 48)], "82895a"), ([(-12, 131), (-18, 146), (-37, 149), (-34, 116), (-20, 114)], "a8804e"), ([(70, -160), (70, -95), (55, -60), (30, -82), (18, -95), (32, -117), (58, -137)], "6f8650"), ([(11, -73), (5, -52), (-7, -35), (-23, -42), (-52, -70), (-18, -71), (-4, -81)], "5f7d44"), ([(82, -30), (70, -22), (60, -44), (76, -68)], "dfe3e2")]
        out += [patch(l, "lamp#"+m) for l, m in lands]
    if tone == "a8583a": out += [patch([(8, 60), (18, 70), (8, 80), (-8, 74), (-6, 62)], "lamp#5f3a2c"), patch([(-20, -40), (-14, -10), (-24, 10), (-34, -20)], "lamp#7a4430"), patch([(-10, -85), (-6, -62), (-14, -58)], "lamp#6a3c2a")]
    if tone == "8d8984": out += [patch([(a+7*math.cos(t), b+7*math.sin(t)/max(.3, math.cos(math.radians(a)))) for t in [math.tau*i/8 for i in range(8)]], "lamp#a9a59f") for a, b in ((20, 10), (-15, -30), (-40, 25), (35, -50), (5, 55))]
    if tone == "b98f63": out += [patch([(-22+6*math.sin(t), 18+13*math.cos(t)) for t in [math.tau*i/14 for i in range(14)]], "lamp#a8492f")]
    if ringed:
        for a, b, c in ((1.24, 1.52, "a08d6c"), (1.53, 1.95, "d8c49a"), (2.03, 2.27, "bda983")): out += [turned([(b, .006), (a, .006)], "lamp#"+c, 56, 20), turned([(a, -.006), (b, -.006)], "lamp#"+c, 56, 20)]
    for p in out:
        for q in [p]+([p.mid] if hasattr(p, "mid") else []): bmesh.ops.scale(q.bm, verts=q.bm.verts, vec=(r, r, r))
        p.turn({"c9ae7c": 24, "b98f63": 3, "3f6a8c": 23, "4c78a4": 28, "a8583a": 25}.get(tone, 2), Z).turn(12, X).move(x, y, z)
    return indoors(out+[strut((x, y+r*.98, z), (x, top, z), .018, steel, 5), cyl((x, y+r-.02, z), (x, y+r+.06, z), .07, steel, sides=10, bevel=0)])

def roof_at(x): return WORLDS_["eaves"]+WORLDS_["rise"]*(1-abs(x-46)/30)

@prop
def museum():
    W = WORLDS_; x0, x1, z0, z1, h = W["x0"], W["x1"], W["z0"], W["z1"], W["eaves"]; back = z1-W["deep"]; out = []; frame = "enamel#363c40"
    # Its two long walls: big blocks of stone with a slot of glass in each bay, between buttresses.
    for s in (-1, 1):
        wall = Wall("own", 100., "library", cell=(9.1, 4.4), foot=1., on=(0, 1, 0, 1)); holes = [(z0+4+8.9*i-(z0+z1)/2, z0+6.2+8.9*i-(z0+z1)/2) for i in range(10)]
        if s > 0: holes = [(-b, -a) for a, b in holes]
        side = sheet(rect(-50, 50, -1, h), [rect(a, b, 1, 14.2) for a, b in holes], STONE, 0., .34, reveal="ashlar#a3967f")
        for a, b in holes:
            side += [pane(rect(a, b, 1, 14.2), wall, -.32), box((2.5, .12, .5), ((a+b)/2, .96, -.05), "ashlar#a3967f", bevel=0)]+bars(a, b, 1.02, 14.2, -.27, frame, .06, .07, 2, 9, .045)
            for e in (a-.42, b+.42): p = box((.36, 16.2, .42), (e, 7.1, .20), "ashlar#c1b59f", bevel=.03, segments=1); side += [p] if e < a else fine(p)
        side += [mould(scaled(PLINTH, 2.), -50, 50, -.04, 0, "ashlar#a3967f"), mould(scaled(CORNICE, 1.4), -50, 50, h-.75, 0, "ashlar#c1b59f")]+fine([mould(scaled(STRING, 1.2), -50, 50, 15.35, 0, "ashlar#c1b59f")])
        out += moved(side, x0 if s < 0 else x1, 0, (z0+z1)/2, 90*s)
    # Its back, with a door for what is delivered.
    behind = sheet([(-30, -1), (30, -1), (30, h), (0, h+W["rise"]), (-30, h)], [rect(-3, 3, 0, 4.6)], STONE, 0., .3, reveal="ashlar#a3967f")+[box((6, 4.6, .06), (0, 2.3, -.27), "enamel#5f6b69", bevel=0), sign("Deliveries", -2., 2., 4.75, 5.2, .02, "enamel#24303a")]+fine([box((6, .03, .03), (0, .3+.28*i, -.23), "enamel#4d5856", bevel=0) for i in range(16)])
    out += moved(behind, 46, 0, z0, 180)
    # The roof: long sheets with upright seams over boards.
    k = W["rise"]/30; e = 1.2
    for s in (-1, 1):
        a, b = 46+s*(30+e), h-e*k; up = lambda x, d=0.: (h+W["rise"]-abs(x-46)*k)+d
        out += [quad((a, up(a), z0-.6), (a, up(a), z1+.6), (46, up(46), z1+.6), (46, up(46), z0-.6), SEAM, Y), box((.10, .46, 101.2), (a, b-.14, (z0+z1)/2), "enamel#c8c4ba", bevel=0)]
        out += fine([_part(sum(([[(46+s*.1, up(46+s*.1, .07), z), (46+s*.1, up(46+s*.1, .07), z+.04), (a, up(a, .07), z+.04), (a, up(a, .07), z)][::s], [(46, up(46), z+.04), (a, up(a), z+.04), (a, up(a, .07), z+.04), (46, up(46, .07), z+.04)][::-s], [(46, up(46), z), (a, up(a), z), (a, up(a, .07), z), (46, up(46, .07), z)][::s]] for z in [z0+.9+1.25*i for i in range(80)]), []), SEAM, None, 5.)])
        out += [quad((a, up(a)-.36, z1+.6), (46, up(46)-.36, z1+.6), (46, up(46)-.36, back), (a, up(a)-.36, back), "boards#c9a272", Vector((0, -1, 0))), _facing([(a, up(a), z1+.6), (46, up(46), z1+.6), (46, up(46)-.36, z1+.6), (a, up(a)-.36, z1+.6)], Z, "enamel#c8c4ba"), quad((a, up(a)-.36, z0-.6), (a, up(a)-.36, back), (x1 if s > 0 else x0, h-.36, back), (x1 if s > 0 else x0, h-.36, z0-.6), "boards#c9a272", Vector((0, -1, 0))), _facing([(a, up(a), z0-.6), (46, up(46), z0-.6), (46, up(46)-.36, z0-.6), (a, up(a)-.36, z0-.6)], Vector((0, 0, -1)), "enamel#c8c4ba")]
        # Rafters over the foyer.
        for j in range(5): z = -20.6-2.3*j; p = strut((46, up(46)-.62, z), (46+s*24, up(70)-.62, z), .16, OAK, 4); out += [p] if j % 2 == 0 else fine(p)
    out += [box((.5, .16, 101.2), (46, h+W["rise"]+.02, (z0+z1)/2), SEAM, bevel=0)]
    # The two stone ends of the front, and the foyer behind the glass between them.
    for s in (-1, 1):
        c = 46+s*27; out += [quad((c-3, -1, z1), (c+3, -1, z1), (c+3, h+(1.6 if s < 0 else 0), z1), (c-3, h+(0 if s < 0 else 1.6), z1), STONE, Z), quad((c-s*3, GROUND, z1), (c-s*3, GROUND, back), (c-s*3, h+1.4, back), (c-s*3, h+1.4, z1), "ashlar#c1b59f", Vector((-s, 0, 0))), mould(scaled(PLINTH, 2.), c-3, c+3, -.04, z1, "ashlar#a3967f", (1, 1))]
        out += [box((1.5, 7.2, .10), (c, 8.4, z1+.10), ("render#2f4d68", "render#9c4a34")[s > 0], bevel=.01, segments=1), box((1.7, .10, .18), (c, 12.05, z1+.12), frame, bevel=0)]+fine([p.move(c, 0, 0) for p in _badge(s, z1+.16)])
    night = "render#31475c"; out += [_facing([(22, GROUND, back+.02), (70, GROUND, back+.02), (70, h+1.4, back+.02), (46, h+7.6, back+.02), (22, h+1.4, back+.02)], Z, night), quad((22, -.02, z1), (70, -.02, z1), (70, -.02, back), (22, -.02, back), "granite#c3a580", Y)]
    r = random.Random(9); stars = []
    for i in range(170): x, y = r.uniform(22.6, 69.4), r.uniform(5.4, 24.6); d = r.uniform(.03, .085); stars += [[(x-d, y, back+.035), (x, y-d, back+.035), (x+d, y, back+.035), (x, y+d, back+.035)]] if y < roof_at(x)-.8 else []
    out += fine([_part(stars[::2], "lamp"), _part(stars[1::2], "enamel#dfe3e6")])
    # The way on into it, its desk, a model of the road of the planets in the floor, benches and plants.
    out += [box((7.4, 4.6, .16), (46, 2.28, back+.09), OAK, bevel=.02, segments=1, grain=Y), box((6.2, 3.7, .06), (46, 1.84, back+.19), "enamel#17222c", bevel=0), sign("Hall of Worlds", 42.6, 49.4, 3.80, 4.45, back+.185, "enamel#24303a")]+fine([box((.05, 3.7, .06), (46, 1.84, back+.21), "steel#b18f58", bevel=0)]+[cyl((46+s*.16, .8, back+.27), (46+s*.16, 1.5, back+.27), .018, "steel#b18f58", sides=8) for s in (-1, 1)])
    out += [box((5.2, 1.04, .8), (34, .5, -28.4), OAK, bevel=.02, segments=1, grain=X), box((5.4, .06, .96), (34, 1.05, -28.4), "granite#d8d0c0", bevel=.012, segments=1)]+fine([box((5.0, .03, .03), (34, 1.0, -27.97), "lamp", bevel=0), box((.42, .30, .03), (33, 1.28, -28.5), "enamel#1f2224", bevel=.006, segments=1).turn(180+14, Y, (33, 1.28, -28.5)), box((.42, .30, .03), (35.2, 1.28, -28.5), "enamel#1f2224", bevel=.006, segments=1).turn(180-12, Y, (35.2, 1.28, -28.5))]+[cyl((33, 1.08, -28.5), (33, 1.18, -28.5), .03, frame, sides=8), cyl((35.2, 1.08, -28.5), (35.2, 1.18, -28.5), .03, frame, sides=8)])
    disc_ = lambda q0, q1, n, y, mat: _part([[(46+q*math.sin(t), y, -25.2+q*math.cos(t)) for q, t in ((q1, math.tau*i/n), (q1, math.tau*(i+1)/n), (q0, math.tau*(i+1)/n), (q0, math.tau*i/n))] for i in range(n)], mat)
    out += fine([disc_(q-.02, q+.02, 44, -.012, "steel#b18f58") for q in (1.2, 1.9, 2.7, 3.6)]+[disc_(.01, .6, 24, -.011, "granite#d9a648")])
    for x in (56, 62): out += moved(bench(0, 0), x, 0, -27.2)
    for x in (24.2, 67.8): out += [turned([(.44, -.02), (.52, .62), (.46, .64), (.44, .54), (0, .54)], "render#c9c1b1", 20, 8).move(x, 0, -22.6)]+[_blade((x, .55, -22.6), math.tau*i/14+.2*(i % 3), 1.5+.5*(i % 4)/3, .10, "leaves#5f8a4c") for i in range(14)]
    out += [box((46., .05, .12), (46, 17.0, -27.5), "lamp", bevel=0)]
    for g in GLOBES: out += planet(g)
    # The glass wall: its posts, its rails, the doors in it, which are shut, and dashes at the height of her eyes.
    z = z1-.35
    for i in range(20):
        x = x0+6+2.4*i+1.2; door_ = abs(x-46) < 4.2; y0, y1 = 3.4 if door_ else .3, roof_at(x)-.45; out += [box((.10, y1-y0, .30), (x, (y0+y1)/2, z), frame, bevel=0)]
        if not door_: out += fine([box((.02, 12., .34), (x, 6.6, z-.32), "glass", bevel=0)]+[box((.16, .10, .20), (x, y, z-.20), "steel#b9bfc2", bevel=0) for y in (2.4, 6.6, 10.8)])
    out += [box((48., .18, .40), (46, y+.09, z-.0), frame, bevel=0) for y in (3.2, 7.4, 11.6, 15.8)]+[box((19.8, .44, .44), (46+s*14.1, .10, z), "granite#8a8378", bevel=.015, segments=1) for s in (-1, 1)]
    out += [_facing([(22, 17.4, z+.0), (70, 17.4, z), (70, roof_at(70)-.4, z), (46, roof_at(46)-.4, z), (22, roof_at(22)-.4, z)], Z, PANEL_)]
    out += [box((9.4, 1.10, .20), (46, 4.02, z1-.08), "enamel#24303a", bevel=.015, segments=1), sign("Hall of Worlds", 41.5, 50.5, 3.52, 4.52, z1+.025, "enamel#24303a")]
    for i in range(4): out += bars(41.9+2.05*i, 43.95+2.05*i, .0, 3.2, z, frame, .09, .08, 1, 1)+fine([cyl((43.72+2.05*i if i % 2 == 0 else 42.12+2.05*i, .9, z+.10), (43.72+2.05*i if i % 2 == 0 else 42.12+2.05*i, 1.5, z+.10), .018, "steel#b9bfc2", sides=8)])
    for s in (-1, 1): out.append(box((.16, 3.3, .34), (46+s*4.16, 1.6, z), frame, bevel=0))
    out += [dashes(22.2, 69.8, 1.05, z), dashes(22.2, 69.8, 1.55, z)]
    out += [box((.62, .80, .03), (43.0, 1.62, z-.09), "enamel#e4e0d4", bevel=.004, segments=1)]+fine([letters("WE ARE HANGING", .042, "enamel#2f4d68", 42.75, 1.87, z-.068), letters("A NEW PLANET", .042, "enamel#2f4d68", 42.75, 1.79, z-.068)]+lines(["THE HALL OF WORLDS", "OPENS AGAIN SOON.", "MEANWHILE THE HALL", "OF ROCKETS AND THE", "GARDEN ARE OPEN ALL", "HOURS, TO YOUR RIGHT."], 42.75, 1.70, .024, "enamel#2b2f33", 1.8, z-.068))
    out += canopy()+kiosk()
    for i, x in enumerate((34., 46., 58.)): out += bench(x, -9.5, 2.4)
    for i, c in enumerate(FLAGS):
        x = 24+7.3*i; other = FLAGS[(i+3) % 7]; m = "render#"
        fields = [(0, 1, 0, 1, m+c)]+([(0, 1, .36, .64, m+other)] if i % 3 == 0 else [(.0, .36, 0, 1, m+other)] if i % 3 == 1 else [(0, 1, 0, .34, m+other), (0, 1, .66, 1, m+"e4e0d4")])
        out += [box((.9, 1.4, .9), (x, -.30, -5.), "granite#8f887c", bevel=.03, segments=1), cyl((x, .4, -5), (x, 11.6, -5), .07, "enamel#dcd9d2", end=.04, sides=12, bevel=0), ball(.09, "steel#b18f58", (x, 11.66, -5), 10, 6, 5)]+moved(wave(x+.08, x+2.68, 8.8, 10.5, fields, i*1.7), z=-5.)
        out += fine([turned([(.16, .40), (.15, .46), (.08, .52), (.07, .52)], "steel#8f959a", 14, 6).move(x, 0, -5.), strut((x+.075, 1.3, -4.95), (x+.05, 11.4, -4.97), .006, "enamel#e4e0d4", 4), box((.03, .16, .04), (x+.075, 1.25, -4.95), "steel#8f959a", bevel=0)])
    return out

def _badge(s, z):
    """What is on the two cloths by the front: a ringed world, and a road round a star."""
    d = lambda cx, cy, r, m, k, n=24: _part([[(cx+r*math.cos(math.tau*i/n), cy+r*math.sin(math.tau*i/n), z+k) for i in range(n)]], m)
    ring_ = lambda rx, ry, w, m, k, a=0.: _part([[(p*math.cos(a)-q*math.sin(a), 9.+p*math.sin(a)+q*math.cos(a), z+k) for p, q in ((rx*math.cos(t), ry*math.sin(t)), ((rx+w)*math.cos(t), (ry+w)*math.sin(t)), ((rx+w)*math.cos(u), (ry+w)*math.sin(u)), (rx*math.cos(u), ry*math.sin(u)))] for t, u in [(math.tau*i/36, math.tau*(i+1)/36) for i in range(36)]], m)
    return [d(0, 9., .36, "render#d9b25a", .004), ring_(.52, .14, .05, "render#e4e0d4", .008, .3)] if s < 0 else [d(0, 9., .16, "render#e8c98c", .004), ring_(.34, .34, .03, "render#e4e0d4", .004), ring_(.56, .56, .03, "render#e4e0d4", .004), d(.35, 9.02, .07, "render#d9b25a", .008, 14), d(-.34, 9.47, .09, "render#2f4d68", .008, 14)]

def canopy():
    """A roof of white steel over oak, on four trees of timber, and the museum's name along its front."""
    white, top = "enamel#d8d5cf", 7.1; out = [box((30, .30, 14), (0, 6.93, -19), white, bevel=.04, segments=1), quad((-14.9, 6.62, -12.1), (14.9, 6.62, -12.1), (14.9, 6.62, -25.9), (-14.9, 6.62, -25.9), "boards#c9a272", Vector((0, -1, 0)))]
    out += [_part([[(-15, 6.78, -12), (15, 6.78, -12), (14.9, 6.62, -12.1), (-14.9, 6.62, -12.1)][::-1], [(15, 6.78, -26), (-15, 6.78, -26), (-14.9, 6.62, -25.9), (14.9, 6.62, -25.9)][::-1], [(15, 6.78, -12), (15, 6.78, -26), (14.9, 6.62, -25.9), (14.9, 6.62, -12.1)][::-1], [(-15, 6.78, -26), (-15, 6.78, -12), (-14.9, 6.62, -12.1), (-14.9, 6.62, -25.9)][::-1]], white)]
    for x in (-11., 11.):
        for z in (-14., -24.):
            out += [box((.40, 4.9, .40), (x, 2.5, z), OAK, bevel=.05, segments=1, grain=Y), box((.46, .44, .46), (x, .14, z), "enamel#4b5257", bevel=.02, segments=1), box((.44, .22, .44), (x, 4.90, z), "enamel#4b5257", bevel=.02, segments=1)]
            for a in range(4): t = math.radians(45+90*a); out.append(strut((x+.08*math.sin(t), 4.92, z+.08*math.cos(t)), (x+2.1*math.sin(t), 6.60, z+2.1*math.cos(t)), .11, OAK, 6))
    for z in (-15.6, -19., -22.4): out += [box((29, .20, .16), (0, 6.52, z), OAK, bevel=0, grain=X)]
    out += fine([turned([(.0, 6.60), (.11, 6.60)][::-1], "lamp", 12, 6).move(x, 0, z) for x in (-13, -8, -4, 0, 4, 8, 13) for z in (-13.4, -17.3, -20.7, -24.6)])
    out += [box((13.2, 1.44, .14), (0, 7.00, -11.90), "enamel#24303a", bevel=.03, segments=1), sign("Museum of Spaceflight", -6.4, 6.4, 6.36, 7.64, -11.822, "enamel#24303a")]
    return out

def kiosk():
    """Where tickets for the other hall are sold: an oak box with a wide hatch, a shelf, and what it costs."""
    x0, x1, z0, z1 = 5.2, 9.8, -11.6, -8.2; c = 7.5; m = -9.9; out = []; dark = "enamel#363c40"; wall = Wall("own", 4.6, "cafe", cell=(4.6, 3.2), foot=0., on=(0, 1, 0, 1))
    out += moved(sheet(rect(-2.3, 2.3, -.5, 3.0), [rect(-1.65, 1.65, 1.06, 2.42)], OAK, 0., .16, reveal="boards#8a6440")+[pane(rect(-1.65, 1.65, 1.06, 2.42), wall, -.15)]+bars(-1.65, 1.65, 1.06, 2.42, -.12, dark, .05, .06, 3, 1)+[box((3.7, .05, .34), (0, 1.04, .10), "granite#d8d0c0", bevel=.01, segments=1), sign("Tickets", -1.7, 1.7, 2.50, 2.94, .03, "enamel#24303a")], c, 0, z1)
    out += moved(sheet(rect(-2.3, 2.3, -.5, 3.0), [rect(-.45, .45, 0., 2.1)], OAK, 0., .10, reveal="boards#8a6440")+[box((.9, 2.1, .05), (0, 1.05, -.08), dark, bevel=0)]+fine([cyl((.32, .95, 0), (.32, 1.25, 0), .014, "steel#b9bfc2", sides=6)]), c, 0, z0, 180)
    for s in (-1, 1): out += moved([quad((-1.7, -.5, 0), (1.7, -.5, 0), (1.7, 3., 0), (-1.7, 3., 0), OAK, Z)]+[box((1.0, 1.4, .05), (dx, 1.65, .03), t, bevel=.006, segments=1) for dx, t in ((-.72, "enamel#2f4d68"), (.72, "enamel#9c4a34"))]+fine([letters("COMETS", .11, "enamel#e4e0d4", -.72, 1.14, .062, True), letters("UNTIL MARCH", .05, "enamel#e8c98c", -.72, 1.04, .062, True), letters("ROVERS", .11, "enamel#e4e0d4", .72, 1.14, .062, True), letters("FOR CHILDREN", .05, "enamel#e8c98c", .72, 1.04, .062, True)]+_poster(-.72)+_poster(.72, 1)), x1 if s > 0 else x0, 0, m, 90*s)
    out += [box((5.2, .20, 4.1), (c, 3.10, m+.1), "enamel#d8d5cf", bevel=.04, segments=1), box((4.7, .10, 3.5), (c, -.0, m), "granite#8a8378", bevel=0)]+fine([box((4.2, .02, .05), (c, 2.99, z1+.22), "lamp", bevel=0)])
    out += [box((.62, .92, .03), (c+1.98, 1.72, z1+.03), "enamel#22292c", bevel=.004, segments=1)]+fine(lines(["HALL OF WORLDS", "GROWN 9", "UNDER 16 FREE", "STUDENTS FREE", "", "HALL OF ROCKETS", "GARDEN AND YARDS", "FREE, ALWAYS"], c+1.72, 2.12, .034, "enamel#e4e0d4", 2.5, z1+.052))
    return out

def _poster(x, which=0):
    f = lambda pts, m, k: _part([[(x+a, 1.75+b, .058+k) for a, b in pts]], m); circle = lambda cx, cy, r, n=18: [(cx+r*math.cos(math.tau*i/n), cy+r*math.sin(math.tau*i/n)) for i in range(n)]
    if which == 0: return [f([(.08, .18), (.16, .10), (-.40, -.34)], "enamel#8fb0c4", .002), f([(.10, .24), (.20, .12), (-.30, -.22)], "enamel#dfe6e6", .004), f(circle(.15, .20, .09), "enamel#f0e8d0", .006), f([(-.42, .42), (-.40, .40), (-.38, .42), (-.40, .44)], "enamel#e4e0d4", .002), f([(.30, -.18), (.32, -.20), (.34, -.18), (.32, -.16)], "enamel#e4e0d4", .002)]
    return [f([(-.44, -.30), (.44, -.30), (.44, -.12), (.10, -.06), (-.44, -.14)], "enamel#c47a4e", .002), f([(-.26, .0), (.24, .0), (.24, .12), (-.26, .12)], "enamel#e4e0d4", .004), f([(.14, .12), (.18, .12), (.18, .34), (.14, .34)], "enamel#e4e0d4", .004), f([(.06, .34), (.26, .34), (.26, .42), (.06, .42)], "enamel#2b2f33", .006)]+[f(circle(cx, -.06, .075, 14), "enamel#2b2f33", .006) for cx in (-.22, 0, .22)]

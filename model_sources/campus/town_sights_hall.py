"""The Hall of Rockets that she walks into, a wall, an end and a roof at a time, and what is shown in it."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_sights_craft import *
from town_sights_craft import _side, _normal_of
from town_kit import _part, _box

HALL, LYING = told("HALL"), told("LYING")
WOOD, FRAME, PANEL_, BRASS = "boards#b98a55", "enamel#363c40", "glass#3c4b50", "steel#b18f58"
CONCRETE, KERB = "concrete#a9a49a", "granite#8a8378"
GROUND = -.04
RISE = HALL["ridge"]-HALL["eaves"]; ROUND = (HALL["half"]**2+RISE**2)/(2*RISE)
def vault(u): return HALL["ridge"]-ROUND+math.sqrt(ROUND*ROUND-u*u)

def dashes(x0, x1, y, z, skip=()):
    """Marks at the height of her eyes that say there is glass, seen from both sides."""
    n = int((x1-x0)/.48); f = []
    for i in range(n):
        x = x0+(x1-x0)*(i+.5)/n
        if any(a < x < b for a, b in skip): continue
        q = [(x-.13, y, z), (x+.13, y, z), (x+.13, y+.045, z), (x-.13, y+.045, z)]; f += [q, [(a, b, c-.006) for a, b, c in q[::-1]]]
    return fine(_part(f, "enamel#dedcd4"))

def upstand(x0, x1):
    """The low wall that the glass stands on, with a sill she could lean at and the grille that warms it."""
    w, c = x1-x0, (x0+x1)/2
    return [box((w, .90, .40), (c, -.05, -.27), CONCRETE, bevel=0), box((w, .07, .56), (c, .425, -.27), KERB, bevel=.015, segments=1)]+fine([box((w-.6, .22, .02), (c, .20, -.48), "enamel#4b5257", bevel=0)]+[box((w-.7, .012, .03), (c, .13+.045*i, -.488), "enamel#2b2f33", bevel=0) for i in range(4)])

@prop
def hall_side():
    h = HALL["eaves"]; out = upstand(-50, 50)
    for i in range(9):
        x = -50+12.5*i; x = x+.18 if i == 0 else x-.18 if i == 8 else x
        out += [box((.36, h-.1, 1.02), (x, h/2+.45, -1.07), WOOD, bevel=.02, segments=1, grain=Y), box((.46, 1.0, 1.10), (x, .2, -1.07), "enamel#4b5257", bevel=.015, segments=1), box((.44, .5, .7), (x, h-.2, -1.05), "enamel#4b5257", bevel=.015, segments=1)]
        out += fine([box((.62, .05, 1.24), (x, -.01, -1.02), "enamel#4b5257", bevel=0)]+[cyl((x+s*.225, y, z), (x+s*.255, y, z), .028, "steel#8f959a", sides=6, bevel=0) for s in (-1, 1) for y in (.3, .55) for z in (-.8, -1.07, -1.34)])
    for y in (4.2, 8.4, 12.6): out.append(box((100, .16, .26), (0, y+.08, -.27), FRAME, bevel=0))
    out += [box((100, .42, .40), (0, h-.15, -.30), "enamel#c8c4ba", bevel=.02, segments=1), _part([[(-50, 12.72, -.2), (50, 12.72, -.2), (50, h-.36, -.2), (-50, h-.36, -.2)]], PANEL_)]
    for i in range(41):
        if i % 5: out += [box((.07, h-.8, .13), (-50+2.5*i, .44+(h-.8)/2, -.27), FRAME, bevel=0)]
    # Fins of glass that stiffen each length of it against the wind, and the clamps that hold them.
    out += fine([box((.02, 12.1, .30), (-50+2.5*i, 6.5, -.49), "glass", bevel=0) for i in range(41) if i % 5]+[box((.12, .10, .16), (-50+2.5*i, y, -.40), "steel#b9bfc2", bevel=0) for i in range(41) if i % 5 for y in (2.2, 6.2)])
    return indoors(out+dashes(-49.6, 49.6, 1.05, -.24)+dashes(-49.6, 49.6, 1.52, -.24))

@prop
def hall_end():
    E = 30.4; out = upstand(-E, -4)+upstand(4, E)
    for i in range(25):
        x = -30+2.5*i; y0 = .44 if abs(x) > 4.6 else 6.0; y1 = vault(x)-.25; out.append(box((.07, y1-y0, .13), (x, (y0+y1)/2, -.27), FRAME, bevel=0))
        if abs(x) > 4.6: out += fine([box((.02, 12.1, .30), (x, 6.5, -.49), "glass", bevel=0)]+[box((.12, .10, .16), (x, y, -.40), "steel#b9bfc2", bevel=0) for y in (2.2, 6.2)])
    for s in (-1, 1): out.append(box((E-4.6, .16, .26), (s*(E+4.6)/2, 4.28, -.27), FRAME, bevel=0))
    out += [box((2*E, .16, .26), (0, y+.08, -.27), FRAME, bevel=0) for y in (8.4, 12.6, 16.8)]
    n = 24; out.append(_part([[(-30+60*i/n, 12.72, -.2), (-30+60*(i+1)/n, 12.72, -.2), (-30+60*(i+1)/n, vault(-30+60*(i+1)/n)-.2, -.2), (-30+60*i/n, vault(-30+60*i/n)-.2, -.2)] for i in range(n)], PANEL_))
    # Two stouter posts, as the vault is high in the middle, and the portal, 8 m wide and always open.
    out += [box((.34, 23.0, .8), (s*12.5, 11.6, -.86), WOOD, bevel=.02, segments=1, grain=Y) for s in (-1, 1)]
    out += [box((.60, 6.0, 1.56), (s*4.3, 2.9, -.42), WOOD, bevel=.03, segments=1, grain=Y) for s in (-1, 1)]+[box((9.2, .90, 1.56), (0, 5.45, -.42), WOOD, bevel=.03, segments=1, grain=X), box((8.0, .06, 1.3), (0, 4.99, -.42), "enamel#e4e0d4", bevel=0)]
    out += [sign("Hall of Rockets", -3.9, 3.9, 5.06, 5.86, .372, "enamel#24303a"), sign("Way Out", -2.6, 2.6, 5.14, 5.78, 0, "enamel#24303a").turn(180).move(0, 0, -1.215)]
    # Doors slid back against the glass, a mat to leave the rain on, and lamps in the head of the portal.
    for s in (-1, 1): out += fine(moved(bars(-1.9, 1.9, .06, 4.6, 0, "steel#8f959a", .08, .05, 2, 1), s*6.6, 0, -.62))
    out += [box((7.2, .014, 1.6), (0, GROUND+.016, -1.75), "felt#4a4843", bevel=0)]+fine([box((1.1, .03, .14), (x, 4.955, -.1), "lamp", bevel=0) for x in (-2.6, 0, 2.6)])
    return indoors(out+dashes(-E+.2, E-.2, 1.05, -.24, [(-4.8, 4.8)])+dashes(-E+.2, E-.2, 1.52, -.24, [(-4.8, 4.8)]))

MIDDLE = -32.8
@prop
def hall_roof():
    out = []; OPEN = 2.6; skin = lambda us, dy, x0, x1, mat, up: _side([[(x, vault(min(u, 32))-(.55 if u > 32 else 0)+dy, u) for x in (x0, x1)] for u in us], mat, 1 if up else -1, 1)
    steps = [OPEN+(33.6-OPEN)*i/12 for i in range(13)]; few = steps[::2]
    for s in (-1, 1):
        side = []
        for dy, mat, up in ((.35, "enamel#9da3a5", True), (0., "boards#c9a272", False)):
            p = skin(steps, dy, -51, 51, mat, up); p.mid = skin(few, dy, -51, 51, mat, up); p.mid.piece = p.piece; p.grain = X; side.append(p)
        side += [_part([[(e*51, vault(min(u, 32))-(.55 if u > 32 else 0), u), (e*51, vault(min(v, 32))-(.55 if v > 32 else 0), v), (e*51, vault(min(v, 32))-(.55 if v > 32 else 0)+.35, v), (e*51, vault(min(u, 32))-(.55 if u > 32 else 0)+.35, u)][::-e] for u, v in zip(steps, steps[1:])], "enamel#c8c4ba") for e in (-1, 1)]
        side += [box((102, .60, .14), (0, vault(32)-.45, 33.6), "enamel#c8c4ba", bevel=0), box((102, 1.15, .24), (0, vault(OPEN)+.52, OPEN), "enamel#c8c4ba", bevel=0)]+fine([gutter(-51, 51, vault(32)-.30, 33.75, "enamel#7d8386", .12)])
        # Purlins, every other one with a line of lamps under it.
        for i, u in enumerate((7.2, 11.8, 16.4, 21., 25.6, 30.)): side += [box((100, .34, .16), (0, vault(u)-.20, u), WOOD, bevel=0, grain=X)]+([box((99, .035, .10), (0, vault(u)-.40, u), "lamp", bevel=0)] if i % 2 == 0 else [])
        # The arches: of laminated timber, a hand's breadth deeper at the foot than at the crown.
        for k in range(9):
            x = max(-49.82, min(49.82, -50+12.5*k)); us = [0., 2.6]+[2.6+28.8*i/9 for i in range(1, 10)]
            def rib(us):
                f = []; low = lambda u: vault(u)-1.0-.35*(u/31.4)**2
                for u, v in zip(us, us[1:]):
                    a, b, c, d = (vault(u), u), (vault(v), v), (low(v), v), (low(u), u)
                    f += [[(x+.18, *a), (x+.18, *b), (x+.18, *c), (x+.18, *d)], [(x-.18, *d), (x-.18, *c), (x-.18, *b), (x-.18, *a)], [(x-.18, *d), (x+.18, *d), (x+.18, *c), (x-.18, *c)]]
                return _part(f, WOOD, Z, 40.)
            p = rib(us); p.mid = rib([0., 10., 20., 31.4]); p.mid.piece = p.piece; side.append(p)
        if s < 0: side = moved(side, turn=180)
        out += moved(side, 0, 0, MIDDLE)
    # The light along the ridge, open between its bars.
    out += [box((.09, .14, 2*OPEN), (-50+2.5*k, vault(OPEN)+1.02, MIDDLE), "enamel#c8c4ba", bevel=0) for k in range(41)]+[box((100, .10, .07), (0, vault(OPEN)+1.05, MIDDLE), "enamel#c8c4ba", bevel=0)]
    out += [fine(_part([[(-50, vault(OPEN)+1.12, MIDDLE+OPEN), (50, vault(OPEN)+1.12, MIDDLE+OPEN), (50, vault(OPEN)+1.12, MIDDLE-OPEN), (-50, vault(OPEN)+1.12, MIDDLE-OPEN)]], PANEL_))]
    # Cloth in plain colours, let down between the arches along the way through.
    for i, k in enumerate((0, 1, 2, 3, 4, 5, 6, 7)):
        for s in (-1, 1):
            x = -50+12.5*(k+.5); z = MIDDLE+s*5.6; y = vault(5.6)-1.0; tone = ("render#9c4a34", "render#2f4d68", "render#c2954a")[(i+(s > 0)) % 3]
            hang = lambda n: [[(x+.10*math.sin(j*2.3+i)*j/n, y-6.5*j/n, z+.75) for j in (m, m+1)][::-1]+[(x+.10*math.sin(j*2.3+i)*j/n, y-6.5*j/n, z-.75) for j in (m, m+1)] for m in range(n)]
            p = _part([f for q in hang(6) for f in (q, [(a+.012, b, c) for a, b, c in q[::-1]])], tone, Y, 60.); p.mid = _part([f for q in hang(1) for f in (q, [(a+.012, b, c) for a, b, c in q[::-1]])], tone, Y, 60.); p.mid.piece = p.piece
            out += [p, box((.07, .07, 1.7), (x, y+.02, z), "enamel#4b5257", bevel=0)]+fine([strut((x, y, z+e*.7), (x, vault(5.6)-.1, z+e*.7), .012, "enamel#4b5257", 4) for e in (-1, 1)])
    # Terrazzo, darker where the way runs through from door to door, with lines of brass let into it and three orbits in the middle.
    lay = lambda x0, x1, z0, z1, y, mat: _part([[(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)]], mat)
    out += [lay(-50, 50, MIDDLE-32, MIDDLE-4, -.028, "granite#c3a580"), lay(-50, 50, MIDDLE+4, MIDDLE+32, -.028, "granite#c3a580"), lay(-50, 50, MIDDLE-4, MIDDLE+4, -.028, "granite#b0926c")]
    out += fine([lay(-50, 50, MIDDLE+s*4-.03, MIDDLE+s*4+.03, -.022, BRASS) for s in (-1, 1)]+[lay(-50+12.5*k-.012, -50+12.5*k+.012, MIDDLE-31.4, MIDDLE+31.4, -.022, BRASS) for k in range(1, 8)])
    for r, a in ((1.1, 40), (2.1, 150), (3.4, 280)):
        ring_ = lambda r0, r1, n, y, mat: _part([[(q*math.sin(t), y, MIDDLE+q*math.cos(t)) for q, t in ((r1, math.tau*i/n), (r1, math.tau*(i+1)/n), (r0, math.tau*(i+1)/n), (r0, math.tau*i/n))] for i in range(n)], mat)
        out += fine([ring_(r-.02, r+.02, 40, -.021, BRASS)]+[p.move(r*math.sin(math.radians(a)), 0, r*math.cos(math.radians(a))) for p in [ring_(.001, .10+.04*r, 14, -.017, BRASS)]])
    out += fine([ring_(.001, .42, 24, -.017, "granite#d9a648")])
    # Where its power comes in, on the way between the halls.
    out = out+[box((2.4, 2.0, .5), (0, .9, -.30), "enamel#5f6b69", bevel=.02, segments=1)]+fine([box((.02, 1.8, .02), (0, .9, -.045), "enamel#2b2f33", bevel=0)]+[box((.8, .3, .02), (s*.6, 1.5, -.045), "enamel#49524f", bevel=0) for s in (-1, 1)]+[box((.03, .20, .04), (s*.08, .9, -.03), "steel#b9bfc2", bevel=0) for s in (-1, 1)])
    # All of it but the sheet and the gutters outside.
    return [p if p.mat in ("enamel#9da3a5", "enamel#7d8386") else indoors(p) for p in flat(out)]

# ---- the rocket that lies in it

def j2(level=0):
    """The engine of the upper stages, its mouth at 0, 3.4 m long and 2 m across."""
    out = bell(.18, 1.00, 1.75, "enamel#8a837b", "enamel#3a332d", 22, 8, 6, 3, chamber=False)+[turned([(.18, 1.75), (.30, 2.1), (.32, 2.5), (.10, 2.8)], "steel#9ba0a3", 16, 6), hoop(.62, .07, 1.02, "steel#b9bfc2", 18, 4)]
    return out+fine([cyl((.55, 1.7, 0), (.55, 2.6, 0), .19, "steel#9ba0a3", sides=12), cyl((-.55, 1.8, 0), (-.55, 2.5, 0), .16, "steel#aeb3b6", sides=12), pipe([(.55, 2.5, 0), (.4, 2.9, 0), (.0, 2.75, 0)], .07, "steel#b9bfc2", 6, .1), pipe([(.55, 1.75, 0), (.75, 1.4, .1), (.64, 1.05, .1)], .06, "steel#b9bfc2", 6, .1)])

def lying(which, extra, title, rows, at):
    """A stage on its side: made upright, laid down with its engines toward +z, and held on two saddles."""
    row = LYING[which]; r = row["hull"][0][1]; foot, top = row["hull"][0], row["hull"][-1]; axis = HALL["axis"]
    up = hull(row["hull"], 40, 16, ribs=80, deep=.07)+flat(extra())
    # The dome of the tank inside of its skirt, painted against corrosion.
    d = 2.6 if r > 4 else 1.6; up += [turned([(r-.03, top[2]), (r-.10, top[2]), (r-.10, top[2]-d)], "enamel#8b8f7a", 36, 12), turned([(r-.10, top[2]-d), (r*.86, top[2]-d*.55), (r*.62, top[2]-d*.24), (r*.32, top[2]-d*.07), (0, top[2]-.05)], "enamel#a4a78f", 36, 12, thin=[(r-.1, top[2]-d), (r*.6, top[2]-d*.24), (0, top[2]-.05)]), cyl((0, top[2]-.10, 0), (0, top[2]+.02, 0), .55, "steel#8f959a", sides=20)]
    out = moved([p.turn(-90, X) for p in up], 0, axis, 0); half = row["half"]; y = axis-math.sqrt(r*r-half*half)
    for z in row["held"]:
        out += [box((2*half, 1.9, 1.4), (0, -.05, -z), CONCRETE, bevel=.05, segments=1)]
        a = math.degrees(math.asin(half/(r+.12))); cup = _part([[((r+.10)*math.sin(t), axis-(r+.10)*math.cos(t), -z+w) for t, w in ((p, .32), (q, .32), (q, -.32), (p, -.32))][::-1] for p, q in [(math.radians(-a+2*a*i/8), math.radians(-a+2*a*(i+1)/8)) for i in range(8)]], "enamel#3c464d")
        web = lambda w, n: _part([[(half*(-1+2*i/n), .9, -z+w), (half*(-1+2*(i+1)/n), .9, -z+w), (half*(-1+2*(i+1)/n), axis-math.sqrt((r+.09)**2-(half*(-1+2*(i+1)/n))**2), -z+w), (half*(-1+2*i/n), axis-math.sqrt((r+.09)**2-(half*(-1+2*i/n))**2), -z+w)][::1 if w > 0 else -1] for i in range(n)], "enamel#3c464d")
        out += [cup, web(.22, 8), web(-.22, 8)]+[box((.08, y-.9, .60), (s*(half-.04), (y+.9)/2, -z), "enamel#3c464d", bevel=0) for s in (-1, 1)]+fine([box((.05, 1.1, .56), (x, 1.45, -z), "enamel#3c464d", bevel=0) for x in (-half*.5, 0, half*.5) if axis-r-.1 > 1.9]+[box((.05, .04, .50), (0, .93, -z), "enamel#3c464d", bevel=0)])
    return out+(moved(lectern(title, rows), *at) if title else [])

@prop
def stage_one():
    out = lying("one", lambda: saturn_first(0), "FIRST STAGE, S-IC", ["42 M LONG, 10 M ACROSS, 137 TONNES", "EMPTY AND 2 200 FULL OF KEROSENE AND", "OXYGEN. THESE FIVE ENGINES BURNT IT", "ALL IN LESS THAN THREE MINUTES, AND", "LIFTED THE ROCKET 67 KM. THEN IT FELL", "INTO THE SEA. YOU MAY WALK UNDER IT."], (-.98, 0, 2.02))
    # What keeps her off the two fins that come down to her height.
    for s in (-1, 1): out += low_rail([(s*5.5, -2.8), (s*6.7, -2.8), (s*6.7, -6.8), (s*5.5, -6.8)], GROUND, 1.0, every=2.)
    return indoors(out)

@prop
def stage_two():
    def extra():
        out = [turned([(4.9, 2.9), (0, 2.95)][::-1], "enamel#6b6f62", 36, 12)]+j2()
        for k in range(4): out += [p.move(2.65*math.sin(math.radians(45+90*k)), 0, 2.65*math.cos(math.radians(45+90*k))) for p in flat(j2())]
        return out+seams(5.03, [6.2, 18.6], PALE, 40, .06, .012)+country(20.4)+ducts(5.03, 5.0, 23.0, [31.6, 211.6], .40, .24)+[spindle(.38, 2.9, 5.0, 8.7).move(0, 0, 5.05).turn(45+90*k) for k in range(4)]
    return indoors(lying("two", extra, "", [], None))

@prop
def stage_three():
    def extra():
        out = [turned([(3.2, 2.7), (0, 2.75)][::-1], "enamel#6b6f62", 32, 10)]+j2()+seams(3.30, [2.72, 4.96], BLACK, 40, .09, .03)+seams(3.30, [12.86, 15.62], GREY, 40, .04, .02)+ducts(3.30, 5.2, 11.4, [48], .34, .22)
        return out+[box((.8, 1.9, .7), (0, 4.0, 3.5), "enamel#34373b", bevel=.04, segments=1).turn(b) for b in (0, 180)]+fine([box((.55, .5, .06), (0, 15.2, 3.31), "enamel#7d8386", bevel=.01, segments=1).turn(24*k) for k in range(15)])
    return indoors(lying("three", extra, "", [], None))

# ---- what stands on the other side

def stand(wide, deep, high=.3, z=-.8):
    """A low slab of terrazzo with a rail round it."""
    c = z-deep/2; return [box((wide, 1.+high, deep), (0, high/2-.5, c), "granite#8b8172", bevel=.02, segments=1), box((wide-.3, .012, deep-.3), (0, high+.002, c), "granite#b59c7a", bevel=0)]+moved(low_rail([(-wide/2+.08, deep/2-.08), (wide/2-.08, deep/2-.08), (wide/2-.08, -deep/2+.08), (-wide/2+.08, -deep/2+.08)], high, .50, every=1.8), z=c)

@prop
def engine():
    out = [p.move(0, 1.2, -3.6) for p in f1(2)]+stand(5.6, 5.6)
    out += [hoop(1.98, .07, 1.32, "enamel#3c464d", 32, 6).move(z=-3.6)]+[q for k in range(4) for q in moved([strut((1.98, 1.32, 0), (2.25, .3, 0), .07, "enamel#3c464d", 8), box((.4, .05, .4), (2.25, .33, 0), "enamel#3c464d", bevel=0)], z=0, turn=45+90*k) for q in [q.move(0, 0, -3.6)]]
    return out+lectern("THE F-1 ENGINE", ["UNITED STATES, 1959 TO 1973", "5.8 M HIGH, 3.7 M ACROSS, 8.4 TONNES", "THE MOST POWERFUL ENGINE OF ITS KIND.", "ITS PUMP ALONE, THE DRUM ON ITS SIDE,", "HAD THE POWER OF THIRTY LOCOMOTIVES", "AND FED IT 2.6 TONNES EVERY SECOND.", "FIVE OF THEM ARE ACROSS THE HALL."])

@prop
def capsules():
    out = stand(11., 4.6); a, b = (-2.6, 1.75, -3.1), (2.6, 1., -3.1)
    # The ball that a cosmonaut came home in: charred most where it fell first, with its round hatch off.
    for lo, hi, mat in ((0, 48, "enamel#211c19"), (48, 78, "enamel#3a2c22"), (78, 120, "enamel#5b4836"), (120, 180, "enamel#776450")): out.append(ball(1.15, mat, a, 36, max(2, (hi-lo)//10), 12, lo, hi))
    r = random.Random(4)
    streaks = []
    for i in range(34):
        t = r.uniform(0, 360); lo, hi = r.uniform(58, 80), r.uniform(95, 140); w = r.uniform(2, 6); q = lambda h, d: tuple(Vector(a)+1.157*Vector((math.sin(math.radians(h))*math.sin(math.radians(t+d)), -math.cos(math.radians(h)), math.sin(math.radians(h))*math.cos(math.radians(t+d)))))
        streaks.append(_part([[q(lo+(hi-lo)*j/4, -w*(1-j/4)), q(lo+(hi-lo)*j/4, w*(1-j/4)), q(lo+(hi-lo)*(j+1)/4, w*(1-(j+1)/4)), q(lo+(hi-lo)*(j+1)/4, -w*(1-(j+1)/4))] for j in range(4)], r.choice(["enamel#2f251e", "enamel#46372a", "enamel#8a7860"])))
    out += fine(streaks); up = Vector((.35, .45, .82)).normalized(); on = lambda p, far: p.turn(math.degrees(math.asin(-up.y)), X).turn(math.degrees(math.atan2(up.x, up.z))).move(*(Vector(a)+up*far))
    out += [on(cyl((0, 0, 0), (0, 0, .30), .56, "enamel#4b3d30", sides=28, bevel=.01), .90), on(cyl((0, 0, 0), (0, 0, .30), .47, "enamel#17181a", sides=28, bevel=0), .915)]+fine([on(cyl((.515*math.sin(math.tau*i/20), .515*math.cos(math.tau*i/20), 0), (.515*math.sin(math.tau*i/20), .515*math.cos(math.tau*i/20), .025), .022, "steel#a59b8c", sides=6, bevel=0), 1.20) for i in range(20)])
    out += [cyl((-4.05, .36, -2.1), (-3.95, .42, -2.12), .52, "enamel#5b4836", sides=28, bevel=.02).turn(-68, Z, (-4.05, .36, -2.1)).move(-.05, .46, -.2), hoop(.62, .05, .72, "enamel#3c464d", 24, 6).move(a[0], 0, a[2])]+[strut((a[0]+.62*math.sin(t), .72, a[2]+.62*math.cos(t)), (a[0]+.85*math.sin(t), .3, a[2]+.85*math.cos(t)), .035, "enamel#3c464d", 6) for t in (.5, 2.6, 4.7)]
    out += fine([on(cyl((0, 0, 0), (0, 0, .05), .15, "steel#8f8574", sides=16, bevel=.005), 1.14).turn(118, Y, a), on(cyl((0, 0, 0), (0, 0, .055), .10, "glass", sides=16, bevel=0), 1.14).turn(118, Y, a)])
    # Mercury's: shingles, a shield burnt to charcoal, its window and the hatch that blew.
    cone = [(.93, .10), (.945, .22), (.41, 1.50)]
    out += [p.move(*b) for p in [turned([(0, -.13), (.45, -.07), (.80, .04), (.945, .20)], "enamel#1f1b18", 32, 10), turned([(.945, .20), (.94, .26)], "enamel#57483b", 32, 10)]+ribbed(.935, .26, .43, 1.48, ["enamel#33363a"], 28, .018, light=10)+[turned([(.43, 1.48), (.41, 1.55), (.41, 2.12), (.36, 2.18), (.27, 2.72), (.25, 2.84), (0, 2.86)], "enamel#3b3f45", 24, 8)]+fine([band(.41, y, .03, "enamel#575c62", .012, 24) for y in (1.62, 1.84, 2.06)])]
    tilt = -math.degrees(math.atan2(.505, 1.22)); face = lambda p, y, turn=0.: p.turn(tilt, X).move(0, y, .935-(y-.26)*.414+.012).turn(turn).move(*b)
    out += fine([face(box((.26, .40, .02), (0, 0, 0), "enamel#1d1f22", bevel=.01, segments=1), 1.12), face(box((.20, .33, .024), (0, 0, 0), "glass", bevel=0), 1.12), face(box((.56, .56, .02), (0, 0, 0), "enamel#1a1c1f", bevel=.01, segments=1), .72, 52), face(letters("UNITED", .11, PALE, 0, .05, .006, True), .86, -48), face(letters("STATES", .11, PALE, 0, -.12, .006, True), .86, -48)])
    out += [hoop(.80, .045, .92, "enamel#3c464d", 28, 6).move(b[0], 0, b[2])]+[strut((b[0]+.80*math.sin(t), .92, b[2]+.80*math.cos(t)), (b[0]+1.0*math.sin(t), .3, b[2]+1.0*math.cos(t)), .035, "enamel#3c464d", 6) for t in (.5, 2.6, 4.7)]
    out += moved(lectern("VOSTOK'S BALL", ["SOVIET UNION, 1961", "2.3 M ACROSS, 2.4 TONNES", "IT CAME DOWN AS IT PLEASED, HEAVY SIDE", "FIRST, AND THE AIR BURNT IT BLACK. AT", "7 KM THE HATCH FLEW OFF AND THE PILOT", "FOLLOWED IN AN EJECTION SEAT, TO LAND", "UNDER A PARACHUTE OF THEIR OWN."]), -2.6)
    return out+moved(lectern("A MERCURY CAPSULE", ["UNITED STATES, 1961 TO 1963", "1.9 M ACROSS, 1.4 TONNES", "PEOPLE SAID YOU DID NOT GET INTO IT,", "YOU PUT IT ON. THE BLUNT END MET THE", "AIR FIRST, AND ITS SHIELD CHARRED AWAY", "SO THAT WHOEVER SAT BEHIND IT STAYED", "COOL ENOUGH TO LIVE."]), 2.6)

# The Moon's dark plains, and the bright and the deep rings: [latitude, east longitude, radius in degrees].
SEAS = [(33, -16, 18), (28, 18, 11), (8, 31, 13), (17, 59, 7), (-8, 51, 11), (-15, 35, 6), (-21, -17, 11), (-24, -39, 7), (12, -46, 15), (28, -52, 13), (-5, -46, 11), (5, -22, 9), (13, 3, 5), (57, -8, 6), (57, 12, 6), (57, -28, 6), (56, 30, 5), (-10, -23, 7), (27, 147, 5), (-20, -93, 5), (-34, 163, 4), (13, 87, 5), (-2, 86, 5)]
RAYS = [(-43, -11, 5), (10, -20, 3.4), (8, -38, 2.6), (24, -47, 2), (-9, 61, 3), (16, 47, 1.6), (62, 98, 4), (-21, -110, 3)]
@prop
def globe():
    R = 2.6; at = lambda lat, lon: Vector((math.cos(math.radians(lat))*math.sin(math.radians(lon)), math.sin(math.radians(lat)), math.cos(math.radians(lat))*math.cos(math.radians(lon))))
    def ground(detail):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.); r = random.Random(3); pits = [(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized(), r.uniform(.05, .15)) for _ in range(70 if detail > 3 else 0)]
        for v in bm.verts:
            n = v.co.normalized(); h = 0.
            for p, w in pits:
                a = n.angle(p)/w
                if a < 1.4: h += w*((1.4-a)*.22 if a > .8 else a*.38-.17)
            v.co = n*R*(1+h*.10)
        return Part(bm, "concrete#b4b1a9", None, 70.)
    def patch(c, wide, seed, n, rings, out_, mat, ragged=.16, star=0):
        """A plain with an uneven shore, or with `star` a crater and its rays."""
        r = random.Random(seed); u = c.cross(Y if abs(c.y) < .9 else X).normalized(); w = c.cross(u); wave = [(r.uniform(0, 6.3), r.randint(2, 7), r.uniform(.3, 1.)) for _ in range(5)]
        edge = [math.radians(wide)*(1+ragged*sum(k*math.sin(m*math.tau*i/n+p) for p, m, k in wave)/2)*(r.uniform(1.6, 5.) if star and i % 2 == 0 else .55 if star else 1.) for i in range(n)]
        p = lambda i, t: tuple((c*math.cos(edge[i % n]*t)+(u*math.cos(math.tau*i/n)+w*math.sin(math.tau*i/n))*math.sin(edge[i % n]*t))*(R+out_)); f = [[p(i, j/rings), p(i, (j+1)/rings), p(i+1, (j+1)/rings), p(i+1, j/rings)] for i in range(n) for j in range(rings)]
        q = _part(f, mat, None, 70.); return q if _normal_of(q).dot(c) > 0 else (bmesh.ops.reverse_faces(q.bm, faces=q.bm.faces), q)[1]
    p = ground(5); p.mid = ground(3); p.mid.piece = p.piece; out = [p]
    for i, (lat, lon, wide) in enumerate(SEAS): c = at(lat, lon); p = patch(c, wide, i, 30, max(1, round(wide/5)), .020, "concrete#7f7e79" if i % 3 else "concrete#74736f"); p.mid = patch(c, wide, i, 12, max(1, round(wide/8)), .045, p.mat); p.mid.piece = p.piece; out.append(p)
    for i, (lat, lon, wide) in enumerate(RAYS): c = at(lat, lon); p = patch(c, wide, 50+i, 26, 3, .034, "concrete#cfccc3", .1, 1); p.mid = patch(c, wide, 50+i, 10, 1, .055, p.mat, .1, 1); p.mid.piece = p.piece; out += [p]+fine(patch(c, wide*.34, 90+i, 14, 1, .042, "concrete#8d8b85", .05))
    # It leans as far as the real one's does toward its road, and rests in a ring.
    out = [p.turn(-1.5, Z).turn(18).move(0, 3.5, -4.3) for p in out]+[hoop(1.62, .07, 1.44, "enamel#3c464d", 36, 6).move(z=-4.3)]+[strut((1.62*math.sin(t), 1.44, -4.3+1.62*math.cos(t)), (2.2*math.sin(t), .3, -4.3+2.2*math.cos(t)), .06, "enamel#3c464d", 8) for t in (.4, 1.45, 2.5, 3.54, 4.6, 5.64)]
    return out+stand(7., 7.)+lectern("THE MOON", ["3 475 KM ACROSS, HERE 5.2 M", "TWELVE PEOPLE HAVE WALKED ON IT. AT", "THIS SIZE THE EARTH WOULD BE A BALL", "19 M HIGH, 575 M FROM HERE, AND THE", "SPACE STATION WOULD FLY 60 CM ABOVE", "ITS GROUND. THE DARK PLAINS ARE LAVA", "THAT SET THREE BILLION YEARS AGO."])

GOLD, AMBER, SILVER, SKIN_, NIGHT = "steel#c9a45c", "steel#a87438", "steel#b9bcc0", "enamel#9da09e", "enamel#2b2d30"

def module(seed=1):
    """A lunar module on its four legs, 7 m high and 9.4 m across its pads: its porch and ladder toward +z, the ground at 0."""
    eight = lambda a, c: [(a, c), (c, a), (-c, a), (-a, c), (-a, -c), (-c, -a), (c, -a), (a, -c)]   # anticlockwise seen from below
    def deck(y0, y1, a, c, mat):
        p = eight(a, c); return _part([[(x, y1, z) for x, z in p][::-1], [(x, y0, z) for x, z in p]]+[[(p[i][0], y0, p[i][1]), (p[i][0], y1, p[i][1]), (p[(i+1) % 8][0], y1, p[(i+1) % 8][1]), (p[(i+1) % 8][0], y0, p[(i+1) % 8][1])] for i in range(8)], mat, None, 20.)
    out = [foil(_faced(deck(1.52, 3.12, 2.08, .92, GOLD)), seed, .022, .42), _faced(deck(3.12, 3.20, 2.12, .95, SILVER)), _faced(deck(1.44, 1.52, 2.06, .90, NIGHT))]
    # The black blankets on its slanting sides, the seams of each bay, and the box of tools that swung down beside the ladder.
    for k in range(4): out += moved([foil(box((1.45, 1.30, .05), (0, 2.34, 2.13), NIGHT if k % 2 else AMBER, bevel=0), seed+k+2, .012, .34)]+fine([box((1.62, .05, .03), (0, y, 2.145), SILVER, bevel=0) for y in (1.62, 3.05)]), turn=45+90*k)
    for k in range(4): out += moved([foil(box((1.55, 1.05, .05), (0, 2.28, 2.11), (AMBER, SILVER, GOLD, SILVER)[k], bevel=0), seed+k+9, .012, .34)], turn=90*k)
    out += moved([foil(box((.95, .9, .38), (0, 2.1, 2.26), GOLD, bevel=0), seed+20, .015, .3), box((.7, .5, .06), (0, 1.75, 2.62), SILVER, bevel=.01, segments=1).turn(20, X, (0, 1.6, 2.4))], turn=45)
    for k in range(4):
        # A leg: the strut that crushes as it lands, its braces, and the dish it stands on.
        hip, knee, pad = (0, 3.02, 2.18), (0, 1.35, 3.40), (0, .24, 4.22)
        leg = [pipe([hip, knee], .085, GOLD, 10, light=5), pipe([knee, pad], .115, AMBER, 10, light=5), turned([(0, 0), (.36, 0), (.46, .10), (.44, .13), (.18, .16), (.10, .26), (0, .28)], GOLD, 24, 9).move(0, 0, 4.25)]+[pipe([(s*.88, 1.62, 1.95), (s*.05, 1.38, 3.36)], .045, GOLD, 8, light=4) for s in (-1, 1)]+[pipe([(s*.62, 3.05, 2.0), (s*.04, 2.35, 2.64)], .04, SILVER, 6, light=3) for s in (-1, 1)]+fine([hoop(.13, .02, 0, SILVER, 12, 4).turn(36, X).move(0, 1.35, 3.40), strut((-.44, 2.35, 2.35), (.44, 2.35, 2.35), .03, SILVER)])
        if k == 0:
            # The ladder, whose last rung is a long step over the ground.
            a, b = Vector((0, 3.0, 2.42)), Vector((0, .92, 3.92)); d = b-a; leg += [strut(tuple(a+X*s*.24), tuple(b+X*s*.24), .022, SILVER, 6) for s in (-1, 1)]+[box((.48, .03, .05), tuple(a+d*(i+.3)/9.3), SILVER, bevel=0) for i in range(9)]+fine([strut(tuple(a+d*t+X*s*.24), tuple(a+d*t+Vector((s*.08, -.16, -.10))), .014, SILVER, 4) for s in (-1, 1) for t in (.05, .5, .95)])
        out += moved(leg, turn=90*k)
    # The engine that let it down, and the porch.
    out += [p.move(0, .62, 0) for p in bell(.2, .76, .9, "enamel#4d4740", SOOT, 24, 9, 5, 2, chamber=False)]+[box((1.02, .05, .82), (0, 3.22, 2.0), SILVER, bevel=.008, segments=1)]+[pipe([(s*.50, 3.24, 1.62), (s*.50, 3.62, 1.72), (s*.50, 3.62, 2.34), (s*.50, 3.24, 2.40)], .018, SILVER, 6, .06) for s in (-1, 1)]
    out += fine([box((.98, .012, .02), (0, 3.252, 1.66+.11*i), "enamel#6d7173", bevel=0) for i in range(7)])
    # The ship that went up again: a drum of a cabin, a face of flat plates, and tanks out to either side, one further than the other.
    out += [cyl((0, 4.62, -.35), (0, 4.62, 1.30), 1.17, SKIN_, sides=28, bevel=.03)]
    front = [[(-.92, 5.62, 1.12), (-1.18, 4.9, 1.28), (-.50, 4.55, 1.72), (-.36, 5.45, 1.42)], [(.36, 5.45, 1.42), (.50, 4.55, 1.72), (1.18, 4.9, 1.28), (.92, 5.62, 1.12)], [(-.36, 5.45, 1.42), (-.50, 4.55, 1.72), (.50, 4.55, 1.72), (.36, 5.45, 1.42)], [(-.50, 4.55, 1.72), (-.50, 3.42, 1.58), (.50, 3.42, 1.58), (.50, 4.55, 1.72)], [(-1.18, 4.9, 1.28), (-1.12, 3.75, 1.22), (-.50, 3.42, 1.58), (-.50, 4.55, 1.72)], [(.50, 4.55, 1.72), (.50, 3.42, 1.58), (1.12, 3.75, 1.22), (1.18, 4.9, 1.28)], [(-.92, 5.62, 1.12), (-.36, 5.45, 1.42), (.36, 5.45, 1.42), (.92, 5.62, 1.12)], [(-.50, 3.42, 1.58), (-1.12, 3.75, 1.22), (1.12, 3.75, 1.22), (.50, 3.42, 1.58)]]
    for i, f in enumerate(front): out.append(_facing(f, Z, SKIN_ if i in (0, 1, 2, 6) else "enamel#7f8382" if i in (4, 5) else NIGHT))
    # Its two windows, each a triangle that looks down, and the square hatch between the pilots' knees.
    for s in (-1, 1):
        tri = lambda k, d: [tuple(Vector((s*.80, 5.02, 1.525))+Vector(q)*k+Vector((s*.35, .15, .9)).normalized()*d) for q in ((-s*.27, .24, -.02), (s*.24, .20, -.27), (-s*.20, -.32, .13))]
        out += [_facing(tri(1.25, .012), Z, NIGHT), _facing(tri(1., .022), Z, "glass")]
    out += [_facing([(-.41, 3.55, 1.605), (.41, 3.55, 1.605), (.41, 4.36, 1.705), (-.41, 4.36, 1.705)], Z, SILVER)]+fine([_facing([(-.36, 3.60, 1.618), (.36, 3.60, 1.618), (.36, 4.31, 1.712), (-.36, 4.31, 1.712)], Z, "enamel#5b5f60"), box((.16, .04, .04), (.22, 3.95, 1.69), SILVER, bevel=0), strut((-.30, 3.7, 1.66), (-.30, 4.2, 1.72), .02, SILVER)])
    out += [box((2.32, 1.75, 1.9), (0, 4.35, -.65), "enamel#8d918f", bevel=.05, segments=1), foil(box((1.85, 1.35, .85), (0, 4.5, -1.95), NIGHT, bevel=0), seed+30, .014, .34), box((1.5, .9, .05), (0, 4.55, -2.42), SILVER, bevel=.01, segments=1)]+fine([box((1.4, .02, .05), (0, 4.2+.1*i, -2.46), "enamel#6d7173", bevel=0) for i in range(8)])
    for s, r, x in ((-1, .74, 1.42), (1, .70, 1.62)): out += [ball(r, SKIN_ if s < 0 else "enamel#8d918f", (s*x, 4.2, -.25), 20, 10, 8), cyl((s*.9, 4.2, -.25), (s*x, 4.2, -.25), r*.98, SKIN_ if s < 0 else "enamel#8d918f", sides=20, bevel=0)]+fine([hoop(r+.01, .022, 0, NIGHT, 24, 4).turn(90, Z).move(s*x*.92, 4.2, -.25)])
    out += [foil(box((2.1, .22, 2.1), (0, 3.36, -.1), GOLD, bevel=0), seed+31, .018, .3)]
    # Four clusters of small thrusters on arms, the tunnel to the other ship, the dishes.
    for k in range(4):
        q = [box((.34, .34, .34), (0, 5.0, 2.02), SKIN_, bevel=.02, segments=1), strut((-.12, 4.95, 1.2), (0, 5.0, 1.9), .035, SILVER), strut((.12, 4.6, 1.2), (0, 4.95, 1.9), .035, SILVER)]
        q += fine([turned([(.072, 0), (.028, .16)], SOOT, 10, 5).turn(a, ax).move(*p) for a, ax, p in ((0, X, (0, 4.70, 2.02)), (180, X, (0, 5.30, 2.02)), (90, Z, (.30, 5.0, 2.02)), (-90, X, (0, 5.0, 2.32)))]+[_part([[(-.2, 4.42, 1.75), (-.2, 4.50, 2.3), (.2, 4.50, 2.3), (.2, 4.42, 1.75)], [(.2, 4.412, 1.75), (.2, 4.492, 2.3), (-.2, 4.492, 2.3), (-.2, 4.412, 1.75)]], NIGHT)])
        out += moved(q, turn=45+90*k)
    out += [turned([(.46, 5.6), (.46, 6.18), (.56, 6.45), (.56, 6.62), (.46, 6.62), (.40, 6.3), (0, 6.28)], SKIN_, 24, 9), box((1.7, .10, 1.7), (0, 5.68, -.3), SKIN_, bevel=.03, segments=1)]
    dish = lambda r, d: [turned([(0, 0), (r*.5, d*.25), (r, d)], "enamel#d8d5cf", 20, 9), turned([(r, d+.012), (r*.5, d*.25+.012), (0, .012)], "enamel#d8d5cf", 20, 9), strut((0, 0, 0), (0, d*2.2, 0), .014, SILVER, 4)]
    out += [p.turn(62, X).turn(35).move(1.35, 6.05, -.55) for p in dish(.33, .12)]+[strut((1.0, 5.5, -.7), (1.33, 6.03, -.57), .035, SILVER)]+[p.turn(70, X).move(0, 6.0, 1.05) for p in dish(.31, .12)]+[strut((0, 5.55, .85), (0, 5.98, 1.02), .035, SILVER)]
    out += fine([strut((s*.75, 5.6, -.6), (s*1.25, 6.7, -.9), .012, SILVER, 4) for s in (-1, 1)]+flag_flat(-.0, 2.74, 2.165, .62, .36))
    return out

def _faced(p): return p if sum(f.normal.dot(f.calc_center_median()-Vector((0, 2.4, 0))) for f in _known(p).faces) > 0 else (bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces), p)[1]
def _known(p): p.bm.normal_update(); return p.bm
def _facing(points, way, mat):
    """A flat plate that looks more along `way` than against it."""
    p = _part([points], mat, None, 5.); return p if _normal_of(p).dot(way) > 0 else _part([points[::-1]], mat, None, 5.)
def flag_flat(x, y, z, w, h, fields=None): return [_part([[(x+w*(a-.5), y+h*(c-.5), z+.005*n), (x+w*(b-.5), y+h*(c-.5), z+.005*n), (x+w*(b-.5), y+h*(d-.5), z+.005*n), (x+w*(a-.5), y+h*(d-.5), z+.005*n)]], m) for n, (a, b, c, d, m) in enumerate(fields or STRIPES)]

def regolith(r, seed=2, h=.10, mat="render#b9b4aa"):
    """A bed of grey dust, trodden and uneven, with a low rim."""
    w = random.Random(seed); f = []; n, m = 28, 6; hs = {(i, j): (0 if j == m else h*w.uniform(.55, 1.)) for i in range(n) for j in range(m+1)}; p = lambda i, j: (r*(j/m)*math.sin(math.tau*i/n), GROUND+(h*.7 if j == 0 else hs[i % n, j]), r*(j/m)*math.cos(math.tau*i/n))
    q = _part([[p(i, j), p(i, j+1), p(i+1, j+1), p(i+1, j)] for i in range(n) for j in range(m)], mat, None, 70.); q.mid = turned([(r, GROUND), (r*.96, GROUND+h*.8), (0, GROUND+h*.8)], mat, 12, 12); q.mid.piece = q.piece; return q

@prop
def lander():
    c = (0, .06, -6.); out = moved(module()+[], 0, c[1], c[2])+[regolith(5.35).move(0, 0, c[2]), turned([(5.55, GROUND), (5.55, .10), (5.35, .10), (5.35, GROUND)], KERB, 44, 20).move(0, 0, c[2])]
    # Tracks that end at the foot of the ladder.
    out += fine([box((.12, .012, .30), (.35+.16*(i % 2)+.12*i, .068, c[2]+5.0-.10*i), "render#6f6c66", bevel=0).turn(20, Y, (0, 0, c[2]+4.6)) for i in range(5)])
    return out+moved(lectern("THE LUNAR MODULE", ["UNITED STATES, 1969 TO 1972", "7.0 M HIGH, 15 TONNES", "THE FIRST SHIP BUILT ONLY FOR SPACE:", "IT NEEDED NO SHAPE BECAUSE IT NEVER", "MET THE AIR, AND SOME OF ITS WALLS", "WERE A THIRD OF A MILLIMETRE THICK.", "SIX LANDED. THEIR LEGS ARE STILL THERE."]), -2.78)

def lrv():
    """The car of the last three landings, its front toward +z, its ground at 0."""
    y = .45; out = [box((1.14, .055, .98), (0, y, z), "enamel#8f9294", bevel=.01, segments=1) for z in (-1.02, 0, 1.02)]+[strut((s*.60, y, -1.55), (s*.60, y, 1.55), .03, SILVER) for s in (-1, 1)]+fine([strut((-.6, y, z), (.6, y, z), .024, SILVER) for z in (-1.55, -.52, .52, 1.55)]+[box((1.06, .012, .03), (0, y+.034, -.35+.19*k), SILVER, bevel=0) for k in range(5)])
    for s in (-1, 1):
        out += [box((.46, .24, .52), (s*.27, y+.15, 1.18), GOLD, bevel=.015, segments=1), box((.42, .03, .46), (s*.27, y+.285, 1.18), WHITE, bevel=.006, segments=1)]
        # A seat of webbing on a frame of tubes, with its arm rest and foot rest.
        out += [box((.46, .04, .44), (s*.34, y+.30, -.06), "render#d5d0c2", bevel=.012, segments=1), box((.46, .52, .04), (s*.34, y+.56, -.31), "render#d5d0c2", bevel=.012, segments=1).turn(-13, X, (0, y+.3, -.31))]+[strut((s*.34+e*.22, y+.02, -.26), (s*.34+e*.22, y+.82, -.37), .017, SILVER) for e in (-1, 1)]+fine([strut((s*.34+e*.22, y+.02, .15), (s*.34+e*.22, y+.30, .15), .016, SILVER) for e in (-1, 1)]+[pipe([(s*.57, y+.30, .12), (s*.57, y+.46, .12), (s*.57, y+.46, -.28)], .016, SILVER, 6, .05), box((.4, .03, .18), (s*.34, y+.06, .55), SILVER, bevel=0)])
        for z in (-1.15, 1.15):
            # Wheels of woven wire with treads of titanium, under curved fenders.
            c = (s*.915, .409, z); tyre = turned([(.27, -.115), (.38, -.115), (.409, -.05), (.409, .05), (.38, .115), (.27, .115)], "steel#8e9296", 28, 10); hub = turned([(0, -.09), (.26, -.10), (.27, -.115)], "enamel#a4a8aa", 20, 8)
            wheel = [tyre.turn(-90*s, Z), hub.turn(-90*s, Z), turned([(.27, .115), (.26, .09), (.10, .075), (.09, .13), (0, .13)], "enamel#c5c8ca", 20, 8).turn(-90*s, Z)]+fine([box((.20, .014, .045), (0, .409, 0), "enamel#6e6a62", bevel=0).turn(15*k, X) for k in range(24)])
            out += [p.move(*c) for p in wheel]
            arc = lambda n: _part([g for i in range(n) for g in (lambda a, b: [[(x0*s, .47*math.cos(a), .47*math.sin(a)) for x0, a in ((-.16, a), (.16, a), (.16, b), (-.16, b))][::s], [(x0*s, .462*math.cos(a), .462*math.sin(a)) for x0, a in ((-.16, b), (.16, b), (.16, a), (-.16, a))][::s]])(math.radians(-62+124*i/n), math.radians(-62+124*(i+1)/n))], "enamel#c9b48c", X, 60.)
            p = arc(8); p.mid = arc(3); p.mid.piece = p.piece; out.append(p.move(*c)); out += fine([strut((s*.60, y, z+e*.18), (s*.80, .40, z), .02, SILVER) for e in (-1, 1)]+[cyl((s*.70, .409, z), (s*.80, .409, z), .09, GOLD, sides=12, bevel=0)])
    out += [box((.42, .30, .11), (0, y+.64, .62), NIGHT, bevel=.012, segments=1).turn(30, X, (0, y+.64, .62)), strut((0, y+.04, .58), (0, y+.55, .62), .022, SILVER), box((.56, .18, .28), (0, y+.12, .78), GOLD, bevel=.012, segments=1), box((.14, .30, .34), (0, y+.18, .10), "enamel#8f9294", bevel=.012, segments=1)]+fine([strut((0, y+.33, .18), (0, y+.46, .22), .014, SILVER), box((.14, .035, .04), (0, y+.47, .22), NIGHT, bevel=0)])
    # The umbrella that talked to the Earth, the camera that was steered from there, and the tools at the back.
    out += [strut((-.44, y+.26, 1.06), (-.44, y+1.10, 1.06), .02, SILVER)]+[p.turn(28, X).move(-.44, y+1.12, 1.08) for p in (turned([(.02, 0), (.26, .045), (.48, .17)], "steel#c8a868", 20, 9), turned([(.48, .175), (.26, .05), (.02, .005)], "steel#c8a868", 20, 9), strut((0, 0, 0), (0, .36, 0), .012, SILVER, 4))]
    out += [strut((.45, y+.26, 1.34), (.45, y+.66, 1.34), .018, SILVER), box((.15, .13, .25), (.45, y+.73, 1.37), GOLD, bevel=.01, segments=1), box((.84, .46, .36), (0, y+.26, -1.28), "enamel#a4a7a6", bevel=.015, segments=1), box((.42, .36, .14), (-.20, y+.30, -1.50), WHITE, bevel=.012, segments=1)]+fine([cyl((.45, y+.73, 1.48), (.45, y+.73, 1.55), .04, NIGHT, sides=12, bevel=0), box((.32, .32, .14), (.24, y+.28, -1.50), GOLD, bevel=.012, segments=1)]+[strut((-.36+.12*k, y+.10, -1.42), (-.36+.12*k, y+.78, -1.55), .014, SILVER, 5) for k in range(3)])
    return out

@prop
def moon_car():
    out = moved(lrv(), 0, .06, -1.9); bed = regolith(1., 5, .08); bmesh.ops.scale(bed.bm, verts=bed.bm.verts, vec=(1.38, 1, 2.0)); bmesh.ops.scale(bed.mid.bm, verts=bed.mid.bm.verts, vec=(1.38, 1, 2.0))
    return out+[bed.move(0, .02, -1.95)]

def suit(kind):
    """A suit on its stand, 1.86 m tall to the top of its helmet, its face toward +z."""
    white, orange = "render#dedbd1", "render#b8562a"; cloth = orange if kind == 0 else white; grey = "enamel#7d8285"; accent = ("enamel#2f4d78", "enamel#a63a2e", "enamel#2f4d78")[kind]; out = []; k = .92 if kind == 0 else 1.
    limb = lambda a, b, r0, r1, mat=cloth, n=12, rings=1: _limb(a, b, r0*k, r1*k, mat, n, rings)
    for s in (-1, 1):
        out += [limb((s*.115, .98, 0), (s*.125, .54, .015), .115, .092, rings=5), limb((s*.125, .56, .015), (s*.13, .16, -.01), .094, .080, rings=5), box((.125, .15, .31), (s*.13, .085, .04), NIGHT if kind == 0 else "render#c9c6bb", bevel=.035), box((.13, .035, .32), (s*.13, .018, .04), "enamel#4a4f53", bevel=.008, segments=1)]
        out += [limb((s*.20, 1.42, 0), (s*.30, 1.13, .03), .083, .070, rings=4), limb((s*.30, 1.14, .03), (s*.30, .88, .13), .070, .056, rings=4), ball(.055, "enamel#4a4f53" if kind else white, (s*.30, .82, .16), 10, 5, 6), limb((s*.30, .895, .125), (s*.30, .87, .137), .062, .062, accent, 14)]
        out += fine([limb((s*.125, .60, .015), (s*.125, .585, .015), .100, .100, grey, 14), limb((s*.27, 1.20, .02), (s*.265, 1.215, .018), .078, .078, grey, 14)])
    trunk = [(.150, .94), (.178, 1.02), (.172, 1.14), (.198, 1.30), (.205, 1.40), (.165, 1.49), (.125, 1.53)]; t = turned([(r*k, y) for r, y in trunk], cloth, 20, 8)
    for q in (t, t.mid): bmesh.ops.scale(q.bm, verts=q.bm.verts, vec=(1.12, 1, .82))
    out += [t, turned([(.135, 1.52), (.145, 1.535), (.145, 1.57), (.12, 1.58)], grey, 20, 8)]
    # The bubble with its gilt visor, or the soft hood with a window in it.
    head = [(.115, 1.57), (.150, 1.64), (.158, 1.73), (.135, 1.82), (.08, 1.868), (0, 1.88)]
    out += [turned(head, white, 22, 8), turned([(r+.008, y) for r, y in head[1:4]], "steel#d0a24a" if kind else "glass", 22, 8, -62, 62)]+fine([turned([(r+.010, y) for r, y in ((.150, 1.63), (.150, 1.65))], grey, 22, 8, -66, 66), turned([(.150, 1.80), (.140, 1.825)], grey, 22, 8, -66, 66)])
    if kind:
        # The pack with an hour's air, water and wireless, the box on the chest, the hoses.
        out += [box((.46, .66, .20), (0, 1.27, -.27), "render#d2cfc4", bevel=.03), box((.40, .16, .16), (0, 1.69, -.24), "render#d2cfc4", bevel=.03), box((.27, .18, .09), (0, 1.27, .20), "enamel#c5c8ca", bevel=.012)]+fine([pipe([(s*.10, 1.22, .19), (s*.19, 1.10, .22), (s*.23, 1.14, .02), (s*.20, 1.16, -.18)], .016, "enamel#5d6266", 6, .05) for s in (-1, 1)]+[cyl((x, 1.20, .17), (x, 1.20, .195), .022, c, sides=12, bevel=.004) for x, c in ((-.13, "enamel#a63a2e"), (.13, "enamel#2f4d78"), (-.13, "enamel#2f4d78"))]+[box((.05, .02, .03), (-.08+.05*i, 1.33, .25), "enamel#4a4f53", bevel=0) for i in range(4)])
        if kind == 1: out += fine([limb((s*.127, .50, .012), (s*.127, .47, .010), .097, .097, accent, 14) for s in (-1, 1)]+[limb((s*.293, 1.02, .06), (s*.297, .99, .075), .070, .070, accent, 14) for s in (-1, 1)])
    else: out += [box((.09, .55, .02), (s*.07, 1.22, .165), "enamel#8c939a", bevel=.005, segments=1).turn(s*8, Z, (s*.07, 1.0, 0)) for s in (-1, 1)]+fine([box((.18, .09, .015), (0, 1.30, .182), "enamel#dedad0", bevel=.004, segments=1), cyl((.10, 1.12, .15), (.10, 1.12, .185), .03, grey, sides=12, bevel=.004)])
    return out+fine(flag_flat(-.115, 1.40, .175, .075, .048, STRIPES if kind else thirds(RED, "enamel#c8a13c", RED, upright=False)[:1]))

def _limb(a, b, r0, r1, mat, n=12, rings=1):
    """A sleeve or a leg with folds in it."""
    a, b = Vector(a), Vector(b); long = (b-a).length; prof = []
    for i in range(rings*2+1): t = i/(rings*2); r = r0+(r1-r0)*t; prof.append((r*(1.0 if i % 2 == 0 else .93) if rings > 1 else r, long*t))
    p = turned(prof, mat, n, 6, thin=[prof[0], prof[-1]]); q = Vector((0, 1, 0)).rotation_difference((b-a).normalized()).to_matrix()
    for g in (p, p.mid): bmesh.ops.rotate(g.bm, verts=g.bm.verts, cent=(0, 0, 0), matrix=q); bmesh.ops.translate(g.bm, verts=g.bm.verts, vec=a)
    return p

@prop
def suits():
    out = []
    for i, (x, title, rows) in enumerate(((-2.6, "SK-1", ["VOSTOK, 1961"]), (0, "A7L", ["ON THE MOON, 1969"]), (2.6, "EMU", ["SHUTTLE AND STATION, 1981"]))):
        c = [box((1.2, 1.40, 1.2), (0, -.25, -.7), "enamel#2f3840", bevel=.015, segments=1), box((1.06, .02, 1.06), (0, .457, -.7), "render#c8c2b4", bevel=0), box((1.2, .12, 1.2), (0, 2.56, -.7), "enamel#2f3840", bevel=.015, segments=1), box((.9, .012, .9), (0, 2.494, -.7), "lamp", bevel=0)]
        # The panes are so clean that only their posts and their edges show.
        c += [box((.022, 2.05, .022), (sx*.585, 1.475, -.7+sz*.585), "steel#b9bfc2", bevel=0) for sx in (-1, 1) for sz in (-1, 1)]+[q.move(0, .475, -.72) for q in suit(i)]
        c += fine([letters(title, .085, "enamel#e2b46a", 0, .27, -.094, True), letters(rows[0], .040, "enamel#e4e0d4", 0, .16, -.094, True)])
        out += moved(c, x)
    return out

STORIES = [("SPUTNIK 1", "4 OCTOBER 1957", ["THE FIRST MOON THAT", "PEOPLE MADE. ANYONE", "WITH A RADIO COULD", "HEAR IT GO OVER."]), ("VOSTOK 1", "12 APRIL 1961", ["ONCE ROUND THE EARTH", "IN 108 MINUTES: THE", "FIRST HUMAN BEING", "TO SEE IT WHOLE."]), ("VOSTOK 6", "16 JUNE 1963", ["THE FIRST WOMAN IN", "SPACE, ALONE FOR", "THREE DAYS AND 48", "TIMES ROUND."]), ("VOSKHOD 2", "18 MARCH 1965", ["TWELVE MINUTES", "OUTSIDE ON A LINE.", "THE SUIT SWELLED AND", "ALMOST STUCK FAST."]),
           ("APOLLO 11", "20 JULY 1969", ["TWO WALKED ON THE", "MOON, ONE FLEW ROUND", "IT, AND SIX HUNDRED", "MILLION WATCHED."]), ("APOLLO-SOYUZ", "17 JULY 1975", ["TWO CREWS WHO HAD", "BEEN RIVALS SHOOK", "HANDS 220 KM ABOVE", "THE EARTH."]), ("VOYAGER 1", "25 AUGUST 2012", ["THE FIRST THING OF", "OURS TO LEAVE THE", "SUN'S BREATH BEHIND.", "IT STILL CALLS HOME."]), ("SPACE STATION", "SINCE 2 NOVEMBER 2000", ["THERE HAS NOT BEEN A", "DAY SINCE WHEN ALL", "OF US WERE ON THE", "EARTH AT ONCE."])]
@prop
def missions():
    out = [box((14., 4.35, .36), (0, 1.22, -.28), "enamel#24323c", bevel=.03, segments=1), box((14.1, .14, .46), (0, .03, -.28), "enamel#1f2224", bevel=0)]+fine([box((13.6, .03, .05), (0, 3.36, -.07), "lamp", bevel=0)])
    for i, (name, day, rows) in enumerate(STORIES):
        x = -6.02+1.72*i; tone = ("enamel#9c4a30", "enamel#2f5674", "enamel#a98336", "enamel#3a6a58")[i % 4]; pale = "enamel#e4e0d4"
        out += [box((1.46, 1.9, .03), (x, 1.95, -.085), tone, bevel=.006, segments=1)]+fine([letters(name, min(.115, 1.26/(len(name)*.86)), pale, x-.64, 1.62, -.066), letters(day, .052, "enamel#e8c98c", x-.64, 1.50, -.066)]+lines(rows, x-.64, 1.42, .049, pale, 1.62, -.066)+_emblem(i, x, 2.38, pale, tone))
    return out

def _emblem(i, x, y, ink, ground):
    """A round badge to each story, of plain shapes."""
    z = -.064; disc_ = lambda cx, cy, r, m, d=0., n=20: _part([[(x+cx+r*math.cos(math.tau*k/n), y+cy+r*math.sin(math.tau*k/n), z+d) for k in range(n)]], m); line = lambda pts, w, m, d=.006: _part([[(x+a[0]-w*(b[1]-a[1])/_far(a, b), y+a[1]+w*(b[0]-a[0])/_far(a, b), z+d), (x+a[0]+w*(b[1]-a[1])/_far(a, b), y+a[1]-w*(b[0]-a[0])/_far(a, b), z+d), (x+b[0]+w*(b[1]-a[1])/_far(a, b), y+b[1]-w*(b[0]-a[0])/_far(a, b), z+d), (x+b[0]-w*(b[1]-a[1])/_far(a, b), y+b[1]+w*(b[0]-a[0])/_far(a, b), z+d)] for a, b in zip(pts, pts[1:])], m)
    arc = lambda cx, cy, rx, ry, a, b, n=14: [(cx+rx*math.cos(math.radians(a+(b-a)*k/n)), cy+ry*math.sin(math.radians(a+(b-a)*k/n))) for k in range(n+1)]; dark, gold, blue = "enamel#1f2d38", "enamel#d9a648", "enamel#4c7fa8"
    out = [disc_(0, 0, .33, ink, 0, 28), disc_(0, 0, .30, dark, .003, 28)]
    if i == 0: out += [disc_(.05, .05, .10, "enamel#c5c8ca", .007)]+[line([(.02, .0), (-.24, d)], .007, "enamel#c5c8ca", .006) for d in (-.04, -.10, -.16, -.21)]
    elif i in (1, 2): out += [disc_(0, 0, .15, blue, .006)]+[line(arc(0, 0, .25, .10, 200, 200+(300 if i == 1 else 360)), .008, gold, .009), disc_(.20, .06, .03, RED, .012, 10)]
    elif i == 3: out += [disc_(-.12, -.10, .09, "enamel#8f9294", .006), line([(-.08, -.04), (.02, .02), (.0, .10), (.10, .13)], .007, gold), disc_(.13, .15, .035, ink, .009, 12), line([(.12, .13), (.08, .03)], .022, ink, .008)]
    elif i == 4: out += [_part([[(x+a, y+b, z+.006) for a, b in arc(0, -.30, .30, .20, 0, 180)]], "enamel#a9a69e"), disc_(.12, .14, .05, blue, .006, 14), line([(-.10, -.02), (-.10, -.12)], .008, gold), line([(-.17, -.13), (-.10, -.02), (-.03, -.13)], .008, gold), _part([[(x-.15, y-.02, z+.008), (x-.05, y-.02, z+.008), (x-.06, y+.07, z+.008), (x-.14, y+.07, z+.008)]], gold)]
    elif i == 5: out += [_part([[(x+a, y+b, z+.006) for a, b in ((-.26, -.05), (-.02, -.05), (-.02, .05), (-.26, .05))]], "enamel#c5c8ca"), _part([[(x+a, y+b, z+.006) for a, b in ((.02, -.045), (.24, -.045), (.24, .045), (.02, .045))]], "enamel#7f9a78"), line([(.13, -.18), (.13, .18)], .03, "enamel#3d5f86", .009), line([(-.02, 0), (.02, 0)], .03, gold, .009)]
    elif i == 6: out += [disc_(-.05, .04, .12, "enamel#dedad0", .006), disc_(-.05, .04, .03, dark, .009, 10), line([(-.05, .04), (.22, -.16)], .007, gold, .005), line([(-.05, .04), (-.18, -.20)], .007, gold, .005)]+[disc_(a, b, .008, ink, .006, 5) for a, b in ((.18, .16), (.10, .22), (-.22, .14), (.02, -.22))]
    else: out += [line([(-.26, 0), (.26, 0)], .012, "enamel#c5c8ca", .009), _part([[(x-.06, y-.03, z+.012), (x+.06, y-.03, z+.012), (x+.06, y+.03, z+.012), (x-.06, y+.03, z+.012)]], ink)]+[line([(a, -.16), (a, .16)], .026, gold, .006) for a in (-.23, -.15, .15, .23)]
    return out
def _far(a, b): return max(1e-6, math.hypot(b[0]-a[0], b[1]-a[1]))

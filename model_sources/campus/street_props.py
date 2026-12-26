"""The cars that stand along the towns' streets and that she can drive: a hatchback, a delivery van and a two-seat town car.

Each is the runabout (motor_props.py) with other lamps and wheels, some of its panels left out, and its lines moved by a
Bend: the space round the driver stays as it is, so one seat, one wheel and one dash fit her in all of them. The van's
load is carried in a body of its own behind the runabout's doors. What stands parked is the same models, made
over for the towns' material by town_street.py.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from contextlib import contextmanager
import motor_props as M
from motor_props import *
from motor_props import _header
kit.PROPS.clear()

@contextmanager
def having(**own):
    """The runabout's numbers and pieces, some of them changed for a while."""
    was = {k: getattr(M, k) for k in own}
    for k, v in own.items(): setattr(M, k, v)
    try: yield
    finally:
        for k, v in was.items(): setattr(M, k, v)

# ---- moving its lines

class Bend:
    """Where a point (x, y, z) of the runabout goes, for an array of them."""
    def __init__(self, go): self.go = go
    def __call__(self, p): return np.stack(self.go(*np.asarray(p, float).T), -1)
    def back(self, q):
        """Where a point came from, found step by step: no stretch of it is drawn out twofold or pressed to nothing."""
        p = np.array(q, float)
        for _ in range(70): p -= self(p)-q
        return p
    def about(self, at):
        """The same for what is told from a point of its own."""
        at = np.array(at); return Bend(lambda *c: (self(np.stack(c, -1)+at)-at).T)

class Bent(Solid):
    def __init__(self, solid, bend): self.solid, self.bend = solid, bend
    def f(self, p): return self.solid.f(self.bend.back(p))

def bent(parts, bend):
    for p in listed(parts):
        vs = list(p.bm.verts)
        if not vs: continue
        for v, c in zip(vs, bend(np.array([tuple(v.co) for v in vs]))): v.co = Vector(c)
        if p.skin is not None: p.skin = Bent(p.skin, bend)
    return parts

def stretched(*runs):
    """z to z: `runs` are (up to where, how much each metre becomes), eased into one another; 0 stays where it is."""
    z = np.arange(-2.6, 3.2, .005); k = np.full(len(z), runs[-1][1], float); lo = -9.
    for hi, much in runs: k[(z >= lo) & (z < hi)] = much; lo = hi
    core = np.hanning(15); k = np.convolve(np.pad(k, 7, mode="edge"), core/core.sum(), "valid"); out = np.concatenate([[0.], np.cumsum((k[1:]+k[:-1])/2*.005)]); out -= np.interp(0., z, out)
    return lambda q: np.interp(q, z, out)

def dressed(parts, **swap):
    for p in listed(parts): p.mat = swap.get(p.mat, p.mat)
    return parts

# ---- the hatchback: longer, a hand lower, its tail raked

_long = stretched((-1.63, 1.45), (.44, 1.), (.84, 1.2), (1.62, 1.), (9, 1.4))
HATCH = Bend(lambda x, y, z: (x, y-.19*most(np.zeros_like(y), y-1.0, .08)-.035*ease(-1.05, -1.85, z)*ease(.50, .85, y), _long(z)-.26*ease(.95, 1.55, y)*ease(.80, 1.70, z)))
HATCH_OWN = dict(FRONT_LAMP=(.585, .676, .300, .112), FRONT_ROUND=.044, LENSES=((-.066, .034), (.040, .029)), SLOT=(.54, .296, .400, .046), SLATS=(.317, .339, .361, .383))

@prop
def hatch_body():
    with having(**HATCH_OWN): parts, how = M.motor_body(); return bent(parts, HATCH), how
@prop
def hatch_panes():
    with having(**HATCH_OWN): parts, how = M.motor_panes(); return bent(parts, HATCH), how
@prop
def hatch_shade(): parts, how = M.motor_shade(); return bent(parts, HATCH), how
@prop
def hatch_door(): parts, how = M.motor_door(); return bent(parts, HATCH.about(HINGE)), how
@prop
def hatch_door_pane(): parts, how = M.motor_door_pane(); return bent(parts, HATCH.about(HINGE)), how
@prop
def hatch_cabin():
    parts, how = M.motor_cabin(); bent(how["around"], HATCH); return dressed(bent(parts, HATCH), motor_tweed="motor_moquette", motor_oak="motor_steel", motor_pipe="motor_belt"), how
@prop
def hatch_wheel(): return wheel(TYRE, .195, .212, Curve((0, .050), (.05, .056), (.10, .066), (.15, .072), (.20, .074)), (10, .076, .184, 10.5), .084, (5, .054), .032)

# ---- the town car: no rear doors, the back wheels right behind the seats

_short = stretched((-1.63, .42), (.42, 1.), (.85, .16), (1.62, 1.), (9, .55))
TOWN = Bend(lambda x, y, z: (x, y, _short(z)+.12*ease(.95, 1.55, y)*ease(.85, 1.65, z)))
TOWN_OWN = dict(REAR_DOORS=False, FRONT_LAMP=(.592, .652, .206, .206), FRONT_ROUND=.1, LENSES=((0., .056),), SLOT=(.30, .318, .372, .026), SLATS=(.335, .355),
    QUARTER=eased([(.52, 1.005, .05), (1.400, 1.005, .05), (1.345, 1.395, .05), (.52, 1.395, .05)], 3), QUARTER_LINING=[(.455, .95), (1.50, .955), (1.43, 1.42), (.455, 1.42)])

@prop
def city_body():
    with having(**TOWN_OWN): parts, how = M.motor_body(); return bent(parts, TOWN), how
@prop
def city_panes():
    with having(**TOWN_OWN): parts, how = M.motor_panes(); return bent(parts, TOWN), how
@prop
def city_shade():
    with having(**TOWN_OWN): parts, how = M.motor_shade(); return bent(parts, TOWN), how
@prop
def city_cabin():
    """Two seats, and behind them a deck for bags over the wheels."""
    with having(**TOWN_OWN):
        driver = [p.move(x=-.37) for p in seat((.60, .16))]; right, both, mid = M.shell()
        deck = [brick((1.22, .03, .84), (0, .585, 1.29), CARPET, .006), brick((1.22, .30, .03), (0, .44, .865), CARPET, .006), bar((-.60, .80, .90), (.60, .80, .90), .010, STEEL, 8)]
        # Straps to hold a bag, and one that is held.
        deck += [brick((.03, .004, .80), (x, .6025, 1.28), BELT, .001) for x in (-.34, .34)]+[loft([[Vector((x-.20, y, z*1.+1.28)) for x, z in rounded(.44*k, .30*k, .05, 3)] for y, k in ((.602, .94), (.62, 1.), (.79, .98), (.83, .90), (.84, .80))], HIDE, smooth=60.), sweep(bend([(-.29, .84, 1.28), (-.27, .89, 1.28), (-.13, .89, 1.28), (-.11, .84, 1.28)], .03, 3), hexed(.009, 6), PIPE)]
        shell_ = [dash(), floor_(), M.upper(), door_inside(*DOOR), kept_in(tail_trim()+deck, LOW, HIGH, by=.010), wipers()]
        around = [right, both, other(both), other(right), mid, brick((1.6, .02, 3.4), (0, .29, 0), TRIM, 0.)]
    bent(shell_, TOWN); bent(around, TOWN)
    return dressed([driver, [p.mirror() for p in driver], shell_, mirror_glass(), other(jamb())], motor_tweed="motor_belt", motor_oak="motor_coach", motor_pipe="motor_yellow"), {"floor": False, "reach": .5, "rays": 40, "shade": .5, "around": around}
@prop
def city_wheel(): return wheel(.300, .165, .186, Curve((0, .062), (.05, .064), (.10, .066), (.15, .068), (.19, .070)), (3, .070, .158, 33.), .074, (4, .050), .034)

# ---- the van: the runabout as far as its front doors, and a box behind them

REAR, CEILING_ = 1.42, 1.790        # Its rear axle, and the joint between the box's sides and its roof.
VAN_OWN = dict(FRONT_LAMP=(.606, .654, .208, .200), FRONT_ROUND=.050, LENSES=((0., .058),), SLOT=(.42, .296, .396, .016), SLATS=(.316, .336, .356, .376))
_top = Curve((.3, 1.850), (.7, 1.905), (1.2, 1.930), (1.8, 1.925), (2.4, 1.890))
BOX = Body(Ring(lambda y, z: .897-.22*np.maximum(.42-y, 0)**1.2-.060*ease(1.50, 2.0, y), Curve((.2, .372), (1.45, .372), (1.62, .404), (1.98, .60)), Curve((.2, 2.325), (.6, 2.345), (1.3, 2.340), (1.98, 2.275)),
    .13, .09, (2.6, 3.6), .8), lambda x, z: _top(z)-.045*np.abs(x/.8)**2.6, .11)
def box_h(z, y=.8): return float(BOX.ring.h(z, y))
BH = BOX.ring.H; CORNER_, SPLIT = BH-.735, .706      # The rear doors' outer edge round the box, and where its front meets its sides.
REAR_PANE = eased([(BH-.640, 1.13, .05), (BH-.095, 1.13, .05), (BH-.095, 1.60, .05), (BH-.640, 1.60, .05)], 4)
TAIL_LAMP = (BH-.795, .860, .092, .300)

def tail_lamp():
    """Red over amber over white, one above another at the box's corner."""
    u, v, w, h = TAIL_LAMP; on = BOX.round; hole, out = lamp(on, u, v, w, h, .020, .034)
    for a, b_, mat in ((.02, .135, TAIL), (-.075, .01, "motor_blink_r"), (-.135, -.085, PLATE)):
        got = sheet(on, oblong(u-w/2+.012, u+w/2-.012, v+a, v+b_, .008, 1), mat, (), (u,), off=-.014, lip=.014); out += got
        for q in got:
            if mat == PLATE: q.shift = (.30, .30-v+.11)
    return hole, out

def bead(z0, z1, y, high=.030):
    """A ridge pressed along the box's side."""
    o = oblong(z0, z1, y-high/2, y+high/2, high/2-.001, 3); q = grown(o, -.008); return [rims(BOX.side, [(o, .0002), (grown(o, -.004), .005), (q, .007)], PAINT, 70.), *sheet(BOX.side, q, PAINT, (), (1.0, 1.3, 1.6, 1.9), off=.007, lip=0.)]

def line_on(on, line, wide=.0075, mat=TRIM): return ribbon(on, line, wide, mat, .0008)

def load():
    """The box: what is mirrored, then what is not."""
    on, g, both, mid = BOX.round, GAP/2, [], []; e = lambda z, y: (box_h(z, y), y); rows = (.45, .60, .80, 1.05, 1.30, 1.50, 1.62, 1.71)
    # Its front, which shows beside the cab and over it, open to the cab within.
    F = BOX.ring.t[0]; hx = lambda x: float(np.interp(x/.897, F[:, 1], F[:, 0])); inner = [(0, .33), (hx(.79), .33), (hx(.80), .80), (hx(.70), .97), (hx(.64), 1.20), (hx(.56), 1.41), (hx(.44), 1.475), (0, 1.485)]
    s0 = box_h(SPLIT); o = [(-s0+g, .305), (s0-g, .305), (s0-g, CEILING_-g), *[(h, CEILING_-g) for h in np.linspace(s0-.1, -s0+.1, 13)], (-s0+g, CEILING_-g)]
    mid += sheet(on, notched(o, rows), PAINT, rows, [i*.12 for i in range(-9, 10)], [inner+[(-h, y) for h, y in inner[-2:0:-1]]], clear=.03, open_=True)
    # A side, with its arch.
    hole, bits = tail_lamp(); r = [e(REAR+ARCH*math.cos(math.radians(a)), ARCH_Y+ARCH*math.sin(math.radians(a))) for a in np.linspace(183, -3, 18)]
    o = [(s0+g, .305), *r, (CORNER_-g, .305), (CORNER_-g, CEILING_-g), *[(h, CEILING_-g) for h in np.linspace(CORNER_-.2, s0+.2, 6)], (s0+g, CEILING_-g)]
    flare_ = [[e(REAR+q*math.cos(math.radians(a)), ARCH_Y+q*math.sin(math.radians(a))) for a in np.linspace(174, 8, 12)] for q in (.398, .428)]
    both += sheet(on, notched(o, rows), PAINT, rows, [box_h(z) for z in (.85, 1.05, 1.3, 1.55, 1.8, 2.0, 2.15)]+[BH-k for k in (.99, .95, .91, .87, .80)], [hole], flare_, clear=.035)+[bits]
    both += bead(.80, 2.12, .800)+bead(.80, 2.12, .872)+bead(.80, 2.12, .944)
    # The rear doors, each with a window, their hinges, and a dark step under them.
    o = [(CORNER_+g, .425), (BH-g, .425), (BH-g, CEILING_-g), (CORNER_+g, CEILING_-g)]
    both += sheet(on, notched(o, rows), PAINT, rows, [BH-k for k in (.66, .5, .35, .2, .05)], [REAR_PANE], clear=.03)
    ring_ = lambda by, off: (grown(REAR_PANE, by), off); both += gloss([rims(on, [ring_(.022, .0014), ring_(.004, .0022), ring_(-.012, -.004)], TRIM), pane(on, REAR_PANE, "motor_glass", (1.25, 1.45), (BH-.45, BH-.28), -.004, .0)])
    for y in (.62, 1.02, 1.68): both.append(placed(brick((.050, .062, .016), (0, 0, .006), PAINT, .004), on.spot(CORNER_+.005, y), on.out(CORNER_+.005, y)))
    both += sheet(on, [(CORNER_-.10, .236), (BH+.001, .236), (BH+.001, .420), (CORNER_-.10, .420)], TRIM, (.30,), [BH-k for k in (.8, .6, .4, .2)], off=.002, lip=0.)
    q = on([(h, .33) for h in np.linspace(CORNER_-.06, 2*BH-CORNER_+.06, 21)]); n = on.solid.out(q)*np.array([1, 0, 1]); n /= np.linalg.norm(n, axis=1, keepdims=True)
    mid.append(facing(web([(q+n*d+np.array([0, y, 0])).tolist() for d, y in ((-.004, -.030), (.046, -.026), (.054, -.016), (.055, .068), (.048, .080), (-.006, .084))], TRIM, smooth=40.), (0, .37, 1.6)))
    # A sill, the shut lines, the slide of the loading door.
    both += sheet(BOX.side, [(SPLIT-.18, .222), (REAR-ARCH*.96, .222), (REAR-ARCH*.995, .300), (SPLIT-.18, .300)], TRIM, (), (.7, .9), off=.004, lip=.03)
    both += [ribbon(on, [(s0, y) for y in np.linspace(.30, CEILING_, 9)], .034, TRIM, -.0125), ribbon(on, [(CORNER_, y) for y in np.linspace(.42, CEILING_, 9)], .034, TRIM, -.0125)]
    mid += [ribbon(on, [(BH, y) for y in np.linspace(.42, CEILING_, 9)], .034, TRIM, -.0125), ribbon(on, [(h, CEILING_) for h in np.linspace(-BH, BH, 61)], .034, TRIM, -.0125), line_on(on, [(h, .4225) for h in np.linspace(CORNER_, 2*BH-CORNER_, 13)])]
    slide = [(1.345, y) for y in np.linspace(.700, 1.685, 8)]; right = [line_on(BOX.side, slide), line_on(BOX.side, [(z, 1.690) for z in np.linspace(SPLIT, 1.348, 6)]), line_on(BOX.side, [(z, 1.035) for z in np.linspace(1.36, 2.12, 6)], .020)]+gloss(sheet(BOX.side, oblong(.775, .855, 1.035, 1.085, .022, 4), TRIM, (), (), off=.0010, lip=.002))
    words = lambda back: written(BOX.side, "CRESCENT PARCELS", .096, 1.50, 1.36, COACH, back=back); right.append(words(False)); mid += listed(other([words(True)]))
    # The roof.
    hs = np.linspace(-BH, BH, 61)[:-1]; s = on([(h, CEILING_+g) for h in hs]); o = [(p[0], p[2]) for p in s]; folds = [(lambda m: m+m[:1])(grown(o, -d)) for d in (.008, .030, .070, .13)]
    mid += sheet(BOX.over, o, PAINT, (.6, .9, 1.2, 1.5, 1.8, 2.1), (-.5, -.25, 0., .25, .5), folds=folds, clear=.05, lip=.012)
    # The latch, the plate, and the lamp over it.
    p = on.spot(BH-.045, .900, .001); mid += [placed(brick((.036, .150, .020), (0, 0, .010), TRIM, .006), p, on.out(BH, .9))]
    mid += plate(on.spot(BH+.36, .690, .001), on.out(BH+.36, .690))+[placed(brick((.16, .026, .030), (0, 0, .014), TRIM, .006), on.spot(BH+.36, .775), on.out(BH+.36, .775))]
    return right, both, mid

def van_wells():
    """The dark inside of the rear arches."""
    a = [math.radians(-13.5+207*i/14) for i in range(15)]; skin = BOX.round([(box_h(REAR+ARCH*math.cos(t), ARCH_Y+ARCH*math.sin(t)), ARCH_Y+ARCH*math.sin(t)) for t in a])
    rows = [[(p[0]-.011, ARCH_Y+(ARCH+.001)*math.sin(t), REAR+(ARCH+.001)*math.cos(t)) for p, t in zip(skin, a)], [(.56, ARCH_Y+(ARCH+.004)*math.sin(t), REAR+(ARCH+.004)*math.cos(t)) for t in a], [(.56, ARCH_Y-.08, REAR+.30*math.cos(t)) for t in a]]
    p = web(rows, TRIM, smooth=40.); p.bm.normal_update(); eye = Vector((1.2, .25, REAR)); bmesh.ops.reverse_faces(p.bm, faces=[f for f in p.bm.faces if f.normal.dot(eye-f.calc_center_median()) < 0]); return [p]

def van_shell():
    """What of the runabout the van has, and its box."""
    g = GAP/2; first = DOOR[1]+g; right, both, mid = M.prow(); more, side_, rest = load(); right += more; both += side_; mid += rest
    # The posts behind its doors, which run into the box, and the sill under them.
    both += sheet(LOW.side, notched([(first, .305), (.53, .305), (.53, float(belt(.53))+.002), (first, float(belt(first))+.002)], M.EDGE), PAINT, M.SIDE_ROWS, (.45,), folds=M.crease(.39, .525, 3), lip=.010)
    both += gloss(sheet(HIGH.side, [(first, float(belt(first))+.004), (.56, float(belt(.56))+.004), (.56, M.CANT-g), (first, M.CANT-g)], TRIM, M.GLASS_ROWS, (.47,), lip=.010)); both.append(M.seal((first, .45, .53)))
    r = lambda y: -AXLE+math.sqrt(ARCH**2-(y-ARCH_Y)**2); both += sheet(LOW.side, [(r(.222), .222), (.55, .222), (.55, .3), (r(.3), .3)], TRIM, (.26,), (-.6, -.3, 0., .3), off=.004, lip=.03)
    # The cab's own roof, as far as the box.
    on = HIGH.round; h1 = float(HIGH.ring.h(.60, 1.46)); hs = np.linspace(-h1, h1, 33); s = on([(h, float(_header(h))+g) for h in hs]); o = [(p[0], p[2]) for p in s]; folds = [q[1:-1] for q in (grown(o, -d) for d in (.008, .036, .11))]
    mid += sheet(HIGH.over, o, PAINT, (0., .2, .4), (-.36, -.18, 0., .18, .36), folds=folds, clear=.05, lip=.012); mid.append(ribbon(on, [(h, float(_header(h))) for h in hs], .034, TRIM, -.011))
    return right, both, mid

@prop
def van_body():
    with having(**VAN_OWN):
        right, both, mid = van_shell(); right += mirror_housing()+handle(DOOR[1]-.175, DOOR[1]-.060, .765); both += wells()[:1]+van_wells()
        mid += plate(LOW.round.spot(0, .466, .001), LOW.round.out(0, .466))+[brick((1.50, .10, 1.70), (0, .235, -.02), TRIM, 0.), brick((.86, .08, 1.0), (0, .225, -1.30), TRIM, 0.), brick((1.64, .08, .50), (0, .245, .78), TRIM, 0.), brick((1.10, .08, 1.70), (0, .245, 1.45), TRIM, 0.)]
        c = BOX.over.spot(0, 1.9); mid.append(loft([[Vector((x*w, up, z*l+back))+c for x, z in rounded(.040, .16, .018, 3)] for up, back, w, l in ((-.004, 0, 1., 1.), (.016, .012, .62, .72), (.046, .044, .28, .26))], TRIM, smooth=70.))
        return [right, both, other(both, motor_blink_r="motor_blink_l"), mid], {"reach": .3, "rays": 40}
@prop
def van_panes():
    with having(**VAN_OWN):
        w = M.windows("motor_pane")[0]; u, v, a, h = M.FRONT_LAMP; lens = pane(LOW.round, oblong(u-a/2, u+a/2, v-h/2, v+h/2, M.FRONT_ROUND, 3), "motor_pane", (v-.04, v+.04), (u-.06, u, u+.06), -.002, -.0005)
        u, v, a, h = TAIL_LAMP; red = pane(BOX.round, oblong(u-a/2, u+a/2, v-h/2, v+h/2, .020, 3), "motor_pane_red", (v-.06, v, v+.06), (u,), -.002, -.0005)
        return [w[0], w[4], lens, red, other([lens, red])], {"floor": False, "rays": 1}
@prop
def van_shade(): w, hers = M.windows("motor_glass"); return [w[0], w[4], hers], {"floor": False, "rays": 1}
@prop
def van_cabin():
    """A working cab: two seats before a wall, a shelf over the screen with papers on it."""
    driver = [p.move(x=-.37) for p in seat((.60, .16))]; lining = [p for p in listed(M.upper()) if min(v.co.z for v in p.bm.verts) < .60]
    wall = [brick((1.60, 1.32, .020), (0, .95, .668), HARD, .004)]+[brick((1.44, .030, .012), (0, y, .656), HARD, .004) for y in (.52, .74, .96, 1.18)]
    for s in (-1, 1): wall.append(facing_in(web([[(s*x, y, z) for z in (.43, .55, .665)] for y, x in ((.30, .775), (.86, .775), (.95, .745), (1.25, .690), (1.50, .600))], LINER, smooth=70.), (0, .9, .5)))
    # A clipboard and gloves on the dash, a crate's strap on the wall.
    desk = [placed(brick((.155, .225, .006), (0, 0, 0), OAK, .002), (.40, .985, -.660), (0, 1, .10), Z), placed(brick((.140, .200, .003), (0, -.006, .005), PLATE, 0.), (.40, .985, -.660), (0, 1, .10), Z)]; desk[1].shift = (.30, .30)
    around = [brick((1.7, .02, 1.6), (0, .29, 0), TRIM, 0.), brick((1.7, 1.4, .02), (0, .9, .69), TRIM, 0.)]
    return dressed([driver, [p.mirror() for p in driver], dash(), [p for p in listed(floor_())], lining, wall, desk, door_inside(*DOOR), mirror_glass(), wipers()[:6], other(jamb())], motor_tweed="motor_hide", motor_oak="motor_panel", motor_pipe="motor_belt"), {"floor": False, "reach": .5, "rays": 40, "shade": .5, "around": around}
@prop
def van_wheel(): return wheel(.325, .195, .200, Curve((0, .030), (.05, .034), (.10, .052), (.13, .060), (.16, .050), (.21, .040)), (12, .128, .156, 7.), .080, (5, .062), .040)

if __name__ == "__main__": main()

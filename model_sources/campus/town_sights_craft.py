"""The museum's rockets, each on its slab with a panel before it: their skins are the rows of sim/expedition/town_sights.gd."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import ast
from town_sights_kit import *
from town_sights_kit import _copy_of
from town_kit import _part, _box

CRAFT = told("CRAFT")
RED, ORANGE, BLUE = "enamel#a63a2e", "enamel#b5482c", "enamel#2f4d78"
CLEAR, SOOT = "glass", "enamel#33302c"

def stood(which, extra, title, rows, table=None):
    """A rocket by its rows, with what `extra` makes in its own metres, over its slab."""
    row = CRAFT[which]; half, lift = row["half"], row["lift"]; z = -1.2-half; wide = max(r[1] for r in row["hull"]); sides = 40 if wide > 2 else 32
    out = hull(row["hull"], sides, 16 if wide > 4 or any("by" in p for r in row["hull"] for p in r[4:]) else 12)+hull(row.get("tower", []) if which == "ariane" else [], 12, 6)
    for n, turn, far, lean, rows_ in row.get("round", []):
        one = hull(rows_, 24, 8)
        for k in range(n): out += leaned([p.copy() for p in one], far, lean, turn+360*k/n-90)
    out += fins(row)
    out = moved(out+flat(extra(row)), 0, lift, z)
    return out+plinth(half, z=z)+lectern(title, rows, [r for r in row["hull"]+row.get("tower", [])])

def fins(row):
    out = []
    for n, turn, thick, paints, poly, *bands in row.get("fins", []):
        for k in range(n):
            one = fin(poly, thick, "enamel#"+paints[k % len(paints)])
            out += [p.turn(turn+360*k/n-90) for p in (banded(one, [(y, "enamel#"+some[k % len(some)]) for y, *some in bands[0]]) if bands else [one])]
    return out

def table(r, lift, legs=4, mat="enamel#4d5a4c", foot=.45):
    """The steel ring a rocket stands on, with a cone under it that turns the fire aside. `foot` is the slab's top."""
    y = foot-lift; out = [turned([(r+.10, -.26), (r+.10, -.02), (r-.14, -.02), (r-.14, -.26), (r+.10, -.26)], mat, 28, 12, smooth=30), turned([(r*.95, y+.02), (r*.3, -.75), (.02, -.55)], "enamel#5b5148", 16, 8)]
    for k in range(legs):
        a = 360*k/legs+45
        out += moved([box((.16, -y-.2, .16), (r+.02, (y-.2)/2, 0), mat, bevel=.01, segments=1), box((.42, .05, .42), (r+.02, y+.03, 0), mat, bevel=0)]+fine([strut((r*.45, y+.1, 0), (r, -.3, 0), .035, mat), box((.10, .20, .24), (r+.02, .06, 0), mat, bevel=.01, segments=1)]), turn=a)
    return out

def lattice(r0, y0, r1, y1, bays, w, mat, corners=4, turn=45.):
    """A mast of `corners` legs with crossed braces."""
    out = []; at = lambda k, t: Vector(((r0+(r1-r0)*t)*math.sin(math.radians(turn+360*k/corners)), y0+(y1-y0)*t, (r0+(r1-r0)*t)*math.cos(math.radians(turn+360*k/corners))))
    for k in range(corners):
        out.append(strut(at(k, 0), at(k, 1), w, mat, 6))
        for j in range(bays):
            a, b = j/bays, (j+1)/bays; out += fine([strut(at(k, a), at(k+1, b), w*.55, mat, 5), strut(at(k+1, a), at(k, b), w*.55, mat, 5), strut(at(k, b), at(k+1, b), w*.6, mat, 5)])
            out += coarse(strut(at(k, a), at(k+1, b), w*.7, mat, 3))
    return out

def flag(r, y, turn, wide, high, fields):
    """A flag as fields of colour on a hull: [x0, x1, y0, y1, paint] of it. It has as many folds as keep it clear of the curve."""
    n = max(3, math.ceil(wide/math.sqrt(.07*r))); out = []
    for k, (x0, x1, y0, y1, m) in enumerate(fields):
        w = max(1, math.ceil(n*(x1-x0))); at = lambda i, v: (wide*(x0+(x1-x0)*i/w-.5), high*(v-.5), .012+.006*k)
        out.append(_part([[at(i, y0), at(i+1, y0), at(i+1, y1), at(i, y1)] for i in range(w)], m))
    # Thirteen stripes are one pale red from further off.
    if fields is STRIPES: return wrapped(fine(out), r, y, turn)+coarse(flag(r, y, turn, wide, high, [(0, 1, 0, 1, "enamel#c58f84"), (0, .42, 6/13, 1, BLUE)]))
    return wrapped(out, r, y, turn)
STRIPES = [(0, 1, 0, 1, "enamel#dedad0")]+[(0, 1, i/6.5, (i+.5)/6.5, RED) for i in range(7)]+[(0, .42, 6/13, 1, BLUE)]
def thirds(*mats, upright=True): return [(i/3, (i+1)/3, 0, 1, m) if upright else (0, 1, 1-(i+1)/3, 1-i/3, m) for i, m in enumerate(mats)]

def ducts(r, y0, y1, bearings, wide=.22, deep=.12, mat=WHITE):
    return [box((wide, y1-y0, deep), (0, (y0+y1)/2, r+deep*.3), mat, bevel=.02, segments=1).turn(b) for b in bearings]

def seams(r, heights, mat, sides=40, high=.05, out=.012): return [band(r, y, high, mat, out, sides) for y in heights]

def hatches(r, y, bearings, w, h, mat): return fine([p for b in bearings for p in wrapped([box((w, h, .03), (0, 0, .008), mat, bevel=.008, segments=1)], r, y, b)])

def jets(places, throat, exit_, long, sides=12, mat="enamel#7a4a36", light=6):
    """Many small bells, open in full and plain cones from further off."""
    out = []; one = fine(bell(throat, exit_, long, mat, "enamel#2e2723", sides, light, 4 if sides > 12 else 3, chamber=sides > 12))+coarse(turned([(exit_, 0), (throat*1.4, long*.8), (throat*1.3, long+throat*2)], mat, light, light))
    for x, z in places: out += [p.copy(x, 0, z) for p in one]
    return out

# ---- one by one

@prop
def rocket_v2():
    def extra(row):
        out = table(.72, row["lift"], mat="enamel#c9bb8a")+bell(.20, .37, .55, "enamel#5c5148", sides=20, light=8, n=5, chamber=False)
        out += seams(.819, [4.50], "enamel#a5552f", 32)+seams(.655, [10.58], "enamel#a5552f", 32)+seams(.434, [12.08], GREY, 32, .03)
        out += fine([box((.02, 1.5, .02), (0, 9.95, .73), GREY, bevel=0).turn(b+45) for b in (0, 90, 180, 270)])
        # Each fin has its number at the foot, on both of its sides.
        for k, number in enumerate(("I", "II", "III", "IV")):
            for s in (0, 180): out += fine([letters(number, .20, "enamel#dcdad4", 0, 0, .078, True, .8).turn(s).move(1.42, .45, 0).turn(90*k-90)])
        # The rudders on the fins' tips, and the vanes of graphite in the flame.
        for k in range(4): out += [box((.34, .30, .05), (1.52, .02, 0), "enamel#8a4a3a", bevel=0).turn(90*k)]+fine([box((.16, .30, .03), (.24, -.06, 0), "enamel#1f1f21", bevel=0).turn(90*k), strut((.56, .45, .0), (1.05, .06, 0), .03, GREY).turn(45+90*k)])
        return out
    return stood("v2", extra, "V-2", ["GERMANY, FIRST FLOWN IN 1942", "14.0 M HIGH, 12.5 TONNES", "BUILT AS A WEAPON BY FORCED LABOUR,", "MANY OF WHOM IT KILLED. IN 1944 IT", "WAS THE FIRST THING PEOPLE MADE TO", "REACH SPACE. ALL THAT STAND ROUND", "YOU BEGAN WITH IT."])

@prop
def rocket_redstone():
    def extra(row):
        out = table(.78, row["lift"])+bell(.19, .42, .7, "enamel#5c5148", sides=20, light=8, n=5, chamber=False)+seams(.89, [3.08], BLACK, 32, .05)+seams(.89, [5.3, 7.4, 11.4, 12.9, 14.38], GREY, 32, .03, .008)
        # Its country in red down both sides, on either side of the black ring where its two tanks meet.
        out += flat([stacked(word, .50, "enamel#a8353a", .89, top, b, 1.44, 1.2) for b in (0, 180) for word, top in (("UNITED", 14.1), ("STATES", 9.1))])+ducts(.89, 3.2, 14.3, [90], .16, .10)
        out += fine([letters(w, .12, WHITE, 0, 0, .0, True, 1.).turn(-20, X).move(0, y, r) for w, y, r in (("UNITED", 19.12, .605), ("STATES", 18.92, .678))])
        # The capsule: shingles of beryllium and nickel alloy, a window, its hatch, and the pack of rockets that slows it.
        out += [fine(q) for q in ribbed(.93, 18.06, .72, 18.70, ["enamel#3b3f45"], 24, .02) if getattr(q, "fine", False)]+[fine(q) for q in ribbed(.72, 18.70, .42, 19.50, ["enamel#3b3f45"], 20, .018) if getattr(q, "fine", False)]
        out += seams(.945, [17.96], "steel#8f959a", 32, .10, .03)+fine([box((.22, .30, .03), (0, 19.0, .66), CLEAR, bevel=0).turn(-22, X, (0, 19.0, .62)), box((.44, .50, .03), (0, 18.55, .80), "enamel#2f3338", bevel=.01, segments=1).turn(-20, X, (0, 18.55, .78)).turn(50)])
        # Its tower, with a motor of three mouths to pull it clear.
        out += lattice(.34, 20.95, .16, 23.30, 4, .035, ORANGE, 3, 0)+[turned([(.10, 23.1), (.19, 23.3), (.19, 24.85), (.09, 24.9), (.05, 25.35), (0, 25.41)], ORANGE, 16, 8), hoop(.33, .025, 20.98, ORANGE, 16, 4)]
        return out+[p.turn(28, X, (0, .5, 0)).move(0, 23.0, .20).turn(120*k+60) for k in range(3) for p in fine(turned([(.12, 0), (.05, .30), (.04, .45)], ORANGE, 10, 5, smooth=60), turned([(.05, .28), (.11, 0)], SOOT, 10, 5))]
    return stood("redstone", extra, "MERCURY-REDSTONE", ["UNITED STATES, 1961", "25.4 M HIGH, 30 TONNES", "TWO PEOPLE WENT UP ON IT AND CAME", "BACK A QUARTER OF AN HOUR LATER.", "THE CAPSULE ON TOP IS SMALLER THAN", "A CAR, AND THE RED TOWER WOULD HAVE", "PULLED IT AWAY FROM A FIRE."])

def semyorka(row, dark, pale):
    """What the two R-7s have in common: five engines of four mouths each, the open truss, the arms that carry it."""
    n, turn, far, lean, rows = row["round"][0]; out = []
    four = [(.45*sx, .45*sz) for sx in (-1, 1) for sz in (-1, 1)]; small = fine(bell(.05, .13, .34, "enamel#7a4a36", SOOT, 8, 5, 2, chamber=False))
    motor = jets(four, .12, .36, 1.0, 10)+[turned([(1.02, .98), (.3, 1.02), (0, 1.02)][::-1], dark, 16, 8), turned([(.9, 1.6), (1.02, 1.0)][::-1], dark, 20, 8)]
    out += [p.copy() for p in motor]+[p.copy(.86*sx, .2, .86*sz) for p in small for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    side = [p.copy() for p in motor]+[p.copy(1.02, .2, s*.5) for p in small for s in (-1, 1)]+[turned([(1.34, 1.0), (.9, 1.02), (.0, 1.02)][::-1], dark, 24, 10), fin([(1.28, 1.05), (2.05, 1.05), (2.05, 1.45), (1.28, 2.5)], .08, dark)]
    side += seams(1.34, [3.56], dark, 24, .07, .02)+seams(1.05, [8.56], dark, 24, .06, .02)+seams(.80, [12.96], dark, 24, .05, .02)+fine([box((.10, 9.0, .14), (1.16, 8.2, .0), pale, bevel=0).turn(3.2, Z, (1.16, 8.2, 0))])
    side += fine(strut((-1.30, 2.4, 0), (-2.62, 2.8, 0), .07, STEEL), strut((-.28, 18.7, 0), (-.72, 18.9, 0), .09, STEEL))
    for k in range(n): out += leaned([p.copy() for p in side], far, lean, turn+360*k/n-90)
    # Trusses that stood round it on the pad and fell away like petals; here they hold its waist.
    for k in range(4):
        a = 90*k
        out += moved([strut((5.9, .45-row["lift"], -.55), (2.9, 9.2, -.32), .13, "enamel#8a4b34"), strut((5.9, .45-row["lift"], .55), (2.9, 9.2, .32), .13, "enamel#8a4b34"), box((.9, .3, 1.7), (5.9, .55-row["lift"], 0), "enamel#8a4b34", bevel=.02, segments=1), strut((2.9, 9.2, 0), (1.05, 9.5, 0), .12, "enamel#8a4b34"), box((.5, .5, 1.1), (2.8, 9.25, 0), "enamel#8a4b34", bevel=.02, segments=1)]
                     +fine([strut((5.9-3.*i/5, .45-row["lift"]+11.05*i/5, -.55+.23*i/5), (5.9-3.*(i+1)/5, .45-row["lift"]+11.05*(i+1)/5, .55-.23*(i+1)/5), .05, "enamel#8a4b34") for i in range(5)]), turn=a)
    y0, r0, y1, r1 = row["truss"]; out += [turned([(r0*.72, y0), (r1*.72, y1)], "enamel#3a3d40", 16, 8)]
    for k in range(10):
        p, q = math.tau*k/10, math.tau*(k+1)/10; m = (p+q)/2
        out += [strut((r0*math.sin(p), y0, r0*math.cos(p)), (r1*math.sin(m), y1, r1*math.cos(m)), .04, STEEL, 5), strut((r0*math.sin(q), y0, r0*math.cos(q)), (r1*math.sin(m), y1, r1*math.cos(m)), .04, STEEL, 5)]
    return out+seams(1.475, [18.96, 20.36], dark, 40, .07, .02)+ducts(1.34, 21.0, 27.0, [45, 225], .20, .12, pale)

@prop
def rocket_vostok():
    def extra(row):
        out = semyorka(row, "enamel#6d7071", "enamel#959896")+seams(1.28, [28.6, 31.16], "enamel#6d7071", 32, .06, .02)+seams(1.29, [35.36], "enamel#6d7071", 32, .04)
        # The round opening in the shroud, through which the pilot's seat would have flown: the ball inside shows its hatch.
        out += [cyl((0, 33.3, 1.10), (0, 33.3, 1.315), .74, "enamel#6d7071", sides=28, bevel=0), cyl((0, 33.3, 1.20), (0, 33.3, 1.325), .66, "enamel#2b2e30", sides=28, bevel=0), cyl((0, 33.3, 1.2), (0, 33.3, 1.345), .54, "enamel#d9d6cc", sides=24, bevel=0)]+fine([hoop(.44, .02, 0, STEEL, 20, 4).turn(90, X).move(0, 33.3, 1.35)])
        return out+hatches(1.29, 32.0, [120, 240], .5, .4, PALE)
    return stood("vostok", extra, "VOSTOK", ["SOVIET UNION, 1961", "38.4 M HIGH, 287 TONNES", "ON 12 APRIL 1961 IT TOOK THE FIRST", "HUMAN BEING ROUND THE EARTH, IN 108", "MINUTES. FOUR BOOSTERS LEAN ON ONE", "CORE, WITH TWENTY MOUTHS OF FIRE", "BENEATH. ITS KIND FLIES STILL."])

@prop
def rocket_soyuz():
    def extra(row):
        dark, pale = "enamel#55564e", "enamel#dedcd6"; out = semyorka(row, dark, "enamel#7f8076")+seams(1.33, [28.9, 30.66, 35.56], dark, 32, .06, .02)+seams(1.5, [36.36, 41.56], GREY, 36, .05)
        # Grid fins folded on the shroud, and the tower with its ring of mouths.
        for k in range(4): out += moved([box((1.15, 1.35, .09), (0, 38.1, 1.60), "steel#7d8285", bevel=0)]+fine([box((1.10, .02, .05), (0, 37.5+.17*i, 1.665), "enamel#3a3d40", bevel=0) for i in range(8)]+[box((.02, 1.3, .05), (-.48+.16*i, 38.1, 1.67), "enamel#3a3d40", bevel=0) for i in range(7)]), turn=90*k+45)
        for k in range(8): out += moved(fine([turned([(.11, 0), (.05, .24), (.04, .40)], STEEL, 8, 5).turn(30, X).move(0, 46.5, .46), turned([(.04, .2), (.10, .0)], SOOT, 8, 5).turn(30, X).move(0, 46.5, .46)]), turn=45*k)
        out += [turned([(.62, 44.18), (.42, 44.3)], pale, 20, 8)]+hatches(1.5, 40.2, [0], .62, .62, GREY)+hatches(1.5, 39.4, [120, 240], .36, .36, PALE)
        return out+flat([flag(1.5, 40.9, b, 1.05, .66, thirds(WHITE, BLUE, RED, upright=False)) for b in (12, 192)])+flat([stacked("CO\u042e3 TMA", .48, "enamel#b03a35", 1.5, 40.6, b, 1.22, 1.1) for b in (40, 220)])
    return stood("soyuz", extra, "SOYUZ", ["RUSSIA, 2001 TO 2019", "49.5 M HIGH, 305 TONNES", "NO OTHER ROCKET HAS CARRIED PEOPLE", "FOR SO LONG. UNDER THE SAME FIVE", "ENGINE BLOCKS AS VOSTOK'S IT HAS A", "LARGER THIRD STAGE, AND A SHIP FOR", "THREE INSIDE THE WHITE SHROUD."])

@prop
def rocket_titan():
    def extra(row):
        out = table(1.45, row["lift"]-.9, 6, "enamel#5c6468")
        for p in flat(out): p.move(0, .9, 0)
        for x in (-.72, .72): out += [p.move(x, -.35, 0) for p in bell(.20, .56, 1.25, "enamel#6b5f56", sides=20, light=8, n=5, hoops=2)]
        out += [turned([(1.525, 1.3), (0, 1.32)][::-1], SOOT, 24, 10)]+seams(1.525, [2.68, 9.18, 12.28, 27.36], GREY, 40, .05, .012)+seams(1.525, [18.2, 24.4, 24.9, 26.2, 26.7], WHITE, 40, .05, .012)
        # Holes that let the second stage's fire out while the first still pushes.
        out += [q for k in range(16) for q in wrapped([_part([[(.13*math.cos(math.tau*i/12), .13*math.sin(math.tau*i/12), .01) for i in range(12)]], "enamel#232527")], 1.525, 18.70, 22.5*k)]
        out += ducts(1.525, 11.2, 18.95, [-20, 160], .24, .15, WHITE)+ducts(1.525, 7.4, 10.8, [-20, 160], .24, .15, WHITE)+ducts(1.525, 23.0, 24.2, [-20, 160], .20, .14, WHITE)+flat([stacked("UNITED STATES", .46, BLACK, 1.525, 18.0, b, 1.33, 1.1) for b in (10, 190)])
        out += hatches(1.525, 25.4, [-20, 160], .66, .66, WHITE)+hatches(1.525, 25.6, [-58, 24, 122, 204], .24, .30, "enamel#33363a")+hatches(1.525, 3.4, [10, 130, 250], .5, .4, PALE)
        # The ship: its white adapter with the lines of the radiator, two windows, two hatches.
        out += fine([turned([(1.525+(y-27.4)*(-.158)+.003, y), (1.525+(y-27.4)*(-.158)+.012, y+.02), (1.525+(y-27.4)*(-.158)+.0, y+.04)], PALE, 32) for y in (27.75, 28.1, 28.45, 28.8, 29.15, 29.5)]+[band(1.145, 29.76, .08, STEEL, .02, 32)])
        tilt = math.degrees(math.atan2(1.145-.49, 2.1)); r = lambda y: 1.145-(y-29.8)*(.655/2.1)
        out += fine([box((.34, .24, .03), (s*.27, 31.0, r(31.0)-.02), CLEAR, bevel=0).turn(-tilt, X, (0, 31.0, r(31.0)-.02)) for s in (-1, 1)]+[box((.46, .95, .03), (s*.29, 30.4, r(30.4)-.025), "enamel#26292c", bevel=.012, segments=1).turn(-tilt, X, (0, 30.4, r(30.4)-.02)) for s in (-1, 1)]+[band(.49, 32.2, .10, "enamel#4a4e52", .012, 20), band(.49, 32.7, .08, "enamel#4a4e52", .012, 20)])
        return out
    return stood("titan", extra, "GEMINI-TITAN II", ["UNITED STATES, 1964 TO 1966", "33.2 M HIGH, 154 TONNES", "ON IT TWO PEOPLE AT A TIME LEARNT", "WHAT GOING TO THE MOON WOULD ASK:", "TO STEP OUTSIDE, TO FIND ANOTHER", "SHIP AND DOCK WITH IT, AND TO STAY", "UP FOR TWO WEEKS."])

GOLD, GREEN, CROSS = "enamel#d3a53a", "enamel#3f7a5c", lambda field, *arms: [(0, 1, 0, 1, field)]+[q for m, w in arms for q in ((.36-w/2, .36+w/2, 0, 1, m), (0, 1, .5-w*.65, .5+w*.65, m))]
# The countries that built it, by twos: Austria, Belgium, Denmark, France, Germany, Ireland, then Italy, the Netherlands, Norway, Spain, Sweden, Switzerland.
TWELVE = [thirds(RED, WHITE, RED, upright=False), thirds("enamel#2b2d30", GOLD, RED), CROSS(RED, (WHITE, .14)), thirds(BLUE, WHITE, RED), thirds("enamel#2b2d30", RED, GOLD, upright=False), thirds(GREEN, WHITE, "enamel#cf7a35"),
          thirds(GREEN, WHITE, RED), thirds(RED, WHITE, BLUE, upright=False), CROSS(RED, (WHITE, .24), (BLUE, .12)), [(0, 1, 0, 1, RED), (0, 1, .27, .73, GOLD)], CROSS(BLUE, (GOLD, .16)), [(0, 1, 0, 1, RED), (.42, .58, .2, .8, WHITE), (.27, .73, .39, .61, WHITE)]]

@prop
def rocket_ariane():
    def extra(row):
        out = [p.move(0, .1, 0) for p in bell(.17, 1.05, 2.1, "enamel#6d6258", sides=28, light=10, n=8, hoops=5)]+[turned([(2.10, 2.60), (0, 2.62)][::-1], SOOT, 28, 10)]
        out += seams(2.7, [5.16, 25.76, 30.46], GREY, 36, .08, .02)+seams(2.7, [31.56, 34.0, 34.52], "enamel#54585c", 36, .07, .015)+seams(2.7, [45.56], GREY, 36, .04, .01)+ducts(2.7, 5.3, 30.2, [35, 215], .34, .20)
        # The tank wears its insulation in tiles, whose joints show.
        out += fine([band(2.7, 5.2+20.6*i/16, .05, "enamel#b4bcc0", .008, 36) for i in range(1, 16)]+[box((.045, 20.6/16, .012), (0, 5.2+20.6*(i+.5)/16, 2.704), "enamel#b4bcc0", bevel=0).turn(30*k+15*(i % 2)) for i in range(16) for k in range(12)]+[box((.045, 2.4, .012), (0, 32.8, 2.704), "enamel#9aa3a8", bevel=0).turn(30*k) for k in range(12)])
        out += fine([box((.04, 11.4, .03), (0, 40.2, 2.705), GREY, bevel=0).turn(b) for b in (0, 180)])
        far = row["round"][0][2]
        for s in (-1, 1):
            one = [p.move(0, .05, 0) for p in bell(.55, 1.42, 1.5, "enamel#4a4d50", sides=24, light=10, n=5, chamber=False)]+[turned([(1.72, 1.40), (.5, 1.42)][::-1], SOOT, 24, 10)]+seams(1.525, [3.36, 10.4, 19.6, 26.9], "enamel#6f664e", 32, .10, .02)+ducts(1.525, 3.6, 26.8, [90*s], .24, .14)
            one += [strut((-s*1.5, y, z), (-s*2.0, y+dy, z*.5), .09, STEEL) for y, z, dy in ((5.0, .6, .0), (5.0, -.6, 0), (26.0, 0, .0))]+[p for k, f in enumerate(TWELVE) for p in flag(1.525, (25.6 if k < 6 else 18.4)-(k % 6)//2*.74, 16 if k % 2 else -16, .80, .62, f)]
            # It stands on its boosters, as it did on the pad.
            one += [box((.5, 2.15, .5), (1.35*math.cos(a), .35, 1.35*math.sin(a)), "enamel#5c6468", bevel=.03, segments=1) for a in (.785, 2.356, 3.927, 5.498)]
            out += [p.move(s*far, 0, 0) for p in flat(one)]
        return out+[box((14., .5, 4.6), (0, -.75-.6, 0), "enamel#5c6468", bevel=.03, segments=1)]+[box((.6, .9, 4.2), (x, -1.75, 0), "enamel#4d5459", bevel=0) for x in (-6.4, -2.6, 2.6, 6.4)]
    return stood("ariane", extra, "ARIANE 5", ["EUROPE, 1996 TO 2023", "52.5 M HIGH, 780 TONNES", "TWELVE NATIONS BUILT IT TOGETHER.", "ON CHRISTMAS DAY 2021 IT SENT THE", "WEBB TELESCOPE ON ITS WAY SO WELL", "THAT THE FUEL SAVED GAVE YEARS MORE", "OF LOOKING."])

@prop
def rocket_falcon():
    def extra(row):
        ring = [(0, 0)]+[(1.28*math.sin(math.radians(45*k+22.5)), 1.28*math.cos(math.radians(45*k+22.5))) for k in range(8)]
        out = jets(ring, .12, .46, 1.0, 16, "enamel#4c4642", 7)+[turned([(1.83, .95), (0, .97)][::-1], SOOT, 32, 10)]+seams(1.83, [5.2, 10.8, 18.2, 26.0, 33.6, 41.56, 47.56, 55.36], GREY, 40, .045, .010)+seams(2.6, [57.16, 64.56], GREY, 44, .05, .012)
        out += ducts(1.83, 1.8, 41.4, [45], .28, .14, "enamel#b7b5ae")+fine([box((.035, 13.2, .025), (0, 61.0, 2.605), GREY, bevel=0).turn(b) for b in (0, 180)])
        for k in range(4):
            # A leg folded up against it, and one of the grids that steer it home.
            leg = [slab([(-.62, 1.0), (.62, 1.0), (.40, 6.2), (.12, 9.6), (-.12, 9.6), (-.40, 6.2)], .22, "enamel#3b3d40", bevel=.03, segments=1, plane="xy").move(0, 0, 1.93), box((.20, 7.2, .20), (0, 5.2, 2.08), "enamel#b7b5ae", bevel=.02, segments=1)]
            grid = [box((1.35, .12, 1.45), (0, 44.3, 2.75), "steel#8b7f72", bevel=0), box((.5, .5, .4), (0, 44.3, 1.95), "enamel#3b3d40", bevel=.02, segments=1)]+fine([box((1.3, .03, .03), (0, 44.375, 2.12+.18*i), "enamel#2b2a29", bevel=0) for i in range(8)]+[box((.03, .03, 1.4), (-.6+.17*i, 44.385, 2.75), "enamel#2b2a29", bevel=0) for i in range(8)])
            out += moved(leg, turn=90*k)+moved(grid, turn=90*k+45)
        out += [turned([(1.9, .9-1.2), (1.9, -.05), (1.5, -.05), (1.5, -.3), (1.9, -.3)], "enamel#5c6468", 32, 12, smooth=30)]+[box((.4, 1.75, .4), (1.72*math.sin(a), .0-.86, 1.72*math.cos(a)), "enamel#5c6468", bevel=.02, segments=1) for a in (.785, 2.356, 3.927, 5.498)]
        out += [box((.3, 1.2, .3), (1.70*math.sin(a), .45, 1.70*math.cos(a)), "enamel#5c6468", bevel=.02, segments=1) for a in (.785, 2.356, 3.927, 5.498)]
        return out+flag(1.83, 51.0, 0, 1.6, .9, STRIPES)
    return stood("falcon", extra, "FALCON 9", ["UNITED STATES, SINCE 2010", "70.0 M HIGH, 549 TONNES", "ITS FIRST STAGE COMES BACK. FOUR", "GRIDS STEER IT DOWN THROUGH THE AIR,", "ONE ENGINE STOPS IT, AND THE DARK", "LEGS FOLD OUT JUST BEFORE THE GROUND.", "THE SOOT IS FROM EARLIER FLIGHTS."])

def f1(level=1):
    """The engine of the first stage, its mouth at 0 and 5.8 m long: at 0 one of five overhead, at 2 one to walk round."""
    s, n = (16, 4) if level == 0 else (28, 8) if level == 1 else (36, 10); c = contour(.445, 1.62, 2.75, n, .62); skirt = [(1.88, 0), (1.80, .45), (1.70, .95)]; high = 1.0
    few = 7 if level == 0 else 10; wall, mouth = "enamel#837d74", "enamel#4a4138"
    out = [turned(skirt, "enamel#4e463f", s, few, thin=[skirt[0], skirt[2]]), turned([(r, y+high) for r, y in c]+[(.52, 3.95), (.60, 4.15), (.62, 4.75), (.66, 4.80), (.66, 5.0), (.42, 5.15), (.30, 5.45), (0, 5.45)], wall, s, few, thin=[(1.62, high), (1.1, 2.6), (.445, 3.75)]+([] if level == 0 else [(.62, 4.6), (.62, 5.05), (0, 5.45)]))]
    out += [turned([(r-.05, y) for r, y in reversed(skirt+[(r, y+high) for r, y in c[1:]])], mouth, s, few, thin=[(.42, 3.7), (1.07, 2.6), (1.83, 0)]), turned([(1.83, 0), (1.88, 0)], "enamel#4e463f", s, few), hoop(1.80, .16, 1.10, "steel#8f8a83", s, 6 if level else 4)]
    if level == 0: return out[:1]+out[1:3]+fine(out[3:])+coarse(turned([(1.62, .95), (1.92, 1.1), (1.62, 1.3)], "steel#8f8a83", 8, 8))
    out += fine([hoop(r+.02, .035, y+high, "steel#8f8a83", s, 5) for r, y in c[2:-1:2 if level == 1 else 1]])
    # The turbopump at its shoulder, the duct that feeds the turbine's smoke into the bell, and the pipes for oxygen and kerosene.
    out += [cyl((.98, 3.55, 0), (.98, 5.05, 0), .36, "steel#9ba0a3", sides=20), cyl((.98, 3.05, 0), (.98, 3.55, 0), .46, "steel#7e8386", sides=20), pipe([(.98, 3.1, 0), (1.62, 2.8, .25), (1.86, 1.9, .3), (1.80, 1.15, .3)], .17, "steel#8f8a83", 10, .35), pipe([(.98, 5.0, 0), (.98, 5.45, 0), (.35, 5.6, 0), (.2, 5.3, 0)], .16, "steel#aeb3b6", 10, .25)]
    out += [pipe([(.75, 4.4, .3*k), (.35, 4.4, .95*k), (-.3, 4.55, .72*k), (-.45, 4.9, .35*k)], .12, "steel#aeb3b6", 10, .25) for k in (-1, 1)]
    if level > 1:
        out += fine([box((.5, .42, .4), (-.75, 4.35, 0), "enamel#5a5f63", bevel=.03, segments=1), cyl((1.3, 3.9, .42), (1.3, 4.5, .42), .16, "steel#7e8386", sides=14), pipe([(1.3, 4.45, .42), (1.25, 4.8, .5), (.8, 4.85, .5)], .05, "steel#b98f5e", 8, .1), pipe([(-.7, 4.2, .2), (-.95, 3.2, .5), (-1.15, 2.2, .6), (-1.55, 1.2, .5)], .035, "steel#b98f5e", 8, .3), pipe([(-.7, 4.2, -.2), (-.9, 3.2, -.5), (-1.1, 2.3, -.7), (-1.5, 1.2, -.7)], .035, "steel#aeb3b6", 8, .3)])
        out += fine([cyl((.62*math.sin(math.tau*i/24), 4.80, .62*math.cos(math.tau*i/24)), (.62*math.sin(math.tau*i/24), 5.05, .62*math.cos(math.tau*i/24)), .022, "steel#cfd3d5", sides=6, bevel=0) for i in range(24)]+[box((.16, .5, .9), (0, 5.6, 0), "steel#7e8386", bevel=.03, segments=1), box((.9, .5, .16), (0, 5.62, 0), "steel#7e8386", bevel=.03, segments=1)])
        # The tubes that the bell is brazed from, through which the fuel runs before it burns.
        for k in range(40):
            a = math.tau*k/40; out += fine(_part([[(((r+d)*math.sin(a+w/r)), y+high, (r+d)*math.cos(a+w/r)) for (r, y), d, w in ((p, .008, -.016), (p, .008, .016), (q, .008, .016), (q, .008, -.016))] for p, q in zip(c[:-3:3], c[3::3])], "steel#a39d92"))
    return out

def saturn_first(level=0):
    """The engines, fairings and fins of the first stage, in the stage's own metres from the engines' mouths."""
    row = CRAFT["saturn"]; out = [turned([(4.95, 3.9), (0, 3.95)][::-1], "enamel#4a4641", 40, 14)]+[p.copy() for p in f1(level)]
    for k in range(4): out += [p.copy(4.62*math.sin(math.radians(45+90*k)), 0, 4.62*math.cos(math.radians(45+90*k))) for p in flat(f1(level))]
    for n, turn, far, lean, rows in row["round"]:
        one = hull(rows, 20, 8)
        for k in range(n): out += leaned([p.copy() for p in one], far, lean, turn+360*k/n-90)
    out += fins(row)+seams(5.03, [15.9, 30.4, 34.7], PALE, 40, .06, .012)
    # Its tunnel for cables is black where the panel behind it is. Every white panel has the country's letters, and over each hangs a flag.
    out += ducts(5.03, 12.6, 19.4, [11.5, 191.5], .50, .28, BLACK)+ducts(5.03, 19.4, 38.8, [11.5, 191.5], .50, .28)
    return out+flat([stacked("USA", 1.50, "enamel#b8452c", 5.03, 18.7, b, 1.36, 1.25) for b in (-22.5, 67.5, 157.5, 247.5)])+[p for b in (-20, 70, 160, 250) for p in flag(5.03, 32.9, b, 3.6, 2.0, STRIPES)]

def spindle(r, foot, belly, top, rows=((0, 0), (.45, .10), (.92, .24), (1., .40), (.80, .62), (.42, .84), (0, 1))):
    return turned([(r*w, foot+(top-foot)*t) for w, t in rows], WHITE, 10, 6, thin=[(0, foot), (r, belly), (0, top)])

def country(top): return flat([stacked("UNITED STATES", .80, "enamel#93402f", 5.03, top, b, 1.16, .85) for b in (23.5, 113.5, 203.5, 293.5)])

@prop
def rocket_saturn():
    row = CRAFT["saturn"]
    def extra():
        out = saturn_first(0)
        # Its hold-down arms, between the fins.
        for k in range(4): out += moved([box((1.0, 5.6, 1.3), (0, 1.0, 5.75), "enamel#5c6468", bevel=.05, segments=1), box((1.2, .7, 1.5), (0, 3.85, 5.3), "enamel#5c6468", bevel=.05, segments=1)], turn=90*k)
        out += seams(5.03, [42.75, 47.60], WHITE, 40, .12, .115)+seams(5.03, [62.6], PALE, 40, .06, .012)+country(62.7)+ducts(5.03, 49.7, 65.0, [31.6, 211.6], .40, .24)
        # Pods over the pipes that bring hydrogen out round the oxygen tank, and under them the small rockets that settle the fuel before the engines light.
        for k in range(4): out += [spindle(.38, 46.9, 49.2, 53.4).move(0, 0, 5.05).turn(45+90*k), turned([(.27, 42.9), (.27, 45.4), (.12, 46.0), (0, 46.3)], WHITE, 8, 6).move(0, 0, 5.22).turn(49+90*k)]+fine([box((.30, 2.6, .30), (0, 44.3, 5.08), WHITE, bevel=0).turn(49+90*k)])
        out += seams(3.30, [72.72, 74.96], BLACK, 40, .09, .03)+seams(3.30, [82.86, 85.66], GREY, 40, .04, .02)+ducts(3.30, 75.2, 81.4, [48], .34, .22)+[box((.8, 1.9, .7), (0, 74.0, 3.5), "enamel#34373b", bevel=.04, segments=1).turn(b) for b in (0, 180)]
        tilt = math.degrees(math.atan2(3.3-1.955, 8.5)); out += fine([box((.10, 8.5, .05), (0, 89.95, 2.63), GREY, bevel=0).turn(-tilt, X, (0, 89.95, 2.63)).turn(45+90*k) for k in range(4)])
        # The ship: radiators, the four clusters of small thrusters, and the tower that would have carried the crew away.
        out += [q for k in range(4) for q in wrapped([box((.9, 2.6, .04), (0, 0, .01), WHITE, bevel=0)], 1.955, 96.6, 90*k)]+[p for k in range(4) for p in moved([box((.34, .5, .24), (0, 98.0, 2.05), PALE, bevel=.03, segments=1)]+fine([turned([(.09, 0), (.03, .2)], SOOT, 6, 6).turn(b, Z).move(x, 98.0+y, 2.16) for x, y, b in ((.36, 0, 90), (-.36, 0, -90), (0, .45, 180), (0, -.45, 0))]), turn=45+90*k)]
        out += seams(1.955, [94.16, 98.86], GREY, 32, .05, .015)+lattice(.62, 101.7, .36, 105.0, 3, .045, PALE, 4, 45)+[turned([(.40, 105.0), (.33, 105.3), (.33, 109.5), (.20, 110.1), (.06, 110.6), (0, 110.64)], WHITE, 16, 8), turned([(.42, 101.85), (.66, 101.75)][::-1], WHITE, 16, 8)]
        out += [p for k in range(4) for p in moved(fine([turned([(.20, 0), (.09, .5), (.06, .7)], SOOT, 10, 5).turn(32, X).move(0, 104.9, .55), turned([(.08, .45), (.19, 0)], "enamel#1f1f21", 10, 5).turn(32, X).move(0, 104.9, .55)]), turn=45+90*k)]
        return out
    # Its fins and fairings come with the first stage.
    half, lift = row["half"], row["lift"]; z = -1.2-half
    return moved(hull(row["hull"], 40, 16, ribs=56, deep=.07)+flat(extra()), 0, lift, z)+plinth(half, z=z)+lectern("SATURN V", ["UNITED STATES, 1967 TO 1973", "110.6 M HIGH, 2 970 TONNES", "NINE TIMES IT SENT PEOPLE TO THE MOON.", "ITS FIVE ENGINES BURNT THIRTEEN TONNES", "A SECOND, AND OF ALL THIS HEIGHT ONLY", "THE GREY CONE NEAR THE TOP CAME HOME.", "WALK UNDER IT AND LOOK UP."], row["hull"]+row["tower"])

# ---- the winged ship, from the stations of model_sources/blender/shuttle.py

LINES = (HERE/"../blender/shuttle.py").read_text()
def _table(name): return ast.literal_eval(re.sub(r"#.*", "", re.search(r"^"+name+r" = (\[.*?^\])", LINES, re.S | re.M).group(1)))
FUSELAGE, WINGS, PODS = _table("_FUS"), _table("WING"), _table("POD"); INCH = .0254; XO = 236+37.24/INCH
def station(xo, yo, zo): return (yo*INCH, 3.414+(XO-xo)*INCH, 8.547+(zo-400)*INCH)
TILES, QUILT, CARBON = "enamel#2c2e31", "enamel#dcd9d2", "enamel#4b4d50"

def loft(rings, mat, smooth=40.):
    """A skin over rings of as many points each, facing away from their middles."""
    faces = [[a[i], a[i+1], b[i+1], b[i]] for a, b in zip(rings, rings[1:]) for i in range(len(a)-1)]; mid = lambda ps: sum((Vector(p) for p in ps), Vector((0, 0, 0)))/len(ps); score = 0.
    for a, b in zip(rings, rings[1:]):
        c = mid(a+b)
        for i in range(len(a)-1): f = [Vector(p) for p in (a[i], a[i+1], b[i+1], b[i])]; score += (f[2]-f[0]).cross(f[3]-f[1]).dot(mid(f)-c)
    return _part(faces if score > 0 else [f[::-1] for f in faces], mat, Y, smooth)

def _along(xo):
    for a, b in zip(FUSELAGE, FUSELAGE[1:]):
        if a[0] <= xo <= b[0]: t = (xo-a[0])/(b[0]-a[0]); return [p+(q-p)*t for p, q in zip(a, b)]
    return list(FUSELAGE[-1])

def body(xo, low, n):
    """Half a section of the hull, from the belly up to where its black tiles end, or from there over the back."""
    xo, zb, zt, w, zs, rc, nt, line = _along(xo); line = min(max(line, zb+2), zs-1) if line < 900 else zt
    if low: pts = [(0, zb), (w-rc*.9, zb), (w-rc*.3, zb+rc*.3), (w, zb+rc)]+[(w, max(line, zb+rc+.5))]
    else: pts = [(w, max(line, zb+rc+.5)), (w, zs)]+[(w*math.cos(math.radians(90*i/n))**(2/nt), zs+(zt-zs)*math.sin(math.radians(90*i/n))**(2/nt)) for i in range(1, n+1)]
    return xo, pts

def orbiter():
    out = []; near = [262, 270, 282, 300, 325, 350, 385, 420, 440, 460, 485, 510, 545, 582, 700, 850, 1000, 1150, 1307, 1340, 1400, 1460, 1528.3]; few = [262, 325, 440, 510, 582, 1307, 1400, 1528.3]
    for low, mat in ((True, TILES), (False, QUILT)):
        for s in (-1, 1):
            skin = lambda xs, n: loft([[station(x, s*y, z) for y, z in pts] for x, pts in (body(x, low, n) for x in xs)], mat)
            p = skin(near, 7); p.mid = skin(few, 3); p.mid.piece = p.piece; out.append(p)
    # The cap of carbon on its nose, and the flat of its tail.
    nose = lambda xs, n: loft([[station(x, w*math.cos(math.radians(360*i/n)), (zb+zt)/2+(zt-zb)/2*math.sin(math.radians(360*i/n))) for i in range(n+1)] for x, zb, zt, w, *_ in map(_along, xs)], CARBON)
    p = nose([236.2, 238, 241, 246, 254, 262.5], 18); p.mid = nose([236.2, 246, 262.5], 8); p.mid.piece = p.piece; out.append(p)
    rim = [(y, z) for low in (True, False) for y, z in body(1528.3, low, 7)[1]]; out.append(_part([[station(1528.3, y, z) for y, z in rim+[(-y, z) for y, z in reversed(rim)]]], TILES)); 
    if _normal_of(out[-1]).y > 0: bmesh.ops.reverse_faces(out[-1].bm, faces=out[-1].bm.faces)
    # Wings: white above but for the leading edge, black below.
    def wing(s, us, rows):
        thick = lambda u, um: 0. if u <= 0 or u >= 1 else math.sin(math.pi*min(u/um/2, .5) if u < um else math.pi*(.5+.5*(u-um)/(1-um)))**.75
        point = lambda st, u, up: station(st[1]+(st[2]-st[1])*u, s*st[0], st[5]+(st[6]-st[5])*u+st[3]*thick(u, st[4])*(.70 if up else -.30))
        flat_ = lambda us, up, mat: _side([[point(st, u, up) for u in us] for st in rows], mat, 1 if up else -1)
        return [flat_(us[:2], True, CARBON), flat_(us[1:], True, QUILT), flat_(us, False, TILES)]
    rows = [WINGS[i] for i in (0, 1, 2, 3, 4, 5, 6, 7, 9)]
    for s in (-1, 1):
        full, light = wing(s, [0, .06, .2, .4, .7, 1.], rows), wing(s, [0, .06, .45, 1.], [WINGS[i] for i in (0, 3, 5, 9)])
        for p, q in zip(full, light): p.mid = q; q.piece = p.piece; out.append(p)
        out += fine([strut(station(1387, s*115, 340-18), station(1387, s*455, 316), .02, TILES, 4), strut(station(1387, s*285, 330), station(1455, s*285, 312), .02, TILES, 4)])
    # The country's name and its flag on the port wing, laid on it as it curves.
    from mathutils.bvhtree import BVHTree
    top = BVHTree.FromBMesh(wing(-1, [0, .06, .2, .4, .7, 1.], rows)[1].bm)
    def laid(p, off):
        bmesh.ops.subdivide_edges(p.bm, edges=[e for e in p.bm.edges if e.calc_length() > .5], cuts=2, use_grid_fill=True); bmesh.ops.triangulate(p.bm, faces=p.bm.faces)
        for v in p.bm.verts:
            hit = top.ray_cast(Vector((v.co.x, v.co.y, 40)), Vector((0, 0, -1)))[0]
            if hit: v.co.z = hit.z+off
        return p
    out += [laid(letters("USA", 1.25, SOOT, -7.0, 12.9, 0, True, 1.), .02)]+[laid(_part([[(-8.1+2.2*x0, 11.3+1.2*y0, 0), (-8.1+2.2*x1_, 11.3+1.2*y0, 0), (-8.1+2.2*x1_, 11.3+1.2*y1_, 0), (-8.1+2.2*x0, 11.3+1.2*y1_, 0)]], m), .018+.006*k) for k, (x0, x1_, y0, y1_, m) in enumerate(STRIPES)]
    # The fin with its rudder, the two pods with their engines, the flap.
    half = lambda zo, u: (.105*(268.5+(108.47-268.5)*(zo-500)/315.72)/2)*(min(u/.6, 1)**.62 if u < .6 else max((1-u)/.4, 0))
    for s in (-1, 1):
        sheet_ = lambda us, zs, mat: _side([[station(1278+zo-500+u*(268.5+(108.47-268.5)*(zo-500)/315.72), s*half(zo, u), zo) for u in us] for zo in zs], mat, s, 0)
        out += [sheet_([0, .06], [496, 815.7], CARBON), sheet_([.06, .2, .4, .6], [496, 815.7], QUILT), sheet_([.6, 1.], [496, 815.7], QUILT)]
        # Black tiles frame the rudder, along its hinge, its ends and its trailing edge.
        at = lambda u, zo: station(1278+zo-500+u*(268.5+(108.47-268.5)*(zo-500)/315.72), s*(half(zo, u)+.8), zo)
        out += [_side([[at(a, zo), at(b, zo)] for zo in (y0, y1)], TILES, s, 0) for a, b, y0, y1 in ((.57, .64, 560, 806), (.64, .96, 560, 572), (.64, .96, 798, 806), (.95, 1., 560, 806))]
        for full in (True, False):
            pod = loft([[station(x, s*(100+hw*math.cos(math.radians(a))), zc+hh*math.sin(math.radians(a))) for a in range(-90, 271, 36 if full else 72)] for x, hw, hh, zc in (PODS[1:] if full else PODS[1::4]+PODS[-1:])], QUILT)
            if full: keep = pod
            else: keep.mid = pod; pod.piece = keep.piece
        out += [keep]+[p.turn(-16, X).move(*station(1590, s*92, 474)) for p in bell(.09, .55, .95, "enamel#5c5148", sides=16, light=7, n=4, chamber=False)]+[cyl(station(1561, s*100, 481), station(1540, s*100, 481), 1.05, TILES, sides=16, bevel=0)]
    for x, y, z, tilt in ((1445, 0, 443, 16), (1468.17, -53, 342.64, 10), (1468.17, 53, 342.64, 10)): out += [p.move(0, -4.05, 0).turn(-tilt, X).move(*station(x, y, z)) for p in bell(.16, 1.15, 2.95, "enamel#8a8178", sides=18, light=7, n=4, hoops=2)]
    out.append(box((6.6, 2.1, .36), station(1572, 0, 286), TILES, bevel=.05, segments=1))
    # Its country along both sides, read with the nose to the left on one and to the right on the other.
    for s in (-1, 1): out += [p.turn(90*s, Z).turn(90*s).move(s*2.605, 21.5, 7.75) for p in [letters("UNITED STATES", .78, SOOT, 0, -.39, 0, True, 1.)]]
    # Windows, the doors of its bay, and its flag. A ship on show has a name, but ours is not one that flew.
    for y, x, z, turn in ((13, 432, 452, 0), (39, 436, 445, 14), (62, 446, 430, 34)):
        for s in (-1, 1): p = box((.58, .50, .05), (0, 0, 0), "glass", bevel=0).turn(-40, X).turn(s*turn); out.append(p.move(*Vector(station(x, s*y, z))+Vector((0, .02, .06))))
    out += fine([strut(station(582, 0, 497), station(1307, 0, 502), .02, GREY, 4)]+[strut(station(x, s*70, 478), station(x, s*3, 497), .015, GREY, 4) for x in (640, 760, 880, 1000, 1120, 1240) for s in (-1, 1)]+[strut(station(x, s*99, 440), station(x, s*70, 478), .015, GREY, 4) for x in (640, 760, 880, 1000, 1120, 1240) for s in (-1, 1)]+[cyl(station(330+18*i, s*(30+4*i), 385+i*2.4), tuple(Vector(station(330+18*i, s*(30+4*i), 390+i*2.4))+Vector((0, .05, .16))), .10, TILES, sides=10, bevel=0) for i in range(3) for s in (-1, 1)])
    return out

def _normal_of(p): p.bm.normal_update(); return sum((f.normal*f.calc_area() for f in p.bm.faces), Vector((0, 0, 0)))
def _side(rings, mat, way, axis=2):
    """A sheet over rows of points that faces along +axis, or against it."""
    p = _part([[a[i], a[i+1], b[i+1], b[i]] for a, b in zip(rings, rings[1:]) for i in range(len(a)-1)], mat, Y, 40.)
    if _normal_of(p)[axis]*way < 0: bmesh.ops.reverse_faces(p.bm, faces=p.bm.faces)
    return p

@prop
def rocket_shuttle():
    half, lift = 13.5, 1.4; z = -1.2-half; out = hull(told("TANK"), 36, 12, ribs=72, deep=.06)
    out += seams(4.20, [13.2, 20.0, 27.0], "enamel#a8682f", 36, .08, .012)+seams(4.20, [36.75, 43.80], "enamel#cdb48a", 36, .22, .03)+[pipe([(-2.3, 16.0, 3.9), (-2.3, 37.0, 3.9), (-2.0, 38.2, 3.6)], .24, "enamel#c9a162", 10)]+fine([box((.10, 27, .30), (1.9, 26.6, 3.82), "enamel#a0622c", bevel=0)]+[box((.5, .16, .34), (-2.3, y, 3.75), "enamel#7d4a26", bevel=0) for y in (18, 22, 26, 30, 34)])
    out += [strut((s*1.0, 36.8, 4.05), (0, 36.6, 5.35), .11, GREY) for s in (-1, 1)]+[box((.7, .7, 1.2), (s*1.25, 12.9, 4.55), GREY, bevel=.04, segments=1) for s in (-1, 1)]+[strut((-3.0, 13.0, 3.0), (3.0, 13.0, 3.0), .16, GREY)]
    boost = hull(told("BOOSTER"), 26, 9)+seams(1.855, [8.2, 12.5, 20.6, 28.7], "enamel#4a4b4d", 26, .07, .02)+seams(1.855, [36.9], BLACK, 26, .45, .02)+seams(1.855, [40.2], "enamel#a9a69f", 26, .10, .02)+[turned([(2.69, .8), (0, .82)][::-1], SOOT, 24, 12)]+bell(.75, 1.85, 1.75, "enamel#3b3733", sides=20, light=7, n=4, chamber=False)
    for s in (-1, 1):
        out += [p.copy(s*6.36, 0, 0) for p in boost]+[p.move(s*6.36, 0, 0) for p in ducts(1.855, 4.6, 40.0, [90*s], .32, .16, "enamel#b7b5ae")]
        out += [strut((s*4.2, 40.4, 0), (s*4.6, 40.4, 0), .16, GREY)]+[strut((s*4.0, 12.6, dz), (s*4.7, 12.6, dz*.8), .09, GREY) for dz in (-.9, 0, .9)]
        # Four posts that a booster stands on, bolted down until it is lit.
        out += [box((.55, 1.75, .55), (s*6.36+2.25*math.cos(a), -.08, 2.25*math.sin(a)), "enamel#5c6468", bevel=.03, segments=1) for a in (.785, 2.356, 3.927, 5.498)]
    return moved(out+orbiter(), 0, lift, z-7.4)+plinth(half, z=z)+lectern("SPACE SHUTTLE", ["UNITED STATES, 1981 TO 2011", "56 M HIGH, 2 030 TONNES", "IT WENT UP AS A ROCKET AND CAME DOWN", "AS A GLIDER, 135 TIMES. IT CARRIED", "THE HUBBLE TELESCOPE AND MOST OF THE", "SPACE STATION. TWO CREWS OF SEVEN DID", "NOT COME HOME, AND ARE REMEMBERED."], told("TANK"))

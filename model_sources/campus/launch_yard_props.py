"""The rocket garden and the car park at Launch: what is shown there, each to its published size, and what
people sit at, drink from and find their way by.

    model_sources/campus/build.sh props launch_yard [name ...]

An exhibit stands on y = 0, the top of its plinth. LaunchShows.EXHIBITS says what its sign does.
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from launch_props import *
PROPS.clear()

STEEL, WHITE, BLACK, NICKEL, SOOT, CARBON = "court_steel", "yard_white", "yard_black", "yard_nickel", "yard_soot", "yard_carbon"

def skin(profile, mat, sides=40):
    """A body turned about +y, open at its ends."""
    return lathe(profile, mat, sides, Y)

def around(n, r, at=0.):
    """n places round a ring: (x, z, angle)."""
    return [(r*math.cos(TAU*k/n+at), r*math.sin(TAU*k/n+at), TAU*k/n+at) for k in range(n)]

def fin(root, tip, high, sweep_, thick, r, angle, mat):
    """A flat fin on a body of radius r, its trailing edge at the foot."""
    p = slab([(r-.03, 0), (r+root, .02), (r+root, tip), (r-.03, high)], thick, mat, .006, 1, "xy")
    return p.turn(-math.degrees(angle), Y)

def nozzle(exit_, throat, long, y0, ribs, mat=NICKEL, sides=36):
    """A bell from its exit at y0 up to its throat, its inside, and bands round it."""
    line = []
    for i in range(11):
        t = i/10; line.append((exit_-(exit_-throat)*(t**1.75*.62+t*.38), y0+long*t))
    out = [skin(line, mat, sides), skin([(r-.018, y) for r, y in reversed(line)], SOOT, sides), skin([(exit_-.018, y0), (exit_, y0)], mat, sides)]
    for t in ribs:
        i = min(9, int(t*10)); f = t*10-i; r = line[i][0]*(1-f)+line[i+1][0]*f
        out.append(ring((0, y0+long*t, 0), Y, r+.022, .035, .05, mat, sides))
    return out, line

def stand(r, high, mat="metal"):
    """What an engine rests on by the rim of its bell: a ring on four legs."""
    out = [ring((0, high-.04, 0), Y, r+.03, .08, .10, mat, 32)]
    for x, z, a in around(4, r-.02, TAU/8):
        out += [bar((x, .015, z), (x, high-.06, z), .045, mat, 10), b((.26, .02, .26), (x, .010, z), mat, .003)]
    return out

def pump(at, r, high, mat=NICKEL):
    """A turbopump: volutes one over the other on a shaft."""
    x, y, z = at; out = [skin([(0, y-high/2), (r*.55, y-high/2), (r*.62, y-high*.30), (r, y-high*.24), (r, y-high*.04), (r*.66, y), (r*.60, y+high*.12), (r*.92, y+high*.18), (r*.92, y+high*.36), (r*.4, y+high*.42), (r*.32, y+high/2), (0, y+high/2)], mat, 22).move(x, 0, z)]
    for k in (-.14, .27): out.append(ring((x, y+high*k, z), Y, r*1.06, high*.05, r*.12, STEEL, 22))
    return out

@prop
def yard_f1():
    """An F-1: 5.6 m from the exit of its bell to its gimbal, 3.5 m across the exit."""
    h = .55; out = stand(1.77, h); bell, line = nozzle(1.77, .46, 3.85, h, (.04, .16, .28, .42, .50, .62, .74, .86)); out += bell
    y = h+3.85
    out += [skin([(.46, y), (.50, y+.14), (.60, y+.34), (.62, y+.98), (.74, y+1.0), (.74, y+1.14), (.62, y+1.16), (.60, y+1.34), (.30, y+1.42), (.28, y+1.62), (0, y+1.62)], NICKEL, 32), b((.5, .16, .5), (0, y+1.68, 0), STEEL, .02)]
    # The turbine's exhaust goes round the bell in a duct that narrows, and in through its wall.
    n = 28; rings = []
    for k in range(n+1):
        a = TAU*.94*k/n+.35; big = .30-.19*k/n; r = 1.30+big*.55; c = Vector((r*math.cos(a), h+1.92, r*math.sin(a))); u = Vector((math.cos(a), 0, math.sin(a)))
        rings.append([c+u*(big*math.cos(TAU*j/10))+Y*(big*math.sin(TAU*j/10)) for j in range(10)])
    out.append(loft(rings, NICKEL))
    out += pump((.98, y+.48, .30), .42, 1.55)
    out += [sweep(bend([(.98, y-.25, .30), (.98, h+2.75, .46), (1.28, h+2.0, .56)], .3, 5), .20, NICKEL)]
    # Two feeds of oxygen into the dome, two of fuel into the ring under it, and the lines that swing with it.
    for s in (-1, 1):
        out += [sweep(bend([(.92, y+.95, .30+s*.22), (.80, y+1.42, s*.62), (.22, y+1.48, s*.42)], .22, 5), .115, STEEL), sweep(bend([(.95, y+.20, .30+s*.30), (.62, y+.30, s*.86), (.10, y+1.02, s*.74)], .25, 5), .095, STEEL)]
        out += [bar((s*.20, y+1.15, -.66), (s*.86, y+.30, -.94), .055, STEEL, 12), bar((s*.52, y+.72, -.80), (s*.86, y+.30, -.94), .080, "metal", 12)]
    out += [skin([(0, 0), (.16, .02), (.19, .12), (.19, .50), (.16, .60), (0, .62)], "metal", 20).move(-.72, y+.10, .34), sweep(bend([(-.72, y+.72, .34), (-.60, y+1.10, .30), (-.30, y+1.36, .20)], .12, 4), .035, STEEL)]
    return out, {"reach": .7, "rays": 32}

@prop
def yard_j2():
    """A J-2: 3.4 m tall, 2.0 m across the exit."""
    h = .50; out = stand(1.0, h); bell, line = nozzle(1.0, .19, 2.4, h, (.03, .20, .38, .55, .72)); out += bell; y = h+2.4
    out += [skin([(.19, y), (.24, y+.12), (.25, y+.42), (.33, y+.44), (.33, y+.56), (.25, y+.60), (.14, y+.72), (.12, y+.86), (0, y+.86)], NICKEL, 26), b((.30, .10, .30), (0, y+.90, 0), STEEL, .012)]
    out += pump((.55, y+.18, .10), .21, .86)+pump((-.52, y+.12, -.08), .25, .62)
    out += [sweep(bend([(.55, y-.25, .10), (.60, h+1.42, .16), (.16, h+1.18, .62), (-.52, h+1.42, .20), (-.52, y-.18, -.08)], .28, 5), .11, NICKEL)]
    out += [sweep(bend([(.55, y+.52, .10), (.42, y+.72, .06), (.10, y+.70, .02)], .10, 4), .065, STEEL), sweep(bend([(-.52, y+.40, -.08), (-.42, y+.52, -.05), (-.24, y+.50, -.02)], .08, 4), .06, STEEL)]
    out += [lathe([(r, v) for r, v in [(.26*math.cos(a), .26*math.sin(a)) for a in [math.pi*(k/10-.5) for k in range(11)]]], STEEL, 22).move(.02, y+.16, -.62), b((.42, .34, .16), (.10, y+.16, .50), "metal", .02), sweep(bend([(.20, y-.02, .50), (.40, h+1.7, .42), (.44, h+1.5, .36)], .1, 4), .018, BLACK)]
    for s in (-1, 1): out.append(bar((s*.24, y+.50, .20), (s*.62, y-.10, .52), .035, STEEL, 10))
    return out, {"reach": .5, "rays": 32}

@prop
def yard_rs25():
    """An RS-25: 4.3 m tall, 2.3 m across the exit, wrapped at the top in its two preburners and pumps."""
    h = .50; out = stand(1.15, h); bell, line = nozzle(1.15, .14, 2.95, h, (.03, .10, .18, .26, .34, .42, .50, .58, .66)); out += bell; y = h+2.95
    # Coolant pipes run down outside of the bands to the ring at the exit.
    for k in range(3):
        a = TAU*k/3+.4; c, s = math.cos(a), math.sin(a); out.append(sweep(bend([(.42*c, y-.35, .42*s), (.80*c, h+1.9, .80*s), (1.19*c, h+.7, 1.19*s), (1.20*c, h+.12, 1.20*s)], .3, 4), .045, NICKEL))
    out += [skin([(.14, y), (.24, y+.10), (.27, y+.40), (.34, y+.44), (.52, y+.56), (.56, y+.80), (.44, y+.98), (.20, y+1.05), (.18, y+1.22), (0, y+1.22)], NICKEL, 28), b((.34, .10, .34), (0, y+1.27, 0), STEEL, .012)]
    for s in (-1, 1):
        out += pump((s*.62, y+.34, .06*s), .23, 1.05); out.append(lathe([(0, 0), (.15, .03), (.18, .12), (.18, .26), (0, .34)], NICKEL, 20).move(s*.62, y+.84, .06*s))
        out += [sweep(bend([(s*.62, y-.20, .06), (s*.60, y-.42, .34), (s*.10, y-.30, .52), (s*.04, y+.30, .46)], .14, 4), .075, NICKEL), sweep(bend([(s*.62, y+1.0, -.05), (s*.40, y+1.22, -.32), (s*.08, y+.94, -.40)], .12, 4), .07, STEEL)]
        out += pump((s*.34, y+.52, -.56), .15, .50)
    out += [b((.46, .52, .22), (0, y+.18, .66), WHITE, .02)]+[sweep(bend([(-.12+.12*k, y-.06, .66), (-.14+.14*k, y-.36, .56), (-.2+.2*k, h+2.1, .62)], .08, 3), .012, BLACK) for k in range(3)]
    return out, {"reach": .5, "rays": 32}

@prop
def yard_merlin():
    """A Merlin 1D, 0.92 m across the exit."""
    h = .42; out = stand(.46, h); bell, line = nozzle(.46, .12, .92, h, (.03,), SOOT, 32); out += bell; y = h+.92
    out += [skin([(.12, y), (.17, y+.10), (.185, y+.36), (.24, y+.38), (.24, y+.47), (.17, y+.50), (.09, y+.56), (.08, y+.68), (0, y+.68)], NICKEL, 26), b((.2, .06, .2), (0, y+.71, 0), STEEL, .008)]
    out += pump((.36, y+.20, .04), .135, .62)
    out += [sweep(bend([(.36, y-.10, .04), (.37, h+.62, .06), (.50, h+.30, .10), (.52, h+.06, .11)], .12, 4), .062, SOOT), skin([(.062, h+.02), (.075, h+.02), (.075, h+.10), (.062, h+.10)], NICKEL, 16).move(.52, 0, .11)]
    out += [sweep(bend([(.36, y+.48, .04), (.24, y+.62, .03), (.04, y+.56, .01)], .06, 4), .042, STEEL), sweep(bend([(.30, y+.05, .12), (.10, y+.02, .28), (-.10, y+.24, .22), (-.10, y+.42, .18)], .08, 4), .034, STEEL), sweep(bend([(.32, y+.0, -.06), (.05, y-.08, -.26), (-.16, y+.20, -.20), (-.14, y+.42, -.14)], .08, 4), .030, NICKEL)]
    for s in (-1, 1): out += [bar((-.10, y+.44, s*.18), (-.36, y-.10, s*.24), .022, STEEL, 10), bar((-.22, y+.19, s*.21), (-.36, y-.10, s*.24), .034, "metal", 10)]
    return out+[b((.20, .24, .10), (-.05, y+.24, .29), "metal", .012)], {"reach": .4, "rays": 32}

@prop
def yard_raptor():
    """A Raptor 3, 1.3 m across the exit: what earlier ones had hung outside is cast into its walls."""
    h = .45; out = stand(.65, h); bell, line = nozzle(.65, .12, 1.72, h, (.03,), NICKEL, 36); out += bell; y = h+1.72
    out += [skin([(.12, y), (.19, y+.12), (.21, y+.42), (.30, y+.46), (.33, y+.62), (.30, y+.92), (.20, y+1.02), (.17, y+1.22), (.24, y+1.26), (.24, y+1.36), (0, y+1.38)], NICKEL, 30)]
    for s, high in ((-1, 1.02), (1, .86)):
        out += pump((s*.34, y+.40, .03), .165, high); out += [sweep(bend([(s*.34, y+.40+high/2, .03), (s*.30, y+.62+high/2, .02), (s*.10, y+1.12, 0)], .08, 4), .075, NICKEL), sweep(bend([(s*.34, y-.10, .03), (s*.30, y-.26, .16), (s*.12, y-.05, .24), (s*.06, y+.30, .22)], .09, 4), .055, NICKEL)]
    for s in (-1, 1): out.append(bar((s*.16, y+.55, -.26), (s*.42, y-.12, -.36), .030, STEEL, 10))
    return out, {"reach": .4, "rays": 32}

def truss(at, foot, head, y0, y1, bays, r, mat):
    """Three legs that lean together, braced."""
    out = []; legs = [((foot*math.cos(a), foot*math.sin(a)), (head*math.cos(a), head*math.sin(a))) for a in [TAU*k/3+at for k in range(3)]]
    def on(k, t): (x0, z0), (x1, z1) = legs[k % 3]; return Vector((x0+(x1-x0)*t, y0+(y1-y0)*t, z0+(z1-z0)*t))
    for k in range(3):
        out.append(bar(on(k, 0), on(k, 1), r, mat, 8))
        for i in range(bays): out += [bar(on(k, i/bays), on(k+1, (i+1)/bays), r*.55, mat, 5), bar(on(k, (i+1)/bays), on(k+1, (i+1)/bays), r*.55, mat, 5)]
    return out

@prop
def yard_redstone():
    """A Mercury-Redstone, 25.4 m: the Redstone's 1.78 m tank, the capsule and its escape tower."""
    r = .89; top = 17.5; out = []
    out += [skin([(0, .45), (r-.03, .45), (r-.02, .34), (r, .34), (r, 2.6), (r+.012, 2.6), (r+.012, 2.72), (r, 2.72), (r, 13.2)], WHITE, 44), skin([(r, 13.2), (r+.012, 13.2), (r+.012, 13.32), (r, 13.32), (r, 15.9)], BLACK, 44), skin([(r, 15.9), (r, top-.45), (r+.05, top-.10), (.94, top)], WHITE, 44)]
    for y in (5.4, 8.6, 11.4): out.append(ring((0, y, 0), Y, r+.008, .05, .02, WHITE, 44))
    # Four fins with rudders at their tips, and vanes in the jet.
    for k in range(4):
        a = TAU*k/4+TAU/8
        out += [fin(1.02, 1.05, 2.45, 0, .10, r, a, WHITE), slab([(r+1.04, .02), (r+1.36, .06), (r+1.30, .74), (r+1.04, .92)], .07, BLACK, .006, 1, "xy").turn(-math.degrees(a), Y)]
        out += [slab([(.16, .12), (.52, .12), (.52, .48), (.16, .48)], .05, CARBON, .004, 1, "xy").turn(-math.degrees(a), Y)]
    out += [skin([(.62, .02), (.60, .30), (.50, .46)], SOOT, 32), skin([(.48, .46), (.58, .30), (.605, .02), (.62, .02)], SOOT, 32)]
    out += [b((.14, 12.2, .07), (0, 8.9, r+.012), WHITE, .01, Y), b((.10, 11.4, .06), (0, 8.4, -r-.012), WHITE, .01, Y)]
    name = "UNITED STATES"
    for s in (-1, 1):
        for i, c in enumerate(name):
            if c != " ": out.append(text(c, .46, .01, "pad_red", (0, 12.35-.62*i, r+.004), fine=1).turn(s*90+20, Y))
    # The capsule: shingled cone, the parachutes' neck and the antenna under the tower.
    out += [skin([(.945, top), (.945, top+.10), (.41, top+1.72)], CARBON, 40), skin([(.41, top+1.72), (.40, top+2.42), (.36, top+2.44), (.36, top+2.86), (0, top+2.88)], BLACK, 32)]
    for k in range(6): t = (k+1)/7; out.append(ring((0, top+.10+1.62*t, 0), Y, .945-.535*t+.006, .012, .01, STEEL, 40))
    out += [b((.36, .30, .02), (0, top+.92, .70), "van_glass", .006).turn(-18, X, (0, top+.92, .70)), b((.62, .66, .02), (.0, top+.70, -.76), STEEL, .01).turn(18, X, (0, top+.70, -.76))]
    out += truss(.5, .36, .17, top+2.88, top+5.95, 5, .030, "yard_orange")
    y = top+5.95
    for x, z, a in around(3, .10, 1.1): out.append(lathe([(.055, -.34), (.05, -.30), (.03, -.10), (.04, 0), (0, 0)], "yard_orange", 12).turn(16, Z).turn(-math.degrees(a), Y).move(x*1.3, y+.12, z*1.3))
    out += [skin([(0, y+.05), (.17, y+.05), (.19, y+.10), (.19, y+1.42), (.10, y+1.52), (.05, y+1.56), (.045, y+1.92), (0, y+1.96)], "yard_orange", 24)]
    return out, {"reach": .9, "rays": 24}

@prop
def yard_falcon1():
    """A Falcon 1, 21.3 m: one engine under a 1.68 m tank, and a second stage inside its shroud."""
    r = .84; out = [skin([(.70, .30), (r-.02, .30), (r, .36), (r, 11.6)], WHITE, 44), skin([(r, 11.6), (r+.014, 11.62), (r+.014, 13.4), (r, 13.42)], CARBON, 44), skin([(r, 13.42), (r, 17.3), (.78, 17.6), (.76, 19.6), (.70, 20.2), (.56, 20.7), (.34, 21.08), (.12, 21.27), (0, 21.3)], WHITE, 44), skin([(0, .62), (.70, .50), (.70, .30)], SOOT, 36)]
    for y in (1.5, 4.9, 5.05, 9.8, 15.5, 17.32): out.append(ring((0, y, 0), Y, r+.006, .035, .012, STEEL, 44))
    out += nozzle(.42, .10, .74, .04, (.05,), SOOT, 28)[0]+[b((.16, 12.2, .08), (r+.02, 6.6, 0), WHITE, .012, Y), b((.08, 3.0, .05), (-r-.01, 15.4, 0), WHITE, .008, Y)]
    # The clamps that held it down until its engine was up to thrust.
    for x, z, a in around(4, r+.16, TAU/8): out += [b((.34, .60, .26), (0, 0, 0), "metal", .02).turn(-math.degrees(a), Y).move(x, .30, z)]
    out += [b((.010, 4.2, .010), (0, 19.0, .76), STEEL, 0)]
    return out, {"reach": .9, "rays": 24}

@prop
def yard_electron():
    """An Electron, 18 m and 1.2 m across: carbon fibre, nine small engines."""
    r = .60; out = [skin([(.50, .34), (r-.012, .34), (r, .38), (r, 11.6)], CARBON, 40), skin([(r, 11.6), (r+.010, 11.62), (r+.010, 12.5), (r, 12.52), (r, 15.4), (.60, 16.0), (.55, 16.7), (.44, 17.3), (.27, 17.75), (.10, 17.97), (0, 18.0)], CARBON, 40), skin([(0, .60), (.50, .52), (.50, .34)], BLACK, 32)]
    for y in (1.3, 6.2, 11.62, 12.5, 15.4): out.append(ring((0, y, 0), Y, r+.012, .03, .016, STEEL, 40))
    for x, z, a in [(0, 0, 0)]+around(8, .37): out += [p.move(x, 0, z) for p in (skin([(.125, .06), (.10, .24), (.035, .42), (.06, .52)], NICKEL, 14), skin([(.03, .42), (.09, .24), (.118, .06), (.125, .06)], SOOT, 14))]
    out += [b((.10, 10.2, .05), (0, 6.3, r+.01), CARBON, .008, Y), b((.10, 10.2, .05), (0, 6.3, -r-.01), CARBON, .008, Y), b((.008, 2.5, .010), (r, 16.7-.9, 0), STEEL, 0)]
    for x, z, a in around(4, r+.12, TAU/8): out.append(b((.26, .56, .20), (0, 0, 0), "metal", .016).turn(-math.degrees(a), Y).move(x, .28, z))
    return out, {"reach": .8, "rays": 24}

@prop
def yard_goddard():
    """Robert Goddard's rocket of March 1926 in the frame it left from: the motor at the top, its tanks behind the flame."""
    out = []; pipe = "metal"
    # The frame, a tent of pipes braced by two rungs.
    for s in (-1, 1):
        for z in (-.72, .72): out.append(bar((s*.70, 0, z), (s*.16, 2.05, z*.18), .021, pipe, 10))
        out += [bar((s*.52, .70, -.54), (s*.52, .70, .54), .015, pipe, 8), bar((s*.16, 2.05, -.13), (s*.16, 2.05, .13), .015, pipe, 8)]
    for z in (-.54, .54): out.append(bar((-.52, .70, z), (.52, .70, z), .015, pipe, 8))
    # Two feed pipes carry the motor well over the tanks.
    out += [lathe([(.055, 2.98), (.050, 3.02), (.018, 3.14), (.040, 3.20), (.042, 3.36), (.012, 3.42), (0, 3.42)][::1], "yard_nickel", 20)]
    for s in (-1, 1): out += [sweep(bend([(0, 3.44, 0) if s < 0 else (.03, 3.34, 0), (s*.17, 3.42 if s < 0 else 3.30, 0), (s*.17, 1.30, 0), (s*.05, 1.18, 0)], .05, 4), .008, STEEL), bar((s*.17, 2.55, 0), (s*.02, 3.10, 0), .005, STEEL, 6)]
    out += [lathe([(0, 1.62), (.10, 1.46), (.062, 1.46), (.062, 1.10), (0, 1.08)], STEEL, 24), lathe([(0, 1.02), (.060, 1.0), (.062, .98), (.062, .52), (.05, .47), (0, .46)], "yard_nickel", 24), bar((0, 1.10, 0), (0, 1.0, 0), .012, STEEL, 8), bar((-.17, 1.32, 0), (.17, 1.32, 0), .006, STEEL, 6), bar((.055, .50, 0), (.055, 1.5, 0), .006, STEEL, 6)]
    return out, {"reach": .3}

@prop
def yard_sivb():
    """An S-IVB stage, 17.8 m by 6.6 m, on its side along x in two saddles, its engine toward -x."""
    r = 3.30; up = 3.95; L = 17.8; x0 = -L/2; parts = []
    # Turned upright from its engine's exit, then laid down.
    parts += nozzle(1.0, .19, 2.0, 0, (.03, .24, .44, .64), NICKEL, 32)[0]
    parts += [skin([(.19, 2.0), (.25, 2.12), (.26, 2.5), (.34, 2.6), (.2, 2.9), (0, 2.95)], NICKEL, 22)]+pump((.55, 2.2, .1), .21, .8)+pump((-.52, 2.1, -.08), .25, .6)
    parts += [skin([(.35, 2.9), (1.1, 3.05), (2.35, 3.7), (3.02, 4.2)], "yard_foil", 48), skin([(3.02, 4.2), (3.12, 4.0), (r, 4.0), (r, 6.2)], WHITE, 52), skin([(r, 6.2), (r, 7.6)], BLACK, 52), skin([(r, 7.6), (r, 14.6)], WHITE, 52), skin([(r, 14.6), (r, 16.2)], BLACK, 52), skin([(r, 16.2), (r, L-.08), (r-.05, L), (r-.16, L), (r-.16, 16.4)], WHITE, 52), skin([(r-.16, 16.4), (2.6, 17.0), (1.5, 17.45), (0, 17.6)], "yard_foil", 48)]
    for y in (4.05, 6.2, 7.6, 14.6, 16.2, L-.15): parts.append(ring((0, y, 0), Y, r+.03, .10, .04, WHITE, 52))
    for n, y0, y1 in ((30, 4.12, 6.12), (30, 16.28, L-.22)):
        for x, z, a in around(n, r+.018): parts.append(b((.045, y1-y0, .03), (0, 0, 0), WHITE, 0, Y).turn(-math.degrees(a), Y).move(x, (y0+y1)/2, z))
    # Two pods of small thrusters, a tunnel for cables and a pipe for hydrogen.
    for s in (-1, 1): parts += [loft([oval(4.4, .02, .02, 0, s*(r+.02), 14), oval(4.9, .36, .28, 0, s*(r+.05), 14), oval(6.0, .40, .30, 0, s*(r+.05), 14), oval(6.9, .02, .02, 0, s*(r+.02), 14)], WHITE)]
    parts += [b((.34, 11.2, .16), (1.4, 10.6, 2.99), WHITE, .02, Y).turn(0, Y), sweep(bend([(-1.2, 7.0, 3.05), (-1.2, 6.5, 3.30), (-1.2, 4.6, 3.30), (-1.0, 3.6, 2.5)], .3, 5), .12, STEEL)]
    out = [p.turn(-90, Z).move(x0, up, 0) for p in parts]
    # Its saddles.
    for x in (-3.4, 6.6):
        rim = [(-(r+.10)*math.cos(a), up-(r+.10)*math.sin(a)) for a in [math.radians(28+124*k/14) for k in range(15)]]
        out += [slab([(-2.7, .0), (2.7, .0)]+[(-px, py) for px, py in rim], .16, "metal", .01, 1, "zy").move(x=x), b((.62, .12, 5.6), (x, .06, 0), "metal", .012), sweep([(x, py, -px) for px, py in rim], [(-.22, -.03), (.22, -.03), (.22, .03), (-.22, .03)], "court_rubber")]
        for z in (-2.0, -.9, .9, 2.0): out.append(b((.44, .9, .06), (x, .55, z), "metal", .008, Y))
    return out, {"reach": 1.2, "rays": 24}

@prop
def yard_capsule():
    """An Apollo command module, 3.91 m across and 3.23 m tall, on the ring it was carried on. Its hatch is toward +z."""
    y = .42; R = 1.956; out = [ring((0, .20, 0), Y, 1.62, .16, .12, "metal", 40)]
    for x, z, a in around(6, 1.52): out += [b((.16, .40, .16), (x, .20, z), "metal", .01, Y)]
    shield = [(0, y)]
    for k in range(1, 9): rr = 1.76*k/8; shield.append((rr, y+4.69-math.sqrt(4.69**2-rr*rr)))
    out += [skin(shield+[(1.90, y+.42), (R, y+.56), (1.93, y+.68)], "yard_char", 48)]
    cone = lambda h: R-(h-.62)*math.tan(math.radians(32.5))
    out += [skin([(1.93, y+.68)]+[(cone(h), y+h) for h in (.9, 1.4, 1.9, 2.3)], "yard_foil", 48), skin([(cone(2.3), y+2.3), (cone(2.86), y+2.86), (.42, y+2.92), (.42, y+3.18), (.36, y+3.23), (0, y+3.23)], "yard_char", 40)]
    for h in (.72, 1.5, 2.3): out.append(ring((0, y+h, 0), Y, cone(h)+.008, .02, .012, STEEL, 48))
    # Laid on the slope: the hatch with its window, two windows that look forward and two at the sides, thrusters.
    def on(part, a, h, lift=.01): d = cone(h)+lift; return part.turn(-32.5, X).move(0, y+h, d).turn(a, Y)
    out += [on(slab(rounded(.80, .82, .12, 4), .035, "yard_foil", .008, 1, "xy"), 0, 1.42), on(slab(rounded(.72, .74, .10, 4), .045, "yard_char", .004, 1, "xy"), 0, 1.42), on(cyl((0, .10, .02), (0, .10, .035), .12, "van_glass", sides=20), 0, 1.42), on(b((.05, .26, .05), (.27, -.06, .04), STEEL, .008), 0, 1.42)]
    for a in (-38, 38): out += [on(slab(rounded(.34, .30, .06, 3), .03, STEEL, .004, 1, "xy"), a, 1.62), on(slab(rounded(.27, .23, .05, 3), .034, "van_glass", 0, 1, "xy"), a, 1.62)]
    for a in (-74, 74): out += [on(slab(rounded(.32, .32, .05, 3), .03, STEEL, .004, 1, "xy"), a, 1.30), on(slab(rounded(.25, .25, .04, 3), .034, "van_glass", 0, 1, "xy"), a, 1.30)]
    for a, h in ((110, .95), (124, .95), (180, .95), (180, 1.22), (236, .95), (250, .95), (172, 2.5), (188, 2.5)): out += [on(cyl((0, 0, 0), (0, 0, .02), .07, STEEL, sides=16), a, h), on(cyl((0, 0, .015), (0, 0, .024), .05, SOOT, sides=16, bevel=0), a, h)]
    return out, {"reach": .6, "rays": 32}

@prop
def yard_plaque():
    """What an exhibit's sign is set in: a raked panel on one post, read from +z. The middle of its face is .98 m up."""
    out = [b((.26, .012, .20), (0, .006, -.05), STEEL, .002), b((.09, .86, .05), (0, .44, -.05), "metal", .006, Y)]
    return out+[p.turn(-52, X, (0, .98, 0)) for p in (b((.70, .44, .022), (0, .98, -.014), "court_frame", .006, X), b((.24, .16, .03), (0, .95, -.038), "metal", .005))]+screws([(x, .012, z) for x in (-.10, .10) for z in (-.12, .02)], Y, .009, STEEL, 6)

@prop
def yard_table():
    """A picnic table of boards with its two seats on one frame, 1.9 m long, along x."""
    wood = "court_oak"; out = []
    for i in range(5): out.append(b((1.90, .040, .138), (0, .745, -.292+.146*i), wood, .006, X))
    for s in (-1, 1):
        for i in range(2): out.append(b((1.90, .040, .138), (0, .445, s*(.62+.146*i)), wood, .006, X))
    for x in (-.66, .66):
        out += [b((.05, .05, 1.62), (x, .400, 0), "metal", .006, Z), b((.05, .05, .74), (x, .700, 0), "metal", .006, Z)]
        for s in (-1, 1): out += [bar((x, .02, s*.60), (x, .70, s*.22), .026, "metal", 10), b((.09, .02, .12), (x, .01, s*.60), "metal", .003)]
    out.append(bar((-.66, .40, 0), (.66, .40, 0), .020, "metal", 10))
    return out

@prop
def yard_fountain():
    """A place to drink and to fill a bottle: a stone column with a steel bowl at two heights, used from +z."""
    out = [b((.34, .96, .34), (0, .48, -.05), "court_wall", .016, Y), b((.60, .10, .40), (0, .92, .06), STEEL, .03), b((.30, .74, .30), (.44, .37, -.03), "court_wall", .014, Y), b((.50, .09, .36), (.44, .72, .08), STEEL, .028)]
    for x, y in ((0, .972), (.44, .767)):
        out += [lathe([(.13, 0), (.12, -.004), (.05, -.012), (0, -.012)], "metal", 24).move(x, y+.002, .10), sweep(bend([(x-.12, y, -.02), (x-.12, y+.07, -.02), (x-.06, y+.09, .03)], .03, 4), .009, STEEL), cyl((x+.12, y, .18), (x+.12, y+.012, .18), .018, "brass", sides=14)]
    out += [b((.12, .46, .10), (-.05, 1.19, -.14), STEEL, .012, Y), sweep(bend([(-.05, 1.36, -.10), (-.05, 1.36, .02), (-.05, 1.31, .04)], .03, 4), .011, STEEL), b((.62, .012, .30), (.12, .006, .30), "court_grating", .003)]
    return out

@prop
def yard_sign():
    """A sign beside a way: a dark enamel panel, 1.7 m by .62, between two posts, its middle 2.35 m up. Read from both sides."""
    out = [b((1.70, .62, .045), (0, 2.35, 0), "court_frame", .008, X)]
    for s in (-1, 1): out += [b((1.64, .56, .003), (0, 2.35, s*.0235), "suit_dark", 0, X), b((.07, 2.70, .07), (s*.885, 1.35, 0), "metal", .006, Y), b((.22, .016, .22), (s*.885, .008, 0), STEEL, .003)]
    return out+[b((1.64, .022, .004), (0, 2.13, s*.024), "trim", 0, X) for s in (-1, 1)]

@prop
def yard_stop():
    """The flag of a bus stop, on a post, read along x from both sides."""
    out = [bar((0, 0, 0), (0, 2.75, 0), .030, "metal", 14), cyl((0, 0, 0), (0, .02, 0), .10, STEEL, sides=18), b((.024, .44, .44), (0, 2.50, .27), "pad_blue", .006)]
    for s in (-1, 1): out += [text("BUS", .11, 0., "suit_shell", (0, 0, .0125), fine=2).turn(s*90, Y).move(0, 2.55, .27), b((.002, .035, .30), (s*.0128, 2.40, .27), "suit_shell", 0)]
    return out

if __name__ == "__main__": main()

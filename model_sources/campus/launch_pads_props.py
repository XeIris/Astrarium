"""What people use round a launch pad: the crew's cabin, stairs, pipes on their racks, the shower, lights and signs.

    model_sources/campus/build.sh props launch_pads [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from launch_props import *
PROPS.clear()

STEEL, YEL, BLK = "court_steel", "pad_yellow", "ctrl_black"

def corrugated(long, high, at, turn=0., mat="pad_skin", pitch=.24, deep=.032):
    """A sheet folded into ribs that run up it, seen from +z."""
    n = round(long/pitch); w = long/n; line = []
    for i in range(n):
        x = -long/2+w*i
        line += [(x, 0), (x+w*.36, 0), (x+w*.50, deep), (x+w*.86, deep)]
    line.append((long/2, 0)); bm = bmesh.new()
    lo = [bm.verts.new((x, 0, z)) for x, z in line]; hi = [bm.verts.new((x, high, z)) for x, z in line]
    for i in range(len(line)-1): bm.faces.new((lo[i], lo[i+1], hi[i+1], hi[i]))
    return Part(bm, mat, Y, 20.).turn(turn).move(*at)

def flange(at, way, r, mat=STEEL):
    """Two plates bolted face to face round a pipe."""
    a, w = Vector(at), Vector(way).normalized()
    return [cyl(a+w*(s*.022-.016), a+w*(s*.022+.016), r, mat, sides=16, bevel=.003) for s in (-1, 1)]

@prop
def pad_cabin():
    """The pad crew's cabin on its skids, 6 m by 2.5, its door and window toward +z, a step up to it."""
    L, H, D, y0 = 6., 2.45, 2.44, .22; out = []; skin = "pad_skin"
    for z in (-.8, .8): out += [b((5.7, .16, .16), (0, .11, z), "metal", .008, X)]
    for x in (-2.7, -.9, .9, 2.7): out.append(b((.12, .10, 2.1), (x, .16, 0), "metal", .004))
    # Corner posts, sills and heads, with the sheets let in between them.
    for x in (-L/2+.05, L/2-.05):
        for z in (-D/2+.05, D/2-.05): out.append(b((.10, H, .10), (x, y0+H/2, z), skin, .010, Y))
    for y in (y0+.06, y0+H-.06):
        for z in (-D/2+.05, D/2-.05): out.append(b((L-.2, .12, .10), (0, y, z), skin, .008, X))
        for x in (-L/2+.05, L/2-.05): out.append(b((.10, .12, D-.2), (x, y, 0), skin, .008, Z))
    out += [corrugated(L-.2, H-.24, (0, y0+.12, -D/2+.04), 180.), corrugated(D-.2, H-.24, (-L/2+.04, y0+.12, 0), -90.), corrugated(D-.2, H-.24, (L/2-.04, y0+.12, 0), 90.)]
    # The front in three pieces round a door and a window.
    zf = D/2-.04
    for x0, x1, a, c in ((-2.9, -1.62, 0, H-.24), (-.62, .30, 0, H-.24), (.30, 2.30, 0, .92), (.30, 2.30, 1.98, H-.24), (2.30, 2.9, 0, H-.24), (-1.62, -.62, 2.02, H-.24)):
        if c-a > .05: out.append(corrugated(x1-x0, c-a, ((x0+x1)/2, y0+.12+a, zf)))
    out += [b((.98, 2.02, .045), (-1.12, y0+1.12, zf+.004), "pad_blue", .006, Y), b((.42, .52, .010), (-1.12, y0+1.62, zf+.030), "van_glass", .002), b((.03, .16, .05), (-.74, y0+1.06, zf+.055), STEEL, .006)]
    for y in (.45, 1.15, 1.85): out.append(cyl((-1.62, y0+y-.05, zf+.03), (-1.62, y0+y+.05, zf+.03), .012, STEEL, sides=10))
    for s in (-1, 1): out.append(b((.05, 2.10, .09), (-1.12+s*.52, y0+1.14, zf+.01), "metal", .004, Y))
    out.append(b((1.09, .05, .09), (-1.12, y0+2.18, zf+.01), "metal", .004, X))
    # A sliding window in a frame, a blind half down behind it and a mug on the sill.
    m, w, h, y = 1.30, 1.96, 1.02, y0+1.57
    out += [b((w-.06, h-.06, .008), (m, y, zf-.02), "van_glass", 0), b((w, .05, .08), (m, y+h/2, zf+.004), "suit_shell", .004, X), b((w+.10, .045, .13), (m, y-h/2, zf+.02), "suit_shell", .004, X)]
    for x in (-w/2, 0, w/2): out.append(b((.045, h, .07), (m+x, y, zf+.004), "suit_shell", .004, Y))
    for k in range(9): out.append(b((w*.46, .004, .022), (m-w*.245, y+h/2-.06-.042*k, zf+.004), "suit_cloth", 0, X).turn(24, X, (0, y+h/2-.06-.042*k, zf+.004)))
    out += [lathe([(0, 0), (.036, 0), (.038, .088), (.033, .088), (.032, .01), (0, .01)], "pad_red", 14).move(m+.62, y-h/2+.022, zf+.045)]
    # Roof: a shallow tray with a gutter, the air conditioner, a lamp over the door and its cable.
    out += [b((L+.10, .06, D+.10), (0, y0+H+.03, 0), "metal", .010, X), b((L-.2, .02, D-.2), (0, y0+H+.065, 0), skin, .004, X), b((1.5, .025, .55), (-1.12, y0+H+.02, D/2+.26), "metal", .005, X)]
    for x in (-1.82, -.42): out.append(bar((x, y0+H-.28, D/2-.02), (x, y0+H+.0, D/2+.46), .012, STEEL, 8))
    out += [b((.78, .56, .30), (L/2-.62, y0+1.95, -D/2-.17), "suit_case", .014), lathe([(.20, 0), (.215, 0), (.215, .012), (.20, .012)], BLK, 24).turn(-90, X).move(L/2-.70, y0+1.95, -D/2-.33), b((.62, .03, .34), (L/2-.62, y0+1.65, -D/2-.17), STEEL, .003)]
    out += [b((.26, .09, .09), (-1.12, y0+2.31, zf+.09), "metal", .012), b((.22, .010, .06), (-1.12, y0+2.262, zf+.09), "lamp", 0)]
    out += [sweep(bend([(-1.85, .5, zf+.045), (-1.85, y0+2.31, zf+.045), (-1.27, y0+2.31, zf+.045)], .06, 4), .011, STEEL), b((.24, .34, .12), (-1.85, .95, zf+.08), "suit_case", .010)]
    # The step, with a mat of grating and a rail.
    out += [b((1.10, .035, .80), (-1.12, .185, D/2+.44), "pad_tread", .003, X), b((1.10, .06, .02), (-1.12, .155, D/2+.84), YEL, .003, X), b((1.10, .06, .02), (-1.12, .155, D/2+.05), "metal", .003, X)]
    for x in (-1.64, -.60): out.append(b((.04, .17, .74), (x, .085, D/2+.44), "metal", .004))
    out.append(sweep(bend([(-1.70, .02, D/2+.80), (-1.70, 1.16, D/2+.80), (-1.70, 1.16, D/2+.06)], .08, 4), .021, YEL))
    # What is by the door: hooks with a helmet, a boot scraper, the name.
    for k in range(3): out.append(sweep(bend([(-.50+.2*k, 1.92, zf+.03), (-.50+.2*k, 1.88, zf+.08), (-.50+.2*k, 1.93, zf+.10)], .015, 3), .005, STEEL))
    hat = lathe([(.135, 0), (.128, .05), (.10, .105), (.05, .135), (0, .142)], "suit_shell", 18).turn(74, X).move(-.30, 1.80, zf+.06); brim = lathe([(.128, 0), (.158, -.006), (.158, .002), (.13, .008)], "suit_shell", 18).turn(74, X).move(-.30, 1.80, zf+.06)
    out += [hat, brim, b((1.30, .24, .012), (1.30, y0+2.30, zf+.045), "court_frame", .003, X), text("PAD CREW", .11, 0., "suit_shell", (1.30, y0+2.247, zf+.0525))]
    return out, {"reach": .7}

@prop
def pad_stair():
    """One storey of a stair tower, 2.9 m: two flights back to back between four columns. It runs along x."""
    H, L, W, run = 2.9, 5.2, 2.5, 3.0; out = []
    for x in (-L/2, L/2):
        for z in (-W/2, W/2): out.append(b((.16, H, .16), (x, H/2, z), "site_grey", 0, Y))
    for z in (-W/2, W/2): out += [b((L, .20, .10), (0, H-.10, z), "site_grey", 0, X)]
    for x in (-L/2, L/2): out.append(b((.10, .20, W), (x, H-.10 if x < 0 else H/2-.10, 0), "site_grey", 0, Z))
    out += [bar((-L/2, .1, -W/2), (L/2, H-.2, -W/2), .035, "site_grey", 6)]
    def flight(z, x0, x1, y0, y1):
        n = 8; two = []
        for s in (-1, 1):
            a, c = Vector((x0, y0-.06, z+s*.54)), Vector((x1, y1-.06, z+s*.54)); two.append(sweep([a, c], [(-.02, -.11), (.02, -.11), (.02, .11), (-.02, .11)], "site_grey"))
            two += [bar(a+Vector((0, 1.06, 0)), c+Vector((0, 1.06, 0)), .024, YEL, 6), bar(a+Vector((0, .58, 0)), c+Vector((0, .58, 0)), .016, YEL, 6)]
            for t in (0, .5, 1): p = a.lerp(c, t); two.append(bar(p, p+Vector((0, 1.06, 0)), .022, YEL, 6))
        for i in range(n):
            t = (i+.5)/n; two.append(b((.27, .035, 1.04), (x0+(x1-x0)*t, y0+(y1-y0)*(i+1)/(n+1), z), "pad_tread", 0, Z))
        return two
    out += flight(.62, -run/2, run/2, 0, H/2)+flight(-.62, run/2, -run/2, H/2, H)
    # The landings, each with its rail and toe board.
    for x, y in ((run/2+.55, H/2), (-run/2-.55, H)):
        out.append(b((1.1, .04, W-.1), (x, y-.02, 0), "pad_tread", 0, X)); e = x+math.copysign(.52, x)
        for h, r in ((1.06, .024), (.58, .016)): out.append(sweep([(x-math.copysign(.5, x), y+h, -W/2+.06), (e, y+h, -W/2+.06), (e, y+h, W/2-.06), (x-math.copysign(.5, x), y+h, W/2-.06)], hexed(r), YEL))
        for z in (-W/2+.06, 0, W/2-.06): out.append(bar((e, y, z), (e, y+1.06, z), .022, YEL, 6))
        out.append(b((.012, .12, W-.12), (e, y+.06, 0), YEL, 0))
    return out, {"reach": .5, "rays": 24}

@prop
def pad_rack():
    """6 m of what feeds a pad, on two concrete sleepers: liquid oxygen in its jacket, kerosene, two gases and a cable tray. Along x."""
    out = []
    for x in (-1.9, 1.9):
        out += [b((.42, .30, 2.3), (x, .15, 0), "site_concrete", .02), b((.10, .10, 2.1), (x, .36, 0), "metal", .004)]
        for z in (-.95, .95): out.append(b((.10, .62, .10), (x, .70, z), "metal", .004, Y))
        out.append(b((.10, .08, 2.1), (x, 1.03, 0), "metal", .004))
        for z, r in ((-.55, .235), (.05, .13), (.42, .07), (.66, .07)): out.append(ring((x, .41+r, z), (1, 0, 0), r+.014, .07, .02, STEEL, 16))
    for z, r, m in ((-.55, .235, "pad_jacket"), (.05, .13, "site_yellow"), (.42, .07, STEEL), (.66, .07, "pad_blue")): out.append(cyl((-3, .41+r, z), (3, .41+r, z), r, m, sides=20 if r > .1 else 12, bevel=0))
    # Bands on the jacket, and the flanges where two lengths meet.
    for k in range(6): out.append(ring((-2.5+k, .645, -.55), (1, 0, 0), .241, .035, .01, STEEL, 20))
    out += flange((-2.9, .645, -.55), X, .33)+flange((-2.9, .54, .05), X, .205)
    for z in (.42, .66): out += flange((.6, .48, z), X, .115)
    # The tray over them, its lid off for a length, and what lies in it.
    for z in (-.32, .32): out.append(b((6, .10, .012), (0, 1.12, z-.45), "metal", 0, X))
    out.append(b((3.6, .010, .66), (-1.2, 1.172, -.45), STEEL, 0, X))
    for k in range(9): out.append(b((.03, .012, .64), (.75+.27*k, 1.078, -.45), STEEL, 0))
    for k, r in enumerate((.026, .020, .030, .016, .022)): out.append(sweep([(.5, 1.085+r, -.70+.115*k), (1.6, 1.085+r, -.68+.115*k), (3., 1.085+r, -.71+.115*k)], r, BLK if k % 2 else "pad_blue"))
    return out, {"reach": .6, "rays": 32}

@prop
def pad_valves():
    """A skid where a line is opened and shut: two handwheels, a relief stack and a panel of gauges toward +z."""
    out = [b((2.4, .14, .14), (0, .07, z), YEL, .008, X) for z in (-.5, .5)]+[b((.12, .12, 1.0), (x, .08, 0), YEL, .006) for x in (-1.1, 0, 1.1)]
    out += [cyl((-1.25, .55, -.15), (1.25, .55, -.15), .11, "pad_jacket", sides=18, bevel=0)]
    for x in (-.62, .30):
        out += flange((x-.20, .55, -.15), X, .185)+flange((x+.20, .55, -.15), X, .185)
        out += [lathe([(0, -.16), (.12, -.13), (.155, 0), (.12, .13), (.06, .17), (.05, .30), (.075, .31), (.075, .35), (.03, .36), (.022, .62), (0, .62)], "pad_blue", 18).move(x, .55, -.15)]
        out += [lathe([(.15, -.012), (.164, 0), (.15, .012), (.136, 0), (.15, -.012)], "pad_red", 24).move(x, 1.14, -.15)]+[b((.29, .012, .022), (x, 1.14, -.15), "pad_red", 0).turn(60*k, Y, (x, 0, -.15)) for k in range(3)]
    for x in (-1.0, .92): out.append(b((.10, .32, .20), (x, .30, -.15), "metal", .006))
    out += [sweep(bend([(.92, .60, -.15), (.92, 2.35, -.15), (.92, 2.35, -.45)], .12, 5), .035, STEEL)]
    out += [b((.86, .62, .10), (-.20, 1.20, .42), "suit_case", .010), b((.80, .56, .004), (-.20, 1.20, .472), "suit_shell", 0)]
    for x in (-.55, .15): out.append(b((.05, .95, .05), (x, .50, .42), "metal", .004, Y))
    for i in range(6):
        x, y = -.46+.26*(i % 3), 1.33-.25*(i//3)
        out += [cyl((x, y, .474), (x, y, .500), .082, STEEL, sides=20, bevel=.004), cyl((x, y, .500), (x, y, .502), .072, "suit_shell", sides=20, bevel=0), b((.006, .062, .002), (x, y+.012, .504), "pad_red", 0).turn(-40+31*i, Z, (x, y, 0)), b((.05, .010, .002), (x, y-.105, .476), BLK, 0)]
    out += [sweep(bend([(-.72+.12*k, .60, -.10), (-.72+.12*k, .80, .10), (-.46+.12*k, .86, .36), (-.46+.12*k, .92, .40)], .05, 3), .006, STEEL) for k in range(4)]
    return out, {"reach": .4}

@prop
def pad_shower():
    """A safety shower over a drained plate, with a basin for the eyes and its green sign."""
    g = "pad_green"; out = [b((1.0, .05, 1.0), (0, .025, 0), "court_grating", .006), b((1.06, .06, 1.06), (0, .012, 0), "metal", .004)]
    out += [sweep(bend([(0, .05, -.38), (0, 2.28, -.38), (0, 2.28, .02)], .10, 5), .030, g), cyl((0, 2.28, .02), (0, 2.20, .02), .024, g, sides=12), lathe([(.02, 2.20), (.11, 2.135), (.125, 2.125), (.115, 2.120), (0, 2.122)], STEEL, 24).move(z=.02), cyl((0, .05, -.38), (0, .075, -.38), .11, g, sides=18)]
    # The pull, a triangle on a rod, and the paddle for the basin.
    out += [bar((0, 2.30, -.17), (.26, 2.26, -.17), .008, STEEL), bar((.26, 2.26, -.17), (.26, 1.72, -.17), .006, STEEL, 6), sweep([(.26, 1.72, -.17), (.19, 1.60, -.17), (.33, 1.60, -.17)], .006, STEEL, closed=True)]
    out += [bar((0, .98, -.38), (0, .98, -.14), .020, g, 10), lathe([(.0, .93), (.05, .93), (.16, 1.0), (.17, 1.035), (.155, 1.035), (.05, .955), (0, .955)], STEEL, 24).move(z=-.02)]
    for s in (-1, 1): out += [sweep(bend([(s*.03, .96, -.10), (s*.075, 1.02, -.06), (s*.05, 1.075, -.02)], .02, 3), .007, STEEL), cyl((s*.05, 1.07, -.02), (s*.05, 1.10, -.02), .022, YEL, end=.018, sides=12)]
    out += [b((.14, .10, .006), (.24, 1.0, .06), g, .002).turn(20, X, (0, 1, .06)), bar((.10, .96, -.02), (.24, .98, .05), .006, STEEL, 6)]
    out += [b((.34, .44, .008), (0, 1.66, -.335), g, .003), b((.05, .22, .002), (0, 1.70, -.330), "suit_shell", 0), b((.22, .05, .002), (0, 1.70, -.330), "suit_shell", 0), text("SHOWER", .036, 0., "suit_shell", (0, 1.495, -.3295))]
    for k in range(6): out.append(b((.024, .012, .060), (0, .20+.10*k, -.38), "suit_shell", 0))
    return out[:-6]

@prop
def pad_bottles():
    """Ten nitrogen bottles in a frame, piped to one valve."""
    out = [b((1.9, .08, .74), (0, .05, 0), YEL, .008, X)]
    for x in (-.92, .92):
        for z in (-.33, .33): out.append(b((.05, 1.70, .05), (x, .90, z), YEL, .005, Y))
    for y in (.62, 1.30):
        for z in (-.35, .35): out.append(b((1.88, .05, .012), (0, y, z), YEL, .003, X))
    for i in range(5):
        for z in (-.16, .16):
            x = -.70+.35*i
            out += [lathe([(0, 0), (.10, 0), (.115, .02), (.115, 1.36), (.095, 1.45), (.040, 1.51), (.040, 1.56), (0, 1.56)], "suit_dark" if z < 0 else "pad_blue", 16).move(x, .09, z), cyl((x, 1.64, z), (x, 1.72, z), .018, "brass", sides=8), sweep(bend([(x, 1.70, z), (x+.05, 1.80, z*.5), (x, 1.86, 0)], .04, 3), .005, STEEL)]
    out += [bar((-.80, 1.86, 0), (.95, 1.86, 0), .018, STEEL, 8), b((.10, .10, .08), (.98, 1.86, 0), "brass", .010), lathe([(.045, -.006), (.052, 0), (.045, .006)], "pad_red", 16).move(.98, 1.94, 0), b((1.94, .02, .80), (0, 2.02, 0), "metal", .004, X)]
    for x in (-.92, .92): out.append(b((.04, .28, .04), (x, 1.88, 0), YEL, .003))
    return out+[b((.50, .30, .004), (-.2, 1.0, .362), "suit_shell", .002), text("NITROGEN", .055, 0., "pad_blue", (-.2, .975, .365))]

@prop
def pad_mast():
    """A windsock's mast, 7 m, on a hinge so that it can be let down, a hoop at its head for the sock."""
    out = [b((.42, .02, .42), (0, .01, 0), STEEL, .003), cyl((0, .02, 0), (0, 4.0, 0), .055, "suit_shell", sides=14, bevel=0), cyl((0, 4.0, 0), (0, 6.95, 0), .042, "suit_shell", end=.034, sides=12, bevel=0), ring((0, 4.0, 0), (0, 1, 0), .064, .10, .02, STEEL, 14)]
    for s in (-1, 1): out.append(b((.012, .42, .16), (s*.066, .22, 0), "metal", .003, Y))
    out += [bar((-.08, .30, 0), (.08, .30, 0), .012, STEEL)]+screws([(x, .02, z) for x in (-.16, .16) for z in (-.16, .16)], Y, .014, STEEL, 6)
    for k in (1, 3, 5): out.append(ring((0, 1.0*k, 0), (0, 1, 0), .0565 if k < 4 else .0430, .5, .003, "pad_red", 14))
    return out+[cyl((0, 6.95, 0), (0, 7.05, 0), .020, STEEL, sides=10), ring((0, 6.72, 0), (0, 1, 0), .050, .03, .016, STEEL, 12)]

@prop
def pad_windsock():
    """The sock, which begins at the mast and reaches out along +x (flutter.gdshader)."""
    bm = bmesh.new(); n, m = 16, 14; rows = []
    for i in range(n+1):
        x = .06+2.3*i/n; r = .30-.17*i/n
        rows.append([bm.verts.new((x, r*math.cos(TAU*k/m), r*math.sin(TAU*k/m))) for k in range(m)])
    for lo, hi in zip(rows, rows[1:]):
        for k in range(m): bm.faces.new((lo[k], lo[(k+1) % m], hi[(k+1) % m], hi[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return [Part(bm, "pad_sock", X, 80.)], {"floor": False}

@prop
def pad_anchor():
    """A tie-down let into the deck: a cast ring in a dished plate, level with the slab."""
    return [lathe([(.21, 0), (.21, .010), (.19, .012), (.155, .012), (.13, -.004), (0, -.004)], "court_cast", 24), sweep([(.085*math.cos(TAU*i/16), .012+.004*math.sin(TAU*i/16), .085*math.sin(TAU*i/16)) for i in range(16)], .014, STEEL, closed=True), b((.24, .012, .05), (0, .006, 0), "court_cast", .003)]+screws([(.175*math.cos(TAU*(i+.5)/6), .012, .175*math.sin(TAU*(i+.5)/6)) for i in range(6)], Y, .012, STEEL, 6)

@prop
def pad_ramp():
    """0.9 m of cable ramp, yellow lids on black rubber, along x."""
    out = [slab([(-.25, 0), (.25, 0), (.25, .008), (.12, .050), (-.12, .050), (-.25, .008)][::1], .895, "court_rubber", .003, 1, "zy")]
    out += [b((.86, .008, .22), (0, .052, 0), YEL, .003, X)]
    for s in (-1, 1):
        for k in range(5): out.append(b((.012, .006, .10), (-.36+.18*k, .034, s*.185), "court_rubber", 0).turn(s*18.5, X, (0, .034, s*.185)))
    return out

@prop
def pad_drum():
    """A drum of cable on its side of plywood, a metre and a bit across."""
    out = []; r = .58
    for z in (-.36, .36): out += [lathe([(.07, -.018), (r, -.018), (r, .018), (.07, .018)], "pad_ply", 36, X).turn(90, X).move(0, r, z), ring((0, r, z+math.copysign(.022, z)), (0, 0, 1), .15, .008, .09, STEEL, 20)]
    for k in range(9): out.append(lathe([(.38, -.036), (.41, -.028), (.42, 0), (.41, .028), (.38, .036)], BLK, 30).turn(90, X).move(0, r, -.30+.075*k))
    out += [bar((0, r, -.44), (0, r, .44), .045, STEEL, 12), sweep(bend([(.42, r, .1), (.44, .25, .14), (.62, .03, .2), (1.3, .03, .5)], .15, 5), .030, BLK)]
    for s in (-1, 1): out.append(slab([(s*.40, 0), (s*.62, 0), (s*.44, .14)][::1 if s > 0 else -1], .70, "pad_ply", .004, 1, "xy"))
    return out

@prop
def pad_board():
    """The board that names a pad: a dark enamel panel 2.6 m by 1.3 on two posts, read from +z."""
    out = [b((2.6, 1.3, .05), (0, 1.55, 0), "court_frame", .010, X), b((2.50, 1.20, .004), (0, 1.55, .026), "suit_dark", 0, X), b((2.50, .035, .004), (0, 1.83, .0285), "trim", 0, X)]
    for x in (-.95, .95): out += [b((.09, 2.15, .09), (x, 1.075, -.072), "metal", .006, Y), b((.30, .018, .30), (x, .009, -.072), STEEL, .003)]+screws([(x+a, .018, c-.072) for a in (-.11, .11) for c in (-.11, .11)], Y, .012, STEEL, 6)
    return out+[b((2.66, .05, .14), (0, 2.22, -.01), "metal", .008, X), b((2.3, .012, .05), (0, 2.192, .035), "lamp", 0, X)]

@prop
def pad_light():
    """A floodlight mast beyond the barrier, 21 m: a tapered pole, a ladder, two rows of heads turned toward +z."""
    out = [b((1.4, .9, 1.4), (0, .45, 0), "site_concrete", .03), cyl((0, .9, 0), (0, 21, 0), .26, "site_steel", end=.14, sides=16, bevel=0), cyl((0, .9, 0), (0, .95, 0), .42, STEEL, sides=20)]
    for s in (-1, 1): out.append(b((.03, 19, .03), (s*.20, 11, -.34), STEEL, 0, Y))
    for k in range(48): out.append(b((.40, .022, .022), (0, 1.9+.39*k, -.34), STEEL, 0))
    for y in (4, 9, 14, 19): out.append(b((.44, .05, .30), (0, y, -.20), STEEL, 0))
    out += [b((2.6, .06, 1.1), (0, 19.4, -.1), "pad_tread", 0, X)]+[sweep([(-1.28, 19.4+h, .43), (-1.28, 19.4+h, -.63), (1.28, 19.4+h, -.63), (1.28, 19.4+h, .43)], hexed(.022), YEL) for h in (.55, 1.05)]
    for y in (20.0, 20.8):
        out.append(b((3.3, .10, .10), (0, y, .22), STEEL, 0, X))
        for x in (-1.4, -.7, 0, .7, 1.4): out += [p.turn(26, X).move(x, y, .42) for p in (b((.52, .44, .18), (0, 0, 0), "metal", .02), b((.46, .38, .006), (0, 0, .093), "lamp", 0))]
    return out, {"reach": .5, "rays": 24}

@prop
def pad_steps():
    """Steps on wheels to a platform 2 m up, for work at arm's length above the deck."""
    out = []; n = 7
    for s in (-1, 1):
        x = s*.42
        out += [bar((x, .12, .95), (x, 2.0, -.35), .024, YEL, 8), bar((x, .12, -1.0), (x, 2.0, -.95), .024, YEL, 8), bar((x, .12, .95), (x, .12, -1.0), .024, YEL, 8), bar((x, 2.0, -.35), (x, 2.0, -1.0), .024, YEL, 8), bar((x, .12, .2), (x, 1.2, .2), .018, YEL, 6)]
        out += [sweep(bend([(x, 1.0, 1.0), (x, 3.0, -.38), (x, 3.0, -1.0), (x, 2.0, -1.0)], .10, 4), .020, YEL), bar((x, 2.5, -.36), (x, 2.5, -1.0), .014, YEL, 6)]
        for z in (.85, -.92): out += [cyl((x+s*.03, .10, z), (x+s*.08, .10, z), .10, "court_rubber", sides=16, bevel=.008), cyl((x+s*.02, .10, z), (x+s*.09, .10, z), .03, STEEL, sides=10)]
    for i in range(n): t = (i+1)/(n+1); out.append(b((.82, .03, .20), (0, .12+1.88*t, .95-1.30*t), "pad_tread", 0, X))
    out += [b((.84, .03, .64), (0, 2.0, -.67), "pad_tread", 0, X), b((.84, .10, .012), (0, 2.06, -.99), YEL, 0, X), bar((-.42, 3.0, -1.0), (.42, 3.0, -1.0), .020, YEL, 8), b((.62, .20, .30), (0, 2.12, -.76), "pad_red", .012), bar((-.18, 2.24, -.76), (.18, 2.24, -.76), .012, STEEL, 8)]
    return out

@prop
def pad_cone():
    """A traffic cone, .72 m."""
    return [b((.42, .035, .42), (0, .018, 0), "court_rubber", .010), lathe([(.155, .035), (.150, .055), (.035, .70), (.030, .715), (0, .715)], "trim", 20), ring((0, .40, 0), (0, 1, 0), .096, .13, .006, "suit_shell", 20).move(0, 0, 0)]

if __name__ == "__main__": main()

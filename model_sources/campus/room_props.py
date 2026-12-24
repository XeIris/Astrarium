"""What stands in the planning room and on its terrace. A part faces +z unless its text says otherwise,
and a piece that hangs on a wall or a ceiling has its origin there."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *

SHEET = 1024.
## Where each picture lies on room.py's printed sheet, in its pixels: a millimetre each, very nearly.
CELLS = {"site": (0, 0, 1200, 820), "lander": (1216, 0, 560, 820), "transfer": (1216, 836, 560, 820), "stars": (0, 836, 760, 760),
    "plan": (776, 836, 424, 600), "desk": (792, 1672, 640, 366), "surface": (0, 1612, 776, 366), "note": (1792, 0, 215, 304), "list": (1792, 320, 215, 304), "graph": (1792, 640, 215, 304),
    "notice": (1792, 960, 240, 150), "sign": (1448, 1672, 580, 92), "case": (1448, 1780, 200, 120), "plate": (1664, 1780, 160, 100), "stand": (1792, 1126, 240, 240),
    **{"number%d" % k: (1448+60*k, 1916, 60, 60) for k in range(4)}}

class Picture(Part):
    """A rectangle cut from the sheet, which stays on it however the part is moved or turned."""
    def __init__(self, bm, mat, corner):
        self.corner = corner; super().__init__(bm, mat); self.piece = .5
    def _axes(self):
        self.bm.verts.ensure_lookup_table(); a, b, _, d = [v.co for v in self.bm.verts]; return d, (b-a).normalized(), (d-a).normalized()
    @property
    def grain(self): return self._axes()[1]
    @grain.setter
    def grain(self, _): pass
    @property
    def shift(self): at, right, up = self._axes(); return self.corner[0]-at.dot(right), 1.-self.corner[1]-at.dot(up)

def sheet(cell, at, right=X, up=Y, mat="room_print", crop=None):
    """A picture from the sheet at its own size, its middle at `at`. `crop` is (x, y, w, h) within it, m."""
    cx, cy, w, h = [v/SHEET for v in CELLS[cell]]
    if crop: cx, cy, w, h = cx+crop[0], cy+crop[1], crop[2], crop[3]
    at, right, up = Vector(at), Vector(right).normalized(), Vector(up).normalized(); bm = bmesh.new()
    bm.faces.new([bm.verts.new(at+right*(w*.5*a)+up*(h*.5*b)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    return Picture(bm, mat, (cx, cy))

def bit(size, at=(0, 0, 0), mat="room_dark", bevel=.0015, grain=None):
    return box(size, at, mat, bevel, 1, grain)

def pin(a, b, r, mat="room_steel", sides=6):
    """A small bolt or pin from a to b with square ends: a tenth of what cyl() spends on one."""
    a, b = Vector(a), Vector(b); p = lathe([(0, 0), (r, 0), (r, (b-a).length), (0, (b-a).length)], mat, sides)
    bmesh.ops.rotate(p.bm, verts=p.bm.verts, cent=(0, 0, 0), matrix=Vector((0, 1, 0)).rotation_difference((b-a).normalized()).to_matrix()); return p.move(*a)

def few(parts, **to):
    """Draw parts of one finish with another that looks the same at their size: each finish is a draw call."""
    for p in parts: p.mat = to.get(p.mat, p.mat)
    return parts

def ring(r):
    """Six sides, for piping and wire."""
    return [(r*math.cos(math.tau*i/6), r*math.sin(math.tau*i/6)) for i in range(6)]

def flat_bar(w, h, e=.003):
    return [(-w/2+e, -h/2), (w/2-e, -h/2), (w/2, -h/2+e), (w/2, h/2-e), (w/2-e, h/2), (-w/2+e, h/2), (-w/2, h/2-e), (-w/2, -h/2+e)]

def round_rect(w, d, r, y, steps=4):
    return [(x, y, z) for x, z in rounded(w, d, r, steps)]

# ---- the planning room

@prop
def room_table():
    """The planning table, 2.7 by 1.32 m and .9 high: a solid-surface rim round the display, on an oak pedestal."""
    out = []
    lip = [(-.05, -.020), (-.05, .023), (-.046, .0275), (.046, .0275), (.05, .023), (.05, -.020), (.044, -.0275), (-.044, -.0275)]
    out.append(sweep(round_rect(2.60, 1.22, .05, .8725, 6), lip, "room_solid", closed=True))
    out.append(sweep(round_rect(2.58, 1.20, .05, .8215, 5), flat_bar(.022, .040), "room_oak", closed=True))
    out.append(box((2.52, .024, 1.14), (0, .876, 0), "room_dark", .002, 1))
    # The rail one leans on, on brackets under the rim.
    for s in (-1, 1):
        out.append(cyl((-1.12, .846, s*.688), (1.12, .846, s*.688), .013, "room_steel", sides=12))
        for x in (-1.0, -.34, .34, 1.0): out.append(sweep(bend([(x, .836, s*.60), (x, .822, s*.66), (x, .840, s*.688)], .02, 3), flat_bar(.022, .007, .001), "room_steel"))
    # Keys and a dial along the side one stands at, and a flap over the sockets opposite.
    for k in range(7): out.append(bit((.024, .006, .018), (-.47+.034*k, .9015, -.61), "room_dark", .002))
    out.append(lathe([(0, .012), (.024, .012), (.027, .009), (.028, 0)], "room_steel", 24).move(-.16, .900, -.61))
    out.append(lathe([(.0295, .0008), (.0335, .0008)], "room_dark", 24).move(-.16, .900, -.61))
    out.append(bit((.24, .002, .062), (.62, .9005, .61), "room_steel", .0006)); out.append(bit((.10, .003, .012), (.62, .901, .588), "room_dark"))
    # The pedestal: six doors to a side over a plinth set back, air through its ends.
    out.append(box((1.84, .70, .62), (0, .445, 0), "room_dark", .002, 1))
    out.append(refine(box((1.74, .095, .54), (0, .0475, 0), "room_steel", .002, 1), .5))
    for s in (-1, 1):
        for k in range(4):
            x = -.705+.47*k
            out.append(refine(box((.464, .672, .020), (x, .447, s*.321), "room_oak", .002, 2, grain=Y), .36))
            out.append(bit((.10, .012, .004), (x, .762, s*.3325), "room_dark"))
        out.append(box((.020, .672, .600), (s*.931, .447, 0), "room_oak", .002, 2, grain=Y))
        for k in range(7): out.append(bit((.004, .008, .34), (s*.9425, .20+.021*k, 0), "room_dark", .001))
        for x in (-.72, 0, .72): out.append(slab([(-.60, .800), (-.33, .800), (-.33, .72), (-.36, .72), (-.60, .785)][::s], .012, "room_steel", .002, 1, "zy").move(x=x) if s > 0
            else slab([(.60, .800), (.60, .785), (.36, .72), (.33, .72), (.33, .800)], .012, "room_steel", .002, 1, "zy").move(x=x))
    # The box in the floor it is fed from.
    out.append(bit((.22, .003, .22), (1.10, .0015, .10), "room_steel", .001)); out.append(bit((.16, .0035, .16), (1.10, .0020, .10), "room_dark", .001))
    out.append(sweep(bend([(.90, .16, .10), (.98, .13, .10), (1.05, .05, .10), (1.06, .003, .10)], .05, 4), ring(.007), "room_gasket"))
    return out

def _drawers(x, mat):
    out = [box((.42, .55, .54), (x, .355, .37), "room_dark", .003, 1)]
    for k, (y, h) in enumerate(((.555, .13), (.415, .13), (.210, .26))):
        out.append(box((.414, h, .018), (x, y, .648), mat, .003, 2)); out.append(bit((.16, .010, .008), (x, y+h*.5-.012, .657), "room_dark"))
    out.append(cyl((x+.17, .61, .655), (x+.17, .61, .6605), .008, "room_steel", sides=12))
    for sx in (-1, 1):
        for z in (.16, .58): out.append(cyl((x+sx*.17-.012, .035, z), (x+sx*.17+.012, .035, z), .033, "room_gasket", sides=14))
    return out

@prop
def room_desk():
    """A desk 3 m by .7 with its back to the wall at z = 0: oak on a steel frame."""
    out = [refine(box((3.0, .028, .600), (0, .736, .395), "room_oak", .003, 2), .6), box((3.0, .020, .070), (0, .736, .052), "room_dark", .002, 1)]
    for x in (-.9, 0, .9): out.append(bit((.30, .004, .010), (x, .7465, .052), "room_gasket", .001))
    for s in (-1, 1):
        x = s*1.45
        out.append(sweep(bend([(x, .022, .06), (x, .70, .06), (x, .70, .655), (x, .022, .655)], .03, 4), flat_bar(.036, .036), "room_dark"))
        out.append(box((.036, .030, .62), (x, .30, .36), "room_dark", .003, 1))
        for z in (.06, .655): out.append(cyl((x, 0, z), (x, .024, z), .018, "room_steel", sides=12))
    for z in (.10, .60): out.append(box((2.88, .040, .030), (0, .702, z), "room_dark", .003, 1))
    out.append(refine(box((2.80, .36, .018), (0, .50, .075), "room_oak", .002, 1), .6))
    # Cables lie in a tray.
    out.append(sweep([(-.95, .62, .17), (1.35, .62, .17)], [(-.06, -.04), (.06, -.04), (.06, .035), (.055, .035), (.055, -.035), (-.055, -.035), (-.055, .035), (-.06, .035)], "room_steel"))
    return out+_drawers(-1.12, "room_powder")

def _monitor(x, z, cell, turn=0., stand=True):
    """Twenty-eight inches, its foot at (x, z)."""
    w, h = CELLS[cell][2]/SHEET, CELLS[cell][3]/SHEET
    if cell == "surface": w = .625
    y = .285; out = [box((w+.018, h+.018, .014), (0, y, .012), "room_dark", .003, 2), box((w*.62, h*.55, .030), (0, y-.02, -.008), "room_dark", .008, 2)]
    out.append(sheet(cell, (0, y, .0195), mat="room_screen", crop=None if cell == "desk" else (0, 0, .625, .357)))
    out.append(bit((.05, .004, .002), (w*.42, y-h*.5-.004, .0195), "room_steel", .0005))
    out.append(sweep([(0, .008, -.045), (0, .30, -.030)], flat_bar(.060, .014), "room_steel"))
    out.append(slab([(a, b) for a, b in rounded(.24, .19, .02)], .008, "room_steel", .002, 1).move(0, .004, -.01))
    return [p.turn(turn).move(x, .750, z) for p in out]

def _keys(x, z):
    out = [box((.43, .014, .125), (0, .009, 0), "room_solid", .003, 1)]
    for r in range(5):
        n = (14, 13, 13, 12, 7)[r]; wide = .412/n
        for k in range(n): out.append(bit((wide-.0035, .005, .0195), (-.206+wide*(k+.5), .0178, -.046+.023*r), "room_powder", .001))
    return [p.move(x, .750, z) for p in out]

def _mouse(x, z): return [cushion((.060, .030, .105), (x, .767, z), "room_dark", .004, .012, 3), box((.26, .003, .21), (x, .7515, z), "room_gasket", .001, 1)]

def _lamp(x, z, turn):
    """A task lamp on a jointed arm, reaching toward +x."""
    out = [lathe([(0, .022), (.075, .022), (.085, .016), (.086, 0)], "room_dark", 28), cyl((0, .02, 0), (0, .05, 0), .011, "room_steel", sides=12)]
    a, b, c = (0, .05, 0), (-.10, .36, 0), (.20, .50, 0)
    for s in (-1, 1): out += [cyl((a[0], a[1], s*.009), (b[0], b[1], s*.009), .0042, "room_dark", sides=8), cyl((b[0], b[1], s*.009), (c[0], c[1], s*.009), .0042, "room_dark", sides=8)]
    for p in (a, b, c): out.append(cyl((p[0], p[1], -.017), (p[0], p[1], .017), .013, "room_steel", sides=14))
    head = lathe([(.012, .070), (.024, .066), (.030, .040), (.066, -.030), (.068, -.036), (.064, -.034), (.028, .034), (0, .036)], "room_accent", 26); head.turn(-14, Z).move(.225, .455, 0)
    out.append(head); out.append(lathe([(0, -.004), (.022, -.002), (.026, .010), (0, .034)], "lamp", 14).turn(-14, Z).move(.225, .455, 0))
    return [p.turn(turn).move(x, .750, z) for p in out]

def _mug(x, z, mat="room_solid"):
    return [lathe([(0, .004), (.030, .003), (.036, 0), (.039, .006), (.040, .088), (.0385, .091), (.036, .088), (.035, .012), (0, .010)], mat, 22).move(x, .750, z),
        sweep(bend([(x+.038, .822, z), (x+.066, .816, z), (x+.062, .780, z), (x+.038, .774, z)], .018, 4), ring(.0048), mat)]

def _roll(a, b, r=.026, mat="room_paper"):
    a, b = Vector(a), Vector(b); w = (b-a).normalized()
    return [cyl(a, b, r, mat, sides=16, bevel=.001), cyl(a-w*.0005, a+w*.002, r*.72, "room_dark", sides=14, bevel=0), cyl(b-w*.002, b+w*.0005, r*.72, "room_dark", sides=14, bevel=0),
        cyl(a.lerp(b, .47), a.lerp(b, .52), r*1.03, "room_accent", sides=16, bevel=0)]

def _stone(at, r, seed, mat="room_rock"):
    """A lump broken along flats."""
    rnd = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.)
    cuts = [(Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized(), rnd.uniform(.62, .88)) for _ in range(11)]+[(Vector((0, -1, 0)), .55)]
    for v in bm.verts:
        for n, d in cuts:
            over = v.co.dot(n)-d
            if over > 0: v.co -= n*over*.92
        v.co *= 1.+.03*math.sin(9*v.co.x+seed)*math.cos(7*v.co.z)
    bmesh.ops.scale(bm, verts=bm.verts, vec=(r*rnd.uniform(1., 1.4), r, r*rnd.uniform(.85, 1.1)))
    return Part(bm, mat, X, 28.).move(at[0], at[1]+r*.55, at[2])

@prop
def room_desk_a():
    """What lies on the west desk: one screen, a chart held flat, papers. Same axes as room_desk."""
    out = _monitor(-.10, .20, "desk")+_keys(-.10, .46)+_mouse(.27, .46)+_lamp(1.22, .20, 180)+_mug(-.55, .30)
    out.append(sheet("plan", (.86, .7515, .42), X.lerp(Z, .05), -Z)); out.append(sheet("note", (-.72, .7512, .50), Vector((1, 0, -.12)), Vector((-.12, 0, -1)))); out.append(sheet("graph", (-.93, .7516, .47), Vector((1, 0, .06)), Vector((.06, 0, -1))))
    out.append(_stone((.70, .750, .19), .026, 3)); out.append(_stone((1.02, .750, .64), .020, 5))
    out += _roll((.42, .776, .155), (.98, .776, .115)); out.append(cyl((-.66, .7535, .55), (-.60, .7535, .41), .0035, "room_accent", sides=8))
    return few(out, room_gasket="room_dark", room_powder="room_solid", room_paper="room_solid")

@prop
def room_desk_b():
    """What lies on the east desk: two screens, a tray of samples and a glass to look at them. Same axes as room_desk."""
    out = _monitor(-.36, .20, "surface", 9)+_monitor(.32, .20, "desk", -9)+_keys(-.02, .48)+_mouse(.34, .49)+_lamp(-1.24, .20, 0)+_mug(-.68, .44, "room_accent")
    out.append(sheet("list", (-.92, .7512, .50), Vector((1, 0, .10)), Vector((.10, 0, -1))))
    out += [box((.40, .012, .26), (1.02, .756, .42), "room_powder", .004, 1)]+[box(s, (1.02+x, .768, .42+z), "room_powder", .002, 1) for s, x, z in (((.40, .018, .006), 0, .127), ((.40, .018, .006), 0, -.127), ((.006, .018, .26), .197, 0), ((.006, .018, .26), -.197, 0), ((.004, .014, .25), .06, 0))]
    for k, (x, z, r) in enumerate(((.90, .36, .034), (.94, .48, .026), (1.03, .40, .028), (1.14, .35, .022), (1.15, .46, .030))): out.append(_stone((x, .762, z), r, 11+k))
    out += [cyl((1.32, .750, .18), (1.32, .760, .18), .05, "room_dark", sides=22), cyl((1.32, .76, .18), (1.32, 1.00, .18), .006, "room_steel", sides=10), cyl((1.32, .97, .18), (1.20, .97, .34), .005, "room_steel", sides=8)]
    out.append(sweep([(1.20+.045*math.cos(a), .965, .375+.045*math.sin(a)) for a in [math.tau*k/24 for k in range(24)]], flat_bar(.006, .012, .001), "room_steel", closed=True))
    return few(out, room_gasket="room_dark", room_powder="room_solid", room_paper="room_solid")

@prop
def room_chair():
    """A task chair drawn up to a desk: whoever sits in it faces -z."""
    out = [cyl((0, .10, .02), (0, .40, .02), .024, "room_steel", sides=16), cyl((0, .07, .02), (0, .22, .02), .032, "room_dark", sides=16)]
    for k in range(5):
        a = math.tau*k/5+.3; u = Vector((math.cos(a), 0, math.sin(a))); c = Vector((0, 0, .02))
        out.append(sweep([c+u*.02+Y*.105, c+u*.16+Y*.098, c+u*.265+Y*.074], flat_bar(.034, .022, .005), "room_steel", scale=lambda t: 1.-.35*t))
        w = u.cross(Y)
        for s in (-1, 1): p = c+u*.268+w*s*.014+Y*.030; out.append(cyl(p-w*.008, p+w*.008, .030, "room_gasket", sides=14))
    out.append(box((.26, .035, .24), (0, .405, .02), "room_dark", .006, 1))
    out.append(cushion((.48, .075, .46), (0, .455, .01), "room_weave", .016, .032, 6, .012)); out.append(cushion((.475, .030, .455), (0, .428, .01), "room_dark", 0, .014, 4))
    out.append(sweep(bend([(0, .41, .14), (0, .41, .27), (0, .62, .292)], .06, 5), flat_bar(.055, .014), "room_steel"))
    back = cushion((.44, .40, .055), (0, 0, 0), "room_weave", 0, .026, 7)
    for v in back.bm.verts: v.co.z += .30*v.co.x**2*-1.+.028*math.cos(v.co.y*7.)
    out.append(back.turn(-7, X).move(0, .76, .285))
    shell = cushion((.43, .39, .020), (0, 0, 0), "room_dark", 0, .010, 6)
    for v in shell.bm.verts: v.co.z += .30*v.co.x**2*-1.+.028*math.cos(v.co.y*7.)
    out.append(shell.turn(-7, X).move(0, .76, .318))
    return out

def _seam(w, d, y, mat, r=.03, thick=.0042): return sweep(round_rect(w, d, r, y, 3), ring(thick), mat, closed=True)

@prop
def room_seat():
    """The long seat, 3.7 by .9 m, its back to the wall at z = 0: loose cushions on an oak base."""
    out = [box((3.60, .085, .72), (0, .0425, .42), "room_dark", .002, 1), refine(box((3.66, .022, .86), (0, .205, .45), "room_oak", .002, 1), .6)]
    for k in range(4): out.append(refine(box((.912, .108, .022), (-1.374+.916*k, .139, .868), "room_oak", .002, 2), .5))
    for s in (-1, 1): out.append(box((.032, .560, .90), (s*1.834, .28, .45), "room_oak", .004, 2, grain=Z))
    out.append(refine(box((3.63, .70, .024), (0, .555, .016), "room_oak", .002, 1), .6)); out.append(box((3.63, .022, .07), (0, .912, .036), "room_oak", .003, 2))
    for k in range(4):
        x = -1.362+.908*k; sag = (.012, .020, .016, .010)[k]
        out.append(cushion((.900, .200, .640), (x, .318, .565), "room_cloth", .024, .034, 6, sag))
        for y in (.255, .395): out.append(_seam(.897, .637, y, "room_cloth").move(x, 0, .565))
        # The backs lean on the wall and slump a little, each its own way.
        b = cushion((.890, .150, .440), (0, 0, 0), "room_cloth", .030, .045, 6, .012); lean = (13, 11, 14, 12)[k]
        out.append(b.turn(90, X).turn(-lean, X).move(x+(.004, -.003, .002, 0)[k], .640, .165))
        pipe = _seam(.885, .435, .058, "room_cloth", .045); out.append(pipe.turn(90, X).turn(-lean, X).move(x, .640, .165))
    for x, z, mat, tilt, roll in ((-1.52, .36, "room_accent_cloth", 24, 9), (-1.20, .39, "room_weave", 28, -14), (1.50, .36, "room_accent_cloth", 22, -8)):
        c = cushion((.42, .13, .42), (0, 0, 0), mat, .030, .045, 7)
        for v in c.bm.verts:
            pinch = max(abs(v.co.x), abs(v.co.z))/.21; v.co.y *= 1.-.55*max(0., pinch-.35)
            if v.co.y < 0: v.co.y -= .030*max(0., 1.-(v.co.x/.21)**2)*max(0., 1.-(v.co.z/.21)**2)
        out.append(c.turn(roll).turn(90-tilt, X).move(x, .625, z))
    out += [box((.22, .024, .29), (.62, .446, .60), "room_accent", .002, 1).turn(8, Y, (.62, .446, .60)), box((.212, .020, .282), (.622, .446, .60), "room_paper", .001, 1).turn(8, Y, (.62, .446, .60))]
    return out

def _books(y, row, runs, z=.05):
    """Books on the shelf at height y. `runs` are stretches of x; what is on the spines is room.py's."""
    import numpy as np
    src = (pathlib.Path(__file__).parent/"room.py").read_text(); space = {"np": np}
    exec(src[src.index("BOOK_ROWS"):src.index("def shelf")], space); out = []
    for r, a, b, tall, _, k in space["books"]():
        if r != row: continue
        for turn in (-1., 0.):
            x0, x1 = a+turn, b+turn
            if not any(lo <= x0 and x1 <= hi for lo, hi in runs): continue
            # A cover round its pages: the spine a little round, the pages set down from its edge.
            deep = .15+.075*k; x0, x1, top = x0+.0005, x1-.0005, y+tall-.004; e = min(.003, (x1-x0)*.2); bm = bmesh.new()
            line = [(x0, z), (x0, z+deep-e), (x0+e, z+deep), (x1-e, z+deep), (x1, z+deep-e), (x1, z)]
            rows = [[bm.verts.new((px, py, pz)) for px, pz in line] for py in (y, top)]
            for i in range(5): bm.faces.new((rows[0][i], rows[0][i+1], rows[1][i+1], rows[1][i]))
            bm.faces.new([rows[1][i] for i in range(6)][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); p = Part(bm, "room_books", X, 50.); p.piece = 0.; out.append(p)
            bm = bmesh.new(); bm.faces.new([bm.verts.new((px, top+.0004, pz)) for px, pz in ((x0+.002, z+.004), (x0+.002, z+deep-.006), (x1-.002, z+deep-.006), (x1-.002, z+.004))]); out.append(Part(bm, "room_paper"))
    return out

@prop
def room_shelf():
    """A bookcase 1.8 m wide and 2.06 high against the wall at z = 0. Its shelves are a third of a metre
    apart, as the rows on the picture of its books are."""
    T = 1/3; out = [refine(box((1.80, 2.0, .014), (0, 1.03, .008), "room_oak", .001, 1, grain=X), .6)]
    for x in (-.888, 0, .888): out.append(refine(box((.024, 2.03, .34), (x, 1.043, .170), "room_oak", .002, 2), .5))
    out.append(box((1.80, .028, .35), (0, 2.044, .175), "room_oak", .003, 2)); out.append(box((1.74, .06, .29), (0, .03, .155), "room_dark", .002, 1))
    for k in range(2, 6):
        for s in (-1, 1): out.append(refine(box((.862, .022, .315), (s*.444, k*T-.011, .172), "room_oak", .002, 1), .45))
    # Doors below, a hair's breadth apart.
    for k in range(4): x = -.666+.444*k; out.append(box((.438, .572, .018), (x, .352, .349), "room_powder", .003, 2)); out.append(bit((.012, .10, .010), (x+(.19 if k % 2 == 0 else -.19), .56, .361), "room_steel"))
    out += _books(2*T, 2, ((-.876, -.40), (.012, .72)))+_books(3*T, 0, ((-.876, -.10), (.30, .876)))+_books(4*T, 1, ((-.55, -.012), (.012, .54)))+_books(5*T, 2, ((-.876, -.30),))
    # What fills the gaps: a stack lying flat, boxes, rolled charts in a crate, stones.
    for k, (w, h, m) in enumerate(((.25, .030, "room_accent"), (.23, .026, "room_powder"), (.24, .034, "room_dark"))):
        y = 2*T+.004+sum((.030, .026, .034)[:k])+h/2; out.append(box((w, h, .19), (-.20+.01*k, y, .19), m, .002, 1).turn(4*k-5, Y, (-.20, y, .19)))
    out.append(_stone((-.20, 2*T+.092, .19), .038, 21))
    for x in (.13, .245): out.append(box((.10, .24, .25), (x, 3*T+.12, .165), "room_powder", .002, 1)); out.append(bit((.05, .07, .002), (x, 3*T+.15, .291), "room_paper", .0005)); out.append(cyl((x, 3*T+.06, .288), (x, 3*T+.06, .292), .010, "room_dark", sides=12))
    out += [box((.30, .16, .26), (-.72, 4*T+.08, .17), "room_oak", .004, 1), box((.28, .02, .24), (-.72, 4*T+.158, .17), "room_dark", .001, 1)]
    for k, (x, z, r, h) in enumerate(((-.82, .12, .024, .29), (-.76, .20, .030, .27), (-.69, .12, .022, .30), (-.63, .21, .026, .26), (-.70, .24, .020, .285))): out += _roll((x, 4*T+.02, z), (x+.006*k-.01, 4*T+h, z-.01), r)
    out += _globe((.70, 4*T, .17), .085)+_globe((-.15, 5*T, .16), .105)
    out.append(box((.62, .24, .25), (.46, 5*T+.12, .165), "room_powder", .003, 1)); out.append(bit((.10, .06, .002), (.46, 5*T+.14, .291), "room_paper", .0005))
    return few(out, brass="room_steel", room_accent="room_dark")

def _globe(at, r):
    x, y, z = at; c = y+r*1.32
    return [lathe([(r*math.cos(math.radians(a)), r*math.sin(math.radians(a))) for a in range(-90, 91, 12)], "room_moon", 28).turn(24, Z).move(x, c, z), lathe([(0, .012), (r*.5, .012), (r*.62, .006), (r*.62, 0), (0, 0)], "room_oak", 24).move(x, y, z),
        cyl((x, y+.01, z), (x, c-r, z), .005, "brass", sides=8), sweep([(x+(r+.008)*math.sin(math.radians(a-24)), c-(r+.008)*math.cos(math.radians(a-24)), z) for a in range(0, 181, 12)], flat_bar(.004, .008, .001), "brass")]

def _model(at, k):
    """A lander at a scale of 1 to 20 or so, on a board."""
    out = [box((.44, .020, .44), (0, .010, 0), "room_oak", .004, 2), box((.42, .003, .42), (0, .0215, 0), "room_moon", .001, 1)]
    out.append(lathe([(0, .080), (.092, .080), (.100, .086), (.100, .142), (.092, .148), (0, .148)], "room_foil", 8).turn(22.5))
    out += [lathe([(.012, .080), (.030, .050), (.033, .046), (.028, .048), (.010, .078)], "room_dark", 18), lathe([(0, .148), (.060, .148), (.066, .156), (.066, .222), (.050, .244), (0, .246)], "room_solid", 10)]
    out += [cyl((0, .19, .04), (0, .19, .082), .036, "room_solid", sides=18, bevel=.004), cyl((0, .244, 0), (0, .262, 0), .024, "room_powder", sides=16), cyl((.03, .24, -.02), (.05, .30, -.03), .0014, "room_steel", sides=6)]
    out.append(lathe([(0, 0), (.020, .006), (.026, .014), (.024, .014), (.018, .009), (0, .003)], "room_powder", 16).turn(50, Z).move(.052, .302, -.03))
    for s in (-1, 1): out += [box((.022, .030, .004), (s*.024, .206, .077), "room_dark", .001, 1).turn(s*18, Z, (s*.024, .206, .077)), cushion((.05, .05, .06), (s*.066, .185, -.01), "room_foil", .003, .014, 3)]
    for k_ in range(4):
        a = math.radians(45+90*k_); u = Vector((math.cos(a), 0, math.sin(a))); foot = u*.186+Y*.030; w = u.cross(Y)
        out += [cyl(u*.098+Y*.140, foot, .0046, "room_foil", sides=8), cyl(u*.096+w*.030+Y*.086, foot.lerp(u*.098+Y*.140, .35), .0026, "room_steel", sides=6), cyl(u*.096-w*.030+Y*.086, foot.lerp(u*.098+Y*.140, .35), .0026, "room_steel", sides=6),
            lathe([(0, .008), (.016, .006), (.024, .002), (.024, 0), (0, 0)], "room_foil", 16).move(foot.x, .023, foot.z)]
    for p in out: bmesh.ops.scale(p.bm, verts=p.bm.verts, vec=(k, k, k))
    return [p.move(*at) for p in out]

@prop
def room_cabinet():
    """A low cabinet 1.8 m by .42 against the wall at z = 0: a lander's model, stones and a lamp on it."""
    out = [refine(box((1.80, .030, .42), (0, .735, .21), "room_oak", .003, 2), .5), refine(box((1.78, .56, .39), (0, .440, .200), "room_oak", .003, 1), .5)]
    for k in range(3): out.append(box((.582, .528, .016), (-.588+.588*k, .440, .402), ("room_powder", "room_oak", "room_powder")[k], .003, 2)); out.append(bit((.13, .012, .010), (-.588+.588*k, .688, .409), "room_steel"))
    for x in (-.80, .80):
        for z in (.05, .37): out.append(cyl((x, 0, z), (x*.985, .162, z), .011, "room_steel", end=.016, sides=12))
        out.append(box((.020, .020, .34), (x*.985, .150, .21), "room_steel", .002, 1))
    out += _model((-.42, .750, .21), .92)
    for k, (x, r) in enumerate(((.12, .046), (.32, .038), (.50, .050))):
        out += [box((.11, .016, .11), (x, .758, .22), "room_oak", .002, 1), cyl((x, .766, .22), (x, .786, .22), .003, "brass", sides=8), _stone((x, .780, .22), r, 31+k), bit((.05, .001, .018), (x, .7515, .305), "room_paper", 0)]
    out += [box((.24, .030, .17), (.76, .765, .20), "room_accent", .002, 1), box((.22, .026, .16), (.765, .793, .20), "room_solid", .002, 1).turn(9, Y, (.765, .793, .2)), box((.19, .020, .14), (.755, .816, .20), "room_dark", .002, 1).turn(-6, Y, (.755, .816, .2))]
    return few(out, brass="room_foil", room_paper="room_powder", room_solid="room_powder", room_rock="room_dark")

def _wing(x, first):
    """Two shut lockers, .7 m wide together, with vents, hinges and a latch each."""
    out = [refine(box((.700, 2.20, .330), (x, 1.200, .165), "room_locker", .004, 1), .8), box((.680, .10, .29), (x, .05, .150), "room_dark", .002, 1)]
    for k, s in enumerate((-1, 1)):
        c = x+s*.1745; out.append(refine(box((.341, 2.170, .020), (c, 1.200, .341), "room_locker", .004, 2), .6))
        for y in (.24, 2.02):
            for j in range(6): out.append(box((.17, .0045, .011), (c, y+.021*j, .3535), "room_locker", .001, 1).turn(28, X, (c, y+.021*j, .3535))); out.append(bit((.17, .009, .0015), (c, y+.021*j-.008, .3515), "room_gasket", 0))
        for y in (.42, 1.20, 1.98): out.append(cyl((x+s*.349, y-.035, .350), (x+s*.349, y+.035, .350), .0065, "room_steel", sides=10))
        h = x+s*.045; out.append(slab(rounded(.040, .150, .008, 3), .006, "room_steel", .001, 1, "xy").move(h, 1.12, .353)); out.append(sweep(bend([(h, 1.065, .355), (h, 1.072, .376), (h, 1.160, .376), (h, 1.168, .355)], .010, 3), flat_bar(.016, .007, .001), "room_steel"))
        out.append(sheet("number%d" % (first+k), (c, 1.72, .3522)))
    return out

@prop
def room_locker():
    """The equipment locker, 4 m by .35 against the wall at z = 0. The middle bay is open under a rolled shutter, and
    the mirror behind it is the place's own; shut lockers stand either side."""
    out = _wing(-1.655, 0)+_wing(1.655, 2)
    for s in (-1, 1):
        out.append(refine(box((.078, 2.20, .345), (s*1.262, 1.200, .1725), "room_locker", .004, 2), .5))
        # The shutter runs in these.
        out.append(sweep([(s*1.212, .16, .325), (s*1.212, 2.16, .325)], [(-.012, -.016), (.012, -.016), (.012, .016), (.005, .016), (.005, -.009), (-.005, -.009), (-.005, .016), (-.012, .016)], "room_steel"))
        for k, z in enumerate((.09, .17, .25)): out.append(sweep(bend([(s*1.223, 1.66, z), (s*1.185, 1.655, z), (s*1.168, 1.69, z)], .012, 3), ring(.0048), "room_steel")); out.append(cyl((s*1.2235, 1.67, z), (s*1.219, 1.67, z), .013, "room_steel", sides=12))
    out.append(refine(box((2.446, .118, .330), (0, .059, .165), "room_locker", .003, 1), .5)); out.append(refine(box((2.446, .070, .010), (0, .066, .336), "room_steel", .002, 1), .6))
    out.append(refine(box((2.430, .018, .300), (0, .127, .172), "room_mat", .004, 1), .5))
    # The rolled shutter's housing, the last of its slats, and the lamp in front of it.
    out.append(sweep([(-1.30, 2.30, .19), (1.30, 2.30, .19)], [(-.185, -.080), (.150, -.080), (.180, -.050), (.180, .055), (.150, .090), (-.185, .090)], "room_locker"))
    for k in range(2): out.append(box((2.40, .030, .012), (0, 2.205-.032*k, .325), "room_steel", .004, 1))
    out.append(box((2.40, .026, .022), (0, 2.142, .325), "room_dark", .003, 1)); out.append(box((.14, .010, .030), (0, 2.134, .345), "room_steel", .003, 1))
    out.append(sweep([(-1.18, 2.206, .270), (1.18, 2.206, .270)], [(-.020, -.006), (-.014, -.006), (-.014, .006), (.014, .006), (.014, -.006), (.020, -.006), (.020, .014), (-.020, .014)], "room_steel")); out.append(box((2.34, .006, .026), (0, 2.205, .270), "lamp", 0, 1))
    # A shelf of folded things, and the rail under it.
    out.append(refine(box((2.440, .018, .230), (0, 2.000, .150), "room_locker", .002, 1), .6)); out.append(cyl((-1.222, 1.945, .170), (1.222, 1.945, .170), .012, "room_steel", sides=12))
    for x, w, h, m in ((-.98, .36, .13, "room_powder"), (-.56, .34, .10, "room_cloth"), (.52, .30, .12, "room_powder"), (.90, .38, .13, "room_powder")):
        if m == "room_powder": out += [box((w, h, .20), (x, 2.009+h/2, .150), m, .006, 2), bit((.07, .035, .002), (x, 2.009+h*.55, .2512), "room_paper", .0004)]
        else: out += [cushion((w, .032, .20), (x, 2.026+.030*k, .150), ("room_cloth", "room_accent_cloth", "room_cloth")[k], .004, .015, 4) for k in range(3)]
    for x, t in ((-1.06, 9), (-1.00, -6), (-.92, 4), (1.04, -8)):
        h = [sweep(bend([(0, 0, 0), (0, .035, .012), (0, .038, -.012), (0, .010, -.014)], .012, 3), ring(.0022), "room_steel"), sweep(bend([(-.0, -.035, 0), (0, 0, 0)], .01, 1), ring(.0022), "room_steel"),
            sweep([(0, -.085, -.12), (0, -.040, -.03), (0, -.034, 0), (0, -.040, .03), (0, -.085, .12)], flat_bar(.010, .020), "room_oak")]
        out += [p.turn(t).move(x, 1.925, .170) for p in h]
    # A harness on a hook.
    out.append(sweep(bend([(-1.176, 1.675, .17), (-1.176, 1.28, .13), (-1.180, 1.16, .17), (-1.180, 1.30, .205), (-1.176, 1.675, .175)], .05, 4), flat_bar(.006, .030, .001), "room_accent_cloth")); out.append(box((.012, .045, .055), (-1.178, 1.34, .135), "room_steel", .003, 1))
    return few(out, room_gasket="room_dark", room_mat="room_dark", room_paper="room_powder", room_oak="room_accent_cloth")

@prop
def room_screen():
    """The case of a wall screen, 2.14 by 1.04 m, its middle at the origin on the wall. The picture lies at z = .0835."""
    out = [box((2.140, 1.040, .030), (0, 0, .067), "room_dark", .005, 2), box((1.30, .60, .036), (0, -.04, .036), "room_dark", .010, 1), box((.50, .34, .020), (0, 0, .010), "room_steel", .003, 1)]
    for k in range(9): out.append(bit((.10, .010, .004), (-.62+.155*k, .5195, .066), "room_gasket", .001))
    out.append(bit((.060, .003, .002), (.98, -.508, .083), "room_steel", .0005)); out.append(sweep(bend([(.30, -.30, .02), (.30, -.66, .012), (.30, -.80, .008)], .03, 3), ring(.007), "room_gasket"))
    return out

def _framed(cell, mat="room_oak"):
    """A chart behind glass, its middle at the origin on the wall."""
    w, h = CELLS[cell][2]/SHEET, CELLS[cell][3]/SHEET; x, y = w/2+.008, h/2+.008
    return [sweep([(-x, -y, .013), (x, -y, .013), (x, y, .013), (-x, y, .013)], flat_bar(.026, .020, .002), mat, closed=True), box((w+.01, h+.01, .008), (0, 0, .008), "room_dark", 0, 1), sheet(cell, (0, 0, .0165), mat="room_framed")]

@prop
def room_chart_site(): return _framed("site")
@prop
def room_chart_lander(): return _framed("lander", "room_dark")
@prop
def room_chart_transfer(): return _framed("transfer", "room_dark")
@prop
def room_chart_stars(): return _framed("stars")

@prop
def room_pendant():
    """A length of the light over the table, 2.9 m, hung .42 m under the ceiling at the origin."""
    out = [sweep([(-1.449, -.455, 0), (1.449, -.455, 0)], [(-.034, -.036), (-.027, -.036), (-.027, -.028), (.027, -.028), (.027, -.036), (.034, -.036), (.034, .030), (.028, .036), (-.028, .036), (-.034, .030)], "room_powder"), box((2.894, .004, .053), (0, -.4845, 0), "lamp", 0, 1)]
    for x in (-1.05, 1.05): out += [cyl((x, 0, 0), (x, -.016, 0), .030, "room_powder", sides=18), cyl((x, -.014, 0), (x, -.42, 0), .0022, "room_steel", sides=6, bevel=0), cyl((x, -.404, 0), (x, -.420, 0), .008, "room_steel", sides=10)]
    out.append(sweep(bend([(-1.02, -.012, .02), (-1.00, -.20, .024), (-1.02, -.420, .012)], .1, 3), ring(.0028), "room_powder"))
    for x in (-1.4495, 1.4495): out.append(box((.003, .074, .070), (x, -.455, 0), "room_powder", .001, 1))
    return out

@prop
def room_downlight():
    """A small lamp let into a ceiling or a soffit, facing down from the origin."""
    return [lathe([(.040, .030), (.046, -.002), (.050, -.0045), (.058, -.003), (.059, .001)], "room_powder", 26), lathe([(.028, .012), (.041, .008)], "room_dark", 22), lathe([(0, .006), (.020, .008), (.029, .012)], "lamp", 18)]

@prop
def room_vent():
    """A slot of the air supply, 1.2 m long, and what smells smoke beside it. In the ceiling at the origin."""
    out = [sweep([(-.60, 0, 0), (.60, 0, 0)], [(-.050, -.004), (-.034, -.004), (-.034, .010), (-.050, .010)], "room_powder"), sweep([(-.60, 0, 0), (.60, 0, 0)], [(.034, -.004), (.050, -.004), (.050, .010), (.034, .010)], "room_powder"), sweep([(-.60, 0, 0), (.60, 0, 0)], [(-.007, -.004), (.007, -.004), (.007, .010), (-.007, .010)], "room_powder"), bit((1.20, .004, .09), (0, .004, 0), "room_gasket", 0)]
    out.append(lathe([(0, -.040), (.022, -.038), (.030, -.026), (.050, -.018), (.054, 0)], "room_powder", 22).move(1.05)); return out

@prop
def room_front():
    """The glazed front's frame and the gear its doors run in, 12.8 m by 2.4, outside at z = 0. The glass is the place's own."""
    out = []; top = 2.40
    def post(x, w, deep, z0=0., cap=True):
        p = [box((w, top-.012, deep), (x, top/2, z0+deep/2), "room_frame", .003, 2)]
        if cap: p.append(box((w*.62, top-.03, .014), (x, top/2, z0-.007), "room_frame", .003, 1))
        return [refine(q, .9) for q in p]
    for s in (-1, 1):
        out += post(s*1.110, .100, .080)+post(s*3.0, .060, .130)+post(s*4.70, .060, .130)+post(s*6.378, .044, .130, cap=False)
        for a, b in ((1.160, 2.970), (3.030, 4.670), (4.730, 6.356)):
            c, w = s*(a+b)/2, b-a
            # An open door stands behind the first pane, so the frame there is shallower.
            deep = .080 if a < 2 else .130
            out += [refine(box((w, .076, deep), (c, .038, deep*.5), "room_frame", .003, 2), .8), refine(box((w, .018, .024), (c, .086, .068), "room_frame", .002, 1), .8), refine(box((w, .060, deep), (c, top-.030, deep*.5), "room_frame", .003, 2), .8)]
            out.append(box((w, .012, .034), (c, .020, -.014), "room_steel", .002, 1))
            # Black rubber either side of the glass.
            for z in (.0535, .0800):
                out += [bit((w, .010, .008), (c, .099, z), "room_gasket", 0), bit((w, .010, .008), (c, top-.065, z), "room_gasket", 0)]
                for x in (a+.004, b-.004): out.append(bit((.010, top-.16, .008), (s*x, top/2+.02, z), "room_gasket", 0))
        out.append(bit((.008, 2.36, .010), (s*1.064, 1.19, .085), "room_gasket", 0))
    # Over the doors: what drives them, with an eye in the middle. Under them: a track and a threshold.
    out += [refine(box((4.50, .165, .105), (0, 2.468, .192), "room_frame", .004, 2), .8), bit((4.40, .004, .040), (0, 2.384, .165), "room_gasket", 0)]
    for x in (-1.5, 1.5): out.append(bit((.003, .166, .106), (x, 2.468, .1925), "room_gasket", 0))
    out += [box((.17, .045, .035), (0, 2.440, .258), "room_dark", .008, 2), cyl((-.045, 2.436, .272), (-.045, 2.436, .279), .011, "room_gasket", sides=14), cyl((.045, 2.436, .272), (.045, 2.436, .279), .011, "room_gasket", sides=14)]
    out += [box((.17, .045, .035), (0, 2.440, -.016), "room_dark", .008, 2), refine(box((4.40, .005, .075), (0, .0025, .108), "room_steel", .001, 1), .8)]
    for z in (.095, .121): out.append(bit((4.36, .002, .006), (0, .0052, z), "room_gasket", 0))
    out.append(refine(box((2.06, .006, .130), (0, .003, .002), "room_steel", .002, 1), .7))
    for k in range(6): out.append(bit((2.04, .0025, .005), (0, .0065, -.045+.017*k), "room_gasket", 0))
    return out

@prop
def room_back():
    """The frame of the way out to the green, in a wall .2 m thick whose inside face is at z = 0. The doors part into the wall."""
    out = []
    for s in (-1, 1):
        for z, w in ((.041, .098), (.159, .098)): out.append(refine(box((.034, 2.40, w-.018), (s*1.067, 1.20, z), "room_frame", .003, 2), .8))
        for z in (-.010, .210): out.append(refine(box((.110, 2.45, .022), (s*1.105, 1.225, z), "room_frame", .003, 2), .8))
        for z in (.079, .121): out.append(bit((.006, 2.38, .008), (s*1.052, 1.19, z), "room_gasket", 0))
    for z in (-.010, .210): out.append(refine(box((2.10, .070, .022), (0, 2.415, z), "room_frame", .003, 2), .8))
    out.append(refine(box((2.10, .020, .198), (0, 2.392, .10), "room_frame", .002, 1), .8))
    out.append(refine(box((2.12, .006, .26), (0, .003, .10), "room_steel", .002, 1), .7))
    for k in range(9): out.append(bit((2.08, .0025, .005), (0, .0065, -.006+.026*k), "room_gasket", 0))
    for z in (-.032, .232): out.append(box((.17, .045, .024), (0, 2.415, z), "room_dark", .008, 2))
    return out

@prop
def room_plant():
    """A snake plant in a glazed pot."""
    out = [lathe([(0, .02), (.13, .02), (.135, 0), (.150, .010), (.190, .30), (.196, .36), (.190, .372), (.178, .366), (.170, .33), (0, .33)], "room_solid", 32), lathe([(0, .335), (.172, .332)], "soil", 20)]; rnd = random.Random(8)
    for k in range(21):
        a, r, tall = rnd.random()*math.tau, .020+.090*math.sqrt(rnd.random()), rnd.uniform(.42, .86); u = Vector((math.cos(a), 0, math.sin(a))); w = Vector((math.cos(a+1.6+rnd.uniform(-.6, .6)), 0, math.sin(a+1.6)))
        bm = bmesh.new(); last = None; lean, wide, twist = rnd.uniform(.05, .30), rnd.uniform(.032, .048), rnd.uniform(-.8, .8)
        for j in range(8):
            t = j/7; c = u*(r+lean*tall*t*t)+Y*(.325+tall*t); half = wide*(.55+.75*t*(1.-t)*2.)*(1.-t**6)+.0008
            v = (Matrix.Rotation(twist*t, 3, 'Y') @ w).normalized(); n = v.cross(Y).normalized(); row = [bm.verts.new(c-v*half+n*half*.35), bm.verts.new(c), bm.verts.new(c+v*half+n*half*.35)]
            if last: [bm.faces.new((last[i], last[i+1], row[i+1], row[i])) for i in (0, 1)]
            last = row
        back = bmesh.ops.duplicate(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces)); bmesh.ops.reverse_faces(bm, faces=[f for f in back["geom"] if isinstance(f, bmesh.types.BMFace)])
        out.append(Part(bm, "room_leaf", Y, 80.))
    return out

# ---- the terrace

@prop
def room_case():
    """A helmet's travelling case stood on end, .38 m square and .8 high, with a rubber seat for the helmet on its lid."""
    out = [refine(box((.346, .700, .346), (0, .398, 0), "room_case", .012, 3), .2)]
    # Ribs moulded into the shell, and metal along its edges.
    for f in range(4):
        g = [refine(box((.034, .40, .012), (x, .300, .175), "room_case", .005, 3), .2) for x in (-.111, -.037, .037, .111)] if f else [refine(box((.034, .26, .012), (x, .230, .175), "room_case", .005, 3), .2) for x in (-.111, -.037, .037, .111)]
        g += [refine(box((.034, .085, .012), (x, .690, .175), "room_case", .005, 3), .2) for x in (-.111, -.037, .037, .111)] if f % 2 == 0 else []
        out += [p.turn(90*f) for p in g]
    for sx in (-1, 1):
        for sz in (-1, 1):
            out.append(sweep([(sx*.178, .060, sz*.178), (sx*.178, .735, sz*.178)], [(sx*a, sz*b) for a, b in ((-.020, .006), (.006, .006), (.006, -.020), (.003, -.020), (.003, .003), (-.020, .003))], "room_steel"))
            for y in (.056, .742): out.append(lathe([(0, -.022), (.013, -.018), (.022, 0), (.013, .018), (0, .022)], "room_steel", 14).move(sx*.172, y, sz*.172))
            out += [cyl((sx*.135, 0, sz*.135), (sx*.135, .050, sz*.135), .022, "room_gasket", end=.026, sides=16)]
    for y in (.566, .576): out.append(sweep(round_rect(.364, .364, .014, y, 3), flat_bar(.008, .0085, .001), "room_steel", closed=True))
    out.append(sweep(round_rect(.362, .362, .014, .571, 3), ring(.0022), "room_gasket", closed=True))
    # Two latches, the handle folded down, a label.
    for x in (-.10, .10): out += [box((.048, .070, .006), (x, .571, .186), "room_steel", .002, 2), box((.020, .040, .007), (x, .575, .190), "room_dark", .003, 1), cyl((x-.018, .592, .191), (x+.018, .592, .191), .004, "room_steel", sides=8)]
    for s in (-1, 1):
        g = [box((.13, .075, .004), (0, .67, .181), "room_dark", .002, 1), sweep(bend([(-.045, .690, .184), (-.045, .642, .190), (.045, .642, .190), (.045, .690, .184)], .012, 4), ring(.0055), "room_steel"), cyl((-.030, .642, .190), (.030, .642, .190), .0085, "room_gasket", sides=10)]
        out += [p.turn(90*s) for p in g]
    out += [box((.212, .130, .006), (0, .455, .175), "room_case", .002, 1), sheet("case", (0, .455, .1785))]
    out += [refine(box((.372, .018, .372), (0, .758, 0), "room_case", .006, 2), .2), sweep(round_rect(.352, .352, .03, .770, 4), flat_bar(.014, .010, .003), "room_gasket", closed=True), lathe([(.146, .767), (.142, .782), (.130, .792), (.112, .795), (.100, .786), (.096, .767)], "room_gasket", 36), lathe([(0, .768), (.10, .768)], "room_mat", 24)]
    return out

@prop
def room_post():
    """A post of the balustrade, at the origin, the sea or the drop toward either side of z."""
    out = [slab(rounded(.110, .150, .012, 1), .010, "room_steel", .002, 1).move(0, .005, 0)]
    for x in (-.036, .036):
        for z in (-.055, .055): out.append(pin((x, .010, z), (x, .020, z), .0095))
    # Two flats with the glass's clamps between them.
    for s in (-1, 1): out.append(refine(slab([(-.026, .006), (.026, .006), (.020, .975), (-.020, .975)], .008, "room_steel", .0015, 1, "zy").move(s*.0135), .5))
    for y in (.30, .74): out += [box((.019, .050, .030), (0, y, 0), "room_steel", 0, 1), pin((-.021, y, 0), (.021, y, 0), .0085, sides=8)]
    for s in (-1, 1):
        for y in (.22, .82):
            for z in (-.0125, .0125): out.append(box((.040, .052, .011), (s*.036, y, z), "room_steel", .003, 1))
            out.append(pin((s*.036, y, -.021), (s*.036, y, .021), .006)); out.append(bit((.028, .046, .015), (s*.034, y, 0), "room_gasket", 0))
    out += [pin((0, .970, 0), (0, 1.024, 0), .009, sides=10), slab(rounded(.075, .030, .008, 1), .005, "room_steel", 0, 1).move(0, 1.0265, 0)]
    return out

@prop
def room_bay():
    """A metre of the balustrade between two posts, along x from the origin, to be stretched to its span: oiled
    oak on a flat of steel, over laminated glass whose edges show green."""
    out = [sweep([(0, 1.050, 0), (.5, 1.050, 0), (1, 1.050, 0)], [(-.024, -.019), (.024, -.019), (.034, -.008), (.035, .004), (.029, .015), (.014, .0215), (-.014, .0215), (-.029, .015), (-.035, .004), (-.034, -.008)], "room_rail"),
        sweep([(0, 1.029, 0), (1, 1.029, 0)], flat_bar(.040, .005, .001), "room_steel"), box((.968, .84, .015), (.5, .52, 0), "room_glass", 0, 1)]
    for y in (.0995, .9405): out.append(bit((.970, .002, .0156), (.5, y, 0), "room_edge", 0))
    for x in (.0155, .9845): out.append(bit((.002, .843, .0156), (x, .52, 0), "room_edge", 0))
    return out

@prop
def room_steprail():
    """Handrails either side of the terrace's steps, 2.33 m from the middle, on the planters' copings. z = 0 is the first riser."""
    out = []
    for s in (-1, 1):
        x = s*2.33; line = bend([(x, .965, -.72), (x, .965, -.32), (x, 1.365, 1.12), (x, 1.365, 1.34)], .12, 6)
        out.append(sweep(line, [(.0195*math.cos(math.tau*i/14), .0195*math.sin(math.tau*i/14)) for i in range(14)], "room_steel"))
        for y, z in ((.965, -.58), (1.110, .20), (1.312, .93)):
            foot = .856
            out += [sweep(bend([(x, y-.018, z), (x, y-.075, z), (s*2.485, y-.110, z), (s*2.485, foot, z)], .035, 4), ring(.0075), "room_steel"), cyl((s*2.485, foot, z), (s*2.485, foot+.010, z), .034, "room_steel", sides=18)]
    return out

@prop
def room_lifering():
    """A life ring in its bracket, .11 m proud of the rail it hangs on, with its line and a notice. Its middle is at the origin."""
    R, r = .285, .058; out = []
    for k in range(4):
        a0 = math.pi/4+k*math.pi/2; n = 14
        for m, lo, hi in (("room_ring", .12, 1.45), ("room_solid", -.12, .12)):
            pts = [(R*math.cos(a0+t), R*math.sin(a0+t), .062) for t in [lo+(hi-lo)*i/(n if m == "room_ring" else 3) for i in range((n if m == "room_ring" else 3)+1)]]
            out.append(sweep(pts, [(r*(1.02 if m != "room_ring" else 1.)*math.cos(math.tau*i/14), .80*r*(1.02 if m != "room_ring" else 1.)*math.sin(math.tau*i/14)) for i in range(14)], m))
    rope = []
    for i in range(49): t = math.tau*i/48; rope.append(((R+.064+.022*abs(math.sin(2*t+math.pi/2)))*math.cos(t), (R+.064+.022*abs(math.sin(2*t+math.pi/2)))*math.sin(t), .064))
    out.append(sweep(rope[:-1], ring(.0055), "room_paper", closed=True))
    for s in (-1, 1): out.append(sweep(bend([(s*.13, .385, .0), (s*.13, .10, .0), (s*.13, .10, .055)], .01, 2), flat_bar(.026, .005, .001), "room_steel"))
    for s in (-1, 1): out.append(sweep(bend([(s*.13, -.16, .0), (s*.13, -.215, .0), (s*.13, -.225, .125), (s*.13, -.185, .130)], .015, 3), flat_bar(.026, .005, .001), "room_steel")); out.append(box((.026, .56, .005), (s*.13, .10, 0), "room_steel", .001, 1))
    out += [box((.250, .160, .004), (0, .02, .006), "room_steel", .001, 1), sheet("notice", (0, .02, .0087))]
    return few(out, room_paper="room_solid")

@prop
def room_bollard():
    """A low light at the terrace's edge, .62 m."""
    return [lathe([(0, .012), (.075, .012), (.078, .009), (.078, 0)], "room_steel", 28), lathe([(.050, .010), (.050, .480), (.046, .485)], "room_dark", 28), lathe([(.036, .485), (.036, .560)], "lamp", 20),
        *[lathe([(.034, y), (.052, y-.004), (.052, y-.007), (.034, y-.006)], "room_dark", 24) for y in (.503, .523, .543)], lathe([(0, .618), (.050, .616), (.056, .611), (.056, .566), (.050, .560), (0, .560)], "room_dark", 28), *screws([(.060*math.cos(a), .012, .060*math.sin(a)) for a in (.8, 2.37, 3.94, 5.51)], (0, 1, 0), .0065, "room_steel", 8)]

@prop
def room_stairs():
    """Steps on wheels up to the shuttle, five of .2 m, climbing +x from x = 0. Middle at z = 0."""
    out = []; side = [(-.06, .10), (.06, .10), (1.34, 1.02), (1.42, 1.02), (1.42, .86), (1.30, .86), (.18, .07), (-.06, .07)]
    for s in (-1, 1): out.append(slab(side, .010, "room_safety", .002, 1, "xy").move(z=s*.43)); out.append(sweep([(p[0], p[1], s*.420) for p in ((-.05, .085, 0), (.10, .085, 0), (1.32, .965, 0))], flat_bar(.020, .010, .002), "room_safety"))
    for i in range(5):
        x, y = .135+.27*i, .20*(i+1); deep = .27 if i < 4 else .30
        out += [refine(box((deep, .006, .840), (x, y-.003, 0), "room_tread", .001, 1, grain=X), .3), box((.006, .040, .840), (x-deep/2, y-.022, 0), "room_steel", .002, 1), bit((.028, .0025, .84), (x-deep/2+.016, y+.0008, 0), "room_safety", .0006)]
        for s in (-1, 1): out.append(box((deep-.04, .030, .004), (x, y-.022, s*.415), "room_steel", .001, 1))
    rails = {}
    for s in (-1, 1):
        z = s*.455; hand = bend([(-.03, .10, z), (-.03, 1.08, z), (.16, 1.12, z), (1.27, 1.95, z), (1.395, 1.95, z), (1.395, 1.00, z)], .07, 5)
        out.append(sweep(hand, [(.019*math.cos(math.tau*i/12), .019*math.sin(math.tau*i/12)) for i in range(12)], "room_safety"))
        out.append(cyl((-.03, .60, z), (1.395, 1.51, z), .011, "room_safety", sides=10)); out.append(cyl((.66, .52, z), (.66, 1.495, z), .013, "room_safety", sides=10))
        # Its legs, braced, on wheels at the back and pads at the front.
        out += [cyl((1.36, .13, s*.40), (1.36, .90, s*.40), .020, "room_safety", sides=12), cyl((.16, .10, s*.40), (1.36, .19, s*.40), .017, "room_safety", sides=12), cyl((.72, .15, s*.40), (1.34, .80, s*.40), .014, "room_safety", sides=10)]
        out += [cyl((1.36, .110, s*.372), (1.36, .110, s*.428), .110, "room_gasket", sides=24, bevel=.012), cyl((1.36, .110, s*.368), (1.36, .110, s*.432), .055, "room_steel", sides=18), cyl((.03, 0, s*.40), (.03, .016, s*.40), .045, "room_gasket", sides=18), cyl((.03, .016, s*.40), (.03, .12, s*.40), .011, "room_steel", sides=10)]
    for x, y in ((1.36, .19), (1.36, .85), (.16, .10)): out.append(cyl((x, y, -.40), (x, y, .40), .015, "room_safety", sides=10))
    out += [box((.012, .16, .30), (1.372, .52, 0), "room_solid", .003, 1), sheet("plate", (1.3795, .52, 0), -Z, Y)]
    return out

@prop
def room_cart():
    """A ground power cart, 1.5 by .84 m, its drawbar toward +x and its panel toward +z."""
    out = [refine(box((1.18, .62, .70), (-.10, .66, 0), "room_solid", .018, 3), .3), box((1.24, .07, .74), (-.10, .32, 0), "room_dark", .006, 1), refine(box((1.20, .020, .72), (-.10, .977, 0), "room_solid", .008, 2), .4)]
    for x in (-.50, .30):
        for s in (-1, 1): c = (x, .190, s*.33); out += [cyl((x, .190, s*.285), (x, .190, s*.395), .190, "room_gasket", sides=28, bevel=.022), cyl((x, .190, s*.300), (x, .190, s*.400), .098, "room_steel", sides=20, bevel=.006), cyl((x, .190, s*.395), (x, .190, s*.408), .030, "room_dark", sides=12)]
        out.append(cyl((x, .190, -.30), (x, .190, .30), .022, "room_dark", sides=10)); out.append(box((.06, .12, .52), (x, .255, 0), "room_dark", .004, 1))
    out += [sweep(bend([(.50, .30, 0), (.62, .27, 0), (.665, .27, 0)], .05, 3), flat_bar(.05, .03, .004), "room_safety"), sweep([(.690+.030*math.cos(a), .27, .030*math.sin(a)) for a in [math.tau*k/16 for k in range(16)]], ring(.010), "room_steel", closed=True)]
    # Air in at one end, the panel and the lead on its hook on the side.
    for k in range(9): out.append(box((.006, .012, .52), (.4945, .50+.040*k, 0), "room_dark", .002, 1).turn(30, Z, (.4945, .50+.040*k, 0)))
    out += [box((.44, .30, .010), (-.36, .76, .352), "room_dark", .003, 1), cyl((-.50, .84, .356), (-.50, .84, .364), .038, "room_steel", sides=20), cyl((-.39, .84, .356), (-.39, .84, .364), .038, "room_steel", sides=20), cyl((-.50, .84, .363), (-.50, .84, .3655), .032, "room_solid", sides=18), cyl((-.39, .84, .363), (-.39, .84, .3655), .032, "room_solid", sides=18), cyl((-.24, .83, .355), (-.24, .83, .372), .020, "room_ring", sides=16)]
    for k in range(4): out.append(cyl((-.50+.055*k, .72, .356), (-.50+.055*k, .72, .368), .010, ("room_steel", "room_steel", "room_safety", "room_steel")[k], sides=10))
    out.append(sheet("plate", (.28, .84, .3515))); out.append(sweep(bend([(.10, .74, .345), (.10, .74, .400), (.10, .77, .410)], .02, 3), flat_bar(.05, .008, .001), "room_steel"))
    for k in range(4): out.append(sweep([(.10+(.115+.006*k)*math.cos(a), .60+(.155+.006*k)*math.sin(a), .372+.012*(k % 3)) for a in [math.tau*i/22 for i in range(22)]], ring(.0105), "room_gasket", closed=True))
    out.append(box((1.18, .030, .003), (-.10, .425, .3525), "room_safety", .001, 1)); out.append(box((1.18, .030, .003), (-.10, .425, -.3525), "room_safety", .001, 1))
    out += [cyl((-.56, .98, -.22), (-.56, 1.06, -.22), .030, "room_steel", sides=16), lathe([(0, .050), (.026, .046), (.036, .030), (.038, 0)], "room_beacon", 18).move(.32, .987, 0)]
    return few(out, room_ring="room_beacon")

@prop
def room_chock():
    """Two chocks on a rope, either side of a wheel .64 m across at the origin that rolls along z."""
    out = []; w = [(-.075, 0), (.075, 0), (.075, .020), (.020, .105), (-.012, .105), (-.075, .035)]
    for s in (-1, 1):
        p = slab(w if s > 0 else [(-a, b) for a, b in w[::-1]], .44, "room_safety", .006, 2, "zy"); out.append(p.move(0, 0, s*.300))
        for x in (-.15, -.05, .05, .15): out.append(bit((.018, .0025, .070), (x, .0905 if s else 0, s*.345), "room_gasket", .001).turn(s*-57, X, (x, .072, s*.345)))
        out.append(cyl((.220, .055, s*.300), (.236, .055, s*.300), .014, "room_steel", sides=10))
    out.append(sweep(bend([(.232, .055, -.30), (.27, .008, -.22), (.31, .007, 0), (.27, .008, .22), (.232, .055, .30)], .06, 4), ring(.007), "room_paper")); return out

@prop
def room_tiedown():
    """A ring to lash to, in a pan let into the paving."""
    out = [lathe([(.062, .001), (.064, .004), (.088, .004), (.092, .001)], "room_steel", 28), lathe([(0, .0012), (.063, .0012)], "room_dark", 22), cyl((-.030, .006, 0), (.030, .006, 0), .008, "room_steel", sides=10)]
    out.append(sweep([(.040*math.cos(a), .010, .012+.034*math.sin(a)) for a in [math.tau*k/18 for k in range(18)]], ring(.0065), "room_steel", closed=True)); return out

@prop
def room_drain():
    """A metre of slot drain, along x, let into the paving."""
    return [bit((1.0, .003, .014), (0, .0005, 0), "room_gasket", 0)]+[bit((.997, .005, .006), (0, .0005, s*.010), "room_steel", .001) for s in (-1, 1)]+[bit((.004, .004, .015), (-.375+.25*k, .0005, 0), "room_steel", 0, Z) for k in range(4)]

# ---- the back of the building

@prop
def room_sconce():
    """A lamp on an outside wall that shines down it."""
    return [box((.12, .24, .012), (0, 0, .006), "room_dark", .002, 1), sweep([(0, -.13, .058), (0, .13, .058)], [(-.052, -.046), (.052, -.046), (.052, .046), (-.052, .046)], "room_dark"), box((.090, .004, .078), (0, -.1295, .058), "lamp", 0, 1), box((.110, .006, .098), (0, .131, .056), "room_dark", .001, 1)]

@prop
def room_service():
    """The cabinet the building's services come up in: .9 by .32 m and 1.35 high, against the wall at z = 0."""
    out = [refine(box((.90, 1.22, .30), (0, .71, .150), "room_powder", .006, 2), .4), box((.94, .10, .34), (0, .05, .165), "room_board", .008, 1), slab([(0, 1.330), (.335, 1.318), (.335, 1.338), (0, 1.362)], .94, "room_powder", .003, 1, "zy")]
    for s in (-1, 1):
        x = s*.2235; out.append(refine(box((.441, 1.150, .014), (x, .715, .306), "room_powder", .004, 2), .4))
        for k in range(8): out.append(box((.22, .005, .012), (x, .245+.024*k, .3145), "room_powder", .001, 1).turn(28, X, (x, .245+.024*k, .3145))); out.append(bit((.22, .010, .0015), (x, .236+.024*k, .3138), "room_gasket", 0))
        for y in (.30, .72, 1.14): out.append(cyl((s*.447, y-.03, .312), (s*.447, y+.03, .312), .007, "room_steel", sides=10))
    out += [box((.024, .120, .010), (.036, .78, .318), "room_steel", .003, 1), box((.012, .080, .016), (.036, .77, .330), "room_steel", .003, 1), sheet("plate", (-.22, 1.10, .3142))]
    for x in (-.30, -.22): out.append(cyl((x, 1.33, .06), (x, 2.60, .06), .013, "room_steel", sides=10)); out.append(box((.05, .020, .05), (x, 2.0, .045), "room_steel", .002, 1))
    return out

@prop
def room_pipe():
    """A rainwater pipe down a wall at z = 0, 3.1 m from its hopper to its shoe."""
    out = [refine(cyl((0, .16, .062), (0, 2.80, .062), .038, "room_zinc", sides=16), .6), sweep(bend([(0, .20, .062), (0, .10, .062), (0, .045, .150)], .04, 5), [(.038*math.cos(math.tau*i/14), .038*math.sin(math.tau*i/14)) for i in range(14)], "room_zinc")]
    out.append(slab([(-.12, 3.06), (.12, 3.06), (.12, 2.93), (.045, 2.78), (-.045, 2.78), (-.12, 2.93)][::-1], .14, "room_zinc", .003, 1, "xy").move(z=.075)); out.append(box((.26, .014, .160), (0, 3.063, .078), "room_zinc", .003, 1))
    for y in (.55, 1.50, 2.45): out += [lathe([(.039, -.016), (.0425, -.016), (.0425, .016), (.039, .016)], "room_zinc", 16).move(0, y, .062), box((.030, .024, .030), (0, y, .014), "room_zinc", .002, 1)]
    return out

@prop
def room_stand():
    """The stand's number on a plate, clamped to the rail at the origin."""
    w = CELLS["stand"][2]/SHEET
    return [box((w+.01, w+.01, .006), (0, 0, .012), "room_dark", .002, 1), sheet("stand", (0, 0, .0156))]+[cyl((x, y, .010), (x, y, .019), .009, "room_steel", sides=10) for x in (-.105, .105) for y in (-.105, .105)]

@prop
def room_sign():
    """The room's name on a plate, stood off the wall at the origin."""
    w, h = CELLS["sign"][2]/SHEET, CELLS["sign"][3]/SHEET
    return [box((w, h, .006), (0, 0, .021), "room_dark", .001, 1), sheet("sign", (0, 0, .0245))]+[cyl((x, 0, 0), (x, 0, .020), .008, "room_steel", sides=10) for x in (-.24, .24)]

main()

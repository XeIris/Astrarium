"""What the museum's rockets and exhibits are made with, on top of town_kit.py: turned hulls with roll patterns, engine bells, crumpled
foil, pipes, lettering of strokes, and the plinths, rails and panels that stand round them. The outlines of the rockets are rows of
sim/expedition/town_sights.gd, which the plain solids are drawn from too."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import json, re
from town_kit import *
from town_kit import _part, _box
from kit import sweep as _sweep

ROWS = (HERE/"../../sim/expedition/town_sights.gd").read_text()
def told(name):
    """A constant of town_sights.gd, whose rows are written so that JSON reads them too."""
    body = re.search(r"^const "+name+r" := (.*?)^(?=\S)(?![\]}])", ROWS+"\nend", re.S | re.M).group(1)
    return json.loads(re.sub(r",(\s*[\]}])", r"\1", re.sub(r"#(?![0-9a-f]{6}).*", "", body)))

WHITE, PALE, BLACK, GREY, STEEL, DARKER = "enamel#d8d5cf", "enamel#c9c7c0", "enamel#2a2c2f", "enamel#8d9193", "steel#a9aeb2", "steel#5c6064"
def paint(hex_, of="enamel"): return of+"#"+hex_

# ---- turned things

def _rings(profile, sides, a0, a1):
    n = max(1, round(sides*(a1-a0)/360)); full = a1-a0 > 359.9
    at = lambda r, y, i: (r*math.sin(math.radians(a0+(a1-a0)*i/n)), y, r*math.cos(math.radians(a0+(a1-a0)*i/n)))
    # Angles run from +z toward +x, so that a pattern begins on the side that is seen first.
    return [[at(r, y, i), at(r, y, i+1 if not full else (i+1) % n), at(s, z, i+1 if not full else (i+1) % n), at(s, z, i)] for (r, y), (s, z) in zip(profile, profile[1:]) for i in range(n)]

def turned(profile, mat, sides=32, light=None, a0=0., a1=360., smooth=50., thin=None):
    """(radius, height) points turned about +y: a face looks outward where they go up and inward where they go down. The lighter model has
    `light` sides, and the points of `thin` if those are fewer."""
    p = _part(_rings(profile, sides, a0, a1), mat, Y, smooth); light = light or max(8, sides//3)
    if light < sides or thin: p.mid = _part(_rings(thin or profile, light, a0, a1), mat, Y, smooth); p.mid.piece = p.piece
    return p

def quarters(profile, mats, sides=32, light=None, turn=0., thin=None, n=4):
    """The same in `n` sectors that take the paints by turns, or whole in one."""
    if len(mats) == 1: return [turned(profile, mats[0], sides, light, thin=thin)]
    return [turned(profile, mats[k % len(mats)], sides, light, turn+360/n*k, turn+360/n*(k+1), thin=thin) for k in range(n)]

def ribbed(r0, y0, r1, y1, mats, ribs=72, deep=.05, turn=0., light=16, n=4):
    """Sheet with stringers along it, as between two tanks; plain from further off."""
    out = []; parts = n if len(mats) > 1 else 1
    for k in range(parts):
        wide = 360./parts; a, n = turn+wide*k, ribs//parts; faces = []
        at = lambda r, y, i: (((r+deep*(i % 2))*math.sin(math.radians(a+wide*i/(2*n)))), y, (r+deep*(i % 2))*math.cos(math.radians(a+wide*i/(2*n))))
        for i in range(2*n): faces.append([at(r0, y0, i), at(r0, y0, i+1), at(r1, y1, i+1), at(r1, y1, i)])
        out += fine(_part(faces, mats[k % len(mats)], Y, 15.))+coarse(turned([(r0+deep*.5, y0), (r1+deep*.5, y1)], mats[k % len(mats)], light, light, a, a+wide))
    return out

def band(r, y, high, mat, out=.02, sides=32, light=0):
    """A flat ring round a hull, such as a joint. The lighter model has it only if it says with how many sides."""
    p = turned([(r+out, y), (r+out, y+high)] if out < .03 else [(r, y), (r+out, y+min(out, high*.3)), (r+out, y+high-min(out, high*.3)), (r, y+high)], mat, sides, light or sides, smooth=30.)
    return p if light else fine(p)[0]

def hoop(r, tube, y, mat, sides=28, round_=6):
    """A pipe bent to a ring."""
    f = [[(( r+tube*math.cos(b))*math.sin(a), y+tube*math.sin(b), (r+tube*math.cos(b))*math.cos(a)) for a, b in ((p, q), (s, q), (s, t), (p, t))]
         for p, s in [(math.tau*i/sides, math.tau*(i+1)/sides) for i in range(sides)] for q, t in [(math.tau*j/round_, math.tau*(j+1)/round_) for j in range(round_)]]
    return _part(f, mat, X, 60.)

def ball(r, mat, at=(0, 0, 0), sides=20, rings=10, light=8, low=0., high=180.):
    """A sphere, or as much of it as is between two angles from its foot."""
    p = lambda n: [(r*math.sin(math.radians(low+(high-low)*i/n)), -r*math.cos(math.radians(low+(high-low)*i/n))) for i in range(n+1)]
    return turned(p(rings), mat, sides, light, thin=p(max(3, light//2))).move(*at)

def hull(rows, sides=32, light=12, of="enamel", lift=0., turn=0., ribs=0, deep=.05):
    """A rocket's skin from its rows [foot, radius, top, radius, paint, more paints that its quarters take by turns, or the sectors of
    "by45" or "by22", "ribs"]."""
    out = []; run = []; mats = None; sectors = 4
    def lay():
        if run: out.extend(quarters([(r, y+lift) for r, y in run], mats, sides, light, turn, thin=[(r, y+lift) for r, y in ([run[0]]+run[1:-1][1::2]+[run[-1]] if len(run) > 5 else run)], n=sectors))
    for row in rows:
        y0, r0, y1, r1 = row[:4]; paints = [of+"#"+p for p in row[4:] if p not in ("ribs", "by45", "by22")]; n = 8 if "by45" in row[4:] else 16 if "by22" in row[4:] else 4
        if "ribs" in row[4:]: lay(); run = []; mats = None; out += ribbed(r0, y0+lift, r1, y1+lift, paints, ribs or max(24, int(r0*14)//8*8), deep, turn, light, n); continue
        if paints == mats and n == sectors and run and abs(run[-1][0]-r0) < 1e-6 and abs(run[-1][1]-y0) < 1e-6: run.append((r1, y1))
        else: lay(); run = [(r0, y0), (r1, y1)]; mats = paints; sectors = n
    lay(); return out

def contour(throat, exit_, long, n=10, sharp=.55):
    """Half of a bell's section from its exit up to its throat, its foot at 0."""
    return [(throat+(exit_-throat)*((1-i/n)**sharp), long*i/n) for i in range(n+1)]

def bell(throat, exit_, long, mat=DARKER, inside="enamel#4a4138", sides=28, light=10, n=9, hoops=0, chamber=True, wall=.025):
    """An engine's nozzle, open below, whose exit is at 0."""
    c = contour(throat, exit_, long, n); thin = contour(throat, exit_, long, 3); top = [(throat*1.35, long+throat*.9), (throat*1.5, long+throat*2.6), (throat*1.1, long+throat*3.2), (0, long+throat*3.2)] if chamber else []
    out = [turned(c+top, mat, sides, light, thin=thin+top[1:]), turned([(max(r-wall, .02), y) for r, y in reversed(c)], inside, sides, light, thin=[(max(r-wall, .02), y) for r, y in reversed(thin)])]
    out += [turned([(exit_-wall, 0), (exit_, 0)], mat, sides, light)]
    for i in range(hoops): r, y = c[1+i*(n-2)//max(hoops, 1)]; out += fine(hoop(r+.008, max(.012, exit_*.012), y, mat, sides, 5))
    return out

# ---- pipes, sheets and foil

def pipe(points, r, mat=STEEL, sides=8, round_=0., light=4, steps=3):
    """A tube along points, its corners rounded to `round_`."""
    way = bend(points, round_, steps) if round_ else points; shape = lambda n: [(r*math.cos(math.tau*i/n), r*math.sin(math.tau*i/n)) for i in range(n)]
    p = _sweep(way, shape(sides), mat); p.mid = _sweep(points, shape(light), mat); p.mid.piece = p.piece; return p

def strut(a, b, r, mat=STEEL, sides=6): return pipe([a, b], r, mat, sides, light=3)

def plate(points, mat, thick=0.):
    """A flat or bent sheet seen from both sides, its corners anticlockwise from the side it is thickest toward."""
    n = _normal(points)*thick*.5; a, b = [tuple(Vector(p)+n) for p in points], [tuple(Vector(p)-n) for p in points]
    return _part([a, b[::-1]]+([[a[i], b[i], b[(i+1) % len(a)], a[(i+1) % len(a)]] for i in range(len(a))] if thick else []), mat, None, 20.)

def _normal(points):
    n = Vector((0, 0, 0)); p = [Vector(q) for q in points]
    for a, b in zip(p, p[1:]+p[:1]): n += a.cross(b)
    return n.normalized()

def fin(poly, thick, mat, edge=.25):
    """A fin in the plane of x (outward) and y whose section is a flat wedge: full in the middle and sharp along its rim."""
    c = Vector((sum(x for x, _ in poly)/len(poly), sum(y for _, y in poly)/len(poly), 0)); rim = [Vector((x, y, 0)) for x, y in poly]; core = [p.lerp(c, edge) for p in rim]; h = Vector((0, 0, thick/2)); m = len(poly)
    if _normal(rim).z < 0: rim.reverse(); core.reverse()
    f = [[p+h for p in core], [p-h for p in reversed(core)]]
    for i in range(m): j = (i+1) % m; f += [[rim[i], rim[j], core[j]+h, core[i]+h], [rim[j], rim[i], core[i]-h, core[j]-h]]
    return _part([[tuple(p) for p in g] for g in f], mat, None, 8.)

def banded(part, bands):
    """A part cut across at heights, each piece in its own paint: rows of [how far up it goes, paint]."""
    out = []; low = -1e3
    for high, mat in bands:
        p = _copy_of(part); p.mat = mat; full = [p]+([_copy_of(part.mid)] if hasattr(part, "mid") else [])
        for q in full:
            q.mat = mat
            for y, up in ((low, -1), (high, 1)): bmesh.ops.bisect_plane(q.bm, geom=q.bm.verts[:]+q.bm.edges[:]+q.bm.faces[:], plane_co=(0, y, 0), plane_no=(0, up, 0), clear_outer=True)
        if len(full) > 1: p.mid = full[1]; p.mid.piece = p.piece
        out.append(p); low = high
    return out

def around(parts, n, turn=0., over=360.):
    """Copies of parts that were made on the +x side, set round +y."""
    out = []
    for k in range(n): out += [p.copy().turn(turn+over*k/n) for p in flat(parts)]
    return out

def foil(part, seed=0, amp=.03, cut=.35):
    """The same part wrapped in blankets of foil: creased all over near by, smooth from further off."""
    r = random.Random(seed); part.mid = _copy_of(part)
    refine(part, cut); bmesh.ops.triangulate(part.bm, faces=part.bm.faces)
    for v in part.bm.verts: v.co += Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1)))*amp
    part.smooth = 1.; return part

def _copy_of(p): q = Part(p.bm.copy(), p.mat, p.grain, p.smooth); q.piece = p.piece; return q

def wrapped(parts, r, y=0., turn=0.):
    """Parts lying in the plane of x and y bent round a hull of radius r."""
    out = flat(parts)
    for p in out:
        for q in [p]+([p.mid] if hasattr(p, "mid") else []):
            for v in q.bm.verts: a = v.co.x/r; k = r+v.co.z; v.co = Vector((k*math.sin(a), v.co.y+y, k*math.cos(a)))
            bmesh.ops.rotate(q.bm, verts=q.bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(turn), 3, Y))
    return out

def leaned(parts, out_, lean, turn):
    """A booster made upright: its head leant toward the middle, stood `out_` from it, and turned round it."""
    for p in flat(parts): p.turn(lean, Z).move(out_, 0, 0).turn(turn)
    return parts

# ---- lettering, as strokes of one width on a cell of 4 by 6

GLYPHS = {"A": "00 04 26 44 40,02 42", "B": "33 03,00 06 36 45 44 33 42 41 30 00", "C": "45 36 16 05 01 10 30 41", "D": "00 06 26 44 42 20 00", "E": "46 06 00 40,03 33", "F": "46 06 00,03 33",
          "G": "45 36 16 05 01 10 30 41 43 23", "H": "00 06,40 46,03 43", "I": "20 26", "J": "46 41 30 10 01", "K": "00 06,46 03 40", "L": "06 00 40", "M": "00 06 23 46 40", "N": "00 06 40 46",
          "O": "01 05 16 36 45 41 30 10 01", "P": "00 06 36 45 44 33 03", "Q": "01 05 16 36 45 41 30 10 01,22 40", "R": "00 06 36 45 44 33 03,23 40", "S": "45 36 16 05 04 13 33 42 41 30 10 01",
          "T": "06 46,26 20", "U": "06 01 10 30 41 46", "V": "06 20 46", "W": "06 10 24 30 46", "X": "00 46,06 40", "Y": "06 23 46,23 20", "Z": "06 46 00 40", "\u042e": "00 06,03 13,13 15 26 36 45 41 30 20 11 13",
          "0": "01 05 16 36 45 41 30 10 01", "1": "15 26 20,10 30", "2": "05 16 36 45 44 00 40", "3": "05 16 36 45 44 33 42 41 30 10 01,13 33", "4": "30 36 02 42", "5": "46 06 03 33 42 41 30 10 01",
          "6": "45 36 16 05 01 10 30 41 42 33 03", "7": "06 46 10", "8": "13 04 05 16 36 45 44 33 42 41 30 10 01 02 13 33", "9": "43 13 04 05 16 36 45 41 30 10 01",
          "-": "13 33", ".": "20 20", ",": "20 1.", "/": "00 46", ":": "21 21,24 24", "+": "13 33,22 24", "'": "26 25", "(": "36 25 21 30", ")": "16 25 21 10"}

def letters(words, high, mat, x=0., y=0., z=.006, middle=False, weight=.75, split=9.):
    """A line of words in the plane of x and y, `high` metres from foot to head, starting at x. Strokes are cut where they run on for more than
    `split` metres, or they would sink into the hull they are bent round."""
    k = high/6; faces = []; at = 0.; w = weight*k/2
    for ch in words.upper():
        if ch == " ": at += 3.4*k; continue
        narrow = ch in "I1.,:'()"
        for line in GLYPHS.get(ch, "00 06 46 40 00").split(","):
            pts = [Vector((int(p[0])-(1 if narrow else 0), int(p[1]) if p[1] != "." else -1, 0))*k for p in line.split()]
            for a, b in zip(pts, pts[1:]):
                d = (b-a).normalized() if (b-a).length > 1e-9 else X; n = Vector((-d.y, d.x, 0))*w; a, b = a-d*w, b+d*w
                m = max(1, math.ceil(abs(b.x-a.x)/split)); faces += [[tuple(p+Vector((at, 0, 0))) for p in (a.lerp(b, i/m)-n, a.lerp(b, (i+1)/m)-n, a.lerp(b, (i+1)/m)+n, a.lerp(b, i/m)+n)] for i in range(m)]
        at += (2.6 if narrow else 5.4)*k
    at -= 1.4*k; p = _part(faces, mat, X, 5.); return p.move(x-(at/2 if middle else 0), y, z)

def lines(rows, x, y, high, mat, pitch=1.65, z=.006): return [letters(row, high, mat, x, y-high-i*high*pitch, z) for i, row in enumerate(rows) if row]

def stacked(words, high, mat, r, top, turn, pitch=1.28, weight=1.):
    """Letters one under another down a hull, as rockets are lettered."""
    return wrapped([letters(ch, high, mat, 0, -high-i*high*pitch, .012, True, weight, math.sqrt(.07*r)) for i, ch in enumerate(words) if ch != " "], r, top, turn)

# ---- what stands round an exhibit

def lectern(title, rows, silhouette=None, mat="render#24303a", ink="render#e4e0d4", wide=1.16, tall=.66):
    """A sloping panel that she reads standing before it: its front is at z = 0 and its foot at y = 0."""
    face = [_part([[(-wide/2, 0, 0), (wide/2, 0, 0), (wide/2, tall, 0), (-wide/2, tall, 0)]], mat), box((wide+.03, tall+.03, .03), (0, tall/2, -.0215), "steel#8f959a", bevel=.006, segments=1)]
    left = -wide/2+.05
    if silhouette:
        top = max(row[2] for row in silhouette); k = (tall-.16)/top; cx = -wide/2+.15; left = -wide/2+.30
        for y0, r0, y1, r1, *_ in silhouette: face += fine(_part([[(cx-r0*k, .06+y0*k, .006), (cx+r0*k, .06+y0*k, .006), (cx+r1*k, .06+y1*k, .006), (cx-r1*k, .06+y1*k, .006)]], ink))
        # Somebody beside it, to scale.
        face += fine(_part([[(cx+.085, .06, .006), (cx+.085+.5*k, .06, .006), (cx+.085+.5*k, .06+1.7*k, .006), (cx+.085, .06+1.7*k, .006)]], "render#d08a4c"))
    room = wide/2-.05-left; size = min(.062, room/(len(title)*.9)*1.0)
    face += fine([letters(title, size, "render#e2b46a", left, tall-.055-size)]+lines(rows, left, tall-.155, .0245, ink, 1.75))
    for p in flat(face): p.turn(-52, X).move(0, .80, -.02)
    return face+[box((.10, .86, .06), (0, .43, -.32), "steel#7c8388", bevel=.008, segments=1), box((.42, .02, .34), (0, .012, -.30), "steel#7c8388", bevel=0)]+fine([box((.40, .05, .24), (0, .80, -.29), "steel#7c8388", bevel=0)])
LECTERN = 1.2

def low_rail(corners, y=0., high=.52, mat="steel#8f959a", every=1.6, closed=True):
    """Two bars on short posts round something, corners in x and z."""
    out = []; ends = list(zip(corners, corners[1:]+corners[:1])) if closed else list(zip(corners, corners[1:]))
    for (a, b), (c, d) in ends:
        n = max(1, round(math.hypot(c-a, d-b)/every)); out += [box_between((a, y+high-.03, b), (c, y+high-.03, d), .045, .045, mat), fine(box_between((a, y+high*.5, b), (c, y+high*.5, d), .018, .018, mat))]
        for i in range(n): p = box((.04, high, .04), (a+(c-a)*i/n, y+high/2, b+(d-b)*i/n), mat, bevel=0); out += [p] if i % 2 == 0 else fine(p)
    return out

def plinth(half, high=.45, z=0., mat="granite#a39c90", cap="granite#8a8378", light=True):
    """A slab with a worn stone rim and a line of light under its lip, its middle at z."""
    out = [_box((2*half-.10, high+.5, 2*half-.10), (0, (high-.10)/2-.25-.03, z), mat, 0), box((2*half, .10, 2*half), (0, high-.05, z), cap, bevel=.02, segments=1), _part([[(-half+.35, high+.006, z+half-.35), (half-.35, high+.006, z+half-.35), (half-.35, high+.006, z-half+.35), (-half+.35, high+.006, z-half+.35)]], "setts#9a958b")]
    if light: out += fine([box((2*half-.5 if t % 2 == 0 else .02, .02, .02 if t % 2 == 0 else 2*half-.5), ((0, half-.045, 0, -half+.045)[t], high-.115, z+(half-.045, 0, -half+.045, 0)[t]), "lamp", bevel=0) for t in range(4)])
    return out+moved(low_rail([(-half+.14, half-.14), (half-.14, half-.14), (half-.14, -half+.14), (-half+.14, -half+.14)], high, .46, every=max(1.6, half*.22)), z=z)

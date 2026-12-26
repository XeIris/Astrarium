"""The yards where crews practise: grey ground with two landers and a gantry that carries most of one's weight, and red ground with a base on it."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from town_sights_front import *
from town_sights_front import _blade
from town_sights_hall import _side, _normal_of, _facing
from town_kit import _part, _box

MOON_LIES, MARS_LIES, MOON_ROCKS, MARS_ROCKS, MOON_LANDERS, GANTRY = [told(n) for n in ("MOON_LIES", "MARS_LIES", "MOON_ROCKS", "MARS_ROCKS", "MOON_LANDERS", "GANTRY")]
DOMES, TUNNELS, GREENHOUSE, MARS_CAR = [told(n) for n in ("DOMES", "TUNNELS", "GREENHOUSE", "MARS_CAR")]
HIDE, BONE, SHADE, DARK_, ORANGE = "render#d8d3c8", "enamel#d3cfc5", "enamel#8f9294", "enamel#33383c", "enamel#c0682c"

def lie(rows, x, z):
    """How high the ground is there, as TownSights._lie has it."""
    u, v = min(max((x+165)/30, 0), 10.999), min(max(-z/30, 0), 13.999); a, b = rows[int(v)], rows[int(v)+1]; i = int(u); f, g = u % 1, v % 1
    return (a[i]+(a[i+1]-a[i])*f)*(1-g)+(b[i]+(b[i+1]-b[i])*f)*g

def rock(row, lies, tones, seed):
    """A boulder with flat faces and sharp corners, sunk in a skirt of its own dust."""
    x, z, wide, high = row; r = random.Random(seed); y = lie(lies, x, z); cuts = []
    while len(cuts) < 13:
        n = Vector((r.gauss(0, 1), r.gauss(0, .8), r.gauss(0, 1))).normalized(); cuts.append((n, r.uniform(.70, .95)))
    def make(detail):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.)
        for v in bm.verts:
            p = v.co.copy()
            for n, d in cuts:
                over = p.dot(n)-d
                if over > 0: p -= n*over
            v.co = Vector((p.x*wide*1.04, p.y*high*(.98 if p.y > 0 else .35), p.z*wide*1.04))
        return Part(bm, tones[seed % len(tones)], None, 24.).move(x, y, z)
    p = make(3 if wide > 1.4 else 2); p.mid = make(1); p.mid.piece = p.piece
    skirt = turned([(wide*1.13, -.05), (wide*1.0, .06), (wide*.7, .16)], tones[-1], 16, 8).move(x, y, z); return [p, skirt]

def hut(x0, z0, w, d, top, lies, name, doors, tone, wide_door=None):
    """A long shed for lockers and suits: ribbed sheet over a concrete foot, a band of windows, a porch on posts of timber, its name."""
    z1 = z0+d; cx = x0+w/2; low = min(lie(lies, x, z) for x in (x0, x0+w) for z in (z0, z1)); base = lie(lies, cx, z1); out = []; wall = Wall("own", w, "store", cell=(4., 3.), foot=0., on=(0, 1, 0, 1)); lab = Wall("own", w, "lab", cell=(4., 3.), foot=0., on=(0, 1, 0, 1))
    holes = [rect(a-.6, a+.6, base-.02, base+2.2) for a in doors]; bays = [a for a in [-w/2+2.6+4*i for i in range(int((w-3)/4))] if all(abs(a-b) > 2.3 for b in doors) and (wide_door is None or abs(a-wide_door) > 4.2)]
    holes += [rect(a-1.3, a+1.3, base+1.1, base+2.5) for a in bays]
    if wide_door is not None: holes += [rect(wide_door-2.2, wide_door+2.2, base-.02, base+3.8)]
    front = sheet(rect(-w/2, w/2, low-1, top), holes, tone, 0., .16, reveal="enamel#c8c4ba")
    p = front[0]; p.mid = Part(p.bm.copy(), p.mat, p.grain, p.smooth); p.mid.piece = p.piece; refine(p, 3.); bmesh.ops.triangulate(p.bm, faces=p.bm.faces)
    for a in doors: front += [box((1.2, 2.2, .05), (a, base+1.09, -.12), ORANGE, bevel=.006, segments=1), pane(rect(a-.22, a+.22, base+1.2, base+1.9), lab, -.085), box((1.5, .06, .26), (a, base+.0, .13), "concrete#a9a49a", bevel=0)]+fine([box((.05, .30, .06), (a+.44, base+1.05, -.07), "steel#b9bfc2", bevel=.008, segments=1), box((1.1, .22, .01), (a, base+.16, -.088), "steel#8f959a", bevel=0)])
    for a in bays: front += [pane(rect(a-1.3, a+1.3, base+1.1, base+2.5), lab, -.14)]+bars(a-1.3, a+1.3, base+1.1, base+2.5, -.10, "enamel#3c464d", .05, .05, 2, 1)
    if wide_door is not None: front += [box((4.4, 3.8, .06), (wide_door, base+1.88, -.13), "enamel#7d8386", bevel=0)]+fine([box((4.4, .03, .03), (wide_door, base+.2+.25*i, -.09), "enamel#666c6f", bevel=0) for i in range(15)])
    # Ribs of the sheet, in the full model only.
    ribs_ = lambda length, skip: fine([box((.05, top-base-2.9, .035), (-length/2+.25+.5*i, (top+base+2.9)/2, .016), tone, bevel=0) for i in range(int(length/.5))]+[box((.05, 2.6, .035), (-length/2+.25+.5*i, base+1.5, .016), tone, bevel=0) for i in range(int(length/.5)) if not any(abs(-length/2+.25+.5*i-c) < h for c, h in skip)])
    front += ribs_(w, [(a, .75) for a in doors]+[(a, 1.45) for a in bays]+([(wide_door, 2.35)] if wide_door is not None else []))
    out += moved(front, cx, 0, z1)
    out += moved([quad((-w/2, low-1, 0), (w/2, low-1, 0), (w/2, top, 0), (-w/2, top, 0), tone, Z)]+ribs_(w, []), cx, 0, z0, 180)
    for s in (-1, 1): out += moved([quad((-d/2, low-1, 0), (d/2, low-1, 0), (d/2, top, 0), (-d/2, top, 0), tone, Z)]+ribs_(d, []), cx+s*w/2, 0, (z0+z1)/2, 90*s)
    out += [quad((x0, top-.12, z1), (x0+w, top-.12, z1), (x0+w, top-.12, z0), (x0, top-.12, z0), "felt#8b8780", Y)]+[box((w+.12, .34, .12), (cx, top-.05, z), "enamel#c8c4ba", bevel=0) for z in (z0, z1)]+[box((.12, .34, d+.12), (x, top-.05, (z0+z1)/2), "enamel#c8c4ba", bevel=0) for x in (x0, x0+w)]
    r = random.Random(int(w)); out += [p for i in range(3) for p in [box((1.8, .9, 1.4), (x0+w*(.25+.25*i), top+.40, (z0+z1)/2+r.uniform(-2, 2)), "enamel#9da3a5", bevel=.02, segments=1)]+fine(cyl((x0+w*(.25+.25*i), top+.86, (z0+z1)/2), (x0+w*(.25+.25*i), top+.92, (z0+z1)/2), .5, "enamel#3c464d", sides=16, bevel=0))]
    # The porch is a shelf from the wall, so that nothing stands before the doors.
    a, b = min(doors)-1.6, max(doors)+1.6; out += moved([box((b-a, .12, 1.3), ((a+b)/2, base+2.95, .66), "boards#b98a55", bevel=.012, segments=1, grain=X)]+[strut((c, base+3.7, .03), (c, base+3.02, 1.2), .025, "enamel#3c464d", 5) for c in (a+.3, b-.3)]+fine([box((b-a-.4, .02, .05), ((a+b)/2, base+2.88, .7), "lamp", bevel=0)]), cx, 0, z1)
    return out+moved([sign(name, (a+b)/2-4.1, (a+b)/2+4.1, base+3.86, base+4.62, .075, "enamel#24303a"), box((8.4, .84, .05), ((a+b)/2, base+4.24, .045), "enamel#24303a", bevel=0)], cx, 0, z1), base

@prop
def moon():
    out = []; tones = ["concrete#8d8a84", "concrete#7f7c77", "concrete#989590", "render#8b8780"]
    for i, (x, z, turn) in enumerate(MOON_LANDERS): out += moved(module(40+i), x, lie(MOON_LIES, x, z), z, turn)
    out += moved(lrv(), -50, lie(MOON_LIES, -50, -160), -160, 90)
    for i, row in enumerate(MOON_ROCKS): out += rock(row, MOON_LIES, tones, i)
    # What they carry out of the first lander and set down, all of it low: a seismometer, mirrors for a laser, a dish for the Sun's wind, a flag.
    g = lambda x, z: lie(MOON_LIES, x, z); y = g(-52, -141)
    out += [turned([(.17, .02), (.19, .10), (.13, .24), (0, .27)], GOLD, 18, 8).move(-52, y, -141), box((.62, .012, .30), (-52.5, y+.16, -141), "enamel#25324a", bevel=0).turn(28, Z, (-52.5, y+.16, -141)), box((.62, .012, .30), (-51.5, y+.16, -141), "enamel#25324a", bevel=0).turn(-28, Z, (-51.5, y+.16, -141)), turned([(.75, .008), (0, .008)], SILVER, 24, 8).move(-52, y, -141)]
    y = g(-56, -138.6); out += [box((.62, .10, .62), (-56, y+.20, -138.6), SILVER, bevel=.01, segments=1).turn(-24, X, (-56, y+.20, -138.6))]+fine([cyl((-56.2+.133*i, y+.245+.055*j, -138.36-.122*j), (-56.2+.133*i, y+.262+.055*j, -138.35-.122*j), .045, "glass", sides=8, bevel=0) for i in range(4) for j in range(3)])
    # Two trestles, a beam as a truss with a walk along it, and the car that follows whoever hangs from it.
    x0, x1, gz, top = GANTRY["x0"], GANTRY["x1"], GANTRY["z"], GANTRY["high"]; yellow = "enamel#c98a2c"
    for x in (x0, x1):
        foot = g(x, gz); at = lambda t, s, e: (x+e*(.55-.15*t), foot+(top-foot)*t, gz+s*(5-4.2*t))
        for s in (-1, 1):
            out += [strut(at(0, s, e), at(1, s, e), .12, yellow, 6) for e in (-1, 1)]+[box((2., .84, 2.), (x, foot+.02, gz+s*5), "concrete#a9a49a", bevel=.03, segments=1), box((1.5, .06, .6), (x, foot+.47, gz+s*5), DARK_, bevel=0)]
            for k in range(8): t, u = k/8, (k+1)/8; out += fine(strut(at(t, s, -1 if k % 2 else 1), at(u, s, 1 if k % 2 else -1), .05, yellow, 5))+[strut(at(u, s, -1), at(u, s, 1), .05, yellow, 5)]
        for t in (.25, .5, .75): out += [strut(at(t, -1, e), at(t, 1, e), .08, yellow, 6) for e in (-1, 1)]
        for a, b in ((.25, .5), (.5, .75), (.75, 1.)): out += [strut(at(a, -1, 0), at(b, 1, 0), .05, yellow, 5), strut(at(a, 1, 0), at(b, -1, 0), .05, yellow, 5)]
    n = 26; bx = lambda i: x0-1+(x1-x0+2)*i/n; low, high = top+.06, top+1.54
    for dz in (-.62, .62):
        out += [box((x1-x0+2, .16, .16), ((x0+x1)/2, y, gz+dz), yellow, bevel=0) for y in (low, high)]+[strut((bx(i), low if i % 2 else high, gz+dz), (bx(i+1), high if i % 2 else low, gz+dz), .05, yellow, 5) for i in range(n)]
    out += fine([strut((bx(i), high, gz-.62), (bx(i), high, gz+.62), .04, yellow, 4) for i in range(n+1)]+[strut((bx(i), low, gz-.62 if i % 2 else gz+.62), (bx(i+1), low, gz+.62 if i % 2 else gz-.62), .04, yellow, 4) for i in range(n)])+[box((x1-x0+1, .03, .5), ((x0+x1)/2, high+.09, gz), "steel#8f959a", bevel=0)]+low_rail([(x0-.6, gz-.3), (x1+.6, gz-.3)], high+.1, .9, yellow, 5., False)
    c = 10.2; y = g(c, gz); out += [box((2.2, .46, 1.7), (c, top-.32, gz), BONE, bevel=.03, segments=1), cyl((c-.5, top-.62, gz), (c+.5, top-.62, gz), .20, DARK_, sides=16, bevel=0), box((2.3, .10, 1.8), (c, top-.60, gz), DARK_, bevel=0), box((.7, .5, .5), (c+1.2, top-.25, gz+.7), ORANGE, bevel=.02, segments=1)]+[cyl((c+sx*.9, top+.02, gz+sz*.62), (c+sx*.9, top-.12, gz+sz*.62), .10, DARK_, sides=10, bevel=0) for sx in (-1, 1) for sz in (-1, 1)]
    # Let down as far as a tall person's head, its straps and its ring of canvas wait to be put on.
    h = y+3.5; out += [strut((c, top-.6, gz), (c, h, gz), .014, "steel#c9ced1", 5), box((.95, .07, .09), (c, h, gz), BONE, bevel=.01, segments=1), cyl((c, h+.03, gz), (c, h+.22, gz), .05, ORANGE, sides=10)]+[strut((c+s*.44, h-.03, gz), (c+s*.23, h-1.05, gz+f*.10), .016, ORANGE, 4) for s in (-1, 1) for f in (-1, 1)]+[hoop(.23, .035, h-1.1, "render#d9d3c2", 20, 6).move(c, 0, gz)]+[pipe([(c+s*.20, h-1.12, gz+.08), (c+s*.16, h-1.5, gz), (c+s*.10, h-1.12, gz-.10)], .022, ORANGE, 5, .08) for s in (-1, 1)]
    # Two huts: where they dress, and where the tools are.
    a, base = hut(60., -36., 30., 16., 6., MOON_LIES, "Moon Yard", [-1.5, 1.5], "enamel#b9b6ae"); out += a
    b, base2 = hut(-130., -40., 50., 22., 7., MOON_LIES, "Workshop", [4., 7.], "enamel#a5a8a6", -14.); out += b
    # A low Sun for them: a lens as wide as a door, on a mast.
    x, z = -110., -120.; y = g(x, z); out += [box((2.2, 1.9, 2.2), (x, y-.05, z), "concrete#a9a49a", bevel=.04, segments=1)]+moved(lattice(.30, y+.9, .24, y+12.9, 9, .035, SHADE), x, 0, z)
    head = [box((1.5, 3.0, 3.2), (0, 0, 0), DARK_, bevel=.06, segments=1), turned([(1.36, 0), (1.42, .16), (1.30, .16)], SHADE, 28, 10).turn(-90, Z).move(.75, 0, 0), turned([(1.32, .06), (0, .10)], "lamp", 28, 10).turn(-90, Z).move(.75, 0, 0)]+fine([box((.10, 2.8, .05), (-.78, 0, -1.3+.26*i), SHADE, bevel=0) for i in range(11)])
    out += moved([p.turn(-9, Z) for p in head], x, y+14., z)+[pipe([(x, y+12.6, z-1.72), (x, y+14, z-1.72)], .06, SHADE, 6), pipe([(x, y+12.6, z+1.72), (x, y+14, z+1.72)], .06, SHADE, 6), strut((x, y+12.6, z-1.72), (x, y+12.6, z+1.72), .07, SHADE)]
    return out

# ---- the red yard

def dome(row, k):
    """A dwelling blown up hard: a stiff ring below, gores of cloth between webs above, round windows, and an airlock."""
    cx, cz, r, h = row; y = lie(MARS_LIES, cx, cz); out = []; rise = h-2.2; n = 24; cap = [(r*.985*math.cos(math.radians(a)), 2.2+rise*math.sin(math.radians(a))) for a in range(0, 91, 10)]
    out += [turned([(r, -1.4), (r*.99, 2.0)], "enamel#a9a49a", 48, 16), turned([(r*.99, 2.0), (r+.10, 2.02), (r+.10, 2.20), (r*.985, 2.24)], SHADE, 48, 16), turned([(r+.26, -1.0), (r+.22, .20), (r*.98, .34)], "render#a8623e", 40, 14), turned(cap, HIDE, 48, 16, thin=cap[::3])]
    for i in range(n):
        a = math.tau*(i+.25)/n; line = [((q+.02)*math.sin(a), p+.02, (q+.02)*math.cos(a)) for q, p in cap[:-1]]; web = pipe(line, .055, "render#b9b2a2", 5, light=3); web.mid = pipe(line[::4], .055, "render#b9b2a2", 3); web.mid.piece = web.piece; out += [web] if i % 2 else fine(web)
    out += [hoop((q+s)/2+.03, .05, (p+t)/2+.02, "render#b9b2a2", 48, 5) for (q, p), (s, t) in list(zip(cap, cap[1:]))[1:7:3]]+[turned([(1.3, h-.10), (1.2, h+.16), (0, h+.20)], SHADE, 24, 10), cyl((0, h+.1, 0), (0, h+.75, 0), .28, BONE, sides=14)]
    # Portholes in the ring, each looking into a room, with a bolted rim.
    wall = Wall("own", 6., "lab", cell=(3., 2.4), foot=-1.2, on=(0, 1, 0, 1)); m = max(6, int(r*1.1))
    for i in range(m):
        t = 360*(i+.5)/m
        if min(t, 360-t) < 26: continue
        w = Wall("own", 6., ("library", "cafe", "lab")[i % 3], cell=(3., 2.4), foot=-1.2, on=(0, 1, 0, 1)); disc_ = [(.46*math.cos(math.tau*j/20), .46*math.sin(math.tau*j/20)) for j in range(20)]
        out += [p.move(0, 1.25, r*.993+.02).turn(t) for p in [pane(disc_, w, .035)]+[turned([(.46, .04), (.46, .07), (.57, .07), (.60, .02), (.60, -.05)][::-1], SHADE, 24, 10).turn(90, X)]]
        out += fine([box((.02, 3.0, .03), (0, .55, r*.995+.01), "enamel#8b877e", bevel=0).turn(t+180/m)])
    # Its airlock: a stiff box with a round-cornered hatch, a lamp over it, bottles of air on its flanks.
    f = r-1.4; zc = f+2.7; fr = f+5.4; out += [box((3.8, 4.1, 5.4), (0, .95-.02, zc), BONE, bevel=.22, segments=3), box((3.9, .16, 5.0), (0, 2.6, zc), SHADE, bevel=.03, segments=1), box((3.9, .30, 5.0), (0, .20, zc), SHADE, bevel=.03, segments=1)]
    hatch = lambda w, hi, k: [(w*sx*(1 if j == 0 else k), hi*sy*(k if j == 0 else 1)) for sx, sy, j in ((1, -1, 0), (1, 1, 0), (1, 1, 1), (-1, 1, 1), (-1, 1, 0), (-1, -1, 0), (-1, -1, 1), (1, -1, 1))]
    plate_ = lambda w, hi, z, m: _facing([(x, 1.12+q, z) for x, q in hatch(w, hi, .72)], Z, m)
    out += [plate_(.82, 1.14, fr+.012, SHADE), plate_(.70, 1.02, fr+.03, ORANGE), pane([(.17*math.cos(math.tau*j/16), 1.62+.17*math.sin(math.tau*j/16)) for j in range(16)], wall, fr+.045)]+[hoop(.20, .035, 0, SHADE, 20, 5).turn(90, X).move(0, 1.62, fr+.045), hoop(.15, .02, 0, "steel#b9bfc2", 16, 5).turn(90, X).move(0, 1.0, fr+.10), cyl((0, 1.0, fr), (0, 1.0, fr+.10), .03, "steel#b9bfc2", sides=8)]
    out += [box((.5, .10, .12), (0, 2.46, fr+.05), "lamp", bevel=.01, segments=1), box((1.7, .10, .42), (0, .02, fr+.20), "steel#8f959a", bevel=.01, segments=1)]+fine([letters("AIRLOCK "+"ABC"[k], .13, DARK_, -1.62, 2.30, fr+.012), letters("EVA", .10, DARK_, 1.15, 2.30, fr+.012), box((.24, .34, .06), (1.18, 1.2, fr+.03), DARK_, bevel=.01, segments=1), box((.10, .06, .02), (1.18, 1.28, fr+.066), "lamp", bevel=0)])
    for s in (-1, 1): out += [q for j in range(3) for q in [cyl((s*2.10, .45, f+1.6+j*.62), (s*2.10, 1.9, f+1.6+j*.62), .22, ("enamel#c8c4ba", "enamel#4f7a8c")[j % 2], sides=16, bevel=.05)]]+fine([box((.05, .08, 1.9), (s*2.32, 1.3, f+2.2), DARK_, bevel=0)])
    return moved(out, cx, y, cz)

def tunnel(a, b):
    p, q = Vector((a[0], lie(MARS_LIES, a[0], a[1])+1.45, a[1])), Vector((b[0], lie(MARS_LIES, b[0], b[1])+1.45, b[1])); way = (q-p).normalized(); p += way*(a[2]-1); q -= way*(b[2]-1); long = (q-p).length; n = max(4, round(long/.95)); line = []
    for i in range(n): line += [(1.24, long*i/n+.05), (1.33, long*(i+.5)/n), (1.24, long*(i+1)/n-.05)]
    out = [turned(line, HIDE, 24, 8, thin=[(1.28, 0), (1.28, long)])]+fine([hoop(1.25, .035, long*i/n, SHADE, 24, 5) for i in range(1, n)]); turn_ = Y.rotation_difference(way).to_matrix()
    for part in out:
        for g in [part]+([part.mid] if hasattr(part, "mid") else []): bmesh.ops.rotate(g.bm, verts=g.bm.verts, cent=(0, 0, 0), matrix=turn_); bmesh.ops.translate(g.bm, verts=g.bm.verts, vec=p)
    n = max(2, round(long/4)); return out+[box((1.7, 1.0, .5), (0, 0, 0), "enamel#a9a49a", bevel=0).turn(math.degrees(math.atan2(way.x, way.z))).move(*(p+(q-p)*(i+.5)/n-Y*1.3)) for i in range(n)]

def greenhouse():
    """Hoops with glass in the crown, open to the eye below, over beds of what a crew would eat, in rows."""
    x0, z0, w, d = GREENHOUSE; mid = z0+d/2; out = []; frame = "enamel#c8cbc9"; at = lambda a, k=1.: (.9+5*k*math.sin(a), mid+7*k*math.cos(a)); r = random.Random(3)
    out += [box((w, 1.9, .24), (x0+w/2, -.05, z), "enamel#a9a49a", bevel=0) for z in (z0+.12, z0+d-.12)]+[box((.24, 1.9, d-.48), (x, -.05, mid), "enamel#a9a49a", bevel=0) for x in (x0+.12, x0+w-.12)]+[quad((x0, .30, z0), (x0+w, .30, z0), (x0+w, .30, z0+d), (x0, .30, z0+d), "render#a08d78", Y)]
    for i in range(23):
        x = x0+2*i; line = [(x, *at(math.pi*k/12)) for k in range(13)]; p = pipe(line, .06 if i % 11 else .13, frame, 5, light=3); p.mid = pipe(line[::2], .06, frame, 3); p.mid.piece = p.piece; out += [p] if i % 2 == 0 else fine(p)
    out += [strut((x0, *at(math.pi*k/12)), (x0+w, *at(math.pi*k/12)), .035, frame, 4) for k in (1, 2, 3, 4, 6, 8, 9, 10, 11)]
    out += [_part([[(x0, *at(math.pi*k/8, 1.004)), (x0+w, *at(math.pi*k/8, 1.004)), (x0+w, *at(math.pi*(k+1)/8, 1.004)), (x0, *at(math.pi*(k+1)/8, 1.004))] for k in range(2, 6)], "glass#54706a", None, 60.)]
    for x, s in ((x0, -1), (x0+w, 1)):
        # Its ends: bars, and a lock of its own to go in by.
        out += [strut((x, .9, mid+z), (x, .9+5*math.sqrt(1-(z/7)**2), mid+z), .04, frame, 4) for z in (-5, -3.4, -1.3, 1.3, 3.4, 5)]+[box((.10, .10, 12.4), (x, y, mid), frame, bevel=0) for y in (2.9,)]+[box((.12, 2.4, 1.5), (x+s*.02, 1.35, mid), BONE, bevel=.02, segments=1), box((.06, 2.0, 1.1), (x+s*.08, 1.30, mid), ORANGE, bevel=.01, segments=1)]+fine([hoop(.13, .018, 0, "steel#b9bfc2", 14, 5).turn(90, Z).move(x+s*.15, 1.2, mid)])
    crops = [("leaves#6f9a44", .30, .26), ("leaves#8a4a5a", .24, .24), ("leaves#4f7d3a", .62, .22), ("leaves#9ab04a", .34, .22), ("leaves#5f8c4a", .95, .20)]
    for j, z in enumerate((-5., -3., -1.05, 1.05, 3., 5.)):
        mat, high, size = crops[j % 5]; out += [box((w-3, .50, 1.05), (x0+w/2, .55, mid+z), BONE, bevel=.02, segments=1), quad((x0+1.6, .806, mid+z-.46), (x0+w-1.6, .806, mid+z-.46), (x0+w-1.6, .806, mid+z+.46), (x0+1.6, .806, mid+z+.46), "felt#4a3528", Y)]
        for i in range(34):
            for e in (-1, 1): x = x0+2.2+1.18*i; p = blob((x+r.uniform(-.05, .05), .80+high*.55, mid+z+e*.24), size*r.uniform(.9, 1.15), mat, high/size*.62 if high > .5 else .8, 1 if i % 4 == 0 else 0); out += fine(p)
        out += coarse(box((w-3.6, high+.1, .8), (x0+w/2, .8+high*.5, mid+z), mat, bevel=0))
        if high > .5: out += fine([strut((x0+2.2+4.72*i, .8, mid+z), (x0+2.2+4.72*i, 2.2, mid+z), .018, "steel#8f959a", 4) for i in range(9)]+[strut((x0+2.2, 2.2, mid+z), (x0+w-2.2, 2.2, mid+z), .008, "steel#8f959a", 3)]+[ball(.045, "enamel#c0402c", (x0+2.4+.59*i, 1.0+.5*r.random(), mid+z+r.choice((-.42, .42))), 6, 4, 4) for i in range(60)])
        out += [box((w-4, .05, .16), (x0+w/2, 3.4-.02*abs(z)**2, mid+z), "lamp", bevel=0)]+fine([strut((x0+3+7.6*i, 3.4-.02*abs(z)**2, mid+z), (x0+3+7.6*i, .9+5*math.sqrt(1-(z/7)**2), mid+z), .008, DARK_, 3) for i in range(6)])
    return out+[cyl((x0+1.1, .3, z0+1.3+k*1.2), (x0+1.1, 1.75, z0+1.3+k*1.2), .46, "enamel#4f7a8c", sides=20, bevel=.05) for k in range(2)]

def carrier():
    """A car that two people live in for a week: six wheels of wire, a face of glass, two suits hung on its back to climb into."""
    out = [box((2.7, .34, 4.7), (0, 1.02, 0), SHADE, bevel=.04, segments=1), box((2.9, 1.5, 4.0), (0, 1.92, -.35), BONE, bevel=.38, segments=4), box((2.5, 1.36, .9), (0, 1.88, 1.85), DARK_, bevel=.30, segments=3), box((2.0, .08, 2.6), (0, 2.70, -.5), "enamel#25324a", bevel=.01, segments=1)]
    out += [box((1.02, .82, .04), (s*.54, 1.95, 2.30), "glass", bevel=.0).turn(-10, X, (0, 1.95, 2.30)) for s in (-1, 1)]+[box((.04, .62, .62), (s*1.262, 1.98, 1.85), "glass", bevel=0) for s in (-1, 1)]+[box((.03, .5, .9), (s*1.462, 2.05, .3), "glass", bevel=0) for s in (-1, 1)]+[box((.05, .10, 3.2), (s*1.46, 1.52, -.4), ORANGE, bevel=0) for s in (-1, 1)]
    for s in (-1, 1):
        out += [box((.74, 1.2, .16), (s*.62, 1.92, -2.40), SHADE, bevel=.03, segments=1), box((.44, .66, .26), (s*.62, 2.0, -2.56), "render#d2cfc4", bevel=.05, segments=2)]+fine([ball(.15, "render#dedbd1", (s*.62, 2.42, -2.56), 14, 7, 6), box((.13, .5, .16), (s*.62-.12, 1.48, -2.58), "render#dedbd1", bevel=.03, segments=1), box((.13, .5, .16), (s*.62+.12, 1.48, -2.58), "render#dedbd1", bevel=.03, segments=1)])
        for z in (-1.9, 0., 1.9):
            tyre = turned([(.40, -.22), (.56, -.23), (.61, -.12), (.61, .12), (.56, .23), (.40, .22)], DARK_, 28, 10); hub = turned([(.40, .22), (.36, .10), (.12, .06), (.10, .16), (0, .17)], SHADE, 20, 8); back = turned([(0, -.10), (.38, -.14), (.40, -.22)], SHADE, 16, 7)
            out += [p.turn(-90*s, Z).move(s*1.58, .61, z) for p in (tyre, hub, back)]+[strut((s*.9, 1.0, z), (s*1.45, .62, z), .06, DARK_)]+fine([box((.44, .035, .07), (0, .615, 0), "enamel#4b4f52", bevel=0).turn(20*k, X).move(s*1.58, .61, z) for k in range(18)])
    return out+[strut((.8, 2.72, -1.6), (.8, 3.55, -1.6), .03, SHADE), box((.32, .18, .22), (.8, 3.62, -1.55), DARK_, bevel=.03, segments=1), strut((-.9, 2.72, -1.7), (-.9, 4.0, -1.7), .012, DARK_, 4), box((1.9, .12, .12), (0, 2.68, 1.5), SHADE, bevel=.02, segments=1)]+[turned([(.09, 0), (0, .01)], "lamp", 12, 6).turn(90, X).move(x, 2.68, 1.565) for x in (-.7, -.25, .25, .7)]+[turned([(.10, 0), (0, .01)], "lamp", 12, 6).turn(90, X).move(s*.95, 1.22, 2.37) for s in (-1, 1)]

@prop
def mars():
    out = []; tones = ["concrete#96603f", "concrete#86523a", "concrete#a56c48", "render#a8623e"]
    for i, row in enumerate(MARS_ROCKS): out += rock(row, MARS_LIES, tones, 60+i)
    for k, row in enumerate(DOMES): out += dome(row, k)
    for a, b in TUNNELS: out += tunnel(DOMES[a], DOMES[b])
    out += greenhouse()+moved(carrier(), MARS_CAR[0], lie(MARS_LIES, MARS_CAR[0], MARS_CAR[1]), MARS_CAR[1], MARS_CAR[2])
    a, base = hut(-130., -40., 46., 20., 7., MARS_LIES, "Mars Yard", [-1.5, 1.5], "enamel#b79a80", -15.); out += a
    for i in range(6):
        x, z = 84.+7*(i % 3), -280.+8*(i//3); y = lie(MARS_LIES, x, z); face = [box((5.8, .05, 3.70), (0, 0, 0), "enamel#c8cbc9", bevel=0), quad((-2.84, .032, 1.79), (2.84, .032, 1.79), (2.84, .032, -1.79), (-2.84, .032, -1.79), "glass#1c2c4a", Y)]+fine([box((.018, .012, 3.6), (-2.84+.71*j, .034, 0), "enamel#8fa0b4", bevel=0) for j in range(1, 8)]+[box((5.7, .012, .018), (0, .034, -1.79+.60*j), "enamel#8fa0b4", bevel=0) for j in range(1, 6)])
        out += moved([p.turn(math.degrees(math.atan2(.95, 1.6)), X) for p in face], x, y+1.75, z)+[strut((x+s*2.0, y-.3, z), (x+s*2.0, y+1.72, z), .06, SHADE) for s in (-1, 1)]+[strut((x+s*2.0, y+.05, z+1.2), (x+s*2.0, y+1.15, z+.95), .035, SHADE) for s in (-1, 1)]+[strut((x-2.6, y+1.70, z), (x+2.6, y+1.70, z), .05, SHADE), box((.9, .7, .35), (x, y+.55, z-.25), BONE, bevel=.02, segments=1)]
    return out

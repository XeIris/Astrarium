"""The Launch area's own tiles: steel grating, blister paving and the plan on the overlook's board."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import re
from surfaces import *
MAKERS.clear()

def bars(at, pitch, wide, soft=1.2):
    """1 on a bar of a row of them, pitches and widths in pixels."""
    d = np.abs((at+pitch/2) % pitch-pitch/2); return step(wide/2+soft, wide/2-soft, d)

@surface(.3)
def court_grating():
    """Bearing bars at 30 mm and rods across them at 100, over the dark."""
    y, x = np.mgrid[0:N, 0:N].astype(float); fine = band(201, 60, 400, .3); worn = band(202, 1, 12, 1.2)
    bar, rod = bars(y, N/10, N/44), bars(x, N/3, N/38)
    on = np.maximum(bar, rod)
    c = grey(.30+on*(.75+.06*worn+.04*fine)*np.where(rod > bar, .82, 1.))
    return c, .0012*bar+.0008*rod, .30*(1-on)+.05*fine-.04*worn

@surface(.4)
def court_blister():
    """Tactile paving: a flag of flat-topped domes, its joint round it."""
    y, x = np.mgrid[0:N, 0:N]*6./N; d = np.hypot((x % 1.)-.5, (y % 1.)-.5)
    dome = step(.30, .19, d); fine = band(211, 60, 480, .4); cloud = band(212, 1, 10, 1.3)
    yy, xx = np.mgrid[0:N, 0:N]; edge = np.minimum(np.minimum(xx, N-xx), np.minimum(yy, N-yy))*.4/N; joint = step(.0040, .0020, edge)
    c = grey((1.+.04*fine+.06*cloud+.12*dome-.10*step(.17, .30, d)*(1-dome))*(1-.5*joint))
    return c, .0045*dome+.00012*fine-.002*joint, -.06*dome+.04*fine+.2*joint

# ---- the plan: what the pads are and where, as printed on an enamel panel

def coasts():
    """The island's outlines from sim/expedition/crescent.gd, km east and north of Pad A."""
    src = (pathlib.Path(__file__).parent/"../../sim/expedition/crescent.gd").read_text()
    rows = re.search(r"const COASTS := \[(.*?)\n\]", src, re.S).group(1)
    out = []
    for r in re.findall(r"\[(.*?)\]", rows, re.S):
        v = [float(n) for n in re.findall(r"-?\d+\.\d+", r)]; out.append(np.array(v).reshape(-1, 2))
    return out

@surface(1.6)
def court_plan():
    """Drawn round (0, 0) and rolled so that the middle of the board is where its UVs begin."""
    import bpy
    S = 1.6/N; y, x = np.mgrid[0:N, 0:N]; X, Y = (x-N/2+.5)*S, (N/2-.5-y)*S      # metres on the board, up the page
    ink = np.array([.16, .24, .28]); sea, ground, pale, warm = np.array([.60, .72, .74]), np.array([.80, .80, .68]), np.array([.90, .90, .86]), np.array([.80, .34, .12])
    c = np.ones((N, N, 3))*pale; soft = S*.8
    def fill(mask, tone): nonlocal c; c = mix(c, np.ones((N, N, 3))*tone, np.clip(mask, 0, 1))
    def near(d, wide, tone, much=1.): fill((.5+(wide/2-d)/soft)*much, tone)
    def leg(a, b):
        a, b = np.array(a), np.array(b); d = b-a; t = np.clip(((X-a[0])*d[0]+(Y-a[1])*d[1])/max(d@d, 1e-12), 0, 1); return np.hypot(X-a[0]-t*d[0], Y-a[1]-t*d[1])
    def rect(x0, y0, x1, y1): return np.minimum(np.clip(.5+np.minimum(X-x0, x1-X)/soft, 0, 1), np.clip(.5+np.minimum(Y-y0, y1-Y)/soft, 0, 1))
    def words(s, high, at, tone, right=False):
        """Set in Blender's own Inter, filled triangle by triangle."""
        nonlocal c
        t = bpy.data.curves.new("t", 'FONT'); t.body = s; t.size = high/.523; t.resolution_u = 3
        t.font = bpy.data.fonts.load(bpy.utils.system_resource('DATAFILES', path='fonts')+'/Inter.woff2', check_existing=True)
        o = bpy.data.objects.new("t", t); bpy.context.scene.collection.objects.link(o); m = o.to_mesh(); m.calc_loop_triangles()
        v = np.array([p.co[:2] for p in m.vertices]); cover = np.zeros((N, N)); shift = np.array([at[0]-(v[:, 0].max() if right else 0.), at[1]])
        for tri in m.loop_triangles:
            p = (v[list(tri.vertices)]+shift)/S*3.; lo, hi = np.floor(p.min(0)).astype(int), np.ceil(p.max(0)).astype(int)
            gx, gy = np.meshgrid(np.arange(lo[0], hi[0]+1)+.5, np.arange(lo[1], hi[1]+1)+.5); side = []
            for k in range(3): a, b = p[k], p[(k+1) % 3]; side.append((b[0]-a[0])*(gy-a[1])-(b[1]-a[1])*(gx-a[0]))
            side = np.array(side); hit = (side >= 0).all(0) | (side <= 0).all(0)
            px, py = np.floor(gx[hit]/3.+N/2).astype(int), np.floor(N/2-gy[hit]/3.).astype(int); ok = (px >= 0) & (px < N) & (py >= 0) & (py < N)
            np.add.at(cover, (py[ok], px[ok]), 1/9.)
        o.to_mesh_clear(); bpy.data.objects.remove(o); fill(np.clip(cover, 0, 1), tone)
    # The map takes the left of it: 34 km down the page in .68 m.
    k = .70/28.; mid = np.array([-.30, -.012]); to = lambda e, n: (mid[0]+(e+8.2)*k, mid[1]+(n-2.8)*k)
    fill(rect(-.72, -.365, .12, .365), sea)
    for i in range(1, 9): near(np.abs(X+.72-.093*i), .0009, pale, .45); near(np.abs(Y+.365-.093*i), .0009, pale, .45)
    inside_all = np.zeros((N, N), bool); shore = np.full((N, N), 9.)
    for line in coasts():
        p = np.array([to(*q) for q in line]); inside = np.zeros((N, N), bool)
        for a, b in zip(p, np.roll(p, -1, 0)):
            cross = (a[1] > Y) != (b[1] > Y); inside ^= cross & (X < (b[0]-a[0])*(Y-a[1])/(b[1]-a[1]+1e-12)+a[0]); shore = np.minimum(shore, leg(a, b))
        inside_all |= inside
    for j in (1, 2, 3): near(np.abs(shore-.008*j), .0011, ink, .32*(~inside_all)*rect(-.72, -.365, .12, .365)/j)
    fill(inside_all*1., ground)
    # Form lines round the summit, inside the shore.
    top = to(-12.3, 10.4); r = np.hypot(X-top[0], (Y-top[1])*1.15)*(1.+.10*band(221, 1, 3, 1.5))
    for j in range(1, 9): near(np.abs(r-.020*j), .0008, ink, .30*(1-j/10.)*inside_all)
    near(shore, .0022, ink)
    # The maglev as Crescent.line() runs, the way to the pads, the stations and the pads themselves.
    way = [(-1.207, 6.117), (-1.120, 5.496), (-1.648, 3.592), (-1.994, 2.321), (-2.106, 1.672), (-2.146, 1.015), (-2.114, .358), (-1.896, -.940), (-2.199, -1.500)]
    pts = [np.array(to(*q)) for q in way]
    for a, b in zip(pts, pts[1:]): near(leg(a, b), .0045, ink); near(leg(a, b), .0020, pale)
    here = to(-2.144, -1.561); pads = [("A", 0., 0.), ("B", .1, -2.9), ("C", -.3, -6.4)]
    for name, e, n in pads:
        q = to(e, n); near(leg(here, q), .0014, warm); d = np.hypot(X-q[0], Y-q[1]); near(d, .021, pale); near(np.abs(d-.0125), .0028, warm); near(d, .009, warm); words(name, .017, (q[0]+.019, q[1]-.008), ink)
    near(np.hypot(X-here[0], Y-here[1]), .017, warm); words("YOU ARE HERE", .010, (here[0]-.030, here[1]-.004), ink, True)
    q = to(-1.207, 6.117); near(np.hypot(X-q[0], Y-q[1]), .014, ink); words("ACADEMIC", .010, (q[0]+.012, q[1]-.012), ink)
    # A scale and north.
    fill(rect(-.69, -.335, -.69+5*k, -.331), ink); fill(rect(-.69, -.335, -.6888, -.325), ink); fill(rect(-.69+5*k, -.335, -.6888+5*k, -.325), ink); words("5 km", .010, (-.69+5*k+.008, -.336), ink)
    near(leg((-.69, .27), (-.69, .335)), .0016, ink); near(leg((-.69, .335), (-.697, .318)), .0016, ink); near(leg((-.69, .335), (-.683, .318)), .0016, ink); words("N", .013, (-.695, .345-.002), ink)
    # The right of it: the three pads by name, a stack to one scale over each.
    words("THE PADS", .030, (.165, .318), ink); fill(rect(.165, .300, .72, .3020), warm)
    base = -.115
    fill(rect(.165, base-.0015, .72, base), ink)
    for (name, note, km), tall, wide, x0 in zip((("PAD A", "110 m", "2.7 km"), ("PAD B", "70 m", "2.6 km"), ("PAD C", "123 m", "5.2 km")), (110.6, 70., 123.), (10.1, 3.7, 9.), (.25, .435, .615)):
        m_ = .36/125.; h, w = tall*m_, wide*m_
        cap = np.clip((Y-base-h*.74)/(h*.26), 0, 1); body = np.minimum(np.clip(.5+(w/2*(1-cap**1.8 if name == "PAD C" else 1-.75*cap)-np.abs(X-x0))/soft, 0, 1), rect(x0-1, base, x0+1, base+h))
        fill(body, ink)
        for t in ((.38, .62) if name != "PAD B" else (.66,)): fill(np.minimum(body, rect(x0-1, base+h*t, x0+1, base+h*t+.0025)), pale)
        words(name, .018, (x0-.040, base-.040), ink); words(note, .011, (x0-.040, base-.064), ink); words(km, .011, (x0-.040, base-.084), warm)
    for col, lines in ((.165, ("Vans leave from the bay", "by the gate, on the hour", "and when a crew is ready.")), (.455, ("Before a launch A and C", "are emptied to 1.8 km,", "B to 0.8 km."))):
        for j, line in enumerate(lines): words(line, .0125, (col, -.262-.0245*j), ink)
    # Print fades unevenly in the sun.
    c = c*(1.+.02*band(222, 1, 8, 1.4))[..., None]
    at = lambda a: np.roll(np.roll(a, -N//2, 1), round(1./1.6*N)-N//2, 0)
    return at(c), .00001*band(223, 60, 300, .4), .04*band(224, 1, 12, 1.2)

if __name__ == "__main__": main(sys.argv[sys.argv.index("--")+1:])

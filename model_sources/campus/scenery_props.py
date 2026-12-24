"""The green's models: trees, bushes, the lamp post, the armillary sphere and its plinth, kerbs and boulders.

    model_sources/campus/build.sh props scenery [name ...]

A tree is a trunk, limbs that each reach a clump of leaves, and cards from the green_leaves tile set round
the clumps. A `_mid` tree has fewer, larger cards: it is what casts a tree's shadow. `far` is not a model: it
paints every plant from the side onto the green_far tile, which stands in for them at a distance, so
build it after changing a plant or a leaf.
"""
import sys, pathlib, subprocess, tempfile; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *
import kit
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
SURFACE = ROOT/"assets/campus/surface"
PLANTS = {}

def plant(f):
    PLANTS[f.__name__] = f
    return f

def unit(v):
    v = np.asarray(v, float); return v/max(np.linalg.norm(v), 1e-9)

def across(d):
    a = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)); return unit(a)

class Plant:
    """Tubes of bark and cards of leaves. A card is its foot, its axis, its width axis, its size and its
    cell of the leaf tile (0..3); its normals point out of its clump, not out of the card."""
    def __init__(self, bark, leaf):
        self.bark, self.leaf = bark, leaf; self.tubes = []; self.cards = []; self.clumps = []

    def tube(self, points, radii, sides, flare=None):
        self.tubes.append(([np.asarray(p, float) for p in points], radii, sides, flare))

    def card(self, foot, axis, wide, long, width, cell, out, droop=0., tint=.5):
        self.cards.append((np.asarray(foot, float), unit(axis), unit(wide), long, width, cell, out, droop, tint))

    def openness(self, p):
        """How much sky a point in the crown sees: less the deeper it is in each clump and the lower."""
        deep = 0.
        for c, r in self.clumps: deep += max(0., 1.-np.linalg.norm((p-c)/r))
        top = max(c[1]+r[1] for c, r in self.clumps); low = min(c[1]-r[1] for c, r in self.clumps)
        return float(np.clip(1.06-.62*deep-.24*(1.-np.clip((p[1]-low)/max(top-low, .1), 0, 1)), .16, 1.))

    def card_points(self, k):
        """The three rows of a card bent along its length: (left, right, u for each)."""
        foot, axis, wide, long, width, cell, out, droop, tint = self.cards[k]; rows = []
        for t in (0., .55, 1.):
            mid = foot+axis*long*t-np.array([0, 1., 0])*droop*long*t*t
            rows.append((mid-wide*width*.5, mid+wide*width*.5, t))
        return rows

def path_to(a, b, rise, n, rng, wobble=.05):
    """A limb from a to b that sets off along `rise` and bends over to arrive."""
    a, b = np.asarray(a, float), np.asarray(b, float); l = np.linalg.norm(b-a); c = a+unit(rise)*l*.5; out = []
    for i in range(n+1):
        t = i/n; p = (1-t)**2*a+2*t*(1-t)*c+t*t*b
        if 0 < i < n: p = p+rng.normal(0, wobble*l*.35, 3)
        out.append(p)
    return out

def sphere(n, rng, up=0.):
    out = []
    for i in range(n):
        y = 1.-2.*(i+.5)/n; r = math.sqrt(max(0., 1.-y*y)); a = i*2.399963+rng.uniform(-.35, .35); out.append(unit((r*math.cos(a), y+up, r*math.sin(a))))
    return out

def broadleaf(seed, bark, leaf, cells, clumps, trunk, high, bole, cards, size, sag, detail, core=.30):
    """`clumps` are (x, y, z, rx, ry); `trunk` its radius; `bole` where the first limb leaves."""
    rng = np.random.default_rng(seed); t = Plant(bark, leaf); near = detail > .9
    lean = rng.normal(0, .10, 2)
    stem = [np.array([lean[0]*(max(y, 0)/high)**1.5*high*.25+.05*math.sin(1.3*y+seed), y, lean[1]*(max(y, 0)/high)**1.5*high*.25+.05*math.cos(1.1*y)]) for y in np.linspace(-.12, high, 11 if near else 6)]
    t.tube(stem, [trunk*(1.-.86*(i/(len(stem)-1))**.85) for i in range(len(stem))], 14 if near else 7, .85)
    on = lambda y: next(a+(b-a)*((y-a[1])/(b[1]-a[1])) for a, b in zip(stem, stem[1:]) if b[1] >= y or b is stem[-1])
    for x, y, z, rx, ry in clumps: t.clumps.append((np.array([x, y, z]), np.array([rx, ry, rx])))
    for k, (c, r) in enumerate(t.clumps):
        flat = math.hypot(c[0], c[2]); start = np.clip(c[1]-.75*flat-.35, bole, high*.94); foot = on(start)
        way = unit((c[0]*.8, .9*max(flat, .3), c[2]*.8)); thick = trunk*(.56-.30*(start-bole)/(high-bole+.1))
        limb = path_to(foot, c-np.array([0, .2*r[1], 0]), way, 6 if near else 3, rng) if flat > .35 or c[1] > high*.9 else [foot, c]
        t.tube(limb, [thick*(1.-.72*(i/(len(limb)-1))) for i in range(len(limb))], 8 if near else 5)
        n = max(3, round(cards*detail*(r[0]*r[0]*r[1])**(2/3)/.9)); grow = size*(1. if near else 1.42); tint = rng.random()
        if near:
            for d in sphere(7, rng, .1):
                q = c+d*r*.62; t.tube(path_to(limb[-2] if d[1] < 0 else limb[-1], q, d+np.array([0, .4, 0]), 3, rng), [thick*.26, thick*.18, thick*.11, .004], 4)
        for d in sphere(n, rng, .12):
            deep = core+(1.-core)*rng.random()**.5; s = grow*rng.uniform(.78, 1.12)
            p = c+d*r*deep*.80
            # Half point out of the clump, half lie round it, and all hang a little.
            turn = unit(np.cross(d, rng.normal(0, 1, 3))); axis = unit(d*rng.uniform(.25, .95)+turn*rng.uniform(.2, .8)+np.array([0, .16-sag, 0]))
            wide = unit(np.cross(axis, d+rng.normal(0, .5, 3)))
            t.card(p-axis*s*.42, axis, wide, s, s*rng.uniform(.88, 1.04), cells[rng.integers(len(cells))], c, .10+sag*.35, np.clip(tint+rng.normal(0, .18), 0, 1))
    return t

def linden(seed, detail):
    c = [(0, 5.75, 0, 1.02, .92), (.98, 4.95, .52, .98, .80), (-.92, 5.02, .60, .94, .78), (.10, 4.85, -1.12, 1.0, .80), (1.42, 3.75, -.50, .92, .70), (-1.38, 3.70, -.42, .98, .72),
         (.32, 3.62, 1.48, .96, .70), (-.95, 3.35, 1.02, .74, .55), (.72, 3.25, -1.42, .72, .52), (.05, 4.2, .1, .95, .9)]
    return broadleaf(seed, "green_bark", "green_leaf", (0, 1), c, .165, 5.4, 1.85, 25, .92, .10, detail)

def oak(seed, detail):
    c = [(.2, 5.1, .1, 1.15, .82), (1.75, 4.30, .45, 1.10, .68), (-1.62, 4.42, .35, 1.12, .70), (.25, 4.30, -1.72, 1.10, .68), (-.30, 4.05, 1.85, 1.12, .66),
         (2.10, 3.15, -1.02, .82, .50), (-2.05, 3.05, -1.05, .92, .52), (1.35, 3.10, 1.62, .80, .48), (-1.42, 2.95, 1.55, .66, .42)]
    return broadleaf(seed, "green_bark", "green_leaf", (1, 0), c, .185, 4.3, 1.62, 25, .90, .06, detail)

def birch(seed, detail):
    c = [(.05, 7.1, 0, .60, .80), (.38, 6.25, .30, .80, .80), (-.42, 5.75, -.20, .88, .82), (.28, 5.0, -.62, .92, .80), (-.34, 4.55, .68, .94, .82), (.84, 4.1, .30, .90, .78),
         (-.84, 3.7, -.35, .88, .76), (.22, 3.25, -.90, .76, .66), (.10, 3.05, .90, .72, .62)]
    return broadleaf(seed, "green_birch", "green_fine", (2,), c, .105, 7.0, 2.1, 30, .96, .42, detail)

def shrub(seed, detail, wide=.85, tall=.62, cells=(1, 0)):
    rng = np.random.default_rng(seed); t = Plant("green_bark", "green_leaf")
    for k in range(4):
        a = k*1.571+rng.uniform(-.4, .4); r = wide*.45; t.clumps.append((np.array([r*math.cos(a), tall*rng.uniform(.5, .75), r*math.sin(a)]), np.array([wide*.62, tall*.62, wide*.62])))
    t.clumps.append((np.array([0, tall*.95, 0]), np.array([wide*.6, tall*.6, wide*.6])))
    for c, r in t.clumps:
        t.tube([np.array([0, -.1, 0]), c*.6, c], [.03, .02, .008], 4); tint = rng.random()
        for d in sphere(max(3, round(9*detail)), rng, .25):
            s = .62*wide/.85*(1. if detail > .9 else 1.3); axis = unit(d+np.array([0, .45, 0])+rng.normal(0, .3, 3)); wide_ = unit(np.cross(axis, d+rng.normal(0, .5, 3)))
            t.card(c+d*r*.55-axis*s*.4, axis, wide_, s, s, cells[rng.integers(len(cells))], c, .12, np.clip(tint+rng.normal(0, .15), 0, 1))
    return t

def conifer(seed, detail, high, wide, gap, boughs):
    """Whorls of boughs that sweep down and lift at their tips."""
    rng = np.random.default_rng(seed); t = Plant("green_bark", "green_needle"); near = detail > .9; skirt = high*.10
    t.tube([np.array([.05*math.sin(y), y, .05*math.cos(y*1.2)]) for y in np.linspace(-.3, high*.97, 6)], [.018*high*(1.-.93*i/5) for i in range(6)], 8 if near else 5, .5)
    y = skirt; k = 0
    while y < high*.965:
        f = (y-skirt)/(high-skirt); reach = wide*(1.-f)**.86*rng.uniform(.86, 1.12)+.16; n = max(4, round((boughs*(1.-.45*f))*(1. if near else .60))); turn = rng.uniform(0, 6.28)
        for i in range(n):
            a = turn+6.283*i/n+rng.uniform(-.22, .22); out = np.array([math.cos(a), 0, math.sin(a)]); l = reach*rng.uniform(.82, 1.12)
            axis = unit(out+np.array([0, -.42+.70*f+rng.uniform(-.10, .10), 0])); flat = unit(np.cross(axis, (0, 1, 0))); up = np.cross(flat, axis)
            # A bough's twigs hang to either side of it, so that it has some depth seen level.
            for roll in ((-.62, .62) if i % 2 or not near else (0., 1.35)):
                r = roll+rng.uniform(-.16, .16); side = flat*math.cos(r)+up*math.sin(r)
                t.card(np.array([0, y+rng.uniform(-.12, .12), 0])+out*.03, axis, side, l, l*(.66 if near else .84)+.12, 3, np.array([0, y-.55*l, 0]), .02, rng.random())
        y += gap*(1.-.42*f)*(1. if near else 1.35); k += 1
    # The leading shoot.
    for a in (0., 1.57): t.card((0, high*.90, 0), (0, 1, 0), (math.cos(a), 0, math.sin(a)), high*.13, high*.085, 3, np.array([0, high*.8, 0]), 0., .5)
    t.clumps = [(np.array([0, high*.36, 0]), np.array([wide*.95, high*.62, wide*.95]))]
    return t

@plant
def tree_a(detail): return linden(11, detail)
@plant
def tree_b(detail): return oak(12, detail)
@plant
def tree_c(detail): return birch(13, detail)
@plant
def spruce_a(detail): return conifer(21, detail, 6.4, 1.62, .44, 7)
@plant
def spruce_b(detail): return conifer(22, detail, 5.0, 1.75, .42, 7)
@plant
def shrub_a(detail): return shrub(31, detail)

@plant
def fringe(detail):
    """What stands out of 2 m of clipped hedge, .9 m deep and 1.2 m high: sprigs along both top edges, a few
    from its faces, and the bare stems at its foot. It runs along z with its foot at 0."""
    rng = np.random.default_rng(41); t = Plant("green_bark", "green_sprig"); t.clumps.append((np.array([0, .6, 0]), np.array([.62, .85, 1.6])))
    for k in range(round(50*detail)):
        side = 1 if k % 2 else -1; z = -1.+2.*((k*.61803) % 1.); top = k % 3 > 0
        n = unit((side*(.55 if top else 1.), 1. if top else .25, 0)); foot = np.array([side*(.45 if not top else rng.uniform(.30, .45)), 1.2 if top else rng.uniform(.25, 1.1), z])
        axis = unit(n*rng.uniform(.5, 1.)+rng.normal(0, .55, 3)); s = rng.uniform(.15, .26); wide = unit(np.cross(axis, n+rng.normal(0, .4, 3)))
        t.card(foot-axis*s*.45, axis, wide, s, s, k % 2, foot-n*.6, .05, rng.random())
    return t

TAPER = 1.1

def surfaces_of(t):
    """{finish: (points, normals, uvs, colours, triangles)}"""
    out = {}
    def into(mat): return out.setdefault(mat, ([], [], [], [], []))
    for points, radii, sides, flare in t.tubes:
        P, N_, U, C, T = into(t.bark); first = len(P); way = unit(points[1]-points[0]); x = across(way); far = 0.
        wraps = max(1, round(2*math.pi*max(radii)/TAPER))*TAPER if max(radii) > .09 else 2*math.pi*max(radii)
        for i, p in enumerate(points):
            d = unit(points[min(i+1, len(points)-1)]-points[max(i-1, 0)]); x = unit(x-d*x.dot(d)); z = np.cross(x, d)
            if i: far += np.linalg.norm(p-points[i-1])
            for k in range(sides+1):
                a = 2*math.pi*k/sides; r = radii[i]
                if flare: r *= 1.+flare*math.exp(-max(p[1], 0.)/.13)*(1.+.42*math.cos(5*a+1.))*.72
                n = x*math.cos(a)+z*math.sin(a); P.append(p+n*r); N_.append(unit(n+(np.array([0, .5, 0])*math.exp(-max(p[1], 0.)/.1) if flare else 0.))); U.append((far, wraps*k/sides))
                C.append((max(.22, t.openness(p)*(1. if p[1] > .4 or not flare else .55+1.1*max(p[1], 0.))), 1., .5))
        for i in range(len(points)-1):
            for k in range(sides):
                q = first+i*(sides+1)+k; T += [(q, q+1, q+sides+2), (q, q+sides+2, q+sides+1)]
    crown = np.mean([c for c, _ in t.clumps], 0)
    for k, card in enumerate(t.cards):
        P, N_, U, C, T = into(t.leaf); first = len(P); cell = card[5]; die = (k*.61803) % 1
        for l, r, f in t.card_points(k):
            for p, u in ((l, 0.), (r, 1.)):
                P.append(p); N_.append(unit(.62*unit(p-card[6])+.38*unit(p-crown)+np.array([0, .12, 0])))
                # Blender's v is up: cell 0 is the tile's top left.
                U.append(((cell % 2+.012+.976*u)*.5, 1.-(cell//2+1.-.006-.985*f)*.5)); C.append((t.openness(p), die, card[8]))
        T += [(first, first+1, first+3), (first, first+3, first+2), (first+2, first+3, first+5), (first+2, first+5, first+4)]
    return out

def write_plant(name, t, out):
    bpy.ops.wm.read_factory_settings(use_empty=True); mesh = bpy.data.meshes.new(name); P, N_, U, C, T, M = [], [], [], [], [], []
    for m, (mat, (p, n, u, c, tr)) in enumerate(surfaces_of(t).items()):
        mesh.materials.append(bpy.data.materials.new(mat)); f = len(P); P += list(p); N_ += list(n); U += u; C += c; T += [(a+f, b+f, d+f) for a, b, d in tr]; M += [m]*len(tr)
    mesh.from_pydata([(p[0], -p[2], p[1]) for p in P], [], T); mesh.polygons.foreach_set("material_index", M); mesh.polygons.foreach_set("use_smooth", [True]*len(T))
    uv = mesh.uv_layers.new(name="UVMap"); col = mesh.color_attributes.new("Color", 'FLOAT_COLOR', 'POINT')
    for loop in mesh.loops: uv.data[loop.index].uv = U[loop.vertex_index]
    for i, c in enumerate(C): col.data[i].color = (*c, 1.)
    mesh.color_attributes.active_color = col; mesh.update(); mesh.normals_split_custom_set_from_vertices([Vector((n[0], -n[2], n[1])) for n in N_])
    obj = bpy.data.objects.new(name, mesh); bpy.context.scene.collection.objects.link(obj); bpy.context.view_layer.objects.active = obj; obj.select_set(True)
    path = pathlib.Path(out).resolve()/f"{name}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True, export_normals=True, export_tangents=False, export_vertex_color='ACTIVE',
        export_all_vertex_colors=False, export_animations=False, export_skins=False)
    lo, hi = np.min(P, 0), np.max(P, 0)
    print("PROP %s %d tris, %d cards, x %.2f..%.2f y %.2f..%.2f, %d KB" % (name, len(T), len(t.cards), lo[0], hi[0], lo[1], hi[1], path.stat().st_size//1024), flush=True)

def picture(path):
    img = bpy.data.images.load(str(path)); img.colorspace_settings.name = 'Non-Color'; w, h = img.size
    return np.array(img.pixels[:], np.float32).reshape(h, w, 4)[::-1]

# Side of the square each plant is painted in, m, and how its bark compares with its leaves.
FRAMES = {"tree_a": 7.1, "tree_b": 6.8, "tree_c": 8.4, "spruce_a": 6.8, "spruce_b": 5.4, "shrub_a": 2.6}
FAR = [("tree_a", 0), ("tree_a", 120), ("tree_b", 0), ("tree_b", 90), ("tree_c", 0), ("tree_c", 90), ("spruce_a", 0), ("spruce_a", 60),
       ("spruce_b", 0), ("spruce_b", 60), ("shrub_a", 0), ("shrub_a", 60), ("shrub_a", 90), ("tree_b", 200), ("tree_a", 240), ("spruce_a", 100)]
BARK = {"green_bark": (.80, .52, .85), "green_birch": (2.0, 1.45, 3.2)}

def side_view(t, turn, size, n, leaves, normals):
    """The plant from the side as points: colour (openness in it), normal and light through, n x n."""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn)); X_, Y_, Z_, K, Q, H = [], [], [], [], [], []
    def add(p, col, nor, th):
        x = p[:, 0]*c+p[:, 2]*s; z = -p[:, 0]*s+p[:, 2]*c
        X_.append((x/size+.5)*n); Y_.append((1.-p[:, 1]/size)*n-.004*n); Z_.append(z); K.append(col); H.append(np.broadcast_to(th, x.shape)); Q.append(np.stack([nor[:, 0]*c+nor[:, 2]*s, nor[:, 1], -nor[:, 0]*s+nor[:, 2]*c], -1))
    G = 150; gu, gv = np.meshgrid((np.arange(G)+.5)/G, (np.arange(G)+.5)/G); crown = np.mean([q for q, _ in t.clumps], 0)
    for k, card in enumerate(t.cards):
        cell = card[5]; ty = ((cell//2+1.-.006-.985*gv)*1024).astype(int); tx = ((cell % 2+.012+.976*gu)*1024).astype(int)
        tex = leaves[ty, tx]; on = tex[..., 3] > .5; f, w = gv[on], gu[on]-.5
        foot, axis, wide, long, width, _, out, droop, tint = card
        p = foot+axis*(long*f)[:, None]+wide*(width*w)[:, None]-np.array([0, 1., 0])*(droop*long*f*f)[:, None]
        nor = .62*(p-out)/np.linalg.norm(p-out, axis=1)[:, None]+.38*(p-crown)/np.linalg.norm(p-crown, axis=1)[:, None]
        r2 = normals[ty, tx][on]; nor = nor+wide*(r2[:, :1]*2-1)*.7+axis*(r2[:, 1:2]*2-1)*.7
        ao = np.array([t.openness(q) for q in t_corner(t, k)]); o = ao[0]*(1-f)+ao[1]*f
        # Bright leaves in the open and dark ones within, as the shader has them.
        col = tex[on][:, :3]*2.*(.30+.70*o)[:, None]*(1.+.22*(tint-.5)); add(p, col, nor, r2[:, 2]*o)
    for points, radii, sides, flare in t.tubes:
        for i in range(len(points)-1):
            a, b = points[i], points[i+1]; m = max(8, int(np.linalg.norm(b-a)/size*n*3)); f, g = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 6.283, 40)); f, g = f.ravel(), g.ravel(); d = unit(b-a); x = across(d); z = np.cross(x, d)
            q = x*np.cos(g)[:, None]+z*np.sin(g)[:, None]; r = radii[i]+(radii[i+1]-radii[i])*f; p = a+(b-a)*f[:, None]
            if flare: r = r*(1.+flare*.72*np.exp(-np.maximum(p[:, 1], 0)/.13))
            o = max(.25, t.openness((a+b)/2)); grain = .85+.3*np.random.default_rng(i).random(len(f)); add(p+q*r[:, None], np.array(BARK[t.bark])*(grain*(.35+.65*o))[:, None], q, 0.)
    x, y, z, k, q, h = [np.concatenate(v) for v in (X_, Y_, Z_, K, Q, H)]; ok = (x >= 0) & (x < n) & (y >= 0) & (y < n); i = (y[ok].astype(int)*n+x[ok].astype(int)); order = np.argsort(z[ok], kind="stable"); i = i[order]
    rgb = np.zeros((n*n, 3)); nor = np.zeros((n*n, 3)); th = np.zeros(n*n); a = np.zeros(n*n); rgb[i] = k[ok][order]; nor[i] = q[ok][order]; th[i] = h[ok][order]; a[i] = 1.
    return rgb.reshape(n, n, 3), nor.reshape(n, n, 3), th.reshape(n, n), a.reshape(n, n)

def t_corner(t, k):
    rows = t.card_points(k); return (rows[0][0]+rows[0][1])/2, (rows[2][0]+rows[2][1])/2

def far():
    """Every plant from the side, sixteen to the tile."""
    import scenery
    leaves, normals = picture(SURFACE/"green_leaves_a.webp"), picture(SURFACE/"green_leaves_n.webp"); C = 256; out = np.zeros((4*C, 4*C, 4)); nrm = np.zeros((4*C, 4*C, 3))
    for i, (name, turn) in enumerate(FAR):
        rgb, nor, th, a = side_view(PLANTS[name](1.), turn, FRAMES[name], C*2, leaves, normals)
        a2 = scenery.half(a); w = np.maximum(a2, 1e-3)[..., None]; rgb = scenery.spread(scenery.half(rgb*a[..., None])/w, a2); nor = scenery.half(nor*a[..., None])/w; nor = nor/np.maximum(np.linalg.norm(nor, axis=-1), .2)[..., None]; th = scenery.half(th*a)/w[..., 0]
        a2[:3] = 0; a2[:, :3] = 0; a2[:, -3:] = 0; y, x = i//4*C, i % 4*C
        out[y:y+C, x:x+C] = np.dstack([rgb*.5, np.maximum(np.clip(a2*1.25, 0, 1), .008)]); nrm[y:y+C, x:x+C] = np.dstack([.5+.5*nor[..., 0], .5+.5*nor[..., 1], th])
        print("PROP far", name, turn, "covers %.2f" % a2.mean(), flush=True)
    with tempfile.TemporaryDirectory() as tmp:
        scenery.png4(pathlib.Path(tmp)/"green_far_a.png", out); scenery.png(pathlib.Path(tmp)/"green_far_n.png", nrm)
        subprocess.run(["python3", str(pathlib.Path(__file__).with_name("pack.py")), tmp, str(SURFACE)], check=True)

# ---- the green's furniture, from kit.py

BRONZE, PATINA, GRANITE, JOINT = "green_bronze", "green_patina", "green_granite", "green_joint"

def facing(part, n):
    """Turn a part made about +y so that its axis is `n`."""
    bmesh.ops.rotate(part.bm, verts=part.bm.verts, cent=(0, 0, 0), matrix=Vector((0, 1, 0)).rotation_difference(Vector(n).normalized()).to_matrix()); return part

def hoop(radius, thick, wide, mat, sides=48, ease=.003):
    """A flat band round +y, `thick` through and `wide` along the axis, its outer rims eased."""
    a, b = thick/2, wide/2; e = min(ease, a*.8)
    ring = [(a, -b+e), (a, b-e), (a-e, b), (-a, b), (-a, -b), (a-e, -b)] if e else [(a, -b), (a, b), (-a, b), (-a, -b)]
    return sweep([(radius*math.cos(2*math.pi*i/sides), 0, radius*math.sin(2*math.pi*i/sides)) for i in range(sides)], ring, mat, closed=True)

def tick(a, b, n, wide, mat):
    """A cut in a band, from a to b on its face `n`."""
    a, b = Vector(a), Vector(b); s = (b-a).cross(Vector(n)).normalized()*wide*.5; bm = bmesh.new(); f = bm.faces.new([bm.verts.new(p) for p in (a-s, a+s, b+s, b-s)]); f.normal_update()
    if f.normal.dot(Vector(n)) < 0: bmesh.ops.reverse_faces(bm, faces=[f])
    return Part(bm, mat, b-a)

def ticks(radius, count, long, mat, every=6):
    """Divisions cut in a band's outer face, every sixth of them longer."""
    out = []
    for i in range(count):
        a = 2*math.pi*(i+.5)/count; l = long*(.5 if i % every == 0 else .26); d = Vector((math.cos(a), 0, math.sin(a))); out.append(tick(d*(radius+.0008)-Y*l, d*(radius+.0008)+Y*l, d, .0045, mat))
    return out

@prop
def armillary():
    """Bands 2.5 m across for the sky's circles, with the pole where it stands at 28.6 north. Its middle is at 0."""
    R = 1.25; f = math.radians(145.-180.); north = Vector((-math.sin(f), 0, math.cos(f))); lat = math.radians(28.6)
    pole = (north*math.cos(lat)+Y*math.sin(lat)).normalized(); east = pole.cross(Y).normalized(); out = []
    def band(r, thick, wide, n, at=Vector(), marks=0, sides=48, mat=BRONZE):
        parts = [hoop(r, thick, wide, mat, sides, .003 if wide > .05 else 0.)]+([hoop(r-thick*.5-.0004, .0016, wide*.86, PATINA, sides, 0.)] if wide > .08 else [])
        if marks: parts += ticks(r+thick*.5, marks, wide*.62, PATINA)
        for p in parts: facing(p, n).move(*at)
        out.extend(parts)
    # The turning sphere: equator, tropics, polar circles, the ecliptic and two colures.
    tilt = math.radians(23.44)
    band(R, .012, .085, pole, marks=48)
    for s in (-1, 1):
        band(R*math.cos(tilt), .009, .030, pole, pole*s*R*math.sin(tilt)); band(R*math.sin(tilt), .009, .026, pole, pole*s*R*math.cos(tilt), sides=40)
    band(R*.984, .010, .120, (Matrix.Rotation(tilt, 3, east) @ pole), marks=48)
    side = pole.cross(east).normalized()
    for n in (side, (side+east*.02).cross(pole).normalized()): band(R*1.012, .012, .040, n)
    # The fixed meridian and the horizon it stands in.
    band(R*1.075, .022, .055, east, marks=48)
    h = R*1.16; out.append(hoop(h, .115, .016, BRONZE, 56, .004)); out.append(hoop(h+.030, .010, .0186, PATINA, 56, 0.)); out.append(hoop(h, .050, .030, "metal", 56, 0.).move(y=-.022))
    for i in range(36):
        a = 2*math.pi*i/36; d = Vector((math.cos(a), 0, math.sin(a))); out.append(tick(d*(h-.045)+Y*.0088, d*(h+(.018 if i % 3 == 0 else -.010))+Y*.0088, Y, .005, PATINA))
    # The axle, its bearings on the meridian, and a small Earth.
    out.append(cyl(-pole*R*1.13, pole*R*1.13, .014, "metal", sides=12)); out.append(lathe([(0, -.17)]+[(.17*math.cos(math.radians(a)), .17*math.sin(math.radians(a))) for a in range(-72, 90, 18)]+[(0, .17)], BRONZE, 24))
    for s in (-1, 1):
        out.append(cyl(pole*s*R*1.030, pole*s*R*1.125, .040, "metal", sides=20, bevel=.006)); out.append(cyl(pole*s*R*1.125, pole*s*R*1.150, .026, BRONZE, end=.012, sides=16, bevel=.004)); out.append(cyl(pole*s*.168, pole*s*.20, .026, "metal", sides=16))
        for k in range(6):
            a = k*1.0472; d = (east*math.cos(a)+side*math.sin(a))*.031; out.append(cyl(pole*s*R*1.120+d, pole*s*(R*1.120+.012)+d, .0055, "metal", sides=6, bevel=.001))
    # Four legs that spring from the plinth and turn out under the horizon.
    for k in range(4):
        a = math.radians(45+90*k); d = Vector((math.cos(a), 0, math.sin(a))); foot = -R*1.35
        path = bend([d*.74+Y*(foot+.03), d*.70+Y*(foot+.34), d*(h-.06)+Y*-.42, d*h+Y*-.034], .55, 6)
        out.append(sweep(path, rounded(.050, .034, .010, 2), "metal", grain=Y))
        out.append(box((.17, .018, .17), d*.74+Y*(foot+.009), "metal", bevel=.004).turn(-45-90*k, Y, tuple(d*.74+Y*foot)))
        t = Vector((-d.z, 0, d.x))
        for i, j in ((-1, -1), (-1, 1), (1, -1), (1, 1)): out.append(cyl(d*(.74+.06*i)+t*.06*j+Y*(foot+.017), d*(.74+.06*i)+t*.06*j+Y*(foot+.036), .0115, "metal", sides=6, bevel=.002))
        out.append(box((.10, .012, .07), d*h+Y*-.040, "metal", bevel=.003).turn(-45-90*k, Y, tuple(d*h)))
    return out, {"floor": False, "reach": .22}

def lettering(text, size, mat, depth=.004):
    curve = bpy.data.curves.new("t", 'FONT'); curve.body = text; curve.size = size; curve.extrude = depth/2; curve.align_x = 'CENTER'; curve.align_y = 'CENTER'; curve.resolution_u = 1; curve.space_character = 1.35
    obj = bpy.data.objects.new("t", curve); bpy.context.scene.collection.objects.link(obj); bpy.context.view_layer.update()
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); bm = bmesh.new(); bm.from_mesh(mesh); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return Part(bm, mat, X, 30.)

@prop
def plinth():
    """Two steps of dressed granite, 4.4 m square and .90 m high, jointed, on a mortar core. Each side of the
    upper one names the quarter it looks to."""
    out = [box((4.33, .413, 4.33), (0, .2065, 0), JOINT, bevel=0.), box((2.29, .48, 2.29), (0, .653, 0), JOINT, bevel=0.)]
    # Risers of the lower step, then its top: a border of long stones round square ones.
    for s in range(4):
        x = -2.18
        for w in (.86, 1.12, .78, 1.02, .58): out.append(box((w-.006, .318, .09), (x+w/2, .165, 2.133), GRANITE, bevel=.004).turn(90*s)); x += w
        x = -2.2
        for w in (1.10, .96, 1.18, .76): out.append(refine(box((w-.005, .090, .40), (x+w/2, .375, 2.0), GRANITE, bevel=.011), .8).turn(90*s)); x += w
        for i in range(4): out.append(refine(box((.7475, .085, .585), (-1.80+.7525*(i+.5), .374, 1.503), GRANITE, bevel=.004), .7).turn(90*s))
    # The upper step: a base course, the band that is written on, and a cornice.
    for s, word in enumerate(("SEPTENTRIO", "OCCIDENS", "MERIDIES", "ORIENS")):
        out.append(box((2.396 if s % 2 else 2.21, .090, .10), (0, .465, 1.148), GRANITE, bevel=.012, segments=3).turn(90*s))
        for i, w in enumerate((.70, .92, .70)): out.append(refine(box((w-.004, .262, .08), ((-.81, 0, .81)[i], .643, 1.121), GRANITE, bevel=.0035), .5).turn(90*s))
        out.append(lettering(word, .150, "green_post").move(0, .640, 1.1625).turn(90*s))
    for i in range(2):
        for j in range(2): out.append(refine(box((1.195, .118, 1.195), (-.60+1.2*i, .841, -.60+1.2*j), GRANITE, bevel=.013), .5))
    return out, {"rays": 40}

@prop
def lamp_post():
    """A path light 3.42 m high: a bolted foot, a cast base with its door, a drawn steel shaft, and louvres round the lamp."""
    S = 14; M = "green_post"; out = [box((.24, .014, .24), (0, .007, 0), M, bevel=.003)]
    for i, j in ((-1, -1), (-1, 1), (1, -1), (1, 1)): out += [cyl((.092*i, .012, .092*j), (.092*i, .026, .092*j), .012, "metal", sides=6, bevel=0.), cyl((.092*i, .02, .092*j), (.092*i, .040, .092*j), .006, "metal", sides=6, bevel=0.)]
    out.append(lathe([(.098, .012), (.098, .030), (.074, .052), (.062, .075), (.0615, .60), (.064, .612), (.064, .630), (.056, .648), (.047, .70), (.0445, .74), (.034, 2.98), (.034, 3.02)], M, S))
    # Door to the fuse, with its lock.
    out.append(box((.052, .29, .012), (0, .335, .0565), M, bevel=.004, segments=1)); out.append(cyl((0, .43, .060), (0, .43, .0655), .008, "metal", sides=8, bevel=0.)); out.append(cyl((0, .24, .060), (0, .24, .0645), .006, "metal", sides=6, bevel=0.))
    out.append(box((.005, 2.2, .004), (0, 1.86, -.0405), M, bevel=0.).turn(.29, X, (0, .74, -.0445)))
    # The lantern.
    out.append(lathe([(.034, 3.00), (.050, 3.01), (.050, 3.03), (.115, 3.045), (.118, 3.052), (.118, 3.062), (.050, 3.066)], M, 20))
    out.append(lathe([(.052, 3.066), (.052, 3.330)], "lamp", 16))
    for i in range(4):
        y = 3.105+.056*i; out.append(lathe([(.064, y+.020), (.112, y-.004), (.066, y+.024)], M, 16))
    for i in range(3): a = math.radians(30+120*i); out.append(cyl((.106*math.cos(a), 3.05, .106*math.sin(a)), (.106*math.cos(a), 3.34, .106*math.sin(a)), .0055, M, sides=6, bevel=0.))
    out.append(lathe([(0, 3.325), (.168, 3.325), (.176, 3.318), (.180, 3.322), (.178, 3.336), (.115, 3.368), (.044, 3.388), (.030, 3.412), (0, 3.418)], M, 20))
    return out, {"reach": .16}

@prop
def kerb():
    """A metre of granite edging, .12 m wide, its top at 0 and its arrises worn."""
    p = refine(box((.994, .12, .12), (0, -.06, 0), GRANITE, bevel=.012, segments=1), .5); r = random.Random(3)
    for v in p.bm.verts:
        if v.co.y > -.03: v.co += Vector((0, r.uniform(-.003, .001), r.uniform(-.0025, .0025)))
    return [p], {"rays": 24}

def stone_(seed, size, points=15):
    """A boulder: the hull of a few points, its edges knocked off and its faces broken."""
    r = random.Random(seed); bm = bmesh.new()
    for _ in range(points):
        d = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()*r.uniform(.82, 1.); bm.verts.new((d.x*size[0], d.y*size[1], d.z*size[2]))
    hull = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=list({g for g in hull["geom_interior"]+hull["geom_unused"] if isinstance(g, bmesh.types.BMVert)}), context='VERTS')
    bmesh.ops.dissolve_limit(bm, angle_limit=.16, verts=bm.verts, edges=bm.edges); bevelled(bm, min(size)*.10, 1, 12.); bmesh.ops.triangulate(bm, faces=bm.faces)
    for v in bm.verts: v.co *= 1.+r.uniform(-.022, .022)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return Part(bm, "green_rock", X, 50.)

@prop
def boulder_a(): return [stone_(1, (1.0, .62, .78)).move(y=.25)], {"reach": .8, "rays": 32}
@prop
def boulder_b(): return [stone_(2, (.80, .50, .95)).move(y=.18)], {"reach": .8, "rays": 32}
@prop
def boulder_c(): return [stone_(7, (.70, .34, .52), 12).move(y=.10), stone_(8, (.34, .22, .30), 9).move(.72, .06, .42), stone_(9, (.22, .15, .26), 8).move(.30, .04, .72)], {"reach": .6, "rays": 32}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]; names = argv[1:] or [*PLANTS, *PROPS, "far"]
    for name in names:
        if name == "far": far()
        elif name in PLANTS:
            write_plant(name, PLANTS[name](1.), argv[0])
            if name.startswith("tree"): write_plant(name+"_mid", PLANTS[name](.34), argv[0])
        else:
            random.seed(name); made = PROPS[name](); extra = {}
            if isinstance(made, tuple): made, extra = made
            export(name, made, argv[0], **extra)

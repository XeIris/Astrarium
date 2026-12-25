"""The runabout's and the minibus's own tiles.

    model_sources/campus/build.sh maps motor [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
import bpy
from surfaces import *
MAKERS.clear()

def letters(size, *rows):
    """Where words cover a tile `size` metres across, 0 to 1: each (words, u, v, how tall, how wide each letter is)
    from the left end of its foot, v up. Blender's own Inter."""
    k = 3; out = np.zeros((N*k, N*k), bool)
    for words, u, v, high, wide in rows:
        c = bpy.data.curves.new("t", 'FONT'); c.body = words; c.font = bpy.data.fonts.load(bpy.utils.system_resource('DATAFILES', path='fonts')+'/Inter.woff2', check_existing=True)
        c.size = high/.727; c.offset = high*.012; c.space_character = 1.08; o = bpy.data.objects.new("t", c); bpy.context.scene.collection.objects.link(o)
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.calc_loop_triangles()
        p = np.array([(q.co.x*wide+u, 1.-(q.co.y+v)/size) for q in me.vertices])*[N*k/size, N*k]
        for t in me.loop_triangles:
            a, b, d = p[list(t.vertices)]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), d)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), d)).astype(int)
            y, x = np.mgrid[y0:y1+1, x0:x1+1]; e = [(q[0]-r[0])*(y+.5-r[1])-(q[1]-r[1])*(x+.5-r[0]) for r, q in ((a, b), (b, d), (d, a))]
            hit = np.all([s >= 0 for s in e], 0) | np.all([s <= 0 for s in e], 0); out[y[hit] % (N*k), x[hit] % (N*k)] = True
        bpy.data.objects.remove(o)
    return out.reshape(N, k, N, k).mean((1, 3))

def across(size):
    """Metres along u and up v at each point of a tile."""
    y, x = np.mgrid[0:N, 0:N]; return (x+.5)/N*size, (1.-(y+.5)/N)*size

@surface(.5)
def motor_tread():
    """A tyre laid flat, u round it and v across: the outer wall, a shoulder, the tread, and back. A quarter of a turn."""
    u, v = across(.5); m = np.minimum(v, .5-v); h = np.zeros((N, N)); fine = band(301, 70, 480, .3)
    saw = lambda x, pitch: np.abs((x/pitch) % 1.-.5)*2
    slot = lambda d, w: step(w*.5+.0012, w*.5-.0008, d)
    t = v-.25; blocks = .5/16
    rib = sum(slot(np.abs(np.abs(t)-c), w) for c, w in ((.022, .0085), (.066, .0085)))
    lean = u+.10*np.abs(t)+.004*np.sin(t*90); cuts = slot((saw(lean, blocks))*blocks*.5, .0052)*step(.024, .030, np.abs(t)); sipes = slot(saw(lean+blocks*.5, blocks)*blocks*.5, .0014)
    tread = np.clip(rib+cuts, 0., 1.); on = step(.130, .127, np.abs(t))
    h = on*(-.0040*tread-.0012*sipes*(1-tread)); dark = on*(.62*tread+.25*sipes*(1-tread))
    # The shoulder's slots, a ring of fine ribs, the bead's rim, and what is written there.
    edge = step(.098, .101, m)*step(.128, .125, m); c = slot(saw(u, blocks)*blocks*.5, .0060)*edge; h -= .0026*c; dark = np.maximum(dark, .5*c)
    comb = step(.074, .076, m)*step(.095, .093, m); h += .00055*comb*np.abs(np.sin(np.pi*u/.5*150)); h += .0008*(step(.070, .072, m)*step(.075, .073, m)+step(.020, .022, m)*step(.027, .025, m))
    word = letters(.5, ("CRESCENT", .030, .040, .0165, 1.15), ("185/60 R15 84H", .285, .042, .0115, 1.)); h += .0008*blur(word, 1.)
    c = grey((1.-dark)*(1.+.05*fine+.05*band(302, 1, 8, 1.2)+.12*word)); return c, h+.00003*fine, .05*fine-.05*word+.04*band(303, 2, 14, 1.)

@surface(.2)
def motor_tweed():
    """A soft basket weave in a mixed yarn, two threads over two (T a multiple of four), with a paler fleck."""
    T = 56; y, x = np.mgrid[0:N, 0:N]*T/N; wx, wy = x+.07*band(311, 5, 40), y+.07*band(312, 5, 40)
    i, j = np.floor(wx).astype(int), np.floor(wy).astype(int); a, b = wx-i-.5, wy-j-.5; over = ((i//2+j//2) % 2) == 0
    p, q = np.sqrt(np.clip(1-(2*a)**2, 0, 1)), np.sqrt(np.clip(1-(2*b)**2, 0, 1)); h = np.where(over, .6*p+.4*np.cos(np.pi*b)*p, .6*q+.4*np.cos(np.pi*a)*q)
    r = rng(313); yarn = np.where(over, r.uniform(-1, 1, T)[i % T], r.uniform(-1, 1, T)[j % T]); thread = np.where(over, i % T, T+j % T); along = np.where(over, wy, wx)
    fleck = step(.80, .93, np.sin(along*1.9+r.uniform(0, 40, 2*T)[thread])*.5+.5)*(r.random(2*T)[thread] > .45); fuzz = band(314, 120, 500, .1)
    c = grey(.62+.46*h+.10*yarn+.05*fuzz)*(1.+fleck[..., None]*np.array([.62, .56, .46]))
    return c, .00034*h+.00003*fuzz, .03*fuzz

@surface(.2)
def motor_plain():
    """Nothing at all, and its roughness high enough that what is `bare` on it is so evenly (finish.gdshader)."""
    return np.ones((N, N, 3)), np.zeros((N, N)), np.full((N, N), .12)

def number(words):
    """A number plate in the tile's lower left corner, .42 by .11 m, and plain enamel round it. The band at its
    left end has the campus's mark: a ring, with something in orbit on it."""
    s = .6; u, v = across(s); word = letters(s, (words, .122, .0245, .061, 1.02)); inside = lambda d: step(.0004, -.0004, d)
    frame = inside(np.maximum(np.maximum(u-.4165, .0035-u), np.maximum(v-.1065, .0035-v)))-inside(np.maximum(np.maximum(u-.4145, .0055-u), np.maximum(v-.1045, .0055-v)))
    band_ = inside(np.maximum(np.maximum(u-.064, .0055-u), np.maximum(v-.1045, .0055-v))); d = np.hypot(u-.0348, v-.055); mark = inside(np.abs(d-.0165)-.0022); dot_ = inside(np.hypot(u-.0348-.0130, v-.055-.0130)-.0052); gap = inside(np.hypot(u-.0348-.0130, v-.055-.0130)-.0082)
    ink = np.clip(word+frame, 0, 1); c = grey(1.+.012*band(321, 1, 14, 1.2)); c = mix(c, np.array([.055, .058, .066])*np.ones((N, N, 3)), ink); c = mix(c, np.array([.050, .115, .165])*np.ones((N, N, 3)), band_)
    c = mix(c, np.ones((N, N, 3)), mark*(1-gap)*band_); c = mix(c, np.array([.78, .23, .045])*np.ones((N, N, 3)), dot_)
    return c, .0007*blur(np.clip(word+frame, 0, 1), 1.4), .03*band(322, 1, 14, 1.2)

for id_, words in (("a", "CR 014"), ("b", "CR 027"), ("c", "CR 033"), ("d", "CR 058"), ("coach", "CR 201")): MAKERS["motor_plate_"+id_] = ((lambda w=words: number(w)), .6)

if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--")+1:])

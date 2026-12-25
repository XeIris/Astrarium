"""The Trade and Recreation area's own tiles: the beach's sand, and the Moon as the gallery's display turns it."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
MAKERS.clear()

@surface(2.4)
def quay_sand():
    """Dry sand that people have crossed: wind ripples, soft prints with a raised rim, broken shell."""
    y, x = np.mgrid[0:N, 0:N]/N
    fine, mid, broad = band(301, 120, 500, .2), band(302, 14, 70, .8), band(303, 1, 7, 1.3)
    bend = .05*band(304, 1, 6, 1.2)+.012*band(305, 6, 24, 1.)
    ripple = np.sin(2*np.pi*(17*y+3*x+3.2*bend*8)); calm = step(-.6, .8, broad)
    h = .0042*ripple*calm+.0042*mid+.0005*fine
    r = rng(306); print_ = np.zeros((N, N)); rim = np.zeros((N, N))
    for walk in range(4):
        a, px, py = r.random()*2*np.pi, r.random(), r.random()
        for k in range(11):
            cx = (px+np.cos(a)*k*.27-np.sin(a)*(.035 if k % 2 else -.035)) % 1; cy = (py+np.sin(a)*k*.27+np.cos(a)*(.035 if k % 2 else -.035)) % 1
            dx, dy = (x-cx+.5) % 1-.5, (y-cy+.5) % 1-.5; t = a+r.normal(0, .12)
            u, v = (dx*np.cos(t)+dy*np.sin(t))*2.4, (-dx*np.sin(t)+dy*np.cos(t))*2.4
            d = np.hypot(u/.145, v/(.050+.012*step(-.05, .12, u)))+.10*mid*.4
            deep = r.uniform(.5, 1.)
            print_ = np.maximum(print_, step(1.12, .62, d)*deep); rim = np.maximum(rim, np.exp(-((d-1.32)/.20)**2)*deep)
    h = h*(1-.8*print_)-.016*print_+.0065*rim
    d, e, who = cells(307, 120); bit = step(.17, .09, d)*(per(who, 308) > .955); dark = step(.15, .07, d)*(per(who, 309) < .05)
    tone = 1.+.05*fine+.030*mid+.05*broad-.07*print_+.04*rim+.42*bit-.45*dark
    c = grey(tone)*(1.+.02*broad[..., None]*np.array([1., 0., -1.]))
    return c, h+.0015*bit, .04*mid+.03*fine-.16*print_+.05*rim

@surface(1.)
def quay_moon():
    """The Moon's near and far sides from the project's own map (assets/planet-maps/moon-lro.jpg)."""
    import bpy
    img = bpy.data.images.load(str((pathlib.Path(__file__).parent/"../../assets/planet-maps/moon-lro.jpg").resolve()))
    w, h = img.size; a = np.array(img.pixels[:], dtype=float).reshape(h, w, 4)[::-1, :, :3]
    a = a.reshape(N, h//N, N, w//N, 3).mean((1, 3))
    return a, np.zeros((N, N)), np.zeros((N, N))

def write_moon(out):
    """Kept as it is seen and not as a ratio, since its shader shows it unlit."""
    c, _, _ = MAKERS["quay_moon"][0](); png(out/"quay_moon_a.png", c); png(out/"quay_moon_n.png", np.full((N, N, 3), .5))
    print("SURFACE quay_moon", "%.2f..%.2f" % (c.min(), c.max()))

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]; names = argv[1:] or list(MAKERS)
    if "quay_moon" in names: write_moon(pathlib.Path(argv[0]))
    main([argv[0]]+[n for n in names if n != "quay_moon"] if any(n != "quay_moon" for n in names) else [argv[0], "quay_sand"])

"""The station's own tiles: glued timber, ceiling planks, and what is underfoot.

    model_sources/campus/build.sh maps station [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
MAKERS.clear()

def grid():
    y, x = np.mgrid[0:N, 0:N]/N
    return x, y

@surface(1.28)
def hall_lam():
    """Glued larch: 40 mm boards laid flat on one another, u along them, some finger-jointed."""
    x, y = grid(); boards = 32
    k = np.floor(y*boards).astype(int); v = y*boards-k
    r = rng(201); shift = r.random(boards)*N; tone = r.uniform(-1, 1, boards)
    # Each board is cut from another log, so the grain does not carry over the glue.
    grain = np.zeros((N, N)); fibre = streaks(202, 5, 420, .3); rings = streaks(203, 1.6, 150, .35)
    rows = np.arange(N)[:, None]; cols = (np.arange(N)[None, :]+shift[k[:, :1]].astype(int)) % N
    grain = rings[rows, cols]
    glue = step(.045, 0., np.minimum(v, 1.-v))
    joint = np.zeros((N, N)); at = r.random(boards); has = r.random(boards) > .45
    d = (x-at[k]+.5) % 1.-.5
    comb = np.abs(d*1.28-.009*(2.*np.abs((v*5.) % 1.-.5)-.5))
    joint = step(.0016, 0., comb)*has[k]
    c = grey(1.+.085*tone[k]+.055*grain+.03*fibre-.20*glue-.24*joint)*(1.+.02*tone[k][..., None]*np.array([1., 0., -1.6]))
    return c, .00004*fibre-.00016*glue-.0001*joint, .03*fibre+.05*glue+.03*tone[k]

@surface(.6)
def hall_slat():
    """Folded aluminium planks, 150 mm apart with an open joint, u along them."""
    x, y = grid(); k = np.floor(y*4).astype(int); v = (y*4-k)*.15
    edge = np.minimum(v, .15-v)
    gap = step(.0078, .0062, edge); roll = np.clip((edge-.007)/.007, 0., 1.)
    tone = rng(211).uniform(-1, 1, 4)[k]; haze = band(212, 1, 12, 1.2); ripple = streaks(213, 3, 40, .8)
    c = grey((1.+.012*tone+.012*haze)*(1.-.88*gap)*(1.-.10*(1.-roll)))
    return c, .0035*np.sqrt(roll*(2.-roll))-.004*gap+.00007*ripple, .04*haze+.35*gap

@surface(.4)
def hall_tactile():
    """Paving that warns a foot or a cane: flat-topped blisters 50 mm apart."""
    x, y = grid(); d = np.hypot((x*8) % 1.-.5, (y*8) % 1.-.5)*.05
    dome = step(.0135, .0085, d); top = step(.0095, .0075, d); fine = band(221, 60, 480, .3); cloud = band(222, 1, 10, 1.2)
    ring = step(.0165, .0135, d)-dome
    seam = step(.0022, .0012, np.minimum(np.minimum(x, 1.-x), np.minimum(y, 1.-y))*.4)
    c = grey(1.+.06*top-.10*ring+.03*fine+.04*cloud-.45*seam)
    return c, .0048*dome+.00008*fine-.002*seam, .03*fine-.12*top+.06*ring+.1*seam

@surface(.4)
def hall_guide():
    """Bars that lead the way along u."""
    x, y = grid(); v = np.abs((y*5) % 1.-.5)*.08; along = np.abs(x-.5)*.4
    bar = step(.0175, .0125, v)*step(.194, .188, along); top = step(.0135, .0110, v)*step(.190, .184, along)
    fine = band(231, 60, 480, .3); cloud = band(232, 1, 10, 1.2); seam = step(.0022, .0012, np.minimum(x, 1.-x)*.4)
    return grey(1.+.08*top+.03*fine+.04*cloud-.45*seam), .0045*bar+.00008*fine-.002*seam, .03*fine-.12*top+.1*seam

@surface(.3)
def hall_mat():
    """Entrance matting: aluminium bars along u with ribbed pile between them."""
    x, y = grid(); v = np.abs((y*10) % 1.-.5)*.03
    bar = step(.0044, .0036, v); d, e, who = cells(241, 110, .8); tuft = np.clip(1.-(1.4*d)**2, 0., 1.)
    lie = streaks(242, 60, 420, .1); fleck = per(who, 243, -.10, .10)
    c = grey(np.where(bar > .5, 2.4+.10*streaks(244, 5, 400, .1), .62+.30*tuft+fleck))
    return c, np.where(bar > .5, .0016, .0011*tuft-.0006), np.where(bar > .5, -.48+.04*lie, .06)

@surface(.4)
def hall_grate():
    """A stainless drain cover: bars along u at 12.5 mm, rods across."""
    x, y = grid(); v = np.abs((y*32) % 1.-.5)*.0125; w = np.abs((x*8) % 1.-.5)*.05
    bar = step(.0030, .0022, v); rod = step(.0032, .0024, w); s = streaks(251, 6, 500, .1)
    solid = np.maximum(bar, .72*rod)
    return grey(.10+solid*(1.7+.08*s)), .004*bar+.0022*rod*(1.-bar), .25-.25*solid+.03*s

@surface(2.4)
def hall_form():
    """Concrete cast against ply 1.2 m by 2.4 m, u level: board joints, tie holes, the odd run of water."""
    c, h, r = concrete(); x, y = grid()
    k = np.floor(y*2).astype(int); v = (y*2-k)*1.2; u = (x*2.4+1.2*k) % 2.4
    edge = np.minimum(np.minimum(v, 1.2-v), np.minimum(u, 2.4-u)); seam = step(.0065, .0025, edge); lip = step(.02, .006, edge)
    du = np.abs((u % 1.2)-.6); dv = np.abs((v % .6)-.3); d = np.hypot(du, dv)
    hole = step(.0125, .0105, d); cone = step(.022, .0125, d)-hole
    tone = rng(261).uniform(-1, 1, (2, 2))[k, (u > 1.2).astype(int)*0]
    c = c*(1.+.035*tone-.20*seam+.035*lip-.62*hole-.10*cone)[..., None]
    return c, h*.6-.0016*seam-.006*hole-.0022*cone, r+.08*seam+.1*hole

if __name__ == "__main__": main(sys.argv[sys.argv.index("--")+1:])

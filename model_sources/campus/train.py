"""The train's own tiles.

    model_sources/campus/build.sh maps train [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
MAKERS.clear()

@surface(.24)
def car_moquette():
    """Cut pile woven in rows, with a small staggered figure of light and dark dashes."""
    ROWS_ = 128; y, x = np.mgrid[0:N, 0:N]/N
    sway = band(201, 4, 30); rows = np.abs(np.sin(np.pi*(ROWS_*y+.05*sway))); tuft = np.abs(np.sin(np.pi*(ROWS_*x+.5*(np.floor(ROWS_*y) % 2)+.07*band(202, 6, 40))))
    fuzz = band(203, 130, 500, .1); lean = band(204, 2, 18, 1.)
    def dash(across, down, ox, oy, w, h, slant):
        v = (y*down+oy) % 1.; row = np.floor(y*down+oy); u = (x*across+ox+.5*(row % 2)+slant*(v-.5)) % 1.
        blur_ = .025
        return step(w+blur_, w, np.abs(u-.5)*2)*step(h+blur_*3, h, np.abs(v-.5)*2)
    light, dark = dash(6, 12, .0, .0, .34, .30, .35), dash(6, 12, .5, .0, .20, .24, .35); fine = dash(24, 24, .25, .5, .22, .22, 0.)
    h = .55*rows**.5+.45*tuft**.5
    v = (.80+.20*h+.05*fuzz+.045*lean)*(1.+.62*light-.34*dark+.16*fine)
    c = grey(v)*(1.+light[..., None]*np.array([.10, .03, -.10]))
    return c/c.mean(), .00022*h+.00002*fuzz, .03*fuzz-.03*lean

@surface(.5)
def car_fleck():
    """Sheet flooring: chips of three tones in a grained face."""
    d, e, who = cells(211, 110); v = per(who, 212); chip = step(.42, .30, d)
    c = 1.+chip*np.where(v > .90, .42, np.where(v > .78, -.36, np.where(v < .08, .20, 0.)))+.02*band(213, 60, 400, .3)+.03*band(214, 1, 8, 1.2)
    grain = band(215, 70, 300, .3)
    return grey(c), .000035*grain, .04*grain+.05*band(216, 1, 10, 1.2)

if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--")+1:])

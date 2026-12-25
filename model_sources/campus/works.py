"""The Manufacturing area's own tiles: ribbed sheet, and the crinkled foil that wraps spacecraft."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *
MAKERS.clear()

@surface(1.)
def works_rib():
    """Sheet folded in ribs along u, four to the tile: flat pans with a narrow rib between."""
    y, x = np.mgrid[0:N, 0:N]/N; v = np.abs((y*4) % 1.-.5)*.25
    rib = step(.046, .030, v); fine = band(301, 60, 420, .4); run = streaks(302, 2, 70, .5); cloud = band(303, 1, 8, 1.3)
    side = step(.050, .046, v)*step(.028, .032, v)
    return grey(1.+.05*rib-.10*side+.016*run+.02*cloud), .020*rib+.00002*fine, .03*cloud+.03*run

@surface(.8)
def works_foil():
    """Film laid loose over blankets: flat facets between creases, no two leaning alike."""
    h = np.zeros((N, N)); y, x = np.mgrid[0:N, 0:N]/N; bend = 18*band(311, 1, 8, 1.2); tone = np.zeros((N, N))
    for k, (across, high) in enumerate(((7, .011), (15, .0045))):
        d, e, who = cells(312+k, across, .95); lean = per(who, 320+k, -1., 1.)
        ridge = np.clip(1.-(e-d)*2.4, 0., 1.)**2
        h += high*warp(ridge*(.6+.4*lean), bend, -bend); tone += warp(per(who, 330+k, -1., 1.), bend, -bend)
    return grey(1.+.10*tone+.03*band(316, 4, 60, .8)), h, .05*tone+.04*band(317, 30, 300, .4)

if __name__ == "__main__": main(sys.argv[sys.argv.index("--")+1:])

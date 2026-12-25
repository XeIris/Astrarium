"""The Launch area's own tiles: steel grating and blister paving."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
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

if __name__ == "__main__": main(sys.argv[sys.argv.index("--")+1:])

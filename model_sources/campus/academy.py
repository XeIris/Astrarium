"""The Academic area's own tiles: slatted walls, cork, a rug and a blanket. And two pictures: a shelf of
library books, and a sheet of covers and open pages.

    model_sources/campus/build.sh maps academy [name ...]
"""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from surfaces import *

MAKERS.clear()

@surface(.6)
def acad_slat():
    """Oak slats 42 mm wide, 18 apart, over black felt. They run along u."""
    K = 10; y, x = np.mgrid[0:N, 0:N]; v = (y*K/N) % 1.; row = y*K//N; r = rng(301)
    grain = streaks(302, 4, 380, .4); long_ = streaks(303, 1.5, 60, .8); push = r.integers(0, N, K)[row]
    g = grain[y, (x+push) % N]+.7*long_[y, (x+push) % N]; tone = r.uniform(-1., 1., K)[row]
    d = np.abs(v-.5); on = step(.362, .348, d); edge = step(.30, .35, d)*on
    c = mix(grey(np.full((N, N), .10)), grey(1.+.07*tone+.045*g-.10*edge)*np.array([1.03, 1., .95]), on)
    return c, .004*on*(1.-.25*edge)+.00006*g*on, .14*(1.-on)+.03*g*on

@surface(.5)
def acad_cork():
    d, e, who = cells(311, 74, .95); v = per(who, 312); fine = band(313, 60, 460, .3); crack = step(.10, 0., e-d)
    c = grey(1.+.20*(v-.5)-.34*(v > .93)-.18*crack+.05*fine)*(1.+.05*per(who, 314, -1, 1)[..., None]*np.array([1., 0., -1.]))
    return c, .0002*(v-.5)-.0004*crack+.00006*fine, .05*fine

@surface(.8)
def acad_rug():
    """A flat-woven rug: bands of steps and diamonds, wool on a cotton warp. Bands run along u."""
    T = 160; y, x = np.mgrid[0:N, 0:N]*T/N; i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    rust, cream, blue, dark = np.array([1.42, .72, .52]), np.array([1.55, 1.46, 1.30]), np.array([.62, .80, .98]), np.array([.42, .40, .42])
    a = np.abs((i % 32)-15.5)//2; b_ = np.abs((j % 32)-15.5)//2; dia = a+b_; band_ = (j//32) % 5
    c = np.where((dia < 7)[..., None], cream, rust); c = np.where((dia < 4)[..., None], blue, c); c = np.where((dia < 2)[..., None], rust, c)
    c = np.where(((band_ == 1) | (band_ == 3))[..., None], np.where((((i//4+j//4) % 4) < 2)[..., None], blue, dark), c)
    c = np.where((band_ == 4)[..., None], np.where((np.abs((j % 32)-15.5) < 6)[..., None], cream, rust), c)
    c = np.where(((j % 32 < 2) | (j % 32 > 29))[..., None], dark, c)
    u, v = x-i-.5, y-j-.5; rib = np.sqrt(np.clip(1.-(1.9*v)**2, 0, 1))*(.75+.25*np.cos(2*np.pi*u)); yarn = rng(321).uniform(-1, 1, (T, T))[j % T, i % T]
    return c*grey(.62+.45*rib+.06*yarn+.05*band(322, 1, 12)), .0008*rib, .02*band(323, 80, 400, .2)

@surface(.4)
def acad_wool():
    """A blanket in a broad check, brushed until the weave is soft."""
    T = 96; y, x = np.mgrid[0:N, 0:N]*T/N; i, j = np.floor(x).astype(int) % T, np.floor(y).astype(int) % T
    def line(k): return np.where(k % 48 < 20, 0, np.where(k % 48 < 23, 1, np.where(k % 48 < 41, 2, 1)))
    hue = np.array([[1.30, 1.22, 1.05], [1.35, .74, .50], [.62, .76, .80]]); over = ((i+j) % 4) < 2
    c = np.where(over[..., None], hue[line(i)], hue[line(j)]); fuzz = band(332, 40, 420, .5)
    u, v = x % 1.-.5, y % 1.-.5; h = np.where(over, np.sqrt(np.clip(1-(1.8*u)**2, 0, 1)), np.sqrt(np.clip(1-(1.8*v)**2, 0, 1)))
    return blur(c[..., 0], 2)[..., None]*[1, 0, 0]+blur(c[..., 1], 2)[..., None]*[0, 1, 0]+blur(c[..., 2], 2)[..., None]*[0, 0, 1]+grey(.07*fuzz+.12*(h-.7)), .0003*h+.00008*fuzz, .03*fuzz

# ---- pictures, in their own colours (shaders/expedition/print.gdshader)

BOOK_ROWS, BOOK_WIDE = 4, 1.2
def runs(seed=341):
    """Books as they stand, in runs of one height and depth: (row, left, right, height, depth, [right edge of each])."""
    r = np.random.default_rng(seed); out = []
    for row in range(BOOK_ROWS):
        x = 0.
        while x < BOOK_WIDE-.02:
            end = min(x+r.uniform(.07, .24), BOOK_WIDE)
            if BOOK_WIDE-end < .06: end = BOOK_WIDE
            cuts, at = [], x
            while at < end-1e-6:
                at = min(at+r.uniform(.016, .044), end)
                if end-at < .014: at = end
                cuts.append(at)
            out.append((row, x, end, r.uniform(.185, .268), r.uniform(.15, .215), cuts)); x = end
    return out

CLOTHS = [(.17, .23, .33), (.38, .16, .13), (.62, .56, .45), (.18, .28, .24), (.67, .63, .55), (.47, .36, .20), (.23, .23, .27), (.55, .30, .16), (.29, .38, .44), (.70, .68, .63), (.30, .19, .26), (.12, .30, .34)]
def shelf():
    """The spines of runs(), 1.2 m along u, a row to each .3 m of v, each with its shelf mark on a white label."""
    c = np.full((N, N, 3), .05); weave = band(342, 120, 480, .1); r = rng(343); P = N/BOOK_WIDE; tall = N//BOOK_ROWS
    for row, a, _, high, _, cuts in runs():
        foot = N-row*tall; left = a; hue = CLOTHS[r.integers(len(CLOTHS))]; series = r.random() < .22
        for right in cuts:
            if not series: hue = CLOTHS[r.integers(len(CLOTHS))]
            x0, x1 = int(round(left*P)), int(round(right*P)); w = x1-x0; h = int(high*P*(1. if series else r.uniform(.97, 1.))); left = right
            s = np.s_[max(foot-int(high*P)-2, foot-tall):foot, x0:x1]; c[s] = np.array(hue)*r.uniform(.88, 1.14); ink = np.array([.70, .63, .44]) if sum(hue) < 1.3 else np.array([.15, .16, .19])
            for at, t in (((.80, 2), (.94, 2)) if r.random() < .55 else ((.90, 9),)): y = foot-int(at*h); c[y-t:y, x0+1:x1-1] = c[y-t:y, x0+1:x1-1]*.25+ink*.75
            m = (x0+x1)//2; q = max(1, int(w*.14))
            for y in range(foot-int(.76*h), foot-int(.36*h), 2):
                if r.random() < .74 and w > 11: c[y:y+2, m-q:m+q] = c[y:y+2, m-q:m+q]*.3+ink*.7
            lab = foot-int(.10*h); c[lab-26:lab, x0+1:x1-1] = (.80, .79, .74)
            for k in range(3): c[lab-22+8*k:lab-19+8*k, x0+3:x1-3] = (.25, .25, .28)
            side = np.clip(np.abs(np.arange(w)-(w-1)/2)/(w/2), 0, 1); c[s] *= (1.-.45*side**6)[None, :, None]
    return c*(1.+.025*weave)[..., None]

def _dist(cx, cy, x, y): return np.hypot(x-cx, y-cy)

def prints():
    """A metre square: twelve covers .21 by .28 m in the upper rows, then two spreads of pages and four notes."""
    s = np.full((N, N, 3), .5); r = rng(351); W, H = 215, 287
    def lay(a, d, colour, alpha=1.): t = np.clip(.5-d, 0, 1)[..., None]*alpha; a[:] = a*(1-t)+np.array(colour)*t
    papers = [((.12, .15, .21), (.86, .84, .78), (.80, .42, .20)), ((.80, .76, .67), (.18, .20, .25), (.66, .24, .13)), ((.55, .25, .15), (.90, .86, .76), (.95, .70, .35)), ((.20, .33, .36), (.87, .87, .80), (.86, .62, .30))]
    for k in range(12):
        a = s[(k//4)*H:(k//4)*H+H-2, (k % 4)*256+20:(k % 4)*256+20+W]; ground, ink, warm = papers[(k*7+k//4) % 4]; a[:] = ground
        y, x = np.mgrid[0:a.shape[0], 0:W].astype(float); kind = k % 6; cx, cy = W*.5, H*.56
        if kind == 0:                                                     # orbits
            for q in (28, 48, 72, 98): lay(a, np.abs(np.hypot(x-cx, (y-cy)*1.6)-q)-1., ink, .8)
            lay(a, _dist(cx, cy, x, y)-11, warm); lay(a, _dist(cx+48, cy, x, y)-5, ink)
        elif kind == 1:                                                   # a lit globe
            lay(a, _dist(cx, cy, x, y)-72, ink); lay(a, np.maximum(_dist(cx, cy, x, y)-72, 72.-_dist(cx-34, cy-20, x, y)), ground, .85)
        elif kind == 2:                                                   # a rocket's rise
            lay(a, np.maximum(np.abs(x-cx-(y-H)**2*.0011)-3-.05*(y), 110-y), warm, .9); lay(a, np.maximum(np.abs(x-cx-(110-H)**2*.0011)-7, np.abs(y-92)-20), ink)
            for _ in range(40): lay(a, _dist(r.uniform(6, W-6), r.uniform(70, H-8), x, y)-r.uniform(.6, 1.6), ink)
        elif kind == 3:                                                   # contours
            z = band(360+k, 1, 5, 1.6)[:a.shape[0], :W]; gy, gx = np.gradient(z); lay(a, np.where(y > 74, np.abs((z/.35) % 1.-.5)*.35/np.maximum(np.hypot(gx, gy), 1e-3)-.6, 9.), ink, .8)
        elif kind == 4:                                                   # a spectrum
            for q in range(26): lay(a, np.maximum(np.abs(x-14-7.4*q)-2.6, np.abs(y-cy)-r.uniform(20, 82)), warm if q % 5 == 0 else ink, .9)
        else:                                                             # a sky turning
            for q in range(16):
                rad = 10+9.*q; t0 = r.uniform(0, 6.28); ang = (np.arctan2(y-cy, x-cx)-t0) % 6.283; lay(a, np.where(ang < 2.2, np.abs(_dist(cx, cy, x, y)-rad)-1.1, 9.), ink, .85)
        lay(a, np.maximum(np.abs(x-60)-44, np.abs(y-26)-8), ink); lay(a, np.maximum(np.abs(x-44)-28, np.abs(y-48)-3), warm); lay(a, np.maximum(np.abs(x-W+30)-14, np.abs(y-H+16)-3), ink, .7)
    top = 3*H+4; paper, ink = np.array([.87, .85, .79]), (.17, .17, .20)
    def text(a, x0, x1, y0, rows, pitch=5):
        for q in range(rows):
            at = x0; end = x1 if q % 7 != 6 else x0+(x1-x0)*r.uniform(.3, .8)
            while at < end: w = r.uniform(3, 14); a[y0+q*pitch:y0+q*pitch+2, int(at):int(min(at+w, end))] = a[y0+q*pitch:y0+q*pitch+2, int(at):int(min(at+w, end))]*.35+np.array(ink)*.65; at += w+2.5
    for k in range(2):                                                    # spreads .30 by .155 m, so half the size of life in v
        a = s[top:top+158, k*320:k*320+312]; a[:] = paper; y, x = np.mgrid[0:158, 0:312].astype(float); a[:] *= (1.-.30*np.exp(-((x-156)/9.)**2))[..., None]
        text(a, 18, 142, 14, 26); text(a, 172, 296, 86 if k else 14, 12 if k else 26)
        if k: lay(a, np.abs(np.hypot(x-234, (y-46)*1.5)-34)-1., ink); lay(a, np.abs(np.hypot(x-234, (y-46)*1.5)-52)-1., ink); lay(a, _dist(222, 46, x, y)-6, (.72, .30, .14))
    for k in range(4):                                                    # notes, each .08 by .07 m
        a = s[top:top+72, 648+92*k:648+92*k+84]; a[:] = [(.86, .80, .56), (.87, .85, .79), (.72, .80, .82), (.86, .66, .54)][k]; text(a, 8, 72, 12, 8 if k % 2 else 6, 7)
    return s

PRINTS = {"acad_books": shelf, "acad_print": prints}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]; out = pathlib.Path(argv[0])
    for name in argv[1:] or [*MAKERS, *PRINTS]:
        if name in MAKERS: write(name, out); continue
        png(out/f"{name}_a.png", PRINTS[name]()); png(out/f"{name}_n.png", np.full((8, 8, 3), .5)); print("SURFACE", name)

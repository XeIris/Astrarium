"""Props that more than one area puts down."""
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent))
from kit import *

@prop
def bench():
    """Five oak slats on two cast legs, 2.1 m by .46 m, its seat .45 m up. It runs along x."""
    out = []
    for i in range(5):
        z = -.184+.092*i
        out.append(refine(box((2.1, .036, .076), (0, .432, z), "wood", bevel=.007, segments=2), .7))
    for s in (-1, 1):
        x = .78*s
        arch = [(-.20, .414), (-.20, .37), (-.15, .06), (-.21, .02), (-.21, 0), (.21, 0), (.21, .02), (.15, .06), (.20, .37), (.20, .414),
                (.13, .414), (.145, .34), (.085, .12), (0, .085), (-.085, .12), (-.145, .34), (-.13, .414)]
        out.append(slab([(z, y) for z, y in arch[::-1]], .055, "metal", bevel=.008, segments=3, plane="zy").move(x=x))
        out.append(box((.055, .016, .42), (x, .408, 0), "metal", bevel=.004))
        for i in range(5): out += screws([(x, .449, -.184+.092*i)], (0, 1, 0), .0075, "metal", 8)
    return out

main()

"""Folds of the two outfits, drawn as tapered strokes on each unrolled piece.

Cloth folds run between a place that holds it and a place that pulls it: the
fork, the armpit, the inside of a bent knee or elbow, a gathered cuff. A stroke
is (angle, height, angle, height, bow, width, depth): angle in radians about the
limb (0 forward, pi/2 outward, pi behind), the rest in pattern millimetres. A
positive depth is a ridge with a sharper valley on its lower side.
"""
import numpy as np

RADIUS = {"leg":60.,"sleeve":50.,"jacket":120.}

LEG = [
    # Blouse gathered over the boot.
    (-2.2,262,-.3,285,8,8,4.2),(.1,270,1.9,252,7,8,4.4),(1.4,292,3.2,270,-7,9,4.),
    (-1.,312,.9,298,9,9,4.),(2.2,318,4.,300,8,9,3.8),(.7,338,2.3,320,-6,9,3.),
    (-2.4,338,-.6,352,8,10,3.),(-.4,362,1.1,380,-10,11,2.2),
    (-.9,405,.5,470,14,12,2.2),(1.2,385,2.2,455,-12,12,2.4),(2.7,390,3.9,440,10,11,2.4),
    # Stacked behind the knee and running forward around it.
    (2.1,507,4.2,513,-8,9,4.6),(2.2,533,4.1,529,7,9,5.),(2.,562,4.,572,10,10,4.2),
    (1.7,521,.4,470,9,9,3.4),(1.75,547,.35,592,-9,10,3.4),
    (-1.6,521,-.4,478,-9,9,3.),(-1.65,549,-.35,596,9,10,3.),
    (-1.3,642,.3,702,16,13,2.4),(1.2,652,2.4,735,-14,13,2.6),
    # Pulled from the fork across the front of the thigh and up to the hip.
    (-1.35,862,.35,905,10,9,4.),(-1.4,842,.45,858,8,9,3.6),(-1.35,820,.2,800,-8,10,3.),
    (-1.3,886,.1,942,10,10,2.6),(.5,962,1.5,926,8,11,2.),
    # Under and across the seat.
    (4.6,843,2.9,816,-12,10,4.2),(4.5,869,3.,869,-9,10,2.6),(4.5,815,3.2,775,-10,11,3.),
    (2.2,936,3.1,906,9,12,1.8),
]
SLEEVE = [
    (-1.6,972,.2,990,7,8,4.),(.4,980,2.1,966,7,8,4.2),(2.,1000,3.9,984,-7,9,4.),
    (-.9,1016,.9,1004,8,9,3.6),(1.1,1031,2.8,1013,8,9,3.2),(3.4,1031,5.,1043,7,9,3.),
    (-1.3,1088,1.2,1082,-8,9,4.6),(-1.2,1111,1.3,1115,8,9,4.8),(-1.1,1139,1.,1147,9,10,3.8),
    (1.1,1092,2.4,1052,8,10,3.),(1.2,1119,2.5,1160,-8,10,3.),(-1.2,1095,-2.5,1060,8,10,2.6),
    (-1.4,1262,.4,1215,-10,11,3.),(-1.3,1291,.7,1263,-9,10,3.2),(2.2,1206,3.8,1250,10,12,2.6),
    (3.9,1300,2.7,1268,9,11,2.8),(1.1,1321,2.3,1291,8,11,2.),
]
JACKET = [
    (1.45,1318,.72,1262,-9,10,3.4),(1.4,1296,.7,1228,-8,10,3.),
    (1.7,1310,2.45,1262,9,11,3.2),(1.75,1285,2.5,1225,8,11,2.6),(.35,1232,1.15,1246,-10,10,2.),
    # Gathered into the belt or the ribbed hem.
    (.36,1122,.5,1176,5,7,2.4),(.62,1118,.58,1168,-5,8,2.4),(.9,1116,1.02,1180,6,8,2.8),
    (1.25,1118,1.2,1170,-5,8,2.4),(2.05,1118,1.95,1180,6,8,2.8),(2.45,1116,2.55,1186,-6,9,2.8),
    (2.8,1118,2.72,1165,5,8,2.2),(2.2,1350,2.9,1325,10,12,1.8),
]
STILL = {"leg":LEG,"sleeve":SLEEVE,"jacket":JACKET}

# Drawn only as the joint closes: the knee and hip, the elbow and shoulder.
FLEX = {
    "leg":[(1.6,500,4.7,500,-6,10,6.),(1.7,528,4.6,532,6,10,7.),(1.8,561,4.5,567,8,11,5.5),
           (1.9,472,4.4,466,-8,10,4.5),(1.7,512,.6,478,8,9,3.6),(1.7,546,.6,586,-8,9,3.6),
           (-1.5,512,-.6,480,-8,9,3.6),(-1.5,546,-.6,586,8,9,3.6),
           (-1.3,850,1.1,890,8,10,5.),(-1.3,878,1.2,930,8,11,6.),(-1.3,906,1.,966,8,11,4.5)],
    "sleeve":[(-1.5,1070,1.5,1066,-6,9,5.),(-1.6,1094,1.6,1094,0,10,7.),(-1.5,1121,1.5,1127,7,10,6.),
              (-1.2,1149,1.3,1157,8,10,3.6),(1.3,1084,2.4,1050,8,9,3.),(1.3,1108,2.4,1140,-8,9,3.),
              (.3,1352,2.6,1348,10,11,4.5),(.2,1326,2.7,1318,9,11,4.),(.5,1300,2.5,1290,8,11,3.)],
}
# Cloth drawn tight over the point of a bent joint loses its folds:
# angle, height, reach along each, share lost.
TAUT = {"leg":[(0.,540,1.1,70,.85),(2.6,850,1.,80,.7)],"sleeve":[(3.14,1100,1.1,60,.85),(-1.57,1300,.8,70,.6)]}


def wrap(a):
    return (a+np.pi)%(2*np.pi)-np.pi


def raised(strokes,angle,height,radius):
    out = np.zeros(np.broadcast(angle,height).shape)
    for a,h,b,k,bow,width,depth in strokes:
        across,up = radius*(b-a),k-h
        length = np.hypot(across,up)
        x = radius*wrap(angle-.5*(a+b))
        y = height-.5*(h+k)
        t = (x*across+y*up)/length**2
        inside = abs(t)<.5
        if not inside.any(): continue
        taper = np.where(inside,np.cos(np.pi*np.clip(t,-.5,.5)),0.)**1.3
        off = (y*across-x*up)/length-bow*(1-4*t*t)
        d = off/(width*(.55+.45*taper))
        out += depth*taper*(np.exp(-d*d)-.8*np.exp(-((d+1.35)/.62)**2))
    return out


def polar(raw,region,centre):
    """Angle about the limb and pattern height of drafted points in millimetres."""
    x,h,z = np.moveaxis(raw,-1,0)
    if region=="jacket": return np.arctan2(abs(x),z),h
    cx,cz = centre(h)
    return np.arctan2(abs(x)-cx,z-cz),h


def still(raw,region,centre,amount):
    if region not in STILL: return np.zeros(raw.shape[:-1])
    a,h = polar(raw,region,centre)
    # The two sides are cut alike but never hang alike.
    side = np.sign(raw[...,0])
    lean = 4.*side*np.sin(h/37.)+6.*side*np.sin(a+.7)
    value = amount*raised(STILL[region],a+.06*side,h+lean,RADIUS[region])
    if region=="jacket":
        # Level at the zip and the centre back seam.
        edge = np.minimum(a,np.pi-a)
        value *= np.clip(edge/.24,0,1)**2*(3-2*np.clip(edge/.24,0,1))
    return value


def bent(raw,region,centre,amount):
    if region not in FLEX: return np.zeros(raw.shape[:-1])
    a,h = polar(raw,region,centre)
    return amount*raised(FLEX[region],a,h+3.*np.sign(raw[...,0])*np.sin(a*2.),RADIUS[region])


def slack(raw,region,centre):
    """Share of the still folds that survives a full bend."""
    out = np.ones(raw.shape[:-1])
    if region not in TAUT: return out
    a,h = polar(raw,region,centre)
    for at,height,reach,span,lost in TAUT[region]:
        out *= 1-lost*np.exp(-(wrap(a-at)/reach)**2-((h-height)/span)**2)
    return out


def ease(a,b,x):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def loose(raw,region,flight):
    """How far a point can swing from its limb, 0 to 1. Nothing at a seam or a cuff."""
    h = raw[...,1]
    if region=="leg":
        low = ease(238,300,h)*ease(500,380,h)
        high = ease(580,700,h)*ease(900,800,h)
        return (1. if flight else .45)*(low+.6*high)
    if region=="sleeve":
        low = ease(958,1000,h)*ease(1090,1040,h)
        high = ease(1120,1190,h)*ease(1345,1270,h)
        return (1. if flight else .6)*(.9*low+.6*high)
    if region=="jacket" and not flight:
        return .55*ease(1130,1050,h)
    if region=="collar":
        r = np.hypot(raw[...,0],raw[...,2]+8.)
        return .6*ease(1405,1462,h)*ease(58,74,r)
    return np.zeros(raw.shape[:-1])

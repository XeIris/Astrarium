"""Grade the fitting block into the character's proportions.

The body and both outfits are drafted on a realistic standing block. One field
moves the finished surfaces and the joints together, so a sleeve, the arm inside
it and its elbow stay registered. All lengths are barefoot metres, +Z forward.
Targets come from the reference study in docs/character-art.md: hip joint near
55% of height, shoulder joint near 8%, slim limbs over small hands and boots.
"""
import numpy as np

FOOTBED = .034
# Joints of the drafted block. grade_joints() gives the exported positions.
SHOULDER = np.array((.155,1.309,-.008))
ELBOW = np.array((.210,1.080,-.026))
WRIST = np.array((.247,.848,.031))
TIPS = np.array((.262,.655,.077))
HIP = np.array((.081,.854,-.012))
KNEE = np.array((.101,.457,.001))
ANKLE = np.array((.122,.067,-.014))
BALL = np.array((.133,.020,.107))

ARM_LENGTH = .955
HAND = .90
NEW_SHOULDER = np.array((.133,1.319,-.010))

# Block height, graded height. The neck and head keep the portrait's position.
HEIGHT = [(-.05,-.05),(0.,0.),(.067,.071),(.15,.162),(.457,.508),(.745,.836),(.854,.936),
          (1.008,1.079),(1.121,1.172),(1.23,1.256),(1.309,1.319),(1.389,1.392),(1.474,1.474),(1.6,1.6)]
# Block height, width and depth scale about the spine.
TRUNK = [(.66,.95,.95),(.80,.955,.955),(.87,.95,.95),(.937,.925,.93),(1.0,.895,.90),(1.055,.885,.885),
         (1.12,.885,.89),(1.20,.885,.93),(1.25,.88,.93),(1.309,.865,.90),(1.36,.875,.90),(1.405,.91,.93),
         (1.45,.97,.98),(1.50,1.,1.)]
# Block height, lateral and depth centre of the leg, graded lateral centre, scale.
LEG = [(-.05,.122,-.014,.089,.89),(.067,.122,-.014,.089,.89),(.14,.1215,-.0155,.0885,.85),
       (.25,.1185,-.0215,.0875,.85),(.346,.1125,-.0225,.0858,.86),(.457,.1015,.0005,.083,.86),
       (.596,.094,.0015,.081,.895),(.711,.086,-.0095,.0795,.925),(.801,.0835,-.0205,.0790,.945),
       (.90,.0825,-.018,.0788,.955)]
# Fraction along shoulder, elbow, wrist, fingertips; scale across the limb.
LIMB = [(0.,.89),(.5,.84),(1.,.83),(1.4,.84),(1.8,.88),(2.,.90),(3.,.90)]


def smooth(a,b,x):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def curve(rows,at):
    """Monotone cubic through each column, so a graded limb never folds back."""
    rows = np.asarray(rows,dtype=float)
    x,y = rows[:,0],rows[:,1:]
    h = np.diff(x)[:,None]
    slope = np.diff(y,axis=0)/h
    m = np.zeros_like(y)
    m[0],m[-1] = slope[0],slope[-1]
    same = slope[:-1]*slope[1:]>0
    w1,w2 = 2*h[1:]+h[:-1],h[1:]+2*h[:-1]
    with np.errstate(divide="ignore",invalid="ignore"):
        inner = (w1+w2)/(w1/slope[:-1]+w2/slope[1:])
    m[1:-1] = np.where(same,inner,0.)
    at = np.clip(np.asarray(at,dtype=float),x[0],x[-1])
    i = np.clip(np.searchsorted(x,at)-1,0,len(x)-2)
    t = ((at-x[i])/h[i,0])[:,None]
    a,b = y[i],y[i+1]
    return ((1+2*t)*(1-t)**2)*a+t*(1-t)**2*h[i]*m[i]+t*t*(3-2*t)*b+t*t*(t-1)*h[i]*m[i+1]


def arm_field(x,y):
    """0 on the ribs, 1 on the upper arm, sloping across the shoulder cap."""
    return smooth(0,1,(x-.117)/.095+2.75*(1.304-y))


def _arm(points,scale):
    # Follow the drafted axis down the arm. It hangs close to vertical, so
    # height alone finds the station without folding at the elbow.
    joints = np.stack((SHOULDER+(SHOULDER-ELBOW)*.4,SHOULDER,ELBOW,WRIST,TIPS))
    station = np.array((-.4,0.,1.,2.,3.))
    graded = [NEW_SHOULDER]
    for a,b,k in ((SHOULDER,ELBOW,ARM_LENGTH),(ELBOW,WRIST,ARM_LENGTH),(WRIST,TIPS,HAND)):
        graded.append(graded[-1]+(b-a)*k)
    graded = np.stack([graded[0]+(joints[0]-SHOULDER)*.89]+graded)
    order = np.argsort(joints[:,1])
    y = points[:,1]
    u = np.interp(y,joints[order,1],station[order])
    centre = np.stack([np.interp(u,station,joints[:,i]) for i in range(3)],1)
    target = np.stack([np.interp(u,station,graded[:,i]) for i in range(3)],1)
    # Beyond either end keep the remaining offset, scaled with the limb.
    r = curve(LIMB,u)*np.where(u<2.1,scale,1.)[:,None]
    return target+(points-centre)*r


def grade(points,arm,leg=1.,sleeve=1.,trouser=1.):
    """Move block points. arm is each point's share of the arm, 0 to 1."""
    raw = np.asarray(points,dtype=float)
    side = np.where(raw[:,0]<0,-1.,1.)
    p = raw.copy()
    p[:,0] *= side
    y = p[:,1]
    height = curve(HEIGHT,y)[:,0]
    width,depth = curve(TRUNK,y).T
    trunk = np.column_stack((p[:,0]*width,height,-.012+(p[:,2]+.012)*depth))
    cx,cz,nx,scale = curve(LEG,y).T
    cut = 1-(1-trouser)*smooth(.86,.70,y)*smooth(.10,.20,y)
    limb = np.column_stack((nx+(p[:,0]-cx)*scale*cut,height,cz+(p[:,2]-cz)*scale*cut))
    share = (smooth(.90,.735,y)*leg)[:,None]
    body = trunk*(1-share)+limb*share
    out = body.copy()
    arm = np.asarray(arm,dtype=float)
    mask = arm>0
    if mask.any():
        t = smooth(0.,.5,arm[mask])[:,None]
        out[mask] = body[mask]*(1-t)+_arm(p[mask],sleeve)*t
    out[:,0] *= side
    return out

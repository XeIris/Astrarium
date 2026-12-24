"""Bend the finished suit through a set of poses and part the layers that cross.

A trim and the cloth under it are cut with different stations, so a bend moves
them by slightly different amounts. The worst crossing over these poses is
taken out of the pattern once: buried trim is raised and the cloth under it is
let down. Nothing is left to do while the game runs.
"""
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from joints import BONES
from retopo import unit

# How far a layer may cross before it counts as something else, how far it may
# be moved, and the space left between the two, in metres.
REACH = .006
LIMIT = .0024
SPACE = .0003
# Bends in radians. Each row sets joints far enough apart not to interact.
# knee, hip, ankle, toe, elbow, arm forward, arm out, chest twist, chest lean
POSES = [(.6,.3,.2,0.,.6,.5,.1,.15,.1),(1.2,.7,-.25,.25,1.2,1.1,.2,-.2,.25),
         (1.7,1.1,0.,.47,1.7,1.7,.2,.1,.4),(2.1,1.5,.3,0.,2.1,2.4,.3,-.1,.15),
         (.35,-.3,-.35,.47,.3,-.6,.15,.2,-.1),(.9,1.4,0.,0.,.9,.3,1.1,0.,0.),
         (0.,-.25,.35,.3,0.,2.9,.2,-.15,0.)]
RADIUS = {"Knee":.032,"Elbow":.010,"Hip":.050}
DEPTH = {"Knee":.7,"Elbow":1.,"Hip":0.}


def skeleton(knee,hip,ankle,toe,elbow,forward,out,twist,lean):
    """Matrices from the bind pose, the way sim/character/rig.gd places them."""
    X,Y,Z = (1,0,0),(0,1,0),(0,0,1)
    turn = lambda angle,axis: Matrix.Rotation(angle,3,axis)
    pose = {}
    def place(name,basis,parent):
        at = BONES[name][1]
        moved = pose[parent][0]@at+pose[parent][1] if parent else at
        pose[name] = (basis,moved-basis@at)
    def half(name,a,b,into,away):
        """Half of the bend, pushed out at the corner."""
        at = pose[name][0]@BONES[name][1]+pose[name][1]
        lost = 1-np.cos(.5*into.angle(away))
        corner = (into-away).normalized() if lost>1e-6 else Vector()
        basis = a.to_quaternion().slerp(b.to_quaternion(),.5).to_matrix()
        kind = name.split(".")[0]
        basis = basis@Matrix.Diagonal((1+.12*lost,1.,1+DEPTH[kind]*lost))
        pose[name] = (basis,at+corner*RADIUS[kind]*lost-basis@BONES[name][1])
    place("Pelvis",Matrix.Identity(3),None)
    chest = turn(twist,Y)@turn(lean,X)
    for name,parent,share in (("Spine","Pelvis",.3),("Ribs","Spine",.66),("Chest","Ribs",1.),
                              ("Neck","Chest",.8),("Head","Neck",.6)):
        place(name,Matrix.Identity(3).to_quaternion().slerp(chest.to_quaternion(),share).to_matrix(),parent)
    down = Vector((0,-1,0))
    for side,s in ((1,".L"),(-1,".R")):
        thigh = turn(-hip,X)
        shin = turn(knee-hip,X)
        place("Thigh"+s,thigh,"Pelvis")
        place("Hip"+s,thigh,"Pelvis")
        place("Shin"+s,shin,"Thigh"+s)
        place("Knee"+s,shin,"Thigh"+s)
        foot = shin@turn(ankle,X)
        place("Foot"+s,foot,"Shin"+s)
        place("Toe"+s,foot@turn(-toe,X),"Foot"+s)
        half("Hip"+s,Matrix.Identity(3),thigh,down,thigh@down)
        half("Knee"+s,thigh,shin,thigh@down,shin@down)
        raised = max(0.,forward-.5)
        collar = chest@turn(side*.23*max(raised,out*.5),Z)
        place("Clavicle"+s,collar,"Chest")
        place("Panel"+s,chest,"Chest")
        arm = chest@turn(side*out,Z)@turn(-forward,X)
        for name,share in (("Shoulder",.5),("ArmRoot",1.),("ArmMid",1.),("UpperArm",1.)):
            place(name+s,collar.to_quaternion().slerp(arm.to_quaternion(),share).to_matrix(),"Clavicle"+s)
        fore = arm@turn(-elbow,X)
        for name in ("Elbow","Forearm","ForeMid","Wrist"): place(name+s,fore,"UpperArm"+s)
        place("Hand"+s,fore,"Forearm"+s)
        half("Elbow"+s,arm,fore,arm@down,fore@down)
    return np.array([np.column_stack((pose[n][0],pose[n][1])) for n in BONES])


def tree(points,tris):
    return BVHTree.FromPolygons(points.tolist(),tris.tolist(),all_triangles=True)


def cast(surface,start,way,reach):
    """Face hit and distance, or -1."""
    hit = [surface.ray_cast(Vector(a),Vector(b),reach) for a,b in zip(start,way)]
    return (np.array([-1 if h[2] is None else h[2] for h in hit],dtype=int),
            np.array([0. if h[2] is None else h[3] for h in hit]))


def frame(points,tris):
    p = points[tris]
    return p.mean(1),unit(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]))


def part(points,normal,weights,tris,groups):
    """New positions. groups numbers the patch of every triangle."""
    points = points.copy()
    start = points.copy()
    poses = [skeleton(*row) for row in POSES]
    centre,n = frame(points,tris)
    rest = tree(points,tris)
    over,_ = cast(rest,centre+n*2e-4,n,.012)
    under,_ = cast(rest,centre-n*2e-4,-n,.012)
    other = lambda face: (face>=0)&(groups[np.maximum(face,0)]!=groups)
    covered = np.flatnonzero(other(over))
    trim = np.flatnonzero((over<0)&other(under))
    # Vertices that coincide at a seam have to move together.
    _,seam = np.unique(np.round(points/2e-5).astype(np.int64),axis=0,return_inverse=True)
    seam = seam.ravel()
    area = np.linalg.norm(np.cross(points[tris[:,1]]-points[tris[:,0]],points[tris[:,2]]-points[tris[:,0]]),axis=1)*5e3
    limit = np.zeros(len(points))
    # Moving one pair can cross another. Keep the pass that left the least.
    best,first,least = points,None,np.inf
    for sweep in range(5):
        need = np.zeros(len(points))
        crossed = 0.
        for bones in poses:
            blend = np.einsum("vb,bij->vij",weights,bones)
            posed = np.einsum("vij,vj->vi",blend[:,:,:3],points)+blend[:,:,3]
            at,out = frame(posed,tris)
            surface = tree(posed,tris)
            for ids,partner,way in ((covered,over,-1),(trim,under,1)):
                hit,depth = cast(surface,at[ids]+way*out[ids]*2e-4,way*out[ids],REACH)
                wrong = (hit>=0)&(groups[np.maximum(hit,0)]==groups[partner[ids]])
                crossed += area[ids[wrong]].sum()/len(poses)
                move = way*(depth[wrong]+2e-4+SPACE)*.5
                for k in range(3):
                    v = tris[ids[wrong],k]
                    if way>0: np.maximum.at(need,v,move)
                    else: np.minimum.at(need,v,move)
        if first is None: first = crossed
        if crossed<least: best,least = points,crossed
        need = spread(need,tris,seam)
        limit = np.clip(limit+need,-LIMIT,LIMIT)
        points = start+normal*limit[:,None]
    print("Layers crossing in the test bends: %.1f cm2, then %.1f"%(first,least))
    return best


def spread(need,tris,seam):
    """Ease the push into the cloth around it, and keep seams closed."""
    out = need.copy()
    for _ in range(2):
        near = np.zeros(len(need))
        count = np.zeros(len(need))
        for a,b in ((0,1),(1,2),(2,0),(1,0),(2,1),(0,2)):
            np.add.at(near,tris[:,a],out[tris[:,b]])
            np.add.at(count,tris[:,a],1)
        near /= np.maximum(count,1)
        out = np.where(np.abs(need)>np.abs(near),need,near)
    high,low = np.zeros(seam.max()+1),np.zeros(seam.max()+1)
    np.maximum.at(high,seam,out)
    np.minimum.at(low,seam,out)
    return np.where(high[seam]>-low[seam],high[seam],low[seam])

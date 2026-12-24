"""The deform skeleton shared by the body and both outfits, in barefoot metres.

Half joints (Shoulder, Elbow, Hip, Knee) carry half of a bend and push out to
hold volume. ArmRoot, ArmMid and UpperArm share the twist of the upper arm and
Forearm, ForeMid and Wrist that of the forearm. sim/character/rig.gd poses them.
"""
import numpy as np
from mathutils import Vector

import grade as g

SIDES = [(1,".L"),(-1,".R")]
# Joint: parent and drafted position before grading.
BONES = {}


def joint(name,parent,at,limb=0.):
    x,y,z = g.grade(np.array([at],dtype=float),np.array([limb]))[0]
    BONES[name] = (parent,Vector((x,y,z)))


for _name,_parent,_at in [
        ("Pelvis",None,(0,.854,-.012)),("Spine","Pelvis",(0,.948,-.012)),
        ("Ribs","Spine",(0,1.045,-.014)),("Chest","Ribs",(0,1.137,-.018)),
        ("Neck","Chest",(0,1.389,-.013)),("Head","Neck",(0,1.474,-.013))]:
    joint(_name,_parent,_at)
for _side,_s in SIDES:
    for _name,_parent,_at,_limb in [
            ("Clavicle","Chest",(.027,1.326,.004),0.),("Panel","Chest",(.058,1.194,.072),0.),
            ("Shoulder","Clavicle",g.SHOULDER,1.),("ArmRoot","Clavicle",g.SHOULDER,1.),
            ("ArmMid","Clavicle",g.SHOULDER,1.),("UpperArm","Clavicle",g.SHOULDER,1.),
            ("Elbow","UpperArm",g.ELBOW,1.),("Forearm","UpperArm",g.ELBOW,1.),
            ("ForeMid","Forearm",g.ELBOW,1.),("Wrist","Forearm",g.ELBOW,1.),
            ("Hand","Forearm",g.WRIST,1.),
            ("Hip","Pelvis",g.HIP,0.),("Thigh","Pelvis",g.HIP,0.),
            ("Knee","Thigh",g.KNEE,0.),("Shin","Thigh",g.KNEE,0.),
            ("Foot","Shin",g.ANKLE,0.),("Toe","Foot",g.BALL,0.)]:
        joint(_name+_s,_parent if _parent in ("Chest","Pelvis") else _parent+_s,
              (_side*_at[0],_at[1],_at[2]),_limb)

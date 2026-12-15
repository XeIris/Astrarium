"""Skin the cut pieces of the two Terrace outfits on the barefoot rig."""
import bpy
import numpy as np

from motion import BONES, SIDES
from rig import assign_weights, smooth


FOOTBED = .034
JOINTS = {name:i for i,name in enumerate(BONES)}


def weights(points,region):
    raw,y,z = points.T
    x = abs(raw)
    result = np.zeros((len(x),len(JOINTS)))

    def put(name,value):
        result[:,JOINTS[name]] = value

    def pair(name,value):
        for side,suffix in SIDES:
            put(name+suffix,value*(raw*side>0))

    if region in ("jacket","collar","belt"):
        # Use the same field on webbing and both faces of each panel.
        # Lifting the outer yoke should leave the zip on the centre line.
        pelvis = smooth(1.046,.897,y)
        chest = (1-pelvis)*smooth(1.015,1.162,y)
        collar = smooth(1.18,1.36,y)*smooth(.054,.15,x)
        panel = smooth(1.12,1.22,y)*smooth(1.365,1.245,y)*smooth(.025,.099,z)*smooth(.0,.065,x)
        neck = smooth(1.352,1.446,y)*smooth(.115,.045,x)
        head = smooth(1.426,1.50,y)
        put("Pelvis",pelvis)
        put("Spine",1-pelvis-chest)
        put("Neck",neck*(1-head))
        put("Head",neck*head)
        yoke = .35*smooth(.1,.16,x)*smooth(1.12,1.269,y)*chest*(1-neck)
        yoke *= smooth(.107,.04,abs(z))
        pair("Shoulder",yoke)
        pair("Clavicle",(chest*(1-neck)-yoke)*collar)
        ribs = (chest*(1-neck)-yoke)*(1-collar)
        pair("Panel",ribs*panel)
        put("Chest",ribs*(1-panel))
    elif region in ("sleeve","hand"):
        hand = smooth(.886,.816,y)
        fore = smooth(1.141,1.025,y)
        # Hold the pocket on the long section of the upper arm and
        # distribute the turn across the cap below the epaulette.
        cap = 1.-.37*smooth(1.253,1.404,y-.38*(x-.155))
        inside = .68*smooth(.18,.115,x)*smooth(1.142,1.246,y)*smooth(1.405,1.308,y)
        inside *= smooth(.097,.023,abs(z+.008))
        upper = np.clip(3*cap-2,0,1)
        shoulder = np.maximum(0.,2-3*cap)
        pair("Axilla",inside)
        pair("Shoulder",shoulder*(1-inside))
        pair("Deltoid",(1-upper-shoulder)*(1-inside))
        pair("UpperArm",upper*(1-fore)*(1-inside))
        pair("Forearm",fore*(1-hand))
        pair("Hand",hand)
    elif region in ("leg","boot"):
        # The fork meets the pelvis along a single seam. At the cuff
        # the boot shaft and trouser leg share an ankle transition.
        leg = smooth(.93,.773,y)*smooth(0,.071,x+.71*np.maximum(0,.748-y))
        spine = smooth(.897,1.046,y)
        shin = smooth(.524,.389,y)
        foot = smooth(.158,.06,y)
        toe = smooth(.066,.145,z)
        put("Pelvis",(1-leg)*(1-spine))
        put("Spine",(1-leg)*spine)
        pair("Thigh",leg*(1-shin))
        pair("Shin",leg*shin*(1-foot))
        pair("Foot",leg*foot*(1-toe))
        pair("Toe",leg*foot*toe)
    else:
        raise ValueError(region)
    if not np.allclose(result.sum(axis=1),1.):
        raise ValueError(f"Weight gap on {region}: {result.sum(axis=1).min()} to {result.sum(axis=1).max()}")
    return result


def attach(root,pieces,rig):
    for obj in list(root.children):
        mesh = obj.data
        cloth = obj.name.removeprefix(root.name)
        vertices = np.empty(len(mesh.vertices)*3,dtype=np.float32)
        mesh.vertices.foreach_get("co",vertices)
        points = vertices.reshape(-1,3)[:,[0,2,1]]*[1.,1.,-1.]
        # Round the back of the tread around the heel-strike pivot.
        for start,end,region in pieces[cloth]:
            if region=="boot":
                part = points[start:end]
                part[:,1] = np.maximum(part[:,1],.166*(-.052-part[:,2]))
        # Reserve vertex colour for bind height and the neck mask. Both
        # UV maps already hold tailoring data. A lifted hand stays a hand.
        rgba = np.ones((len(points),4),dtype=np.float32)
        rgba[:,0] = points[:,1]*.5
        rgba[:,1] = .5+points[:,0]
        rgba[:,2] = .5+points[:,2]
        colors = mesh.color_attributes.new(name="Bind",type="FLOAT_COLOR",domain="POINT")
        colors.data.foreach_set("color",rgba.ravel())
        points[:,1] -= FOOTBED
        vertices[2::3] = points[:,1]
        mesh.vertices.foreach_set("co",vertices)
        influences = np.zeros((len(points),len(JOINTS)))
        for start,end,region in pieces[cloth]:
            influences[start:end] = weights(points[start:end],region)
        assign_weights(obj,influences)
        obj.parent = rig
        obj.modifiers.new("Fit","ARMATURE").object = rig
    bpy.data.objects.remove(root,do_unlink=True)

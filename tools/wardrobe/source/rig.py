"""Bind the fitting figure. Weights are laid out on the drafted block."""
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix

import grade as g
import retopo as topo
from grade import smooth
from joints import BONES, SIDES

TO_BLENDER = Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
ORDER = {name:i for i,name in enumerate(BONES)}
# A bend blends over this many limb radii either side of the joint. The
# reference rigs change hands over about one; wider reads as a rubber hose.
REACH = 1.25


def split(u):
    """Parent, half joint and child shares across -1 to 1. They sum to one."""
    u = np.clip(u,-1,1)
    return .25*(1-u)**2,.5*(1-u*u),.25*(1+u)**2


def along(p,a,b):
    axis = b-a
    return (p-a)@axis/(axis@axis)


def hinge(p,a,joint,b,radius):
    # Measure across the plane that bisects the bend.
    axis = (joint-a)/np.linalg.norm(joint-a)+(b-joint)/np.linalg.norm(b-joint)
    return (p-joint)@(axis/np.linalg.norm(axis))/(REACH*radius)


def arm_chain(p,share,elbow,wrist):
    """p mirrored to +X. share is 0 on the ribs and 1 on the upper arm."""
    out = {"Shoulder":2*share*(1-share)}
    limb = share*share
    upper,half,lower = split(hinge(p,g.SHOULDER,g.ELBOW,g.WRIST,elbow))
    # The joints are drawn for a vertical arm. Clear the bend where a
    # hanging hand or cuff passes the height of another joint.
    root,mid,twist = split(np.clip(along(p,g.SHOULDER,g.ELBOW)*2.3-1.2,-1,1))
    out["ArmRoot"],out["ArmMid"],out["UpperArm"] = [limb*upper*w for w in (root,mid,twist)]
    out["Elbow"] = limb*half
    hand = smooth(-1,1,hinge(p,g.ELBOW,g.WRIST,g.TIPS,wrist))
    fore,mid,twist = split(along(p,g.ELBOW,g.WRIST)*2.3-1.25)
    for name,w in (("Forearm",fore),("ForeMid",mid),("Wrist",twist)):
        out[name] = limb*lower*(1-hand)*w
    out["Hand"] = limb*lower*hand
    return out,(1-share)**2


def leg_chain(p,share,knee,shaft=(.14,.046),ball=0.):
    x,y,z = p.T
    out = {"Hip":2*share*(1-share)}
    limb = share*share
    upper,half,lower = split(hinge(p,g.HIP,g.KNEE,g.ANKLE,knee))
    foot = smooth(*shaft,y)
    # A boot creases over its instep, well behind the hinge of the sole.
    toe = smooth(.074-ball*smooth(.035,.085,y),.130,z)
    out["Thigh"] = limb*upper
    out["Knee"] = limb*half
    out["Shin"] = limb*lower*(1-foot)
    out["Foot"] = limb*lower*foot*(1-toe)
    out["Toe"] = limb*lower*foot*toe
    return out,(1-share)**2


def trunk_chain(p,base):
    """Spread the remaining share over the spine, neck, collar and top panel."""
    x,y,z = p.T
    low = smooth(.885,1.010,y)
    mid = smooth(.985,1.110,y)
    high = smooth(1.075,1.200,y)
    neck = smooth(1.34,1.445,y)*smooth(.112,.044,x)
    skull = smooth(1.426,1.5,y)
    chest = base*low*mid*high
    collar = smooth(1.19,1.36,y)*smooth(.040,.145,x)*(1-neck)
    ribs = chest*(1-neck-collar)
    panel = smooth(1.128,1.223,y)*smooth(1.360,1.240,y)*smooth(-.010,.105,z)*smooth(0,.065,x)
    centre = {"Pelvis":base*(1-low),"Spine":base*low*(1-mid),"Ribs":base*low*mid*(1-high),
              "Neck":chest*neck*(1-skull),"Head":chest*neck*skull,"Chest":ribs*(1-panel)}
    return centre,{"Clavicle":chest*collar,"Panel":ribs*panel}


def combine(raw,centre,pairs):
    total = np.zeros((len(raw),len(BONES)))
    for name,w in centre.items(): total[:,ORDER[name]] += w
    for sign,s in SIDES:
        # Share the exact centre line so a seam there cannot open.
        side = np.where(raw==0,.5,(raw*sign>0).astype(float))
        for name,w in pairs.items(): total[:,ORDER[name+s]] += side*w
    if not np.allclose(total.sum(1),1.,atol=1e-6):
        raise ValueError(f"Weight gap: {total.sum(1).min()} to {total.sum(1).max()}")
    return total


def arm_share(tris,x,y):
    # Diffuse along connected edges only. The inner upper arm nearly
    # touches the ribs in the bind pose, but the weights must part there.
    across = x-np.interp(y,[.62,.91,1.04,1.205,1.23],[.192,.184,.145,.14,.138])
    start = smooth(-.005,.005,across)
    mix = smooth(1.211,1.27,y)
    field = start*(1-mix)+g.arm_field(x,y)*mix
    pairs = np.sort(np.concatenate([tris[:,[0,1]],tris[:,[1,2]],tris[:,[2,0]]]),1)
    a,b = np.unique(pairs,axis=0).T
    inside = (x>.079)&(x<.224)&(y>1.135)&(y<1.396)
    subset = inside[a]&inside[b]
    ids,indices = np.unique(np.r_[a[subset],b[subset]],return_inverse=True)
    u,v = indices.reshape(2,-1)
    src,dst = np.r_[u,v],np.r_[v,u]
    degree = np.bincount(dst)
    values = field[ids]
    for _ in range(90):
        values = .2*values+.8*np.bincount(dst,values[src])/degree
    field[ids] = values
    return field*smooth(.595,.642,y)


def body_weights(points,share):
    p = points.copy()
    p[:,0] = abs(p[:,0])
    x,y,_ = p.T
    # The thigh meets the pelvis along the inguinal line, higher outside.
    leg = smooth(.945,.760,y+.10*(.09-x))*smooth(0,.055,x+.76*np.maximum(0,.756-y))
    legs,rest = leg_chain(p,leg,.040)
    arms,torso = arm_chain(p,share,.031,.022)
    pairs = {k:w*(1-smooth(0.,.02,share)) for k,w in legs.items()}
    gone = sum(pairs.values())
    keep = (1-gone)*torso
    pairs.update({k:w*(1-gone) for k,w in arms.items()})
    centre,upper = trunk_chain(p,keep)
    pairs.update(upper)
    return combine(points[:,0],centre,pairs)


def assign_weights(obj,weights):
    if not np.all(np.isfinite(weights)) or weights.min() < -1e-6:
        raise ValueError("Invalid joint influence")
    # Keep the eight largest. Anything past them is below visible travel.
    if weights.shape[1]>8:
        floor = np.partition(weights,-8,axis=1)[:,-8][:,None]
        weights = np.where(weights>=floor,weights,0.)
    weights = np.where(weights>1/2048,weights,0.)
    if weights.sum(1).min()<=0: raise ValueError("Unbound vertex")
    weights /= weights.sum(1)[:,None]
    # Batch equal weights to avoid a Blender API call for each vertex.
    for name,v in zip(BONES,weights.T):
        group = obj.vertex_groups.new(name=name)
        w = np.rint(4096*v).astype(int)
        indices = np.flatnonzero(w)
        indices = indices[w[indices].argsort()]
        for batch in np.split(indices,np.flatnonzero(np.diff(w[indices]))+1):
            if len(batch): group.add(batch.tolist(),w[batch[0]]/4096,'REPLACE')


def skeleton():
    data = bpy.data.armatures.new("Terrace")
    rig = bpy.data.objects.new("Terrace",data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name,(parent,head) in BONES.items():
        bone = data.edit_bones.new(name)
        bone.head = TO_BLENDER @ head
        bone.tail = bone.head.copy()
        # Every bone points up. The solver works in character space and
        # reads only the joint positions from the bind pose.
        bone.tail.z += .05
        if parent: bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    data.display_type = 'STICK'
    return rig


def bind_figure(points,tris,light,surface):
    """Grade and weigh the thinned figure from the drafted one. Drafted mm in."""
    points,light = points*.001,light*.001
    share = arm_share(tris,abs(points[:,0]),points[:,1])
    normal = topo.normals(g.grade(points,share),tris)
    _,at,face = surface.nearest(light*1000+[0,g.FOOTBED*1000,0])
    corner = surface.share(at,face)
    own = np.clip(surface.blend(share[:,None],face,corner)[:,0],0,1)
    return {"points":light,"graded":g.grade(light,own),"weights":body_weights(light,own),
            "normal":topo.unit(surface.blend(normal,face,corner))}


def export_figure(obj,figure,path):
    mesh = obj.data
    points = figure["points"]
    # Fabric details stay in the drafted coordinates, before grading and
    # skinning. Depth only gates front from back, so one channel suffices.
    coords = mesh.uv_layers.new(name="Bind",do_init=False)
    loops = np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get("vertex_index",loops)
    uv = np.column_stack((points[:,0],1.-points[:,1]))
    coords.uv.foreach_set("vector",uv[loops].astype(np.float32).ravel())
    colors = mesh.color_attributes.new(name="Depth",type='FLOAT_COLOR',domain='POINT')
    rgba = np.ones((len(points),4),dtype=np.float32)
    rgba[:,0] = .5+2.*points[:,2]
    colors.data.foreach_set("color",rgba.ravel())
    mesh.normals_split_custom_set_from_vertices((figure["normal"][:,[0,2,1]]*[1.,-1.,1.]).tolist())
    rig = skeleton()
    assign_weights(obj,figure["weights"])
    obj.parent = rig
    obj.modifiers.new("Standing fit",'ARMATURE').object = rig
    if '--' in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[sys.argv.index('--')+1]).resolve()))
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=False,
                              export_vertex_color="ACTIVE",export_morph=False,export_tangents=False,
                              export_skins=True,export_influence_nb=8)

"""Bind and animate the fitting figure. Coordinates are barefoot metres."""
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix

from motion import BONES, SIDES, FPS, WALK_FRAMES, sample


TO_BLENDER = Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))


def smooth(a,b,x):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def arm_fraction(mesh,x,y):
    # Diffuse along connected edges only. The inner upper arm nearly
    # touches the ribs in the bind pose, but the weights must part there.
    across = x-np.interp(y,[.62,.91,1.04,1.205,1.23],[.192,.184,.145,.14,.138])
    start = smooth(-.005,.005,across)
    cap = smooth(0,1,(x-.117)/.095+2.75*(1.304-y))
    mix = smooth(1.211,1.27,y)
    field = start*(1-mix)+cap*mix
    edges = np.empty(len(mesh.edges)*2,dtype=np.int32)
    mesh.edges.foreach_get("vertices",edges)
    a,b = edges.reshape(-1,2).T
    inside = (x>.079)&(x<.224)&(y>1.155)&(y<1.396)
    subset = inside[a]&inside[b]
    ids,indices = np.unique(np.r_[a[subset],b[subset]],return_inverse=True)
    u,v = indices.reshape(2,-1)
    src,dst = np.r_[u,v],np.r_[v,u]
    degree = np.bincount(dst)
    values = field[ids]
    for _ in range(50):
        values = .2*values+.8*np.bincount(dst,values[src])/degree
    field[ids] = values
    return field*smooth(.595,.642,y), (ids,src,dst,degree)


def influence(mesh,points):
    raw,y,z = points.T
    x = abs(raw)
    arm,region = arm_fraction(mesh,x,y)
    weights = {}
    first = np.minimum(1,arm*3)
    leg = smooth(.932,.772,y)*smooth(0,.051,x+.76*np.maximum(0,.756-y))*(1-first)
    base = 1-first-leg
    spine = smooth(.897,1.046,y)
    chest = smooth(1.015,1.162,y)
    neck = smooth(1.33,1.445,y)*smooth(.108,.044,x)
    skull = smooth(1.426,1.5,y)
    collar = smooth(1.19,1.367,y)*smooth(.036,.143,x)*(1-neck)
    panel = smooth(1.128,1.223,y)*smooth(1.354,1.235,y)*smooth(-.014,.108,z)*smooth(0,.065,x)
    weights["Pelvis"] = base*(1-spine)
    weights["Spine"] = base*spine*(1-chest)
    weights["Chest"] = base*chest*(1-neck-collar)*(1-panel)
    weights["Neck"] = base*neck*(1-skull)
    weights["Head"] = base*neck*skull
    shin = smooth(.522,.393,y)
    foot = smooth(.14,.046,y)
    toe = smooth(.079,.125,z)
    elbow = smooth(1.134,1.036,y)
    hand = smooth(.891,.814,y)
    # The helpers share the arc between the collar and the upper arm.
    middle = np.clip(arm*3-1,0,1)
    upper = np.clip(arm*3-2,0,1)
    for sign,s in SIDES:
        side = (raw*sign>0).astype(float)
        weights["Thigh"+s] = side*leg*(1-shin)
        weights["Shin"+s] = side*leg*shin*(1-foot)
        weights["Foot"+s] = side*leg*foot*(1-toe)
        weights["Toe"+s] = side*leg*foot*toe
        weights["Panel"+s] = side*base*(1-neck-collar)*panel
        weights["Clavicle"+s] = side*base*collar
        fold = smooth(.186,.125,x)*smooth(1.155,1.213,y)*smooth(1.295,1.238,y)
        fold *= smooth(.094,.039,abs(z+.009))
        weights["Axilla"+s] = side*first*fold
        weights["Shoulder"+s] = side*(first-middle)*(1-fold)
        weights["Deltoid"+s] = side*(middle-upper)*(1-fold)
        weights["UpperArm"+s] = side*upper*(1-elbow)*(1-fold)
        weights["Forearm"+s] = side*upper*elbow*(1-hand)
        weights["Hand"+s] = side*upper*hand
    ids,src,dst,degree = region
    mask = smooth(.086,.112,x[ids])*smooth(1.17,1.201,y[ids])*smooth(.222,.20,x[ids])
    for value in weights.values():
        w = value[ids]
        if not np.any(w): continue
        for _ in range(115):
            w = .2*w+.8*np.bincount(dst,w[src])/degree
        value[ids] += mask*(w-value[ids])
    return weights


def bind(obj,points):
    fields = influence(obj.data,points)
    assign_weights(obj,np.stack([fields[name] for name in BONES],axis=1))


def assign_weights(obj,weights):
    # Preserve low-weight ties around the armhole. Truncating to four
    # changes which side of the joint wins on neighbouring vertices.
    if np.count_nonzero(weights>1/8192,axis=1).max()>8:
        raise ValueError("Too many joint influences")
    if not np.all(np.isfinite(weights)) or weights.min() < -1e-6:
        raise ValueError("Invalid joint influence")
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
        child = next((at for root,at in BONES.values() if root==name),None)
        if child is not None:
            bone.tail = TO_BLENDER @ child
        else:
            bone.tail = bone.head.copy()
            if name.startswith("Hand"): bone.tail.z -= .14
            elif name.startswith("Toe"): bone.tail.y -= .058
            else: bone.tail.z += .08 if name=="Head" else .032
        if parent: bone.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    data.display_type='STICK'
    return rig


def key_clips(rig):
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    scene.frame_end = 180
    rig.animation_data_create()
    rest = {b.name:b.matrix_local.copy() for b in rig.data.bones}
    for clip,frames in [("Walk",WALK_FRAMES),("Reach",180)]:
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        rig.animation_data.action = action
        for i in range(frames+1):
            pose = sample(clip,i/frames)
            for name,(parent,_) in BONES.items():
                # Convert the global skin deformation to parent-local
                # pose channels without baking the bone's bind direction.
                relative = pose[parent].inverted() @ pose[name] if parent else pose[name]
                delta = rest[name].inverted() @ TO_BLENDER @ relative @ TO_BLENDER.transposed() @ rest[name]
                bone = rig.pose.bones[name]
                q = delta.to_quaternion()
                if i and q.dot(bone.rotation_quaternion)<0: q.negate()
                bone.rotation_quaternion = q
                bone.location = delta.translation
                for key in ("location","rotation_quaternion"):
                    bone.keyframe_insert(key,frame=i,group=name)
    scene.frame_set(0)


def export_figure(obj,path):
    mesh = obj.data
    vertices = np.empty(len(mesh.vertices)*3,dtype=np.float32)
    mesh.vertices.foreach_get("co",vertices)
    points = vertices.reshape(-1,3)[:,[0,2,1]]*[1.,1.,-1.]
    # Keep fabric details in bind space after GPU skinning. Depth only
    # gates the front and back masks, so a single colour channel suffices.
    coords = mesh.uv_layers.new(name="Bind",do_init=False)
    loops = np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get("vertex_index",loops)
    uv = np.column_stack((points[:,0],1.-points[:,1]))
    coords.uv.foreach_set("vector",uv[loops].astype(np.float32).ravel())
    colors = mesh.color_attributes.new(name="Depth",type='FLOAT_COLOR',domain='POINT')
    rgba = np.ones((len(points),4),dtype=np.float32)
    rgba[:,0] = .5+2.*points[:,2]
    colors.data.foreach_set("color",rgba.ravel())
    rig = skeleton()
    bind(obj,points)
    obj.parent = rig
    obj.modifiers.new("Standing fit",'ARMATURE').object = rig
    key_clips(rig)
    if '--' in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[sys.argv.index('--')+1]).resolve()))
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,
                              export_animation_mode='ACTIONS',export_force_sampling=True,
                              export_vertex_color="ACTIVE",export_morph=False,export_tangents=False,export_skins=True,export_influence_nb=8)

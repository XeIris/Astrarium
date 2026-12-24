"""Generate the expression strokes and a depth sample of the exported Terrace bob."""
from pathlib import Path
import sys

import bpy
from mathutils.bvhtree import BVHTree
from math import sin, pi
import numpy as np
sys.path.insert(0,str(Path(__file__).parent))
import oral
from terrace import UNIT, Part, aperture, curve, depth, ear_lines, eyebrows, eyelid, mix, smooth


def fringe_depth(folder):
    # The portrait drawing uses two texels per unit. Zero is clear sky.
    bpy.ops.import_scene.gltf(filepath=str(folder/'terrace.glb'))
    verts, triangles = [], []
    for name in ('Fringe','Hair'):
        mesh = bpy.data.objects[name].data
        offset = len(verts)
        verts.extend((v.co.x/UNIT,-v.co.z/UNIT,-v.co.y/UNIT) for v in mesh.vertices)
        triangles.extend(tuple(i+offset for i in tri.vertices) for tri in mesh.loop_triangles)
    bvh = BVHTree.FromPolygons(verts,triangles,all_triangles=True)
    pixels = np.zeros((384,512,4),dtype=np.float32)
    pixels[:,:,3] = 1.
    for j in range(384):
        for i in range(512):
            hit = bvh.ray_cast((i*.5-127.75,j*.5-111.75,300),(0,0,-1))[0]
            if hit and hit.z>0:
                pixels[383-j,i,:3] = hit.z/255.
    image = bpy.data.images.new('Fringe depth',width=512,height=384,alpha=False)
    image.colorspace_settings.name = 'Non-Color'
    image.pixels.foreach_set(pixels.ravel())
    image.save(filepath=str(folder/'fringe_depth.png'))


def eyelids(s,liner,lower,crease):
    keys=('BlinkL' if s==1 else 'BlinkR','Smile','LookDown','LookUp')

    def upper(t,v,key):
        x=aperture(t)
        width=curve([(0,.22),(.09,.95),(.23,1.84),(.48,3.75),(.75,6.2),(.89,6.35),(1,2.6)],t)*1.24
        y=eyelid(t,True,key)-width*(v-.11)-.5*t
        lift = smooth(.03,.56,t)
        return s*x,y,depth(x,y)+.32+lift*(.4+2.14*(1-v))
    liner.grid(48,6,upper,keys)

    def return_edge(t,v,key):
        x,y,z = upper(t,0,key)
        edge = eyelid(t,True,key)
        return x,mix(edge,y,v),mix(depth(x,edge),z,v)
    liner.grid(48,1,return_edge,keys)

    # The hand-drawn silhouette grows from three wedges, with smaller split tips.
    for start,end,rise,thick,bow in [
          (.82,85,-6.8,5.35,1.65),(.86,83,-11.4,2.72,1.12),(.69,77,-14.1,3.,2.32),
          (.776,78.4,-13.7,1.38,1.12),(.59,67,-15.6,2.2,1.55),(.49,56,-15.2,1.42,1.2)]:
        def wing(u,v,key):
            x=mix(aperture(start),end,u)
            tip = eyelid(1,True,key)+rise+.64*(eyelid(start,True,key)-eyelid(start,True,''))
            y=mix(eyelid(start,True,key)-3.15,tip,u)+bow*sin(u*pi)
            y+=(.5-v)*thick*(1-u)**1.13
            return s*x,y,depth(x,y)+2.32+u*.72
        liner.grid(14,3,wing,keys)

    def underside(t,v,key):
        x=aperture(t)
        w=curve([(0,.34),(.14,.49),(.33,.12),(.48,.26),(.63,.56),(.84,.94),(.94,1.25),(1,.23)],t)
        y=eyelid(t,False,key)+(v-.43)*w
        return s*x,y,depth(x,y)+.43
    lower.grid(50,3,underside,keys)
    for t,span,down,w in [(.69,1.75,2.58,.69),(.82,3.45,2.32,.95),(.86,2.82,1.04,.56),(.93,4.4,1.2,1.)]:
        def fine(u,v,key):
            x=aperture(t)+span*u
            y=eyelid(t,False,key)+u*down+(v-.5)*w*(1-u)
            return s*x,y,depth(x,y)+.7
        lower.grid(7,2,fine,keys)

    def fold(u,v,key):
        t=.065+.842*u
        x=aperture(t)
        y=eyelid(t,True,key)-3.-5.44*sin(pi*u*.82)-1.4*t
        y+=(v-.5)*1.02*sin(pi*u)**.7
        return s*x,y,depth(x,y)+.44
    crease.grid(36,2,fold,keys)
    ear_lines(s,crease)


def lips(u,v,key):
    t=u*2-1
    a=abs(t)
    x=t*(23.9+(2. if key=='Smile' else 0.))
    y=68.-(6.7 if key=='Smile' else 2.85)*a**2.65
    y+=.43*sin(t*pi+.3)+.29*sin(3*pi*a)
    width=curve([(0,1.1),(.21,1.05),(.48,.58),(.75,.96),(.92,1.47),(1.,0.)],a)
    if key in ('CornerL','CornerR'):
        y -= 4.6*smooth(.04,.95,t if key=='CornerL' else -t)
    if key=='Part':
        # Keep both ends of the lip sealed as the center parts.
        gap = 5.2*smooth(.83,0.,a)
        width += gap
        y += .17*gap
    y+=(v-.5)*width
    return x,y,depth(x,y)+1.01


def build(folder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fringe_depth(folder)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    liner = Part('Liner','261626')
    lower = Part('Umber','742e3c')
    crease = Part('Crease','bc6554')
    mouth = Part('Mouth','773934')
    brow = Part('Brow','40262a')
    poses = ('CornerL','CornerR','Part')
    for sign in (-1,1):
        eyelids(sign,liner,lower,crease)
        eyebrows(sign,brow,poses)
    mouth.grid(72,6,lips,('Smile',)+poses)
    for part in (liner,lower,crease,mouth,brow):
        part.reduce(part.make(),.10)
    oral.build()
    bpy.ops.export_scene.gltf(filepath=str(folder/'strokes.glb'),export_format='GLB',
                              export_animations=False,export_morph=True,
                              export_morph_normal=False,export_tangents=False)


if __name__=='__main__':
    build(Path(__file__).resolve().parents[3]/'assets/character')

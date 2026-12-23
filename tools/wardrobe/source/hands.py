"""Continuous hand surfaces for the neutral standing pose, in palm-local mm."""
from functools import lru_cache
from math import cos, sin, pi

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from cut import TAU, round_power, spline


# Back of the hand, height, thumb side, pad radius. The outer fingers
# fold progressively farther under the palm in a relaxed grip.
DIGITS = (
    ((7,840,26,10),(11,813,28,9),(10,781,32,8.2),(3,760,32,7),(-6,746,30,6.5)),
    ((9,838,9,10),(13,812,9,9.5),(11,777,10,8.5),(0,753,10,7.3),(-12,741,9,6.6)),
    ((9,839,-9,10),(11,813,-10,9),(7,780,-12.5,7.9),(-6,759,-13,7),(-19,750,-12,6.1)),
    ((7,840,-26,9),(8,818,-27,8),(.5,792,-33,6.9),(-11,777,-34,6.2),(-22,768,-31,5.4)),
    ((0,871,10,14),(-4,849,22,16),(-13,831,37,12),(-16,808,43,9.7),(-20,790,41,8.2)),
)
PALM = [(807,10,1,1,16),(812,10,1,8,30),(823,10,1,14,36),
        (842,9,1,16,38),(857,6,1,17,36),(880,4,0,15,31),
        (899,2,0,16,29),(927,-2,-1,19,32),(934,-4,-2,18,32)]


def union(a,b,width):
    # Smooth only the web between digits. The fingertips need separate silhouettes.
    return np.minimum(a,b)-.25/width*np.maximum(0,width-np.abs(a-b))**2


def surface(field,origin,step,label="hand",closed=True):
    """One vertex per boundary cell, at the mean of its edge crossings."""
    shape = np.subtract(field.shape,1)
    total = np.zeros((*shape,4),dtype=np.float32)
    edges = []
    for axis in range(3):
        f = np.moveaxis(field,axis,0)
        i,j,k = np.nonzero((f[:-1]<0)!=(f[1:]<0))
        a,b = f[i,j,k],f[i+1,j,k]
        coords = [j,k]
        coords.insert(axis,i+a/(a-b))
        pos = np.column_stack((*coords,np.ones(len(a))))
        corners = [(i,j,k),(i,j-1,k),(i,j-1,k-1),(i,j,k-1)]
        accum = np.moveaxis(total,axis,0)
        for corner in corners:
            accum[corner] += pos
        edges.append((corners,(a>=0)^(axis==1)))
    active = total[...,3]>0
    cells = total[active]
    points = origin+step*cells[:,:3]/cells[:,3:]
    index = np.full(shape,-1,dtype=int)
    index[active] = np.arange(len(points))
    faces = []
    for axis,(corners,flip) in enumerate(edges):
        ids = np.moveaxis(index,axis,0)
        quads = np.column_stack([ids[corner] for corner in corners])
        quads[flip] = quads[flip,::-1]
        faces.extend(quads.tolist())
    if not closed: return points,faces,np.argwhere(active)
    # A grazing cell between adjacent fingers can pinch two surfaces
    # together. Reject open seams and handles before exporting the hand.
    quads = np.array(faces)
    edges = np.stack([quads,np.roll(quads,1,axis=1)],axis=2).reshape(-1,2)
    unique,counts = np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
    if np.any(counts!=2) or len(points)-len(unique)+len(faces)!=2:
        raise ValueError(f"Check the {label} grid for a pinch or an unintended join")
    return points,faces


@lru_cache(maxsize=2)
def shell(flight):
    # Blend tapered finger segments into the palm before meshing. The glove
    # follows the same joints with a small allowance for the lining.
    extra = 1.45 if flight else 0.
    origin = np.array([-50,719,-52])
    step = 1.92
    x,h,z = np.ogrid[-50:43:step,719:946:step,-52:74:step]
    cx,cz,w,r = np.array([spline(PALM,y) for y in h.ravel()]).T[:,:,None]
    q = (np.abs((x-cx)/(w+extra))**2.6+np.abs((z-cz)/(r+extra))**2.6)**(1/2.6)
    field = np.maximum((q-1)*(w+extra),np.maximum(h-934,807-h))
    field = fingers(field,x,h,z,extra)
    return surface(field,origin,step)


def fingers(field,x,h,z,extra):
    for digit in DIGITS:
        part = np.inf
        for start,end in zip(digit,digit[1:]):
            dx,dh,dz,dr = np.subtract(end,start)
            u,v,t = x-start[0],h-start[1],z-start[2]
            along = np.clip((u*dx+v*dh+t*dz)/(dx*dx+dh*dh+dz*dz),0,1)
            distance = np.sqrt((u-along*dx)**2+(v-along*dh)**2+(t-along*dz)**2)
            part = np.minimum(part,distance-start[3]-dr*along-extra)
        field = union(field,part,1.2+9.2*np.clip((h-792)/25,0,1))
    return field


def hand(p,flight,s):
    def at(x,h,z):
        return Vector((s*(246+.825*x-.565*z+(910-h)*.047),h,34+.565*x+.825*z+(886-h)*.089))
    points,quads = shell(flight)
    p.surface("Glove" if flight else "Skin",[at(*pt) for pt in points],quads,s<0)
    if flight:
        def palm(a,h,d):
            x,z,w,r = spline(PALM,h)
            return at(x+(w+1.5+d)*round_power(cos(a),.77),h,z+(r+1.5+d)*round_power(sin(a),.77))
        p.panel("Hide",lambda u,v,d: palm(1.57*(u-.5),824+37*v+6*u,d),57,37,2.4)
        p.panel("Stone",lambda u,v,d: palm(1.22*(u-.5),833+25*v+6*u,d+2.4),47,25,2.2)
        p.grid("Tape",32,6,lambda u,v,d: palm(TAU*u,884+19*v,4-d),(174,19),"y",2)
        p.panel("Alloy",lambda u,v,d: palm(.6*(u-.5),887+13*v,6+d),24,13,3,6,4)
    # Project the nail and reinforcement panels onto the finished knuckles.
    skin = BVHTree.FromPolygons(points,quads)
    for i,digit in enumerate(DIGITS):
        if flight and i==4:
            continue
        j = 2 if flight else 4
        end = Vector(digit[j][:3])
        axis = (end-Vector(digit[j-1][:3])).normalized()
        nail = Vector((1,0,0) if i<4 else (0,0,1))
        side = axis.cross(nail).normalized()
        outward = side.cross(axis)
        def plate(u,v,d):
            a = (u-.5)*(2.15 if flight else 1.40)*(.77+.23*sin(v*pi))
            r = digit[j][3]
            distance = (.90-v) if flight else 1.55*(.78-v)
            center = end-axis*distance*r
            radial = cos(a)*outward+sin(a)*side
            hit = skin.ray_cast(center,radial,r+5)[0]
            if hit is None:
                raise ValueError("Unresolved finger surface",i,u,v)
            offset = (.65 if flight else .29)+.21*sin(u*pi)*sin(v*pi)
            return at(*(hit+radial*offset))
        p.grid("Hide" if flight else "Nail",12,8,plate,(18,10),"xy" if flight else "")

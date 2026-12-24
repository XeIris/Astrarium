"""Thin dense drafted surfaces to a game budget and keep their detail in a map."""
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def stations(rows,tol,spend=None):
    """Fewest rows whose straight spans stay within tol of the dropped ones.

    rows is (n, samples, channels). spend is a running cost; no span may exceed one,
    which keeps loops at a joint that is straight in the bind pose.
    """
    n = len(rows)-1
    if spend is None: spend = np.zeros(n+1)
    def walk(limit):
        out,i = [0],0
        while i<n:
            best = i+1
            for k in range(i+2,n+1):
                if spend[k]-spend[i]>1.: break
                t = (np.arange(i+1,k)-i)[:,None,None]/(k-i)
                gap = rows[i+1:k]-rows[i]-(rows[k]-rows[i])*t
                if (gap*gap).sum(-1).max()>limit*limit: break
                best = k
            out.append(best)
            i = best
        return out
    kept = walk(tol)
    # The last span is a remainder. Spread the error evenly at the same count.
    low,high = 0.,tol
    for _ in range(7):
        mid = .5*(low+high)
        trial = walk(mid)
        if len(trial)<=len(kept): kept,high = trial,mid
        else: low = mid
    return kept


def thin(grid,tol,spend=None):
    """Kept row and column indices of a (rows, columns, ..., channels) patch."""
    rows,cols,deep = grid.shape[0],grid.shape[1],grid.shape[-1]
    flat = grid.reshape(rows,-1,deep)
    j = stations(flat,tol,spend)
    flat = grid[j].swapaxes(0,1).reshape(cols,-1,deep)
    return j,stations(flat,tol)


def quads(rows,cols,start=0):
    a = start+np.arange(rows*cols).reshape(rows,cols)
    return np.stack([a[:-1,:-1],a[:-1,1:],a[1:,1:],a[1:,:-1]],-1).reshape(-1,4)


def triangles(quad):
    return np.concatenate([quad[:,[0,1,2]],quad[:,[0,2,3]]])


def normals(points,tris):
    p = points[tris]
    n = np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
    out = np.zeros_like(points)
    for k in range(3): np.add.at(out,tris[:,k],n)
    out = unit(out)
    # The middle of a stud is a ring of coincident points, some with no face of any area.
    # A normal of no length leaves the exporter to invent one.
    blank = np.linalg.norm(out,axis=1)<.5
    if blank.any():
        near = np.zeros_like(points)
        for k in range(3): np.add.at(near,tris[:,k],out[tris].sum(1))
        out[blank] = unit(near[blank])
    return out


def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-20)


class Surface:
    """Nearest points on a triangle mesh, with values blended across the face."""
    def __init__(self,points,tris):
        self.points,self.tris = points,tris
        self.tree = BVHTree.FromPolygons(points.tolist(),tris.tolist(),all_triangles=True)

    def nearest(self,points,reach=1e9):
        hit = [self.tree.find_nearest(Vector(p),reach) for p in points.tolist()]
        found = np.array([h[2] is not None for h in hit])
        at = np.array([h[0] if h[0] is not None else p for h,p in zip(hit,points.tolist())])
        face = np.array([h[2] if h[2] is not None else 0 for h in hit])
        return found,at,face

    def share(self,at,face):
        a,b,c = np.moveaxis(self.points[self.tris[face]],1,0)
        u,v,w = b-a,c-a,at-a
        d00,d01,d11 = (u*u).sum(1),(u*v).sum(1),(v*v).sum(1)
        d20,d21 = (w*u).sum(1),(w*v).sum(1)
        den = np.maximum(d00*d11-d01*d01,1e-24)
        y = np.clip((d11*d20-d01*d21)/den,0,1)
        z = np.clip((d00*d21-d01*d20)/den,0,1-y)
        return np.column_stack((1-y-z,y,z))

    def blend(self,values,face,share):
        return (values[self.tris[face]]*share[:,:,None]).sum(1)


def sheltered(points,tris,margin,groups,region,limb):
    """Faces no ray can leave. A hidden face near an open one of its patch stays.

    Cloth under trim sewn to the same piece needs no margin: both move alike.
    limb is 0 on the trunk, 1 on an arm, 2 and 3 on the legs. A limb that hides
    a face at rest moves away, so only the trunk and a leg may cover each other.
    """
    p = points[tris]
    centre = p.mean(1)
    n = unit(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]))
    x = unit(np.cross(n,np.where(abs(n[:,[0]])<.6,[[1.,0,0]],[[0,1.,0]])))
    y = np.cross(n,x)
    k = np.arange(28)
    lift = (k+.5)/28
    turn = k*2.39996323
    flat = np.sqrt(1-lift*lift)
    fan = np.stack([flat*np.cos(turn),flat*np.sin(turn),lift],1)
    open_,deep = np.zeros(len(tris),bool),np.zeros(len(tris),bool)
    # A couple of rays always slip between two layers. Three make a view.
    sets = {}
    for own in range(4):
        near = (limb==own)|((limb==0)&(own>1))|((limb>1)&(own==0))
        ids = np.flatnonzero(near)
        if len(ids): sets[own] = (Surface(points,tris[ids]).tree.ray_cast,ids)
    sewn = np.zeros(len(tris),bool)
    steep = lift>.3
    def look(cast,at,normal,rays):
        far,free = 0.,0
        for sign in (1.,-1.):
            start = Vector(at+sign*normal*2e-4)
            for ray in rays:
                hit = cast(start,Vector(ray*sign),.45)[3]
                if hit is None: free += 1
                else: far = max(far,hit)
                if free>2: return True,far
        return False,far
    def covered(cast,ids,at,normal,rays,own):
        start = Vector(at+normal*2e-4)
        for ray in rays:
            hit = cast(start,Vector(ray),.020)
            if hit[2] is None or region[ids[hit[2]]]!=own: return False
        return True
    for f in range(len(tris)):
        rays = fan@np.stack([x[f],y[f],n[f]])
        cast,ids = sets[limb[f]]
        far = 0.
        # Trim can cover the middle of a face and leave a corner in view.
        spots = (centre[f],*(centre[f]+.86*(p[f]-centre[f])),*(centre[f]-.4*(p[f]-centre[f])))
        sewn[f] = all(covered(cast,ids,at,n[f],rays[steep],region[f]) for at in spots)
        for at in spots:
            open_[f],reach = look(cast,at,n[f],rays)
            far = max(far,reach)
            if open_[f]: break
        deep[f] = not open_[f] and far<.009
    drop = deep.copy()
    for g in np.unique(groups):
        mine = groups==g
        for shut,seen,gap in ((mine&~open_&~deep,mine&open_,margin),(mine&sewn,mine&~sewn,.005)):
            seen = centre[seen]
            for f in np.flatnonzero(shut):
                drop[f] |= len(seen)==0 or np.min(((seen-centre[f])**2).sum(1))>gap*gap
    return drop


def conform(points,high,shift,near,far):
    """Carry trim with the ground under it. shift is the ground's own move."""
    found,at,face = high.nearest(points,far)
    distance = np.linalg.norm(points-at,axis=1)
    t = np.clip((distance-near)/(far-near),0,1)
    hold = np.where(found,1-t*t*(3-2*t),0.)
    return points+high.blend(shift,face,high.share(at,face))*hold[:,None]


def regrow(low,rows,cols,shape):
    """A thinned patch evaluated again at every drafted station."""
    v,u = np.meshgrid(np.arange(shape[0]),np.arange(shape[1]),indexing='ij')
    return sample(low,np.interp(v,rows,np.arange(len(rows))),np.interp(u,cols,np.arange(len(cols))))


def collapse(points,faces,count,name="Collapse"):
    """Edge collapse for a closed organic shell. Returns positions and triangles."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points.tolist(),[],[list(map(int,f)) for f in faces])
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    total = sum(len(f)-2 for f in faces)
    mod = obj.modifiers.new("Collapse",'DECIMATE')
    mod.ratio = min(1.,count/total)
    mod.use_collapse_triangulate = True
    bpy.context.view_layer.update()
    result = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    result.calc_loop_triangles()
    p = np.empty(len(result.vertices)*3,dtype=np.float32)
    result.vertices.foreach_get("co",p)
    t = np.empty(len(result.loop_triangles)*3,dtype=np.int32)
    result.loop_triangles.foreach_get("vertices",t)
    bpy.data.objects.remove(obj,do_unlink=True)
    return p.reshape(-1,3).astype(float),t.reshape(-1,3)


def sample(grid,rows,cols):
    """Bilinear values of a sampled patch at fractional indices."""
    j = np.minimum(rows.astype(int),grid.shape[0]-2)
    i = np.minimum(cols.astype(int),grid.shape[1]-2)
    s,t = (cols-i)[...,None],(rows-j)[...,None]
    return ((grid[j,i]*(1-s)+grid[j,i+1]*s)*(1-t)+(grid[j+1,i]*(1-s)+grid[j+1,i+1]*s)*t)


class Atlas:
    """Folds left out of the mesh: slope along each axis of the cut, and contact."""
    RANGE = .8
    PAD = 3

    def __init__(self,width,texels):
        self.width = width
        self.texels = texels
        self.jobs = []

    def add(self,size):
        w,h = [max(6,int(round(v*self.texels))) for v in size]
        self.jobs.append([w,h,0,0])
        return len(self.jobs)-1

    def pack(self):
        pad = self.PAD
        # A skyline packs the tall leg panels beside stacks of short trim.
        # The first cell stays flat. Unmapped trim points at it.
        sky = np.zeros(self.width,dtype=int)
        sky[:8+pad] = 8+pad
        for job in sorted(self.jobs,key=lambda j: -j[1]):
            w,h = job[0]+2*pad,job[1]+2*pad
            if w>self.width: raise ValueError("Patch is wider than the map")
            tops = np.lib.stride_tricks.sliding_window_view(sky,w).max(1)
            x = int(tops.argmin())
            y = int(tops[x])
            sky[x:x+w] = y+h
            job[2:] = x+pad,y+pad
        self.height = 64
        while self.height<sky.max(): self.height *= 2
        self.pixels = np.full((self.height,self.width,3),.5)
        self.flex = np.full((self.height,self.width,4),.5)
        self.flex[...,3] = 1.

    def coordinates(self,job,rows,cols):
        """Map fractions of a patch, rows and cols in 0..1, to the texture."""
        w,h,x,y = self.jobs[job]
        return np.stack([(x+.5+cols*(w-1))/self.width,(y+.5+rows*(h-1))/self.height],-1)

    def flat(self):
        return 4./self.width,4./self.height

    def bake(self,job,dense,low,rows,cols,contact,place,still,bent,keep):
        """Write one patch.

        dense, contact and place are the drafted normals, shade and positions.
        low holds positions and normals at the kept rows and columns. still, bent
        and keep are functions of the drafted station: fold heights in millimetres
        at rest and at a full bend, and the share of the former that a bend leaves.
        """
        w,h,x,y = self.jobs[job]
        ny,nx = dense.shape[0]-1,dense.shape[1]-1
        v,u = np.meshgrid(np.linspace(0,ny,h),np.linspace(0,nx,w),indexing='ij')
        at = sample(place,v,u)
        across,along = [np.gradient(at,axis=k) for k in (1,0)]
        span = [np.maximum(np.linalg.norm(d,axis=-1),1e-6) for d in (across,along)]
        across,along = across/span[0][...,None],along/span[1][...,None]
        def slopes(height):
            return [np.gradient(height*.001,axis=k)/s for k,s in ((1,span[0]),(0,span[1]))]
        rest,flex = still(v,u),bent(v,u)
        p,q = slopes(rest)
        target = unit(unit(sample(dense,v,u))-p[...,None]*across-q[...,None]*along)
        j = np.interp(v,rows,np.arange(len(rows)))
        i = np.interp(u,cols,np.arange(len(cols)))
        point,normal = low
        n = unit(sample(normal,j,i))
        cj = np.minimum(j.astype(int),len(rows)-2)
        ci = np.minimum(i.astype(int),len(cols)-2)
        s,t = (i-ci)[...,None],(j-cj)[...,None]
        a,b,c,d = point[cj,ci],point[cj,ci+1],point[cj+1,ci+1],point[cj+1,ci]
        side = unit((b-a)*(1-t)+(c-d)*t)
        up = unit((d-a)*(1-s)+(c-b)*s)
        # Solve n + p*side + q*up = k*target for the two slopes.
        m = np.stack([side,up,-target],-1)
        det = np.linalg.det(m)
        m[abs(det)<1e-3] = np.eye(3)
        slope = np.linalg.solve(m,-n[...,None])[...,0]
        good = (abs(det)>=1e-3)&(slope[...,2]>0)
        slope = np.where(good[...,None],slope,0.)[...,:2]
        shade = sample(contact[...,None],v,u)-sample(contact[rows][:,cols][...,None],j,i)
        shade += valley(rest,span)[...,None]
        p,q = slopes(flex)
        self.write(self.pixels,job,slope,shade)
        self.write(self.flex,job,-np.stack([p,q],-1),valley(flex,span)[...,None],keep(v,u)[...,None])
        return float(np.degrees(np.arccos(np.clip((target*n).sum(-1),-1,1))).mean())

    def write(self,pixels,job,slope,shade,*more):
        w,h,x,y = self.jobs[job]
        soft = np.tanh(slope/self.RANGE)
        block = np.concatenate([.5+.5*soft,.5+.5*np.clip(shade,-1,1),*more],-1)
        p = self.PAD
        pixels[y-p:y+h+p,x-p:x+w+p] = np.pad(block,((p,p),(p,p),(0,0)),mode='edge')

    def save(self,path,pixels):
        image = bpy.data.images.new(Path(path).stem,width=self.width,height=self.height,
                                    alpha=pixels.shape[2]==4)
        image.colorspace_settings.name = 'Non-Color'
        image.alpha_mode = 'CHANNEL_PACKED'
        rgba = np.ones((self.height,self.width,4),dtype=np.float32)
        rgba[...,:pixels.shape[2]] = pixels[::-1]
        image.pixels.foreach_set(rgba.ravel())
        image.file_format = 'PNG'
        image.save(filepath=str(path))


def valley(height,span):
    """Shade for the hollow side of each fold, 0 on a ridge."""
    soft = height
    for axis,s in ((1,span[0]),(0,span[1])):
        reach = max(1,int(round(.0055/np.median(s))))
        k = np.exp(-.5*(np.arange(-3*reach,3*reach+1)/reach)**2)
        k /= k.sum()
        pad = [(0,0),(0,0)]
        pad[axis] = (3*reach,3*reach)
        soft = np.apply_along_axis(np.convolve,axis,np.pad(soft,pad,mode='edge'),k,'valid')
    return np.clip(.10*(soft-height),0,.34)

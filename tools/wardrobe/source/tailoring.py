"""Skin the cut pieces of the Terrace outfits on the barefoot rig."""
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

import folds
import grade as g
import retopo as topo
import wear as layers
from cut import SWATCHES, WOVEN
from grade import FOOTBED, smooth
from joints import BONES
from rig import arm_chain, assign_weights, combine, leg_chain, trunk_chain


def fit(points,region):
    """Weights and arm share of one pattern piece, on the drafted block."""
    p = points.copy()
    p[:,0] = abs(p[:,0])
    x,y,z = p.T
    none = np.zeros(len(p))
    if region in ("jacket","collar","belt"):
        # Use the same field on webbing and both faces of each panel.
        # Lifting the outer yoke should leave the zip on the centre line.
        share = g.arm_field(x,y)*smooth(1.215,1.290,y)*smooth(.100,.135,x)
        arms,rest = arm_chain(p,share,.042,.030)
        # Webbing over the shoulder turns with the yoke, never the elbow.
        cap = {"Shoulder":arms["Shoulder"],"ArmRoot":share*share}
        centre,upper = trunk_chain(p,rest)
        return combine(points[:,0],centre,{**cap,**upper}),share
    if region in ("sleeve","hand"):
        share = np.maximum(g.arm_field(x,y),smooth(1.245,1.165,y))
        arms,rest = arm_chain(p,share,.040,.026)
        collar = smooth(1.16,1.30,y)
        arms["Clavicle"] = rest*collar
        return combine(points[:,0],{"Chest":rest*(1-collar)},arms),share
    if region in ("leg","boot"):
        # The fork meets the pelvis along a single seam. At the cuff
        # the boot shaft and trouser leg share an ankle transition.
        leg = smooth(.945,.760,y+.10*(.09-x))*smooth(0,.071,x+.71*np.maximum(0,.748-y))
        legs,rest = leg_chain(p,leg,.050,(.165,.075),.030)
        spine = smooth(.885,1.010,y)
        return combine(points[:,0],{"Pelvis":rest*(1-spine),"Spine":rest*spine},legs),none
    raise ValueError(region)


def joint_spend(h,region):
    """Running cost of dropped rows. Loops close up where the limb bends."""
    if region in ("leg","boot"):
        gap = 30-17*bump(h,.505,.075)-12*bump(h,.88,.085)-10*bump(h,.17,.05)
    elif region in ("sleeve","hand"):
        gap = 30-17*bump(h,1.110,.060)-19*bump(h,1.31,.085)
    else:
        gap = 30-10*bump(h,1.12,.06)-10*bump(h,1.36,.06)
    return gap*.001


def bump(x,a,w):
    return np.exp(-((x-a)/w)**2)


# Fold strength of each outfit, and trim too rigid to follow a fold.
WEIGHT = {"Flight":{"leg":1.15,"sleeve":1.1,"jacket":1.15},"Base":{"leg":.80,"sleeve":.82,"jacket":.55},
          "Pressure":{"leg":.85,"sleeve":.85,"jacket":.40}}
RIGID = ("Alloy","Brass","Glass","Light","Hide","Bound","Tape")
ZONES = {"collar":1,"leg":2,"sleeve":4}


def outside(raw,region,centre):
    """Unit direction off the limb. Every layer shares it, so folds keep their order."""
    a,_ = folds.polar(raw,region,centre)
    side = np.sign(raw[:,0])
    x,z = np.sin(a),np.cos(a)
    if region=="jacket": x,z = x/1.3,z/1.05
    return topo.unit(np.column_stack((side*x,np.zeros(len(raw)),z)))


def hang(data,pattern,centre):
    """Lay the still folds on the graded cloth and mark what can swing."""
    loose = pattern.name!="Base"
    raw = np.array(data["raw"],dtype=float)
    data["raw"] = raw
    data["flat"],data["drape"] = data["graded"].copy(),np.zeros((len(raw),2))
    for start,end,shape,_,_,stiff in data["patches"]:
        region = data["region"][start]
        own = raw[start:end]
        size = extent(data["graded"][start:end].reshape(*shape,3)) if shape else (1.,1.)
        # A buckle or a pocket rides on the fold under its middle.
        rigid = stiff or (data["cloth"] in RIGID and max(size)<.09)
        at = np.repeat(own.mean(0)[None],len(own),0) if rigid else own
        lift = folds.still(at,region,lambda h: centre(region,h),WEIGHT[pattern.name].get(region,0.))
        if region in ("leg","sleeve","jacket"):
            data["graded"][start:end] += outside(at,region,lambda h: centre(region,h))*lift[:,None]*.001
        side = 1 if own[:,0].mean()<0 else 0
        zone = ZONES.get(region,0)+(side if region in ("leg","sleeve") else 0)
        swing = folds.loose(at,region,loose)
        if stiff: swing = np.maximum(swing,.35)
        data["drape"][start:end] = np.column_stack((np.full(len(own),zone),swing))


def skin():
    """The finished figure and its weights, as a surface to borrow from."""
    known = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(Path(__file__).resolve().parents[3]/"assets/character/foundation.glb"))
    new = [o for o in bpy.data.objects if o not in known]
    body = max((o for o in new if o.type=="MESH"),key=lambda o: len(o.data.vertices))
    mesh = body.data
    mesh.calc_loop_triangles()
    points = np.array([(v.co.x,v.co.z,-v.co.y) for v in mesh.vertices])
    tris = np.array([t.vertices for t in mesh.loop_triangles])
    names = list(BONES)
    column = {g.index:names.index(g.name) for g in body.vertex_groups}
    weights = np.zeros((len(points),len(BONES)))
    for v in mesh.vertices:
        for g in v.groups: weights[v.index,column[g.group]] = g.weight
    for o in new: bpy.data.objects.remove(o)
    return topo.Surface(points,tris),weights


def set_in(points,weights,region,body):
    """Sew the armhole: cloth on the shoulder moves with the skin under it.

    The sleeve head and the jacket have separate weight fields. Where they meet,
    an arm overhead would open one like the mouth of a tube.
    """
    surface,known = body
    x,y,_ = abs(points).T
    t = smooth(1.262,1.318,y)
    if region=="jacket": t = t*smooth(.045,.085,x)
    pick = np.flatnonzero(t>0)
    if not len(pick): return
    _,at,face = surface.nearest(points[pick])
    under = surface.blend(known,face,surface.share(at,face))
    weights[pick] += t[pick,None]*(under-weights[pick])


def draft(pattern,centre):
    """Grade and weigh every drafted vertex. Lengths become barefoot metres."""
    cut,body = pattern.make(),skin()
    for cloth,data in cut.items():
        data["cloth"],data["patches"] = cloth,pattern.patches[cloth]
        points = np.array(data["points"])[:,[0,2,1]]*[.001,.001,-.001]
        region = np.empty(len(points),dtype=object)
        for start,end,name in pattern.pieces[cloth]:
            region[start:end] = name
            # Round the back of the tread around the heel-strike pivot.
            if name=="boot":
                part = points[start:end]
                part[:,1] = np.maximum(part[:,1],.166*(-.052-part[:,2]))
        # Reserve vertex colour for the drafted position and the neck mask.
        # Both UV maps already hold tailoring data. A lifted hand stays a hand.
        data["bind"] = np.column_stack((points[:,1]*.5,.5+points[:,0],.5+points[:,2]))
        points[:,1] -= FOOTBED
        graded = np.empty_like(points)
        influence = np.zeros((len(points),len(BONES)))
        for start,end,name in pattern.pieces[cloth]:
            part = points[start:end]
            influence[start:end],share = fit(part,name)
            graded[start:end] = g.grade(part,share,leg=float(name in ("leg","boot")),
                                        sleeve=.95 if name=="sleeve" else 1.,trouser=.95)
            if name in ("jacket","sleeve"): set_in(graded[start:end],influence[start:end],name,body)
        data["graded"],data["weights"],data["region"],data["height"] = graded,influence,region,points[:,1]
        faces = np.array(data["faces"])
        data["quads"] = faces
        data["normal"] = topo.normals(graded,topo.triangles(faces))
        for start,end,shape,*_ in data["patches"]:
            # Piping keeps its section: one set of weights around each ring.
            size = extent(graded[start:end].reshape(*shape,3)) if shape else (1.,1.)
            if min(size)<.020:
                around = int(np.argmin(size[::-1]))
                ring = influence[start:end].reshape(*shape,-1)
                ring[:] = ring.mean(axis=around,keepdims=True)
        hang(data,pattern,centre)
        for key in ("uv","edges","mask"): data[key] = np.array(data[key])
    return cut


# Positional tolerance in metres. Folds past it move into the fold map.
# Limbs show their outline from every side, so they keep more columns.
GROUND = {"leg":.0015,"sleeve":.0013}
SINK = .0028
TRIM = {"Nail":.00012,"Skin":.0006,"Glass":.0004,"Light":.0003,"Alloy":.0006,"Brass":.0005}
HAND = {"Skin":2600,"Glove":2200}


class Low:
    """The reduced mesh of one cloth, collected patch by patch."""
    def __init__(self):
        self.parts,self.tris,self.count = [],[],0

    def add(self,values,tris):
        self.parts.append(values)
        self.tris.append(tris+self.count)
        self.count += len(values["graded"])

    def value(self,key):
        return np.concatenate([p[key] for p in self.parts])


KEYS = ("graded","normal","uv","edges","mask","bind","weights","drape")


def outward(tris,points,normal):
    p = points[tris]
    n = np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
    back = (n*normal[tris].sum(1)).sum(1)<0
    tris = tris.copy()
    tris[back] = tris[back][:,::-1]
    return tris


def patch(grid,rows,cols):
    """Split each cell along the diagonal nearest the drafted surface."""
    ids = topo.quads(len(rows),len(cols))
    p = grid[np.ix_(rows,cols)].reshape(-1,3)[ids]
    mid = np.stack([grid[(rows[j]+rows[j+1])//2,(cols[i]+cols[i+1])//2]
                    for j in range(len(rows)-1) for i in range(len(cols)-1)])
    a = np.linalg.norm(.5*(p[:,0]+p[:,2])-mid,axis=1)
    b = np.linalg.norm(.5*(p[:,1]+p[:,3])-mid,axis=1)
    ids[b<a] = np.roll(ids[b<a],1,axis=1)
    return topo.triangles(ids)


def extent(grid):
    return [np.linalg.norm(np.diff(grid,axis=a),axis=2).sum(a).max() for a in (1,0)]


def simplify(cut,atlas,pattern,centre):
    """Ground cloth first, then panels, then piping, each carried by the last."""
    low = {cloth:Low() for cloth in cut}
    drafted,faces_,moved = [],[],[]
    def ground(points,tris,after):
        faces_.append(tris+sum(map(len,drafted)))
        drafted.append(points)
        moved.append(after-points)
    baked,kept,level = [],{},{}
    for stage in range(3):
        if stage:
            high,shift = topo.Surface(np.concatenate(drafted),np.concatenate(faces_)),np.concatenate(moved)
        for cloth,data in cut.items():
            for start,end,shape,is_ground,along,_ in data["patches"]:
                part = {k:data[k][start:end] for k in KEYS}
                size = extent(part["graded"].reshape(*shape,3)) if shape else (1.,1.)
                layer = level[cloth,start] = (level[cloth,along[0]] if along else
                                              0 if is_ground else 1 if min(size)>.014 else 2)
                if stage!=layer: continue
                if shape is None:
                    faces = data["quads"]
                    faces = faces[(faces[:,0]>=start)&(faces[:,0]<end)]-start
                    dense = topo.triangles(faces)
                    points,tris = topo.collapse(part["graded"],faces,HAND[cloth])
                    surface = topo.Surface(part["graded"],dense)
                    _,at,face = surface.nearest(points)
                    share = surface.share(at,face)
                    values = {k:surface.blend(v if v.ndim>1 else v[:,None],face,share)
                              for k,v in part.items()}
                    values["edges"],values["mask"] = values["edges"][:,0],values["mask"][:,0]
                    values["graded"] = points
                    values["normal"] = topo.unit(values["normal"])
                    values["fold"] = np.full((len(points),2),np.nan)
                    tris = outward(tris,points,values["normal"])
                    ground(part["graded"],dense,topo.Surface(points,tris).nearest(part["graded"])[1])
                    values["piece"],values["ground"],values["wide"] = "hand",False,False
                    low[cloth].add(values,tris)
                    continue
                points = part["graded"]
                if stage: points = topo.conform(points,high,shift,.014,.030)
                grid = points.reshape(*shape,3)
                region = data["region"][start]
                h = data["height"][start:end].reshape(shape).mean(1)
                length = np.linalg.norm(np.diff(grid,axis=0),axis=2).mean(1)
                spend = np.r_[0.,np.cumsum(length/joint_spend(.5*(h[1:]+h[:-1]),region))]
                tol = TRIM.get(cloth,.0007 if stage<2 else .00065) if stage else GROUND.get(region,.0020)
                # The stitch line reads its distance to the hem, so keep that straight too.
                hem = .0006*np.minimum(part["edges"],9.).reshape(*shape,1)
                rows,cols = topo.thin(np.concatenate([grid,hem],2),tol,spend)
                if along: rows,cols = [0,1],kept[cloth,along[0]][along[1]]
                kept[cloth,start] = rows,cols
                pick = (np.array(rows)[:,None]*shape[1]+np.array(cols)).ravel()
                tris = patch(grid,rows,cols)
                values = {k:v[pick] for k,v in part.items()}
                values["graded"] = points[pick]
                tris = outward(tris,values["graded"],values["normal"])
                if stage<2 and shape[0]>2:
                    after = topo.regrow(values["graded"].reshape(len(rows),len(cols),3),rows,cols,shape)
                    ground(part["graded"],topo.triangles(topo.quads(*shape)),after.reshape(-1,3))
                values["fold"] = np.full((len(pick),2),np.nan)
                if cloth in WOVEN+("Ink","Skin","Knit","Lining") and min(size)>.035:
                    own = topo.normals(values["graded"],tris)
                    if shape[1]>8 and np.abs(grid[:,0]-grid[:,-1]).max()<1e-5:
                        # Close the sleeve seam before measuring what is left.
                        ring = own.reshape(len(rows),len(cols),3)
                        ring[:,0] = ring[:,-1] = topo.unit(ring[:,0]+ring[:,-1])
                    job = atlas.add([1000*v for v in size])
                    baked.append((job,data,start,end,shape,values,own,np.array(rows),np.array(cols)))
                    values["normal"] = own
                # Long sewn panels only. A badge or a pocket stands clear of the cloth.
                values["piece"],values["ground"],values["wide"] = region,stage==0,min(size)>.02 and max(size)>.12
                low[cloth].add(values,tris)
    atlas.pack()
    error = []
    for job,data,start,end,shape,values,own,rows,cols in baked:
        region,kept_ = data["region"][start],(len(rows),len(cols),3)
        raw = data["raw"][start:end].reshape(*shape,3)
        amount = WEIGHT[pattern.name].get(region,0.)
        axis = lambda h: centre(region,h)
        def height(kind):
            return lambda v,u: kind(topo.sample(raw,v,u),region,axis,amount)
        error.append(atlas.bake(
            job,data["normal"][start:end].reshape(*shape,3),
            (values["graded"].reshape(kept_),own.reshape(kept_)),rows,cols,
            data["mask"][start:end].reshape(shape),data["flat"][start:end].reshape(*shape,3),
            height(folds.still),height(folds.bent),
            lambda v,u: folds.slack(topo.sample(raw,v,u),region,axis)))
        v,u = np.meshgrid(rows/(shape[0]-1),cols/(shape[1]-1),indexing='ij')
        values["fold"] = atlas.coordinates(job,v,u).reshape(-1,2)
    for cloth in low.values():
        for values in cloth.parts:
            loose = np.isnan(values["fold"][:,0])
            values["fold"][loose] = atlas.flat()
    hide(low)
    print("Fold map",atlas.width,atlas.height,"patches",len(baked),"mean slope %.1f degrees"%np.mean(error))
    return low


def beside(surface,point,way,own,groups,parts,key):
    """Whether another patch of the same piece lies close by in one direction."""
    hit = surface.tree.ray_cast(Vector(point+way*2e-4),Vector(way),.008)[2]
    if hit is None or groups[hit]==own: return False
    other = parts[groups[hit]]
    return other[key] and other["piece"]==parts[own]["piece"]


def hide(low):
    """Drop faces buried under trim, a boot or the jacket hem."""
    points,tris,groups,region,count,patch_id = [],[],[],[],0,0
    for cloth in low.values():
        for values,t in zip(cloth.parts,cloth.tris):
            points.append(values["graded"])
        tris += [t+count for t in cloth.tris]
        count += cloth.count
        for values,t in zip(cloth.parts,cloth.tris):
            groups.append(np.full(len(t),patch_id))
            region += [values["piece"]]*len(t)
            patch_id += 1
    points,tris,groups = np.concatenate(points),np.concatenate(tris),np.concatenate(groups)
    surface = topo.Surface(points,tris)
    side = points[tris].mean(1)[:,0]<0
    limb = np.array([1 if r in ("sleeve","hand") else 2+s if r in ("leg","boot") else 0 for r,s in zip(region,side)])
    drop = topo.sheltered(points,tris,.028,groups,region,limb)
    # Cloth left under the rim of a panel dips below it, so that a stretched
    # joint cannot bring the coarser ground up through the panel.
    parts = [v for cloth in low.values() for v in cloth.parts]
    for g,values in enumerate(parts):
        p,n = values["graded"],values["normal"]
        if values["ground"]:
            dip = [beside(surface,a,b,g,groups,parts,"wide") for a,b in zip(p,n)]
        elif values["wide"]:
            # The hem follows it down, or a low view would look in under the edge.
            dip = [e<.4 and beside(surface,a,-b,g,groups,parts,"ground")
                   for a,b,e in zip(p,n,values["edges"])]
        else: continue
        values["graded"] = p-n*np.array(dip)[:,None]*SINK
    start = 0
    for cloth in low.values():
        cloth.tris = [np.concatenate(cloth.tris)]
        n = len(cloth.tris[0])
        cloth.tris[0] = cloth.tris[0][~drop[start:start+n]]
        start += n
    print("Buried faces dropped:",int(drop.sum()),"of",len(drop))


def wear(low):
    """Part the layers of the whole suit where a bend makes them cross."""
    tris,groups,count,patch_id = [],[],0,0
    for cloth in low.values():
        owner = np.concatenate([np.full(len(v["graded"]),patch_id+k) for k,v in enumerate(cloth.parts)])
        tris.append(cloth.tris[0]+count)
        groups.append(owner[cloth.tris[0][:,0]])
        count += cloth.count
        patch_id += len(cloth.parts)
    whole = lambda key: np.concatenate([cloth.value(key) for cloth in low.values()])
    moved = layers.part(whole("graded"),whole("normal"),whole("weights"),np.concatenate(tris),np.concatenate(groups))
    start = 0
    for cloth in low.values():
        for values in cloth.parts:
            n = len(values["graded"])
            values["graded"] = moved[start:start+n]
            start += n


def settle(low):
    """Give the sides of trim near a crease the direction of the cloth they sit on.

    swing.gdshaderinc presses a crease in along the normals. Left alone, that swells
    a round cord into a ball and splays the sides of a buckle.
    """
    for cloth in low.values():
        for values in cloth.parts:
            zone = int(np.rint(values["drape"][0,0]))
            if zone<2 or values["ground"]: continue
            crease,names = (.508,("Hip","Knee","Foot")) if zone<4 else (1.1,("Shoulder","Elbow","Hand"))
            joints = np.array([BONES[n+(".L" if zone%2==0 else ".R")][1] for n in names])[::-1]
            p = values["graded"]
            axis = np.column_stack([np.interp(p[:,1],joints[:,1],joints[:,k]) for k in range(3)])
            out = topo.unit((p-axis)*[1.,0.,1.])
            at = values["bind"]
            inner = smooth(-.015,.035,.5-at[:,2]) if zone<4 else smooth(-.010,.030,at[:,2]-.5)
            turned = np.minimum(1.,4*inner*(1-smooth(.12,.22,abs(2*at[:,0]-crease))))
            # A wide panel keeps its folds: turn only its rolled edge.
            if values["wide"]: turned *= smooth(.88,.62,(values["normal"]*out).sum(1))
            values["normal"] = topo.unit(values["normal"]*(1-turned)[:,None]+out*turned[:,None])


def tailor(pattern,centre,rigid=None):
    """Everything a mesh needs, per cloth, as arrays. Also writes the fold maps.

    rigid(flat) adds parts that are not cut from cloth.
    """
    cut = draft(pattern,centre)
    atlas = topo.Atlas(1024,.62)
    low = simplify(cut,atlas,pattern,centre)
    wear(low)
    settle(low)
    folder = Path(__file__).resolve().parents[3]/"assets/character"
    atlas.save(folder/("folds_%s.png"%pattern.name.lower()),atlas.pixels)
    atlas.save(folder/("flex_%s.png"%pattern.name.lower()),atlas.flex)
    out = {}
    for cloth,data in low.items():
        # A stud closes to a point. Its faces of no area would leave Blender without a
        # frame to store the normals there in, and it writes arbitrary ones.
        p = data.value("graded")[data.tris[0]]
        area = np.linalg.norm(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]),axis=1)
        used,tris = np.unique(data.tris[0][area>1e-10],return_inverse=True)
        out[cloth] = {k:data.value(k)[used] for k in KEYS+("fold",)}
        out[cloth]["tris"] = tris.reshape(-1,3)
    if rigid: out.update(rigid(atlas.flat()))
    return out


def sew(name,parts,rig):
    total = 0
    for cloth,data in parts.items():
        tris,points = data["tris"],data["graded"]
        mesh = bpy.data.meshes.new(name+cloth)
        mesh.from_pydata((points[:,[0,2,1]]*[1.,-1.,1.]).tolist(),[],tris.tolist())
        mesh.update()
        mesh.polygons.foreach_set("use_smooth",np.ones(len(tris),dtype=bool))
        mesh.normals_split_custom_set_from_vertices((data["normal"][:,[0,2,1]]*[1.,-1.,1.]).tolist())
        mesh.materials.append(dye(cloth))
        loops = tris.ravel()
        shade = np.column_stack((data["mask"],1-data["edges"]))
        # The exporter turns v over, so every channel is stored upside down.
        for layer,values in (("Cut",data["uv"]*[1,-1]+[0,1]),("Seams",shade),
                             ("Folds",data["fold"]*[1,-1]+[0,1]),("Drape",data["drape"]*[1,-1]+[0,1])):
            uv = mesh.uv_layers.new(name=layer,do_init=False).uv
            uv.foreach_set("vector",values[loops].astype(np.float32).ravel())
        colors = mesh.color_attributes.new(name="Bind",type="FLOAT_COLOR",domain="POINT")
        colors.data.foreach_set("color",np.column_stack((data["bind"],np.ones(len(points))))
                                .astype(np.float32).ravel())
        obj = bpy.data.objects.new(mesh.name,mesh)
        bpy.context.collection.objects.link(obj)
        assign_weights(obj,data["weights"])
        obj.parent = rig
        obj.modifiers.new("Fit","ARMATURE").object = rig
        total += len(tris)
        print("  %-14s %6d"%(mesh.name,len(tris)))
    print(name,total,"triangles")


def dye(cloth):
    mat = bpy.data.materials.get(cloth)
    if mat: return mat
    mat = bpy.data.materials.new(cloth)
    color = SWATCHES[cloth]
    mat.diffuse_color = (*[(int(color[k:k+2],16)/255)**2.2 for k in (0,2,4)],1.)
    if bpy.app.version < (5,0,0):
        mat.use_nodes = True
    mat.node_tree.nodes['Principled BSDF'].inputs["Base Color"].default_value = mat.diffuse_color
    return mat

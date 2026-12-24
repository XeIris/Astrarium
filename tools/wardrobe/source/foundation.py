"""Build the standing fit surface with an integrated athletic top and briefs."""
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).parent))
from cut import fit_arm, spline
import retopo as topo
from rig import bind_figure, export_figure
from hands import fingers, PALM, surface, union
from wardrobe import SLEEVE


# Millimetres above the boot sole, half width, front, rear and cross-section exponent.
# Keep these coordinates until export so the dressed and barefoot surfaces register.
FOOTBED = 34.
TRUNK = [
    (798, 14,  4, 45,2.), (807, 65, 56, 86,2.),(820,110, 74,106,2.1),
    (843,141, 87,121,2.2),(870,156, 94,128,2.2),(900,156, 96,123,2.2),
    (937,147, 93,110,2.14),(979,128, 84, 98,2.1),(1016,112, 73, 92,2.05),
    (1047,104, 68, 91,2.),(1088,106, 72, 96,2.05),(1130,116, 83,102,2.1),
    (1164,123, 88,106,2.1),(1202,129, 89,108,2.1),(1247,132, 87,107,2.1),
    (1296,132, 81,100,2.1),(1340,137, 75, 94,2.15),(1370,149, 68, 85,2.15),
    (1390,146, 58, 78,2.1),(1407,119, 48, 70,2.),(1423, 83, 39, 61,2.),
    (1438, 54, 31, 53,2.),(1454, 38, 25, 48,2.),(1478, 32, 24, 47,2.),
    (1505, 36, 33, 48,2.),(1546, 33, 30, 47,2.)]

# Barefoot height, inner and outer contour, front and rear in the side view.
# The shin has a long straight front edge. Most of the calf sits behind it.
LEG = [
    ( 28, 93,152, 22,-53),( 65, 96,149, 19,-50),(102, 98,146, 17,-45),
    (140, 96,147, 16,-45),(195, 91,150, 17,-52),(250, 84,153, 20,-63),
    (302, 76,156, 24,-72),(346, 70,155, 29,-74),(378, 67,151, 33,-68),
    (412, 65,146, 38,-58),(437, 64,143, 42,-49),(458, 61,142, 45,-44),
    (478, 58,141, 47,-42),(500, 55,141, 50,-44),(542, 49,144, 57,-51),
    (596, 38,150, 66,-63),(653, 24,156, 74,-81),(711, 12,160, 79,-98),
    (760,  8,162, 81,-111),(801,  6,161, 80,-121),(837,  7,157, 77,-122),
    (862, 15,150, 74,-110),
    (893, 31,133, 61,-81),(921, 59,105, 32,-46)]

ARM_RADII = [(895,20,26),(927,20,27),(963,22,29),(1025,29,37),
             (1070,31,39),(1104,30,35),(1128,30,34),(1160,31,36),
             (1210,32,41),(1260,34,45),(1304,36,49),(1345,39,54)]


def bell(x):
    return np.exp(-x*x)


def ease(a,b,x):
    t = np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def oval(x,z,w,r,power=2.):
    return ((np.abs(x/w)**power+np.abs(z/r)**power)**(1./power)-1)*np.minimum(w,r)


def trunk(x,h,z):
    w,front,back,power = spline(TRUNK,h)
    front += 5*bell((x-37)/29)*bell((h-1011)/85) + 3*bell(x/67)*bell((h-954)/45)
    front -= 3*bell(x/9)*bell((h-1000)/78)
    front -= 3.8*bell(x/7)*bell((h-990)/5)
    front += 3.4*bell((h-1369-.12*x)/7)*bell((x-64)/49)
    front -= 2.8*bell((h-1378-.12*x)/8)*bell((x-64)/47)
    back += 7*bell((x-63)/39)*bell((h-1322)/72)
    back -= 4*bell(x/14)*bell((h-1190)/194)
    back += 6*bell((x-68)/51)*bell((h-858)/81) - 13*bell(x/25)*bell((h-837)/67)
    mid = (front-back)*.5
    r = (front+back)*.5
    q = (np.abs(x/w)**power+np.abs((z-mid)/r)**power)**(1./power)
    ribs = np.maximum((q-1)*np.minimum(w,r),max(798-h,h-1544))
    return training_top(ribs,x,h,z)


def training_top(ribs,x,h,z):
    """Blend the support panel into the ribs in the shared boot frame (mm)."""
    # The knit spans the sternum. Set a horizontal tangent there and
    # preserve the full side radius as the panel wraps under the arm.
    y = h-1254.
    peak = 52.
    across = np.where(x<peak,(x*x-peak*peak)/(2*peak),x-peak)
    # The neckline loses tension towards the clavicles. Close to the
    # elastic the fabric follows the underside before meeting the ribs.
    release = 9*ease(18,66,y)+3.5*ease(-14,-47,y)
    z = z+release*bell(x/36)
    height = y/(64. if y<0 else 94.)
    q = np.sqrt((across/68.)**2+height**2+((z-52.)/89.)**2)
    return union(ribs,(q-1)*68.,31.)


def arm_stations():
    out = []
    for h,w,r in ARM_RADII:
        x,z = spline(SLEEVE,h)[:2]
        if h<=949:
            x,z = 233+(955-h)*.21,20+(955-h)*.29
        x,_,y = fit_arm(x,h,z)
        out.append((y,x,z,w,r))
    return out


ARM = arm_stations()


def leg(x,h,z):
    y = h-FOOTBED
    inner,outer,front,rear = spline(LEG,y)
    u = x-(inner+outer)*.5
    w = (outer-inner)*.5
    # Keep the patella broad, with the medial quadriceps tapering into
    # its inner edge. Offset the ankle bones along the tilt of the foot.
    muscle = 3.2*bell((y-498)/34)*bell((u+29)/21)
    ankle = 7.*bell((y-68+.34*u)/11)*ease(8,20,abs(u))*bell((z+12)/17)
    shin = 2.2*bell((y-339)/94)*bell((u+6)/12)
    knee = 5.*bell((y-462)/23)*bell((u-1)/21) - 1.4*bell((y-439)/10)*bell(u/16)
    front += (knee+shin+muscle)*ease(-4,29,z)
    rear += 3*bell((y-449)/30)*bell(u/22)
    calf = 2.6*bell((y-321+.27*u)/59)*ease(-26,-54,z)*bell((u+21)/18)
    dist = oval(u,z-(front+rear)*.5,w+muscle*.65+ankle+calf,(front-rear)*.5,2.08)
    return np.maximum(dist,63-h)


def arm(x,h,z):
    cx,cz,w,r = spline(ARM,h)
    elbow = 2.6*bell((h-1100)/26)
    outer = 2.1*bell((h-1342)/39)
    # Round the shoulder over the end of the upper arm. A pinched last
    # section leaves a ridge above the deltoid where it meets the torso.
    cap = max(0.,h-ARM[-1][0])/33.
    return (np.sqrt(((x-cx-outer)/w)**2+((z-cz+elbow)/r)**2+cap*cap)-1)*w


def palm(x,h,z):
    # Transform back to the shared hand drawing and merge into the wrist.
    height = h+42
    dx = x-254-(910-height)*.047
    dz = z-34-(886-height)*.089
    u,v = .825*dx+.565*dz,-.565*dx+.825*dz
    cx,cz,w,r = spline(PALM,height)
    dist = np.maximum(oval(u-cx,v-cz,w,r,2.6),max(height-929,807-height))
    return fingers(dist,u,height,v,0.)


# Distance forward from ankle, transverse offset, half width, sole and
# instep height. The heel carries weight just behind the ankle.
FOOT = [
    (-61, 0, 2,26,34),(-59, 0,12,13,45),(-54, 0,21, 6,57),
    (-50, 0,25, 2,66),
    (-43, 0,28, 0,83),(-27, 0,32,-1,90),(-13, 1,33,-1,95),
    (  4, 2,33, 0,97),( 26, 3,33, 2,94),( 43, 3,34, 3,84),
    ( 64, 3,37, 3,69),( 84, 1,42, 1,56),(105,-1,45,-1,47),
    (122,-3,46,-1,40),(136,-5,43, 1,33),(147,-9,37, 5,28),
    (155,-14,27, 7,24),(163,-23,16,10,21),(169,-28, 8,12,17)]


TOES = [(-34,184,13.2),(-11,181,10.1),(8,174,9.3),(24,164,8.5),(37,151,7.2)]


def foot_local(x,z):
    return x-122-.105*(z+14),z+14+.105*(x-122)


def foot(x,h,z):
    x,z = foot_local(x,z)
    y = h-FOOTBED
    length,*stations = zip(*FOOT)
    cx,w,low,high = (np.interp(z,length,values) for values in stations)
    medial = ease(19,-27,x)
    low += 13*medial*bell((z-40)/43)
    high += (medial-.5)*9*bell((z-68)/58)
    high += 1.3*bell((x+18)/9)*bell((z-97)/41)
    r = (high-low)*.5
    w -= 8*ease(40,82,y)*bell((z+12)/39)
    dist = oval(x-cx,y-low-r,w,r,2.35)
    dist = np.maximum(dist,np.maximum(-61-z,z-169))
    for center,tip,width in TOES:
        along = ease(125,tip,z)
        dx = x-center+1.5*along
        dz = z-np.clip(z,127,tip-width)
        pad = width*(1.14-.15*along)
        thick = 1.1+pad*(1.17-.46*along)
        height = thick+1.8*bell((z-146)/7)+1.4*ease(tip-11,tip,z)-.7
        flat = (np.abs(dx/pad)**2.45+np.abs(dz/(.97*pad))**2.45)**(1/2.45)
        toe = oval(flat,y-height,1.,thick,2.5)*pad
        dist = union(dist,toe,2.+8*ease(tip-5,134,z))
    return np.maximum(dist,-y)


def section(x,h,z):
    d = np.full((len(x),z.size),120.,dtype=np.float32)
    if h>726:
        d = trunk(x,h,z)
    if 46<h<946:
        d = union(d,leg(x,h,z),35.-7*ease(849,927,h))
    if h<167:
        d = union(d,foot(x,h,z),24.)
    if 675<h<1448:
        limb = arm(x,h,z)
        if h<884:
            sel = x[:,0]>174
            blend = ease(836,884,h)
            limb[sel] = blend*limb[sel]+(1-blend)*palm(x[sel],h,z)
        d = union(d,limb,16.+19*ease(1310,1400,h))
    return d


def resolve_saddles(grid):
    # The boundary net needs one connected crossing per grid face. For
    # diagonal finger webs, move the nearest sample just across the edge.
    for axis in range(3):
        field = np.moveaxis(grid,axis,0)
        inside = field<0
        a,b = inside[:,:-1,:-1],inside[:,1:,1:]
        c,d = inside[:,1:,:-1],inside[:,:-1,1:]
        for i,j,k in zip(*np.nonzero((a==b)&(c==d)&(a!=c))):
            square = field[i,j:j+2,k:k+2]
            pos = np.unravel_index(np.abs(square).argmin(),(2,2))
            square[pos] = -.06 if square[pos]>=0 else .06


def sample(x,h,z):
    grid = np.empty((len(x),len(h),len(z)),dtype=np.float32)
    for i,y in enumerate(h):
        grid[:,i,:] = section(x[:,None],y,z[None,:])
    return grid


def place(points,axes):
    for i,coords in enumerate(axes):
        points[:,i] = np.interp(points[:,i],np.arange(len(coords)),coords)
    return points


def geometry(step):
    # Use fine cells at finger and toe separations, with a coarser grid
    # on the long, smooth surfaces. Compute one symmetrical half.
    x = np.r_[np.arange(0,76,3.5),np.arange(76,314,step)]
    h = np.r_[np.arange(23,162,step),np.arange(162,670,3.8),np.arange(670,908,step),np.arange(908,1560,3.5)]
    z = np.r_[np.arange(-165,-43,3.5),np.arange(-43,195,step)]
    grid = sample(x,h,z)
    resolve_saddles(grid)
    field = np.concatenate([grid[:0:-1],grid],axis=0)
    points,faces = surface(field,0,1,"body")
    return place(points,[np.r_[-x[:0:-1],x],h,z]),faces


# The figure is cut above each hand and foot. The long surfaces take a wide net
# with rings around the limbs; the ends keep enough cells to part the digits.
WRIST, ANKLE = 892.,146.


def paced(start,end,pace):
    out = [start]
    while out[-1]<end: out.append(out[-1]+pace(out[-1]))
    return np.array(out)


def long_net():
    # Rings close up at the ankle, knee, hip, elbow and shoulder.
    def ring(h):
        joint = max(np.exp(-((h-c)/w)**2) for c,w in ((491,58),(890,60),(1110,52),(1345,62),(150,40)))
        return 15.5-6.5*joint
    # The gap between the arm and the ribs is narrower than a cell elsewhere.
    def across(x):
        return 12.5-8.*np.exp(-((x-148)/21)**4)
    x = paced(5.,330.,across)
    h = paced(ANKLE-14,1560.,ring)
    z = np.arange(-180,170,12.)
    grid = sample(x,h,z)
    grid[:,h<ANKLE,:] = 40.
    grid[np.ix_(x>174,h<WRIST)] = 40.
    resolve_saddles(grid)
    field = np.concatenate([grid[::-1],grid],axis=0)
    points,faces,cells = surface(field,0,1,"body",closed=False)
    points = place(points,[np.r_[-x[::-1],x],h,z])
    points[abs(points[:,0])<1.,0] = 0.
    k = cells[:,1]
    lid = k==np.searchsorted(h,ANKLE)-1
    lid |= (k==np.searchsorted(h,WRIST)-1)&(abs(points[:,0])>180)
    faces = np.array(faces)
    return points,faces[~lid[faces].all(1)]


def end_net(x,h,z,cut,count):
    """A hand or a foot below its cut, on the +x side."""
    grid = sample(x,h,z)
    grid[:,h>cut,:] = 40.
    resolve_saddles(grid)
    points,faces,cells = surface(grid,0,1,"end",closed=False)
    points = place(points,[x,h,z])
    lid = cells[:,1]==np.searchsorted(h,cut,side='right')-1
    faces = np.array(faces)
    faces = faces[~lid[faces].all(1)]
    points = relax(points,faces,3)
    return topo.collapse(points,faces,count)


def rims(faces):
    """Ordered boundary loops of a mesh of quads or triangles."""
    follow = {}
    edges = set()
    for f in faces:
        for a,b in zip(f,np.roll(f,-1)):
            edges.add((int(a),int(b)))
    for a,b in edges:
        if (b,a) not in edges: follow[a] = b
    loops = []
    while follow:
        start = next(iter(follow))
        loop,at = [start],follow.pop(start)
        while at!=start:
            loop.append(at)
            if at not in follow: raise ValueError(f"Broken rim at vertex {at}")
            at = follow.pop(at)
        loops.append(loop)
    return loops


def bridge(points,lower,upper):
    """Join two loops around one limb with a strip of triangles."""
    centre = points[lower+upper].mean(0)
    def turned(loop):
        a = np.arctan2(points[loop,2]-centre[2],points[loop,0]-centre[0])
        order = np.argsort(a)
        return [loop[i] for i in order],a[order]
    (p,a),(q,b) = turned(lower),turned(upper)
    out,i,j = [],0,0
    a,b = np.r_[a,a[0]+2*np.pi],np.r_[b,b[0]+2*np.pi]
    while i<len(p) or j<len(q):
        if j==len(q) or (i<len(p) and a[i+1]<=b[j+1]):
            out.append((p[i%len(p)],q[j%len(q)],p[(i+1)%len(p)]))
            i += 1
        else:
            out.append((p[i%len(p)],q[j%len(q)],q[(j+1)%len(q)]))
            j += 1
    return out


def relax(points,faces,rounds,onto=None,hold=.71):
    points = points.copy()
    centre = points[:,0]==0
    for _ in range(rounds):
        tally,count = np.zeros_like(points),np.zeros(len(points))
        for ids in ([np.array([f for f in faces if len(f)==n]) for n in (3,4)]
                    if not isinstance(faces,np.ndarray) else [faces]):
            if len(ids)==0: continue
            average = points[ids].mean(axis=1)
            for col in ids.T:
                np.add.at(tally,col,average)
                np.add.at(count,col,1)
        points += hold*(tally/np.maximum(count,1)[:,None]-points)
        if onto: points = onto.nearest(points)[1]
        points[centre,0] = 0.
    return points


def light_figure(dense):
    """The exported mesh: five nets joined and drawn onto the drafted surface."""
    points,faces = long_net()
    faces = [tuple(map(int,f)) for f in faces]
    # The same samples as the drafted grid, which is known to part every digit.
    hand = end_net(np.arange(176,314,2.),np.arange(684,WRIST+8,2.),np.arange(-43,109,2.),WRIST-4,2500)
    foot = end_net(np.r_[np.arange(63,76,3.5),np.arange(76,200,2.)],np.arange(23,ANKLE+8,2.),
                   np.r_[np.arange(-165,-43,3.5),np.arange(-43,195,2.)],ANKLE-6,2700)
    for part,tris in (hand,foot):
        for side in (1,-1):
            start = len(points)
            points = np.concatenate([points,part*[side,1,1]])
            faces += [tuple(int(i)+start for i in t[::side]) for t in tris]
    # Removing the caps leaves their middle vertices unused.
    used = np.unique(np.concatenate(faces))
    index = np.full(len(points),-1)
    index[used] = np.arange(len(used))
    points,faces = points[used],[tuple(int(index[i]) for i in f) for f in faces]
    loops = rims(faces)
    if len(loops)!=8: raise ValueError(f"Expected a rim at each wrist and ankle, found {len(loops)}")
    middle = [points[l].mean(0) for l in loops]
    for i,at in enumerate(middle):
        for j in range(i):
            if np.sign(at[0])!=np.sign(middle[j][0]) or abs(at[1]-middle[j][1])>60: continue
            low,high = (i,j) if at[1]<middle[j][1] else (j,i)
            faces += bridge(points,loops[low],loops[high])
    points = relax(points,faces,3,dense,.5)
    tris = np.concatenate([[f[:3]] if len(f)==3 else [f[:3],(f[0],f[2],f[3])] for f in faces])
    # One winding for all: outward, like the drafted surface.
    _,at,face = dense.nearest(points[tris].mean(1))
    d = dense.points[dense.tris[face]]
    p = points[tris]
    def normal(q): return np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])
    turned = (normal(p)*normal(d)).sum(1)<0
    k = 0
    for i,f in enumerate(faces):
        if turned[k]: faces[i] = f[::-1]
        k += len(f)-2
    edges = np.array([(a,b) for f in faces for a,b in zip(f,f[1:]+f[:1])])
    _,count = np.unique(np.sort(edges,1),axis=0,return_counts=True)
    if np.any(count!=2) or len(points)-len(count)+len(faces)!=2:
        raise ValueError(f"The figure is not one closed shell: {np.sum(count!=2)} open edges, "
                         f"characteristic {len(points)-len(count)+len(faces)}")
    return points,faces


def panel_distances(points):
    """Signed garment margin and distance to the elastic in the rest pose."""
    x,h,z = points.T
    x = np.abs(x)
    front = ease(-37.,44.,z)
    band = h-1153+3*bell(x/73)
    scoop = 1316+56*ease(0,82,x)+42*(1-front)*ease(82,0,x)
    armhole = 1234+137*ease(151,88,x) + 6*front*bell((x-119)/22)
    strap = 16+9*ease(1390,1342,h)-np.abs(x-(81+9*ease(1350,1410,h)))
    upper = np.minimum(scoop-h,armhole-h)
    neckline = -union(-upper,-strap,18.)
    vest = np.minimum(np.minimum(neckline,band),140-x)
    waist = 965+12*ease(0,155,x)+14*(1-front)-h
    hem = h-708-29*ease(45,163,x)+5*front
    shorts = np.minimum(np.minimum(waist,hem),186-x)
    return np.maximum(vest,shorts),np.where(h>1060,band,waist)


def nail_margins(points):
    # The feet use the elastic channel for the distance to each nail.
    out = np.full(len(points),30.)
    select = points[:,1]<55+FOOTBED
    x,y,z = (points[select]-[0,FOOTBED,0]).T
    x,z = foot_local(abs(x),z)
    margin = np.full_like(x,30.)
    for center,tip,width in TOES:
        dx = x-center+1.5
        dz = z-tip+.67*width
        edge = oval(dx,dz,.64*width,.48*width,2.65)
        margin = np.minimum(margin,np.maximum(edge,1.06*width-y))
    out[select] = margin
    return out


def split_panels(points,faces):
    # Split only the quads crossed by a fabric edge. The shared cut
    # vertices keep the reference closed and support exact material selection.
    margin,elastic = panel_distances(points)
    vertices = points.tolist()
    coords = np.column_stack((margin,elastic,nail_margins(points))).tolist()
    cuts = {}
    result = []
    materials = []
    def split(face,axis,value):
        inside,outside = [],[]
        a = face[-1]
        for b in face:
            u,v = coords[a][axis]-value,coords[b][axis]-value
            if u*v<0:
                key = (min(a,b),max(a,b),axis,value)
                if key not in cuts:
                    cuts[key] = len(vertices)
                    for data in (vertices,coords):
                        data.append([l+(r-l)*u/(u-v) for l,r in zip(data[a],data[b])])
                inside.append(cuts[key])
                outside.append(cuts[key])
            if v>=0: inside.append(b)
            if v<=0: outside.append(b)
            a=b
        return inside,outside
    def piece(face,material):
        if len(face)>=3:
            result.append(face)
            materials.append(material)
    for face in faces:
        cloth,skin = split(face,0,0.)
        if skin and max(vertices[i][1] for i in skin)<FOOTBED+50:
            for part in split(skin,2,0.): piece(part,0)
        else: piece(skin,0)
        if cloth:
            jersey,edge = split(cloth,0,4.5)
            piece(edge,2)
            if jersey:
                main,band = split(jersey,1,26.)
                piece(main,1)
                piece(band,3)
    return np.array(vertices),result,materials,np.array(coords)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.file_preview_type = 'NONE'
    points,faces = geometry(2.)
    # Relax the local grid pattern without rounding off anatomical landmarks.
    points = relax(points,np.array(faces),4)
    points[:,1] = np.maximum(points[:,1],FOOTBED)
    drafted = topo.Surface(points,topo.triangles(np.array(faces)))
    print('Drafted',len(points),len(faces),'bounds',points.min(0),points.max(0))
    light,cells = light_figure(drafted)
    light,cells,materials,uv = split_panels(light,cells)
    feet = light[:,1]<FOOTBED+55
    uv = np.column_stack((uv[:,0],np.where(feet,uv[:,2],uv[:,1])))
    light = drafted.nearest(light)[1]
    # Draw every corner from the drafted figure, so the thinned one keeps its
    # shading and moves with the same shares.
    figure = bind_figure(points-[0,FOOTBED,0],drafted.tris,light-[0,FOOTBED,0],drafted)
    # A single shell keeps the garment boundaries usable as fitting loops.
    mesh = bpy.data.meshes.new('Figure')
    mesh.from_pydata((figure["graded"][:,[0,2,1]]*[1.,-1.,1.]).tolist(),[],cells)
    mesh.update()
    if mesh.validate(verbose=True):
        raise ValueError("Invalid body faces")
    obj = bpy.data.objects.new('Figure',mesh)
    bpy.context.collection.objects.link(obj)
    for name,tint in [('Skin','ffceae'),('Jersey','383854'),('Binding','e9d7bc'),('Elastic','282638')]:
        material = bpy.data.materials.new(name)
        material.diffuse_color = (*[(int(tint[i:i+2],16)/255)**2.2 for i in (0,2,4)],1.)
        if bpy.app.version < (5,0,0):
            material.use_nodes = True
        material.node_tree.nodes['Principled BSDF'].inputs["Base Color"].default_value = material.diffuse_color
        mesh.materials.append(material)
    mesh.polygons.foreach_set('material_index',np.asarray(materials,dtype=np.int32))
    mesh.polygons.foreach_set('use_smooth',np.ones(len(cells),dtype=bool))
    mapping = mesh.uv_layers.new(name='Margins')
    index = np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get('vertex_index',index)
    uv[:,1] = 1.-uv[:,1]
    mapping.uv.foreach_set('vector',uv[index].astype(np.float32).ravel())
    print('Standing fit',len(light),'vertices',sum(len(f)-2 for f in cells),'triangles')
    export_figure(obj,figure,Path(__file__).resolve().parents[3]/'assets/character/foundation.glb')


if __name__=='__main__':
    build()

"""Build the standing fit surface with an integrated athletic top and briefs."""
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).parent))
from cut import fit_arm, spline, export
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

# Extra cloth depth from the sternum to the side seam at 20 mm intervals.
# The centre spans at the fullest level, then returns to the ribs first.
TOP = [
    (1155, 0, 0, 0, 0, 0, 0, 0,0),
    (1177, 0, 1, 2, 3, 2, 1, 0,0),
    (1191, 4, 6,11,16,15, 8, 1,0),
    (1207,15,23,36,42,41,29, 8,0),
    (1227,29,39,54,60,58,43,16,0),
    (1250,39,47,61,68,65,49,18,0),
    (1270,38,44,58,64,62,46,16,0),
    (1294,28,34,46,51,49,35,12,0),
    (1315,17,22,33,37,34,23, 8,0),
    (1339, 8,11,18,21,19,13, 6,0),
    (1364, 2, 3, 6, 8, 8, 7, 3,0),
    (1393, 0, 0, 0, 0, 0, 0, 0,0)]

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
    if TOP[0][0]<h<TOP[-1][0]:
        row = spline(TOP,h)
        # Mirror the inner sample for a flat tangent at the centre seam.
        profile = [(-20,row[1])]+[(20*i,p) for i,p in enumerate(row)]
        lift = np.array([spline(profile,u)[0] for u in x[:,0]])[:,None]
        z = z-lift*ease(0,60,z)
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
    return np.maximum((q-1)*np.minimum(w,r),max(798-h,h-1544))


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


def geometry(step):
    # Use fine cells at finger and toe separations, with a coarser grid
    # on the long, smooth surfaces. Compute one symmetrical half.
    x = np.r_[np.arange(0,76,3.5),np.arange(76,314,step)]
    h = np.r_[np.arange(23,162,step),np.arange(162,670,3.8),np.arange(670,908,step),np.arange(908,1560,3.5)]
    z = np.r_[np.arange(-165,-43,3.5),np.arange(-43,195,step)]
    grid = np.empty((len(x),len(h),len(z)),dtype=np.float32)
    for i,y in enumerate(h):
        grid[:,i,:] = section(x[:,None],y,z[None,:])
    resolve_saddles(grid)
    field = np.concatenate([grid[:0:-1],grid],axis=0)
    x = np.r_[-x[:0:-1],x]
    points,faces = surface(field,0,1,"body")
    for i,coords in enumerate([x,h,z]):
        points[:,i] = np.interp(points[:,i],np.arange(len(coords)),coords)
    return points,faces


def panel_distances(points):
    """Signed garment margin and distance to the elastic in the rest pose."""
    x,h,z = points.T
    x = np.abs(x)
    front = ease(-37.,44.,z)
    band = h-1153+3*bell(x/73)
    scoop = 1316+56*ease(0,82,x)+42*(1-front)*ease(82,0,x)
    armhole = 1251+115*ease(149,85,x)
    strap = 16+9*ease(1390,1342,h)-np.abs(x-(81+9*ease(1350,1410,h)))
    upper = np.minimum(scoop-h,armhole-h)
    neckline = -union(-upper,-strap,18.)
    vest = np.minimum(np.minimum(neckline,band),140-x)
    waist = 965+12*ease(0,155,x)+14*(1-front)-h
    hem = h-708-29*ease(45,163,x)+5*front
    shorts = np.minimum(np.minimum(waist,hem),186-x)
    return np.maximum(vest,shorts),np.where(h>1060,band,waist)


def nail_margins(points,uv):
    # The feet use the elastic channel for the distance to each nail.
    select = points[:,1]<55
    x,y,z = points[select].T
    x,z = foot_local(abs(x),z)
    margin = np.full_like(x,30.)
    for center,tip,width in TOES:
        dx = x-center+1.5
        dz = z-tip+.67*width
        edge = oval(dx,dz,.64*width,.48*width,2.65)
        margin = np.minimum(margin,np.maximum(edge,1.06*width-y))
    uv[select,1] = margin


def split_panels(points,faces):
    # Split only the quads crossed by a fabric edge. The shared cut
    # vertices keep the reference closed and support exact material selection.
    margin,elastic = panel_distances(points)
    vertices = points.tolist()
    coords = np.column_stack((margin,elastic)).tolist()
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
        piece(skin,0)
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
    indices = np.array(faces)
    for _ in range(4):
        tally = np.zeros_like(points)
        count = np.zeros(len(points))
        average = points[indices].mean(axis=1)
        for col in indices.T:
            np.add.at(tally,col,average)
            np.add.at(count,col,1)
        points += .71*(tally/count[:,None]-points)
    points[:,1] = np.maximum(points[:,1],FOOTBED)
    points,faces,materials,uv = split_panels(points,faces)
    points[:,1] -= FOOTBED
    nail_margins(points,uv)
    # A single shell keeps the garment boundaries usable as fitting loops.
    mesh = bpy.data.meshes.new('Figure')
    mesh.from_pydata((points[:,[0,2,1]]*[.001,-.001,.001]).tolist(),[],faces)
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
    mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    mapping = mesh.uv_layers.new(name='Margins')
    index = np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get('vertex_index',index)
    uv[:,1] = 1.-uv[:,1]
    mapping.uv.foreach_set('vector',uv[index].astype(np.float32).ravel())
    print('Standing fit',len(points),len(faces),'bounds',points.min(0),points.max(0))
    export(Path(__file__).resolve().parents[1]/'foundation.glb')


if __name__=='__main__':
    build()

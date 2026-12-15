"""Pattern pieces in millimetres, in the front drawing's right, up, forward frame."""
from math import pi, sin, cos, exp, copysign, atan2
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TAU = 2*pi
SIDES = (-1, 1)
SWATCHES = {
    "Canvas":"e3cab3", "Stone":"cab29e", "Indigo":"534e61", "Ink":"292638",
    "Twill":"414153", "Marine":"393b52", "Knit":"222031", "Lining":"d06b32",
    "Tape":"38303b", "Bound":"221e29", "Brass":"dbb37c", "Alloy":"b7a497",
    "Glove":"37303f", "Hide":"56485a", "Crepe":"96867d", "Rubber":"261f2b",
    "Skin":"ffceae", "Nail":"efac96", "Light":"ffd781", "Glass":"203846"
}


def mix(a,b,t):
    return a+(b-a)*t


def ease(a,b,x):
    t = min(1., max(0., (x-a)/(b-a)))
    return t*t*(3-2*t)


def round_power(x,k):
    return copysign(abs(x)**k,x)


def bell(x):
    return exp(-x*x)


def crease(a,h,folds):
    """Each fold is a short ridge and a narrower valley on its compressed side."""
    amount = 0.
    for angle,height,span,rise,width,depth in folds:
        y = h-height
        if abs(y)>abs(rise)*2+width*3:
            continue
        x = atan2(sin(a-angle),cos(a-angle))/span
        d = (y-rise*x)/width
        # Ease the tensile side into a longer plane before the tuck.
        ridge = bell(d*(1.14 if d<0 else .78))
        amount += depth*bell(x)*(ridge-.87*bell((d+.93)*1.34))
    return amount


def spline(rows,at):
    if at <= rows[0][0]:
        return rows[0][1:]
    for i in range(1,len(rows)):
        if at <= rows[i][0]:
            a,b,c,d = rows[max(i-2,0)],rows[i-1],rows[i],rows[min(i+1,len(rows)-1)]
            t = (at-b[0])/(c[0]-b[0])
            l = (c[0]-b[0])*t*(1-t)
            f = l*(1-t)/(c[0]-a[0])
            g = l*t/(d[0]-b[0])
            return [mix(y,z,t*t*(3-2*t))+f*(z-x)-g*(w-y)
                    for x,y,z,w in list(zip(a,b,c,d))[1:]]
    return rows[-1][1:]


# Pattern height -> standing height in boots. Keep the boot and collar
# anchors fixed while grading the knee, trouser fork and belt together.
HEIGHTS = [(0,0),(240,240),(290,283),(538,491),(755,686),(866,789),
           (1113,1042),(1160,1094),(1244,1201),(1290,1263),(1388,1400),
           (1430,1449),(1480,1492),(1549,1549)]


def fit(x,h,z):
    return Vector((x,-z,spline(HEIGHTS,h)[0]))


def fit_arm(x,h,z):
    # Wrist and elbow have their own path. Moving a pocket across the
    # outline of the hips must not change the length of a finger.
    reach = 1.-ease(925,1400,h)
    return Vector((x+copysign(8*reach,x),-z,h+19-61*reach))


class Pattern:
    def __init__(self, name):
        self.name = name
        self.fit = fit
        self.sections = {}
        self.pieces = {}

    def finish_piece(self,region):
        # Fabric sections combine disconnected parts. Preserve the cut
        # boundaries before merging a sleeve with a jacket of the same dye.
        for cloth,(verts,_,_,_) in self.sections.items():
            pieces = self.pieces.setdefault(cloth,[])
            start = pieces[-1][1] if pieces else 0
            if start<len(verts):
                pieces.append((start,len(verts),region))

    def surface(self,cloth,points,quads,flip):
        verts,faces,uv,edges = self.sections.setdefault(cloth,([],[],[],[]))
        offset = len(verts)
        for x,h,z in points:
            verts.append(self.fit(x,h,z))
            uv.append((z,h))
            edges.append(100.)
        for face in quads:
            faces.append(tuple(offset+i for i in (face[::-1] if flip else face)))

    def grid(self, cloth, nx, ny, point, size=(0,0), hems="", drop=0.):
        """UV is distance along the cut. UV2 holds contact and distance to a sewn edge."""
        verts,faces,uv,edges = self.sections.setdefault(cloth,([],[],[],[]))
        start = len(verts)
        w,l = size
        for j in range(ny+1):
            v = j/ny
            for i in range(nx+1):
                u = i/nx
                edge = min(w*min(u,1-u) if 'x' in hems else 100.,
                           l*min(v,1-v) if 'y' in hems else 100.)
                x,h,z = point(u,v,drop*(1-ease(0,3,edge)))
                verts.append(self.fit(x,h,z))
                uv.append((u*w,v*l))
                edges.append(edge)
                if i and j:
                    k = len(verts)-1
                    faces.append((k-nx-2,k-nx-1,k,k-1))

    def panel(self, cloth, surface, w, h, lift, nx=12, ny=8, hems="xy"):
        # Fold the return under the piece, leaving a raised rolled edge.
        self.grid(cloth,nx,ny,lambda u,v,d: surface(u,v,lift-d),(w,h),hems,min(1.6,lift*.35))
        for along in (True,False):
            for end in (0,1):
                def edge(u,v,d):
                    a,b = (end,u) if along else (u,end)
                    return surface(a,b,mix(-.8,lift-min(1.6,lift*.35),v))
                self.grid(cloth,ny if along else nx,1,edge)

    def cord(self, cloth, line, radius, steps=24, sides=6):
        path = [Vector(line(i/steps)) for i in range(steps+1)]
        axis = (path[1]-path[0]).orthogonal().normalized()
        frame = []
        for i,p in enumerate(path):
            t = (path[min(steps,i+1)]-path[max(0,i-1)]).normalized()
            b = t.cross(axis).normalized()
            axis = b.cross(t).normalized()
            frame.append((p,axis,b))
        def sample(u,v,d):
            p,a,b = frame[round(v*steps)]
            return p+(a*cos(TAU*u)+b*sin(TAU*u))*radius
        self.grid(cloth,sides,steps,sample)

    def clasp(self, surface, w, h, lift, metal="Alloy"):
        # Rounded rectangular frame with a working slot and central bar.
        def rim(t):
            a = TAU*t
            return surface(.5*w*round_power(cos(a),.29),.5*h*round_power(sin(a),.29),lift)
        self.cord(metal,rim,2.1,40,8)
        self.cord(metal,lambda t: surface(w*(t-.5),0,lift),1.8,6)

    def stud(self, cloth, surface, x, y, r, lift):
        def sample(u,v,d):
            a = TAU*u
            return surface(x+r*cos(a)*v,y+r*sin(a)*v,lift+1.6*(1-v**4))
        self.grid(cloth,16,4,sample)

    def make(self):
        all_verts,all_faces = [],[]
        for verts,faces,_,_ in self.sections.values():
            offset = len(all_verts)
            all_verts.extend(verts)
            all_faces.extend([tuple(i+offset for i in f) for f in faces])
        shell = BVHTree.FromPolygons(all_verts,all_faces)
        root = bpy.data.objects.new(self.name,None)
        bpy.context.collection.objects.link(root)
        for cloth,(verts,faces,uv,edges) in self.sections.items():
            mesh = bpy.data.meshes.new(self.name+cloth)
            mesh.from_pydata([v*.001 for v in verts],[],faces)
            mesh.update()
            mat = bpy.data.materials.get(cloth)
            if not mat:
                mat = bpy.data.materials.new(cloth)
                color = SWATCHES[cloth]
                mat.diffuse_color = (*[(int(color[k:k+2],16)/255)**2.2 for k in (0,2,4)],1.)
                if bpy.app.version < (5,0,0):
                    mat.use_nodes = True
                mat.node_tree.nodes['Principled BSDF'].inputs["Base Color"].default_value = mat.diffuse_color
            mesh.materials.append(mat)
            obj = bpy.data.objects.new(mesh.name,mesh)
            bpy.context.collection.objects.link(obj)
            obj.parent = root
            for f in mesh.polygons:
                f.use_smooth = True
            mask = contact(mesh,verts,shell)
            if cloth in ("Marine","Canvas","Twill","Indigo"):
                # Soften isolated triangulation highlights on compressed fabric.
                normals = [v.normal.copy() for v in mesh.vertices]
                neighbors = [[] for _ in normals]
                for edge in mesh.edges:
                    a,b = edge.vertices
                    neighbors[a].append(b)
                    neighbors[b].append(a)
                smoothed = [(n*3+sum((normals[k] for k in adj),Vector())).normalized()
                            for n,adj in zip(normals,neighbors)]
                mesh.normals_split_custom_set_from_vertices(smoothed)
                # Deep valleys hold a short painted shadow even in frontal light.
                for i,adj in enumerate(neighbors):
                    if len(adj)!=4 or edges[i]<4:
                        continue
                    p = verts[i]
                    lengths = [(p-verts[k]).length for k in adj]
                    if min(lengths)<1.5:
                        continue
                    lift = sum((verts[k]-p).dot(smoothed[i]) for k in adj)
                    radial = Vector((p.x,p.y,0))
                    if p.z<1010:
                        radial.x -= copysign(120.,p.x)
                    elif abs(p.x)>165:
                        radial.x -= copysign(202.,p.x)
                    curvature = lift*copysign(1.,smoothed[i].dot(radial))/sum(lengths)
                    mask[i] = min(1.,mask[i]+.20*ease(.018,.169,curvature))
                mask = [(2*m+sum(mask[k] for k in adj))/(2+len(adj)) for m,adj in zip(mask,neighbors)]
            weave = mesh.uv_layers.new(name="Cut")
            shade = mesh.uv_layers.new(name="Seams",do_init=False)
            for loop in mesh.loops:
                i = loop.vertex_index
                u,v = uv[i]
                weave.uv[loop.index].vector = (u,1-v)
                shade.uv[loop.index].vector = (mask[i],1-edges[i])
        print(self.name,len(all_verts),"vertices")
        return root


def contact(mesh,verts,shell):
    # Count distant hits to distinguish the inside of a sleeve or a torso
    # from the exposed cloth. Only nearby objects should darken the cloth.
    mask = []
    for i,p in enumerate(verts):
        n = mesh.vertices[i].normal
        x = n.orthogonal().normalized()
        y = n.cross(x)
        samples = []
        for sign in (1.,-1.):
            count = 0.
            blocked = 0
            start = p+sign*.45*n
            for k in range(10):
                a = k*2.39996323
                ray = n*sign + (x*cos(a)+y*sin(a))*((k+.6)/6)
                hit = shell.ray_cast(start,ray,330.)[3]
                if hit is not None:
                    blocked += 1
                    count += 1.-ease(1.,50.,hit)
            samples.append((blocked,count*.1))
            if blocked==0:
                break
        mask.append(min(samples)[1])
    neighbors = [[] for _ in mask]
    for edge in mesh.edges:
        a,b = edge.vertices
        neighbors[a].append(b)
        neighbors[b].append(a)
    return [(3*m+sum(mask[k] for k in adj))/(3+len(adj)) for m,adj in zip(mask,neighbors)]


def export(path):
    if '--' in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[sys.argv.index('--')+1]).resolve()))
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=False,
                              export_morph=False,export_tangents=False,export_skins=True,
                              export_vertex_color="ACTIVE",export_influence_nb=8)

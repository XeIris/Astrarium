"""Astrarium portrait study. Run in Blender background mode, see docs/character-art.md."""
import math
import os
import sys
from math import pi, sin, cos, sqrt, exp
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'wardrobe/source'))
import retopo as topo

# The front drawing uses y down, with the eye line at the origin. In Blender
# the nose points towards -Y, which becomes +Z in Godot.
UNIT = 0.00076
TAU = 2 * pi


def mix(a, b, t):
    return a + (b - a) * t


def smooth(a, b, x):
    t = min(1., max(0., (x - a) / (b - a)))
    return t*t*(3-2*t)


def curve(values, x):
    """Cubic interpolation on unevenly spaced profile stations."""
    if x <= values[0][0]:
        return values[0][1]
    for i, (b, v) in enumerate(values[1:]):
        if x <= b:
            a, u = values[i]
            c, w = values[max(0, i-1)]
            d, q = values[min(i+2, len(values)-1)]
            t = (x-a)/(b-a)
            return mix(u, v, t*t*(3-2*t)) + t*(1-t)*(b-a)*(
                (v-w)/(b-c)*(1-t) - (q-u)/(d-a)*t)
    return values[-1][1]


def blender(p):
    x, y, z = p
    return Vector((x, -z, -y))*UNIT


class Part:
    """One material in Godot. Each key stores a complete alternative pose."""
    def __init__(self, name, color):
        self.name = name
        self.color = color
        self.vertices = []
        self.uv = []
        self.faces = []
        self.shapes = {}
        self.patches = []

    def grid(self, nx, ny, sample, poses=(), flip=False, group=None, weight=1.):
        start = len(self.vertices)
        for key in poses:
            if key not in self.shapes:
                self.shapes[key] = self.vertices.copy()
        for j in range(ny+1):
            for i in range(nx+1):
                u, v = i/nx, j/ny
                p = blender(sample(u, v, ''))
                self.vertices.append(p)
                self.uv.append((u, 1-v))
                for key, points in self.shapes.items():
                    points.append(blender(sample(u, v, key)) if key in poses else p)
                if i and j:
                    k = start + j*(nx+1)+i
                    f = (k-nx-2, k-1, k, k-nx-1)
                    self.faces.append(f[::-1] if flip else f)
        own = (start,'rows'),(start,'cols')
        self.patches.append((np.arange(start,len(self.vertices)).reshape(ny+1,nx+1),
                             [g or k for g,k in zip(group or own,own)],weight))

    def stitch(self):
        # Join coincident grid boundaries once in the rest pose. Remap
        # expression keys together so a blink cannot split the center seam.
        lookup = {}
        remap = []
        keep = []
        for i, position in enumerate(self.vertices):
            key = tuple(round(x, 7) for x in position)
            if key not in lookup:
                lookup[key] = len(keep)
                keep.append(i)
            remap.append(lookup[key])
        self.patches = [(np.array(remap)[ids],group,weight) for ids,group,weight in self.patches]
        self.faces = [tuple(dict.fromkeys(remap[i] for i in f)) for f in self.faces]
        self.faces = [f for f in self.faces if len(f) >= 3]
        self.vertices = [self.vertices[i] for i in keep]
        self.uv = [self.uv[i] for i in keep]
        for key, values in self.shapes.items():
            self.shapes[key] = [values[i] for i in keep]

    def face_out(self):
        # A lock mirrored to the other temple winds backwards. The signed
        # volume about the skull tells a tube or a cap from its inside.
        root = list(range(len(self.vertices)))
        def find(i):
            while root[i]!=i:
                root[i] = root[root[i]]
                i = root[i]
            return i
        for f in self.faces:
            for i in f[1:]: root[find(i)] = find(f[0])
        centre = blender((0.,-30.,-25.))
        volume = {}
        for f in self.faces:
            a,*rest = [self.vertices[i]-centre for i in f]
            key = find(f[0])
            for b,c in zip(rest,rest[1:]):
                volume[key] = volume.get(key,0.)+a.dot(b.cross(c))
        self.faces = [f[::-1] if volume[find(f[0])]<0 else f for f in self.faces]

    def make(self):
        if self.name in ('Hair','Fringe'): self.face_out()
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        tex = mesh.uv_layers.new(name="Surface")
        for loop in mesh.loops:
            tex.data[loop.index].uv = self.uv[loop.vertex_index]
        mat = bpy.data.materials.new(self.name)
        mat.diffuse_color = (*[float(int(self.color[i:i+2],16)/255)**2.2 for i in (0,2,4)], 1.)
        if bpy.app.version < (5, 0, 0):
            mat.use_nodes = True
        mat.node_tree.nodes.get('Principled BSDF').inputs["Base Color"].default_value = mat.diffuse_color
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        for f in mesh.polygons:
            f.use_smooth = True
        if self.shapes:
            obj.shape_key_add(name="Basis")
            for key, points in self.shapes.items():
                sk = obj.shape_key_add(name=key, from_mix=False)
                for pt, co in zip(sk.data, points):
                    pt.co = co
        if self.name == 'Face':
            # Transfer the normal of a smooth cheek envelope, leaving the
            # sculpted lip and bridge silhouette intact under raking light.
            normals = []
            for p in mesh.vertices:
                x, z, y = p.co / UNIT
                n = Vector((x/101, (z+21)/134, y/152))
                amount = .22*smooth(15.,60.,z)*(1.-.72*exp(-(x/18.)**2))
                # The two dents beside the septum shade as nostrils. Skip them.
                amount *= 1.-exp(-(x/17.)**2-((y+45.)/9.)**2)
                normals.append(n.normalized().lerp(p.normal,amount).normalized())
            mesh.normals_split_custom_set_from_vertices(normals)
        return obj


    def reduce(self,obj,tolerance):
        """Replace the drafted mesh, keeping its normals, UVs and expressions.

        Patches with a group share their stations, so stitched seams stay closed.
        """
        mesh = obj.data
        poses = np.stack([np.array(v,dtype=float) for v in (self.vertices,*self.shapes.values())],1)
        kept = {}
        for ids,group,weight in self.patches:
            for axis,key in enumerate(group):
                rows = poses[ids if axis==0 else ids.T]
                kept.setdefault(key,[]).append(weight*rows.reshape(len(rows),-1,3))
        kept = {k:topo.stations(np.concatenate(v,1),tolerance*UNIT) for k,v in kept.items()}
        tris = []
        for ids,group,_ in self.patches:
            rows,cols = [kept[k] for k in group]
            cell = ids[np.ix_(rows,cols)].ravel()[topo.quads(len(rows),len(cols))]
            tris.append(topo.triangles(cell))
        tris = np.concatenate(tris)
        a,b,c = tris.T
        tris = tris[(a!=b)&(b!=c)&(a!=c)]
        normal = np.zeros((len(mesh.vertices),3),dtype=np.float32)
        loops = np.empty(len(mesh.loops),dtype=np.int32)
        mesh.loops.foreach_get("vertex_index",loops)
        corner = np.empty(len(loops)*3,dtype=np.float32)
        mesh.corner_normals.foreach_get("vector",corner)
        normal[loops] = corner.reshape(-1,3)
        p = poses[tris,0]
        face = np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])
        back = (face*normal[tris].sum(1)).sum(1)<0
        tris[back] = tris[back][:,::-1]
        layers = {}
        for layer in mesh.uv_layers:
            uv = np.empty(len(loops)*2,dtype=np.float32)
            layer.uv.foreach_get("vector",uv)
            values = np.zeros((len(mesh.vertices),2),dtype=np.float32)
            values[loops] = uv.reshape(-1,2)
            layers[layer.name] = values
        used,tris = np.unique(tris,return_inverse=True)
        tris = tris.reshape(-1,3)
        out = bpy.data.meshes.new(self.name)
        out.from_pydata(poses[used,0].tolist(),[],tris.tolist())
        out.update()
        out.polygons.foreach_set("use_smooth",np.ones(len(tris),dtype=bool))
        for name,values in layers.items():
            out.uv_layers.new(name=name,do_init=False).uv.foreach_set("vector",values[used][tris.ravel()].ravel())
        out.materials.append(mesh.materials[0])
        out.normals_split_custom_set_from_vertices(normal[used].tolist())
        result = bpy.data.objects.new(self.name,out)
        bpy.context.collection.objects.link(result)
        if self.shapes:
            result.shape_key_add(name="Basis")
            for k,key in enumerate(self.shapes):
                block = result.shape_key_add(name=key,from_mix=False)
                block.data.foreach_set("co",poses[used,k+1].astype(np.float32).ravel())
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.meshes.remove(mesh)
        result.name = out.name = self.name
        self.count = len(self.faces),len(tris)
        return result


# Chord error in drawing units, 0.76 mm. Strokes lie .3 above the skin.
TOLERANCE = {'Waterline':0.,'Face':.32,'Hair':1.35,'Fringe':.8,'Ears':.3,'Pin':.5,'Stud':.25,
             'Neck':.5,'Rib':.6,'Lining':.6,'Canvas':.6,'Edge':.4}


def part(name, col):
    parts[name] = Part(name, col)
    return parts[name]


def oval(dst, center, radii, steps=20):
    def sample(u, v, _):
        a, b = TAU*u, (v-.5)*(pi-.001)
        return Vector(center)+Vector((radii[0]*sin(a)*cos(b), radii[1]*sin(b), radii[2]*cos(a)*cos(b)))
    dst.grid(steps, steps//2, sample)


# y, temple or jaw half-width, face depth before relief, ear plane, back depth
SECTIONS = [
    (-169, .4, -23, -24, -25), (-167, 20, -3, -24, -48), (-161, 40, 22, -24, -74),
    (-143, 74, 59, -24, -103), (-116, 96, 94, -24, -128),
    (-75, 106, 115, -23, -146), (-46, 105, 120, -23, -148),
    (-26, 103, 117, -23, -146), (0, 102, 107, -24, -142),
    (20, 99, 105, -20, -132), (37, 92, 105, -14, -112),
    (49, 84, 104, -6, -85), (60, 74, 103, 3, -59),
    (72, 63, 102, 17, -25), (81, 53, 100, 34, 6),
    (91, 39, 98, 52, 32), (101, 23, 98, 68, 57),
    (107, 12, 96, 80, 73), (109.5, 6, 94, 86, 82),
    (110.2, .1, 90, 89.9, 89.8)]
WIDTH, PLANE, TEMPLE, BACK = [[(r[0],r[k]) for r in SECTIONS] for k in range(1,5)]
BRIDGE = [(-42,0),(-24,2),(-8,4.6),(4,5),(12,7.4),(21,13.2),(28,18.8),(33,23.),(35,23.6),
          (38,21.8),(43,16),(48,11.4),(54,9),(61,7)]
# Two shallow lips with the crease between them, then a small hollow and a
# rounded chin. One tall step here reads as a beak from the side.
LIPS = [(49,0),(56,.4),(60,1.),(63.5,2.5),(66,3.1),(68,1.7),(70.5,2.6),
        (73,2.7),(77,1.2),(82,.1),(88,.3),(95,1.6),(101,2.),(106,.9),(110,0)]


def eye_plane(x,y):
    # An orbital surface independent of the skull. The outer corner turns
    # away more steeply than the center, with a slight downward rake.
    dx = x-48.7
    return 98. - .255*dx - .0055*dx*dx - .17*y - .008*y*y


def depth(x, y):
    x = abs(x)
    a = min(1., x/curve(WIDTH,y))
    temple = curve(TEMPLE,y)
    # Keep the malar plane broad across the front. The turn towards the
    # ear starts outside the socket, then blends into the narrower jaw.
    flat = smooth(-75.,-18.,y)*(1.-smooth(53.,106.,y))
    arc = mix(a*a, a**4.4, .85*flat)
    base = mix(temple,curve(PLANE,y),sqrt(max(0.,1.-arc)))
    base += 2.3*exp(-((x-33)/27)**2-((y-60)/26)**2)
    base += 3.3*exp(-((x-24)/15)**2-((y-86)/17)**2)
    base += 3.*exp(-((x-62)/22)**2-((y-26)/22)**2)
    orbit = smooth(3.,25.,x)*(1.-smooth(75.,95.,x))
    orbit *= smooth(-26.,-7.,y)*(1.-smooth(8.,23.,y))
    rim = eye_plane(x,y) + 2.86 + 1.12*smooth(0.,-8.,y)
    base = mix(base,rim,orbit)
    bridge = curve(BRIDGE,y)*exp(-(x/(10.5+3.*exp(-((y-42)/9.)**2)))**2)
    ridge = mix(bridge,5.2*exp(-(x/17.)**2),smooth(47.,61.,y))
    detail = ridge*(1.-smooth(65.,92.,y))+curve(LIPS,y)*exp(-(x/17.)**2)
    return mix(base+detail,temple,smooth(.98,1.,a))


def eyelid(t, top, key):
    wave = max(0., sin(pi*t))**.78
    line = 3.5-5.1*t
    opened = line+(-9.75 if top else 6.8)*wave
    if key.startswith('Blink'):
        return line+6.55*wave
    if key == 'Smile':
        return opened-(.6 if top else 2.5)*wave
    if key == 'LookDown':
        return opened+(4.8 if top else 1.2)*wave
    if key == 'LookUp':
        return opened-(2.8 if top else .7)*wave
    return opened


def aperture(t):
    return 25.+50.*t


def head():
    face = part('Face', 'ffdac4')
    # The eye loops terminate at the canthi. The gap between the top
    # and bottom rows remains open even when the irises are removed.
    outer = math.asin(aperture(1.)/102.)
    def height(edge, v):
        return mix(edge, SECTIONS[0 if top else -1][0], .5-.5*cos(pi*v))

    def pole(top):
        p = SECTIONS[0 if top else -1]
        return 0,p[0],p[3]

    for sign in [-1,1]:
        blink = 'BlinkL' if sign == 1 else 'BlinkR'
        for top in [True,False]:
            def surface(u,v,key):
                if u < .25:
                    x0 = aperture(0.)*(u/.25)**1.22
                elif u <= .75:
                    x0 = aperture((u-.25)*2)
                else:
                    x0 = 102*sin(mix(outer,pi*.5,(u-.75)*4))
                t = min(1.,max(0.,(u-.25)*2))
                edge = eyelid(t,top,key)
                if v == 1: return pole(top)
                y = height(edge, v)
                # Match the exact lip of the socket at v=0, then transition to
                # the full skull section outside the eyelids.
                x = x0*curve(WIDTH,y)/102.
                x = mix(x0,x,max(smooth(0.,.25,v),smooth(aperture(1.),102.,x0)))
                if key == 'Smile':
                    y -= 4.*smooth(4,24,x)*exp(-((y-68)/14)**2-((x-22)/18)**2)
                return sign*x,y,depth(x,y)
            face.grid(64,36 if top else 83,surface,(blink,'Smile','LookDown','LookUp'),(sign<0)^top,
                      ('crown' if top else 'jaw','front'))
        eyes(sign,blink)
        ear(sign)
    def rear(u,v,_):
        if v == 1: return pole(top)
        y = height(eyelid(1.,top,""),v)
        a = u*pi
        return curve(WIDTH,y)*cos(a), y, mix(curve(TEMPLE,y),curve(BACK,y),sin(a))
    for top in [True,False]:
        face.grid(68,36 if top else 83,rear,flip=top,group=('crown' if top else 'jaw','rear'),weight=.3)
    face.stitch()
    mouth()


def eyes(sign,blink):
    white, iris, liner = parts['Sclera'],parts['Iris'],parts['Liner']
    def sclera(u,v,_):
        x = 22.+55.*u
        y = -14.+27.*v
        return sign*x,y,eye_plane(x,y)
    white.grid(40,22,sclera,flip=sign<0)
    def disc(u,v,key):
        x = 48.7+12.3*(2*u-1)
        y = -.25+13.1*(2*v-1)
        x += sign*{'LookLeft':-10,'LookRight':10}.get(key,0.)
        y += {'LookDown':6.,'LookUp':-5.}.get(key,0.)
        r2 = (2*u-1)**2 + (2*v-1)**2
        return x*sign,y,eye_plane(x,y)+1.8-.35*min(1.,r2)
    iris.grid(28,24,disc,('LookLeft','LookRight','LookDown','LookUp'),sign<0)
    keys = (blink,'Smile','LookDown','LookUp')
    for top in [True,False]:
        def rim(t,v,key):
            x = aperture(t)
            y = eyelid(t,top,key)
            # Short skin return hides the gap between the iris and the lid in profile.
            return sign*x,y,mix(depth(x,y),eye_plane(x,y)-.3,v)
        parts['Waterline'].grid(32,1,rim,keys)
        def lash(t,v,key):
            x = aperture(t)
            w = sin(pi*t)**.65
            y = eyelid(t,top,key)
            if top:
                y -= (v-.2)*(.32+w*(3.9+4.0*t))
            else:
                y += (v-.5)*(.08+w*(.45+1.18*t))
            return sign*x,y,depth(x,y)+(.6+1.55*(1.-v) if top else .54)
        (liner if top else parts['Umber']).grid(46,3,lash,keys)
    for i in range(6):
        t = .54+.084*i
        def wing(u,v,key):
            x = aperture(t)+u*(2.5+1.45*i)
            y = eyelid(t,True,key)-1.5-u*(8.-i*.8)+2.*u*(1-u)
            y += (v-.5)*(1.7+i*.41)*(1-u)**1.5
            return sign*x,y,depth(x,y)+1.4
        liner.grid(9,2,wing,keys)
    for t in [.32,.56,.72,.83,.91]:
        def fine(u,v,key):
            x = aperture(t)+u*(t-.45)*7.
            y = eyelid(t,False,key)+u*3.6+(v-.5)*.82*(1-u)
            return sign*x,y,depth(x,y)+.5
        parts['Umber'].grid(6,1,fine,keys)
    def fold(u,v,key):
        t = .05+.9*u
        x = aperture(t)
        y = eyelid(t,True,key)-6.-2.8*sin(u*pi)+(v-.5)*sin(pi*u)*.98
        return sign*x,y,depth(x,y)+.58
    parts['Crease'].grid(36,1,fold,keys)
    eyebrows(sign,parts['Brow'])


def eyebrows(sign,dst,extra=()):
    # Follow the forehead at every pose. Raising a strip at constant
    # depth pushes the inner end into the slope below the hairline.
    def brow(u,v,key):
        x = 18.+57*u
        y = curve([(0,-22),(.33,-28),(.66,-30),(1,-28)],u)
        y += (v-.5)*max(.1,5.*(1.-u**2.6)*smooth(0,.08,u))
        if key == 'Focus':
            y += 5.-11.*u
        if key == 'Smile':
            y -= 3.*(1.-u)
        if key == ('CornerL' if sign>0 else 'CornerR'):
            y -= 4.6*exp(-((x-36)/29)**2)
        if key == 'Part':
            y -= 3.*exp(-((x-36)/29)**2)
        return sign*x,y,depth(x,y)+.75
    dst.grid(35,3,brow,('Focus','Smile')+extra)


def mouth():
    def lips(u,v,key):
        t = u*2-1
        x = t*(27.5+(2. if key=='Smile' else 0.))
        y = 68.-(6.8 if key=='Smile' else 3.15)*t*t+.2*exp(-((abs(t)-.55)/.20)**2)
        y += (v-.5)*(1.12+.9*abs(t)**4)*smooth(1.,.9,abs(t))
        return x,y,depth(x,y)+1.05
    parts['Mouth'].grid(54,2,lips,('Smile',))


def ear_point(sign, a, r, relief=0.):
    u, v = r*cos(a), r*sin(a)
    h = 6.*exp(-((r-.83)/.15)**2)+relief
    x = 103+11*u*(1.-.30*v)-4*v+.62*h+4.*(1.-r)
    return sign*x, 22.+27*v, -9.-20*u*(1.-.26*v)+6*v+h


def ear_lines(sign, crease):
    for angle, end, radius in [(-2.,1.78,.52),(-2.3,.46,.29)]:
        def helix(u,v,_):
            a = mix(angle,end,u)
            r = radius+.11*sin(2*a)+.109*(v-.5)*sin(pi*u)
            return ear_point(sign,a,r,4.6)
        crease.grid(25,2,helix)


def ear(sign):
    parts['Ears'].grid(44,17,lambda u,v,_: ear_point(sign,TAU*u,.001+.999*v),flip=sign>0)
    ear_lines(sign,parts['Crease'])
    oval(parts['Stud'],(107*sign,42,4),(2.9,3.0,2.9))


def bust():
    for name, rows in [
        ('Neck',[(37,43,50,-12),(83,48,61,-9),(115,46,55,-8),(135,42,47,-12),(158,43,46,-16),
                 (182,45,45,-16),(196,47,47,-15),(212,58,51,-12)]),
        ('Rib',[(176,43,43,-14),(179,55,54,-14),(184,57,56,-14),(202,66,63,-15),(213,88,68,-12),
                (228,137,75,-8),(240,174,81,-6),(252,190,84,-6),(282,207,94,0),(329,213,110,5)]),
        ('Piping',[(180,56.4,56.4,-14),(182,57.6,57.6,-14),(184,57.6,57.6,-14)])]:
        obj = part(name,dict(Neck='eab59f',Rib='1c2130',Piping='cc7546')[name])
        def loft(u,v,_):
            t = v*(len(rows)-1)
            i = min(int(t),len(rows)-2)
            y,w,d,z = [mix(a,b,t-i) for a,b in zip(rows[i],rows[i+1])]
            return w*sin(TAU*u), y+sin(pi*u*2)**2*5, z+d*cos(TAU*u)
        obj.grid(72,len(rows)-1,loft)
    # Raised lining sweeps around the neck, with an open notch at the throat.
    inner = part("Lining","ae4e2a")
    outer = part("Canvas","d8cabc")
    edge = part("Edge","493733")
    for sign in (-1,1):
        def collar(u, v, key, margin=0):
            spread = .25+.57*(1.-v)**1.45
            a = mix(spread,pi,u)
            radius = mix(108.,84.,v) + margin
            return (sign*radius*sin(a),mix(169.+17.*cos(a)-12.*sin(a)**2,267.+19.*cos(a),v),
                    radius*cos(a)-13.)
        inner.grid(40,8,collar)
        outer.grid(40,8,lambda u,v,k: collar(u,v,k,4.))
        edge.grid(40,2,lambda u,v,k: collar(u,0,k,4*v))
        edge.grid(2,28,lambda u,v,k: collar(0,v,k,4*u))


parts = {}
if __name__ == '__main__':
    target = Path(__file__).resolve().parents[3]/'assets/character/terrace.glb'
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.file_preview_type = "NONE"
    for name,color in [('Liner','27161e'),('Brow','40262a'),('Crease','b16554'),
                       ('Mouth','60252a'),('Sclera','fff0e4'),
                       ('Iris','e69426'),('Waterline','9f5548'),('Umber','5a2822'),
                       ('Ears','ecad95'),('Stud','f6bd67')]:
        part(name,color)
    head()
    bust()
    sys.path.insert(0,str(Path(__file__).parent))
    import bob
    bob.build(part, oval, UNIT)
    objects = {name: obj.make() for name,obj in parts.items()}
    bob.bake_contact([objects['Hair'],objects['Fringe']],UNIT)
    for name,obj in objects.items():
        parts[name].reduce(obj,TOLERANCE.get(name,.12))
        print("  %-10s %6d quads to %6d triangles"%(name,*parts[name].count))
    print("Head",sum(p.count[1] for p in parts.values()),"triangles")
    if '--' in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(sys.argv[sys.argv.index('--')+1]))
    bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_animations=False,
                              export_morph=True,export_morph_normal=False,export_tangents=False)
    print("Terrace:", len(parts), "parts in", target)

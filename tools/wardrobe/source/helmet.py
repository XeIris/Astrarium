"""The pressure suit's helmet. It is rigid and turns with the head, so it skips the tailor.

The shell is drawn on a chart of angle about the head and height. One ring of the grid
is the visor's edge, so that edge is smooth however few triangles there are. Standing
metres, +z forward. Clearances are over her hair, which reaches 157 mm to the side,
122 mm forward and 169 mm back of the neck's axis.
"""
from math import cos, pi, sin

import numpy as np

import retopo as topo
from cut import TAU, round_power, spline
from grade import FOOTBED
from joints import BONES

# Height, half-width, depth in front and behind.
SHELL = [(1.449,.107,.094,.120),(1.462,.120,.099,.137),(1.482,.143,.109,.160),(1.512,.158,.121,.177),
         (1.552,.166,.132,.184),(1.592,.169,.138,.183),(1.632,.167,.139,.176),(1.668,.158,.134,.162),
         (1.700,.140,.121,.140),(1.728,.112,.098,.110),(1.748,.076,.067,.074),(1.759,.040,.035,.038),(1.763,.003,.003,.003)]
LOW,TOP = SHELL[0][0],SHELL[-1][0]
MIDDLE,TALL,WIDE = 1.587,.092,1.44
KEYS = ("graded","normal","uv","edges","mask","bind","weights","drape","fold")
PARTS = ("Dome","Liner","Visor","Crest","Seal")


def shell(a,h,d=0.):
    w,front,back = spline(SHELL,min(max(h,LOW),TOP))
    z = (front if cos(a)>0 else back)*round_power(cos(a),.94)
    p = np.array((w*round_power(sin(a),.94),h,z))
    return p+outward(a,h)*d if d else p


def outward(a,h):
    e = 1e-3
    if h>TOP-.0015: return np.array((0.,1.,0.))
    along = shell(a+e,h)-shell(a-e,h)
    up = shell(a,min(h+e,TOP))-shell(a,max(h-e,LOW))
    n = np.cross(along,up)
    return n/max(np.linalg.norm(n),1e-12)


def edge(turn):
    """The visor's outline on the chart: a rounded rectangle, wider than tall."""
    c,s = cos(turn),sin(turn)
    return WIDE*round_power(c,.62),MIDDLE+TALL*round_power(s,.66)


def frame(turn):
    """Where the shell's grid ends in the same direction: the skirt, the crown or behind."""
    c,s = cos(turn),sin(turn)
    k = 1./max(abs(c),abs(s))
    return pi*c*k,(MIDDLE+(TOP-MIDDLE)*s*k if s>0 else MIDDLE+(MIDDLE-LOW)*s*k)


class Piece:
    def __init__(self):
        self.points,self.normals,self.uv,self.tris = [],[],[],[]

    def grid(self,rows,cols,at,inside=False):
        """`at(v,u)` gives a point and its normal."""
        start = len(self.points)
        for j in range(rows+1):
            for i in range(cols+1):
                p,n = at(j/rows,i/cols)
                self.points.append(p)
                self.normals.append(-n if inside else n)
                self.uv.append((600.*i/cols,300.*j/rows))
        for j in range(rows):
            for i in range(cols):
                a = start+j*(cols+1)+i
                for tri in ((a,a+1,a+cols+2),(a,a+cols+2,a+cols+1)):
                    p = [self.points[k] for k in tri]
                    n = np.cross(p[1]-p[0],p[2]-p[0])
                    if np.linalg.norm(n)<1e-10: continue
                    self.tris.append(tri if n@sum(self.normals[k] for k in tri)>0 else tri[::-1])

    def cord(self,line,radius,steps,sides=8,closed=True):
        path = np.array([line(i/steps) for i in range(steps+1)])
        around = np.roll(path[:-1],-1,0)-np.roll(path[:-1],1,0) if closed else np.gradient(path,axis=0)
        if closed: around = np.vstack((around,around[:1]))
        middle = path[:-1].mean(0)
        def at(v,u):
            i = round(v*steps)
            t = topo.unit(around[i][None])[0]
            a = np.cross(t,path[i]-middle)
            a = a/np.linalg.norm(a)
            b = np.cross(a,t)
            n = a*cos(TAU*u)+b*sin(TAU*u)
            return path[i]+n*radius,n
        self.grid(steps,sides,at)

    def finish(self,flat):
        points,normals = np.array(self.points),np.array(self.normals)
        points[:,1] -= FOOTBED
        n = len(points)
        weights = np.zeros((n,len(BONES)))
        weights[:,list(BONES).index("Head")] = 1.
        return {"graded":points,"normal":topo.unit(normals),"uv":np.array(self.uv),"edges":np.full(n,100.),
                "mask":np.zeros(n),"weights":weights,"drape":np.zeros((n,2)),"fold":np.tile(flat,(n,1)),
                "bind":np.column_stack(((points[:,1]+FOOTBED)*.5,.5+points[:,0],.5+points[:,2])),
                "tris":np.array(self.tris)}


def helmet(flat):
    """Arrays for each part, as tailor() returns them. `flat` is the fold map's blank texel."""
    parts = {name:Piece() for name in PARTS}
    def around(lift):
        def at(v,u):
            turn = TAU*u
            (a,h),(b,k) = edge(turn),frame(turn)
            v = v**.85
            a,h = a+(b-a)*v,h+(k-h)*v
            return shell(a,h,lift),outward(a,h)
        return at
    parts["Dome"].grid(20,104,around(0.))
    parts["Liner"].grid(12,72,around(-.005),True)
    def pane(v,u):
        a,h = edge(TAU*u)
        a,h = a*v,MIDDLE+(h-MIDDLE)*v
        return shell(a,h,.0005),outward(a,h)
    parts["Visor"].grid(9,80,pane)
    parts["Liner"].cord(lambda t: shell(*edge(TAU*t),.0012),.0046,104)
    # A stripe over the crown from the brow to the nape, in the suit's trim.
    def ridge(v,u):
        x = .0085*(2*u-1)
        climb = [(0.,1.690),(.36,TOP-.0006),(.40,TOP-.0006),(1.,1.500)]
        for (a,b),(c,d) in zip(climb,climb[1:]):
            if v<=c or c==1.: break
        h = b+(d-b)*(v-a)/(c-a)
        back = v>.38
        w = spline(SHELL,h)[0]
        turn = min(1.,abs(x)/max(w,.0095))**(1/.94)
        a = np.arcsin(turn)*(1 if x>=0 else -1)
        if back: a = pi-a
        p = shell(a,h,.0013)
        if h>TOP-.003: p[0] = x
        return p,outward(a,h)
    parts["Crest"].grid(44,3,ridge)
    for s in (-1,1):
        a,h = s*1.93,1.572
        centre,n = shell(a,h,.001),outward(a,h)
        up = np.array((0.,1.,0.))-n*n[1]
        up /= np.linalg.norm(up)
        side = np.cross(up,n)
        def pod(radius,lift,dome):
            def at(v,u):
                spoke = side*cos(TAU*u)+up*sin(TAU*u)
                # A flat face with a rolled edge, down to the shell.
                face = min(1.,v/.82)
                drop = max(0.,(v-.82)/.18)
                p = centre+spoke*radius*(.90*face+.10*sin(.5*pi*drop))+n*(lift+dome*(1-face*face)-(lift+.010)*(1-cos(.5*pi*drop)))
                return p,topo.unit((n*(1.-.9*drop)+spoke*(.12*face+drop))[None])[0]
            return at
        parts["Dome"].grid(9,32,pod(.027,.009,.0012))
        parts["Seal"].grid(7,24,pod(.0115,.0125,.0010))
        parts["Crest"].cord(lambda t: centre+n*.0098+.0195*(side*cos(TAU*t)+up*sin(TAU*t)),.0014,40,6)
    # The skirt and its locking ring.
    parts["Seal"].cord(lambda t: shell(TAU*t,LOW+.003,.0022),.0050,88)
    parts["Liner"].cord(lambda t: shell(TAU*t,LOW-.0005+.0,-.0035),.0032,72)
    return {name:piece.finish(flat) for name,piece in parts.items()}

"""Terrace bob in the same drawing coordinates as terrace.py."""
from math import sin, cos, pi
from mathutils import Vector

TAU = 2*pi


def ease(a, b, value):
    u = max(0., min(1., (value-a)/(b-a)))
    return u*u*(3.-2.*u)


def spline(points, t):
    u = t*(len(points)-1)
    i = min(int(u), len(points)-2)
    a, b, c, d = (points[max(0,min(len(points)-1,j))] for j in (i-1,i,i+1,i+2))
    s = u-i
    return b+(c-a)*(.5*s)+(2*a-5*b+4*c-d)*(.5*s*s)+(-a+3*b-3*c+d)*(.5*s**3)


def tube(obj, path, radius, count=32, sides=6):
    """A fine loose strand or wire. Parallel transport avoids flips at a curl."""
    pts = [path(i/count) for i in range(count+1)]
    axes = []
    for i,p in enumerate(pts):
        tangent = (pts[min(count,i+1)]-pts[max(0,i-1)]).normalized()
        if not i:
            a = tangent.orthogonal().normalized()
        else:
            a = previous.rotation_difference(tangent) @ a
        axes.append((a,tangent.cross(a)))
        previous = tangent

    def point(u,v,_):
        i = round(v*count)
        a,b = axes[i]
        return pts[i]+(sin(TAU*u)*a+cos(TAU*u)*b)*radius(v)
    # A strand is read as a line against the sky, so hold its curve closely.
    obj.grid(sides,count,point,weight=2.4)


def comb(obj, count, surface, across=9, along=40):
    """Share a continuous UV strip across the part, including the split tips."""
    strip = 'comb',len(obj.vertices)
    for lock in range(count):
        start = len(obj.vertices)
        obj.grid(across,along,lambda u,v,_: surface(lock,u,v),group=(strip,None))
        for i in range(start,len(obj.uv)):
            u,v = obj.uv[i]
            obj.uv[i] = lock+u,v


# The guides leave an off-center part at different heights and depths.
# The long bank flows over the pin, the short bank breaks over the right brow.
FRONT = [
    [(9,-179,-37),(-36,-184,-30),(-94,-155,-23),(-137,-120,-19),(-152,-66,-19),(-151,-29,-38),(-151,2,-68),(-147,43,-99)],
    [(13,-181,-2),(-26,-194,12),(-85,-164,30),(-123,-130,45),(-143,-77,43),(-154,-41,7),(-153,-19,-28),(-147,6,-59)],
    [(16,-177,23),(-19,-184,60),(-67,-165,89),(-97,-121,104),(-117,-82,90),(-141,-52,66),(-168,-29,30),(-183,-48,7)],
    [(21,-168,50),(-5,-180,85),(-47,-150,121),(-77,-108,136),(-102,-72,120),(-135,-44,84),(-162,-27,42),(-178,-28,12)],
    [(26,-154,76),(7,-160,109),(-28,-135,146),(-56,-85,151),(-78,-57,126),(-100,-30,99),(-128,-13,70),(-151,4,28)],
    [(31,-139,94),(13,-151,128),(-5,-119,154),(-18,-79,151),(-30,-53,138),(-49,-35,126),(-71,-22,113),(-105,-16,78)],
    [(33,-128,102),(21,-134,135),(15,-102,155),(13,-67,146),(9,-38,135),(4,-17,126),(-7,2,119),(-24,14,116)],
    [(35,-127,102),(34,-135,133),(30,-105,146),(25,-74,138),(22,-45,129),(17,-27,122),(8,-9,118),(-4,2,115)],
    [(37,-139,92),(56,-143,121),(68,-110,131),(75,-75,121),(83,-45,117),(82,-26,103),(91,-12,93),(90,13,83)],
    [(35,-153,71),(74,-157,92),(96,-128,112),(110,-87,101),(116,-42,93),(112,12,86),(93,43,82),(67,56,91)],
    [(28,-167,44),(69,-172,57),(108,-148,72),(128,-101,70),(146,-53,60),(153,-3,63),(149,34,75),(119,68,72)],
    [(22,-178,7),(62,-176,16),(111,-150,36),(135,-110,25),(153,-62,4),(158,-9,2),(171,29,-14),(185,41,-26)]
]
FRONT = [[Vector(p) for p in row] for row in FRONT]
SPLITS = [.64,.62,.65,.68,.72,.6,.59,.31,.35,.55,.55,.58]


def fringe_point(i,u,v,relief=1.):
    paths = [spline(row,v) for row in FRONT]
    # Extend the last tangent by half a lock so the ends stay rounded.
    paths = [2*paths[0]-paths[1]]+paths+[2*paths[-1]-paths[-2]]
    width = 1.-.998*ease(SPLITS[i],1.,v)
    p = spline(paths,(1+i+(u-.5)*width)/(len(paths)-1))
    normal = Vector((p.x, p.y+26, p.z+18)).normalized()
    # Bury the roots and turn the outer edges into the cap.
    edge = ease(.68,1.,abs((i+u)/6.-1.))
    p -= normal*(3.+9.*edge)*(1.-ease(.015,.19,v))
    p.z -= 12.*ease(60.,138.,p.z)*(1.-ease(.20,.50,v))
    p.x -= (5.*sin(p.z*.076)+.055*(p.z-48.))*(1.-ease(0.,.23,v))
    p.x += 4.*sin((i+u-7.)*-.75)*(1.-ease(0.,.22,v))
    crest = 3.6+1.2*sin(4*i)+3.*(1.-ease(.12,.51,v))
    p += normal*relief*crest*sin(pi*u)**.84*width*ease(0.,.12,v)
    # Comb the two banks away from the hairline, exposing the brow.
    part = ease(6.2,7.8,i+u)*(1.-ease(8.4,9.4,i+u))
    p.x += 8.*part*sin(pi*v)**2
    return p


def back(hair):
    # Cover the wide upper temples before rolling the bob in under the jaw.
    def cap(i,u,v):
        a = TAU*(i+u)/14.
        angle = min(a,TAU-a)
        edge = 1.23+.52*ease(.52,1.42,angle)+.45*ease(1.31,1.82,angle)
        phi = .001+edge*v
        radius = 124.-14.*ease(1.46,1.91,phi)
        return (radius*sin(a)*sin(phi),-43-140*cos(phi),-23+161*cos(a)*sin(phi))
    comb(hair,14,cap,7,24)
    lining = [Vector(pt) for pt in [
        (109,-98,144),(124,-55,155),(128,2,156),(134,51,145),
        (127,73,137),(113,85,111),(85,93,89),(54,97,58),(38,78,39)]]
    def underside(i,u,v):
        u = (i+u)/14.
        a = .94+3.48*u-.22*ease(.85,1.,u)*ease(.52,.87,v)
        r,y,depth = spline(lining,v)
        y += (8.*sin(6*a)+5.*sin(17*a)-11.*sin(a)**2)*ease(.29,.65,v)
        return r*sin(a),y,-24+depth*cos(a)+10*ease(.3,.6,v)
    comb(hair,14,underside,7,32)
    # Sweep the whole back from a common crown. At the nape the locks
    # separate in groups and turn back in short S curves.
    ends = [97,117,107,120,111,106,118,105,112,112,100,103,105,96]
    kicks = [5,12,-2,8,-4,5,-5,9,7,-5,12,-5,7,4]
    turns = [-1.,-.74,.63,.97,.61,-.91,-1.,-.67,.91,.68,-.69,-.88,.6,1.]
    outline = [Vector(pt) for pt in [
        (1,-187,1),(59,-176,69),(99,-146,122),(123,-106,149),
        (134,-61,167),(139,-21,173),(146,15,171),(154,44,166),
        (142,73,149),(121,95,123),(98,107,104),(87,114,101)]]
    def locks(i,u,v):
        t = i+u
        a = 1.04+3.50*t/len(ends)
        a += .1*sin(2*pi*v)*sin(a*2.) + .08*sin(6.*v+t)
        lift = ease(.29,.58,v)
        pull = ease(.64,1.,v)
        swing = ease(.41,.87,v)
        # Ease the edge points to the center of each lock after the split.
        center = 1.04+3.50*(i+.5)/len(ends)
        center += .1*sin(2*pi*v)*sin(center*2.) + .08*sin(6.*v+i+.5)
        a += (center-a)*pull
        a += turns[i]*.15*(swing-1.22*ease(.74,1.,v))
        a += .115*sin(3.*center+9.*v)*swing
        a += .09*sin(3*center+6*v)*swing
        r,y,depth = spline(outline,v)
        roll = 5.*sin(pi*u)**.76*(1.-pull)*ease(.03,.26,v)
        wave = 5*sin(3*a+v*5)*ease(.05,.45,v)+kicks[i]*swing
        x = 16*(1.-ease(0.,.5,v))+(r+roll+wave)*sin(a)
        z = -35+11*ease(.03,.43,v)+(depth+roll+wave)*cos(a)
        # Carry the wind across the back before the turn into the nape.
        wind = sin(pi*min(1.,v/.72))**2
        x -= (12.+7.*sin(1.1*t+4.*v))*wind
        sweep = 14.*sin(6.5*v+.85*t)*wind
        x += sweep*cos(a)
        z -= sweep*sin(a)
        z += 12*swing - 8.*sin(t*1.3-3.*v)*wind
        y -= (4.+8.*sin(1.14*t+7.*v))*wind
        y += (ends[i]-114)*swing + 6*sin(5*a+2*v)*lift
        return Vector((x,y,z))
    comb(hair,len(ends),locks,11,57)
    hair.stitch()
    return locks


def temple(fringe):
    # One root under the swept side, parting ahead of the ear.
    guides = [
        [(-69,-80,74),(-90,-36,83),(-96,-6,76),(-86,13,82),(-63,27,97)],
        [(-76,-78,65),(-102,-38,66),(-102,-4,60),(-95,25,74),(-63,42,97)],
        [(-82,-73,48),(-104,-41,48),(-109,-2,36),(-103,32,39),(-86,59,46)]
    ]
    guides = [[Vector(p) for p in row] for row in guides]
    def tuck(i,u,v):
        p,q,r = (spline(row,v) for row in guides)
        t = i+(u-.5)*(1.-.998*ease(.42,1.,v))
        return spline([2*p-q,p,q,r,2*r-q],(1+t)/4.)
    comb(fringe,len(guides),tuck,7,26)
    fringe.stitch()
    tube(fringe,lambda v:tuck(2,.68,v)+Vector((-8.,6.,-12.))*ease(.29,1.,v),
         lambda v:.065+.84*sin(pi*v),29,5)


def curl(hair, path, facing, comb_id):
    """Roll a curved lock around its centerline, preserving width through the bend."""
    points = [Vector(p) for p in path]
    def surface(u,v,_=None):
        center = spline(points,v)
        axis = (spline(points,min(1.,v+.003))-spline(points,max(0.,v-.003))).xyz.normalized()
        face = Vector(facing) if facing else (center.xyz+Vector((0.,23.,20.))).normalized()
        span = axis.cross(face).normalized()
        out = span.cross(axis)
        # The shallow oval returns behind the edge at grazing angles.
        theta = TAU*u - pi*.5
        rise = cos(theta)
        relief = rise*(.34 if rise>0 else .16)*(1. if facing else .72)
        return center.xyz + center.w*(span*sin(theta) + out*relief)
    start = len(hair.vertices)
    hair.grid(18 if facing else 10,7*(len(points)-1) if facing else 40,surface)
    for k in range(start,len(hair.uv)):
        u,v = hair.uv[k]
        hair.uv[k] = comb_id+1.-abs(2*u-1.),v
    return surface


# The pinned side breaks behind the ear. The longer face-side section falls
# forward on the opposite side. Adjacent curls turn at different heights.
LEFT = [
    [(-97,-72,-16,2),(-109,-25,-33,9),(-112,22,-49,14),(-107,52,-28,12),(-92,69,-5,7),(-82,77,3,3),(-74,76,15,.09)],
    [(-98,-80,-39,2),(-119,-21,-48,17),(-126,19,-49,21),(-105,54,-40,21),(-98,84,-37,17),(-101,104,-39,6),(-80,108,-37,.09)],
    [(-95,-76,-43,3),(-112,-28,-34,12),(-131,14,-46,17),(-142,51,-43,24),(-122,81,-29,19),(-119,100,-24,9),(-130,115,-13,.08)],
    [(-93,-82,-60,3),(-103,-36,-53,12),(-124,8,-71,19),(-152,43,-72,21),(-148,72,-85,15),(-131,90,-92,6),(-112,98,-88,.1)],
]
RIGHT = [
    [(78,-76,60,2),(94,-23,59,13),(102,13,52,16),(108,41,53,18),(92,70,59,10),(79,84,71,4),(70,99,62,.09)],
    [(87,-73,44,2),(109,-34,49,14),(119,8,57,20),(126,42,59,20),(109,72,59,16),(95,95,48,8),(94,111,32,.08)],
    [(87,-78,17,3),(116,-26,18,18),(130,11,20,23),(139,40,23,21),(144,68,17,16),(131,97,13,7),(118,111,9,.09)],
    [(90,-65,-14,3),(116,-8,-26,16),(139,25,-25,20),(147,53,-44,24),(142,81,-54,16),(125,100,-51,8),(109,113,-61,.09)],
]


def curls(hair):
    for side,paths in [(-1,LEFT),(1,RIGHT)]:
        for i,guide in enumerate(paths):
            face = (.77*side,0.,.64)
            surface = curl(hair,guide,face,i+20)
            if i in [0,2,3]:
                def loose(v):
                    t = .2+.8*v
                    pt = surface(.25+side*.16,t)
                    return pt+Vector((side*(11+i),10-i,9))*ease(.12,.86,v)
                tube(hair,loose,lambda t:.045+.9*sin(pi*t)**.85,36,5)


# Shape the outer locks in the crown's own frame. The first and last
# points of each row taper, leaving the underlying comb visible between lifts.
BANKS = [
    [(20,-165,12,.2),(-6,-200,21,7),(-64,-199,33,12),(-116,-150,49,11),(-154,-89,30,11),(-165,-30,-28,7),(-179,3,-73,.08)],
    [(26,-157,52,.2),(6,-193,78,7),(-53,-183,100,11),(-100,-132,115,15),(-139,-98,102,7),(-171,-92,74,3),(-181,-114,48,.08)],
    [(29,-138,78,.15),(7,-175,111,15),(-37,-154,138,14),(-74,-123,143,10),(-107,-100,121,6),(-147,-66,88,4),(-181,-16,48,.08)],
    [(30,-121,100,.15),(22,-138,133,7),(-4,-105,157,8),(-29,-65,150,5),(-68,-23,139,3.6),(-119,-16,99,1.7),(-152,-31,48,.08)],
    [(23,-165,16,.2),(57,-193,16,8),(108,-159,34,11),(138,-105,63,8),(161,-58,33,4),(167,-18,-7,.08)],
    [(34,-140,80,.2),(61,-154,112,9),(81,-114,131,8),(99,-81,125,5),(127,-61,108,4),(160,-23,55,.08)],
]


# The lighter trailing locks break away at different heights around the back.
TRAILS = [
    [(3,-166,-35,.3),(-51,-190,-72,10),(-113,-151,-95,10),(-153,-93,-85,7),(-171,-60,-74,3),(-177,-35,-89,.1)],
    [(21,-173,-36,.4),(-8,-185,-91,11),(-67,-150,-144,15),(-113,-95,-161,11),(-128,-53,-146,5),(-155,-29,-101,3),(-165,-21,-69,.08)],
    [(22,-167,-31,.3),(28,-180,-89,14),(3,-162,-146,18),(-41,-119,-183,14),(-87,-96,-182,8),(-132,-71,-158,4),(-160,-62,-129,.08)],
    [(24,-165,-27,.3),(49,-174,-84,10),(39,-145,-154,15),(18,-84,-194,12),(4,-51,-205,10),(-2,-25,-207,6),(-43,2,-205,.1)],
    [(28,-164,-16,.3),(82,-168,-48,10),(124,-127,-97,17),(144,-70,-109,12),(139,-32,-126,7),(114,11,-150,3),(95,20,-171,.08)],
    [(26,-164,-9,.2),(85,-165,-21,8),(130,-126,-39,11),(153,-64,-22,7),(166,-31,-40,3),(179,-34,-61,.1)],
    [(54,-114,-88,1),(96,-129,-134,7),(119,-104,-154,8),(113,-51,-177,7),(98,-13,-191,4),(68,22,-187,.08)],
    [(-104,-87,-68,.5),(-147,-94,-78,6),(-165,-57,-93,10),(-157,-18,-104,7),(-127,9,-136,4),(-116,44,-142,.08)]
]


# Rear guides use the drawing as seen from behind. The outer sweeps
# converge at the center and continue into shorter waves at the collar.
NAPE = [
    [(80,-127,122,.1),(74,-95,163,4),(67,-66,183,9),(52,-36,198,9),(27,-14,210,7),(-7,-1,218,5),(-42,16,213,2),(-67,39,193,.1)],
    [(-87,-129,102,.2),(-95,-91,134,1.4),(-91,-74,145,3),(-84,-35,167,7),(-69,7,189,11),(-38,30,205,7),(-21,55,201,5),(-30,86,178,.1)],
    [(106,-98,121,.2),(111,-57,154,2),(111,-27,163,3),(98,-2,181,8),(76,23,196,10),(37,38,201,8),(14,56,196,4),(-3,78,184,.1)],
    [(-39,-154,138,.1),(-55,-118,166,1.5),(-59,-81,181,4),(-51,-48,188,7),(-37,-23,199,8),(-15,-3,205,7),(17,14,206,3),(61,10,187,.1)],
    [(-120,-79,81,.1),(-119,-25,109,5),(-114,15,148,9),(-100,58,165,9),(-68,80,160,6),(-55,95,141,.1)],
    [(121,-43,98,.1),(111,9,155,6),(108,44,161,11),(90,60,163,9),(70,75,153,6),(59,92,137,.1)],
    [(-39,-2,165,.1),(-29,30,192,7),(-12,51,191,10),(10,79,172,8),(16,101,140,4),(2,122,117,.1)],
    [(-12,16,154,.2),(-23,50,176,8),(-41,81,173,10),(-32,101,135,10),(-24,116,106,5),(-11,122,83,.1)],
    [(59,9,155,.2),(56,48,190,7),(32,71,177,12),(20,91,160,13),(16,106,135,9),(20,120,114,6),(31,127,95,.08)],
    [(-117,-77,91,.3),(-126,-40,120,4),(-113,8,152,6),(-97,35,169,4),(-51,58,191,3),(-16,92,169,.1)],
    [(-33,27,153,.1),(-42,62,172,12),(-28,90,156,14),(-11,106,132,11),(-4,119,113,6),(-10,130,91,.1)],
    [(-50,9,157,.1),(-54,44,186,5),(-37,74,178,12),(-17,94,154,9),(-6,111,134,4),(-11,119,108,.12)],
    [(106,-42,122,.2),(108,-7,171,4),(93,13,190,5),(65,41,202,4),(47,71,185,.08)]
]


def rear_waves(hair):
    for i,path in enumerate(NAPE):
        guide = [(-x,y,-depth,width) for x,y,depth,width in path]
        curl(hair,guide,None,56+i)
    for path in [
        [(70,-99,155),(87,-53,183),(68,-8,207),(26,-1,215),(-23,4,220),(-68,38,184)],
        [(77,-34,157),(95,1,195),(79,33,204),(25,52,211),(-7,79,187),(-3,99,140)],
        [(-41,-87,157),(-64,-56,182),(-51,-8,200),(-27,6,201),(14,15,215),(53,2,204)],
        [(-115,-42,114),(-126,17,149),(-91,39,183),(-42,62,204),(-34,87,173),(-41,98,129)],
        [(-17,6,166),(-36,55,187),(-37,79,175),(-35,99,149),(-26,114,124),(-10,122,98)],
        [(64,39,155),(57,65,178),(35,86,167),(16,109,129),(28,124,86)],
        [(97,-14,155),(117,18,179),(94,63,175),(54,80,166),(35,72,163)],
        [(-57,-37,158),(-81,-4,187),(-79,35,191),(-40,60,205),(-21,99,166)],
        [(34,31,164),(40,66,186),(28,90,169),(34,107,141),(43,116,105)]
    ]:
        pts = [Vector((-x,y,-depth)) for x,y,depth in path]
        tube(hair,lambda v:spline(pts,v),lambda v:.055+.83*sin(pi*v)**.8,34,5)


def hair_shell(parts, unit):
    from mathutils.bvhtree import BVHTree
    vertices, faces = [], []
    for part in parts:
        base = len(vertices)
        faces.extend(tuple(j+base for j in face) for face in part.faces)
        vertices.extend(Vector((p.x,-p.z,-p.y))/unit for p in part.vertices)
    return BVHTree.FromPolygons(vertices,faces)


def crown(fringe, hair, unit):
    # Fit all roots to the common comb before adding the outer layers.
    shell = hair_shell([fringe,hair],unit)
    for i,path in enumerate(BANKS+TRAILS):
        rear = i>=len(BANKS)
        guide = [Vector(p) for p in path]
        track = []
        for j in range(31):
            t = j/30
            q = spline(guide,t)
            pos = q.xyz
            n = (pos+Vector((0.,23.,20.))).normalized()
            hit = shell.ray_cast(pos+n*60.,-n,130.)[0]
            if hit is not None:
                clearance = -8.+10.*ease(.01,.19,t)+2.9*sin(pi*t)
                detach = ease(.57,.94,t) if rear else ease(.38,.78,t)
                pos = (hit+n*clearance).lerp(pos,detach)
            track.append(Vector((*pos,q.w)))
        for _ in range(3):
            track = [track[0]]+[(a+2*b+c)*.25 for a,b,c in zip(track,track[1:],track[2:])]+[track[-1]]
        curl(hair if rear else fringe,track,None,40+i)
        if i in (1,5,7,8,10,12,13):
            def split(v):
                amount = ease(.04,.47,v)
                pos = spline(track,.1+.9*v).xyz
                out = (pos+Vector((0.,23.,20.))).normalized()
                return pos + out*(amount*(6.+4*sin(pi*v))-1.5) + Vector((0.,-5.*sin(v*TAU),0.))*amount
            tube(hair if rear else fringe,split,lambda v:.06+.78*sin(pi*v)**.8,36,5)


def loose_strands(fringe, hair, locks):
    # Follow the underlying comb before peeling off with zero slope.
    for i,u,t,end,delta in [
        (2,.55,.29,1.,(-24,-17,6)),
        (3,.63,.24,.90,(-33,10,10)),
        (6,.34,.17,1.,(-5,6,1)),
        (7,.74,.08,1.,(6,10,2)),
        (9,.15,.30,1.,(-7,-19,4)),
        (10,.28,.08,.99,(25,-11,13))
    ]:
        def fly(v):
            point = fringe_point(i,u,t+(end-t)*v)
            return point+Vector(delta)*ease(.23,.98,v)
        tube(fringe,fly,lambda v:.055+.83*sin(pi*v)**.85,38,5)
    # Two short curls fold across the rear edge of the part.
    for index,path in enumerate([
        [(29,-153,71,.5),(22,-181,62,4),(9,-194,53,6),(-21,-197,43,5),(-48,-187,41,2),(-73,-168,45,.08)],
        [(18,-163,39,.5),(24,-183,33,3.7),(38,-191,30,5),(63,-186,18,4),(87,-172,3,.08)]
    ]):
        curl(hair,path,None,54+index)
    # Fine arcs travel over the crest and clear the silhouette.
    for path in [
        [(25,-158,41),(12,-190,59),(-25,-203,67),(-74,-188,88),(-117,-139,109),(-142,-88,98)],
        [(19,-163,34),(46,-195,47),(84,-170,77),(118,-102,73),(141,-72,39)],
        [(21,-165,61),(-21,-186,98),(-84,-163,100),(-128,-118,87),(-151,-98,73),(-176,-68,61),(-176,-42,52)],
        [(31,-143,48),(63,-178,68),(116,-137,92),(156,-89,65),(173,-49,39),(173,-24,21),(159,2,26)],
        [(5,-146,-78),(-46,-175,-92),(-117,-129,-131),(-158,-72,-115),(-168,-21,-96),(-161,21,-70)],
        [(28,-131,61),(42,-159,89),(84,-143,120),(117,-88,112),(150,-59,81),(159,-36,56)]
    ]:
        pts = [Vector(p) for p in path]
        tube(hair,lambda v:spline(pts,v),lambda v:.065+.8*sin(pi*v),46,5)
    for i,delta in [(2,(18,1,15)),(4,(23,2,-6)),(7,(13,7,-19)),(9,(-17,-5,-12)),
                    (11,(-9,-6,-8)),(12,(-15,3,24))]:
        def fly(v):
            return locks(i,.78,.35+.65*v)+Vector(delta)*ease(.09,.79,v)
        tube(hair,fly,lambda t:.06+1.18*sin(pi*t)**.86,32,5)


def bake_contact(objects, unit):
    """Store local occlusion in UV2.x. The studio light can still move."""
    from mathutils.bvhtree import BVHTree

    points, faces = [], []
    for obj in objects:
        mesh = obj.data
        start = len(points)
        faces.extend(tuple(start+i for i in tri.vertices) for tri in mesh.loop_triangles)
        points.extend(p.co/unit for p in mesh.vertices)
    surface = BVHTree.FromPolygons(points,faces,all_triangles=True)
    center = Vector((0,22,22))
    for obj in objects:
        mesh = obj.data
        mask = []
        for vertex in mesh.vertices:
            pt = vertex.co/unit
            # At the nape include contact between the low crossing locks.
            influence = max(ease(-15.,25.,pt.z),ease(170.,188.,pt.y))
            if influence == 0.:
                mask.append(0.)
                continue
            # Sample the outward hemisphere of the whole head. A lock's
            # rolled edge would otherwise shadow its own exposed surface.
            n = (pt-center).normalized()
            x = n.orthogonal().normalized()
            y = n.cross(x)
            dark = 0.
            for k in range(16):
                theta = k*2.39996323
                d = n + (cos(theta)*x+sin(theta)*y)*((k+.5)/9.)
                distance = surface.ray_cast(pt+n*.65,d,31.)[3]
                if distance is not None:
                    dark += 1.-ease(4.,31.,distance)
            mask.append(dark/16.*influence)
        neighbors = [[] for _ in mask]
        for edge in mesh.edges:
            a,b = edge.vertices
            neighbors[a].append(b)
            neighbors[b].append(a)
        for _ in range(2):
            mask = [(m*3+sum(mask[q] for q in adj))/(3+len(adj))
                    for m,adj in zip(mask,neighbors)]
        channel = mesh.uv_layers.new(name="HairContact", do_init=False)
        for loop in mesh.loops:
            channel.uv[loop.index].vector = (mask[loop.vertex_index],0.)


def clasp(pin, fringe, unit, oval):
    def bend(u,v):
        x,y = u*.95+.21*v, v*.96-.31*u
        z = .68*x-.38*y-.008*(x*x+y*y)
        return Vector((x-80,y-71,z))

    tube(pin,lambda t:bend(8*cos(TAU*t),9*sin(TAU*t)),lambda t:1.05,52,8)
    tube(pin,lambda t:bend(25*cos(TAU*t),-2*cos(TAU*t)+3.6*sin(TAU*t)),lambda t:.95,72,8)
    oval(pin,bend(15,-1),(3.6,3.6,3.6))
    # Only the wires touch the hair. An arc passing under the empty
    # center of the ring must not lift the whole clasp off the head.
    shell = hair_shell([fringe],unit)
    lift = 0.
    for vertex in pin.vertices:
        x,z,y = vertex/unit
        hit = shell.ray_cast((x,-y,250.),(0.,0.,-1.))[0]
        if hit is not None:
            lift = max(lift,hit.z+z)
    for vertex in pin.vertices:
        vertex.y -= (lift+.38)*unit


def build(part, oval, unit):
    hair = part("Hair","292435")
    fringe = part("Fringe","332c3c")
    pin = part("Pin","dfaa58")
    locks = back(hair)
    comb(fringe,len(FRONT),fringe_point,16,56)

    temple(fringe)
    curls(hair)
    crown(fringe,hair,unit)
    loose_strands(fringe,hair,locks)

    # Thin locks travel across the broad waves. Both ends taper so
    # they can diverge from the comb without a visible cut at the root.
    for index,path in enumerate([
        [(-72,-93,-28,1),(-140,-39,-54,3),(-158,9,-66,5),(-140,56,-72,5),(-118,93,-85,3),(-86,117,-81,.1)],
        [(-98,-64,-34,.5),(-126,-22,-43,3),(-147,26,-52,5),(-164,59,-41,4),(-159,90,-42,2),(-140,106,-44,.08)],
        [(93,-58,16,.5),(133,-2,40,3),(149,30,47,6),(164,51,33,4),(171,86,20,2),(153,111,15,.15)],
        [(78,-81,24,.7),(119,-39,81,3),(130,3,71,6),(122,38,92,4),(89,70,94,1.5),(79,87,88,.08)],
    ]):
        side = -1 if index<2 else 1
        curl(hair,path,(.69*side,0.,.72),30+index)
    rear_waves(hair)
    clasp(pin,fringe,unit,oval)

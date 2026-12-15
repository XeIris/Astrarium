"""Terrace fitting clips. Metres in the Godot frame, positive Z forward."""
from math import cos, sin, sqrt, pi, radians
from mathutils import Matrix, Vector
from cut import ease, spline

FPS = 30
WALK_FRAMES = 32
STRIDE = 1.12
SIDES = [(1, ".L"), (-1, ".R")]
X = Vector((1,0,0))
Y = Vector((0,1,0))
Z = Vector((0,0,1))
# Bone heads and parents form the bind skeleton. Keep the two sole
# contacts independent so the heel can rise while the toes stay planted.
BONES = {}


def joint(name, parent, xyz):
    BONES[name] = (parent, Vector(xyz))


joint("Pelvis",None,(0,.854,-.012))
joint("Spine","Pelvis",(0,.968,-.012))
joint("Chest","Spine",(0,1.121,-.018))
joint("Neck","Chest",(0,1.389,-.013))
joint("Head","Neck",(0,1.474,-.013))
for side,suffix in SIDES:
    for name,parent,x,y,z in [
        ("Clavicle","Chest",.027,1.326,.004),
        ("Panel","Chest",.058,1.194,.072),
        ("UpperArm","Clavicle",.155,1.309,-.008),
        ("Shoulder","Clavicle",.174,1.333,-.008),
        ("Axilla","Clavicle",.14,1.226,-.006),
        ("Deltoid","Clavicle",.188,1.266,-.008),
        ("Forearm","UpperArm",.210,1.080,-.026),
        ("Hand","Forearm",.247,.848,.031),
        ("Thigh","Pelvis",.081,.854,-.012),
        ("Shin","Thigh",.101,.457,.001),
        ("Foot","Shin",.122,.067,-.014),
        ("Toe","Foot",.133,.020,.107)]:
        joint(name+suffix,parent if parent in ("Chest","Pelvis") else parent+suffix,(side*x,y,z))


def pivot(name):
    return BONES[name][1]


def rot(axis,angle):
    return Matrix.Rotation(angle,4,axis)


def place(rotation,center,destination):
    return Matrix.Translation(destination) @ rotation @ Matrix.Translation(-center)


def through(parent,rotation,center):
    return parent @ place(rotation,center,center)


def walk_foot(t,s):
    # A planted foot moves back exactly one stride per cycle in tracking
    # space. Rotate around the heel at strike, then around the ball at push.
    ankle = pivot("Foot"+s)
    ball = pivot("Toe"+s)
    sign = 1 if s==".L" else -1
    def planted(u):
        pitch = radians(-10*(1-ease(0,.105,u))+37*ease(.382,.625,u))
        ground = Vector((ankle.x,0.,-.051 if pitch<0 else ball.z))
        p = ground+rot(X,pitch) @ (ankle-ground)
        p.x = sign*.065
        p.z += .269-STRIDE*u
        return p,pitch
    if t<.61:
        pos,angle = planted(t)
    else:
        def key(u):
            p,angle = planted(u)
            return (u,p.y,p.z,angle)
        y,z,angle = spline([key(.59),key(.61),(.685,.17,-.237,radians(37)),
                            (.765,.146,-.041,radians(20)),(.848,.117,.149,radians(1)),
                            (.94,.093,.272,radians(-12)),(1.,*key(0.)[1:]),
                            (1.04,*key(.04)[1:])],t)
        pos = Vector((sign*(.065+.015*sin(pi*(t-.61)/.39)**2),y,z))
    foot = place(rot(X,angle),ankle,pos)
    flex = max(0.,angle)*(1.-ease(.615,.765,t))
    toes = through(foot,rot(X,-flex),Vector((ball.x,0.,ball.z)))
    return foot,toes


def stride(pose,t,sign,s):
    hip,knee,ankle = [pivot(name+s) for name in ("Thigh","Shin","Foot")]
    foot,toe = walk_foot(t,s)
    a = pose["Pelvis"] @ hip
    b = foot @ ankle
    # Two links with a forward pole preserve the knee and the foot target.
    axis = (b-a).normalized()
    length = (b-a).length
    upper,lower = (knee-hip).length,(ankle-knee).length
    along = (upper**2-lower**2+length**2)/(2*length)
    if length>upper+lower+.0001:
        raise ValueError(f"Unreachable foot at {t}: {length-(upper+lower)}")
    pole = Z+X*(sign*.07)
    hinge = a+axis*along+(pole-axis*pole.dot(axis)).normalized()*sqrt(max(0.,upper**2-along**2))
    for name,u,v,start,end in [("Thigh",hip,knee,a,hinge),("Shin",knee,ankle,hinge,b)]:
        basis = (v-u).rotation_difference(end-start).to_matrix().to_4x4()
        pose[name+s] = place(basis,u,start)
    pose["Foot"+s],pose["Toe"+s] = foot,toe


def arm(pose,sign,s,lift,swing,walk):
    shoulder,elbow,wrist = [pivot(name+s) for name in ("UpperArm","Forearm","Hand")]
    chest = pose["Chest"]
    collar = through(chest,rot(Z,sign*.20*lift),pivot("Clavicle"+s))
    pose["Clavicle"+s] = collar
    # Two intermediate rotations distribute the turn over the shoulder
    # cap. The side of the top follows the collar with a smaller excursion.
    pose["Panel"+s] = chest @ Matrix.Translation((sign*.002*lift,.010*lift,.002*lift)) @ place(
        rot(Z,sign*.098*lift),pivot("Panel"+s),pivot("Panel"+s))
    # Allow the cuff and glove to pass the loaded thigh pocket at
    # mid-swing. Keep the same silhouette at either end of the step.
    abduction = radians(141)*lift - (.021+.032*swing*swing)*walk
    for name,fraction,outward,rise in [("Shoulder",.31,-.009,.008),
                                      ("Deltoid",.64,.016,.025),
                                      ("UpperArm",1.,.016,.033)]:
        turn = rot(Y,-sign*.31*lift) @ rot(Z,sign*abduction*fraction) @ rot(Y,sign*.31*lift)
        turn = rot(X,fraction*(.33*swing-.045*walk+.19*lift**2)) @ turn
        reach = lift**2
        target = collar @ shoulder + reach*Vector((sign*outward,rise+.012*fraction,.0))
        pose[name+s] = place(chest.to_3x3().to_4x4() @ turn,shoulder,target)
    # The inner fold lengthens as it opens, without carrying the
    # whole edge of the shirt around the shoulder pivot.
    crease = pivot("Axilla"+s)
    point = crease+Vector((sign*(.044*lift+.021*sin(pi*lift)),.096*lift,.013*lift))
    pose["Axilla"+s] = chest @ place(rot(Z,sign*1.93*lift),crease,point)
    upper = pose["UpperArm"+s]
    flex = .14*walk-.109*swing
    fore = through(upper,rot(Z,sign*.43*lift) @ rot(X,-flex+.09*lift),elbow)
    pose["Forearm"+s] = fore
    pose["Hand"+s] = through(fore,rot(Z,-sign*.063*lift) @ rot(X,.075*swing),wrist)


def sample(clip,t):
    walk = float(clip=="Walk")
    phase = t*2*pi
    plus = minus = 0.
    if not walk:
        # Isolate the loaded shoulder first, then compare a two-arm reach.
        plus = ease(.04,.245,t)*(1-ease(.74,.965,t))
        minus = ease(.36,.57,t)*(1-ease(.71,.935,t))
    stretch = (plus+minus)*.5
    sway = walk*sin(phase-.09)
    twist = walk*cos(phase)
    weight = Vector((.029*sway,-walk*(.026+.014*cos(2*phase-.62)),0))
    hips = pivot("Pelvis")
    pelvis = place(rot(Y,-.097*twist) @ rot(Z,.039*sway),hips,hips+weight)
    spine = through(pelvis,rot(Y,.109*twist) @ rot(Z,-.049*sway+.034*(plus-minus)),pivot("Spine"))
    chest = through(spine,rot(Y,.101*twist-.065*(plus-minus)) @ rot(X,.042*walk-.042*stretch)
                    @ rot(Z,-.025*sway),pivot("Chest"))
    neck = through(chest,rot(Y,-.058*twist) @ rot(X,-.026*walk),pivot("Neck"))
    head = through(neck,rot(Y,-.043*twist+.15*(plus-minus)) @ rot(Z,.031*sway-.031*(plus-minus))
                   @ rot(X,-.014*walk+.017*walk*sin(2*phase)-.041*stretch),pivot("Head"))
    pose = {"Pelvis":pelvis,"Spine":spine,"Chest":chest,"Neck":neck,"Head":head}
    for sign,s in SIDES:
        arm(pose,sign,s,plus if sign==1 else minus,sign*walk*cos(phase-.22),walk)
        if walk:
            stride(pose,(t+(.5 if sign<0 else 0.))%1.,sign,s)
        else:
            for name in ("Thigh","Shin","Foot","Toe"):
                pose[name+s] = pelvis
    return pose

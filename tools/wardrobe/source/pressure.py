"""The pressure suit: a close-fitting IVA suit cut over the flight suit's block."""
from math import cos, pi, sin

from cut import SIDES, TAU, bell, ease, mix, round_power, spline
from extremities import boot
from hands import hand

HEM = 1106
CUFF = 209


def suit(p,parts):
    """Draft every piece. `parts` is wardrobe.py, whose body surfaces all suits share."""
    torso(p,parts)
    p.finish_piece("jacket")
    collar(p,parts)
    p.finish_piece("collar")
    waist(p)
    p.finish_piece("belt")
    for s in SIDES:
        leg(p,parts,s)
        p.finish_piece("leg")
        # The boot is the flight boot in the suit's own cloth.
        p.swap = {"Canvas":"Frost","Ink":"Dove","Stone":"Dove","Tape":"Carbon"}
        boot(p,True,s)
        p.swap = {}
        p.finish_piece("boot")


def arms(p,parts):
    for s in SIDES:
        arm(p,parts,s)
        p.finish_piece("sleeve")
        p.swap = {"Stone":"Lining"}
        hand(p,True,s)
        p.swap = {}
        p.finish_piece("hand")


BUST,WAIST = 1286,1146


def shell(parts,s):
    """The suit's torso by angle and by distance across the front.

    The bladder and its restraint layer span the hollow under the bust, which a
    jacket would follow, so the front is drawn most of the way to a straight line.
    """
    chest,across = parts.bodice(s,True)
    def taut(at,h,z):
        if not WAIST<h<BUST: return 0.
        line = mix(at(WAIST)[2],at(BUST)[2],(h-WAIST)/(BUST-WAIST))
        return .72*max(0.,line-z)
    def level(point):
        # Flatter and broader than the jacket's cut, still outside the figure.
        x,h,z = point
        ahead = ease(20.,70.,z)
        return x,h,z+ahead*(8*bell((abs(x)-50)/80)*bell((h-1276)/78)-.42*parts.chest_relief(abs(x),h,True))
    def body(a,h,d=0):
        x,h_,z = level(chest(a,h,d+1.5))
        return x,h_,z+taut(lambda k: level(chest(a,k,d+1.5)),h,z)*ease(0.,.45,cos(a))
    def front(x,h,d=0):
        x_,h_,z = level(across(x,h,d+1.5))
        return x_,h_,z+taut(lambda k: level(across(x,k,d+1.5)),h,z)
    return body,front


def torso(p,parts):
    for s in SIDES:
        body,front = shell(parts,s)
        p.grid("Frost",76,82,lambda u,v,d: body(pi*u,mix(HEM,1417,v),-d),(393,311),"y",.6,ground=True)
        # A dark side panel from the hem to the armhole slims the waist.
        def side(u,v,d):
            h = mix(HEM,1318,v)
            return body(mix(1.02-.30*bell((v-.52)/.30),2.12+.12*bell((v-.5)/.3),u),h,2.6-d)
        p.grid("Carbon",22,46,side,(120,212),"x",1.2)
        for edge in (0,1): p.cord("Dove",lambda t: side(edge,t,-1.),1.15,50)
        # The yoke carries the neck ring's load across the shoulders.
        def yoke(t,v,d):
            shoulder = 1362-26*bell((t-.40)/.20)-10*bell((t-.90)/.16)
            return body(pi*t,mix(shoulder,1415,v),3.2-d)
        p.grid("Dove",48,18,yoke,(364,60),"y",1.3)
        p.cord("Lining",lambda t: yoke(t,0,-.8),1.7,60)
        # A seam over the bust and one down the spine.
        p.cord("Dove",lambda t: body(mix(.02,.92,t),1236+16*(2*t-1)**2+6*t,1.),1.05,34)
        if s<0:
            p.cord("Dove",lambda t: body(pi,mix(HEM,1356,t),1.4),1.15,42)
            for y in (1262,1226): port(p,lambda x,y_,d: front(57+x,y+y_,d))
            parts.badge(p,lambda x,y,d: front(64-x,1324+.76*y,d))
        else:
            # The pressure zip runs down one side, under a sealed flap.
            def zip_at(x,h,d): return front(41+x-9*ease(1240,1110,h),h,d)
            p.panel("Carbon",lambda u,v,d: zip_at(15*(u-.5),mix(HEM+2,1352,v),d),15,244,3.4,5,46)
            p.cord("Alloy",lambda t: zip_at(0,mix(HEM+4,1350,t),4.4),1.25,56)
            control(p,lambda x,y,d: front(82+x,1240+y,d))
            p.panel("Lining",lambda u,v,d: front(62+34*(u-.5),1335+7*(v-.5),d+3),34,7,2.4,8,3)


def port(p,at):
    """A hose connector: flange, bayonet ring and capped bore."""
    def ring(r,lift): return lambda t: at(r*cos(TAU*t),r*sin(TAU*t),lift)
    p.stud("Carbon",at,0,0,17.5,2.)
    p.cord("Alloy",ring(14.5,5.),3.,32,8)
    p.cord("Lining",ring(10.6,6.6),1.4,28)
    p.stud("Alloy",at,0,0,9.6,5.6)
    p.stud("Carbon",at,0,0,5.4,7.4)


def control(p,at):
    """The chest unit: a guarded display over three switches."""
    p.panel("Carbon",lambda u,v,d: at(46*(u-.5),60*(v-.5),d),46,60,11,10,12)
    p.panel("Glass",lambda u,v,d: at(35*(u-.5),7+30*(v-.5),d+11),35,30,1.8)
    p.cord("Light",lambda t: at(24*t-12,4+6*sin(5*t),13.6),.8,18)
    for x in (-11,0,11): p.stud("Lining" if x==0 else "Alloy",at,x,-19,3.4,12.4)


# Radius and height of the neck ring, and how far its middle sits behind the front drawing.
RING,RING_AT,RING_BACK = 100,1423,-13


def collar(p,parts):
    # A gaiter climbs from the yoke to the ring, and a soft seal goes on up inside the helmet.
    sides = {s:shell(parts,s)[0] for s in SIDES}
    def round_(a,h,r): return r*sin(a),h,RING_BACK+r*cos(a)
    def gaiter(u,v,d):
        a = TAU*u
        s = 1 if sin(a)>=0 else -1
        c = cos(a)
        low = sides[s](a if s>0 else TAU-a,1412-(34 if c>0 else 18)*c*c,3.2)
        top = round_(a,RING_AT,RING-1)
        bulge = 5*sin(pi*v)+1.3*sin(6*pi*v)-d
        x,h,z = (mix(low[k],top[k],v) for k in range(3))
        return x+bulge*sin(a)*.6,h+bulge*.8,z+bulge*c*.6
    p.grid("Carbon",72,14,gaiter,(620,46),"y",.8)
    p.cord("Lining",lambda t: gaiter(t,0.,-.6),1.7,72)
    def seal(u,v,d): return round_(TAU*u,mix(RING_AT,1461,v),mix(RING-2,86,ease(0,.8,v))+1.2*sin(4*pi*v)+d)
    p.grid("Carbon",60,14,lambda u,v,d: seal(u,v,-d),(600,40),"y",1.)
    p.grid("Lining",60,8,lambda u,v,d: seal(u,1.-.85*v,-3.),(560,34))
    p.cord("Lining",lambda t: seal(t,1.,-.4),2.2,64,8)
    p.cord("Alloy",lambda t: round_(TAU*t,RING_AT,RING+3),4.4,72,8)
    p.cord("Carbon",lambda t: round_(TAU*t,RING_AT-1,RING+7.6),1.2,72)
    for a in (.10,.5,.90):
        p.panel("Alloy",lambda u,v,d: round_(TAU*(a+.03*(u-.5)),RING_AT+13*(v-.5),RING+5+d),20,13,4,5,4)

    def neck(u,v,d):
        h = mix(1392,1549,v)
        w,r,z = spline([(1374,66,62,6),(1404,57,60,-6),(1424,41,41,-9),(1447,33,35,-12),
                        (1476,32,35,-10),(1500,36,42,-7),(1549,34,38,-10)],h)
        return w*sin(TAU*u),h,z+r*cos(TAU*u)
    p.grid("Skin",56,24,neck,(290,157))


def waist(p):
    def band(a,h,d):
        flare = 15*ease(1138,1088,h)
        return (116+d+flare)*round_power(sin(a),.85),h,(98+d+.5*flare)*round_power(cos(a),.85)-16
    p.grid("Dove",96,10,lambda u,v,d: band(TAU*u,1090+46*v,7-d),(702,46),"y",2.)
    for h in (1090,1136):
        p.grid("Carbon",96,2,lambda u,v,d: band(TAU*u,h,-4+11*v))
        p.cord("Carbon",lambda t: band(TAU*t,h,7.4),2.1,96)
    p.cord("Lining",lambda t: band(TAU*t,1113,7.6),1.5,96)
    for s in SIDES:
        p.clasp(lambda x,y,d: band(s*(.62+x/115),1113+y,d+1),24,34,12)


def convolute(p,limb,h,start,end,tilt):
    """A raised rib that lets a joint bend. It is a strip of cloth, not piping: the shader
    presses cloth in along its normal at a crease, which would burst a round cord."""
    def rib(u,v,d):
        a = mix(start,end,u)
        ends = ease(0.,.05,min(u,1-u))
        return limb(a,h+tilt*cos(a)+8*(v-.5),.2+(.5+2.9*sin(pi*v))*ends)
    p.grid("Dove",34,6,rib,(240,8))


def leg(p,parts,s):
    limb = parts.limb(s,True,CUFF)
    p.grid("Frost",68,154,lambda u,v,d: limb(TAU*u-pi/2,mix(CUFF,1115,v)),(445,906),"x",.2,ground=True)
    def stripe(h): return 1.24-.66*ease(729,1110,h)
    def panel(u,v,d):
        h = mix(CUFF,1099,v)
        wide = .74-.30*bell((h-540)/90)
        return limb(stripe(h)+wide*(u-.5),h,2.3-d)
    p.grid("Carbon",12,144,panel,(44,890),"x",1.3)
    p.cord("Lining",lambda t: panel(0,t,-.5),1.35,120)
    p.cord("Dove",lambda t: panel(1,t,-.5),1.05,120)
    # Convolutes above and below a padded knee. They stop short of the crease behind it.
    for h in (446,459,472,606,619,632): convolute(p,limb,h,-1.75,2.35,-7)
    def pad(u,v,d):
        a = 1.72*(u-.5)
        return limb(a,mix(488,590,v)-9*(2*u-1)**2*(1-v),d)
    p.panel("Dove",pad,92,102,5.2,16,16)
    p.panel("Frost",lambda u,v,d: pad(.5+.52*(u-.5),.5+.56*(v-.5),d+5),48,57,2.4,10,10)
    p.cord("Dove",lambda t: limb(pi,mix(CUFF,1080,t),.9),.95,100)
    p.panel("Dove",lambda u,v,d: limb(3.02+1.08*u,948+92*v+18*abs(u-.5),d),89,108,3.2,18,14)
    if s>0: checklist(p,lambda x,y,d: limb(.30+x/78,772+y,d))
    else:
        p.panel("Carbon",lambda u,v,d: limb(mix(-1.2,2.9,u),812-26*u+20*v,d),300,20,3.2,34,5)
        p.clasp(lambda x,y,d: limb(.62+x/92,806+y,d),23,30,8)
    # The leg's lower ring, over the boot's shaft.
    p.panel("Carbon",lambda u,v,d: limb(TAU*u,CUFF+18+15*v,d),320,15,3.4,40,4,"y")


def checklist(p,at):
    """Cue cards in a clear sleeve on the thigh, where a seated pilot can read them."""
    p.stiff = True
    p.panel("Carbon",lambda u,v,d: at(68*(u-.5),92*(v-.5),d),68,92,4.2,12,14)
    p.panel("Frost",lambda u,v,d: at(56*(u-.5),78*(v-.5),d+4.2),56,78,2.2,10,12)
    for i in range(5):
        wide = (38,44,30,42,24)[i]
        p.panel("Lining" if i==0 else "Dove",lambda u,v,d: at(-24+wide*u,26-12.5*i+3.4*(v-.5),d+6.2),wide,3.4,1.1,6,2)
    p.stiff = False


def arm(p,parts,s):
    tube = parts.tube(s,True)
    p.grid("Frost",48,96,lambda u,v,d: tube(TAU*u,mix(956,1411,v)),(310,462),ground=True)
    def cap(u,v,d): return tube(mix(-.62,3.8,u),mix(1326+20*cos(TAU*u),1411,v),2.4-d)
    p.grid("Dove",24,20,cap,(224,85),"y",1.)
    p.cord("Lining",lambda t: tube(mix(-.56,3.74,t),1324+20*cos(TAU*t),2.2),1.9,56)
    # A role band above the elbow, and convolutes either side of it.
    for lo,hi,mat,lift in ((1252,1272,"Lining",2.6),(1276,1281,"Carbon",2.2)):
        p.grid(mat,44,4,lambda u,v,d: tube(TAU*u,mix(lo,hi,v),lift-d),(300,hi-lo),"y",1.2)
    # They stop short of the elbow, where a bend would bunch them.
    for h in (1040,1053,1160,1173): convolute(p,tube,h,.45,5.4,2)
    p.grid("Dove",16,14,lambda u,v,d: tube(pi+1.9*(u-.5)*(1-.30*(2*v-1)**2),1070+62*v,2.8-d),(90,62),"xy",2.2)
    p.grid("Carbon",9,50,lambda u,v,d: tube(.62+.44*u,mix(956,1052,v),3.-d),(22,96),"x",1.)
    if s>0:
        # A small screen over the left wrist.
        def screen(x,y,d): return tube(.95+x/42,1010+y,d+1.5)
        p.panel("Carbon",lambda u,v,d: screen(40*(u-.5),46*(v-.5),d),40,46,7,9,9)
        p.panel("Glass",lambda u,v,d: screen(31*(u-.5),35*(v-.5),d+7),31,35,1.7)
        p.cord("Light",lambda t: screen(9*cos(TAU*t),9*sin(TAU*t),9.4),.85,26)
    p.grid("Frost",48,3,lambda u,v,d: tube(TAU*u,956,-17*v))
    def cuff(a,h,r):
        return s*(233+(955-h)*.21+(32+r)*sin(a)),h,20+(955-h)*.29+(38+r)*cos(a)
    p.grid("Carbon",40,8,lambda u,v,d: cuff(TAU*u,mix(908,962,v),-1-d),(220,54),"y",1.2)
    # The wrist disconnect: two locked rings and a latch.
    for h,mat,r,size in ((943,"Alloy",4.,3.7),(934,"Alloy",4.,3.7),(938.5,"Lining",6.4,1.6)):
        p.cord(mat,lambda t: cuff(TAU*t,h,r),size,44,8)
    p.panel("Alloy",lambda u,v,d: cuff(.95+.42*(u-.5),930+18*v,6+d),16,18,4,5,5)

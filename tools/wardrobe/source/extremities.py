"""Gloves, hands and footwear for the two standing fits."""
from math import sin, cos, pi
from mathutils import Vector
from cut import TAU, spline, ease, mix, bell, round_power


def hand(p,flight,s):
    cloth = "Glove" if flight else "Skin"
    extra = 2 if flight else 0
    # The knuckle plane turns out a little so the index clears the thigh pocket.
    def at(x,h,z):
        return Vector((s*(242+.89*x-.456*z+(910-h)*.047),h,34+.456*x+.89*z+(886-h)*.089))
    def palm(a,h,d):
        x,z,w,r = spline([(810,9,2,6,24),(819,11,1,14,37),(844,10,1,18,40),
                          (863,7,3,19,37),(891,3,0,16,30),(919,0,0,19,33),
                          (934,-4,-2,21,33)],h)
        return at(x+(w+extra+d)*round_power(cos(a),.73),h,z+(r+extra+d)*sin(a))
    p.grid(cloth,32,21,lambda u,v,d: palm(TAU*u,810+124*v,0),(172,124))
    if flight:
        p.panel("Stone",lambda u,v,d: palm(1.16*(u-.5),829+33*v+6*u,d),45,38,3)
        p.grid("Tape",32,6,lambda u,v,d: palm(TAU*u,884+19*v,4-d),(174,19),"y",2)
        p.panel("Alloy",lambda u,v,d: palm(.6*(u-.5),887+13*v,6+d),24,13,3,6,4)

    for i in range(5):
        if i==4:
            rows = [(0,3,884,10,7),(.16,2,869,20,13),(.36,-6,848,32,15),
                    (.56,-13,829,43,11.7),(.84,-21,805,48,9.7),
                    (.94,-22,799,48,7.3),(1,-21,794,47,.3)]
        else:
            top = (835,831,827,824)[i]
            length = (92,101,96,79)[i]
            z = 28.75-19*i
            rows = [(0,6,top,z,11),(.21,11,top-length*.21,z,9.2),
                    (.46,9,top-length*.46,z*1.09,8.55),
                    (.72,-2-i*1.7,top-length*.72,z*1.12,7.63),
                    (.91,-13-i*1.7,top-length*.89,z*1.14,7.05),
                    (.966,-17-i*1.7,top-length*.93,z*1.14,5.15),
                    (1,-21-i*1.7,top-length*.95,z*1.14,.3)]
        def digit(a,t,d):
            x,h,z,r = spline(rows,t)
            roll = (1.05 if i!=4 else .30)*ease(.25,1.,t)
            width = r+(extra+d)*ease(1.,.93,t)
            return at(x+cos(a)*width*cos(roll),h-cos(a)*width*sin(roll),z+sin(a)*width*.94)
        p.grid(cloth,16,26,lambda u,v,d: digit(u*TAU,v,0),(60,95))
        if flight:
            p.grid("Hide",12,4,lambda u,v,d: digit(u*TAU,.4+v*.098,.74))
        else:
            p.grid("Nail",10,7,lambda u,v,d: digit((u-.5)*1.36*(.8+.2*sin(v*pi)),
                                                   .753+.145*v,.65))


# Height, half-width, heel, toe. The upper retreats sharply above the toe box.
UPPER = [(27,49,-85,182),(42,49,-85,182),(60,47,-80,173),(72,45,-78,145),
         (94,42,-72,95),(125,39,-61,64),(157,39,-56,51),
         (193,43,-58,51),(221,46,-62,56),(246,48,-63,56)]


def boot(p,flight,s):
    top = 240 if flight else 190
    cloth = "Canvas" if flight else "Hide"
    def foot(a,w,heel,toe,h,d):
        # A broad medial toe, narrower heel and a small instep cutaway.
        t = .5+.5*round_power(cos(a),.79)
        z = mix(heel-d,toe+d,t)
        flat = ease(143,67,h)
        arch = (1.-flat*.115*bell((t-.39)/.17))*(1.-flat*.13*(1.-t))
        x = (w+d)*round_power(sin(a),mix(.89,.63,flat))*arch
        x -= 6*t**4*flat
        return s*(147+x+.113*z),h,z-.113*x
    def sole(a,h,d):
        rise = 15*ease(.72,.99,.5+.5*cos(a))+6*ease(.8,1.,-cos(a))
        rise += 7*bell((cos(a)+.31)/.235)
        return foot(a,50,-87,185,h+rise*(1-h/60),d)
    def upper(a,h,d):
        return foot(a,*spline(UPPER,h),h,d)
    for cloth_id,h0,h1,width in [("Rubber",0,17,3),("Crepe",15,32,2),("Hide",31,38,1)]:
        p.grid(cloth_id,72,6,lambda u,v,d: sole(TAU*u,mix(h0,h1,v),width-2*abs(2*v-1)**4),
               (669,h1-h0),"y")
    def base(u,v,d):
        x,h,z = sole(TAU*u,0,1)
        return mix(s*152,x,v),h*v,z*v+49*(1-v)
    p.grid("Rubber",72,7,base)
    for i in range(12):
        p.grid("Rubber",6,4,lambda u,v,d: sole((i+u*.8)*TAU/12,12*v,3.6),
               (38,12),"x",1.4)
    p.grid(cloth,64,42,lambda u,v,d: upper(TAU*u,mix(26,top,v),0),(429,top-26))
    p.grid("Ink",60,26,lambda u,v,d: upper(.49+u*(TAU-.98),
           mix(39+36*bell((u-.5)/.17)+57*bell((u-.5)/.33),top,v),3-d),(346,155),"xy",1.5)
    p.panel("Glove",lambda u,v,d: upper(2.20*(u-.5),mix(34,65+7*sin(pi*u),v),d),
            168,36,4.5,34,8)
    p.panel("Bound",lambda u,v,d: upper(1.28*(u-.5),mix(77,top,v),d),69,top-74,6,18,24)
    p.panel(cloth,lambda u,v,d: upper(1.02*(u-.5),mix(78,top,v),d+5),55,top-75,4,12,28)
    p.grid("Lining",4,22,lambda u,v,d: upper(1.79+.44*v+.19*u,mix(60,top-9,v),5))
    p.panel("Lining",lambda u,v,d: upper(pi+(u-.5)*.30,top-67+72*v,4+d),15,72,4,5,10)
    p.cord("Bound",lambda t: upper(TAU*t,top,2),4.3,58,8)
    p.cord("Alloy",lambda t: upper(0,mix(79,top,t),10),1.5,25)
    p.panel("Glove",lambda u,v,d: upper(pi+2.06*(u-.5),mix(35,72+28*sin(pi*u),v),d+2),
            122,72,4,24,10)
    for side in (-1,1):
        p.cord("Stone",lambda t: upper(side*(.78+.92*t),mix(57,112,t),4.3),1.05,26)
        p.cord("Bound",lambda t: upper(side*.57,mix(76,top,t),8),1.44,32)
    for h in (95,112,130):
        p.grid("Stone" if flight else "Indigo",16,3,
               lambda u,v,d: upper(1.14*(u-.5),h+4*v-4*sin(pi*u),10.8))
    height = top-53
    p.grid("Tape",58,8,lambda u,v,d: upper(TAU*u,height-16+32*v,11-d),(318,32),"y",2)
    for h in (height-16,height+16):
        p.grid("Bound",58,2,lambda u,v,d: upper(TAU*u,h,3+7*v))
    p.clasp(lambda x,y,d: upper(.58+x/52,height+y,d),22,35,15)
    p.panel("Lining",lambda u,v,d: upper(.27*(u-.5),top-35+37*v,10+d),15,37,3,5,8)

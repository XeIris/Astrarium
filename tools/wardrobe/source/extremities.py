"""Footwear for the two standing fits."""
from math import sin, cos, pi
from cut import TAU, spline, ease, mix, bell, round_power


# Height, half-width, heel, toe. The upper retreats sharply above the toe box.
UPPER = [(27,49,-85,182),(44,49,-84,181),(58,46,-81,170),(70,46,-79,143),
         (86,45,-75,105),(106,42,-68,77),(132,39,-59,57),(157,39,-55,51),
         (193,43,-58,51),(221,46,-62,56),(246,48,-63,56)]


def boot(p,flight,s):
    top = 239 if flight else 183
    cloth = "Canvas" if flight else "Hide"
    def foot(a,w,heel,toe,h,d):
        # A broad medial toe, narrower heel and a small instep cutaway.
        t = .5+.5*round_power(cos(a),.79)
        z = mix(heel-d,toe+d,t)
        flat = ease(143,67,h)
        arch = (1.-flat*.115*bell((t-.39)/.17))*(1.-flat*.13*(1.-t))
        x = (w+d)*round_power(sin(a),mix(.89,.63,flat))*arch
        x -= 6*t**4*flat
        return s*(122+x+.105*(z+14)),h,z-.105*x
    def sole(a,h,d):
        rise = 13*ease(.74,.99,.5+.5*cos(a))+4*ease(.8,1.,-cos(a))
        rise += 11*bell((cos(a)+.28)/.19)
        rise += (1.-ease(0,12,h))*4*ease(.05,.91,cos(19*a+2*sin(2*a)))
        return foot(a,50,-87,185,h+rise*(1-h/60),d)
    def upper(a,h,d):
        # Compress the upper at the ankle, keeping the toe and heel stiff.
        front = cos(a)
        fold = 2.9*bell((h-121-9*front)/7)-2.6*bell((h-131-6*front)/6)
        fold += 2.1*bell((h-146+8*front)/8)
        return foot(a,*spline(UPPER,h),h,d+fold*(1-.65*max(0,front)))
    for cloth_id,h0,h1,width in [("Rubber",0,17,3),("Crepe",15,32,2),("Hide",31,38,1)]:
        p.grid(cloth_id,72,6,lambda u,v,d: sole(TAU*u,mix(h0,h1,v),width-2*abs(2*v-1)**4),
               (669,h1-h0),"y")
    def base(u,v,d):
        x,h,z = sole(TAU*u,0,1)
        return mix(s*128,x,v),h*v,z*v+49*(1-v)
    p.grid("Rubber",72,7,base)
    for i in range(12):
        p.grid("Rubber",6,4,lambda u,v,d: sole((i+u*.8)*TAU/12,12*v,3.6),
               (38,12),"x",1.4)
    p.grid(cloth,64,56,lambda u,v,d: upper(TAU*u,mix(26,top,v),0),(429,top-26),ground=True)
    def quarter(u,v,d):
        edge = 48+53*bell((u-.5)/.22)+28*bell((u-.5)/.35)
        return upper(.49+u*(TAU-.98),mix(edge,top,v),d)
    p.grid("Ink",60,38,lambda u,v,d: quarter(u,v,3-d),(346,155),"xy",1.5)
    # The piping ends under the toe cap, below its face.
    def welt(t,v,d):
        return quarter(t,v,d-3.*(1-ease(.02,.10,min(t,1-t))))
    p.cord("Bound",lambda t: welt(t,0,3),1.45,68)
    p.panel("Glove",lambda u,v,d: upper(2.20*(u-.5),mix(34,65+7*sin(pi*u),v),d),
            168,36,4.5,34,8)
    p.panel("Bound",lambda u,v,d: upper(1.28*(u-.5),mix(77,top,v),d),69,top-74,6,18,24)
    p.panel(cloth,lambda u,v,d: upper(1.02*(u-.5),mix(78,top,v),d+5),55,top-75,4,12,28)
    p.panel("Lining",lambda u,v,d: upper(1.79+.45*v+.24*u,mix(81,top-10,v),d+1),
            22,top-91,6,5,30)
    p.panel("Lining",lambda u,v,d: upper(pi+(u-.5)*.30,top-61+69*v,4+d),15,69,4,5,10)
    p.panel("Glove",lambda u,v,d: upper(.55+u*(TAU-1.1),top-19+19*v,3+d+3*sin(pi*v)),
            256,19,4,52,8)
    p.cord("Bound",lambda t: upper(TAU*t,top,3),4.3,58,8)
    p.panel("Glove",lambda u,v,d: upper(pi+2.06*(u-.5),mix(35,72+28*sin(pi*u),v),d+2),
            122,72,4,24,10)
    for side in (-1,1):
        # The piping of the tongue rises out of the toe cap.
        p.cord("Bound",lambda t: upper(side*.57,mix(78,top,t),8-7*(1-ease(0,.14,t))),1.44,36)
        p.cord("Stone" if flight else "Hide",lambda t:
               upper(side*(1.22+.61*t),mix(60,94,t),3.3),.86,26)
        p.panel("Hide",lambda u,v,d: upper(side*(.45+.35*u),83+v*67+14*u,d+3),
                23,73,4,6,24)
    p.cord("Bound",lambda t: upper((t-.5)*1.94,65+8*sin(t*pi),3.7),1.4,36)

    if flight:
        p.cord("Alloy",lambda t: upper(0,mix(79,top,t),10),1.45,42)
        for h in (91,106,122,139):
            p.grid("Stone",16,4,lambda u,v,d:
                   upper(1.14*(u-.5),h+5*v-4*sin(pi*u),10.3+sin(pi*v)))
        height = top-53
        p.grid("Tape",58,8,lambda u,v,d: upper(TAU*u,height-16+32*v,11-d),(318,32),"y",2)
        for h in (height-16,height+16):
            p.grid("Bound",58,2,lambda u,v,d: upper(TAU*u,h,3+7*v))
        p.clasp(lambda x,y,d: upper(.58+x/52,height+y,d),22,35,15)
        p.panel("Lining",lambda u,v,d: upper(.27*(u-.5),top-35+37*v,10+d),15,37,3,5,8)
        for metal,r,lift in [("Bound",8,4),("Alloy",5.4,6)]:
            p.stud(metal,lambda x,y,d: upper(1.68+x/105,y,d),0,111,r,lift)
    else:
        # The lighter base boot laces across the instep.
        for j,h in enumerate((85,100,116,133,150)):
            for side in (-1,1):
                def anchor(x,y,d):
                    return upper(side*(.52+x/60),h+y,d)
                p.stud("Alloy",anchor,0,0,4.6,10)
                p.stud("Bound",anchor,0,0,2.5,11)
                if j<4:
                    p.cord("Tape" if side<0 else "Stone",lambda t:
                           upper(side*(.52-1.04*t),h+16*t,13+1.7*side*sin(pi*t)),1.88,18)
        p.panel("Lining",lambda u,v,d: upper(.36*(u-.5),top-21+21*v,10+d),18,21,3,5,8)

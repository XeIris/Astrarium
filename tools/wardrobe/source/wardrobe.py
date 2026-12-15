"""Build the two full-length fits for the Terrace wardrobe lab in Blender."""
import sys
from pathlib import Path
from math import sin, cos, pi, asin

import bpy

sys.path.insert(0,str(Path(__file__).parent))
from cut import Pattern, SIDES, TAU, bell, crease, ease, export, fit_arm, mix, round_power, spline
from extremities import boot
from hands import hand
from rig import skeleton
from tailoring import attach


# Stations are height above sole, half-width, forward depth and rear depth.
JACKET = [
    (1030,141,86,111),(1090,115,78,105),(1128,111,80,105),(1152,119,84,107),
    (1197,125,91,111),(1232,134,100,113),(1261,142,109,114),
    (1292,150,116,114),(1326,155,112,112),(1350,158,98,106),
    (1388,159,72,95),(1407,139,62,81),(1417,111,55,68),
    (1427,69,47,57),(1430,32,34,46)]
JACKET_FOLDS = [
    (.21,1157,.21,17,9,5),(.40,1175,.33,-29,12,7),(.27,1207,.22,-30,10,4),(.48,1231,.31,18,7,3.1),
    (.58,1237,.34,19,11,-3.),
    (.61,1216,.31,24,9,4),(.68,1166,.38,-28,11,6),(1.38,1152,.43,19,13,7),
    (1.36,1202,.38,31,11,5),(1.05,1324,.38,-30,10,4),
    (2.55,1176,.62,-43,13,6),(2.95,1152,.4,23,13,5),(2.4,1281,.58,61,15,4)]


def chest_relief(x,h,flight):
    # A broad tension bridge carries the zip between the two high points.
    # The cloth falls more steeply below these than it rises from the yoke.
    y = h-1281
    falloff = bell(y/(55 if y>0 else 38))
    fullness = 45 if flight else 42
    panel = fullness*bell((x-69)/54)
    bridge = (14 if flight else 11)*bell(x/42)
    under = 5*bell((h-1239)/33)*bell(x/83)
    return panel*falloff+bridge*bell(y/56)+under


def throat(p,flight):
    def neck(u,v,d):
        h = 1314+235*v
        a = TAU*u
        w,r,z = spline([(1314,100,85,24),(1344,82,77,20),(1374,66,62,6),
                        (1404,57,60,-6),(1424,41,41,-9),(1447,33,35,-12),
                        (1476,32,35,-10),(1500,36,42,-7),(1549,34,38,-10)],h)
        return w*sin(a),h,z+r*cos(a)
    if flight:
        p.grid("Skin",56,40,neck,(290,235))
    else:
        p.grid("Skin",56,22,lambda u,v,d: neck(u,mix(.52,1.,v),d),(290,113))
        def knit(u,v,d):
            x,h,z = neck(u,v*.546,0)
            return x*1.1,h-16*(1.-v),z*1.11
        p.grid("Knit",60,28,knit,(270,132),"y")
        p.cord("Lining",lambda t: knit(t,.98,0),1.8,60)

    for s in SIDES:
        def collar(u,v,d):
            a = mix(.422+.274*v,pi,u)
            r = mix(78,87,v)+d+1.8*sin(2*pi*v+6*u)
            h = mix(1398-16*cos(a)-8*sin(a)-20*ease(.58,1.,u),1466-7*cos(a)-8*sin(a),v)
            return s*r*sin(a),h,-8+r*cos(a)+19*(1-v)*bell(u/.26)
        p.grid("Lining",44,4,lambda u,v,d: collar(.032+.968*u,0,-16*v))
        p.grid("Lining",44,14,lambda u,v,d: collar(u,v,0),(210,65),"xy")
        p.grid("Canvas" if flight else "Indigo",44,14,lambda u,v,d: collar(u,v,4-d),
               (210,65),"xy",1.)
        p.grid("Stone" if flight else "Lining",44,2,lambda u,v,d: collar(u,1,3*v))
        p.grid("Bound",2,16,lambda u,v,d: collar(0,v,4*u))
        p.cord("Bound",lambda t: collar(.018,t,4.1),3.5)
        p.cord("Brass",lambda t: collar(.006,t,6.5),1.26)
        p.panel("Tape",lambda u,v,d: collar(.066+.09*u,.62+.25*v,4+d),18,15,2.3,5,4)
        p.stud("Alloy",lambda x,y,d: collar(.111+x/210,.745+y/65,d),0,0,3,7)


def zip_pull(p,point):
    p.panel("Alloy",lambda u,v,d: point(13*(u-.5),15*v-6,d),13,15,4,6,5)
    p.clasp(lambda x,y,d: point(x+y*.22,y-8,d),8,17,6,"Brass")


def badge(p,surface):
    # The orbit on the breast is sewn into a dark field with a metal planet.
    def ring(t,r):
        return surface(cos(TAU*t)*r,sin(TAU*t)*r,3.4)
    p.grid("Bound",48,8,lambda u,v,d: ring(u,v*26))
    for r,metal in [(26,"Brass"),(23,"Tape"),(11,"Alloy")]:
        p.cord(metal,lambda t: ring(t,r),1.05,48)
    p.cord("Brass",lambda t: surface(30*cos(TAU*t),9*cos(TAU*t)+3*sin(TAU*t),5.),1.5,52)
    for x,y,r in [(15,14,1.5),(-14,-13,1),(-18,7,.85),(20,-6,.9)]:
        p.stud("Light",surface,x,y,r,3.6)


def jacket(p,flight):
    cloth = "Canvas" if flight else "Marine"
    power = .83
    hem = 1106 if flight else 1045
    for s in SIDES:
        def chest(a,h,d=0):
            w,front,back = spline(JACKET,h)
            side = sin(a)
            c = cos(a)
            if not flight:
                ease_at_hip = 1.-ease(1054,1150,h)
                w += 14*ease_at_hip
                front += 20*ease_at_hip
                back += 29*ease_at_hip
            folds = crease(a,h+7*s*side,JACKET_FOLDS)*(1.15 if flight else .74)
            folds *= ease(0,.20,a)*ease(pi,pi-.22,a)
            if flight:
                # Webbing pulls the fabric flat on either side of the buckle.
                strap = bell((min(a,pi-a)-.84)/.4)
                folds *= 1-.92*strap
            r = d+folds
            x = (w+r)*round_power(side,power)
            if c>0:
                depth = (r+front)*round_power(c,power)
                depth += chest_relief(x,h,flight)*ease(0,.46,c)
            else:
                blade = 7*bell((h-1330)/80)*bell((a-2.45)/.42)
                depth = (r+back+blade)*round_power(c,power)
            return s*x,h,depth
        def across(x,h,d=0,back=False):
            w = spline(JACKET,h)[0]
            a = asin(min(abs(x)/w,1.)**(1/power))
            # Re-project onto the folded cloth so hardware and webbing
            # sit above the seam as the silhouette changes.
            for _ in range(2):
                rx,_,z = chest(pi-a if back else a,h)
                if abs(rx)<.01:
                    break
                a = asin(min(1.,sin(a)*(abs(x/rx))**(1/power)))
            _,_,z = chest(pi-a if back else a,h)
            return s*x,h,z+(-d if back else d)
        def split(h):
            return .161*ease(1325 if flight else 1304,1380,h)+.63*ease(1380,1421,h)
        def main(u,v,d):
            h = mix(hem,1417,v)
            a = mix(split(h),pi,u)
            return chest(a,h,-d)
        p.grid(cloth,76,82,main,(393,1430-hem),"xy",.6)
        p.grid("Indigo" if flight else "Ink",20,44,
               lambda u,v,d: chest(mix(1.20-.32*bell((v-.67)/.22),2.08,u),
                                     mix(hem,1298+16*u,v),2.7-d),(100,277),"x",1.2)
        def yoke(t,v,d):
            shoulder = 1382-48*bell((t-.41)/.21)-18*bell((t-.88)/.19)
            if not flight:
                shoulder -= 33*bell((t-.77)/.28)+26*bell(t/.22)
            h = mix(shoulder,1415,v)
            a = mix(.64+.26*v if flight else .22+.5*v,pi,t)
            return chest(a,h,2.8-d)
        p.grid("Indigo" if flight else "Canvas",48,18,yoke,(364,65),"y",1.3)
        if not flight:
            base_trim(p,chest,across,yoke,s,hem)
        def zip_edge(t,w,d):
            h = mix(hem,1382,t)
            x = s*chest(split(h),h)[0]
            return across(x+w,h,d)
        def lapel(u,v,d):
            x,h,z = zip_edge(v,0,0)
            return x*(1-.10*u),h,z-24*u+1.
        p.grid("Canvas" if flight else "Indigo",3,56,lapel)
        p.grid("Bound",4,56,lambda u,v,d: zip_edge(v,u*6,3.4),(6,300))
        p.cord("Brass" if flight else "Lining",lambda t: zip_edge(t,1.3,4.6),1.16,66)
        if flight:
            # Stitched yoke ends behind the shoulder straps.
            p.panel("Canvas",lambda u,v,d: across(27+70*u,1352+8*sin(u*pi)+17*v,d),83,17,2.6,18,5)
        p.cord("Stone" if flight else "Indigo",lambda t: zip_edge(t,10,2),.93,66)
        if flight:
            # Carry the dart from the belt into a shallow curve under the pocket.
            def seam(t):
                h = mix(hem,1241,t)
                return chest(.46+.11*t,h,1.35)
            p.cord("Stone",seam,1.,46)
            p.cord("Stone",lambda t: chest(mix(.16,.91,t),
                   1237+17*(2*t-1)**2+7*t,1.3),1.,36)
        if s<0:
            p.cord("Stone" if flight else "Ink",lambda t: chest(pi, mix(hem,1360,t),1.6),1.1,42)
            if flight:
                p.grid("Indigo",18,10,lambda u,v,d: across(120*u-60,1348+44*v-16*abs(2*u-1),4,True),
                       (120,44),"y")
                p.cord("Stone",lambda t: across(36*t-18,1367,5,True),1.1)
                p.cord("Brass",lambda t: across(11*cos(TAU*t),1367+11*sin(TAU*t),5,True),1.4)
            badge(p,lambda x,y,d: across(60-x,1318+.79*y,d))
        else:
            def pocket(x,y,d):
                return across(55+x,1324+y-x*.15,d)
            p.panel(cloth,lambda u,v,d: pocket(52*(u-.5),-40+44*v,d),52,54,2.5,16,14)
            p.panel("Tape",lambda u,v,d: pocket(55*(u-.5),7*(v-.5),2+d),55,7,3)
            p.cord("Alloy",lambda t: pocket(54*t-27,0,5),.85,18)
            zip_pull(p,lambda x,y,d: pocket(x*.63-19,y*.71,5+d))
            h = 1328 if flight else 1303
            zip_pull(p,lambda x,y,d: across(x,h+y,d+5))
        if flight:
            harness(p,across,s)
        else:
            p.panel("Knit",lambda u,v,d: chest(pi*u,hem+24*v,1+d),367,24,3,52,6)
            p.cord("Lining",lambda t: chest(pi*t,hem+26,5),1.6,64)
            p.panel("Ink",lambda u,v,d: chest(.51+u*.54,1084+34*u+13*v,d),
                    76,13,4.5,16,5)
    p.finish_piece("jacket")
    throat(p,flight)
    p.finish_piece("collar")


def base_trim(p,chest,across,yoke,s,hem):
    # A light yoke, an inset at the waist and a narrow gold return
    # read at full length even when the webbing is off.
    p.cord("Brass",lambda t: yoke(t,0,-.6),1.3,55)
    p.panel("Indigo",lambda u,v,d: chest(mix(.85,1.88,u),
            mix(hem+26,1160+63*u,v),d+3.),103,142,3.3,20,18)
    p.cord("Lining",lambda t: chest(.85+1.03*t,1160+63*t,6.),1.8,22)
    def trim(t):
        h = 1071+282*t
        return chest(.65+.094*bell((h-1281)/50),h,1.7)
    p.cord("Stone",trim,1.04,68)
    if s<0:
        # Small field notebook on the wearer's right hip.
        def case(x,y,d):
            return chest(.82+x/110,1095+y,d+4)
        p.panel("Bound",lambda u,v,d: case(82*u,63*v,d),82,63,12,18,12)
        p.panel("Hide",lambda u,v,d: case(82*u,38+26*v-6*u,d+12),82,29,3.8,18,6)
        p.panel("Lining",lambda u,v,d: case(12+9*u,29+32*v,d+16),9,32,2.6,4,8)
        p.stud("Brass",case,65,44,4,16)
        p.cord("Ink",lambda t: across(40*t-20,1362,5,True),1.25)
        p.cord("Indigo",lambda t: across(13*cos(TAU*t),1362+10*sin(TAU*t),5,True),1.4,40)
        for x in (-25,25):
            p.stud("Brass",lambda a,b,d: across(a,b,d,True),x,1362,2.5,4)
    else:
        # Two enamel tabs above the pocket.
        for i,metal in enumerate(["Lining","Brass"]):
            p.panel(metal,lambda u,v,d: across(45+18*i+15*u,1336+4*v-2*i-2*u,d),
                    15,4,2.5,6,2)


def harness(p,across,s):
    # The webbing runs up the front, across the shoulder and down the back.
    for back in (False,True):
        def strap(x,h,d):
            width = 33 if back else 30
            center = spline([(1100,72),(1180,94),(1246,113),(1300,116),(1360,104),(1408,99)],h)[0]
            at = center+width*x
            point = across(at,h,d+3.6,back)
            if back or h<=1180 or h>=1272:
                return point
            # A tensioned strap spans the hollow under the chest.
            anchor = across(94+width*x,1180,d+3.6)[2]
            high = across(114+width*x,1272,d+3.6)[2]
            line = mix(anchor,high,(h-1180)/92)
            tension = ease(1180,1194,h)*ease(1272,1258,h)
            return point[0],h,point[2]+tension*max(0,line-point[2])
        p.panel("Tape",lambda u,v,d: strap(u-.5,1117+291*v,d),30,291,5,8,53)
        for edge in (-.43,.43):
            p.cord("Bound",lambda t: strap(edge,1117+291*t,4.9),1.14,74)
        for h,w,l in [(1343,37,24),(1254,36,18)]:
            p.clasp(lambda x,y,d: strap(x/30,h+y,d),w,l,11,"Alloy" if h>1300 else "Hide")
            p.panel("Bound",lambda u,v,d: strap(u-.5,h+15+17*v,d+4),30,17,4,7,5)
        p.panel("Tape",lambda u,v,d: strap(u-.5,1353+55*v,d+6),30,55,4,7,9)
    def loop(u,v,d):
        a = v*pi
        x = 99+mix(30,33,v)*(u-.5)
        front = across(x,1408,11+d)[2]
        back = across(x,1408,11+d,True)[2]
        top = 9-10*(u-.5)+d
        return s*x,1408+top*round_power(sin(a),.77),mix(front,back,.5-.5*cos(a))
    p.panel("Tape",loop,31,150,3,8,24)
    p.grid("Alloy",8,4,lambda u,v,d: loop(u,.26+v*.048,4.3),(30,7))


def belt(p):
    def band(a,h,d):
        return (116+d)*round_power(sin(a),.85),h,(96+d)*round_power(cos(a),.85)-16
    p.grid("Tape",96,10,lambda u,v,d: band(TAU*u,1092+42*v,8-d),(702,42),"y",2)
    for h in [1092,1134]:
        p.grid("Bound",96,2,lambda u,v,d: band(TAU*u,h,-4+12*v))
        p.cord("Bound",lambda t: band(TAU*t,h,8),1.6,96)
    def buckle(x,y,d):
        return x,1113+y,88+d-.0018*x*x
    p.panel("Alloy",lambda u,v,d: buckle(47*(u-.5),38*(v-.5),d),47,38,7)
    p.panel("Hide",lambda u,v,d: buckle(32*(u-.5),24*(v-.5),7+d),32,24,2,6,4)
    p.cord("Brass",lambda t: buckle(8*cos(TAU*t),8*sin(TAU*t),10),1.05,32)
    p.cord("Alloy",lambda t: buckle(24*t-12,7*t-3.5,11),1.1,6)
    for s in SIDES:
        for a in (.32,1.29,2.36,2.96):
            p.panel("Bound",lambda u,v,d: band(s*(a+u*.14),1089+48*v,8+d),15,48,5,5,8)
        p.clasp(lambda x,y,d: band(s*(.63+x/115),1113+y,d),27,45,13)

# Each row sets the limb centre (horizontal and forward) and the two radii.
SLEEVE = [
    (949,233,20,32,37),(975,229,14,40,43),(997,225,7,43,48),
    (1035,216,-7,44,52),(1088,205,-21,46,51),(1124,202,-26,47,52),
    (1161,195,-21,46,53),(1236,180,-11,48,59),(1300,164,-5,49,69),
    (1354,154,-5,51,73),(1388,151,-9,42,56),(1405,137,-11,30,33),(1411,129,-9,4,5)]
ARM_FOLDS = [
    (1.75,1001,.71,18,11,7),(-.36,992,.98,-24,11,7),(.18,975,.92,12,9,6),(1.47,983,1.1,-19,13,8),(.51,1023,1.35,-23,12,9),
    (2.24,1034,1.,-16,13,-7),(-.46,1046,.9,19,10,7),(.18,1075,1.05,-17,13,10),
    (1.49,1096,.7,12,13,-7),(-.59,1108,.81,-24,11,7),(2.95,1073,1.4,22,15,9),
    (.08,1134,.9,29,12,-8),(1.05,1168,.65,-26,14,5),(2.7,1157,.91,-24,16,-5),
    (-.4,1287,.5,38,13,4),(.8,1328,.6,-29,12,-4)]
LEG = [
    (146,122,-11,41,46),(213,121,-13,44,50),(251,120,-16,47,54),(290,119,-19,51,60),
    (354,115,-22,56,66),(414,110,-18,56,65),(479,104,-8,53,59),
    (529,102,1,52,57),(558,100,4,54,59),(620,96,4,61,71),
    (692,92,0,70,86),(762,89,-6,78,99),(834,86.5,-11,83.5,107),
    (868,85,-13,85,108),(910,85,-14,85,116),(1020,77,-14,77,110),(1120,58,-14,58,91)]
# Keep the shin and the front of the thigh quieter than the ankle and
# the flexed side of the knee. Each station steers a single tension line.
LEG_FOLDS = [
    (.12,253,1.0,-13,9,7),(.96,267,.73,18,11,8),(-.86,269,.9,22,11,6),
    (.33,291,.84,-22,12,9),(-.59,312,.77,27,11,6),(1.46,296,.69,-24,13,-7),
    (2.89,257,1.,26,12,8),(-2.61,284,1.,-31,12,6),(2.82,316,1.1,36,14,6),
    (.9,347,.84,48,15,4),(-.73,388,.76,-51,16,4),
    (1.46,428,.91,38,16,5),(.59,471,.93,-28,13,-6),(-.74,487,.86,26,13,7),
    (.38,509,.75,19,11,5),(1.44,512,.69,-22,12,-7),
    (2.53,471,.88,28,14,6),(2.99,505,1.12,-20,13,9),(-2.8,533,1.07,21,12,-7),
    (1.08,570,.79,-34,12,-5),(-1.1,542,.6,-24,13,-5),(.42,594,.71,24,14,4),
    (-.37,602,.61,-23,13,6),(2.12,613,.7,26,14,5),(-.4,655,.65,52,17,4),
    (.5,706,.54,-58,14,4),(-.54,775,.64,-48,16,5),(.23,823,.54,32,12,5),
    (-.93,836,.55,-33,12,-6),(-.6,864,.74,28,11,6),(-.38,881,.71,38,11,-7),
    (-.55,914,.7,32,11,6),(.12,936,.65,-27,15,-5),(-.56,982,.43,23,10,4),
    (2.75,824,.88,-26,15,6),(2.97,860,.71,26,12,-6),(3.42,889,.79,34,14,6),
    (2.46,992,.73,27,15,4)]


def utility(p,surface,w,h,cloth,metal):
    def at(x,y,d):
        return surface(x,y,d+2.4*bell(x/(w*.26))*bell(y/(h*.5)))
    def gusset(u,v,d):
        inset = .035*ease(.13,0,v)+.02*ease(.82,1,v)
        tension = 2.7*bell((u-.6)/.26)*bell((v-.35-.32*u)/.09)
        return at(w*(u-.5)*(1.-inset),h*(v-.5),d+tension)
    p.panel(cloth,gusset,w,h,11,16,24)
    p.cord("Stone" if cloth=="Canvas" else "Indigo",lambda t: gusset(.69,t,11.5),.9)
    p.panel(cloth,lambda u,v,d: at(w*(u-.5),h*(.23+.26*v-.047*u),11+d),w,h*.26,6,16,6)
    p.stud(metal,at,0,h*.31,4.2,18)
    p.panel("Bound",lambda u,v,d: at(-w*.43+7*u,h*(v-.5)*.94,d+12),7,h,3,3,24)
    p.cord(metal,lambda t: at(-w*.43+3,h*(t-.5)*.94,16),1.1,24)
    zip_pull(p,lambda x,y,d: at(-w*.43+4+x*.6,h*.37+y,d+16))


def sleeve(p,flight,s):
    cloth = "Canvas" if flight else "Marine"
    def arm(a,h,d=0):
        x,z,w,r = spline(SLEEVE,h)
        fold = crease(a,h+s*6*sin(a),ARM_FOLDS)
        lift = d+fold*(1.02 if flight else .68)-(0 if flight else 5)
        if flight:
            lift += 5*bell((h-997)/64)+3*bell((h-1170)/103)
        return s*(x+(w+lift)*sin(a)),h,z+(r+lift)*cos(a)
    p.grid(cloth,48,96,lambda u,v,d: arm(TAU*u,mix(956,1411,v)),(310,462))
    p.grid("Indigo" if flight else "Canvas",24,20,
           lambda u,v,d: arm(mix(-.62,3.8,u),mix(1335+24*cos(TAU*u),1411,v),2-d),
           (224,83),"y",1.)
    if flight:
        p.grid("Indigo",10,86,lambda u,v,d:
               arm(.32+.56*u-.34*bell((v-.27)/.15),mix(956,1347,v),3.3-d),(27,422),"x",1.)
    else:
        p.cord("Lining",lambda t: arm(mix(-.53,3.72,t),1332+24*cos(TAU*t),2),2.2,56)
    if not flight and s>0:
        # A recessed display and a guarded thumb switch on the left cuff.
        def screen(x,y,d):
            return arm(.82+x/39,994+y,d+3.)
        p.grid("Tape",45,8,lambda u,v,d: arm(TAU*u,969+46*v,4-d),(270,46),"y",1.3)
        p.panel("Alloy",lambda u,v,d: screen(50*(u-.5),50*(v-.5),d),50,50,5)
        p.panel("Glass",lambda u,v,d: screen(41*(u-.5),39*(v-.5),d+5),41,39,2.)
        p.cord("Light",lambda t: screen(13*cos(TAU*t),12*sin(TAU*t),8),.95,30)
        p.cord("Light",lambda t: screen(0,12*t,8.4),1.,4)
        p.stud("Lining",screen,24,0,4,6)
        for i in range(2):
            p.panel("Lining" if i else "Canvas",
                    lambda u,v,d: arm(.34+1.94*u,1266+15*i-20*abs(u-.5)+8*v,d),
                    95,8,2.2,22,4)
    if flight or s<0:
        utility(p,lambda x,y,d: arm(1.04+x/56,1239+y,d+1.6),
                74,117 if flight else 98,cloth,"Alloy")
    p.grid(cloth,48,3,lambda u,v,d: arm(TAU*u,956,-17*v))
    for mat,lo,hi,r in [("Knit",910,962,-3),("Canvas" if flight else "Stone",915,946,4)]:
        def cuff(u,v,d):
            h = mix(lo,hi,v)
            a = TAU*u
            return s*(233+(955-h)*.21+(32+r-d)*sin(a)),h,20+(955-h)*.29+(38+r-d)*cos(a)
        p.grid(mat,40,8,cuff,(220,hi-lo),"y",1.2)
        if r>0:
            for at in (0,1):
                p.grid(mat,40,1,lambda u,v,d: cuff(u,at,12*v))
            p.panel("Tape",lambda u,v,d: cuff(.11+u*.17,.15+v*.7,-d),36,22,3)
            p.clasp(lambda x,y,d: cuff(.20+x/220,.5+y/31,-d),21,23,5)


def trousers(p,flight,s):
    cloth = "Canvas" if flight else "Twill"
    bottom = 209 if flight else 153
    def leg(a,h,d=0):
        x,z,w,r = spline(LEG,h)
        seat = ease(864,952,h)
        bias = s*(5+9*sin(a)+10*bell((h-502)/145)*cos(2*a))
        fold = crease(a,h+bias,LEG_FOLDS)*(1.15 if flight else .70)
        fold *= ease(0,.54,a+pi/2)*ease(0,.54,1.5*pi-a)
        lift = d+fold-(0 if flight else 7*(1.-ease(700,865,h)))
        lift -= (13 if flight else 7)*(1-ease(bottom+20,bottom+53,h))
        lift += (6 if flight else 2)*bell((h-280)/45)
        if flight:
            lift += 4*bell((h-519)/136)
            lift += 3*bell((h-565)/57)*bell(a/.84)
        t = (a+pi/2)/2
        # The inner seam stays on the centre line above the fork. Spread
        # the two leg sections into one waist, keeping fullness at the back.
        front = cos(a)
        depth = (r+lift)*round_power(front,.92)
        if front<0:
            depth *= 1+.16*bell((h-940)/94)
        side = x+(w+lift)*sin(a)
        if h>=867 and (t<.0001 or t>pi-.0001): side = 0.
        broad = (w+x+lift)*round_power(sin(t),.86)
        half = (r+lift)*round_power(cos(t),.85)
        half -= 15*bell((h-960)/90)*ease(.5,-.43,front)
        half += 12*bell((h-952)/82)*bell((t-pi)/.22)
        half += 9*bell((h-971)/69)*bell(t/.7)
        centre = ease(.52,0.,min(t,pi-t))*seat
        front_join = mix(depth,half,seat)
        # Draw a continuous cloth plane over the rising centre seam.
        front_join = mix(front_join,half+(-6 if front>0 else 3)*(1-seat),centre)
        return s*mix(side,broad,seat),h,z+front_join
    p.grid(cloth,68,154,lambda u,v,d: leg(TAU*u-pi/2,mix(bottom,1115 if flight else 1064,v)),(445,902),"x",.2)
    def stripe(t):
        return 1.17-.73*ease(729,1110,t)
    p.grid("Indigo" if flight else "Ink",9,144,
           lambda u,v,d: leg(stripe(mix(bottom,1099 if flight else 1047,v))+.35*(u-.5),
                             mix(bottom,1099 if flight else 1047,v),2.2-d),(22,892),"x",1.3)
    for a in (.0,pi):
        p.cord("Stone" if flight else "Indigo",lambda t:
               leg(a-.22*ease(717,1056,mix(bottom,1087 if flight else 1043,t)),mix(bottom,1087 if flight else 1043,t),.81),.91,113)
    p.panel(cloth,lambda u,v,d: leg(3.02+1.08*u,948+92*v+18*abs(u-.5),d),
            89,108,3.2,18,14)
    if flight:
        # Double darts disappear into the side stripe at the knee.
        for upper in (False,True):
            def dart(t):
                a = mix(-1.04,1.17,t)
                h = 584+13*sin(pi*t) if upper else 493-9*sin(pi*t)
                return leg(a,h,1.15)
            p.cord("Stone",dart,1.08,42)
        p.grid("Tape",4,25,lambda u,v,d: leg(-pi/2+u*.058,974+121*v,3.4),(6,120))
        p.cord("Alloy",lambda t: leg(-pi/2+.009,975+120*t,4),1.,24)
        utility(p,lambda x,y,d: leg(.99+x/78,756+y,d),113,176,cloth,"Hide")
        p.panel("Lining",lambda u,v,d: leg(.11+.125*u+.37*(1-v),955+81*v,d),12,81,3,5,14)
        p.panel("Tape",lambda u,v,d: leg(.29+1.52*u,1007-35*u+34*v,d),
                164,34,6,28,8)
        p.clasp(lambda x,y,d: leg(.45+x/92,1020+y,d),25,38,10)
    else:
        p.panel("Ink",lambda u,v,d: leg(.54+.93*u,964+71*u+12*v,d),108,12,3,18,4)
        p.cord("Stone",lambda t: leg(.53+.93*t,965+71*t,3),1.,22)


def build(flight,rig):
    p = Pattern("Flight" if flight else "Base")
    jacket(p,flight)
    if flight:
        belt(p)
        p.finish_piece("belt")
    for s in SIDES:
        trousers(p,flight,s)
        p.finish_piece("leg")
        boot(p,flight,s)
        p.finish_piece("boot")
    p.fit = fit_arm
    for s in SIDES:
        sleeve(p,flight,s)
        p.finish_piece("sleeve")
        hand(p,flight,s)
        p.finish_piece("hand")
    attach(p.make(),p.pieces,rig)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.file_preview_type = 'NONE'
    rig = skeleton()
    build(True,rig)
    build(False,rig)
    export(Path(__file__).resolve().parents[1]/'wardrobe.glb')

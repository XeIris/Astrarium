"""Interior surfaces behind the speaking portrait's lip opening, in drawing units."""
from math import pi, sin
from terrace import Part, depth, mix, smooth


def build():
    cavity = Part('Cavity','48182d')
    teeth = Part('Teeth','ffe5cb')
    rim = Part('LipReturn','70283a')
    tongue = Part('Tongue','bb5261')

    def lining(u,v,_):
        # Wrap around the teeth and extend up to the corners to block
        # a view through the head from below and at a three-quarter turn.
        x = (32-8*smooth(.7,1.,v))*(2*u-1)
        y = mix(54,85,v)
        return x,y,84+10*(x/32)**4+5*(2*v-1)**4
    cavity.grid(40,16,lining)
    for side in (-1,1):
        def wall(u,v,_):
            x,y,z = lining((side+1)/2,v,'')
            lip_x = side*mix(29.,20.,smooth(.60,1.,v))
            return mix(x,lip_x,u),y,mix(z,depth(lip_x,y)-1.4,u)
        cavity.grid(12,28,wall)

    # Top and bottom share endpoints. The vertex shader carries the
    # same aperture around each sound and rolls both edges inwards.
    for side in (-1,1):
        def edge(u,v,_):
            x = (2*u-1)*24
            return x,68+side*(1-(2*u-1)**2)*8,depth(x,68)-16*v
        rim.grid(60,6,edge)

    def enamel(u,v,_):
        # A continuous upper arch. Thin tooth divisions chatter at menu scale.
        x = 22*(2*u-1)
        edge = 68.7-.007*x*x-.63*smooth(5,18,abs(x))
        return x,mix(57,edge,v),103.6-.012*x*x-1.3*v**6
    teeth.grid(48,10,enamel)

    def tip(u,v,key):
        x = (2*u-1)*20
        t = max(0.,(v-.25)/.75)
        z = mix(98,86,t)-4*(x/20)**2-2.4*smooth(.25,0.,v)
        curl = 9.5*(1.-t)**2 if key=='Curl' else 0.
        y = 73.5+4.5*(x/20)**2-3.8*sin(pi*t)-curl+8*smooth(.25,0.,v)
        return x,y,z
    tongue.grid(36,18,tip,('Curl',))
    # The rim follows the lip aperture in the shader, so keep every station.
    rim.make()
    for item in (cavity,teeth,tongue):
        item.reduce(item.make(),.25)

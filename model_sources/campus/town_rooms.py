"""The rooms behind the towns' windows, as pictures: each is a real room of simple furniture, lit and seen from as far
outside its open front as it is deep, so that the front just fills the frame and the far wall half of it. The shader
finds where a line of sight meets the room's walls and looks that point up in the picture (town_near.gdshaderinc), so a room has
depth as she walks by and costs one texture read.

    model_sources/campus/build.sh town rooms [name ...]

A room is x from -W/2 to W/2, y from 0 to H, and z from 0 at the glass to -D. ROOMS is their order in the array: the shops
first, whose signs town_signs.py paints in the same order, then homes, then where people work.
"""
import bpy, math, random, sys, pathlib

ROOMS, ORDER = {}, ["bakery", "books", "cafe", "grocer", "tailor", "ceramics", "flowers", "cycles",
                    "living", "kitchen", "bedroom", "study", "office", "meeting", "lobby", "lab"]
SIZE = 1024

def room(w, h, d, wall="d8cdb8", floor="8a6242", ceil="e8e4da", warm=1.):
    def wrap(f):
        ROOMS[f.__name__] = (f, w, h, d, wall, floor, ceil, warm); return f
    return wrap

_mats = {}
def rgb(hex_):
    c = [int(hex_[i:i+2], 16)/255. for i in (0, 2, 4)]
    return [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in c]

def mat(colour, rough=.6, metal=0., glow=0., grain=0.):
    key = (colour, rough, metal, glow, grain)
    if key in _mats: return _mats[key]
    m = bpy.data.materials.new(str(len(_mats))); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; c = rgb(colour)+[1.]
    b.inputs["Base Color"].default_value = c; b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if glow: b.inputs["Emission Color"].default_value = c; b.inputs["Emission Strength"].default_value = glow
    if grain:
        # Boards or tiles: a brick pattern in the place's own metres.
        t = m.node_tree; tex = t.nodes.new("ShaderNodeTexBrick"); at = t.nodes.new("ShaderNodeNewGeometry"); tex.inputs["Scale"].default_value = 1.
        tex.inputs["Brick Width"].default_value = grain*(6 if grain < .2 else 1); tex.inputs["Row Height"].default_value = grain; tex.inputs["Mortar Size"].default_value = .004
        tex.inputs["Color1"].default_value = c; tex.inputs["Color2"].default_value = [v*.78 for v in c[:3]]+[1.]; tex.inputs["Mortar"].default_value = [v*.4 for v in c[:3]]+[1.]
        t.links.new(at.outputs["Position"], tex.inputs["Vector"]); t.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    _mats[key] = m; return m

def b(x, y, z, w, h, d, colour, rough=.6, turn=0., **how):
    """A box standing on y with its middle at x, z."""
    bpy.ops.mesh.primitive_cube_add(size=1., location=(x, -z, y+h/2), rotation=(0, 0, math.radians(turn)))
    o = bpy.context.object; o.scale = (w, d, h); o.data.materials.append(mat(colour, rough, **how))
    if min(w, h, d) > .03 and max(w, h, d) < 3.:
        m = o.modifiers.new("b", "BEVEL"); m.width = min(.012, min(w, h, d)*.2); m.segments = 2
    return o

def c(x, y, z, r, h, colour, rough=.5, r2=None, **how):
    """A round thing standing on y."""
    bpy.ops.mesh.primitive_cone_add(vertices=28, radius1=r, radius2=r if r2 is None else r2, depth=h, location=(x, -z, y+h/2))
    o = bpy.context.object; o.data.materials.append(mat(colour, rough, **how)); bpy.ops.object.shade_smooth_by_angle(); return o

def ball(x, y, z, r, colour, rough=.6, squash=1., **how):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r, location=(x, -z, y)); o = bpy.context.object
    o.scale.z = squash; o.data.materials.append(mat(colour, rough, **how)); bpy.ops.object.shade_smooth(); return o

def light(x, y, z, w, d, power, colour=(1., .88, .72)):
    bpy.ops.object.light_add(type="AREA", location=(x, -z, y)); o = bpy.context.object
    o.data.shape = "RECTANGLE"; o.data.size, o.data.size_y, o.data.energy, o.data.color = w, d, power, colour

def pendant(x, y, z, colour="2b2e30", r=.17):
    c(x, y, z, .006, 9., "1b1b1b"); c(x, y, z, r, .16, colour, .4, r*.3); ball(x, y+.03, z, .05, "ffd9a0", glow=9.); light(x, y-.02, z, .2, .2, 44.)

def plant(x, y, z, big=1., pot="b8643c", seed=0):
    r = random.Random(seed); c(x, y, z, .16*big, .30*big, pot, .8, .20*big)
    for _ in range(int(34*max(big, .5))):
        a, up, out = r.random()*6.28, r.uniform(.35, 1.25)*big, r.uniform(.05, .38)*big
        ball(x+out*math.cos(a), y+up, z+out*math.sin(a), r.uniform(.05, .10)*big, r.choice(["3f6b34", "4f7d3c", "2f5630", "5f8f45"]), .5, .45)

def picture(x, y, z, w, h, colour, frame="2a2420", side=0):
    t = 90. if side else 0.
    b(x, y, z, w+.08, h+.08, .04, frame, turn=t); b(x+(-side*.025 if side else 0), y+.04, z+(0 if side else .025), w, h, .02, "ece6d8", turn=t)
    b(x+(-side*.035 if side else 0), y+.04+h*.2, z+(0 if side else .035), w*.6, h*.6, .02, colour, turn=t)

GOODS = ["a8442f", "c98a3a", "3c6a72", "d9c9a4", "5c7a49", "7b3f52", "e0b85a", "31485e", "c4684a", "8e9a78"]
def shelf(x, y, z, w, h, d, rows, stuff, wood="6e4a30", side=0, seed=0, colours=GOODS):
    """Shelves against the back wall, or against a side wall if `side` is -1 or 1, with rows of `stuff`."""
    r = random.Random(seed*31+7)
    def put(f, u, up, out, a, hh, dd, col, **how):
        if side: f(x-side*(out), up, z+u, *( [a, hh] if f is c else [dd, hh, a]), col, **how)
        else: f(x+u, up, z+out, *([a, hh] if f is c else [a, hh, dd]), col, **how)
    put(b, 0, y, .01, w, h, .02, wood)
    for e in (-1, 1): put(b, e*(w/2-.015), y, d/2, .03, h, d, wood)
    for i in range(rows+1): put(b, 0, y+(h-.03)*i/rows, d/2, w, .03, d, wood)
    gap = h/rows
    for i in range(rows):
        up = y+(h-.03)*i/rows+.03; u = -w/2+.06
        while u < w/2-.10:
            if stuff == "books":
                a = r.uniform(.022, .055); hh = gap*r.uniform(.55, .84); put(b, u+a/2, up, d*.55, a, hh, d*.7, r.choice(colours), rough=.7); u += a+(.003 if r.random() < .93 else .12)
            elif stuff == "bread":
                a = r.uniform(.16, .30); o = ball(x+u+a/2 if not side else x-side*d*.55, up+.06, z+d*.55 if not side else z+u+a/2, .085, r.choice(["b9763a", "a4632d", "cb8f4c", "8c5426"]), .7, .75); o.scale.x = a/.17 if not side else 1.; o.scale.y = 1. if not side else a/.17; u += a+.03
            elif stuff == "jars":
                a = r.uniform(.045, .075); hh = gap*r.uniform(.35, .6); put(c, u+a, up, d*.55, a, hh, d, r.choice(colours), rough=.25); u += 2*a+.02
            elif stuff == "pots":
                a = r.uniform(.05, .12); hh = gap*r.uniform(.3, .7); put(c, u+a, up, d*.55, a*.7, hh, d, r.choice(["d8cfc0", "5b7f86", "b46a45", "2f3f4c", "c2a878", "e6e0d2"]), rough=.2, r2=a); u += 2*a+.05
            elif stuff == "folds":
                a = r.uniform(.24, .32); col = r.choice(colours); hh = gap*r.uniform(.3, .75); n = max(2, int(hh/.035))
                for k in range(n): put(b, u+a/2, up+.036*k, d*.5, a, .033, d*.8, r.choice([col, col, r.choice(colours)]), rough=.95)
                u += a+.05
            else:
                a = r.uniform(.12, .30); put(b, u+a/2, up, d*.5, a, gap*r.uniform(.3, .7), d*.7, r.choice(colours), rough=.6); u += a+.03

def table(x, z, w=.7, d=.7, h=.74, top="7a5236", leg="2b2b2b"):
    b(x, h-.03, z, w, .035, d, top, .4)
    for i in (-1, 1):
        for j in (-1, 1): b(x+i*(w/2-.05), 0, z+j*(d/2-.05), .04, h-.03, .04, leg)

def chair(x, z, turn=0., seat="6e4a30", leg="2b2b2b", back=.86):
    s, k = math.sin(math.radians(turn)), math.cos(math.radians(turn)); at = lambda u, v: (x+u*k+v*s, z-u*s+v*k)
    b(*(lambda p: (p[0], .43, p[1]))(at(0, 0)), .42, .04, .42, seat, turn=turn); b(*(lambda p: (p[0], .58, p[1]))(at(0, -.20)), .40, back-.58, .025, seat, turn=turn)
    for u in (-.18, .18):
        for v in (-.18, .18): b(*(lambda p: (p[0], 0, p[1]))(at(u, v)), .03, .44 if v > 0 else back, .03, leg, turn=turn)

def counter(x, z, w, d, h, front, top="d9d2c4", glass=0.):
    b(x, 0, z, w, h, d, front); b(x, h, z, w+.06, .04, d+.06, top, .25)

# ---- shops: 5.2 m of front, 3.5 m high

@room(5.2, 3.5, 6., "e2d2b0", "a9835c")
def bakery():
    shelf(0, .95, -5.96, 4.4, 1.7, .36, 4, "bread", "8a5c36", seed=1); b(0, 0, -5.75, 4.4, .92, .45, "7b5233")
    counter(.5, -3.7, 3.4, .7, .92, "3f5a50"); b(.5, .96, -3.62, 3.3, .34, .5, "c9dadd", .05)
    r = random.Random(2)
    for i in range(16): ball(-.95+i*.19, 1.02, -3.5+.12*(i % 2), .065, r.choice(["c98d49", "a8642c", "dba860", "7a4524"]), .6, .7)
    table(-1.9, -1.6); chair(-1.9, -2.3); chair(-1.9, -.9, 180); plant(2.2, 0, -1., 1.1, seed=3)
    for x in (-.8, .5, 1.8): pendant(x, 2.35, -3.6, "d8a24a")
    b(0, 2.75, -5.93, 3.4, .5, .05, "26302c"); shelf(2.58, .2, -3.6, 2.2, 2.2, .3, 5, "bread", "8a5c36", 1, 4)

@room(5.2, 3.5, 6., "4a5a52", "6f4c33")
def books():
    shelf(0, 0, -5.97, 5.0, 2.9, .3, 8, "books", "4c3423", seed=5)
    shelf(-2.58, 0, -3.4, 4.6, 2.9, .28, 8, "books", "4c3423", -1, 6); shelf(2.58, 0, -3.4, 4.6, 2.9, .28, 8, "books", "4c3423", 1, 7)
    table(0, -2.2, 1.7, .95, .78, "8a5f3c"); r = random.Random(8)
    for i in range(22): b(r.uniform(-.75, .75), .78+.03*(i % 4), r.uniform(-2.55, -1.85), .16, .03, .23, r.choice(GOODS), turn=r.uniform(-20, 20))
    b(-1.35, 0, -4.4, .8, .44, .8, "8c3f34", .95); b(-1.35, .44, -4.72, .8, .5, .18, "8c3f34", .95)
    for x, z in ((-1., -2.2), (1., -2.2), (0., -4.6)): pendant(x, 2.4, z, "c9b37a", .2)
    b(0, .005, -3.0, 2.4, .01, 3.4, "7d3b33", .95)

@room(5.2, 3.5, 6., "cfd6cc", "9a9086")
def cafe():
    counter(.8, -4.4, 3.0, .7, 1.05, "7a4b34", "3a3a3c"); b(1.5, 1.09, -4.4, .75, .48, .5, "b9bdc0", .2, metal=1.); c(.4, 1.09, -4.35, .09, .3, "2b2b2b")
    shelf(0, 1.35, -5.97, 4.6, 1.5, .26, 3, "jars", "5b3d28", seed=9); b(0, 0, -5.8, 4.6, .95, .4, "46606a")
    for x, z in ((-1.8, -1.3), (.2, -1.5), (1.9, -1.2), (-1.8, -3.2)):
        c(x, .72, z, .34, .03, "d9d3c6", .3); c(x, 0, z, .03, .72, "222222"); c(x, 0, z, .2, .02, "222222"); chair(x-.55, z, 90, "b48a5a"); chair(x+.55, z, -90, "b48a5a"); c(x+.08, .75, z, .04, .08, "f0ece2")
    for x, z in ((-1.8, -1.3), (.2, -1.5), (1.9, -1.2), (.2, -4.2), (1.5, -4.2)): pendant(x, 2.2, z, "2f5a55")
    picture(-2.58, 1.3, -3.2, 1.2, .9, "c4684a", side=-1); plant(-2.2, 0, -5.0, 1.3, "55606a", 10); b(1., 2.85, -5.9, 2.4, .5, .05, "1f2523")

@room(5.2, 3.5, 6., "dfe0d0", "b7ab98")
def grocer():
    r = random.Random(11); fruit = ["c8382c", "e08a2a", "e6c33a", "6d9a3a", "3f6e34", "8c4a78", "c9b06a", "a6452e"]
    for side in (-1, 1):
        for k in range(3):
            for j in range(4):
                x, y, z = side*(1.05+.44*k), .42+.24*k, -.9-1.05*j; b(x, 0, z, .42, y, .95, "8f6a44"); col = fruit[(j*3+k+(side > 0)*4) % 8]
                for u in range(3):
                    for v in range(7): ball(x-.13+.13*u, y+.05, z-.39+.13*v, .068, col, .35)
    shelf(0, .2, -5.97, 4.9, 2.6, .34, 6, "jars", "8f6a44", seed=12); counter(0, -5.0, 1.6, .55, .95, "4a6b48")
    for x, z in ((-1.4, -1.6), (1.4, -1.6), (-1.4, -3.6), (1.4, -3.6), (0., -4.9)): pendant(x, 2.45, z, "3f6b48", .2)
    for i in range(5): plant(-2.1+1.05*i, 2.72, -5.6, .45, seed=20+i)

@room(5.2, 3.5, 6., "d6c6bb", "7c5a42")
def tailor():
    shelf(0, .1, -5.97, 3.0, 2.6, .36, 6, "folds", "5b3d28", seed=13); r = random.Random(14)
    for side in (-1, 1):
        b(side*2.25, 1.62, -3.3, .03, .03, 3.6, "a8894e", .3, metal=1.)
        for i in range(26): b(side*2.25, .72+r.uniform(0, .12), -1.6-i*.135, .46, .88, .05, r.choice(GOODS), .95, turn=r.uniform(-6, 6))
        shelf(side*2.58, 1.95, -3.3, 3.4, .7, .3, 1, "folds", "5b3d28", side, 15+side)
    for x in (-1.1, 1.0):
        c(x, 0, -1.0, .16, .03, "2b2b2b"); c(x, 0, -1.0, .015, .9, "2b2b2b"); c(x, .85, -1.0, .17, .38, "31485e" if x < 0 else "a8442f", .95, .20); c(x, 1.23, -1.0, .20, .26, "31485e" if x < 0 else "a8442f", .95, .07); c(x, .45, -1., .27, .45, "d9c9a4", .95, .17)
    table(0, -3.4, 1.5, .9, .9, "8a5f3c")
    for i in range(3): b(-.45+.45*i, .9, -3.4, .34, .10, .5, GOODS[i*2], .95)
    for x, z in ((-1.2, -1.4), (1.2, -1.4), (0, -3.4), (0, -5.)): pendant(x, 2.7, z, "d9d2c0", .22)

@room(5.2, 3.5, 6., "ece7dc", "b9a88e")
def ceramics():
    shelf(0, .3, -5.97, 4.9, 2.5, .34, 5, "pots", "c7a273", seed=16); shelf(-2.58, .3, -3.2, 3.8, 2.5, .3, 5, "pots", "c7a273", -1, 17); shelf(2.58, .3, -3.2, 3.8, 2.5, .3, 5, "pots", "c7a273", 1, 18)
    for x, z in ((-.8, -1.6), (.9, -2.4), (-.6, -3.8)):
        b(x, 0, z, .8, .8, .8, "d9d3c6"); r = random.Random(int(z*10))
        for i in range(5): h = r.uniform(.15, .5); c(x+r.uniform(-.28, .28), .8, z+r.uniform(-.28, .28), r.uniform(.05, .10), h, r.choice(["5b7f86", "b46a45", "2f3f4c", "c2a878"]), .2, r.uniform(.04, .13))
    for x, z in ((-.8, -1.6), (.9, -2.4), (-.6, -3.8), (1.2, -4.8)): pendant(x, 2.5, z, "efe9dc", .24)

@room(5.2, 3.5, 6., "c9d2c2", "8c8479")
def flowers():
    r = random.Random(21); bloom = ["d64a5c", "f0c43c", "e98ab0", "f4efe2", "8a63b0", "e67a35", "c9304a"]
    for k in range(3):
        for i in range(8):
            x, y, z = -2.2+.63*i+.1*(k % 2), .12+.34*k, -1.2-.75*k; b(x, 0, z, .5, y, .5, "7b6a55"); c(x, y, z, .11, .28, "8d9698", .35, .14, metal=1.); col = bloom[(i*2+k) % 7]
            for _ in range(16): a, q = r.random()*6.28, r.random()**.5*.20; ball(x+q*math.cos(a), y+.42+r.uniform(-.05, .10), z+q*math.sin(a), .042, col, .7)
            for _ in range(8): a, q = r.random()*6.28, r.random()*.17; ball(x+q*math.cos(a), y+.33, z+q*math.sin(a), .06, "4a7a3a", .6)
    counter(0, -4.7, 2.4, .7, .95, "4b5f4a", "a97c4f"); shelf(0, 1.2, -5.97, 4.4, 1.5, .3, 3, "pots", "7b5a3c", seed=22)
    for i in range(7): plant(-2.1+.7*i, 2.55+.12*(i % 2), -3.6-.5*(i % 3), .5, seed=30+i)
    for x in (-1.5, 0., 1.5): pendant(x, 2.35, -2.4, "3a4a42")

@room(5.2, 3.5, 6., "b9c0c2", "77736c")
def cycles():
    def bike(x, y, z, col, turn=0.):
        import mathutils
        for u in (-.52, .52):
            bpy.ops.mesh.primitive_torus_add(major_radius=.33, minor_radius=.018, location=(x+u*math.cos(math.radians(turn)), -z+u*math.sin(math.radians(turn)), y+.35), rotation=(math.pi/2, 0, math.radians(turn))); bpy.context.object.data.materials.append(mat("1d1d1f"))
        pts = {"bb": (-.08, .30), "seat": (-.22, .82), "head": (.36, .80), "rear": (-.52, .35), "front": (.52, .35)}
        for i, j in (("bb", "seat"), ("bb", "head"), ("seat", "head"), ("rear", "bb"), ("rear", "seat"), ("front", "head")):
            (u0, v0), (u1, v1) = pts[i], pts[j]; L = math.hypot(u1-u0, v1-v0); k = math.radians(turn); m = ((u0+u1)/2, (v0+v1)/2)
            bpy.ops.mesh.primitive_cylinder_add(radius=.018, depth=L, location=(x+m[0]*math.cos(k), -z+m[0]*math.sin(k), y+m[1]))
            o = bpy.context.object; o.rotation_euler = mathutils.Vector(((u1-u0)*math.cos(k), (u1-u0)*math.sin(k), v1-v0)).to_track_quat("Z", "Y").to_euler(); o.data.materials.append(mat(col, .3))
        b(x-.22*math.cos(math.radians(turn)), y+.86, z+.22*math.sin(math.radians(turn)), .24, .05, .12, "1b1b1b", turn=turn)
    for i, col in enumerate(["c4402f", "2f6a78", "e0a63a", "3c4650", "5f8a52"]): bike(-1.7+.85*i, 0, -1.5-.35*(i % 2), col, 62)
    for i, col in enumerate(["d8d2c4", "a8442f", "31485e"]): bike(-1.55+1.6*i, 1.75, -5.7, col)
    b(-1.2, 0, -4.6, 2.0, .9, .7, "7d5a3c"); shelf(2.58, .2, -3.8, 3.2, 2.2, .3, 5, "boxes", "50555a", 1, 25); b(0, 1.55, -5.95, 4.8, .9, .04, "8d6a48")
    for x, z in ((-1.4, -1.6), (.8, -1.6), (-.6, -4.4)): b(x, 3.2, z, 1.3, .06, .12, "fff1d8", glow=6.); light(x, 3.15, z, 1.3, .2, 60., (1., .9, .75))

# ---- homes: 3.1 m high, as wide as a bay or two

def curtains(w, h, colour):
    for side in (-1, 1):
        for i in range(5): c(side*(w/2-.06-.09*i), .15, -.16-.03*(i % 2), .055, h-.5, colour, .95)

@room(3.4, 3.0, 4.2, "cdbfa6", "7d5638")
def living():
    b(0, .005, -2.2, 2.4, .01, 2.6, "7a3f38", .95); b(-.2, 0, -3.5, 1.9, .42, .85, "4f6470", .95); b(-.2, .42, -3.85, 1.9, .42, .2, "4f6470", .95)
    for x in (-.85, .45): b(x, .46, -3.62, .42, .32, .14, "c98a3a", .95, turn=8)
    table(-.1, -2.3, .9, .5, .4, "8a5f3c"); shelf(1.68, 0, -2.9, 1.7, 2.2, .28, 6, "books", "5b3d28", 1, 41); picture(-.2, 1.35, -4.17, 1.0, .7, "3c6a72"); plant(1.2, 0, -.9, .9, seed=42)
    c(-1.35, 0, -3.6, .015, 1.5, "a8894e", .3); c(-1.35, 1.45, -3.6, .2, .26, "ffe2b0", .6, .13, glow=2.5); light(-1.35, 1.4, -3.5, .3, .3, 30.); pendant(0, 2.1, -2.2, "d9cba8", .25)

@room(3.4, 3.0, 4.2, "e0ddcf", "b0a693")
def kitchen():
    b(0, 0, -3.85, 3.3, .88, .62, "50685e"); b(0, .88, -3.83, 3.34, .04, .66, "d8d0c0", .3); b(-.9, 1.5, -4.0, 1.4, .8, .34, "50685e"); b(1.1, 1.5, -4.0, 1.0, .8, .34, "50685e")
    for i in range(12): b(-1.55+.28*i, .93, -4.18, .27, .5, .02, "eceade" if i % 2 else "cfdcd6", .2)
    b(.35, .92, -3.8, .6, .02, .5, "1b1b1b", .1); c(.25, .94, -3.75, .11, .16, "a8442f", .3); table(0, -1.9, 1.3, .8, .75, "9a6d44"); chair(-.95, -1.9, 90, "d8c9a6"); chair(.95, -1.9, -90, "d8c9a6"); chair(0, -2.7, 0, "d8c9a6")
    c(.1, .75, -1.9, .14, .09, "5b7f86", .2, .2); r = random.Random(43)
    for i in range(6): ball(.1+r.uniform(-.1, .1), .87, -1.9+r.uniform(-.1, .1), .045, r.choice(["d8842a", "c8382c", "6d9a3a"]), .4)
    pendant(0, 1.95, -1.9, "c4684a", .24); shelf(1.68, 1.1, -2.2, 1.2, 1.0, .22, 3, "jars", "9a6d44", 1, 44)

@room(3.4, 3.0, 4.2, "b9c4c6", "8c6a4a")
def bedroom():
    b(-.1, 0, -3.0, 1.7, .35, 2.1, "8a5f3c"); b(-.1, .35, -2.95, 1.66, .20, 2.0, "e8e2d4", .95); b(-.1, .50, -2.6, 1.72, .10, 1.4, "7b8fa0", .95); b(-.1, 0, -4.08, 1.8, 1.15, .08, "8a5f3c")
    for x in (-.52, .32): b(x, .55, -3.7, .62, .14, .4, "f2eee4", .95)
    for x in (-1.3, 1.1): b(x, 0, -3.8, .44, .5, .4, "8a5f3c"); c(x, .5, -3.8, .07, .2, "b46a45"); c(x, .7, -3.8, .15, .2, "ffe0b0", .6, .10, glow=2.5); light(x, 1., -3.7, .2, .2, 14.)
    b(1.45, 0, -1.7, .5, 2.1, 1.3, "6e4a30"); picture(-.1, 1.55, -4.17, 1.1, .6, "c98a3a"); b(0, .005, -1.3, 2., .01, 1.2, "d9cba8", .95); pendant(0, 2.3, -2.2, "efe6d4", .24)

@room(3.4, 3.0, 4.2, "a89a80", "6f4c33")
def study():
    shelf(0, 0, -4.17, 3.3, 2.6, .3, 7, "books", "5b3d28", seed=45); table(-.5, -1.7, 1.5, .75, .76, "7a5236"); chair(-.5, -2.45, 0, "8c3f34"); b(-.5, .76, -1.7, .5, .32, .03, "20262a", .2)
    b(-.9, .76, -1.6, .3, .03, .21, "ece6d8"); c(.05, .76, -1.8, .015, .4, "a8894e"); c(.05, 1.12, -1.8, .12, .14, "2f5a48", .4, .07); light(.05, 1.1, -1.75, .15, .15, 16.); ball(1.15, 1.15, -2.9, .22, "3c6a72", .3); c(1.15, 0, -2.9, .05, .95, "5b3d28")
    b(0, .005, -2.2, 2.4, .01, 2.2, "31485e", .95); pendant(0, 2.2, -2.4, "c9b37a", .2)

# ---- where people work

def panels(w, d, h, rows=2, cols=3, power=26.):
    for i in range(rows):
        for j in range(cols):
            x, z = (i+.5-rows/2)*w/rows, -(j+.5)*d/cols
            b(x, h-.03, z, .6, .03, 1.2, "f7f6f0", glow=2.); light(x, h-.06, z, .6, 1.2, power, (1., .95, .86))

@room(4.8, 3.2, 7., "dcdcd6", "6c727a", "ececea")
def office():
    r = random.Random(51)
    for j in range(3):
        for i in (-1, 1):
            x, z = i*1.25, -1.5-1.9*j; b(x, .72, z, 1.7, .035, 1.5, "d9d4c8", .4)
            for k in (-.8, .8): b(x+k, 0, z, .04, .72, 1.4, "3a3f45")
            b(x, .75, z, 1.7, .35, .03, "5f7a86", .95)
            for s in (-1, 1): b(x+r.uniform(-.3, .3), .86, z+s*.22, .56, .34, .025, "15181b", .15); b(x+r.uniform(-.4, .4), 0.44, z+s*1.05, .48, .07, .46, "2f3438", .95); b(x, .5, z+s*1.28, .44, .5, .05, "2f3438", .95); c(x+.0, 0, z+s*1.05, .03, .44, "222222")
            b(x+.6, .755, z+.4, .22, .05, .3, r.choice(GOODS))
    shelf(0, 0, -6.96, 3.6, 1.2, .34, 3, "books", "c9c4b8", seed=52); plant(2.1, 0, -.7, 1.2, "e0ddd4", 53); plant(-2.1, 0, -6.3, 1.4, "e0ddd4", 54); b(0, 1.5, -6.97, 2.2, 1.1, .03, "f2f2ee", .2); panels(4.8, 7., 3.2)

@room(4.8, 3.2, 7., "c4ccd0", "5a5550", "ececea")
def meeting():
    b(0, .72, -3.6, 1.3, .05, 3.8, "8a5f3c", .35); b(0, 0, -3.6, .5, .72, 2.4, "3a3f45")
    for j in range(5):
        for i in (-1, 1): b(i*1.0, .42, -2.0-.8*j, .48, .08, .48, "8c3f34" if (i+j) % 2 else "31485e", .95); b(i*1.24, .5, -2.0-.8*j, .06, .5, .46, "8c3f34" if (i+j) % 2 else "31485e", .95); c(i*1.0, 0, -2.0-.8*j, .2, .42, "50555a", .3, .03)
    b(0, 1.1, -6.95, 2.6, 1.45, .05, "11161b", .1); b(0, 1.2, -6.90, 2.4, 1.25, .02, "2f6a88", .3, glow=.8); plant(-2., 0, -6.4, 1.5, "e0ddd4", 55); b(2.37, .9, -3.6, .03, 1.3, 3., "f2f2ee", .2)
    for j in range(3): b(0, 2.55, -2.3-1.3*j, .1, .05, 1.1, "fff3dc", glow=7.); light(0, 2.5, -2.3-1.3*j, .3, 1.1, 42., (1., .92, .8))

@room(4.8, 3.2, 7., "b9a88c", "a39c92", "e6e2d8")
def lobby():
    for i in range(16): b(-2.25+.3*i, 0, -6.96, .2, 3.2, .06, "8a5f3c", .4)
    counter(0, -5.4, 2.8, .7, 1.05, "3f4a4c", "e2ddd2"); b(-.5, 1.09, -5.4, .5, .3, .03, "15181b", .2); c(1.0, 1.09, -5.4, .07, .25, "5b7f86", .2, .1); plant(1.0, 1.25, -5.4, .4, seed=56)
    for x in (-1.5, 1.5): b(x, 0, -2.6, 1.4, .4, .7, "56707a", .95); b(x, .4, -2.9, 1.4, .35, .14, "56707a", .95)
    b(0, 0, -2.4, .9, .32, .6, "2f2a26", .3); b(0, .005, -2.5, 4.2, .01, 2.2, "8d8574", .95); plant(-2.05, 0, -4.2, 1.8, "3a3f45", 57); plant(2.05, 0, -.8, 1.6, "3a3f45", 58)
    for x in (-1.3, 0, 1.3): pendant(x, 2.1, -5.3, "c9a867", .15)
    for j in range(3): b(0, 3.17, -1.2-2.2*j, 3.8, .03, .10, "fff0d8", glow=8.); light(0, 3.14, -1.2-2.2*j, 3.8, .2, 80., (1., .9, .74))

@room(4.8, 3.2, 7., "e6e8e6", "8d9698", "f0f0ee")
def lab():
    r = random.Random(61)
    for x in (-1.45, 1.45):
        b(x, 0, -3.3, .9, .88, 5., "7f9aa0"); b(x, .88, -3.3, .96, .04, 5.06, "23282b", .25); b(x, 1.45, -3.3, .34, .03, 4.6, "c9cdcd", .3)
        for i in range(14):
            z = -1.1-.34*i; q = r.random()
            if q < .4: c(x+r.uniform(-.25, .25), .92, z, r.uniform(.03, .07), r.uniform(.1, .28), r.choice(["bcd6da", "e0b85a", "7fb0a0", "c9dadd"]), .08, r.uniform(.015, .05))
            elif q < .7: b(x+r.uniform(-.2, .2), .92, z, r.uniform(.2, .4), r.uniform(.18, .4), .26, r.choice(["e6e6e2", "3c4650", "4f7d86"]), .4)
            b(x, 1.48, z, .2, r.uniform(.08, .2), .1, r.choice(GOODS))
        for i in range(3): c(x*.45, 0, -1.8-1.4*i, .2, .03, "50555a"); c(x*.45, 0, -1.8-1.4*i, .025, .6, "50555a"); c(x*.45, .6, -1.8-1.4*i, .17, .06, "2f3438", .8)
    b(0, 0, -6.6, 1.8, 2.2, .7, "d9dcda", .4); b(0, 1.0, -6.23, 1.5, .8, .02, "a9c4c9", .1, glow=.5); shelf(2.38, 1.2, -5.6, 1.6, 1.5, .3, 4, "jars", "c9cdcd", 1, 62); panels(4.8, 7., 3.2)

def make(name, out):
    f, w, h, d, wall, floor, ceil, warm = ROOMS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True); _mats.clear(); random.seed(name); s = bpy.context.scene
    b(0, -.1, -d/2, w+.4, .1, d+.4, floor, .45, grain=.6 if floor in ("b7ab98", "9a9086", "b0a693", "a39c92", "8d9698", "6c727a") else .11); b(0, h, -d/2, w+.4, .1, d+.4, ceil, .9); b(0, -.1, -d-.1, w+.4, h+.2, .2, wall, .85)
    for side in (-1, 1): b(side*(w/2+.1), -.1, -d/2, .2, h+.2, d+.4, wall, .85); b(side*(w/2-.01), 0, -d/2, .02, .11, d+.4, "e6e1d5", .5)
    b(0, 0, -d+.01, w, .11, .02, "e6e1d5", .5); f()
    # A little of the day comes in at the front, over whatever lamps are lit.
    light_ = bpy.data.lights.new("day", "AREA"); light_.shape = "RECTANGLE"; light_.size, light_.size_y, light_.energy, light_.color = w, h, 22.*w*h, (.86, .93, 1.)
    o = bpy.data.objects.new("day", light_); o.location = (0, -.05, h/2); o.rotation_euler = (math.radians(-90), 0, 0); s.collection.objects.link(o); o.visible_camera = False
    cam = bpy.data.objects.new("eye", bpy.data.cameras.new("eye")); s.collection.objects.link(cam); s.camera = cam
    cam.location = (0, -d, h/2); cam.rotation_euler = (math.radians(90), 0, 0); cam.data.sensor_fit = "HORIZONTAL"; cam.data.sensor_width = 36.; cam.data.lens = 36.*d/w; cam.data.clip_start = d+.001
    r = s.render; r.engine = "CYCLES"; s.cycles.samples = 40; s.cycles.use_denoising = True; s.cycles.max_bounces = 4; r.resolution_x = r.resolution_y = SIZE; r.pixel_aspect_x = max(1., w/h); r.pixel_aspect_y = max(1., h/w)
    try:
        p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "METAL"; p.get_devices()
        for q in p.devices: q.use = True
        s.cycles.device = "GPU"
    except Exception as e: print('Error: no GPU,', e)
    w_ = bpy.data.worlds.new("w"); s.world = w_; w_.use_nodes = True; w_.node_tree.nodes["Background"].inputs[0].default_value = (.03, .035, .04, 1.)
    s.view_settings.view_transform = "AgX"; s.view_settings.exposure = .2; r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGB"; r.filepath = str(pathlib.Path(out)/f"room_{name}.png")
    bpy.ops.render.render(write_still=True); print("SURFACE room", name, flush=True)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--")+1:]
    for name in argv[1:] or ORDER: make(name, argv[0])

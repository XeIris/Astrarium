"""What the people's models are built with: rings and sheets of points in barefoot metres, +y up and +z forward,
their joint shares, and a writer for the file Godot imports.

They move by the explorer's own joints (tools/wardrobe/source/joints.py), so one set of baked movements serves
everybody. A broad build has its arms and hips set wider apart and nothing else moved.
"""
from pathlib import Path
import json
import struct
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"tools/wardrobe/source"))
from joints import BONES  # noqa: E402
from rig import ORDER, arm_chain, combine, leg_chain, trunk_chain  # noqa: E402

TAU = 2*np.pi
# What a point is made of. sim/expedition/people/folk.gd colours them in this order.
SLOTS = ["skin", "face", "hair", "top", "trim", "under", "bottom", "belt", "shoe", "sole", "bag", "strap", "metal", "phone",
         "screen", "lining"]
WIDER = {"slight": 0., "broad": .036}
HIPS = {"slight": 0., "broad": .005}

# Height, half width, front, back and how square the section is, of the body under the clothes.
TRUNK = {
    "slight": [
        (.845, .118, .066, .094, 2.1), (.870, .137, .076, .106, 2.2), (.900, .146, .082, .114, 2.25), (.950, .147, .085, .112, 2.25), (1.000, .138, .082, .101, 2.2),
        (1.050, .118, .075, .087, 2.1), (1.100, .101, .068, .080, 2.1), (1.140, .097, .068, .082, 2.05), (1.180, .102, .080, .088, 2.05),
        (1.220, .111, .100, .092, 2.05), (1.250, .118, .110, .094, 2.05), (1.285, .124, .100, .093, 2.1), (1.310, .134, .081, .086, 2.1),
        (1.330, .140, .066, .076, 2.05), (1.345, .130, .056, .070, 2.), (1.360, .104, .048, .064, 2.), (1.378, .072, .041, .057, 2.), (1.395, .050, .037, .050, 2.)],
    "broad": [
        (.845, .118, .074, .092, 2.1), (.870, .136, .084, .104, 2.2), (.900, .146, .091, .111, 2.25), (.950, .148, .094, .108, 2.25), (1.000, .145, .093, .100, 2.2),
        (1.050, .138, .092, .095, 2.2), (1.100, .135, .092, .094, 2.2), (1.150, .139, .096, .098, 2.2), (1.200, .148, .104, .104, 2.2),
        (1.250, .156, .109, .108, 2.2), (1.285, .162, .105, .106, 2.2), (1.310, .172, .091, .098, 2.15), (1.332, .180, .074, .087, 2.05),
        (1.348, .168, .064, .080, 2.), (1.363, .132, .056, .074, 2.), (1.380, .092, .051, .066, 2.), (1.397, .062, .047, .058, 2.)]}
# The same below the waist for what hangs from it: straight down from the widest of the hips.
FALL = {"slight": [(.300, .153, .090, .116, 2.2), (.930, .153, .090, .116, 2.2)], "broad": [(.300, .156, .098, .115, 2.25), (.930, .156, .098, .115, 2.25)]}
# Along the arm from the shoulder, 1 the elbow and 2 the wrist: across, and front to back.
ARM = [(0., .038, .044), (.35, .036, .042), (.75, .031, .036), (1., .029, .033), (1.3, .029, .035), (1.65, .022, .030), (2., .0175, .0265)]
# Height, half width, front and back of the leg from its own middle.
LEG = [(.030, .034, .040, .052), (.071, .031, .036, .046), (.150, .032, .034, .048), (.260, .043, .040, .066), (.350, .049, .044, .072), (.430, .046, .046, .056),
       (.508, .049, .052, .052), (.600, .058, .062, .062), (.700, .066, .072, .078), (.790, .070, .077, .092), (.850, .066, .074, .096), (.940, .050, .060, .080)]
THICKER = {"slight": (1., 1.), "broad": (1.2, 1.06)}


def smooth(a, b, x):
    t = np.clip((np.asarray(x, dtype=float)-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def bell(x):
    return np.exp(-np.square(x))


def table(rows, at):
    """Each column of `rows` at `at`, by a cubic that does not overshoot."""
    rows = np.asarray(rows, dtype=float)
    x, y = rows[:, 0], rows[:, 1:]
    h = np.diff(x)[:, None]
    slope = np.diff(y, axis=0)/h
    m = np.zeros_like(y)
    m[0], m[-1] = slope[0], slope[-1]
    both = slope[:-1]*slope[1:]
    m[1:-1] = np.where(both > 0, 2*both/np.where(both > 0, slope[:-1]+slope[1:], 1.), 0.)
    at = np.clip(np.atleast_1d(np.asarray(at, dtype=float)), x[0], x[-1])
    i = np.clip(np.searchsorted(x, at)-1, 0, len(x)-2)
    t = ((at-x[i])/h[i, 0])[:, None]
    a, b = y[i], y[i+1]
    return ((1+2*t)*(1-t)**2)*a+t*(1-t)**2*h[i]*m[i]+t*t*(3-2*t)*b+t*t*(t-1)*h[i]*m[i+1]


def power(v, p):
    return np.sign(v)*np.abs(v)**(2./p)


def at_joint(name, build):
    p = np.array(BONES[name][1], dtype=float)
    side = np.sign(p[0])
    if name[:-2] in ("Shoulder", "ArmRoot", "ArmMid", "UpperArm", "Elbow", "Forearm", "ForeMid", "Wrist", "Hand"): p[0] += side*WIDER[build]
    if name[:-2] in ("Clavicle", "Panel"): p[0] += side*WIDER[build]*.4
    if name[:-2] in ("Hip", "Thigh", "Knee", "Shin", "Foot", "Toe"): p[0] += side*HIPS[build]
    return p


def body(build, y, a, ease=0., falls=False):
    """The point of the trunk at height y and angle a, 0 at the back and going round by the right to the front at pi."""
    y = np.broadcast_to(np.asarray(y, dtype=float), np.broadcast(y, a).shape)
    rows = TRUNK[build] if not falls else FALL[build]+[r for r in TRUNK[build] if r[0] > .96]
    w, front, back, p = table(rows, y).T
    s, c = np.sin(a), -np.cos(a)
    deep = np.where(c > 0, front, back)+ease
    return np.stack(np.broadcast_arrays(-(w+ease)*power(s, p), y, deep*power(c, p)-.008), -1)


# JOINT SHARES

def trunk_weights(build, p, share=0.):
    """For what hangs on the trunk and the tops of the legs. `share` is how far a point goes with the arm."""
    q = p.copy()
    k = WIDER[build]
    x = np.abs(q[:, 0])
    q[:, 0] = np.sign(q[:, 0])*np.where(q[:, 1] > 1.1, x/(1.+k*6.), x)
    share = np.broadcast_to(np.asarray(share, dtype=float), x.shape)
    m = q.copy()
    m[:, 0] = np.abs(m[:, 0])
    x, y, _ = m.T
    leg = smooth(.945, .760, y+.10*(.09-x))*smooth(0, .055, x+.76*np.maximum(0, .756-y))
    legs, rest = leg_chain(m, leg, .040)
    arms, torso = arm_chain(m, share, .031, .022)
    pairs = {n: w*(1-share) for n, w in legs.items()}
    gone = sum(pairs.values())
    pairs.update({n: w*(1-gone) for n, w in arms.items()})
    centre, upper = trunk_chain(m, (1-gone)*torso)
    pairs.update(upper)
    return combine(p[:, 0], centre, pairs)


def arm_weights(build, p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])-WIDER[build]
    # The cap of a sleeve gives a little to the collar bone, so it follows a shrug.
    share = 1-.30*smooth(1.325, 1.385, q[:, 1])
    arms, torso = arm_chain(q, share, .034, .022)
    centre, upper = trunk_chain(q, torso)
    arms.update(upper)
    return combine(p[:, 0], centre, arms)


def leg_weights(build, p, loose=0.):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])-HIPS[build]
    x, y, _ = q.T
    leg = smooth(.945, .800, y+.10*(.09-x))
    legs, rest = leg_chain(q, leg, .044+loose)
    centre, upper = trunk_chain(q, rest)
    legs.update(upper)
    return combine(p[:, 0], centre, legs)


def skirt_weights(build, p):
    """Cloth that hangs over both thighs at once and takes a share of each."""
    out = np.zeros((len(p), len(BONES)))
    x, y, _ = p.T
    down = smooth(.955, .74, y)
    left = smooth(-.085, .085, x)
    shin = .55*smooth(.50, .30, y)
    top = trunk_weights(build, np.column_stack((x*.2, np.maximum(y, .95), p[:, 2])))
    out += top*(1-down)[:, None]
    for side, share in ((".L", left), (".R", 1-left)):
        out[:, ORDER["Thigh"+side]] += down*share*(1-shin)
        out[:, ORDER["Shin"+side]] += down*share*shin
    return out


def one(p, name):
    out = np.zeros((len(p), len(BONES)))
    out[:, ORDER[name]] = 1.
    return out


def head_weights(p):
    return one(p, "Head")


def neck_weights(p):
    out = np.zeros((len(p), len(BONES)))
    up = smooth(1.375, 1.415, p[:, 1])
    top = smooth(1.440, 1.500, p[:, 1])
    out[:, ORDER["Chest"]] = 1-up
    out[:, ORDER["Neck"]] = up*(1-top)
    out[:, ORDER["Head"]] = up*top
    return out


# MESHES

class Part:
    """One thing to put on: triangles of several slots with their joint shares."""

    def __init__(self, name, build):
        self.name, self.build = name, build
        self.points, self.normals, self.uv, self.slot, self.weights, self.tris = [], [], [], [], [], []
        self.count = 0

    def mesh(self, points, faces, slot, weigh, uv=None, shade=1., normals=None):
        points = np.asarray(points, dtype=float).reshape(-1, 3)
        faces = np.asarray(faces, dtype=int)
        if faces.shape[1] == 4: faces = np.concatenate((faces[:, [0, 1, 2]], faces[:, [0, 2, 3]]))
        a, b, c = points[faces[:, 0]], points[faces[:, 1]], points[faces[:, 2]]
        area = np.cross(b-a, c-a)
        keep = np.linalg.norm(area, axis=1) > 1e-10
        faces, area = faces[keep], area[keep]
        if normals is None: normals = smoothed(points, faces, area)
        self.points.append(points)
        self.normals.append(normals)
        self.uv.append(np.zeros((len(points), 2)) if uv is None else np.asarray(uv, dtype=float).reshape(-1, 2))
        self.slot.append(np.column_stack((np.full(len(points), float(SLOTS.index(slot))), np.broadcast_to(np.asarray(shade, dtype=float).ravel(), len(points)))))
        self.weights.append(weigh(points))
        self.tris.append(faces+self.count)
        self.count += len(points)

    def sheet(self, grid, slot, weigh, around=False, uv=None, shade=1., flip=False):
        """A grid of points, rows by columns. `around` joins its last column to its first."""
        grid = np.asarray(grid, dtype=float)
        rows, cols = grid.shape[:2]
        if uv is None:
            along = np.concatenate((np.zeros((rows, 1)), np.cumsum(np.linalg.norm(np.diff(grid, axis=1), axis=2), axis=1)), 1)
            down = np.concatenate((np.zeros((1, cols)), np.cumsum(np.linalg.norm(np.diff(grid, axis=0), axis=2), axis=0)), 0)
            uv = np.stack((along-along[:, -1:]*.5, down), -1)
        i = np.arange(rows*cols).reshape(rows, cols)
        j = np.concatenate((i, i[:, :1]), 1) if around else i
        quads = np.stack((j[:-1, :-1], j[1:, :-1], j[1:, 1:], j[:-1, 1:]), -1).reshape(-1, 4)
        if flip: quads = quads[:, ::-1]
        shade = np.broadcast_to(np.asarray(shade, dtype=float), (rows, cols)) if np.ndim(shade) != 1 else np.repeat(np.asarray(shade)[:, None], cols, 1)
        self.mesh(grid.reshape(-1, 3), quads, slot, weigh, uv.reshape(-1, 2), shade.ravel())

    def lined(self, grid, slot, weigh, shade, flip=False):
        """A sheet that is seen from both sides."""
        self.sheet(grid, slot, weigh, shade=shade, flip=flip)
        self.sheet(grid, slot, weigh, shade=np.asarray(shade, dtype=float)*.62, flip=not flip)

    def tube(self, rings, slot, weigh, shade=1., closed=(False, False), flip=False, turn=None, uv=None):
        """Rings of points, top to bottom. `turn` gives an open end a thickness, m, that turns in out of sight."""
        rings = np.asarray(rings, dtype=float)
        shade = np.repeat(np.broadcast_to(np.asarray(shade, dtype=float), len(rings))[:, None], rings.shape[1], 1)
        if closed[0]: rings, shade = np.concatenate((rings[:1].mean(1, keepdims=True).repeat(rings.shape[1], 1), rings)), np.concatenate((shade[:1], shade))
        if closed[1]: rings, shade = np.concatenate((rings, rings[-1:].mean(1, keepdims=True).repeat(rings.shape[1], 1))), np.concatenate((shade, shade[-1:]))
        self.sheet(rings, slot, weigh, True, uv, shade, flip)
        if turn:
            edge = rings[-1]
            middle = edge.mean(0)
            inward = (middle-edge)/np.linalg.norm(middle-edge, axis=1)[:, None]
            up = rings[-2]-edge
            up = up/np.maximum(np.linalg.norm(up, axis=1), 1e-6)[:, None]
            inside = np.stack((edge, edge+inward*turn, edge+inward*turn+up*.045))
            self.sheet(inside, slot, weigh, True, None, np.repeat(np.array((.82, .40, .12))[:, None], len(edge), 1), flip)

    def packed(self):
        p, n = np.concatenate(self.points), np.concatenate(self.normals)
        w = np.concatenate(self.weights)
        if not np.allclose(w.sum(1), 1., atol=1e-4): raise ValueError(f"{self.name}: shares sum to {w.sum(1).min()}..{w.sum(1).max()}")
        order = np.argsort(-w, axis=1)[:, :4]
        top = np.take_along_axis(w, order, 1)
        top = np.where(top > .004, top, 0.)
        top /= top.sum(1)[:, None]
        order = np.where(top > 0, order, 0)
        return {"POSITION": p, "NORMAL": n, "TEXCOORD_0": np.concatenate(self.uv), "TEXCOORD_1": np.concatenate(self.slot), "JOINTS_0": order, "WEIGHTS_0": top,
                "indices": np.concatenate(self.tris)}


def smoothed(points, faces, area):
    """Normals shared by points in one place, however many rows meet there."""
    _, same = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    same = same.ravel()
    total = np.zeros((same.max()+1, 3))
    for k in range(3): np.add.at(total, same[faces[:, k]], area)
    out = total[same]
    size = np.linalg.norm(out, axis=1)
    out[size < 1e-12] = (0, 1, 0)
    return out/np.maximum(size, 1e-12)[:, None]


def ring(centre, across, forward, w, front, back, n, p=2.):
    """Points round `centre` in the plane of two directions, from behind and round by her right."""
    a = np.arange(n)*TAU/n
    s, c = np.sin(a), -np.cos(a)
    return np.asarray(centre)+np.outer(-w*power(s, p), across)+np.outer(np.where(c > 0, front, back)*power(c, p), forward)


def path_ring(centre, along, w, r, n, p=2., front=None):
    """A ring square to `along`, `w` to the sides and `r` front to back."""
    along = np.asarray(along, dtype=float)/np.linalg.norm(along)
    across = np.cross(along, (0, 0, -1.)) if abs(along[2]) < .95 else np.array((1., 0, 0))
    across /= np.linalg.norm(across)
    if across[0] < 0: across = -across
    forward = np.cross(across, -along) if np.cross(across, -along)[2] > 0 else np.cross(-across, -along)
    return ring(centre, across, forward, w, r if front is None else front, r, n, p)


def save(parts, path, builds=("slight", "broad")):
    """Every part as a skinned mesh of its own, on one skeleton for each build."""
    blob, views, accessors, meshes, nodes, skins = bytearray(), [], [], [], [], []

    def store(array, kind, of, target=None, bounds=False):
        while len(blob) % 4: blob.append(0)
        data = array.tobytes()
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target: view["target"] = target
        blob.extend(data)
        views.append(view)
        row = {"bufferView": len(views)-1, "componentType": of, "count": len(array), "type": kind}
        if bounds: row.update({"min": array.min(0).tolist(), "max": array.max(0).tolist()})
        accessors.append(row)
        return len(accessors)-1

    names = list(BONES)
    roots = []
    for build in builds:
        first = len(nodes)
        for name in names:
            parent = BONES[name][0]
            here = at_joint(name, build)
            nodes.append({"name": name, "translation": (here-(at_joint(parent, build) if parent else 0)).tolist()})
        for i, name in enumerate(names):
            parent = BONES[name][0]
            if parent: nodes[first+names.index(parent)].setdefault("children", []).append(first+i)
        inverse = np.repeat(np.eye(4, dtype=np.float32)[None], len(names), 0)
        for i, name in enumerate(names): inverse[i, 3, :3] = -at_joint(name, build)
        skins.append({"joints": list(range(first, first+len(names))), "skeleton": first, "inverseBindMatrices": store(inverse.reshape(-1, 16), "MAT4", 5126), "name": build})
        here = {"name": build.capitalize(), "children": [first]}
        for part in parts:
            if part.build != build: continue
            data = part.packed()
            prim = {"attributes": {
                "POSITION": store(data["POSITION"].astype(np.float32), "VEC3", 5126, 34962, True), "NORMAL": store(data["NORMAL"].astype(np.float32), "VEC3", 5126, 34962),
                "TEXCOORD_0": store(data["TEXCOORD_0"].astype(np.float32), "VEC2", 5126, 34962), "TEXCOORD_1": store(data["TEXCOORD_1"].astype(np.float32), "VEC2", 5126, 34962),
                "JOINTS_0": store(data["JOINTS_0"].astype(np.uint8), "VEC4", 5121, 34962), "WEIGHTS_0": store(data["WEIGHTS_0"].astype(np.float32), "VEC4", 5126, 34962)},
                "indices": store(data["indices"].astype(np.uint32).ravel(), "SCALAR", 5125, 34963)}
            meshes.append({"name": part.name, "primitives": [prim]})
            nodes.append({"name": part.name, "mesh": len(meshes)-1, "skin": len(skins)-1})
            here["children"].append(len(nodes)-1)
        nodes.append(here)
        roots.append(len(nodes)-1)
    while len(blob) % 4: blob.append(0)
    doc = {"asset": {"version": "2.0", "generator": "model_sources/people"}, "scene": 0, "scenes": [{"nodes": roots}], "nodes": nodes, "meshes": meshes, "skins": skins,
           "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" "*(-len(text) % 4)
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 12+8+len(text)+8+len(blob))+struct.pack("<I4s", len(text), b"JSON")+text+struct.pack("<I4s", len(blob), b"BIN\0")+bytes(blob))

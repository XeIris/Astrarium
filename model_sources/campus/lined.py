"""Give what can be seen from behind a back. Only a face's front is drawn, so a cup without its inside, or a tube built inside out, shows
what is beyond it. kit.export() and town_kit.write_model() end with line(); by itself, on models that are there already:

    BLENDER -b --factory-startup --python model_sources/campus/lined.py -- assets/campus/props/quay_brow.glb ...
"""
import json, math, pathlib, re, struct, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = pathlib.Path(__file__).resolve().parents[2]
KIND = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
# Ways to look out from a face. From below it is seen only by someone on the ground, whose eyes are at EYE, so not at all if it is lower.
WAYS = [Vector((math.cos(i*2.399963)*math.sqrt(1-y*y), y, math.sin(i*2.399963)*math.sqrt(1-y*y))) for i in range(64) for y in [1-(i+.5)*1.92/64]]; EYE = 1.6
# How many of those on its back must be open, unless it is a large one, and how much of what is seen of the whole piece must be backs, or every crack in a closed one
# would count. A piece with less than SMALL m2 of back to show is a rivet or a bud.
OPEN, SHOWN, SMALL = .08, .12, .0015

def shells():
    """Models whose backs are never seen, by the list the check goes by."""
    said = (ROOT/"tools/seethrough.gd").read_text(); return set(re.findall(r'"([a-z0-9_]+)":', said[said.index("const HIDDEN"):].split("\n}", 1)[0]))

def two_sided():
    """Finishes whose shader draws both sides."""
    drawn = {p.stem for p in (ROOT/"shaders/expedition").glob("*.gdshader") if "cull_disabled" in p.read_text().split(";", 2)[1]}
    return {n for p in (ROOT/"sim/expedition").glob("*.gd") for n, s in re.findall(r'"(\w+)": \{"shader": "(\w+)"', p.read_text()) if s in drawn}

ROUND = [Vector((math.cos(a), .02, math.sin(a))) for a in [math.pi*(k+.3)/4 for k in range(8)]]
def outdoors(tree, p):
    """Whether someone could stand there: not in the hollow of a house."""
    return any(tree.ray_cast(p, d)[0] is None for d in ROUND)

def pieces(tri, n):
    up = list(range(n))
    def top(a):
        while up[a] != a: up[a] = up[up[a]]; a = up[a]
        return a
    for a, b, c in tri.tolist():
        a, b, c = top(a), top(b), top(c); m = min(a, b, c); up[a] = up[b] = up[c] = m
    return np.array([top(a) for a in tri[:, 0]])

def line(path):
    """How many faces were turned round or given a second side, or 0, which leaves the file alone."""
    path = pathlib.Path(path)
    if path.stem in shells(): return 0
    data = path.read_bytes(); told = struct.unpack("<I", data[12:16])[0]; doc = json.loads(data[20:20+told]); blob = data[28+told:]; both = two_sided()
    names = [m.get("name", "") for m in doc.get("materials", [])]
    def read(i):
        a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; w = WIDE[a["type"]]
        return np.frombuffer(blob, KIND[a["componentType"]], a["count"]*w, v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, w).copy()
    out = bytearray(); views = []; accessors = []; more = 0
    def write(rows, was, target):
        while len(out) % 4: out.append(0)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": rows.nbytes, "target": target}); out.extend(rows.tobytes())
        a = {"bufferView": len(views)-1, "componentType": {v: k for k, v in KIND.items()}[rows.dtype.type], "count": len(rows), "type": was["type"]}
        if was.get("normalized"): a["normalized"] = True
        if "min" in was: a["min"], a["max"] = rows.min(0).tolist(), rows.max(0).tolist()
        accessors.append(a); return len(accessors)-1
    for mesh in doc["meshes"]:
        prims = mesh["primitives"]; at = [{k: read(i) for k, i in p["attributes"].items()} for p in prims]; tris = [read(p["indices"]).reshape(-1, 3).astype(np.int64) for p in prims]
        base = np.cumsum([0]+[len(a["POSITION"]) for a in at]); P = np.concatenate([a["POSITION"] for a in at]); T = np.concatenate([t+b for t, b in zip(tris, base)])
        _, weld = np.unique(np.round(P*2000).astype(np.int64), axis=0, return_inverse=True); weld = weld.ravel(); piece = pieces(weld[T], weld.max()+1)
        A, B, C = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]; N = np.cross(B-A, C-A).astype(np.float64); area = np.linalg.norm(N, axis=1)/2; N /= np.maximum(area*2, 1e-12)[:, None]; mid = (A+B+C)/3
        tree = BVHTree.FromPolygons(P.tolist(), T.tolist(), all_triangles=True); front, back = np.zeros(len(T)), np.zeros(len(T))
        for i in np.nonzero(area > 1e-8)[0].tolist():
            n = Vector(N[i]); seen = [0, 0]; asked = [0, 0]
            # A long face is asked at its corners too: one end of it may be open where its middle is not.
            for p in ([mid[i]] if area[i] < .02 else [mid[i]]+[mid[i]*.25+q[i]*.75 for q in (A, B, C)]):
                p = Vector(p)
                # Where another face lies on its back, as in a leaf made of two, it is that one which is seen.
                if any(j != i and N[j].dot(N[i]) < -.9 for _, _, j, _ in tree.find_nearest_range(p, .0006)): continue
                for d in WAYS:
                    s = d.dot(n)
                    # A pane laid on a wall shows nothing of its back but along the gap between them.
                    if abs(s) < .3: continue
                    k = int(s < 0); asked[k] += 1; far = 1e4 if d.y > -.12 else (p.y-EYE)/-d.y
                    if far > .3 and tree.ray_cast(p+n*(.0004 if s > 0 else -.0004), d, far)[0] is None: seen[k] += far > 9e3 or outdoors(tree, p+d*far)
            front[i], back[i] = seen[0]/max(asked[0], 1), seen[1]/max(asked[1], 1)
        prim_of = np.concatenate([np.full(len(t), k) for k, t in enumerate(tris)]); plain = np.array([names[p.get("material", 0)] not in both if names else True for p in prims])[prim_of]
        total = piece.max()+1; F, K = np.bincount(piece, front*area, total), np.bincount(piece, back*area, total)
        turn = plain & ((K > F*4) & (K > 0))[piece]; twice = plain & ~turn & ((back >= OPEN) | (back*area > .02)) & ((K > (F+K)*SHOWN) & (K > SMALL))[piece]; more += int(turn.sum()+twice.sum())
        for k, p in enumerate(prims):
            mine = prim_of == k; t = tris[k]; a = at[k]; flip, add = turn[mine], twice[mine]; n = N[mine]; wide = back[mine]
            t[flip] = t[flip][:, ::-1]
            for i in np.nonzero(flip)[0]:
                for v in t[i]:
                    if a["NORMAL"][v].dot(n[i]) > 0: a["NORMAL"][v] = -a["NORMAL"][v]
            if add.any():
                used, where = np.unique(t[add], return_inverse=True); where = where.reshape(-1, 3); new = {q: r[used].copy() for q, r in a.items()}; new["NORMAL"] = -new["NORMAL"]
                # Inside something it is as dark as little of the sky is seen from there.
                lit = np.zeros(len(used)); np.maximum.at(lit, where.ravel(), np.repeat(wide[add], 3)); lit = np.minimum(.35+1.3*lit, 1.)
                q = "TEXCOORD_1" if "TEXCOORD_1" in new else "COLOR_0"
                if q in new: top = 1 if new[q].dtype == np.float32 else np.iinfo(new[q].dtype).max; new[q][:, 0] = (np.minimum(new[q][:, 0]/top, lit)*top).astype(new[q].dtype)
                t = np.concatenate([t, where[:, ::-1]+len(a["POSITION"])]); a = {q: np.concatenate([r, new[q]]) for q, r in a.items()}
            p["attributes"] = {q: write(r, doc["accessors"][p["attributes"][q]], 34962) for q, r in a.items()}
            p["indices"] = write(t.reshape(-1, 1).astype(np.uint16 if len(a["POSITION"]) < 65535 else np.uint32), {"type": "SCALAR"}, 34963)
    if not more: return 0
    while len(out) % 4: out.append(0)
    doc["accessors"], doc["bufferViews"], doc["buffers"] = accessors, views, [{"byteLength": len(out)}]
    text = json.dumps(doc, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(text)+len(out))+struct.pack("<II", len(text), 0x4E4F534A)+text+struct.pack("<II", len(out), 0x004E4942)+bytes(out))
    return more

if __name__ == "__main__":
    for p in sys.argv[sys.argv.index("--")+1:]: print("LINED", pathlib.Path(p).stem, line(p), flush=True)

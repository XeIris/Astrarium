"""Make a GLB of static meshes smaller: numbers rounded to what can be seen, and corners that are then the same kept once."""
import json, struct
import numpy as np

# How many steps a metre, or the whole of a sheet, is told in. Half a millimetre for places; letters lie on a sheet of 4096 pixels.
STEPS = {"POSITION": 2048., "NORMAL": 256., "TEXCOORD_0": 8192., "TEXCOORD_1": 256.}
KIND = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def tighten(path):
    data = path.read_bytes(); told = struct.unpack("<I", data[12:16])[0]; doc = json.loads(data[20:20+told]); blob = data[28+told:]
    def read(i):
        a = doc["accessors"][i]; view = doc["bufferViews"][a["bufferView"]]; wide = WIDE[a["type"]]
        at = view.get("byteOffset", 0)+a.get("byteOffset", 0); return np.frombuffer(blob, KIND[a["componentType"]], a["count"]*wide, at).reshape(-1, wide)
    out = bytearray(); views = []; accessors = []
    def write(rows, was, target):
        while len(out) % 4: out.append(0)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": rows.nbytes, "target": target}); out.extend(rows.tobytes())
        a = {"bufferView": len(views)-1, "componentType": {v: k for k, v in KIND.items()}[rows.dtype.type], "count": len(rows), "type": was["type"]}
        if was.get("normalized"): a["normalized"] = True
        if "min" in was: a["min"], a["max"] = rows.min(0).tolist(), rows.max(0).tolist()
        accessors.append(a); return len(accessors)-1
    for mesh in doc["meshes"]:
        for part in mesh["primitives"]:
            names = list(part["attributes"]); rows = []
            for k in names:
                v = read(part["attributes"][k]); rows.append((np.round(v*STEPS[k])/STEPS[k]+0.).astype(np.float32) if k in STEPS else v)
            whole = np.concatenate([r.reshape(len(r), -1).view(np.uint8) for r in map(np.ascontiguousarray, rows)], 1); index = read(part["indices"]).ravel()
            _, first, same = np.unique(whole.view([("", np.void, whole.shape[1])]).ravel(), return_index=True, return_inverse=True)
            # In the order they are first asked for, which is what a graphics card's memory of recent corners likes.
            index = same.ravel()[index]; seen, at = np.unique(index, return_index=True); order = seen[np.argsort(at)]; place = np.zeros(len(first), np.uint32); place[order] = np.arange(len(order)); index = place[index]
            # What has shrunk to a line is left out.
            tri = index.reshape(-1, 3); tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 2] != tri[:, 0])]
            part["attributes"] = {k: write(r[first[order]], doc["accessors"][part["attributes"][k]], 34962) for k, r in zip(names, rows)}
            part["indices"] = write(tri.reshape(-1, 1).astype(np.uint16 if len(order) < 65535 else np.uint32), {"type": "SCALAR"}, 34963)
    while len(out) % 4: out.append(0)
    doc["accessors"], doc["bufferViews"], doc["buffers"] = accessors, views, [{"byteLength": len(out)}]
    text = json.dumps(doc, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28+len(text)+len(out))+struct.pack("<II", len(text), 0x4E4F534A)+text+struct.pack("<II", len(out), 0x004E4942)+bytes(out))

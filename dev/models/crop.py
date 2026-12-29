"""Cuts one thing out of a scan and leaves the ground it lay on: used by process.py, before the model is made smaller.

CROP: name -> (lowest corner, highest corner), in the model's own units. Of what is inside, the largest connected piece stays.
"""
import json, struct
import numpy as np
CROP = {"driftwood": ((-0.1, -2.75, 0.50), (5.1, 2.35, 9.0))}      # the root; without 27 m of sand
KIND = {5126: "f4", 5125: "u4", 5123: "u2"}

def crop(src, dst, lo, hi):
    raw = src.read_bytes(); size = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20:20 + size]); data = raw[28 + size:]
    def read(i, n):
        a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]; t = np.dtype(KIND[a["componentType"]])
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride", 0) or t.itemsize * n
        b = np.frombuffer(data, "u1", (a["count"] - 1) * step + t.itemsize * n, at)
        return np.lib.stride_tricks.as_strided(b, (a["count"], t.itemsize * n), (step, 1)).copy().view(t).reshape(-1, n)
    parts = {}
    for m in doc["meshes"]:
        for p in m["primitives"]:
            v = read(p["attributes"]["POSITION"], 3); uv = read(p["attributes"]["TEXCOORD_0"], 2); ix = read(p["indices"], 1).reshape(-1, 3)
            c = v[ix].mean(1); ix = ix[((c > lo) & (c < hi)).all(1)]
            if len(ix): parts.setdefault(p["material"], []).append(np.concatenate([v[ix], uv[ix]], 2))
    tris = {m: np.concatenate(q) for m, q in parts.items()}
    every = np.concatenate(list(tris.values())); same = np.unique((every[:, :, :3].reshape(-1, 3) * 2000).round().astype("i8"), axis=0, return_inverse=True)[1].reshape(-1, 3)
    root = np.arange(same.max() + 1)                      # the smallest number spreads through each piece
    while True:
        low = root[same].min(1); new = root.copy()
        for k in range(3): np.minimum.at(new, same[:, k], low)
        if (new == root).all(): break
        root = new
    piece = root[same[:, 0]]; best = np.bincount(piece).argmax(); keep = piece == best
    out, views, acc, prims, at = [], [], [], [], 0
    def add(b, target=None):
        nonlocal at
        b += b"\0" * (-len(b) % 4); views.append({"buffer": 0, "byteOffset": at, "byteLength": len(b), **({"target": target} if target else {})}); out.append(b); at += len(b); return len(views) - 1
    k = 0
    for m, t in tris.items():
        q = t[keep[k:k + len(t)]]; k += len(t)
        if not len(q): continue
        u, ix = np.unique(q.reshape(-1, 5).astype("f4"), axis=0, return_inverse=True)
        acc += [{"bufferView": add(u[:, :3].tobytes(), 34962), "componentType": 5126, "count": len(u), "type": "VEC3", "min": u[:, :3].min(0).tolist(), "max": u[:, :3].max(0).tolist()},
                {"bufferView": add(u[:, 3:].tobytes(), 34962), "componentType": 5126, "count": len(u), "type": "VEC2"},
                {"bufferView": add(ix.astype("u4").tobytes(), 34963), "componentType": 5125, "count": ix.size, "type": "SCALAR"}]
        prims.append({"attributes": {"POSITION": len(acc) - 3, "TEXCOORD_0": len(acc) - 2}, "indices": len(acc) - 1, "material": m})
    for i in doc["images"]:
        v = doc["bufferViews"][i["bufferView"]]; o = v.get("byteOffset", 0); i["bufferView"] = add(data[o:o + v["byteLength"]])
    new = {k: doc[k] for k in ("asset", "materials", "textures", "images", "samplers", "extensionsUsed") if k in doc}
    new |= {"accessors": acc, "bufferViews": views, "buffers": [{"byteLength": at}], "meshes": [{"primitives": prims}], "scene": 0, "scenes": [{"nodes": [0]}],
            "nodes": [{"name": "root", "rotation": [-0.7071068, 0, 0, 0.7071068], "mesh": 0}]}
    j = json.dumps(new).encode(); j += b" " * (-len(j) % 4)
    dst.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + at) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", at, b"BIN\0") + b"".join(out))
    return int(keep.sum())

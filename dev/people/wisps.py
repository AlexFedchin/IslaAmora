"""Round the hair cards of a finished woman: python dev/people/wisps.py bianca

Her model's hair is made of strips with few corners, which shows in close-ups. Every strip is subdivided (Loop's rules: the edges become smooth
curves), loose strands twice; most of the loose strands are left out, and any that hangs over her eyes. Run it after build.py, once.
"""
import json, pathlib, struct, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
ROOT = pathlib.Path(__file__).resolve().parents[2]
NAME = {"bianca": "hair_Hair_Transparency"}
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def loop(at, f):                       # at: list of arrays (first: positions); f: triangles of a mesh whose corners are shared
    n = len(at[0]); e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    u, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True); inv = inv.ravel(); k = len(f)
    new = [np.concatenate([a, (a[u[:, 0]] + a[u[:, 1]]) / 2]) for a in at]
    p = at[0]; q = p.copy(); rim = u[cnt == 1]; s = np.zeros_like(p); c = np.zeros(n)
    for a, b in ((0, 1), (1, 0)): np.add.at(s, rim[:, a], p[rim[:, b]]); np.add.at(c, rim[:, a], 1)
    r = c == 2; q[r] = .75 * p[r] + .125 * s[r]             # the rim: a smooth curve; ends stay
    s = np.zeros_like(p); d = np.zeros(n)
    for a, b in ((0, 1), (1, 0)): np.add.at(s, u[:, a], p[u[:, b]]); np.add.at(d, u[:, a], 1)
    i = (c == 0) & (d > 0); q[i] = .625 * p[i] + .375 * s[i] / d[i][:, None]
    new[0][:n] = q; m = inv + n; a, b, c_ = m[:k], m[k:2 * k], m[2 * k:]
    return new, np.concatenate([np.c_[f[:, 0], a, c_], np.c_[a, f[:, 1], b], np.c_[c_, b, f[:, 2]], np.c_[a, b, c_]])

def main(who):
    path = ROOT / f"game/assets/m/{who}.glb"; d = path.read_bytes(); n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n]); B = bytearray(d[28 + n:])
    if j["asset"].get("extras", {}).get("wisps"): sys.exit("already done")
    mi = next(i for i, m in enumerate(j["materials"]) if m["name"] == NAME[who]); pr = next(p for m in j["meshes"] if m["name"] == "hair" for p in m["primitives"] if p["material"] == mi)
    def get(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = np.dtype(CT[a["componentType"]]); c = NC[a["type"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", t.itemsize * c)
        return np.array([np.frombuffer(B, t, c, o + st * k) for k in range(a["count"])]) if st != t.itemsize * c else np.frombuffer(B, t, a["count"] * c, o).reshape(-1, c).copy()
    A = {k: get(i) for k, i in pr["attributes"].items()}; f = get(pr["indices"]).reshape(-1, 3).astype(int); P = A["POSITION"]
    eye = next(m for m in j["meshes"] if m["name"] == "eyes"); E = np.concatenate([get(p["attributes"]["POSITION"]) for p in eye["primitives"]]); ey, ez = E[:, 1].mean(), E[:, 2].min()
    # corners in the same place with the same picture belong together
    _, q = np.unique(np.round(np.c_[P, A["TEXCOORD_0"]], 5), axis=0, return_inverse=True); q = q.ravel(); first = np.zeros(q.max() + 1, int); first[q[::-1]] = np.arange(len(q))[::-1]
    f = q[f]; A = {k: v[first] for k, v in A.items()}; P = A["POSITION"]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    _, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(P), len(P))), False); fl = lab[f[:, 0]]
    rng = np.random.default_rng(5); out = {k: [] for k in A}; F = []; off = 0; loose = kept = 0
    for l in np.unique(fl):
        g = f[fl == l]; ids, g = np.unique(g, return_inverse=True); g = g.reshape(-1, 3); a = {k: v[ids].astype(np.float32) for k, v in A.items()}; p = a["POSITION"]; hang = p[:, 1].min() < ey - .055; times = 1
        if hang:
            loose += 1; front = ((p[:, 2] < ez + .035) & (np.abs(p[:, 0]) < .062) & (p[:, 1] < ey + .03)).any()
            if front or rng.random() < .45: continue
            kept += 1; times = 2
        ks = ["POSITION"] + [k for k in a if k != "POSITION"]; at = [a[k] for k in ks]; near = np.arange(len(p))
        for _ in range(times):
            at, g = loop(at, g)
        for k, v in zip(ks, at): out[k].append(v)
        F.append(g + off); off += len(at[0])
    out = {k: np.concatenate(v) for k, v in out.items()}; F = np.concatenate(F); N = out["NORMAL"]; out["NORMAL"] = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    J, W = out["JOINTS_0"], out["WEIGHTS_0"]; J0 = A["JOINTS_0"]
    if (np.abs(J - np.round(J)) > 1e-3).any():               # between corners that hang on different joints: all of it on the head
        names = [j["nodes"][i].get("name", "") for i in j["skins"][0]["joints"]]; h = names.index("Head"); bad = (np.abs(J - np.round(J)) > 1e-3).any(1); J[bad] = [h, 0, 0, 0]; W[bad] = [1, 0, 0, 0]; print("  on the head:", bad.sum())
    W /= W.sum(1, keepdims=True)
    def put(x, t, typ, target, old):
        while len(B) % 4: B.append(0)
        x = np.ascontiguousarray(x.astype(t)); j["bufferViews"].append({"buffer": 0, "byteOffset": len(B), "byteLength": x.nbytes, "target": target}); B.extend(x.tobytes()); a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": {v: k for k, v in CT.items()}[t], "count": len(x) if typ != "SCALAR" else x.size, "type": typ}
        if old.get("normalized"): a["normalized"] = True
        if "min" in old and typ == "VEC3": a["min"] = x.min(0).tolist(); a["max"] = x.max(0).tolist()
        j["accessors"].append(a); return len(j["accessors"]) - 1
    for k in list(pr["attributes"]):
        o = j["accessors"][pr["attributes"][k]]; t = np.float32 if k != "JOINTS_0" else np.uint16
        if k == "WEIGHTS_0": o = {}
        pr["attributes"][k] = put(np.round(out[k]) if k == "JOINTS_0" else out[k], t, o.get("type", "VEC4"), 34962, o)
    pr["indices"] = put(F, np.uint32, "SCALAR", 34963, {}); j["asset"].setdefault("extras", {})["wisps"] = 1
    while len(B) % 4: B.append(0)
    j["buffers"][0]["byteLength"] = len(B); s = json.dumps(j, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(s) + len(B)) + struct.pack("<I4s", len(s), b"JSON") + s + struct.pack("<I4s", len(B), b"BIN\0") + bytes(B))
    print(who, len(P), "->", off, "corners;", loose, "loose strands,", kept, "kept")
for w in sys.argv[1:] or NAME: main(w)

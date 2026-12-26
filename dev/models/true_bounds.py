"""Models with turned parts have a loose bounding box in Godot, so they float. Writes the real box of those to game/data/boxes.json."""
import json, pathlib, struct
import numpy as np
R = pathlib.Path(__file__).resolve().parents[2] / "game"
sizes = json.loads((R / "data/sizes.json").read_text()); out = {}
def mat(n):
    if "matrix" in n: return np.array(n["matrix"], float).reshape(4, 4).T
    m = np.eye(4); x, y, z, w = n.get("rotation", [0, 0, 0, 1]); s = n.get("scale", [1, 1, 1])
    m[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(s)
    m[:3, 3] = n.get("translation", [0, 0, 0]); return m
for f in sorted((R / "assets/m").glob("*.glb")):
    if f.stem not in sizes: continue
    b = f.read_bytes(); L = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + L]); buf = b[28 + L:]
    if any("KHR_draco" in x or "meshopt" in x for x in j.get("extensionsUsed", [])): print("compressed", f.stem); continue
    loose, true = [], []
    def walk(i, m):
        n = j["nodes"][i]; m = m @ mat(n)
        if "mesh" in n:
            for p in j["meshes"][n["mesh"]]["primitives"]:
                a = j["accessors"][p["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]
                o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 12)
                if a["componentType"] != 5126: raise ValueError(f.stem)
                q = np.ndarray((a["count"], 3), "<f4", buf, o, (st, 4)).astype(float) @ m[:3, :3].T + m[:3, 3]
                true.append(np.stack([q.min(0), q.max(0)]))
                c = np.array([[x, y, z] for x in (a["min"][0], a["max"][0]) for y in (a["min"][1], a["max"][1]) for z in (a["min"][2], a["max"][2])]) @ m[:3, :3].T + m[:3, 3]
                loose.append(np.stack([c.min(0), c.max(0)]))
        for c in n.get("children", []): walk(c, m)
    for r in j["scenes"][j.get("scene", 0)]["nodes"]: walk(r, np.eye(4))
    lo, t = [np.stack([np.min([x[0] for x in q], 0), np.max([x[1] for x in q], 0)]) for q in (loose, true)]
    k = sizes[f.stem] / max(lo[1] - lo[0]); gap = (t[0][1] - lo[0][1]) * k; shrink = max(t[1] - t[0]) / max(lo[1] - lo[0])
    if gap > 0.01 or shrink < 0.985:
        print(f"{f.stem:18} floats {gap:5.2f} m, looks {shrink:4.2f} of its size"); out[f.stem] = [[round(float(x), 5) for x in t[0]], [round(float(x), 5) for x in t[1]]]
(R / "data/boxes.json").write_text(json.dumps(out, indent=0))

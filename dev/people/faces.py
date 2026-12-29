"""Give the finished heads the expressions of build.py's SHAPES again, without building the women anew.

  python dev/people/faces.py [name ...]       (then swim.py puts the suit back on: it is the last thing in each file)
"""
import sys
import numpy as np
import build as B, swim

def compact(W):
    """Leave out what nothing points to any more."""
    j = W.j; use = set()
    def refs(o):
        for m in j["meshes"]:
            for p in m["primitives"]:
                for d in [p["attributes"], *p.get("targets", [])]:
                    for k in d: d[k] = o(d[k])
                if "indices" in p: p["indices"] = o(p["indices"])
        for s in j["skins"]: s["inverseBindMatrices"] = o(s["inverseBindMatrices"])
    refs(lambda i: use.add(i) or i); order = sorted(use); new = {a: i for i, a in enumerate(order)}; refs(lambda i: new[i])
    j["accessors"] = [j["accessors"][i] for i in order]; us = [x for x in j["accessors"] + j["images"] if "bufferView" in x] + [a["sparse"][k] for a in j["accessors"] if "sparse" in a for k in ("indices", "values")]; views = sorted({x["bufferView"] for x in us}); at = {v: i for i, v in enumerate(views)}; old = bytes(W.b); W.b = bytearray(); out = []
    for v in views:
        q = dict(j["bufferViews"][v]); d = old[q.get("byteOffset", 0):q.get("byteOffset", 0) + q["byteLength"]]; W.b += b"\0" * (-len(W.b) % 4); q["byteOffset"] = len(W.b); W.b += d; out.append(q)
    for x in us: x["bufferView"] = at[x["bufferView"]]
    j["bufferViews"] = out

def faces(name):
    c = B.CAST[name]; me = B.source(name); donor = B.Body(B.DONOR); path = B.OUT / f"{name}.glb"; W = swim.Reopen(path); k = c["h"] / 1.70
    for m, nm in (("Std_Skin_Head", "head"), ("Std_Eyelash", "lash")):
        t, d = me.part(m), donor.part(m); u = B.uv_match(t["uv"], d["uv"], .01); mesh = next(x for x in W.j["meshes"] if x["name"] == nm); p = mesh["primitives"][0]; assert W.j["accessors"][p["attributes"]["POSITION"]]["count"] == len(t["v"])
        T = []
        for l in B.SHAPES.values():
            D = np.zeros_like(t["v"])
            for i, w in l:
                x = donor.g.target(d, i)
                if x is not None: D += (x @ donor.R.T * donor.s)[u] * (u >= 0)[:, None] * w
            T.append({"POSITION": W.acc(me.moved(m, D) * k, "VEC3", 5126, 34962, True)})
        p["targets"] = T; mesh["extras"] = {"targetNames": list(B.SHAPES)}; mesh["weights"] = [0.0] * len(T)
    compact(W); W.save(path); print("== faces", name, len(B.SHAPES), "expressions", round(path.stat().st_size / 1e6, 1), "MB")

BROWS = "hair_Female_Angled"
def brows(name):
    """Two of them have eyebrows of real hair, a mesh of its own. It has to go with the skin under it, or a frown swallows it."""
    path = B.OUT / f"{name}.glb"; W = swim.Reopen(path); W.save(path); g = B.Glb(path); mats = [m["name"] for m in g.j["materials"]]
    hair = next(m for m in W.j["meshes"] if m["name"] == "hair"); own = [p for p in hair["primitives"] if mats[p["material"]].startswith(BROWS)]
    if not own: return
    head = next(m for m in W.j["meshes"] if m["name"] == "head")["primitives"][0]; hv = g.acc(head["attributes"]["POSITION"]).astype(float); tree = B.cKDTree(hv)
    D = [g.acc(t["POSITION"]).astype(float) for t in head["targets"]]
    for p in own:
        d, i = tree.query(g.acc(p["attributes"]["POSITION"]).astype(float), k=6); w = 1 / (d + 1e-4); w /= w.sum(1, keepdims=True)
        p["targets"] = [{"POSITION": W.acc((x[i] * w[:, :, None]).sum(1), "VEC3", 5126, 34962, True)} for x in D]
    hair["primitives"] = [p for p in hair["primitives"] if p not in own]; names = list(B.SHAPES)
    W.j["meshes"].append({"name": "brows", "primitives": own, "extras": {"targetNames": names}, "weights": [0.0] * len(names)})
    at = next(n for n in W.j["nodes"] if n.get("name") == "hair"); W.j["nodes"].append({**at, "name": "brows", "mesh": len(W.j["meshes"]) - 1}); W.j["nodes"][0]["children"].append(len(W.j["nodes"]) - 1)
    W.save(path); print("   brows go with her forehead:", sum(len(g.acc(p["attributes"]["POSITION"])) for p in own), "points")

if __name__ == "__main__":
    for n in sys.argv[1:] or B.CAST: faces(n); brows(n); swim.dress(n)

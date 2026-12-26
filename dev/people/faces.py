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
    j["accessors"] = [j["accessors"][i] for i in order]; views = sorted({a["bufferView"] for a in j["accessors"]} | {i["bufferView"] for i in j["images"]}); at = {v: i for i, v in enumerate(views)}; old = bytes(W.b); W.b = bytearray(); out = []
    for v in views:
        q = dict(j["bufferViews"][v]); d = old[q.get("byteOffset", 0):q.get("byteOffset", 0) + q["byteLength"]]; W.b += b"\0" * (-len(W.b) % 4); q["byteOffset"] = len(W.b); W.b += d; out.append(q)
    for x in j["accessors"] + j["images"]: x["bufferView"] = at[x["bufferView"]]
    j["bufferViews"] = out

def faces(name):
    c = B.CAST[name]; me = B.Body(B.SRC / f"chars/{c['src']}.glb"); donor = B.Body(B.DONOR); path = B.OUT / f"{name}.glb"; W = swim.Reopen(path); k = c["h"] / 1.70
    for m, nm in (("Std_Skin_Head", "head"), ("Std_Eyelash", "lash")):
        t, d = me.part(m), donor.part(m); u = B.uv_match(t["uv"], d["uv"], .01); mesh = next(x for x in W.j["meshes"] if x["name"] == nm); p = mesh["primitives"][0]; assert W.j["accessors"][p["attributes"]["POSITION"]]["count"] == len(t["v"])
        T = []
        for l in B.SHAPES.values():
            D = np.zeros_like(t["v"])
            for i, w in l:
                x = donor.g.target(d, i)
                if x is not None: D += (x @ donor.R.T * donor.s)[u] * (u >= 0)[:, None] * w
            T.append({"POSITION": W.acc(D * k, "VEC3", 5126, 34962, True)})
        p["targets"] = T; mesh["extras"] = {"targetNames": list(B.SHAPES)}; mesh["weights"] = [0.0] * len(T)
    compact(W); W.save(path); print("== faces", name, len(B.SHAPES), "expressions", round(path.stat().st_size / 1e6, 1), "MB")

if __name__ == "__main__":
    for n in sys.argv[1:] or B.CAST: faces(n); swim.dress(n)

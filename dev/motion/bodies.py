"""The finished clips on the real bodies of all six women, in numbers: knees that bend the wrong way, gaps to the ground, limbs that go into the body.
Pictures from one side hide all three.

    python dev/motion/bodies.py [clip,clip] [--who freya] [--step 6]

ground: the lowest skin of each part above the ground it lies on, in cm (least and most over the clip; minus: sunk in).
inside: how deep skin of one part goes into another, in cm, at the worst frame. Up to 2 is soft flesh pressed together.
"""
import argparse, functools, json, struct, sys
import numpy as np
from scipy.spatial import cKDTree
import take as T
from take import I, N, CLIP
PART = {**{n: "trunk" for n in ("hips", "spine", "mid", "chest", "clavL", "clavR")}, "neck": "head", **{a + s: b + s for s in "LR" for a, b in (("arm", "arm"), ("fore", "fore"), ("hand", "hand"), ("thigh", "thigh"), ("shin", "shin"), ("foot", "foot"), ("toe", "foot"))}, "head": "head"}
NEAR = [("arm%", "trunk"), ("fore%", "arm%"), ("hand%", "fore%"), ("thigh%", "trunk"), ("shin%", "thigh%"), ("foot%", "shin%"), ("head", "trunk"), ("head", "arm%")]
NEAR = {frozenset(x.replace("%", s) for x in p): p[0].replace("%", s).replace("head", "neck") for p in NEAR for s in "LR"}       # and the joint between them
REACH = lambda j: .20 if j.startswith("thigh") else .17 if j == "neck" else .13
LIES = {"sun-back": -.03, "sun-front": -.035, "hug-knees": -.035, "lean-hands": -.035}      # SETTLE in woman.gd

@functools.lru_cache(None)
def skin(who, dress=("body_swim", "swim_suit")):
    """places, normals, joints (T: 22) and weights of her skin"""
    d = (T.ROOT / f"game/assets/m/{who}.glb").read_bytes(); n = struct.unpack("<I", d[12:16])[0]; g = json.loads(d[20:20 + n]); blob = memoryview(d)[28 + n:]
    def get(i):
        a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]; t = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0); s = v.get("byteStride", 0) or np.dtype(t).itemsize * k; r = np.ndarray((a["count"], k), t, blob, o, (s, np.dtype(t).itemsize))
        return r / {"u1": 255.0, "<u2": 65535.0}[t] if a.get("normalized") else np.array(r)
    par = {c: i for i, x in enumerate(g["nodes"]) for c in x.get("children", [])}; ids = {x.get("name"): i for i, x in enumerate(g["nodes"])}; mine = {ids[T.J[n][3]]: I[n] for n in N}
    def up(i):
        while i not in mine and i in par: i = par[i]
        return mine.get(i, 0)
    out = [[], [], [], []]
    for x in g["nodes"]:
        if "mesh" not in x or not g["meshes"][x["mesh"]]["name"].startswith((*dress, "head")): continue
        to = np.array([up(j) for j in g["skins"][x["skin"]]["joints"]])
        for p in g["meshes"][x["mesh"]]["primitives"]:
            if g["materials"][p.get("material", 0)]["name"].startswith(("swim_lining", "swim_trim", "swim_cord", "swim_metal")): continue        # the inner side of a suit and what lies on it isn't her skin
            a = p["attributes"]; w = get(a["WEIGHTS_0"]).astype(float)
            for o, v in zip(out, (get(a["POSITION"]), get(a["NORMAL"]), to[get(a["JOINTS_0"]).astype(int)], w / w.sum(1, keepdims=True))): o.append(v)
    P, Q, J_, W = (np.concatenate(o) for o in out); _, k = np.unique(np.round(P / .012).astype(int), axis=0, return_index=True); P, Q, J_, W = P[k], Q[k], J_[k], W[k]      # a point every 12 mm
    S = np.zeros((len(P), len(N)))
    for k in range(J_.shape[1]): np.add.at(S, (np.arange(len(P)), J_[:, k]), W[:, k])
    return P.astype(float), Q.astype(float), S, np.array([PART[N[k]] for k in S.argmax(1)]), S.argmax(1)
def pose(who, q, hip, drop=0.0):
    """Skin and normals frame by frame, and the joints."""
    P, Q, S, _, _ = skin(who); rest, fix, st = T.body(who); G, X = T.fk(q, hip, rest, fix, st); X = X + np.array([rest[0, 0], drop, rest[0, 2]])
    for t in range(len(q)):
        R = G[t] @ fix; at = X[t] - np.einsum("jik,jk->ji", R, rest); M = np.tensordot(S, R, 1); yield np.einsum("vik,vk->vi", M, P) + S @ at, np.einsum("vik,vk->vi", M, Q), X[t], G[t]
def bend(q):
    """How far each knee is bent, in degrees (0: straight, minus: the wrong way), and how far the shin leaves the plane of the kneecap."""
    out = []
    for S in "LR":
        d, t = T.unit(CLIP[I["foot" + S]] - CLIP[I["shin" + S]]), T.unit(CLIP[I["shin" + S]] - CLIP[I["thigh" + S]]); v = T.mat(q[:, I["shin" + S]]) @ d; out.append((np.degrees(np.arctan2(v[:, 2], -v[:, 1]) - np.arctan2(t[2], -t[1])), np.degrees(np.arcsin(np.clip(v[:, 0], -1, 1)))))
    return out
def depth(a, b, n):
    """How far points are from the skin points next to them (minus: inside). Beyond the cut edge of a part the nearest point lies sideways: that isn't inside."""
    s = ((a - b) * n).sum(1); return np.where((s < 0) & (s > -.75 * np.linalg.norm(a - b, axis=1)), 0.0, s)
def inside(V, M, part, X, tree, a, b):
    """The deepest that skin of part `a` is inside part `b` (metres), and where."""
    A = V[part == a]
    if frozenset((a, b)) in NEAR:                       # they grow together there: only what is well away from that joint counts
        j = NEAR[frozenset((a, b))]; A = A[np.linalg.norm(A - X[I[j]], axis=1) > REACH(j)]
    if not len(A): return 0.0, None
    d, i = tree[b].query(A, distance_upper_bound=.09); ok = np.isfinite(d)
    if not ok.any(): return 0.0, None
    k = part == b; s = depth(A[ok], V[k][i[ok]], M[k][i[ok]]); k = s.argmin(); return max(0.0, -s[k]), A[ok][k]
def report(name, q, hip, who, step):
    part = skin(who)[3]; low, deep = {}, {}; parts = sorted(set(part.tolist()))
    for t, (V, M, X, _) in enumerate(pose(who, q[::step], hip[::step], LIES.get(name, 0.0))):
        tree = {p: cKDTree(V[part == p]) for p in parts}
        for p in parts: low.setdefault(p, []).append(V[part == p, 1].min() * 100)
        for a in parts:
            for b in parts:
                if a == b: continue
                d, at = inside(V, M, part, X, tree, a, b); k = f"{a} in {b}"
                if d > deep.get(k, (0,))[0]: deep[k] = (d, at, t * step)
    return low, deep
def load(name):
    F = np.load(T.ROOT / f"dev/motion/clips/{name}.npz")["frames"] / 32767; return F[:, :-3].reshape(len(F), -1, 4), F[:, -3:] * 4
if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("names", nargs="?", default="sun-back,sun-front,sun-side,hug-knees,lean-hands"); p.add_argument("--who", default=",".join(T.WOMEN)); p.add_argument("--step", type=int, default=12); a = p.parse_args()
    for n in a.names.split(","):
        q, h = load(n); print(f"\n{n}: {len(q) / 30:.1f} s, knees " + ", ".join(f"{b.min():.0f} to {b.max():.0f} (sideways {np.abs(s).max():.0f})" for b, s in bend(q)))
        for w in a.who.split(","):
            low, deep = report(n, q, h, w, a.step); print(f"  {w:9} ground " + "  ".join(f"{k} {min(v):+.0f}..{max(v):+.0f}" for k, v in low.items() if min(v) < 12)); print("            inside " + ("  ".join(f"{k} {d * 100:.1f}" for k, (d, *_) in sorted(deep.items(), key=lambda x: -x[1][0]) if d > .015) or "nothing"), flush=True)

"""How a dress falls when she sits: the cloth is simulated once from standing to sitting, on her own body and a seat,
and stored as the blend shape "sit" (dev/people/build.py). The pose is the clip `sitting-idle`, knees together: game/scripts/woman.gd
turns the thighs by the same KNEES."""
import json, pathlib, struct
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
ROOT = pathlib.Path(__file__).resolve().parents[2]
BONES = {"hips": "Hip", "spine": "Waist", "mid": "Spine01", "clavL": "L_Clavicle", "clavR": "R_Clavicle", "chest": "Spine02", "neck": "NeckTwist01", "head": "Head", "armL": "L_Upperarm", "armR": "R_Upperarm", "foreL": "L_Forearm", "foreR": "R_Forearm",
         "handL": "L_Hand", "handR": "R_Hand", "thighL": "L_Thigh", "thighR": "R_Thigh", "shinL": "L_Calf", "shinR": "R_Calf", "footL": "L_Foot", "footR": "R_Foot", "toeL": "L_ToeBase", "toeR": "R_ToeBase"}
AIM = {"armL": "foreL", "armR": "foreR", "foreL": "handL", "foreR": "handR", "thighL": "shinL", "thighR": "shinR", "shinL": "footL", "shinR": "footR"}
KNEES = {"thighL": -0.26, "thighR": 0.17}
EPS = .013

def quat(q):
    x, y, z, w = q / np.linalg.norm(q); return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
def axis(v, a):
    v = v / max(np.linalg.norm(v), 1e-12); K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
def between(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); return axis(np.cross(a, b), np.arccos(np.clip(a @ b, -1, 1)))

def pose(J, names, par, clip="sitting-idle", knees=KNEES):
    """The clip on this skeleton, as motion.gd plays it: u (0 standing .. 1 sitting) -> a 4x4 for each bone."""
    raw = (ROOT / "game/assets/anim/human.bin").read_bytes(); n = struct.unpack("<I", raw[:4])[0]; k = json.loads(raw[4:4 + n]); js = k["joints"]; w = len(js) * 4 + 3
    row = np.frombuffer(raw[4 + n:], "<i2").reshape(-1, w)[k["clips"][clip]["at"]].astype(float); src = np.array(k["rest"]); ix = {a: i for i, a in enumerate(names)}; Q = {}; turns = {}
    for i, j in enumerate(js):
        q = quat(row[i * 4:i * 4 + 4]); q = axis(np.array([0, 1., 0]), knees[j]) @ q if j in knees else q; p = k["parents"][i]; Q[j] = Q[js[p]] @ q if p >= 0 else q
    fix = {j: between(J[ix[BONES[AIM[j]]]] - J[ix[BONES[j]]], src[js.index(AIM[j])] - src[js.index(j)]) if j in AIM else np.eye(3) for j in js}
    G = {j: Q[j] @ fix[j] for j in js}
    for i, j in enumerate(js):
        p = k["parents"][i]; turns[ix[BONES[j]]] = G[js[p]].T @ G[j] if p >= 0 else G[j]
    from scipy.spatial.transform import Rotation as Rot
    vec = {i: Rot.from_matrix(t).as_rotvec() for i, t in turns.items()}
    def at(u):
        M = [None] * len(J); hip = np.array([0, row[-2], row[-1]]) * 4 / 32767 * J[ix["Hip"]][1] * u
        def g(i):
            if M[i] is None:
                L = np.eye(4)
                if i in vec: t = Rot.from_rotvec(vec[i] * u).as_matrix(); L[:3, :3] = t; L[:3, 3] = J[i] - t @ J[i]
                if i == ix["Hip"]: L[:3, 3] += hip
                M[i] = (g(par[i]) if par[i] >= 0 else np.eye(4)) @ L
            return M[i]
        return np.array([g(i) for i in range(len(J))])
    return at

def four(W):
    top = np.argsort(-W, 1)[:, :4]; o = np.zeros_like(W); np.put_along_axis(o, top, np.take_along_axis(W, top, 1), 1); return o / np.maximum(o.sum(1, keepdims=True), 1e-9)
def bend(A, W, v): B = np.tensordot(W, A, 1); return np.einsum("nij,nj->ni", B[:, :3, :3], v) + B[:, :3, 3]

def seat(parts, body, J, names, par, samples, normals):
    """For each part of the dress what "sit" adds to its points and normals; and the pose, for judging what is hidden then."""
    at = pose(J, names, par); ix = {a: i for i, a in enumerate(names)}
    bv = np.concatenate([p["v"] for p in body]); bW = np.concatenate([p["W"] for p in body]); off = np.cumsum([0] + [len(p["v"]) for p in body]); bf = np.concatenate([p["f"] + o for p, o in zip(body, off)])
    low = bW[:, [ix[a] for a in names if any(s in a for s in ("Hand", "Forearm", "Upperarm", "Index", "Mid", "Ring", "Pinky", "Thumb", "Elbow"))]].sum(1) < .3; bf = bf[(low & (bv[:, 1] < J[ix["Hip"]][1] + .30))[bf].all(1)]
    v0 = np.concatenate([r["v"] for r in parts]); W0 = four(np.concatenate([r["W"] for r in parts])); off = np.cumsum([0] + [len(r["v"]) for r in parts]); F0 = np.concatenate([r["f"] + o for r, o in zip(parts, off)])
    _, uq, inv = np.unique(np.round(v0, 5), axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); v, W, F = v0[uq], W0[uq], inv[F0]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; n = len(v)
    # threads: edges, the pairs across them (stiffness), and what holds separate layers and buttons on
    E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]); O = np.concatenate([F[:, 2], F[:, 0], F[:, 1]]); E = np.sort(E, 1); o = np.lexsort(E.T[::-1]); E, O = E[o], O[o]
    same = (E[1:] == E[:-1]).all(1); B = np.stack([O[1:][same], O[:-1][same]], 1); B = B[B[:, 0] != B[:, 1]]; E = np.unique(E, axis=0)
    _, lab = connected_components(coo_matrix((np.ones(len(E)), E.T), (n, n)), False); d, i = cKDTree(v).query(v, k=16); a = np.repeat(np.arange(n), 16); b = i.ravel(); m = (lab[a] != lab[b]) & (d.ravel() < .012); X = np.stack([a[m], b[m]], 1)
    C = np.concatenate([E, B, X]); rest = np.linalg.norm(v[C[:, 0]] - v[C[:, 1]], axis=1); kind = np.repeat([0, 1, 2], [len(E), len(B), len(X)])
    k = np.array([1.2e6, 1.5e4, 4e5])[kind]; lo = np.array([.80, .72, 1.])[kind]; hi = np.array([1.04, 1.05, 1.])[kind]
    pin = v[:, 1] > J[ix["Hip"]][1] + .035; h = 1 / 60; mass = np.where(pin, 1e9, 1 / h ** 2 )
    S = coo_matrix((np.ones(len(C)), (np.arange(len(C)), C[:, 0])), (len(C), n)) - coo_matrix((np.ones(len(C)), (np.arange(len(C)), C[:, 1])), (len(C), n)); S = S.tocsr(); K = (S.T @ diags(k) @ S).tocsc(); Sk = (S.T @ diags(k)).tocsr()
    end = bend(at(1), bW, bv); thigh = np.zeros(len(bv), bool); thigh[bf.ravel()] = True; hz, kz = bend(at(1), np.eye(len(J)), J)[[ix["L_Thigh"], ix["L_Calf"]], 2]
    under = thigh & (end[:, 2] > kz + .12) & (end[:, 2] < hz); ys, zf = end[under, 1].min() - .004, kz + .13
    def contact(x):
        d, i = tree.query(x, distance_upper_bound=.10); ok = np.isfinite(d); i = np.where(ok, i, 0); return i, np.where(ok, EPS - ((x - sv[i]) * sn[i]).sum(1), -1)
    def project(x, who):
        x = x.copy(); i, dep = contact(x); hit = who & (dep > 0); x[hit] += sn[i[hit]] * dep[hit, None]
        dy, dz = floor - x[:, 1], x[:, 2] - zf; q = who & (dy > 0) & (dz > 0) & ~hit; up = q & (dy <= dz); fr = q & (dy > dz); x[up, 1] = floor; x[fr, 2] = zf; return x, hit | q
    touch = np.zeros(n, bool); x = v.copy(); vel = np.zeros_like(x); GO, STAY = 90, 60
    for f in range(1, GO + STAY + 1):
        u = min(1, f / GO); u = u * u * (3 - 2 * u)
        if f <= GO:
            A = at(u); pv = bend(A, bW, bv); sv, sn, _ = samples(pv, bf, normals(pv, bf), bW[:, :1], .009); tree = cKDTree(sv); hold = bend(A, W, v); floor = ys - .35 * (1 - u)
        s = x + vel * h * .965 + np.array([0, -5 * h * h, 0]); s[pin] = hold[pin]; old = x.copy(); x = np.where(pin[:, None], hold, x + (s - x) * .9); 
        near = (touch | (contact(x)[1] > -.004)) & ~pin; w = mass + near * 3e6; solve = splu((K + diags(w)).tocsc()); s, _ = project(s, near); goal = np.where(near[:, None], project(x, near)[0], 0); touch = np.zeros(n, bool)
        for it in range(9):
            D = S @ x; L = np.linalg.norm(D, axis=1); T = np.clip(L, rest * lo, rest * hi); x = solve.solve(mass[:, None] * s + (w - mass)[:, None] * goal + Sk @ (D * (T / np.maximum(L, 1e-9))[:, None]))
            x, hit = project(x, ~pin); touch |= hit; goal = np.where(near[:, None], x, 0)
        vel = (x - old) / h; vel[touch] *= .55; l = np.linalg.norm(vel, axis=1, keepdims=True); vel *= np.minimum(1, 3 / np.maximum(l, 1e-9))
    strain = np.linalg.norm(x[E[:, 0]] - x[E[:, 1]], axis=1) / np.maximum(rest[:len(E)], 1e-9); print(f"   sit: {n} points, {len(np.unique(lab))} pieces, stretched {np.quantile(strain, .5):.2f} / {np.quantile(strain, .99):.2f}, still moving {np.quantile(np.linalg.norm(vel, axis=1), .95):.2f} m/s, hem {x[:, 1].min():.2f}")
    # back into the rest pose
    X = x[inv]; Bm = np.linalg.inv(np.tensordot(W0, at(1), 1)); back = np.einsum("nij,nj->ni", Bm[:, :3, :3], X) + Bm[:, :3, 3]; N = normals(X, F0); N = np.einsum("nij,nj->ni", Bm[:, :3, :3], N); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9); out = []
    for r, a, b in zip(parts, off[:-1], off[1:]): sd = np.sign((normals(r["v"], r["f"]) * r["n"]).sum(1, keepdims=True)); out.append((back[a:b] - r["v"], N[a:b] * np.where(sd < 0, -1, 1) - r["n"], X[a:b]))
    return out, lambda p: bend(at(1), four(p["W"]), p["v"])

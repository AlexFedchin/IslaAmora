"""Build the six women from Character Creator models: game/assets/m/<name>.glb

    python dev/people/build.py [name ...]

All sources share one base mesh, so parts can be matched by their UVs. For each woman this
 - completes the body where the source left out what her clothes hid (shape from her own body, blended into a full one),
 - gives her face the visemes, blinks and smiles of a source that has them,
 - fits the dresses onto her, takes the skin weights over, and removes the skin a dress covers,
 - ALWAYS builds the torso and upper thighs under a dress as an opaque cloth lining, never as skin, and refuses
   to write a woman whose dress fits badly: nobody in this game can be undressed, not even by a bug,
 - writes one GLB: 1 unit = 1 m, feet on y = 0, facing -Z, every joint's rest turn is the identity.
Mesh names: head, lash, eyes, teeth, tongue, hair*, body_<outfit>, <outfit>_*. The outfit "swim" comes from swim.py.
"""
import pathlib, sys
import numpy as np
from scipy.optimize import minimize
from scipy.spatial import cKDTree
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[1]; sys.path.insert(0, str(HERE))
from glb import Glb, Writer
import drape
SRC = ROOT / "tools/sketchfab"; OUT = ROOT / "game/assets/m"
DONOR = SRC / "chars/vera.glb"
# facial shapes: name -> [(index in the donor, weight)]
SHAPES = {"v_open": [(0, 1)], "v_closed": [(1, 1)], "v_dental": [(2, 1)], "v_o": [(3, 1)], "v_w": [(4, 1)], "v_wide": [(5, 1)], "v_ch": [(6, 1)], "v_lip": [(7, 1)],
          "brow_in": [(8, 1), (9, 1)], "brow_up_l": [(10, 1)], "brow_up_r": [(11, 1)], "brow_down": [(12, 1), (13, 1)],
          "blink_l": [(16, 1)], "blink_r": [(17, 1)], "squint": [(18, 1), (19, 1)], "wide": [(20, 1), (21, 1)],
          "smile": [(66, 1), (67, 1)], "smile_l": [(66, 1)], "smile_sharp": [(68, 1), (69, 1)], "frown": [(70, 1), (71, 1)]}
# the 52 standard (ARKit) expressions out of the donor's 148 (Character Creator's order: 8 brows, 16 eyes, 44 nose, 60 cheeks, 66 mouth), as strong as
# in Audio2Face's own head (measured by laying one head over the other). voice/lips.py writes how much of each a recording needs.
for _n, _l, _r in (("mouthSmile", [(68, .55), (66, .24)], 1), ("mouthFrown", [(70, .45), (84, .1)], 1), ("mouthDimple", [(74, .45)], 1), ("mouthStretch", [(72, .32), (70, .1)], 1), ("mouthPress", [(76, .85)], 1),
                   ("mouthLowerDown", [(120, .5)], 1), ("mouthUpperUp", [(118, .7)], 1), ("cheekSquint", [(60, .6)], 1), ("noseSneer", [(44, .4), (46, .5)], 1), ("browDown", [(12, 1.2), (14, .3)], 1), ("browOuterUp", [(10, .5)], 1),
                   ("eyeSquint", [(18, .7), (60, .1)], 1), ("eyeWide", [(20, .7)], 1)):
    SHAPES["a_" + _n + "Left"] = _l; SHAPES["a_" + _n + "Right"] = [(i + 1, w) for i, w in _l]
SHAPES |= {"a_mouthClose": [(123, .42)], "a_mouthFunnel": [(3, .35), (86, .4), (87, .4), (88, .4), (89, .4)], "a_mouthPucker": [(4, 1.1), (3, .2)], "a_mouthLeft": [(108, .7)], "a_mouthRight": [(109, .7)],
           "a_mouthRollLower": [(92, .6), (93, .6)], "a_mouthRollUpper": [(90, .8), (91, .8)], "a_mouthShrugLower": [(115, 1.3)], "a_mouthShrugUpper": [(114, .8)], "a_cheekPuff": [(64, .45), (65, .45)], "a_browInnerUp": [(8, .5), (9, .5), (14, .5), (15, .5)]}
# name: source, height, hair share kept, outfits: outfit -> (what it is, options). "own" are the source's own clothes, "wear" those of others: (whose, what, tint).
CAST = {
    "marisol": dict(src="hg_crop", h=1.69, own=["Female_T_Shirt", "Denim_shorts", "Canvas_shoes"], eve=("corset", {"tint": (5.2, .62, .85)})),
    "freya": dict(src="hg_shirt", h=1.72, own=["Rolled_sleeves_shirt", "Sport_sneakers", "Slim_fit_pants"], eve=("slip", {"tint": (0.62, 0.80, 0.92)})),
    "scarlett": dict(src="hg_jacket", h=1.77, day=("slip", {"tint": (.15, .14, .16)}), over=["Punk_Leather_jacket"], shoes=["High_Heels"], eve=("satin", {"tint": (3.0, 0.30, 0.42)})),
    "naomi": dict(src="jj_anna", h=1.71, day=("floral", {}), eve=("gown", {}), hair=0.38),
    "isadora": dict(src="jj_arianna", h=1.76, day=("swimdress", {}), eve=("corset", {}), hair=0.22, drop=["BodyTail"], heels="hg_jacket"),
    "bianca": dict(src="vera", mould=True, h=1.66, wear=[("hg_shirt", "Rolled_sleeves_shirt", (2.7, 1.95, .72)), ("hg_jacket", "Denim_shorts", None), ("hg_crop", "Canvas_shoes", None)], eve=("reddress", {"tint": (.16, 1.25, .95), "snug": .75})),
}
# garments: which way they face (turn about y, degrees), a first guess of the scale, parts to leave out, arms lowered (degrees)
CLOTH = {"corset": dict(s=.001), "floral": dict(s=.292, yaw=-90), "gown": dict(s=.001), "reddress": dict(s=1.0, skip=[1], arm=14, neck=.15, sleeve=.150, top=.090, hem=.012, short=.03, slim=.84), "satin": dict(s=.001),
         "slip": dict(s=1.0, only="ClothPiece"), "strapless": dict(s=.001), "swimdress": dict(s=.001), "tankjeans": dict(s=.001)}
SKIN = ["Std_Skin_Body", "Std_Skin_Arm", "Std_Skin_Leg", "Std_Nails"]
EPS = 0.008
CLOSED = ("gown", "satin", "floral", "reddress")      # long, without a slit: no leg is ever seen above the hem

def bone(n):                       # CC_Base_L_Thigh_04 -> L_Thigh
    p = n.replace("CC_Base_", "").split("_")
    return "_".join(p[:-1]) if len(p) > 1 and p[-1].isdigit() else "_".join(p)

class Body:
    """A source model in metres, y up, facing -Z, feet on the ground, 1.70 m tall."""
    def __init__(self, path):
        g = self.g = Glb(path); self.parts = list(g.meshes())
        sk = g.j["skins"][0]; ibm = g.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)
        self.names = [bone(g.nodes[x]["name"]) for x in sk["joints"]]
        G = np.linalg.inv(ibm)
        # joints without weights of their own come with an empty matrix: they sit where their nearest child does (a twist bone)
        blank = [i for i in range(len(ibm)) if np.allclose(ibm[i], np.eye(4), atol=1e-6)]; node = list(sk["joints"]); at = {x: i for i, x in enumerate(node)}; todo = set(blank)
        for _ in range(12):
            for i in sorted(todo):
                kids = [(np.linalg.norm(g.nodes[c].get("translation", [0, 0, 0])), at[c]) for c in g.nodes[node[i]].get("children", []) if c in at and at[c] not in todo]
                if kids:
                    d, k = min(kids); G[i] = G[k]; todo.discard(i)
                    if d > 1.5: G[i] = G[k] @ np.linalg.inv(g.local(node[k]))
        for i in sorted(todo): G[i] = G[at[g.par[node[i]]]] if g.par.get(node[i]) in at else np.eye(4)       # ends of chains
        P = dict(zip(self.names, G[:, :3, 3]))
        up = P["Head"] - (P["L_Foot"] + P["R_Foot"]) / 2; ax = np.argmax(abs(up)); u = np.zeros(3); u[ax] = np.sign(up[ax])
        left = P["L_Hand"] - P["R_Hand"]; left -= u * (left @ u); left /= np.linalg.norm(left); left = np.eye(3)[np.argmax(abs(left))] * np.sign(left[np.argmax(abs(left))])
        fwd = np.cross(left, u)                              # she faces -Z; her left hand is at -X
        self.R = np.array([-left, u, -fwd])
        sk_v = [r["v"] for r in self.parts if r["mat"] in SKIN or "Skin_Head" in r["mat"] or "hoe" in r["mat"] or "neaker" in r["mat"] or "Heel" in r["mat"]]
        q = np.concatenate(sk_v) @ self.R.T; lo, hi = q[:, 1].min(), max((r["v"] @ self.R.T)[:, 1].max() for r in self.parts if "Skin_Head" in r["mat"])
        self.s = 1.70 / (hi - lo); mid = (P["Hip"] @ self.R.T) * [1, 0, 1]; self.t = -np.array([mid[0], lo, mid[2]]) * self.s
        for r in self.parts:
            r["v"] = self.place(r["v"]); r["n"] = r["n"] @ self.R.T if r["n"] is not None else None
            nb = len(self.names)
            if "j" in r:
                W = np.zeros((len(r["v"]), nb)); np.add.at(W, (np.arange(len(W))[:, None], r["j"]), r["w"]); r["W"] = W / np.maximum(W.sum(1, keepdims=True), 1e-9)
        self.J = np.array([self.place(P[n]) for n in self.names])
        idx = {x: i for i, x in enumerate(sk["joints"])}
        self.par = []
        for x in sk["joints"]:
            p = g.par.get(x)
            while p is not None and p not in idx: p = g.par.get(p)
            self.par.append(-1 if p is None else idx[p])
    def place(self, v): return v @ self.R.T * self.s + self.t
    def part(self, mat): return next((r for r in self.parts if r["mat"] == mat), None)

    moved = staticmethod(lambda part, D: D)                   # a chance to fit the expressions to other lids (mould.py)

def source(name):
    """The model a woman is made of."""
    me = Body(SRC / f"chars/{CAST[name]['src']}.glb")
    if CAST[name].get("mould"): import mould; mould.apply(me)
    return me

def reindex(W, frm, to):           # weights from one skeleton's bone order into another's
    ix = {n: i for i, n in enumerate(to)}; out = np.zeros((len(W), len(to)))
    for k, n in enumerate(frm):
        if n in ix: out[:, ix[n]] += W[:, k]
        elif W[:, k].any(): out[:, ix["Head" if "ooth" in n or "ongue" in n or "aw" in n else "Spine02"]] += W[:, k]
    return out

def uv_match(a, b, tol=2e-3):      # for each vertex of a, the vertex of b with the same UV (or -1)
    d, i = cKDTree(b).query(a); return np.where(d < tol, i, -1)

def normals(v, f):
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); key = np.round(v, 5); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
    acc = np.zeros((inv.max() + 1, 3)); [np.add.at(acc, inv[f[:, k]], n) for k in range(3)]; o = acc[inv]; return o / np.maximum(np.linalg.norm(o, axis=1, keepdims=True), 1e-12)

def full_body(me, donor):
    """All of the skin below the neck: the donor's mesh in this woman's shape."""
    known_d, known_t, parts = [], [], []; others = {m: me.part(m) for m in SKIN + ["Std_Skin_Head"]}
    def rim(m, t):                 # vertices next to where the source cut her skin off under her clothes: often tucked in
        q, inv = np.unique(np.round(t["v"], 4), axis=0, return_inverse=True); inv = inv.ravel(); f = inv[t["f"]]
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, c = np.unique(e, axis=0, return_counts=True)
        edge = np.zeros(len(q), bool); edge[u[c == 1].ravel()] = True
        rest = np.concatenate([o["v"] for k, o in others.items() if k != m and o is not None]); edge &= cKDTree(rest).query(q)[0] > .004
        for _ in range(2): edge[f[edge[f].any(1)].ravel()] = True
        return edge[inv]
    for m in SKIN + ["Std_Skin_Head"]:
        d, t = donor.part(m), me.part(m)
        if d is None or t is None: continue
        k = uv_match(d["uv"], t["uv"]); ok = k >= 0
        gap = np.linalg.norm(t["v"][k] - d["v"], axis=1); ok &= gap < 0.12
        if m == "Std_Skin_Body": ok &= ~rim(m, t)[k]
        known_d.append(d["v"][ok]); known_t.append(t["v"][k[ok]] - d["v"][ok])
        if m in SKIN: parts.append((m, d, t, k, ok))
        else:                                               # the bottom of the neck, if the source cut it off under a collar
            miss = (k < 0) & (d["v"][:, 1] < donor.J[donor.names.index("Head")][1] - .04); f = d["f"][miss[d["f"]].any(1)]
            if len(f): u, inv = np.unique(f.ravel(), return_inverse=True); parts.append((m, {**d, "v": d["v"][u], "uv": d["uv"][u], "W": d["W"][u], "f": inv.reshape(-1, 3)}, t, k[u], ok[u])); print("   neck:", len(f), "triangles added")
    KD, KT = np.concatenate(known_d), np.concatenate(known_t); tree = cKDTree(KD); out = []
    for m, d, t, k, ok in parts:
        dist, i = tree.query(d["v"], k=24); w = 1 / (dist + 0.004) ** 2; w /= w.sum(1, keepdims=True); disp = (KT[i] * w[..., None]).sum(1)
        v = d["v"] + disp; v[ok] = t["v"][k[ok]]
        W = reindex(d["W"], donor.names, me.names); W[ok] = t["W"][k[ok]]
        out.append(dict(mat=m, v=v, uv=d["uv"].copy(), f=d["f"].copy(), W=W, ok=ok, tn=np.where(ok[:, None], t["n"][k], 0)))
    allv = np.concatenate([p["v"] for p in out]); off = np.cumsum([0] + [len(p["v"]) for p in out]); allf = np.concatenate([p["f"] + o for p, o in zip(out, off)])
    N = normals(allv, allf)
    for p, o in zip(out, off):
        n = N[o:o + len(p["v"])]; neck = me.J[me.names.index("NeckTwist01")][1] - .01; p["n"] = np.where((p["ok"] & (p["v"][:, 1] > neck))[:, None], p["tn"], n)
    return out

def carry(src, mats, me, full, donor):
    """Clothes that another Character Creator woman wears, moved onto this one. Both bodies have the same points, so every point of the cloth moves as the skin under it does and keeps its distance."""
    she = Body(SRC / f"chars/{src}.glb"); hers = {p["mat"]: p for p in full_body(she, donor)}; a = [hers[p["mat"]] for p in full if p["mat"] in hers]; b = [p for p in full if p["mat"] in hers]
    A, D_ = np.concatenate([p["v"] for p in a]), np.concatenate([q["v"] - p["v"] for p, q in zip(a, b)]); tree = cKDTree(A); off = np.cumsum([0] + [len(p["v"]) for p in a]); F = np.concatenate([p["f"] + o for p, o in zip(a, off)])
    sa = samples(A, F, normals(A, F), D_); B_ = A + D_; sb = samples(B_, F, normals(B_, F), D_); ta, tb = cKDTree(sa[0]), cKDTree(sb[0]); out = []
    def signed(t, s, p): d, i = t.query(p); q = ((p - s[0][i]) * s[1][i]).sum(1); return np.where(q < 0, -d, d), i
    for m in mats:
        for r in [r for r in she.parts if r["mat"] == m]:
            _, uq, inv = np.unique(np.round(r["v"], 5), axis=0, return_index=True, return_inverse=True); v = r["v"][uq]; d, i = ta.query(v, k=60); w = 1 / (d + .012) ** 2; w /= w.sum(1, keepdims=True); x = v + (sa[2][i] * w[..., None]).sum(1)
            nb = cKDTree(v).query(v, k=13)[1]; want = np.clip(signed(ta, sa, v)[0], .003, .02); more = np.zeros_like(x)
            for step in range(14):                          # no nearer to her skin than it was to the other one's
                s, i = signed(tb, sb, x + more); more = more + sb[1][i] * np.where(s > -.06, np.maximum(want - s, 0), 0)[:, None]
                if step < 12: more = .4 * more + .6 * more[nb].mean(1)
            x = (x + more)[inv.ravel()]; out.append({**r, "v": x, "n": normals(x, r["f"]), "W": reindex(r["W"], she.names, me.names), "g": she.g})
    return out

def lbs(W, v, J, turns, par, inverse=False):
    """Bend the rest pose: turns = {bone index: 3x3}; joints without one follow their parent."""
    n = len(J); M = [None] * n
    def g(i):
        if M[i] is None:
            p = g(par[i]) if par[i] >= 0 else np.eye(4); L = np.eye(4)
            if i in turns: L[:3, :3] = turns[i]; L[:3, 3] = J[i] - turns[i] @ J[i]
            M[i] = p @ L
        return M[i]
    A = np.array([g(i) for i in range(n)]); B = np.tensordot(W, A, 1)
    if inverse: B = np.linalg.inv(B)
    return np.einsum("nij,nj->ni", B[:, :3, :3], v) + B[:, :3, 3]

def rotz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.]])

def samples(v, f, n, W, step=0.007):
    """Points spread over the surface, with normals and weights."""
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    k = np.clip(np.ceil(area / step ** 2).astype(int), 1, 60); fi = np.repeat(np.arange(len(f)), k); rng = np.random.default_rng(1)
    r1, r2 = np.sqrt(rng.random(len(fi))), rng.random(len(fi)); u = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1)
    mix = lambda x: (x[f[fi]] * u[..., None]).sum(1)
    nn = mix(n); return mix(v), nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9), mix(W)

def garment(name):
    o = CLOTH[name]; f = SRC / f"cloth/{name}_lo.glb"; g = Glb(f if f.exists() else SRC / f"cloth/{name}.glb"); out = []
    for i, r in enumerate(g.meshes()):
        if i in o.get("skip", []) or ("only" in o and o["only"] not in r["name"]): continue
        Wm = g.world(r["node"]); v = r["v"] @ Wm[:3, :3].T + Wm[:3, 3]; a = np.radians(o.get("yaw", 0) + 180); c, s = np.cos(a), np.sin(a)
        R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]); r["v"] = v @ R.T * o["s"]; out.append(r)
    return g, out

def fit(name, body, J, names, par, snug=0.):
    """The garment's parts placed on this body, with weights. snug: how much of the air between cloth and body is taken in from the chest to the hips."""
    g, parts = garment(name); o = CLOTH[name]; ix = {n: i for i, n in enumerate(names)}
    bv = np.concatenate([p["v"] for p in body]); bn = np.concatenate([p["n"] for p in body]); bW = np.concatenate([p["W"] for p in body])
    off = np.cumsum([0] + [len(p["v"]) for p in body]); bf = np.concatenate([p["f"] + k for p, k in zip(body, off)])
    turns = {}
    if "arm" in o:
        a = np.radians(o["arm"]); turns = {ix["L_Upperarm"]: rotz(a), ix["R_Upperarm"]: rotz(-a)}
    pv = lbs(bW, bv, J, turns, par) if turns else bv; pn = normals(pv, bf)
    sv, sn, sW = samples(pv, bf, pn, bW); tree = cKDTree(sv)
    v = np.concatenate([r["v"] for r in parts]); lens = np.cumsum([0] + [len(r["v"]) for r in parts])
    hi = v[:, 1] > np.quantile(v[:, 1], .4); v = v - [(np.quantile(v[hi, 0], .03) + np.quantile(v[hi, 0], .97)) / 2, 0, 0]
    pick = np.random.default_rng(2).choice(len(v), min(4000, len(v)), replace=False); q = v[pick]; y0 = np.quantile(q[:, 1], .55); cen = np.zeros(3)          # sizes change from the floor up
    top = q[:, 1] > y0
    def signed(p):
        d, i = tree.query(p); s = ((p - sv[i]) * sn[i]).sum(1); return d, np.where(s < 0, -d, d), i
    def cost(x):
        p = (q - cen) * [x[3], x[0], x[4]] + cen + [x[5], x[1], x[2]]; d, s, _ = signed(p)
        lim = max(0, abs(x[0] - 1) - .07) + max(0, abs(x[3] - 1.05) - .14) + max(0, abs(x[4] - 1.08) - .18) + max(0, abs(x[1]) - .08) + max(0, abs(x[2]) - .07) + max(0, abs(x[5]) - .09)
        return lim * 400 + (np.minimum(s - EPS, 0)[top] ** 2).mean() * 3e4 + np.minimum(d[top], .05).mean() * 40 + (np.minimum(s - EPS, 0) ** 2).mean() * 5e3 + ((x[3] - x[0]) ** 2 + (x[4] - x[0]) ** 2) * 6
    best = None
    for s0 in (.95, 1.0, 1.04):
        for t0 in (-.04, 0., .04):
            r = minimize(cost, [s0, t0, .01, s0, s0, 0], method="Nelder-Mead", options=dict(maxiter=420, xatol=1e-3, fatol=1e-4, initial_simplex=np.array([[s0, t0, .01, s0, s0, 0]] * 7) + np.vstack([np.zeros(6), np.diag([.05, .04, .03, .05, .05, .02])])))
            if best is None or r.fun < best.fun: best = r
    x = best.x; print(f"   {name}: cost {best.fun:.3f} scale {x[0]:.3f}/{x[3]:.3f}/{x[4]:.3f} shift {x[1]:.3f} {x[2]:.3f}")
    v = (v - cen) * [x[3], x[0], x[4]] + cen + [x[5], x[1], x[2]]
    # push what lies inside the skin out, and let the push spread smoothly
    _, uq, inv = np.unique(np.round(v, 5), axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); w = v[uq].copy(); kt = cKDTree(w); _, nb = kt.query(w, k=13)
    base = w.copy(); disp = np.zeros_like(w)
    for it in range(14):
        d, s, i = signed(base + disp); need = np.maximum(EPS - s, 0); need[need > .09] = 0; push = sn[i] * need[:, None]; disp = disp + push
        if it < 12: disp = np.where(need[:, None] > 0, .5 * disp + .5 * disp[nb].mean(1), .25 * disp + .75 * disp[nb].mean(1))
    w = base + disp
    if snug:
        for _ in range(6):
            d, s, i = signed(w); y = w[:, 1]; hipy = J[ix["Hip"]][1]; k = np.clip((y - hipy + .16) / .14, 0, 1) * np.clip((J[ix["L_Upperarm"]][1] - (.02 if "top" in o else .09) - y) / .06, 0, 1) * (s < .12); pull = -np.maximum(s - EPS - .004, 0)[:, None] * sn[i] * (k * snug * .45)[:, None]
            for _ in range(10): pull = .3 * pull + .7 * pull[nb].mean(1)
            w = w + pull; d, s, i = signed(w); w = w + sn[i] * (np.maximum(EPS - s, 0) * (s > -.05))[:, None]
    if "slim" in o:                                          # a narrower skirt, down to the knees
        a, b = J[ix["Hip"]][1] - .08, J[ix["L_Calf"]][1]; w[:, [0, 2]] *= 1 - (1 - o["slim"]) * np.clip((a - w[:, 1:2]) / (a - b), 0, 1.2)
    # weights from the skin next to it
    d, i = tree.query(w, k=6); ww = 1 / (d + .003); ww /= ww.sum(1, keepdims=True); W = (sW[i] * ww[..., None]).sum(1)
    if "arm" not in o:
        for n, k in ix.items():
            if any(a in n for a in ("Upperarm", "Forearm", "Elbow", "Hand", "Pinky", "Ring", "Mid", "Index", "Thumb")): W[:, k] = 0
    crotch = J[ix["L_Thigh"]][1] - .085; hip = ix["Hip"]
    if name != "tankjeans":        # a skirt: both legs share it, more evenly towards the middle
        knee = J[ix["L_Calf"]][1]; below = np.clip((crotch + .05 - w[:, 1]) / .12, 0, 1)
        side = 1 / (1 + np.exp(w[:, 0] / .028)); low = np.clip((knee + .02 - w[:, 1]) / .25, 0, 1) * .55
        S = np.zeros_like(W); hipshare = .22
        for sd, k in (("L", side), ("R", 1 - side)):
            S[:, ix[sd + "_Thigh"]] += (1 - hipshare) * k * (1 - low); S[:, ix[sd + "_Calf"]] += (1 - hipshare) * k * low
        S[:, ix["Pelvis"] if "Pelvis" in ix else hip] += hipshare; W = W * (1 - below[:, None]) + S * below[:, None]
    if "top" in o:                                           # nothing on the shoulders: they don't pull it along
        for n, k in ix.items():
            if any(a in n for a in ("Upperarm", "Forearm", "Elbow", "Clavicle", "Neck", "Head")): W[:, ix["Spine02"]] += W[:, k]; W[:, k] = 0
    W = W / np.maximum(W.sum(1, keepdims=True), 1e-9)
    for _ in range(8): W = .4 * W + .6 * W[nb].mean(1)
    if turns: w = lbs(W, w, J, turns, par, inverse=True)
    v, W = w[inv], W[inv]
    for r, a, b in zip(parts, lens[:-1], lens[1:]):
        r["v"], r["W"] = v[a:b], W[a:b]
    allf = np.concatenate([r["f"] + a for r, a in zip(parts, lens)]); N = normals(v, allf)
    for r, a, b in zip(parts, lens[:-1], lens[1:]):
        n = N[a:b]; r["n"] = n
        if "sleeve" in o: sleeveless(r, J, names, o["sleeve"])
        if "short" in o:                                     # ends this far above the knees
            y = J[ix["L_Calf"]][1] + o["short"]; cut(r, y); r["f"] = r["f"][~(r["v"][:, 1][r["f"]] < y - 1e-6).any(1)]; r["v"], r["f"], r["n"], r["uv"], r["W"] = compact(r["v"], r["f"], r["n"], r["uv"], r["W"])
        if "top" in o:                                       # a straight edge this far under the shoulder joints: strapless
            y = J[ix["L_Upperarm"]][1] - o["top"]; cut(r, y); r["f"] = r["f"][~(r["v"][:, 1][r["f"]] > y + 1e-6).any(1)]; r["v"], r["f"], r["n"], r["uv"], r["W"] = compact(r["v"], r["f"], r["n"], r["uv"], r["W"])
    return g, parts

def covered(v, n, tv, tf, far):
    """Which points have cloth in front of them (rays along the normal and around it)."""
    a = tv[tf[:, 0]]; e1, e2 = tv[tf[:, 1]] - a, tv[tf[:, 2]] - a; cen = a + (e1 + e2) / 3; tree = cKDTree(cen); rad = np.sqrt(np.maximum((e1 ** 2).sum(1), (e2 ** 2).sum(1)).max())
    side = np.cross(n, [0, 1, .01]); side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9); upv = np.cross(side, n); hits = np.zeros(len(v), int); dirs = [n] + [n + .5 * d for d in (side, -side, upv, -upv)]
    near = tree.query_ball_point(v, far + rad)
    for d in dirs:
        d = d / np.linalg.norm(d, axis=1, keepdims=True)
        for i, c in enumerate(near):
            if not c: continue
            c = np.asarray(c); h = np.cross(d[i], e2[c]); det = (e1[c] * h).sum(1); ok = abs(det) > 1e-14; inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
            s = v[i] - d[i] * .004 - a[c]; u = (s * h).sum(1) * inv; q = np.cross(s, e1[c]); w = q @ d[i] * inv; t = (e2[c] * q).sum(1) * inv
            hits[i] += bool((ok & (u >= 0) & (w >= 0) & (u + w <= 1) & (t > 0) & (t < far)).any())
    return hits >= 5

def joined(p, more, seen):
    """Of the points `more`, those that hang together with skin that is seen anyway (through a slit, below a hem)."""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    q = np.unique(np.round(p["v"], 4), axis=0, return_inverse=True)[1].ravel(); n = q.max() + 1; on = np.zeros(n, bool); on[q[more | seen]] = True; f = q[p["f"]]; e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = e[on[e].all(1)]
    _, lab = connected_components(coo_matrix((np.ones(len(e)), e.T), (n, n)), False); return more & (np.bincount(lab[q], seen, lab.max() + 1)[lab[q]] >= 60)

def avg_colour(g, mi, tint, uv):
    """The cloth's mean colour where she wears it (not the empty parts of the picture), linear."""
    m = g.j["materials"][mi]; pb = m.get("pbrMetallicRoughness", {}); im = g.image(pb.get("baseColorTexture")); fac = np.array(pb.get("baseColorFactor", [1, 1, 1, 1])[:3])
    if im is None: return fac.tolist()
    im = im.convert("RGB"); im.thumbnail((256, 256)); x = np.asarray(im).astype(float); q = uv % 1; x = x[np.minimum((q[:, 1] * x.shape[0]).astype(int), x.shape[0] - 1), np.minimum((q[:, 0] * x.shape[1]).astype(int), x.shape[1] - 1)][:, None]
    if tint is not None: x = x.mean(2, keepdims=True) * np.array(tint) if max(tint) <= 1 else (18 + x.mean(2, keepdims=True) * .55) * np.array(tint)
    return (((np.clip(np.median(x.reshape(-1, 3), 0), 0, 255) / 255) ** 2.2) * (fac if tint is None else 1)).tolist()

def compact(v, f, *more):
    u, inv = np.unique(f.ravel(), return_inverse=True); return (v[u], inv.reshape(-1, 3), *[m[u] for m in more])

def smooth_skin(im):
    """Paint over the chest detail of a body skin (colour, roughness or bumps): it is always under cloth, and nobody gets to see it in the files either."""
    if im is None: return None
    from PIL import Image, ImageFilter
    a = np.asarray(im.convert("RGB")).astype(float); h, w = a.shape[:2]; Y, X = np.mgrid[:h, :w]
    for cx, cy in ((.3975, .74), (.6015, .74)):
        d = np.hypot(X / w - cx, Y / h - cy); ring = a[(d > .050) & (d < .066)]; k = np.clip((.052 - d) / .016, 0, 1)[..., None]
        a = a * (1 - k) + ring.mean(0) * k
    return Image.fromarray(a.astype("u1"))

def sleeveless(r, J, names, wide):
    """The sleeves off, in a straight line down each side at this distance from the middle."""
    shoulder = J[names.index("L_Upperarm")][1]
    for sg in (-1, 1):
        v = r["v"].copy(); up = v[:, 1] > shoulder - .22 - np.maximum(sg * v[:, 0] - .20, 0) * 1.5; n0 = len(v); y = v[:, 1].copy(); r["v"] = np.stack([y, np.where(up, sg * v[:, 0], np.minimum(sg * v[:, 0], wide - .001)), v[:, 2]], 1); cut(r, wide)
        r["f"] = r["f"][~(r["v"][:, 1][r["f"]] > wide + 1e-6).any(1)]; q = r["v"]; r["v"] = np.stack([sg * q[:, 1], q[:, 0], q[:, 2]], 1); r["v"][:n0] = v
    r["v"], r["f"], r["n"], r["uv"], r["W"] = compact(r["v"], r["f"], r["n"], r["uv"], r["W"])

def cut(p, line):
    """Split the triangles of a part at the height `line`, so that a border there is straight."""
    v, n, uv, w = [list(p[k]) for k in ("v", "n", "uv", "W")]; Y = p["v"][:, 1]; out = []; made = {}
    def mid(a, b):
        key = (min(a, b), max(a, b))
        if key not in made:
            t = (line - v[a][1]) / (v[b][1] - v[a][1]); made[key] = len(v)
            for l in (v, n, uv, w): l.append(l[a] * (1 - t) + l[b] * t)
            v[-1] = np.array([v[-1][0], line, v[-1][2]])
        return made[key]
    side = Y > line; cnt = side[p["f"]].sum(1); out = list(p["f"][(cnt == 0) | (cnt == 3)])
    for f in p["f"][(cnt == 1) | (cnt == 2)]:
        q = side[f]; i = int(np.where(q == (q.sum() == 1))[0][0]); a, b, c = f[i], f[(i + 1) % 3], f[(i + 2) % 3]; ab, ac = mid(a, b), mid(a, c)
        out += [np.array([a, ab, ac]), np.array([ab, b, c]), np.array([ab, c, ac])]
    p.update(v=np.array(v), n=np.array(n), uv=np.array(uv), W=np.array(w), f=np.array(out))

def build(name):
    c = CAST[name]; print("==", name); me = source(name); donor = Body(DONOR); W = Writer(); k = c["h"] / 1.70
    nj = len(me.names); root = 1; J = me.J * k
    W.j["nodes"][0]["children"] = [1]                       # joints: nodes 1..nj, no turns
    for i, n in enumerate(me.names):
        p = me.par[i]; W.j["nodes"].append({"name": n, "translation": (J[i] - (J[p] if p >= 0 else 0)).tolist()})
    for i, p in enumerate(me.par):
        if p >= 0: W.j["nodes"][1 + p].setdefault("children", []).append(1 + i)
        elif i: W.j["nodes"][0]["children"].append(1 + i)
    ibm = np.tile(np.eye(4), (nj, 1, 1)); ibm[:, :3, 3] = -J
    W.j["skins"] = [{"joints": [1 + i for i in range(nj)], "inverseBindMatrices": W.acc(ibm.transpose(0, 2, 1).reshape(-1, 16), "MAT4", 5126), "skeleton": 1}]
    def mat(g, mi, nm, size=1024, alpha=None, tint=None, rough=None, cut=False, plain=False):
        m = g.j["materials"][mi]; pb = m.get("pbrMetallicRoughness", {}); sg = m.get("extensions", {}).get("KHR_materials_pbrSpecularGlossiness", {}); key = f"{nm}"
        bt = pb.get("baseColorTexture") or sg.get("diffuseTexture"); im = g.image(bt); skin = nm == "Std_Skin_Body"; im = smooth_skin(im) if skin else im; a = m.get("alphaMode") == "BLEND" if alpha is None else alpha
        col = list(pb.get("baseColorFactor", sg.get("diffuseFactor", [1, 1, 1, 1])))
        if tint is not None: col = [min(1.0, x * y) for x, y in zip(col[:3], tint)] + [1]
        if tint is not None and im is not None:             # tints go into the picture, so they can also lighten
            x = np.asarray(im.convert("RGB")).astype(float); gray = x.mean(2, keepdims=True); from PIL import Image
            x = gray * np.array(tint) if max(tint) <= 1 else (18 + gray * .55) * np.array(tint); im = Image.fromarray(np.clip(x, 0, 255).astype("u1")); col = [1, 1, 1, 1]
        if plain: im = None; col = [*[(min(255, 90 * x) / 255) ** 2.2 for x in tint], 1]      # only the weave, no print
        d = {"pbrMetallicRoughness": {"baseColorFactor": col, "metallicFactor": pb.get("metallicFactor", 1.0 if "metallicRoughnessTexture" in pb else 0.0), "roughnessFactor": pb.get("roughnessFactor", 1.0) if rough is None else rough}, "doubleSided": True}
        t = W.tex(im, key + "_c", size, a)
        if t: d["pbrMetallicRoughness"]["baseColorTexture"] = t
        if "metallicRoughnessTexture" in pb and rough is None: d["pbrMetallicRoughness"]["metallicRoughnessTexture"] = W.tex((smooth_skin if skin else (lambda x: x))(g.image(pb["metallicRoughnessTexture"])), key + "_r", size)
        elif rough is not None or "metallicRoughnessTexture" not in pb: d["pbrMetallicRoughness"]["metallicFactor"] = min(d["pbrMetallicRoughness"]["metallicFactor"], 0.0 if rough is not None else 1.0)
        if "normalTexture" in m: d["normalTexture"] = W.tex((smooth_skin if skin else (lambda x: x))(g.image(m["normalTexture"])), key + "_n", size)
        if a: d["alphaMode"] = "MASK" if cut else "BLEND"
        return W.material(nm, **d)
    def add(nm, prims, shapes=None):
        """prims: [(v, n, uv, f, W, material)]"""
        out = []; prims = [p for p in prims if len(p[3])]
        if not shapes:                                      # one piece for each material
            by = {}
            for p in prims: by.setdefault(p[5], []).append(p)
            prims = [(*[np.concatenate([p[i] for p in q]) for i in range(3)], np.concatenate([p[3] + o for p, o in zip(q, np.cumsum([0] + [len(p[0]) for p in q]))]), np.concatenate([p[4] for p in q]), m) for m, q in by.items()]
        elif shapes == ["sit"]:
            by = {}
            for p in prims: by.setdefault(p[5], []).append(p)
            prims = [(*[np.concatenate([p[i] for p in q]) for i in range(3)], np.concatenate([p[3] + o for p, o in zip(q, np.cumsum([0] + [len(p[0]) for p in q]))]), np.concatenate([p[4] for p in q]), m, [tuple(np.concatenate([p[6][0][i] for p in q]) for i in (0, 1))]) for m, q in by.items()]
        for v, n, uv, f, w, m, *sh in prims:
            top = np.argsort(-w, 1)[:, :4]; tw = np.take_along_axis(w, top, 1); tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
            p = {"attributes": {"POSITION": W.acc(v * k, "VEC3", 5126, 34962, True), "NORMAL": W.acc(n, "VEC3", 5126, 34962), "TEXCOORD_0": W.acc(uv, "VEC2", 5126, 34962),
                 "JOINTS_0": W.acc(top, "VEC4", 5123, 34962), "WEIGHTS_0": W.acc(tw, "VEC4", 5126, 34962)}, "indices": W.acc(f.ravel(), "SCALAR", 5125, 34963), "material": m}
            if sh: p["targets"] = [{"POSITION": W.acc((s[0] if isinstance(s, tuple) else s) * k, "VEC3", 5126, 34962, True), **({"NORMAL": W.acc(s[1], "VEC3", 5126, 34962)} if isinstance(s, tuple) else {})} for s in sh[0]]
            out.append(p)
        me_ = {"name": nm, "primitives": out}
        if shapes: me_["extras"] = {"targetNames": shapes}; me_["weights"] = [0.0] * len(shapes)
        W.j["meshes"].append(me_); W.j["nodes"].append({"name": nm, "mesh": len(W.j["meshes"]) - 1, "skin": 0}); W.j["nodes"][0]["children"].append(len(W.j["nodes"]) - 1)
    # ---- face
    for m, nm in (("Std_Skin_Head", "head"), ("Std_Eyelash", "lash")):
        t, d = me.part(m), donor.part(m); u = uv_match(t["uv"], d["uv"], .01); sh = []
        for s, l in SHAPES.items():
            D = np.zeros_like(t["v"])
            for i, w in l:
                x = donor.g.target(d, i)
                if x is not None: D += (x @ donor.R.T * donor.s)[u] * (u >= 0)[:, None] * w
            sh.append(me.moved(m, D))
        add(nm, [(t["v"], t["n"], t["uv"], t["f"], t["W"], mat(me.g, t["matid"], nm, 2048 if nm == "head" else 512), sh)], list(SHAPES))
    # ---- eyes, teeth, tongue, hair
    eyes = [r for r in me.parts if r["mat"] in ("Std_Cornea_R", "Std_Cornea_L", "Eye_Left", "Eye_Right")] or [r for r in me.parts if ("Std_Eye_" in r["mat"] and "Occ" not in r["mat"]) or r["mat"] == "Ga_Eye"]
    add("eyes", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(me.g, r["matid"], r["mat"], 512, rough=.12)) for r in eyes])
    add("teeth", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(me.g, r["matid"], r["mat"], 512)) for r in me.parts if r["mat"] in ("Std_Upper_Teeth", "Std_Lower_Teeth", "Teeth", "Mouth", "Std_Tongue")])
    hair = [r for r in me.parts if "Transparency" in r["mat"] and "Lash" not in r["mat"]]; prims = []
    for r in hair:
        v, f, keep = r["v"], r["f"], c.get("hair", 1.0)
        if keep < 1 and len(v) > 9000:                      # fewer strands: leave out whole cards
            from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
            _, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(v), len(v))), False)
            f = f[np.random.default_rng(3).random(lab.max() + 1)[lab[f[:, 0]]] < keep]
        v, f, n, uv, w = compact(v, f, r["n"], r["uv"], r["W"]); prims.append((v, n, uv, f, w, mat(r.get("g", me.g), r["matid"], "hair_" + r["mat"], 1024, True)))
    add("hair", prims); print("   hair", sum(len(p[0]) for p in prims), "vertices")
    # ---- skin and clothes
    skins = {m: mat(me.g, me.part(m)["matid"], m, 1024) for m in SKIN}; skins["Std_Skin_Head"] = mat(me.g, me.part("Std_Skin_Head")["matid"], "head", 2048)
    extra = [r for r in me.parts if "ecklace" in r["name"] and name != "marisol"]
    if "own" in c:
        add("body_day", [(r["v"], r["n"], r["uv"], r["f"], r["W"], skins[m]) for m in SKIN for r in [me.part(m)]])
        own = [r for r in me.parts if any(r["mat"].startswith(o) or r["name"].startswith(o) for o in c["own"])]
        add("day_own", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(me.g, r["matid"], "day_" + r["mat"] + str(i), 1024, False)) for i, r in enumerate(own)])
    if "wear" in c:
        full = full_body(me, donor); on = [({**r}, t) for src, m, t in c["wear"] for r in carry(src, [m], me, full, donor)]; off = np.cumsum([0] + [len(r["v"]) for r, _ in on]); cv, cf = np.concatenate([r["v"] for r, _ in on]), np.concatenate([r["f"] + a for (r, _), a in zip(on, off)]); prims = []
        for p in full:
            hid = covered(p["v"], p["n"], cv, cf, .05); f = p["f"][~hid[p["f"]].all(1)]
            if len(f): v, f, n, uv, w = compact(p["v"], f, p["n"], p["uv"], p["W"]); prims.append((v, n, uv, f, w, skins[p["mat"]]))
        add("body_day", prims); print(f"   soles {-min(r['v'][:, 1].min() for r, _ in on) * 1000:.0f} mm under her bare feet (woman.gd: SOLES)")
        add("day_own", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(r["g"], r["matid"], f"day_{r['mat']}", 1024, False, t)) for r, t in on])
    for when in ("day", "eve"):
        if when not in c: continue
        full = full_body(me, donor); nm, o = c[when]; g, parts = fit(nm, full, me.J, me.names, me.par, o.get("snug", 0.)); tv = np.concatenate([r["v"] for r in parts]); off = np.cumsum([0] + [len(r["v"]) for r in parts]); tf = np.concatenate([r["f"] + a for r, a in zip(parts, off)])
        sat, posed = drape.seat(parts, full, me.J, me.names, me.par, samples, normals); sf = tf
        for r, q in zip(parts, sat): r["sit"] = [(q[0], q[1])]
        sv_ = np.concatenate([q[2] for q in sat])
        if "top" in o:                                         # the shirt gets a plain colour of its own, without the print
            from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
            waist = me.J[me.names.index("Hip")][1] + .02; more = []
            for r in parts:
                q = np.unique(np.round(r["v"], 4), axis=0, return_inverse=True)[1].ravel(); f = q[r["f"]]; n_ = q.max() + 1
                _, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (n_, n_)), False); lab = lab[q]
                hi = np.array([r["v"][lab == l][:, 1].max() if (lab == l).any() else 0 for l in range(lab.max() + 1)]) > waist + .22
                up = hi[lab[r["f"][:, 0]]]; print("     shirt", up.sum(), "of", len(up), "triangles")
                for part, sel in ((0, up), (1, ~up)):
                    if sel.any(): more.append({**r, "f": r["f"][sel], "matid": r["matid"], "shirt": part == 0})
            parts = more
        over = [r for r in me.parts if any(r["mat"].startswith(o_) or r["name"].startswith(o_) for o_ in c.get("over", []))] if when == "day" else []
        ov, of = tv, tf                                        # her own jacket over it: what it covers of the dress is left out
        if over:
            off = np.cumsum([0] + [len(r["v"]) for r in over]); jv = np.concatenate([r["v"] for r in over]); jf = np.concatenate([r["f"] + a for r, a in zip(over, off)])
            for r in parts:
                hid = covered(r["v"], r["n"], jv, jf, .12); r["f"] = r["f"][~hid[r["f"]].all(1)]
            ov, of = np.concatenate([tv, jv]), np.concatenate([tf, jf + len(tv)])
            add("day_over", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(me.g, r["matid"], "day_" + r["mat"] + str(i), 1024, False)) for i, r in enumerate(over)])
        mats = {}
        for r in parts:
            if r.get("shirt"): r["matid"] = (r["matid"], "shirt"); mats[r["matid"]] = mat(g, r["matid"][0], f"{when}_shirt", 1024, False, o["top"], plain=True)
        for r in parts:
            if r["matid"] not in mats: print("    ", len(mats), g.j["materials"][r["matid"]].get("name")); mats[r["matid"]] = mat(g, r["matid"], f"{when}_{nm}{len(mats)}", 2048 if nm == "floral" else 1024, False, o.get("tints", {}).get(len(mats), o.get("tint")), plain=len(mats) in o.get("plain", []))
        add(f"{when}_{nm}", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mats[r["matid"]], r["sit"]) for r in parts] + [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(me.g, r["matid"], "jewel_" + r["mat"], 256), [(r["v"] * 0, r["n"] * 0)]) for r in extra if when == "eve"], ["sit"])
        # the lining: chest line down to mid-thigh is cloth, whatever the dress above it does
        jy = lambda b: me.J[me.names.index(b)][1]; top, low = jy("L_Upperarm") - CLOTH[nm].get("neck", .085), jy("L_Thigh") - .20
        d = cKDTree(tv).query(np.concatenate([p["v"][(p["v"][:, 1] < top) & (p["v"][:, 1] > jy("L_Thigh"))] for p in full if p["mat"] == "Std_Skin_Body"]))[0]
        fitq = (d < .05).mean(); print(f"   {nm}: cloth within 5 cm of {fitq:.0%} of the torso, height {tv[:, 1].min():.2f}..{tv[:, 1].max():.2f}, neckline allowed below {top:.2f}")
        if not fitq >= .8 or not 1.2 < top < 1.45 or not .4 < low < .9: raise SystemExit(f"{name}: {nm} does not fit, nothing written")
        avg = [((90 * x) / 255) ** 2.2 for x in o["top"]] if "top" in o else (lambda r: avg_colour(g, r["matid"], o.get("tint"), r["uv"]))(max(parts, key=lambda r: len(r["v"]))); lining = W.material(f"{when}_lining", pbrMetallicRoughness={"baseColorFactor": [*avg, 1], "metallicFactor": 0.0, "roughnessFactor": .8}, doubleSided=True)
        lined = []
        for p in full:
            if p["mat"] not in ("Std_Skin_Body", "Std_Skin_Leg"): continue
            edge = top - .035; cut(p, edge); cut(p, low)      # still well above the bust
            y = p["v"][p["f"]][:, :, 1].mean(1); inside = (y < edge) & (y > low); f = p["f"][inside]; p["f"] = p["f"][~inside]
            if len(f): v, f, n, uv, w = compact(p["v"] - p["n"] * .007, f, p["n"], p["uv"], p["W"]); lined.append((v, n, uv, f, w, lining))
        lent = []
        if "heels" in c:                                       # another woman's heels, moved to these feet
            sh = Body(SRC / f"chars/{c['heels']}.glb"); r = sh.part("High_Heels"); v = r["v"].copy(); left = v[:, 0] < 0
            for sd, m in (("L", left), ("R", ~left)): v[m] += me.J[me.names.index(sd + "_Foot")] - sh.J[sh.names.index(sd + "_Foot")]
            v[:, 1] -= v[:, 1].min(); lent = [(v, r["n"], r["uv"], r["f"], reindex(r["W"], sh.names, me.names), mat(sh.g, r["matid"], f"heels_{when}", 1024, False))]; add(f"{when}_heels", lent)
        prims = lined; shoes = [r for r in me.parts if any(r["mat"].startswith(s) for s in c.get("shoes", []))]
        for p in full:
            hid = covered(p["v"], p["n"], ov, of, .16); pv = posed(p)         # and still covered when she sits
            pn = normals(pv, p["f"]); shown = (p["v"][:, 1] < jy("Hip")) & ~covered(pv, pn, sv_, sf, .16) & ~covered(pv, -pn, sv_, sf, .04); leg = (p["v"][:, 1] < jy("Hip")) & (p["v"][:, 1] > tv[:, 1].min() + CLOTH[nm].get("hem", .14))
            if nm in CLOSED: hid |= leg
            elif nm != "swimdress": hid &= ~joined(p, shown & hid, ~hid)      # a knee that only pokes through stays hidden
            if over: hid |= covered(p["v"], -p["n"], jv, jf, .035)          # skin that would poke through the jacket
            if lent: hid |= covered(p["v"], p["n"], lent[0][0], lent[0][3], .03) | (p["v"][:, 1] < .035)
            f = p["f"][~hid[p["f"]].all(1)]
            if shoes and p["mat"] in ("Std_Skin_Leg", "Std_Nails"):     # in heels: only the skin the source shows
                r = me.part(p["mat"]); h2 = (covered(r["v"], r["n"], tv, tf, .16) & covered(posed(r), normals(posed(r), r["f"]), sv_, sf, .16)) | (r["v"][:, 1] > (tv[:, 1].min() + CLOTH[nm].get("hem", .14) if nm in CLOSED else low)); f2 = r["f"][~h2[r["f"]].any(1)]; 
                if len(f2): v, f2, n, uv, w = compact(r["v"], f2, r["n"], r["uv"], r["W"]); prims.append((v, n, uv, f2, w, skins[p["mat"]]))
                continue
            if len(f): v, f, n, uv, w = compact(p["v"], f, p["n"], p["uv"], p["W"]); prims.append((v, n, uv, f, w, skins[p["mat"]]))
        add(f"body_{when}", prims)
        if shoes: add(f"{when}_shoes", [(r["v"], r["n"], r["uv"], r["f"], r["W"], mat(me.g, r["matid"], f"day_{r['mat']}{when}", 1024, False)) for r in shoes])
    OUT.mkdir(parents=True, exist_ok=True); W.save(OUT / f"{name}.glb"); print("  ", round((OUT / f"{name}.glb").stat().st_size / 1e6, 1), "MB")

if __name__ == "__main__":
    import faces, swim                                       # brows that move, and her swimsuit, cut from the same body
    for n in sys.argv[1:] or CAST: build(n); faces.brows(n); swim.dress(n)

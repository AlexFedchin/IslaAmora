"""Fits a clip to each woman's own body: what should touch the ground or herself does, nothing goes through anything, knees and elbows bend only
the way they can. make.py calls it for the clips in CONTACT; the result is a small turn of each joint on top of the clip ("<clip>@<woman>" in human.bin).

    python dev/motion/fit.py [clip,clip] [--who freya]        prints what is left, on every body (nothing is written)
    python dev/motion/fit.py --write bianca                   one woman's body is new: fits every clip to her again (then dev/anim/bake.py)
"""
import argparse, concurrent.futures as cf, re, sys
import numpy as np
from scipy.spatial import cKDTree
import take as T, bodies as B
from take import I, N, P
# clip: what lies on the ground; what touches what (part>part: how deep, cm; or @x,y,z: only skin near that place of the second part's joint);
# keys: how many moments are fitted; hold: joints that stay as they are
CONTACT = {
    "sun-back":   dict(ground="trunk thighL shinL footL footR foreL handL foreR", touch="head>handL handR>trunk", keys=12),
    "sun-side":   dict(ground="trunk thighR shinR footR foreR handL", touch="handR>head shinL>shinR", keys=12),
    "sun-front":  dict(ground="trunk thighL thighR shinL shinR foreL foreR handL handR", touch="", keys=12),
    "hug-knees":  dict(ground="trunk footL footR", touch="foreL>shinL foreR>shinR", keys=12),
    "sunscreen":  dict(ground="footL footR", touch="handR>foreL", keys=13, hold="hips spine mid chest thigh shin foot"),
    "lean-hands": dict(ground="trunk thighL shinL footL footR handL handR", touch="", keys=8),
    "sun-recline": dict(ground="", touch="", floor=False, keys=8, hold="hips spine mid chest neck head"),
    "hip-stand":  dict(ground="", touch="handR>trunk", keys=17), "hip-stand2": dict(ground="", touch="handR>trunk", keys=17),
    "hip-clasp":  dict(ground="", touch="handR>handL", keys=17), "hip-clasp2": dict(ground="", touch="handR>handL", keys=17),
    "hip-behind": dict(ground="", touch="handR>handL", keys=17), "hip-behind2": dict(ground="", touch="handR>handL", keys=17),
    "hip-elbow":  dict(ground="", touch="", keys=17), "hip-easy": dict(ground="", touch="", keys=17), "hip-easy2": dict(ground="", touch="", keys=17),
}
for _k, _s in CONTACT.items():  # standing, only the arms are fitted; the legs are laid by plant()
    if _k.startswith("hip-"): _s.update(floor=False, hold="hips spine mid chest neck head thigh shin foot toe")
SOFT = {"trunk": .016, "thigh": .012, "head": .006}         # how far skin gives way
# how freely each joint may turn (radians, about x: bending; y; z): shins and forearms are hinges
FREE = {"hips": (.10, .06, .10), "spine": (.12, .06, .08), "mid": (.10, .06, .08), "chest": (.10, .06, .08), "neck": (.12, .10, .10), "head": (.10, .10, .10), "clav": (.06, .08, .08), "arm": (.25, .25, .25), "fore": (.25, .35, .03),
        "hand": (.2, .2, .2), "thigh": (.20, .10, .15), "shin": (.30, .02, .02), "foot": (.3, .08, .10), "toe": (.02, .02, .02)}
MOST = .6                       # radians: more isn't a correction, then the pose itself is wrong
STIFF = np.array([[1 / x for x in FREE[n.rstrip("LR") if n[-1] in "LR" else n]] for n in N])

def _sign():                    # which way about x bends a knee more
    q = np.tile([0, 0, 0, 1.0], (1, len(N), 1)); a = B.bend(q)[0][0][0]; q[0, I["shinL"]] = T.quat(T.unvec(np.array([.1, 0, 0]))); return float(np.sign(B.bend(q)[0][0][0] - a))
BENDS = _sign()
def soft(p): return SOFT.get(p.rstrip("LR"), .008)
def turned(q0, v):              # v (...,22,3): a turn of each joint, in its own directions
    return T.quat(T.mat(q0) @ T.unvec(v))
def solve(who, q0, h0, spec, v=None, d=None, drop=0.0, rounds=26, near=False, start=False):
    """q0 (22,4), h0 (3): -> v (22,3), d (3, in hip heights)"""
    P_, Q_, S, part, _ = B.skin(who); rest, fix, st = T.body(who); base = np.array([rest[0, 0], drop, rest[0, 2]]); parts = sorted(set(part.tolist()))
    v = np.zeros((len(N), 3)) if v is None else v.copy(); d = np.zeros(3) if d is None else d.copy(); ground = spec["ground"].split(); touch = [x.split(">") for x in spec["touch"].split()]
    stiff = STIFF * np.array([[25.0 if n in spec.get('hold', '').split() or n[:-1] in spec.get('hold', '').split() else 1.0] for n in N]); v0, d0 = (v.copy(), d.copy()) if near and not start else (np.zeros_like(v), np.zeros(3)); eps = 1e-4; best = (9e9, v, d)
    for r in range(rounds):
        V, M, X, _ = next(B.pose(who, turned(q0, v)[None], (h0 + d)[None], drop)); tree = {p: cKDTree(V[part == p]) for p in parts}; ids = {p: np.flatnonzero(part == p) for p in parts}
        a, b, n, want, w = [], [], [], [], []       # residual: n . (point a - point b) - want; b = -1: the ground
        def add(i, j, k, t, s): a.append(i); b.append(j); n.append(k); want.append(t); w.append(s)
        up = np.array([0, 1.0, 0])
        for p in parts:
            y = V[ids[p], 1]; o = ids[p][np.argsort(y)[:14]]
            if p in ground: add(o[2], -1, up, -.006, 60.0)
            for i in o[::2]:
                if V[i, 1] < -.012 and spec.get('floor', True): add(i, -1, up, -.008, 40.0)
        for p in parts:
            for o in parts:
                if o == p: continue
                k = ids[p]
                if frozenset((p, o)) in B.NEAR:
                    j = B.NEAR[frozenset((p, o))]; k = k[np.linalg.norm(V[k] - X[I[j]], axis=1) > B.REACH(j)]
                if not len(k): continue
                t, i = tree[o].query(V[k], distance_upper_bound=.12); ok = np.isfinite(t); 
                if ok.any():
                    k2, j2 = k[ok], ids[o][i[ok]]; g = B.depth(V[k2], V[j2], M[j2]); lim = max(soft(p), soft(o)); bad = np.argsort(g)[:24:3]
                    for z in bad:
                        if g[z] < -lim: add(k2[z], j2[z], M[j2[z]], -lim * .8, 32.0)
                if [p, o] in touch:
                    t, i = tree[o].query(V[k]); z = np.argsort(t)[:3]
                    if t[z[0]] > .002 and not (ok.any() and g.min() < 0):
                        for z in z: j2 = ids[o][i[z]]; u = V[k[z]] - V[j2]; add(k[z], j2, u / max(1e-6, np.linalg.norm(u)), -.002, 30.0)
        if not a:               # nothing touches where it shouldn't
            if best[0] == 9e9: best = (0.0, v.copy(), d.copy())
            break
        a, b, n, want, w = np.array(a), np.array(b), np.array(n), np.array(want), np.array(w)
        # how these points move with every joint
        m = len(N) * 3; dv = np.repeat(v[None], m + 1, 0); dv[np.arange(m), np.arange(m) // 3, np.arange(m) % 3] += eps; G, X2 = T.fk(turned(q0[None], dv), np.repeat((h0 + d)[None], m + 1, 0), rest, fix, st); X2 = X2 + base
        R = G @ fix; at = X2 - np.einsum("tjik,jk->tji", R, rest)
        def where(i): return np.einsum("vj,tjik,vk->tvi", S[i], R, P_[i]) + np.einsum("vj,tji->tvi", S[i], at)
        pa = where(a); pb = np.where((b < 0)[None, :, None], pa * (1, 0, 1), where(np.maximum(b, 0))); f = ((pa - pb) * n).sum(-1) - want      # (m + 1, residuals)
        J = np.concatenate([(f[:-1] - f[-1]).T / eps, n * st * (b < 0)[:, None]], 1) * w[:, None]; e = f[-1] * w
        reg = np.r_[stiff.ravel(), 8.0, 4.0, 8.0] * (1.0 if not near else 1.4); now = np.r_[(v - v0).ravel(), d - d0]
        # knees stay at least a little bent
        q1 = turned(q0, v)[None]; more, em = [], []
        for s, (b1, _) in enumerate(B.bend(q1)):
            if b1[0] < 5: row = np.zeros(m + 3); row[I["shin" + "LR"[s]] * 3] = 60.0 * BENDS; more.append(row); em.append(60.0 * np.radians(b1[0] - 6))
        if more: J, e = np.r_[J, more], np.r_[e, em]
        cost = float(e @ e + ((reg * now) ** 2).sum())
        if cost < best[0]: best = (cost, v.copy(), d.copy())
        A = J.T @ J + np.diag(reg ** 2); step = np.linalg.solve(A, -(J.T @ e + reg ** 2 * now)); step = np.clip(step, -.12, .12) * (1.0 if r < rounds - 8 else .5)
        v += step[:-3].reshape(-1, 3); d += step[-3:]; size = np.linalg.norm(v, axis=1, keepdims=True); v *= np.minimum(1, MOST / np.maximum(size, 1e-6))
        if np.abs(step).max() < 2e-3: break
    return best[1], best[2], best[0]
def start(x):
    who, q, h, name, v, d = x; return solve(who, q, h, CONTACT[name], v, d, B.LIES.get(name, 0.0), 45, start=True)
def clip(who, q, hip, name, first=None):
    """-> turns (K,22,4) and shifts (K,3) for K moments spread over the clip (the last is the first again)"""
    spec = CONTACT[name]; K = spec["keys"]; n = len(q); drop = B.LIES.get(name, 0.0)
    at = np.linspace(0, n - 1, K).round().astype(int); v, d = first or solve(who, q[0], hip[0], spec, drop=drop, rounds=45)[:2]; vs, ds = [v], [d]
    for i in at[1:-1]: v, d, _ = solve(who, q[i], hip[i], spec, vs[0], ds[0], drop, 14, True); vs.append(v); ds.append(d)       # each from the first one, so that nothing creeps
    v, d = np.array(vs), np.array(ds); v, d = (.25 * np.roll(x, 1, 0) + .5 * x + .25 * np.roll(x, -1, 0) for x in (v, d)); v, d = np.r_[v, v[:1]], np.r_[d, d[:1]]
    return T.quat(T.unvec(v)), d
STANDS = ("hip-", "water-stand")               # clips in which the feet stay where they stand
def plant(who, q, hip):
    """Standing: her hip joints sit elsewhere than in the clips' body, so feet that are still there slide on her. Legs laid anew to one place each."""
    rest, fix, st = T.body(who); G, X = T.fk(q, hip, rest, fix, st); goal = X[:, [I["footL"], I["footR"]]].copy(); _, Y = T.fk(q, hip, T.CLIP, np.array([np.eye(3)] * len(N)), 1.0)
    for s, S in enumerate("LR"):
        y = Y[:, I["foot" + S]] * st
        if np.ptp(y[:, [0, 2]], axis=0).max() < .02: goal[:, s] = goal[:, s].mean(0)
        else: goal[:, s] = y - y.mean(0) + goal[:, s].mean(0)
    Q = T.legs(q, hip, rest, fix, st, goal); n = len(q); k = np.r_[np.arange(0, n - 1, max(1, round((n - 1) / 48))), n - 1]; k = np.linspace(0, n - 1, len(k)).round().astype(int)
    c = T.quat(np.swapaxes(T.mat(q[k]), -1, -2) @ T.mat(Q[k])); c[-1] = c[0]; return c, np.zeros((len(k), 3))
def spread(q, hip, c, d):       # the corrections over the whole clip: what the game does (Motion._sample)
    n, K = len(q), len(c); f = np.arange(n) * (K - 1) / (n - 1); i = np.minimum(f.astype(int), K - 2); u = (f - i)[:, None]
    return T.quat(T.mat(q) @ T.mat(T.mix(c[i], c[i + 1], u[:, None]))), hip + d[i] * (1 - u) + d[i + 1] * u
def job(x): return clip(*x)
def everyone(name, q, hip, who=T.WOMEN):
    """Each woman also starts from what was found for the others, and keeps what fits her best: one start alone can end folded up."""
    own = {w: (q, hip) for w in T.WOMEN}; feet = {}
    if name.startswith(STANDS): feet = {w: plant(w, q, hip) for w in T.WOMEN}; own = {w: spread(q, hip, *feet[w]) for w in T.WOMEN}
    if name not in CONTACT: return {w: feet[w] for w in who}
    with cf.ProcessPoolExecutor(12) as ex:
        at = lambda w: (own[w][0][0], own[w][1][0], name); one = list(ex.map(start, [(w, *at(w), None, None) for w in T.WOMEN])); more = [(w, o) for w in who for o in range(6) if T.WOMEN[o] != w]
        two = list(ex.map(start, [(w, *at(w), one[o][0], one[o][1]) for w, o in more])); best = {w: min([one[T.WOMEN.index(w)]] + [r for (x, _), r in zip(more, two) if x == w], key=lambda r: r[2]) for w in who}
        got = dict(zip(who, ex.map(job, [(w, *own[w], name, best[w][:2]) for w in who])))
    for w in feet:              # first the legs, then the arms: as one correction
        if w in got:
            c, d = got[w]; k = len(feet[w][0]); f = np.linspace(0, len(c) - 1, k); i = np.minimum(f.astype(int), len(c) - 2); u = (f - i)[:, None]; got[w] = T.quat(T.mat(feet[w][0]) @ T.mat(T.mix(c[i], c[i + 1], u[:, None]))), d[i] * (1 - u) + d[i + 1] * u
    return got
def show(name, q, hip, fits, step=12):
    """What is left: gaps of more than 1.5 cm and skin more than 2 cm inside."""
    for w, (c, d) in fits.items():
        Q, H = spread(q, hip, c, d); low, deep = B.report(name, Q, H, w, step); s = CONTACT.get(name, {"ground": "", "floor": False}); g = s["ground"].split(); floor = s.get("floor", True)
        off = [f"{k} {min(low[k]):+.1f}..{max(low[k]):+.1f}" for k in g if max(low[k]) > 1.5 or min(low[k]) < -2.5] + [f"{k} {min(v):+.1f}" for k, v in low.items() if floor and k not in g and min(v) < -2]
        most = max(range(len(N)), key=lambda j: np.abs(T.vec(T.mat(c[:, j]))).max()); turn = np.degrees(np.abs(T.vec(T.mat(c[:, most]))).max())
        print(f"  {w:9} knees {' '.join(f'{b.min():.0f}..{b.max():.0f}' for b, _ in B.bend(Q))}  turned most: {N[most]} {turn:.0f}  ground: {'  '.join(off) or 'good'}  inside: " + ("  ".join(f"{k} {x[0] * 100:.1f}@{x[2]}" for k, x in sorted(deep.items(), key=lambda x: -x[1][0])[:6] if x[0] > .02) or "nothing"), flush=True)
def stored(name, who):          # as make.py wrote it
    z = np.load(T.ROOT / f"dev/motion/clips/{name}.npz"); k = "fit_" + who
    if k not in z.files: return None
    F = z[k] / 32767; return F[:, :-3].reshape(len(F), -1, 4), F[:, -3:] * 4
if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("names", nargs="?", default=",".join(CONTACT)); p.add_argument("--who", default=",".join(T.WOMEN)); p.add_argument("--write"); a = p.parse_args()
    if a.write:
        for f in sorted((T.ROOT / "dev/motion/clips").glob("*.npz")):
            z = dict(np.load(f)); k = "fit_" + a.write
            if k not in z: continue
            q, h = B.load(f.stem); c, d = everyone(f.stem, q, h, [a.write])[a.write]; print(f.stem); show(f.stem, q, h, {a.write: (c, d)})
            z[k] = (np.clip(np.concatenate([c.reshape(len(c), -1), d / 4], 1), -1, 1) * 32767).round().astype("<i2"); np.savez_compressed(f, **z)
        sys.exit()
    for n in a.names.split(","):
        q, h = B.load(n); print(n); show(n, q, h, {w: stored(n, w) or everyone(n, q, h, [w])[w] for w in a.who.split(",")})

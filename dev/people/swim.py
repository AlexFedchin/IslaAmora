"""Bikinis for the six women, sewn and stretched over each one's own body, and added to her finished GLB as the outfit "swim".

    python dev/people/swim.py [name ...]        (about a minute each; build.py calls it too)

How one is made:
 - Pattern: every panel (the bottom in one piece, two cups or a bandeau) is a grid of threads between edges that are smooth curves on the body. No edge
   ever follows the triangles of the skin.
 - Cloth: `stretch()` pulls the threads tight, and the body holds them off. So the cloth spans hollows, lies on what is round and never copies what is under it.
   `taut()` does the same for a string: it takes the shortest way over the body, as a string under tension does.
 - Sewing: a folded hem along every edge, round cords, knots and bows, rings, small gathers where a cup sits on its cord.
 - Skin: made finer and rounder, it gives way a little under hems and cords and is in their shadow. Under the cloth it is taken out and an opaque lining put in its
   place. A suit that doesn't cover what it must (`must()`) stops the build. Nobody in this game can be undressed, not even by a bug.
 - Movement: each point of the suit has the weights of the very place of the skin it lies on, so both move as one.
Mesh names: body_swim (skin that is seen), swim_suit.
"""
import json, pathlib, sys
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.sparse import coo_matrix, diags
from scipy.spatial import cKDTree
HERE = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(HERE))
import build as B, drape
from glb import Glb, Writer, thin

# All in metres, on a body 1.70 m tall. Heights of the bottom count from the hip joint.
# low: middle of the waist edge in front; high: middle of it at the back; front, back: where the corners are (from the middle, height); groin: how far the leg edge
# stays from the middle in front; cheek: the same at the back (more covers more); tie: "bow" or "ring" at the hips
# top "cups": gap (half of the space between them at the cord), wide (to the outside), tall (above the bust), or "bandeau": tall, pinch (half height in the middle)
# floor: how much wider the panel is between the legs
# under: how far below the bust the band lies; span: how far the sides of a cup may stand off a deep crease
# still: how much of the thighs' pull on that panel goes to the pelvis (less: it comes along when she draws up her knees)
# trim: colour of hems, cords: of the strings; look, second: the cloth
SUITS = {
    "marisol": dict(top="cups", gap=.020, wide=.066, tall=.112, low=-.018, high=.042, front=(.108, .030), back=(.112, .056), groin=.050, cheek=.060, tie="bow", cloth=(226, 74, 70), trim=(226, 74, 70), cords=(226, 74, 70), look="rib"),
    "freya": dict(top="cups", gap=.016, wide=.068, tall=.108, low=-.014, high=.044, front=(.112, .026), back=(.114, .052), groin=.054, cheek=.066, tie="bow", cloth=(26, 54, 112), trim=(238, 238, 234), cords=(238, 238, 234), look="rib"),
    "scarlett": dict(top="bandeau", tall=.052, pinch=.036, low=-.020, high=.040, front=(.104, .034), back=(.108, .058), groin=.048, cheek=.057, tie="ring", cloth=(24, 23, 27), trim=(24, 23, 27), cords=(24, 23, 27), look="plain"),
    "naomi": dict(top="cups", gap=.018, wide=.067, tall=.110, low=-.016, high=.042, front=(.108, .030), back=(.112, .055), groin=.051, cheek=.062, tie="ring", cloth=(12, 92, 76), trim=(9, 70, 58), cords=(9, 70, 58), look="leaf"),
    "isadora": dict(top="cups", gap=.018, wide=.064, tall=.108, under=0.066, span=.010, low=-.018, high=.042, front=(.108, .032), back=(.112, .057), groin=.050, cheek=.060, floor=.003, tie="ring", cloth=(240, 234, 222), trim=(240, 234, 222), cords=(240, 234, 222), look="rib"),
    "bianca": dict(top="cups", gap=.016, wide=.064, tall=.108, low=-.016, high=.042, front=(.108, .030), back=(.112, .054), groin=.052, cheek=.062,  tie="bow", cloth=(246, 190, 52), trim=(248, 244, 234), cords=(248, 244, 234), look="dots", second=(250, 246, 236)),
}
CLOTH = .0014          # the middle of the cloth over the skin
CORD = .0019           # radius of a string
HEM = .0060            # width of the folded edge

# ------------------------------------------------------------------ the body
def weld(parts):
    """All parts as one mesh, points at the same place made one. (Where body and leg meet, the sources are up to a millimetre apart: that drew a line across her thighs.)"""
    off = np.cumsum([0] + [len(p["v"]) for p in parts]); v = np.concatenate([p["v"] for p in parts]); f = np.concatenate([p["f"] + k for p, k in zip(parts, off)]); W = np.concatenate([p["W"] for p in parts])
    from scipy.sparse.csgraph import connected_components
    pr = cKDTree(v).query_pairs(.0015, output_type="ndarray"); own = np.repeat(np.arange(len(parts)), np.diff(off)); far = np.linalg.norm(v[pr[:, 0]] - v[pr[:, 1]], axis=1); pr = pr[(far < 1.5e-4) | (own[pr[:, 0]] != own[pr[:, 1]])]
    _, inv = connected_components(coo_matrix((np.ones(len(pr)), pr.T), (len(v), len(v))), False); _, uq = np.unique(inv, return_index=True); cnt = np.bincount(inv); v = np.stack([np.bincount(inv, v[:, k]) / cnt for k in range(3)], 1)[inv]; f = inv[f]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    return v[uq], f, W[uq], inv, off

def unit(a): return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)

def refine(v, n, f, split, *more):
    """Triangles with a long edge are cut there, both neighbours at the same place, so that nothing tears. New points lie on the round surface, not on the flat triangle."""
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True); inv = inv.ravel().reshape(3, -1).T
    cut = split(v[u[:, 0]], v[u[:, 1]]); a, b = u[cut].T; m = (v[a] + v[b]) / 2
    pa = m - ((m - v[a]) * n[a]).sum(1, keepdims=True) * n[a]; pb = m - ((m - v[b]) * n[b]).sum(1, keepdims=True) * n[b]; flat = (n[a] * n[b]).sum(1) < .35; new = m + .72 * ((pa + pb) / 2 - m); new[flat] = m[flat]
    at = np.full(len(u), -1); at[cut] = len(v) + np.arange(cut.sum()); E = at[inv]; out = []; k = (E >= 0).sum(1); out.append(f[k == 0])
    t, h = f[k == 3], E[k == 3]; out += [np.stack(q, 1) for q in ((t[:, 0], h[:, 0], h[:, 2]), (h[:, 0], t[:, 1], h[:, 1]), (h[:, 2], h[:, 1], t[:, 2]), (h[:, 0], h[:, 1], h[:, 2]))]
    for r in range(3):                                      # one edge cut, two edges cut
        t, h = np.roll(f, -r, 1), np.roll(E, -r, 1); q = (k == 1) & (h[:, 0] >= 0); a_, b_, c_ = t[q].T; x = h[q, 0]; out += [np.stack([a_, x, c_], 1), np.stack([x, b_, c_], 1)]
        q = (k == 2) & (h[:, 2] < 0); a_, b_, c_ = t[q].T; x, y = h[q, 0], h[q, 1]; out += [np.stack([x, b_, y], 1), np.stack([a_, x, y], 1), np.stack([a_, y, c_], 1)]
    return np.concatenate([v, new]), np.concatenate([n, unit(n[a] + n[b])]), np.concatenate(out), *[np.concatenate([q, (q[a] + q[b]) / 2]) for q in more]

def mean_of(v, f):
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); m = coo_matrix((np.ones(len(e)), e.T), (len(v), len(v))).tocsr(); m.data[:] = 1
    return diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m

class Form:
    """What the cloth lies on. `sd`: how far points are outside of it, and which way is out."""
    def __init__(self, me, full, J):
        h = me.part("Std_Skin_Head"); low = h["v"][:, 1] < J["NeckTwist01"][1] + .075; hv, hf, hw = B.compact(h["v"], h["f"][low[h["f"]].all(1)], h["W"])
        use = [p for p in full if p["mat"] in ("Std_Skin_Body", "Std_Skin_Leg", "Std_Skin_Arm")]; v, f, W, _, _ = weld([*use, dict(v=hv, f=hf, W=hw)])
        hand = W[:, [i for i, n in enumerate(me.names) if "Forearm" in n or "Hand" in n]].sum(1) > .02; ok = ~hand[f].any(1) & (v[f][:, :, 1].min(1) > J["L_Thigh"][1] - .30); v, f, W = B.compact(v, f[ok], W)
        n = B.normals(v, f); self.v0, self.f0, self.W0 = v, f, W
        for lim in (.011, .0055): v, n, f, W = refine(v, n, f, lambda a, b: np.linalg.norm(a - b, axis=1) > lim, W)
        n = B.normals(v, f); m = mean_of(v, f)
        for _ in range(4): n = unit(n + m @ n)
        self.raw, self.f, self.W = v, f, W; self.v, self.n = v, n; self.tree = cKDTree(v); self.J = J
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; self.tri = (a, b, c); self.ftree = cKDTree((a + b + c) / 3)
        t = np.abs(v[:, 0]) < .004; hip = J["L_Thigh"][1]; under = t & (v[:, 1] < hip - .03) & (v[:, 1] > hip - .13) & (n[:, 1] < -.6); self.floor = np.median(v[under, 1]) if under.any() else hip - .088
        self.hip = hip; self.arm = J["L_Upperarm"][1]; self.waist = J["Waist"][1]
        q = v[(v[:, 1] > self.waist + .10) & (v[:, 1] < self.arm - .06) & (v[:, 0] < -.02)]; self.bust = q[q[:, 2].argmin()]
    def soften(self, zone, times, limit):
        """A calmer form inside `zone` (0..1), at most `limit` away from the skin: cloth shows no detail of what is under it."""
        m = mean_of(self.v, self.f); v = self.v.copy()
        for _ in range(times): v += (m @ v - v) * zone[:, None]
        by = v - self.raw; far = np.linalg.norm(by, axis=1, keepdims=True); v = self.raw + by * np.minimum(1, limit[:, None] / np.maximum(far, 1e-9)); self.v = v; n = B.normals(v, self.f)
        for _ in range(4): n = unit(n + m @ n)
        self.n = n; self.tree = cKDTree(v)
    def sd(self, p, k=8):
        d, i = self.tree.query(p, k=k); w = 1 / (d + .0015) ** 2; n0 = self.n[i[:, 0]]; w = w * ((self.n[i] * n0[:, None]).sum(2) > .2); w /= w.sum(1, keepdims=True)
        c = (self.v[i] * w[..., None]).sum(1); n = unit((self.n[i] * w[..., None]).sum(1)); return ((p - c) * n).sum(1), n
    def on(self, p, up=0., times=4):
        p = np.array(p, float)
        for _ in range(times): d, n = self.sd(p); p = p - (d - up)[:, None] * n
        return p
    def steady(self, p, W, names):
        """Between the legs the cloth goes with the pelvis, not half with each thigh: there left and right share their weights evenly, more so towards the middle. The skin next to it does the same, so that no gap opens."""
        ramp = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1)); y = p[:, 1] - self.floor
        g = (1 - ramp(abs(p[:, 0]), .017, .042)) * (1 - ramp(y, .012, .060)) * ramp(y, -.060, -.022) * (1 - ramp(abs(p[:, 2]), .060, .095)); ix = {n: i for i, n in enumerate(names)}; other = [ix.get(("R" if n[0] == "L" else "L") + n[1:], i) if n[:2] in ("L_", "R_") else i for i, n in enumerate(names)]
        M = (W + W[:, other]) / 2; legs = [i for i, n in enumerate(names) if n[:2] in ("L_", "R_")]; hip = ix["Pelvis"] if "Pelvis" in ix else ix["Hip"]; part = M[:, legs].sum(1) * self.still; M[:, legs] *= 1 - self.still; M[:, hip] += part; return W * (1 - g[:, None]) + M * g[:, None]
    def walk(self, p, way, far, up):
        """From a place on the body `far` metres over its surface, setting out in this direction."""
        p = self.on(np.array(p, float)[None], up); way = unit(np.array(way, float)); k = max(1, int(np.ceil(far / .004)))
        for _ in range(k): _, n = self.sd(p); t = unit(way - n * (n @ way)[:, None]); p = self.on(p + t * far / k, up, 2); way = unit(t[0])
        return p[0]
    def weights(self, p):
        """Of the exact place of the skin under each point."""
        _, i = self.ftree.query(p, k=14); a, b, c = (q[i] for q in self.tri); ab, ac, ap = b - a, c - a, p[:, None] - a
        d1, d2, d3 = (ab * ab).sum(2), (ab * ac).sum(2), (ac * ac).sum(2); e1, e2 = (ab * ap).sum(2), (ac * ap).sum(2); den = np.maximum(d1 * d3 - d2 * d2, 1e-18); s = np.clip((d3 * e1 - d2 * e2) / den, 0, 1); t = np.clip((d1 * e2 - d2 * e1) / den, 0, 1); z = np.maximum(s + t, 1); s, t = s / z, t / z
        q = a + ab * s[..., None] + ac * t[..., None]; j = np.linalg.norm(q - p[:, None], axis=2).argmin(1); r = np.arange(len(p)); g = self.f[i[r, j]]; s, t = s[r, j][:, None], t[r, j][:, None]
        return self.W[g[:, 0]] * (1 - s - t) + self.W[g[:, 1]] * s + self.W[g[:, 2]] * t
    def front(self, x, y, back=False):
        """The place on the front (or back) of the body at x, y."""
        x, y = np.broadcast_arrays(np.atleast_1d(np.asarray(x, float)), np.asarray(y, float)); k = (self.n[:, 2] > .05) if back else (self.n[:, 2] < -.05); k &= self.W[:, self.arms].sum(1) < .6; V = self.v[k]
        d, i = cKDTree(V[:, :2]).query(np.stack([x, y], 1), k=24); z = V[i][:, :, 2]; near = np.where(d < d[:, :1] + .010, z, -np.inf if back else np.inf); pick = near.argmax(1) if back else near.argmin(1)
        return np.stack([x, y, z[np.arange(len(x)), pick]], 1)

# ------------------------------------------------------------------ cloth and string
def even(c, n):
    """The same curve with n points at equal steps."""
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; t = np.linspace(0, s[-1], n); return np.stack([np.interp(t, s, c[:, k]) for k in range(3)], 1)

def through(form, pts, n, up, times=60, hold=.12, span=0.):
    """A smooth edge on the body through (nearly) these places. It may leave the skin by `span`: an edge under tension bridges a crease."""
    def lay(c, k):
        if not span: return form.on(c, up, k)
        d, n = form.sd(c); d = d - up; back = np.maximum(d - span, 0) * .5 if span < .015 else np.maximum(d, 0) * .3 * np.exp(-(d / .004) ** 2) * np.clip(np.linspace(-3, 5, len(c)), 0, 1); return c - (np.minimum(d, 0) + back)[:, None] * n       # .015 and more: taut from the breast to the band, whatever is behind
    p = form.on(np.array(pts, float), up); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; c = even(CubicSpline(s, p)(np.linspace(0, s[-1], n * 3)), n); c0 = c.copy()
    for i in range(times):
        c[1:-1] += .5 * ((c[:-2] + c[2:]) / 2 - c[1:-1]) + hold * .1 * (c0[1:-1] - c[1:-1]); c = lay(c, 1)
        if i % 10 == 9: c = even(c, n)
    for _ in range(3): c[1:-1] = (c[:-2] + 2 * c[1:-1] + c[2:]) / 4
    return c

def taut(form, pts, n, up, times=900):
    """A string pulled tight: the shortest way that stays outside of the body."""
    c = even(np.array(pts, float), n)
    for i in range(times):
        q = c.copy(); q[1:-1] += .5 * ((c[:-2] + c[2:]) / 2 - c[1:-1]); d, nn = form.sd(q); push = np.maximum(up - d, 0)[:, None] * nn; push[0] = push[-1] = 0; c = q + push
        if i % 60 == 59: c = even(c, n)
    return c

def stretch(form, G, fixed, up, times=700, sink=.0):
    """The threads of the grid G (rows, columns, 3) pull themselves short, the body holds them off. `fixed`: sewn to an edge or a cord."""
    G = G.copy(); sh = G.shape
    def pull(G, k):
        L = np.zeros_like(G); c = np.zeros(sh[:2] + (1,)); L[1:] += G[:-1]; c[1:] += 1; L[:-1] += G[1:]; c[:-1] += 1; L[:, 1:] += G[:, :-1]; c[:, 1:] += 1; L[:, :-1] += G[:, 1:]; c[:, :-1] += 1; return G + k * (L / c - G) * ~fixed[..., None]
    for i in range(times):
        G = pull(G, .8)
        if i % 2 or i > times - 60:
            d, n = form.sd(G.reshape(-1, 3)); G += (np.maximum(up - d, 0)[:, None] * n).reshape(sh) * ~fixed[..., None]
    if sink:                                                # spandex follows a hollow part of the way
        for _ in range(30):
            d, n = form.sd(G.reshape(-1, 3)); want = np.minimum((d - up) * sink, .006); G -= (np.maximum(want, 0)[:, None] * n).reshape(sh) * .08 * ~fixed[..., None]; G = pull(G, .4)
        d, n = form.sd(G.reshape(-1, 3)); G += (np.maximum(up - d, 0)[:, None] * n).reshape(sh) * ~fixed[..., None]
    return G

# ------------------------------------------------------------------ sewing: everything becomes (points, normals, uv, faces, colour of cloth)
def grain(v, f, G):
    """The cloth laid flat: ribs and prints run the way of the middle thread everywhere, as in a piece cut from one flat cloth. (Least squares: the picture's steps against the threads' steps.)"""
    from scipy.sparse.linalg import splu
    r, c = G.shape[:2]; m = np.gradient(G[:, c // 2], axis=0)
    for _ in range(12): m[1:-1] = (m[:-2] + 2 * m[1:-1] + m[2:]) / 4
    along = unit(m)[(f[:, 0] // c)]; a, b, d = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, d - a); A = np.maximum(np.linalg.norm(n, axis=1), 1e-10); n = n / A[:, None]
    ev = unit(along - (along * n).sum(1, keepdims=True) * n); eu = np.cross(ev, n); gr = np.stack([np.cross(n, d - b), np.cross(n, a - d), np.cross(n, b - a)], 1) / A[:, None, None]
    i = np.repeat(f, 3, 1).ravel(); j = np.tile(f, (1, 3)).ravel(); L = coo_matrix(((np.einsum("tik,tjk->tij", gr, gr) * A[:, None, None]).ravel(), (i, j)), (len(v), len(v))).tocsc() + diags(np.full(len(v), 1e-9)).tocsc(); lu = splu(L); out = []
    for e in (eu, ev): q = lu.solve(np.bincount(f.ravel(), ((gr * e[:, None]).sum(2) * A[:, None]).ravel(), len(v))); out.append(q - q[(r // 2) * c + c // 2])
    return np.stack(out, 1)

class Work:
    def __init__(self, form): self.form = form; self.out = []; self.cords = []; self.edges = []; self.panels = []; self.own = None
    def add(self, v, n, uv, f, mat, rigid=None, W=None):
        W = W if W is not None else self.form.weights(v) if rigid is None else np.repeat(self.form.weights(np.atleast_2d(rigid)), len(v), 0); self.out.append((v, n, uv, f, W, mat))
    def panel(self, G, wave=None):
        """A grid of cloth, with its grain laid out in metres so that ribs and prints stay straight."""
        r, c = G.shape[:2]; idx = np.arange(r * c).reshape(r, c); a, b, d, e = idx[:-1, :-1], idx[:-1, 1:], idx[1:, :-1], idx[1:, 1:]; f = np.concatenate([np.stack([a, b, e], -1).reshape(-1, 3), np.stack([a, e, d], -1).reshape(-1, 3)]); v = G.reshape(-1, 3)
        n = B.normals(v, f); _, out = self.form.sd(v)
        if (n * out).sum() < 0: f = f[:, ::-1]; n = -n
        uv = grain(v, f, G) / .25
        rim = np.concatenate([G[0], G[-1], G[:, 0], G[:, -1]]); d = cKDTree(rim).query(v)[0]; self.panels.append((v, n, d))
        if wave is not None: v = v + n * wave.reshape(-1, 1); n = B.normals(v, f); n = n * np.sign((n * out).sum(1, keepdims=True) + 1e-9)
        W = self.form.weights(v).reshape(r, c, -1); k = np.clip((self.form.sd(v)[0].reshape(r, c, 1) - .0025) / .002, 0, 1)            # where it spans a hollow it moves as the cloth around it, not as the skin that happens to be nearest
        if k.any():
            for _ in range(1500):
                m = np.zeros_like(W); z = np.zeros((r, c, 1)); m[1:] += W[:-1]; z[1:] += 1; m[:-1] += W[1:]; z[:-1] += 1; m[:, 1:] += W[:, :-1]; z[:, 1:] += 1; m[:, :-1] += W[:, 1:]; z[:, :-1] += 1; W += k * (m / z - W)
        W = W.reshape(r * c, -1); self.own = cKDTree(G.reshape(-1, 3)), W
        self.add(v, n, uv, f, "cloth", W=W)
        self.add(v - n * .0009, -n, uv, f[:, ::-1], "lining", W=W)                                       # its other side, opaque as well
    def along(self, v):
        """The weights of the panel sewn last: a hem moves with its cloth."""
        t, W = self.own; d, i = t.query(v, k=4); q = 1 / (d + .0004) ** 2; q /= q.sum(1, keepdims=True); return (W[i] * q[..., None]).sum(1)
    def sweep(self, c, sec, up, mat, closed=False, rigid=None, scale=None, uvw=.012, sewn_on=False):
        """A cross-section (sideways, outwards) moved along a curve."""
        t = np.roll(c, -1, 0) - np.roll(c, 1, 0) if closed else np.gradient(c, axis=0); t = unit(t); up = unit(up - (up * t).sum(1, keepdims=True) * t); side = np.cross(t, up); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
        k = len(sec); sc = np.ones(len(c)) if scale is None else scale; v = (c[:, None] + side[:, None] * (sec[None, :, :1] * sc[:, None, None]) + up[:, None] * (sec[None, :, 1:] * sc[:, None, None])); r = len(c); ring = r if closed else r - 1
        i, j = np.meshgrid(np.arange(ring), np.arange(k), indexing="ij"); i2, j2 = (i + 1) % r, (j + 1) % k; a, b, d, e = i * k + j, i * k + j2, i2 * k + j, i2 * k + j2; f = np.concatenate([np.stack([a, d, e], -1).reshape(-1, 3), np.stack([a, e, b], -1).reshape(-1, 3)])
        v = v.reshape(-1, 3); n = B.normals(v, f); mid = np.repeat(c + up * sec[:, 1].mean(), k, 0)
        if ((v - mid) * n).sum() < 0: f = f[:, ::-1]; n = -n
        uv = np.stack([np.tile(np.arange(k) / k, r), np.repeat(s / uvw, k)], 1); self.add(v, n, uv, f, mat, rigid, self.along(v) if sewn_on else None)
    def cord(self, c, mat="cord", rigid=None, r=CORD, ends=(1., 1.), press=True, flat=.8):
        _, up = self.form.sd(c); up = smooth_line(up, 6); a = np.linspace(0, 2 * np.pi, 10, endpoint=False); s = np.linspace(0, 1, len(c)); sc = np.minimum(1, np.minimum(ends[0] + s * 12, ends[1] + (1 - s) * 12)); self.sweep(c, np.stack([np.cos(a) * r, np.sin(a) * r * flat], 1), up, mat, rigid=rigid, scale=sc)
        if press: self.cords.append(c)
    def hem(self, c, inward, up, sure, mat="trim", wide=HEM, high=.0011, ends=(.42, .42)):
        """The edge folded over and sewn down: a flat band that turns in to the skin outside. `inward`: towards the cloth, `up`: out of it, `sure`: how far to trust that (0..1), for each point."""
        d, out = self.form.sd(c); up = up * np.sign((up * out).sum()); k = np.maximum(np.clip((d - .003) / .004, 0, 1), sure)[:, None]; up = smooth_line(out * (1 - k) + up * k, 12); t = unit(np.gradient(c, axis=0)); up = unit(up - (up * t).sum(1, keepdims=True) * t); side = np.cross(t, up); s = 1. if (side * inward).sum() > 0 else -1.
        q = np.array([[wide, -.0003], [wide * .97, high * .55], [wide * .86, high * .95], [wide * .6, high], [wide * .3, high * 1.05], [.0007, high], [-.0002, high * .55], [-.0004, -.0004], [-.0002, -.0024], [.0014, -.0026]]); q[:, 0] *= s
        x = np.linspace(0, 1, len(c)) * np.linalg.norm(np.diff(c, axis=0), axis=1).sum(); sc = np.minimum(1, np.minimum(ends[0] + x / .045, ends[1] + (x[-1] - x) / .045)); self.sweep(c, q, up, mat, scale=sc, sewn_on=True); self.edges.append(c)
    def tunnel(self, c):
        """The lower edge of a cup, sewn round the string that runs through it. At both ends it closes round the string."""
        _, up = self.form.sd(c); up = smooth_line(up, 10); a = np.linspace(0, 2 * np.pi, 14, endpoint=False); x = np.linspace(0, 1, len(c)) * np.linalg.norm(np.diff(c, axis=0), axis=1).sum(); e = np.clip(np.minimum(x, x[-1] - x) / .005, 0, 1); sc = .60 + .40 * np.sqrt(1 - (1 - e) ** 2)
        g = 1 + .05 * np.sin(x * 2 * np.pi / .0062 + 1.5 * np.sin(x * 90)) * e; self.sweep(c, np.stack([np.cos(a) * .0040, np.sin(a) * .0024 + .0002], 1), up, "trim", scale=sc * g, sewn_on=True); self.edges.append(c)
    def ring(self, p, size=.0085, thick=.0013):
        d, n = self.form.sd(p[None]); n = n[0]; x = unit(np.cross([0, 1, 0], n)); y = np.cross(n, x); a = np.linspace(0, 2 * np.pi, 40, endpoint=False); c = p + size * (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y); d, _ = self.form.sd(c); c += n * (thick * 1.0 - d.min()); b = np.linspace(0, 2 * np.pi, 10, endpoint=False)
        self.sweep(c, np.stack([np.cos(b), np.sin(b)], 1) * thick, np.repeat(n[None], 40, 0), "metal", closed=True, rigid=p); return c.mean(0), x, y, n
    def bow(self, p, size=1., turn=0., seed=0):
        """Two loops, two ends and the knot that holds them, lying on the skin and hanging a little."""
        g = np.random.default_rng(seed); _, n = self.form.sd(p[None]); n = n[0]; down = unit(np.array([0, -1., 0]) - n * -n[1]); x = np.cross(n, down); c_, s_ = np.cos(turn), np.sin(turn); x, down = x * c_ + down * s_, down * c_ - x * s_
        lay = lambda q, lift: self.form.on(q, CORD * .8, 2) + self.form.sd(q)[1] * lift[:, None]
        for sd in (-1, 1):
            L, wd, sag = .027 * size * g.uniform(.92, 1.08), .0075 * size, g.uniform(.45, .75); t = np.linspace(0, 1, 40); a = np.pi * 2 * t; along = L * np.sin(a / 2) ** 1.0; across = wd * np.sin(a) * np.sin(a / 2) ** .5
            d_ = unit(x * sd + down * sag); e_ = np.cross(n, d_); q = p + along[:, None] * d_ + across[:, None] * e_ + (.006 * np.sin(np.pi * t) ** 2)[:, None] * down; self.cord(lay(q, .0010 + .0045 * np.sin(np.pi * t) ** 2 + .0012 * (t > .5)), rigid=p, r=CORD * .85, press=False)
            T = .050 * size * g.uniform(.85, 1.15); t = np.linspace(0, 1, 34); w = g.uniform(.10, .30); q = p + (T * t)[:, None] * unit(down + x * sd * w) + (.0030 * np.sin(t * 5 + g.uniform(0, 3)) * t)[:, None] * x; self.cord(lay(q, .0004 + .0018 * (1 - t) ** 2), rigid=p, r=CORD * .85, press=False)
            k = q[-1]; self.cord(lay(np.linspace(k - down * .0022, k + down * .0022, 6), np.full(6, .0004)), rigid=p, r=CORD * 1.45, press=False, ends=(.55, .55))           # a small knot at the end of each
        k = np.linspace(-1, 1, 12); q = p + (k * .0042)[:, None] * down; up = np.repeat(n[None], 12, 0); a = np.linspace(0, 2 * np.pi, 12, endpoint=False)
        self.sweep(self.form.on(p[None], .0030, 2) + (q - p), np.stack([np.cos(a) * .0040, np.sin(a) * .0032], 1), up, "cord", rigid=p, scale=np.sqrt(np.maximum(1 - k ** 2 * .92, .02)))

def smooth_line(a, times):
    a = a.copy()
    for _ in range(times): a[1:-1] = (a[:-2] + 2 * a[1:-1] + a[2:]) / 4
    return unit(a)

def fabric(o, ribs=False):
    """Colour and relief of the cloth. The picture is 25 cm of it."""
    from PIL import Image, ImageDraw
    n = 1024; c = np.array(o["cloth"], float); im = Image.new("RGB", (n, n), tuple(o["cloth"])); d = ImageDraw.Draw(im); sec = tuple(o.get("second", o["trim"]))
    r = np.random.default_rng(7)
    if o["look"] == "dots":
        for i in range(8):
            for j in range(8):
                x, y = (i + .5 * (j % 2)) * 128 + 32, j * 128 + 64
                for q in (-n, 0, n): d.ellipse([x + q - 17, y - 17, x + q + 17, y + 17], fill=sec)
    if o["look"] == "leaf":                              # palm fronds, drawn at twice the size: a bent stem with slender leaflets
        big = Image.new("RGB", (2 * n, 2 * n), tuple(o["cloth"])); d = ImageDraw.Draw(big); at = []
        for col, count, apart in (((9, 74, 63), 60, 150), ((22, 116, 90), 60, 190), ((92, 160, 116), 34, 270)):
            at = []
            for _ in range(4000):
                q = r.uniform(0, 2 * n, 2)
                if len(at) < count and all(np.hypot(*((q - z + n) % (2 * n) - n)) > apart for z in at): at.append(q)
            for x, y in at:
                a, l, bend = r.uniform(0, 6.28), r.uniform(190, 260), r.uniform(-.9, .9); t = np.linspace(0, 1, 40); dirs = a + bend * t; px = np.cumsum(np.cos(dirs)) * l / 40; py = np.cumsum(np.sin(dirs)) * l / 40
                for qx in (-2 * n, 0, 2 * n):
                    for qy in (-2 * n, 0, 2 * n):
                        if not (-300 < x + qx < 2 * n + 300 and -300 < y + qy < 2 * n + 300): continue
                        d.line([(x + qx + i, y + qy + j) for i, j in zip(px, py)], fill=col, width=5)
                        for k in range(4, 40, 3):
                            w = l * .36 * np.sin(np.pi * min(t[k] * .86 + .14, 1)) ** .8 + 8
                            for sd in (-1, 1):
                                e = dirs[k] + sd * (1.0 - .55 * t[k]); X_, Y_ = x + qx + px[k], y + qy + py[k]; u = np.linspace(0, 1, 9); wd = 6.5 * np.sin(np.pi * u ** .8); cx = X_ + np.cos(e - sd * .35 * u) * w * u; cy = Y_ + np.sin(e - sd * .35 * u) * w * u
                                d.polygon([(i - np.sin(e) * z, j + np.cos(e) * z) for i, j, z in zip(cx, cy, wd)] + [(i + np.sin(e) * z, j - np.cos(e) * z) for i, j, z in zip(cx[::-1], cy[::-1], wd[::-1])], fill=col)
        im = big.resize((n, n), Image.LANCZOS)
    a = np.asarray(im).astype(float); Y, X = np.mgrid[:n, :n]
    rib = np.cos(X / n * 2 * np.pi * 85) if o["look"] == "rib" else .35 * np.cos(X / n * 2 * np.pi * 170) * np.cos(Y / n * 2 * np.pi * 170)
    a = a * (1 + .055 * rib[..., None]) + r.normal(0, 2.0, (n, n, 1)); dx = np.gradient(rib, axis=1) * (.9 if o["look"] == "rib" else .5); dy = np.gradient(rib, axis=0) * .5
    nm = np.stack([-dx, dy, np.ones_like(dx)], 2); nm /= np.linalg.norm(nm, axis=2, keepdims=True)
    return Image.fromarray(np.clip(a, 0, 255).astype("u1")), Image.fromarray(((nm * .5 + .5) * 255).astype("u1"))


# ------------------------------------------------------------------ the pattern
def between(a, b, mid, k):
    """Threads from edge a over the middle to edge b, 2k + 1 points each."""
    t = np.linspace(-1, 1, 2 * k + 1)[None, :, None]; a, b, m = a[:, None], b[:, None], mid[:, None]; return m + (b - a) / 2 * t + ((a + b) / 2 - m) * t ** 2

def bottom(w, o):
    F = w.form; hip = F.hip; fl = F.floor; ends = {}; edge = {}
    waist = {}
    for back, y0, (cx, cy) in ((False, o["low"], o["front"]), (True, o["high"], o["back"])):
        x = np.linspace(-1, 1, 9) * cx; y = hip + y0 + (cy - y0) * np.abs(x / cx) ** 1.8; waist[back] = through(F, F.front(x, y, back), 81, CLOTH)
    for i, s in ((0, -1), (-1, 1)):
        a, z = waist[False][i], waist[True][i]; g, ch, wd = o["groin"], o["cheek"], o.get("more", 0.) * .8 + o.get("floor", 0.)
        P = np.concatenate([a[None], F.front(s * np.array([g * 1.42, g, g * .62]), [hip + .004, hip - .027, hip - .054]), [[s * (.0215 + wd), fl + .010, -.052], [s * (.0190 + wd), fl - .005, -.026], [s * (.0190 + wd), fl - .007 - wd, .004], [s * (.0195 + wd), fl - .008 - wd, .032]],
                            F.front(s * np.array([ch * .46, ch * .80, ch * 1.22]), [hip - .066, hip - .040, hip - .004], True), z[None]])
        edge[s] = through(F, P, 220, CLOTH, 90)
    # the middle thread, front waist to back waist, held off by the body on both sides of it
    c = np.array([waist[False][40], [0, hip - .05, F.front(0., hip - .05)[0, 2]], [0, fl, -.030], [0, fl, .010], [0, hip - .05, F.front(.02, hip - .05, True)[0, 2]], [0, hip, F.front(.02, hip, True)[0, 2]], waist[True][40]])
    mid = taut(F, c, 220, CLOTH, 300)
    # which places of the edges and of the middle belong to one thread: the narrowest place is the same for all
    n = 150; q = np.linspace(0, 1, n); at = {s: (np.abs(edge[s][:, 2] + .008) + (edge[s][:, 1] > fl + .03)).argmin() / 219 for s in edge}; am = (np.abs(mid[:, 2] + .008) + (mid[:, 1] > fl + .03)).argmin() / 219; g0 = (at[-1] + at[1] + am) / 3
    pick = lambda c, a: np.stack([np.interp(np.interp(q, [0, g0, 1], [0, a, 1]), np.linspace(0, 1, len(c)), c[:, k]) for k in range(3)], 1)
    K = 27; G = between(pick(edge[-1], at[-1]), pick(edge[1], at[1]), pick(mid, am), K)
    G[0] = even(waist[False], 2 * K + 1); G[-1] = even(waist[True], 2 * K + 1); fixed = np.zeros(G.shape[:2], bool); fixed[[0, -1]] = True; fixed[:, [0, -1]] = True
    d, nn = F.sd(G.reshape(-1, 3)); G += (np.maximum(CLOTH + .002 - d, 0)[:, None] * nn).reshape(G.shape) * ~fixed[..., None]; G = stretch(F, G, fixed, CLOTH, 900, sink=.5)
    # small folds that run from the corners, where the strings pull
    t = np.linspace(-1, 1, 2 * K + 1)[None]; r = np.linspace(0, 1, n)[:, None]; pullf = np.exp(-(r / .10) ** 2) + np.exp(-((1 - r) / .10) ** 2); wave = .00035 * pullf * np.abs(t) ** 3 * np.sin(np.abs(t) * 3 + r * 210) * (1 - np.abs(t) ** 14)
    w.panel(G, wave)
    for s, col in ((-1, 0), (1, -1)): e = even(G[:, col], 260); w.hem(e, *edge_of(G, col, 260)[:2], 0.)
    for row in (0, -1): w.hem(even(G[row], 120), *edge_of(G.transpose(1, 0, 2), row, 120))
    # the strings at the hips
    for i, s in ((0, -1), (-1, 1)):
        a, z = G[0, i], G[-1, i]; y = max(a[1], z[1]) + .012; side = F.on(np.array([[s * .17, y, a[2] * .35 + z[2] * .15]]), CORD * .7)[0]
        if o["tie"] == "ring":
            c_, x_, y_, n_ = w.ring(side); f_, b_ = (side + unit(q_ - side) * .0085 for q_ in (a, z)); w.cord(taut(F, [a, (a + f_) / 2, f_], 60, CORD * .7)); w.cord(taut(F, [z, (z + b_) / 2, b_], 60, CORD * .7))
        else: w.cord(taut(F, [a, side], 70, CORD * .7)); w.cord(taut(F, [z, side], 70, CORD * .7)); w.bow(side, 1., 0., 3 + i)

def edge_of(G, col, n):
    """Along an edge of the grid: towards its inside, and out of the cloth. (Where the cloth spans a crease, the skin can't tell: the nearest place of it changes from one point to the next.)"""
    k = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1))[:, 2 if col == 0 else -3]; wide = np.linalg.norm(np.diff(G, axis=1), axis=2).sum(1); at = np.linspace(0, 1, n), np.linspace(0, 1, len(k)); return inside(G, col, n), unit(np.stack([np.interp(*at, unit(k)[:, j]) for j in range(3)], 1)), np.interp(*at, np.clip((wide - .020) / .015, 0, 1))

def inside(G, col, n):
    """From an edge of the grid towards its inside."""
    d = G[:, 4] - G[:, 0] if col == 0 else G[:, -5] - G[:, -1]; d[0], d[-1] = d[1], d[-2]; return unit(np.stack([np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(d)), d[:, k]) for k in range(3)], 1))

def girdle(w, y0, rise, up):
    """A string round the chest: level in front, a little higher at the back."""
    F = w.form; a = np.linspace(0, 2 * np.pi, 240, endpoint=False); lv = lambda c: y0 + rise * np.clip((c[:, 2] + .06) / .16, 0, 1); c = np.stack([np.sin(a) * .22, a * 0, -np.cos(a) * .22], 1); c[:, 1] = lv(c)
    k = abs(F.v[:, 1] - y0) < .02; k &= F.W[:, F.arms].sum(1) < .3; r = np.zeros(240); q = F.v[k]; qa = np.arctan2(q[:, 0], -q[:, 2]) % (2 * np.pi); qr = np.hypot(q[:, 0], q[:, 2])
    for i, x in enumerate(a): m = np.abs((qa - x + np.pi) % (2 * np.pi) - np.pi) < .09; r[i] = qr[m].max() + .004 if m.any() else .15
    c[:, 0], c[:, 2] = np.sin(a) * r, -np.cos(a) * r; return closed_taut(F, c, up, lv)

def closed_taut(F, c, up, lv, times=1100):
    """A closed string pulled tight. It keeps its height, except that it slips under what hangs over it: so it lies on the ribs, below the breast."""
    for i in range(times):
        q = c + .5 * ((np.roll(c, 1, 0) + np.roll(c, -1, 0)) / 2 - c); q[:, 1] += .06 * (lv(q) - q[:, 1]); d, n = F.sd(q); n[:, 1] = np.minimum(n[:, 1], 0); c = q + np.maximum(up - d, 0)[:, None] * unit(n)
    for _ in range(4): c = (np.roll(c, 1, 0) + 2 * c + np.roll(c, -1, 0)) / 4; d, n = F.sd(c); c += np.maximum(up - d, 0)[:, None] * n
    return c

def neck(w, a, s):
    """From the point of a cup over the shoulder to the nape, by the shortest way."""
    F = w.form; J = F.J; nk = J["NeckTwist01"]; y = nk[1]; nape = F.front(0., y + .022, True)[0]; nape = F.on(nape[None], CORD * .7)[0]
    over = F.on(np.array([[s * .064, y + .010, nk[2] - .010]]), CORD)[0]; far = F.on(np.array([[s * .040, y + .026, nk[2] + .042]]), CORD)[0]
    c = even(np.array([a, (a + over) / 2 + [0, .01, -.02], over, far, nape]), 150); c[1:-1] = F.on(c[1:-1], CORD * .7, 3); return taut(F, c, 150, CORD * .7, 700), nape

def cups(w, o, more=0.):
    F = w.form; b = F.bust; J = F.J; y0 = b[1] - o.get("under", .058); band = girdle(w, y0, -.004, CLOTH); ang = np.arctan2(band[:, 0], -band[:, 2]); apex = []
    for s in (-1, 1):
        bx = abs(b[0]); top = F.front(s * (bx * .80 + .008), b[1] + o["tall"] + more)[0]; k = np.where(np.sign(band[:, 0]) == s)[0]; k = k[np.argsort(np.abs(ang[k]))]; B_ = band[k][:75]; xs = np.cumsum(np.r_[0, np.linalg.norm(np.diff(B_, axis=0), axis=1)]) + abs(B_[0, 0])
        r_in, r_out = .054 + more, .056 + more; c = b * [-s, 1, 1]; lo = np.interp(max(o["gap"], bx - r_in * .90 - .003), np.maximum.accumulate(np.abs(B_[:, 0])), xs)
        P = [F.walk(c, [s * np.cos(q) * .8, np.sin(q), np.cos(q) * .6], r_, CLOTH) for q, r_ in ((-.22, r_out * 1.08), (.38, r_out * 1.02), (.92, r_out * 1.18))]
        hi = min(lo + bx - o["gap"] + o["wide"] + more + .012, np.interp(abs(np.arctan2(P[0][0], -P[0][2])), np.maximum.accumulate(np.abs(np.arctan2(B_[:, 0], -B_[:, 2]))), xs) + .009)        # its corners are right under its sides
        K = 24; at = np.linspace(lo, hi, 2 * K + 1); base = np.stack([np.interp(at, xs, B_[:, j]) for j in range(3)], 1)
        side = lambda sg, r, dy: F.front(c[0] + sg * r, c[1] + dy)[0]
        full = o.get("span", 0) >= .015; inner = through(F, [base[0], *([side(-s, r_in * .84, -.040)] if full else []), side(-s, r_in * .90, -.016), side(-s, r_in * .86, .018), side(-s, r_in * .52, .062), top - [s * .0045, 0, 0]], 90, CLOTH, 160, .03, o.get("span", .004))
        outer = through(F, [base[-1], *([F.walk(c, [s * np.cos(-.72) * .8, np.sin(-.72), np.cos(-.72) * .6], r_out * 1.06, CLOTH)] if full else []), *P, top + [s * .0045, 0, 0]], 90, CLOTH, 160, .03, o.get("span", .004))
        T = 84; a_, z_ = even(inner, T), even(outer, T); m = (a_ + z_) / 2; q = F.on(m, CLOTH + .002); G = between(a_, z_, q, K); G[0] = base; tip = np.linspace(0, 1, 2 * K + 1)[:, None]; G[-1] = a_[-1] * (1 - tip) + z_[-1] * tip
        fixed = np.zeros(G.shape[:2], bool); fixed[[0, -1]] = True; fixed[:, [0, -1]] = True; d, nn = F.sd(G.reshape(-1, 3)); G += (np.maximum(CLOTH + .001 - d, 0)[:, None] * nn).reshape(G.shape) * ~fixed[..., None]; G = stretch(F, G, fixed, CLOTH, 700)
        t = np.linspace(0, 1, 2 * K + 1)[None]; r = np.linspace(0, 1, T)[:, None]; g = np.random.default_rng(5); amp = np.interp(t, np.linspace(0, 1, 9), g.uniform(.5, 1.2, 9)); wave = .00075 * amp * np.sin(t * 2 * np.pi * 12 + 1.2 * np.sin(t * 9)) * np.exp(-(r / .10) ** 1.4) * np.minimum(1, r * 40 + .3) * np.sin(np.pi * t) ** .3
        w.panel(G, wave)
        for col in (0, -1): w.hem(even(G[:, col], 120), *edge_of(G, col, 120))
        w.tunnel(even(G[0], 140))
        c_, nape = neck(w, G[-1].mean(0), s); w.cord(c_); apex.append(nape)
    lay = band.copy(); d, n = F.sd(lay); lay += n * (CORD * .7 - d)[:, None] * (d < CLOTH + .003)[:, None]; w.cord(np.roll(np.r_[lay, lay[:1]][:-1], 120, 0)); w.bow(lay[np.abs(np.abs(ang) - np.pi).argmin()], .95, 0., 11); w.bow(apex[0], .85, 0., 12)

def bandeau(w, o, more=0.):
    F = w.form; b = F.bust; lo, hi = b[1] - .054 - more, b[1] + o["tall"] + more; K = 70; a = np.linspace(-1, 1, 2 * K + 1); th = a * 1.56; T = 40; rows = []
    y0 = girdle(w, b[1] - .050, .004, CLOTH); y1 = girdle(w, b[1] + .030, -.02, CLOTH)
    for t in np.linspace(0, 1, T):
        taper = np.clip((np.abs(a) - .46) / .54, 0, 1); taper = taper ** 1.5 * (2.5 - 1.5 * taper); pin = np.exp(-(a / .10) ** 2); mid = (lo + hi) / 2; h0 = lo + (mid - .011 - lo) * taper; h1 = hi + (mid + .009 - hi) * taper; h0 = h0 + (b[1] - o["pinch"] - more - h0) * pin; h1 = h1 + (b[1] + o["pinch"] + more - h1) * pin; y = h0 * (1 - t) + h1 * t
        r0, r1 = (np.interp(th, np.unwrap(np.r_[np.arctan2(c[:, 0], -c[:, 2])[120:] - 0, np.arctan2(c[:, 0], -c[:, 2])[:120]]), np.r_[np.hypot(c[:, 0], c[:, 2])[120:], np.hypot(c[:, 0], c[:, 2])[:120]]) for c in (y0, y1)); r = r0 * (1 - t) + r1 * t; rows.append(np.stack([np.sin(th) * r, y, -np.cos(th) * r], 1))
    G = np.array(rows); fixed = np.zeros(G.shape[:2], bool); fixed[:, [0, -1]] = True
    for r in (0, -1): c = F.on(G[r], CLOTH, 6); G[r] = through(F, c[::7], 2 * K + 1, CLOTH, 40)
    for c in (0, -1): G[:, c] = F.on(np.linspace(G[0, c], G[-1, c], T), CLOTH)
    fixed[[0, -1]] = True; d, nn = F.sd(G.reshape(-1, 3)); G += (np.maximum(CLOTH + .001 - d, 0)[:, None] * nn).reshape(G.shape) * ~fixed[..., None]; G = stretch(F, G, fixed, CLOTH, 700)
    t = np.linspace(0, 1, T)[:, None]; wave = .0011 * (np.exp(-(a[None] / .16) ** 2) - np.exp(-(a[None] / .045) ** 2)) * np.sin(t * 2 * np.pi * 7 + 1.5 * np.abs(a[None]) * 6) * np.sin(np.pi * t) ** .5; w.panel(G, wave)
    for r in (0, -1): w.hem(even(G[r], 260), *edge_of(G.transpose(1, 0, 2), r, 260))
    for c in (0, -1): w.hem(even(G[:, c], 30), *edge_of(G, c, 30))
    # the loop that gathers it in the middle, and a string from there round the neck
    m = K; q = even(G[:, m], 24); _, n = F.sd(q); q = q + n * .0016; a_ = np.linspace(0, 2 * np.pi, 14, endpoint=False); w.sweep(np.r_[q[:1] - n[:1] * .003, q, q[-1:] - n[-1:] * .003], np.stack([np.cos(a_) * .0062, np.sin(a_) * .0020], 1), np.r_[n[:1], n, n[-1:]], "trim")
    apex = [neck(w, F.on((G[-1, K + int(s * 1)] + [0, -.001, 0])[None], CORD)[0], s) for s in (-1, 1)]; [w.cord(c) for c, _ in apex]; w.bow(apex[0][1], .85, 0., 12)
    # closed at the back
    e, z = G[:, 0].mean(0), G[:, -1].mean(0); back = F.front(0., (e[1] + z[1]) / 2 + .004, True)[0]
    for q0 in (e, z): sgn = np.sign(q0[0]); ph = np.linspace(np.arctan2(q0[0], -q0[2]), sgn * np.pi, 14); rr = np.linspace(np.hypot(q0[0], q0[2]), abs(back[2]), 14) + .02; g = np.stack([np.sin(ph) * rr, np.linspace(q0[1], back[1], 14), -np.cos(ph) * rr], 1); g[0], g[-1] = q0, F.on(back[None], CORD * .7)[0]; w.cord(taut(F, g, 80, CORD * .7, 500))
    w.bow(F.on(back[None], CORD * .7)[0], .95, 0., 11)

def must(F, v, n):
    """What has to be covered, with room to spare: round the bust, and in front from below the waist edge to the crotch and under it (F.floor: the real one, between the thighs)."""
    x = abs(v[:, 0]); d = np.minimum(np.linalg.norm(v - F.bust, axis=1), np.linalg.norm(v - F.bust * [-1, 1, 1], axis=1)); y = v[:, 1]
    return (d < .045) | ((x < .022) & (y < F.hip - .03) & (y > F.floor + .012) & (v[:, 2] < .03) & (abs(n[:, 0]) < .8)) | ((x < .010) & (y > F.floor - .006) & (y <= F.floor + .012) & (v[:, 2] < .07) & (abs(n[:, 0]) < .8))

def cover(w, v, n, reach=.030):
    """How far inside the edge of the cloth over it each point of the skin is (minus: outside), and how far it stands out of that cloth."""
    out = np.full(len(v), -1.); high = np.full(len(v), -1.)
    for pv, pn, pd in w.panels:
        d, i = cKDTree(pv).query(v); q = v - pv[i]; h = (q * pn[i]).sum(1); side = np.sqrt(np.maximum(d ** 2 - h ** 2, 0)); ok = (d < reach) & ((n * pn[i]).sum(1) > -.2) & (h < .008); new = np.where(ok, pd[i] - side, -1.); high = np.where(ok & (new > out), h, high); out = np.maximum(out, new)
    return out, high

# ------------------------------------------------------------------ the whole of it
def suit(name, me, full):
    o = SUITS[name]; J = dict(zip(me.names, me.J)); F = Form(me, full, J); F.still = o.get("still", .6); F.arms = [i for i, n in enumerate(me.names) if "Upperarm" in n or "Forearm" in n or "Elbow" in n]
    d = np.minimum(np.linalg.norm(F.v - F.bust, axis=1), np.linalg.norm(F.v - F.bust * [-1, 1, 1], axis=1)); low = np.clip((F.hip - .02 - F.v[:, 1]) / .02, 0, 1) * np.clip((.045 - abs(F.v[:, 0])) / .015, 0, 1) * (F.v[:, 1] > F.floor - .02)
    top = np.clip((.051 - d) / .024, 0, 1); top = top * top * (3 - 2 * top); F.soften(np.maximum(top, low) * .5, 110, .0035 + .0055 * top)
    for attempt in range(12):                                    # let out until it covers her
        w = Work(F); more = attempt * .003; bottom(w, {**o, "more": more, "groin": o["groin"] + more, "low": o["low"] + more * .5}); (cups if o["top"] == "cups" else bandeau)(w, o, more)
        s = cover(w, F.raw, B.normals(F.raw, F.f))[0]; need = must(F, F.raw, B.normals(F.raw, F.f)); least = s[need].min()
        if least > .0060: break
        j = np.where(need)[0][s[need].argmin()]; print(f"   let out: {least * 1000:.1f} mm at {F.raw[j].round(3)}")
    else: raise SystemExit(f"{name}: the suit doesn't cover her ({least:.3f} m), nothing written")
    # ---- the skin
    lines = np.concatenate(w.edges); ctree = cKDTree(np.concatenate(w.cords)); etree = cKDTree(lines); use = full; v, f, W, inv, off = weld(use)
    # corners keep their own picture coordinates: refine works on places, so each corner carries its uv along
    n = np.zeros_like(v); cn = np.concatenate([p["n"] for p in use]); np.add.at(n, inv, cn); n = unit(n)
    allv = np.concatenate([p["v"] for p in use]); alln = n[inv]; allf = np.concatenate([p["f"] + k for p, k in zip(use, off)]); uv = np.concatenate([p["uv"] for p in use]); aW = np.concatenate([p["W"] for p in use]); part = np.concatenate([np.full(len(p["v"]), i, float) for i, p in enumerate(use)])[:, None]; allv = v[inv]
    body = (allv[:, 1] < J["NeckTwist01"][1] - .035); near = lambda q: np.minimum(ctree.query(q)[0], etree.query(q)[0])
    def split(lim, only):
        def g(a, b):
            m = (a + b) / 2; long = np.linalg.norm(a - b, axis=1) > lim; long &= (np.maximum(a[:, 1], b[:, 1]) < J["NeckTwist01"][1] - .03) & (np.minimum(a[:, 1], b[:, 1]) > .12)
            return long & (np.minimum(near(m), np.minimum(near(a), near(b))) < only) if only else long
        return g
    for lim, only in ((.0140, 0), (.0080, .024), (.0048, .014), (.0028, .0095)):
        for _ in range(4):
            was = len(allv); allv, alln, allf, uv, aW, part = refine(allv, alln, allf, split(lim, only), uv, aW, part)
            if len(allv) - was < 50: break
    # near the suit it is exactly the form the cloth was laid on: made finer in other steps, it would be a millimetre off where it is most round, and show as a sawtooth on the hem
    k = np.where(near(allv) < .024)[0]; d, out = F.sd(allv[k]); ok = (abs(d) < .006) & ((out * alln[k]).sum(1) > .5); allv[k] -= (d * ok * np.clip((.024 - near(allv[k])) / .014, 0, 1))[:, None] * out
    part = part[:, 0].round().astype(int); s, high = cover(w, allv, alln); dc = ctree.query(allv)[0]; de = etree.query(allv)[0]; out = np.where(s > -.5, -s, de)
    bare = must(F, allv, alln) & (s < .0035)
    if bare.any(): print("   bare:", bare.sum(), allv[bare][:4].round(3).tolist(), s[bare][:4].round(4), "bust", F.bust.round(3)); raise SystemExit(f"{name}: skin left where it must be covered, nothing written")
    gone = (s + 1.5 * np.minimum(high + .003, 0))[allf].min(1) > .0085; under = np.zeros(len(allv)); near_ = np.unique(allf[gone]); under[near_] = np.maximum(F.sd(allv[near_])[0], 0); lining = B.compact(allv - alln * (.0055 + under[:, None]), allf[gone], alln, aW)
    # it gives way under the pull of hems and strings, and swells a little beside them
    e = np.where(s > 0, -s, de); push = -.0019 * np.exp(-((e + .0015) / .0032) ** 2) + .0006 * np.exp(-((e - .0066) / .0034) ** 2) - .0013 * np.exp(-(dc / .0026) ** 2) + .0006 * np.exp(-((dc - .0062) / .0030) ** 2) - np.maximum(.0022, high + .0026) * np.clip((s - .0005) / .0025, 0, 1)
    allv = allv + alln * push[:, None]; nn = B.normals(allv, allf); mix = np.clip(np.maximum(1 - np.minimum(de, dc) / .012, 0) * 2, 0, 1)[:, None]; alln = unit(alln * (1 - mix) + nn * mix)
    dark = np.exp(-np.maximum(np.minimum(np.maximum(e, 0), np.maximum(dc - CORD, 0)), 0) / .0022)[:, None]; col = 1 - dark * [.34, .44, .47]
    left = []
    for i, p in enumerate(use):
        k = (part[allf[:, 0]] == i) & ~gone; left.append(B.compact(allv, allf[k], alln, uv, aW, col) if k.any() else (allv[:0], allf[:0], alln[:0], uv[:0], aW[:0], col[:0]))
    left = [(*q[:4], F.steady(q[0], q[4], me.names), q[5]) if len(q[0]) else q for q in left]; w.out = [(*q[:4], F.steady(q[0], q[4], me.names), q[5]) for q in w.out]
    lv, lf, ln, lw = lining; lw = F.steady(lv, lw, me.names); w.out.append((lv, ln, np.zeros((len(lv), 2)), lf, lw, "lining"))
    print(f"   {name}: {sum(len(q[3]) for q in w.out)} triangles of cloth, {sum(len(q[1]) for q in left)} of skin; covers with {least * 1000:.1f} mm to spare, floor {F.hip - F.floor:.3f} below the hip")
    T = tuck(me, F, [(q[0], q[4], q[1]) for q in left] + [(q[0], q[4], q[3]) for q in w.out]); return w.out, left, T[len(left):], T[:len(left)]

TUCKS = ["tuck", "tuckL", "tuckR"]
def tuck(me, F, pieces):
    """What TUCKS add to every point (and normal): blend shapes for drawn-up knees, both or only one. Bones alone leave the panel between the legs hanging below the thighs then; a real
    body folds there, and the panel goes in between them. So it is pushed in, in the pose itself (`hug-knees`, `lean-hands`), until no raised thigh shows any of it from the side. Skin,
    cloth and lining go together (one field for all of them). woman.gd turns them on by how far each thigh is raised."""
    from PIL import Image, ImageDraw; from scipy.ndimage import binary_closing, distance_transform_edt, gaussian_filter
    v = np.concatenate([q[0] for q in pieces]); W = drape.four(np.concatenate([q[1] for q in pieces])); off = np.cumsum([0] + [len(q[0]) for q in pieces]); f = np.concatenate([q[2] + o for q, o in zip(pieces, off)])
    ramp = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1)); y = v[:, 1] - F.floor; x = abs(v[:, 0])
    zone = (1 - ramp(x, .026, .056)) * (1 - ramp(y, .022, .062)) * ramp(y, -.050, -.020) * (1 - ramp(abs(v[:, 2]), .060, .105)); k = np.where(zone > 0)[0]
    f = f[((y > -.34) & (y < .16))[f].all(1)]; near, i = cKDTree(v[k]).query(v[k], k=min(60, len(k)), distance_upper_bound=.012); ok = np.isfinite(near); i = np.where(ok, i, 0); g = np.where(ok, np.exp(-(near / .006) ** 2), 0); g /= g.sum(1, keepdims=True); most = lambda e: np.quantile(e[zone[k] > .9], .995)
    def field(A, sides, name):
        p = drape.bend(A, W, v); add = np.zeros((len(k), 3)); maps = []
        for s in sides:                                     # a thigh from the side, 1 mm a point: how far a place is outside of its outline, and the way in
            q = p[:, [2, 1]]; t = f[(v[f][:, :, 0] * s > .040).all(1)]; lo = q[t].min((0, 1)) - .06; im = Image.new("1", tuple(((q[t].max((0, 1)) + .06 - lo) / .001).astype(int))); d = ImageDraw.Draw(im); c = (q - lo) / .001
            for a in t: d.polygon([tuple(c[j]) for j in a], fill=1)
            im = binary_closing(np.asarray(im), iterations=3); e = gaussian_filter((distance_transform_edt(~im) - distance_transform_edt(im)) * .001, 3); maps.append((lo, e, np.stack(np.gradient(e, .001)[::-1], -1)))
        def outside(q):
            r = []
            for lo, e, way in maps: c = ((q[:, [2, 1]] - lo) / .001).astype(int); c = np.clip(c, 0, [e.shape[1] - 1, e.shape[0] - 1]); r.append((e[c[:, 1], c[:, 0]], way[c[:, 1], c[:, 0]]))
            return r
        worst = lambda q: most(np.max([r[0] for r in outside(q)], 0)); was = worst(p[k])
        for _ in range(40):
            r = outside(p[k] + add); step = sum(np.maximum(e + .004, 0)[:, None] * unit(w) for e, w in r) / len(r); add[:, 1:] -= .5 * (zone[k][:, None] * step)[:, ::-1]; add *= np.minimum(1, .030 / np.maximum(np.linalg.norm(add, axis=1), 1e-9))[:, None]; add = (add[i] * g[..., None]).sum(1) * .7 + add * .3
        M = np.linalg.inv(np.tensordot(W[k], A, 1)[:, :3, :3]); D = np.zeros_like(v); D[k] = np.einsum("nij,nj->ni", M, add); far = np.linalg.norm(D, axis=1)
        print(f"   {name}: {was * 1000:.0f} mm below the thigh before, {worst(p[k] + add) * 1000:.0f} now; moves at most {np.linalg.norm(add, axis=1).max() * 1000:.0f} mm, {far.max() * 1000:.0f} in the rest pose"); out = []
        for q, a, b in zip(pieces, off[:-1], off[1:]): m = B.normals(q[0] + D[a:b], q[2]) - B.normals(q[0], q[2]) if b > a else D[a:b]; out.append((D[a:b], m * (far[a:b, None] > 1e-6)))
        return out
    both, one = (drape.pose(me.J, me.names, me.par, c, {})(1) for c in ("hug-knees", "lean-hands"))
    ix = {n: i for i, n in enumerate(me.names)}; X = np.diag([-1., 1, 1, 1]); other = np.stack([X @ one[ix.get(("R" if n[0] == "L" else "L") + n[1:], i) if n[:2] in ("L_", "R_") else i] @ X for i, n in enumerate(me.names)])      # in the clip her right knee is up
    return list(zip(field(both, (-1, 1), "tuck"), field(other, (-1,), "tuckL"), field(one, (1,), "tuckR")))

class Reopen(Writer):
    """A finished GLB without its suit, open for writing."""
    def __init__(self, path):
        g = Glb(path); self.j = g.j; self._im = {}; j = self.j; gone = {i for i, n in enumerate(j["nodes"]) if n["name"].startswith(("swim_", "body_swim"))}
        if gone:
            assert min(gone) == len(j["nodes"]) - len(gone); ms = {j["nodes"][i]["mesh"] for i in gone}; assert min(ms) == len(j["meshes"]) - len(ms)
            j["nodes"] = j["nodes"][:min(gone)]; j["meshes"] = j["meshes"][:min(ms)]; j["nodes"][0]["children"] = [c for c in j["nodes"][0]["children"] if c not in gone]
        prims = [p for m in j["meshes"] for p in m["primitives"]]
        def keep(what, used, users):                    # only what is still used stays, wherever in the file it lies (her hair may be newer than the suit)
            used = sorted(used); at = {o: i for i, o in enumerate(used)}; j[what] = [j[what][i] for i in used]
            for d, k in users: d[k] = at[d[k]]
        keep("materials", {i for i, m in enumerate(j["materials"]) if not m["name"].startswith("swim_")}, [(p, "material") for p in prims])
        def tex(x):
            if isinstance(x, dict):
                for k, v in x.items():
                    if k.endswith("Texture"): yield v
                    else: yield from tex(v)
        t = [v for m in j["materials"] for v in tex(m)]; keep("textures", {v["index"] for v in t}, [(v, "index") for v in t])
        keep("images", {x["source"] for x in j["textures"]}, [(x, "source") for x in j["textures"]])
        u = [(p["attributes"], k) for p in prims for k in p["attributes"]] + [(p, "indices") for p in prims] + [(x, k) for p in prims for x in p.get("targets", []) for k in x] + [(s, "inverseBindMatrices") for s in j["skins"]]
        keep("accessors", {d[k] for d, k in u}, u); u = [(a, "bufferView") for a in j["accessors"] if "bufferView" in a] + [(x, "bufferView") for x in j["images"]] + [(a["sparse"][k], "bufferView") for a in j["accessors"] if "sparse" in a for k in ("indices", "values")]
        keep("bufferViews", {d[k] for d, k in u}, u); out = bytearray()
        for v in j["bufferViews"]:
            o = v.get("byteOffset", 0); out += b"\0" * (-len(out) % 4); v["byteOffset"], d = len(out), g.b[o:o + v["byteLength"]]; out += d
        self.b = out

def sewn(o):
    """Pictures for the hems (two rows of stitches) and the strings (a fine knitted cord). Across: round the section; along: 12 mm."""
    from PIL import Image
    def picture(c, height, deep, shade):
        n = 128; dx, dy = np.gradient(height, axis=1) * deep, np.gradient(height, axis=0) * deep; nm = np.stack([-dx, dy, np.ones_like(dx)], 2); nm /= np.linalg.norm(nm, axis=2, keepdims=True); return Image.fromarray(np.clip(np.array(c, float) * shade[..., None], 0, 255).astype("u1")), Image.fromarray(((nm * .5 + .5) * 255).astype("u1"))
    Y, X = np.mgrid[:128, :128] / 128; h = np.zeros((128, 128)); sh = np.ones((128, 128))
    for u in (.235, .335):
        across = (X - u) / .022; along = ((Y * 5) % 1 - .5) / .36; dash = np.exp(-across ** 4 - along ** 6); h += dash - .8 * np.exp(-(across / 2.4) ** 2); sh += .10 * dash - .13 * np.exp(-(across / 2.2) ** 2) * (1 - dash)
    knit = np.cos(2 * np.pi * (X * 8 + np.abs((Y * 10) % 1 - .5) * .9)); return picture(o["trim"], h + .10 * np.cos(2 * np.pi * X * 32), 1.6, sh), picture(o["cords"], knit * .5, 1.2, 1 + .07 * knit)

def dress(name):
    c = B.CAST[name]; print("== swim", name); me = B.source(name); full = B.full_body(me, B.Body(B.DONOR)); path = B.OUT / f"{name}.glb"
    prims, left, tp, tl = suit(name, me, full); W = Reopen(path); k = c["h"] / 1.70; o = SUITS[name]; mats = {m["name"]: i for i, m in enumerate(W.j["materials"])}
    col, nm = fabric(o); (hc, hn), (cc, cn) = sewn(o); lin = lambda q: [(x / 255) ** 2.2 for x in q] + [1]; white = [1, 1, 1, 1]
    cloth = lambda n, a, b, rough, size: W.material("swim_" + n, pbrMetallicRoughness={"baseColorFactor": white, "metallicFactor": 0., "roughnessFactor": rough, "baseColorTexture": W.tex(a, f"swim_{n}_c", size)}, normalTexture=W.tex(b, f"swim_{n}_n", size))
    M = {"cloth": cloth("cloth", col, nm, .74, 1024), "trim": cloth("trim", hc, hn, .72, 128), "cord": cloth("cord", cc, cn, .70, 128), "metal": W.material("swim_metal", pbrMetallicRoughness={"baseColorFactor": lin((226, 184, 112)), "metallicFactor": 1., "roughnessFactor": .24}),
         "lining": W.material("swim_lining", pbrMetallicRoughness={"baseColorFactor": lin([x * .8 for x in o["cloth"]]), "metallicFactor": 0., "roughnessFactor": .85}, doubleSided=True)}
    def add(nm_, prims_):
        by = {}; out = []
        for p in prims_: by.setdefault(p[5], []).append(p)
        for m, q in by.items():
            off = np.cumsum([0] + [len(p[0]) for p in q]); v, n, uv, w = [np.concatenate([p[i] for p in q]) for i in (0, 1, 2, 4)]; f = np.concatenate([p[3] + a for p, a in zip(q, off)])
            top = np.argsort(-w, 1)[:, :4]; tw = np.take_along_axis(w, top, 1); tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
            a = {"POSITION": W.acc(v * k, "VEC3", 5126, 34962, True), "NORMAL": W.acc(n, "VEC3", 5126, 34962), "TEXCOORD_0": W.acc(uv, "VEC2", 5126, 34962), "JOINTS_0": W.acc(top, "VEC4", 5123, 34962), "WEIGHTS_0": W.acc(tw, "VEC4", 5126, 34962)}
            if len(q[0]) > 7: a["COLOR_0"] = W.acc(np.concatenate([p[6] for p in q]), "VEC3", 5126, 34962)
            T = [[np.concatenate([p[-1][s_][i] for p in q]) for i in (0, 1)] for s_ in range(len(TUCKS))]; out.append({"attributes": a, "indices": W.acc(f.ravel(), "SCALAR", 5125, 34963), "material": m, "targets": [{"POSITION": W.acc(t[0] * k, "VEC3", 5126, 34962, True), "NORMAL": W.acc(t[1], "VEC3", 5126, 34962)} for t in T]})
        W.j["meshes"].append({"name": nm_, "primitives": out, "extras": {"targetNames": TUCKS}, "weights": [0.0] * len(TUCKS)}); W.j["nodes"].append({"name": nm_, "mesh": len(W.j["meshes"]) - 1, "skin": 0}); W.j["nodes"][0]["children"].append(len(W.j["nodes"]) - 1)
    skin = lambda m: mats["head"] if m == "Std_Skin_Head" else next(i for n, i in mats.items() if n.rstrip("0123456789") == m)
    add("body_swim", [(v, n, uv, f, w, skin(p["mat"]), col_, t) for p, (v, f, n, uv, w, col_), t in zip(full, left, tl) if len(f)]); add("swim_suit", [(*p[:5], M[p[5]], t) for p, t in zip(prims, tp)])
    W.save(path); thin(path); print("  ", round(path.stat().st_size / 1e6, 1), "MB")

if __name__ == "__main__":
    for n_ in sys.argv[1:] or SUITS: dress(n_)

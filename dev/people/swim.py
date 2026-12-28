"""Swimwear for the six women, cut out of each one's own body mesh and added to her finished GLB as the outfit "swim".

    python dev/people/swim.py [name ...]        (seconds; build.py calls it too)

A suit is a part of the body's surface, marked by lines drawn on it (leg, waist, neck, straps), cut cleanly along them, pushed out a few
millimetres and smoothed like stretched cloth: it bridges hollows and shows no detail of what is under it. The rule of build.py holds here
as well: the skin under a suit is taken out and an opaque lining put in its place, and a suit that doesn't cover what it must stops the
build. Nobody in this game can be undressed, not even by a bug.
Mesh names: body_swim (skin that is seen), swim_suit.
"""
import json, pathlib, struct, sys
import numpy as np
HERE = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(HERE))
import build as B
from glb import Glb, NC, CT, Writer

# cut: one (one-piece) or two; leg: how high it is cut at the hip (m above the hip joint); neck, back: the lowest point of the neckline, in m
# above the bust and above the waist; strap: (distance from the middle at the bust, at the shoulder, half its width); band, waist: two-pieces
# string: the bottom narrows to a string at the sides, `waist` is its middle, `rear` how much higher it is at the back; narrow: the front, 1.12 wide, lower is narrower; cheek: 1.9 full at the back, lower is less; tie: how high the band at the back is
# cups: triangle cups (half of the gap between them, width to the outside, height); vee: a neckline down to so much above the waist, and how fast it opens; bare: open sides at the waist (middle, half height, how wide the front stays)
SUITS = {
    "marisol": dict(cut="two", leg=.098, narrow=.74, string=True, cheek=.98, rear=.046, neck=.06, strap=(.080, .072, .0052), band=.052, tie=.007, cups=(.014, .070, .116), waist=-.020, edge=.0036, cloth=(236, 72, 74), trim=(28, 176, 178), look="rib"),
    "freya": dict(cut="two", leg=.088, narrow=.80, string=True, cheek=1.05, rear=.046, neck=.05, strap=(.080, .070, .0052), band=.052, tie=.008, cups=(.013, .070, .108), waist=-.018, edge=.0038, cloth=(24, 60, 128), trim=(244, 246, 248), look="rib"),
    "scarlett": dict(cut="two", leg=.102, narrow=.72, string=True, cheek=.95, rear=.046, neck=.050, strap=(.078, .056, .0052), band=.052, tie=.007, waist=-.021, edge=.0036, cloth=(20, 19, 23), trim=(214, 168, 82), look="plain", gold=True),
    "naomi": dict(cut="two", leg=.096, narrow=.76, string=True, cheek=1.0, rear=.046, neck=.06, strap=(.080, .068, .0052), band=.052, tie=.008, cups=(.012, .072, .118), waist=-.019, edge=.0036, cloth=(10, 104, 84), trim=(222, 176, 84), look="leaf", second=(238, 178, 92), gold=True),
    "isadora": dict(cut="two", leg=.100, narrow=.74, string=True, cheek=1.0, rear=.046, neck=.06, strap=(.082, .074, .0052), band=.052, tie=.007, cups=(.015, .059, .098), waist=-.020, edge=.0036, cloth=(246, 242, 234), trim=(214, 170, 88), look="rib", gold=True),
    "bianca": dict(cut="two", leg=.096, narrow=.76, string=True, cheek=1.0, rear=.046, neck=.06, strap=(.082, .070, .0052), band=.053, tie=.007, cups=(.012, .070, .112), waist=-.019, edge=.0036, cloth=(250, 192, 40), trim=(252, 250, 244), look="dots", second=(252, 250, 244)),
}
GAP = .0035            # cloth over skin

class Lines:
    """The outline of a suit on this body: f(points) > 0 inside, about in metres."""
    def __init__(self, o, body, J):
        b = next(p for p in body if p["mat"] == "Std_Skin_Body")["v"]; self.o = o; self.J = J
        mid = b[abs(b[:, 0]) < .02]; self.crotch = mid[:, 1].min()
        self.hip = J["L_Thigh"][1]; self.waist = J["Waist"][1]; self.arm = J["L_Upperarm"][1]
        q = b[(b[:, 1] > self.waist + .10) & (b[:, 1] < self.arm - .06) & (b[:, 0] < -.02)]; self.bust = q[q[:, 2].argmin()]
        s = b[abs(b[:, 1] - self.hip) < .03]; self.side = abs(s[:, 0]).max(); self.zmid = (s[:, 2].min() + s[:, 2].max()) / 2
    def __call__(self, v):
        o = self.o; x = abs(v[:, 0]); y = v[:, 1]; front = np.clip((self.zmid + .02 - v[:, 2]) / .05, 0, 1)
        # legs: a line from the crotch up to the hip, fuller at the back
        t = np.clip((x - .026) / (self.side - .026), 0, 1); top = self.hip + o["leg"]
        leg = (y - (self.crotch - .006 + (top - self.crotch) * (t ** o.get('narrow', 1.12) * front + t ** o.get('cheek', 1.9) * (1 - front)))) * .75
        gap = .033 - x; leg = .5 * (leg + gap + np.sqrt((leg - gap) ** 2 + .012 ** 2)); leg = np.minimum(leg, y - self.crotch + .012 - .014 * np.clip((x - .022) / .008, 0, 1))      # no islands on the inside of the thighs
        # above: neckline, armholes, straps
        by = self.bust[1]; s = np.sign(v[:, 0]) * o.get("shoulder", 0)
        up = np.clip((y - by) / (self.arm + .03 - by), 0, 1); sx, sh, sw = o["strap"]
        neck_f = by + o["neck"] + 4.5 * np.maximum(x - .02, 0) ** 2 + (v[:, 0] * o.get("shoulder", 0) * o.get("slope", .34) if "shoulder" in o else 0)
        base = by - o.get("band", 0); neck_b = base + o["tie"] if "tie" in o else self.waist + o["back"] + (2.2 * x ** 2 if o["cut"] == "one" else 0)
        chest = np.minimum((neck_f - y) * .9, 9) * front + (neck_b - y) * (1 - front)
        hole = np.interp(y, [self.arm - .135, self.arm - .10, self.arm - .05, self.arm], [.30, .150, sx + sw + .012, sx + sw])
        chest = np.minimum(chest, hole - x)
        if "vee" in o: low, wide = o["vee"]; chest = np.where(front > .5, np.minimum(chest, np.maximum(self.waist + low - y, x - wide * np.maximum(y - self.waist - low, 0)) * .95), chest)
        if "cups" in o:                                 # two triangles on a string
            gap_, out, high = o["cups"]; u = np.clip((y - base) / (high + o["band"]), 0, 1); bx = abs(self.bust[0])
            cup = np.minimum(np.minimum(x - gap_ - (sx - .004 - gap_) * u ** 1.5, bx + out + (sx + .004 - bx - out) * u ** 1.25 - x) * .85, y - base); cup = np.minimum(cup, base + o["tie"] + 1.3 * np.maximum(self.zmid - .005 - v[:, 2], 0) - y); chest = np.where(front > .5, np.minimum(cup, base + o["band"] + high - y), np.minimum(neck_b - y, hole - x))
            chest = np.maximum(chest, np.minimum(y - base, base + o["tie"] - y))
        tie = by - .076 if "bare" in o else neck_b       # with open sides the back has a string of its own, where the straps end
        if "bare" in o: chest = np.where(front > .5, chest, np.maximum(neck_b - y, np.minimum(y - tie, tie + .011 - y)))
        line = sx + (sh - sx) * up; strap = np.minimum(sw - abs(x - line), y - (by * front + tie * (1 - front)) + (.02 if "bare" not in o else .02 * front)); strap = np.minimum(strap, o.get("edge", .0065) - .0003)
        if "shoulder" in o: strap = np.where(s > 0, strap, -1)
        f = np.maximum(chest, strap)
        if o["cut"] == "two":
            top_ = np.minimum(f, y - (by - o["band"])); mid = o["waist"] + o.get("rear", .040) * (1 - front); line = self.hip + mid + ((top + .0135 - self.hip - mid) * (t ** 1.25 * front + t ** 1.0 * (1 - front)) if o.get("string") else .010 * (1 - front) + .12 * np.maximum(x - .05, 0))
            low = np.minimum(leg, line - y)
            return np.maximum(top_, low)
        if "bare" in o: at, tall, keep = o["bare"]; f = np.minimum(f, np.maximum(keep + .10 * ((y - self.waist - at) / tall) ** 4 - x, (abs(y - self.waist - at) - tall)) * .9)
        return np.minimum(f, leg)
    def must(self, v, n):
        """What has to be covered, with room to spare."""
        x = abs(v[:, 0]); d = np.minimum(np.linalg.norm(v - self.bust, axis=1), np.linalg.norm(v - self.bust * [-1, 1, 1], axis=1))
        return (d < .045) | ((x < .022) & (v[:, 1] < self.hip - .03) & (v[:, 1] > self.crotch - .004) & (abs(n[:, 0]) < .8))

def finer(v, f, *more):
    """Every triangle into four."""
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); u, i = np.unique(np.sort(e, 1), axis=0, return_inverse=True); i = i.ravel().reshape(3, -1) + len(v)
    f2 = np.concatenate([np.stack(q, 1) for q in ((f[:, 0], i[0], i[2]), (i[0], f[:, 1], i[1]), (i[2], i[1], f[:, 2]), (i[0], i[1], i[2]))])
    return (np.concatenate([v, v[u].mean(1)]), f2, *[np.concatenate([m, m[u].mean(1)]) for m in more])

def split(f, s, level, *arrays):
    """Cut the triangles where s crosses the level. Returns faces, s and the arrays with the new points."""
    s = list(s - level); A = [list(a) for a in arrays]; made = {}; out = []
    def mid(a, b):
        k = (min(a, b), max(a, b))
        if k not in made:
            a, b = k; t = s[a] / (s[a] - s[b]); made[k] = len(s)
            for l in A: l.append(l[a] * (1 - t) + l[b] * t)
            s.append(0.)
        return made[k]
    S = np.array(s); side = S > 0; cnt = side[f].sum(1); keep = f[(cnt == 0) | (cnt == 3)]
    for t in f[(cnt == 1) | (cnt == 2)]:
        q = side[t]; i = int(np.where(q == (q.sum() == 1))[0][0]); a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]; ab, ac = mid(a, b), mid(a, c)
        out += [(a, ab, ac), (ab, b, c), (ab, c, ac)]
    s = np.array(s); f = np.concatenate([keep, np.array(out, int).reshape(-1, 3)]); return f, s + level, *[np.array(a) for a in A]

def around(v, f):
    """For each point its neighbours, as a sparse mean."""
    from scipy.sparse import coo_matrix, diags
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); m = coo_matrix((np.ones(len(e)), e.T), (len(v), len(v))).tocsr(); m.data[:] = 1
    return diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m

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
    if o["look"] == "leaf":                              # palm leaves, drawn
        for i in range(26):
            x, y, a, l = r.uniform(0, n), r.uniform(0, n), r.uniform(0, 6.28), r.uniform(120, 220); col = [(28, 122, 92), (10, 66, 58), (44, 146, 104), sec, (232, 98, 74)][[0, 1, 2, 0, 1, 2, 3, 4][i % 8]]
            for qx in (-n, 0, n):
                for qy in (-n, 0, n):
                    for k in range(15):
                        t = k / 14; px, py = x + qx + np.cos(a) * l * t, y + qy + np.sin(a) * l * t; w = l * .42 * np.sin(np.pi * min(t + .12, 1)) + 4
                        for sd in (-1, 1):
                            b = a + sd * (1.05 - .5 * t); ex, ey = px + np.cos(b) * w, py + np.sin(b) * w; m = a + sd * .5
                            d.polygon([(px, py), (px + np.cos(m) * w * .5 - np.sin(b) * 5, py + np.sin(m) * w * .5 + np.cos(b) * 5), (ex, ey), (px + np.cos(b) * w * .45 + np.sin(b) * 6, py + np.sin(b) * w * .45 - np.cos(b) * 6)], fill=col)
    a = np.asarray(im).astype(float); Y, X = np.mgrid[:n, :n]
    rib = np.cos(X / n * 2 * np.pi * 85) if o["look"] == "rib" else .35 * np.cos(X / n * 2 * np.pi * 170) * np.cos(Y / n * 2 * np.pi * 170)
    a = a * (1 + .055 * rib[..., None]) + r.normal(0, 2.0, (n, n, 1)); dx = np.gradient(rib, axis=1) * (.9 if o["look"] == "rib" else .5); dy = np.gradient(rib, axis=0) * .5
    nm = np.stack([-dx, dy, np.ones_like(dx)], 2); nm /= np.linalg.norm(nm, axis=2, keepdims=True)
    return Image.fromarray(np.clip(a, 0, 255).astype("u1")), Image.fromarray(((nm * .5 + .5) * 255).astype("u1"))

def suit(name, me, full):
    """The parts: [(v, n, uv, f, W, material name)], and for each part of the skin what is left of it."""
    o = SUITS[name]; J = dict(zip(me.names, me.J)); L = Lines(o, full, J)
    use = [p for p in full if p["mat"] in ("Std_Skin_Body", "Std_Skin_Leg", "Std_Skin_Arm")]; h = me.part("Std_Skin_Head"); low = h["v"][:, 1] < J["NeckTwist01"][1] + .03
    hv, hf, hw = B.compact(h["v"], h["f"][low[h["f"]].all(1)], h["W"]); use.append(dict(v=hv, f=hf, W=hw)); off = np.cumsum([0] + [len(p["v"]) for p in use])
    v = np.concatenate([p["v"] for p in use]); f = np.concatenate([p["f"] + k for p, k in zip(use, off)]); W = np.concatenate([p["W"] for p in use])
    _, uq, inv = np.unique(np.round(v, 4), axis=0, return_index=True, return_inverse=True); v, W, f = v[uq], W[uq], inv.ravel()[f]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    lo, hi = L.crotch - .05, L.arm + .09; y = v[f][:, :, 1]; ok = (y.max(1) > lo) & (y.min(1) < hi) & (abs(v[f][:, :, 0]).max(1) < .26); v, f, W = B.compact(v, f[ok], W)
    hands = W[:, [i for i, n in enumerate(me.names) if "Forearm" in n or "Hand" in n]].sum(1) > .02; f = f[~hands[f].any(1)]
    for _ in range(2):
        v, f, W = finer(v, f, W)                            # finer, not rounder: it has to lie on the skin she keeps
    n = B.normals(v, f); m = around(v, f)
    for _ in range(3): n = n + m @ n; n /= np.linalg.norm(n, axis=1, keepdims=True); need = L.must(v, n); s = L(v)
    if s[need].min() < .006: raise SystemExit(f"{name}: the suit doesn't cover her ({s[need].min():.3f} m), nothing written")
    f, s, v, W, n = split(f, s, 0., v, W, n); n /= np.linalg.norm(n, axis=1, keepdims=True); trim = o.get("edge", .0065)
    f, s, v, W, n = split(f, s, trim, v, W, n); belt = np.full(len(v), -1.)
    if o.get("belt"):
        belt = .011 - abs(v[:, 1] - L.waist - .035); f, belt, s, v, W, n = split(f, belt, 0., s, v, W, n)
    if o["look"] == "stripe":
        belt = .010 - abs(abs(v[:, 0]) - .098 - .10 * np.maximum(L.waist + .06 - v[:, 1], 0) - .16 * np.maximum(v[:, 1] - L.waist - .06, 0)); f, belt, s, v, W, n = split(f, belt, 0., s, v, W, n)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    f = f[s[f].mean(1) > 0]; skin = v.copy(); sn = n.copy()
    from scipy.sparse.csgraph import connected_components
    from scipy.sparse import coo_matrix
    _, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(v), len(v))), False); big = np.bincount(lab[f[:, 0]]); f = f[big[lab[f[:, 0]]] > 30]      # no crumbs (a piece of strap or of the inner leg is none: the body's own parts don't quite meet there)
    # stretched cloth: smooth, but never into the skin
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, c = np.unique(e, axis=0, return_counts=True); rim = np.zeros(len(v), bool); rim[u[c == 1].ravel()] = True
    # each point only moves in and out along its own line, or the edges drawn on it would wander
    m = around(v, f); sm = sn.copy()
    for _ in range(12): sm = m @ sm; sm /= np.maximum(np.linalg.norm(sm, axis=1, keepdims=True), 1e-9)
    lift = np.where(rim, .0022, GAP); soft = skin.copy()
    for _ in range(90): soft = np.where(rim[:, None], soft, m @ soft)                 # what is under it doesn't show: over the bust the cloth lies on a smoothed form
    d = np.minimum(np.linalg.norm(skin - L.bust, axis=1), np.linalg.norm(skin - L.bust * [-1, 1, 1], axis=1)); lift = lift + (np.maximum(.0016, GAP + .004 - ((skin - soft) * sm).sum(1)) - lift) * np.clip((.075 - d) / .025, 0, 1) * ~rim; h = lift.copy()
    for it in range(320):
        w = skin + sm * h[:, None]; h = np.where(rim, h, np.clip(h + ((m @ w - w) * sm).sum(1) * .85, lift, .030))
    w = skin + sm * h[:, None]
    nn = B.normals(w, f)
    for _ in range(14): nn = np.where(rim[:, None], nn, m @ nn); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
    # the hem: a thin edge that turns in to the skin
    ed = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); key = {tuple(x) for x in u[c == 1]}; ed = np.array([x for x in ed if tuple(sorted(x)) in key]); a = np.unique(ed); ix = {k: len(w) + i for i, k in enumerate(a)}
    hem = np.array([[b_, a_, ix[a_]] for a_, b_ in ed] + [[b_, ix[a_], ix[b_]] for a_, b_ in ed])
    w = np.concatenate([w, skin[a] - sn[a] * .002]); nn = np.concatenate([nn, nn[a]]); W = np.concatenate([W, W[a]]); s = np.concatenate([s, s[a]]); belt = np.concatenate([belt, belt[a]]); base = np.concatenate([skin, skin[a]])
    F = np.concatenate([f, hem]); th = np.arctan2(base[:, 0], -(base[:, 2] - L.zmid)); uv = np.stack([th * .14 / .25, -base[:, 1] / .25], 1)
    over = (uv[F][:, :, 0].max(1) - uv[F][:, :, 0].min(1)) > 1.0                     # the seam at the back
    G = F.copy(); extra = []; at = len(w)
    for t in np.where(over)[0]:
        for k in range(3):
            if uv[F[t, k], 0] < 0: G[t, k] = at; at += 1; extra.append(F[t, k])
    if extra:
        x = np.array(extra); w, nn, W, s, belt = [np.concatenate([q, q[x]]) for q in (w, nn, W, s, belt)]; uv = np.concatenate([uv, uv[x] + [2 * np.pi * .14 / .25, 0]])
    border = s[G].mean(1) < trim; stripe = belt[G].mean(1) > 0; prims = []
    for sel, mat in ((~border & ~stripe, "cloth"), (border | stripe, "trim")):
        if sel.any(): v_, f_, n_, uv_, W_ = B.compact(w, G[sel], nn, uv, W); prims.append((v_, n_, uv_, f_, W_, mat))
    v_, f_, n_, W_ = B.compact(skin - sn * .006, f[s[f].min(1) > .010], sn, W[:len(skin)]); prims.append((v_, n_, np.zeros((len(v_), 2)), f_, W_, "lining"))
    left = []
    for p in full:
        v_, f_, n_, uv_, W_ = p["v"], p["f"], p["n"], p["uv"], p["W"]
        if p["mat"] in ("Std_Skin_Body", "Std_Skin_Leg"):      # cut a hair inside the edge of the suit, on the same fine lines
            s_ = L(v_); near = (s_[f_].min(1) < .03) & (s_[f_].max(1) > -.03); rest = f_[~near]; rest = rest[s_[rest].max(1) < .003]; f_ = f_[near]
            back = f_[s_[f_].max(1) < .002]; kv, kf, kn, ku, kW = B.compact(v_, back, n_, uv_, W_)       # behind the finer skin a copy of the coarse one, or hairline cracks show where they meet
            for _ in range(2): v_, f_, n_, uv_, W_ = finer(v_, f_, n_, uv_, W_)
            s_ = L(v_); f_, s_, v_, n_, uv_, W_ = split(f_, s_, .0045, v_, n_, uv_, W_); f_ = np.concatenate([rest, f_[s_[f_].mean(1) < .0045]]); n_ = n_ / np.maximum(np.linalg.norm(n_, axis=1, keepdims=True), 1e-9)
            v_, f_, n_, uv_, W_ = np.concatenate([v_, kv - kn * .0005]), np.concatenate([f_, kf + len(v_)]), np.concatenate([n_, kn]), np.concatenate([uv_, ku]), np.concatenate([W_, kW])
            if p["mat"] == "Std_Skin_Body" and L.must(v_, n_)[f_].all(1).any(): raise SystemExit(f"{name}: skin left under the suit, nothing written")
        left.append(B.compact(v_, f_, n_, uv_, W_))
    print(f"   {name}: suit {len(w)} points, bust {L.bust.round(3)}, crotch {L.crotch:.3f}, hip {L.hip:.3f}"); return prims, left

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
        keep("accessors", {d[k] for d, k in u}, u); u = [(a, "bufferView") for a in j["accessors"]] + [(x, "bufferView") for x in j["images"]] + [(a["sparse"][k], "bufferView") for a in j["accessors"] if "sparse" in a for k in ("indices", "values")]
        keep("bufferViews", {d[k] for d, k in u}, u); out = bytearray()
        for v in j["bufferViews"]:
            o = v.get("byteOffset", 0); out += b"\0" * (-len(out) % 4); v["byteOffset"], d = len(out), g.b[o:o + v["byteLength"]]; out += d
        self.b = out

def dress(name):
    c = B.CAST[name]; print("== swim", name); me = B.Body(B.SRC / f"chars/{c['src']}.glb"); full = B.full_body(me, B.Body(B.DONOR)); prims, left = suit(name, me, full)
    path = B.OUT / f"{name}.glb"; W = Reopen(path); k = c["h"] / 1.70; o = SUITS[name]; mats = {m["name"]: i for i, m in enumerate(W.j["materials"])}
    col, nm = fabric(o); lin = lambda q: [(x / 255) ** 2.2 for x in q] + [1]
    M = {"cloth": W.material("swim_cloth", pbrMetallicRoughness={"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0., "roughnessFactor": .72, "baseColorTexture": W.tex(col, "swim_c", 1024)}, normalTexture=W.tex(nm, "swim_n", 1024), doubleSided=True)}
    M["trim"] = W.material("swim_trim", pbrMetallicRoughness={"baseColorFactor": lin(o["trim"]), "metallicFactor": .75 if o.get("gold") else 0., "roughnessFactor": .34 if o.get("gold") else .5}, doubleSided=True)
    M["lining"] = W.material("swim_lining", pbrMetallicRoughness={"baseColorFactor": lin(o["cloth"]), "metallicFactor": 0., "roughnessFactor": .8}, doubleSided=True)
    def add(nm_, prims_):
        by = {}; out = []
        for p in prims_: by.setdefault(p[5], []).append(p)
        for m, q in by.items():
            off = np.cumsum([0] + [len(p[0]) for p in q]); v, n, uv, w = [np.concatenate([p[i] for p in q]) for i in (0, 1, 2, 4)]; f = np.concatenate([p[3] + a for p, a in zip(q, off)])
            top = np.argsort(-w, 1)[:, :4]; tw = np.take_along_axis(w, top, 1); tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
            out.append({"attributes": {"POSITION": W.acc(v * k, "VEC3", 5126, 34962, True), "NORMAL": W.acc(n, "VEC3", 5126, 34962), "TEXCOORD_0": W.acc(uv, "VEC2", 5126, 34962), "JOINTS_0": W.acc(top, "VEC4", 5123, 34962), "WEIGHTS_0": W.acc(tw, "VEC4", 5126, 34962)},
                        "indices": W.acc(f.ravel(), "SCALAR", 5125, 34963), "material": m})
        W.j["meshes"].append({"name": nm_, "primitives": out}); W.j["nodes"].append({"name": nm_, "mesh": len(W.j["meshes"]) - 1, "skin": 0}); W.j["nodes"][0]["children"].append(len(W.j["nodes"]) - 1)
    skin = lambda m: mats["head"] if m == "Std_Skin_Head" else next(i for n, i in mats.items() if n.rstrip("0123456789") == m)
    add("body_swim", [(v, n, uv, f, w, skin(p["mat"])) for p, (v, f, n, uv, w) in zip(full, left) if len(f)]); add("swim_suit", [(*p[:5], M[p[5]]) for p in prims])
    W.save(path); print("  ", round(path.stat().st_size / 1e6, 1), "MB")

if __name__ == "__main__":
    for n_ in sys.argv[1:] or SUITS: dress(n_)

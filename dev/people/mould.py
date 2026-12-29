"""Bianca's model: build.py, faces.py and swim.py call `apply()`, which turns the opened vera.glb into her. Alone (python dev/people/mould.py head.png) it writes the picture of her head to look at.
The laid-on face is kept in tools/sketchfab/chars/bianca_face.npz: delete that file after changing `wrap()`.

Nobody on Sketchfab with a free licence is an East Asian woman our skeleton and faces can move, so she is moulded out of two models:
 - the animatable head and body of vera.glb (Character Creator), whose points all our expressions, dresses and the bikini know,
 - the face of fl_tank.glb (florah): `wrap()` lays our head's points on it. Eyes and lips by curves drawn on both, the rest by the nearest place, everything smooth,
 - her hair is grown: `grow()` combs strips over her head from a parting.
Then her figure (`figure()`) and the colours (`paint()`): the other face's colours on our skin's own fine detail.
"""
import io, json, pathlib, struct, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt
from scipy.sparse import coo_matrix, diags, identity
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[1]; sys.path.insert(0, str(HERE))
import build as B
from glb import Glb
SRC = ROOT / "tools/sketchfab/chars"; unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)

# Curves on both faces, in points of a front picture 2100 wide (15 % of the model's height): eyes from the outer corner to the inner one, lips from left to right.
OURS = {"up1": [(735, 1178), (765, 1163), (800, 1152), (840, 1149), (875, 1155), (900, 1172), (925, 1197), (960, 1213)], "low1": [(735, 1178), (755, 1191), (780, 1203), (820, 1210), (870, 1210), (920, 1208), (960, 1213)],
        "up2": [(1425, 1180), (1390, 1163), (1350, 1150), (1320, 1148), (1290, 1153), (1265, 1172), (1235, 1197), (1200, 1212)], "low2": [(1425, 1180), (1400, 1195), (1370, 1207), (1330, 1211), (1280, 1210), (1235, 1210), (1200, 1212)],
        "line": [(905, 1670), (940, 1672), (1000, 1671), (1080, 1671), (1130, 1672), (1180, 1674), (1220, 1671), (1255, 1670)], "lip1": [(905, 1670), (945, 1648), (985, 1620), (1025, 1603), (1080, 1604), (1125, 1603), (1165, 1620), (1210, 1648), (1255, 1670)],
        "lip2": [(905, 1670), (940, 1708), (975, 1738), (1030, 1762), (1080, 1766), (1130, 1762), (1180, 1738), (1225, 1700), (1255, 1670)]}
THEIRS = {"up1": [(742, 1076), (765, 1067), (800, 1053), (845, 1047), (885, 1054), (915, 1068), (940, 1086), (957, 1108)], "low1": [(742, 1076), (760, 1095), (785, 1112), (815, 1126), (850, 1131), (890, 1130), (925, 1122), (957, 1108)],
          "up2": [(1440, 1072), (1412, 1060), (1380, 1049), (1340, 1044), (1300, 1049), (1265, 1063), (1240, 1081), (1222, 1105)], "low2": [(1440, 1072), (1410, 1097), (1375, 1118), (1335, 1134), (1295, 1134), (1255, 1124), (1222, 1105)],
          "line": [(900, 1565), (940, 1575), (1000, 1583), (1050, 1588), (1085, 1590), (1130, 1588), (1180, 1580), (1225, 1570), (1265, 1560)], "lip1": [(900, 1565), (950, 1545), (1000, 1525), (1040, 1515), (1080, 1520), (1120, 1515), (1165, 1530), (1220, 1548), (1265, 1560)],
          "lip2": [(900, 1565), (945, 1605), (990, 1640), (1040, 1668), (1090, 1675), (1140, 1668), (1190, 1640), (1230, 1600), (1265, 1560)]}
SPOTS = {"ala1": ((965, 1455), (964, 1375)), "ala2": ((1193, 1455), (1206, 1375)), "hole1": ((1020, 1478), (1020, 1400)), "hole2": ((1140, 1478), (1150, 1400)), "tip": ((1080, 1428), (1085, 1358)), "under": ((1080, 1500), (1085, 1447)),
         "root": ((1080, 1130), (1088, 1062)), "chin": ((1080, 1850), (1090, 1800)), "jaw": ((1080, 1935), (1090, 1880))}

class View:
    """A model seen from the front, as in the pictures the curves were drawn on. Everything as (right, up, towards you), 1 = one point of the picture."""
    def __init__(self, V, F, all_, to):
        self.to = to; q = all_ @ to.T; hi, H = q[:, 1].max(), np.ptp(q[:, 1]); top = q[:, 1] > hi - .1 * H; self.u = .15 * H / 2100; self.c = np.array([q[top, 0].mean(), hi - .075 * H, 0]); self.V, self.F = self.go(V), F
    def go(self, v): return (v @ self.to.T - self.c) / self.u + [1050, -1050, 0]
    def back(self, p): return ((p - [1050, -1050, 0]) * self.u + self.c) @ self.to
    def hit(self, xy):
        """The surface seen at these places."""
        a, b, c = (self.V[self.F[:, k]] for k in range(3)); out = []
        for x, y in np.asarray(xy, float):
            p = np.array([x, -y]); d = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1]); d = np.where(abs(d) < 1e-9, 1e-9, d)
            s = ((p[0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (p[1] - a[:, 1])) / d; t = ((b[:, 0] - a[:, 0]) * (p[1] - a[:, 1]) - (p[0] - a[:, 0]) * (b[:, 1] - a[:, 1])) / d
            ok = (s >= 0) & (t >= 0) & (s + t <= 1); z = np.where(ok, a[:, 2] + s * (b[:, 2] - a[:, 2]) + t * (c[:, 2] - a[:, 2]), -np.inf); out.append([x, -y, z.max()])
        return np.array(out)

def curve(p, n=60):
    p = np.array(p, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; t = np.linspace(0, s[-1], n); return np.stack([np.interp(t, s, p[:, k]) for k in (0, 1)], 1)

def similar(a, b):
    """Turn, size and shift that lay a on b."""
    ma, mb = a.mean(0), b.mean(0); U, D, Vt = np.linalg.svd((b - mb).T @ (a - ma)); E = np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))]); R = U @ E @ Vt; s = (D * np.diag(E)).sum() / ((a - ma) ** 2).sum(); return lambda p: (p - ma) @ R.T * s + mb, s

def wrap(me, share=1.):
    """Our head's points (Body's metres) on the other face."""
    h = me.part("Std_Skin_Head"); key = np.round(h["v"], 5); _, uq, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); v = h["v"][uq]; f = inv[h["f"]]; f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]; n = len(v)
    A = View(v, f, np.concatenate([r["v"] for r in me.parts]), np.array([[-1., 0, 0], [0, 1, 0], [0, 0, -1]]))
    g = Glb(SRC / "fl_tank.glb"); ps = list(g.meshes()); tv = np.concatenate([r["v"] for r in ps]); tf = np.concatenate([ps[0]["f"], ps[1]["f"] + len(ps[0]["v"])]); tuv = np.concatenate([r["uv"] for r in ps]); col = np.asarray(g.image(g.j["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]).convert("RGB")).astype(float) / 255
    T = View(tv, tf, tv, np.eye(3)); near = (T.V[:, 1] > -2300) & (T.V[:, 2] > np.quantile(T.V[T.V[:, 1] > -1900][:, 2], .02)); keep = near[T.F].all(1); T.F = T.F[keep]
    # which of our points are seen from the front, and on which curve they lie
    seen = np.zeros(n, bool); q = A.V; N = B.normals(v, f) @ A.to.T; cand = np.where((N[:, 2] > -.1) & (q[:, 1] > -2050))[0]; z = A.hit(q[cand] * [1, -1, 1] @ np.eye(3)[:, :2])[:, 2]; seen[cand] = q[cand, 2] > z - 12
    pin, to = [], []; big = lambda a: (curve(a),)
    for name, c in OURS.items():
        c, t = curve(c), curve(THEIRS[name]); d, i = cKDTree(c).query(q[:, :2] * [1, -1]); lim = 7 if name[0] == "u" or name[:3] == "low" else 9; k = np.where(seen & (d < lim) & (i > 5) & (i < 54))[0]
        for end in (0, 59): j = np.where(seen, np.linalg.norm(q[:, :2] * [1, -1] - c[end], axis=1), 1e9).argmin(); k = np.r_[k, j]; i[j] = end          # of the corners themselves only one point
        goal = t[i[k]] + (q[k, :2] * [1, -1] - c[i[k]]); pin.append(k); to.append(goal)
    for name, (a, b) in SPOTS.items():
        d = np.linalg.norm(q[:, :2] * [1, -1] - a, axis=1); d[~seen] = 1e9; k = d.argmin(); pin.append(np.array([k])); to.append((np.array(b, float) + q[k, :2] * [1, -1] - a)[None])
    pin, xy = np.concatenate(pin), np.concatenate(to); pin, j = np.unique(pin, return_index=True); xy = xy[j]; goal = T.hit(xy); ok = np.isfinite(goal[:, 2]); pin, goal = pin[ok], goal[ok]; print("  ", len(pin), "points on curves,", seen.sum(), "seen")
    skinny = seen.copy()                                      # points on the outside, seen from any side
    for ax, deg in ((1, 55), (1, -55), (1, 85), (1, -85), (0, 60)):
        a = np.radians(deg); c, s_ = np.cos(a), np.sin(a); R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]]) if ax else np.array([[1, 0, 0], [0, c, -s_], [0, s_, c]]); V0 = A.V; A.V = V0 @ R.T; k = np.where(~skinny & ((N @ R.T)[:, 2] > .15) & (V0[:, 1] > -2150) & (V0[:, 1] < -900))[0]; z = A.hit(A.V[k, :2] * [1, -1])[:, 2]; skinny[k[A.V[k, 2] > z - 12]] = True; A.V = V0
    S, size = similar(q[pin], goal); p = S(q); inside = None
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); M = coo_matrix((np.ones(len(e)), e.T), (n, n)).tocsr(); M.data[:] = 1; L = identity(n) - diags(1 / np.asarray(M.sum(1)).ravel()) @ M; LL = (L.T @ L).tocsr()
    # the surface we lay it on: without her hair
    a, b_, c_ = (T.V[T.F[:, k]] for k in range(3)); cen = (a + b_ + c_) / 3; tn = unit(np.cross(b_ - a, c_ - a)); m = tuv[T.F].mean(1) % 1; H_, W_ = col.shape[:2]; lum = col[(m[:, 1] * H_).astype(int) % H_, (m[:, 0] * W_).astype(int) % W_] @ [.3, .59, .11]
    eyes = (abs(cen[:, 1] + 1085) < 70) & (abs(abs(cen[:, 0] - 1088) - 240) < 170); brow = (abs(cen[:, 1] + 915) < 60) & (abs(abs(cen[:, 0] - 1088) - 270) < 190); skin = (lum > .47) | brow | (cen[:, 1] < -1350) & (abs(cen[:, 0] - 1088) < 300); skin &= ~eyes; dark = cKDTree(cen[(lum < .30) & ~eyes & ~brow & ((cen[:, 1] > -1350) | (abs(cen[:, 0] - 1088) > 330))]); skin &= dark.query(cen)[0] > 26
    cen, tn = cen[skin], tn[skin]; tree = cKDTree(cen); base = p.copy(); d0 = np.zeros((n, 3)); low = q[:, 1] < -2080; nq = q[:, 1]; far = p[:, 2] - p[seen, 2].max(); reg = (p[:, 1] < -640) & (p[:, 1] > -2020) & (far > -640) & (seen | skinny & (p[:, 1] < -1500))
    neck = np.clip((-1990 - q[:, 1]) / 160, 0, 1)
    for it, (stiff, reach) in enumerate([(900, 0), (300, 130), (120, 110), (40, 90), (14, 80), (6, 70), (3, 60), (1.5, 50), (1.5, 45), (1.5, 45)]):
        w = np.zeros(n); goalv = np.zeros((n, 3))
        if reach:
            cur = base + d0; cn = B.normals(cur, f); dist, i = tree.query(cur, k=12); al = (tn[i] * cn[:, None]).sum(2); i = i[np.arange(n), np.where(al > .55, dist, 1e9).argmin(1)]; off = ((cen[i] - cur) * tn[i]).sum(1); lat = np.linalg.norm(cen[i] - cur - off[:, None] * tn[i], axis=1); k = reg & (al.max(1) > .55) & (abs(off) < reach) & (lat < 26); goalv[k] = off[k, None] * tn[i[k]] + d0[k]; w[k] = 1.
        w[pin] = 6.; goalv[pin] = goal - base[pin]; out = (~reg) & ~np.isin(np.arange(n), pin); w = np.where(out, 1e-4, w); g_ = splu((stiff * LL + diags(w + 1e-6)).tocsc()); d0 = np.stack([g_.solve(w * goalv[:, k]) for k in range(3)], 1)
    # what is inside (mouth, eye sockets, nose) goes with the skin in front of it, or it would come through
    skinny = skinny | (q[:, 1] > -900) | (q[:, 1] < -2150) | (p[:, 2] - p[seen, 2].max() < -640); dd, i = cKDTree(q[skinny]).query(q, k=16); w = 1 / (dd + 4) ** 2; w /= w.sum(1, keepdims=True); d1 = (d0[skinny][i] * w[..., None]).sum(1); d0 = np.where(skinny[:, None], d0, d1); p = base + d0; print("   inside:", (~skinny).sum()); dist, i = tree.query(p[reg]); print(f"   size {size:.3f}; from the other face: median {np.median(dist):.0f}, 95 % {np.quantile(dist, .95):.0f} points")
    # back to our own frame: head where ours is
    back, s2 = similar(p[pin], q[pin]); r = back(p); x = q + (r - q) * share
    # both halves alike (the points mirror each other in the picture coordinates)
    uv = h["uv"][uq]; mv = v * [-1, 1, 1]; mir = inv[cKDTree(h["uv"]).query(np.c_[1 - uv[:, 0], uv[:, 1]])[1]]; dm = np.linalg.norm(v[mir] - mv, axis=1); print("   mirror: worst", (dm.max() * 1000).round(1), "mm"); y = A.back(x); good = dm < .006; ym = (y - v)[mir] * [-1, 1, 1]; y = np.where(good[:, None], v + (y - v + ym) / 2, y)
    y[:, 0] *= 1 + (np.interp(y[:, 1], [1.455, 1.478, 1.50, 1.53, 1.56, 1.60], [1, .885, .845, .885, .94, .99]) - 1) * np.clip((-y[:, 2] + .035) / .05, 0, 1)       # a finer face, from the cheekbones to the chin
    nose = np.exp(-((y[:, 1] - 1.553) / .012) ** 2 - (y[:, 0] / .022) ** 4) * (q[:, 2] > q[seen, 2].max() - 330); y[:, 0] *= 1 - .07 * nose
    t = np.clip((v[:, 1] - (me.J[me.names.index("NeckTwist01")][1] + .012)) / .055, 0, 1); t = (t * t * (3 - 2 * t))[:, None]; y = v + (y - v) * t
    rim = {k: np.array([], int) for k in OURS}
    for name in OURS: d, i = cKDTree(curve(OURS[name])).query(q[:, :2] * [1, -1]); rim[name] = np.where(seen & (d < 7) & (i > 5) & (i < 54))[0]
    return dict(rest=v, new=y, inv=inv, f=f, V=T.V, F=T.F, p=p, cen=cen, tn=tn, cuv=m[skin], skinny=skinny, seen=seen, uv=uv, **{"rim_" + k: x for k, x in rim.items()})

# ------------------------------------------------------------------ colours
TONE = np.array([221, 173, 145.]); LIPS = np.array([176, 88, 86.]); BROW = np.array([44, 32, 29.]); HAIR = np.array([33, 26, 24.])
def blur(x, w, s):
    """A blur that leaves out what the mask leaves out."""
    k = gaussian_filter(w, s); return np.stack([gaussian_filter(x[..., i] * w, s) for i in range(x.shape[2])], 2) / np.maximum(k, 1e-6)[..., None], k

def texels(uv, f, n, *vals):
    """Values of the corners at every point of an n x n picture, and which points are on the mesh."""
    out = [np.zeros((n, n, v.shape[1])) for v in vals]; on = np.zeros((n, n), bool); P = uv * n - .5
    for t in f:
        a, b, c = P[t]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int); x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, n - 1), min(y1, n - 1); d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if x1 < x0 or y1 < y0 or abs(d) < 1e-9: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); s = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d; q = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d; m = (s >= -.02) & (q >= -.02) & (s + q <= 1.02)
        for o, v in zip(out, vals): o[y0:y1 + 1, x0:x1 + 1][m] = (v[t[0]] + s[..., None] * (v[t[1]] - v[t[0]]) + q[..., None] * (v[t[2]] - v[t[0]]))[m]
        on[y0:y1 + 1, x0:x1 + 1] |= m
    return out, on

def picture(me, part):
    m = me.g.j["materials"][me.part(part)["matid"]]; return m["extensions"]["KHR_materials_pbrSpecularGlossiness"]["diffuseTexture"]

def paint(me, K, hairs):
    """Her head's picture: our skin's fine detail in the other face's colours; eyebrows hair by hair, a thin line at the lashes, lips, a dark scalp under her hair. Gives the change of colour for the body."""
    from PIL import ImageDraw; from scipy.interpolate import LinearNDInterpolator
    n = 2048; h = me.part("Std_Skin_Head"); inv = K["inv"]; own = np.asarray(me.g.image(picture(me, "Std_Skin_Head")).convert("RGB").resize((n, n), Image.LANCZOS)).astype(float)
    (P, Q), on = texels(h["uv"], h["f"], n, K["p"][inv], K["new"][inv]); g = Glb(SRC / "fl_tank.glb"); col = np.asarray(g.image(g.j["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]).convert("RGB")).astype(float)
    c = np.stack([map_coordinates(col[..., k], [K["cuv"][:, 1] * col.shape[0] - .5, K["cuv"][:, 0] * col.shape[1] - .5], order=1, mode="nearest") for k in range(3)], 1); tree = cKDTree(K["cen"])
    sel = on & (P[..., 1] < -560) & (P[..., 1] > -2150); d, i = tree.query(P[sel], k=8, distance_upper_bound=34); ok = np.isfinite(d); w = np.where(ok, 1 / (d + 3) ** 2, 0); got = np.zeros((n, n, 3)); got[sel] = (c[np.where(ok, i, 0)] * w[..., None]).sum(1) / np.maximum(w.sum(1), 1e-9)[:, None]; have = np.zeros((n, n)); have[sel] = ok[:, :4].all(1)
    X, Y = abs(P[..., 0] - 1088), -P[..., 1]; eye = (((X - 240) / 190) ** 2 + ((Y - 1090) / 78) ** 2) < 1; mouth = ((X / 215) ** 2 + ((Y - 1592) / 105) ** 2) < 1; brow = (X > 70) & (X < 500) & (Y > 850) & (Y < 985); hole = (X < 130) & (Y > 1370) & (Y < 1450); have *= ~(eye | mouth | brow | hole) & (P[..., 2] > 0) & ~((Y > 1690) & (P[..., 2] < 330))        # not the other one's hair and the shade under her jaw
    got = np.where(have[..., None] > 0, got, 0); a, b = have, have[:, ::-1]; got = (got * a[..., None] + got[:, ::-1] * b[..., None]) / np.maximum(a + b, 1)[..., None]; have = np.maximum(a, b)
    cheek = have.astype(bool) & (X > 170) & (X < 380) & (Y > 1250) & (Y < 1450); got *= TONE / np.median(got[cheek], 0); k0 = TONE / np.median(own[cheek], 0)
    # her old eyebrows go: the forehead's colour and grain in their place
    u, v = np.meshgrid(np.arange(n) / n, np.arange(n) / n); u = np.minimum(u, 1 - u); old = (u > .355) & (u < .492) & (v > .652) & (v < .702); soft = np.clip(gaussian_filter(old.astype(float), 5) * 1.6 - .3, 0, 1)[..., None]; fill, _ = blur(own, (on & ~(gaussian_filter(old.astype(float), 4) > .02) & ~eye).astype(float), 26); grain = own - blur(own, on.astype(float), 7)[0]; own = own * (1 - soft) + (fill + np.roll(grain, -150, 0) * .9) * soft
    base, k1 = blur(got, have, 15); mine, _ = blur(own, have, 15); far = np.clip(k1 * 2.2 - .5, 0, 1)[..., None]; far = gaussian_filter(far, (12, 12, 0)); ratio = base / np.maximum(mine, 1) * far + k0 * (1 - far); out = own * np.clip(ratio, .55, 1.7)
    out = out * np.clip(np.exp(-gaussian_filter((((X - 330) / 150) ** 2 + ((Y - 1330) / 120) ** 2) / 2, 3)), 0, 1)[..., None] * (np.array([1.03, .955, .955]) - 1) + out                # a little colour on the cheeks
    k = K["seen"] & (K["uv"][:, 1] > .38) & (K["p"][:, 2] > K["p"][K["seen"], 2].max() - 640); pic = LinearNDInterpolator(K["p"][k, :2] * [1, -1], K["uv"][k]); S = 3; at = lambda p: pic(np.asarray(p, float)) * n * S
    def layer(draw, soft_): im = Image.new("L", (n * S, n * S)); draw(ImageDraw.Draw(im)); return gaussian_filter(np.asarray(im.resize((n, n), Image.BOX)).astype(float) / 255, soft_)
    both = lambda m: np.maximum(m, m[:, ::-1])
    # eyebrows, on the right of the picture and mirrored
    r = np.random.default_rng(4); line = curve([(1178, 958), (1235, 940), (1300, 923), (1370, 912), (1430, 911), (1480, 920), (1522, 936)], 200); tan = unit(np.gradient(line, axis=0)); nor = np.stack([-tan[:, 1], tan[:, 0]], 1); thick = np.interp(np.linspace(0, 1, 200), [0, .12, .45, .7, 1], [9, 16, 15, 11, 3])
    def powder(d): e = np.r_[line - nor * thick[:, None] * .8, (line + nor * thick[:, None] * .8)[::-1]]; d.polygon([tuple(q) for q in at(e)], fill=255)
    def strokes(d):
        for _ in range(520):
            t = r.random() ** .9; j = int(t * 199); s = r.uniform(-1, 1); p = line[j] + nor[j] * s * thick[j]; lean = np.interp(t, [0, .15, .5, 1], [1.25, .75, .35, .12]) * (1 if s > -.2 else .3) + r.normal(0, .10); dr = tan[j] * np.cos(lean) - nor[j] * np.sin(lean); l = r.uniform(26, 44) * np.interp(t, [0, .5, 1], [.8, 1.1, .7]); q = np.array([p + dr * l * x + tan[j] * 7 * x * x for x in np.linspace(0, 1, 7)]); z = at(q)
            if np.isfinite(z).all(): d.line([tuple(a) for a in z], fill=int(r.uniform(120, 255) * min(1, .45 + t * 3.5)), width=int(r.integers(2, 5)))
    m = np.clip(.36 * both(layer(powder, 9)) + .82 * both(layer(strokes, .35)), 0, .93)[..., None]; out = out * (1 - m) + BROW * m
    up = curve(THEIRS["up2"][::-1], 80); wing = np.r_[up, [[1452, 1064], [1466, 1056]]]; w_ = np.r_[np.linspace(2, 9, 80), 6, 1]
    def liner(d): e = np.r_[wing + [0, 5], (wing - np.c_[w_ * 0, w_ + 4])[::-1]]; z = at(e); z = z[np.isfinite(z).all(1)]; d.polygon([tuple(q) for q in z], fill=255)
    m = .72 * both(layer(liner, 1.3))[..., None]; out = out * (1 - m) + np.array([46, 32, 32.]) * m; m = .22 * both(layer(liner, 9))[..., None]; out = out * (1 - m) + np.array([120, 76, 66.]) * m
    ring = np.r_[curve(THEIRS["lip1"], 60), curve(THEIRS["lip2"], 60)[::-1]]; ring[:, 0] = np.clip(ring[:, 0], 912, 1254)
    m = np.clip(both(layer(lambda d: d.polygon([tuple(q) for q in at(ring)], fill=255), 3.2)), 0, 1)[..., None]; l = own.mean(2, keepdims=True); lit = l / np.median(l[(m[..., 0] > .8)]); out = out * (1 - .82 * m) + LIPS * np.clip(lit, .35, 1.5) ** 1.15 * .82 * m
    # her scalp is dark where hair grows
    dd = np.full((n, n), 1.); s_ = on & (Q[..., 1] > 1.55); dd[s_] = cKDTree(hairs).query(Q[s_], distance_upper_bound=.05)[0]; m = np.clip((.0055 - np.minimum(dd, 1)) / .005, 0, 1) * np.maximum(np.clip((Q[..., 1] - 1.605) / .025, 0, 1), np.clip((Q[..., 2] - .008) / .015, 0, 1)); m = gaussian_filter(np.maximum(m, m[:, ::-1]), 9)[..., None] * .88; out = out * (1 - m) + HAIR * m
    out = np.where(on[..., None], out, blur(out, on.astype(float), 6)[0] + 0); return Image.fromarray(np.clip(np.where(on[..., None] | (gaussian_filter(on.astype(float), 6) > .02)[..., None], out, TONE), 0, 255).astype("u1")), k0

def grow(me, K, carried):
    """Her hair: long, straight, parted a little beside the middle. Strips start on the scalp of vera's hair, are combed from the parting over her head, fall by their weight and lie on her, layer over layer, behind her shoulders."""
    r = np.random.default_rng(11); ix = {n: i for i, n in enumerate(me.names)}; sc = me.part("Scalp_Transparency"); v = sc["v"] + carried(sc["v"]); al = np.asarray(me.g.image(picture(me, "Scalp_Transparency")).convert("RGBA"))[..., 3].astype(float) / 255
    pick, nn, _ = B.samples(v, sc["f"], B.normals(v, sc["f"]), sc["uv"], .0022); uv = B.samples(v, sc["f"], B.normals(v, sc["f"]), sc["uv"], .0022)[2]; h, w = al.shape; on = al[np.clip((uv[:, 1] % 1 * h).astype(int), 0, h - 1), np.clip((uv[:, 0] % 1 * w).astype(int), 0, w - 1)] > .55; pick = pick[on]
    head = me.part("Std_Skin_Head"); hv, hn = head["v"], B.normals(head["v"], head["f"]); front = pick[abs(pick[:, 0]) < .02][:, 2].min(); print(f"   scalp: {len(pick)} places, x {np.ptp(pick[:, 0]):.3f}, y {pick[:, 1].min():.3f}..{pick[:, 1].max():.3f}, hairline {front:.3f}")
    fr = np.clip((front + .030 - pick[:, 2]) / .025, 0, 1) * np.clip((pick[:, 1] - 1.615) / .03, 0, 1); pick = pick + fr[:, None] * [0, -.007, -.008]; di, i = cKDTree(hv).query(pick); pick = pick - hn[i] * (((pick - hv[i]) * hn[i]).sum(1) * (fr > 0))[:, None]; front = pick[abs(pick[:, 0]) < .02][:, 2].min()
    # evenly spread, a little closer along the parting and the hairline
    part = .010; crown = .035; lay = lambda p: np.where(p[:, 2] < crown, abs(p[:, 0] - part), np.hypot(p[:, 0] - part, p[:, 2] - crown)); order = r.permutation(len(pick)); roots = []; t_ = None
    for i in order:
        p = pick[i]; gap = .0062 if lay(p[None])[0] < .022 or p[2] < front + .018 else .0098
        if not roots or np.linalg.norm(np.array(roots) - p, axis=1).min() > gap: roots.append(p)
    x = np.array(roots); n = len(x); side = np.where(x[:, 0] > part, 1., -1.)
    ps = [me.part("Std_Skin_Head"), me.part("Std_Skin_Body"), me.part("Std_Skin_Arm")]; posed = []
    for ang in (0., .45, .85): t = {ix["L_Upperarm"]: B.rotz(ang), ix["R_Upperarm"]: B.rotz(-ang), ix["L_Clavicle"]: B.rotz(ang * .12), ix["R_Clavicle"]: B.rotz(-ang * .12)}; vs = [B.lbs(p["W"], p["v"], me.J, t, me.par) for p in ps]; body = np.concatenate(vs); bn = np.concatenate([B.normals(q, p["f"]) for q, p in zip(vs, ps)]); posed.append((body, bn, cKDTree(body)))
    high = np.clip((x[:, 1] - 1.50) / .20, 0, 1); lift = .0025 + .0090 * high + r.uniform(0, .0025, n); wisp = (x[:, 2] < front + .035) & (r.random(n) < .72); frame = x[:, 2] < front + .045; curt = (x[:, 2] < front + .022) & (abs(x[:, 0] - part) < .034) & (r.random(n) < .62); wisp &= ~curt
    end = np.where(frame, 1.30 + r.uniform(-.03, .03, n), 1.235 + .35 * np.abs(x[:, 0]) + r.normal(0, .014, n)); end = np.where(wisp, 1.425 + r.uniform(-.02, .04, n), end); end = np.where(curt, 1.50 + r.uniform(-.045, .02, n), end)
    away = np.stack([x[:, 0] - part, np.zeros(n), np.where(x[:, 2] < crown, 0, x[:, 2] - crown)], 1); away[:, 0] += side * .002; d = unit(away) + [0, .10, .32] * (x[:, 2:3] < crown + .02); d = np.where(curt[:, None], np.stack([side * .62, np.full(n, -.25), np.full(n, -.45)], 1), d); d = unit(d); x = np.where(curt[:, None], x, x - d * .014); DS = .0100; path = [x.copy()]; nor = []; live = np.ones(n, bool)
    top_ = pick[:, 1].max(); zc = (np.quantile(pick[:, 2], .995) + front) / 2; cen = np.array([0, top_ - .098, zc]); rad = np.array([np.quantile(abs(pick[:, 0]), .995) + .004, .098, (np.quantile(pick[:, 2], .995) - front) / 2 + .004])
    def skull(p, k):                                       # a smooth form over ears and temples, straight down below them
        q = p - cen; q = np.stack([q[:, 0], np.maximum(q[:, 1], 0), q[:, 2]], 1); g = np.linalg.norm(q / rad, axis=1); u = unit(q / rad ** 2); gap = (g - 1) * (q * u).sum(1) / np.maximum(g, 1e-6); on = np.clip((p[:, 1] - 1.515) / .04, 0, 1) * np.clip((p[:, 2] + .040) / .03, 0, 1); return p + u * (np.maximum(k - gap, 0) * on)[:, None]
    def clear(p, k):
        p = skull(p, k)
        best = None
        for body, bn, bt in posed:
            D_, i = bt.query(p, k=4); w_ = 1 / (D_ + .002) ** 2; w_ /= w_.sum(1, keepdims=True); m = unit((bn[i] * w_[..., None]).sum(1)); dep = (((p[:, None] - body[i]) * bn[i]).sum(2) * w_).sum(1); near = D_[:, 0] < .06; p = p + m * (np.maximum(k - dep, 0) * near)[:, None]; best = (m, dep, D_[:, 0]) if best is None else tuple(np.where((dep < best[1])[:, None] if q.ndim == 2 else dep < best[1], q, o) for q, o in zip((m, dep, D_[:, 0]), best))
        return p, best[0], best[2]
    for step in range(76):
        y = x[:, 1]; k = lift * np.clip(step / 2.5, .15, 1) + np.clip((1.50 - y) / .1, 0, 1) * .004; go = d + np.array([0, -1, 0]) * .245
        go[:, 2] += np.clip((-.022 - x[:, 2]) / .03, 0, 1) * np.clip((1.66 - y) / .05, 0, 1) * np.where(curt, .30, .55)          # off her face
        go[:, 0] += side * np.clip((.066 - abs(x[:, 0])) / .02, 0, 1) * np.clip(-x[:, 2] / .03, 0, 1) * np.clip((1.675 - y) / .05, 0, 1) * np.where(curt, .95, .5)
        low = np.clip((1.60 - y) / .05, 0, 1) * ~wisp * ~curt; go[:, 2] += low * np.clip((.095 - x[:, 2]) / .05, 0, 1) * .62; go[:, 0] -= side * low * np.clip((abs(x[:, 0]) - .055 - .35 * np.clip(x[:, 2] - .03, 0, .1)) / .03, 0, 1) * .34      # behind her shoulders
        go[:, 0] -= side * wisp * np.clip((1.585 - y) / .04, 0, 1) * np.clip((abs(x[:, 0]) - .078) / .02, 0, 1) * .30; go[:, 2] -= wisp * np.clip((1.52 - y) / .05, 0, 1) * np.clip((x[:, 2] + .045) / .03, 0, 1) * .4      # a few stay in front
        d = unit(go); nx = x + d * DS; nx, m, far = clear(nx, k); nx = np.where(live[:, None], nx, x); mv = nx - x; d = np.where(live[:, None], unit(mv), d); x = nx; path.append(x.copy()); nor.append(m); live &= x[:, 1] > end
    P_ = np.stack(path, 1); N_ = np.stack([nor[0]] + nor, 1); L = np.r_["1", np.zeros((n, 1)), np.linalg.norm(np.diff(P_, axis=1), axis=2).cumsum(1)]; m = 34; at = np.linspace(0, 1, m) ** 1.55; Q = np.zeros((n, m, 3)); M_ = Q.copy()
    for i in range(n):
        for c in range(3): Q[i, :, c] = np.interp(at * L[i, -1], L[i], P_[i, :, c]); M_[i, :, c] = np.interp(at * L[i, -1], L[i], N_[i, :, c])
    for _ in range(14): Q[:, 1:-1] = .5 * Q[:, 1:-1] + .25 * (Q[:, 2:] + Q[:, :-2]); M_[:, 1:-1] = .4 * M_[:, 1:-1] + .3 * (M_[:, 2:] + M_[:, :-2])
    ph = 9 * Q[:, :1, 0] + 14 * Q[:, :1, 2]; wave = np.sin(at[None] * 7.5 + ph + r.normal(0, .5, (n, 1))) * np.clip(at[None] * 1.6 - .5, 0, 1) * .0045; T = unit(np.gradient(Q, axis=1)); M_ = unit(M_ - T * (M_ * T).sum(2, keepdims=True)); S_ = np.cross(T, M_); Q = Q + S_ * wave[..., None]
    lk = np.repeat(np.maximum(lift, .003), m) + np.clip((1.50 - Q[..., 1].ravel()) / .1, 0, 1) * .004; q, _, _ = clear(Q.reshape(-1, 3), lk * np.tile(np.clip(at * 15, .15, 1), n)); Q = q.reshape(n, m, 3); half = r.uniform(.0062, .0098, n)[:, None] * np.interp(at, [0, .12, .6, 1], [.70, 1, 1, .62])[None]; half = np.where((wisp | curt)[:, None], half * .7, half)
    V = np.stack([Q - S_ * half[..., None] - M_ * .0014, Q, Q + S_ * half[..., None] - M_ * .0014], 2).reshape(-1, 3); u0 = r.uniform(0, .74, n); span = half.max(1) * 26; U = np.stack([np.broadcast_to(u0[:, None, None] + span[:, None, None] * np.array([0, .5, 1]), (n, m, 3)), np.broadcast_to(1 - at[None, :, None] * r.uniform(.93, 1., n)[:, None, None], (n, m, 3))], 3).reshape(-1, 2)
    e = np.arange(n * m * 3).reshape(n, m, 3); a, b, c, d_ = e[:, :-1, :-1], e[:, :-1, 1:], e[:, 1:, :-1], e[:, 1:, 1:]; F = np.concatenate([np.stack([a, c, b], 3).reshape(-1, 3), np.stack([b, c, d_], 3).reshape(-1, 3)]); nn = np.stack([unit(M_ - .45 * S_), M_, unit(M_ + .45 * S_)], 2).reshape(-1, 3)
    if (B.normals(V, F) * nn).sum(1).mean() < 0: F = F[:, ::-1]
    W = np.zeros((len(V), len(me.names))); t = np.clip((V[:, 1] - 1.33) / .13, 0, 1); t = t * t * (3 - 2 * t); u = np.clip((1.40 - V[:, 1]) / .10, 0, 1); W[:, ix["Head"]] = t; W[:, ix["NeckTwist01"]] = (1 - t) * (1 - u); W[:, ix["Spine02"]] = (1 - t) * u
    print(f"   hair: {n} strips, {len(V)} points, down to {V[:, 1].min():.2f}"); return [{**sc, "name": "Hair_Transparency", "mat": "Hair_Transparency", "v": V, "n": nn, "uv": U, "f": F, "W": W}], pick

def strands():
    """The picture on the strips: fine strands, each ending where it likes. Roots are at the bottom, tips at the top."""
    r = np.random.default_rng(3); n = 1024; wide = lambda s, t: (lambda g: g / g.std())(gaussian_filter(r.normal(0, 1, (n, n)), (t, s), mode="wrap")); l = np.clip(1 + .20 * wide(1.0, 90) + .16 * wide(5, 140) + .10 * wide(.6, 30), .35, 1.8)
    line = lambda s: (lambda g: g / g.std())(gaussian_filter(r.normal(0, 1, n), s, mode="wrap")); tip = np.clip(.15 + .055 * line(9) + .050 * line(2.5) + .045 * line(.7), .015, .33); y = (np.arange(n)[:, None] + .5) / n; a = np.clip((y - tip) / .035, 0, 1); thin = np.clip((y - tip) / .30, 0, 1); a = a * np.clip(.62 + .38 * thin + .30 * wide(.8, 200) * (1 - .75 * thin), 0, 1); a[:6] = 0; root = np.clip(.992 - np.abs(.012 * line(6) + .030 * line(1.1)), .90, .995); a = a * np.clip((root - y) / .022, 0, 1)
    return Image.fromarray(np.dstack([np.clip(HAIR * (l * (1.12 - .12 * thin))[..., None], 0, 255), a * 255]).astype("u1"), "RGBA")

def figure(p, J):
    """Her own figure: slimmer hips, seat and thighs, a narrower waist. Only the form changes, no joint moves."""
    v = p.copy(); y = v[:, 1]; bell = lambda m, lo, hi: np.where(y < m, np.exp(-((y - m) / lo) ** 2), np.exp(-((y - m) / hi) ** 2)); arm = np.clip((abs(v[:, 0]) - .20) / .02, 0, 1)
    v[:, 0] *= 1 - (.075 * bell(.90, .10, .07) + .035 * bell(1.08, .05, .07)) * (1 - arm); back = np.clip((v[:, 2] - .01) / .04, 0, 1); v[:, 2] -= (v[:, 2] - .01) * back * .17 * bell(.90, .07, .07) * (1 - arm)
    for s in "LR":                                          # the thighs, round their bones
        a, b = J[s + "_Thigh"], J[s + "_Calf"]; t = np.clip((a[1] - y) / (a[1] - b[1]), 0, 1)[:, None]; c = a + (b - a) * t; k = (np.sign(v[:, 0]) == np.sign(a[0])) * np.exp(-((y - .74) / .13) ** 2) * .055; v[:, [0, 2]] -= (v - c)[:, [0, 2]] * k[:, None]
    return v

def apply(me):
    """Turns the opened vera.glb into her, before build.py, faces.py and swim.py use it."""
    keep = ROOT / "tools/sketchfab/chars/bianca_face.npz"
    if not keep.exists() or keep.stat().st_mtime < pathlib.Path(__file__).stat().st_mtime and "--again" in sys.argv: np.savez(keep, **wrap(me))
    K = dict(np.load(keep)); add = K["new"] - K["rest"]; h = me.part("Std_Skin_Head"); tree = cKDTree(K["rest"][K["skinny"]]); da = add[K["skinny"]]
    def carried(p, k=8): d, i = tree.query(p, k=k); w = 1 / (d + .001) ** 2; return (da[i] * (w / w.sum(1, keepdims=True))[..., None]).sum(1)
    h["v"] = K["new"][K["inv"]]; n0 = B.normals(h["v"], h["f"]); h["n"] = n0; me.lids = {}
    for m in ("Std_Eyelash", "Std_Tearline_R", "Std_Tearline_L", "Std_Eye_Occlusion_R", "Std_Eye_Occlusion_L"):
        r = me.part(m); r["v"] = r["v"] + carried(r["v"])
    inner = np.abs(K["rest"][:, 0]) < .03; inner &= ~K["skinny"] & (K["rest"][:, 1] < 1.56) & (K["rest"][:, 1] > 1.50); shift = add[inner].mean(0) * [0, 1, 1]
    for m in ("Std_Upper_Teeth", "Std_Lower_Teeth", "Std_Tongue"): r = me.part(m); r["v"] = r["v"] + shift + [0, 0, .0015]
    for i, nm in enumerate(me.names):
        if nm in ("JawRoot", "UpperJaw", "Teeth01", "Teeth02") or nm.startswith("Tongue"): pass
    balls = []
    for sd, c, sg in (("R", "1", 1), ("L", "2", -1)):
        rim = np.concatenate([K["rim_up" + c], K["rim_low" + c]]); e = me.part("Std_Eye_" + sd); cen = (e["v"].min(0) + e["v"].max(0)) / 2; R_ = np.ptp(e["v"][:, 0]) / 2; a, b = K["rest"][rim], K["new"][rim]; t = b.mean(0) - a.mean(0)
        gap = lambda p, c_: np.linalg.norm(p - c_, axis=1) - R_; t[2] += np.quantile(gap(a, cen), .1) - np.quantile(gap(b, cen + t), .1); print(f"   eye {sd}: moved {(t * 1000).round(1)} mm, lids {np.quantile(gap(b, cen + t), [0, .1, .5, 1]).round(4) * 1000} mm off it (before {np.quantile(gap(a, cen), [0, .1, .5, 1]).round(4) * 1000})")
        for m in ("Std_Eye_" + sd, "Std_Cornea_" + sd): me.part(m)["v"] = me.part(m)["v"] + t
        me.J[me.names.index(sd + "_Eye")] += t; balls.append((cen + t, R_)); o = lambda v: np.quantile(v[K["rim_up" + c]][:, 1], .8) - np.quantile(v[K["rim_low" + c]][:, 1], .2); me.lids[sg] = (a.mean(0), o(K["new"]) / o(K["rest"])); print(f"   lids open {o(K['rest']) * 1000:.1f} -> {o(K['new']) * 1000:.1f} mm")
    rest = K["rest"][K["inv"]]
    def moved(part, D):                                   # our lids have a longer way to go over her eyes
        p = rest if part == "Std_Skin_Head" else me.lash
        for sg, (c, k) in me.lids.items(): w = np.clip(1.6 - np.linalg.norm((p - c) * [1, 1.15, .6], axis=1) / .021, 0, 1); D = D * (1 + (k - 1) * w * (3 * w - 2 * w * w) / np.maximum(w, 1e-9) * w)[:, None]
        if part == "Std_Skin_Head":                       # and slide over the ball, not through it
            v0 = h["v"]
            for c, r in balls: a = v0 - c; g0 = np.linalg.norm(a, axis=1) - r; x = v0 + D - c; g1 = np.linalg.norm(x, axis=1) - r; far = np.linalg.norm(D, axis=1); on = (far > .0012) & (g0 > -.0004) & (g0 < .007) & (x[:, 2] < -.3 * r); lift = np.maximum(np.minimum(np.maximum(g0, .0004) + .0004, .0013) - g1, 0) * on; D = D + unit(x) * lift[:, None]
        return D
    l = me.part("Std_Eyelash"); me.lash = l["v"] - carried(l["v"]); me.moved = moved
    hair, scalp = grow(me, K, carried); pic, k0 = paint(me, K, scalp); me.pictures = {}
    put = lambda m, im: me.pictures.__setitem__(picture(me, m)["index"], im); put("Std_Skin_Head", pic)
    for m in B.SKIN[:3]: im = me.g.image(picture(me, m)).convert("RGB"); put(m, Image.fromarray(np.clip(np.asarray(im).astype(float) * k0, 0, 255).astype("u1")))
    for m in ("Std_Eye_L", "Std_Eye_R", "Std_Cornea_L", "Std_Cornea_R"):
        im = me.g.image(picture(me, m)).convert("RGB").resize((1024, 1024), Image.LANCZOS); x = np.asarray(im).astype(float); n = 1024; Y, X = np.mgrid[:n, :n] / n - .5; q = np.clip((.130 - np.hypot(X, Y)) / .010, 0, 1)[..., None]
        e = np.random.default_rng(6); R = np.hypot(X, Y) / .125; A = (np.arctan2(Y, X) / 2 / np.pi) % 1; ray = lambda k, s_: (lambda z: np.interp(A.ravel(), np.arange(k) / k, z / z.std(), period=1).reshape(A.shape))(gaussian_filter(e.normal(0, 1, k), s_, mode="wrap"))
        tone = 1 + .11 * ray(360, 1.2) + .07 * ray(90, 1.) ; brown = np.array([66, 40, 27.]) * (tone * np.interp(R, [.35, .55, .80, 1.0], [1.15, 1.05, .85, .42]))[..., None]; brown = brown * np.clip((R - .385) / .05, .06, 1)[..., None]; put(m, Image.fromarray(np.clip(x * (1 - q) + q * brown, 0, 255).astype("u1")))
    old = me.g.image; me.g.image = lambda t: me.pictures.get(t["index"], None) or old(t) if t else None
    me.pictures[picture(me, "Scalp_Transparency")["index"]] = strands()
    me.parts = [r for r in me.parts if "Hair" not in r["mat"] and "Scalp" not in r["mat"] and r["mat"] not in ("F_Black_Outfit_L", "Punk_Strap_Boots")] + hair
    for r in me.parts:
        if r["mat"] in B.SKIN: r["v"] = figure(r["v"], dict(zip(me.names, me.J)))
    return me

if __name__ == "__main__":
    me = apply(B.Body(SRC / "vera.glb")); me.pictures[picture(me, "Std_Skin_Head")["index"]].save(sys.argv[1])

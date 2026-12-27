"""Takes to the game's clips: does what dev/motion/clips.txt says and writes dev/motion/clips/<name>.npz (in git; the takes aren't).
Then `python dev/anim/bake.py` puts them into game/assets/anim/human.bin, instead of a clip of the same name.

    python dev/motion/make.py [name,name]

How a take is finished (the third column):
  walk side=7,tilt=18,...     a walk: one stride that repeats, the feet planted, hips and legs as in take.carry(); own: as generated
  loop | once [options]       on the spot; loop finds the longest stretch that closes well
     from=1.2 to=6.5          seconds of the take to use
     feet | feet=13           the feet stay where they stand; at most so many cm apart sideways, on average
     chin=8                   the head lowered by so many degrees (takes often look up)
     arms=12,8,18             upper arms and forearms so many degrees out on average, elbows bent so much (take.arms)
     hands=<pose>[:0.8]       the hands are led to where they are in that pose of dev/anim/poses.py, as seen from her hips (left=, right=: one of them)
     base=<pose>              the whole body rests on that pose: the take gives only the movement round it (for exact contacts)
     spine                    the spine's bend shared out evenly (lying on her stomach)
     move=1.0                 with base: how much of the movement
     quiet=hips,thigh:0.1     with base: these joints get only that part of it (what she lies on doesn't move)
Several takes (sun-back-h 003+001+002), with base: one after the other, so that it takes long until anything repeats.
     stay=handL,handR,footR   with base: these don't leave the place where the pose has them (on the sand, a rim, the keys)
"""
import json, sys
import numpy as np
import take as T, bodies
from take import I, N, P, CLIP, FPS
ONE = np.array([np.eye(3)] * len(N))
def smooth(v, k):
    w = np.hanning(2 * k + 3)[1:-1]; w /= w.sum(); e = np.concatenate([np.repeat(v[:1], k, 0), v, np.repeat(v[-1:], k, 0)]); return sum(e[i:i + len(v)] * x for i, x in enumerate(w))
def locals_(G): return np.stack([T.quat(G[:, j] if p < 0 else np.swapaxes(G[:, p], -1, -2) @ G[:, j]) for j, p in enumerate(P)], 1)
def even(q):
    for t in range(1, len(q)): q[t] = np.where((q[t] * q[t - 1]).sum(-1, keepdims=True) < 0, -q[t], q[t])
    return q

def feet(q, hip, again, apart=99.0):
    """A foot that stands doesn't creep: while it hardly moves it is held in one place, and turned one way."""
    G, X = T.fk(q, hip, CLIP, ONE, 1.0); goal = X[:, [I["footL"], I["footR"]]].copy(); G = G.copy(); flat = {}
    for s, S in enumerate("LR"):
        f = goal[:, s]; v = np.linalg.norm(np.gradient(smooth(f, 2), axis=0), axis=1) * FPS * 95; on = v < 9; edge = np.flatnonzero(np.diff(np.r_[0, on.astype(int), 0])); W = np.zeros_like(f); known = np.zeros(len(f), bool)
        if np.ptp(smooth(f, 2)[:, 1]) * 95 < 2.5:                # never lifted: one place for the whole clip, however slowly the take let it glide
            mid = np.median(f, 0); goal[:, s] = [mid[0], 0, mid[2]] + f * (0, 1, 0); m = G[:, I["foot" + S]]; m = T.mat(even(T.quat(m)).mean(0)); u, _, w = np.linalg.svd(m); flat[S] = u @ w; continue
        for a, b in zip(edge[::2], edge[1::2]):
            if b - a < 8: continue
            W[a:b] = np.median(f[a:b], 0) - f[a:b]; known[a:b] = True
        if known.any():
            t = np.arange(len(f)); W = np.stack([np.interp(t, t[known], W[known, i]) for i in range(3)], 1); W = smooth(W, 4); goal[:, s] += W
    gap = (goal[:, 1, 0] - goal[:, 0, 0]).mean() * 95; mid = goal[:, :, 0].mean(); goal[:, :, 0] = mid + (goal[:, :, 0] - mid) * min(1.0, apart / max(gap, 1e-6))
    q = T.legs(q, hip, CLIP, ONE, 1.0, goal)
    if flat:                    # the sole doesn't turn either
        G, _ = T.fk(q, hip, CLIP, ONE, 1.0); G = G.copy()
        for S, m in flat.items(): toe = np.swapaxes(G[:, I["foot" + S]], 1, 2) @ G[:, I["toe" + S]]; G[:, I["foot" + S]] = m; G[:, I["toe" + S]] = m @ toe
        q = even(locals_(G))
    if again: q[-1] = q[0]
    return q
def steady(v, k, again):
    """A direction for each frame, smoothed; the longer ones count more. `again`: round the loop."""
    w = np.hanning(2 * k + 3)[1:-1]; e = np.concatenate([v[-1 - k:-1], v, v[1:k + 1]]) if again else np.concatenate([np.repeat(v[:1], k, 0), v, np.repeat(v[-1:], k, 0)])
    return sum(e[i:i + len(v)] * x for i, x in enumerate(w / w.sum()))
LIMIT = {"hand": 7, "fore": 6, "arm": 5, "foot": 6, "toe": 7}       # degrees a frame (30 a second): faster than this is a snap, not a movement
def speed(q): return np.degrees(2 * np.arccos(np.clip(np.abs((q[1:] * q[:-1]).sum(-1)), 0, 1)))
def limit(): return np.array([LIMIT.get(n.rstrip("LR"), 6) for n in N], float)
def settle(q, again, ease=1.0):
    """Snaps are spread over more frames: only round them, and only in the joints that snap."""
    for _ in range(80):
        q = even(q); a = speed(q) / limit() / ease; bad = np.flatnonzero(a.max(0) > 1)
        if not len(bad): break
        for j in bad:
            m = np.r_[a[:, j] > .8, False].astype(float); m[1:] = np.maximum(m[1:], m[:-1]); s = q[:, j]
            if again and s[0] @ s[-1] < 0: break
            m = np.clip(steady(m[:, None], 6, again)[:, 0] * 3, 0, 1)[:, None]; v = steady(s, 3, again); v = s + (v - s) * m; q[:, j] = v / np.linalg.norm(v, axis=1, keepdims=True)
    if again: q[-1] = q[0]
    return q
def backbone(q):
    """The bend from hips to chest shared out evenly: when she lies on her stomach the model twists the parts of the spine against each other, and they flip."""
    R = T.mat(q[:, I["spine"]]) @ T.mat(q[:, I["mid"]]) @ T.mat(q[:, I["chest"]]); v = T.vec(R); q = q.copy()
    for n in ("spine", "mid", "chest"): q[:, I[n]] = T.quat(T.unvec(v / 3))
    return even(q)

def hinge(q, hip, least=2.0, front=0.0):
    """Knees bend only backwards and only in the plane of the kneecap: hips and ankles stay where they are, thigh and shin are laid anew between them.
    `front`: how far the kneecaps are turned to where her hips face, a little inwards (standing; knees that point out look masculine)."""
    G, X = T.fk(q, hip, CLIP, ONE, 1.0); G = G.copy()
    for S in "LR":
        A, B, C = (I[k + S] for k in ("thigh", "shin", "foot")); y1, y2 = CLIP[B] - CLIP[A], CLIP[C] - CLIP[B]; l1, l2 = np.linalg.norm(y1), np.linalg.norm(y2); a, c = X[:, A], X[:, C]
        u = c - a; far = np.linalg.norm(u, axis=1, keepdims=True); u = u / far; full = np.sqrt(l1 * l1 + l2 * l2 + 2 * l1 * l2 * np.cos(np.radians(least))); far = np.minimum(far, full)
        cap = G[:, A] @ np.array([0, 0, -1.0]); cap = cap - u * (cap * u).sum(1, keepdims=True); cap /= np.linalg.norm(cap, axis=1, keepdims=True)
        ahead = G[:, 0] @ np.array([np.sin(np.radians(5)) * (1 if S == "L" else -1), 0, -np.cos(np.radians(5))]); ahead = ahead - u * (ahead * u).sum(1, keepdims=True); ahead /= np.linalg.norm(ahead, axis=1, keepdims=True); knee = X[:, B] - a; knee = knee - u * (knee * u).sum(1, keepdims=True)
        size = np.linalg.norm(knee, axis=1, keepdims=True); w = np.clip(size / .10, 0, 1) * ((knee * cap).sum(1, keepdims=True) > .5 * size); pole = cap * (1 - w) + knee / np.maximum(size, 1e-6) * w; pole = pole / np.linalg.norm(pole, axis=1, keepdims=True) * (1 - front) + ahead * front; pole /= np.linalg.norm(pole, axis=1, keepdims=True)      # well bent: where the knee is; nearly straight: where the kneecap looks
        ca = np.clip((l1 * l1 + far * far - l2 * l2) / (2 * l1 * far), -1, 1); k = a + u * l1 * ca + pole * l1 * np.sqrt(1 - ca * ca); e = a + u * far; side = np.cross(u, pole)
        def lay(way, y):                                # the bone along `way`, turning about `side`
            y0 = T.unit(y); x0 = np.array([1.0, 0, 0]); x0 = T.unit(x0 - y0 * (x0 @ y0)); y1_ = T.unit(way); x1 = T.unit(side - y1_ * (side * y1_).sum(1, keepdims=True))
            return np.stack([x1, y1_, np.cross(x1, y1_)], -1) @ np.stack([x0, y0, np.cross(x0, y0)], -1).T
        G[:, A], G[:, B] = lay(k - a, y1), lay(e - k, y2)
    return even(locals_(G))

def reach(q, hip, S, goal, hand, w):
    """The wrist to `goal` (T,3), the hand turned to `hand` (T,3,3), by the part `w` (T,); the elbow stays on its side."""
    G, X = T.fk(q, hip, CLIP, ONE, 1.0); G = G.copy(); A, F, H = (I[k + S] for k in ("arm", "fore", "hand")); l1, l2 = np.linalg.norm(CLIP[F] - CLIP[A]), np.linalg.norm(CLIP[H] - CLIP[F])
    way = X[:, H] + (goal - X[:, H]) * w[:, None] - X[:, A]; far = np.linalg.norm(way, axis=1); way = way / far[:, None]; far = np.array([max(abs(l1 - l2) + .02, T.soft(x, l1 + l2)) for x in far])
    up = X[:, F] - X[:, A]; side = steady(up - way * (up * way).sum(1, keepdims=True), 10, np.allclose(goal[0], goal[-1], atol=.02))       # where the elbow points; nearly straight it would jump from side to side
    for t in range(len(q)):
        a, b, c, d, u = X[t, A], X[t, F], X[t, H], far[t], way[t]
        pole = side[t] - u * (side[t] @ u); pole /= max(1e-6, np.linalg.norm(pole)); ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d); k = a + u * l1 * ca + pole * l1 * np.sqrt(max(0, 1 - ca * ca)); e = a + u * d
        G[t, A] = T.between(b - a, k - a) @ G[t, A]; f = T.between(c - b, e - k) @ G[t, F]; old = G[t, H]
        G[t, H] = T.unvec(T.vec(hand[t] @ old.T) * w[t]) @ old; r = T.quat(G[t, H] @ (f @ np.linalg.inv(G[t, F]) @ old).T); r = -r if r[3] < 0 else r; u2 = (e - k) / np.linalg.norm(e - k)      # the forearm shares the twist
        G[t, F] = T.unvec(u2 * 2 * np.arctan2(r[:3] @ u2, r[3]) * .5) @ f
    return even(locals_(G))
def lead(q, hip, pose, sides, k, again):
    p, h = T.blocking(pose); n = len(p) - 1; g, x = T.fk(p, h, CLIP, ONE, 1.0); G, X = T.fk(q, hip, CLIP, ONE, 1.0); r = I["hips"]
    for S in sides:
        H = I["hand" + S]; at = np.einsum("tji,tj->ti", g[:-1, r], x[:-1, H] - x[:-1, r]).mean(0); turn = np.swapaxes(g[:-1, r], 1, 2) @ g[:-1, H]; turn = turn[n // 4]
        q = reach(q, hip, S, X[:, r] + G[:, r] @ at, G[:, r] @ turn, np.full(len(q), k))
    if again: q[-1] = q[0]
    return q
def away(q, hip):
    """How each joint turns away from its own middle in a take, and how the hips move."""
    d = np.empty(q.shape[:2] + (3,))
    for j in range(len(N)):
        m = q[0, j]; m = (q[:, j] * np.sign((q[:, j] * m).sum(1, keepdims=True))).mean(0); d[:, j] = T.vec(T.mat(q[:, j]) @ T.mat(m / np.linalg.norm(m)).T)
    return d, hip - hip.mean(0)
def chain(parts, again, K=45):
    """Movements one after the other, each going over into the next; the last into the first."""
    parts = [(d, h) for d, h in parts]; w = np.linspace(0, 1, K); w = w * w * (3 - 2 * w); D, H = parts[0]
    mix = lambda x, y: np.concatenate([x[:-K], x[-K:] * (1 - w.reshape((-1,) + (1,) * (x.ndim - 1))) + y[:K] * w.reshape((-1,) + (1,) * (x.ndim - 1)), y[K:]])
    for d, h in parts[1:]: D, H = mix(D, d), mix(H, h)
    if again:
        for x in (D, H): x[-K:] = x[-K:] * (1 - w.reshape((-1,) + (1,) * (x.ndim - 1))) + x[:K] * w.reshape((-1,) + (1,) * (x.ndim - 1))
        D, H = D[K - 1:], H[K - 1:]; D[-1], H[-1] = D[0], H[0]
    return D, H
def rest_on(D, H, pose, move, quiet=""):
    """The movement about the pose: each joint turns away from the pose as in the take it turns away from its own middle."""
    p, h = T.blocking(pose); n = len(D); turns = max(1, round((n - 1) / (len(p) - 1))); at = (np.arange(n) * (len(p) - 1) * turns / (n - 1)) % (len(p) - 1); at[-1] = 0 if turns else at[-1]; i = np.minimum(at.astype(int), len(p) - 2); u = (at - i)[:, None]
    base = T.mix(p[i], p[i + 1], u[:, None]); part = np.full(len(N), float(move)); names, _, k = quiet.partition(":")
    for x in filter(None, names.split(",")):
        for j, nm in enumerate(N):
            if nm == x or nm[:-1] == x: part[j] = float(k)
    return even(T.quat(T.unvec(D * part[None, :, None]) @ T.mat(base))), h[i] * (1 - u) + h[i + 1] * u + H * part[0]

def stay(q, hip, pose, what, again):
    n = len(q); p, h = T.blocking(pose); turns = max(1, round((n - 1) / (len(p) - 1))); at = (np.arange(n) * (len(p) - 1) * turns / (n - 1)) % (len(p) - 1); i = np.minimum(at.astype(int), len(p) - 2); u = (at - i)[:, None]; g, x = T.fk(T.mix(p[i], p[i + 1], u[:, None]), h[i] * (1 - u) + h[i + 1] * u, CLIP, ONE, 1.0)
    for w in what:
        if w.startswith("hand"): q = reach(q, hip, w[-1], x[:, I[w]], g[:, I[w]], np.ones(n))
    f = [w for w in what if w.startswith("foot")]
    if f:
        G, X = T.fk(q, hip, CLIP, ONE, 1.0); goal = X[:, [I["footL"], I["footR"]]].copy()
        for w in f: goal[:, "LR".index(w[-1])] = x[:, I[w]]
        q = T.legs(q, hip, CLIP, ONE, 1.0, goal); G, _ = T.fk(q, hip, CLIP, ONE, 1.0); G = G.copy()
        for w in f:
            for k in ("foot", "toe"): G[:, I[k + w[-1]]] = g[:, I[k + w[-1]]]
        q = even(locals_(G))
    if again: q[-1] = q[0]
    return q

def one(name, take, how):
    t, seeds = take.split(); takes = [T.read(T.ROOT / "tools/motion/takes" / t / f"{int(x):03d}.npz") for x in seeds.split("+")]; q, hip = takes[0]; kind, *opts = how.split(); info = {}
    if kind == "walk":
        Q, H, seam, _ = T.loop(q, hip, 1); v = T.ground_speed(Q, H); Q = T.pin(Q, H, v)
        if opts[0] != "own": Q, H = T.carry(Q, H, **{k: float(x) for k, x in (y.split("=") for y in opts[0].split(","))})
        Q = T.arms(Q, H); k = int(np.argmin(T.fk(Q, H, CLIP, ONE, 1.0)[1][:-1, I["footL"], 2])); Q = np.concatenate([np.roll(Q[:-1], -k, 0), Q[k:k + 1]]); H = np.concatenate([np.roll(H[:-1], -k, 0), H[k:k + 1]]); info = {"loop": True, "speed": round(v, 3)}; note = f"{v:.2f} hip heights/s"
    else:
        o = dict(x.split("=") if "=" in x else (x, "") for x in opts); a, b = (int(float(o.get(k, d)) * FPS) for k, d in (("from", 0), ("to", 99))); again = kind == "loop"
        if "base" in o:
            parts, seam = [], 0.0
            for q, hip in takes:
                q = q[a:b]; hip = T.still(q, hip[a:b], False)[1]; parts.append(away(backbone(q) if "spine" in o else q, hip))
            D, H = chain(parts, again); Q, H = rest_on(D, H, o["base"], float(o.get("move", 1)), o.get("quiet", ""))
        else:
            Q, H, seam = T.still(q[a:b], hip[a:b], again)
            if "spine" in o: Q = backbone(Q)
        if "stay" in o: Q = stay(Q, H, o["base"], o["stay"].split(","), again)
        if "arms" in o: Q = T.arms(Q, H, *[float(x) for x in o["arms"].split(",")])
        for k, sides in (("hands", "LR"), ("left", "L"), ("right", "R")):
            if k in o: pose, _, w = o[k].partition(":"); Q = lead(Q, H, pose, sides, float(w or 1), again)
        if "chin" in o: Q[:, I["head"]] = T.quat(T.mat(Q[:, I["head"]]) @ T.unvec(np.array([-np.radians(float(o["chin"])), 0, 0.0])))
        if "feet" in o: Q = feet(Q, H, again, float(o["feet"] or 99))
        Q = settle(hinge(Q, H, front=.8 if "feet" in o else 0.0), again, 1 if again else 2); info = {"loop": again}; note = f"seam {seam * 95:.1f} cm"
    a = speed(Q) / limit(); t, j = np.unravel_index(a.argmax(), a.shape)
    if min(b.min() for b, _ in bodies.bend(Q)) < -1: sys.exit(f"{name}: a knee bends the wrong way. Not written: see hinge()")
    if a.max() > {"walk": 3.2, "once": 2.4}.get(kind, 1.2): sys.exit(f"{name}: {N[j]} snaps at frame {t} ({speed(Q)[t, j]:.0f} degrees in one frame). Not written: another take, or see settle()")
    import fit
    if name.startswith(fit.STANDS) or name in fit.CONTACT:       # and what each of them needs on top of it (fit.py)
        fits = fit.everyone(name, Q, H); fit.show(name, Q, H, fits)
    else: fits = {}
    pack = lambda q, h: (np.clip(np.concatenate([q.reshape(len(q), -1), h / 4], 1), -1, 1) * 32767).round().astype("<i2")
    f = T.ROOT / "dev/motion/clips" / f"{name}.npz"
    np.savez_compressed(f, frames=pack(Q, H), info=json.dumps(info), **{"fit_" + w: pack(*x) for w, x in fits.items()}); print(f"{name:15} {len(Q) / FPS:5.1f} s  {note}  {f.stat().st_size // 1024} KB")

if __name__ == "__main__":
    want = sys.argv[1].split(",") if len(sys.argv) > 1 else []
    for line in (T.ROOT / "dev/motion/clips.txt").read_text("utf8").splitlines():
        w = [x.strip() for x in line.split("#")[0].split("|")]
        if len(w) == 3 and (not want or w[0] in want): one(*w)

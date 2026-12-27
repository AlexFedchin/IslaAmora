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
     stay=handL,handR,footR   with base: these don't leave the place where the pose has them (on the sand, a rim, the keys)
"""
import json, sys
import numpy as np
import take as T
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
    G, X = T.fk(q, hip, CLIP, ONE, 1.0); goal = X[:, [I["footL"], I["footR"]]].copy(); G = G.copy()
    for s, S in enumerate("LR"):
        f = goal[:, s]; v = np.linalg.norm(np.gradient(smooth(f, 2), axis=0), axis=1) * FPS * 95; on = v < 9; edge = np.flatnonzero(np.diff(np.r_[0, on.astype(int), 0])); W = np.zeros_like(f); known = np.zeros(len(f), bool)
        for a, b in zip(edge[::2], edge[1::2]):
            if b - a < 8: continue
            W[a:b] = np.median(f[a:b], 0) - f[a:b]; known[a:b] = True
        if known.any():
            t = np.arange(len(f)); W = np.stack([np.interp(t, t[known], W[known, i]) for i in range(3)], 1); W = smooth(W, 4); goal[:, s] += W
    gap = (goal[:, 1, 0] - goal[:, 0, 0]).mean() * 95; mid = goal[:, :, 0].mean(); goal[:, :, 0] = mid + (goal[:, :, 0] - mid) * min(1.0, apart / max(gap, 1e-6))
    q = T.legs(q, hip, CLIP, ONE, 1.0, goal)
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
def rest_on(q, hip, pose, move):
    """The movement of the take, about the pose: each joint turns away from the pose as in the take it turns away from its own middle."""
    p, h = T.blocking(pose); n = len(q); at = (np.arange(n) * (len(p) - 1) / (n - 1)); i = np.minimum(at.astype(int), len(p) - 2); u = (at - i)[:, None]
    base = T.mix(p[i], p[i + 1], u[:, None]); out = np.empty_like(q)
    for j in range(len(N)):
        m = q[0, j].copy(); m = (q[:, j] * np.sign((q[:, j] * m).sum(1, keepdims=True))).mean(0); m /= np.linalg.norm(m); d = T.mat(q[:, j]) @ T.mat(m).T; out[:, j] = T.quat(T.unvec(T.vec(d) * move) @ T.mat(base[:, j]))
    return even(out), h[i] * (1 - u) + h[i + 1] * u + (hip - hip.mean(0)) * move

def stay(q, hip, pose, what, again):
    n = len(q); p, h = T.blocking(pose); at = np.arange(n) * (len(p) - 1) / (n - 1); i = np.minimum(at.astype(int), len(p) - 2); u = (at - i)[:, None]; g, x = T.fk(T.mix(p[i], p[i + 1], u[:, None]), h[i] * (1 - u) + h[i + 1] * u, CLIP, ONE, 1.0)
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
    t, seed = take.split(); q, hip = T.read(T.ROOT / "tools/motion/takes" / t / f"{int(seed):03d}.npz"); kind, *opts = how.split(); info = {}
    if kind == "walk":
        Q, H, seam, _ = T.loop(q, hip, 1); v = T.ground_speed(Q, H); Q = T.pin(Q, H, v)
        if opts[0] != "own": Q, H = T.carry(Q, H, **{k: float(x) for k, x in (y.split("=") for y in opts[0].split(","))})
        Q = T.arms(Q, H); k = int(np.argmin(T.fk(Q, H, CLIP, ONE, 1.0)[1][:-1, I["footL"], 2])); Q = np.concatenate([np.roll(Q[:-1], -k, 0), Q[k:k + 1]]); H = np.concatenate([np.roll(H[:-1], -k, 0), H[k:k + 1]]); info = {"loop": True, "speed": round(v, 3)}; note = f"{v:.2f} hip heights/s"
    else:
        o = dict(x.split("=") if "=" in x else (x, "") for x in opts); a, b = (int(float(o.get(k, d)) * FPS) for k, d in (("from", 0), ("to", 99))); again = kind == "loop"
        Q, H, seam = T.still(q[a:b], hip[a:b], again)
        if "spine" in o: Q = backbone(Q)
        if "base" in o: Q, H = rest_on(Q, H, o["base"], float(o.get("move", 1)))
        if "stay" in o: Q = stay(Q, H, o["base"], o["stay"].split(","), again)
        if "arms" in o: Q = T.arms(Q, H, *[float(x) for x in o["arms"].split(",")])
        for k, sides in (("hands", "LR"), ("left", "L"), ("right", "R")):
            if k in o: pose, _, w = o[k].partition(":"); Q = lead(Q, H, pose, sides, float(w or 1), again)
        if "chin" in o: Q[:, I["head"]] = T.quat(T.mat(Q[:, I["head"]]) @ T.unvec(np.array([-np.radians(float(o["chin"])), 0, 0.0])))
        if "feet" in o: Q = feet(Q, H, again, float(o["feet"] or 99))
        Q = settle(Q, again, 1 if again else 2); info = {"loop": again}; note = f"seam {seam * 95:.1f} cm"
    a = speed(Q) / limit(); t, j = np.unravel_index(a.argmax(), a.shape)
    if a.max() > {"walk": 3.2, "once": 2.4}.get(kind, 1.2): sys.exit(f"{name}: {N[j]} snaps at frame {t} ({speed(Q)[t, j]:.0f} degrees in one frame). Not written: another take, or see settle()")
    F = np.concatenate([Q.reshape(len(Q), -1), H / 4], 1); f = T.ROOT / "dev/motion/clips" / f"{name}.npz"
    np.savez_compressed(f, frames=(np.clip(F, -1, 1) * 32767).round().astype("<i2"), info=json.dumps(info)); print(f"{name:15} {len(Q) / FPS:5.1f} s  {note}  {f.stat().st_size // 1024} KB")

if __name__ == "__main__":
    want = sys.argv[1].split(",") if len(sys.argv) > 1 else []
    for line in (T.ROOT / "dev/motion/clips.txt").read_text("utf8").splitlines():
        w = [x.strip() for x in line.split("#")[0].split("|")]
        if len(w) == 3 and (not want or w[0] in want): one(*w)

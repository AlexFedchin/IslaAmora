"""Takes (gen.py) to loops for the game's skeleton: turns them onto her joints, finds the best loop, closes it, keeps the feet
where they stand, and measures the result on every woman's own body.

    python dev/motion/take.py walk <name> [--keep 3] [--out <file.bin>] [--strides 1]

The output has the format of human.bin (dev/anim/bake.py) with four joints more: mid (spine), clavL, clavR.
"""
import argparse, json, math, pathlib, struct, sys
import numpy as np
ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
FPS, FLIP = 30, np.diag([-1.0, 1.0, -1.0])
WOMEN = "marisol freya scarlett naomi isadora bianca".split()
def both(d): return {k.replace("%", s): tuple(x.replace("%", y).replace("$", s.lower()).replace("&", s).replace("@", s) for x in v) for k, v in d.items() for s, y in ((("L", "Left"), ("R", "Right")) if "%" in k else (("L", ""),))}
# joint: parent, bone in the clips' rest pose, in Kimodo, in the women
J = both({"hips": ("", "pelvis", "Hips", "Hip"), "spine": ("hips", "spine_01", "Spine1", "Waist"), "mid": ("spine", "spine_02", "Spine2", "Spine01"), "chest": ("mid", "spine_03", "Chest", "Spine02"),
    "neck": ("chest", "neck_01", "Neck1", "NeckTwist01"), "head": ("neck", "head", "Head", "Head"),
    "clav%": ("chest", "clavicle_$", "%Shoulder", "&_Clavicle"), "arm%": ("clav@", "upperarm_$", "%Arm", "&_Upperarm"), "fore%": ("arm@", "lowerarm_$", "%ForeArm", "&_Forearm"), "hand%": ("fore@", "hand_$", "%Hand", "&_Hand"),
    "thigh%": ("hips", "thigh_$", "%Leg", "&_Thigh"), "shin%": ("thigh@", "calf_$", "%Shin", "&_Calf"), "foot%": ("shin@", "foot_$", "%Foot", "&_Foot"), "toe%": ("foot@", "ball_$", "%ToeBase", "&_ToeBase")})
N = list(J); I = {n: i for i, n in enumerate(N)}; P = [I.get(J[n][0], -1) for n in N]
AIM = {**{a + s: (a + s, b + s) for s in "LR" for a, b in (("arm", "fore"), ("fore", "hand"), ("thigh", "shin"), ("shin", "foot"))}, **{"hand" + s: ("fore" + s, "hand" + s) for s in "LR"}, **{a + s: ("foot" + s, "toe" + s, "flat") for s in "LR" for a in ("foot", "toe")}}

def between(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)
def fixes(mine, theirs):        # turns the rest pose `mine` to that of `theirs`
    F = [np.eye(3)] * len(N)
    for n, a in AIM.items():
        d, e = mine[I[a[1]]] - mine[I[a[0]]], theirs[I[a[1]]] - theirs[I[a[0]]]
        if len(a) > 2: d, e = d * (1, 0, 1), e * (1, 0, 1)
        F[I[n]] = between(d, e)
    return np.array(F)
def quat(m):                    # (...,3,3) -> x y z w
    from numpy import sqrt, maximum
    w = sqrt(maximum(0, 1 + m[..., 0, 0] + m[..., 1, 1] + m[..., 2, 2])) / 2; x = sqrt(maximum(0, 1 + m[..., 0, 0] - m[..., 1, 1] - m[..., 2, 2])) / 2
    y = sqrt(maximum(0, 1 - m[..., 0, 0] + m[..., 1, 1] - m[..., 2, 2])) / 2; z = sqrt(maximum(0, 1 - m[..., 0, 0] - m[..., 1, 1] + m[..., 2, 2])) / 2
    q = np.stack([np.copysign(x, m[..., 2, 1] - m[..., 1, 2]), np.copysign(y, m[..., 0, 2] - m[..., 2, 0]), np.copysign(z, m[..., 1, 0] - m[..., 0, 1]), w], -1)
    return q / np.linalg.norm(q, axis=-1, keepdims=True)
def mat(q):
    x, y, z, w = np.moveaxis(q, -1, 0)
    return np.stack([1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w), 2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w), 2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)], -1).reshape(q.shape[:-1] + (3, 3))
def mix(a, b, u):               # quaternions, u broadcast
    b = np.where((a * b).sum(-1, keepdims=True) < 0, -b, b); q = a + (b - a) * u; return q / np.linalg.norm(q, axis=-1, keepdims=True)

def glb_rest(f):
    d = f.read_bytes(); n = struct.unpack("<I", d[12:16])[0]; g = json.loads(d[20:20 + n])["nodes"]; par = {c: i for i, x in enumerate(g) for c in x.get("children", [])}
    def m(i):
        x = g[i]; a = np.eye(4)
        if "matrix" in x: a = np.array(x["matrix"]).reshape(4, 4).T
        else: a[:3, :3] = mat(np.array(x.get("rotation", [0, 0, 0, 1.0]))) * np.array(x.get("scale", [1, 1, 1])); a[:3, 3] = x.get("translation", [0, 0, 0])
        return m(par[i]) @ a if i in par else a
    ids = {x.get("name"): i for i, x in enumerate(g)}
    return np.array([m(ids[J[n][3]])[:3, 3] for n in N])
def rests():
    src = json.loads((ROOT / "tools/anim/human.json").read_text("utf8"))["rest-pose"]["ibm"]
    clip = np.array([FLIP @ np.linalg.inv(np.array(src[J[n][1]]).reshape(4, 4).T)[:3, 3] for n in N])
    s = json.loads((ROOT / "tools/motion/soma.json").read_text()); r = np.array(s["rest"]); ids = {n: i for i, n in enumerate(s["joints"])}
    return clip / clip[0, 1], np.array([FLIP @ r[ids[J[n][2]]] for n in N]), [ids[J[n][2]] for n in N]
def fk(q, hip, rest, fix, stand):        # like Motion._place(): local turns -> places of the joints
    L = mat(q); G = [None] * len(N); X = [None] * len(N)
    for j, p in enumerate(P):
        G[j] = L[:, j] if p < 0 else G[p] @ L[:, j]
        X[j] = np.array([0, stand, 0]) + hip * stand if p < 0 else X[p] + (G[p] @ fix[p]) @ (rest[j] - rest[p])
    return np.stack(G, 1), np.stack(X, 1)
def standing(r):
    d = lambda a, b: np.linalg.norm(r[I[a]] - r[I[b]]); return r[I["footL"], 1] + d("thighL", "shinL") + d("shinL", "footL") + r[0, 1] - r[I["thighL"], 1]

CLIP, SOMA, IDS = rests()
SFIX = fixes(CLIP, SOMA)
def read(f):
    z = np.load(f); G = FLIP @ z["global_rot_mats"][:, IDS] @ FLIP @ SFIX; hip = z["posed_joints"][:, 0] @ FLIP
    q = np.stack([quat(G[:, j] if p < 0 else np.swapaxes(G[:, p], -1, -2) @ G[:, j]) for j, p in enumerate(P)], 1)
    for t in range(1, len(q)): q[t] = np.where((q[t] * q[t - 1]).sum(-1, keepdims=True) < 0, -q[t], q[t])
    s = -SOMA[I["footL"], 1] + SOMA[0, 1] + 0.105            # her hips above the ground, standing (soles 10.5 cm under the ankle)
    return q, hip / s - (0, 1, 0)

LOOK = [I[n] for n in ("hips", "chest", "head", "handL", "handR", "foreL", "foreR", "shinL", "shinR", "footL", "footR")]
def loop(q, hip, strides):
    """The stretch that closes best, closed. In place: the travel is taken out, the sway stays."""
    t = np.arange(len(q)); fit = np.polyfit(t, hip[:, [0, 2]], 1); flat = hip.copy(); flat[:, [0, 2]] -= t[:, None] * fit[0] + fit[1]
    _, X = fk(q, flat, CLIP, np.array([np.eye(3)] * len(N)), 1.0); V = np.gradient(X, axis=0)
    z = X[:, I["footL"], 2] - X[:, I["footR"], 2]; z = z - z.mean(); ac = np.array([(z[:-k] * z[k:]).mean() / (z * z).mean() for k in range(20, 60)]); one = 20 + int(ac.argmax())
    best = (9e9,)
    for n in range(round(one * strides) - 4, round(one * strides) + 5):
        for a in range(12, len(q) - n - 4):
            c = np.linalg.norm(X[a, LOOK] - X[a + n, LOOK], axis=-1).mean() + 4 * np.linalg.norm(V[a, LOOK] - V[a + n, LOOK], axis=-1).mean()
            best = min(best, (c, a, n))
    c, a, n = best; K = 12; Q, H = q[a:a + n + 1].copy(), flat[a:a + n + 1].copy()
    drift = q[a + n] , flat[a + n]
    for i in range(K + 1):        # the end goes over into what came before the start
        u = i / K; u = u * u * (3 - 2 * u); k = n - K + i
        Q[k] = mix(Q[k], q[a - K + i], u); H[k] = H[k] * (1 - u) + flat[a - K + i] * u
    H[:, 0] -= H[:-1, 0].mean(); H[:, 2] -= H[:-1, 2].mean(); Q[-1], H[-1] = Q[0], H[0]
    return Q, H, c, -fit[0][1] * FPS

def legs(q, hip, rest, fix, stand, goal):       # moves the ankles to `goal` (T,2,3); the sole keeps its angle
    G, X = fk(q, hip, rest, fix, stand); q = q.copy()
    for s, S in enumerate("LR"):
        a, b, c = (X[:, I[k + S]] for k in ("thigh", "shin", "foot")); d1, d2 = b - a, c - b; l1, l2 = np.linalg.norm(rest[I["shin" + S]] - rest[I["thigh" + S]]), np.linalg.norm(rest[I["foot" + S]] - rest[I["shin" + S]])
        for t in range(len(q)):
            to = goal[t, s] - a[t]; d = min(np.linalg.norm(to), (l1 + l2) * .9985); u = to / np.linalg.norm(to); pole = d1[t] - u * (d1[t] @ u)
            if np.linalg.norm(pole) < .01: pole = G[t, I["thigh" + S]] @ np.array([0, 0, -1.0]); pole -= u * (pole @ u)
            pole /= np.linalg.norm(pole); ca = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d); k = a[t] + u * l1 * ca + pole * l1 * math.sqrt(max(0, 1 - ca * ca))
            A = between(d1[t], k - a[t]) @ G[t, I["thigh" + S]]; B = between(d2[t], a[t] + u * d - k) @ G[t, I["shin" + S]]; F = G[t, I["foot" + S]]
            for n, m in (("thigh", G[t, 0].T @ A), ("shin", A.T @ B), ("foot", B.T @ F)): q[t, I[n + S]] = quat(m)
    return q
def stance(X, stand):                           # which foot stands: low and going back with the ground
    out = []
    for S in "LR":
        y = np.minimum(X[:, I["foot" + S], 1] - X[:, I["foot" + S], 1].min(), X[:, I["toe" + S], 1] - X[:, I["toe" + S], 1].min()); vz = np.gradient(np.r_[X[:-1, I["foot" + S], 2]][np.r_[-1, 0:len(X) - 1, 0]])[1:-1]
        s = (X[:-1, I["foot" + S], 1] - X[:-1, I["foot" + S], 1].min() < .03 * stand) & (vz > 0); out.append(s)
    return out
def pin(q, hip, speed):
    """The standing foot goes back at exactly the walking speed, on the clips' own body."""
    e = np.array([np.eye(3)] * len(N)); _, X = fk(q, hip, CLIP, e, 1.0); goal = X[:, [I["footL"], I["footR"]]].copy(); n = len(q) - 1; W = np.zeros((n, 2, 3))
    for s, st in enumerate(stance(X, 1.0)):
        if st.all() or not st.any(): continue
        k0 = int(np.flatnonzero(st & ~np.roll(st, 1))[0]); o = (np.arange(n) + k0) % n; run = []
        for i in list(o) + [None]:
            if i is not None and st[i]: run.append(i); continue
            if len(run) > 3:
                x = np.array([X[r, I["foot" + "LR"[s]]] for r in run]); t = np.arange(len(run)) * speed / FPS; line = np.stack([np.full(len(run), np.median(x[:, 0])), x[:, 1], t + np.median(x[:, 2] - t)], 1)
                for r, w in zip(run, line - x): W[r, s] = w
            run = []
        idx = np.flatnonzero(st)                 # in the air the correction fades from one stand to the next
        for i in np.flatnonzero(~st):
            a = max((k for k in np.r_[idx - n, idx] if k < i)); b = min(k for k in np.r_[idx, idx + n] if k > i); u = (i - a) / (b - a); u = u * u * (3 - 2 * u); W[i, s] = W[a % n, s] * (1 - u) + W[b % n, s] * u
    W = sum(np.roll(W, k, 0) * w for k, w in ((-2, .1), (-1, .2), (0, .4), (1, .2), (2, .1)))
    goal[:-1] += W; goal[-1] = goal[0]; q = legs(q, hip, CLIP, e, 1.0, goal); q[-1] = q[0]; return q
def arms(q, hip, out=9.0, fore=5.0, bend=20.0):
    """Kimodo's body is broad and carries its elbows out: brought in to `out` and `fore` degrees from straight down, bent `bend` on average.
    Only the averages are changed; the swing stays as it was."""
    e = np.array([np.eye(3)] * len(N)); G, X = fk(q, hip, CLIP, e, 1.0); q = q.copy(); u = lambda v: v / np.linalg.norm(v, axis=-1, keepdims=True)
    turn = lambda a: np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])
    for S, m in (("L", -1), ("R", 1)):
        a, b, c = (X[:, I[k + S]] for k in ("arm", "fore", "hand")); d1, d2 = u(b - a), u(c - b); side = lambda d: np.arctan2(m * d[:, 0], -d[:, 1])
        n1 = d1 @ turn(m * (np.radians(out) - side(d1).mean())).T; n2 = d2 @ turn(m * (np.radians(fore) - side(d2).mean())).T
        now = np.degrees(np.arccos(np.clip((n1 * n2).sum(1), -1, 1))).mean(); n2 = u(n1 + (n2 - n1) * min(1.0, bend / max(now, 1)))
        for t in range(len(q)):
            A = between(d1[t], n1[t]) @ G[t, I["arm" + S]]; F = between(d2[t], n2[t]) @ G[t, I["fore" + S]]
            q[t, I["arm" + S]] = quat(G[t, I["clav" + S]].T @ A); q[t, I["fore" + S]] = quat(A.T @ F)
    return q
def ground_speed(q, hip):
    _, X = fk(q, hip, CLIP, np.array([np.eye(3)] * len(N)), 1.0); v = []
    for s, st in zip("LR", stance(X, 1.0)): v += list((np.diff(X[:, I["foot" + s], 2]) * FPS)[st & np.roll(st, -1)])
    return float(np.median(v))

BODY = {}
def body(w):
    if w not in BODY:
        r = glb_rest(ROOT / f"game/assets/m/{w}.glb"); BODY[w] = r, fixes(r, CLIP), standing(r)
    return BODY[w]
def measure(q, hip, speed):
    """What the eye would notice, on their own bodies."""
    r = {}; slip = []; low = []
    for w in WOMEN:
        rest, fix, st = body(w); G, X = fk(q, hip, rest, fix, st)
        for S, on in zip("LR", stance(X, st)):
            v = np.diff(X[:, I["foot" + S]], axis=0) * FPS - np.array([0, 0, speed * st]); k = on & np.roll(on, -1); slip += list(np.linalg.norm(v[k][:, [0, 2]], axis=1))
        low.append(min(np.linalg.norm(X[:, I["hand" + S]] - X[:, I["thigh" + S]], axis=1).min() for S in "LR"))
    rest, fix, st = body("marisol"); G, X = fk(q, hip, rest, fix, st); R = np.degrees(1)
    ang = lambda j, a, b: np.degrees(np.arctan2(G[:, I[j]][:, a, b], G[:, I[j]][:, b, b])); sp = lambda v: float(np.ptp(v))
    a3 = np.diff(X[np.r_[0:len(X) - 1, 0:4]], 3, axis=0) * FPS ** 3
    r["slip cm/s"] = np.mean(slip) * 100; r["seam cm"] = 0; r["sway cm"] = sp(X[:, 0, 0]) * 100; r["hip drop"] = sp(ang("hips", 1, 0)); r["hip turn"] = sp(ang("hips", 0, 2)); r["shoulder turn"] = sp(ang("chest", 0, 2))
    r["step width cm"] = abs(np.mean(X[:, I["footL"], 0][:-1][stance(X, st)[0]]) - np.mean(X[:, I["footR"], 0][:-1][stance(X, st)[1]])) * 100
    r["arm swing"] = np.mean([sp(X[:, I["hand" + S], 2] - X[:, I["arm" + S], 2]) for S in "LR"]) * 100; r["lean"] = float(np.degrees(np.arctan2(-(X[:, I["neck"], 2] - X[:, 0, 2]), X[:, I["neck"], 1] - X[:, 0, 1])).mean())
    r["hand-thigh cm"] = min(low) * 100; r["jerk"] = float(np.linalg.norm(a3[:, LOOK], axis=-1).mean()); return r

# a graceful, unhurried walk: from, to, what one unit outside costs
WANT = {"sway cm": (3, 6.5, 1), "hip drop": (7, 14, .3), "hip turn": (6, 14, .4), "shoulder turn": (4, 14, .2), "step width cm": (4, 10, .4), "arm swing": (16, 34, .1), "lean": (-6, 2, .5), "hand-thigh cm": (10, 15, .5), "slip cm/s": (0, 5, .6), "seam cm": (0, 2, 1), "jerk": (0, 75, .03)}
def score(m): return sum(max(a - m[k], m[k] - b, 0) * c for k, (a, b, c) in WANT.items())

def write(f, clips, note):
    F, at, info = [], 0, {}
    for name, (q, hip, speed, loop_, strides) in clips.items():
        info[name] = {"n": len(q), "dur": (len(q) - 1) / FPS, "loop": loop_, "at": at, "speed": round(speed, 3), "strides": strides}; at += len(q); F.append(np.concatenate([q.reshape(len(q), -1), hip / 4], 1))
    head = json.dumps({"joints": N, "parents": P, "fps": FPS, "rest": CLIP.round(4).tolist(), "clips": info, "note": note}).encode(); head += b" " * (-len(head) % 4)
    f.write_bytes(struct.pack("<I", len(head)) + head + (np.clip(np.concatenate(F), -1, 1) * 32767).round().astype("<i2").tobytes()); print(f, f.stat().st_size)

if __name__ == "__main__":
    p = argparse.ArgumentParser(); p.add_argument("kind", choices=["walk"]); p.add_argument("name"); p.add_argument("--keep", type=int, default=3); p.add_argument("--out"); p.add_argument("--strides", type=int, default=1); a = p.parse_args()
    got = []
    for f in sorted((ROOT / "tools/motion/takes" / a.name).glob("*.npz")):
        q, hip = read(f); Q, H, cost, v0 = loop(q, hip, a.strides); before = measure(Q, H, ground_speed(Q, H))["slip cm/s"]
        v = ground_speed(Q, H); Q = arms(pin(Q, H, v), H); k = int(np.argmin(fk(Q, H, CLIP, np.array([np.eye(3)] * len(N)), 1.0)[1][:-1, I["footL"], 2]))
        Q = np.concatenate([np.roll(Q[:-1], -k, 0), Q[k:k + 1]]); H = np.concatenate([np.roll(H[:-1], -k, 0), H[k:k + 1]])
        m = measure(Q, H, v); m["seam cm"] = cost * 100; got.append((f.stem, Q, H, v, m)); print(f.stem, f"{len(Q) - 1} frames, {v:.2f} hip heights/s, slip before {before:.1f} |", "  ".join(f"{k} {x:.1f}" for k, x in m.items()))
    if a.out:                   # smooth, planted, close at the seam
        got.sort(key=lambda g: score(g[4])); print("best:", [(g[0], round(score(g[4]), 1)) for g in got[:6]])
        write(pathlib.Path(a.out), {f"{a.name}-{g[0]}": (g[1], g[2], g[3], True, a.strides) for g in got[:a.keep]}, a.name)

"""Finds faces that flicker: two different materials in the same plane, looking the same way, where somebody can see them.

    python dev/hidden.py "engine:res://dev/audit.tscn" --what=dump --to=<folder>
    python dev/world/clash.py <folder> [least area in cm2, default 4] [--all]

Each line: how much (cm2), where, both things and the script lines that made them. The same material mapped by the world is
left out (it looks the same whichever wins); so are glass and what is covered: inside a box, underground, under a pot. --all: also hidden things.
"""
import collections, json, pathlib, sys
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
FLAT = 0.0012          # closer than this, the graphics card can't tell which is in front

def clip(p, q):
    """The part of the triangle p inside the triangle q, both 2D."""
    if np.cross(q[1] - q[0], q[2] - q[0]) < 0:
        q = q[::-1]
    out = list(p)
    for i in range(3):
        a, e = q[i], q[(i + 1) % 3] - q[i]
        src, out = out, []
        for k in range(len(src)):
            u, v = src[k], src[(k + 1) % len(src)]
            du, dv = e[0] * (u[1] - a[1]) - e[1] * (u[0] - a[0]), e[0] * (v[1] - a[1]) - e[1] * (v[0] - a[0])
            if du >= 0:
                out.append(u)
            if (du > 0) != (dv > 0) and du != dv:
                out.append(u + (v - u) * (du / (du - dv)))
        if len(out) < 3:
            return 0.0, None
    o = np.array(out)
    x, y = o[:, 0], o[:, 1]
    return abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))) / 2, o.mean(0)

def seen(at, N, T, lo, hi):
    """How many of five looks at this place, from 25 cm away, reach it."""
    u = np.cross(N, [0, 1, 0] if abs(N[1]) < 0.9 else [1, 0, 0]); u = u / np.linalg.norm(u); w = np.cross(N, u)
    near = T[((lo < at + 0.26) & (hi > at - 0.26)).all(1)].astype(np.float64)
    e1, e2 = near[:, 1] - near[:, 0], near[:, 2] - near[:, 0]
    free = 0
    for r in (N, N + 1.2 * u, N - 1.2 * u, N + 1.2 * w, N - 1.2 * w):
        r = r / np.linalg.norm(r)
        h = np.cross(r, e2); a = np.einsum("ij,ij->i", e1, h); a[np.abs(a) < 1e-14] = 1e-14
        s = at - near[:, 0]; p = np.einsum("ij,ij->i", s, h) / a
        q = np.cross(s, e1); v = q @ r / a; t = np.einsum("ij,ij->i", e2, q) / a
        free += not ((p >= 0) & (v >= 0) & (p + v <= 1) & (t > 0.002) & (t < 0.25)).any()
    return free

def main():
    folder = pathlib.Path(sys.argv[1])
    least = float(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2][0] != "-" else 4.0
    every = "--all" in sys.argv
    np.cross = lambda a, b, _c=np.cross: a[0] * b[1] - a[1] * b[0] if np.ndim(a) == 1 and len(a) == 2 else _c(a, b)
    L = json.loads((folder / "list.json").read_text("utf8"))
    T = np.fromfile(folder / "tris.bin", np.float32).reshape(-1, 3, 3).astype(np.float64)
    H = np.fromfile(ROOT / "game/data/island_h.bin", np.float32).reshape(513, 513)
    own = np.zeros(len(T), np.int32)
    boxes = []
    for i, s in enumerate(L):
        a, n = s["at"] // 3, s["n"] // 3
        own[a:a + n] = i
        if s["box"] and s["shown"] and not s["see"]:
            v = T[a:a + n].reshape(-1, 3)
            lo, hi = v.min(0), v.max(0)
            if (np.minimum(np.abs(v - lo), np.abs(v - hi)) < 1e-3).all():
                boxes.append((lo, hi))
    lo, hi = np.array([b[0] for b in boxes]), np.array([b[1] for b in boxes])
    c = np.cross(T[:, 2] - T[:, 0], T[:, 1] - T[:, 0])           # Godot winds its front faces clockwise
    area = np.linalg.norm(c, axis=1) / 2
    ok = area > 2e-4
    ok &= np.array([(s["shown"] or every) for s in L])[own]
    idx = np.nonzero(ok)[0]
    n = c[idx] / (2 * area[idx, None])
    d = np.einsum("ij,ij->i", n, T[idx, 0])
    both = np.array([s["both"] for s in L])[own[idx]]            # seen from behind as well: look for it the other way round too
    idx = np.concatenate([idx, idx[both]]); n = np.concatenate([n, -n[both]]); d = np.concatenate([d, -d[both]])
    cell = collections.defaultdict(list)
    kn, kd = np.round(n * 100).astype(int), np.floor(d / 0.004).astype(int)
    for j in range(len(idx)):
        cell[(*kn[j], kd[j])].append(j)
    found = {}
    for key, here in cell.items():
        near = here + cell.get((*key[:3], key[3] + 1), [])
        if len({own[idx[j]] for j in near}) < 2:
            continue
        near = np.array(near)
        N = n[near[0]]
        u = np.cross(N, [0, 1, 0] if abs(N[1]) < 0.9 else [1, 0, 0]); u = u / np.linalg.norm(u); w = np.cross(N, u)
        P = np.stack([T[idx[near]] @ u, T[idx[near]] @ w], -1).astype(np.float64)
        a, b = P.min(1), P.max(1)
        order = np.argsort(a[:, 0])
        a, b, P, near = a[order], b[order], P[order], near[order]
        O = own[idx[near]]
        for i in range(len(near)):
            end = np.searchsorted(a[:, 0], b[i, 0])
            for j in i + 1 + np.nonzero((O[i + 1:end] != O[i]) & (a[i + 1:end, 1] < b[i, 1]) & (b[i + 1:end, 1] > a[i, 1])
                                        & (np.abs(d[near[i + 1:end]] - d[near[i]]) < FLAT))[0]:
                p, q = L[O[i]], L[O[j]]
                if p["mat"] == q["mat"] and p["world"] or p["see"] and p["prim"] or q["see"] and q["prim"] or not p["prim"] and not q["prim"] and p["top"] == q["top"]:
                    continue
                if n[near[i]] @ n[near[j]] < 0.9999:
                    continue
                s, m = clip(P[i], P[j])
                if s < 2e-5:
                    continue
                at = m[0] * u + m[1] * w + N * d[near[i]]
                out = at + N * 0.012
                if ((out > lo) & (out < hi)).all(1).any():
                    continue
                gx, gz = int(np.clip(at[0] + 256, 0, 511)), int(np.clip(at[2] + 256, 0, 511))
                if out[1] < H[gz:gz + 2, gx:gx + 2].min():
                    continue
                k = (min(O[i], O[j]), max(O[i], O[j]))
                f = found.setdefault(k, [0.0, []])
                f[0] += s * 1e4
                f[1].append((s, *at, *N))
    rows = collections.defaultdict(list)                        # one line for each pair of script lines
    solid = np.array([s["shown"] and not s["see"] for s in L])[own]
    S = T[solid].astype(np.float32); slo, shi = S.min(1), S.max(1)
    for (i, j), (s, spots) in found.items():
        if s < least:
            continue
        spots.sort(key=lambda q: -q[0])
        for q in spots[::max(1, len(spots) // 6)][:7]:
            at, N = np.array(q[1:4]), np.array(q[4:7])
            if seen(at, N, S, slo, shi) >= 1:
                rows[(L[i]["src"], L[j]["src"], L[i]["name"], L[j]["name"])].append((s, at, N, L[i], L[j]))
                break
    for (a, b, *_), r in sorted(rows.items(), key=lambda x: -sum(q[0] for q in x[1])):
        r.sort(key=lambda q: -q[0])
        s, at, N, p, q = r[0]
        print(f"{sum(z[0] for z in r):8.0f} cm2 x{len(r):<3} ({at[0]:.2f}, {at[1]:.3f}, {at[2]:.2f}) facing {np.round(N, 1) + 0.0}  {p['name']}[{p['kind'][:24]}] {a}  |  {q['name']}[{q['kind'][:24]}] {b}")
    print(len(rows), "kinds of flicker,", len(found), "pairs")

main()

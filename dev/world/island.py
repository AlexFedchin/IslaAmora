"""Makes the island: heights, ground masks, paths, plants and the map picture.

    python dev/world/island.py

x = east, z = south, metres, sea level y = 0. Writes game/data/island.{res files}.
Places are fixed here (SPOTS); the game reads them from game/data/island.json.
"""
import json, pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
from scipy.interpolate import RBFInterpolator

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "game" / "data"
S = 512                 # metres across
N = S + 1
rng = np.random.default_rng(1961)

X, Z = np.meshgrid(np.arange(N) - S / 2, np.arange(N) - S / 2)

COAST = [(0, 81), (36, 83), (70, 90), (100, 86), (118, 70), (128, 46), (150, 34), (160, 8), (146, -16), (138, -44), (152, -70),
         (156, -104), (134, -126), (104, -118), (74, -128), (44, -146), (8, -138), (-22, -128), (-50, -140), (-82, -152), (-106, -146),
         (-108, -128), (-122, -124), (-134, -134), (-150, -122), (-152, -94), (-136, -70), (-132, -40), (-148, -12), (-146, 24), (-152, 44), (-128, 62),
         (-108, 84), (-84, 88), (-60, 94), (-30, 85)]
BEACH = [(0, 84, 60), (60, 84, 50), (-50, 86, 50), (-100, 78, 30), (-124, -126, 24), (100, 72, 14), (-146, 24, 26)]

# where people meet; h: height of the ground there (None: whatever it is)
SPOTS = {
    "villa": (0, 0), "stairs": (15.5, 28), "beach": (6, 66), "bar": (-38, 62), "bonfire": (14, 71), "surf": (62, 64),
    "dock": (-78, 78), "lab": (-114, 34), "pools": (-140, 32), "lagoon": (-62, -78), "gazebo": (58, -30),
    "lighthouse": (120, -92), "cliff": (130, 10), "cove": (-116, -117), "gate": (0, -34),
}
NODES = {
    "stairs": (15.5, 28), "slope": (12, 46), "beach": (6, 64), "bonfire": (14, 69), "beach_e": (36, 66), "surf": (60, 60),
    "beach_w": (-18, 64), "bar": (-38, 67), "dock": (-76, 72), "west": (-98, 56), "lab": (-110, 38), "pools": (-134, 32),
    "mid_w": (-66, 20), "terrace_w": (-26, 6), "back": (0, -19), "corner_e": (25, -16), "corner_w": (-25, -16), "gate": (0, -34), "fork": (-26, -50), "lagoon": (-46, -68),
    "lagoon_w": (-84, -66), "cove_path": (-100, -94), "cove": (-114, -114), "garden": (30, -34), "gazebo": (52, -30),
    "hill": (86, -58), "lighthouse": (112, -84), "ridge": (96, -10), "cliff": (127, 9), "east": (104, 40), "terrace_e": (25, 4),
}
EDGES = ["stairs slope", "slope beach", "beach bonfire", "bonfire beach_e", "beach_e surf", "beach beach_w", "beach_w bar", "bar dock",
         "dock west", "west lab", "lab pools", "lab mid_w", "mid_w terrace_w", "back gate", "gate fork", "fork lagoon", "lagoon lagoon_w",
         "lagoon_w cove_path", "cove_path cove", "gate garden", "garden gazebo", "gazebo hill", "hill lighthouse", "gazebo ridge",
         "ridge cliff", "cliff east", "east surf", "corner_e garden", "corner_w fork", "back corner_e", "corner_e terrace_e", "back corner_w", "corner_w terrace_w"]

# added later (the red-door house, the hot spring, the wreck, the kitchen garden): laid into the finished ground, so everything older stays where it was
NEW_SPOTS = {"redhouse": (6, -72), "spring": (-121, -36), "wreck": (97, 75), "orchard": (41, -15)}
NEW_NODES = {"redhouse": (6, -62), "red_n": (18, -84), "north": (46, -84), "spring": (-112, -36), "west_hill": (-98, -4), "wreck": (92, 70), "orchard": (36, -15)}
NEW_EDGES = ["gate redhouse", "redhouse red_n", "red_n north", "north hill", "lagoon_w spring", "spring west_hill", "west_hill lab", "surf wreck", "wreck east", "corner_e orchard", "orchard gazebo"]
SPRING = 9.30           # its water

def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def spline(pts, n=24):
    p = np.array(pts, float); out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)

def noise(size, octaves=4, seed=0, n=N):
    r = np.random.default_rng(seed); out = np.zeros((n, n)); amp = 1
    for o in range(octaves):
        k = max(2, int(S / size * 2 ** o) + 3)
        g = r.standard_normal((k, k))
        out += amp * nd.zoom(g, n / (k - 1), order=3)[:n, :n]; amp *= .5
    return out / out.std()

# how far around itself a plant touches the ground, at scale 1 (roots, clumps): it stands as low as the lowest ground there
FOOT = {"palm1": .55, "palm2": .5, "palm3": .45, "jungletree1": 1.7, "jungletree2": 1.0, "frangipani": .3, "bananaplant": .45, "bamboo": .9,
        "monstera_wild": .35, "fern": .3, "hibiscus": .3, "beachgrass": .45, "grass_tall": .15, "grass_low": .15}
LAGOON = 9.55           # its water

def curve(a, b, k):
    """A path bends a little between its ends."""
    a, b = np.array(a, float), np.array(b, float); L = np.hypot(*(b - a)); m = max(2, int(L / 1.0))
    t = np.linspace(0, 1, m); side = np.array([-(b - a)[1], (b - a)[0]]) / L
    bend = min(4.0, L * .07) * (1 if k % 2 else -1) if L > 22 else 0
    return a + (b - a) * t[:, None] + side * (np.sin(t * np.pi) * bend)[:, None]

def in_clearing(x, z, n):
    """The new places are free of what was sown before them; the hot spring also has its view of the sea."""
    r = {"redhouse": 8.6, "spring": 7.6, "wreck": 8.0, "orchard": 8.6}
    if any(np.hypot(x - NEW_SPOTS[k][0], z - NEW_SPOTS[k][1]) < q for k, q in r.items()): return True
    tall = n in ("palm1", "palm2", "palm3", "jungletree1", "jungletree2", "bamboo", "bananaplant", "frangipani")
    if x > 133 and abs(z - 9.5) < (9.5 if tall else 6) + (x - 131) * .62: return True          # and so does the bench on the cliff
    return tall and -150 < x < -121 and abs(z + 36) < 7 + (-121 - x) * .55

def grow(plants, H, pd, d, beach, lines, built):
    """Undergrowth, sown later than the rest with dice of its own: thick along the paths and under the trees, thin on the lawns."""
    r = np.random.default_rng(89)
    gy, gx = np.gradient(H); slope = np.hypot(gx, gy)
    at = lambda a, x, z: nd.map_coordinates(a, [[z + S / 2], [x + S / 2]], order=1)[0]
    pat = lambda x, z: nd.map_coordinates(pd, [[(z + S / 2) * 2], [(x + S / 2) * 2]], order=1)[0]
    lx, lz = SPOTS["lagoon"]
    trees = np.array([(p[0], p[2]) for n in ("jungletree1", "jungletree2", "palm1", "palm2", "palm3", "bamboo") for p in plants[n]])
    big = np.array([(p[0], p[2]) for p in plants["jungletree1"] + plants["jungletree2"]])
    clear = [("bar", 9), ("surf", 9), ("lab", 8), ("gazebo", 7), ("lighthouse", 7), ("cliff", 7), ("bonfire", 13), ("cove", 9), ("dock", 9), ("beach", 9)]
    spots = dict(SPOTS)
    def lawnish(x, z):
        return (abs(x) < 34 and -38 < z < 46) or np.hypot(x - 58, z + 30) < 15 or np.hypot(x - 122, z + 90) < 17 or np.hypot(x - 128, z - 9) < 12 or np.hypot(x - 41, z + 15) < 12
    def ok(x, z, m, gap):
        if at(H, x, z) < 1.0 or pat(x, z) < gap or in_clearing(x, z, ""): return False
        if any(np.hypot(x - spots[n][0], z - spots[n][1]) < q for n, q in clear): return False
        if np.hypot((x - lx) / 1.15, z - lz) < 21.5: return False
        return not (len(built) and np.any((built[:, 0] - m < x) & (x < built[:, 2] + m) & (built[:, 1] - m < z) & (z < built[:, 3] + m)))
    def put(name, x, z, smin, smax, sink=.03, foot=.3):
        sc = r.uniform(smin, smax); f = foot * sc
        low = min(at(H, x + a * f, z + b * f) for a, b in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)))
        plants.setdefault(name, []).append((x, low - sink, z, r.uniform(0, 6.283), sc))
    def sow(name, tries, rule, smin, smax, gap=1.35, m=.3, **k):
        for x, z in zip(r.uniform(-155, 155, tries), r.uniform(-148, 100, tries)):
            h = at(H, x, z)
            if h < 1.0 or r.random() > rule(x, z, h, at(slope, x, z), at(beach, x, z), pat(x, z)): continue
            if ok(x, z, m, gap): put(name, x, z, smin, smax, **k)
    wood = lambda x, z, h, s, b, p: 0 if h < 2.6 or s > .8 or lawnish(x, z) else 1
    edge = lambda x, z, h, s, b, p: wood(x, z, h, s, b, p) * (1 if p < 5 else .10)         # what you walk past
    for name, tries, rule, a, b, o in UNDERGROWTH(wood, edge, lawnish):
        sow(name, tries, rule, a, b, **o)
    def under(name, n, lo, hi, smin, smax, who, sink=.0, foot=.1):       # close to a trunk
        for _ in range(n):
            t = who[r.integers(len(who))]; a, q = r.uniform(0, 6.283), r.uniform(lo, hi); x, z = t[0] + np.cos(a) * q, t[1] + np.sin(a) * q
            if ok(x, z, .3, .9) and at(slope, x, z) < .8 and at(H, x, z) > 1.3: put(name, x, z, smin, smax, sink, foot)
    for a in BENEATH: under(*a[:6], big if a[6] == "big" else trees, *a[7:])
    print({n: len(p) for n, p in plants.items()})

# name, tries, where, size from, to, options
UNDERGROWTH = lambda wood, edge, lawnish: [
    ("fern", 26000, lambda *a: edge(*a) * .55, .7, 1.5, {}),
    ("monstera_wild", 16000, lambda *a: edge(*a) * .30, .7, 1.35, {"gap": 1.6}),
    ("taro", 12000, lambda *a: edge(*a) * .22, .75, 1.5, {"gap": 1.5}),
    ("ixora", 9000, lambda *a: edge(*a) * .10, .8, 1.45, {"gap": 1.7}),
    ("goldflower", 15000, lambda *a: edge(*a) * .16, .7, 1.25, {}),
]
BENEATH = [
    ("mossylog", 46, 2.2, 4.5, .7, 1.25, "big", .12, .8),
    ("mushrooms", 150, .75, 1.5, .5, 1.1, "big", .02, .2),
    ("goldflower", 240, .8, 2.4, .7, 1.1, "all", .02, .15),
]

def main():
    # ---- coast
    big = Image.new("L", (N * 2, N * 2)); c = spline(COAST)
    ImageDraw.Draw(big).polygon([((x + S / 2) * 2, (z + S / 2) * 2) for x, z in c], fill=255)
    land = np.array(big) > 127
    d = (nd.distance_transform_edt(land) - nd.distance_transform_edt(~land))[::2, ::2] / 2
    beach = np.zeros((N, N))
    for x, z, r in BEACH:
        beach = np.maximum(beach, 1 - ss(r * .7, r * 1.25, np.hypot(X - x, Z - z)))
    d += noise(22, 4, 3) * (1.1 + 2.6 * (1 - beach))
    # ---- hills, from a few chosen heights
    ctl = [(0, 0, 9), (0, -20, 9), (22, 0, 9), (-22, 0, 9), (0, 50, 3.5), (120, -92, 21), (132, -40, 17), (130, 10, 14), (104, 40, 6),
           (58, -30, 9), (30, -34, 9), (86, -58, 15), (-62, -78, 9.5), (-60, -104, 22), (-90, -100, 12), (-20, -110, 25), (30, -90, 21),
           (60, -90, 19), (0, -60, 12), (-114, 34, 3.2), (-66, 20, 7), (-140, 30, 1), (-116, -117, 2), (-120, -60, 10), (-120, -20, 8),
           (62, 60, 2.2), (-38, 62, 2.2), (60, 20, 8), (-40, 40, 4), (40, 44, 4), (-90, 56, 2.5), (96, -10, 12), (-90, -30, 10)]
    c3 = np.array(ctl, float)
    f = RBFInterpolator(c3[:, :2], c3[:, 2], kernel="thin_plate_spline", smoothing=2)
    g = np.stack([X[::4, ::4].ravel(), Z[::4, ::4].ravel()], 1)
    hill = nd.zoom(f(g).reshape(X[::4, ::4].shape), N / X[::4, ::4].shape[0], order=1)[:N, :N]
    hill = np.clip(hill, 1.4, 27) + noise(34, 4, 5) * .55
    sandy = np.where(d > 0, np.minimum(d * .075, 1.6) + ss(18, 46, d) * np.maximum(hill - 1.6, 0), np.maximum(d * .085, -4 + d * .06))
    rocky = np.where(d > 0, ss(-1, 9, d) * hill, np.maximum(-1 + d * .7, -7 + d * .05))
    cliffy = 1 + noise(9, 3, 8) * .07
    H = sandy * beach + rocky * cliffy * (1 - beach)
    H = np.maximum(H, -26)
    # ---- the lagoon, with a cliff behind it
    lx, lz = SPOTS["lagoon"]; r = np.hypot((X - lx) / 1.15, Z - lz) + noise(12, 2, 9) * .8
    back = ss(lz + 1, lz - 11, Z + noise(10, 2, 11) * 1.2)
    wall = ss(12.5, 18, r) * 11.5 * back * (1 - ss(26, 48, r))
    around = 1 - ss(16, 32, r)
    H = H * (1 - around) + 10.0 * around + wall * around + np.maximum(0, 9.5 + wall - H) * (1 - around) * back * (wall > 0)
    H = np.where(r < 16, np.minimum(H, 7.2 + 3.0 * ss(6, 15, r)), H)
    # ---- flat places
    def pad(x0, x1, z0, z1, h, soft):
        nonlocal H
        q = np.hypot(np.maximum(0, np.maximum(x0 - X, X - x1)), np.maximum(0, np.maximum(z0 - Z, Z - z1)))
        k = 1 - ss(0, soft, q); H = H * (1 - k) + h * k
    pad(-27, 27, -24, 12, 8.92, 16)
    pad(-21, 21, 21, 30, 5.2, 12)
    pad(-27, 27, -24, 8, 8.92, 6)
    for n, w, h in [("bar", 7, 2.1), ("surf", 7, 2.2), ("lab", 9, 3.2), ("gazebo", 8, 9.0), ("lighthouse", 9, 21), ("cliff", 5, 14), ("bonfire", 6, 1.35)]:
        x, z = SPOTS[n]; pad(x - w * .6, x + w * .6, z - w * .6, z + w * .6, h, w)
    # ---- paths
    lines = {}
    P = np.zeros((N * 2 - 1, N * 2 - 1))
    for i, e in enumerate(EDGES):
        a, b = e.split(); lines[e] = curve(NODES[a], NODES[b], i)
        q = np.round((lines[e] + S / 2) * 2).astype(int); P[q[:, 1], q[:, 0]] = 1
        for t in np.linspace(0, 1, 3)[:-1]:
            mid = lines[e] * (1 - t) + np.roll(lines[e], -1, 0) * t
            q = np.round((mid[:-1] + S / 2) * 2).astype(int); P[q[:, 1], q[:, 0]] = 1
    pd = nd.distance_transform_edt(P == 0) / 2
    k = (1 - ss(1.4, 5, pd[::2, ::2]))[:N, :N]
    for _ in range(3):
        H = H * (1 - k) + nd.gaussian_filter(H, 4) * k
    H = np.where((r > 14) & (r < 40) & (Z > lz - 8), np.maximum(H, 9.4 + ss(14, 20, r) * .55 - ss(30, 40, r) * 6), H)
    # under the house and the terrace the ground lies lower, so no floor touches it
    house = ((np.abs(X) <= 15) & (Z >= -11) & (Z <= 3)) | ((np.abs(X) <= 19) & (Z >= 3) & (Z <= 18))
    H[house] = np.minimum(H[house], 5.6)
    H0, pd0 = H.copy(), pd      # the plants are sown on this and set down on the finished ground, so they keep their places
    # the path round the lagoon stays on its bank
    e = "lagoon lagoon_w"; a, b = (np.array(NODES[n], float) for n in e.split())
    t = np.linspace(0, 1, 48); lines[e] = a + (b - a) * t[:, None] + np.array([.05, 1.0]) * (np.sin(t * np.pi) * 9.4)[:, None]
    P = np.zeros_like(P)
    for L in lines.values():
        for t in np.linspace(0, 1, 5)[:-1]:
            q = np.round((L[:-1] * (1 - t) + L[1:] * t + S / 2) * 2).astype(int); P[q[:, 1], q[:, 0]] = 1
    pd = nd.distance_transform_edt(P == 0) / 2
    k = (1 - ss(1.4, 5, pd[::2, ::2]))[:N, :N] * (np.hypot(X + 65, Z + 60) < 24)
    for _ in range(3):
        H = H * (1 - k) + nd.gaussian_filter(H, 4) * k
    near = np.hypot((X - lx) / 1.15, Z - lz)
    bank = 1 - ss(20, 27, near); q = H - LAGOON          # a clear edge instead of a film of water over half the bank
    H = H + .36 * np.tanh(q * 4.5) * bank
    south = Z > lz - 6
    H = np.where(south & (near < 27), np.maximum(H, LAGOON - .5 - np.maximum(0, 12 - near) * .8 + ss(11.5, 15.5, near) * .85 + ss(15, 17.5, near) * .1), H)
    pad(142.0, 146.0, -94.5, -88.5, 22.6, 4)            # where they stand on the rim above the sea
    pad(-114.5, -111.5, -115.5, -112.5, 1.72, 2.6)      # the daybed at the cove
    # ---- the places that came later
    pad(-1.5, 13.5, -79, -66, 13.9, 9)                  # the red-door house and its yard
    pad(33, 49, -22, -8, 9.6, 6)                        # the kitchen garden
    pad(-128, -113, -42, -30, 9.35, 6)                  # a ledge above the sea for the hot spring
    nodes = dict(NODES, **NEW_NODES)
    P2 = np.zeros_like(P)
    for i, e in enumerate(NEW_EDGES):
        a, b = e.split(); lines[e] = curve(nodes[a], nodes[b], i)
        L = lines[e]
        for t in np.linspace(0, 1, 5)[:-1]:
            q = np.round((L[:-1] * (1 - t) + L[1:] * t + S / 2) * 2).astype(int); P2[q[:, 1], q[:, 0]] = 1
    pd2 = nd.distance_transform_edt(P2 == 0) / 2
    old = ss(1.5, 5, pd[::2, ::2])                      # the older paths keep their height
    k = (1 - ss(1.6, 6, pd2[::2, ::2]))[:N, :N] * old
    for _ in range(4):
        H = H * (1 - k) + nd.gaussian_filter(H, 4) * k
    pad(-128, -113, -42, -30, 9.35, 3)
    pad(-1.5, 13.5, -79, -66, 13.9, 4)
    sx, sz = NEW_SPOTS["spring"]; rs = np.hypot((X - sx) / 1.25, Z - sz)
    H = np.where(rs < 5.5, np.minimum(H, SPRING - .95 + 1.0 * ss(2.9, 4.3, rs)), H)
    # the cliff gets its view: level ground to the edge, then straight down
    side = np.abs(Z - 9.5) - (6 + np.clip(X - 131, 0, 60) * .62) + noise(6, 2, 13) * .5
    rim = 142.5 + noise(7, 2, 17) * .9
    cap = 13.75 - ss(136, 142, X) * .35 - ss(0, 4.5, X - rim) * 17.5 - ss(3, 16, X - rim) * 4
    k = (1 - ss(0, 7, side)) * ss(127, 132, X)
    H = H * (1 - k) + np.minimum(H, cap) * k
    pd = np.minimum(pd, pd2)
    H.astype("<f4").tofile(OUT / "island_h.bin")
    # ---- what covers the ground (twice as fine): R sand, G lawn, B path
    big = lambda a, o=1: nd.zoom(a, (2 * N - 1) / N, order=o)
    H2, d2, b2 = big(H), big(d), big(beach)
    X2, Z2 = big(X), big(Z); nz = noise(7, 3, 21, 2 * N - 1)
    sand = np.clip(ss(3.4, 1.9, H2 + nz * .22) * np.maximum(b2, ss(1.6, .6, H2)), 0, 1)
    q = np.hypot(np.maximum(0, np.abs(X2) - 27), np.maximum(0, np.maximum(-32 - Z2, Z2 - 40)))
    lawn = 1 - ss(2, 9, q + nz * 1.5)
    lawn = np.maximum(lawn, 1 - ss(12, 18, np.hypot(X2 - 58, Z2 + 30) + nz))
    lawn = np.maximum(lawn, 1 - ss(12, 20, np.hypot(X2 - 122, Z2 + 90) + nz * 2))
    lawn = np.maximum(lawn, .9 - ss(8, 14, np.hypot(X2 - 128, Z2 - 9) + nz * 2)) * (1 - sand)
    near2 = np.hypot((X2 - lx) / 1.15, Z2 - lz)
    sand = np.maximum(sand, ss(10.12, 9.86, H2 + nz * .05) * (1 - ss(20, 25, near2)))      # the lagoon has a sandy bed and rim
    lawn = np.maximum(lawn, 1 - ss(9, 13, np.hypot(X2 - 41, Z2 + 15) + nz)) * (1 - sand)
    lawn = np.maximum(lawn, .85 - ss(8, 13, np.hypot(X2 - 6, Z2 + 72) + nz * 2))
    path = 1 - ss(.75, 1.7, pd + nz * .16)
    path *= 1 - sand * .75
    # ---- plants
    Hn, pdn, H, pd = H, pd, H0, pd0
    gy, gx = np.gradient(H); slope = np.hypot(gx, gy)
    at = lambda a, x, z: nd.map_coordinates(a, [[z + S / 2], [x + S / 2]], order=1)[0]
    clear = [("bar", 11), ("surf", 11), ("lab", 11), ("gazebo", 9), ("lighthouse", 9), ("cliff", 9), ("bonfire", 13), ("cove", 9), ("dock", 9), ("beach", 9), ("lagoon", 18)]
    taken = {}
    def free(x, z, r):
        c0 = (int(x // 4), int(z // 4)); w = int(r // 4) + 2
        for i in range(-w, w + 1):
            for j in range(-w, w + 1):
                for (a, b, q) in taken.get((c0[0] + i, c0[1] + j), ()):
                    if (a - x) ** 2 + (b - z) ** 2 < (max(q, r) * .55 + min(q, r) * .3) ** 2: return False
        return True
    plants = {}
    def sow(name, tries, r, rule, smin=.8, smax=1.2, keep=True, pathgap=1.6, sink=.05):
        rows = plants.setdefault(name, [])
        xs, zs = rng.uniform(-155, 155, tries), rng.uniform(-148, 100, tries)
        for x, z in zip(xs, zs):
            h = at(H, x, z)
            if h < .5: continue
            if -29 < x < 29 and -23 < z < 27: continue
            if 10 < x < 21 and 20 < z < 34: continue
            if nd.map_coordinates(pd, [[(z + S / 2) * 2], [(x + S / 2) * 2]], order=1)[0] < pathgap: continue
            if any(np.hypot(x - SPOTS[n][0], z - SPOTS[n][1]) < q for n, q in clear) and keep: continue
            p = rule(x, z, h, at(d, x, z), at(slope, x, z), at(beach, x, z))
            if rng.random() > p: continue
            if keep and not free(x, z, r): continue
            if keep: taken.setdefault((int(x // 4), int(z // 4)), []).append((x, z, r))
            rows.append((x, h - sink - at(slope, x, z) * .25, z, rng.uniform(0, 6.283), rng.uniform(smin, smax)))
    def lawnish(x, z):
        return (abs(x) < 34 and -38 < z < 46) or np.hypot(x - 58, z + 30) < 17 or np.hypot(x - 122, z + 90) < 20 or np.hypot(x - 128, z - 9) < 13
    jungle = lambda x, z, h, d, s, b: (0 if lawnish(x, z) or h < 3 or s > .8 else 1)
    view = lambda x, z: abs(x) < 22 and z > 24         # keep the sea in sight from the terrace
    sow("palm1", 9000, 6.5, lambda x, z, h, d, s, b: 0 if view(x, z) or s > .5 else (.8 if b > .5 and 1.1 < h < 4.5 else (.16 if lawnish(x, z) else .04)), .75, 1.15)
    sow("palm2", 6000, 6, lambda x, z, h, d, s, b: 0 if view(x, z) or s > .5 else (.35 if b > .5 and 1.3 < h < 5 else .05), .8, 1.2)
    sow("jungletree1", 8000, 8.5, lambda *a: jungle(*a) * .5, .55, .95)
    sow("jungletree2", 9000, 5.5, lambda *a: jungle(*a) * .6, .7, 1.1)
    sow("palm3", 16000, 3.6, lambda x, z, h, d, s, b: 0 if view(x, z) or s > .7 or h < 1.6 else (.5 if jungle(x, z, h, d, s, b) else .10), .7, 1.2)
    sow("frangipani", 6000, 4, lambda x, z, h, d, s, b: (.5 if lawnish(x, z) and not view(x, z) else .05) if h > 2.5 and s < .5 else 0, .8, 1.2)
    sow("bananaplant", 16000, 2.4, lambda x, z, h, d, s, b: jungle(x, z, h, d, s, b) * .6, .8, 1.3)
    sow("bamboo", 16000, 3.5, lambda x, z, h, d, s, b: jungle(x, z, h, d, s, b) * (1 if np.hypot(x + 62, z + 78) < 42 else .08), .8, 1.2)
    sow("rock", 6000, 3, lambda x, z, h, d, s, b: .5 if s > .55 else (.05 if h > 1 else .02), .4, 1.3, sink=.35)
    low = lambda x, z, h, d, s, b: 0 if h < 2.2 or s > 1 else (.12 if lawnish(x, z) else 1)
    sow("monstera_wild", 24000, 1.5, lambda *a: low(*a) * .6, .7, 1.4)
    sow("fern", 40000, 1.3, lambda *a: low(*a) * .8, .6, 1.3)
    sow("hibiscus", 14000, 1.9, lambda x, z, h, d, s, b: (.5 if lawnish(x, z) else .12) if h > 2.4 and s < .6 and not (abs(x) < 20 and z > 20 and z < 40) else 0, .7, 1.2)
    sow("beachgrass", 30000, 1.4, lambda x, z, h, d, s, b: .7 if b > .4 and 1.5 < h < 3.4 else 0, .6, 1.3)
    sow("grass_tall", 60000, .5, lambda x, z, h, d, s, b: 0 if h < 2.0 or s > .9 else (0 if lawnish(x, z) else .55), .7, 1.4, keep=False, pathgap=1.0)
    sow("grass_low", 60000, .5, lambda x, z, h, d, s, b: 0 if h < 2.2 or s > .9 else (.0 if abs(x) < 26 and -20 < z < 24 else .5), .6, 1.2, keep=False, pathgap=1.0)
    # ---- set down on the finished ground; nothing grows in the water, on a path, under a floor or in a wall
    H, pd = Hn, pdn
    gy, gx = np.gradient(H); slope = np.hypot(gx, gy)
    built = ROOT / "dev/world/built.json"        # where things stand: game/dev/audit.tscn --what=clear
    built = np.array(json.loads(built.read_text())) if built.exists() else np.zeros((0, 4))
    ring = np.array([(np.cos(a) * f, np.sin(a) * f) for f in (.5, 1.0) for a in np.linspace(0, 2 * np.pi, 8, endpoint=False)] + [(0, 0)])
    for n, rows in plants.items():
        kept, wet, inside = [], 0, 0
        for x, y, z, yaw, sc in rows:
            if in_clearing(x, z, n): continue
            small = n in ("fern", "monstera_wild", "hibiscus", "beachgrass", "grass_tall", "grass_low", "bananaplant")
            if n == "rock":
                if at(slope, x, z) > 1.1 or np.hypot(x - 144, z + 91.5) < 5 or nd.map_coordinates(pd, [[(z + S / 2) * 2], [(x + S / 2) * 2]], order=1)[0] < 2.2: continue
                kept.append((x, at(H, x, z), z, yaw, sc)); continue
            foot = FOOT[n] * sc; low = min(at(H, x + a * foot, z + b * foot) for a, b in ring)
            if np.hypot((x - lx) / 1.15, z - lz) < 26 and low < LAGOON + (.14 if small else .3): wet += 1; continue
            m = .28 if small else .55
            if len(built) and np.any((built[:, 0] - m < x) & (x < built[:, 2] + m) & (built[:, 1] - m < z) & (z < built[:, 3] + m)): inside += 1; continue
            if nd.map_coordinates(pd, [[(z + S / 2) * 2], [(x + S / 2) * 2]], order=1)[0] < 1.0: continue
            kept.append((x, max(low - .03, at(H, x, z) - 1.1), z, yaw, sc))
        print(f"{n:14} {len(rows)} -> {len(kept)}  (water {wet}, buildings {inside})"); plants[n] = kept
    grow(plants, H, pd, d, beach, lines, built)
    # how much shade there is: leaves lie there instead of grass (the fourth part of the mask)
    shade = np.zeros((2 * N - 1, 2 * N - 1))
    for n, w in (("jungletree1", 1.5), ("jungletree2", 1.0), ("palm3", .35), ("palm1", .3), ("palm2", .3), ("bamboo", .8), ("bananaplant", .3)):
        for x, y, z, yaw, sc in plants[n]:
            shade[int(round((z + S / 2) * 2)), int(round((x + S / 2) * 2))] += w * sc
    shade = nd.gaussian_filter(shade, 9) * 9 * 9 * 2 * np.pi
    shade = np.clip(ss(.10, .85, shade + nz * .10) * (1 - .9 * np.clip(lawn, 0, 1)) * (1 - sand), 0, 1)
    mask = np.stack([sand, np.clip(lawn, 0, 1), path, shade], -1)
    Image.fromarray((mask * 255).astype("u1"), "RGBA").save(OUT / "island_mask.bin", "PNG")
    blob, index = b"", {}
    for n, rows in plants.items():
        index[n] = [len(blob) // 20, len(rows)]; blob += np.array(rows, "<f4").reshape(-1, 5).tobytes()
    (OUT / "island_plants.bin").write_bytes(blob)
    SPOTS.update(NEW_SPOTS)
    ground = {n: round(float(at(H, *p)), 2) for n, p in SPOTS.items()}
    steep = max((float(np.abs(np.diff([at(H, *p) for p in L])).max()), e) for e, L in lines.items())
    print("steepest path", steep, "ground", ground)
    json.dump({"size": S, "spots": {n: [p[0], ground[n], p[1]] for n, p in SPOTS.items()},
               "nodes": {n: [p[0], round(float(at(H, *p)), 2), p[1]] for n, p in nodes.items()},
               "lines": {e: [[round(float(a), 2), round(float(b), 2)] for a, b in L[::3].tolist() + [L[-1].tolist()]] for e, L in lines.items()},
               "plants": index}, open(OUT / "island.json", "w"))
    # ---- the map, like an old painted one
    M = 2 * N - 1
    light = np.clip(.78 + (np.gradient(big(nd.gaussian_filter(H, 1)))[1] * -.9 + np.gradient(big(nd.gaussian_filter(H, 1)))[0] * -.9), .45, 1.25)
    col = np.zeros((M, M, 3))
    sea = ss(-14, 0, H2)[..., None]
    col[:] = np.array([38, 104, 122]) * (1 - sea) + np.array([122, 196, 190]) * sea
    dry = (H2 > 0)[..., None]
    leaf = (np.array([92, 132, 78]) + nz[..., None] * 7) * (1 - lawn[..., None]) + np.array([154, 176, 104]) * lawn[..., None]
    leaf = leaf * (1 - sand[..., None]) + np.array([238, 218, 172]) * sand[..., None]
    leaf = leaf * (1 - path[..., None] * .8) + np.array([232, 208, 160]) * path[..., None] * .8
    col = np.where(dry, leaf * light[..., None], col)
    foam = np.exp(-((d2 + 1.5) / 1.3) ** 2)[..., None]; col = col * (1 - foam * .6) + 245 * foam * .6
    im = Image.fromarray(np.clip(col, 0, 255).astype("u1")).filter(ImageFilter.GaussianBlur(.6))
    im.crop((M // 2 - 360, M // 2 - 360, M // 2 + 360, M // 2 + 360)).resize((1080, 1080), Image.LANCZOS).save(ROOT / "game/assets/ui/map.png")   # 360 m across, centre 0,0

if __name__ == "__main__":
    main()

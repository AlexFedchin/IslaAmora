"""Poses that no clip library has: lying in the sun, floating, leaning on the pool's rim. bake.py adds them to human.bin.

A pose is a function of the phase p (0..1, it repeats) that says where the trunk points and where hands and feet are;
elbows and knees are solved. Lengths are in hip heights, facing -Z, y up; her left is -X. The body is let down until it
touches y = 0 (or `at` keeps the hips at a height: in water, on a rim).
    python dev/anim/poses.py       checks them (nothing is written)
"""
import numpy as np
TAU = 2 * np.pi
V = lambda *a: np.array(a, float)
unit = lambda v: v / max(1e-9, np.linalg.norm(v))
UP, FWD = V(0, 1, 0), V(0, 0, -1)

def basis(d, f):
    d = unit(d); f = f - d * (f @ d)
    if np.linalg.norm(f) < 1e-4: f = np.cross(d, V(.3, .5, .8))
    f = unit(f); return np.stack([d, f, np.cross(d, f)], 1)
def turn(d0, f0, d, f): return basis(d, f) @ basis(d0, f0).T
def rot(ax, a):
    x, y, z = unit(np.asarray(ax, float)); c, s = np.cos(a), np.sin(a); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + s * K + (1 - c) * K @ K
def bend(pitch=0, yaw=0, roll=0):       # degrees: forward, to her left, onto her left shoulder; in the frame of the part below
    return rot(UP, np.radians(yaw)) @ rot((1, 0, 0), np.radians(-pitch)) @ rot((0, 0, 1), np.radians(roll))

class Body:
    def __init__(self, names, parent, rest):
        self.n, self.p, self.r = names, parent, rest
    def solve(self, o):
        r = self.r; D, X = {}, {}; at = o.get("at"); X["hips"] = V(0, 0, 0)
        def put(j):
            p = self.p[j]; X[j] = X[p] + D[p] @ (r[j] - r[p])
        D["hips"] = turn(UP, FWD, o.get("up", UP), o.get("front", FWD))
        for j in ("spine", "mid", "chest", "clavL", "clavR", "neck", "head"):
            put(j); D[j] = D[self.p[j]] @ bend(*o.get(j, (0,)))
        for s, m in (("L", -1), ("R", 1)):
            for a, b, c, key in (("arm", "fore", "hand", "hand"), ("thigh", "shin", "foot", "foot")):
                A, B, C = a + s, b + s, c + s; put(A); leg = a == "thigh"; l1, l2 = np.linalg.norm(r[B] - r[A]), np.linalg.norm(r[C] - r[B])
                T, pole = o[key + s][:2]; T = np.asarray(T, float); rel = o.get(key + s + "_from")
                if rel: T = X[rel] + D[rel] @ T                    # measured from a part of her, in its own directions
                d = T - X[A]; L = np.linalg.norm(d); q = np.clip(L, abs(l1 - l2) * 1.02 + 1e-3, (l1 + l2) * .9995); u = unit(d)
                P = np.asarray(pole, float); P = unit(P - u * (P @ u)); ca = np.clip((l1 * l1 + q * q - l2 * l2) / (2 * l1 * q), -1, 1)
                e = X[A] + u * l1 * ca + P * l1 * np.sqrt(1 - ca * ca); w = X[A] + u * q; d1, d2 = unit(e - X[A]), unit(w - e)
                if L > (l1 + l2) * 1.03: self.far = max(self.far, L - l1 - l2)
                f1 = (P if leg else -P); f1 = unit(f1 - d1 * (f1 @ d1)); ax = np.cross(d1, f1); f2 = np.cross(ax, d2)
                D[A] = turn(r[B] - r[A], FWD, d1, f1); D[B] = turn(r[C] - r[B], FWD, d2, f2); put(B); put(C)
                if leg:
                    D[C] = D[B] @ rot((1, 0, 0), -np.radians(o.get("point" + s, 20)))
                    if "sole" + s in o: D[C] = turn(FWD, UP, *[np.asarray(v, float) for v in o["sole" + s]])
                    D["toe" + s] = D[C] @ rot((1, 0, 0), np.radians(0)); put("toe" + s)
                elif len(o[key + s]) > 2:                            # which way the fingers and the palm point
                    h, palm = (np.asarray(v, float) for v in o[key + s][2:4])
                    if o.get(key + s + "_from") and o.get("palm_too"): h, palm = D[rel] @ h, D[rel] @ palm
                    D[C] = turn(V(m, 0, 0), -UP, h, palm)
                    R = D[B].T @ D[C]; q0 = np.arctan2(R[2, 1] - R[1, 2], R[1, 1] + R[2, 2]); D[B] = D[B] @ rot((1, 0, 0), q0 * .5)      # the forearm shares the twist
                else: D[C] = D[B] @ rot((0, 0, 1), np.radians(m * -8))
        thick = {"hips": .115, "spine": .10, "mid": .10, "clav": .05, "chest": .115, "neck": .06, "head": .09, "fore": .035, "hand": .02, "shin": .05, "foot": .045, "toe": .02, "arm": .05, "thigh": .07}
        no = set(o.get("ignore", ())); no |= {"mid"} if "spine" in no else set(); no |= {"clavL", "clavR"} if "chest" in no else set()
        low = min(X[j][1] - thick[j.rstrip("LR") if j[-1] in "LR" else j] for j in self.n if j not in no)
        y = -low if at is None else at
        return D, V(0, y, 0) + V(*o.get("shift", (0, 0, 0)))

S = lambda p, k=1, a=0: np.sin(TAU * (p * k + a))
def lying(p):                    # on her back, the feet towards -Z
    return dict(up=V(0, .03, 1), front=V(0, 1, -.03), chest=(-2 + 1.2 * S(p, 2),))
POSES = {}
def pose(name, dur):
    def reg(f): POSES[name] = (dur, f); return f
    return reg

@pose("sun-back", 9)             # her left hand under her head, the right one on her belly
def _(p):
    k = S(p); return dict(lying(p), neck=(10,), head=(10, 6 + 2 * S(p, 1, .2)), ignore=("handL", "handR", "head", "neck", "foreL"),
        handL=(V(.02, .10, .13), V(-1, -.25, .25), V(1, -.05, .12), V(0, 1, -.1)), handL_from="head", palm_too=False,
        handR=(V(.05, .15, .13), V(1, -.35, .1), V(-.95, .0, -.3), V(0, -1, .05)), handR_from=None,
        footL=(V(-.085, -.06, -.95), V(-.05, 1, 0)), pointL=38, footR=(V(.06, -.05, -.50), V(-.05 + .02 * k, 1, -.2)), soleR=(V(.03, -.12, -1), V(0, 1, -.12)))

@pose("sun-recline", 9)          # on a lounger with its back up
def _(p):
    k = S(p); return dict(up=V(0, .50, .86), front=V(0, .86, -.50), spine=(5,), chest=(4 + 1.2 * S(p, 2),), neck=(12,), head=(8, -8 + 5 * S(p, 1, .3)), ignore=("chest", "neck", "head", "spine", "handL", "handR", "armL", "armR", "foreL", "foreR"),
        handL=(V(-.13, .16, -.16), V(-1, -.1, .2), V(.75, -.1, -.6), V(0, -1, 0)), handR=(V(.33, .02, .02), V(1, -.1, .4), V(.1, -.25, -1), V(0, -1, 0)),
        footL=(V(-.09, -.05, -.95), V(-.1, 1, 0)), pointL=35, footR=(V(.07, -.05, -.52 + .01 * k), V(-.10 + .05 * k, 1, -.2)), soleR=(V(0, -.12, -1), V(0, 1, -.12)))

@pose("sun-front", 6)            # on her stomach, up on her elbows, the feet in the air
def _(p):
    a = S(p); return dict(up=V(0, .06, -1), front=V(0, -1, -.06), spine=(-19,), mid=(-15,), chest=(-14 + .6 * S(p, 2),), neck=(-10,), head=(-8, 3 * S(p, 1, .1)), ignore=("handL", "handR", "foreL", "foreR", "footL", "footR", "toeL", "toeR"),
        handL=(V(-.03, -.09, -.80), V(-.6, -1, .3), V(.8, .0, -.6), V(0, -1, 0)), handR=(V(.05, -.07, -.72), V(.6, -1, .3), V(-.9, .0, -.45), V(0, -1, 0)),
        footL=(V(-.10, .37, .53 + .03 * a), V(-.05, -1, .1)), pointL=45, footR=(V(.10, .42, .43 - .03 * a), V(.05, -1, .1)), pointR=45)

@pose("sun-side", 9)             # on her right side, the head in her hand; the upper knee in front of the lower one
def _(p):
    k = S(p); return dict(up=V(1, .06, .05), front=V(.05, .06, -1), spine=(4, 0, 14), chest=(3 + .6 * S(p, 2), 0, 17), neck=(6, 0, 10), head=(4, 2 * k, 8), ignore=("handL", "foreR"),
        handR=(V(.10, -.02, -.04), V(.25, -1, -.35), V(-.2, .9, .3), V(-.9, .1, .3)), handR_from="head", palm_too=False,
        handL=(V(.33, -.09, -.34), V(-.4, .6, -.3), V(.75, -.1, -.6), V(0, -1, 0)),
        footR=(V(-.90, -.07, .06), V(.05, .1, -1)), pointR=38, footL=(V(-.70, .0, .02), V(.12, .28, -1)), pointL=38)

@pose("lean-hands", 8)           # sitting on the ground, leaning back on her hands
def _(p):
    k = S(p); return dict(up=V(0, 1, .42), front=V(0, .42, -1), spine=(-3,), chest=(-7 + S(p, 2),), neck=(6,), head=(8, 7 * S(p, 1, .2), 5),
        handL=(V(-.27, -.09, .38), V(-.4, .1, 1), V(-.3, -.12, 1), V(0, -1, -.1)), handR=(V(.27, -.09, .38), V(.4, .1, 1), V(.3, -.12, 1), V(0, -1, -.1)),
        footL=(V(-.02, -.05, -.93), V(-.1, 1, 0)), pointL=38, footR=(V(.03, -.06, -.54), V(-.42 + .05 * k, 1, 0)), soleR=(V(-.12, -.1, -1), V(0, 1, -.1)))

@pose("hug-knees", 8)            # upright, the arms round her shins, room between chest and thighs
def _(p):
    k = S(p); return dict(up=V(0, 1, .22), front=V(0, .22, -1), spine=(12,), mid=(6,), chest=(10 + .8 * S(p, 2),), neck=(-2,), head=(-4, 5 * k, 5),
        handL=(V(.10, .25, -.62), V(-1, -.2, .1), V(1, -.12, .1), V(0, 0, 1)), handR=(V(-.08, .18, -.63), V(1, -.2, .1), V(-1, -.1, .1), V(0, 0, 1)),
        footL=(V(-.055, .025, -.53), V(0, 1, -.2)), soleL=(V(-.04, -.1, -1), V(0, 1, -.1)), footR=(V(.055, .025, -.55), V(0, 1, -.2)), soleR=(V(.04, -.1, -1), V(0, 1, -.1)))

@pose("float-back", 10)          # hips at the water line
def _(p):
    k, m = S(p), S(p, 1, .25); return dict(at=1 - .93 + .012 * k, up=V(.02 * m, .10, 1), front=V(0, 1, -.10), spine=(-3,), chest=(-4 + 1.5 * S(p, 2),), neck=(4,), head=(2, 6 * m),
        handL=(V(-.56, .06 + .03 * k, .60 + .06 * m), V(0, -1, -.3), V(-1, .1, -.2 + .2 * m), V(0, .7, -.5)), handR=(V(.56, .06 - .03 * k, .60 - .06 * m), V(0, -1, -.3), V(1, .1, -.2 - .2 * m), V(0, .7, -.5)),
        footL=(V(-.13, -.10 + .05 * m, -.92), V(-.2, 1, 0)), pointL=45, footR=(V(.15, -.12 - .05 * m, -.90), V(.2, 1, 0)), pointR=45)

@pose("edge-arms", 6)            # in the water, her arms folded on the rim (the rim is at y = 0, she is in front of it, at +Z)
def _(p):
    a, b, k = S(p), S(p, 1, .5), S(p, 1, .2); return dict(at=-.50 + .006 * k, shift=(0, 0, .42), up=V(0, .90, -.44), front=V(0, -.44, -.90), spine=(3,), chest=(5 + S(p, 2),), neck=(-10,), head=(-16, 5 * k, 9),
        handL=(V(.14, .545, -.52), V(-1, -.1, .3), V(1, 0, -.15), V(0, -1, 0)), handR=(V(-.12, .575, -.48), V(1, -.1, .3), V(-1, 0, -.1), V(0, -1, 0)),
        footL=(V(-.09, -.42 + .10 * a, .68 + .04 * a), V(0, -.7, -.6)), pointL=50, footR=(V(.09, -.42 + .10 * b, .68 + .04 * b), V(0, -.7, -.6)), pointR=50)

@pose("sit-rim", 7)              # on the rim, the legs in the water, the hands beside her (the rim is at y = 0)
def _(p):
    a, b, k = S(p), S(p, 1, .45), S(p, 1, .1); return dict(at=.150, up=V(0, 1, .34), front=V(0, .34, -1), spine=(0,), chest=(-2 + S(p, 2),), neck=(6,), head=(9, 8 * k, 4),
        handL=(V(-.27, -.125, .33), V(-.4, .1, 1), V(-.45, -.10, 1), V(0, -1, -.1)), handR=(V(.27, -.125, .33), V(.4, .1, 1), V(.45, -.10, 1), V(0, -1, -.1)),
        footL=(V(-.02, -.50 + .02 * a, -.40 - .09 * a), V(.14, .4, -1)), pointL=25, footR=(V(.09, -.50 + .02 * b, -.40 - .09 * b), V(-.10, .4, -1)), pointR=25)

@pose("sitting-piano", 8)        # on a piano bench (its seat is 0.45 high, the floor at y = 0), the hands on the keys
def _(p):
    tap = lambda k, a: max(0, S(p, k, a)) ** 2
    lx, rx = -.17 + .05 * S(p, 1, .1), .16 + .08 * S(p, 1, .55); ly, ry = .325 + .022 * tap(8, 0), .325 + .022 * tap(12, .3)
    return dict(at=.450, up=V(.02 * S(p, 1, .4), 1, -.05 - .02 * S(p, 2)), front=V(0, -.05, -1), spine=(3,), chest=(5 + 2 * S(p, 2, .1), 2 * S(p), 2 * S(p, 1, .4)), neck=(6,), head=(10 + 3 * S(p, 2, .2), 6 * S(p, 1, .3), 3 * S(p, 1, .6)),
        handL=(V(lx, ly, -.36), V(-.7, -1, .5), V(.06, -.12 - .1 * tap(8, 0), -1), V(0, -1, .1)), handR=(V(rx, ry, -.36), V(.7, -1, .5), V(-.06, -.12 - .1 * tap(12, .3), -1), V(0, -1, .1)),
        footL=(V(-.10, -.405, -.36), V(-.1, .3, -1)), soleL=(V(-.12, 0, -1), UP), footR=(V(.09, -.405 + .012 * tap(4, 0), -.46), V(.1, .3, -1)), soleR=(V(.08, .06 * tap(4, 0), -1), UP))

@pose("hip-stand", 7)            # the weight on her right leg, a hand on her hip
def _(p):
    k = S(p); return dict(up=V(-.10 - .008 * k, 1, 0), front=V(.04, 0, -1), spine=(-1, 0, -4), chest=(1 + S(p, 2), 4, -5), neck=(3,), head=(1, 4 * k, 5), ignore=(),
        handR=(V(.225, .05, -.02), V(1, .1, .55), V(-.45, -.35, -.8), V(-1, 0, .2)), handL=(V(-.27, -.08, -.10 + .01 * k), V(-.3, .1, 1), V(-.05, -1, -.25), V(1, 0, 0)),
        footR=(V(.055, -.915, .02), V(.1, 0, -1)), soleR=(V(.18, 0, -1), UP), footL=(V(-.15, -.905, -.10), V(-.25, 0, -1)), soleL=(V(-.40, -.03, -1), UP))

FEET = dict(footL=(V(-.13, -.905, -.07), V(-.2, 0, -1)), soleL=(V(-.32, 0, -1), UP), footR=(V(.075, -.912, .02), V(.1, 0, -1)), soleR=(V(.16, 0, -1), UP))
OTHER = dict(footL=(V(-.075, -.912, .02), V(-.1, 0, -1)), soleL=(V(-.16, 0, -1), UP), footR=(V(.14, -.905, -.08), V(.2, 0, -1)), soleR=(V(.34, 0, -1), UP))
@pose("hip-easy", 8)             # both arms down, the weight on her left leg
def _(p):
    k = S(p); return dict(OTHER, up=V(.07 + .01 * k, 1, 0), front=V(-.03, 0, -1), spine=(-1, 0, 3), chest=(1 + S(p, 2), -3, 4), neck=(3,), head=(1, 5 * S(p, 1, .3), -4),
        handL=(V(-.30, -.08, -.05 + .01 * k), V(-.3, .1, 1), V(-.02, -1, -.22), V(1, 0, 0)), handR=(V(.31, -.08, -.03 + .01 * k), V(.3, .1, 1), V(.02, -1, -.15), V(-1, 0, 0)))

@pose("hip-clasp", 8)            # her hands together in front of her
def _(p):
    k = S(p); return dict(FEET, up=V(-.06 - .008 * k, 1, 0), front=V(.02, 0, -1), spine=(0, 0, -2), chest=(1 + S(p, 2), 2, -4), neck=(3,), head=(2, 4 * k, 5),
        handL=(V(-.045, .0, -.30), V(-1, -.2, .45), V(.62, -.75, -.12), V(.1, .1, 1)), handR=(V(.045, .01, -.33), V(1, -.2, .45), V(-.62, -.75, -.05), V(-.1, .1, 1)))

@pose("hip-behind", 5)           # her hands behind her back, swaying a little
def _(p):
    k = S(p); return dict(FEET, up=V(-.03 - .03 * k, 1, .01), front=V(.05 * k, 0, -1), spine=(-2, 0, 1.5 * k), chest=(-2 + S(p, 2), 4 * k, 2.5 * k), neck=(4,), head=(3, -4 * k, 6),
        handL=(V(-.05, .03, .20), V(-1, .1, .35), V(.6, -.75, .1), V(-.1, 0, 1)), handR=(V(.05, .05, .225), V(1, .1, .35), V(-.6, -.75, .1), V(.1, 0, 1)))

@pose("hip-elbow", 9)            # her right hand holds her left elbow
def _(p):
    k = S(p); return dict(OTHER, up=V(.05 + .008 * k, 1, 0), front=V(-.02, 0, -1), spine=(1, 0, 2), chest=(2 + S(p, 2), 0, 3), neck=(3,), head=(4, 5 * k, -7),
        handL=(V(-.30, -.08, -.10), V(-.4, .1, 1), V(-.02, -1, -.2), V(1, 0, .1)), handR=(V(-.11, .19, -.22), V(1, -.8, -.3), V(-1, .05, .32), V(-.25, -.1, 1)))

@pose("water-stand", 6)          # up to the waist: the hands play on the surface
def _(p):
    k, m = S(p), S(p, 1, .25); return dict(up=V(.02 * k, 1, .02), front=FWD, spine=(1, 3 * k), chest=(2 + S(p, 2), 4 * k), neck=(2,), head=(2, -6 * k, 3),
        handL=(V(-.42 - .05 * k, .12, -.22 + .10 * m), V(-.6, -.6, .8), V(-.55, .05, -1), V(0, -1, 0)), handR=(V(.42 - .05 * k, .12, -.22 - .10 * m), V(.6, -.6, .8), V(.55, .05, -1), V(0, -1, 0)),
        footL=(V(-.12, -.90, .04), V(-.1, 0, -1)), soleL=(V(-.15, 0, -1), UP), footR=(V(.12, -.90, -.04), V(.1, 0, -1)), soleR=(V(.15, 0, -1), UP))

@pose("sunscreen", 6)            # her right hand goes up and down her left forearm, which she holds across in front of her, so that no arm has to cross her chest
def _(p):
    q = .5 - .5 * np.cos(TAU * p); W = V(-.07, .21, -.36); E = V(-.24, .22, -.13); g = W + (E - W) * (-.12 + q * .62)
    return dict(up=UP, front=V(-.04, 0, -1), spine=(1,), chest=(1, 2, 0), neck=(7, 5), head=(12, 8 - 3 * q, 2),
        handL=(W, V(-1, -1, .3), V(.55, .04, -.83), V(.1, -1, 0)), handR=(g + V(.080, .045, .01), V(1, -.7, .1), V(-.95, -.12, -.25), V(-.1, -1, .05)),
        footL=(V(-.09, -.905, -.05), V(-.1, 0, -1)), soleL=(V(-.15, 0, -1), UP), footR=(V(.075, -.905, .03), V(.05, 0, -1)), soleR=(V(.12, 0, -1), UP))

@pose("hair", 3.2)               # a hand through her wet hair (once)
def _(p):
    q = np.sin(np.pi * np.clip(p, 0, 1)) ** 1.2; low, top = V(.27, -.06, -.06), V(.14, .86, -.02 + .14 * np.clip(p * 1.6 - .5, 0, 1)); t = np.radians(-80 + 205 * q)
    return dict(up=V(-.03, 1, 0), front=FWD, chest=(1 - 3 * q, 0, -3 * q), neck=(2,), head=(-5 * q, -10 * q, -8 * q),
        handR=(low * (1 - q) + top * q + V(.24, 0, -.10) * np.sin(np.pi * q) * .8, V(1, -.2 + .5 * q, -.1), unit(V(-.35 * q, np.sin(t), -np.cos(t))), unit(V(-1, 0, 0) * (1 - q) + V(-.45 * q, np.cos(t) * q, np.sin(t) * q))),
        handL=(V(-.27, -.08, -.06), V(-.3, .1, 1), V(-.05, -1, -.2), V(1, 0, 0)),
        footL=(V(-.11, -.905, -.05), V(-.2, 0, -1)), soleL=(V(-.25, 0, -1), UP), footR=(V(.10, -.905, .03), V(.1, 0, -1)), soleR=(V(.15, 0, -1), UP))

ONCE = {"hair"}
def frames(names, parent, rest, mquat, fps=30):
    """name -> (seconds, frames as in human.bin, repeats)"""
    B = Body(names, parent, rest); out = {}
    for nm, (dur, f) in POSES.items():
        n = round(dur * fps) + 1; F = np.zeros((n, len(names) * 4 + 3)); B.far = 0
        for i in range(n):
            o = f(i / (n - 1)); D, y = B.solve(o)
            for k, j in enumerate(names):
                q = mquat(D[parent[j]].T @ D[j] if parent[j] else D[j]); F[i, k * 4:k * 4 + 4] = -q if i and F[i - 1, k * 4:k * 4 + 4] @ q < 0 else q
            F[i, -3:] = y - V(0, 1, 0)
        step = np.abs(np.diff(F, axis=0)).max(); print("pose", nm, n, "hips at", round(y[1], 2), "" if B.far < .02 else f"OUT OF REACH by {B.far:.2f}", "" if step < .08 else f"JUMPS {step:.2f}")
        out[nm] = (dur, F, nm not in ONCE)
    return out

"""How the legs are carried in a file of clips, on each woman: python dev/motion/stance.py <file.bin> [clip,clip]"""
import json, struct, sys, numpy as np, take as T
def load(f):
    d = open(f, "rb").read(); n = struct.unpack("<I", d[:4])[0]; h = json.loads(d[4:4+n]); js = h["joints"]; w = len(js)*4+3; A = np.frombuffer(d[4+n:], "<i2").reshape(-1, w)/32767; o = {}
    for c, k in h["clips"].items():
        F = A[k["at"]:k["at"]+k["n"]]; q = np.zeros((k["n"], len(T.N), 4)); q[..., 3] = 1
        for j, m in enumerate(js):
            if m in T.I: q[:, T.I[m]] = F[:, j*4:j*4+4]
        o[c] = q/np.linalg.norm(q, axis=-1, keepdims=True), F[:, -3:]*4, k.get("speed", 0)
    return o
def legs(q, hip, who):
    r, fx, st = T.body(who); G, X = T.fk(q, hip, r, fx, st); x = lambda n: X[:-1, T.I[n]]; on = T.stance(X, st); o = {}
    o["ankles apart, standing"] = (x("footR")[on[1], 0].mean() - x("footL")[on[0], 0].mean())*100
    o["knees apart"] = (x("shinR")[:, 0] - x("shinL")[:, 0]).mean()*100; o["hip joints"] = (r[T.I["thighR"], 0]-r[T.I["thighL"], 0])*100
    out = []; toe = []
    for S, m, s in (("L", -1, 0), ("R", 1, 1)):
        a, b, c = x("thigh"+S), x("shin"+S), x("foot"+S); u = (b-a)[:, 1]/(c-a)[:, 1]; out.append(m*(b[:, 0]-(a+(c-a)*u[:, None])[:, 0])[on[s]].mean()*100); t = x("toe"+S)-c; rt = r[T.I["toe"+S]]-r[T.I["foot"+S]]
        toe.append(np.degrees(m*np.arctan2(t[:, 0], -t[:, 2]))[on[s]].mean())
    o["knee out of line"] = np.mean(out); o["toes out"] = np.mean(toe)
    o["hips against chest, sideways"] = np.ptp(x("hips")[:, 0]-x("chest")[:, 0])*100; o["head sideways"] = np.ptp(x("head")[:, 0])*100
    return o
if __name__ == "__main__":
    for c, (q, h, _) in load(sys.argv[1]).items():
        if len(sys.argv) < 3 or c in sys.argv[2].split(","):
            for w in ("freya", "marisol"): print(c, w, "  ".join(f"{k} {v:.1f}" for k, v in legs(q, h, w).items()))

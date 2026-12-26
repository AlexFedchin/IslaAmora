"""Faces for the recorded lines, without animating anything by hand.

  <voxcpm venv>/python voice/lips.py [all|pack]      new recordings only, everything again, or only what is ready -> game/assets/lips.bin

NVIDIA Audio2Face-3D v2.3.1 "Claire" (NVIDIA Open Model License; downloaded to tools/a2f/v2 by this script) hears half a
second around each frame and says how the skin of a face moves. That is solved into the 52 standard (ARKit) expressions,
the same ones build.py puts on every head as a_<name>. The words in brackets in the script set the emotion.
File: "LIPS", length of the header, header (json: fps, names, lines {key: [first frame, frames]}), then gzipped bytes, names per frame.
"""
import gzip, json, os, re, struct, subprocess, sys, urllib.request
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path.insert(0, HERE)
from bake_vo import lines, key, OUT, FFMPEG
NET = os.path.join(ROOT, "tools", "a2f", "v2"); FILE = os.path.join(ROOT, "game", "assets", "lips.bin"); CACHE = os.path.join(ROOT, "tools", "a2f", "lines")
URL = "https://huggingface.co/nvidia/Audio2Face-3D-v2.3.1-Claire/resolve/main/"
FPS, SR, WIN = 30, 16000, 8320
EMO = ["amazement", "anger", "cheekiness", "disgust", "fear", "grief", "joy", "outofbreath", "pain", "sadness"]
MOOD = {"laugh": dict(joy=1.0), "giggl": dict(joy=.9), "grin": dict(joy=.7, cheekiness=.3), "excite": dict(joy=.7, amazement=.3), "delight": dict(joy=.8), "cheer": dict(joy=.6), "happy": dict(joy=.6), "bright": dict(joy=.5),
        "teas": dict(cheekiness=.8), "cheek": dict(cheekiness=.9), "smirk": dict(cheekiness=.8), "sly": dict(cheekiness=.8), "wicked": dict(cheekiness=.9), "flirt": dict(cheekiness=.6, joy=.2), "playful": dict(cheekiness=.6, joy=.3), "amused": dict(cheekiness=.4, joy=.3), "dry": dict(cheekiness=.35), "wry": dict(cheekiness=.4),
        "warm": dict(joy=.35), "tender": dict(joy=.25), "smil": dict(joy=.45), "pleased": dict(joy=.4), "surpris": dict(amazement=.7), "gasp": dict(amazement=.8), "wonder": dict(amazement=.4), "awe": dict(amazement=.5),
        "sad": dict(sadness=.6), "tear": dict(sadness=.5), "break": dict(grief=.4), "hurt": dict(sadness=.5, pain=.2), "failing": dict(grief=.4), "giving way": dict(grief=.4), "worr": dict(fear=.35), "nervous": dict(fear=.3), "scared": dict(fear=.5), "trembl": dict(fear=.3, sadness=.2),
        "angry": dict(anger=.7), "annoy": dict(anger=.4), "cross": dict(anger=.5), "sharp": dict(anger=.3), "tense": dict(fear=.25, anger=.15), "breathless": dict(outofbreath=.7), "panting": dict(outofbreath=.8), "out of breath": dict(outofbreath=.8), "wistful": dict(sadness=.25)}
# how much of each expression to keep; what the game does itself (eyes, blinks) is left out
KEEP = {"jawOpen": 1.0, "mouthClose": 1.0, "mouthFunnel": 1.0, "mouthPucker": 1.0, "mouthLeft": .8, "mouthRight": .8, "mouthSmileLeft": .9, "mouthSmileRight": .9, "mouthFrownLeft": .8, "mouthFrownRight": .8,
        "mouthDimpleLeft": .9, "mouthDimpleRight": .9, "mouthStretchLeft": .9, "mouthStretchRight": .9, "mouthRollLower": 1.0, "mouthRollUpper": 1.0, "mouthShrugLower": 1.0, "mouthShrugUpper": 1.0, "mouthPressLeft": 1.0, "mouthPressRight": 1.0,
        "mouthLowerDownLeft": 1.0, "mouthLowerDownRight": 1.0, "mouthUpperUpLeft": .9, "mouthUpperUpRight": .9, "cheekPuff": .8, "cheekSquintLeft": 1.0, "cheekSquintRight": 1.0, "noseSneerLeft": .7, "noseSneerRight": .7,
        "browDownLeft": .8, "browDownRight": .8, "browInnerUp": 1.0, "browOuterUpLeft": 1.0, "browOuterUpRight": 1.0, "eyeSquintLeft": .8, "eyeSquintRight": .8, "eyeWideLeft": .8, "eyeWideRight": .8}
NAMES = list(KEEP)

def emotion(how):
    how = how.lower(); e = np.zeros(10, np.float32)
    for k, v in MOOD.items():
        if k in how:
            for n, x in v.items(): e[EMO.index(n)] = max(e[EMO.index(n)], x)
    return e / max(1.0, e.sum())

def fetch():
    os.makedirs(NET, exist_ok=True)
    for f in ("network.onnx", "model_data.npz", "bs_skin.npz", "implicit_emo_db.npz", "model_config.json"):
        if not os.path.exists(os.path.join(NET, f)): print("downloading", f, flush=True); urllib.request.urlretrieve(URL + f, os.path.join(NET, f))

class Face:
    def __init__(self):
        import onnxruntime as ort
        o = ort.SessionOptions(); o.log_severity_level = 3
        self.s = ort.InferenceSession(os.path.join(NET, "network.onnx"), o, providers=[p for p in ("CUDAExecutionProvider", "CPUExecutionProvider") if p in ort.get_available_providers()])
        bs, md, db = (np.load(os.path.join(NET, f + ".npz")) for f in ("bs_skin", "model_data", "implicit_emo_db"))
        c = json.load(open(os.path.join(NET, "model_config.json")))["config"]
        i = [n.decode() if isinstance(n, bytes) else str(n) for n in db["emo_spec_names"]].index(c["source_shot"]); self.imp = db["emo_db"][db["emo_spec_start"][i] + c["source_frame"]]
        m = bs["frontalMask"]; M = md["shapes_matrix_skin"][:, m].reshape(140, -1)
        # every expression that could explain the movement takes part in the solution; only those in KEEP are written
        self.all = NAMES + ["eyeBlinkLeft", "eyeBlinkRight", "jawForward", "jawLeft", "jawRight", "eyeLookUpLeft", "eyeLookUpRight"]
        B = np.stack([bs[n][m].ravel() for n in self.all]); self.A = B @ B.T; self.C = B @ M.T
        pair = np.zeros_like(self.A); s = np.trace(self.A) / len(self.A)
        for a, n in enumerate(self.all):                    # left and right go together (loosely: a crooked smile is allowed)
            if n.endswith("Left") and n != "mouthLeft" and n != "jawLeft":
                b = self.all.index(n[:-4] + "Right"); pair[a, a] += 1; pair[b, b] += 1; pair[a, b] -= 1; pair[b, a] -= 1
        self.A = self.A + np.eye(len(self.A)) * s * .012 + pair * s * .05; self.l1 = s * .004
        r = self.s.run(["result"], {"input": np.zeros((1, 1, WIN), np.float32), "emotion": np.concatenate([self.imp, np.zeros(10)])[None, None].astype(np.float32)})[0].reshape(-1)
        self.c0 = -(self.C @ r[:140])                       # its silent, unmoved face is the zero

    def __call__(self, wav, emo):
        n = int(np.ceil(len(wav) / SR * FPS)) + 1; pad = np.concatenate([np.zeros(WIN // 2, np.float32), wav, np.zeros(WIN, np.float32)])
        X = np.stack([pad[t:t + WIN] for t in (np.arange(n) * SR // FPS)])[:, None]; E = np.tile(np.concatenate([self.imp, emo]), (n, 1))[:, None].astype(np.float32)
        r = np.concatenate([self.s.run(["result"], {"input": X[i:i + 32], "emotion": E[i:i + 32]})[0] for i in range(0, n, 32)]).reshape(n, -1)
        b = r[:, :140] @ self.C.T + self.c0 - self.l1; w = np.zeros_like(b); d = np.diag(self.A)
        for _ in range(80):                                  # least squares with every weight between 0 and 1
            for j in range(len(d)): w[:, j] = np.clip(w[:, j] + (b[:, j] - w @ self.A[j]) / d[j], 0, 1)
        k = np.array([.22, .56, .22]); q = np.pad(w, ((1, 1), (0, 0)), "edge"); w = q[:-2] * k[0] + q[1:-1] * k[1] + q[2:] * k[2]
        return w[:, :len(NAMES)] * np.array([KEEP[x] for x in NAMES])

def read(f):
    b = subprocess.run([FFMPEG, "-loglevel", "error", "-i", f, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], stdout=subprocess.PIPE, check=True).stdout
    a = np.frombuffer(b, np.float32); return a / max(.05, np.abs(a).max()) * .7

def main():
    os.makedirs(CACHE, exist_ok=True); face = None; idx, out, at, new = {}, [], 0, 0; L = [x for x in lines() if os.path.exists(os.path.join(OUT, f"{x[0]}_{key(x[0], x[2])}.ogg"))]
    for i, (v, how, s) in enumerate(L):
        k = f"{v}_{key(v, s)}"; f = os.path.join(CACHE, k + ".npy"); ogg = os.path.join(OUT, k + ".ogg")
        if "pack" in sys.argv:
            if not os.path.exists(f): continue
        elif "all" in sys.argv or not os.path.exists(f) or os.path.getmtime(f) < os.path.getmtime(ogg):
            if face is None: fetch(); face = Face()
            np.save(f, np.round(face(read(ogg), emotion(how)) * 255).astype(np.uint8)); new += 1
            if new % 50 == 0: print(f"{i + 1}/{len(L)} {k}", flush=True)
        a = np.load(f); idx[k] = [at, len(a)]; at += len(a); out.append(a)
    A = np.concatenate(out); head = json.dumps({"fps": FPS, "names": NAMES, "frames": at, "lines": idx}, separators=(",", ":")).encode(); z = gzip.compress(A.tobytes(), 9, mtime=0)
    open(FILE, "wb").write(b"LIPS" + struct.pack("<I", len(head)) + head + z)
    print(f"{len(L)} lines ({new} new), {at / FPS / 60:.1f} minutes, {os.path.getsize(FILE) / 1e6:.2f} MB")
    print("mostly used:", " ".join(f"{n}:{A[:, j].mean() / 255:.2f}/{np.quantile(A[:, j], .98) / 255:.2f}" for j, n in enumerate(NAMES)))

if __name__ == "__main__": main()

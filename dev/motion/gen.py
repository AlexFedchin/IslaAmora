"""Words to movement: NVIDIA Kimodo, on this PC. Writes takes, nothing in the game.

    tools/motion/kimodo-venv/Scripts/python dev/motion/gen.py <name> "A woman walks slowly ..." [--seconds 8] [--speed 0.95] [--samples 6] [--seed 1]

--speed      walks straight ahead at this many metres a second (left out: she goes where the words take her)
--samples    how many variations; take.py measures them and picks
--hold       full=hug-knees:0,3,6: at these seconds she is as in that pose of dev/anim/poses.py; hands=, feet=, left=, right=: only that part
--list       makes everything in a file like prompts.txt (or only the names given)
--blank      no words, only the path: works without the text encoder (a gated model, see docs/ANIMATION.md)
Needs about 1.5 GB of graphics memory. The words are read on the processor and remembered in tools/motion/words, so the
16 GB encoder is loaded only for a sentence it hasn't seen.
"""
import argparse, datetime, gc, hashlib, json, os, pathlib, time, warnings
warnings.filterwarnings("ignore")
os.environ.setdefault("TEXT_ENCODER_DEVICE", "cpu")
os.environ.setdefault("TEXT_ENCODER_MODE", "local")
os.environ.setdefault("HF_HUB_DISABLE_XET", "1")
import numpy as np, torch
from kimodo import load_model
from kimodo.constraints import load_constraints_lst
ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
MODEL, FPS = "Kimodo-SOMA-RP-v1.2", 30
WORDS = ROOT / "tools/motion/words"

class Words:
    """The text encoder, loaded only if a sentence is new."""
    real = None
    def __init__(self, blank): self.blank = blank
    def one(self, s):
        if self.blank or not s.strip():
            return torch.zeros(1, 4096)
        f = WORDS / (hashlib.sha1(s.encode()).hexdigest()[:16] + ".npy")
        if not f.exists():
            if Words.real is None:
                from kimodo.model.load_model import _build_local_text_encoder_conf
                from kimodo.model.loading import instantiate_from_dict
                Words.real = instantiate_from_dict(_build_local_text_encoder_conf())
            WORDS.mkdir(parents=True, exist_ok=True)
            np.save(f, Words.real(s)[0].float().cpu().numpy())
        return torch.from_numpy(np.load(f))
    def __call__(self, t):
        if isinstance(t, str):
            return self.one(t).cuda(), 1
        return torch.stack([self.one(s) for s in t]).cuda(), [1] * len(t)
    def to(self, *_): return self
    def eval(self): return self

PARTS = {"hands": ["LeftHand", "RightHand"], "feet": ["LeftFoot", "RightFoot"], "left": ["LeftHand"], "right": ["RightHand"]}
def hold(model, how):
    """"full=hug-knees:0,3,6 hands=hug-knees:1,2": at these seconds the whole body (or only hands, feet, left or right hand) is as in that pose of dev/anim/poses.py.
    full=sit-rim^0.55:...: lifted by so many hip heights; the model knows only a flat floor at 0, so legs that hang down need room."""
    import take; from kimodo.constraints import EndEffectorConstraintSet, FullBodyConstraintSet
    sk = model.skeleton; out = []
    for w in how.split():
        part, rest = w.split("="); pose, at = rest.split(":"); pose, _, up = pose.partition("^"); q, hip = take.blocking(pose); hip = hip + (0, float(up or 0), 0); f = np.array([round(float(x) * FPS) for x in at.split(",")])
        G, root = take.to_soma(q[f % (len(q) - 1)], hip[f % (len(q) - 1)], sk.bone_order_names, [int(x) for x in sk.joint_parents]); root = root - root[0] * (1, 0, 1); dev = sk.neutral_joints.device
        G = torch.tensor(G, dtype=torch.float32, device=dev); R, X, _ = sk.fk(sk.global_rots_to_local_rots(G), torch.tensor(root, dtype=torch.float32, device=dev)); f = torch.tensor(f)
        out.append(FullBodyConstraintSet(sk, f, X, R) if part == "full" else EndEffectorConstraintSet(sk, f, X, R, None, joint_names=PARTS[part]))
        if "cuda" not in str(X.device): out[-1].to(device="cuda")
    return out

def make(model, name, prompt, seconds, speed, samples, how, seed, steps=100, words=2.0, blank=False):
    n = round(seconds * FPS); out = ROOT / "tools/motion/takes" / name; out.mkdir(parents=True, exist_ok=True); path = hold(model, how) if how else []
    if speed is not None:
        f = out / "path.json"
        f.write_text(json.dumps([{"type": "root2d", "frame_indices": list(range(n)), "smooth_root_2d": [[0.0, speed * i / FPS] for i in range(n)]}]))     # no heading: it would hold the pelvis stiff
        path += load_constraints_lst(str(f), model.skeleton)
    t = time.time()
    for i in range(samples):
        torch.manual_seed(seed + i)
        o = model(prompt, n, steps, constraint_lst=path, cfg_weight=[0.0 if blank else words, 2.0], num_samples=1, return_numpy=True,
                  post_processing=True, progress_bar=lambda x, **k: x)
        np.savez_compressed(out / f"{seed + i:03d}.npz", **{k: o[k][0] for k in ("global_rot_mats", "posed_joints", "foot_contacts")})
    print(name, samples, f"takes, {(time.time() - t) / samples:.1f} s each", flush=True)
    log = out / "meta.json"; runs = json.loads(log.read_text("utf8")) if log.exists() else []
    runs.append({"model": MODEL, "prompt": "" if blank else prompt, "seeds": [seed, seed + samples - 1], "seconds": seconds, "speed": speed, "hold": how, "steps": steps, "words": words, "made": str(datetime.date.today())})
    log.write_text(json.dumps(runs, indent=1), "utf8")

def main():
    p = argparse.ArgumentParser()
    p.add_argument("name", nargs="?", help="with --list: only these, a,b"); p.add_argument("prompt", nargs="?", default="")
    p.add_argument("--seconds", type=float, default=8); p.add_argument("--speed", type=float)
    p.add_argument("--samples", type=int, default=6); p.add_argument("--seed", type=int, default=1)
    p.add_argument("--hold", default="", help="full=<pose>:0,3,6: see hold()")
    p.add_argument("--steps", type=int, default=100); p.add_argument("--words", type=float, default=2.0, help="how strictly it follows the words")
    p.add_argument("--blank", action="store_true"); p.add_argument("--list", help="dev/motion/prompts.txt: everything in it")
    a = p.parse_args(); todo = []
    if a.list:
        for line in pathlib.Path(a.list).read_text("utf8").splitlines():
            w = [x.strip() for x in line.split("|")]
            if len(w) in (5, 6) and not line.startswith("#") and (not a.name or w[0] in a.name.split(",")):
                todo.append((w[0], w[4], float(w[2]), None if w[1] == "-" else float(w[1]), int(w[3]), w[5] if len(w) > 5 else ""))
    elif a.name and (a.blank or a.prompt):
        todo.append((a.name, a.prompt, a.seconds, a.speed, a.samples, a.hold))
    if not todo:
        p.error("a name and a prompt, or --blank, or --list")
    if max(x[2] for x in todo) > 10:
        p.error("the model makes 10 seconds at most")
    words = Words(a.blank)
    if not a.blank:
        for x in todo: words.one(x[1])              # all sentences first, then the encoder can go
        Words.real = None; gc.collect()
    model = load_model(MODEL, device="cuda", text_encoder=words)
    for x in todo:
        make(model, *x, a.seed, a.steps, a.words, a.blank)

main()

"""Words to movement: NVIDIA Kimodo, on this PC. Writes takes, nothing in the game.

    tools/motion/kimodo-venv/Scripts/python dev/motion/gen.py <name> "A woman walks slowly ..." [--seconds 8] [--speed 0.95] [--samples 6] [--seed 1]

--speed      walks straight ahead at this many metres a second (left out: she goes where the words take her)
--samples    how many variations; take.py measures them and picks
--blank      no words, only the path: works without the text encoder (a gated model, see docs/ANIMATION.md)
Needs about 1.5 GB of graphics memory. The words are read on the processor and remembered in tools/motion/words, so the
16 GB encoder is loaded only for a sentence it hasn't seen.
"""
import argparse, datetime, hashlib, json, os, pathlib, time, warnings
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

def main():
    p = argparse.ArgumentParser()
    p.add_argument("name"); p.add_argument("prompt", nargs="?", default="")
    p.add_argument("--seconds", type=float, default=8); p.add_argument("--speed", type=float)
    p.add_argument("--samples", type=int, default=6); p.add_argument("--seed", type=int, default=1)
    p.add_argument("--steps", type=int, default=100); p.add_argument("--words", type=float, default=2.0, help="how strictly it follows the words")
    p.add_argument("--blank", action="store_true")
    a = p.parse_args()
    if not a.blank and not a.prompt:
        p.error("a prompt, or --blank")
    if a.seconds > 10:
        p.error("the model makes 10 seconds at most")
    n = round(a.seconds * FPS); out = ROOT / "tools/motion/takes" / a.name; out.mkdir(parents=True, exist_ok=True)
    model = load_model(MODEL, device="cuda", text_encoder=Words(a.blank)); path = []
    if a.speed is not None:
        f = out / "path.json"
        f.write_text(json.dumps([{"type": "root2d", "frame_indices": list(range(n)), "smooth_root_2d": [[0.0, a.speed * i / FPS] for i in range(n)]}]))     # no heading: it would hold the pelvis stiff
        path = load_constraints_lst(str(f), model.skeleton)
    for i in range(a.samples):
        t = time.time(); torch.manual_seed(a.seed + i)
        o = model(a.prompt, n, a.steps, constraint_lst=path, cfg_weight=[0.0 if a.blank else a.words, 2.0], num_samples=1, return_numpy=True,
                  post_processing=True, progress_bar=lambda x, **k: x)
        np.savez_compressed(out / f"{a.seed + i:03d}.npz", **{k: o[k][0] for k in ("global_rot_mats", "posed_joints", "foot_contacts")})
        print(a.name, a.seed + i, f"{time.time() - t:.1f} s")
    log = out / "meta.json"; runs = json.loads(log.read_text("utf8")) if log.exists() else []
    runs.append({"model": MODEL, "prompt": "" if a.blank else a.prompt, "seeds": [a.seed, a.seed + a.samples - 1], "seconds": a.seconds, "speed": a.speed, "steps": a.steps, "words": a.words, "made": str(datetime.date.today())})
    log.write_text(json.dumps(runs, indent=1), "utf8")

main()

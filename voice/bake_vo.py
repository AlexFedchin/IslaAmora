"""Record every spoken line of game/data/story/*.txt. The words in brackets direct the performance.

  python voice/bake_vo.py list                 how many lines there are, and what is missing
  <voxcpm venv>/python voice/bake_vo.py record [takes] [who]    takes -> voice/takes/ (missing lines only)
  <qwen venv>/python voice/bake_vo.py pick                      Whisper listens, the best take -> game/assets/vo/

A line is <who>_<first 12 hex of sha1("who|text")>.ogg; game/scripts/voice.gd computes the same.
"""
import difflib, glob, hashlib, json, os, re, subprocess, sys
sys.stdout.reconfigure(encoding="utf8", errors="replace")
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "game", "assets", "vo"); TAKES = os.path.join(HERE, "takes")
SCORES = os.path.join(HERE, "scores.json")
FFMPEG = r"C:\ffmpeg\bin\ffmpeg.exe" if os.path.exists(r"C:\ffmpeg\bin\ffmpeg.exe") else "ffmpeg"
CAST = ["marisol", "freya", "scarlett", "naomi", "isadora", "bianca", "lucia"]
# always said about the voice, so that the clone stays the same person
BASE = {"marisol": "", "freya": "", "scarlett": "", "naomi": "", "isadora": "", "bianca": "", "lucia": "elderly, "}

PITCH = {"marisol": 279, "freya": 223, "scarlett": 179, "naomi": 196, "isadora": 199, "bianca": 272, "lucia": 206}      # Hz, from outliers.py

def key(v, s): return hashlib.sha1(f"{v}|{s}".encode()).hexdigest()[:12]

def lines():
    out, seen = [], set()
    for f in sorted(glob.glob(os.path.join(ROOT, "game", "data", "story", "*.txt"))):
        scene = ""
        for l in open(f, encoding="utf-8"):
            if l.startswith("== "): scene = l[3:].split("|")[0].strip()
            if scene.startswith("mail_") or scene == "stake_all": continue      # written, not said
            m = re.match(r"\s*(\w+)(?: \(([^)]*)\))?: (.*)$", l.rstrip("\n"))
            if m and m[1] in CAST and (m[1], m[3]) not in seen:
                seen.add((m[1], m[3])); out.append((m[1], m[2] or "", m[3]))
    return out

def spoken(t):
    t = re.sub(r"\b([A-Z]{2,})\b", lambda m: m[1].capitalize() if m[1] not in ("I", "TV") else m[1], t)
    return t.strip().lstrip(".… ")

def missing(): return [x for x in lines() if not os.path.exists(os.path.join(OUT, f"{x[0]}_{key(x[0], x[2])}.ogg"))]

def record(n, who):
    import numpy as np, soundfile as sf, torch
    from voxcpm import VoxCPM
    os.makedirs(TAKES, exist_ok=True)
    todo = [x for x in missing() if not who or x[0] in who]
    print(len(todo), "lines", flush=True)
    m = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False, local_files_only=True)
    sr = m.tts_model.sample_rate
    for i, (v, how, s) in enumerate(todo):
        for t in range(n):
            f = os.path.join(TAKES, f"{v}_{key(v, s)}_t{t}.wav")
            if os.path.exists(f): continue
            torch.manual_seed(500 + 37 * t)
            w = m.generate(text=f"({BASE[v]}{how}){spoken(s)}", reference_wav_path=os.path.join(HERE, "refs", v + ".wav"), cfg_value=2.2 if t % 2 == 0 else 1.8, inference_timesteps=12)
            sf.write(f, np.asarray(w, dtype=np.float32), sr)
        if i % 10 == 0: print(f"{i + 1}/{len(todo)} {v}: {s[:60]}", flush=True)

ONES = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
TENS = "- - twenty thirty forty fifty sixty seventy eighty ninety".split()
def words(n):                       # Whisper writes digits
    if n < 20: return ONES[n]
    if n < 100: return TENS[n // 10] + (ONES[n % 10] if n % 10 else "")
    if n < 1000: return ONES[n // 100] + "hundred" + ("and" + words(n % 100) if n % 100 else "")
    if 1900 < n < 2000: return "nineteen" + words(n % 100)
    return words(n // 1000) + "thousand" + (words(n % 1000) if n % 1000 else "")

def norm(t):
    t = re.sub(r"\d+", lambda m: words(int(m[0])) if len(m[0]) < 7 else m[0], t.replace(",", ""))
    return re.sub(r"(.)\1+", r"\1", re.sub(r"[^a-z0-9]", "", t.lower().replace("é", "e").replace("á", "a").replace("í", "i").replace("ñ", "n")))

def pick(ok=0.82):
    import numpy as np, soundfile as sf, whisper
    os.makedirs(OUT, exist_ok=True)
    wm = whisper.load_model(r"F:\LastBastion\last-bastion\scripts\audio\.cache\models\whisper\large-v3-turbo.pt", device="cuda")
    sc = json.load(open(SCORES)) if os.path.exists(SCORES) else {}
    weak = []
    for v, how, s in missing():
        k = key(v, s); best = (-9, None)
        for f in sorted(glob.glob(os.path.join(TAKES, f"{v}_{k}_t*.wav"))):
            b = os.path.basename(f)
            if b not in sc:
                r = wm.transcribe(f, language="en", initial_prompt="Isla Amora, Marisol, Freya, Scarlett, Naomi, Isadora, Bianca, Gunnar, Greta, Lucia, Tomás, corazón, tesoro, chéri.", condition_on_previous_text=False)
                a, rate = sf.read(f); a = np.abs(a)
                h = a[: len(a) // rate * rate + 1]
                e = np.sqrt(np.convolve(a ** 2, np.ones(rate // 20) / (rate // 20), "same")[:: rate // 20] + 1e-9)
                sc[b] = [difflib.SequenceMatcher(None, norm(r["text"]), norm(spoken(s))).ratio(), len(a) / rate, float(np.std(np.log(e[e > e.max() * 0.02]))), r["text"].strip()]
            r = sc[b]; r[0] = difflib.SequenceMatcher(None, norm(r[3]), norm(spoken(s))).ratio()
            score = min(r[0], 0.97) + 0.08 * min(r[2], 1.0)          # right words first, then the livelier reading
            per = r[1] / (len(s) + 8)
            if len(r) < 6:
                from outliers import f0
                a, rate = sf.read(f); h = f0(a if a.ndim == 1 else a[:, 0], rate)
                r += [float(np.median(h)), float(np.std(12 * np.log2(h / np.median(h))))] if len(h) > 4 else [0, 0]
            if r[4]: score += 0.02 * min(r[5], 5.0) - 0.5 * max(0.0, abs(np.log2(r[4] / PITCH[v])) - 0.15)      # still her voice, and not flat
            if per > 0.19: score -= 0.3                              # wandered off
            if score > best[0]: best = (score, f, r)
        if best[1] is None: continue
        if best[2][0] < (ok if len(s) > 25 else 0.55) or best[0] < 0.6:
            weak.append((v, s, best[2][3])); continue
        trim = "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.05,areverse,silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.15,areverse"
        subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", best[1], "-af", trim + ",highpass=f=70,loudnorm=I=-17:TP=-1.5:LRA=9,aresample=44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, f"{v}_{k}.ogg")], check=True)
        json.dump(sc, open(SCORES, "w"))
    json.dump(sc, open(SCORES, "w"))
    print(len(weak), "weak"); [print("  ", *w, sep=" | ") for w in weak]

if __name__ == "__main__":
    c = sys.argv[1] if len(sys.argv) > 1 else "list"
    if c == "list":
        L = lines(); print(len(L), "lines,", sum(len(x[2].split()) for x in L), "words,", len(missing()), "missing", {v: sum(x[0] == v for x in L) for v in CAST})
    elif c == "record": record(int(sys.argv[2]) if len(sys.argv) > 2 else 2, sys.argv[3:])
    else: pick(float(sys.argv[2]) if len(sys.argv) > 2 else 0.82)

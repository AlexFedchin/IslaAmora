"""Which designed voice is best? Whisper checks the words, pitch shows how lively it is.  (venv-qwen)"""
import glob, os, sys, difflib, re, numpy as np, soundfile as sf, whisper
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
src = open(os.path.join(H, "design_voices.py"), encoding="utf8").read(); ns = {}; exec("VOICES = {" + src.split("VOICES = {")[1].split("\n}\n")[0] + "\n}", ns)
wm = whisper.load_model(r"F:\LastBastion\last-bastion\scripts\audio\.cache\models\whisper\large-v3-turbo.pt", device="cuda")
def pitch(a, sr):
    f = []
    for i in range(0, len(a) - 2048, 1024):
        x = a[i:i + 2048] * np.hanning(2048)
        if np.sqrt((x ** 2).mean()) < .01: continue
        c = np.fft.irfft(abs(np.fft.rfft(x, 4096)) ** 2); lo, hi = int(sr / 420), int(sr / 90); k = lo + np.argmax(c[lo:hi])
        if c[k] > .35 * c[0]: f.append(sr / k)
    return np.median(f), np.std(12 * np.log2(np.array(f) / np.median(f)))
n = lambda t: re.sub("[^a-z ]", "", t.lower())
for f in sorted(glob.glob(os.path.join(H, "cand", "*.wav"))):
    v = os.path.basename(f).split("_")[0]; a, sr = sf.read(f); h = wm.transcribe(f, language="en")["text"]; p, s = pitch(a, sr)
    print(f"{os.path.basename(f)[:-4]:14} match {difflib.SequenceMatcher(None, n(ns['VOICES'][v][1]), n(h)).ratio():.2f} pitch {p:4.0f} lively {s:.1f} {len(a)/sr:.1f}s")

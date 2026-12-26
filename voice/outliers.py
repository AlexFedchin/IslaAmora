"""Find spoken lines that measure oddly (voice drifts, too slow or fast, flat, a hole in the middle, a wrong word) and take them out of assets/vo,
so that `bake_vo.py record 4` and `pick` do them again.   python voice/outliers.py [--drop]"""
import json, os, sys
import numpy as np, soundfile as sf
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_vo as B, difflib
from concurrent.futures import ProcessPoolExecutor

def f0(a, r):
    out = []; n = int(r * 0.04); a = a.astype(np.float64)
    for i in range(0, len(a) - 2 * n, n):
        x = a[i:i + 2 * n] - a[i:i + 2 * n].mean()
        if np.sqrt((x ** 2).mean()) < 0.03: continue
        c = np.fft.irfft(np.abs(np.fft.rfft(x, 4 * n)) ** 2)[: 2 * n]; lo, hi = r // 420, r // 90
        k = lo + int(np.argmax(c[lo:hi]))
        if c[k] > 0.45 * c[0]: out.append(r / k)
    return np.array(out)

def look(j):
    v, s, p = j; a, r = sf.read(p); h = f0(a, r)
    e = np.sqrt(np.convolve(a ** 2, np.ones(r // 20) / (r // 20), "same")[:: r // 20] + 1e-9)
    gap = best = 0
    for q in e < 0.006: gap = gap + 1 if q else 0; best = max(best, gap)
    return [v, s, p, float(np.median(h)) if len(h) else 0, float(np.std(12 * np.log2(h / np.median(h)))) if len(h) > 4 else 0, len(a) / r / (len(s) + 8), best * 0.05]

if __name__ == "__main__":
    J = [(v, s, os.path.join(B.OUT, f"{v}_{B.key(v, s)}.ogg")) for v, h, s in B.lines()]; J = [j for j in J if os.path.exists(j[2])]
    sc = json.load(open(B.SCORES))
    with ProcessPoolExecutor(12) as x: R = list(x.map(look, J, chunksize=8))
    bad = []
    for v in B.CAST:
        q = [r for r in R if r[0] == v]; lp = np.log2([r[3] or 1 for r in q]); med = np.median(lp); pace = np.median([r[5] for r in q])
        print(f"{v:9} {len(q):4} lines  pitch {2 ** med:4.0f} Hz  liveliness {np.median([r[4] for r in q]):.1f} semitones  pace {pace:.3f}")
        for r, l in zip(q, lp):
            why = []; k = B.key(v, r[1])
            if abs(l - med) > 0.42 and len(r[1]) > 12: why.append("pitch %d" % r[3])
            if r[5] > pace * 1.75 or r[5] < pace * 0.5: why.append("pace %.2f" % r[5])
            if r[6] > 1.3: why.append("gap %.1f" % r[6])
            if r[4] < 1.2 and len(r[1]) > 30: why.append("flat %.1f" % r[4])
            t = max((difflib.SequenceMatcher(None, B.norm(sc[f][3]), B.norm(B.spoken(r[1]))).ratio() for f in sc if f.startswith(f"{v}_{k}_")), default=1)
            if t < 0.93 and len(r[1]) > 12: why.append("words %.2f" % t)
            if why: bad.append((v, r[1], ", ".join(why), r[2]))
    for b in bad: print(b[0], "|", b[1][:80], "|", b[2])
    print(len(bad), "odd")
    if "--drop" in sys.argv:
        for b in bad: os.remove(b[3])

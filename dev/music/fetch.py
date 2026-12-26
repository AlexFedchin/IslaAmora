"""Download the soundtrack and prepare it for the game (game/assets/music/<mood>_<n>.ogg).

    python dev/music/fetch.py            needs ffmpeg, numpy, scipy; no account or key
All pieces are by Kevin MacLeod (incompetech.com), CC BY 4.0. Raw files stay in tools/music/found.
Moods: title, morning, day, sunset, night, flirt, date, dance, party, mystery, ending, sad.
Also writes dev/music/credits.json and dev/music/beats.json (tempo and first beat of the dance pieces).
"""
import json, pathlib, re, subprocess, time, urllib.parse, urllib.request
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
RAW, OUT, DEV = ROOT / "tools/music/found", ROOT / "game/assets/music", ROOT / "dev/music"
BASE = "https://incompetech.com/music/royalty-free/"
LICENCE = "CC BY 4.0"
MAX_S = 300
T = {
    "title": ["Windswept", "Dream Culture"],
    "morning": ["BossaBossa", "Porch Swing Days - slower", "Morning"],
    "day": ["Bossa Antigua", "Samba Isobel", "Backbay Lounge", "Modern Jazz Samba"],
    "sunset": ["Laid Back Guitars", "Verano Sensual", "Cuban Sandwich"],
    "night": ["Night on the Docks - Sax", "Just As Soon", "Smooth Lovin", "Night in Venice"],
    "flirt": ["I Knew a Guy", "Tango de Manzana", "Ultralounge"],
    "date": ["Evening", "Danse Morialta", "Gymnopedie No. 1", "Meditation Impromptu 01"],
    "dance": ["No Frills Salsa", "Notanico Merengue", "No Frills Comparsa"],
    "party": ["Beachfront Celebration", "Disco con Tutti"],
    "mystery": ["Comfortable Mystery", "Magic Forest"],
    "ending": ["Bittersweet", "Infinite Perspective"],
    "sad": ["Sad Trio"],
}


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "game-asset-fetch/1.0"})
    for i in range(3):
        try:
            return urllib.request.urlopen(req, timeout=300).read()
        except OSError:
            if i == 2:  # HTTPS-scanning antivirus: curl uses the Windows store
                return subprocess.run(["curl", "-sSfL", "--ssl-no-revoke", url], check=True, capture_output=True).stdout
            time.sleep(2)


def ff(*args):
    return subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-y", *args], check=True, capture_output=True)


def prepare(src, dst):
    trim = "silenceremove=start_periods=1:start_threshold=-55dB"
    tmp = RAW / "_trim.wav"
    ff("-i", str(src), "-map", "a:0", "-af", f"{trim},areverse,{trim},areverse", "-ar", "44100", "-ac", "2", "-c:a", "pcm_f32le", str(tmp))
    dur = (tmp.stat().st_size - 100) / (44100 * 8)
    fade = 6.0 if dur > MAX_S else 0.5
    end = min(dur, MAX_S)
    cut = f"atrim=end={end:.3f},afade=t=in:d=0.03,afade=t=out:st={end - fade:.3f}:d={fade}"
    log = ff("-i", str(tmp), "-af", cut + ",ebur128", "-f", "null", "-").stderr.decode("utf8", "replace")
    lufs = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])
    # plain gain to -18 LUFS; the limiter only catches the few peaks above -1.5 dB
    af = f"{cut},volume={-18 - lufs:.2f}dB,alimiter=limit=0.84:level=false:attack=5:release=80"
    ff("-i", str(tmp), "-af", af, "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "4", str(dst))
    tmp.unlink()


def beats(path, listed):
    """Tempo and first beat: spectral-flux onsets, then the beat grid near the listed tempo that fits them best."""
    from scipy.signal import stft
    sr, hop = 22050, 128
    pcm = np.frombuffer(ff("-i", str(path), "-ac", "1", "-ar", str(sr), "-f", "f32le", "-").stdout, np.float32)
    _, _, z = stft(pcm, sr, nperseg=1024, noverlap=1024 - hop, boundary="zeros")
    mag = np.log1p(100 * np.abs(z))
    env = np.maximum(np.diff(mag, axis=1, prepend=0), 0).sum(0)
    env = np.maximum(env - np.convolve(env, np.ones(87) / 87, "same"), 0)
    t = np.arange(len(env)) * hop / sr
    best = (0, listed, 0)
    for bpm in np.arange(listed * 0.98, listed * 1.02, 0.01):
        period = 60 / bpm
        h, _ = np.histogram(t % period, bins=100, range=(0, period), weights=env)
        h = np.convolve(np.r_[h[-2:], h, h[:2]], [.25, .5, 1, .5, .25], "valid")
        k = int(h.argmax())
        if h[k] > best[0]:
            best = (h[k], bpm, (k + .5) / 100 * period)
    _, bpm, phase = best
    period = 60 / bpm
    grid = np.arange(phase, t[-1], period)
    w = int(0.05 * sr / hop)
    hit = np.array([env[max(int(g * sr / hop) - w, 0):int(g * sr / hop) + w + 1].max() for g in grid])
    strong = hit > 0.5 * np.median(hit)
    i = next(i for i in range(len(grid) - 4) if strong[i] and strong[i:i + 4].sum() >= 3)
    return {"bpm": round(float(bpm), 2), "first": round(float(grid[i]), 3)}


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    cat = {p["title"]: p for p in json.loads(get(BASE + "pieces.json").decode("utf-8", "replace"))}
    rows, grid = [], {}
    for mood, titles in T.items():
        for n, title in enumerate(titles, 1):
            name, piece = f"{mood}_{n}", cat[title]
            url = BASE + "mp3-royaltyfree/" + urllib.parse.quote(piece["filename"])
            src = RAW / piece["filename"]
            if not src.exists():
                data = get(url)
                src.write_bytes(data)
            dst = OUT / f"{name}.ogg"
            prepare(src, dst)
            if mood == "dance":
                grid[name] = beats(dst, float(piece["bpm"]))
            rows.append((name, title, "Kevin MacLeod (incompetech.com)", LICENCE, url))
            print(name, dst.stat().st_size // 1024, "KB", title, "| bpm", piece["bpm"], grid.get(name, ""), flush=True)
    (DEV / "credits.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False), "utf8", newline="\n")
    (DEV / "beats.json").write_text(json.dumps(grid, indent=1), "utf8", newline="\n")


if __name__ == "__main__":
    main()

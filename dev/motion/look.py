"""Takes or finished clips on her real body, as one sheet (a row for each clip, time from left to right):

    python dev/motion/look.py <take>[/seeds] ... [--who freya] [--shots 5] [--eye 1.2,1.3,4.3] [--mid 0.9] [--dress day] [--loop]
    python dev/motion/look.py --made hip-stand,hair [--fit]            those in dev/motion/clips (fitted to her own body: fit.py)

She faces +z. --loop: only the stretch that repeats, as make.py would find it. The sheet: build/motion/<first name>.jpg
"""
import argparse, json, os, pathlib, shutil, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw
import take as T
ROOT = T.ROOT
p = argparse.ArgumentParser(); p.add_argument("names", nargs="*"); p.add_argument("--made", default=""); p.add_argument("--who", default="freya"); p.add_argument("--dress", default="day"); p.add_argument("--shots", type=int, default=5)
p.add_argument("--eye", default="1.2,1.3,4.3"); p.add_argument("--mid", default="0.9"); p.add_argument("--loop", action="store_true"); p.add_argument("--wide", type=int, default=230); p.add_argument("--out", default=""); p.add_argument("--crop", type=float, default=.5, help="width of each picture, of its height"); p.add_argument("--hour", default="16.6")
p.add_argument("--fit", action="store_true", help="as fitted to her body (fit.py)"); a = p.parse_args(); clips = {}
for n in a.names:
    name, _, seeds = n.partition("/")
    for f in sorted((ROOT / "tools/motion/takes" / name).glob("*.npz")):
        if seeds and int(f.stem) not in [int(x) for x in seeds.split(",")]: continue
        q, h, _ = T.still(*T.read(f), a.loop); clips[f"{name}-{f.stem}"] = (q, h, 0.0, False, 0)
for n in filter(None, a.made.split(",")):
    z = np.load(ROOT / f"dev/motion/clips/{n}.npz"); F = z["frames"] / 32767; k = json.loads(str(z["info"])); clips[n] = (F[:, :-3].reshape(len(F), -1, 4), F[:, -3:] * 4, k.get("speed", 0.0), k["loop"], 1)
if a.fit:
    import fit as FIT, bodies as BODIES
    for n in list(clips):
        got = FIT.stored(n, a.who) if (ROOT / f"dev/motion/clips/{n}.npz").exists() else None
        if got: q, h, *r = clips[n]; q, h = FIT.spread(q, h, *got); clips[n] = (q, h + (0, BODIES.LIES.get(n, 0) / T.body(a.who)[2], 0), *r)
first = a.out or (a.names[0].replace("/", "-").replace(",", "+") if a.names else a.made.split(",")[0]); tmp = ROOT / "tools/motion/look" / first; shutil.rmtree(tmp, ignore_errors=True); tmp.mkdir(parents=True)
T.write(tmp / "clips.bin", clips, "")
r = subprocess.run([sys.executable, str(ROOT / "dev/hidden.py"), "engine:res://dev/flow.tscn", f"--out={tmp.as_posix()}", f"--who={a.who}", f"--dress={a.dress}", "--speed=0", f"--set={(tmp / 'clips.bin').as_posix()}", "--list=all", f"--shots={a.shots}", f"--eye={a.eye}", f"--mid={a.mid}", f"--hour={a.hour}"], env={**os.environ, "IA_LOG": str(tmp / "log.txt")}, capture_output=True, text=True)
rows = []
for c in clips:
    row = []
    for i in range(1, a.shots + 1):
        f = tmp / f"{c}_{i}.jpg"
        if not f.exists(): continue
        im = Image.open(f); w = int(im.height * a.crop); im = im.crop(((im.width - w) // 2, 0, (im.width + w) // 2, im.height)); im = im.resize((a.wide, round(a.wide * im.height / im.width)), Image.LANCZOS); row.append(im)
    if row: ImageDraw.Draw(row[0]).text((5, 4), c, fill="white", stroke_width=2, stroke_fill="black", font_size=15); rows.append(row)
if not rows: sys.exit("no pictures: " + r.stdout[-800:] + (tmp / "log.txt").read_text("utf8", "replace")[-1500:])
h = rows[0][0].height; s = Image.new("RGB", (a.wide * a.shots, h * len(rows)))
for y, row in enumerate(rows):
    for x, im in enumerate(row): s.paste(im, (x * a.wide, y * h))
out = ROOT / "build/motion" / f"{first}.jpg"; out.parent.mkdir(parents=True, exist_ok=True); s.save(out, quality=86); print(out, s.size)

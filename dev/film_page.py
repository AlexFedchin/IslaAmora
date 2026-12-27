"""The page with old and new videos side by side: python dev/film_page.py <page.json> <film folder> <out folder>

The films are before/<id>.mp4 and after/<id>.mp4 from `python dev/beside.py --film`. page.json: title, intro, foot, first (a view), parts (title, text, views; or picture and alt).
A view: id, title, text. They are encoded again for the web (at most 1.6 Mbit/s), nothing else is changed. See dev/film.html."""
import json, pathlib, shutil, subprocess, sys
src, films, out = map(pathlib.Path, sys.argv[1:4]); P = json.loads(src.read_text("utf8")); views = [P["first"]] + [v for s in P["parts"] for v in s.get("views", [])]
run = lambda *a: subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, a)], check=True)
for v in views:
    for k in ("before", "after"):
        f, to = films / k / f"{v['id']}.mp4", out / k / f"{v['id']}.mp4"; to.parent.mkdir(parents=True, exist_ok=True)
        run("-i", f, "-an", "-c:v", "libx264", "-preset", "slow", "-crf", 23, "-maxrate", "1.6M", "-bufsize", "3.2M", "-pix_fmt", "yuv420p", "-movflags", "+faststart", to); run("-i", f, "-frames:v", 1, "-q:v", 4, to.with_suffix(".jpg"))
for s in P["parts"]:
    if "picture" in s: shutil.copy(src.parent / s["picture"], out / s["picture"])
t = (pathlib.Path(__file__).parent / "film.html").read_text("utf8"); a, b = t.index("/*PAGE*/"), t.index("/*END*/")
(out / "index.html").write_text(t[:a] + json.dumps(P, ensure_ascii=False, indent=1).replace("</", "<\\/") + t[b + 7:], "utf8")
print(len(views), "pairs,", round(sum(f.stat().st_size for f in out.rglob("*.*")) / 1e6, 1), "MB,", 4 * len(views) + 1, "files")

"""Build the before/after page: python dev/beside_page.py <page.json> <img folder> <out folder>. Views and texts are in the json; see dev/beside.html.

A view without "before" shows its after picture only. "gallery" (title, text, who, moods: lists of [id, name]) takes face-<who>-<mood>.jpg."""
import json, pathlib, shutil, sys
from PIL import Image
src, img, out = map(pathlib.Path, sys.argv[1:4]); P = json.loads(src.read_text("utf-8")); (out / "img").mkdir(parents=True, exist_ok=True)
for v in P["views"]:
    for s in ("before", "after") if "before" in v else ("after",):
        f = img / f"{v['id']}-{s}.jpg"; size = Image.open(f).size
        assert s == "before" or "w" not in v or size == (v["w"], v["h"]), f"{f}: the two sizes differ"
        v["w"], v["h"] = size
        if f.resolve().parent != (out / "img").resolve(): shutil.copy(f, out / "img")
if G := P.get("gallery"):
    for w, _ in G["who"]:
        row = [Image.open(img / f"face-{w}-{m}.jpg") for m, _ in G["moods"]]; G["w"], G["h"] = row[0].size
        sheet = Image.new("RGB", (G["w"] * len(row), G["h"])); [sheet.paste(f, (i * G["w"], 0)) for i, f in enumerate(row)]; sheet.save(out / "img" / f"faces-{w}.jpg", quality=88)
t = (pathlib.Path(__file__).parent / "beside.html").read_text("utf-8"); a, b = t.index("/*PAGE*/"), t.index("/*END*/")
(out / "index.html").write_text(t[:a] + json.dumps(P, ensure_ascii=False, indent=1).replace("</", "<\\/") + t[b + 7:], "utf-8")
print(len(P["views"]), "sliders,", round(sum(f.stat().st_size for f in out.rglob("*.*")) / 1e6, 1), "MB")

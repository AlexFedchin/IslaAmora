"""Tile a folder of screenshots into one sheet: tile.py <folder> <out.jpg> [names,with,commas] [columns]"""
import sys, pathlib
from PIL import Image, ImageDraw
d = pathlib.Path(sys.argv[1]); names = sys.argv[3].split(",") if len(sys.argv) > 3 and sys.argv[3] else None
cols = int(sys.argv[4]) if len(sys.argv) > 4 else 3
fs = [d / (n + ".jpg") for n in names] if names else sorted(d.glob("*.jpg"), key=lambda f: f.stat().st_mtime)
fs = [f for f in fs if f.exists() and not f.name.startswith("_")]
W = 1890 // cols; H = W * 9 // 16
im = Image.new("RGB", (W * cols, H * ((len(fs) + cols - 1) // cols)))
for i, f in enumerate(fs):
    t = Image.open(f).convert("RGB").resize((W - 3, H - 3), Image.LANCZOS)
    ImageDraw.Draw(t).text((5, 3), f.stem, fill="white", stroke_width=2, stroke_fill="black", font_size=16)
    im.paste(t, (i % cols * W, i // cols * H))
im.save(sys.argv[2], quality=88)

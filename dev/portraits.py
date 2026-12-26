"""Tall crops of a folder of pictures in one sheet: portraits.py <folder> <out.jpg> [columns]"""
import sys, pathlib
from PIL import Image, ImageDraw
d = pathlib.Path(sys.argv[1]); n = int(sys.argv[3]) if len(sys.argv) > 3 else 6
fs = sorted(d.glob("*.jpg"), key=lambda f: f.stat().st_mtime)
W = 1860 // n; H = int(W * 1.36); im = Image.new("RGB", (W * n, H * ((len(fs) + n - 1) // n)))
for i, f in enumerate(fs):
    t = Image.open(f); w, h = t.size; c = t.crop((int(w / 2 - h * .37), 0, int(w / 2 + h * .37), h)).resize((W - 3, H - 3), Image.LANCZOS)
    ImageDraw.Draw(c).text((4, 2), f.stem, fill="white", stroke_width=2, stroke_fill="black", font_size=14); im.paste(c, (i % n * W, i // n * H))
im.save(sys.argv[2], quality=90)

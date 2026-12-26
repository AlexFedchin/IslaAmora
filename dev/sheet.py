"""Pictures of a folder side by side, each cropped to its middle: python dev/sheet.py <folder> <out.jpg> [columns] [width of a cell] [share of the width kept] [name filter]"""
import pathlib, sys
from PIL import Image, ImageDraw
d, out = pathlib.Path(sys.argv[1]), sys.argv[2]; cols, w, keep, want = int((sys.argv[3:4] or [4])[0]), int((sys.argv[4:5] or [480])[0]), float((sys.argv[5:6] or [1])[0]), (sys.argv[6:7] or [""])[0]
ims = []
for f in sorted(d.glob("*.jpg")):
    if want in f.stem and f.stem[0] != "_":
        im = Image.open(f).convert("RGB"); k = int(im.width * keep); x = (im.width - k) // 2; im = im.crop((x, 0, x + k, im.height)); im = im.resize((w, round(im.height * w / k)), Image.LANCZOS); ImageDraw.Draw(im).text((6, 4), f.stem, fill="white", stroke_width=2, stroke_fill="black"); ims.append(im)
h = max(i.height for i in ims); s = Image.new("RGB", (w * cols, h * -(-len(ims) // cols)))
for i, im in enumerate(ims): s.paste(im, (i % cols * w, i // cols * h))
s.save(out, quality=88); print(out, s.size)

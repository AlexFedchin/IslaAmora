"""Shrink the raw Sketchfab models into game/assets/m (after fetch.py), and note their real size in game/data/sizes.json.

    python dev/models/process.py [name ...]      needs, once:  cd tools/gltf && npm i @gltf-transform/cli@4
"""
import concurrent.futures as cf, json, os, pathlib, subprocess, sys, tempfile
from crop import CROP, crop
HERE = pathlib.Path(__file__).resolve().parent; ROOT = HERE.parents[1]
SRC, OUT = ROOT / "tools/sketchfab", ROOT / "game/assets/m"; CLI = ROOT / "tools/gltf/node_modules/@gltf-transform/cli/bin/cli.js"
BIG = set("sofa bed kitchen piano daybed tikibar speedboat cliff1 cliff2 rock1 rock2 rock3 lighthouse gazebo painting palm1 palm2 palm3 junglepack".split())     # 2k textures, the rest 1k
def run(*a):
    r = subprocess.run(["node", str(CLI), *map(str, a)], capture_output=True, text=True, encoding="utf8", errors="replace")
    if r.returncode: raise RuntimeError(a[0] + ": " + (r.stderr or r.stdout)[-300:])
def one(row):
    n, ratio = row; src, dst = SRC / f"{n}.glb", OUT / f"{n}.glb"
    if not src.exists(): return f"MISSING {n}"
    if dst.exists() and n not in sys.argv[1:]: return ""
    try:
        with tempfile.TemporaryDirectory() as t:
            t = pathlib.Path(t); cur = src; s = 2048 if n in BIG else 1024
            if n in CROP: cur = t / "crop.glb"; crop(src, cur, *CROP[n])
            for i, step in enumerate([("dedup",), ("weld",)] + ([("simplify", "--ratio", ratio, "--error", 0.012 if ratio < .3 else 0.004)] if ratio < 1 else []) + [("resize", "--width", s, "--height", s), ("webp", "--quality", 88), ("prune",)]):
                nxt = t / f"{i}.glb"; run(step[0], cur, nxt, *step[1:]); cur = nxt
            dst.write_bytes(cur.read_bytes())
        return f"ok {n} {dst.stat().st_size / 1e6:.1f} MB"
    except Exception as e: return f"FAIL {n} {e}"
def main():
    rows, sizes = [], {}
    for f in sorted(HERE.glob("list_*.txt")):
        for l in f.read_text("utf8").splitlines():
            w = l.split("#")[0].split()
            if len(w) >= 4: rows.append((w[0], float(w[2]))); sizes[w[0]] = float(w[3])
    (ROOT / "game/data/sizes.json").write_text(json.dumps(sizes, indent=0), "utf8", newline="\n")
    OUT.mkdir(parents=True, exist_ok=True)
    with cf.ThreadPoolExecutor(8) as ex:
        for m in ex.map(one, [r for r in rows if not sys.argv[1:] or r[0] in sys.argv[1:]]):
            if m: print(m, flush=True)
main()

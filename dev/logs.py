"""The player's reports, made with F8 in the game (game/scripts/reports.gd):

    python dev/logs.py                     all open reports, in short
    python dev/logs.py <folder>            one of them in full: everybody's state and the last things that happened
    python dev/logs.py --all               also those already fixed
    python dev/logs.py --view <folder>     writes view.json into it: the same spot, for dev/look.gd (it prints the command)
    python dev/logs.py --fix <folder>... "what was done"      marks them fixed (writes fixed.txt)
"""
import json, pathlib, sys
sys.stdout.reconfigure(encoding="utf8")
R = pathlib.Path(__file__).resolve().parent.parent / "logs/reports"
load = lambda d: json.loads((d / "report.json").read_text("utf8"))
def folder(n):
    d = R / pathlib.Path(n).name
    if not (d / "report.json").exists(): sys.exit(f"no report {d}")
    return d
def short(d, r):
    s = r["state"]; print(f"-- {d.name}: {r['text']!r}\n   {s['clock']}, {s['mode']}{', scene ' + s['scene'] if 'scene' in s else ''}, {s['fps']} fps (worst frame {s['worst_ms']} ms); in the middle: {s.get('looking_at')}")
    for w, x in s.get("women", {}).items():
        if x["seen"] and x["away"] < 25: print(f"   {w}: {x['away']} m away, {x['mark'] or 'no mark'}, {x['clip']} at {x['second']} s{', act ' + x['act'] if x['act'] else ''}, speed {x['speed']}, wears {x['wears']}, face {x['face']}")
    print(f"   picture: {d / 'screenshot.jpg'}")
a = sys.argv[1:]
if a[:1] == ["--fix"] and len(a) > 2:
    for n in a[1:-1]: d = folder(n); (d / "fixed.txt").write_text(a[-1] + "\n", "utf8"); print("fixed:", d.name)
elif a[:1] == ["--view"] and len(a) == 2:
    d = folder(a[1]); s = load(d)["state"]
    if "view" not in s: sys.exit("made in a menu: no place to go to")
    v = {**s["view"], "storm": s.get("storm", 0), "people": [[w, x["mark"], x["wears"]] for w, x in s["women"].items() if x["mark"] and x["speed"] < .1 and x["seen"]]}
    (d / "view.json").write_text(json.dumps({"spot": v}, indent=1), "utf8"); print(f"python dev/hidden.py engine:res://dev/look.tscn --list={(d / 'view.json').as_posix()} --out=<folder>")
elif a and a[0] != "--all":
    d = folder(a[0]); r = load(d); short(d, r)
    for w, x in r["state"].get("women", {}).items(): print("  ", w, x)
    print("   you:", r["state"].get("you")); print("   the last things that happened:")
    for e in r["recent"]: print(f"     {e['t']:8} {e['hour']}  {e['what']}:", ", ".join(f"{k} {v}" for k, v in e.items() if k not in ("t", "hour", "what") and v not in ("", False)))
    for l in r["godot_log"]:
        if "ERROR" in l or "WARNING" in l or " at:" in l: print("   log:", l.strip())
else:
    done = 0
    for f in sorted(R.glob("*/report.json")):
        if (f.parent / "fixed.txt").exists():
            done += 1
            if a: print(f"-- FIXED {f.parent.name}: {load(f.parent)['text']!r} -> {(f.parent / 'fixed.txt').read_text('utf8').strip()}")
        else: short(f.parent, load(f.parent))
    if done and not a: print(f"({done} already fixed: --all lists them)")
    if not list(R.glob("*/report.json")): print("no reports in", R)

"""What happened when somebody played (written by game/scripts/playlog.gd on this computer: logs/plays/<start>/):

    python dev/plays.py                    all plays, one line each
    python dev/plays.py last               the newest one: signs of trouble first, then the story of the play
    python dev/plays.py <start>            another one (or a folder)
    python dev/plays.py last --all         every single line of it
    python dev/plays.py last --day 3       only that day of the story
    python dev/plays.py last --sheet       its pictures on sheets in <play>/sheets/ (each with its time and hour)

Read "signs of trouble" first: that is where somebody was lost, stuck, or pressed keys for nothing.
"""
import collections, json, pathlib, sys
sys.stdout.reconfigure(encoding="utf8")
R = pathlib.Path(__file__).resolve().parent.parent / "logs/plays"

WOMEN = ("marisol", "freya", "scarlett", "naomi", "isadora", "bianca")      # notes of what each of them does: only with --all

KNOWN = ("tm.is_null()", "Convex shape simplification", "requires tangents")      # the engine says these at every start; they do no harm

def load(d):
    out = []
    for l in (d / "log.jsonl").read_text("utf8", "replace").splitlines():
        try: e = json.loads(l)
        except ValueError: pass          # the last line, if the computer went off in the middle
        else:
            if not (e["what"] == "error" and any(k in e["text"] for k in KNOWN)): out.append(e)
    return out

def clock(h): return f"{int(h) % 24:02}:{int(h % 1 * 60):02}"
def mins(s): return f"{int(s // 60)}:{int(s % 60):02}"
def rest(e, skip=()): return ", ".join(f"{k} {v}" for k, v in e.items() if k not in ("t", "day", "hour", "what", *skip) and v not in ("", False, None, {}, []))

def line(e):
    """One event in words; None if it only matters in the full log."""
    w = e["what"]
    if w == "choice":
        o = [f"{'>' if i == e.get('picked') else ' '} {x}" for i, x in enumerate(e.get("of", []))]
        return f"CHOICE after {e.get('secs')} s: " + " | ".join(o)
    if w == "affection": return f"{e['who']} {e['by']:+} -> {e['now']}"
    if w == "minigame": return f"MINIGAME {e['kind']}: score {e['score']}, {e['secs']} s with its rules ({e['played']} s played){', LEFT EARLY' if e['left'] else ''}"
    if w == "hint": return f"hint shown: {e['id']}"
    if w == "hint gone": return f"hint gone: {e['id']} ({e['why']}, after {e['after']} s)"
    if w == "goal": return f"goal: {e['now']}"
    if w == "invited": return "invitation: " + (str(e["now"]).replace("\n", ", ") or "over")
    if w == "use": return f"E: {e.get('what_')}"
    if w == "toast": return f"message on screen: {e['text']}"
    if w == "stuck": return f"STUCK near {e['place'] or '?'} at {e['at']} looking {e['yaw']}, against {e['by'] or 'nothing solid'}"
    if w == "E for nothing": return f"E WITH NOTHING THERE; nearest: {e['near'] or 'nothing'}"
    if w == "error": return f"ERROR ({e['type']}) {e['text']}  {e['at']}"
    if w in ("at", "picture", "mode", "line", "charm", "bag", "quests", "start") or w in WOMEN: return None
    return f"{w}: {rest(e)}" if rest(e) else w

def trouble(L):
    by = lambda w: [e for e in L if e["what"] == w]
    out = []
    at = lambda e: f"day {e['day']} {clock(e['hour'])}, {mins(e['t'])} in"
    for w, name in (("stuck", "pushed forward and got nowhere"), ("E for nothing", "pressed E with nothing there")):
        c = collections.defaultdict(list)
        for e in by(w): c[(e.get("place") or "") + " " + (e.get("by") or e.get("near", "").split(",")[0])].append(e)
        for k, v in sorted(c.items(), key=lambda x: -len(x[1])): out.append(f"{name} {len(v)}x: {k.strip() or 'nothing near'} (first: {at(v[0])}, {v[0].get('at')}; {v[0].get('near', '')})")
    k = collections.Counter(e["key"] for e in by("key"))
    if k: out.append("keys that do nothing: " + ", ".join(f"{a} {n}x" for a, n in k.most_common()))
    # the same goal for a long time of playing
    since = None
    for e in [x for x in L if x["what"] in ("goal", "at")]:
        if e["what"] == "goal": since = [e, 0, e["t"]]
        elif since:
            if e["t"] - since[2] < 12: since[1] += e["t"] - since[2]
            since[2] = e["t"]
            if since[1] > 240: out.append(f"4 minutes of walking about with the goal {since[0]['now']!r} ({at(since[0])})"); since = None
    for e in by("choice"):
        if e.get("secs", 0) > 25: out.append(f"thought {e['secs']} s about a choice ({at(e)}, scene {e.get('scene')}): {' | '.join(map(str, e.get('of', [])))}")
        if e.get("picked") == -1: out.append(f"let a choice run out ({at(e)}, scene {e.get('scene')})")
    for e in by("minigame"):
        if e["left"] or e["score"] < .25: out.append(f"{'left' if e['left'] else 'did badly in'} {e['kind']} ({e['score']}, {at(e)})")
    c = collections.Counter(e["id"] for e in by("hint")); g = {e["id"]: e for e in by("hint gone")}
    short = [i for i in c if i in g and g[i]["why"] == "answered" and g[i]["after"] < 2.5]
    if short: out.append("hints that were gone before they could be read: " + ", ".join(short))
    n = collections.Counter(e["day"] for e in by("how to play"))
    if n: out.append("opened How to play: " + ", ".join(f"{v}x on day {d}" for d, v in n.items()))
    s = by("stutter")
    if s:
        w = max(s, key=lambda e: e["ms"]); out.append(f"{len(s)} stutters, the worst {w['ms']} ms at {w['at']} ({at(w)})")
    f = sorted(e["fps"] for e in by("at"))
    if f: out.append(f"frames per second: half of the time {f[len(f) // 2]:.0f}, at worst {f[0]:.0f}")
    seen = {}
    for e in by("error"): seen.setdefault(e["text"] + "  " + e["at"], e)
    for t, e in seen.items(): out.append(f"{e['type']}: {t} ({at(e)})")
    for e in by("report"): out.append(f"F8 report: {rest(e)} ({at(e)})")
    return out

def one(d):
    L = load(d)
    if not L: return f"{d.name}: empty"
    days = [e["day"] for e in L if e["what"] == "at"]
    return f"{d.name}  {mins(L[-1]['t'] - L[0]['t'])} long, days {min(days)}-{max(days)}, {sum(e['what'] == 'choice' for e in L)} choices, {len(trouble(L))} signs" if days else f"{d.name}  {mins(L[-1]['t'] - L[0]['t'])}, only the menu"

def sheets(d, L):
    from PIL import Image, ImageDraw
    pics = [e for e in L if e["what"] == "picture" and (d / "pics" / e["file"]).exists()]
    out = d / "sheets"; out.mkdir(exist_ok=True)
    for s in range(0, len(pics), 20):
        im = Image.new("RGB", (4 * 400, -(-min(20, len(pics) - s) // 4) * 245), "black"); g = ImageDraw.Draw(im)
        for i, e in enumerate(pics[s:s + 20]):
            p = Image.open(d / "pics" / e["file"]); p.thumbnail((396, 222)); x, y = i % 4 * 400, i // 4 * 245
            im.paste(p, (x, y + 20)); g.text((x + 4, y + 4), f"{e['file'][:4]}  {mins(e['t'])}  day {e['day']} {clock(e['hour'])}", "white")
        f = out / f"{s // 20:02}.jpg"; im.save(f, quality=85); print(f)

def main():
    a = sys.argv[1:]
    all_ = sorted(p.parent for p in R.glob("*/log.jsonl"))
    if not a:
        for d in all_: print(one(d))
        if not all_: print("no plays in", R)
        return
    d = pathlib.Path(a[0]) if (pathlib.Path(a[0]) / "log.jsonl").exists() else R / a[0]
    if a[0] == "last":
        if not all_: sys.exit(f"no plays in {R}")
        d = all_[-1]
    if not (d / "log.jsonl").exists(): sys.exit(f"no play {d}")
    L = load(d)
    if "--sheet" in a: return sheets(d, L)
    only = int(a[a.index("--day") + 1]) if "--day" in a else None
    if "--all" in a:
        for e in L:
            if only in (None, e["day"]): print(f"{mins(e['t']):>6} d{e['day']} {clock(e['hour'])}  {e['what']}: {rest(e)}")
        return
    print(one(d)); print("  ", rest(L[0], ("settings",))); print("   settings:", L[0].get("settings"))
    if only is None:
        print("\n== signs of trouble ==")
        for t in trouble(L): print(" -", t)
    print("\n== the play ==")
    day = place = None
    for e in L:
        if only not in (None, e["day"]): continue
        if e["day"] != day: day = e["day"]; print(f"-- day {day}")
        if e["what"] == "at" and e["place"] != place:
            place = e["place"]; print(f"{mins(e['t']):>6} {clock(e['hour'])}  [{place or 'on the way'}]")
        s = line(e)
        if s: print(f"{mins(e['t']):>6} {clock(e['hour'])}  {s}")
if __name__ == "__main__": main()

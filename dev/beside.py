"""The same views before and after a change, for the before/after page (see CLAUDE.md).

    python dev/beside.py <old commit> <folder> [view,view]      -> <folder>/before/*.jpg and <folder>/after/*.jpg

The old version goes into <folder>/old as a git worktree (its first import takes some minutes) and stays there for the next time;
`python dev/beside.py --clean <folder>` takes it away. NEVER run `git worktree remove` on it yourself: old/engine is a link to the project's engine
folder, and git deletes what is behind the link. The folder must be outside the project. Views: game/dev/beside.gd.
"""
import os, pathlib, shutil, subprocess, sys
R = pathlib.Path(__file__).resolve().parent.parent
if sys.argv[1] == "--clean":
    old = pathlib.Path(sys.argv[2]).resolve() / "old"; link = old / "engine"
    if os.path.lexists(link): os.rmdir(link)          # takes away the link only; fails on a real folder with files in it
    if os.path.lexists(link): sys.exit("the link is still there, nothing removed")
    subprocess.run(["git", "-C", str(R), "worktree", "remove", "--force", str(old)], check=True); sys.exit()
rev, out = sys.argv[1], pathlib.Path(sys.argv[2]).resolve(); only = [f"--only={sys.argv[3]}"] if len(sys.argv) > 3 else []
old = out / "old"
if not old.exists():
    subprocess.run(["git", "-C", str(R), "worktree", "add", "--detach", str(old), rev], check=True)
if not (old / "engine").exists():
    subprocess.run(["cmd", "/c", "mklink", "/J", str(old / "engine"), str(R / "engine")], check=True, stdout=subprocess.DEVNULL)
if not (old / "game" / ".godot" / "imported").exists():
    subprocess.run([str(next((R / "engine").glob("Godot_*console.exe"))), "--headless", "--path", str(old / "game"), "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
for f in ("beside.gd", "beside.tscn"): shutil.copy(R / "game" / "dev" / f, old / "game" / "dev" / f)
for root, name in ((old, "before"), (R, "after")):
    subprocess.run([sys.executable, str(root / "dev" / "hidden.py"), "engine:res://dev/beside.tscn", f"--out={(out / name).as_posix()}", *only], env={**os.environ, "IA_LOG": str(out / f"{name}.log")})
    print(name, len(list((out / name).glob("*.jpg"))), "pictures")

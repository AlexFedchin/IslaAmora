"""Run the game invisibly and silently, with real rendering (for screenshots).

    python dev/hidden.py --shots=C:/some/folder

Arguments go to the game. Set IA_LOG to a file of your own to run several at once. Godot's --headless can't render images, so the game
runs on a separate Windows desktop that is never shown, with audio disabled.
"""
import ctypes as C, os, pathlib, subprocess, sys
from ctypes import wintypes as W

ROOT = pathlib.Path(__file__).resolve().parent.parent
TIMEOUT_S = int(os.environ.get("IA_TIMEOUT", 600))
LOG = pathlib.Path(os.environ.get("IA_LOG") or ROOT / "dev" / "hidden.log")   # set IA_LOG to run several at once

class STARTUPINFO(C.Structure):
    _fields_ = [("cb", W.DWORD), ("r1", W.LPWSTR), ("desktop", W.LPWSTR), ("title", W.LPWSTR),
                *[(n, W.DWORD) for n in ("x", "y", "xs", "ys", "xc", "yc", "fill", "flags")],
                ("show", W.WORD), ("cb2", W.WORD), ("r2", C.c_void_p),
                ("i", W.HANDLE), ("o", W.HANDLE), ("e", W.HANDLE)]

class PROCESS_INFORMATION(C.Structure):
    _fields_ = [("process", W.HANDLE), ("thread", W.HANDLE), ("pid", W.DWORD), ("tid", W.DWORD)]

u, k = C.WinDLL("user32", use_last_error=True), C.WinDLL("kernel32", use_last_error=True)
u.CreateDesktopW.restype = W.HANDLE
u.CreateDesktopW.argtypes = [W.LPCWSTR, C.c_void_p, C.c_void_p, W.DWORD, W.DWORD, C.c_void_p]
k.WaitForSingleObject.argtypes = [W.HANDLE, W.DWORD]
k.TerminateProcess.argtypes = [W.HANDLE, W.UINT]
k.GetExitCodeProcess.argtypes = [W.HANDLE, C.POINTER(W.DWORD)]

def main() -> int:
    if not u.CreateDesktopW("IslaAmoraHidden", None, None, 0, 0x10000000, None):
        raise C.WinError(C.get_last_error())   # never fall back to the visible desktop
    log = LOG
    exe = next((ROOT / "engine").glob("Godot_*win64.exe"))
    where = ["--path", str(ROOT / "game")]
    if os.environ.get("IA_EXE"):          # an exported build instead (dev/release)
        exe, where = pathlib.Path(os.environ["IA_EXE"]).resolve(), []
    engine = [a[7:] for a in sys.argv[1:] if a.startswith("engine:")]   # options for Godot itself
    game = [a for a in sys.argv[1:] if not a.startswith("engine:")]
    cmd = [str(exe), *where, "--audio-driver", "Dummy", "--disable-vsync", "--log-file", str(log), *engine,
           "--", *game]
    si, pi = STARTUPINFO(), PROCESS_INFORMATION()
    si.cb, si.desktop = C.sizeof(si), "IslaAmoraHidden"
    if not k.CreateProcessW(None, C.create_unicode_buffer(subprocess.list2cmdline(cmd)), None, None,
                            False, 0, None, str(ROOT), C.byref(si), C.byref(pi)):
        raise C.WinError(C.get_last_error())
    for t in range(TIMEOUT_S):
        if not k.WaitForSingleObject(pi.process, 1000):
            break
        text = log.read_text("utf8", "replace") if t < 60 and log.exists() else ""
        if "Parse Error" in text:             # a script that doesn't compile would leave the game waiting for ever
            k.TerminateProcess(pi.process, 1)
            print("a script doesn't compile; see", log)
            print("\n".join(x for x in text.splitlines() if "Parse Error" in x)[:1500])
            return 1
    else:
        k.TerminateProcess(pi.process, 1)
        print("timed out; see", log)
        return 1
    code = W.DWORD()
    k.GetExitCodeProcess(pi.process, C.byref(code))
    print("exit", code.value, "log:", log)
    return code.value

if __name__ == "__main__":
    for attempt in range(4):
        code = main()
        if code != 0xC0000374:   # Godot's occasional crash on a cold shader cache
            break
    sys.exit(code if code < 256 else 1)

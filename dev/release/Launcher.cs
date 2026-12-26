// IslaAmora.exe: starts game/IslaAmoraGame.exe.
// Godot 4.7.2 sometimes crashes while it compiles shaders for the first time
// (heap corruption, 0xC0000374). What it compiled is kept, so this starts the
// game again when that happens, like play.ps1 does in the source tree.
// Built by dev/release/build.ps1 with the C# compiler that comes with Windows.
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;

static class Launcher
{
    [STAThread]
    static int Main(string[] args)
    {
        string dir = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "game");
        string game = Path.Combine(dir, "IslaAmoraGame.exe");
        string argLine = string.Join(" ", args.Select(a => a.Contains(" ") ? "\"" + a + "\"" : a));
        for (int i = 0; i < 5; i++)
        {
            var start = DateTime.Now;
            var p = Process.Start(new ProcessStartInfo(game, argLine) { WorkingDirectory = dir, UseShellExecute = false });
            p.WaitForExit();
            bool cold = p.ExitCode == unchecked((int)0xC0000374);
            bool lost = p.ExitCode == unchecked((int)0xC0000005);   // the graphics driver was reset: carry on from the last autosave
            if (!cold && !(lost && (DateTime.Now - start).TotalSeconds > 45)) return p.ExitCode;
        }
        return 1;
    }
}

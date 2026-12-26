# Builds the Windows game: build/IslaAmora/IslaAmora.exe (start this one), a zip of it, and an installer if Inno Setup 6 is there.
#   powershell -File dev/release/build.ps1 [-Version 1.0.0] [-NoPack]
# Needs the Godot 4.7.2 export templates (%APPDATA%\Godot\export_templates).
param([string]$Version = "1.0.0", [switch]$NoPack)
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$stage = "$root\build\IslaAmora"
$godot = Get-ChildItem "$root\engine\Godot_*win64_console.exe" | Select-Object -First 1
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force "$stage\game" | Out-Null

# 1. the game
python "$root\dev\credits.py"
$cfg = "$root\game\export_presets.cfg"
[IO.File]::WriteAllText($cfg, ([IO.File]::ReadAllText($cfg) -replace '(?m)^(application/(file|product)_version)=.*$', "`$1=`"$Version.0`""))
& $godot.FullName --headless --path "$root\game" --import 2>&1 | Out-Null
& $godot.FullName --headless --path "$root\game" --export-release Windows "$stage\game\IslaAmoraGame.exe" 2>&1 | Out-File "$root\build\export.log"
if (-not (Test-Path "$stage\game\IslaAmoraGame.pck")) { throw "Export failed: see build\export.log" }

# 2. the launcher, which starts the game again if Godot crashes over its first shaders
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize "/win32icon:$root\game\icon.ico" "/out:$stage\IslaAmora.exe" "$PSScriptRoot\Launcher.cs"
if (-not (Test-Path "$stage\IslaAmora.exe")) { throw "Launcher build failed" }
Copy-Item "$PSScriptRoot\ReadMe.txt" "$stage\ReadMe.txt"
Copy-Item "$root\CREDITS.md" "$stage\Credits.txt"
if ($NoPack) { exit 0 }

# 3. zip and installer
$zip = "$root\build\IslaAmora-$Version-Windows.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Fastest
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($iscc) { & $iscc /Q "/DVersion=$Version" "/DStage=$stage" "/DOut=$root\build" "/DIcon=$root\game\icon.ico" "$PSScriptRoot\installer.iss" }
Get-ChildItem "$root\build" -File | ForEach-Object { "{0,-40} {1,8:N0} MB" -f $_.Name, ($_.Length / 1MB) }

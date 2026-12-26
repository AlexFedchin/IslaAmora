; Isla Amora installer (Inno Setup 6), built by build.ps1. For the current user, no admin prompt.
[Setup]
AppId={{B7C6F2D4-3A61-4E0B-8E77-15A40A7E61A2}
AppName=Isla Amora
AppVersion={#Version}
AppPublisher=Isla Amora
DefaultDirName={autopf}\Isla Amora
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#Out}
OutputBaseFilename=IslaAmora-{#Version}-Setup
SetupIconFile={#Icon}
UninstallDisplayIcon={app}\IslaAmora.exe
WizardStyle=modern dark
Compression=lzma2/fast
LZMANumBlockThreads=8

[Tasks]
Name: desktopicon; Description: "Put a shortcut on the desktop"

[Files]
Source: "{#Stage}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\Isla Amora"; Filename: "{app}\IslaAmora.exe"
Name: "{autodesktop}\Isla Amora"; Filename: "{app}\IslaAmora.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\IslaAmora.exe"; Description: "Go to the island"; Flags: nowait postinstall skipifsilent

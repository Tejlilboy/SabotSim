; Setup program of Sabot Simulator. Built by build.sh, which passes the version.
#ifndef Version
  #error Run source/installer/build.sh
#endif
#define Name "Sabot Simulator"
#define Exe "SabotSimulator.exe"

[Setup]
; Never change the AppId: Windows uses it to see that a new version replaces the old one.
AppId={{7C0B7E52-3B7C-4C0E-9E0B-5AB07510A7E1}
AppName={#Name}
AppVersion={#Version}
AppVerName={#Name} {#Version}
VersionInfoVersion={#Version}
DefaultDirName={autopf}\{#Name}
DefaultGroupName={#Name}
DisableProgramGroupPage=yes
DisableDirPage=no
; Only for this user, so Windows never asks for an administrator.
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\..\build
OutputBaseFilename=SabotSimulator_Setup_v{#Version}
SetupIconFile=sabot.ico
WizardStyle=modern
WizardSmallImageFile=setup_small.bmp
UninstallDisplayIcon={app}\{#Exe}
UninstallDisplayName={#Name}
Compression=lzma2/max
SolidCompression=yes
CloseApplications=yes

[Tasks]
Name: "desktopicon"; Description: "Put an icon on the desktop"

[Files]
Source: "..\..\build\{#Exe}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#Name}"; Filename: "{app}\{#Exe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#Exe}"; Description: "Play {#Name}"; Flags: nowait postinstall skipifsilent

; Settings, scores and layouts are in %APPDATA%\Godot\app_userdata\Sabot Simulator. Setup and uninstall never touch them.

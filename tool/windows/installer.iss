; The Windows installer (Inno Setup 6). Made by installer.ps1, which passes
; Version, App (the release build), Runtime (Visual C++) and Root.

[Setup]
; Never change: it is how Windows knows a new version from another app.
AppId={{0404E960-CFBC-466F-B695-A536040587C7}
AppName=Encore Sheets
AppVersion={#Version}
AppVerName=Encore Sheets {#Version}
AppPublisher=Encore Sheets
AppPublisherURL=https://encoresheets.com
; For this user only, so it asks for no administrator.
PrivilegesRequired=lowest
DefaultDirName={autopf}\Encore Sheets
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
; The app holds this while it runs (windows/runner/incoming_files.cpp).
AppMutex=EncoreSheetsRunning
SetupIconFile={#Root}\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\encore_sheets.exe
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
OutputDir={#Root}\build\installer
OutputBaseFilename=EncoreSheets-{#Version}-windows-setup

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[InstallDelete]
; What an older version had and this one doesn't.
Type: filesandordirs; Name: "{app}\data"
Type: files; Name: "{app}\*.dll"

[Files]
Source: "{#App}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#Runtime}\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Root}\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "{#Root}\NOTICE"; DestDir: "{app}"; DestName: "NOTICE.txt"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Encore Sheets"; Filename: "{app}\encore_sheets.exe"
Name: "{autodesktop}\Encore Sheets"; Filename: "{app}\encore_sheets.exe"; Tasks: desktopicon

[Registry]
; The app writes these itself when it starts; uninstalling takes them away.
; The library stays: it is in the user's own folders.
Root: HKCU; Subkey: "Software\Classes\Applications\encore_sheets.exe"; Flags: dontcreatekey uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\EncoreSheets.Package"; Flags: dontcreatekey uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\.encorescore"; Flags: dontcreatekey uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\.encoresetlist"; Flags: dontcreatekey uninsdeletekey

[Run]
Filename: "{app}\encore_sheets.exe"; Description: "{cm:LaunchProgram,Encore Sheets}"; Flags: nowait postinstall skipifsilent

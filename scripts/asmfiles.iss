; ASMFiles installer. Build with Inno Setup 6 or newer:
;   ISCC.exe scripts\asmfiles.iss
; Artifacts are written under dist\installer; generated output is git-ignored.

#define MyAppName "ASMFiles"
#define MyAppVersion "0.1.0"
#define MyAppPublisher "ASMFiles"
#define MyAppURL "https://github.com/Marco260104/ASMFiles"
#define MyAppExeName "asmfiles.exe"

[Setup]
AppId={{9F2E8B4D-7E6B-4C45-9F3B-0C59A4D5A901}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=..\dist\installer
OutputBaseFilename=asmfiles-setup-{#MyAppVersion}-x64
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
UninstallDisplayIcon={app}\{#MyAppExeName}
WizardStyle=modern
ChangesAssociations=no
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "..\asmfiles\target\release\asmfiles.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\asmfiles\README.md"; DestDir: "{app}"; DestName: "ASMFiles-README.md"; Flags: ignoreversion
Source: "..\scripts\portable-readme.txt"; DestDir: "{app}"; DestName: "README.txt"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Parameters: "--gui"

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch ASMFiles Graphical Explorer"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{autoprograms}\{#MyAppName}"
Type: filesandordirs; Name: "{app}"

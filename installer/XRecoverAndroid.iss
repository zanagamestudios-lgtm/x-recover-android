; Inno Setup 6 script for X Recover Android
; Build: ISCC.exe installer\XRecoverAndroid.iss  (after `flutter build windows --release`)

#define AppName "X Recover Android"
#define AppVersion "1.0.0"
#define AppExe "XRecoverAndroid.exe"
#define BuildDir "..\build\windows\x64\runner\Release"

[Setup]
AppId={{6F0B1C3E-8A54-4E3B-9C7D-2B1A5E9D4F21}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Zana Game Studios
AppPublisherURL=https://github.com/zanagamestudios-lgtm/x-recover-android
AppSupportURL=https://github.com/zanagamestudios-lgtm/x-recover-android/issues
AppCopyright=Copyright (C) 2026 Zana Game Studios
LicenseFile=..\LICENSE.md
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=XRecoverAndroid-{#AppVersion}-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{app}\adb\adb.exe"; Parameters: "kill-server"; Flags: runhidden skipifdoesntexist; RunOnceId: "KillAdb"

; =============================================================================
; KALLAH POS - Windows Customer Installer (Inno Setup 6)
; - Per-user VS Code-style install (%LOCALAPPDATA%\Programs\KALLAH POS)
; - Zero UAC admin prompt required for install or silent auto-updates
; - Preserves encrypted SQLCipher DB & activation in %APPDATA%\dnatechy\KALLAH POS
; - Supports silent in-place upgrade + automatic relaunch:
;     KALLAH_POS_Setup_<ver>.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS
; =============================================================================

#ifndef MyAppVersion
  #define MyAppVersion "1.0.0"
#endif

#define MyAppName "KALLAH POS"
#define MyAppPublisher "DNA Techy"
#define MyAppURL "https://kallah.in"
#define MyAppExeName "KALLAH_POS.exe"
#define MyReleaseDir "..\..\build\windows\x64\runner\Release"

[Setup]
; Stable GUID ensures every future version upgrades in place cleanly.
AppId={{8E4C7F2A-3D91-4B6E-9A55-2F1C8D6B4E73}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=output
OutputBaseFilename=KALLAH_POS_Setup_{#MyAppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
UninstallDisplayName={#MyAppName}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
CloseApplicationsFilter=*.exe,*.dll
RestartApplications=no
; Never touch user data (%APPDATA%\dnatechy\KALLAH POS) during upgrade/uninstall.
DisableDirPage=auto

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: checkedonce

[Files]
; Bundle the full Flutter Windows Release output (KALLAH_POS.exe, DLLs, data\, native assets).
Source: "{#MyReleaseDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"
Name: "{group}\Uninstall {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon; IconFilename: "{app}\{#MyAppExeName}"

[Run]
; Interactive install: user-checked launch option.
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent runascurrentuser
; Silent auto-update (/VERYSILENT): automatically relaunches KALLAH POS like VS Code!
Filename: "{app}\{#MyAppExeName}"; Flags: nowait postinstall skipifnotsilent runascurrentuser

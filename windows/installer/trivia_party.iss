; Instalador de Windows (Inno Setup 6). Genera TriviaPartySetup-<versión>.exe
; Uso: ISCC.exe /DAppVersion=1.0.0 windows\installer\trivia_party.iss
; (después de `flutter build windows --release`)

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{6C3CE1A0-7B1D-4E8B-9C2F-3A5D8E1F0B42}
AppName=Trivia Party
AppVersion={#AppVersion}
AppPublisher=Equipo Trivia Party
DefaultDirName={autopf}\Trivia Party
DefaultGroupName=Trivia Party
UninstallDisplayIcon={app}\trivia_party.exe
OutputDir=..\..\build\installer
OutputBaseFilename=TriviaPartySetup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Trivia Party"; Filename: "{app}\trivia_party.exe"
Name: "{autodesktop}\Trivia Party"; Filename: "{app}\trivia_party.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\trivia_party.exe"; Description: "{cm:LaunchProgram,Trivia Party}"; Flags: nowait postinstall skipifsilent

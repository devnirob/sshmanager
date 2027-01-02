[Setup]
AppId=io.github.devnirob.sshmanager
AppName=SSH Manager
AppVersion=2.4.0
AppPublisher=Devnirob
AppPublisherURL=https://github.com/devnirob/sshmanager
DefaultDirName={localappdata}\Programs\SSH Manager
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputBaseFilename=SSH-Manager-2.4.0-Windows-x64-Setup
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\sshmanager.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{autoprograms}\SSH Manager"; Filename: "{app}\sshmanager.exe"
[Run]
Filename: "{app}\sshmanager.exe"; Description: "Open SSH Manager"; Flags: nowait postinstall skipifsilent

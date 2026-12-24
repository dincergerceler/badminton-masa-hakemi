; Badminton Masa Hakemi (Flutter 2.0) - Inno Setup Kurulum Betigi
#define MyAppName "Badminton Masa Hakemi"
#define MyAppVersion "2.0"
#define MyAppExe "badminton_masa_hakemi.exe"

[Setup]
AppId={{B7E4A2C1-5D3F-4A8E-9C61-2F0D7A9E4B13}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=DARG Studios
VersionInfoCompany=DARG Studios
VersionInfoProductName={#MyAppName}
AppContact=bydincer@hotmail.com
DefaultDirName={autopf}\{#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=Output
OutputBaseFilename=BadmintonMasaHakemi_Kurulum_v2
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "desktopicon"; Description: "Masaüstüne kısayol oluştur"; GroupDescription: "Ek görevler:"

[Files]
; Flutter Windows uygulamasinin calismasi icin exe + dll + data klasoru birlikte kopyalanir
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; Canli skor izleyici web sablonu (index.html + tbf_logo.png) uygulama dizinine eklenir
Source: "web_spectator\*"; DestDir: "{app}\web_spectator"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExe}"; Description: "{#MyAppName} programını şimdi başlat"; Flags: nowait postinstall skipifsilent

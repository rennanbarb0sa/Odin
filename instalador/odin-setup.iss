; Instalador do Odin - compile com o Inno Setup 6.3+ (https://jrsoftware.org/isinfo.php)
; Abra este arquivo no Inno Setup e clique em Build > Compile. O Odin-Setup-x.y.z.exe sai na pasta Output.

#define MyAppName "Odin"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Rennan"
#define MyAppURL "https://github.com/rennanbarb0sa/Odin"

[Setup]
AppId={{8E3B6F0A-5C1D-4C9B-9A7E-0D1F2A3B4C5D}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}/issues
DefaultDirName={autopf}\Odin
DefaultGroupName=Odin
DisableProgramGroupPage=yes
LicenseFile=..\LICENSE
OutputDir=Output
OutputBaseFilename=Odin-Setup-{#MyAppVersion}
SetupIconFile=..\odin.ico
UninstallDisplayIcon={app}\odin.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\Odin.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Iniciar Odin.bat"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\odin.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Odin"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File ""{app}\Odin.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\odin.ico"
Name: "{autodesktop}\Odin"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File ""{app}\Odin.ps1"""; WorkingDir: "{app}"; IconFilename: "{app}\odin.ico"; Tasks: desktopicon

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File ""{app}\Odin.ps1"""; Description: "Abrir o Odin agora"; Flags: postinstall nowait skipifsilent

[UninstallRun]
; Remove as tarefas agendadas criadas pelo Odin (iniciar com o Windows, monitor, manutenção)
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -Command ""Get-ScheduledTask -TaskName 'Odin - *' -EA SilentlyContinue | Unregister-ScheduledTask -Confirm:$false"""; Flags: runhidden; RunOnceId: "OdinTasks"

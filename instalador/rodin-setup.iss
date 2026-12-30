; Instalador do ROdin (Inno Setup 6). O GitHub Actions compila sozinho a cada versão:
;   ISCC.exe /DMyAppVersion=1.2.11 instalador\rodin-setup.iss
; O ROdin.exe precisa estar na raiz do repositório antes (o workflow compila ele primeiro).

#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#define MyAppName "ROdin"
#define MyAppPublisher "Rennan"
#define MyAppURL "https://github.com/rennanbarb0sa/Odin"

[Setup]
; mesmo AppId do Odin 1.0: instala por cima da versão antiga
AppId={{8E3B6F0A-5C1D-4C9B-9A7E-0D1F2A3B4C5D}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}/issues
AppUpdatesURL={#MyAppURL}/releases
VersionInfoVersion={#MyAppVersion}
DefaultDirName={autopf}\Odin
DefaultGroupName=ROdin
DisableProgramGroupPage=yes
LicenseFile=..\LICENSE
InfoBeforeFile=privacidade.txt
OutputDir=Output
OutputBaseFilename=ROdin-Setup-{#MyAppVersion}
SetupIconFile=..\odin.ico
UninstallDisplayIcon={app}\ROdin.exe
UninstallDisplayName=ROdin
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
CloseApplications=yes

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\ROdin.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Odin.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\modulos\*"; DestDir: "{app}\modulos"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\NOVIDADES.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Iniciar ROdin.bat"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\odin.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[InstallDelete]
; sobras do Odin 1.0 e dos apps separados que saíram
Type: files; Name: "{app}\Iniciar Odin.bat"
Type: files; Name: "{app}\Conversor.ps1"
Type: files; Name: "{app}\Iniciar Conversor.bat"
Type: files; Name: "{autoprograms}\Odin.lnk"
Type: files; Name: "{autodesktop}\Odin.lnk"

[Icons]
Name: "{autoprograms}\ROdin"; Filename: "{app}\ROdin.exe"; WorkingDir: "{app}"; Comment: "Central gratuita do seu PC, celular Android e TV"; AppUserModelID: "Rennan.ROdin"
Name: "{autodesktop}\ROdin"; Filename: "{app}\ROdin.exe"; WorkingDir: "{app}"; Tasks: desktopicon; AppUserModelID: "Rennan.ROdin"

[Run]
Filename: "{app}\ROdin.exe"; Description: "Abrir o ROdin agora"; Flags: postinstall nowait skipifsilent shellexec

[Code]
{ Pergunta sobre os dados antes de tudo e roda a limpeza (modulos\Desinstalar.ps1) antes de apagar o programa.
  Sem janela (/VERYSILENT) mantém os dados; com /TUDO apaga. }
var
  ApagarTudo: Boolean;

function InitializeUninstall(): Boolean;
var
  R: Integer;
begin
  Result := True;
  ApagarTudo := Pos('/TUDO', Uppercase(GetCmdTail)) > 0;
  if ApagarTudo or UninstallSilent then Exit;
  R := TaskDialogMsgBox('Apagar também os dados do ROdin?',
    'São as configurações, o histórico e os programas que o ROdin baixou (ADB, FFmpeg e outros). Seus backups e arquivos convertidos não são apagados.' + #13#10#13#10 +
    'Os ajustes que o ROdin fez no Windows continuam valendo. Se quiser desfazer, cancele agora e use Otimizar > Central Desfazer.',
    mbConfirmation, MB_YESNOCANCEL, ['Manter os dados'#13#10'Se instalar de novo, tudo volta como estava.', 'Apagar os dados', 'Cancelar'], 0);
  Result := R <> IDCANCEL;
  ApagarTudo := R = IDNO;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Cod: Integer;
  P: String;
begin
  if CurUninstallStep = usUninstall then
  begin
    P := '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\modulos\Desinstalar.ps1') + '"';
    if ApagarTudo then P := P + ' -Tudo';
    Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), P, '', SW_HIDE, ewWaitUntilTerminated, Cod);
  end;
end;

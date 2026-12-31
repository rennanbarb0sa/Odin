# Gravar tela: grava de verdade com o FFmpeg oficial mais novo (o mesmo que o ROdin baixa), para pelo botão e avisa quando a gravação cai.
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1'); $txt = Get-TextoOdin $raiz
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
$t = Join-Path $env:TEMP "rodin-gravar-$PID"; New-Item -ItemType Directory $t | Out-Null
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$zip = Join-Path $t 'f.zip'; for ($i = 1; $i -le 3; $i++) { try { Invoke-WebRequest -UseBasicParsing 'https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl-shared.zip' -OutFile $zip; break } catch { if ($i -eq 3) { throw } } }
Expand-Archive $zip (Join-Path $t 'ff'); $ff = @(Get-ChildItem (Join-Path $t 'ff') -Recurse -Filter ffmpeg.exe)[0].FullName; "FFmpeg: $(@(& $ff -version)[0])" | Out-Host

# o resto do ROdin, no mínimo que a página precisa
$script:Logs = New-Object Collections.ArrayList; function Log($m) { [void]$script:Logs.Add("$m"); "   log: $m" | Out-Host }
$script:Avisos = @(); function Show-Aviso($m, $x) { $script:Avisos += "$x|$m" }; function Confirm { $true }; function Notify-Acao { }
function Brush([string]$h) { (New-Object Windows.Media.BrushConverter).ConvertFromString($h) }; function Fmt($n) { "$n B" }; function Need-CvMotor { $true }; function Check-CvMotores { }
function Add-TypeCache($n, $c) { Add-Type -TypeDefinition $c }
$AccentHex = '#60CDFF'; $AccentSel = '#2660CDFF'; $Handlers = @{}; $Sync = @{}; $script:OdinCfgDir = Join-Path $t 'cfg'; $script:JanelaPronta = $false
function Send($k, $v) { & $Handlers[$k] $v }
function Start-Task($n, $c, $Arg) { $ErrorActionPreference = 'Continue'; . ([scriptblock]::Create($c.ToString())) }
. ([scriptblock]::Create([regex]::Match($txt, '(?s)function Set-NomesXaml.*?\r?\n\}').Value))
$script:CvRunner = [regex]::Match([IO.File]::ReadAllText((Join-Path $raiz 'modulos\Conversor.ps1')), "(?s)\`$script:CvRunner = @'\r?\n(.*?)\r?\n'@").Groups[1].Value; $script:CvT = @{ ffmpeg = $ff; ffprobe = (Join-Path (Split-Path $ff) 'ffprobe.exe'); magick = $ff }
. (Join-Path $raiz 'modulos\GravarTela.ps1')

$win = New-Object Windows.Window; $win.Title = 'Teste do ROdin'; $win.Width = 900; $win.Height = 600; $win.Background = Brush '#D03030'
foreach ($k in 'Ghost', 'IconBtn') { $win.Resources.Add($k, (New-Object Windows.Style([Windows.Controls.Button]))) }; $win.Resources.Add('Icons', (New-Object Windows.Media.FontFamily('Segoe MDL2 Assets')))
$gd = New-Object Windows.Controls.Grid; $win.Content = $gd; [void](Init-GravarTela $win $gd); $script:GrPage.Visibility = 'Visible'
$script:GrCfg.Pasta = Join-Path $t 'videos'; $script:GrCfg.Conta = 'Sem'; $chkGrMic.IsChecked = $false; $win.Show()
function Esperar([double]$s, [scriptblock]$ate = { $false }) {
    $fr = New-Object Windows.Threading.DispatcherFrame; $lim = (Get-Date).AddSeconds($s); $tm = New-Object Windows.Threading.DispatcherTimer; $tm.Interval = [TimeSpan]::FromMilliseconds(100)
    $tm.Add_Tick({ if ((Get-Date) -gt $lim -or (& $ate)) { $tm.Stop(); $fr.Continue = $false } }.GetNewClosure()); $tm.Start(); [Windows.Threading.Dispatcher]::PushFrame($fr)
}
function Clicar { $btnGrGravar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent))) }
function Videos { @(Get-ChildItem $script:GrCfg.Pasta -File -EA SilentlyContinue | Where-Object { $_.Extension -in '.mp4', '.mkv', '.webm' }) }
function Duracao($a) { [double]::Parse((& $script:CvT.ffprobe -v error -show_entries format=duration -of csv=p=0 $a), [Globalization.CultureInfo]::InvariantCulture) }

'== Tela inteira'
Start-Task 'dispositivos' $script:GrJobDisp @{ Ff = $ff }
Clicar; Esperar 5
Ok ($script:GrRec -and $script:GrBarra.W.IsVisible -and $script:GrBarra.T.Text -match '^00:0[3-5]$') "o contador continua na tela ($(if ($script:GrBarra) { $script:GrBarra.T.Text }))"
Ok ($btnGrGravar.Tag -eq 'gravando' -and $tGrGravando.Visibility -eq 'Visible' -and $tGrGravando.Text -match '^00:0') 'a página mostra que está gravando'
Clicar
Ok (-not $script:GrRec -and -not $script:GrBarra -and $null -eq $btnGrGravar.Tag -and $tGrGravando.Visibility -eq 'Collapsed') 'o botão vermelho para a gravação'
$v = @(Videos); Ok ($v.Count -eq 1 -and (Duracao $v[0].FullName) -gt 2) 'o vídeo foi salvo inteiro'; Ok (-not $script:Avisos.Count) 'sem aviso de erro'

'== Pausar e parar pela barra'
Clicar; Esperar 3; Set-GrPausa; Ok $script:GrRec.Pausado 'pausou'; Esperar 1.5; Ok ($null -ne $script:GrRec) 'pausada, continua aberta'; Set-GrPausa; Esperar 3; Stop-GrGravacao $false
Ok (@(Videos).Count -eq 2 -and (Duracao (Videos | Sort-Object LastWriteTime | Select-Object -Last 1).FullName) -gt 3) 'juntou as duas partes'

'== Uma janela (Configurações do Windows, que pelo nome sai toda preta)'
function Luz($a) { $o = & $ff -hide_banner -loglevel error -ss 1 -i $a -vf 'signalstats,metadata=print:key=lavfi.signalstats.YMAX:file=-' -frames:v 1 -f null -; [double](@($o | Where-Object { $_ -match 'YMAX=' })[0] -replace '.*=', '') }
Start-Process ms-settings:about; $h = $null; Esperar 20 { [bool](Get-Process ApplicationFrameHost -EA SilentlyContinue | Where-Object MainWindowTitle) }; Esperar 3
$tit = [string]@(Get-Process ApplicationFrameHost | Where-Object MainWindowTitle)[0].MainWindowTitle
$script:GrCfg.Modo = 'janela'; Update-GrAlvo; Ok ($cbGrAlvo.Items.Contains($tit)) "a lista tem a janela $tit"; $cbGrAlvo.SelectedItem = $tit
Clicar; Esperar 4; $c = $script:GrRec.Cap; Ok ($c.W -gt 200 -and $c.H -gt 200) "grava a janela ($($c.W)x$($c.H))"; Clicar
$u = (Videos | Sort-Object LastWriteTime | Select-Object -Last 1).FullName; Ok (@(Videos).Count -eq 3 -and (Luz $u) -gt 60) "e o vídeo não sai preto ($(Luz $u))"

'== Janela que sumiu e FFmpeg que cai no meio'
Get-Process SystemSettings -EA SilentlyContinue | Stop-Process -Force; Esperar 3; $script:Avisos = @(); Clicar
Ok (-not $script:GrRec -and $script:Avisos.Count -eq 1 -and $script:Avisos[0] -match 'não está mais aberta') 'janela fechada: avisa e não começa'; Ok (@(Videos).Count -eq 3) 'e não finge que salvou'
$script:GrCfg.Modo = 'tela'; $script:GrMons = @(Get-GrMonitores); $script:Avisos = @(); Clicar; Esperar 9; $script:GrRec.Proc.P.Kill(); Esperar 5 { -not $script:GrRec }
Ok (-not $script:GrRec -and $script:Avisos.Count -eq 1 -and $script:Avisos[0] -match 'antes da hora') 'FFmpeg fechado no meio: avisa'; Ok (@(Videos).Count -eq 4) 'e salva o que deu'
$script:CvT.ffmpeg = 'C:\nao-existe\ffmpeg.exe'; $script:Avisos = @(); Clicar; Esperar 5 { -not $script:GrRec }; Ok (-not $script:GrRec -and $script:Avisos.Count -eq 1) 'FFmpeg que não abre: avisa'

$win.Close(); Remove-Item $t -Recurse -Force -EA SilentlyContinue
if ($falhas) { throw "$falhas falha(s) no Gravar tela" }; 'Gravar tela: tudo certo.'

# só no teste: roda dentro do ROdin aberto
$script:GcDir = 'C:\gancho'; New-Item -ItemType Directory -Force $script:GcDir | Out-Null; $script:GcI = 0; $script:GcN = 0; $script:GcEsp = 0
function GcFoto($el, $nome) {
    $w = [int]$el.ActualWidth; $h = [Math]::Min(1700, [int]$el.ActualHeight); if (-not $w -or -not $h) { "vazio $nome" >> C:\gancho\r.txt; return }
    $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen(); $rc = New-Object Windows.Rect 0, 0, $w, $h
    $dc.DrawRectangle($win.Background, $null, $rc); $dc.DrawRectangle((New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromRgb(24, 24, 28))), $null, $rc)
    $vb = New-Object Windows.Media.VisualBrush $el; $vb.Stretch = 'None'; $vb.AlignmentX = 'Left'; $vb.AlignmentY = 'Top'; $dc.DrawRectangle($vb, $null, $rc); $dc.Close()
    $rt = New-Object Windows.Media.Imaging.RenderTargetBitmap $w, $h, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32); $rt.Render($dv)
    $en = New-Object Windows.Media.Imaging.JpegBitmapEncoder; $en.QualityLevel = 80; $en.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rt)); $fs = [IO.File]::Create("C:\gancho\$nome.jpg"); $en.Save($fs); $fs.Close()
    "foto $nome ${w}x$h janela $([int]$win.ActualWidth)" >> C:\gancho\r.txt
}
$script:GcPassos = @({ function script:GcAcha($v, $tipo) { if ($v -is $tipo) { $v }; for ($i = 0; $i -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($v); $i++) { GcAcha ([Windows.Media.VisualTreeHelper]::GetChild($v, $i)) $tipo } }
  function script:Dz($t) { $t >> C:\gancho\r.txt }; function script:Tx($r) { (@(GcAcha $r ([Windows.Controls.TextBlock]) | % { $_.Text } | ? { $_ -and $_ -notmatch '^[\uE000-\uF8FF]$' }) -join ' | ') }; function script:Bt($raiz, $t) { $b = @(GcAcha $raiz ([Windows.Controls.Button]) | ? { "$($_.Content)" -like $t -and $_.IsVisible })[0]; if ($b) { Invoke-Clique $b } else { Dz "sem botao $t" } }
  function script:Notify-Acao { $script:UltAc = $args[2]; Dz "NOTIFICA: $($args[0]) / $($args[1] -replace "`n", ' ; ') / $($args[4])" }; function script:Show-Aviso($m) { Dz "AVISO: $m" }
  function script:Viv { "calmo=$(@(Get-Process calmo -EA SilentlyContinue).Count) teimoso=$(@(Get-Process teimoso -EA SilentlyContinue).Count) edge=$([bool]@(Get-Process msedge -EA SilentlyContinue).Count)" }
  $env:ADBFALSO = 'C:\gancho\adb.txt'; [IO.File]::WriteAllText($env:ADBFALSO, "celcai`t1`ncelcon`t1`ncelmdns`t1`nteima`t1`n"); $Sync.Adb = 'C:\adbf.exe'; function script:Set-AdbStatus { $Sync.Adb = 'C:\adbf.exe' }; $script:MobAvisosFeito = 'SNCEL'; $script:CelAutoTentou = $true
  $script:Cfg.CelSalvos = @([pscustomobject]@{ Id = 'SNCEL'; Nome = 'S24 Ultra'; Mod = 'SM-S928B'; Apelido = ''; Ip = '192.168.16.30'; Porta = '5000'; Uso = '2026-12-28T10:00:00' }, [pscustomobject]@{ Id = 'SNA34'; Nome = 'A34 5G'; Mod = 'SM-A346M'; Apelido = ''; Ip = '192.168.1.105'; Porta = '34999'; Uso = '2026-12-20T10:00:00' })
  $win.Width = 1440; $win.Height = 1100; $win.Height = 1500; Go-Page 'pAndroid'; Set-SubAba $wpMobAbas 'Visão geral'; Start-Task 'Procurar celulares' $jobDevs; $script:GcEsp = 5 },
{ Dz "1 cartao: $($tMobDevNome.Text) / $($tMobDevSub.Text) aparelhos=$(@($script:MobDevs | ? { $_ }).Count)"; Dz "1 salvos: $(Tx $spMobSalvos)"; GcFoto $win.Content 'v1_conectado'; GcFoto $spMobSalvos 'v4_salvos'; Invoke-Clique $btnMobDesconectar; $script:GcEsp = 7 },
{ Dz "2 msg: $($tMobSalvosRes.Text)"; Dz "2 cartao: $($tMobDevNome.Text) aparelhos=$(@($script:MobDevs | ? { $_ }).Count) adb=$((& C:\adbf.exe devices) -match 'SNCEL|16\.30') cfg=$($script:Cfg.CelDeslig.Id)"; Dz "2 textos: $($tMobDevSub.Text) || $($tAdbStatus.Text)"; GcFoto $win.Content 'v2_desconectado'; GcFoto $spMobSalvos 'v5_salvos'
  Add-Content $env:ADBFALSO "celmdns`t1"; Start-Task 'Procurar celulares' $jobDevs; $script:GcEsp = 4 },
{ Dz "3 voltou sozinho? aparelhos=$(@($script:MobDevs | ? { $_ }).Count)"; Start-CelSalvo (@($script:Cfg.CelSalvos)[0]); $script:GcEsp = 9 },
{ Dz "4 conectar: aparelhos=$(@($script:MobDevs | ? { $_ }).Count) $($tMobDevNome.Text) cfg=[$($script:Cfg.CelDeslig.Id)]"; Bt $spMobSalvos '*esconectar*'; $script:GcEsp = 7 },
{ Dz "5 pelo cartao salvo: $($tMobSalvosRes.Text) aparelhos=$(@($script:MobDevs | ? { $_ }).Count)"
  $cs = 'using System;using System.Windows.Forms;class P{[STAThread]static void Main(){var f=new Form();f.Text="x";NAO Application.Run(f);}}'
  Add-Type -TypeDefinition ($cs -replace 'NAO', '') -ReferencedAssemblies System.Windows.Forms -OutputAssembly C:\calmo.exe -OutputType WindowsApplication
  Add-Type -TypeDefinition ($cs -replace 'NAO', 'f.FormClosing+=(s,e)=>{e.Cancel=true;};' -replace 'class P', 'class Q') -ReferencedAssemblies System.Windows.Forms -OutputAssembly C:\teimoso.exe -OutputType WindowsApplication
  Start-Process C:\calmo.exe; Start-Process C:\teimoso.exe; Start-Process msedge 'about:blank' -EA SilentlyContinue
  foreach ($c in $oPower, $oRam, $oOverlay, $oRec, $oNotif, $oPausar, $oLaunch, $oPrio) { $c.IsChecked = $false }; $oReabrir.IsChecked = $true; $script:GcEsp = 6 },
{ $script:Cfg.Fechar = @('calmo', 'teimoso'); Go-Page 'pPartida'; Load-PartidaProcs; Dz "6 lista: $(($wpPartidaProcs.Children | % { "$($_.Tag)=$($_.IsChecked)" }) -join ' ')"
  $e = @($wpPartidaProcs.Children | ? { $_.Tag -eq 'msedge' })[0]; if ($e) { $e.IsChecked = $true; Invoke-Clique $e; Dz "6 marcou edge: $((gc C:\ProgramData\Odin\config.json -Raw | ConvertFrom-Json).Fechar -join ',')"; $e.IsChecked = $false; Invoke-Clique $e; Dz "6 desmarcou: $((gc C:\ProgramData\Odin\config.json -Raw | ConvertFrom-Json).Fechar -join ',')" }; Dz "6 vivos: $(Viv)"; Start-Partida; $script:GcEsp = 12 },
{ Dz "7 depois: $(Viv)"; Dz "7 tela: $($tPartidaFech.Text) reabrir=$($btnPartidaReabrir.Visibility)"; GcFoto $win.Content 'v3_partida'; & $script:UltAc; $script:GcEsp = 3 },
{ Dz "8 reabriu: $(Viv) texto=$($tPartidaFech.Text)"; Stop-Partida; $script:GcEsp = 3 },
{ Dz "9 encerrou: $(Viv) faixa=$($spPartidaFech.Visibility)"; $pr = Get-Process teimoso | select -First 1; $script:RodinIni = (Get-Date); $script:Perfis['tst'] = @{ Id = 'tst'; Nome = 'Jogo'; Exe = 'C:\teimoso.exe'; Partida = $true; Gpu = $false; Prio = $false; Fso = $false }; $script:JogoAtivo = $null; Start-JogoSessao @{ Id = 'tst'; Nome = 'Jogo'; Dir = 'C:\' } $pr; $script:GcEsp = 9 },
{ Dz "10 jogo ja aberto: $(Viv) ligada=$([bool]$script:Partida)"; Stop-Partida; $script:JogoAtivo = $null; $script:RodinIni = (Get-Date).AddHours(-1); $pr = Get-Process teimoso | select -First 1; Start-JogoSessao @{ Id = 'tst'; Nome = 'Jogo'; Dir = 'C:\' } $pr; $script:GcEsp = 11 },
{ Dz "11 jogo novo: $(Viv) $($tPartidaFech.Text)"; Stop-Partida; $script:Perfis.Remove('tst'); $script:GcEsp = 3 },
{ Dz "12 fim: $(Viv)"; foreach ($e in @($Error | ? { $_.InvocationInfo.ScriptName -match 'Odin.ps1|modulos' } | select -First 14)) { Dz "erro: $($e.Exception.Message) @ $(Split-Path $e.InvocationInfo.ScriptName -Leaf) $($e.InvocationInfo.ScriptLineNumber)" }; gc C:\ProgramData\Odin\erros.txt -EA SilentlyContinue | select -Last 10 | % { Dz "arq: $_" } }
)
$script:GcT = New-Object Windows.Threading.DispatcherTimer; $script:GcT.Interval = [TimeSpan]::FromMilliseconds(1500)
$script:GcT.Add_Tick({
    $script:GcN++; if ($script:GcN -lt 8) { return }
    if ($script:GcEsp -gt 0) { $script:GcEsp--; return }
    if ($script:GcI -ge $script:GcPassos.Count) { $script:GcT.Stop(); try { [IO.File]::WriteAllText('C:\gancho\log.txt', $script:LogTudo.ToString()) } catch {}; 'FIM' >> C:\gancho\r.txt; [Environment]::Exit(0) }
    $p = $script:GcPassos[$script:GcI]; $script:GcI++
    try { . $p } catch { "ERRO passo $($script:GcI): $($_.Exception.Message) $($_.InvocationInfo.PositionMessage)" >> C:\gancho\r.txt }
})
$script:GcT.Start()

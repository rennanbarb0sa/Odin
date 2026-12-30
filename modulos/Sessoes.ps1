# ROdin - overlay, gravação de sessões, benchmark e latência.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= OVERLAY
[xml]$ovXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False"
        SizeToContent="WidthAndHeight" ShowActivated="False" Left="10" Top="10">
  <Border Background="#A6000000" CornerRadius="8" Padding="10,6">
    <TextBlock x:Name="ovText" FontFamily="Consolas" FontSize="14" Foreground="#3DDC84" Text="ROdin"/>
  </Border>
</Window>
'@
$script:Ov = $null
function Switch-Overlay {
    if ((Get-Command Test-OdinOverlay -EA SilentlyContinue) -and (Test-Path (Join-Path $OdinDir 'modulos\Overlay.ps1'))) {
        if (Test-OdinOverlay) { Stop-OdinOverlay; Log 'Overlay desligado.' } else { Start-OdinOverlay; Log 'Overlay ligado (Alt+O mostra ou esconde por cima do jogo).' }
        return
    }
    Show-Overlay (-not ($script:Ov -and $script:Ov.IsVisible))
}
function Show-Overlay([bool]$on) {
    if ($on) {
        if (-not $script:Ov) {
            $script:Ov = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $ovXaml))
            $script:OvText = $script:Ov.FindName('ovText')
            $script:Ov.Add_SourceInitialized({ try { [OdinNative.Win]::ClickThrough((New-Object System.Windows.Interop.WindowInteropHelper($script:Ov)).Handle) } catch {} })
        }
        $script:Ov.Show()
    } elseif ($script:Ov) { $script:Ov.Hide() }
}
function Update-Overlay($s) {
    if (-not $script:Ov -or -not $script:Ov.IsVisible) { return }
    $cpuT = if ($s.CpuTemp) { " $($s.CpuTemp)°C" } else { '' }
    $gpuT = if ($s.GpuTemp) { " $($s.GpuTemp)°C" } else { '' }
    $ping = if ($null -ne $s.Ping) { "$($s.Ping) ms" } else { '--' }
    $script:OvText.Text = "CPU {0,3}%{1}  GPU {2,3}%{3}`nRAM {4,3}%      Ping {5}" -f $s.Cpu, $cpuT, [int]$s.Gpu, $gpuT, [int](100 * [double]$s.RamUsed / [math]::Max(1.0, [double]$s.RamTotal)), $ping
    $wa = [System.Windows.SystemParameters]::WorkArea; $w = $script:Ov.ActualWidth; $h = $script:Ov.ActualHeight
    switch ($cbOvPos.SelectedIndex) {
        0 { $script:Ov.Left = $wa.Left + 10; $script:Ov.Top = $wa.Top + 10 }
        1 { $script:Ov.Left = $wa.Right - $w - 10; $script:Ov.Top = $wa.Top + 10 }
        2 { $script:Ov.Left = $wa.Left + 10; $script:Ov.Top = $wa.Bottom - $h - 10 }
        3 { $script:Ov.Left = $wa.Right - $w - 10; $script:Ov.Top = $wa.Bottom - $h - 10 }
    }
}
$btnOverlay.Add_Click({ Switch-Overlay })

# ================================================================= GRAVAÇÃO DE SESSÕES / GRÁFICO
$SessDir = Join-Path $DataDir 'sessoes'
if (-not (Test-Path $SessDir)) { New-Item -ItemType Directory -Path $SessDir -Force | Out-Null }
$script:Rec = $null
# PresentMon (Intel, grátis): mede o FPS real de qualquer jogo
function Find-PresentMon {
    $a = Get-MotorOficial 'presentmon'; if ($a) { return $a }
    foreach ($d in @("$env:ProgramFiles\Intel\PresentMon\PresentMonApplication", "$env:ProgramFiles\Intel\PresentMon")) {
        if (Test-Path -LiteralPath $d) { foreach ($f in @(Get-ChildItem -LiteralPath $d -Filter 'PresentMon*.exe' -Recurse -EA SilentlyContinue | Where-Object { $_.Name -notmatch 'Service|Setup' })) { $a = Get-MotorSeguro $f.FullName 'PresentMon'; if ($a) { return $a } } }
    }
    $null
}
function Install-PresentMon {
    $tPmStatus.Text = 'Baixando o PresentMon (oficial da Intel, GitHub)...'
    Start-MotorOficial @('presentmon') 'PmPronto' 'ok'
}
$Handlers['PmPronto'] = { param($v) Update-PmStatus; if ($script:DsAba -eq 'mapas') { Show-Mapas }; if (Find-PresentMon) { Log 'PresentMon pronto: as próximas partidas gravam o FPS.' } }
function Update-PmStatus {
    $pm = Find-PresentMon
    if ($pm) { $tPmStatus.Text = 'Grava sozinho quando o Modo Partida liga. FPS medido pelo PresentMon (Intel).'; $tPmStatus.Foreground = Brush '#9A9AA5'; $tPmStatus.Cursor = $null; $tPmStatus.Tag = $null }
    else { $tPmStatus.Text = 'Falta o PresentMon, o medidor de FPS grátis da Intel. Sem ele, a gravação não mostra o FPS.'; $tPmStatus.Foreground = Brush '#F5B83D' }
    $btnPmBaixar.Visibility = if ($pm) { 'Collapsed' } else { 'Visible' }
}
$btnPmBaixar.Add_Click({ Install-PresentMon })
function Get-JogoProcAtual {
    if ($script:JogoAtivo -and $script:JogoAtivo.Pid) { $p = Get-Process -Id $script:JogoAtivo.Pid -EA SilentlyContinue; if ($p) { return "$($p.ProcessName).exe" } }
    if ($script:Partida -and $script:Partida.Proc) { return "$($script:Partida.Proc).exe" -replace '\.exe\.exe$', '.exe' }
    $null
}
function Start-Rec {
    # lista vazia conta como "falso" no PowerShell: comparar sempre com $null
    if ($null -ne $script:Rec) { Log 'A gravação já está em andamento.'; return }; $script:Rec = New-Object System.Collections.ArrayList; $script:RecStart = Get-Date; Log 'Gravação de desempenho iniciada.'
    $tRecStatus.Text = '● Gravando... 0min 00s'; $btnRec.IsEnabled = $false
    $script:RecPm = $null; $pm = Find-PresentMon; $proc = Get-JogoProcAtual
    if ($pm -and $proc) {
        $csv = Join-Path $SessDir ("sessao-{0:yyyyMMdd-HHmmss}.frames.csv" -f $script:RecStart)
        try {
            $script:RecPm = Start-PmSessao $pm $proc $csv 'OdinPartida'; $script:RecPmExe = $pm
            $script:RecPmCsv = $csv; $script:RecJogo = $proc; Log "Medindo FPS do $proc."
        } catch { Log "Não consegui iniciar o PresentMon: $($_.Exception.Message)" }
    } elseif (-not $pm) { Log 'Gravando sem FPS: baixe o PresentMon em Desempenho.' } else { Log 'Gravando sem FPS: não achei o jogo aberto. Abra o jogo antes de gravar.' }
}

function Stop-Rec {
    if ($null -eq $script:Rec) { return }; $btnRec.IsEnabled = $true
    $data = $script:Rec; $script:Rec = $null
    if ($data.Count -lt 5) { Log 'Gravação muito curta, não foi salva.'; $tRecStatus.Text = ''; return }
    $f = Join-Path $SessDir ("sessao-{0:yyyyMMdd-HHmmss}.csv" -f $script:RecStart)
    $data | Export-Csv -Path $f -NoTypeInformation -Encoding UTF8
    Log "Sessão salva: $f ($($data.Count) s)"
    if ($script:RecPm) {
        Stop-PmSessao $script:RecPm $script:RecPmExe 'OdinPartida'
        Start-Task 'Calcular FPS da partida' {
            $csv = $Arg.Csv; if (-not (Test-Path -LiteralPath $csv)) { Log 'O PresentMon não gravou quadros (o jogo estava aberto?).'; return }
            $rows = Import-Csv -LiteralPath $csv
            $col = @('MsBetweenPresents', 'FrameTime', 'MsBetweenDisplayChange') | Where-Object { $rows.Count -and $rows[0].PSObject.Properties.Name -contains $_ } | Select-Object -First 1
            $tc = @('TimeInSeconds', 'CPUStartTime', 'TimeInMs') | Where-Object { $rows.Count -and $rows[0].PSObject.Properties.Name -contains $_ } | Select-Object -First 1
            if (-not $col) { Log 'Formato do PresentMon não reconhecido.'; return }
            $ft = @($rows | ForEach-Object { [double]($_.$col -replace ',', '.') } | Where-Object { $_ -gt 0 -and $_ -lt 1000 })
            if ($ft.Count -lt 30) { Log 'Poucos quadros gravados.'; return }
            $ord = $ft | Sort-Object; $med = $ord[[int]($ord.Count / 2)]
            $avg = 1000 / ($ft | Measure-Object -Average).Average
            $p99 = $ord[[int][math]::Floor($ord.Count * 0.99)]
            $trav = @($ft | Where-Object { $_ -gt [math]::Max(50, $med * 2.5) }).Count
            $porSeg = @()
            if ($tc) { $t0 = $null; $acc = @{}; foreach ($r in $rows) { $s = [double]("$($r.$tc)" -replace ',', '.'); if ($tc -eq 'TimeInMs') { $s = $s / 1000 }; if ($null -eq $t0) { $t0 = $s }; $k = [int][math]::Floor($s - $t0); $acc[$k] = 1 + [int]$acc[$k] }; $porSeg = @(0..([math]::Max(0, ($acc.Keys | Measure-Object -Maximum).Maximum)) | ForEach-Object { [int]$acc[$_] }) }
            if ($porSeg.Count -gt 3) { $porSeg = @($porSeg[0..($porSeg.Count - 2)]) }   # o último segundo vem pela metade
            $res = [pscustomobject]@{ Jogo = $Arg.Jogo; Fps = [math]::Round($avg); Low1 = [math]::Round(1000 / $p99); Travadas = $trav; PorSeg = $porSeg }
            $res | ConvertTo-Json -Depth 3 -Compress | Set-Content -LiteralPath ($Arg.Base + '.fps.json') -Encoding UTF8
            Remove-Item -LiteralPath $csv -Force -EA SilentlyContinue
            Send 'FpsPronto' $Arg.Base
        } @{ Csv = $script:RecPmCsv; Base = [IO.Path]::ChangeExtension($f, $null).TrimEnd('.'); Jogo = $script:RecJogo }
        $script:RecPm = $null
    }
    $tRecStatus.Text = ''
    Load-Sessoes; $cbSessoes.SelectedIndex = 0
}
function Get-SessFps([string]$file) { $j = [IO.Path]::ChangeExtension($file, $null).TrimEnd('.') + '.fps.json'; if (Test-Path -LiteralPath $j) { try { return (Get-Content -LiteralPath $j -Raw | ConvertFrom-Json) } catch {} }; $null }
function Load-Sessoes {
    $cbSessoes.Items.Clear()
    Get-ChildItem $SessDir -Filter 'sessao-*.csv' -EA SilentlyContinue | Where-Object { $_.Name -notmatch '\.frames\.csv$' } | Sort-Object Name -Descending | ForEach-Object {
        $i = New-Object Windows.Controls.ListBoxItem; $i.Tag = $_.FullName; $i.Padding = '10,7'; $i.Margin = '0,0,0,4'
        $quando = if ($_.BaseName -match 'sessao-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})') { '{2}/{1} {3}:{4}' -f $matches[1], $matches[2], $matches[3], $matches[4], $matches[5] } else { $_.BaseName }
        $fps = Get-SessFps $_.FullName
        $n = 0; try { $n = @(Get-Content -LiteralPath $_.FullName -EA Stop).Count - 1 } catch {}
        $sp = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $a.Text = if ($fps -and $fps.Jogo) { ($fps.Jogo -replace '\.exe$', '') } else { 'Partida' }; $a.FontWeight = 'SemiBold'; $a.Foreground = Brush '#FFFFFF'
        $b = New-Object Windows.Controls.TextBlock; $b.FontSize = 12; $b.Foreground = Brush '#9A9AA5'; $b.Text = "$quando · $([math]::Max(1, [math]::Round($n / 60))) min" + $(if ($fps) { " · $($fps.Fps) FPS" } else { '' })
        [void]$sp.Children.Add($a); [void]$sp.Children.Add($b); $i.Content = $sp
        [void]$cbSessoes.Items.Add($i)
    }
    if (-not $cbSessoes.Items.Count) { $ugSessKpi.Children.Clear(); $bdSessNota.Visibility = 'Visible'; $tSessaoRes.Text = 'Nenhuma partida gravada ainda. Ligue o Modo Partida (ele grava sozinho) ou clique em Gravar agora.' }
}
function New-Kpi([string]$rot, [string]$val, [string]$cor = '') {
    $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#26262B'; $bd.CornerRadius = 9; $bd.Padding = '10,7'; $bd.Margin = '0,0,8,0'
    $sp = New-Object Windows.Controls.StackPanel
    $a = New-Object Windows.Controls.TextBlock; $a.Text = $rot; $a.Foreground = Brush '#9A9AA5'; $a.FontSize = 12
    $b = New-Object Windows.Controls.TextBlock; $b.Text = $val; $b.FontSize = 17; $b.FontWeight = 'SemiBold'; if ($cor) { $b.Foreground = Brush $cor }
    [void]$sp.Children.Add($a); [void]$sp.Children.Add($b); $bd.Child = $sp; $bd
}
$Handlers['FpsPronto'] = { param($v) Load-Sessoes; if ($cbSessoes.Items.Count) { $cbSessoes.SelectedIndex = 0 } }
function Num($v) { if ("$v" -eq '') { $null } else { [double]("$v" -replace ',', '.') } }
$script:SessOcultas = @()
foreach ($lg in @($lgSessFps, $lgSessCpu, $lgSessGpu, $lgSessGpuTemp, $lgSessCpuTemp, $lgSessPing)) {
    $lg.Add_MouseLeftButtonUp({ param($s) $k = [string]$s.Tag
        if ($script:SessOcultas -contains $k) { $script:SessOcultas = @($script:SessOcultas | Where-Object { $_ -ne $k }); $s.Opacity = 1 } else { $script:SessOcultas += $k; $s.Opacity = 0.35 }
        if ($script:ChartUlt) { Draw-Chart $script:ChartUlt.R $script:ChartUlt.F } }) }
function Draw-Chart($rows, $fps = $null) {
    $cvChart.Children.Clear()
    $w = $cvChart.ActualWidth; $h = $cvChart.ActualHeight
    if ($w -le 0) { $w = 800 }; if ($h -le 0) { $h = 228 }
    foreach ($g in 25, 50, 75) {
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $h - $h * $g / 100; $ln.Y2 = $ln.Y1; $ln.Stroke = Brush '#262A33'; $ln.StrokeThickness = 1
        [void]$cvChart.Children.Add($ln)
    }
    $n = $rows.Count; if ($n -lt 2) { return }
    $series = @(@('Cpu', '#4F8CFF', 100), @('Gpu', '#3DDC84', 100), @('GpuTemp', '#FF5C5C', 100), @('CpuTemp', '#F5B83D', 100), @('Ping', '#B57BFF', 200))
    $script:ChartUlt = @{ R = $rows; F = $fps }
    foreach ($se in $series) {
        if ($script:SessOcultas -contains $se[0]) { continue }
        $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $se[1]; $pl.StrokeThickness = 1.6
        $pts = New-Object Windows.Media.PointCollection
        for ($i = 0; $i -lt $n; $i++) {
            $v = $rows[$i].($se[0]); if ($null -eq $v) { continue }
            $pts.Add([Windows.Point]::new($i * $w / ($n - 1), $h - [math]::Min($se[2], $v) / $se[2] * $h))
        }
        if ($pts.Count -gt 1) { $pl.Points = $pts; [void]$cvChart.Children.Add($pl) }
    }
    # FPS por segundo e a linha da meta
    $ps = @($fps.PorSeg); if ($fps -and $ps.Count -gt 1 -and $script:SessOcultas -notcontains 'Fps') {
        $meta = if ($script:Cfg.MetaFps) { [double]$script:Cfg.MetaFps } else { 0 }
        $top = [math]::Max(60, [math]::Max(($ps | Measure-Object -Maximum).Maximum, $meta) * 1.15)
        if ($meta) {
            $y = $h - $meta / $top * $h
            $ml = New-Object Windows.Shapes.Line; $ml.X1 = 0; $ml.X2 = $w; $ml.Y1 = $y; $ml.Y2 = $y; $ml.Stroke = Brush '#60CDFF'; $ml.Opacity = 0.6; $ml.StrokeDashArray = New-Object Windows.Media.DoubleCollection (, [double[]]@(4, 3)); [void]$cvChart.Children.Add($ml)
            $mt = New-Object Windows.Controls.TextBlock; $mt.Text = "$meta FPS (sua meta)"; $mt.FontSize = 10; $mt.Foreground = Brush '#60CDFF'; [Windows.Controls.Canvas]::SetLeft($mt, 4); [Windows.Controls.Canvas]::SetTop($mt, $y - 15); [void]$cvChart.Children.Add($mt)
        }
        $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush '#60CDFF'; $pl.StrokeThickness = 2
        $pts = New-Object Windows.Media.PointCollection
        for ($i = 0; $i -lt $ps.Count; $i++) { $pts.Add([Windows.Point]::new($i * $w / ($ps.Count - 1), $h - [math]::Min($top, [double]$ps[$i]) / $top * $h)) }
        $pl.Points = $pts; [void]$cvChart.Children.Add($pl)
    }
}
function Get-SessResumo($file) {
    $raw = @(Import-Csv $file)
    $rows = @($raw | ForEach-Object { [pscustomobject]@{ Seg = (Num $_.Seg); Cpu = (Num $_.Cpu); Gpu = (Num $_.Gpu); GpuTemp = (Num $_.GpuTemp); CpuTemp = (Num $_.CpuTemp); Ram = (Num $_.Ram); Ping = (Num $_.Ping) } })
    $mx = { param($p) ($rows | ForEach-Object { $_.$p } | Where-Object { $null -ne $_ } | Measure-Object -Maximum).Maximum }
    $av = { param($p) ($rows | ForEach-Object { $_.$p } | Where-Object { $null -ne $_ } | Measure-Object -Average).Average }
    @{ Rows = $rows; Fps = (Get-SessFps $file); Min = [math]::Round($rows.Count / 60); GpuTMax = (& $mx 'GpuTemp'); CpuTMax = (& $mx 'CpuTemp'); PingAvg = (& $av 'Ping'); CpuAvg = (& $av 'Cpu'); GpuAvg = (& $av 'Gpu'); RamAvg = (& $av 'Ram') }
}
function Show-Sessao($file) {
    $r = Get-SessResumo $file; $rows = $r.Rows; $f = $r.Fps
    Draw-Chart $rows $f
    $ugSessKpi.Children.Clear()
    $meta = if ($script:Cfg.MetaFps) { [double]$script:Cfg.MetaFps } else { 0 }
    [void]$ugSessKpi.Children.Add((New-Kpi 'FPS médio' $(if ($f) { "$($f.Fps)" } else { '—' }) $(if ($f -and $meta) { if ($f.Fps -ge $meta) { '#86EFAC' } else { '#F5B83D' } } else { '' })))
    [void]$ugSessKpi.Children.Add((New-Kpi '1% mais baixos' $(if ($f) { "$($f.Low1)" } else { '—' })))
    [void]$ugSessKpi.Children.Add((New-Kpi 'Travadas' $(if ($f) { "$($f.Travadas)" } else { '—' }) $(if ($f -and $f.Travadas -gt 5) { '#F5B83D' } else { '' })))
    [void]$ugSessKpi.Children.Add((New-Kpi 'Temp. máx. GPU' $(if ($r.GpuTMax) { "$([int]$r.GpuTMax) °C" } else { '—' }) $(if ($r.GpuTMax -ge 83) { '#FF99A4' } else { '' })))
    [void]$ugSessKpi.Children.Add((New-Kpi 'Ping médio' $(if ($r.PingAvg) { "$([int]$r.PingAvg) ms" } else { '—' })))
    $notes = @()
    if (-not $f) { $notes += 'Esta partida não tem FPS: o medidor (PresentMon) não estava instalado ou o ROdin não sabia qual era o jogo.' }
    elseif ($meta -and $f.Fps -lt $meta) { $notes += "O FPS médio ficou abaixo da sua meta de $meta." }
    if ($f -and $f.Travadas -gt 5) { $notes += "$($f.Travadas) travadas (quadros que demoraram bem mais que o normal)." }
    if ($r.GpuTMax -ge 83) { $notes += "A GPU chegou a $([int]$r.GpuTMax) °C: limpe a poeira e revise a curva das ventoinhas." }
    if ($r.CpuTMax -ge 90) { $notes += 'A CPU passou de 90 °C: confira o cooler e a pasta térmica.' }
    if ($r.PingAvg -gt 80) { $notes += 'Ping médio alto: prefira cabo e veja a aba Rede e internet.' }
    if ($r.CpuAvg -gt 85 -and $r.GpuAvg -lt 85) { $notes += 'CPU no limite e GPU sobrando: gargalo de CPU. Feche programas ou suba a qualidade gráfica (usa mais a GPU sem perder FPS).' }
    if ($r.RamAvg -gt 85) { $notes += 'RAM acima de 85%: use o Modo Partida para fechar programas.' }
    if (-not $notes.Count) { $notes += 'Partida sem problemas: temperaturas, ping e uso de CPU/GPU dentro do normal.' }
    $tSessaoRes.Text = '💡 ' + ($notes -join "`n💡 "); $bdSessNota.Visibility = 'Visible'
}
function Show-Comparacao($fa, $fb) {
    $a = Get-SessResumo $fa; $b = Get-SessResumo $fb
    $pct = { param($x, $y) if ($x -and $y) { $d = 100 * ($x - $y) / $y; '{0}{1:N0}%' -f $(if ($d -ge 0) { '▲ ' } else { '▼ ' }), [math]::Abs($d) } else { '' } }
    Draw-Chart $a.Rows $a.Fps
    $ugSessKpi.Children.Clear()
    [void]$ugSessKpi.Children.Add((New-Kpi 'FPS médio' $(if ($a.Fps -and $b.Fps) { "$($a.Fps.Fps) vs $($b.Fps.Fps)  $(& $pct $a.Fps.Fps $b.Fps.Fps)" } else { '—' })))
    [void]$ugSessKpi.Children.Add((New-Kpi '1% mais baixos' $(if ($a.Fps -and $b.Fps) { "$($a.Fps.Low1) vs $($b.Fps.Low1)" } else { '—' })))
    [void]$ugSessKpi.Children.Add((New-Kpi 'Temp. máx. GPU' "$([int]$a.GpuTMax) vs $([int]$b.GpuTMax) °C"))
    [void]$ugSessKpi.Children.Add((New-Kpi 'CPU média' "$([int]$a.CpuAvg) vs $([int]$b.CpuAvg) %"))
    [void]$ugSessKpi.Children.Add((New-Kpi 'Ping médio' "$([int]$a.PingAvg) vs $([int]$b.PingAvg) ms"))
    $tSessaoRes.Text = '💡 Comparando a partida mais nova (primeiro número) com a mais antiga. O gráfico mostra a mais nova.'; $bdSessNota.Visibility = 'Visible'
}
$btnRec.Add_Click({
    if (-not (Find-PresentMon)) { if (Confirm 'Falta o PresentMon, o medidor de FPS grátis da Intel. Sem ele, a gravação guarda temperatura e uso, mas não o FPS. Baixar agora?' 'Medidor de FPS' 'Baixar') { Install-PresentMon; return } }
    Start-Rec })
$btnRecStop.Add_Click({ Stop-Rec })
$cbSessoes.Add_SelectionChanged({
    $sel = @($cbSessoes.SelectedItems)
    if ($sel.Count -ge 2) { $o = @($sel | Sort-Object { $cbSessoes.Items.IndexOf($_) }); Show-Comparacao $o[0].Tag $o[1].Tag }
    elseif ($cbSessoes.SelectedItem) { Show-Sessao $cbSessoes.SelectedItem.Tag } })
# Sub-abas do Desempenho
. (Join-Path $OdinDir 'modulos\Mapas.ps1')
function Set-DsAba([string]$a) {
    $script:DsAba = $a
    $bdDsPartidas.Visibility = if ($a -eq 'partidas') { 'Visible' } else { 'Collapsed' }
    $spMapas.Visibility = if ($a -eq 'mapas') { 'Visible' } else { 'Collapsed' }; if ($a -eq 'mapas') { Show-Mapas }
    $bdDsBench.Visibility = if ($a -eq 'bench') { 'Visible' } else { 'Collapsed' }
    $bdDsLat.Visibility = if ($a -eq 'lat') { 'Visible' } else { 'Collapsed' }
    $spDsAbas.Children.Clear()
    foreach ($x in @(@('partidas', 'E7FC', 'Partidas'), @('mapas', 'E707', 'Teste de mapas'), @('bench', 'E9D9', 'Benchmark'), @('lat', 'E701', 'Latência'))) {
        $b = New-Object Windows.Controls.Button; $b.Tag = $x[0]; $b.Margin = '0'; $b.MinHeight = 36; $b.Padding = '16,6'
        $tb = New-Object Windows.Controls.TextBlock; $r0 = New-Object Windows.Documents.Run([string][char][Convert]::ToInt32($x[1], 16)); $r0.FontFamily = $win.FindResource('Icons'); [void]$tb.Inlines.Add($r0); [void]$tb.Inlines.Add((New-Object Windows.Documents.Run("  $($x[2])"))); $b.Content = $tb
        if ($x[0] -eq $a) { $b.Style = $win.FindResource('Ghost'); $b.FontWeight = 'SemiBold'; $b.Background = Brush $AccentSel; $b.BorderBrush = Brush $AccentHex; $r0.Foreground = Brush $AccentHex }
        else { $b.Style = $win.FindResource('IconBtn'); $b.FontFamily = $win.FontFamily; $b.FontSize = 14; $b.Foreground = Brush '#B9B9C2' }
        $b.Add_Click({ param($s) Set-DsAba $s.Tag }); [void]$spDsAbas.Children.Add($b)
    }
}
Set-DsAba 'partidas'
$tbMetaFps.Text = if ($script:Cfg.MetaFps) { "$($script:Cfg.MetaFps)" } else { '' }
$tbMetaFps.Add_LostFocus({ $v = 0; if ([int]::TryParse($tbMetaFps.Text.Trim(), [ref]$v) -and $v -gt 0) { $script:Cfg.MetaFps = $v } else { $script:Cfg.MetaFps = $null }; Save-Cfg; if ($cbSessoes.SelectedItem) { Show-Sessao $cbSessoes.SelectedItem.Tag } })
Update-PmStatus
$btnSessaoPasta.Add_Click({ Start-Process explorer.exe $SessDir })

# ================================================================= BENCHMARK
$BenchFile = Join-Path $DataDir 'benchmark.json'
$btnBench.Add_Click({
    if (-not (Confirm 'Rodar o benchmark agora? Leva cerca de 1 minuto e o PC vai ficar ocupado.')) { return }
    $tBench.Text = 'Rodando...'
    Start-Task 'Benchmark' {
        $r = @{}
        Log '  CPU 1 núcleo...'; $r.Single = [OdinNative.Bench]::Single(4000)
        Log '  CPU todos os núcleos...'; $r.Multi = [OdinNative.Bench]::Multi(4000)
        Log '  Memória...'; $r.Ram = [OdinNative.Bench]::Ram(2000)
        [GC]::Collect()
        function WS([string[]]$a) { $o = & winsat disk @a -drive c 2>&1 | Out-String; if ($o -match '([\d\.,]+)\s*MB/s') { [double]($matches[1] -replace ',', '.') } else { 0 } }
        Log '  SSD leitura sequencial...'; $r.Read = WS @('-seq', '-read')
        Log '  SSD escrita sequencial...'; $r.Write = WS @('-seq', '-write')
        Log '  SSD leitura aleatória 4K...'; $r.Rand = WS @('-ran', '-read')
        Send 'Bench' $r
    }
})
function Show-Bench {
    $h = @(); if (Test-Path $BenchFile) { try { $h = @(Get-Content $BenchFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
    $ugBench.Children.Clear()
    if (-not $h.Count) { $tBench.Text = 'CPU (1 núcleo e todos), memória e SSD. Compare antes e depois de otimizar. Leva cerca de 1 minuto; feche os jogos. Nenhum benchmark ainda.'; return }
    $c = $h[-1]; $p = if ($h.Count -gt 1) { $h[-2] } else { $null }
    function D($a, $b) { if ($b -and $b -ne 0) { $d = 100 * ($a - $b) / $b; if ([math]::Abs($d) -lt 1) { '' } else { '  {0}{1:N0}%' -f $(if ($d -ge 0) { '▲ ' } else { '▼ ' }), [math]::Abs($d) } } else { '' } }
    function Cor($a, $b) { if ($b -and $a -gt $b * 1.01) { '#86EFAC' } elseif ($b -and $a -lt $b * 0.99) { '#FF99A4' } else { '' } }
    foreach ($x in @(@('CPU 1 núcleo', $c.PSingle, $p.PSingle, ''), @('CPU todos', $c.PMulti, $p.PMulti, ''), @('Memória', $c.PRam, $p.PRam, (' · {0:N1} GB/s' -f $c.Ram)), @('SSD (C:)', $c.PDisk, $p.PDisk, (' · {0:N0} MB/s' -f $c.Read)), @('Total', $c.Total, $p.Total, ''))) {
        [void]$ugBench.Children.Add((New-Kpi $x[0] ("{0:N0}{1}" -f $x[1], (D $x[1] $x[2])) (Cor $x[1] $x[2])))
    }
    $tBench.Text = "Último: $($c.Data)" + $(if ($p) { " · comparando com $($p.Data). Verde melhorou, vermelho piorou." } else { '. Rode de novo depois de otimizar para comparar.' })
    if ($p) { try {
        $pd = { param($s) $d = $null; foreach ($fm in 'dd/MM/yyyy HH:mm', 'dd/MM/yyyy HH:mm:ss', 'dd/MM HH:mm', 'dd/MM/yyyy') { try { $d = [datetime]::ParseExact("$s", $fm, $null); break } catch {} }; $d }
        $d1 = & $pd $p.Data; $d2 = & $pd $c.Data
        if ($d1 -and $d2) { $mud = @(@($script:Cfg.Mudancas) | Where-Object { $_ } | Where-Object { $dm = & $pd $_.Data; $dm -and $dm -ge $d1 -and $dm -le $d2 } | ForEach-Object { "$($_.Nome) ($($_.Para))" })
            $tBench.Text += $(if ($mud.Count) { "`nO que mudou entre as duas medições: $(@($mud | Select-Object -First 6) -join ' · ')$(if ($mud.Count -gt 6) { " e mais $($mud.Count - 6)" })." } else { "`nO ROdin não mudou nada entre as duas medições (diferenças pequenas são normais)." }) } } catch {} }
}

# ================================================================= LATÊNCIA PARA SERVIDORES
$btnPingJogos.Add_Click({
    $ugLat.Children.Clear(); $tPingJogos.Text = 'Medindo (20 vezes cada)...'
    Start-Task 'Latência para servidores' {
        $alvos = [ordered]@{
            'São Paulo (BR)' = 'dynamodb.sa-east-1.amazonaws.com'; 'Virgínia (EUA Leste)' = 'dynamodb.us-east-1.amazonaws.com'; 'Ohio (EUA)' = 'dynamodb.us-east-2.amazonaws.com'
            'Califórnia (EUA Oeste)' = 'dynamodb.us-west-1.amazonaws.com'; 'Frankfurt (Europa)' = 'dynamodb.eu-central-1.amazonaws.com'
        }
        $out = @()
        foreach ($k in $alvos.Keys) {
            $ts = @(); $falhas = 0
            try {
                $ip = [Net.Dns]::GetHostAddresses($alvos[$k]) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
                for ($i = 0; $i -lt 20; $i++) {
                    $c = New-Object Net.Sockets.TcpClient; $sw = [Diagnostics.Stopwatch]::StartNew()
                    try { $ia = $c.BeginConnect($ip, 443, $null, $null); if ($ia.AsyncWaitHandle.WaitOne(1500) -and $c.Connected) { $ts += $sw.ElapsedMilliseconds } else { $falhas++ } } catch { $falhas++ } finally { $c.Close() }
                    Start-Sleep -Milliseconds 60
                }
            } catch { $falhas = 20 }
            $ms = if ($ts.Count) { ($ts | Measure-Object -Minimum).Minimum } else { $null }
            $jit = if ($ts.Count -gt 1) { $d = for ($i = 1; $i -lt $ts.Count; $i++) { [math]::Abs($ts[$i] - $ts[$i - 1]) }; [math]::Round(($d | Measure-Object -Average).Average) } else { $null }
            $out += @{ N = $k; Ms = $ms; Jit = $jit; Perda = [math]::Round(100 * $falhas / 20) }
        }
        Send 'PingJogos' @($out)
    }
})
$Handlers['PingJogos'] = { param($v)
    $ugLat.Children.Clear()
    foreach ($x in @($v)) {
        $cor = if ($null -eq $x.Ms) { '#FF99A4' } elseif ($x.Ms -le 60 -and $x.Perda -eq 0 -and $x.Jit -le 10) { '#86EFAC' } elseif ($x.Ms -le 130 -and $x.Perda -le 2) { '#F5B83D' } else { '#FF99A4' }
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#26262B'; $bd.CornerRadius = 10; $bd.Padding = '12,9'; $bd.Margin = '0,0,8,0'
        $sp = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $x.N; $a.Foreground = Brush '#9A9AA5'; $a.FontSize = 12
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $(if ($null -ne $x.Ms) { "$($x.Ms) ms" } else { 'sem resposta' }); $b.FontSize = 20; $b.FontWeight = 'Bold'; $b.Foreground = Brush $cor
        $c = New-Object Windows.Controls.TextBlock; $c.Text = "oscilação $(if ($null -ne $x.Jit) { "$($x.Jit) ms" } else { '—' }) · perda $($x.Perda)%"; $c.Foreground = Brush '#9A9AA5'; $c.FontSize = 11
        [void]$sp.Children.Add($a); [void]$sp.Children.Add($b); [void]$sp.Children.Add($c); $bd.Child = $sp; [void]$ugLat.Children.Add($bd)
    }
    $tPingJogos.Text = 'CoD, Valorant, Dota 2 e CS2 no Brasil usam servidores em São Paulo. Verde: ótimo para jogar. Amarelo: jogável. Vermelho: atrapalha.'
}

# fim: Sessoes

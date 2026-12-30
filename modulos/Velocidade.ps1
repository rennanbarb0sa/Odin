# ROdin - Teste de velocidade.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= TESTE DE VELOCIDADE
$SpeedFile = Join-Path $DataDir 'velocidade.json'
$Colos = @{ GRU = 'São Paulo'; GIG = 'Rio de Janeiro'; FOR = 'Fortaleza'; BEL = 'Belém'; MAO = 'Manaus'; BSB = 'Brasília'; SSA = 'Salvador'; REC = 'Recife'
    POA = 'Porto Alegre'; CWB = 'Curitiba'; CNF = 'Belo Horizonte'; VCP = 'Campinas'; FLN = 'Florianópolis'; GYN = 'Goiânia'; CGB = 'Cuiabá'; SJP = 'São José do Rio Preto'
    JOI = 'Joinville'; ITJ = 'Itajaí'; QWJ = 'Americana'; RAO = 'Ribeirão Preto'; SOD = 'Sorocaba'; UDI = 'Uberlândia'; BNU = 'Blumenau'; NVT = 'Navegantes'; CAW = 'Campos'
    XAP = 'Chapecó'; MIA = 'Miami (EUA)'; ATL = 'Atlanta (EUA)'; IAD = 'Virgínia (EUA)'; EWR = 'Nova Jersey (EUA)'; LIS = 'Lisboa'; MAD = 'Madri' }
# Escala não linear, como num velocímetro de internet
$script:SpTicks = @(0, 5, 10, 50, 100, 250, 500, 750, 1000)
$SpC = @{ X = 180; Y = 178; R = 140 }
function SpAngle([double]$v) {
    $t = $script:SpTicks; $n = $t.Count - 1
    if ($v -le 0) { return 150 }; if ($v -ge $t[$n]) { return 390 }
    for ($i = 0; $i -lt $n; $i++) { if ($v -lt $t[$i + 1]) { $pos = ($i + ($v - $t[$i]) / ($t[$i + 1] - $t[$i])) / $n; return 150 + 240 * $pos } }
    390
}
function Arc-Path([double]$a0, [double]$a1, [double]$r) {
    $rad = [math]::PI / 180; $sw = [math]::Max(0.01, $a1 - $a0)
    $fig = New-Object Windows.Media.PathFigure
    $fig.StartPoint = [Windows.Point]::new($SpC.X + $r * [math]::Cos($a0 * $rad), $SpC.Y + $r * [math]::Sin($a0 * $rad))
    $fig.Segments.Add((New-Object Windows.Media.ArcSegment([Windows.Point]::new($SpC.X + $r * [math]::Cos(($a0 + $sw) * $rad), $SpC.Y + $r * [math]::Sin(($a0 + $sw) * $rad)), [Windows.Size]::new($r, $r), 0, ($sw -gt 180), [Windows.Media.SweepDirection]::Clockwise, $true)))
    $g = New-Object Windows.Media.PathGeometry; $g.Figures.Add($fig); $g
}
function Build-SpeedGauge {
    $cvSpeed.Children.Clear()
    $tr = New-Object Windows.Shapes.Path; $tr.Data = Arc-Path 150 390 $SpC.R; $tr.Stroke = Brush '#26FFFFFF'; $tr.StrokeThickness = 24
    [void]$cvSpeed.Children.Add($tr)
    $script:SpArc = New-Object Windows.Shapes.Path; $script:SpArc.StrokeThickness = 24
    $gb = New-Object Windows.Media.LinearGradientBrush; $gb.StartPoint = '0,0.5'; $gb.EndPoint = '1,0.5'
    $gb.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#0EA5FF'), 0)))
    $gb.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString($AccentHex), 0.5)))
    $gb.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#6CCB5F'), 1)))
    $script:SpBrushDown = $gb
    $ub = New-Object Windows.Media.LinearGradientBrush; $ub.StartPoint = '0,1'; $ub.EndPoint = '1,0'
    foreach ($st in @(@('#7B4DFF', 0), @('#C86BFA', 0.55), @('#FF6FD8', 1))) { $ub.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString($st[0]), $st[1]))) }
    $script:SpBrushUp = $ub
    $script:SpArc.Stroke = $gb
    [void]$cvSpeed.Children.Add($script:SpArc)
    $script:SpLabels = @()
    for ($i = 0; $i -lt $script:SpTicks.Count; $i++) {
        $a = (150 + 240 * $i / ($script:SpTicks.Count - 1)) * [math]::PI / 180
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = "$($script:SpTicks[$i])"; $tb.FontSize = 13; $tb.FontWeight = 'SemiBold'; $tb.Foreground = Brush '#C5C5C5'
        $tb.Measure([Windows.Size]::new(200, 200))
        [Windows.Controls.Canvas]::SetLeft($tb, $SpC.X + 102 * [math]::Cos($a) - $tb.DesiredSize.Width / 2)
        [Windows.Controls.Canvas]::SetTop($tb, $SpC.Y + 102 * [math]::Sin($a) - $tb.DesiredSize.Height / 2)
        [void]$cvSpeed.Children.Add($tb); $script:SpLabels += $tb
    }
    $nd = New-Object Windows.Shapes.Polygon
    $nd.Points = New-Object Windows.Media.PointCollection
    foreach ($p in @(@(-5, 0), @(5, 0), @(1, -112), @(-1, -112))) { $nd.Points.Add([Windows.Point]::new($SpC.X + $p[0], $SpC.Y + $p[1])) }
    $ng = New-Object Windows.Media.LinearGradientBrush; $ng.StartPoint = '0.5,1'; $ng.EndPoint = '0.5,0'
    $ng.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.Colors]::Transparent, 0)))
    $ng.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.Colors]::White, 1)))
    $nd.Fill = $ng
    $script:SpRot = New-Object Windows.Media.RotateTransform(-120, $SpC.X, $SpC.Y); $nd.RenderTransform = $script:SpRot
    [void]$cvSpeed.Children.Add($nd)
    $hub = New-Object Windows.Shapes.Ellipse; $hub.Width = 14; $hub.Height = 14; $hub.Fill = Brush '#FFFFFF'
    [Windows.Controls.Canvas]::SetLeft($hub, $SpC.X - 7); [Windows.Controls.Canvas]::SetTop($hub, $SpC.Y - 7); [void]$cvSpeed.Children.Add($hub)
    $script:SpAng = 150
}
function Set-SpeedNeedle([double]$v) {
    if ($v -gt $script:SpTicks[-1] -and $script:SpTicks[-1] -eq 1000) {
        $script:SpTicks = @(0, 10, 50, 100, 250, 500, 1000, 2500, 5000); for ($i = 0; $i -lt $script:SpLabels.Count; $i++) { $script:SpLabels[$i].Text = "$($script:SpTicks[$i])" }
    }
    $target = SpAngle $v
    $script:SpAng += ($target - $script:SpAng) * 0.35
    $script:SpRot.Angle = $script:SpAng - 270
    $script:SpArc.Data = Arc-Path 150 $script:SpAng $SpC.R
}

# Qualidade por atividade
$script:QualUi = @{}
foreach ($q in @(@('nav', 'E774', 'Navegação'), @('game', 'E7FC', 'Jogos online'), @('stream', 'E714', 'Streaming 4K'), @('video', 'E8AA', 'Videochamada'))) {
    $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'; $sp.ToolTip = $q[2]
    $ic = New-Object Windows.Controls.TextBlock; $ic.Text = [string][char][Convert]::ToInt32($q[1], 16); $ic.FontFamily = $win.FindResource('Icons'); $ic.FontSize = 26; $ic.HorizontalAlignment = 'Center'
    $lb = New-Object Windows.Controls.TextBlock; $lb.Text = $q[2]; $lb.FontSize = 11; $lb.Foreground = Brush '#C5C5C5'; $lb.HorizontalAlignment = 'Center'; $lb.Margin = '0,4,0,2'
    $dt = New-Object Windows.Controls.TextBlock; $dt.Text = '○○○○○'; $dt.FontSize = 11; $dt.HorizontalAlignment = 'Center'; $dt.Foreground = Brush '#9D9D9D'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($lb); [void]$sp.Children.Add($dt); [void]$ugQual.Children.Add($sp)
    $script:QualUi[$q[0]] = $dt
}
function Set-Qual($k, [int]$n) {
    $n = [math]::Max(1, [math]::Min(5, $n))
    $script:QualUi[$k].Text = ('●' * $n) + ('○' * (5 - $n))
    $script:QualUi[$k].Foreground = if ($n -ge 4) { Brush '#6CCB5F' } elseif ($n -eq 3) { Brush '#FCE100' } else { Brush '#FF99A4' }
}
function Rate($v, $lims) { $s = 1; foreach ($l in $lims) { if ($v -ge $l) { $s++ } }; $s }

function Find-SpeedCli {
    $a = Get-MotorOficial 'speedtest'; if ($a) { return $a }
    foreach ($g in @(Get-Command speedtest.exe -CommandType Application -All -EA SilentlyContinue)) { $a = Get-MotorSeguro $g.Source 'Speedtest'; if ($a) { return $a } }
    $null
}
$cbSpeedSrv.Add_SelectionChanged({ $btnSpeedCli.Visibility = if ($cbSpeedSrv.SelectedIndex -eq 1 -and -not (Find-SpeedCli)) { 'Visible' } else { 'Collapsed' } })
$btnSpeedCli.Add_Click({ $btnSpeedCli.IsEnabled = $false; Start-MotorOficial @('speedtest') 'SpeedCliOk' })
$Handlers['SpeedCliOk'] = { param($v) $btnSpeedCli.IsEnabled = $true; if (Find-SpeedCli) { $btnSpeedCli.Visibility = 'Collapsed'; Log 'Speedtest da Ookla pronto para usar.' } }

$script:SpTimer = New-Object Windows.Threading.DispatcherTimer; $script:SpTimer.Interval = [TimeSpan]::FromMilliseconds(50)
$script:SpTimer.Add_Tick({
    $S = [OdinNative.Speed]
    $ph = $S::Phase
    switch ($ph) {
        1 { $tSpeedUnit.Text = 'medindo o ping...'; $tSpeedVal.Text = '' }
        2 { if ($script:SpArc.Stroke -ne $script:SpBrushDown) { $script:SpArc.Stroke = $script:SpBrushDown; $tSpeedUnit.Foreground = Brush '#C5C5C5' }; $tSpeedUnit.Text = '↓ Download  ·  Mbps'; $v = $S::CurMbps; Set-SpeedNeedle $v; $tSpeedVal.Text = '{0:N2}' -f $v; $tSpDown.Text = '{0:N2}' -f $v }
        3 { if ($script:SpArc.Stroke -ne $script:SpBrushUp) { $script:SpArc.Stroke = $script:SpBrushUp; $tSpeedUnit.Foreground = Brush '#D58CFF' }; $tSpeedUnit.Text = '↑ Upload  ·  Mbps'; $v = $S::CurMbps; Set-SpeedNeedle $v; $tSpeedVal.Text = '{0:N2}' -f $v; $tSpUp.Text = '{0:N2}' -f $v; if ($S::DownMbps) { $tSpDown.Text = '{0:N2}' -f $S::DownMbps } }
        default { Set-SpeedNeedle 0 }
    }
    if ($S::PingIdle) { $rPingIdle.Text = " {0:N0}     " -f $S::PingIdle }
    if ($S::PingDown) { $rPingDl.Text = " {0:N0}     " -f $S::PingDown }
    if ($S::PingUp) { $rPingUl.Text = " {0:N0}" -f $S::PingUp }
    if ($ph -eq 4 -or $ph -eq 5) { Finish-Speed $ph }
})
function Ask-Ookla {
    if ($script:Cfg.OoklaAceite) { return $true }
    $j = New-JanelaRodin 540 'Usar o Speedtest da Ookla?' 'Este teste é de outra empresa e tem termos próprios' $null
    foreach ($t in @(@('Ao continuar, você aceita a licença, os termos de uso e a política de privacidade da Ookla. Ela recebe o resultado do teste, o seu endereço IP e dados da conexão.', '#C8C8D0', 14), @('A licença só permite uso pessoal e não comercial. Se você atende clientes, use o teste da Cloudflare.', '#F5B83D', 14))) {
        $x = New-Object Windows.Controls.TextBlock; $x.Text = $t[0]; $x.TextWrapping = 'Wrap'; $x.Foreground = Brush $t[1]; $x.FontSize = $t[2]; $x.Margin = '0,0,0,12'; [void]$j.Corpo.Children.Add($x) }
    $w = New-Object Windows.Controls.WrapPanel
    foreach ($l in @(@('Ler a licença', 'https://www.speedtest.net/about/eula'), @('Termos de uso', 'https://www.speedtest.net/about/terms'), @('Privacidade', 'https://www.speedtest.net/about/privacy'))) { $b = New-BotaoRodin $l[0] 'ghost'; $b.Tag = $l[1]; $b.Margin = '0,0,8,4'; $b.Add_Click({ param($s) Start-Process ([string]$s.Tag) }); [void]$w.Children.Add($b) }
    [void]$j.Corpo.Children.Add($w)
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
    $bn = New-BotaoRodin 'Usar Cloudflare' 'ghost'; $bn.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    $by = New-BotaoRodin 'Aceitar e testar'; $by.Add_Click({ param($s) $script:OoklaRes = $true; [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($bn); [void]$sp.Children.Add($by); $j.Rodape.Child = $sp; $script:OoklaRes = $false; [void]$j.W.ShowDialog()
    if ($script:OoklaRes) { $script:Cfg.OoklaAceite = (Get-Date -Format 's'); Save-Cfg; Log 'Termos da Ookla aceitos.' }
    [bool]$script:OoklaRes
}
function Start-Speed {
    if ($script:SpTimer.IsEnabled) { return }
    if ($cbSpeedSrv.SelectedIndex -eq 1 -and (Find-SpeedCli) -and -not (Ask-Ookla)) { $cbSpeedSrv.SelectedIndex = 0 }
    $S = [OdinNative.Speed]; $S::Phase = 0; $S::CurMbps = 0; $S::DownMbps = 0; $S::UpMbps = 0; $S::PingIdle = 0; $S::PingDown = 0; $S::PingUp = 0; $S::Jitter = 0; $S::Error = ''
    $script:SpTicks = @(0, 5, 10, 50, 100, 250, 500, 750, 1000)
    Build-SpeedGauge
    $btnSpeed.Visibility = 'Collapsed'; $cvSpeed.Visibility = 'Visible'; $spSpeedVal.Visibility = 'Visible'
    $tSpDown.Text = '—'; $tSpUp.Text = '—'; $rPingIdle.Text = ' —     '; $rPingDl.Text = ' —     '; $rPingUl.Text = ' —'; $tSpNote.Text = ''
    foreach ($k in @($script:QualUi.Keys)) { $script:QualUi[$k].Text = '○○○○○'; $script:QualUi[$k].Foreground = Brush '#9D9D9D' }
    $cli = Find-SpeedCli
    if ($cbSpeedSrv.SelectedIndex -eq 1 -and $cli) {
        $tSpConn.Text = 'Múltiplas (Ookla)'
        Start-Task 'Teste de velocidade (Ookla)' {
            $S = [OdinNative.Speed]; $S::Phase = 1
            $psi = New-Object Diagnostics.ProcessStartInfo($Arg, '--accept-license --accept-gdpr -f jsonl -p yes')
            $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
            $p = [Diagnostics.Process]::Start($psi)
            while (-not $p.StandardOutput.EndOfStream) {
                $ln = $p.StandardOutput.ReadLine(); if (-not $ln) { continue }
                try { $j = $ln | ConvertFrom-Json } catch { continue }
                switch ($j.type) {
                    'ping' { $S::Phase = 1; if ($j.ping.latency) { $S::PingIdle = [double]$j.ping.latency } }
                    'download' { $S::Phase = 2; if ($j.download.bandwidth) { $S::CurMbps = [double]$j.download.bandwidth * 8 / 1e6 }; if ($j.download.latency.iqm) { $S::PingDown = [double]$j.download.latency.iqm } }
                    'upload' { if ($S::Phase -ne 3) { $S::DownMbps = $S::CurMbps }; $S::Phase = 3; if ($j.upload.bandwidth) { $S::CurMbps = [double]$j.upload.bandwidth * 8 / 1e6 }; if ($j.upload.latency.iqm) { $S::PingUp = [double]$j.upload.latency.iqm } }
                    'result' {
                        $S::PingIdle = [double]$j.ping.latency; $S::Jitter = [double]$j.ping.jitter
                        $S::DownMbps = [double]$j.download.bandwidth * 8 / 1e6; $S::UpMbps = [double]$j.upload.bandwidth * 8 / 1e6
                        if ($j.download.latency.iqm) { $S::PingDown = [double]$j.download.latency.iqm }; if ($j.upload.latency.iqm) { $S::PingUp = [double]$j.upload.latency.iqm }
                        Send 'SpeedInfo' @{ Isp = $j.isp; Ip = $j.interface.externalIp; Server = $j.server.name; City = $j.server.location }
                    }
                    'log' { if ($j.level -eq 'error') { $S::Error = "$($j.message)" } }
                }
            }
            $p.WaitForExit()
            if ($S::DownMbps -gt 0) { $S::Phase = 4 } else { if (-not $S::Error) { $S::Error = ($p.StandardError.ReadToEnd()).Trim() }; $S::Phase = 5 }
        } $cli
    } else {
        $tSpConn.Text = 'Múltiplas (8 download / 6 upload)'
        Start-Task 'Dados do provedor' {
            try {
                $m = [OdinNative.Speed]::Meta() | ConvertFrom-Json
                Send 'SpeedInfo' @{ Isp = $m.asOrganization; Ip = $m.clientIp; Server = 'Cloudflare'; Colo = $m.colo; ClientCity = $m.city }
            } catch {
                $t = (Invoke-WebRequest 'https://speed.cloudflare.com/cdn-cgi/trace' -UseBasicParsing).Content
                $ip = if ($t -match '(?m)^ip=(.+)$') { $matches[1].Trim() } else { '' }; $co = if ($t -match '(?m)^colo=(.+)$') { $matches[1].Trim() } else { '' }
                Send 'SpeedInfo' @{ Isp = ''; Ip = $ip; Server = 'Cloudflare'; Colo = $co }
            }
        }
        [OdinNative.Speed]::Start(10)
    }
    $script:SpTimer.Start()
    Log 'Teste de velocidade iniciado.'
}
function Finish-Speed($ph) {
    $script:SpTimer.Stop()
    $S = [OdinNative.Speed]
    $cvSpeed.Visibility = 'Collapsed'; $spSpeedVal.Visibility = 'Collapsed'; $btnSpeed.Visibility = 'Visible'; $btnSpeed.Content = 'DE NOVO'
    if ($ph -eq 5) { Log "Teste de velocidade falhou: $($S::Error)"; $tSpNote.Text = "Não foi possível testar: $($S::Error)"; return }
    $d = $S::DownMbps; $u = $S::UpMbps; $pi = $S::PingIdle; $pd = $S::PingDown; $pu = $S::PingUp; $jt = $S::Jitter
    $tSpDown.Text = '{0:N2}' -f $d; $tSpUp.Text = '{0:N2}' -f $u
    $rPingIdle.Text = " {0:N0}     " -f $pi; $rPingDl.Text = $(if ($pd) { " {0:N0}     " -f $pd } else { ' —     ' }); $rPingUl.Text = $(if ($pu) { " {0:N0}" -f $pu } else { ' —' })
    $tSpJitter.Text = "Ping parado · durante o download · durante o upload   ·   jitter {0:N1} ms" -f $jt
    Set-Qual 'nav' ((Rate $d @(5, 10, 25, 50)) - $(if ($pi -gt 100) { 1 } else { 0 }))
    $g = 6 - (Rate $pi @(20, 35, 60, 100)); if ($jt -gt 10) { $g-- }; if ($pd -and ($pd - $pi) -gt 100) { $g-- }; if ($d -lt 10) { $g-- }; Set-Qual 'game' $g
    Set-Qual 'stream' (Rate $d @(8, 15, 25, 50))
    Set-Qual 'video' ((Rate $u @(1.5, 3, 5, 10)) - $(if ($jt -gt 30) { 1 } else { 0 }))
    $notes = @()
    if ($pd -and ($pd - $pi) -gt 60) { $notes += "O ping sobe {0:N0} ms quando a internet está em uso (bufferbloat). Se o roteador tiver QoS/SQM, ative para jogar com ping estável." -f ($pd - $pi) }
    if ($cbSpeedSrv.SelectedIndex -eq 0) { $notes += 'Servidor Cloudflare: o resultado pode ficar abaixo do contratado se o servidor for de outra cidade. Para medir até o seu provedor, use o servidor Ookla.' }
    $tSpNote.Text = $notes -join "`n"
    try {
        $h = @(); if (Test-Path $SpeedFile) { $h = @(Get-Content $SpeedFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
        $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM HH:mm'); Ts = (Get-Date).ToString('o'); Down = [math]::Round($d, 1); Up = [math]::Round($u, 1); Ping = [math]::Round($pi); Srv = $(if ($tSpServer.Text -eq 'Servidor') { $(if ($cbSpeedSrv.SelectedIndex -eq 1) { 'Ookla' } else { 'Cloudflare' }) } else { ($tSpServer.Text + ' ' + $tSpCity.Text).Trim() }) }
        ConvertTo-Json -InputObject @($h | Select-Object -Last 2000) | Set-Content $SpeedFile -Encoding UTF8
        Draw-Monitor
        Show-SpeedHist
    } catch {}
    Log ("Velocidade: ↓ {0:N1} Mbps  ↑ {1:N1} Mbps  ping {2:N0} ms" -f $d, $u, $pi)
}
function Show-SpeedHist {
    if (-not (Test-Path $SpeedFile)) { return }
    try {
        $h = @(Get-Content $SpeedFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) | Select-Object -Last 4
        $tSpHist.Text = "Últimos testes:`n" + (($h | ForEach-Object { '{0}   ↓ {1,7:N1}   ↑ {2,7:N1}   ping {3,3}   {4}' -f $_.Data, [double]$_.Down, [double]$_.Up, $_.Ping, $_.Srv }) -join "`n")
    } catch {}
}
$btnSpeed.Add_Click({ Start-Speed })
$btnBufferbloat.Add_Click({
    $btnBufferbloat.IsEnabled = $false; $tBufferbloat.Text = 'Medindo o ping parado (10 s) e durante um download (15 s)...'
    Start-Task 'Teste de estabilidade' {
        function P { $p = New-Object Net.NetworkInformation.Ping; try { $r = $p.Send('1.1.1.1', 1000); if ($r.Status -eq 'Success') { [double]$r.RoundtripTime } else { $null } } catch { $null } }
        $parado = @(); for ($i = 0; $i -lt 20; $i++) { $x = P; if ($null -ne $x) { $parado += $x }; Prog ($i * 2); Start-Sleep -Milliseconds 400 }
        $Sync.BbRodando = $true
        $rs = [runspacefactory]::CreateRunspace(); $rs.Open(); $rs.SessionStateProxy.SetVariable('Sync', $Sync); $ps = [powershell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript({ try { Add-Type -AssemblyName System.Net.Http; $hc = New-Object Net.Http.HttpClient; $hc.Timeout = [TimeSpan]::FromSeconds(20)
            $ts = @(); for ($k = 0; $k -lt 4; $k++) { $ts += $hc.GetByteArrayAsync('https://speed.cloudflare.com/__down?bytes=100000000') }
            $fim = (Get-Date).AddSeconds(16); while ((Get-Date) -lt $fim -and $Sync.BbRodando) { Start-Sleep -Milliseconds 200 }; $hc.CancelPendingRequests(); $hc.Dispose() } catch {} })
        $h = $ps.BeginInvoke(); Start-Sleep -Seconds 2
        $carga = @(); for ($i = 0; $i -lt 30; $i++) { $x = P; if ($null -ne $x) { $carga += $x }; Prog (40 + $i * 2); Start-Sleep -Milliseconds 400 }
        $Sync.BbRodando = $false; try { [void]$ps.EndInvoke($h) } catch {}; $ps.Dispose(); $rs.Dispose()
        $a = if ($parado.Count) { ($parado | Measure-Object -Average).Average } else { 0 }; $b = if ($carga.Count) { ($carga | Measure-Object -Average).Average } else { 0 }
        Send 'Bufferbloat' @{ A = [math]::Round($a); B = [math]::Round($b); D = [math]::Round($b - $a); Perda = (30 - $carga.Count) }
    }
})
$Handlers['Bufferbloat'] = { param($v)
    $btnBufferbloat.IsEnabled = $true
    $nota = if ($v.D -le 5) { 'A+' } elseif ($v.D -le 30) { 'A' } elseif ($v.D -le 60) { 'B' } elseif ($v.D -le 200) { 'C' } elseif ($v.D -le 400) { 'D' } else { 'F' }
    $dica = switch ($nota) { { $_ -in 'A+', 'A' } { 'Ótimo: jogar enquanto alguém usa a internet não deve dar lag.' } 'B' { 'Bom. Um pouco de lag pode aparecer em downloads pesados.' } default { 'O ping sobe muito quando a internet é usada. Ligue o QoS/SQM no roteador, ou limite downloads enquanto joga.' } }
    $tBufferbloat.Text = "Nota de estabilidade: $nota  ·  ping parado $($v.A) ms → durante download $($v.B) ms (+$($v.D) ms)$(if ($v.Perda -gt 0) { " · $($v.Perda) pacote(s) perdido(s)" }). $dica"
    $tBufferbloat.Foreground = if ($nota -in 'A+', 'A', 'B') { Brush '#86EFAC' } else { Brush '#F5B83D' }
}
Show-SpeedHist

# fim: Velocidade

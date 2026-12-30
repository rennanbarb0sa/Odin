# ROdin - Conta de luz.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= CONTA DE LUZ
# Soma a energia a cada 5 s (processador e placa de vídeo pelos sensores; o resto do PC é estimado) e guarda por dia em energia.json
$script:EnArq = Join-Path $DataDir 'energia.json'
$script:En = @{ Dias = @{} }
$script:EnUlt = $null; $script:EnSalvo = $null; $script:EnSujo = $false
$script:LuzPer = 'mes'
$script:PtBR = [Globalization.CultureInfo]'pt-BR'
function New-EnDia { @{ J = 0.0; U = 0.0; P = 0.0; Js = 0.0; Us = 0.0; Ps = 0.0; HJ = @(0.0) * 24; HU = @(0.0) * 24; HP = @(0.0) * 24; G = @{} } }
function Get-EnDia([string]$k) {
    if (-not $script:En.Dias.ContainsKey($k)) { $script:En.Dias[$k] = New-EnDia }
    $script:En.Dias[$k]
}
function Load-Energia {
    if (-not (Test-Path -LiteralPath $script:EnArq)) { return }
    try {
        $o = Get-Content -LiteralPath $script:EnArq -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($p in @($o.Dias.PSObject.Properties)) {
            $v = $p.Value; $d = New-EnDia
            foreach ($c in @('J', 'U', 'P', 'Js', 'Us', 'Ps')) { if ($null -ne $v.$c) { $d[$c] = [double]$v.$c } }
            foreach ($c in @('HJ', 'HU', 'HP')) { $a = @($v.$c); if ($a.Count -eq 24) { $d[$c] = @($a | ForEach-Object { [double]$_ }) } }
            if ($v.G) { foreach ($g in @($v.G.PSObject.Properties)) { $gg = @($g.Value); $d.G[$g.Name] = @([double]$gg[0], [double]$gg[1]) } }
            $script:En.Dias[$p.Name] = $d
        }
    } catch { Log "Conta de luz: não consegui ler energia.json ($($_.Exception.Message))." }
}
function Save-Energia {
    $script:EnSalvo = Get-Date
    if (-not $script:EnSujo) { return }
    try {
        # guarda só os últimos 400 dias
        $lim = (Get-Date).AddDays(-400).ToString('yyyy-MM-dd')
        foreach ($k in @($script:En.Dias.Keys)) { if ($k -lt $lim) { $script:En.Dias.Remove($k) } }
        $tmp = "$($script:EnArq).tmp"
        $js = @{ Versao = 1; Dias = $script:En.Dias } | ConvertTo-Json -Depth 6 -Compress
        [IO.File]::WriteAllText($tmp, $js, (New-Object Text.UTF8Encoding($false)))
        [IO.File]::Copy($tmp, $script:EnArq, $true); Remove-Item -LiteralPath $tmp -Force -EA SilentlyContinue
        $script:EnSujo = $false
    } catch {}
}
function Get-OcioSeg { try { [OdinNative.Ocio]::Segundos() } catch { 0 } }
function Get-LuzTarifa { $t = 0.0; try { $t = [double]$script:Cfg.LuzTarifa } catch {}; if ($t -le 0) { 0.90 } else { $t } }
function Get-LuzMonitorW { if ($null -ne $script:Cfg.LuzMonitorW -and "$($script:Cfg.LuzMonitorW)" -ne '') { [double]$script:Cfg.LuzMonitorW } else { 30.0 } }
function Get-WattsAgora($s) {
    $cpuEst = -not $s.CpuWatts; $gpuEst = -not $s.GpuWatts
    $cpu = if ($s.CpuWatts) { [double]$s.CpuWatts } else { 12 + 0.8 * [double]$s.Cpu }
    $integ = "$($s.GpuName)" -match '(?i)Intel|Radeon\(TM\) Graphics|Radeon Graphics|Vega \d|UHD|Iris' -and "$($s.GpuName)" -notmatch '(?i)Arc A'
    $gpu = if ($s.GpuWatts) { [double]$s.GpuWatts } elseif ($integ) { 0.0 } elseif ($null -ne $s.Gpu) { 15 + 1.6 * [double]$s.Gpu } else { 15.0 }
    $resto = 25 + 0.12 * ($cpu + $gpu)
    @{ Cpu = $cpu; Gpu = $gpu; Resto = $resto; Total = $cpu + $gpu + $resto; Monitor = (Get-LuzMonitorW); CpuEst = $cpuEst; GpuEst = ($gpuEst -and -not $integ); Integ = $integ }
}
function Add-Energia {
    $ag = Get-Date
    if (-not $script:EnUlt) { $script:EnUlt = $ag; return }
    $dt = ($ag - $script:EnUlt).TotalSeconds; $script:EnUlt = $ag
    if ($dt -le 0 -or $dt -gt 20) { return }   # PC suspenso ou ROdin parado: não conta
    $s = $Sync.Stats; if (-not $s -or $null -eq $s.Cpu) { return }
    $sv = $Sync.SamplerVivo; if (-not $sv -or ($ag - $sv).TotalSeconds -gt 20) { return }
    $w = Get-WattsAgora $s
    $ocio = Get-OcioSeg
    $cat = if ($script:JogoAtivo) { 'J' } elseif ($ocio -ge 300) { 'P' } else { 'U' }
    $tot = $w.Total; if ($ocio -lt 600) { $tot += $w.Monitor }   # depois de 10 min parado a tela costuma apagar
    $wh = $tot * $dt / 3600.0
    $d = Get-EnDia $ag.ToString('yyyy-MM-dd')
    $d[$cat] = [double]$d[$cat] + $wh; $d["$($cat)s"] = [double]$d["$($cat)s"] + $dt
    $h = $d["H$cat"]; $h[$ag.Hour] = [double]$h[$ag.Hour] + $wh
    if ($cat -eq 'J') {
        $n = "$($script:JogoAtivo.Nome)"; if (-not $n) { $n = 'Jogo' }
        if (-not $d.G.ContainsKey($n)) { $d.G[$n] = @(0.0, 0.0) }
        $gv = $d.G[$n]; $d.G[$n] = @(([double]$gv[0] + $wh), ([double]$gv[1] + $dt))
    }
    $script:EnSujo = $true
    if (-not $script:EnSalvo -or ($ag - $script:EnSalvo).TotalSeconds -ge 60) { Save-Energia }
}
function Format-Reais([double]$v) { 'R$ ' + $v.ToString('N2', $script:PtBR) }
function Format-Kwh([double]$wh) { ($wh / 1000).ToString($(if ($wh -lt 10000) { 'N2' } else { 'N1' }), $script:PtBR) + ' kWh' }
function Format-Horas([double]$seg) {
    $m = [int][math]::Round($seg / 60)
    if ($m -lt 60) { "$m min" } elseif ($m % 60 -eq 0 -or $m -ge 600) { "$([int][math]::Floor($m / 60)) h" } else { "$([int][math]::Floor($m / 60)) h $($m % 60) min" }
}
function Get-EnSoma([string[]]$chaves) {
    $r = @{ J = 0.0; U = 0.0; P = 0.0; Js = 0.0; Us = 0.0; Ps = 0.0; G = @{}; Dias = 0 }
    foreach ($k in $chaves) {
        if (-not $script:En.Dias.ContainsKey($k)) { continue }
        $d = $script:En.Dias[$k]; $r.Dias++
        foreach ($c in @('J', 'U', 'P', 'Js', 'Us', 'Ps')) { $r[$c] += [double]$d[$c] }
        foreach ($g in @($d.G.Keys)) { if (-not $r.G.ContainsKey($g)) { $r.G[$g] = @(0.0, 0.0) }; $r.G[$g] = @(([double]$r.G[$g][0] + [double]$d.G[$g][0]), ([double]$r.G[$g][1] + [double]$d.G[$g][1])) }
    }
    $r.Wh = $r.J + $r.U + $r.P
    $r
}
function Get-ChavesMes([datetime]$m) { $ini = New-Object DateTime($m.Year, $m.Month, 1); @(0..([DateTime]::DaysInMonth($m.Year, $m.Month) - 1) | ForEach-Object { $ini.AddDays($_).ToString('yyyy-MM-dd') }) }
function Get-StandbyMin {
    # minutos até suspender na tomada (0 = nunca); $null se não deu para ler
    try {
        $o = & powercfg.exe /q SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 2>$null | Out-String
        $mm = [regex]::Matches($o, ':\s*0x([0-9a-fA-F]{8})')
        if ($mm.Count -ge 2) { return [int]([Convert]::ToInt32($mm[$mm.Count - 2].Groups[1].Value, 16) / 60) }
    } catch {}
    $null
}
function Set-LuzPer([string]$p) {
    $script:LuzPer = $p
    foreach ($b in $spLuzPer.Children) { if ($b.Tag -eq $p) { $b.ClearValue([Windows.FrameworkElement]::StyleProperty) } else { $b.Style = $win.FindResource('Ghost') } }
    Show-Luz
}
foreach ($pp in @(@('hoje', 'Hoje'), @('mes', 'Este mês'), @('ano', 'Últimos 12 meses'))) {
    $b = New-Object Windows.Controls.Button; $b.Content = $pp[1]; $b.Tag = $pp[0]; $b.Margin = '0,0,4,0'
    $b.Add_Click({ param($x) Set-LuzPer $x.Tag }); [void]$spLuzPer.Children.Add($b)
}
function Show-LuzAgora {
    $s = $Sync.Stats
    if (-not $s -or $null -eq $s.Cpu) { $tLuzAgora.Text = '—'; $tLuzAgoraDet.Text = 'Medindo...'; return }
    $w = Get-WattsAgora $s; $ocio = Get-OcioSeg
    $tot = $w.Total + $(if ($ocio -lt 600) { $w.Monitor } else { 0 })
    $tLuzAgora.Text = '{0:N0} W' -f $tot
    $pc = "Processador $([int]$w.Cpu) W" + $(if ($w.CpuEst) { ' (estimado)' } else { '' })
    $pg = if ($w.Integ) { 'vídeo integrado (no processador)' } else { "Placa de vídeo $([int]$w.Gpu) W" + $(if ($w.GpuEst) { ' (estimado)' } else { '' }) }
    $tLuzAgoraDet.Text = "$pc · $pg"
    $tLuzAgoraDet2.Text = "resto do PC ≈ $([int]$w.Resto) W (estimado) · monitor $([int]$w.Monitor) W" + $(if ($ocio -ge 600) { ' (tela apagada)' } else { '' })
}
function Show-Luz {
    if ($pLuz.Visibility -ne 'Visible') { return }
    $tar = Get-LuzTarifa; $ag = Get-Date
    Show-LuzAgora
    # Hoje
    $hj = Get-EnSoma @($ag.ToString('yyyy-MM-dd'))
    $tLuzHoje.Text = Format-Reais ($hj.Wh / 1000 * $tar)
    $up = ''; try { if ($Sync.Stats.Uptime) { $up = " · ligado há $(Format-Horas $Sync.Stats.Uptime.TotalSeconds)" } } catch {}
    $tLuzHojeDet.Text = (Format-Kwh $hj.Wh) + $up
    # Mês e previsão
    $chM = @(Get-ChavesMes $ag | Where-Object { $_ -le $ag.ToString('yyyy-MM-dd') })
    $ms = Get-EnSoma $chM
    $tLuzMes.Text = Format-Reais ($ms.Wh / 1000 * $tar)
    $tLuzMesDet.Text = "$(Format-Kwh $ms.Wh) em $($ms.Dias) dia(s) medido(s)"
    $prim = @($chM | Where-Object { $script:En.Dias.ContainsKey($_) } | Sort-Object | Select-Object -First 1)
    $bdLuzComp.Visibility = 'Collapsed'
    if ($prim.Count) {
        $iniMed = [datetime]::ParseExact($prim[0], 'yyyy-MM-dd', $null)
        $dec = ($ag - $iniMed).TotalDays
        $diasMes = [DateTime]::DaysInMonth($ag.Year, $ag.Month)
        if ($dec -ge 1) {
            $prevWh = $ms.Wh / $dec * $diasMes
            $prev = $prevWh / 1000 * $tar
            $tLuzPrev.Text = '≈ ' + (Format-Reais $prev)
            $ant = $ag.AddMonths(-1); $sa = Get-EnSoma (Get-ChavesMes $ant)
            if ($sa.Dias -ge 20 -and $sa.Wh -gt 0) {
                $pct = [int][math]::Round(100 * ($prevWh - $sa.Wh) / $sa.Wh)
                $tLuzComp.Text = $(if ($pct -ge 0) { "▲ $pct%" } else { "▼ $(-$pct)%" }); $bdLuzComp.Visibility = 'Visible'
                $tLuzPrevDet.Text = $(if ($pct -ge 0) { 'a mais que ' } else { 'a menos que ' }) + $script:PtBR.DateTimeFormat.GetMonthName($ant.Month)
            } else { $tLuzPrevDet.Text = "$(Format-Kwh $prevWh) no mês" }
        } else { $tLuzPrev.Text = '—'; $tLuzPrevDet.Text = 'aparece depois de 1 dia medindo' }
    } else { $tLuzPrev.Text = '—'; $tLuzPrevDet.Text = 'aparece depois de 1 dia medindo' }
    # Período escolhido (gráfico e divisão)
    $chaves = switch ($script:LuzPer) { 'hoje' { @($ag.ToString('yyyy-MM-dd')) } 'ano' { @(0..364 | ForEach-Object { $ag.AddDays(-$_).ToString('yyyy-MM-dd') }) } default { $chM } }
    $sp = Get-EnSoma $chaves
    Show-LuzDivisao $sp $tar
    Draw-LuzGrafico $tar
    # Tarifa
    $tLuzTarifa.Text = "Tarifa: $(Format-Reais $tar) por kWh"
    $tLuzTarifaSub.Text = if ($script:Cfg.LuzTarifa) { 'Valor que você colocou, com impostos e bandeira. Mude quando a conta mudar.' } else { 'Valor de exemplo. Coloque o da sua conta de luz em "Mudar tarifa" para os reais saírem certos.' }
    $btnLuzMonitor.Content = "Monitor: $([int](Get-LuzMonitorW)) W"
}
function Show-LuzDivisao($sp, [double]$tar) {
    $gdLuzBarra.Children.Clear(); $gdLuzBarra.ColumnDefinitions.Clear(); $gdLuzDiv.Children.Clear(); $gdLuzDiv.RowDefinitions.Clear(); $gdLuzDiv.ColumnDefinitions.Clear()
    $tot = [math]::Max(0.001, $sp.Wh)
    $partes = New-Object System.Collections.ArrayList
    foreach ($p in @(@('J', '#F5B83D'), @('U', '#60CDFF'), @('P', '#4A4A52'))) { if ($sp[$p[0]] -gt 0) { [void]$partes.Add($p) } }
    $i = 0; $n = $partes.Count
    foreach ($p in $partes) {
        $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = [Windows.GridLength]::new([double]$sp[$p[0]], 'Star'); $gdLuzBarra.ColumnDefinitions.Add($c)
        $b = New-Object Windows.Controls.Border; $b.Background = Brush $p[1]
        $b.CornerRadius = New-Object Windows.CornerRadius($(if ($i -eq 0) { 6 } else { 0 }), $(if ($i -eq $n - 1) { 6 } else { 0 }), $(if ($i -eq $n - 1) { 6 } else { 0 }), $(if ($i -eq 0) { 6 } else { 0 }))
        [Windows.Controls.Grid]::SetColumn($b, $i); [void]$gdLuzBarra.Children.Add($b); $i++
    }
    if (-not $n) { $b = New-Object Windows.Controls.Border; $b.Background = Brush '#2C2C32'; $b.CornerRadius = 6; [void]$gdLuzBarra.Children.Add($b) }
    foreach ($w in @(0, 70, 86)) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = if ($w) { [Windows.GridLength]::new($w) } else { [Windows.GridLength]::new(1, 'Star') }; $gdLuzDiv.ColumnDefinitions.Add($c) }
    $linhas = New-Object System.Collections.ArrayList
    [void]$linhas.Add(@('Jogando', $sp.Js, $sp.J, $true))
    foreach ($g in @($sp.G.GetEnumerator() | Sort-Object { $_.Value[0] } -Descending | Select-Object -First 4)) { [void]$linhas.Add(@($g.Key, $g.Value[1], $g.Value[0], $false)) }
    [void]$linhas.Add(@('Usando (navegar, trabalho)', $sp.Us, $sp.U, $true))
    [void]$linhas.Add(@('Ligado parado', $sp.Ps, $sp.P, $true))
    $r = 0
    foreach ($l in $linhas) {
        $gdLuzDiv.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition))
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $l[0]; $t1.TextTrimming = 'CharacterEllipsis'; $t1.Margin = $(if ($l[3]) { '0,4,0,4' } else { '18,3,0,3' })
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $(if ($l[1] -gt 0) { Format-Horas $l[1] } else { '—' }); $t2.Foreground = Brush '#9D9D9D'; $t2.TextAlignment = 'Right'; $t2.VerticalAlignment = 'Center'
        $t3 = New-Object Windows.Controls.TextBlock; $t3.Text = Format-Reais ($l[2] / 1000 * $tar); $t3.TextAlignment = 'Right'; $t3.VerticalAlignment = 'Center'
        if ($l[3]) { $t3.FontWeight = 'SemiBold' } else { $t1.Foreground = Brush '#9D9D9D'; $t1.FontSize = 12; $t3.FontSize = 12 }
        $k = 0; foreach ($t in @($t1, $t2, $t3)) { [Windows.Controls.Grid]::SetRow($t, $r); [Windows.Controls.Grid]::SetColumn($t, $k); [void]$gdLuzDiv.Children.Add($t); $k++ }
        $r++
    }
    # Dica: PC ligado parado muito tempo e suspensão desligada ou longa
    $bdLuzDica.Visibility = 'Collapsed'
    $ag = Get-Date; $chM = @(Get-ChavesMes $ag | Where-Object { $_ -le $ag.ToString('yyyy-MM-dd') }); $ms = Get-EnSoma $chM
    if ($ms.Dias -ge 2) {
        $parDia = $ms.Ps / $ms.Dias
        if ($parDia -ge 1800) {
            if ($null -eq $script:LuzStandby -or -not $script:LuzStandbyLido -or ($ag - $script:LuzStandbyLido).TotalMinutes -gt 10) { $script:LuzStandby = Get-StandbyMin; $script:LuzStandbyLido = $ag }
            if ($null -ne $script:LuzStandby -and ($script:LuzStandby -eq 0 -or $script:LuzStandby -gt 30)) {
                $econ = $ms.P / $ms.Dias * 30 / 1000 * $tar * 0.8
                $tLuzDica.Text = "Dica: o PC fica ligado parado ≈ $(Format-Horas $parDia) por dia" + $(if ($script:LuzStandby -eq 0) { ' e nunca suspende.' } else { " e só suspende depois de $($script:LuzStandby) min." }) + " Suspender depois de 20 min sem uso economiza até ≈ $(Format-Reais $econ) por mês."
                $bdLuzDica.Visibility = 'Visible'
            }
        }
    }
}
function Draw-LuzGrafico([double]$tar) {
    $cvLuz.Children.Clear()
    $W = $cvLuz.ActualWidth; if ($W -lt 50) { $W = 640 }
    $H = 230; $baseY = $H - 22
    $ag = Get-Date; $barras = New-Object System.Collections.ArrayList
    switch ($script:LuzPer) {
        'hoje' {
            $tLuzGrafTit.Text = 'Gasto por hora (hoje)'
            $d = if ($script:En.Dias.ContainsKey($ag.ToString('yyyy-MM-dd'))) { $script:En.Dias[$ag.ToString('yyyy-MM-dd')] } else { New-EnDia }
            foreach ($h in 0..23) { [void]$barras.Add(@{ L = $(if ($h % 3 -eq 0) { "$h h" } else { '' }); J = [double]$d.HJ[$h]; U = [double]$d.HU[$h]; P = [double]$d.HP[$h]; Dica = "$($h):00 às $($h + 1):00" }) }
        }
        'ano' {
            $tLuzGrafTit.Text = 'Gasto por mês'
            foreach ($i in 11..0) { $m = $ag.AddMonths(-$i); $s = Get-EnSoma (Get-ChavesMes $m)
                [void]$barras.Add(@{ L = $script:PtBR.DateTimeFormat.GetAbbreviatedMonthName($m.Month).TrimEnd('.'); J = $s.J; U = $s.U; P = $s.P; Dica = "$($script:PtBR.DateTimeFormat.GetMonthName($m.Month)) de $($m.Year)" }) }
        }
        default {
            $tLuzGrafTit.Text = 'Gasto por dia'
            foreach ($k in @(Get-ChavesMes $ag | Where-Object { $_ -le $ag.ToString('yyyy-MM-dd') })) {
                $s = Get-EnSoma @($k); $dt = [datetime]::ParseExact($k, 'yyyy-MM-dd', $null)
                [void]$barras.Add(@{ L = $(if ($k -eq $ag.ToString('yyyy-MM-dd')) { 'hoje' } else { $dt.ToString('dd') }); J = $s.J; U = $s.U; P = $s.P; Dica = $dt.ToString('dddd, dd/MM', $script:PtBR) })
            }
        }
    }
    $max = 0.001; foreach ($b in $barras) { $max = [math]::Max($max, $b.J + $b.U + $b.P) }
    $n = $barras.Count; $passo = $W / [math]::Max(1, $n); $lb = [math]::Max(4, [math]::Min(56, $passo * 0.7))
    $linha = New-Object Windows.Shapes.Line; $linha.X1 = 0; $linha.X2 = $W; $linha.Y1 = $baseY + 0.5; $linha.Y2 = $baseY + 0.5; $linha.Stroke = Brush '#3A3A42'; [void]$cvLuz.Children.Add($linha)
    $maisCaro = $null
    for ($i = 0; $i -lt $n; $i++) {
        $b = $barras[$i]; $x = $i * $passo + ($passo - $lb) / 2; $y = $baseY
        $tot = $b.J + $b.U + $b.P
        if ($tot -gt 0 -and (-not $maisCaro -or $tot -gt ($maisCaro.J + $maisCaro.U + $maisCaro.P))) { $maisCaro = $b }
        $seg = @(@('P', '#4A4A52'), @('U', '#60CDFF'), @('J', '#F5B83D'))
        $hTot = ($baseY - 8) * $tot / $max
        foreach ($sg in $seg) {
            $v = [double]$b[$sg[0]]; if ($v -le 0) { continue }
            $hh = ($baseY - 8) * $v / $max; if ($hh -lt 1) { $hh = 1 }
            $r = New-Object Windows.Shapes.Rectangle; $r.Width = $lb; $r.Height = $hh; $r.Fill = Brush $sg[1]
            [Windows.Controls.Canvas]::SetLeft($r, $x); [Windows.Controls.Canvas]::SetTop($r, $y - $hh); [void]$cvLuz.Children.Add($r); $y -= $hh
        }
        if ($tot -gt 0) {
            $hit = New-Object Windows.Shapes.Rectangle; $hit.Width = $lb; $hit.Height = [math]::Max(6, $hTot); $hit.Fill = [Windows.Media.Brushes]::Transparent; $hit.RadiusX = 0
            $hit.ToolTip = "$($b.Dica)`n$(Format-Reais ($tot / 1000 * $tar)) · $(Format-Kwh $tot)`njogando $(Format-Reais ($b.J / 1000 * $tar)) · usando $(Format-Reais ($b.U / 1000 * $tar)) · parado $(Format-Reais ($b.P / 1000 * $tar))"
            [Windows.Controls.Canvas]::SetLeft($hit, $x); [Windows.Controls.Canvas]::SetTop($hit, $baseY - [math]::Max(6, $hTot)); [void]$cvLuz.Children.Add($hit)
        }
        if ($b.L) {
            $t = New-Object Windows.Controls.TextBlock; $t.Text = $b.L; $t.FontSize = 11; $t.Foreground = Brush '#9D9D9D'; $t.Width = [math]::Max($passo, 30); $t.TextAlignment = 'Center'
            [Windows.Controls.Canvas]::SetLeft($t, $i * $passo + $passo / 2 - $t.Width / 2); [Windows.Controls.Canvas]::SetTop($t, $baseY + 4); [void]$cvLuz.Children.Add($t)
        }
    }
    if (-not $maisCaro) { $tLuzGrafNota.Text = 'Ainda sem medição neste período. O ROdin mede enquanto está aberto ou na bandeja.' }
    else {
        $mt = $maisCaro.J + $maisCaro.U + $maisCaro.P
        $ext = if ($maisCaro.J -gt $maisCaro.U -and $maisCaro.J -gt $maisCaro.P) { ' (mais tempo jogando)' } else { '' }
        $nome = switch ($script:LuzPer) { 'hoje' { 'Hora mais cara' } 'ano' { 'Mês mais caro' } default { 'Dia mais caro' } }
        $tLuzGrafNota.Text = "$($nome): $($maisCaro.Dica), $(Format-Reais ($mt / 1000 * $tar))$ext"
    }
}
$cvLuz.Add_SizeChanged({ try { if ($pLuz.Visibility -eq 'Visible') { Draw-LuzGrafico (Get-LuzTarifa) } } catch {} })
function Show-LuzEditar {
    $tbLuzTarifa.Text = (Get-LuzTarifa).ToString('N2', $script:PtBR); $tbLuzMonitor.Text = "$([int](Get-LuzMonitorW))"
    $bdLuzEditar.Visibility = 'Visible'; try { $bdLuzEditar.BringIntoView() } catch {}
}
$btnLuzTarifa.Add_Click({ Show-LuzEditar; $tbLuzTarifa.Focus() | Out-Null })
$btnLuzMonitor.Add_Click({ Show-LuzEditar; $tbLuzMonitor.Focus() | Out-Null })
$btnLuzCancelar.Add_Click({ $bdLuzEditar.Visibility = 'Collapsed' })
$btnLuzSalvar.Add_Click({
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $t = 0.0; $m = 0.0
    if (-not [double]::TryParse($tbLuzTarifa.Text.Trim().Replace('R$', '').Trim().Replace(',', '.'), [Globalization.NumberStyles]::Float, $inv, [ref]$t) -or $t -le 0 -or $t -gt 10) { Show-Aviso 'Digite a tarifa em reais por kWh, por exemplo 0,95.' 'Conta de luz'; return }
    if (-not [double]::TryParse($tbLuzMonitor.Text.Trim().Replace(',', '.'), [Globalization.NumberStyles]::Float, $inv, [ref]$m) -or $m -lt 0 -or $m -gt 500) { Show-Aviso 'Digite quantos watts o monitor gasta (de 0 a 500).' 'Conta de luz'; return }
    $script:Cfg.LuzTarifa = [math]::Round($t, 4); $script:Cfg.LuzMonitorW = [int]$m; Save-Cfg
    $bdLuzEditar.Visibility = 'Collapsed'; Log "Conta de luz: tarifa $(Format-Reais $t) por kWh, monitor $([int]$m) W."; Show-Luz
})
$btnLuzSuspender.Add_Click({
    if (-not (Confirm "O PC vai suspender sozinho depois de 20 minutos sem uso (na tomada).`nNada se perde: mexa no mouse ou aperte uma tecla para voltar.`nPara desfazer: Configurações do Windows > Sistema > Energia." -Titulo 'Suspender após 20 min' -Botao 'Ligar')) { return }
    & powercfg.exe /change standby-timeout-ac 20 2>&1 | Out-Null
    $script:LuzStandby = 20; $script:LuzStandbyLido = Get-Date
    Log 'Conta de luz: o PC agora suspende depois de 20 min sem uso (na tomada).'; Show-Luz
})
$btnLuzExportar.Add_Click({
    Save-Energia
    $ag = Get-Date; $tar = Get-LuzTarifa
    $pasta = [Environment]::GetFolderPath('MyDocuments'); $arq = Join-Path $pasta ("ROdin - conta de luz {0}.csv" -f $ag.ToString('yyyy-MM'))
    $ls = New-Object System.Collections.ArrayList
    [void]$ls.Add('Dia;kWh;Reais;Jogando (h);Usando (h);Parado (h)')
    foreach ($k in @(Get-ChavesMes $ag | Where-Object { $_ -le $ag.ToString('yyyy-MM-dd') })) {
        $s = Get-EnSoma @($k); if (-not $s.Dias) { continue }
        [void]$ls.Add(('{0};{1};{2};{3};{4};{5}' -f ([datetime]::ParseExact($k, 'yyyy-MM-dd', $null).ToString('dd/MM/yyyy')), ($s.Wh / 1000).ToString('N3', $script:PtBR), ($s.Wh / 1000 * $tar).ToString('N2', $script:PtBR), ($s.Js / 3600).ToString('N1', $script:PtBR), ($s.Us / 3600).ToString('N1', $script:PtBR), ($s.Ps / 3600).ToString('N1', $script:PtBR)))
    }
    try { [IO.File]::WriteAllLines($arq, [string[]]$ls, (New-Object Text.UTF8Encoding($true))); Log "Conta de luz exportada: $arq"; Start-Process explorer.exe "/select,`"$arq`"" } catch { Show-Aviso "Não consegui salvar: $($_.Exception.Message)" 'Conta de luz' }
})
Load-Energia
Set-LuzPer 'mes'

# fim: ContaLuz

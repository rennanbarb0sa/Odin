# ROdin - tempo de boot: separa o Windows dos programas e mostra o que atrasou (1.2.38)
# Tudo vem do registro Diagnostics-Performance do Windows: 100 = boot, 101 = programa, 102 = driver, 103 = serviço que passou do normal.

# >>> boot
function ConvertFrom-BtXml([string]$X) {
    $e = ([xml]$X).Event; $d = @{}; foreach ($n in @($e.EventData.Data)) { if ($n -is [Xml.XmlElement]) { $d[$n.GetAttribute('Name')] = $n.InnerText } }
    $id = $e.System.EventID; if ($id -is [Xml.XmlElement]) { $id = $id.InnerText }
    @{ Id = [int]$id; T = [datetime]::Parse($e.System.TimeCreated.SystemTime, [Globalization.CultureInfo]::InvariantCulture); D = $d }
}
# boots medidos pelo Windows (com a parte de cada um) e pelo ROdin (só o total), do mais novo para o mais antigo
function Get-BtBoots($Ev, $Rodin) {
    $l = @(foreach ($e in @($Ev | Where-Object { $_.Id -eq 100 })) {
        $t = [double]$e.D.BootTime / 1000; if ($t -le 0) { continue }; $w = [double]$e.D.MainPathBootTime / 1000; $p = [double]$e.D.BootPostBootTime / 1000
        if ($w -le 0 -or [math]::Abs($w + $p - $t) -gt 2) { $w = $null; $p = $null }   # partes que não fecham com o total não são mostradas
        @{ Data = $e.T; Seg = $t; Win = $w; Prog = $p; Rodin = $false } })
    # medição do ROdin só vale quando ele abriu junto com o Windows (Auto). As de antes da 1.2.38 marcavam a hora em que o ROdin foi aberto à mão
    $r = @(foreach ($b in @($Rodin)) { if ($b -and $b.Auto) { $dt = [datetime]::ParseExact("$($b.Data)", 'yyyy-MM-dd HH:mm', $null); if (-not @($l | Where-Object { [math]::Abs(($_.Data - $dt).TotalMinutes) -lt 15 }).Count) { @{ Data = $dt; Seg = [double]$b.Seg; Win = $null; Prog = $null; Rodin = $true } } } })
    @(@($l) + @($r) | Sort-Object { $_.Data } -Descending | Select-Object -First 8)
}
$script:BtWin = '^(explorer|dwm|sihost|taskhostw|svchost|searchhost|searchindexer|startmenuexperiencehost|shellexperiencehost|runtimebroker|textinputhost|ctfmon|userinit|winlogon|csrss|lsass|services|smss|registry|system|logonui|fontdrvhost|msmpeng|securityhealthsystray|securityhealthservice|wmiprvse|conhost)(\.exe)?$'
# o que atrasou um boot: registros gravados perto da medição dele
function Get-BtAtrasos($Ev, $Boot) {
    if (-not $Boot -or $Boot.Rodin) { return }
    $v = @{}
    foreach ($e in @($Ev | Where-Object { $_.Id -in 101, 102, 103 -and [math]::Abs(($_.T - $Boot.Data).TotalMinutes) -le 10 })) {
        $n = "$($e.D.Name)".Trim(); $s = [double]$e.D.DegradationTime / 1000; if (-not $n -or $s -lt 0.1) { continue }; $k = "$($e.Id)|$($n.ToLower())"
        if (-not $v[$k] -or $v[$k].Seg -lt $s) { $am = "$($e.D.FriendlyName)".Trim(); if ($am.Length -lt 2) { $am = $n }; $v[$k] = @{ Tipo = @{ 101 = 'Programa'; 102 = 'Driver'; 103 = 'Serviço' }[$e.Id]; Arq = $n; Nome = $am; Seg = $s; DoWindows = ($e.Id -ne 102 -and $n -match $script:BtWin) } }
    }
    @($v.Values | Sort-Object { $_.Seg } -Descending)
}
function Get-BtIdade([datetime]$D, [datetime]$Agora) { $n = [int][math]::Floor(($Agora.Date - $D.Date).TotalDays); if ($n -le 0) { 'medido hoje' } elseif ($n -eq 1) { 'medido ontem' } elseif ($n -lt 60) { "medido há $n dias" } else { "medido há $([int][math]::Floor(($n + 1) / 30.4)) meses" } }
# >>> boot-fim

function Get-BtEventos {
    if ($script:BtTeste) { return @($script:BtTeste | ForEach-Object { ConvertFrom-BtXml $_ }) }
    @(try { Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100, 101, 102, 103 } -MaxEvents 400 -EA Stop | ForEach-Object { try { ConvertFrom-BtXml $_.ToXml() } catch {} } } catch {})
}
function Show-BootHist {
    $cvBoot.Children.Clear(); $gdBtBarra.Children.Clear(); $gdBtBarra.ColumnDefinitions.Clear(); $spBtSelo.Children.Clear(); $gdBtBarra.Visibility = 'Collapsed'; $tBtLegenda.Visibility = 'Collapsed'
    if (-not $script:BtEv) { $script:BtEv = @(Get-BtEventos) }
    $bs = @(Get-BtBoots $script:BtEv @($script:Cfg.BootsRodin)); $u = if ($bs.Count) { $bs[0] } else { $null }; $velho = -not $u -or ((Get-Date) - $u.Data).TotalDays -gt 14
    $bdBootAntigo.Visibility = if ($velho -and -not $script:BtDepois) { 'Visible' } else { 'Collapsed' }
    if ($velho) { $tBootDiagTit.Text = if ($u) { 'Este número é antigo' } else { 'O Windows ainda não mediu nenhum boot' }
        $pulou = ((Get-Date) - $script:BootTime).TotalMinutes -gt 15 -and (-not $u -or $u.Rodin -or $script:BootTime -gt $u.Data.AddMinutes(10))
        $tBootDiagTxt.Text = $(if ($pulou) { "O Windows não mediu o seu último boot, de $($script:BootTime.ToString('dd/MM HH:mm')). Às vezes ele pula um. " } else { '' }) + 'O Windows só mede quando você usa Reiniciar: com a Inicialização rápida ligada, desligar e ligar não conta.'; try { Show-BootDiag } catch {} }
    $script:BtLista = @(Get-BtAtrasos $script:BtEv $u); $tStartupAlto.Text = if ($u -and -not $u.Rodin) { "$($script:BtLista.Count)" } else { '--' }
    if (-not $u) { $tBoot.Text = '--'; $tBoot.Foreground = Brush '#FFFFFF'; $tBootInfo.Text = 'Reinicie o PC para o Windows medir.'; $cvBoot.Visibility = 'Collapsed'; Show-BtAtrasos $u; return }
    $cor = { param($s) if ($s -le 40) { '#3DDC84' } elseif ($s -le 70) { '#F5B83D' } else { '#FF99A4' } }
    $tBoot.Text = '{0:N0} s' -f $u.Seg; $tBoot.Foreground = Brush (& $cor $u.Seg)
    $se = New-CjSelo (Get-BtIdade $u.Data (Get-Date)) $(if ($velho) { 'aviso' } else { 'neutro' }); $se.HorizontalAlignment = 'Right'; [void]$spBtSelo.Children.Add($se)
    $ant = @($bs | Select-Object -Skip 1 | Where-Object { $_.Rodin -eq $u.Rodin })[0]; $dif = if ($ant) { [int][math]::Round($u.Seg) - [int][math]::Round($ant.Seg) } else { $null }
    $tBootInfo.Text = (@($(if ($u.Rodin) { 'medido pelo ROdin, conta também o tempo até você entrar' }), $(if ($null -eq $dif) { '' } elseif ($dif -gt 0) { "$dif s a mais que o anterior" } elseif ($dif -lt 0) { "$(-$dif) s a menos que o anterior" } else { 'igual ao anterior' })) | Where-Object { $_ }) -join ' · '
    if ($null -ne $u.Win) {
        $gdBtBarra.Visibility = 'Visible'; $tBtLegenda.Visibility = 'Visible'; $i = 0
        foreach ($p in @(@('Windows', $u.Win, $AccentHex, '#04122E'), @('Seus programas', $u.Prog, '#F5B83D', '#1D1400'))) {
            $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = New-Object Windows.GridLength ([math]::Max(0.001, $p[1])), 'Star'; $gdBtBarra.ColumnDefinitions.Add($cd)
            $b = New-Object Windows.Controls.Border; $b.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString($p[2]); $b.CornerRadius = if ($i) { '0,9,9,0' } else { '9,0,0,9' }; $b.ToolTip = "$($p[0]): $([int][math]::Round($p[1])) s"
            $t = New-CjT "$($p[0]) · $([int][math]::Round($p[1])) s" 13 '#FFFFFF' 'SemiBold'; $t.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString($p[3]); $t.TextWrapping = 'NoWrap'; $t.TextTrimming = 'CharacterEllipsis'; $t.VerticalAlignment = 'Center'; $t.Margin = '12,0,8,0'; $b.Child = $t
            [Windows.Controls.Grid]::SetColumn($b, $i++); [void]$gdBtBarra.Children.Add($b) }
    }
    # histórico: a parte de baixo é o Windows, a de cima são os programas
    $cvBoot.Visibility = 'Visible'; $ord = @($bs); [array]::Reverse($ord); $max = [math]::Max(80, (@($ord | ForEach-Object { $_.Seg }) | Measure-Object -Maximum).Maximum); $alt = 170; $base = 192; $passo = 66; $cvBoot.Width = [math]::Max(1, $ord.Count * $passo)
    for ($i = 0; $i -lt $ord.Count; $i++) {
        $o = $ord[$i]; $x = $i * $passo; $h = [math]::Max(4, $alt * $o.Seg / $max); $hw = if ($null -ne $o.Win) { $alt * $o.Win / $max } else { 0 }
        $dica = '{0:N0} s em {1:dd/MM/yyyy HH:mm}' -f $o.Seg, $o.Data + $(if ($o.Rodin) { ' · medido pelo ROdin' } elseif ($null -ne $o.Win) { ' · Windows {0:N0} s, programas {1:N0} s' -f $o.Win, $o.Prog } else { '' })
        $partes = if ($hw) { @(@(($base - $h), ($h - $hw), '#F5B83D', '6,6,0,0'), @(($base - $hw), $hw, $AccentHex, '0,0,6,6')) } else { , @(($base - $h), $h, '#7F8CA8', '6') }
        foreach ($p in $partes) { $r = New-Object Windows.Controls.Border; $r.Width = 46; $r.Height = [math]::Max(1, $p[1]); $r.CornerRadius = $p[3]; $r.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString($p[2]); $r.ToolTip = $dica; [Windows.Controls.Canvas]::SetLeft($r, $x); [Windows.Controls.Canvas]::SetTop($r, $p[0]); [void]$cvBoot.Children.Add($r) }
        foreach ($p in @(@(('{0:N0} s' -f $o.Seg), ($base - $h - 18), '#C8C8D0'), @(('{0:dd/MM}' -f $o.Data), ($base + 4), '#9A9AA5'))) { $t = New-CjT $p[0] 11 $p[2]; $t.Width = 54; $t.TextAlignment = 'Center'; $t.TextWrapping = 'NoWrap'; [Windows.Controls.Canvas]::SetLeft($t, $x - 4); [Windows.Controls.Canvas]::SetTop($t, $p[1]); [void]$cvBoot.Children.Add($t) }
    }
    Show-BtAtrasos $u
}
function Show-BtAtrasos($U) {
    $spBtAtrasos.Children.Clear(); $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT 'O que atrasou esse boot' 16 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT 'Só entra aqui o que o Windows registrou como mais lento que o normal.' 13 '#9A9AA5'))
    if (-not $script:BtLista.Count) { [void]$spBtAtrasos.Children.Add($s); $t = New-CjT $(if (-not $U) { 'Aparece depois da primeira medição.' } elseif ($U.Rodin) { 'O Windows não mediu esse boot, então não há lista. O ROdin só consegue medir o total.' } else { 'Nada. Nenhum programa, serviço ou driver passou do tempo normal.' }) 13.5 $(if ($U -and -not $U.Rodin) { '#3DDC84' } else { '#C8C8D0' }); $t.Margin = '0,10,0,0'; [void]$spBtAtrasos.Children.Add($t); return }
    $f = if ($script:BtFiltro) { $script:BtFiltro } else { 'Tudo' }; $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $bs.VerticalAlignment = 'Center'
    foreach ($n in @(@('Tudo', ''), @('Programas', 'Programa'), @('Serviços', 'Serviço'), @('Drivers', 'Driver'))) { $q = if ($n[1]) { @($script:BtLista | Where-Object { $_.Tipo -eq $n[1] }).Count } else { $script:BtLista.Count }; $b = New-CjBtn "$($n[0]) ($q)" $(if ($n[0] -eq $f) { '' } else { 'Ghost' }) $n[0] { param($o) $script:BtFiltro = $o.Tag; Show-BootHist }; $b.Margin = '6,0,0,0'; $b.MinHeight = 30; $b.Padding = '12,3'; $b.FontSize = 12.5; $b.IsEnabled = $q -gt 0; [void]$bs.Children.Add($b) }
    [void]$spBtAtrasos.Children.Add((New-CjLado $s $bs)); $tp = @{ Programas = 'Programa'; 'Serviços' = 'Serviço'; Drivers = 'Driver' }[$f]
    foreach ($a in @($script:BtLista | Where-Object { -not $tp -or $_.Tipo -eq $tp } | Select-Object -First 12)) {
        $it = if ($a.Tipo -eq 'Programa') { @($script:StartupItems | Where-Object { $_.Exe -and [IO.Path]::GetFileName([string]$_.Exe) -eq $a.Arq })[0] } else { $null }
        $de = if ($a.DoWindows) { 'Faz parte do Windows. Costuma variar, não precisa mexer.' } elseif ($a.Tipo -eq 'Driver') { 'Driver varia entre um boot e outro. O ROdin não mexe em driver por aqui.' } elseif ($a.Tipo -eq 'Serviço') { 'Serviço que demorou para ficar pronto.' } elseif ($it -and $it.Quando -in 1, 2, 3) { 'Já está configurado para abrir depois do Windows.' } elseif ($it -and -not $it.Ativo) { 'Já não abre mais com o Windows.' } elseif ($it) { 'Abre junto com o Windows. Pode abrir um pouco depois, sem pesar.' } else { 'Não está na lista de baixo: quem abre é outro programa ou um serviço.' }
        $e = New-Object Windows.Controls.DockPanel; $se = New-CjSelo $a.Tipo $(switch ($a.Tipo) { 'Programa' { 'aviso' } 'Serviço' { 'info' } default { 'neutro' } }); $se.Margin = '0,0,12,0'; $se.MinWidth = 78; $se.Child.HorizontalAlignment = 'Center'; [void]$e.Children.Add($se)
        $q = New-Object Windows.Controls.StackPanel; [void]$q.Children.Add((New-CjT $a.Nome 14 '#FFFFFF' 'SemiBold')); [void]$q.Children.Add((New-CjT $de 12.5 '#9A9AA5')); $q.ToolTip = $a.Arq; [void]$e.Children.Add($q)
        $d = New-Object Windows.Controls.StackPanel; $d.Orientation = 'Horizontal'; $d.VerticalAlignment = 'Center'; $t = New-CjT ('+{0:N1} s' -f $a.Seg) 14 '#F5B83D' 'SemiBold'; $t.VerticalAlignment = 'Center'; $t.Margin = '12,0,0,0'; [void]$d.Children.Add($t)
        $b = if ($a.DoWindows) { $null } elseif ($it -and $it.Ativo -and $it.PodeAlternar -and $it.Quando -eq 0) { New-CjBtn 'Abrir 1 min depois' 'Ghost' $it { param($o) Set-StartupQuando $o.Tag 2; Load-Startup } } elseif ($a.Tipo -eq 'Driver') { New-CjBtn 'Ver drivers' 'Ghost' $null { Go-Page 'pDrivers' } } elseif ($a.Tipo -eq 'Serviço') { New-CjBtn 'Ver serviços' 'Ghost' $null { Start-Process services.msc } } else { $null }
        if ($b) { $b.Margin = '12,0,0,0'; [void]$d.Children.Add($b) }
        $bd = New-Object Windows.Controls.Border; $bd.BorderBrush = Brush '#2A2A30'; $bd.BorderThickness = '0,1,0,0'; $bd.Padding = '0,10,0,10'; $bd.Margin = $(if ($spBtAtrasos.Children.Count -eq 1) { '0,12,0,0' } else { '0' }); $bd.Child = New-CjLado $e $d; [void]$spBtAtrasos.Children.Add($bd)
    }
}
# O ROdin mede o boot só quando ele mesmo abriu junto com o Windows: do início do Windows até o PC ficar livre (CPU baixa por 10 s)
function Start-BootMedicao {
    if (-not $Bandeja) { return }
    try {
        $lb = $script:BootTime; if (((Get-Date) - $lb).TotalMinutes -gt 8) { return }; $chave = $lb.ToString('yyyyMMddHHmmss')
        if (@($script:Cfg.BootsRodin) | Where-Object { $_ -and $_.Boot -eq $chave }) { return }
        $script:BootMed = @{ Ini = $lb; Chave = $chave; Calmo = 0 }
        $script:TmBoot = New-Object Windows.Threading.DispatcherTimer; $script:TmBoot.Interval = [TimeSpan]::FromSeconds(2)
        $script:TmBoot.Add_Tick({
            $s = $Sync.Stats; if (-not $s) { return }; if ($s.Cpu -lt 25) { $script:BootMed.Calmo++ } else { $script:BootMed.Calmo = 0 }; $tot = ((Get-Date) - $script:BootMed.Ini).TotalSeconds
            if ($script:BootMed.Calmo -lt 5 -and $tot -le 600) { return }; $script:TmBoot.Stop(); $seg = [math]::Round($tot - 10)
            $l = @(@($script:Cfg.BootsRodin) | Where-Object { $_ -and $_.Auto }) + [pscustomobject]@{ Data = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Seg = $seg; Boot = $script:BootMed.Chave; Auto = $true }
            $script:Cfg.BootsRodin = @($l | Select-Object -Last 10); Save-Cfg; Log "Tempo de boot medido pelo ROdin: $seg s."; $script:BtEv = $null; if ($pInicializacao.IsVisible) { try { Show-BootHist } catch {} } }); $script:TmBoot.Start()
    } catch {}
}
$btnBootDepois.Add_Click({ $script:BtDepois = $true; $bdBootAntigo.Visibility = 'Collapsed' })
$btnBootCorrigir.Add_Click({
    if (-not (Confirm "O PC vai reiniciar agora. Salve o que estiver aberto antes.`n`nQuando voltar, espere uns 5 minutos e abra esta página: é o tempo que o Windows leva para gravar a medição." 'Reiniciar e medir o boot?' 'Reiniciar')) { return }
    $mu = @(Get-BootDiag | Where-Object { -not $_.Ok -and $_.K -in 'dps', 'log' })
    if ($mu.Count) {
        try { Set-Service DPS -StartupType Automatic -EA Stop; Start-Service DPS -EA Stop; Log 'Serviço de Diagnóstico (DPS) ligado.' } catch { Log "Não consegui ligar o DPS: $($_.Exception.Message)" }
        try { & wevtutil.exe sl 'Microsoft-Windows-Diagnostics-Performance/Operational' /e:true | Out-Null } catch {}
        Add-Mudanca 'Inicialização' 'Medição do tempo de boot ligada' 'desligado' 'ligado' 'info' $null }
    if ($script:BtTeste) { $script:BtReiniciou = $true; return }
    Start-Process shutdown.exe -ArgumentList '/r /t 5 /c "ROdin: reiniciando para medir o tempo de boot"' -WindowStyle Hidden
})

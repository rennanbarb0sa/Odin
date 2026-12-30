# ROdin - aparelhos Android: celular, TV e os próximos.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= DISPOSITIVOS ANDROID (celular, TV e os próximos)
# Aparelhos conhecidos ficam em Cfg.Aparelhos (nome, tipo, IP, última vez visto) para aparecerem mesmo desligados
$jobHub = {
    if (-not $Sync.Adb) { Send 'HubDevs' @{ SemAdb = $true }; return }
    & $Sync.Adb start-server 2>&1 | Out-Null
    # reconecta pela rede os aparelhos conhecidos que estão ligados (testa a porta antes, para não travar esperando)
    $fora = @(if ($Sync.CelDesl) { $Sync.CelDesl.Values }); $ips = @($Arg.Ips | Where-Object { $_ -and ("$_" -split ':')[0] -notin $fora } | Select-Object -Unique)
    if ($ips.Count) {
        $ten = @(foreach ($ip in $ips) { $h = ($ip -split ':')[0]; $pt = if ($ip -match ':(\d+)$') { [int]$matches[1] } else { 5555 }; $c = New-Object Net.Sockets.TcpClient; @{ C = $c; T = $c.ConnectAsync($h, $pt); Ip = "$($h):$pt" } })
        Start-Sleep -Milliseconds 500
        $vivos = @(foreach ($x in $ten) { try { if ($x.T.IsCompleted -and -not $x.T.IsFaulted -and $x.C.Connected) { $x.Ip } } catch {}; try { $x.C.Close() } catch {} })
        foreach ($ip in $vivos) { & $Sync.Adb connect $ip 2>&1 | Out-Null }
    }
    function Num($x) { $d = 0.0; if ([double]::TryParse("$x".Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { $d } else { $null } }
    $lst = New-Object System.Collections.ArrayList; $vistos = @{}
    foreach ($l in @(& $Sync.Adb devices -l 2>&1 | Select-Object -Skip 1)) {
        if (-not "$l".Trim() -or "$l" -match '^\*') { continue }
        $p = "$l" -split '\s+'; $ser = $p[0]; $st = $p[1]
        $via = if ($ser -match '^\d+\.\d+\.\d+\.\d+:\d+$' -or $ser -match '_adb-tls-connect') { 'Wi-Fi' } else { 'USB' }
        $ip = if ($ser -match '^(\d+\.\d+\.\d+\.\d+:\d+)$') { $matches[1] } else { '' }
        $mdl = if ("$l" -match 'model:(\S+)') { $matches[1] -replace '_', ' ' } else { '' }
        if ($st -ne 'device') { [void]$lst.Add(@{ Serial = $ser; Id = $ser; Nome = $(if ($mdl) { $mdl } else { 'Aparelho' }); Estado = $st; Ok = $false; Via = $via; Ip = $ip; Tipo = '' }); continue }
        $q = { param($k) ("$(& $Sync.Adb -s $ser shell getprop $k 2>&1)").Trim() }
        $sn = & $q 'ro.serialno'; if (-not $sn) { $sn = $ser }
        if ($via -eq 'Wi-Fi' -and $Sync.CelDesl -and $Sync.CelDesl.ContainsKey($sn)) { & $Sync.Adb disconnect $ser 2>&1 | Out-Null; continue }
        if ($vistos[$sn]) { continue }; $vistos[$sn] = 1
        $mk = & $q 'ro.product.marketname'; if (-not $mk) { $mk = & $q 'ro.config.marketing_name' }; $md = & $q 'ro.product.model'; $fab = & $q 'ro.product.manufacturer'
        $ti = Read-TipoAndroid $ser $sn "$mk $md"; $tipo = $ti.T
        $nome = if ($tipo -in 'celular', 'tablet') { Get-NomeModelo $mk $md $(if (-not $mk) { "$(& $Sync.Adb -s $ser shell settings get global device_name 2>&1)".Trim() }) } elseif ($mk) { $mk } elseif ($md) { $md } else { $mdl }; if (-not $nome) { $nome = $mdl }
        if ($fab -and $nome -and $nome -notmatch [regex]::Escape($fab) -and $tipo -eq 'tv') { $nome = "$((Get-Culture).TextInfo.ToTitleCase($fab.ToLower())) $nome" }
        $and = & $q 'ro.build.version.release'
        $bat = $null; $saude = $null
        if ($tipo -ne 'tv') { $b = "$(& $Sync.Adb -s $ser shell dumpsys battery 2>&1)"; if ($b -match 'present: true' -and $b -match 'level: (\d+)') { $bat = [int]$matches[1] }; if ($b -match 'health: (\d+)') { $saude = [int]$matches[1] } }
        $tot = $null; $liv = $null
        foreach ($ln in @("$(& $Sync.Adb -s $ser shell df -k /data 2>&1)" -split "`r?`n")) { $c = @("$ln".Trim() -split '\s+'); if ($c.Count -ge 4 -and (Num $c[1]) -and $null -ne (Num $c[3])) { $tot = (Num $c[1]) * 1KB; $liv = (Num $c[3]) * 1KB } }
        $mi = "$(& $Sync.Adb -s $ser shell cat /proc/meminfo 2>&1)"; $mt = if ($mi -match 'MemTotal:\s+(\d+)') { [double]$matches[1] * 1KB } else { $null }; $ma = if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { $null }
        if ($tipo -eq 'tv' -and -not $ip -and $Arg.TvSerial -eq $ser -and $ser -match ':\d+$') { $ip = $ser }
        [void]$lst.Add(@{ Serial = $ser; Id = $sn; Nome = $(if ($nome) { $nome } else { 'Aparelho Android' }); Estado = 'device'; Ok = $true; Via = $via; Ip = $ip; Tipo = $tipo; Box = $ti.Box; And = $and; Bat = $bat; Saude = $saude; Tot = $tot; Liv = $liv; Mt = $mt; Ma = $ma })
    }
    Send 'HubDevs' @{ Devs = @($lst) }
}
function Get-Aparelhos {
    $r = New-Object System.Collections.ArrayList
    foreach ($a in @($script:Cfg.Aparelhos)) {
        if (-not $a) { continue }
        $h = @{}; if ($a -is [hashtable]) { foreach ($k in $a.Keys) { $h[$k] = $a[$k] } } else { foreach ($p in $a.PSObject.Properties) { $h[$p.Name] = $p.Value } }
        if ($h.Id) { [void]$r.Add($h) }
    }
    , $r
}
function Start-Hub {
    $tHubStatus.Text = 'Procurando aparelhos...'; $tHubStatus.Visibility = 'Visible'
    $ips = New-Object System.Collections.ArrayList
    foreach ($a in (Get-Aparelhos)) { if ($a.Ip) { [void]$ips.Add("$($a.Ip)") } }
    foreach ($t in @($script:Cfg.TvsUsadas)) { if ($t -and $t.Ip) { [void]$ips.Add("$($t.Ip)") } }
    if ($script:Cfg.TvIp) { [void]$ips.Add("$($script:Cfg.TvIp)") }
    Start-Task 'Procurar dispositivos Android' $jobHub @{ Ips = @($ips); TvSerial = "$($Sync.TvSerial)" }
}
$Handlers['HubDevs'] = { param($v)
    if ($v.SemAdb) { $bdHubAdb.Visibility = 'Visible'; $script:HubAgora = @(); Show-Hub; return }
    $bdHubAdb.Visibility = 'Collapsed'
    $script:HubAgora = @($v.Devs | Where-Object { $_ })
    # guarda os aparelhos vistos (para aparecerem depois, mesmo desligados)
    $conh = Get-Aparelhos
    foreach ($d in @($script:HubAgora | Where-Object { $_.Ok })) {
        $a = $null; foreach ($x in $conh) { if ($x.Id -eq $d.Id) { $a = $x; break } }
        if (-not $a) { $a = @{ Id = $d.Id }; [void]$conh.Add($a) }
        $a.Nome = $d.Nome; $a.Tipo = $d.Tipo; $a.Box = [bool]$d.Box; $a.And = $d.And; $a.Via = $d.Via; $a.Ult = (Get-Date).ToString('dd/MM/yyyy HH:mm'); if ($d.Ip) { $a.Ip = $d.Ip }
    }
    $script:Cfg.Aparelhos = @($conh | Select-Object -First 20); Save-Cfg
    Show-Hub
}
function Get-HubVisual([string]$tipo, [bool]$box = $false) {
    if ($tipo -eq 'tv' -and $box) { return @{ G = 'E7F4'; C = '#7C3AED'; N = 'TV Box' } }
    switch ($tipo) {
        'tv'      { @{ G = 'E7F4'; C = '#7C3AED'; N = 'TV' } }
        'carro'   { @{ G = 'E804'; C = '#F59E0B'; N = 'Multimídia' } }
        'relogio' { @{ G = 'E916'; C = '#06B6D4'; N = 'Relógio' } }
        'tablet'  { @{ G = 'E70A'; C = '#22C55E'; N = 'Tablet' } }
        default   { @{ G = 'E8EA'; C = '#22C55E'; N = 'Celular' } }
    }
}
function New-HubBotao([string]$txt, [bool]$pri, [scriptblock]$acao, $dado) {
    $b = New-Object Windows.Controls.Button; $b.Content = $txt; $b.Margin = '0,0,8,0'; $b.Padding = '12,5'; $b.MinHeight = 30
    if (-not $pri) { $b.Style = $win.FindResource('Ghost') }
    $b.Tag = @{ A = $acao; D = $dado }; $b.Add_Click({ param($s) & $s.Tag.A $s.Tag.D }); $b
}
function New-HubBarra([string]$rot, [string]$val, [double]$frac, [string]$cor) {
    $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '0,0,10,0'
    $dp = New-Object Windows.Controls.DockPanel
    $tv = New-Object Windows.Controls.TextBlock; $tv.Text = $val; $tv.FontWeight = 'SemiBold'; [Windows.Controls.DockPanel]::SetDock($tv, 'Right'); [void]$dp.Children.Add($tv)
    $tr = New-Object Windows.Controls.TextBlock; $tr.Text = $rot; $tr.Foreground = Brush '#B9B9C2'; [void]$dp.Children.Add($tr)
    $g = New-Object Windows.Controls.Grid; $g.Height = 6; $g.Margin = '0,5,0,0'
    $fundo = New-Object Windows.Controls.Border; $fundo.CornerRadius = 3; $fundo.Background = Brush '#2C2C32'; [void]$g.Children.Add($fundo)
    $f = [math]::Max(0, [math]::Min(1, $frac))
    $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = [Windows.GridLength]::new([math]::Max(0.001, $f), 'Star'); $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = [Windows.GridLength]::new([math]::Max(0.001, 1 - $f), 'Star')
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
    $fundo.SetValue([Windows.Controls.Grid]::ColumnSpanProperty, 2)
    $bar = New-Object Windows.Controls.Border; $bar.CornerRadius = 3; $bar.Background = Brush $cor; [void]$g.Children.Add($bar)
    [void]$sp.Children.Add($dp); [void]$sp.Children.Add($g); $sp
}
# Tipo escolhido pela pessoa quando o aparelho se identifica errado (comum em TV Box e tablet genéricos). Fica em Cfg.Aparelhos
function Update-TipoFixo { $h = @{}; foreach ($a in (Get-Aparelhos)) { if ($a.TipoFixo) { $h["$($a.Id)"] = "$($a.TipoFixo)" } }; $Sync.TipoFixo = $h }
function Set-HubTipo($d, [string]$tipo) {
    $l = Get-Aparelhos; foreach ($a in $l) { if ($a.Id -eq $d.Id) { $a.TipoFixo = $tipo } }
    $script:Cfg.Aparelhos = @($l); Save-Cfg; Update-TipoFixo
    if ($tipo -in 'celular', 'tablet' -and $Sync.TvSerial -eq $d.Serial) { $Sync.TvSerial = $null; $script:TvInfo = $null; $tTvStatus.Text = 'Desconectada'; $tTvStatus.Foreground = Brush '#9A9AA5'; try { Update-TvDevCard } catch {} }
    Start-Hub; if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs }
}
function New-HubTipo($d) {
    $b = New-HubBotao 'Tipo' $false { param($x) } $d; $b.ToolTip = 'O ROdin errou o tipo deste aparelho? Escolha o certo aqui.'
    $m = New-Object Windows.Controls.ContextMenu; $atual = "$($Sync.TipoFixo[$d.Id])"
    foreach ($o in @(@('Detectar sozinho', ''), @('Celular', 'celular'), @('Tablet', 'tablet'), @('TV', 'tv'), @('TV Box', 'tvbox'))) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $o[0]; $mi.Tag = @{ D = $d; T = $o[1] }; $mi.IsChecked = $atual -eq $o[1]
        $mi.Add_Click({ param($s) Set-HubTipo $s.Tag.D $s.Tag.T }); [void]$m.Items.Add($mi)
    }
    $b.ContextMenu = $m; $b.Add_Click({ param($s) $s.ContextMenu.PlacementTarget = $s; $s.ContextMenu.Placement = 'Bottom'; $s.ContextMenu.IsOpen = $true }); $b
}
Update-TipoFixo
function Show-Hub {
    $ugHub.Children.Clear()
    $agora = @($script:HubAgora)
    $conh = Get-Aparelhos
    $cards = New-Object System.Collections.ArrayList
    foreach ($d in $agora) { [void]$cards.Add(@{ D = $d; On = $d.Ok; Est = $d.Estado }) }
    foreach ($a in $conh) { if (-not @($agora | Where-Object { $_.Id -eq $a.Id }).Count) { [void]$cards.Add(@{ D = $a; On = $false; Est = 'off' }) } }
    $nCel = 0; $nTv = 0
    foreach ($a in $conh) { if ($a.Tipo -eq 'tv') { $nTv++ } elseif ($a.Tipo -in 'celular', 'tablet', '') { $nCel++ } }
    Set-NavBadge 'pAndroid' $(if ($nCel) { "$nCel" } else { $null }) $(if (@($agora | Where-Object { $_.Ok -and $_.Tipo -ne 'tv' }).Count) { 'ok' } else { $null })
    Set-NavBadge 'pTv' $(if ($nTv) { "$nTv" } else { $null }) $(if (@($agora | Where-Object { $_.Ok -and $_.Tipo -eq 'tv' }).Count) { 'ok' } else { $null })
    if (-not $cards.Count) {
        $tHubStatus.Text = 'Nenhum aparelho ainda. Clique em "Conectar dispositivo": celular e tablet pelo cabo ou Wi-Fi, TV e TV Box pela rede.'; $tHubStatus.Visibility = 'Visible'; return
    }
    $on = @($cards | Where-Object { $_.On }).Count
    $tHubStatus.Text = "$on conectado(s) de $($cards.Count) aparelho(s)."
    foreach ($c in $cards) {
        $d = $c.D; $vis = Get-HubVisual "$($d.Tipo)" ([bool]$d.Box); $ehTv = $d.Tipo -eq 'tv' -and -not $d.Box
        $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card'); if (-not $c.On) { $card.Opacity = 0.8 }
        $st = New-Object Windows.Controls.StackPanel
        # cabeçalho: ícone, nome, tipo e etiqueta de estado
        $hd = New-Object Windows.Controls.DockPanel
        $tg = New-Object Windows.Controls.Border; $tg.CornerRadius = 7; $tg.Padding = '8,2'; $tg.VerticalAlignment = 'Top'; $tg.Margin = '8,2,0,0'; $tgt = New-Object Windows.Controls.TextBlock; $tgt.FontSize = 11.5; $tgt.FontWeight = 'SemiBold'; $tg.Child = $tgt
        switch ($c.Est) {
            'device' { $tgt.Text = $(if ($ehTv) { 'conectada' } else { 'conectado' }); $tg.Background = Brush '#1F2F25'; $tgt.Foreground = Brush '#86EFAC' }
            'unauthorized' { $tgt.Text = 'sem permissão'; $tg.Background = Brush '#3A2F1A'; $tgt.Foreground = Brush '#FCE100' }
            'off' { $tgt.Text = $(if ($ehTv) { 'desligada' } else { 'desconectado' }); $tg.Background = Brush '#2C2C32'; $tgt.Foreground = Brush '#B9B9C2' }
            default { $tgt.Text = "$($c.Est)"; $tg.Background = Brush '#3A2F1A'; $tgt.Foreground = Brush '#FCE100' }
        }
        [Windows.Controls.DockPanel]::SetDock($tg, 'Right'); [void]$hd.Children.Add($tg)
        $ic = New-Object Windows.Controls.Border; $ic.Width = 46; $ic.Height = 46; $ic.CornerRadius = 14; $ic.Margin = '0,0,12,0'
        $cc = (Brush $vis.C).Color; $ic.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x33, $cc.R, $cc.G, $cc.B))
        $gl = New-Object Windows.Controls.TextBlock; $gl.Text = [string][char][Convert]::ToInt32($vis.G, 16); $gl.FontFamily = $win.FindResource('Icons'); $gl.FontSize = 20; $gl.Foreground = Brush $vis.C; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'; $ic.Child = $gl
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$hd.Children.Add($ic)
        $nm = New-Object Windows.Controls.StackPanel; $nm.VerticalAlignment = 'Center'
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = "$($d.Nome)"; $t1.FontWeight = 'SemiBold'; $t1.FontSize = 15; $t1.TextTrimming = 'CharacterEllipsis'
        $sub = if ($c.On) { (@($vis.N, $(if ($d.And) { "Android $($d.And)" }), $d.Via) | Where-Object { $_ }) -join ' · ' } elseif ($d.Ult) { "$($vis.N) · visto em $($d.Ult)" } else { $vis.N }
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.TextTrimming = 'CharacterEllipsis'
        [void]$nm.Children.Add($t1); [void]$nm.Children.Add($t2); [void]$hd.Children.Add($nm)
        [void]$st.Children.Add($hd)
        $avisos = New-Object System.Collections.ArrayList
        if ($c.On) {
            $gm = New-Object Windows.Controls.Primitives.UniformGrid; $gm.Columns = 2; $gm.Margin = '0,14,0,0'
            if ($null -ne $d.Bat) { [void]$gm.Children.Add((New-HubBarra 'Bateria' "$($d.Bat)%" ($d.Bat / 100) $(if ($d.Bat -le 20) { '#FF99A4' } else { '#6CCB5F' }))) }
            elseif ($d.Mt -and $d.Ma) { $fr = $d.Ma / $d.Mt; [void]$gm.Children.Add((New-HubBarra 'Memória livre' (Fmt $d.Ma) $fr $(if ($fr -lt 0.15) { '#FF99A4' } elseif ($fr -lt 0.3) { '#F5B83D' } else { '#6CCB5F' }))) }
            if ($d.Tot) { $us = $d.Tot - $d.Liv; [void]$gm.Children.Add((New-HubBarra 'Espaço' "$(Fmt $us) de $(Fmt $d.Tot)" ($us / $d.Tot) $(if ($d.Liv / $d.Tot -lt 0.1) { '#FF99A4' } else { '#60CDFF' }))) }
            if ($gm.Children.Count) { [void]$st.Children.Add($gm) }
            if ($d.Tot -and $d.Liv / $d.Tot -lt 0.1) { [void]$avisos.Add("Espaço quase cheio: só $(Fmt $d.Liv) livres") }
            if ($d.Saude -in 3, 4, 5) { [void]$avisos.Add('Bateria com problema (desgastada ou esquentando)') }
            if ($d.Mt -and $d.Ma -and $d.Tipo -eq 'tv' -and $d.Ma / $d.Mt -lt 0.15) { [void]$avisos.Add("Pouca memória livre: $(if ($ehTv) { 'a TV' } else { 'o aparelho' }) pode travar. Use `"Limpar`".") }
            if ($d.Tipo -ne 'tv' -and $Sync.Serial -eq $d.Serial -and $script:MobAvisos) { try { $n = @($script:MobAvisos.Itens).Count; if ($n) { [void]$avisos.Add("$n aviso(s) na Visão geral") } } catch {} }
        } elseif ($c.Est -eq 'unauthorized') { [void]$avisos.Add('Toque em PERMITIR na tela do aparelho e clique em "Procurar de novo".') }
        elseif ($d.Tipo -eq 'tv') { [void]$avisos.Add("Ligue $(if ($ehTv) { 'a TV' } else { 'a TV Box' }) na mesma rede do PC para conectar de novo.") }
        elseif ($d.Ip) { [void]$avisos.Add('Ligue a Depuração por Wi-Fi no aparelho para conectar de novo.') }
        else { [void]$avisos.Add('Conecte o cabo USB para usar de novo.') }
        if ($avisos.Count) {
            $ta = New-Object Windows.Controls.TextBlock; $ta.Text = ($avisos -join "`n"); $ta.TextWrapping = 'Wrap'; $ta.FontSize = 12.5; $ta.Margin = '0,10,0,0'
            $ta.Foreground = if ($c.On -and $avisos.Count) { Brush '#FCE100' } else { Brush '#B9B9C2' }; [void]$st.Children.Add($ta)
        }
        $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,12,0,0'
        if ($c.On) {
            if ($d.Tipo -eq 'tv') {
                [void]$wp.Children.Add((New-HubBotao 'Abrir' $true { param($x) Open-HubTv $x 'Controle' } $d))
                [void]$wp.Children.Add((New-HubBotao 'Limpar' $false { param($x) Open-HubTv $x 'Diagnóstico e limpeza' } $d))
                [void]$wp.Children.Add((New-HubBotao 'Ver a tela' $false { param($x) Start-Espelhar $x.Serial "Tela de $($x.Nome)" } $d))
            } elseif ($d.Tipo -eq 'relogio') { [void]$wp.Children.Add((New-HubBotao 'Abrir' $true { param($x) Go-Page 'pAndroid'; try { Set-SubAba $wpMobAbas 'Relógio' } catch {}; if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs } } $d))
            } else {
                [void]$wp.Children.Add((New-HubBotao 'Abrir' $true { param($x) Open-HubCel $x 'Visão geral' } $d))
                [void]$wp.Children.Add((New-HubBotao 'Backup' $false { param($x) Open-HubCel $x 'Backup' } $d))
                [void]$wp.Children.Add((New-HubBotao 'Espelhar tela' $false { param($x) Start-Espelhar $x.Serial "Tela de $($x.Nome)" } $d))
            }
            if ($d.Tipo -ne 'relogio') { [void]$wp.Children.Add((New-HubTipo $d)) }
        } elseif ($c.Est -eq 'off') {
            if ($d.Ip) { [void]$wp.Children.Add((New-HubBotao 'Tentar conectar' $false { param($x) Start-Hub } $d)) }
            [void]$wp.Children.Add((New-HubBotao 'Esquecer' $false { param($x)
                if (-not (Confirm "Tirar $($x.Nome) da lista? Ele volta a aparecer quando for conectado de novo." -Titulo 'Esquecer aparelho' -Botao 'Esquecer')) { return }
                $script:Cfg.Aparelhos = @((Get-Aparelhos) | Where-Object { $_.Id -ne $x.Id }); Save-Cfg; Show-Hub } $d))
        } else { [void]$wp.Children.Add((New-HubBotao 'Procurar de novo' $false { param($x) Start-Hub } $d)) }
        [void]$st.Children.Add($wp)
        $card.Child = $st; [void]$ugHub.Children.Add($card)
    }
}
function Open-HubCel($d, [string]$aba) {
    $Sync.Serial = $d.Serial
    Go-Page 'pAndroid'
    try { Set-SubAba $wpMobAbas $aba } catch {}
    if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs }
}
function Open-HubTv($d, [string]$aba) {
    Go-Page 'pTv'
    try { Set-SubAba $wpTvAbas $aba } catch {}
    $alvo = if ("$($d.Ip)" -match '[.:]') { "$($d.Ip)" } elseif ("$($d.Serial)" -match '^\d+\.\d+\.\d+\.\d+') { "$($d.Serial)" } else { '' }
    if ($alvo) { $txtTvIp.Text = ($alvo -replace ':5555$', ''); $btnTvConnect.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
    elseif ($d.Serial) {
        # pelo cabo USB (comum em TV Box) não há endereço para conectar: já usa o aparelho
        $Sync.TvSerial = $d.Serial; $script:TvInfo = @{ Nome = "$($d.Nome)"; And = "$($d.And)"; Ip = 'cabo USB'; Box = [bool]$d.Box }
        $tTvStatus.Text = "Conectada: $($d.Nome)"; $tTvStatus.Foreground = Brush '#3DDC84'; try { Update-TvDevCard } catch {}; Load-Pkgs 'Tv'
    }
}
$btnHubProcurar.Add_Click({ Start-Hub })
$btnHubAdb.Add_Click({ $btnAdbBaixar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) })
$btnHubConectar.Add_Click({
    $m = New-Object Windows.Controls.ContextMenu
    foreach ($o in @(@('Celular ou tablet (cabo USB ou Wi-Fi)', 'pAndroid', 'Visão geral'), @('Relógio Wear OS (pelo Wi-Fi)', 'pAndroid', 'Relógio'), @('TV ou TV Box (pela rede)', 'pTv', 'Controle'))) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $o[0]; $mi.Tag = $o
        $mi.Add_Click({ param($s) Go-Page $s.Tag[1]; try { Set-SubAba $(if ($s.Tag[1] -eq 'pTv') { $wpTvAbas } else { $wpMobAbas }) $s.Tag[2] } catch {} }); [void]$m.Items.Add($mi)
    }
    $m.PlacementTarget = $btnHubConectar; $m.Placement = 'Bottom'; $m.IsOpen = $true
})

# Pré-carrega, uma de cada vez, as páginas que leem dados ao abrir (a janela abre antes, sem esperar)
$script:PreMontar = New-Object System.Collections.Queue
foreach ($pg in @('pConversor', 'pGravar', 'pPerifericos', 'pOtimizar', 'pBackup', 'pAndroid', 'pTv', 'pPartida', 'pLinha', 'pLuz', 'pDispositivos', 'pLimpeza', 'pRede', 'pDrivers', 'pDesempenho', 'pDiscos', 'pArquivos', 'pReparo', 'pProgramas', 'pDesinstalar', 'pInicializacao', 'pPdf', 'pBaixar', 'pConfig')) { $script:PreMontar.Enqueue($pg) }
# monta (sem mostrar) uma página por vez, para a primeira visita ser instantânea
function Invoke-PreMontar {
    if (-not $script:PreMontar.Count -or -not $win.IsVisible -or $script:PagAgendada) { return }
    if (((Get-Date) - $script:JanelaAberta).TotalSeconds -lt 16) { return }
    $nome = $script:PreMontar.Dequeue()
    $p = $null; try { $p = $win.FindName($nome) } catch {}
    if (-not $p -or $p.Visibility -ne 'Collapsed') { return }
    try { $p.Visibility = 'Hidden'; $p.UpdateLayout() } catch {} finally { if ($Nav.SelectedItem.Tag -ne $nome) { $p.Visibility = 'Collapsed' } }
}
function Invoke-PreCarga {
    if (-not $win.IsVisible -or -not $script:JanelaAberta) { return }
    $seg = ((Get-Date) - $script:JanelaAberta).TotalSeconds
    if ($seg -ge 3 -and -not $script:PreFicha) { $script:PreFicha = $true; if (-not $script:Ficha) { Start-Task 'Ficha do PC' $jobFicha } }
    if ($seg -ge 8 -and -not $script:PreLinha) { $script:PreLinha = $true; if (-not $script:TlDados) { Start-Linha } }
    if ($seg -ge 13 -and -not $script:PreReparo) { $script:PreReparo = $true; if (-not $ugSeguranca.Children.Count) { Start-Task 'Segurança do PC' $jobSeguranca; Start-Task 'Listar pontos de restauração' $jobPontos } }
    if ($script:PreFicha -and $script:PreLinha -and $script:PreReparo) { $script:PreCarregado = $true }
}
$win.Add_IsVisibleChanged({ if ($win.IsVisible -and -not $script:JanelaAberta) { $script:JanelaAberta = Get-Date } })
# fim: Aparelhos

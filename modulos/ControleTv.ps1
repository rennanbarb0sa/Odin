# ROdin - controle remoto da TV e arquivos do celular.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= ODIN TV: CONTROLE REMOTO
function TvAdb([string]$args2) {
    if (-not $Sync.Adb -or -not $Sync.TvSerial) { Log 'Conecte a TV primeiro.'; return }
    $psi = New-Object Diagnostics.ProcessStartInfo($Sync.Adb, "-s $($Sync.TvSerial) $args2"); $psi.CreateNoWindow = $true; $psi.UseShellExecute = $false
    try { [void][Diagnostics.Process]::Start($psi) } catch {}
}
function TvKey($code) { TvAdb "shell input keyevent $code" }
$bdRemote.Add_MouseWheel({ param($s, $e) TvKey $(if ($e.Delta -gt 0) { 24 } else { 25 }); $e.Handled = $true })
Add-Montar 'tvfileira' { try { Show-TvAppsFileira } catch { Log "Fileira de apps da TV: $($_.Exception.Message)" } }
# ---------------------------------------------------------------- Celulares e TVs salvos (1.2.22)
function Format-Uso([string]$quando) {
    $d = [datetime]::MinValue; if (-not $quando -or -not [datetime]::TryParse($quando, [ref]$d)) { return '' }
    $n = ((Get-Date).Date - $d.Date).Days
    if ($n -le 0) { "hoje às $($d.ToString('HH:mm'))" } elseif ($n -eq 1) { "ontem às $($d.ToString('HH:mm'))" } elseif ($n -lt 14) { "há $n dias" } elseif ($n -lt 60) { "há $([int][math]::Floor($n / 7)) semanas" } else { "há $([int][math]::Floor($n / 30)) meses" }
}
function New-CartaoSalvo($o) {
    # $o: Nome, Linha, Uso, Conectado, Ocupado, Icone, Dado, Clique, Renomear, Esquecer
    $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 12; $bd.BorderThickness = 1; $bd.Padding = '12,10'; $bd.Margin = '0,0,10,10'; $bd.Width = 314
    $bd.Background = Brush '#1E1E22'; $bd.BorderBrush = if ($o.Conectado) { Brush $AccentHex } else { Brush '#2E2E34' }
    $dp = New-Object Windows.Controls.DockPanel
    $b = New-Object Windows.Controls.Button; $b.Margin = '10,0,0,0'; $b.Padding = '12,6'; $b.FontSize = 12.5; $b.MinHeight = 32; $b.VerticalAlignment = 'Center'; $b.Tag = $o
    $b.Content = $(if ($o.Ocupado) { 'Conectando...' } elseif ($o.Conectado) { 'Desconectar' } else { 'Conectar' }); $b.IsEnabled = -not $o.Ocupado; if ($o.Conectado) { $b.Style = $win.FindResource('Ghost') }
    $b.Add_Click({ param($s) & $s.Tag.Clique $s.Tag.Dado ([bool]$s.Tag.Conectado) }); [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [void]$dp.Children.Add($b)
    $ic = New-Object Windows.Controls.Border; $ic.Width = 36; $ic.Height = 36; $ic.CornerRadius = 9; $ic.Margin = '0,0,12,0'; $ic.Background = Brush $AccentSel; $ic.VerticalAlignment = 'Center'
    $it = New-Object Windows.Controls.TextBlock; $it.Text = [string][char]$o.Icone; $it.FontFamily = $win.FindResource('Icons'); $it.FontSize = 16; $it.HorizontalAlignment = 'Center'; $it.VerticalAlignment = 'Center'; $it.Foreground = Brush $AccentHex; $ic.Child = $it
    [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$dp.Children.Add($ic)
    $tx = New-Object Windows.Controls.StackPanel; $tx.VerticalAlignment = 'Center'
    foreach ($l in @(@($o.Nome, 13.5, '#FFFFFF'), @($o.Linha, 11.5, '#9A9AA5'), @($(if ($o.Conectado) { "● conectad$($o.Gen) agora" } elseif ($o.Uso) { "usad$($o.Gen) $($o.Uso)" } else { '' }), 11.5, $(if ($o.Conectado) { '#6CCB5F' } else { '#9A9AA5' })))) {
        if (-not $l[0]) { continue }; $t = New-Object Windows.Controls.TextBlock; $t.Text = [string]$l[0]; $t.FontSize = $l[1]; $t.Foreground = Brush $l[2]; $t.TextTrimming = 'CharacterEllipsis'; if ($l[1] -gt 13) { $t.FontWeight = 'SemiBold'; if ($o.Mod) { $rn = New-Object Windows.Documents.Run "  $($o.Mod)"; $rn.FontSize = 11; $rn.FontWeight = 'Normal'; $rn.Foreground = Brush '#9A9AA5'; [void]$t.Inlines.Add($rn) } }; [void]$tx.Children.Add($t) }
    [void]$dp.Children.Add($tx); $bd.Child = $dp; $bd.ToolTip = "$($o.Nome)`n$($o.Linha)`nBotão direito: renomear ou esquecer"
    $m = New-Object Windows.Controls.ContextMenu
    foreach ($a in @(@('Renomear', $o.Renomear), @('Esquecer', $o.Esquecer))) { $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $a[0]; $mi.Tag = @{ F = $a[1]; D = $o.Dado }; $mi.Add_Click({ param($x) & $x.Tag.F $x.Tag.D }); [void]$m.Items.Add($mi) }
    $bd.ContextMenu = $m; $bd
}
# Celulares: Cfg.CelSalvos = Id (número de série), Nome, Apelido, Ip, Porta, Uso
$script:CelOcupado = ''; $script:CelEsquecido = @{}
function Get-CelSalvos { , @(@($script:Cfg.CelSalvos) | Where-Object { $_ -and $_.Id }) }
function Get-CelNome($c) { if ($c.Apelido) { "$($c.Apelido)" } else { "$($c.Nome)" } }
# os salvos antes da 1.2.53 tinham o código no lugar do nome
foreach ($c in @(@($script:Cfg.CelSalvos) + @($script:Cfg.Aparelhos) | Where-Object { $_ -and "$($_.Nome)" -match '^SM-[SGFAM]\d{3}' })) { try { $c | Add-Member -NotePropertyName Mod -NotePropertyValue "$($c.Nome)" -Force; $c.Nome = Get-NomeModelo '' "$($c.Nome)" } catch {} }
function Test-CelConectado($c) { @($script:MobDevs | Where-Object { $_ -and $_.Ok -and $_.Via -eq 'Wi-Fi' -and "$($_.Sn)" -eq "$($c.Id)" })[0] }
function Save-CelSalvos($devs) {
    $l = Get-CelSalvos; $mudou = $false
    foreach ($d in @($devs)) {
        if (-not $d -or -not $d.Ok -or $d.Via -ne 'Wi-Fi' -or -not $d.Sn -or -not $d.Ip -or $script:CelEsquecido["$($d.Sn)"]) { continue }
        $a = @($l | Where-Object { "$($_.Id)" -eq "$($d.Sn)" })[0]
        $novo = [pscustomobject]@{ Id = "$($d.Sn)"; Nome = "$($d.Nome)"; Apelido = "$(if ($a) { $a.Apelido })"; Ip = "$($d.Ip)"; Porta = "$($d.Porta)"; Uso = (Get-Date -Format 's'); Mod = "$($d.Mod)"; Tipo = "$($d.Tipo)" }
        $l = @(@($novo) + @($l | Where-Object { "$($_.Id)" -ne "$($d.Sn)" }) | Select-Object -First 8); $mudou = $true
    }
    if ($mudou) { $script:Cfg.CelSalvos = @($l); Save-Cfg }
}
function Show-CelSalvos {
    $l = Get-CelSalvos; $wpMobSalvos.Children.Clear()
    $spMobSalvos.Visibility = $(if ($l.Count) { 'Visible' } else { 'Collapsed' }); $tMobNovoTit.Text = $(if ($l.Count) { 'Conectar um celular ou tablet novo (Android 11 ou mais novo)' } else { 'Conectar sem cabo (Android 11 ou mais novo)' })
    foreach ($c in $l) {
        [void]$wpMobSalvos.Children.Add((New-CartaoSalvo @{ Nome = (Get-CelNome $c); Mod = $(if ("$($c.Mod)" -ne "$($c.Nome)") { "$($c.Mod)" }); Linha = "$($c.Ip) · porta $($c.Porta)"; Uso = (Format-Uso $c.Uso); Conectado = [bool](Test-CelConectado $c); Ocupado = ($script:CelOcupado -eq "$($c.Id)"); Icone = $(if ($c.Tipo -eq 'tablet') { 0xE70A } else { 0xE8EA }); Gen = 'o'; Dado = $c
            Clique = { param($c, $con) if ($con) { $d = Test-CelConectado $c; if ($d) { Stop-Celular $d } } else { Start-CelSalvo $c } }
            Renomear = { param($c) $n = Ask-Texto 'Nome para este aparelho (só aparece no ROdin):' 'Renomear aparelho' $(if ($c.Apelido) { $c.Apelido } else { $c.Nome }); if ($n) { foreach ($x in (Get-CelSalvos)) { if ("$($x.Id)" -eq "$($c.Id)") { $x.Apelido = "$n".Trim() } }; Save-Cfg; Show-CelSalvos } }
            Esquecer = { param($c) $script:CelEsquecido["$($c.Id)"] = $true; $script:Cfg.CelSalvos = @((Get-CelSalvos) | Where-Object { "$($_.Id)" -ne "$($c.Id)" }); Save-Cfg; Show-CelSalvos; Log "Celular esquecido: $($c.Nome). O pareamento continua valendo no celular." } }))
    }
    if ($l.Count -and -not $txtPairIp.Text.Trim()) { $txtPairIp.Text = "$($l[0].Ip):" }
}
function Start-CelSalvo($c, [bool]$Auto = $false) {
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro.'; return }; if ($script:CelOcupado) { return }
    Set-CelDesl "$($c.Id)"; $script:CelOcupado = "$($c.Id)"; $tMobSalvosRes.Visibility = 'Collapsed'; Show-CelSalvos
    Start-Task "Conectar $(if ($c.Apelido) { $c.Apelido } else { $c.Nome })" $jobCelSalvo @{ Id = "$($c.Id)"; Ip = "$($c.Ip)"; Porta = "$($c.Porta)"; Nome = $(if ($c.Apelido) { "$($c.Apelido)" } else { "$($c.Nome)" }); Auto = $Auto }
}
$jobCelSalvo = {
    # 1) o próprio celular anuncia na rede o endereço e a porta atuais; 2) sem anúncio, tenta o último endereço
    $ok = $false; $alvo = ''; $m = ''
    try {
        & $Sync.Adb start-server 2>&1 | Out-Null
        $tent = { param($x) $o = (& $Sync.Adb connect $x 2>&1 | Out-String).Trim(); $e = "$(& $Sync.Adb devices 2>&1 | Out-String)"; @{ O = $o; Ok = ($o -match '(?i)connected to' -and $o -notmatch '(?i)failed' -and $e -match ([regex]::Escape($x) + '\s+device')) } }
        for ($i = 0; $i -lt 5 -and -not $alvo; $i++) {
            $porIp = ''
            foreach ($ln in @(& $Sync.Adb mdns services 2>&1)) { if ("$ln" -match '_adb-tls-connect' -and "$ln" -match '(\d+\.\d+\.\d+\.\d+):(\d+)') { $e1 = "$($matches[1]):$($matches[2])"; if ("$ln".Contains("adb-$($Arg.Id)-")) { $alvo = $e1; break } elseif ($matches[1] -eq $Arg.Ip -and "$ln" -notmatch 'adb-\w+-') { $porIp = $e1 } } }
            if (-not $alvo) { $alvo = $porIp }; if (-not $alvo) { Start-Sleep -Milliseconds 800 }
        }
        $lista = @(@($alvo, "$($Arg.Ip):$($Arg.Porta)") | Where-Object { $_ -match ':\d+$' } | Select-Object -Unique); $r = $null
        foreach ($x in $lista) { $r = & $tent $x; if ($r.Ok) { $ok = $true; $alvo = $x; break } }
        $m = if ($ok) { "✓ $($Arg.Nome) conectado$(if ($alvo -ne "$($Arg.Ip):$($Arg.Porta)") { ' (o endereço mudou e foi atualizado)' })." }
             elseif ($r -and $r.O -match '(?i)authenticat|unauthorized') { "$($Arg.Nome) não reconhece mais este PC. Faça o Passo 1 (parear) de novo." }
             else { "Não achei o $($Arg.Nome) na rede. No celular, ligue Opções do desenvolvedor › Depuração por Wi-Fi e confira se ele está no mesmo Wi-Fi do PC." }
    } catch { $m = "Não conectou: $($_.Exception.Message)" }
    Send 'CelConn' @{ Ok = $ok; T = $m; Alvo = $alvo; Auto = $Arg.Auto; Rel = $Arg.Rel }
}
$Handlers['CelConn'] = { param($v)
    if ($v.Rel) { Receive-RelSalvo $v; return }
    $script:CelOcupado = ''; if ($v.Ok) { $Sync.Serial = $v.Alvo; Start-Task 'Procurar celulares' $jobDevs }; Resume-Apk 'And' ([bool]$v.Ok) $v.T
    if ($v.Auto -and -not $v.Ok) { Log "Conectar sozinho: $($v.T)"; Show-CelSalvos; return }
    $tMobSalvosRes.Text = $v.T; $tMobSalvosRes.Foreground = $(if ($v.Ok) { Brush '#86EFAC' } else { Brush '#F5B83D' }); $tMobSalvosRes.Visibility = 'Visible'; Show-CelSalvos
}
function Start-CelAuto {
    if ($script:CelAutoTentou -or $script:Cfg.MobAuto -eq $false -or -not $Sync.Adb -or $Sync.Serial) { return }
    $l = @((Get-CelSalvos) | ForEach-Object { $_ } | Where-Object { $_ -and -not $Sync.CelDesl.ContainsKey("$($_.Id)") }); if ($l.Count) { $script:CelAutoTentou = $true; Start-CelSalvo $l[0] $true }
}
$chkMobAuto.IsChecked = ($script:Cfg.MobAuto -ne $false); $chkMobAuto.Add_Click({ $script:Cfg.MobAuto = [bool]$chkMobAuto.IsChecked; Save-Cfg })
$chkTvAuto.IsChecked = ($script:Cfg.TvAuto -ne $false); $chkTvAuto.Add_Click({ $script:Cfg.TvAuto = [bool]$chkTvAuto.IsChecked; Save-Cfg })
# TVs: Cfg.TvsUsadas = Ip, Nome, Apelido, Uso
$script:TvOcupada = ''
function Show-TvUsadas {
    $l = @(@($script:Cfg.TvsUsadas) | Where-Object { $_ -and $_.Ip }); $wpTvSalvos.Children.Clear()
    $spTvSalvos.Visibility = $(if ($l.Count) { 'Visible' } else { 'Collapsed' }); $tTvNovoTit.Text = $(if ($l.Count) { 'Conectar uma TV ou TV Box nova' } else { 'Conectar à TV ou TV Box' })
    foreach ($t in $l) {
        $con = $Sync.TvSerial -and ("$($Sync.TvSerial)" -replace ':5555$', '') -eq "$($t.Ip)"
        [void]$wpTvSalvos.Children.Add((New-CartaoSalvo @{ Nome = $(if ($t.Apelido) { $t.Apelido } else { $t.Nome }); Linha = "$($t.Ip)"; Uso = (Format-Uso "$($t.Uso)"); Conectado = [bool]$con; Ocupado = ($script:TvOcupada -eq "$($t.Ip)"); Icone = 0xE7F4; Gen = 'a'; Dado = $t
            Clique = { param($t, $con) if ($con) { Invoke-Clique $btnTvDesconectar } else { $txtTvIp.Text = "$($t.Ip)"; Invoke-Clique $btnTvConnect } }
            Renomear = { param($t) $n = Ask-Texto 'Nome para esta TV (só aparece no ROdin):' 'Renomear TV' $(if ($t.Apelido) { $t.Apelido } else { $t.Nome }); if ($n) { $t | Add-Member -NotePropertyName Apelido -NotePropertyValue "$n".Trim() -Force; Save-Cfg; Show-TvUsadas } }
            Esquecer = { param($t) $script:Cfg.TvsUsadas = @(@($script:Cfg.TvsUsadas) | Where-Object { $_ -and "$($_.Ip)" -ne "$($t.Ip)" }); if (("$($script:Cfg.TvIp)" -replace ':5555$', '') -eq "$($t.Ip)") { $script:Cfg.TvIp = '' }; Save-Cfg; Show-TvUsadas; Log "TV esquecida: $($t.Nome)." } }))
    }
}
function Add-TvUsada([string]$ip, [string]$nome) {
    $ip = $ip -replace ':5555$', ''; $todas = @(@($script:Cfg.TvsUsadas) | Where-Object { $_ }); $a = @($todas | Where-Object { "$($_.Ip)" -eq $ip })[0]
    $novo = [pscustomobject]@{ Ip = $ip; Nome = $(if ($nome) { $nome } elseif ($a) { "$($a.Nome)" } else { $ip }); Apelido = "$(if ($a) { $a.Apelido })"; Uso = $(if ($nome) { Get-Date -Format 's' } elseif ($a) { "$($a.Uso)" } else { '' }) }
    $script:Cfg.TvsUsadas = @(@($novo) + @($todas | Where-Object { "$($_.Ip)" -ne $ip }) | Select-Object -First 6); Save-Cfg; Show-TvUsadas
}
$btnTvProcurar.Add_Click({
    $btnTvProcurar.IsEnabled = $false; $btnTvProcurar.Content = 'Procurando...'
    Start-Task 'Procurar TVs na rede' {
        $ips = @(Get-NetIPAddress -AddressFamily IPv4 -EA SilentlyContinue | Where-Object { $_.PrefixOrigin -in 'Dhcp', 'Manual' -and $_.IPAddress -notmatch '^(127|169\.254)\.' } | ForEach-Object { $_.IPAddress })
        $achou = @()
        foreach ($me in $ips) { $base = ($me -split '\.')[0..2] -join '.'
            for ($ini = 1; $ini -le 254; $ini += 64) { $tentativas = @()
                foreach ($n in $ini..([math]::Min(254, $ini + 63))) { $c = New-Object Net.Sockets.TcpClient; $tentativas += @{ C = $c; T = $c.ConnectAsync("$base.$n", 5555); Ip = "$base.$n" } }
                Start-Sleep -Milliseconds 400
                foreach ($x in $tentativas) { try { if ($x.T.IsCompleted -and -not $x.T.IsFaulted -and $x.C.Connected) { $achou += $x.Ip } } catch {}; try { $x.C.Close() } catch {} } } }
        Send 'TvAchadas' @($achou | Select-Object -Unique)
    }
})
$Handlers['TvAchadas'] = { param($v)
    $btnTvProcurar.IsEnabled = $true; $btnTvProcurar.Content = 'Procurar TVs na rede'
    $l = @($v | Where-Object { $_ }); if (-not $l.Count) { Show-Aviso 'Nenhuma TV ou TV Box com depuração ligada foi encontrada na rede. Confira se o aparelho está ligado, na mesma rede e com a Depuração de rede (ou ADB) ativada.'; return }
    $txtTvIp.Text = $l[0]; Log "TV(s) encontrada(s): $($l -join ', ')"
    if ($l.Count -eq 1) { $btnTvConnect.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } else { foreach ($i in $l) { Add-TvUsada $i '' } }
}
foreach ($b in @($gRemote.Children) + @($wpRemote.Children)) { if ($b -is [Windows.Controls.Button]) { $b.Add_Click({ TvKey $this.Tag; [void]$bdRemote.Focus() }) } }
$btnRcSend.Add_Click({ $t = ($txtRcText.Text -replace "['""\\`]", '') -replace ' ', '%s'; if ($t) { TvAdb "shell input text '$t'"; $txtRcText.Text = '' } })
$txtRcText.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { $btnRcSend.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } })
$bdRemote.Add_MouseDown({ [void]$bdRemote.Focus() })
$bdRemote.Add_GotKeyboardFocus({ $bdRemote.BorderBrush = Brush '#4F8CFF' })
$bdRemote.Add_LostKeyboardFocus({ $bdRemote.BorderBrush = Brush '#17FFFFFF' })
$bdRemote.Add_PreviewKeyDown({
    param($s, $e)
    $map = @{ Up = 19; Down = 20; Left = 21; Right = 22; Return = 23; Back = 4; Escape = 4; Home = 3; Space = 85; Add = 24; OemPlus = 24; Subtract = 25; OemMinus = 25 }
    $k = "$($e.Key)"; if ($map.ContainsKey($k)) { TvKey $map[$k]; $e.Handled = $true }
})

# ================================================================= ODIN MOBILE: ARQUIVOS E BACKUP DE APPS
$jobMfList = {
    $p = $Arg
    $o = A shell "ls -la '$p'"
    $rows = @()
    foreach ($ln in ($o -split "`r?`n")) {
        if ($ln -match '^([dl\-])\S*\s+\d+\s+\S+\s+\S+\s+(\d+)\s+(\d{4}-\d{2}-\d{2} \d{2}:\d{2})\s+(.+)$') {
            $n = $matches[4] -replace ' -> .*$', ''; if ($n -eq '.' -or $n -eq '..') { continue }
            $dir = $matches[1] -ne '-'
            $rows += [pscustomobject]@{ Ic = $(if ($dir) { '📁' } else { '📄' }); Nome = $n; Pasta = $dir; Bytes = [double]$matches[2]; Tamanho = $(if ($dir) { '' } else { Fmt ([double]$matches[2]) }); Data = $matches[3] }
        }
    }
    Send 'MfList' @{ Path = $p; Rows = @($rows | Sort-Object @{ Expression = 'Pasta'; Descending = $true }, Nome) }
}
function Mf-Path { $p = $txtMfPath.Text.Trim(); if (-not $p.EndsWith('/')) { $p += '/' }; $p }
function Mf-Load { if (Need-Device) { Start-Task 'Listar arquivos do celular' $jobMfList (Mf-Path) } }
$btnMfLoad.Add_Click({ Mf-Load })
$txtMfPath.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Mf-Load } })
$btnMfUp.Add_Click({ $p = (Mf-Path).TrimEnd('/'); $i = $p.LastIndexOf('/'); if ($i -gt 0) { $txtMfPath.Text = $p.Substring(0, $i + 1); Mf-Load } })
$lvMf.Add_MouseDoubleClick({ $i = $lvMf.SelectedItem; if ($i -and $i.Pasta) { $txtMfPath.Text = (Mf-Path) + $i.Nome + '/'; Mf-Load } })
$btnMfPull.Add_Click({
    if (-not (Need-Device)) { return }
    $sel = @($lvMf.SelectedItems); if (-not $sel.Count) { Log 'Selecione arquivos ou pastas.'; return }
    $dest = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads\Odin-Celular'
    Start-Task 'Copiar do celular' { New-Item -ItemType Directory -Path $Arg.Dest -Force | Out-Null; foreach ($n in $Arg.Items) { Log ("  {0}: {1}" -f $n, ((A pull ($Arg.Path + $n) $Arg.Dest) -split "`n" | Select-Object -Last 1).Trim()) }; Start-Process explorer.exe $Arg.Dest } @{ Path = (Mf-Path); Items = @($sel | ForEach-Object { $_.Nome }); Dest = $dest }
})
function Mf-Push($files) {
    if (-not (Need-Device)) { return }
    Start-Task 'Enviar para o celular' { foreach ($f in $Arg.Files) { Log ("  {0}: {1}" -f (Split-Path $f -Leaf), ((A push $f $Arg.Path) -split "`n" | Select-Object -Last 1).Trim()) }; Send 'MfRefresh' $null } @{ Files = @($files); Path = (Mf-Path) }
}
$btnMfPush.Add_Click({ $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Multiselect = $true; if ($d.ShowDialog()) { Mf-Push $d.FileNames } })
$btnApkBackup.Add_Click({
    if (-not (Need-Device)) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Onde salvar o backup dos apps'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $dest = Join-Path $dlg.SelectedPath ("ROdin-Apps-{0:yyyyMMdd}" -f (Get-Date))
    Start-Task 'Backup dos apps (APK)' {
        $pk = @((A shell 'pm list packages -3') -split "`r?`n" | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() })
        $i = 0
        foreach ($p in $pk) {
            $i++; $paths = @((A shell "pm path $p") -split "`r?`n" | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() })
            $dir = Join-Path $Arg $p; New-Item -ItemType Directory -Path $dir -Force | Out-Null
            foreach ($ap in $paths) { A pull $ap (Join-Path $dir (Split-Path $ap -Leaf)) | Out-Null }
            Log ("  [{0}/{1}] {2}" -f $i, $pk.Count, $p)
        }
        Log "Backup de $($pk.Count) app(s) salvo em $Arg"; Start-Process explorer.exe $Arg
    } $dest
})
$btnApkRestore.Add_Click({
    if (-not (Need-Device)) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Escolha a pasta ROdin-Apps-...'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    Start-Task 'Restaurar apps (APK)' {
        foreach ($d in Get-ChildItem $Arg -Directory) {
            $apks = @(Get-ChildItem $d.FullName -Filter *.apk | ForEach-Object { $_.FullName }); if (-not $apks.Count) { continue }
            $r = if ($apks.Count -eq 1) { A install -r --user 0 $apks[0] } else { $a = @('install-multiple', '-r', '--user', '0') + $apks; A @a }
            Log ("  {0}: {1}" -f $d.Name, (($r -split "`n" | Where-Object { $_.Trim() } | Select-Object -Last 1)).Trim())
        }
        Log 'Restauração concluída.'
    } $dlg.SelectedPath
})

# fim: ControleTv

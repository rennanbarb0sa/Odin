# ROdin - Rede e drivers.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= REDE E DRIVERS
$btnTesteRede.Add_Click({
    $tRedeRes.Text = 'Testando...'
    Start-Task 'Teste de rede' {
        function P($h) { $p = New-Object Net.NetworkInformation.Ping; $ok = 0; $ts = @()
            1..6 | ForEach-Object { try { $r = $p.Send($h, 1500); if ($r.Status -eq 'Success') { $ok++; $ts += $r.RoundtripTime } } catch {} }
            $j = 0; if ($ts.Count -gt 1) { $j = [math]::Round((($ts | Select-Object -Skip 1 | ForEach-Object -Begin { $i = 0 } -Process { [math]::Abs($_ - $ts[$i]); $i++ }) | Measure-Object -Average).Average) }
            @{ Ok = $ok; Ms = $(if ($ok) { [math]::Round(($ts | Measure-Object -Average).Average) } else { $null }); Perda = [math]::Round(100 * (6 - $ok) / 6); Jitter = $j } }
        $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -EA SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1).NextHop
        $out = New-Object System.Text.StringBuilder
        if (-not $gw) { Send 'Rede' 'Sem rota de rede: o PC não está conectado (cabo solto ou Wi-Fi desligado).'; return }
        $r1 = P $gw; $r2 = P '1.1.1.1'; $r3 = P '8.8.8.8'
        $dns = $true; try { [void][Net.Dns]::GetHostAddresses('www.google.com') } catch { $dns = $false }
        [void]$out.AppendLine(("Roteador ({0,-15}) ping {1,4} ms  perda {2,3}%  jitter {3} ms" -f $gw, $r1.Ms, $r1.Perda, $r1.Jitter))
        [void]$out.AppendLine(("Internet (1.1.1.1)        ping {0,4} ms  perda {1,3}%  jitter {2} ms" -f $r2.Ms, $r2.Perda, $r2.Jitter))
        [void]$out.AppendLine(("Internet (8.8.8.8)        ping {0,4} ms  perda {1,3}%  jitter {2} ms" -f $r3.Ms, $r3.Perda, $r3.Jitter))
        [void]$out.AppendLine(("DNS (google.com)          {0}" -f $(if ($dns) { 'OK' } else { 'FALHOU' })))
        [void]$out.AppendLine('')
        $diag = if ($r1.Ok -eq 0) { 'DIAGNÓSTICO: o PC não alcança o roteador. Problema no cabo/Wi-Fi ou no roteador. Reinicie o roteador e confira o cabo.' }
                elseif ($r2.Ok -eq 0 -and $r3.Ok -eq 0) { 'DIAGNÓSTICO: o roteador responde mas não há internet. O problema é no provedor (ou modem). Ligue para a operadora.' }
                elseif (-not $dns) { 'DIAGNÓSTICO: internet funciona mas o DNS falhou. Use o botão "DNS Cloudflare".' }
                elseif ($r1.Ms -gt 20 -or $r1.Perda -gt 0) { 'DIAGNÓSTICO: conexão até o roteador está instável (Wi-Fi fraco/interferência). Para jogar, use cabo ou 5 GHz.' }
                elseif ($r2.Perda -gt 0 -or $r2.Jitter -gt 15) { 'DIAGNÓSTICO: perda de pacotes/oscilação depois do roteador: instabilidade no provedor.' }
                else { 'DIAGNÓSTICO: tudo OK! Conexão estável para jogar.' }
        [void]$out.Append($diag)
        $st = { param($r) if (-not $r.Ok) { 'erro' } elseif ($r.Perda -gt 0 -or $r.Jitter -gt 15) { 'aviso' } else { 'ok' } }
        Send 'RedeCaminho' @(@{ N = 'Seu PC'; S = 'ok'; D = '' }, @{ N = 'Roteador'; S = (& $st $r1); D = "$($r1.Ms) ms" }, @{ N = 'Provedor'; S = $(if (-not $r1.Ok) { 'erro' } else { & $st $r2 }); D = "$($r2.Ms) ms" }, @{ N = 'Internet'; S = $(if (-not $dns) { 'aviso' } elseif ($r2.Ok -or $r3.Ok) { 'ok' } else { 'erro' }); D = $(if ($dns) { 'DNS ok' } else { 'DNS falhou' }) })
        try { $w = (& netsh wlan show interfaces) -join "`n"
            if ($w -match '(?m)^\s*(SSID)\s*:\s*(.+)$') { $ssid = $matches[2].Trim()
                $sig = if ($w -match '(?m)^\s*(Sinal|Signal)\s*:\s*(\d+)') { [int]$matches[2] } else { $null }
                $can = if ($w -match '(?m)^\s*(Canal|Channel)\s*:\s*(\d+)') { [int]$matches[2] } else { $null }
                $band = if ($w -match '(?m)^\s*(Banda|Band)\s*:\s*(.+)$') { $matches[2].Trim() } elseif ($can) { if ($can -gt 14) { '5 GHz' } else { '2,4 GHz' } } else { '' }
                $dica = if ($sig -and $sig -lt 60) { ' · Sinal fraco: aproxime do roteador ou use cabo.' } elseif ($band -match '2[,.]4') { ' · Para jogar, prefira a rede 5 GHz ou cabo.' } else { '' }
                Send 'Wifi' "Wi-Fi: $ssid · sinal $sig% · canal $can · $band$dica" } else { Send 'Wifi' 'Conectado por cabo (melhor para jogar).' } } catch {}
        Send 'Rede' $out.ToString()
    }
})
$Handlers['RedeCaminho'] = { param($v)
    $wpRedeCaminho.Children.Clear(); $i = 0
    foreach ($n in @($v)) {
        if ($i++) { $s = New-Object Windows.Controls.TextBlock; $s.Text = '  →  '; $s.VerticalAlignment = 'Center'; $s.Foreground = Brush '#9A9AA5'; [void]$wpRedeCaminho.Children.Add($s) }
        $cor = switch ($n.S) { 'ok' { '#86EFAC' } 'aviso' { '#F5B83D' } default { '#FF99A4' } }
        $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 10; $bd.Padding = '12,6'; $bd.Background = Brush '#26262B'; $bd.BorderBrush = Brush $cor; $bd.BorderThickness = 1.5
        $tb = New-Object Windows.Controls.TextBlock; $r1 = New-Object Windows.Documents.Run("$($n.N)"); $r1.FontWeight = 'SemiBold'; [void]$tb.Inlines.Add($r1)
        if ($n.D) { $r2 = New-Object Windows.Documents.Run("  $($n.D)"); $r2.Foreground = Brush $cor; $r2.FontSize = 12; [void]$tb.Inlines.Add($r2) }
        $bd.Child = $tb; [void]$wpRedeCaminho.Children.Add($bd) }
}
$Handlers['Wifi'] = { param($v) $tWifi.Text = "$v" }
$btnDnsTeste.Add_Click({
    $spDnsRes.Children.Clear(); $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Testando 5 servidores...'; $t.Foreground = Brush '#9A9AA5'; [void]$spDnsRes.Children.Add($t)
    Start-Task 'Teste de DNS' {
        $atual = @(Get-DnsClientServerAddress -AddressFamily IPv4 -EA SilentlyContinue | Where-Object { $_.ServerAddresses } | ForEach-Object { $_.ServerAddresses } | Select-Object -First 1)
        $srv = @(@('Atual (provedor)', "$($atual[0])"), @('Cloudflare', '1.1.1.1'), @('Google', '8.8.8.8'), @('Quad9', '9.9.9.9'), @('OpenDNS', '208.67.222.222'))
        $nomes = @('google.com', 'youtube.com', 'microsoft.com', 'steampowered.com', 'callofduty.com', 'riotgames.com')
        $res = foreach ($s in $srv) { if (-not $s[1]) { continue }; $ms = @()
            foreach ($n in $nomes) { $sw = [Diagnostics.Stopwatch]::StartNew(); try { $null = Resolve-DnsName -Name $n -Server $s[1] -DnsOnly -NoHostsFile -QuickTimeout -EA Stop; $ms += $sw.Elapsed.TotalMilliseconds } catch {} }
            [pscustomobject]@{ N = $s[0]; Ip = $s[1]; Ms = $(if ($ms.Count) { [math]::Round(($ms | Measure-Object -Average).Average) } else { 9999 }); Ok = $ms.Count } }
        Send 'DnsTeste' @($res | Sort-Object Ms)
    }
})
$Handlers['DnsTeste'] = { param($v)
    $spDnsRes.Children.Clear(); $max = [double](@($v | Where-Object { $_.Ms -lt 9999 } | ForEach-Object { $_.Ms }) | Measure-Object -Maximum).Maximum; if (-not $max) { $max = 1 }; $pri = $true
    foreach ($d in @($v)) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,6'
        if ($pri -and $d.N -notmatch '^Atual' -and $d.Ms -lt 9999) { $b = New-Object Windows.Controls.Button; $b.Content = 'Usar este'; $b.Tag = $d; $b.Margin = '8,0,0,0'; [Windows.Controls.DockPanel]::SetDock($b, 'Right')
            $b.Add_Click({ param($s) $x = $s.Tag; $sec = @{ '1.1.1.1' = '1.0.0.1'; '8.8.8.8' = '8.8.4.4'; '9.9.9.9' = '149.112.112.112'; '208.67.222.222' = '208.67.220.220' }[$x.Ip]
                Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ServerAddresses @($x.Ip, $sec) }; ipconfig /flushdns | Out-Null
                Add-Mudanca 'Rede' 'DNS' 'automático' "$($x.N) $($x.Ip)" 'dns' $null; Log "DNS $($x.N) aplicado." }); [void]$dp.Children.Add($b) }
        $nm = New-Object Windows.Controls.TextBlock; $nm.Text = "$($d.N)"; $nm.Width = 140; $nm.VerticalAlignment = 'Center'; if ($pri) { $nm.FontWeight = 'SemiBold' }; [Windows.Controls.DockPanel]::SetDock($nm, 'Left'); [void]$dp.Children.Add($nm)
        $ms = New-Object Windows.Controls.TextBlock; $ms.Text = $(if ($d.Ms -lt 9999) { "$($d.Ms) ms" } else { 'não respondeu' }); $ms.Width = 100; $ms.VerticalAlignment = 'Center'; $ms.TextAlignment = 'Right'; [Windows.Controls.DockPanel]::SetDock($ms, 'Right'); [void]$dp.Children.Add($ms)
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 8; $pb.Maximum = 100; $pb.Value = $(if ($d.Ms -lt 9999) { 100 * $d.Ms / $max } else { 0 }); $pb.VerticalAlignment = 'Center'; if (-not $pri) { $pb.Opacity = 0.55 }; [void]$dp.Children.Add($pb)
        [void]$spDnsRes.Children.Add($dp); if ($d.Ms -lt 9999) { $pri = $false } }
}
$btnResetRede.Add_Click({ if (Confirm 'Reparar a rede? Vai resetar winsock/TCP-IP e limpar o DNS. Reinicie o PC depois.') { Start-Console 'Reparar rede' 'netsh winsock reset; netsh int ip reset; ipconfig /release; ipconfig /renew; ipconfig /flushdns; Write-Host "Reinicie o PC para concluir."' } })
$btnDnsCf.Add_Click({
    Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ServerAddresses ('1.1.1.1', '1.0.0.1'); Log "DNS Cloudflare aplicado em $($_.Name)" }
    ipconfig /flushdns | Out-Null
    Add-Mudanca 'Rede' 'DNS' 'automático' 'Cloudflare 1.1.1.1' 'dns' $null
})
$btnDnsAuto.Add_Click({ Get-NetAdapter -Physical | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses; Log "DNS automático em $($_.Name)" } })
$btnDrvScan.Add_Click({
    Start-Task 'Procurar problemas de driver' {
        $codes = @{ 1 = 'Não configurado'; 10 = 'Não consegue iniciar'; 18 = 'Reinstalar driver'; 22 = 'Desativado'; 28 = 'Sem driver instalado'; 31 = 'Driver com falha'; 43 = 'Dispositivo reportou erro'; 45 = 'Desconectado' }
        $l = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne 45 } | ForEach-Object {
            [pscustomobject]@{ Nome = $(if ($_.Name) { $_.Name } else { $_.DeviceID }); Classe = $_.PNPClass; Problema = ("{0} (código {1})" -f $codes[[int]$_.ConfigManagerErrorCode], $_.ConfigManagerErrorCode) } })
        Log ("{0} dispositivo(s) com problema." -f $l.Count)
        Send 'Drivers' $l
    }
})
# ================================================================= DRIVERS (página própria)
$script:DrvItens = New-Object System.Collections.ArrayList
$script:DrvFiltro = 'todos'
$script:DrvInstalando = $false
$DrvClasse = @{
    'NET' = @('E701', '#0EA5E9', 'Rede'); 'DISPLAY' = @('E7F4', '#22C55E', 'Vídeo'); 'MEDIA' = @('E767', '#FF99A4', 'Som'); 'AUDIOENDPOINT' = @('E767', '#FF99A4', 'Som')
    'BLUETOOTH' = @('E702', '#3B82F6', 'Bluetooth'); 'CAMERA' = @('E722', '#F97316', 'Câmera'); 'IMAGE' = @('E722', '#F97316', 'Câmera e scanner'); 'HIDCLASS' = @('E962', '#8B5CF6', 'Mouse, touchpad e teclado')
    'MOUSE' = @('E962', '#8B5CF6', 'Mouse e touchpad'); 'KEYBOARD' = @('E765', '#8B5CF6', 'Teclado'); 'PRINTER' = @('E749', '#14B8A6', 'Impressora'); 'PRINTQUEUE' = @('E749', '#14B8A6', 'Impressora')
    'FIRMWARE' = @('E713', '#EAB308', 'Firmware e BIOS'); 'SYSTEM' = @('E713', '#9A9AA5', 'Sistema'); 'USB' = @('E713', '#9A9AA5', 'USB'); 'SCSIADAPTER' = @('EDA2', '#84CC16', 'Armazenamento'); 'HDC' = @('EDA2', '#84CC16', 'Armazenamento')
}
function Get-DrvVisual([string]$classe) { $v = $DrvClasse[$classe.ToUpper()]; if ($v) { $v } else { @('E9CE', '#9A9AA5', $(if ($classe) { $classe } else { 'Outro dispositivo' })) } }
function Fmt-Mes($d) { if (-not $d) { return '' }; try { ([datetime]$d).ToString('MMM/yyyy', [Globalization.CultureInfo]'pt-BR').ToLower() } catch { '' } }
function Get-DrvSuporteUrl([string]$alvo) {
    $pc = $script:DrvPc
    if (-not $alvo -and $pc -and $pc.Fab -match 'Dell' -and $pc.Serie) { return "https://www.dell.com/support/home/pt-br/product-support/servicetag/$($pc.Serie)/drivers" }
    $q = if ($alvo) { "$alvo driver site oficial" } elseif ($pc) { "$($pc.Fab) $($pc.Nome) drivers site oficial" } else { 'drivers site oficial' }
    'https://www.google.com/search?q=' + [Uri]::EscapeDataString($q)
}
$script:JobDrvScan = {
    $info = @{}
    try { $cs = Get-CimInstance Win32_ComputerSystem; $info.Fab = "$($cs.Manufacturer)".Trim(); $info.Modelo = "$($cs.Model)".Trim(); $info.TipoPC = [int]$cs.PCSystemType } catch {}
    try { $info.Versao = "$((Get-CimInstance Win32_ComputerSystemProduct).Version)".Trim() } catch {}
    try { $b = Get-CimInstance Win32_BIOS; $info.Serie = "$($b.SerialNumber)".Trim(); $info.Bios = "$($b.SMBIOSBIOSVersion)".Trim() } catch {}
    try { $info.Chassi = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes | ForEach-Object { [int]$_ }) } catch {}
    try { $info.Os = ((Get-CimInstance Win32_OperatingSystem).Caption -replace '^Microsoft\s+', '').Trim() } catch {}
    Send 'DrvInfo' $info
    $sig = @(Get-CimInstance Win32_PnPSignedDriver -EA SilentlyContinue | Where-Object { $_.DeviceName })
    $porHw = @{}; foreach ($d in $sig) { if ($d.HardWareID) { $porHw["$($d.HardWareID)".ToUpper()] = $d } }
    $probs = @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -EA SilentlyContinue | ForEach-Object {
        @{ Nome = $(if ($_.Name) { $_.Name } else { 'Dispositivo desconhecido' }); Hw = @($_.HardwareID | ForEach-Object { "$_".ToUpper() }); Classe = "$($_.PNPClass)"; Codigo = [int]$_.ConfigManagerErrorCode } })
    $wu = New-Object System.Collections.ArrayList; $erro = $null
    try {
        $ses = New-Object -ComObject Microsoft.Update.Session; $ses.ClientApplicationID = 'ROdin'
        $sr = $ses.CreateUpdateSearcher(); $sr.ServerSelection = 2; $sr.Online = $true
        $res = $sr.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
        foreach ($u in $res.Updates) {
            $hw = "$($u.DriverHardwareID)".ToUpper(); $at = if ($hw) { $porHw[$hw] } else { $null }
            [void]$wu.Add(@{ Id = $u.Identity.UpdateID; Titulo = "$($u.Title)"; Modelo = "$($u.DriverModel)"; Fab = "$($u.DriverManufacturer)"; Classe = "$($u.DriverClass)"
                DataNova = $u.DriverVerDate; Tam = [double]$u.MaxDownloadSize; Hw = $hw
                AtualVer = $(if ($at) { "$($at.DriverVersion)" } else { $null }); AtualData = $(if ($at) { $at.DriverDate } else { $null }); AtualNome = $(if ($at) { "$($at.DeviceName)" } else { $null }) })
        }
    } catch { $erro = $_.Exception.Message }
    $imp = @(Get-CimInstance Win32_Printer -EA SilentlyContinue | Where-Object { $_.Name -notmatch 'Microsoft|OneNote|PDF|Fax|XPS|AnyDesk|Send To' } | ForEach-Object {
        @{ Nome = "$($_.Name)"; Driver = "$($_.DriverName)"; Rede = ("$($_.PortName)" -match 'WSD|IP_|TCP|\.') } })
    Send 'DrvLista' @{ WU = @($wu); Probs = @($probs); Imp = @($imp); Total = $sig.Count; Erro = $erro }
}
$script:JobDrvInstalar = {
    $rp = $true; try { Checkpoint-Computer -Description 'ROdin - antes dos drivers' -RestorePointType MODIFY_SETTINGS -EA Stop -WarningAction SilentlyContinue } catch { $rp = $false }
    Send 'DrvRestore' @{ Ok = $rp }
    $ses = New-Object -ComObject Microsoft.Update.Session; $ses.ClientApplicationID = 'ROdin'
    $sr = $ses.CreateUpdateSearcher(); $sr.ServerSelection = 2
    $alvo = @{}
    try { foreach ($u in ($sr.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")).Updates) { if ($Arg.Ids -contains $u.Identity.UpdateID) { $alvo[$u.Identity.UpdateID] = $u } } } catch {}
    $reboot = $false; $ok = 0; $falhas = 0; $n = 0
    foreach ($id in $Arg.Ids) {
        $n++
        if ($Sync.DrvCancel) { Send 'DrvProg' @{ Id = $id; Estado = 'Cancelado'; Fim = $true; Ok = $false; N = $n }; continue }
        $u = $alvo[$id]
        if (-not $u) { $falhas++; Send 'DrvProg' @{ Id = $id; Estado = 'Não está mais disponível no Windows Update'; Fim = $true; Ok = $false; N = $n }; continue }
        try {
            if (-not $u.EulaAccepted) { $u.AcceptEula() }
            $col = New-Object -ComObject Microsoft.Update.UpdateColl; [void]$col.Add($u)
            Send 'DrvProg' @{ Id = $id; Estado = 'Baixando...'; Ind = $true; N = $n }
            $dl = $ses.CreateUpdateDownloader(); $dl.Updates = $col; $r1 = $dl.Download()
            if ($r1.ResultCode -ne 2 -and $r1.ResultCode -ne 3) { throw "o download falhou (código $($r1.ResultCode))" }
            Send 'DrvProg' @{ Id = $id; Estado = 'Instalando... a tela ou a rede podem piscar'; Ind = $true; N = $n }
            $ins = $ses.CreateUpdateInstaller(); $ins.Updates = $col; $r2 = $ins.Install()
            if ($r2.ResultCode -ne 2 -and $r2.ResultCode -ne 3) { throw "a instalação falhou (código $($r2.ResultCode))" }
            $ok++; $rb = [bool]$r2.RebootRequired; if ($rb) { $reboot = $true }
            Send 'DrvProg' @{ Id = $id; Estado = $(if ($rb) { 'Pronto · reinicie para concluir' } else { 'Pronto' }); Fim = $true; Ok = $true; Reboot = $rb; N = $n }
        } catch { $falhas++; Send 'DrvProg' @{ Id = $id; Estado = "Erro: $($_.Exception.Message)"; Fim = $true; Ok = $false; N = $n } }
    }
    Send 'DrvFim' @{ Ok = $ok; Falhas = $falhas; Reboot = $reboot }
}
function Start-DrvScan {
    if ($script:DrvInstalando) { return }
    $script:DrvScanned = $true; $script:DrvItens.Clear(); $spDrvBlocos.Children.Clear(); $bdDrvEmDia.Visibility = 'Collapsed'; $bdDrvBar.Visibility = 'Collapsed'
    $wpDrvFiltros.Children.Clear(); $tDrvStatus.Text = 'Procurando drivers no Windows Update... pode levar até um minuto.'
    Start-Task 'Procurar drivers' $script:JobDrvScan
}
function Update-DrvVerificado {
    if (-not $script:DrvQuando) { $tDrvVerificado.Text = ''; return }
    $m = [int]((Get-Date) - $script:DrvQuando).TotalMinutes
    $tDrvVerificado.Text = if ($m -lt 1) { 'verificado agora' } elseif ($m -lt 60) { "verificado há $m min" } else { 'verificado há {0:N0} h' -f ($m / 60) }
}
function New-DrvFiltro([string]$chave, [string]$num, [string]$txt, [string]$g, [string]$cor, [bool]$clicavel) {
    $on = $clicavel -and $script:DrvFiltro -eq $chave
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 16; $b.Padding = '14,10'; $b.Margin = '0,0,10,10'; $b.MinWidth = 170; $b.Tag = $chave
    $b.Background = if ($on) { Get-Tinta '#4F8CFF' 0x1A } else { Brush '#26262B' }; $b.BorderBrush = if ($on) { Brush '#4F8CFF' } else { Brush '#2E2E34' }; $b.BorderThickness = if ($on) { 1.5 } else { 1 }
    $dp = New-Object Windows.Controls.DockPanel; $gl = New-Glifo $g $cor 36 17; $gl.Margin = '0,0,12,0'; [void]$dp.Children.Add($gl)
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
    $tn = New-Object Windows.Controls.TextBlock; $tn.Text = $num; $tn.FontSize = 22; $tn.FontWeight = 'Bold'
    $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $txt; $tt.Style = $win.FindResource('Sub'); $tt.FontSize = 12
    [void]$sp.Children.Add($tn); [void]$sp.Children.Add($tt); [void]$dp.Children.Add($sp); $b.Child = $dp
    if ($clicavel) { $b.Cursor = 'Hand'; $b.Add_MouseLeftButtonUp({ param($o) if ($script:DrvFiltro -eq $o.Tag) { $script:DrvFiltro = 'todos' } else { $script:DrvFiltro = $o.Tag }; Show-DrvLista }) }
    $b
}
function New-DrvChip([string]$t, [string]$cor) {
    $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 8; $ch.Padding = '8,2'; $ch.Margin = '0,0,6,4'; $ch.Background = Get-Tinta $cor 0x26; $ch.VerticalAlignment = 'Center'
    $ct = New-Object Windows.Controls.TextBlock; $ct.Text = $t; $ct.FontSize = 11; $ct.FontWeight = 'SemiBold'; $ct.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString($cor); $ch.Child = $ct; $ch
}
function New-DrvRow($it) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0'
    foreach ($w in @(30, 48, -1, 220, 250, 100)) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = if ($w -lt 0) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::new($w) }; [void]$g.ColumnDefinitions.Add($c) }
    $bd = New-Object Windows.Controls.Border; $bd.BorderBrush = Brush '#2E2E34'; $bd.BorderThickness = '0,1,0,0'; $bd.Padding = '16,10'; $bd.Child = $g
    if ($it.Tipo -ne 'site') {
        $cb = New-Object Windows.Controls.CheckBox; $cb.IsChecked = $it.Sel; $cb.Tag = $it; $cb.VerticalAlignment = 'Center'; $cb.IsEnabled = -not $script:DrvInstalando -and -not $it.Feito
        $cb.Add_Click({ param($s) $s.Tag.Sel = [bool]$s.IsChecked; Update-DrvBar }); [void]$g.Children.Add($cb)
    }
    $v = Get-DrvVisual $it.Classe
    $gl = New-Glifo $v[0] $v[1] 36 17; [Windows.Controls.Grid]::SetColumn($gl, 1); [void]$g.Children.Add($gl)
    $sn = New-Object Windows.Controls.StackPanel; $sn.VerticalAlignment = 'Center'; $sn.Margin = '0,0,12,0'; [Windows.Controls.Grid]::SetColumn($sn, 2)
    $tn = New-Object Windows.Controls.TextBlock; $tn.Text = $it.Nome; $tn.FontWeight = 'SemiBold'; $tn.TextTrimming = 'CharacterEllipsis'; $tn.ToolTip = $it.Titulo
    $tc = New-Object Windows.Controls.TextBlock; $tc.Text = $it.Cat; $tc.Style = $win.FindResource('Sub'); $tc.FontSize = 12; $tc.TextTrimming = 'CharacterEllipsis'
    [void]$sn.Children.Add($tn); [void]$sn.Children.Add($tc); [void]$g.Children.Add($sn)
    if ($it.Tipo -eq 'site') {
        $ti = New-Object Windows.Controls.TextBlock; $ti.Text = $it.Info; $ti.Style = $win.FindResource('Sub'); $ti.FontSize = 13; $ti.TextWrapping = 'Wrap'; $ti.VerticalAlignment = 'Center'
        [Windows.Controls.Grid]::SetColumn($ti, 3); [Windows.Controls.Grid]::SetColumnSpan($ti, 2); [void]$g.Children.Add($ti)
        $bt = New-Object Windows.Controls.Button; $bt.Style = $win.FindResource('Ghost'); $bt.Margin = '0'; $bt.Content = $it.Botao; $bt.Tag = $it.Url; $bt.HorizontalAlignment = 'Right'
        $bt.Add_Click({ param($s) try { Start-Process $s.Tag } catch {} }); [Windows.Controls.Grid]::SetColumn($bt, 5); [void]$g.Children.Add($bt)
        return $bd
    }
    # datas (vira barra de progresso durante a instalação)
    $sd = New-Object Windows.Controls.StackPanel; $sd.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($sd, 3); [Windows.Controls.Grid]::SetColumnSpan($sd, 1)
    $td = New-Object Windows.Controls.TextBlock; $td.FontSize = 13; $td.ToolTip = "Versão: $(if ($it.VerDe) { $it.VerDe } else { 'nenhuma' }) → $($it.VerPara)"
    $r1 = New-Object Windows.Documents.Run($(if ($it.De) { $it.De } else { 'sem driver' })); $r1.Foreground = if ($it.De) { Brush '#B9B9C2' } else { Brush '#FF99A4' }
    [void]$td.Inlines.Add($r1); [void]$td.Inlines.Add((New-Object Windows.Documents.Run('  →  '))); $r2 = New-Object Windows.Documents.Run($it.Para); $r2.FontWeight = 'SemiBold'; [void]$td.Inlines.Add($r2)
    $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 5; $pb.Visibility = 'Collapsed'; $pb.Margin = '0,0,12,4'
    $te = New-Object Windows.Controls.TextBlock; $te.FontSize = 12; $te.Visibility = 'Collapsed'; $te.TextWrapping = 'Wrap'; $te.Margin = '0,0,12,0'
    [void]$sd.Children.Add($pb); [void]$sd.Children.Add($te); [void]$sd.Children.Add($td); [void]$g.Children.Add($sd)
    $wc = New-Object Windows.Controls.WrapPanel; $wc.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($wc, 4)
    $cTag = @{ 'Recomendado' = '#6CCB5F'; 'Opcional' = '#9A9AA5'; 'Cuidado' = '#F5B83D' }[$it.Tag]
    $chT = New-DrvChip $it.Tag $cTag; if ($it.Tag -eq 'Cuidado') { $chT.ToolTip = 'Atualização de firmware ou BIOS. Num notebook, deixe o carregador ligado e não desligue durante a instalação.' }
    [void]$wc.Children.Add($chT); [void]$wc.Children.Add((New-DrvChip 'Windows Update' '#60CDFF'))
    if ($it.Fab) { [void]$wc.Children.Add((New-DrvChip $it.Fab '#9A9AA5')) }
    [void]$g.Children.Add($wc)
    $tz = New-Object Windows.Controls.TextBlock; $tz.Text = $(if ($it.Tam) { Fmt $it.Tam } else { '' }); $tz.Foreground = Brush '#9A9AA5'; $tz.FontSize = 12; $tz.HorizontalAlignment = 'Right'; $tz.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($tz, 5); [void]$g.Children.Add($tz)
    $it.Ui = @{ Bar = $pb; Estado = $te; Datas = $td }
    if ($it.Estado) { $pb.Visibility = 'Visible'; $te.Visibility = 'Visible'; $td.Visibility = 'Collapsed'; $te.Text = $it.Estado; if ($it.Feito) { $pb.Value = 100; $pb.Foreground = if ($it.Ok) { Brush '#6CCB5F' } else { Brush '#FF99A4' } } }
    $bd
}
function New-DrvBloco([string]$tit, [string]$sub, [string]$cor, $itens, [string]$acaoTxt, [scriptblock]$acao) {
    $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.Padding = '0,0,0,4'
    $sp = New-Object Windows.Controls.StackPanel
    $hd = New-Object Windows.Controls.DockPanel; $hd.Margin = '16,14,16,10'
    if ($acaoTxt) { $lk = New-Object Windows.Controls.Button; $lk.Style = $win.FindResource('IconBtn'); $lk.FontFamily = $win.FontFamily; $lk.FontSize = 13; $lk.Foreground = Brush '#4F8CFF'; $lk.Content = $acaoTxt; $lk.Add_Click($acao); [Windows.Controls.DockPanel]::SetDock($lk, 'Right'); [void]$hd.Children.Add($lk) }
    $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 8; $dot.Height = 8; $dot.Fill = (New-Object Windows.Media.BrushConverter).ConvertFromString($cor); $dot.Margin = '0,0,10,0'; $dot.VerticalAlignment = 'Center'; [void]$hd.Children.Add($dot)
    $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $tit; $tt.FontSize = 16; $tt.FontWeight = 'SemiBold'; $tt.VerticalAlignment = 'Center'; [void]$hd.Children.Add($tt)
    $ts = New-Object Windows.Controls.TextBlock; $ts.Text = '   ' + $sub; $ts.Style = $win.FindResource('Sub'); $ts.FontSize = 12; $ts.VerticalAlignment = 'Center'; [void]$hd.Children.Add($ts)
    [void]$sp.Children.Add($hd)
    foreach ($it in $itens) { [void]$sp.Children.Add((New-DrvRow $it)) }
    $card.Child = $sp; $card
}
function Show-DrvLista {
    $todos = @($script:DrvItens)
    $f = switch ($script:DrvFiltro) {
        'sem' { @($todos | Where-Object { -not $_.De -and $_.Tipo -ne 'site' -or ($_.Tipo -eq 'site' -and -not $_.Impressora) }) }
        'upd' { @($todos | Where-Object { $_.De -and $_.Tipo -ne 'site' }) }
        'imp' { @($todos | Where-Object { $_.Impressora }) }
        default { $todos }
    }
    $nSem = @($todos | Where-Object { (-not $_.De -and $_.Tipo -ne 'site') -or ($_.Tipo -eq 'site' -and -not $_.Impressora) }).Count
    $nUpd = @($todos | Where-Object { $_.De -and $_.Tipo -ne 'site' }).Count
    $nImp = @($todos | Where-Object { $_.Impressora }).Count
    $wpDrvFiltros.Children.Clear()
    [void]$wpDrvFiltros.Children.Add((New-DrvFiltro 'todos' "$($todos.Count)" 'encontrados' 'E8FD' '#60CDFF' $true))
    [void]$wpDrvFiltros.Children.Add((New-DrvFiltro 'sem' "$nSem" 'sem driver' 'E9CE' '#FF99A4' $true))
    [void]$wpDrvFiltros.Children.Add((New-DrvFiltro 'upd' "$nUpd" 'com atualização' 'E72C' '#F5B83D' $true))
    [void]$wpDrvFiltros.Children.Add((New-DrvFiltro 'imp' "$nImp" "impressora$(if ($nImp -ne 1) { 's' })" 'E749' '#14B8A6' $true))
    [void]$wpDrvFiltros.Children.Add((New-DrvFiltro 'ok' "$([math]::Max(0, $script:DrvTotal - $nUpd))" 'em dia' 'E73E' '#6CCB5F' $false))
    $spDrvBlocos.Children.Clear()
    $auto = @($f | Where-Object { $_.Tipo -eq 'auto' }); $aten = @($f | Where-Object { $_.Tipo -eq 'atencao' }); $site = @($f | Where-Object { $_.Tipo -eq 'site' })
    if ($auto.Count) { [void]$spDrvBlocos.Children.Add((New-DrvBloco 'Instalar automaticamente' 'o ROdin baixa e instala sozinho' '#60CDFF' $auto 'Desmarcar opcionais' { foreach ($i in $script:DrvItens) { if ($i.Tag -eq 'Opcional' -and -not $i.Feito) { $i.Sel = $false } }; Show-DrvLista })) }
    if ($aten.Count) { [void]$spDrvBlocos.Children.Add((New-DrvBloco 'Precisa de atenção' 'instale só se souber o que está fazendo' '#F5B83D' $aten $null $null)) }
    if ($site.Count) { [void]$spDrvBlocos.Children.Add((New-DrvBloco 'Baixar no site do fabricante' 'sem download automático: o ROdin abre a página certa' '#9A9AA5' $site $null $null)) }
    $bdDrvEmDia.Visibility = if (-not $todos.Count) { 'Visible' } else { 'Collapsed' }
    $tDrvEmDia.Text = "$($script:DrvTotal) dispositivos verificados no Windows Update. $(if ($script:DrvQuando) { 'Verificado agora.' })"
    Update-DrvBar
}
function Update-DrvBar {
    if ($script:DrvInstalando) { return }
    $sel = @($script:DrvItens | Where-Object { $_.Sel -and $_.Tipo -ne 'site' -and -not $_.Feito })
    $bdDrvBar.Visibility = if ($sel.Count) { 'Visible' } else { 'Collapsed' }
    $tam = 0.0; foreach ($i in $sel) { $tam += [double]$i.Tam }
    $min = [math]::Max(1, [math]::Ceiling(($tam / 4MB + 40 * $sel.Count) / 60))
    $tDrvBar.Text = "$($sel.Count) selecionado$(if ($sel.Count -ne 1) { 's' }) · $(Fmt $tam) · cerca de $min min"
    $tDrvBarSub.Text = 'Um ponto de restauração é criado antes de instalar.'
    $btnDrvInstalar.Content = "Baixar e instalar $($sel.Count)"; $btnDrvLimpar.Visibility = 'Visible'; $pbDrvGeral.Visibility = 'Collapsed'
}
# Resultados das tarefas
$Handlers['DrvInfo'] = { param($v)
    $nome = $v.Modelo
    if ($v.Fab -match 'Lenovo' -and $v.Versao -and $v.Versao -notmatch '^(None|To be filled|System Version|Default)') { $nome = $v.Versao }
    $fab = ($v.Fab -replace '(?i)\s*(Inc\.?|Corporation|Corp\.?|Co\.,? Ltd\.?|Technology Co\.?,? Ltd\.?|Computer Inc\.?)$', '').Trim()
    if ($fab -match '^(?i)Hewlett-Packard|HP$') { $fab = 'HP' }
    $script:DrvPc = @{ Fab = $fab; Nome = $nome; Serie = $v.Serie }
    $tDrvModelo.Text = if ($nome -and $nome -notmatch '(?i)to be filled|system product name') { if ($nome -like "$fab*") { $nome } else { "$fab $nome" } } else { "$fab (modelo não informado pelo fabricante)" }
    $ch = @($v.Chassi); $note = ($ch | Where-Object { $_ -in 8, 9, 10, 14, 30, 31, 32 }).Count -or $v.TipoPC -eq 2; $aio = $ch -contains 13
    $tDrvTipo.Text = 'Este computador · ' + $(if ($note) { 'notebook' } elseif ($aio) { 'all-in-one' } else { 'desktop' })
    $tDrvTipoIcone.Text = [string][char]$(if ($note) { 0xE7F8 } elseif ($aio) { 0xE7F4 } else { 0xE770 })
    $wpDrvChips.Children.Clear()
    if ($fab) { [void]$wpDrvChips.Children.Add((New-DrvChip $fab '#3B82F6')) }
    if ($v.Serie -and $v.Serie.Length -ge 6 -and $v.Serie -notmatch '(?i)to be filled|default|0123456789') { [void]$wpDrvChips.Children.Add((New-DrvChip ('Nº de série ' + $v.Serie.Substring(0, 4) + '••••' + $v.Serie.Substring($v.Serie.Length - 2)) '#9A9AA5')) }
    if ($v.Bios) { [void]$wpDrvChips.Children.Add((New-DrvChip "BIOS $($v.Bios)" '#9A9AA5')) }
    if ($v.Os) { [void]$wpDrvChips.Children.Add((New-DrvChip $v.Os '#9A9AA5')) }
    $ferr = $null
    if ($fab -match 'Dell') { $ferr = @('Dell Command | Update', 'https://www.dell.com/support/kbdoc/pt-br/000177325/dell-command-update', 'dell') }
    elseif ($fab -eq 'HP' -and $nome -match '(?i)EliteBook|ProBook|ZBook|Elite|ProDesk|ProOne') { $ferr = @('HP Image Assistant', 'https://ftp.ext.hp.com/pub/caps-softpaq/cmit/HPIA.html', 'hp') }
    elseif ($fab -match 'Lenovo' -and $nome -match '(?i)Think') { $ferr = @('Lenovo System Update', 'https://support.lenovo.com/solutions/ht003029', 'lenovo') }
    $script:DrvFerr = $ferr
    if ($ferr) {
        $tDrvFerr.Text = [string][char]0x2713 + "  Ferramenta oficial da $fab disponível"; $tDrvFerr.Foreground = Brush '#6CCB5F'
        $tDrvFerrSub.Text = "O $($ferr[0]) encontra drivers e BIOS feitos para este modelo. O ROdin instala a ferramenta (se faltar), cria um ponto de restauração e roda ela numa janela, sem cliques."
        $btnDrvFerr.Content = "Atualizar com o $($ferr[0])"; $btnDrvFerr.Tag = 'marca'; $btnDrvFerr.Visibility = 'Visible'
    } elseif ($fab -eq 'HP') {
        $tDrvFerr.Text = 'HP de linha doméstica'; $tDrvFerr.Foreground = Brush '#FFFFFF'
        $tDrvFerrSub.Text = 'Pavilion, Envy, Victus e OMEN não têm ferramenta automática para o ROdin rodar. O ROdin usa o Windows Update (que recebe os drivers da HP) e o HP Support Assistant faz o resto, inclusive BIOS.'
        $btnDrvFerr.Content = 'Abrir o HP Support Assistant'; $btnDrvFerr.Tag = 'hpsa'; $btnDrvFerr.Visibility = 'Visible'
    } else {
        $tDrvFerr.Text = 'Drivers pelo Windows Update'; $tDrvFerr.Foreground = Brush '#FFFFFF'
        $tDrvFerrSub.Text = "A $(if ($fab) { $fab } else { 'marca' }) envia os drivers oficiais para o Windows Update, e o ROdin usa esse catálogo. O que faltar abre na página de suporte da marca."
        $btnDrvFerr.Content = 'Página de suporte da marca'; $btnDrvFerr.Tag = (Get-DrvSuporteUrl ''); $btnDrvFerr.Visibility = 'Visible'
    }
}
$script:DrvItensHw = @{}
$Handlers['DrvLista'] = { param($v)
    $script:DrvQuando = Get-Date; $script:DrvTotal = [int]$v.Total; Update-DrvVerificado
    $script:DrvItens.Clear()
    $probHw = @{}; foreach ($p in @($v.Probs)) { foreach ($h in @($p.Hw)) { $probHw[$h] = $p } }
    $cobertos = @{}
    foreach ($u in @($v.WU)) {
        $p = if ($u.Hw) { $probHw[$u.Hw] } else { $null }; if ($p) { $cobertos[$p.Nome] = $true }
        $cls = "$($u.Classe)".ToUpper(); $vis = Get-DrvVisual $cls
        $fw = $cls -eq 'FIRMWARE' -or $u.Titulo -match '(?i)\bBIOS\b|Firmware|UEFI'
        $sem = (-not $u.AtualVer) -or [bool]$p
        $tag = if ($fw) { 'Cuidado' } elseif ($sem -or $cls -in 'NET', 'DISPLAY', 'MEDIA', 'BLUETOOTH', 'AUDIOENDPOINT') { 'Recomendado' } else { 'Opcional' }
        $nome = if ($u.AtualNome) { $u.AtualNome } elseif ($u.Modelo) { $u.Modelo } else { $u.Titulo }
        [void]$script:DrvItens.Add(@{ Id = $u.Id; Tipo = $(if ($fw) { 'atencao' } else { 'auto' }); Nome = $nome; Titulo = $u.Titulo; Classe = $cls; Cat = $vis[2]; Fab = $u.Fab
            De = $(if ($sem) { $null } else { Fmt-Mes $u.AtualData }); Para = (Fmt-Mes $u.DataNova); VerDe = $u.AtualVer; VerPara = $u.Titulo; Tag = $tag; Tam = $u.Tam; Sel = -not $fw })
        $script:DrvItensHw[$u.Id] = $u.Hw
    }
    foreach ($p in @($v.Probs)) {
        if ($cobertos[$p.Nome]) { continue }
        $vis = Get-DrvVisual $p.Classe
        $hw = @($p.Hw | Where-Object { $_ -match '^(PCI|USB|ACPI|HID)\\' } | Select-Object -First 1)
        [void]$script:DrvItens.Add(@{ Id = "prob-$($p.Nome)"; Tipo = 'site'; Nome = $p.Nome; Classe = $p.Classe; Cat = $(if ($hw.Count) { "$($vis[2]) · $($hw[0])" } else { $vis[2] })
            Info = 'Sem driver no Windows Update. Baixe no site da marca do computador.'; Botao = 'Abrir site da marca'; Url = (Get-DrvSuporteUrl '') })
    }
    foreach ($i in @($v.Imp)) {
        if ($i.Driver -notmatch '(?i)Microsoft|IPP Class|Generic|Genérico|Universal Print|Mopria') { continue }
        $marca = ($i.Nome -split '\s+')[0]
        [void]$script:DrvItens.Add(@{ Id = "imp-$($i.Nome)"; Tipo = 'site'; Impressora = $true; Nome = $i.Nome; Classe = 'PRINTER'; Cat = "Impressora$(if ($i.Rede) { ' · rede' } else { ' · USB' })"
            Info = "Usando o driver genérico do Windows. O driver da $marca libera o scanner, o nível de tinta e mais opções."; Botao = "Abrir suporte da $marca"; Url = (Get-DrvSuporteUrl $i.Nome) })
    }
    $tDrvStatus.Text = if ($v.Erro) { "Não consegui falar com o Windows Update ($($v.Erro)). Confira a internet e clique em Procurar de novo." } else { '' }
    $script:DrvFiltro = 'todos'; Show-DrvLista
}
$Handlers['DrvRestore'] = { param($v)
    $bdDrvRestore.Visibility = 'Visible'
    $tDrvRestore.Text = if ($v.Ok) { [string][char]0x2713 + '  Ponto de restauração criado: "ROdin - antes dos drivers". Se algo der errado, dá para voltar.' } else { 'Não foi possível criar um ponto de restauração agora (o Windows só permite um por dia, ou a Proteção do Sistema está desligada). A instalação continua.' }
    $bdDrvRestore.Background = if ($v.Ok) { Brush '#1F2F25' } else { Brush '#2E2A1A' }
}
$Handlers['DrvProg'] = { param($v)
    $it = $script:DrvItens | Where-Object { $_.Id -eq $v.Id } | Select-Object -First 1; if (-not $it) { return }
    $it.Estado = $v.Estado; if ($v.Fim) { $it.Feito = $true; $it.Ok = [bool]$v.Ok; $it.Sel = $false }
    if ($it.Ui) {
        $it.Ui.Datas.Visibility = 'Collapsed'; $it.Ui.Bar.Visibility = 'Visible'; $it.Ui.Estado.Visibility = 'Visible'
        $it.Ui.Estado.Text = $(if ($v.Ok) { [string][char]0x2713 + '  ' } else { '' }) + $v.Estado
        $it.Ui.Bar.IsIndeterminate = [bool]$v.Ind -and -not $v.Fim
        if ($v.Fim) { $it.Ui.Bar.Value = 100; $it.Ui.Bar.Foreground = if ($v.Ok) { Brush '#6CCB5F' } else { Brush '#FF99A4' }; $it.Ui.Estado.Foreground = if ($v.Ok) { Brush '#6CCB5F' } else { Brush '#FF99A4' } }
    }
    if ($v.Fim) { $script:DrvFeitos++ }
    $tot = [math]::Max(1, $script:DrvTotalInst)
    $pbDrvGeral.Value = 100 * $script:DrvFeitos / $tot
    $falta = [math]::Max(1, [math]::Ceiling(($tot - $script:DrvFeitos) * 40 / 60))
    $tDrvBar.Text = "$($script:DrvFeitos) de $tot prontos" + $(if ($script:DrvFeitos -lt $tot) { " · faltam cerca de $falta min" } else { '' })
}
$Handlers['DrvFim'] = { param($v)
    $script:DrvInstalando = $false; $btnDrvProcurar.IsEnabled = $true
    try { $novos = @(@($script:DrvInstSel) | Where-Object { "$($_.Estado)" -match '^Pronto' -and $_.Tipo -ne 'site' } | ForEach-Object { $u = $_; $hw = (@($script:DrvItensHw[$u.Id]) | Select-Object -First 1)
            [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Nome = "$($u.Nome)"; VerDe = "$($u.VerDe)"; VerPara = "$($u.Titulo)"; Hw = "$hw" } })
        if ($novos.Count) { $script:Cfg.DrvHist = @($novos + @($script:Cfg.DrvHist | Where-Object { $_ }) | Select-Object -First 40); Save-Cfg; Show-DrvHist } } catch {}
    $tDrvBar.Text = "$($v.Ok) driver$(if ($v.Ok -ne 1) { 's' }) instalado$(if ($v.Ok -ne 1) { 's' })$(if ($v.Falhas) { ", $($v.Falhas) com erro" })"
    $tDrvBarSub.Text = 'Clique em Procurar de novo para conferir se ainda falta algo.'
    $btnDrvInstalar.Visibility = 'Collapsed'; $btnDrvLimpar.Content = 'Fechar'; $btnDrvLimpar.Visibility = 'Visible'
    if ($v.Reboot) { $bdDrvReiniciar.Visibility = 'Visible'; $tDrvReiniciar.Text = 'Alguns drivers só passam a funcionar depois de reiniciar o computador.' }
    Log "Drivers: $($v.Ok) instalado(s)$(if ($v.Falhas) { ", $($v.Falhas) com erro" })."
}
# Eventos
$btnDrvProcurar.Add_Click({ Start-DrvScan })
$btnDrvBackup2.Add_Click({ $btnDrvBackup.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent))) })
function Start-DrvFerramenta {
    $f = $script:DrvFerr; if (-not $f) { return }
    if (-not (Confirm "Atualizar drivers e BIOS com o $($f[0]), a ferramenta oficial da marca?`n`nO ROdin cria um ponto de restauração antes. Num notebook, deixe o carregador ligado. Alguns itens podem pedir para reiniciar no final.")) { return }
    $log = Join-Path $DataDir ('drivers-{0:yyyyMMdd-HHmm}' -f (Get-Date)); New-Item -ItemType Directory -Force -Path $log | Out-Null
    $rp = "try { Checkpoint-Computer -Description 'ROdin - antes da ferramenta da marca' -RestorePointType MODIFY_SETTINGS -EA Stop -WarningAction SilentlyContinue; Write-Host 'Ponto de restauração criado.' -ForegroundColor Green } catch { Write-Host 'Não deu para criar ponto de restauração agora; seguindo.' -ForegroundColor Yellow }"
    $cmd = switch ($f[2]) {
        'dell' { @"
$rp
`$exe = @('`$env:ProgramFiles\Dell\CommandUpdate\dcu-cli.exe', '`${env:ProgramFiles(x86)}\Dell\CommandUpdate\dcu-cli.exe') | Where-Object { Test-Path `$_ } | Select-Object -First 1
if (-not `$exe) { Write-Host 'Instalando o Dell Command | Update...' -ForegroundColor Cyan; winget install --id Dell.CommandUpdate.Universal -e -h --accept-package-agreements --accept-source-agreements; `$exe = @('`$env:ProgramFiles\Dell\CommandUpdate\dcu-cli.exe', '`${env:ProgramFiles(x86)}\Dell\CommandUpdate\dcu-cli.exe') | Where-Object { Test-Path `$_ } | Select-Object -First 1 }
if (-not `$exe) { Write-Host 'Não consegui instalar a ferramenta da Dell. Abrindo a página oficial.' -ForegroundColor Red; Start-Process '$($f[1])'; return }
Write-Host 'Procurando e instalando atualizações da Dell...' -ForegroundColor Cyan
& `$exe /applyUpdates -silent -reboot=disable '-outputLog=$log\dell.log'
Write-Host "Código de saída: `$LASTEXITCODE (0 = tudo certo, 1 = reinicie para concluir, 500 = nada para atualizar)"
"@ }
        'lenovo' { @"
$rp
`$exe = @('`${env:ProgramFiles(x86)}\Lenovo\System Update\tvsu.exe', '`$env:ProgramFiles\Lenovo\System Update\tvsu.exe') | Where-Object { Test-Path `$_ } | Select-Object -First 1
if (-not `$exe) { Write-Host 'Instalando o Lenovo System Update...' -ForegroundColor Cyan; winget install --id Lenovo.SystemUpdate -e -h --accept-package-agreements --accept-source-agreements; `$exe = @('`${env:ProgramFiles(x86)}\Lenovo\System Update\tvsu.exe', '`$env:ProgramFiles\Lenovo\System Update\tvsu.exe') | Where-Object { Test-Path `$_ } | Select-Object -First 1 }
if (-not `$exe) { Write-Host 'Não consegui instalar a ferramenta da Lenovo. Abrindo a página oficial.' -ForegroundColor Red; Start-Process '$($f[1])'; return }
`$k = 'HKLM:\SOFTWARE\Policies\Lenovo\System Update\UserSettings\General'; New-Item -Path `$k -Force | Out-Null
Set-ItemProperty -Path `$k -Name AdminCommandLine -Value '/CM -search A -action INSTALL -includerebootpackages 1,3,4 -noicon -noreboot -nolicense'
Write-Host 'Procurando e instalando atualizações da Lenovo (pode demorar)...' -ForegroundColor Cyan
Start-Process `$exe -ArgumentList '/CM' -Wait
Remove-ItemProperty -Path `$k -Name AdminCommandLine -EA SilentlyContinue
"@ }
        'hp' { @"
$rp
function Achar-HP { Get-ChildItem -Path "`$env:ProgramFiles\HP\HPIA", "`${env:ProgramFiles(x86)}\HP\HPIA" -Filter HPImageAssistant.exe -Recurse -EA SilentlyContinue | Where-Object { `$g = Get-AuthenticodeSignature -LiteralPath `$_.FullName; "`$(`$g.Status)" -eq 'Valid' -and "`$(`$g.SignerCertificate.Subject)" -match 'O="?(HP|Hewlett)' } | Select-Object -First 1 -ExpandProperty FullName }
`$exe = Achar-HP
if (-not `$exe) { Write-Host 'Instalando o HP Image Assistant em Arquivos de Programas...' -ForegroundColor Cyan; winget install --id HP.ImageAssistant -e -h --location "`$env:ProgramFiles\HP\HPIA" --accept-package-agreements --accept-source-agreements
  `$exe = Achar-HP }
if (-not `$exe) { Write-Host 'Não encontrei o HP Image Assistant em Arquivos de Programas com a assinatura da HP. Abrindo a página oficial: baixe, instale e clique em Procurar de novo.' -ForegroundColor Red; Start-Process '$($f[1])'; return }
Write-Host 'Analisando o notebook e instalando drivers e BIOS da HP (pode demorar)...' -ForegroundColor Cyan
Start-Process `$exe -ArgumentList '/Operation:Analyze', '/Action:Install', '/Selection:All', '/Category:Drivers,Firmware', '/Silent', '/Noninteractive', '/ReportFolder:"$log\hp"', '/SoftpaqDownloadFolder:"$log\hp-baixados"' -Wait
Write-Host 'Relatório em: $log\hp'
"@ }
    }
    Start-Console "ROdin - drivers $($f[0])" ("& {`n" + $cmd + "`n}")
    Log "Ferramenta da marca aberta numa janela. Quando terminar, clique em Procurar de novo."
}
$btnDrvFerr.Add_Click({ if ($btnDrvFerr.Tag -eq 'marca') { Start-DrvFerramenta }
    elseif ($btnDrvFerr.Tag -eq 'hpsa') {
        $sa = @("${env:ProgramFiles(x86)}\HP\HP Support Framework\HPSF.exe", "$env:ProgramFiles\HP\HP Support Framework\HPSF.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($sa) { Start-Process $sa; return }
        try { Start-Process 'https://support.hp.com/br-pt/help/hp-support-assistant' } catch {}; Log 'Baixe o HP Support Assistant na página da HP, abra e clique em Atualizações.' }
    elseif ($btnDrvFerr.Tag) { try { Start-Process ([string]$btnDrvFerr.Tag) } catch {} } })
$btnDrvLimpar.Add_Click({
    if ($btnDrvLimpar.Content -eq 'Fechar') { $bdDrvBar.Visibility = 'Collapsed'; $btnDrvLimpar.Content = 'Limpar seleção'; $btnDrvInstalar.Visibility = 'Visible'; return }
    if ($script:DrvInstalando) { $Sync.DrvCancel = $true; $tDrvBarSub.Text = 'Cancelando os que ainda não começaram...'; return }
    foreach ($i in $script:DrvItens) { $i.Sel = $false }; Show-DrvLista })
$btnDrvInstalar.Add_Click({
    $sel = @($script:DrvItens | Where-Object { $_.Sel -and $_.Tipo -ne 'site' -and -not $_.Feito })
    if (-not $sel.Count) { return }
    $temFw = @($sel | Where-Object { $_.Tipo -eq 'atencao' }).Count
    $msg = "Baixar e instalar $($sel.Count) driver(s)? Um ponto de restauração é criado antes."
    if ($temFw) { $msg += "`n`nAtenção: há atualização de firmware ou BIOS na lista. Num notebook, deixe o carregador ligado e não desligue durante a instalação." }
    if (-not (Confirm $msg)) { return }
    $script:DrvInstalando = $true; $script:DrvFeitos = 0; $script:DrvTotalInst = $sel.Count; $Sync.DrvCancel = $false
    foreach ($i in $sel) { $i.Estado = 'Na fila' }
    Show-DrvLista
    $bdDrvBar.Visibility = 'Visible'; $pbDrvGeral.Visibility = 'Visible'; $pbDrvGeral.Value = 0
    $tDrvBar.Text = "0 de $($sel.Count) prontos"; $tDrvBarSub.Text = 'Não desligue o computador durante a instalação.'
    $btnDrvInstalar.Visibility = 'Collapsed'; $btnDrvLimpar.Content = 'Cancelar os que faltam'; $btnDrvProcurar.IsEnabled = $false
    $script:DrvInstSel = @($sel)
    Start-Task 'Instalar drivers' $script:JobDrvInstalar @{ Ids = @($sel | ForEach-Object { $_.Id }) }
})
function Show-DrvHist { $lvDrvHist.ItemsSource = @(@($script:Cfg.DrvHist) | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ Data = "$($_.Data)"; Nome = "$($_.Nome)"; VerDe = $(if ($_.VerDe) { "$($_.VerDe)" } else { '(nenhum)' }); VerPara = "$($_.VerPara)"; Hw = "$($_.Hw)" } }) }
$btnDrvVoltar.Add_Click({
    $i = $lvDrvHist.SelectedItem; if (-not $i) { Show-Aviso 'Selecione no histórico o driver que quer desfazer.'; return }
    if (-not $i.Hw) { Show-Aviso 'Este registro não tem o identificador do aparelho. Use o Gerenciador de Dispositivos > Propriedades > Driver > Reverter driver.'; Start-Process devmgmt.msc; return }
    if (-not (Confirm "Voltar o driver de $($i.Nome) para o anterior ($($i.VerDe))?`nO driver novo é removido e o Windows reinstala o que estava antes." -Titulo 'Voltar driver' -Botao 'Voltar ao anterior' -Perigo)) { return }
    Start-Task "Voltar driver: $($i.Nome)" {
        $d = @(Get-CimInstance Win32_PnPSignedDriver -EA SilentlyContinue | Where-Object { "$($_.HardWareID)".ToUpper() -eq $Arg -and "$($_.InfName)" -match '^oem\d+\.inf$' } | Select-Object -First 1)
        if (-not $d.Count) { Log 'Não achei o driver novo instalado (talvez já tenha sido trocado). Abra o Gerenciador de Dispositivos para reverter.'; return }
        $o = & pnputil.exe /delete-driver $d[0].InfName /uninstall /force 2>&1 | Out-String
        & pnputil.exe /scan-devices 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0 -or $o -match 'exclu|deleted') { Log "Driver $($d[0].InfName) removido. O Windows voltou ao anterior. Reinicie se o aparelho não funcionar." } else { Log "pnputil: $($o.Trim())" }
    } $i.Hw
})
$btnDrvDepois.Add_Click({ $bdDrvReiniciar.Visibility = 'Collapsed' })
$btnDrvReiniciar.Add_Click({ if (Confirm 'Reiniciar o computador agora? Salve o que estiver aberto.') { Start-Process shutdown.exe -ArgumentList '/r /t 5' } })

$btnDrvWU.Add_Click({ Start-Process 'ms-settings:windowsupdate-optionalupdates' })
$btnDrvGpu.Add_Click({
    $g = (Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name) -join ' '
    $url = if ($g -match 'NVIDIA') { 'https://www.nvidia.com/pt-br/drivers/' } elseif ($g -match 'AMD|Radeon') { 'https://www.amd.com/pt/support/download/drivers.html' } else { 'https://www.intel.com.br/content/www/br/pt/download-center/home.html' }
    Start-Process $url
})
$btnDrvBackup.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Escolha a pasta (ex.: um pendrive) para salvar os drivers'
    if ($dlg.ShowDialog() -eq 'OK') {
        $dest = Join-Path $dlg.SelectedPath ("Drivers-{0}-{1:yyyyMMdd}" -f $env:COMPUTERNAME, (Get-Date))
        Start-Task 'Backup de drivers' { New-Item -ItemType Directory -Path $Arg -Force | Out-Null; $n = @(Export-WindowsDriver -Online -Destination $Arg).Count; Log "$n driver(s) salvos em $Arg. Para restaurar: Gerenciador de Dispositivos > Atualizar driver > Procurar nesta pasta." } $dest
    }
})

# fim: RedeDrivers

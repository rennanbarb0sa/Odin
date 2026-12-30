# ROdin - Modo Partida.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= MODO PARTIDA
$CfgFile = $CfgPath
$script:Cfg = @{ Fechar = @('WhatsApp', 'WhatsApp.Root', 'OneDrive', 'Teams', 'ms-teams', 'Spotify'); GamePath = ''; GameProc = '' }
if (Test-Path $CfgFile) { try { $o = Read-JsonSeguro $CfgFile; if ($o) { foreach ($p in $o.PSObject.Properties) { $script:Cfg[$p.Name] = $p.Value } } } catch {} }
foreach ($c in @($script:Cfg.CelDeslig)) { if ($c -and $c.Id) { $Sync.CelDesl["$($c.Id)"] = "$($c.Ip)" } }
function Save-Cfg { try { Save-ArquivoSeguro $CfgFile ($script:Cfg | ConvertTo-Json -Depth 4) } catch {} }
# Navegador só fecha se a pessoa marcar: quem já tinha a lista perde os navegadores dela uma vez (1.2.53)
$script:Navegadores = @('msedge', 'chrome', 'firefox', 'brave', 'opera', 'vivaldi')
if (-not $script:Cfg.NavFora) { $script:Cfg.NavFora = $true; $script:Cfg.Fechar = @(@($script:Cfg.Fechar) | Where-Object { $_ -and $_ -notin $script:Navegadores }); Save-Cfg }
$script:RodinIni = try { (Get-Process -Id $PID).StartTime } catch { Get-Date }
# Fechar no X manda para a bandeja (padrão desde a 1.2.12; quem desligar em Configurações continua desligado)
if ($null -eq $script:Cfg.Bandeja) { $script:Cfg.Bandeja = $true }
# Passa para o visual de vidro uma única vez (depois disso vale o que a pessoa escolher em Configurações)
if (-not $script:Cfg.VidroMigrado) { $script:Cfg.VidroMigrado = $true; $script:Cfg.Tema = $script:TemaEscolhido; Save-Cfg }
# Perfis de jogos salvos
foreach ($p in @($script:Cfg.Perfis)) { if ($p -and $p.Id) { $h = @{}; foreach ($pr in $p.PSObject.Properties) { $h[$pr.Name] = $pr.Value }; $script:Perfis["$($p.Id)"] = $h } }
$txtGamePath.Text = $script:Cfg.GamePath; $txtGameProc.Text = $script:Cfg.GameProc
$SkipProcs = @('explorer', 'powershell', 'pwsh', 'dwm', 'csrss', 'winlogon', 'svchost', 'steam', 'steamwebhelper', 'ApplicationFrameHost', 'TextInputHost', 'SystemSettings',
    'ShellExperienceHost', 'StartMenuExperienceHost', 'SearchHost', 'LockApp', 'Widgets', 'conhost', 'WindowsTerminal', 'nvcontainer', 'NVIDIA app', 'NVIDIA Overlay', 'Battle.net',
    'Agent', 'cod', 'RuntimeBroker', 'sihost', 'ctfmon', 'taskhostw', 'Idle', 'System', 'Registry', 'smss', 'services', 'lsass', 'fontdrvhost', 'audiodg', 'MsMpEng', 'claude', 'Claude')
function Load-PartidaProcs {
    $wpPartidaProcs.Children.Clear()
    $running = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -ExpandProperty ProcessName)
    $bg = @(Get-Process | Select-Object -ExpandProperty ProcessName)
    $names = @($running + @($script:Cfg.Fechar)) | Where-Object { $_ -and $SkipProcs -notcontains $_ } | Sort-Object -Unique
    $mem = @{}; foreach ($pr in @(Get-Process)) { $mem[$pr.ProcessName] = [double]$mem[$pr.ProcessName] + $pr.WorkingSet64 }
    $leves = @('Spotify', 'Discord')  # voz e música costumam ficar abertos
    $sugere = @('WhatsApp', 'Teams', 'ms-teams', 'OneDrive', 'AcroCEF', 'Acrobat', 'EpicGamesLauncher', 'Battle.net', 'EADesktop', 'Telegram', 'Code')
    foreach ($n in ($names | Sort-Object { -[double]$mem[$_] })) {
        $cb = New-Object Windows.Controls.CheckBox; $cb.Tag = $n; $cb.Margin = '0,2,16,2'; $cb.MinWidth = 220
        $cb.Content = if ($bg -contains $n) { "$n  ·  $(Fmt $mem[$n])" } else { "$n (fechado)" }
        $cb.IsChecked = if ($null -ne $script:Cfg.Fechar) { @($script:Cfg.Fechar) -contains $n } else { $sugere -contains $n }
        $cb.Add_Click({ $script:Cfg.Fechar = @($wpPartidaProcs.Children | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag }); Save-Cfg; Update-PartidaResumo })
        [void]$wpPartidaProcs.Children.Add($cb)
    }
    $script:PartidaMem = $mem
    Update-PartidaResumo
}
function Update-PartidaResumo {
    if ($script:Partida) { return }
    $sel = @($wpPartidaProcs.Children | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
    $ram = 0; foreach ($n in $sel) { $ram += [double]$script:PartidaMem[$n] }
    $extras = @(); if ($oPower.IsChecked) { $extras += 'ligar Desempenho Máximo' }; if ($oOverlay.IsChecked) { $extras += 'mostrar o overlay' }; if ($oNotif.IsChecked) { $extras += 'silenciar notificações' }
    $tPartidaResumo.Text = "Pronto para jogar. Vai fechar $($sel.Count) programa(s) (≈ $(Fmt $ram) de RAM livre)" + $(if ($extras.Count) { ", $($extras -join ', ')." } else { '.' })
    $auto = @($script:Perfis.Values | Where-Object { $_.Partida } | ForEach-Object { $_.Nome })
    $tPartidaAuto.Text = if ($auto.Count) { "Liga sozinho quando abrir: $($auto -join ', ')" } else { 'Dica: na Central de jogos, ligue "Modo Partida automático" no perfil do jogo.' }
}
function Show-UltPartida {
    $u = $script:Cfg.UltPartida; if (-not $u) { $bdUltPartida.Visibility = 'Collapsed'; return }
    $bdUltPartida.Visibility = 'Visible'; $ugUltPartida.Children.Clear()
    foreach ($x in @(@('Quando', "$($u.Data)"), @('Duração', "$($u.Duracao)"), @('Programas fechados', "$($u.Fechados)"), @('RAM liberada', "$($u.Ram)"))) {
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#26262B'; $bd.CornerRadius = 10; $bd.Padding = '12,8'; $bd.Margin = '0,0,8,0'
        $sp = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $x[0]; $a.Foreground = Brush '#9A9AA5'; $a.FontSize = 12
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $x[1]; $b.FontSize = 16; $b.FontWeight = 'SemiBold'
        [void]$sp.Children.Add($a); [void]$sp.Children.Add($b); $bd.Child = $sp; [void]$ugUltPartida.Children.Add($bd)
    }
}
function Get-MaxPlan {
    $l = (powercfg /list) -join "`n"
    foreach ($ln in ($l -split "`n")) { if ($ln -match 'Ultimate|M.ximo|Maximum') { $g = [regex]::Match($ln, '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value; if ($g) { return $g } } }
    $g = [regex]::Match(((powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
    if ($g) { return $g }
    '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
}
# o jogo já estava aberto quando o ROdin abriu (ou atualizou)? Então não fecha nada no meio da partida
function Test-JogoAntes($pr) { try { $pr.StartTime -lt $script:RodinIni } catch { $true } }
function Get-NomeProg([string]$n) { switch ($n) { 'msedge' { 'Edge' } 'chrome' { 'Chrome' } 'ms-teams' { 'Teams' } 'AcroCEF' { 'Leitor de PDF' } 'WhatsApp.Root' { 'WhatsApp' } default { $n } } }
function Open-ProgFechado([string]$p) { try { if ([IO.Path]::GetFileNameWithoutExtension($p) -in 'msedge', 'chrome', 'brave') { Start-Process $p -ArgumentList '--restore-last-session' } else { Start-Process $p }; Log "  Reaberto: $(Split-Path $p -Leaf)" } catch { Log "  Não reabriu: $(Split-Path $p -Leaf)" } }
function Show-PartidaFech {
    $pt = $script:Partida; $n = @(if ($pt) { $pt.Nomes }) | Where-Object { $_ }; $a = @(if ($pt) { $pt.Ficou }) | Where-Object { $_ }
    $tPartidaFech.Text = (@($(if ($n) { "Fechei: $(($n | ForEach-Object { Get-NomeProg $_ }) -join ', ')." }), $(if ($a) { "Continua aberto: $(($a | ForEach-Object { Get-NomeProg $_ }) -join ', ') (pode ter algo para salvar)." })) | Where-Object { $_ }) -join ' '
    $spPartidaFech.Visibility = $(if ($tPartidaFech.Text) { 'Visible' } else { 'Collapsed' }); $btnPartidaReabrir.Visibility = $(if ($pt -and @($pt.Closed | Where-Object { $_ }).Count) { 'Visible' } else { 'Collapsed' })
}
function Invoke-PartidaReabrir { $pt = $script:Partida; if (-not $pt) { return }; foreach ($p in @($pt.Closed | Where-Object { $_ })) { Open-ProgFechado $p }; $pt.Closed = @(); $pt.Nomes = @(); Show-PartidaFech }
function Start-Partida([switch]$SemFechar) {
    if ($script:Partida) { Log 'O Modo Partida já está ativo.'; return }
    $sel = @($wpPartidaProcs.Children | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
    $script:Cfg.Fechar = @($sel); if ($SemFechar) { $sel = @(); Log 'O jogo já estava aberto quando o ROdin abriu: não fechei nenhum programa.' }; $script:Cfg.GamePath = $txtGamePath.Text.Trim(); $script:Cfg.GameProc = $txtGameProc.Text.Trim(); Save-Cfg
    $script:Partida = @{ Plan = $null; Closed = @(); Overlay = $false; Rec = $false; Prio = [bool]$oPrio.IsChecked; Proc = $script:Cfg.GameProc; PrioOk = $false; Servicos = @() }
    if ($oPower.IsChecked) {
        $cur = [regex]::Match(((powercfg /getactivescheme) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
        $t = Get-MaxPlan
        if ($t -and $t -ne $cur) { powercfg /setactive $t | Out-Null; $script:Partida.Plan = $cur; Log 'Plano de energia: Desempenho Máximo.' }
    }
    $script:Partida.Ini = Get-Date
    $script:Partida.RamAntes = [double](Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory * 1KB
    $script:Partida.NFechar = $sel.Count
    if ($oNotif.IsChecked) {
        $kn = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'
        try { $script:Partida.Notif = (Get-ItemProperty $kn -Name NOC_GLOBAL_SETTING_TOASTS_ENABLED -EA Stop).NOC_GLOBAL_SETTING_TOASTS_ENABLED } catch { $script:Partida.Notif = 'nada' }
        try { if (-not (Test-Path $kn)) { New-Item $kn -Force | Out-Null }; Set-ItemProperty $kn -Name NOC_GLOBAL_SETTING_TOASTS_ENABLED -Value 0 -Type DWord; Log 'Notificações do Windows silenciadas.' } catch {}
    }
    if ($oPausar.IsChecked) {
        $od = if ($SemFechar) { $null } else { Get-Process OneDrive -EA SilentlyContinue | Select-Object -First 1 }
        if ($od) { $script:Partida.OneDrive = $od.Path; $od | Stop-Process -Force -EA SilentlyContinue; Log 'OneDrive pausado.' }
        foreach ($sv in 'wuauserv', 'BITS', 'UsoSvc') { try { $x = Get-Service $sv -EA Stop; if ($x.Status -eq 'Running') { Stop-Service $sv -Force -EA Stop; $script:Partida.Servicos += @($sv) } } catch {} }
        if ($script:Partida.Servicos) { Log 'Windows Update pausado durante o jogo.' }
    }
    if ($oOverlay.IsChecked) { Start-OdinOverlay; $script:Partida.Overlay = $true }
    if ($oRec.IsChecked -and $null -eq $script:Rec) { Start-Rec; $script:Partida.Rec = $true }
    Start-Task 'Preparar partida' {
        $closed = @(); $nomes = @(); $ficou = @()
        foreach ($n in $Arg.Fechar) {
            $ps = @(Get-Process -Name $n -EA SilentlyContinue); if (-not $ps.Count) { continue }
            $path = ($ps | Where-Object { $_.Path } | Select-Object -First 1).Path
            $jan = @($ps | Where-Object { $_.MainWindowHandle -ne 0 }); if (-not $jan.Count) { Log "  $n está só em segundo plano: deixei como está."; continue }
            # pede uma vez a cada janela e espera; nunca força
            $ja = @{}; $lim = (Get-Date).AddSeconds(6)
            while ($jan.Count -and (Get-Date) -lt $lim) {
                foreach ($p in $jan) { $k = "$($p.MainWindowHandle)"; if (-not $ja[$k]) { $ja[$k] = 1; try { [void]$p.CloseMainWindow() } catch {} } }
                Start-Sleep -Milliseconds 400; $jan = @(Get-Process -Name $n -EA SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 })
            }
            if ($jan.Count) { $ficou += $n; Log "  $n não quis fechar e continua aberto (pode ter algo para salvar)."; continue }
            $nomes += $n; if ($path -and $path -notmatch '\\WindowsApps\\') { $closed += $path }
            Log "  Fechado: $n"
        }
        Send 'PartidaClosed' @{ P = $closed; N = $nomes; F = $ficou }
        if ($Arg.Ram) {
            $mb = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
            $st = [OdinNative.Mem]::PurgeStandby()
            $ma = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
            if ($st -eq 0) { Log ("  Memória em espera liberada (+{0})" -f (Fmt ([math]::Max(0, ($ma - $mb)) * 1KB))) } else { Log "  Não foi possível liberar a memória em espera (código $st)." }
        }
        if ($Arg.Launch -and $Arg.Game) { Log "  Abrindo o jogo: $($Arg.Game)"; Start-Process $Arg.Game }
        Log 'Modo Partida pronto. Bom jogo!'
    } @{ Fechar = $sel; Ram = [bool]$oRam.IsChecked; Launch = [bool]$oLaunch.IsChecked; Game = $script:Cfg.GamePath }
    $tPartidaStatus.Text = '● Ativo'; $tPartidaStatus.Foreground = Brush '#3DDC84'; $tPartidaResumo.Text = "Ativo desde $(Get-Date -Format 'HH:mm'). Clique em Encerrar e restaurar quando terminar de jogar."
}
function Stop-Partida {
    if (-not $script:Partida) { Log 'O Modo Partida não está ativo.'; return }
    $pt = $script:Partida; $script:Partida = $null
if ($pt.Overlay) { Stop-OdinOverlay }
    if ($pt.Plan) { powercfg /setactive $pt.Plan | Out-Null; Log 'Plano de energia restaurado.' }
    if ($pt.Overlay) { Show-Overlay $false }
    if ($pt.Rec) { Stop-Rec }
    if ($oReabrir.IsChecked) { foreach ($p in @($pt.Closed | Where-Object { $_ })) { Open-ProgFechado $p } }; Show-PartidaFech
    if ($null -ne $pt.Notif) { $kn = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; try { if ($pt.Notif -eq 'nada') { Remove-ItemProperty $kn -Name NOC_GLOBAL_SETTING_TOASTS_ENABLED -EA SilentlyContinue } else { Set-ItemProperty $kn -Name NOC_GLOBAL_SETTING_TOASTS_ENABLED -Value $pt.Notif -Type DWord } } catch {} }
    foreach ($sv in @($pt.Servicos)) { try { Start-Service $sv -EA SilentlyContinue } catch {} }
    if ($pt.OneDrive) { try { Start-Process $pt.OneDrive -ArgumentList '/background' } catch {} }
    try {
        $dur = (Get-Date) - $pt.Ini
        $script:Cfg.UltPartida = [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM HH:mm'); Duracao = $(if ($dur.TotalHours -ge 1) { '{0} h {1:00} min' -f [int][math]::Floor($dur.TotalHours), $dur.Minutes } else { '{0} min' -f [int]$dur.TotalMinutes }); Fechados = "$($pt.NFechar)"; Ram = $(if ($pt.RamLiberada) { Fmt $pt.RamLiberada } else { '—' }) }
        Save-Cfg; Show-UltPartida
    } catch {}
    $tPartidaStatus.Text = '● Desligado'; $tPartidaStatus.Foreground = Brush '#9AA1AE'; Update-PartidaResumo
    Log 'Modo Partida encerrado.'
}
function Watch-Partida {
    $pt = $script:Partida
    if (-not $pt -or -not $pt.Prio -or $pt.PrioOk -or -not $pt.Proc) { return }
    foreach ($p in @(Get-Process -Name $pt.Proc -EA SilentlyContinue)) {
        try { if ($p.PriorityClass -ne 'High') { $p.PriorityClass = 'High' }; $pt.PrioOk = $true; Log "Prioridade alta aplicada ao $($pt.Proc)." } catch { $pt.PrioOk = $true; Log 'O jogo não permite mudar a prioridade (anti-cheat). Tudo bem, seguimos sem isso.' }
    }
}
$btnPartidaOn.Add_Click({ Start-Partida })
$btnPartidaOff.Add_Click({ Stop-Partida })
$btnPartidaReabrir.Add_Click({ Invoke-PartidaReabrir })
$btnPartidaLista.Add_Click({ Load-PartidaProcs })
foreach ($o in @($oPower, $oOverlay, $oNotif)) { $o.Add_Click({ Update-PartidaResumo }) }
Add-Montar 'pOverlay' { Add-OdinOverlayAjustes $btnPartidaOn }

# fim: ModoPartida

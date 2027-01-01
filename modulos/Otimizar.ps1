# ROdin - Otimizar e Desfazer.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= OTIMIZAR
$GamesKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$Tweaks = @(
    @{ Id = 'power'; Nome = 'Plano de energia Desempenho Máximo'; Risco = 'Médio'; Rec = $true; Aviso = ''
       Desc = 'CPU não reduz o clock nos jogos. Aumenta o consumo de energia (ok em desktop).'
       Apply = { $prev = [regex]::Match(((powercfg /getactivescheme) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
                 $new = [regex]::Match(((powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61) -join ' '), '[0-9a-fA-F]{8}-[0-9a-fA-F-]{27}').Value
                 if (-not $new) { $new = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
                 powercfg /setactive $new | Out-Null; if (((powercfg /getactivescheme) -join ' ') -notmatch $new) { throw 'o Windows não trocou o plano de energia.' }; "$prev|$new" }
       Undo  = { param($d) $p = $d -split '\|'; powercfg /setactive $p[0] | Out-Null; if (((powercfg /getactivescheme) -join ' ') -notmatch $p[0]) { throw 'o Windows não voltou ao plano de energia de antes.' }; if ($p[1] -ne $p[0] -and $p[1] -ne '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') { powercfg /delete $p[1] | Out-Null } }
       Check = { $b = $script:Backup['power']; if (-not $b) { return $false }; ((powercfg /getactivescheme) -join ' ') -match ($b.Custom -split '\|')[1] } }
    @{ Id = 'gamemode'; Nome = 'Modo de Jogo do Windows'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Prioriza o jogo aberto e segura o Windows Update durante a partida.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AutoGameModeEnabled'; V = 1; T = 'DWord' }, @{ P = 'HKCU:\Software\Microsoft\GameBar'; N = 'AllowAutoGameMode'; V = 1; T = 'DWord' }) }
    @{ Id = 'gamedvr'; Nome = 'Desligar gravação em segundo plano (Game DVR)'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'A Xbox Game Bar para de gravar o jogo o tempo todo. Libera GPU e disco. Use o NVIDIA/AMD para gravar se precisar.'
       Reg = @(@{ P = 'HKCU:\System\GameConfigStore'; N = 'GameDVR_Enabled'; V = 0; T = 'DWord' }, @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; N = 'AppCaptureEnabled'; V = 0; T = 'DWord' }) }
    @{ Id = 'mmcss'; Nome = 'Prioridade de CPU/GPU para jogos (MMCSS)'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Diz ao agendador multimídia do Windows para dar prioridade máxima às tarefas de jogo.'
       Reg = @(@{ P = $GamesKey; N = 'SystemResponsiveness'; V = 10; T = 'DWord' }, @{ P = $GamesKey; N = 'NetworkThrottlingIndex'; V = -1; T = 'DWord' },
               @{ P = "$GamesKey\Tasks\Games"; N = 'GPU Priority'; V = 8; T = 'DWord' }, @{ P = "$GamesKey\Tasks\Games"; N = 'Priority'; V = 6; T = 'DWord' },
               @{ P = "$GamesKey\Tasks\Games"; N = 'Scheduling Category'; V = 'High'; T = 'String' }, @{ P = "$GamesKey\Tasks\Games"; N = 'SFIO Priority'; V = 'High'; T = 'String' }) }
    @{ Id = 'mouse'; Nome = 'Desligar aceleração do mouse'; Risco = 'Baixo'; Rec = $true; Aviso = 'Vale após sair e entrar no Windows.'
       Desc = 'Mira consistente: o cursor anda exatamente o quanto você move o mouse.'
       Reg = @(@{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseSpeed'; V = '0'; T = 'String' }, @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold1'; V = '0'; T = 'String' }, @{ P = 'HKCU:\Control Panel\Mouse'; N = 'MouseThreshold2'; V = '0'; T = 'String' }) }
    @{ Id = 'hags'; Nome = 'Agendamento de GPU acelerado por hardware'; Risco = 'Médio'; Rec = $false; Aviso = 'Exige reiniciar o PC.'
       Desc = 'Reduz a latência em GPUs recentes (NVIDIA GTX 10+ / AMD RX 5000+). Se der instabilidade, desfaça.'
       Reg = @(@{ P = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N = 'HwSchMode'; V = 2; T = 'DWord' }) }
    @{ Id = 'tips'; Nome = 'Desligar sugestões e apps instalados automaticamente'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Para de mostrar propaganda no menu Iniciar e de instalar apps sem pedir.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; N = 'SubscribedContent-338389Enabled'; V = 0; T = 'DWord' },
               @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; N = 'SystemPaneSuggestionsEnabled'; V = 0; T = 'DWord' },
               @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; N = 'SilentInstalledAppsEnabled'; V = 0; T = 'DWord' }) }
    @{ Id = 'bing'; Nome = 'Tirar a pesquisa Bing do menu Iniciar'; Risco = 'Baixo'; Rec = $true; Aviso = 'Vale após reiniciar o Explorer/PC.'
       Desc = 'A busca do Iniciar fica só local: mais rápida e sem resultados da web.'
       Reg = @(@{ P = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N = 'DisableSearchBoxSuggestions'; V = 1; T = 'DWord' }) }
    @{ Id = 'telemetry'; Nome = 'Reduzir telemetria e ID de anúncios'; Risco = 'Baixo'; Rec = $true; Aviso = ''
       Desc = 'Envia o mínimo de dados de diagnóstico e desliga o ID de publicidade.'
       Reg = @(@{ P = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N = 'AllowTelemetry'; V = 1; T = 'DWord' }, @{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; N = 'Enabled'; V = 0; T = 'DWord' }) }
    @{ Id = 'visual'; Nome = 'Efeitos visuais para melhor desempenho'; Risco = 'Baixo'; Rec = $false; Aviso = 'O Windows fica com visual mais simples.'
       Desc = 'Desliga animações e sombras do Windows. Ajuda mais em PCs fracos.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; N = 'VisualFXSetting'; V = 2; T = 'DWord' }) }
    @{ Id = 'bgapps'; Nome = 'Bloquear apps da Store em segundo plano'; Risco = 'Médio'; Rec = $false; Aviso = 'Alguns apps podem parar de notificar.'
       Desc = 'Impede que apps da Microsoft Store rodem escondidos.'
       Reg = @(@{ P = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; N = 'GlobalUserDisabled'; V = 1; T = 'DWord' }) }
    @{ Id = 'hiber'; Nome = 'Desligar hibernação'; Risco = 'Médio'; Rec = $false; Aviso = 'Também desliga a Inicialização rápida.'
       Desc = 'Apaga o hiberfil.sys e libera vários GB no disco C:.'
       Apply = { powercfg /h off | Out-Null; if ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -EA SilentlyContinue).HibernateEnabled -ne 0) { throw 'o Windows não desligou a hibernação.' }; 'on' }
       Undo  = { param($d) powercfg /h on | Out-Null; if ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -EA SilentlyContinue).HibernateEnabled -eq 0) { throw 'o Windows não ligou a hibernação.' } }
       Check = { (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -EA SilentlyContinue).HibernateEnabled -eq 0 } }
)

function Load-Backup {
    $script:Backup = @{}
    if (Test-Path $BackupFile) {
        try { $o = Read-JsonSeguro $BackupFile; if ($o) { foreach ($p in $o.PSObject.Properties) { $script:Backup[$p.Name] = $p.Value } } } catch {}
    }
}
function Save-Backup { Save-ArquivoSeguro $BackupFile ($script:Backup | ConvertTo-Json -Depth 6) }
# >>> ajustes-reg
# -EA Stop: sem ele, uma recusa do Windows passa em silêncio e o ROdin diria que deu certo
function Set-Reg($P, $N, $V, $T) {
    if (-not (Test-Path $P)) { New-Item -Path $P -Force -EA Stop | Out-Null }
    if ($T -eq 'Binary') { $V = [byte[]]@($V) } elseif ($T -eq 'MultiString') { $V = [string[]]@($V) }   # do JSON voltam como lista comum
    New-ItemProperty -Path $P -Name $N -Value $V -PropertyType $T -Force -EA Stop | Out-Null
}
function Get-RegAtual($P, $N) {
    if (Test-Path $P) { $k = Get-Item $P -EA Stop; if ($k.GetValueNames() -contains $N) { return @{ Exists = $true; Value = $k.GetValue($N, $null, 'DoNotExpandEnvironmentNames'); Kind = "$($k.GetValueKind($N))" } } }
    @{ Exists = $false; Value = $null; Kind = '' }
}
# devolve os valores guardados; o que já está como era não é tocado. Dá erro se algum não voltar
function Restore-RegOriginal($Lista) {
    foreach ($e in @($Lista)) {
        $c = Get-RegAtual $e.P $e.N
        if ($e.Exists) { if (-not $c.Exists -or $c.Kind -ne "$($e.Kind)" -or "$($c.Value)" -ne "$($e.Value)") { Set-Reg $e.P $e.N $e.Value $e.Kind } }
        elseif ($c.Exists) { Remove-ItemProperty -Path $e.P -Name $e.N -EA Stop }
    }
}
# >>> ajustes-reg-fim
function Test-Tweak($t) {
    if ($t.Check) { return [bool](& $t.Check) }
    foreach ($r in $t.Reg) {
        $cur = (Get-ItemProperty -Path $r.P -Name $r.N -EA SilentlyContinue).($r.N)
        if ("$cur" -ne "$($r.V)") { return $false }
    }
    $true
}
function Apply-Tweak($id) {
    $t = $Tweaks | Where-Object { $_.Id -eq $id }
    if ($script:Backup.ContainsKey($id)) { Log "$($t.Nome): já aplicado (original preservado)."; return }
    try {
        if ($t.Apply) { $script:Backup[$id] = @{ Custom = (& $t.Apply); Data = (Get-Date -Format 'dd/MM HH:mm') }; Save-Backup }
        else {
            $prev = foreach ($r in $t.Reg) { $c = Get-RegAtual $r.P $r.N; @{ P = $r.P; N = $r.N; Exists = $c.Exists; Value = $c.Value; Kind = $(if ($c.Exists) { $c.Kind } else { $r.T }) } }
            $script:Backup[$id] = @{ Reg = @($prev); Data = (Get-Date -Format 'dd/MM HH:mm') }
            try { Save-Backup } catch { $script:Backup.Remove($id); throw }   # sem guardar o original, não muda nada
            try { foreach ($r in $t.Reg) { Set-Reg $r.P $r.N $r.V $r.T } }
            catch {
                $m = $_.Exception.Message
                try { Restore-RegOriginal $prev; $script:Backup.Remove($id); Save-Backup } catch { $m += ' Uma parte mudou: use Desfazer para voltar.' }
                throw "o Windows recusou a mudança. $m"
            }
        }
        Log "Aplicado: $($t.Nome) $($t.Aviso)"
    } catch { Log "Erro em $($t.Nome): $($_.Exception.Message)" }
}
function Undo-Tweak($id) {
    $t = $Tweaks | Where-Object { $_.Id -eq $id }
    $b = $script:Backup[$id]
    if (-not $b) { Log "$($t.Nome): nada para desfazer."; return }
    try {
        if ($t.Undo) { & $t.Undo $b.Custom }
        else { Restore-RegOriginal $b.Reg }
        $script:Backup.Remove($id); Save-Backup
        Log "Desfeito: $($t.Nome)"
    } catch { Log "Erro ao desfazer $($t.Nome): $($_.Exception.Message) O valor original continua guardado." }
}

# Hardware para recomendações sob medida
$script:HW = @{ Cpu = ''; Gpu = ''; Notebook = $false }; $script:BootTime = Get-Date
Add-Montar 'hw' {
    try { if ($script:HwAs.AsyncWaitHandle.WaitOne(15000)) { $h = @($script:HwPs.EndInvoke($script:HwAs))[0]; foreach ($k in 'Cpu', 'Gpu', 'Notebook', 'NGpu', 'GpuDrv') { if ($null -ne $h.$k) { $script:HW[$k] = $h.$k } }; if ($h.Boot) { $script:BootTime = $h.Boot }; if ($h.RamVel) { $script:RamVel = $h.RamVel }; if ($null -ne $h.UltBoot) { $script:UltBootMed = $h.UltBoot }; $script:HwPs.Dispose() } } catch {}
    $script:CjPlaca = Get-CjPlaca
}
if ($Bandeja) { Invoke-Montar 'hw' }   # a medição do boot usa a hora em que o Windows ligou
$GrupoJogos = @('hags', 'gamemode', 'gamedvr', 'mouse', 'mmcss', 'power')
$PedeReinicio = @{ hags = 'Agendamento de GPU' }
function Get-TweakRec($t) {
    $r = @{ Rec = [bool]$t.Rec; Tag = $(if ($t.Rec) { 'recomendado' } else { '' }); Extra = '' }
    $gpu = "$($script:HW.Gpu)"; $cpu = "$($script:HW.Cpu)"
    if ($t.Id -eq 'hags') {
        $m = [regex]::Match($gpu, 'RTX\s*(40|50)\d\d')
        if ($m.Success) { $r.Rec = $true; $r.Tag = "recomendado para RTX $($m.Groups[1].Value)"; $r.Extra = 'Necessário para o DLSS 3 Frame Generation.' }
        elseif ($gpu -match 'RTX\s*[23]0\d\d|RX\s*[67]\d\d\d') { $r.Rec = $true; $r.Tag = 'recomendado' }
    }
    if ($t.Id -eq 'power') {
        if ($cpu -match 'X3D') { $r.Rec = $false; $r.Tag = 'opcional neste PC'; $r.Extra = 'Em Ryzen X3D esquenta a CPU com ganho mínimo. O plano Equilibrado já basta.' }
        elseif ($script:HW.Notebook) { $r.Rec = $false; $r.Tag = 'opcional neste PC'; $r.Extra = 'Em notebook gasta mais bateria e esquenta.' }
    }
    $r
}
$script:TweakUi = @{}
function New-TweakRow($t) {
    $rc = Get-TweakRec $t
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,10,0,0'
    $c1 = New-Object Windows.Controls.ColumnDefinition; $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'; $c3 = New-Object Windows.Controls.ColumnDefinition; $c3.Width = '56'
    $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2); $g.ColumnDefinitions.Add($c3)
    $left = New-Object Windows.Controls.StackPanel
    $head = New-Object Windows.Controls.WrapPanel
    $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $t.Nome; $tt.FontSize = 14; $tt.FontWeight = 'SemiBold'; $tt.Margin = '0,0,10,0'; [void]$head.Children.Add($tt)
    $badge = New-Object Windows.Controls.Border; $badge.CornerRadius = 6; $badge.Padding = '8,1'; $badge.Margin = '0,1,8,0'
    $badge.Background = if ($t.Risco -eq 'Baixo') { Brush '#1E3B2C' } else { Brush '#3D3219' }
    $bt = New-Object Windows.Controls.TextBlock; $bt.Text = "risco $($t.Risco.ToLower())"; $bt.FontSize = 11
    $bt.Foreground = if ($t.Risco -eq 'Baixo') { Brush '#3DDC84' } else { Brush '#F5B83D' }
    $badge.Child = $bt; [void]$head.Children.Add($badge)
    if ($rc.Tag) {
        $rb = New-Object Windows.Controls.Border; $rb.CornerRadius = 6; $rb.Padding = '8,1'; $rb.Margin = '0,1,0,0'
        $rb.Background = if ($rc.Rec) { Brush '#1F4F8CFF' } else { Brush '#14FFFFFF' }
        $rt = New-Object Windows.Controls.TextBlock; $rt.Text = $rc.Tag; $rt.FontSize = 11; $rt.Foreground = if ($rc.Rec) { Brush '#7FB0FF' } else { Brush '#C5C5C5' }
        $rb.Child = $rt; [void]$head.Children.Add($rb)
    }
    $d = New-Object Windows.Controls.TextBlock; $d.Text = (($t.Desc + ' ' + $rc.Extra + ' ' + $t.Aviso) -replace '\s+', ' ').Trim(); $d.Style = $win.FindResource('Sub'); $d.Margin = '0,4,12,0'
    [void]$left.Children.Add($head); [void]$left.Children.Add($d)
    $st = New-Object Windows.Controls.TextBlock; $st.VerticalAlignment = 'Center'; $st.FontSize = 11; $st.Foreground = Brush '#FCE100'; $st.Margin = '0,0,10,0'
    [Windows.Controls.Grid]::SetColumn($st, 1)
    $sw = New-Object Windows.Controls.CheckBox; $sw.Style = $win.FindResource('Switch'); $sw.Tag = $t.Id; $sw.VerticalAlignment = 'Center'; $sw.HorizontalAlignment = 'Right'
    $sw.Add_Click({ param($o)
        $id = "$($o.Tag)"
        if ($o.IsChecked) { Apply-Tweak $id }
        elseif ($script:Backup.ContainsKey($id)) { Undo-Tweak $id }
        else { Log 'Este ajuste já estava assim antes do ROdin, então não há valor original para voltar.' }
        if ($PedeReinicio.ContainsKey($id)) { $script:Cfg.ReinicioDesde = (Get-Date).ToString('o'); $script:Cfg.ReinicioItem = $PedeReinicio[$id]; Save-Cfg }
        Refresh-Tweaks
    })
    [Windows.Controls.Grid]::SetColumn($sw, 2)
    [void]$g.Children.Add($left); [void]$g.Children.Add($st); [void]$g.Children.Add($sw)
    $script:TweakUi[$t.Id] = @{ Switch = $sw; Status = $st }
    $g
}
$script:PerfisOtz = [ordered]@{
    'Gamer'        = @{ I = 'E7FC'; Ids = $null }
    'Equilibrado'  = @{ I = 'E9E9'; Ids = @('gamemode', 'gamedvr', 'mouse', 'tips', 'bing') }
    'Notebook na bateria' = @{ I = 'E83F'; Ids = @('gamemode', 'gamedvr', 'tips', 'bing', 'telemetry', 'visual', 'bgapps') }
    'Padrão do Windows' = @{ I = 'E777'; Ids = @() }
}
function Get-PerfilIds([string]$n) { $p = $script:PerfisOtz[$n]; if ($null -eq $p.Ids) { @($Tweaks | Where-Object { (Get-TweakRec $_).Rec } | ForEach-Object { $_.Id }) } else { @($p.Ids) } }
function Build-PerfisOtz {
    $script:WpPerfis.Children.Clear()
    foreach ($n in $script:PerfisOtz.Keys) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Tag = $n; $b.MinHeight = 32; $b.Padding = '12,4'
        $tb = New-Object Windows.Controls.TextBlock
        $r0 = New-Object Windows.Documents.Run([string][char][Convert]::ToInt32($script:PerfisOtz[$n].I, 16)); $r0.FontFamily = $win.FindResource('Icons'); [void]$tb.Inlines.Add($r0)
        [void]$tb.Inlines.Add((New-Object Windows.Documents.Run("  $n"))); $b.Content = $tb
        if ($n -eq $script:PerfilOtz) { $b.BorderBrush = Brush $AccentHex; $b.Foreground = Brush $AccentHex }
        $b.Add_Click({ param($s) $script:PerfilOtz = $s.Tag; Build-PerfisOtz }); [void]$script:WpPerfis.Children.Add($b)
    }
    $ids = Get-PerfilIds $script:PerfilOtz
    $muda = @($Tweaks | Where-Object { ($ids -contains $_.Id) -ne [bool](Test-Tweak $_) }).Count
    $script:BtnPerfil.Content = if ($muda) { "Aplicar perfil $($script:PerfilOtz) ($muda mudança(s))" } else { "Perfil $($script:PerfilOtz) já aplicado" }
    $script:BtnPerfil.IsEnabled = [bool]$muda
}
function Apply-PerfilOtz {
    $ids = Get-PerfilIds $script:PerfilOtz
    $lig = @($Tweaks | Where-Object { $ids -contains $_.Id -and -not (Test-Tweak $_) })
    $des = @($Tweaks | Where-Object { $ids -notcontains $_.Id -and (Test-Tweak $_) -and $script:Backup.ContainsKey($_.Id) })
    $txt = @(); if ($lig.Count) { $txt += 'Ligar:'; $txt += ($lig | ForEach-Object { '• ' + $_.Nome }) }; if ($des.Count) { $txt += 'Voltar ao original:'; $txt += ($des | ForEach-Object { '• ' + $_.Nome }) }
    if (-not $txt.Count) { return }
    if (-not (Confirm (($txt -join "`n") + "`n`nTudo pode ser desfeito na Central Desfazer.") -Titulo "Perfil $($script:PerfilOtz)" -Botao 'Aplicar')) { return }
    foreach ($t in $lig) { Apply-Tweak $t.Id; if ($PedeReinicio.ContainsKey($t.Id)) { $script:Cfg.ReinicioDesde = (Get-Date).ToString('o'); $script:Cfg.ReinicioItem = $PedeReinicio[$t.Id]; Save-Cfg } }
    foreach ($t in $des) { Undo-Tweak $t.Id }
    Refresh-Tweaks; Build-PerfisOtz
}
function Build-Tweaks {
    $spTweaks.Children.Clear()
    # Perfis prontos
    $pc = New-Object Windows.Controls.Border; $pc.Style = $win.FindResource('Card')
    $pd = New-Object Windows.Controls.DockPanel
    $script:BtnPerfil = New-Object Windows.Controls.Button; $script:BtnPerfil.Content = 'Aplicar perfil'; $script:BtnPerfil.Margin = '12,0,0,0'; $script:BtnPerfil.VerticalAlignment = 'Center'
    $script:BtnPerfil.Add_Click({ Apply-PerfilOtz }); [Windows.Controls.DockPanel]::SetDock($script:BtnPerfil, 'Right'); [void]$pd.Children.Add($script:BtnPerfil)
    $pt = New-Object Windows.Controls.StackPanel; $pt.VerticalAlignment = 'Center'
    $h1 = New-Object Windows.Controls.TextBlock; $h1.Text = 'Escolha um perfil'; $h1.Style = $win.FindResource('H2'); $h1.Margin = '0'; [void]$pt.Children.Add($h1)
    $h2 = New-Object Windows.Controls.TextBlock; $h2.Text = 'Aplica um conjunto pronto. Dá para ajustar item por item nas outras abas.'; $h2.Style = $win.FindResource('Sub'); $h2.FontSize = 12; [void]$pt.Children.Add($h2)
    $script:WpPerfis = New-Object Windows.Controls.WrapPanel; $script:WpPerfis.Margin = '0,8,0,0'; [void]$pt.Children.Add($script:WpPerfis)
    [void]$pd.Children.Add($pt); $pc.Child = $pd
    # cada grupo de ajustes numa aba, para não virar uma lista comprida
    $wpG = New-Object Windows.Controls.WrapPanel; $wpG.Margin = '0,0,0,12'; [void]$spTweaks.Children.Add($wpG); $abas = @()
    if (-not $script:PerfilOtz) { $script:PerfilOtz = 'Gamer' }
    Build-PerfisOtz
    foreach ($grp in @(@('Jogos e desempenho', { $GrupoJogos -contains $_.Id }), @('Privacidade e anúncios', { $_.Id -in @('tips', 'bing', 'telemetry') }), @('Visual e segundo plano', { $GrupoJogos -notcontains $_.Id -and $_.Id -notin @('tips', 'bing', 'telemetry') }))) {
        $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card')
        $sp = New-Object Windows.Controls.StackPanel
        $h = New-Object Windows.Controls.TextBlock; $h.Text = $grp[0]; $h.Style = $win.FindResource('H2'); $h.Margin = '0'; [void]$sp.Children.Add($h)
        $lista = @($Tweaks | Where-Object $grp[1])
        if ($grp[0] -eq 'Jogos e desempenho') { $lista = @($GrupoJogos | ForEach-Object { $id = $_; $Tweaks | Where-Object { $_.Id -eq $id } }) }
        foreach ($t in $lista) { [void]$sp.Children.Add((New-TweakRow $t)) }
        $card.Child = $sp; [void]$spTweaks.Children.Add($card); $abas += , @($grp[0], $card)
    }
    [void]$spTweaks.Children.Add($pc); $abas += , @('Perfis prontos', $pc); New-SubAbas $wpG $abas ''
    $cs = ("$($script:HW.Cpu)" -replace '\s*\d+-Core Processor', '' -replace '\(R\)|\(TM\)|CPU', '' -replace '\s+', ' ').Trim()
    $gs = ("$($script:HW.Gpu)" -replace 'NVIDIA GeForce |AMD Radeon |\(R\)', '').Trim()
    $tOtzHw.Text = "Recomendações feitas para o seu PC: $cs e $gs"
}
function Refresh-Tweaks {
    Invoke-Montar 'hw'; Invoke-Montar 'pOtimizar'
    $on = 0; $pend = 0
    foreach ($t in $Tweaks) {
        $ui = $script:TweakUi[$t.Id]; if (-not $ui) { continue }
        $a = Test-Tweak $t; $ui.Switch.IsChecked = $a
        if ($a) { $on++ } elseif ((Get-TweakRec $t).Rec) { $pend++ }
        $ui.Status.Text = if ($a) { 'aplicado' } else { 'não aplicado' }; $ui.Status.Foreground = if ($a) { Brush '#86EFAC' } else { Brush '#9A9AA5' }
    }
    $tOtzResumo.Text = "$on de $($Tweaks.Count) ajustes ativos"
    $btnAplicarRec.Content = if ($pend) { "Aplicar recomendados ($pend)" } else { 'Recomendados aplicados' }
    $btnAplicarRec.IsEnabled = [bool]$pend
    $rd = $null; try { if ($script:Cfg.ReinicioDesde) { $rd = [datetime]::Parse("$($script:Cfg.ReinicioDesde)") } } catch {}
    if ($rd -and $script:BootTime -gt $rd) { $script:Cfg.ReinicioDesde = $null; $script:Cfg.ReinicioItem = $null; Save-Cfg; $rd = $null }
    if ($rd) {
        $bdReinicio.Visibility = 'Visible'; $rReinicio.Text = "  Reinicie o PC para concluir: $($script:Cfg.ReinicioItem)"
        foreach ($k in $PedeReinicio.Keys) { if ($script:TweakUi[$k]) { $script:TweakUi[$k].Status.Text = 'reinício pendente' } }
    } else { $bdReinicio.Visibility = 'Collapsed' }
    if ($script:WpPerfis) { try { Build-PerfisOtz } catch {} }
}
$btnAplicarRec.Add_Click({
    $alvo = @($Tweaks | Where-Object { (Get-TweakRec $_).Rec -and -not (Test-Tweak $_) })
    if (-not $alvo.Count) { return }
    $names = ($alvo | ForEach-Object { '• ' + $_.Nome }) -join "`n"
    if (Confirm "Aplicar os ajustes recomendados para o seu PC?`n`n$names`n`nTudo pode ser desfeito depois.") {
        foreach ($t in $alvo) { Apply-Tweak $t.Id; if ($PedeReinicio.ContainsKey($t.Id)) { $script:Cfg.ReinicioDesde = (Get-Date).ToString('o'); $script:Cfg.ReinicioItem = $PedeReinicio[$t.Id]; Save-Cfg } }
        Refresh-Tweaks
    }
})
# ---------------------------------------------------------------- Central Desfazer: tudo o que o ROdin mudou, com o valor original
function Add-Mudanca([string]$Area, [string]$Nome, [string]$De, [string]$Para, [string]$Tipo, $Ref) {
    if (-not $script:Cfg) { return }
    $l = New-Object System.Collections.ArrayList
    foreach ($m in @($script:Cfg.Mudancas)) { if ($m) { [void]$l.Add($m) } }
    [void]$l.Add([pscustomobject]@{ Area = $Area; Nome = $Nome; De = $De; Para = $Para; Tipo = $Tipo; Ref = $Ref; Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Id = [guid]::NewGuid().ToString('N') })
    while ($l.Count -gt 200) { $l.RemoveAt(0) }
    $script:Cfg.Mudancas = @($l); Save-Cfg
}
function Remove-Mudanca([string]$id) { $script:Cfg.Mudancas = @(@($script:Cfg.Mudancas) | Where-Object { $_ -and $_.Id -ne $id }); Save-Cfg }
function Undo-Mudanca($m) {
    switch ($m.Tipo) {
        'iniloja' { if (-not (Undo-InLoja ([string]$m.Ref))) { return } }
        'startup' { if (-not (Undo-Inicio $m.Ref)) { return } }
        'iniciorem' { if (-not (Undo-InRemovido ([string]$m.Ref))) { return } }
        'dns' { Get-NetAdapter -Physical | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses }; ipconfig /flushdns | Out-Null; Log 'DNS voltou para o automático.' }
        'app' { Start-Process "ms-windows-store://search/?query=$([uri]::EscapeDataString(($m.Nome -replace ' removido$', '')))"; Log "Abrindo a Microsoft Store para reinstalar: $($m.Nome -replace ' removido$', '')"; return }
        'cfgjogo' { if (-not (Undo-CfgJogo ([string]$m.Ref))) { return } }
        'nvidia' { if (-not (Undo-Nvidia ([string]$m.Ref))) { return } }
        'aparelho' { if (-not (Undo-Aparelho ([string]$m.Ref))) { return } }
        'cmd' { & cmd.exe /c ([string]$m.Ref) | Out-Null; Log "Desfeito: $($m.Nome)" }
        default { Log "Não sei desfazer isto sozinho: $($m.Nome)"; return }
    }
    Remove-Mudanca $m.Id
}
function Show-CentralDesfazer {
    $dw = New-Object Windows.Window; $dw.Title = 'ROdin: Central Desfazer'; $dw.Width = 760; $dw.Height = 600; $dw.Owner = $win; $dw.WindowStartupLocation = 'CenterOwner'
    $dw.Background = Brush $script:TemaBg; $dw.Foreground = Brush '#FFFFFF'; $dw.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Text, Segoe UI')
    $dw.Add_SourceInitialized({ param($o) try { [OdinNative.Win]::DarkTitle((New-Object System.Windows.Interop.WindowInteropHelper($o)).Handle) } catch {} })
    $dk = New-Object Windows.Controls.DockPanel; $dk.Margin = '24,18,24,18'
    $hd = New-Object Windows.Controls.StackPanel; [Windows.Controls.DockPanel]::SetDock($hd, 'Top')
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = 'Central Desfazer'; $t1.FontSize = 24; $t1.FontWeight = 'Bold'; [void]$hd.Children.Add($t1)
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = 'Tudo o que o ROdin mudou no seu PC, com o valor de antes. Desfaça item por item.'; $t2.Foreground = Brush '#B9B9C2'; $t2.Margin = '0,2,0,12'; [void]$hd.Children.Add($t2)
    $script:CdFiltros = New-Object Windows.Controls.WrapPanel; $script:CdFiltros.Margin = '0,0,0,8'; [void]$hd.Children.Add($script:CdFiltros)
    [void]$dk.Children.Add($hd)
    $rod = New-Object Windows.Controls.TextBlock; $rod.Text = 'Antes de mudanças grandes o ROdin também cria um ponto de restauração (veja em Reparo e segurança).'; $rod.Foreground = Brush '#9A9AA5'; $rod.FontSize = 12; $rod.Margin = '0,10,0,0'; $rod.TextWrapping = 'Wrap'
    [Windows.Controls.DockPanel]::SetDock($rod, 'Bottom'); [void]$dk.Children.Add($rod)
    $sv = New-Object Windows.Controls.ScrollViewer; $sv.VerticalScrollBarVisibility = 'Auto'
    $script:CdLista = New-Object Windows.Controls.StackPanel; $sv.Content = $script:CdLista; [void]$dk.Children.Add($sv)
    $dw.Content = $dk; $script:CdArea = 'Tudo'
    Fill-CentralDesfazer
    [void]$dw.ShowDialog()
}
function Get-CdItens {
    $it = New-Object System.Collections.ArrayList
    foreach ($id in @($script:Backup.Keys)) {
        $tw = $Tweaks | Where-Object { $_.Id -eq $id }; if (-not $tw) { continue }
        $b = $script:Backup[$id]; $dt = if ($b.Data) { "$($b.Data)" } else { '' }
        [void]$it.Add(@{ Area = 'Otimizar'; Nome = $tw.Nome; Detalhe = $(if ($dt) { "aplicado em $dt" } else { 'aplicado pelo ROdin' }); Desfazer = { param($x) Undo-Tweak $x.Ref; Refresh-Tweaks }; Ref = $id; Botao = 'Desfazer' })
    }
    foreach ($p in @($script:Perfis.Values)) {
        foreach ($o in @(@('Partida', 'Modo Partida automático'), @('Gpu', 'placa de vídeo dedicada'), @('Prio', 'prioridade alta de CPU'), @('Fso', 'otimizações de tela cheia desligadas'))) {
            if ($p[$o[0]]) { [void]$it.Add(@{ Area = 'Jogos'; Nome = "$($p.Nome): $($o[1])"; Detalhe = 'só neste jogo'; Desfazer = { param($x) Set-PerfilOpcao ([pscustomobject]$script:Perfis[$x.Ref.Id]) $x.Ref.K $false }; Ref = @{ Id = $p.Id; K = $o[0] }; Botao = 'Desfazer' }) }
        }
    }
    foreach ($m in @(@($script:Cfg.Mudancas) | Where-Object { $_ })) {
        [void]$it.Add(@{ Area = $m.Area; Nome = $m.Nome; Detalhe = "$($m.De) → $($m.Para) · $($m.Data)"; Desfazer = { param($x) Undo-Mudanca $x.Ref }; Ref = $m; Botao = $(if ($m.Tipo -eq 'app') { 'Abrir na Store' } else { 'Desfazer' }) })
    }
    , $it
}
function Fill-CentralDesfazer {
    $itens = Get-CdItens
    $script:CdFiltros.Children.Clear()
    $areas = @('Tudo') + @($itens | ForEach-Object { $_.Area } | Sort-Object -Unique)
    foreach ($a in $areas) {
        $n = if ($a -eq 'Tudo') { $itens.Count } else { @($itens | Where-Object { $_.Area -eq $a }).Count }
        $b = New-Object Windows.Controls.Button; $b.Content = "$a ($n)"; $b.Tag = $a; $b.Style = $win.FindResource('Ghost'); $b.MinHeight = 30; $b.Padding = '12,3'
        if ($a -eq $script:CdArea) { $b.BorderBrush = Brush $AccentHex; $b.Foreground = Brush $AccentHex }
        $b.Add_Click({ param($s) $script:CdArea = $s.Tag; Fill-CentralDesfazer }); [void]$script:CdFiltros.Children.Add($b)
    }
    $script:CdLista.Children.Clear()
    $vis = @($itens | Where-Object { $script:CdArea -eq 'Tudo' -or $_.Area -eq $script:CdArea })
    if (-not $vis.Count) { $e = New-Object Windows.Controls.TextBlock; $e.Text = 'Nada para desfazer: o ROdin ainda não mudou nada aqui.'; $e.Foreground = Brush '#9A9AA5'; $e.Margin = '0,20,0,0'; [void]$script:CdLista.Children.Add($e); return }
    foreach ($x in $vis) {
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#1E1E22'; $bd.BorderBrush = Brush '#2A2A30'; $bd.BorderThickness = 1; $bd.CornerRadius = 10; $bd.Padding = '14,10'; $bd.Margin = '0,0,0,8'
        $dp = New-Object Windows.Controls.DockPanel
        $bt = New-Object Windows.Controls.Button; $bt.Content = $x.Botao; $bt.Style = $win.FindResource('Ghost'); $bt.Margin = '10,0,0,0'; $bt.VerticalAlignment = 'Center'; $bt.Tag = $x
        $bt.Add_Click({ param($s) $xx = $s.Tag; if (Confirm "Desfazer: $($xx.Nome)?" -Titulo 'Central Desfazer' -Botao 'Desfazer') { & $xx.Desfazer $xx; Fill-CentralDesfazer } })
        [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$dp.Children.Add($bt)
        $sp = New-Object Windows.Controls.StackPanel
        $l1 = New-Object Windows.Controls.TextBlock; $r1 = New-Object Windows.Documents.Run($x.Nome); $r1.FontWeight = 'SemiBold'; [void]$l1.Inlines.Add($r1)
        $r2 = New-Object Windows.Documents.Run("   $($x.Area)"); $r2.Foreground = Brush '#9A9AA5'; $r2.FontSize = 12; [void]$l1.Inlines.Add($r2); [void]$sp.Children.Add($l1)
        $l2 = New-Object Windows.Controls.TextBlock; $l2.Text = $x.Detalhe; $l2.Foreground = Brush '#9A9AA5'; $l2.FontSize = 12; [void]$sp.Children.Add($l2)
        [void]$dp.Children.Add($sp); $bd.Child = $dp; [void]$script:CdLista.Children.Add($bd)
    }
}
$btnCentralDesfazer.Add_Click({ Show-CentralDesfazer })
$btnDesfazerTudo.Add_Click({
    if (Confirm 'Desfazer todos os ajustes feitos pelo ROdin e voltar aos valores originais?') {
        foreach ($id in @($script:Backup.Keys)) { Undo-Tweak $id }
        Refresh-Tweaks
    }
})
$btnReiniciar.Add_Click({ if (Confirm 'Reiniciar o PC agora? Salve o que estiver aberto antes.') { shutdown.exe /r /t 10 /c "ROdin: reiniciando para concluir os ajustes" } })
$btnMedir.Add_Click({ Go-Page 'pDesempenho'; Log 'Rode o benchmark agora, aplique os ajustes e rode de novo. O histórico do benchmark mostra a diferença.' })
# Abas da Central de jogos: a mesma barra em cada uma das páginas que ficam dentro dela
$script:CjBarras = @{}
function Update-CjBarra {
    foreach ($pg in $script:CjBarras.Keys) {
        $w = $script:CjBarras[$pg]; $w.Children.Clear(); $at = if ($pg -eq 'pOtimizar') { if ($script:OtzTab -eq 'Sistema') { 'sis' } elseif ($script:OtzTab -eq 'Loadouts') { 'load' } else { 'jogos' } } else { $pg }
        foreach ($x in @(@('jogos', 'E7FC', 'Meus jogos'), @('pPartida', 'E768', 'Modo Partida'), @('pOverlay', 'E890', 'Overlay'), @('pDesempenho', 'E9D9', 'Desempenho'), @('sis', 'E770', 'Ajustes do Windows'), @('load', 'E734', 'Loadouts'))) {
            $b = New-Object Windows.Controls.Button; $b.Tag = $x[0]; $b.Margin = '0'; $b.MinHeight = 36; $b.Padding = '16,6'; $tb = New-Object Windows.Controls.TextBlock; $r0 = New-Object Windows.Documents.Run([string][char][Convert]::ToInt32($x[1], 16)); $r0.FontFamily = $win.FindResource('Icons'); [void]$tb.Inlines.Add($r0); [void]$tb.Inlines.Add((New-Object Windows.Documents.Run("  $($x[2])"))); $b.Content = $tb
            if ($x[0] -eq $at) { $b.Style = $win.FindResource('Ghost'); $b.FontWeight = 'SemiBold'; $b.Background = Brush $AccentSel; $b.BorderBrush = Brush $AccentHex; $r0.Foreground = Brush $AccentHex } else { $b.Style = $win.FindResource('IconBtn'); $b.FontFamily = $win.FontFamily; $b.FontSize = 14; $b.Foreground = Brush '#B9B9C2' }
            $b.Add_Click({ param($s) switch ([string]$s.Tag) { 'jogos' { if ($pOtimizar.Visibility -eq 'Visible' -and $script:OtzTab -eq 'Jogos') { Set-CjVista 'lista'; Show-Jogos } else { Go-Page 'pOtimizar'; Set-OtzTab 'Jogos' } } 'sis' { Go-Page 'pOtimizar'; Set-OtzTab 'Sistema' } 'load' { Go-Page 'pOtimizar'; Set-OtzTab 'Loadouts' } default { Go-Page ([string]$s.Tag) } } }); [void]$w.Children.Add($b)
        }
    }
}
foreach ($pg in $pOtimizar, $pPartida, $pOverlay, $pDesempenho) {
    $bd = New-Object Windows.Controls.Border; $bd.HorizontalAlignment = 'Left'; $bd.Background = Brush '#26262B'; $bd.BorderBrush = Brush '#2E2E34'; $bd.BorderThickness = 1; $bd.CornerRadius = 12; $bd.Padding = 4; $bd.Margin = '0,0,0,14'
    $w = New-Object Windows.Controls.WrapPanel; $bd.Child = $w; $script:CjBarras[$pg.Name] = $w; $pg.Content.Children.Insert($(if ($pg.Name -eq 'pOtimizar') { 1 } else { 2 }), $bd)
}
Update-CjBarra
function Set-OtzTab([string]$t) {
    $spOtzLoad.Visibility = if ($t -eq 'Loadouts') { 'Visible' } else { 'Collapsed' }
    if ($t -eq 'Loadouts') { $spOtzJogos.Visibility = $spOtzSistema.Visibility = 'Collapsed'; $tOtzSub.Text = 'As armas meta do Call of Duty, com vantagens e equipamento.'; $script:OtzTab = $t; Update-CjBarra; Show-Loadouts; return }
    $j = $t -eq 'Jogos'
    $spOtzJogos.Visibility = if ($j) { 'Visible' } else { 'Collapsed' }
    $spOtzSistema.Visibility = if ($j) { 'Collapsed' } else { 'Visible' }
    if ($j) { $btnOtzSistema.Style = $win.FindResource('Ghost'); $btnOtzJogos.ClearValue([Windows.FrameworkElement]::StyleProperty) }
    else { $btnOtzJogos.Style = $win.FindResource('Ghost'); $btnOtzSistema.ClearValue([Windows.FrameworkElement]::StyleProperty) }
    $tOtzSub.Text = if ($j) { 'Escolha um jogo para ver o que está certo, o que pode melhorar e por quê.' } else { 'Cada ajuste mostra o nível de risco e pode ser desfeito. O valor original fica salvo na Central Desfazer.' }
    $script:OtzTab = $t; Update-CjBarra; if ($j -and -not $script:CjPronta) { Show-Jogos } elseif ($j -and $script:CjVista -eq 'jogo' -and $script:JogoSel) { Show-Jogo $script:JogoSel }
}
$btnOtzSistema.Add_Click({ Set-OtzTab 'Sistema' })
$btnOtzJogos.Add_Click({ if ($script:OtzTab -eq 'Jogos') { Set-CjVista 'lista'; Show-Jogos } else { Set-OtzTab 'Jogos' } })

# fim: Otimizar

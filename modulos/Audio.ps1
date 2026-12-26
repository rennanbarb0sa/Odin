# ROdin - Áudio do jogo por dentro (MW4): lê e muda os volumes e as opções de som que o próprio menu grava (1.2.49)
# Mesma proteção do vídeo: jogo fechado, só o que o arquivo diz aceitar, cópia, conferência e Desfazer. Depois confere se o jogo aceitou.

# >>> audio
# T: v = volume (0 a 100 na tela, 0.0 a 1.0 no arquivo), b = liga/desliga. P, E, I = Ouvir passos, Equilibrado, Imersivo
$script:AuMw4 = @(
    @{ K = 'Volume'; N = 'Volume geral do jogo'; X = 'Tudo junto'; T = 'v' }
    @{ K = 'EffectsVolume'; N = 'Efeitos'; X = 'Passos, tiros e explosões'; T = 'v'; P = '100'; E = '90'; I = '100' }
    @{ K = 'VoiceVolume'; N = 'Vozes'; X = 'Personagens e locutor'; T = 'v'; P = '20'; E = '40'; I = '100' }
    @{ K = 'MusicVolume'; N = 'Música'; X = 'Menu e partida'; T = 'v'; P = '0'; E = '10'; I = '70' }
    @{ K = 'HitMarkersVolume'; N = 'Marcador de acerto'; X = 'O estalo quando você acerta'; T = 'v'; P = '55'; E = '70'; I = '80' }
    @{ K = 'CinematicVolume'; N = 'Cenas'; X = 'Vídeos da campanha'; T = 'v'; I = '100' }
    @{ K = 'WarTracksVolume'; N = 'Faixas de guerra'; X = 'Música dos veículos'; T = 'v'; P = '0'; E = '20'; I = '100' }
    @{ K = 'ImmerseSpatialAudio'; N = 'Modo Fones de Ouvido Aprimorado'; X = 'Mostra de onde vem o som. Só para fone'; T = 'b' }
    @{ K = 'AltShellShock'; N = 'Reduz o som de zumbido'; X = 'Tira o apito depois da explosão'; T = 'b'; P = '1'; E = '1'; I = '0' }
    @{ K = 'MonoSound'; N = 'Áudio mono'; X = 'Ligado, você perde a direção dos passos'; T = 'b'; P = '0'; E = '0'; I = '0' }
    @{ K = 'MuteAudioWhileOutOfFocus'; N = 'Silenciar jogo quando minimizado'; X = 'Sem som quando você sai com Alt+Tab'; T = 'b' }
    @{ K = 'MuteLicensedMusic'; N = 'Silenciar músicas licenciadas'; X = 'Para quem grava ou transmite'; T = 'b' }
)
$script:AuMix = @{ headphones_rex = 'Fones de ouvido' }   # só o que foi visto no jogo; outro valor aparece como está
# O volume fica em dois arquivos: o da conta (perfil), que manda, e o do PC (cod). Muda os dois
function Get-AuItens($T) {
    $ic = [Globalization.CultureInfo]::InvariantCulture
    foreach ($o in $script:AuMw4) {
        $par = @(foreach ($a in 'perfil', 'cod') { if ($T[$a]) { $l = Get-CgCodLinha $T[$a] "$($o.K)@0"; if ($l) { @{ Arq = $a; Chave = "$($o.K)@0"; Bruto = $l.Groups[2].Value } } } }); if (-not $par.Count) { continue }
        $b = $par[0].Bruto; $x = $o.Clone(); $x.Par = $par
        if ($o.T -eq 'v') { $n = 0.0; if (-not [double]::TryParse($b, 'Float', $ic, [ref]$n) -or $n -lt 0 -or $n -gt 1) { continue }; $x.Hoje = "$([int][math]::Round(100 * $n))" } elseif ($b -match '^(true|false)$') { $x.Hoje = $(if ($b -eq 'true') { '1' } else { '0' }) } else { continue }
        $x
    }
}
function ConvertTo-AuBruto($O, [string]$V) { if ($O.T -eq 'b') { if ($V -eq '1') { 'true' } else { 'false' } } else { ([math]::Max(0, [math]::Min(100, [int]$V)) / 100.0).ToString('F6', [Globalization.CultureInfo]::InvariantCulture) } }
function Get-AuPre($Itens, [string]$P) { $n = @{}; foreach ($i in $Itens) { $n[$i.K] = if ($P -and $null -ne $i[$P]) { [string]$i[$P] } else { $i.Hoje } }; $n }
function Get-AuMud($Itens, $Novo) { @($Itens | Where-Object { $null -ne $Novo[$_.K] -and "$($Novo[$_.K])" -ne "$($_.Hoje)" }) }
function Get-AuM($Mud, $Novo) { @(foreach ($i in $Mud) { foreach ($p in $i.Par) { @{ K = $i.K; Arq = $p.Arq; Chave = $p.Chave; Bruto = (ConvertTo-AuBruto $i "$($Novo[$i.K])"); Auto = $null } } }) }
function Get-AuMix([string]$T) { $v = Get-CgCod $T 'AudioMixPreset@0'; if (-not $v) { '' } elseif ($script:AuMix[$v]) { $script:AuMix[$v] } else { $v } }
# depois que o jogo gravou o arquivo de novo: ficou como o ROdin deixou, voltou ao de antes, ou a pessoa mudou no menu? $V = @{ K; Novo; Antes } em valor de tela
function Test-AuAceito($Itens, $V) {
    $h = @{}; foreach ($i in $Itens) { $h[$i.K] = $i.Hoje }; $ok = 0; $vo = @(); foreach ($x in $V) { if ("$($h[$x.K])" -eq "$($x.Novo)") { $ok++ } elseif ("$($h[$x.K])" -eq "$($x.Antes)") { $vo += $x.K } }
    @{ R = $(if ($vo.Count) { 'voltou' } elseif ($ok) { 'ok' } else { 'mudou' }); Voltou = $vo }
}
function Get-AuFone([string]$Nome) { if ($Nome -match '(?i)\bG ?\d{3}\b|\bPRO X\b|logitech|astro') { 'logitech' } elseif ($Nome -match '(?i)headset|headphone|\bfone|\bear|\bbuds|hyperx|arctis|razer|jbl|corsair') { 'fone' } elseif ($Nome) { 'outro' } else { '' } }
# >>> audio-fim

$script:CgVis = 'video'; $script:AuE = $null; $script:AuSom = $null; $script:AuUi = $null
# a ficha de vídeo do MW4 mais o arquivo da conta que jogou por último
function Get-AuFicha($j) {
    $f = Get-CgFicha $j; if (-not $f -or $f.Erro -or $f.Proc -ne 'cod') { return $null }; $r = Split-Path $f.Arqs.cod
    $p = @(Get-ChildItem -LiteralPath $r -Directory -EA SilentlyContinue | ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName 'g.cod26.1.0.l.txt') -EA SilentlyContinue } | Sort-Object LastWriteTime -Descending)[0]; if (-not $p) { return $null }
    $g = $f.Clone(); $g.Raiz = @{ cod = $f.Raiz.cod; perfil = $f.Raiz.cod }; $g.Arqs = @{ cod = $f.Arqs.cod; perfil = $p.FullName }; $g
}
# o jogo gravou depois da última mudança? Confere uma vez só
function Test-AuJogo($j) {
    $w = $script:Cfg.AuEspera; if (-not $w -or "$($w.Id)" -ne "$($j.Id)") { return }; $f = Get-AuFicha $j; if (-not $f) { return }
    if ((Get-Item -LiteralPath $f.Arqs.perfil).LastWriteTime -le ([datetime]$w.Quando).AddSeconds(5)) { return }
    $r = Test-AuAceito @(Get-AuItens (Read-CgFicha $f)) @($w.V); $script:Cfg.AuEspera = $null; $script:Cfg.AuVoltou = $(if ($r.R -eq 'voltou') { @($r.Voltou) } else { @() }); $script:Cfg.AuAceito = $r.R -eq 'ok'; Save-Cfg
    if ($r.R -eq 'voltou') { Log 'Áudio do MW4: o jogo voltou os valores de antes.'; Notify 'O MW4 não aceitou o áudio' 'Os volumes voltaram. Mude no menu do jogo; a aba Áudio mostra os valores.' } elseif ($r.R -eq 'ok') { Log 'Áudio do MW4: conferido, o jogo manteve os valores.' }
}
$jobSom = {   # saída padrão do Windows, som espacial e G HUB. Só leitura
    $r = @{ Nome = ''; Esp = ''; Hub = '' }
    try {
        $id = [Windows.Media.Devices.MediaDevice, Windows.Media.Devices, ContentType = WindowsRuntime]::GetDefaultAudioRenderId([Windows.Media.Devices.AudioDeviceRole, Windows.Media.Devices, ContentType = WindowsRuntime]::Default)
        if ($id -match '\{0\.0\.0\.[0-9a-f]+\}\.(\{[0-9a-fA-F-]{36}\})') { $p = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render\$($Matches[1])\Properties" -EA SilentlyContinue; $r.Nome = "$($p.'{b3f8fa53-0004-438e-9003-51a46e139bfc},6')"; if (-not $r.Nome) { $r.Nome = "$($p.'{a45c254e-df1c-4efd-8020-67d146a850e0},2')" }
            try { $s = "$([Windows.Media.Audio.SpatialAudioDeviceConfiguration, Windows.Media.Audio, ContentType = WindowsRuntime]::GetForDeviceId($id).ActiveSpatialAudioFormat)"; $r.Esp = if (-not $s -or $s -eq '{00000000-0000-0000-0000-000000000000}') { 'desligado' } else { 'ligado' } } catch {} }
    } catch {}
    foreach ($x in "$env:ProgramFiles\LGHUB\lghub.exe", "$env:ProgramFiles\LGHUB\system_tray\lghub_system_tray.exe") { if (-not $r.Hub -and (Test-Path -LiteralPath $x)) { $r.Hub = $x } }; Send 'SomPronto' $r
}
$Handlers['SomPronto'] = { param($v) $script:AuSom = $v; if ($script:CgVis -eq 'audio' -and $script:AuUi -and $spJogo.IsVisible) { Show-AuFone } }

# ---------------------------------------------------------------- Tela
function New-CgVista {   # Vídeo | Áudio
    $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,0,0,10'; foreach ($a in @('video', 'Vídeo'), @('audio', 'Áudio')) { $b = New-CjBtn $a[1] $(if ($script:CgVis -eq $a[0]) { '' } else { 'Ghost' }) $a[0] { param($s) $script:CgVis = [string]$s.Tag; Show-Jogo $script:JogoSel }; $b.Margin = '0,0,8,0'; $b.MinHeight = 32; $b.Padding = '16,4'; [void]$w.Children.Add($b) }; $w
}
function New-AuSlider([string]$K, [int]$V) {
    if (-not $script:AuEstilo) { $script:AuEstilo = [Windows.Markup.XamlReader]::Parse(@"
<Style xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="Slider"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Slider"><Grid MinHeight="22" Background="Transparent"><Border Height="6" CornerRadius="3" Background="#33FFFFFF" VerticalAlignment="Center" Margin="2,0"/>
<Track x:Name="PART_Track"><Track.DecreaseRepeatButton><RepeatButton Command="Slider.DecreaseLarge" Focusable="False"><RepeatButton.Template><ControlTemplate TargetType="RepeatButton"><Grid Background="Transparent"><Border Height="6" CornerRadius="3" Background="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Slider}}" VerticalAlignment="Center" Margin="2,0,-6,0"/></Grid></ControlTemplate></RepeatButton.Template></RepeatButton></Track.DecreaseRepeatButton>
<Track.IncreaseRepeatButton><RepeatButton Command="Slider.IncreaseLarge" Focusable="False"><RepeatButton.Template><ControlTemplate TargetType="RepeatButton"><Border Background="Transparent"/></ControlTemplate></RepeatButton.Template></RepeatButton></Track.IncreaseRepeatButton>
<Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Ellipse Width="16" Height="16" Fill="White"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track></Grid></ControlTemplate></Setter.Value></Setter></Style>
"@) }
    $s = New-Object Windows.Controls.Slider; $s.Style = $script:AuEstilo; $s.Minimum = 0; $s.Maximum = 100; $s.SmallChange = 1; $s.LargeChange = 5; $s.IsMoveToPointEnabled = $true; $s.TickFrequency = 1; $s.IsSnapToTickEnabled = $true; $s.Value = $V; $s.Tag = $K; $s.Cursor = 'Hand'; $s.VerticalAlignment = 'Center'
    $s.Add_ValueChanged({ param($o) $script:AuE.Novo[[string]$o.Tag] = "$([int]$o.Value)"; if (-not $script:AuUi.Mudo) { Set-AuPre 'meu' } }); $s
}
function Set-AuPre([string]$P) { $e = $script:AuE; $e.Pre = $P; Update-AuTela }
function Update-AuTela {   # atualiza cores, números e botões sem redesenhar (o dedo pode estar no controle)
    $e = $script:AuE; $u = $script:AuUi; if (-not $u) { return }
    foreach ($i in $e.It) { $r = $u.L[$i.K]; if (-not $r) { continue }; $v = "$($e.Novo[$i.K])"; $m = $v -ne $i.Hoje; $r.N.Foreground = Brush $(if ($m) { '#F5B83D' } else { '#FFFFFF' }); if ($i.T -eq 'v') { $r.V.Text = $v; $r.H.Text = $(if ($m) { "hoje $($i.Hoje)" } else { '' }); $r.C.Foreground = Brush $(if ($m) { '#F5B83D' } else { $AccentHex }) } }
    foreach ($k in $u.P.Keys) { $on = $k -eq $e.Pre; $u.P[$k].B.BorderBrush = Brush $(if ($on) { $AccentHex } else { '#2E2E34' }); $u.P[$k].T.Foreground = Brush $(if ($on) { $AccentHex } else { '#FFFFFF' }) }
    $n = @(Get-AuMud $e.It $e.Novo).Count; $ab = Test-CgAberto $e.F; $tr = @($script:Cfg.AuVoltou | Where-Object { $_ }).Count -gt 0; $u.Selo.Child = (New-CjSelo $(if ($n) { "$n mudança$(if ($n -gt 1) { 's' })" } else { 'igual ao jogo' }) $(if ($n) { 'aviso' } else { 'neutro' })); $u.Apl.Content = $(if ($n) { "Aplicar $n mudança$(if ($n -gt 1) { 's' })" } else { 'Aplicar' }); $u.Apl.IsEnabled = $n -gt 0 -and -not $ab -and -not $tr; $u.Des.IsEnabled = $n -gt 0
    $u.Rod.Text = $(if ($tr) { 'Mude estes valores no menu do jogo, em Áudio.' } elseif ($ab) { 'O MW4 está aberto. Feche o jogo para aplicar.' } else { 'Vale na próxima vez que o jogo abrir. O que está hoje fica guardado para o Desfazer.' }); $u.Rod.Foreground = Brush $(if ($ab -or $tr) { '#F5B83D' } else { '#9A9AA5' }); $u.Fec.Visibility = $(if ($ab) { 'Visible' } else { 'Collapsed' })
}
function Set-AuValores([string]$P) { $e = $script:AuE; $u = $script:AuUi; $e.Novo = Get-AuPre $e.It $(if ($P -eq 'hoje') { '' } else { $P }); $u.Mudo = $true; foreach ($i in $e.It) { $c = $u.L[$i.K].C; if ($i.T -eq 'v') { $c.Value = [double]$e.Novo[$i.K] } else { $c.IsChecked = "$($e.Novo[$i.K])" -eq '1' } }; $u.Mudo = $false; Set-AuPre $P }
function Show-AuAba($j, $f) {
    try { Test-AuJogo $j } catch { Log "Áudio do MW4: $($_.Exception.Message)" }; $t = Read-CgFicha $f; $it = @(Get-AuItens $t); if (-not $it.Count) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Não reconheci as opções de som deste jogo. Pode ter mudado numa atualização. Não mexi em nada.' 14 '#F5B83D')); [void]$spJogo.Children.Add($c.B); return }
    if (-not $script:AuE -or $script:AuE.Id -ne $j.Id) { $script:AuE = @{ Id = $j.Id; Pre = 'hoje'; Novo = (Get-AuPre $it '') } }; $script:AuE.F = $f; $script:AuE.It = $it; $script:AuUi = @{ L = @{}; P = @{}; Mudo = $true }; $u = $script:AuUi; $e = $script:AuE; foreach ($i in $it) { if ($null -eq $e.Novo[$i.K]) { $e.Novo[$i.K] = $i.Hoje } }
    $um = $spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 860
    if (@($script:Cfg.AuVoltou | Where-Object { $_ }).Count) { $c = New-CjCartao; $b = New-CjBtn 'Tentar de novo' 'Ghost' $null { $script:Cfg.AuVoltou = @(); Save-Cfg; Show-Jogo $script:JogoSel }; $b.VerticalAlignment = 'Center'; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT 'O MW4 voltou os valores que o ROdin gravou' 15 '#F5B83D' 'SemiBold')); [void]$s.Children.Add((New-CjT 'Escolha aqui o que quer e copie os números no menu do jogo, em Configurações › Áudio.' 13 '#C8C8D0')); [void]$c.S.Children.Add((New-CjLado $s $b)); [void]$spJogo.Children.Add($c.B) }
    $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = $(if ($um) { 2 } else { 4 }); foreach ($p in @('hoje', 'Como está hoje', 'O que está no jogo agora.'), @('P', 'Ouvir passos', 'Efeitos no alto, sem o que cobre os passos.'), @('E', 'Equilibrado', 'Passos claros, com vozes e música baixas.'), @('I', 'Imersivo', 'Tudo ligado, para a campanha.')) { $c = New-CjCartao; $c.B.Padding = '15,10'; $c.B.BorderThickness = 2; $c.B.Cursor = 'Hand'; $c.B.Tag = $p[0]; $x = New-CjT $p[1] 15 '#FFFFFF' 'SemiBold'; [void]$c.S.Children.Add($x); [void]$c.S.Children.Add((New-CjT $p[2] 12.5 '#9A9AA5')); $c.B.Add_MouseLeftButtonUp({ param($s) Set-AuValores ([string]$s.Tag) }); $u.P[$p[0]] = @{ B = $c.B; T = $x }; [void]$ug.Children.Add($c.B) }; [void]$spJogo.Children.Add($ug)
    $lin = { param($e, $d) $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,8,0,8'; $z.Child = $(if ($d) { New-CjLado $e $d } else { $e }); $z }; $nome = { param($i) $s = New-Object Windows.Controls.StackPanel; $s.VerticalAlignment = 'Center'; $x = New-CjT $i.N 14; [void]$s.Children.Add($x); [void]$s.Children.Add((New-CjT $i.X 12.5 '#9A9AA5')); @{ S = $s; T = $x } }
    $c1 = New-CjCartao; $u.Selo = New-Object Windows.Controls.Border; $u.Selo.VerticalAlignment = 'Center'; $x = New-CjLado (New-CjT 'Volumes do jogo' 16 '#FFFFFF' 'SemiBold') $u.Selo; $x.Margin = '0,0,0,8'; [void]$c1.S.Children.Add($x)
    foreach ($i in @($it | Where-Object { $_.T -eq 'v' })) { $n = & $nome $i; $g = New-Object Windows.Controls.Grid; foreach ($k in $(if ($um) { -170 } else { -210 }), 1, -40, -62) { $z = New-Object Windows.Controls.ColumnDefinition; $z.Width = Get-CjLargura $k; $g.ColumnDefinitions.Add($z) }; $s = New-AuSlider $i.K ([int]$e.Novo[$i.K]); $v = New-CjT '' 15 '#FFFFFF' 'Bold'; $v.TextAlignment = 'Right'; $v.VerticalAlignment = 'Center'; $h = New-CjT '' 12.5 '#9A9AA5'; $h.VerticalAlignment = 'Center'; $h.Margin = '10,0,0,0'; $q = 0; foreach ($k in $n.S, $s, $v, $h) { [Windows.Controls.Grid]::SetColumn($k, $q); [void]$g.Children.Add($k); $q++ }; $u.L[$i.K] = @{ N = $n.T; C = $s; V = $v; H = $h }; [void]$c1.S.Children.Add((& $lin $g $null)) }
    $c2 = New-CjCartao; $x = New-CjT 'Opções de som' 16 '#FFFFFF' 'SemiBold'; $x.Margin = '0,0,0,8'; [void]$c2.S.Children.Add($x)
    foreach ($i in @($it | Where-Object { $_.T -eq 'b' })) { $n = & $nome $i; $w = New-Object Windows.Controls.CheckBox; $w.Style = $win.FindResource('Switch'); $w.IsChecked = "$($e.Novo[$i.K])" -eq '1'; $w.Tag = $i.K; $w.Margin = '12,0,0,0'; $w.VerticalAlignment = 'Center'; $w.Add_Click({ param($s) $script:AuE.Novo[[string]$s.Tag] = $(if ($s.IsChecked) { '1' } else { '0' }); Set-AuPre 'meu' }); $u.L[$i.K] = @{ N = $n.T; C = $w }; [void]$c2.S.Children.Add((& $lin $n.S $w)) }
    $mx = Get-AuMix $t.perfil; if ($mx) { $n = & $nome @{ N = 'Mixagem de áudio'; X = 'Muda só no menu do jogo' }; $x = New-CjT $mx 14 '#FFFFFF' 'SemiBold'; $x.VerticalAlignment = 'Center'; [void]$c2.S.Children.Add((& $lin $n.S $x)) }
    $c3 = New-CjCartao; $u.Fone = $c3.S; $d = New-Object Windows.Controls.StackPanel; [void]$d.Children.Add($c2.B); [void]$d.Children.Add($c3.B)
    $c4 = New-CjCartao; $bs = New-Object Windows.Controls.WrapPanel; $bs.VerticalAlignment = 'Center'; $u.Fec = New-CjBtn 'Já fechei' 'Ghost' $null { Update-AuTela }; $u.Des = New-CjBtn 'Descartar' 'Ghost' $null { Set-AuValores 'hoje' }; $u.Apl = New-CjBtn 'Aplicar' '' $null { Invoke-AuAplicar }; foreach ($b in $u.Fec, $u.Des) { $b.Margin = '0,0,8,0' }; foreach ($b in $u.Fec, $u.Des, $u.Apl) { [void]$bs.Children.Add($b) }; $u.Rod = New-CjT '' 13 '#9A9AA5'; $u.Rod.VerticalAlignment = 'Center'; $u.Rod.Margin = '0,0,12,0'; [void]$c4.S.Children.Add((New-CjLado $u.Rod $bs))
    $l = New-Object Windows.Controls.StackPanel; [void]$l.Children.Add($c1.B); [void]$l.Children.Add($c4.B); if ($um) { foreach ($k in $l, $d) { [void]$spJogo.Children.Add($k) } } else { $g = New-Object Windows.Controls.Grid; foreach ($k in 1.35, 1) { $z = New-Object Windows.Controls.ColumnDefinition; $z.Width = Get-CjLargura $k; $g.ColumnDefinitions.Add($z) }; [Windows.Controls.Grid]::SetColumn($d, 1); [void]$g.Children.Add($l); [void]$g.Children.Add($d); [void]$spJogo.Children.Add($g) }
    $x = New-CjT "$(if ($script:Cfg.AuAceito) { 'Da última vez, o jogo manteve o que o ROdin gravou. ' } else { 'Depois que o jogo abrir, o ROdin confere se ele manteve os valores. ' })O ROdin muda só o arquivo de opções, o mesmo que o menu do jogo grava." 12.5 '#9A9AA5'; $x.Margin = '0,0,12,8'; [void]$spJogo.Children.Add($x)
    $u.Mudo = $false; Update-AuTela; Show-AuFone; Start-Task 'Ler o som do Windows' $jobSom
}
function Show-AuFone {
    $p = $script:AuUi.Fone; $p.Children.Clear(); $s = $script:AuSom; $x = New-CjT 'Seu som no Windows' 16 '#FFFFFF' 'SemiBold'; $x.Margin = '0,0,0,8'; [void]$p.Children.Add($x); if (-not $s) { [void]$p.Children.Add((New-CjT 'Lendo...' 13.5 '#9A9AA5')); return }
    $li = { param($t, $d, $e, $c, $b) $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,8,0,8'; $a = New-Object Windows.Controls.StackPanel; $a.VerticalAlignment = 'Center'; [void]$a.Children.Add((New-CjT $t 14)); [void]$a.Children.Add((New-CjT $d 12.5 '#9A9AA5')); $w = New-Object Windows.Controls.StackPanel; $w.Orientation = 'Horizontal'; $w.Margin = '10,0,0,0'; $k = New-CjSelo $e $c; $k.VerticalAlignment = 'Center'; [void]$w.Children.Add($k); if ($b) { $b.Margin = '8,0,0,0'; $b.MinHeight = 30; $b.Padding = '12,3'; $b.FontSize = 13; $b.VerticalAlignment = 'Center'; [void]$w.Children.Add($b) }; $z.Child = New-CjLado $a $w; [void]$p.Children.Add($z) }
    $tp = Get-AuFone $s.Nome; $ab = { New-CjBtn 'Abrir' 'Ghost' $null { Start-Process 'ms-settings:sound' } }
    & $li $(if ($s.Nome) { $s.Nome } else { 'Saída de som' }) $(if (-not $s.Nome) { 'Não consegui ler a saída padrão do Windows.' } elseif ($tp -eq 'outro') { 'É a saída padrão. Se você joga de fone, troque para ele.' } else { 'É a saída padrão do Windows, a que o jogo usa.' }) $(if (-not $s.Nome) { 'sem dado' } elseif ($tp -eq 'outro') { 'confira' } else { 'certo' }) $(if (-not $s.Nome) { 'neutro' } elseif ($tp -eq 'outro') { 'aviso' } else { 'ok' }) $(if ($tp -ne 'logitech' -and $tp -ne 'fone') { & $ab })
    if ($s.Esp) { $lig = $s.Esp -eq 'ligado'; $imm = "$($script:AuE.Novo.ImmerseSpatialAudio)" -eq '1'; & $li 'Som espacial do Windows' $(if ($lig -and $imm) { 'Desligue: junto com o do jogo, confunde a direção.' } else { 'Junto com o do jogo, confunde a direção.' }) $s.Esp $(if ($lig -and $imm) { 'aviso' } else { 'ok' }) $(if ($lig) { & $ab }) }
    if ($s.Hub -and $tp -eq 'logitech') { & $li 'Surround do G HUB (DTS)' 'O ROdin não consegue ler. Deixe desligado lá.' 'confira' 'aviso' (New-CjBtn 'Abrir G HUB' 'Ghost' $s.Hub { param($o) Start-Process explorer.exe "`"$($o.Tag)`"" }) }
    if ($tp -in 'logitech', 'fone') { $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,8,0,0'; $z.Child = New-CjT "Equalizador para começar, no programa do fone: 32 e 64 Hz em -4, 125 e 250 Hz em -2, 2 e 4 kHz em +3, 8 kHz em +1. Se ficar agudo demais, baixe o +3." 12.5 '#9A9AA5'; [void]$p.Children.Add($z) }
}
function Invoke-AuAplicar {
    $e = $script:AuE; $f = Get-AuFicha $script:JogoSel; if (-not $f) { return }; $it = @(Get-AuItens (Read-CgFicha $f)); $mu = @(Get-AuMud $it $e.Novo); if (-not $mu.Count) { return }; $vt = { param($i, $v) if ($i.T -eq 'v') { $v } elseif ($v -eq '1') { 'ligado' } else { 'desligado' } }
    $av = if (@($mu | Where-Object { $_.K -eq 'EffectsVolume' -and [int]$e.Novo.EffectsVolume -ge [int]$_.Hoje + 30 }).Count) { "`n`nOs efeitos vão ficar bem mais altos: baixe o volume do Windows ou do fone antes de entrar na partida." } else { '' }
    if (-not (Confirm "$(($mu | ForEach-Object { "• $($_.N): $(& $vt $_ $_.Hoje) → $(& $vt $_ "$($e.Novo[$_.K])")" }) -join "`n")$av`n`nO valor de hoje fica na Central Desfazer." "Mudar $($mu.Count) $(if ($mu.Count -gt 1) { 'opções' } else { 'opção' }) de som no $($f.Jogo)?" 'Aplicar')) { return }
    try {
        $v = Save-CgFicha $f @(Get-AuM $mu $e.Novo); $rt = switch ($e.Pre) { 'P' { 'Ouvir passos' } 'E' { 'Equilibrado' } 'I' { 'Imersivo' } default { 'do seu jeito' } }
        Add-Mudanca 'Jogos' "$($f.Jogo): $($mu.Count) $(if ($mu.Count -gt 1) { 'opções' } else { 'opção' }) de som" "$(($mu | Select-Object -First 3 | ForEach-Object { "$($_.N) $(& $vt $_ $_.Hoje)" }) -join ', ')$(if ($mu.Count -gt 3) { '...' })" $rt 'cfgjogo' (ConvertTo-Json -InputObject @{ Id = $e.Id; Au = 1; V = @($v) } -Depth 5 -Compress)
        $script:Cfg.AuEspera = @{ Id = "$($e.Id)"; Quando = (Get-Date).ToString('s'); V = @($mu | ForEach-Object { @{ K = $_.K; Novo = "$($e.Novo[$_.K])"; Antes = "$($_.Hoje)" } }) }; Save-Cfg; Log "$($f.Jogo): $($mu.Count) opção(ões) de som mudada(s) e conferida(s) no arquivo."; $script:AuE = $null; Show-Jogo $script:JogoSel
        Show-Aviso "Pronto. $(if ($mu.Count -gt 1) { "As $($mu.Count) mudanças estão" } else { 'A mudança está' }) no arquivo do jogo. Abra o MW4 e veja em Configurações › Áudio. Quando você fechar, o ROdin confere se o jogo manteve." $f.Jogo
    } catch { Show-Aviso "Não mudei nada: $($_.Exception.Message)." $f.Jogo; Update-AuTela }
}

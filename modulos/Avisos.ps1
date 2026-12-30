# ROdin - central de avisos (sino).
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= CENTRAL DE AVISOS (sino na barra de cima)
# Movimentos inspirados no Transitions.dev (notification badge, menu dropdown, banner stacking), refeitos em WPF
$script:AvArq = Join-Path $DataDir 'avisos.json'
$script:Avisos = New-Object System.Collections.ArrayList
$script:AvFiltro = 'todos'
$script:Banners = New-Object System.Collections.ArrayList
function New-EaseSaida { $e = New-Object Windows.Media.Animation.QuinticEase; $e.EasingMode = 'EaseOut'; $e }
function Start-Anim($alvo, $prop, [double]$para, [int]$ms, $ease = $null, $de = $null) {
    $a = if ($null -ne $de) { New-Object Windows.Media.Animation.DoubleAnimation([double]$de, $para, [TimeSpan]::FromMilliseconds($ms)) } else { New-Object Windows.Media.Animation.DoubleAnimation($para, [TimeSpan]::FromMilliseconds($ms)) }
    if ($ease) { $a.EasingFunction = $ease }
    $alvo.BeginAnimation($prop, $a); $a
}
try {
    if (Test-Path -LiteralPath $script:AvArq) {
        $avL = Get-Content -LiteralPath $script:AvArq -Raw -Encoding UTF8 | ConvertFrom-Json   # no PowerShell 5.1 a lista vem inteira; precisa ir para uma variável antes do foreach
        foreach ($o in $avL) {
            if (-not $o -or -not $o.Tit -or "$($o.Id)" -match '\s') { continue }   # com espaço no Id: aviso embaralhado por versões antigas
            $t = Get-Date; try { $t = [datetime]::ParseExact("$($o.T)", 'yyyy-MM-dd HH:mm:ss', $null) } catch {}
            [void]$script:Avisos.Add(@{ Id = "$($o.Id)"; T = $t; Cat = "$($o.Cat)"; Tit = "$($o.Tit)"; Det = "$($o.Det)"; Link = "$($o.Link)"; Botao = "$($o.Botao)"; Lido = [bool]$o.Lido })
        }
    }
} catch {}
function Save-Avisos {
    try {
        $l = @($script:Avisos | Select-Object -First 60 | ForEach-Object { @{ Id = $_.Id; T = $_.T.ToString('yyyy-MM-dd HH:mm:ss'); Cat = $_.Cat; Tit = $_.Tit; Det = $_.Det; Link = $_.Link; Botao = $_.Botao; Lido = $_.Lido } })
        ConvertTo-Json -InputObject $l -Depth 3 | Set-Content -LiteralPath $script:AvArq -Encoding UTF8
    } catch {}
}
function Get-AvVisual([hashtable]$a) {
    $t = "$($a.Tit) $($a.Det)"
    if ($t -match '(?i)°C|temperatura|esquent') { return @{ G = 'E7BA'; C = '#FF99A4' } }
    if ($t -match '(?i)desligou sem|tela azul|travou|erro') { return @{ G = 'E783'; C = '#FF99A4' } }
    if ($a.Cat -eq 'aparelhos') { return @{ G = 'E8EA'; C = '#22C55E' } }
    if ($a.Cat -eq 'rodin') { return @{ G = 'E896'; C = '#60CDFF' } }
    if ($t -match '(?i)disco|espaço|GB livre') { return @{ G = 'EDA2'; C = '#F5B83D' } }
    if ($t -match '(?i)jogo|partida|FPS|overlay') { return @{ G = 'E7FC'; C = '#B57BFF' } }
    @{ G = 'E946'; C = '#60CDFF' }
}
function Get-AvCategoria([string]$tit, [string]$det) {
    $t = "$tit $det"
    if ($t -match '(?i)celular|\bTV\b|bateria do|Galaxy|aparelho|android|ADB|tablet') { return 'aparelhos' }
    if ($t -match '(?i)ROdin \d|atualiza|nova versão|versão nova') { return 'rodin' }
    'pc'
}
# Guarda o aviso no sino; com a janela à vista ele também aparece no canto (empilhado)
function Add-Aviso([string]$tit, [string]$det, [string]$link = '', [string]$botao = '') {
    if (-not $tit) { return $false }
    # o mesmo aviso em menos de 10 min só atualiza a hora
    $ant = $null; foreach ($x in $script:Avisos) { if ($x.Tit -eq $tit -and (-not $x.Lido -or ((Get-Date) - $x.T).TotalMinutes -lt 10)) { $ant = $x; break } }
    if ($ant) { $ant.T = Get-Date; $ant.Det = $det; if ($ppAvisos.IsOpen) { Show-AvLista }; return ($win.IsVisible -and $win.IsActive -and $win.WindowState -ne 'Minimized') }
    $a = @{ Id = [guid]::NewGuid().ToString('N').Substring(0, 10); T = Get-Date; Cat = (Get-AvCategoria $tit $det); Tit = $tit; Det = $det; Link = $link; Botao = $botao; Lido = $false }
    $script:Avisos.Insert(0, $a); while ($script:Avisos.Count -gt 60) { $script:Avisos.RemoveAt($script:Avisos.Count - 1) }
    Save-Avisos
    Update-AvSino $true
    if ($ppAvisos.IsOpen) { Show-AvLista }
    # com o ROdin na frente, o aviso aparece no canto dele; com ele atrás ou na bandeja, vira notificação do Windows também
    if ($win.IsVisible -and $win.IsActive -and $win.WindowState -ne 'Minimized') { Show-AvBanner $a; return $true }
    $false
}
# ---------- contador do sino (notification badge: desliza na diagonal e estoura com mola)
$script:SinoAberto = $false
function Update-AvSino([bool]$novo) {
    $n = @($script:Avisos | Where-Object { -not $_.Lido }).Count
    if ($n -le 0) {
        if ($script:SinoAberto) {
            $script:SinoAberto = $false
            $e = New-Object Windows.Media.Animation.CubicEase; $e.EasingMode = 'EaseIn'
            [void](Start-Anim $scSino ([Windows.Media.ScaleTransform]::ScaleXProperty) 0 180 $e)
            [void](Start-Anim $scSino ([Windows.Media.ScaleTransform]::ScaleYProperty) 0 180 $e)
            $an = Start-Anim $bdSinoNum ([Windows.UIElement]::OpacityProperty) 0 180 $e
            $an.Add_Completed({ if (-not $script:SinoAberto) { $bdSinoNum.Visibility = 'Collapsed' } })
        }
        return
    }
    $tSinoNum.Text = $(if ($n -gt 9) { '9+' } else { "$n" })
    if (-not $script:SinoAberto -or $novo) {
        $script:SinoAberto = $true; $bdSinoNum.Visibility = 'Visible'
        if ($script:Cfg.SemAnimacao) { $bdSinoNum.Opacity = 1; return }
        $mola = New-Object Windows.Media.Animation.BackEase; $mola.EasingMode = 'EaseOut'; $mola.Amplitude = 0.45
        [void](Start-Anim $ttSino ([Windows.Media.TranslateTransform]::XProperty) 0 260 (New-EaseSaida) -8.2)
        [void](Start-Anim $ttSino ([Windows.Media.TranslateTransform]::YProperty) 0 260 (New-EaseSaida) 12.4)
        [void](Start-Anim $scSino ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 500 $mola 0)
        [void](Start-Anim $scSino ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 500 $mola 0)
        [void](Start-Anim $bdSinoNum ([Windows.UIElement]::OpacityProperty) 1 400 (New-EaseSaida) 0)
    }
}
# ---------- painel do sino (menu dropdown: cresce a partir do sino, abaixo da barra)
function Format-AvQuando([datetime]$t) {
    $d = (Get-Date) - $t
    if ($d.TotalMinutes -lt 1) { 'agora' } elseif ($d.TotalMinutes -lt 60) { "há $([int]$d.TotalMinutes) min" } elseif ($t.Date -eq (Get-Date).Date) { "hoje · $($t.ToString('HH:mm'))" } else { $t.ToString('HH:mm') }
}
function Show-AvLista {
    $spAvisos.Children.Clear(); $spAvFiltros.Children.Clear()
    foreach ($f in @(@('todos', 'Todos'), @('pc', 'PC'), @('aparelhos', 'Aparelhos'), @('rodin', 'ROdin'))) {
        $b = New-Object Windows.Controls.Button; $b.Content = $f[1]; $b.Tag = $f[0]; $b.Margin = '0,0,6,0'; $b.Padding = '12,4'; $b.MinHeight = 28
        if ($f[0] -ne $script:AvFiltro) { $b.Style = $win.FindResource('Ghost') }
        $b.Add_Click({ param($s) $script:AvFiltro = $s.Tag; Show-AvLista }); [void]$spAvFiltros.Children.Add($b)
    }
    $novos = @($script:Avisos | Where-Object { -not $_.Lido }).Count
    $tAvNovos.Text = if ($novos) { "$novos novo(s)" } else { '' }
    $lista = @($script:Avisos | Where-Object { $script:AvFiltro -eq 'todos' -or $_.Cat -eq $script:AvFiltro })
    if (-not $lista.Count) {
        $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Nenhum aviso por aqui. Quando algo precisar da sua atenção, aparece neste sino.'; $t.TextWrapping = 'Wrap'; $t.Foreground = Brush '#9D9D9D'; $t.Margin = '8,14,8,14'
        [void]$spAvisos.Children.Add($t); return
    }
    $diaAnt = $null
    foreach ($a in $lista) {
        $dia = $a.T.Date
        if ($dia -ne (Get-Date).Date -and $dia -ne $diaAnt) {
            $diaAnt = $dia
            $h = New-Object Windows.Controls.TextBlock; $h.Text = $(if ($dia -eq (Get-Date).Date.AddDays(-1)) { 'ONTEM' } else { $dia.ToString('dd/MM') }); $h.FontSize = 11; $h.FontWeight = 'Bold'; $h.Foreground = Brush '#9D9D9D'; $h.Margin = '8,10,0,4'
            [void]$spAvisos.Children.Add($h)
        }
        $vis = Get-AvVisual $a
        $row = New-Object Windows.Controls.Border; $row.CornerRadius = 12; $row.Padding = '8,9,8,9'; $row.Margin = '0,0,0,5'
        if (-not $a.Lido) { $row.Background = Brush '#1AFFFFFF' } else { $row.Background = [Windows.Media.Brushes]::Transparent }
        $g = New-Object Windows.Controls.DockPanel
        $pt = New-Object Windows.Controls.Border; $pt.Width = 7; $pt.Height = 7; $pt.CornerRadius = 4; $pt.Margin = '0,6,8,0'; $pt.VerticalAlignment = 'Top'
        $pt.Background = if ($a.Lido) { [Windows.Media.Brushes]::Transparent } else { Brush $AccentHex }
        [Windows.Controls.DockPanel]::SetDock($pt, 'Left'); [void]$g.Children.Add($pt)
        $ic = New-Object Windows.Controls.Border; $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 10; $ic.Margin = '0,0,11,0'; $ic.VerticalAlignment = 'Top'
        $cc = (Brush $vis.C).Color; $ic.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x30, $cc.R, $cc.G, $cc.B))
        $gl = New-Object Windows.Controls.TextBlock; $gl.Text = [string][char][Convert]::ToInt32($vis.G, 16); $gl.FontFamily = $win.FindResource('Icons'); $gl.FontSize = 15; $gl.Foreground = Brush $vis.C; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'; $ic.Child = $gl
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$g.Children.Add($ic)
        $sp = New-Object Windows.Controls.StackPanel
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $a.Tit; $t1.FontWeight = 'SemiBold'; $t1.TextWrapping = 'Wrap'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = (@($a.Det, (Format-AvQuando $a.T)) | Where-Object { $_ }) -join ' · '; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2)
        if ($a.Link) {
            $b = New-Object Windows.Controls.Button; $b.Content = $(if ($a.Botao) { $a.Botao } else { 'Abrir' }); $b.Margin = '0,7,0,0'; $b.Padding = '12,4'; $b.MinHeight = 28; $b.HorizontalAlignment = 'Left'; $b.Tag = $a
            if ($a.Link -notmatch '^acao/atualizar') { $b.Style = $win.FindResource('Ghost') }
            $b.Add_Click({ param($s) Close-AvPainel; Invoke-AvAcao $s.Tag }); [void]$sp.Children.Add($b)
        }
        [void]$g.Children.Add($sp); $row.Child = $g; [void]$spAvisos.Children.Add($row)
    }
}
function Invoke-AvAcao($a) {
    $a.Lido = $true; Save-Avisos; Update-AvSino $false
    if ($a.Link -eq 'acao/atualizar') { try { Install-UpdInfo } catch {}; return }
    if ($a.Link) { try { Invoke-RodinLink $a.Link } catch {} }
}
function Open-AvPainel {
    Show-AvLista
    $ppAvisos.PlacementTarget = $btnSino
    $ppAvisos.HorizontalOffset = -($bdAvisos.Width + 28 - $btnSino.ActualWidth) + 14
    $ppAvisos.IsOpen = $true
    if (-not $script:Cfg.SemAnimacao) {
        [void](Start-Anim $scAvisos ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 250 (New-EaseSaida) 0.97)
        [void](Start-Anim $scAvisos ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 250 (New-EaseSaida) 0.97)
        [void](Start-Anim $bdAvisos ([Windows.UIElement]::OpacityProperty) 1 250 (New-EaseSaida) 0)
    }
    # abriu o sino: tudo conta como visto (o ponto azul some na próxima vez)
    $mudou = $false; foreach ($a in $script:Avisos) { if (-not $a.Lido) { $a.Lido = $true; $mudou = $true } }
    if ($mudou) { Save-Avisos; Update-AvSino $false }
    Clear-AvBanners
}
function Close-AvPainel {
    if (-not $ppAvisos.IsOpen) { return }
    if ($script:Cfg.SemAnimacao) { $ppAvisos.IsOpen = $false; return }
    [void](Start-Anim $scAvisos ([Windows.Media.ScaleTransform]::ScaleXProperty) 0.99 150 (New-EaseSaida))
    [void](Start-Anim $scAvisos ([Windows.Media.ScaleTransform]::ScaleYProperty) 0.99 150 (New-EaseSaida))
    $an = Start-Anim $bdAvisos ([Windows.UIElement]::OpacityProperty) 0 150 (New-EaseSaida)
    $an.Add_Completed({ $ppAvisos.IsOpen = $false; $bdAvisos.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $bdAvisos.Opacity = 1 })
}
$btnSino.Add_Click({ if ($ppAvisos.IsOpen) { Close-AvPainel } else { Open-AvPainel } })
$tAvMarcar.Add_MouseLeftButtonUp({ foreach ($a in $script:Avisos) { $a.Lido = $true }; Save-Avisos; Update-AvSino $false; Show-AvLista })
$tAvLimpar.Add_MouseLeftButtonUp({ $script:Avisos.Clear(); Save-Avisos; Update-AvSino $false; Show-AvLista })
$corAv = if (-not $script:Vidro) { '#FA2B2B2B' } elseif ($script:Neon) { '#F70A1834' } elseif ($script:Claro) { '#FAF4F8FA' } else { '#F7182E38' }
$bdAvisos.Background = Brush $corAv; if ($script:Claro) { $bdAvisos.BorderBrush = Brush '#1F0D2B38' }
# ---------- avisos empilhados no canto (banner stacking)
$script:BanAlt = 76.0
function Set-BannerPos($b, [int]$prof, [bool]$aberto, [int]$ms = 350) {
    $st = $b.Tag
    $y = 0.0; $sc = 1.0; $op = 1.0; $bl = 0.0
    if ($prof -ge 3) { $y = -36; $sc = 0.82; $op = 0; $bl = 2 }
    elseif ($aberto) { $y = - ($script:BanAlt + 8) * $prof }
    else { switch ($prof) { 1 { $y = -12; $sc = 0.94; $op = 0.6; $bl = 1 } 2 { $y = -24; $sc = 0.88; $op = 0.36; $bl = 2 } } }
    [Windows.Controls.Panel]::SetZIndex($b, 10 - $prof)
    if ($script:Cfg.SemAnimacao) { $st.Tt.Y = $y; $st.Sc.ScaleX = $sc; $st.Sc.ScaleY = $sc; $b.Opacity = $op; return }
    $ez = New-EaseSaida
    [void](Start-Anim $st.Tt ([Windows.Media.TranslateTransform]::YProperty) $y $ms $ez)
    [void](Start-Anim $st.Sc ([Windows.Media.ScaleTransform]::ScaleXProperty) $sc $ms $ez)
    [void](Start-Anim $st.Sc ([Windows.Media.ScaleTransform]::ScaleYProperty) $sc $ms $ez)
    [void](Start-Anim $b ([Windows.UIElement]::OpacityProperty) $op $ms $ez)
    [void](Start-Anim $st.Bl ([Windows.Media.Effects.BlurEffect]::RadiusProperty) $bl $ms $ez)
}
function Update-Banners([bool]$aberto) {
    $i = 0; foreach ($b in $script:Banners) { Set-BannerPos $b $i $aberto; $i++ }
}
function Show-AvBanner([hashtable]$a) {
    $vis = Get-AvVisual $a
    $b = New-Object Windows.Controls.Border; $b.Height = $script:BanAlt; $b.Width = 360; $b.CornerRadius = 16; $b.Padding = '12,10'; $b.BorderThickness = 1
    $b.VerticalAlignment = 'Bottom'; $b.HorizontalAlignment = 'Right'; $b.Cursor = 'Hand'
    $b.Background = Brush $(if (-not $script:Vidro) { '#FF2B2B2B' } elseif ($script:Neon) { '#FF0E2148' } elseif ($script:Claro) { '#FFFFFFFF' } else { '#FF1A3A46' })
    $b.BorderBrush = Brush $(if ($script:Claro) { '#1F0D2B38' } else { '#26FFFFFF' })
    $b.RenderTransformOrigin = '0.5,1'
    $tg = New-Object Windows.Media.TransformGroup; $sc = New-Object Windows.Media.ScaleTransform(1, 1); $tt = New-Object Windows.Media.TranslateTransform(0, 0)
    $tg.Children.Add($sc); $tg.Children.Add($tt); $b.RenderTransform = $tg
    $bl = New-Object Windows.Media.Effects.BlurEffect; $bl.Radius = 0; $b.Effect = $bl
    $b.Tag = @{ Sc = $sc; Tt = $tt; Bl = $bl; Aviso = $a }
    $dp = New-Object Windows.Controls.DockPanel
    $ic = New-Object Windows.Controls.Border; $ic.Width = 38; $ic.Height = 38; $ic.CornerRadius = 11; $ic.Margin = '0,0,12,0'
    $cc = (Brush $vis.C).Color; $ic.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x33, $cc.R, $cc.G, $cc.B))
    $gl = New-Object Windows.Controls.TextBlock; $gl.Text = [string][char][Convert]::ToInt32($vis.G, 16); $gl.FontFamily = $win.FindResource('Icons'); $gl.FontSize = 16; $gl.Foreground = Brush $vis.C; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'; $ic.Child = $gl
    [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$dp.Children.Add($ic)
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $a.Tit; $t1.FontWeight = 'SemiBold'; $t1.TextTrimming = 'CharacterEllipsis'
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $a.Det; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.TextTrimming = 'CharacterEllipsis'
    [void]$sp.Children.Add($t1); if ($a.Det) { [void]$sp.Children.Add($t2) }
    [void]$dp.Children.Add($sp); $b.Child = $dp
    $b.Add_MouseEnter({ $script:BanSobre = $true; $script:BanAberto = $true; Update-Banners $true })
    $b.Add_MouseLeave({ $script:BanSobre = $false; $script:BanSaiu = Get-Date })
    $b.Add_MouseLeftButtonUp({ param($s) $av = $s.Tag.Aviso; Clear-AvBanners; if ($av.Link) { Invoke-AvAcao $av } else { Open-AvPainel } })
    # entra subindo, um pouco menor e desfocado
    $tt.Y = 60; $sc.ScaleX = 0.97; $sc.ScaleY = 0.97; $b.Opacity = 0; $bl.Radius = 2
    [void]$gdBanners.Children.Add($b); $script:Banners.Insert(0, $b)
    while ($script:Banners.Count -gt 4) { $v = $script:Banners[$script:Banners.Count - 1]; $script:Banners.RemoveAt($script:Banners.Count - 1); $gdBanners.Children.Remove($v) }
    Update-Banners ([bool]$script:BanSobre)
    $script:BanUltimo = Get-Date
}
function Clear-AvBanners {
    foreach ($b in @($script:Banners)) {
        Set-BannerPos $b 3 $false 250
    }
    $velhos = @($script:Banners); $script:Banners.Clear()
    $tm = New-Object Windows.Threading.DispatcherTimer; $tm.Interval = [TimeSpan]::FromMilliseconds(300); $tm.Tag = $velhos
    $tm.Add_Tick({ param($s) $s.Stop(); foreach ($v in @($s.Tag)) { try { $gdBanners.Children.Remove($v) } catch {} } }); $tm.Start()
}
# depois de ~6 s sem o mouse em cima, os avisos saem do canto (continuam no sino)
function Watch-Banners {
    if (-not $script:Banners.Count) { return }
    if ($script:BanSobre) { $script:BanAberto = $true; return }
    if ($script:BanAberto) {
        if ($script:BanSaiu -and ((Get-Date) - $script:BanSaiu).TotalMilliseconds -ge 150) { $script:BanAberto = $false; Update-Banners $false; $script:BanUltimo = Get-Date }
        return
    }
    if ($script:BanUltimo -and ((Get-Date) - $script:BanUltimo).TotalSeconds -ge 6) { Clear-AvBanners }
}
Update-AvSino $false

# fim: Avisos

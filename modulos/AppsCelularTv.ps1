# ROdin - apps do celular e da TV: ícones, sem uso, abrir e extras.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= ÍCONES DOS APPS (celular e TV)
# O ícone oficial vem da página do app na Play Store, uma vez, e fica guardado em <dados>\icones.
# Sem ícone (apps de sistema), aparece a inicial colorida.
$script:IconeDir = Join-Path $DataDir 'icones'
$script:IconeAlvos = @{}; $script:IconeFila = New-Object 'System.Collections.Generic.HashSet[string]'; $script:IconeCache = @{}
$script:AppNomes = @{}
try { $nj = Join-Path $script:IconeDir 'nomes.json'; if (Test-Path $nj) { $o = Get-Content $nj -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($pp in $o.PSObject.Properties) { $script:AppNomes[$pp.Name] = [string]$pp.Value } } } catch {}
function Get-CorApp([string]$p) { $pal = @('#E11D48', '#2563EB', '#D97706', '#7C3AED', '#0891B2', '#16A34A', '#DB2777', '#4F46E5', '#EA580C', '#0F766E'); $h = 0; foreach ($c in $p.ToCharArray()) { $h = ($h * 31 + [int]$c) % 100003 }; $pal[$h % $pal.Count] }
function Get-NomeApp([string]$p) {
    $n = $script:AppNomes[$p]
    if ($n) { $c = ($n -split ' [-–:|] ')[0].Trim(); if ($c.Length -ge 2) { return $c }; return $n }
    Get-NomePacote $p
}
function Get-IconeImg([string]$pkg, [int]$sz) {
    $k = "$pkg|$sz"; if ($script:IconeCache.ContainsKey($k)) { return $script:IconeCache[$k] }
    $f = Join-Path $script:IconeDir "$pkg.png"; if (-not (Test-Path -LiteralPath $f)) { return $null }
    try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.DecodePixelWidth = $sz * 2; $bi.UriSource = New-Object Uri($f); $bi.EndInit(); $bi.Freeze(); $script:IconeCache[$k] = $bi; return $bi } catch { return $null }
}
function New-AppIcone([string]$pkg, [string]$nome, [int]$sz) {
    if ($pkg -and $pkg -notmatch '^[A-Za-z0-9_.]+$') { $pkg = '' }   # linha que não é nome de pacote
    $g = New-Object Windows.Controls.Grid; $g.Width = $sz; $g.Height = $sz
    $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = [Math]::Round($sz * 0.26); $bd.Background = (Brush (Get-CorApp $pkg))
    $t = New-Object Windows.Controls.TextBlock; $t.Text = ("$nome".Trim() + '?').Substring(0, 1).ToUpper(); $t.Foreground = (Brush '#FFFFFFFE'); $t.FontWeight = 'Bold'; $t.FontSize = [Math]::Max(9, [Math]::Round($sz * 0.46)); $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'
    $bd.Child = $t; [void]$g.Children.Add($bd)
    $im = New-Object Windows.Controls.Image; $im.Width = $sz; $im.Height = $sz; $im.Stretch = 'Uniform'
    $im.Clip = New-Object Windows.Media.RectangleGeometry((New-Object Windows.Rect(0, 0, $sz, $sz)), ($sz * 0.22), ($sz * 0.22)); [void]$g.Children.Add($im)
    $src = if ($pkg) { Get-IconeImg $pkg $sz } else { $null }
    if ($src) { $im.Source = $src; $bd.Visibility = 'Hidden' }
    elseif ($pkg -and -not (Test-Path -LiteralPath (Join-Path $script:IconeDir "$pkg.none"))) {
        if (-not $script:IconeAlvos.ContainsKey($pkg)) { $script:IconeAlvos[$pkg] = New-Object System.Collections.ArrayList }
        [void]$script:IconeAlvos[$pkg].Add(@($im, $bd, $sz)); [void]$script:IconeFila.Add($pkg)
    }
    $g
}
$jobIcones = {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $dir = $Arg.Dir; New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $feitos = New-Object System.Collections.ArrayList; $nomes = @{}; $n = 0
    foreach ($p in @($Arg.Pkgs)) {
        $png = Join-Path $dir "$p.png"; $none = Join-Path $dir "$p.none"
        if ((Test-Path -LiteralPath $png) -or ((Test-Path -LiteralPath $none) -and ((Get-Date) - (Get-Item -LiteralPath $none).LastWriteTime).TotalDays -lt 30)) { continue }
        try {
            $h = (Invoke-WebRequest "https://play.google.com/store/apps/details?id=$p&hl=pt_BR" -UseBasicParsing -TimeoutSec 12 -Headers @{ 'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' }).Content
            $img = ''; if ($h -match '<meta property="og:image" content="([^"]+)"') { $img = $matches[1] } elseif ($h -match 'itemprop="image" src="([^"]+)"') { $img = $matches[1] }
            $tit = ''; if ($h -match '<meta property="og:title" content="([^"]+)"') { $tit = ([Net.WebUtility]::HtmlDecode($matches[1]) -replace '\s*[-–]\s*Apps (no|on) (o )?Google Play\s*$', '').Trim() }
            if ($img -like 'https://play-lh.googleusercontent.com/*') {
                $img = ($img -replace '=[^/=]*$', '') + '=s128'
                Invoke-WebRequest $img -OutFile $png -UseBasicParsing -TimeoutSec 12
                if ($tit) { $nomes[$p] = $tit }; [void]$feitos.Add($p); $n++
            } else { Set-Content -LiteralPath $none -Value '' }
        } catch { if ("$($_.Exception.Message)" -match '404') { Set-Content -LiteralPath $none -Value '' } }
        if ($feitos.Count -ge 6) { Send 'Icones' @{ Pkgs = @($feitos); Nomes = $nomes }; $feitos = New-Object System.Collections.ArrayList; $nomes = @{} }
    }
    Send 'Icones' @{ Pkgs = @($feitos); Nomes = $nomes; Fim = $true }
    if ($n) { Log "Ícones dos apps: $n baixados da Play Store." }
}
function Start-IconesFila {
    if ($script:Cfg.IconesNet -eq $false) { $script:IconeFila.Clear(); return }; if ($script:IconeRodando -or -not $script:IconeFila.Count) { return }
    $l = @($script:IconeFila); $script:IconeFila.Clear(); $script:IconeRodando = $true
    Start-Task 'Ícones dos apps' $jobIcones @{ Pkgs = $l; Dir = $script:IconeDir }
}
$Handlers['Icones'] = { param($v)
    foreach ($k in @($v.Nomes.Keys)) { $script:AppNomes[$k] = [string]$v.Nomes[$k] }
    if (@($v.Nomes.Keys).Count) { try { New-Item -ItemType Directory -Path $script:IconeDir -Force | Out-Null; ([pscustomobject]$script:AppNomes | ConvertTo-Json -Depth 2) | Set-Content (Join-Path $script:IconeDir 'nomes.json') -Encoding UTF8 } catch {} }
    foreach ($p in @($v.Pkgs)) {
        foreach ($a in @($script:IconeAlvos[$p])) { if (-not $a) { continue }; $src = Get-IconeImg $p $a[2]; if ($src) { $a[0].Source = $src; $a[1].Visibility = 'Hidden' } }
        [void]$script:IconeAlvos.Remove($p)
    }
    if ($v.Fim) { $script:IconeRodando = $false; Start-IconesFila }
}

# ================================================================= APPS SEM USO NO CELULAR (janela)
function Test-AppSistema([string]$p) { $p -match '^(com\.samsung\.|com\.sec\.|com\.android\.|com\.qualcomm\.|com\.osp\.|com\.monotype\.|android$)' }
function Get-AppsSemUsoVisiveis {
    $U = $script:AppsUI; $l = @($U.Apps)
    switch ($U.Filtro) { 'nunca' { $l = @($l | Where-Object { -not $_.Dias }) } 'meses' { $l = @($l | Where-Object { $_.Dias -ge 180 }) } 'grandes' { $l = @($l | Where-Object { $_.Tam -ge 500MB }) } }
    if ($U.Busca) { $q = $U.Busca; $l = @($l | Where-Object { $_.Pkg -like "*$q*" -or (Get-NomeApp $_.Pkg) -like "*$q*" }) }
    switch ($U.Ordem) { 1 { $l = @($l | Sort-Object { if ($_.Dias) { -$_.Dias } else { -100000 } }) } 2 { $l = @($l | Sort-Object { Get-NomeApp $_.Pkg }) } default { $l = @($l | Sort-Object { $_.Tam } -Descending) } }
    $l
}
function Update-AppsSemUsoResumo {
    $U = $script:AppsUI; $n = $U.Sel.Count; $t = 0.0; foreach ($a in @($U.Apps)) { if ($U.Sel.Contains($a.Pkg)) { $t += $a.Tam } }
    $U.Resumo.Inlines.Clear()
    $r1 = New-Object Windows.Documents.Run("$n selecionado$(if ($n -ne 1) { 's' })"); $r1.FontWeight = 'SemiBold'; $U.Resumo.Inlines.Add($r1)
    if ($n) { $U.Resumo.Inlines.Add((New-Object Windows.Documents.Run(' · libera '))); $r2 = New-Object Windows.Documents.Run((Fmt $t)); $r2.FontWeight = 'SemiBold'; $r2.Foreground = (Brush '#6CCB5F'); $U.Resumo.Inlines.Add($r2) }
    $U.BtnDes.Content = $(if ($n) { "Desinstalar $n app$(if ($n -ne 1) { 's' })" } else { 'Desinstalar' }); $U.BtnDes.IsEnabled = [bool]$n; $U.BtnDesat.IsEnabled = [bool]$n
}
function Update-AppsSemUsoLista {
    $U = $script:AppsUI; $l = Get-AppsSemUsoVisiveis; $U.Lista.Children.Clear()
    $mx = 1.0; foreach ($a in @($U.Apps)) { if ($a.Tam -gt $mx) { $mx = $a.Tam } }
    $cont = @{ todos = @($U.Apps).Count; nunca = @($U.Apps | Where-Object { -not $_.Dias }).Count; meses = @($U.Apps | Where-Object { $_.Dias -ge 180 }).Count; grandes = @($U.Apps | Where-Object { $_.Tam -ge 500MB }).Count }
    foreach ($c in $U.Chips) { $c.Content = "$($c.Tag[1])  $($cont[$c.Tag[0]])"; try { $c.Style = if ($U.Filtro -eq $c.Tag[0]) { $win.FindResource([Windows.Controls.Button]) } else { $win.FindResource('Ghost') } } catch {} }
    foreach ($a in $l) {
        $nome = Get-NomeApp $a.Pkg; $sis = Test-AppSistema $a.Pkg
        $row = New-Object Windows.Controls.Border; $row.Padding = '10,8'; $row.BorderBrush = (Brush '#2A2A30'); $row.BorderThickness = '0,0,0,1'; $row.Tag = $a.Pkg
        if ($U.Sel.Contains($a.Pkg)) { $row.Background = (Brush ('#22' + $script:AccentRgb)) } else { $row.Background = [Windows.Media.Brushes]::Transparent }
        $g = New-Object Windows.Controls.Grid
        foreach ($w in @(34, 50, '*', 140, 160)) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq '*') { New-Object Windows.GridLength(1, 'Star') } else { New-Object Windows.GridLength($w) }); [void]$g.ColumnDefinitions.Add($cd) }
        $ck = New-Object Windows.Controls.CheckBox; $ck.VerticalAlignment = 'Center'; $ck.IsChecked = $U.Sel.Contains($a.Pkg); $ck.Tag = $row
        $ck.Add_Click({ param($s) $U = $script:AppsUI; $r = $s.Tag; if ($s.IsChecked) { [void]$U.Sel.Add($r.Tag); $r.Background = (Brush ('#22' + $script:AccentRgb)) } else { [void]$U.Sel.Remove($r.Tag); $r.Background = [Windows.Media.Brushes]::Transparent }; Update-AppsSemUsoResumo })
        [void]$g.Children.Add($ck)
        $ic = New-AppIcone $a.Pkg $nome 36; $ic.HorizontalAlignment = 'Left'; [Windows.Controls.Grid]::SetColumn($ic, 1); [void]$g.Children.Add($ic)
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($sp, 2)
        $l1 = New-Object Windows.Controls.StackPanel; $l1.Orientation = 'Horizontal'
        $tn = New-Object Windows.Controls.TextBlock; $tn.Text = $nome; $tn.FontWeight = 'SemiBold'; $tn.FontSize = 14; [void]$l1.Children.Add($tn)
        if ($sis) { $bg = New-Object Windows.Controls.Border; $bg.CornerRadius = 6; $bg.Padding = '7,1'; $bg.Margin = '8,0,0,0'; $bg.Background = (Brush '#3A2F1A'); $bg.BorderBrush = (Brush '#5A4A1F'); $bg.BorderThickness = 1
            $bt = New-Object Windows.Controls.TextBlock; $bt.Text = 'do sistema · só desativar'; $bt.FontSize = 10.5; $bt.Foreground = (Brush '#F5B83D'); $bg.Child = $bt; [void]$l1.Children.Add($bg) }
        [void]$sp.Children.Add($l1)
        $tp = New-Object Windows.Controls.TextBlock; $tp.Text = $a.Pkg; $tp.FontSize = 11.5; $tp.FontFamily = New-Object Windows.Media.FontFamily('Cascadia Mono, Consolas'); $tp.Foreground = (Brush '#9A9AA5'); $tp.TextTrimming = 'CharacterEllipsis'; [void]$sp.Children.Add($tp)
        [void]$g.Children.Add($sp)
        $tu = New-Object Windows.Controls.TextBlock; $tu.VerticalAlignment = 'Center'; $tu.FontSize = 13; [Windows.Controls.Grid]::SetColumn($tu, 3)
        if ($a.Dias) { $tu.Text = "há $($a.Dias) dias"; $tu.Foreground = (Brush '#9A9AA5') } else { $tu.Text = 'nunca aberto'; $tu.Foreground = (Brush '#F5B83D') }
        [void]$g.Children.Add($tu)
        $st = New-Object Windows.Controls.StackPanel; $st.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($st, 4)
        $ts = New-Object Windows.Controls.TextBlock; $ts.Text = $(if ($a.Tam -gt 0) { Fmt $a.Tam } else { '—' }); $ts.HorizontalAlignment = 'Right'; $ts.FontFamily = New-Object Windows.Media.FontFamily('Cascadia Mono, Consolas'); $ts.FontSize = 13; [void]$st.Children.Add($ts)
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 4; $pb.Margin = '0,5,0,0'; $pb.Maximum = 100; $pb.Value = [Math]::Max(1, 100 * $a.Tam / $mx); [void]$st.Children.Add($pb)
        [void]$g.Children.Add($st)
        $row.Child = $g; [void]$U.Lista.Children.Add($row)
    }
    if (-not $l.Count) { $v = New-Object Windows.Controls.TextBlock; $v.Text = 'Nenhum app neste filtro.'; $v.Margin = '10,20'; $v.Foreground = (Brush '#9A9AA5'); [void]$U.Lista.Children.Add($v) }
    Update-AppsSemUsoResumo; Start-IconesFila
}
function Invoke-AppsSemUsoAcao([string]$acao) {
    $U = $script:AppsUI; $sel = @($U.Apps | Where-Object { $U.Sel.Contains($_.Pkg) } | ForEach-Object { $_.Pkg }); if (-not $sel.Count) { return }
    if (-not (Need-Device)) { return }
    if ($acao -eq 'remover') {
        $sis = @($sel | Where-Object { Test-AppSistema $_ }); $sel = @($sel | Where-Object { -not (Test-AppSistema $_) })
        if (-not $sel.Count) { Show-AviSo 'Os apps marcados são do sistema e só podem ser desativados. Use o botão Desativar.' 'Apps do sistema'; return }
        if (-not (Confirm "Desinstalar $($sel.Count) app(s) do celular?$(if ($sis.Count) { "`n`n$($sis.Count) app(s) do sistema marcados ficam de fora (use Desativar)." })`n`nDá para reinstalar pela Play Store depois." -Titulo 'Desinstalar apps' -Perigo)) { return }
    } elseif (-not (Confirm "Desativar $($sel.Count) app(s)? Eles somem do celular e param de rodar, mas continuam instalados. Dá para reativar na aba Apps." -Titulo 'Desativar apps')) { return }
    Start-Task $(if ($acao -eq 'remover') { 'Desinstalar apps sem uso' } else { 'Desativar apps sem uso' }) {
        $ok = New-Object System.Collections.ArrayList
        foreach ($p in @($Arg.P)) {
            $o = if ($Arg.A -eq 'remover') { "$(A shell "pm uninstall --user 0 $p")" } else { "$(A shell "pm disable-user --user 0 $p")" }
            if ($o -match 'Success|disabled') { [void]$ok.Add($p); Log "$(if ($Arg.A -eq 'remover') { 'Desinstalado' } else { 'Desativado' }): $p" } else { Log "Não deu certo em $p`: $($o.Trim())" }
        }
        Send 'MobAppsTirados' @{ P = @($ok) }
    } @{ P = $sel; A = $acao }
}
$Handlers['MobAppsTirados'] = { param($v)
    $fora = @($v.P); if (-not $fora.Count) { return }
    if ($script:MobAvisos) { $script:MobAvisos.Apps = @(@($script:MobAvisos.Apps) | Where-Object { $fora -notcontains $_.Pkg }) }
    try { Show-MobAvisos } catch {}
    $U = $script:AppsUI
    if ($U -and $U.J.W.IsVisible) { foreach ($p in $fora) { [void]$U.Sel.Remove($p) }; $U.Apps = @($script:MobAvisos.Apps); Update-AppsSemUsoLista }
}
function Show-MobAppsSemUso {
    $ap = @($script:MobAvisos.Apps); if (-not $ap.Count) { return }
    $tot = 0.0; foreach ($a in $ap) { $tot += $a.Tam }
    $U = @{ Sel = New-Object 'System.Collections.Generic.HashSet[string]'; Filtro = 'todos'; Busca = ''; Ordem = 0; Apps = $ap; Chips = New-Object System.Collections.ArrayList }
    $script:AppsUI = $U
    $j = New-JanelaRodin 1060 'Apps sem uso no celular' "$($ap.Count) apps não foram abertos nos últimos 60 dias e ocupam $(Fmt $tot). Marque os que quer tirar." (New-ImgTile 'avDisco' 46 42)
    $U.J = $j
    $barra = New-Object Windows.Controls.DockPanel; $barra.Margin = '0,0,0,12'
    $dir = New-Object Windows.Controls.StackPanel; $dir.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($dir, 'Right')
    $tb = New-Object Windows.Controls.TextBox; $tb.Width = 220; $tb.Margin = '0,0,8,0'; $tb.ToolTip = 'Procurar app pelo nome ou pelo pacote'; $tb.VerticalContentAlignment = 'Center'
    $tb.Add_TextChanged({ param($s) $script:AppsUI.Busca = $s.Text.Trim(); Update-AppsSemUsoLista }); [void]$dir.Children.Add($tb)
    $cb = New-Object Windows.Controls.ComboBox; $cb.Width = 190; foreach ($o in @('Maior primeiro', 'Mais tempo sem uso', 'Nome')) { [void]$cb.Items.Add($o) }; $cb.SelectedIndex = 0
    $cb.Add_SelectionChanged({ param($s) $script:AppsUI.Ordem = $s.SelectedIndex; Update-AppsSemUsoLista }); [void]$dir.Children.Add($cb)
    [void]$barra.Children.Add($dir)
    $wp = New-Object Windows.Controls.WrapPanel
    foreach ($f in @(@('todos', 'Todos'), @('nunca', 'Nunca abertos'), @('meses', 'Mais de 6 meses'), @('grandes', 'Acima de 500 MB'))) {
        $c = New-BotaoRodin $f[1] 'ghost'; $c.Tag = $f; $c.Margin = '0,0,6,0'; $c.Padding = '12,6'
        $c.Add_Click({ param($s) $script:AppsUI.Filtro = $s.Tag[0]; Update-AppsSemUsoLista }); [void]$U.Chips.Add($c); [void]$wp.Children.Add($c) }
    [void]$barra.Children.Add($wp); [void]$j.Corpo.Children.Add($barra)
    $cab = New-Object Windows.Controls.Grid; $cab.Margin = '10,0,10,4'
    foreach ($w in @(34, 50, '*', 140, 160)) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $(if ($w -eq '*') { New-Object Windows.GridLength(1, 'Star') } else { New-Object Windows.GridLength($w) }); [void]$cab.ColumnDefinitions.Add($cd) }
    $ckt = New-Object Windows.Controls.CheckBox; $ckt.ToolTip = 'Marcar todos os que estão na lista'
    $ckt.Add_Click({ param($s) $U = $script:AppsUI; foreach ($a in @(Get-AppsSemUsoVisiveis)) { if ($s.IsChecked) { [void]$U.Sel.Add($a.Pkg) } else { [void]$U.Sel.Remove($a.Pkg) } }; Update-AppsSemUsoLista }); [void]$cab.Children.Add($ckt)
    foreach ($h in @(@(2, 'APP', 'Left'), @(3, 'ÚLTIMO USO', 'Left'), @(4, 'ESPAÇO', 'Right'))) { $t = New-Object Windows.Controls.TextBlock; $t.Text = $h[1]; $t.FontSize = 11; $t.Foreground = (Brush '#9A9AA5'); $t.HorizontalAlignment = $h[2]; $t.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($t, $h[0]); [void]$cab.Children.Add($t) }
    [void]$j.Corpo.Children.Add($cab)
    $sv = New-Object Windows.Controls.ScrollViewer; $sv.Height = 430; $sv.VerticalScrollBarVisibility = 'Auto'
    $bl = New-Object Windows.Controls.Border; $bl.CornerRadius = 12; $bl.BorderThickness = 1; $bl.BorderBrush = (Brush '#2E2E34'); $bl.Background = (Brush '#1E1E22'); $bl.Child = $sv
    $U.Lista = New-Object Windows.Controls.StackPanel; $sv.Content = $U.Lista; [void]$j.Corpo.Children.Add($bl)
    $nota = New-Object Windows.Controls.TextBlock; $nota.Text = 'Desinstalar tira o app do celular (dá para reinstalar pela Play Store). Apps do sistema só podem ser desativados. Os ícones vêm da Play Store.'; $nota.FontSize = 11.5; $nota.Foreground = (Brush '#9A9AA5'); $nota.Margin = '2,8,0,0'; $nota.TextWrapping = 'Wrap'
    [void]$j.Corpo.Children.Add($nota)
    $rd = New-Object Windows.Controls.DockPanel
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($bs, 'Right')
    $b1 = New-BotaoRodin 'Abrir na aba Apps' 'ghost'; $b1.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close(); Set-SubAba $wpMobAbas 'Apps' })
    $U.BtnDesat = New-BotaoRodin 'Desativar' 'ghost'; $U.BtnDesat.Add_Click({ Invoke-AppsSemUsoAcao 'desativar' })
    $U.BtnDes = New-BotaoRodin 'Desinstalar' 'perigo'; $U.BtnDes.Add_Click({ Invoke-AppsSemUsoAcao 'remover' })
    [void]$bs.Children.Add($b1); [void]$bs.Children.Add($U.BtnDesat); [void]$bs.Children.Add($U.BtnDes); [void]$rd.Children.Add($bs)
    $U.Resumo = New-Object Windows.Controls.TextBlock; $U.Resumo.VerticalAlignment = 'Center'; $U.Resumo.FontSize = 14; [void]$rd.Children.Add($U.Resumo)
    $j.Rodape.Child = $rd
    Update-AppsSemUsoLista
    [void]$j.W.ShowDialog()
}

# ================================================================= ABRIR UM APP NA TV (janela) e a fileira "Abrir na TV"
$jobTvLanc = {
    $lb = New-Object System.Collections.ArrayList; $ln2 = New-Object System.Collections.ArrayList
    foreach ($c in @('LEANBACK_LAUNCHER', 'LAUNCHER')) {
        foreach ($ln in ("$(A shell "cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.$c")" -split "`r?`n")) {
            if ($ln -match '^\s*([A-Za-z0-9_.]+)/') { if ($c -eq 'LEANBACK_LAUNCHER') { [void]$lb.Add($matches[1]) } else { [void]$ln2.Add($matches[1]) } } } }
    $t = New-Object System.Collections.ArrayList
    foreach ($ln in ("$(A shell 'pm list packages -3')" -split "`r?`n")) { if ($ln -match '^package:(\S+)') { [void]$t.Add($matches[1]) } }
    Send 'TvLanc' @{ Lb = @($lb | Select-Object -Unique); Ln = @($ln2 | Select-Object -Unique); Todos = @(@($t) + @($lb) + @($ln2) | Select-Object -Unique) }
}
# abre pelo menu de TV; se o app só tem a tela comum (ou a TV Box não tem menu de TV), abre por ela
function Get-TvAbrirCmd([string]$p) { "monkey -p $p -c android.intent.category.LEANBACK_LAUNCHER 1 2>&1 | grep -q 'Events injected: 1' || monkey -p $p -c android.intent.category.LAUNCHER 1" }
function Open-TvApp([string]$p, [string]$nome) {
    TvAdb "shell `"$(Get-TvAbrirCmd $p)`""; Log "Abrindo $(if ($nome) { $nome } else { $p }) na TV..."
}
function Update-TvAppGrade {
    $U = $script:TvAppUI; if (-not $U) { return }; $U.Grade.Children.Clear()
    $l = @($(if ($U.Todos) { $U.Lista.Todos } else { @(@($U.Lista.Lb) + @($U.Lista.Ln) | Select-Object -Unique) }))
    $l = @($l | Where-Object { $_ } | Sort-Object { Get-NomeApp $_ })
    if ($U.Busca) { $q = $U.Busca; $l = @($l | Where-Object { $_ -like "*$q*" -or (Get-NomeApp $_) -like "*$q*" }) }
    foreach ($p in $l) {
        $nome = Get-NomeApp $p
        $b = New-Object Windows.Controls.Button; try { $b.Style = $win.FindResource('Ghost') } catch {}; $b.Margin = '0,0,8,8'; $b.Padding = '6,10'; $b.Tag = $p; $b.ToolTip = $p; $b.HorizontalContentAlignment = 'Stretch'
        if ($U.Sel -eq $p) { $b.BorderBrush = (Brush $AccentHex); $b.Background = (Brush ('#26' + $script:AccentRgb)) }
        $sp = New-Object Windows.Controls.StackPanel
        $ic = New-AppIcone $p $nome 44; $ic.HorizontalAlignment = 'Center'; [void]$sp.Children.Add($ic)
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $nome; $t.FontWeight = 'SemiBold'; $t.FontSize = 13; $t.Margin = '0,8,0,0'; $t.HorizontalAlignment = 'Center'; $t.TextTrimming = 'CharacterEllipsis'; [void]$sp.Children.Add($t)
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $p; $t2.FontSize = 10; $t2.FontFamily = New-Object Windows.Media.FontFamily('Cascadia Mono, Consolas'); $t2.Foreground = (Brush '#9A9AA5'); $t2.HorizontalAlignment = 'Center'; $t2.TextTrimming = 'CharacterEllipsis'; [void]$sp.Children.Add($t2)
        $b.Content = $sp
        $b.Add_Click({ param($s) $script:TvAppUI.Sel = [string]$s.Tag; $script:TvAppUI.BtnAbrir.Content = "Abrir $(Get-NomeApp $s.Tag) na TV"; $script:TvAppUI.BtnAbrir.IsEnabled = $true; Update-TvAppGrade })
        $b.Add_MouseDoubleClick({ param($s) $script:TvAppUI.Sel = [string]$s.Tag; Invoke-TvAppAbrir $s })
        [void]$U.Grade.Children.Add($b)
    }
    if (-not $l.Count) { $v = New-Object Windows.Controls.TextBlock; $v.Text = $(if ($U.Carregado) { 'Nenhum app encontrado.' } else { 'Carregando os apps da TV...' }); $v.Foreground = (Brush '#9A9AA5'); $v.Margin = '4,10'; [void]$U.Grade.Children.Add($v) }
    Start-IconesFila
}
function Invoke-TvAppAbrir($origem, [string]$pkg = '') {
    $U = $script:TvAppUI; $p = if ($pkg) { $pkg } else { $U.Sel }; if (-not $p) { return }
    $nome = Get-NomeApp $p; Open-TvApp $p $nome
    if ($U.Fixar.IsChecked) {
        $l = @(@($script:Cfg.TvAppsFixos) | Where-Object { $_ -and "$($_.Pkg)" -ne $p })
        if (@('com.google.android.youtube.tv', 'com.netflix.ninja', 'com.amazon.amazonvideo.livingroom', 'com.disney.disneyplus', 'com.globo.globotv') -notcontains $p) {
            $script:Cfg.TvAppsFixos = @(@($l) + @([pscustomobject]@{ Pkg = $p; Nome = $nome }) | Select-Object -Last 8); Save-Cfg; Show-TvAppsFileira }
    }
    try { [Windows.Window]::GetWindow($origem).Close() } catch {}
}
$Handlers['TvLanc'] = { param($v)
    $script:TvLeanback = @($v.Lb)
    $U = $script:TvAppUI; if (-not $U) { return }
    $U.Lista = $v; $U.Carregado = $true
    $n = @(@($v.Lb) + @($v.Ln) | Select-Object -Unique).Count
    try { $U.J.Sub.Text = "$n apps instalados na $(if ($script:TvInfo -and $script:TvInfo.Nome) { $script:TvInfo.Nome } else { 'TV' }). Clique em um e depois em Abrir (ou clique duas vezes)." } catch {}
    Update-TvAppGrade
}
function Show-TvAbrirApp {
    if (-not (Need-Tv)) { return }
    $U = @{ Todos = $false; Busca = ''; Sel = $null; Lista = @{ Lb = @(); Ln = @(); Todos = @() }; Carregado = $false }; $script:TvAppUI = $U
    $ig = New-Object Windows.Controls.Border; $ig.Width = 46; $ig.Height = 46; $ig.CornerRadius = 12; $ig.Background = (Brush $AccentHex)
    $gt = New-Object Windows.Controls.TextBlock; $gt.Text = [string][char]0xE7F4; $gt.FontFamily = New-Object Windows.Media.FontFamily('Segoe Fluent Icons, Segoe MDL2 Assets'); $gt.FontSize = 20; $gt.Foreground = (Brush '#FFFFFFFE'); $gt.HorizontalAlignment = 'Center'; $gt.VerticalAlignment = 'Center'; $ig.Child = $gt
    $j = New-JanelaRodin 920 'Abrir um app na TV' 'Carregando os apps instalados na TV...' $ig; $U.J = $j
    $barra = New-Object Windows.Controls.DockPanel; $barra.Margin = '0,0,0,12'
    $ct = New-Object Windows.Controls.CheckBox; $ct.Content = 'Mostrar todos os apps instalados'; $ct.VerticalAlignment = 'Center'; $ct.Margin = '12,0,0,0'; [Windows.Controls.DockPanel]::SetDock($ct, 'Right')
    $ct.Add_Click({ param($s) $script:TvAppUI.Todos = [bool]$s.IsChecked; Update-TvAppGrade }); [void]$barra.Children.Add($ct)
    $tb = New-Object Windows.Controls.TextBox; $tb.ToolTip = 'Procurar app'; $tb.VerticalContentAlignment = 'Center'; $tb.Add_TextChanged({ param($s) $script:TvAppUI.Busca = $s.Text.Trim(); Update-TvAppGrade }); [void]$barra.Children.Add($tb)
    [void]$j.Corpo.Children.Add($barra)
    $sv = New-Object Windows.Controls.ScrollViewer; $sv.Height = 340; $sv.VerticalScrollBarVisibility = 'Auto'
    $U.Grade = New-Object Windows.Controls.Primitives.UniformGrid; $U.Grade.Columns = 6; $U.Grade.VerticalAlignment = 'Top'; $sv.Content = $U.Grade; [void]$j.Corpo.Children.Add($sv)
    $pk = New-Object Windows.Controls.DockPanel; $pk.Margin = '0,10,0,0'
    $tpk = New-Object Windows.Controls.TextBlock; $tpk.Text = 'Não está na lista? Pacote:'; $tpk.Foreground = (Brush '#9A9AA5'); $tpk.VerticalAlignment = 'Center'; $tpk.Margin = '0,0,10,0'; [Windows.Controls.DockPanel]::SetDock($tpk, 'Left'); [void]$pk.Children.Add($tpk)
    $bpk = New-BotaoRodin 'Abrir' 'ghost'; [Windows.Controls.DockPanel]::SetDock($bpk, 'Right'); [void]$pk.Children.Add($bpk)
    $tbp = New-Object Windows.Controls.TextBox; $tbp.FontFamily = New-Object Windows.Media.FontFamily('Cascadia Mono, Consolas'); $tbp.ToolTip = 'ex.: com.spotify.tv.android'; $tbp.VerticalContentAlignment = 'Center'; [void]$pk.Children.Add($tbp); $U.TbPkg = $tbp
    $bpk.Add_Click({ param($s) $p = $script:TvAppUI.TbPkg.Text.Trim(); if ($p -match '^[A-Za-z0-9_.]+$') { Invoke-TvAppAbrir $s $p } })
    [void]$j.Corpo.Children.Add($pk)
    $rd = New-Object Windows.Controls.DockPanel
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($bs, 'Right')
    $bc = New-BotaoRodin 'Cancelar' 'ghost'; $bc.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    $U.BtnAbrir = New-BotaoRodin 'Abrir na TV'; $U.BtnAbrir.IsEnabled = $false; $U.BtnAbrir.IsDefault = $true; $U.BtnAbrir.Add_Click({ param($s) Invoke-TvAppAbrir $s })
    [void]$bs.Children.Add($bc); [void]$bs.Children.Add($U.BtnAbrir); [void]$rd.Children.Add($bs)
    $U.Fixar = New-Object Windows.Controls.CheckBox; $U.Fixar.Content = 'Fixar o app escolhido na fileira "Abrir na TV"'; $U.Fixar.IsChecked = $true; $U.Fixar.VerticalAlignment = 'Center'; [void]$rd.Children.Add($U.Fixar)
    $j.Rodape.Child = $rd
    Update-TvAppGrade
    Start-Task 'Apps da TV' $jobTvLanc $null $Sync.TvSerial
    [void]$j.W.ShowDialog()
    $script:TvAppUI = $null
}
function Show-TvAppsFileira {
    $wpTvApps.Children.Clear()
    $l = @(@('YouTube', 'com.google.android.youtube.tv'), @('Netflix', 'com.netflix.ninja'), @('Prime Video', 'com.amazon.amazonvideo.livingroom'), @('Disney+', 'com.disney.disneyplus'), @('Globoplay', 'com.globo.globotv'))
    foreach ($f in @($script:Cfg.TvAppsFixos)) { if ($f -and $f.Pkg) { $l += , @("$($f.Nome)", "$($f.Pkg)", 'fixo') } }
    foreach ($ap in $l) {
        $b = New-Object Windows.Controls.Button; $b.Tag = $ap[1]; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,6,6'; $b.Padding = '10,6'
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        $ic = New-AppIcone $ap[1] $ap[0] 22; $ic.Margin = '0,0,9,0'; [void]$sp.Children.Add($ic)
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $ap[0]; $t.VerticalAlignment = 'Center'; [void]$sp.Children.Add($t); $b.Content = $sp
        $b.Add_Click({ param($s) Open-TvApp ([string]$s.Tag) (Get-NomeApp ([string]$s.Tag)) })
        if ($ap.Count -gt 2) {
            $m = New-Object Windows.Controls.ContextMenu; $mi = New-Object Windows.Controls.MenuItem; $mi.Header = 'Tirar da fileira'; $mi.Tag = $ap[1]
            $mi.Add_Click({ param($x) $script:Cfg.TvAppsFixos = @(@($script:Cfg.TvAppsFixos) | Where-Object { $_ -and "$($_.Pkg)" -ne [string]$x.Tag }); Save-Cfg; Show-TvAppsFileira }); [void]$m.Items.Add($mi); $b.ContextMenu = $m; $b.ToolTip = 'Clique com o botão direito para tirar da fileira' }
        [void]$wpTvApps.Children.Add($b)
    }
    $bo = New-Object Windows.Controls.Button; $bo.Style = $win.FindResource('Ghost'); $bo.Margin = '0,0,6,6'; $bo.Padding = '10,6'
    $so = New-Object Windows.Controls.StackPanel; $so.Orientation = 'Horizontal'
    $go = New-Object Windows.Controls.TextBlock; $go.Text = [string][char]0xE710; $go.FontFamily = New-Object Windows.Media.FontFamily('Segoe Fluent Icons, Segoe MDL2 Assets'); $go.Margin = '0,0,8,0'; $go.VerticalAlignment = 'Center'; [void]$so.Children.Add($go)
    $to = New-Object Windows.Controls.TextBlock; $to.Text = 'Outro'; [void]$so.Children.Add($to); $bo.Content = $so
    $bo.Add_Click({ Show-TvAbrirApp }); [void]$wpTvApps.Children.Add($bo)
    if ($script:JanelaAberta) { Start-IconesFila }
}

$btnPair.Add_Click({ if ($Sync.Adb -and $txtPairIp.Text.Trim() -and $txtWifiCode.Text.Trim()) { $btnPair.IsEnabled = $false; $tPairRes.Text = 'Pareando...'; $tPairRes.Foreground = Brush '#B9B9C2'; Start-Task 'Parear por Wi-Fi' $jobPair @{ Ip = $txtPairIp.Text.Trim(); Code = ($txtWifiCode.Text -replace '\s', '') } } elseif (-not $Sync.Adb) { Log 'Baixe o ADB primeiro.' } else { $tPairRes.Text = 'Preencha o IP:porta de pareamento e o código.'; $tPairRes.Foreground = Brush '#F5B83D' } })
$btnConnect.Add_Click({ if ($Sync.Adb -and $txtWifiIp.Text.Trim() -match ':\d+$') { $btnConnect.IsEnabled = $false; $tConnRes.Text = 'Conectando...'; $tConnRes.Foreground = Brush '#B9B9C2'; Start-Task 'Conectar por Wi-Fi' $jobConnect $txtWifiIp.Text.Trim() } elseif ($Sync.Adb) { $tConnRes.Text = 'Digite o IP e a porta, por exemplo 192.168.1.75:41235.'; $tConnRes.Foreground = Brush '#F5B83D' } else { Log 'Digite o IP:porta mostrado em Depuração por Wi-Fi (não a porta de pareamento).' } })

$jobAndDiag = {
    $sb = New-Object System.Text.StringBuilder
    function L($t) { [void]$sb.AppendLine($t) }
    . ([scriptblock]::Create($Arg.Fun)); $props = A shell getprop; if ("$props" -match '(?i)^\s*(adb(\.exe)?: |error: )|device .{0,60}not found') { Send 'AndDiagErro' 'O celular não respondeu. Confira se ele ainda está conectado e tente de novo.'; return }
    function PropA($k) { if ($props -match ("\[" + [regex]::Escape($k) + "\]: \[(.*?)\]")) { $matches[1] } else { ("$(A shell "getprop $k")" -replace '[\r\n]', '').Trim() } }
    $marca = PropA 'ro.product.manufacturer'; $modelo = PropA 'ro.product.model'; $nome = PropA 'ro.product.marketname'
    if (-not $nome) { $nome = PropA 'ro.config.marketing_name' }
    L "== APARELHO =="
    L ("{0} {1} {2}" -f $marca, $modelo, $(if ($nome) { "($nome)" } else { '' }))
    L ("Android {0} (SDK {1})   Build: {2}" -f (PropA 'ro.build.version.release'), (PropA 'ro.build.version.sdk'), (PropA 'ro.build.display.id'))
    $one = PropA 'ro.build.version.oneui'
    if ($one -match '^\d+$') { $oi = [int]$one; $one = '{0}.{1}' -f [math]::Floor($oi / 10000), [math]::Floor(($oi % 10000) / 100) }
    if ($one) { L ("One UI: {0}" -f $one) }
    $soc = PropA 'ro.soc.model'; if (-not $soc) { $soc = PropA 'ro.board.platform' }; L ("Processador: {0} {1}" -f (PropA 'ro.soc.manufacturer'), $soc)
    $sp = PropA 'ro.build.version.security_patch'
    L ("Patch de segurança: {0}" -f $sp)
    $upt = A shell 'cat /proc/uptime'; $up = [double](($upt -split '\s+')[0])
    $ut = [TimeSpan]::FromSeconds($up); L ("Ligado há: {0}d {1}h {2}min" -f $ut.Days, $ut.Hours, $ut.Minutes)
    L ""
    L "== BATERIA =="
    $b = A shell 'dumpsys battery'
    function BV($k) { if ($b -match ("(?m)^\s*" + [regex]::Escape($k) + ":\s*(.+)$")) { $matches[1].Trim() } else { '' } }
    $lvl = [int](BV 'level'); $temp = [double](BV 'temperature') / 10; $volt = BV 'voltage'
    $hmap = @{ '1' = 'Desconhecida'; '2' = 'Boa'; '3' = 'Superaquecida'; '4' = 'Esgotada (trocar)'; '5' = 'Sobretensão'; '6' = 'Falha'; '7' = 'Fria' }
    $hl = BV 'health'; $smap = @{ '1' = 'desconhecido'; '2' = 'carregando'; '3' = 'descarregando'; '4' = 'não carregando'; '5' = 'cheia' }
    L ("Nível: {0}% ({1})   Temperatura: {2:N1}°C   Tensão: {3} mV" -f $lvl, $smap["$(BV 'status')"], $temp, $volt)
    L ("Saúde: {0}   Tecnologia: {1}" -f $hmap[$hl], (BV 'technology'))
    $cc = BV 'Charge counter'
    $full = $null
    if ($cc -and $lvl -gt 0) { $full = [math]::Round(([double]$cc / 1000) / ($lvl / 100)); L ("Capacidade estimada atual: ~{0} mAh (compare com a capacidade original do seu modelo)" -f $full) }
    $cyc = (A shell 'cat /sys/class/power_supply/battery/cycle_count 2>/dev/null').Trim()
    if ($cyc -match '^\d+$') { L "Ciclos de carga: $cyc" }
    L ""
    L "== ARMAZENAMENTO E MEMÓRIA =="
    $dfT = A shell 'df -k /data'; $df = ($dfT.Trim() -split "`n")[-1] -split '\s+'
    $tot = [double]$df[1] * 1KB; $usd = [double]$df[2] * 1KB; $av = [double]$df[3] * 1KB
    $pf = if ($tot) { 100 * $av / $tot } else { 100 }
    L ("Armazenamento: {0} livres de {1} ({2:N0}% livre)" -f (Fmt $av), (Fmt $tot), $pf)
    $mi = A shell 'cat /proc/meminfo'
    $mt = if ($mi -match 'MemTotal:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    $ma = if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    if ($mt) { L ("RAM: {0} disponíveis de {1}" -f (Fmt $ma), (Fmt $mt)) }
    $nu = @((A shell 'pm list packages -3') -split "`n" | Where-Object { $_ -match 'package:' }).Count
    L ("Apps instalados por você: {0}" -f $nu)
    L ""
    L "== TEMPERATURAS =="
    $th = A shell 'dumpsys thermalservice'
    $seen = @{}
    foreach ($m in [regex]::Matches($th, 'mValue=([\d\.\-]+), mType=\d+, mName=([^,]+)')) {
        $n = $m.Groups[2].Value; if ($seen[$n]) { continue }; $seen[$n] = 1
        $v = [double]$m.Groups[1].Value; if ($v -le 0) { continue }
        L ("  {0,-22} {1:N1}°C" -f $n, $v)
        if ($seen.Count -ge 10) { break }
    }
    if (-not $seen.Count) { L '  (sensores não disponíveis neste aparelho)' }
    L ""
    L "== APPS QUE MAIS USAM MEMÓRIA =="
    $mem = A shell 'dumpsys meminfo'
    if ($mem -match 'Total [PR]SS by process:\s*\r?\n((?:.*\r?\n){1,8})') { foreach ($ln in ($matches[1] -split "`n")) { if ($ln.Trim()) { L ("  " + $ln.Trim()) } } }
    L ""
    L "== PROBLEMAS E DICAS =="
    $dg = Get-MobDiag (Get-AnDados @{ K = 'And'; Cfg = @{}; Mod = $modelo; And = (PropA 'ro.build.version.release'); Patch = $sp; Up = $upt; Bat = $b; Mem = $mi; Df = $dfT }) $(if ($lvl -ge 30) { $full }) $cyc (Get-Date); $pr = @($dg.Itens | Where-Object { $_.P }); $score = $dg.Score
    if ($pr.Count) { foreach ($t in $pr) { L "• $($t.Tx) (-$($t.P))" } } else { L '• Nenhum problema encontrado.' }
    $nv = $nome; if (-not $nv) { $nv = "$(A shell 'settings get global device_name')".Trim(); if ($nv -eq 'null' -or $nv -match '[\r\n]|(?i)exception|error') { $nv = '' } }
    $sr = $Sync.Serial; if ($Ser) { $sr = $Ser }
    Send 'AndInfo' @{ Text = $sb.ToString(); Score = $score; Itens = $dg.Itens; Nome = $(if ($nv) { $nv } else { $modelo }); And = (PropA 'ro.build.version.release'); Bat = @{ Serial = $sr; Modelo = $modelo; Nivel = $lvl; Temp = $temp; Cap = $full; Saude = $hmap[$hl] } }
}
$btnAndDiag.Add_Click({ if (Need-Device) { $btnAndDiag.IsEnabled = $false; $tAndSub.Text = 'Lendo o celular...'; Start-Task 'Diagnóstico do celular' $jobAndDiag @{ Fun = $script:AnFun } } else { $tAndSub.Text = 'Nenhum celular conectado. Conecte e tente de novo.' } })
$Handlers['AndDiagErro'] = { param($v) $btnAndDiag.IsEnabled = $true; $tAndSub.Text = "$v" }
$Handlers['AndGrandes'] = { param($v) Show-Aviso $v 'Arquivos grandes no celular' }
function Invoke-DiagAcao([string]$A) { switch ($A) { 'reini' { Invoke-Clique $btnAndReboot } 'grandes' { Invoke-Clique $btnAndGrandes } 'mem' { Invoke-Clique $btnKillBg } 'patch' { Invoke-AnParte 'And' 'patch' } } }
function Show-AndDiag($V) {
    $btnAndDiag.IsEnabled = $true; $btnAndDiag.Content = 'Fazer de novo'; $n = [int]$V.Score; $cor = if ($n -ge 80) { '#3DDC84' } elseif ($n -ge 60) { '#F5B83D' } else { '#FF5C5C' }
    $g = New-Anel $n 64 $cor; $x = New-CjT "$n" 19 '#FFFFFF' 'Bold'; $x.HorizontalAlignment = 'Center'; $x.VerticalAlignment = 'Center'; [void]$g.Children.Add($x); $bdAndAnel.Child = $g; $bdAndAnel.Visibility = 'Visible'
    $tAndTit.Text = $(if ($n -ge 80) { 'Seu celular está bem' } elseif ($n -ge 60) { 'Seu celular precisa de atenção' } else { 'Seu celular tem problemas para resolver' }); $tAndSub.Text = "$($V.Nome)$(if ($V.And) { " · Android $($V.And)" })"
    $lin = { param($e, $d) $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,8,0,8'; $z.Child = New-CjLado $e $d; $z }
    $spAndItens.Children.Clear(); foreach ($i in @($V.Itens)) { $w = New-Object Windows.Controls.StackPanel; $w.Orientation = 'Horizontal'; $x = New-CjT $i.V 14 '#FFFFFF' 'SemiBold'; $x.VerticalAlignment = 'Center'; $x.Margin = '8,0,10,0'; [void]$w.Children.Add($x); $s = New-CjSelo $i.S $i.C; $s.MinWidth = 78; $s.Child.HorizontalAlignment = 'Center'; [void]$w.Children.Add($s); $e = New-CjT $i.N 14 '#C8C8D0'; $e.VerticalAlignment = 'Center'; [void]$spAndItens.Children.Add((& $lin $e $w)) }
    $bdAndFazer.Visibility = 'Visible'; $spAndFazer.Children.Clear(); $x = New-CjT 'O que fazer' 16 '#FFFFFF' 'SemiBold'; $x.Margin = '0,0,0,8'; [void]$spAndFazer.Children.Add($x); $pr = @($V.Itens | Where-Object { $_.P } | Sort-Object { $_.P } -Descending)
    foreach ($i in $pr) { $e = New-CjT $i.Tx 14; $e.VerticalAlignment = 'Center'; $b = if ($i.Ac) { New-CjBtn $i.Bt 'Ghost' $i.Ac { param($o) Invoke-DiagAcao ([string]$o.Tag) } } else { New-Object Windows.Controls.StackPanel }; $b.Margin = '10,0,0,0'; $b.VerticalAlignment = 'Center'; [void]$spAndFazer.Children.Add((& $lin $e $b)) }
    if (-not $pr.Count) { [void]$spAndFazer.Children.Add((& $lin (New-CjT 'Nada para resolver agora.' 14) (New-Object Windows.Controls.StackPanel))) }
    $e = New-CjT 'Sensores de temperatura, apps que mais usam memória e histórico da bateria' 13 '#9A9AA5'; $e.VerticalAlignment = 'Center'; $txtAndInfo.Visibility = 'Collapsed'
    $b = New-CjBtn 'Ver detalhes' 'Ghost' $null { param($o) $ab = $txtAndInfo.Visibility -ne 'Visible'; $txtAndInfo.Visibility = $(if ($ab) { 'Visible' } else { 'Collapsed' }); $o.Content = $(if ($ab) { 'Esconder detalhes' } else { 'Ver detalhes' }) }; $b.Margin = '10,0,0,0'; [void]$spAndFazer.Children.Add((& $lin $e $b))
}

$btnAndLimpar.Add_Click({
    if (-not (Need-Device)) { return }
    if (-not (Confirm 'Limpar os itens selecionados no celular? Fotos, vídeos e conversas NÃO são apagados.')) { return }
    Start-Task 'Limpeza do celular' {
        function Free { [double](((((A shell 'df -k /data').Trim() -split "`n")[-1]) -split '\s+')[3]) * 1KB }
        $antes = Free
        if ($Arg.Cache) { Log '  Limpando cache dos apps...'; A shell 'pm trim-caches 999999999999' | Out-Null }
        if ($Arg.Thumbs) { Log '  Limpando miniaturas...'; A shell 'rm -rf /sdcard/DCIM/.thumbnails/*' | Out-Null }
        if ($Arg.DataCache) { Log '  Limpando caches em Android/data...'; A shell 'rm -rf /sdcard/Android/data/*/cache/*' | Out-Null }
        if ($Arg.Apk) { $l = A shell 'ls /sdcard/Download/*.apk 2>/dev/null'; if ($l.Trim()) { Log ("  Apagando:`n" + $l.Trim()); A shell 'rm -f /sdcard/Download/*.apk' | Out-Null } }
        Start-Sleep 2
        Log ("Celular: {0} liberados." -f (Fmt ([math]::Max(0, (Free) - $antes))))
    } @{ Cache = [bool]$aCache.IsChecked; Thumbs = [bool]$aThumbs.IsChecked; DataCache = [bool]$aDataCache.IsChecked; Apk = [bool]$aApk.IsChecked }
})
$btnAndGrandes.Add_Click({
    if (Need-Device) {
        Start-Task 'Arquivos grandes no celular' {
            $o = A shell 'find /sdcard/ -type f -size +100M -exec du -m {} + 2>/dev/null'
            $l = @($o -split "`n" | Where-Object { $_ -match '^\s*\d+\s' } | Sort-Object { [int](($_.Trim() -split '\s+')[0]) } -Descending | Select-Object -First 25)
            if ($l.Count) { Log ("Arquivos acima de 100 MB (MB  caminho):`n" + ($l -join "`n") + "`nApague pelo app Meus Arquivos se não precisar."); Send 'AndGrandes' ("Os maiores arquivos do celular:`n`n" + (@($l | Select-Object -First 10 | ForEach-Object { $c = $_.Trim() -split '\s+', 2; "$($c[0]) MB · $($c[1] -replace '^/sdcard/', '')" }) -join "`n") + "`n`nO ROdin não apaga nada daqui. Se não precisar de algum, apague pelo app Meus Arquivos.") } else { Log 'Nenhum arquivo acima de 100 MB.'; Send 'AndGrandes' 'Nenhum arquivo acima de 100 MB.' }
        }
    }
})
$btnAnim05.Add_Click({ if (Need-Device) { Start-Task 'Animações 0,5x' { foreach ($k in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') { A shell "settings put global $k 0.5" | Out-Null } } } })
$btnAnim1.Add_Click({ if (Need-Device) { Start-Task 'Animações normais' { foreach ($k in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') { A shell "settings put global $k 1" | Out-Null } } } })
$btnDexopt.Add_Click({ if ((Need-Device) -and (Confirm 'Otimizar (compilar) todos os apps? Leva de 5 a 20 minutos; deixe o celular conectado. Melhora a abertura dos apps após atualizações.')) { Start-Task 'Otimizar apps do celular' { Log (A shell 'cmd package bg-dexopt-job') } } })
$btnKillBg.Add_Click({ if (Need-Device) { Start-Task 'Fechar apps em 2º plano' { A shell 'am kill-all' | Out-Null } } })
$btnAndReboot.Add_Click({ if ((Need-Device) -and (Confirm 'Reiniciar o celular agora?')) { Start-Task 'Reiniciar celular' { A reboot | Out-Null } } })
$btnScrcpy.Add_Click({
    if (-not (Need-Device)) { return }
    Start-Espelhar $Sync.Serial 'Tela do celular'
})



# ================================================================= APPS (celular e TV) - genérico
$TvBloat = [ordered]@{
    'com.google.android.youtube.tvmusic' = 'YouTube Music'; 'com.google.android.youtube.tvkids' = 'YouTube Kids'; 'com.google.android.play.games' = 'Play Games'
    'com.google.android.videos' = 'Google TV / Play Filmes'; 'com.google.android.music' = 'Play Música'; 'com.google.android.marvin.talkback' = 'TalkBack'
    'com.google.android.feedback' = 'Feedback do Google'; 'com.android.printspooler' = 'Serviço de impressão'; 'com.google.android.tvrecommendations' = 'Recomendações do Google'
    'com.google.android.partnersetup' = 'Partner Setup'; 'com.android.dreams.basic' = 'Protetor de tela básico'; 'com.google.android.backdrop' = 'Protetor Ambient Mode'
    'tv.pluto.android' = 'Pluto TV'; 'com.netflix.ninja' = 'Netflix (se não usa)'; 'com.amazon.amazonvideo.livingroom' = 'Prime Video (se não usa)'
    'com.disney.disneyplus' = 'Disney+ (se não usa)'; 'com.spotify.tv.android' = 'Spotify (se não usa)'; 'com.globo.globoplay' = 'Globoplay (se não usa)'
    'com.google.android.katniss' = 'Pesquisa por voz (desativa o microfone do controle)'; 'com.facebook.katana' = 'Facebook'
}
$PkgProf = @{
    And = @{ Lv = $lvAnd; Cb = $cbAndFiltro; Busca = $txtAndBusca; Bloat = $AndBloat; Data = $null; Uso = $tAndUso }
    Tv  = @{ Lv = $lvTv;  Cb = $cbTvFiltro;  Busca = $txtTvBusca;  Bloat = $TvBloat;  Data = $null; Uso = $tTvUso }
}
function Get-Ser($k) { if ($k -eq 'Tv') { $Sync.TvSerial } elseif ($k -eq 'Rel') { $Sync.RelSerial } else { $Sync.Serial } }
function Need-Tv {
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro (Dispositivos Android > Celular > Baixar ADB).'; return $false }
    if (-not $Sync.TvSerial) { Log 'TV não conectada. Digite o IP e clique em Conectar.'; return $false }
    $true
}
function Need-For($k) { if ($k -eq 'Tv') { Need-Tv } elseif ($k -eq 'Rel') { [bool]($Sync.Adb -and $Sync.RelSerial) } else { Need-Device } }

$jobPkgs = {
    function PL($f) { @((A shell "pm list packages $f") -split "`r?`n" | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() }) }
    $D = @{ All = (PL ''); User = (PL '-3'); Sys = (PL '-s'); Dis = (PL '-d'); U = (PL '-u'); Last = @{}; Size = @{} }
    # Último uso de cada app (estatísticas de uso do Android)
    $us = A shell "dumpsys usagestats | grep -E 'package=.*lastTime'"
    foreach ($m in [regex]::Matches($us, 'package=(\S+).*?lastTime(?:Used)?="([^"]+)"')) {
        $p = $m.Groups[1].Value; $t = $null
        foreach ($f in 'yyyy-MM-dd HH:mm:ss', 'yyyy-MM-dd HH:mm') { try { $t = [datetime]::ParseExact($m.Groups[2].Value, $f, $null); break } catch {} }
        if ($t -and $t.Year -gt 2000 -and (-not $D.Last[$p] -or $t -gt $D.Last[$p])) { $D.Last[$p] = $t }
    }
    # Tamanho (app + dados), atualizado pelo Android uma vez por dia
    $ds = A shell 'dumpsys diskstats'
    try {
        if ($ds -match 'Package Names:\s*(\[.*?\])') {
            $names = @(($matches[1] | ConvertFrom-Json))
            $a = if ($ds -match 'App Sizes:\s*(\[.*?\])') { @(($matches[1] | ConvertFrom-Json)) } else { @() }
            $b = if ($ds -match 'App Data Sizes:\s*(\[.*?\])') { @(($matches[1] | ConvertFrom-Json)) } else { @() }
            for ($i = 0; $i -lt $names.Count; $i++) { $D.Size[$names[$i]] = [double]$(if ($i -lt $a.Count) { $a[$i] } else { 0 }) + [double]$(if ($i -lt $b.Count) { $b[$i] } else { 0 }) }
        }
    } catch {}
    $up = [double](((A shell 'cat /proc/uptime') -split '\s+')[0])
    Send 'Pkgs' @{ K = $Arg; D = $D }
}
function Load-Pkgs($k) { if (Need-For $k) { Start-Task 'Listar apps' $jobPkgs $k (Get-Ser $k) } }
function Filter-Pkgs($k) {
    $pf = $PkgProf[$k]; $d = $pf.Data; if (-not $d) { return }
    $bl = $pf.Bloat
    $all = @{}; foreach ($p in $d.All) { $all[$p] = 1 }
    $usr = @{}; foreach ($p in $d.User) { $usr[$p] = 1 }
    $dis = @{}; foreach ($p in $d.Dis) { $dis[$p] = 1 }
    $now = Get-Date
    $mk = { param($p, $estado)
        $lt = $d.Last[$p]; $dias = if ($lt) { [int]($now - $lt).TotalDays } else { 99999 }
        $uso = if (-not $lt) { 'sem registro' } elseif ($dias -lt 1) { 'hoje' } elseif ($dias -eq 1) { 'ontem' } else { "há $dias dias" }
        $sz = $d.Size[$p]
        [pscustomobject]@{ Nome = $(if ($bl.Contains($p)) { $bl[$p] } else { ($p -split '\.')[-1] }); Pacote = $p; Tipo = $(if ($usr[$p]) { 'Instalado' } else { 'Sistema' }); Estado = $estado
            Uso = $uso; Dias = $dias; Tamanho = $(if ($sz) { Fmt $sz } else { '' }); Bytes = [double]$sz } }
    $st = { param($p) if ($dis[$p]) { 'Desativado' } else { 'Ativo' } }
    $list = switch ($pf.Cb.SelectedIndex) {
        0 { $d.All | Where-Object { $bl.Contains($_) } | ForEach-Object { & $mk $_ (& $st $_) } }
        1 { $d.User | ForEach-Object { & $mk $_ (& $st $_) } }
        2 { $d.Sys | Where-Object { $all[$_] } | ForEach-Object { & $mk $_ (& $st $_) } }
        3 { @($d.U | Where-Object { -not $all[$_] } | ForEach-Object { & $mk $_ 'Removido' }) + @($d.Dis | ForEach-Object { & $mk $_ 'Desativado' }) }
        4 { $d.User | ForEach-Object { & $mk $_ (& $st $_) } }
    }
    $q = $pf.Busca.Text
    if ($q) { $list = $list | Where-Object { $_.Pacote -like "*$q*" -or $_.Nome -like "*$q*" } }
    $pf.Lv.ItemsSource = if ($pf.Cb.SelectedIndex -eq 4) { @($list | Sort-Object @{ Expression = 'Dias'; Descending = $true }, @{ Expression = 'Bytes'; Descending = $true }) } else { @($list | Sort-Object Nome) }
    $old = @($d.User | Where-Object { -not $d.Last[$_] -or ($now - $d.Last[$_]).TotalDays -ge 90 })
    $oldB = 0; foreach ($p in $old) { $oldB += [double]$d.Size[$p] }
    $pf.Uso.Text = if ($d.Last.Count) { "{0} app(s) instalados por você sem uso há 90 dias ou mais{1}. Escolha 'Menos usados' para ver." -f $old.Count, $(if ($oldB) { " (ocupando $(Fmt $oldB))" } else { '' }) } else { 'Este aparelho não informou o histórico de uso.' }
}
function Pkg-Action($k, [string]$acao) {
    if (-not (Need-For $k)) { return }
    $sel = @($PkgProf[$k].Lv.SelectedItems); if (-not $sel.Count) { Log 'Selecione apps na lista (Ctrl+clique para vários).'; return }
    $txt = @{ remover = 'Remover'; desativar = 'Desativar'; restaurar = 'Restaurar/reativar' }[$acao]
    if (-not (Confirm ("{0} {1} app(s)?`n`n{2}" -f $txt, $sel.Count, (($sel | Select-Object -First 15 | ForEach-Object { "• $($_.Nome) ($($_.Pacote))" }) -join "`n")))) { return }
    Start-Task "$txt apps" {
        foreach ($p in $Arg.Items) {
            $r = switch ($Arg.Acao) {
                'remover'   { if ($p.Tipo -eq 'Instalado') { A shell "pm uninstall $($p.Pacote)" } else { A shell "pm uninstall -k --user 0 $($p.Pacote)" } }
                'desativar' { A shell "pm disable-user --user 0 $($p.Pacote)" }
                'restaurar' { (A shell "cmd package install-existing $($p.Pacote)") + (A shell "pm enable $($p.Pacote)") }
            }
            Log ("  {0}: {1}" -f $p.Pacote, ($r -replace '\s+', ' ').Trim())
        }
        Send 'RefreshPkgs' $Arg.K
    } @{ K = $k; Acao = $acao; Items = @($sel | ForEach-Object { @{ Pacote = $_.Pacote; Tipo = $_.Tipo } }) } (Get-Ser $k)
}
$btnAndApps.Add_Click({ Load-Pkgs 'And' })
$cbAndFiltro.Add_SelectionChanged({ Filter-Pkgs 'And' })
$txtAndBusca.Add_TextChanged({ Filter-Pkgs 'And' })
$btnAndRemover.Add_Click({ Pkg-Action 'And' 'remover' })
$btnAndDesativar.Add_Click({ Pkg-Action 'And' 'desativar' })
$btnAndRestaurar.Add_Click({ Pkg-Action 'And' 'restaurar' })
$btnTvApps.Add_Click({ Load-Pkgs 'Tv' })
function Mark-Old($k) {
    $pf = $PkgProf[$k]; if (-not $pf.Data) { Log 'Clique em Carregar apps primeiro.'; return }
    $pf.Cb.SelectedIndex = 4; Filter-Pkgs $k
    $pf.Lv.SelectedItems.Clear()
    foreach ($i in @($pf.Lv.ItemsSource)) { if ($i.Dias -ge 90 -and $i.Tipo -eq 'Instalado') { [void]$pf.Lv.SelectedItems.Add($i) } }
    Log ("{0} app(s) marcados (sem uso há 90+ dias). Confira a lista e clique em Remover." -f $pf.Lv.SelectedItems.Count)
}
$btnAndAntigos.Add_Click({ Mark-Old 'And' })
$btnTvAntigos.Add_Click({ Mark-Old 'Tv' })

# Loja de apps para a TV (abre a página na Play Store da própria TV)
$TvLoja = @(
    @('Steam Link', 'com.valvesoftware.steamlink', 'Jogue os jogos do PC (Steam) na TV pela rede'),
    @('Moonlight', 'com.limelight', 'Transmite qualquer jogo do PC para a TV (use com o Sunshine no PC)'),
    @('Projectivy Launcher', 'com.spocky.projengmenu', 'Tela inicial leve e sem propagandas'),
    @('Send Files to TV', 'com.yablio.sendfilestotv', 'Envia arquivos e APKs do celular para a TV'),
    @('X-plore', 'com.lonelycatgames.Xplore', 'Gerenciador de arquivos (instala APKs pela TV)'),
    @('Downloader', 'com.esaba.downloader', 'Baixa arquivos digitando um link no controle'),
    @('Button Mapper', 'flar2.homebutton', 'Muda a função dos botões do controle'),
    @('VLC', 'org.videolan.vlc', 'Player de vídeo que abre quase qualquer formato'),
    @('Kodi', 'org.xbmc.kodi', 'Central de mídia para filmes e séries do PC/pendrive'),
    @('Plex', 'com.plexapp.android', 'Assista os vídeos do seu PC na TV'),
    @('YouTube', 'com.google.android.youtube.tv', 'YouTube para TV'),
    @('Netflix', 'com.netflix.ninja', 'Streaming'),
    @('Prime Video', 'com.amazon.amazonvideo.livingroom', 'Streaming'),
    @('Disney+', 'com.disney.disneyplus', 'Streaming'),
    @('Spotify', 'com.spotify.tv.android', 'Música'),
    @('Twitch', 'tv.twitch.android.app', 'Lives de jogos')
)
function Show-TvLoja {
    $inst = @{}; if ($PkgProf.Tv.Data) { foreach ($p in $PkgProf.Tv.Data.All) { $inst[$p] = 1 } }
    $lvTvLoja.ItemsSource = @($TvLoja | ForEach-Object { [pscustomobject]@{ Nome = $_[0]; Pacote = $_[1]; Desc = $_[2]; Status = $(if (-not $PkgProf.Tv.Data) { '' } elseif ($inst[$_[1]]) { '✓ instalado' } else { '—' }) } })
}
Show-TvLoja
$btnTvLoja.Add_Click({
    $i = $lvTvLoja.SelectedItem; if (-not $i) { Log 'Escolha um app na lista.'; return }
    if (Need-Tv) { Start-Task "Play Store da TV: $($i.Nome)" { Log (A shell "am start -a android.intent.action.VIEW -d market://details?id=$Arg").Trim(); Log 'Confirme a instalação na TV com o controle.' } $i.Pacote $Sync.TvSerial }
})
$btnTvAbrir.Add_Click({
    $i = $lvTvLoja.SelectedItem; if (-not $i) { Log 'Escolha um app na lista.'; return }
    if (Need-Tv) { Start-Task "Abrir na TV: $($i.Nome)" { A shell $Arg | Out-Null } (Get-TvAbrirCmd $i.Pacote) $Sync.TvSerial }
})
$btnTvApk2.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'Tv' $f } })
$cbTvFiltro.Add_SelectionChanged({ Filter-Pkgs 'Tv' })
$txtTvBusca.Add_TextChanged({ Filter-Pkgs 'Tv' })
$btnTvRemover.Add_Click({ Pkg-Action 'Tv' 'remover' })
$btnTvDesativar.Add_Click({ Pkg-Action 'Tv' 'desativar' })
$btnTvRestaurar.Add_Click({ Pkg-Action 'Tv' 'restaurar' })

# Ferramentas ADB compartilhadas
function Take-Shot($k) {
    if (-not (Need-For $k)) { return }
    $dest = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Print-{0}-{1:yyyyMMdd-HHmmss}.png" -f $(if ($k -eq 'Tv') { 'TV' } elseif ($k -eq 'Rel') { 'relogio' } else { Get-MobTipo }), (Get-Date))
    Start-Task 'Print da tela' { A shell 'screencap -p /sdcard/odin_print.png' | Out-Null; A pull /sdcard/odin_print.png $Arg.P | Out-Null; A shell 'rm /sdcard/odin_print.png' | Out-Null; if (Test-Path $Arg.P) { Log "Salvo em $($Arg.P)"; Send 'ShotPronto' $Arg } else { Log 'Não foi possível tirar o print.' }; if ($Arg.K -eq 'Rel') { $ok = Test-Path $Arg.P; Send 'RelMsg' @{ Ok = $ok; T = $(if ($ok) { 'Print do relógio salvo na Área de Trabalho.' } else { 'Não deu para tirar o print. Acorde a tela do relógio e tente de novo.' }) } } } @{ P = $dest; K = $k } (Get-Ser $k)
}
function Pick-Apk {
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Aplicativos Android (*.apk)|*.apk'; $d.Multiselect = $true
    if ($d.ShowDialog()) { return $d.FileNames }; @()
}
$btnShot.Add_Click({ Take-Shot 'And' })
$btnMobSaibaMais.Add_Click({ Show-Aviso "Como conectar o celular ao ROdin:`n`n1. No celular: Configurações > Sobre o telefone > Informações do software. Toque 7 vezes em Número de compilação até aparecer 'Você é um desenvolvedor'.`n2. Volte e abra Opções do desenvolvedor. Ligue a Depuração USB.`n3. Pelo cabo: conecte o cabo, escolha 'Transferência de arquivos' e toque em Permitir no aviso do celular.`n4. Sem cabo (Android 11 ou mais novo): ligue a Depuração por Wi-Fi e siga os Passos 1 e 2 desta aba.`n5. Clique em Procurar celulares." -Titulo 'Conectar o celular' })
# O mesmo aparelho pode estar ligado por duas conexões Wi-Fi: a do ROdin (IP e porta) e a que o Android abre sozinho. Derruba todas e confere (1.2.53)
$jobCelDesl = {
    $acha = { @(foreach ($ln in @(& $Sync.Adb devices 2>&1 | Select-Object -Skip 1)) {
        if ("$ln" -notmatch '^(.+?)\s+(device|offline|unauthorized|authorizing|connecting)\b') { continue }; $x = $matches[1]; $st = $matches[2]
        if ($x -notmatch '^\d+\.\d+\.\d+\.\d+:\d+$|_adb-tls-connect') { continue }
        if ($x -eq $Arg.Serial -or ($Arg.Sn -and $x -like "adb-$($Arg.Sn)-*") -or ($Arg.Ip -and $x.StartsWith("$($Arg.Ip):")) -or ($Arg.Sn -and $st -eq 'device' -and ("$(& $Sync.Adb -s $x shell getprop ro.serialno 2>&1)").Trim() -eq $Arg.Sn)) { $x } }) }
    $n = 0; $limpo = 0; $l = @()
    for ($i = 0; $i -lt 8 -and $limpo -lt 2; $i++) { $l = @(& $acha); if ($l.Count) { $limpo = 0; foreach ($x in $l) { & $Sync.Adb disconnect $x 2>&1 | Out-Null; $n++; Log "Desconectado: $x" }; Start-Sleep -Milliseconds 400 } else { $limpo++; if ($limpo -lt 2) { Start-Sleep -Milliseconds 1000 } } }
    if ($Arg.Rel) { Send 'AdbPath' $null } else { Send 'CelDesl' @{ Ok = ($limpo -ge 2); Nome = $Arg.Nome; N = $n } }
}
function Set-CelDesl([string]$Id, $Ip) {   # quem a pessoa desconectou, lembrado até ela clicar em Conectar
    if (-not $Id) { $Sync.CelDesl.Clear() } elseif ($null -ne $Ip) { $Sync.CelDesl[$Id] = "$Ip" } else { $Sync.CelDesl.Remove($Id) }
    $script:Cfg.CelDeslig = @(foreach ($k in @($Sync.CelDesl.Keys)) { @{ Id = $k; Ip = "$($Sync.CelDesl[$k])" } }); Save-Cfg
}
function Stop-Celular($d) {
    if (-not $d) { return }; if ($d.Via -ne 'Wi-Fi') { Show-Aviso 'Este celular está conectado pelo cabo USB. Para desconectar, é só tirar o cabo.' 'Desconectar'; return }
    if ($d.Sn) { Set-CelDesl "$($d.Sn)" "$($d.Ip)" }; $script:CelAutoTentou = $true; $c = @((Get-CelSalvos) | ForEach-Object { $_ } | Where-Object { $_ -and "$($_.Id)" -eq "$($d.Sn)" })[0]
    $tMobSalvosRes.Text = 'Desconectando...'; $tMobSalvosRes.Foreground = Brush '#B9B9C2'; $tMobSalvosRes.Visibility = 'Visible'
    Start-Task 'Desconectar o celular' $jobCelDesl @{ Serial = "$($d.Serial)"; Sn = "$($d.Sn)"; Ip = "$($d.Ip)"; Nome = $(if ($c) { Get-CelNome $c } else { "$($d.Nome)" }) }
    if ($script:MobAlvo -and $script:MobAlvo.Sn -eq $d.Sn) { $script:MobAlvo = $null; $Sync.Serial = $null; try { Update-MobDevCard } catch {} }
}
$Handlers['CelDesl'] = { param($v)
    $script:CelDeslNome = $(if ($v.Ok) { "$($v.Nome)" } else { '' }); try { Update-MobDevCard } catch {}
    $tMobSalvosRes.Text = $(if ($v.Ok) { "✓ $($v.Nome) desconectado. Só volta quando você clicar em Conectar." } else { "O $($v.Nome) continua se conectando sozinho. Desligue a Depuração por Wi-Fi nele." }); $tMobSalvosRes.Foreground = Brush $(if ($v.Ok) { '#86EFAC' } else { '#F5B83D' }); $tMobSalvosRes.Visibility = 'Visible'
    Start-Task 'Procurar celulares' $jobDevs; if ($pDispositivos.Visibility -eq 'Visible') { Start-Hub } }
$btnMobDesconectar.Add_Click({
    $d = $script:MobAlvo
    if (-not $d) { Invoke-Clique $btnAdbProcurar; return }
    Stop-Celular $d
})
$btnMobRodDiag.Add_Click({ Set-SubAba $wpMobAbas 'Diagnóstico e limpeza'; Invoke-Clique $btnAndDiag })
$btnMobRodLimpeza.Add_Click({ Set-SubAba $wpMobAbas 'Diagnóstico e limpeza'; try { $btnAndLimpar.BringIntoView() } catch {} })
$btnMobRodMais.Add_Click({ param($s)
    $m = New-Object Windows.Controls.ContextMenu
    foreach ($o in @(@('Ver a tela do celular no PC', $btnScrcpy), @('Print da tela', $btnShot), @('Arquivos do celular', 'Arquivos'), @('Apps e bloatware', 'Apps'), @('Reiniciar o celular', $btnAndReboot))) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $o[0]; $mi.Tag = $o[1]
        $mi.Add_Click({ param($x) if ($x.Tag -is [string]) { Set-SubAba $wpMobAbas $x.Tag } else { Invoke-Clique $x.Tag } }); [void]$m.Items.Add($mi) }
    $m.PlacementTarget = $s; $m.Placement = 'Top'; $m.IsOpen = $true
})
$btnTvShot.Add_Click({ Take-Shot 'Tv' })
# cartão "Conectado", selo da faixa, chip de status e rodapé da aba TV
$bdTvHero.Add_SizeChanged({ try { Set-LayoutAparelho 'Tv' 'btnTvApk3' 320 } catch { Log "Layout da TV: $($_.Exception.Message)" } })
function Update-TvDevCard {
    $t = if ($Sync.TvSerial) { $script:TvInfo } else { $null }
    if ($t) {
        $tTvDevEstado.Text = 'Conectado'; $tTvDevEstado.Foreground = Brush '#6CCB5F'; $imgTvDev.Opacity = 1
        $tTvDevNome.Text = $(if ($t.Nome) { $t.Nome } else { 'TV' }); $tTvDevSub.Text = (@($(if ($t.Box) { 'TV Box' }), $(if ($t.And) { "Android $($t.And)" } else { $t.Ip })) | Where-Object { $_ }) -join ' · '
        $btnTvDesconectar.Content = 'Desconectar'
        if ($script:AbaSozinha -eq 'Tv') { $script:AbaSozinha = $null; Set-SubAba $wpTvAbas 'Controle' }
        $tTvHeroChip.Text = 'TV conectada'; $tTvHeroChip.Foreground = Brush '#FF4ADE80'; $elTvHeroChip.Fill = Brush '#FF22C55E'; $bdTvHeroChip.Background = Brush '#1F22C55E'; $bdTvHeroChip.BorderBrush = Brush '#5922C55E'
        $bdTvConIc.BorderBrush = Brush '#6CCB5F'; $tTvConIc.Foreground = Brush '#6CCB5F'; $tTvConSub.Text = 'ADB pronto. Conectado via rede Wi-Fi local.'
        $bdTvStatusChip.Background = Brush '#1F2F25'; $bdTvStatusChip.BorderBrush = Brush '#2E4A36'
    } else {
        $tTvDevEstado.Text = 'TV não conectada'; $tTvDevEstado.Foreground = Brush '#9A9AA5'; $imgTvDev.Opacity = 0.45
        $tTvDevNome.Text = ''; $tTvDevSub.Text = 'Digite o IP da TV e clique em Conectar.'
        $btnTvDesconectar.Content = 'Conectar'
        $tTvHeroChip.Text = 'TV não conectada'; $tTvHeroChip.Foreground = Brush '#FFB7C8E4'; $elTvHeroChip.Fill = Brush '#FF8FA6C8'; $bdTvHeroChip.Background = Brush '#26B7C8E4'; $bdTvHeroChip.BorderBrush = Brush '#4DB7C8E4'
        $bdTvConIc.BorderBrush = Brush '#9A9AA5'; $tTvConIc.Foreground = Brush '#9A9AA5'; $tTvConSub.Text = $(if ($Sync.Adb) { 'ADB pronto. TV não conectada.' } else { 'Falta o ADB: baixe em Dispositivos Android > Celular.' })
        $bdTvStatusChip.Background = Brush '#2C2C32'; $bdTvStatusChip.BorderBrush = Brush '#3A3A42'
    }
    if ($Sync.Adb) { $tTvRodIc.Text = [string][char]0xE73E; $tTvRodIc.Foreground = Brush '#6CCB5F'; $tTvRodape.Text = "Pronto para uso    |    Última verificação: $(Get-Date -Format 'HH:mm')" }
    else { $tTvRodIc.Text = [string][char]0xE7BA; $tTvRodIc.Foreground = Brush '#F5B83D'; $tTvRodape.Text = 'Falta o ADB: baixe em Dispositivos Android > Celular' }
}
function Set-TvImagens {
    if ($script:TvImgOk) { return }; $script:TvImgOk = $true
    $imgTvHero.Source = Get-RodinImg 'tvHero'; $imgTvDev.Source = Get-RodinImg 'tvDev'
    try { Start-IconesFila } catch {}
    try { Update-TvDevCard } catch {}
}
$btnTvDesconectar.Add_Click({
    if (-not $Sync.TvSerial) { Invoke-Clique $btnTvConnect; return }
    Start-Task 'Desconectar a TV' { & $Sync.Adb disconnect $Arg 2>&1 | Out-Null; Log "TV desconectada ($Arg)." } "$($Sync.TvSerial)"
    $Sync.TvSerial = $null; $script:TvInfo = $null; $tTvStatus.Text = 'Desconectada'; $tTvStatus.Foreground = Brush '#9A9AA5'; try { Update-TvDevCard } catch {}; Show-TvUsadas
})
$btnTvApk3.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'Tv' $f } })
function Send-TvArquivos($Arqs) {
    $outros = @($Arqs); if (-not $outros.Count -or -not (Need-Tv)) { return }
    Start-Task 'Transmitir para a TV' {
        foreach ($f in @($Arg.F)) {
            $n = [IO.Path]::GetFileName($f); $dest = "/sdcard/Download/$n"
            Log "Enviando $n para a TV..."; A push "$f" "$dest" | Out-Null
            $mime = switch -Regex ([IO.Path]::GetExtension($f).ToLower()) { '^\.(mp4|mkv|avi|mov|webm|m4v)$' { 'video/*'; break } '^\.(jpg|jpeg|png|gif|webp|bmp)$' { 'image/*'; break } '^\.(mp3|m4a|flac|wav|ogg|aac)$' { 'audio/*'; break } default { '*/*' } }
            A shell "am start -a android.intent.action.VIEW -d 'file://$($dest -replace "'", '')' -t '$mime'" | Out-Null
        }
        Log 'Pronto: o arquivo está na pasta Download da TV. Se não abrir sozinho, abra pelo app de arquivos ou pelo VLC da TV.'
    } @{ F = $outros } $Sync.TvSerial
}
# Transmitir: manda o arquivo para a pasta Download da TV e pede para a TV abrir (APK vai para a instalação)
$btnTvTransmitir.Add_Click({
    if (-not (Need-Tv)) { return }
    $dlg = New-Object Microsoft.Win32.OpenFileDialog; $dlg.Multiselect = $true; $dlg.Title = 'Escolha o que mandar para a TV'
    $dlg.Filter = 'Vídeos, fotos, músicas e APK|*.mp4;*.mkv;*.avi;*.mov;*.webm;*.m4v;*.jpg;*.jpeg;*.png;*.gif;*.webp;*.mp3;*.m4a;*.flac;*.wav;*.ogg;*.apk|Todos os arquivos|*.*'
    if (-not $dlg.ShowDialog($win)) { return }
    $apks = @($dlg.FileNames | Where-Object { $_ -like '*.apk' }); $outros = @($dlg.FileNames | Where-Object { $_ -notlike '*.apk' })
    if ($apks.Count) { Install-Apk 'Tv' $apks }
    if ($outros.Count) { Send-TvArquivos $outros }
})
$btnTvEnviarArq.Add_Click({ Invoke-Clique $btnTvTransmitir })
# Enviar texto/link: link abre no navegador da TV; texto comum é digitado na TV
$btnTvLink.Add_Click({
    $x = $txtRcText.Text.Trim()
    if (-not $x) { Show-Aviso 'Escreva o texto ou o link (ex.: https://...) no campo "Digitar na TV" e clique de novo.' 'Enviar texto/link'; return }
    if ($x -match '^(https?://|www\.)\S+$') {
        if (-not (Need-Tv)) { return }
        $u = if ($x -like 'www.*') { "https://$x" } else { $x }; $u = $u -replace "'", ''
        TvAdb "shell am start -a android.intent.action.VIEW -d '$u'"; Log "Abrindo na TV: $u"
    } else { Invoke-Clique $btnRcSend }
})
$btnTvRodDiag.Add_Click({ Set-SubAba $wpTvAbas 'Diagnóstico e limpeza'; Invoke-Clique $btnTvDiag })
$btnTvRodLimpeza.Add_Click({ Set-SubAba $wpTvAbas 'Diagnóstico e limpeza'; try { $btnTvLimpar.BringIntoView() } catch {} })
$btnTvRodMais.Add_Click({ param($s)
    $m = New-Object Windows.Controls.ContextMenu
    foreach ($o in @(@('Ver a tela da TV no PC', $btnTvEspelhar), @('Print da tela', $btnTvShot), @('Apps da TV', 'Apps'), @('Reiniciar a TV', $btnTvReboot))) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $o[0]; $mi.Tag = $o[1]
        $mi.Add_Click({ param($x) if ($x.Tag -is [string]) { Set-SubAba $wpTvAbas $x.Tag } else { Invoke-Clique $x.Tag } }); [void]$m.Items.Add($mi) }
    $m.PlacementTarget = $s; $m.Placement = 'Top'; $m.IsOpen = $true
})
$Handlers['ShotPronto'] = { param($v)
    if ($v.K -ne 'Tv') { Start-Process $v.P; return }
    try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = New-Object Uri($v.P); $bi.EndInit(); $imgTvShot.Source = $bi; $imgTvShot.Visibility = 'Visible'
        $btnTvShotSalvar.Tag = $v.P; $btnTvShotSalvar.Visibility = 'Visible'; Log 'Print salvo na Área de Trabalho.' } catch { Start-Process $v.P } }
$btnTvShotSalvar.Add_Click({ if ($btnTvShotSalvar.Tag) { Start-Process explorer.exe "/select,`"$($btnTvShotSalvar.Tag)`"" } })
$btnTvComoAtivar.Add_Click({ Show-Aviso "Como ligar a depuração na TV:`n`n1. Configurações > Sistema > Sobre (ou Preferências do dispositivo > Sobre).`n2. Clique 7 vezes em Build até aparecer 'Você é um desenvolvedor'.`n3. Volte e abra Opções do desenvolvedor.`n4. Ligue Depuração USB e Depuração de rede (ou ADB pela rede).`n5. Veja o IP da TV em Configurações > Rede, ou clique em Procurar TVs na rede.`n6. Na primeira conexão, aceite o aviso que aparece na TV." -Titulo 'Ativar na TV' })
function Find-Scrcpy {
    if ($script:PendRaiz) { $x = Get-ChildItem -LiteralPath (Join-Path $script:PendRaiz 'motores') -Filter scrcpy.exe -Recurse -Depth 4 -EA SilentlyContinue | Select-Object -First 1; if ($x) { return $x.FullName } }
    $a = Get-MotorOficial 'scrcpy'; if ($a) { return $a }
    foreach ($g in @(Get-Command scrcpy.exe -CommandType Application -All -EA SilentlyContinue)) { $a = Get-MotorSeguro $g.Source 'scrcpy'; if ($a) { return $a } }
    $null
}
$Handlers['ScrcpyOk'] = { param($v) if (Find-Scrcpy) { Log 'scrcpy pronto. Clique de novo para ver a tela.' } }
# abre o scrcpy sem herdar "janela escondida" (isso deixava a janela dele invisível) e mostra o motivo se ele fechar
$jobEspelhar = {
    $log = Join-Path $env:TEMP ("rodin-scrcpy-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
    $args2 = @('-s', $Arg.Serial, '--window-title', $Arg.Titulo, '--max-size', '1280') + $(if ($Arg.Titulo -like '*TV*') { @('--no-audio') } else { @() }) + @($Arg.Extra)
    $linha = '"' + $Arg.Exe + '" ' + (($args2 | ForEach-Object { if ("$_" -match '\s') { '"' + $_ + '"' } else { "$_" } }) -join ' ')
    $pi = New-Object Diagnostics.ProcessStartInfo 'cmd.exe', ('/c "' + $linha + ' > "' + $log + '" 2>&1"')
    $pi.UseShellExecute = $false; $pi.CreateNoWindow = $true; $pi.WorkingDirectory = (Split-Path $Arg.Exe)
    if ($Sync.Adb) { $pi.EnvironmentVariables['ADB'] = $Sync.Adb }
    $p = [Diagnostics.Process]::Start($pi)
    for ($i = 0; $i -lt 16 -and -not $p.HasExited; $i++) { Start-Sleep -Milliseconds 500 }
    $o = try { Get-Content -LiteralPath $log -Raw -EA Stop } catch { '' }
    if (-not $p.HasExited) {
        if ($o -match '(?i)ERROR') { Log "A tela abriu com aviso: $((($o -split "`r?`n") | Where-Object { $_ -match 'ERROR' } | Select-Object -First 1).Trim())" } else { Log "$($Arg.Titulo) aberta. Use o mouse e o teclado para controlar; feche a janela para parar." }
        $p.WaitForExit(); $o = try { Get-Content -LiteralPath $log -Raw -EA Stop } catch { '' }
        if ($o -match '(?i)ERROR') { $m = (($o -split "`r?`n") | Where-Object { $_ -match 'ERROR' } | Select-Object -Last 1).Trim(); if ($m) { Log "A tela fechou: $m" } }
    } else {
        $m = if ($o -match '(?i)unauthorized') { 'A TV/celular não autorizou. Aceite o aviso de depuração na tela e tente de novo.' }
             elseif ($o -match '(?i)device .* not found|no devices|not found') { 'O aparelho desconectou. Conecte de novo e tente outra vez.' }
             elseif ($o -match '(?i)encoder|MediaCodec|codec') { 'O aparelho não conseguiu gerar o vídeo da tela. Tentando de novo com um modo mais simples...' }
             elseif ($o -match '(?i)SDL|renderer|OpenGL|Direct3D') { 'O PC não conseguiu abrir a janela de vídeo (placa de vídeo/driver).' }
             else { $u = (($o -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -Last 2) -join ' '; "O scrcpy fechou: $u" }
        Log $m
        if ($o -match '(?i)encoder|MediaCodec|codec' -and -not $Arg.Simples) { Send 'EspelharDeNovo' $Arg }
    }
    Remove-Item -LiteralPath $log -Force -EA SilentlyContinue
}
$Handlers['EspelharDeNovo'] = { param($a) $a.Simples = $true; $a.Extra = @('--video-codec=h264', '--video-bit-rate=4M', '--max-fps=30'); Start-Task $a.Titulo $jobEspelhar $a }
function Start-Espelhar([string]$serial, [string]$titulo) {
    $sc = Find-Scrcpy
    if (-not $sc) { if (Confirm 'Para ver e controlar a tela no PC, o ROdin usa o scrcpy (grátis, cerca de 12 MB). Baixar agora da página oficial?' -Titulo 'Ver a tela no PC' -Botao 'Instalar') { Start-MotorOficial @('scrcpy') 'ScrcpyOk' }; return }
    Log "Abrindo: $titulo..."; Start-Task $titulo $jobEspelhar @{ Exe = $sc; Serial = $serial; Titulo = $titulo; Extra = @(); Simples = $false }
}
$btnTvEspelhar.Add_Click({
    if (-not $Sync.TvSerial -and $Sync.Adb -and $txtTvIp.Text.Trim()) { Log 'Conectando a TV primeiro... clique de novo em Ver a tela da TV quando aparecer "Conectada".'; $btnTvConnect.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))); return }
    if (-not (Need-Tv)) { return }
    Start-Espelhar $Sync.TvSerial 'Tela da TV'
})
$btnApk.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'And' $f } })
$btnTvApk.Add_Click({ $f = Pick-Apk; if ($f) { Install-Apk 'Tv' $f } })

# ================================================================= ODIN MOBILE extras
$btnMobBackup.Add_Click({
    if (-not (Need-Device)) { return }
    if ($script:MobRodando) { Log 'Já tem um backup do celular em andamento.'; return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog; $dlg.Description = 'Escolha onde salvar as fotos e mídias do celular'
    if ($dlg.ShowDialog() -ne 'OK') { return }
    $base = Join-Path $dlg.SelectedPath 'ROdin-Celular'
    $script:Cfg.MobBackupDir = $base; Save-Cfg
    $srcs = @()
    if ($mFotos.IsChecked)  { $srcs += @{ Grupo = 'Fotos e vídeos da câmera'; Remote = '/sdcard/DCIM/Camera'; Local = "$base\Camera" } }
    if ($mPrints.IsChecked) { $srcs += @{ Grupo = 'Capturas de tela'; Remote = '/sdcard/DCIM/Screenshots'; Local = "$base\Capturas" }; $srcs += @{ Grupo = 'Capturas de tela'; Remote = '/sdcard/Pictures/Screenshots'; Local = "$base\Capturas" } }
    if ($mWhats.IsChecked)  { $srcs += @{ Grupo = 'Mídias do WhatsApp'; Remote = '/sdcard/Android/media/com.whatsapp/WhatsApp/Media'; Local = "$base\WhatsApp" } }
    if (-not $srcs.Count) { Log 'Marque pelo menos um tipo de arquivo.'; return }
    $script:MobRodando = $true; $script:MobDest = $base; $Sync.MobCancel = $false
    $bdMobProg.Visibility = 'Visible'; $btnMobCancelar.Visibility = 'Visible'
    $tMobTitulo.Text = 'Preparando o backup'; $tMobDest.Text = $base; $tMobPct.Text = '...'; $tMobInfo.Text = 'Listando os arquivos do celular...'
    $pbMob.Value = 0; $tMobVel.Text = ''; $tMobEta.Text = ''; $tMobAgora.Text = ''; $spMobCats.Children.Clear()
    Start-Task 'Backup do celular' {
        $cats = New-Object System.Collections.ArrayList
        foreach ($s in $Arg) {
            $fs = New-Object System.Collections.ArrayList
            $raw = A shell "find '$($s.Remote)' -type f -exec stat -c '%s|%n' {} + 2>/dev/null"
            foreach ($ln in ($raw -split "`r?`n")) { if ($ln -match '^(\d+)\|(/.+)$') { [void]$fs.Add(@([double]$matches[1], $matches[2].Trim())) } }
            if (-not $fs.Count) { $l2 = A shell "find '$($s.Remote)' -type f 2>/dev/null"; foreach ($ln in ($l2 -split "`r?`n")) { if ($ln.StartsWith('/')) { [void]$fs.Add(@(0, $ln.Trim())) } } }
            $pend = New-Object System.Collections.ArrayList; $ja = 0
            foreach ($f in $fs) {
                if ($f[1] -match '/\.') { continue }
                $rel = $f[1].Substring($s.Remote.Length).TrimStart('/')
                $lp = Join-Path $s.Local ($rel -replace '/', '\')
                if (Test-Path -LiteralPath $lp) { $ja++ } else { [void]$pend.Add(@($f[0], $f[1], $lp)) }
            }
            [void]$cats.Add(@{ Grupo = $s.Grupo; Pend = $pend; Ja = $ja; Feitos = 0 })
        }
        $tot = 0; $btot = 0.0; foreach ($c in $cats) { $tot += $c.Pend.Count; foreach ($f in $c.Pend) { $btot += $f[0] } }
        $done = 0; $bdone = 0.0; $erros = 0; $t0 = Get-Date; $ult = [datetime]::MinValue
        $estado = {
            param([bool]$fim, [string]$agora)
            $seg = [math]::Max(0.5, ((Get-Date) - $t0).TotalSeconds)
            $vel = if ($bdone -gt 0) { $bdone / $seg } else { 0 }
            $pct = if ($btot -gt 0) { 100 * $bdone / $btot } elseif ($tot -gt 0) { 100 * $done / $tot } else { 100 }
            $eta = if ($vel -gt 0 -and $btot -gt 0) { ($btot - $bdone) / $vel } elseif ($done -gt 0) { ($tot - $done) * $seg / $done } else { $null }
            $grp = [ordered]@{}
            foreach ($c in $cats) { if (-not $grp.Contains($c.Grupo)) { $grp[$c.Grupo] = @{ Nome = $c.Grupo; Feitos = 0; Total = 0; Ja = 0 } }; $grp[$c.Grupo].Feitos += $c.Feitos; $grp[$c.Grupo].Total += $c.Pend.Count; $grp[$c.Grupo].Ja += $c.Ja }
            Send 'MobProg' @{ Fim = $fim; Cancelado = [bool]$Sync.MobCancel; Pct = $pct; Feitos = $done; Total = $tot; Bf = $bdone; Bt = $btot; Vel = $vel; Eta = $eta; Agora = $agora; Erros = $erros; Seg = $seg; Cats = @($grp.Values) }
        }
        & $estado $false ''
        foreach ($c in $cats) {
            foreach ($f in $c.Pend) {
                if ($Sync.MobCancel) { break }
                $dir = Split-Path $f[2]; if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                if (((Get-Date) - $ult).TotalMilliseconds -gt 400) { & $estado $false $f[1]; $ult = Get-Date }
                A pull $f[1] $f[2] | Out-Null
                if (Test-Path -LiteralPath $f[2]) { $c.Feitos++; $done++; $bdone += $f[0] } else { $erros++ }
            }
            if ($Sync.MobCancel) { break }
        }
        & $estado $true ''
        Log ("Backup do celular: {0} arquivo(s) copiados{1}." -f $done, $(if ($erros) { ", $erros com erro" } else { '' }))
    } $srcs
})
$btnMobCancelar.Add_Click({ $Sync.MobCancel = $true; $tMobTitulo.Text = 'Cancelando...' })
$btnMobAbrir.Add_Click({ if ($script:MobDest) { if (-not (Test-Path $script:MobDest)) { New-Item -ItemType Directory -Path $script:MobDest -Force | Out-Null }; Start-Process explorer.exe "`"$($script:MobDest)`"" } })
function Format-Tempo($seg) { if ($null -eq $seg) { return '' }; $t = [TimeSpan]::FromSeconds([double]$seg); if ($t.TotalHours -ge 1) { '{0} h {1:00} min' -f [int][math]::Floor($t.TotalHours), $t.Minutes } elseif ($t.TotalMinutes -ge 1) { '{0} min' -f [int][math]::Ceiling($t.TotalMinutes) } else { '{0} s' -f [int][math]::Ceiling($t.TotalSeconds) } }
$Handlers['MobProg'] = { param($v)
    $tMobPct.Text = '{0:N0}%' -f $v.Pct; $pbMob.Value = $v.Pct
    $tMobInfo.Text = ('{0} de {1} arquivos novos' -f $v.Feitos, $v.Total) + $(if ($v.Bt -gt 0) { ", $(Fmt $v.Bf) de $(Fmt $v.Bt)" } else { '' })
    $tMobVel.Text = if ($v.Vel -gt 0) { "$(Fmt $v.Vel)/s" } else { '' }
    $tMobEta.Text = if (-not $v.Fim -and $null -ne $v.Eta) { "cerca de $(Format-Tempo $v.Eta) restantes" } else { '' }
    $tMobAgora.Text = if ($v.Agora) { "Agora: $($v.Agora -replace '^/sdcard/', '')" } else { '' }
    if (-not $v.Fim) { $tMobTitulo.Text = if ($v.Total) { 'Copiando para o PC' } else { 'Conferindo' } }
    $spMobCats.Children.Clear()
    foreach ($c in @($v.Cats)) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,0'
        $c1 = New-Object Windows.Controls.ColumnDefinition; $c2 = New-Object Windows.Controls.ColumnDefinition; $c2.Width = 'Auto'; $g.ColumnDefinitions.Add($c1); $g.ColumnDefinitions.Add($c2)
        $sp = New-Object Windows.Controls.StackPanel
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $c.Nome; [void]$sp.Children.Add($n)
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 4; $pb.Maximum = 100; $pb.Margin = '0,3,12,0'
        $pb.Value = if ($c.Total) { 100 * $c.Feitos / $c.Total } else { 100 }
        $okc = ($c.Total -eq 0 -or $c.Feitos -ge $c.Total)
        if ($okc) { $pb.Foreground = Brush '#3DDC84' }
        [void]$sp.Children.Add($pb)
        $r = New-Object Windows.Controls.TextBlock; $r.FontSize = 12; $r.VerticalAlignment = 'Center'
        $r.Text = if ($c.Total -eq 0) { "nada novo ($($c.Ja) já no PC)" } elseif ($okc) { "$($c.Feitos) copiado(s)" } elseif ($c.Feitos -eq 0) { "na fila, $($c.Total)" } else { "$($c.Feitos) de $($c.Total)" }
        $r.Foreground = if ($okc) { Brush '#3DDC84' } else { Brush '#C5C5C5' }
        [Windows.Controls.Grid]::SetColumn($r, 1)
        [void]$g.Children.Add($sp); [void]$g.Children.Add($r); [void]$spMobCats.Children.Add($g)
    }
    if ($v.Fim) {
        $script:MobRodando = $false; $btnMobCancelar.Visibility = 'Collapsed'
        $tMobTitulo.Text = if ($v.Cancelado) { 'Backup cancelado' } else { 'Backup concluído' }
        $tMobInfo.Text = '{0} arquivo(s){1} em {2}' -f $v.Feitos, $(if ($v.Bf -gt 0) { ", $(Fmt $v.Bf)" } else { '' }), (Format-Tempo $v.Seg)
        if ($v.Erros) { $tMobInfo.Text += "  ·  $($v.Erros) com erro" }
        if ($v.Cancelado) { $tMobInfo.Text += '. Na próxima vez, o ROdin continua de onde parou.' }
        Notify $tMobTitulo.Text $tMobInfo.Text
    }
}

# ================================================================= ODIN TV
$btnTvConnect.Add_Click({
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro (Dispositivos Android > Celular > Baixar ADB).'; return }
    $ip = $txtTvIp.Text.Trim(); if (-not $ip) { Log 'Digite o IP da TV (Configurações > Rede, na própria TV).'; return }
    $script:Cfg.TvIp = $ip; Save-Cfg
    if ($ip -notmatch ':') { $ip = "$ip`:5555" }
    $tTvStatus.Text = 'Conectando...'; $script:TvOcupada = $ip -replace ':5555$', ''; Show-TvUsadas
    Start-Task 'Conectar TV' {
        $o = ((& $Sync.Adb connect $Arg 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -notmatch '^\* daemon' }) -join "`n").Trim(); Log "  $o"
        Start-Sleep 1
        $st = (& $Sync.Adb devices 2>&1 | Out-String)
        $ok = $st -match ([regex]::Escape($Arg) + '\s+device')
        $msg = if ($ok) { "Conectada ($Arg)" } elseif ($st -match ([regex]::Escape($Arg) + '\s+unauthorized')) { 'Aceite o aviso "Permitir depuração" na TV e clique em Conectar de novo.' } else { 'Não conectou. Confira o IP e a depuração ADB na TV.' }
        $nome = ''; $box = $false
        if ($ok) { try { $mf = (& $Sync.Adb -s $Arg shell getprop ro.product.manufacturer 2>&1 | Out-String).Trim(); $md = (& $Sync.Adb -s $Arg shell getprop ro.product.model 2>&1 | Out-String).Trim(); $av = (& $Sync.Adb -s $Arg shell getprop ro.build.version.release 2>&1 | Out-String).Trim()
            $nome = "$mf $md".Trim(); $sn = (& $Sync.Adb -s $Arg shell getprop ro.serialno 2>&1 | Out-String).Trim(); $box = [bool](Read-TipoAndroid $Arg $(if ($sn) { $sn } else { $Arg }) $nome).Box; $msg = "Conectada: $nome · Android $av" } catch {} }
        Send 'TvConn' @{ Serial = $(if ($ok) { $Arg } else { $null }); Msg = $msg; Nome = $nome; And = $(if ($ok) { $av } else { '' }); Box = $box }
    } $ip
})
$jobTvDiag = {
    $sb = New-Object System.Text.StringBuilder
    function L($t) { [void]$sb.AppendLine($t) }
    $S = @{ v = 100 }; $tips = New-Object System.Collections.ArrayList
    function Pen($p, $t) { $S.v -= $p; [void]$tips.Add("• $t (-$p)") }
    $props = A shell getprop
    function PropA($k) { if ($props -match ("\[" + [regex]::Escape($k) + "\]: \[(.*?)\]")) { $matches[1] } else { ("$(A shell "getprop $k")" -replace '[\r\n]', '').Trim() } }
    L "== TV =="
    L ("{0} {1}   ({2})" -f (PropA 'ro.product.manufacturer'), (PropA 'ro.product.model'), (PropA 'ro.product.device'))
    L ("Android TV {0} (SDK {1})   Build: {2}" -f (PropA 'ro.build.version.release'), (PropA 'ro.build.version.sdk'), (PropA 'ro.build.display.id'))
    L ("Patch de segurança: {0}   Processador: {1}" -f (PropA 'ro.build.version.security_patch'), (PropA 'ro.board.platform'))
    $up = [double](((A shell 'cat /proc/uptime') -split '\s+')[0]); $ut = [TimeSpan]::FromSeconds($up)
    L ("Ligada há: {0}d {1}h {2}min" -f $ut.Days, $ut.Hours, $ut.Minutes)
    if ($ut.TotalDays -gt 7) { Pen 5 'Mais de 7 dias sem reiniciar (TVs ficam lentas assim)' }
    L ""
    L "== MEMÓRIA E ARMAZENAMENTO =="
    $mi = A shell 'cat /proc/meminfo'
    $mt = if ($mi -match 'MemTotal:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    $ma = if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    if ($mt) {
        L ("RAM: {0} livres de {1} ({2:N0}%)" -f (Fmt $ma), (Fmt $mt), (100 * $ma / $mt))
        if ($ma / $mt -lt 0.15) { Pen 20 'RAM quase toda ocupada: remova bloatware e use Liberar RAM' } elseif ($ma / $mt -lt 0.25) { Pen 10 'Pouca RAM livre' }
    }
    $df = ((A shell 'df -k /data').Trim() -split "`n")[-1] -split '\s+'
    $tot = [double]$df[1] * 1KB; $av = [double]$df[3] * 1KB
    if ($tot) { $pf = 100 * $av / $tot; L ("Armazenamento: {0} livres de {1} ({2:N0}%)" -f (Fmt $av), (Fmt $tot), $pf); if ($pf -lt 10) { Pen 20 'Armazenamento quase cheio' } elseif ($pf -lt 20) { Pen 8 'Pouco espaço livre' } }
    $nu = @((A shell 'pm list packages -3') -split "`n" | Where-Object { $_ -match 'package:' }).Count
    $na = @((A shell 'pm list packages') -split "`n" | Where-Object { $_ -match 'package:' }).Count
    L ("Apps: {0} no total, {1} instalados por você" -f $na, $nu)
    $an = (A shell 'settings get global window_animation_scale').Trim()
    L ("Animações: {0}" -f $(if ($an -eq 'null' -or -not $an) { '1x (padrão)' } else { "${an}x" }))
    if ($an -eq 'null' -or $an -eq '1.0' -or $an -eq '1') { [void]$tips.Add('• Dica: use "Sem animações" ou 0,5x para o menu responder mais rápido.') }
    L ""
    L "== TEMPERATURAS =="
    $th = A shell 'dumpsys thermalservice'; $seen = @{}
    foreach ($m in [regex]::Matches($th, 'mValue=([\d\.\-]+), mType=\d+, mName=([^,]+)')) {
        $n = $m.Groups[2].Value; if ($seen[$n]) { continue }; $seen[$n] = 1
        $v = [double]$m.Groups[1].Value; if ($v -le 0) { continue }
        L ("  {0,-22} {1:N1}°C" -f $n, $v); if ($v -ge 80) { Pen 10 "$n em $([int]$v)°C — deixe a TV ventilada" }
        if ($seen.Count -ge 8) { break }
    }
    # Android antigo, comum em TV Box, não tem esse serviço: lê os sensores do próprio sistema
    if (-not $seen.Count) {
        foreach ($ln in ("$(A shell 'for z in /sys/class/thermal/thermal_zone*; do echo $(cat $z/type) $(cat $z/temp); done 2>/dev/null')" -split "`r?`n")) {
            if ($ln.Trim() -notmatch '^(\S+) (\d+)$') { continue }; $n = $matches[1]; $v = [double]$matches[2]; if ($v -ge 1000) { $v /= 1000 }
            if ($seen[$n] -or $v -lt 5 -or $v -gt 130) { continue }; $seen[$n] = 1
            L ("  {0,-22} {1:N1}°C" -f $n, $v); if ($v -ge 80) { Pen 10 "$n em $([int]$v)°C — deixe o aparelho ventilado" }
            if ($seen.Count -ge 8) { break }
        }
    }
    if (-not $seen.Count) { L '  (sensores não disponíveis neste aparelho)' }
    L ""
    L "== APPS QUE MAIS USAM MEMÓRIA =="
    $mem = A shell 'dumpsys meminfo'
    if ($mem -match 'Total [PR]SS by process:\s*\r?\n((?:.*\r?\n){1,10})') { foreach ($ln in ($matches[1] -split "`n")) { if ($ln.Trim()) { L ("  " + $ln.Trim()) } } }
    L ""
    L "== PROBLEMAS E DICAS =="
    if ($tips.Count) { foreach ($t in $tips) { L $t } } else { L '• Nenhum problema encontrado.' }
    $wifi = ''; try { $wd = A shell 'dumpsys wifi'; if ($wd -match 'RSSI: (-?\d+)') { $wifi = "$($matches[1]) dBm" } } catch {}
    Send 'TvQuadros' @(
        @{ T = 'Armazenamento'; V = $(if ($tot) { "$(Fmt $av) livres" } else { '—' }); S = $(if ($tot) { "de $(Fmt $tot)" } else { '' }); Ok = (-not $tot -or ($av / $tot) -ge 0.15); D = 'Limpe o cache dos apps e remova bloatware.' },
        @{ T = 'RAM livre'; V = $(if ($mt) { '{0:N0}%' -f (100 * $ma / $mt) } else { '—' }); S = $(if ($mt) { "$(Fmt $ma) de $(Fmt $mt)" } else { '' }); Ok = (-not $mt -or ($ma / $mt) -ge 0.2); D = 'Use Liberar RAM e remova apps sem uso.' },
        @{ T = 'Ligada há'; V = "$($ut.Days)d $($ut.Hours)h"; S = 'sem reiniciar'; Ok = ($ut.TotalDays -le 7); D = 'Reinicie a TV de vez em quando.' },
        @{ T = 'Apps'; V = "$na"; S = "$nu instalados por você"; Ok = $true; D = '' },
        @{ T = 'Animações'; V = $(if ($an -eq 'null' -or -not $an) { '1x' } else { "${an}x" }); S = 'menu da TV'; Ok = -not ($an -eq 'null' -or $an -eq '1.0' -or $an -eq '1' -or -not $an); D = 'Use 0,5x ou Sem animações.' },
        @{ T = 'Wi-Fi'; V = $(if ($wifi) { $wifi } else { 'cabo/—' }); S = 'sinal'; Ok = (-not $wifi -or [int]($wifi -replace '[^\d-]', '') -ge -70); D = 'Sinal fraco: aproxime o roteador ou use cabo.' })
    Send 'TvInfo' @{ Text = $sb.ToString(); Score = [math]::Max(0, $S.v) }
}
$Handlers['TvQuadros'] = { param($v)
    $ugTvDiag.Children.Clear()
    foreach ($i in @($v)) {
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#26262B'; $bd.CornerRadius = 10; $bd.Padding = '10,8'; $bd.Margin = '0,0,8,8'; if (-not $i.Ok -and $i.D) { $bd.ToolTip = $i.D }
        $sp = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $i.T; $a.FontSize = 11.5; $a.Foreground = Brush '#9A9AA5'
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $(if ($i.Ok) { '' } else { '▲ ' }) + $i.V; $b.FontSize = 17; $b.FontWeight = 'SemiBold'; if (-not $i.Ok) { $b.Foreground = Brush '#F5B83D' }
        $c = New-Object Windows.Controls.TextBlock; $c.Text = $(if (-not $i.Ok -and $i.D) { $i.D } else { $i.S }); $c.FontSize = 11; $c.Foreground = Brush '#9A9AA5'; $c.TextWrapping = 'Wrap'
        foreach ($x in @($a, $b, $c)) { [void]$sp.Children.Add($x) }; $bd.Child = $sp; [void]$ugTvDiag.Children.Add($bd)
        if ($i.T -eq 'Animações') { $tTvAnimAtual.Text = "Animações atuais: $($i.V)" } }
}
$btnTvDiag.Add_Click({ if (Need-Tv) { $txtTvInfo.Text = 'Lendo a TV...'; Start-Task 'Diagnóstico da TV' $jobTvDiag $null $Sync.TvSerial } })
$btnTvLimpar.Add_Click({
    if (Need-Tv) {
        Start-Task 'Limpeza da TV' {
            function Free { [double](((((A shell 'df -k /data').Trim() -split "`n")[-1]) -split '\s+')[3]) * 1KB }
            $a = Free; A shell 'pm trim-caches 999999999999' | Out-Null; Start-Sleep 2
            Log ("TV: {0} liberados." -f (Fmt ([math]::Max(0, (Free) - $a))))
        } $null $Sync.TvSerial
    }
})
$btnTvRam.Add_Click({
    if (Need-Tv) {
        Start-Task 'Liberar RAM da TV' {
            function Av { $mi = A shell 'cat /proc/meminfo'; if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 } }
            $a = Av; A shell 'am kill-all' | Out-Null; Start-Sleep 2
            Log ("TV: RAM livre {0} -> {1}" -f (Fmt $a), (Fmt (Av)))
        } $null $Sync.TvSerial
    }
})
function Set-TvAnim($v) { if (Need-Tv) { Start-Task "Animações da TV: $v" { foreach ($k in 'window_animation_scale', 'transition_animation_scale', 'animator_duration_scale') { A shell "settings put global $k $Arg" | Out-Null } } $v $Sync.TvSerial } }
$btnTvAnim05.Add_Click({ Set-TvAnim '0.5' })
$btnTvAnimOff.Add_Click({ Set-TvAnim '0' })
$btnTvAnim1.Add_Click({ Set-TvAnim '1' })
$btnTvReboot.Add_Click({ if ((Need-Tv) -and (Confirm 'Reiniciar a TV agora?')) { Start-Task 'Reiniciar TV' { A reboot | Out-Null; Log 'A TV vai reiniciar. Conecte de novo quando ela ligar.' } $null $Sync.TvSerial; $Sync.TvSerial = $null; $tTvStatus.Text = 'Reiniciando...'; try { Update-TvDevCard } catch {} } })

# fim: AppsCelularTv

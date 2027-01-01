# ROdin - kits e programas instalados.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= KITS E PROGRAMAS INSTALADOS
$Kits = @{
    Gamer  = @('Valve.Steam', 'Blizzard.BattleNet', 'EpicGames.EpicGamesLauncher', 'Discord.Discord', 'REALiX.HWiNFO', 'Guru3D.Afterburner', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.DirectX', 'Microsoft.DotNet.DesktopRuntime.8', '7zip.7zip')
    Pos    = @('Google.Chrome', '7zip.7zip', 'VideoLAN.VLC', 'Adobe.Acrobat.Reader.64-bit', 'AnyDesk.AnyDesk', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.DotNet.DesktopRuntime.8', 'Microsoft.PowerToys', 'voidtools.Everything')
    Stream = @('OBSProject.OBSStudio', 'Discord.Discord', 'Spotify.Spotify', 'ShareX.ShareX', 'Guru3D.Afterburner')
    Comp   = @('Microsoft.DirectX', 'Microsoft.VCRedist.2015+.x64', 'Microsoft.VCRedist.2015+.x86', 'Microsoft.VCRedist.2013.x64', 'Microsoft.VCRedist.2013.x86',
               'Microsoft.VCRedist.2012.x64', 'Microsoft.VCRedist.2012.x86', 'Microsoft.VCRedist.2010.x64', 'Microsoft.VCRedist.2010.x86',
               'Microsoft.VCRedist.2008.x64', 'Microsoft.VCRedist.2008.x86', 'Microsoft.VCRedist.2005.x64', 'Microsoft.VCRedist.2005.x86',
               'Microsoft.DotNet.DesktopRuntime.8', 'Microsoft.DotNet.DesktopRuntime.9', 'Microsoft.DotNet.DesktopRuntime.10')
}
$script:Instalados = @{}
$script:ProgUpd = @{}
$script:ProgSel = New-Object System.Collections.ArrayList
$script:ProgView = @{ Modo = 'home'; Arg = $null; Filtro = 'Todos' }
$KitInfo = [ordered]@{
    Pos    = @{ Nome = 'Pós-formatação'; Desc = 'O básico para um PC recém-formatado.'; G = 'E777'; Cor = '#60CDFF' }
    Gamer  = @{ Nome = 'Gamer'; Desc = 'Launchers, chat e monitoramento.'; G = 'E7FC'; Cor = '#A855F7' }
    Stream = @{ Nome = 'Streamer'; Desc = 'Gravar, transmitir e música.'; G = 'E714'; Cor = '#F97316' }
    Comp   = @{ Nome = 'Componentes para jogos'; Desc = 'DirectX, Visual C++ e .NET. Resolve erro de DLL faltando.'; G = 'E74C'; Cor = '#EAB308' }
}
function Get-Tinta([string]$hex, [int]$alfa) { $c = [Windows.Media.ColorConverter]::ConvertFromString($hex); New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb($alfa, $c.R, $c.G, $c.B)) }
function New-Glifo([string]$g, [string]$cor, [int]$tam, [int]$fs) {
    $b = New-Object Windows.Controls.Border; $b.Width = $tam; $b.Height = $tam; $b.CornerRadius = [int]($tam / 3.5); $b.Background = Get-Tinta $cor 0x2E; $b.VerticalAlignment = 'Center'
    $t = New-Object Windows.Controls.TextBlock; $t.Text = [string][char][Convert]::ToInt32($g, 16); $t.FontFamily = $win.FindResource('Icons'); $t.FontSize = $fs
    $t.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString($cor); $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'; $b.Child = $t; $b
}
function Open-ProgSite([string]$id) {
    $s = $AppSites[$id]; if (-not $s) { return }
    $u = if ($s -like 'http*') { $s } else { "https://$s" }; try { Start-Process $u } catch {}
}
$script:ProgFilaUi = @{}
$jobProgFila = {
    $ok = 0; $er = 0
    foreach ($it in @($Arg.Itens)) {
        if ($Sync.ProgCancel) { Send 'ProgItem' @{ Id = $it.Id; E = 'Cancelado'; Fim = $true }; continue }
        Send 'ProgItem' @{ Id = $it.Id; E = $(if ($it.Upd) { 'Atualizando...' } else { 'Baixando...' }); P = 0 }
        $verbo = if ($it.Upd) { 'upgrade' } else { 'install' }
        $pi = New-Object Diagnostics.ProcessStartInfo 'winget.exe', "$verbo --id $($it.Id) -e --accept-package-agreements --accept-source-agreements -h --disable-interactivity"
        $pi.UseShellExecute = $false; $pi.RedirectStandardOutput = $true; $pi.CreateNoWindow = $true; $pi.StandardOutputEncoding = [Text.Encoding]::UTF8
        try { $p = [Diagnostics.Process]::Start($pi); $buf = New-Object Text.StringBuilder; $ult = -1; $tudo = New-Object Text.StringBuilder
            while (-not $p.StandardOutput.EndOfStream) { $c = $p.StandardOutput.Read(); if ($c -lt 0) { break }; $ch = [char]$c
                if ($ch -eq "`r" -or $ch -eq "`n") { $ln = $buf.ToString().Trim(); [void]$buf.Clear(); if (-not $ln) { continue }; [void]$tudo.AppendLine($ln)
                    if ($ln -match '([\d\.,]+)\s*(KB|MB|GB)\s*/\s*([\d\.,]+)\s*(KB|MB|GB)') { $m = @{ KB = 1KB; MB = 1MB; GB = 1GB }; $a = [double]($matches[1] -replace ',', '.') * $m[$matches[2]]; $b = [double]($matches[3] -replace ',', '.') * $m[$matches[4]]
                        if ($b -gt 0) { $pc = [int](100 * $a / $b); if ($pc -ne $ult) { $ult = $pc; Send 'ProgItem' @{ Id = $it.Id; E = "Baixando $pc%"; P = $pc } } } }
                    elseif ($ln -match '(?i)instal|installing|starting package') { Send 'ProgItem' @{ Id = $it.Id; E = 'Instalando...'; P = 100; Ind = $true } } }
                else { [void]$buf.Append($ch) } }
            $p.WaitForExit(); $o = $tudo.ToString()
            if ($p.ExitCode -eq 0 -or $o -match '(?i)instalado com .xito|successfully installed|j. instalado|already installed|no applicable upgrade|nenhuma atualiza') { $ok++; Send 'ProgItem' @{ Id = $it.Id; E = '✓ Pronto'; Fim = $true; Ok = $true } }
            else { $er++; $msg = if ($o -match '(?i)hash') { 'Erro: arquivo do instalador mudou (tente de novo mais tarde)' } elseif ($o -match '(?i)n.o foi encontrado|No package found') { 'Erro: não achei no winget' } else { "Erro (código $($p.ExitCode))" }; Send 'ProgItem' @{ Id = $it.Id; E = $msg; Fim = $true; Ok = $false } }
        } catch { $er++; Send 'ProgItem' @{ Id = $it.Id; E = "Erro: $($_.Exception.Message)"; Fim = $true; Ok = $false } }
    }
    Send 'ProgFilaFim' @{ Ok = $ok; Er = $er }
}
function Start-ProgFila([object[]]$itens, [string]$titulo) {
    if ($script:ProgFilaRodando) { Show-Aviso 'Já tem programas instalando. Espere terminar.'; return }
    $script:ProgFilaRodando = $true; $Sync.ProgCancel = $false; $spProgFila.Children.Clear(); $script:ProgFilaUi = @{}
    foreach ($it in $itens) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,3,0,3'; foreach ($w in 220, 0, 230) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = if ($w) { [Windows.GridLength]::new($w) } else { [Windows.GridLength]::new(1, 'Star') }; [void]$g.ColumnDefinitions.Add($c) }
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $it.Nome; $n.TextTrimming = 'CharacterEllipsis'; $n.VerticalAlignment = 'Center'
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 6; $pb.Maximum = 100; $pb.VerticalAlignment = 'Center'; $pb.Margin = '8,0,12,0'; [Windows.Controls.Grid]::SetColumn($pb, 1)
        $e = New-Object Windows.Controls.TextBlock; $e.Text = 'Na fila'; $e.Foreground = Brush '#9A9AA5'; $e.FontSize = 12; $e.VerticalAlignment = 'Center'; $e.TextTrimming = 'CharacterEllipsis'; [Windows.Controls.Grid]::SetColumn($e, 2)
        [void]$g.Children.Add($n); [void]$g.Children.Add($pb); [void]$g.Children.Add($e); [void]$spProgFila.Children.Add($g); $script:ProgFilaUi[$it.Id] = @{ Pb = $pb; E = $e } }
    $tProgFila.Text = "$titulo · 0 de $($itens.Count)"; $script:ProgFilaTot = $itens.Count; $script:ProgFilaFeitos = 0; $script:ProgFilaTitulo = $titulo
    $btnProgFilaFechar.Content = 'Cancelar os que faltam'; $bdProgFila.Visibility = 'Visible'
    Start-Task $titulo $jobProgFila @{ Itens = @($itens) }
}
$Handlers['ProgItem'] = { param($v) $u = $script:ProgFilaUi[$v.Id]; if (-not $u) { return }
    $u.E.Text = $v.E; if ($v.Ind) { $u.Pb.IsIndeterminate = $true } elseif ($null -ne $v.P) { $u.Pb.IsIndeterminate = $false; $u.Pb.Value = $v.P }
    if ($v.Fim) { $u.Pb.IsIndeterminate = $false; $u.Pb.Value = 100; $u.E.Foreground = if ($v.Ok) { Brush '#86EFAC' } else { Brush '#FF99A4' }; $script:ProgFilaFeitos++; $tProgFila.Text = "$($script:ProgFilaTitulo) · $($script:ProgFilaFeitos) de $($script:ProgFilaTot)" } }
$Handlers['ProgFilaFim'] = { param($v) $script:ProgFilaRodando = $false; $btnProgFilaFechar.Content = 'Fechar'; $tProgFila.Text = "Pronto: $($v.Ok) ok$(if ($v.Er) { ", $($v.Er) com erro" })"; Log "Programas: $($v.Ok) pronto(s)$(if ($v.Er) { ", $($v.Er) com erro" })."; try { Check-Instalados } catch {} }
$btnProgFilaFechar.Add_Click({ if ($script:ProgFilaRodando) { $Sync.ProgCancel = $true; $btnProgFilaFechar.IsEnabled = $false; $btnProgFilaFechar.IsEnabled = $true; Log 'Os programas que faltam foram cancelados (o atual termina).' } else { $bdProgFila.Visibility = 'Collapsed' } })
function Get-ProgNome([string]$id) { try { foreach ($c in $Apps.Values) { foreach ($k in $c.Keys) { if ($c[$k] -eq $id) { return $k } } } } catch {}; ($id -split '\.')[-1] }
function Show-ProgDetalhes([string]$id, [string]$nome) {
    if (-not (Test-Winget)) { return }; Log "Lendo detalhes de $nome..."
    Start-Task "Detalhes: $nome" { $o = (& winget show --id $Arg.Id -e --accept-source-agreements --disable-interactivity 2>&1 | Out-String); Send 'ProgDetalhes' @{ Nome = $Arg.Nome; Id = $Arg.Id; T = $o } } @{ Id = $id; Nome = $nome }
}
$Handlers['ProgDetalhes'] = { param($v)
    $t = "$($v.T)"; $pega = { param($rx) if ($t -match "(?m)^\s*($rx)\s*:\s*(.+)$") { $matches[2].Trim() } else { '' } }
    $ver = & $pega 'Vers.o|Version'; $pub = & $pega 'Editor|Publisher'; $desc = & $pega 'Descri..o|Description'; $site = & $pega 'Home ?page|P.gina inicial|Homepage'; $lic = & $pega 'Licen.a|License'; $tam = & $pega 'Tamanho do instalador|Installer Size'
    if (-not $desc) { $m = [regex]::Match($t, '(?ms)^(Descri..o|Description):\s*\r?\n(.+?)\r?\n\S'); if ($m.Success) { $desc = ($m.Groups[2].Value -replace '\s+', ' ').Trim() } }
    $l = @("$($v.Nome)  ($($v.Id))", '')
    if ($desc) { $l += $desc; $l += '' }
    foreach ($x in @(@('Versão mais nova', $ver), @('Quem faz', $pub), @('Licença', $lic), @('Site', $site), @('Tamanho', $tam))) { if ($x[1]) { $l += "$($x[0]): $($x[1])" } }
    $inst = if ($script:Instalados[$v.Id]) { "Instalado neste PC" + $(if ($script:ProgUpd[$v.Id]) { ' · tem atualização' } else { '' }) } else { 'Não instalado' }; $l += ''; $l += $inst
    Show-Aviso ($l -join "`n") -Titulo $v.Nome
}
function Install-Progs([string[]]$ids, [string]$titulo) {
    $ids = @($ids | Where-Object { $_ } | Select-Object -Unique)
    if (-not $ids.Count -or -not (Test-Winget)) { return }
    Start-ProgFila @($ids | ForEach-Object { @{ Id = $_; Nome = (Get-ProgNome $_); Upd = $false } }) $(if ($titulo) { $titulo } else { "Instalando $($ids.Count) programa(s)" })
}
function Update-Progs([string[]]$ids) {
    if (-not $ids.Count -or -not (Test-Winget)) { return }
    Start-ProgFila @($ids | ForEach-Object { @{ Id = $_; Nome = (Get-ProgNome $_); Upd = $true } }) "Atualizando $($ids.Count) programa(s)"
}
# ---------- Seleção (barra no rodapé)
function Update-ProgSel {
    $n = $script:ProgSel.Count
    $bdProgSel.Visibility = if ($n) { 'Visible' } else { 'Collapsed' }
    $tProgSelN.Text = if ($n -eq 1) { '1 selecionado' } else { "$n selecionados" }
    $tProgSelNomes.Text = (@($script:ProgSel | ForEach-Object { $nm = $script:ProgNome[$_]; if (-not $nm) { $nm = $_ }; if ($script:ProgUpd[$_]) { "$nm (atualizar)" } else { $nm } }) -join ', ')
    $btnProgSelInstalar.Content = if ($n -eq 1) { 'Instalar 1 programa' } else { "Instalar $n programas" }
}
function Set-ProgSel([string]$id, [bool]$on) {
    if ($on -and -not $script:ProgSel.Contains($id)) { [void]$script:ProgSel.Add($id) }
    if (-not $on -and $script:ProgSel.Contains($id)) { $script:ProgSel.Remove($id) }
    Update-ProgSel
}
# ---------- Card de programa
function New-ProgCard([string]$id, [string]$nome, [string]$sub, [bool]$catalogo, [string]$fonte) {
    $sel = $script:ProgSel.Contains($id)
    $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.Width = 290; $card.Padding = '16,14'
    if ($sel) { $card.BorderBrush = Brush '#4F8CFF' }
    $sp = New-Object Windows.Controls.StackPanel
    $top = New-Object Windows.Controls.DockPanel
    $cb = New-Object Windows.Controls.CheckBox; $cb.IsChecked = $sel; $cb.Tag = @{ Id = $id; Card = $card }; $cb.VerticalAlignment = 'Top'; $cb.ToolTip = 'Selecionar para instalar junto com outros'
    $cb.Add_Click({ param($s) Set-ProgSel $s.Tag.Id ([bool]$s.IsChecked); $s.Tag.Card.BorderBrush = if ($s.IsChecked) { Brush '#4F8CFF' } else { Brush '#2E2E34' } })
    [Windows.Controls.DockPanel]::SetDock($cb, 'Right'); [void]$top.Children.Add($cb)
    $ic = New-ProgIcon $id $nome 42; $ic.Margin = '0,0,12,0'; [void]$top.Children.Add($ic)
    $tx = New-Object Windows.Controls.StackPanel; $tx.VerticalAlignment = 'Center'
    $tn = New-Object Windows.Controls.TextBlock; $tn.Text = $nome; $tn.FontSize = 15; $tn.FontWeight = 'SemiBold'; $tn.TextTrimming = 'CharacterEllipsis'
    $ts = New-Object Windows.Controls.TextBlock; $ts.Text = $sub; $ts.Style = $win.FindResource('Sub'); $ts.FontSize = 12; $ts.TextTrimming = 'CharacterEllipsis'; $ts.TextWrapping = 'NoWrap'
    [void]$tx.Children.Add($tn); [void]$tx.Children.Add($ts); [void]$top.Children.Add($tx)
    [void]$sp.Children.Add($top)
    if (-not $catalogo) {
        $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,8,0,0'
        foreach ($c in @(@($fonte, '#9A9AA5'), @('Não verificado pelo ROdin', '#F5B83D'))) {
            if (-not $c[0]) { continue }
            $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 8; $ch.Padding = '8,2'; $ch.Margin = '0,0,6,0'; $ch.Background = Get-Tinta $c[1] 0x26
            $ct = New-Object Windows.Controls.TextBlock; $ct.Text = $c[0]; $ct.FontSize = 11; $ct.FontWeight = 'SemiBold'; $ct.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString($c[1]); $ch.Child = $ct
            [void]$wp.Children.Add($ch)
        }
        [void]$sp.Children.Add($wp)
    }
    $bot = New-Object Windows.Controls.DockPanel; $bot.Margin = '0,12,0,0'; $bot.LastChildFill = $false
    if ($catalogo -and $AppSites[$id]) {
        $lk = New-Object Windows.Controls.Button; $lk.Style = $win.FindResource('IconBtn'); $lk.FontFamily = $win.FontFamily; $lk.FontSize = 12; $lk.Foreground = Brush '#4F8CFF'; $lk.Content = 'Site oficial'; $lk.Tag = $id
        $lk.Add_Click({ param($s) Open-ProgSite $s.Tag }); [Windows.Controls.DockPanel]::SetDock($lk, 'Right'); [void]$bot.Children.Add($lk)
    }
    if ($script:Instalados[$id] -and $script:ProgUpd[$id]) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0'; $b.Foreground = Brush '#FCE100'; $b.BorderBrush = Get-Tinta '#F5B83D' 0x66; $b.Tag = $id
        $b.Content = 'Atualizar'; $b.Add_Click({ param($s) Update-Progs @($s.Tag) }); [void]$bot.Children.Add($b)
    } elseif ($script:Instalados[$id]) {
        $t = New-Object Windows.Controls.TextBlock; $t.Text = [string][char]0x2713 + '  Instalado'; $t.Foreground = Brush '#6CCB5F'; $t.FontWeight = 'SemiBold'; $t.VerticalAlignment = 'Center'; [void]$bot.Children.Add($t)
    } else {
        $b = New-Object Windows.Controls.Button; $b.Margin = '0'; $b.Content = 'Instalar'; $b.Tag = @{ Id = $id; Nome = $nome }
        $b.Add_Click({ param($s) Install-Progs @($s.Tag.Id) "Instalando $($s.Tag.Nome)" }); [void]$bot.Children.Add($b)
    }
    [void]$sp.Children.Add($bot)
    $cm = New-Object Windows.Controls.ContextMenu; $mi = New-Object Windows.Controls.MenuItem; $mi.Header = 'Detalhes do programa'; $mi.Tag = @{ Id = $id; Nome = $nome }
    $mi.Add_Click({ param($s) Show-ProgDetalhes $s.Tag.Id $s.Tag.Nome }); [void]$cm.Items.Add($mi)
    if ($AppSites[$id]) { $mi2 = New-Object Windows.Controls.MenuItem; $mi2.Header = 'Abrir o site oficial'; $mi2.Tag = $id; $mi2.Add_Click({ param($s) Open-ProgSite ([string]$s.Tag) }); [void]$cm.Items.Add($mi2) }
    $card.ContextMenu = $cm; $card.ToolTip = 'Botão direito: detalhes do programa'
    $card.Child = $sp; $card
}
# ---------- Início: kits e categorias
function Build-ProgHome {
    $wpProgChips.Children.Clear()
    $mb = New-Object Windows.Controls.TextBlock; $mb.Text = 'Mais buscados:'; $mb.Style = $win.FindResource('Sub'); $mb.FontSize = 13; $mb.VerticalAlignment = 'Center'; $mb.Margin = '0,0,8,8'; [void]$wpProgChips.Children.Add($mb)
    foreach ($q in @('Chrome', 'VLC', '7-Zip', 'Discord', 'Steam', 'OBS Studio', 'pdf')) {
        $c = New-Object Windows.Controls.Button; $c.Style = $win.FindResource('Ghost'); $c.Content = $q; $c.Tag = $q; $c.MinHeight = 30; $c.Padding = '12,3'
        $c.Add_Click({ param($s) $tbProgBusca.Text = $s.Tag; Search-Progs }); [void]$wpProgChips.Children.Add($c)
    }
    # Kits: barra recolhida e cards (os do ROdin e os montados por você)
    $wpKitChips.Children.Clear(); $wpKits.Children.Clear()
    foreach ($k in @($KitInfo.Keys | Where-Object { "$_" -like 'meu*' })) { $KitInfo.Remove($k); $Kits.Remove($k) }
    $mk = 0; foreach ($m in @($script:Cfg.MeusKits | Where-Object { $_ })) { $mk++; $KitInfo["meu$mk"] = @{ Nome = [string]$m.Nome; Desc = 'Kit montado por você.'; G = 'E734'; Cor = '#14B8A6'; Meu = $mk }; $Kits["meu$mk"] = @($m.Ids) }
    foreach ($k in @($KitInfo.Keys)) {
        $ki = $KitInfo[$k]; $ids = @($Kits[$k])
        $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 12; $ch.Padding = '10,3'; $ch.Margin = '0,2,6,2'; $ch.Background = Brush '#1E1E22'
        $ct = New-Object Windows.Controls.TextBlock; $ct.FontSize = 12; $r1 = New-Object Windows.Documents.Run('●  '); $r1.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString($ki.Cor)
        [void]$ct.Inlines.Add($r1); [void]$ct.Inlines.Add((New-Object Windows.Documents.Run($ki.Nome))); $ch.Child = $ct; [void]$wpKitChips.Children.Add($ch)
        $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.Width = 290
        $sp = New-Object Windows.Controls.StackPanel
        $hd = New-Object Windows.Controls.DockPanel; $g = New-Glifo $ki.G $ki.Cor 40 19; $g.Margin = '0,0,12,0'; [void]$hd.Children.Add($g)
        $hs = New-Object Windows.Controls.StackPanel; $hs.VerticalAlignment = 'Center'
        $hn = New-Object Windows.Controls.TextBlock; $hn.Text = $ki.Nome; $hn.FontWeight = 'SemiBold'; $hn.FontSize = 15
        $hq = New-Object Windows.Controls.TextBlock; $hq.Text = "$($ids.Count) programas"; $hq.Style = $win.FindResource('Sub'); $hq.FontSize = 12
        [void]$hs.Children.Add($hn); [void]$hs.Children.Add($hq); [void]$hd.Children.Add($hs); [void]$sp.Children.Add($hd)
        $de = New-Object Windows.Controls.TextBlock; $de.Text = $ki.Desc; $de.Style = $win.FindResource('Sub'); $de.Margin = '0,10,0,4'; [void]$sp.Children.Add($de)
        $nomes = @($ids | ForEach-Object { $script:ProgNome[$_] } | Where-Object { $_ })
        $ls = New-Object Windows.Controls.TextBlock; $ls.Style = $win.FindResource('Sub'); $ls.FontSize = 12; $ls.Foreground = Brush '#9A9AA5'
        $ls.Text = (($nomes | Select-Object -First 4) -join ' · ') + $(if ($nomes.Count -gt 4) { " · +$($nomes.Count - 4)" } else { '' }); [void]$sp.Children.Add($ls)
        $bt = New-Object Windows.Controls.WrapPanel; $bt.Margin = '0,12,0,0'
        $bi = New-Object Windows.Controls.Button; $bi.Content = 'Instalar kit'; $bi.Tag = $k
        $bi.Add_Click({ param($s) $f = @($Kits[$s.Tag] | Where-Object { -not $script:Instalados[$_] }); if (-not $f.Count) { Log 'Todos os programas desse kit já estão instalados.'; return }
            if (Confirm ("Instalar o kit {0}? São {1} programa(s) que ainda não estão no PC." -f $KitInfo[$s.Tag].Nome, $f.Count)) { Install-Progs $f "Instalando o kit $($KitInfo[$s.Tag].Nome)" } })
        $bs = New-Object Windows.Controls.Button; $bs.Content = 'Ver lista'; $bs.Style = $win.FindResource('Ghost'); $bs.Tag = $k
        $bs.Add_Click({ param($s) Show-ProgView 'kit' $s.Tag })
        [void]$bt.Children.Add($bi); [void]$bt.Children.Add($bs)
        if ($ki.Meu) { $bx = New-Object Windows.Controls.Button; $bx.Content = 'Excluir'; $bx.Style = $win.FindResource('Ghost'); $bx.Foreground = Brush '#FF99A4'; $bx.Tag = [int]$ki.Meu
            $bx.Add_Click({ param($s) if (Confirm 'Excluir este kit? Os programas não são desinstalados.') { $l = @($script:Cfg.MeusKits | Where-Object { $_ }); $script:Cfg.MeusKits = @(for ($q = 0; $q -lt $l.Count; $q++) { if ($q -ne $s.Tag - 1) { $l[$q] } }); Save-Cfg; Build-ProgHome } })
            [void]$bt.Children.Add($bx) }
        [void]$sp.Children.Add($bt)
        $card.Child = $sp; [void]$wpKits.Children.Add($card)
    }
    # Cartão "Montar meu kit"
    $mc = New-Object Windows.Controls.Border; $mc.Style = $win.FindResource('Card'); $mc.Width = 290; $mc.BorderBrush = Brush '#3A3A42'
    $msp = New-Object Windows.Controls.StackPanel
    $mhd = New-Object Windows.Controls.DockPanel; $mg = New-Glifo 'E710' '#14B8A6' 40 19; $mg.Margin = '0,0,12,0'; [void]$mhd.Children.Add($mg)
    $mt = New-Object Windows.Controls.TextBlock; $mt.Text = 'Montar meu kit'; $mt.FontWeight = 'SemiBold'; $mt.FontSize = 15; $mt.VerticalAlignment = 'Center'; [void]$mhd.Children.Add($mt); [void]$msp.Children.Add($mhd)
    $md = New-Object Windows.Controls.TextBlock; $md.Style = $win.FindResource('Sub'); $md.Margin = '0,10,0,0'
    $md.Text = 'Marque os programas que você sempre instala (nas categorias ou na busca) e clique em “Salvar como kit” na barra de baixo. Bom para levar para outros PCs.'
    [void]$msp.Children.Add($md); $mc.Child = $msp; [void]$wpKits.Children.Add($mc)
    Set-KitsAbertos ([bool]$script:Cfg.KitsAbertos)
    # Categorias
    $wpProgCats.Children.Clear()
    foreach ($cat in $Apps.Keys) {
        $ids = @($Apps[$cat].Values); $inst = @($ids | Where-Object { $script:Instalados[$_] }).Count
        $vis = $CatVisual[$cat]; if (-not $vis) { $vis = @('E719', '#9A9AA5') }
        $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card'); $card.Width = 226; $card.ToolTip = $cat; $card.Cursor = 'Hand'; $card.Tag = $cat
        $card.Padding = '14,12'; $li = New-Object Windows.Controls.DockPanel; $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $g = New-Glifo $vis[0] $vis[1] 38 18; $g.Margin = '0,0,12,0'; $g.VerticalAlignment = 'Center'; [void]$li.Children.Add($g); [void]$li.Children.Add($sp)
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $cat; $n.FontWeight = 'SemiBold'; $n.Margin = '0,0,0,1'; $n.TextTrimming = 'CharacterEllipsis'; [void]$sp.Children.Add($n)
        $q = New-Object Windows.Controls.TextBlock; $q.Style = $win.FindResource('Sub'); $q.FontSize = 12
        $q.Text = "$($ids.Count) programas" + $(if ($inst) { " · $inst instalado$(if ($inst -gt 1) { 's' })" } else { '' }); [void]$sp.Children.Add($q)
        $card.Child = $li
        $card.Add_MouseEnter({ param($o) $o.BorderBrush = Brush '#4F8CFF' }); $card.Add_MouseLeave({ param($o) $o.BorderBrush = Brush '#2E2E34' })
        $card.Add_MouseLeftButtonUp({ param($o) Show-ProgView 'cat' $o.Tag })
        [void]$wpProgCats.Children.Add($card)
    }
}
function Set-KitsAbertos([bool]$a) {
    $wpKits.Visibility = if ($a) { 'Visible' } else { 'Collapsed' }
    $tKitsMostrar.Text = if ($a) { 'Esconder  ' + [char]0x25B4 } else { 'Mostrar  ' + [char]0x25BE }
}
$bdKitsBarra.Add_MouseLeftButtonUp({ $a = $wpKits.Visibility -ne 'Visible'; Set-KitsAbertos $a; $script:Cfg.KitsAbertos = $a; Save-Cfg })
# ---------- Listas: categoria, kit, busca e atualizações
function Set-ProgFiltro([string]$f) { $script:ProgView.Filtro = $f; Show-ProgView $script:ProgView.Modo $script:ProgView.Arg }
function Show-ProgView([string]$modo, $arg) {
    if ($modo -ne $script:ProgView.Modo -or "$arg" -ne "$($script:ProgView.Arg)") { $script:ProgView.Filtro = 'Todos' }
    $script:ProgView.Modo = $modo; $script:ProgView.Arg = $arg
    if ($modo -eq 'home') { $spProgHome.Visibility = 'Visible'; $spProgLista.Visibility = 'Collapsed'; Build-ProgHome; return }
    $spProgHome.Visibility = 'Collapsed'; $spProgLista.Visibility = 'Visible'
    $spProgWinget.Visibility = 'Collapsed'; $bdProgNada.Visibility = 'Collapsed'; $wpProgLista.Children.Clear()
    $ids = @()
    switch ($modo) {
        'cat' { $ids = @($Apps[$arg].Values); $tProgListaTit.Text = $arg }
        'kit' { $ids = @($Kits[$arg] | Where-Object { $script:ProgNome[$_] }); $tProgListaTit.Text = "Kit $($KitInfo[$arg].Nome)" }
        'upd' { $ids = @($script:ProgNome.Keys | Where-Object { $script:ProgUpd[$_] }); $tProgListaTit.Text = 'Atualizações disponíveis' }
        'busca' {
            $q = "$arg".Trim().ToLower(); $tProgListaTit.Text = 'Resultados para "' + $arg + '"'
            $cats = @($ProgSinonimos.Keys | Where-Object { $q -like "*$_*" } | ForEach-Object { $ProgSinonimos[$_] } | Select-Object -Unique)
            $ids = @($script:ProgNome.Keys | Where-Object { $script:ProgNome[$_].ToLower() -like "*$q*" -or $_.ToLower() -like "*$q*" -or $script:ProgCat[$_].ToLower() -like "*$q*" -or $cats -contains $script:ProgCat[$_] } | Sort-Object { $script:ProgNome[$_] })
        }
    }
    $tot = $ids.Count; $inst = @($ids | Where-Object { $script:Instalados[$_] }).Count
    $tProgListaSub.Text = if ($modo -eq 'busca') { if ($tot) { "$tot no catálogo do ROdin" } else { 'Nada no catálogo do ROdin' } } else { "$tot programas · $inst instalado$(if ($inst -ne 1) { 's' })" }
    $vis = switch ($script:ProgView.Filtro) {
        'Não instalados' { @($ids | Where-Object { -not $script:Instalados[$_] }) }
        'Instalados' { @($ids | Where-Object { $script:Instalados[$_] }) }
        'Com atualização' { @($ids | Where-Object { $script:Instalados[$_] -and $script:ProgUpd[$_] }) }
        default { $ids }
    }
    foreach ($id in $vis) { [void]$wpProgLista.Children.Add((New-ProgCard $id $script:ProgNome[$id] $script:ProgCat[$id] $true $null)) }
    $spProgFiltro.Children.Clear()
    foreach ($n in @('Todos', 'Não instalados', 'Instalados', 'Com atualização')) {
        $b = New-Object Windows.Controls.Button; $b.Content = $n; $b.Tag = $n; $b.Margin = '0'; $b.MinHeight = 30; $b.Padding = '12,4'
        if ($n -eq $script:ProgView.Filtro) { $b.Style = $win.FindResource('Ghost'); $b.FontWeight = 'SemiBold' } else { $b.Style = $win.FindResource('IconBtn'); $b.FontFamily = $win.FontFamily; $b.FontSize = 13; $b.Foreground = Brush '#B9B9C2' }
        $b.Add_Click({ param($s) Set-ProgFiltro $s.Tag }); [void]$spProgFiltro.Children.Add($b)
    }
    if ($modo -eq 'busca') {
        $spProgWinget.Visibility = 'Visible'; $wpProgWinget.Children.Clear(); $tProgWingetSub.Text = 'Procurando no catálogo completo do winget...'
        if (Get-Command winget -EA SilentlyContinue) { Start-Task 'Buscar no winget' $script:JobProgBusca @{ Q = "$arg"; Ja = @($script:ProgNome.Keys) } }
        else { $tProgWingetSub.Text = 'winget não encontrado neste Windows.' }
    }
    if ($modo -eq 'upd' -and -not $tot) { $tProgListaSub.Text = 'Nenhum programa da lista com atualização. Use "Atualizar todos" para atualizar os outros programas do PC.' }
    $svProgramas.ScrollToTop()
}
function Search-Progs { $q = $tbProgBusca.Text.Trim(); if ($q) { Show-ProgView 'busca' $q } else { Show-ProgView 'home' $null } }
$script:JobProgBusca = {
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $out = @(& winget search --query $Arg.Q --accept-source-agreements 2>$null | ForEach-Object { ("$_" -split "`r")[-1] })
    $itens = New-Object System.Collections.ArrayList
    $i = -1; for ($k = 0; $k -lt $out.Count; $k++) { if ($out[$k] -match '^-{5,}') { $i = $k; break } }
    if ($i -gt 0) {
        $hd = $out[$i - 1]; $cols = @([regex]::Matches($hd, '\S+') | ForEach-Object { $_.Index })
        if ($cols.Count -ge 3) {
            for ($k = $i + 1; $k -lt $out.Count -and $itens.Count -lt 12; $k++) {
                $l = $out[$k]; if ($l.Length -lt $cols[2]) { continue }
                $nome = $l.Substring(0, $cols[1]).Trim(); $id = ($l.Substring($cols[1], $cols[2] - $cols[1]).Trim() -split '\s+')[0]
                $ver = if ($cols.Count -gt 3 -and $l.Length -gt $cols[3]) { $l.Substring($cols[2], $cols[3] - $cols[2]).Trim() } else { $l.Substring($cols[2]).Trim() }
                $fonte = ($l.Trim() -split '\s+')[-1]
                if ($id -and $Arg.Ja -notcontains $id) { [void]$itens.Add(@{ Nome = $nome; Id = $id; Ver = $ver; Fonte = $fonte }) }
            }
        }
    }
    Send 'ProgWinget' @{ Q = $Arg.Q; Itens = @($itens) }
}
$script:JobProgUpd = {
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $out = @(& winget upgrade --accept-source-agreements 2>$null | ForEach-Object { ("$_" -split "`r")[-1] })
    $ids = New-Object System.Collections.ArrayList; $n = 0
    $i = -1; for ($k = 0; $k -lt $out.Count; $k++) { if ($out[$k] -match '^-{5,}') { $i = $k; break } }
    if ($i -gt 0) {
        $cols = @([regex]::Matches($out[$i - 1], '\S+') | ForEach-Object { $_.Index })
        for ($k = $i + 1; $k -lt $out.Count; $k++) {
            $l = $out[$k]; if (-not $l.Trim() -or $cols.Count -lt 3 -or $l.Length -lt $cols[2]) { break }
            $id = ($l.Substring($cols[1], $cols[2] - $cols[1]).Trim() -split '\s+')[0]; if ($id) { [void]$ids.Add($id); $n++ }
        }
    }
    Send 'ProgUpd' @{ Ids = @($ids); N = $n }
}
function Check-Instalados {
    if (-not (Get-Command winget -EA SilentlyContinue)) { $tInstStatus.Text = 'winget não encontrado'; return }
    $tInstStatus.Text = 'verificando o que já está instalado...'
    Start-Task 'Verificar programas instalados' {
        $f = Join-Path $env:TEMP ("odin-winget-{0}.json" -f [guid]::NewGuid().ToString('N'))
        & winget export -o $f --accept-source-agreements 2>&1 | Out-Null
        $ids = @()
        if (Test-Path $f) { try { $j = Get-Content $f -Raw | ConvertFrom-Json; $ids = @($j.Sources | ForEach-Object { $_.Packages } | ForEach-Object { $_.PackageIdentifier }) } catch {}; Remove-Item $f -Force -EA SilentlyContinue }
        Send 'Instalados' $ids
    }
    Start-Task 'Procurar atualizações' $script:JobProgUpd
}
function Update-ProgStatus {
    $tInstStatus.Inlines.Clear()
    $ni = @($script:ProgNome.Keys | Where-Object { $script:Instalados[$_] }).Count
    $r1 = New-Object Windows.Documents.Run(([string][char]0x2713) + "  $ni da lista instalados no seu PC"); $r1.Foreground = Brush '#6CCB5F'; [void]$tInstStatus.Inlines.Add($r1)
    if ($script:ProgUpdN) {
        [void]$tInstStatus.Inlines.Add((New-Object Windows.Documents.Run('   ·   ')))
        $hl = New-Object Windows.Documents.Hyperlink; $hl.Foreground = Brush '#FCE100'; $hl.TextDecorations = $null
        [void]$hl.Inlines.Add((New-Object Windows.Documents.Run("$($script:ProgUpdN) atualizaç$(if ($script:ProgUpdN -eq 1) { 'ão disponível' } else { 'ões disponíveis' })")))
        $hl.Add_Click({ Show-ProgView 'upd' $null }); [void]$tInstStatus.Inlines.Add($hl)
    }
}
# ---------- Eventos
$tbProgBusca.Add_TextChanged({ $tProgBuscaDica.Visibility = if ($tbProgBusca.Text) { 'Collapsed' } else { 'Visible' } })
$tbProgBusca.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Search-Progs } elseif ($e.Key -eq 'Escape') { $tbProgBusca.Text = ''; Show-ProgView 'home' $null } })
$btnProgBuscar.Add_Click({ Search-Progs })
$btnProgVoltar.Add_Click({ $tbProgBusca.Text = ''; Show-ProgView 'home' $null })
$btnProgSite.Add_Click({ try { Start-Process ('https://www.google.com/search?q=' + [Uri]::EscapeDataString($tbProgBusca.Text.Trim() + ' download site oficial')) } catch {} })
$btnProgSelKit.Add_Click({
    $ids = @($script:ProgSel); if ($ids.Count -lt 2) { Log 'Marque pelo menos 2 programas para montar um kit.'; return }
    Add-Type -AssemblyName Microsoft.VisualBasic
    $n = Ask-Texto "Nome do kit ($($ids.Count) programas):" 'Montar meu kit' 'Meu kit'
    if (-not $n.Trim()) { return }
    $script:Cfg.MeusKits = @(@($script:Cfg.MeusKits | Where-Object { $_ }) + @([pscustomobject]@{ Nome = $n.Trim(); Ids = $ids }))
    Save-Cfg; $script:ProgSel.Clear(); Update-ProgSel; $script:Cfg.KitsAbertos = $true; Save-Cfg
    $tbProgBusca.Text = ''; Show-ProgView 'home' $null; Log "Kit '$($n.Trim())' salvo em Kits prontos." })
$btnProgSelLimpar.Add_Click({ $script:ProgSel.Clear(); Update-ProgSel; Show-ProgView $script:ProgView.Modo $script:ProgView.Arg })
$btnProgSelInstalar.Add_Click({
    $ids = @($script:ProgSel); if (-not $ids.Count) { return }
    $upd = @($ids | Where-Object { $script:Instalados[$_] -and $script:ProgUpd[$_] }); $novos = @($ids | Where-Object { -not ($script:Instalados[$_] -and $script:ProgUpd[$_]) })
    if ($novos.Count) { Install-Progs $novos $null }; if ($upd.Count) { Update-Progs $upd }
    $script:ProgSel.Clear(); Update-ProgSel; Show-ProgView $script:ProgView.Modo $script:ProgView.Arg
})
$btnChecarInst.Add_Click({ Check-Instalados })
Add-Montar 'pProgramas' { Show-ProgView 'home' $null }
Update-ProgStatus

# Ícones dos programas instalados (Desinstalador)
Add-Type -AssemblyName System.Drawing
$script:IconCache = @{}
function Get-ProgIcon([string]$di) {
    if (-not $di) { return $null }
    $p = [Environment]::ExpandEnvironmentVariables(($di.Trim() -replace ',\s*-?\d+\s*$', '').Trim('"', ' '))
    if ($script:IconCache.ContainsKey($p)) { return $script:IconCache[$p] }
    $img = $null
    try {
        if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) {
            $ic = [System.Drawing.Icon]::ExtractAssociatedIcon($p)
            if ($ic) { $img = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions()); $img.Freeze(); $ic.Dispose() }
        }
    } catch {}
    $script:IconCache[$p] = $img; $img
}

# fim: Kits

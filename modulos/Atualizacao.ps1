# ROdin - boas-vindas, atualização do ROdin e relatório.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= VERSÃO 1.0: BOAS-VINDAS, ATUALIZAÇÃO, RELATÓRIO
Add-MarcoAbertura 'Ligar botões e páginas'
Set-Splash 'Lendo os sensores do PC...' 82
foreach ($kv in @(@('Bemvindo', $false), @('AutoUpdate', $true), @('UltUpdCheck', ''), @('TvIp', ''))) { if ($null -eq $script:Cfg[$kv[0]]) { $script:Cfg[$kv[0]] = $kv[1] } }
$RepoOk = $OdinRepo -and $OdinRepo -notmatch 'SEU-USUARIO'

# Boas-vindas (primeira vez, em 3 passos) e novidades (depois de atualizar)
try { $imgWelcome.Source = $imgLogo.Source; $imgNov.Source = $imgLogo.Source } catch {}
$corCartao = if (-not $script:Vidro) { '#FA2B2B2B' } elseif ($script:Neon) { '#F20A1834' } elseif ($script:Claro) { '#F7F4F8FA' } else { '#F2182E38' }
foreach ($bd in @($bdWelCard, $bdNovCard)) { $bd.Background = Brush $corCartao; if ($script:Claro) { $bd.BorderBrush = Brush '#1F0D2B38' } }
function New-WelTile([string]$glifo, [string]$cor, [string]$tit, [string]$sub) {
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 16; $b.Padding = '14,12'; $b.Margin = '0,0,10,10'; $b.BorderThickness = 1
    $b.Background = Brush '#26262B'; $b.BorderBrush = Brush '#2E2E34'
    $sp = New-Object Windows.Controls.StackPanel
    $ic = New-Object Windows.Controls.Border; $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 10; $ic.HorizontalAlignment = 'Left'; $ic.Margin = '0,0,0,9'
    $cc = (Brush $cor).Color; $ic.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x33, $cc.R, $cc.G, $cc.B))
    $g = New-Object Windows.Controls.TextBlock; $g.Text = [string][char][Convert]::ToInt32($glifo, 16); $g.FontFamily = $win.FindResource('Icons'); $g.FontSize = 16; $g.Foreground = Brush $cor; $g.HorizontalAlignment = 'Center'; $g.VerticalAlignment = 'Center'; $ic.Child = $g
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $tit; $t1.FontWeight = 'SemiBold'
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Child = $sp; $b
}
foreach ($r in @(@('E80F', '#3B82F6', 'Painel', 'temperatura, uso e saúde em tempo real'), @('E7FC', '#A855F7', 'Jogos', 'Modo Partida, overlay de FPS e menos travadas'),
        @('E74D', '#10B981', 'Limpeza', 'libera espaço e tira o que deixa o PC lento'), @('E772', '#22C55E', 'Dispositivos Android', 'celular, TV e mais, cuidados pelo PC'))) {
    [void]$ugWelRecursos.Children.Add((New-WelTile $r[0] $r[1] $r[2] $r[3]))
}
$script:WelTema = if ($script:TemaEscolhido) { [string]$script:TemaEscolhido } else { 'Vidro escuro' }
if ($script:WelTema -notin @('Vidro escuro', 'Vidro claro', 'Seguir o Windows')) { $script:WelTema = 'Vidro escuro' }
function Show-WelTemas {
    $ugWelTemas.Children.Clear()
    foreach ($t in @(@('Vidro escuro', 'azul-petróleo escuro, o padrão'), @('Vidro claro', 'claro e suave, bom de dia'), @('Seguir o Windows', 'claro ou escuro junto com o Windows'))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,12,12'; $b.Padding = '10'; $b.Tag = $t[0]; $b.HorizontalContentAlignment = 'Stretch'
        if ($t[0] -eq $script:WelTema) { $b.BorderBrush = Brush $AccentHex; $b.BorderThickness = 2 }
        $sp = New-Object Windows.Controls.StackPanel
        $mini = New-Object Windows.Controls.Border; $mini.Height = 96; $mini.CornerRadius = 10; $mini.BorderThickness = 1; $mini.BorderBrush = Brush '#3A3A42'; $mini.ClipToBounds = $true
        $esc = New-Object Windows.Media.LinearGradientBrush; $esc.StartPoint = '0,0'; $esc.EndPoint = '1,1'; $esc.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#0C1D25'), 0))); $esc.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#163A47'), 1)))
        $cla = New-Object Windows.Media.LinearGradientBrush; $cla.StartPoint = '0,0'; $cla.EndPoint = '1,1'; $cla.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#F2F6F8'), 0))); $cla.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#D3E3E8'), 1)))
        $g = New-Object Windows.Controls.Grid
        if ($t[0] -eq 'Seguir o Windows') {
            foreach ($i in 0, 1) { $c = New-Object Windows.Controls.ColumnDefinition; $g.ColumnDefinitions.Add($c) }
            $e = New-Object Windows.Controls.Border; $e.Background = $esc; $l = New-Object Windows.Controls.Border; $l.Background = $cla; [Windows.Controls.Grid]::SetColumn($l, 1)
            [void]$g.Children.Add($e); [void]$g.Children.Add($l)
        } else { $g.Background = if ($t[0] -eq 'Vidro claro') { $cla } else { $esc } }
        # menu e dois cartões, de enfeite
        $esc2 = $t[0] -ne 'Vidro claro'
        $nav = New-Object Windows.Controls.Border; $nav.Width = 30; $nav.Margin = '8'; $nav.HorizontalAlignment = 'Left'; $nav.CornerRadius = 6; $nav.Background = Brush $(if ($esc2) { '#1AFFFFFF' } else { '#140D2B38' })
        $cd = New-Object Windows.Controls.StackPanel; $cd.Margin = '46,10,10,10'
        foreach ($i in 0, 1) { $k = New-Object Windows.Controls.Border; $k.Height = 26; $k.CornerRadius = 5; $k.Margin = '0,0,0,8'; $k.Background = Brush $(if ($t[0] -eq 'Vidro claro') { '#B3FFFFFF' } else { '#1FFFFFFF' }); [void]$cd.Children.Add($k) }
        $nav.SetValue([Windows.Controls.Grid]::ColumnSpanProperty, 2); $cd.SetValue([Windows.Controls.Grid]::ColumnSpanProperty, 2)
        [void]$g.Children.Add($nav); [void]$g.Children.Add($cd); $mini.Child = $g
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $(if ($t[0] -eq $script:WelTema) { [string][char]0x2713 + '  ' + $t[0] } else { $t[0] }); $t1.FontWeight = 'SemiBold'; $t1.Margin = '2,10,0,0'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $t[1]; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.Margin = '2,2,0,2'; $t2.TextWrapping = 'Wrap'
        [void]$sp.Children.Add($mini); [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Content = $sp
        $b.Add_Click({ param($s) $script:WelTema = [string]$s.Tag; Show-WelTemas }); [void]$ugWelTemas.Children.Add($b)
    }
}
function Get-Apelido { $n = "$($script:Cfg.Apelido)".Trim(); if (-not $n) { $n = Get-NomeWindows }; $n }
function Set-WelPasso([int]$n) {
    $script:WelPasso = $n
    $spWel1.Visibility = if ($n -eq 1) { 'Visible' } else { 'Collapsed' }
    $spWel2.Visibility = if ($n -eq 2) { 'Visible' } else { 'Collapsed' }
    $spWel3.Visibility = if ($n -eq 3) { 'Visible' } else { 'Collapsed' }
    $btnWelVoltar.Visibility = if ($n -gt 1) { 'Visible' } else { 'Collapsed' }
    $btnWelcome.Content = if ($n -eq 3) { 'Começar' } else { "Próximo  $([char]0x2192)" }
    $spWelDots.Children.Clear()
    foreach ($i in 1..3) { $d = New-Object Windows.Controls.Border; $d.Height = 8; $d.Width = $(if ($i -eq $n) { 22 } else { 8 }); $d.CornerRadius = 4; $d.Margin = '3,0'; $d.Background = if ($i -eq $n) { Brush $AccentHex } else { Brush '#3A3A42' }; [void]$spWelDots.Children.Add($d) }
    if ($n -eq 2) { Show-WelTemas }
    if ($n -eq 3) { $nm = $tbWelNome.Text.Trim(); $tWelPronto.Text = if ($nm) { "Tudo pronto, $nm!" } else { 'Tudo pronto!' } }
}
function Complete-Welcome([string]$pagina, [scriptblock]$depois) {
    $script:Cfg.Bemvindo = $true; $script:Cfg.AlertaTemp = [bool]$wAlertas.IsChecked; $script:Cfg.AutoUpdate = [bool]$wUpdate.IsChecked
    $script:Cfg.Apelido = $tbWelNome.Text.Trim(); $script:Cfg.UltVersaoVista = $OdinVersion
    $chkAlertaTemp.IsChecked = $script:Cfg.AlertaTemp; $chkUpd.IsChecked = $script:Cfg.AutoUpdate
    if ($wIniciar.IsChecked) { $chkIniciarWin.IsChecked = $true; [void](Set-OdinTask 'Iniciar com o Windows' '-Bandeja' (New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name)) $true) }
    $mudaTema = $script:WelTema -ne $script:TemaEscolhido
    if ($wPonto.IsChecked) { if ($mudaTema) { $script:Cfg.PontoAoAbrir = $true } else { $btnCriarPonto.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } }
    Save-Cfg
    $ovWelcome.Visibility = 'Collapsed'
    $nm = Get-Apelido; $script:NomeOla = $nm; $script:OlaHora = -1; try { Update-Saudacao } catch {}
    Log $(if ($nm) { "Bem-vindo ao ROdin, $nm!" } else { 'Bem-vindo ao ROdin!' })
    if ($pagina) { Go-Page $pagina }
    if ($mudaTema) { $script:Cfg.Tema = $script:WelTema; Save-Cfg; Restart-RodinNaPagina "o tema $($script:WelTema)"; return }
    if ($depois) { & $depois }
}
foreach ($r in @(@('E9D9', '#3B82F6', 'Analisar a saúde do PC', 'temperaturas, disco, memória e o que precisa de atenção', 'pPainel', { $btnAnalisar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }),
        @('E74D', '#10B981', 'Ver o que dá para limpar', 'quanto espaço o ROdin consegue liberar', 'pLimpeza', $null),
        @('E772', '#22C55E', 'Conectar celular ou TV', 'backup, limpeza e controle pelo PC', 'pDispositivos', $null))) {
    $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,12,12'; $b.Padding = '0'; $b.HorizontalContentAlignment = 'Stretch'; $b.BorderThickness = 0; $b.Background = [Windows.Media.Brushes]::Transparent
    $t = New-WelTile $r[0] $r[1] $r[2] $r[3]; $t.Margin = '0'; $b.Content = $t; $b.Tag = @{ P = $r[4]; A = $r[5] }
    $b.Add_Click({ param($s) Complete-Welcome $s.Tag.P $s.Tag.A }); [void]$ugWelInicio.Children.Add($b)
}
$btnWelcome.Add_Click({ if ($script:WelPasso -lt 3) { Set-WelPasso ($script:WelPasso + 1) } else { Complete-Welcome 'pPainel' $null } })
$btnWelVoltar.Add_Click({ if ($script:WelPasso -gt 1) { Set-WelPasso ($script:WelPasso - 1) } })
if (-not $script:Cfg.Bemvindo) { $tbWelNome.Text = Get-Apelido; Set-WelPasso 1; $ovWelcome.Visibility = 'Visible' }
if ($script:Cfg.PontoAoAbrir) {
    $script:Cfg.PontoAoAbrir = $false; Save-Cfg
    try { $btnCriarPonto.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } catch {}
}
# Novidades: aparece uma vez depois de atualizar, com as notas desta versão (NOVIDADES.txt)
function Get-NovidadesVersao([string]$ver) {
    $arq = Join-Path $OdinDir 'NOVIDADES.txt'; if (-not (Test-Path -LiteralPath $arq)) { return @() }
    $itens = New-Object System.Collections.ArrayList; $dentro = $false
    foreach ($l in @(Get-Content -LiteralPath $arq -Encoding UTF8)) {
        if ($l -match '^ROdin (\d+\.\d+\.\d+)') { if ($dentro) { break }; $dentro = ($matches[1] -eq $ver); continue }
        if ($dentro -and $l -match '^\s*-\s*(.+)$') { [void]$itens.Add($matches[1].Trim()) }
    }
    , $itens
}
function Show-Novidades {
    $itens = Get-NovidadesVersao $OdinVersion
    if (-not $itens.Count) { return $false }
    $tNovTit.Text = "ROdin $OdinVersion"; $spNov.Children.Clear()
    foreach ($i in $itens) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,8'
        $p = New-Object Windows.Controls.Border; $p.Width = 6; $p.Height = 6; $p.CornerRadius = 3; $p.Background = Brush $AccentHex; $p.Margin = '2,7,12,0'; $p.VerticalAlignment = 'Top'
        [Windows.Controls.DockPanel]::SetDock($p, 'Left'); [void]$dp.Children.Add($p)
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $i; $t.TextWrapping = 'Wrap'; [void]$dp.Children.Add($t)
        [void]$spNov.Children.Add($dp)
    }
    $ovNovidades.Visibility = 'Visible'; $true
}
$btnNovOk.Add_Click({ $ovNovidades.Visibility = 'Collapsed'; $script:Cfg.UltVersaoVista = $OdinVersion; Save-Cfg })
$btnNovTudo.Add_Click({ try { Start-Process notepad.exe "`"$(Join-Path $OdinDir 'NOVIDADES.txt')`"" } catch {} })
if ($script:Cfg.Bemvindo -and "$($script:Cfg.UltVersaoVista)" -ne $OdinVersion -and -not $Bandeja) {
    if (-not (Show-Novidades)) { $script:Cfg.UltVersaoVista = $OdinVersion; Save-Cfg }
}

# Atualização pelo GitHub Releases
$chkUpd.IsChecked = [bool]$script:Cfg.AutoUpdate
$chkUpd.Add_Click({ $script:Cfg.AutoUpdate = [bool]$chkUpd.IsChecked; Save-Cfg })
$jobUpdate = {
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $r = Invoke-RestMethod "https://api.github.com/repos/$($Arg.Repo)/releases/latest" -Headers @{ 'User-Agent' = 'Odin'; 'Accept' = 'application/vnd.github+json' } -UseBasicParsing
    $ver = ("$($r.tag_name)" -replace '^[vV]', '')
    $asset = @($r.assets | Where-Object { $_.name -like '*.zip' }) + @($r.assets | Where-Object { $_.name -like '*.exe' }) | Select-Object -First 1
    # impressão digital: nome novo (.sha256.txt) primeiro; o .sha256 antigo fica de reserva
    $sha = @($r.assets | Where-Object { $_.name -eq "$($asset.name).sha256.txt" }) + @($r.assets | Where-Object { $_.name -eq "$($asset.name).sha256" }) | Select-Object -First 1
    Send 'Update' @{ Ver = $ver; Url = "$($asset.browser_download_url)"; Sha = "$($sha.browser_download_url)"; Page = "$($r.html_url)"; Notes = "$($r.body)"; Manual = $Arg.Manual }
  } catch { if ($Arg.Manual) { throw } }   # sem internet: tenta de novo na próxima hora, em silêncio
}
function Check-Update([bool]$manual) {
    if (-not $RepoOk) { if ($manual) { Log 'Atualizações: o repositório do GitHub ainda não foi configurado ($OdinRepo no início do Odin.ps1).' }; return }
    if ($manual) { $tUpd.Text = 'Procurando atualizações...' }
    $script:UpdUltima = Get-Date
    Start-Task 'Procurar atualizações' $jobUpdate @{ Repo = $OdinRepo; Manual = $manual }
}
function Test-Newer($a, $b) { try { return ([version]$a -gt [version]$b) } catch { return $false } }
$script:UpdInfo = $null
$btnUpd.Add_Click({ Check-Update $true })
$btnUpdNow.Add_Click({ Install-UpdInfo })
$btnUpdBanner.Add_Click({ Install-UpdInfo })
$btnUpdNotes.Add_Click({
    if (-not $script:UpdInfo) { return }
    if ($script:UpdInfo.Local) {
        $nt = if ($script:UpdInfo.Notes) { $script:UpdInfo.Notes } else { 'Esta versão não trouxe a lista de novidades.' }
        if (Confirm "$nt" -Titulo "Novidades da versão $($script:UpdInfo.Ver)" -Botao 'Instalar e reabrir') { Install-UpdInfo -SemPerguntar }
    } elseif ($script:UpdInfo.Page) { Start-Process $script:UpdInfo.Page }
})
$btnUpdFechar.Add_Click({ $bdUpdate.Visibility = 'Collapsed'; if ($script:UpdInfo) { $script:UpdIgnorada = "$($script:UpdInfo.Ver)|$($script:UpdInfo.File)" } })
$btnUpdArquivo.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog; $dlg.Filter = 'Pacote do ROdin (*.zip)|*.zip'; $dlg.Title = 'Escolha o Odin.zip da versão nova'
    try { $dlg.InitialDirectory = Get-PastaDownloads } catch {}
    if (-not $dlg.ShowDialog($win)) { return }
    $vz = Get-ZipVersao $dlg.FileName
    if (-not $vz) { Show-Aviso 'Esse arquivo não é um pacote do ROdin (não tem o Odin.ps1 dentro).' 'Instalar de um arquivo'; return }
    if (-not (Test-Newer $vz.Ver $OdinVersion)) {
        if (-not (Confirm "Esse pacote é a versão $($vz.Ver) e você já tem a $OdinVersion. Instalar mesmo assim?" -Titulo 'Instalar de um arquivo' -Botao 'Instalar')) { return }
    }
    $btnUpdArquivo.IsEnabled = $false
    Start-Task 'Conferir pacote do ROdin' $jobConferirPacote @{ File = $dlg.FileName; Ver = $vz.Ver; Notes = $vz.Notes; Ch = ''; Origem = 'arq'; Repo = $OdinRepo; Fun = $script:PacoteFuncoes.ToString() }
})
$btnUpdVoltar.Add_Click({ Restore-VersaoAnterior })
# ---------------------------------------------------------------- Atualização sem zip (Downloads / arquivo) e versão anterior guardada
$script:UpdBak = Join-Path $DataDir 'versao-anterior'
$script:UpdScript = Join-Path $DataDir 'atualizar.ps1'
# Roda depois que o ROdin fecha: guarda os arquivos que vão ser trocados, copia os novos e abre o ROdin de novo.
# Se der erro no meio, devolve os arquivos antigos. No modo 'voltar', devolve a versão guardada.
$script:UpdScriptTxt = @'
param([string]$Modo, [string]$Src, [string]$App, [string]$Bak, [string]$Zip, [int]$Pid0, [string]$VerNova, [string]$VerAntiga, [string]$Res)
$ErrorActionPreference = 'Stop'
$log = Join-Path (Split-Path $Bak) 'atualizacao.log'
function L($t) { try { Add-Content -Path $log -Value ("[{0:dd/MM HH:mm:ss}] {1}" -f (Get-Date), $t) -Encoding UTF8 } catch {} }
try { if ($Pid0) { Wait-Process -Id $Pid0 -Timeout 40 -EA SilentlyContinue } } catch {}
Start-Sleep -Milliseconds 800
$ok = $true; $msg = ''
# caminhos completos (o TEMP pode vir com nome curto, tipo RENNAN~1, e isso quebraria as contas de pasta)
try { if ($Src) { $Src = (Get-Item -LiteralPath $Src).FullName.TrimEnd('\') } } catch {}
try { if (Test-Path -LiteralPath $Bak) { $Bak = (Get-Item -LiteralPath $Bak).FullName.TrimEnd('\') } } catch {}
if ($Modo -eq 'voltar') {
    try {
        $info = Get-Content (Join-Path $Bak 'anterior.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $base = Join-Path $Bak 'arquivos'
        foreach ($fl in @(Get-ChildItem -LiteralPath $base -Recurse -File)) {
            $rel = $fl.FullName.Substring($base.Length).TrimStart('\'); $d = Join-Path $App $rel
            New-Item -ItemType Directory -Path (Split-Path $d) -Force | Out-Null; Copy-Item -LiteralPath $fl.FullName -Destination $d -Force
        }
        # arquivos que só existem na versão nova saem junto
        foreach ($n in @($info.Novos)) { if ($n -and $n -notmatch '(^|[\\/])\.\.([\\/]|$)' -and -not [IO.Path]::IsPathRooted($n)) { Remove-Item -LiteralPath (Join-Path $App $n) -Force -EA SilentlyContinue } }
        Remove-Item -LiteralPath $Bak -Recurse -Force -EA SilentlyContinue
        $msg = "voltou|$($info.Versao)"; L "Voltou para a versão $($info.Versao)."
    } catch { $ok = $false; $msg = "erro-voltar|$($_.Exception.Message)"; L "Erro ao voltar: $($_.Exception.Message)" }
} else {
    $copiados = New-Object System.Collections.ArrayList; $novos = @()
    function Igual($a, $b) { try { (Get-FileHash -LiteralPath $a).Hash -eq (Get-FileHash -LiteralPath $b).Hash } catch { $x = Get-Item -LiteralPath $a; $y = Get-Item -LiteralPath $b; $x.Length -eq $y.Length -and $x.LastWriteTimeUtc -eq $y.LastWriteTimeUtc } }
    try {
        if (Test-Path -LiteralPath $Bak) { Remove-Item -LiteralPath $Bak -Recurse -Force }
        $base = Join-Path $Bak 'arquivos'; New-Item -ItemType Directory -Path $base -Force | Out-Null
        $lista = @(Get-ChildItem -LiteralPath $Src -Recurse -File | ForEach-Object { $_.FullName.Substring($Src.Length).TrimStart('\') })
        $novos = @($lista | Where-Object { -not (Test-Path -LiteralPath (Join-Path $App $_)) })
        foreach ($rel in $lista) {
            $d = Join-Path $App $rel
            if (Test-Path -LiteralPath $d) { $b = Join-Path $base $rel; New-Item -ItemType Directory -Path (Split-Path $b) -Force | Out-Null; Copy-Item -LiteralPath $d -Destination $b -Force }
        }
        @{ Versao = $VerAntiga; Nova = $VerNova; Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Pasta = $App; Novos = @($novos) } | ConvertTo-Json | Set-Content (Join-Path $Bak 'anterior.json') -Encoding UTF8
        $bat = "@echo off`r`necho Voltando o ROdin para a versao $VerAntiga...`r`npowershell -NoProfile -ExecutionPolicy Bypass -File ""$(Join-Path (Split-Path $Bak) 'atualizar.ps1')"" -Modo voltar -App ""$App"" -Bak ""$Bak"" -Res ""$Res""`r`n"
        Set-Content -Path (Join-Path $Bak 'Voltar para a versao anterior.bat') -Value $bat -Encoding ASCII
        foreach ($rel in $lista) {
            $d = Join-Path $App $rel; [void]$copiados.Add($rel)   # antes de copiar: um arquivo cortado no meio também precisa voltar
            New-Item -ItemType Directory -Path (Split-Path $d) -Force | Out-Null; Copy-Item -LiteralPath (Join-Path $Src $rel) -Destination $d -Force
        }
        $msg = "ok|$VerNova"; L "Atualizado de $VerAntiga para $VerNova ($($lista.Count) arquivos)."
    } catch {
        $ok = $false; $erro = $_.Exception.Message; L "Erro ao atualizar: $erro. Devolvendo os arquivos antigos."
        $faltou = @()
        # primeiro saem os arquivos novos (abre espaço se o disco encheu), depois voltam os antigos
        foreach ($rel in @($copiados | Where-Object { $novos -contains $_ })) { try { $d = Join-Path $App $rel; if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Force } } catch { L "Não apaguei $rel`: $($_.Exception.Message)" } }
        foreach ($rel in @($copiados | Where-Object { $novos -notcontains $_ })) { try { $b = Join-Path (Join-Path $Bak 'arquivos') $rel; $d = Join-Path $App $rel; if (-not (Test-Path -LiteralPath $d) -or -not (Igual $b $d)) { Copy-Item -LiteralPath $b -Destination $d -Force } } catch { $faltou += $rel; L "Não devolvi $rel`: $($_.Exception.Message)" } }
        $msg = if ($faltou.Count) { "erro-parcial|$erro Arquivos que não voltaram: $($faltou -join ', ')" } else { "erro|$erro" }
    }
    if ($ok -and $Zip -and (Test-Path -LiteralPath $Zip)) { Remove-Item -LiteralPath $Zip -Force -EA SilentlyContinue }
    try { Remove-Item -LiteralPath (Split-Path $Src) -Recurse -Force -EA SilentlyContinue } catch {}
}
try { Set-Content -Path $Res -Value $msg -Encoding UTF8 } catch {}
Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$(Join-Path $App 'Odin.ps1')`""
'@
$script:UpdRes = Join-Path $DataDir 'atualizacao-resultado.txt'
# ---------------------------------------------------------------- Pacote oficial (1.2.26): só instala sem alerta o que bate com o publicado no GitHub
# A preparação é feita dentro da pasta de dados travada: outro programa não consegue trocar os arquivos entre a conferência e a instalação.
$script:UpdDir = Join-Path $DataDir 'atualizar'
$script:PacoteFuncoes = {
# >>> pacote-oficial
function Get-HashOficial([string]$Repo, [string]$Ver, $Cab = @{}) {
    # impressão digital do ROdin.zip publicado; '' quando essa versão não existe no GitHub. Sem internet, dá erro
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $h = @{ 'User-Agent' = 'ROdin' }; foreach ($k in $Cab.Keys) { $h[$k] = $Cab[$k] }
    if ($Ver -notmatch '^\d+(\.\d+){1,3}$') { return '' }
    try { $r = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/tags/v$Ver" -Headers $h -TimeoutSec 30 }
    catch { if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { return '' }; throw }
    $a = @($r.assets | Where-Object { $_.name -eq 'ROdin.zip' })[0]
    if ("$($a.digest)" -match '^sha256:([0-9a-fA-F]{64})$') { return $matches[1].ToLower() }
    $s = @($r.assets | Where-Object { $_.name -in 'ROdin.zip.sha256.txt', 'ROdin.zip.sha256' })[0]; if (-not $s) { return '' }
    $wc = New-Object Net.WebClient; $wc.Headers['User-Agent'] = 'ROdin'; $t = [Text.Encoding]::UTF8.GetString($wc.DownloadData([string]$s.browser_download_url)).Trim([char]0xFEFF, ' ', "`r", "`n")
    if ($t -match '^([0-9a-fA-F]{64})') { $matches[1].ToLower() } else { '' }
}
function Test-PacoteOficial([string]$Arquivo, [string]$Repo, [string]$Ver, $Cab = @{}) {
    # R: sim (igual ao publicado), nao (diferente ou versão que não existe), sem (não deu para conferir)
    $m = (Get-FileHash -LiteralPath $Arquivo -Algorithm SHA256 -EA Stop).Hash.ToLower()
    try { $o = Get-HashOficial $Repo $Ver $Cab; @{ Hash = $m; R = $(if ($o -and $o -eq $m) { 'sim' } else { 'nao' }) } } catch { @{ Hash = $m; R = 'sem'; Erro = $_.Exception.Message } }
}
# >>> pacote-oficial-fim
}
try { if (Test-Path -LiteralPath $script:UpdDir) { Remove-Item -LiteralPath $script:UpdDir -Recurse -Force -EA Stop } } catch {}   # sobras da atualização anterior
function Test-UpdPastaSegura {
    if ($script:Portatil -or $script:DadosTravados) { return $true }
    Show-Aviso "Não atualizei: a pasta de dados do ROdin ($DataDir) não está protegida, e um programa comum poderia trocar os arquivos da atualização.`n`nBaixe o ROdin-Setup na página oficial e instale por cima." 'Atualização'; $false
}
$jobConferirPacote = {
    . ([scriptblock]::Create($Arg.Fun)); $r = @{ R = 'sem'; Hash = '' }
    try { $r = Test-PacoteOficial $Arg.File $Arg.Repo $Arg.Ver } catch { $r = @{ R = 'sem'; Hash = ''; Erro = $_.Exception.Message } }
    Send 'UpdPacote' @{ File = $Arg.File; Ver = $Arg.Ver; Notes = $Arg.Notes; Ch = $Arg.Ch; Origem = $Arg.Origem; R = $r.R; Hash = $r.Hash }
}
function Ask-PacoteNaoOficial($v) {
    $j = New-JanelaRodin 540 $(if ($v.R -eq 'nao') { 'Este pacote não é oficial' } else { 'Não consegui conferir este pacote' }) (Split-Path $v.File -Leaf) $null
    $m = if ($v.R -eq 'nao') { "Ele diz ser a versão $($v.Ver), mas é diferente do que foi publicado no GitHub do ROdin." } else { "Não deu para comparar com o GitHub do ROdin (sem internet ou o site não respondeu). Ele diz ser a versão $($v.Ver)." }
    foreach ($t in @(@($m, '#C8C8D0', 14), @('O ROdin roda como administrador. Um pacote alterado teria acesso total ao seu PC.', '#F5B83D', 14), @('Só continue se foi você mesmo quem montou este arquivo.', '#9A9AA5', 13))) {
        $x = New-Object Windows.Controls.TextBlock; $x.Text = $t[0]; $x.TextWrapping = 'Wrap'; $x.Foreground = Brush $t[1]; $x.FontSize = $t[2]; $x.Margin = '0,0,0,12'; [void]$j.Corpo.Children.Add($x) }
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
    $bl = New-BotaoRodin 'Instalar mesmo assim' 'ghost'; $bl.Add_Click({ param($s) $script:PacRes = $true; [Windows.Window]::GetWindow($s).Close() })
    $bm = New-BotaoRodin 'Não instalar'; $bm.IsDefault = $true; $bm.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($bl); [void]$sp.Children.Add($bm); $j.Rodape.Child = $sp; $script:PacRes = $false; [void]$j.W.ShowDialog(); [bool]$script:PacRes
}
$Handlers['UpdPacote'] = { param($v)
    if ($v.Origem -eq 'arq') {
        $btnUpdArquivo.IsEnabled = $true
        if (-not $v.Hash) { Show-Aviso 'Não consegui ler o arquivo.' 'Instalar de um arquivo'; return }
        if ($v.R -ne 'sim' -and -not (Ask-PacoteNaoOficial $v)) { Log "Pacote $($v.File) não instalado (não é o publicado no GitHub)."; return }
        $script:UpdInfo = @{ Ver = $v.Ver; File = $v.File; Local = $true; Notes = $v.Notes; Apagar = $false; Hash = $v.Hash }; Install-UpdInfo -SemPerguntar; return
    }
    $script:UpdZipCache[$v.Ch] = @{ E = $v.R; T = (Get-Date) }
    if ($v.R -eq 'nao') { Log "Ignorei $($v.File): diz ser o ROdin $($v.Ver), mas não é o publicado no GitHub."; [void](Add-Aviso 'Pacote falso do ROdin em Downloads?' "$(Split-Path $v.File -Leaf) diz ser a versão $($v.Ver), mas não bate com o publicado no GitHub do ROdin. Não foi usado. Se não foi você quem fez, apague o arquivo."); return }
    if ($v.R -eq 'sim') { Show-UpdDownloads $v }
}

function Get-PastaDownloads {
    try {
        $p = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -EA Stop).'{374DE290-123F-4565-9164-39C4925E467B}'
        if ($p) { $p = [Environment]::ExpandEnvironmentVariables($p); if (Test-Path -LiteralPath $p) { return $p } }
    } catch {}
    Join-Path $env:USERPROFILE 'Downloads'
}
# Lê a versão (e as novidades) de dentro do zip sem extrair
function Get-ZipVersao([string]$zip) {
    try { Add-Type -AssemblyName System.IO.Compression.FileSystem -EA SilentlyContinue } catch {}
    $z = $null
    try {
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        $e = @($z.Entries | Where-Object { $_.FullName -match '(^|/)Odin\.ps1$' } | Sort-Object { $_.FullName.Length }) | Select-Object -First 1
        if (-not $e) { return $null }
        $sr = New-Object IO.StreamReader($e.Open()); $buf = New-Object char[] 6000; $n = $sr.Read($buf, 0, 6000); $sr.Close()
        $txt = [string]::new($buf, 0, $n)
        if ($txt -notmatch "\`$OdinVersion = '([0-9][0-9.]*)'") { return $null }
        $ver = $Matches[1]; $notes = $null
        $en = @($z.Entries | Where-Object { $_.FullName -match '(^|/)NOVIDADES\.txt$' }) | Select-Object -First 1
        if ($en) { $sr = New-Object IO.StreamReader($en.Open(), [Text.Encoding]::UTF8); $notes = $sr.ReadToEnd(); $sr.Close() }
        return @{ Ver = $ver; Notes = $notes }
    } catch { return $null } finally { if ($z) { $z.Dispose() } }
}
# Procura um Odin.zip mais novo na pasta Downloads (a cada 30 s, só arquivos dos últimos 14 dias)
$script:UpdZipCache = @{}
function Find-UpdDownloads {
    if ($script:UpdInfo -and $script:UpdInfo.Local -and $bdUpdate.Visibility -eq 'Visible') { return }
    $dl = Get-PastaDownloads; if (-not (Test-Path -LiteralPath $dl)) { return }
    $lim = (Get-Date).AddDays(-14)
    $zs = @(Get-ChildItem -LiteralPath $dl -Filter '*.zip' -File -EA SilentlyContinue | Where-Object { $_.LastWriteTime -gt $lim -and $_.Name -match 'odin' } | Sort-Object LastWriteTime -Descending | Select-Object -First 5)
    foreach ($z in $zs) {
        $ch = "$($z.FullName)|$($z.LastWriteTime.Ticks)"
        $e = $script:UpdZipCache[$ch]
        if ($e -and -not ($e.E -eq 'sem' -and ((Get-Date) - $e.T).TotalMinutes -gt 10)) { continue }   # já conferido; sem internet, tenta de novo depois
        $script:UpdZipCache[$ch] = @{ E = 'visto'; T = (Get-Date) }
        $vz = Get-ZipVersao $z.FullName; if (-not $vz -or -not (Test-Newer $vz.Ver $OdinVersion)) { continue }
        Start-Task 'Conferir pacote do ROdin' $jobConferirPacote @{ File = $z.FullName; Ver = $vz.Ver; Notes = $vz.Notes; Ch = $ch; Origem = 'dl'; Repo = $OdinRepo; Fun = $script:PacoteFuncoes.ToString() }
        return
    }
}
function Show-UpdDownloads($v) {
    if ($script:UpdIgnorada -eq "$($v.Ver)|$($v.File)" -or -not (Test-Path -LiteralPath $v.File)) { return }
    $script:UpdInfo = @{ Ver = $v.Ver; File = $v.File; Local = $true; Notes = $v.Notes; Apagar = $true; Hash = $v.Hash }
    $resumo = if ($v.Notes) { ' · ' + ((@("$($v.Notes)" -split "`r?`n" | Where-Object { $_ -match '^\s*[-•]' } | Select-Object -First 2 | ForEach-Object { ($_ -replace '^\s*[-•]\s*', '').Trim() }) -join ', ')) } else { '' }
    $nz = Split-Path $v.File -Leaf
    $rUpdBanner.Text = "  Nova versão do ROdin pronta: $($v.Ver). Encontrada em Downloads ($nz) e conferida com o GitHub$resumo"
    $bdUpdate.Visibility = 'Visible'; $btnUpdNow.Visibility = 'Visible'
    $tUpd.Text = "Versão $($v.Ver) pronta para instalar ($nz, em Downloads, conferida)."; Update-UpdCartao
    Update-UpdAtalhos; Send-UpdAviso
}
function Update-UpdCartao {
    try {
        $rUpdVer.Text = $OdinVersion
        $rUpdVerSit.Text = if ($script:UpdInfo -and (Test-Newer $script:UpdInfo.Ver $OdinVersion)) { "  ● $($script:UpdInfo.Ver) pronta" } else { '  ● em dia' }
        $rUpdVerSit.Foreground = if ($script:UpdInfo -and (Test-Newer $script:UpdInfo.Ver $OdinVersion)) { Brush '#FCE100' } else { Brush '#86EFAC' }
        $tUpdOnde.Text = 'Downloads'; $tUpdOnde.ToolTip = Get-PastaDownloads
        $aj = Join-Path $script:UpdBak 'anterior.json'
        if (Test-Path -LiteralPath $aj) {
            $an = Get-Content $aj -Raw -Encoding UTF8 | ConvertFrom-Json
            $tUpdAnt.Text = "$($an.Versao)"; $tUpdAntData.Text = "guardada em $($an.Data)"
            $btnUpdVoltar.Content = "Voltar para a $($an.Versao)"; $btnUpdVoltar.Visibility = 'Visible'
        } else { $tUpdAnt.Text = 'nenhuma ainda'; $tUpdAntData.Text = 'é guardada na próxima atualização'; $btnUpdVoltar.Visibility = 'Collapsed' }
    } catch {}
}
# Prepara o pacote (extrai e confere) e entrega para o atualizar.ps1, que roda com o ROdin fechado
function Start-AtualizacaoZip([string]$zip, [string]$verNova, [bool]$apagarZip, [string]$tmpDir, [string]$hash) {
    if (-not (Test-UpdPastaSegura)) { return }
    try {
        $tmp = if ($tmpDir) { $tmpDir } else { Join-Path $script:UpdDir ([guid]::NewGuid().ToString('N')) }
        $x = Join-Path $tmp 'x'; New-Item -ItemType Directory -Path $x -Force | Out-Null
        # copia para a pasta protegida e confere a cópia: é ela que será instalada
        $zc = if ($tmpDir) { $zip } else { $c0 = Join-Path $tmp 'pacote.zip'; Copy-Item -LiteralPath $zip -Destination $c0 -Force -EA Stop; $c0 }
        if (-not $hash -or (Get-FileHash -LiteralPath $zc -Algorithm SHA256 -EA Stop).Hash -ne $hash) { Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue; Show-Aviso 'O pacote mudou depois de conferido. Por segurança, nada foi instalado.' 'Atualização'; return }
        Expand-Archive -LiteralPath $zc -DestinationPath $x -Force
        $src = $x; if (-not (Test-Path (Join-Path $x 'Odin.ps1'))) { $sub = Get-ChildItem $x -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'Odin.ps1') } | Select-Object -First 1; if ($sub) { $src = $sub.FullName } }
        if (-not (Test-Path (Join-Path $src 'Odin.ps1'))) { Show-Aviso 'O pacote da atualização não tem o Odin.ps1. Nada foi mudado.' 'Atualização'; return }
        Set-Content -Path $script:UpdScript -Value $script:UpdScriptTxt -Encoding UTF8
        Remove-Item -LiteralPath $script:UpdRes -Force -EA SilentlyContinue
        $app = Split-Path $script:OdinPs1
        if (-not $verNova) { $verNova = 'nova' }
        # argumento vazio ("") quebra o -File do PowerShell 5.1, então o -Zip só vai quando é para apagar o zip
        $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($script:UpdScript)`" -Modo atualizar -Src `"$src`" -App `"$app`" -Bak `"$($script:UpdBak)`" -Pid0 $PID -VerNova `"$verNova`" -VerAntiga `"$OdinVersion`" -Res `"$($script:UpdRes)`""
        if ($apagarZip) { $a += " -Zip `"$zip`"" }
        Log "Atualizando o ROdin para a versão $verNova. Ele vai fechar e abrir de novo sozinho."
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $a
        $script:SairDeVez = $true; $win.Close()
    } catch { Write-ErroTela 'Atualização' $_; Show-Aviso "Não consegui preparar a atualização: $($_.Exception.Message)`nNada foi mudado." 'Atualização' }
}
function Install-UpdInfo([switch]$SemPerguntar) {
    $u = $script:UpdInfo; if (-not $u) { return }
    if ($u.Local) {
        if (-not (Test-Path -LiteralPath $u.File)) { Show-Aviso 'O arquivo da atualização não está mais lá.' 'Atualização'; $bdUpdate.Visibility = 'Collapsed'; $script:UpdInfo = $null; return }
        if (-not $SemPerguntar -and -not (Confirm "Instalar a versão $($u.Ver) agora? O ROdin fecha, guarda a versão atual ($OdinVersion) e abre de novo sozinho." -Titulo 'Atualizar o ROdin' -Botao 'Instalar e reabrir')) { return }
        Start-AtualizacaoZip $u.File $u.Ver ([bool]$u.Apagar) $null ([string]$u.Hash)
    } else { Install-Update $u.Url $u.Sha -SemPerguntar:$SemPerguntar }
}
function Restore-VersaoAnterior {
    $aj = Join-Path $script:UpdBak 'anterior.json'; if (-not (Test-Path -LiteralPath $aj)) { return }
    $an = Get-Content $aj -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not (Confirm "Voltar para a versão $($an.Versao)? O ROdin fecha, devolve os arquivos dessa versão e abre de novo. Suas configurações continuam." -Titulo 'Voltar para a versão anterior' -Botao 'Voltar')) { return }
    Set-Content -Path $script:UpdScript -Value $script:UpdScriptTxt -Encoding UTF8
    $app = Split-Path $script:OdinPs1
    $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($script:UpdScript)`" -Modo voltar -App `"$app`" -Bak `"$($script:UpdBak)`" -Pid0 $PID -Res `"$($script:UpdRes)`""
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $a
    $script:SairDeVez = $true; $win.Close()
}
# Resultado da última atualização (o atualizar.ps1 deixa um recado e o ROdin mostra ao abrir)
function Show-ResultadoAtualizacao {
    if (-not (Test-Path -LiteralPath $script:UpdRes)) { return }
    try {
        $r = ("$(Get-Content $script:UpdRes -Raw -Encoding UTF8)").Trim(); Remove-Item -LiteralPath $script:UpdRes -Force -EA SilentlyContinue
        $p = $r -split '\|', 2
        switch ($p[0]) {
            'ok'           { Log "ROdin atualizado para a versão $OdinVersion. A versão anterior ficou guardada (Configurações > Sobre)."; Notify 'ROdin atualizado' "Agora você está na versão $OdinVersion." }
            'voltou'       { Log "ROdin voltou para a versão $OdinVersion." ; Notify 'ROdin' "Voltou para a versão $OdinVersion." }
            'erro'         { Show-Aviso "A atualização não deu certo e o ROdin continuou na versão $OdinVersion.`nMotivo: $($p[1])" 'Atualização' }
            'erro-parcial' { Show-Aviso "A atualização falhou no meio e alguns arquivos não voltaram para a versão $OdinVersion. Baixe o instalador na página oficial e instale por cima: suas configurações continuam.`nMotivo: $($p[1])" 'Atualização' }
            'erro-voltar'  { Show-Aviso "Não consegui voltar para a versão anterior.`nMotivo: $($p[1])" 'Atualização' }
        }
    } catch {}
}
$script:UpdTimer = New-Object Windows.Threading.DispatcherTimer; $script:UpdTimer.Interval = [TimeSpan]::FromSeconds(30)
$script:UpdTimer.Add_Tick({ try { Find-UpdDownloads } catch {} })

function Install-Update($url, $sha, [switch]$SemPerguntar) {
    if (-not $url) { Log 'Esta versão não tem arquivo para download; abra a página da versão.'; return }
    if (-not $SemPerguntar -and -not (Confirm "Baixar e instalar a versão $($script:UpdInfo.Ver) agora? O ROdin vai fechar e abrir de novo sozinho." -Titulo 'Atualizar o ROdin' -Botao 'Atualizar agora')) { return }
    if (-not (Test-UpdPastaSegura)) { return }
    Start-Task 'Baixar atualização' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $tmp = Join-Path $Arg.Dir ([guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        $file = Join-Path $tmp ([Uri]$Arg.Url).Segments[-1]
        Invoke-WebRequest $Arg.Url -OutFile $file -UseBasicParsing
        # confere a "impressão digital" (SHA-256) publicada junto na versão: se não bater, não instala
        # baixa como arquivo e lê o texto: o GitHub entrega o .sha256 como binário e o PowerShell 5.1 devolvia bytes em vez do texto
        $esperado = ''
        try {
            $shaArq = Join-Path $tmp 'impressao-digital.txt'
            if (-not $Arg.Sha) { throw 'sem impressão digital' }; Invoke-WebRequest $Arg.Sha -OutFile $shaArq -UseBasicParsing
            $esperado = ([IO.File]::ReadAllText($shaArq).Trim() -split '\s+')[0].ToUpper()
            if ($esperado -notmatch '^[0-9A-F]{64}$') { $esperado = '' }
        } catch {}
        $obtido = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToUpper()
        if (-not $esperado -or $esperado -ne $obtido) {
            Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue
            Send 'UpdateErro' $(if ($esperado) { "O arquivo baixado não bate com a impressão digital publicada (SHA-256). Por segurança, a atualização não foi instalada. Tente de novo mais tarde." } else { "Não consegui ler a impressão digital (SHA-256) da versão. Por segurança, a atualização não foi instalada. Tente de novo mais tarde." })
            return
        }
        Log "Atualização conferida (SHA-256 ok)."
        Send 'UpdateReady' @{ File = $file; Dir = $tmp; Hash = $obtido }
    } @{ Url = $url; Sha = $sha; Dir = $script:UpdDir }
}
$Handlers['UpdateErro'] = { param($v) Log "Atualização: $v"; Show-Aviso $v 'Atualização do ROdin' }
function Apply-Update($v) {
    if ($v.File -like '*.zip') { Start-AtualizacaoZip $v.File $(if ($script:UpdInfo) { "$($script:UpdInfo.Ver)" } else { '' }) $false $v.Dir ([string]$v.Hash); return }
    Log 'Esta versão não tem o ROdin.zip; baixe pela página da versão.'; return
}

# Reportar problema
$btnReport.Add_Click({
    try {
        $d = Join-Path ([Environment]::GetFolderPath('Desktop')) ("ROdin-problema-{0:yyyyMMdd-HHmm}" -f (Get-Date))
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        if (Test-Path $LogFile) { Get-Content $LogFile -Tail 400 -Encoding UTF8 | Set-Content (Join-Path $d 'log.txt') -Encoding UTF8 }
        Save-ErrosMudos; foreach ($ax in 'erros.txt', 'diagnostico.txt') { $ap = Join-Path $DataDir $ax; if (Test-Path -LiteralPath $ap) { Get-Content -LiteralPath $ap -Tail 600 -Encoding UTF8 | Set-Content (Join-Path $d $ax) -Encoding UTF8 } }
        $os = Get-CimInstance Win32_OperatingSystem; $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $info = @(
            "ROdin $OdinVersion", "Windows: $($os.Caption) $($cv.DisplayVersion) (build $($cv.CurrentBuild).$($cv.UBR))", "PowerShell: $($PSVersionTable.PSVersion)",
            "CPU: $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)", "GPU: $((Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' / ')",
            "RAM: $(Fmt (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory)", "Notebook: $([bool](Get-CimInstance Win32_Battery -EA SilentlyContinue))",
            "Recursos avançados: $(if ($NativeErr) { 'ERRO - ' + $NativeErr } else { 'ok' })", "Idioma: $([Globalization.CultureInfo]::CurrentCulture.Name)"
        )
        $info | Set-Content (Join-Path $d 'sistema.txt') -Encoding UTF8
        $zip = "$d.zip"; Compress-Archive -Path "$d\*" -DestinationPath $zip -Force; Remove-Item $d -Recurse -Force
        Start-Process explorer.exe "/select,`"$zip`""
        if ($RepoOk) {
            $body = "**O que aconteceu:**`n(descreva aqui e anexe o arquivo $(Split-Path $zip -Leaf), que está na sua Área de Trabalho)`n`n" + (($info | ForEach-Object { "- $_" }) -join "`n")
            Start-Process ("https://github.com/$OdinRepo/issues/new?title=" + [Uri]::EscapeDataString('Problema: ') + '&body=' + [Uri]::EscapeDataString($body))
        }
        Log "Relatório de problema salvo em $zip"
    } catch { Log "Erro ao gerar o relatório: $($_.Exception.Message)" }
})
$tSobre.Text = "ROdin $OdinVersion  ·  central do PC, celular e TV`nPasta do programa: $(Split-Path $script:OdinPs1)`nDados: $DataDir" + $(if ($RepoOk) { "`nProjeto: github.com/$OdinRepo" } else { '' }) + "`nSe mudar a pasta do ROdin de lugar, ligue de novo as opções automáticas."
if ($script:Cfg.TvIp) { $txtTvIp.Text = $script:Cfg.TvIp }
Show-TvUsadas; Show-CelSalvos
. (Join-Path $OdinDir 'modulos\AvisoAtualizacao.ps1')
. (Join-Path $OdinDir 'modulos\Analise.ps1')
. (Join-Path $OdinDir 'modulos\Relogio.ps1')
. (Join-Path $OdinDir 'modulos\Apk.ps1')
. (Join-Path $OdinDir 'modulos\Loadouts.ps1')
Add-Montar 'atualizacao' { if ($RepoOk -and $script:Cfg.AutoUpdate) { Check-Update $false } }

# fim: Atualizacao

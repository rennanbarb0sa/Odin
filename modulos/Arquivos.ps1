# ROdin - Arquivos: mapa do disco, maiores e duplicados.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= ARQUIVOS
Add-Type -AssemblyName Microsoft.VisualBasic
function Pick-Folder($desc, $tb) { $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = $desc; if ($tb.Text -and (Test-Path $tb.Text)) { $d.SelectedPath = $tb.Text }; if ($d.ShowDialog() -eq 'OK') { $tb.Text = $d.SelectedPath; return $true }; $false }
$jobMapa = {
    $root = $Arg; $items = @()
    try { $dirs = [IO.Directory]::GetDirectories($root) } catch { $dirs = @() }
    foreach ($d in $dirs) {
        try { if (([IO.DirectoryInfo]$d).Attributes -band [IO.FileAttributes]::ReparsePoint) { continue } } catch { continue }
        $items += [pscustomobject]@{ Nome = [IO.Path]::GetFileName($d); Caminho = $d; Bytes = [OdinNative.Files]::DirSize($d); Pasta = $true }
    }
    try { foreach ($f in [IO.Directory]::GetFiles($root)) { try { $items += [pscustomobject]@{ Nome = ([IO.Path]::GetFileName($f) + '  (arquivo)'); Caminho = $f; Bytes = (New-Object IO.FileInfo $f).Length; Pasta = $false } } catch {} } } catch {}
    $tot = [double](($items | Measure-Object Bytes -Sum).Sum); if (-not $tot) { $tot = 1 }
    $dicas = @{ 'windows' = 'Sistema do Windows: não mexa'; 'program files' = 'Programas instalados (desinstale pelo ROdin > Programas)'; 'program files (x86)' = 'Programas 32 bits instalados'
        'programdata' = 'Dados de programas para todos os usuários'; 'users' = 'Pastas pessoais dos usuários'; 'appdata' = 'Configurações e cache de programas'; 'xboxgames' = 'Jogos do Xbox / Game Pass'
        'riot games' = 'Jogos da Riot (Valorant, LoL)'; 'steamlibrary' = 'Biblioteca da Steam'; 'steam' = 'Steam e jogos'; 'downloads' = 'Downloads: confira instaladores antigos'; '$recycle.bin' = 'Lixeira'
        'hiberfil.sys  (arquivo)' = 'Hibernação: dá para desligar em Ganhos rápidos'; 'pagefile.sys  (arquivo)' = 'Memória virtual do Windows: não apague'; 'swapfile.sys  (arquivo)' = 'Memória virtual dos apps: não apague'
        'windows.old' = 'Windows antigo: dá para apagar em Limpeza'; 'videos' = 'Vídeos pessoais'; 'pictures' = 'Fotos e imagens'; 'documents' = 'Documentos pessoais'; 'onedrive' = 'Arquivos do OneDrive'
        'epic games' = 'Jogos da Epic'; 'battle.net' = 'Jogos da Blizzard'; 'call of duty' = 'Call of Duty'; 'temp' = 'Arquivos temporários: limpáveis em Limpeza'; 'nvidia' = 'Arquivos de driver NVIDIA'; 'amd' = 'Arquivos de driver AMD' }
    $rows = @($items | Sort-Object Bytes -Descending | ForEach-Object {
        $pc = 100 * $_.Bytes / $tot; $dk = $_.Nome.ToLower()
        [pscustomobject]@{ Nome = $(if ($_.Pasta) { '📁 ' } else { '📄 ' }) + $_.Nome; Caminho = $_.Caminho; Pasta = $_.Pasta; Tamanho = (Fmt $_.Bytes); Pct = ('{0:N1}%' -f $pc); PctN = [double]$pc; Dica = [string]$dicas[$dk] }
    })
    Send 'Mapa' @{ Root = $root; Rows = $rows; Total = $tot }
}
function Run-Mapa { $p = $txtMapa.Text.Trim(); if (-not (Test-Path -LiteralPath $p)) { Log 'Pasta não encontrada.'; return }; $tMapa.Text = "Analisando $p ..."; Update-MapaCaminho; Start-Task "Mapa do disco: $p" $jobMapa $p }
function Update-MapaCaminho {
    $wpMapaCaminho.Children.Clear(); $p = $txtMapa.Text.Trim().TrimEnd('\'); $partes = @($p -split '\\' | Where-Object { $_ }); $acc = ''
    for ($i = 0; $i -lt $partes.Count; $i++) {
        $acc = if ($i -eq 0) { "$($partes[0])\" } else { (Join-Path $acc $partes[$i]) }
        if ($i -gt 0) { $s = New-Object Windows.Controls.TextBlock; $s.Text = ' › '; $s.Foreground = Brush '#9A9AA5'; $s.VerticalAlignment = 'Center'; [void]$wpMapaCaminho.Children.Add($s) }
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $partes[$i]; $b.Tag = $acc; $b.VerticalAlignment = 'Center'; $b.FontSize = 14
        if ($i -lt $partes.Count - 1) { $b.Cursor = 'Hand'; $b.Foreground = Brush $AccentHex; $b.Add_MouseLeftButtonUp({ param($s2) $txtMapa.Text = [string]$s2.Tag; Run-Mapa }) } else { $b.FontWeight = 'SemiBold' }
        [void]$wpMapaCaminho.Children.Add($b)
    }
}
function Get-ArqSel($lv, [string]$campo) { $i = $lv.SelectedItem; if ($i) { [string]$i.$campo } }
function Send-Lixeira([string]$c) {
    if (-not $c -or -not (Test-Path -LiteralPath $c)) { return $false }
    if ($c -match '^[A-Za-z]:\\(Windows|Program Files|Program Files \(x86\)|ProgramData)(\\|$)') { Show-Aviso 'Esta pasta é do Windows ou de programas. O ROdin não apaga daqui.'; return $false }
    if (-not (Confirm "Enviar para a Lixeira?`n$c" -Titulo 'Enviar para a Lixeira' -Botao 'Enviar' -Perigo)) { return $false }
    try { if ((Get-Item -LiteralPath $c).PSIsContainer) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($c, 'OnlyErrorDialogs', 'SendToRecycleBin') } else { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($c, 'OnlyErrorDialogs', 'SendToRecycleBin') }; Log "Enviado para a Lixeira: $c"; return $true } catch { Log "Não foi possível: $($_.Exception.Message)"; return $false }
}
$miMapaAbrir.Add_Click({ $c = Get-ArqSel $lvMapa 'Caminho'; if ($c) { Start-Process explorer.exe "/select,`"$c`"" } })
$miMapaCopiar.Add_Click({ $c = Get-ArqSel $lvMapa 'Caminho'; if ($c) { [Windows.Clipboard]::SetText($c); Log 'Caminho copiado.' } })
$miMapaLixeira.Add_Click({ $c = Get-ArqSel $lvMapa 'Caminho'; if (Send-Lixeira $c) { Run-Mapa } })
function Set-ArqAba([string]$a) {
    foreach ($x in @(@($tabArqGanhos, $bdArqGanhos, 'Ganhos'), @($tabArqMapa, $bdArqMapa, 'Mapa'), @($tabArqMaiores, $bdArqMaiores, 'Maiores'), @($tabArqDup, $bdArqDup, 'Dup'))) {
        $on = $x[2] -eq $a; $x[1].Visibility = if ($on) { 'Visible' } else { 'Collapsed' }
        if ($on) { $x[0].ClearValue([Windows.FrameworkElement]::StyleProperty) } else { $x[0].Style = $win.FindResource('Ghost') } }
}
foreach ($b in @($tabArqGanhos, $tabArqMapa, $tabArqMaiores, $tabArqDup)) { $b.Add_Click({ param($s) Set-ArqAba ([string]$s.Tag) }) }
foreach ($d in @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -in 'Fixed', 'Removable' })) { [void]$cbMaioresDisco.Items.Add($d.Name.TrimEnd('\')) }; if ($cbMaioresDisco.Items.Count) { $cbMaioresDisco.SelectedIndex = 0 }
$btnMaiores.Add_Click({
    $raiz = "$($cbMaioresDisco.SelectedItem)\"; $tipo = "$($cbMaioresTipo.SelectedItem.Content)"; $tMaiores.Text = "Procurando em $raiz ... (pode levar alguns minutos)"; $lvMaiores.ItemsSource = $null
    Start-Task 'Maiores arquivos' {
        $ext = @{ 'Vídeos' = '\.(mp4|mkv|avi|mov|wmv|webm|ts|m4v)$'; 'Instaladores' = '\.(exe|msi|msix|appx)$'; 'ISOs e imagens' = '\.(iso|img|vhd|vhdx|wim)$'; 'Compactados' = '\.(zip|rar|7z|tar|gz)$' }
        $re = $ext[$Arg.T]; $pula = '^[A-Za-z]:\\(Windows|\$Recycle\.Bin|System Volume Information|Recovery)(\\|$)'
        $lista = New-Object System.Collections.Generic.List[object]; $pilha = New-Object System.Collections.Stack; $pilha.Push($Arg.R); $min = 20MB
        while ($pilha.Count) { $d = $pilha.Pop()
            try { foreach ($s in [IO.Directory]::GetDirectories($d)) { if ($s -match $pula) { continue }; try { if (([IO.DirectoryInfo]$s).Attributes -band [IO.FileAttributes]::ReparsePoint) { continue } } catch { continue }; $pilha.Push($s) } } catch {}
            try { foreach ($f in ([IO.DirectoryInfo]$d).GetFiles()) { if ($f.Length -ge $min -and (-not $re -or $f.Name -match $re)) { $lista.Add($f) } } } catch {}
        }
        $tipos = @{ '\.(mp4|mkv|avi|mov|wmv|webm|ts|m4v)$' = 'Vídeo'; '\.(exe|msi|msix|appx)$' = 'Instalador'; '\.(iso|img|vhd|vhdx|wim)$' = 'Imagem de disco'; '\.(zip|rar|7z|tar|gz)$' = 'Compactado'; '\.(sys)$' = 'Sistema' }
        $top = @($lista | Sort-Object Length -Descending | Select-Object -First 50 | ForEach-Object { $f = $_; $tp = 'Outro'; foreach ($k in $tipos.Keys) { if ($f.Name -match $k) { $tp = $tipos[$k] } }
            [pscustomobject]@{ Nome = $f.Name; Caminho = $f.FullName; Pasta = $f.DirectoryName; Bytes = $f.Length; Tamanho = (Fmt $f.Length); Tipo = $tp; Data = $f.LastWriteTime.ToString('dd/MM/yyyy') } })
        Send 'Maiores' $top
    } @{ R = $raiz; T = $tipo }
})
$Handlers['Maiores'] = { param($v) $lvMaiores.ItemsSource = @($v); $s = 0; foreach ($x in @($v)) { $s += $x.Bytes }; $tMaiores.Text = "$(@($v).Count) arquivos grandes somando $(Fmt $s). Botão direito para mostrar no Explorer ou enviar para a Lixeira." }
$miMaioresAbrir.Add_Click({ $c = Get-ArqSel $lvMaiores 'Caminho'; if ($c) { Start-Process explorer.exe "/select,`"$c`"" } })
$miMaioresCopiar.Add_Click({ $c = Get-ArqSel $lvMaiores 'Caminho'; if ($c) { [Windows.Clipboard]::SetText($c); Log 'Caminho copiado.' } })
$miMaioresLixeira.Add_Click({ $c = Get-ArqSel $lvMaiores 'Caminho'; if (Send-Lixeira $c) { $lvMaiores.ItemsSource = @(@($lvMaiores.ItemsSource) | Where-Object { $_.Caminho -ne $c }) } })
foreach ($pp in @(@('Downloads', (Join-Path $env:USERPROFILE 'Downloads')), @('Imagens', [Environment]::GetFolderPath('MyPictures')), @('Vídeos', [Environment]::GetFolderPath('MyVideos')), @('Documentos', [Environment]::GetFolderPath('MyDocuments')), @('Área de Trabalho', [Environment]::GetFolderPath('Desktop')))) {
    $b = New-Object Windows.Controls.Button; $b.Content = $pp[0]; $b.Tag = $pp[1]; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,6,0'; $b.ToolTip = $pp[1]
    $b.Add_Click({ param($s) $txtDup.Text = [string]$s.Tag; $btnDup.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }); [void]$wpDupPastas.Children.Add($b) }
# ganhos rápidos
$jobGanhos = {
    $r = @{}
    try { $h = Get-Item -LiteralPath "$env:SystemDrive\hiberfil.sys" -Force -EA Stop; $r.Hib = [double]$h.Length } catch { $r.Hib = 0 }
    $dl = Join-Path $env:USERPROFILE 'Downloads'; $lim = (Get-Date).AddDays(-30)
    $inst = @(Get-ChildItem -LiteralPath $dl -File -EA SilentlyContinue | Where-Object { $_.Extension -match '^\.(exe|msi|msix|iso)$' -and $_.LastWriteTime -lt $lim })
    $r.Inst = [double](($inst | Measure-Object Length -Sum).Sum); $r.InstN = $inst.Count; $r.InstLista = @($inst | ForEach-Object { $_.FullName })
    try { $sh = New-Object -ComObject Shell.Application; $rb = $sh.Namespace(10); $t = 0; foreach ($i in @($rb.Items())) { try { $t += [double]$i.Size } catch {} }; $r.Lix = $t } catch { $r.Lix = 0 }
    $xb = @(); foreach ($d in [IO.DriveInfo]::GetDrives()) { if ($d.IsReady) { $p = Join-Path $d.Name 'XboxGames'; if (Test-Path $p) { foreach ($g in @(Get-ChildItem -LiteralPath $p -Directory -EA SilentlyContinue | Where-Object { $_.Name -notmatch '^(GameSave|Shaders|\.)' })) { $xb += [pscustomobject]@{ N = $g.Name; B = [double][OdinNative.Files]::DirSize($g.FullName); P = $g.FullName } } } } }
    $r.Xbox = @($xb | Sort-Object B -Descending); $r.XboxB = [double](($xb | Measure-Object B -Sum).Sum)
    Send 'Ganhos' $r
}
$script:GanhosDados = $null
$Handlers['Ganhos'] = { param($v)
    $script:GanhosDados = $v; $ugGanhos.Children.Clear()
    $itens = @(
        @{ T = 'Hibernação'; B = $v.Hib; D = 'hiberfil.sys. Desliga a hibernação (o desligar normal continua igual).'; A = 'hib'; Bt = 'Desligar' },
        @{ T = 'Instaladores esquecidos'; B = $v.Inst; D = "$($v.InstN) instalador(es) em Downloads com mais de 30 dias."; A = 'inst'; Bt = 'Enviar para a Lixeira' },
        @{ T = 'Lixeira'; B = $v.Lix; D = 'Arquivos que você já apagou.'; A = 'lix'; Bt = 'Esvaziar' },
        @{ T = 'XboxGames'; B = $v.XboxB; D = $(if (@($v.Xbox).Count) { (@($v.Xbox | Select-Object -First 3 | ForEach-Object { "$($_.N) ($(Fmt $_.B))" }) -join ', ') } else { 'Nenhum jogo do Xbox instalado.' }); A = 'xbox'; Bt = 'Ver jogos' })
    $tot = 0
    foreach ($i in $itens) { if ($i.A -ne 'xbox') { $tot += [double]$i.B }
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#26262B'; $bd.CornerRadius = 10; $bd.Padding = '12,10'; $bd.Margin = '0,0,8,0'
        $sp = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $i.T; $a.Foreground = Brush '#9A9AA5'; $a.FontSize = 12
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $(if ($i.B) { Fmt $i.B } else { '0' }); $b.FontSize = 20; $b.FontWeight = 'SemiBold'
        $c = New-Object Windows.Controls.TextBlock; $c.Text = $i.D; $c.FontSize = 11.5; $c.TextWrapping = 'Wrap'; $c.Foreground = Brush '#9A9AA5'; $c.Height = 46
        $bt = New-Object Windows.Controls.Button; $bt.Content = $i.Bt; $bt.Style = $win.FindResource('Ghost'); $bt.Tag = $i.A; $bt.Margin = '0,6,0,0'; $bt.HorizontalAlignment = 'Left'; $bt.IsEnabled = [bool]$i.B
        $bt.Add_Click({ param($s) Invoke-Ganho ([string]$s.Tag) })
        foreach ($x in @($a, $b, $c, $bt)) { [void]$sp.Children.Add($x) }; $bd.Child = $sp; [void]$ugGanhos.Children.Add($bd) }
    $tGanhos.Text = if ($tot -gt 0) { "Dá para liberar $(Fmt $tot) agora, sem procurar." } else { 'Nada fácil de liberar agora.' }
}
function Invoke-Ganho([string]$a) {
    $v = $script:GanhosDados
    switch ($a) {
        'hib' { if (Confirm "Desligar a hibernação libera $(Fmt $v.Hib). A Inicialização rápida do Windows também desliga (o boot pode ficar alguns segundos mais lento, e as medições de boot voltam a funcionar)." -Titulo 'Desligar hibernação' -Botao 'Desligar') { & powercfg /h off; Add-Mudanca 'Arquivos' 'Hibernação' 'ligada' 'desligada' 'cmd' 'powercfg /h on'; Log 'Hibernação desligada.'; Start-Task 'Ganhos rápidos' $jobGanhos } }
        'inst' { if (Confirm "Enviar $($v.InstN) instalador(es) antigos de Downloads para a Lixeira ($(Fmt $v.Inst))?" -Titulo 'Instaladores esquecidos' -Botao 'Enviar') { foreach ($f in @($v.InstLista)) { try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($f, 'OnlyErrorDialogs', 'SendToRecycleBin') } catch {} }; Log 'Instaladores enviados para a Lixeira.'; Start-Task 'Ganhos rápidos' $jobGanhos } }
        'lix' { if (Confirm "Esvaziar a Lixeira ($(Fmt $v.Lix))? Não dá para desfazer." -Titulo 'Esvaziar Lixeira' -Botao 'Esvaziar' -Perigo) { try { Clear-RecycleBin -Force -EA Stop } catch {}; Log 'Lixeira esvaziada.'; Start-Task 'Ganhos rápidos' $jobGanhos } }
        'xbox' { $px = [string](@($v.Xbox)[0].P); $txtMapa.Text = [IO.Path]::GetDirectoryName($px); Set-ArqAba 'Mapa'; Run-Mapa }
    }
}
$btnGanhosAtualizar.Add_Click({ $tGanhos.Text = 'Procurando...'; Start-Task 'Ganhos rápidos' $jobGanhos })
$btnMapa.Add_Click({ Run-Mapa })
$btnMapaPasta.Add_Click({ if (Pick-Folder 'Pasta para analisar' $txtMapa) { Run-Mapa } })
$btnMapaUp.Add_Click({ $p = Split-Path $txtMapa.Text.TrimEnd('\'); if ($p) { if ($p -match '^[A-Za-z]:$') { $p += '\' }; $txtMapa.Text = $p; Run-Mapa } })
Update-MapaCaminho
$lvMapa.Add_MouseDoubleClick({ $i = $lvMapa.SelectedItem; if ($i -and $i.Pasta) { $txtMapa.Text = $i.Caminho; Run-Mapa } elseif ($i) { Start-Process explorer.exe "/select,`"$($i.Caminho)`"" } })

$txtDup.Text = $env:USERPROFILE
$btnDupPasta.Add_Click({ [void](Pick-Folder 'Pasta para procurar duplicados' $txtDup) })
$btnDup.Add_Click({
    $p = $txtDup.Text.Trim(); if (-not (Test-Path -LiteralPath $p)) { Log 'Pasta não encontrada.'; return }
    $min = [long]$cbDupMin.SelectedItem.Tag
    $tDup.Text = 'Procurando... (pode levar alguns minutos em pastas grandes)'
    Start-Task 'Procurar duplicados' {
        $groups = [OdinNative.Files]::Duplicates($Arg.Path, $Arg.Min)
        $rows = @(); $gi = 0; $waste = 0
        foreach ($g in $groups) {
            $gi++
            $g = @($g | Where-Object { $_ -notmatch '\\(Windows|Program Files|Program Files \(x86\)|ProgramData|AppData)\\' }); if ($g.Count -lt 2) { $gi--; continue }
            foreach ($f in $g) { $fi = New-Object IO.FileInfo $f; $rows += [pscustomobject]@{ Grupo = $gi; Fica = ''; Arquivo = $f; Tamanho = (Fmt $fi.Length); Modificado = $fi.LastWriteTime.ToString('dd/MM/yyyy HH:mm'); Data = $fi.LastWriteTime } }
            $waste += (New-Object IO.FileInfo $g[0]).Length * ($g.Count - 1)
        }
        Send 'Dup' @{ Rows = $rows; Groups = $gi; Waste = $waste }
    } @{ Path = $p; Min = $min }
})
$btnDupAuto.Add_Click({
    $lvDup.SelectedItems.Clear()
    $regra = $cbDupRegra.SelectedIndex
    foreach ($g in (@($lvDup.ItemsSource) | Group-Object Grupo)) {
        $ord = switch ($regra) { 1 { @($g.Group | Sort-Object Data -Descending) } 2 { @($g.Group | Sort-Object { ([IO.Path]::GetFileName($_.Arquivo)).Length }) } default { @($g.Group | Sort-Object Data) } }
        $ord[0].Fica = '✓ fica'; $ord | Select-Object -Skip 1 | ForEach-Object { $_.Fica = ''; [void]$lvDup.SelectedItems.Add($_) } }
    $lvDup.Items.Refresh()
    Log ("{0} cópia(s) marcada(s). Confira antes de apagar." -f $lvDup.SelectedItems.Count)
})
# >>> dup-apagar
# grupos em que não sobraria nenhum arquivo (conta só o que ainda existe no disco)
function Get-DupSemSobra($Todos, $Sel) { $ap = @{}; foreach ($x in @($Sel)) { $ap[$x.Arquivo] = 1 }; @(@($Todos) | Group-Object Grupo | Where-Object { @($_.Group | Where-Object { $ap[$_.Arquivo] }).Count -and -not @($_.Group | Where-Object { -not $ap[$_.Arquivo] -and (Test-Path -LiteralPath $_.Arquivo) }).Count }) }
# pendrive, cartão e pasta de rede não têm Lixeira: o Windows apaga de vez
function Test-SemLixeira([string]$Arq) { if ($Arq.StartsWith('\\')) { return $true }; try { "$((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Arq))).DriveType)" -ne 'Fixed' } catch { $true } }
# >>> dup-apagar-fim
$btnDupDel.Add_Click({
    $sel = @($lvDup.SelectedItems); if (-not $sel.Count) { Log 'Selecione os arquivos (ou use Marcar cópias).'; return }
    $av = @(); $ss = @(Get-DupSemSobra $lvDup.ItemsSource $sel); $sl = @($sel | Where-Object { Test-SemLixeira $_.Arquivo }).Count
    if ($ss.Count) { $av += "ATENÇÃO: em $($ss.Count) grupo(s) não vai sobrar nenhuma cópia, por exemplo:`n$((@($ss | Select-Object -First 3 | ForEach-Object { '• ' + (Split-Path $_.Group[0].Arquivo -Leaf) })) -join "`n")" }
    if ($sl) { $av += "ATENÇÃO: $sl arquivo(s) estão num pendrive ou na rede, que não têm Lixeira. Eles serão apagados de vez." }
    if ($av.Count) { if (-not (Confirm (("Apagar {0} arquivo(s)?" -f $sel.Count) + "`n`n" + ($av -join "`n`n")) -Titulo 'Duplicados' -Botao 'Apagar mesmo assim' -Perigo)) { return } }
    elseif (-not (Confirm ("Enviar {0} arquivo(s) para a Lixeira?" -f $sel.Count))) { return }
    $ok = 0
    foreach ($i in $sel) { try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($i.Arquivo, 'OnlyErrorDialogs', 'SendToRecycleBin'); $ok++ } catch { Log "  Erro: $($i.Arquivo)" } }
    Log $(if ($sl) { "$ok arquivo(s) apagados ($sl sem passar pela Lixeira)." } else { "$ok arquivo(s) enviados para a Lixeira." })
    $lvDup.ItemsSource = @(@($lvDup.ItemsSource) | Where-Object { Test-Path -LiteralPath $_.Arquivo })
})

# fim: Arquivos

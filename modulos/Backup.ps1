# ROdin - Backup e formatação.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= BACKUP E FORMATAÇÃO
$btnBkPasta.Add_Click({ if (Pick-Folder 'Escolha o pendrive ou a pasta do backup' $txtBk) { Update-BkTam; Test-BackupAntigo $txtBk.Text.Trim() } })
function Update-BkTam {
    $tBkTam.Text = 'Calculando o tamanho do backup...'
    Start-Task 'Tamanho do backup' {
        $t = @{}
        $pes = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), [Environment]::GetFolderPath('MyPictures'), [Environment]::GetFolderPath('MyVideos'), (Join-Path $env:USERPROFILE 'Downloads'))
        $t.Pessoal = [double](($pes | Where-Object { Test-Path $_ } | ForEach-Object { [OdinNative.Files]::DirSize($_) } | Measure-Object -Sum).Sum)
        $t.Saves = [double]((@((Join-Path $env:USERPROFILE 'Saved Games'), (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games')) | Where-Object { Test-Path $_ } | ForEach-Object { [OdinNative.Files]::DirSize($_) } | Measure-Object -Sum).Sum)
        $t.Drivers = 1.5GB
        $t.Livre = $null; try { if ($Arg) { $t.Livre = [double](New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Arg))).AvailableFreeSpace } } catch {}
        Send 'BkTam' $t
    } $txtBk.Text.Trim()
}
$Handlers['BkTam'] = { param($v)
    $tot = 0; $partes = @()
    if ($bkDrivers.IsChecked) { $tot += $v.Drivers; $partes += "drivers ≈ $(Fmt $v.Drivers)" }
    if ($bkPessoal.IsChecked) { $tot += $v.Pessoal; $partes += "arquivos pessoais $(Fmt $v.Pessoal)" }
    if ($bkSaves.IsChecked) { $tot += $v.Saves; $partes += "saves $(Fmt $v.Saves)" }
    $cabe = if ($null -ne $v.Livre) { if ($tot -lt $v.Livre) { "✓ Cabe: o destino tem $(Fmt $v.Livre) livres." } else { "✗ Não cabe: o destino tem só $(Fmt $v.Livre) livres. Desmarque algo ou use um disco maior." } } else { '' }
    $tBkTam.Text = "Tamanho estimado: $(Fmt $tot) ($($partes -join ' · ')). $cabe"
    $tBkTam.Foreground = if ($null -ne $v.Livre -and $tot -ge $v.Livre) { Brush '#FF99A4' } else { Brush '#B9B9C2' }
}
foreach ($cb in @($bkDrivers, $bkPessoal, $bkSaves)) { $cb.Add_Click({ if ($txtBk.Text.Trim()) { Update-BkTam } }) }
$btnRsPasta.Add_Click({ if (Pick-Folder 'Escolha a pasta ROdin-Backup-...' $txtRs) { Test-BackupAntigo $txtRs.Text.Trim() } })
# ---------------------------------------------------------------- Cofre do backup (1.2.23): Wi-Fi e chave do Windows cifrados com senha
# Arquivo segredos.rodin: AES-256-CBC, conferido com HMAC-SHA256, chaves derivadas da senha com PBKDF2-SHA256.
# As funções vão como texto para as tarefas em segundo plano.
$script:CofreFuncoes = {
# >>> cofre-backup
function Get-CofreChaves([string]$Senha, [byte[]]$Sal, [int]$Iter) {
    $k = New-Object Security.Cryptography.Rfc2898DeriveBytes $Senha, $Sal, $Iter, ([Security.Cryptography.HashAlgorithmName]::SHA256)
    try { $b = $k.GetBytes(64) } finally { $k.Dispose() }
    @{ Aes = [byte[]]$b[0..31]; Mac = [byte[]]$b[32..63] }
}
function Get-CofreMac([byte[]]$Chave, $c) {
    $h = New-Object Security.Cryptography.HMACSHA256 (, $Chave)
    try { [Convert]::ToBase64String($h.ComputeHash([Text.Encoding]::UTF8.GetBytes("rodin-cofre|$($c.v)|$($c.iter)|$($c.sal)|$($c.iv)|$($c.dados)"))) } finally { $h.Dispose() }
}
function Protect-Cofre($Itens, [string]$Senha, [string]$Arquivo) {
    $rng = New-Object Security.Cryptography.RNGCryptoServiceProvider; $sal = New-Object byte[] 16; $iv = New-Object byte[] 16; $rng.GetBytes($sal); $rng.GetBytes($iv); $rng.Dispose()
    $it = 600000; $k = Get-CofreChaves $Senha $sal $it
    $claro = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json @($Itens) -Compress -Depth 4))
    $a = [Security.Cryptography.Aes]::Create(); $a.KeySize = 256; $a.Mode = 'CBC'; $a.Padding = 'PKCS7'; $a.Key = $k.Aes; $a.IV = $iv
    try { $e = $a.CreateEncryptor(); $d = $e.TransformFinalBlock($claro, 0, $claro.Length) } finally { $a.Dispose(); [Array]::Clear($claro, 0, $claro.Length) }
    $c = [ordered]@{ tipo = 'ROdin: Wi-Fi e chave do Windows, cifrados com senha'; v = 1; kdf = 'PBKDF2-SHA256'; iter = $it; sal = [Convert]::ToBase64String($sal); iv = [Convert]::ToBase64String($iv); dados = [Convert]::ToBase64String($d); mac = '' }
    $c.mac = Get-CofreMac $k.Mac $c
    [IO.File]::WriteAllText($Arquivo, ($c | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
    # confere abrindo o que foi gravado
    $v = @(Unprotect-Cofre $Arquivo $Senha); if ($v.Count -ne @($Itens).Count) { throw 'o arquivo protegido não passou na conferência' }
    for ($i = 0; $i -lt $v.Count; $i++) { if ("$($v[$i].Conteudo)" -cne "$(@($Itens)[$i].Conteudo)") { throw 'o arquivo protegido não passou na conferência' } }
}
function Unprotect-Cofre([string]$Arquivo, [string]$Senha) {
    $c = [IO.File]::ReadAllText($Arquivo) | ConvertFrom-Json
    if ([int]$c.v -ne 1) { throw 'este arquivo foi feito por uma versão mais nova do ROdin' }
    if ([int]$c.iter -lt 100000 -or [int]$c.iter -gt 5000000) { throw 'o arquivo protegido está danificado' }
    $k = Get-CofreChaves $Senha ([Convert]::FromBase64String($c.sal)) ([int]$c.iter)
    if ((Get-CofreMac $k.Mac $c) -cne [string]$c.mac) { throw 'SENHA' }   # senha errada ou arquivo alterado
    $a = [Security.Cryptography.Aes]::Create(); $a.KeySize = 256; $a.Mode = 'CBC'; $a.Padding = 'PKCS7'; $a.Key = $k.Aes; $a.IV = [Convert]::FromBase64String($c.iv)
    try { $d = [Convert]::FromBase64String($c.dados); $e = $a.CreateDecryptor(); $b = $e.TransformFinalBlock($d, 0, $d.Length) } finally { $a.Dispose() }
    $r = ConvertFrom-Json ([Text.Encoding]::UTF8.GetString($b)); foreach ($x in $r) { $x }
}
function New-PastaRestrita {
    # pasta temporária no disco do Windows que só administradores e o sistema conseguem abrir (nem leitura para os outros)
    $ds = New-Object Security.AccessControl.DirectorySecurity; $ds.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') { $ds.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule (New-Object Security.Principal.SecurityIdentifier $sid), 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')) }
    $ds.SetOwner((New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'))
    $p = Join-Path $env:ProgramData ('ROdin-tmp-' + [guid]::NewGuid().ToString('N')); [void][IO.Directory]::CreateDirectory($p, $ds); $p
}
function Remove-Sigiloso([string]$Caminho) {
    # escreve por cima antes de apagar (em pendrive e SSD isso não garante que não dê para recuperar)
    $l = if (Test-Path -LiteralPath $Caminho -PathType Container) { @(Get-ChildItem -LiteralPath $Caminho -File -Recurse -Force -EA SilentlyContinue) } else { @(Get-Item -LiteralPath $Caminho -Force -EA SilentlyContinue) }
    foreach ($f in $l) { try { $fs = [IO.File]::OpenWrite($f.FullName); try { $z = New-Object byte[] $f.Length; $fs.Write($z, 0, $z.Length); $fs.Flush($true) } finally { $fs.Close() } } catch {} }
    Remove-Item -LiteralPath $Caminho -Recurse -Force -EA SilentlyContinue
    -not (Test-Path -LiteralPath $Caminho)
}
function Read-WifiSalvos([string]$Netsh) {
    $t = New-PastaRestrita
    try {
        & $Netsh wlan export profile key=clear "folder=$t" 2>&1 | Out-Null
        foreach ($f in @(Get-ChildItem -LiteralPath $t -Filter *.xml -File)) { @{ Tipo = 'wifi'; Nome = $f.Name; Conteudo = [IO.File]::ReadAllText($f.FullName) } }
    } finally { [void](Remove-Sigiloso $t) }
}
function Restore-Wifi($Itens, [string]$Netsh) {
    $t = New-PastaRestrita; $ok = 0; $er = 0; $n = 0
    try {
        foreach ($i in @($Itens | Where-Object { $_.Tipo -eq 'wifi' })) {
            $n++; $f = Join-Path $t "$n.xml"; [IO.File]::WriteAllText($f, [string]$i.Conteudo, (New-Object Text.UTF8Encoding $false))
            & $Netsh wlan add profile "filename=$f" user=all 2>&1 | Out-Null; if ($LASTEXITCODE -eq 0) { $ok++ } else { $er++ }
        }
    } finally { [void](Remove-Sigiloso $t) }
    @{ Ok = $ok; Erro = $er }
}
function Find-SegredosEmTexto([string]$Base) {
    # pastas de backup antigas com senhas de Wi-Fi ou a chave do Windows em texto
    if (-not $Base -or -not (Test-Path -LiteralPath $Base)) { return }
    foreach ($d in @($Base) + @(Get-ChildItem -LiteralPath $Base -Directory -Filter 'ROdin-Backup-*' -EA SilentlyContinue | ForEach-Object { $_.FullName })) {
        $x = @(Get-ChildItem -LiteralPath (Join-Path $d 'WiFi') -Filter *.xml -File -EA SilentlyContinue | Where-Object { Select-String -LiteralPath $_.FullName -Pattern '<protected>false</protected>' -SimpleMatch -Quiet })
        $ch = Join-Path $d 'chave-windows.txt'
        if ($x.Count -or ((Test-Path -LiteralPath $ch) -and (Select-String -LiteralPath $ch -Pattern '([A-Z0-9]{5}-){4}[A-Z0-9]{5}' -Quiet))) { $d }
    }
}
# >>> cofre-backup-fim
}
. $script:CofreFuncoes
$script:NetshExe = "$env:SystemRoot\System32\netsh.exe"
# Janela da senha. Modo 'criar' (pede duas vezes) ou 'abrir'. Devolve @{ Acao = 'ok' | 'sem' | ''; Senha }
function Ask-SenhaBackup([string]$Modo, [string]$Texto, [string]$Erro = '', [string]$TxtSem = '') {
    $criar = $Modo -eq 'criar'; $j = New-JanelaRodin 520 $(if ($criar) { 'Criar senha do backup' } else { 'Senha do backup' }) '' $null
    $novoT = { param($t, $cor, $fs) $x = New-Object Windows.Controls.TextBlock; $x.Text = $t; $x.TextWrapping = 'Wrap'; $x.Foreground = (Brush $cor); $x.FontSize = $fs; $x }
    $a = & $novoT $Texto '#C8C8D0' 14; $a.Margin = '0,0,0,14'; [void]$j.Corpo.Children.Add($a)
    $campos = @(); foreach ($r in $(if ($criar) { @('Senha (8 caracteres ou mais)', 'Repita a senha') } else { @('Senha') })) {
        $l = & $novoT $r '#9A9AA5' 12.5; $l.Margin = '0,0,0,4'; [void]$j.Corpo.Children.Add($l)
        $pb = New-Object Windows.Controls.PasswordBox; $pb.FontSize = 15; $pb.Padding = '10,8'; $pb.Margin = '0,0,0,10'; $pb.Background = Brush '#2C2C32'; $pb.Foreground = Brush '#FFFFFF'; $pb.CaretBrush = Brush '#FFFFFF'; $pb.BorderBrush = Brush '#4A4A52'; [void]$j.Corpo.Children.Add($pb); $campos += $pb }
    $er = & $novoT $Erro '#F5B83D' 13; $er.Visibility = $(if ($Erro) { 'Visible' } else { 'Collapsed' }); $er.Margin = '0,0,0,8'; [void]$j.Corpo.Children.Add($er)
    if ($criar) { $av = & $novoT 'Anote a senha. Se você esquecer, não há como abrir este arquivo, nem pelo ROdin. O resto do backup não depende dela.' '#9A9AA5' 12.5; [void]$j.Corpo.Children.Add($av) }
    $script:SenhaDlg = @{ Acao = ''; Senha = ''; Campos = $campos; Er = $er; Criar = $criar }
    $dp = New-Object Windows.Controls.DockPanel
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($sp, 'Right')
    $bn = New-BotaoRodin 'Cancelar' 'ghost'; $bn.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    $by = New-BotaoRodin $(if ($criar) { 'Proteger e continuar' } else { 'Abrir' }); $by.IsDefault = $true
    $by.Add_Click({ param($s)
        $c = $script:SenhaDlg.Campos; $p = $c[0].Password; $m = ''
        if (-not $p) { $m = 'Digite a senha.' } elseif ($script:SenhaDlg.Criar -and $p.Length -lt 8) { $m = 'Use pelo menos 8 caracteres.' } elseif ($script:SenhaDlg.Criar -and $p -cne $c[1].Password) { $m = 'As duas senhas estão diferentes.' }
        if ($m) { $script:SenhaDlg.Er.Text = $m; $script:SenhaDlg.Er.Visibility = 'Visible'; return }
        $script:SenhaDlg.Acao = 'ok'; $script:SenhaDlg.Senha = $p; [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($bn); [void]$sp.Children.Add($by); [void]$dp.Children.Add($sp)
    if ($TxtSem) { $bs = New-BotaoRodin $TxtSem 'ghost'; $bs.HorizontalAlignment = 'Left'; $bs.Margin = '0'; $bs.Add_Click({ param($s) $script:SenhaDlg.Acao = 'sem'; [Windows.Window]::GetWindow($s).Close() }); [void]$dp.Children.Add($bs) }
    $j.Rodape.Child = $dp; $j.W.Add_ContentRendered({ try { [void]$script:SenhaDlg.Campos[0].Focus() } catch {} })
    [void]$j.W.ShowDialog()
    $r = @{ Acao = $script:SenhaDlg.Acao; Senha = $script:SenhaDlg.Senha }; foreach ($c in $campos) { $c.Clear() }; $script:SenhaDlg = $null; $r
}
$jobCofreFazer = {
    . ([scriptblock]::Create($Arg.Fun)); $r = @{ Ok = $false; Msg = ''; N = 0; Dest = $Arg.Dest; Chave = $false; PedWifi = $Arg.Wifi; PedChave = $Arg.Chave }
    try {
        $it = @(); if ($Arg.Wifi) { $it += @(Read-WifiSalvos $Arg.Netsh); $r.N = $it.Count }
        if ($Arg.Chave) { $k = (Get-CimInstance SoftwareLicensingService -EA SilentlyContinue).OA3xOriginalProductKey; if ($k) { $it += @{ Tipo = 'chave'; Nome = 'chave-windows'; Conteudo = "$k" }; $r.Chave = $true } }
        if ($it.Count) { New-Item -ItemType Directory -Path $Arg.Dest -Force -EA Stop | Out-Null; Protect-Cofre $it $Arg.Senha (Join-Path $Arg.Dest 'segredos.rodin') }
        $r.Ok = $true
        Log "Backup: $($r.N) rede(s) Wi-Fi$(if ($r.Chave) { ' e a chave do Windows' }) no arquivo protegido$(if ($Arg.Chave -and -not $r.Chave) { '. Este PC não tem chave gravada na placa-mãe (a licença fica na sua conta Microsoft)' })."
    } catch { $r.Msg = $_.Exception.Message; Remove-Item -LiteralPath (Join-Path $Arg.Dest 'segredos.rodin') -Force -EA SilentlyContinue }
    Send 'CofreFeito' $r
}
$jobCofreAbrir = {
    . ([scriptblock]::Create($Arg.Fun)); $r = @{ Ok = $false; Senha = $false; Msg = ''; Src = $Arg.Src; Wifi = $null; Chave = '' }
    try { $it = @(Unprotect-Cofre (Join-Path $Arg.Src 'segredos.rodin') $Arg.Senha); $r.Wifi = Restore-Wifi $it $Arg.Netsh; $r.Chave = "$(($it | Where-Object { $_.Tipo -eq 'chave' } | Select-Object -First 1).Conteudo)"; $r.Ok = $true; Log "Wi-Fi: $($r.Wifi.Ok) rede(s) restaurada(s)$(if ($r.Wifi.Erro) { ", $($r.Wifi.Erro) com erro" })." }
    catch { if ($_.Exception.Message -eq 'SENHA') { $r.Senha = $true } else { $r.Msg = $_.Exception.Message } }
    Send 'CofreAberto' $r
}
# Backups antigos: cifra o que está em texto, confere e só então apaga os originais
$jobCofreAntigo = {
    . ([scriptblock]::Create($Arg.Fun)); $ok = 0; $falhas = @()
    foreach ($d in $Arg.Pastas) {
        try {
            $arq = Join-Path $d 'segredos.rodin'; if (Test-Path -LiteralPath $arq) { throw 'já existe um arquivo protegido nesta pasta' }
            $x = @(Get-ChildItem -LiteralPath (Join-Path $d 'WiFi') -Filter *.xml -File -EA SilentlyContinue); $ch = Join-Path $d 'chave-windows.txt'; $it = @()
            foreach ($f in $x) { $it += @{ Tipo = 'wifi'; Nome = $f.Name; Conteudo = [IO.File]::ReadAllText($f.FullName) } }
            if (Test-Path -LiteralPath $ch) { $t = [IO.File]::ReadAllText($ch); if ($t -match '([A-Z0-9]{5}-){4}[A-Z0-9]{5}') { $it += @{ Tipo = 'chave'; Nome = 'chave-windows'; Conteudo = $matches[0] } } }
            if ($it.Count) { Protect-Cofre $it $Arg.Senha $arq }
            $sobra = @(); foreach ($p in @($x | ForEach-Object { $_.FullName }) + @($ch)) { if ((Test-Path -LiteralPath $p) -and -not (Remove-Sigiloso $p)) { $sobra += $p } }
            $w = Join-Path $d 'WiFi'; if ((Test-Path -LiteralPath $w) -and -not (Get-ChildItem -LiteralPath $w -Force)) { Remove-Item -LiteralPath $w -Force -EA SilentlyContinue }
            if ($sobra.Count) { throw "protegi, mas não consegui apagar: $($sobra -join ', ')" }
            $ok++; Log "Backup antigo protegido: $d"
        } catch { $falhas += "$d`: $($_.Exception.Message)" }
    }
    Send 'CofreAntigo' @{ Ok = $ok; Falhas = $falhas }
}
$Handlers['CofreAntigo'] = { param($v)
    if (@($v.Falhas).Count) { Show-Aviso ("Não consegui proteger:`n`n" + (@($v.Falhas) -join "`n`n")) 'Backup antigo' }
    if ($v.Ok) { Show-Aviso "$($v.Ok) backup(s) protegido(s) com a senha. Os arquivos em texto foram apagados.`n`nEm pendrive e SSD, um programa de recuperação ainda pode achar arquivos apagados. Se o pendrive já saiu das suas mãos, troque a senha do Wi-Fi." 'Backup antigo' }
}
$script:CofrePerguntado = @{}
function Test-BackupAntigo([string]$Base) {
    $l = @(Find-SegredosEmTexto $Base | Where-Object { -not $script:CofrePerguntado[$_] }); if (-not $l.Count) { return }
    foreach ($d in $l) { $script:CofrePerguntado[$d] = $true }
    if (-not (Confirm "Achei $($l.Count) backup(s) com senhas de Wi-Fi ou a chave do Windows em texto, que qualquer pessoa com este disco consegue ler:`n`n$(@($l | Select-Object -First 5) -join "`n")`n`nQuer proteger com uma senha agora?" -Titulo 'Senhas sem proteção' -Botao 'Proteger')) { return }
    $q = Ask-SenhaBackup 'criar' 'O ROdin guarda as redes Wi-Fi e a chave do Windows num arquivo cifrado, confere e só depois apaga os arquivos em texto.'
    if ($q.Acao -eq 'ok') { Start-Task 'Proteger backups antigos' $jobCofreAntigo @{ Pastas = $l; Senha = $q.Senha; Fun = $script:CofreFuncoes.ToString() } }
}
$script:WlanDir = "$env:ProgramData\Microsoft\Wlansvc\Profiles\Interfaces"
$jobBkInfo = {
    $n = @(Get-ChildItem -Path (Join-Path $Arg '*\*.xml') -File -EA SilentlyContinue).Count
    $k = $false; try { $k = [bool](Get-CimInstance SoftwareLicensingService -EA Stop).OA3xOriginalProductKey } catch {}
    Send 'BkInfo' @{ Wifi = $n; Chave = $k }
}
$Handlers['ErrosMudos'] = { param($v) Add-ErrosMudos $v }
$Handlers['BkInfo'] = { param($v)
    $script:BkInfo = $v; $f = @()
    $bkWifi.IsEnabled = $v.Wifi -gt 0; $bkChave.IsEnabled = [bool]$v.Chave
    if ($v.Wifi) { $bkWifi.Content = "Redes Wi-Fi: $($v.Wifi) $(if ($v.Wifi -eq 1) { 'salva' } else { 'salvas' }) (com senha de proteção)" } else { $bkWifi.IsChecked = $false; $bkWifi.Content = 'Redes Wi-Fi: nenhuma salva neste PC'; $f += 'Este PC não tem redes Wi-Fi salvas (é normal em PC que usa cabo).' }
    if ($v.Chave) { $bkChave.Content = 'Chave do Windows (com senha de proteção)' } else { $bkChave.IsChecked = $false; $bkChave.Content = 'Chave do Windows: não está na placa-mãe'; $f += 'A chave do Windows não está gravada na placa-mãe. Antes de formatar, veja em Configurações > Sistema > Ativação se a licença está vinculada à sua conta Microsoft. Se não estiver, guarde a chave que você comprou.' }
    $tBkFalta.Text = $f -join "`n"; $tBkFalta.Visibility = $(if ($f.Count) { 'Visible' } else { 'Collapsed' })
}
function Show-BackupResumo([string]$dest) {
    $j = New-JanelaRodin 540 'Backup pronto' $dest $null
    foreach ($l in @($script:BkResumo)) { $x = New-Object Windows.Controls.TextBlock; $x.Text = "$(if ($l.Ok) { '✓' } else { '✗' })  $($l.T)"; $x.TextWrapping = 'Wrap'; $x.FontSize = 14; $x.Foreground = Brush $(if ($l.Ok) { '#86EFAC' } else { '#F5B83D' }); $x.Margin = '0,0,0,8'; [void]$j.Corpo.Children.Add($x) }
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
    $ba = New-BotaoRodin 'Abrir pasta' 'ghost'; $ba.Tag = $dest; $ba.Add_Click({ param($s) Start-Process explorer.exe "`"$($s.Tag)`"" })
    $bo = New-BotaoRodin 'OK'; $bo.IsDefault = $true; $bo.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($ba); [void]$sp.Children.Add($bo); $j.Rodape.Child = $sp; [void]$j.W.ShowDialog()
}
$btnBackupPC.Add_Click({
    $script:BkResumo = @()
    $base = $txtBk.Text.Trim(); if (-not $base -or -not (Test-Path $base)) { Log 'Escolha a pasta/pendrive do backup.'; return }
    $dest = Join-Path $base ("ROdin-Backup-{0}-{1:yyyyMMdd-HHmm}" -f $env:COMPUTERNAME, (Get-Date))
    if (-not @($bkDrivers, $bkWifi, $bkApps, $bkPessoal, $bkSaves, $bkFav, $bkChave, $bkRodin | Where-Object { $_.IsChecked }).Count) { Show-Aviso 'Marque pelo menos um item para guardar.' 'Backup'; return }
    if ($bkWifi.IsChecked -or $bkChave.IsChecked) {
        $oq = @($(if ($bkWifi.IsChecked) { 'as senhas do Wi-Fi' }), $(if ($bkChave.IsChecked) { 'a chave do Windows' })) | Where-Object { $_ }
        $q = Ask-SenhaBackup 'criar' "Esta senha protege $($oq -join ' e ') no backup. Você vai precisar dela para restaurar." '' 'Continuar sem eles'
        if (-not $q.Acao) { Log 'Backup cancelado.'; return }
        if ($q.Acao -eq 'ok') { $btnBackupPC.IsEnabled = $false; Start-Task 'Proteger Wi-Fi e chave do Windows' $jobCofreFazer @{ Wifi = [bool]$bkWifi.IsChecked; Chave = [bool]$bkChave.IsChecked; Dest = $dest; Senha = $q.Senha; Fun = $script:CofreFuncoes.ToString(); Netsh = $script:NetshExe }; return }
        Log 'Backup sem as redes Wi-Fi e sem a chave do Windows (você escolheu continuar sem senha).'; $script:BkResumo += @{ Ok = $false; T = "Ficou de fora, porque você escolheu continuar sem senha: $($oq -join ' e ')" }
    }
    Start-BackupResto $dest
})
$Handlers['CofreFeito'] = { param($v)
    $btnBackupPC.IsEnabled = $true
    if (-not $v.Ok -and -not (Confirm "Não consegui guardar o Wi-Fi e a chave do Windows: $($v.Msg)`n`nContinuar o backup sem eles?" -Titulo 'Backup' -Botao 'Continuar sem eles')) { return }
    if ($v.Ok) {
        if ($v.PedWifi) { $script:BkResumo += $(if ($v.N) { @{ Ok = $true; T = "$($v.N) rede(s) Wi-Fi, no arquivo protegido segredos.rodin" } } else { @{ Ok = $false; T = 'Wi-Fi: nenhuma rede salva neste PC' } }) }
        if ($v.PedChave) { $script:BkResumo += $(if ($v.Chave) { @{ Ok = $true; T = 'Chave do Windows, no arquivo protegido segredos.rodin' } } else { @{ Ok = $false; T = 'Chave do Windows: não está gravada na placa-mãe' } }) }
    } else { $script:BkResumo += @{ Ok = $false; T = "Wi-Fi e chave do Windows não foram salvos: $($v.Msg)" } }
    Start-BackupResto $v.Dest
}
# >>> backup-formatar
# texto entre aspas simples para o PowerShell, com qualquer nome de pasta (d'Ávila)
function Format-PsTexto([string]$t) { "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($t) + "'" }
# Começo da janela do backup: cada etapa anota o que falhou
$script:BkInicio = @'
$falhas = New-Object Collections.ArrayList
function Falhou($t) { [void]$falhas.Add($t); Write-Host "   !! $t" -ForegroundColor Red }
function Etapa($n, [scriptblock]$b) { Write-Host ">> $n..." -ForegroundColor Cyan; try { & $b } catch { Falhou "${n}: $($_.Exception.Message)" } }
function Copiar($n, $de, $para, $filtro = @('/E')) {
    if (-not $de -or -not (Test-Path -LiteralPath $de)) { Write-Host '   Esta pasta não existe neste PC.' -ForegroundColor Yellow; return }
    $o = @(& robocopy.exe $de $para @filtro /R:1 /W:1 /XJ /NFL /NDL /NP); $c = $LASTEXITCODE
    $o | Select-Object -Last 12
    if ($c -ge 8) { $o | Where-Object { $_ -match '\(0x[0-9A-F]{8}\)' } | Select-Object -First 10 | ForEach-Object { Write-Host "   $_" -ForegroundColor Yellow }; Falhou "${n}: nem tudo foi copiado (robocopy $c)" }
}
try { New-Item -ItemType Directory -Path $D -Force -EA Stop | Out-Null; if (-not (Test-Path -LiteralPath $D -PathType Container)) { throw 'não foi criada.' } } catch { Falhou "Pasta do backup: $($_.Exception.Message)" }
'@
# Fim da janela: só diz "salvo" quando nenhuma etapa falhou
$script:BkFim = @'
Write-Host ''
if ($falhas.Count) {
    Write-Host "BACKUP INCOMPLETO: $($falhas.Count) parte(s) falharam. Não formate o PC ainda." -ForegroundColor Red
    foreach ($f in $falhas) { Write-Host " - $f" -ForegroundColor Red }
    Write-Host "O que deu certo está em: $D" -ForegroundColor Yellow
} else { Write-Host "Backup salvo em: $D" -ForegroundColor Green }
if (Test-Path -LiteralPath $D) { Start-Process explorer.exe "`"$D`"" }
'@
function New-ScriptBackup([string]$Dest, [string[]]$Etapas) { (@("`$D = $(Format-PsTexto $Dest)", $script:BkInicio) + @($Etapas) + @($script:BkFim)) -join "`n" }
# >>> backup-formatar-fim
function Start-BackupResto([string]$dest) {
    $resto = @($bkDrivers, $bkApps, $bkPessoal, $bkSaves, $bkFav, $bkRodin | Where-Object { $_.IsChecked }).Count
    if (-not $resto) {   # só Wi-Fi e chave: não precisa da janela preta, e sem nada salvo não cria pasta
        if (Test-Path -LiteralPath (Join-Path $dest 'segredos.rodin')) { Show-BackupResumo $dest }
        else { Show-Aviso ("Nenhuma pasta foi criada, porque não havia nada para guardar:`n`n" + (@($script:BkResumo | ForEach-Object { "• $($_.T)" }) -join "`n")) 'Backup' }
        return
    }
    $c = New-Object System.Collections.ArrayList
    if ($bkDrivers.IsChecked) { [void]$c.Add("Etapa 'Drivers' { `$n = @(Export-WindowsDriver -Online -Destination `"`$D\Drivers`" -EA Stop).Count; Write-Host `"   `$n drivers salvos`" }") }
    if ($bkApps.IsChecked) {
        [void]$c.Add("Etapa 'Lista de programas' { winget export -o `"`$D\programas-winget.json`" --accept-source-agreements | Out-Null; if (-not (Test-Path -LiteralPath `"`$D\programas-winget.json`")) { throw 'o winget não gerou a lista.' } }")
        [void]$c.Add("Etapa 'Programas instalados' { Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -EA SilentlyContinue | Where-Object DisplayName | Sort-Object DisplayName -Unique | Select-Object DisplayName, DisplayVersion, Publisher | Format-Table -AutoSize | Out-File -LiteralPath `"`$D\programas-instalados.txt`" -Width 300 -EA Stop }")
    }
    $copiar = { param($n, $de, $sub) $q = Format-PsTexto $n; [void]$c.Add("Etapa $q { Copiar $q $(Format-PsTexto $de) `"`$D\$sub`" }") }
    if ($bkPessoal.IsChecked) {
        $pastas = [ordered]@{ 'Area de Trabalho' = [Environment]::GetFolderPath('Desktop'); 'Documentos' = [Environment]::GetFolderPath('MyDocuments'); 'Imagens' = [Environment]::GetFolderPath('MyPictures'); 'Videos' = [Environment]::GetFolderPath('MyVideos'); 'Downloads' = (Join-Path $env:USERPROFILE 'Downloads') }
        foreach ($k in $pastas.Keys) { & $copiar $k $pastas[$k] "Pessoal\$k" }
    }
    if ($bkSaves.IsChecked) { foreach ($sv in @(@('Saved Games', (Join-Path $env:USERPROFILE 'Saved Games')), @('My Games', (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games')))) { if (Test-Path -LiteralPath $sv[1]) { & $copiar "Saves: $($sv[0])" $sv[1] "Saves\$($sv[0])" } } }
    if ($bkFav.IsChecked) { foreach ($bf in @(@('Chrome', "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Bookmarks"), @('Edge', "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Bookmarks"))) { if (Test-Path -LiteralPath $bf[1]) { [void]$c.Add("Etapa 'Favoritos do $($bf[0])' { New-Item -ItemType Directory -Path `"`$D\Favoritos\$($bf[0])`" -Force -EA Stop | Out-Null; Copy-Item -LiteralPath $(Format-PsTexto $bf[1]) -Destination `"`$D\Favoritos\$($bf[0])\Bookmarks`" -Force -EA Stop }") } } }
    if ($bkRodin.IsChecked) { [void]$c.Add("Etapa 'Configurações do ROdin' { Copiar 'Configurações do ROdin' $(Format-PsTexto $DataDir) `"`$D\ROdin`" @('*.json', '*.rodintheme', '*.odintheme') | Out-Null }") }
    foreach ($l in @($script:BkResumo)) { if ($l) { [void]$c.Add("Write-Host $(Format-PsTexto "$(if ($l.Ok) { 'OK ' } else { '!! ' }) $($l.T)") -ForegroundColor $(if ($l.Ok) { 'Green' } else { 'Yellow' })") } }
    Start-Console 'ROdin - Backup para formatar' (New-ScriptBackup $dest $c) 'Pressione Enter para fechar.'
}
function Test-RestoBackup([string]$src) { [bool](@('WiFi', 'Drivers', 'programas-winget.json', 'programas-instalados.txt', 'Saves', 'Favoritos', 'ROdin', 'chave-windows.txt', 'Pessoal') | Where-Object { Test-Path -LiteralPath (Join-Path $src $_) } | Select-Object -First 1) }
$btnRestaurarPC.Add_Click({
    $src = $txtRs.Text.Trim(); if (-not $src -or -not (Test-Path $src)) { Log 'Escolha a pasta do backup.'; return }
    if (-not (Test-RestoBackup $src) -and -not (Test-Path -LiteralPath (Join-Path $src 'segredos.rodin'))) { Show-Aviso "Não achei nada para restaurar nesta pasta:`n$src`n`nEscolha a pasta ROdin-Backup-... que tem o backup dentro." 'Restaurar'; return }
    if (-not (Confirm "Restaurar Wi-Fi, drivers e programas a partir de:`n$src ?")) { return }
    if (Test-Path -LiteralPath (Join-Path $src 'segredos.rodin')) { Start-CofreAbrir $src ''; return }
    Start-RestauraResto $src
})
function Start-CofreAbrir([string]$src, [string]$erro) {
    $q = Ask-SenhaBackup 'abrir' 'Digite a senha criada neste backup para restaurar as redes Wi-Fi e ver a chave do Windows.' $erro 'Restaurar sem eles'
    if ($q.Acao -eq 'ok') { $btnRestaurarPC.IsEnabled = $false; Start-Task 'Restaurar redes Wi-Fi' $jobCofreAbrir @{ Src = $src; Senha = $q.Senha; Fun = $script:CofreFuncoes.ToString(); Netsh = $script:NetshExe } }
    elseif ($q.Acao -eq 'sem') { Start-RestauraResto $src } else { Log 'Restauração cancelada.' }
}
$Handlers['CofreAberto'] = { param($v)
    $btnRestaurarPC.IsEnabled = $true
    if ($v.Senha) { Start-CofreAbrir $v.Src 'Senha errada (ou o arquivo foi alterado). Tente de novo.'; return }
    if (-not $v.Ok) { if (-not (Confirm "Não consegui restaurar o Wi-Fi: $($v.Msg)`n`nContinuar com drivers e programas?" -Titulo 'Restaurar' -Botao 'Continuar')) { return } }
    else { Show-Aviso ("$($v.Wifi.Ok) rede(s) Wi-Fi restaurada(s)$(if ($v.Wifi.Erro) { " e $($v.Wifi.Erro) com erro" })." + $(if ($v.Chave) { "`n`nChave do Windows: $($v.Chave)`nEla fica gravada na placa-mãe, e o Windows costuma ativar sozinho." }) + $(if (Test-RestoBackup $v.Src) { "`n`nAgora o ROdin restaura o resto numa janela à parte." })) 'Restaurar' }
    Start-RestauraResto $v.Src
}
function Start-RestauraResto([string]$src) {
    if (-not (Test-RestoBackup $src)) { return }
    $cmd = @'
if (Test-Path '__S__\WiFi') { Write-Host '>> Redes Wi-Fi...' -ForegroundColor Cyan; Get-ChildItem '__S__\WiFi' -Filter *.xml | ForEach-Object { Start-Process netsh -ArgumentList ('wlan add profile filename="' + $_.FullName + '" user=all') -Wait -NoNewWindow } }
if (Test-Path '__S__\Drivers') { Write-Host '>> Drivers...' -ForegroundColor Cyan; pnputil /add-driver '__S__\Drivers\*.inf' /subdirs /install }
if (Test-Path '__S__\programas-winget.json') { Write-Host '>> Programas (winget)...' -ForegroundColor Cyan; winget import -i '__S__\programas-winget.json' --accept-package-agreements --accept-source-agreements --ignore-unavailable }
if (Test-Path '__S__\programas-instalados.txt') { Write-Host ''; Write-Host 'Programas fora do winget: veja a lista em programas-instalados.txt' -ForegroundColor Yellow }
if (Test-Path '__S__\Saves\Saved Games') { Write-Host '>> Saves de jogos...' -ForegroundColor Cyan; robocopy '__S__\Saves\Saved Games' "$env:USERPROFILE\Saved Games" /E /R:1 /W:1 /NFL /NDL /NP | Out-Null }
if (Test-Path '__S__\Saves\My Games') { robocopy '__S__\Saves\My Games' ([Environment]::GetFolderPath('MyDocuments') + '\My Games') /E /R:1 /W:1 /NFL /NDL /NP | Out-Null }
if (Test-Path '__S__\Favoritos\Chrome\Bookmarks') { $p = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default"; if (Test-Path $p) { Write-Host '>> Favoritos do Chrome (feche o Chrome antes)...' -ForegroundColor Cyan; Copy-Item '__S__\Favoritos\Chrome\Bookmarks' "$p\Bookmarks" -Force } }
if (Test-Path '__S__\Favoritos\Edge\Bookmarks') { $p = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default"; if (Test-Path $p) { Write-Host '>> Favoritos do Edge (feche o Edge antes)...' -ForegroundColor Cyan; Copy-Item '__S__\Favoritos\Edge\Bookmarks' "$p\Bookmarks" -Force } }
if (Test-Path '__S__\ROdin') { Write-Host '>> Configurações do ROdin...' -ForegroundColor Cyan; robocopy '__S__\ROdin' '__DATA__' /R:1 /W:1 /NFL /NDL /NP | Out-Null }
if (Test-Path '__S__\chave-windows.txt') { Write-Host ''; Get-Content '__S__\chave-windows.txt' }
if (Test-Path '__S__\Pessoal') { Write-Host 'Seus arquivos pessoais estão em __S__\Pessoal' -ForegroundColor Yellow }
'@
    Start-Console 'ROdin - Restaurar após formatar' (($cmd -split "`r?`n" | Where-Object { $_ }) -join '; ').Replace('__S__', [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($src)).Replace('__DATA__', [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($DataDir))
}

# fim: Backup

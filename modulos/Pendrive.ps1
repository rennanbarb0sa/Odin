# ROdin - Pendrive ROdin.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= PENDRIVE ROdin
$script:PenMotores = [ordered]@{}; foreach ($k0 in 'ffmpeg', 'ytdlp', 'aria2', 'adb') { $script:PenMotores[$k0] = $script:MotoresOficiais[$k0] }
$script:JobPenMotores = {
    . ([scriptblock]::Create($Arg.Fun))
    foreach ($k in $Arg.Keys) {
        $m = $Arg.Lista[$k]; Send 'PenProg' @{ T = "Baixando e conferindo $($m.Nome)..." }
        try { [void](Install-MotorOficial $m $Arg.Dir -Pendrive); Log "$($m.Nome) conferido e salvo no pendrive." } catch { Log "Não coloquei $($m.Nome) no pendrive: $($_.Exception.Message)" }
    }
    Send 'PenMotoresOk' $Arg.Volta
}
$script:JobPenCriar = {
    $raiz = $Arg.Raiz; $dst = Join-Path $raiz 'ROdin'
    Send 'PenProg' @{ P = 10; T = 'Copiando o ROdin para o pendrive...' }
    New-Item -ItemType Directory -Force -Path $dst, (Join-Path $raiz 'dados'), (Join-Path $raiz 'motores') | Out-Null
    & robocopy.exe $Arg.Origem $dst /E /XD .git dados motores /XF '*.log' /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if (-not (Test-Path (Join-Path $dst 'Odin.ps1'))) { Send 'PenCriado' @{ Ok = $false; Msg = 'A cópia falhou. Confira se o pendrive tem espaço e não está protegido contra gravação.' }; return }
    Set-Content -LiteralPath (Join-Path $dst 'portatil.flag') -Value 'ROdin portátil' -Encoding UTF8
    [IO.File]::WriteAllBytes((Join-Path $dst 'rodin.ico'), [Convert]::FromBase64String($Arg.Ico))
    Send 'PenProg' @{ P = 40; T = 'Criando o atalho e o ícone do pendrive...' }
    $inf = Join-Path $raiz 'autorun.inf'
    if (Test-Path $inf) { attrib -h -s -r $inf 2>&1 | Out-Null }
    Set-Content -LiteralPath $inf -Value "[autorun]`r`nicon=ROdin\rodin.ico`r`nlabel=ROdin" -Encoding ASCII
    $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut((Join-Path $raiz 'ROdin.lnk'))
    $l.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $l.Arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "ROdin\Odin.ps1"'
    $l.WorkingDirectory = ''; $l.IconLocation = (Join-Path $dst 'rodin.ico') + ',0'; $l.Description = 'Abrir o ROdin'; $l.Save()
    Set-Content -LiteralPath (Join-Path $raiz 'Iniciar ROdin.bat') -Value "@echo off`r`nstart `"`" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"%~dp0ROdin\Odin.ps1`"" -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $raiz 'LEIA-ME.txt') -Encoding UTF8 -Value @"
ROdin portátil
==============
Para abrir: dois cliques em "ROdin" (ou em "Iniciar ROdin.bat", se o atalho não funcionar).
O ROdin pede permissão de administrador ao abrir.

Pastas:
  ROdin    - o programa
  motores  - programas gratuitos em versão portátil (FFmpeg, yt-dlp, aria2, ADB)
  dados    - configurações e o histórico de cada PC atendido

O Windows não abre programas sozinho quando um pendrive é conectado (proteção contra vírus).
"@
    if ($Arg.Cfg -and (Test-Path $Arg.Cfg)) { Copy-Item -LiteralPath $Arg.Cfg -Destination (Join-Path $raiz 'dados\config.json') -Force }
    if ($Arg.Nome) { try { Set-Volume -DriveLetter $raiz.Substring(0, 1) -NewFileSystemLabel 'ROdin' -EA Stop } catch { try { & label.exe "$($raiz.Substring(0, 2))" ROdin 2>&1 | Out-Null } catch {} } }
    Send 'PenCriado' @{ Ok = $true; Raiz = $raiz; Motores = $Arg.Motores }
}
function Get-PenDrives {
    @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2' -EA SilentlyContinue | ForEach-Object {
        @{ Letra = $_.DeviceID; Nome = ('{0} {1} · {2} livres de {3}' -f $_.DeviceID, $(if ($_.VolumeName) { $_.VolumeName } else { 'Pendrive' }), (Fmt $_.FreeSpace), (Fmt $_.Size)); Livre = [double]$_.FreeSpace } })
}
$btnPenEjetar.Add_Click({
    $i = $cbPenDrive.SelectedIndex; if ($i -lt 0) { Log 'Nenhum pendrive selecionado.'; return }; $d = $script:PenLista[$i]
    try { (New-Object -ComObject Shell.Application).Namespace(17).ParseName("$($d.Letra)\").InvokeVerb('Eject'); Start-Sleep -Milliseconds 900; Log "Pendrive $($d.Letra) ejetado. Pode remover."; Update-PenLista } catch { Log "Não consegui ejetar: feche os arquivos abertos no pendrive e tente de novo." } })
function Update-PenLista {
    $script:PenLista = @(Get-PenDrives); $cbPenDrive.Items.Clear()
    foreach ($d in $script:PenLista) { [void]$cbPenDrive.Items.Add($d.Nome) }
    if ($cbPenDrive.Items.Count) { $cbPenDrive.SelectedIndex = 0; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = ''
        $d = $script:PenLista[0]; $ps = Join-Path "$($d.Letra)\" 'ROdin\Odin.ps1'
        if (Test-Path $ps) { $vp = ''; try { $l = Select-String -LiteralPath $ps -Pattern "^\`$OdinVersion = '([^']+)'" -List -EA Stop; if ($l) { $vp = $l.Matches[0].Groups[1].Value } } catch {}
            if ($vp -and (Test-Newer $OdinVersion $vp)) { $tPenStatus.Text = "Este pendrive tem o ROdin $vp (desatualizado; o seu é $OdinVersion). Clique em Criar pendrive para atualizar."; $btnPenCriar.Content = 'Atualizar o pendrive' }
            elseif ($vp) { $tPenStatus.Text = "Este pendrive já tem o ROdin $vp (em dia)."; $btnPenCriar.Content = 'Criar pendrive' } } }
    else { $btnPenCriar.IsEnabled = $false; $tPenStatus.Text = 'Nenhum pendrive encontrado. Conecte um e clique em Atualizar.' }
}
function Get-PenMotorPath([string]$k) {
    $m = $script:PenMotores[$k]; if (-not $script:PendRaiz) { return $null }
    $p = Join-Path $script:PendRaiz "motores\$($m.Pasta)\$($m.Exe)"; if (Test-Path $p) { $p } else { $null }
}
function Update-PenPort {
    $tPenSelo.Text = "Modo portátil · $($script:PendRaiz.TrimEnd('\'))"; $tPenSelo.FontFamily = $win.FontFamily
    try {
        $cs = Get-CimInstance Win32_ComputerSystem; $os = Get-CimInstance Win32_OperatingSystem
        $fab = ("$($cs.Manufacturer)" -replace '(?i)\s*(Inc\.?|Corporation|Corp\.?|Co\.,? Ltd\.?)$', '').Trim(); if ($fab -match '(?i)Hewlett-Packard') { $fab = 'HP' }
        $mod = "$($cs.Model)".Trim(); $nome = if ($mod -like "$fab*") { $mod } else { "$fab $mod" }
        $tPenPc.Text = "$nome · $env:COMPUTERNAME"
        $disco = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'")
        $tPenPcSub.Text = ('{0} · {1:N0} GB de RAM · disco {2} ({3} livres) · {4}' -f (($os.Caption -replace '^Microsoft\s+', '').Trim()), ($cs.TotalPhysicalMemory / 1GB), $env:SystemDrive, (Fmt $disco.FreeSpace), $(if ($script:PenPrimeira) { 'primeira vez neste PC' } else { 'já atendido antes' }))
        $note = $cs.PCSystemType -eq 2; $tPenPcIcone.Text = [string][char]$(if ($note) { 0xE7F8 } else { 0xE770 })
    } catch { $tPenPc.Text = $env:COMPUTERNAME }
    # motores
    $spPenMotores.Children.Clear(); $uso = 0
    try { $uso = (Get-ChildItem -LiteralPath (Join-Path $script:PendRaiz 'motores') -Recurse -File -EA SilentlyContinue | Measure-Object Length -Sum).Sum } catch {}
    $tPenMotUso.Text = "$(Fmt ([double]$uso)) usados"
    $script:PenFaltam = @()
    foreach ($k in $script:PenMotores.Keys) {
        $m = $script:PenMotores[$k]; $ok = [bool](Get-PenMotorPath $k); if (-not $ok) { $script:PenFaltam += $k }
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,6'
        $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 8; $ch.Padding = '8,2'; $ch.VerticalAlignment = 'Center'
        $ch.Background = if ($ok) { Get-Tinta '#6CCB5F' 0x26 } else { Get-Tinta '#F5B83D' 0x26 }
        $ct = New-Object Windows.Controls.TextBlock; $ct.FontSize = 11; $ct.FontWeight = 'SemiBold'; $ct.Text = $(if ($ok) { 'no pendrive' } else { 'falta' }); $ct.Foreground = if ($ok) { Brush '#6CCB5F' } else { Brush '#FCE100' }; $ch.Child = $ct
        [Windows.Controls.DockPanel]::SetDock($ch, 'Right'); [void]$dp.Children.Add($ch)
        $sp = New-Object Windows.Controls.StackPanel
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $m.Nome; $t1.FontWeight = 'SemiBold'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $m.Para; $t2.FontSize = 12; $t2.Foreground = Brush '#9A9AA5'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$dp.Children.Add($sp); [void]$spPenMotores.Children.Add($dp)
    }
    $btnPenBaixar.Visibility = if ($script:PenFaltam.Count) { 'Visible' } else { 'Collapsed' }
    # PCs atendidos
    $spPenPCs.Children.Clear()
    $pcs = @(Get-ChildItem -LiteralPath (Join-Path $script:PendRaiz 'dados\PCs') -Directory -EA SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 8)
    foreach ($p in $pcs) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,6'
        $bt = New-Object Windows.Controls.Button; $bt.Content = 'Abrir'; $bt.Style = $win.FindResource('Ghost'); $bt.Margin = '0'; $bt.Tag = $p.FullName
        $bt.Add_Click({ param($s) Start-Process explorer.exe "`"$($s.Tag)`"" }); [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$dp.Children.Add($bt)
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $p.Name + $(if ($p.Name -eq $env:COMPUTERNAME) { '  (este)' } else { '' }); $t1.FontWeight = 'SemiBold'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = 'último uso: ' + $p.LastWriteTime.ToString('dd/MM/yyyy HH:mm'); $t2.FontSize = 12; $t2.Foreground = Brush '#9A9AA5'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$dp.Children.Add($sp); [void]$spPenPCs.Children.Add($dp)
    }
    # vigia
    $tem = [bool](Get-ScheduledTask -TaskName 'ROdin - vigia do pendrive' -EA SilentlyContinue)
    $script:PenVigiaMudando = $true; $chkPenVigia.IsChecked = $tem; $script:PenVigiaMudando = $false
    $tPenVigia.Text = if ($tem) { 'Ligado neste PC. O ROdin abre sozinho quando este pendrive é conectado, e o Windows pede a sua permissão.' } else { 'Reconhece o pendrive pelo número de série. Dá para desligar a qualquer hora.' }
}
function Update-Pendrive {
    if ($script:Portatil) {
        $spPenCriar.Visibility = 'Collapsed'; $spPenPort.Visibility = 'Visible'; $bdPenSelo.Visibility = 'Visible'
        $tPenTitulo.Text = 'ROdin'; $tPenSub.Text = "versão $OdinVersion · rodando do pendrive"
        Update-PenPort
    } else {
        $spPenCriar.Visibility = 'Visible'; $spPenPort.Visibility = 'Collapsed'; $bdPenSelo.Visibility = 'Collapsed'
        $tPenTitulo.Text = 'Pendrive ROdin'; $tPenSub.Text = 'Leve o ROdin num pendrive para usar em qualquer computador.'
        Update-PenLista
    }
}
# >>> vigia-pen
# O vigia roda SEM administrador e só abre o ROdin do pendrive: quem dá a permissão é a pessoa, no aviso do Windows.
# Até a 1.2.53 ele rodava como administrador e abria o que estivesse no pendrive (que não tem permissões de arquivo), sem perguntar.
$script:VigiaNome = 'ROdin - vigia do pendrive'
function Get-VigiaTexto([string]$Ser) {
    if ($Ser -notmatch '^[0-9A-F]{8}$') { throw 'número de série do pendrive inválido' }
    @'
# ROdin - abre o ROdin quando o pendrive de série __SER__ é conectado
$serie = '__SER__'; $ult = [datetime]::MinValue
Register-WmiEvent -Class Win32_VolumeChangeEvent -SourceIdentifier rodinPen | Out-Null
while ($true) {
    $e = Wait-Event -SourceIdentifier rodinPen; Remove-Event -EventIdentifier $e.EventIdentifier
    try {
        if ($e.SourceEventArgs.NewEvent.EventType -ne 2) { continue }
        Start-Sleep -Seconds 2
        $d = $e.SourceEventArgs.NewEvent.DriveName
        $v = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$d'"
        if (-not $v -or "$($v.VolumeSerialNumber)".PadLeft(8, '0') -ne $serie) { continue }
        $ps1 = Join-Path "$d\" 'ROdin\Odin.ps1'
        if (-not (Test-Path -LiteralPath $ps1)) { continue }
        $m = $null; $ja = $false; try { $ja = [Threading.Mutex]::TryOpenExisting('Local\ROdinPrincipal', [ref]$m) } catch [UnauthorizedAccessException] { $ja = $true } catch {}
        if ($m) { $m.Dispose() }
        if ($ja -or ((Get-Date) - $ult).TotalSeconds -lt 20) { continue }
        $ult = Get-Date
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ps1`""
    } catch {}
}
'@.Replace('__SER__', $Ser)
}
# >>> vigia-pen-fim
function Remove-VigiaPen {
    try { Stop-ScheduledTask -TaskName $script:VigiaNome -EA SilentlyContinue; Unregister-ScheduledTask -TaskName $script:VigiaNome -Confirm:$false -EA Stop } catch {}
    foreach ($p in (Join-Path $env:ProgramData 'Odin\vigia.ps1'), (Join-Path $env:ProgramData 'ROdin\vigia.ps1')) {
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -EA SilentlyContinue | Where-Object { $_.CommandLine -like "*$p*" } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -EA SilentlyContinue }
        Remove-Item -LiteralPath $p -Force -EA SilentlyContinue
    }
    $velha = Join-Path $env:ProgramData 'ROdin'; if ((Test-Path -LiteralPath $velha) -and -not (Get-ChildItem -LiteralPath $velha -Force -EA SilentlyContinue)) { Remove-Item -LiteralPath $velha -Force -EA SilentlyContinue }
}
function Register-VigiaPen([string]$Ser, [string]$Conta) {
    $txt = Get-VigiaTexto $Ser; $dir = Join-Path $env:ProgramData 'Odin'; $ps1 = Join-Path $dir 'vigia.ps1'
    if (-not (Protect-PastaDados $dir)) { throw 'não consegui proteger a pasta do vigia.' }
    Remove-VigiaPen
    Set-Content -LiteralPath $ps1 -Encoding UTF8 -Value $txt -EA Stop
    $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ps1`""
    $pri = New-ScheduledTaskPrincipal -UserId $Conta -LogonType Interactive -RunLevel Limited
    $set = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskName $script:VigiaNome -Action $act -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $Conta) -Principal $pri -Settings $set -Force -EA Stop | Out-Null
    Start-ScheduledTask -TaskName $script:VigiaNome
}
function Set-PenVigia([bool]$on) {
    if (-not $on) { Remove-VigiaPen; Log 'Vigia do pendrive desligado neste PC.'; Update-PenPort; return }
    if (-not (Confirm "Ligar o vigia neste computador?`n`nToda vez que este pendrive for conectado, o ROdin vai abrir sozinho, e o Windows vai pedir a sua permissão. Só permita se foi você que conectou o pendrive.")) { $script:PenVigiaMudando = $true; $chkPenVigia.IsChecked = $false; $script:PenVigiaMudando = $false; return }
    try {
        $letra = $script:PendRaiz.Substring(0, 2)
        $ser = '{0:X8}' -f [uint32](Get-CimInstance Win32_Volume -Filter "DriveLetter='$letra'").SerialNumber
        Register-VigiaPen $ser "$env:USERDOMAIN\$env:USERNAME"
        Log "Vigia ligado: este PC abre o ROdin quando o pendrive $ser for conectado."
    } catch { Log "Não consegui ligar o vigia: $($_.Exception.Message)" }
    Update-PenPort
}
# Vigia antigo (rodava como administrador): troca sozinho pelo novo
$jobVigiaVelho = {
    $t = Get-ScheduledTask -TaskName 'ROdin - vigia do pendrive' -EA SilentlyContinue
    if (-not $t -or "$($t.Principal.RunLevel)" -ne 'Highest') { return }
    $s = ''; try { $s = [regex]::Match((Get-Content -LiteralPath (Join-Path $env:ProgramData 'ROdin\vigia.ps1') -Raw -EA Stop), "\`$serie = '([0-9A-F]{8})'").Groups[1].Value } catch {}
    Send 'VigiaVelho' @{ Ser = $s; Conta = "$($t.Principal.UserId)" }
}
$Handlers['VigiaVelho'] = { param($v)
    try { if (-not $v.Ser -or -not $v.Conta) { throw 'não achei o número do pendrive.' }; Register-VigiaPen $v.Ser $v.Conta; Log 'Vigia do pendrive atualizado: agora o Windows pede a sua permissão antes de abrir o ROdin.' }
    catch { Remove-VigiaPen; Log "Desliguei o vigia antigo do pendrive ($($_.Exception.Message)). Para usar de novo, ligue na página Pendrive." }
}
# Resultados
$Handlers['PenProg'] = { param($v) $tPenStatus.Text = $v.T; if ($null -ne $v.P) { $pbPen.IsIndeterminate = $false; $pbPen.Value = $v.P } else { $pbPen.IsIndeterminate = $true } }
$Handlers['PenCriado'] = { param($v)
    if (-not $v.Ok) { $pbPen.Visibility = 'Collapsed'; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = $v.Msg; return }
    $script:PenUltimaRaiz = $v.Raiz; $btnPenAbrir.Visibility = 'Visible'
    if ($v.Motores) { Start-Task 'Baixar motores para o pendrive' $script:JobPenMotores @{ Dir = (Join-Path $v.Raiz 'motores'); Keys = @($script:PenMotores.Keys); Lista = $script:PenMotores; Fun = $script:MotorFuncoes.ToString(); Volta = 'criar' } }
    else { $pbPen.Visibility = 'Collapsed'; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = "Pronto! Pendrive criado em $($v.Raiz). Para usar, dê dois cliques em ROdin."; Notify 'Pendrive ROdin pronto' "Pendrive criado em $($v.Raiz)." }
    Update-PenLista }
$Handlers['PenMotoresOk'] = { param($v)
    if ($v -eq 'criar') { $pbPen.Visibility = 'Collapsed'; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = "Pronto! Pendrive criado com os motores em $($script:PenUltimaRaiz). Para usar, dê dois cliques em ROdin."; Notify 'Pendrive ROdin pronto' 'O pendrive está pronto para usar.' }
    else { $btnPenBaixar.IsEnabled = $true; try { Invoke-Montar 'pConversor'; Check-CvMotores } catch {}; Update-PenPort } }
# Eventos
$btnPenAtualizarLista.Add_Click({ Update-PenLista })
$btnPenCriar.Add_Click({
    $d = $script:PenLista[[math]::Max(0, $cbPenDrive.SelectedIndex)]; if (-not $d) { return }
    if ($chkPenMotores.IsChecked -and $d.Livre -lt 1000MB) { $tPenStatus.Text = 'O pendrive precisa de pelo menos 1 GB livre para levar os motores.'; return }
    if (-not (Confirm "Criar o ROdin portátil em $($d.Letra)?`n`nNada no pendrive é apagado.")) { return }
    $btnPenCriar.IsEnabled = $false; $btnPenAbrir.Visibility = 'Collapsed'; $pbPen.Visibility = 'Visible'; $pbPen.Value = 0
    Start-Task 'Criar pendrive ROdin' $script:JobPenCriar @{ Raiz = "$($d.Letra)\"; Origem = $OdinDir; Ico = $OdinIcoB64; Cfg = $CfgFile; Nome = [bool]$chkPenNome.IsChecked; Motores = [bool]$chkPenMotores.IsChecked } })
$btnPenAbrir.Add_Click({ if ($script:PenUltimaRaiz) { Start-Process explorer.exe $script:PenUltimaRaiz } })
$btnPenBaixar.Add_Click({ if (-not $script:PenFaltam.Count) { return }; $btnPenBaixar.IsEnabled = $false
    Start-Task 'Baixar motores para o pendrive' $script:JobPenMotores @{ Dir = (Join-Path $script:PendRaiz 'motores'); Keys = @($script:PenFaltam); Lista = $script:PenMotores; Fun = $script:MotorFuncoes.ToString(); Volta = 'port' } })
$btnPenDiag.Add_Click({ Go-Page 'pPainel'; try { $btnAnalisar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent))) } catch {} })
$btnPenPainel.Add_Click({ Go-Page 'pPainel' })
$chkPenVigia.Add_Click({ if (-not $script:PenVigiaMudando) { Set-PenVigia ([bool]$chkPenVigia.IsChecked) } })
if ($script:Portatil) {
    $win.Title = 'ROdin (portátil)'
    # o ícone do atalho aponta para a letra atual do pendrive
    try { $lnk = Join-Path $script:PendRaiz 'ROdin.lnk'; if (Test-Path $lnk) { $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut($lnk); $ico = (Join-Path $OdinDir 'rodin.ico') + ',0'; if ($l.IconLocation -ne $ico) { $l.IconLocation = $ico; $l.Save() } } } catch {}
}

# fim: Pendrive

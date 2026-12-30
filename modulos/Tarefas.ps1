# ROdin - tarefas agendadas, bandeja e monitor do provedor.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= CONFIGURAÇÕES PADRÃO (novas)
foreach ($kv in @(@('Bandeja', $false), @('IniciarWin', $false), @('AlertaTemp', $true), @('LimGpu', 85), @('LimCpu', 90), @('DriverNv', $true), @('Manut', $false),
                  @('ManutDia', 'Sunday'), @('ManutHora', '10:00'), @('Monitor', $false), @('Contratado', 0), @('PartidaAuto', $false), @('UltDriverCheck', ''))) {
    if ($null -eq $script:Cfg[$kv[0]]) { $script:Cfg[$kv[0]] = $kv[1] }
}

# ================================================================= TAREFAS AGENDADAS DO ODIN
# A tarefa abre pelo ROdin.exe quando ele existe (sem janela preta). Sem ele, usa o PowerShell com
# -NonInteractive: se o Odin.ps1 sumir, o PowerShell fecha em vez de ficar com o prompt aberto.
function Get-OdinTaskAction([string]$sw) {
    $exe = Join-Path $OdinDir 'ROdin.exe'
    if (Test-Path -LiteralPath $exe) {
        if ($sw) { return New-ScheduledTaskAction -Execute $exe -Argument $sw -WorkingDirectory $OdinDir }
        return New-ScheduledTaskAction -Execute $exe -WorkingDirectory $OdinDir
    }
    New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument ("-NoLogo -NonInteractive -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$script:OdinPs1`" $sw").Trim() -WorkingDirectory $OdinDir
}
# 1.2.18: as tarefas rodam o ROdin com privilégio máximo. Se a pasta do ROdin puder ser alterada por um programa comum,
# esse programa trocaria o ROdin e ganharia administrador na próxima vez que a tarefa rodasse. Por isso só agenda em pasta segura.
function Test-RodinPastaSegura {
    $pf = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }
    $dentroPF = [bool](@($pf | Where-Object { $OdinDir.StartsWith($_.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) }).Count)
    foreach ($p in @($OdinDir, (Join-Path $OdinDir 'modulos'), $script:OdinPs1, (Join-Path $OdinDir 'ROdin.exe'))) {
        if ($p -and (Test-Path -LiteralPath $p) -and (Test-GravavelPorUsuario $p -IgnorarDono:$dentroPF)) { return $false }
    }
    $true
}
function Set-OdinTask([string]$name, [string]$arg, $trigger, [bool]$on) {
    $tn = "Odin - $name"
    try {
        if ($on -and -not (Test-RodinPastaSegura)) {
            Log "Não agendei $tn`: a pasta do ROdin ($OdinDir) pode ser alterada sem permissão de administrador."
            Show-Aviso "Não dá para agendar ""$name"" com o ROdin nesta pasta:`n$OdinDir`n`nA tarefa roda como administrador, e essa pasta pode ser alterada por qualquer programa sem permissão de administrador. Um programa mal-intencionado poderia trocar o ROdin e ganhar acesso total ao PC.`n`nInstale o ROdin pelo instalador (ROdin-Setup.exe, vai para Arquivos de Programas) e ative de novo por lá." 'Pasta sem proteção'
            return $false
        }
        Unregister-ScheduledTask -TaskName $tn -Confirm:$false -EA SilentlyContinue
        if (-not $on) { Log "Tarefa removida: $tn"; return $true }
        $act = Get-OdinTaskAction $arg
        $pr = New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Highest
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 3)
        if ($arg -eq '-Bandeja') { $set.ExecutionTimeLimit = 'PT0S' }
        Register-ScheduledTask -TaskName $tn -Action $act -Trigger $trigger -Principal $pr -Settings $set -Force | Out-Null
        Log "Tarefa agendada: $tn"; $true
    } catch { Log "Não foi possível agendar ($tn): $($_.Exception.Message)"; $false }
}
function Test-OdinTask($name) { Test-Path -LiteralPath "$env:SystemRoot\System32\Tasks\Odin - $name" -PathType Leaf }

# Confere as tarefas do ROdin uma vez por abertura e corrige as que apontam para uma pasta que não existe
# mais (ex.: ROdin movido ou trocado pelo instalador) ou que ainda usam o jeito antigo na mesma pasta.
# Tarefas que apontam para outro ROdin que ainda existe não são mexidas.
$jobTarefas = {
    $exe = [string]$Arg.Exe; $ps1 = [string]$Arg.Ps1; $dir = [string]$Arg.Dir; $n = 0; $inseg = 0
    $psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    foreach ($t in @(Get-ScheduledTask -TaskPath '\' -EA SilentlyContinue | Where-Object { $_.TaskName -like 'Odin - *' -or $_.TaskName -like 'ROdin - *' })) {
        $a = @($t.Actions)[0]; if (-not $a) { continue }
        $ex = [string]$a.Execute; $ar = [string]$a.Arguments; $alvo = ''
        if ($ex -like '*\ROdin.exe') { $alvo = $ex }
        elseif ($ex -like '*powershell.exe' -and $ar -match '-File\s+"([^"]+)"') { $alvo = $matches[1] }
        elseif ($ex -like '*powershell.exe' -and $ar -match '-File\s+(\S+)') { $alvo = $matches[1] }
        if (-not $alvo -or $alvo -notmatch '(?i)(ROdin\.exe|Odin\.ps1)$') { continue }
        $sw = ''; if ($ar -match '(?i)(^|\s)-(Bandeja|Monitor|Manutencao)(\s|$)') { $sw = '-' + $matches[2] }
        if ($exe) { $novoEx = $exe; $novoAr = $sw } else { $novoEx = $psExe; $novoAr = ("-NoLogo -NonInteractive -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ps1`" $sw").Trim() }
        if ($ex -eq $novoEx -and $ar.Trim() -eq $novoAr) { continue }
        $existe = Test-Path -LiteralPath $alvo
        $mesma = ((Split-Path $alvo).TrimEnd('\')) -eq $dir.TrimEnd('\')
        if ($existe -and -not $mesma) { Log "Tarefa $($t.TaskName) aponta para outro ROdin ($alvo); deixei como está."; continue }
        if (-not $Arg.Seguro) { $inseg++; Log "Tarefa $($t.TaskName) não foi corrigida: a pasta $dir não é protegida."; continue }
        try {
            $na = if ($novoAr) { New-ScheduledTaskAction -Execute $novoEx -Argument $novoAr -WorkingDirectory $dir } else { New-ScheduledTaskAction -Execute $novoEx -WorkingDirectory $dir }
            Set-ScheduledTask -TaskName $t.TaskName -TaskPath $t.TaskPath -Action $na -EA Stop | Out-Null
            $n++; Log "Tarefa corrigida: $($t.TaskName) (antes: $alvo)"
        } catch { Log "Não consegui corrigir a tarefa $($t.TaskName): $($_.Exception.Message)" }
    }
    if ($n) { Send 'TarefasCorrigidas' $n }
    if (-not $Arg.Seguro) {
        $minhas = @(Get-ScheduledTask -TaskPath '\' -EA SilentlyContinue | Where-Object { ($_.TaskName -like 'Odin - *' -or $_.TaskName -like 'ROdin - *') -and "$(@($_.Actions)[0].Execute) $(@($_.Actions)[0].Arguments)" -like "*$dir*" })
        if ($minhas.Count -or $inseg) { Send 'TarefasInseguras' ([Math]::Max($minhas.Count, $inseg)) }
    }
}
$Handlers['MotorOficialOk'] = { param($v)
    $script:MotorSeguroCache = @{}
    if (@($v.Falhas).Count) { Show-Aviso ("Não instalei:`n`n" + (@($v.Falhas) -join "`n`n") + "`n`nConfira a internet e tente de novo. Se a conferência falhar outra vez, não use esse programa e me mande o log.") 'Download não concluído' }
    if ($v.Volta -and $Handlers[$v.Volta]) { & $Handlers[$v.Volta] $v.VoltaArg }
}
$Handlers['TarefasInseguras'] = { param($v)
    [void](Add-Aviso 'Pasta do ROdin sem proteção' "$v tarefa(s) agendada(s) rodam o ROdin como administrador a partir de $OdinDir, que pode ser alterada sem administrador. Para ficar seguro, instale pelo ROdin-Setup.exe (vai para Arquivos de Programas) e ative as tarefas de novo por lá.")
}
$Handlers['TarefasCorrigidas'] = { param($v)
    $q = [int]$v; $txt = if ($q -eq 1) { '1 tarefa do ROdin apontava para uma pasta antiga e foi corrigida.' } else { "$q tarefas do ROdin apontavam para uma pasta antiga e foram corrigidas." }
    [void](Add-Aviso 'Tarefas corrigidas' "$txt Iniciar com o Windows e as rotinas agendadas voltam a funcionar.")
}

# ================================================================= BANDEJA DO WINDOWS
$script:Tray = New-Object System.Windows.Forms.NotifyIcon
try { $script:Tray.Icon = New-Object System.Drawing.Icon($IcoFile) } catch { $script:Tray.Icon = [System.Drawing.SystemIcons]::Application }
$script:Tray.Text = 'ROdin'
$cm = New-Object System.Windows.Forms.ContextMenuStrip
function Show-Odin { $win.Show(); $win.ShowInTaskbar = $true; if ($win.WindowState -eq 'Minimized') { $win.WindowState = 'Normal' }; [void]$win.Activate() }
$script:TrayResumo = $cm.Items.Add('ROdin')
$script:TrayResumo.Enabled = $false
[void]$cm.Items.Add('-')
$script:TrayUpd = $cm.Items.Add('Atualizar', $null, { Open-UpdNovidades }); $script:TrayUpd.Visible = $false; try { $script:TrayUpd.Font = New-Object System.Drawing.Font($cm.Font, [System.Drawing.FontStyle]::Bold) } catch {}
$script:TrayUpdSep = New-Object System.Windows.Forms.ToolStripSeparator; $script:TrayUpdSep.Visible = $false; [void]$cm.Items.Add($script:TrayUpdSep)
[void]$cm.Items.Add('Abrir o ROdin', $null, { Show-Odin })
$script:TrayPartida = $cm.Items.Add('Iniciar Modo Partida', $null, { if ($script:Partida) { Stop-Partida } else { if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }; Start-Partida } })
[void]$cm.Items.Add('Mostrar / esconder overlay', $null, { Switch-Overlay })
[void]$cm.Items.Add('Gravador rápido (Ctrl+Shift+G)', $null, { try { Invoke-Montar 'pConversor'; Invoke-Montar 'pGravar'; Show-GrRapido } catch { Log "Gravador rápido: $($_.Exception.Message)" } })
[void]$cm.Items.Add('Liberar RAM', $null, { try { [void][OdinNative.Mem]::PurgeStandby(); Notify 'ROdin' 'Memória em espera liberada.' } catch {} })
[void]$cm.Items.Add('Limpeza rápida (temporários)', $null, { Start-LimpezaRapida })
$script:TrayPausa = $cm.Items.Add('Pausar alertas por 1 hora', $null, { if ($script:AlertasPausa -and $script:AlertasPausa -gt (Get-Date)) { $script:AlertasPausa = $null; Notify 'ROdin' 'Alertas ligados de novo.' } else { $script:AlertasPausa = (Get-Date).AddHours(1); Notify 'ROdin' 'Alertas pausados por 1 hora.' } })
$script:TrayPaginas = New-Object System.Windows.Forms.ToolStripMenuItem('Abrir página')
foreach ($it in $script:NavPaginas) { $mi = $script:TrayPaginas.DropDownItems.Add($it[2]); $mi.Tag = $it[0]; $mi.Add_Click({ param($s) Show-Odin; Go-Page $s.Tag }) }
[void]$cm.Items.Add($script:TrayPaginas)
[void]$cm.Items.Add('-')
[void]$cm.Items.Add('Procurar atualização agora', $null, { Check-Update $true })
[void]$cm.Items.Add('Sair do ROdin', $null, { $script:SairDeVez = $true; $win.Close() })
$cm.Add_Opening({
    $script:TrayPartida.Text = if ($script:Partida) { 'Encerrar Modo Partida' } else { 'Iniciar Modo Partida' }
    $script:TrayPausa.Text = if ($script:AlertasPausa -and $script:AlertasPausa -gt (Get-Date)) { 'Ligar os alertas de novo' } else { 'Pausar alertas por 1 hora' }
    $s = $Sync.Stats
    $script:TrayResumo.Text = if ($s) { "ROdin  ·  CPU $($s.Cpu)%  ·  GPU $([int]$s.Gpu)%" + $(if ($s.CpuTemp) { "  ·  CPU $($s.CpuTemp)°C" } elseif ($s.GpuTemp) { "  ·  GPU $($s.GpuTemp)°C" } else { '' }) + "  ·  RAM $([int](100 * [double]$s.RamUsed / [math]::Max(1.0, [double]$s.RamTotal)))%" } else { 'ROdin' }
})
# Limpeza rápida pela bandeja: só os itens seguros (temporários do usuário e do Windows com mais de 1 dia)
function Start-LimpezaRapida {
    Start-Task 'Limpeza rápida' {
        $antes = 0; $pastas = @($env:TEMP, "$env:SystemRoot\Temp")
        $antes = [double](Get-TempArquivos $pastas | Measure-Object Length -Sum).Sum
        @(Get-TempVelho $pastas) | Remove-Item -Recurse -Force -EA SilentlyContinue
        $depois = [double](Get-TempArquivos $pastas | Measure-Object Length -Sum).Sum
        Send 'LimpezaRapida' ([math]::Max(0, $antes - $depois))
    }
}
$Handlers['LimpezaRapida'] = { param($v) Log ("Limpeza rápida: {0} liberados." -f (Fmt $v)); Notify 'ROdin' ("Limpeza rápida: {0} liberados." -f (Fmt $v)) }
# Ícone da bandeja com bolinha de estado: verde normal, amarelo atenção, vermelho temperatura alta
$script:TrayIcons = @{}
function Get-TrayIcon([string]$cor) {
    if ($script:TrayIcons.ContainsKey($cor)) { return $script:TrayIcons[$cor] }
    try {
        $base = New-Object System.Drawing.Icon($IcoFile, 32, 32); $bmp = $base.ToBitmap()
        $g = [System.Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
        $c = [System.Drawing.ColorTranslator]::FromHtml($cor)
        $g.FillEllipse((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 22, 22, 25))), 17, 17, 15, 15)
        $g.FillEllipse((New-Object System.Drawing.SolidBrush($c)), 19, 19, 11, 11); $g.Dispose()
        $ic = [System.Drawing.Icon]::FromHandle($bmp.GetHicon()); $script:TrayIcons[$cor] = $ic; return $ic
    } catch { return $null }
}
function Set-TrayEstado([string]$e) {
    if ($e -eq $script:TrayEstado) { return }; $script:TrayEstado = $e
    $cor = switch ($e) { 'quente' { '#FF5C5C' } 'atencao' { '#F5B83D' } default { $null } }
    try { if ($cor) { $i = Get-TrayIcon $cor; if ($i) { $script:Tray.Icon = $i } } else { $script:Tray.Icon = New-Object System.Drawing.Icon($IcoFile) } } catch {}
}
$script:Tray.ContextMenuStrip = $cm
$script:Tray.Add_MouseDoubleClick({ Show-Odin })
$script:Tray.Add_BalloonTipClicked({ if ($script:BalloonAcao) { $a = $script:BalloonAcao; $script:BalloonAcao = $null; & $a } })
$script:Tray.Add_BalloonTipClosed({ $script:BalloonAcao = $null })
$script:Tray.Visible = $true
function Notify([string]$title, [string]$text, [string]$kind = 'Info', [switch]$SoBalao) {
    # vai para o sino; com a janela à vista aparece no canto do ROdin em vez do balão do Windows
    if (-not $SoBalao -and (Get-Command Add-Aviso -EA SilentlyContinue)) { try { if (Add-Aviso $title $text) { return } } catch {} }
    $script:BalloonAcao = $null; try { $script:Tray.ShowBalloonTip(6000, $title, $text, $kind) } catch {} }

# Alertas de temperatura + dica na bandeja
$script:Hot = @{ Gpu = 0; Cpu = 0; LastGpu = [datetime]::MinValue; LastCpu = [datetime]::MinValue }
function Check-Alerts($s) {
    $t = "ROdin  ·  CPU $($s.Cpu)%  ·  GPU $([int]$s.Gpu)%" + $(if ($s.GpuTemp) { "  ·  $($s.GpuTemp)°C" } else { '' })
    $script:Tray.Text = $t.Substring(0, [math]::Min(63, $t.Length))
    $quente = ($s.GpuTemp -and $s.GpuTemp -ge [int]$script:Cfg.LimGpu) -or ($s.CpuTemp -and $s.CpuTemp -ge [int]$script:Cfg.LimCpu)
    Set-TrayEstado $(if ($quente) { 'quente' } elseif ($script:AvisosPendentes) { 'atencao' } else { 'ok' })
    if ($script:AlertasPausa -and $script:AlertasPausa -gt (Get-Date)) { return }
    if ($script:Partida -and $script:Cfg.SilenciarJogo -ne $false) { return }
    Check-AlertasExtras
    if (-not $script:Cfg.AlertaTemp) { return }
    foreach ($k in 'Gpu', 'Cpu') {
        $v = if ($k -eq 'Gpu') { $s.GpuTemp } else { $s.CpuTemp }; $lim = [int]$script:Cfg["Lim$k"]
        if ($v -and $v -ge $lim) { $script:Hot[$k]++ } else { $script:Hot[$k] = 0 }
        if ($script:Hot[$k] -ge 10 -and ((Get-Date) - $script:Hot["Last$k"]).TotalMinutes -ge 10) {
            $script:Hot["Last$k"] = Get-Date
            Notify "ROdin: $k quente" ("A {0} está em {1}°C (limite {2}°C). Confira a ventilação e a poeira." -f $(if ($k -eq 'Gpu') { 'placa de vídeo' } else { 'CPU' }), $v, $lim) 'Warning'
            Log "Alerta: $k a $v°C"
        }
    }
}

$script:AlExtra = @{ Disco = [datetime]::MinValue; Startup = [datetime]::MinValue; Avisados = @{}; RunNomes = $null }
function Get-RunNomes { $n = @(); foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run') { try { $n += @((Get-Item $k -EA Stop).GetValueNames() | Where-Object { $_ }) } catch {} }
    try { $n += @(Get-ChildItem ([Environment]::GetFolderPath('Startup')) -File -EA SilentlyContinue | ForEach-Object { $_.BaseName }) } catch {}; @($n | Sort-Object -Unique) }
function Check-AlertasExtras {
    $a = $script:AlExtra; $agora = Get-Date
    if ($script:Cfg.AlertaDisco -ne $false -and ($agora - $a.Disco).TotalMinutes -ge 30) { $a.Disco = $agora
        foreach ($d in [IO.DriveInfo]::GetDrives()) { try { if ($d.IsReady -and $d.DriveType -eq 'Fixed' -and $d.TotalSize -gt 20GB -and ($d.AvailableFreeSpace / $d.TotalSize) -lt 0.10) { $k = "disco$($d.Name)"; if (-not $a.Avisados[$k]) { $a.Avisados[$k] = $true
            Notify-Acao 'ROdin: disco quase cheio' "$($d.Name.TrimEnd('\')) tem só $(Fmt $d.AvailableFreeSpace) livres. Clique para ver o que liberar." { $win.Show(); $win.Activate() | Out-Null; Go-Page 'pArquivos' } 'rodin:pArquivos' 'Ver o que liberar' } } } catch {} } }
    if ($script:Cfg.AlertaStartup -and ($agora - $a.Startup).TotalMinutes -ge 30) { $a.Startup = $agora; $n = Get-RunNomes
        if ($null -ne $a.RunNomes) { $novos = @($n | Where-Object { $a.RunNomes -notcontains $_ }); if ($novos.Count) { Notify-Acao 'ROdin: programa novo na inicialização' "$($novos -join ', ') agora abre junto com o Windows. Clique para revisar." { $win.Show(); $win.Activate() | Out-Null; Go-Page 'pInicializacao' } 'rodin:pInicializacao' 'Revisar' } }
        $a.RunNomes = $n }
}
# ================================================================= MODO PARTIDA AUTOMÁTICO
$oAuto.IsChecked = [bool]$script:Cfg.PartidaAuto
$oAuto.Add_Click({ $script:Cfg.PartidaAuto = [bool]$oAuto.IsChecked; $script:Cfg.GameProc = $txtGameProc.Text.Trim(); Save-Cfg })
function Watch-AutoPartida {
    if (-not $script:Cfg.PartidaAuto -or -not $script:Cfg.GameProc) { return }
    $gp = @(Get-Process -Name $script:Cfg.GameProc -EA SilentlyContinue)[0]; $run = [bool]$gp
    if ($run -and -not $script:Partida) {
        if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }
        $l = $oLaunch.IsChecked; $oLaunch.IsChecked = $false; Start-Partida -SemFechar:(Test-JogoAntes $gp); $oLaunch.IsChecked = $l
        if ($script:Partida) { $script:Partida.Auto = $true }
        Notify 'Modo Partida ativado' "Detectei o $($script:Cfg.GameProc). Bom jogo!"
    } elseif (-not $run -and $script:Partida -and $script:Partida.Auto) {
        Stop-Partida; Notify 'Modo Partida encerrado' 'O jogo foi fechado e o PC voltou ao normal.'
    }
}

# ================================================================= DRIVER NVIDIA
$jobNvidia = {
    $smi = "$env:SystemRoot\System32\nvidia-smi.exe"
    if (-not (Test-Path $smi)) { Send 'Nvidia' @{ Erro = 'Nenhuma placa NVIDIA encontrada.' }; return }
    $o = (& $smi --query-gpu=name,driver_version --format=csv,noheader 2>$null | Select-Object -First 1) -split ',\s*'
    $gpu = $o[0].Trim(); $atual = $o[1].Trim()
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $x = [xml](Invoke-WebRequest 'https://www.nvidia.com/Download/API/lookupValueSearch.aspx?TypeID=3' -UseBasicParsing).Content
    $nome = $gpu -replace '^NVIDIA\s+', ''
    $node = @($x.LookupValueSearch.LookupValues.LookupValue | Where-Object { $_.Name -eq $nome }) | Select-Object -First 1
    if (-not $node) { Send 'Nvidia' @{ Gpu = $gpu; Atual = $atual; Erro = 'Modelo não encontrado no site da NVIDIA.' }; return }
    $u = "https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=$($node.ParentID)&pfid=$($node.Value)&osID=57&languageCode=1033&isWHQL=1&dch=1&sort1=0&numberOfResults=1"
    $j = (Invoke-WebRequest $u -UseBasicParsing).Content | ConvertFrom-Json
    $d = $j.IDS[0].downloadInfo
    Send 'Nvidia' @{ Gpu = $gpu; Atual = $atual; Novo = "$($d.Version)"; Url = "$($d.DetailsURL)"; Data = "$($d.ReleaseDateTime)"; Nome = [Uri]::UnescapeDataString("$($d.Name)") }
}
$btnNvCheck.Add_Click({ $tNv.Text = 'Verificando o driver da NVIDIA...'; Start-Task 'Verificar driver NVIDIA' $jobNvidia })
$script:NvUrl = $null
$btnNvAbrir.Add_Click({ if ($script:NvUrl) { Start-Process $script:NvUrl } else { Start-Process 'https://www.nvidia.com/pt-br/drivers/' } })

# ================================================================= MONITOR DO PROVEDOR
$chkMonitor.IsChecked = Test-OdinTask 'Monitor do provedor'
$txtContratado.Text = "$($script:Cfg.Contratado)"
$chkMonitor.Add_Click({
    $tr = New-ScheduledTaskTrigger -Once -At ((Get-Date).Date.AddHours((Get-Date).Hour + 1)) -RepetitionInterval (New-TimeSpan -Hours 1)
    if (-not (Set-OdinTask 'Monitor do provedor' '-Monitor' $tr ([bool]$chkMonitor.IsChecked))) { $chkMonitor.IsChecked = -not $chkMonitor.IsChecked }
})
$txtContratado.Add_LostFocus({ $v = 0; if ([double]::TryParse($txtContratado.Text, [ref]$v)) { $script:Cfg.Contratado = $v; Save-Cfg; Draw-Monitor } })
function Get-SpeedHist { if (Test-Path $SpeedFile) { try { return @(Get-Content $SpeedFile -Raw | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $_.Ts }) } catch {} }; @() }
function Draw-Monitor {
    $h = @(Get-SpeedHist | Where-Object { ((Get-Date) - [datetime]$_.Ts).TotalDays -le 7 })
    $cv = $cvMonitor; $cv.Children.Clear()
    $w = $cv.ActualWidth; $hh = $cv.ActualHeight; if ($w -le 0) { $w = 800 }; if ($hh -le 0) { $hh = 174 }
    $ct = [double]$script:Cfg.Contratado
    $mx = [math]::Max($ct, (@($h | ForEach-Object { [double]$_.Down }) + 1 | Measure-Object -Maximum).Maximum) * 1.1
    foreach ($ref in @(@($ct, '#6CCB5F', 'contratado'), @(($ct * 0.8), '#FCE100', '80%'), @(($ct * 0.4), '#FF99A4', '40%'))) {
        if ($ct -le 0) { break }
        $y = $hh - $ref[0] / $mx * $hh
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = 0; $ln.X2 = $w; $ln.Y1 = $y; $ln.Y2 = $y; $ln.Stroke = Brush $ref[1]; $ln.StrokeDashArray = '4,4'; $ln.Opacity = 0.6; [void]$cv.Children.Add($ln)
        $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $ref[2]; $tb.FontSize = 10; $tb.Foreground = Brush $ref[1]; [Windows.Controls.Canvas]::SetLeft($tb, 4); [Windows.Controls.Canvas]::SetTop($tb, $y - 14); [void]$cv.Children.Add($tb)
    }
    if ($h.Count -ge 2) {
        $t0 = (Get-Date).AddDays(-7)
        foreach ($se in @(@('Down', '#4F8CFF'), @('Up', '#D58CFF'))) {
            $pl = New-Object Windows.Shapes.Polyline; $pl.Stroke = Brush $se[1]; $pl.StrokeThickness = 2
            $pts = New-Object Windows.Media.PointCollection
            foreach ($r in $h) { $x = ([datetime]$r.Ts - $t0).TotalHours / 168 * $w; $pts.Add([Windows.Point]::new($x, $hh - [double]$r.($se[0]) / $mx * $hh)) }
            $pl.Points = $pts; [void]$cv.Children.Add($pl)
        }
    }
    if (-not $h.Count) { $tMonitor.Text = 'Sem medições nos últimos 7 dias. Ative o teste automático ou rode o teste de velocidade acima.'; return }
    $dn = @($h | ForEach-Object { [double]$_.Down }); $m = $dn | Measure-Object -Average -Minimum -Maximum
    $txt = "Últimos 7 dias: {0} medições   ·   download médio {1:N0} Mbps (mín {2:N0}, máx {3:N0})   ·   upload médio {4:N0} Mbps   ·   ping médio {5:N0} ms" -f $h.Count, $m.Average, $m.Minimum, $m.Maximum, ($h | ForEach-Object { [double]$_.Up } | Measure-Object -Average).Average, ($h | ForEach-Object { [double]$_.Ping } | Measure-Object -Average).Average
    if ($ct -gt 0) { $b40 = @($dn | Where-Object { $_ -lt $ct * 0.4 }).Count; $txt += "`nMédia = {0:N0}% do contratado   ·   medições abaixo de 40%: {1}" -f (100 * $m.Average / $ct), $b40 }
    $tMonitor.Text = $txt
}
$btnRelProv.Add_Click({
    $h = @(Get-SpeedHist | Where-Object { ((Get-Date) - [datetime]$_.Ts).TotalDays -le 30 })
    if (-not $h.Count) { Log 'Ainda não há medições para o relatório.'; return }
    $ct = [double]$script:Cfg.Contratado
    $dn = @($h | ForEach-Object { [double]$_.Down }); $m = $dn | Measure-Object -Average -Minimum -Maximum
    $W = 900; $H = 260; $mx = [math]::Max($ct, $m.Maximum) * 1.1; $t0 = [datetime]$h[0].Ts; $span = [math]::Max(1, ([datetime]$h[-1].Ts - $t0).TotalHours)
    $pts = ($h | ForEach-Object { '{0:F1},{1:F1}' -f ((([datetime]$_.Ts - $t0).TotalHours / $span) * $W), ($H - [double]$_.Down / $mx * $H) }) -join ' '
    $ptsU = ($h | ForEach-Object { '{0:F1},{1:F1}' -f ((([datetime]$_.Ts - $t0).TotalHours / $span) * $W), ($H - [double]$_.Up / $mx * $H) }) -join ' '
    $refs = if ($ct -gt 0) { foreach ($r in @(@(1, '#16a34a', 'contratado'), @(0.8, '#ca8a04', '80%'), @(0.4, '#dc2626', '40%'))) { $y = $H - $ct * $r[0] / $mx * $H; "<line x1='0' x2='$W' y1='$y' y2='$y' stroke='$($r[1])' stroke-dasharray='5,5'/><text x='4' y='$($y-4)' fill='$($r[1])' font-size='11'>$($r[2]) ($([math]::Round($ct*$r[0])) Mbps)</text>" } } else { '' }
    $rows = ($h | ForEach-Object { $c = if ($ct -gt 0 -and [double]$_.Down -lt $ct * 0.4) { " style='color:#dc2626;font-weight:600'" } else { '' }; "<tr$c><td>$(([datetime]$_.Ts).ToString('dd/MM/yyyy HH:mm'))</td><td>$($_.Down)</td><td>$($_.Up)</td><td>$($_.Ping)</td><td>$($_.Srv)</td></tr>" }) -join "`n"
    $resumo = "Medições: <b>$($h.Count)</b> · Download médio: <b>$([math]::Round($m.Average,1)) Mbps</b> (mín. $([math]::Round($m.Minimum,1)), máx. $([math]::Round($m.Maximum,1)))"
    if ($ct -gt 0) { $resumo += " · Contratado: <b>$ct Mbps</b> · Média = <b>$([math]::Round(100*$m.Average/$ct))%</b> do contratado · Medições abaixo de 40%: <b>$(@($dn | Where-Object { $_ -lt $ct*0.4 }).Count)</b>" }
    $isp = $tSpIsp.Text
    $html = @"
<!doctype html><html lang='pt-br'><head><meta charset='utf-8'><title>Relatório de velocidade da internet</title>
<style>body{font-family:Segoe UI,Arial,sans-serif;margin:32px;color:#1f2937}h1{margin:0 0 4px}small{color:#6b7280}.card{border:1px solid #e5e7eb;border-radius:10px;padding:16px;margin:16px 0}
table{border-collapse:collapse;width:100%;font-size:13px}td,th{border-bottom:1px solid #e5e7eb;padding:6px 8px;text-align:left}th{background:#f3f4f6}svg{background:#fafafa;border-radius:8px}</style></head><body>
<h1>Relatório de velocidade da internet</h1><small>Provedor: $isp · Computador: $env:COMPUTERNAME · Período: $(([datetime]$h[0].Ts).ToString('dd/MM/yyyy')) a $(([datetime]$h[-1].Ts).ToString('dd/MM/yyyy')) · Gerado pelo ROdin em $(Get-Date -Format 'dd/MM/yyyy HH:mm')</small>
<div class='card'>$resumo<br><small>Referência Anatel (banda larga fixa): velocidade média mensal de pelo menos 80% da contratada e instantânea de pelo menos 40%.</small></div>
<div class='card'><b>Download (azul) e upload (roxo) em Mbps</b><br><svg width='$W' height='$H' viewBox='0 0 $W $H'>$refs<polyline fill='none' stroke='#2563eb' stroke-width='2' points='$pts'/><polyline fill='none' stroke='#9333ea' stroke-width='2' points='$ptsU'/></svg></div>
<div class='card'><table><tr><th>Data</th><th>Download (Mbps)</th><th>Upload (Mbps)</th><th>Ping (ms)</th><th>Servidor</th></tr>
$rows
</table></div><small>Para salvar em PDF: Ctrl+P &gt; Salvar como PDF.</small></body></html>
"@
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Relatorio-internet-{0:yyyyMMdd}.html" -f (Get-Date))
    Set-Content -Path $f -Value $html -Encoding UTF8; Start-Process $f; Log "Relatório salvo em $f"
})

# fim: Tarefas

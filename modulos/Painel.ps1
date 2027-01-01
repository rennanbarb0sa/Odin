# ROdin - Painel, a página inicial com as leituras do PC.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= PAINEL
$sampler = {
    $nvsmi = $null
    foreach ($c in @("$env:SystemRoot\System32\nvidia-smi.exe", "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe")) { if (Test-Path $c) { $nvsmi = $c; break } }
    $acpiOk = $true; $lhmOk = $true
    # Leitor de sensores embutido (biblioteca do LibreHardwareMonitor): temperatura, clock e consumo da CPU, ventoinha da GPU
    $lhm = $null; $lhmTentou = $false; $errMon = $false
    $it = 0; $bus = @{}; $usbL = @(); $ssdT = $null; $link = ''; $sigAnt = ''
    $me = [System.Diagnostics.Process]::GetCurrentProcess().Id
    $cpuAnt = @{}; $tAnt = $null; $paiNome = @{}
    $pg = New-Object Net.NetworkInformation.Ping
    $cpuName = ''; try { $cpuName = "$((Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -EA Stop).ProcessorNameString)".Trim() } catch { $cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name }
    $gpuName = (Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Remote|Virtual' } | Select-Object -First 1).Name
    $primeira = $true
    while ($Sync.Run) {
        # o leitor de sensores só é carregado depois que o teste em processo separado deu certo (ele liga um driver e pode travar)
        if (-not $primeira -and -not $lhmTentou -and $Sync.LhmTestado -and $Sync.LhmDll) { $lhmTentou = $true
            try { Add-Type -Path $Sync.LhmDll -EA Stop; $lhm = New-Object LibreHardwareMonitor.Hardware.Computer; $lhm.IsCpuEnabled = $true; $lhm.IsGpuEnabled = $true; $lhm.Open(); $Sync.LhmAtivo = $true; Log 'Leitor de temperatura ligado.' }
            catch { $lhm = $null; $Sync.LhmErro = $_.Exception.Message; Log "Leitor de temperatura não ligou: $($_.Exception.Message)" } }
        $Sync.SamplerVivo = Get-Date
        $s = $null
        try {
            $s = @{ CpuName = $cpuName; GpuName = $gpuName }
            $s.Cpu = [int](Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
            $os = Get-CimInstance Win32_OperatingSystem
            $s.RamTotal = [double]$os.TotalVisibleMemorySize * 1KB
            $s.RamUsed  = $s.RamTotal - ([double]$os.FreePhysicalMemory * 1KB)
            $s.Uptime   = (Get-Date) - $os.LastBootUpTime
            $s.Procs    = (Get-Process).Count
            $s.Gpu = $null; if (-not ($primeira -and $nvsmi)) { try {   # na 1ª volta, a placa NVIDIA já responde o uso pelo nvidia-smi
                $eng = Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop | Where-Object { $_.Name -like '*engtype_3D' }
                $s.Gpu = [math]::Min(100, [int](($eng | Measure-Object UtilizationPercentage -Sum).Sum))
            } catch { $s.Gpu = $null } }
            $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
            $s.DiskTotal = [double]$d.Size; $s.DiskFree = [double]$d.FreeSpace
            $s.Drives = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2 OR DriveType=3' | Where-Object { $_.Size } | ForEach-Object {
                [pscustomobject]@{ L = $_.DeviceID; Nome = "$($_.VolumeName)"; Total = [double]$_.Size; Livre = [double]$_.FreeSpace; Tipo = [int]$_.DriveType; Serial = "$($_.VolumeSerialNumber)" } })
            $it++; $sig = ($s.Drives | ForEach-Object { $_.L }) -join ','
            if (-not $primeira -and ($it % 20 -eq 1 -or $sig -ne $sigAnt)) {   # discos e rede ficam para a 2ª volta
                $sigAnt = $sig; $bus = @{}; $usbL = @()
                try {
                    foreach ($pt in @(Get-Partition -EA SilentlyContinue | Where-Object { $_.DriveLetter -and [int][char]$_.DriveLetter -gt 0 })) {
                        $dk = $pt | Get-Disk -EA SilentlyContinue
                        if ($dk) { $k = "$($pt.DriveLetter):".ToUpper(); $bus[$k] = "$($dk.BusType)"; if ("$($dk.BusType)" -eq 'USB') { $usbL += $k } }
                    }
                } catch {}
                $ssdT = $null
                try { $nd = (Get-Partition -DriveLetter $env:SystemDrive.Substring(0, 1) -EA Stop | Get-Disk -EA Stop).Number; $ssdT = (Get-PhysicalDisk | Where-Object { $_.DeviceId -eq [string]$nd } | Get-StorageReliabilityCounter -EA Stop).Temperature } catch {}
                $link = ''
                try {
                    $na = Get-NetAdapter -Physical -EA Stop | Where-Object Status -eq 'Up' | Sort-Object { [int64]$_.ReceiveLinkSpeed } -Descending | Select-Object -First 1
                    if ($na) { $tipo = if ("$($na.PhysicalMediaType)" -match '802\.11|Wireless' -or $na.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN') { 'Wi-Fi' } else { 'Cabo' }; $link = "$tipo, $($na.LinkSpeed)" }
                } catch {}
            }
            $s.Bus = $bus; $s.Usb = $usbL; $s.SsdTemp = $ssdT; $s.NetLink = $link
            $n = Get-CimInstance Win32_PerfFormattedData_Tcpip_NetworkInterface
            $s.NetDown = [double](($n | Measure-Object BytesReceivedPersec -Sum).Sum)
            $s.NetUp   = [double](($n | Measure-Object BytesSentPersec -Sum).Sum)
            $s.GpuTemp = $null
            if ($nvsmi) {
                $o = & $nvsmi --query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total,power.draw --format=csv,noheader,nounits 2>$null
                if ($o) { $p = ($o | Select-Object -First 1) -split ',\s*'; $s.GpuTemp = [int]$p[0]; $s.Gpu = [int]$p[1]; $s.VramUsed = [double]$p[2] * 1MB; $s.VramTotal = [double]$p[3] * 1MB
                    $nvW = 0.0; if ($p.Count -ge 5 -and [double]::TryParse("$($p[4])".Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$nvW) -and $nvW -gt 0) { $s.GpuWNv = [math]::Round($nvW) } }
            }
            $s.CpuTemp = $null
            if ($acpiOk) {
                try {
                    $t = Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Select-Object -First 1
                    if ($t) { $s.CpuTemp = [math]::Round($t.CurrentTemperature / 10 - 273.15) } else { $acpiOk = $false }
                } catch { $acpiOk = $false }
            }
            $s.CpuClock = $null; $s.CpuWatts = $null; $s.GpuFan = $null; $s.GpuWatts = $null; $s.Fans = @()
            if ($lhm) {
                try {
                    foreach ($hw in $lhm.Hardware) {
                        $hw.Update(); foreach ($sub in $hw.SubHardware) { $sub.Update() }
                        $sens = @($hw.Sensors) + @($hw.SubHardware | ForEach-Object { $_.Sensors })
                        $tipo = "$($hw.HardwareType)"
                        if ($tipo -eq 'Cpu') {
                            $tc = $sens | Where-Object { "$($_.SensorType)" -eq 'Temperature' -and $_.Name -match 'Tctl|Tdie|Package|Core \(Tctl' -and $_.Value } | Select-Object -First 1
                            if ($tc) { $s.CpuTemp = [math]::Round($tc.Value) }
                            $ck = @($sens | Where-Object { "$($_.SensorType)" -eq 'Clock' -and $_.Name -match '^Core' -and $_.Value } | ForEach-Object { $_.Value })
                            if ($ck.Count) { $s.CpuClock = [math]::Round(($ck | Measure-Object -Average).Average) }
                            $pw = $sens | Where-Object { "$($_.SensorType)" -eq 'Power' -and $_.Name -match 'Package' -and $_.Value } | Select-Object -First 1
                            if ($pw) { $s.CpuWatts = [math]::Round($pw.Value) }
                        } elseif ($tipo -match '^Gpu') {
                            $fn = $sens | Where-Object { "$($_.SensorType)" -eq 'Fan' } | Select-Object -First 1
                            if ($fn) { $s.GpuFan = [int]$fn.Value }
                            $gp = $sens | Where-Object { "$($_.SensorType)" -eq 'Power' -and $_.Value } | Select-Object -First 1
                            if ($gp) { $s.GpuWatts = [math]::Round($gp.Value) }
                            if ($null -eq $s.GpuTemp) { $gt = $sens | Where-Object { "$($_.SensorType)" -eq 'Temperature' -and $_.Value } | Select-Object -First 1; if ($gt) { $s.GpuTemp = [math]::Round($gt.Value) } }
                        } else {
                            $s.Fans += @($sens | Where-Object { "$($_.SensorType)" -eq 'Fan' -and $_.Value -gt 0 } | ForEach-Object { @{ N = $_.Name; V = [int]$_.Value } })
                        }
                    }
                } catch {}
            }
            if (-not $s.GpuWatts -and $s.GpuWNv) { $s.GpuWatts = $s.GpuWNv }
            # Sem sensor ACPI (comum em desktop): usa o LibreHardwareMonitor se ele estiver aberto
            if ($null -eq $s.CpuTemp -and $lhmOk) {
                try {
                    $lt = Get-CimInstance -Namespace root/LibreHardwareMonitor -ClassName Sensor -Filter "SensorType='Temperature'" -ErrorAction Stop |
                        Where-Object { $_.Name -match 'Tctl|Tdie|CPU Package|Core \(Tctl' } | Select-Object -First 1
                    if ($lt) { $s.CpuTemp = [math]::Round($lt.Value) }
                } catch { $lhmOk = $false }
            }
            if ($primeira) {
                # 1ª volta: só o essencial (processador, vídeo, memória, temperatura); ping e lista de programas vêm na próxima
                $primeira = $false; $Sync.Stats = $s; $Sync.PrimeiraLeitura = Get-Date; Start-Sleep -Milliseconds 300; continue
            }
            if ($Sync.SemPing) { $s.Ping = $null } else { try { $r = $pg.Send('1.1.1.1', 1000); $s.Ping = if ($r.Status -eq 'Success') { [int]$r.RoundtripTime } else { $null } } catch { $s.Ping = $null } }
            # Programas: memória e % de CPU (diferença do tempo de CPU desde a última leitura)
            $agora = [datetime]::Now; $nCpu = [Environment]::ProcessorCount
            $procs = @(Get-Process | Where-Object { $_.ProcessName -notin 'Memory Compression', 'Idle', 'System', 'Registry', 'Secure System' })
            $lst = foreach ($pr in $procs) {
                $cp = 0; try { $tt = $pr.TotalProcessorTime.TotalMilliseconds; if ($cpuAnt.ContainsKey($pr.Id) -and $tAnt) { $cp = [math]::Round(100 * ($tt - $cpuAnt[$pr.Id]) / (($agora - $tAnt).TotalMilliseconds * $nCpu), 1) }; $cpuAnt[$pr.Id] = $tt } catch {}
                [pscustomobject]@{ Proc = $pr.ProcessName; Pid = $pr.Id; Bytes = [double]$pr.WorkingSet64; Cpu = [math]::Max(0, $cp) }
            }
            $tAnt = $agora
            # junta processos do mesmo programa (Chrome, Edge, Discord abrem vários)
            $grp = $lst | Group-Object Proc | ForEach-Object { [pscustomobject]@{ Proc = $_.Name; Pid = ($_.Group | Sort-Object Bytes -Descending | Select-Object -First 1).Pid; Bytes = ($_.Group | Measure-Object Bytes -Sum).Sum; Cpu = [math]::Round(($_.Group | Measure-Object Cpu -Sum).Sum, 1); Qtd = $_.Count } }
            $nomeDe = {
                param($g)
                if ($g.Pid -eq $me) { return 'ROdin' }
                if ($g.Proc -match '^msedgewebview2$') {
                    if (-not $paiNome.ContainsKey($g.Pid)) { try { $pp = (Get-CimInstance Win32_Process -Filter "ProcessId=$($g.Pid)" -EA Stop).ParentProcessId; $pn = (Get-Process -Id $pp -EA Stop).ProcessName; $paiNome[$g.Pid] = $pn } catch { $paiNome[$g.Pid] = '' } }
                    if ($paiNome[$g.Pid]) { return "Edge WebView (usado pelo $($paiNome[$g.Pid]))" } else { return 'Edge WebView' }
                }
                $amig = @{ msedge = 'Microsoft Edge'; chrome = 'Google Chrome'; firefox = 'Firefox'; explorer = 'Explorador de Arquivos'; Discord = 'Discord'; steam = 'Steam'; steamwebhelper = 'Steam (navegador)'; Spotify = 'Spotify'; Code = 'VS Code'; WhatsApp = 'WhatsApp'; claude = 'Claude'; dwm = 'Janelas do Windows (dwm)'; MsMpEng = 'Antivírus do Windows'; SearchHost = 'Pesquisa do Windows' }
                if ($amig.ContainsKey($g.Proc)) { return $amig[$g.Proc] } else { return $g.Proc }
            }
            $s.TopList = @($grp | Sort-Object Bytes -Descending | Select-Object -First 6 | ForEach-Object { [pscustomobject]@{ Nome = (& $nomeDe $_); Bytes = $_.Bytes; Cpu = $_.Cpu; Pid = $_.Pid; Proc = $_.Proc; Qtd = $_.Qtd } })
            $s.TopCpu = @($grp | Sort-Object Cpu -Descending | Select-Object -First 6 | ForEach-Object { [pscustomobject]@{ Nome = (& $nomeDe $_); Bytes = $_.Bytes; Cpu = $_.Cpu; Pid = $_.Pid; Proc = $_.Proc; Qtd = $_.Qtd } })
            if ($Sync.TopModo -eq 'disk') { try {
                if (-not $ioAnt) { $ioAnt = @{} }; $ioNovo = @{}; $ioLst = @()
                foreach ($w in @(Get-CimInstance Win32_Process -Property ProcessId, Name, ReadTransferCount, WriteTransferCount -EA Stop)) { $tot = [double]$w.ReadTransferCount + [double]$w.WriteTransferCount; $ioNovo[[int]$w.ProcessId] = $tot
                    if ($ioAnt.ContainsKey([int]$w.ProcessId) -and $tIoAnt) { $d = ($tot - $ioAnt[[int]$w.ProcessId]) / [math]::Max(0.5, ($agora - $tIoAnt).TotalSeconds); if ($d -gt 0) { $ioLst += [pscustomobject]@{ Proc = ($w.Name -replace '\.exe$', ''); Pid = [int]$w.ProcessId; Io = $d } } } }
                $ioAnt = $ioNovo; $tIoAnt = $agora
                $s.TopDisco = @($ioLst | Group-Object Proc | ForEach-Object { [pscustomobject]@{ Proc = $_.Name; Pid = ($_.Group | Sort-Object Io -Descending | Select-Object -First 1).Pid; Io = ($_.Group | Measure-Object Io -Sum).Sum; Qtd = $_.Count } } | Sort-Object Io -Descending | Select-Object -First 6 | ForEach-Object {
                    $g = $_; $bb = ($grp | Where-Object { $_.Proc -eq $g.Proc } | Select-Object -First 1); [pscustomobject]@{ Nome = (& $nomeDe $g); Bytes = $(if ($bb) { $bb.Bytes } else { 0 }); Cpu = $(if ($bb) { $bb.Cpu } else { 0 }); Io = $g.Io; Pid = $g.Pid; Proc = $g.Proc; Qtd = $g.Qtd } })
            } catch {} } else { $tIoAnt = $null }
            $s.Top = ($s.TopList | ForEach-Object { '{0,-28} {1,10}' -f $_.Nome, (Fmt $_.Bytes) }) -join "`n"
            $Sync.Stats = $s
        } catch {
            if (-not $errMon) { $errMon = $true; Log "Erro no monitoramento (linha $($_.InvocationInfo.ScriptLineNumber)): $($_.Exception.Message)" }
            if ($s -and $null -ne $s.Cpu -and $s.RamTotal) { $Sync.Stats = $s }
        }
        Start-Sleep -Milliseconds 1500
    }
}
# começa já, em paralelo com a montagem das páginas (antes só começava no fim e a janela esperava)
Start-Task 'Monitoramento em tempo real' $sampler

function Update-Painel {
    try { Update-Saudacao } catch {}
    $s = $Sync.Stats
    if ($s -and $pMeuPC.Visibility -eq 'Visible') { Update-FichaAgora $s }
    if (-not $s -or $pPainel.Visibility -ne 'Visible') { return }
    $rp = [int](100 * [double]$s.RamUsed / [math]::Max(1.0, [double]$s.RamTotal))
    $lv = { param($v, $w, $c) if ($v -ge $c) { 'crit' } elseif ($v -ge $w) { 'warn' } else { 'ok' } }
    $cpuShort = ("$($s.CpuName)" -replace '\s*\d+-Core Processor', '' -replace '\(R\)|\(TM\)|CPU', '' -replace '\s+', ' ').Trim()
    Set-Gauge 'Cpu' ($s.Cpu / 100) "$($s.Cpu)%" 'em uso' $cpuShort (& $lv $s.Cpu 70 90)
    $gi = ("$($s.GpuName)" -replace 'NVIDIA GeForce |AMD Radeon |\(R\)', '').Trim()
    if ($s.VramTotal) { $gi += "`nVRAM $(Fmt $s.VramUsed) / $(Fmt $s.VramTotal)" }
    if ($null -ne $s.Gpu) { Set-Gauge 'Gpu' ($s.Gpu / 100) "$($s.Gpu)%" 'em uso' $gi (& $lv $s.Gpu 85 97) } else { Set-Gauge 'Gpu' 0 'N/D' '' $gi 'ok' }
    Set-Gauge 'Ram' ($rp / 100) "$rp%" '' "$(Fmt $s.RamUsed) de $(Fmt $s.RamTotal)" (& $lv $rp 75 90)
    # Detalhes e mini gráfico dentro de cada cartão
    $script:G.Cpu.Unit.Text = if ($s.CpuTemp) { "$($s.CpuTemp) °C" } else { '' }
    $script:G.Gpu.Unit.Text = if ($s.GpuTemp) { "$($s.GpuTemp) °C" } else { '' }
    foreach ($gk in @('Cpu', 'Gpu', 'Ram')) { $script:G[$gk].Unit.Visibility = if ($script:G[$gk].Unit.Text) { 'Visible' } else { 'Collapsed' } }
    $script:G.Cpu.Det.Text = (@($(if ($s.CpuClock) { '{0:N2} GHz' -f ($s.CpuClock / 1000) }), $(if ($s.CpuWatts) { "$($s.CpuWatts) W" })) | Where-Object { $_ }) -join '  ·  '
    $script:G.Gpu.Det.Text = (@($(if ($null -ne $s.GpuFan) { if ($s.GpuFan -eq 0) { 'ventoinha parada' } else { "ventoinha $($s.GpuFan) rpm" } }), $(if ($s.GpuWatts) { "$($s.GpuWatts) W" })) | Where-Object { $_ }) -join '  ·  '
    if ($script:Montar.Contains('hw') -and $script:HwAs.IsCompleted) { Invoke-Montar 'hw' }   # lido em segundo plano na abertura
    $rv = if ($script:RamVel) { $script:RamVel } else { @($null, $null) }
    $script:G.Ram.Det.Text = "livre $(Fmt ($s.RamTotal - $s.RamUsed))" + $(if ($rv[0]) { "  ·  $($rv[0]) MT/s" } else { '' })
    $script:G.Ram.Det.Foreground = if ($rv[0] -and $rv[1] -and $rv[0] -lt $rv[1] - 50) { Brush '#FCE100' } else { Brush '#C8C8D0' }
    foreach ($gk in 'Cpu', 'Gpu') { $tp = $s["${gk}Temp"]; if ($tp) { Set-GaugeTag $gk $(if ($tp -ge 85) { 'quente' } elseif ($tp -ge 75) { 'morno' } else { 'normal' }) (& $lv $tp 75 85) } else { Set-GaugeTag $gk '' '' } }
    Set-GaugeTag 'Ram' $(if ($rp -ge 90) { 'cheia' } elseif ($rp -ge 75) { 'alta' } else { 'normal' }) (& $lv $rp 75 90)
    if (-not $script:Montar.Contains('hw') -and ($script:tick % 20 -eq 0 -or -not $script:AtencaoFeito)) { $script:AtencaoFeito = $true; Update-Atencao $s }
    Set-TempRow 'Cpu' $s.CpuTemp 75 85; Set-TempRow 'Gpu' $s.GpuTemp 75 85; Set-TempRow 'Ssd' $s.SsdTemp 60 70
    try { Set-FanRow $s } catch {}
    try { $rLiveTemp.Text = if ($s.CpuTemp) { ' Temp. do processador' } else { ' Temp. da placa de vídeo' } } catch {}
    $script:TempNota.Visibility = if ($null -eq $s.CpuTemp) { 'Visible' } else { 'Collapsed' }
    $tNet.Text = "↓ $(Fmt $s.NetDown)/s   ↑ $(Fmt $s.NetUp)/s"
    $tNetInfo.Text = if ($Sync.SemPing) { 'Ping: desligado' } elseif ($null -ne $s.Ping) { "Ping $($s.Ping) ms" } elseif ($null -eq $s.TopList) { 'Ping: medindo...' } else { 'Ping: sem resposta' }
    $tNetLink.Text = if ($s.NetLink) { "·  $($s.NetLink)" } else { '' }
    Update-Drives $s
    $u = $s.Uptime
    $ut = if ($u.TotalDays -ge 1) { '{0} dia(s) e {1} h' -f [int][math]::Floor($u.TotalDays), $u.Hours } elseif ($u.TotalHours -ge 1) { '{0} h {1:00} min' -f $u.Hours, $u.Minutes } else { '{0} min' -f $u.Minutes }
    $tPcName.Text = "$env:COMPUTERNAME  ·  ligado há $ut" + $(if ($s.Procs) { "  ·  $($s.Procs) processos" } else { '' })
    Update-Top $s
    if ($script:tick % 30 -eq 0 -or -not $script:Mon) { Update-Monitor }
}

$script:TopModo = 'mem'
function Update-Top($s) {
    $spTop.Children.Clear()
    $lst = if ($script:TopModo -eq 'cpu') { @($s.TopCpu) } elseif ($script:TopModo -eq 'disk') { @($s.TopDisco) } else { @($s.TopList) }
    $tTopTitulo.Text = if ($script:TopModo -eq 'cpu') { 'O que mais usa o processador' } elseif ($script:TopModo -eq 'disk') { 'O que mais usa o disco' } else { 'O que mais usa memória' }
    foreach ($x in @(@($btnTopMem, 'mem'), @($btnTopCpu, 'cpu'), @($btnTopDisco, 'disk'))) { if ($script:TopModo -eq $x[1]) { $x[0].ClearValue([Windows.FrameworkElement]::StyleProperty) } else { $x[0].Style = $win.FindResource('Ghost') } }
    if (-not $lst.Count) { if ($script:TopModo -eq 'disk') { $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Medindo... (nenhum programa usando o disco agora)'; $t.Foreground = Brush '#9A9AA5'; [void]$spTop.Children.Add($t) }; return }
    $max = if ($script:TopModo -eq 'cpu') { [math]::Max(1, [double]$lst[0].Cpu) } elseif ($script:TopModo -eq 'disk') { [math]::Max(1, [double]$lst[0].Io) } else { [math]::Max(1, [double]$lst[0].Bytes) }
    foreach ($p in $lst) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,3,0,3'
        foreach ($w in @(1, 'Star'), @(74, 'Pixel'), @(66, 'Pixel'), @(48, 'Pixel')) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = New-Object Windows.GridLength $w[0], $w[1]; $g.ColumnDefinitions.Add($c) }
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $p.Nome + $(if ($p.Qtd -gt 1) { "  ($($p.Qtd))" } else { '' }); $n.ToolTip = $n.Text; $n.TextTrimming = 'CharacterEllipsis'; $n.VerticalAlignment = 'Center'; $n.Margin = '0,0,12,0'
        $vv = if ($script:TopModo -eq 'cpu') { [double]$p.Cpu } elseif ($script:TopModo -eq 'disk') { [double]$p.Io } else { [double]$p.Bytes }
        $b = New-Object Windows.Controls.ProgressBar; $b.Maximum = 100; $b.Value = 100 * $vv / $max; $b.Height = 4; $b.Margin = '0,3,12,0'; $b.Foreground = Brush $AccentHex   # a barra fica embaixo do nome
        $vm = New-Object Windows.Controls.TextBlock; $vm.Text = (Fmt $p.Bytes); $vm.TextAlignment = 'Right'; $vm.VerticalAlignment = 'Center'; $vm.Foreground = Brush $(if ($script:TopModo -eq 'mem') { '#FFFFFF' } else { '#B9B9C2' })
        $vc = New-Object Windows.Controls.TextBlock; $vc.Text = $(if ($script:TopModo -eq 'disk') { "$(Fmt $p.Io)/s" } else { '{0:N0}%' -f $p.Cpu }); $vc.TextAlignment = 'Right'; $vc.VerticalAlignment = 'Center'; $vc.Foreground = Brush $(if ($script:TopModo -eq 'mem') { '#B9B9C2' } else { '#FFFFFF' })
        $bf = New-Object Windows.Controls.TextBlock; $bf.VerticalAlignment = 'Center'; $bf.TextAlignment = 'Right'
        if ($p.Nome -ne 'ROdin' -and $p.Proc -notin @('explorer', 'dwm', 'csrss', 'winlogon', 'svchost', 'MsMpEng', 'lsass', 'services')) {
            $bf.Text = 'Fechar'; $bf.Foreground = Brush '#FF99A4'; $bf.Cursor = 'Hand'; $bf.FontSize = 12; $bf.Tag = $p
            $bf.Add_MouseLeftButtonUp({ param($x) $pp = $x.Tag; if (Confirm "Fechar $($pp.Nome)? O que não estiver salvo nele será perdido." -Titulo 'Fechar programa' -Botao 'Fechar') { Get-Process -Name $pp.Proc -EA SilentlyContinue | Stop-Process -Force -EA SilentlyContinue; Log "Fechado: $($pp.Nome)" } })
        }
        $nb = New-Object Windows.Controls.StackPanel; [void]$nb.Children.Add($n); [void]$nb.Children.Add($b); [Windows.Controls.Grid]::SetColumn($vm, 1); [Windows.Controls.Grid]::SetColumn($vc, 2); [Windows.Controls.Grid]::SetColumn($bf, 3)
        [void]$g.Children.Add($nb); [void]$g.Children.Add($vm); [void]$g.Children.Add($vc); [void]$g.Children.Add($bf); [void]$spTop.Children.Add($g)
    }
}
$btnTopMem.Add_Click({ $script:TopModo = 'mem'; $Sync.TopModo = 'mem'; if ($Sync.Stats) { Update-Top $Sync.Stats } })
$btnTopCpu.Add_Click({ $script:TopModo = 'cpu'; $Sync.TopModo = 'cpu'; if ($Sync.Stats) { Update-Top $Sync.Stats } })
$btnTopDisco.Add_Click({ $script:TopModo = 'disk'; $Sync.TopModo = 'disk'; if ($Sync.Stats) { Update-Top $Sync.Stats } })

# Unidades no Painel: só reconstrói a lista quando algo muda
function Update-Drives($s) {
    $lst = @($s.Drives | Sort-Object L)
    $sig = ($lst | ForEach-Object { '{0}{1:N0}' -f $_.L, ($_.Livre / 1GB) }) -join '|'
    $sig += '#' + (@($s.Usb) -join ',') + '#' + (@($s.Bus.Keys).Count)
    if ($sig -eq $script:DrivesSig) { return }; $script:DrivesSig = $sig
    $spDrives.Children.Clear()
    foreach ($d in $lst) {
        $ext = ($d.Tipo -eq 2 -or @($s.Usb) -contains $d.L)
        $bus = "$($s.Bus[$d.L])"; $bus = switch ($bus) { 'USB' { 'USB' } 'NVMe' { 'NVMe' } 'SATA' { 'SATA' } 'SD' { 'cartão SD' } default { $(if ($d.Tipo -eq 2) { 'removível' } else { '' }) } }
        $pc = if ($d.Total) { [int](100 * ($d.Total - $d.Livre) / $d.Total) } else { 0 }
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,2,0,0'
        if ($ext) {
            $bt = New-Object Windows.Controls.Button; $bt.Content = 'Ejetar'; $bt.Style = $win.FindResource('Ghost'); $bt.FontSize = 11; $bt.Padding = '8,1'; $bt.Margin = '6,0,0,0'; $bt.Tag = $d.L
            $bt.Add_Click({ param($o) Eject-Drive $o.Tag })
            [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$dp.Children.Add($bt)
        }
        $pt = New-Object Windows.Controls.TextBlock; $pt.Text = "$pc%"; $pt.Foreground = Brush '#C5C5C5'; $pt.VerticalAlignment = 'Center'
        [Windows.Controls.DockPanel]::SetDock($pt, 'Right'); [void]$dp.Children.Add($pt)
        $nm = New-Object Windows.Controls.TextBlock; $nm.TextTrimming = 'CharacterEllipsis'; $nm.VerticalAlignment = 'Center'
        $nm.Text = "$($d.L)  " + $(if ($d.Nome) { $d.Nome } else { 'Disco local' }) + $(if ($bus) { "  ·  $bus" } else { '' })
        $nm.ToolTip = "$(Fmt $d.Livre) livres de $(Fmt $d.Total)"
        [void]$dp.Children.Add($nm)
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Maximum = 100; $pb.Value = $pc; $pb.Height = 5; $pb.Margin = '0,3,0,6'
        $pb.Foreground = if ($pc -ge 90) { Brush '#FF99A4' } elseif ($pc -ge 80) { Brush '#FCE100' } else { Brush '#4F8CFF' }
        [void]$spDrives.Children.Add($dp); [void]$spDrives.Children.Add($pb)
    }
}

function Eject-Drive([string]$l) {
    try {
        $sh = New-Object -ComObject Shell.Application
        $item = $sh.Namespace(17).ParseName("$l\")
        if (-not $item) { throw 'unidade não encontrada' }
        $item.InvokeVerb('Eject')
        Log "Ejetando $l ... Quando a unidade sumir da lista, pode remover com segurança."
    } catch { Log "Não foi possível ejetar ${l}: $($_.Exception.Message). Feche os arquivos abertos nela e tente de novo." }
}

# Aviso quando um pen drive ou HD externo é conectado (roda em qualquer página)
function Check-Usb {
    $s = $Sync.Stats; if (-not $s -or $null -eq $s.Drives) { return }
    $ext = @($s.Drives | Where-Object { $_.Tipo -eq 2 -or @($s.Usb) -contains $_.L })
    $atual = @($ext | ForEach-Object { $_.L })
    if ($null -eq $script:UsbConhecidos) { $script:UsbConhecidos = $atual; return }
    $novos = @($ext | Where-Object { $script:UsbConhecidos -notcontains $_.L })
    if ($novos.Count) {
        $d = $novos[0]; $script:UsbAtual = $d.L
        $tipo = if ($d.Tipo -eq 2) { 'Pen drive' } else { 'HD externo' }
        $nm = if ($d.Nome) { "$($d.Nome) " } else { '' }
        $rUsb.Text = "  $tipo conectado: $nm($($d.L)), $(Fmt $d.Livre) livres de $(Fmt $d.Total)"
        $bdUsb.Visibility = 'Visible'
        $auto = @($script:Cfg.AutoBackups) | Where-Object { $_ -and $d.Serial -and $_.Serial -eq $d.Serial } | Select-Object -First 1
        if ($auto -and -not $script:CopRodando) {
            Notify 'Backup automático iniciado' "$nm($($d.L)) para $($auto.Dest)"
            Start-Copia $false "$($d.L)" "$($auto.Dest)" ([bool]$auto.Mir) $true
        } else { Notify "$tipo conectado" "$nm($($d.L))" }
    }
    if ($script:UsbAtual -and $atual -notcontains $script:UsbAtual) { $bdUsb.Visibility = 'Collapsed'; $script:UsbAtual = $null }
    $script:UsbConhecidos = $atual
}
# fim: Painel

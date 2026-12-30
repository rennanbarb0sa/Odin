# ROdin - Meu PC: peças, sistema e saúde.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= MEU PC
$jobInfo = {
    $sb = New-Object System.Text.StringBuilder
    function L($t) { [void]$sb.AppendLine($t) }
    $tips = New-Object System.Collections.ArrayList
    $os = Get-CimInstance Win32_OperatingSystem
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $cs = Get-CimInstance Win32_ComputerSystem
    L "== WINDOWS =="
    L ("{0} {1} (build {2}.{3})" -f $os.Caption, $cv.DisplayVersion, $cv.CurrentBuild, $cv.UBR)
    L ("Instalado em: {0:dd/MM/yyyy}   Computador: {1}   Usuário: {2}" -f $os.InstallDate, $env:COMPUTERNAME, $env:USERNAME)
    try {
        $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -EA Stop | Select-Object -First 1
        L ("Ativação: {0}" -f $(if ($lic.LicenseStatus -eq 1) { 'Ativado' } else { 'NÃO ativado' }))
    } catch {}
    L ""
    $bb = Get-CimInstance Win32_BaseBoard; $bios = Get-CimInstance Win32_BIOS
    L "== PLACA-MÃE =="
    L ("{0} {1}   BIOS {2} ({3:dd/MM/yyyy})" -f $bb.Manufacturer, $bb.Product, $bios.SMBIOSBIOSVersion, $bios.ReleaseDate)
    L ""
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    L "== PROCESSADOR =="
    L ("{0}`n{1} núcleos / {2} threads   até {3} MHz" -f $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors, $cpu.MaxClockSpeed)
    L ""
    $mem = @(Get-CimInstance Win32_PhysicalMemory)
    L ("== MEMÓRIA RAM == {0}" -f (Fmt $cs.TotalPhysicalMemory))
    foreach ($m in $mem) { L ("  {0}: {1}  {2} MT/s (rodando a {3})  {4} {5}" -f $m.DeviceLocator, (Fmt $m.Capacity), $m.Speed, $m.ConfiguredClockSpeed, $m.Manufacturer, "$($m.PartNumber)".Trim()) }
    if ($mem | Where-Object { $_.ConfiguredClockSpeed -and $_.ConfiguredClockSpeed -lt $_.Speed }) { [void]$tips.Add('A RAM está abaixo da velocidade nominal: ative o perfil XMP/EXPO na BIOS (ganho real de FPS em CPUs AMD).') }
    if ($mem.Count -eq 1) { [void]$tips.Add('Só um pente de RAM: com dois iguais você ganha dual channel e mais FPS.') }
    L ""
    L "== PLACA DE VÍDEO =="
    foreach ($g in Get-CimInstance Win32_VideoController) {
        L ("{0}   driver {1} ({2:dd/MM/yyyy})" -f $g.Name, $g.DriverVersion, $g.DriverDate)
        if ($g.CurrentHorizontalResolution) {
            L ("  Tela: {0}x{1} @ {2} Hz" -f $g.CurrentHorizontalResolution, $g.CurrentVerticalResolution, $g.CurrentRefreshRate)
            if ($g.CurrentRefreshRate -le 60) { [void]$tips.Add("Monitor a $($g.CurrentRefreshRate) Hz: se o seu monitor suporta mais (144/165 Hz), ajuste em Configurações > Vídeo > Vídeo avançado.") }
        }
    }
    Get-ChildItem 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -EA SilentlyContinue | ForEach-Object {
        $p = Get-ItemProperty $_.PSPath -EA SilentlyContinue
        if ($p.'HardwareInformation.qwMemorySize') { L ("  VRAM {0}: {1}" -f $p.DriverDesc, (Fmt $p.'HardwareInformation.qwMemorySize')) }
    }
    L ""
    L "== DISCOS =="
    foreach ($ld in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3') { L ("  {0} {1} livres de {2}" -f $ld.DeviceID, (Fmt $ld.FreeSpace), (Fmt $ld.Size)) }
    L ""
    L "== REDE =="
    foreach ($a in Get-NetAdapter -Physical -EA SilentlyContinue | Where-Object Status -eq 'Up') { L ("  {0} ({1})  {2}" -f $a.Name, $a.InterfaceDescription, $a.LinkSpeed) }
    if (Get-NetAdapter -Physical -EA SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.MediaType -match '802.11|Wireless' }) { [void]$tips.Add('Você está no Wi-Fi: para jogar online, cabo de rede dá ping mais estável.') }
    L ""
    L "== AJUSTES DE JOGO =="
    L ("  Plano de energia: {0}" -f (((powercfg /getactivescheme) -join ' ') -replace '^.*?\(|\)\s*$', ''))
    $hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -EA SilentlyContinue).HwSchMode
    L ("  Agendamento de GPU por hardware: {0}" -f $(if ($hags -eq 2) { 'ligado' } else { 'desligado' }))
    $gm = (Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -EA SilentlyContinue).AutoGameModeEnabled
    L ("  Modo de Jogo: {0}" -f $(if ($gm -eq 0) { 'desligado' } else { 'ligado' }))
    L ""
    $bat = Get-CimInstance Win32_Battery -EA SilentlyContinue | Select-Object -First 1
    if ($bat) {
        L "== BATERIA (notebook) =="
        try {
            $dc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -EA Stop | Select-Object -First 1).DesignedCapacity
            $fc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -EA Stop | Select-Object -First 1).FullChargedCapacity
            if ($dc -and $fc) { $hp = [math]::Round(100 * $fc / $dc); L ("  Saúde: {0}% (carga total hoje {1:N0} mWh de {2:N0} mWh de fábrica)" -f $hp, $fc, $dc); if ($hp -lt 70) { [void]$tips.Add("A bateria está com $hp% da capacidade original: perto da hora de trocar.") } }
            $cy = (Get-CimInstance -Namespace root/wmi -ClassName BatteryCycleCount -EA SilentlyContinue | Select-Object -First 1).CycleCount; if ($cy) { L "  Ciclos de carga: $cy" }
        } catch {}
        L ("  Carga agora: {0}%  ·  {1}" -f $bat.EstimatedChargeRemaining, $(if ($bat.BatteryStatus -eq 2) { 'na tomada' } else { 'na bateria' }))
        L ""
    }
    L "== DICAS =="
    if ($tips.Count) { foreach ($t in $tips) { L "  • $t" } } else { L "  • Nenhuma dica no momento." }
    Send 'Info' $sb.ToString()

    $disks = foreach ($pd in Get-PhysicalDisk) {
        $rc = $pd | Get-StorageReliabilityCounter -EA SilentlyContinue
        [pscustomobject]@{
            Nome = $pd.FriendlyName; Tipo = "$($pd.MediaType) $($pd.BusType)"; Tamanho = (Fmt $pd.Size)
            Saude = $(switch ("$($pd.HealthStatus)") { 'Healthy' { 'Saudável' } 'Warning' { 'ATENÇÃO' } 'Unhealthy' { 'RUIM' } default { "$($pd.HealthStatus)" } })
            Temp = $(if ($rc.Temperature) { "$($rc.Temperature)°C" } else { '-' })
            Desgaste = $(if ($null -ne $rc.Wear) { "$($rc.Wear)%" } else { '-' })
            Horas = $(if ($rc.PowerOnHours) { "$($rc.PowerOnHours) h" } else { '-' })
        }
    }
    Send 'Disks' @($disks)
}
$jobFicha = {
    $f = @{}
    $os = Get-CimInstance Win32_OperatingSystem; $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'; $cs = Get-CimInstance Win32_ComputerSystem
    $f.Pc = $env:COMPUTERNAME; $f.Tipo = if ($cs.PCSystemType -eq 2) { 'Notebook' } else { 'Desktop' }
    $f.Win = ("{0} {1}" -f ($os.Caption -replace '^Microsoft\s+', ''), $cv.DisplayVersion).Trim(); $f.Build = "$($cv.CurrentBuild).$($cv.UBR)"; $f.Instalado = $os.InstallDate.ToString('dd/MM/yyyy')
    try { $lic = Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'" -EA Stop | Select-Object -First 1; $f.Ativado = ($lic.LicenseStatus -eq 1) } catch { $f.Ativado = $null }
    try { $tp = Get-Tpm -EA Stop; $f.Tpm = [bool]$tp.TpmPresent } catch { $f.Tpm = $null }
    try { $f.SecureBoot = [bool](Confirm-SecureBootUEFI -EA Stop) } catch { $f.SecureBoot = $null }
    $f.WinVer = "$($cv.DisplayVersion)"; $f.BuildN = [int]$cv.CurrentBuild; $f.Caption = "$($os.Caption)"
    try { $f.TpmVer = ("$((Get-CimInstance -Namespace root/cimv2/Security/MicrosoftTpm -ClassName Win32_Tpm -EA Stop).SpecVersion)" -split ',')[0].Trim() } catch {}
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $f.Cpu = ($cpu.Name -replace '\(R\)|\(TM\)|CPU|\s+\d+-Core Processor', '' -replace '\s+', ' ').Trim(); $f.CpuInfo = "$($cpu.NumberOfCores) núcleos · $($cpu.NumberOfLogicalProcessors) threads · até $([math]::Round($cpu.MaxClockSpeed / 1000, 1)) GHz"
    $f.Nuc = [int]$cpu.NumberOfCores; $f.Thr = [int]$cpu.NumberOfLogicalProcessors; $f.Ghz = [math]::Round($cpu.MaxClockSpeed / 1000, 1)
    if ($env:PROCESSOR_ARCHITECTURE -eq 'AMD64') { $smi = "$env:SystemRoot\System32\nvidia-smi.exe"; if (Test-Path -LiteralPath $smi) { try { $f.Bar1 = (& $smi -q -d MEMORY 2>$null) -join "`n" } catch {} } }
    $g = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Remote|Virtual|Meta' } | Select-Object -First 1
    $f.Gpu = "$($g.Name)"; $vr = 0
    Get-ChildItem 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -EA SilentlyContinue | ForEach-Object { $p = Get-ItemProperty $_.PSPath -EA SilentlyContinue; if ($p.'HardwareInformation.qwMemorySize' -and $p.DriverDesc -eq $g.Name) { $vr = [double]$p.'HardwareInformation.qwMemorySize' } }
    $f.GpuInfo = $(if ($vr) { "$([math]::Round($vr / 1GB)) GB de VRAM" } else { '' }); $f.GpuDriver = "$($g.DriverVersion)"; $f.GpuDriverData = $(if ($g.DriverDate) { $g.DriverDate.ToString('dd/MM/yyyy') } else { '' })
    $bb = Get-CimInstance Win32_BaseBoard; $bi = Get-CimInstance Win32_BIOS
    $f.Placa = ("$($bb.Manufacturer) $($bb.Product)" -replace 'Micro-Star International Co\., Ltd\.', 'MSI' -replace 'ASUSTeK COMPUTER INC\.', 'ASUS' -replace 'Gigabyte Technology Co\., Ltd\.', 'Gigabyte').Trim()
    $f.Bios = "$($bi.SMBIOSBIOSVersion)"; $f.BiosData = $bi.ReleaseDate; $f.BiosAnos = [math]::Round(((Get-Date) - $bi.ReleaseDate).TotalDays / 365, 1)
    $mem = @(Get-CimInstance Win32_PhysicalMemory); $arr = Get-CimInstance Win32_PhysicalMemoryArray -EA SilentlyContinue | Select-Object -First 1
    $tipo = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }[[int]$mem[0].SMBIOSMemoryType]
    $f.Ram = "$([math]::Round($cs.TotalPhysicalMemory / 1GB)) GB" + $(if ($tipo) { " · $tipo" } else { '' })
    $f.Slots = [int]$arr.MemoryDevices; $f.Pentes = @($mem | ForEach-Object { @{ Local = "$($_.DeviceLocator)"; Gb = [math]::Round($_.Capacity / 1GB) } })
    $mx = if ($arr.MaxCapacityEx) { [double]$arr.MaxCapacityEx * 1KB } elseif ($arr.MaxCapacity) { [double]$arr.MaxCapacity * 1KB } else { 0 }; $f.RamMax = $(if ($mx) { "$([math]::Round($mx / 1GB)) GB" } else { '' })
    $f.RamVel = [int]($mem | Measure-Object ConfiguredClockSpeed -Minimum).Minimum; $f.RamNom = [int]($mem | Measure-Object Speed -Maximum).Maximum
    $f.Discos = @(Get-PhysicalDisk -EA SilentlyContinue | ForEach-Object { @{ Nome = "$($_.FriendlyName)"; Tam = [double]$_.Size; Tipo = $(if ("$($_.BusType)" -eq 'NVMe') { 'NVMe' } elseif ("$($_.MediaType)" -eq 'HDD') { 'HD' } else { "$($_.BusType) SSD" }); Saude = "$($_.HealthStatus)" } })
    # letra de cada unidade com o tipo e a saúde do disco onde ela está
    $mapa = @{}; try { foreach ($pd in @(Get-PhysicalDisk -EA Stop)) { foreach ($pt in @(Get-Partition -DiskNumber $pd.DeviceId -EA SilentlyContinue | Where-Object { $_.DriveLetter -match '[A-Z]' })) { $mapa["$($pt.DriveLetter):"] = @{ Tipo = $(if ("$($pd.BusType)" -in 'NVMe', 'USB') { "$($pd.BusType)" } elseif ("$($pd.MediaType)" -eq 'HDD') { 'HD' } else { 'SSD' }); Saude = "$($pd.HealthStatus)" } } } } catch {}
    $f.Vols = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -EA SilentlyContinue | Where-Object { $_.Size } | ForEach-Object { @{ L = $_.DeviceID; Nome = "$($_.VolumeName)"; Tam = [double]$_.Size; Livre = [double]$_.FreeSpace; Tipo = "$($mapa[$_.DeviceID].Tipo)"; Saude = "$($mapa[$_.DeviceID].Saude)" } })
    $na = Get-NetAdapter -Physical -EA SilentlyContinue | Where-Object Status -eq 'Up' | Select-Object -First 1
    $f.Rede = $(if ($na) { "$(if ($na.MediaType -match '802.11|Wireless' -or $na.Name -match 'Wi-?Fi') { 'Wi-Fi' } else { 'Cabo' }) · $($na.LinkSpeed)" } else { 'sem conexão' }); $f.RedeNome = "$($na.InterfaceDescription)"
    $bat = Get-CimInstance Win32_Battery -EA SilentlyContinue | Select-Object -First 1
    if ($bat) { try { $dc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -EA Stop | Select-Object -First 1).DesignedCapacity; $fc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -EA Stop | Select-Object -First 1).FullChargedCapacity; if ($dc -and $fc) { $f.Bateria = [math]::Round(100 * $fc / $dc) } } catch {} }
    Send 'Ficha' $f
}
# >>> ficha
# Até quando esta versão do Windows recebe atualizações (datas da Microsoft). Versão que não está na lista: não afirma nada
function Get-WinSuporte([string]$Ver, [int]$Build, [string]$Nome, [datetime]$Hoje) {
    if ($Nome -match 'LTSC|LTSB|Server' -or -not $Ver) { return $null }
    $emp = $Nome -match 'Enterprise|Education|Educação|Empresa'
    $d = if ($Build -lt 22000) { if ($Ver -eq '22H2') { '2025-10-14' } } else { switch ($Ver) { '22H2' { if ($emp) { '2025-10-14' } else { '2024-10-08' } } '23H2' { if ($emp) { '2026-11-10' } else { '2025-11-11' } } '24H2' { if ($emp) { '2027-10-12' } else { '2026-10-13' } } '25H2' { if ($emp) { '2028-10-10' } else { '2027-10-12' } } } }
    if (-not $d) { return $null }
    $dt = [datetime]::ParseExact($d, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture); @{ Ate = $dt; Ok = ($Hoje.Date -le $dt) }
}
# Resizable BAR pela placa NVIDIA: desligado, a janela BAR1 tem 256 MB; ligado, tem o tamanho da memória da placa
function Get-Rebar([string]$T) { if ($T -match 'BAR1 Memory Usage\s+Total\s+:\s+(\d+) MiB') { [int]$matches[1] -gt 256 } else { $null } }
# O que vale melhorar: só o que foi lido de verdade neste PC. S = 'fazer' (vale fazer) ou 'opc' (opcional)
function Get-FichaMelhorias($F, $Sup, $Rebar, $Mon) {
    foreach ($d in @($F.Discos | Where-Object { $_ -and $_.Saude -and $_.Saude -notin 'Healthy', 'Unknown' })) { @{ Id = 'disco'; S = 'fazer'; T = "O Windows avisa problema no disco $($d.Nome). Faça um backup logo." } }
    $c = $F.Vols | Where-Object { $_.L -eq 'C:' } | Select-Object -First 1
    if ($c -and $c.Tam) { $lv = 100 * $c.Livre / $c.Tam; $us = [int][math]::Round(100 - $lv); if ($lv -lt 15) { @{ Id = 'limpeza'; S = $(if ($lv -lt 10) { 'fazer' } else { 'opc' }); T = "Disco C: com $us% de uso. Com menos de 10% livre, o Windows fica lento." } } }
    if ($Sup -and -not $Sup.Ok) { @{ Id = 'windows'; S = 'fazer'; T = "Esta versão do Windows ($($F.WinVer)) parou de receber atualizações de segurança em $($Sup.Ate.ToString('MM/yyyy')). Instale a versão mais nova." } }
    if ($F.RamVel -and $F.RamNom -and $F.RamVel -lt $F.RamNom - 50) { @{ Id = 'ram'; S = 'fazer'; T = "A RAM está a $($F.RamVel) MT/s, mas aceita $($F.RamNom). Ligar o perfil EXPO/XMP na BIOS dá mais FPS de graça." } }
    if ($Mon -and $Mon.Max -gt $Mon.Hz + 1) { @{ Id = 'monitor'; S = 'fazer'; T = "O monitor está a $($Mon.Hz) Hz, mas aceita $($Mon.Max) Hz." } }
    if ($F.Ativado -eq $false) { @{ Id = 'ativar'; S = 'fazer'; T = 'O Windows não está ativado.' } }
    if (@($F.Pentes | Where-Object { $_ }).Count -eq 1) { @{ Id = 'pente'; S = 'opc'; T = 'Só um pente de RAM. Com dois iguais (dual channel) você ganha FPS.' } }
    if ($Rebar -eq $false) { @{ Id = 'rebar'; S = 'opc'; T = 'O Resizable BAR está desligado. Ligar na BIOS dá mais FPS em alguns jogos.' } }
    if ($F.SecureBoot -eq $false) { @{ Id = 'secure'; S = 'opc'; T = 'A Inicialização segura está desligada. Alguns jogos com proteção contra trapaça só abrem com ela ligada.' } }
    if ($F.BiosAnos -gt 2 -and $F.BiosData) { @{ Id = 'bios'; S = 'opc'; T = "BIOS de $(([datetime]$F.BiosData).ToString('yyyy')). Vale ver no site da fabricante se há uma mais nova." } }
}
# >>> ficha-fim
$script:FichaAgora = @{}
function New-FichaCard([string]$ic, [string]$tit, [string]$val, $linhas, [string]$link, [string]$alvo) {
    $bd = New-Object Windows.Controls.Border; $bd.Style = $win.FindResource('Card'); $bd.Margin = '0,0,12,12'
    $sp = New-Object Windows.Controls.StackPanel; $h = New-Object Windows.Controls.DockPanel; $h.Margin = '0,0,0,8'
    $q = New-Object Windows.Controls.Border; $q.Width = 36; $q.Height = 36; $q.CornerRadius = 10; $q.Background = Brush $AccentSel; $q.Margin = '0,0,12,0'; $q.VerticalAlignment = 'Top'
    $g = New-Object Windows.Controls.TextBlock; $g.Text = [string][char][Convert]::ToInt32($ic, 16); $g.FontFamily = $win.FindResource('Icons'); $g.FontSize = 17; $g.Foreground = Brush $AccentHex; $g.HorizontalAlignment = 'Center'; $g.VerticalAlignment = 'Center'; $q.Child = $g; [void]$h.Children.Add($q)
    $sv = New-Object Windows.Controls.StackPanel; $a = New-Object Windows.Controls.TextBlock; $a.Text = $tit; $a.Foreground = Brush '#9A9AA5'; $a.FontSize = 12.5; [void]$sv.Children.Add($a)
    $v = New-Object Windows.Controls.TextBlock; $v.Text = $val; $v.FontSize = 16; $v.FontWeight = 'SemiBold'; $v.TextWrapping = 'Wrap'; [void]$sv.Children.Add($v); [void]$h.Children.Add($sv); [void]$sp.Children.Add($h)
    foreach ($l in $linhas) { if ($null -eq $l) { continue }
        if ($l -is [Windows.UIElement]) { [void]$sp.Children.Add($l); continue }
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,3,0,3'
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $l[0]; $a.FontSize = 13; $a.Foreground = Brush '#9A9AA5'; $a.Margin = '0,0,12,0'; $a.VerticalAlignment = 'Top'; [void]$dp.Children.Add($a)
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $l[1]; $b.FontSize = 13; $b.TextAlignment = 'Right'; $b.TextWrapping = 'Wrap'; if ($l[2]) { $b.Foreground = Brush $l[2] }; if ($l[3]) { $script:FichaAgora[$l[3]] = $b }; [void]$dp.Children.Add($b); [void]$sp.Children.Add($dp) }
    if ($link) { $lk = New-Object Windows.Controls.TextBlock; $lk.Text = "$link ›"; $lk.Foreground = Brush $AccentHex; $lk.FontSize = 13; $lk.Margin = '0,6,0,0'; $lk.Cursor = 'Hand'; $lk.Tag = $alvo; $lk.Add_MouseLeftButtonUp({ param($s) Go-Page $s.Tag }); [void]$sp.Children.Add($lk) }
    $bd.Child = $sp; [void]$ugFicha.Children.Add($bd)
}
# uso e temperatura de agora nos cartões do processador e da placa (atualiza com a página aberta)
function Update-FichaAgora($s) {
    foreach ($k in 'Cpu', 'Gpu') { $b = $script:FichaAgora[$k]; if (-not $b) { continue }; $b.Text = (@($(if ($null -ne $s.$k) { "$($s.$k)% de uso" }), $(if ($s["${k}Temp"]) { "$($s["${k}Temp"]) °C" })) | Where-Object { $_ }) -join '  ·  '; if (-not $b.Text) { $b.Text = '--' } }
}
$script:FichaAcoes = @{
    disco = @('Abrir Discos', { Go-Page 'pDiscos' }); limpeza = @('Abrir Limpeza', { Go-Page 'pLimpeza' }); windows = @('Windows Update', { Start-Process 'ms-settings:windowsupdate' }); monitor = @('Corrigir', { Go-Page 'pPerifericos' }); ativar = @('Ativar', { Start-Process 'ms-settings:activation' })
    ram = @('Como fazer', { Show-Aviso "1. Reinicie o PC e aperte Delete (ou F2) para entrar na BIOS.`n2. Procure EXPO, A-XMP, D.O.C.P ou XMP.`n3. Escolha o Perfil 1, salve com F10 e confirme.`n`nSe o PC não ligar depois, ele volta sozinho ao padrão depois de 3 tentativas." 'Ligar o EXPO/XMP' })
    rebar = @('Como fazer', { Show-Aviso "1. Reinicie o PC e aperte Delete (ou F2) para entrar na BIOS.`n2. Ligue 'Above 4G Decoding' e 'Re-Size BAR Support' (em algumas placas os dois ficam juntos).`n3. Salve com F10 e confirme.`n`nPrecisa do Windows instalado em modo UEFI. Depois, clique em Ler de novo nesta página para conferir." 'Ligar o Resizable BAR' })
    secure = @('Como fazer', { Show-Aviso "1. Se o disco usa BitLocker, guarde a chave de recuperação antes.`n2. Reinicie o PC e aperte Delete (ou F2) para entrar na BIOS.`n3. Procure Secure Boot (na aba Boot ou Security) e ligue.`n4. Salve com F10 e confirme.`n`nPrecisa do Windows instalado em modo UEFI: se o CSM (Legacy) estiver ligado, não mude sem ajuda, porque o Windows pode parar de abrir." 'Ligar a Inicialização segura' })
    bios = @('Procurar', { Start-Process "https://www.google.com/search?q=$([uri]::EscapeDataString("$($script:Ficha.Placa) BIOS download"))" })
}
$Handlers['Ficha'] = { param($f)
    $script:Ficha = $f; $sup = Get-WinSuporte $f.WinVer $f.BuildN $f.Caption (Get-Date); $rb = Get-Rebar $f.Bar1
    $tFichaPc.Text = $f.Pc
    $tFichaWin.Text = "$($f.Tipo) · $($f.Win)$(if ($f.Ativado -eq $true) { ', ativado' } elseif ($f.Ativado -eq $false) { ', não ativado' }) · build $($f.Build) · instalado em $($f.Instalado)"
    $wpFichaSeg.Children.Clear(); $sel = New-Object System.Collections.ArrayList
    if ($null -ne $f.Tpm) { [void]$sel.Add($(if ($f.Tpm) { New-CjSelo "TPM $(if ($f.TpmVer) { "$($f.TpmVer) " })ligado" 'ok' } else { New-CjSelo 'sem TPM' 'aviso' })) }
    if ($null -ne $f.SecureBoot) { [void]$sel.Add($(if ($f.SecureBoot) { New-CjSelo 'Inicialização segura ligada' 'ok' } else { New-CjSelo 'Inicialização segura desligada' 'aviso' })) }
    if ($sup) { [void]$sel.Add($(if ($sup.Ok) { New-CjSelo "Recebe atualizações até $($sup.Ate.ToString('MM/yyyy'))" 'ok' } else { New-CjSelo "Sem atualizações desde $($sup.Ate.ToString('MM/yyyy'))" 'aviso' })) }
    foreach ($x in $sel) { $x.Margin = '8,3,0,3'; [void]$wpFichaSeg.Children.Add($x) }
    $ugFicha.Children.Clear(); $script:FichaAgora = @{}; $ok = '#86EFAC'; $at = '#F5B83D'
    $L = { param([object[]]$Itens) $r = New-Object System.Collections.ArrayList; foreach ($i in $Itens) { if ($null -ne $i) { [void]$r.Add($i) } }; , $r }
    try { New-FichaCard 'E950' 'Processador' $f.Cpu (& $L @(@('Núcleos', "$($f.Nuc), com $($f.Thr) threads"), @('Velocidade de base', ('{0:N1} GHz' -f $f.Ghz)), @('Agora', '--', '', 'Cpu'))) $null $null } catch { Write-ErroTela 'Ficha' $_ }
    try { New-FichaCard 'E7F8' 'Placa de vídeo' ($f.Gpu -replace 'NVIDIA ', '') (& $L @($(if ($f.GpuInfo) { , @('Memória', ($f.GpuInfo -replace ' de VRAM', '')) }), @('Driver', "$($f.GpuDriver)$(if ($f.GpuDriverData) { ", de $($f.GpuDriverData)" })"), @('Agora', '--', '', 'Gpu'))) 'Ver em Drivers' 'pDrivers' } catch { Write-ErroTela 'Ficha' $_ }
    $pen = @($f.Pentes | Where-Object { $_ }); $sl = New-Object Windows.Controls.Primitives.UniformGrid; $sl.Rows = 1; $sl.Columns = [math]::Max(1, [math]::Max([int]$f.Slots, $pen.Count)); $sl.Margin = '0,2,-4,6'
    for ($i = 0; $i -lt $sl.Columns; $i++) { $pe = $pen[$i]; $c = New-Object Windows.Controls.Border; $c.Height = 24; $c.CornerRadius = 5; $c.Margin = '0,0,4,0'
        $tx = New-Object Windows.Controls.TextBlock; $tx.FontSize = 11; $tx.HorizontalAlignment = 'Center'; $tx.VerticalAlignment = 'Center'
        if ($pe) { $c.Background = Brush $AccentSel; $tx.Text = "$($pe.Gb) GB"; $tx.Foreground = Brush $AccentHex } else { $c.BorderBrush = Brush '#4A4A52'; $c.BorderThickness = 1; $tx.Text = 'livre'; $tx.Foreground = Brush '#9A9AA5' }
        $c.Child = $tx; [void]$sl.Children.Add($c) }
    try { New-FichaCard 'E964' 'Memória RAM' $f.Ram (& $L @($sl, @('Encaixes', "$($pen.Count) de $($f.Slots) usados"), $(if ($f.RamVel) { , @('Velocidade', "$($f.RamVel) de $($f.RamNom) MT/s", $(if ($f.RamVel -lt $f.RamNom - 50) { $at } else { $ok })) }), $(if ($f.RamMax) { , @('A placa aceita', "até $($f.RamMax)") }))) $null $null } catch { Write-ErroTela 'Ficha' $_ }
    $dsk = @($f.Discos | Where-Object { $_ }); $tot = ($dsk | ForEach-Object { [double]$_.Tam } | Measure-Object -Sum).Sum; $vol = @($f.Vols | Where-Object { $_ })
    $ld = New-Object System.Collections.ArrayList
    foreach ($v in @($vol | Select-Object -First 4)) { $sd = switch ($v.Saude) { 'Healthy' { 'saúde boa' } '' { '' } 'Unknown' { '' } default { 'atenção' } }; [void]$ld.Add(@("$($v.L) $($v.Nome)".Trim(), ((@($v.Tipo, $sd) | Where-Object { $_ }) -join ', '), $(if ($sd -eq 'atenção') { $at }))) }
    if ($vol.Count -gt 4) { [void]$ld.Add(@("e mais $($vol.Count - 4)", '')) }
    [void]$ld.Add(@('Livre', "$(Fmt ([double]($vol | ForEach-Object { [double]$_.Livre } | Measure-Object -Sum).Sum)) no total"))
    try { New-FichaCard 'EDA2' 'Armazenamento' "$($dsk.Count) $(if ($dsk.Count -eq 1) { 'disco' } else { 'discos' }), $(Fmt $tot)" $ld 'Ver em Discos' 'pDiscos' } catch { Write-ErroTela 'Ficha' $_ }
    try { New-FichaCard 'E7F1' 'Placa-mãe' $f.Placa (& $L @(@('BIOS', "$($f.Bios)$(if ($f.BiosData) { ", de $(([datetime]$f.BiosData).ToString('MM/yyyy'))" })"), $(if ($null -ne $rb) { , @('Resizable BAR', $(if ($rb) { 'ligado' } else { 'desligado' }), $(if ($rb) { $ok } else { $at })) }))) $null $null } catch { Write-ErroTela 'Ficha' $_ }
    $m = $script:Mon
    try { New-FichaCard 'E701' 'Rede e tela' ($f.Rede -replace ' · ', ', ') (& $L @(@('Adaptador', $f.RedeNome), @('Monitor', "$($script:MonNome)$(if ($m) { ", $($m.W)×$($m.H)" })"), $(if ($m) { , @('Taxa', "$($m.Hz) Hz$(if ($m.Max -gt $m.Hz + 1) { ", aceita $($m.Max)" } else { ', no máximo' })", $(if ($m.Max -gt $m.Hz + 1) { $at } else { $ok })) }))) 'Ver em Periféricos' 'pPerifericos' } catch { Write-ErroTela 'Ficha' $_ }
    try { if ($f.Bateria) { New-FichaCard 'E83F' 'Bateria' "Saúde $($f.Bateria)%" (& $L @(, @('Comparada com', 'a capacidade de fábrica'))) $null $null } } catch { Write-ErroTela 'Ficha' $_ }
    if ($Sync.Stats) { Update-FichaAgora $Sync.Stats }
    $spFichaAvisos.Children.Clear(); $bdFichaMelhor.Visibility = 'Visible'; $av = @(Get-FichaMelhorias $f $sup $rb $m)
    if (-not $av.Count) { $tx = New-Object Windows.Controls.TextBlock; $tx.Text = '✓  Nada para melhorar por aqui.'; $tx.Foreground = Brush $ok; [void]$spFichaAvisos.Children.Add($tx) }
    foreach ($a in $av) {
        $bd = New-Object Windows.Controls.Border; $bd.BorderBrush = Brush '#2A2A30'; $bd.BorderThickness = '0,1,0,0'; $bd.Padding = '0,9,0,9'; $dp = New-Object Windows.Controls.DockPanel; $ac = $script:FichaAcoes[$a.Id]
        if ($ac) { $b = New-Object Windows.Controls.Button; $b.Content = $ac[0]; $b.Style = $win.FindResource('Ghost'); $b.Margin = '10,0,0,0'; $b.MinWidth = 118; $b.Tag = $ac[1]; $b.Add_Click({ param($x) & $x.Tag }); [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [void]$dp.Children.Add($b) }
        $se = if ($a.S -eq 'fazer') { New-CjSelo 'vale fazer' 'aviso' } else { New-CjSelo 'opcional' 'info' }; $se.VerticalAlignment = 'Center'; $se.Margin = '12,0,0,0'; [Windows.Controls.DockPanel]::SetDock($se, 'Right'); [void]$dp.Children.Add($se)
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $a.T; $tx.TextWrapping = 'Wrap'; $tx.VerticalAlignment = 'Center'; [void]$dp.Children.Add($tx)
        $bd.Child = $dp; [void]$spFichaAvisos.Children.Add($bd)
    }
}
function Get-FichaTexto {
    $f = $script:Ficha; if (-not $f) { return '' }
    @("PC: $($f.Pc) ($($f.Tipo))", "Windows: $($f.Win) build $($f.Build)", "Processador: $($f.Cpu) ($($f.CpuInfo))", "Placa de vídeo: $($f.Gpu) $($f.GpuInfo) · driver $($f.GpuDriver)",
      "Placa-mãe: $($f.Placa) · BIOS $($f.Bios) ($(if ($f.BiosData) { ([datetime]$f.BiosData).ToString('dd/MM/yyyy') }))", "RAM: $($f.Ram) · $(@($f.Pentes).Count) de $($f.Slots) encaixes · $($f.RamVel) MT/s",
      "Armazenamento: $((@($f.Discos) | ForEach-Object { "$($_.Nome) ($($_.Tipo) $(Fmt $_.Tam))" }) -join '; ')", "Rede: $($f.Rede)", "Monitor: $($script:MonNome)") -join "`r`n"
}
$btnInfo.Add_Click({ Start-Task 'Ficha do PC' $jobFicha })
$btnFichaCopiar.Add_Click({ $tx = Get-FichaTexto; if ($tx) { [Windows.Clipboard]::SetText($tx); Log 'Especificações copiadas: é só colar onde quiser.' } })
$btnRelatorio.Add_Click({
    $tx = Get-FichaTexto; if (-not $tx) { return }
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) ("Ficha-do-PC-{0:yyyyMMdd-HHmm}.html" -f (Get-Date))
    $li = ($tx -split "`r`n" | ForEach-Object { $p = $_ -split ':\s', 2; "<tr><td>$([Net.WebUtility]::HtmlEncode($p[0]))</td><td>$([Net.WebUtility]::HtmlEncode($p[1]))</td></tr>" }) -join ''
    $html = "<!doctype html><meta charset='utf-8'><title>Ficha do PC</title><style>body{font-family:Segoe UI,sans-serif;margin:40px;color:#111}h1{margin:0}td{padding:8px 14px;border-bottom:1px solid #ddd;vertical-align:top}td:first-child{color:#666;width:180px}</style><h1>Ficha do PC</h1><p style='color:#666'>Gerada pelo ROdin em $(Get-Date -Format 'dd/MM/yyyy HH:mm'). Para salvar em PDF: Ctrl+P &gt; Salvar como PDF.</p><table>$li</table>"
    Set-Content -Path $f -Value $html -Encoding UTF8; Log "Relatório salvo em $f"; Start-Process $f
})


# fim: MeuPC

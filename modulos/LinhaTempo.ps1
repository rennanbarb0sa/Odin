# ROdin - Linha do tempo do PC.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= LINHA DO TEMPO DO PC
# Lê os registros do Windows (ligar/desligar, telas azuis, Windows Update, instalações) e a Atividade do ROdin
$script:TlArqRodin = Join-Path $DataDir 'linha-rodin.txt'
# só o que muda algo no PC entra na linha do tempo (leituras e análises ficam de fora)
$script:TlRodinRx = '^(Limpeza|Remover bloatware|Desinstalação em lote|Instalar drivers|Voltar driver|Criar ponto de restauração|Ponto de restauração semanal|Reparo:|Formatar|Otimizar [A-Z]:|Fechar apps em 2º plano|Limpar cache de shaders|Backup|Instalar leitor de temperatura|Instalar scrcpy|Preparar disco novo|Verificação (rápida|completa) de vírus|Restaurar apps|Instalar APK|Limpeza do celular|Limpeza da TV|Criar pendrive ROdin)'
function Save-LinhaRodin([string]$linha) {
    try {
        $txt = $null
        if ($linha -match '\] Concluído: (.+)$') { $n = $matches[1].Trim(); if ($n -match $script:TlRodinRx) { $txt = "ok|$n" } }
        elseif ($linha -match '\] (ROdin atualizado para a versão [\d\.]+|ROdin voltou para a versão [\d\.]+|Driver .+ removido\..*|Conta de luz: o PC agora suspende.*)$') { $txt = "ok|$($matches[1].Trim())" }
        if ($txt) { Add-Content -LiteralPath $script:TlArqRodin -Value "$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))|$txt" -Encoding UTF8 }
    } catch {}
}
# arquivo não cresce sem fim: fica com as últimas 3000 linhas
try { if ((Test-Path -LiteralPath $script:TlArqRodin) -and (Get-Item -LiteralPath $script:TlArqRodin).Length -gt 400KB) { $u = Get-Content -LiteralPath $script:TlArqRodin -Encoding UTF8 -Tail 3000; Set-Content -LiteralPath $script:TlArqRodin -Value $u -Encoding UTF8 } } catch {}

$jobLinha = {
    $dias = [int]$Arg.Dias; $ini = (Get-Date).Date.AddDays(-$dias + 1); $agora = Get-Date
    $ev = New-Object System.Collections.ArrayList
    function Dados($e) { $h = @{}; try { $i = 0; foreach ($d in @(([xml]$e.ToXml()).Event.EventData.Data)) { $nm = if ($d.Name) { "$($d.Name)" } else { "p$i" }; $h[$nm] = $(if ($d -is [string]) { $d } else { "$($d.'#text')" }); $i++ } } catch {}; $h }
    function Pegar([string]$log, [string]$prov, [int[]]$ids) { try { @(Get-WinEvent -FilterHashtable @{ LogName = $log; ProviderName = $prov; Id = $ids; StartTime = $ini } -EA Stop) } catch { @() } }
    function Novo($t, [string]$tipo, [string]$cat, [string]$tit, [string]$det, $x = $null) { [void]$ev.Add([pscustomobject]@{ T = $t; Tipo = $tipo; Cat = $cat; Tit = $tit; Det = $det; X = $x; SemHora = $false }) }
    function Dur([double]$seg) { $m = [int][math]::Round($seg / 60); if ($m -lt 60) { "$m min" } elseif ($m -lt 1440) { "$([int][math]::Floor($m / 60)) h $($m % 60) min" } else { "$([int][math]::Floor($m / 1440)) dia(s) e $([int][math]::Floor(($m % 1440) / 60)) h" } }
    Prog 5
    $kg = Pegar 'System' 'Microsoft-Windows-Kernel-General' @(12, 13)
    $kp = Pegar 'System' 'Microsoft-Windows-Kernel-Power' @(41, 42)
    $u32 = Pegar 'System' 'User32' @(1074)
    $e6008 = Pegar 'System' 'EventLog' @(6008)
    $wake = Pegar 'System' 'Microsoft-Windows-Power-Troubleshooter' @(1)
    $bug = Pegar 'System' 'Microsoft-Windows-WER-SystemErrorReporting' @(1001)
    $tdr = Pegar 'System' 'Display' @(4101)
    Prog 35
    $wu = Pegar 'System' 'Microsoft-Windows-WindowsUpdateClient' @(19, 20)
    $msi = Pegar 'Application' 'MsiInstaller' @(11707, 11724)
    $bt = @(); try { $bt = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100; StartTime = $ini.AddDays(-1) } -EA Stop) } catch {}
    Prog 60
    $boots = @(foreach ($e in $bt) { $d = Dados $e; [pscustomobject]@{ T = $e.TimeCreated; Seg = [double]$d['BootTime'] / 1000 } })
    # --- ligar, desligar, suspender (e a lista de períodos ligado para o gráfico)
    $marcos = New-Object System.Collections.ArrayList
    $ult13 = $null
    # hora em que o PC caiu: o evento 6008 guarda; o 41 só é gravado quando o PC liga de novo
    function QuedaHora($e) {
        $t = $e.TimeCreated; $tq = $null
        $x6 = $e6008 | Where-Object { [math]::Abs(($_.TimeCreated - $t).TotalMinutes) -le 3 } | Select-Object -First 1
        if ($x6) { try { $d6 = Dados $x6; $s6 = (("$($d6['p1']) $($d6['p0'])") -replace '[\u200e\u200f]', '').Trim(); $tq = [datetime]::Parse($s6, [Globalization.CultureInfo]::CurrentCulture) } catch { $tq = $null } }
        if (-not $tq -or $tq -gt $t) { return @($t, $false) }
        @($tq, $true)
    }
    $quedas = @(foreach ($e in @($kp | Where-Object { $_.Id -eq 41 })) { (QuedaHora $e)[0] })
    foreach ($e in @($kg + $kp + $wake | Sort-Object TimeCreated)) {
        $t = $e.TimeCreated
        if ($e.ProviderName -eq 'Microsoft-Windows-Kernel-General' -and $e.Id -eq 12) {
            $b = $boots | Where-Object { $_.T -ge $t -and $_.T -le $t.AddMinutes(20) } | Select-Object -First 1
            $prevOff = @(@($ult13) + $quedas | Where-Object { $_ -and $_ -lt $t } | Sort-Object -Descending | Select-Object -First 1)
            $det = if ($prevOff.Count) { "desligado por $(Dur ($t - $prevOff[0]).TotalSeconds)" } else { '' }
            Novo $t 'liga' 'liga' 'PC ligado' $det @{ Boot = $(if ($b -and $b.Seg -gt 0) { [int][math]::Round($b.Seg) } else { $null }) }
            [void]$marcos.Add(@{ T = $t; L = $true })
        } elseif ($e.ProviderName -eq 'Microsoft-Windows-Kernel-General' -and $e.Id -eq 13) {
            $u = $u32 | Where-Object { $_.TimeCreated -le $t -and $_.TimeCreated -ge $t.AddMinutes(-10) } | Sort-Object TimeCreated -Descending | Select-Object -First 1
            $tit = 'Desligou normalmente'; $det = ''
            if ($u) {
                $d = Dados $u; $proc = "$($d['param1'])"; $tipo = "$($d['param5'])"
                if ($tipo -match '(?i)reinic|restart') { $tit = 'Reiniciou' }
                if ($proc -match '(?i)TrustedInstaller|MoUsoCoreWorker|wuauclt|UsoClient|svchost') { $det = 'pelo Windows Update' }
                elseif ($proc -match '(?i)explorer|winlogon|StartMenu|ShellExperience') { $det = 'pelo menu Iniciar' }
                elseif ($proc -match '(?i)([^\\]+?)\.exe') { $det = "pedido por $($matches[1])" }
            }
            $liga = $ev | Where-Object { $_.Tipo -eq 'liga' -and $_.T -lt $t } | Sort-Object T -Descending | Select-Object -First 1
            if ($liga) { $det = (@($det, "ficou ligado $(Dur ($t - $liga.T).TotalSeconds)") | Where-Object { $_ }) -join ' · ' }
            Novo $t 'desl' 'liga' $tit $det
            [void]$marcos.Add(@{ T = $t; L = $false }); $ult13 = $t
        } elseif ($e.ProviderName -eq 'Microsoft-Windows-Kernel-Power' -and $e.Id -eq 42) {
            [void]$marcos.Add(@{ T = $t; L = $false })
        } elseif ($e.ProviderName -eq 'Microsoft-Windows-Power-Troubleshooter') {
            $d = Dados $e; $ds = $null; $dw = $null
            try { $ds = [datetime]::Parse($d['SleepTime']).ToLocalTime(); $dw = [datetime]::Parse($d['WakeTime']).ToLocalTime() } catch {}
            $det = if ($ds -and $dw -and $dw -gt $ds) { "dormiu $(Dur ($dw - $ds).TotalSeconds)" } else { '' }
            Novo $t 'acorda' 'liga' 'Voltou da suspensão' $det
            [void]$marcos.Add(@{ T = $t; L = $true })
        } elseif ($e.ProviderName -eq 'Microsoft-Windows-Kernel-Power' -and $e.Id -eq 41) {
            $d = Dados $e
            $qh = QuedaHora $e; $tq = $qh[0]; $x6 = $qh[1]
            $bc = 0; try { $bc = [int64]$d['BugcheckCode'] } catch {}
            $pb = 0; try { $pb = [int64]$d['PowerButtonTimestamp'] } catch {}
            $dorm = "$($d['SleepInProgress'])" -notin @('', '0', 'false')
            if ($bc -ne 0) {
                Novo $tq 'bsod' 'prob' 'Tela azul' ('erro 0x{0:X}' -f $bc) @{ Cod = $bc; Reg = $t }
            } else {
                Novo $tq 'crash' 'prob' 'Desligou sem avisar' "o Windows não fechou direito" @{ Botao = ($pb -ne 0); Dormindo = $dorm; Reg = $t; HoraCerta = [bool]$x6 }
            }
            [void]$marcos.Add(@{ T = $tq; L = $false })
        }
    }
    # telas azuis que não vieram pelo 41
    foreach ($e in $bug) {
        if ($ev | Where-Object { $_.Tipo -eq 'bsod' -and [math]::Abs(($_.X.Reg - $e.TimeCreated).TotalMinutes) -le 15 }) { continue }
        $d = Dados $e; $cod = 0; if ("$($d['param1'])" -match '0x([0-9a-fA-F]+)') { try { $cod = [Convert]::ToInt64($matches[1], 16) } catch {} }
        if ($cod) { Novo $e.TimeCreated 'bsod' 'prob' 'Tela azul' ('erro 0x{0:X}' -f $cod) @{ Cod = $cod; Reg = $e.TimeCreated } }
    }
    foreach ($e in $tdr) { $drv = ''; try { $drv = "$($e.Properties[0].Value)" } catch {}; Novo $e.TimeCreated 'tdr' 'prob' 'A placa de vídeo travou e voltou' $(if ($drv) { "driver $drv parou de responder por alguns segundos" } else { 'o driver de vídeo parou de responder por alguns segundos' }) @{ Drv = $drv } }
    Prog 75
    # --- Windows Update (drivers vêm com " - Display - 32.0..." no nome)
    foreach ($e in $wu) {
        $d = Dados $e; $tt = "$($d['updateTitle'])"; if (-not $tt) { continue }
        $kb = if ($tt -match '(KB\d{6,8})') { $matches[1] } else { '' }
        $ehDrv = $tt -match '(?i)\s-\s(Display|System|Net|Audio|MEDIA|Firmware|Extension|SoftwareComponent|HIDClass|Camera|Bluetooth|Image|USB|SCSIAdapter|Printer|Monitor|Mouse|Keyboard|Biometric)\s-\s' -or $tt -match '(?i)\bdriver\b'
        if ($e.Id -eq 20) { Novo $e.TimeCreated 'updfalha' 'drv' 'Atualização falhou' $tt @{ Kb = $kb } ; continue }
        if ($ehDrv) {
            $nm = $tt; $ver = ''
            if ($tt -match '^(.+?)\s-\s(\w+)\s-\s([\d\.]+)') { $nm = $matches[1].Trim(); $ver = $matches[3] }
            $amig = switch -Regex ($tt) { '(?i)nvidia' { 'NVIDIA'; break } '(?i)advanced micro|\bamd\b' { 'AMD'; break } '(?i)intel' { 'Intel'; break } '(?i)realtek' { 'Realtek'; break } default { '' } }
            $cls = switch -Regex ($tt) { '(?i)- Display -' { 'de vídeo'; break } '(?i)- (MEDIA|Audio) -' { 'de som'; break } '(?i)- Net -' { 'de rede'; break } '(?i)- Bluetooth -' { 'do Bluetooth'; break } '(?i)- Firmware -' { '(firmware)'; break } default { '' } }
            $tit = (@('Driver', $cls, $(if ($amig) { "da $amig" } else { '' })) | Where-Object { $_ }) -join ' '
            Novo $e.TimeCreated 'drv' 'drv' "$tit instalado" "$nm · pelo Windows Update" @{ Ver = $ver; Nome = $nm; Titulo = $tt }
        } else {
            $tit = if ($tt -match '(?i)cumulativ') { 'Atualização cumulativa do Windows' } elseif ($tt -match '(?i)defender|antimalware|inteligência de segurança|security intelligence') { 'Atualização do antivírus' } elseif ($tt -match '(?i)\.NET') { 'Atualização do .NET' } else { 'Atualização do Windows' }
            Novo $e.TimeCreated 'upd' 'drv' $tit $tt @{ Kb = $kb }
        }
    }
    # --- programas (instaladores MSI e a data de instalação do registro)
    $vistos = @{}
    foreach ($e in $msi) {
        $m = "$($e.Properties[0].Value)"; if ($m -notmatch '(?i)(Product|Produto):\s*(.+?)\s+--') { continue }
        $nm = $matches[2].Trim(); $vistos[$nm.ToLower()] = 1
        if ($e.Id -eq 11707) { Novo $e.TimeCreated 'prog' 'prog' "Programa instalado: $nm" '' @{ Nome = $nm } } else { Novo $e.TimeCreated 'progrem' 'prog' "Programa removido: $nm" '' @{ Nome = $nm } }
    }
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach ($p in @(Get-ItemProperty $k -EA SilentlyContinue)) {
            if (-not $p.DisplayName -or -not $p.InstallDate -or $p.SystemComponent -eq 1 -or $p.ParentKeyName) { continue }
            $nm = "$($p.DisplayName)".Trim(); if ($vistos.ContainsKey($nm.ToLower()) -or $nm -match '(?i)^(Update for|Security Update|Hotfix|Microsoft Visual C\+\+ 20\d\d .*Runtime - )') { continue }
            $dt = $null; try { $dt = [datetime]::ParseExact("$($p.InstallDate)".Trim(), 'yyyyMMdd', $null) } catch {}
            if (-not $dt -or $dt -lt $ini.Date -or $dt -gt $agora) { continue }
            $vistos[$nm.ToLower()] = 1
            $o = [pscustomobject]@{ T = $dt; Tipo = 'prog'; Cat = 'prog'; Tit = "Programa instalado: $nm"; Det = $(if ($p.Publisher) { "$($p.Publisher)" } else { '' }); X = @{ Nome = $nm }; SemHora = $true }
            [void]$ev.Add($o)
        }
    }
    # --- o que o ROdin fez
    if ($Arg.Rodin -and (Test-Path -LiteralPath $Arg.Rodin)) {
        foreach ($l in @(Get-Content -LiteralPath $Arg.Rodin -Encoding UTF8 -EA SilentlyContinue)) {
            $p = $l -split '\|', 3; if ($p.Count -lt 3) { continue }
            $dt = $null; try { $dt = [datetime]::ParseExact($p[0], 'yyyy-MM-dd HH:mm:ss', $null) } catch {}
            if (-not $dt -or $dt -lt $ini) { continue }
            Novo $dt 'rodin' 'rodin' $p[2] '' $null
        }
    }
    # --- horas ligado por dia (de ligar/acordar até desligar/suspender/cair)
    $uso = @{}
    $on = $null
    foreach ($m in @($marcos | Sort-Object { $_.T })) {
        if ($m.L) { if (-not $on) { $on = $m.T } }
        elseif ($on) {
            $a = $on; $b = $m.T
            while ($a -lt $b) { $fimDia = $a.Date.AddDays(1); $f = if ($b -lt $fimDia) { $b } else { $fimDia }; $k = $a.ToString('yyyy-MM-dd'); $uso[$k] = [double]$uso[$k] + ($f - $a).TotalSeconds; $a = $f }
            $on = $null
        }
    }
    # sessão atual: desde o último ligar/acordar (ou desde o início do período, se o PC está ligado há mais tempo)
    $bootAtual = $null; try { $bootAtual = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime } catch {}
    if (-not $on -and $bootAtual) {
        # o último marco foi desligar/suspender, mas o PC está ligado: conta a partir do mais recente entre boot, início do período e esse marco
        $on = $bootAtual; if ($ini -gt $on) { $on = $ini }
        $um = $marcos | Sort-Object { $_.T } -Descending | Select-Object -First 1; if ($um -and $um.T -gt $on) { $on = $um.T }
    }
    if ($on) { $a = $on; $b = $agora; while ($a -lt $b) { $fimDia = $a.Date.AddDays(1); $f = if ($b -lt $fimDia) { $b } else { $fimDia }; $k = $a.ToString('yyyy-MM-dd'); $uso[$k] = [double]$uso[$k] + ($f - $a).TotalSeconds; $a = $f } }
    $bmed = @($boots | Where-Object { $_.T -ge $ini -and $_.Seg -gt 0 })
    Prog 100
    Send 'Linha' @{ Ev = @($ev); Uso = $uso; Dias = $dias; Ini = $ini; BootMed = $(if ($bmed.Count) { [int][math]::Round(($bmed | Measure-Object Seg -Average).Average) } else { $null }); Lido = (Get-Date) }
}

$script:TlFiltro = 'tudo'; $script:TlFoco = $null; $script:TlFocoDe = $null; $script:TlAbertos = @{}; $script:TlLimite = 200; $script:TlDados = $null
# >>> tl
# Na visão geral, os programas instalados no mesmo dia viram uma linha só, e as várias atualizações diárias do antivírus também
function Get-TlChave($E) { if ($E.Tipo -eq 'prog') { "prog$($E.T.ToString('yyyyMMdd'))" } elseif ($E.Tipo -eq 'upd' -and $E.Tit -eq 'Atualização do antivírus') { "av$($E.T.ToString('yyyyMMdd'))" } else { '' } }
# altura da barra de um dia: o dia mais longo enche o gráfico (com pelo menos 4 h de escala)
function Get-TlBarra([double]$V, [double]$Topo, [double]$Alt) { [math]::Max(2.0, $Alt * [math]::Min(1.0, $V / [math]::Max(14400.0, $Topo))) }
function Get-TlAgrupado($Lst, $Abertos, [bool]$Prog = $true) {
    if (-not $Prog) { $so = @{}; foreach ($e in $Lst) { if ($e.Tipo -eq 'prog') { $so[$e] = 1 } } } else { $so = @{} }
    $q = @{}; foreach ($e in $Lst) { $k = if ($so[$e]) { '' } else { Get-TlChave $e }; if ($k) { if (-not $q[$k]) { $q[$k] = New-Object System.Collections.ArrayList }; [void]$q[$k].Add($e) } }
    $feito = @{}
    foreach ($e in $Lst) {
        $k = if ($so[$e]) { '' } else { Get-TlChave $e }; if (-not $k -or $q[$k].Count -lt 2) { $e; continue }; if ($feito[$k]) { continue }; $feito[$k] = 1; $n = $q[$k].Count
        if ($k -like 'prog*') { $nm = @($q[$k] | ForEach-Object { "$($_.X.Nome)" }); $tit = "$n programas instalados"; $det = (@($nm | Select-Object -First 2) -join ', ') + $(if ($n -gt 2) { " e mais $($n - 2)" } else { '' }) } else { $tit = "$n atualizações do antivírus"; $det = 'o Windows baixa sozinho, várias vezes por dia' }
        [pscustomobject]@{ T = $e.T; Tipo = 'grupo'; Cat = $e.Cat; Tit = $tit; Det = $det; X = @{ K = $k; Aberto = [bool]$Abertos[$k] }; SemHora = $true }
        if ($Abertos[$k]) { foreach ($i in $q[$k]) { $i } }
    }
}
# >>> tl-fim
function Set-TlFocoDia($Dia) {
    if ($null -eq $Dia) { $script:TlFoco = $null; $script:TlFocoDe = $null } else { $script:TlFoco = $Dia.Date.AddDays(1).AddSeconds(-1); $script:TlFocoDe = $Dia.Date.AddDays(-7) }
    $script:TlFiltro = 'tudo'; $script:TlLimite = 200; Show-Linha
}
function Show-TlDiaLista {
    $script:TlDiaPron = $false; $cbTlDia.Items.Clear(); $z = New-Object Windows.Controls.ComboBoxItem; $z.Content = 'Escolher o dia'; [void]$cbTlDia.Items.Add($z)
    for ($i = 0; $i -lt [int]$script:TlDados.Dias; $i++) { $d = (Get-Date).Date.AddDays(-$i); $it = New-Object Windows.Controls.ComboBoxItem; $it.Tag = $d; $it.Content = $(if ($i -eq 0) { 'Hoje, ' } elseif ($i -eq 1) { 'Ontem, ' }) + $script:PtBR.DateTimeFormat.GetDayName($d.DayOfWeek).Split('-')[0] + " $($d.ToString('dd/MM'))"; [void]$cbTlDia.Items.Add($it) }
    $cbTlDia.SelectedIndex = 0; $script:TlDiaPron = $true
}
$cbTlDia.Add_SelectionChanged({ if ($script:TlDiaPron -and $cbTlDia.SelectedItem -and $cbTlDia.SelectedItem.Tag) { Set-TlFocoDia $cbTlDia.SelectedItem.Tag } })
function Reset-TlDia { $script:TlDiaPron = $false; if ($cbTlDia.Items.Count) { $cbTlDia.SelectedIndex = 0 }; $script:TlDiaPron = $true }
function Start-Linha {
    $dias = switch ($cbTlPeriodo.SelectedIndex) { 0 { 7 } 2 { 90 } default { 30 } }
    $tTlStatus.Text = 'Lendo os registros do Windows...'; $tTlStatus.Visibility = 'Visible'; $spTl.Children.Clear(); $btnTlMais.Visibility = 'Collapsed'
    $script:TlDados = @{ Carregando = $true }; $spTlNum.Children.Clear(); $wpTlInsight.Children.Clear(); $tTlInsight.Text = ''; $tTlInsightTit.Text = 'Lendo os registros do Windows...'; $tTlInsightTit.Foreground = Brush '#FFFFFF'; $bdTlInsight.ClearValue([Windows.Controls.Border]::BorderBrushProperty)
    Start-Task 'Linha do tempo do PC' $jobLinha @{ Dias = $dias; Rodin = $script:TlArqRodin }
}
$Handlers['Linha'] = { param($v)
    $lst = New-Object System.Collections.ArrayList
    foreach ($e in @($v.Ev)) { [void]$lst.Add($e) }
    # drivers que o próprio ROdin instalou (histórico da página Drivers)
    foreach ($h in @($script:Cfg.DrvHist)) {
        if (-not $h -or -not $h.Data) { continue }
        $dt = $null; foreach ($f in @('dd/MM/yyyy HH:mm', 'dd/MM/yyyy', 'yyyy-MM-dd HH:mm')) { try { $dt = [datetime]::ParseExact("$($h.Data)", $f, $null); break } catch {} }
        if (-not $dt -or $dt -lt $v.Ini) { continue }
        # o mesmo driver também aparece no Windows Update: junta os dois
        $mesmo = $null; foreach ($x in $lst) { if ($x.Tipo -eq 'drv' -and $x.X.Titulo -and "$($x.X.Titulo)" -eq "$($h.VerPara)" -and [math]::Abs(($x.T - $dt).TotalHours) -le 3) { $mesmo = $x; break } }
        if ($mesmo) { $mesmo.X.Hw = "$($h.Hw)"; if ($h.VerDe) { $mesmo.X.De = "$($h.VerDe)" }; $mesmo.Det = "$($mesmo.X.Nome) · instalado pelo ROdin"; continue }
        $verN = if ("$($h.VerPara)" -match '\s-\s\w+\s-\s([\d\.]+)') { $matches[1] } else { '' }
        [void]$lst.Add([pscustomobject]@{ T = $dt; Tipo = 'drv'; Cat = 'drv'; Tit = "Driver instalado: $($h.Nome)"; Det = 'pelo ROdin (página Drivers)'; X = @{ Ver = $verN; VerPara = "$($h.VerPara)"; De = "$($h.VerDe)"; Nome = "$($h.Nome)"; Hw = "$($h.Hw)" }; SemHora = $false })
    }
    $script:TlDados = @{ Ev = @($lst | Sort-Object T -Descending); Uso = $v.Uso; Dias = $v.Dias; Ini = $v.Ini; BootMed = $v.BootMed; Lido = $v.Lido }
    $script:TlLimite = 200
    $script:TlFoco = $null; $script:TlFocoDe = $null; Show-TlDiaLista; Show-Linha; Show-TlResumo; Show-TlInsight; Draw-TlDias
}
function Get-TlVisual($e) {
    # ícone, cor, etiqueta e botões de cada tipo
    switch ($e.Tipo) {
        'liga'     { @{ G = 'E7E8'; C = '#6CCB5F'; Tag = $(if ($e.X.Boot) { "boot $($e.X.Boot) s" } else { '' }); TC = 'ok' } }
        'desl'     { @{ G = 'E7E8'; C = '#9D9D9D' } }
        'acorda'   { @{ G = 'E708'; C = '#9D9D9D' } }
        'crash'    { @{ G = 'E7BA'; C = '#FF99A4'; Tag = 'problema'; TC = 'bad'; Bt = @(@('Por que aconteceu?', 'porque'), @('Ver o que mudou antes', 'antes')) } }
        'bsod'     { @{ G = 'E783'; C = '#FF99A4'; Tag = 'problema'; TC = 'bad'; Bt = @(@('O que fazer?', 'bsod'), @('Ver o que mudou antes', 'antes')) } }
        'tdr'      { @{ G = 'E7F4'; C = '#FCE100'; Tag = 'aviso'; TC = 'warn'; Bt = ,@('O que fazer?', 'tdr') } }
        'drv'      { @{ G = 'E90F'; C = '#B57BFF'; Tag = $(if ($e.X.De -and $e.X.Ver) { "$($e.X.De) → $($e.X.Ver)" } elseif ($e.X.Ver) { $e.X.Ver } else { '' }); TC = 'vi'; Bt = ,@('Voltar ao anterior', 'drvvoltar') } }
        'upd'      { @{ G = 'E895'; C = '#B57BFF'; Tag = "$($e.X.Kb)"; TC = 'inf'; Bt = ,@('Ver no Windows Update', 'wu') } }
        'updfalha' { @{ G = 'E895'; C = '#FF99A4'; Tag = 'falhou'; TC = 'bad'; Bt = ,@('Ver no Windows Update', 'wu') } }
        'prog'     { @{ G = 'E7B8'; C = '#F5B83D'; Bt = ,@('Desinstalar', 'desinst') } }
        'grupo'    { @{ G = $(if ($e.Cat -eq 'prog') { 'E7B8' } else { 'E895' }); C = $(if ($e.Cat -eq 'prog') { '#F5B83D' } else { '#B57BFF' }); Bt = , @($(if ($e.X.Aberto) { 'Esconder' } else { 'Mostrar' }), 'grupo') } }
        'progrem'  { @{ G = 'E7B8'; C = '#9D9D9D' } }
        'rodin'    { @{ G = ''; C = '#60CDFF' } }
        default    { @{ G = 'E946'; C = '#9D9D9D' } }
    }
}
function New-TlTag([string]$txt, [string]$tc) {
    $cores = @{ ok = @('#1F2F25', '#86EFAC'); bad = @('#3B1E22', '#FF99A4'); warn = @('#3A2F1A', '#FCE100'); vi = @('#2E2E36', '#B57BFF'); inf = @('#1F60CDFF', '#60CDFF') }
    $c = $cores[$tc]; if (-not $c) { $c = $cores.inf }
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 7; $b.Padding = '7,1'; $b.Margin = '8,0,0,0'; $b.VerticalAlignment = 'Center'; $b.Background = Brush $c[0]
    $t = New-Object Windows.Controls.TextBlock; $t.Text = $txt; $t.FontSize = 11.5; $t.FontWeight = 'SemiBold'; $t.Foreground = Brush $c[1]; $b.Child = $t; $b
}
function Get-TlLista {
    $d = $script:TlDados; if (-not $d -or -not $d.Ev) { return @() }
    $q = $tbTlBusca.Text.Trim().ToLower()
    @($d.Ev | Where-Object {
        ($script:TlFiltro -eq 'tudo' -or $_.Cat -eq $script:TlFiltro) -and
        (-not $script:TlFoco -or ($_.T -ge $(if ($script:TlFocoDe) { $script:TlFocoDe } else { $script:TlFoco.AddHours(-48) }) -and $_.T -le $script:TlFoco -and (-not $script:TlFocoDe -or $_.Cat -in 'prog', 'drv', 'rodin'))) -and
        (-not $q -or "$($_.Tit) $($_.Det) $($_.X.Kb) $($_.X.Ver)".ToLower().Contains($q))
    })
}
function Show-TlFiltros {
    $wpTlFiltros.Children.Clear()
    $d = $script:TlDados; $evs = if ($d -and $d.Ev) { @($d.Ev) } else { @() }
    $np = @($evs | Where-Object { $_.Cat -eq 'prob' }).Count
    foreach ($f in @(@('tudo', 'Tudo', ''), @('liga', 'Ligou e desligou', 'E7E8'), @('prob', "Problemas ($np)", 'E7BA'), @('prog', 'Programas', 'E7B8'), @('drv', 'Drivers e Windows', 'E90F'), @('rodin', 'ROdin', ''))) {
        $b = New-Object Windows.Controls.Button; $b.Tag = $f[0]; $b.Margin = '0,0,6,8'; $b.Padding = '12,6'
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        if ($f[2]) { $g = New-Object Windows.Controls.TextBlock; $g.Text = [string][char][Convert]::ToInt32($f[2], 16); $g.FontFamily = $win.FindResource('Icons'); $g.Margin = '0,0,7,0'; $g.VerticalAlignment = 'Center'; [void]$sp.Children.Add($g) }
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $f[1]; $t.VerticalAlignment = 'Center'; [void]$sp.Children.Add($t); $b.Content = $sp
        if ($f[0] -ne $script:TlFiltro) { $b.Style = $win.FindResource('Ghost'); if ($f[0] -eq 'prob' -and $np) { $b.Foreground = Brush '#FF99A4' } }
        $b.Add_Click({ param($x) $script:TlFiltro = $x.Tag; $script:TlLimite = 200; Show-Linha }); [void]$wpTlFiltros.Children.Add($b)
    }
}
function Get-TlDiaTitulo([datetime]$d) {
    $hj = (Get-Date).Date; $pt = $script:PtBR
    $nome = $pt.DateTimeFormat.GetDayName($d.DayOfWeek).Split('-')[0].ToUpper()
    $pre = if ($d -eq $hj) { 'HOJE · ' } elseif ($d -eq $hj.AddDays(-1)) { 'ONTEM · ' } else { '' }
    "$pre$nome $($d.ToString('dd/MM'))"
}
function Show-Linha {
    Show-TlFiltros
    $spTl.Children.Clear()
    $d = $script:TlDados
    if (-not $d -or $d.Carregando) { return }
    $lst = @(Get-TlLista); if ($script:TlFiltro -eq 'tudo' -and -not $tbTlBusca.Text.Trim()) { $lst = @(Get-TlAgrupado $lst $script:TlAbertos (-not $script:TlFoco)) }
    $bdTlFoco.Visibility = if ($script:TlFoco) { 'Visible' } else { 'Collapsed' }
    if ($script:TlFocoDe) { $tTlFoco.Text = "O que foi instalado ou atualizado de $($script:TlFocoDe.ToString('dd/MM')) a $($script:TlFoco.ToString('dd/MM'))." } elseif ($script:TlFoco) { $tTlFoco.Text = "Mostrando as 48 horas antes de $($script:TlFoco.ToString('dd/MM')) às $($script:TlFoco.ToString('HH:mm')): o que mudou no PC antes do problema." }
    if (-not $lst.Count) { $tTlStatus.Text = $(if ($tbTlBusca.Text.Trim() -or $script:TlFiltro -ne 'tudo' -or $script:TlFoco) { $(if ($script:TlFocoDe) { 'Nada foi instalado ou atualizado nesses dias.' } else { 'Nada encontrado com esse filtro.' }) } else { 'Nenhum registro neste período.' }); $tTlStatus.Visibility = 'Visible'; $btnTlMais.Visibility = 'Collapsed'; return }
    $tTlStatus.Visibility = 'Collapsed'
    $icones = $win.FindResource('Icons')
    $diaAnt = $null; $i = 0
    foreach ($e in $lst) {
        if ($i -ge $script:TlLimite) { break }; $i++
        $dia = $e.T.Date
        if ($dia -ne $diaAnt) {
            $diaAnt = $dia
            $h = New-Object Windows.Controls.TextBlock; $h.Text = Get-TlDiaTitulo $dia; $h.FontSize = 12; $h.FontWeight = 'Bold'; $h.Foreground = Brush '#9D9D9D'; $h.Margin = '0,14,0,2'
            [void]$spTl.Children.Add($h)
        }
        $vis = Get-TlVisual $e
        $row = New-Object Windows.Controls.Border; $row.Padding = '0,9,0,9'; $row.BorderBrush = Brush '#2E2E34'; $row.BorderThickness = '0,0,0,1'
        if ($e.Cat -eq 'prob' -and $e.Tipo -ne 'tdr') { $row.Background = Brush '#3B1E22'; $row.CornerRadius = 10; $row.Padding = '8,9,8,9'; $row.Margin = '-8,2,-8,2'; $row.BorderThickness = 0 }
        $g = New-Object Windows.Controls.Grid
        foreach ($w in @(56, 46, 0, -1)) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = if ($w -gt 0) { [Windows.GridLength]::new($w) } elseif ($w -eq 0) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::Auto }; $g.ColumnDefinitions.Add($c) }
        $th = New-Object Windows.Controls.TextBlock; $th.Text = $(if ($e.Tipo -eq 'grupo') { '' } elseif ($e.SemHora) { '—' } else { $e.T.ToString('HH:mm') }); $th.Foreground = Brush '#9D9D9D'; $th.FontSize = 12.5; $th.Margin = '0,8,0,0'
        if ($e.SemHora) { $th.ToolTip = 'O Windows só guarda o dia da instalação' }
        $ic = New-Object Windows.Controls.Border; $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 10; $ic.VerticalAlignment = 'Top'; $ic.HorizontalAlignment = 'Left'
        $cc = [Windows.Media.Color](Brush $vis.C).Color; $ic.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x30, $cc.R, $cc.G, $cc.B))
        $gl = New-Object Windows.Controls.TextBlock; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'; $gl.Foreground = Brush $vis.C
        if ($vis.G) { $gl.Text = [string][char][Convert]::ToInt32($vis.G, 16); $gl.FontFamily = $icones; $gl.FontSize = 15 } else { $gl.Text = 'R'; $gl.FontWeight = 'Bold'; $gl.FontSize = 15 }
        $ic.Child = $gl
        $mid = New-Object Windows.Controls.StackPanel
        $l1 = New-Object Windows.Controls.WrapPanel
        $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $e.Tit; $tt.FontWeight = 'SemiBold'; $tt.FontSize = 14.5; $tt.TextWrapping = 'Wrap'
        if ($e.Cat -eq 'prob' -and $e.Tipo -ne 'tdr') { $tt.Foreground = Brush '#FF99A4' }
        [void]$l1.Children.Add($tt)
        if ($vis.Tag) { [void]$l1.Children.Add((New-TlTag $vis.Tag $vis.TC)) }
        [void]$mid.Children.Add($l1)
        $det = "$($e.Det)"
        if ($e.Tipo -eq 'crash' -and $e.X.Reg -and -not $e.X.HoraCerta) { $det += " · registrado quando o PC ligou de novo" }
        if ($e.Tipo -eq 'bsod') { $nm = Get-BsodNome $e.X.Cod; if ($nm) { $det = "erro $nm ($($e.Det -replace '^erro ', ''))" } }
        if ($det) { $sd = New-Object Windows.Controls.TextBlock; $sd.Text = $det; $sd.Foreground = Brush '#9D9D9D'; $sd.FontSize = 12.5; $sd.TextWrapping = 'Wrap'; $sd.Margin = '0,2,0,0'; [void]$mid.Children.Add($sd) }
        $right = $null
        if ($vis.Bt) {
            $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,7,0,0'
            foreach ($bb in @($vis.Bt)) {
                if ($bb[1] -eq 'drvvoltar' -and -not $e.X.Ver -and -not $e.X.Hw) { continue }
                $b = New-Object Windows.Controls.Button; $b.Content = $bb[0]; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,8,0'; $b.Padding = '12,5'; $b.Tag = @{ E = $e; A = $bb[1] }
                $b.Add_Click({ param($x) Invoke-TlAcao $x.Tag.E $x.Tag.A }); [void]$wp.Children.Add($b)
            }
            if ($wp.Children.Count) {
                if ($e.Cat -eq 'prob') { [void]$mid.Children.Add($wp) } else { $right = $wp; $wp.Margin = '8,0,0,0'; $wp.VerticalAlignment = 'Center' }
            }
        }
        [Windows.Controls.Grid]::SetColumn($ic, 1); [Windows.Controls.Grid]::SetColumn($mid, 2)
        [void]$g.Children.Add($th); [void]$g.Children.Add($ic); [void]$g.Children.Add($mid)
        if ($right) { [Windows.Controls.Grid]::SetColumn($right, 3); [void]$g.Children.Add($right) }
        $row.Child = $g; [void]$spTl.Children.Add($row)
    }
    $btnTlMais.Visibility = if ($lst.Count -gt $script:TlLimite) { 'Visible' } else { 'Collapsed' }
    $btnTlMais.Content = "Mostrar mais ($($lst.Count - $script:TlLimite))"
}
function Get-BsodNome([int64]$c) {
    $n = @{ 'A' = 'IRQL_NOT_LESS_OR_EQUAL'; '1A' = 'MEMORY_MANAGEMENT'; '1E' = 'KMODE_EXCEPTION_NOT_HANDLED'; '3B' = 'SYSTEM_SERVICE_EXCEPTION'; '50' = 'PAGE_FAULT_IN_NONPAGED_AREA'; '7E' = 'SYSTEM_THREAD_EXCEPTION_NOT_HANDLED'
        '9F' = 'DRIVER_POWER_STATE_FAILURE'; 'C2' = 'BAD_POOL_CALLER'; '19' = 'BAD_POOL_HEADER'; 'D1' = 'DRIVER_IRQL_NOT_LESS_OR_EQUAL'; 'EF' = 'CRITICAL_PROCESS_DIED'; '116' = 'VIDEO_TDR_FAILURE'; '117' = 'VIDEO_TDR_TIMEOUT_DETECTED'
        '124' = 'WHEA_UNCORRECTABLE_ERROR'; '133' = 'DPC_WATCHDOG_VIOLATION'; '139' = 'KERNEL_SECURITY_CHECK_FAILURE'; '154' = 'UNEXPECTED_STORE_EXCEPTION'; '101' = 'CLOCK_WATCHDOG_TIMEOUT'; '7A' = 'KERNEL_DATA_INPAGE_ERROR'; '24' = 'NTFS_FILE_SYSTEM' }
    $k = '{0:X}' -f $c
    if ($n.ContainsKey($k)) { $n[$k] } else { '' }
}
function Get-BsodDica([int64]$c) {
    switch ([int64]$c) {
        { $_ -in 0x116, 0x117 } { return "A placa de vídeo parou de responder.`n`n1. Volte o driver de vídeo para o anterior (página Drivers) ou instale o mais novo do site da NVIDIA/AMD.`n2. Tire overclock da placa (MSI Afterburner) e confira a temperatura no Painel.`n3. Se continuar, teste outra versão do driver com o DDU (limpeza completa)." }
        { $_ -in 0x1A, 0x50, 0x7A } { return "Costuma ser memória RAM ou disco.`n`n1. Se ligou o EXPO/XMP há pouco, desligue na BIOS e teste.`n2. Rode o Diagnóstico de Memória do Windows (Iniciar > mdsched).`n3. Confira a saúde do disco na página Discos." }
        { $_ -in 0x124, 0x101 } { return "Erro de hardware (processador, memória ou energia).`n`n1. Tire qualquer overclock (processador, RAM, PBO/Curve Optimizer) e teste.`n2. Confira as temperaturas no Painel.`n3. Atualize a BIOS da placa-mãe.`n4. Se continuar, pode ser a fonte." }
        { $_ -in 0xD1, 0x0A, 0x3B, 0x7E, 0x1E, 0x9F, 0xC2, 0x19, 0x133 } { return "Quase sempre é um driver com defeito.`n`n1. Veja na linha do tempo qual driver ou programa foi instalado pouco antes e volte ao anterior.`n2. Atualize os drivers de vídeo, chipset e rede pelo site do fabricante.`n3. Rode o Reparo completo (Reparo e segurança)." }
        { $_ -in 0xEF, 0x139, 0x154, 0x24 } { return "Pode ser arquivo do Windows corrompido ou disco com problema.`n`n1. Rode o Reparo completo (Reparo e segurança).`n2. Confira a saúde do disco na página Discos.`n3. Atualize o Windows." }
        default { return "1. Veja na linha do tempo o que foi instalado pouco antes (driver, programa, atualização) e volte ao anterior.`n2. Rode o Reparo completo (Reparo e segurança).`n3. Confira temperaturas no Painel e a saúde do disco em Discos." }
    }
}
function Invoke-TlAcao($e, [string]$a) {
    switch ($a) {
        'grupo' { $k = $e.X.K; if ($script:TlAbertos[$k]) { $script:TlAbertos.Remove($k) } else { $script:TlAbertos[$k] = 1 }; Show-Linha }
        'antes' { Reset-TlDia; $script:TlFocoDe = $null; $script:TlFoco = $e.T; $script:TlFiltro = 'tudo'; Show-Linha; try { $pLinha.ScrollToTop() } catch {} }
        'porque' {
            $m = if ($e.X.Botao) { "O botão de ligar foi segurado até o PC desligar.`n`nSe foi você porque o PC travou, veja o que mudou antes (driver, programa, atualização)." }
                 elseif ($e.X.Dormindo) { "O PC caiu enquanto estava suspenso (dormindo).`n`nCostuma ser falta de energia ou um driver que não acordou direito. Atualize o driver de chipset e o da placa de vídeo." }
                 else { "O PC desligou sem o Windows fechar. As causas mais comuns:`n`n• Falta de energia ou tomada/filtro de linha com mau contato.`n• O PC travou e foi desligado no botão.`n• Fonte fraca ou com defeito (desliga em jogo pesado).`n• Temperatura muito alta (confira no Painel).`n`nSe começou depois de alguma mudança, use 'Ver o que mudou antes'." }
            Show-Aviso $m 'Desligou sem avisar'
        }
        'bsod' { $nm = Get-BsodNome $e.X.Cod; Show-Aviso ("Tela azul" + $(if ($nm) { " ($nm)" } else { '' }) + " em $($e.T.ToString('dd/MM HH:mm')).`n`n" + (Get-BsodDica $e.X.Cod)) 'Tela azul' }
        'tdr' { Show-Aviso "O Windows reiniciou o driver de vídeo porque ele parou de responder (a tela pisca ou fica preta por alguns segundos).`n`nSe acontecer sempre:`n1. Atualize ou volte o driver de vídeo (página Drivers).`n2. Tire overclock da placa de vídeo.`n3. Confira a temperatura da placa no Painel." 'Placa de vídeo travou' }
        'wu' { try { Start-Process 'ms-settings:windowsupdate-history' } catch {} }
        'desinst' { Go-Page 'pDesinstalar' }
        'drvvoltar' {
            # se o ROdin tem esse driver no histórico, usa o "Voltar ao anterior" da página Drivers
            $alvo = $null
            if ($null -eq $lvDrvHist.ItemsSource) { Show-DrvHist }
            foreach ($it in @($lvDrvHist.ItemsSource)) { if ($it -and (("$($it.Hw)" -and "$($it.Hw)" -eq "$($e.X.Hw)") -or ($e.X.Titulo -and "$($it.VerPara)" -eq "$($e.X.Titulo)") -or ($e.X.VerPara -and "$($it.VerPara)" -eq "$($e.X.VerPara)"))) { $alvo = $it; break } }
            if ($alvo -and $alvo.Hw) { $lvDrvHist.SelectedItem = $alvo; $btnDrvVoltar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))); return }
            if (Confirm "Este driver veio pelo Windows Update, então o ROdin não guardou o anterior.`n`nNo Gerenciador de Dispositivos: clique duas vezes no aparelho ($($e.X.Nome)) > aba Driver > Reverter driver.`n`nAbrir o Gerenciador de Dispositivos?" -Titulo 'Voltar driver' -Botao 'Abrir') { Start-Process devmgmt.msc }
        }
    }
}
function Show-TlResumo {
    $spTlNum.Children.Clear(); $d = $script:TlDados; if (-not $d -or $null -eq $d.Ev) { return }
    $c = @{}; foreach ($e in @($d.Ev)) { $c["$($e.Tipo)"] = 1 + [int]$c["$($e.Tipo)"] }; $up = [int]$c.drv + [int]$c.upd
    foreach ($x in @(@($c.crash, 'sem avisar', 1), @($c.bsod, 'tela azul', 1), @($c.tdr, 'vídeo travou', 1), @([int]$c.liga, 'vezes ligado', 0), @($(if ($d.BootMed) { "$($d.BootMed) s" }), 'boot médio', 0), @([int]$c.prog, 'programas novos', 0), @($up, 'atualizações', 0))) {
        if ($null -eq $x[0]) { continue }
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '18,0,0,0'
        $v = New-Object Windows.Controls.TextBlock; $v.Text = "$($x[0])"; $v.FontSize = 17; $v.FontWeight = 'Bold'; $v.HorizontalAlignment = 'Center'; if ($x[2]) { $v.Foreground = Brush '#FF99A4' }
        $r = New-Object Windows.Controls.TextBlock; $r.Text = $x[1]; $r.FontSize = 12; $r.Foreground = Brush '#9D9D9D'; $r.HorizontalAlignment = 'Center'
        [void]$sp.Children.Add($v); [void]$sp.Children.Add($r); [void]$spTlNum.Children.Add($sp)
    }
}
function Show-TlInsight {
    $wpTlInsight.Children.Clear()
    $d = $script:TlDados; if (-not $d -or $null -eq $d.Ev) { return }
    $probs = @($d.Ev | Where-Object { $_.Cat -eq 'prob' } | Sort-Object T)
    $ign = @($script:Cfg.TlIgnorar)
    $add = { param($txt, $acao, [bool]$pri) $b = New-Object Windows.Controls.Button; $b.Content = $txt; $b.Margin = '0,0,8,0'; if (-not $pri) { $b.Style = $win.FindResource('Ghost') }; $b.Tag = $acao; $b.Add_Click({ param($x) & $x.Tag }); [void]$wpTlInsight.Children.Add($b) }
    if (-not $probs.Count) {
        $tTlInsightTit.Text = "Tudo tranquilo nos últimos $($d.Dias) dias"; $tTlInsightTit.Foreground = Brush '#86EFAC'; $bdTlInsight.BorderBrush = Brush '#2E4A36'
        $tTlInsight.Text = 'Nenhuma tela azul, desligamento inesperado ou travamento da placa de vídeo.'; return
    }
    $tTlInsightTit.Text = 'O ROdin percebeu'; $tTlInsightTit.Foreground = Brush '#FCE100'; $bdTlInsight.BorderBrush = Brush '#5A4A1F'
    $p1 = $probs[0]
    # o que mudou até 7 dias antes do primeiro problema (driver > atualização > programa), com pelo menos 7 dias limpos antes
    $cand = $null
    foreach ($tp in @(@('drv'), @('upd'), @('prog'))) {
        $c = @($d.Ev | Where-Object { $_.Tipo -in $tp -and $_.T -lt $p1.T -and $_.T -gt $p1.T.AddDays(-7) } | Sort-Object T -Descending | Select-Object -First 1)
        if ($c.Count) { $cand = $c[0]; break }
    }
    $limpo = if ($cand) { [int][math]::Floor(($cand.T - $d.Ini).TotalDays) } else { 0 }
    $chave = if ($cand) { "$($cand.Tit)|$($cand.T.ToString('yyyyMMddHHmm'))" } else { '' }
    if ($probs.Count -ge 2 -and $cand -and $limpo -ge 7 -and $ign -notcontains $chave) {
        $nome = $cand.Tit -replace ' instalado$', '' -replace '^Programa instalado: ', ''
        $tTlInsight.Text = "Os $($probs.Count) problemas aconteceram depois de: $nome (em $($cand.T.ToString('dd/MM'))). Antes disso, $limpo dias sem nenhum."
        $script:TlCand = $cand; $script:TlCandChave = $chave
        switch ($cand.Tipo) {
            'drv'  { & $add $(if ($cand.X.De) { "Voltar para o driver $($cand.X.De)" } else { 'Voltar ao driver anterior' }) { Invoke-TlAcao $script:TlCand 'drvvoltar' } $true }
            'upd'  { & $add 'Ver no Windows Update' { Invoke-TlAcao $script:TlCand 'wu' } $true }
            'prog' { & $add 'Desinstalar' { Invoke-TlAcao $script:TlCand 'desinst' } $true }
        }
        & $add 'Ignorar' { $script:Cfg.TlIgnorar = @(@($script:Cfg.TlIgnorar) + $script:TlCandChave | Where-Object { $_ } | Select-Object -Last 30); Save-Cfg; Show-TlInsight } $false
    } else {
        $nb = @($probs | Where-Object { $_.Tipo -eq 'bsod' }).Count; $nc = @($probs | Where-Object { $_.Tipo -eq 'crash' }).Count
        $partes = @($(if ($nc) { "$nc desligamento(s) sem aviso" }), $(if ($nb) { "$nb tela(s) azul(is)" }), $(if (@($probs | Where-Object { $_.Tipo -eq 'tdr' }).Count) { "$(@($probs | Where-Object { $_.Tipo -eq 'tdr' }).Count) travamento(s) da placa de vídeo" })) | Where-Object { $_ }
        $tTlInsight.Text = "$($partes -join ', ') nos últimos $($d.Dias) dias. Clique em cada um para ver a explicação, ou veja o que mudou antes."
        & $add 'Ver os problemas' { $script:TlFiltro = 'prob'; Show-Linha } $true
    }
}
function Draw-TlDias {
    $cvTlDias.Children.Clear()
    $d = $script:TlDados; if (-not $d -or -not $d.Uso) { return }
    $n = [math]::Min([int]$d.Dias, 30); $hj = (Get-Date).Date
    $W = $cvTlDias.ActualWidth; if ($W -lt 50) { $W = 320 }; $H = 80
    $passo = $W / $n; $lb = [math]::Max(3, $passo * 0.66)
    $tot = 0.0; $nd = 0; $maxV = 0.0; $maxD = $null; $topo = 0.0; for ($i = 0; $i -lt $n; $i++) { $topo = [math]::Max($topo, [double]$d.Uso[$hj.AddDays(-$i).ToString('yyyy-MM-dd')]) }
    for ($i = 0; $i -lt $n; $i++) {
        $dia = $hj.AddDays(-($n - 1 - $i)); $v = [double]$d.Uso[$dia.ToString('yyyy-MM-dd')]
        if ($v -gt 0) { $tot += $v; $nd++; if ($v -gt $maxV) { $maxV = $v; $maxD = $dia } }
        $hh = Get-TlBarra $v $topo ($H - 4)
        if ($v -le 0) { $hh = 2 }
        $r = New-Object Windows.Shapes.Rectangle; $r.Width = $lb; $r.Height = $hh; $r.RadiusX = 2; $r.RadiusY = 2
        $r.Fill = Brush '#60CDFF'; if ($dia -eq $hj) { $r.Opacity = 0.55 }; if ($v -le 0) { $r.Fill = Brush '#3A3A42' }
        $r.ToolTip = "$($dia.ToString('dddd, dd/MM', $script:PtBR)): ligado $(Format-Horas $v)"
        [Windows.Controls.Canvas]::SetLeft($r, $i * $passo + ($passo - $lb) / 2); [Windows.Controls.Canvas]::SetTop($r, $H - $hh); [void]$cvTlDias.Children.Add($r)
    }
    $tTlDias.Text = if ($nd) { "média de $(Format-Horas ($tot / $nd)) por dia" + $(if ($maxD) { " · o mais longo: $($maxD.ToString('dd/MM')) ($(Format-Horas $maxV))" } else { '' }) } else { 'Sem registros de ligar e desligar neste período.' }
}
$cvTlDias.Add_SizeChanged({ try { Draw-TlDias } catch {} })
$tbTlBusca.Add_TextChanged({ $tTlBuscaDica.Visibility = if ($tbTlBusca.Text) { 'Collapsed' } else { 'Visible' }; $script:TlLimite = 200; if ($script:TlDados -and -not $script:TlDados.Carregando) { Show-Linha } })
$btnTlMais.Add_Click({ $script:TlLimite += 200; Show-Linha })
$btnTlFocoSair.Add_Click({ Reset-TlDia; Set-TlFocoDia $null })
$btnTlAtualizar.Add_Click({ Start-Linha })
$cbTlPeriodo.Add_SelectionChanged({ if ($script:TlDados) { Start-Linha } })

# fim: LinhaTempo

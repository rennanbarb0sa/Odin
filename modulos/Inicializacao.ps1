# ROdin - Inicialização: o que abre junto com o Windows.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= INICIALIZAÇÃO
. (Join-Path $OdinDir 'modulos\Inicio.ps1')
function Get-Approved($appr, $name) {
    try { $v = (Get-ItemProperty -Path $appr -Name $name -EA Stop).$name; if ($v[0] % 2 -eq 1) { 'Desativado' } else { 'Ativado' } } catch { 'Ativado' }
}
function New-StartupItem($nome, $cmd, $local, $appr, $root, $arquivo) {
    $exe = Get-CmdExe $cmd; $txt = "$cmd"
    if ($arquivo -like '*.lnk') { try { $lk = (New-Object -ComObject WScript.Shell).CreateShortcut($arquivo); if ($lk.TargetPath) { $exe = $lk.TargetPath; $txt = "`"$($lk.TargetPath)`" $($lk.Arguments)".Trim() } } catch {} }
    $alvo = Get-InAlvo $exe $txt; $est = Get-InEstado $alvo.Arq; $existe = $est -ne 'falta'
    $info = $null; foreach ($k in $StartupDb) { if ("$nome $txt" -match $k.M) { $info = $k; break } }
    $vi = $null; if ($est -eq 'ok' -and $alvo.Arq -match '\.exe$') { try { $vi = (Get-Item -LiteralPath $alvo.Arq).VersionInfo } catch {} }
    [pscustomobject]@{
        Nome = $(if ($info) { $info.N } elseif ($vi -and $vi.FileDescription -and $vi.FileDescription.Length -lt 40) { $vi.FileDescription.Trim() } else { $nome -replace '\.(lnk|url)$', '' })
        Editor = $(if ($vi -and $vi.CompanyName) { $vi.CompanyName.Trim() } else { '' }); Info = $info; Estado = $est; Alvo = $alvo.Arq; Script = $alvo.Script; Sug = ''; Por = ''; Selo = 'neutro'
        Ativo = (Get-Approved $appr $nome) -eq 'Ativado'; PodeAlternar = $existe; Quebrado = (-not $existe); Icone = $(if ($est -eq 'ok') { Get-ProgIcon $alvo.Arq } else { $null })
        Comando = $cmd; Exe = $exe; NomeReg = $nome; Local = $local; Appr = $appr; Root = $root; Arquivo = $arquivo
    }
}
function Load-Startup {
    # Programas que o ROdin faz abrir um pouco depois do Windows (tarefa agendada com atraso)
    $script:AtrasoTasks = @{}
    try { foreach ($tk in @(Get-ScheduledTask -TaskPath '\' -EA Stop | Where-Object { $_.TaskName -like 'Odin - Atrasar *' })) { $d = 60; try { $dl = "$($tk.Triggers[0].Delay)"; if ($dl -match 'PT(\d+)S') { $d = [int]$matches[1] } elseif ($dl -match 'PT(\d+)M') { $d = 60 * [int]$matches[1] } } catch {}; $script:AtrasoTasks[$tk.TaskName.Substring(15)] = $d } } catch {}
    $AP = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    $items = New-Object System.Collections.ArrayList
    $srcs = @(
        @{ Root = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKCU:\$AP\Run"; Local = 'Registro (usuário)' }
        @{ Root = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKLM:\$AP\Run"; Local = 'Registro (todos)' }
        @{ Root = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKLM:\$AP\Run32"; Local = 'Registro (32 bits)' }
    )
    foreach ($s in $srcs) {
        if (-not (Test-Path $s.Root)) { continue }
        $k = Get-Item $s.Root
        foreach ($n in $k.GetValueNames()) { if ($n) { [void]$items.Add((New-StartupItem $n "$($k.GetValue($n))" $s.Local $s.Appr $s.Root $null)) } }
    }
    foreach ($f in @(@{ D = [Environment]::GetFolderPath('Startup'); Appr = "HKCU:\$AP\StartupFolder"; Local = 'Pasta Inicializar' }, @{ D = [Environment]::GetFolderPath('CommonStartup'); Appr = "HKLM:\$AP\StartupFolder"; Local = 'Pasta Inicializar (todos)' })) {
        Get-ChildItem $f.D -File -EA SilentlyContinue | Where-Object { $_.Name -ne 'desktop.ini' } | ForEach-Object {
            [void]$items.Add((New-StartupItem $_.Name $_.FullName $f.Local $f.Appr $null $_.FullName))
        }
    }
    foreach ($x in @(Get-InLojaItens)) { [void]$items.Add($x) }
    # Impacto: o próprio Windows registra quais programas atrasaram o boot (evento 101)
    $atraso = @{}; $script:BtEv = @(Get-BtEventos)
    foreach ($e in @($script:BtEv | Where-Object { $_.Id -eq 101 })) { $f = "$($e.D.Name)".Trim().ToLower(); $ms = [double]$e.D.DegradationTime; if ($f -and (-not $atraso.ContainsKey($f) -or $atraso[$f] -lt $ms)) { $atraso[$f] = $ms } }
    foreach ($it in $items) {
        $arq = if ($it.Exe) { ([IO.Path]::GetFileName([string]$it.Exe)).ToLower() } else { '' }
        $ms = if ($arq -and $atraso.ContainsKey($arq)) { $atraso[$arq] } else { 0 }
        $it | Add-Member -NotePropertyName AtrasoMs -NotePropertyValue $ms -Force
        $atr = $script:AtrasoTasks["$($it.NomeReg)"]
        $it | Add-Member -NotePropertyName Quando -NotePropertyValue $(if ($atr) { switch ($atr) { 30 { 1 } 60 { 2 } default { 3 } } } elseif ($it.Ativo) { 0 } else { 4 }) -Force
    }
    $script:StartupItems = @($items | Sort-Object @{ Expression = { $_.Quando -eq 4 } }, Nome)
    Show-Inicio; Start-InLeitura; Start-InLoja; Show-BootHist
}
# "Quando abrir": junto com o Windows, com atraso (tarefa agendada) ou não abrir
function Set-StartupQuando($it, [int]$idx, [switch]$Quieto) {
    if ($it.Loja) { Set-InLoja $it ($idx -ne 4) -Quieto:$Quieto; return }
    $tn = "Odin - Atrasar $($it.NomeReg)"; $nomes = @('junto com o Windows', '30 s depois', '1 minuto depois', '3 minutos depois', 'não abre')
    if ($idx -in 0, 4) { Set-StartupItem $it ($idx -eq 0); Get-ScheduledTask -TaskPath '\' -EA SilentlyContinue | Where-Object { $_.TaskName -eq $tn } | Unregister-ScheduledTask -Confirm:$false -EA SilentlyContinue }
    else {
        $seg = @(0, 30, 60, 180)[$idx]
        $cmd = [string]$it.Comando; $exe = [string]$it.Exe; $argx = ''
        if ($it.Arquivo) { $exe = 'explorer.exe'; $argx = "`"$($it.Arquivo)`"" }
        else { $resto = $cmd; if ($resto.StartsWith('"')) { $resto = $resto.Substring($resto.IndexOf('"', 1) + 1) } else { $ix = $resto.ToLower().IndexOf('.exe'); if ($ix -ge 0) { $resto = $resto.Substring($ix + 4) } else { $resto = '' } }; $argx = $resto.Trim() }
        try {
            $ac = if ($argx) { New-ScheduledTaskAction -Execute $exe -Argument $argx } else { New-ScheduledTaskAction -Execute $exe }
            $tr = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"; $tr.Delay = "PT$($seg)S"
            $pr = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
            $st = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)
            Register-ScheduledTask -TaskName $tn -Action $ac -Trigger $tr -Principal $pr -Settings $st -Force -EA Stop | Out-Null
            Set-StartupItem $it $false
        } catch { Log "Não consegui atrasar $($it.Nome): $($_.Exception.Message)"; return }
    }
    Log "$($it.Nome): $($nomes[$idx])."
    if (-not $Quieto) { $de = if ($null -ne $it.Quando) { [int]$it.Quando } elseif ($it.Ativo) { 0 } else { 4 }; Add-Mudanca 'Inicialização' "$($it.Nome): $($nomes[$idx])" $nomes[$de] $nomes[$idx] 'startup' @{ Appr = $it.Appr; NomeReg = $it.NomeReg; Nome = $it.Nome; Volta = ($de -eq 0); Quando = $de } }
}
# ---------------------------------------------------------------- Tempo de boot: por que o Windows parou de medir, e medição do próprio ROdin
function Get-BootDiag {
    $r = @()
    try { $sv = Get-Service DPS -EA Stop; $ok = $sv.Status -eq 'Running'; $r += @{ Ok = $ok; T = $(if ($ok) { 'Serviço de Diagnóstico (DPS) ligado' } else { 'Serviço de Diagnóstico (DPS) desligado: é ele que grava o tempo de boot' }); K = 'dps' } } catch {}
    try { $hb = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -EA Stop).HiberbootEnabled; $fs = $hb -eq 1; $r += @{ Ok = -not $fs; T = $(if ($fs) { 'Inicialização rápida ligada: "Desligar" não conta como boot, só "Reiniciar"' } else { 'Inicialização rápida desligada' }); K = 'fast'; Info = $true } } catch {}
    try { $lg = Get-WinEvent -ListLog 'Microsoft-Windows-Diagnostics-Performance/Operational' -EA Stop; $r += @{ Ok = [bool]$lg.IsEnabled; T = $(if ($lg.IsEnabled) { 'Registro de eventos de desempenho ligado' } else { 'Registro de eventos de desempenho desligado' }); K = 'log' } } catch {}
    $r
}
function Show-BootDiag {
    $spBootDiag.Children.Clear(); $precisa = $false
    foreach ($d in Get-BootDiag) {
        $tb = New-Object Windows.Controls.TextBlock; $tb.TextWrapping = 'Wrap'; $tb.FontSize = 12; $tb.Margin = '0,1,0,1'
        $tb.Text = $(if ($d.Ok) { '✓  ' } else { '✗  ' }) + $d.T; $tb.Foreground = if ($d.Ok) { Brush '#86EFAC' } elseif ($d.Info) { Brush '#FCE100' } else { Brush '#FF99A4' }
        [void]$spBootDiag.Children.Add($tb); if (-not $d.Ok -and -not $d.Info) { $precisa = $true }
    }
        try { $lb = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime; $up = (Get-Date) - $lb
          $tb = New-Object Windows.Controls.TextBlock; $tb.FontSize = 12; $tb.TextWrapping = 'Wrap'; $tb.Foreground = Brush '#C5C5C5'; $tb.Margin = '0,4,0,0'
          $tb.Text = "Última reinicialização de verdade: $($lb.ToString('dd/MM HH:mm')) · ligado há $(if ($up.TotalDays -ge 1) { "$([int][math]::Floor($up.TotalDays)) dia(s)" } else { "$([int]$up.TotalHours) h" })"
          [void]$spBootDiag.Children.Add($tb) } catch {}
}
function Set-StartupItem($i, [bool]$enable) {
    if (-not (Test-Path $i.Appr)) { New-Item -Path $i.Appr -Force | Out-Null }
    $bytes = [byte[]](@($(if ($enable) { 2 } else { 3 })) + (@(0) * 11))
    New-ItemProperty -Path $i.Appr -Name $i.NomeReg -Value $bytes -PropertyType Binary -Force | Out-Null
}
$btnStartupRefresh.Add_Click({ $script:InLido = $null; $script:InLojaEm = $null; Load-Startup })
$btnStartupSug.Add_Click({
    $alvo = @($script:StartupItems | Where-Object { $_.Ativo -and $_.Sug -eq 'Pode desativar' })
    if (-not $alvo.Count) { return }
    if (Confirm ("Desativar estes programas na inicialização?`n`n" + (($alvo | ForEach-Object { '• ' + $_.Nome }) -join "`n") + "`n`nNada é desinstalado, e dá para ligar de novo pelo interruptor.")) {
        foreach ($i in $alvo) { Set-StartupQuando $i 4 }; Load-Startup
    }
})
$btnStartupLimpar.Add_Click({ Remove-InItens @($script:StartupItems | Where-Object Quebrado) })

# fim: Inicializacao

# ROdin - "Está descarregando rápido": procura a causa e testa uma mudança por vez (1.2.40)
# Tudo vem do batterystats do Android, desde a última carga. O veredito usa quanto a bateria caiu por hora, que é medido;
# a divisão por componente é estimativa do Android e aparece como estimativa.

# >>> bateria
function Get-BatSeg([string]$T) { $s = 0.0; $a = $false; foreach ($m in [regex]::Matches($T, '(\d+)(ms|d|h|m|s)')) { $a = $true; $n = [double]$m.Groups[1].Value; $s += switch ($m.Groups[2].Value) { 'd' { 86400 * $n } 'h' { 3600 * $n } 'm' { 60 * $n } 's' { $n } default { $n / 1000 } } }; if ($a) { $s } else { $null } }
function Get-BatTempo([string]$T, [string]$Rot) { $m = [regex]::Match($T, "(?m)^\s*$([regex]::Escape($Rot)):\s*((?:\d+(?:ms|d|h|m|s)\s*)+)"); if ($m.Success) { (Get-BatSeg $m.Groups[1].Value) / 3600 } else { $null } }
function Get-BatDados($R) {
    $t = "$($R.Resumo)"; $b = @{ TotH = (Get-BatTempo $t 'Time on battery'); OffH = (Get-BatTempo $t 'Time on battery screen off'); OnH = (Get-BatTempo $t 'Screen on'); OnP = (Get-AnNum $t 'Amount discharged while screen on:\s*(\d+)'); OffP = (Get-AnNum $t 'Amount discharged while screen off:\s*(\d+)') }
    if ($null -eq $b.OnH -and $null -ne $b.TotH -and $null -ne $b.OffH) { $b.OnH = [math]::Max(0, $b.TotH - $b.OffH) }
    # com pouco tempo ou pouca queda o número por hora engana: só vale a partir destes mínimos
    $b.On = if ($b.OnH -ge 1 -and $b.OnP -ge 5) { $b.OnP / $b.OnH } else { $null }; $b.Off = if ($b.OffH -ge 3 -and $null -ne $b.OffP) { $b.OffP / $b.OffH } else { $null }
    $e = "$($R.Partes)"; $soma = 0.0; $c = @{}; foreach ($m in [regex]::Matches($e, '(?im)^\s+(screen|ambient_display|ambient display|mobile_radio|cell standby|phone|cpu|wakelock|audio|video|camera|gnss|gps|sensors|wifi|bluetooth|idle|flashlight|memory|system_services):\s*([\d.]+)')) { $k = $m.Groups[1].Value.ToLower(); if (-not $c.ContainsKey($k)) { $v = Get-AnNum $m.Groups[2].Value '([\d.]+)'; $c[$k] = $v; $soma += $v } }
    $tot = Get-AnNum $e 'Computed drain:\s*([\d.]+)'; $base = [math]::Max([double]$tot, $soma); $b.Drena = $tot; $b.Partes = @()
    if ($base -ge 100 -and $c.Count) {
        $g = { param($n) $x = 0.0; foreach ($k in $n) { $x += [double]$c[$k] }; 100 * $x / $base }
        $l = @(@('Tela', (& $g @('screen'))), @('Apps e processador', (& $g @('cpu', 'wakelock', 'audio', 'video', 'camera', 'gnss', 'gps', 'sensors', 'flashlight', 'system_services'))), @('Rede da operadora', (& $g @('mobile_radio', 'cell standby', 'phone'))), @('Tela sempre ativa', (& $g @('ambient_display', 'ambient display'))), @('Wi-Fi e Bluetooth', (& $g @('wifi', 'bluetooth'))))
        $s = 0.0; foreach ($x in $l) { $s += $x[1] }; $l = @($l | Sort-Object { $_[1] } -Descending); $l += , @('Outros', [math]::Max(0, 100 - $s)); $b.Partes = @($l | Where-Object { $_[1] -ge 1 } | ForEach-Object { @{ N = $_[0]; Pc = $_[1] } }) }
    $dono = @{}; foreach ($m in [regex]::Matches("$($R.Uids)", '(?m)^package:([\w.]+)\s+uid:(\d+)')) { $u = [int]$m.Groups[2].Value; if (-not $dono[$u]) { $dono[$u] = @() }; $dono[$u] += $m.Groups[1].Value }
    $b.Apps = @(if ($tot -ge 300) { $vis = @{}; @(foreach ($m in [regex]::Matches("$($R.Gasto)", '(?m)^\s*UID u0a(\d+):\s*([\d.]+)([^\r\n]*)\r?$')) { $u = 10000 + [int]$m.Groups[1].Value; if ($vis[$u] -or -not $dono[$u] -or $dono[$u].Count -ne 1) { continue }; $vis[$u] = 1; $bg = Get-AnNum $m.Groups[3].Value '\bbg:\s*([\d.]+)'; @{ P = $dono[$u][0]; Pc = 100 * (Get-AnNum $m.Groups[2].Value '([\d.]+)') / $tot; Bg = $(if ($null -ne $bg) { 100 * $bg / $tot } else { $null }) } }) | Where-Object { $_.Pc -ge 2 } | Sort-Object { $_.Pc } -Descending | Select-Object -First 5 })
    $n = @{}; foreach ($m in [regex]::Matches("$($R.Sinal)", '(?m)^\s+(none|poor|moderate|good|great)\s+((?:\d+(?:ms|d|h|m|s)\s*)+)')) { if (-not $n.ContainsKey($m.Groups[1].Value)) { $n[$m.Groups[1].Value] = (Get-BatSeg $m.Groups[2].Value) / 3600 } }
    $b.FracoH = if ($n.Count) { [double]$n['none'] + [double]$n['poor'] } else { $null }; $h = 0.0; foreach ($m in [regex]::Matches("$($R.Hz)", '([\d.]+)')) { $v = Get-AnNum $m.Value '([\d.]+)'; if ($v -gt $h -and $v -le 240) { $h = $v } }; $b.HzMax = if ($h) { [int][math]::Round($h) } else { $null }
    $b
}
function Format-BatMin([string]$T) { $T = $T -replace '\..*$', ''; if ($T) { $T.Substring(0, 1).ToLower() + $T.Substring(1) } }
function Format-BatH([double]$H) { $m = [int][math]::Round($H * 60); if ($m -lt 60) { "$m min" } else { "$([math]::Floor($m / 60)) h$(if ($m % 60) { " $($m % 60) min" })" } }
function Format-BatPc([double]$P) { $P.ToString('0.0', [Globalization.CultureInfo]::GetCultureInfo('pt-BR')) + '% por hora' }
# limites de costume: parado até 1,5% por hora; com a tela ligada até 15% por hora
function Get-BatVeredito($B, $D) {
    if ($null -eq $B.On -and $null -eq $B.Off) { return @{ St = 'pouco'; T = 'Ainda não dá para concluir'; D = "$(if ($null -ne $B.TotH) { "Só há $(Format-BatH $B.TotH) de uso desde a última carga. " } else { 'O celular não informou o uso desde a última carga. ' })Use o celular normalmente e rode de novo no fim do dia, antes de carregar." } }
    $on = $B.On -gt 15; $off = $B.Off -gt 1.5; $gasta = $D.SaudePct -and $D.SaudePct -lt 80
    $r = if ($on -and $off) { @{ St = 'ambos'; T = 'Cai rápido usando e também parado'; D = 'Comece pelo que gasta parado: é gasto sem você aproveitar nada.' } } elseif ($off) { @{ St = 'off'; T = 'O problema é o gasto com o celular parado'; D = 'Com a tela apagada ele deveria quase não gastar. O comum é app em segundo plano, sinal fraco ou tela sempre ativa.' } } elseif ($on) { @{ St = 'on'; T = 'O problema é o gasto com a tela ligada'; D = 'O comum é brilho alto, taxa de atualização alta, jogo ou vídeo por muito tempo.' } } else { @{ St = 'ok'; T = 'O gasto está dentro do comum'; D = $(if ($gasta) { 'Se mesmo assim dura pouco, a causa provável é a bateria gasta.' } else { 'Se mesmo assim parece pouco, compare as horas de tela ligada: usar mais tempo gasta mais.' }) } }
    if ($gasta) { $r.D += " A bateria está com $($D.SaudePct)% da capacidade original, e isso encurta o dia." }; $r
}
function Get-BatItens($D, $B, [scriptblock]$Nome) {
    $c = $D.Cfg; $l = New-Object Collections.ArrayList; $v = (Get-BatVeredito $B $D).St; $of = $v -in 'off', 'ambos'; $on = $v -in 'on', 'ambos'
    foreach ($i in @(Get-AnItens $D $null (Get-Date) $Nome | Where-Object { $_.Id -in 'fundo', 'tela', 'adapt', 'busca', 'acesa' })) { $i.G = 'bat'; $i.Peso = @{ fundo = 80; tela = 40; adapt = 35; busca = 20; acesa = 15 }[$i.Id] + $(if ($i.Id -eq 'fundo' -and $of) { 30 }); if ($i.Id -in 'fundo', 'busca') { $i.M = 'off' }; [void]$l.Add($i) }
    $rm = $c['secure refresh_rate_mode']; $pk = 0.0; $hz = if ($B.HzMax -gt 60) { $B.HzMax } else { 0 }
    $ac = if ($rm -in '1', '2') { Get-AnAjuste 'secure' 'refresh_rate_mode' '0' $rm 'Tela em 60 Hz' } elseif ($rm -notmatch '^\d$' -and [double]::TryParse($c['system peak_refresh_rate'], 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$pk) -and $pk -gt 60) { if (-not $hz) { $hz = [int]$pk }; Get-AnAjuste 'system' 'peak_refresh_rate' '60.0' $c['system peak_refresh_rate'] 'Tela em 60 Hz' }
    if ($ac) { [void]$l.Add(@{ Id = 'hz'; G = 'bat'; N = "Tela em taxa alta$(if ($hz) { ", até $hz Hz" })"; D = 'Deixa tudo mais fluido e gasta mais. O Android não diz quanto disso é dos Hz e quanto é do brilho, por isso vale testar.'; F = 'Limitar a 60 Hz.'; C = "Tela em 60 Hz$(if ($hz) { " (hoje: até $hz Hz)" })"; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $false; M = 'on'; Peso = 50 + $(if ($on) { 30 }); Ac = @($ac) }) }
    $br = 0.0; if ($c['system screen_brightness_mode'] -eq '0' -and [double]::TryParse($c['system screen_brightness'], 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$br) -and $br -ge 150 -and $br -le 255) { [void]$l.Add(@{ Id = 'brilho'; G = 'bat'; N = "Brilho fixo em $([int][math]::Round(100 * $br / 255))%"; D = 'O brilho costuma ser o que mais pesa na tela. Fixo no alto, ele gasta isso até no escuro.'; F = 'Ligar o brilho automático.'; C = 'Ligar o brilho automático'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $false; M = 'on'; Peso = 55 + $(if ($on) { 35 }); Ac = @(Get-AnAjuste 'system' 'screen_brightness_mode' '1' '0' 'Brilho automático ligado') }) }
    $aod = if ($c['system aod_mode'] -match '^\d+$') { if ($c['system aod_mode'] -ne '0' -and $c['system aod_tap_to_show_mode'] -ne '1') { Get-AnAjuste 'system' 'aod_mode' '0' $c['system aod_mode'] 'Tela sempre ativa desligada' } } elseif ($c['secure doze_always_on'] -eq '1') { Get-AnAjuste 'secure' 'doze_always_on' '0' '1' 'Tela sempre ativa desligada' }
    if ($aod) { [void]$l.Add(@{ Id = 'aod'; G = 'bat'; N = 'Tela sempre ativa ligada'; D = 'O relógio que fica aceso com o celular bloqueado. Gasta um pouco o dia inteiro.'; F = 'Desligar a tela sempre ativa.'; C = 'Desligar a tela sempre ativa'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $false; M = 'off'; Peso = 45 + $(if ($of) { 25 }); Ac = @($aod) }) }
    if ($B.FracoH -ge 1 -and $B.TotH -and $B.FracoH / $B.TotH -ge 0.15) { [void]$l.Add(@{ Id = 'sinal'; G = 'dica'; N = "Sinal fraco da operadora por $(Format-BatH $B.FracoH)"; D = 'Com sinal ruim, o celular aumenta a força da antena para não cair.'; F = 'Use Wi-Fi onde o sinal é ruim. Sem Wi-Fi à noite, o modo avião resolve.'; Peso = 60 + $(if ($of) { 25 }) }) }
    if ($D.SaudePct -and $D.SaudePct -lt 80) { [void]$l.Add(@{ Id = 'saude'; G = 'dica'; N = "Bateria com $($D.SaudePct)% da capacidade original"; D = 'Desgaste não se corrige com configuração.'; F = 'Trocar a bateria em assistência.'; Peso = 90 }) }
    @($l | Sort-Object { -[int]$_.Peso })
}
# compara antes e depois de uma única mudança
function Get-BatComparacao($T, $B, [datetime]$Agora) {
    $q = [datetime]::ParseExact("$($T.Quando)", 'yyyy-MM-dd HH:mm', [Globalization.CultureInfo]::InvariantCulture); $h = ($Agora - $q).TotalHours; $d = if ($T.M -eq 'off') { $B.Off } else { $B.On }; $a = [double]$T.Antes
    $falta = if ($T.M -eq 'off') { 'pelo menos 3 horas com a tela apagada' } else { 'pelo menos 1 hora de tela ligada' }
    if ($B.TotH -gt $h + 0.1) { return @{ St = 'cedo'; Antes = $a; Msg = 'Ainda há uso de antes da mudança nesta contagem. Carregue até 100%, use um dia normal e analise de novo.' } }
    if ($null -eq $d) { return @{ St = 'cedo'; Antes = $a; Msg = "Falta uso para comparar: $falta desde a última carga." } }
    $df = 100 * ($a - $d) / $a; $r = @{ Antes = $a; Depois = $d; Df = $df }
    if ($df -ge 25) { $r.St = 'ok'; $r.T = 'ajudou bastante' } elseif ($df -ge 10) { $r.St = 'ok'; $r.T = 'ajudou um pouco' } elseif ($df -gt -10) { $r.St = 'nada'; $r.T = 'quase não mudou' } else { $r.St = 'nada'; $r.T = 'não ajudou' }
    $r.Msg = if ($r.St -eq 'ok') { 'Um dia nunca é igual ao outro. Se puder, confirme com mais um dia parecido.' } else { 'Pelo que foi medido, não era essa a causa. Dá para voltar e testar outra coisa.' }; $r
}
# >>> bateria-fim

$script:BatFun = [regex]::Match([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Bateria.ps1')), '(?s)# >>> bateria\r?\n(.*?)# >>> bateria-fim').Groups[1].Value
$jobBateria = {
    . ([scriptblock]::Create($Arg.Fun)); $R = @{ K = 'And'; Cfg = @{} }; $arq = '/data/local/tmp/rodin_bs.txt'; $n = 0; function Etapa { Send 'AnEtapa' @{ K = 'And'; N = $n } }
    try {
        Etapa; $R.Sn = A shell 'getprop ro.serialno'; if ("$($R.Sn)" -match 'error:|not found|offline|unauthorized') { throw 'o aparelho não respondeu' }
        $R.Mod = A shell 'getprop ro.product.model'; $R.And = A shell 'getprop ro.build.version.release'; $R.Bat = A shell 'dumpsys battery'
        [void](A shell "dumpsys batterystats --charged > $arq"); $R.Resumo = A shell "grep -E 'Time on battery|Screen on:|Amount discharged' $arq | head -20"; $R.Partes = A shell "grep -A 60 'Estimated power use' $arq | grep -v UID"; $n++; Etapa
        $R.Gasto = A shell "grep -E 'Computed drain|^ *UID u0a' $arq"; $R.Uids = A shell 'pm list packages -U -3'; $n++; Etapa
        $R.Sinal = A shell "grep -A 6 'Phone signal levels' $arq | head -7"; [void](A shell "rm -f $arq"); $n++; Etapa
        $R.Hz = A shell "dumpsys display | grep -o 'fps=[0-9.]*' | sort -u"
        foreach ($c in 'system screen_off_timeout', 'system screen_brightness', 'system screen_brightness_mode', 'system peak_refresh_rate', 'secure refresh_rate_mode', 'system aod_mode', 'system aod_tap_to_show_mode', 'secure doze_always_on', 'global adaptive_battery_management_enabled', 'global wifi_scan_always_enabled', 'global ble_scan_always_enabled', 'global stay_on_while_plugged_in') { $R.Cfg[$c] = A shell "settings get $c" }; $n++; Etapa
        Send 'BatPronto' @{ K = 'And'; Ser = $Ser; D = (Get-AnDados $R); B = (Get-BatDados $R) }
    } catch { Send 'AnPronto' @{ K = 'And'; Ser = $Ser; Erro = $(if ($_.Exception.Message -match 'não respondeu|not found|offline|unauthorized|no devices') { 'o aparelho não respondeu. Confira se ele ainda está conectado' } else { $_.Exception.Message }) } }
}
function Start-Bateria {
    if ($script:An.And.Fase -in 'lendo', 'corrigindo') { return }; if (-not (Need-For 'And')) { Show-Aviso 'Conecte o celular primeiro.' 'Está descarregando rápido'; return }
    $ser = Get-Ser 'And'; $script:An.And = @{ Fase = 'lendo'; N = 0; Ser = $ser; Modo = 'bat' }; Show-Analise 'And'; Start-Task 'Investigar a bateria' $jobBateria @{ Fun = "$($script:AnFun)`n$($script:BatFun)" } $ser
}
$Handlers['BatPronto'] = { param($v) $te = Get-BatTeste $v.D.Sn
    # a mudança em teste foi desfeita por outro lugar (Central Desfazer): não há mais o que comparar
    if ($te -and -not @($script:Cfg.Mudancas | Where-Object { $_ -and $_.Id -eq $te.Mud }).Count) { $script:Cfg.BatTeste = $null; Save-Cfg; $te = $null; Log 'O teste de bateria foi encerrado: a mudança já tinha sido desfeita.' }
    $it = @(Get-BatItens $v.D $v.B $script:AnNome); foreach ($i in $it) { $i.On = [bool]$i.Marca -and -not $te }; $script:An.And = @{ Fase = 'pronto'; Modo = 'bat'; Ser = $v.Ser; D = $v.D; B = $v.B; It = $it; Ult = (Get-Date) }; Show-Analise 'And' }
function Get-BatTeste($Sn) { $t = $script:Cfg.BatTeste; if ($t -and $t.Sn -and "$($t.Sn)" -eq "$Sn") { $t } else { $null } }
function Start-BatTeste($It) {
    $a = $script:An.And; $x = if ($It.M -eq 'off') { $a.B.Off } else { $a.B.On }; if ($null -eq $x) { Show-Aviso $(if ($It.M -eq 'off') { 'Para testar isso, preciso antes de pelo menos 3 horas com a tela apagada desde a última carga.' } else { 'Para testar isso, preciso antes de pelo menos 1 hora de tela ligada desde a última carga.' }) 'Testar antes'; return }
    if (Get-BatTeste $a.D.Sn) { Show-Aviso 'Já existe um teste em andamento neste celular. Termine ou cancele o outro: com duas mudanças juntas não dá para saber qual ajudou.' 'Testar antes'; return }
    if ((Get-Ser 'And') -ne $a.Ser) { Show-Aviso 'O aparelho conectado mudou depois da análise. Analise de novo.' 'Testar antes'; return }
    $ac = @(Get-AnAcoes $It); if (-not $ac.Count) { return }
    if (-not (Confirm "Hoje: $(Format-BatPc $x) com a tela $(if ($It.M -eq 'off') { 'apagada' } else { 'ligada' }).`n`n1. O ROdin muda só isto: $(Format-BatMin $It.F).`n2. Carregue até 100% e use um dia parecido com hoje.`n3. Antes de carregar, conecte e clique em Está descarregando rápido.`n`nNão mude outra coisa enquanto isso. Dá para voltar quando quiser." 'Começar o teste?' 'Começar')) { return }
    $script:BatPend = @{ Sn = "$($a.D.Sn)"; Mod = $a.D.Mod; N = $It.N; F = $It.F; M = $It.M; Antes = $x; Total = $ac.Count }
    $a.Fase = 'corrigindo'; Show-Analise 'And'; Start-Task 'Começar o teste de bateria' $jobAnCorrigir @{ K = 'And'; Fun = $script:AnFun; Ac = $ac; Sn = $a.D.Sn; Mod = $a.D.Mod } $a.Ser
}
function Save-BatTeste($V) {
    $p = $script:BatPend; $script:BatPend = $null; if (-not $p) { return }; if ($V.N -ne $p.Total -or -not @($V.Volta).Count) { Show-Aviso 'O celular não aceitou a mudança, então o teste não começou.' 'Testar antes'; return }
    $m = @($script:Cfg.Mudancas)[-1]; $t = [pscustomobject]@{ Sn = $p.Sn; Mod = $p.Mod; N = $p.N; F = $p.F; M = $p.M; Antes = [math]::Round($p.Antes, 2); Quando = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Mud = $m.Id }
    if ($script:Cfg -is [hashtable]) { $script:Cfg.BatTeste = $t } else { $script:Cfg | Add-Member -NotePropertyName BatTeste -NotePropertyValue $t -Force }; Save-Cfg
}
function Stop-BatTeste([bool]$Volta) {
    $t = $script:Cfg.BatTeste; if (-not $t) { return }
    if ($Volta) { $m = @($script:Cfg.Mudancas | Where-Object { $_ -and $_.Id -eq $t.Mud })[0]; if ($m) { Undo-Mudanca $m; if (@($script:Cfg.Mudancas | Where-Object { $_ -and $_.Id -eq $t.Mud }).Count) { return } } }   # não voltou: o teste continua
    $script:Cfg.BatTeste = $null; Save-Cfg; $script:An.And = @{ Fase = 'nada' }; Show-Analise 'And'
}
function Save-BatRelatorio {
    $a = $script:An.And; $v = Get-BatVeredito $a.B $a.D; $l = @("ROdin - bateria de $($a.D.Mod), Android $($a.D.And)", (Get-Date -Format 'dd/MM/yyyy HH:mm'), '', $v.T, $v.D, '')
    $l += "Tela ligada: $(if ($a.B.OnH) { Format-BatH $a.B.OnH } else { 'sem dado' }), caiu $($a.B.OnP)%$(if ($null -ne $a.B.On) { ", $(Format-BatPc $a.B.On)" })", "Tela apagada: $(if ($a.B.OffH) { Format-BatH $a.B.OffH } else { 'sem dado' }), caiu $($a.B.OffP)%$(if ($null -ne $a.B.Off) { ", $(Format-BatPc $a.B.Off)" })", "Saúde da bateria: $(if ($a.D.SaudePct) { "$($a.D.SaudePct)%" } else { 'o celular não informa' })", '', 'ESTIMATIVA DO ANDROID'; foreach ($p in $a.B.Partes) { $l += "- $($p.N): $([int][math]::Round($p.Pc))%" }; $l += '', 'APPS QUE MAIS GASTARAM'; foreach ($p in $a.B.Apps) { $l += "- $(& $script:AnNome $p.P): $([int][math]::Round($p.Pc))%$(if ($null -ne $p.Bg) { ", $([int][math]::Round($p.Bg))% em segundo plano" })" }
    $l += '', 'CAUSAS'; foreach ($i in $a.It) { $l += "- $($i.N). $($i.D) $($i.F)" }; $l += '', 'CONFIGURAÇÕES'; foreach ($k in ($a.D.Cfg.Keys | Sort-Object)) { $l += "$k = $($a.D.Cfg[$k])" }
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) ("ROdin-Bateria-{0}-{1:yyyyMMdd-HHmm}.txt" -f ($a.D.Mod -replace '[^\w-]', '_'), (Get-Date)); [IO.File]::WriteAllLines($f, [string[]]$l, (New-Object Text.UTF8Encoding $true)); Log "Relatório salvo em $f"; if (-not $script:AnTeste) { Start-Process notepad.exe "`"$f`"" }; $f
}
function Show-Bateria($p, $a, [bool]$est) {
    $li = { param($e, $d, $m) $x = New-CjLado $e $d; $x.Margin = $m; $x }; $dad = $a.B; $v = Get-BatVeredito $dad $a.D
    # teste em andamento
    $t = Get-BatTeste $a.D.Sn; if ($t) {
        $r = Get-BatComparacao $t $dad (Get-Date); $c = New-CjCartao; $c.B.BorderBrush = Brush $AccentHex; [void]$c.S.Children.Add((New-CjT "Teste: $(Format-BatMin $t.F)" 17 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT "Começou em $([datetime]::ParseExact("$($t.Quando)", 'yyyy-MM-dd HH:mm', $null).ToString('dd/MM HH:mm')). Gasto com a tela $(if ($t.M -eq 'off') { 'apagada' } else { 'ligada' })." 13 '#9A9AA5'))
        $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Rows = 1; $g.Margin = '0,12,0,0'; foreach ($q in @(@('Antes', (Format-BatPc $r.Antes), '#FFFFFF'), @('Depois', $(if ($null -ne $r.Depois) { Format-BatPc $r.Depois } else { 'ainda não' }), '#FFFFFF'), @('Resultado', $(if ($r.T) { $r.T } else { 'aguardando uso' }), $(if ($r.St -eq 'ok') { '#3DDC84' } elseif ($r.St -eq 'nada') { '#F5B83D' } else { '#C8C8D0' })))) { $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT $q[0] 12.5 '#9A9AA5')); [void]$s.Children.Add((New-CjT $q[1] 17 $q[2] 'SemiBold')); [void]$g.Children.Add($s) }; [void]$c.S.Children.Add($g)
        $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $b = New-CjBtn 'Voltar como era' 'Ghost' $null { Stop-BatTeste $true }; $b.Margin = '0,0,8,0'; [void]$bs.Children.Add($b); if ($r.St -ne 'cedo') { [void]$bs.Children.Add((New-CjBtn 'Manter a mudança' $(if ($r.St -eq 'ok') { '' } else { 'Ghost' }) $null { Stop-BatTeste $false })) }
        $m = New-CjT $r.Msg 13 '#C8C8D0'; $m.VerticalAlignment = 'Center'; $m.Margin = '0,0,12,0'; [void]$c.S.Children.Add((& $li $m $bs '0,14,0,0')); [void]$p.Children.Add($c.B) }
    $g = New-Object Windows.Controls.Grid; foreach ($w in $(if ($est) { @(1) } else { @(1, 1) })) { $cd = New-Object Windows.Controls.ColumnDefinition; $g.ColumnDefinitions.Add($cd) }; foreach ($w in 0, 1) { $rd = New-Object Windows.Controls.RowDefinition; $rd.Height = 'Auto'; $g.RowDefinitions.Add($rd) }
    # veredito, com a queda por hora
    $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT $v.T 19 $(switch ($v.St) { 'ok' { '#3DDC84' } 'pouco' { '#FFFFFF' } default { '#F5B83D' } }) 'SemiBold')); $x = New-CjT $v.D 13 '#C8C8D0'; $x.Margin = '0,3,0,10'; [void]$c.S.Children.Add($x)
    foreach ($q in @(@('Com a tela ligada', $dad.OnH, $dad.On, 15), @('Com a tela apagada', $dad.OffH, $dad.Off, 1.5))) { [void]$c.S.Children.Add((& $li (New-CjT "$($q[0])$(if ($null -ne $q[1]) { " ($(Format-BatH $q[1]))" })" 14) (New-CjT $(if ($null -ne $q[2]) { Format-BatPc $q[2] } elseif ($null -ne $q[1]) { 'pouco uso' } else { 'sem dado' }) 15 $(if ($null -eq $q[2]) { '#9A9AA5' } elseif ($q[2] -gt $q[3]) { '#F5B83D' } else { '#3DDC84' }) 'SemiBold') '0,6,0,0')) }
    $x = New-CjT 'O comum é até 15% por hora com a tela ligada e até 1,5% com ela apagada. Jogos e vídeo passam disso.' 12.5 '#9A9AA5'; $x.Margin = '0,8,0,8'; [void]$c.S.Children.Add($x)
    [void]$c.S.Children.Add((& $li (New-CjT 'Saúde da bateria' 14) (New-CjSelo $(if ($a.D.SaudePct) { "$($a.D.SaudePct)%$(if ($a.D.SaudePct -ge 80) { ', não é ela' })" } elseif ($a.D.SaudeTx) { "$($a.D.SaudeTx), segundo o Android" } else { 'sem dado' }) $(if ($a.D.SaudePct -ge 80) { 'ok' } elseif ($a.D.SaudePct) { 'aviso' } else { 'neutro' })) '0,2,0,0')); [void]$g.Children.Add($c.B)
    # estimativa do Android e apps
    $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Para onde foi, pela conta do Android' 16 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT 'É estimativa. O gasto da tela costuma sair menor do que é.' 12.5 '#9A9AA5'))
    if (-not $dad.Partes.Count) { $x = New-CjT 'O celular não informou, ou ainda gastou pouco desde a última carga.' 13.5 '#C8C8D0'; $x.Margin = '0,10,0,0'; [void]$c.S.Children.Add($x) }
    $cor = @{ 'Tela' = $AccentHex; 'Apps e processador' = '#3DDC84'; 'Rede da operadora' = '#C084FC'; 'Tela sempre ativa' = '#F5B83D'; 'Wi-Fi e Bluetooth' = '#22D3EE'; 'Outros' = '#7F8CA8' }; $mx = (@($dad.Partes | ForEach-Object { $_.Pc }) | Measure-Object -Maximum).Maximum
    foreach ($q in $dad.Partes) { $r = New-Object Windows.Controls.Grid; $r.Margin = '0,8,0,0'; foreach ($w in -138, 1, -44) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = Get-CjLargura $w; $r.ColumnDefinitions.Add($cd) }; [void]$r.Children.Add((New-CjT $q.N 13)); $f = New-Object Windows.Controls.Grid; $f.Height = 10; $f.VerticalAlignment = 'Center'
        foreach ($w in $q.Pc, [math]::Max(0.001, $mx - $q.Pc)) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = New-Object Windows.GridLength $w, 'Star'; $f.ColumnDefinitions.Add($cd) }; $z = New-Object Windows.Controls.Border; $z.CornerRadius = 5; $z.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString($cor[$q.N]); [void]$f.Children.Add($z); [Windows.Controls.Grid]::SetColumn($f, 1); [void]$r.Children.Add($f); $x = New-CjT "$([int][math]::Round($q.Pc))%" 13 '#FFFFFF' 'SemiBold'; $x.HorizontalAlignment = 'Right'; [Windows.Controls.Grid]::SetColumn($x, 2); [void]$r.Children.Add($x); [void]$c.S.Children.Add($r) }
    if ($dad.Apps.Count) { $x = New-CjT 'Apps que mais gastaram' 14 '#FFFFFF' 'SemiBold'; $x.Margin = '0,14,0,2'; [void]$c.S.Children.Add($x); foreach ($q in $dad.Apps) { [void]$c.S.Children.Add((& $li (New-CjT (& $script:AnNome $q.P) 13) (New-CjT "$([int][math]::Round($q.Pc))%$(if ($q.Bg -ge 1) { " · $([int][math]::Round($q.Bg))% sem você ver" })" 13 $(if ($q.Bg -ge 3) { '#F5B83D' } else { '#C8C8D0' })) '0,4,0,0')) } }
    if ($est) { [Windows.Controls.Grid]::SetRow($c.B, 1) } else { [Windows.Controls.Grid]::SetColumn($c.B, 1) }; [void]$g.Children.Add($c.B); [void]$p.Children.Add($g)
    # causas
    $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'O que pode estar causando' 17 '#FFFFFF' 'SemiBold')); $n = @($a.It | Where-Object { $_.G -eq 'bat' }); $x = New-CjT $(if ($n.Count) { 'Da causa mais provável para a menos provável. Marque para corrigir, ou teste uma por vez para ter certeza.' } elseif ($a.It.Count) { 'Nada para corrigir por aqui, só dicas.' } else { 'Não achei nenhuma configuração que explique o gasto.' }) 13 '#9A9AA5'; $x.Margin = '0,0,0,8'; [void]$c.S.Children.Add($x)
    foreach ($i in $a.It) {
        $l = New-Object Windows.Controls.Grid; foreach ($w in @(-34, 1) + $(if ($est) { @(-126) } else { @(-250, -130) })) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = Get-CjLargura $w; $l.ColumnDefinitions.Add($cd) }; $ult = $l.ColumnDefinitions.Count - 1
        $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,14,0'; $s.VerticalAlignment = 'Center'; [void]$s.Children.Add((New-CjT $i.N 14 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT $i.D 12.5 '#9A9AA5')); [Windows.Controls.Grid]::SetColumn($s, 1); [void]$l.Children.Add($s)
        if ($i.G -eq 'bat') { $k = New-Object Windows.Controls.CheckBox; $k.IsChecked = [bool]$i.On; $k.Tag = $i; $k.Margin = '0'; $k.VerticalAlignment = 'Center'; $k.Add_Click({ param($o) $i = $o.Tag; if ($o.IsChecked -and $i.Apps -and -not @($i.Apps | Where-Object { $_.On }).Count) { $o.IsChecked = $false; Select-AnApps 'And' $i; return }; $i.On = [bool]$o.IsChecked; Show-Analise 'And' }); [void]$l.Children.Add($k) }
        $f = New-Object Windows.Controls.StackPanel; $f.VerticalAlignment = 'Center'; [void]$f.Children.Add((New-CjT $i.F 13 '#E4E4EA')); $w = New-Object Windows.Controls.WrapPanel
        $bt = New-Object Collections.ArrayList; if ($i.Apps) { [void]$bt.Add(@{ T = "Escolher ($(@($i.Apps | Where-Object { $_.On }).Count) de $(@($i.Apps).Count))"; A = { param($o) Select-AnApps 'And' $o.Tag } }) }; if ($i.M -and -not $t) { [void]$bt.Add(@{ T = 'Testar antes'; A = { param($o) Start-BatTeste $o.Tag } }) }
        foreach ($q in $bt) { $b = New-CjBtn $q.T 'Ghost' $i $q.A; $b.MinHeight = 28; $b.Padding = '10,2'; $b.FontSize = 12.5; $b.Margin = '0,5,6,0'; [void]$w.Children.Add($b) }; if ($w.Children.Count) { [void]$f.Children.Add($w) }
        $e = New-CjSelo $(if ($i.G -eq 'bat') { $i.Selo } else { 'só dica' }) $(if ($i.G -eq 'bat') { $i.Cor } else { 'neutro' }); $e.HorizontalAlignment = 'Right'; if ($est) { $f.Margin = '0,5,0,0'; [void]$s.Children.Add($f) } else { $f.Margin = '0,0,12,0'; [Windows.Controls.Grid]::SetColumn($f, 2); [void]$l.Children.Add($f) }; [Windows.Controls.Grid]::SetColumn($e, $ult); [void]$l.Children.Add($e)
        $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,10,0,10'; $z.Child = $l; [void]$c.S.Children.Add($z) }
    $m = @($n | Where-Object { $_.On }); $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $b = New-CjBtn 'Salvar relatório' 'Ghost' $null { [void](Save-BatRelatorio) }; $b.Margin = '0,0,8,0'; [void]$bs.Children.Add($b); if ($n.Count) { $b = New-CjBtn $(if ($m.Count) { "Corrigir $($m.Count) $(if ($m.Count -gt 1) { 'itens' } else { 'item' })" } else { 'Corrigir' }) '' $null { Invoke-AnCorrigir 'And' }; $b.IsEnabled = $m.Count -gt 0; [void]$bs.Children.Add($b) }
    $x = New-CjT $(if ($m.Count -gt 1) { 'Corrigindo tudo junto, você não vai saber qual delas era a causa.' } elseif ($m.Count) { '1 marcado' } else { $(if ($t) { 'Teste em andamento: melhor não mudar mais nada até terminar.' } else { 'Nada marcado.' }) }) 13 '#9A9AA5'; $x.VerticalAlignment = 'Center'; $x.Margin = '0,0,12,0'; $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,14,0,0'; $z.Child = New-CjLado $x $bs; [void]$c.S.Children.Add($z); [void]$p.Children.Add($c.B)
}

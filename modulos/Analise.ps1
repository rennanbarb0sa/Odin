# ROdin - análise do celular ou da TV com um clique (1.2.39)
# 1) só lê; 2) mostra o diagnóstico e o que dá para corrigir; 3) aplica só o que foi marcado, confirma antes, lê de novo e guarda o Desfazer.

# >>> analise
function Get-AnNum([string]$T, [string]$Rx) { $m = [regex]::Match($T, $Rx); $d = 0.0; if ($m.Success -and [double]::TryParse($m.Groups[1].Value, 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { $d } else { $null } }
function Get-AnSoma([string]$T, [string]$Nome) { $m = [regex]::Match($T, [regex]::Escape($Nome) + ':\s*\[([\d,\s-]*)\]'); if (-not $m.Success) { return $null }; $s = 0.0; foreach ($x in ($m.Groups[1].Value -split ',')) { $n = 0.0; if ([double]::TryParse($x.Trim(), 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$n) -and $n -gt 0) { $s += $n } }; $s }
# transforma o que o aparelho respondeu em números. O que ele não informa fica $null, nunca é adivinhado
function Get-AnDados($R) {
    $d = @{ K = $R.K; Mod = "$($R.Mod)".Trim(); And = "$($R.And)".Trim(); Patch = "$($R.Patch)".Trim(); Sn = "$($R.Sn)".Trim() }
    $b = "$($R.Bat)"; $d.Nivel = Get-AnNum $b '(?m)^\s*level:\s*(\d+)'; $t = Get-AnNum $b '(?m)^\s*temperature:\s*(-?\d+)'; $d.Temp = if ($t) { $t / 10 } else { $null }
    $h = Get-AnNum $b '(?m)^\s*health:\s*(\d+)'; $d.SaudeTx = if ($h) { @{ 2 = 'boa'; 3 = 'superaquecida'; 4 = 'esgotada'; 5 = 'com sobretensão'; 6 = 'com falha'; 7 = 'fria' }[[int]$h] } else { $null }
    $a = Get-AnNum $b '(?im)^\s*mSavedBatteryAsoc:\s*(-?\d+)'; $d.SaudePct = if ($a -ge 1 -and $a -le 100) { [int]$a } else { $null }
    $mt = Get-AnNum "$($R.Mem)" 'MemTotal:\s+(\d+)'; $ma = Get-AnNum "$($R.Mem)" 'MemAvailable:\s+(\d+)'; $d.MemT = if ($mt) { $mt * 1KB } else { $null }; $d.MemA = if ($ma) { $ma * 1KB } else { $null }
    foreach ($ln in ("$($R.Df)" -split "`r?`n")) { $m = [regex]::Match($ln, '\s(\d{4,})\s+(\d+)\s+(\d+)\s+\d+%'); if ($m.Success) { $d.Tot = [double]$m.Groups[1].Value * 1KB; $d.Livre = [double]$m.Groups[3].Value * 1KB } }
    $d.Cache = Get-AnSoma "$($R.Disco)" 'Cache Sizes'; $d.Rssi = Get-AnNum "$($R.Wifi)" 'RSSI:\s*(-\d+)'; $up = Get-AnNum "$($R.Up)" '^\s*([\d.]+)'; $d.Dias = if ($null -ne $up) { $up / 86400 } else { $null }
    $d.Cfg = @{}; foreach ($k in @($R.Cfg.Keys)) { $v = "$($R.Cfg[$k])".Trim(); $d.Cfg[$k] = if ($v -match '^[\w.,:-]*$') { $v } else { '?' } }
    # gasto de bateria em segundo plano, pela estimativa do próprio Android. Só conta com pelo menos 300 mAh gastos desde a última carga
    $d.Fundo = @(); $e = "$($R.Gasto)"; $tot = Get-AnNum $e 'Computed drain:\s*([\d.]+)'; $d.Gasto = $tot
    if ($tot -ge 300) {
        $dono = @{}; foreach ($m in [regex]::Matches("$($R.Uids)", '(?m)^package:([\w.]+)\s+uid:(\d+)')) { $u = [int]$m.Groups[2].Value; if (-not $dono[$u]) { $dono[$u] = @() }; $dono[$u] += $m.Groups[1].Value }
        $vis = @{}; $d.Fundo = @(@(foreach ($m in [regex]::Matches($e, '(?m)^\s*UID u0a(\d+):\s*([\d.]+)([^\r\n]*)\r?$')) {
            $u = 10000 + [int]$m.Groups[1].Value; if ($vis[$u] -or -not $dono[$u] -or $dono[$u].Count -ne 1) { continue }; $vis[$u] = 1; $bg = Get-AnNum $m.Groups[3].Value '\bbg:\s*([\d.]+)'; $fg = Get-AnNum $m.Groups[3].Value '\bfg:\s*([\d.]+)'
            if ($null -eq $bg) { continue }; $pc = 100 * $bg / $tot; if ($pc -ge 3 -and $bg -gt [double]$fg) { @{ P = $dono[$u][0]; Pc = $pc } } }) | Sort-Object { $_.Pc } -Descending) }
    $d.SemUso = @($R.SemUso | Where-Object { $_ -and "$($_.Pkg)" -match '^[\w.]+$' }); $d.Dup = $R.Dup; $d
}
# apps em que limitar ou desativar faz mais mal do que bem: conversas, alarmes, teclado, tela inicial, relógio, saúde, bancos e senhas
$script:AnNunca = '(?i)whatsapp|telegram|signal|messag|messeng|\bmms\b|dialer|incall|telecom|contacts|clock|alarm|keyboard|inputmethod|honeyboard|launcher|systemui|authenticator|password|bitwarden|1password|wear|watch|health|fitness|bank|banco|itau|bradesco|santander|nubank|nu\.production|caixa|inter\.|picpay|mercadopago|gov\.br|vpn|findmy|security|\.gms$|\.gsf$|vending|webview|accessib|talkback'
function Get-AnAjuste([string]$Ns, [string]$Ch, [string]$Quer, [string]$Hoje, [string]$Rot) { @{ Rot = $Rot; Ler = "settings get $Ns $Ch"; Quer = "^$([regex]::Escape($Quer))$"; Faz = "settings put $Ns $Ch $Quer"; Volta = $(if (-not $Hoje -or $Hoje -eq 'null') { "settings delete $Ns $Ch" } else { "settings put $Ns $Ch $Hoje" }) } }
function Format-AnSeg([double]$Ms) { $s = $Ms / 1000; if ($s -ge 86400) { 'nunca' } elseif ($s -ge 60) { $m = [math]::Round($s / 60, 1); "$m minuto$(if ($m -ne 1) { 's' })" } else { "$([int]$s) segundos" } }
function Format-AnTam([double]$B) { $c = [Globalization.CultureInfo]::GetCultureInfo('pt-BR'); if ($B -ge 1GB) { ($B / 1GB).ToString('N1', $c) + ' GB' } else { ($B / 1MB).ToString('N0', $c) + ' MB' } }
# o diagnóstico. G: vale (vale corrigir), melhora (pode melhorar), parte (para fazer à parte)
function Get-AnItens($D, $Fotos, [datetime]$Agora, [scriptblock]$Nome) {
    $tv = $D.K -eq 'Tv'; $o = if ($tv) { 'a TV' } else { 'o celular' }; $l = New-Object Collections.ArrayList; $pu = if ($D.Tot) { 100 * ($D.Tot - $D.Livre) / $D.Tot } else { $null }
    $fu = @($D.Fundo | Where-Object { $_.P -notmatch $script:AnNunca })
    if ($fu.Count -and -not $tv) { [void]$l.Add(@{ Id = 'fundo'; G = 'vale'; N = "$($fu.Count) app$(if ($fu.Count -gt 1) { 's' }) gasta$(if ($fu.Count -gt 1) { 'm' }) bateria sem você usar"; D = "$((@($fu | Select-Object -First 3) | ForEach-Object { "$(& $Nome $_.P) $([int][math]::Round($_.Pc))%" }) -join ', ') do gasto desde a última carga, em segundo plano. É uma estimativa do Android."; F = 'Limitar em segundo plano. Eles podem não avisar nada até você abrir.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $true; Tp = 'fundo'; Apps = @($fu | ForEach-Object { @{ P = $_.P; Nome = (& $Nome $_.P); Info = "$([int][math]::Round($_.Pc))% do gasto em segundo plano"; On = $true } }) }) }
    if ($D.Cache -ge 500MB) { [void]$l.Add(@{ Id = 'cache'; G = $(if ($pu -ge 80 -or $tv) { 'vale' } else { 'melhora' }); N = "Cache dos apps: $(Format-AnTam $D.Cache)"; D = 'Arquivos temporários. Os apps criam de novo quando precisam, então o ganho é de espaço, não de velocidade.'; F = 'Limpar o cache. Contas, conversas e fotos ficam.'; Selo = 'não apaga dados'; Cor = 'info'; Marca = ($pu -ge 80 -or $tv); Tp = 'cache' }) }
    $su = @($D.SemUso | Where-Object { $_.Pkg -notmatch $script:AnNunca }); if ($su.Count) { $tt = 0.0; foreach ($a in $su) { $tt += [double]$a.Tam }
        [void]$l.Add(@{ Id = 'semuso'; G = $(if ($pu -ge 80 -or $su.Count -ge 10) { 'vale' } else { 'melhora' }); N = "$($su.Count) app$(if ($su.Count -gt 1) { 's' }) sem uso há mais de 60 dias$(if ($tt -gt 50MB) { ": $(Format-AnTam $tt)" })"; D = 'Desativado, o app some da tela, para de rodar e guarda os dados. Para liberar espaço, desinstale pela aba Apps.'; F = 'Desativar só os que você escolher.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $false; Tp = 'desat'; Apps = @($su | Sort-Object { [double]$_.Tam } -Descending | ForEach-Object { @{ P = $_.Pkg; Nome = (& $Nome $_.Pkg); Info = "$(if ($_.Dias) { "sem abrir há $($_.Dias) dias" } else { 'sem registro de uso' })$(if ($_.Tam -gt 1MB) { " · $(Format-AnTam $_.Tam)" })"; On = $false } }) }) }
    if ($D.MemT -and $D.MemA / $D.MemT -lt 0.15) { [void]$l.Add(@{ Id = 'mem'; G = 'vale'; N = "Memória quase cheia: $(Format-AnTam $D.MemA) livres de $(Format-AnTam $D.MemT)"; D = 'Alivia na hora, mas os apps voltam aos poucos. O que resolve de vez é ter menos apps rodando.'; F = 'Fechar os apps que estão em segundo plano agora.'; Selo = 'não apaga dados'; Cor = 'info'; Marca = $tv; Tp = 'mem' }) }
    $c = $D.Cfg; $tm = 0.0
    if (-not $tv -and [double]::TryParse($c['system screen_off_timeout'], [ref]$tm) -and $tm -gt 120000) { [void]$l.Add(@{ Id = 'tela'; G = 'melhora'; N = "A tela só apaga depois de $(Format-AnSeg $tm)"; D = 'Tela acesa à toa é um dos maiores gastos de bateria.'; F = 'Mudar para 1 minuto.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $true; Ac = @(Get-AnAjuste 'system' 'screen_off_timeout' '60000' $c['system screen_off_timeout'] 'Tela apaga em 1 minuto') }) }
    if (-not $tv -and $c['global adaptive_battery_management_enabled'] -eq '0') { [void]$l.Add(@{ Id = 'adapt'; G = 'melhora'; N = 'Bateria adaptável desligada'; D = 'É o recurso do Android que segura os apps que você quase não usa.'; F = 'Ligar.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $true; Ac = @(Get-AnAjuste 'global' 'adaptive_battery_management_enabled' '1' '0' 'Bateria adaptável ligada') }) }
    $sc = @(@('wifi_scan_always_enabled', 'Busca de Wi-Fi'), @('ble_scan_always_enabled', 'Busca de Bluetooth') | Where-Object { $c["global $($_[0])"] -eq '1' })
    if (-not $tv -and $sc.Count) { [void]$l.Add(@{ Id = 'busca'; G = 'melhora'; N = "$(($sc | ForEach-Object { $_[1] }) -join ' e ') mesmo com ele$(if ($sc.Count -gt 1) { 's' }) desligado$(if ($sc.Count -gt 1) { 's' })"; D = 'Ajuda a localização a ser mais precisa em lugar fechado. O gasto costuma ser pequeno.'; F = 'Desligar essa busca.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $false; Ac = @($sc | ForEach-Object { Get-AnAjuste 'global' $_[0] '0' '1' "$($_[1]) em segundo plano desligada" }) }) }
    if ("$($c['global stay_on_while_plugged_in'])" -match '^[1-9]\d*$' -and -not $tv) { [void]$l.Add(@{ Id = 'acesa'; G = 'melhora'; N = 'A tela fica acesa enquanto carrega'; D = 'É uma opção de desenvolvedor. Esquenta o aparelho e pode marcar a tela.'; F = 'Desligar.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $false; Ac = @(Get-AnAjuste 'global' 'stay_on_while_plugged_in' '0' $c['global stay_on_while_plugged_in'] 'Tela apaga também carregando') }) }
    $an = @('window_animation_scale', 'transition_animation_scale', 'animator_duration_scale' | Where-Object { $v = $c["global $_"]; $n = 0.0; -not $v -or $v -eq 'null' -or ([double]::TryParse($v, 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$n) -and $n -ge 1) })
    if ($an.Count -eq 3) { [void]$l.Add(@{ Id = 'anim'; G = 'melhora'; N = 'Animações em velocidade normal'; D = "Mais curtas, $o parece mais rápid$(if ($tv) { 'a' } else { 'o' }). Não aumenta o desempenho de verdade."; F = 'Mudar para 0,5x.'; Selo = 'tem Desfazer'; Cor = 'ok'; Marca = $tv; Ac = @($an | ForEach-Object { Get-AnAjuste 'global' $_ '0.5' $c["global $_"] "Animação em 0,5x ($(@{ window_animation_scale = 'janelas'; transition_animation_scale = 'transições'; animator_duration_scale = 'efeitos' }[$_]))" }) }) }
    if (-not $tv -and $Fotos -and $Fotos.N -gt 0) { [void]$l.Add(@{ Id = 'backup'; G = 'parte'; N = "$($Fotos.N) fotos e vídeos da câmera ainda não estão no PC"; D = 'Se o celular quebrar ou for perdido, eles se perdem.'; Bt = 'Fazer backup' }) }
    if ($D.Dup -and $D.Dup.Copias -gt 0) { [void]$l.Add(@{ Id = 'dup'; G = 'parte'; N = "$($D.Dup.Copias) fotos e vídeos repetidos: $(Format-AnTam $D.Dup.Bytes)"; D = 'Apagar não tem volta, então você vê a lista antes. Fica sempre uma cópia de cada.'; Bt = 'Ver e apagar' }) }
    $pt = [datetime]::MinValue; if ([datetime]::TryParseExact($D.Patch, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$pt)) { $D.PatchDias = [int]($Agora - $pt).TotalDays; if ($D.PatchDias -gt 180 -and -not $tv) { [void]$l.Add(@{ Id = 'patch'; G = 'parte'; N = "Correção de segurança com $([int][math]::Floor($D.PatchDias / 30.4)) meses"; D = 'Procure atualização do sistema no aparelho.'; Bt = 'Abrir no celular' }) } }
    if ($D.Dias -gt 14) { [void]$l.Add(@{ Id = 'reini'; G = 'parte'; N = "Ligad$(if ($tv) { 'a' } else { 'o' }) há $([int][math]::Floor($D.Dias)) dias sem reiniciar"; D = 'Reiniciar limpa a memória e resolve travadinhas.'; Bt = 'Reiniciar' }) }
    @($l)
}
function Get-AnQuadros($D) {
    $q = @(); $s = { param($t, $v, $x, $c) @{ T = $t; V = $v; S = $x; C = $c } }
    if ($D.K -ne 'Tv') { $q += & $s 'Bateria' $(if ($D.SaudePct) { "$($D.SaudePct)% de saúde" } elseif ($D.SaudeTx) { "saúde $($D.SaudeTx)" } else { 'sem dado' }) $(if ($D.SaudePct) { if ($D.SaudePct -ge 85) { 'boa' } elseif ($D.SaudePct -ge 75) { 'gasta' } else { 'fraca' } } elseif ($D.SaudeTx) { 'segundo o Android' } else { 'o aparelho não informa' }) $(if ($D.SaudePct) { if ($D.SaudePct -ge 85) { 'ok' } else { 'aviso' } } elseif ($D.SaudeTx -and $D.SaudeTx -ne 'boa') { 'aviso' } else { 'neutro' }) }
    $q += & $s 'Memória' $(if ($D.MemT) { "$(Format-AnTam $D.MemA) livres" } else { 'sem dado' }) $(if ($D.MemT) { "de $(Format-AnTam $D.MemT)" } else { '' }) $(if ($D.MemT -and $D.MemA / $D.MemT -lt 0.15) { 'aviso' } else { 'ok' })
    $pu = if ($D.Tot) { 100 * ($D.Tot - $D.Livre) / $D.Tot } else { 0 }; $q += & $s 'Armazenamento' $(if ($D.Tot) { "$(Format-AnTam $D.Livre) livres" } else { 'sem dado' }) $(if ($D.Tot) { "$([int]$pu)% usado" } else { '' }) $(if ($pu -ge 85) { 'aviso' } else { 'ok' })
    if ($D.K -ne 'Tv') { $q += & $s 'Temperatura' $(if ($D.Temp) { "$([int][math]::Round($D.Temp)) °C" } else { 'sem dado' }) $(if (-not $D.Temp) { '' } elseif ($D.Temp -ge 42) { 'quente' } else { 'normal' }) $(if ($D.Temp -ge 42) { 'aviso' } else { 'ok' }) }
    $q += & $s 'Sistema' $(if ($D.And) { "Android $($D.And)" } else { 'sem dado' }) $(if ($null -ne $D.PatchDias) { if ($D.PatchDias -gt 180) { "correção antiga" } else { 'em dia' } } else { 'sem dado da correção' }) $(if ($D.PatchDias -gt 180) { 'aviso' } elseif ($null -ne $D.PatchDias) { 'ok' } else { 'neutro' })
    $q += & $s 'Wi-Fi' $(if ($D.Rssi) { "$([int]$D.Rssi) dBm" } else { 'sem dado' }) $(if (-not $D.Rssi) { 'cabo ou desligado' } elseif ($D.Rssi -ge -60) { 'sinal bom' } elseif ($D.Rssi -ge -70) { 'sinal médio' } else { 'sinal fraco' }) $(if (-not $D.Rssi) { 'neutro' } elseif ($D.Rssi -ge -70) { 'ok' } else { 'aviso' }); $q
}
function Get-AnTitulo($D, $Itens) {
    $g = @(); $v = @($Itens | Where-Object { $_.G -eq 'vale' } | ForEach-Object { $_.Id }); if ($D.Tot -and $D.Livre / $D.Tot -lt 0.15) { $g += 'pouco espaço' }; if ('mem' -in $v) { $g += 'memória cheia' }; if ('fundo' -in $v) { $g += 'apps em segundo plano' }; if ($D.Temp -ge 42) { $g += 'temperatura alta' }; if ($D.SaudePct -and $D.SaudePct -lt 80) { $g += 'bateria gasta' }; if ($D.Rssi -and $D.Rssi -lt -75) { $g += 'Wi-Fi fraco' }
    if ($g.Count) { "O que mais atrapalha: $(if ($g.Count -gt 1) { "$($g[0..($g.Count - 2)] -join ', ') e $($g[-1])" } else { $g[0] })" } elseif (@($Itens | Where-Object { $_.G -ne 'parte' }).Count) { 'Nenhum gargalo sério. Dá para ajustar alguns pontos' } else { 'Tudo certo. Nada para corrigir' }
}
function Get-AnAcoes($It) {
    if ($It.Ac) { return $It.Ac }
    foreach ($a in @($It.Apps | Where-Object { $_.On -and $_.P -match '^[\w.]+$' })) {
        if ($It.Tp -eq 'fundo') { @{ Rot = "$($a.Nome) limitado em segundo plano"; Ler = "cmd appops get --user 0 $($a.P) RUN_ANY_IN_BACKGROUND"; Quer = 'RUN_ANY_IN_BACKGROUND:\s*ignore'; Faz = "cmd appops set --user 0 $($a.P) RUN_ANY_IN_BACKGROUND ignore"; Volta = "cmd appops set --user 0 $($a.P) RUN_ANY_IN_BACKGROUND allow" } }
        elseif ($It.Tp -eq 'desat') { @{ Rot = "$($a.Nome) desativado"; Ler = "pm list packages -d $($a.P)"; Quer = "(?m)^package:$([regex]::Escape($a.P))\s*$"; Faz = "pm disable-user --user 0 $($a.P)"; Volta = "pm enable --user 0 $($a.P)" } } }
    if ($It.Tp -in 'cache', 'mem') { @{ Rot = $It.Tp; Med = $It.Tp; Faz = $(if ($It.Tp -eq 'cache') { 'pm trim-caches 999999999999' } else { 'am kill-all' }) } }
}
# só comandos conhecidos voltam do Desfazer
function Test-AnVolta([string]$C) { $C -match '^(settings put (system|global) [a-z_]+ [\w.,:-]+|settings delete (system|global) [a-z_]+|settings put secure (refresh_rate_mode|doze_always_on) \d|cmd appops set --user 0 [\w.]+ RUN_ANY_IN_BACKGROUND allow|pm enable --user 0 [\w.]+)$' }
# diagnóstico do celular: cada linha com o valor, a etiqueta e quantos pontos tira da nota (P). $Cap = carga máxima estimada em mAh
function Get-MobDiag($D, $Cap, [string]$Ciclos, [datetime]$Agora) {
    $l = New-Object Collections.ArrayList; $pb = [Globalization.CultureInfo]::GetCultureInfo('pt-BR'); $ad = { param($n, $v, $s, $c, $p, $tx, $ac, $bt) [void]$l.Add(@{ N = $n; V = $v; S = $s; C = $c; P = [int]$p; Tx = $tx; Ac = $ac; Bt = $bt }) }
    $pt = [datetime]::MinValue; if ([datetime]::TryParseExact("$($D.Patch)", 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$pt)) { $di = ($Agora - $pt).TotalDays; $me = [int][math]::Floor($di / 30.44); if ($di -gt 180) { & $ad 'Atualização de segurança' $pt.ToString("MMMM 'de' yyyy", $pb) 'atrasada' 'aviso' 10 "A última atualização de segurança tem $me meses. Veja se há uma nova." 'patch' 'Procurar atualização' } else { & $ad 'Atualização de segurança' $pt.ToString("MMMM 'de' yyyy", $pb) $(if ($di -le 120) { 'em dia' } else { "há $me meses" }) $(if ($di -le 120) { 'ok' } else { 'info' }) 0 } } else { & $ad 'Atualização de segurança' 'não informada' 'sem dado' 'neutro' 0 }
    if ($null -ne $D.Dias) { $n = [int][math]::Floor($D.Dias); $v = if ($n -lt 1) { 'menos de 1 dia' } elseif ($n -eq 1) { '1 dia' } else { "$n dias" }; if ($D.Dias -gt 7) { & $ad 'Ligado sem reiniciar' $v 'reinicie' 'aviso' 5 "Reiniciar o celular: $v ligado direto." 'reini' 'Reiniciar' } else { & $ad 'Ligado sem reiniciar' $v 'normal' 'ok' 0 } }
    if ($null -ne $D.Nivel) { $v = "$([int]$D.Nivel)%$(if ($D.Temp) { ", $([int][math]::Round($D.Temp)) °C" })"; if ($D.SaudeTx -and $D.SaudeTx -notin 'boa', 'fria') { & $ad 'Bateria' $v $D.SaudeTx 'aviso' 25 "O Android informa a bateria como $($D.SaudeTx). Procure uma assistência." } elseif ($D.Temp -ge 42) { & $ad 'Bateria' $v 'quente' 'aviso' 10 'A bateria está quente. Tire da carga e feche o que estiver usando muito.' } else { & $ad 'Bateria' $v 'normal' 'ok' 0 } }
    if ($D.SaudePct) { if ($D.SaudePct -lt 75) { & $ad 'Saúde da bateria' "$($D.SaudePct)%" 'gasta' 'aviso' 15 'A bateria já perdeu mais de um quarto da carga. Trocar resolve.' } else { & $ad 'Saúde da bateria' "$($D.SaudePct)%" $(if ($D.SaudePct -ge 85) { 'boa' } else { 'começando a gastar' }) $(if ($D.SaudePct -ge 85) { 'ok' } else { 'info' }) 0 } }
    if ($Cap) { & $ad 'Carga máxima estimada' "$(([double]$Cap).ToString('N0', $pb)) mAh" $(if ("$Ciclos" -match '^\d+$') { "$Ciclos cargas" } else { 'estimativa' }) 'info' 0 }
    if ($D.Tot) { $pf = 100 * $D.Livre / $D.Tot; $v = "$(Format-AnTam $D.Livre) de $(Format-AnTam $D.Tot)"; if ($pf -lt 20) { & $ad 'Espaço livre' $v "$([int]$pf)%" 'aviso' $(if ($pf -lt 10) { 20 } else { 8 }) $(if ($pf -lt 10) { 'Quase sem espaço: menos de 10% livre. Isso deixa o celular lento.' } else { 'Pouco espaço livre: menos de 20%.' }) 'grandes' 'Achar arquivos grandes' } else { & $ad 'Espaço livre' $v "$([int]$pf)%" 'ok' 0 } }
    if ($D.MemT) { $v = "$(Format-AnTam $D.MemA) de $(Format-AnTam $D.MemT)"; if ($D.MemA / $D.MemT -lt 0.12) { & $ad 'Memória livre' $v 'cheia' 'aviso' 5 'A memória está quase toda em uso. Alivia na hora, mas os apps voltam aos poucos.' 'mem' 'Fechar apps' } else { & $ad 'Memória livre' $v 'normal' 'ok' 0 } }
    $t = 0; foreach ($x in $l) { $t += $x.P }; @{ Score = [math]::Max(0, 100 - $t); Itens = @($l) }
}
# >>> analise-fim

$jobAnalise = {
    . ([scriptblock]::Create($Arg.Fun)); $R = @{ K = $Arg.K; Cfg = @{} }; $tv = $Arg.K -eq 'Tv'; $n = 0; function Etapa { Send 'AnEtapa' @{ K = $Arg.K; N = $n } }
    try {
        Etapa; $R.Sn = A shell 'getprop ro.serialno'; if ("$($R.Sn)" -match 'error:|not found|offline|unauthorized') { throw 'o aparelho não respondeu. Confira se ele ainda está conectado' }
        $R.Mod = A shell 'getprop ro.product.model'; $R.And = A shell 'getprop ro.build.version.release'; $R.Patch = A shell 'getprop ro.build.version.security_patch'; $R.Up = A shell 'cat /proc/uptime'
        if (-not $tv) { $R.Bat = A shell 'dumpsys battery'; $n++; Etapa }
        $R.Mem = A shell 'cat /proc/meminfo'; $n++; Etapa
        $R.Df = A shell 'df -k /data'; $R.Disco = A shell 'dumpsys diskstats'; $n++; Etapa
        if (-not $tv) { $R.Gasto = A shell "dumpsys batterystats --charged | grep -E 'Computed drain|^ *UID u0a'"; $R.Uids = A shell 'pm list packages -U -3' }
        $av = $Arg.Pronto; if (-not $av) { $manda = ${function:Send}; $cx = @{}; function Send($k, $v) { if ($k -eq 'MobAvisos') { $cx.V = $v } }; try { & ([scriptblock]::Create($Arg.Avisos)) } finally { Set-Item function:Send $manda }; $av = $cx.V }
        if ($av) { $R.SemUso = $av.Apps; if (-not $tv) { $R.Dup = $av.Dup } }; $n++; Etapa
        foreach ($c in 'system screen_off_timeout', 'global window_animation_scale', 'global transition_animation_scale', 'global animator_duration_scale', 'global adaptive_battery_management_enabled', 'global wifi_scan_always_enabled', 'global ble_scan_always_enabled', 'global stay_on_while_plugged_in') { $R.Cfg[$c] = A shell "settings get $c" }; $n++; Etapa
        $R.Wifi = A shell "cmd wifi status 2>/dev/null | grep -o 'RSSI: -[0-9]*' | head -1"; if ("$($R.Wifi)" -notmatch 'RSSI') { $R.Wifi = A shell "dumpsys wifi | grep -o 'RSSI: -[0-9]*' | head -1" }
        Send 'AnPronto' @{ K = $Arg.K; Ser = $Ser; D = (Get-AnDados $R); Av = $av }
    } catch { Send 'AnPronto' @{ K = $Arg.K; Ser = $Ser; Erro = $(if ($_.Exception.Message -match 'not found|offline|unauthorized|no devices') { 'o aparelho não respondeu. Confira se ele ainda está conectado' } else { $_.Exception.Message }) } }
}
$jobAnCorrigir = {
    . ([scriptblock]::Create($Arg.Fun)); $res = @(); $volta = @(); $i = 0
    foreach ($a in @($Arg.Ac)) {
        $i++; Prog (100 * $i / @($Arg.Ac).Count); $ok = $false; $t = $a.Rot
        try {
            if ($a.Med) {
                $m = { if ($a.Med -eq 'cache') { (Get-AnDados @{ Df = (A shell 'df -k /data'); Cfg = @{} }).Livre } else { (Get-AnDados @{ Mem = (A shell 'cat /proc/meminfo'); Cfg = @{} }).MemA } }; $x = [double](& $m); $o = "$(A shell $a.Faz)"; Start-Sleep -Milliseconds 2500; $y = [double](& $m)
                $ok = $o -notmatch '(?i)error|exception|denied' -and $y -gt $x; $t = "$(if ($a.Med -eq 'cache') { 'Espaço livre' } else { 'Memória livre' }): $(Format-AnTam $x) → $(Format-AnTam $y)"; if (-not $ok) { $t += '. O aparelho não liberou nada' }
            } else {
                $antes = "$(A shell $a.Ler)".Trim(); if ($antes -match $a.Quer) { $ok = $true; $t += ' (já estava assim)' } else { $o = "$(A shell $a.Faz)".Trim(); $d = "$(A shell $a.Ler)".Trim(); $ok = $d -match $a.Quer; if ($ok) { $volta += $a.Volta } else { $t += ". O aparelho não aceitou$(if ($o) { ": $(($o -split "`n")[0].Trim())" })" } }
            }
        } catch { $t += ". Erro: $($_.Exception.Message)" }
        $res += @{ Ok = $ok; T = $t }
    }
    Send 'AnFeito' @{ K = $Arg.K; Res = $res; Volta = $volta; Sn = $Arg.Sn; Mod = $Arg.Mod; N = @($res | Where-Object { $_.Ok }).Count }
}
$script:AnNome = { param($p) $c = @{ 'com.facebook.katana' = 'Facebook'; 'com.whatsapp' = 'WhatsApp'; 'com.whatsapp.w4b' = 'WhatsApp Business'; 'com.facebook.orca' = 'Messenger'; 'com.zhiliaoapp.musically' = 'TikTok'; 'com.google.android.youtube' = 'YouTube' }[$p]; if ($c) { $c } else { Get-NomePacote $p } }
$script:An = @{ And = @{ Fase = 'nada' }; Tv = @{ Fase = 'nada' } }
$script:AnFun = [regex]::Match([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Analise.ps1')), '(?s)# >>> analise\r?\n(.*?)# >>> analise-fim').Groups[1].Value
function Get-AnPainel([string]$K) { if ($K -eq 'Tv') { $spAnTv } else { $spAnMob } }
function Start-Analise([string]$K) {
    if ($script:An[$K].Fase -in 'lendo', 'corrigindo') { return }; if (-not (Need-For $K)) { Show-Aviso $(if ($K -eq 'Tv') { 'Conecte a TV primeiro.' } else { 'Conecte o celular primeiro.' }) 'Analisar tudo'; return }
    $ser = Get-Ser $K; $script:An[$K] = @{ Fase = 'lendo'; N = 0; Ser = $ser; Ult = $script:An[$K].Ult }; Show-Analise $K
    Start-Task $(if ($K -eq 'Tv') { 'Analisar a TV' } else { 'Analisar o celular' }) $jobAnalise @{ K = $K; Fun = $script:AnFun; Avisos = $jobMobAvisos.ToString(); Pronto = $(if ($K -eq 'And' -and $script:MobAvisos -and $script:MobAvisosFeito -eq $ser) { $script:MobAvisos }) } $ser
}
$Handlers['AnEtapa'] = { param($v) $a = $script:An[$v.K]; if ($a.Fase -eq 'lendo') { $a.N = $v.N; Show-Analise $v.K } }
$Handlers['AnPronto'] = { param($v)
    if ($v.Erro) { $script:An[$v.K] = @{ Fase = 'erro'; Erro = $v.Erro }; Show-Analise $v.K; return }
    if ($v.K -eq 'And' -and $v.Av -and -not $script:MobAvisos) { $script:MobAvisos = $v.Av }
    $f = $null; $u = $script:MobVisaoUlt; if ($v.K -eq 'And' -and $u) { $f = @{ N = $(if (-not $u.TemBk) { [int]$u.Fotos } else { [int]$u.SemBk }) } }
    $it = @(Get-AnItens $v.D $f (Get-Date) $script:AnNome); foreach ($i in $it) { $i.On = [bool]$i.Marca }
    $script:An[$v.K] = @{ Fase = 'pronto'; Ser = $v.Ser; D = $v.D; It = $it; Ult = (Get-Date) }; Show-Analise $v.K }
$Handlers['AnFeito'] = { param($v)
    if (@($v.Volta).Count) { Add-Mudanca $(if ($v.K -eq 'Tv') { 'TV' } else { 'Celular' }) "$($v.Mod): $(@($v.Volta).Count) ajuste$(if (@($v.Volta).Count -gt 1) { 's' }) da análise" 'como estava antes' 'corrigido' 'aparelho' (ConvertTo-Json -InputObject @{ Sn = $v.Sn; K = $v.K; Mod = $v.Mod; V = @($v.Volta) } -Compress) }
    if ($script:BatPend) { Save-BatTeste $v }; Log "$($v.Mod): $($v.N) de $(@($v.Res).Count) correções conferidas."; $a = $script:An[$v.K]; $a.Fase = 'feito'; $a.Res = $v.Res; $a.TemVolta = @($v.Volta).Count -gt 0; if ($v.K -eq 'And') { $script:MobAvisos = $null }; Show-Analise $v.K }
function Undo-Aparelho([string]$Ref) {
    $o = $Ref | ConvertFrom-Json; $ser = $null; foreach ($s in @($Sync.Serial, $Sync.TvSerial)) { if ($s -and "$(& $Sync.Adb -s $s shell getprop ro.serialno 2>&1)".Trim() -eq $o.Sn) { $ser = $s; break } }
    if (-not $ser) { Show-Aviso "Conecte o $($o.Mod) ao ROdin e tente de novo. O Desfazer muda o próprio aparelho." 'Desfazer'; return $false }
    $er = 0; foreach ($c in @($o.V)) { if (Test-AnVolta $c) { $r = "$(& $Sync.Adb -s $ser shell $c 2>&1)"; if ($r -match '(?i)exception|error|denied') { $er++ } } else { $er++ } }
    if ($er) { Show-Aviso "$er de $(@($o.V).Count) ajustes não voltaram. Confira se o aparelho continua conectado e tente de novo." 'Desfazer'; return $false }
    Log "$($o.Mod): $(@($o.V).Count) ajuste(s) voltaram ao que eram."; $script:An[[string]$o.K] = @{ Fase = 'nada' }; try { Show-Analise ([string]$o.K) } catch {}; $true
}
function Invoke-AnCorrigir([string]$K) {
    $a = $script:An[$K]; $l = @($a.It | Where-Object { $_.On -and $_.G -ne 'parte' }); $ac = @($l | ForEach-Object { Get-AnAcoes $_ }); if (-not $ac.Count) { return }
    if ((Get-Ser $K) -ne $a.Ser) { Show-Aviso 'O aparelho conectado mudou depois da análise. Analise de novo.' 'Corrigir'; return }
    $fr = @{ fundo = 'Limitar em segundo plano'; cache = "Limpar o cache dos apps ($(Format-AnTam ([double]$a.D.Cache)))"; semuso = 'Desativar'; mem = 'Fechar os apps em segundo plano agora'; tela = "Tela apaga em 1 minuto (hoje: $(Format-AnSeg ([double]('0' + ($a.D.Cfg['system screen_off_timeout'] -replace '\D', '')))))"; adapt = 'Ligar a bateria adaptável'; busca = 'Desligar a busca de Wi-Fi e Bluetooth quando eles estão desligados'; acesa = 'Tela apaga também enquanto carrega'; anim = 'Animações em 0,5x (hoje: normal)' }
    $tx = ($l | ForEach-Object { "• $(if ($_.C) { $_.C } else { $fr[$_.Id] })$(if ($_.Apps) { ": $((@($_.Apps | Where-Object { $_.On }) | ForEach-Object { $_.Nome }) -join ', ')" })" }) -join "`n"
    if (-not (Confirm "$tx`n`nO que dá para desfazer fica na Central Desfazer. Não desconecte o aparelho até terminar." "Corrigir $($l.Count) $(if ($l.Count -gt 1) { 'itens' } else { 'item' }) no $($a.D.Mod)?" 'Corrigir')) { return }
    $a.Fase = 'corrigindo'; Show-Analise $K; Start-Task 'Corrigir o aparelho' $jobAnCorrigir @{ K = $K; Fun = $script:AnFun; Ac = $ac; Sn = $a.D.Sn; Mod = $a.D.Mod } $a.Ser
}
function Select-AnApps([string]$K, $It) {
    $j = New-JanelaRodin 520 $(if ($It.Tp -eq 'desat') { 'Quais apps desativar?' } else { 'Quais apps limitar?' }) $It.F $null; $sv = New-Object Windows.Controls.ScrollViewer; $sv.MaxHeight = 420; $sv.VerticalScrollBarVisibility = 'Auto'; $sp = New-Object Windows.Controls.StackPanel; $sv.Content = $sp; $script:AnCb = @()
    foreach ($p in $It.Apps) { $c = New-Object Windows.Controls.CheckBox; $c.IsChecked = [bool]$p.On; $c.Tag = $p; $c.Margin = '0,5,8,5'; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT $p.Nome 14 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT $p.Info 12.5 '#9A9AA5')); $c.Content = $s; $c.ToolTip = $p.P; [void]$sp.Children.Add($c); $script:AnCb += $c }
    [void]$j.Corpo.Children.Add($sv); $script:AnSel = @{ K = $K; It = $It }; $b0 = New-BotaoRodin 'Cancelar' 'ghost'; $b0.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() }); $ro = New-Object Windows.Controls.StackPanel; $ro.Orientation = 'Horizontal'; $ro.HorizontalAlignment = 'Right'; [void]$ro.Children.Add($b0)
    $b = New-BotaoRodin 'Usar estes' ''; $b.Add_Click({ param($s) foreach ($c in $script:AnCb) { $c.Tag.On = [bool]$c.IsChecked }; $script:AnSel.It.On = @($script:AnSel.It.Apps | Where-Object { $_.On }).Count -gt 0; [Windows.Window]::GetWindow($s).Close(); Show-Analise $script:AnSel.K }); [void]$ro.Children.Add($b); $j.Rodape.Child = $ro; [void]$j.W.ShowDialog()
}
function Invoke-AnParte([string]$K, [string]$Id) {
    switch ($Id) { 'backup' { Set-SubAba $wpMobAbas 'Backup' } 'dup' { Show-MobRepetidas } 'reini' { Invoke-Clique $(if ($K -eq 'Tv') { $btnTvReboot } else { $btnAndReboot }) } 'patch' { Start-Task 'Abrir a atualização no celular' { A shell 'am start -a android.settings.SYSTEM_UPDATE_SETTINGS' | Out-Null; Log 'Veja a tela do celular.' } $null (Get-Ser $K) } }
}
function Save-AnRelatorio([string]$K) {
    $a = $script:An[$K]; $l = @("ROdin - análise de $($a.D.Mod)", (Get-Date -Format 'dd/MM/yyyy HH:mm'), '', (Get-AnTitulo $a.D $a.It), ''); foreach ($q in (Get-AnQuadros $a.D)) { $l += "$($q.T): $($q.V)$(if ($q.S) { " ($($q.S))" })" }
    foreach ($g in @(@('vale', 'VALE CORRIGIR'), @('melhora', 'PODE MELHORAR'), @('parte', 'PARA FAZER À PARTE'))) { $x = @($a.It | Where-Object { $_.G -eq $g[0] }); if ($x.Count) { $l += '', $g[1]; foreach ($i in $x) { $l += "- $($i.N)", "  $($i.D)"; if ($i.F) { $l += "  Correção: $($i.F)" }; foreach ($p in @($i.Apps | Where-Object { $_ })) { $l += "    $($p.Nome): $($p.Info)" } } } }
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) ("ROdin-Analise-{0}-{1:yyyyMMdd-HHmm}.txt" -f ($a.D.Mod -replace '[^\w-]', '_'), (Get-Date)); [IO.File]::WriteAllLines($f, [string[]]$l, (New-Object Text.UTF8Encoding $true)); Log "Relatório salvo em $f"; if (-not $script:AnTeste) { Start-Process notepad.exe "`"$f`"" }; $f
}
function Show-Analise([string]$K) {
    $p = Get-AnPainel $K; $p.Children.Clear(); $a = $script:An[$K]; $tv = $K -eq 'Tv'; $larg = [double]$p.ActualWidth; $est = $larg -gt 0 -and $larg -lt 820
    $linha = { param($e, $pad) $b = New-Object Windows.Controls.Border; $b.BorderBrush = Brush '#2A2A30'; $b.BorderThickness = '0,1,0,0'; $b.Padding = $pad; $b.Child = $e; $b }
    $c = New-CjCartao; $s = New-Object Windows.Controls.StackPanel; $s.VerticalAlignment = 'Center'; $s.Margin = '0,0,14,0'
    [void]$s.Children.Add((New-CjT $(if ($a.D) { "Análise: $($a.D.Mod)" } elseif ($tv) { 'Análise completa da TV' } else { 'Análise completa do celular' }) 18 '#FFFFFF' 'SemiBold'))
    [void]$s.Children.Add((New-CjT $(switch ($a.Fase) { 'lendo' { if ($a.Modo -eq 'bat') { 'Só leitura. Nada muda no celular nesta etapa.' } else { 'Só leitura. Nada muda no aparelho nesta etapa. Pode levar de 1 a 2 minutos.' } } 'corrigindo' { 'Corrigindo e conferindo. Não desconecte o aparelho.' } 'nada' { "Um clique: lê $(if ($tv) { 'memória, espaço, apps, configurações e rede' } else { 'bateria, memória, espaço, apps, configurações e rede' }), diz o que atrapalha e deixa você escolher o que corrigir." } 'erro' { "Não deu: $($a.Erro)." } default { "Analisado às $($a.Ult.ToString('HH:mm'))." } }) 13 $(if ($a.Fase -eq 'erro') { '#F5B83D' } else { '#9A9AA5' })))
    $b = New-CjBtn $(if ($a.Fase -in 'nada', 'erro') { 'Analisar tudo' } elseif ($a.Fase -eq 'lendo') { 'Analisando...' } else { 'Analisar de novo' }) $(if ($a.Fase -in 'pronto', 'feito') { 'Ghost' } else { '' }) $K { param($o) Start-Analise $o.Tag }; $b.IsEnabled = $a.Fase -notin 'lendo', 'corrigindo'; $b.Padding = '20,9'; $b.VerticalAlignment = 'Center'
    if (-not $tv) { $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $bs.VerticalAlignment = 'Center'; $b2 = New-CjBtn $(if ($a.Modo -eq 'bat' -and $a.Fase -eq 'lendo') { 'Investigando...' } else { 'Está descarregando rápido' }) 'Ghost' $null { Start-Bateria }; $b2.IsEnabled = $b.IsEnabled; $b2.Padding = '16,9'; $b2.Margin = '0,0,8,0'; if ($a.Modo -eq 'bat' -and $a.Fase -ne 'erro') { $b.Content = 'Analisar tudo' }; [void]$bs.Children.Add($b2); [void]$bs.Children.Add($b); [void]$c.S.Children.Add((New-CjLado $s $bs)) } else { [void]$c.S.Children.Add((New-CjLado $s $b)) }
    if ($a.Fase -eq 'lendo') {
        $et = @($(if ($a.Modo -eq 'bat') { 'Gasto', 'Apps', 'Sinal', 'Configurações' } else { $(if (-not $tv) { 'Bateria' }), 'Memória', 'Armazenamento', 'Apps', 'Configurações', 'Rede' })) | Where-Object { $_ }; $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Rows = 1; $g.Margin = '0,14,0,0'
        for ($i = 0; $i -lt @($et).Count; $i++) { $x = New-Object Windows.Controls.StackPanel; $x.Margin = '0,0,8,0'; $r = New-Object Windows.Controls.Border; $r.Height = 6; $r.CornerRadius = 3; $r.Background = Brush $(if ($i -lt $a.N) { '#3DDC84' } elseif ($i -eq $a.N) { $AccentHex } else { '#2A2A30' }); [void]$x.Children.Add($r); $t = New-CjT "$(if ($i -lt $a.N) { '✓ ' })$(@($et)[$i])$(if ($i -eq $a.N) { '...' })" 12.5 $(if ($i -eq $a.N) { '#FFFFFF' } else { '#9A9AA5' }); $t.Margin = '0,6,0,0'; $t.TextTrimming = 'CharacterEllipsis'; $t.TextWrapping = 'NoWrap'; [void]$x.Children.Add($t); [void]$g.Children.Add($x) }; [void]$c.S.Children.Add($g) }
    [void]$p.Children.Add($c.B)
    if ($a.Fase -eq 'feito') {
        $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Resultado' 17 '#FFFFFF' 'SemiBold')); foreach ($r in $a.Res) { $d = New-Object Windows.Controls.DockPanel; $d.Margin = '0,9,0,0'; $e = New-CjSelo $(if ($r.Ok) { 'conferido' } else { 'não mudou' }) $(if ($r.Ok) { 'ok' } else { 'aviso' }); $e.Margin = '0,0,12,0'; $e.MinWidth = 86; $e.Child.HorizontalAlignment = 'Center'; [void]$d.Children.Add($e); $t = New-CjT $r.T 14; $t.VerticalAlignment = 'Center'; [void]$d.Children.Add($t); [void]$c.S.Children.Add($d) }
        $t = New-CjT "$(if (-not $tv -and (Get-BatTeste $a.D.Sn)) { 'Teste em andamento: carregue até 100%, use um dia normal e clique em Está descarregando rápido antes de carregar. ' })$(if ($a.TemVolta) { 'Para voltar atrás, use a Central Desfazer com o aparelho conectado. ' })$(if (-not $tv) { 'Economia de bateria só aparece depois de um dia de uso.' })" 12.5 '#9A9AA5'; $t.Margin = '0,12,0,0'; [void]$c.S.Children.Add($t); [void]$p.Children.Add($c.B); return }
    if ($a.Fase -ne 'pronto') { return }
    if ($a.Modo -eq 'bat') { Show-Bateria $p $a $est; return }
    $qs = @(Get-AnQuadros $a.D); $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Columns = if ($est) { 3 } else { $qs.Count }
    foreach ($q in $qs) { $c = New-CjCartao; $c.B.Padding = '14,11'; [void]$c.S.Children.Add((New-CjT $q.T 12.5 '#9A9AA5')); $t = New-CjT $q.V 15.5 '#FFFFFF' 'SemiBold'; $t.Margin = '0,2,0,6'; [void]$c.S.Children.Add($t); if ($q.S) { [void]$c.S.Children.Add((New-CjSelo $q.S $q.C)) }; [void]$g.Children.Add($c.B) }; [void]$p.Children.Add($g)
    $c = New-CjCartao; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT (Get-AnTitulo $a.D $a.It) 17 '#FFFFFF' 'SemiBold')); $cor = @($a.It | Where-Object { $_.G -ne 'parte' }); if ($cor.Count) { [void]$s.Children.Add((New-CjT 'Marque o que quer corrigir. Já vem marcado só o que é seguro.' 13 '#9A9AA5')) }
    if ($cor.Count) { $b = New-CjBtn 'Marcar os recomendados' 'Ghost' $K { param($o) foreach ($i in $script:An[$o.Tag].It) { $i.On = [bool]$i.Marca }; Show-Analise $o.Tag }; $b.VerticalAlignment = 'Center'; [void]$c.S.Children.Add((New-CjLado $s $b)) } else { [void]$c.S.Children.Add($s) }
    foreach ($gr in @(@('vale', 'Vale corrigir', '#F5B83D'), @('melhora', 'Pode melhorar', $AccentHex), @('parte', 'Para fazer à parte', '#C8C8D0'))) {
        $x = @($a.It | Where-Object { $_.G -eq $gr[0] }); if (-not $x.Count) { continue }; $t = New-CjT "$($gr[1]) · $($x.Count)" 14.5 $gr[2] 'SemiBold'; $t.Margin = '0,16,0,8'; [void]$c.S.Children.Add($t)
        foreach ($i in $x) {
            $l = New-Object Windows.Controls.Grid; foreach ($w in @(-34, 1) + $(if ($est) { @(-150) } else { @(-250, -130) })) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = Get-CjLargura $w; $l.ColumnDefinitions.Add($cd) }
            $n = New-Object Windows.Controls.StackPanel; $n.Margin = '0,0,14,0'; $n.VerticalAlignment = 'Center'; [void]$n.Children.Add((New-CjT $i.N 14 '#FFFFFF' 'SemiBold')); [void]$n.Children.Add((New-CjT $i.D 12.5 '#9A9AA5')); [Windows.Controls.Grid]::SetColumn($n, 1); [void]$l.Children.Add($n); $ult = $l.ColumnDefinitions.Count - 1
            if ($gr[0] -eq 'parte') { $b = New-CjBtn $i.Bt 'Ghost' @($K, $i.Id) { param($o) Invoke-AnParte $o.Tag[0] $o.Tag[1] }; $b.HorizontalAlignment = 'Right'; $b.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($b, $(if ($est) { $ult } else { 2 })); if (-not $est) { [Windows.Controls.Grid]::SetColumnSpan($b, 2) }; [void]$l.Children.Add($b) }
            else {
                $k1 = New-Object Windows.Controls.CheckBox; $k1.IsChecked = [bool]$i.On; $k1.Tag = @($K, $i); $k1.VerticalAlignment = 'Center'; $k1.Margin = '0'; $k1.Add_Click({ param($o) $i = $o.Tag[1]; if ($o.IsChecked -and $i.Apps -and -not @($i.Apps | Where-Object { $_.On }).Count) { $o.IsChecked = $false; Select-AnApps $o.Tag[0] $i; return }; $i.On = [bool]$o.IsChecked; Show-Analise $o.Tag[0] }); [void]$l.Children.Add($k1)
                $f = New-Object Windows.Controls.StackPanel; $f.VerticalAlignment = 'Center'; [void]$f.Children.Add((New-CjT $i.F 13 '#E4E4EA')); if ($i.Apps) { $b = New-CjBtn "Escolher ($(@($i.Apps | Where-Object { $_.On }).Count) de $(@($i.Apps).Count))" 'Ghost' @($K, $i) { param($o) Select-AnApps $o.Tag[0] $o.Tag[1] }; $b.MinHeight = 28; $b.Padding = '10,2'; $b.FontSize = 12.5; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,5,0,0'; [void]$f.Children.Add($b) }
                $e = New-CjSelo $i.Selo $i.Cor; $e.HorizontalAlignment = 'Right'; if ($est) { $f.Margin = '0,5,0,0'; [void]$n.Children.Add($f) } else { $f.Margin = '0,0,12,0'; [Windows.Controls.Grid]::SetColumn($f, 2); [void]$l.Children.Add($f) }; [Windows.Controls.Grid]::SetColumn($e, $ult); [void]$l.Children.Add($e) }
            [void]$c.S.Children.Add((& $linha $l '0,10,0,10'))
        }
    }
    $m = @($cor | Where-Object { $_.On }); $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $b = New-CjBtn 'Salvar relatório' 'Ghost' $K { param($o) [void](Save-AnRelatorio $o.Tag) }; $b.Margin = '0,0,8,0'; [void]$bs.Children.Add($b)
    if ($cor.Count) { $b = New-CjBtn $(if ($m.Count) { "Corrigir $($m.Count) $(if ($m.Count -gt 1) { 'itens' } else { 'item' })" } else { 'Corrigir' }) '' $K { param($o) Invoke-AnCorrigir $o.Tag }; $b.IsEnabled = $m.Count -gt 0; [void]$bs.Children.Add($b) }
    $t = New-CjT $(if ($m.Count) { "$($m.Count) marcado$(if ($m.Count -gt 1) { 's' })$(if ('cache' -in @($m | ForEach-Object { $_.Id })) { " · libera cerca de $(Format-AnTam $a.D.Cache)" })" } elseif ($cor.Count) { 'Nada marcado.' } else { 'Pode guardar o relatório para comparar depois.' }) 13 '#9A9AA5'; $t.VerticalAlignment = 'Center'; $t.Margin = '0,0,12,0'; [void]$c.S.Children.Add((& $linha (New-CjLado $t $bs) '0,14,0,0')); [void]$p.Children.Add($c.B)
}
. (Join-Path $OdinDir 'modulos\Bateria.ps1')
foreach ($k in 'And', 'Tv') { (Get-AnPainel $k).Tag = $k; (Get-AnPainel $k).Add_SizeChanged({ param($o, $e) if (($e.PreviousSize.Width -lt 820) -ne ($e.NewSize.Width -lt 820) -and $script:An[$o.Tag].Fase -eq 'pronto') { $script:AnK = $o.Tag; [void]$win.Dispatcher.BeginInvoke([Action]{ Show-Analise $script:AnK }) } }) }
Add-Montar 'pAndroid' { Show-Analise 'And' }; Add-Montar 'pTv' { Show-Analise 'Tv' }

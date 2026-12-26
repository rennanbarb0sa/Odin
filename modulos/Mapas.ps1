# ROdin - Teste de mapas: uma aba para cada mapa, 5 minutos por mapa, relatório por minuto, análise geral e comparação (1.2.42; abas de mapas na 1.2.43)
# Só números: FPS pelo PresentMon (Intel) e os sensores do próprio ROdin. Não grava vídeo e não toca no jogo.

# >>> mapas
$script:MpDur = 300; $script:MpEspera = 15
function ConvertTo-MpH($o) { if ($o -is [Management.Automation.PSCustomObject]) { $h = @{}; foreach ($p in $o.PSObject.Properties) { if ($p.Value -is [array]) { $h[$p.Name] = @($p.Value | ForEach-Object { ConvertTo-MpH $_ }) } else { $h[$p.Name] = ConvertTo-MpH $p.Value } }; $h } else { $o } }
# lê o arquivo do PresentMon: tempo (s), tempo do quadro (ms) e tempo de trabalho da placa (ms). Se o jogo tiver mais de uma tela de desenho, fica a principal
function Read-MpQuadros([string]$Csv) {
    $inv = [Globalization.CultureInfo]::InvariantCulture; $s = @{}; $r = [IO.File]::OpenText($Csv)
    try {
        $c = "$($r.ReadLine())".Split(','); $ix = @{}; for ($i = 0; $i -lt $c.Count; $i++) { $ix[$c[$i].Trim().ToLower()] = $i }
        $a = { param($n) foreach ($k in $n) { if ($ix.ContainsKey($k)) { return $ix[$k] } }; -1 }
        $iT = & $a @('timeinseconds', 'cpustarttime', 'timeinms'); $iF = & $a @('msbetweenpresents', 'frametime'); $iG = & $a @('msgpuactive', 'gpubusy'); $iS = & $a @('swapchainaddress', 'swapchain'); $ms = -not $ix.ContainsKey('timeinseconds')
        if ($iT -lt 0 -or $iF -lt 0) { throw 'formato do PresentMon não reconhecido' }
        while ($null -ne ($l = $r.ReadLine())) {
            $v = $l.Split(','); if ($v.Count -le $iF -or $v.Count -le $iT) { continue }; $t = 0.0; $f = 0.0; $g = -1.0
            if (-not [double]::TryParse($v[$iT], 'Float', $inv, [ref]$t) -or -not [double]::TryParse($v[$iF], 'Float', $inv, [ref]$f) -or $f -le 0 -or $f -ge 5000) { continue }
            if ($iG -lt 0 -or -not [double]::TryParse($v[$iG], 'Float', $inv, [ref]$g)) { $g = -1.0 }; if ($ms) { $t /= 1000 }
            $k = if ($iS -ge 0) { $v[$iS] } else { '' }; if (-not $s.ContainsKey($k)) { $s[$k] = New-Object 'Collections.Generic.List[double[]]' }; $s[$k].Add([double[]]@($t, $f, $g))
        }
    } finally { $r.Close() }
    $m = $null; foreach ($k in $s.Keys) { if (-not $m -or $s[$k].Count -gt $m.Count) { $m = $s[$k] } }; , $m
}
# o que segurou o FPS neste trecho. $R = quanto do quadro a placa passou trabalhando; $Cv = quanto dos segundos ficou no mesmo FPS
function Get-MpLimite($M, [int]$Cap) {
    $placa = if ($null -ne $M.Ocup) { $M.Ocup -ge 92 } elseif ($null -ne $M.Gpu) { $M.Gpu -ge 95 } else { $null }
    if ($Cap -gt 0 -and $M.Fps -ge 0.97 * $Cap) { return 'limite de FPS' }; if ($placa) { return 'placa de vídeo' }
    if ($M.Igual -ge 75) { return 'limite de FPS' }; if ($null -eq $placa) { return 'sem dado' }
    if ($(if ($null -ne $M.Ocup) { $M.Ocup -ge 84 } else { $M.Gpu -ge 88 })) { return 'placa e processador' }; 'processador'
}
function Get-MpMinutos($Q, $Sens, [int]$Cap, [int]$Dur = 300) {
    if (-not $Q -or $Q.Count -lt 60) { return }; $t0 = $Q[0][0]; $g = @{}; foreach ($x in $Q) { $k = [int][math]::Floor(($x[0] - $t0) / 60); if ($x[0] - $t0 -ge $Dur) { break }; if (-not $g.ContainsKey($k)) { $g[$k] = New-Object 'Collections.Generic.List[double[]]' }; $g[$k].Add($x) }
    $av = { param($l, $p) $v = @($l | Where-Object { $null -ne $_.$p } | ForEach-Object { [double]$_.$p }); if ($v.Count) { [math]::Round(($v | Measure-Object -Average).Average) } else { $null } }; $mx = { param($l, $p) $v = @($l | Where-Object { $null -ne $_.$p } | ForEach-Object { [double]$_.$p }); if ($v.Count) { [math]::Round(($v | Measure-Object -Maximum).Maximum) } else { $null } }
    foreach ($k in ($g.Keys | Sort-Object)) {
        $l = $g[$k]; $sf = 0.0; $sg = 0.0; $ng = 0; $ft = New-Object 'Collections.Generic.List[double]'; $ps = @{}; foreach ($x in $l) { $sf += $x[1]; $ft.Add($x[1]); if ($x[2] -ge 0) { $sg += $x[2]; $ng++ }; $z = [int][math]::Floor($x[0]); $ps[$z] = 1 + [int]$ps[$z] }
        if ($sf -lt 20000 -and $g.Count -gt 1) { continue }   # sobra curta no fim não vira relatório
        $ft.Sort(); $med = $ft[[int]($ft.Count / 2)]; $tr = 0; foreach ($f in $ft) { if ($f -gt [math]::Max(50, 2.5 * $med)) { $tr++ } }
        $pv = @($ps.Values | Sort-Object); $pm = $pv[[int]($pv.Count / 2)]; $ig = @($pv | Where-Object { [math]::Abs($_ - $pm) -le [math]::Max(1, 0.012 * $pm) }).Count
        $se = @($Sens | Where-Object { $_.Seg -ge 60 * $k -and $_.Seg -lt 60 * ($k + 1) })
        $m = @{ N = $k + 1; Fps = [int][math]::Round(1000 * $l.Count / $sf); Low = [int][math]::Round(1000 / $ft[[int][math]::Floor(($ft.Count - 1) * 0.99)]); Trav = $tr; Ocup = $(if ($ng -gt 0.9 * $l.Count -and $sg -gt 0) { [int][math]::Min(100, [math]::Round(100 * $sg / $sf)) } else { $null }); Igual = [int](100 * $ig / $pv.Count)
            Gpu = (& $av $se 'Gpu'); Cpu = (& $av $se 'Cpu'); TG = (& $mx $se 'GpuTemp'); TC = (& $mx $se 'CpuTemp'); Ram = (& $av $se 'Ram'); Vram = (& $mx $se 'Vram'); Ping = (& $av $se 'Ping'); Fora = @($se | Where-Object { $_.Foco -eq $false }).Count; Seg = [int]($sf / 1000) }
        $m.Lim = Get-MpLimite $m $Cap; $m
    }
}
# junta os minutos de um mapa; o peso de cada minuto é o tempo dele
function Get-MpResumo($Min) {
    $l = @($Min); if (-not $l.Count) { return $null }; $s = 0.0; $q = 0.0; $lo = 0.0; foreach ($m in $l) { $s += $m.Seg; $q += $m.Seg * $m.Fps; $lo += $m.Seg * $m.Low }; $mx = { param($p) $v = @($l | Where-Object { $null -ne $_.$p } | ForEach-Object { [double]$_.$p }); if ($v.Count) { ($v | Measure-Object -Maximum).Maximum } else { $null } }
    $c = @{}; foreach ($m in $l) { $c[$m.Lim] = 1 + [int]$c[$m.Lim] }; $t = @($c.Keys | Sort-Object @{ Expression = { $c[$_] }; Descending = $true }, { $_ }); $pg = @($l | Where-Object { $null -ne $_.Ping } | ForEach-Object { [double]$_.Ping }); $rm = @($l | Where-Object { $null -ne $_.Ram } | ForEach-Object { [double]$_.Ram })
    @{ Fps = [int][math]::Round($q / $s); Low = [int][math]::Round($lo / $s); Trav = [int](($l | ForEach-Object { $_.Trav }) | Measure-Object -Sum).Sum; TG = (& $mx 'TG'); TC = (& $mx 'TC'); Vram = (& $mx 'Vram'); Ram = $(if ($rm.Count) { [int]($rm | Measure-Object -Average).Average }); Ping = $(if ($pg.Count) { [int]($pg | Measure-Object -Average).Average }); Lim = $t[0]; Cont = $c; N = $l.Count; Fora = [int](($l | ForEach-Object { $_.Fora }) | Measure-Object -Sum).Sum }
}
function Get-MpFrase($Min) {
    $l = @($Min); $r = Get-MpResumo $l; if (-not $r) { return '' }; $p = @{ 'placa de vídeo' = 'a placa de vídeo foi o limite'; 'processador' = 'o processador foi o limite'; 'limite de FPS' = 'o FPS ficou preso num limite'; 'placa e processador' = 'placa e processador dividiram o limite'; 'sem dado' = 'não deu para saber o que limitou' }
    $t = "$($p[$r.Lim]) em $($r.Cont[$r.Lim]) de $($r.N) minuto$(if ($r.N -gt 1) { 's' })."; $pior = @($l | Sort-Object { $_.Low })[0]
    if ($l.Count -gt 1 -and $pior.Low -lt 0.8 * $r.Low) { $t += " O pior foi o minuto $($pior.N): 1% mais baixos em $($pior.Low)$(if ($pior.Lim -ne $r.Lim) { ", e ali o limite foi: $($pior.Lim)" })." }; if ($r.Fora -gt 5) { $t += " Você ficou $($r.Fora) s fora do jogo, e isso pode baixar o FPS." }; $t
}
# o que mudar no jogo. A ordem é a do que costuma pesar mais; não é medida, por isso o teste depois
$script:MpPesa = @{
    placa = @('VolumetricQuality', 'ShadowQuality', 'AmbientLightingQuality', 'SSRQuality', 'WeatherGridVolumesQuality', 'ScreenSpaceShadowQuality', 'Tessellation', 'ShaderQuality', 'DLSSPerfModeMP', 'cl_globallight_shadow_mode', 'r_ssao', 'mat_viewportscale')
    processador = @('ModelQuality', 'ParticleQuality', 'DeferredPhysics', 'TerrainQuality'); vram = @('TextureQuality', 'r_texture_stream_mip_bias') }
function Get-MpBaixo($I) {   # um degrau abaixo, sem passar do que a predefinição Desempenho usa
    if ($I.T -eq 'b') { if ($I.Hoje -eq '1' -and "$($I.D)" -eq '0') { return '0' }; return $null }; $v = @($I.Ops | ForEach-Object { "$($_[1])" }); $h = [array]::IndexOf($v, "$($I.Hoje)"); if ($h -le 0) { return $null }
    if ($I.K -eq 'DLSSPerfModeMP') { return $(if ($h -ge 3) { $v[$h - 1] } else { $null }) }; $d = if ($null -ne $I.D) { [array]::IndexOf($v, "$($I.D)") } else { 1 }; if ($d -lt 0 -or $h -le $d) { return $null }; $v[$h - 1]
}
function Get-MpAnalise($Mapas, $Itens, [int]$Cap, [int]$Meta) {
    $min = @(foreach ($m in $Mapas) { $m.Min }); $r = Get-MpResumo $min; if (-not $r) { return $null }; $nl = @{}; foreach ($k in 'placa de vídeo', 'processador', 'limite de FPS', 'placa e processador', 'sem dado') { $nl[$k] = [int]$r.Cont[$k] }
    $a = @{ R = $r; Sug = @(); Not = @() }; $de = "em $($nl[$r.Lim]) de $($r.N) minutos"; $qual = ''
    switch ($r.Lim) {
        'placa de vídeo' { $a.T = "O limite foi a placa de vídeo $de"; $a.D = 'Baixar a qualidade gráfica deve aumentar o FPS.'; $qual = 'placa' }
        'processador' { $a.T = "O limite foi o processador $de"; $a.D = 'Baixar sombras e efeitos quase não ajuda. Feche programas com o Modo Partida e teste as opções abaixo, que podem aliviar um pouco.'; $qual = 'processador' }
        'limite de FPS' { $a.T = "O FPS ficou preso num limite $de"; $a.D = $(if ($Cap -gt 0) { "O jogo está limitado a $Cap FPS. O PC tem folga: para ver o ganho de uma mudança, tire o limite durante o teste e volte depois." } else { 'Pode ser o limite da NVIDIA, a sincronização vertical ou o Reflex com G-SYNC. O PC tem folga nesses minutos.' }) }
        'placa e processador' { $a.T = "Placa e processador dividiram o limite $de"; $a.D = 'O conjunto está equilibrado. Mudar uma opção só tende a dar pouco ganho.'; $qual = 'placa' }
        default { $a.T = 'Não deu para saber o que limitou'; $a.D = 'O uso da placa de vídeo não foi informado neste teste.' }
    }
    if ($Meta -gt 0 -and $r.Low -ge $Meta) { $a.Not += "Mesmo os 1% mais baixos ($($r.Low)) passam da sua meta de $Meta FPS. Só vale mudar se quiser mais qualidade." }
    if ($r.Trav -gt 5 * @($Mapas).Count) { $a.Not += "$($r.Trav) travadas no total. Se acontecem logo depois de uma atualização, podem ser os shaders ainda sendo montados: jogue uma partida antes de testar." }
    if ($r.TG -ge 83) { $a.Not += "A placa de vídeo chegou a $($r.TG) °C: limpe a poeira e veja a curva das ventoinhas." }; if ($r.TC -ge 90) { $a.Not += "O processador chegou a $($r.TC) °C: confira o cooler e a pasta térmica." }
    if ($r.Ram -ge 88) { $a.Not += "Memória RAM em $($r.Ram)%: feche programas com o Modo Partida." }; if ($r.Ping -ge 80) { $a.Not += "Ping médio de $($r.Ping) ms: prefira cabo e um servidor mais perto." }
    $it = @{}; foreach ($i in @($Itens)) { if ($i) { $it[$i.K] = $i } }; $or = @(); if ($r.Vram -ge 93) { $or += $script:MpPesa.vram; $a.Not += "A memória da placa de vídeo chegou a $($r.Vram)%. Cheia, ela causa engasgos." }; if ($qual) { $or += $script:MpPesa[$qual] }
    $a.Sug = @(@(foreach ($k in $or) { $i = $it[$k]; if (-not $i) { continue }; $n = Get-MpBaixo $i; if ($null -ne $n) { @{ K = $k; N = $i.N; De = "$($i.Hoje)"; Para = "$n"; Ops = $i.Ops; T = $i.T } } }) | Select-Object -First 4); $a
}
function Get-MpNome([string]$N) { ($N.Trim() -replace '\s+', ' ').ToLower() }
# mapas com o mesmo nome nas duas rodadas. Menos de 5% de diferença é variação normal de partida
function Get-MpComparar($Antes, $Depois) {
    foreach ($m in @($Depois.Mapas)) { if (-not "$($m.Nome)".Trim()) { continue }; $x = @($Antes.Mapas | Where-Object { (Get-MpNome "$($_.Nome)") -eq (Get-MpNome "$($m.Nome)") })[0]; if (-not $x) { continue }
        $a = Get-MpResumo $x.Min; $d = Get-MpResumo $m.Min; if (-not $a -or -not $d) { continue }; $p = 100 * ($d.Fps - $a.Fps) / $a.Fps; $pl = 100 * ($d.Low - $a.Low) / $a.Low
        @{ Nome = $m.Nome; A = $a; D = $d; Pc = $p; T = $(if ($p -ge 5) { "melhorou $([int][math]::Round($p))%" } elseif ($p -le -5) { "piorou $([int][math]::Round(-$p))%" } elseif ($pl -ge 8) { "mais estável" } elseif ($pl -le -8) { 'menos estável' } else { 'quase igual' }); St = $(if ($p -ge 5 -or ([math]::Abs($p) -lt 5 -and $pl -ge 8)) { 'ok' } elseif ($p -le -5 -or $pl -le -8) { 'aviso' } else { 'info' }) } }
}
function Get-MpDifCfg($A, $B) { if (-not $A -or -not $B) { return @() }; @(foreach ($k in ($A.Keys | Sort-Object)) { if ($B.ContainsKey($k) -and "$($A[$k])" -cne "$($B[$k])") { $k } }) }
# lista de mapas: aceita vários separados por vírgula e não repete nome
function Add-MpNomes($Lista, [string]$Texto) { $l = @($Lista | Where-Object { $_ }); foreach ($n in ($Texto -split '[,;\r\n]')) { $n = $n.Trim() -replace '\s+', ' '; if ($n.Length -gt 40) { $n = $n.Substring(0, 40).Trim() }; if ($n -and -not @($l | Where-Object { (Get-MpNome $_) -eq (Get-MpNome $n) }).Count) { $l += $n } }; , @($l) }
# em qual rodada entra a medição: a mesma enquanto a configuração do jogo não mudar
function Test-MpMesmaRodada($R, [string]$Proc, $Cfg) { [bool]($R -and -not $R.Fim -and $R.Proc -eq $Proc -and -not @(Get-MpDifCfg $R.Cfg $Cfg).Count) }
# guarda o mapa na rodada; medir de novo troca o resultado antigo daquela configuração
function Set-MpMapa($R, $Mapa) { $R.Mapas = @(@($R.Mapas | Where-Object { $_ -and (Get-MpNome "$($_.Nome)") -ne (Get-MpNome "$($Mapa.Nome)") }) + @($Mapa)) }
function Get-MpDe($R, [string]$Nome) { if ($R) { @($R.Mapas | Where-Object { (Get-MpNome "$($_.Nome)") -eq (Get-MpNome $Nome) })[0] } }
# configurações salvas: junta as medições feitas com exatamente aqueles valores (a mais nova de cada mapa)
function Get-MsMapas($V, [string]$JogoId, $Rodadas) { $h = [ordered]@{}; if ($V.Count) { foreach ($r in $Rodadas) { if ("$($r.JogoId)" -ne $JogoId -or -not $r.Cfg.Count -or @(Get-MpDifCfg $V $r.Cfg).Count) { continue }; foreach ($m in @($r.Mapas)) { if ($m) { $h[(Get-MpNome "$($m.Nome)")] = @{ Nome = $m.Nome; R = (Get-MpResumo $m.Min) } } } } }; $h }
# só dá para comparar médias dos mesmos mapas: usa os que todas as configurações medidas têm em comum
function Get-MsPlacar($Lista) {   # Lista: @{ Id; H = mapas }
    $me = @($Lista | Where-Object { $_.H.Count }); $cm = $null; foreach ($x in $me) { $k = @($x.H.Keys); $cm = if ($null -eq $cm) { $k } else { @($cm | Where-Object { $k -contains $_ }) } }; $cm = @($cm | Where-Object { $_ }); $r = @{ Comuns = $cm; P = @{}; Melhor = '' }; $top = 0
    foreach ($x in $me) { $us = if ($cm.Count) { $cm } else { @($x.H.Keys) }; $f = 0.0; $l = 0.0; $tr = 0; foreach ($k in $us) { $f += $x.H[$k].R.Fps; $l += $x.H[$k].R.Low; $tr += $x.H[$k].R.Trav }; $p = @{ Fps = [int][math]::Round($f / $us.Count); Low = [int][math]::Round($l / $us.Count); Trav = $tr; N = $us.Count; Tot = $x.H.Count }; $r.P["$($x.Id)"] = $p; if ($cm.Count -and $me.Count -gt 1 -and $p.Fps -gt $top) { $top = $p.Fps; $r.Melhor = "$($x.Id)" } }
    # vantagem menor que 5% é variação de partida: ninguém ganha
    if ($r.Melhor) { foreach ($k in $r.P.Keys) { if ($k -ne $r.Melhor -and $r.P[$k].Fps -gt 0.95 * $top) { $r.Melhor = ''; break } } }; $r
}
# valores da configuração salva que o jogo ainda aceita; o resto fica como está hoje
function Get-MsNovo($Itens, $V) { $n = @{}; $fora = @(); foreach ($i in $Itens) { $n[$i.K] = "$($i.Hoje)"; if (-not $V.ContainsKey($i.K)) { continue }; $x = "$($V[$i.K])"; if ($x -ceq "$($i.Hoje)" -or ($i.T -eq 'b' -and $x -in '0', '1') -or ($i.T -ne 'b' -and @($i.Ops | Where-Object { "$($_[1])" -eq $x }).Count)) { $n[$i.K] = $x } else { $fora += $i.N } }; @{ N = $n; Fora = $fora } }
# >>> mapas-fim

$script:MpFun = [regex]::Match([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Mapas.ps1')), '(?s)# >>> mapas\r?\n(.*?)# >>> mapas-fim').Groups[1].Value
$script:MpArq = Join-Path $DataDir 'mapas.json'; $script:Mp = @{ Fase = 'nada' }; $script:MpRod = $null; $script:MpNomes = @(); $script:MpVer = ''; $script:MpSel = ''; $script:MpEdit = ''; $script:MpHot = $null
function Get-MpRodadas {
    if ($null -eq $script:MpRod) {
        $script:MpRod = New-Object Collections.ArrayList
        try { if (Test-Path -LiteralPath $script:MpArq) { $d = ConvertTo-MpH ([IO.File]::ReadAllText($script:MpArq) | ConvertFrom-Json); $script:MpNomes = @($d.Nomes | Where-Object { $_ })
                foreach ($r in @($d.L)) { if ($r -and $r.Id) { $r.Mapas = @($r.Mapas | Where-Object { $_ }); foreach ($m in $r.Mapas) { if (-not "$($m.Nome)".Trim()) { $m.Nome = "Mapa $($m.N)" }; $script:MpNomes = Add-MpNomes $script:MpNomes $m.Nome }; [void]$script:MpRod.Add($r) } } } } catch { Log "Teste de mapas: não consegui ler o histórico: $($_.Exception.Message)" }
        if ($script:MpNomes.Count -and -not $script:MpSel -and -not $script:MpRod.Count) { $script:MpSel = $script:MpNomes[0] } }
    , $script:MpRod
}
function Save-MpRodadas { try { $l = @(@(Get-MpRodadas) | ForEach-Object { $_ } | Select-Object -Last 60); [IO.File]::WriteAllText($script:MpArq, (@{ Nomes = @($script:MpNomes); L = $l } | ConvertTo-Json -Depth 8 -Compress), (New-Object Text.UTF8Encoding $false)) } catch { Log "Teste de mapas: não consegui salvar: $($_.Exception.Message)" } }
function Get-MpUlt { $l = Get-MpRodadas; if ($l.Count) { $l[$l.Count - 1] } else { $null } }
function Get-MpAtual { $l = Get-MpRodadas; if ($script:MpVer) { $x = @($l | Where-Object { $_.Id -eq $script:MpVer })[0]; if ($x) { return $x } }; Get-MpUlt }
# jogo da Central com arquivo de opções conhecido, pelo nome do processo
function Get-MpJogo([string]$Proc, [string]$Path) {
    $l = @(Get-JogoTodos); $j = if ($Path) { @($l | Where-Object { $_.Dir -and $Path.ToLower().StartsWith(("$($_.Dir)".TrimEnd('\') + '\').ToLower()) })[0] } else { $null }; if (-not $j -and $script:JogoAtivo) { $j = @($l | Where-Object { $_.Id -eq $script:JogoAtivo.Id })[0] }; $f = $null
    if ($j) { try { $f = Get-CgFicha $j } catch {} }; if (-not $f -or $f.Erro) { $f = $null; foreach ($x in $l) { try { $y = Get-CgFicha $x; if ($y -and -not $y.Erro -and @(@($y.Proc) + @($y.Procs) | Where-Object { $_ -and $Proc -like $_ }).Count) { $j = $x; $f = $y; break } } catch {} } }
    @{ J = $j; F = $f }
}
function Get-MpItens($F) { if (-not $F) { return @() }; try { @(Get-CgItens $F.Lista (Read-CgFicha $F)) } catch { @() } }
function Get-MpCap($Cfg) { if (-not $Cfg) { return 0 }; $n = 0; if ($Cfg['CapFps'] -eq '1' -and [int]::TryParse("$($Cfg['MaxFpsInGame'])", [ref]$n)) { return $n }; if ([int]::TryParse("$($Cfg['fps_max'])", [ref]$n) -and $n -gt 0) { return $n }; 0 }
function Send-MpBipe([int]$N) { foreach ($i in 1..$N) { try { [Console]::Beep($(if ($N -eq 3) { 440 } else { 880 }), 160) } catch { try { [Media.SystemSounds]::Asterisk.Play() } catch {} } } }

# PresentMon com sessão própria (não disputa com o Overlay nem com a gravação) e fim limpo
function Start-PmSessao([string]$Pm, [string]$Proc, [string]$Csv, [string]$Sessao) { Start-Process -FilePath $Pm -ArgumentList @(@('--process_name', "`"$Proc`"", '--output_file', "`"$Csv`"", '--session_name', $Sessao, '--stop_existing_session', '--no_console_stats', '--v1_metrics', $script:PmExtra) | Where-Object { $_ }) -WindowStyle Hidden -PassThru }
function Stop-PmSessao($P, [string]$Pm, [string]$Sessao) { try { $x = Start-Process -FilePath $Pm -ArgumentList @('--terminate_existing_session', '--session_name', $Sessao) -WindowStyle Hidden -PassThru; [void]$x.WaitForExit(3000) } catch {}; try { if (-not $P.WaitForExit(4000)) { Stop-Process -Id $P.Id -Force -EA SilentlyContinue; Start-Sleep -Milliseconds 300 } } catch {} }

# qualquer erro aparece no cartão e no registro: clicar e não acontecer nada não pode
function Invoke-MpSeguro([scriptblock]$Fazer) { try { & $Fazer } catch { $script:Mp = @{ Fase = 'nada'; Msg = "Deu erro: $($_.Exception.Message)" }; Log "Teste de mapas: erro na linha $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"; try { Show-Mapas } catch {} } }
function Register-MpAtalho { if ($null -eq $script:MpHot) { $script:MpHot = $false; try { $script:MpHot = [RodinHot]::RegisterHotKey($script:HotHwnd, 703, 0x4003, 0x4D) } catch {}; if (-not $script:MpHot) { Log 'Teste de mapas: Ctrl + Alt + M está em uso por outro programa. Use o botão Começar.' } } }
# o jogo aberto agora: o que a Central abriu, o do Modo Partida ou um que o ROdin conhece
function Find-MpProc {
    if ($script:MpFalso) { return Get-Process -Name $script:MpFalso -EA SilentlyContinue | Select-Object -First 1 }
    if ($script:JogoAtivo -and $script:JogoAtivo.Pid) { $p = Get-Process -Id $script:JogoAtivo.Pid -EA SilentlyContinue; if ($p) { return $p } }
    $n = @("$($script:Cfg.GameProc)" -replace '\.exe$', ''); foreach ($j in @(Get-JogoTodos)) { try { $f = Get-CgFicha $j; if ($f -and -not $f.Erro) { $n += @($f.Procs) + @($f.Proc) } } catch {} }
    $n = @($n | Where-Object { $_ -and $_ -notmatch '^\*+$|bootstrap' } | Select-Object -Unique); if (-not $n.Count) { return $null }
    Get-Process -Name $n -EA SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Sort-Object WorkingSet64 -Descending | Select-Object -First 1
}
function Get-MpFrente { $p = $null; try { $p = Get-Process -Id ([RodinHot]::Frente()) -EA Stop } catch {}; if ($p -and $p.Id -ne $PID -and $p.ProcessName -notin 'explorer', 'powershell', 'ROdin', 'SearchHost', 'ShellExperienceHost', 'StartMenuExperienceHost') { $p } else { $null } }
function Start-MpConta([string]$Mapa) {
    if ($script:Mp.Fase -ne 'nada') { return }; if (-not (Find-PresentMon)) { Log 'Teste de mapas: falta o PresentMon, baixando.'; Install-PresentMon; return }
    $p = Find-MpProc; $script:Mp = @{ Fase = 'conta'; Mapa = $Mapa; Fim = (Get-Date).AddSeconds($script:MpEspera); Achou = "$($p.ProcessName)" }
    Log "Teste de mapas: $Mapa começa em $($script:MpEspera) segundos. Jogo: $(if ($p) { "$($p.ProcessName).exe" } else { 'o que estiver na frente' })."; $script:MpTimer.Start(); Show-Mapas
}
function Stop-MpConta { $script:MpTimer.Stop(); $script:Mp = @{ Fase = 'nada' }; Log 'Teste de mapas: cancelado.'; Show-Mapas }
# pelo atalho: mede o mapa da aba aberta; se ele já foi medido nesta configuração, passa para o próximo que falta
function Get-MpProximo {
    $u = Get-MpUlt; if ($script:MpSel -and -not (Get-MpDe $u $script:MpSel)) { return $script:MpSel }; foreach ($n in $script:MpNomes) { if (-not (Get-MpDe $u $n)) { return $n } }
    $k = $script:MpNomes.Count + 1; while (@($script:MpNomes | Where-Object { $_ -eq "Mapa $k" }).Count) { $k++ }; $script:MpNomes = Add-MpNomes $script:MpNomes "Mapa $k"; "Mapa $k"
}
function Invoke-MpAtalho { if ($script:Mp.Fase -eq 'conta') { Start-MpMapa $script:Mp.Mapa } elseif ($script:Mp.Fase -eq 'nada') { if (Find-PresentMon) { Start-MpMapa (Get-MpProximo) } else { Send-MpBipe 3 } } elseif ($script:Mp.Fase -eq 'medindo' -and ((Get-Date) - $script:Mp.Ini).TotalSeconds -gt 3) { Stop-MpMapa } }
function Stop-MpFalha([string]$Msg) { $script:MpTimer.Stop(); Send-MpBipe 3; $script:Mp = @{ Fase = 'nada'; Msg = $Msg }; Log "Teste de mapas: $Msg"; Show-Mapas }
function Start-MpMapa([string]$Mapa) {
    $p = Find-MpProc; if (-not $p) { $p = Get-MpFrente }; if (-not $p) { Stop-MpFalha 'Não achei o jogo aberto. Abra o jogo, entre na partida e comece de novo.'; return }
    $path = ''; try { $path = "$($p.Path)" } catch {}; $g = Get-MpJogo $p.ProcessName $path; $it = @(Get-MpItens $g.F); $cfg = @{}; foreach ($i in $it) { $cfg[$i.K] = "$($i.Hoje)" }
    $nome = if ($g.F) { $g.F.Jogo } elseif ($g.J) { $g.J.Nome } else { $p.ProcessName }; $csv = Join-Path $SessDir "mapa-$((Get-Date).ToString('yyyyMMdd-HHmmss')).csv"; $pm = Find-PresentMon
    try { New-Item -ItemType Directory -Force -Path $SessDir | Out-Null; $x = Start-PmSessao $pm "$($p.ProcessName).exe" $csv 'OdinMapa' } catch { Stop-MpFalha "Não consegui ligar o medidor de FPS: $($_.Exception.Message)"; return }
    $script:Mp = @{ Fase = 'medindo'; Mapa = $Mapa; Ini = (Get-Date); Pid = $p.Id; Proc = $p.ProcessName; Nome = $nome; JogoId = "$($g.J.Id)"; Cfg = $cfg; Pm = $x; PmExe = $pm; Csv = $csv; Sens = (New-Object Collections.ArrayList) }
    Send-MpBipe 1; Log "Teste de mapas: medindo $Mapa em $nome por 5 minutos."; $script:MpTimer.Start(); $script:MpSel = $Mapa; Show-Mapas
}
$script:MpTimer = New-Object Windows.Threading.DispatcherTimer; $script:MpTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:MpTimer.Add_Tick({ try {
    $m = $script:Mp; if ($m.Fase -eq 'conta') { if ((Get-Date) -ge $m.Fim) { Start-MpMapa $m.Mapa } else { Update-MpRelogio }; return }; if ($m.Fase -ne 'medindo') { $script:MpTimer.Stop(); return }; $sg = ((Get-Date) - $m.Ini).TotalSeconds; $s = $Sync.Stats
    if ($s) { [void]$m.Sens.Add(@{ Seg = $sg; Cpu = $s.Cpu; Gpu = $s.Gpu; GpuTemp = $s.GpuTemp; CpuTemp = $s.CpuTemp; Ram = $(if ($s.RamTotal) { 100 * [double]$s.RamUsed / [double]$s.RamTotal }); Vram = $(if ($s.VramTotal) { 100 * [double]$s.VramUsed / [double]$s.VramTotal }); Ping = $s.Ping; Foco = ([RodinHot]::Frente() -eq $m.Pid) }) }
    Update-MpRelogio
    if ($sg -ge $script:MpDur + 1) { Stop-MpMapa } elseif (-not (Get-Process -Name $m.Proc -EA SilentlyContinue)) { $m.Fechou = $true; Stop-MpMapa } } catch { Write-ErroTela 'Teste de mapas' $_; $script:MpTimer.Stop(); $script:Mp = @{ Fase = 'nada'; Msg = "Deu erro: $($_.Exception.Message)" }; try { Show-Mapas } catch {} } })
$jobMapa42 = {
    . ([scriptblock]::Create($Arg.Fun))
    try { if (-not (Test-Path -LiteralPath $Arg.Csv)) { throw 'o medidor não gravou nenhum quadro' }; $q = Read-MpQuadros $Arg.Csv; if (-not $q -or $q.Count -lt 60) { throw 'o medidor quase não viu quadros deste jogo' }
        Send 'MapaPronto' @{ Min = @(Get-MpMinutos $q $Arg.Sens $Arg.Cap $Arg.Dur) } } catch { Send 'MapaPronto' @{ Erro = $_.Exception.Message } } finally { Remove-Item -LiteralPath $Arg.Csv -Force -EA SilentlyContinue }
}
function Stop-MpMapa {
    $m = $script:Mp; if ($m.Fase -ne 'medindo') { return }; $script:MpTimer.Stop(); $m.Seg = ((Get-Date) - $m.Ini).TotalSeconds; $m.Fase = 'calculando'; Log "Teste de mapas: $($m.Mapa) terminou com $([int]$m.Seg) segundos."; Send-MpBipe 2; Stop-PmSessao $m.Pm $m.PmExe 'OdinMapa'; Show-Mapas
    Start-Task 'Analisar o mapa' $jobMapa42 @{ Fun = $script:MpFun; Csv = $m.Csv; Sens = @($m.Sens); Cap = (Get-MpCap $m.Cfg); Dur = $script:MpDur }
}
$Handlers['MapaPronto'] = { param($v)
    $m = $script:Mp; $script:Mp = @{ Fase = 'nada' }; if ($v.Erro -or -not @($v.Min).Count) { $script:Mp.Msg = "$($m.Mapa) não foi salvo: $(if ($v.Erro) { $v.Erro } else { 'medição muito curta' })."; Log "Teste de mapas: $($script:Mp.Msg)"; Show-Mapas; return }
    $l = Get-MpRodadas; $r = Get-MpUlt; $nova = -not (Test-MpMesmaRodada $r $m.Proc $m.Cfg)
    if ($nova) { $r = @{ Id = [guid]::NewGuid().ToString('N'); Quando = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Jogo = $m.Nome; Proc = $m.Proc; JogoId = $m.JogoId; Cfg = $m.Cfg; Mapas = @() }; [void]$l.Add($r) }
    $script:MpNomes = Add-MpNomes $script:MpNomes $m.Mapa; Set-MpMapa $r @{ Nome = $m.Mapa; Quando = (Get-Date -Format 'dd/MM HH:mm'); Seg = [int]$m.Seg; Ok = ($m.Seg -ge $script:MpDur - 15); Min = @($v.Min) }; $script:MpVer = ''; $script:MpSel = $m.Mapa; Save-MpRodadas
    Log "Teste de mapas: $($m.Mapa) salvo, $((Get-MpResumo $v.Min).Fps) FPS de média$(if ($nova -and $l.Count -gt 1) { ', com configuração nova' })."; Show-Mapas
}
function Open-MpConfig($Sug) {
    $r = Get-MpAtual; $j = Get-CjPorId "$($r.JogoId)"; if (-not $j) { Show-Aviso 'Não achei este jogo na Central.' 'Teste de mapas'; return }; $f = Get-CgFicha $j; if (-not $f -or $f.Erro) { Show-Aviso 'Este jogo não tem as opções abertas no ROdin. Mude dentro do jogo.' 'Teste de mapas'; return }
    $n = Get-CgPre (Get-MpItens $f) ''; if ($Sug -and $n.ContainsKey($Sug.K)) { $n[$Sug.K] = $Sug.Para }; $script:CgE = @{ Id = $j.Id; Pre = $(if ($Sug) { 'meu' } else { 'hoje' }); Novo = $n }; $script:CgVis = 'video'; Go-Page 'pOtimizar'; Set-OtzTab 'Jogos'; $script:CjAba = 'Jogo'; Show-Jogo $j; $pOtimizar.ScrollToTop()
}
function Save-MpRelatorio {
    $r = Get-MpAtual; $l = @("ROdin - teste de mapas, $($r.Jogo)", "Rodada de $($r.Quando)", ''); foreach ($m in $r.Mapas) { $x = Get-MpResumo $m.Min; $l += "MAPA $($m.Nome) - $($x.Fps) FPS, 1% mais baixos $($x.Low), $($x.Trav) travadas$(if (-not $m.Ok) { ', incompleto' })"; foreach ($k in $m.Min) { $l += "  minuto $($k.N): $($k.Fps) FPS | 1% $($k.Low) | travadas $($k.Trav) | placa $($k.Gpu)% | processador $($k.Cpu)% | $($k.TG) °C | ping $($k.Ping) | limite: $($k.Lim)" }; $l += "  $(Get-MpFrase $m.Min)", '' }
    $a = Get-MpAnalise $r.Mapas (Get-MpItRod $r) (Get-MpCap $r.Cfg) ([int]$script:Cfg.MetaFps); $l += 'ANÁLISE GERAL', $a.T, $a.D; $l += $a.Not; $l += '', 'CONFIGURAÇÃO USADA'; foreach ($k in ($r.Cfg.Keys | Sort-Object)) { $l += "$k = $($r.Cfg[$k])" }
    $f = Join-Path ([Environment]::GetFolderPath('Desktop')) "ROdin-Mapas-$(Get-Date -Format 'yyyyMMdd-HHmm').txt"; [IO.File]::WriteAllLines($f, [string[]]$l, (New-Object Text.UTF8Encoding $true)); Log "Relatório salvo em $f"; if (-not $script:MpFalso) { Start-Process notepad.exe "`"$f`"" }; $f
}
# as opções do jogo como estavam na rodada (não como estão agora)
function Get-MpItRod($R) { $j = Get-CjPorId "$($R.JogoId)"; if (-not $j) { return @() }; $f = $null; try { $f = Get-CgFicha $j } catch {}; if ($f -and $f.Erro) { $f = $null }; @(foreach ($i in (Get-MpItens $f)) { $c = $i.Clone(); if ($R.Cfg.ContainsKey($i.K)) { $c.Hoje = $R.Cfg[$i.K] }; $c }) }
function New-MpTab($Cab, $Lin, $Larg) {
    $g = New-Object Windows.Controls.Grid; $g.Margin = '0,8,0,0'; foreach ($w in $Larg) { $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = Get-CjLargura $w; $g.ColumnDefinitions.Add($c) }; $n = 0
    foreach ($l in @(, $Cab) + $Lin) { $rd = New-Object Windows.Controls.RowDefinition; $rd.Height = 'Auto'; $g.RowDefinitions.Add($rd); if ($n) { $z = New-Object Windows.Controls.Border; $z.Height = 1; $z.VerticalAlignment = 'Top'; $z.Background = Brush '#2A2A30'; [Windows.Controls.Grid]::SetRow($z, $n); [Windows.Controls.Grid]::SetColumnSpan($z, $Larg.Count); [void]$g.Children.Add($z) }
        for ($i = 0; $i -lt $l.Count; $i++) { $x = if ($l[$i] -is [Windows.UIElement]) { $l[$i] } else { New-CjT "$($l[$i])" $(if ($n) { 13.5 } else { 12.5 }) $(if ($n) { '#E4E4EA' } else { '#9A9AA5' }) }; $x.VerticalAlignment = 'Center'; $x.Margin = '0,7,10,7'; [Windows.Controls.Grid]::SetRow($x, $n); [Windows.Controls.Grid]::SetColumn($x, $i); [void]$g.Children.Add($x) }; $n++ }
    $g
}
function New-MpLim([string]$L) { $s = New-CjSelo $L $(switch ($L) { 'limite de FPS' { 'info' } 'sem dado' { 'neutro' } default { 'aviso' } }); $s.HorizontalAlignment = 'Left'; $s }
function Update-MpRelogio {
    $m = $script:Mp; if (-not $script:MpRel) { return }
    if ($m.Fase -eq 'conta') { $script:MpRel.Text = "Começa em $([int][math]::Max(0, [math]::Ceiling(($m.Fim - (Get-Date)).TotalSeconds)))" }
    elseif ($m.Fase -eq 'medindo') { $sg = [math]::Min($script:MpDur, ((Get-Date) - $m.Ini).TotalSeconds); $script:MpRel.Text = "$([int][math]::Floor($sg / 60)):$('{0:00}' -f [int][math]::Floor($sg % 60))"; $script:MpSub.Text = "Minuto $([int][math]::Min(5, 1 + [math]::Floor($sg / 60))) de 5, em $($m.Nome). Dois bipes avisam o fim."
        $script:MpBar[0].Width = New-Object Windows.GridLength ([math]::Max(0.001, $sg)), 'Star'; $script:MpBar[1].Width = New-Object Windows.GridLength ([math]::Max(0.001, $script:MpDur - $sg)), 'Star' }
}
# cartão do relógio. $Nome = mapa da aba; durante a medição mostra sempre o mapa que está sendo medido
function New-MpRelogio([string]$Nome) {
    $m = $script:Mp; $f = $m.Fase; if ($f -ne 'nada') { $Nome = $m.Mapa }; $feito = Get-MpDe (Get-MpUlt) $Nome; $pm = [bool](Find-PresentMon); $c = New-CjCartao
    $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,14,0'; [void]$s.Children.Add((New-CjT $(switch ($f) { 'conta' { "$($Nome): volte para o jogo" } 'medindo' { "Medindo $Nome" } 'calculando' { "$($Nome): fazendo o relatório" } default { $Nome } }) 17 '#FFFFFF' 'SemiBold'))
    $w = New-Object Windows.Controls.StackPanel; $w.Orientation = 'Horizontal'; $w.Margin = '0,4,0,2'; $script:MpRel = New-CjT $(if ($f -eq 'calculando') { '5:00' } else { '0:00' }) 40 $(switch ($f) { 'conta' { '#F5B83D' } 'medindo' { '#3DDC84' } default { if ($m.Msg) { '#FF7B7B' } else { '#FFFFFF' } } }) 'Bold'; $script:MpRel.TextWrapping = 'NoWrap'; [void]$w.Children.Add($script:MpRel)
    if ($f -ne 'conta') { $x = New-CjT 'de 5:00' 18 '#9A9AA5'; $x.VerticalAlignment = 'Bottom'; $x.Margin = '10,0,0,7'; [void]$w.Children.Add($x) }; [void]$s.Children.Add($w)
    $at = if ($script:MpHot) { ' Dentro do jogo, Ctrl + Alt + M começa na hora.' } else { '' }
    $tx = switch ($f) { 'conta' { if ($m.Achou) { "Jogo encontrado: $($m.Achou).exe. Um bipe avisa quando começar." } else { 'Não achei um jogo conhecido: vou medir o programa que estiver na frente quando a contagem acabar.' } } 'medindo' { 'Dois bipes avisam o fim.' } 'calculando' { 'Leva alguns segundos.' } default { if ($m.Msg) { $m.Msg } elseif (-not $pm) { 'Falta o PresentMon, o medidor de FPS grátis da Intel. O ROdin baixa e confere.' } elseif ($feito) { "Já medido com a configuração atual. Medir de novo troca o resultado.$at" } else { "Clique em Começar e volte para o jogo. A medição inicia sozinha em $($script:MpEspera) segundos.$at" } } }
    $script:MpSub = New-CjT $tx 13 $(if ($m.Msg -and $f -eq 'nada') { '#F5B83D' } else { '#C8C8D0' }); [void]$s.Children.Add($script:MpSub)
    $b = switch ($f) { 'conta' { New-CjBtn 'Cancelar' 'Ghost' $null { Invoke-MpSeguro { Stop-MpConta } } } 'medindo' { New-CjBtn 'Encerrar mapa' 'Ghost' $null { Invoke-MpSeguro { Stop-MpMapa } } } 'calculando' { New-Object Windows.Controls.StackPanel } default { New-CjBtn $(if (-not $pm) { 'Baixar PresentMon' } elseif ($m.Msg) { 'Tentar de novo' } elseif ($feito) { 'Medir de novo' } else { "Começar em $($script:MpEspera) s" }) '' $Nome { param($o) $script:MpClique = [string]$o.Tag; Invoke-MpSeguro { Start-MpConta $script:MpClique } } } }; $b.VerticalAlignment = 'Center'; [void]$c.S.Children.Add((New-CjLado $s $b))
    $g = New-Object Windows.Controls.Grid; $g.Height = 8; $g.Margin = '0,12,0,0'; $z = New-Object Windows.Controls.Border; $z.CornerRadius = 4; $z.Background = Brush '#2A2A30'; [Windows.Controls.Grid]::SetColumnSpan($z, 2); [void]$g.Children.Add($z); $script:MpBar = @(); foreach ($q in $(if ($f -eq 'calculando') { @(1, 0.001) } else { @(0.001, 1) })) { $k = New-Object Windows.Controls.ColumnDefinition; $k.Width = New-Object Windows.GridLength $q, 'Star'; $g.ColumnDefinitions.Add($k); $script:MpBar += $k }
    $z = New-Object Windows.Controls.Border; $z.CornerRadius = 4; $z.Background = Brush '#3DDC84'; [void]$g.Children.Add($z); [void]$c.S.Children.Add($g); Update-MpRelogio; $c.B
}
# caixa para criar ou renomear mapa
function New-MpCaixa([string]$Valor, [string]$Dica, [string]$Botao, [scriptblock]$Acao) {
    $w = New-Object Windows.Controls.StackPanel; $w.Orientation = 'Horizontal'; $g = New-Object Windows.Controls.Grid; $g.Width = 330; $tb = New-Object Windows.Controls.TextBox; $tb.Text = $Valor; $tb.Padding = '12,7'; $tb.FontSize = 13.5; $tb.Tag = $Acao; $d = New-CjT $Dica 13.5 '#7F8CA8'; $d.Margin = '15,0,0,0'; $d.VerticalAlignment = 'Center'; $d.IsHitTestVisible = $false; if ($Valor) { $d.Visibility = 'Collapsed' }; [void]$g.Children.Add($tb); [void]$g.Children.Add($d)
    $tb.Add_TextChanged({ param($o) $o.Parent.Children[1].Visibility = if ($o.Text) { 'Collapsed' } else { 'Visible' } }); $tb.Add_KeyDown({ param($o, $k) if ($k.Key -eq 'Return') { $k.Handled = $true; $script:MpClique = $o; Invoke-MpSeguro { & $script:MpClique.Tag $script:MpClique.Text } } })
    [void]$w.Children.Add($g); $b = New-CjBtn $Botao '' $tb { param($o) $script:MpClique = $o.Tag; Invoke-MpSeguro { & $script:MpClique.Tag $script:MpClique.Text } }; $b.Margin = '8,0,0,0'; [void]$w.Children.Add($b); $w
}
function Add-MpMapas([string]$T) { [void](Get-MpRodadas); $n = $script:MpNomes.Count; $script:MpNomes = Add-MpNomes $script:MpNomes $T; if ($script:MpNomes.Count -gt $n) { $script:MpSel = $script:MpNomes[$n]; $script:MpEdit = ''; Save-MpRodadas }; Show-Mapas }
function Rename-MpMapa([string]$T) {
    $T = $T.Trim() -replace '\s+', ' '; $v = $script:MpSel; if (-not $T -or $T -ceq $v) { $script:MpEdit = ''; Show-Mapas; return }
    if (@($script:MpNomes | Where-Object { $_ -ne $v -and (Get-MpNome $_) -eq (Get-MpNome $T) }).Count) { Show-Aviso "Já existe um mapa chamado $T." 'Teste de mapas'; return }
    foreach ($r in (Get-MpRodadas)) { foreach ($m in $r.Mapas) { if ((Get-MpNome "$($m.Nome)") -eq (Get-MpNome $v)) { $m.Nome = $T } } }; $script:MpNomes = @($script:MpNomes | ForEach-Object { if ($_ -eq $v) { $T } else { $_ } }); $script:MpSel = $T; $script:MpEdit = ''; Save-MpRodadas; Show-Mapas
}
function Remove-MpMapa {
    $v = $script:MpSel; if (-not (Confirm "Apagar o mapa $v e todas as medições dele?" 'Teste de mapas' 'Apagar')) { return }; $l = Get-MpRodadas
    foreach ($r in @($l)) { $r.Mapas = @($r.Mapas | Where-Object { (Get-MpNome "$($_.Nome)") -ne (Get-MpNome $v) }); if (-not $r.Mapas.Count) { $l.Remove($r) } }; $script:MpNomes = @($script:MpNomes | Where-Object { $_ -ne $v }); $script:MpSel = "$($script:MpNomes | Select-Object -First 1)"; $script:MpVer = ''; Save-MpRodadas; Show-Mapas
}
function Show-Mapas {
    Register-MpAtalho; $p = $spMapas; $p.Children.Clear(); $script:MpRel = $null; $m = $script:Mp; $l = Get-MpRodadas; $u = Get-MpUlt; $oc = $m.Fase -ne 'nada'; $est = $p.ActualWidth -gt 0 -and $p.ActualWidth -lt 780; $o = { param($v, $un) if ($null -eq $v) { [string][char]0x2014 } else { "$v$un" } }
    if (-not $script:MpNomes.Count -and -not $oc) {
        $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Qual mapa você vai jogar?' 17 '#FFFFFF' 'SemiBold')); $x = New-CjT 'Escreva o nome e a aba dele aparece, com o relógio e o botão Começar. Crie quantos mapas quiser, na hora em que for jogar.' 13.5 '#C8C8D0'; $x.Margin = '0,3,0,12'; [void]$c.S.Children.Add($x); [void]$c.S.Children.Add((New-MpCaixa '' 'Nome do mapa' 'Criar' { param($t) Add-MpMapas $t }))
        foreach ($q in 'Se preferir, dentro do jogo aperte Ctrl + Alt + M: ele mede e você dá o nome depois, em Renomear.', 'Cada medição dura 5 minutos e gera um relatório por minuto. Só números: não grava vídeo.', 'Meça os mapas com a mesma configuração do jogo. A aba Resumo junta tudo e diz o que limita.', 'Quando você mudar a configuração, o ROdin percebe e compara cada mapa, antes e depois.') { $x = New-CjT "• $q" 13 '#9A9AA5'; $x.Margin = '0,8,0,0'; [void]$c.S.Children.Add($x) }; [void]$p.Children.Add($c.B); return }
    # abas: Resumo, um por mapa e novo mapa
    $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,0,0,8'; $ab = { param($t, $tag, $on) $b = New-CjBtn $t $(if ($on) { '' } else { 'Ghost' }) $tag { param($q) $script:MpSel = [string]$q.Tag; $script:MpEdit = ''; if ($script:Mp.Fase -eq 'nada') { $script:Mp = @{ Fase = 'nada' } }; Show-Mapas }; $b.Margin = '0,0,6,6'; $b.MinHeight = 34; $b.Padding = '14,5'; $b.FontSize = 13.5; [void]$w.Children.Add($b) }
    & $ab 'Resumo' '' (-not $script:MpSel); foreach ($q in $script:MpNomes) { $e = Get-MpDe $u $q; & $ab "$q$(if ($oc -and $m.Mapa -eq $q) { ' · medindo' } elseif ($e) { " · $((Get-MpResumo $e.Min).Fps) FPS" })" $q ($q -eq $script:MpSel) }
    $b = New-CjBtn '+ Novo mapa' 'Ghost' $null { $script:MpEdit = if ($script:MpEdit -eq 'novo') { '' } else { 'novo' }; Show-Mapas }; $b.Margin = '0,0,6,6'; $b.MinHeight = 34; $b.Padding = '14,5'; $b.FontSize = 13.5; [void]$w.Children.Add($b); [void]$p.Children.Add($w)
    if ($script:MpEdit -eq 'novo') { $x = New-MpCaixa '' 'Nome do mapa' 'Criar' { param($t) Add-MpMapas $t }; $x.Margin = '0,0,0,12'; [void]$p.Children.Add($x) }
    if ($oc -or $script:MpSel) { [void]$p.Children.Add((New-MpRelogio $script:MpSel)) }
    if ($script:MpSel) { Show-MpMapa $p $script:MpSel $u $est $o $oc } else { Show-MpResumo $p $l $o $oc }
}
# aba de um mapa: relatório por minuto e o histórico dele em cada configuração
function Show-MpMapa($p, [string]$Nome, $u, [bool]$est, $o, [bool]$oc) {
    $q = Get-MpDe $u $Nome; $hs = @(foreach ($r in (Get-MpRodadas)) { $x = Get-MpDe $r $Nome; if ($x) { @{ R = $r; M = $x } } }); $c = New-CjCartao; $e = if ($q) { Get-MpResumo $q.Min } else { $null }
    if ($q) {
        $x = New-CjSelo $(if ($q.Ok) { '5 min completos' } else { "incompleto, $([int][math]::Floor($q.Seg / 60)):$('{0:00}' -f ($q.Seg % 60))" }) $(if ($q.Ok) { 'ok' } else { 'aviso' }); $x.VerticalAlignment = 'Center'; [void]$c.S.Children.Add((New-CjLado (New-CjT "$($e.Fps) FPS de média, 1% mais baixos em $($e.Low)" 17 '#FFFFFF' 'SemiBold') $x)); $fr = Get-MpFrase $q.Min
        $x = New-CjT "$(if ($e.Trav -eq 1) { '1 travada' } elseif ($e.Trav) { "$($e.Trav) travadas" } else { 'Nenhuma travada' }). $($fr.Substring(0, 1).ToUpper())$($fr.Substring(1))" 13.5 '#C8C8D0'; [void]$c.S.Children.Add($x)
        $cb = @('Min.', 'FPS', '1%', 'Travadas', 'Placa', 'Process.', 'Temp.', 'Ping', 'O que limitou'); $lg = @(0.6, 0.8, 0.8, 0.9, 0.8, 0.9, 0.9, 0.9, 1.9); $li = @(foreach ($k in $q.Min) { , @($k.N, (New-CjT "$($k.Fps)" 13.5 '#FFFFFF' 'SemiBold'), $k.Low, $k.Trav, (& $o $k.Gpu '%'), (& $o $k.Cpu '%'), (& $o $k.TG ' °C'), (& $o $k.Ping ' ms'), (New-MpLim $k.Lim)) })
        if ($est) { $cb = @($cb[0, 1, 2, 3, 4, 5, 8]); $lg = @($lg[0, 1, 2, 3, 4, 5, 8]); $li = @(foreach ($y in $li) { , @($y[0, 1, 2, 3, 4, 5, 8]) }) }; [void]$c.S.Children.Add((New-MpTab $cb $li $lg)) }
    else { [void]$c.S.Children.Add((New-CjT $(if ($hs.Count) { 'Ainda não medido com a configuração atual.' } else { 'Este mapa ainda não foi medido.' }) 15 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT 'O relatório de cada minuto aparece aqui quando a medição terminar.' 13 '#9A9AA5')) }
    if ($hs.Count -gt 1 -or ($hs.Count -and -not $q)) { $x = New-CjT 'Este mapa em cada configuração' 14 '#FFFFFF' 'SemiBold'; $x.Margin = '0,14,0,0'; [void]$c.S.Children.Add($x); [array]::Reverse($hs); [void]$c.S.Children.Add((New-MpTab @('Quando', 'FPS médio', '1% mais baixos', 'Travadas', 'Limite principal') @(foreach ($h in @($hs | Select-Object -First 6)) { $y = Get-MpResumo $h.M.Min; , @($h.M.Quando, (New-CjT "$($y.Fps)" 13.5 '#FFFFFF' 'SemiBold'), $y.Low, $y.Trav, (New-MpLim $y.Lim)) }) @(1.2, 1, 1, 1, 1.5))) }
    if ($script:MpEdit -eq 'renomear') { $x = New-MpCaixa $Nome 'Nome do mapa' 'Salvar nome' { param($t) Rename-MpMapa $t }; $x.Margin = '0,14,0,0'; [void]$c.S.Children.Add($x) }
    elseif (-not $oc) { $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,14,0,0'; $b = New-CjBtn 'Renomear' 'Ghost' $null { $script:MpEdit = 'renomear'; Show-Mapas }; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b); [void]$w.Children.Add((New-CjBtn 'Apagar mapa' 'Ghost' $null { Invoke-MpSeguro { Remove-MpMapa } })); [void]$c.S.Children.Add($w) }
    [void]$p.Children.Add($c.B)
}
# aba Resumo: todos os mapas da configuração, o que limita, o que testar e o antes e depois
function Show-MpResumo($p, $l, $o, [bool]$oc) {
    $r = Get-MpAtual; if (-not $r) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Ainda não há medições' 16 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT 'Abra a aba de um mapa e clique em Começar.' 13.5 '#C8C8D0')); [void]$p.Children.Add($c.B); return }
    if ($l.Count -gt 1) { $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,0,0,8'; $x = New-CjT 'Configurações testadas:' 13 '#9A9AA5'; $x.VerticalAlignment = 'Center'; $x.Margin = '0,0,10,4'; [void]$w.Children.Add($x); foreach ($q in @($l | Select-Object -Last 5)) { $b = New-CjBtn "$($q.Jogo) · $(([datetime]::ParseExact($q.Quando, 'yyyy-MM-dd HH:mm', $null)).ToString('dd/MM HH:mm'))" $(if ($q.Id -eq $r.Id) { '' } else { 'Ghost' }) $q.Id { param($o) $script:MpVer = [string]$o.Tag; Show-Mapas }; $b.Margin = '0,0,6,4'; $b.MinHeight = 32; $b.Padding = '12,4'; $b.FontSize = 13; [void]$w.Children.Add($b) }; [void]$p.Children.Add($w) }
    $ix = $l.IndexOf($r); $an = $null; for ($i = $ix - 1; $i -ge 0; $i--) { if ($l[$i].Proc -eq $r.Proc -and @($l[$i].Mapas).Count) { $an = $l[$i]; break } }; $itr = @(Get-MpItRod $r)
    if ($an) {
        $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Antes e depois' 17 '#FFFFFF' 'SemiBold')); $df = @(Get-MpDifCfg $an.Cfg $r.Cfg); $nm = { param($k) $i = @($itr | Where-Object { $_.K -eq $k })[0]; if ($i) { "$($i.N): $(Get-CgNome $i "$($an.Cfg[$k])") para $(Get-CgNome $i "$($r.Cfg[$k])")" } else { $k } }
        [void]$c.S.Children.Add((New-CjT $(if ($df.Count) { "Mudou: $((@($df | Select-Object -First 6 | ForEach-Object { & $nm $_ }) -join '; '))$(if ($df.Count -gt 6) { " e mais $($df.Count - 6)" })." } elseif ($r.Cfg.Count) { 'A configuração do jogo é a mesma nas duas.' } else { 'O ROdin não lê as opções deste jogo, então não sabe o que mudou.' }) 13 '#9A9AA5'))
        $cp = @(Get-MpComparar $an $r); if ($cp.Count) { [void]$c.S.Children.Add((New-MpTab @('Mapa', 'Antes', 'Agora', '1% mais baixos', 'Resultado') @(foreach ($q in $cp) { $e = New-CjSelo $q.T $q.St; $e.HorizontalAlignment = 'Left'; , @($q.Nome, "$($q.A.Fps) FPS", (New-CjT "$($q.D.Fps) FPS" 13.5 '#FFFFFF' 'SemiBold'), "$($q.A.Low) $([char]0x2192) $($q.D.Low)", $e) }) @(1.3, 1, 1, 1, 1.2))); $x = New-CjT 'Menos de 5% de diferença conta como quase igual: uma partida nunca repete a outra.' 12.5 '#9A9AA5' } else { $x = New-CjT 'Meça de novo um mapa que você já mediu antes para comparar.' 13 '#F5B83D' }; $x.Margin = '0,8,0,0'; [void]$c.S.Children.Add($x); [void]$p.Children.Add($c.B) }
    $n = @($r.Mapas).Count; $a = Get-MpAnalise $r.Mapas $itr (Get-MpCap $r.Cfg) ([int]$script:Cfg.MetaFps); if (-not $a) { return }; $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT "Análise geral, $($r.Jogo), $n mapa$(if ($n -gt 1) { 's' })" 12.5 '#9A9AA5')); [void]$c.S.Children.Add((New-CjT $a.T 18 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT $a.D 13.5 '#C8C8D0'))
    $or = @($r.Mapas | Sort-Object { (Get-MpResumo $_.Min).Fps }); [void]$c.S.Children.Add((New-MpTab @('Mapa', 'FPS médio', '1% mais baixos', 'Travadas', 'Temp. máx.', 'Limite principal') @(foreach ($q in $or) { $e = Get-MpResumo $q.Min; , @($q.Nome, (New-CjT "$($e.Fps)" 13.5 '#FFFFFF' 'SemiBold'), $e.Low, $e.Trav, (& $o $e.TG ' °C'), (New-MpLim $e.Lim)) }) @(1.3, 1, 1, 0.8, 0.9, 1.4)))
    $nt = @(); if ($n -gt 1) { $nt += "O mapa mais pesado é $($or[0].Nome): é o melhor para testar uma mudança." }; if ($n -lt 3) { $nt += 'Com 3 mapas ou mais, a análise fica mais confiável.' }; $fa = @($script:MpNomes | Where-Object { -not (Get-MpDe $r $_) }); if ($fa.Count -and $r.Id -eq (Get-MpUlt).Id) { $nt += "Falta medir: $((@($fa | Select-Object -First 8)) -join ', ')$(if ($fa.Count -gt 8) { " e mais $($fa.Count - 8)" })." }
    foreach ($q in @($nt) + @($a.Not)) { if ($q) { $x = New-CjT "• $q" 13 '#C8C8D0'; $x.Margin = '0,6,0,0'; [void]$c.S.Children.Add($x) } }
    if ($a.Sug.Count) { $x = New-CjT 'O que testar, na ordem do que costuma pesar mais' 14 '#FFFFFF' 'SemiBold'; $x.Margin = '0,14,0,0'; [void]$c.S.Children.Add($x); $k = 0
        foreach ($q in $a.Sug) { $i = @($itr | Where-Object { $_.K -eq $q.K })[0]; $e = New-Object Windows.Controls.StackPanel; $e.VerticalAlignment = 'Center'; [void]$e.Children.Add((New-CjT "$($q.N): $(Get-CgNome $i $q.De) para $(Get-CgNome $i $q.Para)" 14)); $b = New-CjBtn $(if ($k) { 'Testar este' } else { 'Testar primeiro' }) $(if ($k) { 'Ghost' } else { '' }) $q { param($o) Open-MpConfig $o.Tag }; $b.MinHeight = 30; $b.Padding = '12,3'; $b.FontSize = 13; $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,8,0,8'; $z.Margin = $(if ($k) { '0' } else { '0,8,0,0' }); $z.Child = New-CjLado $e $b; [void]$c.S.Children.Add($z); $k++ }
        [void]$c.S.Children.Add((New-CjT 'O botão abre a configuração do jogo com a opção já marcada. Nada muda até você clicar em Aplicar, com o jogo fechado.' 12.5 '#9A9AA5')) }
    $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,14,0,0'; if ($r.Cfg.Count -and $r.JogoId) { $sv = @((Get-MsLista) | Where-Object { $_.JogoId -eq $r.JogoId -and -not @(Get-MpDifCfg $_.V $r.Cfg).Count })[0]; if ($sv) { $x = New-CjSelo "salva como $($sv.Nome)" 'ok'; $x.VerticalAlignment = 'Center'; $x.Margin = '0,0,10,0'; [void]$w.Children.Add($x) } else { $b = New-CjBtn 'Salvar esta configuração' '' $null { $script:MpEdit = if ($script:MpEdit -eq 'salvar') { '' } else { 'salvar' }; Show-Mapas }; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b) }; $b = New-CjBtn 'Minhas configurações' 'Ghost' $null { $j = Get-CjPorId "$((Get-MpAtual).JogoId)"; if ($j) { Go-Page 'pOtimizar'; Set-OtzTab 'Jogos'; $script:CjAba = 'Salvas'; Show-Jogo $j; $pOtimizar.ScrollToTop() } }; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b) }
    $b = New-CjBtn 'Salvar relatório' 'Ghost' $null { Invoke-MpSeguro { [void](Save-MpRelatorio) } }; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b)
    if (-not $oc) { if ($r.Id -eq (Get-MpUlt).Id -and -not $r.Fim) { $b = New-CjBtn 'Começar outra rodada' 'Ghost' $null { (Get-MpAtual).Fim = $true; Save-MpRodadas; Log 'Teste de mapas: a próxima medição abre uma rodada nova.'; Show-Aviso 'A próxima medição vai para uma rodada nova, separada desta. Use quando mudar algo fora do jogo, como o driver ou um ajuste da NVIDIA.' 'Teste de mapas' }; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b) }
        [void]$w.Children.Add((New-CjBtn 'Apagar estas medições' 'Ghost' $null { Invoke-MpSeguro { $r = Get-MpAtual; if (Confirm 'Apagar as medições desta configuração? Os nomes dos mapas continuam.' 'Teste de mapas' 'Apagar') { (Get-MpRodadas).Remove($r); $script:MpVer = ''; Save-MpRodadas; Show-Mapas } } })) }; [void]$c.S.Children.Add($w)
    if ($script:MpEdit -eq 'salvar') { $x = New-MpCaixa '' 'Nome, por exemplo: Sombras médias' 'Salvar' { param($t) $r = Get-MpAtual; if (Add-MsConfig "$($r.JogoId)" $r.Jogo $t $r.Cfg) { $script:MpEdit = '' }; Show-Mapas }; $x.Margin = '0,12,0,0'; [void]$c.S.Children.Add($x) }; [void]$p.Children.Add($c.B)
}
# ---------------------------------------------------------------- Minhas configurações (aba do jogo na Central)
$script:MsArq = Join-Path $DataDir 'configs-jogos.json'; $script:MsL = $null; $script:MsEdit = ''; $script:MsVer = ''
function Get-MsLista { if ($null -eq $script:MsL) { $script:MsL = @(); try { if (Test-Path -LiteralPath $script:MsArq) { $script:MsL = @((ConvertTo-MpH ([IO.File]::ReadAllText($script:MsArq) | ConvertFrom-Json)).C | Where-Object { $_ -and $_.Id -and $_.V }) } } catch { Log "Configurações salvas: não consegui ler: $($_.Exception.Message)" } }; , @($script:MsL) }
function Save-MsLista { [IO.File]::WriteAllText($script:MsArq, (@{ C = @($script:MsL) } | ConvertTo-Json -Depth 5 -Compress), (New-Object Text.UTF8Encoding $false)) }
function Add-MsConfig([string]$JogoId, [string]$Jogo, [string]$Nome, $V) {
    $Nome = $Nome.Trim() -replace '\s+', ' '; if ($Nome.Length -gt 40) { $Nome = $Nome.Substring(0, 40).Trim() }; if (-not $Nome) { Show-Aviso 'Escreva um nome para a configuração.' 'Minhas configurações'; return $false }; if (-not $V.Count) { Show-Aviso 'O ROdin não lê as opções deste jogo, então não há o que salvar.' 'Minhas configurações'; return $false }
    $l = Get-MsLista; $x = @($l | Where-Object { $_.JogoId -eq $JogoId -and (Get-MpNome $_.Nome) -eq (Get-MpNome $Nome) })[0]
    if ($x) { if (-not (Confirm "Já existe a configuração $($x.Nome). Trocar pelos valores novos?" 'Minhas configurações' 'Trocar')) { return $false }; $x.V = $V; $x.Quando = (Get-Date -Format 'yyyy-MM-dd HH:mm') } else { $script:MsL = @($l) + @(@{ Id = [guid]::NewGuid().ToString('N'); JogoId = $JogoId; Jogo = $Jogo; Nome = $Nome; Quando = (Get-Date -Format 'yyyy-MM-dd HH:mm'); V = $V }) }
    Save-MsLista; Log "Configuração salva: $Nome ($Jogo)."; $true
}
function Get-MsHoje($It) { $v = @{}; foreach ($i in $It) { $v[$i.K] = "$($i.Hoje)" }; $v }
function Invoke-MsAplicar($C) {
    $j = $script:JogoSel; $f = Get-CgFicha $j; if (-not $f -or $f.Erro) { Show-Aviso 'Não achei o arquivo de opções deste jogo.' 'Minhas configurações'; return }; if (Test-CgAberto $f) { Show-Aviso "O $($f.Jogo) está aberto. Feche o jogo e clique em Aplicar de novo." 'Minhas configurações'; return }
    $it = @(Get-MpItens $f); $n = Get-MsNovo $it $C.V; if (-not @(Get-CgMudancas $it $n.N).Count) { Show-Aviso "O jogo já está com a configuração $($C.Nome)." 'Minhas configurações'; return }
    if ($n.Fora.Count) { Show-Aviso "O jogo mudou e não aceita mais o valor salvo em: $($n.Fora -join ', '). Essas opções ficam como estão hoje." 'Minhas configurações' }
    $script:CgE = @{ Id = $j.Id; Pre = 'salva'; Rot = $C.Nome; Novo = $n.N; F = $f; It = $it }; Invoke-CgAplicar; if ($script:CgE -and $script:CgE.Pre -eq 'salva') { $script:CgE = $null }
}
function Show-MsAba($j) {
    $spJogo.Children.Clear(); $f = $null; try { $f = Get-CgFicha $j } catch {}; $it = @(if ($f -and -not $f.Erro) { Get-MpItens $f })
    if (-not $it.Count) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'O ROdin ainda não lê as opções deste jogo' 16 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT 'Por enquanto, dá para salvar configurações do Call of Duty MW4 e do Dota 2.' 13.5 '#C8C8D0')); [void]$spJogo.Children.Add($c.B); return }
    $hj = Get-MsHoje $it; $rod = @((Get-MpRodadas) | ForEach-Object { $_ }); $l = @((Get-MsLista) | Where-Object { $_.JogoId -eq $j.Id } | ForEach-Object { @{ Id = $_.Id; C = $_; H = (Get-MsMapas $_.V $j.Id $rod); Hoje = -not @(Get-CgMudancas $it (Get-MsNovo $it $_.V).N).Count } })
    $pl = Get-MsPlacar $l; $l = @($l | Sort-Object @{ Expression = { if ($pl.P[$_.Id]) { -$pl.P[$_.Id].Fps } else { 0 } } }, { $_.C.Nome }); $ja = @($l | Where-Object { $_.Hoje })[0]; $hh = Get-MsMapas $hj $j.Id $rod; $est = $spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 780
    # a que está no jogo agora
    $c = New-CjCartao; $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,14,0'; [void]$s.Children.Add((New-CjT $(if ($ja) { "No jogo agora: $($ja.C.Nome)" } else { 'A configuração de agora ainda não foi salva' }) 17 '#FFFFFF' 'SemiBold'))
    $x = Get-MsPlacar @(@{ Id = 'h'; H = $hh }); [void]$s.Children.Add((New-CjT $(if ($hh.Count) { "$($x.P['h'].Fps) FPS de média, 1% mais baixos em $($x.P['h'].Low), em $($hh.Count) mapa$(if ($hh.Count -gt 1) { 's' }) medido$(if ($hh.Count -gt 1) { 's' })." } else { 'Ainda sem FPS: meça os mapas em Desempenho, Teste de mapas.' }) 13.5 '#C8C8D0'))
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $bs.VerticalAlignment = 'Center'; $b = New-CjBtn 'Ir para o Teste de mapas' 'Ghost' $null { Go-Page 'pDesempenho'; Set-DsAba 'mapas' }; [void]$bs.Children.Add($b); if (-not $ja) { $b.Margin = '0,0,8,0'; if ($script:MsEdit -ne 'nova') { [void]$bs.Children.Add((New-CjBtn 'Salvar esta' '' $null { $script:MsEdit = 'nova'; Show-MsAba $script:JogoSel })) } }
    [void]$c.S.Children.Add((New-CjLado $s $bs)); if ($script:MsEdit -eq 'nova' -and -not $ja) { $x = New-MpCaixa '' 'Nome, por exemplo: Sombras médias' 'Salvar' { param($t) $jj = $script:JogoSel; $ff = Get-CgFicha $jj; if (Add-MsConfig $jj.Id $ff.Jogo $t (Get-MsHoje (Get-MpItens $ff))) { $script:MsEdit = '' }; Show-MsAba $jj }; $x.Margin = '0,12,0,0'; [void]$c.S.Children.Add($x) }; [void]$spJogo.Children.Add($c.B)
    # salvas
    $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Minhas configurações' 17 '#FFFFFF' 'SemiBold'))
    if (-not $l.Count) { [void]$c.S.Children.Add((New-CjT 'Nenhuma salva ainda. Salve a de agora, mude algo, meça os mapas e salve outra. Depois é só escolher a que mais agradar e aplicar.' 13.5 '#C8C8D0')); [void]$spJogo.Children.Add($c.B); return }
    $md = @($l | Where-Object { $_.H.Count }).Count; [void]$c.S.Children.Add((New-CjT $(if ($md -gt 1 -and $pl.Comuns.Count) { "Da que deu mais FPS para a que deu menos, contando $(if ($pl.Comuns.Count -gt 1) { "os $($pl.Comuns.Count) mapas" } else { 'o mapa' }) que todas mediram.$(if (-not $pl.Melhor) { ' As primeiras estão quase iguais: menos de 5% de diferença.' })" } elseif ($md -gt 1) { 'Estas configurações não têm nenhum mapa em comum, então as médias não se comparam. Meça o mesmo mapa em todas.' } else { 'O FPS vem do Teste de mapas, medido com exatamente estes valores.' }) 13 '#9A9AA5'))
    foreach ($q in $l) {
        $p = $pl.P[$q.Id]; $g = New-Object Windows.Controls.Grid; foreach ($w in $(if ($est) { @(1, -200) } else { @(1, -110, -110, -290) })) { $k = New-Object Windows.Controls.ColumnDefinition; $k.Width = Get-CjLargura $w; $g.ColumnDefinitions.Add($k) }
        $s = New-Object Windows.Controls.StackPanel; $s.VerticalAlignment = 'Center'; $s.Margin = '0,0,12,0'; $w = New-Object Windows.Controls.WrapPanel; [void]$w.Children.Add((New-CjT $q.C.Nome 15 '#FFFFFF' 'SemiBold')); $sl = New-Object Collections.ArrayList; if ($q.Hoje) { [void]$sl.Add(@{ T = 'no jogo agora'; C = 'info' }) }; if ($pl.Melhor -eq $q.Id) { [void]$sl.Add(@{ T = 'maior FPS'; C = 'ok' }) }; foreach ($z in $sl) { $e = New-CjSelo $z.T $z.C; $e.Margin = '8,0,0,0'; $e.VerticalAlignment = 'Center'; [void]$w.Children.Add($e) }; [void]$s.Children.Add($w)
        $df = @(Get-CgMudancas $it (Get-MsNovo $it $q.C.V).N); $dn = Get-MsNovo $it $q.C.V; [void]$s.Children.Add((New-CjT $(if ($q.Hoje) { "Salva em $([datetime]::ParseExact($q.C.Quando, 'yyyy-MM-dd HH:mm', $null).ToString('dd/MM HH:mm'))" } else { "Muda: $((@($df | Select-Object -First 3 | ForEach-Object { "$($_.N) em $(Get-CgNome $_ $dn.N[$_.K])" }) -join ', '))$(if ($df.Count -gt 3) { " e mais $($df.Count - 3)" })" }) 12.5 '#9A9AA5'))
        $fx = { param($a, $b, $cr) $u = New-Object Windows.Controls.StackPanel; $u.VerticalAlignment = 'Center'; [void]$u.Children.Add((New-CjT $a 17 $cr 'SemiBold')); [void]$u.Children.Add((New-CjT $b 12 '#9A9AA5')); $u }
        if ($est) { [void]$s.Children.Add((New-CjT $(if ($p) { "$($p.Fps) FPS, 1% em $($p.Low), $($p.Tot) mapa$(if ($p.Tot -gt 1) { 's' })" } else { 'sem medição' }) 13.5 '#FFFFFF' 'SemiBold')) } else { $x = & $fx $(if ($p) { "$($p.Fps)" } else { [string][char]0x2014 }) $(if ($p) { "FPS, $($p.Tot) mapa$(if ($p.Tot -gt 1) { 's' })" } else { 'sem medição' }) $(if ($pl.Melhor -eq $q.Id) { '#3DDC84' } else { '#FFFFFF' }); [Windows.Controls.Grid]::SetColumn($x, 1); [void]$g.Children.Add($x); $x = & $fx $(if ($p) { "$($p.Low)" } else { [string][char]0x2014 }) '1% mais baixos' '#FFFFFF'; [Windows.Controls.Grid]::SetColumn($x, 2); [void]$g.Children.Add($x) }
        [void]$g.Children.Add($s); $w = New-Object Windows.Controls.WrapPanel; $w.HorizontalAlignment = 'Right'; $w.VerticalAlignment = 'Center'; $mk = { param($t, $es, $ac) $b = New-CjBtn $t $es $q.C $ac; $b.MinHeight = 32; $b.Padding = '12,4'; $b.FontSize = 13; $b.Margin = '6,2,0,2'; [void]$w.Children.Add($b); $b }
        $b = & $mk 'Aplicar no jogo' '' { param($o) Invoke-MsAplicar $o.Tag }; $b.IsEnabled = -not $q.Hoje; [void](& $mk 'Renomear' 'Ghost' { param($o) $script:MsEdit = if ($script:MsEdit -eq $o.Tag.Id) { '' } else { $o.Tag.Id }; Show-MsAba $script:JogoSel }); [void](& $mk 'Apagar' 'Ghost' { param($o) if (Confirm "Apagar a configuração $($o.Tag.Nome)? O jogo não muda." 'Minhas configurações' 'Apagar') { $id = $o.Tag.Id; $script:MsL = @($script:MsL | Where-Object { $_.Id -ne $id }); Save-MsLista; Show-MsAba $script:JogoSel } })
        [Windows.Controls.Grid]::SetColumn($w, $g.ColumnDefinitions.Count - 1); [void]$g.Children.Add($w); $u = New-Object Windows.Controls.StackPanel; [void]$u.Children.Add($g)
        if ($script:MsEdit -eq $q.Id) { $x = New-MpCaixa $q.C.Nome 'Nome da configuração' 'Salvar nome' { param($t) $t = $t.Trim(); $id = $script:MsEdit; if ($t -and -not @($script:MsL | Where-Object { $_.Id -ne $id -and $_.JogoId -eq $script:JogoSel.Id -and (Get-MpNome $_.Nome) -eq (Get-MpNome $t) }).Count) { foreach ($y in $script:MsL) { if ($y.Id -eq $id) { $y.Nome = $t } }; $script:MsEdit = ''; Save-MsLista; Show-MsAba $script:JogoSel } else { Show-Aviso 'Escolha um nome que ainda não existe.' 'Minhas configurações' } }; $x.Margin = '0,10,0,0'; [void]$u.Children.Add($x) }
        $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,11,0,11'; $z.Margin = '0'; $z.Child = $u; [void]$c.S.Children.Add($z)
    }
    [void]$c.S.Children.Add((New-CjT 'Aplicar mostra o que vai mudar e pede confirmação, com o jogo fechado. Dá para voltar pela Central Desfazer.' 12.5 '#9A9AA5')); [void]$spJogo.Children.Add($c.B)
    # mapa por mapa
    $me = @($l | Where-Object { $_.H.Count } | Select-Object -First 4); if ($me.Count -gt 1) {
        $mp = [ordered]@{}; foreach ($q in $me) { foreach ($k in $q.H.Keys) { if (-not $mp.Contains($k)) { $mp[$k] = $q.H[$k].Nome } } }; $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'FPS médio em cada mapa' 16 '#FFFFFF' 'SemiBold'))
        $ln = @(foreach ($k in $mp.Keys) { $vs = @($me | ForEach-Object { if ($_.H.Contains($k)) { $_.H[$k].R.Fps } else { 0 } }); $tp = ($vs | Measure-Object -Maximum).Maximum; $cel = @($mp[$k]); foreach ($v in $vs) { $cel += $(if ($v) { New-CjT "$v" 13.5 $(if ($v -eq $tp) { '#3DDC84' } else { '#E4E4EA' }) 'SemiBold' } else { [string][char]0x2014 }) }; , $cel })
        [void]$c.S.Children.Add((New-MpTab (@('Mapa') + @($me | ForEach-Object { $_.C.Nome })) $ln (@(1.3) + @($me | ForEach-Object { 1 })))); [void]$spJogo.Children.Add($c.B) }
}
$spMapas.Add_SizeChanged({ param($o, $e) if (($e.PreviousSize.Width -lt 780) -ne ($e.NewSize.Width -lt 780)) { [void]$win.Dispatcher.BeginInvoke([Action] { if ($script:DsAba -eq 'mapas') { Show-Mapas } }) } })

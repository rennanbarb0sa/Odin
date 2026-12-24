# ROdin - Teste de mapas: mede 3 mapas de 5 minutos, com relatório por minuto, análise geral e comparação (1.2.42)
# Só números: FPS pelo PresentMon (Intel) e os sensores do próprio ROdin. Não grava vídeo e não toca no jogo.

# >>> mapas
$script:MpDur = 300; $script:MpQtd = 3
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
# >>> mapas-fim

$script:MpFun = [regex]::Match([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Mapas.ps1')), '(?s)# >>> mapas\r?\n(.*?)# >>> mapas-fim').Groups[1].Value
$script:MpArq = Join-Path $DataDir 'mapas.json'; $script:Mp = @{ Fase = 'nada' }; $script:MpRod = $null; $script:MpVer = ''; $script:MpAbre = ''
function Get-MpRodadas { if ($null -eq $script:MpRod) { $script:MpRod = New-Object Collections.ArrayList; try { if (Test-Path -LiteralPath $script:MpArq) { foreach ($r in @((ConvertTo-MpH ([IO.File]::ReadAllText($script:MpArq) | ConvertFrom-Json)).L)) { if ($r -and $r.Id) { $r.Mapas = @($r.Mapas | Where-Object { $_ }); [void]$script:MpRod.Add($r) } } } } catch { Log "Teste de mapas: não consegui ler o histórico: $($_.Exception.Message)" } }; , $script:MpRod }
function Save-MpRodadas { try { $l = @(@(Get-MpRodadas) | ForEach-Object { $_ } | Select-Object -Last 20); [IO.File]::WriteAllText($script:MpArq, (@{ L = $l } | ConvertTo-Json -Depth 8 -Compress), (New-Object Text.UTF8Encoding $false)) } catch { Log "Teste de mapas: não consegui salvar: $($_.Exception.Message)" } }
function Get-MpAtual { $l = Get-MpRodadas; if ($script:MpVer) { $x = @($l | Where-Object { $_.Id -eq $script:MpVer })[0]; if ($x) { return $x } }; if ($l.Count) { $l[$l.Count - 1] } else { $null } }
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

function Start-MpPreparo {
    if ($script:Mp.Fase -in 'medindo', 'calculando') { return }; if (-not (Find-PresentMon)) { Install-PresentMon; return }
    if (-not [RodinHot]::RegisterHotKey($script:HotHwnd, 703, 0x4003, 0x4D)) { [void][RodinHot]::UnregisterHotKey($script:HotHwnd, 703); if (-not [RodinHot]::RegisterHotKey($script:HotHwnd, 703, 0x4003, 0x4D)) { Show-Aviso 'O atalho Ctrl + Alt + M está em uso por outro programa. Feche esse programa e tente de novo.' 'Teste de mapas'; return } }
    $script:Mp = @{ Fase = 'pronto' }; $script:MpVer = ''; Log 'Teste de mapas pronto: no jogo, aperte Ctrl + Alt + M quando a partida começar.'; Show-Mapas
}
function Stop-MpPreparo { try { [void][RodinHot]::UnregisterHotKey($script:HotHwnd, 703) } catch {}; $script:Mp = @{ Fase = 'nada' }; Show-Mapas }
function Invoke-MpAtalho { if ($script:Mp.Fase -eq 'pronto') { Start-MpMapa } elseif ($script:Mp.Fase -eq 'medindo' -and ((Get-Date) - $script:Mp.Ini).TotalSeconds -gt 3) { Stop-MpMapa } }
function Start-MpMapa {
    $p = $null; try { $p = Get-Process -Id ([RodinHot]::Frente()) -EA Stop } catch {}
    if ($script:MpFalso) { $p = Get-Process -Name $script:MpFalso | Select-Object -First 1 }
    if (-not $p -or $p.Id -eq $PID -or $p.ProcessName -in 'explorer', 'powershell', 'ROdin') { Send-MpBipe 3; $script:Mp.Msg = 'O jogo não estava na frente quando você apertou o atalho. Volte para o jogo e aperte de novo.'; Log "Teste de mapas: $($script:Mp.Msg)"; Show-Mapas; return }
    $path = ''; try { $path = "$($p.Path)" } catch {}; $g = Get-MpJogo $p.ProcessName $path; $it = @(Get-MpItens $g.F); $cfg = @{}; foreach ($i in $it) { $cfg[$i.K] = "$($i.Hoje)" }
    $nome = if ($g.F) { $g.F.Jogo } elseif ($g.J) { $g.J.Nome } else { $p.ProcessName }; $csv = Join-Path $SessDir "mapa-$((Get-Date).ToString('yyyyMMdd-HHmmss')).csv"; $pm = Find-PresentMon
    try { New-Item -ItemType Directory -Force -Path $SessDir | Out-Null; $x = Start-PmSessao $pm "$($p.ProcessName).exe" $csv 'OdinMapa' } catch { Send-MpBipe 3; $script:Mp.Msg = "Não consegui ligar o medidor de FPS: $($_.Exception.Message)"; Log "Teste de mapas: $($script:Mp.Msg)"; Show-Mapas; return }
    $script:Mp = @{ Fase = 'medindo'; Ini = (Get-Date); Pid = $p.Id; Proc = $p.ProcessName; Nome = $nome; JogoId = "$($g.J.Id)"; Cfg = $cfg; Pm = $x; PmExe = $pm; Csv = $csv; Sens = (New-Object Collections.ArrayList) }
    Send-MpBipe 1; Log "Teste de mapas: medindo $nome por 5 minutos."; $script:MpTimer.Start(); Show-Mapas
}
$script:MpTimer = New-Object Windows.Threading.DispatcherTimer; $script:MpTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:MpTimer.Add_Tick({ try {
    $m = $script:Mp; if ($m.Fase -ne 'medindo') { $script:MpTimer.Stop(); return }; $sg = ((Get-Date) - $m.Ini).TotalSeconds; $s = $Sync.Stats
    if ($s) { [void]$m.Sens.Add(@{ Seg = $sg; Cpu = $s.Cpu; Gpu = $s.Gpu; GpuTemp = $s.GpuTemp; CpuTemp = $s.CpuTemp; Ram = $(if ($s.RamTotal) { 100 * [double]$s.RamUsed / [double]$s.RamTotal }); Vram = $(if ($s.VramTotal) { 100 * [double]$s.VramUsed / [double]$s.VramTotal }); Ping = $s.Ping; Foco = ([RodinHot]::Frente() -eq $m.Pid) }) }
    if ($script:MpRel) { $script:MpRel.Text = "Medindo $($m.Nome): $([int][math]::Floor($sg / 60)):$('{0:00}' -f [int][math]::Floor($sg % 60)) de 5:00" }
    if ($sg -ge $script:MpDur + 1) { Stop-MpMapa } elseif (-not (Get-Process -Name $m.Proc -EA SilentlyContinue)) { $m.Fechou = $true; Stop-MpMapa } } catch { Write-ErroTela 'Teste de mapas' $_ } })
$jobMapa42 = {
    . ([scriptblock]::Create($Arg.Fun))
    try { if (-not (Test-Path -LiteralPath $Arg.Csv)) { throw 'o medidor não gravou nenhum quadro' }; $q = Read-MpQuadros $Arg.Csv; if (-not $q -or $q.Count -lt 60) { throw 'o medidor quase não viu quadros deste jogo' }
        Send 'MapaPronto' @{ Min = @(Get-MpMinutos $q $Arg.Sens $Arg.Cap $Arg.Dur) } } catch { Send 'MapaPronto' @{ Erro = $_.Exception.Message } } finally { Remove-Item -LiteralPath $Arg.Csv -Force -EA SilentlyContinue }
}
function Stop-MpMapa {
    $m = $script:Mp; if ($m.Fase -ne 'medindo') { return }; $script:MpTimer.Stop(); $m.Seg = ((Get-Date) - $m.Ini).TotalSeconds; $m.Fase = 'calculando'; Send-MpBipe 2; Stop-PmSessao $m.Pm $m.PmExe 'OdinMapa'; Show-Mapas
    Start-Task 'Analisar o mapa' $jobMapa42 @{ Fun = $script:MpFun; Csv = $m.Csv; Sens = @($m.Sens); Cap = (Get-MpCap $m.Cfg); Dur = $script:MpDur }
}
$Handlers['MapaPronto'] = { param($v)
    $m = $script:Mp; $script:Mp = @{ Fase = 'pronto' }; if ($v.Erro -or -not @($v.Min).Count) { $script:Mp.Msg = "Este mapa não foi salvo: $(if ($v.Erro) { $v.Erro } else { 'medição muito curta' })."; Log "Teste de mapas: $($script:Mp.Msg)"; Show-Mapas; return }
    $l = Get-MpRodadas; $r = if ($l.Count) { $l[$l.Count - 1] } else { $null }
    # rodada nova: a última já tem os 3 mapas, é de outro jogo ou foi encerrada
    if (-not $r -or @($r.Mapas).Count -ge $script:MpQtd -or $r.Proc -ne $m.Proc -or $r.Fim) { $r = @{ Id = [guid]::NewGuid().ToString('N'); Quando = (Get-Date -Format 'yyyy-MM-dd HH:mm'); Jogo = $m.Nome; Proc = $m.Proc; JogoId = $m.JogoId; Cfg = $m.Cfg; Mudou = @(); Mapas = @() }; [void]$l.Add($r) }
    elseif (@(Get-MpDifCfg $r.Cfg $m.Cfg).Count) { $r.Mudou = @(@($r.Mudou) + @(Get-MpDifCfg $r.Cfg $m.Cfg) | Where-Object { $_ } | Select-Object -Unique) }
    $n = @($r.Mapas).Count + 1; $r.Mapas = @($r.Mapas) + @(@{ N = $n; Nome = ''; Quando = (Get-Date -Format 'HH:mm'); Seg = [int]$m.Seg; Ok = ($m.Seg -ge $script:MpDur - 15); Min = @($v.Min) }); $script:MpAbre = "$($r.Id)|$n"; $script:MpVer = ''; Save-MpRodadas
    Log "Teste de mapas: mapa $n de $($script:MpQtd) salvo, $((Get-MpResumo $v.Min).Fps) FPS de média."; if ($n -ge $script:MpQtd) { Notify 'Teste de mapas concluído' 'Os 3 mapas foram medidos. A análise geral está em Central de jogos, Desempenho.' }; Show-Mapas
}
function Open-MpConfig($Sug) {
    $r = Get-MpAtual; $j = Get-CjPorId "$($r.JogoId)"; if (-not $j) { Show-Aviso 'Não achei este jogo na Central.' 'Teste de mapas'; return }; $f = Get-CgFicha $j; if (-not $f -or $f.Erro) { Show-Aviso 'Este jogo não tem as opções abertas no ROdin. Mude dentro do jogo.' 'Teste de mapas'; return }
    $n = Get-CgPre (Get-MpItens $f) ''; if ($Sug -and $n.ContainsKey($Sug.K)) { $n[$Sug.K] = $Sug.Para }; $script:CgE = @{ Id = $j.Id; Pre = $(if ($Sug) { 'meu' } else { 'hoje' }); Novo = $n }; Go-Page 'pOtimizar'; Set-OtzTab 'Jogos'; $script:CjAba = 'Jogo'; Show-Jogo $j; $pOtimizar.ScrollToTop()
}
function Save-MpRelatorio {
    $r = Get-MpAtual; $l = @("ROdin - teste de mapas, $($r.Jogo)", "Rodada de $($r.Quando)", ''); foreach ($m in $r.Mapas) { $x = Get-MpResumo $m.Min; $l += "MAPA $($m.N)$(if ($m.Nome) { ": $($m.Nome)" }) - $($x.Fps) FPS, 1% mais baixos $($x.Low), $($x.Trav) travadas$(if (-not $m.Ok) { ', incompleto' })"; foreach ($k in $m.Min) { $l += "  minuto $($k.N): $($k.Fps) FPS | 1% $($k.Low) | travadas $($k.Trav) | placa $($k.Gpu)% | processador $($k.Cpu)% | $($k.TG) °C | ping $($k.Ping) | limite: $($k.Lim)" }; $l += "  $(Get-MpFrase $m.Min)", '' }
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
function Show-Mapas {
    $p = $spMapas; $p.Children.Clear(); $script:MpRel = $null; $m = $script:Mp; $l = Get-MpRodadas; $r = Get-MpAtual; $n = if ($r) { @($r.Mapas).Count } else { 0 }; $est = $p.ActualWidth -gt 0 -and $p.ActualWidth -lt 780; $o = { param($v, $u) if ($null -eq $v) { [string][char]0x2014 } else { "$v$u" } }
    # preparar
    $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Teste de mapas' 17 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT 'Mede 3 mapas de 5 minutos, com um relatório por minuto. Só números: não grava vídeo.' 13 '#9A9AA5'))
    $pm = [bool](Find-PresentMon); $aberta = $r -and -not $script:MpVer -and $n -lt $script:MpQtd -and -not $r.Fim; $px = if ($aberta) { $n + 1 } else { 1 }
    $t = switch ($m.Fase) { 'medindo' { "Medindo $($m.Nome): 0:00 de 5:00" } 'calculando' { 'Fazendo o relatório do mapa...' } 'pronto' { "Pronto para o mapa $px de $($script:MpQtd). No jogo, aperte Ctrl + Alt + M quando a partida começar." } default { if ($pm) { if ($aberta -and $n) { "Rodada em andamento: $n de $($script:MpQtd) mapas medidos." } else { 'Clique em Preparar, entre no jogo e use o atalho em cada mapa.' } } else { 'Falta o PresentMon, o medidor de FPS grátis da Intel. O ROdin baixa e confere.' } } }
    $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,14,0'; $s.VerticalAlignment = 'Center'; $x = New-CjT $t 15 $(if ($m.Fase -in 'medindo', 'pronto') { '#3DDC84' } else { '#FFFFFF' }) 'SemiBold'; if ($m.Fase -eq 'medindo') { $script:MpRel = $x }; [void]$s.Children.Add($x)
    [void]$s.Children.Add((New-CjT $(if ($m.Fase -eq 'medindo') { 'Dois bipes avisam que acabou. Para encerrar antes, aperte o atalho de novo.' } else { 'Um bipe: começou. Dois bipes: acabou. Três bipes graves: não começou.' }) 12.5 '#9A9AA5')); if ($m.Msg) { [void]$s.Children.Add((New-CjT $m.Msg 13 '#F5B83D')) }
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $bs.VerticalAlignment = 'Center'
    if ($m.Fase -eq 'medindo') { [void]$bs.Children.Add((New-CjBtn 'Encerrar mapa' 'Ghost' $null { Stop-MpMapa })) } elseif ($m.Fase -eq 'pronto') { [void]$bs.Children.Add((New-CjBtn 'Sair do teste' 'Ghost' $null { Stop-MpPreparo })) } elseif ($m.Fase -eq 'nada') { [void]$bs.Children.Add((New-CjBtn $(if (-not $pm) { 'Baixar PresentMon' } elseif ($aberta -and $n) { 'Continuar teste' } else { 'Preparar teste' }) '' $null { Start-MpPreparo })) }
    $d = New-CjLado $s $bs; $d.Margin = '0,12,0,0'; [void]$c.S.Children.Add($d); [void]$p.Children.Add($c.B)
    if (-not $r) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Como tirar proveito' 16 '#FFFFFF' 'SemiBold')); foreach ($q in 'Escolha um mapa pequeno, um médio e um grande, no mesmo modo de jogo.', 'Não mude a configuração entre os 3 mapas.', 'Depois da análise, mude um ou dois ajustes e repita os mesmos mapas: o ROdin compara antes e depois.') { $x = New-CjT "• $q" 13.5 '#C8C8D0'; $x.Margin = '0,5,0,0'; [void]$c.S.Children.Add($x) }; [void]$p.Children.Add($c.B); return }
    # rodadas guardadas
    if ($l.Count -gt 1) { $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,0,0,8'; foreach ($q in @($l | Select-Object -Last 6)) { $b = New-CjBtn "$($q.Jogo) · $(([datetime]::ParseExact($q.Quando, 'yyyy-MM-dd HH:mm', $null)).ToString('dd/MM HH:mm'))" $(if ($q.Id -eq $r.Id) { '' } else { 'Ghost' }) $q.Id { param($o) $script:MpVer = [string]$o.Tag; Show-Mapas }; $b.Margin = '0,0,6,4'; $b.MinHeight = 32; $b.Padding = '12,4'; $b.FontSize = 13; [void]$w.Children.Add($b) }; [void]$p.Children.Add($w) }
    # comparação com a rodada anterior do mesmo jogo
    $ix = $l.IndexOf($r); $an = $null; for ($i = $ix - 1; $i -ge 0; $i--) { if ($l[$i].Proc -eq $r.Proc -and @($l[$i].Mapas).Count) { $an = $l[$i]; break } }; $itr = @(Get-MpItRod $r)
    if ($an) {
        $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Antes e depois' 17 '#FFFFFF' 'SemiBold')); $df = @(Get-MpDifCfg $an.Cfg $r.Cfg); $nm = { param($k) $i = @($itr | Where-Object { $_.K -eq $k })[0]; if ($i) { "$($i.N): $(Get-CgNome $i "$($an.Cfg[$k])") para $(Get-CgNome $i "$($r.Cfg[$k])")" } else { $k } }
        [void]$c.S.Children.Add((New-CjT $(if ($df.Count) { "Mudou: $((@($df | Select-Object -First 6 | ForEach-Object { & $nm $_ }) -join '; '))$(if ($df.Count -gt 6) { " e mais $($df.Count - 6)" })." } elseif ($r.Cfg.Count) { 'A configuração do jogo é a mesma nas duas rodadas.' } else { 'O ROdin não lê as opções deste jogo, então não sabe o que mudou.' }) 13 '#9A9AA5'))
        $cp = @(Get-MpComparar $an $r); if ($cp.Count) { [void]$c.S.Children.Add((New-MpTab @('Mapa', 'Antes', 'Agora', '1% mais baixos', 'Resultado') @(foreach ($q in $cp) { $e = New-CjSelo $q.T $q.St; $e.HorizontalAlignment = 'Left'; , @($q.Nome, "$($q.A.Fps) FPS", (New-CjT "$($q.D.Fps) FPS" 13.5 '#FFFFFF' 'SemiBold'), "$($q.A.Low) $([char]0x2192) $($q.D.Low)", $e) }) @(1.3, 1, 1, 1, 1.2))); $x = New-CjT 'Menos de 5% de diferença conta como quase igual: uma partida nunca repete a outra.' 12.5 '#9A9AA5' } else { $x = New-CjT 'Dê o mesmo nome aos mapas repetidos, aqui embaixo, para comparar.' 13 '#F5B83D' }; $x.Margin = '0,8,0,0'; [void]$c.S.Children.Add($x); [void]$p.Children.Add($c.B) }
    # análise geral
    if ($n) { $a = Get-MpAnalise $r.Mapas $itr (Get-MpCap $r.Cfg) ([int]$script:Cfg.MetaFps); $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT $(if ($n -lt $script:MpQtd -and -not $r.Fim) { "Até agora, $n de $($script:MpQtd) mapas" } else { "Análise geral, $($r.Jogo)" }) 12.5 '#9A9AA5')); [void]$c.S.Children.Add((New-CjT $a.T 18 '#FFFFFF' 'SemiBold')); [void]$c.S.Children.Add((New-CjT $a.D 13.5 '#C8C8D0'))
        if (@($r.Mudou).Count) { $x = New-CjT "Atenção: a configuração mudou entre os mapas desta rodada ($((@($r.Mudou | ForEach-Object { $k = $_; $i = @($itr | Where-Object { $_.K -eq $k })[0]; if ($i) { $i.N } else { $k } }) -join ', '))). Os mapas não se comparam bem." 13 '#F5B83D'; $x.Margin = '0,6,0,0'; [void]$c.S.Children.Add($x) }
        [void]$c.S.Children.Add((New-MpTab @('Mapa', 'FPS médio', '1% mais baixos', 'Travadas', 'Temp. máx.', 'Limite principal') @(foreach ($q in $r.Mapas) { $e = Get-MpResumo $q.Min; , @($(if ($q.Nome) { $q.Nome } else { "Mapa $($q.N)" }), (New-CjT "$($e.Fps)" 13.5 '#FFFFFF' 'SemiBold'), $e.Low, $e.Trav, (& $o $e.TG ' °C'), (New-MpLim $e.Lim)) }) @(1.3, 1, 1, 0.8, 0.9, 1.4)))
        foreach ($q in $a.Not) { $x = New-CjT "• $q" 13 '#C8C8D0'; $x.Margin = '0,6,0,0'; [void]$c.S.Children.Add($x) }
        if ($a.Sug.Count) { $x = New-CjT 'O que testar, na ordem do que costuma pesar mais' 14 '#FFFFFF' 'SemiBold'; $x.Margin = '0,14,0,0'; [void]$c.S.Children.Add($x); $k = 0
            foreach ($q in $a.Sug) { $i = @($itr | Where-Object { $_.K -eq $q.K })[0]; $e = New-Object Windows.Controls.StackPanel; $e.VerticalAlignment = 'Center'; [void]$e.Children.Add((New-CjT "$($q.N): $(Get-CgNome $i $q.De) para $(Get-CgNome $i $q.Para)" 14)); $b = New-CjBtn $(if ($k) { 'Testar este' } else { 'Testar primeiro' }) $(if ($k) { 'Ghost' } else { '' }) $q { param($o) Open-MpConfig $o.Tag }; $b.MinHeight = 30; $b.Padding = '12,3'; $b.FontSize = 13; $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,8,0,8'; $z.Margin = $(if ($k) { '0' } else { '0,8,0,0' }); $z.Child = New-CjLado $e $b; [void]$c.S.Children.Add($z); $k++ }
            [void]$c.S.Children.Add((New-CjT 'O botão abre a configuração do jogo com a opção já marcada. Nada muda até você clicar em Aplicar, com o jogo fechado.' 12.5 '#9A9AA5')) }
        $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,14,0,0'; foreach ($q in @(@('Salvar relatório', { [void](Save-MpRelatorio) }), @('Apagar rodada', { $r = Get-MpAtual; if (Confirm 'Apagar esta rodada de testes?' 'Teste de mapas' 'Apagar') { (Get-MpRodadas).Remove($r); $script:MpVer = ''; Save-MpRodadas; Show-Mapas } }))) { $b = New-CjBtn $q[0] 'Ghost' $null $q[1]; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b) }
        if ($aberta -and $m.Fase -notin 'medindo', 'calculando') { $b = New-CjBtn "Encerrar com $n mapa$(if ($n -gt 1) { 's' })" 'Ghost' $null { (Get-MpAtual).Fim = $true; Save-MpRodadas; Show-Mapas }; [void]$w.Children.Add($b) }; [void]$c.S.Children.Add($w); [void]$p.Children.Add($c.B) }
    # cada mapa, minuto a minuto
    $us = @($l | ForEach-Object { $_.Mapas } | ForEach-Object { "$($_.Nome)".Trim() } | Where-Object { $_ } | Select-Object -Unique)
    foreach ($q in $r.Mapas) {
        $c = New-CjCartao; $ch = "$($r.Id)|$($q.N)"; $ab = $script:MpAbre -eq $ch; $e = Get-MpResumo $q.Min; $s = New-Object Windows.Controls.WrapPanel; $x = New-CjT "Mapa $($q.N)" 16 '#FFFFFF' 'SemiBold'; $x.VerticalAlignment = 'Center'; $x.Margin = '0,0,12,0'; [void]$s.Children.Add($x)
        $g = New-Object Windows.Controls.Grid; $g.Width = 210; $tb = New-Object Windows.Controls.TextBox; $tb.Text = "$($q.Nome)"; $tb.Padding = '10,5'; $tb.FontSize = 13; $tb.Tag = $q; $dc = New-CjT 'Nome do mapa' 13 '#7F8CA8'; $dc.Margin = '13,0,0,0'; $dc.VerticalAlignment = 'Center'; $dc.IsHitTestVisible = $false; if ($q.Nome) { $dc.Visibility = 'Collapsed' }; [void]$g.Children.Add($tb); [void]$g.Children.Add($dc)
        $tb.Add_TextChanged({ param($o) $o.Parent.Children[1].Visibility = if ($o.Text) { 'Collapsed' } else { 'Visible' } }); $tb.Add_LostFocus({ param($o) if ("$($o.Tag.Nome)" -ne $o.Text.Trim()) { $o.Tag.Nome = $o.Text.Trim(); Save-MpRodadas; [void]$win.Dispatcher.BeginInvoke([Action] { Show-Mapas }) } }); $tb.Add_KeyDown({ param($o, $k) if ($k.Key -eq 'Return') { [void][Windows.Input.Keyboard]::ClearFocus(); if ("$($o.Tag.Nome)" -ne $o.Text.Trim()) { $o.Tag.Nome = $o.Text.Trim(); Save-MpRodadas; [void]$win.Dispatcher.BeginInvoke([Action] { Show-Mapas }) } } }); [void]$s.Children.Add($g)
        if (-not $q.Nome) { foreach ($u in @($us | Where-Object { $z = $_; -not @($r.Mapas | Where-Object { (Get-MpNome "$($_.Nome)") -eq (Get-MpNome $z) }).Count } | Select-Object -First 4)) { $b = New-CjBtn $u 'Ghost' @($q, $u) { param($o) $o.Tag[0].Nome = $o.Tag[1]; Save-MpRodadas; Show-Mapas }; $b.MinHeight = 28; $b.Padding = '10,2'; $b.FontSize = 12.5; $b.Margin = '8,0,0,0'; $b.VerticalAlignment = 'Center'; [void]$s.Children.Add($b) } }
        $d = New-Object Windows.Controls.StackPanel; $d.Orientation = 'Horizontal'; $x = New-CjSelo $(if ($q.Ok) { '5 min completos' } else { "incompleto, $([int][math]::Floor($q.Seg / 60)):$('{0:00}' -f ($q.Seg % 60))" }) $(if ($q.Ok) { 'ok' } else { 'aviso' }); $x.VerticalAlignment = 'Center'; $x.Margin = '0,0,10,0'; [void]$d.Children.Add($x); $b = New-CjBtn $(if ($ab) { 'Fechar minutos' } else { 'Ver minutos' }) 'Ghost' $ch { param($o) $script:MpAbre = if ($script:MpAbre -eq $o.Tag) { '' } else { [string]$o.Tag }; Show-Mapas }; $b.MinHeight = 30; $b.Padding = '12,3'; $b.FontSize = 13; [void]$d.Children.Add($b); [void]$c.S.Children.Add((New-CjLado $s $d))
        $x = New-CjT "$($e.Fps) FPS de média, 1% mais baixos em $($e.Low), $(if ($e.Trav -eq 1) { '1 travada' } elseif ($e.Trav) { "$($e.Trav) travadas" } else { 'nenhuma travada' }). $((Get-MpFrase $q.Min).Substring(0, 1).ToUpper())$((Get-MpFrase $q.Min).Substring(1))" 13 '#C8C8D0'; $x.Margin = '0,8,0,0'; [void]$c.S.Children.Add($x)
        if ($ab) { $cb = @('Min.', 'FPS', '1%', 'Travadas', 'Placa', 'Process.', 'Temp.', 'Ping', 'O que limitou'); $lg = @(0.6, 0.8, 0.8, 0.9, 0.8, 0.9, 0.9, 0.9, 1.9); $li = @(foreach ($k in $q.Min) { , @($k.N, (New-CjT "$($k.Fps)" 13.5 '#FFFFFF' 'SemiBold'), $k.Low, $k.Trav, (& $o $k.Gpu '%'), (& $o $k.Cpu '%'), (& $o $k.TG ' °C'), (& $o $k.Ping ' ms'), (New-MpLim $k.Lim)) })
            if ($est) { $cb = @($cb[0, 1, 2, 3, 4, 5, 8]); $lg = @($lg[0, 1, 2, 3, 4, 5, 8]); $li = @(foreach ($y in $li) { , @($y[0, 1, 2, 3, 4, 5, 8]) }) }; [void]$c.S.Children.Add((New-MpTab $cb $li $lg)) }
        [void]$p.Children.Add($c.B)
    }
}
$spMapas.Add_SizeChanged({ param($o, $e) if (($e.PreviousSize.Width -lt 780) -ne ($e.NewSize.Width -lt 780) -and $script:Mp.Fase -ne 'medindo') { [void]$win.Dispatcher.BeginInvoke([Action] { Show-Mapas }) } })

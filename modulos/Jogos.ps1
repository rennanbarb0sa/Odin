# ROdin - Central de jogos (fase 1): cartões com capa e, em cada jogo, Resumo, Windows, placa de vídeo e Jogo.
# Carregado pelo Odin.ps1 depois da janela pronta. A procura de jogos, os perfis e a detecção continuam no Odin.ps1.

# >>> central-jogos
# Guardam o que já existia no mesmo valor do Registro (ex.: "executar como administrador"), em vez de gravar por cima
function Edit-GpuPref([string]$Atual, [bool]$Ligar) {
    $t = @($Atual -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^GpuPreference=' }); if ($Ligar) { $t = @('GpuPreference=2') + $t }
    if ($t.Count) { ($t -join ';') + ';' } else { '' }
}
function Edit-FsoLayer([string]$Atual, [bool]$Ligar) {
    $t = @($Atual -split '\s+' | Where-Object { $_ -and $_ -ne '~' -and $_ -ne 'DISABLEDXMAXIMIZEDWINDOWEDMODE' }); if ($Ligar) { $t += 'DISABLEDXMAXIMIZEDWINDOWEDMODE' }
    if ($t.Count) { '~ ' + ($t -join ' ') } else { '' }
}
# Monta as linhas "hoje → recomendado". $E = estado lido do PC; não lê nem muda nada sozinha.
function Get-CjLinhas($E) {
    $l = New-Object Collections.ArrayList; $semExe = -not $E.Exe; $on = { param($v) if ($v) { 'Ligado' } else { 'Desligado' } }
    function Lin($k, $tipo, $nome, $desc, $hoje, $rec, $muda, $ef, $cor, $lig, $trava = $false) { [void]$l.Add(@{ K = $k; Tipo = $tipo; Nome = $nome; Desc = $desc; Hoje = $hoje; Rec = $rec; Muda = [bool]$muda -and -not $trava; Efeito = $ef; Cor = $cor; Ligado = [bool]$lig; Trava = [bool]$trava }) }
    Lin 'Partida' 'perfil' 'Modo Partida automático' 'Liga sozinho com o jogo: fecha o que você escolheu, cuida da energia e desfaz tudo ao sair.' (& $on $E.Partida) 'Ligado' (-not $E.Partida) $(if ($E.Partida) { 'certo' } else { 'PC mais livre' }) $(if ($E.Partida) { 'ok' } else { 'info' }) $E.Partida
    if ($E.NGpu -gt 1) { Lin 'Gpu' 'perfil' 'Usar a placa de vídeo dedicada' "Garante a $($E.Gpu), nunca o vídeo integrado." $(if ($E.GpuOn) { 'Dedicada' } else { 'Automático' }) 'Dedicada' (-not $E.GpuOn) $(if ($E.GpuOn) { 'certo' } else { 'evita usar a placa fraca' }) $(if ($E.GpuOn) { 'ok' } else { 'info' }) $E.GpuOn $semExe }
    else { Lin 'Gpu' 'perfil' 'Usar a placa de vídeo dedicada' 'Este PC só tem uma placa de vídeo, então não muda nada.' $(if ($E.GpuOn) { 'Dedicada' } else { 'Automático' }) 'Tanto faz' $false 'sem efeito aqui' 'neutro' $E.GpuOn $semExe }
    Lin 'Prio' 'perfil' 'Prioridade alta de CPU' 'Pode ajudar se houver muita coisa aberta junto com o jogo.' (& $on $E.Prio) 'Opcional' $false 'depende do PC' 'neutro' $E.Prio $semExe
    Lin 'Fso' 'perfil' 'Otimizações de tela cheia do Windows' 'Em alguns jogos desligar melhora, em outros piora. Vale testar.' $(if ($E.Fso) { 'Desligadas' } else { 'Ligadas' }) 'Testar' $false 'testar' 'aviso' $E.Fso $semExe
    Lin 'gamedvr' 'tweak' 'Captura de jogos do Windows (Game DVR)' 'Serve para gravar clipes pela Xbox Game Bar. Se você não usa, desligar tira um peso pequeno.' $(if ($E.Dvr) { 'Desligada' } else { 'Ligada' }) 'Desligada' (-not $E.Dvr) $(if ($E.Dvr) { 'certo' } else { 'menos peso' }) $(if ($E.Dvr) { 'ok' } else { 'info' }) $E.Dvr
    Lin 'gamemode' 'tweak' 'Modo de Jogo do Windows' 'Dá preferência ao jogo aberto e segura o Windows Update durante a partida.' (& $on $E.Modo) 'Ligado' (-not $E.Modo) $(if ($E.Modo) { 'certo' } else { 'mais estável' }) $(if ($E.Modo) { 'ok' } else { 'info' }) $E.Modo
    $h = switch ("$($E.Hags)") { '2' { 'Ligado' } '1' { 'Desligado' } default { 'Padrão do Windows' } }; $hOk = "$($E.Hags)" -eq '2'
    if ($E.HagsRec) { Lin 'hags' 'tweak' 'Agendamento de GPU (HAGS)' "$(if ($E.HagsFg) { 'Necessário para o Frame Generation do DLSS.' } else { 'Pode reduzir um pouco o atraso.' }) Vale depois de reiniciar o PC." $h 'Ligado' (-not $hOk) $(if ($hOk) { 'certo' } else { 'pede reinício' }) $(if ($hOk) { 'ok' } else { 'aviso' }) $hOk }
    else { Lin 'hags' 'tweak' 'Agendamento de GPU (HAGS)' 'Ajuda em algumas placas e atrapalha em outras. Vale depois de reiniciar o PC.' $h 'Opcional' $false 'depende da placa' 'neutro' $hOk }
    , $l
}
# Minutos e número de partidas de um jogo no mês de $Agora. $P = lista de @{ Id; Ini; Min }
function Get-CjMes($P, [string]$Id, [datetime]$Agora) {
    $m = 0.0; $n = 0; $ult = $null
    foreach ($x in @($P)) { if (-not $x -or "$($x.Id)" -ne $Id) { continue }; $d = [datetime]::MinValue; if (-not [datetime]::TryParse("$($x.Ini)", [ref]$d)) { continue }
        if (-not $ult -or $d -gt $ult) { $ult = $d }; if ($d.Year -eq $Agora.Year -and $d.Month -eq $Agora.Month) { $m += [double]$x.Min; $n++ } }
    @{ Min = $m; N = $n; Ult = $ult }
}
function Format-CjMin([double]$m) { if ($m -ge 60) { $h = [math]::Floor($m / 60); $r = [int]($m - 60 * $h); if ($h -ge 10 -or -not $r) { "$h h" } else { "$h h $r min" } } else { "$([int]$m) min" } }
function Format-CjDia($d) { if (-not $d) { return '' }; $d = [datetime]$d; switch (((Get-Date).Date - $d.Date).Days) { 0 { 'hoje' } 1 { 'ontem' } default { 'em ' + $d.ToString($(if ($d.Year -eq (Get-Date).Year) { 'dd/MM' } else { 'dd/MM/yyyy' })) } } }
function Get-NvVersao([string]$V) { $n = $V -replace '\D', ''; if ($n.Length -lt 5) { return '' }; $n = $n.Substring($n.Length - 5); "$([int]$n.Substring(0, 3)).$($n.Substring(3))" }
# ---- NVIDIA: traduz os números do driver. Valor que não conheço aparece como "não reconhecido", nunca é adivinhado.
$script:NvAjustes = @(
    @{ I = 0x1057EB71L; G = 'Desempenho'; N = 'Energia da placa'; D = 'Se a placa pode baixar a velocidade para economizar.'; P = 5L; T = @{ 0L = 'Adaptável'; 1L = 'Preferir desempenho máximo'; 2L = 'O driver decide'; 3L = 'Desempenho constante'; 4L = 'Economia máxima'; 5L = 'Normal' } }
    @{ I = 0x10835002L; G = 'Desempenho'; N = 'Limite de FPS'; D = 'Teto de quadros feito pelo driver.'; P = 0L; T = @{ 0L = 'Desligado' } }
    @{ I = 0x00CE2691L; G = 'Desempenho'; N = 'Qualidade das texturas'; D = 'Troca um pouco de nitidez por desempenho.'; P = 0L; T = @{ 4294967286L = 'Alta qualidade'; 0L = 'Qualidade'; 10L = 'Desempenho'; 20L = 'Alto desempenho' } }
    @{ I = 0x20C1221EL; G = 'Desempenho'; N = 'Otimização de threads'; D = 'Deixa o driver usar mais núcleos do processador.'; P = 0L; T = @{ 0L = 'Automático'; 1L = 'Ligada'; 2L = 'Desligada' } }
    @{ I = 0x00A879CFL; G = 'Atraso e imagem'; N = 'V-Sync'; D = 'Evita a imagem cortada, mas pode aumentar o atraso.'; P = 0x60925292L; T = @{ 0x60925292L = 'O jogo decide'; 0x08416747L = 'Desligado'; 0x47814940L = 'Ligado'; 0x32610244L = 'Ligado, 1/2 da taxa'; 0x71271021L = 'Ligado, 1/3 da taxa'; 0x13245256L = 'Ligado, 1/4 da taxa'; 0x18888888L = 'Rápido' } }
    @{ I = 0x007BA09EL; G = 'Atraso e imagem'; N = 'Baixa latência do driver'; D = 'Se o jogo tem Reflex ligado, o Reflex é quem manda.'; P = 0L; T = @{ 0L = 'O jogo decide'; 1L = 'Ligada ou Ultra' } }
    @{ I = 0x10A879CFL; G = 'Atraso e imagem'; N = 'G-SYNC / FreeSync'; D = 'Se este jogo pode usar a taxa variável do monitor.'; P = 0L; T = @{ 0L = 'Permitido'; 1L = 'Desligado'; 2L = 'Não permitido'; 3L = 'Trocado por ULMB'; 4L = 'Taxa fixa' } }
    @{ I = 0x10E41E01L; G = 'Atraso e imagem'; N = 'DLSS trocado pelo driver'; D = 'Se o driver usa outra versão do DLSS no lugar da que veio no jogo.'; P = 0L; T = @{ 0L = 'Não'; 1L = 'Sim' } }
)
function Get-NvLinhas($V, [bool]$Conhecido) {
    $m = @{}; foreach ($x in @($V)) { $p = "$x" -split ';'; if ($p.Count -eq 5) { $m[[long]$p[0]] = @{ A = [int]$p[1]; V = [long]$p[2]; L = [int]$p[3]; Pre = $p[4] -eq '1' } } }
    $modelo = $m[0x10E41DF3L]
    foreach ($a in $script:NvAjustes) {
        $x = $m[$a.I]; $r = @{ Id = $a.I; G = $a.G; Nome = $a.N; Desc = $a.D; Bruto = $null }
        if (-not $x -or $x.A -lt 0) { $r.Hoje = 'Não consegui ler'; $r.De = 'sem resposta'; $r.Cor = 'neutro'; $r; continue }
        if ($a.I -eq 0x10E41E01L -and $modelo -and $modelo.A -eq 1 -and $modelo.V -ne 0) {
            $n = if ($modelo.V -eq 0xffffffL) { 'modelo mais novo' } elseif ($modelo.V -ge 1 -and $modelo.V -le 15) { "modelo $([char](64 + $modelo.V))" } else { 'modelo não reconhecido (0x{0:X})' -f $modelo.V }
            if ($x.A -eq 0 -or $x.V -eq 0) { $x = $modelo; $r.Hoje = "Só o $n" } else { $r.Hoje = "Sim, $n" } }
        $val = if ($x.A -eq 0) { $a.P } else { $x.V }; $r.Bruto = $val
        if (-not $r.Hoje) { $r.Hoje = if ($a.T.ContainsKey($val)) { $a.T[$val] } elseif ($a.I -eq 0x10835002L -and $val -gt 0 -and $val -le 1023) { "$val FPS" } elseif ($a.I -eq 0x007BA09EL -and $val -le 8) { "$val quadros na fila" } else { 'Não reconhecido (0x{0:X})' -f $val } }
        $o = if ($x.A -eq 0 -or $x.L -eq 3) { @('padrão da NVIDIA', 'neutro') } elseif ($x.L -eq 0 -and $Conhecido) { if ($x.Pre) { @('NVIDIA, para este jogo', 'neutro') } else { @('só deste jogo', 'info') } } elseif ($x.Pre) { @('padrão da NVIDIA', 'neutro') } else { @('ajuste geral do PC', 'aviso') }
        $r.De = $o[0]; $r.Cor = $o[1]; $r.Ed = $Conhecido -and $script:NvMuda.ContainsKey([long]$a.I); $r.Hj = if ($x.A -eq 1 -and $x.L -eq 0 -and -not $x.Pre) { "$($x.V)" } else { 'g' }; $r.Antes = "$($x.A);$($x.V);$($x.L);$([int]$x.Pre)"; $r
    }
}
# O que dá para mudar por jogo. 'g' = sem ajuste próprio (segue o geral do PC ou o que a NVIDIA traz para o jogo)
$script:NvMuda = @{ 0x1057EB71L = @('5', '1'); 0x10835002L = @('0', '60', '120', '144', '240'); 0x00CE2691L = @('4294967286', '0', '10', '20'); 0x20C1221EL = @('0', '1', '2'); 0x00A879CFL = @('1620202130', '138504007', '1199655232', '411601032') }
$script:NvPre = @{ D = @{ 0x1057EB71L = '1'; 0x00CE2691L = '20' }; E = @{ 0x1057EB71L = 'g'; 0x00CE2691L = '0' }; Q = @{ 0x1057EB71L = 'g'; 0x00CE2691L = '4294967286' } }
function Get-NvNomeVal([long]$I, [string]$V, $L) {
    if ($V -eq 'g') { if ($L -and $L.De -eq 'NVIDIA, para este jogo') { return 'Padrão deste jogo' } else { return 'Seguir o geral' } }
    $a = @($script:NvAjustes | Where-Object { $_.I -eq $I })[0]; if ($a.T.ContainsKey([long]$V)) { $a.T[[long]$V] } elseif ($I -eq 0x10835002L) { "$V FPS" } else { 'Não reconhecido (0x{0:X})' -f [long]$V }
}
# escolhas da lista: seguir o geral, as conhecidas e o valor de hoje, se for outro. $Hz = taxa do monitor (3 abaixo dela é o limite certo com G-SYNC)
function Get-NvEscolhas($L, [int]$Hz) {
    $v = @($script:NvMuda[[long]$L.Id]); if ([long]$L.Id -eq 0x10835002L) { if ($Hz -ge 100) { $v += "$($Hz - 3)" }; if ($L.Hj -ne 'g') { $v += $L.Hj }; $v = @($v | Select-Object -Unique | Sort-Object { [int]$_ }) } elseif ($L.Hj -ne 'g' -and $v -notcontains $L.Hj) { $v += $L.Hj }
    @(, @((Get-NvNomeVal $L.Id 'g' $L), 'g')) + @($v | ForEach-Object { , @(((Get-NvNomeVal $L.Id $_ $L) -replace '^Preferir desempenho', 'Desempenho'), $_) })
}
# predefinição: não cria ajuste próprio quando o jogo já está com aquele valor
function Get-NvPreNovo($Linhas, [string]$P) { $n = @{}; foreach ($l in $Linhas) { if (-not $l.Ed) { continue }; $q = if ($P) { $script:NvPre[$P][[long]$l.Id] }; $n["$($l.Id)"] = if ($null -eq $q -or ($q -ne 'g' -and "$($l.Bruto)" -eq $q)) { $l.Hj } else { $q } }; $n }
function Get-NvMud($Linhas, $Novo) { @($Linhas | Where-Object { $_.Ed -and "$($Novo["$($_.Id)"])" -ne $_.Hj }) }
function Get-NvTexto([string]$Jogo, [string]$Exe, [string]$Gpu, [string]$Drv, $R) {
    $l = @("ROdin - ajustes da NVIDIA", "Jogo: $Jogo ($Exe)", "Placa: $Gpu · driver $Drv", "Perfil: $(if ($R.Conhecido) { $R.Perfil } else { 'o jogo não tem perfil; valem os ajustes gerais' })", '')
    foreach ($x in @(Get-NvLinhas $R.V $R.Conhecido)) { $l += "$($x.Nome): $($x.Hoje) [$($x.De)]$(if ($null -ne $x.Bruto) { ' 0x{0:X}' -f $x.Bruto })" }
    $l -join "`r`n"
}
# Largura de coluna em número, nunca em texto: em português "1.15" vira 115. Positivo = proporção, negativo = pontos fixos.
function Get-CjLargura([double]$v) { if ($v -lt 0) { New-Object Windows.GridLength (-$v) } else { New-Object Windows.GridLength $v, ([Windows.GridUnitType]::Star) } }
# Qual .exe deve valer: '' = deixar como está. O que a pessoa escolheu à mão nunca é trocado.
function Get-CjExeNovo($Perfil, $Jogo) {
    if (-not $Perfil -or $Perfil.ExeManual -or "$($Perfil.Fonte)" -eq 'Manual' -or -not $Perfil.Exe -or -not $Jogo -or -not $Jogo.Exe) { return '' }
    if ("$($Perfil.Exe)" -eq "$($Jogo.Exe)") { return '' }
    if ($Jogo.ExeCerto) { "$($Jogo.Exe)" } else { '' }
}
# >>> central-jogos-fim

# ---------------------------------------------------------------- .exe certo de cada jogo (1.2.32)
# Passa os ajustes ligados para o .exe certo (desliga no antigo, liga no novo) sem marcar como escolha manual
function Move-CjExe($j, [string]$novo) {
    $p = $script:Perfis[$j.Id]; $m = [bool]$p.ExeManual; $ant = Split-Path "$($p.Exe)" -Leaf
    Set-PerfilOpcao $j 'Exe' $novo; $p = $script:Perfis[$j.Id]; if ($p) { $p.ExeManual = $m; Save-Perfis }
    $ant
}
function Repair-ExeJogos {
    foreach ($j in @($script:Jogos)) {
        $p = $script:Perfis[$j.Id]; $novo = Get-CjExeNovo $p $j; if (-not $novo -or -not (Test-Path -LiteralPath $novo)) { continue }
        $on = @(foreach ($o in @(@('Gpu', 'placa dedicada'), @('Prio', 'prioridade alta'), @('Fso', 'tela cheia'))) { if ($p[$o[0]]) { $o[1] } })
        $ant = Move-CjExe $j $novo; $leaf = Split-Path $novo -Leaf; Log "$($j.Nome): o .exe certo é $leaf (estava $ant)."
        if ($on.Count) { [void](Add-Aviso "$($j.Nome): ajustes no jogo certo" "Estavam no $ant. Agora valem no ${leaf}: $($on -join ', ')." 'pOtimizar' 'Ver') }
    }
}
# O jogo abriu por outro .exe: se o ROdin não tinha certeza, aprende; se tinha, só avisa (uma vez por .exe)
$script:CjExeAvisado = @{}
function Test-ExeAberto($j, $p, [string]$aberto) {
    if (-not $p -or -not $p.Exe -or $p.Exe -eq $aberto) { return }
    if (-not $p.ExeManual -and -not $j.ExeCerto -and @($j.Exes).Count -lt 2) { $ant = Move-CjExe $j $aberto; Log "$($j.Nome): aprendi que o jogo é o $(Split-Path $aberto -Leaf) (estava $ant)."; return }
    if ($script:CjExeAvisado["$($j.Id)|$aberto"] -or -not ($p.Gpu -or $p.Prio -or $p.Fso)) { return }; $script:CjExeAvisado["$($j.Id)|$aberto"] = 1
    [void](Add-Aviso "$($j.Nome): ajustes em outro .exe" "Você abriu o $(Split-Path $aberto -Leaf), mas os ajustes valem para o $(Split-Path $p.Exe -Leaf). Dá para trocar na aba Windows do jogo." 'pOtimizar' 'Ver')
}
function New-CjEscolheExe($j) {
    $op = @(@($j.Exes) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }); if ($op.Count -lt 2) { return $null }
    $at = "$(Get-PerfilExe $j)"; $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Esta pasta tem mais de um jogo' 16 '#FFFFFF' 'SemiBold')); $t = New-CjT 'Os ajustes valem para o que estiver marcado. Se você trocar, eles passam para o outro.' 13 '#9A9AA5'; $t.Margin = '0,2,0,6'; [void]$c.S.Children.Add($t)
    foreach ($x in $op) {
        $rb = New-Object Windows.Controls.RadioButton; $rb.GroupName = 'CjExe'; $rb.IsChecked = $x -eq $at; $rb.Tag = $x; $rb.Foreground = Brush '#FFFFFF'; $rb.Margin = '0,5,0,5'; $rb.VerticalContentAlignment = 'Center'; $rb.Cursor = 'Hand'; $er = $win.TryFindResource([Windows.Controls.RadioButton]); if ($er) { $rb.Style = $er }
        $rel = "$(Split-Path $x)".Substring([math]::Min("$(Split-Path $x)".Length, "$($j.Dir)".Length)).Trim('\'); $s = New-Object Windows.Controls.StackPanel; $s.Orientation = 'Horizontal'; $s.Margin = '6,0,0,0'
        [void]$s.Children.Add((New-CjT (Split-Path $x -Leaf) 14 '#FFFFFF' 'SemiBold')); $q = New-CjT $(if ($rel) { "pasta $rel" } else { 'na pasta principal' }) 12.5 '#9A9AA5'; $q.Margin = '10,1,12,0'; [void]$s.Children.Add($q)
        if ($x -eq "$($j.Exe)" -and $j.ExeCerto) { [void]$s.Children.Add((New-CjSelo 'recomendado' 'ok')) }; $rb.Content = $s
        $rb.Add_Click({ param($s) if ("$($s.Tag)" -ne "$(Get-PerfilExe $script:JogoSel)") { Set-PerfilOpcao $script:JogoSel 'Exe' ([string]$s.Tag); Show-Jogo $script:JogoSel } }); [void]$c.S.Children.Add($rb) }
    $c.B
}
# ---------------------------------------------------------------- Histórico: tempo jogado (a partir da 1.2.29) e FPS já medido
$script:CjArq = Join-Path $DataDir 'partidas.json'; $script:CjPart = $null; $script:CjVista = 'lista'; $script:CjAba = 'Resumo'; $script:CjFonte = 'Todos'
function Get-CjPartidas {
    if ($null -eq $script:CjPart) { $script:CjPart = @(); try { if (Test-Path -LiteralPath $script:CjArq) { $o = Get-Content -LiteralPath $script:CjArq -Raw -Encoding UTF8 | ConvertFrom-Json; $script:CjPart = @($o.L | Where-Object { $_ }) } } catch { Log "Não li o histórico de partidas: $($_.Exception.Message)" } }
    , $script:CjPart
}
function Add-CjPartida([string]$Id, [datetime]$Ini, [double]$Min) {
    if ($Min -lt 1) { return }
    $script:CjPart = @(@(Get-CjPartidas | ForEach-Object { $_ }) + @([pscustomobject]@{ Id = $Id; Ini = $Ini.ToString('s'); Min = [math]::Round($Min, 1) }) | Select-Object -Last 1000)
    try { @{ L = $script:CjPart } | ConvertTo-Json -Depth 4 -Compress | Set-Content -LiteralPath $script:CjArq -Encoding UTF8 } catch { Log "Não salvei o histórico de partidas: $($_.Exception.Message)" }
}
function Get-CjFps($exe) {
    if (-not $exe) { return , @() }
    $fs = @(Get-ChildItem -LiteralPath $SessDir -Filter '*.fps.json' -EA SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 60)
    $ch = "$($fs.Count)|$(if ($fs.Count) { $fs[0].LastWriteTime.Ticks })"
    if ($script:CjFpsCh -ne $ch) { $script:CjFpsCh = $ch; $script:CjFpsL = @(foreach ($f in $fs) { try { $d = Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json; [pscustomobject]@{ J = "$($d.Jogo)" -replace '\.exe$', ''; Fps = [int]$d.Fps; Low = [int]$d.Low1; Quando = $f.LastWriteTime } } catch {} }) }
    $n = [IO.Path]::GetFileNameWithoutExtension([string]$exe); , @($script:CjFpsL | Where-Object { $_.J -eq $n })
}
# ---------------------------------------------------------------- Estado real do PC
function Get-CjEstado($j) {
    $p = $script:Perfis[$j.Id]; $exe = Get-PerfilExe $j; $e = @{ Exe = $exe; NGpu = $script:HW.NGpu; Gpu = ("$($script:HW.Gpu)" -replace 'NVIDIA GeForce |AMD Radeon |\(R\)', '').Trim(); Partida = [bool]($p -and $p.Partida) }
    $ler = { param($k, $n) $i = Get-Item -LiteralPath $k -EA SilentlyContinue; if ($i) { $i.GetValue($n) } }
    if ($exe) {
        $e.GpuOn = "$(& $ler 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $exe)" -match 'GpuPreference=2'
        $e.Fso = "$(& $ler 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers' $exe)" -match 'DISABLEDXMAXIMIZEDWINDOWEDMODE'
        $e.Prio = "$(& $ler "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$(Split-Path $exe -Leaf)\PerfOptions" 'CpuPriorityClass')" -eq '3'
    }
    if ($script:CjGlob) { foreach ($k in $script:CjGlob.Keys) { $e[$k] = $script:CjGlob[$k] }; return $e }
    $e.Dvr = Test-Tweak ($Tweaks | Where-Object { $_.Id -eq 'gamedvr' })
    $e.Modo = "$(& $ler 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled')" -ne '0'   # sem o valor, o Windows já deixa ligado
    $e.Hags = & $ler 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    $e.HagsRec = [bool](Get-TweakRec ($Tweaks | Where-Object { $_.Id -eq 'hags' })).Rec; $e.HagsFg = "$($script:HW.Gpu)" -match 'RTX\s*(40|50)\d\d'
    $e
}
function Get-CjAjustes($j) { Get-CjLinhas (Get-CjEstado $j) }
function Set-CjAjuste($j, $lin, [bool]$Ligar) {
    # $Ligar = deixar o ajuste do ROdin valendo (ex.: Game DVR desligado)
    if ($lin.Tipo -eq 'perfil') { Set-PerfilOpcao $j $lin.K $Ligar; return }
    $t = $Tweaks | Where-Object { $_.Id -eq $lin.K }
    if ($Ligar) {
        if ($script:Backup.ContainsKey($t.Id)) { try { foreach ($r in $t.Reg) { Set-Reg $r.P $r.N $r.V $r.T }; Log "Aplicado de novo: $($t.Nome)" } catch { Log "Erro em $($t.Nome): $($_.Exception.Message)" } } else { Apply-Tweak $t.Id }
        if ($PedeReinicio.ContainsKey($t.Id)) { $script:Cfg.ReinicioDesde = (Get-Date).ToString('o'); $script:Cfg.ReinicioItem = $PedeReinicio[$t.Id]; Save-Cfg }
    } else { Undo-Tweak $t.Id }
    Refresh-Tweaks
}
# ---------------------------------------------------------------- Peças da tela
function New-CjT([string]$t, [double]$tam = 14, [string]$cor = '#FFFFFF', [string]$peso = 'Normal') { $x = New-Object Windows.Controls.TextBlock; $x.Text = $t; $x.FontSize = $tam; $x.Foreground = Brush $cor; $x.FontWeight = $peso; $x.TextWrapping = 'Wrap'; $x }
function New-CjSelo([string]$t, [string]$tipo) {
    $c = switch ($tipo) { 'ok' { @('#1F3DDC84', '#593DDC84', '#3DDC84') } 'aviso' { @('#1FF5B83D', '#59F5B83D', '#F5B83D') } 'info' { @('#1F60B8FF', '#5960B8FF', '#7CC4FF') } default { @('#14FFFFFF', '#2EFFFFFF', '#B9B9C2') } }
    if ($script:Claro) { $c[2] = switch ($tipo) { 'ok' { '#15803D' } 'aviso' { '#92600A' } 'info' { '#1D5FA8' } default { '#4B5563' } } }
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 9; $b.Padding = '9,2'; $b.BorderThickness = 1; $b.Background = Brush $c[0]; $b.BorderBrush = Brush $c[1]; $b.VerticalAlignment = 'Center'; $b.HorizontalAlignment = 'Left'
    $x = New-CjT $t 12 '#FFFFFF'; $x.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString($c[2]); $x.TextWrapping = 'NoWrap'; $b.Child = $x; $b
}
function New-CjBtn([string]$t, [string]$estilo, $tag, [scriptblock]$acao) { $b = New-Object Windows.Controls.Button; $b.Content = $t; $b.Tag = $tag; $b.Margin = '0'; if ($estilo) { $b.Style = $win.FindResource($estilo) }; $b.Add_Click($acao); $b }
function New-CjCartao { $b = New-Object Windows.Controls.Border; $b.Style = $win.FindResource('Card'); $s = New-Object Windows.Controls.StackPanel; $b.Child = $s; @{ B = $b; S = $s } }
function New-CjLado($esq, $dir) { $d = New-Object Windows.Controls.DockPanel; [Windows.Controls.DockPanel]::SetDock($dir, 'Right'); [void]$d.Children.Add($dir); [void]$d.Children.Add($esq); $d }
$script:CjCores = @('#7A1F1F', '#1F4D2B', '#8A5A12', '#4B2392', '#125A78', '#6B2154', '#2B4A8A')
$script:CjCapas = @{}
function Get-CjFundo($j, [int]$larg) {
    $capa = if ($larg -gt 600 -and $j.CapaG) { $j.CapaG } else { $j.Capa }; $ch = "$capa|$larg"; if ($script:CjCapas[$ch]) { return @{ B = $script:CjCapas[$ch]; Img = $true } }
    if ($capa -and (Test-Path -LiteralPath $capa)) { try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.UriSource = [uri]$capa; $bi.DecodePixelWidth = $larg; $bi.CacheOption = 'OnLoad'; $bi.EndInit(); $ib = New-Object Windows.Media.ImageBrush($bi); $ib.Stretch = 'UniformToFill'; $ib.Freeze(); $script:CjCapas[$ch] = $ib; return @{ B = $ib; Img = $true } } catch {} }
    # sem capa: uma cor fixa para cada jogo
    $n = 0; foreach ($c in "$($j.Nome)".ToCharArray()) { $n = ($n * 31 + [int]$c) % 9973 }; $cor = [Windows.Media.ColorConverter]::ConvertFromString($script:CjCores[$n % $script:CjCores.Count])
    @{ B = (New-Object Windows.Media.LinearGradientBrush $cor, ([Windows.Media.ColorConverter]::ConvertFromString('#0C0F16')), 45); Img = $false }
}
function New-CjCapa($j, [double]$alt, [string]$cantos, [int]$larg, [double]$fonte) {
    $f = Get-CjFundo $j $larg; $b = New-Object Windows.Controls.Border; $b.Height = $alt; $b.CornerRadius = $cantos; $b.Background = $f.B
    $s = New-Object Windows.Controls.Border; $s.CornerRadius = $cantos; $s.Padding = '14,10'
    $s.Background = New-Object Windows.Media.LinearGradientBrush ([Windows.Media.ColorConverter]::ConvertFromString('#00000000')), ([Windows.Media.ColorConverter]::ConvertFromString('#CC000000')), 90
    $t = New-CjT ([string]$j.Nome) $fonte '#FFFFFF' 'Bold'; $t.Foreground = [Windows.Media.Brushes]::White; $t.TextTrimming = 'CharacterEllipsis'; $t.MaxHeight = $fonte * 2.8; $t.VerticalAlignment = 'Bottom'
    $s.Child = $t; $b.Child = $s; @{ B = $b; S = $s; T = $t }
}
# ---------------------------------------------------------------- Lista de jogos
function Set-CjVista([string]$v) { $script:CjVista = $v; $spCjLista.Visibility = if ($v -eq 'lista') { 'Visible' } else { 'Collapsed' }; $spCjJogo.Visibility = if ($v -eq 'jogo') { 'Visible' } else { 'Collapsed' } }
function Show-Jogos {
    $script:CjPronta = $true; $lista = @(Get-JogoLista | Where-Object { $_ })
    if ($script:CjVista -eq 'jogo') { $script:CjSujo = $true; return }   # refaz a lista quando voltar para ela
    $script:CjSujo = $false
    $wpCjFontes.Children.Clear(); $fs = @('Todos') + @($lista | ForEach-Object { "$($_.Fonte)" } | Sort-Object -Unique); if ($fs -notcontains $script:CjFonte -and $script:CjFonte -ne 'Ocultos') { $script:CjFonte = 'Todos' }
    $oc = @(@($script:Cfg.JogosOcultos) | Where-Object { $_ -and $_.Id }); if ($oc.Count) { $fs += 'Ocultos' } elseif ($script:CjFonte -eq 'Ocultos') { $script:CjFonte = 'Todos' }
    foreach ($f in $fs) {
        $b = New-CjBtn $(if ($f -eq 'Todos') { "Todos ($($lista.Count))" } elseif ($f -eq 'Ocultos') { "Ocultos ($($oc.Count))" } else { $f }) $(if ($f -eq $script:CjFonte) { 'Ghost' } else { 'IconBtn' }) $f { param($s) $script:CjFonte = [string]$s.Tag; Show-Jogos }
        $b.MinHeight = 30; $b.Padding = '13,4'; $b.FontFamily = $win.FontFamily; $b.FontSize = 13; if ($f -eq $script:CjFonte) { $b.FontWeight = 'SemiBold'; $b.Foreground = Brush $AccentHex; $b.BorderBrush = Brush $AccentHex } else { $b.Foreground = Brush '#B9B9C2' }
        [void]$wpCjFontes.Children.Add($b)
    }
    $q = Get-SemAcento "$($tbCjBusca.Text)".Trim()
    if ($script:CjFonte -eq 'Ocultos') { Show-CjOcultos $oc $q; return }
    $vis = @($lista | Where-Object { ($script:CjFonte -eq 'Todos' -or "$($_.Fonte)" -eq $script:CjFonte) -and (-not $q -or (Get-SemAcento "$($_.Nome)").Contains($q)) })
    $tJogosQtd.Text = if (-not $lista.Count) { 'Nenhum jogo encontrado. Use Adicionar jogo.' } elseif (-not $vis.Count) { 'Nenhum jogo com esse nome.' } else { '' }; $tJogosQtd.Visibility = if ($tJogosQtd.Text) { 'Visible' } else { 'Collapsed' }
    $ugCjGrade.Children.Clear(); $pt = Get-CjPartidas; $script:CjGlob = $null
    if ($vis.Count) { $g0 = Get-CjEstado $vis[0]; $script:CjGlob = @{}; foreach ($k in 'Dvr', 'Modo', 'Hags', 'HagsRec', 'HagsFg') { $script:CjGlob[$k] = $g0[$k] } }
    foreach ($j in $vis) {
        $exe = Get-PerfilExe $j; $m = Get-CjMes $pt $j.Id (Get-Date); $ult = $m.Ult; if ($j.Ultima -and (-not $ult -or [datetime]$j.Ultima -gt $ult)) { $ult = [datetime]$j.Ultima }
        $fps = Get-CjFps $exe
        $bd = New-Object Windows.Controls.Border; $bd.Style = $win.FindResource('Card'); $bd.Padding = '0'; $bd.Margin = '0,0,14,14'; $bd.Cursor = 'Hand'; $bd.Tag = $j.Id; $bd.VerticalAlignment = 'Top'
        $sp = New-Object Windows.Controls.StackPanel; [void]$sp.Children.Add((New-CjCapa $j 118 '14,14,0,0' 480 17).B)
        $in = New-Object Windows.Controls.StackPanel; $in.Margin = '14,10,14,12'
        $t = New-CjT ($(if ($ult) { 'Jogado ' + (Format-CjDia $ult) } else { 'Ainda não jogado' }) + $(if ($fps.Count) { " · $($fps[0].Fps) FPS" } else { '' })) 12.5 '#9A9AA5'; $t.TextWrapping = 'NoWrap'; $t.TextTrimming = 'CharacterEllipsis'; [void]$in.Children.Add($t)
        if ($exe) { $n = @((Get-CjAjustes $j) | Where-Object { $_.Muda }).Count; $selo = if ($n) { New-CjSelo "$n ajuste$(if ($n -gt 1) { 's' }) a fazer" 'aviso' } else { New-CjSelo 'tudo certo' 'ok' }
            $bt = New-CjBtn 'Abrir' 'Ghost' $j.Id { param($s, $e) $e.Handled = $true; Select-Jogo ([string]$s.Tag) } }
        else { $selo = New-CjSelo 'falta achar o .exe' 'neutro'; $bt = New-CjBtn 'Escolher .exe' 'Ghost' $j.Id { param($s, $e) $e.Handled = $true; Set-CjExe (Get-CjPorId ([string]$s.Tag)); Show-Jogos } }
        $bt.MinHeight = 30; $bt.Padding = '12,3'; $d = New-CjLado $selo $bt; $d.Margin = '0,8,0,0'; [void]$in.Children.Add($d); [void]$sp.Children.Add($in); $bd.Child = $sp
        $bd.Add_MouseRightButtonUp({ param($s, $e) $e.Handled = $true; Show-CjMenu $s ([string]$s.Tag) $true }); $bd.ToolTip = 'Clique: abrir · Botão direito: mais opções'
        $bd.Add_MouseLeftButtonUp({ param($s) Select-Jogo ([string]$s.Tag) }); [void]$ugCjGrade.Children.Add($bd)
    }
    $script:CjGlob = $null; Set-CjColunas
}
function Set-CjColunas { $w = $spCjLista.ActualWidth; if ($w -gt 0) { $c = [math]::Max(1, [math]::Floor($w / 245)); if ($ugCjGrade.Columns -ne $c) { $ugCjGrade.Columns = $c } } }
function Get-CjPorId([string]$id) { @(Get-JogoLista | Where-Object { $_ -and $_.Id -eq $id })[0] }
function Select-Jogo([string]$id) { $j = Get-CjPorId $id; if ($j) { $script:CjAba = 'Resumo'; Show-Jogo $j; $pOtimizar.ScrollToTop() } }
function Show-CjOcultos($oc, [string]$q) {
    $ugCjGrade.Children.Clear(); $tJogosQtd.Visibility = 'Visible'; $tJogosQtd.Text = 'Jogos que você tirou da Central. Eles continuam instalados.'
    foreach ($o in @($oc | Where-Object { -not $q -or (Get-SemAcento "$($_.Nome)").Contains($q) })) {
        $c = New-CjCartao; $c.B.Margin = '0,0,14,14'; $c.B.VerticalAlignment = 'Top'; $t = New-CjT ([string]$o.Nome) 15 '#FFFFFF' 'SemiBold'; $t.TextTrimming = 'CharacterEllipsis'; $t.MaxHeight = 42; [void]$c.S.Children.Add($t)
        $b = New-CjBtn 'Voltar para a lista' 'Ghost' ([string]$o.Id) { param($s) $i = [string]$s.Tag; $script:Cfg.JogosOcultos = @(@($script:Cfg.JogosOcultos) | Where-Object { $_ -and "$($_.Id)" -ne $i }); Save-Cfg; Show-Jogos }; $b.Margin = '0,10,0,0'; $b.HorizontalAlignment = 'Left'; $b.MinHeight = 30; $b.Padding = '12,3'; [void]$c.S.Children.Add($b); [void]$ugCjGrade.Children.Add($c.B) }
    Set-CjColunas
}
# Tira o jogo da Central (não desinstala). Antes desfaz o que o ROdin ligou só nele.
function Hide-CjJogo([string]$id) {
    $j = Get-CjPorId $id; if (-not $j) { return }; $p = $script:Perfis[$id]; $man = "$($j.Fonte)" -eq 'Manual'
    $on = @(if ($p) { foreach ($o in @(@('Partida', 'Modo Partida automático'), @('Gpu', 'placa de vídeo dedicada'), @('Prio', 'prioridade alta de CPU'), @('Fso', 'otimizações de tela cheia desligadas'), @('Av', 'pasta sem antivírus'))) { if ($p[$o[0]]) { , $o } } })
    $m = "O jogo continua instalado no PC. Ele só sai da Central, e o ROdin para de avisar quando ele abrir." + $(if ($on.Count) { "`n`nEstes ajustes ligados só nele serão desligados: $(($on | ForEach-Object { $_[1] }) -join ', ')." } else { '' }) + $(if ($man) { "`n`nPara voltar, use Adicionar jogo." } else { "`n`nPara voltar, clique em Ocultos no alto da lista." })
    if (-not (Confirm $m "Tirar $($j.Nome) da lista?" 'Tirar da lista')) { return }
    foreach ($o in $on) { Set-PerfilOpcao $j $o[0] $false }
    if (Get-AvExcJogo $id) { Log "$($j.Nome): não saiu da lista porque a pasta continua sem antivírus."; return }
    if ($man) { $script:Perfis.Remove($id) } else { if ($script:Perfis.ContainsKey($id)) { $script:Perfis.Remove($id) }; $script:Cfg.JogosOcultos = @(@($script:Cfg.JogosOcultos) | Where-Object { $_ }) + @([pscustomobject]@{ Id = $id; Nome = "$($j.Nome)" }) }
    Save-Perfis; $script:JogoSel = $null; Set-CjVista 'lista'; Show-Jogos; Log "$($j.Nome) saiu da Central de jogos (continua instalado)."
}
function Remove-CjInstalado($j) { if ($j.Fonte -eq 'Steam' -and $j.AppId) { Start-Process "steam://uninstall/$($j.AppId)"; Log "Abri a Steam para desinstalar o $($j.Nome). Ela pede a confirmação." } else { Go-Page 'pDesinstalar' } }
function Set-CjExe($j) {
    if (-not $j) { return }; $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Executável do jogo (*.exe)|*.exe'; if (Test-Path -LiteralPath "$($j.Dir)") { $d.InitialDirectory = $j.Dir }
    if ($d.ShowDialog($win)) { Set-PerfilOpcao $j 'Exe' $d.FileName }
}
# ---------------------------------------------------------------- Página de um jogo
function Show-Jogo($j) {
    $script:JogoSel = $j; Set-CjVista 'jogo'; $exe = Get-PerfilExe $j; $script:CjLin = Get-CjAjustes $j
    $spCjTopo.Children.Clear()
    $bv = New-CjBtn '‹  Todos os jogos' 'Ghost' $null { Set-CjVista 'lista'; Show-Jogos }; $bv.HorizontalAlignment = 'Left'; $bv.MinHeight = 30; $bv.Padding = '12,3'; $bv.Margin = '0,0,0,10'; [void]$spCjTopo.Children.Add($bv)
    $c = New-CjCapa $j 150 '14' 1200 25; $c.B.Margin = '0,0,12,12'; $c.S.Child = $null; $c.S.Padding = '18,14'
    $bs = New-Object Windows.Controls.WrapPanel; $bs.VerticalAlignment = 'Bottom'
    $b1 = New-CjBtn 'Abrir pasta' 'Ghost' $null { Start-Process explorer.exe "`"$($script:JogoSel.Dir)`"" }
    $b2 = New-CjBtn 'Mais  ▾' 'Ghost' $null { param($s) Show-CjMais $s }
    $b3 = New-CjBtn '▶  Jogar com Modo Partida' '' $null { Start-CjJogo }
    foreach ($b in $b1, $b2) { $b.Margin = '0,0,8,0'; $b.Foreground = [Windows.Media.Brushes]::White; $b.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString('#B3101626'); [void]$bs.Children.Add($b) }; [void]$bs.Children.Add($b3)
    $tt = New-Object Windows.Controls.StackPanel; $tt.VerticalAlignment = 'Bottom'; $tt.Margin = '0,0,14,0'; [void]$tt.Children.Add($c.T)
    $ti = New-CjT ("$($j.Fonte) · $($j.Dir)" + $(if ($exe) { " · $(Split-Path $exe -Leaf)" } else { '' })) 12; $ti.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString('#D5DEF2'); $ti.TextWrapping = 'NoWrap'; $ti.TextTrimming = 'CharacterEllipsis'; $ti.ToolTip = $j.Dir; [void]$tt.Children.Add($ti)
    $c.S.Child = New-CjLado $tt $bs; [void]$spCjTopo.Children.Add($c.B)
    $wp = New-Object Windows.Controls.WrapPanel
    foreach ($a in @('Resumo', 'Windows', $script:CjPlaca, 'Jogo', 'Salvas')) {
        $b = New-CjBtn $(if ($a -eq 'Salvas') { 'Minhas configurações' } else { $a }) $(if ($a -eq $script:CjAba) { '' } else { 'Ghost' }) $a { param($s) $script:CjAba = [string]$s.Tag; Show-Jogo $script:JogoSel }; $b.Margin = '0,0,8,4'; [void]$wp.Children.Add($b) }
    $n = @($script:CjLin | Where-Object { $_.Muda }).Count
    $bo = New-CjBtn $(if ($n) { "Otimizar ($n ajuste$(if ($n -gt 1) { 's' }))" } else { 'Tudo certo no Windows' }) '' $null { Show-CjOtimizar }; $bo.IsEnabled = $n -gt 0; $bo.Margin = '0,0,12,0'
    $d = New-CjLado $wp $bo; $d.Margin = '0,0,0,12'; [void]$spCjTopo.Children.Add($d)
    $spJogo.Children.Clear()
    if (-not $exe) { $av = New-CjCartao; [void]$av.S.Children.Add((New-CjLado (New-CjT 'Ainda não sei qual é o .exe deste jogo. Abra o jogo uma vez que eu acho sozinho, ou escolha agora. Sem ele, alguns ajustes ficam travados.' 13 '#F5B83D') (New-CjBtn 'Escolher .exe' 'Ghost' $null { Set-CjExe $script:JogoSel; Show-Jogo (Get-CjPorId $script:JogoSel.Id) }))); [void]$spJogo.Children.Add($av.B) }
    switch ($script:CjAba) { 'Windows' { Show-CjWindows $j } 'Jogo' { Show-CjJogoAba $j } 'Salvas' { Show-MsAba $j } 'Resumo' { Show-CjResumo $j $exe } default { Show-CjPlaca $j } }
}
function Start-CjJogo {
    $j = $script:JogoSel; if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }; Start-Partida
    # abre pelo Explorer para o jogo não rodar como administrador só porque o ROdin roda
    if ($j.Fonte -eq 'Steam' -and $j.AppId) { Start-Process "steam://rungameid/$($j.AppId)" } elseif ($e = Get-PerfilExe $j) { Start-Process explorer.exe "`"$e`"" } else { Log 'Escolha o .exe do jogo primeiro.' }
}
$script:CjMenuXaml = @'
<ResourceDictionary xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
  <Style x:Key="M" TargetType="ContextMenu"><Setter Property="Foreground" Value="__TX__"/><Setter Property="FontSize" Value="13.5"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ContextMenu">
    <Border Background="__BG__" BorderBrush="__BD__" BorderThickness="1" CornerRadius="10" Padding="5"><StackPanel IsItemsHost="True"/></Border></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key="I" TargetType="MenuItem"><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem">
    <Border x:Name="b" Background="Transparent" CornerRadius="7" Padding="14,8,22,8"><ContentPresenter ContentSource="Header"/></Border>
    <ControlTemplate.Triggers><Trigger Property="IsHighlighted" Value="True"><Setter TargetName="b" Property="Background" Value="__HV__"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</ResourceDictionary>
'@
function Show-CjMais($bt) { Show-CjMenu $bt $script:JogoSel.Id $false }
function Show-CjMenu($bt, [string]$id, [bool]$daLista) {
    $m = New-Object Windows.Controls.ContextMenu; $j = Get-CjPorId $id; if (-not $j) { return }; $m.Tag = $j
    $cl = $script:Claro; $x = $script:CjMenuXaml.Replace('__BG__', $(if ($cl) { '#FFFFFF' } elseif ($script:Neon) { '#0B1A38' } elseif ($script:TemaBg) { "$($script:TemaBg)" } else { '#202024' })).Replace('__BD__', $(if ($cl) { '#33000000' } elseif ($script:Neon) { '#805CA8FF' } else { '#3A3A42' })).Replace('__TX__', $(if ($cl) { '#1B1F27' } else { '#FFFFFF' })).Replace('__HV__', $(if ($cl) { '#14000000' } else { '#1FFFFFFF' }))
    $rm = $null; try { $rm = [Windows.Markup.XamlReader]::Parse($x); $m.Style = $rm['M'] } catch { $rm = $null }
    $cab = if ($daLista) { @(, @('Abrir', { Select-Jogo $script:CjMenuJ.Id }, $true)) } else { @() }; $script:CjMenuJ = $j
    foreach ($o in $cab + @(@('Abrir a pasta', { Start-Process explorer.exe "`"$($script:CjMenuJ.Dir)`"" }, $true),
        @('Verificar os arquivos do jogo (Steam)', { Start-Process "steam://validate/$($script:CjMenuJ.AppId)"; Log "Pedi ao Steam para verificar os arquivos do $($script:CjMenuJ.Nome)." }, [bool]($j.Fonte -eq 'Steam' -and $j.AppId)),
        @('Limpar o cache de shaders', { Clear-ShaderJogo $script:CjMenuJ }, $true), @('Trocar o .exe', { Set-CjExe $script:CjMenuJ; if ($script:CjVista -eq 'jogo') { Show-Jogo (Get-CjPorId $script:CjMenuJ.Id) } else { Show-Jogos } }, $true), @('Central Desfazer', { Show-CentralDesfazer; if ($script:CjVista -eq 'jogo') { Show-Jogo $script:JogoSel } else { Show-Jogos } }, $true),
        @('Tirar da lista', { Hide-CjJogo $script:CjMenuJ.Id }, $true), @('Desinstalar o jogo', { Remove-CjInstalado $script:CjMenuJ }, $true))) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $o[0]; $mi.IsEnabled = $o[2]; if ($rm) { $mi.Style = $rm['I'] }; $mi.Add_Click($o[1]); [void]$m.Items.Add($mi) }
    $m.PlacementTarget = $bt; $m.Placement = if ($daLista) { 'MousePoint' } else { 'Bottom' }; $m.IsOpen = $true; $script:CjMenu = $m
}
function Get-CjDicas($j) {
    $ck = if ($j.Nome -match 'Call of Duty|Warzone') { try { Get-CodChecklist } catch { $null } } else { $null }
    $l = @(foreach ($fr in ((Get-Dicas $j.Nome) -split '(?<=\.)\s+' | Where-Object { $_.Trim() })) {
        $ok = $null; if ($ck) { if ($fr -match 'DLSS') { $ok = [bool]$ck.Dlss } elseif ($fr -match 'Reflex') { $ok = [bool]$ck.Reflex } elseif ($fr -match 'Tela cheia') { $ok = if ($ck.Tela) { $true } else { $null } } }
        @{ T = $fr.Trim(); Ok = $ok } })
    @{ L = $l; Arq = $(if ($ck) { $ck.Arquivo } else { '' }) }
}
function Show-CjResumo($j, $exe) {
    $fps = Get-CjFps $exe; $m = Get-CjMes (Get-CjPartidas) $j.Id (Get-Date); $di = Get-DiscoInfo $j.Dir
    $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = if ($spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 760) { 2 } else { 4 }
    foreach ($q in @(
        @('FPS da última partida', $(if ($fps.Count) { "$($fps[0].Fps)" } else { '—' }), $(if ($fps.Count) { 'medido ' + (Format-CjDia $fps[0].Quando) } else { 'grave uma partida para medir' })),
        @('1% mais lentos', $(if ($fps.Count) { "$($fps[0].Low)" } else { '—' }), 'quanto mais perto do FPS, mais liso'),
        @('Disco', "$($di.L):$(if ($di.Tipo) { " · $($di.Tipo)" })", $(if ($j.Tam) { "$(Fmt $j.Tam) do jogo" } else { "$(Fmt $di.Livre) livres" })),
        @('Tempo jogado este mês', $(if ($m.N) { Format-CjMin $m.Min } else { '—' }), $(if ($m.N) { "$($m.N) partida$(if ($m.N -gt 1) { 's' })" } else { 'contado com o ROdin aberto' })))) {
        $c = New-CjCartao; $c.B.Padding = '16,12'; [void]$c.S.Children.Add((New-CjT $q[0] 12.5 '#9A9AA5')); $v = New-CjT $q[1] 20 '#FFFFFF' 'SemiBold'; $v.Margin = '0,2,0,1'; [void]$c.S.Children.Add($v); [void]$c.S.Children.Add((New-CjT $q[2] 12 '#9A9AA5')); [void]$ug.Children.Add($c.B) }
    [void]$spJogo.Children.Add($ug)
    $mel = New-CjCartao; [void]$mel.S.Children.Add((New-CjT 'O que pode melhorar' 16 '#FFFFFF' 'SemiBold')); $n = 0
    $itens = @($script:CjLin | Where-Object { $_.Muda } | ForEach-Object { @{ S = 'Windows'; T = "$($_.Nome): hoje $($_.Hoje.Substring(0, 1).ToLower() + $_.Hoje.Substring(1))"; A = 'Windows'; C = 'aviso' } }) + @((Get-CjDicas $j).L | Where-Object { $_.Ok -eq $false } | ForEach-Object { @{ S = 'Jogo'; T = $_.T; A = 'Jogo'; C = 'info' } })
    foreach ($i in $itens) {
        $b = New-CjBtn 'Ver' 'Ghost' $i.A { param($s) $script:CjAba = [string]$s.Tag; Show-Jogo $script:JogoSel }; $b.MinHeight = 28; $b.Padding = '12,2'; $b.Margin = '10,0,0,0'; $b.VerticalAlignment = 'Center'
        $d0 = New-Object Windows.Controls.DockPanel; $s0 = New-CjSelo $i.S $i.C; $s0.Margin = '0,0,10,0'; $s0.MinWidth = 72; $s0.Child.HorizontalAlignment = 'Center'; [void]$d0.Children.Add($s0); $tx = New-CjT $i.T 13.5; $tx.VerticalAlignment = 'Center'; [void]$d0.Children.Add($tx)
        $d = New-CjLado $d0 $b; $d.Margin = '0,9,0,0'; [void]$mel.S.Children.Add($d); $n++ }
    if ($di.Tipo -and -not $di.Rapido -and $j.Tam) {
        $nv = $null; foreach ($dv in @(Get-PSDrive -PSProvider FileSystem -EA SilentlyContinue)) { if ($dv.Name -ne $di.L -and $dv.Free -gt [double]$j.Tam * 1.1) { $x = Get-DiscoInfo "$($dv.Name):\"; if ($x.Rapido) { $nv = $x; break } } }
        if ($nv) { $t = New-CjT "O jogo está no $($di.L): ($($di.Tipo)). No NVMe ($($nv.L):) os mapas carregam mais rápido, e há $(Fmt $nv.Livre) livres. Mova pela própria loja do jogo." 13 '#C8C8D0'; $t.Margin = '0,10,0,0'; [void]$mel.S.Children.Add($t); $n++ } }
    if (-not $n) { $t = New-CjT 'Nada pendente: o Windows está pronto para este jogo.' 13.5 '#3DDC84'; $t.Margin = '0,8,0,0'; [void]$mel.S.Children.Add($t) }
    [void]$spJogo.Children.Add($mel.B)
    $h = New-CjCartao; [void]$h.S.Children.Add((New-CjT 'Últimas partidas medidas' 16 '#FFFFFF' 'SemiBold'))
    if ($fps.Count) {
        $u = @($fps | Select-Object -First 10); [array]::Reverse($u); $max = [double]($u | Measure-Object Fps -Maximum).Maximum
        $g = New-Object Windows.Controls.StackPanel; $g.Orientation = 'Horizontal'; $g.Height = 128; $g.Margin = '0,8,0,0'
        foreach ($x in $u) { $s = New-Object Windows.Controls.StackPanel; $s.Width = 62; $s.VerticalAlignment = 'Bottom'; $s.ToolTip = "$($x.Quando.ToString('dd/MM HH:mm')): $($x.Fps) FPS, 1% mais lentos $($x.Low)"
            $a = New-CjT "$($x.Fps)" 12; $a.HorizontalAlignment = 'Center'; $r = New-Object Windows.Controls.Border; $r.Height = [math]::Max(4, 80 * $x.Fps / $max); $r.Margin = '7,2'; $r.CornerRadius = '5,5,0,0'; $r.Background = Brush $AccentHex; $e = New-CjT $x.Quando.ToString('dd/MM') 11 '#9A9AA5'; $e.HorizontalAlignment = 'Center'
            foreach ($y in $a, $r, $e) { [void]$s.Children.Add($y) }; [void]$g.Children.Add($s) }
        [void]$h.S.Children.Add($g)
    } else { $b = New-CjBtn 'Abrir o Modo Partida' 'Ghost' $null { Go-Page 'pPartida' }; $t = New-CjT 'Ainda não há FPS medido neste jogo. No Modo Partida, ligue a gravação da sessão: o ROdin mede o FPS de verdade enquanto você joga.' 13 '#C8C8D0'; $t.Margin = '0,0,12,0'; $d = New-CjLado $t $b; $d.Margin = '0,8,0,0'; [void]$h.S.Children.Add($d) }
    [void]$spJogo.Children.Add($h.B)
}
function New-CjTabela([string]$titulo, $linhas) {
    $c = New-CjCartao; $c.B.Padding = '0,4'
    $larg = if ($spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 800) { @(2.1, -80, -100, -128, -86) } else { @(3, 1.15, 1.25, 1.25, -92) }
    $nova = { param($v) $g = New-Object Windows.Controls.Grid; $g.Margin = $v; foreach ($w in $larg) { $k = New-Object Windows.Controls.ColumnDefinition; $k.Width = Get-CjLargura $w; $g.ColumnDefinitions.Add($k) }; $g }
    $g = & $nova '18,10,14,8'; $i = 0; foreach ($t in @($titulo, 'Hoje', 'Recomendado', 'Efeito')) { $x = New-CjT $t 12 '#9A9AA5' 'SemiBold'; [Windows.Controls.Grid]::SetColumn($x, $i++); [void]$g.Children.Add($x) }; [void]$c.S.Children.Add($g)
    foreach ($l in @($linhas)) {
        $bd = New-Object Windows.Controls.Border; $bd.BorderBrush = Brush '#2A2A30'; $bd.BorderThickness = '0,1,0,0'; $g = & $nova '18,11,14,11'
        $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,12,0'; [void]$s.Children.Add((New-CjT $l.Nome 14 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT $l.Desc 12.5 '#9A9AA5')); [void]$g.Children.Add($s)
        $h = New-CjT $l.Hoje 13.5; $r = New-CjT $(if ($l.Muda) { "→ $($l.Rec)" } elseif ($l.Cor -eq 'ok') { "✓ $($l.Rec)" } else { $l.Rec }) 13.5 $(if ($l.Muda) { $AccentHex } else { '#C8C8D0' }) 'SemiBold'; $e = New-CjSelo $l.Efeito $l.Cor
        $tw = $l.Tipo -eq 'tweak'; $foi = -not $tw -or $script:Backup.ContainsKey($l.K)
        $txt = if ($tw) { if ($l.Ligado) { 'Desfazer' } else { 'Aplicar' } } elseif ($l.K -eq 'Fso') { if ($l.Ligado) { 'Ligar' } else { 'Desligar' } } elseif ($l.Ligado) { 'Desligar' } else { 'Ligar' }
        $b = New-CjBtn $txt 'Ghost' $l { param($s) Set-CjAjuste $script:JogoSel $s.Tag (-not $s.Tag.Ligado); Show-Jogo $script:JogoSel }; $b.MinHeight = 30; $b.Padding = '8,3'; $b.HorizontalAlignment = 'Stretch'
        if ($l.Trava) { $b.IsEnabled = $false; $b.ToolTip = 'Precisa do .exe do jogo'; [Windows.Controls.ToolTipService]::SetShowOnDisabled($b, $true) }
        elseif ($l.Efeito -eq 'sem efeito aqui' -and -not $l.Ligado) { $b.Visibility = 'Hidden' }
        elseif ($tw -and $l.Ligado -and -not $foi) { $b.Visibility = 'Hidden' }   # já estava assim antes do ROdin: não há o que desfazer
        $i = 1; foreach ($x in $h, $r, $e, $b) { $x.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($x, $i++); [void]$g.Children.Add($x) }
        $bd.Child = $g; [void]$c.S.Children.Add($bd)
    }
    $c.B
}
function Show-CjWindows($j) {
    $ex = New-CjEscolheExe $j; if ($ex) { [void]$spJogo.Children.Add($ex) }
    [void]$spJogo.Children.Add((New-CjTabela 'Só para este jogo' @($script:CjLin | Where-Object { $_.Tipo -eq 'perfil' })))
    [void]$spJogo.Children.Add((New-CjTabela 'Vale para todos os jogos' @($script:CjLin | Where-Object { $_.Tipo -eq 'tweak' })))
    $b = New-CjBtn $(if ($script:CjAvanc) { 'Avançado  ▴' } else { 'Avançado  ▾' }) 'Ghost' $null { $script:CjAvanc = -not $script:CjAvanc; Show-Jogo $script:JogoSel }; $b2 = New-CjBtn 'Mais ajustes em Sistema' 'Ghost' $null { Set-OtzTab 'Sistema' }; $b2.Margin = '8,0,0,0'
    $w = New-Object Windows.Controls.StackPanel; $w.Orientation = 'Horizontal'; $w.Margin = '0,0,0,10'; [void]$w.Children.Add($b); [void]$w.Children.Add($b2); [void]$spJogo.Children.Add($w)
    if ($script:CjAvanc) {
        $c = New-CjCartao; $xa = Get-AvExcJogo "$($j.Id)"; $p = $script:Perfis[$j.Id]
        $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,14,0'; [void]$s.Children.Add((New-CjT 'Antivírus não verificar a pasta do jogo' 14 '#FFFFFF' 'SemiBold'))
        [void]$s.Children.Add((New-CjT $(if ($xa) { "Pasta sem antivírus até $(([datetime]$xa.Ate).ToString('dd/MM/yyyy')). Depois o ROdin tira a exceção sozinho." } else { 'Não recomendado: não aumenta o FPS, só pode carregar um pouco mais rápido, e a pasta fica sem proteção.' }) 12.5 '#F5B83D'))
        $sw = New-Object Windows.Controls.CheckBox; $sw.Style = $win.FindResource('Switch'); $sw.IsChecked = [bool]($p -and $p.Av); $sw.VerticalAlignment = 'Center'; $sw.Add_Click({ param($x) Set-PerfilOpcao $script:JogoSel 'Av' ([bool]$x.IsChecked); Show-Jogo $script:JogoSel })
        [void]$c.S.Children.Add((New-CjLado $s $sw)); [void]$spJogo.Children.Add($c.B)
    }
}
# Lê num processo separado (modulos\LerNvidia.ps1). Se o driver travar, só esse processo é encerrado.
$script:CjNv = @{}; $script:NvLimite = 20
$jobLerNvidia = {
    $r = @{ Ok = $false; Erro = '' }
    try {
        $i = New-Object Diagnostics.ProcessStartInfo "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        $i.Arguments = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$($Arg.Script)`" -Alvo $([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Arg.Exe)))" + $(if ($Arg.Pedido) { " -Pedido $([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Arg.Pedido)))" } else { '' }) + $(if ($Arg.Dll) { " -Dll `"$($Arg.Dll)`"" } else { '' })
        $i.UseShellExecute = $false; $i.CreateNoWindow = $true; $i.RedirectStandardOutput = $true
        if ($Arg.Temp) { New-Item -ItemType Directory -Force -Path $Arg.Temp | Out-Null; foreach ($v in 'TEMP', 'TMP') { $i.EnvironmentVariables[$v] = $Arg.Temp } }   # o C# é compilado numa pasta que só administrador altera
        $p = [Diagnostics.Process]::Start($i); $le = $p.StandardOutput.ReadToEndAsync()
        if (-not $p.WaitForExit(1000 * $Arg.Limite)) { try { $p.Kill() } catch {}; throw 'o driver não respondeu a tempo' }
        [void]$le.Wait(3000); $m = [regex]::Match("$($le.Result)", 'RODINNV:([A-Za-z0-9+/=]+)')
        if (-not $m.Success) { throw $(if ($Arg.Pedido) { 'o driver interrompeu no meio. Clique em Ler de novo para ver como ficou' } else { 'a leitura foi interrompida pelo driver' }) }
        $o = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($m.Groups[1].Value)) | ConvertFrom-Json
        $r = @{ Ok = [bool]$o.Ok; Erro = "$($o.Erro)"; Perfil = "$($o.Perfil)"; Conhecido = [bool]$o.Conhecido; V = @($o.V); Volta = @($o.Volta) }
    } catch { $r.Erro = $_.Exception.Message }
    if (-not $r.Ok) { Log "Ajustes da NVIDIA: $($r.Erro)" }
    Send $(if ($Arg.Pedido) { 'CjNvG' } else { 'CjNv' }) @{ Extra = $Arg.Extra; Id = $Arg.Id; Exe = $Arg.Exe; R = $r; Hora = (Get-Date) }
}
$Handlers['CjNv'] = { param($v) $script:CjNv["$($v.Id)"] = $v; $script:CjNvLendo = ''
    if ($script:CjVista -eq 'jogo' -and $script:CjAba -eq 'NVIDIA' -and $script:JogoSel -and $script:JogoSel.Id -eq $v.Id) { Show-Jogo $script:JogoSel } }
function Get-NvArg([string]$Id, [string]$Exe, [string]$Mod) { @{ Id = $Id; Exe = $Exe; Script = (Join-Path $OdinDir "modulos\$Mod.ps1"); Limite = $script:NvLimite; Dll = $script:NvDllTeste; Temp = $(if ($script:DadosTravados) { Join-Path $script:CsCacheDir 'nvidia' }) } }
function Invoke-NvAplicar {
    $j = $script:JogoSel; $e = $script:NvE; $v = $script:CjNv["$($j.Id)"]; $mu = @(Get-NvMud $script:CjNvL $e.Novo); if (-not $mu.Count -or $script:NvGravando) { return }
    $l = @($mu | ForEach-Object { "$($_.Nome): $($_.Hoje) → $(Get-NvNomeVal $_.Id $e.Novo["$($_.Id)"] $_)" })
    if (-not (Confirm "$(($l | ForEach-Object { "• $_" }) -join "`n")`n`nMuda só o perfil $($v.R.Perfil) no driver. Se a NVIDIA juntou outros jogos nesse perfil, vale para eles também. O ajuste geral do PC não muda.`n`nO valor de hoje fica na Central Desfazer. Feche e abra o jogo para valer." "Mudar a placa no $($j.Nome)?" 'Aplicar')) { return }
    $p = @{ M = @($mu | ForEach-Object { $n = "$($e.Novo["$($_.Id)"])"; @{ I = [long]$_.Id; V = $(if ($n -eq 'g') { $null } else { [long]$n }); Antes = $_.Antes } }) }
    $a = Get-NvArg "$($j.Id)" $v.Exe 'GravarNvidia'; $a.Pedido = ConvertTo-Json -InputObject $p -Depth 4 -Compress
    $a.Extra = @{ Nome = "$($j.Nome)"; N = $mu.Count; De = (@($mu | Select-Object -First 3 | ForEach-Object { "$($_.Nome): $(if ($_.Hj -eq 'g') { (Get-NvNomeVal $_.Id 'g' $_).ToLower() } else { $_.Hoje })" }) -join ', ') + $(if ($mu.Count -gt 3) { '...' }); Para = $(switch ($e.Pre) { 'D' { 'Desempenho' } 'E' { 'Equilibrado' } 'Q' { 'Qualidade' } default { 'do seu jeito' } }) }
    $script:NvGravando = $true; Show-Jogo $j; Start-Task 'Mudar os ajustes da NVIDIA' $jobLerNvidia $a
}
$Handlers['CjNvG'] = { param($v) $script:NvGravando = $false; $x = $v.Extra
    if ($v.R.Ok) { Add-Mudanca 'Jogos' "$($x.Nome): $($x.N) $(if ($x.N -gt 1) { 'ajustes' } else { 'ajuste' }) da NVIDIA" $x.De $x.Para 'nvidia' (ConvertTo-Json -InputObject @{ Exe = $v.Exe; Id = $v.Id; M = @($v.R.Volta) } -Depth 4 -Compress); Log "$($x.Nome): $($x.N) ajuste(s) da NVIDIA mudado(s) e conferido(s)."; $script:NvE = $null }
    $script:CjNv.Remove("$($v.Id)"); if ($script:CjVista -eq 'jogo' -and $script:CjAba -eq 'NVIDIA' -and $script:JogoSel -and $script:JogoSel.Id -eq $v.Id) { Show-Jogo $script:JogoSel }
    $script:NvAviso = if ($v.R.Ok) { "Pronto. Li de novo e o driver confirmou $(if ($x.N -gt 1) { "as $($x.N) mudanças" } else { 'a mudança' }). Feche e abra o jogo para valer." } else { "A mudança não foi feita: $($v.R.Erro)." }
    [void]$win.Dispatcher.BeginInvoke([Action]{ Show-Aviso $script:NvAviso 'Placa NVIDIA' }) }
# espera terminar (1 a 3 segundos): a Central Desfazer só tira o item da lista se o driver confirmar
function Undo-Nvidia([string]$Ref) {
    $o = $Ref | ConvertFrom-Json; $script:NvSinc = $null; function Send($k, $v) { $script:NvSinc = $v }
    $Arg = Get-NvArg "$($o.Id)" "$($o.Exe)" 'GravarNvidia'; $Arg.Pedido = ConvertTo-Json -InputObject @{ M = @($o.M | ForEach-Object { @{ I = [long]$_.I; V = $_.V } }) } -Depth 4 -Compress
    $cur = [Windows.Input.Mouse]::OverrideCursor; [Windows.Input.Mouse]::OverrideCursor = [Windows.Input.Cursors]::Wait; try { & $jobLerNvidia } finally { [Windows.Input.Mouse]::OverrideCursor = $cur }
    $script:CjNv.Remove("$($o.Id)"); $script:NvE = $null
    if ($script:NvSinc -and $script:NvSinc.R.Ok) { Log 'Ajustes da NVIDIA voltaram ao que eram neste jogo.'; if ($script:CjAba -eq 'NVIDIA' -and $script:CjVista -eq 'jogo' -and $script:JogoSel) { Show-Jogo $script:JogoSel }; return $true }
    Show-Aviso "Não deu para desfazer: $($script:NvSinc.R.Erro)." 'Desfazer'; $false
}
function Start-CjNv($j) {
    $exe = Get-PerfilExe $j; if (-not $exe) { return }; $script:CjNvLendo = "$($j.Id)"
    Start-Task 'Ler os ajustes da NVIDIA' $jobLerNvidia (Get-NvArg "$($j.Id)" $exe 'LerNvidia')
}
function Show-CjPlaca($j) {
    $gpu = "$($script:HW.Gpu)"; $nv = $gpu -match 'NVIDIA|GeForce'; $c = New-CjCartao; $c.B.Padding = '20,12'
    $st = $Sync.Stats; $dv = if ($nv) { Get-NvVersao "$($script:HW.GpuDrv)" } else { "$($script:HW.GpuDrv)" }
    $w = New-Object Windows.Controls.WrapPanel; $w.VerticalAlignment = 'Center'; $t = New-CjT ($gpu -replace '^NVIDIA ', '') 16 '#FFFFFF' 'SemiBold'; $t.Margin = '0,4,22,4'; $t.VerticalAlignment = 'Center'; [void]$w.Children.Add($t)
    foreach ($q in @(@('Driver', $dv), @('Memória', $(if ($st -and $st.VramTotal) { "$(Fmt $st.VramUsed) de $(Fmt $st.VramTotal)" })), @('Temperatura', $(if ($st -and $null -ne $st.GpuTemp) { "$($st.GpuTemp) °C" })), @('Consumo', $(if ($st -and $st.GpuWatts) { "$($st.GpuWatts) W" })))) {
        if (-not $q[1]) { continue }; $x = New-CjT '' 13 '#9A9AA5'; $x.Margin = '0,4,22,4'; $x.VerticalAlignment = 'Center'; [void]$x.Inlines.Add((New-Object Windows.Documents.Run "$($q[0]) ")); $r = New-Object Windows.Documents.Run "$($q[1])"; $r.Foreground = Brush '#FFFFFF'; $r.FontWeight = 'SemiBold'; [void]$x.Inlines.Add($r); [void]$w.Children.Add($x) }
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $bs.VerticalAlignment = 'Center'
    $app = "$env:ProgramFiles\NVIDIA Corporation\NVIDIA App\CEF\NVIDIA App.exe"; if ($nv -and (Test-Path -LiteralPath $app)) { $b = New-CjBtn 'Abrir o NVIDIA App' 'Ghost' $app { param($s) Start-Process explorer.exe "`"$($s.Tag)`"" }; $b.Margin = '0,0,8,0'; [void]$bs.Children.Add($b) }
    [void]$bs.Children.Add((New-CjBtn 'Ver drivers' 'Ghost' $null { Go-Page 'pDrivers' })); [void]$c.S.Children.Add((New-CjLado $w $bs)); [void]$spJogo.Children.Add($c.B)
    if (-not $nv) { return }
    $exe = Get-PerfilExe $j; if (-not $exe) { return }   # o aviso do .exe já aparece no alto
    $v = $script:CjNv["$($j.Id)"]; if ($v -and $v.Exe -ne $exe) { $v = $null }
    if ($script:NvGravando) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Gravando no driver e conferindo...' 14 '#C8C8D0')); [void]$spJogo.Children.Add($c.B); return }
    if (-not $v) { if ($script:CjNvLendo -ne "$($j.Id)") { Start-CjNv $j }; $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Lendo os ajustes da placa neste jogo...' 14 '#C8C8D0')); [void]$spJogo.Children.Add($c.B); return }
    $ler = { $script:NvE = $null; $script:CjNv.Remove("$($script:JogoSel.Id)"); Show-Jogo $script:JogoSel }
    if (-not $v.R.Ok) {
        $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Não consegui ler os ajustes da placa' 16 '#F5B83D' 'SemiBold')); $t = New-CjT "Motivo: $($v.R.Erro). O resto da Central de jogos continua funcionando." 13 '#C8C8D0'; $t.Margin = '0,4,0,10'; [void]$c.S.Children.Add($t)
        $b = New-CjBtn 'Tentar de novo' 'Ghost' $null $ler; $b.HorizontalAlignment = 'Left'; [void]$c.S.Children.Add($b); [void]$spJogo.Children.Add($c.B); return }
    $script:CjNvL = @(Get-NvLinhas $v.R.V $v.R.Conhecido); $ed = $v.R.Conhecido; $mu = @(); $estreita = $spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 800
    if ($ed) {
        if (-not $script:NvE -or $script:NvE.Id -ne $j.Id -or $script:NvE.Hora -ne $v.Hora) { $script:NvE = @{ Id = $j.Id; Hora = $v.Hora; Pre = 'hoje'; Novo = (Get-NvPreNovo $script:CjNvL '') } }
        $mu = @(Get-NvMud $script:CjNvL $script:NvE.Novo); $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = if ($estreita) { 2 } else { 4 }
        foreach ($p in @(@('hoje', 'Como está hoje', 'O que vale neste jogo agora.', ''), @('D', 'Desempenho', 'Placa sempre rápida, texturas leves.', 'D'), @('E', 'Equilibrado', 'Texturas em Qualidade.', 'E'), @('Q', 'Qualidade', 'Texturas em Alta qualidade.', 'Q'))) {
            $on = $script:NvE.Pre -eq $p[0]; $k = New-CjCartao; $k.B.Padding = '16,11'; $k.B.Cursor = 'Hand'; $k.B.Tag = @($p[0], $p[3]); if ($on) { $k.B.BorderBrush = Brush $AccentHex; $k.B.BorderThickness = 2; $k.B.Padding = '15,10' }
            [void]$k.S.Children.Add((New-CjT $p[1] 15 $(if ($on) { $AccentHex } else { '#FFFFFF' }) 'SemiBold')); [void]$k.S.Children.Add((New-CjT $p[2] 12.5 '#9A9AA5'))
            $k.B.Add_MouseLeftButtonUp({ param($s) $script:NvE.Pre = $s.Tag[0]; $script:NvE.Novo = Get-NvPreNovo $script:CjNvL $s.Tag[1]; Show-Jogo $script:JogoSel }); [void]$ug.Children.Add($k.B) }
        [void]$spJogo.Children.Add($ug)
    }
    $c = New-CjCartao; $c.B.Padding = '0,4'
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $bs.VerticalAlignment = 'Center'; $b = New-CjBtn 'Ler de novo' 'Ghost' $null $ler; $b.Margin = '0,0,8,0'; [void]$bs.Children.Add($b)
    [void]$bs.Children.Add((New-CjBtn 'Copiar para enviar' 'Ghost' $null { try { [Windows.Clipboard]::SetText((Get-NvTexto $script:JogoSel.Nome (Split-Path (Get-PerfilExe $script:JogoSel) -Leaf) $script:HW.Gpu (Get-NvVersao "$($script:HW.GpuDrv)") $script:CjNv["$($script:JogoSel.Id)"].R)); Log 'Ajustes da NVIDIA copiados. É só colar.' } catch { Log "Não consegui copiar: $($_.Exception.Message)" } }))
    $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,12,0'; [void]$s.Children.Add((New-CjT 'Ajustes da placa neste jogo' 16 '#FFFFFF' 'SemiBold'))
    [void]$s.Children.Add((New-CjT $(if ($v.R.Conhecido) { "Lido do driver às $($v.Hora.ToString('HH:mm')), no perfil $($v.R.Perfil). O ajuste geral do PC não muda." } else { "Este jogo não tem perfil na NVIDIA, então valem os ajustes gerais do PC e não dá para mudar por aqui. É normal em jogos pequenos. Lido às $($v.Hora.ToString('HH:mm'))." }) 13 '#9A9AA5'))
    $d = New-CjLado $s $bs; $d.Margin = '18,12,14,8'; [void]$c.S.Children.Add($d)
    $larg = if ($ed) { if ($estreita) { @(1, -170, -180) } else { @(1, -220, -190, -210) } } elseif ($estreita) { @(1, -165, -165) } else { @(1, -260, -210) }; $g0 = ''; $junta = $ed -and $estreita
    $cab = if ($junta) { @('Como está hoje', 'Neste jogo') } elseif ($ed) { @('Como está hoje', 'De onde vem', 'Neste jogo') } else { @('Como está hoje', 'De onde vem') }
    $nova = { param($m) $g = New-Object Windows.Controls.Grid; $g.Margin = $m; foreach ($x in $larg) { $k = New-Object Windows.Controls.ColumnDefinition; $k.Width = Get-CjLargura $x; $g.ColumnDefinitions.Add($k) }; $g }
    foreach ($l in $script:CjNvL) {
        if ($l.G -ne $g0) { $g0 = $l.G; $g = & $nova '18,10,14,6'; $i = 0; foreach ($t in @($l.G) + $cab) { $x = New-CjT $t 12 '#9A9AA5' 'SemiBold'; [Windows.Controls.Grid]::SetColumn($x, $i++); [void]$g.Children.Add($x) }; [void]$c.S.Children.Add($g) }
        $bd = New-Object Windows.Controls.Border; $bd.BorderBrush = Brush '#2A2A30'; $bd.BorderThickness = '0,1,0,0'; $g = & $nova '18,10,14,10'
        $s = New-Object Windows.Controls.StackPanel; $s.Margin = '0,0,12,0'; $muda = $l.Ed -and "$($script:NvE.Novo["$($l.Id)"])" -ne $l.Hj; [void]$s.Children.Add((New-CjT $l.Nome 14 $(if ($muda) { '#F5B83D' } else { '#FFFFFF' }) 'SemiBold')); [void]$s.Children.Add((New-CjT $l.Desc 12.5 '#9A9AA5')); [void]$g.Children.Add($s)
        $h = New-CjT $l.Hoje 13.5 $(if ($l.Cor -eq 'neutro') { '#FFFFFF' } else { $AccentHex }) 'SemiBold'; $h.Margin = '0,0,10,0'; $e = New-CjSelo $l.De $l.Cor; $i = 1
        if ($junta) { $q = New-Object Windows.Controls.StackPanel; $e.HorizontalAlignment = 'Left'; $e.Margin = '0,4,0,0'; [void]$q.Children.Add($h); [void]$q.Children.Add($e); $pec = @(, $q) } else { $pec = @($h, $e) }
        if ($l.Ed) { $w = New-Object Windows.Controls.ComboBox; $w.Width = 175; $w.HorizontalAlignment = 'Left'; $w.Tag = "$($l.Id)"; foreach ($o in @(Get-NvEscolhas $l $(if ($script:Mon) { [int]$script:Mon.Hz } else { 0 }))) { $ci = New-Object Windows.Controls.ComboBoxItem; $ci.Content = $o[0]; $ci.Tag = $o[1]; [void]$w.Items.Add($ci); if ($o[1] -eq "$($script:NvE.Novo["$($l.Id)"])") { $w.SelectedItem = $ci } }
            $w.Add_SelectionChanged({ param($s) if ($s.SelectedItem) { $script:NvE.Novo[[string]$s.Tag] = [string]$s.SelectedItem.Tag; $script:NvE.Pre = 'meu'; [void]$win.Dispatcher.BeginInvoke([Action]{ Show-Jogo $script:JogoSel }) } }); $pec += $w }
        elseif ($ed) { $pec += (New-CjT 'só leitura' 12.5 '#9A9AA5') }
        foreach ($x in $pec) { $x.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($x, $i++); [void]$g.Children.Add($x) }; $bd.Child = $g; [void]$c.S.Children.Add($bd)
    }
    if ($ed) {
        $bd = New-Object Windows.Controls.Border; $bd.BorderBrush = Brush '#2A2A30'; $bd.BorderThickness = '0,1,0,0'; $bd.Padding = '18,12,14,12'; $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'
        $b = New-CjBtn 'Voltar tudo ao geral' 'Ghost' $null { foreach ($k in @($script:NvE.Novo.Keys)) { $script:NvE.Novo[$k] = 'g' }; $script:NvE.Pre = 'meu'; Show-Jogo $script:JogoSel }; $b.Margin = '0,0,8,0'; $b.IsEnabled = @($script:NvE.Novo.Values | Where-Object { $_ -ne 'g' }).Count -gt 0; [void]$bs.Children.Add($b)
        $b = New-CjBtn $(if ($mu.Count) { "Aplicar $($mu.Count) mudança$(if ($mu.Count -gt 1) { 's' })" } else { 'Aplicar' }) '' $null { Invoke-NvAplicar }; $b.IsEnabled = $mu.Count -gt 0; [void]$bs.Children.Add($b)
        $t = New-CjT $(if ($mu.Count) { "$($mu.Count) mudança$(if ($mu.Count -gt 1) { 's' }) ainda não aplicada$(if ($mu.Count -gt 1) { 's' })" } elseif ($script:NvE.Pre -in 'D', 'E', 'Q') { 'O jogo já está assim. Nada a mudar.' } else { 'Nada a mudar.' }) 13 $(if ($mu.Count) { '#F5B83D' } else { '#9A9AA5' }); $t.VerticalAlignment = 'Center'; $t.Margin = '0,0,12,0'; $bd.Child = New-CjLado $t $bs; [void]$c.S.Children.Add($bd)
    }
    [void]$spJogo.Children.Add($c.B); $t = New-CjT 'Limite de FPS e V-Sync ficam como você escolher: as opções prontas não mexem neles. O DLSS, o G-SYNC e a baixa latência continuam no NVIDIA App.' 12.5 '#9A9AA5'; $t.Margin = '0,0,12,8'; [void]$spJogo.Children.Add($t)
}
function Show-CjJogoAba($j) {
    $fc = Get-CgFicha $j; if ($fc -and -not $fc.Erro) { Show-CgAba $j $fc; return }
    if ($fc) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT "Não consegui ler as opções do jogo: $($fc.Erro)." 13.5 '#F5B83D')); [void]$spJogo.Children.Add($c.B) }
    $d = Get-CjDicas $j; $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'O que mudar dentro do jogo' 17 '#FFFFFF' 'SemiBold'))
    [void]$c.S.Children.Add((New-CjT $(if ($d.Arq) { "Lido do arquivo do próprio jogo ($($d.Arq)). O ROdin só lê, não altera nada." } else { 'Dicas para conferir no menu do jogo. O ROdin não lê a configuração deste jogo.' }) 13 '#9A9AA5'))
    foreach ($i in $d.L) { $s = if ($i.Ok -eq $true) { New-CjSelo 'certo' 'ok' } elseif ($i.Ok -eq $false) { New-CjSelo 'mudar' 'aviso' } else { New-CjSelo 'conferir' 'neutro' }; $s.Margin = '0,0,12,0'; $s.MinWidth = 72; $s.Child.HorizontalAlignment = 'Center'; $s.VerticalAlignment = 'Top'
        $l = New-Object Windows.Controls.DockPanel; $l.Margin = '0,11,0,0'; [void]$l.Children.Add($s); [void]$l.Children.Add((New-CjT $i.T 13.5)); [void]$c.S.Children.Add($l) }
    $t = New-CjT 'O ROdin não altera arquivos nem a memória do jogo, para não acionar o anti-cheat.' 12.5 '#9A9AA5'; $t.Margin = '0,14,0,0'; [void]$c.S.Children.Add($t); [void]$spJogo.Children.Add($c.B)
}
# ---------------------------------------------------------------- Otimizar: mostra a lista antes de mudar
function Show-CjOtimizar {
    $l = @($script:CjLin | Where-Object { $_.Muda }); if (-not $l.Count) { return }
    $j = New-JanelaRodin 640 "Otimizar $($script:JogoSel.Nome)" 'Nada mudou ainda. Desmarque o que não quiser.' $null; $script:CjOt = @{ J = $j; C = @() }
    foreach ($x in $l) {
        $d = New-Object Windows.Controls.DockPanel; $d.Margin = '0,0,0,12'
        $se = New-CjSelo $(if ($x.Tipo -eq 'perfil') { 'só neste jogo' } else { 'todos os jogos' }) $(if ($x.Tipo -eq 'perfil') { 'info' } else { 'neutro' }); [Windows.Controls.DockPanel]::SetDock($se, 'Right'); [void]$d.Children.Add($se)
        $k = New-Object Windows.Controls.CheckBox; $k.IsChecked = $true; $k.Tag = $x; $k.VerticalAlignment = 'Center'; $k.Add_Click({ Update-CjOtimizar }); $ek = $win.TryFindResource([Windows.Controls.CheckBox]); if ($ek) { $k.Style = $ek }; $k.Margin = '0'
        $s = New-Object Windows.Controls.StackPanel; $s.Margin = '4,0,12,0'; [void]$s.Children.Add((New-CjT $x.Nome 14 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT ("$($x.Hoje) → $($x.Rec)" + $(if ($x.K -eq 'hags') { ' (vale depois de reiniciar o PC)' } else { '' })) 13 '#C8C8D0'))
        $k.Content = $s; [void]$d.Children.Add($k); [void]$j.Corpo.Children.Add($d); $script:CjOt.C += $k
    }
    $bc = New-BotaoRodin 'Cancelar' 'ghost'; $bc.Add_Click({ $script:CjOt.J.W.Close() }); $ba = New-BotaoRodin 'Aplicar'; $script:CjOt.B = $ba
    $ba.Add_Click({ $m = @($script:CjOt.C | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag }); $script:CjOt.J.W.Close(); foreach ($x in $m) { Set-CjAjuste $script:JogoSel $x $true }; Log "$($script:JogoSel.Nome): $($m.Count) ajuste(s) aplicado(s)."; Show-Jogo $script:JogoSel })
    $s = New-Object Windows.Controls.StackPanel; $s.Orientation = 'Horizontal'; [void]$s.Children.Add($bc); [void]$s.Children.Add($ba); $t = New-CjT 'Dá para voltar tudo na Central Desfazer.' 12.5 '#9A9AA5'; $t.VerticalAlignment = 'Center'
    $j.Rodape.Child = New-CjLado $t $s; Update-CjOtimizar; [void]$j.W.ShowDialog()
}
function Update-CjOtimizar { $n = @($script:CjOt.C | Where-Object { $_.IsChecked }).Count; $script:CjOt.B.Content = "Aplicar $n ajuste$(if ($n -ne 1) { 's' })"; $script:CjOt.B.IsEnabled = $n -gt 0 }

function Get-CjPlaca { if ("$($script:HW.Gpu)" -match 'NVIDIA|GeForce') { 'NVIDIA' } elseif ("$($script:HW.Gpu)" -match 'AMD|Radeon') { 'AMD' } else { 'Placa de vídeo' } }
$script:CjPlaca = Get-CjPlaca
$tbCjBusca.Add_TextChanged({ $tCjBusca.Visibility = if ($tbCjBusca.Text) { 'Collapsed' } else { 'Visible' }; if ($script:CjPronta) { Show-Jogos } })
$spCjLista.Add_SizeChanged({ Set-CjColunas })

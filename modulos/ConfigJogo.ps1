# ROdin - configurar o jogo por dentro: lê e muda o arquivo de opções que o próprio menu do jogo grava.
# Só com o jogo fechado, só as opções conhecidas, com cópia, conferência depois de gravar e Desfazer. Não toca na memória nem nos programas do jogo.
# Cada jogo tem uma ficha (Get-CgFicha*). Dota 2 na 1.2.33.

# >>> config-jogo
# Os arquivos são lidos e gravados byte a byte (Latin-1), para não mudar acentos, codificação nem fim de linha
function Read-CgArq([string]$P) { [IO.File]::ReadAllText($P, [Text.Encoding]::GetEncoding(28591)) }
# "chave"  "valor" (formato da Valve)
function Get-CgVdf([string]$T, [string]$K) { $m = [regex]::Matches($T, '(?m)^\s*"' + [regex]::Escape($K) + '"[ \t]+"([^"\r\n]*)"'); if ($m.Count -eq 1) { $m[0].Groups[1].Value } else { $null } }
function Set-CgVdf([string]$T, [string]$K, [string]$V) {
    $rx = New-Object regex ('(?m)^(\s*"' + [regex]::Escape($K) + '"[ \t]+")([^"\r\n]*)(")'); if ($rx.Matches($T).Count -ne 1) { throw "não achei a opção $K no arquivo do jogo" }
    $rx.Replace($T, { param($m) $m.Groups[1].Value + $V + $m.Groups[3].Value }, 1)
}
# autoexec: comandos separados por ; ou por linha; o que vem depois de // é comentário. Vale o último.
$script:CgRxAuto = '(?i)(?<=^|;)([ \t]*{0}[ \t]+"?)([^\s;"]+)("?)'
function Get-CgAuto([string]$T, [string]$K) {
    $v = $null; foreach ($l in ($T -split "`r?`n")) { $c = ($l -split '//', 2)[0]; foreach ($m in [regex]::Matches($c, ($script:CgRxAuto -f [regex]::Escape($K)))) { $v = $m.Groups[2].Value } }; $v
}
function Set-CgAuto([string]$T, [string]$K, [string]$V) {
    $rx = New-Object regex ($script:CgRxAuto -f [regex]::Escape($K))
    [regex]::Replace($T, '[^\r\n]+', { param($l) $s = $l.Value; $i = $s.IndexOf('//'); $c = if ($i -ge 0) { $s.Substring(0, $i) } else { $s }; $r = if ($i -ge 0) { $s.Substring($i) } else { '' }
        $rx.Replace($c, { param($m) $m.Groups[1].Value + $V + $m.Groups[3].Value }) + $r })
}
# Lógica das opções. T: 'b' = liga/desliga, 's' = escolha. O valor na tela é sempre texto: '1'/'0' ou o valor da escolha.
function ConvertTo-CgTela($O, [string]$Bruto) {
    if ($O.T -eq 'b') { $l = $Bruto -match '^(?i)(true|[1-9]\d*)$'; if ($O.Inv) { $l = -not $l }; if ($l) { '1' } else { '0' } }
    else { foreach ($x in $O.Ops) { $a = 0.0; $b = 0.0; $ic = [Globalization.CultureInfo]::InvariantCulture; if ([double]::TryParse($x[1], 'Float', $ic, [ref]$a) -and [double]::TryParse($Bruto, 'Float', $ic, [ref]$b) -and [math]::Abs($a - $b) -lt 0.0005) { return [string]$x[1] } }; $Bruto }
}
function ConvertTo-CgBruto($O, [string]$Tela, [string]$Atual) {
    if ($O.T -ne 'b') { return $Tela }
    $l = $Tela -eq '1'; if ($O.Inv) { $l = -not $l }
    if ($Atual -match '^(?i)(true|false)$') { if ($l) { 'true' } else { 'false' } } elseif ($l) { if ($O.Lig) { [string]$O.Lig } else { '1' } } else { '0' }
}
# D, E, Q = Desempenho, Equilibrado, Qualidade. Sem valor = a predefinição não mexe.
$script:CgDota = @(
    @{ K = 'dota_portrait_animate'; N = 'Retrato animado'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'r_deferred_additive_pass'; N = 'Passe de luz aditivo'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'r_deferred_simple_light'; N = 'Iluminação do mundo'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'r_ssao'; N = 'Oclusão de ambiente'; T = 'b'; D = '0'; E = '0'; Q = '1' }
    @{ K = 'r_dota_normal_maps'; N = 'Mapas de normais'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'r_dota_allow_parallax_mapping'; N = 'Paralaxe no solo'; T = 'b'; D = '0'; E = '1'; Q = '1' }
    @{ K = 'dota_ambient_creatures'; N = 'Criaturas do ambiente'; T = 'b'; D = '0'; E = '1'; Q = '1' }
    @{ K = 'dota_ambient_cloth'; N = 'Simulação de tecido'; T = 'b'; D = '0'; E = '1'; Q = '1' }
    @{ K = 'r_grass_quality'; N = 'Grama'; T = 'b'; Lig = '2'; D = '0'; E = '1'; Q = '1' }
    @{ K = 'r_dota_fxaa'; N = 'Antisserrilhado'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'r_deferred_specular'; N = 'Especular'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'r_deferred_specular_bloom'; N = 'Bloom de iluminação e especular'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'dota_cheap_water'; N = 'Água de alta qualidade'; T = 'b'; Inv = $true; Auto = $true; D = '0'; E = '0'; Q = '1' }
    @{ K = 'r_deferred_height_fog'; N = 'Névoa / Cáustica atmosférica'; T = 'b'; D = '0'; E = '1'; Q = '1' }
    @{ K = 'r_dashboard_render_quality'; N = 'Painel de alta qualidade'; T = 'b'; E = '1'; Q = '1' }
    @{ K = 'mat_vsync'; N = 'Sincronização vertical'; T = 'b'; Auto = $true }
    @{ K = 'r_dota_allow_wind_on_trees'; N = 'Vento nas árvores'; T = 'b'; D = '0'; E = '1'; Q = '1' }
    @{ K = 'r_texture_stream_mip_bias'; N = 'Texturas'; T = 's'; Ops = @(@('Baixa', '2'), @('Média', '1'), @('Alta', '0')); E = '0'; Q = '0' }
    @{ K = 'cl_particle_fallback_base'; N = 'Efeitos'; T = 's'; Ops = @(@('Baixa', '4'), @('Média', '2'), @('Alta', '0')); E = '0'; Q = '0' }
    @{ K = 'cl_globallight_shadow_mode'; N = 'Sombras'; T = 's'; Auto = $true; Ops = @(@('Desativada', '0'), @('Média', '1'), @('Alta', '2'), @('Ultra', '3')); D = '0'; E = '1'; Q = '3' }
    @{ K = 'mat_viewportscale'; N = 'Renderização do jogo'; T = 's'; Ops = @(@('70%', '0.7'), @('85%', '0.85'), @('100%', '1')); E = '1'; Q = '1' }
    # só o 1 foi visto no jogo; os outros valores aparecem como estão, mas o ROdin não oferece
    @{ K = 'r_low_latency'; N = 'NVIDIA Reflex'; T = 's'; Ops = @(, @('Ativado', '1')) }
    @{ K = 'fps_max'; A = 'conv'; N = 'Limite de FPS'; T = 's'; Auto = $true; Ops = @(@('60', '60'), @('120', '120'), @('144', '144'), @('240', '240')) }
)
# $T = textos dos arquivos: video, conv, auto. Devolve as opções que existem neste PC, com o valor de hoje.
function Get-CgItens($Lista, $T) {
    foreach ($o in $Lista) {
        $a = if ($o.A) { $o.A } else { 'video' }; $k = if ($a -eq 'video') { "setting.$($o.K)" } else { $o.K }
        $b = if ($T[$a]) { Get-CgVdf $T[$a] $k } else { $null }; $au = if ($o.Auto -and $T.auto) { Get-CgAuto $T.auto $o.K } else { $null }
        if ($null -eq $b) { continue }
        $h = ConvertTo-CgTela $o $(if ($null -ne $au) { $au } else { $b }); $x = $o.Clone(); $x.Arq = $a; $x.Chave = $k; $x.Bruto = $b; $x.NoAuto = $au; $x.Hoje = $h
        if ($o.T -eq 's' -and -not @($o.Ops | Where-Object { $_[1] -eq $h }).Count) { $n = 0.0; $r = if ($o.K -eq 'mat_viewportscale' -and [double]::TryParse($h, 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { "$([int](100 * $n))%" } elseif ($o.K -eq 'r_low_latency') { "valor $h" } elseif ($h -match '^\d+$') { $h } else { "valor $h" }; $x.Ops = @($o.Ops) + , @($r, $h); if ($o.K -eq 'fps_max') { $x.Ops = @($x.Ops | Sort-Object { [double]($_[1]) }) } }
        $x
    }
}
function Get-CgPre($Itens, [string]$P) { $n = @{}; foreach ($i in $Itens) { $n[$i.K] = if ($P -and $null -ne $i[$P]) { [string]$i[$P] } else { $i.Hoje } }; $n }
function Get-CgMudancas($Itens, $Novo) { @($Itens | Where-Object { $null -ne $Novo[$_.K] -and "$($Novo[$_.K])" -ne "$($_.Hoje)" }) }
function Get-CgNome($I, [string]$V) { if ($I.T -eq 'b') { if ($V -eq '1') { 'Ligado' } else { 'Desligado' } } else { $o = @($I.Ops | Where-Object { $_[1] -eq $V })[0]; if ($o) { $o[0] } else { $V } } }
# Aplica nos textos e devolve os novos, com o que mudou para o Desfazer. $M = @{ K; Arq; Chave; Bruto; Auto }
function Edit-CgTextos($T, $M) {
    $n = $T.Clone(); $volta = @()
    foreach ($x in $M) {
        $a = Get-CgVdf $n[$x.Arq] $x.Chave; if ($null -eq $a) { throw "não achei a opção $($x.Chave)" }
        $au = if ($null -ne $x.Auto -and $n.auto) { Get-CgAuto $n.auto $x.K } else { $null }
        $volta += @{ K = $x.K; Arq = $x.Arq; Chave = $x.Chave; Bruto = $a; Auto = $au }
        $n[$x.Arq] = Set-CgVdf $n[$x.Arq] $x.Chave $x.Bruto; if ($null -ne $au) { $n.auto = Set-CgAuto $n.auto $x.K $x.Auto }
    }
    @{ T = $n; Volta = $volta }
}
# >>> config-jogo-fim

# ---------------------------------------------------------------- Fichas dos jogos
function Get-CgSteam { try { ((Get-ItemProperty 'HKCU:\Software\Valve\Steam' -EA Stop).SteamPath) -replace '/', '\' } catch { $null } }
function Get-CgFicha($j) {
    if ("$($j.Fonte)" -ne 'Steam' -or "$($j.AppId)" -ne '570') { return $null }
    $sp = Get-CgSteam; if (-not $sp) { return @{ Erro = 'não achei a pasta da Steam' } }
    # com mais de uma conta no PC, vale a que jogou por último
    $v = @(Get-ChildItem -Path (Join-Path $sp 'userdata\*\570\local\cfg\video.txt') -File -EA SilentlyContinue | Sort-Object LastWriteTime -Descending)[0]
    if (-not $v) { return @{ Erro = 'o Dota 2 ainda não gravou as opções de vídeo. Abra o jogo uma vez, entre em Configurações › Vídeo e feche' } }
    $c = Split-Path $v.FullName
    @{ Jogo = 'Dota 2'; Proc = 'dota2'; Lista = $script:CgDota; Raiz = @{ video = $sp; conv = $sp; auto = "$($j.Dir)" }; Arqs = @{ video = $v.FullName; conv = (Join-Path $c 'machine_convars.vcfg'); auto = (Join-Path $j.Dir 'game\dota\cfg\autoexec.cfg') } }
}
function Read-CgFicha($f) { $t = @{}; foreach ($k in $f.Arqs.Keys) { if (Test-Path -LiteralPath $f.Arqs[$k] -PathType Leaf) { $t[$k] = Read-CgArq $f.Arqs[$k] } }; $t }
function Test-CgAberto($f) { [bool]@(Get-Process -Name $f.Proc -EA SilentlyContinue).Count }
# Grava (jogo fechado, arquivo dentro da pasta certa e sem desvio), guarda a cópia e confere lendo de novo. Se algo falhar no meio, devolve tudo.
function Save-CgFicha($f, $M) {
    if (Test-CgAberto $f) { throw "o $($f.Jogo) está aberto. Feche o jogo e tente de novo" }
    $t = Read-CgFicha $f; $r = Edit-CgTextos $t $M; $mud = @($t.Keys | Where-Object { $r.T[$_] -cne $t[$_] }); $l1 = [Text.Encoding]::GetEncoding(28591)
    $dir = Join-Path $DataDir "jogos-cfg\$($f.Proc)-$(Get-Date -Format 'yyyyMMdd-HHmmss')"; New-Item -ItemType Directory -Force -Path $dir -EA Stop | Out-Null
    foreach ($k in $mud) { if (-not (Test-TorDentro $f.Raiz[$k] $f.Arqs[$k])) { throw "o arquivo $(Split-Path $f.Arqs[$k] -Leaf) está num desvio de pasta; não mexi" }; if ((Get-Item -LiteralPath $f.Arqs[$k] -Force).IsReadOnly) { throw "o arquivo $(Split-Path $f.Arqs[$k] -Leaf) está como somente leitura; não mexi" }; [IO.File]::WriteAllText((Join-Path $dir (Split-Path $f.Arqs[$k] -Leaf)), $t[$k], $l1) }
    $feito = @()
    try {
        foreach ($k in $mud) { $feito += $k; [IO.File]::WriteAllText($f.Arqs[$k], $r.T[$k], $l1) }
        $d = Read-CgFicha $f; foreach ($k in $mud) { if ($d[$k] -cne $r.T[$k]) { throw "o arquivo $(Split-Path $f.Arqs[$k] -Leaf) não ficou como deveria" } }
    } catch { $e = $_; foreach ($k in $feito) { try { [IO.File]::WriteAllText($f.Arqs[$k], $t[$k], $l1) } catch { Log "Não consegui devolver $($f.Arqs[$k]). A cópia está em $dir." } }; throw $e }
    @(Get-ChildItem -LiteralPath (Join-Path $DataDir 'jogos-cfg') -Directory -Filter "$($f.Proc)-*" -EA SilentlyContinue | Sort-Object Name -Descending | Select-Object -Skip 20) | Remove-Item -Recurse -Force -EA SilentlyContinue
    , $r.Volta
}
function Undo-CfgJogo([string]$Ref) {
    $o = $Ref | ConvertFrom-Json; $j = Get-JogoTodos | Where-Object { $_.Id -eq $o.Id } | Select-Object -First 1; if (-not $j) { Show-Aviso 'Este jogo não está mais instalado.' 'Desfazer'; return $true }
    $f = Get-CgFicha $j; if (-not $f -or $f.Erro) { Show-Aviso "Não deu para desfazer: $($f.Erro)." 'Desfazer'; return $false }
    try { [void](Save-CgFicha $f @($o.V | ForEach-Object { @{ K = $_.K; Arq = $_.Arq; Chave = $_.Chave; Bruto = "$($_.Bruto)"; Auto = $_.Auto } })); Log "$($f.Jogo): opções do jogo voltaram ao que eram."; $script:CgE = $null; $true } catch { Show-Aviso "Não deu para desfazer: $($_.Exception.Message)." 'Desfazer'; $false }
}
# ---------------------------------------------------------------- Tela
function Show-CgAba($j, $f) {
    $spJogo.Children.Clear(); $t = Read-CgFicha $f; $it = @(Get-CgItens $f.Lista $t)
    if (-not $it.Count) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT 'Não reconheci o arquivo de opções deste jogo. Pode ter mudado numa atualização. Não mexi em nada.' 14 '#F5B83D')); [void]$spJogo.Children.Add($c.B); return }
    if (-not $script:CgE -or $script:CgE.Id -ne $j.Id) { $script:CgE = @{ Id = $j.Id; Pre = 'hoje'; Novo = (Get-CgPre $it '') } }
    $script:CgE.F = $f; $script:CgE.It = $it; $mu = @(Get-CgMudancas $it $script:CgE.Novo); $ab = Test-CgAberto $f
    # predefinições
    $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = if ($spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 800) { 2 } else { 4 }
    foreach ($p in @(@('hoje', 'Como está hoje', 'O que está no jogo agora.', ''), @('D', 'Desempenho', 'Tira o que mais pesa e distrai na luta.', 'D'), @('E', 'Equilibrado', 'Bonito, sem o que pesa à toa.', 'E'), @('Q', 'Qualidade', 'O visual todo no máximo.', 'Q'))) {
        $on = $script:CgE.Pre -eq $p[0]; $c = New-CjCartao; $c.B.Padding = '16,11'; $c.B.Cursor = 'Hand'; $c.B.Tag = @($p[0], $p[3]); if ($on) { $c.B.BorderBrush = Brush $AccentHex; $c.B.BorderThickness = 2; $c.B.Padding = '15,10' }
        [void]$c.S.Children.Add((New-CjT $p[1] 15 $(if ($on) { $AccentHex } else { '#FFFFFF' }) 'SemiBold')); [void]$c.S.Children.Add((New-CjT $p[2] 12.5 '#9A9AA5'))
        $c.B.Add_MouseLeftButtonUp({ param($s) $script:CgE.Pre = $s.Tag[0]; $script:CgE.Novo = Get-CgPre $script:CgE.It $s.Tag[1]; Show-CgAba $script:JogoSel $script:CgE.F }); [void]$ug.Children.Add($c.B) }
    [void]$spJogo.Children.Add($ug)
    $c = New-CjCartao; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT 'Opções de vídeo do jogo' 16 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT 'Lidas do arquivo do jogo agora. Em amarelo, o que vai mudar.' 13 '#9A9AA5'))
    $se = if ($mu.Count) { New-CjSelo "$(if ($script:CgE.Pre -eq 'meu') { 'do seu jeito · ' })$($mu.Count) mudança$(if ($mu.Count -gt 1) { 's' })" 'aviso' } else { New-CjSelo 'igual ao jogo' 'neutro' }; $d = New-CjLado $s $se; $d.Margin = '0,0,0,8'; [void]$c.S.Children.Add($d)
    $col = if ($spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 700) { 1 } else { 2 }
    foreach ($tp in 'b', 's') {
        $l = @($it | Where-Object { $_.T -eq $tp }); $g = New-Object Windows.Controls.Grid; $met = [math]::Ceiling($l.Count / $col); for ($k = 0; $k -lt $col; $k++) { $cd = New-Object Windows.Controls.ColumnDefinition; $g.ColumnDefinitions.Add($cd); $q = New-Object Windows.Controls.StackPanel; $q.Margin = $(if ($col -eq 1) { '0' } elseif ($k) { '20,0,0,0' } else { '0,0,20,0' }); [Windows.Controls.Grid]::SetColumn($q, $k); [void]$g.Children.Add($q) }
        for ($n = 0; $n -lt $l.Count; $n++) {
            $i = $l[$n]; $v = "$($script:CgE.Novo[$i.K])"; $m = $v -ne $i.Hoje; $tx = New-CjT $i.N 13.5 $(if ($m) { '#F5B83D' } else { '#FFFFFF' }) $(if ($m) { 'SemiBold' } else { 'Normal' }); $tx.VerticalAlignment = 'Center'; if ($m) { $tx.ToolTip = "Hoje: $(Get-CgNome $i $i.Hoje)" }
            if ($tp -eq 'b') { $w = New-Object Windows.Controls.CheckBox; $w.Style = $win.FindResource('Switch'); $w.IsChecked = $v -eq '1'; $w.Tag = $i.K; $w.Margin = '0'; $w.VerticalAlignment = 'Center'; $w.Add_Click({ param($s) $script:CgE.Novo[[string]$s.Tag] = $(if ($s.IsChecked) { '1' } else { '0' }); $script:CgE.Pre = 'meu'; Show-CgAba $script:JogoSel $script:CgE.F }) }
            else { $w = New-Object Windows.Controls.ComboBox; $w.Width = 150; $w.Tag = $i.K; foreach ($o in $i.Ops) { $ci = New-Object Windows.Controls.ComboBoxItem; $ci.Content = $o[0]; $ci.Tag = $o[1]; [void]$w.Items.Add($ci); if ($o[1] -eq $v) { $w.SelectedItem = $ci } }
                $w.Add_SelectionChanged({ param($s) if ($s.SelectedItem) { $script:CgE.Novo[[string]$s.Tag] = [string]$s.SelectedItem.Tag; $script:CgE.Pre = 'meu'; [void]$win.Dispatcher.BeginInvoke([Action]{ Show-CgAba $script:JogoSel $script:CgE.F }) } }) }
            $r = New-CjLado $tx $w; $r.Margin = '0,6,0,6'; [void]$g.Children[[math]::Floor($n / $met)].Children.Add($r)
        }
        if ($tp -eq 's') { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = Brush '#2A2A30'; $ln.Margin = '0,8,0,6'; [void]$c.S.Children.Add($ln) }; [void]$c.S.Children.Add($g)
    }
    $au = @($it | Where-Object { $null -ne $_.NoAuto }); if ($au.Count) { $x = New-CjT "Você tem um autoexec.cfg que manda mais que o menu em: $(($au | ForEach-Object { $_.N }) -join ', '). Ao mudar aqui, o ROdin atualiza os dois." 12.5 '#F5B83D'; $x.Margin = '0,8,0,0'; [void]$c.S.Children.Add($x) }
    $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = Brush '#2A2A30'; $ln.Margin = '0,12,0,12'; [void]$c.S.Children.Add($ln)
    $bs = New-Object Windows.Controls.StackPanel; $bs.Orientation = 'Horizontal'; $b1 = New-CjBtn 'Descartar' 'Ghost' $null { $script:CgE = $null; Show-CgAba $script:JogoSel (Get-CgFicha $script:JogoSel) }; $b1.Margin = '0,0,8,0'; $b1.IsEnabled = $mu.Count -gt 0; [void]$bs.Children.Add($b1)
    $b2 = New-CjBtn $(if ($mu.Count) { "Aplicar $($mu.Count) mudança$(if ($mu.Count -gt 1) { 's' })" } else { 'Aplicar' }) '' $null { Invoke-CgAplicar }; $b2.IsEnabled = $mu.Count -gt 0 -and -not $ab; [void]$bs.Children.Add($b2)
    $x = New-CjT $(if ($ab) { "O $($f.Jogo) está aberto. Feche o jogo para aplicar." } else { 'Vale na próxima vez que o jogo abrir. O que está hoje fica guardado para o Desfazer.' }) 13 $(if ($ab) { '#F5B83D' } else { '#9A9AA5' }); $x.VerticalAlignment = 'Center'; $x.Margin = '0,0,12,0'
    if ($ab) { $b3 = New-CjBtn 'Já fechei' 'Ghost' $null { Show-CgAba $script:JogoSel $script:CgE.F }; $b3.Margin = '0,0,8,0'; $bs.Children.Insert(0, $b3) }
    [void]$c.S.Children.Add((New-CjLado $x $bs)); [void]$spJogo.Children.Add($c.B)
    $x = New-CjT 'O ROdin muda só o arquivo de opções, o mesmo que o menu do jogo grava. Não toca na memória nem nos programas do jogo. Uma atualização do jogo pode voltar alguma opção.' 12.5 '#9A9AA5'; $x.Margin = '0,0,12,8'; [void]$spJogo.Children.Add($x)
}
function Invoke-CgAplicar {
    $e = $script:CgE; $f = $e.F; $it = @(Get-CgItens $f.Lista (Read-CgFicha $f)); $mu = @(Get-CgMudancas $it $e.Novo); if (-not $mu.Count) { return }
    $tx = ($mu | ForEach-Object { "• $($_.N): $(Get-CgNome $_ $_.Hoje) → $(Get-CgNome $_ $e.Novo[$_.K])" }) -join "`n"
    $na = @($mu | Where-Object { $null -ne $_.NoAuto } | ForEach-Object { $_.N }); if ($na.Count) { $tx += "`n`nTambém muda no seu autoexec.cfg: $($na -join ', ')." }
    if (-not (Confirm "$tx`n`nO valor de hoje fica na Central Desfazer." "Mudar $($mu.Count) $(if ($mu.Count -gt 1) { 'opções' } else { 'opção' }) no $($f.Jogo)?" 'Aplicar')) { return }
    $m = @($mu | ForEach-Object { $n = "$($e.Novo[$_.K])"; @{ K = $_.K; Arq = $_.Arq; Chave = $_.Chave; Bruto = (ConvertTo-CgBruto $_ $n $_.Bruto); Auto = $(if ($null -ne $_.NoAuto) { ConvertTo-CgBruto $_ $n $_.NoAuto }) } })
    try {
        $v = Save-CgFicha $f $m; $ref = ConvertTo-Json -InputObject @{ Id = $e.Id; V = @($v) } -Depth 5 -Compress
        Add-Mudanca 'Jogos' "$($f.Jogo): $($mu.Count) $(if ($mu.Count -gt 1) { 'opções' } else { 'opção' }) de vídeo" "$(($mu | Select-Object -First 3 | ForEach-Object { "$($_.N) $((Get-CgNome $_ $_.Hoje).ToLower())" }) -join ', ')$(if ($mu.Count -gt 3) { '...' })" $(switch ($e.Pre) { 'D' { 'Desempenho' } 'E' { 'Equilibrado' } 'Q' { 'Qualidade' } default { 'do seu jeito' } }) 'cfgjogo' $ref
        Log "$($f.Jogo): $($mu.Count) opção(ões) mudada(s) e conferida(s)."; $script:CgE = $null; Show-CgAba $script:JogoSel (Get-CgFicha $script:JogoSel); Show-Aviso "Pronto. Conferi o arquivo e as $($mu.Count) mudanças estão lá. Valem na próxima vez que o $($f.Jogo) abrir." $f.Jogo
    } catch { Show-Aviso "Não mudei nada: $($_.Exception.Message)." $f.Jogo; Show-CgAba $script:JogoSel $f }
}

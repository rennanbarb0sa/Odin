# ROdin - configurar o jogo por dentro: lê e muda o arquivo de opções que o próprio menu do jogo grava.
# Só com o jogo fechado, só as opções conhecidas, com cópia, conferência depois de gravar e Desfazer. Não toca na memória nem nos programas do jogo.
# Cada jogo tem uma ficha (Get-CgFicha*). Dota 2 na 1.2.33, MW4 na 1.2.34.

# >>> config-jogo
# Os arquivos são lidos e gravados byte a byte (Latin-1), para não mudar acentos, codificação nem fim de linha
function Read-CgArq([string]$P) { [IO.File]::ReadAllText($P, [Text.Encoding]::GetEncoding(28591)) }
# "chave"  "valor" (formato da Valve)
function Get-CgVdf([string]$T, [string]$K) { $m = [regex]::Matches($T, '(?m)^\s*"' + [regex]::Escape($K) + '"[ \t]+"([^"\r\n]*)"'); if ($m.Count -eq 1) { $m[0].Groups[1].Value } else { $null } }
function Set-CgVdf([string]$T, [string]$K, [string]$V) {
    $rx = New-Object regex ('(?m)^(\s*"' + [regex]::Escape($K) + '"[ \t]+")([^"\r\n]*)(")'); if ($rx.Matches($T).Count -ne 1) { throw "não achei a opção $K no arquivo do jogo" }
    $rx.Replace($T, { param($m) $m.Groups[1].Value + $V + $m.Groups[3].Value }, 1)
}
# Call of Duty: Chave@0;123;456 = valor // one of a, b   ou   // 30 to 300. O próprio arquivo diz o que aceita, e o ROdin não grava fora disso.
$script:CgRxCod = '(?m)^({0}(?:;\d+)*[ \t]*=[ \t]*)([^\r\n]*?)([ \t]*(?://[^\r\n]*)?\r?)$'
function Get-CgCodLinha([string]$T, [string]$K) { $m = [regex]::Matches($T, ($script:CgRxCod -f [regex]::Escape($K))); if ($m.Count -eq 1) { $m[0] } else { $null } }
function Get-CgCod([string]$T, [string]$K) { $m = Get-CgCodLinha $T $K; if ($m) { $m.Groups[2].Value } else { $null } }
function Test-CgCodVal([string]$Nota, [string]$V) {
    if ($Nota -match '//\s*one of (.+?)\s*$') { return @($Matches[1] -split ',\s*') -ccontains $V }
    if ($Nota -match '//\s*(-?[\d.]+) to (-?[\d.]+)\s*$') { $ic = [Globalization.CultureInfo]::InvariantCulture; $a = [double]::Parse($Matches[1], $ic); $b = [double]::Parse($Matches[2], $ic); $n = 0.0; return ([double]::TryParse($V, 'Float', $ic, [ref]$n) -and $n -ge $a -and $n -le $b) }
    $null
}
function Set-CgCod([string]$T, [string]$K, [string]$V) {
    $m = Get-CgCodLinha $T $K; if (-not $m) { throw "não achei a opção $K no arquivo do jogo" }
    $o = Test-CgCodVal $m.Groups[3].Value $V; if ($o -eq $false) { throw "o jogo não aceita '$V' em $K" }; if ($null -eq $o -and $m.Groups[2].Value -match '^(true|false)$' -and $V -notmatch '^(true|false)$') { throw "o jogo não aceita '$V' em $K" }
    $g = $m.Groups[2]; $T.Substring(0, $g.Index) + $V + $T.Substring($g.Index + $g.Length)
}
function Get-CgVal([string]$A, [string]$T, [string]$K) { if ($A -in 'cod', 'perfil') { Get-CgCod $T $K } else { Get-CgVdf $T $K } }
function Set-CgVal([string]$A, [string]$T, [string]$K, [string]$V) { if ($A -in 'cod', 'perfil') { Set-CgCod $T $K $V } else { Set-CgVdf $T $K $V } }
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
# Nomes, grupos (G) e ordem iguais aos do menu do MW4 em português, conferidos com fotos do jogo em 26/12/2026; X = explicação simples.
# Níveis ainda não vistos no menu: os outros do filtro anisotrópico (2x, 4x, 16x), dos detalhes, da física e da água; as escolhas que aparecem são só as que o arquivo do jogo diz aceitar
$script:CgMw4 = @(
    @{ A = 'cod'; K = 'NvidiaReflex'; G = 'Tela'; N = 'NVIDIA Reflex - Baixa latência'; X = 'Responde mais rápido ao mouse'; T = 's'; Ops = @(@('Desligado', 'Disabled'), @('Ligado', 'Enabled'), @('Ligado + Boost', 'Enabled + boost')); D = 'Enabled + boost'; E = 'Enabled'; Q = 'Enabled'; Se = @('GPUName@0', 'NVIDIA') }
    @{ A = 'cod'; K = 'VSync'; G = 'Tela'; N = 'V-Sync (jogabilidade)'; X = 'Evita imagem cortada, mas atrasa o controle'; T = 's'; Ops = @(@('Desligado', 'disabled'), @('100%', '100%'), @('50%', '50%')); D = 'disabled' }
    @{ A = 'cod'; K = 'CapFps'; G = 'Tela'; N = 'Limite personalizado de taxa de quadros'; X = 'Ligado aqui é Personalizado no jogo'; T = 'b' }
    @{ A = 'cod'; K = 'MaxFpsInGame'; G = 'Tela'; N = 'Limite personalizado de taxa de quadros do jogo'; X = 'Quantos FPS no máximo. Fica em Exibir mais'; T = 's'; Ops = @(@('60', '60'), @('120', '120'), @('144', '144'), @('165', '165'), @('180', '180'), @('240', '240'), @('300', '300')); Num = $true }
    @{ A = 'cod'; K = 'DLSSFrameGeneration'; G = 'Qualidade'; N = 'Geração de Quadros'; X = 'Cria quadros extras; o controle não responde mais rápido'; T = 's'; Larg = 236; Ops = @(@('Desligado', '0'), @('NVIDIA DLSS Frame Generation', '1'), @('AMD FSR Frame Generation', 'fsr'), @('Intel XeSS Frame Generation', 'xess'))
        # uma escolha no menu, três chaves no arquivo. O '1' continua sendo o DLSS, para valer nas configurações já salvas
        Uma = @(@('1', 'DLSSFrameGeneration'), @('fsr', 'FSRFrameInterpolation'), @('xess', 'IntelXeFG')); SeOp = @('1', 'GPUName@0', 'NVIDIA') }
    @{ A = 'cod'; K = 'DLSSPerfModeMP'; G = 'Qualidade'; N = 'Predefinições de NVIDIA DLSS'; X = 'Em Técnica de Escalonamento, dentro de Exibir mais'; T = 's'; Ops = @(@('Ultra desempenho', 'Ultra Performance'), @('Desempenho', 'Maximum Performance'), @('Equilibrado', 'Balanced'), @('Qualidade', 'Maximum Quality'), @('DLAA (nativo)', 'Native Resolution')); D = 'Maximum Quality'; E = 'Maximum Quality'; Q = 'Native Resolution'; Se = @('AATechniquePreferredMP@0', '^DLSS$') }
    @{ A = 'cod'; K = 'VRS'; G = 'Qualidade'; N = 'Sombreamento de taxa variável'; X = 'Poupa a placa onde não se nota'; T = 'b'; D = '1'; E = '1' }
    @{ A = 'cod'; K = 'MotionBlur'; G = 'Qualidade'; N = 'Perda de foco por movimento do mundo'; X = 'Borra a tela quando você vira'; T = 's'; Ops = @(@('Desligado', 'Off'), @('Apenas Cenas', 'Cinematic Only'), @('Ligado', 'On')) }
    @{ A = 'cod'; K = 'WeaponMotionBlur'; G = 'Qualidade'; N = 'Perda de foco por movimento da arma'; X = 'Borra a arma ao mexer'; T = 'b'; D = '0'; E = '0' }
    @{ A = 'cod'; K = 'DofEnable'; G = 'Qualidade'; N = 'Profundidade de campo de mundo'; X = 'Borra o fundo'; T = 's'; Ops = @(@('Desligado', 'Off'), @('O jogo decide', 'Script'), @('Ligado', 'On')); D = 'Off' }
    @{ A = 'cod'; K = 'TextureQuality'; G = 'Detalhes e texturas'; N = 'Resolução de textura'; X = 'Nitidez; usa a memória da placa'; T = 's'; Ops = @(@('Muito baixo', '3'), @('Baixo', '2'), @('Normal', '1'), @('Alto', '0')); E = '1'; Q = '0' }
    @{ A = 'cod'; K = 'TextureFilter'; G = 'Detalhes e texturas'; N = 'Filtro de textura anisotrópico'; X = 'Nitidez do chão ao longe'; T = 's'; Ops = @(@('2x', 'aniso 2x'), @('4x', 'aniso 4x'), @('Alto (8x)', 'aniso 8x'), @('16x', 'aniso 16x')); D = 'aniso 8x'; E = 'aniso 16x'; Q = 'aniso 16x' }
    @{ A = 'cod'; K = 'ModelQuality'; G = 'Detalhes e texturas'; N = 'Qualidade dos detalhes'; X = 'Forma dos objetos'; T = 's'; Ops = @(@('Baixo', 'Low Quality'), @('Normal', 'Medium Quality'), @('Alto', 'High Quality')); D = 'Medium Quality'; E = 'Medium Quality'; Q = 'High Quality' }
    @{ A = 'cod'; K = 'ParticleQuality'; G = 'Detalhes e texturas'; N = 'Resolução de partículas'; X = 'Fumaça, fogo e explosões'; T = 's'; Ops = @(@('Muito baixo', 'very low'), @('Baixo', 'low'), @('Médio', 'medium'), @('Alto', 'high')); D = 'very low'; E = 'medium'; Q = 'high' }
    @{ A = 'cod'; K = 'BulletImpacts'; G = 'Detalhes e texturas'; N = 'Impactos de munições'; X = 'Buracos de bala nas paredes'; T = 'b'; E = '1'; Q = '1' }
    @{ A = 'cod'; K = 'PersistentDamageLayer'; G = 'Detalhes e texturas'; N = 'Efeitos persistentes'; X = 'Marcas que não somem'; T = 'b'; E = '1'; Q = '1' }
    @{ A = 'cod'; K = 'ShaderQuality'; G = 'Detalhes e texturas'; N = 'Qualidade do shader'; X = 'Material das superfícies'; T = 's'; Ops = @(@('Baixo', 'Low'), @('Médio', 'Medium'), @('Padrão (alto)', 'Default')); D = 'Low'; E = 'Medium'; Q = 'Default' }
    @{ A = 'cod'; K = 'ShadingQuality'; G = 'Detalhes e texturas'; N = 'Qualidade da Superfície'; X = 'Luz nas superfícies'; T = 's'; Ops = @(@('Baixo', 'Low'), @('Alto', 'High')); D = 'Low'; E = 'High'; Q = 'High' }
    @{ A = 'cod'; K = 'ShadowQuality'; G = 'Sombra e iluminação'; N = 'Qualidade das sombras'; X = 'Pesa bastante'; T = 's'; Ops = @(@('Muito baixo', 'Very_Low'), @('Baixo', 'Low'), @('Médio', 'Medium'), @('Alto', 'High'), @('Ultra', 'Very_High')); D = 'Very_Low'; E = 'Medium'; Q = 'Very_High' }
    @{ A = 'cod'; K = 'ShadowFilteringQuality'; G = 'Sombra e iluminação'; N = 'Qualidade da Filtragem de Sombras'; X = 'Suaviza a borda das sombras'; T = 's'; Ops = @(@('Baixo', 'Low'), @('Médio', 'Medium'), @('Alto', 'High')); D = 'Low'; E = 'Medium'; Q = 'High' }
    @{ A = 'cod'; K = 'ScreenSpaceShadowQuality'; G = 'Sombra e iluminação'; N = 'Sombras de espaço na tela'; X = 'Sombras pequenas, perto dos objetos'; T = 's'; Ops = @(@('Desligado', 'Off'), @('Baixo', 'Low'), @('Alto', 'High')); D = 'Off'; E = 'Low'; Q = 'High' }
    @{ A = 'cod'; K = 'AmbientLightingQuality'; G = 'Sombra e iluminação'; N = 'Oclusão e Iluminação de Espaço de Tela'; X = 'Sombra nos cantos'; T = 's'; Ops = @(@('Desligado', 'Off'), @('Baixo', 'Low'), @('Médio', 'Medium'), @('Alto', 'High'), @('Ultra', 'Ultra')); D = 'Off'; E = 'Medium'; Q = 'Ultra' }
    @{ A = 'cod'; K = 'SSRQuality'; G = 'Sombra e iluminação'; N = 'Reflexos de tela'; X = 'Reflexo no chão e no vidro'; T = 's'; Ops = @(@('Desligado', 'Off'), @('Baixo', 'Low'), @('Médio', 'Medium'), @('Alto', 'High')); D = 'Off'; E = 'Low'; Q = 'High' }
    @{ A = 'cod'; K = 'TerrainQuality'; G = 'Ambiente'; N = 'Qualidade do Terreno'; X = 'Detalhe do chão'; T = 's'; Ops = @(@('Muito baixo', 'Very Low'), @('Baixo', 'Low'), @('Médio', 'Medium'), @('Alto', 'High'), @('Ultra', 'Very High')); D = 'Medium'; E = 'Medium'; Q = 'Very High' }
    @{ A = 'cod'; K = 'VolumetricQuality'; G = 'Ambiente'; N = 'Qualidade volumétrica'; X = 'Névoa, fumaça e luz no ar'; T = 's'; Ops = @(@('Baixo', 'QUALITY_LOW'), @('Médio', 'QUALITY_MEDIUM'), @('Alto', 'QUALITY_HIGH'), @('Ultra', 'QUALITY_VERYHIGH')); D = 'QUALITY_LOW'; E = 'QUALITY_MEDIUM'; Q = 'QUALITY_VERYHIGH' }
    @{ A = 'cod'; K = 'DeferredPhysics'; G = 'Ambiente'; N = 'Qualidade da física de adiamento'; X = 'Pedaços voando nas explosões'; T = 's'; Ops = @(@('Desligado', 'Low Quality'), @('Médio', 'Medium Quality'), @('Alto', 'High Quality')); D = 'Low Quality'; E = 'Medium Quality'; Q = 'High Quality' }
    @{ A = 'cod'; K = 'WeatherGridVolumesQuality'; G = 'Ambiente'; N = 'Qualidade dos volumes de grade climática'; X = 'Chuva, neve e neblina do mapa'; T = 's'; Ops = @(@('Desligado', 'Off'), @('Baixo', 'Low'), @('Médio', 'Medium'), @('Alto', 'High'), @('Ultra', 'Ultra')); D = 'Off'; E = 'Medium'; Q = 'Ultra' }
    @{ A = 'cod'; K = 'WaterCausticsMode'; G = 'Ambiente'; N = 'Qualidade da água'; X = 'Luz e reflexo da água'; T = 's'; Ops = @(@('Desligado', 'Off'), @('Baixo', 'Low Quality'), @('Alto', 'High Quality')); D = 'Off'; E = 'Low Quality'; Q = 'High Quality' }
    @{ A = 'cod'; K = 'Tessellation'; G = 'Só no arquivo do jogo'; N = 'Tesselação'; X = 'Relevo do chão e das paredes'; T = 's'; Ops = @(@('Desligado', '0_Off'), @('Só perto', '1_Near'), @('Tudo', '2_All')); D = '0_Off'; E = '1_Near'; Q = '2_All' }
    @{ A = 'cod'; K = 'WaterWaveWetness'; G = 'Só no arquivo do jogo'; N = 'Chão molhado pela água'; X = 'Molha o que a onda encosta'; T = 'b'; D = '0'; E = '1'; Q = '1' }
    @{ A = 'cod'; K = 'ShowFPSCounter'; G = 'Só no arquivo do jogo'; N = 'Contador de FPS do jogo'; X = 'Mostra o FPS num canto'; T = 'b' }
)
# $T = textos dos arquivos: video, conv, auto (Dota 2) ou cod. Devolve as opções que existem neste PC, com o valor de hoje.
function Get-CgItens($Lista, $T) {
    foreach ($o in $Lista) {
        $a = if ($o.A) { $o.A } else { 'video' }; $k = if ($a -eq 'video') { "setting.$($o.K)" } else { $o.K }
        if ($a -eq 'cod') { $x = Get-CgItemCod $o $T.cod; if ($x) { $x }; continue }
        $b = if ($T[$a]) { Get-CgVdf $T[$a] $k } else { $null }; $au = if ($o.Auto -and $T.auto) { Get-CgAuto $T.auto $o.K } else { $null }
        if ($null -eq $b) { continue }
        $h = ConvertTo-CgTela $o $(if ($null -ne $au) { $au } else { $b }); $x = $o.Clone(); $x.Arq = $a; $x.Chave = $k; $x.Bruto = $b; $x.Par = @(, @{ Chave = $k; Bruto = $b }); $x.NoAuto = $au; $x.Hoje = $h
        if ($o.T -eq 's' -and -not @($o.Ops | Where-Object { $_[1] -eq $h }).Count) { $n = 0.0; $r = if ($o.K -eq 'mat_viewportscale' -and [double]::TryParse($h, 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { "$([int](100 * $n))%" } elseif ($o.K -eq 'r_low_latency') { "valor $h" } elseif ($h -match '^\d+$') { $h } else { "valor $h" }; $x.Ops = @($o.Ops) + , @($r, $h); if ($o.K -eq 'fps_max') { $x.Ops = @($x.Ops | Sort-Object { [double]($_[1]) }) } }
        $x
    }
}
# No Call of Duty a mesma opção pode ter duas linhas (@0 e @1): lê a primeira e muda as duas
# Uma escolha guardada em várias chaves de liga/desliga: no máximo uma fica ligada
function Get-CgItemUma($o, [string]$T) {
    $par = @(foreach ($u in $o.Uma) { $k = "$($u[1])@0"; $b = Get-CgCod $T $k; if ($b -match '^(true|false)$') { @{ Chave = $k; Bruto = $b; Val = $u[0] } } }); if (-not $par.Count) { return }
    $h = '0'; foreach ($p in $par) { if ($p.Bruto -eq 'true') { $h = $p.Val; break } }; $tem = @($par | ForEach-Object { $_.Val }); $nao = if ($o.SeOp -and "$(Get-CgCod $T $o.SeOp[1])" -notmatch $o.SeOp[2]) { $o.SeOp[0] } else { '' }
    $x = $o.Clone(); $x.Arq = 'cod'; $x.Chave = $par[0].Chave; $x.Bruto = $par[0].Bruto; $x.Par = $par; $x.NoAuto = $null; $x.Hoje = $h; $x.Ops = @($o.Ops | Where-Object { $_[1] -eq '0' -or ($_[1] -in $tem -and ($_[1] -ne $nao -or $_[1] -eq $h)) }); $x
}
function Get-CgItemCod($o, [string]$T) {
    if (-not $T) { return }; if ($o.Uma) { return (Get-CgItemUma $o $T) }; if ($o.Se) { if ("$(Get-CgCod $T $o.Se[0])" -notmatch $o.Se[1]) { return } }
    $par = @(foreach ($n in 0..3) { $l = Get-CgCodLinha $T "$($o.K)@$n"; if ($l) { @{ Chave = "$($o.K)@$n"; Bruto = $l.Groups[2].Value; Nota = $l.Groups[3].Value } } }); if (-not $par.Count) { return }
    $b = $par[0].Bruto; if ($o.T -eq 'b' -and @($par | Where-Object { $_.Bruto -notmatch '^(true|false)$' }).Count) { return }
    $h = ConvertTo-CgTela $o $b; $x = $o.Clone(); $x.Arq = 'cod'; $x.Chave = $par[0].Chave; $x.Bruto = $b; $x.Par = $par; $x.NoAuto = $null; $x.Hoje = $h
    if ($o.T -eq 's') {
        $x.Ops = @($o.Ops | Where-Object { $v = $_[1]; -not @($par | Where-Object { (Test-CgCodVal $_.Nota $v) -ne $true }).Count })
        if (-not @($x.Ops | Where-Object { $_[1] -ceq $h }).Count) { $x.Ops = @($x.Ops) + , @($h, $h); if ($o.Num) { $x.Ops = @($x.Ops | Sort-Object { [double]($_[1]) }) } }
        foreach ($p in 'D', 'E', 'Q') { $v = $x[$p]; if ($null -ne $v -and -not @($x.Ops | Where-Object { $_[1] -ceq $v }).Count) { $x.Remove($p) } }
    }
    $x
}
function Get-CgM($Mud, $Novo) { @(foreach ($i in $Mud) { $n = "$($Novo[$i.K])"; foreach ($p in $i.Par) { @{ K = $i.K; Arq = $i.Arq; Chave = $p.Chave; Bruto = $(if ($i.Uma) { if ($p.Val -eq $n) { 'true' } else { 'false' } } else { ConvertTo-CgBruto $i $n $p.Bruto }); Auto = $(if ($null -ne $i.NoAuto) { ConvertTo-CgBruto $i $n $i.NoAuto }) } } }) }
function Get-CgPre($Itens, [string]$P) { $n = @{}; foreach ($i in $Itens) { $n[$i.K] = if ($P -and $null -ne $i[$P]) { [string]$i[$P] } else { $i.Hoje } }; $n }
function Get-CgMudancas($Itens, $Novo) { @($Itens | Where-Object { $null -ne $Novo[$_.K] -and "$($Novo[$_.K])" -ne "$($_.Hoje)" }) }
function Get-CgNome($I, [string]$V) { if ($I.T -eq 'b') { if ($V -eq '1') { 'Ligado' } else { 'Desligado' } } else { $o = @($I.Ops | Where-Object { $_[1] -eq $V })[0]; if ($o) { $o[0] } else { $V } } }
# Aplica nos textos e devolve os novos, com o que mudou para o Desfazer. $M = @{ K; Arq; Chave; Bruto; Auto }
function Edit-CgTextos($T, $M) {
    $n = $T.Clone(); $volta = @()
    foreach ($x in $M) {
        $a = Get-CgVal $x.Arq $n[$x.Arq] $x.Chave; if ($null -eq $a) { throw "não achei a opção $($x.Chave)" }
        $au = if ($null -ne $x.Auto -and $n.auto) { Get-CgAuto $n.auto $x.K } else { $null }
        $volta += @{ K = $x.K; Arq = $x.Arq; Chave = $x.Chave; Bruto = $a; Auto = $au }
        $n[$x.Arq] = Set-CgVal $x.Arq $n[$x.Arq] $x.Chave $x.Bruto; if ($null -ne $au) { $n.auto = Set-CgAuto $n.auto $x.K $x.Auto }
    }
    @{ T = $n; Volta = $volta }
}
# >>> config-jogo-fim

# ---------------------------------------------------------------- Fichas dos jogos
function Get-CgSteam { try { ((Get-ItemProperty 'HKCU:\Software\Valve\Steam' -EA Stop).SteamPath) -replace '/', '\' } catch { $null } }
function Get-CgFicha($j) {
    if ("$($j.Nome)" -match 'Call of Duty|Warzone|Modern Warfare' -and "$(Split-Path "$(Get-PerfilExe $j)" -Leaf)" -eq 'cod.exe') {
        $r = @("$env:LOCALAPPDATA\Activision\Call of Duty", "$([Environment]::GetFolderPath('MyDocuments'))\Call of Duty")
        $v = @($r | ForEach-Object { Get-Item -LiteralPath "$_\players\s.1.0.cod26.txt" -EA SilentlyContinue } | Sort-Object LastWriteTime -Descending)[0]
        if (-not $v) { return $null }
        return @{ Jogo = 'MW4'; Proc = 'cod'; Procs = @('cod', '*-cod', 'bootstrapper'); Lista = $script:CgMw4; Raiz = @{ cod = (Split-Path (Split-Path $v.FullName)) }; Arqs = @{ cod = $v.FullName }; Sub = 'Opções do MW4 (cod.exe), lidas do arquivo do jogo agora. Em amarelo, o que vai mudar.' }
    }
    if ("$($j.Fonte)" -ne 'Steam' -or "$($j.AppId)" -ne '570') { return $null }
    $sp = Get-CgSteam; if (-not $sp) { return @{ Erro = 'não achei a pasta da Steam' } }
    # com mais de uma conta no PC, vale a que jogou por último
    $v = @(Get-ChildItem -Path (Join-Path $sp 'userdata\*\570\local\cfg\video.txt') -File -EA SilentlyContinue | Sort-Object LastWriteTime -Descending)[0]
    if (-not $v) { return @{ Erro = 'o Dota 2 ainda não gravou as opções de vídeo. Abra o jogo uma vez, entre em Configurações › Vídeo e feche' } }
    $c = Split-Path $v.FullName
    @{ Jogo = 'Dota 2'; Proc = 'dota2'; Lista = $script:CgDota; Raiz = @{ video = $sp; conv = $sp; auto = "$($j.Dir)" }; Arqs = @{ video = $v.FullName; conv = (Join-Path $c 'machine_convars.vcfg'); auto = (Join-Path $j.Dir 'game\dota\cfg\autoexec.cfg') } }
}
function Read-CgFicha($f) { $t = @{}; foreach ($k in $f.Arqs.Keys) { if (Test-Path -LiteralPath $f.Arqs[$k] -PathType Leaf) { $t[$k] = Read-CgArq $f.Arqs[$k] } }; $t }
function Test-CgAberto($f) { [bool]@(Get-Process -Name $(if ($f.Procs) { $f.Procs } else { $f.Proc }) -EA SilentlyContinue).Count }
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
    $f = if ($o.Au) { Get-AuFicha $j } else { Get-CgFicha $j }; if (-not $f -or $f.Erro) { Show-Aviso "Não deu para desfazer: $($f.Erro)." 'Desfazer'; return $false }
    try { [void](Save-CgFicha $f @($o.V | ForEach-Object { @{ K = $_.K; Arq = $_.Arq; Chave = $_.Chave; Bruto = "$($_.Bruto)"; Auto = $_.Auto } })); Log "$($f.Jogo): opções do jogo voltaram ao que eram."; $script:CgE = $null; $script:AuE = $null; if ($o.Au) { $script:Cfg.AuEspera = $null; Save-Cfg }; $true } catch { Show-Aviso "Não deu para desfazer: $($_.Exception.Message)." 'Desfazer'; $false }
}
# ---------------------------------------------------------------- Tela
function Show-CgAba($j, $f) {
    $spJogo.Children.Clear(); $script:AuUi = $null; $fa = Get-AuFicha $j; if ($fa) { [void]$spJogo.Children.Add((New-CgVista)); if ($script:CgVis -eq 'audio') { Show-AuAba $j $fa; return } }
    $t = Read-CgFicha $f; $it = @(Get-CgItens $f.Lista $t)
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
    $c = New-CjCartao; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT 'Opções de vídeo do jogo' 16 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT $(if ($f.Sub) { $f.Sub } else { 'Lidas do arquivo do jogo agora. Em amarelo, o que vai mudar.' }) 13 '#9A9AA5'))
    $se = if ($mu.Count) { New-CjSelo "$(if ($script:CgE.Pre -eq 'meu') { 'do seu jeito · ' })$($mu.Count) mudança$(if ($mu.Count -gt 1) { 's' })" 'aviso' } else { New-CjSelo 'igual ao jogo' 'neutro' }; $d = New-CjLado $s $se; $d.Margin = '0,0,0,8'; [void]$c.S.Children.Add($d)
    $col = if ($spCjJogo.ActualWidth -gt 0 -and $spCjJogo.ActualWidth -lt 700) { 1 } else { 2 }
    # com grupos (MW4), uma seção por grupo do menu, na ordem do jogo; sem grupos (Dota 2), chaves e depois escolhas
    $gr = @($it | Where-Object { $_.G } | ForEach-Object { $_.G } | Select-Object -Unique); foreach ($sc in $(if ($gr.Count) { $gr } else { 'b', 's' })) {
        $l = @($it | Where-Object { if ($gr.Count) { $_.G -eq $sc } else { $_.T -eq $sc } }); $g = New-Object Windows.Controls.Grid; $met = [math]::Ceiling($l.Count / $col); for ($k = 0; $k -lt $col; $k++) { $cd = New-Object Windows.Controls.ColumnDefinition; $g.ColumnDefinitions.Add($cd); $q = New-Object Windows.Controls.StackPanel; $q.Margin = $(if ($col -eq 1) { '0' } elseif ($k) { '20,0,0,0' } else { '0,0,20,0' }); [Windows.Controls.Grid]::SetColumn($q, $k); [void]$g.Children.Add($q) }
        for ($n = 0; $n -lt $l.Count; $n++) {
            $i = $l[$n]; $tp = $i.T; $v = "$($script:CgE.Novo[$i.K])"; $m = $v -ne $i.Hoje; $tx = New-CjT $i.N 13.5 $(if ($m) { '#F5B83D' } else { '#FFFFFF' }) $(if ($m) { 'SemiBold' } else { 'Normal' }); $tx.VerticalAlignment = 'Center'; if ($m) { $tx.ToolTip = "Hoje: $(Get-CgNome $i $i.Hoje)" }
            if ($tp -eq 'b') { $w = New-Object Windows.Controls.CheckBox; $w.Style = $win.FindResource('Switch'); $w.IsChecked = $v -eq '1'; $w.Tag = $i.K; $w.Margin = '0'; $w.VerticalAlignment = 'Center'; $w.Add_Click({ param($s) $script:CgE.Novo[[string]$s.Tag] = $(if ($s.IsChecked) { '1' } else { '0' }); $script:CgE.Pre = 'meu'; Show-CgAba $script:JogoSel $script:CgE.F }) }
            else { $w = New-Object Windows.Controls.ComboBox; $w.Width = $(if ($i.Larg) { $i.Larg } else { 150 }); $w.Tag = $i.K; foreach ($o in $i.Ops) { $ci = New-Object Windows.Controls.ComboBoxItem; $ci.Content = $o[0]; $ci.Tag = $o[1]; [void]$w.Items.Add($ci); if ($o[1] -eq $v) { $w.SelectedItem = $ci } }
                $w.Add_SelectionChanged({ param($s) if ($s.SelectedItem) { $script:CgE.Novo[[string]$s.Tag] = [string]$s.SelectedItem.Tag; $script:CgE.Pre = 'meu'; [void]$win.Dispatcher.BeginInvoke([Action]{ Show-CgAba $script:JogoSel $script:CgE.F }) } }) }
            if ($i.X) { $q = New-Object Windows.Controls.StackPanel; $q.VerticalAlignment = 'Center'; $q.Margin = '0,0,10,0'; [void]$q.Children.Add($tx); [void]$q.Children.Add((New-CjT $i.X 12 '#9A9AA5')); $tx = $q }; $r = New-CjLado $tx $w; $r.Margin = '0,6,0,6'; [void]$g.Children[[math]::Floor($n / $met)].Children.Add($r)
        }
        if ($gr.Count) { $q = New-CjT $sc.ToUpper() 12.5 $AccentHex 'SemiBold'; $q.Margin = '0,12,0,4'; [void]$c.S.Children.Add($q); if ($sc -like 'Só no arquivo*') { [void]$c.S.Children.Add((New-CjT 'O jogo grava estas opções, mas elas não aparecem com esse nome no menu.' 12.5 '#9A9AA5')) } } elseif ($sc -eq 's') { $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = Brush '#2A2A30'; $ln.Margin = '0,8,0,6'; [void]$c.S.Children.Add($ln) }; [void]$c.S.Children.Add($g)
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
    $m = @(Get-CgM $mu $e.Novo)
    try {
        $v = Save-CgFicha $f $m; $ref = ConvertTo-Json -InputObject @{ Id = $e.Id; V = @($v) } -Depth 5 -Compress
        Add-Mudanca 'Jogos' "$($f.Jogo): $($mu.Count) $(if ($mu.Count -gt 1) { 'opções' } else { 'opção' }) de vídeo" "$(($mu | Select-Object -First 3 | ForEach-Object { "$($_.N) $((Get-CgNome $_ $_.Hoje).ToLower())" }) -join ', ')$(if ($mu.Count -gt 3) { '...' })" $(switch ($e.Pre) { 'D' { 'Desempenho' } 'E' { 'Equilibrado' } 'Q' { 'Qualidade' } 'salva' { $e.Rot } default { 'do seu jeito' } }) 'cfgjogo' $ref
        Log "$($f.Jogo): $($mu.Count) opção(ões) mudada(s) e conferida(s)."; $sv = $e.Pre -eq 'salva'; $script:CgE = $null; if ($sv) { Show-Jogo $script:JogoSel } else { Show-CgAba $script:JogoSel (Get-CgFicha $script:JogoSel) }; Show-Aviso "Pronto. Conferi o arquivo e $(if ($mu.Count -gt 1) { "as $($mu.Count) mudanças estão lá. Valem" } else { 'a mudança está lá. Vale' }) na próxima vez que o $($f.Jogo) abrir." $f.Jogo
    } catch { Show-Aviso "Não mudei nada: $($_.Exception.Message)." $f.Jogo; if ($e.Pre -eq 'salva') { $script:CgE = $null; Show-Jogo $script:JogoSel } else { Show-CgAba $script:JogoSel $f } }
}

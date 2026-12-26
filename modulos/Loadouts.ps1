# ROdin - Loadouts: armas meta do MW4 (multiplayer) e do Warzone, com vantagens, equipamento, código e aviso quando a meta muda (1.2.50)
# As armas vêm da lista pública do MetaRadar (metaradar.gg/developers): crédito com link e no máximo uma consulta por hora.
# A lista não traz vantagens nem equipamento: isso fica em modulos\Classes.json, revisado à mão, e a pessoa pode trocar no cartão.

# >>> loadouts
$script:LdClasses = @{ AR = 'Fuzil'; SMG = 'Submetralhadora'; SR = 'Sniper'; LMG = 'Metralhadora leve'; MR = 'Fuzil de precisão'; BR = 'Fuzil de batalha'; SG = 'Escopeta'; Pistols = 'Pistola' }
$script:LdPartes = @{ Muzzle = 'Bocal'; Barrel = 'Cano'; Underbarrel = 'Acoplamento'; Magazine = 'Carregador'; 'Rear Grip' = 'Cabo'; Stock = 'Coronha'; Laser = 'Laser'; Optic = 'Lente'; Ammunition = 'Munição'; Apex = 'Apex'; Bolt = 'Ferrolho'; Comb = 'Protetor'; 'Trigger Action' = 'Ação de Gatilho' }
# Nome do acessório em português, como nos Call of Duty anteriores (1.2.51). Marca e modelo não mudam; tipo que não está aqui fica em inglês
$script:LdMuni = @(@('Overpressured', 'pressurizada'), @('High Velocity', 'alta velocidade'), @('High Grain', 'alta granularidade'), @('Low Grain', 'baixa granularidade'), @('Armor Piercing', 'perfurante'), @('Hollow Point', 'ponta oca'), @('Frangible', 'frangível'), @('Incendiary', 'incendiária'), @('Subsonic', 'subsônica'))
$script:LdRegras = @{
    Stock = @(@('^No Stock$', 'Sem coronha'), @('^Wire Stock$', 'Coronha de arame'), @('^(.+) Fixed Stock$', 'Coronha fixa $1'), @('^(.+) Retractable Stock$', 'Coronha retrátil $1'), @('^(.+) Stock$', 'Coronha $1'))
    Grip = @(@('^(.+) Tac Grip$', 'Empunhadura tática $1'), @('^(.+) Grip$', 'Empunhadura $1')); Barrel = @(, @('^(.+) Barrel$', 'Cano $1')); Laser = @(, @('^(.+) Laser$', 'Laser $1')); Comb = @(, @('^(.+) Comb$', 'Protetor $1'))
    Bolt = @(@('^(.+) Light Bolt$', 'Ferrolho leve $1'), @('^(.+) Quick Bolt$', 'Ferrolho rápido $1'), @('^(.+?)-? Bolt$', 'Ferrolho $1'))
}
function Get-LdPt([string]$Parte, [string]$Nome) {
    if ($Parte -eq 'Magazine') { if ($Nome -match '^(\d+) Round (Mag|Drum)(?: Mag)?( [\d.]+)?$') { return "$(if ($Matches[2] -eq 'Drum') { 'Tambor' } else { 'Carregador' }) de $($Matches[1]) projéteis$("$($Matches[3])".Replace('.', ','))" }; return $Nome }
    if ($Parte -eq 'Ammunition') {
        if ($Nome -match '^(\S+) Slug Rounds$') { return "Balote $($Matches[1])" }
        foreach ($m in $script:LdMuni) { if ($Nome -match "^(.+) $($m[0])$") { $c = $Matches[1] -replace '(?<=\d)\.(?=\d)', ','; if ($c -match '^(.+) NATO$') { $c = "Otan $($Matches[1])" } elseif ($c -match '^(.+) Cal$') { $c = "Calibre $($Matches[1])" }; return "$c $($m[1])" } }; return $Nome
    }
    $k = if ($Parte -in 'Underbarrel', 'Rear Grip') { 'Grip' } else { $Parte }; foreach ($r in @($script:LdRegras[$k] | Where-Object { $_ })) { if ($Nome -cmatch $r[0]) { return ($Nome -creplace $r[0], $r[1]) } }; $Nome
}
# Vantagens e equipamento em português (1.2.52). Multiplayer: escrito como no jogo, passado pelo Rennan; Warzone e equipamento: site oficial do Call of Duty
$script:LdVt = @{ 'Quick Fix' = 'Regeneração Rápida'; 'Overkill' = 'Massacre'; 'High Alert' = 'Alerta Vermelho'; 'Ghost' = 'Fantasma'; 'Resupply' = 'Reabastecimento'; 'Kill Chain' = 'Cadeia de Baixas'; 'Hardline' = 'Tenaz'; 'Blood Rush' = 'Adrenalina'; 'Bomb Squad' = 'Esquadrão Antibomba'; 'Fast Hands' = 'Mãos Rápidas'; 'Ninja' = 'Ninja'; 'Birdseye' = 'Visão de Águia'; 'Lethal Reach' = 'Alcance Letal'; 'Combat Grid' = 'Visão Tática'; 'Battle Hardened' = 'Combatente Experiente'; 'Scavenger' = 'Oportunista'; 'Tracker' = 'Rastreador'; 'Cold-Blooded' = 'Sangue-Frio'
    'Field Medic' = 'Médico de Campo'; 'Hunter' = 'Caçador'; 'Stocked' = 'Maquinado'; 'Incognito' = 'Incógnito'; 'Surveyor' = 'Examinador'; 'Mountaineer' = 'Alpinista'; 'Adaptive' = 'Adaptativo'; 'Drill Instructor' = 'Instrutor de Treinamento'; 'Deft Hands' = 'Mãos Hábeis'; 'Berserker' = 'Destruidor'; 'Survivor' = 'Sobrevivente'; 'Tempered' = 'Impenetrável'; 'Wingman' = 'Parceiro'; 'Athleticism' = 'Atletismo'; 'Phantom' = 'Fantasma'; 'Fieldcraft' = 'Trabalho de Campo'
    'Semtex' = 'Granada Adesiva'; 'Sticky Grenade' = 'Granada Adesiva'; 'Frag Grenade' = 'Granada de Fragmentação'; 'Drill Charge' = 'Bomba Antibunker'; 'Proximity Mine' = 'Mina de Proximidade'; 'Zip Gun' = 'Arma Descartável'; 'Trip Wire' = 'Armadilha Explosiva'; 'Thermite' = 'Termita'; 'Molotov Cocktail' = 'Coquetel Molotov'; 'Throwing Knife' = 'Faca de Arremesso'; 'Flash Grenade' = 'Granada de Luz'; 'Smoke Grenade' = 'Granada de Fumaça'; 'Snapshot Grenade' = 'Granada de Detecção'; 'Concussion Grenade' = 'Granada de Concussão'; 'Heartbeat Sensor' = 'Sensor de Pulsação'; 'Shock Stick' = 'Bastão de Choque'; 'Decoy Grenade' = 'Granada de Distração'; 'Stim' = 'Estimulante'; 'Screamer Mine' = 'Mina Sonora' }
function Get-LdVt($V) { $x = Get-LdTx $V 30; if ($x -and $script:LdVt[$x]) { $script:LdVt[$x] } else { $x } }
# texto que veio da internet: uma linha, sem controle, com tamanho limitado
function Get-LdTx($V, [int]$Max = 60) { $x = ("$V" -replace '[\x00-\x1f\x7f]', ' ').Trim(); if ($x.Length -gt $Max) { $x.Substring(0, $Max) } else { $x } }
function Get-LdCod($V) { $x = "$V".Trim().ToUpper(); if ($x -match '^[A-Z0-9]{2,6}(-[A-Z0-9]{1,8}){1,5}$') { $x } else { '' } }
function Get-LdUrl($V) { $x = "$V"; if ($x -match '^https://metaradar\.gg/[\w\-./]+$' -and $x -notmatch '\.\.') { $x } else { '' } }
# só as armas meta (nível S), na ordem do site. Formato desconhecido ou lista vazia = $null, e vale a última boa
function ConvertTo-LdLista([string]$Json) {
    try { $o = $Json | ConvertFrom-Json } catch { return $null }; if (-not $o -or -not $o.weapons) { return $null }; $ja = @{}
    $l = @(foreach ($w in @($o.weapons)) {
        $s = "$($w.slug)"; if ("$($w.tierLetter)" -ne 'S' -or $s -notmatch '^[a-z0-9\-]{1,40}$' -or $ja[$s] -or -not $w.name) { continue }; $ja[$s] = 1
        @{ S = $s; N = (Get-LdTx $w.name 30); C = (Get-LdTx $w.class 10); R = (Get-LdTx $w.role 30); M = (Get-LdTx $w.change 10); U = (Get-LdUrl $w.url); Cod = (Get-LdCod $w.build.shareCode)
            I = @(@($w.icons) | ForEach-Object { Get-LdUrl $_ } | Where-Object { $_ } | Select-Object -First 3); A = @(@($w.build.attachments) | Where-Object { $_ -and $_.name } | Select-Object -First 8 | ForEach-Object { @{ P = (Get-LdTx $_.slot 20); N = (Get-LdTx $_.name 40) } }) } })
    if (-not $l.Count) { return $null }; @{ Em = (Get-LdTx $o.updatedAt 40); Temp = (Get-LdTx $o.season 40); L = $l }
}
function Get-LdTipo($W) { if ("$($W.C)" -eq 'SR' -or "$($W.R)" -match 'Sniper') { 'sniper' } elseif ("$($W.R)" -match 'Close') { 'perto' } else { 'longe' } }
function Get-LdPapel($W) { $n = if ("$($W.R)" -match '#(\d+)') { "Nº $($Matches[1]) " } else { '' }; $n + $(switch (Get-LdTipo $W) { 'sniper' { 'entre os snipers' } 'perto' { 'de perto' } default { 'de longe' } }) }
# acessórios sem ordem e sem diferença de maiúscula: o site escreve "TAC90" e "Tac90"
function Get-LdChave($W) { (@($W.A | Where-Object { $_ } | ForEach-Object { "$($_.P)=$($_.N)".ToLower() }) | Sort-Object) -join '|' }
function Compare-LdMeta($Antes, $Agora) {
    $r = @{ Ent = @(); Sai = @(); Ace = @(); N = 0 }; if (-not $Antes -or -not $Agora) { return $r }; $a = @{}; $b = @{}; foreach ($w in @($Antes.L)) { $a[$w.S] = $w }; foreach ($w in @($Agora.L)) { $b[$w.S] = $w }
    foreach ($w in @($Agora.L)) { if (-not $a[$w.S]) { $r.Ent += $w } elseif ((Get-LdChave $a[$w.S]) -ne (Get-LdChave $w)) { $r.Ace += $w } }; foreach ($w in @($Antes.L)) { if (-not $b[$w.S]) { $r.Sai += $w } }
    $r.N = $r.Ent.Count + $r.Sai.Count + $r.Ace.Count; $r
}
function Format-LdMudou($D) { (@(@('Entrou', $D.Ent), @('Saiu', $D.Sai), @('Acessórios novos', $D.Ace)) | Where-Object { @($_[1]).Count } | ForEach-Object { "$($_[0]): $((@($_[1]) | ForEach-Object { $_.N }) -join ', ')" }) -join ' · ' }
function ConvertTo-LdClasses([string]$Json) { try { $o = $Json | ConvertFrom-Json } catch { return $null }; if (-not $o -or "$($o.Rev)" -notmatch '^\d{4}-\d{2}-\d{2}$') { return $null }; foreach ($m in 'mp', 'wz') { foreach ($t in 'longe', 'perto', 'sniper') { if (@($o.$m.$t.P).Count -ne 3 -or -not $o.$m.$t.L -or -not $o.$m.$t.T) { return $null } } }; $o }
# o que a pessoa salvou vale mais; depois a arma específica; depois a sugestão pela distância
function Get-LdClasse($Classes, $Meus, [string]$Modo, $W) {
    $t = Get-LdTipo $W; $c = $null; if ($Classes) { $c = $Classes.$Modo.armas.($W.S); if (-not $c) { $c = $Classes.$Modo.$t } }; $m = if ($Meus) { $Meus["$Modo|$($W.S)"] }
    $r = @{ P = @('', '', ''); L = ''; T = ''; Cod = "$($W.Cod)"; Meu = $false; MeuCod = $false; Tipo = $t }; $x = if ($m -and $m.Tem) { $r.Meu = $true; $m } else { $c }
    if ($x) { $r.P = @(0..2 | ForEach-Object { Get-LdVt @($x.P)[$_] }); $r.L = Get-LdVt $x.L; $r.T = Get-LdVt $x.T }; if ($m -and $m.Cod) { $r.Cod = "$($m.Cod)"; $r.MeuCod = $true }; $r
}
function Get-LdPar($Lista, $W) { $q = if ((Get-LdTipo $W) -eq 'perto') { 'longe' } else { 'perto' }; @(@($Lista.L) | Where-Object { $_ -and $_.S -ne $W.S -and (Get-LdTipo $_) -eq $q })[0] }
# de seis em seis horas; nunca duas vezes na mesma hora
function Test-LdHora($Ult, [datetime]$Agora, [switch]$Pediu) { $u = [datetime]::MinValue; if (-not $Ult -or -not [datetime]::TryParse("$Ult", [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$u) -or $u -gt $Agora) { return $true }; ($Agora - $u).TotalMinutes -ge $(if ($Pediu) { 60 } else { 360 }) }
# >>> loadouts-fim

$script:LdModo = 'mp'; $script:LdSel = @{ mp = ''; wz = '' }; $script:LdEd = $false; $script:LdIndo = $false; $script:LdMsg = ''; $script:LdD = $null; $script:LdDir = Join-Path $DataDir 'loadouts'
$script:LdNome = @{ mp = 'Multiplayer'; wz = 'Battle Royale (Warzone)' }
function Get-LdDados {
    if ($script:LdD) { return $script:LdD }; $d = @{ mp = $null; wz = $null; Visto = @{ mp = $null; wz = $null }; Meus = @{}; Quando = ''; Tent = ''; Cls = $null; ClsVisto = '' }
    try { $p = Join-Path $script:LdDir 'loadouts.json'; if (Test-Path -LiteralPath $p) { $o = [IO.File]::ReadAllText($p) | ConvertFrom-Json; foreach ($k in 'mp', 'wz', 'Quando', 'Tent', 'ClsVisto', 'Cls') { $d[$k] = $o.$k }; foreach ($k in 'mp', 'wz') { $d.Visto[$k] = $o.Visto.$k }; if ($o.Meus) { foreach ($x in $o.Meus.PSObject.Properties) { $d.Meus[$x.Name] = $x.Value } } } } catch { Log "Loadouts: não consegui ler o que estava guardado. $($_.Exception.Message)" }
    # vale a revisão mais nova entre a que veio com o ROdin e a que foi baixada
    try { $c = ConvertTo-LdClasses ([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Classes.json'))); if ($c -and (-not $d.Cls -or "$($c.Rev)" -ge "$($d.Cls.Rev)")) { $d.Cls = $c } } catch { Log "Loadouts: $($_.Exception.Message)" }
    $script:LdD = $d; $d
}
function Save-LdDados { try { [void][IO.Directory]::CreateDirectory($script:LdDir); [IO.File]::WriteAllText((Join-Path $script:LdDir 'loadouts.json'), (ConvertTo-Json -InputObject $script:LdD -Depth 9 -Compress), (New-Object Text.UTF8Encoding $false)) } catch { Log "Loadouts: não consegui guardar. $($_.Exception.Message)" } }
$jobLd = {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $pega = { param($u) $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8; $w.Headers['User-Agent'] = $Arg.Ua; try { $t = $w.DownloadString($u); if ($t.Length -gt 3MB) { throw 'resposta grande demais' }; $t } finally { $w.Dispose() } }
    $r = @{ mp = ''; wz = ''; Cls = ''; Erro = ''; Auto = $Arg.Auto }; foreach ($k in 'mp', 'wz') { try { $r[$k] = & $pega $Arg[$k] } catch { $r.Erro = "$($_.Exception.Message)" } }; try { $r.Cls = & $pega $Arg.Cls } catch {}; Send 'LdPronto' $r
}
$jobLdImg = {   # uma vez por arma; confere se é mesmo imagem
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12; $n = 0
    foreach ($x in @($Arg.L)) { foreach ($u in @($x.I)) { $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = $Arg.Ua
        try { $b = $w.DownloadData($u); $h = [Text.Encoding]::ASCII.GetString($b, 0, [math]::Min(12, $b.Length)); if ($b.Length -lt 6MB -and ($h -like 'RIFF????WEBP' -or $h.Substring(1, 3) -eq 'PNG' -or ($b[0] -eq 255 -and $b[1] -eq 216))) { [IO.File]::WriteAllBytes($x.F, $b); $n++; break } } catch {} finally { $w.Dispose() } } }; Send 'LdImg' $n
}
$script:LdUrls = @{ mp = 'https://metaradar.gg/api/v1/meta/modernwarfare4'; wz = 'https://metaradar.gg/api/v1/meta/warzone'; Cls = "https://raw.githubusercontent.com/$OdinRepo/main/modulos/Classes.json" }
function Update-Loadouts([switch]$Auto) {
    $d = Get-LdDados; if ($script:LdIndo) { return }
    if (-not (Test-LdHora $d.Tent (Get-Date) -Pediu:(-not $Auto))) { if (-not $Auto) { $script:LdMsg = "Conferido às $(([datetime]::Parse($d.Tent, [Globalization.CultureInfo]::InvariantCulture)).ToString('HH:mm')). O site pede no máximo uma consulta por hora."; Show-Loadouts }; return }
    $script:LdIndo = $true; $script:LdMsg = ''; $d.Tent = (Get-Date).ToString('s'); Save-LdDados; Start-Task 'Ler as armas meta' $jobLd @{ mp = $script:LdUrls.mp; wz = $script:LdUrls.wz; Cls = $script:LdUrls.Cls; Ua = "ROdin/$OdinVersion"; Auto = [bool]$Auto }; if (-not $Auto) { Show-Loadouts }
}
function Get-LdArqImg([string]$Modo, $W) { Join-Path $script:LdDir "$Modo-$($W.S).img" }
function Start-LdImg { $d = Get-LdDados; $l = @(foreach ($m in 'mp', 'wz') { foreach ($w in @($d[$m].L)) { if ($w -and @($w.I).Count) { $f = Get-LdArqImg $m $w; if (-not (Test-Path -LiteralPath $f)) { @{ F = $f; I = @($w.I) } } } } }); if ($l.Count) { Start-Task 'Baixar as imagens das armas' $jobLdImg @{ L = $l; Ua = "ROdin/$OdinVersion" } } }
$Handlers['LdPronto'] = { param($v)
    $script:LdIndo = $false; $d = Get-LdDados; $av = @(); $ok = 0
    foreach ($m in 'mp', 'wz') { $n = ConvertTo-LdLista "$($v[$m])"; if (-not $n) { continue }; $ok++; $x = Compare-LdMeta $d[$m] $n; if ($x.N) { $av += "$(if ($m -eq 'mp') { 'Multiplayer' } else { 'Warzone' }): $(Format-LdMudou $x)" }; $d[$m] = $n; if (-not $d.Visto[$m]) { $d.Visto[$m] = $n } }
    $c = ConvertTo-LdClasses "$($v.Cls)"; if ($c -and (-not $d.Cls -or "$($c.Rev)" -gt "$($d.Cls.Rev)")) { $d.Cls = $c; $av += 'Vantagens e equipamento revisados' }
    if ($ok -eq 2) { $d.Quando = (Get-Date).ToString('s'); $script:LdMsg = '' } else { $script:LdMsg = $(if ($v.Erro) { 'Não consegui falar com o site agora. Mostrando a última lista guardada.' } else { 'O site mudou o formato da lista. Mostrando a última lista guardada.' }); Log "Loadouts: $($script:LdMsg) $($v.Erro)" }
    Save-LdDados; if ($av.Count) { Log "Loadouts: $($av -join ' / ')"; if ($script:Cfg.LdAvisar) { Notify-Acao 'A meta do Call of Duty mudou' ($av -join "`n") { Show-Odin; Go-Page 'pOtimizar|load' } 'rodin:acao/loadouts' 'Ver loadouts' } }
    if ($ok) { Start-LdImg }; if ($spOtzLoad.IsVisible -and -not $script:LdEd) { Show-Loadouts } }
$Handlers['LdImg'] = { param($v) if ($v -and $spOtzLoad.IsVisible -and -not $script:LdEd) { Show-Loadouts } }
$script:LdTimer = New-Object Windows.Threading.DispatcherTimer; $script:LdTimer.Interval = [TimeSpan]::FromMinutes(4); $script:LdTimer.Add_Tick({ try { $script:LdTimer.Interval = [TimeSpan]::FromMinutes(10); if ($script:Cfg.LdAvisar -and -not $script:Partida) { Update-Loadouts -Auto } } catch { $script:LdIndo = $false; Log "Loadouts: $($_.Exception.Message)" } }); $script:LdTimer.Start()

# ---------------------------------------------------------------- Tela
$script:LdOuro = '#F5C542'
function New-LdCor([string]$C) { (New-Object Windows.Media.BrushConverter).ConvertFromString($C) }   # o cartão da arma é escuro nos dois temas
function New-LdT([string]$T, [double]$Tam, [string]$Cor, [string]$Peso = 'Normal') { $x = New-CjT $T $Tam '#FFFFFF' $Peso; $x.Foreground = New-LdCor $Cor; $x.TextAlignment = 'Center'; $x }
function Get-LdFigura([string]$Arq, [int]$Larg = 1100) {
    if (-not (Test-Path -LiteralPath $Arq)) { return $null }
    try { $b = [IO.File]::ReadAllBytes($Arq); $ms = New-Object IO.MemoryStream(, $b); $i = New-Object Windows.Media.Imaging.BitmapImage; $i.BeginInit(); $i.CacheOption = 'OnLoad'; $i.StreamSource = $ms; $i.EndInit(); $i.Freeze(); $ms.Dispose(); if ($i.PixelWidth -lt 8) { $null } else { $i } } catch { $null }
}
function New-LdDesenho([string]$Tipo) {   # desenho nosso, para quando não há imagem
    $g = if ($Tipo -eq 'perto') { 'M95,56 h45 v16 h-45 z M140,46 h110 v34 h-110 z M160,46 v34 M185,46 v34 M210,46 v34 M250,42 h145 v42 h-145 z M275,42 v-10 h80 v10 M282,84 l-10,56 h34 l10,-56 M368,84 l14,48 h27 l-12,-48 M336,84 q4,20 32,16 M395,50 h85 v8 h-85 z M480,46 h12 v50 h-12 z M185,80 v30 h18 v-30' }
    elseif ($Tipo -eq 'sniper') { 'M10,60 h40 v14 h-40 z M50,63 h170 v8 h-170 z M220,54 h190 v28 h-190 z M250,40 v14 M340,40 v14 M225,24 h140 v16 h-140 z M330,82 l-6,30 h32 l5,-30 M400,82 l16,44 h26 l-16,-46 M410,54 h170 v54 l-70,-20 h-100 z M200,82 l-20,44 M215,82 l12,44' }
    else { 'M20,58 h50 v14 h-50 z M70,61 h60 v8 h-60 z M130,50 h150 v30 h-150 z M150,50 v30 M175,50 v30 M200,50 v30 M225,50 v30 M250,50 v30 M280,44 h135 v40 h-22 l-6,6 h-107 z M300,44 v-9 h90 v9 M296,90 l10,50 h42 l-8,-50 M388,90 l16,46 h26 l-14,-52 M356,90 q4,20 32,16 M415,52 h62 v14 h-62 z M477,44 h95 v58 l-60,-22 h-35 z M190,80 l-8,34 h20 l10,-34' }
    $p = New-Object Windows.Shapes.Path; $p.Data = [Windows.Media.Geometry]::Parse($g); $p.Stroke = New-LdCor $script:LdOuro; $p.StrokeThickness = 2.5; $p.StrokeLineJoin = 'Round'; $p.Stretch = 'Uniform'; $p.Height = 120; $p.HorizontalAlignment = 'Center'; $p
}
function New-LdQuadro([string]$Titulo, $Linhas) {
    $c = New-CjCartao; $c.B.Padding = '16,12'; [void]$c.S.Children.Add((New-CjT $Titulo 12.5 '#9A9AA5' 'SemiBold')); foreach ($l in $Linhas) { $b = New-CjT $l[1] 12.5 '#9A9AA5'; $b.VerticalAlignment = 'Center'; $x = New-CjLado (New-CjT $(if ($l[0]) { $l[0] } else { '—' }) 14.5 '#FFFFFF' 'SemiBold') $b; $x.Margin = '0,6,0,0'; [void]$c.S.Children.Add($x) }; $c.B
}
function Set-LdSeguro([scriptblock]$B) { try { & $B } catch { Log "Loadouts: $($_.Exception.Message)"; Show-Aviso "Não deu certo: $($_.Exception.Message)" 'Loadouts' } }
function Get-LdAtual { $d = Get-LdDados; $l = @($d[$script:LdModo].L | Where-Object { $_ }); $w = @($l | Where-Object { $_.S -eq $script:LdSel[$script:LdModo] })[0]; if (-not $w -and $l.Count) { $w = $l[0]; $script:LdSel[$script:LdModo] = $w.S }; $w }
function Set-LdImagem($Fonte) {   # guarda a imagem da pessoa só neste PC
    $w = Get-LdAtual; [void][IO.Directory]::CreateDirectory($script:LdDir); if ($Fonte.PixelWidth -gt 1400) { $e = 1400 / $Fonte.PixelWidth; $Fonte = New-Object Windows.Media.Imaging.TransformedBitmap $Fonte, (New-Object Windows.Media.ScaleTransform $e, $e) }
    $k = New-Object Windows.Media.Imaging.PngBitmapEncoder; $k.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($Fonte)); $s = [IO.File]::Create((Join-Path $script:LdDir "meu-$($w.S).png")); try { $k.Save($s) } finally { $s.Dispose() }; Show-Loadouts
}
function Save-LdPoster([string]$Arq) {
    $v = $script:LdUi.Poster; $v.UpdateLayout(); $vl = $v.ActualWidth; $va = $v.ActualHeight; $l = [math]::Ceiling($vl + 28); $a = [math]::Ceiling($va + 48); $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen(); $dc.DrawRectangle((New-LdCor '#0A1020'), $null, (New-Object Windows.Rect 0, 0, $l, $a)); $dc.DrawRectangle((New-Object Windows.Media.VisualBrush $v), $null, (New-Object Windows.Rect 20, 20, $vl, $va))
    $tf = New-Object Windows.Media.Typeface 'Segoe UI'; $ft = New-Object Windows.Media.FormattedText 'ROdin · Dados: MetaRadar (metaradar.gg)', ([Globalization.CultureInfo]'pt-BR'), ([Windows.FlowDirection]::LeftToRight), $tf, 12, (New-LdCor '#9FB0D0'); $dc.DrawText($ft, (New-Object Windows.Point 22, ($a - 30))); $dc.Close()
    $r = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]($l * 2)), ([int]($a * 2)), 192, 192, ([Windows.Media.PixelFormats]::Pbgra32); $r.Render($dv); $k = New-Object Windows.Media.Imaging.PngBitmapEncoder; $k.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($r)); $s = [IO.File]::Create($Arq); try { $k.Save($s) } finally { $s.Dispose() }
}
function Save-LdMeu([bool]$Voltar) {
    $w = Get-LdAtual; $d = Get-LdDados; $u = $script:LdUi.Ed; $k = "$($script:LdModo)|$($w.S)"; if ($Voltar) { $d.Meus.Remove($k); Save-LdDados; $script:LdEd = $false; Show-Loadouts; return }
    $cod = ''; if ($u.Cod.Text.Trim()) { $cod = Get-LdCod $u.Cod.Text; if (-not $cod) { Show-Aviso 'Esse código não parece certo. O formato é como A03-3KB4J-BPH2S-7U11.' 'Loadouts'; return } }; if ($cod -eq "$($w.Cod)") { $cod = '' }
    $p = @($u.P | ForEach-Object { Get-LdTx $_.Text 30 }); $l = Get-LdTx $u.L.Text 30; $t = Get-LdTx $u.T.Text 30; $s = Get-LdClasse $d.Cls $null $script:LdModo $w; $tem = (($p + $l + $t) -join '|') -cne (($s.P + $s.L + $s.T) -join '|')
    if ($tem -or $cod) { $d.Meus[$k] = @{ P = $p; L = $l; T = $t; Cod = $cod; Tem = $tem } } else { $d.Meus.Remove($k) }; Save-LdDados; $script:LdEd = $false; Show-Loadouts
}
function Show-Loadouts {
    $d = Get-LdDados; $m = $script:LdModo; $sp = $spOtzLoad; $sp.Children.Clear(); $script:LdUi = @{ Ed = $null }; if ($null -eq $script:Cfg.LdAvisar) { $script:Cfg.LdAvisar = $true; Save-Cfg }
    if (-not $script:LdIndo -and (Test-LdHora $d.Tent (Get-Date))) { Update-Loadouts -Auto }
    $est = $pOtimizar.ActualWidth -gt 0 -and $pOtimizar.ActualWidth -lt 900
    # modo, atualizar e avisar
    $w1 = New-Object Windows.Controls.WrapPanel; foreach ($k in 'mp', 'wz') { $b = New-CjBtn $script:LdNome[$k] $(if ($k -eq $m) { '' } else { 'Ghost' }) $k { param($s) $script:LdModo = [string]$s.Tag; $script:LdEd = $false; Show-Loadouts }; $b.Margin = '0,0,8,6'; [void]$w1.Children.Add($b) }
    $w2 = New-Object Windows.Controls.StackPanel; $w2.Orientation = 'Horizontal'; $w2.Margin = '0,0,12,6'; $qd = [datetime]::MinValue; $tx = if ($script:LdIndo) { 'Lendo o site...' } elseif ([datetime]::TryParse("$($d.Quando)", [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$qd)) { "Conferido $(if ($qd.Date -eq (Get-Date).Date) { 'hoje' } else { $qd.ToString('dd/MM') }) às $($qd.ToString('HH:mm'))" } else { '' }
    $t = New-CjT $tx 12.5 '#9A9AA5'; $t.VerticalAlignment = 'Center'; $t.Margin = '0,0,10,0'; [void]$w2.Children.Add($t); $b = New-CjBtn 'Atualizar agora' 'Ghost' $null { Update-Loadouts }; $b.IsEnabled = -not $script:LdIndo; [void]$w2.Children.Add($b)
    $t = New-CjT 'Avisar quando mudar' 13.5; $t.VerticalAlignment = 'Center'; $t.Margin = '14,0,8,0'; [void]$w2.Children.Add($t); $c = New-Object Windows.Controls.CheckBox; $c.Style = $win.FindResource('Switch'); $c.IsChecked = [bool]$script:Cfg.LdAvisar; $c.Margin = '0'; $c.VerticalAlignment = 'Center'; $c.Add_Click({ param($s) $script:Cfg.LdAvisar = [bool]$s.IsChecked; Save-Cfg }); [void]$w2.Children.Add($c)
    if ($est) { [void]$sp.Children.Add($w1); [void]$sp.Children.Add($w2) } else { [void]$sp.Children.Add((New-CjLado $w1 $w2)) }
    if ($script:LdMsg) { $t = New-CjT $script:LdMsg 13 '#F5B83D'; $t.Margin = '0,2,0,8'; [void]$sp.Children.Add($t) }
    $w = Get-LdAtual; if (-not $w) { $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT $(if ($script:LdIndo) { 'Buscando as armas meta...' } else { 'Ainda não tenho a lista de armas. Confira a internet e clique em Atualizar agora.' }) 14.5)); [void]$sp.Children.Add($c.B); return }
    $df = Compare-LdMeta $d.Visto[$m] $d[$m]; if ($df.N) { $c = New-CjCartao; $c.B.BorderBrush = Brush '#59F5B83D'; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT 'A meta mudou desde a última vez que você viu' 15 '#F5B83D' 'SemiBold')); [void]$s.Children.Add((New-CjT (Format-LdMudou $df) 13 '#C8C8D0')); $b = New-CjBtn 'Já vi' 'Ghost' $null { $x = Get-LdDados; $x.Visto[$script:LdModo] = $x[$script:LdModo]; Save-LdDados; Show-Loadouts }; $b.VerticalAlignment = 'Center'; [void]$c.S.Children.Add((New-CjLado $s $b)); [void]$sp.Children.Add($c.B) }
    $nv = @{}; foreach ($x in $df.Ent) { $nv[$x.S] = @('nova', 'ok') }; foreach ($x in $df.Ace) { $nv[$x.S] = @('mudou', 'aviso') }
    # lista
    $lista = if ($est) { New-Object Windows.Controls.WrapPanel } else { New-Object Windows.Controls.StackPanel }
    foreach ($x in @($d[$m].L)) { $c = New-CjCartao; $c.B.Padding = '14,9'; $c.B.Margin = $(if ($est) { '0,0,8,8' } else { '0,0,14,8' }); $c.B.Cursor = 'Hand'; $c.B.Tag = $x.S; $on = $x.S -eq $w.S; if ($on) { $c.B.BorderBrush = Brush $AccentHex; $c.B.BorderThickness = 2 }; $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT $x.N 15 $(if ($on) { $AccentHex } else { '#FFFFFF' }) 'SemiBold')); [void]$s.Children.Add((New-CjT "$(if ($script:LdClasses[$x.C]) { $script:LdClasses[$x.C] } else { $x.C }) · $(Get-LdPapel $x)" 12.5 '#9A9AA5'))
        $sl = if ($nv[$x.S]) { $nv[$x.S] } else { switch ($x.M) { 'buff' { , @('melhorada', 'ok') } 'nerf' { , @('piorada', 'aviso') } 'adjusted' { , @('ajustada', 'info') } } }; if ($sl) { $y = New-CjSelo $sl[0] $sl[1]; $y.Margin = '8,0,0,0'; $y.ToolTip = $(if ($nv[$x.S]) { 'Mudou desde a última vez que você viu' } else { 'Mudou na atualização mais recente do jogo' }); [void]$c.S.Children.Add((New-CjLado $s $y)) } else { [void]$c.S.Children.Add($s) }
        $c.B.Add_MouseLeftButtonUp({ param($o) $script:LdSel[$script:LdModo] = [string]$o.Tag; $script:LdEd = $false; Show-Loadouts }); [void]$lista.Children.Add($c.B) }
    $t = New-Object Windows.Controls.TextBlock; $t.FontSize = 12.5; $t.Margin = '2,4,0,10'; $t.Foreground = Brush '#9A9AA5'; [void]$t.Inlines.Add('Dados: '); $h = New-Object Windows.Documents.Hyperlink (New-Object Windows.Documents.Run 'MetaRadar'); $h.Foreground = Brush $AccentHex; $h.Add_Click({ Start-Process 'https://metaradar.gg/' }); [void]$t.Inlines.Add($h); [void]$lista.Children.Add($t)
    # cartão da arma
    $k = Get-LdClasse $d.Cls $d.Meus $m $w; $po = New-Object Windows.Controls.StackPanel; $script:LdUi.Poster = $po; $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 14; $bd.BorderThickness = 1; $bd.BorderBrush = New-LdCor '#5B4A1C'; $bd.Padding = '22,18'; $bd.Margin = '0,0,12,12'; $gb = New-Object Windows.Media.RadialGradientBrush; $gb.Center = '0.5,0.35'; $gb.GradientOrigin = '0.5,0.35'; $gb.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString('#2E2814')), 0)); $gb.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString('#0D1220')), 0.95)); $bd.Background = $gb
    $s = New-Object Windows.Controls.StackPanel; $bd.Child = $s; $pl = New-Object Windows.Controls.Border; $pl.BorderBrush = New-LdCor $script:LdOuro; $pl.BorderThickness = 1; $pl.CornerRadius = 12; $pl.Padding = '14,3'; $pl.HorizontalAlignment = 'Center'; $pl.Child = New-LdT "$(if ($m -eq 'mp') { 'MW4 MULTIPLAYER' } else { 'WARZONE' }) · $("$($script:LdClasses[$w.C])".ToUpper())" 12.5 $script:LdOuro 'SemiBold'; [void]$s.Children.Add($pl)
    $t = New-LdT "$($w.N)".ToUpper() $(if ($est) { 38 } else { 52 }) $script:LdOuro 'Bold'; $t.Margin = '0,4,0,0'; [void]$s.Children.Add($t); [void]$s.Children.Add((New-LdT "$(Get-LdPapel $w) · $($d[$m].Temp)" 14 '#C9D3E8')); $z = New-Object Windows.Controls.Border; $z.Height = 1; $z.Background = New-LdCor '#80F5C542'; $z.Margin = '50,12,50,14'; [void]$s.Children.Add($z)
    $meu = Join-Path $script:LdDir "meu-$($w.S).png"; $temMeu = Test-Path -LiteralPath $meu; $f = if ($temMeu) { Get-LdFigura $meu }; if (-not $f) { $f = Get-LdFigura (Get-LdArqImg $m $w) }
    if ($f) { $im = New-Object Windows.Controls.Image; $im.Source = $f; $im.Stretch = 'Uniform'; $im.StretchDirection = 'Both'; $im.MaxHeight = 190; $im.MaxWidth = [math]::Min(620, $f.PixelWidth * 1.6); $im.HorizontalAlignment = 'Center'; [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality'); [void]$s.Children.Add($im) } else { [void]$s.Children.Add((New-LdDesenho $k.Tipo)) }
    $wa = New-Object Windows.Controls.StackPanel; $wa.Margin = '0,12,0,0'; $pf = if (@($w.A).Count -eq 4) { 2 } else { 3 }; $nf = 0; foreach ($a in @($w.A)) { if ($nf % $pf -eq 0) { $fi = New-Object Windows.Controls.StackPanel; $fi.Orientation = 'Horizontal'; $fi.HorizontalAlignment = 'Center'; [void]$wa.Children.Add($fi) }; $nf++; $q = New-Object Windows.Controls.StackPanel; $q.Width = $(if ($est) { 190 } else { 215 }); $q.Margin = '4,6'; [void]$q.Children.Add((New-LdT $(if ($script:LdPartes[$a.P]) { $script:LdPartes[$a.P] } else { $a.P }) 13 '#C9D3E8')); $pt = Get-LdPt $a.P $a.N; [void]$q.Children.Add((New-LdT $pt 15 $script:LdOuro 'SemiBold')); if ($pt -cne $a.N) { [void]$q.Children.Add((New-LdT $a.N 12 '#8F9BB8')) }; [void]$fi.Children.Add($q) }; [void]$s.Children.Add($wa); [void]$po.Children.Add($bd)
    $dir = New-Object Windows.Controls.StackPanel; [void]$dir.Children.Add($po)
    if ($script:LdEd) {
        $c = New-CjCartao; [void]$c.S.Children.Add((New-CjT "Do seu jeito: $($w.N)" 16 '#FFFFFF' 'SemiBold')); $e = @{ P = @() }; $script:LdUi.Ed = $e; $cx = { param($n, $v) $q = New-Object Windows.Controls.StackPanel; $q.Width = 200; $q.Margin = '0,10,12,0'; [void]$q.Children.Add((New-CjT $n 12.5 '#9A9AA5')); $b = New-Object Windows.Controls.TextBox; $b.Text = $v; $b.Padding = '10,6'; $b.Margin = '0,4,0,0'; [void]$q.Children.Add($b); $q }
        $wp = New-Object Windows.Controls.WrapPanel; foreach ($n in 0..2) { $q = & $cx "Vantagem $($n + 1)" $k.P[$n]; $e.P += $q.Children[1]; [void]$wp.Children.Add($q) }; $q = & $cx 'Letal' $k.L; $e.L = $q.Children[1]; [void]$wp.Children.Add($q); $q = & $cx 'Tático' $k.T; $e.T = $q.Children[1]; [void]$wp.Children.Add($q); $q = & $cx 'Código da arma' $k.Cod; $e.Cod = $q.Children[1]; [void]$wp.Children.Add($q); [void]$c.S.Children.Add($wp)
        $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,14,0,0'; foreach ($x in @('Salvar', '', { Set-LdSeguro { Save-LdMeu $false } }), @('Cancelar', 'Ghost', { $script:LdEd = $false; Show-Loadouts })) { $b = New-CjBtn $x[0] $x[1] $null $x[2]; $b.Margin = '0,0,8,0'; [void]$wp.Children.Add($b) }; if ($k.Meu -or $k.MeuCod) { [void]$wp.Children.Add((New-CjBtn 'Voltar ao sugerido' 'Ghost' $null { Set-LdSeguro { Save-LdMeu $true } })) }; [void]$c.S.Children.Add($wp); [void]$dir.Children.Add($c.B)
    } else {
        $par = if ($m -eq 'wz') { Get-LdPar $d[$m] $w }; $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = $(if ($par) { 3 } else { 2 }); [void]$ug.Children.Add((New-LdQuadro 'VANTAGENS' @(@($k.P[0], '1'), @($k.P[1], '2'), @($k.P[2], '3')))); [void]$ug.Children.Add((New-LdQuadro 'EQUIPAMENTO' @(@($k.L, 'letal'), @($k.T, 'tático')))); if ($par) { [void]$ug.Children.Add((New-LdQuadro 'COMBINA COM' @(, @($par.N, $(if ((Get-LdTipo $par) -eq 'perto') { 'de perto' } else { 'de longe' }))))) }; [void]$po.Children.Add($ug)
        $rv = [datetime]::MinValue; [void][datetime]::TryParse("$($d.Cls.Rev)", [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$rv); $t = New-CjT $(if ($k.Meu) { 'Vantagens e equipamento: do seu jeito.' } else { "Vantagens e equipamento: sugestão para esta distância, revisada em $($rv.ToString('dd/MM/yyyy'))." }) 12.5 '#9A9AA5'; $t.Margin = '2,-4,0,10'; [void]$dir.Children.Add($t)
        $c = New-CjCartao; $s = New-Object Windows.Controls.StackPanel; $s.VerticalAlignment = 'Center'; [void]$s.Children.Add((New-CjT 'Código da arma' 15 '#FFFFFF' 'SemiBold')); [void]$s.Children.Add((New-CjT $(if ($k.Cod) { 'Monta só a arma. Vantagens e equipamento você escolhe no jogo.' } else { 'O site ainda não tem o código desta. Monte no jogo e cole o seu em Editar.' }) 12.5 '#9A9AA5')); $r = New-Object Windows.Controls.StackPanel; $r.Orientation = 'Horizontal'; $r.VerticalAlignment = 'Center'
        if ($k.Cod) { $t = New-CjT $k.Cod 15 '#FFFFFF' 'SemiBold'; $t.FontFamily = 'Consolas'; $t.TextWrapping = 'NoWrap'; $t.VerticalAlignment = 'Center'; $t.Margin = '12,0,12,0'; [void]$r.Children.Add($t); $b = New-CjBtn 'Copiar código' '' $k.Cod { param($o) try { [Windows.Clipboard]::SetText([string]$o.Tag); $o.Content = 'Copiado' } catch { Log 'Loadouts: outro programa está usando a área de transferência. Tente de novo.' } }; [void]$r.Children.Add($b) } else { $y = New-CjSelo 'sem código' 'neutro'; $y.Margin = '12,0,0,0'; [void]$r.Children.Add($y) }; [void]$c.S.Children.Add((New-CjLado $s $r)); [void]$dir.Children.Add($c.B)
        $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,0,0,10'
        $bs = @(@('Editar', { $script:LdEd = $true; Show-Loadouts }), @('Salvar como imagem', { Set-LdSeguro { $x = New-Object Microsoft.Win32.SaveFileDialog; $x.Filter = 'Imagem PNG|*.png'; $x.FileName = "Loadout $((Get-LdAtual).N) $(if ($script:LdModo -eq 'mp') { 'Multiplayer' } else { 'Warzone' }).png" -replace '[\\/:*?"<>|]', ''; $x.InitialDirectory = [Environment]::GetFolderPath('MyPictures'); if ($x.ShowDialog($win)) { Save-LdPoster $x.FileName; Log "Loadout salvo em $($x.FileName)" } } }),
            @('Colar print da arma', { Set-LdSeguro { $x = [Windows.Clipboard]::GetImage(); if (-not $x) { Show-Aviso 'Não há imagem copiada. No jogo, use Win + Shift + S, marque só a arma e volte aqui.' 'Loadouts'; return }; Set-LdImagem $x } }), @('Escolher imagem', { Set-LdSeguro { $x = New-Object Microsoft.Win32.OpenFileDialog; $x.Filter = 'Imagens|*.png;*.jpg;*.jpeg;*.bmp;*.webp'; if ($x.ShowDialog($win)) { $y = Get-LdFigura $x.FileName; if (-not $y) { throw 'não consegui abrir essa imagem' }; Set-LdImagem $y } } }))
        if ($temMeu) { $bs += , @('Voltar à imagem do site', { Set-LdSeguro { [IO.File]::Delete((Join-Path $script:LdDir "meu-$((Get-LdAtual).S).png")); Show-Loadouts } }) }; if ($w.U) { $bs += , @('Ver no site', { $x = Get-LdUrl (Get-LdAtual).U; if ($x) { Start-Process $x } }) }
        foreach ($x in $bs) { $b = New-CjBtn $x[0] 'Ghost' $null $x[1]; $b.Margin = '0,0,8,8'; [void]$wp.Children.Add($b) }; [void]$dir.Children.Add($wp)
    }
    if ($est) { [void]$sp.Children.Add($lista); [void]$sp.Children.Add($dir) } else { $g = New-Object Windows.Controls.Grid; foreach ($x in -290, 1) { $z = New-Object Windows.Controls.ColumnDefinition; $z.Width = Get-CjLargura $x; $g.ColumnDefinitions.Add($z) }; [Windows.Controls.Grid]::SetColumn($dir, 1); [void]$g.Children.Add($lista); [void]$g.Children.Add($dir); [void]$sp.Children.Add($g) }
}

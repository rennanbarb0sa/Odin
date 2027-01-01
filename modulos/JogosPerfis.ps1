# ROdin - Jogos: procura, perfis por jogo e exceções do antivírus.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= JOGOS (perfis por jogo)
$script:Jogos = @(); $script:JogoAtivo = $null; $script:JogoPerguntado = @{}; $script:ExeVisto = @{}; $script:JogoSel = $null
$script:Perfis = @{}
# (os perfis salvos são carregados logo depois da configuração, mais abaixo)
function Save-Perfis { $script:Cfg.Perfis = @($script:Perfis.Values | ForEach-Object { [pscustomobject]$_ }); Save-Cfg }
$jobJogos = {
    $out = New-Object System.Collections.ArrayList
    $script:JogoExtra = @{}
    # Acha o executável principal: o .exe maior, fora de instaladores, anti-cheat e relatórios de erro
# >>> exe-principal
    # Escolhe o .exe do jogo. $L = lista de @{ P = caminho; B = nome sem .exe; T = tamanho; N = pastas abaixo da raiz }
    # Devolve P = escolhido, C = certeza (o nome bate), Ops = jogos diferentes na mesma pasta (ex.: Call of Duty)
    function Select-MainExe($L, [string]$Nome) {
        $r = @{ P = $null; C = $false; Ops = @() }; $n = { param($s) ("$s" -replace '[^A-Za-z0-9]', '').ToLower() }
        $ruim = '(?i)unins|setup|install|redist|dxsetup|crash(handler|report|sender|logs|pad|dump)|report(er|ing)|helper|launcher|bootstrap|anti-?cheat|beservice|battleye|_be$|(^|[_-])eac([_-]|$)|ue4prereq|dotnet|updat(e|er)$|cefprocess|quicksfv|touchup|clean(up|er)|download|wizard|broker|service$|cfg$|config|convert|compiler|resource(copy|info)|console\d*$|(dedicated|[_-])server|editor$|benchmark'
        $c = @($L | Where-Object { $_.B -notmatch $ruim }); if (-not $c.Count) { return $r }
        $ch = & $n $Nome; $ini = -join @([regex]::Matches(($Nome -replace '[^\p{L}\p{N} ]', ' '), '\S+') | ForEach-Object { $_.Value.Substring(0, 1).ToLower() })
        $e = @($c | Where-Object { $_.B -match '(?i)-(Win64|WinGDK)-Shipping$' } | Sort-Object { $_.T } -Descending)[0]   # jogos em Unreal: o da raiz só chama este
        if (-not $e -and $ch.Length -ge 3) { $e = @($c | Where-Object { (& $n $_.B) -eq $ch } | Sort-Object { $_.N }, { -$_.T })[0] }
        if (-not $e -and $ini.Length -ge 3) { $e = @($c | Where-Object { (& $n $_.B) -eq $ini } | Sort-Object { $_.N }, { -$_.T })[0] }
        if ($e) { $r.C = $true }
        $g = @($c | Where-Object { $_.T -gt 1MB } | Sort-Object { $_.T } -Descending)
        if (-not $e -and $ch.Length -ge 3) { $e = @($g | Where-Object { $b = & $n $_.B; $b.Length -ge 3 -and ($ch.Contains($b) -or $b.Contains($ch)) })[0] }
        if (-not $e) { $e = $g[0] }; if (-not $e) { return $r }
        $r.P = $e.P; $o = @($g | Where-Object { $_.P -eq $e.P -or ($_.T -ge 80MB -and $_.T -ge 0.3 * $g[0].T) }); if ($o.Count -ge 2 -and $o.Count -le 6) { $r.Ops = @($o | Sort-Object { $_.P -ne $e.P }, { $_.B } | ForEach-Object { $_.P }) }
        $r
    }
    # >>> exe-principal-fim
    function Find-MainExe($dir, $nome) {
        $raiz = "$dir".TrimEnd('\')
        Select-MainExe @(Get-ChildItem -LiteralPath $dir -Filter *.exe -Recurse -Depth 3 -File -EA SilentlyContinue | ForEach-Object { @{ P = $_.FullName; B = $_.BaseName; T = $_.Length; N = $_.FullName.Substring($raiz.Length).Split('\').Count } }) $nome
    }
    # >>> capas-steam
    # A Steam guarda as capas em appcache\librarycache: antes direto na pasta do jogo (header.jpg), agora em subpastas com nome embaralhado (library_header.jpg).
    # C = capa do cartão, G = imagem larga do topo. Com mais de uma, vale a mais nova.
    function Find-CapaSteam([string]$Base, [string]$Id) {
        $r = @{ C = $null; G = $null }; $d = Join-Path $Base $Id
        $l = @(if (Test-Path -LiteralPath $d) { Get-ChildItem -LiteralPath $d -Recurse -File -Filter '*.jpg' -EA SilentlyContinue | Where-Object { $_.Length -gt 2KB } | Sort-Object LastWriteTime -Descending })
        foreach ($n in 'library_header.jpg', 'header.jpg') { if (-not $r.C) { $x = @($l | Where-Object { $_.Name -eq $n })[0]; if ($x) { $r.C = $x.FullName } } }
        $x = @($l | Where-Object { $_.Name -eq 'library_hero.jpg' })[0]; if ($x) { $r.G = $x.FullName }
        if (-not $r.C) { $v = Join-Path $Base "$($Id)_header.jpg"; if (Test-Path -LiteralPath $v) { $r.C = $v } elseif ($r.G) { $r.C = $r.G } }
        $r
    }
    # >>> capas-steam-fim
    function Add-J($nome, $fonte, $dir, $exe, $appid, $app, $tam, $ult, $capa, $capag) {
        if ($nome -and $dir -and (Test-Path -LiteralPath $dir)) {
            $fe = @{ C = [bool]$exe; Ops = @() }; if (-not $exe) { try { $fe = Find-MainExe $dir $nome; $exe = $fe.P } catch { Log "Não achei o .exe de ${nome}: $($_.Exception.Message)" } }
            [void]$out.Add([pscustomobject]@{ Id = ("$fonte|$dir").ToLower(); Nome = "$nome".Trim(); Fonte = $fonte; Dir = "$dir".TrimEnd('\'); Exe = $exe; AppId = $appid; App = $app; Tam = $tam; Ultima = $ult; Capa = $capa; CapaG = $capag; ExeAuto = [bool]$exe; ExeCerto = [bool]$fe.C; Exes = @($fe.Ops) })
        }
    }
    try {
        $sp = ((Get-ItemProperty 'HKCU:\Software\Valve\Steam' -EA Stop).SteamPath) -replace '/', '\'
        $libs = @($sp)
        $vdf = Join-Path $sp 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) { foreach ($m in [regex]::Matches((Get-Content $vdf -Raw -Encoding UTF8), '"path"\s+"([^"]+)"')) { $libs += ($m.Groups[1].Value -replace '\\\\', '\') } }
        foreach ($l in ($libs | Sort-Object -Unique)) {
            foreach ($acf in @(Get-ChildItem (Join-Path $l 'steamapps') -Filter 'appmanifest_*.acf' -EA SilentlyContinue)) {
                $t = Get-Content -LiteralPath $acf.FullName -Raw -Encoding UTF8
                $nm = [regex]::Match($t, '"name"\s+"([^"]+)"').Groups[1].Value
                $id = [regex]::Match($t, '"appid"\s+"(\d+)"').Groups[1].Value
                $dr = [regex]::Match($t, '"installdir"\s+"([^"]+)"').Groups[1].Value
                if ($nm -match 'Steamworks|Redistributable|Proton|Steam Linux|SteamVR|Wallpaper Engine|Soundtrack') { continue }
                $tm = [double][regex]::Match($t, '"SizeOnDisk"\s+"(\d+)"').Groups[1].Value
                $lp = [regex]::Match($t, '"LastPlayed"\s+"(\d+)"').Groups[1].Value; $ulj = if ($lp -and [int64]$lp -gt 0) { [DateTimeOffset]::FromUnixTimeSeconds([int64]$lp).LocalDateTime } else { $null }
                $cs = Find-CapaSteam "$sp\appcache\librarycache" $id
                Add-J $nm 'Steam' (Join-Path $l "steamapps\common\$dr") $null $id $null $tm $ulj $cs.C $cs.G
            }
        }
    } catch {}
    foreach ($f in @(Get-ChildItem "$env:ProgramData\Epic\EpicGamesLauncher\Data\Manifests" -Filter *.item -EA SilentlyContinue)) {
        try {
            $j = Get-Content $f.FullName -Raw | ConvertFrom-Json
            if ($j.MainGameAppName -and $j.MainGameAppName -ne $j.AppName) { continue }
            $exe = if ($j.LaunchExecutable) { Join-Path $j.InstallLocation $j.LaunchExecutable } else { $null }
            Add-J $j.DisplayName 'Epic' $j.InstallLocation $exe $null $j.AppName
        } catch {}
    }
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    foreach ($e in @(Get-ItemProperty $paths -EA SilentlyContinue)) {
        if (-not $e.DisplayName -or -not $e.InstallLocation) { continue }
        $pub = "$($e.Publisher)"
        $fonte = if ($pub -match 'Blizzard|Activision') { 'Battle.net' } elseif ($pub -match 'Electronic Arts') { 'EA' } elseif ($pub -match 'Ubisoft') { 'Ubisoft' } elseif ($pub -match 'Riot') { 'Riot' } elseif ($pub -match 'Rockstar') { 'Rockstar' } else { $null }
        if (-not $fonte) { continue }
        if ($e.DisplayName -match '^(Battle\.net|EA app|EA Desktop|Origin|Ubisoft Connect|Riot Client|Rockstar Games Launcher|Riot Vanguard)$') { continue }
        Add-J $e.DisplayName $fonte ("$($e.InstallLocation)".Trim('"')) $null $null $null
    }
    foreach ($dv in @(Get-PSDrive -PSProvider FileSystem -EA SilentlyContinue)) {
        $xb = Join-Path $dv.Root 'XboxGames'
        if (Test-Path $xb) { foreach ($d in @(Get-ChildItem $xb -Directory -EA SilentlyContinue)) { if ($d.Name -notmatch '^(GameSave|Shaders|ShaderCache|Content|\.GamingRoot)$' -and (Get-ChildItem -LiteralPath $d.FullName -Recurse -Depth 2 -Filter *.exe -EA SilentlyContinue | Select-Object -First 1)) { Add-J $d.Name 'Xbox' $d.FullName $null $null $null } } }
    }
    Send 'Jogos' @($out | Sort-Object Id -Unique | Sort-Object Nome)
}
# Tirados da lista: ficam guardados em Cfg.JogosOcultos (Id e Nome) e podem voltar
function Test-JogoOculto([string]$id) { [bool]@(@($script:Cfg.JogosOcultos) | Where-Object { $_ -and "$($_.Id)" -eq $id }).Count }
function Get-JogoLista { @(Get-JogoTodos | Where-Object { $_ -and -not (Test-JogoOculto $_.Id) }) }
function Get-JogoTodos { @(@($script:Jogos) + @($script:Perfis.Values | Where-Object { $_.Fonte -eq 'Manual' } | ForEach-Object { [pscustomobject]$_ })) | Sort-Object Nome }
function Get-Dicas([string]$nome) {
    $gpu = "$($script:HW.Gpu)"
    $up = if ($gpu -match 'RTX\s*(40|50)\d\d') { 'Ative DLSS com Frame Generation (sua placa suporta; precisa do Agendamento de GPU ligado na aba Windows).' } elseif ($gpu -match 'RTX') { 'Ative DLSS no modo Qualidade.' } elseif ($gpu -match 'Radeon|RX\s') { 'Ative FSR no modo Qualidade.' } else { 'Se o jogo tiver FSR, use no modo Qualidade.' }
    $lat = if ($gpu -match 'NVIDIA') { 'Ative o NVIDIA Reflex (Ligado + Boost) para menos atraso nos comandos.' } elseif ($gpu -match 'Radeon|AMD') { 'Ative o AMD Anti-Lag no software da Radeon.' } else { '' }
    $d = switch -Regex ($nome) {
        'Call of Duty|Warzone' { "$up Desligue o streaming de texturas sob demanda para reduzir travadas. Use Tela cheia exclusiva. $lat"; break }
        'Counter-Strike|CS2' { "Use Tela cheia, desligue a sincronização vertical e deixe o FPS bem acima da taxa do monitor. $lat"; break }
        'Fortnite' { "Use o modo DirectX 12. $up $lat Se o FPS cair muito, o modo de renderização Desempenho ajuda."; break }
        'VALORANT|Valorant' { "Desligue o V-Sync e limite o FPS um pouco acima da taxa do monitor. $lat"; break }
        'Grand Theft Auto|GTA' { "Reduza a distância da grama e a qualidade das sombras, que pesam muito. Use Tela cheia. $up"; break }
        'Apex' { "Desligue o V-Sync e use Tela cheia. $lat"; break }
        'Minecraft' { 'No Minecraft Java, o mod Sodium aumenta bastante o FPS. No launcher, dê de 4 a 6 GB de RAM ao jogo (mais do que isso não ajuda).'; break }
        'League of Legends' { 'Limite o FPS a cerca de 2 vezes a taxa do monitor e reduza as sombras se o FPS cair nas lutas.'; break }
        default { "$up $lat Prefira Tela cheia a janela sem bordas, e desligue o V-Sync se o monitor tiver G-Sync ou FreeSync." }
    }
    ("$d" -replace '\s+', ' ').Trim()
}
function Get-PerfilExe($j) {
    $p = $script:Perfis[$j.Id]
    if ($p -and $p.Exe) { return $p.Exe }
    if ($j.Exe) { return $j.Exe }
    if ($script:ExeVisto[$j.Id]) { return $script:ExeVisto[$j.Id] }
    $null
}
# ---------------------------------------------------------------- Exceção do antivírus por jogo (1.2.24): com prazo, só na pasta do jogo e conferida no Defender
# Cfg.AvExc = Id, Nome, Dir, AppId, Fonte, Ate. Só entram aqui as exceções criadas pelo ROdin; as outras não são mexidas.
$script:AvDias = 30
$script:ExcFuncoes = {
# >>> excecao-av
function Get-DirNorm([string]$d) { try { [IO.Path]::GetFullPath($d).TrimEnd('\').ToLowerInvariant() } catch { "$d".TrimEnd('\').ToLowerInvariant() } }
function Test-PastaAmpla([string]$Dir) {
    # pasta que guarda mais do que um jogo: devolve o motivo ou ''
    if (-not $Dir -or $Dir -notmatch '^[A-Za-z]:\\' -or $Dir -match '[\*\?]') { return 'o caminho da pasta não é válido' }
    $n = Get-DirNorm $Dir; if ($n -match '^[a-z]:$') { return 'é o disco inteiro' }
    $win = Get-DirNorm $env:SystemRoot; if ($n -eq $win -or $n.StartsWith("$win\")) { return 'é uma pasta do Windows' }
    if ($n -match '\\(steamapps|steamapps\\common|steamlibrary|steam|xboxgames|epic games|games|jogos|gog games|riot games|ubisoft game launcher\\games)$') { return 'guarda vários jogos ou o próprio launcher, não só este' }
    $f = [Environment]; $esp = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:USERPROFILE, $env:LOCALAPPDATA, $env:APPDATA, $env:TEMP, "$env:USERPROFILE\Downloads", "$env:USERPROFILE\OneDrive", $f::GetFolderPath('Desktop'), $f::GetFolderPath('MyDocuments'), $f::GetFolderPath('MyPictures'), $f::GetFolderPath('MyVideos'), $f::GetFolderPath('MyMusic'), $f::GetFolderPath('CommonDesktopDirectory'), $env:PUBLIC)
    foreach ($e in $esp) { if ($e) { $x = Get-DirNorm $e; if ($n -eq $x -or $x.StartsWith("$n\")) { return 'guarda outros programas ou arquivos seus, não só o jogo' } } }
    ''
}
function Test-ExcecaoAtiva([string]$Dir) { $n = Get-DirNorm $Dir; [bool](@((Get-MpPreference -EA Stop).ExclusionPath | Where-Object { $_ -and (Get-DirNorm $_) -eq $n }).Count) }
function Test-JogoPresente($e) {
    $dir = [string]$e.Dir; $raiz = [IO.Path]::GetPathRoot($dir); if (-not (Test-Path -LiteralPath $raiz)) { return $true }   # disco desconectado: espera o prazo
    if (-not (Test-Path -LiteralPath $dir)) { return $false }
    if ("$($e.Fonte)" -eq 'Steam' -and $e.AppId) { $sa = Split-Path (Split-Path $dir); if ((Split-Path $sa -Leaf) -eq 'steamapps' -and -not (Test-Path -LiteralPath (Join-Path $sa "appmanifest_$($e.AppId).acf"))) { return $false } }
    [bool](Get-ChildItem -LiteralPath $dir -Filter *.exe -Recurse -File -Force -EA SilentlyContinue | Select-Object -First 1)
}
function Get-ExcecaoMotivo($e, [datetime]$Agora) {
    # por que a exceção tem que sair ('' = continua)
    $a = [datetime]::MinValue; if (-not [datetime]::TryParse("$($e.Ate)", [ref]$a) -or $a -le $Agora) { return 'venceu' }
    if (-not (Test-JogoPresente $e)) { return 'desinstalado' }
    ''
}
# >>> excecao-av-fim
}
. $script:ExcFuncoes
function Get-AvExc { , @(@($script:Cfg.AvExc) | Where-Object { $_ -and $_.Dir }) }
function Get-AvExcJogo([string]$Id) { @((Get-AvExc) | Where-Object { "$($_.Id)" -eq $Id })[0] }
function Ask-ExcecaoAv([string]$Nome, [string]$Dir) {
    $j = New-JanelaRodin 540 'Deixar esta pasta sem antivírus?' $Nome $null
    $ate = (Get-Date).AddDays($script:AvDias).ToString('dd/MM/yyyy')
    foreach ($t in @(@("O antivírus deixa de olhar tudo o que estiver em:`n$Dir", '#C8C8D0', 14), @('Se um vírus cair nessa pasta (num mod, num crack ou por outro programa), o Windows pode não avisar nem bloquear.', '#F5B83D', 14), @("O ganho costuma ser pequeno e só no carregamento. O FPS não muda.`nVale até $ate. Depois o ROdin tira a exceção sozinho, na próxima vez que abrir. Se você desinstalar o jogo, ele também tira.", '#9A9AA5', 13))) {
        $x = New-Object Windows.Controls.TextBlock; $x.Text = $t[0]; $x.TextWrapping = 'Wrap'; $x.Foreground = Brush $t[1]; $x.FontSize = $t[2]; $x.Margin = '0,0,0,12'; [void]$j.Corpo.Children.Add($x) }
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
    $bl = New-BotaoRodin "Deixar sem antivírus por $($script:AvDias) dias" 'ghost'; $bl.Add_Click({ param($s) $script:ExcRes = $true; [Windows.Window]::GetWindow($s).Close() })
    $bm = New-BotaoRodin 'Manter protegido'; $bm.IsDefault = $true; $bm.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($bl); [void]$sp.Children.Add($bm); $j.Rodape.Child = $sp; $script:ExcRes = $false; [void]$j.W.ShowDialog(); [bool]$script:ExcRes
}
# Liga ou desliga. Devolve o estado que ficou valendo de verdade.
function Set-ExcecaoAv($p, [bool]$Ligar) {
    $dir = [string]$p.Dir; $id = [string]$p.Id
    if (-not $Ligar) {
        if (-not (Get-AvExcJogo $id)) { return $false }
        try { Remove-MpPreference -ExclusionPath $dir -EA Stop; if (Test-ExcecaoAtiva $dir) { throw 'o Windows manteve a exceção' } }
        catch { Show-Aviso "Não consegui tirar a exceção de $($p.Nome): $($_.Exception.Message)`n`nTire em Segurança do Windows > Proteção contra vírus e ameaças > Gerenciar configurações > Exclusões." 'Antivírus'; return $true }
        $script:Cfg.AvExc = @((Get-AvExc) | Where-Object { "$($_.Id)" -ne $id }); Save-Cfg; Log "$($p.Nome): o antivírus voltou a verificar a pasta."; return $false
    }
    $m = Test-PastaAmpla $dir
    if ($m) { Show-Aviso "Não dá para tirar o antivírus desta pasta:`n$dir`n`nEla $m. Uma exceção aqui deixaria muita coisa sem proteção. Se o jogo está solto nessa pasta, mova para uma pasta só dele e adicione de novo." 'Pasta ampla demais'; return $false }
    try { $ja = Test-ExcecaoAtiva $dir } catch { Show-Aviso "Não consegui falar com o Microsoft Defender: $($_.Exception.Message)`n`nSe você usa outro antivírus, a exceção tem que ser feita nele." 'Antivírus'; return $false }
    if ($ja) { Show-Aviso "Esta pasta já está fora do antivírus, por uma exceção que não foi criada por este botão:`n$dir`n`nO ROdin não mexe nela. Para tirar: Segurança do Windows > Proteção contra vírus e ameaças > Gerenciar configurações > Exclusões." 'Antivírus'; return $false }
    if (-not (Ask-ExcecaoAv ([string]$p.Nome) $dir)) { return $false }
    try { Add-MpPreference -ExclusionPath $dir -EA Stop; if (-not (Test-ExcecaoAtiva $dir)) { throw 'o Windows não aceitou a exceção (pode estar bloqueado pela empresa ou por outra configuração)' } }
    catch { Show-Aviso "O Windows recusou: $($_.Exception.Message)`n`nA pasta continua protegida." 'Antivírus'; return $false }
    $ate = (Get-Date).AddDays($script:AvDias)
    $script:Cfg.AvExc = @(@((Get-AvExc) | Where-Object { "$($_.Id)" -ne $id }) + @([pscustomobject]@{ Id = $id; Nome = "$($p.Nome)"; Dir = $dir; AppId = "$($p.AppId)"; Fonte = "$($p.Fonte)"; Ate = $ate.ToString('s') })); Save-Cfg
    Add-Mudanca 'Jogos' "$($p.Nome): antivírus não verifica a pasta até $($ate.ToString('dd/MM'))" 'verifica' 'não verifica' 'info' $null
    Log "$($p.Nome): pasta sem antivírus até $($ate.ToString('dd/MM/yyyy'))."; $true
}
$jobExcecoes = {
    . ([scriptblock]::Create($Arg.Fun)); $tira = @(); $sumiu = @(); $novas = @(); $falha = @()
    try { $null = Get-MpPreference -EA Stop } catch { return }
    # ligadas por versões antigas do ROdin (sem prazo): passam a valer por 30 dias a partir de agora
    foreach ($v in @($Arg.Antigas)) { if (-not $v) { continue }; if (Test-ExcecaoAtiva $v.Dir) { $v.Ate = (Get-Date).AddDays([int]$Arg.Dias).ToString('s'); $novas += $v } else { $sumiu += $v.Id } }
    foreach ($e in @($Arg.Lista) + $novas) {
        if (-not $e) { continue }; if (-not (Test-ExcecaoAtiva $e.Dir)) { $sumiu += $e.Id; continue }
        $m = Get-ExcecaoMotivo $e (Get-Date); if (-not $m) { continue }
        try { Remove-MpPreference -ExclusionPath $e.Dir -EA Stop; if (Test-ExcecaoAtiva $e.Dir) { throw 'mantida' }; $tira += @{ Id = $e.Id; Nome = $e.Nome; M = $m } } catch { $falha += "$($e.Nome)" }
    }
    if ($tira.Count -or $sumiu.Count -or $novas.Count -or $falha.Count) { Send 'ExcecoesOk' @{ Tira = $tira; Sumiu = $sumiu; Novas = $novas; Falha = $falha } }
}
$Handlers['ExcecoesOk'] = { param($v)
    $fora = @(@($v.Tira | ForEach-Object { "$($_.Id)" }) + @($v.Sumiu | ForEach-Object { "$_" }) | Where-Object { $_ }); $ids = @(@($v.Novas) | Where-Object { $_ } | ForEach-Object { "$($_.Id)" })
    $script:Cfg.AvExc = @(@(@((Get-AvExc) | Where-Object { "$($_.Id)" -notin $ids }) + @(@($v.Novas) | Where-Object { $_ })) | Where-Object { "$($_.Id)" -notin $fora })
    foreach ($i in $fora) { if ($script:Perfis[$i]) { $script:Perfis[$i].Av = $false } }; Save-Perfis
    foreach ($t in @($v.Tira)) { if (-not $t) { continue }; Log "Antivírus: exceção de $($t.Nome) removida ($($t.M))."
        [void](Add-Aviso "$($t.Nome) voltou a ter antivírus" $(if ($t.M -eq 'venceu') { "Os $($script:AvDias) dias acabaram e o ROdin tirou a exceção. Se ainda precisar, ligue de novo em Jogos." } else { 'O jogo não está mais instalado, então o ROdin tirou a exceção da pasta dele.' })) }
    if (@($v.Falha).Count) { [void](Add-Aviso 'Exceção do antivírus não foi tirada' "Não consegui tirar a exceção de: $(@($v.Falha) -join ', '). Tire em Segurança do Windows > Exclusões.") }
    foreach ($n in @($v.Novas)) { if ($n -and "$($n.Id)" -notin $fora) { Log "Antivírus: a exceção de $($n.Nome) agora vale até $(([datetime]$n.Ate).ToString('dd/MM/yyyy'))." } }
    try { if ($script:JogoSel) { Show-Jogo $script:JogoSel } } catch {}
}
function Start-ConferirExcecoes {
    $l = Get-AvExc; $ids = @($l | ForEach-Object { "$($_.Id)" })
    $ant = @($script:Perfis.Values | Where-Object { $_.Av -and "$($_.Id)" -notin $ids } | ForEach-Object { [pscustomobject]@{ Id = "$($_.Id)"; Nome = "$($_.Nome)"; Dir = "$($_.Dir)"; AppId = "$($_.AppId)"; Fonte = "$($_.Fonte)"; Ate = '' } })
    if ($l.Count -or $ant.Count) { Start-Task 'Conferir exceções do antivírus' $jobExcecoes @{ Lista = $l; Antigas = $ant; Dias = $script:AvDias; Fun = $script:ExcFuncoes.ToString() } }
}
function Set-PerfilOpcao($j, [string]$k, $val) {
    $p = $script:Perfis[$j.Id]
    if (-not $p) { $p = @{ Id = $j.Id; Nome = $j.Nome; Fonte = $j.Fonte; Dir = $j.Dir; Exe = (Get-PerfilExe $j); AppId = $j.AppId; Gpu = $false; Prio = $false; Fso = $false; Partida = $false; Av = $false }; $script:Perfis[$j.Id] = $p }
    if ($k -eq 'Exe') {
        # Trocou o executável: move os ajustes já ligados para o novo .exe
        $ligados = @('Gpu', 'Fso', 'Prio' | Where-Object { $p[$_] })
        foreach ($o in $ligados) { Set-PerfilOpcao $j $o $false; $script:Perfis[$j.Id] = $p }
        $p.Exe = $val; $p.ExeManual = $true; $script:Perfis[$j.Id] = $p
        foreach ($o in $ligados) { Set-PerfilOpcao $j $o $true }
        Save-Perfis; Log "$($j.Nome): executável definido como $val"; return
    }
    $p[$k] = $val
    $exe = $p.Exe
    try {
        if ($k -in 'Gpu', 'Fso') {
            $rk = if ($k -eq 'Gpu') { 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' } else { 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers' }
            $ki = Get-Item -LiteralPath $rk -EA SilentlyContinue; $va = if ($ki) { "$($ki.GetValue($exe))" } else { '' }
            $novo = if ($k -eq 'Gpu') { Edit-GpuPref $va ([bool]$val) } else { Edit-FsoLayer $va ([bool]$val) }
            if ($novo) { Set-Reg $rk $exe $novo 'String' } elseif ($ki -and $va) { Remove-ItemProperty -LiteralPath $rk -Name $exe -EA SilentlyContinue }
        }
        if ($k -eq 'Prio') { $rk = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$(Split-Path $exe -Leaf)\PerfOptions"; if ($val) { Set-Reg $rk 'CpuPriorityClass' 3 'DWord' } else { Remove-Item -Path $rk -Recurse -EA SilentlyContinue } }
        if ($k -eq 'Av') { $p.Av = $false; $p.Av = [bool](Set-ExcecaoAv $p ([bool]$val)) }
        if ($k -in 'Gpu', 'Fso', 'Prio', 'Partida') { Log ("{0}: {1} {2}" -f $j.Nome, $(if ($val) { 'ligado' } else { 'desligado' }), @{ Gpu = '(placa de vídeo dedicada)'; Fso = '(otimizações de tela cheia desligadas)'; Prio = '(prioridade alta)'; Partida = '(Modo Partida automático)' }[$k]) }
    } catch { if ($k -in 'Gpu', 'Fso', 'Prio') { $p[$k] = -not [bool]$val }; Log "Erro ao ajustar $($j.Nome): $($_.Exception.Message)" }
    if (-not ($p.Gpu -or $p.Prio -or $p.Fso -or $p.Partida -or $p.Av) -and $p.Fonte -ne 'Manual' -and -not $p.ExeManual) { $script:Perfis.Remove($j.Id) }
    Save-Perfis
    Show-Jogos
}
function Clear-ShaderJogo($j) {
    if ($j.Fonte -eq 'Steam' -and $j.AppId) {
        $sc = Join-Path (Split-Path (Split-Path $j.Dir)) "shadercache\$($j.AppId)"
        if (Test-Path -LiteralPath $sc) { Remove-Item -LiteralPath $sc -Recurse -Force -EA SilentlyContinue; Log "Cache de shaders do $($j.Nome) limpo. O primeiro carregamento vai demorar um pouco mais." }
        else { Log "O $($j.Nome) não tem cache de shaders do Steam para limpar." }
        return
    }
    if (-not (Confirm "Este jogo não tem cache de shaders próprio. Limpar o cache de shaders do Windows e da placa de vídeo?`n`nVale para todos os jogos: eles recompilam os shaders na próxima abertura, e o primeiro carregamento fica mais lento.")) { return }
    Start-Task 'Limpar cache de shaders' { foreach ($d in $Arg) { Get-ChildItem -LiteralPath $d -Force -EA SilentlyContinue | Remove-Item -Recurse -Force -EA SilentlyContinue }; Log 'Cache de shaders limpo.' } @("$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache", "$env:LOCALAPPDATA\AMD\DxcCache", "$env:LOCALAPPDATA\AMD\VkCache")
}
function Get-DiscoInfo([string]$path) {
    $l = ([IO.Path]::GetPathRoot($path)).Substring(0, 1).ToUpper()
    if (-not $script:DiscoCache) { $script:DiscoCache = @{} }
    if ($script:DiscoCache.ContainsKey($l)) { return $script:DiscoCache[$l] }
    $r = @{ L = $l; Tipo = ''; Rapido = $false; Livre = 0 }
    try { $pd = Get-Partition -DriveLetter $l -EA Stop | Get-Disk -EA Stop; $ph = Get-PhysicalDisk -EA Stop | Where-Object { $_.DeviceId -eq "$($pd.Number)" } | Select-Object -First 1
          $r.Tipo = if ("$($ph.BusType)" -eq 'NVMe') { 'NVMe' } elseif ("$($ph.MediaType)" -eq 'HDD') { 'HD' } else { "$($ph.BusType) SSD" -replace '^SATA SSD$', 'SATA SSD' }; $r.Rapido = "$($ph.BusType)" -eq 'NVMe' } catch {}
    try { $r.Livre = (Get-PSDrive $l -EA Stop).Free } catch {}
    $script:DiscoCache[$l] = $r; $r
}
function Get-CodChecklist {
    $res = @{}
    $pastas = @("$env:LOCALAPPDATA\Activision\Call of Duty\players", "$([Environment]::GetFolderPath('MyDocuments'))\Call of Duty\players", "$env:USERPROFILE\Documents\Call of Duty\players")
    $f = $null; foreach ($p in $pastas) { if (Test-Path -LiteralPath $p) { $f = Get-ChildItem -LiteralPath $p -Filter 's.1.0.cod*.txt' -EA SilentlyContinue | Where-Object { $_.Name -match '\.txt$' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1; if ($f) { break } } }
    if (-not $f) { return $null }
    $txt = Get-Content -LiteralPath $f.FullName -Raw -EA SilentlyContinue
    $res.Dlss = $txt -match '(?im)^\s*(DLSSPerfMode\w*@\d+[;\d]*\s*=\s*Maximum Quality|\w*DLSS\w*\s*@?\d*\s*=\s*"?(Quality|Qualidade|2))\b'
    $res.Reflex = $txt -match '(?im)^\s*\w*Reflex\w*\s*@?\d*[;\d]*\s*=\s*"?(Enabled \+ boost|Enabled.?Boost|On.?Boost|Boost|2)\b'
    $res.Tela = $txt -match '(?im)^\s*\w*(DisplayMode|WindowMode|Fullscreen)\w*\s*@?\d*\s*=\s*"?(Fullscreen|Exclusive|0)\b'
    $res.Arquivo = $f.Name; $res
}
. (Join-Path $OdinDir 'modulos\Jogos.ps1')
. (Join-Path $OdinDir 'modulos\ConfigJogo.ps1')
. (Join-Path $OdinDir 'modulos\Audio.ps1')
. (Join-Path $OdinDir 'modulos\Boot.ps1')
$btnJogosScan.Add_Click({ $tJogosQtd.Text = 'Procurando jogos...'; $tJogosQtd.Visibility = 'Visible'; Start-Task 'Procurar jogos' $jobJogos })
$btnJogoAdd.Add_Click({
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Executável do jogo (*.exe)|*.exe'
    if (-not $d.ShowDialog()) { return }
    $dir = Split-Path $d.FileName; $nome = [IO.Path]::GetFileNameWithoutExtension($d.FileName)
    try { $vi = (Get-Item -LiteralPath $d.FileName).VersionInfo; if ($vi.ProductName -and $vi.ProductName.Length -lt 50) { $nome = $vi.ProductName.Trim() } } catch {}
    $id = ("manual|$dir").ToLower()
    $script:Perfis[$id] = @{ Id = $id; Nome = $nome; Fonte = 'Manual'; Dir = $dir; Exe = $d.FileName; AppId = $null; Gpu = $false; Prio = $false; Fso = $false; Partida = $false; ExeManual = $true }
    Save-Perfis; Show-Jogos; Select-Jogo $id
})

# Detecção automática: abriu um jogo conhecido -> aplica o perfil; fechou -> volta tudo
function Notify-Acao([string]$title, [string]$text, [scriptblock]$acao, [string]$link, [string]$botao = 'Abrir') {
    if (Get-Command Add-Aviso -EA SilentlyContinue) { try { if (Add-Aviso $title $text $link $botao) { return } } catch {} }
    if ($link -and (Show-Toast $title $text @(@($botao, $link), @('Dispensar', '')) $link)) { return }
    $script:BalloonAcao = $acao; try { $script:Tray.ShowBalloonTip(8000, $title, $text, 'Info') } catch {} }
function Register-RodinProtocolo {
    try { $k = 'HKCU:\Software\Classes\rodin'; New-Item -Path "$k\shell\open\command" -Force | Out-Null
        Set-ItemProperty -Path $k -Name '(default)' -Value 'URL:ROdin'; Set-ItemProperty -Path $k -Name 'URL Protocol' -Value ''
        Set-ItemProperty -Path "$k\shell\open\command" -Name '(default)' -Value "`"$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script:OdinPs1`" -Abrir `"%1`"" } catch {}
}
function Show-Toast([string]$titulo, [string]$texto, [object[]]$botoes, [string]$link) {
    if ($script:Cfg.ToastDesligado) { return $false }
    try {
        $null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
        $null = [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
        $esc = { param($s) [Security.SecurityElement]::Escape([string]$s) }
        $acoes = (@($botoes) | ForEach-Object { if ($_[1]) { "<action content=`"$(& $esc $_[0])`" activationType=`"protocol`" arguments=`"$(& $esc $_[1])`"/>" } else { "<action content=`"$(& $esc $_[0])`" activationType=`"system`" arguments=`"dismiss`"/>" } }) -join ''
        $xml = "<toast activationType=`"protocol`" launch=`"$(& $esc $link)`"><visual><binding template=`"ToastGeneric`"><text>$(& $esc $titulo)</text><text>$(& $esc $texto)</text></binding></visual><actions>$acoes</actions></toast>"
        $d = New-Object Windows.Data.Xml.Dom.XmlDocument; $d.LoadXml($xml)
        # nome e ícone do ROdin na notificação (antes aparecia como "Windows PowerShell")
        $aumid = 'Rennan.ROdin'; $ka = "HKCU:\Software\Classes\AppUserModelId\$aumid"; $im = Join-Path $DataDir 'logo-256.png'
        if (-not (Test-Path $ka)) { New-Item -Path $ka -Force | Out-Null }; Set-ItemProperty -Path $ka -Name DisplayName -Value 'ROdin'; if (Test-Path -LiteralPath $im) { Set-ItemProperty -Path $ka -Name IconUri -Value $im }
        $nt = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($aumid)
        if ("$($nt.Setting)" -ne 'Enabled') { return $false }   # notificações desligadas no Windows: usa o balão
        $nt.Show((New-Object Windows.UI.Notifications.ToastNotification $d)); return $true
    } catch { return $false }
}
function Invoke-RodinLink([string]$l) {
    $l = "$l".Trim() -replace '^rodin:(//)?', '' -replace '/$', ''; if (-not $l) { return }
    $win.Show(); if ($win.WindowState -eq 'Minimized') { $win.WindowState = 'Normal' }; $win.Activate() | Out-Null
    switch -Regex ($l) { '^acao/atualizar$' { Invoke-UpdLink 'atualizar'; return } '^acao/reabrir$' { Invoke-PartidaReabrir; return } '^acao/loadouts$' { Go-Page 'pOtimizar|load'; return } '^acao/novidades$' { Invoke-UpdLink 'novidades'; return } '^acao/ram$' { try { [void][OdinNative.Mem]::PurgeStandby(); Log 'Memória em espera liberada.' } catch {} } '^acao/limpeza$' { try { Start-LimpezaRapida } catch {} } '^p[A-Za-z]+' { Go-Page $l } }
}
$script:AbrirTimer = New-Object Windows.Threading.DispatcherTimer; $script:AbrirTimer.Interval = [TimeSpan]::FromMilliseconds(700)
$script:AbrirTimer.Add_Tick({
    # clicaram no ícone com o ROdin já aberto: traz a janela para a frente
    if ($script:RodinUnico -and $script:RodinUnico.WaitOne(0)) { Show-Odin; $tp = $win.Topmost; $win.Topmost = $true; $win.Topmost = $tp; Log 'O ROdin já estava aberto: mostrei a janela.' }
    $fa = Join-Path $env:TEMP 'rodin-abrir.txt'; if (Test-Path $fa) { $l = (Get-Content $fa -Raw -EA SilentlyContinue); Remove-Item $fa -Force -EA SilentlyContinue; Invoke-RodinLink "$l".Trim() }
    # aviso do overlay: jogo em tela cheia exclusiva (o overlay não aparece nesse modo)
    $fo = Join-Path $env:APPDATA 'Odin\overlay-aviso.txt'
    if (Test-Path $fo) { $mo = "$(Get-Content $fo -Raw -Encoding UTF8 -EA SilentlyContinue)".Trim(); Remove-Item $fo -Force -EA SilentlyContinue; if ($mo) { Log "Overlay: $mo"; Notify 'O overlay não aparece neste jogo' $mo } }
    # arquivos do "Enviar para": vão para a fila do Converter
    $fq = Join-Path $env:TEMP 'rodin-arquivos.txt'
    if (Test-Path $fq) {
        $lst = @(Get-Content $fq -Encoding UTF8 -EA SilentlyContinue | Where-Object { $_ -and (Test-Path -LiteralPath $_) }); Remove-Item $fq -Force -EA SilentlyContinue
        if ($lst.Count) { try { Go-Page 'pConversor|conv'; Add-CvArquivos $lst; $win.Activate() | Out-Null } catch { Write-ErroTela 'Enviar para' $_ } }
    }
})
function Format-Dur($ts) { if ($ts.TotalHours -ge 1) { '{0} h {1:00} min' -f [int][math]::Floor($ts.TotalHours), $ts.Minutes } else { '{0} min' -f [int][math]::Max(1, [math]::Round($ts.TotalMinutes)) } }
function Watch-Jogos {
    if ($script:JogoAtivo) {
        if (-not (Get-Process -Id $script:JogoAtivo.Pid -EA SilentlyContinue)) { End-JogoSessao } else { Update-JogoCards }
        return
    }
    $lista = @(Get-JogoLista | Where-Object { $_.Dir })
    if (-not $lista.Count) { return }
    foreach ($pr in @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 })) {
        $path = $null; try { $path = $pr.Path } catch {}
        if (-not $path) { continue }
        if ($path -match '(?i)launcher|bootstrap|crash(handler|report|sender|logs|pad|dump)|report(er|ing)|setup|unins|helper|updater|redist|anticheat|easyanticheat|battleye') { continue }
        $lp = $path.ToLower()
        $j = $lista | Where-Object { $lp.StartsWith(("$($_.Dir)".TrimEnd('\') + '\').ToLower()) } | Select-Object -First 1
        if ($j) { Start-JogoSessao $j $pr; return }
    }
}
function Start-JogoSessao($j, $pr) {
    $script:ExeVisto[$j.Id] = $pr.Path
    $p = $script:Perfis[$j.Id]
    if ($p -and -not $p.Exe) { $p.Exe = $pr.Path; Save-Perfis }
    try { Test-ExeAberto $j $p $pr.Path } catch { Log "Conferir .exe aberto: $($_.Exception.Message)" }
    $s = @{ Id = $j.Id; Nome = $j.Nome; Pid = $pr.Id; Inicio = (Get-Date); Partida = $false; Perfil = [bool]$p; Itens = @() }
    if ($p) {
        if ($p.Gpu) { $s.Itens += 'placa de vídeo dedicada' }
        if ($p.Prio) { $s.Itens += 'prioridade alta' }
        if ($p.Fso) { $s.Itens += 'tela cheia sem otimizações' }
        if ($p.Partida -and -not $script:Partida) {
            if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }
            $gp = $txtGameProc.Text; $gpath = $txtGamePath.Text; $l = $oLaunch.IsChecked
            $oLaunch.IsChecked = $false; $txtGameProc.Text = $pr.ProcessName
            Start-Partida -SemFechar:(Test-JogoAntes $pr)
            $oLaunch.IsChecked = $l; $txtGameProc.Text = $gp; $txtGamePath.Text = $gpath; $script:Cfg.GameProc = $gp; $script:Cfg.GamePath = $gpath; Save-Cfg
            if ($script:Partida) { $script:Partida.Perfil = $true; $script:Partida.Prio = $false; $s.Partida = $true; $s.Itens += 'Modo Partida' }
        }
        Notify "Perfil do $($j.Nome) aplicado" $(if ($s.Itens.Count) { ($s.Itens -join ', ') } else { 'Nenhum ajuste ligado neste perfil.' })
    } elseif (-not $script:JogoPerguntado[$j.Id]) {
        $script:JogoPerguntado[$j.Id] = $true; $script:BalloonJogo = $j.Id
        Notify-Acao "Detectei $($j.Nome)" 'Clique aqui para criar um perfil com ajustes para este jogo.' { Show-Odin; Go-Page 'pOtimizar'; Set-OtzTab 'Jogos'; Select-Jogo $script:BalloonJogo }
    }
    $script:JogoAtivo = $s
    Update-JogoCards
}
function End-JogoSessao {
    $s = $script:JogoAtivo; $script:JogoAtivo = $null
    try { Add-CjPartida $s.Id $s.Inicio ((Get-Date) - $s.Inicio).TotalMinutes } catch {}
    try { $j = Get-CjPorId $s.Id; if ($j) { Test-AuJogo $j } } catch { Log "Áudio do jogo: $($_.Exception.Message)" }
    $txt = "Partida de $(Format-Dur ((Get-Date) - $s.Inicio))."
    if ($s.Partida -and $script:Partida -and $script:Partida.Perfil) { Stop-Partida; $txt = "Ajustes restaurados. $txt" }
    if ($s.Perfil) { Notify "$($s.Nome) fechado" $txt }
    Update-JogoCards
}
function Undo-JogoSessao {
    $s = $script:JogoAtivo; if (-not $s) { return }
    if ($s.Partida -and $script:Partida -and $script:Partida.Perfil) { Stop-Partida }
    $s.Partida = $false; $s.Itens = @($s.Itens | Where-Object { $_ -ne 'Modo Partida' })
    Log 'Modo Partida desfeito. A placa dedicada, a prioridade e a tela cheia continuam valendo para este jogo; mude no perfil se quiser.'
    Update-JogoCards
}
function Update-JogoCards {
    foreach ($bd in @($bdJogoAtivoP, $bdJogoAtivoJ)) {
        $s = $script:JogoAtivo
        if (-not $s) { $bd.Visibility = 'Collapsed'; $bd.Child = $null; continue }
        $bd.Visibility = 'Visible'
        $dp = New-Object Windows.Controls.DockPanel
        $bt = New-Object Windows.Controls.Button; $bt.Style = $win.FindResource('Ghost'); $bt.VerticalAlignment = 'Center'; $bt.Margin = '8,0,0,0'
        if ($s.Partida) { $bt.Content = 'Desfazer agora'; $bt.Add_Click({ Undo-JogoSessao }) }
        elseif (-not $s.Perfil) { $bt.Content = 'Criar perfil'; $bt.Add_Click({ $id = $script:JogoAtivo.Id; Go-Page 'pOtimizar'; Set-OtzTab 'Jogos'; Select-Jogo $id }) }
        else { $bt.Content = 'Ver perfil'; $bt.Add_Click({ $id = $script:JogoAtivo.Id; Go-Page 'pOtimizar'; Set-OtzTab 'Jogos'; Select-Jogo $id }) }
        [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$dp.Children.Add($bt)
        $ic = New-Object Windows.Controls.TextBlock; $ic.Text = [string][char]0xE7FC; $ic.FontFamily = $win.FindResource('Icons'); $ic.FontSize = 22; $ic.Foreground = Brush '#6CCB5F'; $ic.VerticalAlignment = 'Center'; $ic.Margin = '0,0,14,0'
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$dp.Children.Add($ic)
        $sp = New-Object Windows.Controls.StackPanel
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = "Jogo em andamento: $($s.Nome)"; $t1.FontSize = 15; $t1.FontWeight = 'SemiBold'; [void]$sp.Children.Add($t1)
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Style = $win.FindResource('Sub'); $t2.FontSize = 12
        $t2.Text = "Aberto há $(Format-Dur ((Get-Date) - $s.Inicio))  ·  " + $(if ($s.Perfil) { if ($s.Itens.Count) { 'Ativo: ' + ($s.Itens -join ', ') } else { 'perfil sem ajustes ligados' } } else { 'sem perfil' })
        [void]$sp.Children.Add($t2); [void]$dp.Children.Add($sp)
        $bd.Child = $dp
    }
}

# fim: JogosPerfis

# Teste da Central de jogos: regras de recomendação, contas do histórico e edição do Registro sem apagar o que já existia
$ErrorActionPreference = 'Stop'
$txt = [IO.File]::ReadAllText("$(Split-Path $PSScriptRoot)\modulos\Jogos.ps1")
. ([scriptblock]::Create([regex]::Match($txt, '(?s)# >>> central-jogos\r?\n(.*?)# >>> central-jogos-fim').Groups[1].Value))
[Threading.Thread]::CurrentThread.CurrentCulture = 'pt-BR'; Add-Type -AssemblyName PresentationFramework
$falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
Ok ((Edit-GpuPref '' $true) -eq 'GpuPreference=2;') 'placa dedicada em valor vazio'
Ok ((Edit-GpuPref 'SwapEffectUpgradeEnable=1;GpuPreference=1;' $true) -eq 'GpuPreference=2;SwapEffectUpgradeEnable=1;') 'guarda as outras opções gráficas do jogo'
Ok ((Edit-GpuPref 'GpuPreference=2;' $false) -eq '') 'desligar limpa o valor'; Ok ((Edit-GpuPref 'GpuPreference=2;SwapEffectUpgradeEnable=1;' $false) -eq 'SwapEffectUpgradeEnable=1;') 'desligar deixa o resto'
Ok ((Edit-FsoLayer '~ RUNASADMIN HIGHDPIAWARE' $true) -eq '~ RUNASADMIN HIGHDPIAWARE DISABLEDXMAXIMIZEDWINDOWEDMODE') 'guarda "executar como administrador"'
Ok ((Edit-FsoLayer '~ RUNASADMIN DISABLEDXMAXIMIZEDWINDOWEDMODE' $false) -eq '~ RUNASADMIN') 'desligar deixa as outras opções'; Ok ((Edit-FsoLayer '~ DISABLEDXMAXIMIZEDWINDOWEDMODE' $false) -eq '') 'desligar sem mais nada limpa'
$b = @{ Exe = 'C:\j\a.exe'; NGpu = 1; Gpu = 'RTX 4060 Ti'; Hags = 1; HagsRec = $true; HagsFg = $true; Modo = $true; Dvr = $false; Partida = $false }
$l = Get-CjLinhas $b; $m = @($l | Where-Object { $_.Muda } | ForEach-Object { $_.K })
Ok (($m -join ',') -eq 'Partida,gamedvr,hags') "recomenda só o que falta ($($m -join ', '))"
Ok (-not @($l | Where-Object { $_.K -eq 'power' -or $_.Nome -match 'energia Desempenho|ntiv' }).Count) 'plano de energia e antivírus não entram no Otimizar'
Ok (@($l | Where-Object { $_.K -eq 'Gpu' -and -not $_.Muda -and $_.Efeito -eq 'sem efeito aqui' }).Count -eq 1) 'com uma placa só, avisa que não faz diferença'
$c = $b.Clone(); $c.NGpu = 2; Ok (@(Get-CjLinhas $c | ForEach-Object { $_ } | Where-Object { $_.K -eq 'Gpu' -and $_.Muda }).Count -eq 1) 'com duas placas, recomenda a dedicada'
$c.Exe = $null; Ok (@(Get-CjLinhas $c | ForEach-Object { $_ } | Where-Object { $_.K -eq 'Gpu' -and -not $_.Muda -and $_.Trava }).Count -eq 1) 'sem o .exe, o ajuste fica travado'
$c = $b.Clone(); $c.Hags = 2; $c.Dvr = $true; $c.Partida = $true; Ok (-not @(Get-CjLinhas $c | ForEach-Object { $_ } | Where-Object { $_.Muda }).Count) 'tudo certo: nada a mudar'
$c.HagsRec = $false; $c.Hags = $null; Ok (@(Get-CjLinhas $c | ForEach-Object { $_ } | Where-Object { $_.K -eq 'hags' -and $_.Hoje -eq 'Padrão do Windows' -and -not $_.Muda }).Count -eq 1) 'placa antiga: agendamento é opcional'
$p = @([pscustomobject]@{ Id = 'a'; Ini = '2026-12-20T20:00:00'; Min = 90 }, [pscustomobject]@{ Id = 'a'; Ini = '2026-12-22T20:00:00'; Min = 40 }, [pscustomobject]@{ Id = 'a'; Ini = '2026-11-30T20:00:00'; Min = 500 }, [pscustomobject]@{ Id = 'b'; Ini = '2026-12-22T20:00:00'; Min = 5 }, [pscustomobject]@{ Id = 'a'; Ini = 'xx'; Min = 5 })
$x = Get-CjMes $p 'a' ([datetime]'2026-12-23'); Ok ($x.Min -eq 130 -and $x.N -eq 2 -and $x.Ult.Day -eq 22) 'soma só as partidas do mês e do jogo'
Ok ((Format-CjMin 130) -eq '2 h 10 min' -and (Format-CjMin 45) -eq '45 min' -and (Format-CjMin 1265) -eq '21 h') 'tempo por extenso'
Ok ((Get-NvVersao '32.0.15.6094') -eq '560.94' -and (Get-NvVersao '32.0.16.1047') -eq '610.47') 'versão do driver NVIDIA'
[Threading.Thread]::CurrentThread.CurrentCulture = 'pt-BR'
$g = Get-CjLargura 1.15; Ok ($g.IsStar -and $g.Value -eq 1.15) 'coluna proporcional certa no Windows em português'; $g = Get-CjLargura (-92); Ok ($g.IsAbsolute -and $g.Value -eq 92) 'coluna de largura fixa'
$todos = @(Get-ChildItem "$(Split-Path $PSScriptRoot)\modulos" -Filter *.ps1 | ForEach-Object { $_.FullName }) + "$(Split-Path $PSScriptRoot)\Odin.ps1"
Ok (-not @($todos | Where-Object { [IO.File]::ReadAllText($_) -match 'GridLengthConverter' }).Count) 'nenhuma largura de coluna lida de texto'
# capas da Steam: formato novo (subpastas), antigo e sem capa
$o = [IO.File]::ReadAllText("$(Split-Path $PSScriptRoot)\Odin.ps1"); . ([scriptblock]::Create([regex]::Match($o, '(?s)# >>> capas-steam\r?\n(.*?)# >>> capas-steam-fim').Groups[1].Value))
$b = Join-Path $env:TEMP "capas-$PID"; function Arq($p, $kb, $dias) { $f = Join-Path $b $p; New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null; [IO.File]::WriteAllBytes($f, (New-Object byte[] ($kb * 1KB))); (Get-Item $f).LastWriteTime = (Get-Date).AddDays(-$dias) }
Arq '570\aaa\library_header.jpg' 30 9; Arq '570\bbb\library_header.jpg' 33 1; Arq '570\ccc\library_hero.jpg' 220 1; Arq '570\ccc\library_hero_blur.jpg' 3 1; Arq '570\xyz.jpg' 1 1; Arq '10\header.jpg' 20 1; Arq '20_header.jpg' 20 1; Arq '30\q\library_hero.jpg' 90 1; Arq '40\logo.jpg' 9 1
$c = Find-CapaSteam $b '570'; Ok ($c.C -like '*bbb\library_header.jpg' -and $c.G -like '*ccc\library_hero.jpg') 'capa no formato novo da Steam, a mais recente'
Ok ((Find-CapaSteam $b '10').C -like '*10\header.jpg' -and (Find-CapaSteam $b '20').C -like '*20_header.jpg') 'capas nos formatos antigos'; Ok ((Find-CapaSteam $b '30').C -like '*library_hero.jpg') 'só a imagem larga: usa ela'
Ok ($null -eq (Find-CapaSteam $b '40').C -and $null -eq (Find-CapaSteam $b '99').C) 'sem capa: não inventa'; Remove-Item $b -Recurse -Force
if ($falhas) { throw "$falhas falha(s) na Central de jogos" }; 'Central de jogos: tudo certo.'

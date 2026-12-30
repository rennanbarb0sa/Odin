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
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$o = (Get-TextoOdin (Split-Path $PSScriptRoot)); . ([scriptblock]::Create([regex]::Match($o, '(?s)# >>> capas-steam\r?\n(.*?)# >>> capas-steam-fim').Groups[1].Value))
$b = Join-Path $env:TEMP "capas-$PID"; function Arq($p, $kb, $dias) { $f = Join-Path $b $p; New-Item -ItemType Directory -Force (Split-Path $f) | Out-Null; [IO.File]::WriteAllBytes($f, (New-Object byte[] ($kb * 1KB))); (Get-Item $f).LastWriteTime = (Get-Date).AddDays(-$dias) }
Arq '570\aaa\library_header.jpg' 30 9; Arq '570\bbb\library_header.jpg' 33 1; Arq '570\ccc\library_hero.jpg' 220 1; Arq '570\ccc\library_hero_blur.jpg' 3 1; Arq '570\xyz.jpg' 1 1; Arq '10\header.jpg' 20 1; Arq '20_header.jpg' 20 1; Arq '30\q\library_hero.jpg' 90 1; Arq '40\logo.jpg' 9 1
$c = Find-CapaSteam $b '570'; Ok ($c.C -like '*bbb\library_header.jpg' -and $c.G -like '*ccc\library_hero.jpg') 'capa no formato novo da Steam, a mais recente'
Ok ((Find-CapaSteam $b '10').C -like '*10\header.jpg' -and (Find-CapaSteam $b '20').C -like '*20_header.jpg') 'capas nos formatos antigos'; Ok ((Find-CapaSteam $b '30').C -like '*library_hero.jpg') 'só a imagem larga: usa ela'
Ok ($null -eq (Find-CapaSteam $b '40').C -and $null -eq (Find-CapaSteam $b '99').C) 'sem capa: não inventa'; Remove-Item $b -Recurse -Force
# .exe certo: listas reais (nomes e tamanhos) do Dota 2 e do Call of Duty, e casos comuns
. ([scriptblock]::Create([regex]::Match($o, '(?s)# >>> exe-principal\r?\n(.*?)# >>> exe-principal-fim').Groups[1].Value))
function L($x) { @($x | ForEach-Object { @{ P = "C:\j\$($_[0]).exe"; B = ($_[0] -split '\\')[-1]; T = [double]$_[1]; N = ($_[0] -split '\\').Count } }) }
$d = Select-MainExe (L @(@('dmxconvert', 1181336), @('game\bin\win64\dota2', 988312), @('game\bin\win64\dota2cfg', 1306264), @('resourcecopy', 1409176), @('resourceinfo', 3652248), @('vconsole2', 5607064), @('vrad3', 165528))) 'Dota 2'; Ok ($d.P -like '*\dota2.exe' -and $d.C -and -not $d.Ops.Count) "Dota 2: $(Split-Path $d.P -Leaf)"
$d = Select-MainExe (L @(@('CODBrokerService', 172536), @('CODSecureAttestationWizard', 67342808), @('CrashLogsGenerator', 76059296), @('bootstrapper_installer', 7225336), @('cod', 225887216), @('codCrashHandler', 1627120), @('codinstallcleaner', 3720184), @('cod25\cod25-cod', 492837880), @('sp26\sp26-cod', 228274160))) "Call of Duty$([char]0xAE)"; Ok ($d.P -like '*\j\cod.exe' -and $d.C -and $d.Ops.Count -eq 3 -and $d.Ops[0] -like '*\cod.exe') "Call of Duty: $(Split-Path $d.P -Leaf), $($d.Ops.Count) jogos na pasta"
$d = Select-MainExe (L @(@('TEKKEN 7', 180000), @('TekkenGame\Binaries\Win64\TekkenGame-Win64-Shipping', 90MB))) 'TEKKEN 7'; Ok ($d.P -like '*Shipping.exe') 'Unreal: o .exe de verdade, não o da raiz'
$d = Select-MainExe (L @(@('TslGame\Binaries\Win64\TslGame', 80MB), @('TslGame\Binaries\Win64\TslGame_BE', 2MB), @('ExecPubg', 900000))) 'PUBG: BATTLEGROUNDS'; Ok ($d.P -like '*\TslGame.exe' -and -not $d.C) 'sem nome parecido: o maior, sem certeza'
$d = Select-MainExe (L @(@('CrashBandicoot', 40MB), @('UnityCrashHandler64', 1.2MB))) 'Crash Bandicoot'; Ok ($d.P -like '*CrashBandicoot.exe') 'jogo com Crash no nome não é descartado'; Ok ($null -eq (Select-MainExe (L @(, @('setup', 9MB))) 'X').P) 'só instalador: não escolhe'
$pf = @{ Exe = 'C:\d\dota2cfg.exe'; Fonte = 'Steam' }; $jg = @{ Exe = 'C:\d\dota2.exe'; ExeCerto = $true }; Ok ((Get-CjExeNovo $pf $jg) -eq 'C:\d\dota2.exe') 'perfil com .exe errado é corrigido'
$pf.ExeManual = $true; Ok ((Get-CjExeNovo $pf $jg) -eq '') 'o que a pessoa escolheu à mão não muda'; $pf.ExeManual = $false; $jg.ExeCerto = $false; Ok ((Get-CjExeNovo $pf $jg) -eq '') 'sem certeza, não troca'
# evento de desligamento: campos sem nome
$fd = [regex]::Match($o, '(?m)^\s*function Dados\(\$e\) .*$').Value; . ([scriptblock]::Create($fd)); $ev = New-Object psobject; $ev | Add-Member ScriptMethod ToXml { "<Event xmlns='http://schemas.microsoft.com/win/2004/08/events/event'><EventData><Data>08:13:52</Data><Data>$([char]0x200E)23/$([char]0x200E)12/$([char]0x200E)2026</Data></EventData></Event>" }
$q = Dados $ev; $s = ("$($q['p1']) $($q['p0'])" -replace '[\u200e\u200f]', '').Trim(); Ok ([datetime]::Parse($s, [Globalization.CultureInfo]'pt-BR') -eq [datetime]'2026-12-23 08:13:52') "hora do desligamento: $s"
if ($falhas) { throw "$falhas falha(s) na Central de jogos" }; 'Central de jogos: tudo certo.'

# Teste da Central de jogos: regras de recomendação, contas do histórico e edição do Registro sem apagar o que já existia
$ErrorActionPreference = 'Stop'
$txt = [IO.File]::ReadAllText("$(Split-Path $PSScriptRoot)\modulos\Jogos.ps1")
. ([scriptblock]::Create([regex]::Match($txt, '(?s)# >>> central-jogos\r?\n(.*?)# >>> central-jogos-fim').Groups[1].Value))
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
if ($falhas) { throw "$falhas falha(s) na Central de jogos" }; 'Central de jogos: tudo certo.'

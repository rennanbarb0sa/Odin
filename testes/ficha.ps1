# Ficha do PC e Linha do tempo
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$tj = (Get-TextoOdin (Split-Path $PSScriptRoot)); foreach ($b in 'ficha', 'tl') { . ([scriptblock]::Create([regex]::Match($tj, "(?s)# >>> $b\r?\n(.*?)# >>> $b-fim").Groups[1].Value)) }
$h = [datetime]'2026-12-24'
Ok (-not (Get-WinSuporte '24H2' 26100 'Microsoft Windows 11 Pro' $h).Ok) '24H2 Pro já parou'; Ok ((Get-WinSuporte '24H2' 26100 'Microsoft Windows 11 Enterprise' $h).Ok) '24H2 Enterprise ainda recebe'; Ok ((Get-WinSuporte '25H2' 26200 'Microsoft Windows 11 Pro' $h).Ok) '25H2 recebe'
Ok ((Get-WinSuporte '22H2' 19045 'Microsoft Windows 10 Pro' $h).Ate.Year -eq 2025) 'Windows 10 22H2 não se confunde com o 11'; Ok ($null -eq (Get-WinSuporte '99H9' 30000 'Microsoft Windows 11 Pro' $h)) 'versão desconhecida: não afirma'; Ok ($null -eq (Get-WinSuporte '24H2' 26100 'Microsoft Windows Server 2025' $h)) 'Server: não afirma'
$b1 = "    FB Memory Usage`n        Total                             : 8188 MiB`n    BAR1 Memory Usage`n        Total                             : {0} MiB`n        Used : 1 MiB"
Ok ((Get-Rebar ($b1 -f 8192)) -eq $true) 'Resizable BAR ligado'; Ok ((Get-Rebar ($b1 -f 256)) -eq $false) 'Resizable BAR desligado'; Ok ($null -eq (Get-Rebar '')) 'sem placa NVIDIA: não afirma'
$bom = @{ Discos = @(@{ Nome = 'A'; Saude = 'Healthy' }); Vols = @(@{ L = 'C:'; Tam = 100; Livre = 50 }); RamVel = 3200; RamNom = 3200; Ativado = $true; Pentes = @(1, 2); SecureBoot = $true; BiosAnos = 1; BiosData = $h }
Ok (@(Get-FichaMelhorias $bom @{ Ok = $true; Ate = $h } $true @{ Hz = 180; Max = 180 }).Count -eq 0) 'PC em ordem: nada para melhorar'
$ruim = @{ Discos = @(@{ Nome = 'A'; Saude = 'Warning' }); Vols = @(@{ L = 'C:'; Tam = 100; Livre = 12 }); RamVel = 2133; RamNom = 3200; Ativado = $false; Pentes = @(, 1); SecureBoot = $false; BiosAnos = 3; BiosData = $h; WinVer = '24H2' }
$r = @(Get-FichaMelhorias $ruim @{ Ok = $false; Ate = $h } $false @{ Hz = 60; Max = 180 }); Ok ((@($r | ForEach-Object { $_.Id }) -join ',') -eq 'disco,limpeza,windows,ram,monitor,ativar,pente,rebar,secure,bios') 'acha tudo, o mais importante primeiro'; Ok ($r[1].S -eq 'opc' -and $r[1].T -match '88%') 'disco com 88% é opcional'
$e = { param($t, $tp, $n) [pscustomobject]@{ T = [datetime]$t; Tipo = $tp; Cat = 'x'; Tit = $n; Det = ''; X = @{ Nome = $n }; SemHora = $false } }
$l = @((& $e '2026-12-24 10:00' 'liga' 'L'), (& $e '2026-12-23 20:00' 'prog' 'A'), (& $e '2026-12-23 19:00' 'desl' 'D'), (& $e '2026-12-23' 'prog' 'B'), (& $e '2026-12-23' 'prog' 'C'), (& $e '2026-12-22' 'prog' 'E'))
$g = @(Get-TlAgrupado $l @{}); Ok ((@($g | ForEach-Object { $_.Tipo }) -join ',') -eq 'liga,grupo,desl,prog' -and $g[1].Tit -eq '3 programas instalados' -and $g[1].Det -eq 'A, B e mais 1') 'programas do mesmo dia viram uma linha'
$g = @(Get-TlAgrupado $l @{ prog20261223 = 1 }); Ok ($g.Count -eq 7 -and $g[2].Tit -eq 'A') 'Mostrar abre os três'; Ok (@(Get-TlAgrupado @() @{}).Count -eq 0) 'lista vazia'
$g = @(Get-TlAgrupado $l @{} $false); Ok ($g.Count -eq 6) 'antes de um problema: programas um por um'
Ok ((Get-TlBarra 18000 36000 76) -eq 38 -and (Get-TlBarra 36000 36000 76) -eq 76 -and (Get-TlBarra 0 0 76) -eq 2) 'barras de ligado por dia com a altura certa'
if ($falhas) { throw "$falhas falha(s) na ficha" }; 'Ficha: tudo certo.'

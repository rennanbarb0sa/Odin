# Abertura rápida: fila do que é montado depois da janela
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
. ([scriptblock]::Create([regex]::Match((Get-TextoOdin (Split-Path $PSScriptRoot)), '(?s)# >>> montar\r?\n(.*?)# >>> montar-fim').Groups[1].Value))
$script:Fez = New-Object Collections.ArrayList; $script:Er = 0; function Write-ErroTela($a, $b) { $script:Er++ }
foreach ($k in 'hw', 'pOverlay', 'pConversor', 'pGravar', 'pTv', 'adb') { Add-Montar $k ([scriptblock]::Create("[void]`$script:Fez.Add('$k')")) }
Add-Montar 'pOtimizar' { Invoke-Montar 'hw'; [void]$script:Fez.Add('pOtimizar') }; Add-Montar 'ruim' { throw 'x' }
Ok ((Get-MontarProxima $false) -eq 'pOverlay') 'sem a leitura do hardware, pula o que depende dela'; Ok ((Get-MontarProxima $true) -eq 'hw') 'com a leitura, segue a ordem'
Invoke-MontarPagina 'pPainel'; Ok ($script:Fez.Count -eq 0) 'o Painel não espera nada'
Invoke-MontarPagina 'pGravar'; Ok (($script:Fez -join ',') -eq 'hw,pConversor,pGravar') 'Gravar tela monta o que precisa antes'
Invoke-MontarPagina 'pGravar'; Ok ($script:Fez.Count -eq 3) 'cada parte roda uma vez só'
Invoke-MontarPagina 'pTv'; Ok (($script:Fez -join ',') -like '*,adb,pTv') 'TV: ADB primeiro'
$n = 0; while ($script:Montar.Count -and $n -lt 50) { $n++; Invoke-Montar (Get-MontarProxima $true) }; Ok ($script:Montar.Count -eq 0 -and $script:Er -eq 1) 'um erro não para a fila'; Ok (@($script:Fez | Where-Object { $_ -eq 'hw' }).Count -eq 1) 'hardware lido uma vez só'
if ($falhas) { throw "$falhas falha(s) na abertura rápida" }; 'Abertura rápida: tudo certo.'

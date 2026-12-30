# Limpeza: barra do disco e itens vazios
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
. ([scriptblock]::Create([regex]::Match((Get-TextoOdin (Split-Path $PSScriptRoot)), '(?s)# >>> limpeza\r?\n(.*?)# >>> limpeza-fim').Groups[1].Value))
$q = Get-LimpBarra 400GB 100GB 50GB; Ok ($q[0] -eq 70 -and $q[1] -eq 10 -and $q[2] -eq 20) 'barra: 70 em uso, 10 que sai, 20 livre'
$q = Get-LimpBarra 400GB 100GB 1MB; Ok ($q[1] -eq 0.8 -and [math]::Abs(($q | Measure-Object -Sum).Sum - 100) -lt 0.01) 'pouco a limpar ainda aparece na barra'; $q = Get-LimpBarra 0 0 0; Ok ($q[1] -eq 0) 'disco sem leitura não quebra'
$c = @(@{ Id = 'a'; Nome = 'A' }, @{ Id = 'b'; Nome = 'B' }, @{ Id = 'c'; Nome = 'C' }); $v = @(Get-LimpVazios @{ a = 0; b = 5MB } $c); Ok ($v.Count -eq 1 -and $v[0].Id -eq 'a') 'só some o que foi medido e está vazio'
$tj = (Get-TextoOdin (Split-Path $PSScriptRoot)); . ([scriptblock]::Create([regex]::Match($tj, '(?s)# >>> arqs\r?\n(.*?)# >>> arqs-fim').Groups[1].Value))
$b = Join-Path $env:TEMP 'rodin-arqs'; md "$b\um\Sumiu", "$b\tem\sub", "$b\perfil\x\Cache" -Force | Out-Null; 'a' > "$b\um\Sumiu\a.txt"; 'b' > "$b\tem\sub\b.txt"; 'c' > "$b\perfil\x\Cache\c.txt"
Ok (@(Arqs @{ Id = 'x'; Paths = @("$b\Sumiu") }).Count -eq 0) 'pasta que não existe não procura no resto do disco'; Ok (@(Arqs @{ Id = 'x'; Paths = @("$b\tem", "$b\perfil\*\Cache", "$b\um\Sumiu\a*.txt") }).Count -eq 3) 'pasta, curinga no meio e curinga no nome'
Remove-Item $b -Recurse -Force
if ($falhas) { throw "$falhas falha(s) na limpeza" }; 'Limpeza: tudo certo.'

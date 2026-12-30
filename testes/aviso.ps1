# Teste do aviso de versão nova: resumo das notas, quando avisar e o link da notificação
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot
. ([scriptblock]::Create([regex]::Match([IO.File]::ReadAllText("$raiz\modulos\AvisoAtualizacao.ps1"), '(?s)# >>> aviso-atualizacao\r?\n(.*?)# >>> aviso-atualizacao-fim').Groups[1].Value))
$falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
$n = "## 1.2.31`r`n`r`n- **Aviso** de versão com [link](https://x.y/z)`r`n* Segunda ``coisa```r`n- SHA-256: abc`r`ntexto solto"
$i = @(Get-UpdItens $n); Ok ($i.Count -eq 2 -and $i[0] -eq 'Aviso de versão com link' -and $i[1] -eq 'Segunda coisa') "lista em texto simples ($($i -join ' | '))"
$g = "## Baixar`n`n- **ROdin-Setup-1.exe**: instalador`n`n## Novidades`n`n- Primeira novidade`n- Outra`n`n## Fim`n- nada"; Ok ((Get-UpdResumo $g) -eq 'Primeira novidade' -and @(Get-UpdItens $g).Count -eq 2) 'notas do GitHub: pega a novidade, não o arquivo'
$r = Get-UpdResumo ('- ' + ('palavra ' * 40)); Ok ($r.Length -le 135 -and $r.EndsWith('palavra...')) 'resumo longo é cortado entre palavras'; Ok ((Get-UpdResumo '') -eq '') 'sem notas: resumo vazio'
Ok ((Get-UpdDecisao '1.2.32' '1.2.31' $false) -eq 'avisar') 'versão nova: avisa'; Ok ((Get-UpdDecisao '1.2.32' '1.2.32' $false) -eq 'nao') 'a mesma versão não avisa duas vezes'
Ok ((Get-UpdDecisao '1.2.32' '' $true) -eq 'esperar') 'em jogo: espera'; $a = [datetime]'2026-12-23 12:00'
Ok ((Test-UpdHora $null $a) -and (Test-UpdHora $a.AddMinutes(-61) $a) -and -not (Test-UpdHora $a.AddMinutes(-59) $a) -and (Test-UpdHora $a.AddHours(5) $a)) 'procura de hora em hora (e se o relógio do PC mudar)'
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$o = (Get-TextoOdin (Split-Path $PSScriptRoot)); Ok ($o -match "'\^acao/atualizar\$' \{ Invoke-UpdLink 'atualizar'; return \}" -and [IO.File]::ReadAllText("$raiz\modulos\AvisoAtualizacao.ps1") -notmatch "acao/atualizar'[^\r\n]*SemPerguntar") 'o link da notificação sempre pede confirmação'
if ($falhas) { throw "$falhas falha(s) no aviso de versão" }; 'Aviso de versão: tudo certo.'

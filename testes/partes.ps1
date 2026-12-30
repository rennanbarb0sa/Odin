# Confere a divisão do Odin.ps1 em partes: todas existem, são carregadas uma vez e na ordem, e uma parte cortada é percebida.
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$txt = [IO.File]::ReadAllText((Join-Path $raiz 'Odin.ps1')); $partes = @(Get-PartesOdin $txt); $mod = Join-Path $raiz 'modulos'
$carrega = @([regex]::Matches($txt, "(?m)^\. \(Join-Path \`$OdinDir 'modulos\\(\w+)\.ps1'\)") | ForEach-Object { $_.Groups[1].Value })
Ok ($partes.Count -gt 0 -and -not @($partes | Group-Object | Where-Object Count -gt 1).Count) "lista de partes sem repetição ($($partes.Count))"
Ok ((@($carrega | Where-Object { $partes -contains $_ }) -join ',') -ceq ($partes -join ',')) 'cada parte é carregada uma vez, na ordem da lista'
$fim = @(Get-ChildItem $mod -Filter *.ps1 | Where-Object { [IO.File]::ReadAllText($_.FullName) -match '\r\n# fim: \w+\s*$' } | ForEach-Object { $_.BaseName })
Ok (-not @(Compare-Object $fim $partes).Count) 'toda parte com marca de fim está na lista, e toda parte da lista tem a marca'
$bom = @($partes | Where-Object { $b = [IO.File]::ReadAllBytes((Join-Path $mod "$_.ps1")); -not ($b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) }); Ok (-not $bom.Count) "acentos: todas em UTF-8 com BOM $bom"
$cam = @($partes | Where-Object { [IO.File]::ReadAllText((Join-Path $mod "$_.ps1")) -match '\$(PSCommandPath|PSScriptRoot|MyInvocation)\b' }); Ok (-not $cam.Count) "nenhuma parte usa o próprio caminho no lugar do Odin.ps1 $cam"
$rep = @(foreach ($p in $partes) { $e = $null; $a = [Management.Automation.Language.Parser]::ParseFile((Join-Path $mod "$p.ps1"), [ref]$null, [ref]$e); if ($e.Count) { "$p não lê" } }); Ok (-not $rep.Count) "todas as partes têm o código inteiro $rep"
$e = $null; $a = [Management.Automation.Language.Parser]::ParseInput((Get-TextoOdin $raiz), [ref]$null, [ref]$e); Ok (-not $e.Count) 'o programa montado com as partes lê sem erro'
# a conferência da abertura, com uma parte cortada
$m = [regex]::Match($txt, '(?s)(foreach \(\$pt in @\(''Odin\.ps1''\).*?\r\n\})'); Ok $m.Success 'achei a conferência da abertura'
$OdinDir = Join-Path ([IO.Path]::GetTempPath()) "partes-$PID"; New-Item -ItemType Directory -Force (Join-Path $OdinDir 'modulos') | Out-Null; $Monitor = $false; $Manutencao = $false; $script:AbN = 0
$cod = [scriptblock]::Create($m.Groups[1].Value.Replace('exit 1', '$script:Parou = $pt; break').Replace('(Join-Path $OdinDir $pt)', '(Join-Path $OdinDir $pt.Replace("\", "/"))')); function Save-Abertura($n, $f) { $script:Motivo = $f }
$script:Partes = @('Um', 'Dois'); foreach ($p in $script:Partes) { [IO.File]::WriteAllText((Join-Path $OdinDir "modulos/$p.ps1"), "'x'`r`n# fim: $p`r`n") }; [IO.File]::WriteAllText((Join-Path $OdinDir 'Odin.ps1'), "'x'`r`n# fim: Odin`r`n")
$script:Parou = ''; . $cod; Ok (-not $script:Parou) 'partes inteiras: abre'
[IO.File]::WriteAllText((Join-Path $OdinDir 'modulos/Dois.ps1'), "'x'`r`n# fi"); . $cod; Ok ($script:Parou -eq 'modulos\Dois.ps1' -and $script:Motivo -like '*Dois.ps1*') 'parte cortada: para e diz qual'
Remove-Item (Join-Path $OdinDir 'modulos/Um.ps1'); . $cod; Ok ($script:Parou -eq 'modulos\Um.ps1') 'parte faltando: para e diz qual'
[IO.File]::WriteAllText((Join-Path $OdinDir 'Odin.ps1'), "'x'`r`n# >>"); . $cod; Ok ($script:Parou -eq 'Odin.ps1') 'Odin.ps1 cortado num ponto que ainda lê: para também'
Remove-Item $OdinDir -Recurse -Force
if ($falhas) { "$falhas falha(s)" | Out-Host; exit 1 }; 'Partes: tudo certo.' | Out-Host

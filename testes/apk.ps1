# Instalar APK: o app tem que entrar só no perfil principal (--user 0). Sem isso ele aparece duplicado na Pasta Segura e no Dual Messenger.
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
$txt = [IO.File]::ReadAllText("$raiz\Odin.ps1"); $b = Join-Path $env:TEMP "apk teste $PID"; New-Item -ItemType Directory -Force "$b\um", "$b\dois" | Out-Null
# adb de mentira: devolve o que recebeu
Set-Content "$b\adb.cmd" "@echo off`r`necho RECEBI %*" -Encoding ASCII; foreach ($f in 'um\a.apk', 'dois\base.apk', 'dois\split_pt.apk') { Set-Content "$b\$f" 'x' }
$Sync = @{ Adb = "$b\adb.cmd"; Serial = 'CEL1' }; $Ser = $null; $script:Saida = @(); function Log($m) { $script:Saida += "$m" }
. ([scriptblock]::Create([regex]::Match($txt, '(?s)\r?\n(function A \{.*?\r?\n\})').Groups[1].Value))
function Bloco([string]$nome) { $m = [regex]::Match($txt, "Start-Task '$([regex]::Escape($nome))' \{"); $i = $m.Index + $m.Length; $n = 1; $k = $i; while ($n) { $c = $txt[$k]; if ($c -eq '{') { $n++ } elseif ($c -eq '}') { $n-- }; $k++ }; $txt.Substring($i, $k - $i - 1) }
$Arg = @("$b\um\a.apk"); . ([scriptblock]::Create((Bloco 'Instalar APK').Replace('{0}: {1}', '[0] [1]').Replace('"  [0] [1]" -f', "'  {0}: {1}' -f")))
Ok ($script:Saida[0] -match 'RECEBI -s CEL1 install -r --user 0 "?.*um\\a\.apk') "instalar: $($script:Saida[0])"
$script:Saida = @(); $Arg = $b; . ([scriptblock]::Create((Bloco 'Restaurar apps (APK)').Replace('{0}: {1}', '[0] [1]').Replace('"  [0] [1]" -f', "'  {0}: {1}' -f"))); $s = $script:Saida -join "`n"
Ok ($s -match 'install -r --user 0 "?.*um\\a\.apk') 'restaurar app de um arquivo'; Ok ($s -match 'install-multiple -r --user 0 "?.*base\.apk.*split_pt\.apk') 'restaurar app dividido em vários arquivos'
$sem = @(foreach ($f in @(Get-Item "$raiz\Odin.ps1") + @(Get-ChildItem "$raiz\modulos\*.ps1")) { $n = 0; foreach ($l in [IO.File]::ReadAllLines($f.FullName)) { $n++; if ($l -match "\bA install |'install-multiple'|\bpm install\b" -and $l -notmatch "--user'?,? '?0") { "$($f.Name):$n" } } }); Ok (-not $sem.Count) "nenhum outro ponto instala sem o perfil $($sem -join ', ')"
Remove-Item $b -Recurse -Force; if ($falhas) { throw "$falhas falha(s) em instalar APK" }; 'Instalar APK: tudo certo.'

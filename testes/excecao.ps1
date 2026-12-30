# Teste da exceção do antivírus por jogo: pastas amplas recusadas, prazo e jogo desinstalado.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$txt = (Get-TextoOdin (Split-Path $PSScriptRoot))
function Conferir([bool]$ok, [string]$oque) { if ($ok) { Write-Host "ok  $oque" } else { throw "FALHOU: $oque" } }
$m = [regex]::Match($txt, '(?s)# >>> excecao-av\r?\n(.*?)# >>> excecao-av-fim'); if (-not $m.Success) { throw 'Não achei o bloco no Odin.ps1' }
. ([scriptblock]::Create($m.Groups[1].Value))
foreach ($d in 'C:\', 'D:\', 'C:\Users', $env:USERPROFILE, "$env:USERPROFILE\Downloads", "$env:USERPROFILE\Downloads\", "$env:USERPROFILE\AppData", $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:SystemRoot, "$env:SystemRoot\System32", 'D:\SteamLibrary\steamapps\common', 'C:\Program Files (x86)\Steam', 'D:\Jogos', 'C:\XboxGames', '\\servidor\jogos', 'C:\a*', "$env:ProgramFiles\Jogo\..") { Conferir ([bool](Test-PastaAmpla $d)) "recusa $d ($(Test-PastaAmpla $d))" }
foreach ($d in 'D:\SteamLibrary\steamapps\common\dota 2 beta', "${env:ProgramFiles(x86)}\Call of Duty", 'D:\Jogos\TEKKEN 7', 'C:\XboxGames\Forza') { Conferir (-not (Test-PastaAmpla $d)) "aceita $d" }
$t = 'C:\OdinTesteExc\steamapps'; Remove-Item 'C:\OdinTesteExc' -Recurse -Force -EA SilentlyContinue; $g = "$t\common\Jogo"; New-Item -ItemType Directory -Force $g | Out-Null; Set-Content "$g\jogo.exe" 'x'; Set-Content "$t\appmanifest_10.acf" 'x'
$e = [pscustomobject]@{ Dir = $g; AppId = '10'; Fonte = 'Steam'; Ate = (Get-Date).AddDays(30).ToString('s') }
Conferir ((Get-ExcecaoMotivo $e (Get-Date)) -eq '') 'jogo instalado e no prazo: continua'
Conferir ((Get-ExcecaoMotivo $e (Get-Date).AddDays(31)) -eq 'venceu') 'depois de 30 dias: venceu'
Remove-Item "$t\appmanifest_10.acf"; Conferir ((Get-ExcecaoMotivo $e (Get-Date)) -eq 'desinstalado') 'desinstalado na Steam, mesmo com restos na pasta'
$e.Fonte = 'Epic'; Conferir ((Get-ExcecaoMotivo $e (Get-Date)) -eq '') 'outro launcher, com .exe: continua'
Remove-Item "$g\jogo.exe"; Conferir ((Get-ExcecaoMotivo $e (Get-Date)) -eq 'desinstalado') 'pasta sem nenhum .exe: desinstalado'
$e.Dir = 'Q:\jogo'; Conferir ((Get-ExcecaoMotivo $e (Get-Date)) -eq '') 'disco desconectado: espera o prazo'
$e.Ate = ''; Conferir ((Get-ExcecaoMotivo $e (Get-Date)) -eq 'venceu') 'sem prazo gravado: não fica para sempre'
Remove-Item 'C:\OdinTesteExc' -Recurse -Force; Write-Host 'Exceção do antivírus: tudo conferido.'; exit 0

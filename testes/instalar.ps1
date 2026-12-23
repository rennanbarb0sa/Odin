# Teste de ponta a ponta (GitHub, PowerShell 5.1, administrador): instalar, abrir, atualizar, falhar no meio, voltar de versão e desinstalar.
#   -Setup: o ROdin-Setup-x.y.z.exe que vai ser publicado. A máquina é descartável; não rode no seu PC.
param([string]$Setup, [string]$Repo = 'rennanbarb0sa/Odin')
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
if (-not $env:GITHUB_ACTIONS) { throw 'Este teste instala e desinstala o ROdin: só roda no GitHub.' }
function Conferir([bool]$ok, [string]$oque) { if ($ok) { Write-Host "ok  $oque" } else { foreach ($l in 'atualizacao.log', 'diagnostico.txt', 'erros.txt') { $p = Join-Path $env:ProgramData "Odin\$l"; if (Test-Path $p) { Write-Host "--- $l"; Get-Content $p -Tail 30 } }; throw "FALHOU: $oque" } }
$raiz = Split-Path $PSScriptRoot; $app = "$env:ProgramFiles\Odin"; $dados = "$env:ProgramData\Odin"; $txt = [IO.File]::ReadAllText("$raiz\Odin.ps1")
function Versao { [regex]::Match([IO.File]::ReadAllText("$app\Odin.ps1"), "\`$OdinVersion = '([\d.]+)'").Groups[1].Value }
function Fechar { Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*Odin.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -EA SilentlyContinue }; Get-Process ROdin -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 2 }
function Abriu([int]$antes) { for ($i = 0; $i -lt 50; $i++) { Start-Sleep 3; if ((Test-Path "$dados\log.txt") -and @(Select-String -Path "$dados\log.txt" -Pattern 'ROdin iniciado' -Encoding UTF8).Count -gt $antes) { return $true } }; $false }
function NAbriu { if (Test-Path "$dados\log.txt") { @(Select-String -Path "$dados\log.txt" -Pattern 'ROdin iniciado' -Encoding UTF8).Count } else { 0 } }
$ver = [regex]::Match($txt, "\`$OdinVersion = '([\d.]+)'").Groups[1].Value
foreach ($b in 'seguranca-pastas', 'pacote-oficial') { $m = [regex]::Match($txt, "(?s)# >>> $b\r?\n(.*?)# >>> $b-fim"); if (-not $m.Success) { throw "Não achei o bloco $b" }; . ([scriptblock]::Create($m.Groups[1].Value)) }

Write-Host '== Instalar'
$p = Start-Process $Setup -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru -Wait; Conferir ($p.ExitCode -eq 0) 'instalador terminou sem erro'
Conferir ((Get-FileHash "$app\Odin.ps1").Hash -eq (Get-FileHash "$raiz\Odin.ps1").Hash -and (Test-Path "$app\ROdin.exe") -and (Test-Path "$app\modulos\Conversor.ps1")) "arquivos da $ver em $app"
Conferir (-not (Test-GravavelPorUsuario $app)) 'usuário comum não altera a pasta do programa'
$un = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object { $_.DisplayName -eq 'ROdin' })[0]; Conferir ($null -ne $un -and $un.DisplayVersion -eq $ver) 'aparece em Aplicativos instalados'

Write-Host '== Abrir'
$n = NAbriu; Start-Process "$app\ROdin.exe"; Conferir (Abriu $n) 'abriu pelo ROdin.exe e carregou até o fim'
Conferir (-not (Test-GravavelPorUsuario $dados)) 'pasta de dados travada'; Fechar

Write-Host '== Atualizar'
$us = "$dados\atualizar.ps1"; $h = [regex]::Match($txt, "(?s)\`$script:UpdScriptTxt = @'\r?\n(.*?)\r?\n'@").Groups[1].Value; [IO.File]::WriteAllText($us, $h, (New-Object Text.UTF8Encoding $true))
function Pacote([string]$v) { $d = "$dados\atualizar\t$v\x\Odin"; New-Item -ItemType Directory -Force $d | Out-Null; Copy-Item "$app\*" $d -Recurse -Exclude 'unins*'; [IO.File]::WriteAllText("$d\Odin.ps1", $txt.Replace("`$OdinVersion = '$ver'", "`$OdinVersion = '$v'"), (New-Object Text.UTF8Encoding $true)); $d }
function Rodar([string]$a) { Remove-Item "$dados\res.txt" -Force -EA SilentlyContinue; $pr = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$us`" $a -App `"$app`" -Bak `"$dados\versao-anterior`" -Res `"$dados\res.txt`"" -PassThru -WindowStyle Hidden; if (-not $pr.WaitForExit(120000)) { throw 'o atualizador não terminou' }; (Get-Content "$dados\res.txt" -Raw).Trim() }
$n = NAbriu; $s = Pacote '99.0.1'; $r = Rodar "-Modo atualizar -Src `"$s`" -VerNova 99.0.1 -VerAntiga $ver"
Conferir ($r -eq 'ok|99.0.1' -and (Versao) -eq '99.0.1') "atualizou de $ver para 99.0.1"; Conferir (Abriu $n) 'reabriu sozinho na versão nova'; Fechar

Write-Host '== Falha no meio da atualização'
$s = Pacote '99.0.2'; $trava = [IO.File]::Open("$app\odin.ico", 'Open', 'Read', 'Read')
try { $r = Rodar "-Modo atualizar -Src `"$s`" -VerNova 99.0.2 -VerAntiga 99.0.1" } finally { $trava.Close() }
Conferir ($r -like 'erro|*' -and (Versao) -eq '99.0.1') "arquivo em uso: devolveu a versão que funcionava ($r)"; Fechar

Write-Host '== Voltar de versão'
$s = Pacote '99.0.3'; [void](Rodar "-Modo atualizar -Src `"$s`" -VerNova 99.0.3 -VerAntiga 99.0.1"); Fechar; Conferir ((Versao) -eq '99.0.3') 'atualizou para 99.0.3'
$r = Rodar '-Modo voltar'; Conferir ($r -eq 'voltou|99.0.1' -and (Versao) -eq '99.0.1') 'voltou para a 99.0.1'; Fechar

Write-Host '== Pacote falso'
$cab = @{}; if ($env:GH_TOKEN) { $cab.Authorization = "Bearer $env:GH_TOKEN" }
$rel = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -Headers (@{ 'User-Agent' = 'x' } + $cab); $lv = "$($rel.tag_name)".TrimStart('v'); $z = "$env:RUNNER_TEMP\of.zip"
Invoke-WebRequest (@($rel.assets | Where-Object { $_.name -eq 'ROdin.zip' })[0].browser_download_url) -OutFile $z -UseBasicParsing
Conferir ((Test-PacoteOficial $z $Repo $lv $cab).R -eq 'sim') "o ROdin.zip publicado ($lv) é aceito"
$b = [IO.File]::ReadAllBytes($z); $b[1000] = $b[1000] -bxor 1; [IO.File]::WriteAllBytes("$z.ruim", $b)
Conferir ((Test-PacoteOficial "$z.ruim" $Repo $lv $cab).R -eq 'nao') 'o mesmo arquivo com 1 bit trocado é recusado'
Conferir ((Test-PacoteOficial $z $Repo '99.9.9' $cab).R -eq 'nao') 'versão que não existe no GitHub é recusada'
Conferir ((Test-PacoteOficial $z 'rennanbarb0sa/../x' $lv $cab).R -ne 'sim') 'repositório errado não vale'

Write-Host '== Desinstalar'
Register-ScheduledTask -TaskName 'Odin - Teste' -Action (New-ScheduledTaskAction -Execute 'cmd.exe') -Force | Out-Null
$q = "$($un.QuietUninstallString)"; if (-not $q) { $q = "$($un.UninstallString) /VERYSILENT" }; $exe = [regex]::Match($q, '"([^"]+)"').Groups[1].Value
Start-Process $exe -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait; for ($i = 0; $i -lt 20 -and (Test-Path "$app\Odin.ps1"); $i++) { Start-Sleep 1 }
Conferir (-not (Test-Path "$app\Odin.ps1") -and -not (Test-Path "$app\ROdin.exe")) 'programa removido'
Conferir (-not (Get-ScheduledTask -TaskName 'Odin - Teste' -EA SilentlyContinue)) 'tarefas agendadas removidas'
Conferir (-not (Test-Path "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\ROdin.lnk")) 'atalho do menu Iniciar removido'
Fechar; Write-Host 'Instalar, atualizar, voltar e desinstalar: tudo conferido.'; exit 0

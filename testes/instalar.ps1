# Teste de ponta a ponta (GitHub, PowerShell 5.1, administrador): instalar, abrir, atualizar, falhar no meio, voltar de versão e desinstalar.
#   -Setup: o ROdin-Setup-x.y.z.exe que vai ser publicado. A máquina é descartável; não rode no seu PC.
param([string]$Setup, [string]$Repo = 'rennanbarb0sa/Odin')
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
if (-not $env:GITHUB_ACTIONS) { throw 'Este teste instala e desinstala o ROdin: só roda no GitHub.' }
function Conferir([bool]$ok, [string]$oque) { if ($ok) { Write-Host "ok  $oque" } else { foreach ($l in 'atualizacao.log', 'diagnostico.txt', 'erros.txt') { $p = Join-Path $env:ProgramData "Odin\$l"; if (Test-Path $p) { Write-Host "--- $l"; Get-Content $p -Tail 30 } }; throw "FALHOU: $oque" } }
$raiz = Split-Path $PSScriptRoot; $app = "$env:ProgramFiles\Odin"; $dados = "$env:ProgramData\Odin"; $txt = [IO.File]::ReadAllText("$raiz\Odin.ps1"); . (Join-Path $PSScriptRoot 'comum\ler-odin.ps1'); $todo = Get-TextoOdin $raiz; $partes = @(Get-PartesOdin $txt)
function Versao { [regex]::Match([IO.File]::ReadAllText("$app\Odin.ps1"), "\`$OdinVersion = '([\d.]+)'").Groups[1].Value }
function Fechar { Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*Odin.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -EA SilentlyContinue }; Get-Process ROdin -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 2 }
function Abriu([int]$antes) { for ($i = 0; $i -lt 50; $i++) { Start-Sleep 3; if ((Test-Path "$dados\log.txt") -and @(Select-String -Path "$dados\log.txt" -Pattern 'ROdin iniciado' -Encoding UTF8).Count -gt $antes) { return $true } }; $false }
function NAbriu { if (Test-Path "$dados\log.txt") { @(Select-String -Path "$dados\log.txt" -Pattern 'ROdin iniciado' -Encoding UTF8).Count } else { 0 } }
$ver = [regex]::Match($todo, "\`$OdinVersion = '([\d.]+)'").Groups[1].Value
foreach ($b in 'seguranca-pastas', 'pacote-oficial') { $m = [regex]::Match($todo, "(?s)# >>> $b\r?\n(.*?)# >>> $b-fim"); if (-not $m.Success) { throw "Não achei o bloco $b" }; . ([scriptblock]::Create($m.Groups[1].Value)) }

Write-Host '== Instalar'
$p = Start-Process $Setup -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru -Wait; Conferir ($p.ExitCode -eq 0) 'instalador terminou sem erro'
Conferir ((Get-FileHash "$app\Odin.ps1").Hash -eq (Get-FileHash "$raiz\Odin.ps1").Hash -and (Test-Path "$app\ROdin.exe") -and (Test-Path "$app\modulos\Conversor.ps1")) "arquivos da $ver em $app"
Conferir (-not (Test-GravavelPorUsuario $app)) 'usuário comum não altera a pasta do programa'
$un = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object { $_.DisplayName -eq 'ROdin' })[0]; Conferir ($null -ne $un -and $un.DisplayVersion -eq $ver) 'aparece em Aplicativos instalados'

Write-Host '== Abrir'
$n = NAbriu; Start-Process "$app\ROdin.exe"; Conferir (Abriu $n) 'abriu pelo ROdin.exe e carregou até o fim'
Conferir (-not (Test-GravavelPorUsuario $dados)) 'pasta de dados travada'; Fechar

Write-Host '== Abrir de novo com ele já aberto'
function NRodin { @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*-File*Odin.ps1*' }).Count }
function NaTela { [bool][Windows.Automation.AutomationElement]::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::NameProperty, 'ROdin'))) }
function Espera([scriptblock]$c, [int]$seg = 60) { for ($i = 0; $i -lt $seg; $i++) { if (& $c) { return $true }; Start-Sleep 1 }; $false }
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$n = NAbriu; Start-Process "$app\ROdin.exe" '-Bandeja'; Conferir (Abriu $n) 'iniciou na bandeja, como no início do Windows'; Start-Sleep 5; Conferir (-not (NaTela)) 'na bandeja, sem janela'
Start-Process "$app\ROdin.exe"; Conferir (Espera { NaTela }) 'clicar no ícone mostra a janela'; Conferir (Espera { (NRodin) -eq 1 }) 'continua um ROdin só'; Conferir ((NAbriu) -eq $n + 1) 'nenhum outro carregou'; Fechar
$n = NAbriu; Start-Process "$app\ROdin.exe" '-Bandeja'; Start-Sleep 3; Start-Process "$app\ROdin.exe"; Conferir (Abriu $n) 'clicar enquanto ele ainda carrega'; Conferir (Espera { NaTela }) 'a janela aparece quando termina'
Conferir (Espera { (NRodin) -eq 1 }) 'e continua um ROdin só'; Conferir ((NAbriu) -eq $n + 1) 'só um carregou'; Fechar

Write-Host '== Atualizar'
$us = "$dados\atualizar.ps1"; $h = [regex]::Match($todo, "(?s)\`$script:UpdScriptTxt = @'\r?\n(.*?)\r?\n'@").Groups[1].Value; [IO.File]::WriteAllText($us, $h, (New-Object Text.UTF8Encoding $true))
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

Write-Host '== Modo seguro'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
function Achar-Janela([string]$t, [int]$seg = 60) { for ($i = 0; $i -lt $seg; $i++) { $w = [Windows.Automation.AutomationElement]::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::NameProperty, $t))); if ($w) { Start-Sleep 1; return $w }; Start-Sleep 1 }; $null }
function Clicar($w, [string]$nome) { $b = $w.FindAll('Descendants', (New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::ControlTypeProperty, [Windows.Automation.ControlType]::Button))) | Where-Object { $_.Current.Name -like $nome } | Select-Object -First 1; if (-not $b) { throw "sem o botão $nome" }; $b.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Foto($w, [string]$n) { if (-not $env:FOTOS) { return }; $r = $w.Current.BoundingRectangle; $b = New-Object Drawing.Bitmap ([int]$r.Width), ([int]$r.Height); [Drawing.Graphics]::FromImage($b).CopyFromScreen([int]$r.X, [int]$r.Y, 0, 0, $b.Size); New-Item -ItemType Directory -Force C:\gancho | Out-Null; $b.Save("C:\gancho\$n.jpg", [Drawing.Imaging.ImageFormat]::Jpeg) }
$ab = "$dados\abertura.json"; $ms = 'ROdin - Modo seguro'
[void](Rodar "-Modo atualizar -Src `"$(Pacote '99.0.4')`" -VerNova 99.0.4 -VerAntiga 99.0.1"); Fechar
Set-Content $ab '{"N":1,"Pid":999999,"Falha":"","Versao":"x"}'; $n = NAbriu; Start-Process "$app\ROdin.exe"; Conferir (Abriu $n) 'com 1 falha só, abre normalmente'
Start-Sleep 5; Conferir ((Get-Content $ab -Raw | ConvertFrom-Json).N -eq 0) 'abriu bem: a contagem volta a zero'; Fechar
$d0 = Get-Process -Id $PID; Set-Content $ab ('{"N":2,"Pid":' + $PID + ',"Falha":"","Versao":"x"}'); $n = NAbriu; Start-Process "$app\ROdin.exe"; Conferir (Abriu $n) 'outra janela ainda abrindo não conta como falha'; Fechar
Set-Content $ab '{"N":2,"Pid":999999,"Falha":"Erro de teste na abertura","Versao":"x"}' -Encoding UTF8; $n = NAbriu; Start-Process "$app\ROdin.exe"
$w = Achar-Janela $ms; Conferir ($null -ne $w) 'com 2 falhas, aparece o modo seguro'; Foto $w 'ms'; Clicar $w 'Tentar de novo'; Conferir (Abriu $n) 'Tentar de novo abre o ROdin'; Fechar
# uma das partes cortada ou faltando: não abre pela metade
$pt = "$app\modulos\$($partes[-1]).ps1"; $bp = [IO.File]::ReadAllBytes($pt); $po = "$app\Odin.ps1"; $bo = [IO.File]::ReadAllBytes($po); $limpo = [IO.File]::ReadAllText($po); $limpo = $limpo.Substring(0, $limpo.IndexOf('function Start-Task('))
foreach ($caso in 'cortada', 'faltando', 'Odin.ps1 cortado entre dois comandos') {
    $culpado = "$($partes[-1]).ps1"; if ($caso -like 'Odin*') { [IO.File]::WriteAllBytes($pt, $bp); [IO.File]::WriteAllText($po, $limpo, (New-Object Text.UTF8Encoding $true)); $culpado = 'Odin.ps1' }
    Remove-Item $ab -Force -EA SilentlyContinue; if ($caso -eq 'cortada') { [IO.File]::WriteAllBytes($pt, [byte[]]$bp[0..([int]($bp.Length / 2))]) } elseif ($caso -eq 'faltando') { Remove-Item $pt -Force }
    Start-Process "$app\ROdin.exe"; $w = Achar-Janela $ms; Conferir ($null -ne $w) "parte ${caso}: o ROdin.exe abre o modo seguro"
    Conferir ((Get-Content $ab -Raw -Encoding UTF8 | ConvertFrom-Json).Falha -like "*$culpado*") "parte ${caso}: o motivo diz qual arquivo"
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*ModoSeguro.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; Start-Sleep 2
}
[IO.File]::WriteAllBytes($pt, $bp); [IO.File]::WriteAllBytes($po, $bo); Remove-Item $ab -Force -EA SilentlyContinue
# Odin.ps1 danificado: nem começa a rodar
$bom = [IO.File]::ReadAllText("$app\Odin.ps1"); [IO.File]::WriteAllText("$app\Odin.ps1", $bom.Substring(0, [int]($bom.Length / 2)), (New-Object Text.UTF8Encoding $true)); Start-Process "$app\ROdin.exe"
$w = Achar-Janela $ms; Conferir ($null -ne $w) 'arquivo danificado: o ROdin.exe abre o modo seguro'; $n = NAbriu; Clicar $w 'Voltar para a versão*'; Conferir (Abriu $n) 'Voltar para a versão anterior devolve o ROdin'; Conferir ((Versao) -eq '99.0.1') 'e é a versão certa'; Fechar
$m = [regex]::Match([IO.File]::ReadAllText("$app\modulos\ModoSeguro.ps1"), '(?s)# >>> modo-seguro\r?\n(.*?)# >>> modo-seguro-fim'); . ([scriptblock]::Create($m.Groups[1].Value))
Set-Content "$dados\config.json" '{"Tema":"X","AvExc":[{"Id":"1","Nome":"J","Dir":"C:\\JogoTeste","Ate":"2099-01-01"}]}' -Encoding UTF8; Set-Content "$dados\desfazer.json" '[]'
$bk = Reset-ConfigRodin $dados "$env:APPDATA\Odin"; $c = Get-Content "$dados\config.json" -Raw | ConvertFrom-Json
Conferir ((Test-Path "$bk\config.json") -and -not $c.Tema -and @($c.AvExc).Count -eq 1 -and (Test-Path "$dados\desfazer.json")) 'configurações de fábrica: guarda as antigas, mantém as exceções e o Desfazer'

Write-Host '== Pacote falso'
$cab = @{}; if ($env:GH_TOKEN) { $cab.Authorization = "Bearer $env:GH_TOKEN" }
$rel = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -Headers (@{ 'User-Agent' = 'x' } + $cab); $lv = "$($rel.tag_name)".TrimStart('v'); $z = "$env:RUNNER_TEMP\of.zip"
Invoke-WebRequest (@($rel.assets | Where-Object { $_.name -eq 'ROdin.zip' })[0].browser_download_url) -OutFile $z -UseBasicParsing
Conferir ((Test-PacoteOficial $z $Repo $lv $cab).R -eq 'sim') "o ROdin.zip publicado ($lv) é aceito"
$b = [IO.File]::ReadAllBytes($z); $b[1000] = $b[1000] -bxor 1; [IO.File]::WriteAllBytes("$z.ruim", $b)
Conferir ((Test-PacoteOficial "$z.ruim" $Repo $lv $cab).R -eq 'nao') 'o mesmo arquivo com 1 bit trocado é recusado'
Conferir ((Test-PacoteOficial $z $Repo '99.9.9' $cab).R -eq 'nao') 'versão que não existe no GitHub é recusada'
Conferir ((Test-PacoteOficial $z 'rennanbarb0sa/../x' $lv $cab).R -ne 'sim') 'repositório errado não vale'

Write-Host '== Desinstalar mantendo os dados'
function Preparar {
    Register-ScheduledTask -TaskName 'Odin - Teste' -Action (New-ScheduledTaskAction -Execute 'cmd.exe') -Force | Out-Null; Register-ScheduledTask -TaskName 'OdinDeOutro' -Action (New-ScheduledTaskAction -Execute 'cmd.exe') -Force | Out-Null
    New-Item 'HKCU:\Software\Classes\rodin\shell\open\command' -Force | Out-Null; Set-ItemProperty 'HKCU:\Software\Classes\rodin\shell\open\command' '(default)' "powershell -File `"$app\Odin.ps1`" -Abrir `"%1`""
    $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut("$env:APPDATA\Microsoft\Windows\SendTo\ROdin.lnk"); $l.TargetPath = 'powershell.exe'; $l.Arguments = "-File `"$app\Odin.ps1`""; $l.Save()
    Add-MpPreference -ExclusionPath 'C:\JogoTeste', 'C:\DeOutro'; Set-Content "$dados\config.json" '{"Tema":"X","AvExc":[{"Id":"1","Nome":"J","Dir":"C:\\JogoTeste","Ate":"2099-01-01"}]}' -Encoding UTF8
}
function Desinstalar([string]$extra) { $q = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object { $_.DisplayName -eq 'ROdin' })[0]; $exe = [regex]::Match("$($q.UninstallString)", '"([^"]+)"').Groups[1].Value; Start-Process $exe -ArgumentList $extra; if ($extra -like '*SILENT*') { for ($i = 0; $i -lt 60 -and (Test-Path $exe); $i++) { Start-Sleep 1 } } }
function Excecoes { for ($i = 0; ; $i++) { try { return @((Get-MpPreference -ErrorAction Stop).ExclusionPath) } catch { if ($i -ge 11) { throw }; Start-Sleep 5 } } }   # o Defender da máquina de teste às vezes reinicia (0x800106ba): esperar até 1 minuto
function Limpo { $ex = @(Excecoes)
    Conferir (-not (Test-Path "$app\Odin.ps1") -and -not (Test-Path "$app\ROdin.exe")) 'programa removido'
    Conferir (-not (Get-ScheduledTask -TaskName 'Odin - Teste' -EA SilentlyContinue) -and (Get-ScheduledTask -TaskName 'OdinDeOutro' -EA SilentlyContinue)) 'tarefas do ROdin removidas; tarefa de outro programa intacta'
    Conferir (-not (Test-Path 'HKCU:\Software\Classes\rodin') -and -not (Test-Path "$env:APPDATA\Microsoft\Windows\SendTo\ROdin.lnk") -and -not (Test-Path "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\ROdin.lnk")) 'link rodin:, Enviar para e atalho removidos'
    Conferir ($ex -notcontains 'C:\JogoTeste' -and $ex -contains 'C:\DeOutro') 'exceção do antivírus criada pelo ROdin removida; a de fora continua' }
Preparar; Start-Process "$app\ROdin.exe"; Start-Sleep 25   # desinstalar com o ROdin aberto
Desinstalar '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'; Limpo; $c = Get-Content "$dados\config.json" -Raw | ConvertFrom-Json; Write-Host "    config: $(@($c.PSObject.Properties).Count) opções, tema $($c.Tema)"; Conferir (@($c.PSObject.Properties).Count -gt 5 -and (Test-Path "$dados\log.txt") -and (Test-Path "$dados\desfazer.json")) 'configurações e histórico mantidos'

Write-Host '== Desinstalar apagando tudo'
Start-Process $Setup -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait; Preparar; New-Item -ItemType Directory -Force "$dados\Pasta de outro programa" | Out-Null; Set-Content "$dados\Pasta de outro programa\x.txt" 'x'
$jaAbertas = @([Windows.Automation.AutomationElement]::RootElement.FindAll('Children', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.NativeWindowHandle }); Desinstalar '/NORESTART'; $w = $null; for ($i = 0; $i -lt 30 -and -not $w; $i++) { Start-Sleep 1; $w = [Windows.Automation.AutomationElement]::RootElement.FindAll('Children', [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.ClassName -eq '#32770' -and $_.Current.NativeWindowHandle -notin $jaAbertas -and $_.Current.Name -ne 'System Properties' } | Select-Object -First 1 }; Start-Sleep 1; if ($w) { Foto $w 'des'; $it = @($w.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)); Write-Host "    janela: $($w.Current.Name) | $(($it | ForEach-Object { "$($_.Current.ControlType.ProgrammaticName -replace 'ControlType\.'):$($_.Current.Name -replace '\s+', ' ')" }) -join ' | ')"; Conferir ([bool]($it | Where-Object { $_.Current.Name -match 'Manter os dados' })) 'o desinstalador pergunta sobre os dados'; $bc = $it | Where-Object { $_.Current.Name -match '^(Cancelar|Cancel)' } | Select-Object -First 1; if ($bc) { $bc.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() } else { [Windows.Forms.SendKeys]::SendWait('{ESC}') }; Start-Sleep 4; Conferir (Test-Path "$app\Odin.ps1") 'Cancelar não desinstala'; Get-Process unins*, _iu* -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 2 } else { throw 'FALHOU: a pergunta do desinstalador não apareceu' }
Desinstalar '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /TUDO'; Limpo
Conferir (-not (Test-Path "$dados\config.json") -and -not (Test-Path "$dados\motores") -and -not (Test-Path "$dados\log.txt")) 'dados do ROdin apagados'
Conferir (Test-Path "$dados\Pasta de outro programa\x.txt") 'pasta de outro programa não foi tocada'
if ($env:FOTOS) { Get-ChildItem C:\gancho\*.jpg | ForEach-Object { 'JPG64:' + $_.BaseName + ':' + [Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName)) } }
Fechar; Write-Host 'Instalar, abrir, atualizar, modo seguro, voltar e desinstalar: tudo conferido.'; exit 0

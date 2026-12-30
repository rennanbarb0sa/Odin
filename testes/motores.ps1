# Teste dos motores oficiais (roda no GitHub, PowerShell 5.1, como administrador).
#   sem parâmetro: prova que programa falso ou sem conferência é recusado
#   -Completo:     também baixa todos os motores de verdade, confere e executa cada um
param([switch]$Completo)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
$raiz = Split-Path $PSScriptRoot
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$txt = (Get-TextoOdin (Split-Path $PSScriptRoot))
$LogTxt = New-Object Collections.ArrayList
function Log([string]$m) { [void]$LogTxt.Add($m); Write-Host "   log: $m" }
function Conferir([bool]$ok, [string]$oque) { if ($ok) { Write-Host "ok  $oque" } else { throw "FALHOU: $oque" } }
$m1 = [regex]::Match($txt, '(?s)# >>> seguranca-pastas\r?\n(.*?)# >>> seguranca-pastas-fim'); $m2 = [regex]::Match($txt, '(?s)(\$script:MotoresOficiais = \[ordered\].*?)\r?\n# 1\.2\.19: apaga')
if (-not $m1.Success -or -not $m2.Success) { throw 'Não achei os blocos no Odin.ps1' }
$Handlers = @{}; $script:Portatil = $false; $script:PendRaiz = $null; $script:DadosTravados = $false
$DataDir = Join-Path $env:ProgramData 'OdinTesteMotores'; Remove-Item $DataDir -Recurse -Force -EA SilentlyContinue
. ([scriptblock]::Create($m1.Groups[1].Value)); . ([scriptblock]::Create($m2.Groups[1].Value))
$base = Join-Path $DataDir 'motores'
Conferir (Protect-PastaDados $DataDir) 'pasta de dados travada'; $script:DadosTravados = $true

# 1) programa falso na pasta do winget do usuário
$fake = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Falso_1"; New-Item -ItemType Directory -Force $fake | Out-Null; Copy-Item "$env:SystemRoot\System32\whoami.exe" "$fake\adb.exe"
Conferir ($null -eq (Get-MotorSeguro "$fake\adb.exe" 'ADB')) 'adb.exe da pasta do usuário é recusado'
Conferir (-not (Get-ChildItem $DataDir -Recurse -Filter adb.exe)) 'e não é copiado para a pasta protegida'
Conferir ($null -ne (Get-MotorSeguro "$env:SystemRoot\System32\whoami.exe" 'teste')) 'programa de pasta só de administrador é aceito'
# 2) programa dentro da pasta protegida, mas sem a ficha de conferência
New-Item -ItemType Directory -Force "$base\oficial\platform-tools\x" | Out-Null; Copy-Item "$fake\adb.exe" "$base\oficial\platform-tools\x\adb.exe"
Conferir ($null -eq (Get-MotorOficial 'adb')) 'motor sem ficha de conferência não vale'
Conferir ($null -eq (Get-MotorSeguro "$base\oficial\platform-tools\x\adb.exe" 'ADB')) 'nem pelo outro caminho'
Remove-Item "$base\oficial" -Recurse -Force
# 3) pacote adulterado: impressão digital diferente da oficial
$ruim = $script:MotoresOficiais['aria2'].Clone(); $ruim.Sha = '0' * 64; $erro = ''
try { [void](Install-MotorOficial $ruim $base) } catch { $erro = $_.Exception.Message }
Conferir ($erro -match 'impressão digital') "pacote adulterado é recusado ($erro)"
Conferir (-not (Get-ChildItem $base -Recurse -File)) 'e não sobra nenhum arquivo dele'
# 4) assinatura de outra empresa
$ruim = $script:MotoresOficiais['aria2'].Clone(); $ruim.Assin = 'Google LLC'; $erro = ''
try { [void](Install-MotorOficial $ruim $base) } catch { $erro = $_.Exception.Message }
Conferir ($erro -match 'assinatura') "programa sem a assinatura esperada é recusado ($erro)"
Conferir (-not (Get-ChildItem $base -Recurse -File)) 'e não sobra nenhum arquivo dele'

if ($Completo) {
    foreach ($k in $script:MotoresOficiais.Keys) {
        $t = Get-Date; $r = Install-MotorOficial $script:MotoresOficiais[$k] $base; $e = Get-MotorOficial $k
        Conferir ($r.Nova -and $e -and (Test-Path -LiteralPath $e)) "$k $($r.Versao) baixado e conferido em $([int]((Get-Date) - $t).TotalSeconds) s: $e"
        Conferir (-not (Test-GravavelPorUsuario $e)) "  $k não pode ser trocado por usuário comum"
        Write-Host ('  tamanho em disco: {0:N0} MB' -f ((Get-ChildItem (Split-Path $e) -Recurse -File | Measure-Object Length -Sum).Sum / 1MB))
    }
    $ErrorActionPreference = 'Continue'
    $arg = @{ ffmpeg = '-version'; ytdlp = '--version'; aria2 = '--version'; adb = 'version'; scrcpy = '--version'; presentmon = '--help'; speedtest = '--version' }
    foreach ($k in $arg.Keys) { $o = @(& (Get-MotorOficial $k) $arg[$k] 2>&1 | ForEach-Object { "$_" } | Where-Object { $_.Trim() }); Conferir ($o.Count -gt 0) "$k executa: $($o[0])" }
    # yt-dlp com os mesmos parâmetros do Conversor: tem que enxergar o Deno conferido
    $cv = [IO.File]::ReadAllText((Join-Path $raiz 'modulos\Conversor.ps1')); $f = [regex]::Match($cv, '(?m)^function Get-YtBase.*$').Value; . ([scriptblock]::Create($f))
    $y = Get-MotorOficial 'ytdlp'; $o = (& $y @(Get-YtBase $y) -v --ffmpeg-location (Split-Path (Get-MotorOficial 'ffmpeg')) 2>&1 | ForEach-Object { "$_" }) -join "`n"; Write-Host $o
    Conferir ($o -match 'JS runtimes: deno' -and $o -match 'ffmpeg') 'yt-dlp enxerga o Deno e o FFmpeg conferidos'
    Add-Type -Path (Get-MotorOficial 'lhm') -EA Stop; $c = New-Object LibreHardwareMonitor.Hardware.Computer; $c.IsCpuEnabled = $true; $c.Open(); Conferir (@($c.Hardware).Count -gt 0) "leitor de sensores carrega no PowerShell 5.1 ($($c.Hardware[0].Name))"; $c.Close()
    $r = Install-MotorOficial $script:MotoresOficiais['aria2'] $base; Conferir (-not $r.Nova -and $r.Exe) 'segunda vez não baixa de novo'
    $pen = 'C:\OdinPenTeste'; [void](Install-MotorOficial $script:MotoresOficiais['aria2'] $pen -Pendrive); [void](Install-MotorOficial $script:MotoresOficiais['aria2'] $pen -Pendrive); Conferir (Test-Path "$pen\aria2\aria2c.exe") 'pendrive: motor na pasta certa, inclusive ao baixar por cima'
    Remove-Item $pen -Recurse -Force
}
Remove-Item $fake -Recurse -Force -EA SilentlyContinue; Remove-Item $DataDir -Recurse -Force -EA SilentlyContinue
Write-Host 'Motores oficiais: tudo conferido.'
exit 0

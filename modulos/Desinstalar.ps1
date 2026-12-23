# Limpeza da desinstalação (1.2.27). O desinstalador chama antes de apagar os arquivos do programa.
#   sempre: fecha o ROdin; tira tarefas agendadas, exceções do antivírus que ele criou, link rodin:, "Enviar para" e atalhos dele
#   -Tudo:  também apaga configurações, histórico e os programas que o ROdin baixou
param([switch]$Tudo)
$ErrorActionPreference = 'SilentlyContinue'
$dados = Join-Path $env:ProgramData 'Odin'; $log = Join-Path $env:TEMP 'rodin-desinstalar.log'
function L([string]$m) { Add-Content -LiteralPath $log -Value "[$(Get-Date -Format 'dd/MM HH:mm:ss')] $m" -Encoding UTF8 }
$app = Split-Path $PSScriptRoot; $rx = [regex]::Escape((Join-Path $app 'Odin.ps1'))
Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -ne $PID -and (($_.Name -eq 'powershell.exe' -and ($_.CommandLine -match $rx -or $_.CommandLine -match [regex]::Escape((Join-Path $app 'modulos\')))) -or ($_.ExecutablePath -and $_.ExecutablePath.StartsWith("$dados\", [StringComparison]::OrdinalIgnoreCase))) } | Where-Object { $_.CommandLine -notmatch 'Desinstalar\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force; L "fechado: $($_.Name) $($_.ProcessId)" }
Get-ScheduledTask -TaskName 'Odin - *', 'ROdin - *' | ForEach-Object { Unregister-ScheduledTask -TaskName $_.TaskName -TaskPath $_.TaskPath -Confirm:$false; L "tarefa: $($_.TaskName)" }
# exceções do antivírus que o próprio ROdin criou (as de fora não estão nesta lista)
$cfg = $null; try { $cfg = Get-Content -LiteralPath "$dados\config.json" -Raw -Encoding UTF8 -EA Stop | ConvertFrom-Json } catch {}
foreach ($x in @($cfg.AvExc)) { if ($x -and $x.Dir) { Remove-MpPreference -ExclusionPath ([string]$x.Dir); L "exceção do antivírus: $($x.Dir)" } }
if ($cfg -and $cfg.AvExc) { $cfg.AvExc = @(); $cfg | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$dados\config.json" -Encoding UTF8 }
# link rodin: de cada usuário com sessão carregada, só se apontar para o ROdin
foreach ($h in @(Get-ChildItem Registry::HKEY_USERS | Where-Object { $_.PSChildName -like '*_Classes' })) {
    $k = "Registry::HKEY_USERS\$($h.PSChildName)\rodin"; if ("$((Get-Item -LiteralPath "$k\shell\open\command").GetValue(''))" -match 'Odin\.ps1') { Remove-Item -LiteralPath $k -Recurse -Force; L "link rodin: ($($h.PSChildName))" }
    $k = "Registry::HKEY_USERS\$($h.PSChildName)\AppUserModelId\Rennan.ROdin"; if (Test-Path -LiteralPath $k) { Remove-Item -LiteralPath $k -Recurse -Force; L 'nome das notificações' } }
$sh = New-Object -ComObject WScript.Shell
$perfis = @(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\*' | ForEach-Object { $_.ProfileImagePath } | Where-Object { $_ -and $_ -notlike "$env:SystemRoot*" })
foreach ($p in $perfis) {
    foreach ($s in 'AppData\Roaming\Microsoft\Windows\SendTo', 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs', 'Desktop', 'OneDrive\Desktop', 'OneDrive\Área de Trabalho') {
        $a = Join-Path $p "$s\ROdin.lnk"; if (Test-Path -LiteralPath $a) { $t = $sh.CreateShortcut($a); if ("$($t.TargetPath) $($t.Arguments)" -match 'Odin\.ps1|ROdin\.exe') { Remove-Item -LiteralPath $a -Force; L "atalho: $a" } } }
    if ($Tudo) { $c = Join-Path $p 'AppData\Roaming\Odin'
        foreach ($f in 'conversor.json', 'gravar.json', 'perifericos.json', 'overlay.json', 'overlay-aviso.txt') { Remove-Item -LiteralPath (Join-Path $c $f) -Force }
        if ((Test-Path -LiteralPath $c) -and -not (Get-ChildItem -LiteralPath $c -Force)) { Remove-Item -LiteralPath $c -Force }
        $m = Join-Path $p 'AppData\Local\ROdin'; Remove-Item -LiteralPath (Join-Path $m 'torrent\dht.dat') -Force   # apoio do torrent
        foreach ($c in "$m\torrent", $m) { if ((Test-Path -LiteralPath $c) -and -not (Get-ChildItem -LiteralPath $c -Force)) { Remove-Item -LiteralPath $c -Force } } }
}
if ($Tudo -and (Test-Path -LiteralPath $dados)) {
    # só o que o ROdin cria: uma pasta de outra origem ali dentro não é apagada
    Get-ChildItem -LiteralPath $dados -Force | Where-Object { -not $_.PSIsContainer -or $_.Name -match '^(cs|icones|motores|sessoes|versao-anterior|atualizar|torrents|jogos-cfg|platform-tools|config-antiga-.*)$' } | Remove-Item -Recurse -Force
    if (Get-ChildItem -LiteralPath $dados -Force) { L "ficou em $dados`: $((Get-ChildItem -LiteralPath $dados -Force | ForEach-Object { $_.Name }) -join ', ')" } else { Remove-Item -LiteralPath $dados -Force; L 'dados apagados' }
}
L "fim (tudo=$([bool]$Tudo))"; exit 0

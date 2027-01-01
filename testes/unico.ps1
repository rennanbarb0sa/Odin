# Um ROdin só: abrir de novo avisa o que já está aberto, em vez de abrir outro.
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
$bloco = [regex]::Match([IO.File]::ReadAllText("$raiz\Odin.ps1"), '(?s)# >>> um-so\r?\n(.*?)# >>> um-so-fim').Groups[1].Value
. ([scriptblock]::Create($bloco)); $script:RodinUnico = $null
Ok ((Get-NomeUnico 'C:\Program Files\Odin') -ceq (Get-NomeUnico 'c:\program files\odin\') -and (Get-NomeUnico 'C:\Odin') -cne (Get-NomeUnico 'D:\Odin')) 'mesma pasta, mesmo nome; outra pasta, outro nome'
$nome = Get-NomeUnico "C:\teste-$PID"
# outro processo faz o papel do segundo clique e diz o que recebeu no código de saída
function Segundo([string]$semMostrar, [int]$seg) {
    $cmd = $bloco + "`n`$r = Enter-RodinUnico '$nome' `$$semMostrar $seg; exit `$(switch (`$r) { 'primeiro' { 11 } 'atendido' { 12 } 'mudo' { 13 } })"
    $p = Start-Process powershell.exe -PassThru -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))); $null = $p.Handle; $p
}
function Saida($p) { if ($p.WaitForExit(60000)) { $p.ExitCode } else { $p.Kill(); 'não terminou' } }
Ok ((Enter-RodinUnico $nome $false 1) -eq 'primeiro' -and $script:RodinUnico) 'o primeiro abre'
$p = Segundo 'false' 30; $viu = $script:RodinUnico.WaitOne(30000); $s = Saida $p; Ok ($viu -and $s -eq 12) "o segundo pede para mostrar a janela e sai ($s)"
$s = Saida (Segundo 'true' 30); Ok ($s -eq 12 -and -not $script:RodinUnico.WaitOne(0)) "iniciar com o Windows, já aberto: sai sem mostrar a janela ($s)"
$s = Saida (Segundo 'false' 2); Ok ($s -eq 13) "o primeiro travado: o segundo desiste ($s)"
$p = Segundo 'false' 50; Start-Sleep 5; Exit-RodinUnico; $s = Saida $p; Ok ($s -eq 11) "o primeiro fechou enquanto o segundo esperava: o segundo abre ($s)"
if ($falhas) { "$falhas falha(s)" | Out-Host; exit 1 }; 'Um ROdin só: tudo certo.' | Out-Host

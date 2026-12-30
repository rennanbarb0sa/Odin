# Correções da revisão de 30/12/2026: backup, atualização, vigia do pendrive, repetidas do celular, limpeza, ajustes e discos.
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$txt = (Get-TextoOdin (Split-Path $PSScriptRoot)); $utf = New-Object Text.UTF8Encoding $true
function Bloco([string]$n, [string]$de = $txt) { $m = [regex]::Match($de, "(?s)# >>> $n\r?\n(.*?)# >>> $n-fim"); if (-not $m.Success) { throw "Não achei o bloco $n" }; [scriptblock]::Create($m.Groups[1].Value) }
$script:Logs = @(); function Log($m) { $script:Logs += $m }
$t = Join-Path ([IO.Path]::GetTempPath()) ('rodin-correcoes-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $t | Out-Null
$naWin = $env:OS -eq 'Windows_NT'; $eu = if ($naWin) { (Get-Process -Id $PID).Path } else { [Environment]::ProcessPath }

'== Backup para formatar'
. (Bloco 'backup-formatar')
# explorer não abre no teste; a janela do backup roda num PowerShell à parte
$ini = "function Start-Process { }`n"
function Rodar-Backup([string]$dest, [string[]]$et, [string]$antes = '') { $p = Join-Path $t 'bk.ps1'; [IO.File]::WriteAllText($p, $ini + $antes + "`n" + (New-ScriptBackup $dest $et), $utf); (& $eu -NoProfile -ExecutionPolicy Bypass -File $p 2>&1 | Out-String) }
$orig = Join-Path $t "Fotos d'Ávila"; New-Item -ItemType Directory $orig | Out-Null; [IO.File]::WriteAllText((Join-Path $orig 'a.txt'), 'oi')
$dest = Join-Path $t "Backup d'Ávila"; $et = "Etapa 'Fotos' { Copiar 'Fotos' $(Format-PsTexto $orig) `"`$D/Pessoal`" }"
$rc = if ($naWin) { '' } else { 'function robocopy.exe { New-Item -ItemType Directory $args[1] -Force | Out-Null; Copy-Item "$($args[0])/*" $args[1]; $global:LASTEXITCODE = 1 }' }
$r = Rodar-Backup $dest @($et) $rc; Ok ($r -match 'Backup salvo em' -and $r -notmatch 'INCOMPLETO' -and (Test-Path -LiteralPath (Join-Path $dest 'Pessoal/a.txt'))) 'pasta com apóstrofo: copiou e avisou que salvou'
$r = Rodar-Backup $dest @($et) 'function robocopy.exe { "ERRO 112 (0x00000070) Copiando arquivo"; $global:LASTEXITCODE = 8 }'; Ok ($r -match 'BACKUP INCOMPLETO' -and $r -notmatch 'Backup salvo') 'cópia que falhou: não diz que salvou'
$r = Rodar-Backup $dest @("Etapa 'Drivers' { throw 'x' }"); Ok ($r -match 'BACKUP INCOMPLETO: 1') 'etapa com erro: não diz que salvou'
[IO.File]::WriteAllText((Join-Path $t 'arquivo'), 'x'); $r = Rodar-Backup (Join-Path $t 'arquivo/sub') @(); Ok ($r -match 'BACKUP INCOMPLETO') 'destino que não dá para criar: não diz que salvou'
$r = Rodar-Backup $dest @("Etapa 'Videos' { Copiar 'Videos' '' `"`$D/v`" }"); Ok ($r -match 'não existe neste PC' -and $r -match 'Backup salvo') 'pasta que não existe no PC não é falha'

'== Atualização'
$upd = [regex]::Match($txt, "(?s)\`$script:UpdScriptTxt = @'\r?\n(.*?)\r?\n'@").Groups[1].Value -replace '(?m)^Start-Process .*$', '' -replace 'Start-Sleep -Milliseconds 800', ''; if (-not $naWin) { $upd = $upd.Replace("TrimStart('\')", "TrimStart('/')") }
# no teste, a cópia do zz.ps1 novo grava só um pedaço e falha, como num disco cheio
$quebra = 'function Copy-Item { param($LiteralPath, $Destination, [switch]$Force) if ($LiteralPath -like "*novo*zz.ps1") { [IO.File]::WriteAllText($Destination, "NOV"); throw "disco cheio" }; Microsoft.PowerShell.Management\Copy-Item -LiteralPath $LiteralPath -Destination $Destination -Force -EA Stop }'
$us = Join-Path $t 'upd.ps1'; $usr = Join-Path $t 'upd-ruim.ps1'; [IO.File]::WriteAllText($us, $upd, $utf); [IO.File]::WriteAllText($usr, $upd.Replace("`$ErrorActionPreference = 'Stop'", "`$ErrorActionPreference = 'Stop'; $quebra"), $utf)
$app = Join-Path $t 'app'; $dd = Join-Path $t 'dd'; New-Item -ItemType Directory $app, $dd | Out-Null
function Novo { $s = Join-Path $t 'pac/novo'; New-Item -ItemType Directory (Join-Path $s 'mod') -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $s 'zz.ps1'), 'NOVO INTEIRO'); [IO.File]::WriteAllText((Join-Path $s 'a.txt'), 'A2'); [IO.File]::WriteAllText((Join-Path $s 'extra.txt'), 'E'); $s }
[IO.File]::WriteAllText((Join-Path $app 'zz.ps1'), 'VELHO'); [IO.File]::WriteAllText((Join-Path $app 'a.txt'), 'A1')
$bak = Join-Path $dd 'versao-anterior'; $res = Join-Path $dd 'res.txt'; function Ler($p) { [IO.File]::ReadAllText((Join-Path $app $p)) }
& $eu -NoProfile -ExecutionPolicy Bypass -File $usr -Modo atualizar -Src (Novo) -App $app -Bak $bak -Res $res -VerNova 2 -VerAntiga 1 | Out-Null
Ok ((Get-Content $res -Raw) -like 'erro|*' -and (Ler 'zz.ps1') -eq 'VELHO' -and (Ler 'a.txt') -eq 'A1') 'arquivo cortado no meio volta inteiro'
Ok (-not (Test-Path (Join-Path $app 'extra.txt'))) 'arquivo que só existe na versão nova não fica para trás'
& $eu -NoProfile -ExecutionPolicy Bypass -File $us -Modo atualizar -Src (Novo) -App $app -Bak $bak -Res $res -VerNova 2 -VerAntiga 1 | Out-Null
Ok ((Get-Content $res -Raw).Trim() -eq 'ok|2' -and (Ler 'zz.ps1') -eq 'NOVO INTEIRO' -and (Test-Path (Join-Path $app 'extra.txt'))) 'atualização normal'
& $eu -NoProfile -ExecutionPolicy Bypass -File $us -Modo voltar -App $app -Bak $bak -Res $res | Out-Null
Ok ((Get-Content $res -Raw).Trim() -eq 'voltou|1' -and (Ler 'zz.ps1') -eq 'VELHO' -and -not (Test-Path (Join-Path $app 'extra.txt'))) 'voltar de versão tira o que era só da nova'

'== Vigia do pendrive'
. (Bloco 'vigia-pen'); $v = Get-VigiaTexto '0A1B2C3D'; $tk = $null; $er = $null; [void][Management.Automation.Language.Parser]::ParseInput($v, [ref]$tk, [ref]$er)
Ok (-not $er -and $v.Contains("`$serie = '0A1B2C3D'") -and $v -notmatch 'RunAs') 'texto do vigia sem erro de sintaxe'
$e = ''; try { [void](Get-VigiaTexto "x'; calc") } catch { $e = 'recusou' }; Ok ($e -eq 'recusou') 'número de série estranho é recusado'
Ok ($txt -match 'New-ScheduledTaskPrincipal -UserId \$Conta -LogonType Interactive -RunLevel Limited') 'o vigia não roda como administrador'

'== Mídias repetidas do celular'
. (Bloco 'mob-repetidas'); $cmd = Get-MobApagarCmd "/sdcard/a d'b.jpg" '/sdcard/c.jpg'
Ok ($cmd.Contains("'/sdcard/a d'\''b.jpg'") -and $cmd -notmatch '"') 'nome com apóstrofo vai certo para o celular'
if (-not $naWin) {
    $k = Join-Path $t "k d'x.jpg"; $c = Join-Path $t 'c.jpg'; function No-Celular { (& sh -c (Get-MobApagarCmd $k $c) | Out-String).Trim() }
    'foto' | Set-Content -LiteralPath $k; 'foto' | Set-Content $c; Ok ((No-Celular) -eq 'ROK' -and -not (Test-Path $c) -and (Test-Path -LiteralPath $k)) 'cópia igual: apaga só a cópia'
    'outra' | Set-Content $c; Ok ((No-Celular) -eq '' -and (Test-Path $c)) 'conteúdo mudou: não apaga'
    Remove-Item -LiteralPath $k; Ok ((No-Celular) -eq '' -and (Test-Path $c)) 'original sumiu: não apaga a última cópia'
    & ln $c $k; Ok ((No-Celular) -eq '' -and (Test-Path $c)) 'mesmo arquivo com dois nomes: não apaga'
}

'== Limpeza e cópias'
. (Bloco 'temp-velho'); $tp = Join-Path $t 'temp'; New-Item -ItemType Directory "$tp/velha", "$tp/mista" | Out-Null
foreach ($f in 'velho.txt', 'novo.txt', 'velha/x.txt', 'mista/x.txt', 'mista/recente.txt') { [IO.File]::WriteAllText("$tp/$f", 'x') }
$an = (Get-Date).AddDays(-5); if ($naWin) { foreach ($f in @(Get-ChildItem $tp -Recurse) ) { if ($f.Name -notin 'novo.txt', 'recente.txt') { $f.CreationTime = $an; $f.LastWriteTime = $an } } } else { & find $tp -mindepth 1 -not -name novo.txt -not -name recente.txt -exec touch -d '5 days ago' '{}' + }
$n = @(Get-TempVelho $tp | ForEach-Object { $_.Name } | Sort-Object) -join ','
if ($naWin) { Ok ($n -eq 'velha,velho.txt') "temporários: só sai o que é antigo ($n)"; Ok (@(Get-TempArquivos $tp).Count -eq 2) 'a medida conta só o que vai sair' }
$jc = [regex]::Match($txt, '(?s)# >>> cop-erro\r?\n(.*?)# >>> cop-erro-fim').Groups[1].Value; . ([scriptblock]::Create($jc))
Ok (Test-CopErro '2026/12/30 10:00:00 ERRO 32 (0x00000020) Copiando arquivo C:\x\a.txt') 'erro do robocopy em português'; Ok (Test-CopErro '2026/12/30 10:00:00 ERROR 5 (0x00000005) Copying File C:\x\a.txt') 'erro do robocopy em inglês'
Ok (-not (Test-CopErro "  `t  123`tC:\Fotos\Erros de português.txt")) 'arquivo com "erro" no nome não é falha'
. (Bloco 'cop-semanal'); $ar = Get-CopSemanalArgs 'C:\' 'D:\Backups\Meu PC\' 'C:\l.log'; Ok ($ar.StartsWith('"C:\." "D:\Backups\Meu PC" /E')) 'backup semanal: C:\ é a raiz'
Ok ($null -eq (Get-CopSemanalVelha $ar) -and (Get-CopSemanalVelha '"C:" "D:\B" /E').O -eq 'C:' -and (Get-CopSemanalVelha '"C:\Fotos" "E:" /E').D -eq 'E:') 'reconhece a tarefa antiga com a raiz errada'
Ok ((Test-CopDentro 'C:\' 'C:\Users\x\Backups') -and -not (Test-CopDentro 'C:\Fotos' 'C:\Fotos2')) 'destino dentro da origem'
. (Bloco 'takeown-sim'); if ($naWin) { Ok ((Get-TakeownSim) -in 'Y', 'S', 'J', 'O') 'takeown aceita a resposta deste idioma' }
$temAntes = $env:TEMP; $env:TEMP = $t; function takeown.exe { $global:LASTEXITCODE = if ($args[-1] -eq 'S') { 0 } else { 1 } }; Ok ((Get-TakeownSim) -eq 'S') 'takeown em português: responde S'; Remove-Item function:takeown.exe; $env:TEMP = $temAntes
. (Bloco 'dup-apagar'); foreach ($f in 'd1', 'd2', 'd3', 'd4') { [IO.File]::WriteAllText("$t/$f", 'x') }
$l = @(@(1, 'd1'), @(1, 'd2'), @(2, 'd3'), @(2, 'd4'), @(3, 'nao-existe'), @(3, 'd1b') | ForEach-Object { [pscustomobject]@{ Grupo = $_[0]; Arquivo = "$t/$($_[1])" } }); [IO.File]::WriteAllText("$t/d1b", 'x')
Ok ((@(Get-DupSemSobra $l @($l[0], $l[2], $l[3], $l[5]) | ForEach-Object { $_.Name }) -join ',') -eq '2,3') 'duplicados: acha os grupos que ficariam sem nenhuma cópia'

'== Arquivos de configuração'
. (Bloco 'gravar-seguro'); $j = Join-Path $t 'c.json'; Save-ArquivoSeguro $j '{"N":"ação 1"}'; Save-ArquivoSeguro $j '{"N":"ação 2"}'
Ok ((Get-Content $j -Raw | ConvertFrom-Json).N -eq 'ação 2' -and (Read-JsonSeguro "$j.bak").N -eq 'ação 1' -and -not (Test-Path "$j.novo")) 'grava com acento e guarda a versão anterior'
[IO.File]::WriteAllText($j, '{"N":"aç'); $script:Logs = @(); Ok ((Read-JsonSeguro $j).N -eq 'ação 1' -and (Test-Path "$j.ruim") -and $script:Logs.Count -eq 1) 'arquivo cortado: usa a cópia e avisa'
[IO.File]::WriteAllBytes($j, (New-Object byte[] 50)); Ok ((Read-JsonSeguro $j).N -eq 'ação 1') 'arquivo cheio de zeros: usa a cópia'
Ok ($null -eq (Read-JsonSeguro (Join-Path $t 'nao.json'))) 'sem arquivo: começa do zero'
. (Bloco 'modo-seguro' ([IO.File]::ReadAllText((Join-Path $raiz 'modulos/ModoSeguro.ps1'))))
$da = Join-Path $t 'dados'; $cf = Join-Path $t 'cfg'; New-Item -ItemType Directory $da, $cf | Out-Null
[IO.File]::WriteAllText("$da/config.json", '{"Tema":"X","Mudancas":[{"Id":"1","Nome":"DNS","Ref":{"A":{"B":"c"}}}],"LimpezaHist":[{"Data":"01/01","Bytes":5}],"Perfis":[{"Id":"j","Gpu":true}],"AvExc":[{"Id":"1","Dir":"C:\\J"}]}', $utf)
$bk = Reset-ConfigRodin $da $cf; $c = Get-Content "$da/config.json" -Raw -Encoding UTF8 | ConvertFrom-Json
Ok (-not $c.Tema -and @($c.Mudancas).Count -eq 1 -and $c.Mudancas[0].Ref.A.B -eq 'c' -and @($c.LimpezaHist).Count -eq 1 -and $c.Perfis[0].Gpu -and @($c.AvExc).Count -eq 1 -and (Test-Path "$bk/config.json")) 'configurações de fábrica: mantém o Desfazer e o histórico'

if ($naWin) {
    '== Ajustes do registro'
    . (Bloco 'ajustes-reg'); $k = 'HKCU:\Software\ROdinTeste'; Remove-Item $k -Recurse -Force -EA SilentlyContinue
    $BackupFile = Join-Path $t 'desfazer.json'; $script:Backup = @{}
    foreach ($fn in 'Save-Backup', 'Apply-Tweak', 'Undo-Tweak') { $ast = [Management.Automation.Language.Parser]::ParseInput($txt, [ref]$null, [ref]$null); $f = $ast.Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $fn }, $true); . ([scriptblock]::Create($f.Extent.Text)) }
    New-Item $k -Force | Out-Null; New-ItemProperty $k -Name A -Value 7 -PropertyType DWord | Out-Null; New-ItemProperty $k -Name M -Value ([string[]]('x', 'y')) -PropertyType MultiString | Out-Null; New-ItemProperty $k -Name Bi -Value ([byte[]](1, 2)) -PropertyType Binary | Out-Null
    $Tweaks = @(@{ Id = 't'; Nome = 'Teste'; Aviso = ''; Reg = @(@{ P = $k; N = 'A'; V = 1; T = 'DWord' }, @{ P = $k; N = 'M'; V = 'z'; T = 'String' }, @{ P = $k; N = 'Bi'; V = 0; T = 'DWord' }, @{ P = "$k\Sub"; N = 'Novo'; V = 1; T = 'DWord' }) })
    function Volta { $script:Backup = @{}; $o = Read-JsonSeguro $BackupFile; foreach ($p in $o.PSObject.Properties) { $script:Backup[$p.Name] = $p.Value } }
    Apply-Tweak 't'; Volta; Ok ((Get-ItemProperty $k).A -eq 1 -and (Get-ItemProperty "$k\Sub").Novo -eq 1 -and $script:Backup.ContainsKey('t')) 'aplica e guarda o original'
    # chave sem permissão de escrita: o Windows recusa
    function Travar([bool]$on) { $r = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\ROdinTeste', 'ReadWriteSubTree', 'ChangePermissions,ReadPermissions'); $a = $r.GetAccessControl(); $ru = New-Object Security.AccessControl.RegistryAccessRule('Everyone', 'SetValue', 'Deny'); if ($on) { $a.AddAccessRule($ru) } else { [void]$a.RemoveAccessRule($ru) }; $r.SetAccessControl($a); $r.Close() }
    Travar $true; $script:Logs = @(); Undo-Tweak 't'; Ok ($script:Backup.ContainsKey('t') -and "$($script:Logs)" -match 'Erro ao desfazer' -and "$($script:Logs)" -notmatch 'Desfeito') 'recusa ao desfazer: avisa e mantém o valor original'
    Travar $false; Undo-Tweak 't'; $g = Get-Item $k; Ok ($g.GetValue('A') -eq 7 -and ($g.GetValue('M') -join ',') -eq 'x,y' -and "$($g.GetValueKind('Bi'))" -eq 'Binary' -and ($g.GetValue('Bi') -join ',') -eq '1,2' -and $null -eq (Get-ItemProperty "$k\Sub").Novo -and -not $script:Backup.ContainsKey('t')) 'desfaz tudo, com o tipo certo'
    Travar $true; $script:Logs = @(); Apply-Tweak 't'; Ok (-not $script:Backup.ContainsKey('t') -and "$($script:Logs)" -match 'Erro em' -and "$($script:Logs)" -notmatch 'Aplicado') 'recusa ao aplicar: não diz que aplicou'; Travar $false
    Remove-Item $k -Recurse -Force

    '== Discos'
    $dl = [regex]::Match($txt, "(?s)\`$DiscoLib = @'\r?\n(.*?)\r?\n'@").Groups[1].Value; function Fmt($x) { "$x" }; . ([scriptblock]::Create($dl))
    $us = @(Get-DiscosOdin $raiz); Ok ($us.Count -and -not @($us | Where-Object { $_.Ident.Length -lt 10 }).Count) "todas as unidades têm identidade ($($us.Count))"
    $jp = [regex]::Match($txt, "(?s)\`$jobPrepararDisco = \[scriptblock\]::Create\(\`$DiscoLib \+ @'\r?\n(.*?)\r?\n'@\)").Groups[1].Value
    foreach ($q in 'Initialize-Disk', 'New-Partition', 'Format-Volume') { Set-Item "function:$q" { $script:Mexeu = $true } }
    $d0 = Get-Disk | Select-Object -First 1; $script:Mexeu = $false
    $script:Logs = @(); $Arg = @{ N = $d0.Number; Id = 'outro' }; . ([scriptblock]::Create($jp)); Ok (-not $script:Mexeu -and "$($script:Logs)" -match 'outro disco') 'preparar: recusa se o disco mudou'
    $script:Logs = @(); $Arg = @{ N = $d0.Number; Id = (Get-DiscoId $d0) }; . ([scriptblock]::Create($jp)); Ok (-not $script:Mexeu -and "$($script:Logs)" -match 'partições') 'preparar: recusa disco que já tem partições'
    $jf = [regex]::Match($txt, "(?s)\`$jobFormatar = \[scriptblock\]::Create\(\`$DiscoLib \+ @'\r?\n(.*?)\r?\n'@\)").Groups[1].Value; function Send($a, $b) { $script:Env = $b }
    function Get-DiscosOdin { [pscustomobject]@{ Letra = 'X'; Protegido = $false; Protecao = ''; Ident = 'novo' } }
    $Arg = @{ Letra = 'X'; Fs = 'NTFS'; Rotulo = ''; Odin = ''; Ident = 'velho' }; . ([scriptblock]::Create($jf)); Ok (-not $script:Mexeu -and $script:Env.Erro -match 'outro disco') 'formatar: recusa se a letra passou para outro disco'
    $Arg.Ident = 'novo'; . ([scriptblock]::Create($jf)); Ok ($script:Mexeu) 'formatar: segue quando é o mesmo disco'

    '== Vigia registrado de verdade'
    . (Bloco 'seguranca-pastas'); foreach ($fn in 'Remove-VigiaPen', 'Register-VigiaPen') { $ast = [Management.Automation.Language.Parser]::ParseInput($txt, [ref]$null, [ref]$null); $f = $ast.Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $fn }, $true); . ([scriptblock]::Create($f.Extent.Text)) }
    Register-VigiaPen '0A1B2C3D' "$env:USERDOMAIN\$env:USERNAME"; $tk = Get-ScheduledTask -TaskName $script:VigiaNome
    Ok ("$($tk.Principal.RunLevel)" -eq 'Limited' -and (Test-Path "$env:ProgramData\Odin\vigia.ps1") -and -not (Test-GravavelPorUsuario "$env:ProgramData\Odin\vigia.ps1")) 'tarefa sem administrador, arquivo protegido'
    Remove-VigiaPen; Ok (-not (Get-ScheduledTask -TaskName $script:VigiaNome -EA SilentlyContinue) -and -not (Test-Path "$env:ProgramData\Odin\vigia.ps1")) 'desligar tira a tarefa e o arquivo'
}
Remove-Item -LiteralPath $t -Recurse -Force -EA SilentlyContinue
if ($falhas) { throw "$falhas falha(s) nas correções" }; 'Correções: tudo certo.'

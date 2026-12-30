# Teste do cofre do backup (roda no GitHub, PowerShell 5.1, como administrador): salvar, conferir que não sobra senha em texto, errar a senha, adulterar, restaurar.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$txt = (Get-TextoOdin (Split-Path $PSScriptRoot))
function Conferir([bool]$ok, [string]$oque) { if ($ok) { Write-Host "ok  $oque" } else { throw "FALHOU: $oque" } }
$m = [regex]::Match($txt, '(?s)# >>> cofre-backup\r?\n(.*?)# >>> cofre-backup-fim'); if (-not $m.Success) { throw 'Não achei o cofre no Odin.ps1' }
. ([scriptblock]::Create($m.Groups[1].Value))
$t = 'C:\OdinTesteCofre'; Remove-Item $t -Recurse -Force -EA SilentlyContinue; New-Item -ItemType Directory $t | Out-Null
# netsh de mentira: exporta 2 redes e anota o que foi restaurado e as permissões da pasta temporária
Add-Type -OutputAssembly "$t\netsh.exe" -OutputType ConsoleApplication -TypeDefinition @"
using System; using System.IO; public class N { public static int Main(string[] a) { string l=string.Join(" ",a);
 if (l.Contains("export")) { string d=null; foreach (string x in a) if (x.StartsWith("folder=")) d=x.Substring(7); foreach (string n in new[]{"Casa Ação","Trabalho"}) File.WriteAllText(Path.Combine(d,"Wi-Fi-"+n+".xml"),"<WLANProfile><name>"+n+"</name><protected>false</protected><keyMaterial>SenhaSecreta-"+n+"</keyMaterial></WLANProfile>");
  File.WriteAllText(@"C:\OdinTesteCofre\acl.txt", new DirectoryInfo(d).GetAccessControl().GetSecurityDescriptorSddlForm(System.Security.AccessControl.AccessControlSections.Access)); return 0; }
 foreach (string x in a) if (x.StartsWith("filename=")) { File.AppendAllText(@"C:\OdinTesteCofre\restaurado.txt", File.ReadAllText(x.Substring(9))+"\n"); return 0; } return 1; } }
"@
$n = "$t\netsh.exe"; $arq = "$t\segredos.rodin"; $senha = 'Açaí com "aspas" 123'
$it = @(Read-WifiSalvos $n) + @(@{ Tipo = 'chave'; Nome = 'chave-windows'; Conteudo = 'AAAAA-BBBBB-CCCCC-DDDDD-EEEEE' })
Conferir ($it.Count -eq 3) 'leu as 2 redes e a chave'
$acl = [IO.File]::ReadAllText("$t\acl.txt"); Conferir ($acl -match '^D:P' -and $acl -notmatch ';;;(BU|WD|AU|IU)\)') "pasta temporária fechada para usuários comuns ($acl)"
Conferir (-not (Get-ChildItem $env:ProgramData -Directory -Filter 'ROdin-tmp-*')) 'pasta temporária apagada'
$sw = [Diagnostics.Stopwatch]::StartNew(); Protect-Cofre $it $senha $arq; Write-Host "    proteger e conferir: $($sw.ElapsedMilliseconds) ms"
$b = [IO.File]::ReadAllText($arq); Conferir ($b -notmatch 'SenhaSecreta|Trabalho|AAAAA') 'nada em texto no arquivo'
$e = ''; try { [void](Unprotect-Cofre $arq 'senha errada') } catch { $e = $_.Exception.Message }; Conferir ($e -eq 'SENHA') 'senha errada é recusada'
$j = $b | ConvertFrom-Json; $d = [Convert]::FromBase64String($j.dados); $d[5] = $d[5] -bxor 1; $j.dados = [Convert]::ToBase64String($d); $j | ConvertTo-Json | Set-Content "$t\ruim.rodin" -Encoding UTF8
$e = ''; try { [void](Unprotect-Cofre "$t\ruim.rodin" $senha) } catch { $e = $_.Exception.Message }; Conferir ($e -eq 'SENHA') 'arquivo adulterado é recusado'
$v = @(Unprotect-Cofre $arq $senha); Conferir ($v.Count -eq 3 -and $v[2].Conteudo -eq 'AAAAA-BBBBB-CCCCC-DDDDD-EEEEE') 'abre com a senha certa'
$r = Restore-Wifi $v $n; $rt = [IO.File]::ReadAllText("$t\restaurado.txt"); Conferir ($r.Ok -eq 2 -and $r.Erro -eq 0 -and $rt.Contains('SenhaSecreta-Casa Ação') -and $rt.Contains('SenhaSecreta-Trabalho')) 'devolveu as 2 redes, com acento'
Conferir (-not (Get-ChildItem $env:ProgramData -Directory -Filter 'ROdin-tmp-*')) 'pasta temporária apagada depois de restaurar'
# backup antigo, em texto
$a = "$t\ROdin-Backup-PC-1"; New-Item -ItemType Directory "$a\WiFi" -Force | Out-Null; Set-Content "$a\WiFi\r.xml" '<protected>false</protected><keyMaterial>SenhaAntiga</keyMaterial>'; Set-Content "$a\chave-windows.txt" 'Chave original: AAAAA-BBBBB-CCCCC-DDDDD-EEEEE'; Set-Content "$a\fica.txt" 'x'
Conferir (@(Find-SegredosEmTexto $t) -contains $a) 'acha o backup antigo'
$jb = [regex]::Match($txt, '(?s)\$jobCofreAntigo = \{\r?\n(.*?)\r?\n\}\r?\n\$Handlers').Groups[1].Value; $script:env1 = $null; function Log($x) { Write-Host "   log: $x" }; function Send($k, $x) { $script:env1 = $x }
$Arg = @{ Pastas = @($a); Senha = $senha; Fun = $m.Groups[1].Value }; . ([scriptblock]::Create($jb))
Conferir ($script:env1.Ok -eq 1 -and -not (Test-Path "$a\WiFi") -and -not (Test-Path "$a\chave-windows.txt") -and (Test-Path "$a\fica.txt") -and @(Unprotect-Cofre "$a\segredos.rodin" $senha).Count -eq 2) 'backup antigo cifrado, originais apagados e o resto intacto'
$t = 'C:\OdinTesteCofre'   # a tarefa acima usa $t por dentro
Conferir (-not @(Find-SegredosEmTexto $t).Count) 'não pergunta de novo'
Remove-Item $t -Recurse -Force; Write-Host 'Cofre do backup: tudo conferido.'; exit 0

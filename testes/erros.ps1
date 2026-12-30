# Teste do registro de erros: nada de senha no arquivo, erros esperados de fora, listas JSON lidas certo no PowerShell 5.1.
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$txt = (Get-TextoOdin (Split-Path $PSScriptRoot))
function Conferir([bool]$ok, [string]$oque) { if ($ok) { Write-Host "ok  $oque" } else { Write-Host "FALHOU: $oque"; exit 1 } }
$m = [regex]::Match($txt, '(?s)# >>> erros-mudos\r?\n(.*?)# >>> erros-mudos-fim'); Conferir $m.Success 'achei o bloco no Odin.ps1'
. ([scriptblock]::Create($m.Groups[1].Value))
foreach ($c in @(@('falhou senha=Abc123! fim', 'Abc123'), @('password: "xyz987"', 'xyz987'), @('netsh keyMaterial>Segredo99<', 'Segredo99'), @('chave AAAAA-BBBBB-CCCCC-DDDDD-EEEEE', 'BBBBB'), @('https://a.com/x?token=qwe55&b=1', 'qwe55'), @("$env:USERPROFILE\Desktop\a.txt", $env:USERNAME))) { $r = Hide-Sigilo $c[0]; Conferir (-not $r.Contains($c[1])) "esconde: $r" }
$Error.Clear()
function Teste-Fn { try { [int]'abc' } catch {} }; Teste-Fn; Teste-Fn
try { Get-Item 'C:\nao\existe' -EA Stop } catch {}; Get-Item 'C:\nao\existe2' -EA SilentlyContinue; Get-Command nao-existe-x -EA SilentlyContinue | Out-Null; Get-ItemProperty 'HKLM:\SOFTWARE' -Name naoexiste -EA SilentlyContinue
try { New-Object Windows.Controls.NaoExiste } catch {}; try { Comando-QueNaoExiste } catch {}
$l = @(Get-ErrosMudos $Error.ToArray() 'Teste'); $l | ForEach-Object { Write-Host "    $($_.Fn) linha $($_.Linha): $($_.Msg)" }
Conferir (@($l | Where-Object { $_.Fn -eq 'Teste-Fn' }).Count -eq 2) 'catch vazio aparece com a função'
Conferir ([bool]($l | Where-Object { $_.Msg -match 'NaoExiste' }) -and [bool]($l | Where-Object { $_.Msg -match 'Comando-QueNaoExiste' })) 'tipo e comando inexistentes aparecem'
Conferir (-not ($l | Where-Object { $_.Msg -match 'nao\\existe|nao-existe-x' })) 'arquivo que não existe fica de fora'
$j = '[{"Id":"a"},{"Id":"b"}]'; $n = 0; $x = $j | ConvertFrom-Json; foreach ($o in $x) { $n++ }; Conferir ($n -eq 2) 'lista JSON lida item por item'
$ruim = @('[1,2,3]' | ConvertFrom-Json).Count; $bom = @(('[1,2,3]' | ConvertFrom-Json)).Count; Write-Host "    @(json) = $ruim, @((json)) = $bom"; Conferir ($bom -eq 3) 'lista de números lida item por item'
Conferir (-not [regex]::IsMatch($txt, '@\([^()\r\n]*(?:\([^()]*\)[^()\r\n]*)*\| ConvertFrom-Json\)')) 'nenhum @(... | ConvertFrom-Json) no código'
Conferir (-not $txt.Contains('Windows.Controls.UniformGrid')) 'tipo UniformGrid com o nome certo'
Write-Host 'Registro de erros: tudo conferido.'; exit 0

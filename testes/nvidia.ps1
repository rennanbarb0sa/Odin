# Teste da leitura dos ajustes da NVIDIA, com um driver de mentira (testes\nvapi-falsa.c) que segue a documentação oficial
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $ler = "$raiz\modulos\LerNvidia.ps1"
$falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
$txt = [IO.File]::ReadAllText("$raiz\modulos\Jogos.ps1"); . ([scriptblock]::Create([regex]::Match($txt, '(?s)# >>> central-jogos\r?\n(.*?)# >>> central-jogos-fim').Groups[1].Value))
$fonte = [IO.File]::ReadAllText($ler)
Ok ($fonte -notmatch '(?i)0x577dd202|0xfcbc7e14|0x17093206|0xe4a26362|0x4347a9de') 'nenhuma função que grava, apaga ou restaura ajustes do driver está no leitor'
$gcc = @(Get-Command gcc.exe -EA SilentlyContinue)[0]; if (-not $gcc) { throw 'gcc não encontrado para montar o driver de mentira' }
$b = Join-Path $env:TEMP "nv-$PID"; New-Item -ItemType Directory -Force $b | Out-Null; $dll = "$b\falsa.dll"
& $gcc.Source -shared -O0 -w -static -o $dll "$PSScriptRoot\nvapi-falsa.c"; if (-not (Test-Path $dll)) { throw 'não montou o driver de mentira' }
# usa o mesmo trabalho em segundo plano do ROdin
$job = [scriptblock]::Create([regex]::Match($txt, '(?s)\$jobLerNvidia = \{\r?\n(.*?)\r?\n\}\r?\n\$Handlers').Groups[1].Value)
function Log($m) { $script:ult = $m }; function Send($k, $v) { $script:saiu = $v }
function Le([string]$exe, [string]$d, [int]$lim = 30) { $script:saiu = $null; $Arg = @{ Id = 'x'; Exe = $exe; Script = $ler; Limite = $lim; Dll = $d; Temp = "$b\tmp" }; . $job; $script:saiu.R }
$r = Le 'C:\Jogos ção\Call of Duty\cod.exe' $dll; Ok ($r.Ok -and $r.Conhecido) "lê o jogo conhecido $($r.Erro)"; Ok ($r.Perfil -eq 'Call of Duty: ação') "nome do perfil com acento: $($r.Perfil)"
$l = @(Get-NvLinhas $r.V $r.Conhecido); $h = @{}; foreach ($x in $l) { $h[$x.Nome] = "$($x.Hoje) | $($x.De)" }
Ok ($l.Count -eq 8) 'os oito ajustes'
foreach ($e in @(@('Energia da placa', 'Preferir desempenho máximo | só deste jogo'), @('Limite de FPS', 'Desligado | padrão da NVIDIA'), @('Qualidade das texturas', 'Alta qualidade | NVIDIA, para este jogo'), @('Otimização de threads', 'Automático | padrão da NVIDIA'), @('V-Sync', 'Desligado | ajuste geral do PC'), @('Baixa latência do driver', 'Ligada ou Ultra | só deste jogo'), @('G-SYNC / FreeSync', 'Permitido | padrão da NVIDIA'), @('DLSS trocado pelo driver', 'Sim, modelo K | só deste jogo'))) { Ok ($h[$e[0]] -eq $e[1]) "$($e[0]): $($h[$e[0]])" }
$t = Get-NvTexto 'Call of Duty' 'cod.exe' 'RTX 4060 Ti' '610.47' $r; Ok ($t -match 'Energia da placa: Preferir desempenho máximo \[só deste jogo\] 0x1' -and $t -notmatch 'Jogos ção') 'texto para enviar, sem o caminho da pasta'
$r = Le 'D:\x\outro.exe' $dll; $l = @(Get-NvLinhas $r.V $r.Conhecido); Ok ($r.Ok -and -not $r.Conhecido) 'jogo sem perfil usa os ajustes gerais'
Ok (@($l | Where-Object { $_.Nome -eq 'V-Sync' -and $_.Hoje -eq 'Ligado' -and $_.De -eq 'ajuste geral do PC' }).Count -and @($l | Where-Object { $_.Hoje -eq '141 FPS' -and $_.De -eq 'ajuste geral do PC' }).Count) 'e mostra os valores gerais'
$r = Le 'D:\x\estranho.exe' $dll; $l = @(Get-NvLinhas $r.V $r.Conhecido); Ok (@($l | Where-Object { $_.Nome -eq 'Energia da placa' -and $_.Hoje -eq 'Não reconhecido (0x4D)' }).Count) 'valor desconhecido não é adivinhado'
Ok (@($l | Where-Object { $_.Hoje -eq 'Não consegui ler' }).Count -eq 2) 'ajuste com erro ou de outro tipo não vira um valor errado'
$r = Le 'D:\x\cai.exe' $dll; Ok (-not $r.Ok -and $r.Erro) "driver que cai não derruba o ROdin: $($r.Erro)"
$r = Le 'D:\x\trava.exe' $dll 8; Ok (-not $r.Ok -and $r.Erro -match 'tempo') "driver que trava é encerrado: $($r.Erro)"
$r = Le 'D:\x\cod.exe' ''; Ok (-not $r.Ok -and $r.Erro -match 'não está instalado|driver respondeu') "PC sem NVIDIA: $($r.Erro)"
Remove-Item $b -Recurse -Force -EA SilentlyContinue
if ($falhas) { throw "$falhas falha(s) na leitura da NVIDIA" }; 'NVIDIA: tudo certo.'

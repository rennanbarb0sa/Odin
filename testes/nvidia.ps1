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
# mudar só neste jogo
$env:NVFALSA = "$b\mud.txt"; $cod = 'C:\Jogos ção\Call of Duty\cod.exe'
function Gr([string]$exe, $m) { $script:saiu = $null; $Arg = @{ Id = 'x'; Exe = $exe; Script = "$raiz\modulos\GravarNvidia.ps1"; Limite = 30; Dll = $dll; Temp = "$b\tmp"; Pedido = (ConvertTo-Json -InputObject @{ M = @($m) } -Depth 4 -Compress) }; . $job; $script:saiu.R }
function Lin { $r = Le $cod $dll; @(Get-NvLinhas $r.V $r.Conhecido) }
function Mapa($l) { $h = @{}; foreach ($x in $l) { $h[$x.Nome] = "$($x.Hoje) | $($x.De)" }; $h }
$l0 = Lin; $m0 = Mapa $l0; Ok (@($l0 | Where-Object { $_.Ed }).Count -eq 5) 'cinco ajustes podem mudar'
Ok (-not @(Get-NvMud $l0 (Get-NvPreNovo $l0 '')).Count) 'como está hoje: nada a mudar'; $n = Get-NvPreNovo $l0 'D'; $mu = @(Get-NvMud $l0 $n); Ok ($mu.Count -eq 1 -and $mu[0].Nome -eq 'Qualidade das texturas') 'Desempenho não repete o que o jogo já tem'
$es = @(Get-NvEscolhas ($l0 | Where-Object { $_.Nome -eq 'Limite de FPS' }) 180 | ForEach-Object { $_[0] }); Ok (($es -join ',') -eq 'Seguir o geral,Desligado,60 FPS,120 FPS,144 FPS,177 FPS,240 FPS') "limite pelo monitor: $($es -join ', ')"
$ruim = @(foreach ($k in $script:NvMuda.Keys) { foreach ($v in $script:NvMuda[$k]) { if ((Get-NvNomeVal $k $v $null) -match 'reconhecido') { $v } } }); Ok (-not $ruim.Count) "toda escolha tem nome $ruim"
$n = Get-NvPreNovo $l0 'Q'; $n["$(0x10835002L)"] = '177'; $n["$(0x00A879CFL)"] = '1199655232'; $mu = @(Get-NvMud $l0 $n); $ped = @($mu | ForEach-Object { $x = "$($n["$($_.Id)"])"; @{ I = $_.Id; V = $(if ($x -eq 'g') { $null } else { [long]$x }); Antes = $_.Antes } }); $r = Gr $cod $ped; $m1 = Mapa (Lin)
Ok ($r.Ok) "gravou $($r.Erro)"; Ok ($m1['Limite de FPS'] -eq '177 FPS | só deste jogo' -and $m1['V-Sync'] -eq 'Ligado | só deste jogo' -and $m1['Energia da placa'] -eq 'Normal | ajuste geral do PC') "leu de novo: $($m1['Limite de FPS']); $($m1['V-Sync']); $($m1['Energia da placa'])"
Ok ($m1['Baixa latência do driver'] -eq $m0['Baixa latência do driver'] -and $m1['DLSS trocado pelo driver'] -eq $m0['DLSS trocado pelo driver']) 'o resto do perfil não mudou'
$g = Le 'D:\x\outro.exe' $dll; Ok (@(Get-NvLinhas $g.V $g.Conhecido | Where-Object { $_.Hoje -eq '141 FPS' }).Count) 'o ajuste geral do PC não mudou'
$r2 = Gr $cod @($r.Volta | ForEach-Object { @{ I = $_.I; V = $_.V } }); $m2 = Mapa (Lin); Ok ($r2.Ok -and $m2['Energia da placa'] -eq $m0['Energia da placa'] -and $m2['Limite de FPS'] -eq $m0['Limite de FPS']) "Desfazer: $($m2['Energia da placa']); $($m2['Limite de FPS'])"
$x = Gr $cod @{ I = 0x10835002L; V = 60; Antes = '1;99;0;0' }; Ok (-not $x.Ok -and $x.Erro -match 'mudaram') "mudou por fora desde a leitura: $($x.Erro)"
$x = Gr $cod @{ I = 0x10E41E01L; V = 1 }; Ok (-not $x.Ok -and $x.Erro -match 'lista') "ajuste fora da lista: $($x.Erro)"; $x = Gr $cod @{ I = 0x10835002L; V = 5000 }; Ok (-not $x.Ok -and $x.Erro -match 'aceita') "valor absurdo: $($x.Erro)"
$x = Gr 'D:\x\outro.exe' @{ I = 0x10835002L; V = 60 }; Ok (-not $x.Ok -and $x.Erro -match 'perfil') "sem perfil, não toca no geral: $($x.Erro)"
$antes = [IO.File]::ReadAllText($env:NVFALSA); $x = Gr 'D:\x\recusa.exe' @{ I = 0x10835002L; V = 60 }; Ok (-not $x.Ok -and $x.Erro -match 'permissão') "driver recusou: $($x.Erro)"
$x = Gr 'D:\x\mente.exe' @{ I = 0x10835002L; V = 61 }; Ok (-not $x.Ok -and $x.Erro -match 'não ficou' -and [IO.File]::ReadAllText($env:NVFALSA) -eq $antes) "driver disse que gravou e não gravou: $($x.Erro)"
Remove-Item $env:NVFALSA; $env:NVFALSA = $null
$r = Le 'D:\x\outro.exe' $dll; $l = @(Get-NvLinhas $r.V $r.Conhecido); Ok ($r.Ok -and -not $r.Conhecido) 'jogo sem perfil usa os ajustes gerais'
Ok (@($l | Where-Object { $_.Nome -eq 'V-Sync' -and $_.Hoje -eq 'Ligado' -and $_.De -eq 'ajuste geral do PC' }).Count -and @($l | Where-Object { $_.Hoje -eq '141 FPS' -and $_.De -eq 'ajuste geral do PC' }).Count) 'e mostra os valores gerais'
$r = Le 'D:\x\estranho.exe' $dll; $l = @(Get-NvLinhas $r.V $r.Conhecido); Ok (@($l | Where-Object { $_.Nome -eq 'Energia da placa' -and $_.Hoje -eq 'Não reconhecido (0x4D)' }).Count) 'valor desconhecido não é adivinhado'
Ok (@($l | Where-Object { $_.Hoje -eq 'Não consegui ler' }).Count -eq 2) 'ajuste com erro ou de outro tipo não vira um valor errado'
$r = Le 'D:\x\cai.exe' $dll; Ok (-not $r.Ok -and $r.Erro) "driver que cai não derruba o ROdin: $($r.Erro)"
$r = Le 'D:\x\trava.exe' $dll 8; Ok (-not $r.Ok -and $r.Erro -match 'tempo') "driver que trava é encerrado: $($r.Erro)"
$r = Le 'D:\x\cod.exe' ''; Ok (-not $r.Ok -and $r.Erro -match 'não está instalado|driver respondeu') "PC sem NVIDIA: $($r.Erro)"
Remove-Item $b -Recurse -Force -EA SilentlyContinue
if ($falhas) { throw "$falhas falha(s) na leitura da NVIDIA" }; 'NVIDIA: tudo certo.'

# Teste do torrent: um .torrent feito na hora e servido por este mesmo PC (web seed). Não depende da internet.
$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot; $txt = [IO.File]::ReadAllText("$raiz\modulos\Torrent.ps1")
. ([scriptblock]::Create([regex]::Match($txt, '(?s)# >>> torrent-motor\r?\n(.*?)# >>> torrent-motor-fim').Groups[1].Value)); . $script:TorFuncoes
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$o = (Get-TextoOdin (Split-Path $PSScriptRoot)); function Log($m) { "   $m" | Out-Host }; $ProgressPreference = 'SilentlyContinue'
$m = [regex]::Match($o, "aria2\s+=\s+@\{[^\r\n]*Url = '([^']+)'; Sha = '([0-9a-fA-F]+)'"); if (-not $m.Success) { throw 'não achei o endereço do aria2' }
$b = Join-Path $env:TEMP "tor-$PID"; New-Item -ItemType Directory -Force "$b\web\Filme", "$b\dados" | Out-Null
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; Invoke-WebRequest $m.Groups[1].Value -OutFile "$b\a.zip" -UseBasicParsing
if ((Get-FileHash "$b\a.zip").Hash -ne $m.Groups[2].Value) { throw 'hash do aria2 diferente' }
Expand-Archive "$b\a.zip" "$b\aria"; $exe = (Get-ChildItem "$b\aria" -Recurse -Filter aria2c.exe).FullName
function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
$falhas = 0
# --- funções soltas
Ok ((Get-TorMagnet 'veja magnet:?xt=urn:btih:08ADA5A7A6183AAE1E09D831DF6748D566095A10&dn=Sintel+4K ok').Nome -eq 'Sintel 4K') 'lê o link magnético no meio do texto'
Ok (-not (Get-TorMagnet 'https://site.com/x')) 'recusa o que não é link magnético'; Ok (-not (Get-TorMagnet 'magnet:?xt=urn:btih:123')) 'recusa código quebrado'
Ok (-not (Test-TorDentro "$b\web" "$b\web\..\a.zip")) 'não aceita caminho fora da pasta'
cmd /c mklink /J "$b\web\Desvio" "$b\dados" | Out-Null; Set-Content "$b\dados\x.txt" 1; Ok (-not (Test-TorDentro "$b\web" "$b\web\Desvio\x.txt")) 'não segue desvio de pasta'; cmd /c rmdir "$b\web\Desvio"
# --- monta o torrent
$rnd = New-Object Random 7; $arqs = @(@('filme.mkv', 6MB), @('legenda.srt', 40KB), @('instalar codec.exe', 300KB)); $tudo = New-Object IO.MemoryStream
foreach ($a in $arqs) { $x = New-Object byte[] $a[1]; $rnd.NextBytes($x); [IO.File]::WriteAllBytes("$b\web\Filme\$($a[0])", $x); $tudo.Write($x, 0, $x.Length) }
$pc = 256KB; $d = $tudo.ToArray(); $sha = [Security.Cryptography.SHA1]::Create(); $hs = New-Object IO.MemoryStream
for ($k = 0; $k -lt $d.Length; $k += $pc) { $h = $sha.ComputeHash($d, $k, [math]::Min($pc, $d.Length - $k)); $hs.Write($h, 0, 20) }
$l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $l.Start(); $porta = $l.LocalEndpoint.Port; $l.Stop()
$ms = New-Object IO.MemoryStream; function Bs([string]$s) { $y = [Text.Encoding]::UTF8.GetBytes($s); $ms.Write($y, 0, $y.Length) }; function Bt([string]$s) { Bs "$([Text.Encoding]::UTF8.GetByteCount($s)):$s" }
Bs 'd'; Bt 'info'; Bs 'd'; Bt 'files'; Bs 'l'; foreach ($a in $arqs) { Bs 'd'; Bt 'length'; Bs "i$([long]$a[1])e"; Bt 'path'; Bs 'l'; Bt $a[0]; Bs 'ee' }; Bs 'e'
Bt 'name'; Bt 'Filme'; Bt 'piece length'; Bs "i$([long]$pc)e"; Bt 'pieces'; $p = $hs.ToArray(); Bs "$($p.Length):"; $ms.Write($p, 0, $p.Length); Bs 'e'; Bt 'url-list'; Bt "http://127.0.0.1:$porta/"; Bs 'e'
[IO.File]::WriteAllBytes("$b\filme.torrent", $ms.ToArray())
# --- servidor local (com suporte a pedaços)
$srv = Start-Job { param($porta, $web) $h = New-Object Net.HttpListener; $h.Prefixes.Add("http://127.0.0.1:$porta/"); $h.Start()
    while ($true) { $c = $h.GetContext(); try { $p = Join-Path $web ([Uri]::UnescapeDataString($c.Request.Url.AbsolutePath).TrimStart('/').Replace('/', '\')); $x = [IO.File]::ReadAllBytes($p); $i = 0; $f = $x.Length - 1
            if ("$($c.Request.Headers['Range'])" -match 'bytes=(\d+)-(\d*)') { $i = [int]$matches[1]; if ($matches[2]) { $f = [math]::Min($f, [int]$matches[2]) }; $c.Response.StatusCode = 206; $c.Response.AddHeader('Content-Range', "bytes $i-$f/$($x.Length)") }
            $c.Response.AddHeader('Accept-Ranges', 'bytes'); $c.Response.ContentLength64 = $f - $i + 1; if ($c.Request.HttpMethod -ne 'HEAD') { $c.Response.OutputStream.Write($x, $i, $f - $i + 1) } } catch { try { $c.Response.StatusCode = 404 } catch {} }; try { $c.Response.Close() } catch {} } } -ArgumentList $porta, "$b\web"
Start-Sleep 3
Add-Type -TypeDefinition $script:TorCodigo
$ResQ = New-Object 'Collections.Concurrent.ConcurrentQueue[object]'; $Sync = [hashtable]::Synchronized(@{ Run = $true }); $foto = @(); $ev = New-Object Collections.ArrayList
function Motor { param($Down = 0)
    $script:Tor = [hashtable]::Synchronized(@{ Ligado = $true; Fim = $false; Pid = 0; Cmd = (New-Object 'Collections.Concurrent.ConcurrentQueue[object]'); Down = $Down; Up = 100; Parar = $true })
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open(); foreach ($v in @(@('Tor', $script:Tor), @('Sync', $Sync), @('ResQ', $ResQ), @('Arg', @{ Fun = $script:TorFuncoes.ToString(); Exe = $exe; Meta = "$env:LOCALAPPDATA\ROdin-teste\torrent"; Lista = "$b\dados\torrents.json"; Guarda = "$b\dados\torrents" }))) { $rs.SessionStateProxy.SetVariable($v[0], $v[1]) }
    $script:ps = [powershell]::Create(); $ps.Runspace = $rs; [void]$ps.AddScript($script:TorMotor.ToString()); [void]$ps.BeginInvoke() }
function Le { $x = $null; while ($ResQ.TryDequeue([ref]$x)) { if ($x.K -eq 'TorEstado') { $script:foto = @($x.V) } else { [void]$ev.Add($x); if ($x.K -eq 'TorMsg') { "   msg: $($x.V)" | Out-Host } } } }
function Espera([scriptblock]$c, [int]$s = 30) { $f = (Get-Date).AddSeconds($s); while ((Get-Date) -lt $f) { Le; if (& $c) { return $true }; Start-Sleep -Milliseconds 200 }; $false }
function Manda($h) { $Tor.Cmd.Enqueue($h) }
function Fecha { $Tor.Ligado = $false; [void](Espera { $Tor.Fim } 15); $Tor.Fim }
$dl = "$b\Baixados ção"; New-Item -ItemType Directory $dl | Out-Null
try {
    Motor 700
    Manda @{ A = 'add'; Arq = "$b\filme.torrent"; Nome = 'x'; Pasta = $dl }
    Ok (Espera { @($ev | Where-Object { $_.K -eq 'TorEscolher' }).Count }) 'lê o .torrent e pede para escolher'
    $e = @($ev | Where-Object { $_.K -eq 'TorEscolher' })[0].V; Ok ($e.Nome -eq 'Filme' -and @($e.Arqs).Count -eq 3 -and $e.Arqs[0].N -eq 'Filme\filme.mkv' -and $e.Arqs[0].T -eq 6MB) "lista de arquivos com tamanho ($(@($e.Arqs | ForEach-Object { $_.N }) -join ', '))"
    Ok (-not @(Get-ChildItem $dl -Recurse -Force).Count) 'nada foi criado na pasta antes de escolher'
    Manda @{ A = 'add'; Arq = "$b\filme.torrent"; Nome = 'x'; Pasta = $dl }; Ok (Espera { @($ev | Where-Object { $_.K -eq 'TorMsg' -and $_.V -like '*já está na lista*' }).Count }) 'não repete o mesmo torrent'
    Manda @{ A = 'comecar'; Id = $e.Id; Sel = '1,3'; Total = 6MB + 300KB }
    Ok (Espera { $foto[0].Estado -eq 'baixando' -and $foto[0].Feito -gt 500KB }) 'começou a baixar'
    # Sem administrador?
    $pi = Get-CimInstance Win32_Process -Filter "ProcessId=$($Tor.Pid)"; Ok ($pi.Name -eq 'aria2c.exe') 'o aria2 está rodando'
    Manda @{ A = 'pausar'; Id = $e.Id }; Ok (Espera { $foto[0].Estado -eq 'pausado' }) 'pausou'; $f1 = $foto[0].Feito; "   pausado em $([int]($f1/1KB)) KB" | Out-Host
    Ok ($f1 -lt 6MB) 'pausou no meio'; Manda @{ A = 'continuar'; Id = $e.Id }; Ok (Espera { $foto[0].Estado -eq 'baixando' -and $foto[0].Feito -ge $f1 * 0.6 }) 'continuou de onde estava'
    Ok (Fecha) 'fechou o motor no meio do download'; Ok (-not (Get-Process aria2c -EA SilentlyContinue)) 'o aria2 fechou junto'
    $foto = @(); Motor 0
    Ok (Espera { $foto.Count -and $foto[0].Estado -eq 'fim' } 60) "retomou sozinho e terminou ($($foto[0].Estado) $($foto[0].Erro))"
    Ok ((Get-FileHash "$dl\Filme\filme.mkv").Hash -eq (Get-FileHash "$b\web\Filme\filme.mkv").Hash) 'o vídeo baixado é idêntico'
    Ok (-not (Test-Path "$dl\Filme\legenda.srt")) 'o arquivo desmarcado não ficou na pasta'
    Ok ("$(Get-Content "$dl\Filme\instalar codec.exe" -Stream Zone.Identifier -EA SilentlyContinue)" -match 'ZoneId=3') 'o programa ficou marcado como vindo da internet'
    Ok (-not (Test-Path "$dl\Filme.aria2")) 'sem arquivo de controle sobrando'
    Ok ((Get-Acl "$dl\Filme\filme.mkv").Owner -notlike '*Administra*') "dono do arquivo: $((Get-Acl "$dl\Filme\filme.mkv").Owner)"
    # mesma pasta, arquivo já pronto e um pedaço estragado: confere, aproveita e conserta
    $fs = [IO.File]::OpenWrite("$dl\Filme\filme.mkv"); $fs.Position = 1MB; $fs.Write((New-Object byte[] 5000), 0, 5000); $fs.Close()
    Manda @{ A = 'tirar'; Id = $e.Id }; [void](Espera { -not $foto.Count }); $ev.Clear()
    Manda @{ A = 'add'; Arq = "$b\filme.torrent"; Nome = 'x'; Pasta = $dl }; [void](Espera { @($ev | Where-Object { $_.K -eq 'TorEscolher' }).Count }); $e = @($ev | Where-Object { $_.K -eq 'TorEscolher' })[0].V
    Manda @{ A = 'comecar'; Id = $e.Id; Sel = '1,3'; Total = 6MB + 300KB }
    Ok ((Espera { $foto[0].Estado -eq 'fim' }) -and (Get-FileHash "$dl\Filme\filme.mkv").Hash -eq (Get-FileHash "$b\web\Filme\filme.mkv").Hash) "conferiu o que já existia e consertou o pedaço estragado ($($foto[0].Estado) $($foto[0].Erro))"
    Set-Content "$dl\Filme\meu.txt" 'meu'; Manda @{ A = 'tirar'; Id = $e.Id; Apagar = $true }; Ok (Espera { -not $foto.Count }) 'tirou da lista'
    Ok (-not (Test-Path "$dl\Filme\filme.mkv") -and (Test-Path "$dl\Filme\meu.txt")) 'apagou só os arquivos do torrent; o resto da pasta ficou'
    # pasta que só administrador grava: o aria2 (rebaixado) tem de ser barrado
    $neg = "$env:ProgramFiles\TorNegado"; New-Item -ItemType Directory -Force $neg | Out-Null; $ev.Clear()
    Manda @{ A = 'add'; Arq = "$b\filme.torrent"; Nome = 'x'; Pasta = $neg }; [void](Espera { @($ev | Where-Object { $_.K -eq 'TorEscolher' }).Count }); $e = @($ev | Where-Object { $_.K -eq 'TorEscolher' })[0].V
    Manda @{ A = 'comecar'; Id = $e.Id; Sel = '1'; Total = 6MB }; Ok (Espera { $foto[0].Estado -eq 'erro' }) "sem permissão de administrador: $($foto[0].Erro)"; Ok (-not @(Get-ChildItem $neg -Recurse -File).Count) 'nada gravado em Arquivos de Programas'; Remove-Item $neg -Recurse -Force
    Ok (Fecha) 'fechou'; if ($ps.Streams.Error.Count) { "   erros: $(@($ps.Streams.Error | Select-Object -Unique -First 5) -join ' | ')" | Out-Host }
} finally { $Tor.Ligado = $false; Get-Process aria2c -EA SilentlyContinue | Stop-Process -Force; Stop-Job $srv; Remove-Job $srv -Force; Remove-Item $b, "$env:LOCALAPPDATA\ROdin-teste" -Recurse -Force -EA SilentlyContinue }
if ($falhas) { throw "$falhas falha(s) no torrent" }
'Torrent: tudo certo.'

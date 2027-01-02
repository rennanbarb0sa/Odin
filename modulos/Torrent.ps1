# ROdin - Torrent (dentro de Downloads). Usa o aria2, que roda SEM administrador e fecha junto com o ROdin.
# A lista fica com o ROdin (torrents.json na pasta de dados, travada). O aria2 só recebe o que está baixando agora.

# >>> torrent-motor
$script:TorCodigo = @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
// Abre um programa com as permissões de um usuário comum, mesmo com o ROdin aberto como administrador
public static class RodinRebaixado {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct SI { public int cb; public string r, d, t; public int x, y, xs, ys, xc, yc, fa, fl; public short sw, r2; public IntPtr r3, i, o, e; }
    [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr p, t; public int pid, tid; }
    [StructLayout(LayoutKind.Sequential)] struct TML { public IntPtr Sid; public int Attr; }
    [DllImport("advapi32", SetLastError = true)] static extern bool SaferCreateLevel(int escopo, int nivel, int abrir, out IntPtr h, IntPtr r);
    [DllImport("advapi32", SetLastError = true)] static extern bool SaferComputeTokenFromLevel(IntPtr h, IntPtr tin, out IntPtr tout, int f, IntPtr r);
    [DllImport("advapi32")] static extern bool SaferCloseLevel(IntPtr h);
    [DllImport("advapi32", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool ConvertStringSidToSid(string s, out IntPtr sid);
    [DllImport("advapi32")] static extern int GetLengthSid(IntPtr sid);
    [DllImport("advapi32", SetLastError = true)] static extern bool SetTokenInformation(IntPtr t, int c, ref TML i, int n);
    [DllImport("advapi32", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool CreateProcessAsUser(IntPtr t, string app, StringBuilder cmd, IntPtr a, IntPtr b, bool inh, int f, IntPtr env, string dir, ref SI si, out PI pi);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32")] static extern IntPtr LocalFree(IntPtr h);
    public static int Abrir(string exe, string argumentos, string pasta) {
        IntPtr nivel, tok = IntPtr.Zero, sid = IntPtr.Zero;
        if (!SaferCreateLevel(2, 0x20000, 1, out nivel, IntPtr.Zero)) throw new Win32Exception();
        try {
            if (!SaferComputeTokenFromLevel(nivel, IntPtr.Zero, out tok, 0, IntPtr.Zero)) throw new Win32Exception();
            if (!ConvertStringSidToSid("S-1-16-8192", out sid)) throw new Win32Exception();
            TML m = new TML(); m.Sid = sid; m.Attr = 0x20;
            if (!SetTokenInformation(tok, 25, ref m, Marshal.SizeOf(typeof(TML)) + GetLengthSid(sid))) throw new Win32Exception();
            SI si = new SI(); si.cb = Marshal.SizeOf(typeof(SI)); PI pi;
            StringBuilder cmd = new StringBuilder("\"" + exe + "\" " + argumentos);
            if (!CreateProcessAsUser(tok, exe, cmd, IntPtr.Zero, IntPtr.Zero, false, 0x08000000, IntPtr.Zero, pasta, ref si, out pi)) throw new Win32Exception();
            CloseHandle(pi.p); CloseHandle(pi.t); return pi.pid;
        } finally { if (tok != IntPtr.Zero) CloseHandle(tok); if (sid != IntPtr.Zero) LocalFree(sid); SaferCloseLevel(nivel); }
    }
}
'@
$script:TorFuncoes = {
    $script:TorProg = '(?i)\.(exe|msi|bat|cmd|com|scr|pif|vbs|vbe|js|jse|wsf|ps1|psm1|hta|lnk|reg|jar|dll|cpl|msix|appx|apk|url)$'
    $script:TorVideo = '(?i)\.(mp4|mkv|avi|mov|webm|m4v|wmv|mpg|mpeg|ts|flv)$'
    function Get-TorEstado($S) {
        # traduz a resposta do aria2 para o estado mostrado na tela
        $t = [double]$S['totalLength']; $f = [double]$S['completedLength']
        switch ([string]$S['status']) {
            'complete' { 'fim' }
            'error'    { 'erro' }
            'removed'  { 'pausado' }
            'waiting'  { 'espera' }
            default { if ($S['verifiedLength'] -or "$($S['verifyIntegrityPending'])" -eq 'true') { 'conferindo' } elseif ($t -gt 0 -and $f -ge $t) { 'compartilhando' } else { 'baixando' } }
        }
    }
    function Get-TorErro([string]$Cod, [string]$Msg) {
        switch ($Cod) {
            '9'  { 'Sem espaço no disco.' }
            '15' { 'Não consegui abrir o arquivo na pasta de destino.' }
            '16' { 'Não consegui criar o arquivo na pasta de destino. Escolha outra pasta.' }
            '17' { 'Erro ao gravar no disco.' }
            '18' { 'Não consegui criar a pasta de destino. Escolha outra pasta.' }
            '12' { 'Este torrent já está na lista.' }
            { $_ -in '24', '25', '26' } { 'O arquivo .torrent está com defeito.' }
            default { "Parou com erro ($Cod). $Msg".Trim() }
        }
    }
    function Get-TorMagnet([string]$T) {
        # devolve o link magnético limpo e o código (40 letras/números), ou nada
        $m = [regex]::Match("$T", '(?i)magnet:\?[^\s"''<>]+'); if (-not $m.Success) { return $null }
        $h = [regex]::Match($m.Value, '(?i)xt=urn:btih:([0-9a-f]{40}|[a-z2-7]{32})(?=&|$)'); if (-not $h.Success) { return $null }
        $n = [regex]::Match($m.Value, '(?i)[?&]dn=([^&]+)')
        $nome = if ($n.Success) { [Uri]::UnescapeDataString($n.Groups[1].Value.Replace('+', ' ')) } else { 'Link magnético' }
        @{ Uri = $m.Value; Hash = $h.Groups[1].Value.ToLower(); Nome = $nome }
    }
    function Test-TorDentro([string]$Raiz, [string]$Arq) {
        # o arquivo está mesmo dentro da pasta e nenhum pedaço do caminho é um desvio (junção/link)?
        try {
            $r = [IO.Path]::GetFullPath($Raiz).TrimEnd('\') + '\'; $a = [IO.Path]::GetFullPath($Arq)
            if (-not $a.StartsWith($r, [StringComparison]::OrdinalIgnoreCase)) { return $false }
            $p = $a
            while ($p -and $p.Length -ge $r.Length - 1) { if (Test-Path -LiteralPath $p) { if ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false } }; $p = [IO.Path]::GetDirectoryName($p) }
            $true
        } catch { $false }
    }
}
# Roda num espaço próprio, em segundo plano. $Tor.Cmd = pedidos da tela; $ResQ = avisos para a tela
$script:TorMotor = {
    . ([scriptblock]::Create($Arg.Fun))
    [void][Reflection.Assembly]::LoadWithPartialName('System.Web.Extensions')
    $js = New-Object Web.Script.Serialization.JavaScriptSerializer; $js.MaxJsonLength = [int]::MaxValue
    $itens = New-Object Collections.ArrayList; $script:proc = 0; $script:porta = 0; $script:segredo = ''; $script:ocioso = Get-Date; $ultimo = ''
    function Avisa($k, $v) { $ResQ.Enqueue(@{ K = $k; V = $v }) }
    function Rpc([string]$m, [object[]]$p = @()) {
        $corpo = ConvertTo-Json -InputObject @{ jsonrpc = '2.0'; id = '1'; method = "aria2.$m"; params = [object[]](@("token:$script:segredo") + $p) } -Depth 6 -Compress
        $wc = New-Object Net.WebClient; $wc.Proxy = $null; $wc.Encoding = [Text.Encoding]::UTF8
        try { $r = $wc.UploadString("http://127.0.0.1:$script:porta/jsonrpc", $corpo) }
        catch {
            $we = $_.Exception; while ($we -and -not ($we -is [Net.WebException])) { $we = $we.InnerException }
            $txt = ''; if ($we -and $we.Response) { try { $txt = (New-Object IO.StreamReader($we.Response.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd(); $txt = $js.DeserializeObject($txt)['error']['message'] } catch {} }
            throw $(if ($txt) { $txt } else { $_.Exception.Message })
        } finally { $wc.Dispose() }
        $o = $js.DeserializeObject($r)['result']; , $o
    }
    function Vivo { if (-not $script:proc) { return $false }; $q = Get-Process -Id $script:proc -EA SilentlyContinue; [bool]($q -and $q.ProcessName -eq 'aria2c') }
    function Liga {
        if (Vivo) { return }
        foreach ($i in $itens) { $i.Gid = '' }
        New-Item -ItemType Directory -Force -Path $Arg.Meta | Out-Null
        $l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $l.Start(); $script:porta = $l.LocalEndpoint.Port; $l.Stop()
        $script:segredo = [guid]::NewGuid().ToString('N')
        $a = "--no-conf=true --enable-rpc=true --rpc-listen-all=false --rpc-listen-port=$script:porta --rpc-secret=$script:segredo --rpc-max-request-size=40M --stop-with-process=$PID" +
             " --rpc-save-upload-metadata=false --follow-torrent=false --file-allocation=none --auto-save-interval=20 --disk-cache=32M --max-concurrent-downloads=3 --max-download-result=200 --bt-max-peers=60" +
             " --bt-remove-unselected-file=true --enable-dht=true --enable-peer-exchange=true --dht-entry-point=router.bittorrent.com:6881 --dht-file-path=`"$(Join-Path $Arg.Meta 'dht.dat')`"" +
             " --max-overall-download-limit=$($Tor.Down)K --max-overall-upload-limit=$($Tor.Up)K --quiet=true --dir=`"$($Arg.Meta)`""
        $script:proc = [RodinRebaixado]::Abrir($Arg.Exe, $a, $Arg.Meta); $Tor.Pid = $script:proc
        for ($k = 0; $k -lt 40; $k++) { try { [void](Rpc 'getVersion'); return } catch { Start-Sleep -Milliseconds 250 } }
        throw 'o aria2 não respondeu'
    }
    function Desliga { if (Vivo) { try { [void](Rpc 'shutdown') } catch {}; for ($k = 0; $k -lt 20 -and (Vivo); $k++) { Start-Sleep -Milliseconds 250 }; if (Vivo) { Stop-Process -Id $script:proc -Force -EA SilentlyContinue } }; $script:proc = 0; $Tor.Pid = 0; foreach ($i in $itens) { $i.Gid = '' } }
    function Grava {
        $g = @($itens | ForEach-Object { $i = $_; $o = [ordered]@{}; foreach ($k in 'Id', 'Nome', 'Hash', 'Uri', 'Estado', 'Sel', 'Pasta', 'Total', 'Feito', 'Quando', 'Erro', 'Ini', 'Auto') { $o[$k] = $i[$k] }; $o.Arqs = @($i.Arqs); $o })
        try { [IO.File]::WriteAllText("$($Arg.Lista).novo", (ConvertTo-Json -InputObject @{ V = 1; L = $g } -Depth 6 -Compress), (New-Object Text.UTF8Encoding($false))); Move-Item -LiteralPath "$($Arg.Lista).novo" -Destination $Arg.Lista -Force } catch {}
    }
    function Arq-Torrent($i) { Join-Path $Arg.Guarda "$($i.Id).torrent" }
    function Solta($i) { if ($i.Gid) { try { [void](Rpc 'forceRemove' @($i.Gid)) } catch {}; for ($k = 0; $k -lt 20; $k++) { try { $s = Rpc 'tellStatus' @($i.Gid, @('status')); if ($s['status'] -ne 'active') { break } } catch { break }; Start-Sleep -Milliseconds 150 }; try { [void](Rpc 'removeDownloadResult' @($i.Gid)) } catch {}; $i.Gid = '' } }
    function Busca($i) { Liga; $i.Gid = Rpc 'addUri' @(@($i.Uri), @{ 'bt-metadata-only' = 'true'; 'bt-save-metadata' = 'true'; dir = $Arg.Meta }); $i.Estado = 'buscando' }
    function Le-Arquivos($i) {
        # põe pausado só para ler a lista de arquivos; nada é baixado nem criado no disco
        Liga
        $b = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Arq-Torrent $i)))
        $g = Rpc 'addTorrent' @($b, @(), @{ pause = 'true'; dir = $i.Pasta })
        try {
            $s = Rpc 'tellStatus' @($g, @('infoHash', 'bittorrent'))
            $i.Hash = [string]$s['infoHash']; try { $n = $s['bittorrent']['info']['name']; if ($n) { $i.Nome = [string]$n } } catch {}
            $r = $i.Pasta.TrimEnd('\').Replace('\', '/') + '/'
            $i.Arqs = @(foreach ($f in (Rpc 'getFiles' @($g))) { $p = [string]$f['path']; if ($p.StartsWith($r, [StringComparison]::OrdinalIgnoreCase)) { $p = $p.Substring($r.Length) }; @{ I = [int]$f['index']; N = $p.Replace('/', '\'); T = [double]$f['length'] } })
        } finally { try { [void](Rpc 'forceRemove' @($g)); Start-Sleep -Milliseconds 200; [void](Rpc 'removeDownloadResult' @($g)) } catch {} }
        $i.Estado = 'escolher'
    }
    function Comeca($i) {
        Liga
        $b = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Arq-Torrent $i)))
        $o = @{ dir = $i.Pasta; 'select-file' = $i.Sel }; if ($Tor.Parar) { $o['seed-time'] = '0' }
        # sem o arquivo de controle do aria2 (.aria2) ao lado, confere o que já existe na pasta e aproveita, em vez de gravar por cima
        if (-not $i.Ini -or -not (Test-Path -LiteralPath (Join-Path $i.Pasta "$($i.Nome).aria2"))) { $o['check-integrity'] = 'true' }
        $i.Gid = Rpc 'addTorrent' @($b, @(), $o); $i.Estado = 'baixando'; $i.Ini = $true; $i.Erro = ''
    }
    function Terminou($i) {
        $i.Estado = 'fim'; $i.Feito = $i.Total; $i.Vel = 0; $i.VelUp = 0; $i.Quando = (Get-Date).ToString('s')
        # marca os programas como "vindos da internet": o Windows confere (SmartScreen) antes de abrir
        $sel = @("$($i.Sel)" -split ',')
        foreach ($f in @($i.Arqs | Where-Object { $_.N -match $script:TorProg -and $sel -contains "$($_.I)" })) { $p = Join-Path $i.Pasta $f.N; if ((Test-Path -LiteralPath $p -PathType Leaf) -and (Test-TorDentro $i.Pasta $p)) { try { Set-Content -LiteralPath $p -Stream 'Zone.Identifier' -Value "[ZoneTransfer]`r`nZoneId=3" -EA Stop } catch {} } }
        Avisa 'TorFim' @{ Id = $i.Id; Nome = $i.Nome; Pasta = $i.Pasta }
    }
    try {
        New-Item -ItemType Directory -Force -Path $Arg.Guarda | Out-Null
        if (Test-Path -LiteralPath $Arg.Lista) {
            $d = $js.DeserializeObject([IO.File]::ReadAllText($Arg.Lista, [Text.Encoding]::UTF8))
            foreach ($x in @($d['L'])) { $i = @{ Gid = ''; Vel = 0; VelUp = 0; Pares = 0; Fontes = 0; Desde = (Get-Date) }; foreach ($k in $x.Keys) { $i[$k] = $x[$k] }
                $i.Arqs = @($i.Arqs | ForEach-Object { @{ I = [int]$_['I']; N = [string]$_['N']; T = [double]$_['T'] } }); [void]$itens.Add($i) }
        }
    } catch { Avisa 'TorMsg' "Não consegui ler a lista de torrents: $($_.Exception.Message)" }
    # retoma o que estava em andamento quando o ROdin foi fechado
    foreach ($i in $itens) { try { switch ($i.Estado) { { $_ -in 'baixando', 'espera', 'conferindo' } { Comeca $i } 'compartilhando' { Terminou $i } 'buscando' { Busca $i } } } catch { $i.Estado = 'erro'; $i.Erro = "$($_.Exception.Message)" } }
    $grava = $true; $nGrava = 0
    while ($Tor.Ligado -and $Sync.Run) {
        $c = $null
        while ($Tor.Cmd.TryDequeue([ref]$c)) {
            $grava = $true; $i = $null; if ($c.Id) { $i = @($itens | Where-Object { $_.Id -eq $c.Id })[0] }
            try {
                switch ($c.A) {
                    'add' {
                        if ($c.Hash -and @($itens | Where-Object { $_.Hash -eq $c.Hash }).Count) { Avisa 'TorMsg' 'Este torrent já está na lista.'; break }
                        $n = @{ Id = [guid]::NewGuid().ToString('N'); Nome = $c.Nome; Hash = "$($c.Hash)"; Uri = "$($c.Uri)"; Estado = 'buscando'; Sel = ''; Pasta = $c.Pasta; Total = 0.0; Feito = 0.0; Quando = (Get-Date).ToString('s'); Erro = ''; Ini = $false; Arqs = @(); Gid = ''; Vel = 0; VelUp = 0; Pares = 0; Fontes = 0; Desde = (Get-Date); Auto = [bool]$c.Auto }
                        if ($c.Arq) {
                            $fi = Get-Item -LiteralPath $c.Arq -Force; if ($fi.Length -gt 20MB) { throw 'este arquivo é grande demais para ser um .torrent' }
                            [IO.File]::WriteAllBytes((Arq-Torrent $n), [IO.File]::ReadAllBytes($c.Arq))
                            try { Le-Arquivos $n } catch { Remove-Item -LiteralPath (Arq-Torrent $n) -Force -EA SilentlyContinue; throw "não consegui ler este .torrent ($($_.Exception.Message))" }
                            if (@($itens | Where-Object { $_.Hash -eq $n.Hash }).Count) { Remove-Item -LiteralPath (Arq-Torrent $n) -Force -EA SilentlyContinue; Avisa 'TorMsg' 'Este torrent já está na lista.'; break }
                            [void]$itens.Insert(0, $n); Avisa 'TorEscolher' @{ Id = $n.Id; Nome = $n.Nome; Arqs = @($n.Arqs); Pasta = $n.Pasta; Auto = $n.Auto }
                        } else { [void]$itens.Insert(0, $n); Busca $n }
                    }
                    'pedir'     { if ($i) { if (-not @($i.Arqs).Count) { Le-Arquivos $i }; Avisa 'TorEscolher' @{ Id = $i.Id; Nome = $i.Nome; Arqs = @($i.Arqs); Pasta = $i.Pasta } } }
                    'comecar'   { if ($i) { $i.Sel = $c.Sel; $i.Total = [double]$c.Total; $i.Feito = 0.0; Comeca $i } }
                    'pausar'    { if ($i) { Solta $i; $i.Estado = 'pausado'; $i.Vel = 0; $i.VelUp = 0 } }
                    'continuar' { if ($i) { if ($i.Arqs.Count -and $i.Sel) { Comeca $i } elseif ($i.Arqs.Count) { $i.Estado = 'escolher' } else { $i.Desde = Get-Date; Busca $i } } }
                    'parar'     { if ($i) { Solta $i; Terminou $i } }
                    'limites'   { if (Vivo) { [void](Rpc 'changeGlobalOption' @(@{ 'max-overall-download-limit' = "$($Tor.Down)K"; 'max-overall-upload-limit' = "$($Tor.Up)K" })) }
                                  if ($Tor.Parar) { foreach ($x in @($itens | Where-Object { $_.Estado -eq 'compartilhando' })) { Solta $x; Terminou $x } } }
                    'tirar'     { if ($i) {
                                    if ($i.Estado -ne 'fim') { Solta $i }
                                    $raizes = @{}
                                    foreach ($f in @($i.Arqs)) { $p = Join-Path $i.Pasta $f.N
                                        foreach ($q in @($(if ($c.Apagar) { $p }), "$p.aria2")) { if ($q -and (Test-Path -LiteralPath $q -PathType Leaf) -and (Test-TorDentro $i.Pasta $q)) { Remove-Item -LiteralPath $q -Force -EA SilentlyContinue } }
                                        if ($f.N.Contains('\')) { $raizes[$f.N.Split('\')[0]] = 1 } }
                                    foreach ($r in $raizes.Keys) { $p = Join-Path $i.Pasta $r; $q = "$p.aria2"; if ((Test-Path -LiteralPath $q -PathType Leaf) -and (Test-TorDentro $i.Pasta $q)) { Remove-Item -LiteralPath $q -Force -EA SilentlyContinue }
                                        # só pastas que ficaram vazias saem; o que a pessoa tiver posto lá dentro fica
                                        if ($c.Apagar -and (Test-TorDentro $i.Pasta $p)) { foreach ($d in @(Get-ChildItem -LiteralPath $p -Directory -Recurse -Force -EA SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending | ForEach-Object { $_.FullName }) + $p) { if ((Test-Path -LiteralPath $d) -and -not @(Get-ChildItem -LiteralPath $d -Force).Count) { Remove-Item -LiteralPath $d -Force -EA SilentlyContinue } } } }
                                    Remove-Item -LiteralPath (Arq-Torrent $i) -Force -EA SilentlyContinue; $itens.Remove($i) } }
                }
            } catch { $m = "$($_.Exception.Message)"; if ($i) { $i.Estado = 'erro'; $i.Erro = $m; $i.Gid = '' }; Avisa 'TorMsg' ("Torrent: " + $m) }
        }
        $ativos = @($itens | Where-Object { $_.Gid })
        if ($ativos.Count -and -not (Vivo)) {
            # o aria2 caiu: volta sozinho, até 3 vezes
            $script:quedas = 1 + [int]$script:quedas
            foreach ($i in $ativos) { try { if ($script:quedas -gt 3) { throw 'o aria2 fechou sozinho várias vezes' }; $i.Gid = ''; if ($i.Estado -eq 'buscando') { Busca $i } else { Comeca $i } } catch { $i.Estado = 'erro'; $i.Erro = "$($_.Exception.Message)"; $i.Gid = '' } }
        }
        foreach ($i in @($itens | Where-Object { $_.Gid })) {
            try { $s = Rpc 'tellStatus' @($i.Gid, @('status', 'totalLength', 'completedLength', 'downloadSpeed', 'uploadSpeed', 'connections', 'numSeeders', 'errorCode', 'errorMessage', 'infoHash', 'verifiedLength', 'verifyIntegrityPending')) } catch { continue }
            $i.Pares = [int]$s['connections']; $i.Fontes = [int]$s['numSeeders']; $i.Vel = [double]$s['downloadSpeed']; $i.VelUp = [double]$s['uploadSpeed']
            $e = Get-TorEstado $s
            if ($e -eq 'erro') { $grava = $true; $i.Erro = Get-TorErro ([string]$s['errorCode']) ([string]$s['errorMessage']); Solta $i; $i.Estado = 'erro'; continue }
            if ($i.Estado -eq 'buscando') {
                if ($e -ne 'fim') { continue }
                $grava = $true; $tf = Join-Path $Arg.Meta "$($s['infoHash']).torrent"; Solta $i
                try {
                    if (-not (Test-Path -LiteralPath $tf)) { throw 'a lista de arquivos não chegou' }
                    if ((Get-Item -LiteralPath $tf -Force).Length -gt 20MB) { throw 'lista de arquivos grande demais' }
                    [IO.File]::WriteAllBytes((Arq-Torrent $i), [IO.File]::ReadAllBytes($tf)); Remove-Item -LiteralPath $tf -Force -EA SilentlyContinue
                    Le-Arquivos $i; Avisa 'TorEscolher' @{ Id = $i.Id; Nome = $i.Nome; Arqs = @($i.Arqs); Pasta = $i.Pasta; Auto = [bool]$i.Auto }
                } catch { $i.Estado = 'erro'; $i.Erro = "$($_.Exception.Message)" }
                continue
            }
            if ($e -eq 'conferindo') { $i.Conf = [double]$s['verifiedLength'] } else { $i.Feito = [double]$s['completedLength'] }
            if ([double]$s['totalLength'] -gt 0) { $i.Total = [double]$s['totalLength'] }
            if ($e -ne $i.Estado) { $grava = $true }
            if ($e -eq 'fim') { Solta $i; Terminou $i } else { $i.Estado = $e }
        }
        if ($grava -or $nGrava -ge 15) { Grava; $grava = $false; $nGrava = 0 } else { $nGrava++ }
        # sem nada para fazer por 30 s: fecha o aria2 (some da rede e libera memória)
        if (@($itens | Where-Object { $_.Gid }).Count) { $script:ocioso = Get-Date } elseif ((Vivo) -and ((Get-Date) - $script:ocioso).TotalSeconds -gt 30) { Desliga }
        $foto = @($itens | ForEach-Object { @{ Id = $_.Id; Nome = $_.Nome; Estado = $_.Estado; Total = $_.Total; Feito = $_.Feito; Conf = $_.Conf; Vel = $_.Vel; VelUp = $_.VelUp; Pares = $_.Pares; Fontes = $_.Fontes; Erro = $_.Erro; Pasta = $_.Pasta; Quando = $_.Quando; Sel = $_.Sel
            Espera = [int]((Get-Date) - $_.Desde).TotalSeconds; Arqs = $_.Arqs } })
        $ass = ($foto | ForEach-Object { "$($_.Id)$($_.Estado)$($_.Feito)$($_.Conf)$($_.Vel)$($_.VelUp)$($_.Pares)$($_.Erro)$([int]($_.Espera / 30))" }) -join '|'
        if ($ass -ne $ultimo) { $ultimo = $ass; Avisa 'TorEstado' $foto }
        for ($k = 0; $k -lt 10 -and $Tor.Cmd.IsEmpty -and $Tor.Ligado -and $Sync.Run; $k++) { Start-Sleep -Milliseconds 100 }
    }
    Grava; Desliga; $Tor.Fim = $true
}
# >>> torrent-motor-fim
. $script:TorFuncoes

function Get-TorPasta { Join-Path $script:CvCfg.PastaDl 'Torrents' }
function Start-TorMotor {
    if ($script:Tor -and $script:Tor.Ligado) { return $true }
    if (-not $script:CvT.aria2) { return $false }
    try { if (-not ('RodinRebaixado' -as [type])) { Add-TypeCache 'rebaixado' $script:TorCodigo } } catch { Log "Torrent: $($_.Exception.Message)"; return $false }
    $script:Tor = [hashtable]::Synchronized(@{ Ligado = $true; Fim = $false; Pid = 0; Cmd = (New-Object 'Collections.Concurrent.ConcurrentQueue[object]'); Down = [int]$script:CvCfg.TorDown; Up = [int]$script:CvCfg.TorUp; Parar = [bool]$script:CvCfg.TorParar })
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    foreach ($v in @(@('Tor', $script:Tor), @('Sync', $Sync), @('ResQ', $ResQ), @('Arg', @{ Fun = $script:TorFuncoes.ToString(); Exe = $script:CvT.aria2; Meta = (Join-Path $env:LOCALAPPDATA 'ROdin\torrent'); Lista = (Join-Path $DataDir 'torrents.json'); Guarda = (Join-Path $DataDir 'torrents') }))) { $rs.SessionStateProxy.SetVariable($v[0], $v[1]) }
    $ps = [powershell]::Create(); $ps.Runspace = $rs; [void]$ps.AddScript($script:TorMotor.ToString()); $script:TorPs = $ps; [void]$ps.BeginInvoke()
    $true
}
function Stop-TorMotor {
    # ao fechar o ROdin: guarda a lista e fecha o aria2 (se não der tempo, ele fecha sozinho ao ver que o ROdin saiu)
    if (-not $script:Tor) { return }; $script:Tor.Ligado = $false
    for ($k = 0; $k -lt 40 -and -not $script:Tor.Fim; $k++) { Start-Sleep -Milliseconds 100 }
}
function Send-Tor($c) { if (Start-TorMotor) { $script:Tor.Cmd.Enqueue($c) } }
function Add-Torrent([string]$Txt, [switch]$Auto) {
    # link magnético ou caminho de um .torrent. Auto: vários de uma vez, então começa sozinho (menos programas)
    if (-not (Need-CvMotor @('aria2'))) { return }
    if (-not $script:CvCfg.TorAviso) {
        if (-not (Confirm "Antes do primeiro torrent, saiba:`n`n• Quem estiver no mesmo torrent vê o endereço de internet (IP) da sua casa. É assim que o torrent funciona.`n`n• Baixar ou compartilhar filmes, séries, músicas e programas protegidos sem autorização é ilegal. Use para conteúdo livre ou que você tem direito de baixar.`n`n• Se o Windows perguntar sobre o firewall para o aria2, pode cancelar: o download continua funcionando, só pode achar menos gente." 'Baixar por torrent' 'Entendi')) { return }
        $script:CvCfg.TorAviso = $true; Save-CvCfg
    }
    $c = @{ A = 'add'; Pasta = (Get-TorPasta); Auto = [bool]$Auto }
    $m = Get-TorMagnet $Txt
    if ($m) { $c.Uri = $m.Uri; $c.Hash = $m.Hash; $c.Nome = $m.Nome; $tTorStatus.Text = 'Procurando quem compartilha para ler a lista de arquivos...' }
    elseif ($Txt -match '(?i)\.torrent$' -and (Test-Path -LiteralPath $Txt.Trim('"') -PathType Leaf)) { $c.Arq = $Txt.Trim('"'); $c.Nome = [IO.Path]::GetFileNameWithoutExtension($c.Arq); $tTorStatus.Text = 'Lendo o arquivo...' }
    else { $tTorStatus.Text = 'Cole um link que comece com magnet: ou escolha um arquivo .torrent.'; return }
    $tbTor.Text = ''; if (-not $Auto) { $script:TorPediu = $true }; Send-Tor $c
}
function Show-TorEscolha($v) {
    $lista = New-Object Collections.ArrayList
    $temVideo = [bool]@($v.Arqs | Where-Object { $_.N -match $script:TorVideo }).Count; $nProg = 0
    foreach ($f in @($v.Arqs)) {
        $n = [string]$f.N; $prog = $n -match $script:TorProg; if ($prog) { $nProg++ }
        # tira o nome da pasta principal, que já está no título
        $curto = if ($n.StartsWith("$($v.Nome)\", [StringComparison]::OrdinalIgnoreCase)) { $n.Substring($v.Nome.Length + 1) } else { $n }
        [void]$lista.Add([pscustomobject]@{ Sel = [bool](-not ($prog -and $temVideo)); I = [int]$f.I; Nome = $curto; Bytes = [double]$f.T; Tam = (Fmt $f.T); Cor = $(if ($prog) { '#F5B83D' } else { '#FFFFFF' }); Selo = $(if ($prog) { 'programa' } else { '' }) })
    }
    $j = New-JanelaRodin 720 'Escolha o que baixar' ([string]$v.Nome) $null
    $script:TorEsc = @{ J = $j; L = $lista; Id = $v.Id; Pasta = $v.Pasta }
    if ($nProg) {
        $av = New-Object Windows.Controls.Border; $av.Background = Brush '#1FF5B83D'; $av.BorderBrush = Brush '#66F5B83D'; $av.BorderThickness = 1; $av.CornerRadius = 10; $av.Padding = '12,8'; $av.Margin = '0,0,0,10'
        $at = New-Object Windows.Controls.TextBlock; $at.TextWrapping = 'Wrap'; $at.FontSize = 13
        $at.Text = if ($temVideo) { "Atenção: $(if ($nProg -gt 1) { "há $nProg programas" } else { 'há um programa' }) no meio dos vídeos. Vídeo não precisa de programa para abrir, e isso é um jeito comum de espalhar vírus. Deixei desmarcado." } else { "Este torrent tem $(if ($nProg -gt 1) { "$nProg programas" } else { 'um programa' }). Só abra se confiar em quem publicou." }
        $av.Child = $at; [void]$j.Corpo.Children.Add($av)
    }
    $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,8'
    $bt = New-Object Windows.Controls.StackPanel; $bt.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($bt, 'Right')
    $b1 = New-BotaoRodin 'Marcar todos' 'ghost'; $b2 = New-BotaoRodin 'Desmarcar' 'ghost'; [void]$bt.Children.Add($b1); [void]$bt.Children.Add($b2); [void]$dp.Children.Add($bt)
    $ti = New-Object Windows.Controls.TextBlock; $ti.VerticalAlignment = 'Center'; $ti.Foreground = Brush '#C8C8D0'; [void]$dp.Children.Add($ti); [void]$j.Corpo.Children.Add($dp)
    $lb = [Windows.Markup.XamlReader]::Parse(@'
<ListBox xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" MaxHeight="340" Background="#33000000" BorderThickness="0" Foreground="#FFFFFF" Padding="4" ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingStackPanel.IsVirtualizing="True" VirtualizingStackPanel.VirtualizationMode="Recycling">
  <ListBox.ItemContainerStyle><Style TargetType="ListBoxItem"><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Focusable" Value="False"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border Padding="8,5"><ContentPresenter/></Border></ControlTemplate></Setter.Value></Setter></Style></ListBox.ItemContainerStyle>
  <ListBox.ItemTemplate><DataTemplate><DockPanel>
    <CheckBox DockPanel.Dock="Left" IsChecked="{Binding Sel, Mode=TwoWay, UpdateSourceTrigger=PropertyChanged}" VerticalAlignment="Center" Margin="0,0,10,0"/>
    <TextBlock DockPanel.Dock="Right" Text="{Binding Tam}" Foreground="#9A9AA5" FontSize="12.5" VerticalAlignment="Center" Margin="12,0,0,0"/>
    <TextBlock DockPanel.Dock="Right" Text="{Binding Selo}" Foreground="#F5B83D" FontSize="12" VerticalAlignment="Center" Margin="12,0,0,0"/>
    <TextBlock Text="{Binding Nome}" Foreground="{Binding Cor}" TextTrimming="CharacterEllipsis" VerticalAlignment="Center" ToolTip="{Binding Nome}"/>
  </DockPanel></DataTemplate></ListBox.ItemTemplate>
</ListBox>
'@)
    $lb.ItemsSource = $lista; try { $ck = $win.TryFindResource([Windows.Controls.CheckBox]); if ($ck) { $lb.Resources.Add([Windows.Controls.CheckBox], $ck) } } catch {}
    [void]$j.Corpo.Children.Add($lb)
    $tp = New-Object Windows.Controls.TextBlock; $tp.Text = "Salvar em: $($v.Pasta)"; $tp.FontSize = 12.5; $tp.Foreground = Brush '#9A9AA5'; $tp.TextTrimming = 'CharacterEllipsis'; $tp.Margin = '0,10,0,0'; [void]$j.Corpo.Children.Add($tp)
    $rd = New-Object Windows.Controls.StackPanel; $rd.Orientation = 'Horizontal'; $rd.HorizontalAlignment = 'Right'
    $bn = New-BotaoRodin 'Tirar da lista' 'ghost'; $bk = New-BotaoRodin 'Baixar'; [void]$rd.Children.Add($bn); [void]$rd.Children.Add($bk); $j.Rodape.Child = $rd
    $script:TorEsc.Info = $ti; $script:TorEsc.Bt = $bk; $script:TorEsc.Lb = $lb
    $lb.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler]{ Update-TorEscolha })
    $b1.Add_Click({ foreach ($x in $script:TorEsc.L) { $x.Sel = $true }; $script:TorEsc.Lb.Items.Refresh(); Update-TorEscolha })
    $b2.Add_Click({ foreach ($x in $script:TorEsc.L) { $x.Sel = $false }; $script:TorEsc.Lb.Items.Refresh(); Update-TorEscolha })
    $bn.Add_Click({ Send-Tor @{ A = 'tirar'; Id = $script:TorEsc.Id }; $script:TorEsc.J.W.Close() })
    $bk.Add_Click({
        $m = @($script:TorEsc.L | Where-Object { $_.Sel }); if (-not $m.Count) { return }
        try { New-Item -ItemType Directory -Force -Path $script:TorEsc.Pasta -EA Stop | Out-Null } catch { Show-Aviso "Não consegui criar a pasta $($script:TorEsc.Pasta). Escolha outra em Downloads › Alterar."; return }
        Send-Tor @{ A = 'comecar'; Id = $script:TorEsc.Id; Sel = (@($m | ForEach-Object { $_.I }) -join ','); Total = ($m | Measure-Object Bytes -Sum).Sum }
        $script:TorEsc.J.W.Close()
    })
    Update-TorEscolha
    [void]$j.W.ShowDialog(); $script:TorEsc = $null
}
function Update-TorEscolha {
    $m = @($script:TorEsc.L | Where-Object { $_.Sel }); $t = [double]($m | Measure-Object Bytes -Sum).Sum
    $livre = try { (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($script:TorEsc.Pasta))).AvailableFreeSpace } catch { -1 }
    $cabe = $livre -lt 0 -or $t -lt $livre
    $script:TorEsc.Info.Text = "$($m.Count) de $($script:TorEsc.L.Count) marcado$(if ($m.Count -ne 1) { 's' }) · $(Fmt $t)" + $(if ($livre -ge 0) { " · $(Fmt $livre) livres no disco" }) + $(if (-not $cabe) { ' · não cabe' })
    $script:TorEsc.Info.Foreground = Brush $(if ($cabe) { '#C8C8D0' } else { '#FF8A8A' }); $script:TorEsc.Bt.IsEnabled = $m.Count -gt 0 -and $cabe
}
function Get-TorProntos($i) { $s = @("$($i.Sel)" -split ','); @($i.Arqs | Where-Object { $s -contains "$($_.I)" } | ForEach-Object { Join-Path $i.Pasta $_.N } | Where-Object { $_ -match $script:TorVideo -and (Test-Path -LiteralPath $_ -PathType Leaf) }) }
function Get-TorTexto($i) {
    $pc = if ($i.Total -gt 0) { [int][math]::Floor(100 * $i.Feito / $i.Total) } else { 0 }
    $gente = if ($i.Pares -eq 1) { '1 pessoa' } else { "$($i.Pares) pessoas" }
    switch ($i.Estado) {
        'buscando'       { if ($i.Espera -gt 90) { 'Ainda procurando. Se ninguém estiver compartilhando agora, a lista não chega: deixe aberto ou tente mais tarde.' } else { "Procurando a lista de arquivos · $gente" } }
        'escolher'       { "$(@($i.Arqs).Count) arquivo$(if (@($i.Arqs).Count -ne 1) { 's' }) · falta escolher o que baixar" }
        'espera'         { 'Na fila (3 por vez)' }
        'conferindo'     { "Conferindo o que já existe na pasta$(if ($i.Total -gt 0 -and $i.Conf) { " · $([int](100 * $i.Conf / $i.Total))%" })" }
        'baixando'       {
            $f = if ($i.Vel -gt 1024) { $s = ($i.Total - $i.Feito) / $i.Vel; if ($s -lt 60) { ' · falta menos de 1 min' } elseif ($s -lt 3600) { " · faltam $([int][math]::Ceiling($s / 60)) min" } elseif ($s -lt 172800) { " · faltam $([int][math]::Floor($s / 3600)) h $([int](($s % 3600) / 60)) min" } else { '' } } else { '' }
            if (-not $i.Pares) { "$pc% · $(Fmt $i.Feito) de $(Fmt $i.Total) · procurando quem compartilha" } else { "$pc% · $(Fmt $i.Feito) de $(Fmt $i.Total) · $(Fmt $i.Vel)/s · $gente$f" } }
        'pausado'        { "Pausado · $pc% · $(Fmt $i.Feito) de $(Fmt $i.Total)" }
        'compartilhando' { "Pronto · $(Fmt $i.Total) · compartilhando com $gente · enviando $(Fmt $i.VelUp)/s" }
        'fim'            { "Pronto · $(Fmt $i.Total) · $(try { ([datetime]$i.Quando).ToString('dd/MM HH:mm') } catch { '' })" }
        'erro'           { [string]$i.Erro }
    }
}
function Show-TorFila($foto) {
    $script:TorFoto = @($foto); $script:TorLinhas = if ($script:TorLinhas) { $script:TorLinhas } else { @{} }
    $ids = @($script:TorFoto | ForEach-Object { $_.Id })
    foreach ($k in @($script:TorLinhas.Keys)) { if ($ids -notcontains $k) { $spTorFila.Children.Remove($script:TorLinhas[$k].Row.Border); $script:TorLinhas.Remove($k) } }
    $pos = 0
    foreach ($i in $script:TorFoto) {
        $l = $script:TorLinhas[$i.Id]
        if (-not $l) { $l = @{ Row = (New-CvRow 'TOR' ([string]$i.Nome) ''); Est = '' }; $script:TorLinhas[$i.Id] = $l; $spTorFila.Children.Insert([math]::Min($pos, $spTorFila.Children.Count), $l.Row.Border) }
        $pos++; $r = $l.Row; $r.Title.Text = [string]$i.Nome; $r.Status.Text = Get-TorTexto $i; $r.Status.ToolTip = $r.Status.Text
        $r.Status.Foreground = Brush $(switch ($i.Estado) { 'erro' { '#FF8A8A' } 'fim' { '#6CCB5F' } 'compartilhando' { '#6CCB5F' } 'escolher' { '#F5B83D' } default { '#C5C5C5' } })
        $r.Bar.Visibility = if ($i.Estado -in 'buscando', 'baixando', 'conferindo', 'pausado', 'espera') { 'Visible' } else { 'Collapsed' }
        $r.Bar.IsIndeterminate = $i.Estado -eq 'buscando'
        if ($i.Total -gt 0) { $r.Bar.Value = 100 * $(if ($i.Estado -eq 'conferindo') { [double]$i.Conf } else { $i.Feito }) / $i.Total }
        if ($l.Est -ne $i.Estado) {
            $l.Est = $i.Estado; $r.Right.Children.Clear(); $bts = @()
            switch ($i.Estado) {
                { $_ -in 'baixando', 'espera', 'conferindo', 'buscando' } { $bts += New-CvBtn 'Pausar' 'Ghost' $i.Id { param($s) Send-Tor @{ A = 'pausar'; Id = $s.Tag } } }
                { $_ -in 'pausado' } { $bts += New-CvBtn 'Continuar' 'Ghost' $i.Id { param($s) if (Need-CvMotor @('aria2')) { Send-Tor @{ A = 'continuar'; Id = $s.Tag } } } }
                'erro' { $bts += New-CvBtn 'Tentar de novo' 'Ghost' $i.Id { param($s) if (Need-CvMotor @('aria2')) { Send-Tor @{ A = 'continuar'; Id = $s.Tag } } } }
                'escolher' { $bts += New-CvBtn 'Escolher arquivos' '' $i.Id { param($s) $script:TorPediu = $true; Send-Tor @{ A = 'pedir'; Id = $s.Tag } } }
                'compartilhando' { $bts += New-CvBtn 'Parar de compartilhar' 'Ghost' $i.Id { param($s) Send-Tor @{ A = 'parar'; Id = $s.Tag } } }
            }
            if ($i.Estado -in 'fim', 'compartilhando') {
                if (@(Get-TorProntos $i).Count) {
                    $b = New-CvBtn 'Converter' 'Ghost' $i.Id { param($s) $x = @($script:TorFoto | Where-Object { $_.Id -eq $s.Tag })[0]; if ($x) { $a = @(Get-TorProntos $x); Add-CvArquivos $a; Go-Page 'pConversor|conv' } }; $b.ToolTip = 'Leva os vídeos deste torrent para o Converter'; $bts += $b
                    $b = New-CvBtn 'Mandar para a TV' 'Ghost' $i.Id { param($s) $x = @($script:TorFoto | Where-Object { $_.Id -eq $s.Tag })[0]; if ($x) { Send-TvArquivos @(Get-TorProntos $x) } }; $b.ToolTip = 'Envia os vídeos para a TV conectada na aba TV'; $bts += $b
                }
                $bts += New-CvBtn 'Mostrar' 'Ghost' $i.Id { param($s) $x = @($script:TorFoto | Where-Object { $_.Id -eq $s.Tag })[0]; if ($x) { $sl = @("$($x.Sel)" -split ','); $p = Join-Path $x.Pasta (@($x.Arqs | Where-Object { $sl -contains "$($_.I)" })[0].N); Show-CvArquivo $(if (Test-Path -LiteralPath $p) { $p } else { $x.Pasta }) } }
            }
            $b = New-CvBtn ([string][char]0xE711) 'IconBtn' $i.Id { param($s) Remove-Torrent $s.Tag }; $b.ToolTip = 'Tirar da lista'; $bts += $b
            foreach ($b in $bts) { [void]$r.Right.Children.Add($b) }
        }
    }
    $n = @($script:TorFoto | Where-Object { $_.Estado -in 'buscando', 'baixando', 'conferindo', 'espera' }).Count
    $btnDlModoTor.Content = if ($n) { "Torrent ($n)" } else { 'Torrent' }
    $tTorVazio.Visibility = if ($script:TorFoto.Count) { 'Collapsed' } else { 'Visible' }
    $vel = 0.0; foreach ($x in $script:TorFoto) { $vel += [double]$x.Vel }; $rTorResumo.Text = if ($n) { "   $n em andamento · $(Fmt ([double]$vel))/s" } else { '' }
    if (-not @($script:TorFoto | Where-Object { $_.Estado -eq 'buscando' }).Count -and $tTorStatus.Text -like 'Procurando quem*') { $tTorStatus.Text = '' }
}
function Remove-Torrent([string]$Id) {
    $i = @($script:TorFoto | Where-Object { $_.Id -eq $Id })[0]; if (-not $i) { return }
    if ($i.Estado -in 'buscando', 'escolher' -or -not $i.Feito) { Send-Tor @{ A = 'tirar'; Id = $Id; Apagar = [bool]$i.Sel }; return }
    $j = New-JanelaRodin 520 'Tirar da lista' ([string]$i.Nome) $null; $script:TorTira = @{ J = $j; Id = $Id }
    $t = New-Object Windows.Controls.TextBlock; $t.TextWrapping = 'Wrap'; $t.Text = if ($i.Estado -in 'fim', 'compartilhando') { 'Os arquivos já estão prontos na pasta. O que faço com eles?' } else { 'O download não terminou. O que faço com o que já baixou?' }; [void]$j.Corpo.Children.Add($t)
    $rd = New-Object Windows.Controls.StackPanel; $rd.Orientation = 'Horizontal'; $rd.HorizontalAlignment = 'Right'
    $b0 = New-BotaoRodin 'Cancelar' 'ghost'; $b1 = New-BotaoRodin 'Apagar os arquivos' 'perigo'; $b2 = New-BotaoRodin 'Manter os arquivos'
    $b0.Add_Click({ $script:TorTira.J.W.Close() }); $b1.Add_Click({ Send-Tor @{ A = 'tirar'; Id = $script:TorTira.Id; Apagar = $true }; $script:TorTira.J.W.Close() }); $b2.Add_Click({ Send-Tor @{ A = 'tirar'; Id = $script:TorTira.Id }; $script:TorTira.J.W.Close() })
    foreach ($b in $b0, $b1, $b2) { [void]$rd.Children.Add($b) }; $j.Rodape.Child = $rd; [void]$j.W.ShowDialog()
}
function Open-TorAba {
    # ao entrar em Downloads: retoma sozinho o que ficou pela metade (só liga o aria2 se houver algo)
    if ($script:Tor -or -not (Test-Path -LiteralPath (Join-Path $DataDir 'torrents.json'))) { return }
    [void](Start-TorMotor)
}
function Init-Torrent {
    foreach ($p in @(@('TorDown', 0), @('TorUp', 100), @('TorParar', $true))) { if ($null -eq $script:CvCfg[$p[0]]) { $script:CvCfg[$p[0]] = $p[1] } }
    $script:TorVels = @(@('Sem limite', 0), @('500 KB/s', 500), @('1 MB/s', 1024), @('2 MB/s', 2048), @('5 MB/s', 5120), @('10 MB/s', 10240))
    $script:TorUps = @(@('20 KB/s', 20), @('50 KB/s', 50), @('100 KB/s', 100), @('500 KB/s', 500), @('1 MB/s', 1024), @('Sem limite', 0))
    foreach ($p in @(@($cbTorDown, $script:TorVels, 'TorDown'), @($cbTorUp, $script:TorUps, 'TorUp'))) { foreach ($o in $p[1]) { [void]$p[0].Items.Add($o[0]); if ($o[1] -eq [int]$script:CvCfg[$p[2]]) { $p[0].SelectedIndex = $p[0].Items.Count - 1 } } }
    $chkTorParar.IsChecked = [bool]$script:CvCfg.TorParar
    $script:TorMuda = { $script:CvCfg.TorDown = $script:TorVels[[math]::Max(0, $cbTorDown.SelectedIndex)][1]; $script:CvCfg.TorUp = $script:TorUps[[math]::Max(0, $cbTorUp.SelectedIndex)][1]; $script:CvCfg.TorParar = [bool]$chkTorParar.IsChecked; Save-CvCfg
        if ($script:Tor) { $script:Tor.Down = $script:CvCfg.TorDown; $script:Tor.Up = $script:CvCfg.TorUp; $script:Tor.Parar = $script:CvCfg.TorParar; $script:Tor.Cmd.Enqueue(@{ A = 'limites' }) } }
    $cbTorDown.Add_SelectionChanged($script:TorMuda); $cbTorUp.Add_SelectionChanged($script:TorMuda); $chkTorParar.Add_Click($script:TorMuda)
    $btnTorAdd.Add_Click({ Add-Torrent $tbTor.Text })
    $btnTorColar.Add_Click({ try { $t = ([Windows.Clipboard]::GetText()).Trim() } catch { $t = '' }; $tbTor.Text = $t; if (Get-TorMagnet $t) { Add-Torrent $t } else { $tTorStatus.Text = 'O que está copiado não é um link magnético (magnet:).' } })
    $btnTorArq.Add_Click({ $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Arquivo de torrent (*.torrent)|*.torrent'; $d.Title = 'Escolha o arquivo .torrent'; if ($d.ShowDialog($script:CvWin)) { Add-Torrent $d.FileName } })
    $btnTorPasta.Add_Click({ $p = Get-TorPasta; New-Item -ItemType Directory -Force -Path $p -EA SilentlyContinue | Out-Null; Show-CvArquivo $p })
    $tbTor.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { $e.Handled = $true; Add-Torrent $tbTor.Text } })
    $Handlers['TorEstado'] = { param($v) Show-TorFila $v }
    $Handlers['TorMsg'] = { param($v) $tTorStatus.Text = [string]$v; Log ([string]$v) }
    $Handlers['TorFim'] = { param($v) Log "Torrent pronto: $($v.Nome)"; Send-CvAviso 'Torrent pronto' ([string]$v.Nome) ([string]$v.Pasta) }
    $Handlers['TorEscolher'] = { param($v)
        $tTorStatus.Text = ''
        if ($v.Auto) {   # veio junto com outros do navegador: começa sozinho; se só tiver programas, espera a pessoa escolher
            $m = @(Get-NavSel $v.Arqs); if (-not $m.Count) { Log "Torrent $($v.Nome): só tem programas, então não comecei. Escolha os arquivos na aba Torrent."; return }
            try { New-Item -ItemType Directory -Force -Path $v.Pasta -EA Stop | Out-Null } catch { Log "Não consegui criar a pasta $($v.Pasta)."; return }
            Send-Tor @{ A = 'comecar'; Id = $v.Id; Sel = (@($m | ForEach-Object { $_.I }) -join ','); Total = ($m | ForEach-Object { [double]$_.T } | Measure-Object -Sum).Sum }; return
        }
        $script:TorEscV = $v
        # a janela só abre sozinha se a pessoa acabou de pedir e está na tela; senão fica o botão "Escolher arquivos" na linha
        if ($script:TorPediu -and $spCvDl.IsVisible -and -not $script:TorEsc) { $script:TorPediu = $false; [void]$script:CvWin.Dispatcher.BeginInvoke([Action]{ Show-TorEscolha $script:TorEscV }) }
    }
}

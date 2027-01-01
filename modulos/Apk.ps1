# ROdin - Instalar APK com resposta na tela: celular, TV e relógio, pelo botão ou arrastando o arquivo (1.2.48)
# Confere se o aparelho responde antes de instalar, guarda os arquivos se ele caiu e diz o motivo em português quando não instala.

$script:ApkCs = @'
using System; using System.IO; using System.IO.Compression; using System.Text; using System.Collections.Generic;
// le do proprio APK o nome do pacote e a versao (AndroidManifest.xml no formato binario do Android)
public static class RodinApk {
    public class Info { public string Pacote = "", Versao = "", Erro = ""; }
    static int U2(byte[] b, int p) { return b[p] | b[p + 1] << 8; }
    static int I4(byte[] b, int p) { return BitConverter.ToInt32(b, p); }
    static string Texto(byte[] b, int p, bool utf8) {
        if (utf8) { p += (b[p] & 0x80) != 0 ? 2 : 1; int n = b[p++]; if ((n & 0x80) != 0) n = (n & 0x7F) << 8 | b[p++]; return Encoding.UTF8.GetString(b, p, n); }
        int k = U2(b, p); p += 2; if ((k & 0x8000) != 0) { k = (k & 0x7FFF) << 16 | U2(b, p); p += 2; } return Encoding.Unicode.GetString(b, p, k * 2);
    }
    public static Info Ler(string arq) {
        Info r = new Info();
        try {
            using (ZipArchive z = new ZipArchive(new FileStream(arq, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete), ZipArchiveMode.Read)) {
                ZipArchiveEntry e = z.GetEntry("AndroidManifest.xml"); if (e == null) { r.Erro = "sem manifesto"; return r; }
                if (e.Length > 20000000) { r.Erro = "manifesto grande demais"; return r; }
                MemoryStream m = new MemoryStream(); using (Stream s = e.Open()) s.CopyTo(m); Manifesto(m.ToArray(), r);
            }
        } catch (Exception x) { r.Erro = x.Message; }
        return r;
    }
    static void Manifesto(byte[] b, Info r) {
        List<string> t = new List<string>(); List<int> ids = new List<int>(); int p = U2(b, 2);
        while (p + 8 <= b.Length) {
            int tipo = U2(b, p), cab = U2(b, p + 2), tam = I4(b, p + 4); if (tam < 8) break;
            if (tipo == 1) { int n = I4(b, p + 8), ini = p + I4(b, p + 20); bool u = (I4(b, p + 16) & 0x100) != 0; for (int i = 0; i < n; i++) { try { t.Add(Texto(b, ini + I4(b, p + cab + 4 * i), u)); } catch { t.Add(""); } } }
            else if (tipo == 0x180) { for (int i = p + cab; i + 4 <= p + tam; i += 4) ids.Add(I4(b, i)); }
            else if (tipo == 0x102) {
                int x = p + cab, a = x + U2(b, x + 8), passo = U2(b, x + 10), q = U2(b, x + 12);
                for (int i = 0; i < q; i++, a += passo) {
                    int nome = I4(b, a + 4), cru = I4(b, a + 8), dado = I4(b, a + 16), id = nome >= 0 && nome < ids.Count ? ids[nome] : 0; int vt = b[a + 15];
                    string v = cru >= 0 && cru < t.Count ? t[cru] : vt == 3 && dado >= 0 && dado < t.Count ? t[dado] : ""; string k = nome >= 0 && nome < t.Count ? t[nome] : "";
                    if (id == 0x0101021c || (id == 0 && k == "versionName")) r.Versao = v; else if (id == 0 && k == "package") r.Pacote = v;
                }
                return;   // so interessa o primeiro elemento, o manifest
            }
            p += tam;
        }
    }
}
'@

# >>> apk
function Get-ApkOnde([string]$K, [string]$Prep = 'no') { $d = $K -eq 'Tv'; switch ($Prep) { 'no' { if ($d) { 'na TV' } elseif ($K -eq 'Rel') { 'no relógio' } else { 'no celular' } } 'do' { if ($d) { 'da TV' } elseif ($K -eq 'Rel') { 'do relógio' } else { 'do celular' } } default { if ($d) { 'a TV' } elseif ($K -eq 'Rel') { 'o relógio' } else { 'o celular' } } } }
function Test-ApkCaiu([string]$O) { $O -match "(?i)device .{0,80}not found|device offline|no devices/emulators|device unauthorized|error: closed|connection reset|failed to get feature set|device still " }
# motivo em português do que o Android respondeu. Ac = botão que resolve: 'remover' (outra assinatura) ou 'espaco'
function Get-ApkErro([string]$O, [string]$K) {
    $n = Get-ApkOnde $K; $d = Get-ApkOnde $K 'do'; $O = $O -replace '(?i)failed to install .*?\.apk:', ''; $c = [regex]::Match($O, 'INSTALL_[A-Z_]+').Value; $r = @{ Tx = ''; Ac = '' }
    switch -regex ("$c $O") {
        'UPDATE_INCOMPATIBLE|signatures do not match|SHARED_USER_INCOMPATIBLE' { $r.Tx = "Já existe esse app $n, feito com outra assinatura. Para instalar este, é preciso remover o atual, e os dados dele são apagados."; $r.Ac = 'remover'; break }
        'VERSION_DOWNGRADE' { $r.Tx = "$($q = Get-ApkOnde $K 'o'; $q.Substring(0, 1).ToUpper() + $q.Substring(1)) já tem uma versão mais nova desse app."; break }
        'INSUFFICIENT_STORAGE|not enough space|No space left' { $r.Tx = "Falta espaço $n."; $r.Ac = 'espaco'; break }
        'OLDER_SDK' { $r.Tx = "Pede um Android mais novo que o $d."; break }
        'DEPRECATED_SDK|NEWER_SDK' { $r.Tx = "Foi feito para um Android antigo demais. O Android $d não aceita mais."; break }
        'NO_MATCHING_ABIS|CPU_ABI' { $r.Tx = "Não é feito para o processador $d."; break }
        'MISSING_FEATURE|MISSING_SHARED_LIBRARY' { $r.Tx = "Esse app usa algo que não existe $n."; break }
        'MISSING_SPLIT' { $r.Tx = 'Esse app vem dividido em vários arquivos, e este é só uma parte.'; break }
        'NO_CERTIFICATES|not signed|INCONSISTENT_CERTIFICATES' { $r.Tx = 'O arquivo não tem uma assinatura válida, e o Android não aceita.'; break }
        'VERIFICATION' { $r.Tx = "O Play Protect $d bloqueou esse app."; break }
        'USER_RESTRICTED|ABORTED|CANCELED' { $r.Tx = "A instalação foi recusada $n. Olhe se apareceu um pedido na tela e aceite."; break }
        'DISALLOWED|POLICY|BLOCKED|restricted' { $r.Tx = "A segurança $d não deixou instalar por aqui."; break }
        'TEST_ONLY' { $r.Tx = 'É uma versão só para teste de quem criou o app.'; break }
        'INVALID_APK|PARSE_FAILED|INVALID_URI|failed to parse|zip' { $r.Tx = 'O arquivo está incompleto ou estragado. Baixe de novo.'; break }
        'failed to stat|No such file|cannot find' { $r.Tx = 'O arquivo não está mais no PC. Escolha de novo.'; break }
        default { $x = ($O -replace '(?i)performing (streamed|incremental|push) install', '' -replace '\s+', ' ').Trim(); if ($x.Length -gt 160) { $x = $x.Substring(0, 160) + '...' }; $r.Tx = "O Android não explicou o motivo$(if ($c) { " ($c)" } elseif ($x) { ": $x" })." }
    }; $r
}
function Get-ApkVersao([string]$T) { $m = [regex]::Match($T, '(?m)versionName=(\S[^\r\n]*)'); if ($m.Success) { $m.Groups[1].Value.Trim() } else { '' } }
function Get-ApkPronto([string]$De, [string]$Para) { if (-not $De) { @{ E = 'instalado'; Tx = $(if ($Para) { "versão $Para" } else { '' }) } } elseif ($Para -and $De -ne $Para) { @{ E = 'atualizado'; Tx = "atualizado da versão $De para a $Para" } } else { @{ E = 'reinstalado'; Tx = "já estava na versão $De, instalado de novo" } } }
# >>> apk-fim
$script:ApkFun = [regex]::Match([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Apk.ps1')), '(?s)# >>> apk\r?\n(.*?)# >>> apk-fim').Groups[1].Value
$script:Apk = @{ Fase = ''; K = ''; It = @(); Nome = ''; Sn = ''; Msg = ''; Espera = $false; Tentou = $false; Ini = (Get-Date); N = 0 }

# instala um por um. Se o aparelho cair no meio, para e devolve o que faltou
$jobApk = {
    . ([scriptblock]::Create($Arg.Fun)); $env = { param($i, $h) $h.I = $i; $h.N = $Arg.N; Send 'ApkIt' $h }
    $st = "$(A get-state)".Trim(); if ($st -notmatch '(?m)^device\s*$') { Send 'ApkFim' @{ N = $Arg.N; Caiu = $true; Motivo = $(if ($st -match 'unauthorized') { 'permissao' } else { '' }) }; return }
    foreach ($x in $Arg.It) {
        & $env $x.I @{ St = 'indo' }; if (-not (Test-Path -LiteralPath $x.F)) { $e = Get-ApkErro 'failed to stat' $Arg.K; & $env $x.I @{ St = 'erro'; Tx = $e.Tx; Ac = '' }; continue }
        $f = [RodinApk]::Ler($x.F); $de = ''; if ($f.Pacote -match '^[\w.]+$') { $de = Get-ApkVersao (A shell "dumpsys package $($f.Pacote) | grep versionName") }
        if ($x.Rem) { $o = "$(A shell "pm uninstall $($x.Pkg)")"; if ($o -notmatch '(?i)\bsuccess\b') { if (Test-ApkCaiu $o) { Send 'ApkFim' @{ N = $Arg.N; Caiu = $true }; return }; & $env $x.I @{ St = 'erro'; Pkg = $x.Pkg; Tx = "Não deu para remover o app atual $(Get-ApkOnde $Arg.K 'do'). Nada mudou."; Ac = '' }; continue }; $de = '' }
        $o = "$(A install -r --user 0 $x.F)"
        if ($o -match '(?i)\bsuccess\b') { $v = if ($f.Pacote) { Get-ApkVersao (A shell "dumpsys package $($f.Pacote) | grep versionName") } else { '' }; if (-not $v) { $v = $f.Versao }; $p = Get-ApkPronto $de $v; & $env $x.I @{ St = 'ok'; E = $p.E; Tx = $p.Tx; Pkg = $f.Pacote }; Log "  $(Split-Path $x.F -Leaf): $($p.E)." }
        elseif (Test-ApkCaiu $o) { Log "  $(Split-Path $x.F -Leaf): o aparelho desconectou no meio."; Send 'ApkFim' @{ N = $Arg.N; Caiu = $true }; return }
        else { $e = Get-ApkErro $o $Arg.K; $pk = if ($f.Pacote) { $f.Pacote } else { [regex]::Match($o, '(?i)package ([\w.]+\.[\w.]+)').Groups[1].Value }; if ($x.Rem) { $e.Tx += ' O app anterior já foi removido.' }; if ($e.Ac -eq 'remover' -and ($pk -notmatch '^[\w.]+$' -or $x.Rem)) { $e.Ac = '' }; & $env $x.I @{ St = 'erro'; Tx = $e.Tx; Ac = $e.Ac; Pkg = $pk }; Log "  $(Split-Path $x.F -Leaf): não instalou. $($e.Tx)" }
    }
    Send 'ApkFim' @{ N = $Arg.N }
}
function Get-ApkAparelho([string]$K) {   # nome e identidade do aparelho em uso, ou do último salvo
    $r = @{ Nome = ''; Sn = '' }; $s = Get-Ser $K
    switch ($K) {
        'And' { $d = @($script:MobDevs | Where-Object { $_ -and $s -and $_.Serial -eq $s })[0]; $c = @((Get-CelSalvos) | ForEach-Object { $_ } | Where-Object { $_ -and (-not $s -or ($d -and "$($_.Id)" -eq "$($d.Sn)") -or ($_.Ip -and "$s".StartsWith("$($_.Ip):"))) })[0]; if ($d) { $r.Nome = "$($d.Nome)"; $r.Sn = "$($d.Sn)" }; if ($c) { $r.Nome = $(if ($c.Apelido) { "$($c.Apelido)" } else { "$($c.Nome)" }); if ($s) { $r.Sn = "$($c.Id)" } } }
        'Tv' { $ip = "$(if ($s) { $s } else { $script:Cfg.TvIp })" -replace ':5555$', ''; $c = @(@($script:Cfg.TvsUsadas) | Where-Object { $_ -and "$($_.Ip)" -eq $ip })[0]; if ($c) { $r.Nome = $(if ($c.Apelido) { "$($c.Apelido)" } else { "$($c.Nome)" }) } }
        'Rel' { $c = @((Get-RelSalvos) | ForEach-Object { $_ })[0]; if ($script:Rel.Dev) { $r.Nome = "$($script:Rel.Dev.Nome)" }; if ($c) { $r.Nome = $(if ($c.Apelido) { "$($c.Apelido)" } else { "$($c.Nome)" }) } }
    }; $r
}
function Install-Apk($k, $files) {
    $l = @($files | Where-Object { $_ -like '*.apk' }); if (-not $l.Count) { Log 'Nenhum arquivo .apk.'; return }; $a = $script:Apk
    if ($a.Fase -in 'indo', 'conectando') { Show-Aviso 'Já tem uma instalação em andamento. Espere ela terminar e tente de novo.' 'Instalar APK'; return }
    $p = Get-ApkAparelho $k; $i = 0; $a.K = $k; $a.Nome = $p.Nome; $a.Sn = $p.Sn; $a.Msg = ''; $a.Tentou = $false; $a.Espera = $false
    $a.It = @(foreach ($f in $l) { @{ I = $i++; F = "$f"; Nome = [IO.Path]::GetFileName($f); Tam = $(try { (Get-Item -LiteralPath $f -EA Stop).Length } catch { 0 }); St = 'fila'; Tx = ''; Ac = ''; Pkg = ''; E = ''; Rem = $false } })
    if (-not $Sync.Adb) { $a.Fase = 'fora'; $a.Msg = 'Falta baixar o ADB, o programa que conversa com o Android. O botão fica em Celular › Visão geral.'; Show-Apk $true; return }
    if (-not (Get-Ser $k)) { Set-ApkFora ''; return }; Start-ApkInst
}
function Start-ApkInst {
    $a = $script:Apk; if (-not ('RodinApk' -as [type])) { Add-TypeCache 'Apk' $script:ApkCs -Referencias 'System.IO.Compression', 'System.IO.Compression.FileSystem' }
    $a.Fase = 'indo'; $a.Espera = $false; $a.Msg = ''; $a.Ini = Get-Date; $a.N++; $p = @($a.It | Where-Object { $_.St -in 'fila', 'espera' }); foreach ($x in $p) { $x.St = 'fila' }; Show-Apk $true; $script:ApkTimer.Start()
    Start-Task 'Instalar APK' $jobApk @{ N = $a.N; K = $a.K; Fun = $script:ApkFun; It = @($p | ForEach-Object { @{ I = $_.I; F = $_.F; Rem = $_.Rem; Pkg = $_.Pkg } }) } (Get-Ser $a.K)
}
function Set-ApkFora([string]$Msg) { $a = $script:Apk; $a.Fase = 'fora'; $a.Espera = $false; $script:ApkTimer.Stop(); foreach ($x in $a.It) { if ($x.St -in 'fila', 'indo') { $x.St = 'espera' } }; $a.Msg = $(if ($Msg) { $Msg } elseif ($a.K -eq 'Tv') { 'Ligue a TV e confira se a Depuração USB ou pela rede está ligada nela.' } elseif ($a.K -eq 'Rel') { 'Ligue a Depuração por Wi-Fi no relógio e acorde a tela.' } else { 'No celular, ligue a Depuração por Wi-Fi ou conecte o cabo.' }); Show-Apk $true }
$Handlers['ApkIt'] = { param($v) $a = $script:Apk; if ($v.N -ne $a.N) { return }; $x = @($a.It | Where-Object { $_.I -eq $v.I })[0]; if (-not $x) { return }; foreach ($k in 'St', 'Tx', 'Ac', 'Pkg', 'E') { if ($v.ContainsKey($k)) { $x[$k] = $v[$k] } }; Show-Apk }
$Handlers['ApkFim'] = { param($v) $a = $script:Apk; if ($v.N -ne $a.N) { return }; $script:ApkTimer.Stop()
    if ($v.Caiu) { Set-ApkFora $(if ($v.Motivo -eq 'permissao') { "Falta permitir este PC. Olhe a tela $(Get-ApkOnde $a.K 'do'), toque em Permitir e tente de novo." }) } else { $a.Fase = 'fim'; Show-Apk; if (@($a.It | Where-Object { $_.St -eq 'ok' }).Count) { if ($a.K -eq 'Tv') { Load-Pkgs 'Tv' } elseif ($a.K -eq 'Rel') { Start-RelLer } } }
    if (-not $win.IsActive) { $o = @($a.It | Where-Object { $_.St -eq 'ok' }).Count; Notify $(if ($v.Caiu) { "$(if ($a.Nome) { $a.Nome } else { 'O aparelho' }) desconectou" } elseif ($o -eq $a.It.Count) { 'Tudo instalado' } else { "$($a.It.Count - $o) app(s) não instalado(s)" }) 'Abra o ROdin para ver.' } }
# reconectar: usa o mesmo caminho dos botões de cada página e, quando o aparelho responde, continua a instalação
function Start-ApkReconectar {
    $a = $script:Apk; if (-not $Sync.Adb) { return }; $a.Fase = 'conectando'; $a.Espera = $true; $a.Tentou = $false; $a.Msg = ''; $a.Ini = Get-Date; Show-Apk; $script:ApkTimer.Start()
    switch ($a.K) {
        'And' { Start-Task 'Procurar celulares' $jobDevs }
        'Tv' { if (-not $txtTvIp.Text.Trim() -and $script:Cfg.TvIp) { $txtTvIp.Text = "$($script:Cfg.TvIp)" -replace ':5555$', '' }; if ($txtTvIp.Text.Trim()) { Invoke-Clique $btnTvConnect } else { Set-ApkFora 'Nenhuma TV salva. Conecte a TV em Controle e clique de novo.' } }
        'Rel' { $c = @((Get-RelSalvos) | ForEach-Object { $_ })[0]; if ($c) { $script:Rel.Ocup = ''; Start-RelSalvo $c } else { Set-ApkFora 'Nenhum relógio salvo. Conecte o relógio nos passos abaixo e clique de novo.' } }
    }
}
# chamado pelas respostas de conexão. $Ok = conectou; $Msg = motivo quando não
function Resume-Apk([string]$K, [bool]$Ok, [string]$Msg = '') {
    $a = $script:Apk; if (-not $a.Espera -or $a.K -ne $K) { return }; if ($Ok -and (Get-Ser $K)) { Start-ApkInst; return }; Set-ApkFora $Msg
}
function Resume-ApkCel {   # depois de procurar celulares: usa o que apareceu; se não apareceu, tenta o salvo
    $a = $script:Apk; if (-not $a.Espera -or $a.K -ne 'And' -or $script:CelOcupado) { return }
    $d = @($script:MobDevs | Where-Object { $_ -and $_.Ok -and (-not $a.Sn -or "$($_.Sn)" -eq $a.Sn) })[0]; if ($d) { $Sync.Serial = $d.Serial; Show-MobDevs $script:MobDevs ([int]$script:MobTvs); Start-ApkInst; return }
    if (@($script:MobDevs | Where-Object { $_ -and $_.Estado -eq 'unauthorized' }).Count) { Set-ApkFora 'Falta permitir este PC. Olhe a tela do celular, toque em Permitir e tente de novo.'; return }
    $c = @((Get-CelSalvos) | ForEach-Object { $_ } | Where-Object { $_ -and (-not $a.Sn -or "$($_.Id)" -eq $a.Sn) })[0]; if ($a.Tentou -or -not $c) { Set-ApkFora ''; return }; $a.Tentou = $true; Start-CelSalvo $c
}
$script:ApkTimer = New-Object Windows.Threading.DispatcherTimer; $script:ApkTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:ApkTimer.Add_Tick({ $a = $script:Apk; if ($a.Fase -notin 'indo', 'conectando') { $script:ApkTimer.Stop(); return }; if ($a.Fase -eq 'conectando' -and ((Get-Date) - $a.Ini).TotalSeconds -gt 60) { Set-ApkFora ''; return }; if ($script:ApkSub) { $script:ApkSub.Text = Get-ApkSub } })
function Get-ApkSub { $a = $script:Apk; $s = [int][math]::Floor(((Get-Date) - $a.Ini).TotalSeconds); $t = if ($s -ge 60) { "$([int][math]::Floor($s / 60)) min $($s % 60) s" } else { "$s s" }
    if ($a.Fase -eq 'conectando') { "há $t" } else { $n = @($a.It | Where-Object { $_.St -in 'ok', 'erro' }).Count + 1; "$([math]::Min($n, $a.It.Count)) de $($a.It.Count) · há $t · não desconecte $(Get-ApkOnde $a.K 'o')" } }
function Close-Apk { $a = $script:Apk; $a.Fase = ''; $a.It = @(); $a.Espera = $false; Show-Apk }
function Invoke-ApkAbrir($X) { Start-Task "Abrir $($X.Nome)" { $r = ''; foreach ($c in $(if ($Arg.K -eq 'Tv') { 'LEANBACK_LAUNCHER', 'LAUNCHER' } else { , 'LAUNCHER' })) { $r = "$(A shell "monkey -p $($Arg.P) -c android.intent.category.$c 1")"; if ($r -match 'Events injected: 1') { break } }
        Send 'ApkIt' @{ N = $Arg.N; I = $Arg.I; Tx = $(if ($r -match 'Events injected: 1') { "aberto $($Arg.O)" } elseif ($r -match 'No activities found') { 'esse app não tem uma tela para abrir' } else { "não abriu. Confira se $($Arg.Q) ainda está conectado" }) } } @{ K = $script:Apk.K; P = $X.Pkg; N = $script:Apk.N; I = $X.I; O = (Get-ApkOnde $script:Apk.K); Q = (Get-ApkOnde $script:Apk.K 'o') } (Get-Ser $script:Apk.K) }
function Invoke-ApkTroca($X) { if ($script:Apk.Fase -ne 'fim') { return }; if (-not (Confirm "Remover o app atual $(Get-ApkOnde $script:Apk.K 'do') e instalar o $($X.Nome)? Os dados desse app (contas, conversas, progresso) são apagados e não voltam." 'Remover e instalar' 'Remover e instalar')) { return }; $X.Rem = $true; $X.St = 'fila'; $X.Tx = ''; $X.Ac = ''; Start-ApkInst }
function Show-Apk([bool]$Rolar = $false) {
    $a = $script:Apk; $script:ApkSub = $null; foreach ($s in $spApkMob, $spApkRel, $spApkTv) { $s.Children.Clear() }; if (-not $a.Fase) { return }; $p = switch ($a.K) { 'Tv' { $spApkTv } 'Rel' { $spApkRel } default { $spApkMob } }
    $ok = @($a.It | Where-Object { $_.St -eq 'ok' }).Count; $er = @($a.It | Where-Object { $_.St -eq 'erro' }).Count; $nm = if ($a.Nome) { $a.Nome } else { (Get-ApkOnde $a.K 'o') -replace '^(a|o) ', '' }; $art = if ($a.K -eq 'Tv') { 'na' } else { 'no' }; $qt = { param($n) "$n app$(if ($n -ne 1) { 's' })" }
    $tit = ''; $sub = ''; $cor = '#4DA6FF'; $gl = 0xE896
    switch ($a.Fase) {
        'indo' { $tit = "Instalando $art $nm"; $sub = Get-ApkSub }
        'conectando' { $tit = "Reconectando $(if ($a.K -eq 'Tv') { 'a' } else { 'o' }) $nm"; $sub = Get-ApkSub; $gl = 0xE895 }
        'fora' { $tit = "$(if ($a.K -eq 'Tv') { 'A' } else { 'O' }) $nm não está conectad$(if ($a.K -eq 'Tv') { 'a' } else { 'o' })"; $sub = $(if ($ok) { "$(& $qt $ok) já $(if ($ok -eq 1) { 'foi instalado' } else { 'foram instalados' }). O resto continua escolhido." } else { "Nada foi instalado. $(if ($a.It.Count -eq 1) { 'O arquivo continua escolhido' } else { 'Os arquivos continuam escolhidos' })." }); $cor = '#F5B83D'; $gl = 0xE7BA }
        default { if ($er) { $tit = "$(& $qt $er) não $(if ($er -eq 1) { 'foi instalado' } else { 'foram instalados' })"; $sub = $(if ($ok) { "$(& $qt $ok) $(if ($ok -eq 1) { 'instalado' } else { 'instalados' }) $art $nm." } else { 'Veja o motivo abaixo.' }); $cor = '#F5B83D'; $gl = 0xE7BA } else { $tit = 'Tudo instalado'; $sub = "$(& $qt $ok) $art $nm"; $cor = '#3DDC84'; $gl = 0xE73E } }
    }
    $c = New-CjCartao; if ($cor -ne '#4DA6FF') { $c.B.BorderBrush = Brush $cor }; $e = New-Object Windows.Controls.DockPanel; $i = New-CjT ([string][char]$gl) 20 $cor; $i.FontFamily = $win.FindResource('Icons'); $i.VerticalAlignment = 'Center'; $i.Margin = '2,0,16,0'; [Windows.Controls.DockPanel]::SetDock($i, 'Left'); [void]$e.Children.Add($i)
    $s = New-Object Windows.Controls.StackPanel; [void]$s.Children.Add((New-CjT $tit 16 '#FFFFFF' 'SemiBold')); $t = New-CjT $sub 13 '#9A9AA5'; if ($a.Fase -in 'indo', 'conectando') { $script:ApkSub = $t }; [void]$s.Children.Add($t); [void]$e.Children.Add($s); $fe = if ($a.Fase -in 'fim', 'fora') { $b = New-CjBtn 'Fechar' 'Ghost' $null { Close-Apk }; $b.VerticalAlignment = 'Center'; $b } else { New-Object Windows.Controls.StackPanel }
    $h = New-CjLado $e $fe; $h.Margin = '0,0,0,10'; [void]$c.S.Children.Add($h); $lin = { param($e, $d) $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,9,0,9'; $z.Child = New-CjLado $e $d; $z }; $sc = New-Object Windows.Controls.ScrollViewer; $sc.VerticalScrollBarVisibility = 'Auto'; $sc.MaxHeight = 330; $li = New-Object Windows.Controls.StackPanel; $sc.Content = $li
    foreach ($x in $a.It) {
        $s = New-Object Windows.Controls.StackPanel; $s.VerticalAlignment = 'Center'; $n = $x.Nome; if ($x.St -eq 'ok' -and $x.Pkg -and $script:AppNomes -and $script:AppNomes[$x.Pkg]) { $n = Get-NomePacote $x.Pkg }; $y = New-CjT $n 14 '#FFFFFF' 'SemiBold'; $y.ToolTip = $x.F; [void]$s.Children.Add($y); $tx = if ($x.Tx) { $x.Tx } elseif ($x.Tam) { if ($x.Tam -ge 1MB) { "$([int][math]::Round($x.Tam / 1MB)) MB" } else { "$([int][math]::Ceiling($x.Tam / 1KB)) KB" } } else { '' }; if ($tx) { [void]$s.Children.Add((New-CjT $tx 12.5 '#9A9AA5')) }
        $w = New-Object Windows.Controls.StackPanel; $w.Orientation = 'Horizontal'; $q = switch ($x.St) { 'indo' { @('instalando', 'info') } 'espera' { @('esperando', 'aviso') } 'ok' { @($x.E, 'ok') } 'erro' { @('não instalou', 'aviso') } default { @('na fila', 'neutro') } }; $y = New-CjSelo $q[0] $q[1]; $y.VerticalAlignment = 'Center'; $y.Margin = '12,0,0,0'; [void]$w.Children.Add($y)
        $b = $null; if ($x.St -eq 'ok' -and $x.Pkg -and $a.Fase -eq 'fim') { $b = New-CjBtn "Abrir $(Get-ApkOnde $a.K)" 'Ghost' $x { param($o) Invoke-ApkAbrir $o.Tag } } elseif ($x.Ac -eq 'remover' -and $a.Fase -eq 'fim') { $b = New-CjBtn 'Remover e instalar' 'Ghost' $x { param($o) Invoke-ApkTroca $o.Tag } } elseif ($x.Ac -eq 'espaco' -and $a.K -ne 'Rel' -and $a.Fase -eq 'fim') { $b = New-CjBtn 'Liberar espaço' 'Ghost' $null { if ($script:Apk.K -eq 'Tv') { Set-SubAba $wpTvAbas 'Diagnóstico e limpeza' } else { Set-SubAba $wpMobAbas 'Diagnóstico e limpeza'; $btnAndGrandes.BringIntoView() } } }
        if ($b) { $b.Margin = '10,0,0,0'; $b.VerticalAlignment = 'Center'; [void]$w.Children.Add($b) }; [void]$li.Children.Add((& $lin $s $w))
    }
    [void]$c.S.Children.Add($sc); if ($a.Fase -eq 'fora') { $t = New-CjT $a.Msg 13 '#C8C8D0'; $t.VerticalAlignment = 'Center'; $b = if ($Sync.Adb) { New-CjBtn 'Reconectar e instalar' '' $null { Start-ApkReconectar } } else { New-Object Windows.Controls.StackPanel }; $b.VerticalAlignment = 'Center'; $b.Margin = '12,0,0,0'; [void]$c.S.Children.Add((& $lin $t $b)) }
    [void]$p.Children.Add($c.B); if ($Rolar) { [void]$win.Dispatcher.BeginInvoke([Action] { foreach ($s in $spApkMob, $spApkRel, $spApkTv) { if ($s.Children.Count) { $s.BringIntoView() } } }) }
}

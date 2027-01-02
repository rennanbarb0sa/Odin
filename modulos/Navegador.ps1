# ROdin - Navegador (dentro de Downloads). Abre os sites no WebView2, o motor do Edge que já vem no Windows, e manda os vídeos e torrents para as filas que já existem.
# Carregado antes do Conversor.ps1, que tem a tela e chama Init-Navegador.
# O ROdin roda como administrador, então o navegador fica contido: só http e https, não abre programas, não baixa executáveis e nega câmera, microfone, local e avisos.

# ---------------------------------------------------------------- Código que roda dentro da página: acha os vídeos e desenha as bolinhas de marcar
$script:NavJs = @'
(function () {
    if (window.__rdn) return;
    var marcas = {}, fila = [], ligado = false, camada = null, bolas = [], vistos = [], quadro = 0;
    function txt(s) { return String(s || '').replace(/\s+/g, ' ').trim().slice(0, 200); }
    function casa(h) { return h.replace(/^(www|m|mobile|web|music)\./, ''); }
    var SITES = /(^|\.)(youtube\.com|youtu\.be|instagram\.com|facebook\.com|fb\.watch|tiktok\.com|x\.com|twitter\.com)$/;
    // endereço de um link: vídeo de site conhecido (v), torrent (t, m), outro (g) ou nada
    function alvo(u) {
        var x, m; try { x = new URL(u, location.href); } catch (e) { return null; }
        if (x.protocol === 'magnet:') { m = /xt=urn:btih:([0-9a-z]+)/i.exec(x.href); return m ? { k: 'm:' + m[1].toLowerCase(), u: x.href, t: 'm' } : null; }
        if (!/^https?:$/.test(x.protocol)) return null;
        if (/\.torrent$/i.test(x.pathname)) return { k: 't:' + x.href, u: x.href, t: 't' };
        var h = casa(x.hostname), p = x.pathname, r = null;
        if (h === 'youtube.com') {
            if (p === '/watch' && (m = /^[\w-]{6,}$/.exec(x.searchParams.get('v') || ''))) r = 'https://www.youtube.com/watch?v=' + m[0];
            else if ((m = /^\/(shorts|live)\/([\w-]{6,})/.exec(p))) r = 'https://www.youtube.com/' + m[1] + '/' + m[2];
        } else if (h === 'youtu.be') { if ((m = /^\/([\w-]{6,})/.exec(p))) r = 'https://www.youtube.com/watch?v=' + m[1]; }
        else if (h === 'instagram.com') {
            if ((m = /\/stories\/([\w.]+)\/(\d+)/.exec(p))) r = 'https://www.instagram.com/stories/' + m[1] + '/' + m[2] + '/';
            else if ((m = /\/(p|reel|reels|tv)\/(?!audio\/)([\w-]+)/.exec(p))) r = 'https://www.instagram.com/' + (m[1] === 'reels' ? 'reel' : m[1]) + '/' + m[2] + '/';
        } else if (h === 'facebook.com') {
            if (/^\/watch\/?/.test(p) && (m = /^\d+$/.exec(x.searchParams.get('v') || ''))) r = 'https://www.facebook.com/watch/?v=' + m[0];
            else if ((m = /^\/reel\/(\d+)/.exec(p))) r = 'https://www.facebook.com/reel/' + m[1];
            else if (/\/videos\/(.*\/)?\d+/.test(p) || /^\/share\/[vr]\/\w+/.test(p)) r = 'https://www.facebook.com' + p;
        } else if (h === 'fb.watch') { if (p.length > 2) r = x.origin + p; }
        else if (/(^|\.)tiktok\.com$/.test(h)) {
            if ((m = /^\/(@[\w.-]+)\/video\/(\d+)/.exec(p))) r = 'https://www.tiktok.com/' + m[1] + '/video/' + m[2];
            else if (/^(vm|vt)\./.test(h) && p.length > 2) r = x.origin + p;
        } else if (h === 'x.com' || h === 'twitter.com') { if ((m = /^\/(\w+)\/status\/(\d+)/.exec(p))) r = 'https://x.com/' + m[1] + '/status/' + m[2]; }
        if (r) return { k: 'v:' + r, u: r, t: 'v' };
        if (SITES.test(h)) return null;
        x.hash = ''; return { k: 'v:' + x.href, u: x.href, t: 'g' };
    }
    function temImagem(a) {
        if (a.querySelector('img,video,picture,canvas')) return true;
        if (/url\(/.test(getComputedStyle(a).backgroundImage)) return true;
        var f = a.firstElementChild; return !!(f && /url\(/.test(getComputedStyle(f).backgroundImage));
    }
    // link em linha mede só a altura do texto: vale o tamanho da imagem de dentro
    function caixa(a) { var r = a.getBoundingClientRect(), i = a.querySelector('img,video'); if (i) { var q = i.getBoundingClientRect(); if (q.width * q.height > r.width * r.height) return q; } return r; }
    // em rede social o link do post existe mesmo sem vídeo: só vale se o post tiver um
    function postComVideo(a) {
        if (!/(^|\.)(x|twitter)\.com$/.test(casa(location.hostname))) return true;
        var p = a.closest('article'); return !p || !!p.querySelector('video,[data-testid="videoPlayer"],[data-testid="videoComponent"]');
    }
    function nome(a, t) {
        var s = txt(a.getAttribute('title') || a.textContent);
        if (t === 'v' || t === 'g') {
            // o título do vídeo vale mais que o texto em cima da miniatura (duração, "assistir mais tarde")
            var im = a.querySelector('img'), tm = /^[\d:.\s]*$/;
            if (a.getAttribute('title')) return [3, s];
            if (s && !im && !tm.test(s)) return [2, s];
            s = txt(a.getAttribute('aria-label') || (im && im.alt)); return s ? [1, s] : [0, ''];
        }
        // torrent: o nome do link costuma ser só um ícone; usa o nome que vem no magnet ou o texto da linha
        var d = /[?&]dn=([^&]+)/i.exec(a.href); if (d) { try { return txt(decodeURIComponent(d[1].replace(/\+/g, ' '))); } catch (e) {} }
        if (s.length > 12) return s; var l = a.closest('tr,li,article'); if (l) { var m = ''; l.querySelectorAll('a').forEach(function (b) { var z = txt(b.textContent); if (z.length > m.length) m = z; }); if (m) return m; }
        if (t === 't') { try { return txt(decodeURIComponent(new URL(a.href).pathname.split('/').pop())); } catch (e) {} } return s;
    }
    function candidatos() {
        var mapa = {}, nomes = {}, aqui = alvo(location.href), todos = document.querySelectorAll('a[href]');
        for (var i = 0; i < todos.length; i++) {
            var a = todos[i], c = alvo(a.href); if (!c) continue;
            if (c.t === 'g' && aqui && aqui.k === c.k) continue;
            if (c.t === 'v' || c.t === 'g') { var nn = nome(a, c.t); if (!nomes[c.k] || nn[0] > nomes[c.k][0]) nomes[c.k] = nn; }
            var r = caixa(a), tor = c.t === 'm' || c.t === 't';
            if (r.width < 4 || r.height < 4 || r.bottom < 0 || r.top > innerHeight || r.right < 0 || r.left > innerWidth) continue;
            if (c.t === 'g' && (r.width < 100 || r.height < 56 || !temImagem(a))) continue;
            if (!tor && !postComVideo(a)) continue;
            var g = mapa[c.k], ar = r.width * r.height;
            if (!g) mapa[c.k] = { c: c, r: r, ar: ar, n: tor ? nome(a, c.t) : '' }; else if (ar > g.ar) { g.r = r; g.ar = ar; }
        }
        for (var k in mapa) if (nomes[k]) mapa[k].n = nomes[k][1];
        return Object.keys(mapa).map(function (k) { return mapa[k]; });
    }
    function faz(css) { var d = document.createElement('div'); for (var k in css) d.style.setProperty(k, css[k], 'important'); return d; }
    function desenha() {
        quadro = 0; if (!ligado) return;
        if (!camada || !camada.isConnected) { camada = faz({ position: 'fixed', left: '0', top: '0', width: '100vw', height: '100vh', 'pointer-events': 'none', 'z-index': '2147483647', display: 'block', overflow: 'hidden' }); document.documentElement.appendChild(camada); bolas = []; }
        vistos = candidatos();
        for (var i = 0; i < Math.max(vistos.length, bolas.length); i++) {
            if (!bolas[i]) { var cx = faz({ position: 'absolute', 'box-sizing': 'border-box', 'border-radius': '10px' }), b = faz({ position: 'absolute', 'box-sizing': 'border-box', 'border-radius': '50%', 'text-align': 'center', 'font-family': 'Segoe UI,Arial,sans-serif', 'font-weight': '800', color: '#08222c', 'box-shadow': '0 1px 6px rgba(0,0,0,.5)' }); camada.appendChild(cx); camada.appendChild(b); bolas[i] = [cx, b]; }
            var q = bolas[i], v = vistos[i]; if (!v) { q[0].style.setProperty('display', 'none', 'important'); q[1].style.setProperty('display', 'none', 'important'); continue; }
            var on = !!marcas[v.c.k], peq = v.r.height < 48, t = peq ? 20 : 28, x = peq ? (v.r.left >= 26 ? v.r.left - 25 : v.r.left) : v.r.left + 8, y = peq ? v.r.top + (v.r.height - t) / 2 : v.r.top + 8;
            v.b = [x, y, t];
            var e0 = { display: on ? 'block' : 'none', left: v.r.left + 'px', top: v.r.top + 'px', width: v.r.width + 'px', height: v.r.height + 'px', border: (peq ? 2 : 4) + 'px solid #60CDFF' };
            var e1 = { display: 'block', left: x + 'px', top: y + 'px', width: t + 'px', height: t + 'px', 'line-height': (t - 4) + 'px', 'font-size': (t - 12) + 'px', border: '2px solid ' + (on ? '#fff' : peq ? '#60CDFF' : '#fff'), background: on ? '#60CDFF' : 'rgba(0,0,0,.55)' };
            for (var k in e0) q[0].style.setProperty(k, e0[k], 'important'); for (k in e1) q[1].style.setProperty(k, e1[k], 'important');
            q[1].textContent = on ? '\u2713' : '';
        }
    }
    function pede() { if (ligado && !quadro) quadro = requestAnimationFrame(desenha); }
    function achar(ev) {
        var i, v, x = ev.clientX, y = ev.clientY;
        for (i = 0; i < vistos.length; i++) { v = vistos[i]; if (v.b && x >= v.b[0] - 4 && x <= v.b[0] + v.b[2] + 4 && y >= v.b[1] - 4 && y <= v.b[1] + v.b[2] + 4) return v; }
        var a = ev.target && ev.target.closest ? ev.target.closest('a[href]') : null;
        if (a) { var c = alvo(a.href); if (c) { for (i = 0; i < vistos.length; i++) if (vistos[i].c.k === c.k) return vistos[i]; } return null; }
        if (ev.target && ev.target.closest && ev.target.closest('button,input,select,textarea,[role=button]')) return null;
        for (i = 0; i < vistos.length; i++) { v = vistos[i]; if (x >= v.r.left && x <= v.r.right && y >= v.r.top && y <= v.r.bottom) return v; }
        return null;
    }
    ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click'].forEach(function (n) {
        window.addEventListener(n, function (ev) {
            if (!ligado || !ev.isTrusted || ev.button) return; var v = achar(ev); if (!v) return;
            ev.preventDefault(); ev.stopImmediatePropagation(); if (n !== 'click') return;
            var on = !marcas[v.c.k]; if (on) marcas[v.c.k] = 1; else delete marcas[v.c.k];
            fila.push({ k: v.c.k, u: v.c.u, t: v.c.t, n: v.n, on: on }); desenha();
        }, true);
    });
    window.addEventListener('scroll', pede, true); window.addEventListener('resize', pede); setInterval(pede, 400);
    window.__rdn = {
        // o ROdin guarda as marcas; a página só devolve o que foi tocado desde a última vez
        passo: function (on, ks) {
            var q = fila; fila = []; marcas = {}; ks.forEach(function (k) { marcas[k] = 1; }); q.forEach(function (i) { if (i.on) marcas[i.k] = 1; else delete marcas[i.k]; });
            if (on !== ligado) { ligado = on; if (!on && camada) { camada.remove(); camada = null; bolas = []; } } if (on) desenha(); return q;
        },
        // o vídeo desta página, ou o que está na tela
        atual: function () {
            var c = alvo(location.href), pg = location.href, tt = txt(document.title); if (c && c.t === 'v') return { u: c.u, n: tt, pg: pg };
            var melhor = null, area = 0; document.querySelectorAll('video').forEach(function (v) { var r = v.getBoundingClientRect(), w = Math.min(r.right, innerWidth) - Math.max(r.left, 0), h = Math.min(r.bottom, innerHeight) - Math.max(r.top, 0); if (w > 0 && h > 0 && w * h > area) { area = w * h; melhor = v; } });
            for (var e = melhor, i = 0; e && i < 18; i++, e = e.parentElement) {
                var id = e.getAttribute('data-video-id'); if (id && /^\d+$/.test(id) && /facebook\.com$/.test(location.hostname)) return { u: 'https://www.facebook.com/watch/?v=' + id, n: tt, pg: pg };
                var ks = {}, pri = null; e.querySelectorAll('a[href]').forEach(function (a) { var z = alvo(a.href); if (z && z.t === 'v') { ks[z.k] = 1; pri = pri || z; } });
                var n = Object.keys(ks).length; if (n > 3) break; if (pri) return { u: pri.u, n: tt, pg: pg };
                if (/tiktok\.com$/.test(location.hostname)) { var w = /^xgwrapper-\d+-(\d{15,})$/.exec(e.id) || (e.querySelector('[id^="xgwrapper-"]') && /^xgwrapper-\d+-(\d{15,})$/.exec(e.querySelector('[id^="xgwrapper-"]').id)), au = e.querySelector('a[href*="/@"]'); if (w && au) { var m = /\/(@[\w.-]+)/.exec(au.getAttribute('href')); if (m) return { u: 'https://www.tiktok.com/' + m[1] + '/video/' + w[1], n: tt, pg: pg }; } }
            }
            return { u: c && c.t === 'g' ? c.u : null, n: tt, pg: pg };
        }
    };
})();
'@
$script:NavSites = @(@('YouTube', 'https://www.youtube.com/'), @('Instagram', 'https://www.instagram.com/'), @('Facebook', 'https://www.facebook.com/watch/'), @('TikTok', 'https://www.tiktok.com/'), @('X (Twitter)', 'https://x.com/'), @('Vimeo', 'https://vimeo.com/watch'), @('Dailymotion', 'https://www.dailymotion.com/br'), @('Google', 'https://www.google.com/'))
$script:NavMarcas = New-Object Collections.Specialized.OrderedDictionary
$script:NavEsperas = New-Object Collections.ArrayList
$script:NavOps = New-Object Collections.ArrayList
$script:NavMidia = '(?i)\.(mp4|m4v|mkv|webm|mov|avi|3gp|ts|mp3|m4a|aac|ogg|opus|wav|flac|jpg|jpeg|png|webp|gif)$'

# >>> navegador-funcoes
function ConvertTo-NavEndereco([string]$T) {
    # o que foi digitado: endereço, site sem http ou uma busca
    $t = $T.Trim(); if (-not $t) { return $null }
    if ($t -match '^(?i)https?://\S+$') { return $t }
    if ($t -match '^[\w-]+(\.[\w-]+)*\.[a-zA-Z]{2,}(:\d+)?([/?#]\S*)?$') { return "https://$t" }
    'https://www.google.com/search?q=' + [Uri]::EscapeDataString($t)
}
function Test-NavJanela([string]$Atual, [string]$Nova) {
    # janela que o site pediu para abrir: segue se for do mesmo site, de um site de vídeo ou de login; o resto costuma ser propaganda
    try { $a = ([uri]$Atual).Host; $n = ([uri]$Nova).Host } catch { return $false }
    $base = { param($h) $k = if ($h -match '\.(com|net|org|gov|edu|co)\.[a-z]{2}$') { 3 } else { 2 }; (@($h.Split('.')) | Select-Object -Last $k) -join '.' }
    if ((& $base $a) -eq (& $base $n)) { return $true }
    $n -match '(^|\.)(youtube\.com|youtu\.be|instagram\.com|facebook\.com|fb\.watch|tiktok\.com|x\.com|twitter\.com|vimeo\.com|dailymotion\.com|accounts\.google\.com|appleid\.apple\.com|login\.live\.com)$' -or $a -match '(^|\.)google\.[a-z.]+$'
}
function Select-NavCookies($Todos, [string]$Url) {
    # só os cookies do site do vídeo
    try { $h = ([uri]$Url).Host.ToLower() } catch { return @() }
    @($Todos | Where-Object { $d = ([string]$_.D).TrimStart('.').ToLower(); $d -and ($h -eq $d -or $h.EndsWith(".$d")) })
}
function Get-NavSel($Arqs) {
    # vários torrents de uma vez: baixa tudo menos programas. Se só houver programas, a pessoa escolhe
    @($Arqs | Where-Object { $_.N -notmatch $script:TorProg })
}
# >>> navegador-funcoes-fim

# ---------------------------------------------------------------- Esperar sem travar a janela: o WebView2 responde depois
function Add-NavEspera($Tarefa, [scriptblock]$Depois, $Arg = $null) {
    [void]$script:NavEsperas.Add(@{ T = $Tarefa; D = $Depois; A = $Arg })
    if (-not $script:NavTmEsp) {
        $script:NavTmEsp = New-Object Windows.Threading.DispatcherTimer; $script:NavTmEsp.Interval = [TimeSpan]::FromMilliseconds(30)
        $script:NavTmEsp.Add_Tick({
            foreach ($e in @($script:NavEsperas | Where-Object { $_.T.IsCompleted })) { $script:NavEsperas.Remove($e); try { & $e.D $e.T $e.A } catch { Log "Navegador: $($_.Exception.Message)" } }
            if (-not $script:NavEsperas.Count) { $script:NavTmEsp.Stop() }
        })
    }
    $script:NavTmEsp.Start()
}
function Invoke-NavDepois([scriptblock]$Cod, $Arg) {
    # fora do evento do WebView2: abrir uma janela de dentro dele pode travar o navegador
    $script:NavAdiado = @($script:NavAdiado) + , @($Cod, $Arg)
    [void]$script:CvWin.Dispatcher.BeginInvoke([Action]{ $l = @($script:NavAdiado); $script:NavAdiado = @(); foreach ($x in $l) { if ($x) { try { & $x[0] $x[1] } catch { Log "Navegador: $($_.Exception.Message)" } } } })
}
function Set-NavStatus([string]$T, [switch]$Aviso) { $tNavStatus.Text = $T; $tNavStatus.Foreground = Brush $(if ($Aviso) { '#F5B83D' } else { '#C5C5C5' }); $script:NavStatusAte = (Get-Date).AddSeconds(12); if ($T) { $script:NavTmSt.Stop(); $script:NavTmSt.Start() } }

# ---------------------------------------------------------------- Ligar o navegador
function Get-NavPasta { Join-Path $DataDir 'navegador' }
function New-NavPasta([string]$P) {
    # contas e histórico ficam numa pasta que só administradores abrem
    if (Test-Path -LiteralPath $P) { return }
    if ($script:Portatil) { New-Item -ItemType Directory -Force -Path $P | Out-Null; return }
    $ds = New-Object Security.AccessControl.DirectorySecurity; $ds.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') { $ds.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule (New-Object Security.Principal.SecurityIdentifier $sid), 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')) }
    [void][IO.Directory]::CreateDirectory($P, $ds)
}
function Open-Nav([string]$Url) {
    if (-not $Url) { return }
    if (Get-TorMagnet $Url) { Add-NavTorrent $Url; return }
    $u = ConvertTo-NavEndereco $Url; if (-not $u) { return }
    $script:NavDestino = $u
    if ($script:NavPronto) { Show-NavPagina; $script:NavWv.CoreWebView2.Navigate($u); return }
    Start-Nav
}
function Start-Nav {
    if ($script:NavLigando) { return }
    $dll = Get-MotorOficial 'navegador'
    if (-not $dll) {
        $script:NavLigando = $true; $tNavInicio.Text = 'Preparando o navegador. Isso acontece só na primeira vez...'
        Start-MotorOficial @('navegador') 'NavMotor'; return
    }
    $script:NavLigando = $true; $tNavInicio.Text = 'Abrindo o navegador...'
    try {
        $d = Split-Path $dll
        if (-not ('Microsoft.Web.WebView2.Wpf.WebView2' -as [type])) { foreach ($a in 'Microsoft.Web.WebView2.Core.dll', 'Microsoft.Web.WebView2.Wpf.dll') { Add-Type -Path (Join-Path $d $a) -EA Stop }; [Microsoft.Web.WebView2.Core.CoreWebView2Environment]::SetLoaderDllFolderPath($d) }
        $v = ''; try { $v = [Microsoft.Web.WebView2.Core.CoreWebView2Environment]::GetAvailableBrowserVersionString() } catch {}
        if (-not $v) { Install-NavRuntime; return }
        $p = Get-NavPasta; New-NavPasta $p
        $c = [Microsoft.Web.WebView2.Core.CoreWebView2EnvironmentOptions].GetConstructors()[0]; $op = $c.Invoke(@($c.GetParameters() | ForEach-Object { $_.DefaultValue }))
        $op.Language = 'pt-BR'; $op.TargetCompatibleBrowserVersion = '110.0.1587.40'
        Add-NavEspera ([Microsoft.Web.WebView2.Core.CoreWebView2Environment]::CreateAsync($null, $p, $op)) {
            param($t)
            if ($t.IsFaulted) { Stop-NavErro $t.Exception.GetBaseException().Message; return }
            $script:NavEnv = $t.Result
            $w = New-Object Microsoft.Web.WebView2.Wpf.WebView2; $script:NavWv = $w; [void]$gdNav.Children.Add($w)
            Show-NavPagina
            Add-NavEspera ($w.EnsureCoreWebView2Async($script:NavEnv)) { param($t2) if ($t2.IsFaulted) { Stop-NavErro $t2.Exception.GetBaseException().Message } else { Initialize-NavCore } }
        }
    } catch { Stop-NavErro $_.Exception.GetBaseException().Message }
}
function Stop-NavErro([string]$M) {
    Close-Nav; $tNavInicio.Text = "O navegador não abriu: $M"; Log "Navegador: $M"; Show-NavInicio
}
function Close-Nav {
    $script:NavLigando = $false; $script:NavPronto = $false; $script:NavOcupado = $false
    if ($script:NavWv) { try { $gdNav.Children.Remove($script:NavWv); $script:NavWv.Dispose() } catch {}; $script:NavWv = $null }
}
function Install-NavRuntime {
    # Windows 10 antigo pode não ter o WebView2: baixa o instalador da Microsoft e confere a assinatura
    $script:NavLigando = $false
    if (-not (Confirm "O navegador usa o WebView2, um componente gratuito da Microsoft que falta neste Windows.`n`nBaixar e instalar agora da página da Microsoft?" 'Navegador' 'Instalar')) { $tNavInicio.Text = 'O navegador precisa do WebView2, da Microsoft. Escolha um site para tentar de novo.'; return }
    $script:NavLigando = $true; $tNavInicio.Text = 'Instalando o WebView2 da Microsoft. Pode levar alguns minutos...'
    Start-Task 'Instalar o WebView2' {
        . ([scriptblock]::Create($Arg.Fun)); $ok = $false; $d = Join-Path $Arg.Dir ('wv2-' + [guid]::NewGuid().ToString('N'))
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; New-Item -ItemType Directory -Force -Path $d -EA Stop | Out-Null; $f = Join-Path $d 'MicrosoftEdgeWebview2Setup.exe'
            Invoke-WebRequest -Uri 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile $f -UseBasicParsing
            if (-not (Test-MotorAssinatura $f 'Microsoft Corporation')) { throw 'a assinatura digital do instalador não é da Microsoft; nada foi instalado' }
            $pr = Start-Process -FilePath $f -ArgumentList '/silent /install' -Wait -PassThru; $ok = $pr.ExitCode -eq 0; if (-not $ok) { throw "o instalador terminou com o código $($pr.ExitCode)" }
        } catch { Log "WebView2: $($_.Exception.Message)" } finally { Remove-Item -LiteralPath $d -Recurse -Force -EA SilentlyContinue }
        Send 'NavRuntime' $ok
    } @{ Fun = $script:MotorFuncoes.ToString(); Dir = $DataDir }
}
function Initialize-NavCore {
    $c = $script:NavWv.CoreWebView2; $s = $c.Settings
    $s.AreDevToolsEnabled = $false; $s.AreHostObjectsAllowed = $false; $s.IsWebMessageEnabled = $false; $s.IsStatusBarEnabled = $false; $s.IsPasswordAutosaveEnabled = $false; $s.IsGeneralAutofillEnabled = $false
    $c.Add_NavigationStarting({ param($o, $e)
        if ($e.Uri -match '^(?i)magnet:') { $e.Cancel = $true; if ($e.IsUserInitiated) { Invoke-NavDepois { param($u) Add-NavTorrent $u } $e.Uri } }
        elseif ($e.Uri -notmatch '^(?i)(https?:|about:blank)') { $e.Cancel = $true } })
    $c.Add_LaunchingExternalUriScheme({ param($o, $e) $e.Cancel = $true; if ($e.Uri -match '^(?i)magnet:' -and $e.IsUserInitiated) { Invoke-NavDepois { param($u) Add-NavTorrent $u } $e.Uri } })
    $c.Add_SourceChanged({ if (-not $tbNavUrl.IsKeyboardFocused) { $tbNavUrl.Text = Get-NavUrl } })
    $c.Add_HistoryChanged({ Update-NavBotoes })
    $c.Add_NavigationCompleted({ param($o, $e) Update-NavBotoes; if (-not $e.IsSuccess -and "$($e.WebErrorStatus)" -notin 'OperationCanceled', 'ConnectionAborted', 'Unknown', 'ValidAuthenticationCredentialsRequired') { Set-NavStatus 'A página não abriu. Confira o endereço e a internet.' -Aviso } })
    $c.Add_NewWindowRequested({ param($o, $e)
        $e.Handled = $true; if (-not $e.IsUserInitiated) { return }
        if ($e.Uri -match '^(?i)magnet:') { Invoke-NavDepois { param($u) Add-NavTorrent $u } $e.Uri }
        elseif ($e.Uri -match '^(?i)https?:') { if (Test-NavJanela $script:NavWv.CoreWebView2.Source $e.Uri) { $script:NavWv.CoreWebView2.Navigate($e.Uri) } else { Set-NavStatus "Bloqueei uma janela de $(([uri]$e.Uri).Host) que o site tentou abrir." } } })
    $c.Add_PermissionRequested({ param($o, $e) $e.State = 'Deny'; $e.Handled = $true })
    $c.Add_DownloadStarting({ param($o, $e) Receive-NavArquivo $e })
    $c.Add_ProcessFailed({ param($o, $e)
        if ("$($e.ProcessFailedKind)" -eq 'BrowserProcessExited') { Invoke-NavDepois { Stop-NavErro 'ele fechou sozinho. Escolha um site para abrir de novo' } $null }
        elseif ("$($e.ProcessFailedKind)" -eq 'RenderProcessExited') { Invoke-NavDepois { $script:NavWv.CoreWebView2.Reload() } $null } })
    $c.Add_ContextMenuRequested({ param($o, $e)
        $t = $e.ContextMenuTarget; if (-not $t.HasLinkUri -or $t.LinkUri -notmatch '^(?i)(https?|magnet):') { return }
        $script:NavLink = @{ U = [string]$t.LinkUri; N = [string]$t.LinkText }
        $m = $script:NavEnv.CreateContextMenuItem('Baixar este link com o ROdin', $null, 'Command'); $m.Add_CustomItemSelected({ Invoke-NavDepois { Start-NavLink $script:NavLink.U $script:NavLink.N } $null }); $e.MenuItems.Insert(0, $m) })
    # ao sair da página ou esconder o ROdin, o vídeo que estava tocando para e o navegador dorme, para não gastar memória nem processador (acorda sozinho ao voltar)
    $script:NavWv.Add_IsVisibleChanged({
        if (-not $script:NavPronto -or $script:NavWv.IsVisible) { return }
        try { Add-NavEspera ($script:NavWv.CoreWebView2.ExecuteScriptAsync("document.querySelectorAll('video,audio').forEach(function(v){v.pause()})")) { if ($script:NavPronto -and -not $script:NavWv.IsVisible -and -not $script:NavOps.Count) { try { [void]$script:NavWv.CoreWebView2.TrySuspendAsync() } catch {} } } } catch {}
    })
    $script:NavLigando = $false; $script:NavPronto = $true; $tNavInicio.Text = $script:NavDica
    Update-NavBotoes; if ($script:NavDestino) { $c.Navigate($script:NavDestino) }
}
function Get-NavUrl { $u = [string]$script:NavWv.CoreWebView2.Source; if ($u -eq 'about:blank') { '' } else { $u } }
function Show-NavPagina { $spNavInicio.Visibility = 'Collapsed'; if ($script:NavWv) { $script:NavWv.Visibility = 'Visible' }; Update-NavBotoes }
function Show-NavInicio { if ($script:NavWv) { $script:NavWv.Visibility = 'Collapsed' }; $spNavInicio.Visibility = 'Visible'; $tbNavUrl.Text = ''; Update-NavBotoes }
function Update-NavBotoes {
    $na = $script:NavPronto -and $spNavInicio.Visibility -ne 'Visible'; $c = if ($script:NavPronto) { $script:NavWv.CoreWebView2 } else { $null }
    $btnNavVoltar.IsEnabled = [bool]($na -and $c.CanGoBack); $btnNavAvancar.IsEnabled = [bool]($na -and $c.CanGoForward); foreach ($b in $btnNavRecarregar, $btnNavBaixar, $btnNavMarcar) { $b.IsEnabled = [bool]$na }
    $n = $script:NavMarcas.Count; $btnNavMarcar.Content = if ($script:NavMarcando) { 'Parar de marcar' } else { 'Marcar vários' }
    $btnNavMarcados.Content = "Baixar $n $(if ($n -eq 1) { 'marcado' } else { 'marcados' })"; $v = if ($n) { 'Visible' } else { 'Collapsed' }; $btnNavMarcados.Visibility = $v; $btnNavDesmarcar.Visibility = $v
}

# ---------------------------------------------------------------- Marcar vários
function Invoke-NavPasso([scriptblock]$Depois = $null) {
    # manda as marcas para a página e recebe o que foi tocado; uma conversa por vez
    if (-not $script:NavPronto) { if ($Depois) { & $Depois }; return }
    $ks = ConvertTo-Json -InputObject @($script:NavMarcas.Keys) -Compress; $script:NavOcupado = $true
    Add-NavEspera ($script:NavWv.CoreWebView2.ExecuteScriptAsync("$($script:NavJs)`n;__rdn.passo($(if ($script:NavMarcando) { 'true' } else { 'false' }),$ks)")) {
        param($t, $dep) $script:NavOcupado = $false
        if (-not $t.IsFaulted) { Add-NavMarcas $t.Result }; if ($dep) { & $dep }
    } $Depois
}
function Add-NavMarcas([string]$Json) {
    if (-not $Json -or $Json -eq 'null') { return }
    $mudou = $false; $l = ConvertFrom-Json $Json
    foreach ($i in @($l | Select-Object -First 300)) {
        if (-not $i.k) { continue }; $mudou = $true; $k = [string]$i.k
        if (-not $i.on) { $script:NavMarcas.Remove($k); continue }
        # o que vem da página é conferido: só link da internet ou magnet
        if (-not ($i.t -in 'v', 'g', 't' -and $i.u -match '^(?i)https?://\S+$') -and -not ($i.t -eq 'm' -and (Get-TorMagnet $i.u))) { continue }
        if ($script:NavMarcas.Count -ge 300) { Set-NavStatus 'Dá para marcar até 300 de uma vez. Baixe estes primeiro.' -Aviso; break }
        $n = "$($i.n)".Trim(); $script:NavMarcas[$k] = @{ U = [string]$i.u; T = [string]$i.t; N = $(if ($n) { $n } else { [string]$i.u }); Ref = (Get-NavUrl) }
    }
    if ($mudou) { Update-NavBotoes }
}
function Set-NavMarcando([bool]$Lig) {
    $script:NavMarcando = $Lig; Update-NavBotoes
    if ($Lig) { Set-NavStatus 'Toque nos vídeos ou torrents que você quer. Dá para mudar de página: as marcas ficam.'; $script:NavTmMarca.Start() } else { $script:NavTmMarca.Stop() }
    Invoke-NavPasso
}
function Clear-NavMarcas { $script:NavMarcas.Clear(); Update-NavBotoes; Invoke-NavPasso }

# ---------------------------------------------------------------- Baixar
function Get-NavFormato {
    $p = "$($script:CvCfg.DlUltimo)" -split '-'; $modo = $p[0]; $h = [int]("0" + "$($p[1])")
    if ($modo -eq 'carro') { $h = Get-DlCarroH; return @{ Modo = $modo; H = $h; R = "H.264 $($h)p · multimídia" } }
    if ($modo -eq 'audio') { return @{ Modo = $modo; H = 0; R = 'MP3' } }
    if ($h -lt 144) { $h = 1080 }; @{ Modo = 'video'; H = $h; R = $(if ($h -ge 2160) { 'Vídeo MP4 · melhor qualidade' } else { "Vídeo MP4 · $($h)p" }) }
}
function Start-NavBaixar($Itens) {
    # os cookies do navegador vão junto, para o vídeo que só abre com a sua conta
    $script:NavLote = @($Itens); if (-not $script:NavLote.Count) { return }
    Add-NavEspera ($script:NavWv.CoreWebView2.CookieManager.GetCookiesAsync('')) {
        param($t, $lote)
        $ck = @(); if (-not $t.IsFaulted) { $ck = @(foreach ($c in $t.Result) { @{ N = [string]$c.Name; V = [string]$c.Value; D = [string]$c.Domain; P = [string]$c.Path; S = [bool]$c.IsSecure; H = [bool]$c.IsHttpOnly; E = $(if ($c.IsSession) { 0 } else { [long]($c.Expires.ToUniversalTime() - [datetime]'1970-01-01').TotalSeconds }) } }) }
        $vids = @($lote | Where-Object { $_.T -in 'v', 'g' }); $mags = @($lote | Where-Object { $_.T -eq 'm' }); $arqs = @($lote | Where-Object { $_.T -eq 't' })
        if ($vids.Count) {
            $f = Get-NavFormato; foreach ($i in $vids) { $ja = $script:DlQueue.Count; New-DlItem $i.U $i.N (Get-DlSiglaUrl $i.U) $f.Modo $f.H $f.R; if ($script:DlQueue.Count -gt $ja) { $script:DlQueue[$script:DlQueue.Count - 1].CookNav = @(Select-NavCookies $ck $i.U) } }
            Start-DlProximos
        }
        $auto = ($mags.Count + $arqs.Count) -gt 1
        foreach ($i in $mags) { Add-Torrent $i.U -Auto:$auto; if (-not $script:CvCfg.TorAviso) { break } }
        if ($arqs.Count -and ($script:CvCfg.TorAviso -or -not $mags.Count)) {
            Start-Task 'Baixar arquivos .torrent' $script:NavJobTor @{ L = @($arqs | ForEach-Object { @{ U = $_.U; N = $_.N; Ref = $_.Ref; C = @(Select-NavCookies $ck $_.U) } }); Dir = (Get-NavTmp); Auto = $auto; Ua = [string]$script:NavWv.CoreWebView2.Settings.UserAgent }
        }
        $q = @(); if ($vids.Count) { $q += "$($vids.Count) vídeo$(if ($vids.Count -gt 1) { 's' })" }; $nt = $mags.Count + $arqs.Count; if ($nt) { $q += "$nt torrent$(if ($nt -gt 1) { 's' })" }
        Set-NavStatus "Na fila: $($q -join ' e ')."; Log "Navegador: $($q -join ' e ') para a fila."
    } $script:NavLote
}
function Test-NavMotores($Itens) {
    if (@($Itens | Where-Object { $_.T -in 'v', 'g' }).Count -and -not (Need-CvMotor @('ytdlp', 'ffmpeg'))) { return $false }
    if (@($Itens | Where-Object { $_.T -in 'm', 't' }).Count -and -not (Need-CvMotor @('aria2'))) { return $false }
    $true
}
function Start-NavMarcados {
    Invoke-NavPasso {
        $l = @($script:NavMarcas.Values); if (-not $l.Count -or -not (Test-NavMotores $l)) { return }
        Start-NavBaixar $l; $script:NavMarcas.Clear(); if ($script:NavMarcando) { Set-NavMarcando $false } else { Update-NavBotoes }
    }
}
function Start-NavEste {
    Add-NavEspera ($script:NavWv.CoreWebView2.ExecuteScriptAsync("$($script:NavJs)`n;__rdn.atual()")) {
        param($t)
        $r = $null; if (-not $t.IsFaulted -and $t.Result -and $t.Result -ne 'null') { $r = ConvertFrom-Json $t.Result }
        if (-not $r) { Set-NavStatus 'A página ainda está abrindo. Tente de novo em um instante.' -Aviso; return }
        if (-not $r.u -and (Test-DlPlaylist ([string]$r.pg))) { Set-DlModo 'varios'; $tbDlLinks.Text = [string]$r.pg; Start-DlVarios; return }
        if (-not $r.u -or $r.u -notmatch '^(?i)https?://') { Set-NavStatus 'Não achei um vídeo aberto nesta página. Abra o vídeo primeiro ou use Marcar vários.' -Aviso; return }
        $i = @(@{ U = [string]$r.u; T = 'v'; N = $(if ($r.n) { [string]$r.n } else { [string]$r.u }); Ref = '' }); if (Test-NavMotores $i) { Start-NavBaixar $i }
    }
}
function Start-NavLink([string]$U, [string]$N) {
    if (Get-TorMagnet $U) { Add-NavTorrent $U; return }
    if (Test-DlPlaylist $U) { Set-DlModo 'varios'; $tbDlLinks.Text = $U; Start-DlVarios; return }
    $i = @(@{ U = $U; T = $(if ($U -match '(?i)\.torrent($|[?#])') { 't' } else { 'v' }); N = $(if ($N.Trim()) { $N.Trim() } else { $U }); Ref = (Get-NavUrl) }); if (Test-NavMotores $i) { Start-NavBaixar $i }
}
function Add-NavTorrent([string]$U) {
    # o mesmo clique pode chegar por dois caminhos
    if ($script:NavUltMag -and $script:NavUltMag.U -eq $U -and ((Get-Date) - $script:NavUltMag.Q).TotalSeconds -lt 3) { return }
    $script:NavUltMag = @{ U = $U; Q = (Get-Date) }; Add-Torrent $U; if ($script:CvT.aria2 -and $script:CvCfg.TorAviso) { Set-NavStatus 'Torrent na fila. Lendo a lista de arquivos...' }
}
function Get-NavTmp { $p = Join-Path $DataDir 'navegador-tmp'; New-Item -ItemType Directory -Force -Path $p -EA SilentlyContinue | Out-Null; $p }
function Receive-NavArquivo($e) {
    # download comum do site: vídeo, música e imagem vão para a pasta de Downloads; .torrent vai para a fila; o resto não é baixado
    $n = [IO.Path]::GetFileName($e.ResultFilePath); $e.Handled = $true
    if ($n -match '(?i)\.torrent$') { $e.ResultFilePath = Join-Path (Get-NavTmp) ([guid]::NewGuid().ToString('N') + '.torrent'); $tipo = 'tor' }
    elseif ($n -match $script:NavMidia) {
        $d = $script:CvCfg.PastaDl; New-Item -ItemType Directory -Force -Path $d -EA SilentlyContinue | Out-Null
        $b = [IO.Path]::GetFileNameWithoutExtension($n); $x = [IO.Path]::GetExtension($n); $f = Join-Path $d $n; for ($k = 2; Test-Path -LiteralPath $f; $k++) { $f = Join-Path $d "$b ($k)$x" }
        $e.ResultFilePath = $f; $tipo = 'midia'; Set-NavStatus "Baixando $n..."
    } else { $e.Cancel = $true; Set-NavStatus "Não baixei $($n): por segurança, este navegador só baixa vídeo, música, imagem e torrent." -Aviso; return }
    $op = $e.DownloadOperation; [void]$script:NavOps.Add(@{ O = $op; T = $tipo; N = $n; F = $e.ResultFilePath })
    $op.Add_StateChanged({ Invoke-NavDepois { Complete-NavArquivos } $null })
}
function Complete-NavArquivos {
    foreach ($x in @($script:NavOps | Where-Object { "$($_.O.State)" -ne 'InProgress' })) {
        $script:NavOps.Remove($x)
        if ("$($x.O.State)" -ne 'Completed') { Set-NavStatus "O download de $($x.N) parou no meio." -Aviso; continue }
        if ($x.T -eq 'tor') { Add-Torrent $x.F; Set-NavStatus 'Torrent na fila.' } else { Set-NavStatus "Pronto: $($x.N)"; Send-CvAviso 'Download concluído' $x.N $x.F }
    }
}
$script:NavJobTor = {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $ok = @(); $ruins = @()
    foreach ($i in $Arg.L) {
        try {
            $q = [Net.HttpWebRequest]::Create([string]$i.U); $q.UserAgent = $Arg.Ua; $q.Timeout = 30000; $q.ReadWriteTimeout = 30000; $q.AutomaticDecompression = 'GZip, Deflate'; if ($i.Ref) { $q.Referer = $i.Ref }
            # cada cookie fica preso ao site dele: se o endereço redirecionar para outro site, não vai junto
            $q.CookieContainer = New-Object Net.CookieContainer; foreach ($c in $i.C) { try { $k = New-Object Net.Cookie $c.N, $c.V, $c.P, $c.D; $k.Secure = $c.S; $q.CookieContainer.Add($k) } catch {} }
            $r = $q.GetResponse(); $ms = New-Object IO.MemoryStream
            try { $s = $r.GetResponseStream(); $b = New-Object byte[] 65536; while (($n = $s.Read($b, 0, $b.Length)) -gt 0) { $ms.Write($b, 0, $n); if ($ms.Length -gt 20MB) { throw 'arquivo grande demais para ser um .torrent' } } } finally { $r.Close() }
            $d = $ms.ToArray(); if ($d.Length -lt 20 -or $d[0] -ne 0x64) { throw 'o site não entregou um .torrent' }
            $f = Join-Path $Arg.Dir ([guid]::NewGuid().ToString('N') + '.torrent'); [IO.File]::WriteAllBytes($f, $d); $ok += $f
        } catch { $ruins += $i.N; Log "Não baixei o .torrent de $($i.N): $($_.Exception.GetBaseException().Message)" }
    }
    Send 'NavTorrents' @{ Ok = $ok; Ruins = $ruins; Auto = $Arg.Auto }
}

# ---------------------------------------------------------------- Tela
function Update-NavFila {
    # o que está baixando, sem sair do navegador
    if (-not $script:NavMontado -or $script:DlModo -ne 'nav') { return }
    $r = @($script:DlFila | Where-Object { $_.Estado -eq 'rodando' }); $n = @($script:DlFila | Where-Object { $_.Estado -eq 'fila' }).Count; $p = @($script:DlFila | Where-Object { $_.Sessao -and $_.Estado -eq 'fim' -and $_.Arquivo }).Count
    $tNavFila.Text = (@($(if ($r.Count) { "$($r[0].Titulo): $($r[0].Row.Status.Text)" }), $(if ($r.Count -gt 1) { "mais $($r.Count - 1) baixando" }), $(if ($n) { "$n na fila" }), $(if ($p) { "$p pronto$(if ($p -gt 1) { 's' })" })) | Where-Object { $_ }) -join '  ·  '
}
function Update-NavCabecalho {
    # com o navegador aberto, o título da página dá lugar ao site
    if (-not $script:NavMontado) { return }
    $nav = $script:CvTab -eq 'dl' -and $script:DlModo -eq 'nav'
    $dpCvTopo.Visibility = if ($nav) { 'Collapsed' } else { 'Visible' }
    if ($nav) { $bdDlClip.Visibility = 'Collapsed'; if ($bdCvMotores.Visibility -ne 'Visible') { $tCvMotChip.Visibility = 'Collapsed' } } elseif ($script:CvTab) { $tCvMotChip.Visibility = 'Visible' }
    Update-NavFila
}
function Init-Navegador {
    $script:NavDica = 'Escolha um site ou digite o endereço lá em cima. Abra o vídeo e clique em Baixar este vídeo, ou use Marcar vários para baixar vários de uma vez.'
    $script:NavMontado = $true; $script:NavPronto = $false; $tNavInicio.Text = $script:NavDica
    if (-not $script:CvCfg.DlUltimo) { $script:CvCfg.DlUltimo = 'video-1080' }   # o botão do formato já aparece aceso
    Remove-Item -LiteralPath (Join-Path $DataDir 'navegador-tmp') -Recurse -Force -EA SilentlyContinue
    foreach ($s in $script:NavSites) { $b = New-Object Windows.Controls.Button; $b.Content = $s[0]; $b.Tag = $s[1]; $b.Style = $script:CvWin.FindResource('Ghost'); $b.Width = 150; $b.MinHeight = 54; $b.Margin = '5'; $b.Add_Click({ param($o) Open-Nav ([string]$o.Tag) }); [void]$wpNavSites.Children.Add($b) }
    $script:NavTmMarca = New-Object Windows.Threading.DispatcherTimer; $script:NavTmMarca.Interval = [TimeSpan]::FromMilliseconds(300)
    $script:NavTmMarca.Add_Tick({ if ($script:NavPronto -and -not $script:NavOcupado -and $gdNav.IsVisible) { Invoke-NavPasso } })
    $script:NavTmSt = New-Object Windows.Threading.DispatcherTimer; $script:NavTmSt.Interval = [TimeSpan]::FromSeconds(12); $script:NavTmSt.Add_Tick({ $script:NavTmSt.Stop(); $tNavStatus.Text = '' })
    $tbNavUrl.Add_KeyDown({ param($o, $e) if ($e.Key -eq 'Return') { $e.Handled = $true; Open-Nav $tbNavUrl.Text; if ($script:NavPronto) { [void]$script:NavWv.Focus() } } })
    $tbNavUrl.Add_GotKeyboardFocus({ [void]$tbNavUrl.Dispatcher.BeginInvoke([Action]{ $tbNavUrl.SelectAll() }) })
    $btnNavVoltar.Add_Click({ $script:NavWv.CoreWebView2.GoBack() }); $btnNavAvancar.Add_Click({ $script:NavWv.CoreWebView2.GoForward() }); $btnNavRecarregar.Add_Click({ $script:NavWv.CoreWebView2.Reload() })
    $btnNavInicio.Add_Click({ Show-NavInicio })
    $btnNavBaixar.Add_Click({ Start-NavEste }); $btnNavMarcar.Add_Click({ Set-NavMarcando (-not $script:NavMarcando) }); $btnNavMarcados.Add_Click({ Start-NavMarcados }); $btnNavDesmarcar.Add_Click({ Clear-NavMarcas })
    $btnNavFila.Add_Click({ Set-DlModo 'um' })
    $btnNavLimpar.Add_Click({
        if (-not (Confirm 'Sair de todas as contas e apagar o histórico e os cookies deste navegador? Os vídeos baixados ficam.' 'Limpar o navegador' 'Limpar')) { return }
        if ($script:NavPronto) { Add-NavEspera ($script:NavWv.CoreWebView2.Profile.ClearBrowsingDataAsync()) { param($t) Log $(if ($t.IsFaulted) { "Navegador: não consegui limpar ($($t.Exception.GetBaseException().Message))." } else { 'Navegador limpo: contas, histórico e cookies apagados.' }); $tNavInicio.Text = if ($t.IsFaulted) { 'Não consegui limpar os dados.' } else { 'Pronto: contas, histórico e cookies apagados.' } } }
        else { Remove-Item -LiteralPath (Get-NavPasta) -Recurse -Force -EA SilentlyContinue; $tNavInicio.Text = if (Test-Path -LiteralPath (Get-NavPasta)) { 'Não consegui limpar os dados.' } else { 'Pronto: contas, histórico e cookies apagados.' } } })
    $Handlers['NavMotor'] = { $script:NavLigando = $false; if (Get-MotorOficial 'navegador') { Start-Nav } else { $tNavInicio.Text = 'Não consegui baixar o navegador. Confira a internet e escolha um site para tentar de novo.' } }
    $Handlers['NavRuntime'] = { param($v) $script:NavLigando = $false; if ($v) { Start-Nav } else { $tNavInicio.Text = 'O WebView2 não foi instalado. Confira a internet e escolha um site para tentar de novo.' } }
    $Handlers['NavTorrents'] = { param($v)
        foreach ($f in @($v.Ok)) { if ($f) { Add-Torrent $f -Auto:([bool]$v.Auto); if (-not $script:CvCfg.TorAviso) { break } } }
        $n = @($v.Ruins).Count; if ($n) { Set-NavStatus "$n arquivo$(if ($n -gt 1) { 's' }) .torrent não veio do site. Abra a página do torrent e clique no link de lá." -Aviso } }
    $script:CvWin.Add_Closed({ Close-Nav })
    if (Get-Command Add-ListaAltura -EA SilentlyContinue) { Add-ListaAltura $script:CvPage $bdNav 180 }
    Update-NavBotoes
}

# Testa o navegador de Downloads com o WebView2 de verdade e páginas de mentira no lugar dos sites. Não depende do YouTube nem de outro site.
param([string]$Fotos = '')
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; $falhas = 0; $raiz = Split-Path $PSScriptRoot
function Ok($c, $t) { if ($c) { "ok     $t" | Out-Host } else { "FALHOU $t" | Out-Host; $script:falhas++ } }
. (Join-Path $PSScriptRoot 'comum\ler-odin.ps1'); $txt = Get-TextoOdin $raiz
Add-Type -AssemblyName PresentationFramework, System.Windows.Forms, System.Drawing
function Log([string]$m) { "   log: $m" | Out-Host }
# --- o que o Odin.ps1 oferece às partes
$Handlers = @{}; $Sync = [hashtable]::Synchronized(@{}); $AccentHex = '#FF3366AA'; $script:Portatil = $false; $script:PendRaiz = $null; $script:DadosTravados = $false
$DataDir = Join-Path $env:ProgramData "OdinTesteNav$PID"; $script:OdinCfgDir = Join-Path $env:TEMP "nav-$PID"; New-Item -ItemType Directory -Force $script:OdinCfgDir | Out-Null
$m1 = [regex]::Match($txt, '(?s)# >>> seguranca-pastas\r?\n(.*?)# >>> seguranca-pastas-fim'); $m2 = [regex]::Match($txt, '(?s)(\$script:MotoresOficiais = \[ordered\].*?)\r?\n# 1\.2\.19: apaga')
. ([scriptblock]::Create($m1.Groups[1].Value)); . ([scriptblock]::Create($m2.Groups[1].Value)); Ok (Protect-PastaDados $DataDir) 'pasta de dados travada'; $script:DadosTravados = $true
function Brush([string]$c) { if (-not $c) { $c = '#9A9AA5' }; (New-Object Windows.Media.BrushConverter).ConvertFromString($c) }
foreach ($f in 'Set-NomesXaml', 'Fmt') { . ([scriptblock]::Create([regex]::Match($txt, "(?ms)^function $f\b.*?(?=^(function |[#`$]))").Value)) }
$script:Conf = New-Object Collections.ArrayList; function Confirm([string]$m) { [void]$script:Conf.Add($m); $true }; function Show-Aviso($m) { Log "aviso: $m" }
function Start-Task($Nome, [scriptblock]$Code, $Arg) { $script:Envios = New-Object Collections.ArrayList; function Send($k, $v) { [void]$script:Envios.Add(@($k, $v)) }; & $Code; foreach ($e in @($script:Envios)) { if ($Handlers[$e[0]]) { & $Handlers[$e[0]] $e[1] } } }
$Handlers['MotorOficialOk'] = { param($v) if (@($v.Falhas).Count) { Log ($v.Falhas -join '; ') }; & $Handlers[$v.Volta] $v.VoltaArg }
$x = [regex]::Replace([regex]::Match($txt, "(?s)\`$xamlText = @'\r?\n(.*?)\r?\n'@").Groups[1].Value, '__[A-Z0-9]+__', '#FF3366AA'); $base = [Windows.Markup.XamlReader]::Parse($x)
$win = New-Object Windows.Window; $win.Resources = $base.Resources; $win.Width = 1200; $win.Height = 720; $win.Left = 0; $win.Top = 0; $win.WindowStartupLocation = 'Manual'; $win.Background = Brush '#10252F'; $win.Foreground = Brush '#FFFFFF'
$Pages = New-Object Windows.Controls.Grid; $win.Content = $Pages
$ab = [IO.File]::ReadAllText((Join-Path $raiz 'modulos\Abas.ps1')); . ([scriptblock]::Create([regex]::Match($ab, '(?s)\$script:ListasAltura = @\{\}.*?(?=\r?\nforeach \()').Value))
. (Join-Path $raiz 'modulos\Torrent.ps1'); . (Join-Path $raiz 'modulos\Navegador.ps1'); . (Join-Path $raiz 'modulos\Conversor.ps1')
# --- só para ver o que chega nas filas
$script:Tors = New-Object Collections.ArrayList
function Add-Torrent([string]$Txt, [switch]$Auto) { $script:CvCfg.TorAviso = $true; [void]$script:Tors.Add(@{ T = $Txt; Auto = [bool]$Auto }) }
function Need-CvMotor { $true }; function Start-DlProximos { Update-DlResumo }; function Check-CvMotores {}; function Send-CvAviso {}
function Espera([scriptblock]$C, [int]$S = 20) { $f = (Get-Date).AddSeconds($S); while ((Get-Date) -lt $f) { [Windows.Forms.Application]::DoEvents(); $win.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::ApplicationIdle); if (& $C) { return $true }; Start-Sleep -Milliseconds 30 }; $false }
function Tarefa($t) { [void](Espera { $t.IsCompleted }); $t.Result }
function Js([string]$c) { Tarefa ($script:NavWv.CoreWebView2.ExecuteScriptAsync($c)) }
function Toca([string]$Sel) {
    $r = (Js "(function(){var r=document.querySelector($(ConvertTo-Json $Sel)).getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()") | ConvertFrom-Json
    foreach ($t in 'mousePressed', 'mouseReleased') { [void](Tarefa ($script:NavWv.CoreWebView2.CallDevToolsProtocolMethodAsync('Input.dispatchMouseEvent', (ConvertTo-Json @{ type = $t; x = $r[0]; y = $r[1]; button = 'left'; buttons = 1; clickCount = 1 } -Compress)))) }
}
function Vai([string]$u) { Open-Nav $u; [void](Espera { (Js 'location.href+"|"+document.readyState') -eq "`"$u|complete`"" }) }
function Foto([string]$n) { if (-not $Fotos) { return }; New-Item -ItemType Directory -Force $Fotos | Out-Null; [void](Espera { $false } 1); $b = New-Object Drawing.Bitmap 1200, 720; [Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size); $b.Save((Join-Path $Fotos "$n.png")) }

$w = Join-Path $script:OdinCfgDir 'sites'; foreach ($d in 'yt', 'tor') { New-Item -ItemType Directory -Force "$w\$d" | Out-Null }; $u8 = New-Object Text.UTF8Encoding $false
$cor = '#2a9d8f', '#e56b6f', '#f77f00', '#335c67', '#3a0ca3', '#606c38', '#1d3557', '#7f5539'; $h = '<meta charset=utf-8><title>Vídeos</title><style>body{font:15px Segoe UI;margin:18px}div.v{display:inline-block;margin:0 14px 14px 0}div.t{width:250px;height:140px;border-radius:10px}</style>'
for ($i = 1; $i -le 8; $i++) { $h += "<div class=v><a id=v$i href='/watch?v=abcdefgh$i'><div class=t style='background:$($cor[$i - 1])'></div></a><a title='Vídeo de teste $i' href='/watch?v=abcdefgh$i'>Vídeo de teste $i</a></div>" }
[IO.File]::WriteAllText("$w\yt\lista.html", $h, $u8); [IO.File]::WriteAllText("$w\yt\outra.html", $h.Replace('abcdefgh', 'zzzzzzzz'), $u8)
$h = '<meta charset=utf-8><title>Torrents</title><style>body{font:15px Segoe UI;margin:24px}td{padding:10px 40px 10px 0}</style><table>'
foreach ($i in 1..4) { $h += "<tr><td>Distribuição Linux número $i</td><td><a id=m$i href='magnet:?xt=urn:btih:$("$i" * 40)&dn=Linux+$i'>magnet</a></td></tr>" }
[IO.File]::WriteAllText("$w\tor\lista.html", $h + "</table><p><a id=exe download href='programa.exe'>programa</a> <a id=tf download href='um.torrent'>arquivo torrent</a> <a id=pop target=_blank href='https://propaganda.example/'>janela</a>", $u8)
[IO.File]::WriteAllText("$w\tor\programa.exe", 'MZ'); [IO.File]::WriteAllText("$w\tor\um.torrent", 'd4:infod6:lengthi1e4:name1:aee')
try {
    # --- funções soltas
    Ok ((ConvertTo-NavEndereco 'youtube.com') -eq 'https://youtube.com' -and (ConvertTo-NavEndereco 'show ao vivo') -like 'https://www.google.com/search?q=show%20ao%20vivo' -and (ConvertTo-NavEndereco 'http://a.b/c') -eq 'http://a.b/c') 'endereço, site sem http e busca'
    Ok ((Test-NavJanela 'https://www.site.com.br/a' 'https://img.site.com.br/b') -and -not (Test-NavJanela 'https://www.site.com.br/' 'https://outro.com.br/') -and (Test-NavJanela 'https://a.com' 'https://accounts.google.com/x')) 'janelas: mesmo site e login passam, propaganda não'
    $ck = @(@{ D = '.youtube.com' }, @{ D = 'tube.com' }, @{ D = 'www.youtube.com' }, @{ D = '.instagram.com' }); Ok (@(Select-NavCookies $ck 'https://www.youtube.com/watch').Count -eq 2) 'cookies: só os do site do vídeo'
    Ok (@(Get-NavSel @(@{ N = 'a\filme.mkv' }, @{ N = 'a\codec.exe' })).Count -eq 1) 'vários torrents: programa fica de fora'
    # --- a página, como no ROdin
    [void](Init-Conversor $win $Pages); $script:CvPage.Visibility = 'Visible'; $script:CvNoMenu = $true; foreach ($k in @($script:CvMotores.Keys)) { $script:CvT[$k] = 'C:\x\x.exe' }; $script:CvCfg.DlUltimo = 'carro-0'; $script:CvCfg.DlCarroH = 720
    $win.Show(); Set-CvTab 'dl'; Set-DlModo 'nav'; Show-DlPre; [void](Espera { $false } 1); Foto '1-inicio'
    Ok ($spNavInicio.IsVisible -and -not $dpCvTopo.IsVisible -and -not $spDlVideos.IsVisible) 'aba Navegador aberta'; Ok ($script:CvPage.ExtentHeight -le $script:CvPage.ViewportHeight -and $bdNav.ActualHeight -gt 350) "o site ocupa a janela sem rolagem ($([int]$bdNav.ActualHeight) de altura)"
    Open-Nav 'about.invalid'; Ok (Espera { $script:NavPronto -or -not $script:NavLigando } 90) 'respondeu'; Ok $script:NavPronto "navegador ligado ($($tNavInicio.Text))"; if (-not $script:NavPronto) { throw 'sem navegador não dá para seguir' }
    "   versão $($script:NavEnv.BrowserVersionString)" | Out-Host
    foreach ($p in @(@('www.youtube.com', 'yt'), @('torrents.example', 'tor'))) { $script:NavWv.CoreWebView2.SetVirtualHostNameToFolderMapping($p[0], "$w\$($p[1])", 'Allow') }
    Ok (-not (Test-GravavelPorUsuario (Get-NavPasta)) -and -not @((Get-Acl (Get-NavPasta)).Access | Where-Object { "$($_.IdentityReference)" -match 'Users|Usuários|Everyone|Todos' }).Count) 'contas e histórico: só administradores abrem a pasta'
    # --- marcar vários vídeos, mudando de página
    Vai 'https://www.youtube.com/lista.html'; Set-NavMarcando $true; [void](Espera { $false } 1); Toca '#v1'; Toca '#v3'; Toca '#v6'
    Ok (Espera { $script:NavMarcas.Count -eq 3 } 6) "marcou 3 ($($script:NavMarcas.Count))"; Ok ((Js 'location.pathname') -eq '"/lista.html"') 'tocar para marcar não abre o vídeo'; Foto '2-videos'
    Toca '#v3'; Ok (Espera { $script:NavMarcas.Count -eq 2 } 6) 'tocar de novo desmarca'
    Vai 'https://www.youtube.com/outra.html'; [void](Espera { $false } 1); Toca '#v2'; Ok (Espera { $script:NavMarcas.Count -eq 3 } 6) 'as marcas continuam em outra página'
    Vai 'https://torrents.example/lista.html'; [void](Espera { $false } 1); foreach ($q in '#m1', '#m2', '#m4', '#tf') { Toca $q }; Ok (Espera { $script:NavMarcas.Count -eq 7 } 6) "marcou 4 torrents ($($script:NavMarcas.Count))"; Foto '3-torrents'
    $script:NavJobTor = { $script:Pedido = $Arg }   # o .torrent marcado é buscado fora do navegador; aqui só confere o pedido
    Start-NavMarcados; Ok (Espera { $script:DlQueue.Count -eq 3 -and $script:Tors.Count -eq 3 } 8) "3 vídeos e 3 magnets foram para as filas ($($script:DlQueue.Count), $($script:Tors.Count))"
    Ok ($script:DlQueue[0].Url -eq 'https://www.youtube.com/watch?v=abcdefgh1' -and $script:DlQueue[0].Titulo -like 'Vídeo de teste 1 · H.264 720p*' -and $script:DlQueue[0].Modo -eq 'carro') "formato escolhido: $($script:DlQueue[0].Titulo)"
    Ok (-not @($script:Tors | Where-Object { -not $_.Auto }).Count -and $script:Pedido.L[0].U -eq 'https://torrents.example/um.torrent' -and $script:Pedido.Auto) 'vários torrents começam sozinhos'; Ok (-not $script:NavMarcas.Count -and -not $script:NavMarcando) 'marcas limpas depois de baixar'
    # --- um vídeo só
    $script:DlQueue.Clear(); [void](Js "history.pushState({},'','/watch?v=unico1234')"); Vai 'https://www.youtube.com/lista.html'; Start-NavEste; [void](Espera { $false } 1); Ok (-not $script:DlQueue.Count -and $tNavStatus.Text -like 'Não achei*') 'lista sem vídeo aberto: avisa'
    [void](Js "document.title='Único';history.pushState({},'','/watch?v=unico1234&list=PL1')"); $script:CvCfg.DlUltimo = 'video-1080'; Start-NavEste; Ok (Espera { $script:DlQueue.Count -eq 1 } 6) 'Baixar este vídeo'; Ok ($script:DlQueue[0].Url -eq 'https://www.youtube.com/watch?v=unico1234' -and $script:DlQueue[0].H -eq 1080 -and $tbNavUrl.Text -like '*unico1234*') "vídeo aberto sem recarregar a página: $($script:DlQueue[0].Url)"
    # --- o que o site não pode fazer
    Vai 'https://torrents.example/lista.html'; $script:Tors.Clear(); Toca '#m3'; Ok (Espera { $script:Tors.Count -eq 1 } 6) 'clicar num magnet manda para a fila'; [void](Espera { $false } 1); Ok ($script:Tors.Count -eq 1 -and -not $script:Tors[0].Auto) 'uma vez só, e a pessoa escolhe os arquivos'
    Toca '#tf'; Ok (Espera { $script:Tors.Count -eq 2 } 8) "clicar num .torrent também ($(if ($script:Tors.Count -gt 1) { Test-Path $script:Tors[1].T }))"
    Toca '#exe'; Ok (Espera { $tNavStatus.Text -like 'Não baixei programa.exe*' } 6) "programa é recusado: $($tNavStatus.Text)"
    Toca '#pop'; Ok (Espera { $tNavStatus.Text -like 'Bloqueei*propaganda.example*' } 6) 'janela de propaganda bloqueada'; Ok ((Js 'location.host') -eq '"torrents.example"') 'e a página continua no lugar'
    [void](Js "location.href='file:///C:/Windows/win.ini'"); [void](Espera { $false } 1); Ok ((Js 'location.host') -eq '"torrents.example"') 'não abre arquivos do PC'
    Set-DlModo 'um'; [void](Espera { $false } 2); Ok ($script:NavWv.CoreWebView2.IsSuspended -and $dpCvTopo.IsVisible -and $spDlVideos.IsVisible) 'fora da aba: navegador dorme e a página volta ao normal'
    Set-DlModo 'nav'; [void](Espera { $false } 1); Ok (-not $script:NavWv.CoreWebView2.IsSuspended -and (Js '1+1') -eq '2') 'e acorda ao voltar'
    # --- vídeo que só baixa com conta: tenta sem, depois com os cookies, e apaga o arquivo
    $fy = Join-Path $script:OdinCfgDir 'yt.exe'
Add-Type -OutputType ConsoleApplication -OutputAssembly $fy -TypeDefinition 'using System; using System.IO; class P { static int Main(string[] a) { string d = AppDomain.CurrentDomain.BaseDirectory; if (a[0] != "--cookies") { Console.Error.WriteLine("ERROR: login required"); return 1; } File.Copy(a[1], d + "visto.txt", true); File.WriteAllText(d + "baixou", "x"); Console.WriteLine("[download] Destination: " + d + "baixou"); return 0; } }'
    $script:Fim = $null; $Handlers['DlFim'] = { param($v) $script:Fim = $v }; $Handlers['DlProg'] = {}; $Handlers['DlTitulo'] = {}; $T0 = @{ ytdlp = $fy; ffmpeg = $fy }
    $pedido = @{ Id = 'z'; Url = 'https://www.instagram.com/p/x/'; Modo = 'video'; H = 720; Dir = $script:OdinCfgDir; FfDir = 'C:\'; T = $T0; Cook = @(); CookDir = $DataDir; CookNav = @(@{ N = 'sessao'; V = 'abc'; D = '.instagram.com'; P = '/'; S = $true; H = $true; E = 1900000000 }) }
    Start-Task 'x' $script:CvJobDl $pedido; Ok $script:Fim.Ok "baixou com a conta $($script:Fim.Msg)"; $vi = [IO.File]::ReadAllText("$($script:OdinCfgDir)\visto.txt"); Ok ($vi -match "#HttpOnly_\.instagram\.com`tTRUE`t/`tTRUE`t1900000000`tsessao`tabc") 'cookies no formato do yt-dlp'
    Ok (-not @(Get-ChildItem $DataDir -Filter 'ck-*').Count) 'arquivo de cookies apagado'; $pedido.CookNav = @(); Start-Task 'x' $script:CvJobDl $pedido; Ok (-not $script:Fim.Ok -and $script:Fim.Msg -like '*pelo Navegador*') "sem conta: explica o que fazer ($($script:Fim.Msg))"
} catch { "ERRO $($_.Exception.Message) $($_.ScriptStackTrace)" | Out-Host; $falhas++ } finally { try { $win.Close() } catch {}; Start-Sleep 2; Remove-Item $script:OdinCfgDir, $DataDir -Recurse -Force -EA SilentlyContinue }
if ($falhas) { "$falhas falha(s)" | Out-Host; exit 1 }; 'Navegador: tudo certo.' | Out-Host; exit 0

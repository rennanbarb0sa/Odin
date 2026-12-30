# Tipo do aparelho (celular, tablet, TV, TV Box, relógio), com o adb de mentira (testes\adb-falso.c)
$ErrorActionPreference = 'Stop'; $raiz = Split-Path $PSScriptRoot; $falhas = 0; function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1')
$od = Get-TextoOdin $raiz; function Fun([string]$n) { [regex]::Match($od, "(?s)# >>> $n\r?\n(.*?)# >>> $n-fim").Groups[1].Value }; function Bloco([string]$n) { [scriptblock]::Create([regex]::Match($od, "(?s)\`$$n = \{\r?\n(.*?)\r?\n\}\r?\n").Groups[1].Value) }
. ([scriptblock]::Create((Fun 'tipo-android')))
# só a decisão, com o que aparelhos reais costumam responder
$toque = 'feature:android.hardware.touchscreen'; $semT = 'feature:android.hardware.faketouch'
foreach ($c in @(
    @('celular comum', 'celular', $false, @{ Car = 'phone'; Feat = $toque; Bat = $true; Larg = 411 }),
    @('celular sem resposta', 'celular', $false, @{ Car = ''; Feat = ''; Bat = $null; Larg = 0 }),
    @('tablet que se identifica', 'tablet', $false, @{ Car = 'tablet'; Feat = $toque; Bat = $true; Larg = 0 }),
    @('tablet genérico, pela tela', 'tablet', $false, @{ Car = 'default'; Feat = $toque; Bat = $true; Larg = 800 }),
    @('dobrável aberto', 'celular', $false, @{ Car = 'phone'; Feat = "$toque feature:android.hardware.sensor.hinge_angle"; Bat = $true; Larg = 750 }),
    @('TV', 'tv', $false, @{ Car = 'tv,nosdcard'; Feat = 'feature:android.software.leanback'; Hdmi = '0'; Bat = $false }),
    @('TV Box com Android TV', 'tv', $true, @{ Car = 'tv'; Feat = 'feature:android.software.leanback'; Hdmi = '4'; Bat = $false }),
    @('TV Box nova (nome do tipo HDMI)', 'tv', $true, @{ Car = 'nosdcard'; Feat = 'feature:android.software.leanback'; Hdmi = 'playback_device'; Bat = $false }),
    @('TV com som (HDMI 0,5)', 'tv', $false, @{ Car = 'tv'; Feat = ''; Hdmi = 'tv,audio_system'; Bat = $null }),
    @('TV Box com Android de tablet', 'tv', $true, @{ Car = 'tablet'; Feat = $semT; Bat = $false; Larg = 720 }),
    @('TV Box que finge ter toque, pelo nome', 'tv', $true, @{ Car = 'tablet'; Feat = $toque; Bat = $false; Nome = 'X96Q'; Larg = 720 }),
    @('mbox', 'tv', $true, @{ Car = 'mbox'; Feat = $semT; Bat = $false }),
    @('tablet sem bateria informada continua tablet', 'tablet', $false, @{ Car = 'tablet'; Feat = $toque; Bat = $null; Nome = 'Lenovo TB330'; Larg = 800 }),
    @('relógio', 'relogio', $false, @{ Car = 'nosdcard,watch'; Feat = 'feature:android.hardware.type.watch'; Bat = $true }),
    @('central de carro', 'carro', $false, @{ Car = 'automotive'; Feat = 'feature:android.hardware.type.automotive'; Bat = $false }))) { $r = Get-TipoAndroid $c[3]; Ok ($r.T -eq $c[1] -and $r.Box -eq $c[2]) "$($c[0]): $($r.T)$(if ($r.Box) { ' (TV Box)' })" }
# as duas buscas (Dispositivos e Celular) com o adb de mentira
$b = Join-Path ([IO.Path]::GetTempPath()) "apar-$PID"; New-Item -ItemType Directory -Force $b | Out-Null; $gcc = @(Get-Command gcc.exe, gcc -EA SilentlyContinue)[0]; & $gcc.Source -O1 -w -static -o "$b/adb.exe" "$PSScriptRoot/adb-falso.c"; if (-not (Test-Path "$b/adb.exe")) { throw 'não montou o adb de mentira' }; $env:ADBFALSO = "$b/estado.txt"
$Sync = @{ Adb = "$b/adb.exe"; Serial = 'CEL1'; CelDesl = @{}; TipoFixo = @{}; TipoVisto = @{} }; foreach ($f in 'A', 'Fmt') { . ([scriptblock]::Create([regex]::Match($od, "(?s)\r?\n(function $f[ (].*?\r?\n\})").Groups[1].Value)) }; . ([scriptblock]::Create([regex]::Match($od, '(?s)\r?\n(\$script:ModSam = .*?\r?\n\})').Groups[1].Value))
function Log($m) {}; $script:env = New-Object Collections.ArrayList; function Send($k, $v) { [void]$script:env.Add(@($k, $v)) }
function Roda($job, $arg, [string]$ser) { $script:env.Clear(); $Ser = $ser; $Arg = $arg; $ErrorActionPreference = 'Continue'; & $job; , @($script:env.ToArray()) }; function Ach($s, $k) { $x = @($s | Where-Object { $_[0] -eq $k })[-1]; if ($x) { $x[1] } }
function Est([string]$f) { [IO.File]::WriteAllText($env:ADBFALSO, $(if ($f) { "forma`t$f`n" } else { '' })); $Sync.TipoVisto = @{} }
$jd = Bloco 'jobDevs'; $jh = Bloco 'jobHub'
foreach ($c in @(@('', 'celular', $false), @('tablet', 'tablet', $false), @('tabletcar', 'tablet', $false), @('dobravel', 'celular', $false), @('caixa', 'tv', $true), @('caixatv', 'tv', $true))) {
    Est $c[0]; $h = @((Ach (Roda $jh @{ Ips = @() } '') 'HubDevs').Devs)[0]; $d = Ach (Roda $jd $null '') 'AdbDevs'; $l = @($d.Devs | Where-Object { $_ })
    Ok ($h.Tipo -eq $c[1] -and [bool]$h.Box -eq $c[2] -and $(if ($c[1] -eq 'tv') { -not $l.Count -and $d.Tvs -eq 1 } else { $l.Count -eq 1 -and $l[0].Tipo -eq $c[1] })) "$(if ($c[0]) { $c[0] } else { 'celular' }): $($h.Nome), $($h.Tipo), as duas páginas concordam"
}
Est 'tablet'; Ok ((@((Ach (Roda $jh @{ Ips = @() } '') 'HubDevs').Devs)[0]).Nome -eq 'Tab S9') 'tablet: usa o nome do aparelho, não o código'
$Sync.TipoFixo = @{ SNCEL = 'tvbox' }; $h = @((Ach (Roda $jh @{ Ips = @() } '') 'HubDevs').Devs)[0]; $d = Ach (Roda $jd $null '') 'AdbDevs'; Ok ($h.Tipo -eq 'tv' -and $h.Box -and $d.Tvs -eq 1) 'tipo escolhido pela pessoa vale mais'
$Sync.TipoFixo = @{ SNCEL = 'tablet' }; $Sync.TvSerial = 'CEL1'; $d = Ach (Roda $jd $null '') 'AdbDevs'; Ok (@($d.Devs | Where-Object { $_ }).Count -eq 1 -and $d.Devs[0].Tipo -eq 'tablet') 'marcado como tablet, sai da página da TV'; $Sync.TipoFixo = @{}; $Sync.TvSerial = $null
Est 'caixa'; $h = @((Ach (Roda $jh @{ Ips = @(); TvSerial = 'CEL1' } '') 'HubDevs').Devs)[0]; Ok ($h.Tipo -eq 'tv' -and -not $h.Ip) 'TV Box pelo cabo USB: o código dela não vira endereço de rede'
# diagnóstico da TV Box com Android antigo: temperatura pelos sensores do sistema
Est 'caixa'; $t = Ach (Roda (Bloco 'jobTvDiag') $null 'CEL1') 'TvInfo'; Ok ($t.Text -match 'soc-thermal\s+86[.,]5' -and $t.Text -match 'deixe o aparelho ventilado' -and $t.Text -notmatch 'quebrado') 'TV Box: lê a temperatura e avisa quando está quente'
# abrir app: menu de TV primeiro, tela comum quando o app não tem menu de TV
. ([scriptblock]::Create([regex]::Match($od, '(?m)^function Get-TvAbrirCmd.*$').Value)); $cmd = Get-TvAbrirCmd 'com.x'; Ok ($cmd -notmatch '"' -and $cmd.IndexOf('.LEANBACK_LAUNCHER') -lt $cmd.IndexOf('.LAUNCHER')) 'abrir app: tenta o menu de TV e depois a tela comum'
$sh = @(Get-Command sh -EA SilentlyContinue)[0]
if ($sh) { foreach ($c in @(@('LEANBACK_LAUNCHER', '1'), @(' android.intent.category.LAUNCHER', '2'))) { $s = 'monkey() { echo x >> "$F"; case "$*" in *' + $c[0].Trim().Replace('android.intent.category', '') + '*) echo "Events injected: 1";; *) echo "** No activities found";; esac; }; ' + $cmd; [IO.File]::WriteAllText("$b/m.sh", "F='$("$b/n.txt".Replace('\', '/'))'`n$s`n"); Remove-Item "$b/n.txt" -EA SilentlyContinue; [void](& $sh.Source "$b/m.sh"); Ok (@(Get-Content "$b/n.txt").Count -eq [int]$c[1]) "abrir app: $($c[1]) tentativa(s)" } }
Remove-Item $b -Recurse -Force -EA SilentlyContinue; if ($falhas) { throw "$falhas falha(s) no teste dos aparelhos" }; 'Aparelhos: tudo certo.'

# ROdin - Celular e TV por ADB: conexão, diagnóstico e ações.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= ANDROID
$AndBloat = [ordered]@{
    # Samsung
    'com.samsung.android.bixby.agent' = 'Bixby'; 'com.samsung.android.bixby.wakeup' = 'Bixby (ativação por voz)'; 'com.samsung.android.bixbyvision.framework' = 'Bixby Vision'
    'com.samsung.android.visionintelligence' = 'Bixby Vision (inteligência)'; 'com.samsung.android.app.spage' = 'Samsung Free'; 'com.samsung.android.app.tips' = 'Dicas Samsung'
    'com.samsung.android.tvplus' = 'Samsung TV Plus'; 'com.samsung.android.ardrawing' = 'AR Doodle'; 'com.samsung.android.aremoji' = 'AR Emoji'; 'com.samsung.android.arzone' = 'AR Zone'
    'com.samsung.android.aremojieditor' = 'Editor AR Emoji'; 'com.sec.android.app.kidshome' = 'Samsung Kids'; 'com.samsung.android.kidsinstaller' = 'Samsung Kids (instalador)'
    'com.samsung.android.service.peoplestripe' = 'Edge Pessoas'; 'com.samsung.android.app.sharelive' = 'Music Share'; 'com.samsung.android.game.gametools' = 'Game Tools (se não usa)'
    'com.samsung.android.mateagent' = 'Galaxy Friends'; 'com.samsung.android.livestickers' = 'Live Stickers'; 'com.samsung.android.stickercenter' = 'Central de Stickers'
    # Terceiros pré-instalados
    'com.facebook.katana' = 'Facebook'; 'com.facebook.appmanager' = 'Facebook App Manager'; 'com.facebook.services' = 'Facebook Services'; 'com.facebook.system' = 'Facebook App Installer'
    'com.microsoft.skydrive' = 'OneDrive'; 'com.linkedin.android' = 'LinkedIn'; 'com.netflix.partner.activation' = 'Netflix (ativação)'; 'com.netflix.mediaclient' = 'Netflix'
    'com.spotify.music' = 'Spotify'; 'com.amazon.mShop.android.shopping' = 'Amazon Shopping'; 'com.booking' = 'Booking'
    # OnePlus / OxygenOS
    'com.oneplus.brickmode' = 'Zen Mode'; 'com.heytap.cloud' = 'HeyTap Cloud'; 'com.heytap.music' = 'Música HeyTap'; 'com.oplus.games' = 'Games (OnePlus) (se não usa)'
    'com.oneplus.membership' = 'Red Cable Club'; 'com.oplus.member' = 'Membership'; 'com.heytap.market' = 'App Market'
    # Google opcionais
    'com.google.android.apps.youtube.music' = 'YouTube Music'; 'com.google.android.videos' = 'Google TV'; 'com.google.android.apps.tachyon' = 'Google Meet (Duo)'
    'com.google.android.apps.subscriptions.red' = 'Google One'; 'com.google.android.apps.podcasts' = 'Google Podcasts'
}

function Find-Adb {
    if ($script:PendRaiz) { $p = Join-Path $script:PendRaiz 'motores\platform-tools\adb.exe'; if (Test-Path -LiteralPath $p) { return $p } }
    $a = Get-MotorOficial 'adb'; if ($a) { return $a }
    foreach ($g in @(Get-Command adb.exe -CommandType Application -All -EA SilentlyContinue)) { $a = Get-MotorSeguro $g.Source 'ADB'; if ($a) { return $a } }
    $null
}
function Set-AdbStatus {
    $Sync.Adb = Find-Adb
    $tAdbStatus.Text = if ($Sync.Adb) { 'ADB pronto. Nenhum celular ou tablet conectado.' } else { 'ADB não encontrado. Clique em "Baixar ADB (Google)" (≈ 7 MB, oficial).' }
    $tAdbStatus.ToolTip = if ($Sync.Adb) { "$($Sync.Adb)" } else { $null }
    try { Update-MobDevCard } catch {}
}
# ---------------------------------------------------------------- Imagens das abas Celular e TV (modulos\Imagens.ps1, PNG em base64)
function Get-RodinImg([string]$k) {
    if (-not $script:RodinImgCache) { $script:RodinImgCache = @{} }
    if ($script:RodinImgCache.ContainsKey($k)) { return $script:RodinImgCache[$k] }
    if (-not $script:RodinImgB64) {
        $script:RodinImgB64 = @{}
        try {
            $txt = [IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Imagens.ps1'))
            foreach ($m in [regex]::Matches($txt, "'(\w+)' = '([A-Za-z0-9+/=]+)'")) { $script:RodinImgB64[$m.Groups[1].Value] = $m.Groups[2].Value }
        } catch { Log "Imagens das abas: $($_.Exception.Message)" }
    }
    $bi = $null
    try {
        $b64 = $script:RodinImgB64[$k]
        if ($b64) {
            $ms = New-Object IO.MemoryStream(, [Convert]::FromBase64String($b64))
            $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.StreamSource = $ms; $bi.EndInit(); $bi.Freeze()
        }
    } catch { $bi = $null }
    $script:RodinImgCache[$k] = $bi; $bi
}
function New-ImgTile([string]$k, [int]$w, [int]$h) {
    $im = New-Object Windows.Controls.Image; $im.Width = $w; $im.Height = $h; $im.Stretch = 'Uniform'; $im.Source = Get-RodinImg $k; $im
}
# anel de porcentagem (fundo + arco), usado no cartão de armazenamento
function New-Anel([double]$pct, [int]$tam, [string]$cor) {
    $g = New-Object Windows.Controls.Grid; $g.Width = $tam; $g.Height = $tam
    $e = New-Object Windows.Shapes.Ellipse; $e.Stroke = Brush '#2E2E34'; $e.StrokeThickness = 6; [void]$g.Children.Add($e)
    $p = [Math]::Max(0.001, [Math]::Min(0.999, $pct / 100)); $r = ($tam - 6) / 2.0; $c = $tam / 2.0
    $ang = $p * 2 * [Math]::PI
    $fig = New-Object Windows.Media.PathFigure; $fig.StartPoint = New-Object Windows.Point($c, ($c - $r))
    $arc = New-Object Windows.Media.ArcSegment((New-Object Windows.Point(($c + $r * [Math]::Sin($ang)), ($c - $r * [Math]::Cos($ang)))), (New-Object Windows.Size($r, $r)), 0, ($p -gt 0.5), 'Clockwise', $true)
    [void]$fig.Segments.Add($arc); $geo = New-Object Windows.Media.PathGeometry; [void]$geo.Figures.Add($fig)
    $pa = New-Object Windows.Shapes.Path; $pa.Data = $geo; $pa.Stroke = Brush $cor; $pa.StrokeThickness = 6; $pa.StrokeStartLineCap = 'Round'; $pa.StrokeEndLineCap = 'Round'
    [void]$g.Children.Add($pa); $g
}
# cartão "Conectado", selo da faixa e rodapé da aba Celular
# Celular e TV em janela menor: a linha de baixo (3 colunas) vira 2 linhas, o cartão largo ocupa a largura toda e a faixa do topo encolhe
function Set-LayoutAparelho([string]$P, [string]$BtnApk, [double]$LarguraApk) {
    $u = { param($n) $win.FindName($n) }
    $g = & $u "gd${P}Base"; $hero = & $u "bd${P}Hero"; $w = $hero.ActualWidth; if ($w -lt 50) { return }
    $modo = if ($w -lt 800) { 2 } elseif ($w -lt 1240) { 1 } else { 0 }   # 0 = largo, 1 = médio, 2 = estreito
    if ($script:LayoutAp[$P] -eq $modo) { return }; $script:LayoutAp[$P] = $modo; $est = $modo -gt 0
    $gl = { param($v, $t) New-Object Windows.GridLength $v, ([Windows.GridUnitType]$t) }
    $por = { param($e, $l, $c, $sl, $sc) [Windows.Controls.Grid]::SetRow($e, $l); [Windows.Controls.Grid]::SetColumn($e, $c); [Windows.Controls.Grid]::SetRowSpan($e, $sl); [Windows.Controls.Grid]::SetColumnSpan($e, $sc) }
    $cd = $g.ColumnDefinitions; $ch = $g.Children
    if ($est) { $cd[0].Width = & $gl 1 'Star'; $cd[1].Width = & $gl 1 'Star'; $cd[2].Width = & $gl 0 'Pixel'; & $por $ch[2] 0 1 1 1; & $por $ch[1] 1 0 1 2 }
    else { $cd[0].Width = & $gl 232 'Pixel'; $cd[1].Width = & $gl 1 'Star'; $cd[2].Width = & $gl $LarguraApk 'Pixel'; & $por $ch[1] 0 1 1 1; & $por $ch[2] 0 2 1 1 }
    # cartão do aparelho: imagem ao lado do texto
    $im = & $u "img${P}Dev"; $tx = & $u "sp${P}DevTxt"
    if ($est) { & $por $im 0 0 2 1; & $por $tx 0 1 2 1; $im.Height = $(if ($modo -eq 2) { 62 } else { 84 }); $im.Margin = '0,0,16,0' } else { & $por $im 0 0 1 2; & $por $tx 1 0 1 2; $im.Height = 104; $im.Margin = '0,0,0,10' }
    foreach ($e in $tx.Children) { if ($e -is [Windows.Controls.TextBlock]) { $e.HorizontalAlignment = $(if ($est) { 'Left' } else { 'Center' }); $e.TextAlignment = $(if ($est) { 'Left' } else { 'Center' }) } }
    # instalar APK: texto e botão na mesma linha (no estreito, um embaixo do outro)
    $ic = & $u "t${P}ApkIc"; $t = & $u "t${P}ApkTxt"; $b = & $u $BtnApk; $ga = & $u "gd${P}Apk"
    $ic.Visibility = $(if ($est) { 'Collapsed' } else { 'Visible' }); $ga.Margin = $(if ($est) { '16,14' } else { '18,20' })
    if ($modo -eq 1) { & $por $t 1 0 1 1; & $por $b 1 1 1 1; $t.Margin = '0,0,14,0'; $t.TextAlignment = 'Left'; $t.HorizontalAlignment = 'Left'; $t.VerticalAlignment = 'Center'; $b.VerticalAlignment = 'Center' }
    else { & $por $t 1 0 1 2; & $por $b 2 0 1 2; $t.Margin = $(if ($est) { '0,0,0,10' } else { '0,10,0,16' }); $t.TextAlignment = 'Center'; $t.HorizontalAlignment = 'Center' }
    # faixa do topo
    $hi = & $u "img${P}Hero"; $ht = & $u "t${P}HeroTit"; $hs = & $u "t${P}HeroSub"
    $hero.Height = @(140, 110, 116)[$modo]; $hi.Height = @(134, 104, 62)[$modo]; $ht.FontSize = @(32, 24, 18)[$modo]; $hs.FontSize = @(16, 13.5, 12)[$modo]
    $ht.TextWrapping = $(if ($est) { 'Wrap' } else { 'NoWrap' }); $ht.TextTrimming = $(if ($est) { 'None' } else { 'CharacterEllipsis' }); $hi.Parent.Children[2].Margin = $(if ($est) { '18,0,12,0' } else { '26,0,16,0' })
    if ($P -eq 'Mob') { $ugMobVisao.Columns = $(if ($est) { 2 } else { 4 }); $gdMobGeral.ColumnDefinitions[0].Width = & $gl $(if ($est) { 2 } else { 3 }) 'Star' }
}
$script:LayoutAp = @{}
$bdMobHero.Add_SizeChanged({ try { Set-LayoutAparelho 'Mob' 'btnApk' 340 } catch { Log "Layout do Celular: $($_.Exception.Message)" } })
function Get-MobTipo { if ($script:MobAlvo -and $script:MobAlvo.Tipo -eq 'tablet') { 'tablet' } else { 'celular' } }
function Update-MobDevCard {
    $tMobHeroTit.Text = "Seu $(Get-MobTipo) sempre seguro!"
    $d = $script:MobAlvo; $v = $script:MobVisaoUlt
    if ($d) {
        $script:CelDeslNome = ''; $tMobDevEstado.Text = 'Conectado'; $tMobDevEstado.Foreground = Brush '#6CCB5F'; $imgMobDev.Opacity = 1
        $tMobDevNome.Text = "$($d.Nome)"
        $sub = @(); if ($d.Mod -and $d.Mod -ne $d.Nome) { $sub += $d.Mod }; if ($d.And) { $sub += "Android $($d.And)" }; if ($v -and $null -ne $v.Nv) { $sub += "bateria $($v.Nv)%" }
        $tMobDevSub.Text = $sub -join ' · '
        $btnMobDesconectar.Content = 'Desconectar'
        if ($script:AbaSozinha -eq 'Mob') { $script:AbaSozinha = $null; Set-SubAba $wpMobAbas 'Visão geral' }   # estava em Conexão só porque não havia celular
        $tMobHeroChip.Text = 'Dispositivo conectado'; $tMobHeroChip.Foreground = Brush '#FF4ADE80'; $elMobHeroChip.Fill = Brush '#FF22C55E'; $bdMobHeroChip.Background = Brush '#1F22C55E'; $bdMobHeroChip.BorderBrush = Brush '#5922C55E'
        $bdMobConIc.BorderBrush = Brush '#6CCB5F'; $tMobConIc.Foreground = Brush '#6CCB5F'
        $via = if ($d.Via -eq 'Wi-Fi') { 'pelo Wi-Fi' } else { 'via cabo USB' }
        $tAdbStatus.Text = "ADB pronto. Conectado $via.`nDispositivo: $($d.Nome)$(if ($d.And) { "  |  Android $($d.And)" })"
    } else {
        $tMobDevEstado.Text = 'Nenhum aparelho'; $tMobDevEstado.Foreground = Brush '#9A9AA5'; $imgMobDev.Opacity = 0.45
        $tMobDevNome.Text = ''; $tMobDevSub.Text = $(if ($script:CelDeslNome) { "$($script:CelDeslNome) desconectado. Só volta quando você clicar em Conectar." } else { 'Conecte pelo cabo USB ou sem cabo, nos passos desta tela.' })
        if ($Sync.Adb) { $tAdbStatus.Text = 'ADB pronto. Nenhum celular ou tablet conectado.' }
        $btnMobDesconectar.Content = 'Procurar aparelhos'
        $tMobHeroChip.Text = 'Nenhum celular ou tablet conectado'; $tMobHeroChip.Foreground = Brush '#FFB7C8E4'; $elMobHeroChip.Fill = Brush '#FF8FA6C8'; $bdMobHeroChip.Background = Brush '#26B7C8E4'; $bdMobHeroChip.BorderBrush = Brush '#4DB7C8E4'
        $bdMobConIc.BorderBrush = Brush '#9A9AA5'; $tMobConIc.Foreground = Brush '#9A9AA5'
    }
    if ($Sync.Adb) { $tMobRodIc.Text = [string][char]0xE73E; $tMobRodIc.Foreground = Brush '#6CCB5F'; $tMobRodape.Text = "Pronto para uso    |    Última verificação: $(Get-Date -Format 'HH:mm')" }
    else { $tMobRodIc.Text = [string][char]0xE7BA; $tMobRodIc.Foreground = Brush '#F5B83D'; $tMobRodape.Text = 'Falta o ADB: clique em Baixar ADB (Google)' }
}
function Set-MobImagens {
    if ($script:MobImgOk) { return }; $script:MobImgOk = $true
    $imgMobHero.Source = Get-RodinImg 'celHero'; $imgMobNuvem.Source = Get-RodinImg 'icNuvem'; $imgMobDev.Source = Get-RodinImg 'celDev'
    try { Update-MobDevCard } catch {}
}
function Invoke-Clique($b) { $b.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
function Need-Device {
    if (-not $Sync.Adb) { Log 'Baixe o ADB primeiro.'; return $false }
    if (-not $Sync.Serial) { Log 'Nenhum celular selecionado. Clique em Procurar celulares.'; return $false }
    $true
}

$btnAdbBaixar.Add_Click({ Start-MotorOficial @('adb') 'AdbPath' })
$jobDevs = {
    & $Sync.Adb start-server 2>&1 | Out-Null
    $vistos = @{}; $tvs = 0; $rels = New-Object System.Collections.ArrayList
    $devs = @(& $Sync.Adb devices -l 2>&1 | Select-Object -Skip 1 | Where-Object { "$_".Trim() -and "$_" -notmatch '^\*' } | ForEach-Object {
        $p = if ("$_" -match '^(.+?)\s+(device|offline|unauthorized|authorizing|connecting|recovery|sideload)\b') { @($matches[1], $matches[2]) } else { "$_" -split '\s+' }; $ser = $p[0]; $st = $p[1]
        $model = if ("$_" -match 'model:(\S+)') { $matches[1] -replace '_', ' ' } else { '' }
        $via = if ($ser -match '^\d+\.\d+\.\d+\.\d+:\d+$') { 'Wi-Fi' } elseif ($ser -match '_adb-tls-connect') { 'Wi-Fi' } else { 'Cabo USB' }
        $nome = $model; $and = ''; $tp = 'celular'; $tv = $false; $rel = $false; $mk = ''; $md = ''; $sn = $ser; $ipw = ''; $ptw = ''
        if ($ser -match '^(\d+\.\d+\.\d+\.\d+):(\d+)$') { $ipw = $matches[1]; $ptw = $matches[2] }
        if ($st -eq 'device') {
            $q = { param($k) ("$(& $Sync.Adb -s $ser shell getprop $k 2>&1)").Trim() }
                        $mk = & $q 'ro.product.marketname'; if (-not $mk) { $mk = & $q 'ro.config.marketing_name' }; $md = & $q 'ro.product.model'
            $nome = if ($mk) { $mk } elseif ($md) { $md } else { $model }; $and = & $q 'ro.build.version.release'; $sn = & $q 'ro.serialno'; if (-not $sn) { $sn = $ser }
            $tp = (Read-TipoAndroid $ser $sn "$mk $md").T; $tv = $tp -eq 'tv' -or ($ser -eq $Sync.TvSerial -and -not ($Sync.TipoFixo -and $Sync.TipoFixo[$sn])); $rel = $tp -eq 'relogio'
            # a pessoa desconectou: se o Android ligou de novo sozinho, derruba e não mostra
            if ($via -eq 'Wi-Fi' -and $Sync.CelDesl -and $Sync.CelDesl.ContainsKey($sn)) { & $Sync.Adb disconnect $ser 2>&1 | Out-Null; return }
            if (-not $tv -and -not $rel) { $nome = Get-NomeModelo $mk $md; if ($nome -eq $md) { $nome = Get-NomeModelo $mk $md (& $Sync.Adb -s $ser shell settings get global device_name 2>&1 | Out-String).Trim() } }
        } elseif ($ser -eq $Sync.TvSerial) { $tv = $true }
        if ($tv) { $tvs++; return }
        if ($vistos[$sn]) { return }; $vistos[$sn] = $true
        if ($st -eq 'device' -and $via -eq 'Wi-Fi' -and -not $ipw) { foreach ($ln in @(& $Sync.Adb mdns services 2>&1)) { if ("$ln" -match '_adb-tls-connect' -and "$ln".Contains(($ser -replace '\._adb-tls-connect.*$', '')) -and "$ln" -match '(\d+\.\d+\.\d+\.\d+):(\d+)') { $ipw = $matches[1]; $ptw = $matches[2]; break } } }
        if ($rel) { [void]$rels.Add(@{ Serial = $ser; Nome = $nome; Mod = $md; Mk = $mk; Via = $(if ($via -eq 'Wi-Fi') { $via } else { 'cabo' }); And = $and; Ok = $true; Sn = $sn; Ip = $ipw; Porta = $ptw }); return }
        @{ Serial = $ser; Nome = $(if ($nome) { $nome } elseif ($st -eq 'unauthorized') { 'Aparelho sem permissão' } else { 'Celular' }); Via = $via; And = $and; Estado = $st; Ok = ($st -eq 'device'); Sn = $sn; Ip = $ipw; Porta = $ptw; Mod = $md; Tipo = $tp }
    })
    Log ("{0} celular(es) ou tablet(s) encontrado(s)." -f $devs.Count)
    Send 'AdbDevs' @{ Devs = $devs; Tvs = $tvs; Rels = @($rels) }
}
$jobPair = {
    $antes = @(& $Sync.Adb devices 2>&1 | ForEach-Object { ("$_" -split '\s')[0] })
    $o = (& $Sync.Adb pair $Arg.Ip $Arg.Code 2>&1 | Out-String).Trim()
    if ($o -notmatch '(?i)successfully paired') {
        $m = if ($o -match '(?i)wrong password|incorrect|failed: protocol') { 'Código errado ou expirou (o código muda cada vez que você abre "Parear com código").' }
             elseif ($o -match '(?i)unable to connect|cannot connect|connection refused|timed out|no route') { 'Não achei o celular nessa porta. Confira se o celular e o PC estão na mesma rede e se a janela "Parear com código" ainda está aberta no celular.' }
             else { "Não pareou: $o" }
        Send 'PairRes' @{ Ok = $false; T = $m }; return }
    Send 'PairRes' @{ Ok = $true; T = '✓ Pareado. Procurando a porta de conexão sozinho...' }
    $ip = ($Arg.Ip -split ':')[0]; $alvo = $null
    for ($i = 0; $i -lt 6 -and -not $alvo; $i++) { Start-Sleep -Seconds 1
        foreach ($ln in @(& $Sync.Adb mdns services 2>&1)) { if ("$ln" -match '_adb-tls-connect' -and "$ln" -match ([regex]::Escape($ip) + ':(\d+)')) { $alvo = "$($ip):$($matches[1])" } } }
    if (-not $alvo) {
        foreach ($ln in @(& $Sync.Adb devices 2>&1)) { if ("$ln" -match '_adb-tls-connect' -and "$ln" -match '\sdevice\s*$' -and ("$ln" -split '\s')[0] -notin $antes) { Send 'ConnRes' @{ Ok = $true; T = '✓ Conectado sozinho pelo Android.' }; Send 'AdbPath' $null; return } }
        Send 'ConnRes' @{ Ok = $false; T = 'Não achei a porta de conexão sozinho. Copie o "Endereço IP e porta" da tela principal da Depuração por Wi-Fi no campo ao lado e clique em Conectar.'; Ip = "$($ip):" }; return }
    $c = (& $Sync.Adb connect $alvo 2>&1 | Out-String).Trim()
    if ($c -match '(?i)connected to|already connected') { Send 'ConnRes' @{ Ok = $true; T = "✓ Conectado em $alvo. Da próxima vez é só abrir a Depuração por Wi-Fi e clicar em Procurar celulares."; Ip = $alvo }; Send 'AdbPath' $null }
    else { Send 'ConnRes' @{ Ok = $false; T = "Não conectou em $($alvo): $c"; Ip = $alvo } }
}
$jobConnect = {
    $c = (& $Sync.Adb connect $Arg 2>&1 | Out-String).Trim()
    if ($c -match '(?i)connected to|already connected') { Send 'ConnRes' @{ Ok = $true; T = "✓ Conectado em $Arg. Da próxima vez é só abrir a Depuração por Wi-Fi e clicar em Procurar celulares." }; Send 'AdbPath' $null }
    else { $m = if ($c -match '(?i)refused|failed to connect|cannot connect|unable') { 'Não conectou. Confira se usou a porta da tela principal da Depuração por Wi-Fi (não a do pareamento) e se ela não desligou (ela desliga quando a tela bloqueia por muito tempo).' } else { "Não conectou: $c" }
        Send 'ConnRes' @{ Ok = $false; T = $m } }
}
$Handlers['PairRes'] = { param($v) if (Receive-RelPar $v) { return }; $tPairRes.Text = $v.T; $tPairRes.Foreground = if ($v.Ok) { Brush '#86EFAC' } else { Brush '#FF99A4' }; $btnPair.IsEnabled = $true }
$Handlers['ConnRes'] = { param($v) if ($v.Ok) { Set-CelDesl '' }; if (Receive-RelCon $v) { return }; if ($v.Ok) { $script:CelEsquecido = @{} }; $tConnRes.Text = $v.T; $tConnRes.Foreground = if ($v.Ok) { Brush '#86EFAC' } else { Brush '#F5B83D' }; if ($v.Ip) { $txtWifiIp.Text = $v.Ip }; $btnConnect.IsEnabled = $true }
$btnAdbProcurar.Add_Click({ if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs } else { Log 'Baixe o ADB primeiro.' } })
function Start-MobVisao { Start-Task 'Visão geral do celular' $jobMobVisao @{ Bk = [string]$script:Cfg.MobBackupDir } }
$cbDev.Add_SelectionChanged({ if ($cbDev.SelectedItem) { $Sync.Serial = $cbDev.SelectedItem.Tag; if ($Sync.Serial) { Start-MobVisao } else { $ugMobVisao.Children.Clear(); $bdMobAvisos.Visibility = 'Collapsed' } } })
function Show-MobDevs($devs, [int]$tvs) {
    $script:MobDevs = @($devs | Where-Object { $_ }); $cbDev.Items.Clear(); $spMobDevs.Children.Clear()
    foreach ($d in $script:MobDevs) { $i = New-Object Windows.Controls.ComboBoxItem; $i.Content = $d.Nome; $i.Tag = $(if ($d.Ok) { $d.Serial } else { $null }); [void]$cbDev.Items.Add($i) }
    $sel = [string]$Sync.Serial; $alvo = @($script:MobDevs | Where-Object { $_.Ok -and $_.Serial -eq $sel }) + @($script:MobDevs | Where-Object { $_.Ok }) | Select-Object -First 1
    foreach ($d in $script:MobDevs) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,4,0,4'; $dp.Tag = $d; if ($d.Ok) { $dp.Cursor = 'Hand'; $dp.ToolTip = "Clique para usar este $(if ($d.Tipo -eq 'tablet') { 'tablet' } else { 'celular' })" }
        $dir = New-Object Windows.Controls.StackPanel; $dir.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($dir, 'Right'); $dir.VerticalAlignment = 'Center'
        $tg = New-Object Windows.Controls.Border; $tg.CornerRadius = 9; $tg.Padding = '9,2'; $tg.VerticalAlignment = 'Center'; $tt = New-Object Windows.Controls.TextBlock; $tt.FontSize = 11.5
        switch ($d.Estado) {
            'device' { $usa = ($alvo -and $d.Serial -eq $alvo.Serial); $tt.Text = $(if ($usa) { '● Em uso' } else { '● Conectado' }); $tt.Foreground = Brush '#86EFAC'; $tg.Background = Brush '#1F2F25' }
            'unauthorized' { $tt.Text = '▲ Toque em PERMITIR no aparelho'; $tt.Foreground = Brush '#F5B83D'; $tg.Background = Brush '#3A2F1A' }
            default { $tt.Text = "▲ $($d.Estado)"; $tt.Foreground = Brush '#F5B83D'; $tg.Background = Brush '#3A2F1A' } }
        $tg.Child = $tt; [void]$dir.Children.Add($tg)
        if (-not $d.Ok) { $bt = New-Object Windows.Controls.Button; $bt.Content = 'Tentar de novo'; $bt.Style = $win.FindResource('Ghost'); $bt.Margin = '8,0,0,0'; $bt.MinHeight = 28; $bt.Padding = '10,2'; $bt.FontSize = 12
            $bt.Add_Click({ if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs } }); [void]$dir.Children.Add($bt) }
        [void]$dp.Children.Add($dir)
        $ic = New-Object Windows.Controls.Border; $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 9; $ic.Margin = '0,0,10,0'; $ic.Background = if ($d.Ok) { Brush $AccentSel } else { Brush '#3A2F1A' }
        $it = New-Object Windows.Controls.TextBlock; $it.Text = [string][char]$(if ($d.Tipo -eq 'tablet') { 0xE70A } else { 0xE8EA }); $it.FontFamily = $win.FindResource('Icons'); $it.HorizontalAlignment = 'Center'; $it.VerticalAlignment = 'Center'; $it.Foreground = if ($d.Ok) { Brush $AccentHex } else { Brush '#F5B83D' }; $ic.Child = $it
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$dp.Children.Add($ic)
        $tx = New-Object Windows.Controls.StackPanel; $tx.VerticalAlignment = 'Center'
        $n = New-Object Windows.Controls.TextBlock; $n.Text = "$($d.Nome)"; $n.FontWeight = 'SemiBold'
        $s2 = New-Object Windows.Controls.TextBlock; $s2.FontSize = 12; $s2.Foreground = Brush '#9A9AA5'; $s2.Text = (@($(if ($d.Mod -and $d.Mod -ne $d.Nome) { $d.Mod }), $d.Via, $(if ($d.Serial -match ':\d+$') { $d.Serial }), $(if ($d.And) { "Android $($d.And)" })) | Where-Object { $_ }) -join ' · '
        [void]$tx.Children.Add($n); [void]$tx.Children.Add($s2); [void]$dp.Children.Add($tx)
        if ($d.Ok) { $dp.Add_MouseLeftButtonUp({ param($s) $cbDev.SelectedIndex = [array]::IndexOf(@($script:MobDevs), $s.Tag); Show-MobDevs $script:MobDevs $script:MobTvs }) }
        [void]$spMobDevs.Children.Add($dp) }
    $script:MobTvs = $tvs
    if (-not $script:MobDevs.Count) { $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Nenhum celular ou tablet. Pelo cabo: ligue a Depuração USB e escolha "Transferência de arquivos". Sem cabo: use os passos abaixo.'; $t.Foreground = Brush '#9A9AA5'; $t.TextWrapping = 'Wrap'; [void]$spMobDevs.Children.Add($t); $Sync.Serial = $null; $ugMobVisao.Children.Clear() }
    $tMobDevsNota.Text = if ($tvs) { 'A TV conectada não aparece aqui: ela fica em Dispositivos Android > TV.' } else { '' }
    if ($alvo) { $ix = [array]::IndexOf(@($script:MobDevs), $alvo); if ($cbDev.SelectedIndex -ne $ix) { $cbDev.SelectedIndex = $ix } } else { $Sync.Serial = $null; $ugMobVisao.Children.Clear() }   # sem celular na lista, não deixa um endereço antigo valendo
    $script:MobAlvo = $alvo; if (-not $alvo) { $script:MobVisaoUlt = $null }
    try { Save-CelSalvos $script:MobDevs; Show-CelSalvos } catch { Log "Celulares salvos: $($_.Exception.Message)" }
    try { Update-MobDevCard } catch {}
}
$jobMobVisao = {
    $b = "$(A shell dumpsys battery)"; $nv = if ($b -match 'level: (\d+)') { [int]$matches[1] } else { $null }; $tp = if ($b -match 'temperature: (\d+)') { [int]$matches[1] / 10 } else { $null }
    $sau = if ($b -match 'health: (\d+)') { @{ 2 = 'Boa'; 3 = 'Superaquecida'; 4 = 'Ruim'; 5 = 'Sobretensão'; 7 = 'Fria' }[[int]$matches[1]] } else { $null }
    $ciclos = $null; foreach ($c in @('/sys/class/power_supply/battery/cycle_count', '/sys/class/power_supply/bms/cycle_count')) { $x = "$(A shell cat $c 2>$null)".Trim(); if ($x -match '^\d+$') { $ciclos = [int]$x; break } }
    function Num($x) { $d = 0.0; if ([double]::TryParse("$x".Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { $d } else { $null } }
    $tot = $null; $av = $null
    foreach ($ln in @("$(A shell df -k /data)" -split "`r?`n")) { $c = @("$ln".Trim() -split '\s+'); if ($c.Count -ge 4 -and (Num $c[1]) -and $null -ne (Num $c[3])) { $tot = (Num $c[1]) * 1KB; $av = (Num $c[3]) * 1KB } }
    $mi = "$(A shell cat /proc/meminfo)"; $mt = if ($mi -match 'MemTotal:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }; $ma = if ($mi -match 'MemAvailable:\s+(\d+)') { [double]$matches[1] * 1KB } else { 0 }
    $mod = "$(A shell getprop ro.product.model)".Trim(); $and = "$(A shell getprop ro.build.version.release)".Trim()
    $fotos = 0; $semBk = $null; $lf = @()
    try { $lf = @("$(A shell 'ls /sdcard/DCIM/Camera')" -split '\s+' | Where-Object { $_ -match '\.(jpg|jpeg|heic|mp4|png)$' }); $fotos = $lf.Count } catch {}
    # fotos da câmera que ainda não estão na pasta do último backup do celular
    if ($Arg -and $Arg.Bk -and (Test-Path -LiteralPath (Join-Path $Arg.Bk 'Camera'))) { $semBk = @($lf | Where-Object { -not (Test-Path -LiteralPath (Join-Path (Join-Path $Arg.Bk 'Camera') $_)) }).Count }
    Send 'MobVisao' @{ Mod = $mod; And = $and; Nv = $nv; Tp = $tp; Sau = $sau; Ciclos = $ciclos; Tot = $tot; Av = $av; Mt = $mt; Ma = $ma; Fotos = $fotos; SemBk = $semBk; TemBk = [bool]($Arg -and $Arg.Bk) }
}
$Handlers['MobVisao'] = { param($v)
    $script:MobVisaoUlt = $v
    try { Show-MobAvisos } catch {}
    if ($Sync.Serial -and $script:MobAvisosFeito -ne $Sync.Serial) { $script:MobAvisosFeito = $Sync.Serial; Start-MobAvisos }
    $ugMobVisao.Children.Clear()
    try { Update-MobDevCard } catch {}
    # Backup: parte das fotos da câmera que já está na pasta de backup
    $bkPct = $null; if ($v.TemBk -and $v.Fotos) { $bkPct = [int][Math]::Round(100 * ($v.Fotos - [int]$v.SemBk) / [double]$v.Fotos) } elseif ($v.Fotos) { $bkPct = 0 }
    $batOk = (-not $v.Sau -or $v.Sau -eq 'Boa') -and -not ($v.Tp -ge 42)
    $it = @(
        @{ Ic = 'icCel'; T = 'Seu dispositivo'; V = "Android $($v.And)"; S = $(if ($batOk) { '● Conectado' } else { "▲ bateria: $(@($(if ($v.Sau) { "saúde $($v.Sau.ToLower())" }), $(if ($v.Tp) { "$($v.Tp) °C" }) | Where-Object { $_ }) -join ' · ')" }); Cor = $(if ($batOk) { '#6CCB5F' } else { '#F5B83D' }); A = $null; Tip = "$($v.Mod)$(if ($null -ne $v.Nv) { " · bateria $($v.Nv)%" })$(if ($v.Ciclos) { " · $($v.Ciclos) ciclos" })" },
        @{ Ic = 'icBackup'; T = 'Backup'; V = $(if ($null -ne $bkPct) { "$bkPct%" } else { '—' }); S = $(if (-not $v.Fotos) { 'Sem fotos na câmera' } elseif (-not $v.TemBk) { 'Nenhum backup feito ainda' } else { "$($v.Fotos - [int]$v.SemBk) de $($v.Fotos) fotos no PC" }); Barra = $bkPct; A = 'Backup' },
        @{ Ic = 'icDisco'; T = 'Armazenamento'; V = $(if ($v.Tot) { "$(Fmt $v.Av) livres" } else { '—' }); S = $(if ($v.Tot) { "de $(Fmt $v.Tot)" } else { '' }); Ok = (-not $v.Tot -or $v.Av / $v.Tot -ge 0.12); Anel = $(if ($v.Tot) { 100 * ($v.Tot - $v.Av) / [double]$v.Tot } else { $null }); A = 'Limpeza' },
        @{ Ic = 'icFotos'; T = 'Fotos na câmera'; V = "$($v.Fotos)"; S = $(if ($null -ne $v.SemBk) { "Backup: $($v.SemBk) fotos novas" } else { 'Backup copia só as novas' }); Seta = $true; A = 'Backup' })
    foreach ($i in $it) {
        $bd = New-Object Windows.Controls.Border; $bd.Style = $win.FindResource('Card'); $bd.Padding = '16,14'
        if ($i.Tip) { $bd.ToolTip = $i.Tip }
        if ($i.A) { $bd.Cursor = 'Hand'; $bd.Tag = $i.A; $bd.Add_MouseLeftButtonUp({ param($s) if ($s.Tag -eq 'Limpeza') { Set-SubAba $wpMobAbas 'Diagnóstico e limpeza' } else { Set-SubAba $wpMobAbas 'Backup' } }) }
        $dp = New-Object Windows.Controls.DockPanel; $dp.LastChildFill = $true
        $ic = New-ImgTile $i.Ic 58 58; $ic.Margin = '0,0,14,0'; $ic.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$dp.Children.Add($ic)
        if ($null -ne $i.Anel) { $an = New-Anel $i.Anel 56 $(if ($i.Ok) { $AccentHex } else { '#F5B83D' }); $an.Margin = '8,0,0,0'; $an.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($an, 'Right'); [void]$dp.Children.Add($an) }
        if ($i.Seta) { $se = New-Object Windows.Controls.TextBlock; $se.Text = [string][char]0xE76C; $se.FontFamily = $win.FindResource('Icons'); $se.VerticalAlignment = 'Center'; $se.Margin = '8,0,0,0'; [Windows.Controls.DockPanel]::SetDock($se, 'Right'); [void]$dp.Children.Add($se) }
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $i.T; $a.FontSize = 12.5; $a.Foreground = Brush '#9A9AA5'; $a.TextTrimming = 'CharacterEllipsis'
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $(if ($i.Ok -eq $false) { '▲ ' } else { '' }) + $i.V; $b.FontSize = 19; $b.FontWeight = 'SemiBold'; $b.TextTrimming = 'CharacterEllipsis'; if ($i.Ok -eq $false) { $b.Foreground = Brush '#F5B83D' }
        [void]$sp.Children.Add($a); [void]$sp.Children.Add($b)
        if ($null -ne $i.Barra) { $pb = New-Object Windows.Controls.ProgressBar; $pb.Minimum = 0; $pb.Maximum = 100; $pb.Value = $i.Barra; $pb.Height = 5; $pb.Margin = '0,5,0,3'; [void]$sp.Children.Add($pb) }
        $c = New-Object Windows.Controls.TextBlock; $c.Text = $i.S; $c.FontSize = 12; $c.Foreground = $(if ($i.Cor) { Brush $i.Cor } else { Brush '#9A9AA5' }); $c.TextTrimming = 'CharacterEllipsis'
        [void]$sp.Children.Add($c); [void]$dp.Children.Add($sp)
        $bd.Child = $dp; [void]$ugMobVisao.Children.Add($bd) }
}
# ---------------------------------------------------------------- Avisos do celular: mídias repetidas, apps sem uso, fotos sem backup
$jobMobAvisos = {
    $r = @{ Dup = $null; Apps = $null }
    # 1) mídias repetidas: mesmo tamanho e mesmo conteúdo (md5) em Câmera, Imagens, Download, Filmes e WhatsApp
    try {
        $raw = A shell "find /sdcard/DCIM /sdcard/Pictures /sdcard/Download /sdcard/Movies /sdcard/Android/media/com.whatsapp/WhatsApp/Media -type f -size +50k -exec stat -c '%s|%n' {} + 2>/dev/null"
        $porTam = @{}
        foreach ($ln in ($raw -split "`r?`n")) { if ($ln -match '^(\d+)\|(/.+)$' -and $matches[2] -notmatch '/\.') { $t = [double]$matches[1]; if (-not $porTam[$t]) { $porTam[$t] = New-Object System.Collections.ArrayList }; [void]$porTam[$t].Add($matches[2].Trim()) } }
        $cand = New-Object System.Collections.ArrayList
        foreach ($k in $porTam.Keys) { if ($porTam[$k].Count -gt 1) { foreach ($p in $porTam[$k]) { [void]$cand.Add(@($k, $p)) } } }
        $cand = @($cand | Sort-Object { $_[0] } -Descending | Select-Object -First 400)
        $md5 = @{}
        for ($i = 0; $i -lt $cand.Count; $i += 30) {
            $lote = @($cand[$i..([math]::Min($cand.Count, $i + 30) - 1)])
            $cmd = 'md5sum ' + ((@($lote | ForEach-Object { "'" + ($_[1] -replace "'", "'\''") + "'" })) -join ' ')
            foreach ($ln in ((A shell $cmd) -split "`r?`n")) { if ($ln -match '^([0-9a-f]{32})\s+(/.+)$') { $md5[$matches[2].Trim()] = $matches[1] } }
        }
        $grupos = @{}
        foreach ($c in $cand) { $h = $md5[$c[1]]; if (-not $h) { continue }; $ch = "$h|$($c[0])"; if (-not $grupos[$ch]) { $grupos[$ch] = New-Object System.Collections.ArrayList }; [void]$grupos[$ch].Add($c[1]) }
        $lista = New-Object System.Collections.ArrayList; $copias = 0; $bytes = 0.0
        foreach ($k in $grupos.Keys) {
            $g = @($grupos[$k]); if ($g.Count -lt 2) { continue }
            # fica a da câmera (ou o caminho mais curto); as outras são cópias
            $manter = @($g | Sort-Object { if ($_ -like '/sdcard/DCIM/Camera/*') { 0 } else { 1 } }, { $_.Length }) | Select-Object -First 1
            $out = @($g | Where-Object { $_ -ne $manter }); $tam = [double]($k -split '\|')[1]
            $copias += $out.Count; $bytes += $tam * $out.Count
            [void]$lista.Add(@{ Manter = $manter; Copias = $out; Tam = $tam })
        }
        $r.Dup = @{ Copias = $copias; Bytes = $bytes; Lista = @($lista | Sort-Object { $_.Tam * $_.Copias.Count } -Descending) }
    } catch { $r.Dup = $null }
    # 2) apps sem uso: apps instalados por você que não abrem há mais de 60 dias (pelo histórico de uso do Android)
    try {
        $pkgs = @(((A shell 'pm list packages -3') -split "`r?`n") | Where-Object { $_ -match '^package:' } | ForEach-Object { ($_ -replace '^package:', '').Trim() } | Where-Object { $_ })
        $ime = ("$(A shell 'settings get secure default_input_method')" -split '/')[0].Trim()
        $ult = @{}
        foreach ($ln in ((A shell "dumpsys usagestats | grep lastTimeUsed") -split "`r?`n")) {
            if ($ln -match 'package=(\S+).*?lastTimeUsed="([^"]+)"') {
                $d = [datetime]::MinValue; if ([datetime]::TryParseExact($matches[2], 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$d)) { if (-not $ult.ContainsKey($matches[1]) -or $d -gt $ult[$matches[1]]) { $ult[$matches[1]] = $d } }
            }
        }
        $tam = @{}
        try {
            $ds = A shell 'dumpsys diskstats'
            $nm = if ($ds -match 'Package Names: (\[.*?\])') { @(($matches[1] | ConvertFrom-Json)) } else { @() }
            $as = if ($ds -match 'App Sizes: (\[.*?\])') { @(($matches[1] | ConvertFrom-Json)) } else { @() }
            $dd = if ($ds -match 'App Data Sizes: (\[.*?\])') { @(($matches[1] | ConvertFrom-Json)) } else { @() }
            for ($i = 0; $i -lt $nm.Count; $i++) { $tam[$nm[$i]] = [double]$(if ($i -lt $as.Count) { $as[$i] } else { 0 }) + [double]$(if ($i -lt $dd.Count) { $dd[$i] } else { 0 }) }
        } catch {}
        $lim = (Get-Date).AddDays(-60); $sem = New-Object System.Collections.ArrayList
        if ($ult.Count) {
            foreach ($p in $pkgs) {
                if ($p -eq $ime -or $p -match 'keyboard|inputmethod|launcher|\.ime') { continue }
                $u = $ult[$p]
                if (-not $u -or $u.Year -lt 2000 -or $u -lt $lim) { [void]$sem.Add(@{ Pkg = $p; Dias = $(if ($u -and $u.Year -ge 2000) { [int]((Get-Date) - $u).TotalDays } else { $null }); Tam = [double]$tam[$p] }) }
            }
        }
        $r.Apps = @($sem | Sort-Object { $_.Tam } -Descending)
    } catch { $r.Apps = $null }
    Send 'MobAvisos' $r
}
function Start-MobAvisos {
    if (-not $Sync.Serial) { return }
    if (Test-MobAbaGeral) { $bdMobAvisos.Visibility = 'Visible' }; $tMobAvisosTit.Text = "Avisos do $(Get-MobTipo) · procurando..."
    Start-Task 'Avisos do celular (repetidas e apps sem uso)' $jobMobAvisos
}
$btnMobAvisosDeNovo.Add_Click({ Start-MobAvisos })
$Handlers['MobAvisos'] = { param($v) $script:MobAvisos = $v; Show-MobAvisos }
# nome amigável do app pelo pacote (com.whatsapp -> Whatsapp, com.zhiliaoapp.musically -> Musically)
function Get-NomePacote([string]$p) { if ($script:AppNomes -and $script:AppNomes[$p]) { $c = ($script:AppNomes[$p] -split ' [-–:|] ')[0].Trim(); if ($c.Length -ge 2) { return $c } } $s = @(@($p -split '\.') | Where-Object { $_ -notin @('com', 'br', 'android', 'app', 'apps', 'mobile', 'org', 'net') }); $n = if ($s) { $s[-1] } else { $p }; (Get-Culture).TextInfo.ToTitleCase("$n".ToLower()) }
function Show-MobAvisos {
    $spMobAvisos.Children.Clear(); $n = 0
    $add = {
        param([string]$ic, [string]$txt, [string]$sub, [string]$bt, [scriptblock]$ac)
        $lin = New-Object Windows.Controls.Border; $lin.Background = Brush '#1E1E22'; $lin.BorderBrush = Brush '#26262C'; $lin.BorderThickness = 1; $lin.CornerRadius = 12; $lin.Padding = '12,10'; $lin.Margin = '0,0,0,8'
        $dp = New-Object Windows.Controls.DockPanel; $lin.Child = $dp
        if ($bt) { $b = New-Object Windows.Controls.Button; $b.Content = $bt; $b.MinWidth = 120; if ($spMobAvisos.Children.Count) { $b.Style = $win.FindResource('Ghost') }; $b.Margin = '10,0,0,0'; $b.VerticalAlignment = 'Center'; $b.Tag = $ac; $b.Add_Click({ param($x) try { & $x.Tag } catch { Write-ErroTela 'Avisos do celular' $_ } }); [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [void]$dp.Children.Add($b) }
        $sp = New-Object Windows.Controls.StackPanel
        $sp.VerticalAlignment = 'Center'
        $icb = New-Object Windows.Controls.Border; $icb.Width = 46; $icb.Height = 42; $icb.CornerRadius = 10; $icb.Margin = '0,0,14,0'; $icb.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($icb, 'Left')
        if ($ic -like 'img:*') { $icb.Child = New-ImgTile ($ic.Substring(4)) 46 42 }
        else { $icb.Background = Brush '#2C2C32'; $gt = New-Object Windows.Controls.TextBlock; $gt.Text = $ic; $gt.FontSize = 18; $gt.HorizontalAlignment = 'Center'; $gt.VerticalAlignment = 'Center'; $icb.Child = $gt }
        [void]$dp.Children.Add($icb)
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $txt; $t1.TextWrapping = 'Wrap'; $t1.FontWeight = 'SemiBold'; $t1.FontSize = 14.5
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.TextWrapping = 'Wrap'; $t2.FontSize = 12; $t2.Foreground = Brush '#9A9AA5'
        [void]$sp.Children.Add($t1); if ($sub) { [void]$sp.Children.Add($t2) }; [void]$dp.Children.Add($sp); [void]$spMobAvisos.Children.Add($lin)
    }
    $vv = $script:MobVisaoUlt
    if ($vv) {
        if (-not $vv.TemBk -and $vv.Fotos) { & $add 'img:avCam' "$($vv.Fotos) fotos e vídeos na câmera e nenhum backup feito pelo ROdin" 'O backup copia só as novas a cada vez.' 'Fazer backup' { Set-SubAba $wpMobAbas 'Backup' }; $n++ }
        elseif ($vv.SemBk -gt 0) { & $add 'img:avCam' "$($vv.SemBk) fotos e vídeos sem backup" "Comparado com a pasta $($script:Cfg.MobBackupDir)" 'Fazer backup' { Set-SubAba $wpMobAbas 'Backup' }; $n++ }
    }
    $av = $script:MobAvisos
    if ($av -and $av.Dup -and $av.Dup.Copias -gt 0) {
        & $add ([string][char]0x29C9) "$($av.Dup.Copias) mídias repetidas ocupando $(Fmt $av.Dup.Bytes)" 'Mesmo arquivo em mais de um lugar (ex.: foto da câmera e a mesma no WhatsApp ou em Download). Fica sempre uma cópia.' 'Ver e apagar cópias' { Show-MobRepetidas }; $n++
    }
    if ($av -and $av.Apps -and @($av.Apps).Count) {
        $tt = 0.0; foreach ($a in $av.Apps) { $tt += $a.Tam }
        $nomes = (@($av.Apps | Select-Object -First 4 | ForEach-Object { Get-NomePacote $_.Pkg }) -join ', ')
        & $add 'img:avDisco' "$(@($av.Apps).Count) apps sem uso há mais de 60 dias$(if ($tt -gt 0) { " · $(Fmt $tt)" })" "$nomes$(if (@($av.Apps).Count -gt 4) { '...' })" 'Ver apps' { Show-MobAppsSemUso }; $n++
    }
    if ($av -and -not $n) { & $add ([string][char]0x2713) 'Nada para resolver por aqui.' 'Sem mídias repetidas, sem apps esquecidos e com as fotos no backup.' $null $null }
    if ($av) { $tMobAvisosTit.Text = if ($n) { "Avisos do $(Get-MobTipo) · $n" } else { "Avisos do $(Get-MobTipo)" } }
    if (Test-MobAbaGeral) { $bdMobAvisos.Visibility = 'Visible' }
}
# o cartão de avisos só aparece na sub-aba Visão geral
function Test-MobAbaGeral { $a = [string]$script:Cfg.AbaMobile; (-not $a) -or $a -eq 'Visão geral' }
# >>> mob-repetidas
# Um comando por cópia: no aparelho, só apaga se o original ainda existe, é outro arquivo e tem o mesmo conteúdo agora. Escreve ROK quando apagou
function Get-MobApagarCmd([string]$Manter, [string]$Copia) {
    $m, $c = @($Manter, $Copia | ForEach-Object { "'" + ($_ -replace "'", "'\''") + "'" })
    "if [ -f $m ] && [ -f $c ] && ! [ $m -ef $c ] && cmp -s $m $c; then rm -f $c; [ -e $c ] || echo ROK; fi"
}
# >>> mob-repetidas-fim
# Lista das cópias repetidas, com opção de apagar (fica sempre um arquivo de cada)
function Show-MobRepetidas {
    $d = $script:MobAvisos.Dup; if (-not $d) { return }
    $linhas = @($d.Lista | Select-Object -First 25 | ForEach-Object { "• $(Split-Path $_.Manter -Leaf)  ($(Fmt $_.Tam))`n   fica: $($_.Manter)`n   cópia: $((@($_.Copias) | ForEach-Object { $_ -replace '^/sdcard/', '' }) -join ' | ')" })
    $txt = ($linhas -join "`n") + $(if (@($d.Lista).Count -gt 25) { "`n... e mais $(@($d.Lista).Count - 25) grupos." } else { '' })
    if (-not (Confirm "$txt`n`nApagar as $($d.Copias) cópias e liberar $(Fmt $d.Bytes)? O original de cada uma fica no celular. Isso não tem como desfazer." -Titulo 'Mídias repetidas no celular' -Botao 'Apagar cópias' -Perigo)) { return }
    $todas = @(foreach ($g in @($d.Lista)) { foreach ($c in @($g.Copias)) { Get-MobApagarCmd $g.Manter $c } })
    Start-Task 'Apagar mídias repetidas do celular' {
        $ok = 0
        for ($i = 0; $i -lt $Arg.Count; $i += 10) {
            $lote = @($Arg[$i..([math]::Min($Arg.Count, $i + 10) - 1)])
            $ok += [regex]::Matches((A shell ($lote -join '; ')), '(?m)^ROK\s*$').Count
        }
        Log "Mídias repetidas: $ok cópia(s) apagada(s) do celular.$(if ($ok -lt $Arg.Count) { " $($Arg.Count - $ok) ficaram, porque o original mudou ou não deu para conferir." })"
        Send 'MobAvisosRefazer' $null
    } $todas
}
$Handlers['MobAvisosRefazer'] = { param($v) Start-MobAvisos }
# fim: Celular

# ROdin - Programas: instalar, atualizar, desinstalar e reparo.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= PROGRAMAS (winget)
$Apps = [ordered]@{
    'Jogos e comunicação' = [ordered]@{ 'Steam' = 'Valve.Steam'; 'Battle.net' = 'Blizzard.BattleNet'; 'Epic Games' = 'EpicGames.EpicGamesLauncher'; 'EA app' = 'ElectronicArts.EADesktop'; 'Ubisoft Connect' = 'Ubisoft.Connect'; 'Discord' = 'Discord.Discord' }
    'Hardware e monitoramento' = [ordered]@{ 'HWiNFO' = 'REALiX.HWiNFO'; 'MSI Afterburner' = 'Guru3D.Afterburner'; 'CPU-Z' = 'CPUID.CPU-Z'; 'GPU-Z' = 'TechPowerUp.GPU-Z'; 'CrystalDiskInfo' = 'CrystalDewWorld.CrystalDiskInfo'; 'CrystalDiskMark' = 'CrystalDewWorld.CrystalDiskMark' }
    'Navegadores' = [ordered]@{ 'Google Chrome' = 'Google.Chrome'; 'Firefox' = 'Mozilla.Firefox'; 'Brave' = 'Brave.Brave'; 'Opera GX' = 'Opera.OperaGX'; 'Microsoft Edge' = 'Microsoft.Edge'; 'Opera' = 'Opera.Opera'; 'Vivaldi' = 'Vivaldi.Vivaldi' }
    'Mensagens' = [ordered]@{ 'WhatsApp' = '9NKSQGP7F2NH'; 'Telegram' = 'Telegram.TelegramDesktop'; 'Zoom' = 'Zoom.Zoom'; 'Teams' = 'Microsoft.Teams'; 'Slack' = 'SlackTechnologies.Slack'; 'Thunderbird (e-mail)' = 'Mozilla.Thunderbird' }
    'Mídia' = [ordered]@{ 'VLC' = 'VideoLAN.VLC'; 'Spotify' = 'Spotify.Spotify'; 'OBS Studio' = 'OBSProject.OBSStudio'; 'K-Lite Codecs' = 'CodecGuide.K-LiteCodecPack.Standard'; 'HandBrake' = 'HandBrake.HandBrake'; 'Audacity' = 'Audacity.Audacity'; 'AIMP' = 'AIMP.AIMP'; 'foobar2000' = 'PeterPawlowski.foobar2000'; 'MusicBee' = 'MusicBee.MusicBee'; 'Winamp' = 'Winamp.Winamp'; 'MediaMonkey' = 'VentisMedia.MediaMonkey.2024'; 'iTunes' = 'Apple.iTunes' }
    'Imagem e 3D' = [ordered]@{ 'Paint.NET' = 'dotPDN.PaintDotNet'; 'GIMP' = 'GIMP.GIMP.3'; 'Krita' = 'KDE.Krita'; 'Inkscape' = 'Inkscape.Inkscape'; 'Blender' = 'BlenderFoundation.Blender'; 'Greenshot' = 'Greenshot.Greenshot'; 'IrfanView' = 'IrfanSkiljan.IrfanView'; 'XnView' = 'XnSoft.XnView.Classic'; 'FastStone Viewer' = 'FastStone.Viewer'; 'Bambu Studio (impressão 3D)' = 'Bambulab.Bambustudio'; 'UltiMaker Cura (impressão 3D)' = 'Ultimaker.Cura' }
    'Utilitários' = [ordered]@{ '7-Zip' = '7zip.7zip'; 'WinRAR' = 'RARLab.WinRAR'; 'PeaZip' = 'Giorgiotani.Peazip'; 'Everything (busca)' = 'voidtools.Everything'; 'PowerToys' = 'Microsoft.PowerToys'; 'ShareX' = 'ShareX.ShareX'; 'Notepad++' = 'Notepad++.Notepad++'; 'Speedtest CLI (Ookla)' = 'Ookla.Speedtest.CLI'; 'Revo Uninstaller' = 'RevoUninstaller.RevoUninstaller'; 'WizTree' = 'AntibodySoftware.WizTree'; 'WinDirStat' = 'WinDirStat.WinDirStat'; 'TeraCopy' = 'CodeSector.TeraCopy'; 'Open-Shell (menu clássico)' = 'Open-Shell.Open-Shell-Menu' }
    'Acesso remoto e VPN' = [ordered]@{ 'AnyDesk' = 'AnyDesk.AnyDesk'; 'TeamViewer' = 'TeamViewer.TeamViewer'; 'RustDesk' = 'RustDesk.RustDesk'; 'Windows App (acesso remoto)' = '9N1F85V9T8BN'; 'Tailscale' = 'tailscale.tailscale'; 'WireGuard' = 'WireGuard.WireGuard'; 'Advanced IP Scanner' = 'Famatech.AdvancedIPScanner' }
    'Senhas e segurança' = [ordered]@{ 'Bitwarden' = 'Bitwarden.Bitwarden'; 'KeePassXC' = 'KeePassXCTeam.KeePassXC'; 'KeePass 2' = 'DominikReichl.KeePass'; '1Password' = 'AgileBits.1Password'; 'Malwarebytes (scanner extra)' = 'Malwarebytes.Malwarebytes' }
    'Nuvem e arquivos' = [ordered]@{ 'Google Drive' = 'Google.GoogleDrive'; 'OneDrive' = 'Microsoft.OneDrive'; 'Dropbox' = 'Dropbox.Dropbox'; 'qBittorrent' = 'qBittorrent.qBittorrent' }
    'IA e produtividade' = [ordered]@{ 'Claude' = 'Anthropic.Claude'; 'ChatGPT' = '9NT1R1C2HH7J'; 'Grammarly' = 'Grammarly.Grammarly.ForWindows'; 'Evernote' = 'Evernote.Evernote'; 'Google Earth Pro' = 'Google.EarthPro'; 'NVDA (leitor de tela)' = 'NVAccess.NVDA' }
    'Celular' = [ordered]@{ 'scrcpy (espelhar Android)' = 'Genymobile.scrcpy'; 'Android Platform Tools (ADB)' = 'Google.PlatformTools' }
    'Essenciais para jogos' = [ordered]@{ 'Visual C++ 2015-2022' = 'Microsoft.VCRedist.2015+.x64'; 'Visual C++ 2015-2022 (32 bits)' = 'Microsoft.VCRedist.2015+.x86'; 'DirectX (runtime)' = 'Microsoft.DirectX'; '.NET Desktop 8' = 'Microsoft.DotNet.DesktopRuntime.8'; '.NET Desktop 9' = 'Microsoft.DotNet.DesktopRuntime.9'; '.NET Desktop 10' = 'Microsoft.DotNet.DesktopRuntime.10'; 'Java 21 (Minecraft e outros)' = 'EclipseAdoptium.Temurin.21.JRE' }
    'Office e documentos' = [ordered]@{ 'Microsoft 365 (Word, Excel, PowerPoint)' = 'Microsoft.Office'; 'LibreOffice (grátis)' = 'TheDocumentFoundation.LibreOffice'; 'ONLYOFFICE (grátis)' = 'ONLYOFFICE.DesktopEditors'; 'WPS Office (grátis)' = 'Kingsoft.WPSOffice'; 'Adobe Reader' = 'Adobe.Acrobat.Reader.64-bit'; 'SumatraPDF (leve)' = 'SumatraPDF.SumatraPDF'; 'Foxit Reader' = 'Foxit.FoxitReader'; 'PDF24 Creator' = 'geek.PDF24Creator' }
    'Trabalho e programação' = [ordered]@{ 'VS Code' = 'Microsoft.VisualStudioCode'; 'Cursor' = 'Anysphere.Cursor'; 'Python 3.12' = 'Python.Python.3.12'; 'Git' = 'Git.Git'; 'GitHub Desktop' = 'GitHub.GitHubDesktop'; 'Node.js LTS' = 'OpenJS.NodeJS.LTS' }
    'Avançado' = [ordered]@{
        'Visual C++ 2013 (64 bits)' = 'Microsoft.VCRedist.2013.x64'; 'Visual C++ 2013 (32 bits)' = 'Microsoft.VCRedist.2013.x86'
        'Visual C++ 2012 (64 bits)' = 'Microsoft.VCRedist.2012.x64'; 'Visual C++ 2012 (32 bits)' = 'Microsoft.VCRedist.2012.x86'
        'Visual C++ 2010 (64 bits)' = 'Microsoft.VCRedist.2010.x64'; 'Visual C++ 2010 (32 bits)' = 'Microsoft.VCRedist.2010.x86'
        'Visual C++ 2008 (64 bits)' = 'Microsoft.VCRedist.2008.x64'; 'Visual C++ 2008 (32 bits)' = 'Microsoft.VCRedist.2008.x86'
        'Visual C++ 2005 (64 bits)' = 'Microsoft.VCRedist.2005.x64'; 'Visual C++ 2005 (32 bits)' = 'Microsoft.VCRedist.2005.x86'
        'ASP.NET Core 8' = 'Microsoft.DotNet.AspNetCore.8'; 'ASP.NET Core 9' = 'Microsoft.DotNet.AspNetCore.9'; 'ASP.NET Core 10' = 'Microsoft.DotNet.AspNetCore.10'; 'VSTO Runtime (Office)' = 'Microsoft.VSTOR'
        'Java 8 (Temurin JRE)' = 'EclipseAdoptium.Temurin.8.JRE'; 'Java 11 (Temurin JRE)' = 'EclipseAdoptium.Temurin.11.JRE'; 'Java 17 (Temurin JRE)' = 'EclipseAdoptium.Temurin.17.JRE'; 'Java 25 (Temurin JRE)' = 'EclipseAdoptium.Temurin.25.JRE'
        'JDK 17 (Temurin)' = 'EclipseAdoptium.Temurin.17.JDK'; 'JDK 21 (Temurin)' = 'EclipseAdoptium.Temurin.21.JDK'; 'JDK 25 (Temurin)' = 'EclipseAdoptium.Temurin.25.JDK'
        'JDK 8 (Corretto)' = 'Amazon.Corretto.8.JDK'; 'JDK 11 (Corretto)' = 'Amazon.Corretto.11.JDK'; 'JDK 17 (Corretto)' = 'Amazon.Corretto.17.JDK'; 'JDK 21 (Corretto)' = 'Amazon.Corretto.21.JDK'; 'JDK 25 (Corretto)' = 'Amazon.Corretto.25.JDK'
        'Docker Desktop' = 'Docker.DockerDesktop'; 'Sublime Text 4' = 'SublimeHQ.SublimeText.4'; 'FileZilla' = 'TimKosse.FileZilla.Client'; 'WinSCP' = 'WinSCP.WinSCP'; 'PuTTY' = 'PuTTY.PuTTY'; 'WinMerge' = 'WinMerge.WinMerge'; 'Eclipse' = 'EclipseFoundation.EclipseIDEforJavaDevelopers'
        'Wireshark' = 'WiresharkFoundation.Wireshark'; 'TightVNC' = 'GlavSoft.TightVNC'; 'UltraVNC' = 'uvncbvba.UltraVnc'; 'Ghostscript' = 'ArtifexSoftware.GhostScript'
    }
}
# Categorias que aparecem recolhidas (botão "Mostrar avançados")
$AppsOcultas = @('Avançado')
$AppSites = @{
    'Valve.Steam' = 'steampowered.com'; 'Blizzard.BattleNet' = 'battle.net'; 'EpicGames.EpicGamesLauncher' = 'epicgames.com'; 'ElectronicArts.EADesktop' = 'ea.com'
    'Ubisoft.Connect' = 'ubisoft.com'; 'Discord.Discord' = 'discord.com'; 'REALiX.HWiNFO' = 'hwinfo.com'; 'Guru3D.Afterburner' = 'msi.com'; 'CPUID.CPU-Z' = 'cpuid.com'
    'TechPowerUp.GPU-Z' = 'techpowerup.com'; 'CrystalDewWorld.CrystalDiskInfo' = 'crystalmark.info'; 'CrystalDewWorld.CrystalDiskMark' = 'crystalmark.info'
    'Google.Chrome' = 'https://www.google.com/chrome/'; 'Mozilla.Firefox' = 'firefox.com'; 'Brave.Brave' = 'brave.com'; 'Opera.OperaGX' = 'opera.com'
    '7zip.7zip' = '7-zip.org'; 'RARLab.WinRAR' = 'win-rar.com'; 'voidtools.Everything' = 'voidtools.com'; 'Microsoft.PowerToys' = 'https://learn.microsoft.com/windows/powertoys/'
    'ShareX.ShareX' = 'getsharex.com'; 'AnyDesk.AnyDesk' = 'anydesk.com'; 'Notepad++.Notepad++' = 'notepad-plus-plus.org'; 'VideoLAN.VLC' = 'videolan.org'
    'Spotify.Spotify' = 'spotify.com'; 'OBSProject.OBSStudio' = 'obsproject.com'; 'Telegram.TelegramDesktop' = 'telegram.org'; 'Genymobile.scrcpy' = 'github.com'
    'Google.PlatformTools' = 'developer.android.com'; 'Microsoft.VCRedist.2015+.x64' = 'visualstudio.microsoft.com'; 'Microsoft.DirectX' = 'microsoft.com'
    'Microsoft.DotNet.DesktopRuntime.8' = 'dotnet.microsoft.com'; 'Microsoft.Office' = 'microsoft365.com'; 'TheDocumentFoundation.LibreOffice' = 'libreoffice.org'
    'ONLYOFFICE.DesktopEditors' = 'onlyoffice.com'; 'Kingsoft.WPSOffice' = 'wps.com'; 'Adobe.Acrobat.Reader.64-bit' = 'adobe.com'
    'Microsoft.VisualStudioCode' = 'code.visualstudio.com'; 'Python.Python.3.12' = 'python.org'; 'Git.Git' = 'git-scm.com'; 'Ookla.Speedtest.CLI' = 'speedtest.net'
    'Microsoft.Edge' = 'microsoft.com/edge'; 'Opera.Opera' = 'opera.com'; 'Vivaldi.Vivaldi' = 'vivaldi.com'; '9NKSQGP7F2NH' = 'whatsapp.com'; 'Zoom.Zoom' = 'zoom.us'
    'Microsoft.Teams' = 'teams.microsoft.com'; 'SlackTechnologies.Slack' = 'slack.com'; 'Mozilla.Thunderbird' = 'thunderbird.net'; 'CodecGuide.K-LiteCodecPack.Standard' = 'codecguide.com'
    'HandBrake.HandBrake' = 'handbrake.fr'; 'Audacity.Audacity' = 'audacityteam.org'; 'AIMP.AIMP' = 'aimp.ru'; 'PeterPawlowski.foobar2000' = 'foobar2000.org'; 'MusicBee.MusicBee' = 'getmusicbee.com'
    'Winamp.Winamp' = 'winamp.com'; 'VentisMedia.MediaMonkey.2024' = 'mediamonkey.com'; 'Apple.iTunes' = 'apple.com'; 'dotPDN.PaintDotNet' = 'getpaint.net'; 'GIMP.GIMP.3' = 'gimp.org'
    'KDE.Krita' = 'krita.org'; 'Inkscape.Inkscape' = 'inkscape.org'; 'BlenderFoundation.Blender' = 'blender.org'; 'Greenshot.Greenshot' = 'getgreenshot.org'; 'IrfanSkiljan.IrfanView' = 'irfanview.com'
    'XnSoft.XnView.Classic' = 'xnview.com'; 'FastStone.Viewer' = 'faststone.org'; 'Bambulab.Bambustudio' = 'bambulab.com'; 'Ultimaker.Cura' = 'ultimaker.com'; 'Giorgiotani.Peazip' = 'peazip.github.io'
    'RevoUninstaller.RevoUninstaller' = 'revouninstaller.com'; 'AntibodySoftware.WizTree' = 'diskanalyzer.com'; 'WinDirStat.WinDirStat' = 'windirstat.net'; 'CodeSector.TeraCopy' = 'codesector.com'
    'Open-Shell.Open-Shell-Menu' = 'open-shell.github.io'; 'TeamViewer.TeamViewer' = 'teamviewer.com'; 'RustDesk.RustDesk' = 'rustdesk.com'; '9N1F85V9T8BN' = 'microsoft.com'; 'tailscale.tailscale' = 'tailscale.com'
    'WireGuard.WireGuard' = 'wireguard.com'; 'Famatech.AdvancedIPScanner' = 'advanced-ip-scanner.com'; 'Bitwarden.Bitwarden' = 'bitwarden.com'; 'KeePassXCTeam.KeePassXC' = 'keepassxc.org'
    'DominikReichl.KeePass' = 'keepass.info'; 'AgileBits.1Password' = '1password.com'; 'Malwarebytes.Malwarebytes' = 'malwarebytes.com'; 'Google.GoogleDrive' = 'drive.google.com'
    'Microsoft.OneDrive' = 'onedrive.live.com'; 'Dropbox.Dropbox' = 'dropbox.com'; 'qBittorrent.qBittorrent' = 'qbittorrent.org'; 'Anthropic.Claude' = 'claude.ai'; '9NT1R1C2HH7J' = 'chatgpt.com'
    'Grammarly.Grammarly.ForWindows' = 'grammarly.com'; 'Evernote.Evernote' = 'evernote.com'; 'Google.EarthPro' = 'earth.google.com'; 'NVAccess.NVDA' = 'nvaccess.org'
    'Microsoft.VCRedist.2015+.x86' = 'visualstudio.microsoft.com'; 'Microsoft.DotNet.DesktopRuntime.9' = 'dotnet.microsoft.com'; 'Microsoft.DotNet.DesktopRuntime.10' = 'dotnet.microsoft.com'
    'EclipseAdoptium.Temurin.21.JRE' = 'adoptium.net'; 'SumatraPDF.SumatraPDF' = 'sumatrapdfreader.org'; 'Foxit.FoxitReader' = 'foxit.com'; 'geek.PDF24Creator' = 'pdf24.org'
    'Anysphere.Cursor' = 'cursor.com'; 'GitHub.GitHubDesktop' = 'desktop.github.com'; 'OpenJS.NodeJS.LTS' = 'nodejs.org'
}

$IconDir = Join-Path $DataDir 'icones'
if (-not (Test-Path $IconDir)) { New-Item -ItemType Directory -Path $IconDir -Force | Out-Null }
function Icon-File($id) { Join-Path $IconDir (($id -replace '[^\w\.\-]', '_') + '.png') }
function Set-AppIcon($id, $file) {
    $ui = $script:AppIcons[$id]; if (-not $ui -or -not (Test-Path $file)) { return }
    try {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit(); $bi.UriSource = New-Object Uri($file); $bi.CacheOption = 'OnLoad'; $bi.CreateOptions = 'IgnoreImageCache'; $bi.EndInit(); $bi.Freeze()
        if ($bi.PixelWidth -lt 8) { return }
        $ui.Img.Source = $bi; $ui.Avatar.Visibility = 'Collapsed'
    } catch {}
}
$AvatarColors = @('#4F8CFF', '#6CCB5F', '#B57BFF', '#FF8C42', '#FF99A4', '#2EC4B6', '#FCE100')
$script:AppIcons = @{}
# ---------- Catálogo: nome e categoria de cada programa
$script:ProgNome = @{}; $script:ProgCat = @{}
foreach ($cat in $Apps.Keys) { foreach ($n in $Apps[$cat].Keys) { $id = $Apps[$cat][$n]; $script:ProgNome[$id] = $n; $script:ProgCat[$id] = $cat } }
$CatVisual = @{
    'Jogos e comunicação' = @('E7FC', '#A855F7'); 'Hardware e monitoramento' = @('E770', '#06B6D4'); 'Navegadores' = @('E774', '#3B82F6')
    'Mensagens' = @('E8BD', '#22C55E'); 'Mídia' = @('E714', '#F97316'); 'Imagem e 3D' = @('EB9F', '#EC4899'); 'Utilitários' = @('E90F', '#94A3B8')
    'Acesso remoto e VPN' = @('E701', '#0EA5E9'); 'Senhas e segurança' = @('E72E', '#F43F5E'); 'Nuvem e arquivos' = @('E753', '#38BDF8')
    'IA e produtividade' = @('E945', '#8B5CF6'); 'Celular' = @('E8EA', '#22C55E'); 'Essenciais para jogos' = @('E74C', '#EAB308')
    'Office e documentos' = @('E8A5', '#3B82F6'); 'Trabalho e programação' = @('E943', '#14B8A6'); 'Avançado' = @('E713', '#9A9AA5')
}
# Busca pelo que o programa faz
$ProgSinonimos = @{
    'pdf' = 'Office e documentos'; 'word' = 'Office e documentos'; 'excel' = 'Office e documentos'; 'documento' = 'Office e documentos'; 'office' = 'Office e documentos'
    'vídeo' = 'Mídia'; 'video' = 'Mídia'; 'música' = 'Mídia'; 'musica' = 'Mídia'; 'gravar tela' = 'Mídia'; 'streaming' = 'Mídia'; 'codec' = 'Mídia'
    'foto' = 'Imagem e 3D'; 'imagem' = 'Imagem e 3D'; 'desenho' = 'Imagem e 3D'; '3d' = 'Imagem e 3D'; 'print' = 'Imagem e 3D'
    'compactar' = 'Utilitários'; 'zip' = 'Utilitários'; 'rar' = 'Utilitários'; 'descompactar' = 'Utilitários'
    'senha' = 'Senhas e segurança'; 'antivírus' = 'Senhas e segurança'; 'antivirus' = 'Senhas e segurança'; 'vpn' = 'Acesso remoto e VPN'; 'remoto' = 'Acesso remoto e VPN'
    'navegador' = 'Navegadores'; 'browser' = 'Navegadores'; 'internet' = 'Navegadores'; 'jogo' = 'Jogos e comunicação'; 'game' = 'Jogos e comunicação'
    'chat' = 'Mensagens'; 'mensagem' = 'Mensagens'; 'e-mail' = 'Mensagens'; 'email' = 'Mensagens'; 'nuvem' = 'Nuvem e arquivos'; 'backup' = 'Nuvem e arquivos'; 'torrent' = 'Nuvem e arquivos'
    'programar' = 'Trabalho e programação'; 'código' = 'Trabalho e programação'; 'codigo' = 'Trabalho e programação'; 'dll' = 'Essenciais para jogos'; 'directx' = 'Essenciais para jogos'
    'temperatura' = 'Hardware e monitoramento'; 'fps' = 'Hardware e monitoramento'; 'ia' = 'IA e produtividade'; 'android' = 'Celular'
}
function New-ProgIcon([string]$id, [string]$nome, [int]$tam) {
    $ig = New-Object Windows.Controls.Grid; $ig.Width = $tam; $ig.Height = $tam; $ig.VerticalAlignment = 'Center'
    $av = New-Object Windows.Controls.Border; $av.CornerRadius = [int]($tam / 4); $av.Background = Brush $AvatarColors[[math]::Abs($id.GetHashCode()) % $AvatarColors.Count]
    $al = New-Object Windows.Controls.TextBlock; $al.Text = $nome.Substring(0, 1).ToUpper(); $al.FontSize = [int]($tam / 2.2); $al.FontWeight = 'Bold'; $al.Foreground = Brush '#1B1B1B'
    $al.HorizontalAlignment = 'Center'; $al.VerticalAlignment = 'Center'; $av.Child = $al
    $im = New-Object Windows.Controls.Image; $im.Width = $tam - 8; $im.Height = $tam - 8; [Windows.Media.RenderOptions]::SetBitmapScalingMode($im, 'HighQuality')
    [void]$ig.Children.Add($av); [void]$ig.Children.Add($im)
    $script:AppIcons[$id] = @{ Img = $im; Avatar = $av }
    Set-AppIcon $id (Icon-File $id)
    $ig
}
# Baixa os ícones que ainda não estão no cache (uma vez; depois funciona offline)
Add-Montar 'icones' {
$faltando = @($AppSites.Keys | Where-Object { $script:ProgNome.ContainsKey($_) -and -not (Test-Path (Icon-File $_)) -and -not ((Test-Path "$(Icon-File $_).none") -and ((Get-Date) - (Get-Item "$(Icon-File $_).none").LastWriteTime).TotalDays -lt 30) } | ForEach-Object { @{ Id = $_; Site = $AppSites[$_]; File = (Icon-File $_) } })
if ($faltando.Count -and $script:Cfg.IconesNet -ne $false) {
    Start-Task 'Baixar ícones dos programas' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $wc = New-Object Net.WebClient
        foreach ($a in $Arg) {
            $u = if ($a.Site -like 'http*') { 'https://www.google.com/s2/favicons?sz=64&domain_url=' + [Uri]::EscapeDataString($a.Site) } else { 'https://www.google.com/s2/favicons?sz=64&domain=' + $a.Site }
            try { $wc.DownloadFile($u, $a.File); Send 'AppIcon' @{ Id = $a.Id; File = $a.File } } catch { if ("$($_.Exception.Message)" -match '404') { try { Set-Content -LiteralPath "$($a.File).none" -Value '' } catch {} } }   # sem ícone no site: tenta de novo só daqui a 30 dias
        }
    } $faltando
}
}
function Test-Winget {
    if (Get-Command winget -EA SilentlyContinue) { return $true }
    if (Confirm 'O winget (Instalador de Aplicativo) não está instalado neste Windows. Abrir a Microsoft Store para instalar?') { Start-Process 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1' }
    $false
}
$btnVerAtualizacoes.Add_Click({ if (Test-Winget) { Start-Console 'Atualizações disponíveis' 'winget upgrade --accept-source-agreements' } })
$btnAtualizarTodos.Add_Click({ if ((Test-Winget) -and (Confirm 'Atualizar todos os programas que têm atualização pelo winget?')) { Start-Console 'Atualizando todos os programas' 'winget upgrade --all --accept-package-agreements --accept-source-agreements -h' } })

# ================================================================= DESINSTALADOR
function Load-Progs {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $script:AllProgs = @(Get-ItemProperty $paths -EA SilentlyContinue |
        Where-Object { $_.DisplayName -and $_.UninstallString -and $_.SystemComponent -ne 1 -and -not $_.ParentKeyName } |
        ForEach-Object { [pscustomobject]@{ Nome = $_.DisplayName; Editor = $_.Publisher; Versao = $_.DisplayVersion; Tamanho = $(if ($_.EstimatedSize) { Fmt ($_.EstimatedSize * 1KB) } else { '' }); Cmd = $_.UninstallString; Icone = (Get-ProgIcon $_.DisplayIcon) } } |
        Sort-Object Nome -Unique)
    Filter-Progs
}
function Filter-Progs {
    $q = $txtBusca.Text
    $lvProgs.ItemsSource = if ($q) { @($script:AllProgs | Where-Object { $_.Nome -like "*$q*" -or $_.Editor -like "*$q*" }) } else { $script:AllProgs }
}
$txtBusca.Add_TextChanged({ Filter-Progs })
$btnRecarregarProg.Add_Click({ Load-Progs })
$btnDesinstalar.Add_Click({
    $sel = @($lvProgs.SelectedItems)
    if (-not $sel.Count) { Log 'Selecione um ou mais programas (Ctrl+clique).'; return }
    if (-not (Confirm ("Desinstalar {0} programa(s)?`n`n{1}" -f $sel.Count, (($sel | ForEach-Object { '• ' + $_.Nome }) -join "`n")))) { return }
    $lista = @($sel | ForEach-Object { @{ Nome = $_.Nome; Cmd = $_.Cmd } })
    Start-Task 'Desinstalação em lote' {
        foreach ($p in $Arg) {
            Log "Desinstalando $($p.Nome)..."
            $c = $p.Cmd
            if ($c -match 'msiexec') { $c = ($c -replace '/I', '/X') }
            Start-Process cmd.exe -ArgumentList "/c `"$c`"" -Wait
        }
        Send 'ReloadProgs' $null
    } $lista
})

$Bloat = [ordered]@{
    'Microsoft.BingNews' = 'Notícias'; 'Microsoft.BingWeather' = 'Clima'; 'Microsoft.BingSearch' = 'Pesquisa Bing'; 'Microsoft.GetHelp' = 'Obter Ajuda'
    'Microsoft.Getstarted' = 'Dicas'; 'Microsoft.MicrosoftSolitaireCollection' = 'Paciência'; 'Microsoft.People' = 'Pessoas'; 'Microsoft.WindowsFeedbackHub' = 'Hub de Comentários'
    'Microsoft.ZuneMusic' = 'Media Player / Groove'; 'Microsoft.ZuneVideo' = 'Filmes e TV'; 'Microsoft.MicrosoftOfficeHub' = 'Microsoft 365 (Office Hub)'; 'Clipchamp.Clipchamp' = 'Clipchamp'
    'Microsoft.Todos' = 'To Do'; 'Microsoft.PowerAutomateDesktop' = 'Power Automate'; 'MicrosoftTeams' = 'Teams (pessoal)'; 'MSTeams' = 'Teams'
    'Microsoft.549981C3F5F10' = 'Cortana'; 'Microsoft.WindowsMaps' = 'Mapas'; 'Microsoft.OutlookForWindows' = 'Outlook (novo)'; 'Microsoft.Copilot' = 'Copilot'
    'Microsoft.MixedReality.Portal' = 'Realidade Mista'; 'Microsoft.SkypeApp' = 'Skype'; 'Microsoft.WindowsAlarms' = 'Alarmes'; 'Microsoft.YourPhone' = 'Vincular ao Celular'
    'Microsoft.Windows.DevHome' = 'Dev Home'; 'MicrosoftCorporationII.QuickAssist' = 'Assistência Rápida'; 'king.com.CandyCrushSaga' = 'Candy Crush'; 'SpotifyAB.SpotifyMusic' = 'Spotify (Store)'
}
$BloatCuidado = @{ 'Microsoft.ZuneMusic' = 'Cuidado: tocador padrão de música e vídeo'; 'Microsoft.YourPhone' = 'Cuidado: liga o PC ao celular Android'; 'MicrosoftCorporationII.QuickAssist' = 'Cuidado: acesso remoto para ajuda'
    'Microsoft.WindowsAlarms' = 'Cuidado: relógio, cronômetro e timer'; 'Microsoft.ZuneVideo' = 'Cuidado: abre vídeos se não tiver outro tocador'; 'MSTeams' = 'Cuidado: se usa Teams no trabalho'; 'Microsoft.OutlookForWindows' = 'Cuidado: se usa este e-mail'
    'Microsoft.Windows.DevHome' = 'Opcional: ferramentas para programadores'; 'SpotifyAB.SpotifyMusic' = 'Cuidado: se ouve música por ele' }
function Load-Bloat {
    $inst = @(Get-AppxPackage | Select-Object -ExpandProperty Name)
    $script:BloatLista = @($Bloat.Keys | Where-Object { $inst -contains $_ } | ForEach-Object {
        $c = $BloatCuidado[$_]
        [pscustomobject]@{ Nome = $Bloat[$_]; Pacote = $_; Marcado = $false; Rec = $(if ($c) { $c } else { 'Pode remover' }); Recomendado = -not $c
            RecFundo = $(if ($c) { Brush '#3A2A1F' } else { Brush '#1F2F25' }); RecCor = $(if ($c) { Brush '#F5B83D' } else { Brush '#86EFAC' }) } })
    $lvBloat.ItemsSource = $script:BloatLista; Update-BloatBotao
    Log ("{0} app(s) pré-instalado(s) encontrado(s)." -f $script:BloatLista.Count)
}
function Update-BloatBotao { $n = @($script:BloatLista | Where-Object Marcado).Count; $btnRemoverBloat.Content = if ($n) { "Remover $n marcado(s)" } else { 'Remover marcados' }; $btnRemoverBloat.IsEnabled = [bool]$n }
$lvBloat.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler] { param($s, $e) $cb = $e.OriginalSource; if ($cb -is [Windows.Controls.CheckBox] -and $cb.Tag) { $cb.Tag.Marcado = [bool]$cb.IsChecked }; Update-BloatBotao })
$btnCarregarBloat.Add_Click({ Load-Bloat })
$btnBloatRec.Add_Click({ if (-not $script:BloatLista) { Load-Bloat }; foreach ($x in $script:BloatLista) { $x.Marcado = [bool]$x.Recomendado }; $lvBloat.Items.Refresh(); Update-BloatBotao })
$btnRemoverBloat.Add_Click({
    $sel = @($script:BloatLista | Where-Object Marcado)
    if (-not $sel.Count) { Log 'Marque os apps para remover.'; return }
    $todos = [bool]$chkBloatTodos.IsChecked
    if (-not (Confirm ("Remover {0} app(s)?`n`n{1}`n`nDá para reinstalar pela Microsoft Store e fica registrado na Central Desfazer." -f $sel.Count, (($sel | ForEach-Object { '• ' + $_.Nome }) -join "`n")) -Titulo 'Remover apps' -Botao 'Remover')) { return }
    $tBloatRes.Text = 'Removendo...'
    Start-Task 'Remover bloatware' {
        $ok = @(); $falha = @(); $itens = @()
        foreach ($x in $Arg.Itens) {
            Log "Removendo $($x.Nome)"
            try { Get-AppxPackage -Name $x.Pacote | Remove-AppxPackage -EA Stop; if (Get-AppxPackage -Name $x.Pacote) { throw 'continua instalado' }; $ok += $x.Nome; $itens += $x } catch { $falha += $x.Nome }
            if ($Arg.Todos) { try { Get-AppxProvisionedPackage -Online -EA Stop | Where-Object { $_.DisplayName -eq $x.Pacote } | Remove-AppxProvisionedPackage -Online -EA Stop | Out-Null } catch {} }
        }
        Send 'BloatRes' @{ Ok = $ok; Falha = $falha; Itens = $itens }
    } @{ Itens = @($sel | ForEach-Object { @{ Nome = $_.Nome; Pacote = $_.Pacote } }); Todos = $todos }
})
$Handlers['BloatRes'] = { param($v)
    foreach ($x in @($v.Itens)) { if ($x) { Add-Mudanca 'Desinstalador' "$($x.Nome) removido" 'instalado' 'removido' 'app' $x.Pacote } }   # só o que saiu mesmo
    $txt = @(); if (@($v.Ok).Count) { $txt += "✓ Removidos: $(@($v.Ok) -join ', ')" }; if (@($v.Falha).Count) { $txt += "⚠ O Windows recusou: $(@($v.Falha) -join ', ') (tente de novo depois de reiniciar)." }
    $tBloatRes.Text = $txt -join '   '; Load-Bloat
}


# ================================================================= REPARO
$jobReparo = {
    $res = @()
    $n = @($Arg).Count; $i = 0
    foreach ($e in @($Arg)) { $i++
        Send 'ReparoEtapa' @{ T = "Etapa $i de $($n): $($e.Nome)"; P = 0 }
        $pi = New-Object Diagnostics.ProcessStartInfo $e.Exe, $e.Args; $pi.UseShellExecute = $false; $pi.RedirectStandardOutput = $true; $pi.CreateNoWindow = $true
        if ($e.Uni) { $pi.StandardOutputEncoding = [Text.Encoding]::Unicode } else { try { $pi.StandardOutputEncoding = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage) } catch {} }
        $p = [Diagnostics.Process]::Start($pi); $buf = New-Object Text.StringBuilder; $tudo = New-Object Text.StringBuilder; $ult = -1
        while (-not $p.StandardOutput.EndOfStream) { $c = $p.StandardOutput.Read(); if ($c -lt 0) { break }; $ch = [char]$c
            if ($ch -eq "`r" -or $ch -eq "`n") { $ln = $buf.ToString().Replace("`0", '').Trim(); [void]$buf.Clear()
                if ($ln) { [void]$tudo.AppendLine($ln); if ($ln -match '(\d{1,3})[\.,]?\d*\s*%') { $pc = [int]$matches[1]; if ($pc -ne $ult -and $pc -le 100) { $ult = $pc; $tot = (($i - 1) * 100 + $pc) / $n; Prog $tot; Send 'ReparoEtapa' @{ T = "Etapa $i de $($n): $($e.Nome)"; P = $tot } } } } }
            else { [void]$buf.Append($ch) } }
        $p.WaitForExit(); $o = $tudo.ToString()
        $txt = switch -Regex ($o) {
            'n.o encontrou nenhuma viola|did not find any integrity' { 'SFC: nenhum arquivo do Windows com problema.'; break }
            'encontrou arquivos corrompidos e os reparou|found corrupt files and successfully repaired' { 'SFC: encontrou arquivos com problema e consertou. Reinicie o PC.'; break }
            'n.o p.de corrigir alguns|unable to fix some' { 'SFC: alguns arquivos não puderam ser consertados. Rode o Reparo completo (DISM + SFC).'; break }
            'restaura..o foi conclu.da com .xito|restore operation completed successfully' { 'DISM: imagem do Windows reparada (ou já estava boa).'; break }
            'nenhum dano|No component store corruption' { 'DISM: nenhum dano encontrado.'; break }
            'Windows verificou o sistema de arquivos e n.o encontrou problemas|found no problems' { 'chkdsk: nenhum problema no disco.'; break }
            default { "$($e.Nome): terminou (código $($p.ExitCode))." } }
        $res += $txt; Log $txt
    }
    Send 'ReparoFim' ($res -join "`n")
}
function Start-Reparo([object[]]$etapas, [string]$nome) {
    if (@(Get-Rodando | Where-Object { $_.Nome -like 'Reparo:*' }).Count) { Log 'Já tem um reparo rodando. Espere terminar.'; return }
    $spReparoProg.Visibility = 'Visible'; $pbReparo.Value = 0; $pbReparo.IsIndeterminate = $true; $tReparoPct.Text = ''; $tReparoRes.Text = 'Pode continuar usando o PC. O resultado aparece aqui e na Atividade.'; $tReparoEtapa.Text = $nome
    Start-Task "Reparo: $nome" $jobReparo $etapas
}
$Handlers['ReparoEtapa'] = { param($v) $tReparoEtapa.Text = $v.T; if ($v.P -gt 0) { $pbReparo.IsIndeterminate = $false; $pbReparo.Value = $v.P; $tReparoPct.Text = "$([int]$v.P)%" } }
$Handlers['ReparoFim'] = { param($v) $pbReparo.IsIndeterminate = $false; $pbReparo.Value = 100; $tReparoPct.Text = '✓'; $tReparoEtapa.Text = 'Concluído'; $tReparoRes.Text = "$v" }
$script:EtSfc = @{ Nome = 'Verificar arquivos (SFC)'; Exe = "$env:SystemRoot\System32\sfc.exe"; Args = '/scannow'; Uni = $true }
$script:EtDism = @{ Nome = 'Reparar imagem (DISM)'; Exe = "$env:SystemRoot\System32\Dism.exe"; Args = '/Online /Cleanup-Image /RestoreHealth'; Uni = $false }
$btnSfc.Add_Click({ Start-Reparo @($script:EtSfc) 'Verificar arquivos (SFC)' })
$btnDism.Add_Click({ Start-Reparo @($script:EtDism) 'Reparar imagem (DISM)' })
$btnReparoCompleto.Add_Click({ Start-Reparo @($script:EtDism, $script:EtSfc) 'Reparo completo (DISM + SFC)' })
$btnChkdsk.Add_Click({ Start-Reparo @(@{ Nome = 'Verificar disco C: (chkdsk)'; Exe = "$env:SystemRoot\System32\chkdsk.exe"; Args = 'C: /scan'; Uni = $false }) 'Verificar disco C:' })
$btnIcones.Add_Click({ Start-Console 'Cache de ícones' 'Stop-Process -Name explorer -Force; Start-Sleep 1; Remove-Item "$env:LOCALAPPDATA\IconCache.db" -Force -EA SilentlyContinue; Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*.db" -Force -EA SilentlyContinue; Start-Process explorer.exe' })
$btnResetWU.Add_Click({
    if (Confirm 'Reiniciar os componentes do Windows Update? (para os serviços, renomeia as pastas de cache e inicia de novo)') {
        Start-Console 'Reparar Windows Update' 'Stop-Service wuauserv,bits,cryptsvc,msiserver -Force; $t=Get-Date -Format yyyyMMddHHmm; Rename-Item "$env:SystemRoot\SoftwareDistribution" "SoftwareDistribution.old$t" -EA SilentlyContinue; Rename-Item "$env:SystemRoot\System32\catroot2" "catroot2.old$t" -EA SilentlyContinue; Start-Service wuauserv,bits,cryptsvc,msiserver; Write-Host "Windows Update reiniciado."'
    }
})
$jobPontos = { Send 'Pontos' @(Get-ComputerRestorePoint -EA SilentlyContinue | Sort-Object SequenceNumber -Descending | ForEach-Object { [pscustomobject]@{ Num = $_.SequenceNumber; Data = ([Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime)).ToString('dd/MM/yyyy HH:mm'); Desc = $_.Description } }) }
$btnListarPontos.Add_Click({ Start-Task 'Listar pontos de restauração' $jobPontos })
$btnCriarPonto.Add_Click({
    Start-Task 'Criar ponto de restauração' {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -EA SilentlyContinue
        $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        New-ItemProperty -Path $k -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
        Checkpoint-Computer -Description ("ROdin {0:dd/MM/yyyy HH:mm}" -f (Get-Date)) -RestorePointType MODIFY_SETTINGS -EA Stop
        Log 'Ponto de restauração criado.'
        Send 'Pontos' @(Get-ComputerRestorePoint | Sort-Object SequenceNumber -Descending | ForEach-Object { [pscustomobject]@{ Num = $_.SequenceNumber; Data = ([Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime)).ToString('dd/MM/yyyy HH:mm'); Desc = $_.Description } })
    }
})
$btnRestaurar.Add_Click({ Start-Process rstrui.exe })
$btnVoltarPonto.Add_Click({
    $i = $lvPontos.SelectedItem; if (-not $i) { Log 'Liste os pontos e selecione um.'; return }
    if (-not (Confirm "Voltar o Windows para o ponto de $($i.Data) ($($i.Desc))?`nO PC vai reiniciar. Seus arquivos pessoais não são apagados, mas programas e drivers instalados depois somem." -Titulo 'Restaurar o sistema' -Botao 'Restaurar e reiniciar' -Perigo)) { return }
    try { Restore-Computer -RestorePoint ([int]$i.Num) -Confirm:$false -EA Stop } catch { Log "Não foi possível restaurar: $($_.Exception.Message)"; Start-Process rstrui.exe }
})
$chkPontoSemanal.Add_Click({ $script:Cfg.PontoSemanal = [bool]$chkPontoSemanal.IsChecked; Save-Cfg; Log $(if ($chkPontoSemanal.IsChecked) { 'Ponto de restauração semanal ligado.' } else { 'Ponto semanal desligado.' }) })
function Test-PontoSemanal {
    if (-not $script:Cfg.PontoSemanal) { return }
    $ult = $null; try { $ult = [datetime]::ParseExact([string]$script:Cfg.PontoUlt, 'yyyy-MM-dd', $null) } catch {}
    if ($ult -and ((Get-Date) - $ult).TotalDays -lt 7) { return }
    $script:Cfg.PontoUlt = (Get-Date -Format 'yyyy-MM-dd'); Save-Cfg
    Start-Task 'Ponto de restauração semanal' { try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -EA SilentlyContinue; Checkpoint-Computer -Description 'ROdin - ponto semanal' -RestorePointType MODIFY_SETTINGS -EA Stop; Log 'Ponto de restauração semanal criado.' } catch { Log "Ponto semanal: $($_.Exception.Message)" } }
}
$jobSeguranca = {
    $r = @{}
    try { $m = Get-MpComputerStatus -EA Stop; $r.Av = [bool]$m.RealTimeProtectionEnabled; $r.AvNome = 'Microsoft Defender'; $r.AvAss = $m.AntivirusSignatureLastUpdated; $r.AvScan = $m.QuickScanEndTime } catch {}
    try { $o = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -EA Stop | Where-Object { $_.displayName -notmatch 'Defender' }); if ($o.Count) { $r.AvNome = $o[0].displayName; $r.Av = $true } } catch {}
    try { $fw = @(Get-NetFirewallProfile -EA Stop); $r.Fw = -not @($fw | Where-Object { -not $_.Enabled }).Count } catch {}
    try { $s = New-Object -ComObject Microsoft.Update.Session; $h = $s.CreateUpdateSearcher(); $n = $h.GetTotalHistoryCount(); if ($n) { $r.Wu = (@($h.QueryHistory(0, 1))[0]).Date } } catch {}
    try { $r.Hvci = [int](Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -EA Stop).Enabled } catch { $r.Hvci = 0 }
    Send 'Seguranca' $r
}
$Handlers['Seguranca'] = { param($v)
    $ugSeguranca.Children.Clear(); $av = @()
    $wuDias = if ($v.Wu) { [int]((Get-Date) - [datetime]$v.Wu).TotalDays } else { $null }
    $itens = @(
        @{ T = 'Antivírus'; V = $(if ($v.Av) { 'Ligado' } else { 'Desligado' }); S = "$($v.AvNome)"; Ok = [bool]$v.Av },
        @{ T = 'Firewall'; V = $(if ($v.Fw) { 'Ligado' } else { 'Desligado' }); S = 'Todas as redes'; Ok = [bool]$v.Fw },
        @{ T = 'Windows Update'; V = $(if ($null -ne $wuDias) { if ($wuDias -le 0) { 'Hoje' } else { "Há $wuDias dia(s)" } } else { '—' }); S = 'Última atualização'; Ok = ($null -ne $wuDias -and $wuDias -le 30) },
        @{ T = 'Integridade de memória'; V = $(if ($v.Hvci) { 'Ligada' } else { 'Desligada' }); S = $(if ($v.Hvci) { 'Mais seguro, pode custar FPS' } else { 'Melhor para jogos' }); Ok = $true })
    foreach ($i in $itens) {
        $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#26262B'; $bd.CornerRadius = 10; $bd.Padding = '12,10'; $bd.Margin = '0,0,8,0'
        $sp = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $a.Text = $i.T; $a.Foreground = Brush '#9A9AA5'; $a.FontSize = 12
        $b = New-Object Windows.Controls.TextBlock; $b.Text = $(if ($i.Ok) { '● ' } else { '▲ ' }) + $i.V; $b.FontSize = 16; $b.FontWeight = 'SemiBold'; $b.Foreground = if ($i.Ok) { Brush '#86EFAC' } else { Brush '#F5B83D' }
        $c = New-Object Windows.Controls.TextBlock; $c.Text = $i.S; $c.FontSize = 11.5; $c.Foreground = Brush '#9A9AA5'; $c.TextTrimming = 'CharacterEllipsis'
        foreach ($x in @($a, $b, $c)) { [void]$sp.Children.Add($x) }; $bd.Child = $sp; [void]$ugSeguranca.Children.Add($bd)
        if (-not $i.Ok) { $av += $i.T } }
    $tSeguranca.Text = if ($av.Count) { "Atenção: $($av -join ', '). Abra a Segurança do Windows para corrigir." } elseif ($v.AvScan) { "Tudo certo. Última verificação rápida: $(([datetime]$v.AvScan).ToString('dd/MM HH:mm'))." } else { 'Tudo certo.' }
}
$btnScanRapido.Add_Click({ Start-Task 'Verificação rápida de vírus' { try { Start-MpScan -ScanType QuickScan -EA Stop; Log 'Verificação rápida concluída. Nenhuma ameaça ativa (veja detalhes na Segurança do Windows).'; $j = Get-MpThreatDetection -EA SilentlyContinue | Select-Object -First 5; if ($j) { Log "Ameaças encontradas: $(@($j).Count). Abra a Segurança do Windows." } } catch { Log "Não foi possível verificar: $($_.Exception.Message)" } } })
$btnScanCompleto.Add_Click({ if (Confirm 'A verificação completa pode levar mais de 1 hora e deixar o PC mais lento enquanto roda. Começar?' -Titulo 'Verificação completa' -Botao 'Começar') { Start-Task 'Verificação completa de vírus' { try { Start-MpScan -ScanType FullScan -EA Stop; Log 'Verificação completa concluída.' } catch { Log "Não foi possível verificar: $($_.Exception.Message)" } } } })

# fim: Programas

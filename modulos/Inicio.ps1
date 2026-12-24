# ROdin - programas que abrem com o Windows: motivo da sugestão, assinatura, memória, remover com volta (1.2.41) e apps da Microsoft Store (1.2.43)

# >>> inicio
# Programas conhecidos: nome amigável, motivo e sugestão. E = pode esperar um pouco; L = costuma não ter assinatura
$StartupDb = @(
    @{ M = 'steam\.exe'; N = 'Steam'; D = 'Abre sozinho quando você inicia um jogo'; S = 'Pode desativar' }
    @{ M = 'Battle\.net'; N = 'Battle.net'; D = 'Launcher de jogos da Blizzard'; S = 'Pode desativar' }
    @{ M = 'EpicGamesLauncher'; N = 'Epic Games Launcher'; D = 'Launcher de jogos'; S = 'Pode desativar' }
    @{ M = 'EADM|EA Desktop|EALauncher'; N = 'EA app'; D = 'Launcher de jogos da EA'; S = 'Pode desativar' }
    @{ M = 'UbisoftConnect|upc\.exe|Ubisoft Game Launcher'; N = 'Ubisoft Connect'; D = 'Launcher de jogos'; S = 'Pode desativar' }
    @{ M = 'GalaxyClient'; N = 'GOG Galaxy'; D = 'Launcher de jogos'; S = 'Pode desativar' }
    @{ M = 'RiotClient'; N = 'Riot Client'; D = 'Launcher dos jogos da Riot'; S = 'Pode desativar' }
    @{ M = 'gtarcade'; N = 'GTarcade'; D = 'Launcher de jogos'; S = 'Pode desativar' }
    @{ M = 'Discord'; N = 'Discord'; D = 'Abra quando for usar'; S = 'Pode desativar' }
    @{ M = 'IDMan'; N = 'Internet Download Manager'; D = 'A extensão do navegador abre quando precisa'; S = 'Pode desativar' }
    @{ M = 'MicrosoftEdgeAutoLaunch|msedge\.exe'; N = 'Microsoft Edge'; D = 'Deixa o Edge pré-carregado'; S = 'Pode desativar' }
    @{ M = 'Spotify'; N = 'Spotify'; D = 'Abra quando for ouvir música'; S = 'Pode desativar' }
    @{ M = 'Teams|ms-teams'; N = 'Microsoft Teams'; D = 'Abra quando tiver reunião'; S = 'Pode desativar' }
    @{ M = 'Zoom'; N = 'Zoom'; D = 'Abra quando tiver reunião'; S = 'Pode desativar' }
    @{ M = 'WhatsApp'; N = 'WhatsApp'; D = 'Mensagens'; S = 'Opcional' }
    @{ M = 'Telegram'; N = 'Telegram'; D = 'Mensagens'; S = 'Opcional' }
    @{ M = 'Cici|\bdola\b'; N = 'Cici (dola)'; D = 'Assistente de IA'; S = 'Pode desativar' }
    @{ M = 'BingWallpaper|bwp'; N = 'Bing Wallpaper'; D = 'Troca o papel de parede todo dia'; S = 'Pode desativar' }
    @{ M = 'AdobeCollabSync|AdobeGC|AcroTray|Adobe'; N = 'Adobe (sincronização)'; D = 'Serviços de fundo do Acrobat'; S = 'Pode desativar' }
    @{ M = 'CCleaner'; N = 'CCleaner'; D = 'Monitoramento em segundo plano'; S = 'Pode desativar' }
    @{ M = 'jusched|Java Update'; N = 'Java Update'; D = 'Procura atualizações do Java'; S = 'Pode desativar' }
    @{ M = 'iTunesHelper'; N = 'iTunes Helper'; D = 'Detecta iPhone conectado'; S = 'Pode desativar' }
    @{ M = 'OneDrive'; N = 'OneDrive'; D = 'Sincroniza seus arquivos com a nuvem'; S = 'Opcional' }
    @{ M = 'GoogleDrive|GoogleDriveFS'; N = 'Google Drive'; D = 'Sincroniza seus arquivos com a nuvem'; S = 'Opcional' }
    @{ M = 'lghub|LGHUB'; N = 'Logitech G HUB'; D = 'Guarda as teclas e a luz do mouse. Até ele abrir, o mouse usa o perfil padrão.'; S = 'Mantenha'; E = 1 }
    @{ M = 'Razer|Synapse'; N = 'Razer Synapse'; D = 'Perfis dos periféricos'; S = 'Mantenha'; E = 1 }
    @{ M = 'iCUE|Corsair'; N = 'Corsair iCUE'; D = 'Perfis e iluminação dos periféricos'; S = 'Mantenha'; E = 1 }
    @{ M = 'SteelSeries'; N = 'SteelSeries GG'; D = 'Perfis dos periféricos'; S = 'Mantenha'; E = 1 }
    @{ M = 'RtkAud|Realtek'; N = 'Áudio Realtek'; D = 'Driver de áudio'; S = 'Mantenha' }
    @{ M = 'NVIDIA|nvcontainer|NvBackend'; N = 'NVIDIA'; D = 'Driver e recursos da placa de vídeo'; S = 'Mantenha' }
    @{ M = 'Radeon|AMDNoise|cncmd'; N = 'AMD Radeon'; D = 'Driver e recursos da placa de vídeo'; S = 'Mantenha' }
    @{ M = 'SecurityHealth'; N = 'Segurança do Windows'; D = 'Ícone da proteção do Windows'; S = 'Mantenha' }
    @{ M = 'Odin'; N = 'ROdin'; D = 'Monitoramento na bandeja'; S = 'Mantenha'; L = 1 }
    @{ M = 'YourPhone|CrossDevice'; N = 'Vincular ao Celular'; D = 'Mostra avisos e fotos do celular no PC'; S = 'Opcional' }
    @{ M = 'WindowsTerminal'; N = 'Terminal do Windows'; D = 'Janela de comandos. Não precisa abrir junto com o PC'; S = 'Pode desativar' }
    @{ M = 'Thedeskbar'; N = 'Thedeskbar'; D = 'Barra extra na tela. Sem ele, ela só aparece quando você abrir.'; S = 'Mantenha'; L = 1 }
)
function Get-CmdExe([string]$c) {
    $c = [Environment]::ExpandEnvironmentVariables("$c".Trim())
    if ($c.StartsWith('"')) { $e = $c.IndexOf('"', 1); if ($e -gt 1) { return $c.Substring(1, $e - 1) } }
    $m = [regex]::Match($c, '^(.+?\.(exe|vbs|bat|cmd|lnk|ps1|js))(\s|$)', 'IgnoreCase'); if ($m.Success) { return $m.Groups[1].Value }
    ($c -split ' ')[0]
}
# o arquivo que interessa: em "wscript x.vbs" é o x.vbs, não o wscript
function Get-InAlvo([string]$Exe, [string]$Cmd) {
    $r = @{ Arq = $Exe; Script = $Exe -match '\.(vbs|vbe|js|ps1|bat|cmd|py)$' }
    if ($Exe -match '(^|\\)(wscript|cscript|powershell|pwsh|cmd|python|pythonw)(\.exe)?$') { $m = [regex]::Match($Cmd, '"([^"]+\.(vbs|vbe|js|ps1|bat|cmd|pyw?))"|([^\s"]+\.(vbs|vbe|js|ps1|bat|cmd|pyw?))(\s|"|$)', 'IgnoreCase'); $r.Script = $true; if ($m.Success) { $r.Arq = [Environment]::ExpandEnvironmentVariables($(if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[3].Value })) } }
    $r
}
# ok; falta = o arquivo sumiu; disco = o disco não está conectado; solto = sem caminho completo, o Windows acha sozinho
function Get-InEstado([string]$Arq) { if ($Arq -like '\\*') { return 'disco' }; if ($Arq -notmatch '^[a-z]:\\') { return 'solto' }; if (Test-Path -LiteralPath $Arq) { return 'ok' }; if (Test-Path -LiteralPath $Arq.Substring(0, 3)) { 'falta' } else { 'disco' } }
# As = resultado da assinatura (nada = ainda verificando)
function Get-InSugestao($I) {
    $f = $I.Info; $por = if ($f) { "$($f.D -replace '\.$', '')." } else { '' }; $s = { param($a, $b, $c) @{ Sug = $a; Tipo = $b; Por = $c } }
    if ($I.Estado -eq 'falta') { return & $s 'Quebrado' 'aviso' 'O arquivo não existe mais. A entrada sobrou e pode sair.' }
    if ($I.Estado -eq 'disco') { return & $s 'Fora do ar' 'neutro' "Fica em um lugar que não está conectado agora: $([IO.Path]::GetPathRoot($I.Alvo).TrimEnd('\'))." }
    if ($I.Loja) {   # o Windows confere a assinatura do pacote inteiro ao instalar
        if ($I.Trava) { return & $s 'Travado' 'neutro' "$(if ($por) { "$por " })Uma regra do Windows ou da empresa controla este app, e o ROdin não mexe." }
        if ($f -and $f.S -eq 'Pode desativar') { return & $s 'Pode desativar' 'aviso' $por }; return & $s 'Você decide' 'neutro' "$(if ($por) { "$por " })Deixe ligado se você usa sempre." }
    if ($I.As -eq 'HashMismatch') { return & $s 'Cuidado' 'aviso' 'O arquivo foi alterado depois de assinado. Passe o antivírus antes de deixar abrir.' }
    $sem = $I.As -and $I.As -ne 'Valid'
    if ($I.Script) { return & $s 'Confira' 'info' "$(if ($por) { "$por " })Arquivo de script. Se foi você que fez ou instalou, pode deixar." }
    if ($f -and $f.S -eq 'Pode desativar') { return & $s 'Pode desativar' 'aviso' $por }
    if ($f -and $f.S -eq 'Mantenha') {
        if ($sem -and -not $f.L) { return & $s 'Confira' 'aviso' "Usa o nome de $($f.N), mas está sem assinatura válida. Confira o local do arquivo." }
        if ($f.E -and $I.Ms -ge 2000 -and $I.Quando -eq 0) { return & $s 'Pode esperar' 'aviso' "$por Pode abrir 1 minuto depois." }
        return & $s 'Deixe ligado' 'ok' $por }
    if ($f) { return & $s 'Você decide' 'neutro' "$por Deixe ligado se você usa sempre." }
    if (-not $I.As) { return & $s $(if ($I.Estado -eq 'solto') { 'Você decide' } else { 'Verificando' }) 'neutro' $(if ($I.Estado -eq 'solto') { 'O ROdin não conhece este programa.' } else { 'Conferindo quem assina este programa.' }) }
    if ($sem) { return & $s 'Confira' 'info' 'Sem assinatura válida: não dá para confirmar quem fez. Veja se você reconhece.' }
    & $s 'Você decide' 'neutro' "Assinado por $($I.Quem). Deixe ligado se você usa sempre."
}
# memória do programa: soma os processos da pasta dele. Jogos dentro da pasta da Steam não contam como Steam
function Get-InPasta([string]$Arq) { if ($Arq -match '^([a-z]:\\(?:.+\\)?(?:WindowsApps|SystemApps)\\[^\\]+\\)') { return $matches[1] }; $m = [regex]::Match($Arq, '^([a-z]:\\(?:Program Files(?: \(x86\))?|ProgramData|Users\\[^\\]+\\AppData\\(?:Local|Roaming)(?:\\Programs)?)\\(?!Programs\\|Common Files\\|Microsoft\\|Packages\\|Temp\\)[^\\]+)\\.', 'IgnoreCase'); if ($m.Success) { $m.Groups[1].Value + '\' } else { '' } }
function Get-InMem([string]$Arq, $Procs) {
    $d = Get-InPasta $Arq; $l = @($Procs | Where-Object { $_.P -and ($_.P -eq $Arq -or ($d -and $_.P.StartsWith($d, 'OrdinalIgnoreCase') -and $_.P -notmatch '\\(steamapps|games|jogos)\\')) }); if (-not $l.Count) { return $null }
    $s = 0.0; foreach ($p in $l) { $s += $p.B }; [math]::Max(1, [math]::Round($s / 1MB))
}
$script:InChaves = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')
# só aceita devolver para os lugares de onde o ROdin tira
function Test-InVolta($R, $Pastas, [string]$Guarda) { if ($R.Root) { return ($script:InChaves -contains "$($R.Root)") -and "$($R.Tipo)" -in 'String', 'ExpandString' -and "$($R.Nome)" -ne '' }; "$($R.Nome)" -match '^[^\\/:*?"<>|]+$' -and $Pastas -contains "$($R.Pasta)" -and "$($R.Copia)" -match '^[\w-]+\.bak$' -and (Test-Path -LiteralPath (Join-Path $Guarda "$($R.Copia)")) }
# apps da Store: o liga e desliga fica em SystemAppData\<pacote>\<tarefa>, valor State. 0 e 1 desligado, 2 ligado, 3 e 4 mandados por uma regra
$script:InLojaRaiz = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
function Test-InLojaRef($R) { "$($R.Pac)" -match '^[\w.-]+_[a-z0-9]{13}$' -and "$($R.Tar)" -match '^[^\\/:*?"<>|]{1,255}$' -and "$($R.De)" -match '^[012]$' }
function Get-InLojaTarefas([string]$Xml) {   # o que o app declara no manifesto
    $x = New-Object Xml.XmlDocument; $x.XmlResolver = $null; $x.LoadXml($Xml); $p = $x.SelectSingleNode("/*[local-name()='Package']/*[local-name()='Properties']")
    foreach ($a in $x.SelectNodes("//*[local-name()='Application']")) { foreach ($e in $a.SelectNodes(".//*[local-name()='Extension'][@Category='windows.startupTask']")) { $q = $e.SelectSingleNode(".//*[local-name()='StartupTask']"); if (-not $q) { continue }
            $v = $a.SelectSingleNode(".//*[local-name()='VisualElements']"); $exe = @($e.GetAttribute('Executable'), $a.GetAttribute('Executable') | Where-Object { $_ })[0]; $n = @($q.GetAttribute('DisplayName'), $(if ($v) { $v.GetAttribute('DisplayName') }), $p.SelectSingleNode("*[local-name()='DisplayName']").InnerText | Where-Object { $_ -and $_ -notlike 'ms-resource:*' })[0]
            @{ Tar = $q.GetAttribute('TaskId'); App = $a.GetAttribute('Id'); Exe = $exe; Nome = $n; Quem = $(@($p.SelectSingleNode("*[local-name()='PublisherDisplayName']").InnerText | Where-Object { $_ -and $_ -notlike 'ms-resource:*' })[0]); Logo = $(if ($v) { $v.GetAttribute('Square44x44Logo') }) } } }
}
# >>> inicio-fim

$script:InFun = [regex]::Match([IO.File]::ReadAllText((Join-Path $OdinDir 'modulos\Inicio.ps1')), '(?s)# >>> inicio\r?\n(.*?)# >>> inicio-fim').Groups[1].Value
$jobInicio = {
    . ([scriptblock]::Create($Arg.Fun)); $as = @{}; $mem = @{}; $priv = @{}
    try { foreach ($x in Get-CimInstance Win32_PerfRawData_PerfProc_Process -Property IDProcess, WorkingSetPrivate -EA Stop) { $priv[[int]$x.IDProcess] = [double]$x.WorkingSetPrivate } } catch {}
    $pr = @(foreach ($p in Get-Process) { $c = $null; try { $c = $p.Path } catch {}; if ($c) { @{ P = $c; B = $(if ($priv[$p.Id]) { $priv[$p.Id] } else { [double]$p.WorkingSet64 }) } } })
    foreach ($a in $Arg.Todos) { $mem[$a] = Get-InMem $a $pr }; Send 'InicioLido' @{ Mem = $mem }
    foreach ($a in $Arg.Falta) { try { $s = Get-AuthenticodeSignature -LiteralPath $a.Arq; $as[$a.Ch] = @{ St = "$($s.Status)"; Quem = $(if ($s.SignerCertificate) { $s.SignerCertificate.GetNameInfo('SimpleName', $false) }) } } catch { $as[$a.Ch] = @{ St = 'UnknownError' } } }; Send 'InicioLido' @{ As = $as }
}
$script:InAs = @{}; $script:InMemo = @{}; $script:InLido = $null
function Get-InChave([string]$A) { try { "$A|$((Get-Item -LiteralPath $A -EA Stop).LastWriteTimeUtc.Ticks)" } catch { $A } }
function Start-InLeitura {
    $l = @($script:StartupItems | Where-Object { $_.Estado -eq 'ok' } | ForEach-Object { $_.Alvo } | Select-Object -Unique); $sj = @($script:StartupItems | Where-Object { $_.Loja } | ForEach-Object { $_.Alvo }); $f = @(foreach ($a in $l) { if ($sj -contains $a) { continue }; $c = Get-InChave $a; if (-not $script:InAs[$c]) { @{ Arq = $a; Ch = $c } } })
    if (-not $l.Count -or (-not $f.Count -and $script:InLido -and -not $script:InLojaNova -and ((Get-Date) - $script:InLido).TotalSeconds -lt 60)) { return }; $script:InLojaNova = $false
    $script:InLido = Get-Date; Start-Task 'Conferir programas da inicialização' $jobInicio @{ Fun = $script:InFun; Todos = $l; Falta = $f }
}
$Handlers['InicioLido'] = { param($v) if ($v.Mem) { $script:InMemo = $v.Mem }; if ($v.As) { foreach ($k in $v.As.Keys) { $script:InAs[$k] = $v.As[$k] } }; if (-not $script:InCombo) { Show-Inicio } }

# ---------------------------------------------------------------- Apps da Microsoft Store
$jobInLoja = {
    . ([scriptblock]::Create($Arg.Fun)); $l = @()
    try {
        $tem = @{}; foreach ($k in Get-ChildItem -LiteralPath $script:InLojaRaiz -EA SilentlyContinue) { foreach ($q in Get-ChildItem -LiteralPath $k.PSPath -EA SilentlyContinue) { if ($null -ne $q.GetValue('State')) { $tem["$($k.PSChildName)|$($q.PSChildName)"] = 1; $tem[$k.PSChildName] = 1 } } }
        if ($tem.Count) {
            $nm = @{}; try { foreach ($a in Get-StartApps) { if ("$($a.AppID)" -like '*!*') { $nm["$($a.AppID)"] = $a.Name } } } catch {}
            foreach ($p in Get-AppxPackage) {
                $pf = $p.PackageFamilyName; if (-not $tem[$pf] -or -not $p.InstallLocation) { continue }
                try { foreach ($t in @(Get-InLojaTarefas ([IO.File]::ReadAllText((Join-Path $p.InstallLocation 'AppxManifest.xml'))))) {
                        if (-not $tem["$pf|$($t.Tar)"]) { continue }
                        $n = if ($nm["$pf!$($t.App)"]) { $nm["$pf!$($t.App)"] } elseif ($t.Nome) { $t.Nome } else { ($p.Name -split '\.')[-1] }; $lg = $null
                        if ($t.Logo) { $b = Join-Path $p.InstallLocation $t.Logo; $lg = @(Get-ChildItem -Path "$(Split-Path $b)\$([IO.Path]::GetFileNameWithoutExtension($b))*.png" -EA SilentlyContinue | Where-Object { $_.Name -notmatch 'contrast' } | Sort-Object @{ Expression = { if ($_.Name -match 'targetsize-(\d+)') { [math]::Abs([int]$matches[1] - 48) } elseif ($_.Name -match 'scale-(\d+)') { [math]::Abs([int]$matches[1] - 100) / 10 + 5 } else { 20 } } }, Name)[0].FullName }
                        $l += @{ Pac = $pf; Tar = $t.Tar; Nome = $n; Nom = $p.Name; Exe = $(if ($t.Exe) { Join-Path $p.InstallLocation $t.Exe } else { "$($p.InstallLocation)\app" }); Quem = $(if ($t.Quem) { $t.Quem } else { ([regex]::Match("$($p.Publisher)", 'CN=("?)([^",]+)').Groups[2].Value) }); Logo = $lg } } } catch { Log "App da Store $($p.Name): $($_.Exception.Message)" }
            } }
        Send 'InLojaLida' @{ L = $l }
    } catch { Log "Não consegui ler os apps da Store: $($_.Exception.Message)"; Send 'InLojaLida' @{ L = $l } }
}
$script:InLojaL = $null; $script:InLojaEm = $null
function Start-InLoja { if ($script:InLojaEm -and ((Get-Date) - $script:InLojaEm).TotalMinutes -lt 10) { return }; $script:InLojaEm = Get-Date; Start-Task 'Ler apps da Microsoft Store' $jobInLoja @{ Fun = $script:InFun } }
$Handlers['InLojaLida'] = { param($v) $script:InLojaL = @($v.L); if ($script:StartupItems) { $script:InLojaNova = $true; Load-Startup } }
function Get-InLojaEstado($Pac, $Tar) { $k = "$($script:InLojaRaiz)\$Pac\$Tar"; $e = $null; try { $e = (Get-Item -LiteralPath $k -EA Stop).GetValue('State') } catch {}; $e }
function Get-InLojaItens {
    foreach ($x in $script:InLojaL) {
        $e = Get-InLojaEstado $x.Pac $x.Tar; if ($null -eq $e) { continue }; $info = $null; foreach ($k in $StartupDb) { if ("$($x.Nom) $($x.Nome)" -match $k.M) { $info = $k; break } }; $ic = $null
        if ($x.Logo) { if ($script:IconCache.ContainsKey($x.Logo)) { $ic = $script:IconCache[$x.Logo] } else { try { $ic = New-Object Windows.Media.Imaging.BitmapImage; $ic.BeginInit(); $ic.CacheOption = 'OnLoad'; $ic.UriSource = [uri]$x.Logo; $ic.EndInit(); $ic.Freeze(); $script:IconCache[$x.Logo] = $ic } catch { $ic = $null } } }; if (-not $ic) { $ic = Get-ProgIcon $x.Exe }
        [pscustomobject]@{ Nome = $(if ($info) { $info.N } else { $x.Nome }); Editor = $x.Quem; Info = $info; Estado = 'ok'; Alvo = $x.Exe; Script = $false; Sug = ''; Por = ''; Selo = 'neutro'; Ativo = $e -in 2, 4; PodeAlternar = $e -in 0, 1, 2; Quebrado = $false; Icone = $ic; Comando = $x.Exe; Exe = $x.Exe; NomeReg = $x.Tar; Local = 'Microsoft Store'; Appr = "loja|$($x.Pac)"; Root = $null; Arquivo = $null; Loja = $true; Trava = $e -in 3, 4; Pac = $x.Pac }
    }
}
function Write-InLojaEstado($Pac, $Tar, [int]$E) {
    $k = "$($script:InLojaRaiz)\$Pac\$Tar"; Set-ItemProperty -LiteralPath $k -Name State -Value $E -Type DWord -EA Stop
    if ($E -eq 2) { Set-ItemProperty -LiteralPath $k -Name UserEnabledStartupOnce -Value 1 -Type DWord -EA Stop } elseif ($E -eq 1) { Set-ItemProperty -LiteralPath $k -Name LastDisabledTime -Value ([int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -Type DWord -EA Stop }
    if ((Get-InLojaEstado $Pac $Tar) -ne $E) { throw 'o Windows não aceitou a mudança' }
}
function Set-InLoja($It, [bool]$Liga, [switch]$Quieto) {
    $e = Get-InLojaEstado $It.Pac $It.NomeReg; if ($e -notin 0, 1, 2) { Log "$($It.Nome): controlado por uma regra do Windows, não mexi."; return }; $n = if ($Liga) { 2 } else { 1 }; if ($e -eq $n) { return }
    try { Write-InLojaEstado $It.Pac $It.NomeReg $n; $d = if ($Liga) { 'junto com o Windows' } else { 'não abre' }; Log "$($It.Nome): $d."; if (-not $Quieto) { Add-Mudanca 'Inicialização' "$($It.Nome): $d" $(if ($e -eq 2) { 'junto com o Windows' } else { 'não abre' }) $d 'iniloja' (@{ Pac = $It.Pac; Tar = $It.NomeReg; Nome = $It.Nome; De = [int]$e } | ConvertTo-Json -Compress) } } catch { Log "Não consegui mudar $($It.Nome): $($_.Exception.Message)" }
}
function Undo-InLoja([string]$Ref) {
    try { $r = $Ref | ConvertFrom-Json; if (-not (Test-InLojaRef $r)) { throw 'o registro guardado não está completo' }; $e = Get-InLojaEstado $r.Pac $r.Tar; if ($null -eq $e) { Log "$($r.Nome) não está mais instalado."; return $true }; if ($e -in 3, 4) { throw 'agora uma regra do Windows controla este app' }
        Write-InLojaEstado $r.Pac $r.Tar ([int]$r.De); Log "$($r.Nome) voltou ao que era."; if ($script:StartupItems) { Load-Startup }; $true } catch { Log "Não consegui desfazer: $($_.Exception.Message)"; $false }
}

function Get-InPastas { @([Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup')) }
function Get-InGuarda { Join-Path $DataDir 'inicio-removidos' }
function Remove-InItens($Itens) {
    $l = @($Itens); if (-not $l.Count) { return }; $q = @($l | Where-Object Quebrado).Count -eq $l.Count
    if (-not (Confirm ("$(if ($q) { "Remover $(if ($l.Count -gt 1) { 'estas entradas quebradas' } else { 'esta entrada quebrada' })? O arquivo já não existe." } else { 'Remover da inicialização? O programa continua instalado.' })`n`n" + (($l | ForEach-Object { "• $($_.Nome)" }) -join "`n") + "`n`nDá para trazer de volta pela Central Desfazer.") 'Remover da inicialização' 'Remover')) { return }
    foreach ($i in $l) { if ($i.Loja) { continue }; if ($i.Quebrado -and (Get-InEstado $i.Alvo) -ne 'falta') { Log "$($i.Nome): o arquivo voltou a existir, não removi."; continue }; Remove-StartupItem $i }; Load-Startup
}
function Remove-StartupItem($i) {
    try {
        $r = @{ Nome = $i.NomeReg; Rot = $i.Nome; Appr = $i.Appr; Quando = [int]$i.Quando }; try { $r.Marca = [Convert]::ToBase64String([byte[]](Get-ItemProperty -Path $i.Appr -Name $i.NomeReg -EA Stop).($i.NomeReg)) } catch {}
        if ($i.Root) { $k = Get-Item $i.Root; $r.Root = $i.Root; $r.Tipo = "$($k.GetValueKind($i.NomeReg))"; $r.Valor = "$($k.GetValue($i.NomeReg, '', 'DoNotExpandEnvironmentNames'))"; Remove-ItemProperty -Path $i.Root -Name $i.NomeReg -EA Stop }
        elseif ($i.Arquivo) { $g = Get-InGuarda; [void][IO.Directory]::CreateDirectory($g); $r.Pasta = Split-Path $i.Arquivo; $r.Copia = "$([guid]::NewGuid().ToString('N')).bak"; Move-Item -LiteralPath $i.Arquivo (Join-Path $g $r.Copia) -Force -EA Stop } else { return }
        Remove-ItemProperty -Path $i.Appr -Name $i.NomeReg -EA SilentlyContinue
        Get-ScheduledTask -TaskPath '\' -EA SilentlyContinue | Where-Object { $_.TaskName -eq "Odin - Atrasar $($i.NomeReg)" } | Unregister-ScheduledTask -Confirm:$false -EA SilentlyContinue
        Add-Mudanca 'Inicialização' "$($i.Nome) saiu da inicialização" 'na lista' 'removido' 'iniciorem' ($r | ConvertTo-Json -Compress); Log "Removido da inicialização: $($i.Nome)"
    } catch { Log "Não foi possível remover $($i.Nome): $($_.Exception.Message)" }
}
function Undo-InRemovido([string]$Ref) {
    try {
        $r = $Ref | ConvertFrom-Json; if (-not (Test-InVolta $r (Get-InPastas) (Get-InGuarda))) { throw 'o registro guardado não está completo' }
        if ($r.Root) { if ((Get-Item $r.Root).GetValueNames() -contains $r.Nome) { throw 'já existe outra entrada com esse nome' }; New-ItemProperty -Path $r.Root -Name $r.Nome -Value $r.Valor -PropertyType $r.Tipo -EA Stop | Out-Null }
        else { $d = Join-Path $r.Pasta $r.Nome; if (Test-Path -LiteralPath $d) { throw 'já existe outro atalho com esse nome' }; Move-Item -LiteralPath (Join-Path (Get-InGuarda) $r.Copia) $d -EA Stop }
        if ($r.Marca -and "$($r.Appr)" -match '^HK(CU|LM):\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\\w+$') { New-ItemProperty -Path $r.Appr -Name $r.Nome -Value ([Convert]::FromBase64String($r.Marca)) -PropertyType Binary -Force | Out-Null }
        Load-Startup; if ($r.Quando -in 1, 2, 3) { $it = @($script:StartupItems | Where-Object { $_.NomeReg -eq $r.Nome -and $_.Appr -eq $r.Appr })[0]; if ($it) { Set-StartupQuando $it $r.Quando -Quieto; Load-Startup } }
        Log "$($r.Rot) voltou para a inicialização."; $true
    } catch { Log "Não consegui trazer de volta: $($_.Exception.Message)"; $false }
}
function Undo-Inicio($R) {
    Load-Startup; $it = @($script:StartupItems | Where-Object { $_.NomeReg -eq $R.NomeReg -and $_.Appr -eq $R.Appr })[0]; $q = if ($null -ne $R.Quando) { [int]$R.Quando } elseif ($R.Volta) { 0 } else { 4 }
    if (-not $it) { Log "$($R.Nome) não está mais na lista da inicialização."; return $true }; Set-StartupQuando $it $q -Quieto; Load-Startup; $true
}

function Show-Inicio {
    if (-not $script:StartupItems) { return }; $l = @($script:StartupItems)
    foreach ($i in $l) { $a = if ($i.Loja) { @{ St = 'Valid'; Quem = $i.Editor } } elseif ($i.Estado -eq 'ok') { $script:InAs[(Get-InChave $i.Alvo)] } else { $null }; $s = Get-InSugestao @{ Info = $i.Info; Estado = $i.Estado; Alvo = $i.Alvo; Script = $i.Script; As = $a.St; Quem = $a.Quem; Ms = $i.AtrasoMs; Quando = $i.Quando; Loja = $i.Loja; Trava = $i.Trava }; $i.Sug = $s.Sug; $i.Por = $s.Por; $i.Selo = $s.Tipo; $i | Add-Member -NotePropertyName Ass -NotePropertyValue $a -Force }
    $at = @($l | Where-Object { $_.Quando -ne 4 -and -not $_.Quebrado }).Count; $pd = @($l | Where-Object { $_.Ativo -and $_.Sug -eq 'Pode desativar' }).Count; $qb = @($l | Where-Object Quebrado).Count; $cf = @($l | Where-Object { $_.Quando -ne 4 -and $_.Sug -in 'Confira', 'Cuidado' }).Count
    $lj = @($l | Where-Object { $_.Loja }).Count; $tStartupAtivos.Text = "$at"; $tStartupQuebr.Text = "$qb"; $tStartupResumo.Text = $(if ($pd) { "$pd $(if ($pd -gt 1) { 'podem ser desativados' } else { 'pode ser desativado' }) sem fazer falta. " } else { 'Nenhuma sugestão de desativar. ' }) + $(if ($cf) { "$cf para você conferir se reconhece." } else { '' })
    $btnStartupSug.Content = if ($pd) { "Aplicar sugestões ($pd)" } else { 'Aplicar sugestões' }; $btnStartupSug.IsEnabled = $pd -gt 0; $btnStartupLimpar.IsEnabled = $qb -gt 0
    $f = if ($script:StartupFiltro) { $script:StartupFiltro } else { 'Todos' }; $spStartupFiltro.Children.Clear()
    foreach ($n in @(@('Todos', $l.Count), @('Ligados', $at), @('Pode desativar', $pd)) + $(if ($lj) { , @(, @('Store', $lj)) } else { @() })) { $b = New-CjBtn "$($n[0]) ($($n[1]))" $(if ($n[0] -eq $f) { '' } else { 'Ghost' }) $n[0] { param($o) $script:StartupFiltro = $o.Tag; Show-Inicio }; $b.Margin = '0,0,6,0'; $b.MinHeight = 32; $b.Padding = '12,4'; $b.FontSize = 13; [void]$spStartupFiltro.Children.Add($b) }
    $bu = $tbInBusca.Text.Trim(); $v = @($l | Where-Object { ($f -eq 'Todos' -or ($f -eq 'Ligados' -and $_.Quando -ne 4 -and -not $_.Quebrado) -or ($f -eq 'Pode desativar' -and $_.Ativo -and $_.Sug -eq 'Pode desativar') -or ($f -eq 'Store' -and $_.Loja)) -and (-not $bu -or "$($_.Nome) $($_.NomeReg) $($_.Editor) $($_.Alvo)".IndexOf($bu, [StringComparison]::CurrentCultureIgnoreCase) -ge 0) })
    $spInLista.Children.Clear(); $est = $spInLista.ActualWidth -gt 0 -and $spInLista.ActualWidth -lt 820; $cols = if ($est) { @(-42, 1, -182, -56) } else { @(-42, 1, -132, -128, -190, -56) }; $med = @($script:BtEv | Where-Object { $_.Id -eq 100 }).Count -gt 0
    $nova = { $g = New-Object Windows.Controls.Grid; foreach ($w in $cols) { $k = New-Object Windows.Controls.ColumnDefinition; $k.Width = Get-CjLargura $w; $g.ColumnDefinitions.Add($k) }; $g }; $por = { param($g, $x, $c) [Windows.Controls.Grid]::SetColumn($x, $c); [void]$g.Children.Add($x) }
    if (-not $est) { $g = & $nova; $g.Margin = '0,6,0,6'; $c = 1; foreach ($n in 'Programa e motivo da sugestão', 'Sugestão', 'Atraso no boot', 'Quando abrir', 'Ligado') { & $por $g (New-CjT $n 12.5 '#9A9AA5') $c; $c++ }; [void]$spInLista.Children.Add($g) }
    if (-not $v.Count) { $x = New-CjT $(if ($bu) { "Nada encontrado para `"$bu`"." } else { 'Nada neste filtro.' }) 13.5 '#C8C8D0'; $x.Margin = '0,12,0,4'; [void]$spInLista.Children.Add($x) }
    foreach ($i in $v) {
        $ch = "$($i.Appr)|$($i.NomeReg)"; $g = & $nova; $of = $i.Quando -eq 4
        $ic = if ($i.Icone) { $x = New-Object Windows.Controls.Image; $x.Source = $i.Icone; $x.Width = 28; $x.Height = 28; $x } else { $x = New-Object Windows.Controls.Border; $x.Width = 28; $x.Height = 28; $x.CornerRadius = 7; $x.Background = Brush '#2B2B33'; $y = New-CjT $i.Nome.Substring(0, 1).ToUpper() 13 '#C8C8D0' 'Bold'; $y.HorizontalAlignment = 'Center'; $y.VerticalAlignment = 'Center'; $x.Child = $y; $x }; $ic.HorizontalAlignment = 'Left'; $ic.VerticalAlignment = 'Center'; if ($of) { $ic.Opacity = 0.55 }; & $por $g $ic 0
        $s = New-Object Windows.Controls.StackPanel; $s.VerticalAlignment = 'Center'; $s.Margin = '0,0,14,0'; $s.Background = [Windows.Media.Brushes]::Transparent; $s.Cursor = 'Hand'; $s.Tag = $ch; $nt = New-CjT $i.Nome 14 $(if ($of) { '#C8C8D0' } else { '#FFFFFF' }) 'SemiBold'; if ($i.Loja) { $sl = New-CjSelo 'Store' 'info'; $sl.VerticalAlignment = 'Center'; $sl.Margin = '8,0,0,2'; $nw = New-Object Windows.Controls.WrapPanel; [void]$nw.Children.Add($nt); [void]$nw.Children.Add($sl); [void]$s.Children.Add($nw) } else { [void]$s.Children.Add($nt) }; [void]$s.Children.Add((New-CjT $i.Por 12.5 '#9A9AA5')); $s.Add_MouseLeftButtonUp({ param($o) $script:InAberto = if ($script:InAberto -eq $o.Tag) { '' } else { $o.Tag }; Show-Inicio }); & $por $g $s 1
        $se = New-CjSelo $i.Sug.ToLower() $i.Selo; $mb = $script:InMemo[$i.Alvo]; $a1 = if ($i.AtrasoMs -gt 0) { '{0:N1} s' -f ($i.AtrasoMs / 1000) } elseif ($of -or $i.Quebrado) { [string][char]0x2014 } elseif ($med) { 'sem atraso' } else { 'sem medição' }; $a2 = if ($mb) { "aberto · $mb MB" } elseif ($i.Estado -eq 'ok' -and -not $i.Script -and $script:InMemo.Count) { 'fechado agora' } else { '' }
        $ca = if ($i.AtrasoMs -ge 2000 -and -not $of) { '#F5B83D' } else { '#E4E4EA' }; $dica = if ($i.AtrasoMs -gt 0) { "O Windows registrou que ele atrasou um boot em até $('{0:N1}' -f ($i.AtrasoMs / 1000)) s" } elseif ($med) { 'O Windows não registrou atraso dele' } else { 'O Windows ainda não mediu nenhum boot' }
        if ($est) { $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,5,0,0'; $se.Margin = '0,0,10,2'; [void]$w.Children.Add($se); $x = New-CjT ((@($a1, $a2) | Where-Object { $_ -and $_ -ne [string][char]0x2014 }) -join ' · ') 12.5 $ca; $x.VerticalAlignment = 'Center'; $x.ToolTip = $dica; [void]$w.Children.Add($x); [void]$s.Children.Add($w) }
        else { & $por $g $se 2; $w = New-Object Windows.Controls.StackPanel; $w.VerticalAlignment = 'Center'; $w.ToolTip = $dica; [void]$w.Children.Add((New-CjT $a1 13.5 $ca 'SemiBold')); if ($a2) { [void]$w.Children.Add((New-CjT $a2 12 '#9A9AA5')) }; & $por $g $w 3 }
        $cq = $cols.Count - 2
        if ($i.Quebrado) { $b = New-CjBtn 'Remover' 'Ghost' $i { param($o) Remove-InItens @($o.Tag) }; $b.HorizontalAlignment = 'Left'; $b.VerticalAlignment = 'Center'; & $por $g $b $cq }
        else {
            $k = New-Object Windows.Controls.ComboBox; $k.Width = $(if ($est) { 172 } else { 178 }); if ($est) { $k.FontSize = 12 }; $k.HorizontalAlignment = 'Left'; $k.VerticalAlignment = 'Center'; $k.Tag = $i; foreach ($o in $(if ($i.Loja) { 'Junto com o Windows', 'Não abrir' } else { 'Junto com o Windows', '30 s depois', '1 minuto depois', '3 minutos depois', 'Não abrir' })) { [void]$k.Items.Add($o) }; $k.SelectedIndex = $(if ($i.Loja) { [int]($i.Quando -eq 4) } else { $i.Quando }); $k.IsEnabled = -not $i.Trava
            $k.Add_DropDownOpened({ $script:InCombo = $true }); $k.Add_DropDownClosed({ $script:InCombo = $false }); $k.Add_SelectionChanged({ param($o) $script:InCombo = $false; $ix = if ($o.Tag.Loja -and $o.SelectedIndex -eq 1) { 4 } else { $o.SelectedIndex }; if ($ix -ge 0 -and $ix -ne $o.Tag.Quando) { Set-StartupQuando $o.Tag $ix; [void]$win.Dispatcher.BeginInvoke([Action] { Load-Startup }) } }); & $por $g $k $cq
            $c = New-Object Windows.Controls.CheckBox; $c.Style = $win.FindResource('Switch'); $c.IsChecked = -not $of; $c.IsEnabled = -not $i.Trava; $c.Tag = $i; $c.VerticalAlignment = 'Center'; $c.Add_Click({ param($o) Set-StartupQuando $o.Tag $(if ($o.IsChecked) { 0 } else { 4 }); [void]$win.Dispatcher.BeginInvoke([Action] { Load-Startup }) }); & $por $g $c ($cq + 1) }
        $t = New-Object Windows.Controls.StackPanel; [void]$t.Children.Add($g)
        if ($script:InAberto -eq $ch) {
            $d = New-Object Windows.Controls.StackPanel; $d.Margin = '42,10,0,0'; $as = $i.Ass
            foreach ($q in $(if ($i.Loja) { @(@('Abre por', 'Microsoft Store'), @('Quem publica', $i.Editor), @('Pacote', $i.Pac), @('Quando abrir', 'app da Store só liga ou desliga')) } else { @(@('Abre por', $i.Local), @('Arquivo', $i.Alvo), @('Comando', $(if ($i.Comando -ne $i.Alvo) { $i.Comando })), @('Assinatura', $(if ($i.Estado -ne 'ok') { 'sem arquivo para conferir' } elseif (-not $as) { 'conferindo' } elseif ($as.St -eq 'Valid') { "válida, de $($as.Quem)" } elseif ($as.St -eq 'NotSigned') { 'não tem' } elseif ($as.St -eq 'HashMismatch') { 'não confere com o arquivo' } else { 'não foi possível confirmar' }))) })) { if ($q[1]) { $x = New-CjT "$($q[0]): $($q[1])" 12.5 '#C8C8D0'; $x.Margin = '0,0,0,3'; [void]$d.Children.Add($x) } }
            $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,6,0,0'; if ($i.Loja) { [void]$w.Children.Add((New-CjBtn 'Ver no Windows' 'Ghost' $null { Start-Process 'ms-settings:startupapps' })) } elseif ($i.Estado -eq 'ok') { $b = New-CjBtn 'Abrir local do arquivo' 'Ghost' $i { param($o) Start-Process explorer.exe "/select,`"$($o.Tag.Alvo)`"" }; $b.Margin = '0,0,8,0'; [void]$w.Children.Add($b) }; if (-not $i.Quebrado -and -not $i.Loja) { [void]$w.Children.Add((New-CjBtn 'Remover da inicialização' 'Ghost' $i { param($o) Remove-InItens @($o.Tag) })) }; [void]$d.Children.Add($w); [void]$t.Children.Add($d) }
        $z = New-Object Windows.Controls.Border; $z.BorderBrush = Brush '#2A2A30'; $z.BorderThickness = '0,1,0,0'; $z.Padding = '0,10,0,10'; $z.Child = $t; [void]$spInLista.Children.Add($z)
    }
}
$tbInBusca.Add_TextChanged({ $tInBuscaDica.Visibility = if ($tbInBusca.Text) { 'Collapsed' } else { 'Visible' }; Show-Inicio })
$btnInStore.Add_Click({ Start-Process 'ms-settings:startupapps' })
$spInLista.Add_SizeChanged({ param($o, $e) if (($e.PreviousSize.Width -lt 820) -ne ($e.NewSize.Width -lt 820)) { [void]$win.Dispatcher.BeginInvoke([Action] { Show-Inicio }) } })

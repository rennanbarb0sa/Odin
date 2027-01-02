<#
    ROdin - central gratuita do seu PC, do celular Android e da TV
    Monitoramento, limpeza, otimização para jogos, programas, rede, Android e Android TV.
    Inspirado no HUB Pro (Mestres da Informática).
    Requisitos: Windows 10 (1809+) ou 11, 64 bits. Abra pelo ROdin.exe (ou pelo "Iniciar ROdin.bat").
    Licença: MIT.
#>

param([switch]$Monitor, [switch]$Manutencao, [switch]$Bandeja, [switch]$Visivel, [string]$Abrir, [switch]$Seguro)

$OdinVersion = '1.2.60'
# Repositório do GitHub usado para atualizações e para "Reportar problema" (formato: usuario/repositorio)
$OdinRepo = 'rennanbarb0sa/Odin'

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------- Arquivos vindos do "Enviar para" do Explorer
$script:ArqsEnviados = @($args | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
if ($script:ArqsEnviados.Count) {
    try { Set-Content -Path (Join-Path $env:TEMP 'rodin-arquivos.txt') -Value $script:ArqsEnviados -Encoding UTF8 } catch {}
    if (-not $Abrir) { $Abrir = 'pConversor|conv' }
}
# ---------------------------------------------------------------- Aberto por um aviso do Windows (rodin:pagina)
if ($Abrir) {
    try { Set-Content -Path (Join-Path $env:TEMP 'rodin-abrir.txt') -Value $Abrir -Encoding UTF8 } catch {}
    $mx = $null; $ja = $false; try { $ja = [Threading.Mutex]::TryOpenExisting('Local\ROdinPrincipal', [ref]$mx) } catch [UnauthorizedAccessException] { $ja = $true } catch {}
    if ($ja -or @(Get-Process powershell -EA SilentlyContinue | Where-Object { $_.MainWindowTitle -like 'ROdin*' }).Count) { exit }
}
# ---------------------------------------------------------------- Admin
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -and -not ($Monitor -or $Manutencao)) {
    $extra = $(if ($Bandeja) { ' -Bandeja' }) + $(if ($Seguro) { ' -Seguro' })
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`"$extra"
    exit
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
$OdinDir = if ($PSScriptRoot) { $PSScriptRoot } elseif ($PSCommandPath) { Split-Path $PSCommandPath } else { 'D:\Projetos\Odin' }
$script:OdinPs1 = $PSCommandPath   # as partes em 'modulos' usam este caminho: dentro delas, $PSCommandPath seria o arquivo da parte
# ---------------------------------------------------------------- Modo portátil (ROdin no pendrive)
$script:Portatil = Test-Path (Join-Path $OdinDir 'portatil.flag')
$script:PendRaiz = if ($script:Portatil) { (Split-Path $OdinDir -Parent).TrimEnd('\') + '\' } else { $null }
$script:OdinCfgDir = if ($script:Portatil) { Join-Path $script:PendRaiz 'dados' } else { Join-Path $env:APPDATA 'Odin' }
# ---------------------------------------------------------------- Tempos da abertura (gravados em abertura-tempos.txt)
$script:TemposAbertura = New-Object System.Collections.ArrayList
$script:MarcoAnt = try { [Diagnostics.Process]::GetCurrentProcess().StartTime } catch { Get-Date }
$script:MarcoIni = $script:MarcoAnt
function Add-MarcoAbertura([string]$etapa) {
    try { $ag = Get-Date; [void]$script:TemposAbertura.Add(('{0,-40} {1,6:N1} s   (total {2:N1} s)' -f $etapa, ($ag - $script:MarcoAnt).TotalSeconds, ($ag - $script:MarcoIni).TotalSeconds)); $script:MarcoAnt = $ag } catch {}
}
function Save-TemposAbertura([string]$pasta) {
    try {
        $arq = Join-Path $pasta 'abertura-tempos.txt'
        $bloco = @("==== $((Get-Date).ToString('dd/MM/yyyy HH:mm:ss')) · ROdin $OdinVersion") + @($script:TemposAbertura) + ''
        $ant = @(); if (Test-Path -LiteralPath $arq) { $ant = @(Get-Content -LiteralPath $arq -Encoding UTF8 | Select-Object -Last 300) }
        Set-Content -LiteralPath $arq -Value (@($ant) + $bloco) -Encoding UTF8
    } catch {}
}
Add-MarcoAbertura 'Início do PowerShell e permissões'
# ---------------------------------------------------------------- Segurança das pastas (1.2.18)
# O ROdin roda como administrador. Tudo o que ele carrega ou executa (C# compilado, ADB, FFmpeg, leitor de sensores...)
# precisa estar numa pasta que um programa comum, sem administrador, não consiga trocar.
# >>> seguranca-pastas
$script:SidEu = ''; try { $script:SidEu = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value } catch {}
# Usuários, Usuários autenticados, Todos, Interativo e a própria conta (um programa comum roda com ela)
$script:SidsUsuarios = @('S-1-5-32-545', 'S-1-5-11', 'S-1-1-0', 'S-1-5-4') + @($script:SidEu | Where-Object { $_ })
# donos aceitos: Administradores, SYSTEM e TrustedInstaller
$script:SidsDonos = @('S-1-5-32-544', 'S-1-5-18', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
$script:SegLog = New-Object Collections.ArrayList
function Test-DonoConfiavel([string]$Caminho) {
    try { $script:SidsDonos -contains (Get-Acl -LiteralPath $Caminho -EA Stop).GetOwner([Security.Principal.SecurityIdentifier]).Value } catch { $false }
}
function Test-GravavelPorUsuario([string]$Caminho, [switch]$IgnorarDono) {
    # $true quando uma conta sem administrador consegue criar, trocar ou apagar arquivos ali (ou mudar as permissões)
    try {
        $fs = ''; try { $fs = ([IO.DriveInfo]([IO.Path]::GetPathRoot($Caminho))).DriveFormat } catch {}
        if ($fs -and $fs -notin @('NTFS', 'ReFS')) { return $true }   # FAT/exFAT (pen drive) não têm permissões
        if (-not $IgnorarDono -and -not (Test-DonoConfiavel $Caminho)) { return $true }   # o dono sempre pode mudar as permissões
        $acl = Get-Acl -LiteralPath $Caminho -EA Stop
        # criar arquivo/pasta, apagar filho, apagar, mudar permissões, mudar dono, escrita/tudo genéricos
        $mask = 0x2 -bor 0x4 -bor 0x40 -bor 0x10000 -bor 0x40000 -bor 0x80000 -bor 0x10000000 -bor 0x40000000
        foreach ($r in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
            if ("$($r.AccessControlType)" -ne 'Allow') { continue }
            if ($r.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) { continue }
            if ($script:SidsUsuarios -contains $r.IdentityReference.Value -and ([int64]$r.FileSystemRights -band $mask)) { return $true }
        }
        $false
    } catch { $true }
}
function Protect-PastaDados([string]$Dir) {
    # trava a pasta de dados: Administradores e SYSTEM com controle total, Usuários só leitura, sem herdar do ProgramData
    if (-not (Test-Path -LiteralPath $Dir)) { New-Item -ItemType Directory -Path $Dir -Force -EA Stop | Out-Null }
    if (-not (Test-GravavelPorUsuario $Dir)) { return $true }
    $ic = "$env:SystemRoot\System32\icacls.exe"
    # o que já estava lá antes da trava pode ter sido colocado por outro programa:
    # o C# compilado é refeito sozinho, e dos motores só ficam os executáveis cujo dono é administrador, o sistema ou a própria conta
    try { Remove-Item -LiteralPath (Join-Path $Dir 'cs') -Recurse -Force -EA Stop } catch {}
    $mot = Join-Path $Dir 'motores'
    if (Test-Path -LiteralPath $mot) {
        $ok = $script:SidsDonos + @($script:SidEu)
        foreach ($f in @(Get-ChildItem -LiteralPath $mot -Recurse -File -Force -EA SilentlyContinue | Where-Object { $_.Extension -match '^\.(exe|dll|sys|bat|cmd|ps1|psm1|com|scr)$' })) {
            $o = try { (Get-Acl -LiteralPath $f.FullName -EA Stop).GetOwner([Security.Principal.SecurityIdentifier]).Value } catch { '' }
            if ($ok -notcontains $o) { try { Remove-Item -LiteralPath $f.FullName -Force -EA Stop; [void]$script:SegLog.Add("Segurança: apaguei $($f.FullName) (colocado por outra conta).") } catch {} }
        }
    }
    & $ic $Dir /setowner '*S-1-5-32-544' /T /C /Q 2>&1 | Out-Null
    & $ic $Dir /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /C /Q 2>&1 | Out-Null
    $tirar = @('*S-1-5-11', '*S-1-1-0', '*S-1-5-4', '*S-1-3-0') + @($script:SidEu | Where-Object { $_ } | ForEach-Object { "*$_" })
    & $ic $Dir /remove:g @tirar /C /Q 2>&1 | Out-Null
    if (@(Get-ChildItem -LiteralPath $Dir -Force -EA SilentlyContinue).Count) { & $ic (Join-Path $Dir '*') /reset /T /C /Q 2>&1 | Out-Null }
    $ok = -not (Test-GravavelPorUsuario $Dir)
    [void]$script:SegLog.Add($(if ($ok) { "Segurança: a pasta $Dir foi travada (só administradores alteram)." } else { "Segurança: não consegui travar a pasta $Dir." }))
    $ok
}
# >>> seguranca-pastas-fim
$script:DadosTravados = $false
if (-not $script:Portatil -and $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try {
        $dd0 = Join-Path $env:ProgramData 'Odin'; $old0 = Join-Path $env:ProgramData 'HubRennan'
        if ((Test-Path $old0) -and -not (Test-Path $dd0)) { Rename-Item $old0 'Odin' -EA SilentlyContinue }   # mantém backups da versão anterior
        $script:DadosTravados = [bool](Protect-PastaDados $dd0)
    } catch { [void]$script:SegLog.Add("Segurança: falha ao conferir a pasta de dados ($($_.Exception.Message)).") }
}
# ---------------------------------------------------------------- Modo seguro (1.2.27): conta as tentativas de abrir; depois de 2 falhas seguidas, mostra a janela simples
$script:AbArq = Join-Path $(if ($script:Portatil) { Join-Path $script:PendRaiz "dados\PCs\$env:COMPUTERNAME" } else { Join-Path $env:ProgramData 'Odin' }) 'abertura.json'
function Save-Abertura([int]$N, [string]$Falha = '') { try { @{ N = $N; Pid = $PID; Falha = $Falha; Versao = $OdinVersion } | ConvertTo-Json -Compress | Set-Content -LiteralPath $script:AbArq -Encoding UTF8 -EA Stop } catch {} }
$script:AbN = 0; $script:AbFalha = ''
# ---------------------------------------------------------------- Um ROdin só: abrir de novo mostra a janela do que já está rodando (na bandeja ou ainda carregando)
# O nome leva a pasta do programa: um ROdin em outra pasta (pendrive, versão de teste) abre separado.
# >>> um-so
function Get-NomeUnico([string]$Pasta) {
    $sha = [Security.Cryptography.SHA256]::Create()
    'Local\ROdinUnico-' + ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Pasta.TrimEnd('\').ToLowerInvariant()))) -replace '-', '').Substring(0, 16)
}
# 'primeiro': não havia outro, e este fica com o sinal em $script:RodinUnico. 'atendido': o outro recebeu o pedido. 'mudo': não respondeu a tempo.
function Enter-RodinUnico([string]$Nome, [bool]$SemMostrar, [int]$Segundos = 90) {
    for ($i = 0; $i -le $Segundos * 2; $i++) {
        $novo = $false; $ev = $null
        try { $ev = [Threading.EventWaitHandle]::new($false, [Threading.EventResetMode]::AutoReset, $Nome, [ref]$novo) } catch { return 'primeiro' }   # sem o sinal, abre como antes
        if ($novo) { $script:RodinUnico = $ev; return 'primeiro' }
        # não guarda o sinal entre as voltas: se o outro estiver fechando, o nome fica livre e este abre no lugar dele
        try { if ($SemMostrar -or ($i -and -not $ev.WaitOne(0))) { return 'atendido' }; [void]$ev.Set() } finally { $ev.Dispose() }
        Start-Sleep -Milliseconds 500
    }
    'mudo'
}
function Exit-RodinUnico { if ($script:RodinUnico) { try { $script:RodinUnico.Dispose() } catch {}; $script:RodinUnico = $null } }
# >>> um-so-fim
if (-not $Monitor -and -not $Manutencao) {
    try { if (Test-Path -LiteralPath $script:AbArq) { $ab = Get-Content -LiteralPath $script:AbArq -Raw -Encoding UTF8 | ConvertFrom-Json; $script:AbN = [int]$ab.N; $script:AbFalha = "$($ab.Falha)"
        # outra janela do ROdin ainda abrindo (dois cliques seguidos) não é falha
        if ($script:AbN -and [int]$ab.Pid -ne $PID -and (Get-Process -Id ([int]$ab.Pid) -EA SilentlyContinue | Where-Object { $_.Name -eq 'powershell' })) { $script:AbN = 0 } } } catch {}
    if ($Seguro) { $script:AbFalha = 'PEDIDO' }
    if ($Seguro -or $script:AbN -ge 2) {
        $ms = Join-Path $OdinDir 'modulos\ModoSeguro.ps1'
        if (Test-Path -LiteralPath $ms) {
            Save-Abertura $script:AbN $script:AbFalha
            $pm = Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -WindowStyle Hidden -PassThru -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ms`" -App `"$OdinDir`" -DataDir `"$(Split-Path $script:AbArq)`" -CfgDir `"$script:OdinCfgDir`" -PidRodin $PID"
            $null = $pm.Handle; $pm.WaitForExit(); if ($pm.ExitCode -ne 0) { exit 0 }
        }
        $script:AbN = 0
    }
    $unico = Enter-RodinUnico (Get-NomeUnico $OdinDir) ([bool]$Bandeja)
    if ($unico -eq 'mudo') { [void][System.Windows.MessageBox]::Show("O ROdin já está aberto, mas não está respondendo.`n`nEspere um pouco e tente de novo. Se continuar assim, feche o ROdin pelo ícone perto do relógio ou reinicie o PC.", 'ROdin') }
    if ($unico -ne 'primeiro') { exit 0 }
    Save-Abertura ($script:AbN + 1)
}
# ---------------------------------------------------------------- Partes do programa (arquivos em modulos): faltando ou cortada (o próprio Odin.ps1 também), não abre pela metade; o ROdin.exe mostra o modo seguro
$script:Partes = @(
    'Janela', 'Painel', 'CopiarUnidade', 'MeuPC', 'Limpeza', 'Otimizar', 'JogosPerfis', 'Inicializacao', 'Programas', 'RedeDrivers', 'Celular',
    'JanelasTema', 'AppsCelularTv', 'Sessoes', 'ModoPartida', 'Arquivos', 'Backup', 'Atalho', 'ContaLuz', 'LinhaTempo', 'Aparelhos', 'Avisos', 'Layout', 'Abas',
    'Monitor', 'Kits', 'Velocidade', 'Tarefas', 'ControleTv', 'Configuracoes', 'Atualizacao', 'Discos', 'Pendrive')
foreach ($pt in @('Odin.ps1') + @($script:Partes | ForEach-Object { "modulos\$_.ps1" })) {
    $ptOk = $false; try { $ptOk = [IO.File]::ReadAllText((Join-Path $OdinDir $pt)).TrimEnd().EndsWith("# fim: $(($pt -split '[\\.]')[-2])", [StringComparison]::Ordinal) } catch {}
    if (-not $ptOk) { if (-not $Monitor -and -not $Manutencao) { Save-Abertura ($script:AbN + 1) "O arquivo $pt está faltando ou danificado." }; exit 1 }
}
# ---------------------------------------------------------------- C# compilado guardado (o compilador do Windows leva ~1 s por trecho; assim só compila quando o código muda)
$script:CsCacheDir = if ($script:Portatil) { Join-Path $script:PendRaiz "dados\PCs\$env:COMPUTERNAME\cs" } else { Join-Path $env:ProgramData 'Odin\cs' }
function Add-TypeCache([string]$Nome, [string]$Codigo, [switch]$IgnoreWarnings, [string[]]$Referencias) {
    $hash = ''; $rf = @{}; if ($Referencias) { $rf.ReferencedAssemblies = $Referencias }
    try { $sha = [Security.Cryptography.SHA256]::Create(); $hash = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("$Codigo|$($PSVersionTable.PSVersion)|$([Environment]::Version)"))) -replace '-', '').Substring(0, 16) } catch {}
    $dll = if ($hash -and ($script:Portatil -or $script:DadosTravados)) { Join-Path $script:CsCacheDir "$Nome-$hash.dll" } else { $null }
    if ($dll -and (Test-Path -LiteralPath $dll) -and -not $script:Portatil -and -not (Test-DonoConfiavel $dll)) { try { Remove-Item -LiteralPath $dll -Force -EA Stop } catch { $dll = $null } }
    if ($dll -and (Test-Path -LiteralPath $dll)) {
        try { Add-Type -Path $dll -ErrorAction Stop; return } catch { try { Remove-Item -LiteralPath $dll -Force -EA SilentlyContinue } catch {} }
    }
    if ($dll) {
        try {
            New-Item -ItemType Directory -Force -Path $script:CsCacheDir -EA Stop | Out-Null
            $tmp = Join-Path $script:CsCacheDir "$Nome-$hash.$PID.novo.dll"
            Add-Type -TypeDefinition $Codigo -Language CSharp -OutputAssembly $tmp -OutputType Library -IgnoreWarnings:$IgnoreWarnings @rf -ErrorAction Stop
            if (Test-Path -LiteralPath $tmp) {
                try { Move-Item -LiteralPath $tmp -Destination $dll -Force -EA Stop } catch { $dll = $tmp }
                Add-Type -Path $dll -ErrorAction Stop
                # apaga as versões antigas desse trecho (as que estão em uso ficam para a próxima)
                foreach ($v in @(Get-ChildItem -LiteralPath $script:CsCacheDir -Filter "$Nome-*.dll" -EA SilentlyContinue)) { if ($v.FullName -ne $dll) { try { Remove-Item -LiteralPath $v.FullName -Force -EA Stop } catch {} } }
                return
            }
        } catch {
            # se o tipo já entrou nesta sessão, não compila de novo
            if ($Codigo -match 'public\s+(?:static\s+)?(?:class|struct)\s+(\w+)') { $ns = if ($Codigo -match 'namespace\s+([\w\.]+)') { "$($matches[1])." } else { '' }; if ("$ns$($matches[1])" -as [type]) { return } }
        }
    }
    Add-Type -TypeDefinition $Codigo -Language CSharp -IgnoreWarnings:$IgnoreWarnings @rf -ErrorAction Stop
}
# ---------------------------------------------------------------- Nome para a saudação
# Ordem: o que a pessoa escreveu (Configurações) > nome da conta do Windows > nome de usuário
function Get-NomeWindows {
    $n = ''
    try { $n = "$((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\LogonUI' -Name LastLoggedOnDisplayName -EA Stop).LastLoggedOnDisplayName)".Trim() } catch {}
    if (-not $n) { try { $n = "$(([adsi]"WinNT://$env:COMPUTERNAME/$env:USERNAME,user").FullName)".Trim() } catch {} }
    if (-not $n) { $n = "$env:USERNAME" }
    $n = ($n -split '\s+')[0]
    if ($n) { $n = $n.Substring(0, 1).ToUpper() + $n.Substring(1).ToLower() }
    $n
}
# ---------------------------------------------------------------- Tela de abertura (roda numa thread própria para a barra andar enquanto o ROdin carrega)
$script:Splash = $null
function Set-Splash([string]$t, [int]$p) { if ($script:Splash) { $script:Splash.Txt = $t; if ($p -gt $script:Splash.Pct) { $script:Splash.Pct = $p } } }
function Close-Splash { if ($script:Splash) { $script:Splash.Pct = 100; $script:Splash.Fim = $true } }
try {
    $spCfg = $null; $spCfgArq = if ($script:Portatil) { Join-Path $script:PendRaiz 'dados\config.json' } else { Join-Path $env:ProgramData 'Odin\config.json' }
    try { if (Test-Path -LiteralPath $spCfgArq) { $spCfg = Get-Content -LiteralPath $spCfgArq -Raw -Encoding UTF8 | ConvertFrom-Json } } catch {}
    if (-not ($Bandeja -or $Monitor -or $Manutencao) -and -not ($spCfg -and $spCfg.SemAbertura)) {
        $spClaro = $false; $spTema = "$($spCfg.Tema)"
        if ($spCfg -and $spCfg.VidroMigrado) {
            if ($spTema -eq 'Vidro claro') { $spClaro = $true }
            elseif ($spTema -eq 'Seguir o Windows') { try { $spClaro = [int](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -EA Stop).AppsUseLightTheme -eq 1 } catch {} }
        }
        $spNome = "$($spCfg.Apelido)".Trim()
        if (-not $spNome) { $spNome = Get-NomeWindows }
        $h = (Get-Date).Hour; $spOla = if ($h -lt 5) { 'Boa noite' } elseif ($h -lt 12) { 'Bom dia' } elseif ($h -lt 18) { 'Boa tarde' } else { 'Boa noite' }
        $spLogo = if ($script:Portatil) { Join-Path $script:PendRaiz "dados\PCs\$env:COMPUTERNAME\logo-256.png" } else { Join-Path $env:ProgramData 'Odin\logo-256.png' }
        $script:Splash = [hashtable]::Synchronized(@{ Txt = 'Abrindo...'; Pct = 4; Fim = $false; Claro = $spClaro; Neon = ($spTema -eq 'Neon' -and [bool]$spCfg.VidroMigrado); Ola = $(if ($spNome) { "$spOla, $spNome" } else { $spOla }); Versao = $OdinVersion; Logo = $spLogo })
        $spRs = [runspacefactory]::CreateRunspace(); $spRs.ApartmentState = 'STA'; $spRs.ThreadOptions = 'ReuseThread'; $spRs.Open()
        $spRs.SessionStateProxy.SetVariable('Sp', $script:Splash)
        $script:SplashPs = [powershell]::Create(); $script:SplashPs.Runspace = $spRs
        [void]$script:SplashPs.AddScript({
            try {
                Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
                if ($Sp.Neon) { $c = @('#061430', '#040D22', '#05122C', '#1C6EFF', '#123F9E', '#EAF2FF', '#9FB2D1', '#6E86AC', '#1A5CA8FF', '#265CA8FF') }
                elseif ($Sp.Claro) { $c = @('#F2F6F8', '#E6EFF2', '#DCE9EE', '#C7DCE3', '#C2D9E1', '#0D2B38', '#4A6670', '#7F969E', '#1A0D2B38', '#1F000000') }
                else { $c = @('#0C1D25', '#11303C', '#163A47', '#1F5E73', '#22677A', '#E6EEF1', '#9FB4BC', '#6F8790', '#1AFFFFFF', '#1FFFFFFF') }
                $x = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Title="ROdin" Width="620" Height="400" WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="NoResize"
  WindowStartupLocation="CenterScreen" ShowInTaskbar="False" Topmost="False" Opacity="0">
  <Border Margin="30" CornerRadius="24" BorderBrush="$($c[9])" BorderThickness="1" ClipToBounds="True">
    <Border.Effect><DropShadowEffect BlurRadius="34" ShadowDepth="10" Opacity="0.45" Color="#000000"/></Border.Effect>
    <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="$($c[0])" Offset="0"/><GradientStop Color="$($c[1])" Offset="0.45"/><GradientStop Color="$($c[2])" Offset="1"/></LinearGradientBrush></Border.Background>
    <Grid ClipToBounds="True">
      <Ellipse Width="280" Height="280" Margin="-80,-110,0,0" HorizontalAlignment="Left" VerticalAlignment="Top" Fill="$($c[3])" Opacity="0.7"><Ellipse.Effect><BlurEffect Radius="70"/></Ellipse.Effect></Ellipse>
      <Ellipse Width="260" Height="260" Margin="0,0,-90,-120" HorizontalAlignment="Right" VerticalAlignment="Bottom" Fill="$($c[4])" Opacity="0.6"><Ellipse.Effect><BlurEffect Radius="70"/></Ellipse.Effect></Ellipse>
      <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" Margin="0,-8,0,0">
        <Border x:Name="bdLogo" Width="92" Height="92" CornerRadius="22" HorizontalAlignment="Center">
          <Border.Effect><DropShadowEffect BlurRadius="36" ShadowDepth="0" Opacity="0.75" Color="#4F8CFF"/></Border.Effect>
          <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#4F8CFF" Offset="0"/><GradientStop Color="#6A3FD9" Offset="1"/></LinearGradientBrush></Border.Background>
          <Grid><TextBlock x:Name="tRuna" Text="&#x16A8;" FontSize="60" FontWeight="Bold" Foreground="White" HorizontalAlignment="Center" VerticalAlignment="Center" FontFamily="Segoe UI Historic, Segoe UI Symbol"/>
            <Image x:Name="imgLogo" Stretch="Uniform"/></Grid>
          <Border.RenderTransform><ScaleTransform x:Name="scLogo" ScaleX="0.85" ScaleY="0.85" CenterX="46" CenterY="46"/></Border.RenderTransform>
        </Border>
        <TextBlock Text="ROdin" FontSize="40" FontWeight="Bold" Foreground="$($c[5])" HorizontalAlignment="Center" Margin="0,16,0,0" FontFamily="Segoe UI Variable Display, Segoe UI"/>
        <TextBlock x:Name="tOla" FontSize="14" Foreground="$($c[6])" HorizontalAlignment="Center" Margin="0,2,0,0"/>
        <Border Width="300" Height="4" CornerRadius="2" Background="$($c[8])" Margin="0,30,0,0" HorizontalAlignment="Center" ClipToBounds="True">
          <Border x:Name="bdBarra" Width="0" HorizontalAlignment="Left" CornerRadius="2">
            <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#4F8CFF" Offset="0"/><GradientStop Color="#5FB3CF" Offset="1"/></LinearGradientBrush></Border.Background>
          </Border>
        </Border>
        <TextBlock x:Name="tTxt" FontSize="12.5" Foreground="$($c[6])" HorizontalAlignment="Center" Margin="0,10,0,0"/>
      </StackPanel>
      <TextBlock x:Name="tVer" FontSize="11.5" Foreground="$($c[7])" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="22,0,0,14"/>
    </Grid>
  </Border>
</Window>
"@
                $w = [Windows.Markup.XamlReader]::Parse($x)
                $tOla = $w.FindName('tOla'); $tTxt = $w.FindName('tTxt'); $tVer = $w.FindName('tVer'); $bar = $w.FindName('bdBarra'); $img = $w.FindName('imgLogo'); $sc = $w.FindName('scLogo'); $runa = $w.FindName('tRuna'); $bdL = $w.FindName('bdLogo')
                $tOla.Text = $Sp.Ola; $tVer.Text = "versão $($Sp.Versao)"
                if ($Sp.Logo -and (Test-Path -LiteralPath $Sp.Logo)) {
                    try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = New-Object Uri($Sp.Logo); $bi.EndInit(); $img.Source = $bi; $runa.Visibility = 'Collapsed'; $bdL.Background = [Windows.Media.Brushes]::Transparent } catch {}
                }
                $ini = Get-Date; $script:larg = 0.0; $script:saindo = $false
                $w.Add_Loaded({
                    $ez = New-Object Windows.Media.Animation.CubicEase; $ez.EasingMode = 'EaseOut'
                    $w.BeginAnimation([Windows.Window]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(0, 1, [TimeSpan]::FromMilliseconds(220))))
                    foreach ($pp in @([Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty)) { $a = New-Object Windows.Media.Animation.DoubleAnimation(0.85, 1, [TimeSpan]::FromMilliseconds(420)); $a.EasingFunction = $ez; $sc.BeginAnimation($pp, $a) }
                })
                $tm = New-Object Windows.Threading.DispatcherTimer; $tm.Interval = [TimeSpan]::FromMilliseconds(30)
                $tm.Add_Tick({
                    try {
                        $tTxt.Text = "$($Sp.Txt)"
                        $alvo = 300.0 * [math]::Min(100, [math]::Max(0, [double]$Sp.Pct)) / 100
                        # anda devagar sozinha entre as etapas, para não parecer travada
                        if ($alvo -lt 285 -and $script:larg -ge $alvo - 2) { $alvo = [math]::Min(285, $script:larg + 0.25) }
                        $script:larg += ($alvo - $script:larg) * 0.18; $bar.Width = [math]::Max(0, $script:larg)
                        if (-not $script:saindo -and ($Sp.Fim -or ((Get-Date) - $ini).TotalSeconds -gt 45)) {
                            $script:saindo = $true
                            $an = New-Object Windows.Media.Animation.DoubleAnimation(1, 0, [TimeSpan]::FromMilliseconds(260))
                            $an.Add_Completed({ try { $tm.Stop(); $w.Close() } catch {} })
                            $w.BeginAnimation([Windows.Window]::OpacityProperty, $an)
                        }
                    } catch {}
                })
                $tm.Start()
                [void]$w.ShowDialog()
            } catch {}
        })
        $script:SplashAsync = $script:SplashPs.BeginInvoke()
    }
} catch { $script:Splash = $null }
Set-Splash 'Carregando os módulos...' 12
# O conversor separado foi removido: apaga os arquivos dele que ficaram da versão anterior
foreach ($velho in @('Conversor.ps1', 'Iniciar Conversor.bat')) { try { $pv = Join-Path $OdinDir $velho; if (Test-Path -LiteralPath $pv) { Remove-Item -LiteralPath $pv -Force -EA Stop } } catch {} }
. (Join-Path $OdinDir 'modulos\OverlayControle.ps1')
. (Join-Path $OdinDir 'modulos\OverlayAjustes.ps1')
. (Join-Path $OdinDir 'modulos\Torrent.ps1')
. (Join-Path $OdinDir 'modulos\Navegador.ps1')
. (Join-Path $OdinDir 'modulos\Conversor.ps1')
. (Join-Path $OdinDir 'modulos\GravarTela.ps1')
. (Join-Path $OdinDir 'modulos\Perifericos.ps1')
Add-MarcoAbertura 'Módulos (Converter, Gravar tela, Overlay, Periféricos)'

$NativeCs = @'
using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Net;
namespace OdinNative { public static class AppId { [DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id); } }

namespace OdinNative
{
    public static class Mem
    {
        [StructLayout(LayoutKind.Sequential, Pack = 4)]
        struct TP { public int Count; public long Luid; public int Attr; }
        [DllImport("ntdll.dll")] static extern int NtSetSystemInformation(int cls, ref int info, int len);
        [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr h, uint acc, out IntPtr tok);
        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
        [DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr tok, bool dis, ref TP n, int len, IntPtr p, IntPtr r);
        [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
        [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);

        static void Enable(string name)
        {
            IntPtr t;
            if (!OpenProcessToken(GetCurrentProcess(), 0x28, out t)) return;
            TP tp = new TP(); tp.Count = 1; tp.Attr = 2;
            long luid;
            LookupPrivilegeValue(null, name, out luid);
            tp.Luid = luid;
            AdjustTokenPrivileges(t, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
            CloseHandle(t);
        }
        // Retorna 0 em caso de sucesso (NTSTATUS)
        public static int PurgeStandby()
        {
            Enable("SeProfileSingleProcessPrivilege");
            int cmd = 4; // MemoryPurgeStandbyList
            return NtSetSystemInformation(80, ref cmd, 4);
        }
    }

    public static class Bench
    {
        static bool IsPrime(int n)
        {
            if (n < 2) return false;
            if ((n & 1) == 0) return n == 2;
            for (int i = 3; (long)i * i <= n; i += 2) if (n % i == 0) return false;
            return true;
        }
        static long Work(int ms)
        {
            var sw = System.Diagnostics.Stopwatch.StartNew();
            long ops = 0; int n = 1000000; long found = 0;
            while (sw.ElapsedMilliseconds < ms)
            {
                for (int k = 0; k < 1000; k++) { if (IsPrime(n)) found++; n++; if (n > 3000000) n = 1000000; }
                ops += 1000;
            }
            if (found < 0) ops = 0;
            return ops;
        }
        public static double Single(int ms) { return Work(ms) / (ms / 1000.0); }
        public static double Multi(int ms)
        {
            int c = Environment.ProcessorCount;
            long[] r = new long[c];
            Thread[] ts = new Thread[c];
            for (int i = 0; i < c; i++)
            {
                int idx = i;
                ts[i] = new Thread(() => { r[idx] = Work(ms); });
                ts[i].Start();
            }
            long total = 0;
            for (int i = 0; i < c; i++) { ts[i].Join(); total += r[i]; }
            return total / (ms / 1000.0);
        }
        // GB/s de cópia de memória
        public static double Ram(int ms)
        {
            byte[] a = new byte[256 << 20], b = new byte[256 << 20];
            for (int i = 0; i < a.Length; i += 4096) a[i] = (byte)i;
            Buffer.BlockCopy(a, 0, b, 0, a.Length);
            var sw = System.Diagnostics.Stopwatch.StartNew();
            double bytes = 0;
            while (sw.ElapsedMilliseconds < ms) { Buffer.BlockCopy(a, 0, b, 0, a.Length); bytes += a.Length; }
            return bytes / sw.Elapsed.TotalSeconds / 1e9;
        }
    }

    public static class Files
    {
        static bool IsLink(string d)
        {
            try { return (new DirectoryInfo(d).Attributes & FileAttributes.ReparsePoint) != 0; } catch { return true; }
        }
        public static long DirSize(string p)
        {
            long s = 0;
            var st = new Stack<string>(); st.Push(p);
            while (st.Count > 0)
            {
                string d = st.Pop();
                try { foreach (var f in Directory.GetFiles(d)) { try { s += new FileInfo(f).Length; } catch { } } } catch { }
                try { foreach (var sd in Directory.GetDirectories(d)) { if (!IsLink(sd)) st.Push(sd); } } catch { }
            }
            return s;
        }
        public static List<string> AllFiles(string root, long minSize)
        {
            var r = new List<string>();
            var st = new Stack<string>(); st.Push(root);
            while (st.Count > 0)
            {
                string d = st.Pop();
                try { foreach (var f in Directory.GetFiles(d)) { try { if (new FileInfo(f).Length >= minSize) r.Add(f); } catch { } } } catch { }
                try { foreach (var sd in Directory.GetDirectories(d)) { if (!IsLink(sd)) st.Push(sd); } } catch { }
            }
            return r;
        }
        public static string Hash(string f, bool partial)
        {
            using (var md5 = MD5.Create())
            using (var fs = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite, 1 << 20))
            {
                byte[] h;
                if (partial) { var buf = new byte[65536]; int n = fs.Read(buf, 0, buf.Length); h = md5.ComputeHash(buf, 0, n); }
                else h = md5.ComputeHash(fs);
                return BitConverter.ToString(h);
            }
        }
        public static List<List<string>> Duplicates(string root, long min)
        {
            var bySize = new Dictionary<long, List<string>>();
            foreach (var f1 in AllFiles(root, min))
            {
                long len;
                try { len = new FileInfo(f1).Length; } catch { continue; }
                List<string> g1;
                if (!bySize.TryGetValue(len, out g1)) { g1 = new List<string>(); bySize[len] = g1; }
                g1.Add(f1);
            }
            var res = new List<List<string>>();
            foreach (var kv in bySize)
            {
                if (kv.Value.Count < 2) continue;
                var byPart = new Dictionary<string, List<string>>();
                foreach (var f2 in kv.Value)
                {
                    string h2;
                    try { h2 = Hash(f2, true); } catch { continue; }
                    List<string> g2;
                    if (!byPart.TryGetValue(h2, out g2)) { g2 = new List<string>(); byPart[h2] = g2; }
                    g2.Add(f2);
                }
                foreach (var pg in byPart.Values)
                {
                    if (pg.Count < 2) continue;
                    if (kv.Key <= 65536) { res.Add(pg); continue; }
                    var byFull = new Dictionary<string, List<string>>();
                    foreach (var f3 in pg)
                    {
                        string h3;
                        try { h3 = Hash(f3, false); } catch { continue; }
                        List<string> g3;
                        if (!byFull.TryGetValue(h3, out g3)) { g3 = new List<string>(); byFull[h3] = g3; }
                        g3.Add(f3);
                    }
                    foreach (var fg in byFull.Values) if (fg.Count > 1) res.Add(fg);
                }
            }
            return res;
        }
    }

    public static class Win
    {
        [StructLayout(LayoutKind.Sequential)] struct MARGINS { public int l, r, t, b; }
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int val, int size);
        [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref MARGINS m);
        public static int Escuro = 1;
        public static void DarkTitle(IntPtr h) { int v = Escuro; DwmSetWindowAttribute(h, 20, ref v, 4); }
        public static void Caption(IntPtr h, int cor) { DwmSetWindowAttribute(h, 35, ref cor, 4); }
        public static int Mica(IntPtr h)
        {
            MARGINS m = new MARGINS(); m.l = -1; m.r = -1; m.t = -1; m.b = -1;
            DwmExtendFrameIntoClientArea(h, ref m);
            int v = 2; return DwmSetWindowAttribute(h, 38, ref v, 4);
        }
        [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
        [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
        public static void ClickThrough(IntPtr h)
        {
            int ex = GetWindowLong(h, -20);
            SetWindowLong(h, -20, ex | 0x20 | 0x80000 | 0x80 | 0x08000000);
        }
    }

    public static class Ocio
    {
        [StructLayout(LayoutKind.Sequential)] struct LII { public uint cbSize; public uint dwTime; }
        [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LII p);
        public static int Segundos()
        {
            LII l = new LII(); l.cbSize = (uint)Marshal.SizeOf(typeof(LII));
            if (!GetLastInputInfo(ref l)) return 0;
            return (int)(((uint)Environment.TickCount - l.dwTime) / 1000);
        }
    }

    public static class RawMouse
    {
        [StructLayout(LayoutKind.Sequential)]
        struct RID { public ushort Page; public ushort Usage; public uint Flags; public IntPtr Target; }
        [DllImport("user32.dll", SetLastError = true)] static extern bool RegisterRawInputDevices(RID[] d, uint n, uint size);
        public static long Count;
        public static bool Register(IntPtr hwnd)
        {
            var r = new RID[1];
            r[0].Page = 1; r[0].Usage = 2; r[0].Flags = 0x100; r[0].Target = hwnd;
            return RegisterRawInputDevices(r, 1, (uint)Marshal.SizeOf(typeof(RID)));
        }
        public static IntPtr Hook(IntPtr hwnd, int msg, IntPtr w, IntPtr l, ref bool handled)
        {
            if (msg == 0x00FF) Interlocked.Increment(ref Count);
            return IntPtr.Zero;
        }
    }

    public static class Drop
    {
        [DllImport("shell32.dll")] static extern void DragAcceptFiles(IntPtr h, bool a);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern uint DragQueryFile(IntPtr hDrop, uint i, StringBuilder f, uint n);
        [DllImport("shell32.dll")] static extern void DragFinish(IntPtr h);
        [DllImport("user32.dll")] static extern bool ChangeWindowMessageFilterEx(IntPtr h, uint msg, uint action, IntPtr p);
        static List<string> pending = new List<string>();
        public static void Enable(IntPtr h)
        {
            ChangeWindowMessageFilterEx(h, 0x233, 1, IntPtr.Zero);
            ChangeWindowMessageFilterEx(h, 0x4A, 1, IntPtr.Zero);
            ChangeWindowMessageFilterEx(h, 0x49, 1, IntPtr.Zero);
            DragAcceptFiles(h, true);
        }
        public static IntPtr Hook(IntPtr hwnd, int msg, IntPtr w, IntPtr l, ref bool handled)
        {
            if (msg == 0x233)
            {
                uint n = DragQueryFile(w, 0xFFFFFFFF, null, 0);
                for (uint i = 0; i < n; i++)
                {
                    var sb = new StringBuilder(1024);
                    DragQueryFile(w, i, sb, 1024);
                    lock (pending) pending.Add(sb.ToString());
                }
                DragFinish(w);
                handled = true;
            }
            return IntPtr.Zero;
        }
        public static string[] Take() { lock (pending) { var a = pending.ToArray(); pending.Clear(); return a; } }
    }


    public static class Speed
    {
        // Estado lido pela interface (também preenchido pelo modo Ookla)
        public static volatile int Phase;          // 0 parado, 1 ping, 2 download, 3 upload, 4 concluído, 5 erro
        public static double CurMbps, DownMbps, UpMbps, PingIdle, PingDown, PingUp, Jitter, Progress;
        public static string Error = "";
        public static int Streams;
        static long bytes;
        static volatile bool running;
        static List<double> loaded = new List<double>();

        public static string Base = "https://speed.cloudflare.com";

        static HttpWebRequest Req(string url, string method)
        {
            var r = (HttpWebRequest)WebRequest.Create(url);
            r.Method = method; r.Timeout = 15000; r.ReadWriteTimeout = 15000; r.KeepAlive = true;
            r.Proxy = WebRequest.DefaultWebProxy; r.UserAgent = "ROdin-SpeedTest/1.0";
            return r;
        }
        static double Latency()
        {
            var sw = System.Diagnostics.Stopwatch.StartNew();
            var r = Req(Base + "/__down?bytes=0&r=" + Guid.NewGuid().ToString("N"), "GET");
            using (var resp = (HttpWebResponse)r.GetResponse()) { }
            double ms = sw.Elapsed.TotalMilliseconds;
            return ms;
        }
        public static string Meta()
        {
            var r = Req(Base + "/meta", "GET");
            using (var resp = (HttpWebResponse)r.GetResponse())
            using (var sr = new StreamReader(resp.GetResponseStream())) return sr.ReadToEnd();
        }
        public static void Start(int seconds)
        {
            if (running) return;
            running = true;
            var t = new Thread(() => Run(seconds)); t.IsBackground = true; t.Start();
        }
        public static void Stop() { running = false; }

        static double Measure(int seconds, bool upload, int streams)
        {
            bytes = 0; CurMbps = 0; Streams = streams;
            var sw = System.Diagnostics.Stopwatch.StartNew();
            var workers = new List<Thread>();
            byte[] payload = new byte[4 << 20];
            new Random().NextBytes(payload);
            for (int i = 0; i < streams; i++)
            {
                var w = new Thread(() =>
                {
                    var buf = new byte[1 << 16];
                    while (running && sw.Elapsed.TotalSeconds < seconds)
                    {
                        try
                        {
                            if (!upload)
                            {
                                var r = Req(Base + "/__down?bytes=50000000&r=" + Guid.NewGuid().ToString("N"), "GET");
                                using (var resp = r.GetResponse())
                                using (var st = resp.GetResponseStream())
                                {
                                    int n;
                                    while (running && sw.Elapsed.TotalSeconds < seconds && (n = st.Read(buf, 0, buf.Length)) > 0) Interlocked.Add(ref bytes, n);
                                    if (sw.Elapsed.TotalSeconds >= seconds) r.Abort();
                                }
                            }
                            else
                            {
                                var r = Req(Base + "/__up?r=" + Guid.NewGuid().ToString("N"), "POST");
                                r.ContentType = "application/octet-stream"; r.ContentLength = payload.Length; r.AllowWriteStreamBuffering = false;
                                using (var st = r.GetRequestStream())
                                {
                                    for (int off = 0; off < payload.Length && running && sw.Elapsed.TotalSeconds < seconds; off += 65536)
                                    {
                                        int len = Math.Min(65536, payload.Length - off);
                                        st.Write(payload, off, len); Interlocked.Add(ref bytes, len);
                                    }
                                }
                                if (sw.Elapsed.TotalSeconds >= seconds) { r.Abort(); break; }
                                using (var resp = r.GetResponse()) { }
                            }
                        }
                        catch { if (!running) break; Thread.Sleep(100); }
                    }
                });
                w.IsBackground = true; w.Start(); workers.Add(w);
            }
            // Latência com carga (em paralelo)
            var lat = new List<double>();
            var lt = new Thread(() =>
            {
                while (running && sw.Elapsed.TotalSeconds < seconds)
                {
                    try { double l = Latency(); lock (lat) lat.Add(l); } catch { }
                    Thread.Sleep(400);
                }
            });
            lt.IsBackground = true; lt.Start();
            // Amostragem: velocidade instantânea (janela de 1 s) e média após o aquecimento
            var hist = new List<KeyValuePair<double, long>>();
            double warm = seconds * 0.25; long warmBytes = -1; double warmT = 0;
            while (running && sw.Elapsed.TotalSeconds < seconds)
            {
                Thread.Sleep(150);
                double t = sw.Elapsed.TotalSeconds; long b = Interlocked.Read(ref bytes);
                hist.Add(new KeyValuePair<double, long>(t, b));
                while (hist.Count > 1 && t - hist[0].Key > 1.0) hist.RemoveAt(0);
                double dt = t - hist[0].Key;
                if (dt > 0.2) CurMbps = (b - hist[0].Value) * 8 / dt / 1e6;
                if (warmBytes < 0 && t >= warm) { warmBytes = b; warmT = t; }
                Progress = Math.Min(1.0, t / seconds);
            }
            double total = sw.Elapsed.TotalSeconds; long end = Interlocked.Read(ref bytes);
            foreach (var w in workers) w.Join(3000);
            lt.Join(2000);
            lock (lat) { loaded = new List<double>(lat); }
            if (warmBytes < 0) { warmBytes = 0; warmT = 0; }
            return (end - warmBytes) * 8 / Math.Max(0.5, total - warmT) / 1e6;
        }
        static double Median(List<double> l) { if (l.Count == 0) return 0; var c = new List<double>(l); c.Sort(); return c[c.Count / 2]; }

        static void Run(int seconds)
        {
            try
            {
                ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
                ServicePointManager.DefaultConnectionLimit = 64;
                ServicePointManager.Expect100Continue = false;
                Error = ""; DownMbps = 0; UpMbps = 0; PingIdle = 0; PingDown = 0; PingUp = 0; Jitter = 0; CurMbps = 0; Progress = 0;
                Phase = 1;
                Latency(); // aquece a conexão (DNS + TLS)
                var p = new List<double>();
                for (int i = 0; i < 12 && running; i++) { try { p.Add(Latency()); } catch { } Thread.Sleep(80); }
                if (p.Count == 0) throw new Exception("Sem resposta do servidor de teste.");
                var srt = new List<double>(p); srt.Sort();
                PingIdle = srt[0];
                double j = 0; for (int i = 1; i < p.Count; i++) j += Math.Abs(p[i] - p[i - 1]);
                Jitter = p.Count > 1 ? j / (p.Count - 1) : 0;
                Phase = 2;
                DownMbps = Measure(seconds, false, 8); PingDown = Median(loaded); CurMbps = DownMbps;
                Thread.Sleep(400);
                Phase = 3;
                UpMbps = Measure(seconds, true, 6); PingUp = Median(loaded); CurMbps = UpMbps;
                Phase = running ? 4 : 0;
            }
            catch (Exception ex) { Error = ex.Message; Phase = 5; }
            finally { running = false; }
        }
    }

    public static class Audio
    {
        [DllImport("winmm.dll", CharSet = CharSet.Unicode)] static extern int mciSendString(string cmd, StringBuilder ret, int len, IntPtr cb);
        public static int Mci(string c) { return mciSendString(c, null, 0, IntPtr.Zero); }
        // canal: 0 = esquerdo, 1 = direito, 2 = ambos
        public static byte[] Tone(int freq, double secs, int channel)
        {
            int rate = 44100; int n = (int)(rate * secs); int dataLen = n * 4;
            var ms = new MemoryStream(); var bw = new BinaryWriter(ms);
            bw.Write(Encoding.ASCII.GetBytes("RIFF")); bw.Write(36 + dataLen); bw.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
            bw.Write(16); bw.Write((short)1); bw.Write((short)2); bw.Write(rate); bw.Write(rate * 4); bw.Write((short)4); bw.Write((short)16);
            bw.Write(Encoding.ASCII.GetBytes("data")); bw.Write(dataLen);
            for (int i = 0; i < n; i++)
            {
                double env = Math.Min(1.0, Math.Min(i, n - i) / 2000.0);
                short v = (short)(Math.Sin(2 * Math.PI * freq * i / rate) * 12000 * env);
                bw.Write(channel != 1 ? v : (short)0);
                bw.Write(channel != 0 ? v : (short)0);
            }
            bw.Flush();
            return ms.ToArray();
        }
    }
}

'@
$NativeErr = $null
try { Add-TypeCache 'Nativo' $NativeCs -IgnoreWarnings } catch { $NativeErr = $_.Exception.Message }
# a barra de tarefas mostra o ROdin (e não o PowerShell); o atalho do instalador usa o mesmo nome
try { [void][OdinNative.AppId]::SetCurrentProcessExplicitAppUserModelID('Rennan.ROdin') } catch {}
Add-MarcoAbertura 'Código nativo (C#)'

# Esconde a janela do console
try {
    Add-TypeCache 'Console' @'
using System; using System.Runtime.InteropServices;
namespace Native { public static class Win {
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
} }
'@
    if (-not $Visivel) { [void][Native.Win]::ShowWindow([Native.Win]::GetConsoleWindow(), 0) }
} catch {}

$DataDir = if ($script:Portatil) { Join-Path $script:PendRaiz "dados\PCs\$env:COMPUTERNAME" } else { Join-Path $env:ProgramData 'Odin' }
$script:PenPrimeira = $script:Portatil -and -not (Test-Path $DataDir)
$CfgPath = if ($script:Portatil) { Join-Path $script:PendRaiz 'dados\config.json' } else { Join-Path $DataDir 'config.json' }
$OldDir = Join-Path $env:ProgramData 'HubRennan'
if ((Test-Path $OldDir) -and -not (Test-Path $DataDir)) { Rename-Item $OldDir 'Odin' -EA SilentlyContinue }  # mantém backups da versão anterior
if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
$BackupFile = Join-Path $DataDir 'desfazer.json'
$HistFile   = Join-Path $DataDir 'historico.json'
$LogFile    = Join-Path $DataDir 'log.txt'

# ---------------------------------------------------------------- Infra de tarefas em segundo plano
$LogQ = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
$ResQ = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
$Sync = [hashtable]::Synchronized(@{ Run = $true; Stats = $null; Adb = $null; Serial = $null; Prog = [hashtable]::Synchronized(@{}); Comecou = [hashtable]::Synchronized(@{}); CelDesl = [hashtable]::Synchronized(@{}); TipoFixo = @{}; TipoVisto = [hashtable]::Synchronized(@{}); Criadas = [hashtable]::Synchronized(@{}); TickEtapa = ''; TickIni = $null })
$script:Jobs = New-Object System.Collections.ArrayList
$Handlers = @{}   # resultados das tarefas em segundo plano; cada parte do ROdin registra os seus

$Prelude = @'
$ProgressPreference = 'SilentlyContinue'
function Log([string]$m) { $LogQ.Enqueue(("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m)) }
foreach ($m0 in @($script:SegLog)) { Log $m0 }
# ---------------------------------------------------------------- Motores oficiais, conferidos (1.2.19)
# O ROdin só executa um programa auxiliar em dois casos:
#  1) ele mesmo baixou da fonte oficial, conferiu (hash publicado, hash fixo ou assinatura digital) e guardou na pasta travada;
#  2) está numa pasta que só administradores alteram (ex.: Arquivos de Programas).
# Nada é executado nem copiado de pastas do usuário (winget em AppData, por exemplo).
$script:MotoresOficiais = [ordered]@{
    ffmpeg     = @{ Nome = 'FFmpeg'; Para = 'Vídeo, áudio e gravar tela'; Repo = 'BtbN/FFmpeg-Builds'; Arq = '^ffmpeg-master-latest-win64-gpl-shared\.zip$'; Pasta = 'ffmpeg'; Exe = 'ffmpeg.exe' }
    ytdlp      = @{ Nome = 'yt-dlp'; Para = 'Baixar vídeos'; Repo = 'yt-dlp/yt-dlp'; Arq = '^yt-dlp\.exe$'; Pasta = 'yt-dlp'; Exe = 'yt-dlp.exe'
        Junto = @{ Nome = 'Deno (usado pelo yt-dlp)'; Repo = 'denoland/deno'; Arq = '^deno-x86_64-pc-windows-msvc\.zip$'; Exe = 'deno.exe' } }
    aria2      = @{ Nome = 'aria2'; Para = 'Modo turbo dos downloads e torrents'; Url = 'https://github.com/aria2/aria2/releases/download/release-1.37.0/aria2-1.37.0-win-64bit-build1.zip'; Sha = '67d015301eef0b612191212d564c5bb0a14b5b9c4796b76454276a4d28d9b288'; Pasta = 'aria2'; Exe = 'aria2c.exe' }
    adb        = @{ Nome = 'ADB'; Para = 'Celular e TV Android'; Google = 'platform-tools'; Assin = 'Google LLC'; Pasta = 'platform-tools'; Exe = 'adb.exe' }
    scrcpy     = @{ Nome = 'scrcpy'; Para = 'Ver a tela do celular'; Repo = 'Genymobile/scrcpy'; Arq = '^scrcpy-win64-v[\d\.]+\.zip$'; Pasta = 'scrcpy'; Exe = 'scrcpy.exe' }
    presentmon = @{ Nome = 'PresentMon'; Para = 'Medir o FPS'; Repo = 'GameTechDev/PresentMon'; Arq = '^PresentMon-[\d\.]+-x64\.exe$'; Assin = 'Intel Corporation'; Pasta = 'presentmon'; Exe = 'PresentMon*.exe' }
    speedtest  = @{ Nome = 'Speedtest CLI'; Para = 'Teste de velocidade da Ookla'; Url = 'https://install.speedtest.net/app/cli/ookla-speedtest-1.2.0-win64.zip'; Sha = '13e3d888b845d301a556419e31f14ab9bff57e3f06089ef2fd3bdc9ba6841efa'; Pasta = 'speedtest'; Exe = 'speedtest.exe' }
    lhm        = @{ Nome = 'Leitor de sensores (LibreHardwareMonitor)'; Para = 'Temperaturas'; Repo = 'LibreHardwareMonitor/LibreHardwareMonitor'; Arq = '^LibreHardwareMonitor\.zip$'; Pasta = 'lhm'; Exe = 'LibreHardwareMonitorLib.dll' }
    navegador  = @{ Nome = 'Navegador (WebView2)'; Para = 'Navegador da página Downloads'; Url = 'https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/1.0.4443.33/microsoft.web.webview2.1.0.4443.33.nupkg'; Sha = 'a570cb0767db31c525040c4f889aa32cedbd71ff92d5fc2e0e98b85f9530d44b'; Assin = 'Microsoft Corporation'; Pasta = 'navegador'; Exe = 'Microsoft.Web.WebView2.Core.dll'
        Pegar = @('lib/net462/Microsoft.Web.WebView2.Core.dll', 'lib/net462/Microsoft.Web.WebView2.Wpf.dll', 'runtimes/win-x64/native/WebView2Loader.dll') }   # do pacote inteiro, só estes
}
# Funções usadas aqui e dentro das tarefas em segundo plano (vão como texto)
$script:MotorFuncoes = {
# >>> motores-oficiais
function Get-MotorOrigem($m) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    # de onde baixar e qual a impressão digital publicada pela própria fonte
    if ($m.Sha) { return @{ Url = $m.Url; Algo = 'SHA256'; Hash = $m.Sha; Versao = '' } }
    if ($m.Google) {
        $wc = New-Object Net.WebClient; $x = [xml]([Text.Encoding]::UTF8.GetString($wc.DownloadData('https://dl.google.com/android/repository/repository2-3.xml')).TrimStart([char]0xFEFF))
        $mel = $null
        foreach ($p in @($x.DocumentElement.remotePackage | Where-Object { $_.path -eq $m.Google -and "$($_.channelRef.ref)" -in @('', 'channel-0') })) {
            $a = @($p.archives.archive | Where-Object { $_.'host-os' -eq 'windows' })[0]; if (-not $a) { continue }
            $v = [version]("{0}.{1}.{2}" -f [int]$p.revision.major, [int]$p.revision.minor, [int]$p.revision.micro)
            $sum = $a.complete.checksum; if ($sum -isnot [string]) { $sum = $sum.InnerText }
            if (-not $p.revision.preview -and (-not $mel -or $v -gt $mel.V)) { $mel = @{ V = $v; Url = 'https://dl.google.com/android/repository/' + $a.complete.url; Hash = "$sum".Trim() } }
        }
        if (-not $mel) { throw 'a lista oficial do Google não trouxe o pacote do Windows' }
        return @{ Url = $mel.Url; Algo = 'SHA1'; Hash = $mel.Hash; Versao = "$($mel.V)" }
    }
    $r = Invoke-RestMethod -Uri "https://api.github.com/repos/$($m.Repo)/releases/latest" -Headers @{ 'User-Agent' = 'ROdin' } -TimeoutSec 40
    $as = @($r.assets | Where-Object { $_.name -match $m.Arq })[0]
    if (-not $as) { throw "a versão $($r.tag_name) não tem o arquivo esperado" }
    if ("$($as.digest)" -notmatch '^sha256:([0-9a-fA-F]{64})$') { throw 'a fonte oficial não publicou a impressão digital deste arquivo' }
    @{ Url = [string]$as.browser_download_url; Algo = 'SHA256'; Hash = $matches[1]; Versao = [string]$r.tag_name }
}
function Test-MotorPacote([string]$Arquivo, [string]$Algo, [string]$Hash) {
    if (-not $Hash) { return $false }
    (Get-FileHash -LiteralPath $Arquivo -Algorithm $Algo -EA Stop).Hash -eq $Hash
}
function Test-MotorAssinatura([string]$Arquivo, [string]$Empresa) {
    $s = Get-AuthenticodeSignature -LiteralPath $Arquivo
    "$($s.Status)" -eq 'Valid' -and "$($s.SignerCertificate.Subject)" -match ('(^|,\s*)O="?' + [regex]::Escape($Empresa) + '"?(,|$)')
}
function Save-MotorConferido($m, $orig, [string]$Destino) {
    # baixa para dentro da pasta protegida, confere e só então abre o pacote
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $ProgressPreference = 'SilentlyContinue'
    $tmp = "$Destino-tmp"; New-Item -ItemType Directory -Force -Path $tmp, $Destino -EA Stop | Out-Null
    try {
        $nomeArq = [IO.Path]::GetFileName(([uri]$orig.Url).LocalPath); $pac = Join-Path $tmp $nomeArq
        Invoke-WebRequest -Uri $orig.Url -OutFile $pac -UseBasicParsing -Headers @{ 'User-Agent' = 'ROdin' }
        if (-not (Test-MotorPacote $pac $orig.Algo $orig.Hash)) { throw 'o arquivo baixado não bate com a impressão digital oficial; foi apagado e nada foi instalado' }
        if ($nomeArq -match '\.(zip|nupkg)$') {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $x = Join-Path $tmp 'x'
            if ($m.Pegar) {
                New-Item -ItemType Directory -Force -Path $x -EA Stop | Out-Null; $z = [IO.Compression.ZipFile]::OpenRead($pac)
                try { foreach ($q in $m.Pegar) { $en = $z.GetEntry($q); if (-not $en) { throw "não achei $q no pacote" }; [IO.Compression.ZipFileExtensions]::ExtractToFile($en, (Join-Path $x $en.Name)) } } finally { $z.Dispose() }
            } else { [IO.Compression.ZipFile]::ExtractToDirectory($pac, $x) }
            $exe = @(Get-ChildItem -LiteralPath $x -Recurse -File -Filter $m.Exe)[0]; if (-not $exe) { throw "não achei $($m.Exe) no pacote" }
            if ($m.Assin -and -not (Test-MotorAssinatura $exe.FullName $m.Assin)) { throw "a assinatura digital de $($exe.Name) não é da $($m.Assin); foi apagado e nada foi instalado" }
            Get-ChildItem -LiteralPath $exe.DirectoryName -Force | Move-Item -Destination $Destino -Force -EA Stop
            $nomeExe = $exe.Name
        } else {
            if ($m.Assin -and -not (Test-MotorAssinatura $pac $m.Assin)) { throw "a assinatura digital de $nomeArq não é da $($m.Assin); foi apagado e nada foi instalado" }
            Move-Item -LiteralPath $pac -Destination $Destino -Force -EA Stop; $nomeExe = $nomeArq
        }
        $nomeExe
    } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue }
}
function Find-MotorOficial([string]$Base, [string]$Pasta) {
    # a mais nova das versões conferidas; pasta sem a ficha de conferência não vale
    $d = Join-Path $Base "oficial\$Pasta"; if (-not (Test-Path -LiteralPath $d)) { return $null }
    foreach ($f in @(Get-ChildItem -LiteralPath $d -Directory -EA SilentlyContinue | ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName 'rodin-conferido.json') -EA SilentlyContinue } | Sort-Object LastWriteTimeUtc -Descending)) {
        try { $j = [IO.File]::ReadAllText($f.FullName) | ConvertFrom-Json; $e = Join-Path $f.DirectoryName ([IO.Path]::GetFileName([string]$j.Exe)); if ($j.Exe -and (Test-Path -LiteralPath $e -PathType Leaf)) { return $e } } catch {}
    }
    $null
}
function Install-MotorOficial($m, [string]$Base, [switch]$Pendrive) {
    # cada versão fica numa pasta própria: dá para atualizar mesmo com a antiga em uso
    $o = Get-MotorOrigem $m; $oj = if ($m.Junto) { Get-MotorOrigem $m.Junto } else { $null }
    $id = $o.Hash.Substring(0, 12).ToLower() + $(if ($oj) { '-' + $oj.Hash.Substring(0, 8).ToLower() } else { '' })
    $dir = if ($Pendrive) { $Base } else { Join-Path $Base "oficial\$($m.Pasta)" }; New-Item -ItemType Directory -Force -Path $dir -EA Stop | Out-Null
    $alvo = Join-Path $dir $(if ($Pendrive) { $m.Pasta } else { $id }); $ficha = Join-Path $alvo 'rodin-conferido.json'
    if (-not $Pendrive -and (Test-Path -LiteralPath $ficha)) { (Get-Item -LiteralPath $ficha).LastWriteTimeUtc = [DateTime]::UtcNow; if (Find-MotorOficial $Base $m.Pasta) { return @{ Exe = (Find-MotorOficial $Base $m.Pasta); Nova = $false; Versao = $o.Versao } } }
    $novo = Join-Path $dir ('_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        $exe = Save-MotorConferido $m $o $novo
        if ($oj) { $nj = "$novo-j"; try { [void](Save-MotorConferido $m.Junto $oj $nj); Get-ChildItem -LiteralPath $nj -Force | Move-Item -Destination $novo -Force -EA Stop } finally { Remove-Item -LiteralPath $nj -Recurse -Force -EA SilentlyContinue } }
        @{ Nome = $m.Nome; Exe = $exe; Fonte = $o.Url; Versao = $o.Versao; Algo = $o.Algo; Hash = $o.Hash; Em = (Get-Date -Format 's') } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $novo 'rodin-conferido.json') -Encoding UTF8
        if (Test-Path -LiteralPath $alvo) { Remove-Item -LiteralPath $alvo -Recurse -Force -EA Stop }
        for ($i = 0; ; $i++) { try { Move-Item -LiteralPath $novo -Destination $alvo -EA Stop; break } catch { if ($i -ge 6) { throw }; Start-Sleep -Milliseconds 700 } }   # o antivírus às vezes segura a pasta
    } finally { if (Test-Path -LiteralPath $novo) { Remove-Item -LiteralPath $novo -Recurse -Force -EA SilentlyContinue } }
    if (-not $Pendrive) {   # versões antigas: perdem a ficha na hora; o que estiver em uso é apagado na próxima
        foreach ($v in @(Get-ChildItem -LiteralPath $dir -Directory -EA SilentlyContinue | Where-Object { $_.FullName -ne $alvo })) { Remove-Item -LiteralPath (Join-Path $v.FullName 'rodin-conferido.json') -Force -EA SilentlyContinue; Remove-Item -LiteralPath $v.FullName -Recurse -Force -EA SilentlyContinue }
    }
    @{ Exe = (Join-Path $alvo $exe); Nova = $true; Versao = $o.Versao }
}
# >>> motores-oficiais-fim
}
. $script:MotorFuncoes
$script:MotorSeguroCache = @{}; $script:MotorRecusado = @{}
function Get-MotorSeguro([string]$Exe, [string]$Nome) {
    # devolve o programa só se programas comuns não puderem trocá-lo; senão, $null (o ROdin oferece baixar o oficial)
    if (-not $Exe -or -not (Test-Path -LiteralPath $Exe)) { return $null }
    if ($script:PendRaiz -and $Exe.StartsWith($script:PendRaiz, [StringComparison]::OrdinalIgnoreCase)) { return $Exe }
    try { $it = Get-Item -LiteralPath $Exe -Force -EA Stop; if ($it.LinkType -and $it.Target) { $t = "$(@($it.Target)[0])"; if (-not [IO.Path]::IsPathRooted($t)) { $t = Join-Path (Split-Path $Exe) $t }; if (-not (Test-Path -LiteralPath $t)) { return $null }; $Exe = (Resolve-Path -LiteralPath $t).ProviderPath } } catch { return $null }
    if ($Exe.StartsWith($DataDir.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { return $null }   # ali só vale o que tem ficha de conferência
    if ($script:MotorSeguroCache.ContainsKey($Exe)) { return $script:MotorSeguroCache[$Exe] }
    $r = if (-not (Test-GravavelPorUsuario (Split-Path $Exe)) -and -not (Test-GravavelPorUsuario $Exe)) { $Exe } else { $null }
    if (-not $r -and -not $script:MotorRecusado[$Exe]) { $script:MotorRecusado[$Exe] = $true; Log "Segurança: não uso o $Nome de $(Split-Path $Exe) (programas comuns podem trocá-lo)." }
    $script:MotorSeguroCache[$Exe] = $r; $r
}
function Get-MotorOficial([string]$Chave) {
    $m = $script:MotoresOficiais[$Chave]; if (-not $m) { return $null }
    if (-not $script:Portatil -and -not $script:DadosTravados) { return $null }
    Find-MotorOficial (Join-Path $DataDir 'motores') $m.Pasta
}
$script:JobMotorOficial = {
    . ([scriptblock]::Create($Arg.Fun)); $falhas = @(); $ok = @()
    foreach ($k in $Arg.Keys) {
        $m = $Arg.Lista[$k]; Log "Baixando $($m.Nome) da fonte oficial..."; if ($Arg.Prog) { Send $Arg.Prog @{ T = "Baixando e conferindo $($m.Nome)..." } }
        try {
            $r = Install-MotorOficial $m $Arg.Base -Pendrive:([bool]$Arg.Pendrive); $ok += $k
            Log $(if ($r.Nova) { "$($m.Nome) $($r.Versao) baixado e conferido." } else { "$($m.Nome) já está na versão mais nova." })
        } catch { $falhas += "$($m.Nome): $($_.Exception.Message)"; Log "Não instalei $($m.Nome): $($_.Exception.Message)" }
    }
    Send 'MotorOficialOk' @{ Ok = $ok; Falhas = $falhas; Volta = $Arg.Volta; VoltaArg = $Arg.VoltaArg }
}
function Start-MotorOficial([string[]]$Chaves, [string]$Volta, $VoltaArg = $null) {
    if (-not $script:Portatil -and -not $script:DadosTravados) { Show-Aviso "Não baixei nada: a pasta de dados do ROdin ($DataDir) não está protegida, então um programa comum poderia trocar os arquivos.`n`nFeche e abra o ROdin. Se continuar, me mande o log." 'Pasta sem proteção'; if ($Handlers[$Volta]) { & $Handlers[$Volta] $VoltaArg }; return }
    $l = @{}; foreach ($k in $Chaves) { $l[$k] = $script:MotoresOficiais[$k] }
    Start-Task ('Baixar ' + (@($Chaves | ForEach-Object { $l[$_].Nome }) -join ', ')) $script:JobMotorOficial @{ Keys = $Chaves; Lista = $l; Base = (Join-Path $DataDir 'motores'); Fun = $script:MotorFuncoes.ToString(); Volta = $Volta; VoltaArg = $VoltaArg }
}
# 1.2.19: apaga as cópias feitas pela 1.2.18 (vinham de pastas do usuário, sem conferência)
$script:MotoresParaBaixar = @()
if ($script:DadosTravados) {
    try {
        $mc = Join-Path $DataDir 'motores\copias'
        foreach ($a in @(@('adb', 'platform-tools'), @('presentmon', 'motores\presentmon'))) { $p = Join-Path $DataDir $a[1]; if ((Test-Path -LiteralPath $p) -or (Test-Path -LiteralPath (Join-Path $mc $a[0]))) { if (-not (Get-MotorOficial $a[0])) { $script:MotoresParaBaixar += $a[0] } } }
        foreach ($a in @(@('ffmpeg', 'ffmpeg'), @('yt-dlp', 'ytdlp'), @('aria2c', 'aria2'), @('scrcpy', 'scrcpy'), @('speedtest', 'speedtest'), @('lhm', 'lhm'))) { if ((Test-Path -LiteralPath (Join-Path $mc $a[0])) -and -not (Get-MotorOficial $a[1])) { $script:MotoresParaBaixar += $a[1] } }
        foreach ($p in @($mc, (Join-Path $DataDir 'platform-tools'), (Join-Path $DataDir 'motores\presentmon'))) {
            if (-not (Test-Path -LiteralPath $p)) { continue }
            Get-Process -EA SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($p + '\', [StringComparison]::OrdinalIgnoreCase) } | Stop-Process -Force -EA SilentlyContinue
            Start-Sleep -Milliseconds 200; Remove-Item -LiteralPath $p -Recurse -Force -EA SilentlyContinue
            Log $(if (Test-Path -LiteralPath $p) { "Segurança: não consegui apagar $p agora (em uso); não é mais usado." } else { "Segurança: apaguei $p (programas sem conferência)." })
        }
    } catch { Log "Segurança: falha ao limpar motores antigos ($($_.Exception.Message))." }
}
function Prog([double]$p) { try { $Sync.Prog[[string]$TaskName] = [math]::Max(0, [math]::Min(100, $p)) } catch {} }
function Send($k, $v) { $ResQ.Enqueue(@{ K = $k; V = $v }) }
function Fmt([double]$b) {
    if ($b -ge 1TB) { '{0:N2} TB' -f ($b / 1TB) }
    elseif ($b -ge 1GB) { '{0:N2} GB' -f ($b / 1GB) }
    elseif ($b -ge 1MB) { '{0:N1} MB' -f ($b / 1MB) }
    else { '{0:N0} KB' -f ($b / 1KB) }
}
# Nome de venda do celular. A Samsung não informa no sistema, então vem da lista; modelo fora dela usa o nome que está no aparelho
$script:ModSam = 'S901=S22 S906=S22+ S908=S22_Ultra S911=S23 S916=S23+ S918=S23_Ultra S711=S23_FE S921=S24 S926=S24+ S928=S24_Ultra S721=S24_FE S931=S25 S936=S25+ S937=S25_Edge S938=S25_Ultra S731=S25_FE S942=S26 S947=S26+ S948=S26_Ultra G970=S10e G973=S10 G975=S10+ G980=S20 G981=S20_5G G985=S20+ G986=S20+_5G G988=S20_Ultra G780=S20_FE G781=S20_FE_5G G990=S21_FE G991=S21 G996=S21+ G998=S21_Ultra F711=Z_Flip3 F721=Z_Flip4 F731=Z_Flip5 F741=Z_Flip6 F766=Z_Flip7 F926=Z_Fold3 F936=Z_Fold4 F946=Z_Fold5 F956=Z_Fold6 F966=Z_Fold7 A035=A03 A037=A03s A045=A04 A047=A04s A055=A05 A057=A05s A065=A06 A125=A12 A127=A12 A135=A13 A136=A13_5G A145=A14 A146=A14_5G A155=A15 A156=A15_5G A165=A16 A166=A16_5G A217=A21s A225=A22 A235=A23 A236=A23_5G A245=A24 A256=A25_5G A266=A26_5G A315=A31 A325=A32 A326=A32_5G A336=A33_5G A346=A34_5G A356=A35_5G A366=A36_5G A515=A51 A525=A52 A526=A52_5G A528=A52s_5G A536=A53_5G A546=A54_5G A556=A55_5G A566=A56_5G A715=A71 A725=A72 A736=A73_5G M135=M13 M146=M14_5G M156=M15_5G M336=M33_5G M346=M34_5G M356=M35_5G M526=M52_5G M536=M53_5G M546=M54_5G M556=M55_5G'
function Get-NomeModelo([string]$Mk, [string]$Md, [string]$Dn = '') {
    if ($Md -match '^SM-([A-Z]\d{3})' -and $script:ModSam -match "(?:^| )$($matches[1])=(\S+)") { return ($matches[1] -replace '_', ' ') }
    $x = "$Mk".Trim(); if (-not $x -and "$Dn".Trim() -notin '', 'null' -and $Dn -notmatch '[\r\n]|(?i)exception|error') { $x = "$Dn".Trim() }
    if ($x) { $x -replace '^(?i)(samsung )?galaxy (?=(?:[SAMF]|Z|Note|Tab)\s?\w)', '' } else { $Md }
}
# >>> tipo-android
# Que aparelho é este. $I: Car (ro.build.characteristics), Feat (pm list features), Hdmi, Bat (tem bateria), Larg (menor lado da tela, em dp), Nome
# TV Box vem de dois jeitos: com Android TV (separada da TV pelo tipo HDMI: 4 = aparelho que se liga na TV) ou com Android de tablet, sem bateria e sem tela de toque
function Get-TipoAndroid($I) {
    $fonte = "$($I.Hdmi)" -match '(?:^|[\s,])(?:4|playback_device)(?:[\s,]|$)'
    $nomeBox = "$($I.Nome)" -match '(?i)tv.?box|\bm?box\b|\b(?:H96|X96|X88|X98|T95|MXQ|HK1|A95X|TX\d)'
    $carBox = "$($I.Car)" -match '(?i)\b(?:mbox|stb|box)\b'
    if ("$($I.Feat)" -match 'android\.hardware\.type\.watch' -or "$($I.Car)" -match 'watch') { return @{ T = 'relogio'; Box = $false } }
    if ("$($I.Car)" -match 'tv' -or $carBox -or "$($I.Feat)" -match 'android\.software\.leanback\b|android\.hardware\.type\.television') { return @{ T = 'tv'; Box = [bool]($fonte -or $carBox -or $nomeBox) } }
    if ("$($I.Feat)" -match 'android\.hardware\.type\.automotive' -or "$($I.Car)" -match 'automotive|car\b') { return @{ T = 'carro'; Box = $false } }
    $semToque = "$($I.Feat)" -match 'feature:' -and "$($I.Feat)" -notmatch 'android\.hardware\.touchscreen\b'
    if ($I.Bat -eq $false -and ($fonte -or $semToque -or $nomeBox)) { return @{ T = 'tv'; Box = $true } }
    if ("$($I.Feat)" -match 'hinge_angle') { return @{ T = 'celular'; Box = $false } }   # dobrável: aberto tem tela de tablet
    if ("$($I.Car)" -match 'tablet' -or [int]$I.Larg -ge 600) { return @{ T = 'tablet'; Box = $false } }
    @{ T = 'celular'; Box = $false }
}
function Read-TipoAndroid([string]$S, [string]$Sn, [string]$Nome) {
    # o tipo que a pessoa escolheu no cartão vale mais que a detecção
    $f = if ($Sync.TipoFixo) { "$($Sync.TipoFixo[$Sn])" } else { '' }
    if ($f) { return @{ T = $(if ($f -eq 'tvbox') { 'tv' } else { $f }); Box = ($f -eq 'tvbox') } }
    if ($Sync.TipoVisto -and $Sync.TipoVisto[$Sn]) { return $Sync.TipoVisto[$Sn] }
    $q = { param($c) "$(& $Sync.Adb -s $S shell $c 2>&1)".Trim() }
    $i = @{ Nome = $Nome; Car = (& $q 'getprop ro.build.characteristics'); Feat = (& $q 'pm list features'); Hdmi = (& $q 'getprop ro.hdmi.device_type; getprop ro.hdmi.cec_device_types'); Bat = $null; Larg = 0 }
    $b = & $q 'dumpsys battery'; if ($b -match 'present: (true|false)') { $i.Bat = $matches[1] -eq 'true' }
    $w = & $q 'wm size; wm density'
    if ($w -match 'Physical size: (\d+)x(\d+)') { $lado = [math]::Min([int]$matches[1], [int]$matches[2]); if ($w -match 'Physical density: (\d+)' -and [int]$matches[1]) { $i.Larg = [int]($lado * 160 / [int]$matches[1]) } }
    $r = Get-TipoAndroid $i
    if ($i.Feat -match 'feature:' -and $Sync.TipoVisto) { $Sync.TipoVisto[$Sn] = $r }   # não muda: lê uma vez por abertura
    $r
}
# >>> tipo-android-fim
function A {
    $sr = $Sync.Serial; if ($Ser) { $sr = $Ser }
    $a = @('-s', $sr) + $args
    $old = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
    try { (& $Sync.Adb @a 2>&1 | Out-String) } finally { try { [Console]::OutputEncoding = $old } catch {} }
}
# >>> temp-velho
# Temporários que podem sair: fica tudo o que foi criado ou mudou nas últimas 24 horas (instalação em andamento, programa aberto).
# Uma pasta com um arquivo recente dentro fica inteira. A data de criação conta: arquivo extraído de um pacote guarda a data antiga de alteração.
function Get-TempVelho([string[]]$Pastas, [int]$Horas = 24) {
    $lim = (Get-Date).AddHours(-$Horas)
    foreach ($p in $Pastas) { foreach ($x in @(Get-ChildItem -LiteralPath $p -Force -EA Ignore)) {
        if ($x.LastWriteTime -gt $lim -or $x.CreationTime -gt $lim) { continue }
        if ($x.PSIsContainer -and -not ($x.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Get-ChildItem -LiteralPath $x.FullName -Recurse -Force -EA Ignore | Where-Object { $_.LastWriteTime -gt $lim -or $_.CreationTime -gt $lim } | Select-Object -First 1)) { continue }
        $x } }
}
function Get-TempArquivos([string[]]$Pastas) { foreach ($x in @(Get-TempVelho $Pastas)) { if ($x.PSIsContainer) { Get-ChildItem -LiteralPath $x.FullName -Recurse -Force -File -EA Ignore } else { $x } } }
# >>> temp-velho-fim
'@
. ([scriptblock]::Create($Prelude))
# >>> gravar-seguro
# Grava num arquivo ao lado e só troca no fim: se a energia cair no meio, o arquivo de antes continua inteiro. A versão anterior fica em .bak
function Save-ArquivoSeguro([string]$Arq, [string]$Txt) {
    $novo = "$Arq.novo"; $b = (New-Object Text.UTF8Encoding $true); $by = $b.GetPreamble() + $b.GetBytes($Txt)
    $fs = New-Object IO.FileStream($novo, [IO.FileMode]::Create, [IO.FileAccess]::Write)
    try { $fs.Write($by, 0, $by.Length); $fs.Flush($true) } finally { $fs.Dispose() }
    if (-not (Test-Path -LiteralPath $Arq)) { [IO.File]::Move($novo, $Arq); return }
    try { [IO.File]::Replace($novo, $Arq, "$Arq.bak", $true) }
    catch { Copy-Item -LiteralPath $Arq -Destination "$Arq.bak" -Force -EA Stop; Move-Item -LiteralPath $novo -Destination $Arq -Force -EA Stop }   # pendrive que não aceita a troca direta
}
function Read-JsonSeguro([string]$Arq) {
    # $null quando não há arquivo. Danificado: guarda em .ruim, usa a cópia .bak e avisa no log
    if (-not (Test-Path -LiteralPath $Arq)) { return $null }
    $ler = { param($p) $t = "$(Get-Content -LiteralPath $p -Raw -Encoding UTF8 -EA Stop)".Trim([char]0, ' ', "`r", "`n", "`t"); if (-not $t) { throw 'vazio' }; $t | ConvertFrom-Json -EA Stop }
    try { return (& $ler $Arq) } catch {}
    $nome = Split-Path $Arq -Leaf
    try { Copy-Item -LiteralPath $Arq -Destination "$Arq.ruim" -Force -EA Stop } catch {}
    try { $r = & $ler "$Arq.bak"; Copy-Item -LiteralPath "$Arq.bak" -Destination $Arq -Force -EA Stop; Log "$nome estava danificado: voltei para a cópia anterior. O arquivo com problema ficou em $nome.ruim."; return $r }
    catch { Log "$nome estava danificado e não havia cópia boa. O arquivo com problema ficou em $nome.ruim."; $null }
}
# >>> gravar-seguro-fim

# ---------------------------------------------------------------- Modos automáticos (sem janela)
# ---------------------------------------------------------------- Erros que não aparecem na tela (1.2.25)
# O PowerShell guarda em $Error até os erros tratados com catch {} vazio. O ROdin lê essa lista e grava um resumo em erros.txt
# (função, linha e mensagem, com os repetidos somados), sem senhas, chaves nem o nome da pasta do usuário.
$script:ErroFuncoes = {
# >>> erros-mudos
function Hide-Sigilo([string]$t) {
    if ($env:USERPROFILE) { $t = $t -replace [regex]::Escape($env:USERPROFILE), '%USERPROFILE%' }
    $t = $t -replace '([A-Z0-9]{5}-){4}[A-Z0-9]{5}', '*****' -replace '(?i)\b(senha|password|passwd|pwd|token|secret|keymaterial|key=)(\W{0,3})\S+', '$1$2***' -replace '(https?://[^\s\?"'']+)\?\S+', '$1?...'
    $t = ($t -replace '\s+', ' ').Trim(); if ($t.Length -gt 260) { $t = $t.Substring(0, 260) + '...' }; $t
}
function Get-ErrosMudos($Lista, [string]$Onde) {
    # devolve só o que pode ser defeito; "não existe" (arquivo, registro, serviço) é resposta esperada em muitas consultas
    foreach ($x in @($Lista)) {
        $e = if ($x -is [Management.Automation.ErrorRecord]) { $x } elseif ($x -and $x.ErrorRecord) { $x.ErrorRecord } else { continue }
        $id = "$($e.FullyQualifiedErrorId)"; $cat = "$($e.CategoryInfo.Category)"
        if ($cat -eq 'ObjectNotFound' -and $id -notmatch '^CommandNotFoundException$') { continue }
        if ($id -match '^NativeCommandError|GetItemProperty|GetCommandCommand|PipelineStopped|StopUpstream') { continue }
        $f = "$($e.InvocationInfo.MyCommand)"; $pilha = @("$($e.ScriptStackTrace)" -split "`r?`n")[0]; if ($pilha -match '^(?:at|em) ([^,]+),') { $f = $matches[1] }; if ($f -match '[\r\n]' -or $f.Length -gt 60) { $f = '' }
        $cod = Hide-Sigilo "$($e.InvocationInfo.Line)"; if ($cod.Length -gt 140) { $cod = $cod.Substring(0, 140) + '...' }
        @{ Onde = $(if ($Onde) { $Onde } else { 'tela' }); Fn = $f; Linha = [int]$e.InvocationInfo.ScriptLineNumber; Msg = (Hide-Sigilo "$($e.Exception.Message)"); Cod = $cod }
    }
}
# >>> erros-mudos-fim
}
. $script:ErroFuncoes
$script:ErrosMudos = [ordered]@{}; $script:ErrosMudou = $false
$script:ErrArq = Join-Path $DataDir 'erros.txt'
function Add-ErrosMudos($Lista) {
    foreach ($m in @($Lista)) { if (-not $m) { continue }; $k = "$($m.Onde)|$($m.Linha)|$($m.Msg)"
        if ($script:ErrosMudos.Contains($k)) { $script:ErrosMudos[$k].N++; $script:ErrosMudos[$k].Fim = Get-Date } elseif ($script:ErrosMudos.Count -lt 300) { $m.N = 1; $m.Ini = Get-Date; $m.Fim = $m.Ini; $script:ErrosMudos[$k] = $m } else { continue }
        $script:ErrosMudou = $true }
}
function Save-ErrosMudos {
    if (-not $script:ErrosMudou) { return }; $script:ErrosMudou = $false
    try {
        $sb = New-Object Text.StringBuilder; [void]$sb.AppendLine("=== ROdin $OdinVersion, aberto em $($script:ErrAbriu) ===")
        foreach ($m in $script:ErrosMudos.Values) { [void]$sb.AppendLine("[$($m.Fim.ToString('dd/MM HH:mm:ss'))] $($m.N)x $($m.Onde)$(if ($m.Fn) { " > $($m.Fn)" }), linha $($m.Linha): $($m.Msg)"); if ($m.Cod) { [void]$sb.AppendLine("      $($m.Cod)") } }
        [IO.File]::WriteAllText($script:ErrArq, $script:ErrAntes + $sb.ToString(), (New-Object Text.UTF8Encoding $true))
    } catch {}
}
# guarda as sessões anteriores (até uns 200 KB) e encurta o log quando passa de 1 MB
$script:ErrAbriu = Get-Date -Format 'dd/MM/yyyy HH:mm'; $script:ErrAntes = ''
try { if (Test-Path -LiteralPath $script:ErrArq) { $x0 = [IO.File]::ReadAllText($script:ErrArq); if ($x0.Length -gt 200000) { $x0 = $x0.Substring($x0.Length - 150000); $q0 = $x0.IndexOf('=== ROdin'); if ($q0 -gt 0) { $x0 = $x0.Substring($q0) } }; $script:ErrAntes = $x0 } } catch {}
try { if ((Test-Path -LiteralPath $LogFile) -and (Get-Item -LiteralPath $LogFile).Length -gt 1MB) { $l0 = @(Get-Content -LiteralPath $LogFile -Tail 4000 -Encoding UTF8); [IO.File]::WriteAllLines($LogFile, [string[]]$l0, (New-Object Text.UTF8Encoding $true)) } } catch {}
function HLog([string]$m) { try { Add-Content -Path $LogFile -Value ("[{0}] {1}" -f (Get-Date -Format 'dd/MM HH:mm:ss'), $m) -Encoding UTF8 } catch {} }
if ($Monitor) {
    if ($NativeErr) { HLog "Monitor do provedor: $NativeErr"; exit }
    [OdinNative.Speed]::Start(8); $t0 = Get-Date
    while ([OdinNative.Speed]::Phase -lt 4 -and ((Get-Date) - $t0).TotalSeconds -lt 150) { Start-Sleep -Milliseconds 500 }
    $S = [OdinNative.Speed]
    if ($S::Phase -eq 4) {
        $f = Join-Path $DataDir 'velocidade.json'
        $h = @(); if (Test-Path $f) { try { $h = @(Get-Content $f -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
        $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM HH:mm'); Ts = (Get-Date).ToString('o'); Down = [math]::Round($S::DownMbps, 1); Up = [math]::Round($S::UpMbps, 1); Ping = [math]::Round($S::PingIdle); Srv = 'Cloudflare (automático)' }
        ConvertTo-Json -InputObject @($h | Select-Object -Last 2000) | Set-Content $f -Encoding UTF8
        HLog ("Monitor do provedor: download {0:N1} / upload {1:N1} Mbps, ping {2:N0} ms" -f $S::DownMbps, $S::UpMbps, $S::PingIdle)
    } else { HLog "Monitor do provedor: falhou ($($S::Error))" }
    exit
}
if ($Manutencao) {
    $script:ManutRes = New-Object System.Collections.ArrayList
    function Say($m) { HLog "Manutenção: $m"; if ($m -notin 'iniciada', 'concluída' -and $m -notlike 'atualizando*') { [void]$script:ManutRes.Add($m) }; if ($Visivel) { Write-Host $m -ForegroundColor Cyan } }
    Say 'iniciada'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -EA SilentlyContinue
        New-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name SystemRestorePointCreationFrequency -Value 0 -PropertyType DWord -Force | Out-Null
        Checkpoint-Computer -Description ("ROdin - manutenção {0:dd/MM/yyyy}" -f (Get-Date)) -RestorePointType MODIFY_SETTINGS -EA Stop; Say 'ponto de restauração criado'
    } catch { Say "ponto de restauração não criado: $($_.Exception.Message)" }
    $antes = (Get-PSDrive C).Free
    @(Get-TempVelho @($env:TEMP, "$env:SystemRoot\Temp")) | Remove-Item -Recurse -Force -EA SilentlyContinue
    foreach ($p in @("$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db", "$env:LOCALAPPDATA\CrashDumps")) { Get-ChildItem -Path $p -Force -EA SilentlyContinue | Remove-Item -Recurse -Force -EA SilentlyContinue }
    Say ("limpeza: {0} liberados" -f (Fmt ([math]::Max(0, (Get-PSDrive C).Free - $antes))))
    if (Get-Command winget -EA SilentlyContinue) {
        Say 'atualizando os programas (winget)...'
        if ($Visivel) { winget upgrade --all --accept-package-agreements --accept-source-agreements -h } else { winget upgrade --all --accept-package-agreements --accept-source-agreements -h | Out-Null }
    }
    if (Get-Command winget -EA SilentlyContinue) { [void]$script:ManutRes.Add('programas atualizados pelo winget') }
    Say 'concluída'
    try { @{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Itens = @($script:ManutRes) } | ConvertTo-Json | Set-Content (Join-Path $DataDir 'manutencao-ultima.json') -Encoding UTF8 } catch {}
    exit
}

function Start-Task([string]$Nome, [scriptblock]$Code, $Arg = $null, [string]$Ser = $null) {
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'STA'
    $rs.Open()
    $rs.SessionStateProxy.SetVariable('Ser', $Ser)
    $rs.SessionStateProxy.SetVariable('LogQ', $LogQ)
    $rs.SessionStateProxy.SetVariable('ResQ', $ResQ)
    $rs.SessionStateProxy.SetVariable('Sync', $Sync)
    $rs.SessionStateProxy.SetVariable('Arg', $Arg)
    $rs.SessionStateProxy.SetVariable('TaskName', $Nome); $rs.SessionStateProxy.SetVariable('ErroFn', $script:ErroFuncoes.ToString())
    $tid = [guid]::NewGuid().ToString('N'); $rs.SessionStateProxy.SetVariable('TaskId', $tid)
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    $body = $Prelude + "`ntry { `$Sync.Comecou[`$TaskId] = 1 } catch {}`nLog ('Iniciando: ' + `$TaskName)`ntry {`n" + $Code.ToString() + "`n} catch { Log ('Erro: ' + `$_.Exception.Message) }`ntry { if (`$Error.Count) { . ([scriptblock]::Create(`$ErroFn)); `$em = @(Get-ErrosMudos `$Error.ToArray() `$TaskName); if (`$em.Count) { Send 'ErrosMudos' `$em } } } catch {}`nLog ('Concluído: ' + `$TaskName)"
    [void]$ps.AddScript($body)
    $h = $ps.BeginInvoke()
    [void]$script:Jobs.Add(@{ PS = $ps; H = $h; RS = $rs; Nome = $Nome; Ini = (Get-Date); Tid = $tid })
    try { $Sync.Criadas[$tid] = @{ Nome = $Nome; Ini = (Get-Date) } } catch {}
}

function Start-Console([string]$Title, [string]$Cmd, [string]$Fim = 'Concluído. Pressione Enter para fechar.') {
    $full = "`$Host.UI.RawUI.WindowTitle = '$Title'; $Cmd; Write-Host ''; Write-Host '$Fim' -ForegroundColor Green; [void](Read-Host)"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($full))
    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $enc"
    Log "Abrindo janela: $Title"
}

# Caixa de confirmação com o visual do ROdin (no lugar da caixa branca do Windows)
function Confirm([string]$msg, [string]$Titulo = '', [string]$Botao = '', [string]$Chave = '', [switch]$Perigo, [switch]$SoOk) {
    if ($Chave -and $script:Cfg -and $script:Cfg.NaoPerguntar -and (@($script:Cfg.NaoPerguntar) -contains $Chave)) { return $true }
    $perig = $Perigo -or (-not $SoOk -and $msg -match '(?i)apagar|remover|formatar|excluir|desfazer todos|espelhar|substitu')
    try {
        $dw = New-Object Windows.Window; $dw.Title = 'ROdin'; $dw.Width = 460; $dw.SizeToContent = 'Height'; $dw.ResizeMode = 'NoResize'; $dw.WindowStyle = 'None'; $dw.AllowsTransparency = $true; $dw.Background = [Windows.Media.Brushes]::Transparent
        $dw.ShowInTaskbar = $false; $dw.Topmost = $true
        if ($win -and $win.IsVisible) { $dw.Owner = $win; $dw.WindowStartupLocation = 'CenterOwner' } else { $dw.WindowStartupLocation = 'CenterScreen' }
        $dw.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Text, Segoe UI'); $dw.Foreground = (Brush '#FFFFFF'); $dw.FontSize = 14
        $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 14; $bd.BorderThickness = 1; $bd.Padding = '22,18,22,16'; $bd.Margin = '12'
        $bd.Background = (Brush $(if ($script:TemaBg) { $script:TemaBg } else { '#202024' })); $bd.BorderBrush = (Brush '#3A3A42')
        $bd.Effect = New-Object Windows.Media.Effects.DropShadowEffect -Property @{ BlurRadius = 24; ShadowDepth = 4; Opacity = 0.5 }
        $sp = New-Object Windows.Controls.StackPanel
        $hd = New-Object Windows.Controls.StackPanel; $hd.Orientation = 'Horizontal'; $hd.Margin = '0,0,0,10'
        $ic = New-Object Windows.Controls.Border; $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 9; $ic.Margin = '0,0,12,0'
        $ic.Background = (Brush $(if ($perig) { '#33FF6378' } else { '#2660CDFF' }))
        $ig = New-Object Windows.Controls.TextBlock; $ig.Text = $(if ($perig) { '!' } else { '?' }); $ig.FontSize = 18; $ig.FontWeight = 'Bold'; $ig.HorizontalAlignment = 'Center'; $ig.VerticalAlignment = 'Center'
        $ig.Foreground = (Brush $(if ($perig) { '#FF99A4' } else { '#60CDFF' })); $ic.Child = $ig; [void]$hd.Children.Add($ic)
        $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $(if ($Titulo) { $Titulo } elseif ($perig) { 'Tem certeza?' } else { 'Confirmar' }); $tt.FontSize = 17; $tt.FontWeight = 'SemiBold'; $tt.VerticalAlignment = 'Center'
        [void]$hd.Children.Add($tt); [void]$sp.Children.Add($hd)
        $tm = New-Object Windows.Controls.TextBlock; $tm.Text = $msg; $tm.TextWrapping = 'Wrap'; $tm.Foreground = (Brush '#C8C8D0'); $tm.Margin = '0,0,0,16'; [void]$sp.Children.Add($tm)
        $dk = New-Object Windows.Controls.DockPanel
        $chk = $null
        if ($Chave) { $chk = New-Object Windows.Controls.CheckBox; $chk.Content = 'Não perguntar de novo'; $chk.Foreground = (Brush '#9A9AA5'); $chk.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($chk, 'Left'); [void]$dk.Children.Add($chk) }
        $wp = New-Object Windows.Controls.StackPanel; $wp.Orientation = 'Horizontal'; $wp.HorizontalAlignment = 'Right'
        $bn = New-Object Windows.Controls.Button; $bn.Content = 'Cancelar'; try { $bn.Style = $win.FindResource('Ghost') } catch {}; $bn.IsCancel = $true; $bn.Margin = '0,0,8,0'
        $by = New-Object Windows.Controls.Button; try { $by.Style = $win.FindResource([Windows.Controls.Button]) } catch {}; $by.Content = $(if ($Botao) { $Botao } elseif ($perig) { 'Sim, continuar' } else { 'Continuar' }); $by.IsDefault = -not $perig; $by.Margin = '0'
        if ($perig) { $by.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString('#C42B1C'); $by.Foreground = [Windows.Media.Brushes]::White; $by.Effect = $null }
        $script:ConfRes = $false
        $by.Add_Click({ param($s) $script:ConfRes = $true; [Windows.Window]::GetWindow($s).Close() })
        $bn.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
        if ($SoOk) { $bn.Visibility = 'Collapsed'; $by.IsDefault = $true }
        [void]$wp.Children.Add($bn); [void]$wp.Children.Add($by); [void]$dk.Children.Add($wp); [void]$sp.Children.Add($dk)
        $bd.Child = $sp; $dw.Content = $bd
        $dw.Add_MouseLeftButtonDown({ param($s) try { $s.DragMove() } catch {} })
        [void]$dw.ShowDialog()
        if ($script:ConfRes -and $chk -and $chk.IsChecked) { $l = @($script:Cfg.NaoPerguntar) + $Chave | Where-Object { $_ } | Select-Object -Unique; $script:Cfg.NaoPerguntar = @($l); try { Save-Cfg } catch {} }
        return [bool]$script:ConfRes
    } catch {
        return ([System.Windows.MessageBox]::Show($msg, 'ROdin', 'YesNo', 'Question') -eq 'Yes')
    }
}

# Aviso simples (só OK) com o visual do ROdin
function Show-Aviso([string]$msg, [string]$Titulo = 'Aviso') { [void](Confirm $msg -Titulo $Titulo -Botao 'OK' -SoOk) }

function Brush([string]$hex) { if ($script:ColorMap -and $script:ColorMap.ContainsKey($hex)) { $hex = $script:ColorMap[$hex] }; (New-Object Windows.Media.BrushConverter).ConvertFromString($hex) }

# ---------------------------------------------------------------- Cor de destaque do Windows
$AccentHex = '#60CDFF'
try {
    $av = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\DWM' -Name AccentColor -EA Stop).AccentColor
    $bt = [BitConverter]::GetBytes([int64]$av)
    $rgb = @($bt[0], $bt[1], $bt[2]) | ForEach-Object { [int]($_ + (255 - $_) * 0.45) }
    $AccentHex = '#{0:X2}{1:X2}{2:X2}' -f $rgb[0], $rgb[1], $rgb[2]
} catch {}
$script:AccentWin = $AccentHex
# Visual padrão: vidro fosco azul-petróleo, escuro. Quem já usava outro tema passa para o vidro uma vez (VidroMigrado).
$script:TemaEscolhido = 'Vidro escuro'; $script:Densidade = 'Confortavel'; $script:Escala = 100
$cjAccent = $null; $cjAccentVidro = $null; $cjAccentNeon = $null
try {
    $cj = Get-Content $CfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($cj.Accent -match '^#[0-9A-Fa-f]{6}$') { $cjAccent = ([string]$cj.Accent).ToUpper() }
    if ($cj.AccentVidro -match '^#[0-9A-Fa-f]{6}$') { $cjAccentVidro = ([string]$cj.AccentVidro).ToUpper() }
    if ($cj.AccentNeon -match '^#[0-9A-Fa-f]{6}$') { $cjAccentNeon = ([string]$cj.AccentNeon).ToUpper() }
    if ($cj.Tema -and $cj.VidroMigrado) { $script:TemaEscolhido = [string]$cj.Tema }
    if ($cj.Densidade) { $script:Densidade = [string]$cj.Densidade }
    if ($cj.Escala) { $script:Escala = [int]$cj.Escala }
    $script:SemAnimCedo = [bool]$cj.SemAnimacao
} catch {}
function Test-WindowsClaro { try { [int](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -EA Stop).AppsUseLightTheme -eq 1 } catch { $false } }
$script:TemaNome = if ($script:TemaEscolhido -eq 'Seguir o Windows') { if (Test-WindowsClaro) { 'Vidro claro' } else { 'Vidro escuro' } } else { $script:TemaEscolhido }
# Temas: cores do fundo, da área de conteúdo, dos cards e dos botões secundários
$script:Temas = [ordered]@{
    'Vidro escuro'     = @{ Bg = '#0F2731'; Area = '#0AFFFFFF'; AreaBorda = '#12FFFFFF'; Card = '#0EFFFFFF'; CardBorda = '#17FFFFFF'; Ghost = '#14FFFFFF'; GhostBorda = '#22FFFFFF'; Vidro = $true }
    'Neon'             = @{ Bg = '#040B1A'; Area = '#0F1E3C'; AreaBorda = '#2E3C8CFF'; Card = '#0F2246'; CardBorda = '#4D3C8CFF'; Ghost = '#0E1E40'; GhostBorda = '#663C8CFF'; Vidro = $true; Neon = $true }
    'Vidro claro'      = @{ Bg = '#EAF1F3'; Area = '#80FFFFFF'; AreaBorda = '#120D2B38'; Card = '#9EFFFFFF'; CardBorda = '#140D2B38'; Ghost = '#B3FFFFFF'; GhostBorda = '#1F0D2B38'; Vidro = $true; Claro = $true }
    'Seguir o Windows' = @{ Bg = '#7F9AA4'; Area = '#33FFFFFF'; AreaBorda = '#1AFFFFFF'; Card = '#40FFFFFF'; CardBorda = '#26FFFFFF'; Ghost = '#33FFFFFF'; GhostBorda = '#40FFFFFF'; Vidro = $true }
    'Escuro'     = @{ Bg = '#161619'; Area = '#1E1E22'; AreaBorda = '#26262C'; Card = '#26262B'; CardBorda = '#2E2E34'; Ghost = '#2C2C32'; GhostBorda = '#3A3A42' }
    'Grafite'    = @{ Bg = '#1B1B1B'; Area = '#222222'; AreaBorda = '#2A2A2A'; Card = '#2B2B2B'; CardBorda = '#333333'; Ghost = '#323232'; GhostBorda = '#3E3E3E' }
    'Azul noite' = @{ Bg = '#0F141C'; Area = '#151B25'; AreaBorda = '#1E2633'; Card = '#1B2230'; CardBorda = '#243042'; Ghost = '#232C3B'; GhostBorda = '#2E3A4D' }
    'Preto'      = @{ Bg = '#000000'; Area = '#0A0A0A'; AreaBorda = '#161616'; Card = '#141414'; CardBorda = '#1E1E1E'; Ghost = '#1C1C1C'; GhostBorda = '#2A2A2A' }
    'Astryx'     = @{ Bg = '#120F1A'; Area = '#181422'; AreaBorda = '#251E33'; Card = '#1F1A2B'; CardBorda = '#2C2440'; Ghost = '#272036'; GhostBorda = '#372D4D' }
    'Clássico'   = @{ Bg = '#202020'; Area = '#242424'; AreaBorda = '#2E2E2E'; Card = '#0DFFFFFF'; CardBorda = '#12FFFFFF'; Ghost = '#14FFFFFF'; GhostBorda = '#17FFFFFF' }
}
if (-not $script:Temas.Contains($script:TemaNome) -or $script:TemaNome -eq 'Seguir o Windows') { $script:TemaNome = 'Vidro escuro'; $script:TemaEscolhido = 'Vidro escuro' }
if ($script:Escala -notin @(90, 100, 115, 130)) { $script:Escala = 100 }
$script:Vidro = [bool]$script:Temas[$script:TemaNome].Vidro
$script:Claro = [bool]$script:Temas[$script:TemaNome].Claro
$script:Neon = [bool]$script:Temas[$script:TemaNome].Neon
try { if ($script:Claro) { [OdinNative.Win]::Escuro = 0 } } catch {}
if ($script:Neon) { $AccentHex = if ($cjAccentNeon) { $cjAccentNeon } else { '#2F9BFF' } }
elseif ($script:Vidro) { $AccentHex = if ($cjAccentVidro) { $cjAccentVidro } elseif ($script:Claro) { '#2B7F9E' } else { '#5FB3CF' } }
elseif ($cjAccent) { $AccentHex = $cjAccent }
$script:TemaBg = $script:Temas[$script:TemaNome].Bg
$ac = [Windows.Media.ColorConverter]::ConvertFromString($AccentHex)
$AccentFg = if ((0.299 * $ac.R + 0.587 * $ac.G + 0.114 * $ac.B) / 255 -gt 0.55) { '#000000' } else { '#FFFFFF' }
$AccentDim = '#59{0:X2}{1:X2}{2:X2}' -f $ac.R, $ac.G, $ac.B
$AccentSel = '#26{0:X2}{1:X2}{2:X2}' -f $ac.R, $ac.G, $ac.B
# No vidro, o botão principal é um degradê do destaque (mais escuro -> destaque) com texto branco
$script:AccentEsc = '#{0:X2}{1:X2}{2:X2}' -f [int]($ac.R * 0.72), [int]($ac.G * 0.72), [int]($ac.B * 0.72)
if ($script:Vidro) {
    $ae = [Windows.Media.ColorConverter]::ConvertFromString($script:AccentEsc)
    $AccentFg = if ((0.299 * $ae.R + 0.587 * $ae.G + 0.114 * $ae.B) / 255 -gt 0.6) { '#000000' } else { '#FFFFFF' }
    $AccentSel = '#30{0:X2}{1:X2}{2:X2}' -f $ac.R, $ac.G, $ac.B
}
# Neon: topo do botão um pouco mais claro que o destaque (degradê de cima para baixo)
$script:AccentClaro = '#{0:X2}{1:X2}{2:X2}' -f [int]($ac.R + (255 - $ac.R) * 0.22), [int]($ac.G + (255 - $ac.G) * 0.22), [int]($ac.B + (255 - $ac.B) * 0.22)
$script:AccentRgb = '{0:X2}{1:X2}{2:X2}' -f $ac.R, $ac.G, $ac.B
$script:ColorMap = @{ '#4F8CFF' = $AccentHex; '#3DDC84' = '#6CCB5F'; '#F5B83D' = '#FCE100'; '#FF5C5C' = '#FF99A4'; '#9AA1AE' = '#C5C5C5' }

# ---------------------------------------------------------------- Vidro fosco: troca de cores em um passo só
# Cada cor do visual antigo (escuro neutro) vira a cor equivalente do vidro. Vale para o XAML da janela,
# o XAML dos módulos e as cores criadas no código pela função Brush.
function New-MapaVidro([bool]$claro, [string]$acc, [bool]$neon = $false) {
    $rgb = $acc.TrimStart('#').ToUpper()
    $m = @{}
    foreach ($a in @('14', '1F', '26', '4D', '59', '66')) { $m["#$($a)60CDFF"] = "#$a$rgb" }
    $m['#1F4F8CFF'] = "#1F$rgb"; $m['#60CDFF'] = $acc; $m['#4F8CFF'] = $acc; $m['#2E3B82F6'] = "#2E$rgb"
    if ($neon) {
        # Neon: azul-marinho profundo, bordas azuis e texto azulado
        $p = @{ '#161619' = '#040B1A'; '#1E1E22' = '#0AFFFFFF'; '#26262C' = '#2E3C8CFF'; '#26262B' = '#B30C1A3A'; '#2E2E34' = '#473C8CFF'
            '#2C2C32' = '#CC0E1E40'; '#3A3A42' = '#663C8CFF'; '#2A2A30' = '#1A3C8CFF'; '#34343B' = '#263C8CFF'; '#35353C' = '#263C8CFF'; '#4A4A52' = '#4D3C8CFF'
            '#2C2C2C' = '#0E1E40'; '#202024' = '#040B1A'; '#2E2E36' = '#333C8CFF'; '#262A33' = '#1A3C8CFF'; '#1A1A1F' = '#040B1A'; '#CC1E1E22' = '#CC061230'
            '#FFFFFF' = '#EAF2FF'; '#C5C5C5' = '#B7C8E4'; '#B9B9C2' = '#B7C8E4'; '#C8C8D0' = '#B7C8E4'; '#D0D0D8' = '#C9D8F0'
            '#9A9AA5' = '#8FA6C8'; '#9D9D9D' = '#8FA6C8'; '#9AA1AE' = '#8FA6C8'
            '#6CCB5F' = '#4ADE80'; '#3DDC84' = '#4ADE80'; '#86EFAC' = '#4ADE80'; '#FCE100' = '#FBBF24'; '#F5B83D' = '#FBBF24'; '#FF99A4' = '#F87171'; '#FF5C5C' = '#F87171'
            '#1F2F25' = '#1F22C55E'; '#1E3B2C' = '#1F22C55E'; '#2E4A36' = '#2E22C55E'; '#3A2A1F' = '#1FF59E0B'; '#2E2A1A' = '#1AF59E0B'; '#3A2F1A' = '#1FF59E0B'
            '#5A4A1F' = '#4DF59E0B'; '#3D3219' = '#26F59E0B'; '#3B1E22' = '#1FEF4444' }
    } elseif (-not $claro) {
        $p = @{ '#161619' = '#0F2731'; '#1E1E22' = '#0AFFFFFF'; '#26262C' = '#12FFFFFF'; '#26262B' = '#0EFFFFFF'; '#2E2E34' = '#17FFFFFF'
            '#2C2C32' = '#14FFFFFF'; '#3A3A42' = '#22FFFFFF'; '#2A2A30' = '#12FFFFFF'; '#34343B' = '#1AFFFFFF'; '#35353C' = '#1AFFFFFF'; '#4A4A52' = '#2AFFFFFF'
            '#2C2C2C' = '#163542'; '#202024' = '#0F2731'; '#2E2E36' = '#17FFFFFF'; '#262A33' = '#14FFFFFF'; '#1A1A1F' = '#0F2731'; '#CC1E1E22' = '#CC0F2731'
            '#FFFFFF' = '#E6EEF1'; '#C5C5C5' = '#B9CAD1'; '#B9B9C2' = '#B9CAD1'; '#C8C8D0' = '#B9CAD1'; '#D0D0D8' = '#C9D7DC'
            '#9A9AA5' = '#8BA2AB'; '#9D9D9D' = '#8BA2AB'; '#9AA1AE' = '#8BA2AB'
            '#6CCB5F' = '#9BD9AE'; '#3DDC84' = '#9BD9AE'; '#86EFAC' = '#9BD9AE'; '#FCE100' = '#E7C977'; '#F5B83D' = '#E7C977'; '#FF99A4' = '#F0A3AA'; '#FF5C5C' = '#F0A3AA'
            '#1F2F25' = '#1F9BD9AE'; '#1E3B2C' = '#1F9BD9AE'; '#2E4A36' = '#2E9BD9AE'; '#3A2A1F' = '#1FE7C977'; '#2E2A1A' = '#1AE7C977'; '#3A2F1A' = '#1FE7C977'
            '#5A4A1F' = '#4DE7C977'; '#3D3219' = '#26E7C977'; '#3B1E22' = '#1FF0A3AA' }
    } else {
        $p = @{ '#161619' = '#EAF1F3'; '#1E1E22' = '#80FFFFFF'; '#26262C' = '#120D2B38'; '#26262B' = '#9EFFFFFF'; '#2E2E34' = '#140D2B38'
            '#2C2C32' = '#B3FFFFFF'; '#3A3A42' = '#1F0D2B38'; '#2A2A30' = '#CCFFFFFF'; '#34343B' = '#E6FFFFFF'; '#35353C' = '#1A0D2B38'; '#4A4A52' = '#330D2B38'
            '#2C2C2C' = '#F7FAFB'; '#202024' = '#EAF1F3'; '#2E2E36' = '#140D2B38'; '#262A33' = '#B3FFFFFF'; '#1A1A1F' = '#EAF1F3'; '#CC1E1E22' = '#CCEAF1F3'
            '#08FFFFFF' = '#080D2B38'; '#0AFFFFFF' = '#0A0D2B38'; '#0DFFFFFF' = '#0D0D2B38'; '#0FFFFFFF' = '#0F0D2B38'; '#12FFFFFF' = '#140D2B38'; '#14FFFFFF' = '#140D2B38'
            '#15FFFFFF' = '#150D2B38'; '#17FFFFFF' = '#1A0D2B38'; '#1AFFFFFF' = '#1A0D2B38'; '#1FFFFFFF' = '#1F0D2B38'; '#26FFFFFF' = '#260D2B38'; '#40FFFFFF' = '#330D2B38'
            '#5CFFFFFF' = '#4D0D2B38'; '#80FFFFFF' = '#660D2B38'; '#8AFFFFFF' = '#800D2B38'; '#C8FFFFFF' = '#C80D2B38'; '#26000000' = '#0D0D2B38'
            '#FFFFFF' = '#13303B'; '#C5C5C5' = '#35505B'; '#B9B9C2' = '#35505B'; '#C8C8D0' = '#35505B'; '#D0D0D8' = '#35505B'; '#E5E7EB' = '#35505B'
            '#9A9AA5' = '#6A828B'; '#9D9D9D' = '#6A828B'; '#9AA1AE' = '#6A828B'
            '#6CCB5F' = '#2E8B57'; '#3DDC84' = '#2E8B57'; '#86EFAC' = '#2E8B57'; '#FCE100' = '#A87B12'; '#F5B83D' = '#A87B12'; '#FF99A4' = '#C0392B'; '#FF5C5C' = '#C0392B'
            '#1F2F25' = '#262E8B57'; '#1E3B2C' = '#262E8B57'; '#2E4A36' = '#332E8B57'; '#3A2A1F' = '#26A87B12'; '#2E2A1A' = '#1FA87B12'; '#3A2F1A' = '#26A87B12'
            '#5A4A1F' = '#59A87B12'; '#3D3219' = '#2EA87B12'; '#3B1E22' = '#26C0392B'; '#33FF6378' = '#33C0392B'
            '#1FFCE100' = '#26A87B12'; '#59FCE100' = '#59A87B12'; '#146CCB5F' = '#1A2E8B57'; '#596CCB5F' = '#592E8B57'; '#1F6CCB5F' = '#262E8B57'; '#226CCB5F' = '#262E8B57'; '#666CCB5F' = '#662E8B57' }
    }
    foreach ($k in $p.Keys) { $m[$k] = $p[$k] }
    $m
}
$script:TemaMapa = $null
if ($script:Vidro) {
    $script:TemaMapa = New-MapaVidro $script:Claro $AccentHex $script:Neon
    $script:ColorMap = $script:TemaMapa
}
# Aplica o mapa a um texto XAML (janela e módulos). Um passo só, para uma cor trocada não ser trocada de novo.
function Convert-TemaXaml([string]$x) {
    if (-not $script:TemaMapa -or -not $x) { return $x }
    $x = $x.Replace('<Setter Property="Background" Value="#C42B1C"/><Setter Property="Foreground" Value="#FFFFFF"/>', '<Setter Property="Background" Value="#C42B1C"/><Setter Property="Foreground" Value="__BRANCO__"/>')
    $ev = [System.Text.RegularExpressions.MatchEvaluator] { param($mt) $k = $mt.Value.ToUpper(); if ($script:TemaMapa.ContainsKey($k)) { $script:TemaMapa[$k] } else { $mt.Value } }
    $x = [regex]::Replace($x, '#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?\b', $ev)
    $x.Replace('__BRANCO__', '#FFFFFF')
}

# ---------------------------------------------------------------- Interface (XAML)
. (Join-Path $OdinDir 'modulos\Janela.ps1')
$tm = $script:Temas[$script:TemaNome]; $base = $script:Temas['Escuro']
if ($script:SemAnimCedo) { $xamlText = [regex]::Replace($xamlText, '(?s)<!--HOVER-->.*?<!--/HOVER-->', '') }
if ($script:Neon) {
    # Neon: botão principal com degradê de cima para baixo e um brilho azul; os outros botões ficam sem brilho
    $xamlText = $xamlText.Replace('<Style TargetType="Button">
      <Setter Property="Background" Value="__ACC__"/>', '<Style TargetType="Button">
      <Setter Property="Background"><Setter.Value><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="__ACCCLARO__" Offset="0"/><GradientStop Color="__ACCESC__" Offset="1"/></LinearGradientBrush></Setter.Value></Setter>
      <Setter Property="Effect"><Setter.Value><DropShadowEffect Color="__ACC__" BlurRadius="16" ShadowDepth="0" Opacity="0.45"/></Setter.Value></Setter>')
    foreach ($k in @('Ghost', 'Danger', 'IconBtn')) { $xamlText = $xamlText.Replace("<Style x:Key=`"$k`" TargetType=`"Button`" BasedOn=`"{StaticResource {x:Type Button}}`">", "<Style x:Key=`"$k`" TargetType=`"Button`" BasedOn=`"{StaticResource {x:Type Button}}`"><Setter Property=`"Effect`" Value=`"{x:Null}`"/>") }
    # cartões: azul-marinho em degradê, borda azul
    $xamlText = $xamlText.Replace('<Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#26262B"/>', '<Style x:Key="Card" TargetType="Border">
      <Setter Property="Background"><Setter.Value><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#D9122A55" Offset="0"/><GradientStop Color="#D9081634" Offset="1"/></LinearGradientBrush></Setter.Value></Setter>')
    # item ativo do menu: faixa azul que some para a direita, borda fina e a barrinha com brilho
    $xamlText = $xamlText.Replace('<Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background" Value="__ACCSEL__"/><Setter TargetName="pill" Property="Visibility" Value="Visible"/></Trigger>', '<Trigger Property="IsSelected" Value="True"><Setter TargetName="bd" Property="Background"><Setter.Value><LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#8C__ACCRGB__" Offset="0"/><GradientStop Color="#1A__ACCRGB__" Offset="1"/></LinearGradientBrush></Setter.Value></Setter><Setter TargetName="bd" Property="BorderBrush" Value="#59__ACCRGB__"/><Setter TargetName="bd" Property="BorderThickness" Value="1"/><Setter TargetName="pill" Property="Visibility" Value="Visible"/><Setter TargetName="pill" Property="Effect"><Setter.Value><DropShadowEffect Color="__ACC__" BlurRadius="10" ShadowDepth="0" Opacity="0.9"/></Setter.Value></Setter></Trigger>')
    $xamlText = Convert-TemaXaml $xamlText
} elseif ($script:Vidro) {
    # botão principal em degradê (destaque mais escuro -> destaque)
    $xamlText = $xamlText.Replace('<Style TargetType="Button">
      <Setter Property="Background" Value="__ACC__"/>', '<Style TargetType="Button">
      <Setter Property="Background"><Setter.Value><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="__ACCESC__" Offset="0"/><GradientStop Color="__ACC__" Offset="1"/></LinearGradientBrush></Setter.Value></Setter>')
    $xamlText = Convert-TemaXaml $xamlText
} elseif ($script:TemaNome -ne 'Escuro') {
    foreach ($k in @('Bg', 'Area', 'AreaBorda', 'Card', 'CardBorda', 'Ghost', 'GhostBorda')) { $xamlText = $xamlText.Replace($base[$k], $tm[$k]) }
}
if ($script:TemaNome -eq 'Clássico') {
    $xamlText = $xamlText.Replace('<Setter Property="CornerRadius" Value="16"/>', '<Setter Property="CornerRadius" Value="8"/>').Replace('CornerRadius="10" Padding="{TemplateBinding Padding}"', 'CornerRadius="4" Padding="{TemplateBinding Padding}"').Replace('CornerRadius="18" Margin="0,0,8,8"', 'CornerRadius="8,0,0,0" Margin="0"')
}
if ($script:Densidade -eq 'Compacto') {
    $xamlText = $xamlText.Replace('<Setter Property="Padding" Value="20,18"/>', '<Setter Property="Padding" Value="14,12"/>').Replace('<Setter Property="Padding" Value="16,7"/>', '<Setter Property="Padding" Value="12,5"/>').Replace('<Setter Property="MinHeight" Value="36"/>', '<Setter Property="MinHeight" Value="30"/>').Replace('Margin="8,1" Height="38"', 'Margin="8,1" Height="32"')
}
# cores do fundo de vidro (degradê e manchas); fora do vidro o fundo fica escondido
$fundo = if ($script:Neon) { @('#061430', '#040D22', '#030A1A', '#05122C', '#0E3A8C', '#1C6EFF', '#123F9E') } elseif ($script:Claro) { @('#F2F6F8', '#EAF1F3', '#E4EDF0', '#EDF3F5', '#C7DCE3', '#D3E3E8', '#C2D9E1') } else { @('#0C1D25', '#11303C', '#163A47', '#0F2731', '#1F5E73', '#1B4F63', '#22677A') }
$alfa = if ($script:Neon) { '66' } elseif ($script:Claro) { 'B3' } else { '8C' }
$xamlText = $xamlText.Replace('__F1__', $fundo[0]).Replace('__F2__', $fundo[1]).Replace('__F3__', $fundo[2]).Replace('__F4__', $fundo[3])
foreach ($i in 1..3) { $c = $fundo[3 + $i].TrimStart('#'); $xamlText = $xamlText.Replace("__M$($i)T__", "#00$c").Replace("__M$($i)__", "#$alfa$c") }
$xamlText = $xamlText.Replace('__ACCESC__', $script:AccentEsc).Replace('__ACCCLARO__', $script:AccentClaro).Replace('__ACCRGB__', $script:AccentRgb)
$xamlText = $xamlText.Replace('__ACCSEL__', $AccentSel).Replace('__ACCDIM__', $AccentDim).Replace('__ACCFG__', $AccentFg).Replace('__ACC__', $AccentHex)
Add-MarcoAbertura 'Preparar as páginas (código)'
# Hardware para as recomendações: consultado em paralelo enquanto a janela é montada
$script:HwPs = [powershell]::Create(); [void]$script:HwPs.AddScript({
    $h = @{ Cpu = ''; Gpu = ''; Notebook = $false; NGpu = $null; GpuDrv = $null; Boot = $null }
    try { $h.Cpu = "$((Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -EA Stop).ProcessorNameString)".Trim() } catch {}   # pelo Registro: o Win32_Processor mede a carga por 1 s antes de responder
    try { $v = @(Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Remote|Virtual|Parsec' }); $h.NGpu = $v.Count; $h.Gpu = "$($v[0].Name)".Trim(); $h.GpuDrv = "$($v[0].DriverVersion)" } catch {}
    try { $h.Notebook = [bool](Get-CimInstance Win32_Battery -EA Stop) } catch {}
    try { $h.Boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime } catch {}
    try { $mm = @(Get-CimInstance Win32_PhysicalMemory); $h.RamVel = @(($mm | Measure-Object ConfiguredClockSpeed -Minimum).Minimum, ($mm | Measure-Object Speed -Maximum).Maximum) } catch { $h.RamVel = @(0, 0) }
    $h.UltBoot = [datetime]::MinValue; try { $e = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -EA Stop; if ($e) { $h.UltBoot = $e.TimeCreated } } catch {}
    $h
}); $script:HwAs = $script:HwPs.BeginInvoke()
Set-Splash 'Montando a janela...' 45
# lê direto do texto (sem os espaços entre as peças, que virariam espaço entre palavras)
$xs = New-Object Xml.XmlReaderSettings; $xs.IgnoreWhitespace = $true
$win = [Windows.Markup.XamlReader]::Load([Xml.XmlReader]::Create((New-Object IO.StringReader $xamlText), $xs))
Add-MarcoAbertura 'Montar a janela (XAML)'
Set-Splash 'Preparando as páginas...' 60
# cria uma variável para cada peça com nome (são mais de mil: aqui cada milésimo conta)
function Set-NomesXaml([string]$Texto, $Raiz) {
    $vistos = New-Object 'Collections.Generic.HashSet[string]'; $va = $ExecutionContext.SessionState.PSVariable
    foreach ($m in [regex]::Matches($Texto, 'x:Name="([^"]+)"')) { $n = $m.Groups[1].Value; if ($vistos.Add($n)) { $el = $Raiz.FindName($n); if ($el) { $va.Set("script:$n", $el) } } }
}
Set-NomesXaml $xamlText $win
$lblAdmin.Text = "Executando como administrador`nDados: $DataDir"
# Vidro fosco: fundo em degradê, menu num cartão de vidro e a área de conteúdo sem moldura (os cartões ficam direto no fundo)
if ($script:Vidro) {
    try {
        $gdFundo.Visibility = 'Visible'
        if ($script:Neon) { $vbRaios.Visibility = 'Visible' }
        $bdNavCard.Margin = '10,10,10,10'; $bdNavCard.Background = Brush '#26262B'; $bdNavCard.BorderBrush = Brush '#2E2E34'; $bdNavCard.BorderThickness = 1
        $bdArea.Background = [Windows.Media.Brushes]::Transparent; $bdArea.BorderBrush = [Windows.Media.Brushes]::Transparent; $bdArea.BorderThickness = 0; $bdArea.Margin = '0,0,4,4'
    } catch {}
}

# ---------------------------------------------------------------- Abertura rápida (1.2.46)
# O que não aparece no Painel é montado depois da janela aberta, uma parte por vez; clicar antes numa página monta a dela na hora
# >>> montar
$script:Montar = New-Object Collections.Specialized.OrderedDictionary; $script:MontarMs = 0.0
function Add-Montar([string]$K, [scriptblock]$Acao) { $script:Montar[$K] = $Acao }
function Invoke-Montar([string]$K) {
    if (-not $script:Montar.Contains($K)) { return }
    $ac = $script:Montar[$K]; $script:Montar.Remove($K)   # sai da fila antes: cada parte roda uma vez só
    $rel = [Diagnostics.Stopwatch]::StartNew(); try { . $ac } catch { Write-ErroTela "Montar $K" $_ }; $script:MontarMs += $rel.Elapsed.TotalMilliseconds
}
# a próxima da fila; as que dependem da leitura do processador e da placa esperam ela chegar
function Get-MontarProxima([bool]$HwPronto) { foreach ($k in @($script:Montar.Keys)) { if ($HwPronto -or $k -notin 'hw', 'pOtimizar') { return $k } }; $null }
# o que cada página precisa ter pronto antes de aparecer
function Invoke-MontarPagina([string]$Pg) {
    if ($Pg -eq 'pPainel' -or -not $script:Montar.Count) { return }
    Invoke-Montar 'trilhas'; Invoke-Montar 'hw'; if ($Pg -in 'pAndroid', 'pTv', 'pDispositivos', 'pBackup') { Invoke-Montar 'adb' }; if ($Pg -eq 'pTv') { Invoke-Montar 'tvfileira' }; if ($Pg -eq 'pGravar') { Invoke-Montar 'pConversor' }; Invoke-Montar $Pg
}
# >>> montar-fim
function Start-MontarResto {
    $script:TmMontar = New-Object Windows.Threading.DispatcherTimer([Windows.Threading.DispatcherPriority]::ApplicationIdle); $script:TmMontar.Interval = [TimeSpan]::FromMilliseconds(700)
    $script:TmMontar.Add_Tick({
        $script:TmMontar.Interval = [TimeSpan]::FromMilliseconds(150)
        if ($script:Montar.Count) { $k = Get-MontarProxima ([bool]$script:HwAs.IsCompleted); if ($k) { Invoke-Montar $k }; return }
        $script:TmMontar.Stop();
        try { Add-Content -LiteralPath (Join-Path $DataDir 'abertura-tempos.txt') -Encoding UTF8 -Value ('    (o resto ficou pronto aos {0:N1} s, com a janela já aberta; {1:N1} s de trabalho)' -f ((Get-Date) - $script:MarcoIni).TotalSeconds, ($script:MontarMs / 1000)) } catch {}
    }); $script:TmMontar.Start()
}

# Navegação
$Nav.Add_SelectionChanged({
    if (-not $Nav.SelectedItem) { return }
    $tag = $Nav.SelectedItem.Tag; if (-not $tag) { return }
    try { Update-NavGlow $tag } catch {}
    $cvSub = $null; if ("$tag" -match '\|') { $cvSub = "$tag".Split('|')[1]; $tag = "$tag".Split('|')[0] }
    $relPg = [Diagnostics.Stopwatch]::StartNew(); Invoke-MontarPagina $tag
    if ($tag -ne 'pPerifericos' -and -not $script:Montar.Contains('pPerifericos')) { try { Stop-PfAtivo } catch {} }
    foreach ($c in $Pages.Children) {
        if ($c.Name -eq $tag) {
            $c.Visibility = 'Visible'
            if ($script:Cfg.SemAnimacao) { $c.Opacity = 1; $c.Effect = $null }
            else {
                # transição leve: a página aparece esmaecendo e subindo um pouco (sem desfoque, que redesenhava a página inteira a cada quadro)
                $c.Effect = $null
                $c.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(0, 1, [TimeSpan]::FromMilliseconds(180))))
                try {
                    $ez = New-Object Windows.Media.Animation.QuinticEase; $ez.EasingMode = 'EaseOut'
                    $tt = New-Object Windows.Media.TranslateTransform(0, 8); $c.RenderTransform = $tt
                    $ay = New-Object Windows.Media.Animation.DoubleAnimation(8, 0, [TimeSpan]::FromMilliseconds(240)); $ay.EasingFunction = $ez
                    $tt.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, $ay)
                } catch {}
            }
        } else { $c.Visibility = 'Collapsed' }
    }
    # páginas com abas internas montam na hora; o resto carrega logo depois que a página já apareceu
    # (trocando rápido de aba, só a última carrega)
    $script:PagAlvo = $tag; $script:PagSub = $cvSub; $script:PagRelogio = $relPg
    if ($tag -in @('pAndroid', 'pTv', 'pBackup', 'pConversor')) { Invoke-PaginaAbrir $tag $cvSub }
    else {
        $script:PagAgendada = $tag
        [void]$win.Dispatcher.BeginInvoke([Action]{
            $t = $script:PagAgendada; $script:PagAgendada = $null
            if ($t -and $t -eq $script:PagAlvo) { try { Invoke-PaginaAbrir $t $script:PagSub } catch { Write-ErroTela "Abrir $t" $_ } }
        }, [Windows.Threading.DispatcherPriority]::ContextIdle)
    }
})
function Invoke-PaginaAbrir([string]$tag, $cvSub) {
    switch ($tag) {
        'pInicializacao' { if (-not $script:StartupItems) { Load-Startup } }
        'pDesinstalar'   { if (-not $script:AllProgs) { Load-Progs } }
        'pProgramas'     { if (-not $script:InstChecked) { $script:InstChecked = $true; Check-Instalados } }
        'pLimpeza'       { Show-LimpHist; if (-not $script:LimpTam.Count) { Start-Task 'Análise de limpeza' $jobLimpeza @{ Modo = 'analisar'; Cats = (Get-CleanCats -Todas) } } }
        'pMeuPC'         { if (-not $script:Ficha -and -not $script:PreFicha) { Start-Task 'Ficha do PC' $jobFicha }; $script:PreFicha = $true }
        'pOtimizar'      { if (-not $script:TweaksLidos -or ((Get-Date) - $script:TweaksLidos).TotalSeconds -gt 60) { Refresh-Tweaks; $script:TweaksLidos = Get-Date }; if (-not $script:OtzTab) { Set-OtzTab 'Jogos' } }
        'pPartida'       { if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs } else { Update-PartidaResumo }; Show-UltPartida }
        'pDesempenho'    { if (-not $cbSessoes.Items.Count) { Load-Sessoes } }
        'pAndroid'       { try { Set-MobImagens } catch {}; if (-not $wpMobAbas.Children.Count) { New-SubAbas $wpMobAbas @(@('Visão geral', @($ugMobVisao, $spAnMob, $bdMobAvisos)), @('Conexão e APK', $gdMobBase), @('Diagnóstico e limpeza', $gdMobGeral), @('Backup', $gdMobBackup), @('Arquivos', $bdMobArquivos), @('Apps', $bdMobApps), @('Relógio', $spRelogio)) 'Mobile'; if (-not $script:MobAlvo -and $wpMobAbas.Tag.Atual -eq 'Visão geral') { Set-SubAba $wpMobAbas 'Conexão e APK'; $script:Cfg.AbaMobile = 'Visão geral'; $script:AbaSozinha = 'Mob' } }; try { Start-CelAuto } catch {} }
        'pTv'            { try { Set-TvImagens } catch {}; if (-not $wpTvAbas.Children.Count) { New-SubAbas $wpTvAbas @(@('Controle', $bdTvControle), @('Conexão e APK', $gdTvBase), @('Diagnóstico e limpeza', @($spAnTv, $gdTvDiag)), @('Instalar apps', $bdTvInstalar), @('Apps', $bdTvBloat)) 'Tv'; if (-not $Sync.TvSerial -and $wpTvAbas.Tag.Atual -eq 'Controle') { Set-SubAba $wpTvAbas 'Conexão e APK'; $script:Cfg.AbaTv = 'Controle'; $script:AbaSozinha = 'Tv' } } }
        'pTv'            { if (-not $Sync.TvSerial -and -not $script:TvAutoTentou -and $script:Cfg.TvAuto -ne $false -and $script:Cfg.TvIp -and $Sync.Adb) { $script:TvAutoTentou = $true; $btnTvConnect.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } }
        'pDrivers'       { if ($null -eq $lvDrvHist.ItemsSource) { Show-DrvHist } }
        'pReparo'        { if (-not $ugSeguranca.Children.Count -and -not $script:PreReparo) { Start-Task 'Segurança do PC' $jobSeguranca; Start-Task 'Listar pontos de restauração' $jobPontos }; $script:PreReparo = $true }
        'pRede'          { Draw-Monitor }
        'pDrivers'       { if (-not $script:DrvScanned) { Start-DrvScan } else { Update-DrvVerificado } }
        'pDiscos'        { if (-not $lvDiscos.ItemsSource) { Load-Discos } }
        'pBackup'        { if (-not $wpBkAbas.Children.Count) { New-SubAbas $wpBkAbas @(@('Antes de formatar', $bdBkFazer), @('Copiar unidade ou pasta', $bdBkCopiar), @('Restaurar', $bdBkRest)) 'Backup'; try { Update-CopAuto } catch {}; Start-Task 'Ver Wi-Fi e chave do Windows' $jobBkInfo $script:WlanDir } }
        'pArquivos'      { if (-not $script:GanhosDados) { $script:GanhosDados = @{}; Start-Task 'Ganhos rápidos' $jobGanhos } }
        'pBackup'        { Load-CopHist; Update-CopInfo }
        'pConversor'     { Check-CvMotores; if ($cvSub) { try { $script:CvNoMenu = $true; Set-CvTab $cvSub } catch {} } }
        'pPendrive'      { Update-Pendrive }
        'pPerifericos'   { Show-PfPagina }
        'pGravar'        { Check-GrMotor; Update-GrRecentes; if ($script:GrCfg.Modo -eq 'janela') { Update-GrAlvo } }
        'pLuz'           { Show-Luz }
        'pDispositivos'  { Start-Hub; if (-not $script:NavPastaAberta) { Set-NavPasta $true } }
        'pLinha'         { if (-not $script:TlDados) { Start-Linha } else { Show-Linha } }
    }

    Add-TempoAba $tag
}
$script:AbasTemposArq = Join-Path $DataDir 'abas-tempos.txt'
try { if ((Test-Path -LiteralPath $script:AbasTemposArq) -and (Get-Item -LiteralPath $script:AbasTemposArq).Length -gt 60KB) { $u = Get-Content -LiteralPath $script:AbasTemposArq -Tail 400 -Encoding UTF8; Set-Content -LiteralPath $script:AbasTemposArq -Value $u -Encoding UTF8 } } catch {}
function Add-TempoAba([string]$tag) {
    try {
        if (-not $script:PagRelogio) { return }
        $ms = $script:PagRelogio.ElapsedMilliseconds; $script:PagRelogio = $null
        $nome = ($script:NavPaginas | Where-Object { $_[0] -eq $tag } | Select-Object -First 1)
        Add-Content -LiteralPath $script:AbasTemposArq -Value ('{0}  {1,-28} {2,6} ms' -f (Get-Date).ToString('dd/MM HH:mm:ss'), $(if ($nome) { $nome[2] } else { $tag }), $ms) -Encoding UTF8
    } catch {}
}

. (Join-Path $OdinDir 'modulos\Painel.ps1')
. (Join-Path $OdinDir 'modulos\CopiarUnidade.ps1')
. (Join-Path $OdinDir 'modulos\MeuPC.ps1')
. (Join-Path $OdinDir 'modulos\Limpeza.ps1')
. (Join-Path $OdinDir 'modulos\Otimizar.ps1')
. (Join-Path $OdinDir 'modulos\JogosPerfis.ps1')
. (Join-Path $OdinDir 'modulos\Inicializacao.ps1')
. (Join-Path $OdinDir 'modulos\Programas.ps1')
. (Join-Path $OdinDir 'modulos\RedeDrivers.ps1')
. (Join-Path $OdinDir 'modulos\Celular.ps1')
. (Join-Path $OdinDir 'modulos\JanelasTema.ps1')
. (Join-Path $OdinDir 'modulos\AppsCelularTv.ps1')
. (Join-Path $OdinDir 'modulos\Sessoes.ps1')
. (Join-Path $OdinDir 'modulos\ModoPartida.ps1')
. (Join-Path $OdinDir 'modulos\Arquivos.ps1')
. (Join-Path $OdinDir 'modulos\Backup.ps1')
. (Join-Path $OdinDir 'modulos\Atalho.ps1')
. (Join-Path $OdinDir 'modulos\ContaLuz.ps1')
. (Join-Path $OdinDir 'modulos\LinhaTempo.ps1')
. (Join-Path $OdinDir 'modulos\Aparelhos.ps1')
. (Join-Path $OdinDir 'modulos\Avisos.ps1')
. (Join-Path $OdinDir 'modulos\Layout.ps1')
. (Join-Path $OdinDir 'modulos\Abas.ps1')
. (Join-Path $OdinDir 'modulos\Monitor.ps1')
. (Join-Path $OdinDir 'modulos\Kits.ps1')
. (Join-Path $OdinDir 'modulos\Velocidade.ps1')
. (Join-Path $OdinDir 'modulos\Tarefas.ps1')
. (Join-Path $OdinDir 'modulos\ControleTv.ps1')
. (Join-Path $OdinDir 'modulos\Configuracoes.ps1')
. (Join-Path $OdinDir 'modulos\Atualizacao.ps1')
# ================================================================= Resultados das tarefas
$HandlersBase = @{
    'Score' = { param($v)
        $tScore.Text = $v.Score; Show-Issues @($v.Itens)
        $cs = if ($v.Score -ge 80) { '#3DDC84' } elseif ($v.Score -ge 60) { '#F5B83D' } else { '#FF5C5C' }
        $tScore.Foreground = Brush '#FFFFFF'; $pScoreArc.Stroke = Brush $cs; $pScoreArc.Data = Arc-Geo ([double]$v.Score / 100); Set-NotaEtiqueta ([int]$v.Score)
        $tScoreLbl.Text = 'Analisado agora.'
        try {
            $h = @(); if (Test-Path $HistFile) { $h = @(Get-Content $HistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
            $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Nota = $v.Score }
            ConvertTo-Json -InputObject @($h | Select-Object -Last 30) | Set-Content $HistFile -Encoding UTF8
        } catch {}
        Show-Hist; Set-FaixaDet $true }
    'Info'        = { param($v) $txtInfo.Text = $v }
    'Disks'       = { param($v) $lvDisks.ItemsSource = @($v) }
    'Rede'        = { param($v) $tRedeRes.Text = $v }
    'Drivers'     = { param($v) $lvDrivers.ItemsSource = @($v) }
    'Pontos'      = { param($v) $lvPontos.ItemsSource = @($v) }
    'ReloadProgs' = { param($v) Load-Progs }
    'AdbPath'     = { param($v) Set-AdbStatus; if ($Sync.Adb) { Start-Task 'Procurar celulares' $jobDevs; if ($pDispositivos.Visibility -eq 'Visible') { Start-Hub } } }
    'AdbDevs'     = { param($v) Show-MobDevs @($v.Devs) ([int]$v.Tvs); Set-RelDevs $v.Rels; Resume-ApkCel; Resume-ApkRel }
    'AndInfo'     = { param($v)
        Show-AndDiag $v
        $txt = $v.Text
        try {
            $b = $v.Bat; $f = Join-Path $DataDir ("bateria-{0}.json" -f ($b.Serial -replace '[^\w\-]', '_'))
            $h = @(); if (Test-Path $f) { $h = @(Get-Content $f -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
            $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Nivel = $b.Nivel; Temp = $b.Temp; Cap = $b.Cap; Saude = $b.Saude }
            ConvertTo-Json -InputObject @($h | Select-Object -Last 100) | Set-Content $f -Encoding UTF8
            $lines = @($h | Select-Object -Last 10 | ForEach-Object { '  {0}  {1,3}%  {2,5:N1}°C  {3,7}  {4}' -f $_.Data, $_.Nivel, [double]$_.Temp, $(if ($_.Cap) { "~$($_.Cap) mAh" } else { '-' }), $_.Saude })
            $txt += "`r`n== HISTÓRICO DA BATERIA ($($b.Modelo)) ==`r`n" + ($lines -join "`r`n")
            $caps = @($h | Where-Object { $_.Cap } | ForEach-Object { [double]$_.Cap })
            if ($caps.Count -ge 3) { $txt += ("`r`n  Tendência da capacidade estimada: {0:N0} mAh (1ª) -> {1:N0} mAh (média das 3 últimas). Meça com a bateria acima de 50% para comparar melhor." -f $caps[0], (($caps | Select-Object -Last 3 | Measure-Object -Average).Average)) }
        } catch {}
        $txtAndInfo.Text = $txt }
    'Pkgs'        = { param($v) $PkgProf[$v.K].Data = $v.D; Filter-Pkgs $v.K; if ($v.K -eq 'Tv') { Show-TvLoja }; Log ("{0} apps no total, {1} instalados pelo usuário." -f @($v.D.All).Count, @($v.D.User).Count) }
    'RefreshPkgs' = { param($v) Load-Pkgs $v }
    'TvConn'      = { param($v) $script:TvOcupada = ''; $Sync.TvSerial = $v.Serial; Resume-Apk 'Tv' ([bool]$v.Serial) $v.Msg; if (-not $v.Serial) { Show-TvUsadas }; if ($v.Serial) { Load-Pkgs 'Tv'; Add-TvUsada $v.Serial $v.Nome }; $tTvStatus.Text = $v.Msg; $tTvStatus.Foreground = if ($v.Serial) { Brush '#3DDC84' } else { Brush '#F5B83D' }
        $script:TvInfo = if ($v.Serial) { @{ Nome = "$($v.Nome)"; And = "$($v.And)"; Ip = "$($v.Serial)"; Box = [bool]$v.Box } } else { $null }; try { Update-TvDevCard } catch {} }
    'TvInfo'      = { param($v) $txtTvInfo.Text = $v.Text; $tTvScore.Text = $v.Score; $tTvScore.Foreground = if ($v.Score -ge 80) { Brush '#3DDC84' } elseif ($v.Score -ge 60) { Brush '#F5B83D' } else { Brush '#FF5C5C' } }
    'Update'      = { param($v)
        if (Test-Newer $v.Ver $OdinVersion) { Show-UpdNova $v } elseif ($v.Manual) { Show-UpdEmDia } }
    'UpdateReady' = { param($v) Apply-Update $v }
    'MfList'      = { param($v) $lvMf.ItemsSource = @($v.Rows); $txtMfPath.Text = $v.Path }
    'MfRefresh'   = { param($v) Mf-Load }
    'Nvidia'      = { param($v)
        if ($v.Erro) { $tNv.Text = "$($v.Erro)"; return }
        $script:NvUrl = $v.Url
        $novo = $false; try { $novo = [double]$v.Novo -gt [double]$v.Atual } catch {}
        $tNv.Text = if ($novo) { "Driver novo disponível para a $($v.Gpu): $($v.Novo) (lançado em $($v.Data)). Você tem o $($v.Atual). Atualize pelo app da NVIDIA ou em Página do driver." } else { "Driver da $($v.Gpu) em dia: $($v.Atual)." }
        $tNv.Foreground = if ($novo) { Brush '#FCE100' } else { Brush '#6CCB5F' }
        if ($novo) { Notify 'Driver NVIDIA novo' "A versão $($v.Novo) está disponível para a sua $($v.Gpu)." } }
    'AppIcon'     = { param($v) Set-AppIcon $v.Id $v.File }
    'Instalados'  = { param($v)
        $script:Instalados = @{}; foreach ($i in @($v)) { $script:Instalados[$i] = $true }
        Update-ProgStatus; Show-ProgView $script:ProgView.Modo $script:ProgView.Arg }
    'ProgUpd'     = { param($v)
        $script:ProgUpd = @{}; foreach ($i in @($v.Ids)) { $script:ProgUpd[$i] = $true }; $script:ProgUpdN = [int]$v.N
        Update-ProgStatus; if ($script:ProgView.Modo -ne 'busca') { Show-ProgView $script:ProgView.Modo $script:ProgView.Arg } }
    'ProgWinget'  = { param($v)
        if ($script:ProgView.Modo -ne 'busca' -or "$($script:ProgView.Arg)" -ne $v.Q) { return }
        $wpProgWinget.Children.Clear(); $its = @($v.Itens)
        foreach ($x in $its) { [void]$wpProgWinget.Children.Add((New-ProgCard $x.Id $x.Nome ("$($x.Id) · $($x.Ver)") $false $x.Fonte)) }
        $tProgWingetSub.Text = if ($its.Count) { 'Programas fora da lista do ROdin. Vêm do winget, mas não passaram pela curadoria do ROdin: confira o nome e a empresa antes de instalar.' } else { 'Nada encontrado no winget.' }
        if (-not $its.Count -and -not $wpProgLista.Children.Count) {
            $spProgWinget.Visibility = 'Collapsed'; $bdProgNada.Visibility = 'Visible'; $tProgNada.Text = 'Não encontramos "' + $v.Q + '" no ROdin nem no winget.'
        } }
    'SpeedInfo'   = { param($v)
        $tSpIsp.Text = if ($v.Isp) { "$($v.Isp)" } else { 'Provedor' }; $tSpIp.Text = "$($v.Ip)"
        if ($v.Colo) { $tSpServer.Text = 'Cloudflare'; $tSpCity.Text = $(if ($Colos[$v.Colo]) { $Colos[$v.Colo] } else { $v.Colo }) + $(if ($v.ClientCity) { "  (você: $($v.ClientCity))" } else { '' }) }
        else { $tSpServer.Text = "$($v.Server)"; $tSpCity.Text = "$($v.City)" } }
    'PartidaClosed' = { param($v) if ($script:Partida) { $script:Partida.Closed = @($v.P); $script:Partida.Nomes = @($v.N); $script:Partida.Ficou = @($v.F); $script:Partida.NFechar = @($v.N).Count; try { Show-PartidaFech; if (@($v.N).Count) { Notify-Acao 'Fechei programas para o jogo' "$((@($v.N) | ForEach-Object { Get-NomeProg $_ }) -join ', '). Eles voltam quando a partida acabar, ou clique em Reabrir." { Invoke-PartidaReabrir } 'rodin:acao/reabrir' 'Reabrir' } } catch { Log "Modo Partida: $($_.Exception.Message)" }; try { $script:Partida.RamLiberada = [math]::Max([double]0, [double]([double](Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory * 1KB - [double]$script:Partida.RamAntes)) } catch {} } }
    'Mapa'        = { param($v) $lvMapa.ItemsSource = $v.Rows; $tMapa.Text = "$($v.Root)  —  $(Fmt $v.Total) no total. Clique duas vezes numa pasta para entrar." }
    'Dup'         = { param($v) $lvDup.ItemsSource = $v.Rows; $tDup.Text = if ($v.Groups) { "$($v.Groups) grupo(s) de arquivos iguais. Dá para liberar $(Fmt $v.Waste) apagando as cópias." } else { 'Nenhum duplicado encontrado.' } }
    'Bench'       = { param($v)
        $e = [ordered]@{ Data = (Get-Date -Format 'dd/MM/yyyy HH:mm'); Single = $v.Single; Multi = $v.Multi; Ram = $v.Ram; Read = $v.Read; Write = $v.Write; Rand = $v.Rand
            PSingle = [math]::Round($v.Single / 2000); PMulti = [math]::Round($v.Multi / 10000); PRam = [math]::Round($v.Ram * 50); PDisk = [math]::Round(($v.Read + $v.Write) / 20 + $v.Rand * 10) }
        $e.Total = $e.PSingle + $e.PMulti + $e.PRam + $e.PDisk
        $h = @(); if (Test-Path $BenchFile) { try { $h = @(Get-Content $BenchFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
        $h += [pscustomobject]$e
        ConvertTo-Json -InputObject @($h | Select-Object -Last 30) | Set-Content $BenchFile -Encoding UTF8
        Show-Bench }
}

foreach ($k in @($HandlersBase.Keys)) { $Handlers[$k] = $HandlersBase[$k] }

. (Join-Path $OdinDir 'modulos\Discos.ps1')
. (Join-Path $OdinDir 'modulos\Pendrive.ps1')
# ================================================================= Iniciar
Add-Montar 'pConversor' { try { [void](Init-Conversor $win $Pages); Add-Breadcrumbs 'pConversor' } catch { Log "Conversor não carregou: $($_.Exception.Message)" } }
Add-Montar 'pGravar' { try { [void](Init-GravarTela $win $Pages); Add-Breadcrumbs 'pGravar' } catch { Log "Gravar tela não carregou: $($_.Exception.Message)" } }
Add-Montar 'pPerifericos' { try { [void](Init-Perifericos $win $Pages); Add-Breadcrumbs 'pPerifericos' } catch { Log "Periféricos não carregou: $($_.Exception.Message)" } }
try { Add-Breadcrumbs 'pPainel' } catch {}
Add-Montar 'trilhas' { Add-Breadcrumbs }
$Nav.SelectedItem = $script:NavFirst
if ($script:Portatil) { Go-Page 'pPendrive' }
Load-Backup
Add-Montar 'pOtimizar' { Invoke-Montar 'hw'; Build-Tweaks }
Show-Hist
$ultNota = Show-UltimaNota
Start-BootMedicao
$chkPontoSemanal.IsChecked = [bool]$script:Cfg.PontoSemanal; Test-PontoSemanal
$chkAnimacoes.IsChecked = -not [bool]$script:Cfg.SemAnimacao
Register-RodinProtocolo; $script:AbrirTimer.Start()
Start-Task 'Conferir o vigia do pendrive' $jobVigiaVelho
# Atualização: recado da última atualização, cartão em Configurações e vigia da pasta Downloads
try { Show-ResultadoAtualizacao; Update-UpdCartao; Find-UpdDownloads } catch {}
$script:UpdTimer.Start()
try { $script:RodinMutex = New-Object Threading.Mutex($false, 'Local\ROdinPrincipal') } catch {}
try {
    $velha = $true
    if ($ultNota) { $dt = [datetime]::ParseExact("$($ultNota.Data)", 'dd/MM/yyyy HH:mm', $null); $velha = ((Get-Date) - $dt).TotalDays -gt 7 }
    if ($velha -and $script:Cfg.SaudeAuto -ne $false) {
        $script:TmSaude = New-Object Windows.Threading.DispatcherTimer; $script:TmSaude.Interval = [TimeSpan]::FromSeconds(90)
        $script:TmSaude.Add_Tick({ $script:TmSaude.Stop(); Log 'Análise semanal da saúde do PC.'; Start-Task 'Análise de saúde do PC' $jobScore }); $script:TmSaude.Start()
    }
} catch {}
Add-Montar 'adb' { Set-AdbStatus }
Load-Sessoes
if ($script:Cfg.DriverNv -and $script:Cfg.UltDriverCheck -ne (Get-Date -Format 'yyyy-MM-dd')) { $script:Cfg.UltDriverCheck = (Get-Date -Format 'yyyy-MM-dd'); Save-Cfg; Start-Task 'Verificar driver NVIDIA' $jobNvidia }
Show-Bench
if ($NativeErr) { Log "Aviso: recursos avançados indisponíveis ($NativeErr)" }
# Leitor de sensores (LibreHardwareMonitor): usa a biblioteca oficial conferida ou a de Arquivos de Programas
# 1.2.18: só usa o LibreHardwareMonitor 0.9.5 ou mais novo. As versões antigas usam o driver WinRing0,
# que tem uma falha conhecida (CVE-2020-14979) e é marcado pelo antivírus; as novas usam o PawnIO.
$script:LhmVersaoMin = [version]'0.9.5'
function Find-LhmDll {
    $script:LhmAntigo = ''; $d = Get-MotorOficial 'lhm'; if ($d) { return $d }
    $locais = @("$env:ProgramFiles\LibreHardwareMonitor", "${env:ProgramFiles(x86)}\LibreHardwareMonitor")
    if ($script:PendRaiz) { $locais = @((Join-Path $script:PendRaiz 'ROdin\motores\lhm')) + $locais }
    foreach ($l in $locais) {
        if (-not $l -or -not (Test-Path -LiteralPath $l)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $l -Recurse -Filter 'LibreHardwareMonitorLib.dll' -EA SilentlyContinue)) {
            $v = $null; try { $v = [version](("$($f.VersionInfo.FileVersion)" -replace '[^\d\.].*$', '').Trim('.')) } catch {}
            if (-not $v -or $v -lt $script:LhmVersaoMin) { $script:LhmAntigo = if ($v) { "$v" } else { '?' }; continue }
            $d = Get-MotorSeguro $f.FullName 'leitor de sensores'; if ($d) { $script:LhmAntigo = ''; return $d }
        }
    }
    $null
}
function Test-PawnIO {
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\PawnIO') { return $true }
    [bool](Get-Service -Name 'PawnIO' -EA SilentlyContinue)
}
function Update-LhmNota {
    if (-not $script:TnLhm -or -not $script:BtnLhm) { return }
    $script:BtnLhm.IsEnabled = $true
    if ($script:LhmAntigo) {
        $script:TnLhm.Text = "O leitor de sensores instalado é antigo (versão $($script:LhmAntigo)) e usa um driver com falha de segurança conhecida (WinRing0). O ROdin não usa mais essa versão: atualize para a 0.9.5 ou mais nova, que usa o driver seguro PawnIO."
        $script:BtnLhm.Content = 'Atualizar leitor de sensores'
    } elseif ($Sync.LhmDll -and -not (Test-PawnIO)) {
        $script:TnLhm.Text = 'Falta o PawnIO, o driver seguro que o leitor de sensores usa para ler a temperatura, o consumo e a frequência da CPU e os sensores da placa-mãe.'
        $script:BtnLhm.Content = 'Instalar o PawnIO'
    } else {
        $script:TnLhm.Text = 'A placa-mãe não informa a temperatura da CPU ao Windows. O ROdin precisa do leitor de sensores (gratuito, do LibreHardwareMonitor) e do driver PawnIO.'
        $script:BtnLhm.Content = 'Instalar leitor de temperatura'
    }
}
function Restart-Sampler {
    $Sync.Run = $false; Start-Sleep -Milliseconds 1800; $Sync.Run = $true
    $Sync.LhmDll = Find-LhmDll; $Sync.LhmTestado = $false
    Remove-Item (Join-Path $DataDir 'lhm-travou.txt') -Force -EA SilentlyContinue
    if ($Sync.LhmDll) { Start-Task 'Testar leitor de temperatura' $jobLhmTeste @{ Dll = $Sync.LhmDll; Dir = $DataDir } }
    Start-Task 'Monitoramento em tempo real' $sampler
}
function Install-Lhm {
    $script:BtnLhm.IsEnabled = $false; $script:BtnLhm.Content = 'Instalando...'
    if ($Sync.LhmDll) { & $Handlers['LhmBaixado'] $null } else { Start-MotorOficial @('lhm') 'LhmBaixado' }
}
$Handlers['LhmBaixado'] = { param($v)
    if (-not (Find-LhmDll)) { Update-LhmNota; $script:BtnLhm.Content = 'Tentar de novo'; return }
    if (Test-PawnIO) { & $Handlers['LhmPronto'] 'ok'; return }
    Start-Task 'Instalar o PawnIO' {
        if (-not (Get-Command winget -EA SilentlyContinue)) { Send 'LhmPronto' 'sem-winget'; return }
        Log '  Instalando o PawnIO (driver seguro dos sensores, namazso.PawnIO)...'
        & winget install --id namazso.PawnIO --source winget -e --silent --accept-package-agreements --accept-source-agreements 2>&1 | ForEach-Object { if ("$_" -match '\w{4,}' -and "$_" -notmatch '[KM]B / |\d%\s*$') { Log "  $_" } }
        Send 'LhmPronto' 'ok'
    }
}
$Handlers['LhmPronto'] = { param($v)
    if ($v -eq 'sem-winget') { Log 'O winget não está disponível neste PC: instale o PawnIO pela página oficial (pawnio.eu).' }
    elseif (-not (Test-PawnIO)) { Log 'O PawnIO não foi instalado. Sem ele não há temperatura da CPU nem sensores da placa-mãe.' }
    else { Log 'Leitor de temperatura instalado. Ligando os sensores...' }
    Restart-Sampler; Update-LhmNota; if (Test-PawnIO) { $script:BtnLhm.IsEnabled = $false; $script:BtnLhm.Content = 'Instalado' }
}
$Sync.LhmDll = Find-LhmDll
if ($script:LhmAntigo) { Log "Leitor de sensores antigo (versão $($script:LhmAntigo), driver WinRing0) não foi carregado. Atualize em Desempenho > temperatura." }
Update-LhmNota
# Driver WinRing0 que sobrou de versões antigas do leitor (ou de outros programas): oferece remover, só com confirmação
$jobWinRing0 = {
    $l = @(Get-CimInstance Win32_SystemDriver -EA SilentlyContinue | Where-Object { $_.Name -like 'WinRing0*' -or "$($_.PathName)" -like '*WinRing0*' } | ForEach-Object { $_.Name })
    if ($l.Count) { Send 'WinRing0Achado' ($l -join ',') }
}
$Handlers['WinRing0Achado'] = { param($v)
    if ([string]$script:Cfg.WinRing0Visto -eq [string]$v) { return }
    $script:Cfg.WinRing0Visto = [string]$v; Save-Cfg
    $msg = "Encontrei o driver WinRing0 instalado no Windows ($v).`n`nEle vem de versões antigas do LibreHardwareMonitor e de alguns programas de ventoinha e RGB. Tem uma falha de segurança conhecida (CVE-2020-14979) e o antivírus costuma avisar sobre ele. O ROdin não usa mais esse driver.`n`nQuer remover? Se outro programa ainda depender dele, esse programa pode deixar de ler sensores até ser atualizado."
    if (-not (Confirm $msg -Titulo 'Driver antigo de sensores' -Botao 'Remover o driver')) { Log 'WinRing0: mantido (você escolheu não remover).'; return }
    Start-Task 'Remover driver WinRing0' {
        foreach ($n in @(([string]$Arg) -split ',' | Where-Object { $_ })) {
            & sc.exe stop $n 2>&1 | Out-Null
            $r = & sc.exe delete $n 2>&1
            if ($LASTEXITCODE -eq 0) { Log "WinRing0: serviço $n removido (some de vez após reiniciar)." } else { Log "WinRing0: não consegui remover $n ($(($r | Out-String).Trim()))." }
        }
    } $v
}
$jobLhmTeste = {
    $dll = $Arg.Dll; $marca = Join-Path $Arg.Dir 'lhm-ok.txt'; $ruim = Join-Path $Arg.Dir 'lhm-travou.txt'
    $ver = try { (Get-Item -LiteralPath $dll).VersionInfo.FileVersion } catch { '' }
    if ((Test-Path $marca) -and (Get-Content $marca -Raw -EA SilentlyContinue).Trim() -eq "$dll|$ver") { $Sync.LhmTestado = $true; return }
    if ((Test-Path $ruim) -and (Get-Content $ruim -Raw -EA SilentlyContinue).Trim() -eq "$dll|$ver") { Log 'Leitor de temperatura desligado: ele travou da última vez (veja Configurações para tentar de novo).'; return }
    $cmd = "Add-Type -Path '$($dll -replace "'", "''")'; `$c = New-Object LibreHardwareMonitor.Hardware.Computer; `$c.IsCpuEnabled = `$true; `$c.IsGpuEnabled = `$true; `$c.Open(); foreach (`$h in `$c.Hardware) { `$h.Update() }; `$c.Close(); exit 7"
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -EncodedCommand $enc" -WindowStyle Hidden -PassThru
    if ($p.WaitForExit(15000) -and $p.ExitCode -eq 7) { Set-Content $marca "$dll|$ver" -Encoding UTF8; $Sync.LhmTestado = $true; Log 'Leitor de temperatura testado: funcionando.' }
    else { try { $p.Kill() } catch {}; Set-Content $ruim "$dll|$ver" -Encoding UTF8; Log 'O leitor de temperatura travou no teste e foi desligado. O resto do ROdin funciona normalmente sem ele.' }
}
if ($Sync.LhmDll) { Start-Task 'Testar leitor de temperatura' $jobLhmTeste @{ Dll = $Sync.LhmDll; Dir = $DataDir } }
$script:TarefasFixas += 'Vigia do ROdin'
Start-Task 'Vigia do ROdin' {
    $arq = Join-Path $Arg 'diagnostico.txt'; $avisado = @{}
    function D([string]$m) { try { Add-Content -Path $arq -Value "[$(Get-Date -Format 'dd/MM HH:mm:ss')] $m" -Encoding UTF8 } catch {} }
    D '--- ROdin aberto ---'
    while ($Sync.Run) {
        Start-Sleep -Seconds 3
        try {
            $ti = $Sync.TickIni; if ($ti -and ((Get-Date) - $ti).TotalSeconds -gt 5) { $k = "tela|$($Sync.TickEtapa)|$ti"; if (-not $avisado[$k]) { $avisado[$k] = 1; D "A tela está parada há mais de 5 s na etapa: $($Sync.TickEtapa)"; Log "Aviso: a tela travou na etapa '$($Sync.TickEtapa)' (registrado em diagnostico.txt)." } }
            foreach ($id in @($Sync.Criadas.Keys)) { $c = $Sync.Criadas[$id]; if ($c -and -not $Sync.Comecou[$id] -and ((Get-Date) - $c.Ini).TotalSeconds -gt 10 -and -not $avisado[$id]) { $avisado[$id] = 1; D "A tarefa '$($c.Nome)' foi criada mas não começou em 10 s" } }
            $sv = $Sync.SamplerVivo; if ($sv -and ((Get-Date) - $sv).TotalSeconds -gt 20 -and -not $avisado["mon|$sv"]) { $avisado["mon|$sv"] = 1; D 'O monitoramento parou de responder há mais de 20 s'; Log 'Aviso: o monitoramento parou de responder (registrado em diagnostico.txt).' }
        } catch {}
    }
} $DataDir
$timer.Start()
$win.Dispatcher.Add_UnhandledException({ param($s, $e) $e.Handled = $true; try { Log ('Erro: ' + $e.Exception.Message) } catch {} })
Log 'ROdin iniciado. Dica: crie um ponto de restauração (Reparo e segurança) antes de mudanças grandes.'
$win.Add_Closing({
    param($s, $e)
    if (-not $script:SairDeVez -and $script:Cfg.Bandeja) {
        $e.Cancel = $true; $win.Hide()
        if (-not $script:Cfg.AvisouBandeja) { $script:Cfg.AvisouBandeja = $true; Save-Cfg; Notify 'O ROdin continua rodando aqui' 'Ele fica perto do relógio, de olho na temperatura, na luz e nas atualizações. Para fechar de vez: botão direito no ícone > Sair do ROdin.' -SoBalao }
        return
    }
    try { [OdinNative.Speed]::Stop() } catch {}
    if ($script:Portatil) { Get-ChildItem -LiteralPath $env:TEMP -Filter 'odin-*' -EA SilentlyContinue | Remove-Item -Recurse -Force -EA SilentlyContinue }
    if ($script:Partida) { Stop-Partida }; if ($null -ne $script:Rec) { Stop-Rec }; if ($script:Mp.Fase -eq 'medindo') { Stop-PmSessao $script:Mp.Pm $script:Mp.PmExe 'OdinMapa' }; if ($script:Ov) { $script:Ov.Close() }
    $Sync.Run = $false; $timer.Stop()
    try { Stop-TorMotor } catch {}
    try { Save-Energia } catch {}
    try { Add-ErrosMudos @(Get-ErrosMudos $Error.ToArray() ''); Save-ErrosMudos } catch {}
    if ($Sync.Adb) { try { & $Sync.Adb kill-server 2>&1 | Out-Null } catch {} }
    try { $script:Tray.Visible = $false; $script:Tray.Dispose() } catch {}
})
$app = New-Object System.Windows.Application
$app.ShutdownMode = 'OnExplicitShutdown'
$win.Add_Closed({ Exit-RodinUnico; $app.Shutdown() })
try {
    # voltando de uma troca de tema: mesma posição e tamanho da janela
    try {
        $fj = Join-Path $env:TEMP 'rodin-janela.txt'
        if ((Test-Path $fj) -and ((Get-Date) - (Get-Item $fj).LastWriteTime).TotalMinutes -lt 2) {
            $p = ("$(Get-Content $fj -Raw)").Trim() -split ';'
            if ($p.Count -ge 5 -and [int]$p[2] -ge 600 -and [int]$p[3] -ge 400) {
                $win.WindowStartupLocation = 'Manual'; $win.Left = [int]$p[0]; $win.Top = [int]$p[1]; $win.Width = [int]$p[2]; $win.Height = [int]$p[3]
                if ($p[4] -eq 'Maximized') { $win.WindowState = 'Maximized' }
            }
        }
        Remove-Item $fj -Force -EA SilentlyContinue
    } catch {}
    if (-not $Bandeja) {
        Add-MarcoAbertura 'Conversor, gravador, periféricos e histórico'
        # espera a primeira leitura (processador, memória e placa) por no máximo 1 s; a temperatura do processador entra logo depois, com a janela aberta
        Set-Splash 'Lendo os sensores do PC...' 88
        $lim = (Get-Date).AddSeconds(1); while (-not $Sync.PrimeiraLeitura -and (Get-Date) -lt $lim) { Start-Sleep -Milliseconds 50 }
        Add-MarcoAbertura 'Esperar a 1ª leitura dos sensores'
        if ($Sync.PrimeiraLeitura) { [void]$script:TemposAbertura.Add(('    (a leitura chegou aos {0:N1} s)' -f ($Sync.PrimeiraLeitura - $script:MarcoIni).TotalSeconds)) }
        try { Update-Painel } catch {}; try { Update-Extras } catch {}; Add-MarcoAbertura 'Preencher o Painel'
    }
    Set-Splash 'Pronto' 100
    if (-not $Bandeja) { $win.Show(); Close-Splash; try { $win.Activate() | Out-Null } catch {} } else { Close-Splash }
    if (-not $Bandeja -and -not $Sync.PrimeiraLeitura) {   # a leitura ainda não chegou: preenche o Painel assim que ela vier
        $script:TmLeitura = New-Object Windows.Threading.DispatcherTimer; $script:TmLeitura.Interval = [TimeSpan]::FromMilliseconds(100)
        $script:TmLeitura.Add_Tick({ if ($Sync.PrimeiraLeitura) { $script:TmLeitura.Stop(); try { Update-Painel } catch {}; try { Update-Extras } catch {} } }); $script:TmLeitura.Start()
    }
    # programas do Conversor e do gravador (FFmpeg etc.): procurados com a janela já aberta
    $script:JanelaPronta = $true; Start-MontarResto
    $script:TmMotores = New-Object Windows.Threading.DispatcherTimer([Windows.Threading.DispatcherPriority]::ApplicationIdle); $script:TmMotores.Interval = [TimeSpan]::FromSeconds(5)
    $script:TmMotores.Add_Tick({ $script:TmMotores.Stop(); try { Invoke-Montar 'pConversor'; Invoke-Montar 'pGravar'; if (-not $script:CvT.ffmpeg) { Check-CvMotores }; Update-DlTurbo; Check-GrMotor } catch {} }); $script:TmMotores.Start()
    Add-MarcoAbertura $(if ($Bandeja) { 'Pronto (na bandeja)' } else { 'Mostrar a janela' }); Save-TemposAbertura $DataDir
    [void]$app.Run()
} catch { Exit-RodinUnico; Close-Splash; $m = $_.Exception.Message; Save-Abertura ($script:AbN + 1) $m; if ($_.Exception.InnerException) { $m += "`n" + $_.Exception.InnerException.Message }; [System.Windows.MessageBox]::Show("Erro: $m`n`nLog: $LogFile", 'ROdin') | Out-Null }
# fim: Odin

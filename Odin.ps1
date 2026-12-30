<#
    ROdin - central gratuita do seu PC, do celular Android e da TV
    Monitoramento, limpeza, otimização para jogos, programas, rede, Android e Android TV.
    Inspirado no HUB Pro (Mestres da Informática).
    Requisitos: Windows 10 (1809+) ou 11, 64 bits. Abra pelo ROdin.exe (ou pelo "Iniciar ROdin.bat").
    Licença: MIT.
#>

param([switch]$Monitor, [switch]$Manutencao, [switch]$Bandeja, [switch]$Visivel, [string]$Abrir, [switch]$Seguro)

$OdinVersion = '1.2.54'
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
    Save-Abertura ($script:AbN + 1)
}
# ---------------------------------------------------------------- Partes do programa (arquivos em modulos): faltando ou cortada, não abre pela metade; o ROdin.exe mostra o modo seguro
$script:Partes = @(
    'Janela', 'Painel', 'MeuPC', 'Limpeza', 'Otimizar', 'JogosPerfis', 'Inicializacao', 'Programas', 'RedeDrivers', 'Celular', 'JanelasTema',
    'AppsCelularTv', 'Sessoes', 'ModoPartida', 'Arquivos', 'Atalho', 'ContaLuz', 'LinhaTempo', 'Aparelhos', 'Avisos', 'Layout', 'Monitor', 'Kits',
    'Velocidade', 'Tarefas', 'ControleTv', 'Configuracoes')
foreach ($pt in $script:Partes) {
    $ptOk = $false; try { $ptOk = [IO.File]::ReadAllText((Join-Path $OdinDir "modulos\$pt.ps1")).TrimEnd().EndsWith("# fim: $pt", [StringComparison]::Ordinal) } catch {}
    if (-not $ptOk) { if (-not $Monitor -and -not $Manutencao) { Save-Abertura ($script:AbN + 1) "O arquivo modulos\$pt.ps1 está faltando ou danificado." }; exit 1 }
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
    $spJa = $false; try { $spMx = $null; $spJa = [Threading.Mutex]::TryOpenExisting('Local\ROdinPrincipal', [ref]$spMx) } catch [UnauthorizedAccessException] { $spJa = $true } catch {}
    $spCfg = $null; $spCfgArq = if ($script:Portatil) { Join-Path $script:PendRaiz 'dados\config.json' } else { Join-Path $env:ProgramData 'Odin\config.json' }
    try { if (Test-Path -LiteralPath $spCfgArq) { $spCfg = Get-Content -LiteralPath $spCfgArq -Raw -Encoding UTF8 | ConvertFrom-Json } } catch {}
    if (-not ($Bandeja -or $Monitor -or $Manutencao -or $spJa) -and -not ($spCfg -and $spCfg.SemAbertura)) {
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
$Sync = [hashtable]::Synchronized(@{ Run = $true; Stats = $null; Adb = $null; Serial = $null; Prog = [hashtable]::Synchronized(@{}); Comecou = [hashtable]::Synchronized(@{}); CelDesl = [hashtable]::Synchronized(@{}); Criadas = [hashtable]::Synchronized(@{}); TickEtapa = ''; TickIni = $null })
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
        if ($nomeArq -like '*.zip') {
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            $x = Join-Path $tmp 'x'; [IO.Compression.ZipFile]::ExtractToDirectory($pac, $x)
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
        'pAndroid'       { try { Set-MobImagens } catch {}; if (-not $wpMobAbas.Children.Count) { New-SubAbas $wpMobAbas @(@('Visão geral', @($gdMobGeral, $bdMobAvisos, $spAnMob)), @('Backup', $gdMobBackup), @('Arquivos', $bdMobArquivos), @('Apps', $bdMobApps), @('Relógio', $spRelogio)) 'Mobile' }; try { Start-CelAuto } catch {} }
        'pTv'            { try { Set-TvImagens } catch {}; if (-not $wpTvAbas.Children.Count) { New-SubAbas $wpTvAbas @(@('Controle', $gdTvBase), @('Diagnóstico e limpeza', @($spAnTv, $gdTvDiag)), @('Apps', @($bdTvInstalar, $bdTvBloat))) 'Tv' } }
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
# ================================================================= BACKUP: COPIAR UNIDADE (robocopy)
$CopHistFile = Join-Path $DataDir 'copias.json'
$jobCopia = {
    $a = $Arg; $Sync.CopCancel = $false
    # >>> cop-erro
    # linha de erro do robocopy, em qualquer idioma: "2026/12/30 10:00:00 ERRO 32 (0x00000020) Copiando arquivo C:\x". O nome do arquivo não conta
    function Test-CopErro([string]$l) { $script:CopM = [regex]::Match($l, '^\s*\d{4}/\d\d/\d\d \d\d:\d\d:\d\d \S+ \d+ \(0x[0-9A-Fa-f]{8}\)\s*(.*)$'); $script:CopM.Success }
    # >>> cop-erro-fim
    $oem = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
    function Q([string]$p) { if ($p -match '^[A-Za-z]:\\?$') { return '"' + $p.Substring(0, 2) + '\."' }; '"' + $p.TrimEnd('\') + '"' }
    function RC([string]$extra, [scriptblock]$porLinha) {
        $psi = New-Object Diagnostics.ProcessStartInfo 'robocopy.exe'
        $modo = if ($a.Mir) { '/MIR' } else { '/E' }
        $psi.Arguments = "$(Q $a.Orig) $(Q $a.Dest) $modo /R:1 /W:1 /XJ /NP /NJH /NJS /NDL /NC /BYTES /FP /XD `"`$RECYCLE.BIN`" `"System Volume Information`" $extra"
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true; $psi.StandardOutputEncoding = $oem
        $pr = [Diagnostics.Process]::Start($psi)
        while (-not $pr.StandardOutput.EndOfStream) {
            if ($Sync.CopCancel) { try { $pr.Kill() } catch {}; break }
            & $porLinha $pr.StandardOutput.ReadLine()
        }
        $pr.WaitForExit(); $pr.ExitCode
    }
    $destRaiz = ($a.Dest.TrimEnd('\') + '\').ToLower()
    # Contadores num objeto compartilhado (os blocos de leitura de linha alteram os valores)
    $E = @{ ErrArq = @{}; Cnt = 0; Bytes = 0.0; Del = 0; Feitos = 0; Bf = 0.0; Atual = $null; Erros = 0; Ult = [datetime]::MinValue; T0 = $null }
    [void](RC '/L' { param($ln) if ($ln -match '^\s*(\d+)\s+(.+?)\s*$') { if ($matches[2].ToLower().StartsWith($destRaiz)) { $E.Del++ } else { $E.Cnt++; $E.Bytes += [double]$matches[1] } } })
    if ($a.Sim -or $Sync.CopCancel) { Send 'CopFim' @{ Sim = [bool]$a.Sim; Cancelado = [bool]$Sync.CopCancel; Cnt = $E.Cnt; Bytes = $E.Bytes; Del = $E.Del; Feitos = 0; Bf = 0; Seg = 0; Erros = 0; Codigo = 0 }; return }
    # sozinho (ao conectar a unidade) nunca apaga: o que sumiu da origem continua no backup, e o aviso do fim conta quantos são
    $mant = 0; if ($a.Auto) { $a.Mir = $false; $mant = $E.Del; $E.Del = 0 }
    $E.T0 = Get-Date
    Send 'CopProg' @{ Pct = 0; Feitos = 0; Total = $E.Cnt; Bf = 0; Bt = $E.Bytes; Vel = 0; Eta = $null; Agora = '' }
    $cod = RC '' {
        param($ln)
        if (Test-CopErro $ln) { $E.ErrArq[$script:CopM.Groups[1].Value] = 1; $E.Erros = $E.ErrArq.Count; return }
        if ($ln -match '^\s*(\d+)\s+(.+?)\s*$') {
            if ($matches[2].ToLower().StartsWith($destRaiz)) { return }
            if ($E.Atual) { $E.Feitos++; $E.Bf += $E.Atual[0] }
            $E.Atual = @([double]$matches[1], $matches[2])
            if (((Get-Date) - $E.Ult).TotalMilliseconds -gt 400) {
                $E.Ult = Get-Date
                $seg = [math]::Max(0.5, ((Get-Date) - $E.T0).TotalSeconds); $vel = $E.Bf / $seg
                $pct = if ($E.Bytes -gt 0) { 100 * $E.Bf / $E.Bytes } elseif ($E.Cnt) { 100 * $E.Feitos / $E.Cnt } else { 0 }
                $eta = if ($vel -gt 0) { ($E.Bytes - $E.Bf) / $vel } else { $null }
                Send 'CopProg' @{ Pct = $pct; Feitos = $E.Feitos; Total = $E.Cnt; Bf = $E.Bf; Bt = $E.Bytes; Vel = $vel; Eta = $eta; Agora = $matches[2] }
            }
        }
    }
    if ($E.Atual -and -not $Sync.CopCancel -and $cod -lt 8) { $E.Feitos++; $E.Bf += $E.Atual[0] }
    Send 'CopFim' @{ Sim = $false; Cancelado = [bool]$Sync.CopCancel; Cnt = $E.Cnt; Bytes = $E.Bytes; Del = $E.Del; Feitos = $E.Feitos; Bf = $E.Bf; Seg = ((Get-Date) - $E.T0).TotalSeconds; Erros = $E.Erros; Codigo = $cod; Mantidos = $mant }
}
function Get-DriveInfo([string]$p) {
    if ($p -notmatch '^([A-Za-z]:)\\?$') { return $null }
    $l = $matches[1].ToUpper()
    @($Sync.Stats.Drives) | Where-Object { $_ -and $_.L -eq $l } | Select-Object -First 1
}
function Get-CopDestPadrao([string]$orig) {
    $d = Get-DriveInfo $orig
    $nome = if ($d) { $(if ($d.Nome) { $d.Nome } else { "Unidade $($d.L.TrimEnd(':'))" }) } else { Split-Path $orig.TrimEnd('\') -Leaf }
    $nome = ($nome -replace '[\\/:*?"<>|]', '').Trim(); if (-not $nome) { $nome = 'Backup' }
    $base = if ((Test-Path 'D:\') -and $orig -notlike 'D:*') { 'D:\Backups' } else { Join-Path $env:USERPROFILE 'Backups' }
    Join-Path $base $nome
}
function Update-CopInfo {
    $o = $txtCopOrig.Text.Trim(); $d = Get-DriveInfo $o
    $ext = $d -and ($d.Tipo -eq 2 -or @($Sync.Stats.Usb) -contains $d.L)
    $tCopOrigInfo.Text = if ($d) { "$(if ($d.Nome) { $d.Nome } else { 'Disco local' }), $(Fmt ($d.Total - $d.Livre)) em uso" + $(if ($ext) { ', removível' } else { '' }) } elseif ($o -and -not (Test-Path -LiteralPath $o)) { 'Pasta não encontrada' } else { '' }
    $chkCopAuto.IsEnabled = [bool]$ext
    $chkCopAuto.IsChecked = [bool]($ext -and (@($script:Cfg.AutoBackups) | Where-Object { $_ -and $_.Serial -eq $d.Serial }))
    $dd = $txtCopDest.Text.Trim()
    $tCopDestInfo.Text = ''
    if ($dd -match '^([A-Za-z]:)') { $di = @($Sync.Stats.Drives) | Where-Object { $_ -and $_.L -eq $matches[1].ToUpper() } | Select-Object -First 1; if ($di) { $tCopDestInfo.Text = "$(Fmt $di.Livre) livres" } }
}
function New-SubAbas($wp, [object[]]$abas, [string]$chave) {
    $wp.Children.Clear(); $wp.Tag = @{ Abas = $abas; Chave = $chave }
    foreach ($a in $abas) { $b = New-Object Windows.Controls.Button; $b.Content = $a[0]; $b.Tag = @{ Wp = $wp; N = $a[0] }; $b.Margin = '0,0,8,0'
        $b.Add_Click({ param($s) Set-SubAba $s.Tag.Wp $s.Tag.N }); [void]$wp.Children.Add($b) }
    $ini = $abas[0][0]; if ($chave -and $script:Cfg["Aba$chave"]) { $ini = [string]$script:Cfg["Aba$chave"] }; Set-SubAba $wp $ini
}
function Set-SubAba($wp, [string]$nome) {
    $info = $wp.Tag; if (-not (@($info.Abas | ForEach-Object { $_[0] }) -contains $nome)) { $nome = $info.Abas[0][0] }
    foreach ($a in $info.Abas) { foreach ($el in @($a[1])) { if ($el) { $el.Visibility = 'Collapsed' } } }
    foreach ($a in $info.Abas) { if ($a[0] -eq $nome) { foreach ($el in @($a[1])) { if ($el) { $el.Visibility = 'Visible' } } } }
    foreach ($b in $wp.Children) { if ($b.Tag.N -eq $nome) { $b.ClearValue([Windows.FrameworkElement]::StyleProperty) } else { $b.Style = $win.FindResource('Ghost') } }
    if ($info.Chave) { $script:Cfg["Aba$($info.Chave)"] = $nome }
    # na aba Relógio, os cartões do celular saem da tela
    if ($info.Chave -eq 'Mobile') { foreach ($el in $bdMobHero, $ugMobVisao, $gdMobBase, $bdMobRodape, $spApkMob) { $el.Visibility = $(if ($nome -eq 'Relógio') { 'Collapsed' } else { 'Visible' }) }; $spApkRel.Visibility = $(if ($nome -eq 'Relógio') { 'Visible' } else { 'Collapsed' }) }
}
function Get-CopTarefa { "Odin - Backup semanal" }
# >>> cop-semanal
# "C:" sozinho é a pasta atual da unidade, não a raiz: a raiz vai como "C:\."
function Format-RoboCaminho([string]$p) { if ($p -match '^[A-Za-z]:\\?$') { return '"' + $p.Substring(0, 2) + '\."' }; '"' + $p.TrimEnd('\') + '"' }
function Test-CopDentro([string]$o, [string]$d) { $x = $o.TrimEnd('\').ToLower() + '\'; $y = $d.TrimEnd('\').ToLower() + '\'; $y.StartsWith($x) -or $x.StartsWith($y) }
function Get-CopSemanalArgs([string]$o, [string]$d, [string]$log) { "$(Format-RoboCaminho $o) $(Format-RoboCaminho $d) /E /XO /R:1 /W:1 /XJ /NP /NFL /NDL /XD `"`$RECYCLE.BIN`" `"System Volume Information`" /LOG:`"$log`"" }
# tarefa criada até a 1.2.53 com a raiz errada: devolve a origem e o destino para refazer; $null quando está certa
function Get-CopSemanalVelha([string]$ar) { if ($ar -match '^"([^"]*)" "([^"]*)"') { $o = $matches[1]; $d = $matches[2]; if ($o -match '^[A-Za-z]:$' -or $d -match '^[A-Za-z]:$') { return @{ O = $o; D = $d } } }; $null }
# >>> cop-semanal-fim
function Update-CopAuto {
    $t = Get-ScheduledTask -TaskName (Get-CopTarefa) -EA SilentlyContinue; $chkCopSemanal.IsChecked = [bool]$t
    $log = Join-Path $DataDir 'backup-semanal.log'
    $vl = if ($t) { Get-CopSemanalVelha "$(@($t.Actions)[0].Arguments)" }
    if ($vl) { try {
        if (Test-CopDentro $vl.O $vl.D) { Unregister-ScheduledTask -TaskName (Get-CopTarefa) -Confirm:$false -EA Stop; $chkCopSemanal.IsChecked = $false; $tCopAuto.Text = 'Backup semanal desligado: o destino ficava dentro da origem. Escolha outro destino e ligue de novo.'; Log $tCopAuto.Text; return }
        Set-ScheduledTask -TaskName (Get-CopTarefa) -Action (New-ScheduledTaskAction -Execute 'robocopy.exe' -Argument (Get-CopSemanalArgs $vl.O $vl.D $log)) -EA Stop | Out-Null; Log "Backup semanal corrigido: agora copia $($vl.O)\ inteiro." } catch { Log "Não consegui corrigir o backup semanal: $($_.Exception.Message)" } }
    if ($t -and (Test-Path $log)) { $l = Get-Content $log -Tail 14 -EA SilentlyContinue | Out-String; $q = (Get-Item $log).LastWriteTime
        $ok = if ($l -match '(?m)^\s*(Arquivos|Files)\s*:\s*(\d+)\s+(\d+)\s+\d+\s+\d+\s+(\d+)') { "$($matches[3]) arquivo(s) copiado(s), $($matches[4]) com erro" } else { 'terminou' }
        $tCopAuto.Text = "Última cópia automática: $($q.ToString('dd/MM HH:mm')) · $ok. Próxima: $(try { ($t | Get-ScheduledTaskInfo).NextRunTime.ToString('dd/MM HH:mm') } catch { '—' })" }
    elseif ($t) { $tCopAuto.Text = "Ligado. Próxima: $(try { ($t | Get-ScheduledTaskInfo).NextRunTime.ToString('dd/MM HH:mm') } catch { '—' }). Só copia o que mudou." }
}
$chkCopSemanal.Add_Click({
    if ($chkCopSemanal.IsChecked) {
        $o = $txtCopOrig.Text.Trim(); $d = $txtCopDest.Text.Trim(); if (-not $o -or -not $d) { Show-Aviso 'Escolha a origem e o destino primeiro.'; $chkCopSemanal.IsChecked = $false; return }
        if (Test-CopDentro $o $d) { Show-Aviso 'O destino não pode ficar dentro da origem (nem o contrário).' 'Backup semanal'; $chkCopSemanal.IsChecked = $false; return }
        $dias = @('Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'); $h = [datetime]::Today; try { $h = [datetime]::ParseExact($tbCopHora.Text.Trim(), 'HH:mm', $null) } catch {}
        try { $log = Join-Path $DataDir 'backup-semanal.log'
            $ac = New-ScheduledTaskAction -Execute 'robocopy.exe' -Argument (Get-CopSemanalArgs $o $d $log)
            $tr = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $dias[$cbCopDia.SelectedIndex] -At $h
            $st = New-ScheduledTaskSettingsSet -StartWhenAvailable -DontStopIfGoingOnBatteries -AllowStartIfOnBatteries
            Register-ScheduledTask -TaskName (Get-CopTarefa) -Action $ac -Trigger $tr -Settings $st -RunLevel Highest -Force | Out-Null
            Log "Backup semanal ligado: $o → $d"; Update-CopAuto } catch { Log "Não foi possível agendar: $($_.Exception.Message)"; $chkCopSemanal.IsChecked = $false } }
    else { Unregister-ScheduledTask -TaskName (Get-CopTarefa) -Confirm:$false -EA SilentlyContinue; $tCopAuto.Text = 'Backup semanal desligado.'; Log 'Backup semanal desligado.' }
})
function Set-CopOrigem([string]$p) {
    $txtCopOrig.Text = $p
    $txtCopDest.Text = Get-CopDestPadrao $p
    Update-CopInfo
}
function Pick-Pasta([string]$desc) { $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = $desc; if ($d.ShowDialog() -eq 'OK') { return $d.SelectedPath }; $null }
$btnCopOrig.Add_Click({ $p = Pick-Pasta 'Escolha o que copiar (uma unidade ou pasta)'; if ($p) { Set-CopOrigem $p } })
$btnCopDest.Add_Click({ $p = Pick-Pasta 'Escolha para onde copiar'; if ($p) { $o = $txtCopOrig.Text.Trim(); $d = Get-DriveInfo $o; $leaf = if ($d) { Split-Path (Get-CopDestPadrao $o) -Leaf } else { Split-Path $o.TrimEnd('\') -Leaf }; $txtCopDest.Text = if ($leaf) { Join-Path $p $leaf } else { $p }; Update-CopInfo } })
$txtCopOrig.Add_LostFocus({ Update-CopInfo })
$chkCopAuto.Add_Click({
    $d = Get-DriveInfo $txtCopOrig.Text.Trim(); if (-not $d -or -not $d.Serial) { $chkCopAuto.IsChecked = $false; return }
    $lista = @(@($script:Cfg.AutoBackups) | Where-Object { $_ -and $_.Serial -ne $d.Serial })
    if ($chkCopAuto.IsChecked) {
        if (-not $txtCopDest.Text.Trim()) { Log 'Escolha o destino antes de ligar o backup automático.'; $chkCopAuto.IsChecked = $false; return }
        $lista += [pscustomobject]@{ Serial = $d.Serial; Nome = $d.Nome; Dest = $txtCopDest.Text.Trim(); Mir = [bool]$rbCopMir.IsChecked }
        Log "Backup automático ligado: sempre que $(if ($d.Nome) { $d.Nome } else { $d.L }) for conectado, o ROdin copia para $($txtCopDest.Text.Trim())."
    } else { Log 'Backup automático desligado para esta unidade.' }
    $script:Cfg.AutoBackups = $lista; Save-Cfg
})
function Start-Copia([bool]$sim, [string]$orig, [string]$dest, [bool]$mir, [bool]$auto = $false) {
    if ($script:CopRodando) { Log 'Já tem uma cópia em andamento.'; return }
    if (-not $orig -or -not (Test-Path -LiteralPath $orig)) { Log 'Escolha uma origem que exista.'; return }
    if (-not $dest) { Log 'Escolha o destino.'; return }
    $o = $orig.TrimEnd('\').ToLower() + '\'; $de = $dest.TrimEnd('\').ToLower() + '\'
    if ($de.StartsWith($o) -or $o.StartsWith($de)) { Log 'O destino não pode ficar dentro da origem (nem o contrário).'; return }
    if ($mir -and -not $sim -and -not $auto) {
        if (-not (Confirm "Modo Espelhar: arquivos que estão em`n$dest`ne não estão em`n$orig`nserão APAGADOS do destino.`n`nSe não tem certeza, cancele e use Simular antes. Continuar?")) { return }
    }
    if (-not $sim -and -not (Test-Path -LiteralPath $dest)) { try { New-Item -ItemType Directory -Path $dest -Force | Out-Null } catch { Log "Não foi possível criar o destino: $($_.Exception.Message)"; return } }
    $script:CopRodando = @{ Orig = $orig; Dest = $dest; Inicio = (Get-Date); Sim = $sim; Mir = ($mir -and -not $auto); Auto = $auto }
    $bdCopProg.Visibility = 'Visible'; $btnCopCancelar.Visibility = 'Visible'
    $tCopTitulo.Text = $(if ($sim) { 'Simulando: ' } else { 'Analisando: ' }) + "$orig  →  $dest"
    $tCopPct.Text = '...'; $tCopInfo.Text = 'Comparando origem e destino...'; $pbCop.Value = 0; $tCopVel.Text = ''; $tCopEta.Text = ''; $tCopAgora.Text = ''
    Start-Task $(if ($sim) { 'Simular cópia' } else { 'Copiar unidade' }) $jobCopia @{ Orig = $orig; Dest = $dest; Mir = $mir; Sim = $sim; Auto = $auto }
}
$btnCopSim.Add_Click({ Start-Copia $true $txtCopOrig.Text.Trim() $txtCopDest.Text.Trim() ([bool]$rbCopMir.IsChecked) })
$btnCopIniciar.Add_Click({ Start-Copia $false $txtCopOrig.Text.Trim() $txtCopDest.Text.Trim() ([bool]$rbCopMir.IsChecked) })
$btnCopCancelar.Add_Click({ $Sync.CopCancel = $true; $tCopTitulo.Text = 'Cancelando...' })
$btnCopAbrir.Add_Click({ $d = if ($script:CopRodando) { $script:CopRodando.Dest } else { $txtCopDest.Text.Trim() }; if ($d -and (Test-Path -LiteralPath $d)) { Start-Process explorer.exe "`"$d`"" } })
function Load-CopHist {
    $h = @(); if (Test-Path $CopHistFile) { try { $h = @(Get-Content $CopHistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) } catch {} }
    [array]::Reverse($h); $lvCopHist.ItemsSource = $h
}
$Handlers['CopProg'] = { param($v)
    $c = $script:CopRodando; if (-not $c) { return }
    $tCopTitulo.Text = "Copiando: $($c.Orig)  →  $($c.Dest)" + $(if ($c.Mir) { '  (espelhar)' } else { '' })
    $tCopPct.Text = '{0:N0}%' -f $v.Pct; $pbCop.Value = $v.Pct
    $tCopInfo.Text = "$($v.Feitos) de $($v.Total) arquivos novos ou alterados, $(Fmt $v.Bf) de $(Fmt $v.Bt)"
    $tCopVel.Text = if ($v.Vel -gt 0) { "$(Fmt $v.Vel)/s" } else { '' }
    $tCopEta.Text = if ($null -ne $v.Eta) { "cerca de $(Format-Tempo $v.Eta) restantes" } else { '' }
    $tCopAgora.Text = if ($v.Agora) { "Agora: $($v.Agora)" } else { '' }
}
$Handlers['CopFim'] = { param($v)
    $c = $script:CopRodando; $script:CopRodando = $null; $btnCopCancelar.Visibility = 'Collapsed'
    if ($v.Sim) {
        $tCopTitulo.Text = 'Simulação concluída (nada foi alterado)'; $tCopPct.Text = ''; $pbCop.Value = 0
        $tCopInfo.Text = "Seriam copiados $($v.Cnt) arquivo(s), $(Fmt $v.Bytes)." + $(if ($c -and $c.Mir) { " Seriam APAGADOS $($v.Del) arquivo(s) que estão só no destino." } else { '' })
        $tCopVel.Text = ''; $tCopEta.Text = ''; $tCopAgora.Text = ''
        return
    }
    $res = if ($v.Cancelado) { 'Cancelado' } elseif ($v.Codigo -ge 8 -or $v.Erros) { "$([math]::Max(1, $v.Erros)) erro(s)" } else { 'OK' }
    $tCopTitulo.Text = if ($v.Cancelado) { 'Cópia cancelada' } elseif ($res -eq 'OK') { 'Backup concluído' } else { 'Backup concluído com erros' }
    $tCopPct.Text = if ($v.Cancelado) { '{0:N0}%' -f $pbCop.Value } else { '100%' }; if (-not $v.Cancelado) { $pbCop.Value = 100 }
    $tCopInfo.Text = if ($v.Cnt -eq 0 -and -not $v.Cancelado) { 'Tudo já estava em dia: nada novo para copiar.' } else { "$($v.Feitos) arquivo(s), $(Fmt $v.Bf) em $(Format-Tempo $v.Seg)" + $(if ($v.Cancelado) { '. Na próxima vez, o ROdin continua de onde parou.' } else { '' }) }
    if ($res -ne 'OK' -and -not $v.Cancelado) { $tCopInfo.Text += '. Alguns arquivos não foram copiados (geralmente estavam abertos). Tente de novo com eles fechados.' }
    if ($v.Mantidos -and -not $v.Cancelado) { $tCopInfo.Text += " $($v.Mantidos) arquivo(s) que não estão mais na origem continuam no backup. Para apagar, use Espelhar na página Backup." }
    $tCopVel.Text = ''; $tCopEta.Text = ''; $tCopAgora.Text = ''
    if ($c) {
        try {
            $h = @(); if (Test-Path $CopHistFile) { $h = @(Get-Content $CopHistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }) }
            $h += [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM HH:mm'); Rota = "$($c.Orig)  →  $($c.Dest)" + $(if ($c.Auto) { '  (automático)' } else { '' }); Copiados = "$($v.Feitos) arq., $(Fmt $v.Bf)"; Duracao = (Format-Tempo $v.Seg); Resultado = $res }
            ConvertTo-Json -InputObject @($h | Select-Object -Last 50) | Set-Content $CopHistFile -Encoding UTF8
        } catch {}
        Load-CopHist
        if ($c.Auto -or -not $win.IsActive) { Notify $tCopTitulo.Text $tCopInfo.Text }
    }
}
$btnUsbBackup.Add_Click({ if ($script:UsbAtual) { Go-Page 'pBackup'; Set-CopOrigem "$($script:UsbAtual)\" } })
$btnDiscoBackup.Add_Click({ $i = $lvDiscos.SelectedItem; if (-not $i) { Log 'Selecione uma unidade na lista.'; return }; Go-Page 'pBackup'; Set-CopOrigem "$($i.Letra):\" })
$btnUsbAbrir.Add_Click({ if ($script:UsbAtual) { Start-Process explorer.exe "$($script:UsbAtual)\" } })
$btnUsbEjetar.Add_Click({ if ($script:UsbAtual) { Eject-Drive $script:UsbAtual } })
$btnUsbFechar.Add_Click({ $bdUsb.Visibility = 'Collapsed' })

# Abre uma página do ROdin pelo nome (usado pelos atalhos do Painel)
function Go-Page([string]$tag) {
    if ($tag -eq 'pOtimizar|sis') { Go-Page 'pOtimizar'; Set-OtzTab 'Sistema'; return }
    if ($tag -eq 'pOtimizar|load') { Go-Page 'pOtimizar'; Set-OtzTab 'Loadouts'; return }
    foreach ($it in $Nav.Items) { if ($it.Tag -eq $tag) { $Nav.SelectedItem = $it; try { $it.BringIntoView() } catch {}; return } }
    foreach ($it in $Nav.Items) { if ("$($it.Tag)" -like "$tag|*") { $Nav.SelectedItem = $it; try { $it.BringIntoView() } catch {}; return } }
}
$btnNetSpeed.Add_Click({ Go-Page 'pRede' })
$btnDrivesDet.Add_Click({ Go-Page 'pDiscos' })

# ---------------------------------------------------------------- Painel: "Precisa de atenção" e atalhos
function Get-UltimoBoot {
    if ($null -ne $script:UltBootMed) { return $script:UltBootMed }
    $script:UltBootMed = [datetime]::MinValue
    try { $e = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -EA Stop; if ($e) { $script:UltBootMed = $e.TimeCreated } } catch {}
    $script:UltBootMed
}
function Update-Atencao($s) {
    $av = New-Object System.Collections.ArrayList
    if ($script:RamVel -and $script:RamVel[0] -and $script:RamVel[1] -and $script:RamVel[0] -lt $script:RamVel[1] - 50) {
        [void]$av.Add(@{ T = "A RAM está a $($script:RamVel[0]) MT/s, mas aceita $($script:RamVel[1]). Ligue o perfil EXPO/XMP na BIOS: mais FPS de graça."; S = 'Memória RAM abaixo da velocidade'; B = 'Como fazer'; A = { Show-Aviso "1. Reinicie o PC e aperte Delete (ou F2) para entrar na BIOS.`n2. Procure EXPO, A-XMP, D.O.C.P ou XMP (na MSI fica na tela inicial, botão A-XMP/EXPO).`n3. Escolha o Perfil 1, salve com F10 e confirme.`n`nSe o PC não ligar depois, ele volta sozinho ao padrão depois de 3 tentativas." 'Ligar o EXPO/XMP' } })
    }
    $ub = Get-UltimoBoot
    if ($ub -eq [datetime]::MinValue -or ((Get-Date) - $ub).TotalDays -gt 14) {
        [void]$av.Add(@{ T = $(if ($ub -eq [datetime]::MinValue) { 'O Windows não está medindo o tempo de boot.' } else { "Tempo de boot sem medição desde $($ub.ToString('dd/MM'))." }); S = 'Tempo de boot sem medição'; B = 'Ver'; A = { Go-Page 'pInicializacao' } })
    }
    try { $c = [IO.DriveInfo]'C'; if ($c.AvailableFreeSpace / $c.TotalSize -lt 0.10) { [void]$av.Add(@{ T = "O disco C: está quase cheio ($(Fmt $c.AvailableFreeSpace) livres)."; S = 'Disco C: quase cheio'; B = 'Limpar'; A = { Go-Page 'pLimpeza' } }) } } catch {}
    if ($s -and $s.Uptime -and $s.Uptime.TotalDays -gt 7) { [void]$av.Add(@{ T = "O PC está ligado há $([int]$s.Uptime.TotalDays) dias. Reiniciar deixa tudo mais leve."; S = "PC ligado há $([int]$s.Uptime.TotalDays) dias"; B = $null; A = $null }) }
    if ($script:Mon -and $script:Mon.Max -gt $script:Mon.Hz + 1) { [void]$av.Add(@{ T = "O monitor está a $($script:Mon.Hz) Hz, mas aceita $($script:Mon.Max) Hz."; S = 'Monitor abaixo da taxa máxima'; B = 'Corrigir'; A = { Go-Page 'pPerifericos' } }) }
    # por último: o botão de instalar o leitor fica logo abaixo deste aviso
    if ($s -and $null -eq $s.CpuTemp -and -not $Sync.LhmAtivo -and (-not $Sync.LhmDll -or $script:tick -gt 40)) { [void]$av.Add(@{ T = 'A temperatura do processador não aparece: falta o leitor de sensores.'; S = 'Leitor de temperatura desligado'; B = $null; A = $null }) }
    $script:AvisosPendentes = $av.Count
    $script:FaixaAv = @($av); Update-Faixa
    $spAtencao.Children.Clear()
    if (-not $av.Count) { $ok = New-Object Windows.Controls.TextBlock; $ok.Text = '✓  Nada pendente.'; $ok.Foreground = Brush '#86EFAC'; [void]$spAtencao.Children.Add($ok); return }
    foreach ($a in $av) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,6'
        if ($a.B) { $b = New-Object Windows.Controls.Button; $b.Content = $a.B; $b.Style = $win.FindResource('Ghost'); $b.MinHeight = 28; $b.Padding = '10,2'; $b.Margin = '10,0,0,0'; $b.Tag = $a.A; $b.Add_Click({ param($x) & $x.Tag }); [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [void]$dp.Children.Add($b) }
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = "⚠  $($a.T)"; $tx.TextWrapping = 'Wrap'; $tx.VerticalAlignment = 'Center'; $tx.FontSize = 13; [void]$dp.Children.Add($tx)
        [void]$spAtencao.Children.Add($dp)
    }
}
function Set-FaixaDet([bool]$Abre) { $gFaixaDet.Visibility = if ($Abre) { 'Visible' } else { 'Collapsed' }; Update-Faixa }
function Update-Faixa {
    $av = @($script:FaixaAv | Where-Object { $_ }); $n = $av.Count; $ab = $gFaixaDet.Visibility -eq 'Visible'
    $tFaixa.Text = if ($n -gt 1) { "$n coisas precisam de você" } elseif ($n) { '1 coisa precisa de você' } elseif ("$($tScore.Text)" -match '^\d+$' -and [int]$tScore.Text -lt 80) { 'Dá para melhorar a saúde do PC' } else { 'Tudo em dia com o seu PC' }
    $tFaixaSub.Text = if ($n) { (@($av | Select-Object -First 3 | ForEach-Object { $_.S }) -join '  ·  ') + $(if ($n -gt 3) { "  ·  e mais $($n - 3)" } else { '' }) } elseif ($tScore.Text -match '^\d+$') { "Saúde do PC: $($tScore.Text) de 100. $($tHist.Text)" } else { 'Clique em Analisar saúde para conferir disco, drivers, segurança e memória.' }
    $btnFaixaVer.Content = if ($ab) { 'Fechar' } elseif ($n -gt 1) { "Ver as $n" } else { 'Ver detalhes' }
    if ($n) { $bdFaixa.BorderBrush = Brush '#5A4A1F' } else { $bdFaixa.ClearValue([Windows.Controls.Border]::BorderBrushProperty) }
}
$btnFaixaVer.Add_Click({ Set-FaixaDet ($gFaixaDet.Visibility -ne 'Visible') })
function Build-Atalhos {
    $ugAtalhos.Children.Clear()
    foreach ($x in @(
        @('E768', 'Modo Partida', { if ($script:Partida) { Stop-Partida } else { if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }; Start-Partida } }),
        @('E890', 'Overlay de FPS', { Switch-Overlay }),
        @('E707', 'Teste de mapas', { Go-Page 'pDesempenho'; Set-DsAba 'mapas' }),
        @('E74D', 'Limpeza rápida', { Start-LimpezaRapida }),
        @('E9F5', 'Liberar memória', { try { [void][OdinNative.Mem]::PurgeStandby(); Log 'Memória em espera liberada.' } catch {} }),
        @('E7A7', 'Central Desfazer', { Show-CentralDesfazer }))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,8,8'; $b.Padding = '10,8'; $b.HorizontalContentAlignment = 'Left'; $b.Tag = $x[2]
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
        $g = New-Object Windows.Controls.TextBlock; $g.Text = [string][char][Convert]::ToInt32($x[0], 16); $g.FontFamily = $win.FindResource('Icons'); $g.FontSize = 16; $g.Foreground = Brush $AccentHex; $g.VerticalAlignment = 'Center'
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $x[1]; $n.FontSize = 13; $n.VerticalAlignment = 'Center'; $n.Margin = '9,0,0,0'
        [void]$sp.Children.Add($g); [void]$sp.Children.Add($n); $b.Content = $sp
        $b.Add_Click({ param($s) & $s.Tag }); [void]$ugAtalhos.Children.Add($b)
    }
}
Build-Atalhos
# Personalizar o Painel: escolher quais cartões aparecem
function Get-PainelCartoes {
    [ordered]@{ 'Avisos e saúde do PC' = @($bdFaixa); 'Medidores (CPU, GPU, RAM e temperatura)' = @($ugGauges); 'Gráfico de uso' = @($bdUso); 'Atalhos' = @($bdAtalhos); 'Programas usando mais agora' = @($bdTop); 'Unidades' = @($spSecDiscos, $btnDrivesDet); 'Rede' = @($spSecRede, $btnNetSpeed); 'Monitor' = @($spSecMon, $btnMonGuia) }
}
function Apply-PainelOcultos { $oc = @($script:Cfg.PainelOcultos); $cs = Get-PainelCartoes; foreach ($k in $cs.Keys) { foreach ($c in $cs[$k]) { if ($c) { $c.Visibility = if ($oc -contains $k) { 'Collapsed' } else { 'Visible' } } } }; $bdOutros.Visibility = if (@('Unidades', 'Rede', 'Monitor' | Where-Object { $oc -notcontains $_ }).Count) { 'Visible' } else { 'Collapsed' } }
$btnPainelPers.Add_Click({
    $cm = New-Object Windows.Controls.ContextMenu; $oc = @($script:Cfg.PainelOcultos)
    foreach ($k in (Get-PainelCartoes).Keys) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $k; $mi.IsCheckable = $true; $mi.IsChecked = -not ($oc -contains $k); $mi.StaysOpenOnClick = $true; $mi.Tag = $k
        $mi.Add_Click({ param($s) $l = @(@($script:Cfg.PainelOcultos) | Where-Object { $_ -and $_ -ne $s.Tag }); if (-not $s.IsChecked) { $l += $s.Tag }; $script:Cfg.PainelOcultos = @($l); Save-Cfg; Apply-PainelOcultos })
        [void]$cm.Items.Add($mi)
    }
    $cm.PlacementTarget = $btnPainelPers; $cm.IsOpen = $true
})
$win.Add_ContentRendered({ try { Apply-PainelOcultos } catch {} })
# Mostra a última nota de saúde ao abrir e analisa sozinho se a última tiver mais de 7 dias
# Etiqueta da nota (Boa / Regular / Ruim) no cartão Saúde do PC
function Set-NotaEtiqueta([int]$n) {
    $bdNota.Visibility = 'Visible'
    if ($n -ge 80) { $tNota.Text = 'Boa'; $bdNota.Background = Brush '#1F2F25'; $tNota.Foreground = Brush '#86EFAC' }
    elseif ($n -ge 60) { $tNota.Text = 'Regular'; $bdNota.Background = Brush '#3A2F1A'; $tNota.Foreground = Brush '#FCE100' }
    else { $tNota.Text = 'Ruim'; $bdNota.Background = Brush '#3B1E22'; $tNota.Foreground = Brush '#FF99A4' }
}
function Show-UltimaNota {
    try {
        if (-not (Test-Path $HistFile)) { return $null }
        $h = @(Get-Content $HistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }); if (-not $h.Count) { return $null }
        $u = $h[-1]; $n = [int]$u.Nota
        $tScore.Text = "$n"; $cs = if ($n -ge 80) { '#3DDC84' } elseif ($n -ge 60) { '#F5B83D' } else { '#FF5C5C' }
        $pScoreArc.Stroke = Brush $cs; $pScoreArc.Data = Arc-Geo ($n / 100); Set-NotaEtiqueta $n
        $tScoreLbl.Text = "Última análise em $("$($u.Data)".Substring(0, 5))."
        return $u
    } catch { return $null }
}
function Show-Hist {
    try {
        if (-not (Test-Path $HistFile)) { return }
        $h = @(Get-Content $HistFile -Raw | ConvertFrom-Json | ForEach-Object { $_ }); if (-not $h.Count) { return }
        $ult = $h[-1]; $dia = { param($x) "$($x.Data)".Substring(0, 5) }
        if ($h.Count -ge 2 -and [int]$h[-2].Nota -ne [int]$ult.Nota) {
            $tHist.Text = '{0} de {1} para {2} em {3}.' -f $(if ([int]$ult.Nota -gt [int]$h[-2].Nota) { 'Subiu' } else { 'Caiu' }), $h[-2].Nota, $ult.Nota, (& $dia $ult)
        } else {
            $desde = $ult; for ($k = $h.Count - 2; $k -ge 0; $k--) { if ([int]$h[$k].Nota -eq [int]$ult.Nota) { $desde = $h[$k] } else { break } }
            $tHist.Text = "Estável desde $(& $dia $desde)."
        }
    } catch {}
}

$jobScore = {
    $S = @{ v = 100 }; $iss = New-Object System.Collections.ArrayList
    # Alvo: página do ROdin (p...) ou endereço do Windows que resolve o problema; vazio = só informativo
    function Pen($p, $t, $alvo = '') { $S.v -= $p; [void]$iss.Add([pscustomobject]@{ Texto = $t; Pen = $p; Alvo = $alvo }) }
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $free = 100 * $d.FreeSpace / $d.Size
    if ($free -lt 10) { Pen 20 ("Disco C: quase cheio ({0:N0}% livre)" -f $free) 'pLimpeza' } elseif ($free -lt 20) { Pen 10 ("Disco C: com pouco espaço ({0:N0}% livre)" -f $free) 'pLimpeza' }
    $tmp = 0; foreach ($p in @($env:TEMP, "$env:SystemRoot\Temp")) { $tmp += [double](Get-TempArquivos $p | Measure-Object Length -Sum).Sum }
    if ($tmp -gt 2GB) { Pen 10 "Temporários ocupando $(Fmt $tmp)" 'pLimpeza' } elseif ($tmp -gt 500MB) { Pen 5 "Temporários ocupando $(Fmt $tmp)" 'pLimpeza' }
    $bad = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 -and $_.ConfigManagerErrorCode -ne 22 })
    if ($bad.Count) { Pen ([math]::Min(20, 5 * $bad.Count)) "$($bad.Count) dispositivo(s) com problema de driver" 'pRede' }
    foreach ($pd in Get-PhysicalDisk) { if ($pd.HealthStatus -ne 'Healthy') { Pen 30 "Disco $($pd.FriendlyName) com saúde: $($pd.HealthStatus) — faça backup!" 'pDiscos' } }
    $os = Get-CimInstance Win32_OperatingSystem
    if (((Get-Date) - $os.LastBootUpTime).TotalDays -gt 7) { Pen 5 'PC ligado há mais de 7 dias sem reiniciar' }
    if ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')) { Pen 5 'Reinicialização pendente de atualização' 'ms-settings:windowsupdate' }
    $av = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -EA SilentlyContinue)
    if (-not $av.Count) { Pen 15 'Nenhum antivírus detectado' 'windowsdefender://threat/' }
    else { try { $mp = Get-MpComputerStatus -EA Stop; if (-not $mp.RealTimeProtectionEnabled -and $av.Count -le 1) { Pen 15 'Proteção em tempo real do Defender desligada' 'windowsdefender://threat/' } } catch {} }
    $mem = @(Get-CimInstance Win32_PhysicalMemory)
    $slow = $mem | Where-Object { $_.ConfiguredClockSpeed -and $_.Speed -and $_.ConfiguredClockSpeed -lt $_.Speed }
    if ($slow) { Pen 5 "RAM rodando abaixo da velocidade nominal ($($mem[0].ConfiguredClockSpeed) de $($mem[0].Speed) MT/s) — ative XMP/EXPO na BIOS" }
    if ($mem.Count -eq 1) { Pen 5 'Só 1 pente de RAM: sem dual channel (perde FPS em jogos)' }
    $plan = (powercfg /getactivescheme) -join ' '
    if ($plan -match '381b4222-f694-41f0-9685-ff5bb260df2e|a1841308-3541-4fab-bc81-f71556f20b4a') { Pen 3 'Plano de energia Equilibrado/Economia' 'pOtimizar|sis' }
    $dvr = (Get-ItemProperty 'HKCU:\System\GameConfigStore' -EA SilentlyContinue).GameDVR_Enabled
    if ($dvr -ne 0) { Pen 3 'Gravação em segundo plano (Game DVR) ligada' 'pOtimizar|sis' }
    # Conta só o que está ativo: itens desligados continuam no registro, marcados em StartupApproved
    $st = 0; $AP = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    foreach ($par in @(@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', "HKCU:\$AP\Run"), @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', "HKLM:\$AP\Run"), @('HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', "HKLM:\$AP\Run32"))) {
        if (-not (Test-Path $par[0])) { continue }
        foreach ($n in (Get-Item $par[0]).GetValueNames()) {
            if (-not $n) { continue }
            $off = $false; try { $v = (Get-ItemProperty -Path $par[1] -Name $n -EA Stop).$n; $off = ($v[0] % 2 -eq 1) } catch {}
            if (-not $off) { $st++ }
        }
    }
    if ($st -gt 10) { Pen 5 "$st programas na inicialização" 'pInicializacao' }
    try {
        $dc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryStaticData -EA Stop | Select-Object -First 1).DesignedCapacity
        $fc = (Get-CimInstance -Namespace root/wmi -ClassName BatteryFullChargedCapacity -EA Stop | Select-Object -First 1).FullChargedCapacity
        if ($dc -and $fc -and (100 * $fc / $dc) -lt 60) { Pen 10 ("Bateria do notebook com {0:N0}% da capacidade original" -f (100 * $fc / $dc)) }
    } catch {}
    $score = [math]::Max(0, $S.v)
    $txt = if ($iss.Count) { ($iss | ForEach-Object { "• $($_.Texto) (-$($_.Pen))" }) -join "`n" } else { '• Tudo certo! Nenhum problema encontrado.' }
    Send 'Score' @{ Score = $score; Issues = $txt; Itens = @($iss) }
}

function Show-Issues($itens) {
    $spIssues.Children.Clear()
    if (-not $itens.Count) {
        $tIssues.Text = ''
        $ok = New-Object Windows.Controls.Border; $ok.CornerRadius = 10; $ok.Padding = '12,9'; $ok.Background = Brush '#1F2F25'
        $okt = New-Object Windows.Controls.TextBlock; $okt.Inlines.Add((New-Object Windows.Documents.Run('●  '))); $okt.Inlines.FirstInline.Foreground = Brush '#3DDC84'; $okt.Inlines.Add((New-Object Windows.Documents.Run('Tudo certo! Nenhum problema encontrado.')))
        $ok.Child = $okt; [void]$spIssues.Children.Add($ok); return
    }
    $tIssues.Text = if (@($itens | Where-Object Alvo).Count) { 'Clique num item para resolver:' } else { '' }
    foreach ($x in $itens) {
        $grave = [int]$x.Pen -ge 15
        $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 10; $bd.Padding = '12,8'; $bd.Margin = '0,0,0,6'
        $bd.Background = if ($grave) { Brush '#3B1E22' } else { Brush '#3A2A1F' }; $bd.Tag = @{ Alvo = $x.Alvo; Fundo = $bd.Background }
        $dp = New-Object Windows.Controls.DockPanel
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 8; $dot.Height = 8; $dot.Margin = '0,0,10,0'; $dot.VerticalAlignment = 'Center'
        $dot.Fill = if ($grave) { Brush '#FF99A4' } else { Brush '#F5B83D' }; [void]$dp.Children.Add($dot)
        $pn = New-Object Windows.Controls.TextBlock; $pn.Foreground = Brush '#B9B9C2'; $pn.FontSize = 12; $pn.VerticalAlignment = 'Center'; $pn.Margin = '8,0,0,0'
        $pn.Text = if ($x.Alvo) { 'Resolver' } else { "−$($x.Pen)" }; if ($x.Alvo) { $pn.Foreground = Brush '#4F8CFF' }
        [Windows.Controls.DockPanel]::SetDock($pn, 'Right'); [void]$dp.Children.Add($pn)
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $x.Texto; $tx.TextWrapping = 'Wrap'; $tx.FontSize = 12; $tx.VerticalAlignment = 'Center'; [void]$dp.Children.Add($tx)
        $bd.Child = $dp
        if ($x.Alvo) {
            $bd.Cursor = 'Hand'; $bd.ToolTip = if ("$($x.Alvo)" -like 'p*') { 'Abrir a tela que resolve' } else { 'Abrir no Windows' }
            $bd.Add_MouseEnter({ param($o) $o.Opacity = 0.85 })
            $bd.Add_MouseLeave({ param($o) $o.Opacity = 1 })
            $bd.Add_MouseLeftButtonUp({ param($o) $a = "$($o.Tag.Alvo)"; if ($a -match '^p[A-Z]') { Go-Page $a } else { try { Start-Process $a } catch { Log "Não foi possível abrir: $a" } } })
        }
        [void]$spIssues.Children.Add($bd)
    }
}

$btnAnalisar.Add_Click({ $tScore.Text = '...'; Start-Task 'Análise de saúde do PC' $jobScore })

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
# ================================================================= BACKUP E FORMATAÇÃO
$btnBkPasta.Add_Click({ if (Pick-Folder 'Escolha o pendrive ou a pasta do backup' $txtBk) { Update-BkTam; Test-BackupAntigo $txtBk.Text.Trim() } })
function Update-BkTam {
    $tBkTam.Text = 'Calculando o tamanho do backup...'
    Start-Task 'Tamanho do backup' {
        $t = @{}
        $pes = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), [Environment]::GetFolderPath('MyPictures'), [Environment]::GetFolderPath('MyVideos'), (Join-Path $env:USERPROFILE 'Downloads'))
        $t.Pessoal = [double](($pes | Where-Object { Test-Path $_ } | ForEach-Object { [OdinNative.Files]::DirSize($_) } | Measure-Object -Sum).Sum)
        $t.Saves = [double]((@((Join-Path $env:USERPROFILE 'Saved Games'), (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games')) | Where-Object { Test-Path $_ } | ForEach-Object { [OdinNative.Files]::DirSize($_) } | Measure-Object -Sum).Sum)
        $t.Drivers = 1.5GB
        $t.Livre = $null; try { if ($Arg) { $t.Livre = [double](New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Arg))).AvailableFreeSpace } } catch {}
        Send 'BkTam' $t
    } $txtBk.Text.Trim()
}
$Handlers['BkTam'] = { param($v)
    $tot = 0; $partes = @()
    if ($bkDrivers.IsChecked) { $tot += $v.Drivers; $partes += "drivers ≈ $(Fmt $v.Drivers)" }
    if ($bkPessoal.IsChecked) { $tot += $v.Pessoal; $partes += "arquivos pessoais $(Fmt $v.Pessoal)" }
    if ($bkSaves.IsChecked) { $tot += $v.Saves; $partes += "saves $(Fmt $v.Saves)" }
    $cabe = if ($null -ne $v.Livre) { if ($tot -lt $v.Livre) { "✓ Cabe: o destino tem $(Fmt $v.Livre) livres." } else { "✗ Não cabe: o destino tem só $(Fmt $v.Livre) livres. Desmarque algo ou use um disco maior." } } else { '' }
    $tBkTam.Text = "Tamanho estimado: $(Fmt $tot) ($($partes -join ' · ')). $cabe"
    $tBkTam.Foreground = if ($null -ne $v.Livre -and $tot -ge $v.Livre) { Brush '#FF99A4' } else { Brush '#B9B9C2' }
}
foreach ($cb in @($bkDrivers, $bkPessoal, $bkSaves)) { $cb.Add_Click({ if ($txtBk.Text.Trim()) { Update-BkTam } }) }
$btnRsPasta.Add_Click({ if (Pick-Folder 'Escolha a pasta ROdin-Backup-...' $txtRs) { Test-BackupAntigo $txtRs.Text.Trim() } })
# ---------------------------------------------------------------- Cofre do backup (1.2.23): Wi-Fi e chave do Windows cifrados com senha
# Arquivo segredos.rodin: AES-256-CBC, conferido com HMAC-SHA256, chaves derivadas da senha com PBKDF2-SHA256.
# As funções vão como texto para as tarefas em segundo plano.
$script:CofreFuncoes = {
# >>> cofre-backup
function Get-CofreChaves([string]$Senha, [byte[]]$Sal, [int]$Iter) {
    $k = New-Object Security.Cryptography.Rfc2898DeriveBytes $Senha, $Sal, $Iter, ([Security.Cryptography.HashAlgorithmName]::SHA256)
    try { $b = $k.GetBytes(64) } finally { $k.Dispose() }
    @{ Aes = [byte[]]$b[0..31]; Mac = [byte[]]$b[32..63] }
}
function Get-CofreMac([byte[]]$Chave, $c) {
    $h = New-Object Security.Cryptography.HMACSHA256 (, $Chave)
    try { [Convert]::ToBase64String($h.ComputeHash([Text.Encoding]::UTF8.GetBytes("rodin-cofre|$($c.v)|$($c.iter)|$($c.sal)|$($c.iv)|$($c.dados)"))) } finally { $h.Dispose() }
}
function Protect-Cofre($Itens, [string]$Senha, [string]$Arquivo) {
    $rng = New-Object Security.Cryptography.RNGCryptoServiceProvider; $sal = New-Object byte[] 16; $iv = New-Object byte[] 16; $rng.GetBytes($sal); $rng.GetBytes($iv); $rng.Dispose()
    $it = 600000; $k = Get-CofreChaves $Senha $sal $it
    $claro = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json @($Itens) -Compress -Depth 4))
    $a = [Security.Cryptography.Aes]::Create(); $a.KeySize = 256; $a.Mode = 'CBC'; $a.Padding = 'PKCS7'; $a.Key = $k.Aes; $a.IV = $iv
    try { $e = $a.CreateEncryptor(); $d = $e.TransformFinalBlock($claro, 0, $claro.Length) } finally { $a.Dispose(); [Array]::Clear($claro, 0, $claro.Length) }
    $c = [ordered]@{ tipo = 'ROdin: Wi-Fi e chave do Windows, cifrados com senha'; v = 1; kdf = 'PBKDF2-SHA256'; iter = $it; sal = [Convert]::ToBase64String($sal); iv = [Convert]::ToBase64String($iv); dados = [Convert]::ToBase64String($d); mac = '' }
    $c.mac = Get-CofreMac $k.Mac $c
    [IO.File]::WriteAllText($Arquivo, ($c | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
    # confere abrindo o que foi gravado
    $v = @(Unprotect-Cofre $Arquivo $Senha); if ($v.Count -ne @($Itens).Count) { throw 'o arquivo protegido não passou na conferência' }
    for ($i = 0; $i -lt $v.Count; $i++) { if ("$($v[$i].Conteudo)" -cne "$(@($Itens)[$i].Conteudo)") { throw 'o arquivo protegido não passou na conferência' } }
}
function Unprotect-Cofre([string]$Arquivo, [string]$Senha) {
    $c = [IO.File]::ReadAllText($Arquivo) | ConvertFrom-Json
    if ([int]$c.v -ne 1) { throw 'este arquivo foi feito por uma versão mais nova do ROdin' }
    if ([int]$c.iter -lt 100000 -or [int]$c.iter -gt 5000000) { throw 'o arquivo protegido está danificado' }
    $k = Get-CofreChaves $Senha ([Convert]::FromBase64String($c.sal)) ([int]$c.iter)
    if ((Get-CofreMac $k.Mac $c) -cne [string]$c.mac) { throw 'SENHA' }   # senha errada ou arquivo alterado
    $a = [Security.Cryptography.Aes]::Create(); $a.KeySize = 256; $a.Mode = 'CBC'; $a.Padding = 'PKCS7'; $a.Key = $k.Aes; $a.IV = [Convert]::FromBase64String($c.iv)
    try { $d = [Convert]::FromBase64String($c.dados); $e = $a.CreateDecryptor(); $b = $e.TransformFinalBlock($d, 0, $d.Length) } finally { $a.Dispose() }
    $r = ConvertFrom-Json ([Text.Encoding]::UTF8.GetString($b)); foreach ($x in $r) { $x }
}
function New-PastaRestrita {
    # pasta temporária no disco do Windows que só administradores e o sistema conseguem abrir (nem leitura para os outros)
    $ds = New-Object Security.AccessControl.DirectorySecurity; $ds.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') { $ds.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule (New-Object Security.Principal.SecurityIdentifier $sid), 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')) }
    $ds.SetOwner((New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'))
    $p = Join-Path $env:ProgramData ('ROdin-tmp-' + [guid]::NewGuid().ToString('N')); [void][IO.Directory]::CreateDirectory($p, $ds); $p
}
function Remove-Sigiloso([string]$Caminho) {
    # escreve por cima antes de apagar (em pendrive e SSD isso não garante que não dê para recuperar)
    $l = if (Test-Path -LiteralPath $Caminho -PathType Container) { @(Get-ChildItem -LiteralPath $Caminho -File -Recurse -Force -EA SilentlyContinue) } else { @(Get-Item -LiteralPath $Caminho -Force -EA SilentlyContinue) }
    foreach ($f in $l) { try { $fs = [IO.File]::OpenWrite($f.FullName); try { $z = New-Object byte[] $f.Length; $fs.Write($z, 0, $z.Length); $fs.Flush($true) } finally { $fs.Close() } } catch {} }
    Remove-Item -LiteralPath $Caminho -Recurse -Force -EA SilentlyContinue
    -not (Test-Path -LiteralPath $Caminho)
}
function Read-WifiSalvos([string]$Netsh) {
    $t = New-PastaRestrita
    try {
        & $Netsh wlan export profile key=clear "folder=$t" 2>&1 | Out-Null
        foreach ($f in @(Get-ChildItem -LiteralPath $t -Filter *.xml -File)) { @{ Tipo = 'wifi'; Nome = $f.Name; Conteudo = [IO.File]::ReadAllText($f.FullName) } }
    } finally { [void](Remove-Sigiloso $t) }
}
function Restore-Wifi($Itens, [string]$Netsh) {
    $t = New-PastaRestrita; $ok = 0; $er = 0; $n = 0
    try {
        foreach ($i in @($Itens | Where-Object { $_.Tipo -eq 'wifi' })) {
            $n++; $f = Join-Path $t "$n.xml"; [IO.File]::WriteAllText($f, [string]$i.Conteudo, (New-Object Text.UTF8Encoding $false))
            & $Netsh wlan add profile "filename=$f" user=all 2>&1 | Out-Null; if ($LASTEXITCODE -eq 0) { $ok++ } else { $er++ }
        }
    } finally { [void](Remove-Sigiloso $t) }
    @{ Ok = $ok; Erro = $er }
}
function Find-SegredosEmTexto([string]$Base) {
    # pastas de backup antigas com senhas de Wi-Fi ou a chave do Windows em texto
    if (-not $Base -or -not (Test-Path -LiteralPath $Base)) { return }
    foreach ($d in @($Base) + @(Get-ChildItem -LiteralPath $Base -Directory -Filter 'ROdin-Backup-*' -EA SilentlyContinue | ForEach-Object { $_.FullName })) {
        $x = @(Get-ChildItem -LiteralPath (Join-Path $d 'WiFi') -Filter *.xml -File -EA SilentlyContinue | Where-Object { Select-String -LiteralPath $_.FullName -Pattern '<protected>false</protected>' -SimpleMatch -Quiet })
        $ch = Join-Path $d 'chave-windows.txt'
        if ($x.Count -or ((Test-Path -LiteralPath $ch) -and (Select-String -LiteralPath $ch -Pattern '([A-Z0-9]{5}-){4}[A-Z0-9]{5}' -Quiet))) { $d }
    }
}
# >>> cofre-backup-fim
}
. $script:CofreFuncoes
$script:NetshExe = "$env:SystemRoot\System32\netsh.exe"
# Janela da senha. Modo 'criar' (pede duas vezes) ou 'abrir'. Devolve @{ Acao = 'ok' | 'sem' | ''; Senha }
function Ask-SenhaBackup([string]$Modo, [string]$Texto, [string]$Erro = '', [string]$TxtSem = '') {
    $criar = $Modo -eq 'criar'; $j = New-JanelaRodin 520 $(if ($criar) { 'Criar senha do backup' } else { 'Senha do backup' }) '' $null
    $novoT = { param($t, $cor, $fs) $x = New-Object Windows.Controls.TextBlock; $x.Text = $t; $x.TextWrapping = 'Wrap'; $x.Foreground = (Brush $cor); $x.FontSize = $fs; $x }
    $a = & $novoT $Texto '#C8C8D0' 14; $a.Margin = '0,0,0,14'; [void]$j.Corpo.Children.Add($a)
    $campos = @(); foreach ($r in $(if ($criar) { @('Senha (8 caracteres ou mais)', 'Repita a senha') } else { @('Senha') })) {
        $l = & $novoT $r '#9A9AA5' 12.5; $l.Margin = '0,0,0,4'; [void]$j.Corpo.Children.Add($l)
        $pb = New-Object Windows.Controls.PasswordBox; $pb.FontSize = 15; $pb.Padding = '10,8'; $pb.Margin = '0,0,0,10'; $pb.Background = Brush '#2C2C32'; $pb.Foreground = Brush '#FFFFFF'; $pb.CaretBrush = Brush '#FFFFFF'; $pb.BorderBrush = Brush '#4A4A52'; [void]$j.Corpo.Children.Add($pb); $campos += $pb }
    $er = & $novoT $Erro '#F5B83D' 13; $er.Visibility = $(if ($Erro) { 'Visible' } else { 'Collapsed' }); $er.Margin = '0,0,0,8'; [void]$j.Corpo.Children.Add($er)
    if ($criar) { $av = & $novoT 'Anote a senha. Se você esquecer, não há como abrir este arquivo, nem pelo ROdin. O resto do backup não depende dela.' '#9A9AA5' 12.5; [void]$j.Corpo.Children.Add($av) }
    $script:SenhaDlg = @{ Acao = ''; Senha = ''; Campos = $campos; Er = $er; Criar = $criar }
    $dp = New-Object Windows.Controls.DockPanel
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; [Windows.Controls.DockPanel]::SetDock($sp, 'Right')
    $bn = New-BotaoRodin 'Cancelar' 'ghost'; $bn.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    $by = New-BotaoRodin $(if ($criar) { 'Proteger e continuar' } else { 'Abrir' }); $by.IsDefault = $true
    $by.Add_Click({ param($s)
        $c = $script:SenhaDlg.Campos; $p = $c[0].Password; $m = ''
        if (-not $p) { $m = 'Digite a senha.' } elseif ($script:SenhaDlg.Criar -and $p.Length -lt 8) { $m = 'Use pelo menos 8 caracteres.' } elseif ($script:SenhaDlg.Criar -and $p -cne $c[1].Password) { $m = 'As duas senhas estão diferentes.' }
        if ($m) { $script:SenhaDlg.Er.Text = $m; $script:SenhaDlg.Er.Visibility = 'Visible'; return }
        $script:SenhaDlg.Acao = 'ok'; $script:SenhaDlg.Senha = $p; [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($bn); [void]$sp.Children.Add($by); [void]$dp.Children.Add($sp)
    if ($TxtSem) { $bs = New-BotaoRodin $TxtSem 'ghost'; $bs.HorizontalAlignment = 'Left'; $bs.Margin = '0'; $bs.Add_Click({ param($s) $script:SenhaDlg.Acao = 'sem'; [Windows.Window]::GetWindow($s).Close() }); [void]$dp.Children.Add($bs) }
    $j.Rodape.Child = $dp; $j.W.Add_ContentRendered({ try { [void]$script:SenhaDlg.Campos[0].Focus() } catch {} })
    [void]$j.W.ShowDialog()
    $r = @{ Acao = $script:SenhaDlg.Acao; Senha = $script:SenhaDlg.Senha }; foreach ($c in $campos) { $c.Clear() }; $script:SenhaDlg = $null; $r
}
$jobCofreFazer = {
    . ([scriptblock]::Create($Arg.Fun)); $r = @{ Ok = $false; Msg = ''; N = 0; Dest = $Arg.Dest; Chave = $false; PedWifi = $Arg.Wifi; PedChave = $Arg.Chave }
    try {
        $it = @(); if ($Arg.Wifi) { $it += @(Read-WifiSalvos $Arg.Netsh); $r.N = $it.Count }
        if ($Arg.Chave) { $k = (Get-CimInstance SoftwareLicensingService -EA SilentlyContinue).OA3xOriginalProductKey; if ($k) { $it += @{ Tipo = 'chave'; Nome = 'chave-windows'; Conteudo = "$k" }; $r.Chave = $true } }
        if ($it.Count) { New-Item -ItemType Directory -Path $Arg.Dest -Force -EA Stop | Out-Null; Protect-Cofre $it $Arg.Senha (Join-Path $Arg.Dest 'segredos.rodin') }
        $r.Ok = $true
        Log "Backup: $($r.N) rede(s) Wi-Fi$(if ($r.Chave) { ' e a chave do Windows' }) no arquivo protegido$(if ($Arg.Chave -and -not $r.Chave) { '. Este PC não tem chave gravada na placa-mãe (a licença fica na sua conta Microsoft)' })."
    } catch { $r.Msg = $_.Exception.Message; Remove-Item -LiteralPath (Join-Path $Arg.Dest 'segredos.rodin') -Force -EA SilentlyContinue }
    Send 'CofreFeito' $r
}
$jobCofreAbrir = {
    . ([scriptblock]::Create($Arg.Fun)); $r = @{ Ok = $false; Senha = $false; Msg = ''; Src = $Arg.Src; Wifi = $null; Chave = '' }
    try { $it = @(Unprotect-Cofre (Join-Path $Arg.Src 'segredos.rodin') $Arg.Senha); $r.Wifi = Restore-Wifi $it $Arg.Netsh; $r.Chave = "$(($it | Where-Object { $_.Tipo -eq 'chave' } | Select-Object -First 1).Conteudo)"; $r.Ok = $true; Log "Wi-Fi: $($r.Wifi.Ok) rede(s) restaurada(s)$(if ($r.Wifi.Erro) { ", $($r.Wifi.Erro) com erro" })." }
    catch { if ($_.Exception.Message -eq 'SENHA') { $r.Senha = $true } else { $r.Msg = $_.Exception.Message } }
    Send 'CofreAberto' $r
}
# Backups antigos: cifra o que está em texto, confere e só então apaga os originais
$jobCofreAntigo = {
    . ([scriptblock]::Create($Arg.Fun)); $ok = 0; $falhas = @()
    foreach ($d in $Arg.Pastas) {
        try {
            $arq = Join-Path $d 'segredos.rodin'; if (Test-Path -LiteralPath $arq) { throw 'já existe um arquivo protegido nesta pasta' }
            $x = @(Get-ChildItem -LiteralPath (Join-Path $d 'WiFi') -Filter *.xml -File -EA SilentlyContinue); $ch = Join-Path $d 'chave-windows.txt'; $it = @()
            foreach ($f in $x) { $it += @{ Tipo = 'wifi'; Nome = $f.Name; Conteudo = [IO.File]::ReadAllText($f.FullName) } }
            if (Test-Path -LiteralPath $ch) { $t = [IO.File]::ReadAllText($ch); if ($t -match '([A-Z0-9]{5}-){4}[A-Z0-9]{5}') { $it += @{ Tipo = 'chave'; Nome = 'chave-windows'; Conteudo = $matches[0] } } }
            if ($it.Count) { Protect-Cofre $it $Arg.Senha $arq }
            $sobra = @(); foreach ($p in @($x | ForEach-Object { $_.FullName }) + @($ch)) { if ((Test-Path -LiteralPath $p) -and -not (Remove-Sigiloso $p)) { $sobra += $p } }
            $w = Join-Path $d 'WiFi'; if ((Test-Path -LiteralPath $w) -and -not (Get-ChildItem -LiteralPath $w -Force)) { Remove-Item -LiteralPath $w -Force -EA SilentlyContinue }
            if ($sobra.Count) { throw "protegi, mas não consegui apagar: $($sobra -join ', ')" }
            $ok++; Log "Backup antigo protegido: $d"
        } catch { $falhas += "$d`: $($_.Exception.Message)" }
    }
    Send 'CofreAntigo' @{ Ok = $ok; Falhas = $falhas }
}
$Handlers['CofreAntigo'] = { param($v)
    if (@($v.Falhas).Count) { Show-Aviso ("Não consegui proteger:`n`n" + (@($v.Falhas) -join "`n`n")) 'Backup antigo' }
    if ($v.Ok) { Show-Aviso "$($v.Ok) backup(s) protegido(s) com a senha. Os arquivos em texto foram apagados.`n`nEm pendrive e SSD, um programa de recuperação ainda pode achar arquivos apagados. Se o pendrive já saiu das suas mãos, troque a senha do Wi-Fi." 'Backup antigo' }
}
$script:CofrePerguntado = @{}
function Test-BackupAntigo([string]$Base) {
    $l = @(Find-SegredosEmTexto $Base | Where-Object { -not $script:CofrePerguntado[$_] }); if (-not $l.Count) { return }
    foreach ($d in $l) { $script:CofrePerguntado[$d] = $true }
    if (-not (Confirm "Achei $($l.Count) backup(s) com senhas de Wi-Fi ou a chave do Windows em texto, que qualquer pessoa com este disco consegue ler:`n`n$(@($l | Select-Object -First 5) -join "`n")`n`nQuer proteger com uma senha agora?" -Titulo 'Senhas sem proteção' -Botao 'Proteger')) { return }
    $q = Ask-SenhaBackup 'criar' 'O ROdin guarda as redes Wi-Fi e a chave do Windows num arquivo cifrado, confere e só depois apaga os arquivos em texto.'
    if ($q.Acao -eq 'ok') { Start-Task 'Proteger backups antigos' $jobCofreAntigo @{ Pastas = $l; Senha = $q.Senha; Fun = $script:CofreFuncoes.ToString() } }
}
$script:WlanDir = "$env:ProgramData\Microsoft\Wlansvc\Profiles\Interfaces"
$jobBkInfo = {
    $n = @(Get-ChildItem -Path (Join-Path $Arg '*\*.xml') -File -EA SilentlyContinue).Count
    $k = $false; try { $k = [bool](Get-CimInstance SoftwareLicensingService -EA Stop).OA3xOriginalProductKey } catch {}
    Send 'BkInfo' @{ Wifi = $n; Chave = $k }
}
$Handlers['ErrosMudos'] = { param($v) Add-ErrosMudos $v }
$Handlers['BkInfo'] = { param($v)
    $script:BkInfo = $v; $f = @()
    $bkWifi.IsEnabled = $v.Wifi -gt 0; $bkChave.IsEnabled = [bool]$v.Chave
    if ($v.Wifi) { $bkWifi.Content = "Redes Wi-Fi: $($v.Wifi) $(if ($v.Wifi -eq 1) { 'salva' } else { 'salvas' }) (com senha de proteção)" } else { $bkWifi.IsChecked = $false; $bkWifi.Content = 'Redes Wi-Fi: nenhuma salva neste PC'; $f += 'Este PC não tem redes Wi-Fi salvas (é normal em PC que usa cabo).' }
    if ($v.Chave) { $bkChave.Content = 'Chave do Windows (com senha de proteção)' } else { $bkChave.IsChecked = $false; $bkChave.Content = 'Chave do Windows: não está na placa-mãe'; $f += 'A chave do Windows não está gravada na placa-mãe. Antes de formatar, veja em Configurações > Sistema > Ativação se a licença está vinculada à sua conta Microsoft. Se não estiver, guarde a chave que você comprou.' }
    $tBkFalta.Text = $f -join "`n"; $tBkFalta.Visibility = $(if ($f.Count) { 'Visible' } else { 'Collapsed' })
}
function Show-BackupResumo([string]$dest) {
    $j = New-JanelaRodin 540 'Backup pronto' $dest $null
    foreach ($l in @($script:BkResumo)) { $x = New-Object Windows.Controls.TextBlock; $x.Text = "$(if ($l.Ok) { '✓' } else { '✗' })  $($l.T)"; $x.TextWrapping = 'Wrap'; $x.FontSize = 14; $x.Foreground = Brush $(if ($l.Ok) { '#86EFAC' } else { '#F5B83D' }); $x.Margin = '0,0,0,8'; [void]$j.Corpo.Children.Add($x) }
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
    $ba = New-BotaoRodin 'Abrir pasta' 'ghost'; $ba.Tag = $dest; $ba.Add_Click({ param($s) Start-Process explorer.exe "`"$($s.Tag)`"" })
    $bo = New-BotaoRodin 'OK'; $bo.IsDefault = $true; $bo.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($ba); [void]$sp.Children.Add($bo); $j.Rodape.Child = $sp; [void]$j.W.ShowDialog()
}
$btnBackupPC.Add_Click({
    $script:BkResumo = @()
    $base = $txtBk.Text.Trim(); if (-not $base -or -not (Test-Path $base)) { Log 'Escolha a pasta/pendrive do backup.'; return }
    $dest = Join-Path $base ("ROdin-Backup-{0}-{1:yyyyMMdd-HHmm}" -f $env:COMPUTERNAME, (Get-Date))
    if (-not @($bkDrivers, $bkWifi, $bkApps, $bkPessoal, $bkSaves, $bkFav, $bkChave, $bkRodin | Where-Object { $_.IsChecked }).Count) { Show-Aviso 'Marque pelo menos um item para guardar.' 'Backup'; return }
    if ($bkWifi.IsChecked -or $bkChave.IsChecked) {
        $oq = @($(if ($bkWifi.IsChecked) { 'as senhas do Wi-Fi' }), $(if ($bkChave.IsChecked) { 'a chave do Windows' })) | Where-Object { $_ }
        $q = Ask-SenhaBackup 'criar' "Esta senha protege $($oq -join ' e ') no backup. Você vai precisar dela para restaurar." '' 'Continuar sem eles'
        if (-not $q.Acao) { Log 'Backup cancelado.'; return }
        if ($q.Acao -eq 'ok') { $btnBackupPC.IsEnabled = $false; Start-Task 'Proteger Wi-Fi e chave do Windows' $jobCofreFazer @{ Wifi = [bool]$bkWifi.IsChecked; Chave = [bool]$bkChave.IsChecked; Dest = $dest; Senha = $q.Senha; Fun = $script:CofreFuncoes.ToString(); Netsh = $script:NetshExe }; return }
        Log 'Backup sem as redes Wi-Fi e sem a chave do Windows (você escolheu continuar sem senha).'; $script:BkResumo += @{ Ok = $false; T = "Ficou de fora, porque você escolheu continuar sem senha: $($oq -join ' e ')" }
    }
    Start-BackupResto $dest
})
$Handlers['CofreFeito'] = { param($v)
    $btnBackupPC.IsEnabled = $true
    if (-not $v.Ok -and -not (Confirm "Não consegui guardar o Wi-Fi e a chave do Windows: $($v.Msg)`n`nContinuar o backup sem eles?" -Titulo 'Backup' -Botao 'Continuar sem eles')) { return }
    if ($v.Ok) {
        if ($v.PedWifi) { $script:BkResumo += $(if ($v.N) { @{ Ok = $true; T = "$($v.N) rede(s) Wi-Fi, no arquivo protegido segredos.rodin" } } else { @{ Ok = $false; T = 'Wi-Fi: nenhuma rede salva neste PC' } }) }
        if ($v.PedChave) { $script:BkResumo += $(if ($v.Chave) { @{ Ok = $true; T = 'Chave do Windows, no arquivo protegido segredos.rodin' } } else { @{ Ok = $false; T = 'Chave do Windows: não está gravada na placa-mãe' } }) }
    } else { $script:BkResumo += @{ Ok = $false; T = "Wi-Fi e chave do Windows não foram salvos: $($v.Msg)" } }
    Start-BackupResto $v.Dest
}
# >>> backup-formatar
# texto entre aspas simples para o PowerShell, com qualquer nome de pasta (d'Ávila)
function Format-PsTexto([string]$t) { "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($t) + "'" }
# Começo da janela do backup: cada etapa anota o que falhou
$script:BkInicio = @'
$falhas = New-Object Collections.ArrayList
function Falhou($t) { [void]$falhas.Add($t); Write-Host "   !! $t" -ForegroundColor Red }
function Etapa($n, [scriptblock]$b) { Write-Host ">> $n..." -ForegroundColor Cyan; try { & $b } catch { Falhou "${n}: $($_.Exception.Message)" } }
function Copiar($n, $de, $para, $filtro = @('/E')) {
    if (-not $de -or -not (Test-Path -LiteralPath $de)) { Write-Host '   Esta pasta não existe neste PC.' -ForegroundColor Yellow; return }
    $o = @(& robocopy.exe $de $para @filtro /R:1 /W:1 /XJ /NFL /NDL /NP); $c = $LASTEXITCODE
    $o | Select-Object -Last 12
    if ($c -ge 8) { $o | Where-Object { $_ -match '\(0x[0-9A-F]{8}\)' } | Select-Object -First 10 | ForEach-Object { Write-Host "   $_" -ForegroundColor Yellow }; Falhou "${n}: nem tudo foi copiado (robocopy $c)" }
}
try { New-Item -ItemType Directory -Path $D -Force -EA Stop | Out-Null; if (-not (Test-Path -LiteralPath $D -PathType Container)) { throw 'não foi criada.' } } catch { Falhou "Pasta do backup: $($_.Exception.Message)" }
'@
# Fim da janela: só diz "salvo" quando nenhuma etapa falhou
$script:BkFim = @'
Write-Host ''
if ($falhas.Count) {
    Write-Host "BACKUP INCOMPLETO: $($falhas.Count) parte(s) falharam. Não formate o PC ainda." -ForegroundColor Red
    foreach ($f in $falhas) { Write-Host " - $f" -ForegroundColor Red }
    Write-Host "O que deu certo está em: $D" -ForegroundColor Yellow
} else { Write-Host "Backup salvo em: $D" -ForegroundColor Green }
if (Test-Path -LiteralPath $D) { Start-Process explorer.exe "`"$D`"" }
'@
function New-ScriptBackup([string]$Dest, [string[]]$Etapas) { (@("`$D = $(Format-PsTexto $Dest)", $script:BkInicio) + @($Etapas) + @($script:BkFim)) -join "`n" }
# >>> backup-formatar-fim
function Start-BackupResto([string]$dest) {
    $resto = @($bkDrivers, $bkApps, $bkPessoal, $bkSaves, $bkFav, $bkRodin | Where-Object { $_.IsChecked }).Count
    if (-not $resto) {   # só Wi-Fi e chave: não precisa da janela preta, e sem nada salvo não cria pasta
        if (Test-Path -LiteralPath (Join-Path $dest 'segredos.rodin')) { Show-BackupResumo $dest }
        else { Show-Aviso ("Nenhuma pasta foi criada, porque não havia nada para guardar:`n`n" + (@($script:BkResumo | ForEach-Object { "• $($_.T)" }) -join "`n")) 'Backup' }
        return
    }
    $c = New-Object System.Collections.ArrayList
    if ($bkDrivers.IsChecked) { [void]$c.Add("Etapa 'Drivers' { `$n = @(Export-WindowsDriver -Online -Destination `"`$D\Drivers`" -EA Stop).Count; Write-Host `"   `$n drivers salvos`" }") }
    if ($bkApps.IsChecked) {
        [void]$c.Add("Etapa 'Lista de programas' { winget export -o `"`$D\programas-winget.json`" --accept-source-agreements | Out-Null; if (-not (Test-Path -LiteralPath `"`$D\programas-winget.json`")) { throw 'o winget não gerou a lista.' } }")
        [void]$c.Add("Etapa 'Programas instalados' { Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' -EA SilentlyContinue | Where-Object DisplayName | Sort-Object DisplayName -Unique | Select-Object DisplayName, DisplayVersion, Publisher | Format-Table -AutoSize | Out-File -LiteralPath `"`$D\programas-instalados.txt`" -Width 300 -EA Stop }")
    }
    $copiar = { param($n, $de, $sub) $q = Format-PsTexto $n; [void]$c.Add("Etapa $q { Copiar $q $(Format-PsTexto $de) `"`$D\$sub`" }") }
    if ($bkPessoal.IsChecked) {
        $pastas = [ordered]@{ 'Area de Trabalho' = [Environment]::GetFolderPath('Desktop'); 'Documentos' = [Environment]::GetFolderPath('MyDocuments'); 'Imagens' = [Environment]::GetFolderPath('MyPictures'); 'Videos' = [Environment]::GetFolderPath('MyVideos'); 'Downloads' = (Join-Path $env:USERPROFILE 'Downloads') }
        foreach ($k in $pastas.Keys) { & $copiar $k $pastas[$k] "Pessoal\$k" }
    }
    if ($bkSaves.IsChecked) { foreach ($sv in @(@('Saved Games', (Join-Path $env:USERPROFILE 'Saved Games')), @('My Games', (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games')))) { if (Test-Path -LiteralPath $sv[1]) { & $copiar "Saves: $($sv[0])" $sv[1] "Saves\$($sv[0])" } } }
    if ($bkFav.IsChecked) { foreach ($bf in @(@('Chrome', "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Bookmarks"), @('Edge', "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Bookmarks"))) { if (Test-Path -LiteralPath $bf[1]) { [void]$c.Add("Etapa 'Favoritos do $($bf[0])' { New-Item -ItemType Directory -Path `"`$D\Favoritos\$($bf[0])`" -Force -EA Stop | Out-Null; Copy-Item -LiteralPath $(Format-PsTexto $bf[1]) -Destination `"`$D\Favoritos\$($bf[0])\Bookmarks`" -Force -EA Stop }") } } }
    if ($bkRodin.IsChecked) { [void]$c.Add("Etapa 'Configurações do ROdin' { Copiar 'Configurações do ROdin' $(Format-PsTexto $DataDir) `"`$D\ROdin`" @('*.json', '*.rodintheme', '*.odintheme') | Out-Null }") }
    foreach ($l in @($script:BkResumo)) { if ($l) { [void]$c.Add("Write-Host $(Format-PsTexto "$(if ($l.Ok) { 'OK ' } else { '!! ' }) $($l.T)") -ForegroundColor $(if ($l.Ok) { 'Green' } else { 'Yellow' })") } }
    Start-Console 'ROdin - Backup para formatar' (New-ScriptBackup $dest $c) 'Pressione Enter para fechar.'
}
function Test-RestoBackup([string]$src) { [bool](@('WiFi', 'Drivers', 'programas-winget.json', 'programas-instalados.txt', 'Saves', 'Favoritos', 'ROdin', 'chave-windows.txt', 'Pessoal') | Where-Object { Test-Path -LiteralPath (Join-Path $src $_) } | Select-Object -First 1) }
$btnRestaurarPC.Add_Click({
    $src = $txtRs.Text.Trim(); if (-not $src -or -not (Test-Path $src)) { Log 'Escolha a pasta do backup.'; return }
    if (-not (Test-RestoBackup $src) -and -not (Test-Path -LiteralPath (Join-Path $src 'segredos.rodin'))) { Show-Aviso "Não achei nada para restaurar nesta pasta:`n$src`n`nEscolha a pasta ROdin-Backup-... que tem o backup dentro." 'Restaurar'; return }
    if (-not (Confirm "Restaurar Wi-Fi, drivers e programas a partir de:`n$src ?")) { return }
    if (Test-Path -LiteralPath (Join-Path $src 'segredos.rodin')) { Start-CofreAbrir $src ''; return }
    Start-RestauraResto $src
})
function Start-CofreAbrir([string]$src, [string]$erro) {
    $q = Ask-SenhaBackup 'abrir' 'Digite a senha criada neste backup para restaurar as redes Wi-Fi e ver a chave do Windows.' $erro 'Restaurar sem eles'
    if ($q.Acao -eq 'ok') { $btnRestaurarPC.IsEnabled = $false; Start-Task 'Restaurar redes Wi-Fi' $jobCofreAbrir @{ Src = $src; Senha = $q.Senha; Fun = $script:CofreFuncoes.ToString(); Netsh = $script:NetshExe } }
    elseif ($q.Acao -eq 'sem') { Start-RestauraResto $src } else { Log 'Restauração cancelada.' }
}
$Handlers['CofreAberto'] = { param($v)
    $btnRestaurarPC.IsEnabled = $true
    if ($v.Senha) { Start-CofreAbrir $v.Src 'Senha errada (ou o arquivo foi alterado). Tente de novo.'; return }
    if (-not $v.Ok) { if (-not (Confirm "Não consegui restaurar o Wi-Fi: $($v.Msg)`n`nContinuar com drivers e programas?" -Titulo 'Restaurar' -Botao 'Continuar')) { return } }
    else { Show-Aviso ("$($v.Wifi.Ok) rede(s) Wi-Fi restaurada(s)$(if ($v.Wifi.Erro) { " e $($v.Wifi.Erro) com erro" })." + $(if ($v.Chave) { "`n`nChave do Windows: $($v.Chave)`nEla fica gravada na placa-mãe, e o Windows costuma ativar sozinho." }) + $(if (Test-RestoBackup $v.Src) { "`n`nAgora o ROdin restaura o resto numa janela à parte." })) 'Restaurar' }
    Start-RestauraResto $v.Src
}
function Start-RestauraResto([string]$src) {
    if (-not (Test-RestoBackup $src)) { return }
    $cmd = @'
if (Test-Path '__S__\WiFi') { Write-Host '>> Redes Wi-Fi...' -ForegroundColor Cyan; Get-ChildItem '__S__\WiFi' -Filter *.xml | ForEach-Object { Start-Process netsh -ArgumentList ('wlan add profile filename="' + $_.FullName + '" user=all') -Wait -NoNewWindow } }
if (Test-Path '__S__\Drivers') { Write-Host '>> Drivers...' -ForegroundColor Cyan; pnputil /add-driver '__S__\Drivers\*.inf' /subdirs /install }
if (Test-Path '__S__\programas-winget.json') { Write-Host '>> Programas (winget)...' -ForegroundColor Cyan; winget import -i '__S__\programas-winget.json' --accept-package-agreements --accept-source-agreements --ignore-unavailable }
if (Test-Path '__S__\programas-instalados.txt') { Write-Host ''; Write-Host 'Programas fora do winget: veja a lista em programas-instalados.txt' -ForegroundColor Yellow }
if (Test-Path '__S__\Saves\Saved Games') { Write-Host '>> Saves de jogos...' -ForegroundColor Cyan; robocopy '__S__\Saves\Saved Games' "$env:USERPROFILE\Saved Games" /E /R:1 /W:1 /NFL /NDL /NP | Out-Null }
if (Test-Path '__S__\Saves\My Games') { robocopy '__S__\Saves\My Games' ([Environment]::GetFolderPath('MyDocuments') + '\My Games') /E /R:1 /W:1 /NFL /NDL /NP | Out-Null }
if (Test-Path '__S__\Favoritos\Chrome\Bookmarks') { $p = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default"; if (Test-Path $p) { Write-Host '>> Favoritos do Chrome (feche o Chrome antes)...' -ForegroundColor Cyan; Copy-Item '__S__\Favoritos\Chrome\Bookmarks' "$p\Bookmarks" -Force } }
if (Test-Path '__S__\Favoritos\Edge\Bookmarks') { $p = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default"; if (Test-Path $p) { Write-Host '>> Favoritos do Edge (feche o Edge antes)...' -ForegroundColor Cyan; Copy-Item '__S__\Favoritos\Edge\Bookmarks' "$p\Bookmarks" -Force } }
if (Test-Path '__S__\ROdin') { Write-Host '>> Configurações do ROdin...' -ForegroundColor Cyan; robocopy '__S__\ROdin' '__DATA__' /R:1 /W:1 /NFL /NDL /NP | Out-Null }
if (Test-Path '__S__\chave-windows.txt') { Write-Host ''; Get-Content '__S__\chave-windows.txt' }
if (Test-Path '__S__\Pessoal') { Write-Host 'Seus arquivos pessoais estão em __S__\Pessoal' -ForegroundColor Yellow }
'@
    Start-Console 'ROdin - Restaurar após formatar' (($cmd -split "`r?`n" | Where-Object { $_ }) -join '; ').Replace('__S__', [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($src)).Replace('__DATA__', [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($DataDir))
}

. (Join-Path $OdinDir 'modulos\Atalho.ps1')
. (Join-Path $OdinDir 'modulos\ContaLuz.ps1')
. (Join-Path $OdinDir 'modulos\LinhaTempo.ps1')
. (Join-Path $OdinDir 'modulos\Aparelhos.ps1')
. (Join-Path $OdinDir 'modulos\Avisos.ps1')
. (Join-Path $OdinDir 'modulos\Layout.ps1')
. (Join-Path $OdinDir 'modulos\Monitor.ps1')
. (Join-Path $OdinDir 'modulos\Kits.ps1')
. (Join-Path $OdinDir 'modulos\Velocidade.ps1')
. (Join-Path $OdinDir 'modulos\Tarefas.ps1')
. (Join-Path $OdinDir 'modulos\ControleTv.ps1')
. (Join-Path $OdinDir 'modulos\Configuracoes.ps1')
# ================================================================= VERSÃO 1.0: BOAS-VINDAS, ATUALIZAÇÃO, RELATÓRIO
Add-MarcoAbertura 'Ligar botões e páginas'
Set-Splash 'Lendo os sensores do PC...' 82
foreach ($kv in @(@('Bemvindo', $false), @('AutoUpdate', $true), @('UltUpdCheck', ''), @('TvIp', ''))) { if ($null -eq $script:Cfg[$kv[0]]) { $script:Cfg[$kv[0]] = $kv[1] } }
$RepoOk = $OdinRepo -and $OdinRepo -notmatch 'SEU-USUARIO'

# Boas-vindas (primeira vez, em 3 passos) e novidades (depois de atualizar)
try { $imgWelcome.Source = $imgLogo.Source; $imgNov.Source = $imgLogo.Source } catch {}
$corCartao = if (-not $script:Vidro) { '#FA2B2B2B' } elseif ($script:Neon) { '#F20A1834' } elseif ($script:Claro) { '#F7F4F8FA' } else { '#F2182E38' }
foreach ($bd in @($bdWelCard, $bdNovCard)) { $bd.Background = Brush $corCartao; if ($script:Claro) { $bd.BorderBrush = Brush '#1F0D2B38' } }
function New-WelTile([string]$glifo, [string]$cor, [string]$tit, [string]$sub) {
    $b = New-Object Windows.Controls.Border; $b.CornerRadius = 16; $b.Padding = '14,12'; $b.Margin = '0,0,10,10'; $b.BorderThickness = 1
    $b.Background = Brush '#26262B'; $b.BorderBrush = Brush '#2E2E34'
    $sp = New-Object Windows.Controls.StackPanel
    $ic = New-Object Windows.Controls.Border; $ic.Width = 34; $ic.Height = 34; $ic.CornerRadius = 10; $ic.HorizontalAlignment = 'Left'; $ic.Margin = '0,0,0,9'
    $cc = (Brush $cor).Color; $ic.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x33, $cc.R, $cc.G, $cc.B))
    $g = New-Object Windows.Controls.TextBlock; $g.Text = [string][char][Convert]::ToInt32($glifo, 16); $g.FontFamily = $win.FindResource('Icons'); $g.FontSize = 16; $g.Foreground = Brush $cor; $g.HorizontalAlignment = 'Center'; $g.VerticalAlignment = 'Center'; $ic.Child = $g
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $tit; $t1.FontWeight = 'SemiBold'
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Child = $sp; $b
}
foreach ($r in @(@('E80F', '#3B82F6', 'Painel', 'temperatura, uso e saúde em tempo real'), @('E7FC', '#A855F7', 'Jogos', 'Modo Partida, overlay de FPS e menos travadas'),
        @('E74D', '#10B981', 'Limpeza', 'libera espaço e tira o que deixa o PC lento'), @('E772', '#22C55E', 'Dispositivos Android', 'celular, TV e mais, cuidados pelo PC'))) {
    [void]$ugWelRecursos.Children.Add((New-WelTile $r[0] $r[1] $r[2] $r[3]))
}
$script:WelTema = if ($script:TemaEscolhido) { [string]$script:TemaEscolhido } else { 'Vidro escuro' }
if ($script:WelTema -notin @('Vidro escuro', 'Vidro claro', 'Seguir o Windows')) { $script:WelTema = 'Vidro escuro' }
function Show-WelTemas {
    $ugWelTemas.Children.Clear()
    foreach ($t in @(@('Vidro escuro', 'azul-petróleo escuro, o padrão'), @('Vidro claro', 'claro e suave, bom de dia'), @('Seguir o Windows', 'claro ou escuro junto com o Windows'))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,12,12'; $b.Padding = '10'; $b.Tag = $t[0]; $b.HorizontalContentAlignment = 'Stretch'
        if ($t[0] -eq $script:WelTema) { $b.BorderBrush = Brush $AccentHex; $b.BorderThickness = 2 }
        $sp = New-Object Windows.Controls.StackPanel
        $mini = New-Object Windows.Controls.Border; $mini.Height = 96; $mini.CornerRadius = 10; $mini.BorderThickness = 1; $mini.BorderBrush = Brush '#3A3A42'; $mini.ClipToBounds = $true
        $esc = New-Object Windows.Media.LinearGradientBrush; $esc.StartPoint = '0,0'; $esc.EndPoint = '1,1'; $esc.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#0C1D25'), 0))); $esc.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#163A47'), 1)))
        $cla = New-Object Windows.Media.LinearGradientBrush; $cla.StartPoint = '0,0'; $cla.EndPoint = '1,1'; $cla.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#F2F6F8'), 0))); $cla.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString('#D3E3E8'), 1)))
        $g = New-Object Windows.Controls.Grid
        if ($t[0] -eq 'Seguir o Windows') {
            foreach ($i in 0, 1) { $c = New-Object Windows.Controls.ColumnDefinition; $g.ColumnDefinitions.Add($c) }
            $e = New-Object Windows.Controls.Border; $e.Background = $esc; $l = New-Object Windows.Controls.Border; $l.Background = $cla; [Windows.Controls.Grid]::SetColumn($l, 1)
            [void]$g.Children.Add($e); [void]$g.Children.Add($l)
        } else { $g.Background = if ($t[0] -eq 'Vidro claro') { $cla } else { $esc } }
        # menu e dois cartões, de enfeite
        $esc2 = $t[0] -ne 'Vidro claro'
        $nav = New-Object Windows.Controls.Border; $nav.Width = 30; $nav.Margin = '8'; $nav.HorizontalAlignment = 'Left'; $nav.CornerRadius = 6; $nav.Background = Brush $(if ($esc2) { '#1AFFFFFF' } else { '#140D2B38' })
        $cd = New-Object Windows.Controls.StackPanel; $cd.Margin = '46,10,10,10'
        foreach ($i in 0, 1) { $k = New-Object Windows.Controls.Border; $k.Height = 26; $k.CornerRadius = 5; $k.Margin = '0,0,0,8'; $k.Background = Brush $(if ($t[0] -eq 'Vidro claro') { '#B3FFFFFF' } else { '#1FFFFFFF' }); [void]$cd.Children.Add($k) }
        $nav.SetValue([Windows.Controls.Grid]::ColumnSpanProperty, 2); $cd.SetValue([Windows.Controls.Grid]::ColumnSpanProperty, 2)
        [void]$g.Children.Add($nav); [void]$g.Children.Add($cd); $mini.Child = $g
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $(if ($t[0] -eq $script:WelTema) { [string][char]0x2713 + '  ' + $t[0] } else { $t[0] }); $t1.FontWeight = 'SemiBold'; $t1.Margin = '2,10,0,0'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $t[1]; $t2.FontSize = 12; $t2.Foreground = Brush '#9D9D9D'; $t2.Margin = '2,2,0,2'; $t2.TextWrapping = 'Wrap'
        [void]$sp.Children.Add($mini); [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Content = $sp
        $b.Add_Click({ param($s) $script:WelTema = [string]$s.Tag; Show-WelTemas }); [void]$ugWelTemas.Children.Add($b)
    }
}
function Get-Apelido { $n = "$($script:Cfg.Apelido)".Trim(); if (-not $n) { $n = Get-NomeWindows }; $n }
function Set-WelPasso([int]$n) {
    $script:WelPasso = $n
    $spWel1.Visibility = if ($n -eq 1) { 'Visible' } else { 'Collapsed' }
    $spWel2.Visibility = if ($n -eq 2) { 'Visible' } else { 'Collapsed' }
    $spWel3.Visibility = if ($n -eq 3) { 'Visible' } else { 'Collapsed' }
    $btnWelVoltar.Visibility = if ($n -gt 1) { 'Visible' } else { 'Collapsed' }
    $btnWelcome.Content = if ($n -eq 3) { 'Começar' } else { "Próximo  $([char]0x2192)" }
    $spWelDots.Children.Clear()
    foreach ($i in 1..3) { $d = New-Object Windows.Controls.Border; $d.Height = 8; $d.Width = $(if ($i -eq $n) { 22 } else { 8 }); $d.CornerRadius = 4; $d.Margin = '3,0'; $d.Background = if ($i -eq $n) { Brush $AccentHex } else { Brush '#3A3A42' }; [void]$spWelDots.Children.Add($d) }
    if ($n -eq 2) { Show-WelTemas }
    if ($n -eq 3) { $nm = $tbWelNome.Text.Trim(); $tWelPronto.Text = if ($nm) { "Tudo pronto, $nm!" } else { 'Tudo pronto!' } }
}
function Complete-Welcome([string]$pagina, [scriptblock]$depois) {
    $script:Cfg.Bemvindo = $true; $script:Cfg.AlertaTemp = [bool]$wAlertas.IsChecked; $script:Cfg.AutoUpdate = [bool]$wUpdate.IsChecked
    $script:Cfg.Apelido = $tbWelNome.Text.Trim(); $script:Cfg.UltVersaoVista = $OdinVersion
    $chkAlertaTemp.IsChecked = $script:Cfg.AlertaTemp; $chkUpd.IsChecked = $script:Cfg.AutoUpdate
    if ($wIniciar.IsChecked) { $chkIniciarWin.IsChecked = $true; [void](Set-OdinTask 'Iniciar com o Windows' '-Bandeja' (New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name)) $true) }
    $mudaTema = $script:WelTema -ne $script:TemaEscolhido
    if ($wPonto.IsChecked) { if ($mudaTema) { $script:Cfg.PontoAoAbrir = $true } else { $btnCriarPonto.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } }
    Save-Cfg
    $ovWelcome.Visibility = 'Collapsed'
    $nm = Get-Apelido; $script:NomeOla = $nm; $script:OlaHora = -1; try { Update-Saudacao } catch {}
    Log $(if ($nm) { "Bem-vindo ao ROdin, $nm!" } else { 'Bem-vindo ao ROdin!' })
    if ($pagina) { Go-Page $pagina }
    if ($mudaTema) { $script:Cfg.Tema = $script:WelTema; Save-Cfg; Restart-RodinNaPagina "o tema $($script:WelTema)"; return }
    if ($depois) { & $depois }
}
foreach ($r in @(@('E9D9', '#3B82F6', 'Analisar a saúde do PC', 'temperaturas, disco, memória e o que precisa de atenção', 'pPainel', { $btnAnalisar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }),
        @('E74D', '#10B981', 'Ver o que dá para limpar', 'quanto espaço o ROdin consegue liberar', 'pLimpeza', $null),
        @('E772', '#22C55E', 'Conectar celular ou TV', 'backup, limpeza e controle pelo PC', 'pDispositivos', $null))) {
    $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,12,12'; $b.Padding = '0'; $b.HorizontalContentAlignment = 'Stretch'; $b.BorderThickness = 0; $b.Background = [Windows.Media.Brushes]::Transparent
    $t = New-WelTile $r[0] $r[1] $r[2] $r[3]; $t.Margin = '0'; $b.Content = $t; $b.Tag = @{ P = $r[4]; A = $r[5] }
    $b.Add_Click({ param($s) Complete-Welcome $s.Tag.P $s.Tag.A }); [void]$ugWelInicio.Children.Add($b)
}
$btnWelcome.Add_Click({ if ($script:WelPasso -lt 3) { Set-WelPasso ($script:WelPasso + 1) } else { Complete-Welcome 'pPainel' $null } })
$btnWelVoltar.Add_Click({ if ($script:WelPasso -gt 1) { Set-WelPasso ($script:WelPasso - 1) } })
if (-not $script:Cfg.Bemvindo) { $tbWelNome.Text = Get-Apelido; Set-WelPasso 1; $ovWelcome.Visibility = 'Visible' }
if ($script:Cfg.PontoAoAbrir) {
    $script:Cfg.PontoAoAbrir = $false; Save-Cfg
    try { $btnCriarPonto.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } catch {}
}
# Novidades: aparece uma vez depois de atualizar, com as notas desta versão (NOVIDADES.txt)
function Get-NovidadesVersao([string]$ver) {
    $arq = Join-Path $OdinDir 'NOVIDADES.txt'; if (-not (Test-Path -LiteralPath $arq)) { return @() }
    $itens = New-Object System.Collections.ArrayList; $dentro = $false
    foreach ($l in @(Get-Content -LiteralPath $arq -Encoding UTF8)) {
        if ($l -match '^ROdin (\d+\.\d+\.\d+)') { if ($dentro) { break }; $dentro = ($matches[1] -eq $ver); continue }
        if ($dentro -and $l -match '^\s*-\s*(.+)$') { [void]$itens.Add($matches[1].Trim()) }
    }
    , $itens
}
function Show-Novidades {
    $itens = Get-NovidadesVersao $OdinVersion
    if (-not $itens.Count) { return $false }
    $tNovTit.Text = "ROdin $OdinVersion"; $spNov.Children.Clear()
    foreach ($i in $itens) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,8'
        $p = New-Object Windows.Controls.Border; $p.Width = 6; $p.Height = 6; $p.CornerRadius = 3; $p.Background = Brush $AccentHex; $p.Margin = '2,7,12,0'; $p.VerticalAlignment = 'Top'
        [Windows.Controls.DockPanel]::SetDock($p, 'Left'); [void]$dp.Children.Add($p)
        $t = New-Object Windows.Controls.TextBlock; $t.Text = $i; $t.TextWrapping = 'Wrap'; [void]$dp.Children.Add($t)
        [void]$spNov.Children.Add($dp)
    }
    $ovNovidades.Visibility = 'Visible'; $true
}
$btnNovOk.Add_Click({ $ovNovidades.Visibility = 'Collapsed'; $script:Cfg.UltVersaoVista = $OdinVersion; Save-Cfg })
$btnNovTudo.Add_Click({ try { Start-Process notepad.exe "`"$(Join-Path $OdinDir 'NOVIDADES.txt')`"" } catch {} })
if ($script:Cfg.Bemvindo -and "$($script:Cfg.UltVersaoVista)" -ne $OdinVersion -and -not $Bandeja) {
    if (-not (Show-Novidades)) { $script:Cfg.UltVersaoVista = $OdinVersion; Save-Cfg }
}

# Atualização pelo GitHub Releases
$chkUpd.IsChecked = [bool]$script:Cfg.AutoUpdate
$chkUpd.Add_Click({ $script:Cfg.AutoUpdate = [bool]$chkUpd.IsChecked; Save-Cfg })
$jobUpdate = {
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $r = Invoke-RestMethod "https://api.github.com/repos/$($Arg.Repo)/releases/latest" -Headers @{ 'User-Agent' = 'Odin'; 'Accept' = 'application/vnd.github+json' } -UseBasicParsing
    $ver = ("$($r.tag_name)" -replace '^[vV]', '')
    $asset = @($r.assets | Where-Object { $_.name -like '*.zip' }) + @($r.assets | Where-Object { $_.name -like '*.exe' }) | Select-Object -First 1
    # impressão digital: nome novo (.sha256.txt) primeiro; o .sha256 antigo fica de reserva
    $sha = @($r.assets | Where-Object { $_.name -eq "$($asset.name).sha256.txt" }) + @($r.assets | Where-Object { $_.name -eq "$($asset.name).sha256" }) | Select-Object -First 1
    Send 'Update' @{ Ver = $ver; Url = "$($asset.browser_download_url)"; Sha = "$($sha.browser_download_url)"; Page = "$($r.html_url)"; Notes = "$($r.body)"; Manual = $Arg.Manual }
  } catch { if ($Arg.Manual) { throw } }   # sem internet: tenta de novo na próxima hora, em silêncio
}
function Check-Update([bool]$manual) {
    if (-not $RepoOk) { if ($manual) { Log 'Atualizações: o repositório do GitHub ainda não foi configurado ($OdinRepo no início do Odin.ps1).' }; return }
    if ($manual) { $tUpd.Text = 'Procurando atualizações...' }
    $script:UpdUltima = Get-Date
    Start-Task 'Procurar atualizações' $jobUpdate @{ Repo = $OdinRepo; Manual = $manual }
}
function Test-Newer($a, $b) { try { return ([version]$a -gt [version]$b) } catch { return $false } }
$script:UpdInfo = $null
$btnUpd.Add_Click({ Check-Update $true })
$btnUpdNow.Add_Click({ Install-UpdInfo })
$btnUpdBanner.Add_Click({ Install-UpdInfo })
$btnUpdNotes.Add_Click({
    if (-not $script:UpdInfo) { return }
    if ($script:UpdInfo.Local) {
        $nt = if ($script:UpdInfo.Notes) { $script:UpdInfo.Notes } else { 'Esta versão não trouxe a lista de novidades.' }
        if (Confirm "$nt" -Titulo "Novidades da versão $($script:UpdInfo.Ver)" -Botao 'Instalar e reabrir') { Install-UpdInfo -SemPerguntar }
    } elseif ($script:UpdInfo.Page) { Start-Process $script:UpdInfo.Page }
})
$btnUpdFechar.Add_Click({ $bdUpdate.Visibility = 'Collapsed'; if ($script:UpdInfo) { $script:UpdIgnorada = "$($script:UpdInfo.Ver)|$($script:UpdInfo.File)" } })
$btnUpdArquivo.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog; $dlg.Filter = 'Pacote do ROdin (*.zip)|*.zip'; $dlg.Title = 'Escolha o Odin.zip da versão nova'
    try { $dlg.InitialDirectory = Get-PastaDownloads } catch {}
    if (-not $dlg.ShowDialog($win)) { return }
    $vz = Get-ZipVersao $dlg.FileName
    if (-not $vz) { Show-Aviso 'Esse arquivo não é um pacote do ROdin (não tem o Odin.ps1 dentro).' 'Instalar de um arquivo'; return }
    if (-not (Test-Newer $vz.Ver $OdinVersion)) {
        if (-not (Confirm "Esse pacote é a versão $($vz.Ver) e você já tem a $OdinVersion. Instalar mesmo assim?" -Titulo 'Instalar de um arquivo' -Botao 'Instalar')) { return }
    }
    $btnUpdArquivo.IsEnabled = $false
    Start-Task 'Conferir pacote do ROdin' $jobConferirPacote @{ File = $dlg.FileName; Ver = $vz.Ver; Notes = $vz.Notes; Ch = ''; Origem = 'arq'; Repo = $OdinRepo; Fun = $script:PacoteFuncoes.ToString() }
})
$btnUpdVoltar.Add_Click({ Restore-VersaoAnterior })
# ---------------------------------------------------------------- Atualização sem zip (Downloads / arquivo) e versão anterior guardada
$script:UpdBak = Join-Path $DataDir 'versao-anterior'
$script:UpdScript = Join-Path $DataDir 'atualizar.ps1'
# Roda depois que o ROdin fecha: guarda os arquivos que vão ser trocados, copia os novos e abre o ROdin de novo.
# Se der erro no meio, devolve os arquivos antigos. No modo 'voltar', devolve a versão guardada.
$script:UpdScriptTxt = @'
param([string]$Modo, [string]$Src, [string]$App, [string]$Bak, [string]$Zip, [int]$Pid0, [string]$VerNova, [string]$VerAntiga, [string]$Res)
$ErrorActionPreference = 'Stop'
$log = Join-Path (Split-Path $Bak) 'atualizacao.log'
function L($t) { try { Add-Content -Path $log -Value ("[{0:dd/MM HH:mm:ss}] {1}" -f (Get-Date), $t) -Encoding UTF8 } catch {} }
try { if ($Pid0) { Wait-Process -Id $Pid0 -Timeout 40 -EA SilentlyContinue } } catch {}
Start-Sleep -Milliseconds 800
$ok = $true; $msg = ''
# caminhos completos (o TEMP pode vir com nome curto, tipo RENNAN~1, e isso quebraria as contas de pasta)
try { if ($Src) { $Src = (Get-Item -LiteralPath $Src).FullName.TrimEnd('\') } } catch {}
try { if (Test-Path -LiteralPath $Bak) { $Bak = (Get-Item -LiteralPath $Bak).FullName.TrimEnd('\') } } catch {}
if ($Modo -eq 'voltar') {
    try {
        $info = Get-Content (Join-Path $Bak 'anterior.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        $base = Join-Path $Bak 'arquivos'
        foreach ($fl in @(Get-ChildItem -LiteralPath $base -Recurse -File)) {
            $rel = $fl.FullName.Substring($base.Length).TrimStart('\'); $d = Join-Path $App $rel
            New-Item -ItemType Directory -Path (Split-Path $d) -Force | Out-Null; Copy-Item -LiteralPath $fl.FullName -Destination $d -Force
        }
        # arquivos que só existem na versão nova saem junto
        foreach ($n in @($info.Novos)) { if ($n -and $n -notmatch '(^|[\\/])\.\.([\\/]|$)' -and -not [IO.Path]::IsPathRooted($n)) { Remove-Item -LiteralPath (Join-Path $App $n) -Force -EA SilentlyContinue } }
        Remove-Item -LiteralPath $Bak -Recurse -Force -EA SilentlyContinue
        $msg = "voltou|$($info.Versao)"; L "Voltou para a versão $($info.Versao)."
    } catch { $ok = $false; $msg = "erro-voltar|$($_.Exception.Message)"; L "Erro ao voltar: $($_.Exception.Message)" }
} else {
    $copiados = New-Object System.Collections.ArrayList; $novos = @()
    function Igual($a, $b) { try { (Get-FileHash -LiteralPath $a).Hash -eq (Get-FileHash -LiteralPath $b).Hash } catch { $x = Get-Item -LiteralPath $a; $y = Get-Item -LiteralPath $b; $x.Length -eq $y.Length -and $x.LastWriteTimeUtc -eq $y.LastWriteTimeUtc } }
    try {
        if (Test-Path -LiteralPath $Bak) { Remove-Item -LiteralPath $Bak -Recurse -Force }
        $base = Join-Path $Bak 'arquivos'; New-Item -ItemType Directory -Path $base -Force | Out-Null
        $lista = @(Get-ChildItem -LiteralPath $Src -Recurse -File | ForEach-Object { $_.FullName.Substring($Src.Length).TrimStart('\') })
        $novos = @($lista | Where-Object { -not (Test-Path -LiteralPath (Join-Path $App $_)) })
        foreach ($rel in $lista) {
            $d = Join-Path $App $rel
            if (Test-Path -LiteralPath $d) { $b = Join-Path $base $rel; New-Item -ItemType Directory -Path (Split-Path $b) -Force | Out-Null; Copy-Item -LiteralPath $d -Destination $b -Force }
        }
        @{ Versao = $VerAntiga; Nova = $VerNova; Data = (Get-Date).ToString('dd/MM/yyyy HH:mm'); Pasta = $App; Novos = @($novos) } | ConvertTo-Json | Set-Content (Join-Path $Bak 'anterior.json') -Encoding UTF8
        $bat = "@echo off`r`necho Voltando o ROdin para a versao $VerAntiga...`r`npowershell -NoProfile -ExecutionPolicy Bypass -File ""$(Join-Path (Split-Path $Bak) 'atualizar.ps1')"" -Modo voltar -App ""$App"" -Bak ""$Bak"" -Res ""$Res""`r`n"
        Set-Content -Path (Join-Path $Bak 'Voltar para a versao anterior.bat') -Value $bat -Encoding ASCII
        foreach ($rel in $lista) {
            $d = Join-Path $App $rel; [void]$copiados.Add($rel)   # antes de copiar: um arquivo cortado no meio também precisa voltar
            New-Item -ItemType Directory -Path (Split-Path $d) -Force | Out-Null; Copy-Item -LiteralPath (Join-Path $Src $rel) -Destination $d -Force
        }
        $msg = "ok|$VerNova"; L "Atualizado de $VerAntiga para $VerNova ($($lista.Count) arquivos)."
    } catch {
        $ok = $false; $erro = $_.Exception.Message; L "Erro ao atualizar: $erro. Devolvendo os arquivos antigos."
        $faltou = @()
        # primeiro saem os arquivos novos (abre espaço se o disco encheu), depois voltam os antigos
        foreach ($rel in @($copiados | Where-Object { $novos -contains $_ })) { try { $d = Join-Path $App $rel; if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Force } } catch { L "Não apaguei $rel`: $($_.Exception.Message)" } }
        foreach ($rel in @($copiados | Where-Object { $novos -notcontains $_ })) { try { $b = Join-Path (Join-Path $Bak 'arquivos') $rel; $d = Join-Path $App $rel; if (-not (Test-Path -LiteralPath $d) -or -not (Igual $b $d)) { Copy-Item -LiteralPath $b -Destination $d -Force } } catch { $faltou += $rel; L "Não devolvi $rel`: $($_.Exception.Message)" } }
        $msg = if ($faltou.Count) { "erro-parcial|$erro Arquivos que não voltaram: $($faltou -join ', ')" } else { "erro|$erro" }
    }
    if ($ok -and $Zip -and (Test-Path -LiteralPath $Zip)) { Remove-Item -LiteralPath $Zip -Force -EA SilentlyContinue }
    try { Remove-Item -LiteralPath (Split-Path $Src) -Recurse -Force -EA SilentlyContinue } catch {}
}
try { Set-Content -Path $Res -Value $msg -Encoding UTF8 } catch {}
Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$(Join-Path $App 'Odin.ps1')`""
'@
$script:UpdRes = Join-Path $DataDir 'atualizacao-resultado.txt'
# ---------------------------------------------------------------- Pacote oficial (1.2.26): só instala sem alerta o que bate com o publicado no GitHub
# A preparação é feita dentro da pasta de dados travada: outro programa não consegue trocar os arquivos entre a conferência e a instalação.
$script:UpdDir = Join-Path $DataDir 'atualizar'
$script:PacoteFuncoes = {
# >>> pacote-oficial
function Get-HashOficial([string]$Repo, [string]$Ver, $Cab = @{}) {
    # impressão digital do ROdin.zip publicado; '' quando essa versão não existe no GitHub. Sem internet, dá erro
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $h = @{ 'User-Agent' = 'ROdin' }; foreach ($k in $Cab.Keys) { $h[$k] = $Cab[$k] }
    if ($Ver -notmatch '^\d+(\.\d+){1,3}$') { return '' }
    try { $r = Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/tags/v$Ver" -Headers $h -TimeoutSec 30 }
    catch { if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { return '' }; throw }
    $a = @($r.assets | Where-Object { $_.name -eq 'ROdin.zip' })[0]
    if ("$($a.digest)" -match '^sha256:([0-9a-fA-F]{64})$') { return $matches[1].ToLower() }
    $s = @($r.assets | Where-Object { $_.name -in 'ROdin.zip.sha256.txt', 'ROdin.zip.sha256' })[0]; if (-not $s) { return '' }
    $wc = New-Object Net.WebClient; $wc.Headers['User-Agent'] = 'ROdin'; $t = [Text.Encoding]::UTF8.GetString($wc.DownloadData([string]$s.browser_download_url)).Trim([char]0xFEFF, ' ', "`r", "`n")
    if ($t -match '^([0-9a-fA-F]{64})') { $matches[1].ToLower() } else { '' }
}
function Test-PacoteOficial([string]$Arquivo, [string]$Repo, [string]$Ver, $Cab = @{}) {
    # R: sim (igual ao publicado), nao (diferente ou versão que não existe), sem (não deu para conferir)
    $m = (Get-FileHash -LiteralPath $Arquivo -Algorithm SHA256 -EA Stop).Hash.ToLower()
    try { $o = Get-HashOficial $Repo $Ver $Cab; @{ Hash = $m; R = $(if ($o -and $o -eq $m) { 'sim' } else { 'nao' }) } } catch { @{ Hash = $m; R = 'sem'; Erro = $_.Exception.Message } }
}
# >>> pacote-oficial-fim
}
try { if (Test-Path -LiteralPath $script:UpdDir) { Remove-Item -LiteralPath $script:UpdDir -Recurse -Force -EA Stop } } catch {}   # sobras da atualização anterior
function Test-UpdPastaSegura {
    if ($script:Portatil -or $script:DadosTravados) { return $true }
    Show-Aviso "Não atualizei: a pasta de dados do ROdin ($DataDir) não está protegida, e um programa comum poderia trocar os arquivos da atualização.`n`nBaixe o ROdin-Setup na página oficial e instale por cima." 'Atualização'; $false
}
$jobConferirPacote = {
    . ([scriptblock]::Create($Arg.Fun)); $r = @{ R = 'sem'; Hash = '' }
    try { $r = Test-PacoteOficial $Arg.File $Arg.Repo $Arg.Ver } catch { $r = @{ R = 'sem'; Hash = ''; Erro = $_.Exception.Message } }
    Send 'UpdPacote' @{ File = $Arg.File; Ver = $Arg.Ver; Notes = $Arg.Notes; Ch = $Arg.Ch; Origem = $Arg.Origem; R = $r.R; Hash = $r.Hash }
}
function Ask-PacoteNaoOficial($v) {
    $j = New-JanelaRodin 540 $(if ($v.R -eq 'nao') { 'Este pacote não é oficial' } else { 'Não consegui conferir este pacote' }) (Split-Path $v.File -Leaf) $null
    $m = if ($v.R -eq 'nao') { "Ele diz ser a versão $($v.Ver), mas é diferente do que foi publicado no GitHub do ROdin." } else { "Não deu para comparar com o GitHub do ROdin (sem internet ou o site não respondeu). Ele diz ser a versão $($v.Ver)." }
    foreach ($t in @(@($m, '#C8C8D0', 14), @('O ROdin roda como administrador. Um pacote alterado teria acesso total ao seu PC.', '#F5B83D', 14), @('Só continue se foi você mesmo quem montou este arquivo.', '#9A9AA5', 13))) {
        $x = New-Object Windows.Controls.TextBlock; $x.Text = $t[0]; $x.TextWrapping = 'Wrap'; $x.Foreground = Brush $t[1]; $x.FontSize = $t[2]; $x.Margin = '0,0,0,12'; [void]$j.Corpo.Children.Add($x) }
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
    $bl = New-BotaoRodin 'Instalar mesmo assim' 'ghost'; $bl.Add_Click({ param($s) $script:PacRes = $true; [Windows.Window]::GetWindow($s).Close() })
    $bm = New-BotaoRodin 'Não instalar'; $bm.IsDefault = $true; $bm.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
    [void]$sp.Children.Add($bl); [void]$sp.Children.Add($bm); $j.Rodape.Child = $sp; $script:PacRes = $false; [void]$j.W.ShowDialog(); [bool]$script:PacRes
}
$Handlers['UpdPacote'] = { param($v)
    if ($v.Origem -eq 'arq') {
        $btnUpdArquivo.IsEnabled = $true
        if (-not $v.Hash) { Show-Aviso 'Não consegui ler o arquivo.' 'Instalar de um arquivo'; return }
        if ($v.R -ne 'sim' -and -not (Ask-PacoteNaoOficial $v)) { Log "Pacote $($v.File) não instalado (não é o publicado no GitHub)."; return }
        $script:UpdInfo = @{ Ver = $v.Ver; File = $v.File; Local = $true; Notes = $v.Notes; Apagar = $false; Hash = $v.Hash }; Install-UpdInfo -SemPerguntar; return
    }
    $script:UpdZipCache[$v.Ch] = @{ E = $v.R; T = (Get-Date) }
    if ($v.R -eq 'nao') { Log "Ignorei $($v.File): diz ser o ROdin $($v.Ver), mas não é o publicado no GitHub."; [void](Add-Aviso 'Pacote falso do ROdin em Downloads?' "$(Split-Path $v.File -Leaf) diz ser a versão $($v.Ver), mas não bate com o publicado no GitHub do ROdin. Não foi usado. Se não foi você quem fez, apague o arquivo."); return }
    if ($v.R -eq 'sim') { Show-UpdDownloads $v }
}

function Get-PastaDownloads {
    try {
        $p = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -EA Stop).'{374DE290-123F-4565-9164-39C4925E467B}'
        if ($p) { $p = [Environment]::ExpandEnvironmentVariables($p); if (Test-Path -LiteralPath $p) { return $p } }
    } catch {}
    Join-Path $env:USERPROFILE 'Downloads'
}
# Lê a versão (e as novidades) de dentro do zip sem extrair
function Get-ZipVersao([string]$zip) {
    try { Add-Type -AssemblyName System.IO.Compression.FileSystem -EA SilentlyContinue } catch {}
    $z = $null
    try {
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        $e = @($z.Entries | Where-Object { $_.FullName -match '(^|/)Odin\.ps1$' } | Sort-Object { $_.FullName.Length }) | Select-Object -First 1
        if (-not $e) { return $null }
        $sr = New-Object IO.StreamReader($e.Open()); $buf = New-Object char[] 6000; $n = $sr.Read($buf, 0, 6000); $sr.Close()
        $txt = [string]::new($buf, 0, $n)
        if ($txt -notmatch "\`$OdinVersion = '([0-9][0-9.]*)'") { return $null }
        $ver = $Matches[1]; $notes = $null
        $en = @($z.Entries | Where-Object { $_.FullName -match '(^|/)NOVIDADES\.txt$' }) | Select-Object -First 1
        if ($en) { $sr = New-Object IO.StreamReader($en.Open(), [Text.Encoding]::UTF8); $notes = $sr.ReadToEnd(); $sr.Close() }
        return @{ Ver = $ver; Notes = $notes }
    } catch { return $null } finally { if ($z) { $z.Dispose() } }
}
# Procura um Odin.zip mais novo na pasta Downloads (a cada 30 s, só arquivos dos últimos 14 dias)
$script:UpdZipCache = @{}
function Find-UpdDownloads {
    if ($script:UpdInfo -and $script:UpdInfo.Local -and $bdUpdate.Visibility -eq 'Visible') { return }
    $dl = Get-PastaDownloads; if (-not (Test-Path -LiteralPath $dl)) { return }
    $lim = (Get-Date).AddDays(-14)
    $zs = @(Get-ChildItem -LiteralPath $dl -Filter '*.zip' -File -EA SilentlyContinue | Where-Object { $_.LastWriteTime -gt $lim -and $_.Name -match 'odin' } | Sort-Object LastWriteTime -Descending | Select-Object -First 5)
    foreach ($z in $zs) {
        $ch = "$($z.FullName)|$($z.LastWriteTime.Ticks)"
        $e = $script:UpdZipCache[$ch]
        if ($e -and -not ($e.E -eq 'sem' -and ((Get-Date) - $e.T).TotalMinutes -gt 10)) { continue }   # já conferido; sem internet, tenta de novo depois
        $script:UpdZipCache[$ch] = @{ E = 'visto'; T = (Get-Date) }
        $vz = Get-ZipVersao $z.FullName; if (-not $vz -or -not (Test-Newer $vz.Ver $OdinVersion)) { continue }
        Start-Task 'Conferir pacote do ROdin' $jobConferirPacote @{ File = $z.FullName; Ver = $vz.Ver; Notes = $vz.Notes; Ch = $ch; Origem = 'dl'; Repo = $OdinRepo; Fun = $script:PacoteFuncoes.ToString() }
        return
    }
}
function Show-UpdDownloads($v) {
    if ($script:UpdIgnorada -eq "$($v.Ver)|$($v.File)" -or -not (Test-Path -LiteralPath $v.File)) { return }
    $script:UpdInfo = @{ Ver = $v.Ver; File = $v.File; Local = $true; Notes = $v.Notes; Apagar = $true; Hash = $v.Hash }
    $resumo = if ($v.Notes) { ' · ' + ((@("$($v.Notes)" -split "`r?`n" | Where-Object { $_ -match '^\s*[-•]' } | Select-Object -First 2 | ForEach-Object { ($_ -replace '^\s*[-•]\s*', '').Trim() }) -join ', ')) } else { '' }
    $nz = Split-Path $v.File -Leaf
    $rUpdBanner.Text = "  Nova versão do ROdin pronta: $($v.Ver). Encontrada em Downloads ($nz) e conferida com o GitHub$resumo"
    $bdUpdate.Visibility = 'Visible'; $btnUpdNow.Visibility = 'Visible'
    $tUpd.Text = "Versão $($v.Ver) pronta para instalar ($nz, em Downloads, conferida)."; Update-UpdCartao
    Update-UpdAtalhos; Send-UpdAviso
}
function Update-UpdCartao {
    try {
        $rUpdVer.Text = $OdinVersion
        $rUpdVerSit.Text = if ($script:UpdInfo -and (Test-Newer $script:UpdInfo.Ver $OdinVersion)) { "  ● $($script:UpdInfo.Ver) pronta" } else { '  ● em dia' }
        $rUpdVerSit.Foreground = if ($script:UpdInfo -and (Test-Newer $script:UpdInfo.Ver $OdinVersion)) { Brush '#FCE100' } else { Brush '#86EFAC' }
        $tUpdOnde.Text = 'Downloads'; $tUpdOnde.ToolTip = Get-PastaDownloads
        $aj = Join-Path $script:UpdBak 'anterior.json'
        if (Test-Path -LiteralPath $aj) {
            $an = Get-Content $aj -Raw -Encoding UTF8 | ConvertFrom-Json
            $tUpdAnt.Text = "$($an.Versao)"; $tUpdAntData.Text = "guardada em $($an.Data)"
            $btnUpdVoltar.Content = "Voltar para a $($an.Versao)"; $btnUpdVoltar.Visibility = 'Visible'
        } else { $tUpdAnt.Text = 'nenhuma ainda'; $tUpdAntData.Text = 'é guardada na próxima atualização'; $btnUpdVoltar.Visibility = 'Collapsed' }
    } catch {}
}
# Prepara o pacote (extrai e confere) e entrega para o atualizar.ps1, que roda com o ROdin fechado
function Start-AtualizacaoZip([string]$zip, [string]$verNova, [bool]$apagarZip, [string]$tmpDir, [string]$hash) {
    if (-not (Test-UpdPastaSegura)) { return }
    try {
        $tmp = if ($tmpDir) { $tmpDir } else { Join-Path $script:UpdDir ([guid]::NewGuid().ToString('N')) }
        $x = Join-Path $tmp 'x'; New-Item -ItemType Directory -Path $x -Force | Out-Null
        # copia para a pasta protegida e confere a cópia: é ela que será instalada
        $zc = if ($tmpDir) { $zip } else { $c0 = Join-Path $tmp 'pacote.zip'; Copy-Item -LiteralPath $zip -Destination $c0 -Force -EA Stop; $c0 }
        if (-not $hash -or (Get-FileHash -LiteralPath $zc -Algorithm SHA256 -EA Stop).Hash -ne $hash) { Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue; Show-Aviso 'O pacote mudou depois de conferido. Por segurança, nada foi instalado.' 'Atualização'; return }
        Expand-Archive -LiteralPath $zc -DestinationPath $x -Force
        $src = $x; if (-not (Test-Path (Join-Path $x 'Odin.ps1'))) { $sub = Get-ChildItem $x -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'Odin.ps1') } | Select-Object -First 1; if ($sub) { $src = $sub.FullName } }
        if (-not (Test-Path (Join-Path $src 'Odin.ps1'))) { Show-Aviso 'O pacote da atualização não tem o Odin.ps1. Nada foi mudado.' 'Atualização'; return }
        Set-Content -Path $script:UpdScript -Value $script:UpdScriptTxt -Encoding UTF8
        Remove-Item -LiteralPath $script:UpdRes -Force -EA SilentlyContinue
        $app = Split-Path $PSCommandPath
        if (-not $verNova) { $verNova = 'nova' }
        # argumento vazio ("") quebra o -File do PowerShell 5.1, então o -Zip só vai quando é para apagar o zip
        $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($script:UpdScript)`" -Modo atualizar -Src `"$src`" -App `"$app`" -Bak `"$($script:UpdBak)`" -Pid0 $PID -VerNova `"$verNova`" -VerAntiga `"$OdinVersion`" -Res `"$($script:UpdRes)`""
        if ($apagarZip) { $a += " -Zip `"$zip`"" }
        Log "Atualizando o ROdin para a versão $verNova. Ele vai fechar e abrir de novo sozinho."
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $a
        $script:SairDeVez = $true; $win.Close()
    } catch { Write-ErroTela 'Atualização' $_; Show-Aviso "Não consegui preparar a atualização: $($_.Exception.Message)`nNada foi mudado." 'Atualização' }
}
function Install-UpdInfo([switch]$SemPerguntar) {
    $u = $script:UpdInfo; if (-not $u) { return }
    if ($u.Local) {
        if (-not (Test-Path -LiteralPath $u.File)) { Show-Aviso 'O arquivo da atualização não está mais lá.' 'Atualização'; $bdUpdate.Visibility = 'Collapsed'; $script:UpdInfo = $null; return }
        if (-not $SemPerguntar -and -not (Confirm "Instalar a versão $($u.Ver) agora? O ROdin fecha, guarda a versão atual ($OdinVersion) e abre de novo sozinho." -Titulo 'Atualizar o ROdin' -Botao 'Instalar e reabrir')) { return }
        Start-AtualizacaoZip $u.File $u.Ver ([bool]$u.Apagar) $null ([string]$u.Hash)
    } else { Install-Update $u.Url $u.Sha -SemPerguntar:$SemPerguntar }
}
function Restore-VersaoAnterior {
    $aj = Join-Path $script:UpdBak 'anterior.json'; if (-not (Test-Path -LiteralPath $aj)) { return }
    $an = Get-Content $aj -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not (Confirm "Voltar para a versão $($an.Versao)? O ROdin fecha, devolve os arquivos dessa versão e abre de novo. Suas configurações continuam." -Titulo 'Voltar para a versão anterior' -Botao 'Voltar')) { return }
    Set-Content -Path $script:UpdScript -Value $script:UpdScriptTxt -Encoding UTF8
    $app = Split-Path $PSCommandPath
    $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($script:UpdScript)`" -Modo voltar -App `"$app`" -Bak `"$($script:UpdBak)`" -Pid0 $PID -Res `"$($script:UpdRes)`""
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $a
    $script:SairDeVez = $true; $win.Close()
}
# Resultado da última atualização (o atualizar.ps1 deixa um recado e o ROdin mostra ao abrir)
function Show-ResultadoAtualizacao {
    if (-not (Test-Path -LiteralPath $script:UpdRes)) { return }
    try {
        $r = ("$(Get-Content $script:UpdRes -Raw -Encoding UTF8)").Trim(); Remove-Item -LiteralPath $script:UpdRes -Force -EA SilentlyContinue
        $p = $r -split '\|', 2
        switch ($p[0]) {
            'ok'           { Log "ROdin atualizado para a versão $OdinVersion. A versão anterior ficou guardada (Configurações > Sobre)."; Notify 'ROdin atualizado' "Agora você está na versão $OdinVersion." }
            'voltou'       { Log "ROdin voltou para a versão $OdinVersion." ; Notify 'ROdin' "Voltou para a versão $OdinVersion." }
            'erro'         { Show-Aviso "A atualização não deu certo e o ROdin continuou na versão $OdinVersion.`nMotivo: $($p[1])" 'Atualização' }
            'erro-parcial' { Show-Aviso "A atualização falhou no meio e alguns arquivos não voltaram para a versão $OdinVersion. Baixe o instalador na página oficial e instale por cima: suas configurações continuam.`nMotivo: $($p[1])" 'Atualização' }
            'erro-voltar'  { Show-Aviso "Não consegui voltar para a versão anterior.`nMotivo: $($p[1])" 'Atualização' }
        }
    } catch {}
}
$script:UpdTimer = New-Object Windows.Threading.DispatcherTimer; $script:UpdTimer.Interval = [TimeSpan]::FromSeconds(30)
$script:UpdTimer.Add_Tick({ try { Find-UpdDownloads } catch {} })

function Install-Update($url, $sha, [switch]$SemPerguntar) {
    if (-not $url) { Log 'Esta versão não tem arquivo para download; abra a página da versão.'; return }
    if (-not $SemPerguntar -and -not (Confirm "Baixar e instalar a versão $($script:UpdInfo.Ver) agora? O ROdin vai fechar e abrir de novo sozinho." -Titulo 'Atualizar o ROdin' -Botao 'Atualizar agora')) { return }
    if (-not (Test-UpdPastaSegura)) { return }
    Start-Task 'Baixar atualização' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $tmp = Join-Path $Arg.Dir ([guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        $file = Join-Path $tmp ([Uri]$Arg.Url).Segments[-1]
        Invoke-WebRequest $Arg.Url -OutFile $file -UseBasicParsing
        # confere a "impressão digital" (SHA-256) publicada junto na versão: se não bater, não instala
        # baixa como arquivo e lê o texto: o GitHub entrega o .sha256 como binário e o PowerShell 5.1 devolvia bytes em vez do texto
        $esperado = ''
        try {
            $shaArq = Join-Path $tmp 'impressao-digital.txt'
            if (-not $Arg.Sha) { throw 'sem impressão digital' }; Invoke-WebRequest $Arg.Sha -OutFile $shaArq -UseBasicParsing
            $esperado = ([IO.File]::ReadAllText($shaArq).Trim() -split '\s+')[0].ToUpper()
            if ($esperado -notmatch '^[0-9A-F]{64}$') { $esperado = '' }
        } catch {}
        $obtido = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToUpper()
        if (-not $esperado -or $esperado -ne $obtido) {
            Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue
            Send 'UpdateErro' $(if ($esperado) { "O arquivo baixado não bate com a impressão digital publicada (SHA-256). Por segurança, a atualização não foi instalada. Tente de novo mais tarde." } else { "Não consegui ler a impressão digital (SHA-256) da versão. Por segurança, a atualização não foi instalada. Tente de novo mais tarde." })
            return
        }
        Log "Atualização conferida (SHA-256 ok)."
        Send 'UpdateReady' @{ File = $file; Dir = $tmp; Hash = $obtido }
    } @{ Url = $url; Sha = $sha; Dir = $script:UpdDir }
}
$Handlers['UpdateErro'] = { param($v) Log "Atualização: $v"; Show-Aviso $v 'Atualização do ROdin' }
function Apply-Update($v) {
    if ($v.File -like '*.zip') { Start-AtualizacaoZip $v.File $(if ($script:UpdInfo) { "$($script:UpdInfo.Ver)" } else { '' }) $false $v.Dir ([string]$v.Hash); return }
    Log 'Esta versão não tem o ROdin.zip; baixe pela página da versão.'; return
}

# Reportar problema
$btnReport.Add_Click({
    try {
        $d = Join-Path ([Environment]::GetFolderPath('Desktop')) ("ROdin-problema-{0:yyyyMMdd-HHmm}" -f (Get-Date))
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        if (Test-Path $LogFile) { Get-Content $LogFile -Tail 400 -Encoding UTF8 | Set-Content (Join-Path $d 'log.txt') -Encoding UTF8 }
        Save-ErrosMudos; foreach ($ax in 'erros.txt', 'diagnostico.txt') { $ap = Join-Path $DataDir $ax; if (Test-Path -LiteralPath $ap) { Get-Content -LiteralPath $ap -Tail 600 -Encoding UTF8 | Set-Content (Join-Path $d $ax) -Encoding UTF8 } }
        $os = Get-CimInstance Win32_OperatingSystem; $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
        $info = @(
            "ROdin $OdinVersion", "Windows: $($os.Caption) $($cv.DisplayVersion) (build $($cv.CurrentBuild).$($cv.UBR))", "PowerShell: $($PSVersionTable.PSVersion)",
            "CPU: $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)", "GPU: $((Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' / ')",
            "RAM: $(Fmt (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory)", "Notebook: $([bool](Get-CimInstance Win32_Battery -EA SilentlyContinue))",
            "Recursos avançados: $(if ($NativeErr) { 'ERRO - ' + $NativeErr } else { 'ok' })", "Idioma: $([Globalization.CultureInfo]::CurrentCulture.Name)"
        )
        $info | Set-Content (Join-Path $d 'sistema.txt') -Encoding UTF8
        $zip = "$d.zip"; Compress-Archive -Path "$d\*" -DestinationPath $zip -Force; Remove-Item $d -Recurse -Force
        Start-Process explorer.exe "/select,`"$zip`""
        if ($RepoOk) {
            $body = "**O que aconteceu:**`n(descreva aqui e anexe o arquivo $(Split-Path $zip -Leaf), que está na sua Área de Trabalho)`n`n" + (($info | ForEach-Object { "- $_" }) -join "`n")
            Start-Process ("https://github.com/$OdinRepo/issues/new?title=" + [Uri]::EscapeDataString('Problema: ') + '&body=' + [Uri]::EscapeDataString($body))
        }
        Log "Relatório de problema salvo em $zip"
    } catch { Log "Erro ao gerar o relatório: $($_.Exception.Message)" }
})
$tSobre.Text = "ROdin $OdinVersion  ·  central do PC, celular e TV`nPasta do programa: $(Split-Path $PSCommandPath)`nDados: $DataDir" + $(if ($RepoOk) { "`nProjeto: github.com/$OdinRepo" } else { '' }) + "`nSe mudar a pasta do ROdin de lugar, ligue de novo as opções automáticas."
if ($script:Cfg.TvIp) { $txtTvIp.Text = $script:Cfg.TvIp }
Show-TvUsadas; Show-CelSalvos
. (Join-Path $OdinDir 'modulos\AvisoAtualizacao.ps1')
. (Join-Path $OdinDir 'modulos\Analise.ps1')
. (Join-Path $OdinDir 'modulos\Relogio.ps1')
. (Join-Path $OdinDir 'modulos\Apk.ps1')
. (Join-Path $OdinDir 'modulos\Loadouts.ps1')
Add-Montar 'atualizacao' { if ($RepoOk -and $script:Cfg.AutoUpdate) { Check-Update $false } }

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
        $script:TvInfo = if ($v.Serial) { @{ Nome = "$($v.Nome)"; And = "$($v.And)"; Ip = "$($v.Serial)" } } else { $null }; try { Update-TvDevCard } catch {} }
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

# ================================================================= DISCOS
$script:OdinPath = $PSCommandPath
# Funções usadas dentro das tarefas em segundo plano (cada tarefa roda num runspace separado)
$DiscoLib = @'
# identidade do disco: o número e a letra podem passar para outro aparelho enquanto a confirmação está aberta
function Get-DiscoId($d) { if (-not $d) { return '' }; (@($d.UniqueId, $d.SerialNumber, $d.Size, $d.FriendlyName) | ForEach-Object { "$_".Trim() }) -join '|' }
function Get-DiscosOdin([string]$odinPath) {
    $winL = $env:SystemDrive.Substring(0, 1).ToUpper()
    $odinL = @($odinPath, $env:ProgramData) | Where-Object { $_ } | ForEach-Object { ([string]$_).Substring(0, 1).ToUpper() }
    $pag = @(Get-CimInstance Win32_PageFileUsage -EA SilentlyContinue | ForEach-Object { $_.Name.Substring(0, 1).ToUpper() })
    $fis = @(Get-PhysicalDisk -EA SilentlyContinue)
    foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and ([string]$_.DriveType -in 'Fixed', 'Removable') } | Sort-Object DriveLetter)) {
        $l = ([string]$v.DriveLetter).ToUpper()
        $p = Get-Partition -DriveLetter $l -EA SilentlyContinue
        $d = if ($p) { $p | Get-Disk -EA SilentlyContinue }
        $f = if ($d) { $fis | Where-Object { $_.DeviceId -eq [string]$d.Number } | Select-Object -First 1 }
        $motivo = if ($l -eq $winL) { 'Disco do Windows' }
                  elseif ($p.IsSystem -or $p.IsBoot) { 'Partição de sistema' }
                  elseif ($odinL -contains $l) { 'O ROdin está neste disco' }
                  elseif ($pag -contains $l) { 'Arquivo de paginação' }
                  else { '' }
        $midia = if ($f -and "$($f.MediaType)" -notin '', 'Unspecified') { " $($f.MediaType)" } else { '' }
        [pscustomobject]@{
            Unidade = "${l}:"; Letra = $l; Rotulo = [string]$v.FileSystemLabel
            Nome = if ($v.FileSystemLabel) { $v.FileSystemLabel } elseif ("$($v.DriveType)" -eq 'Removable') { 'Removível' } else { 'Disco local' }
            Modelo = if ($d) { [string]$d.FriendlyName } else { '' }; Disco = if ($d) { [int]$d.Number } else { -1 }
            Conexao = if ($d) { "$($d.BusType)$midia" } else { '' }; Sistema = [string]$v.FileSystem
            Tamanho = Fmt $v.Size; Livre = Fmt $v.SizeRemaining; Usado = Fmt ($v.Size - $v.SizeRemaining)
            Uso = if ($v.Size) { '{0:N0}%' -f (100 * ($v.Size - $v.SizeRemaining) / $v.Size) } else { '' }
            UsoPct = if ($v.Size) { [double](100 * ($v.Size - $v.SizeRemaining) / $v.Size) } else { 0 }; Removivel = ("$($v.DriveType)" -eq 'Removable' -or "$($d.BusType)" -eq 'USB')
            Ident = "$($v.UniqueId)|$(Get-DiscoId $d)"
            Protecao = if ($motivo) { "Bloqueado: $motivo" } else { '' }; Protegido = [bool]$motivo
        }
    }
}
'@
$jobDiscos = [scriptblock]::Create($DiscoLib + "`nSend 'Discos' @(Get-DiscosOdin `$Arg)")
$jobSmart = {
    $f = Get-PhysicalDisk -EA SilentlyContinue | Where-Object { $_.DeviceId -eq [string]$Arg } | Select-Object -First 1
    if (-not $f) { Send 'Smart' @{ Erro = 'Não foi possível ler este disco.'; Disco = $Arg }; return }
    $c = $f | Get-StorageReliabilityCounter -EA SilentlyContinue
    $parts = @(Get-Partition -DiskNumber ([int]$Arg) -EA SilentlyContinue | Sort-Object Offset | ForEach-Object {
        $n = if ($_.DriveLetter) { "$($_.DriveLetter):" } elseif ($_.Type -match 'System|EFI') { 'EFI' } elseif ($_.Type -match 'Recovery' -or $_.GptType -match 'de94bba4') { 'Recuperação' } elseif ($_.Type -match 'Reserved') { 'Reservada' } else { 'Sem letra' }
        @{ N = $n; S = [double]$_.Size } })
    $gb = $null; try { $sc = $null; if (-not $sc) { foreach ($p in "$env:ProgramFiles\smartmontools\bin\smartctl.exe") { if (Test-Path $p) { $sc = $p } } } else { $sc = $sc.Source }
        if ($sc) { $o = & $sc -A "/dev/pd$Arg" 2>&1 | Out-String; if ($o -match 'Data Units Written:\s+([\d,\.]+)') { $gb = [double]($matches[1] -replace '[,\.]', '') * 512000 } elseif ($o -match 'Total_LBAs_Written\s.*\s(\d+)\s*$') { $gb = [double]$matches[1] * 512 } } } catch {}
    Send 'Smart' @{ Modelo = "$($f.FriendlyName)"; Saude = "$($f.HealthStatus)"; Temp = $c.Temperature; TempMax = $c.TemperatureMax; Wear = $c.Wear
        Horas = $c.PowerOnHours; ErrL = $c.ReadErrorsTotal; ErrE = $c.WriteErrorsTotal; Firmware = "$($f.FirmwareVersion)"; Disco = $Arg; Parts = $parts; Gravado = $gb; Tam = [double]$f.Size }
}
$jobFormatar = [scriptblock]::Create($DiscoLib + @'

$a = $Arg
try {
    # Relê o estado agora: não confia no que estava na tela
    $u = Get-DiscosOdin $a.Odin | Where-Object Letra -eq $a.Letra
    if (-not $u) { throw "A unidade $($a.Letra): não foi encontrada." }
    if ($u.Protegido) { throw "$($a.Letra): está protegido ($($u.Protecao))." }
    if ($u.Ident -ne $a.Ident) { throw "a letra $($a.Letra): agora é de outro disco. Nada foi formatado. Atualize a lista e escolha de novo." }
    if ($a.Fs -notin 'NTFS', 'exFAT') { throw 'Sistema de arquivos inválido.' }
    $lim = if ($a.Fs -eq 'exFAT') { 11 } else { 32 }
    $rot = ($a.Rotulo -replace '[*?/\\|.,;:+=\[\]<>"'']', '').Trim(); if ($rot.Length -gt $lim) { $rot = $rot.Substring(0, $lim) }
    $prm = @{ DriveLetter = $a.Letra; FileSystem = $a.Fs; Confirm = $false; Force = $true; ErrorAction = 'Stop' }
    if ($rot) { $prm.NewFileSystemLabel = $rot }
    Format-Volume @prm | Out-Null
    Log "$($a.Letra): formatado em $($a.Fs)."
    Send 'Formatado' @{ Letra = $a.Letra; Fs = $a.Fs }
} catch { Send 'Formatado' @{ Letra = $a.Letra; Erro = $_.Exception.Message } }
'@)

function Load-Discos { $tDiscos.Text = 'Lendo as unidades...'; Start-Task 'Listar discos' $jobDiscos $script:OdinPath }
$btnDiscosAtualizar.Add_Click({ Load-Discos })
$lvDiscos.Add_SelectionChanged({
    $i = $lvDiscos.SelectedItem
    if (-not $i) { $btnFormatar.IsEnabled = $false; return }
    $btnFormatar.IsEnabled = -not $i.Protegido
    $btnFormatar.Content = if ($i.Protegido) { "$($i.Unidade) protegido" } else { "Formatar $($i.Unidade)" }
    $txtFormatoRotulo.Text = $i.Rotulo
})
$btnFormatar.Add_Click({
    $i = $lvDiscos.SelectedItem; if (-not $i) { Log 'Selecione uma unidade na lista.'; return }
    if ($i.Protegido) { Show-Aviso "$($i.Unidade) não pode ser formatado: $($i.Protecao)."; return }
    $fs = [string]$cbFormatoFs.SelectedItem.Tag
    $msg = "Tudo o que está em $($i.Unidade) ($($i.Nome)) será apagado: $($i.Usado) em uso no $($i.Modelo). O disco volta vazio em $fs.`n`nIsso não pode ser desfeito.`n`nPara confirmar, digite a letra $($i.Letra):"
    $r = Ask-Texto $msg "Formatar $($i.Unidade)?" '' -Perigo
    if ("$r".Trim().TrimEnd(':').ToUpper() -ne $i.Letra) { Log 'Formatação cancelada: a letra digitada não confere.'; return }
    $btnFormatar.IsEnabled = $false; $tDiscos.Text = "Formatando $($i.Unidade)... não feche o ROdin."
    Start-Task "Formatar $($i.Unidade)" $jobFormatar @{ Letra = $i.Letra; Fs = $fs; Rotulo = $txtFormatoRotulo.Text; Odin = $script:OdinPath; Ident = $i.Ident }
})
$Handlers['Jogos'] = { param($v) Invoke-Montar 'hw'; $script:Jogos = @($v | Where-Object { $_ }); try { Repair-ExeJogos } catch { Log "Conferir .exe dos jogos: $($_.Exception.Message)" }; Show-Jogos }
Add-Montar 'jogos' { Start-Task 'Procurar jogos' $jobJogos }
$script:SmartDados = @{}
$Handlers['Discos'] = { param($v)
    $lvDiscos.ItemsSource = @($v)
    $n = @($v | Where-Object Protegido).Count; $form = @($v | Where-Object { -not $_.Protegido })
    $tDiscos.Text = "$(@($v).Count) unidade(s) · $n protegida(s) contra formatação. Clique num cartão para selecionar."
    $tFmtResumo.Text = if ($form.Count) { "Pode ser formatado: $(($form | ForEach-Object { $_.Unidade }) -join ', '). Selecione o cartão e abra." } else { 'Recolhido: nenhuma unidade pode ser formatada agora (todas estão protegidas).' }
    $btnFmtAbrir.IsEnabled = [bool]$form.Count
    Show-DiscoCards
    foreach ($dn in @($v | Where-Object { $_.Disco -ge 0 } | ForEach-Object { $_.Disco } | Sort-Object -Unique)) { Start-Task 'Saúde do disco' $jobSmart $dn }
    Start-Task 'Procurar disco novo' ([scriptblock]::Create($DiscoLib + "`n" + { $raw = @(Get-Disk -EA SilentlyContinue | Where-Object { $_.PartitionStyle -eq 'RAW' }); Send 'DiscoNovo' @($raw | ForEach-Object { @{ N = [int]$_.Number; Nome = "$($_.FriendlyName)"; Tam = [double]$_.Size; Id = (Get-DiscoId $_) } }) }.ToString()))
}
# "RAW" quer dizer que o Windows não reconheceu a tabela de partições: pode ser um disco novo ou um disco com defeito e cheio de arquivos
$jobPrepararDisco = [scriptblock]::Create($DiscoLib + @'

try {
    $d = Get-Disk -Number $Arg.N -EA Stop
    if ((Get-DiscoId $d) -ne $Arg.Id) { throw 'agora há outro disco nesta posição. Atualize a lista e escolha de novo.' }
    if ("$($d.PartitionStyle)" -ne 'RAW' -or $d.IsSystem -or $d.IsBoot) { throw 'o disco já tem partições.' }
    Initialize-Disk -Number $Arg.N -PartitionStyle GPT -EA Stop
    New-Partition -DiskNumber $Arg.N -UseMaximumSize -AssignDriveLetter -EA Stop | Format-Volume -FileSystem NTFS -Confirm:$false -EA Stop | Out-Null; Log 'Disco pronto para usar.'
} catch { Log "Não foi possível preparar o disco: $($_.Exception.Message)" }
'@)
$Handlers['DiscoNovo'] = { param($v)
    $spDiscoNovo.Children.Clear()
    foreach ($d in @($v)) { if (-not $d) { continue }
        $bd = New-Object Windows.Controls.Border; $bd.Style = $win.FindResource('Card'); $dp = New-Object Windows.Controls.DockPanel
        $b = New-Object Windows.Controls.Button; $b.Content = 'Preparar disco'; $b.Tag = $d; [Windows.Controls.DockPanel]::SetDock($b, 'Right')
        $b.Add_Click({ param($s) $dd = $s.Tag
            $r = Ask-Texto "O Windows não reconhece nenhuma partição em $($dd.Nome) ($(Fmt $dd.Tam)). Isso é normal num disco novo.`n`nSe este disco já teve arquivos, cancele: ele pode estar com defeito, e preparar apaga o que ainda daria para recuperar.`n`nPara preparar mesmo assim, digite PREPARAR:" 'Preparar disco' '' -Perigo
            if ("$r".Trim().ToUpper() -ne 'PREPARAR') { Log 'Disco não preparado: a confirmação não foi digitada.'; return }
            Start-Task 'Preparar disco' $jobPrepararDisco @{ N = $dd.N; Id = $dd.Id } })
        [void]$dp.Children.Add($b)
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = "Disco sem partição reconhecida: $($d.Nome) · $(Fmt $d.Tam). Se for novo, prepare para usar. Se já teve arquivos, não prepare: ele pode estar com defeito."; $tx.TextWrapping = 'Wrap'; $tx.VerticalAlignment = 'Center'; [void]$dp.Children.Add($tx)
        $bd.Child = $dp; [void]$spDiscoNovo.Children.Add($bd) }
}
function Show-DiscoCards {
    $ugDiscos.Children.Clear()
    foreach ($u in @($lvDiscos.ItemsSource)) {
        $sel = ($lvDiscos.SelectedItem -eq $u)
        $bd = New-Object Windows.Controls.Border; $bd.Style = $win.FindResource('Card'); $bd.Margin = '0,0,12,12'; $bd.Cursor = 'Hand'; $bd.Tag = $u
        if ($sel) { $bd.BorderBrush = Brush $AccentHex; $bd.BorderThickness = 1.5 }
        $bd.Add_MouseLeftButtonUp({ param($s) $lvDiscos.SelectedItem = $s.Tag; Show-DiscoCards })
        $sp = New-Object Windows.Controls.StackPanel
        $hd = New-Object Windows.Controls.DockPanel
        $sm = $script:SmartDados["$($u.Disco)"]
        $badges = New-Object Windows.Controls.StackPanel; $badges.Orientation = 'Horizontal'; $badges.VerticalAlignment = 'Top'; [Windows.Controls.DockPanel]::SetDock($badges, 'Right')
        if ($sm) { $ok = $sm.Saude -eq 'Healthy' -and -not ($sm.Wear -ge 80); $bg1 = New-Object Windows.Controls.Border; $bg1.CornerRadius = 9; $bg1.Padding = '8,2'; $bg1.Margin = '0,0,6,0'; $bg1.Background = if ($ok) { Brush '#1F2F25' } else { Brush '#3A2A1F' }
            $tb1 = New-Object Windows.Controls.TextBlock; $tb1.FontSize = 11; $tb1.Text = $(if ($null -ne $sm.Wear) { "Saúde $([math]::Max(0, 100 - [int]$sm.Wear))% · " } else { '' }) + $(if ($ok) { 'Boa' } else { 'Atenção' }); $tb1.Foreground = if ($ok) { Brush '#86EFAC' } else { Brush '#F5B83D' }; $bg1.Child = $tb1; [void]$badges.Children.Add($bg1) }
        if ($u.Protegido) { $bg2 = New-Object Windows.Controls.Border; $bg2.CornerRadius = 9; $bg2.Padding = '8,2'; $bg2.Background = Brush '#2A2A30'; $bg2.ToolTip = $u.Protecao; $tb2 = New-Object Windows.Controls.TextBlock; $tb2.FontSize = 11; $tb2.Text = '🔒 Protegido'; $bg2.Child = $tb2; [void]$badges.Children.Add($bg2) }
        [void]$hd.Children.Add($badges)
        $ic = New-Object Windows.Controls.Border; $ic.Width = 42; $ic.Height = 42; $ic.CornerRadius = 10; $ic.Background = Brush $AccentSel; $ic.Margin = '0,0,12,0'
        $it = New-Object Windows.Controls.TextBlock; $it.Text = $u.Unidade; $it.FontWeight = 'Bold'; $it.Foreground = Brush $AccentHex; $it.HorizontalAlignment = 'Center'; $it.VerticalAlignment = 'Center'; $ic.Child = $it
        [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$hd.Children.Add($ic)
        $nm = New-Object Windows.Controls.StackPanel
        $a = New-Object Windows.Controls.TextBlock; $r1 = New-Object Windows.Documents.Run($u.Nome); $r1.FontWeight = 'SemiBold'; $r1.FontSize = 15; [void]$a.Inlines.Add($r1); $r2 = New-Object Windows.Documents.Run("  ·  $($u.Modelo)"); $r2.Foreground = Brush '#9A9AA5'; $r2.FontSize = 12; [void]$a.Inlines.Add($r2); $a.TextTrimming = 'CharacterEllipsis'
        $b = New-Object Windows.Controls.TextBlock; $b.Text = "$($u.Conexao) · $($u.Sistema)" + $(if ($u.Protecao) { " · $($u.Protecao -replace '^Bloqueado: ', '')" } else { '' }); $b.Foreground = Brush '#9A9AA5'; $b.FontSize = 12; $b.TextTrimming = 'CharacterEllipsis'
        [void]$nm.Children.Add($a); [void]$nm.Children.Add($b); [void]$hd.Children.Add($nm); [void]$sp.Children.Add($hd)
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 10; $pb.Maximum = 100; $pb.Value = $u.UsoPct; $pb.Margin = '0,12,0,4'; if ($u.UsoPct -ge 90) { $pb.Foreground = Brush '#FF99A4' }; [void]$sp.Children.Add($pb)
        if ($sm -and @($sm.Parts).Count -gt 1 -and $sm.Tam) {
            $fx = New-Object Windows.Controls.Grid; $fx.Height = 18; $fx.Margin = '0,8,0,0'; $cores = @('#4F8CFF', '#D58CFF', '#3DDC84', '#F5B83D', '#22D3EE', '#FF99A4'); $ci = 0
            foreach ($p in @($sm.Parts)) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = New-Object Windows.GridLength([math]::Max(0.02, $p.S / $sm.Tam), 'Star'); [void]$fx.ColumnDefinitions.Add($cd)
                $pbd = New-Object Windows.Controls.Border; $pbd.Background = Brush $(if ($p.N -match ':$') { $cores[$ci++ % $cores.Count] } else { '#3A3A42' }); $pbd.Margin = '0,0,2,0'; $pbd.CornerRadius = 3; $pbd.ToolTip = "$($p.N) · $(Fmt $p.S)"
                if ($p.S / $sm.Tam -gt 0.12) { $pt = New-Object Windows.Controls.TextBlock; $pt.Text = "$($p.N) $(Fmt $p.S)"; $pt.FontSize = 10; $pt.Foreground = Brush '#FFFFFF'; $pt.VerticalAlignment = 'Center'; $pt.Margin = '5,0,0,0'; $pbd.Child = $pt }
                [Windows.Controls.Grid]::SetColumn($pbd, $fx.Children.Count); [void]$fx.Children.Add($pbd) }
            [void]$sp.Children.Add($fx) }
        $lv = New-Object Windows.Controls.TextBlock; $lv.FontSize = 12.5; $r3 = New-Object Windows.Documents.Run("$($u.Usado) usados de $($u.Tamanho) · "); $r3.Foreground = Brush '#9A9AA5'; [void]$lv.Inlines.Add($r3); $r4 = New-Object Windows.Documents.Run("$($u.Livre) livres"); $r4.FontWeight = 'SemiBold'; [void]$lv.Inlines.Add($r4); [void]$sp.Children.Add($lv)
        if ($sm) {
            $ug = New-Object Windows.Controls.Primitives.UniformGrid; $ug.Columns = 5; $ug.Margin = '0,10,0,0'
            foreach ($q in @(@('Temperatura', $(if ($sm.Temp) { "$($sm.Temp) °C" } else { '—' })), @('Desgaste', $(if ($null -ne $sm.Wear) { "$($sm.Wear)%" } else { '—' })), @('Já gravado', $(if ($sm.Gravado) { Fmt $sm.Gravado } else { '—' })), @('Horas ligado', $(if ($sm.Horas) { '{0:N0} h' -f $sm.Horas } else { '—' })), @('Erros', $(if ($null -ne $sm.ErrL -or $null -ne $sm.ErrE) { $e = [int]$sm.ErrL + [int]$sm.ErrE; if ($e) { "$e" } else { 'nenhum' } } else { '—' })))) {
                $qb = New-Object Windows.Controls.Border; $qb.Background = Brush '#26262B'; $qb.CornerRadius = 8; $qb.Padding = '8,5'; $qb.Margin = '0,0,6,0'
                $qs = New-Object Windows.Controls.StackPanel; $x1 = New-Object Windows.Controls.TextBlock; $x1.Text = $q[0]; $x1.FontSize = 11; $x1.Foreground = Brush '#9A9AA5'; $x2 = New-Object Windows.Controls.TextBlock; $x2.Text = $q[1]; $x2.FontWeight = 'SemiBold'
                [void]$qs.Children.Add($x1); [void]$qs.Children.Add($x2); $qb.Child = $qs; [void]$ug.Children.Add($qb) }
            [void]$sp.Children.Add($ug)
        }
        $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,10,0,0'
        foreach ($ac in @(@('⚡ Testar velocidade', 'vel'), @('📊 O que ocupa espaço', 'esp'), @('✂ Otimizar (TRIM)', 'trim'), @('💾 Backup', 'bk'), @('Ejetar', 'eject'))) {
            if ($ac[1] -eq 'eject' -and -not $u.Removivel) { continue }
            if ($ac[1] -eq 'trim' -and "$($u.Conexao)" -match 'HDD') { continue }
            $bt = New-Object Windows.Controls.Button; $bt.Content = $ac[0]; $bt.Style = $win.FindResource('Ghost'); $bt.MinHeight = 30; $bt.Padding = '10,3'; $bt.FontSize = 12; $bt.Tag = @{ U = $u; A = $ac[1] }
            $bt.Add_Click({ param($s) Invoke-DiscoAcao $s.Tag.U $s.Tag.A }); [void]$wp.Children.Add($bt)
        }
        [void]$sp.Children.Add($wp)
        $vel = $script:DiscoVel[$u.Letra]; if ($vel) { $tv = New-Object Windows.Controls.TextBlock; $tv.Text = $vel; $tv.FontSize = 12; $tv.Foreground = Brush '#86EFAC'; $tv.TextWrapping = 'Wrap'; [void]$sp.Children.Add($tv) }
        $bd.Child = $sp; [void]$ugDiscos.Children.Add($bd)
    }
}
$script:DiscoVel = @{}
function Invoke-DiscoAcao($u, [string]$a) {
    switch ($a) {
        'vel' { $script:DiscoVel[$u.Letra] = 'Medindo leitura e gravação (cerca de 30 s)...'; Show-DiscoCards
                Start-Task "Velocidade de $($u.Unidade)" { function WS([string[]]$x) { $o = & winsat disk @x -drive $Arg.L 2>&1 | Out-String; if ($o -match '([\d\.,]+)\s*MB/s') { [double]($matches[1] -replace ',', '.') } else { 0 } }
                    $r = WS @('-seq', '-read'); $w = WS @('-seq', '-write'); Send 'DiscoVel' @{ L = $Arg.L; R = $r; W = $w; Tipo = $Arg.T } } @{ L = $u.Letra; T = $u.Conexao } }
        'esp' { Go-Page 'pArquivos'; try { $txtMapa.Text = "$($u.Letra):\"; Run-Mapa } catch {} }
        'trim' { Start-Task "Otimizar $($u.Unidade)" { try { Optimize-Volume -DriveLetter $Arg -ReTrim -EA Stop; Log "$($Arg): TRIM concluído." } catch { Log "Não foi possível otimizar $($Arg): $($_.Exception.Message)" } } $u.Letra }
        'bk' { Go-Page 'pBackup'; try { Set-SubAba $wpBkAbas 'Copiar unidade ou pasta' } catch {}; Set-CopOrigem "$($u.Letra):\" }
        'eject' { try { (New-Object -ComObject Shell.Application).Namespace(17).ParseName("$($u.Letra):\").InvokeVerb('Eject'); Log "$($u.Unidade) ejetado. Pode remover."; Start-Sleep -Milliseconds 800; Load-Discos } catch { Log "Não consegui ejetar: $($_.Exception.Message)" } }
    }
}
$Handlers['DiscoVel'] = { param($v)
    $esp = if ("$($v.Tipo)" -match 'NVMe') { 2000 } elseif ("$($v.Tipo)" -match 'HDD') { 100 } else { 450 }
    $nota = if ($v.R -ge $esp * 0.8) { 'normal para o tipo' } else { "abaixo do esperado (~$esp MB/s)" }
    $script:DiscoVel[$v.L] = "Leitura $([int]$v.R) MB/s · Gravação $([int]$v.W) MB/s · $nota"; Show-DiscoCards }
$btnFmtAbrir.Add_Click({ if ($spFmt.Visibility -eq 'Visible') { $spFmt.Visibility = 'Collapsed'; $btnFmtAbrir.Content = 'Abrir ▾' } else { $spFmt.Visibility = 'Visible'; $btnFmtAbrir.Content = 'Fechar ▴' } })
$Handlers['Smart'] = { param($v)
    if ($null -ne $v.Disco -and -not $v.Erro) { $script:SmartDados["$($v.Disco)"] = $v; Show-DiscoCards
        if ($script:Cfg.AlertaSmart -ne $false -and ($v.Saude -and $v.Saude -ne 'Healthy' -or $v.Wear -ge 90)) { Notify 'ROdin: saúde do disco' "O disco $($v.Modelo) precisa de atenção (saúde: $($v.Saude), desgaste $($v.Wear)%). Faça backup." 'Warning' } }
    if ($v.Erro) { $tSmart.Text = $v.Erro; return }
    $nd = 'não informado'
    $saude = switch ($v.Saude) { 'Healthy' { 'Saudável' } 'Warning' { 'Atenção' } 'Unhealthy' { 'Com problemas' } default { $nd } }
    $temp = if ($v.Temp) { "$($v.Temp) °C" + $(if ($v.TempMax) { " (máxima registrada: $($v.TempMax) °C)" } else { '' }) } else { $nd }
    $vida = if ($null -ne $v.Wear) { "$($v.Wear)% usado (cerca de $([math]::Max(100 - $v.Wear, 0))% de vida útil restante)" } else { $nd }
    $horas = if ($v.Horas) { '{0:N0} h (cerca de {1:N0} dias)' -f $v.Horas, ($v.Horas / 24) } else { $nd }
    $erros = if ($null -ne $v.ErrL -or $null -ne $v.ErrE) { "$([int]$v.ErrL) de leitura / $([int]$v.ErrE) de escrita" } else { $nd }
    $tSmart.Text = "$($v.Modelo)`nSaúde: $saude`nTemperatura: $temp`nDesgaste: $vida`nTempo ligado: $horas`nErros: $erros`nFirmware: $(if ($v.Firmware) { $v.Firmware } else { $nd })"
    $ruim = $v.Saude -in 'Warning', 'Unhealthy' -or ($v.Wear -ge 80) -or ($v.Temp -ge 70) -or ([int]$v.ErrL + [int]$v.ErrE -gt 0)
    $tSmart.Foreground = if ($ruim) { Brush '#FCE100' } else { Brush '#C5C5C5' } }
$Handlers['Formatado'] = { param($v)
    if ($v.Erro) {
        $tDiscos.Text = "A formatação de $($v.Letra): não foi feita."
        Show-Aviso "A formatação de $($v.Letra): não foi feita.`n`n$($v.Erro)"
    } else { Notify 'Formatação concluída' "$($v.Letra): formatado em $($v.Fs)." }
    Load-Discos }

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(500)
$script:tick = 0
$script:TickErros = @{}
function Write-ErroTela([string]$nome, $er) {
    $m = "Erro na tela ($nome, linha $($er.InvocationInfo.ScriptLineNumber)): $($er.Exception.Message)"
    if ($script:TickErros[$m]) { return }; $script:TickErros[$m] = $true
    Log $m; try { Add-Content -Path (Join-Path $DataDir 'diagnostico.txt') -Value "[$(Get-Date -Format 'dd/MM HH:mm:ss')] $m" -Encoding UTF8 } catch {}
}
function Invoke-Etapa([string]$nome, [scriptblock]$sb) {
    $Sync.TickEtapa = $nome; $Sync.TickIni = Get-Date
    try { & $sb } catch { Write-ErroTela $nome $_ }
}
$timer.Add_Tick({
    Invoke-Etapa 'Atividade' {
        $line = $null
        $new = New-Object System.Text.StringBuilder
        $lastL = $null
        while ($LogQ.TryDequeue([ref]$line)) {
            $hj = (Get-Date).Date; if ($script:LogDia -ne $hj) { $script:LogDia = $hj; [void]$new.AppendLine(''); [void]$new.AppendLine("──── $((Get-Culture).TextInfo.ToTitleCase($hj.ToString('dddd, dd/MM/yyyy'))) ────") }
            $l2 = $line; try { if ($line -match '\] Concluído: ') { $l2 = $line -replace '\] Concluído: ', '] ✓ Concluído: ' } elseif ($line -match '\] (Erro|Não foi possível|Não consegui)') { $l2 = $line -replace '\] ', '] ✗ ' } } catch {}
            [void]$new.AppendLine($l2); $lastL = $line; Save-LinhaRodin $line }
        if ($new.Length) { try { [IO.File]::AppendAllText($LogFile, $new.ToString(), [Text.Encoding]::UTF8) } catch {}; [void]$script:LogTudo.Append($new.ToString()); if ($script:AtivFiltro -eq 'tudo') { $txtLog.AppendText($new.ToString()); $txtLog.ScrollToEnd() } else { Show-AtivLog }; $tLastLog.Text = $lastL; Update-AtivBotao }
    }
    $r = $null
    while ($ResQ.TryDequeue([ref]$r)) { if ($Handlers.ContainsKey($r.K)) { $Sync.TickEtapa = "resultado $($r.K)"; $Sync.TickIni = Get-Date; try { & $Handlers[$r.K] $r.V } catch {
            # falha rara do próprio PowerShell ao desenhar a Ficha (referência nula): desenha de novo uma vez
            if ($r.K -eq 'Ficha' -and $_.Exception -is [NullReferenceException]) { try { & $Handlers[$r.K] $r.V } catch { Write-ErroTela "resultado $($r.K)" $_ } } else { Write-ErroTela "resultado $($r.K)" $_ } } } }
    Invoke-Etapa 'Tarefas' {
        foreach ($j in @($script:Jobs)) { if ($j.H.IsCompleted) { try { [void]$j.PS.EndInvoke($j.H) } catch {}; try { $j.PS.Dispose(); $j.RS.Dispose() } catch {}; try { $Sync.Criadas.Remove($j.Tid); $Sync.Comecou.Remove($j.Tid) } catch {}; $script:Jobs.Remove($j) } }
        $nRod = @(Get-Rodando).Count
        $pbBusy.Visibility = if ($nRod) { 'Visible' } else { 'Hidden' }
        if ($script:tick % 2 -eq 0) { if ($bdAtiv.Visibility -eq 'Visible' -and ($nRod -or $spRodando.Children.Count)) { Update-Rodando }; if ($nRod -ne $script:NRodAnt) { $script:NRodAnt = $nRod; Update-AtivBotao } }
    }
    $script:tick++
    if ($script:tick % 20 -eq 0 -and $Error.Count) { try { $eL = $Error.ToArray(); $Error.Clear(); Add-ErrosMudos @(Get-ErrosMudos $eL '') } catch {} }
    if ($script:tick % 60 -eq 0) { Save-ErrosMudos }
    if ($script:tick -eq 6) { Save-Abertura 0 }   # abriu e a tela está respondendo
    Invoke-Etapa 'Arrastar arquivos' { Check-Drop }
    Invoke-Etapa 'Avisos no canto' { Watch-Banners }
    if (-not $script:PreCarregado -and $script:tick % 4 -eq 0) { Invoke-Etapa 'Pré-carregar páginas' { Invoke-PreCarga } }
    if (-not $script:TarefasConferidas -and $script:tick -ge 40 -and -not $script:Portatil) { $script:TarefasConferidas = $true; Start-Task 'Conferir tarefas do ROdin' $jobTarefas @{ Exe = $(if (Test-Path -LiteralPath (Join-Path $OdinDir 'ROdin.exe')) { Join-Path $OdinDir 'ROdin.exe' } else { '' }); Ps1 = $PSCommandPath; Dir = $OdinDir; Seguro = (Test-RodinPastaSegura) } }
    elseif ($script:PreCarregado -and $script:PreMontar.Count -and $script:tick % 3 -eq 0) { Invoke-Etapa 'Pré-montar páginas' { Invoke-PreMontar } }
    if ($script:MotoresParaBaixar.Count -and $script:tick -ge 20) { $nm = @($script:MotoresParaBaixar | Select-Object -Unique | ForEach-Object { $script:MotoresOficiais[$_].Nome }) -join ', '; $script:MotoresParaBaixar = @(); [void](Add-Aviso 'Programas para baixar de novo' "Por segurança, o ROdin agora só usa programas baixados e conferidos por ele. Baixe de novo quando precisar (uma vez só, o botão aparece na própria tela): $nm.") }
    if (-not $script:ExcConferidas -and $script:tick -ge 50) { $script:ExcConferidas = $true; Start-ConferirExcecoes }
    if (-not $script:WinRing0Conferido -and $script:tick -ge 60) { $script:WinRing0Conferido = $true; Start-Task 'Conferir driver WinRing0' $jobWinRing0 }
    if ($script:tick % 10 -eq 5) { Invoke-Etapa 'Conta de luz' { Add-Energia; if ($pLuz.Visibility -eq 'Visible') { if ($script:tick % 60 -eq 5) { Show-Luz } else { Show-LuzAgora } } } }
    if ($script:tick % 2 -eq 0) { Invoke-Etapa 'Painel' { Update-Painel }; Invoke-Etapa 'Gráficos e alertas' { Update-Extras }; Invoke-Etapa 'Pendrive conectado' { Check-Usb } }
    if ($script:tick % 10 -eq 0) { Invoke-Etapa 'Modo Partida' { Watch-Partida; Watch-AutoPartida }; Invoke-Etapa 'Jogos' { Watch-Jogos } }
    $Sync.TickEtapa = ''; $Sync.TickIni = $null
})

# ================================================================= PENDRIVE ROdin
$script:PenMotores = [ordered]@{}; foreach ($k0 in 'ffmpeg', 'ytdlp', 'aria2', 'adb') { $script:PenMotores[$k0] = $script:MotoresOficiais[$k0] }
$script:JobPenMotores = {
    . ([scriptblock]::Create($Arg.Fun))
    foreach ($k in $Arg.Keys) {
        $m = $Arg.Lista[$k]; Send 'PenProg' @{ T = "Baixando e conferindo $($m.Nome)..." }
        try { [void](Install-MotorOficial $m $Arg.Dir -Pendrive); Log "$($m.Nome) conferido e salvo no pendrive." } catch { Log "Não coloquei $($m.Nome) no pendrive: $($_.Exception.Message)" }
    }
    Send 'PenMotoresOk' $Arg.Volta
}
$script:JobPenCriar = {
    $raiz = $Arg.Raiz; $dst = Join-Path $raiz 'ROdin'
    Send 'PenProg' @{ P = 10; T = 'Copiando o ROdin para o pendrive...' }
    New-Item -ItemType Directory -Force -Path $dst, (Join-Path $raiz 'dados'), (Join-Path $raiz 'motores') | Out-Null
    & robocopy.exe $Arg.Origem $dst /E /XD .git dados motores /XF '*.log' /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if (-not (Test-Path (Join-Path $dst 'Odin.ps1'))) { Send 'PenCriado' @{ Ok = $false; Msg = 'A cópia falhou. Confira se o pendrive tem espaço e não está protegido contra gravação.' }; return }
    Set-Content -LiteralPath (Join-Path $dst 'portatil.flag') -Value 'ROdin portátil' -Encoding UTF8
    [IO.File]::WriteAllBytes((Join-Path $dst 'rodin.ico'), [Convert]::FromBase64String($Arg.Ico))
    Send 'PenProg' @{ P = 40; T = 'Criando o atalho e o ícone do pendrive...' }
    $inf = Join-Path $raiz 'autorun.inf'
    if (Test-Path $inf) { attrib -h -s -r $inf 2>&1 | Out-Null }
    Set-Content -LiteralPath $inf -Value "[autorun]`r`nicon=ROdin\rodin.ico`r`nlabel=ROdin" -Encoding ASCII
    $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut((Join-Path $raiz 'ROdin.lnk'))
    $l.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $l.Arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "ROdin\Odin.ps1"'
    $l.WorkingDirectory = ''; $l.IconLocation = (Join-Path $dst 'rodin.ico') + ',0'; $l.Description = 'Abrir o ROdin'; $l.Save()
    Set-Content -LiteralPath (Join-Path $raiz 'Iniciar ROdin.bat') -Value "@echo off`r`nstart `"`" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"%~dp0ROdin\Odin.ps1`"" -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $raiz 'LEIA-ME.txt') -Encoding UTF8 -Value @"
ROdin portátil
==============
Para abrir: dois cliques em "ROdin" (ou em "Iniciar ROdin.bat", se o atalho não funcionar).
O ROdin pede permissão de administrador ao abrir.

Pastas:
  ROdin    - o programa
  motores  - programas gratuitos em versão portátil (FFmpeg, yt-dlp, aria2, ADB)
  dados    - configurações e o histórico de cada PC atendido

O Windows não abre programas sozinho quando um pendrive é conectado (proteção contra vírus).
"@
    if ($Arg.Cfg -and (Test-Path $Arg.Cfg)) { Copy-Item -LiteralPath $Arg.Cfg -Destination (Join-Path $raiz 'dados\config.json') -Force }
    if ($Arg.Nome) { try { Set-Volume -DriveLetter $raiz.Substring(0, 1) -NewFileSystemLabel 'ROdin' -EA Stop } catch { try { & label.exe "$($raiz.Substring(0, 2))" ROdin 2>&1 | Out-Null } catch {} } }
    Send 'PenCriado' @{ Ok = $true; Raiz = $raiz; Motores = $Arg.Motores }
}
function Get-PenDrives {
    @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2' -EA SilentlyContinue | ForEach-Object {
        @{ Letra = $_.DeviceID; Nome = ('{0} {1} · {2} livres de {3}' -f $_.DeviceID, $(if ($_.VolumeName) { $_.VolumeName } else { 'Pendrive' }), (Fmt $_.FreeSpace), (Fmt $_.Size)); Livre = [double]$_.FreeSpace } })
}
$btnPenEjetar.Add_Click({
    $i = $cbPenDrive.SelectedIndex; if ($i -lt 0) { Log 'Nenhum pendrive selecionado.'; return }; $d = $script:PenLista[$i]
    try { (New-Object -ComObject Shell.Application).Namespace(17).ParseName("$($d.Letra)\").InvokeVerb('Eject'); Start-Sleep -Milliseconds 900; Log "Pendrive $($d.Letra) ejetado. Pode remover."; Update-PenLista } catch { Log "Não consegui ejetar: feche os arquivos abertos no pendrive e tente de novo." } })
function Update-PenLista {
    $script:PenLista = @(Get-PenDrives); $cbPenDrive.Items.Clear()
    foreach ($d in $script:PenLista) { [void]$cbPenDrive.Items.Add($d.Nome) }
    if ($cbPenDrive.Items.Count) { $cbPenDrive.SelectedIndex = 0; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = ''
        $d = $script:PenLista[0]; $ps = Join-Path "$($d.Letra)\" 'ROdin\Odin.ps1'
        if (Test-Path $ps) { $vp = ''; try { $l = Select-String -LiteralPath $ps -Pattern "^\`$OdinVersion = '([^']+)'" -List -EA Stop; if ($l) { $vp = $l.Matches[0].Groups[1].Value } } catch {}
            if ($vp -and (Test-Newer $OdinVersion $vp)) { $tPenStatus.Text = "Este pendrive tem o ROdin $vp (desatualizado; o seu é $OdinVersion). Clique em Criar pendrive para atualizar."; $btnPenCriar.Content = 'Atualizar o pendrive' }
            elseif ($vp) { $tPenStatus.Text = "Este pendrive já tem o ROdin $vp (em dia)."; $btnPenCriar.Content = 'Criar pendrive' } } }
    else { $btnPenCriar.IsEnabled = $false; $tPenStatus.Text = 'Nenhum pendrive encontrado. Conecte um e clique em Atualizar.' }
}
function Get-PenMotorPath([string]$k) {
    $m = $script:PenMotores[$k]; if (-not $script:PendRaiz) { return $null }
    $p = Join-Path $script:PendRaiz "motores\$($m.Pasta)\$($m.Exe)"; if (Test-Path $p) { $p } else { $null }
}
function Update-PenPort {
    $tPenSelo.Text = "Modo portátil · $($script:PendRaiz.TrimEnd('\'))"; $tPenSelo.FontFamily = $win.FontFamily
    try {
        $cs = Get-CimInstance Win32_ComputerSystem; $os = Get-CimInstance Win32_OperatingSystem
        $fab = ("$($cs.Manufacturer)" -replace '(?i)\s*(Inc\.?|Corporation|Corp\.?|Co\.,? Ltd\.?)$', '').Trim(); if ($fab -match '(?i)Hewlett-Packard') { $fab = 'HP' }
        $mod = "$($cs.Model)".Trim(); $nome = if ($mod -like "$fab*") { $mod } else { "$fab $mod" }
        $tPenPc.Text = "$nome · $env:COMPUTERNAME"
        $disco = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'")
        $tPenPcSub.Text = ('{0} · {1:N0} GB de RAM · disco {2} ({3} livres) · {4}' -f (($os.Caption -replace '^Microsoft\s+', '').Trim()), ($cs.TotalPhysicalMemory / 1GB), $env:SystemDrive, (Fmt $disco.FreeSpace), $(if ($script:PenPrimeira) { 'primeira vez neste PC' } else { 'já atendido antes' }))
        $note = $cs.PCSystemType -eq 2; $tPenPcIcone.Text = [string][char]$(if ($note) { 0xE7F8 } else { 0xE770 })
    } catch { $tPenPc.Text = $env:COMPUTERNAME }
    # motores
    $spPenMotores.Children.Clear(); $uso = 0
    try { $uso = (Get-ChildItem -LiteralPath (Join-Path $script:PendRaiz 'motores') -Recurse -File -EA SilentlyContinue | Measure-Object Length -Sum).Sum } catch {}
    $tPenMotUso.Text = "$(Fmt ([double]$uso)) usados"
    $script:PenFaltam = @()
    foreach ($k in $script:PenMotores.Keys) {
        $m = $script:PenMotores[$k]; $ok = [bool](Get-PenMotorPath $k); if (-not $ok) { $script:PenFaltam += $k }
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,6'
        $ch = New-Object Windows.Controls.Border; $ch.CornerRadius = 8; $ch.Padding = '8,2'; $ch.VerticalAlignment = 'Center'
        $ch.Background = if ($ok) { Get-Tinta '#6CCB5F' 0x26 } else { Get-Tinta '#F5B83D' 0x26 }
        $ct = New-Object Windows.Controls.TextBlock; $ct.FontSize = 11; $ct.FontWeight = 'SemiBold'; $ct.Text = $(if ($ok) { 'no pendrive' } else { 'falta' }); $ct.Foreground = if ($ok) { Brush '#6CCB5F' } else { Brush '#FCE100' }; $ch.Child = $ct
        [Windows.Controls.DockPanel]::SetDock($ch, 'Right'); [void]$dp.Children.Add($ch)
        $sp = New-Object Windows.Controls.StackPanel
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $m.Nome; $t1.FontWeight = 'SemiBold'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $m.Para; $t2.FontSize = 12; $t2.Foreground = Brush '#9A9AA5'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$dp.Children.Add($sp); [void]$spPenMotores.Children.Add($dp)
    }
    $btnPenBaixar.Visibility = if ($script:PenFaltam.Count) { 'Visible' } else { 'Collapsed' }
    # PCs atendidos
    $spPenPCs.Children.Clear()
    $pcs = @(Get-ChildItem -LiteralPath (Join-Path $script:PendRaiz 'dados\PCs') -Directory -EA SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 8)
    foreach ($p in $pcs) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,6'
        $bt = New-Object Windows.Controls.Button; $bt.Content = 'Abrir'; $bt.Style = $win.FindResource('Ghost'); $bt.Margin = '0'; $bt.Tag = $p.FullName
        $bt.Add_Click({ param($s) Start-Process explorer.exe "`"$($s.Tag)`"" }); [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$dp.Children.Add($bt)
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $p.Name + $(if ($p.Name -eq $env:COMPUTERNAME) { '  (este)' } else { '' }); $t1.FontWeight = 'SemiBold'
        $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = 'último uso: ' + $p.LastWriteTime.ToString('dd/MM/yyyy HH:mm'); $t2.FontSize = 12; $t2.Foreground = Brush '#9A9AA5'
        [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); [void]$dp.Children.Add($sp); [void]$spPenPCs.Children.Add($dp)
    }
    # vigia
    $tem = [bool](Get-ScheduledTask -TaskName 'ROdin - vigia do pendrive' -EA SilentlyContinue)
    $script:PenVigiaMudando = $true; $chkPenVigia.IsChecked = $tem; $script:PenVigiaMudando = $false
    $tPenVigia.Text = if ($tem) { 'Ligado neste PC. O ROdin abre sozinho quando este pendrive é conectado, e o Windows pede a sua permissão.' } else { 'Reconhece o pendrive pelo número de série. Dá para desligar a qualquer hora.' }
}
function Update-Pendrive {
    if ($script:Portatil) {
        $spPenCriar.Visibility = 'Collapsed'; $spPenPort.Visibility = 'Visible'; $bdPenSelo.Visibility = 'Visible'
        $tPenTitulo.Text = 'ROdin'; $tPenSub.Text = "versão $OdinVersion · rodando do pendrive"
        Update-PenPort
    } else {
        $spPenCriar.Visibility = 'Visible'; $spPenPort.Visibility = 'Collapsed'; $bdPenSelo.Visibility = 'Collapsed'
        $tPenTitulo.Text = 'Pendrive ROdin'; $tPenSub.Text = 'Leve o ROdin num pendrive para usar em qualquer computador.'
        Update-PenLista
    }
}
# >>> vigia-pen
# O vigia roda SEM administrador e só abre o ROdin do pendrive: quem dá a permissão é a pessoa, no aviso do Windows.
# Até a 1.2.53 ele rodava como administrador e abria o que estivesse no pendrive (que não tem permissões de arquivo), sem perguntar.
$script:VigiaNome = 'ROdin - vigia do pendrive'
function Get-VigiaTexto([string]$Ser) {
    if ($Ser -notmatch '^[0-9A-F]{8}$') { throw 'número de série do pendrive inválido' }
    @'
# ROdin - abre o ROdin quando o pendrive de série __SER__ é conectado
$serie = '__SER__'; $ult = [datetime]::MinValue
Register-WmiEvent -Class Win32_VolumeChangeEvent -SourceIdentifier rodinPen | Out-Null
while ($true) {
    $e = Wait-Event -SourceIdentifier rodinPen; Remove-Event -EventIdentifier $e.EventIdentifier
    try {
        if ($e.SourceEventArgs.NewEvent.EventType -ne 2) { continue }
        Start-Sleep -Seconds 2
        $d = $e.SourceEventArgs.NewEvent.DriveName
        $v = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$d'"
        if (-not $v -or "$($v.VolumeSerialNumber)".PadLeft(8, '0') -ne $serie) { continue }
        $ps1 = Join-Path "$d\" 'ROdin\Odin.ps1'
        if (-not (Test-Path -LiteralPath $ps1)) { continue }
        $m = $null; $ja = $false; try { $ja = [Threading.Mutex]::TryOpenExisting('Local\ROdinPrincipal', [ref]$m) } catch [UnauthorizedAccessException] { $ja = $true } catch {}
        if ($m) { $m.Dispose() }
        if ($ja -or ((Get-Date) - $ult).TotalSeconds -lt 20) { continue }
        $ult = Get-Date
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ps1`""
    } catch {}
}
'@.Replace('__SER__', $Ser)
}
# >>> vigia-pen-fim
function Remove-VigiaPen {
    try { Stop-ScheduledTask -TaskName $script:VigiaNome -EA SilentlyContinue; Unregister-ScheduledTask -TaskName $script:VigiaNome -Confirm:$false -EA Stop } catch {}
    foreach ($p in (Join-Path $env:ProgramData 'Odin\vigia.ps1'), (Join-Path $env:ProgramData 'ROdin\vigia.ps1')) {
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -EA SilentlyContinue | Where-Object { $_.CommandLine -like "*$p*" } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -EA SilentlyContinue }
        Remove-Item -LiteralPath $p -Force -EA SilentlyContinue
    }
    $velha = Join-Path $env:ProgramData 'ROdin'; if ((Test-Path -LiteralPath $velha) -and -not (Get-ChildItem -LiteralPath $velha -Force -EA SilentlyContinue)) { Remove-Item -LiteralPath $velha -Force -EA SilentlyContinue }
}
function Register-VigiaPen([string]$Ser, [string]$Conta) {
    $txt = Get-VigiaTexto $Ser; $dir = Join-Path $env:ProgramData 'Odin'; $ps1 = Join-Path $dir 'vigia.ps1'
    if (-not (Protect-PastaDados $dir)) { throw 'não consegui proteger a pasta do vigia.' }
    Remove-VigiaPen
    Set-Content -LiteralPath $ps1 -Encoding UTF8 -Value $txt -EA Stop
    $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$ps1`""
    $pri = New-ScheduledTaskPrincipal -UserId $Conta -LogonType Interactive -RunLevel Limited
    $set = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskName $script:VigiaNome -Action $act -Trigger (New-ScheduledTaskTrigger -AtLogOn -User $Conta) -Principal $pri -Settings $set -Force -EA Stop | Out-Null
    Start-ScheduledTask -TaskName $script:VigiaNome
}
function Set-PenVigia([bool]$on) {
    if (-not $on) { Remove-VigiaPen; Log 'Vigia do pendrive desligado neste PC.'; Update-PenPort; return }
    if (-not (Confirm "Ligar o vigia neste computador?`n`nToda vez que este pendrive for conectado, o ROdin vai abrir sozinho, e o Windows vai pedir a sua permissão. Só permita se foi você que conectou o pendrive.")) { $script:PenVigiaMudando = $true; $chkPenVigia.IsChecked = $false; $script:PenVigiaMudando = $false; return }
    try {
        $letra = $script:PendRaiz.Substring(0, 2)
        $ser = '{0:X8}' -f [uint32](Get-CimInstance Win32_Volume -Filter "DriveLetter='$letra'").SerialNumber
        Register-VigiaPen $ser "$env:USERDOMAIN\$env:USERNAME"
        Log "Vigia ligado: este PC abre o ROdin quando o pendrive $ser for conectado."
    } catch { Log "Não consegui ligar o vigia: $($_.Exception.Message)" }
    Update-PenPort
}
# Vigia antigo (rodava como administrador): troca sozinho pelo novo
$jobVigiaVelho = {
    $t = Get-ScheduledTask -TaskName 'ROdin - vigia do pendrive' -EA SilentlyContinue
    if (-not $t -or "$($t.Principal.RunLevel)" -ne 'Highest') { return }
    $s = ''; try { $s = [regex]::Match((Get-Content -LiteralPath (Join-Path $env:ProgramData 'ROdin\vigia.ps1') -Raw -EA Stop), "\`$serie = '([0-9A-F]{8})'").Groups[1].Value } catch {}
    Send 'VigiaVelho' @{ Ser = $s; Conta = "$($t.Principal.UserId)" }
}
$Handlers['VigiaVelho'] = { param($v)
    try { if (-not $v.Ser -or -not $v.Conta) { throw 'não achei o número do pendrive.' }; Register-VigiaPen $v.Ser $v.Conta; Log 'Vigia do pendrive atualizado: agora o Windows pede a sua permissão antes de abrir o ROdin.' }
    catch { Remove-VigiaPen; Log "Desliguei o vigia antigo do pendrive ($($_.Exception.Message)). Para usar de novo, ligue na página Pendrive." }
}
# Resultados
$Handlers['PenProg'] = { param($v) $tPenStatus.Text = $v.T; if ($null -ne $v.P) { $pbPen.IsIndeterminate = $false; $pbPen.Value = $v.P } else { $pbPen.IsIndeterminate = $true } }
$Handlers['PenCriado'] = { param($v)
    if (-not $v.Ok) { $pbPen.Visibility = 'Collapsed'; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = $v.Msg; return }
    $script:PenUltimaRaiz = $v.Raiz; $btnPenAbrir.Visibility = 'Visible'
    if ($v.Motores) { Start-Task 'Baixar motores para o pendrive' $script:JobPenMotores @{ Dir = (Join-Path $v.Raiz 'motores'); Keys = @($script:PenMotores.Keys); Lista = $script:PenMotores; Fun = $script:MotorFuncoes.ToString(); Volta = 'criar' } }
    else { $pbPen.Visibility = 'Collapsed'; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = "Pronto! Pendrive criado em $($v.Raiz). Para usar, dê dois cliques em ROdin."; Notify 'Pendrive ROdin pronto' "Pendrive criado em $($v.Raiz)." }
    Update-PenLista }
$Handlers['PenMotoresOk'] = { param($v)
    if ($v -eq 'criar') { $pbPen.Visibility = 'Collapsed'; $btnPenCriar.IsEnabled = $true; $tPenStatus.Text = "Pronto! Pendrive criado com os motores em $($script:PenUltimaRaiz). Para usar, dê dois cliques em ROdin."; Notify 'Pendrive ROdin pronto' 'O pendrive está pronto para usar.' }
    else { $btnPenBaixar.IsEnabled = $true; try { Invoke-Montar 'pConversor'; Check-CvMotores } catch {}; Update-PenPort } }
# Eventos
$btnPenAtualizarLista.Add_Click({ Update-PenLista })
$btnPenCriar.Add_Click({
    $d = $script:PenLista[[math]::Max(0, $cbPenDrive.SelectedIndex)]; if (-not $d) { return }
    if ($chkPenMotores.IsChecked -and $d.Livre -lt 1000MB) { $tPenStatus.Text = 'O pendrive precisa de pelo menos 1 GB livre para levar os motores.'; return }
    if (-not (Confirm "Criar o ROdin portátil em $($d.Letra)?`n`nNada no pendrive é apagado.")) { return }
    $btnPenCriar.IsEnabled = $false; $btnPenAbrir.Visibility = 'Collapsed'; $pbPen.Visibility = 'Visible'; $pbPen.Value = 0
    Start-Task 'Criar pendrive ROdin' $script:JobPenCriar @{ Raiz = "$($d.Letra)\"; Origem = $OdinDir; Ico = $OdinIcoB64; Cfg = $CfgFile; Nome = [bool]$chkPenNome.IsChecked; Motores = [bool]$chkPenMotores.IsChecked } })
$btnPenAbrir.Add_Click({ if ($script:PenUltimaRaiz) { Start-Process explorer.exe $script:PenUltimaRaiz } })
$btnPenBaixar.Add_Click({ if (-not $script:PenFaltam.Count) { return }; $btnPenBaixar.IsEnabled = $false
    Start-Task 'Baixar motores para o pendrive' $script:JobPenMotores @{ Dir = (Join-Path $script:PendRaiz 'motores'); Keys = @($script:PenFaltam); Lista = $script:PenMotores; Fun = $script:MotorFuncoes.ToString(); Volta = 'port' } })
$btnPenDiag.Add_Click({ Go-Page 'pPainel'; try { $btnAnalisar.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent))) } catch {} })
$btnPenPainel.Add_Click({ Go-Page 'pPainel' })
$chkPenVigia.Add_Click({ if (-not $script:PenVigiaMudando) { Set-PenVigia ([bool]$chkPenVigia.IsChecked) } })
if ($script:Portatil) {
    $win.Title = 'ROdin (portátil)'
    # o ícone do atalho aponta para a letra atual do pendrive
    try { $lnk = Join-Path $script:PendRaiz 'ROdin.lnk'; if (Test-Path $lnk) { $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut($lnk); $ico = (Join-Path $OdinDir 'rodin.ico') + ',0'; if ($l.IconLocation -ne $ico) { $l.IconLocation = $ico; $l.Save() } } } catch {}
}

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
$win.Add_Closed({ $app.Shutdown() })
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
} catch { Close-Splash; $m = $_.Exception.Message; Save-Abertura ($script:AbN + 1) $m; if ($_.Exception.InnerException) { $m += "`n" + $_.Exception.InnerException.Message }; [System.Windows.MessageBox]::Show("Erro: $m`n`nLog: $LogFile", 'ROdin') | Out-Null }

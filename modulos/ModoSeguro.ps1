# Modo seguro do ROdin (1.2.27): janela simples, que não depende do Odin.ps1. Aparece depois de 2 falhas seguidas ao abrir,
# quando o Odin.ps1 nem chega a rodar (o ROdin.exe chama) ou com "ROdin.exe -Seguro".
# Devolve (código de saída): 0 = abrir o ROdin; 10 = não abrir.
param([string]$App, [string]$DataDir, [string]$CfgDir, [int]$PidRodin, [string]$Foto)
$ErrorActionPreference = 'Continue'
if (-not $App) { $App = Split-Path $PSScriptRoot }
$portatil = Test-Path -LiteralPath (Join-Path $App 'portatil.flag'); $chamadoPeloExe = -not $PidRodin
if (-not $DataDir) { $DataDir = if ($portatil) { Join-Path (Split-Path $App) "dados\PCs\$env:COMPUTERNAME" } else { Join-Path $env:ProgramData 'Odin' } }
if (-not $CfgDir) { $CfgDir = if ($portatil) { Join-Path (Split-Path $App) 'dados' } else { Join-Path $env:APPDATA 'Odin' } }
if (-not (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`" -App `"$App`""; exit 10
}
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$abArq = Join-Path $DataDir 'abertura.json'; $script:Saida = 10
# >>> modo-seguro
function Reset-ConfigRodin([string]$Dados, [string]$Cfg) {
    # volta às configurações de fábrica, guardando as atuais. Históricos, backups e a lista do Desfazer continuam
    $bk = Join-Path $Dados ('config-antiga-' + (Get-Date -Format 'yyyyMMdd-HHmmss')); New-Item -ItemType Directory -Path $bk -Force -EA Stop | Out-Null
    $arq = Join-Path $Dados 'config.json'; if (-not (Test-Path -LiteralPath $arq) -and (Test-Path -LiteralPath (Join-Path $Cfg 'config.json'))) { $arq = Join-Path $Cfg 'config.json' }   # no pendrive as configurações ficam em dados
    $fica = @{}
    try {
        $c = Get-Content -LiteralPath $arq -Raw -Encoding UTF8 -EA Stop | ConvertFrom-Json
        # o que a Central Desfazer mostra (Mudancas, Perfis dos jogos, teste de bateria) e os históricos continuam
        foreach ($k in 'Mudancas', 'Perfis', 'LimpezaHist', 'DrvHist', 'BootsRodin') { $l = @($c.$k | Where-Object { $_ }); if ($l.Count) { $fica[$k] = $l } }
        if ($c.BatTeste) { $fica.BatTeste = $c.BatTeste }
        # as exceções do antivírus continuam na conta do ROdin, para ele tirar no prazo
        $l = @($c.AvExc | Where-Object { $_ -and $_.Dir }); if ($l.Count) { $fica.AvExc = $l }
    } catch {}
    foreach ($p in $arq, "$arq.bak", (Join-Path $Dados 'avisos.json')) { if (Test-Path -LiteralPath $p) { Move-Item -LiteralPath $p -Destination $bk -Force -EA Stop } }
    foreach ($f in 'conversor.json', 'gravar.json', 'perifericos.json', 'overlay.json') { $p = Join-Path $Cfg $f; if (Test-Path -LiteralPath $p) { Move-Item -LiteralPath $p -Destination $bk -Force -EA Stop } }
    if ($fica.Count) { $fica | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $arq -Encoding UTF8 }
    $bk
}
# >>> modo-seguro-fim
function Zerar { try { Remove-Item -LiteralPath $abArq -Force -EA SilentlyContinue } catch {} }
$ant = $null; try { $ant = Get-Content -LiteralPath (Join-Path $DataDir 'versao-anterior\anterior.json') -Raw -Encoding UTF8 -EA Stop | ConvertFrom-Json } catch {}
$upd = Join-Path $DataDir 'atualizar.ps1'; if (-not (Test-Path -LiteralPath $upd)) { $ant = $null }
$ult = ''; try { $ult = [string](Get-Content -LiteralPath $abArq -Raw -Encoding UTF8 -EA Stop | ConvertFrom-Json).Falha } catch {}
$x = [xml]@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="ROdin - Modo seguro" Width="580" SizeToContent="Height" ResizeMode="NoResize" WindowStartupLocation="CenterScreen" Background="#1E1E22" FontFamily="Segoe UI Variable Text, Segoe UI" Topmost="True">
  <Window.Resources>
    <Style TargetType="Button"><Setter Property="Foreground" Value="#FFFFFF"/><Setter Property="Background" Value="#2C2C32"/><Setter Property="BorderBrush" Value="#3E3E46"/><Setter Property="Margin" Value="0,0,0,8"/><Setter Property="Padding" Value="16,12"/><Setter Property="HorizontalContentAlignment" Value="Left"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="b" CornerRadius="10" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#60CDFF"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#FFFFFF"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.45"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  </Window.Resources>
  <StackPanel Margin="26,22,26,18">
    <TextBlock Text="O ROdin não conseguiu abrir" x:Name="tTit" Foreground="#FFFFFF" FontSize="21" FontWeight="SemiBold"/>
    <TextBlock x:Name="tSub" Foreground="#B8B8C0" FontSize="14" TextWrapping="Wrap" Margin="0,6,0,12"/>
    <Border x:Name="bdErr" Background="#26262B" CornerRadius="8" Padding="12,9" Margin="0,0,0,14" Visibility="Collapsed"><TextBlock x:Name="tErr" Foreground="#F5B83D" FontSize="12.5" TextWrapping="Wrap" MaxHeight="90"/></Border>
    <Button x:Name="bTentar" AutomationProperties.Name="Tentar de novo" Background="#1F5E7D" BorderBrush="#2F7FA6"><StackPanel><TextBlock Text="Tentar de novo" FontSize="14.5" FontWeight="SemiBold"/><TextBlock Text="Abre normalmente, sem mudar nada." Foreground="#D0E6F0" FontSize="12.5"/></StackPanel></Button>
    <Button x:Name="bVoltar"><StackPanel><TextBlock x:Name="tVoltar" FontSize="14.5" FontWeight="SemiBold"/><TextBlock x:Name="tVoltar2" Foreground="#A0A0A8" FontSize="12.5" TextWrapping="Wrap"/></StackPanel></Button>
    <Button x:Name="bFabrica" AutomationProperties.Name="Restaurar as configurações de fábrica"><StackPanel><TextBlock Text="Restaurar as configurações de fábrica" FontSize="14.5" FontWeight="SemiBold"/><TextBlock Text="Tema, alertas, atalhos e aparelhos salvos voltam ao padrão. As atuais são guardadas antes. Histórico e backups continuam." Foreground="#A0A0A8" FontSize="12.5" TextWrapping="Wrap"/></StackPanel></Button>
    <Button x:Name="bLog" AutomationProperties.Name="Abrir a pasta do log"><StackPanel><TextBlock Text="Abrir a pasta do log" FontSize="14.5" FontWeight="SemiBold"/><TextBlock Text="Para mandar os arquivos log.txt, erros.txt e diagnostico.txt." Foreground="#A0A0A8" FontSize="12.5"/></StackPanel></Button>
    <TextBlock x:Name="tMsg" Foreground="#86EFAC" FontSize="13" TextWrapping="Wrap" Margin="0,4,0,0"/>
  </StackPanel>
</Window>
'@
$w = [Windows.Markup.XamlReader]::Load((New-Object Xml.XmlNodeReader $x)); $e = { param($n) $w.FindName($n) }
(& $e 'tSub').Text = if ($ult -eq 'PEDIDO') { 'Você pediu para abrir no modo seguro. Escolha o que fazer.' } else { 'Ele falhou nas últimas tentativas. Escolha o que fazer. Seus arquivos e backups não são mexidos.' }
if ($ult -eq 'PEDIDO') { (& $e 'tTit').Text = 'Modo seguro do ROdin' } elseif ($ult) { (& $e 'bdErr').Visibility = 'Visible'; (& $e 'tErr').Text = "Último erro: $ult" }
if ($ant) { (& $e 'tVoltar').Text = "Voltar para a versão $($ant.Versao)"; (& $e 'tVoltar2').Text = "A que estava antes da última atualização ($($ant.Data)). As configurações continuam." }
else { (& $e 'tVoltar').Text = 'Baixar o instalador de novo'; (& $e 'tVoltar2').Text = 'Não há versão anterior guardada. Abre a página oficial; instale por cima, sem perder as configurações.' }
[Windows.Automation.AutomationProperties]::SetName((& $e 'bVoltar'), (& $e 'tVoltar').Text)
(& $e 'bTentar').Add_Click({ Zerar; $script:Saida = 0; $w.Close() })
(& $e 'bVoltar').Add_Click({
    if (-not $ant) { Start-Process 'https://github.com/rennanbarb0sa/Odin/releases/latest'; return }
    Zerar; $a = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$upd`" -Modo voltar -App `"$App`" -Bak `"$(Join-Path $DataDir 'versao-anterior')`" -Pid0 $(if ($PidRodin) { $PidRodin } else { $PID }) -Res `"$(Join-Path $DataDir 'atualizacao-resultado.txt')`""
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $a; $script:Saida = 10; $script:JaReabre = $true; $w.Close() })
(& $e 'bFabrica').Add_Click({
    try { $b = Reset-ConfigRodin $DataDir $CfgDir; Zerar; (& $e 'bFabrica').IsEnabled = $false; (& $e 'tMsg').Foreground = '#86EFAC'; (& $e 'tMsg').Text = "Pronto. As configurações antigas estão em $b. Clique em Tentar de novo." }
    catch { (& $e 'tMsg').Foreground = '#F5B83D'; (& $e 'tMsg').Text = "Não consegui: $($_.Exception.Message)" } })
(& $e 'bLog').Add_Click({ Start-Process explorer.exe "`"$DataDir`"" })
$w.Add_ContentRendered({ [void](& $e 'bTentar').Focus() })
if ($Foto) { . $Foto }   # usado só nos testes
[void]$w.ShowDialog()
if ($chamadoPeloExe -and $script:Saida -eq 0) { Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$(Join-Path $App 'Odin.ps1')`"" }
exit $script:Saida

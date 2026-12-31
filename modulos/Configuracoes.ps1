# ROdin - Configurações.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= CONFIGURAÇÕES (página)
$chkIniciarWin.IsChecked = Test-OdinTask 'Iniciar com o Windows'
$chkBandeja.IsChecked = [bool]$script:Cfg.Bandeja
$chkAlertaTemp.IsChecked = [bool]$script:Cfg.AlertaTemp
$txtLimGpu.Text = "$($script:Cfg.LimGpu)"; $txtLimCpu.Text = "$($script:Cfg.LimCpu)"
$chkDriverNv.IsChecked = [bool]$script:Cfg.DriverNv
$chkManut.IsChecked = Test-OdinTask 'Manutenção semanal'
$txtManutHora.Text = "$($script:Cfg.ManutHora)"
foreach ($it in $cbManutDia.Items) { if ($it.Tag -eq $script:Cfg.ManutDia) { $cbManutDia.SelectedItem = $it } }
$chkAbertura.IsChecked = -not [bool]$script:Cfg.SemAbertura
$chkAbertura.Add_Click({ $script:Cfg.SemAbertura = -not [bool]$chkAbertura.IsChecked; Save-Cfg })
$tbCfgNome.Text = if ("$($script:Cfg.Apelido)".Trim()) { "$($script:Cfg.Apelido)".Trim() } else { Get-NomeWindows }
$tbCfgNome.Add_LostFocus({
    $n = $tbCfgNome.Text.Trim(); if ($n -eq "$($script:Cfg.Apelido)") { return }
    $script:Cfg.Apelido = $n; Save-Cfg
    $script:NomeOla = if ($n) { $n } else { Get-NomeWindows }; $script:OlaHora = -1; try { Update-Saudacao } catch {}
    if (-not $n) { $tbCfgNome.Text = $script:NomeOla }
})
$chkIniciarWin.Add_Click({ $tr = New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name); if (-not (Set-OdinTask 'Iniciar com o Windows' '-Bandeja' $tr ([bool]$chkIniciarWin.IsChecked))) { $chkIniciarWin.IsChecked = -not $chkIniciarWin.IsChecked } })
$chkBandeja.Add_Click({ $script:Cfg.Bandeja = [bool]$chkBandeja.IsChecked; Save-Cfg })
$chkAlertaTemp.Add_Click({ $script:Cfg.AlertaTemp = [bool]$chkAlertaTemp.IsChecked; Save-Cfg })
$chkIconesNet.IsChecked = ($script:Cfg.IconesNet -ne $false); $chkIconesNet.Add_Click({ $script:Cfg.IconesNet = [bool]$chkIconesNet.IsChecked; Save-Cfg })
$chkPingPainel.IsChecked = ($script:Cfg.PingPainel -ne $false); $Sync.SemPing = ($script:Cfg.PingPainel -eq $false); $chkPingPainel.Add_Click({ $script:Cfg.PingPainel = [bool]$chkPingPainel.IsChecked; $Sync.SemPing = -not $chkPingPainel.IsChecked; Save-Cfg })
$chkDriverNv.Add_Click({ $script:Cfg.DriverNv = [bool]$chkDriverNv.IsChecked; Save-Cfg })
$txtLimGpu.Add_LostFocus({ $v = 0; if ([int]::TryParse($txtLimGpu.Text, [ref]$v)) { $script:Cfg.LimGpu = $v; Save-Cfg } })
$txtLimCpu.Add_LostFocus({ $v = 0; if ([int]::TryParse($txtLimCpu.Text, [ref]$v)) { $script:Cfg.LimCpu = $v; Save-Cfg } })
function Save-Manut {
    $h = [datetime]::MinValue
    if (-not [datetime]::TryParseExact($txtManutHora.Text.Trim(), 'H:mm', $null, 'None', [ref]$h)) { Log 'Hora inválida (use por exemplo 10:00).'; return }
    $script:Cfg.ManutDia = $cbManutDia.SelectedItem.Tag; $script:Cfg.ManutHora = $txtManutHora.Text.Trim(); Save-Cfg
    $tr = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $script:Cfg.ManutDia -At $h
    if (Set-OdinTask 'Manutenção semanal' '-Manutencao' $tr ([bool]$chkManut.IsChecked)) { $tManut.Text = if ($chkManut.IsChecked) { "Agendada: toda $($cbManutDia.SelectedItem.Content) às $($script:Cfg.ManutHora)." } else { 'Desligada.' } }
}
$chkManut.Add_Click({ Save-Manut })
function Show-ManutUlt { try { $j = Get-Content (Join-Path $DataDir 'manutencao-ultima.json') -Raw -EA Stop | ConvertFrom-Json; $tManutUlt.Text = "Última execução: $($j.Data) · $(@($j.Itens) -join ' · ')" } catch { $tManutUlt.Text = 'Ainda não rodou nenhuma vez.' } }
Show-ManutUlt
$chkAnimacoes.Add_Click({ $script:Cfg.SemAnimacao = -not [bool]$chkAnimacoes.IsChecked; Save-Cfg; Log 'A troca de página já segue a escolha; os cartões que sobem mudam na próxima vez que abrir o ROdin.' })
$btnManutSalvar.Add_Click({ Save-Manut })
$btnManutAgora.Add_Click({ if (Confirm 'Rodar a manutenção agora? (ponto de restauração, limpeza de temporários e atualização dos programas)') { Start-Console 'ROdin - Manutenção' "& `"$script:OdinPs1`" -Manutencao -Visivel" } })
$tManut.Text = if ($chkManut.IsChecked) { "Agendada: toda $($cbManutDia.SelectedItem.Content) às $($script:Cfg.ManutHora)." } else { 'Desligada.' }
$tSobre.Text = "ROdin · central do PC, celular e TV`nPasta do programa: $(Split-Path $script:OdinPs1)`nDados: $DataDir`nSe mudar a pasta do ROdin de lugar, ligue de novo as opções automáticas."
$btnAbrirDados.Add_Click({ Start-Process explorer.exe $DataDir })
# ---------- Configurações: busca, seções e novos cartões
$script:CfgCartoes = @($bdCfgAparencia, $bdCfgTamanho, $gdCfgIni, $bdCfgNet, $bdCfgManut, $bdCfgTeclas, $bdCfgBackup, $bdCfgDados, $bdCfgSobre)
New-SubAbas $wpCfgSecoes @(@('Aparência', $bdCfgAparencia), @('Tamanho e atalhos', $bdCfgTamanho), @('Inicialização e alertas', @($gdCfgIni, $bdCfgTeclas)), @('Manutenção e backup', @($bdCfgManut, $bdCfgBackup)), @('Internet e privacidade', @($bdCfgNet, $bdCfgDados)), @('Sobre e atualizações', $bdCfgSobre)) ''
$script:PagAbas['pConfig'] = @{ Wp = $wpCfgSecoes; Ids = @{ apar = 'Aparência'; tam = 'Tamanho e atalhos'; ini = 'Inicialização e alertas'; manut = 'Manutenção e backup'; priv = 'Internet e privacidade'; sobre = 'Sobre e atualizações' } }
# clicar numa aba sai da busca; a busca procura em todas as abas
foreach ($b in $wpCfgSecoes.Children) { $b.Add_Click({ param($s) $n = $s.Tag.N; $tbCfgBusca.Text = ''; Set-SubAba $wpCfgSecoes $n }) }
$tbCfgBusca.Add_TextChanged({
    $q = (Get-SemAcento $tbCfgBusca.Text.Trim()).ToLower(); $tCfgBuscaDica.Visibility = if ($q) { 'Collapsed' } else { 'Visible' }
    if (-not $q) { Set-SubAba $wpCfgSecoes ([string]$wpCfgSecoes.Tag.Atual); return }
    foreach ($c in $script:CfgCartoes) { $txt = (Get-SemAcento ("$($c.Tag)")).ToLower(); $c.Visibility = if ($txt.Contains($q)) { 'Visible' } else { 'Collapsed' } } })
$tCfgDados.Text = "O ROdin guarda configurações, histórico e relatórios em: $DataDir"
$btnAbrirDados2.Add_Click({ Start-Process explorer.exe $DataDir })
$btnLimparHistAtiv.Add_Click({ if (Confirm 'Apagar o histórico da barra de Atividade e o arquivo de log?' -Titulo 'Limpar histórico' -Botao 'Apagar') { try { $txtLog.Clear(); [void]$script:LogTudo.Clear(); if (Test-Path $LogFile) { Clear-Content $LogFile -EA SilentlyContinue } } catch {}; Log 'Histórico de atividade limpo.' } })
$btnAtalhoIniciar.Add_Click({
    try { $dir = Join-Path ([Environment]::GetFolderPath('Programs')) 'ROdin.lnk'; $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut($dir)
        $l.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"; $l.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$script:OdinPs1`""; $l.WorkingDirectory = $OdinDir
        $ico = Join-Path $DataDir 'odin.ico'; if (Test-Path $ico) { $l.IconLocation = $ico }; $l.Save(); Log 'Atalho criado no Menu Iniciar (procure por ROdin).' } catch { Log "Não foi possível criar o atalho: $($_.Exception.Message)" } })
$chkIniciarAtraso.Add_Click({
    $script:Cfg.IniciarAtraso = [bool]$chkIniciarAtraso.IsChecked; Save-Cfg
    if ($chkIniciarWin.IsChecked) { $tr = New-ScheduledTaskTrigger -AtLogOn -User ([Security.Principal.WindowsIdentity]::GetCurrent().Name); if ($chkIniciarAtraso.IsChecked) { $tr.Delay = 'PT1M' }; [void](Set-OdinTask 'Iniciar com o Windows' '-Bandeja' $tr $true) } })
foreach ($p in @(@($chkAlertaDisco, 'AlertaDisco', $true), @($chkAlertaSmart, 'AlertaSmart', $true), @($chkAlertaStartup, 'AlertaStartup', $false), @($chkAlertaJogo, 'SilenciarJogo', $true), @($chkHotAbrir, 'HotAbrir', $true), @($chkHotPartida, 'HotPartida', $false))) {
    $k = $p[1]; $p[0].IsChecked = if ($script:Cfg.ContainsKey($k)) { [bool]$script:Cfg[$k] } else { $p[2] }; $p[0].Tag = $k
    $p[0].Add_Click({ param($s) $script:Cfg[[string]$s.Tag] = [bool]$s.IsChecked; Save-Cfg; if ("$($s.Tag)" -like 'Hot*') { Register-Atalhos } }) }
$chkIniciarAtraso.IsChecked = [bool]$script:Cfg.IniciarAtraso
$btnCfgExportar.Add_Click({
    $d = New-Object Microsoft.Win32.SaveFileDialog; $d.Filter = 'Configurações do ROdin|*.rodincfg'; $d.FileName = "ROdin-config-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd).rodincfg"
    if (-not $d.ShowDialog()) { return }
    try { $tmp = Join-Path $env:TEMP ("rodincfg-" + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        Get-ChildItem -LiteralPath $DataDir -File -EA SilentlyContinue | Where-Object { $_.Extension -in '.json', '.rodintheme', '.odintheme', '.txt' -and $_.Length -lt 20MB -and $_.Name -notlike '*.log' } | Copy-Item -Destination $tmp -Force
        if (Test-Path $d.FileName) { Remove-Item $d.FileName -Force }
        Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::CreateFromDirectory($tmp, $d.FileName); Remove-Item $tmp -Recurse -Force -EA SilentlyContinue
        Log "Configurações exportadas: $($d.FileName)" } catch { Log "Não foi possível exportar: $($_.Exception.Message)" } })
$btnCfgImportar.Add_Click({
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Configurações do ROdin|*.rodincfg'; if (-not $d.ShowDialog()) { return }
    if (-not (Confirm 'Importar vai substituir as configurações atuais do ROdin (tema, perfis, kits, alertas). O ROdin precisa ser reaberto depois. Continuar?' -Titulo 'Importar configurações' -Botao 'Importar')) { return }
    try { Add-Type -AssemblyName System.IO.Compression.FileSystem; $z = [IO.Compression.ZipFile]::OpenRead($d.FileName)
        foreach ($e in $z.Entries) { if ($e.Name -and $e.FullName -notmatch '\.\.' -and $e.Name -match '\.(json|rodintheme|odintheme)$') { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $DataDir $e.Name), $true) } }; $z.Dispose()
        Show-Aviso 'Configurações importadas. Feche e abra o ROdin para aplicar tudo.' } catch { Log "Não foi possível importar: $($_.Exception.Message)" } })
$btnRelatarGh.Add_Click({
    $ult = @("$($script:LogTudo)" -split "`r?`n" | Where-Object { $_ } | Select-Object -Last 15) -join "`n"
    $corpo = "**O que aconteceu:**`n`n`n**Versão:** ROdin $OdinVersion`n**Windows:** $([Environment]::OSVersion.VersionString)`n`n**Últimas linhas da Atividade:**`n``````n$ult`n``````"
    if ($corpo.Length -gt 6000) { $corpo = $corpo.Substring(0, 6000) }
    Start-Process ("https://github.com/$OdinRepo/issues/new?title=" + [uri]::EscapeDataString('Problema: ') + '&body=' + [uri]::EscapeDataString($corpo)) })
$btnNovidades.Add_Click({ Start-Process "https://github.com/$OdinRepo/releases" })
# atalhos globais (Ctrl+Alt+R / Ctrl+Alt+P)
try { Add-TypeCache 'Atalhos' @'
using System; using System.Runtime.InteropServices; using System.Collections.Generic;
public static class RodinHot {
    [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
    [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    public static int Frente() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return (int)p; }
    static Queue<int> q = new Queue<int>();
    public static IntPtr Hook(IntPtr hwnd, int msg, IntPtr w, IntPtr l, ref bool handled) { if (msg == 0x312 && w.ToInt64() >= 701 && w.ToInt64() <= 703) { lock (q) q.Enqueue(w.ToInt32()); handled = true; } return IntPtr.Zero; }
    public static int Take() { lock (q) { return q.Count > 0 ? q.Dequeue() : 0; } }
}
'@ } catch {}
$script:HotHwnd = [IntPtr]::Zero
function Register-Atalhos {
    try {
        if ($script:HotHwnd -eq [IntPtr]::Zero) {
            $script:HotHwnd = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle; if ($script:HotHwnd -eq [IntPtr]::Zero) { return }
            $script:HotHook = [RodinHot].GetMethod('Hook').CreateDelegate([System.Windows.Interop.HwndSourceHook]); [System.Windows.Interop.HwndSource]::FromHwnd($script:HotHwnd).AddHook($script:HotHook)
            $script:HotTimer = New-Object Windows.Threading.DispatcherTimer; $script:HotTimer.Interval = [TimeSpan]::FromMilliseconds(150)
            $script:HotTimer.Add_Tick({ $id = [RodinHot]::Take(); while ($id) {
                if ($id -eq 701) { $win.Show(); if ($win.WindowState -eq 'Minimized') { $win.WindowState = 'Normal' }; $win.Activate() | Out-Null; $win.Topmost = $true; $win.Topmost = $false }
                elseif ($id -eq 702) { if ($script:Partida) { Stop-Partida } else { Start-Partida } }
                elseif ($id -eq 703) { try { Invoke-MpAtalho } catch { Write-ErroTela 'Teste de mapas' $_ } }
                $id = [RodinHot]::Take() } }); $script:HotTimer.Start() }
        [void][RodinHot]::UnregisterHotKey($script:HotHwnd, 701); [void][RodinHot]::UnregisterHotKey($script:HotHwnd, 702)
        if ($chkHotAbrir.IsChecked) { if (-not [RodinHot]::RegisterHotKey($script:HotHwnd, 701, 0x4003, 0x52)) { Log 'Ctrl+Alt+R já está em uso por outro programa.' } }
        if ($chkHotPartida.IsChecked) { if (-not [RodinHot]::RegisterHotKey($script:HotHwnd, 702, 0x4003, 0x50)) { Log 'Ctrl+Alt+P já está em uso por outro programa.' } }
    } catch {}
}
$win.Add_SourceInitialized({ Register-Atalhos })
$btnAbrirLog.Add_Click({ Start-Process notepad.exe $LogFile })

# fim: Configuracoes

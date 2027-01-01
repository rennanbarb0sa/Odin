# ROdin - Limpeza de temporários e sobras.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= LIMPEZA
function Get-CleanCats([switch]$Todas) {
    $L = $env:LOCALAPPDATA
    $all = @(
        @{ Id = 'temp';    Box = $cTemp;    Nome = 'Temporários do usuário';  Paths = @($env:TEMP) }
        @{ Id = 'wintemp'; Box = $cWinTemp; Nome = 'Temporários do Windows';  Paths = @("$env:SystemRoot\Temp") }
        @{ Id = 'wu';      Box = $cWU;      Nome = 'Cache do Windows Update'; Paths = @("$env:SystemRoot\SoftwareDistribution\Download") }
        @{ Id = 'lixeira'; Box = $cRecycle; Nome = 'Lixeira';                 Paths = @('C:\$Recycle.Bin') }
        @{ Id = 'thumb';   Box = $cThumb;   Nome = 'Cache de miniaturas';     Paths = @("$L\Microsoft\Windows\Explorer\thumbcache_*.db", "$L\Microsoft\Windows\Explorer\iconcache_*.db") }
        @{ Id = 'crash';   Box = $cCrash;   Nome = 'Relatórios de erro e dumps'; Paths = @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$L\CrashDumps", "$env:SystemRoot\Minidump") }
        @{ Id = 'shader';  Box = $cShader;  Nome = 'Cache de shaders';        Paths = @("$L\D3DSCache", "$L\NVIDIA\DXCache", "$L\NVIDIA\GLCache", "$L\AMD\DxCache", "$L\AMD\DxcCache", "$L\AMD\VkCache") }
        @{ Id = 'browser'; Box = $cBrowser; Nome = 'Cache dos navegadores';   Paths = @("$L\Google\Chrome\User Data\*\Cache", "$L\Google\Chrome\User Data\*\Code Cache", "$L\Microsoft\Edge\User Data\*\Cache", "$L\Microsoft\Edge\User Data\*\Code Cache", "$L\Mozilla\Firefox\Profiles\*\cache2") }
        @{ Id = 'downloads'; Box = $cDown; Nome = 'Instaladores antigos em Downloads'; Paths = @('downloads') }
        @{ Id = 'winold';  Box = $cWinOld;  Nome = 'Windows.old';             Paths = @("$env:SystemDrive\Windows.old") }
    )
    if ($Todas) { return @($all | ForEach-Object { @{ Id = $_.Id; Nome = $_.Nome; Paths = $_.Paths } }) }
    @($all | Where-Object { $_.Box.IsChecked } | ForEach-Object { @{ Id = $_.Id; Nome = $_.Nome; Paths = $_.Paths } })
}
$jobLimpeza = {
    $total = 0
    $dl = [Environment]::GetFolderPath('UserProfile') + '\Downloads'
    # >>> arqs
    function Arqs($c) {
        if ($c.Id -in 'temp', 'wintemp') { return @(Get-TempArquivos $c.Paths) }
        # Clear-RecycleBin esvazia a Lixeira desta conta em todas as unidades: a medida olha as mesmas pastas
        if ($c.Id -eq 'lixeira') { $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value; $c = @{ Id = 'lixeira'; Paths = @([IO.DriveInfo]::GetDrives() | Where-Object { "$($_.DriveType)" -in 'Fixed', 'Removable' -and $_.IsReady } | ForEach-Object { Join-Path $_.Name "`$Recycle.Bin\$sid" }) } }
        if ($c.Id -eq 'downloads') { return @(Get-ChildItem -LiteralPath $dl -File -Force -EA SilentlyContinue | Where-Object { $_.Extension -match '^\.(exe|msi|iso|msix|appx)$' -and $_.LastWriteTime -lt (Get-Date).AddDays(-30) }) }
        # Resolve antes de entrar: com -Path e -Recurse, uma pasta que não existe faz o PowerShell procurar o nome dela na pasta de cima inteira (minutos no C:\Windows)
        $r = @(); foreach ($p in $c.Paths) { foreach ($q in @(Resolve-Path -Path $p -EA Ignore)) { $r += @(Get-ChildItem -LiteralPath $q.ProviderPath -Recurse -Force -File -EA Ignore) } }; $r   # pasta negada é normal aqui: não vai para o erros.txt
    }
    # >>> arqs-fim
    # >>> takeown-sim
    # a letra do "sim" do takeown muda com o idioma do Windows (Y, S, J, O): descobre numa pasta vazia
    function Get-TakeownSim {
        $t = Join-Path $env:TEMP ('rodin-sim-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $t -Force | Out-Null
        try { foreach ($r in 'Y', 'S', 'J', 'O') { & takeown.exe /F $t /R /A /D $r 2>&1 | Out-Null; if ($LASTEXITCODE -eq 0) { return $r } }; 'Y' } finally { Remove-Item -LiteralPath $t -Recurse -Force -EA SilentlyContinue }
    }
    # >>> takeown-sim-fim
    function Size($c) { [double](@(Arqs $c) | Measure-Object Length -Sum).Sum }
    foreach ($c in $Arg.Cats) {
        $antes = Size $c
        if ($Arg.Modo -eq 'analisar') { Send 'LimpezaCat' @{ Id = $c.Id; Bytes = $antes }; $total += $antes; continue }
        if ($c.Id -eq 'wu') { Stop-Service wuauserv, bits -Force -EA SilentlyContinue }
        if ($c.Id -eq 'lixeira') { Clear-RecycleBin -Force -EA SilentlyContinue }
        elseif ($c.Id -eq 'downloads') { Arqs $c | Remove-Item -Force -EA SilentlyContinue }
        elseif ($c.Id -eq 'winold') { $wo = "$env:SystemDrive\Windows.old"; if (Test-Path -LiteralPath $wo) { & takeown.exe /F $wo /R /A /D (Get-TakeownSim) 2>&1 | Out-Null; & icacls.exe $wo /grant '*S-1-5-32-544:F' /T /C /Q 2>&1 | Out-Null; Remove-Item -LiteralPath $wo -Recurse -Force -EA SilentlyContinue; if (Test-Path -LiteralPath $wo) { Log '  Windows.old: uma parte não saiu. Termine em Configurações > Sistema > Armazenamento > Arquivos temporários.' } } }
        elseif ($c.Id -in 'temp', 'wintemp') { @(Get-TempVelho $c.Paths) | Remove-Item -Recurse -Force -EA SilentlyContinue }
        else { foreach ($p in $c.Paths) { Get-ChildItem -Path $p -Force -EA SilentlyContinue | Remove-Item -Recurse -Force -EA SilentlyContinue } }
        if ($c.Id -eq 'wu') { Start-Service wuauserv, bits -EA SilentlyContinue; try { Delete-DeliveryOptimizationCache -Force -EA Stop } catch {} }
        $lib = [math]::Max(0, $antes - (Size $c)); $total += $lib
        Send 'LimpezaCat' @{ Id = $c.Id; Bytes = (Size $c) }
        Log ("  {0}: {1} liberados" -f $c.Nome, (Fmt $lib))
    }
    Send 'Limpeza' @{ Modo = $Arg.Modo; Total = $total }
}
$script:LimpTam = @{}
function Update-LimpTotal {
    $sel = @(Get-CleanCats); $tot = 0; foreach ($c in $sel) { $tot += [double]$script:LimpTam[$c.Id] }
    $tLimpTotal.Text = if ($script:LimpTam.Count) { Fmt $tot } else { '--' }
    $btnLimpar.Content = if ($script:LimpTam.Count -and $tot -gt 0) { "Limpar $(Fmt $tot)" } else { 'Limpar selecionados' }
    try {
        $c = Get-PSDrive C -EA Stop; $tLimpezaRes.Text = "Disco C: com $(Fmt $c.Free) livres" + $(if ($tot -gt 0) { " → $(Fmt ($c.Free + $tot)) depois" } else { '' })
        $q = Get-LimpBarra $c.Used $c.Free $tot; for ($i = 0; $i -lt 3; $i++) { $gLimpBar.ColumnDefinitions[$i].Width = New-Object Windows.GridLength $q[$i], 'Star' }
    } catch {}
    $sg = 0.0; foreach ($k in 'temp', 'wintemp', 'wu', 'thumb', 'crash') { $sg += [double]$script:LimpTam[$k] }; $tLimpSeg.Text = if ($script:LimpTam.Count) { Fmt $sg } else { '' }
}
# >>> limpeza
# partes da barra do disco: em uso depois da limpeza, o que sai e o que já está livre
function Get-LimpBarra([double]$Uso, [double]$Livre, [double]$Sai) { $t = [math]::Max(1.0, $Uso + $Livre); $s = [math]::Max(0.0, [math]::Min($Uso, $Sai)); $p = if ($s -gt 0) { [math]::Max(0.8, 100.0 * $s / $t) } else { 0 }; @([math]::Max(0.0, 100 * $Uso / $t - $p), $p, (100 * $Livre / $t)) }
# itens sem nada para limpar saem da lista e viram uma linha só no fim (menos de 1 KB conta como nada)
function Get-LimpVazios($Tam, $Cats) { @($Cats | Where-Object { $Tam.ContainsKey($_.Id) -and [double]$Tam[$_.Id] -lt 1KB }) }
# >>> limpeza-fim
function Show-LimpItens {
    $cs = @(Get-CleanCats -Todas); $vz = @(Get-LimpVazios $script:LimpTam $cs); foreach ($c in $cs) { $el = $win.FindName("li_$($c.Id)"); if ($el) { $el.Visibility = if (@($vz | Where-Object { $_.Id -eq $c.Id }).Count) { 'Collapsed' } else { 'Visible' } } }
    $spLimpConf.Visibility = if (@($vz | Where-Object { $_.Id -in 'downloads', 'lixeira', 'shader', 'browser', 'winold' }).Count -eq 5) { 'Collapsed' } else { 'Visible' }; $bdLimpConf.Visibility = $spLimpConf.Visibility
    $tLimpVazios.Visibility = if ($vz.Count) { 'Visible' } else { 'Collapsed' }; $tLimpVazios.Text = "Sem nada para limpar: $((@($vz | ForEach-Object { $_.Nome }) -join ', '))."
    $nv = @(Get-Process -Name chrome, msedge, firefox -EA SilentlyContinue).Count -gt 0; $tg_browser.Child.Text = if ($nv) { 'navegador aberto' } else { 'seguro com ele fechado' }
}
function Show-LimpAuto {
    $l = [bool]$script:Cfg.Manut; $tLimpAuto.Text = if ($l) { 'ligada' } else { 'desligada' }; $bdLimpAuto.Background = Brush $(if ($l) { '#1F2F25' } else { '#1E1E22' }); $tLimpAuto.Foreground = Brush $(if ($l) { '#86EFAC' } else { '#C5C5C5' })
    $d = @{ Sunday = 'Todo domingo'; Monday = 'Toda segunda'; Tuesday = 'Toda terça'; Wednesday = 'Toda quarta'; Thursday = 'Toda quinta'; Friday = 'Toda sexta'; Saturday = 'Todo sábado' }["$($script:Cfg.ManutDia)"]
    $tLimpAutoInfo.Text = if ($l) { "$d às $($script:Cfg.ManutHora), limpa os itens seguros e atualiza os programas." } else { 'Uma vez por semana, limpa os itens seguros e atualiza os programas.' }
}
function Show-LimpHist {
    $h = @(@($script:Cfg.LimpezaHist) | Where-Object { $_ })
    $tot = ($h | Measure-Object Bytes -Sum).Sum
    $tLimpHistTot.Text = Fmt ([double]$tot)
    Show-LimpAuto
    $tLimpHistInfo.Text = if ($h.Count) { "em $($h.Count) $(if ($h.Count -gt 1) { 'limpezas' } else { 'limpeza' }) · última em $($h[-1].Data) ($(Fmt ([double]$h[-1].Bytes)))" } else { 'Nenhuma limpeza ainda.' }
}
$Handlers['LimpezaCat'] = { param($v) $script:LimpTam[$v.Id] = [double]$v.Bytes; $tb = $win.FindName("sz_$($v.Id)"); if ($tb) { $tb.Text = if ($v.Id -eq 'winold' -and $v.Bytes -eq 0) { '—' } else { Fmt $v.Bytes } }; Update-LimpTotal; if ($script:LimpTam.Count -ge 10) { Show-LimpItens } }
$Handlers['Limpeza'] = { param($v)
    if ($v.Modo -eq 'limpar') {
        $l = @(@($script:Cfg.LimpezaHist) | Where-Object { $_ }) + [pscustomobject]@{ Data = (Get-Date -Format 'dd/MM'); Bytes = [double]$v.Total }
        $script:Cfg.LimpezaHist = @($l | Select-Object -Last 50); Save-Cfg; Show-LimpHist
        Log ("Limpeza: {0} liberados (arquivos em uso ficam para depois)." -f (Fmt $v.Total))
        Start-Task 'Análise de limpeza' $jobLimpeza @{ Modo = 'analisar'; Cats = (Get-CleanCats -Todas) }
    }
}
foreach ($cb in @($cTemp, $cWinTemp, $cWU, $cThumb, $cCrash, $cRecycle, $cShader, $cBrowser, $cDown, $cWinOld)) { $cb.Add_Click({ Update-LimpTotal }) }
$tg_downloads.Add_MouseLeftButtonUp({ param($o, $e) $e.Handled = $true
    $dl = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads'; $l = @(Get-ChildItem -LiteralPath $dl -File -Force -EA SilentlyContinue | Where-Object { $_.Extension -match '^\.(exe|msi|iso|msix|appx)$' -and $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | Sort-Object Length -Descending)
    if (-not $l.Count) { Show-Aviso 'Nenhum instalador com mais de 30 dias em Downloads.' 'Instaladores antigos'; return }
    if (Confirm ((@($l | Select-Object -First 12 | ForEach-Object { "• $($_.Name), $(Fmt $_.Length)" }) -join "`n") + $(if ($l.Count -gt 12) { "`n... e mais $($l.Count - 12)" } else { '' })) -Titulo "Instaladores antigos ($($l.Count))" -Botao 'Abrir a pasta') { Start-Process explorer.exe "`"$dl`"" } })
$btnAnalisarLimpeza.Add_Click({ Start-Task 'Análise de limpeza' $jobLimpeza @{ Modo = 'analisar'; Cats = (Get-CleanCats -Todas) } })
$btnLimpar.Add_Click({
    $sel = @(Get-CleanCats); if (-not $sel.Count) { Log 'Marque o que quer limpar.'; return }
    $extra = if ($cWinOld.IsChecked) { "`n`nWindows.old: depois disso não dá para voltar para a versão anterior do Windows." } else { '' }
    if (Confirm "Limpar $($sel.Count) item(ns)? Seus documentos não são tocados.$extra" -Titulo 'Limpeza' -Botao 'Limpar') { Start-Task 'Limpeza' $jobLimpeza @{ Modo = 'limpar'; Cats = $sel } }
})
$btnDismVer.Add_Click({ Start-Console 'Quanto a limpeza profunda libera (DISM)' 'DISM /Online /Cleanup-Image /AnalyzeComponentStore' })
$btnDismClean.Add_Click({ Start-Console 'Limpeza profunda (DISM)' 'DISM /Online /Cleanup-Image /StartComponentCleanup' })
$btnLimpAuto.Add_Click({ Go-Page 'pConfig|manut' })

# fim: Limpeza

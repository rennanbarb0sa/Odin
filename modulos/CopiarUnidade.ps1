# ROdin - Backup: copiar uma unidade inteira (robocopy).
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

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
    $info = $wp.Tag; if (-not (@($info.Abas | ForEach-Object { $_[0] }) -contains $nome)) { $nome = $info.Abas[0][0] }; $info.Atual = $nome; $script:AbaSozinha = $null
    foreach ($a in $info.Abas) { foreach ($el in @($a[1])) { if ($el) { $el.Visibility = 'Collapsed' } } }
    foreach ($a in $info.Abas) { if ($a[0] -eq $nome) { foreach ($el in @($a[1])) { if ($el) { $el.Visibility = 'Visible' } } } }
    foreach ($b in $wp.Children) { if ($b.Tag.N -eq $nome) { $b.ClearValue([Windows.FrameworkElement]::StyleProperty) } else { $b.Style = $win.FindResource('Ghost') } }
    if ($info.Chave) { $script:Cfg["Aba$($info.Chave)"] = $nome }
    # aba nova começa do topo
    $pr = $wp; while ($pr -and $pr -isnot [Windows.Controls.ScrollViewer]) { $pr = [Windows.LogicalTreeHelper]::GetParent($pr) }; if ($pr) { $pr.ScrollToTop() }
    # na aba Relógio, os cartões do celular saem da tela
    if ($info.Chave -eq 'Mobile') { foreach ($el in $bdMobHero, $bdMobRodape, $spApkMob) { $el.Visibility = $(if ($nome -eq 'Relógio') { 'Collapsed' } else { 'Visible' }) }; $spApkRel.Visibility = $(if ($nome -eq 'Relógio') { 'Visible' } else { 'Collapsed' }) }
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
    if ($tag -match '^(\w+)\|(\w+)$' -and $script:PagAbas[$matches[1]]) { $pa = $script:PagAbas[$matches[1]]; $ab = $matches[2]; Go-Page $matches[1]; if ($pa.Ids[$ab]) { Set-SubAba $pa.Wp $pa.Ids[$ab] }; return }
    foreach ($it in $Nav.Items) { if ($it.Tag -eq $tag) { $Nav.SelectedItem = $it; try { $it.BringIntoView() } catch {}; return } }
    foreach ($it in $Nav.Items) { if ("$($it.Tag)" -like "$tag|*") { $Nav.SelectedItem = $it; try { $it.BringIntoView() } catch {}; return } }
}
$btnNetSpeed.Add_Click({ Go-Page 'pRede|vel' })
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
        [void]$av.Add(@{ T = $(if ($ub -eq [datetime]::MinValue) { 'O Windows não está medindo o tempo de boot.' } else { "Tempo de boot sem medição desde $($ub.ToString('dd/MM'))." }); S = 'Tempo de boot sem medição'; B = 'Ver'; A = { Go-Page 'pInicializacao|boot' } })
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
# gráfico, programas e discos lado a lado; o que estiver escondido em Personalizar cede o lugar (na janela estreita, um embaixo do outro)
function Set-PainelColunas {
    $um = [bool]$script:PagEstreita; $u = $bdUso.Visibility -eq 'Visible'; $t = $bdTop.Visibility -eq 'Visible'; $gl = { param($v) New-Object Windows.GridLength $v, 'Star' }
    $gPnEsq.ColumnDefinitions[0].Width = & $gl $(if ($um) { 1 } elseif ($u) { 4 } else { 0 }); $gPnEsq.ColumnDefinitions[1].Width = & $gl $(if ($um -or -not $t) { 0 } else { 5.6 })
    [Windows.Controls.Grid]::SetColumn($bdTop, [int](-not $um)); [Windows.Controls.Grid]::SetRow($bdTop, [int]$um)
    $gPnA.ColumnDefinitions[0].Width = & $gl $(if ($um -or $u -or $t) { 5 } else { 0 })
}
function Apply-PainelOcultos { $oc = @($script:Cfg.PainelOcultos); $cs = Get-PainelCartoes; foreach ($k in $cs.Keys) { foreach ($c in $cs[$k]) { if ($c) { $c.Visibility = if ($oc -contains $k) { 'Collapsed' } else { 'Visible' } } } }; $bdOutros.Visibility = if (@('Unidades', 'Rede', 'Monitor' | Where-Object { $oc -notcontains $_ }).Count) { 'Visible' } else { 'Collapsed' }; Set-PainelColunas }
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

# fim: CopiarUnidade

# ROdin - Discos: formatar e preparar unidades.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= DISCOS
$script:OdinPath = $script:OdinPs1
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
    if (-not $script:TarefasConferidas -and $script:tick -ge 40 -and -not $script:Portatil) { $script:TarefasConferidas = $true; Start-Task 'Conferir tarefas do ROdin' $jobTarefas @{ Exe = $(if (Test-Path -LiteralPath (Join-Path $OdinDir 'ROdin.exe')) { Join-Path $OdinDir 'ROdin.exe' } else { '' }); Ps1 = $script:OdinPs1; Dir = $OdinDir; Seguro = (Test-RodinPastaSegura) } }
    elseif ($script:PreCarregado -and $script:PreMontar.Count -and $script:tick % 3 -eq 0) { Invoke-Etapa 'Pré-montar páginas' { Invoke-PreMontar } }
    if ($script:MotoresParaBaixar.Count -and $script:tick -ge 20) { $nm = @($script:MotoresParaBaixar | Select-Object -Unique | ForEach-Object { $script:MotoresOficiais[$_].Nome }) -join ', '; $script:MotoresParaBaixar = @(); [void](Add-Aviso 'Programas para baixar de novo' "Por segurança, o ROdin agora só usa programas baixados e conferidos por ele. Baixe de novo quando precisar (uma vez só, o botão aparece na própria tela): $nm.") }
    if (-not $script:ExcConferidas -and $script:tick -ge 50) { $script:ExcConferidas = $true; Start-ConferirExcecoes }
    if (-not $script:WinRing0Conferido -and $script:tick -ge 60) { $script:WinRing0Conferido = $true; Start-Task 'Conferir driver WinRing0' $jobWinRing0 }
    if ($script:tick % 10 -eq 5) { Invoke-Etapa 'Conta de luz' { Add-Energia; if ($pLuz.Visibility -eq 'Visible') { if ($script:tick % 60 -eq 5) { Show-Luz } else { Show-LuzAgora } } } }
    if ($script:tick % 2 -eq 0) { Invoke-Etapa 'Painel' { Update-Painel }; Invoke-Etapa 'Gráficos e alertas' { Update-Extras }; Invoke-Etapa 'Pendrive conectado' { Check-Usb } }
    if ($script:tick % 10 -eq 0) { Invoke-Etapa 'Modo Partida' { Watch-Partida; Watch-AutoPartida }; Invoke-Etapa 'Jogos' { Watch-Jogos } }
    $Sync.TickEtapa = ''; $Sync.TickIni = $null
})

# fim: Discos

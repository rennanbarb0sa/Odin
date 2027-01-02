# ROdin - aparência da janela, temas e menus.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= LAYOUT WINDOWS 11
$NavDef = @(
    @('INÍCIO', @(,@('pPainel', 'E80F', 'Painel'))),
    @('MEU PC', @(@('pMeuPC', 'E770', 'Ficha do PC'), @('pLinha', 'E81C', 'Linha do tempo'), @('pLuz', 'E82F', 'Conta de luz'), @('pLimpeza', 'E74D', 'Limpeza'), @('pOtimizar', 'E7FC', 'Central de jogos', 'dentro', @(@('pPartida', 'E7FC', 'Modo Partida'), @('pOverlay', 'E890', 'Overlay'), @('pDesempenho', 'E9D9', 'Desempenho'))), @('pInicializacao', 'E7E8', 'Inicialização'), @('pArquivos', 'E8B7', 'Arquivos'), @('pDiscos', 'EDA2', 'Discos'))),
    @('MÍDIA E DOCUMENTOS', @(@('pConversor|conv', 'E8AB', 'Converter'), @('pConversor|pdf', 'E8A5', 'Documentos'), @('pConversor|dl', 'E896', 'Downloads'), @('pGravar', 'E714', 'Gravar tela'))),
    @('PROGRAMAS', @(@('pProgramas', 'E719', 'Programas'), @('pDesinstalar', 'E71D', 'Desinstalador'))),
    @('MANUTENÇÃO', @(@('pBackup', 'E74E', 'Backup e formatação'), @('pReparo', 'E90F', 'Reparo e segurança'), @('pRede', 'E701', 'Rede e internet'), @('pDrivers', 'E896', 'Drivers'), @('pPerifericos', 'E765', 'Periféricos'))),
    @('DISPOSITIVOS', @(,@('pDispositivos', 'E772', 'Dispositivos Android', @(@('pAndroid', 'E8EA', 'Celular e tablet'), @('pTv', 'E7F4', 'TV e TV Box'))))),
    @('RODIN', @(@('pPendrive', 'E88E', 'Pendrive ROdin'), @('pConfig', 'E713', 'Configurações')))
)
# todas as páginas, com as de dentro das pastas (para a busca, o "onde estou" e a bandeja)
$script:NavPaginas = @(foreach ($g in $NavDef) { foreach ($it in $g[1]) {
            , @($it[0], $it[1], $it[2], $g[0])
            if ($it[3] -eq 'dentro') { foreach ($f in $it[4]) { , @($f[0], $f[1], $f[2], $it[2]) } }
            if ($it.Count -ge 4 -and $it[3] -is [array]) { foreach ($f in $it[3]) { if ($f[3] -ne 'breve') { , @($f[0], $f[1], $f[2], $it[2]) } } }
        } })
$NavColors = @{ pPainel = '#3B82F6'; pPartida = '#A855F7'; pOverlay = '#06B6D4'; pDesempenho = '#F97316'; pMeuPC = '#06B6D4'; pLinha = '#8B5CF6'; pLuz = '#EAB308'; pLimpeza = '#10B981'; pOtimizar = '#F59E0B'
    pInicializacao = '#EF4444'; pArquivos = '#EAB308'; pConversor = '#D946EF'; pGravar = '#FF5C6C'; pDiscos = '#84CC16'; pProgramas = '#6366F1'; pDesinstalar = '#EC4899'; pBackup = '#8B5CF6'; pReparo = '#F43F5E'
    pRede = '#0EA5E9'; pPendrive = '#60CDFF'; pDrivers = '#3B82F6'; pPerifericos = '#14B8A6'; pDispositivos = '#22C55E'; pAndroid = '#22C55E'; pTv = '#7C3AED'; pConfig = '#64748B' }
$script:NavTexts = New-Object System.Collections.ArrayList
$script:NavHeaders = New-Object System.Collections.ArrayList
$script:NavFirst = $null
$script:NavGlyphs = @{}
$script:NavBadges = @{}
$script:NavFilhos = New-Object System.Collections.ArrayList; $script:NavDentro = New-Object System.Collections.ArrayList; $script:NavPai = @{}
$script:NavPastaAberta = -not [bool]$script:Cfg.NavPastaFechada
function New-NavItem($it, [bool]$filho) {
    $li = New-Object Windows.Controls.ListBoxItem; $li.Style = $win.FindResource('NavItem'); $li.Tag = $it[0]; $li.ToolTip = $it[2]
    $sp = New-Object Windows.Controls.DockPanel; $sp.LastChildFill = $true
    # contador à direita (GB para limpar, atualizações, drivers com problema...)
    $bdg = New-Object Windows.Controls.Border; $bdg.CornerRadius = 9; $bdg.Padding = '7,1'; $bdg.Margin = '6,0,0,0'; $bdg.VerticalAlignment = 'Center'; $bdg.Visibility = 'Collapsed'
    $bdg.Background = Brush '#2C2C32'; $bdgT = New-Object Windows.Controls.TextBlock; $bdgT.FontSize = 11; $bdgT.Foreground = Brush '#B9B9C2'; $bdg.Child = $bdgT
    [Windows.Controls.DockPanel]::SetDock($bdg, 'Right'); [void]$sp.Children.Add($bdg); $script:NavBadges[$it[0]] = $bdg
    if ($it.Count -ge 4 -and $it[3] -is [array]) {
        # pasta: setinha para abrir e fechar
        $sv = New-Object Windows.Controls.TextBlock; $sv.Text = [string][char]$(if ($script:NavPastaAberta) { 0xE70D } else { 0xE76C }); $sv.FontFamily = $win.FindResource('Icons'); $sv.FontSize = 10
        $sv.Foreground = Brush '#9D9D9D'; $sv.VerticalAlignment = 'Center'; $sv.Margin = '6,0,2,0'; $sv.Padding = '4'; $sv.Background = [Windows.Media.Brushes]::Transparent; $sv.Cursor = 'Hand'; $sv.ToolTip = 'Abrir ou fechar'
        $sv.Add_PreviewMouseLeftButtonDown({ param($s, $e) $e.Handled = $true; Set-NavPasta (-not $script:NavPastaAberta) })
        [Windows.Controls.DockPanel]::SetDock($sv, 'Right'); [void]$sp.Children.Add($sv); $script:NavSeta = $sv
    }
    $ic = New-Object Windows.Controls.Border; $ic.Width = 28; $ic.Height = 28; $ic.VerticalAlignment = 'Center'; $ic.Background = [Windows.Media.Brushes]::Transparent
    $gl = New-Object Windows.Controls.TextBlock; $gl.Text = [string][char][Convert]::ToInt32($it[1], 16); $gl.FontFamily = $win.FindResource('Icons'); $gl.FontSize = $(if ($filho) { 14 } else { 16 })
    $gl.Foreground = Brush '#C5C5C5'; $gl.HorizontalAlignment = 'Center'; $gl.VerticalAlignment = 'Center'; $ic.Child = $gl
    $script:NavGlyphs[$it[0]] = $gl
    $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $it[2]; $tx.Tag = $it[0]; $tx.Margin = '12,0,0,0'; $tx.VerticalAlignment = 'Center'; $tx.TextTrimming = 'CharacterEllipsis'
    if ($filho) { $tx.FontSize = 13.5 }
    [Windows.Controls.DockPanel]::SetDock($ic, 'Left'); [void]$sp.Children.Add($ic); [void]$sp.Children.Add($tx); $li.Content = $sp
    [void]$Nav.Items.Add($li); [void]$script:NavTexts.Add($tx)
    if ($filho) {
        $li.Margin = '30,1,8,1'; $li.MinHeight = 0; [void]$script:NavFilhos.Add($li)
        if (-not $script:NavPastaAberta) { $li.Visibility = 'Collapsed' }
        if ($it.Count -ge 4 -and $it[3] -eq 'breve') { $li.IsEnabled = $false; $li.Opacity = 0.6; $li.ToolTip = "$($it[2]): em breve"; $bdg.Child.Text = 'em breve'; $bdg.Tag = 'em breve'; $bdg.Visibility = 'Visible'; $bdg.BorderBrush = Brush '#3A3A42'; $bdg.BorderThickness = 1; $bdg.Background = [Windows.Media.Brushes]::Transparent }
    }
    if (-not $script:NavFirst) { $script:NavFirst = $li }
    if ($it.Count -ge 4 -and $it[3] -is [array]) { foreach ($f in $it[3]) { New-NavItem $f $true } }
    # páginas que ficam dentro de outra: não aparecem no menu, só na busca e nas abas da página
    if ($it[3] -eq 'dentro') { foreach ($f in $it[4]) { New-NavItem $f $false; $x = $Nav.Items[$Nav.Items.Count - 1]; $x.Visibility = 'Collapsed'; [void]$script:NavDentro.Add($x); $script:NavPai[$f[0]] = $it[0] } }
}
function Set-NavPasta([bool]$aberta) {
    $script:NavPastaAberta = $aberta
    foreach ($li in $script:NavFilhos) { $li.Visibility = if ($aberta) { 'Visible' } else { 'Collapsed' } }
    if ($script:NavSeta) { $script:NavSeta.Text = [string][char]$(if ($aberta) { 0xE70D } else { 0xE76C }) }
    if ([bool]$script:Cfg.NavPastaFechada -ne (-not $aberta)) { $script:Cfg.NavPastaFechada = -not $aberta; try { Save-Cfg } catch {} }
}
foreach ($g in $NavDef) {
    $h = New-Object Windows.Controls.ListBoxItem; $h.Style = $win.FindResource('NavHeader')
    $ht = New-Object Windows.Controls.TextBlock; $ht.Text = $g[0]; $ht.Tag = $g[0]; $ht.FontSize = 11; $ht.FontWeight = 'SemiBold'; $ht.Foreground = Brush '#9D9D9D'
    $h.Content = $ht; [void]$Nav.Items.Add($h); [void]$script:NavHeaders.Add($ht)
    foreach ($it in $g[1]) { New-NavItem $it $false }
}
function Update-NavGlow([string]$tag) {
    $pai = $script:NavPai[$tag]; foreach ($li in $Nav.Items) { if ($li.Tag -and $script:NavPai.Values -contains $li.Tag) { if ($pai -eq $li.Tag) { $li.Background = Brush $AccentSel } else { $li.Background = [Windows.Media.Brushes]::Transparent } } }; if ($pai) { $tag = $pai }
    foreach ($k in @($script:NavGlyphs.Keys)) { $script:NavGlyphs[$k].Foreground = if ($k -eq $tag) { Brush $AccentHex } else { Brush '#C5C5C5' } }
    foreach ($t in $script:NavTexts) { $t.FontWeight = if ($t.Tag -eq $tag) { 'SemiBold' } else { 'Normal' } }
}
# Contadores do menu: aparecem quando o ROdin já tem o número (análise de limpeza, inicialização, atualizações, drivers)
function Set-NavBadge([string]$tag, [string]$txt, [string]$nivel) {
    $b = $script:NavBadges[$tag]; if (-not $b) { return }
    if (-not $txt) { $b.Tag = $null; $b.Visibility = 'Collapsed'; return }
    $b.Child.Text = $txt; $b.Tag = $txt
    switch ($nivel) {
        'aviso' { $b.Background = Brush '#3A2F1A'; $b.Child.Foreground = Brush '#FCE100' }
        'ok'    { $b.Background = Brush '#1F2F25'; $b.Child.Foreground = Brush '#86EFAC' }
        default { $b.Background = Brush '#2C2C32'; $b.Child.Foreground = Brush '#B9B9C2' }
    }
    $b.Visibility = if ($colNav.Width.Value -le 90) { 'Collapsed' } else { 'Visible' }
}
function Update-NavBadges {
    if ($script:LimpTam -and $script:LimpTam.Count) {
        $tot = 0.0; foreach ($c in @(Get-CleanCats)) { $tot += [double]$script:LimpTam[$c.Id] }
        if ($tot -ge 100MB) { Set-NavBadge 'pLimpeza' (Fmt $tot) 'ok' } else { Set-NavBadge 'pLimpeza' $null }
    }
    if ($script:StartupItems) { $n = @($script:StartupItems | Where-Object { $_.Ativo }).Count; Set-NavBadge 'pInicializacao' $(if ($n) { "$n" } else { $null }) $null }
    if ($null -ne $script:ProgUpdN) { $n = [int]$script:ProgUpdN; Set-NavBadge 'pProgramas' $(if ($n -gt 0) { "$n" } else { $null }) 'aviso' }
    if ($null -ne $lvDrivers.ItemsSource) { $n = @($lvDrivers.ItemsSource).Count; Set-NavBadge 'pDrivers' $(if ($n -gt 0) { "$n" } else { $null }) 'aviso' }
}
$script:BadgeTimer = New-Object Windows.Threading.DispatcherTimer; $script:BadgeTimer.Interval = [TimeSpan]::FromSeconds(3)
$script:BadgeTimer.Add_Tick({ try { Update-NavBadges } catch {} }); $script:BadgeTimer.Start()
function Set-NavCollapsed([bool]$c) {
    $colNav.Width = if ($c) { [Windows.GridLength]::new($(if ($script:Vidro) { 96 } else { 76 })) } else { [Windows.GridLength]::new(264) }
    # recolhido: sem a barra de rolagem (ela comia o espaço dos ícones); a rodinha do mouse continua rolando
    [Windows.Controls.ScrollViewer]::SetVerticalScrollBarVisibility($Nav, $(if ($c) { 'Hidden' } else { 'Auto' }))
    $vis = if ($c) { 'Collapsed' } else { 'Visible' }
    foreach ($t in $script:NavTexts) { $t.Visibility = $vis }
    foreach ($li in $script:NavFilhos) { $li.Margin = if ($c) { '0,1,0,1' } else { '30,1,8,1' } }
    if ($script:NavSeta) { $script:NavSeta.Visibility = $vis }
    foreach ($t in $script:NavHeaders) { $t.Text = if ($c) { '' } else { $t.Tag } }
    $spBrand.Visibility = $vis; $spFooter.Visibility = $vis
    foreach ($bg in @($script:NavBadges.Values)) { if ($c) { $bg.Visibility = 'Collapsed' } elseif ($bg.Tag) { $bg.Visibility = 'Visible' } }
}
# Busca de ferramentas no menu (Ctrl+K)
function Filter-Nav([string]$q) {
    $q = $q.Trim()
    $tNavBuscaDica.Visibility = if ($q) { 'Collapsed' } else { 'Visible' }
    $hdr = $null; $temNoGrupo = $false
    foreach ($it in @($Nav.Items)) {
        if ($it.Style -eq $win.FindResource('NavHeader')) {
            if ($hdr) { $hdr.Visibility = if ($temNoGrupo -or -not $q) { 'Visible' } else { 'Collapsed' } }
            $hdr = $it; $temNoGrupo = $false; continue
        }
        $txt = ($script:NavTexts | Where-Object { $_.Tag -eq $it.Tag } | Select-Object -First 1).Text
        $ok = (-not $q) -or ($txt -like "*$q*")
        $it.Visibility = if ($ok) { 'Visible' } else { 'Collapsed' }
        if ($ok) { $temNoGrupo = $true }
    }
    if ($hdr) { $hdr.Visibility = if ($temNoGrupo -or -not $q) { 'Visible' } else { 'Collapsed' } }
    if (-not $q) { Set-NavPasta $script:NavPastaAberta; foreach ($x in $script:NavDentro) { $x.Visibility = 'Collapsed' } }
}
$tbNavBusca.Add_TextChanged({ Filter-Nav $tbNavBusca.Text })
$tbNavBusca.Add_KeyDown({ param($s, $e)
    if ($e.Key -eq 'Return') {
        $p = @($Nav.Items) | Where-Object { $_.Visibility -eq 'Visible' -and $_.Tag } | Select-Object -First 1
        if ($p) { $Nav.SelectedItem = $p; $tbNavBusca.Text = '' }
    } elseif ($e.Key -eq 'Escape') { $tbNavBusca.Text = '' } })
$win.Add_PreviewKeyDown({ param($s, $e)
    if ($e.Key -eq 'K' -and ([int]([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control)) -ne 0) {
        $e.Handled = $true; Show-Paleta
    } })
# ---------------------------------------------------------------- Paleta de comandos (Ctrl+K): páginas, funções de dentro das páginas e ações
function Get-SemAcento([string]$s) { $n = $s.Normalize([Text.NormalizationForm]::FormD); (-join ($n.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark' })).ToLower() }
$script:PaletaFuncoes = @(
    @('Hibernação (hiberfil.sys)', 'pOtimizar|sis', 'hibernar hiberfil espaco'), @('Plano de energia Desempenho Máximo', 'pOtimizar|sis', 'energia desempenho maximo'),
    @('Modo de Jogo e Game DVR', 'pOtimizar|sis', 'game dvr modo de jogo gravacao'), @('Perfis de jogos', 'pOtimizar', 'jogos perfil cod call of duty steam dota'),
    @('Agendamento de GPU (HAGS)', 'pOtimizar|sis', 'hags gpu agendamento'), @('Telemetria e anúncios', 'pOtimizar|sis', 'telemetria privacidade anuncios bing'),
    @('Programas que abrem com o Windows', 'pInicializacao', 'inicializacao boot startup abrir com windows'), @('Tempo de boot', 'pInicializacao|boot', 'boot tempo ligar'), @('Dispositivos Android: celular, tablet, TV e TV Box', 'pDispositivos', 'android celular tablet tv box aparelhos dispositivos conectar adb'), @('Quanto o PC gasta de luz', 'pLuz', 'energia conta luz consumo watts kwh reais tarifa'), @('Tela azul e desligou sozinho', 'pLinha', 'tela azul bsod travou desligou historico eventos o que mudou'),
    @('Temporários e cache', 'pLimpeza', 'limpar temporarios cache lixeira shaders'), @('Limpeza profunda (DISM)', 'pLimpeza', 'dism windows update limpeza profunda'),
    @('Mapa do disco e duplicados', 'pArquivos', 'espaco duplicados pastas grandes mapa'), @('Saúde do SSD (SMART)', 'pDiscos', 'smart ssd hd saude disco formatar'),
    @('Converter vídeo, áudio e imagem', 'pConversor|conv', 'converter mp4 mp3 jpg heic webp flac gif mkv raw multimidia cortar'), @('Converter documentos e PDF', 'pConversor|pdf', 'documentos pdf word docx excel xlsx planilha powerpoint pptx epub juntar dividir comprimir ocr senha'),
    @('Downloads', 'pConversor|dl', 'downloads baixar videos youtube instagram tiktok download video navegador marcar varios torrent'), @('Gravar a tela, GIF e figurinha', 'pGravar', 'gravar tela gif figurinha sticker'),
    @('Instalar programas', 'pProgramas', 'instalar programas winget kit'), @('Atualizar programas', 'pProgramas', 'atualizar programas update'),
    @('Desinstalar e apps pré-instalados', 'pDesinstalar|apps', 'desinstalar bloatware remover apps'), @('Backup antes de formatar', 'pBackup', 'backup formatar wifi drivers copiar'),
    @('Reparar o Windows (SFC, DISM)', 'pReparo', 'reparar sfc dism chkdsk erro'), @('Pontos de restauração', 'pReparo|pontos', 'restauracao ponto'),
    @('Velocidade da internet', 'pRede|vel', 'internet velocidade speedtest ping'), @('DNS', 'pRede|diag', 'dns cloudflare'), @('Monitor do provedor (Anatel)', 'pRede|prov', 'provedor anatel relatorio'),
    @('Drivers', 'pDrivers', 'driver nvidia amd intel impressora'), @('Monitor: resolução e Hz', 'pPerifericos', 'monitor hz resolucao brilho tela pixels'),
    @('Mouse, teclado e headset', 'pPerifericos', 'mouse teclado headset microfone som controle webcam polling'),
    @('Celular Android', 'pAndroid', 'celular android adb whatsapp fotos'), @('Tablet Android', 'pAndroid', 'tablet galaxy tab android adb fotos backup'), @('Smart TV', 'pTv', 'tv android tv controle remoto'), @('TV Box', 'pTv', 'tv box tvbox chromecast fire tv mi box controle remoto'),
    @('Pendrive ROdin', 'pPendrive', 'pendrive portatil'), @('Tema, cor e aparência', 'pConfig|apar', 'tema cor destaque aparencia claro escuro'),
    @('Alertas e manutenção automática', 'pConfig|ini', 'alerta temperatura manutencao automatica'), @('Overlay', 'pOverlay', 'overlay fps'), @('Loadouts: armas meta do Call of Duty', 'pOtimizar|load', 'loadout loadouts arma meta mw4 warzone vantagens equipamento classe codigo'), @('Teste de mapas', 'pDesempenho', 'teste mapas fps medir partida relatorio')
)
$script:PaletaAcoes = @(
    @{ N = 'Iniciar ou encerrar o Modo Partida'; K = 'modo partida jogar'; A = { if ($script:Partida) { Stop-Partida } else { if (-not $wpPartidaProcs.Children.Count) { Load-PartidaProcs }; Start-Partida } } }
    @{ N = 'Liberar RAM (memória em espera)'; K = 'liberar ram memoria'; A = { try { [void][OdinNative.Mem]::PurgeStandby(); Log 'Memória em espera liberada.' } catch { Log 'Não foi possível liberar a memória agora.' } } }
    @{ N = 'Esvaziar a Lixeira'; K = 'lixeira esvaziar'; A = { if (Confirm 'Esvaziar a Lixeira? Os arquivos dela serão apagados de vez.') { try { Clear-RecycleBin -Force -EA Stop; Log 'Lixeira esvaziada.' } catch { Log "Não foi possível esvaziar: $($_.Exception.Message)" } } } }
    @{ N = 'Mostrar ou esconder o overlay'; K = 'overlay mostrar esconder'; A = { Switch-Overlay } }
    @{ N = 'Abrir a Central Desfazer'; K = 'desfazer voltar central'; A = { Show-CentralDesfazer } }
    @{ N = 'Criar ponto de restauração'; K = 'ponto restauracao criar'; A = { Go-Page 'pReparo|pontos'; $btnCriarPonto.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } }
    @{ N = 'Testar a velocidade da internet'; K = 'testar internet velocidade'; A = { Go-Page 'pRede|vel'; Start-Speed } }
)
function Get-PaletaItens([string]$q) {
    $qq = Get-SemAcento $q.Trim(); $acao = $false
    if ($qq.StartsWith('>')) { $acao = $true; $qq = $qq.Substring(1).Trim() }
    $res = New-Object System.Collections.ArrayList
    $bate = { param($txt) (-not $qq) -or ((Get-SemAcento $txt) -like "*$qq*") }
    if (-not $qq -and -not $acao) {
        foreach ($r in @($script:Cfg.PaletaRecentes)) { if ($r) { [void]$res.Add(@{ Grupo = 'RECENTES'; N = "$r"; T = 'recente' }) } }
    }
    foreach ($a in $script:PaletaAcoes) { if (& $bate "$($a.N) $($a.K)") { [void]$res.Add(@{ Grupo = 'AÇÕES'; N = $a.N; T = 'acao'; A = $a.A }) } }
    if (-not $acao) {
        foreach ($it in $script:NavPaginas) { if (& $bate "$($it[2])") { [void]$res.Add(@{ Grupo = 'PÁGINAS'; N = $it[2]; T = 'pagina'; P = $it[0] }) } }
        if ($qq) { foreach ($f in $script:PaletaFuncoes) { if (& $bate "$($f[0]) $($f[2])") { $pn = ($script:NavPaginas | Where-Object { $_[0] -eq ($f[1] -replace '\|(?!conv|pdf|dl).*$', '') } | Select-Object -First 1); [void]$res.Add(@{ Grupo = 'FUNÇÕES'; N = "$($f[0])"; Sub = $(if ($pn) { $pn[2] } else { '' }); T = 'pagina'; P = $f[1] }) } } }
    }
    , $res
}
function Invoke-PaletaItem($it) {
    if (-not $it) { return }
    if ($it.T -eq 'recente') { $m = Get-PaletaItens $it.N; $alvo = @($m | Where-Object { $_.T -ne 'recente' -and $_.N -eq $it.N } | Select-Object -First 1); if ($alvo.Count) { Invoke-PaletaItem $alvo[0] }; return }
    $l = @($it.N) + @(@($script:Cfg.PaletaRecentes) | Where-Object { $_ -and $_ -ne $it.N }); $script:Cfg.PaletaRecentes = @($l | Select-Object -First 5); Save-Cfg
    if ($it.T -eq 'acao') { & $it.A } else { Go-Page $it.P }
}
function Show-Paleta {
    $pw = New-Object Windows.Window; $pw.WindowStyle = 'None'; $pw.AllowsTransparency = $true; $pw.Background = [Windows.Media.Brushes]::Transparent; $pw.ShowInTaskbar = $false
    $pw.Width = 660; $pw.SizeToContent = 'Height'; $pw.Owner = $win; $pw.WindowStartupLocation = 'Manual'
    $pw.Left = $win.Left + ($win.ActualWidth - 660) / 2; $pw.Top = $win.Top + 90
    $pw.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Text, Segoe UI'); $pw.Foreground = (Brush '#FFFFFF')
    $bd = New-Object Windows.Controls.Border; $bd.Background = Brush '#202024'; $bd.BorderBrush = Brush '#3A3A42'; $bd.BorderThickness = 1; $bd.CornerRadius = 14; $bd.Margin = '12'
    $bd.Effect = New-Object Windows.Media.Effects.DropShadowEffect -Property @{ BlurRadius = 30; ShadowDepth = 6; Opacity = 0.55 }
    $sp = New-Object Windows.Controls.StackPanel
    $tb = New-Object Windows.Controls.TextBox; $tb.FontSize = 16; $tb.Padding = '14,12'; $tb.BorderThickness = 0; $tb.Background = [Windows.Media.Brushes]::Transparent; $tb.Foreground = (Brush '#FFFFFF'); $tb.CaretBrush = Brush $AccentHex
    [void]$sp.Children.Add($tb)
    $ln = New-Object Windows.Controls.Border; $ln.Height = 1; $ln.Background = Brush '#2E2E34'; [void]$sp.Children.Add($ln)
    $lb = New-Object Windows.Controls.ListBox; $lb.MaxHeight = 380; $lb.Background = [Windows.Media.Brushes]::Transparent; $lb.BorderThickness = 0; $lb.Foreground = (Brush '#FFFFFF'); $lb.Margin = '6'
    [Windows.Controls.ScrollViewer]::SetHorizontalScrollBarVisibility($lb, 'Disabled'); [void]$sp.Children.Add($lb)
    $rd = New-Object Windows.Controls.TextBlock; $rd.Text = '↑↓ navegar · Enter abrir · Esc fechar · comece com > para ver só ações'; $rd.Foreground = Brush '#9A9AA5'; $rd.FontSize = 12; $rd.Margin = '16,4,16,10'; [void]$sp.Children.Add($rd)
    $bd.Child = $sp; $pw.Content = $bd
    $script:PalLb = $lb; $script:PalTb = $tb
    $preencher = {
        $script:PalLb.Items.Clear(); $grp = ''
        foreach ($it in (Get-PaletaItens $script:PalTb.Text)) {
            if ($it.Grupo -ne $grp) { $grp = $it.Grupo; $h = New-Object Windows.Controls.ListBoxItem; $h.IsEnabled = $false; $h.Focusable = $false; $h.Content = $grp; $h.FontSize = 11; $h.Foreground = Brush '#9A9AA5'; $h.Padding = '8,6,8,2'; [void]$script:PalLb.Items.Add($h) }
            $li = New-Object Windows.Controls.ListBoxItem; $li.Tag = $it; $li.Padding = '10,7'
            $txt = New-Object Windows.Controls.TextBlock
            $ic = switch ($it.T) { 'acao' { [string][char]0xE945 } 'recente' { [string][char]0xE81C } default { [string][char]0xE8A7 } }
            $r0 = New-Object Windows.Documents.Run($ic); $r0.FontFamily = $win.FindResource('Icons'); $r0.Foreground = Brush $AccentHex; [void]$txt.Inlines.Add($r0)
            [void]$txt.Inlines.Add((New-Object Windows.Documents.Run("   $($it.N)")))
            if ($it.Sub) { $r2 = New-Object Windows.Documents.Run("   ·  $($it.Sub)"); $r2.Foreground = Brush '#9A9AA5'; $r2.FontSize = 12; [void]$txt.Inlines.Add($r2) }
            $li.Content = $txt; [void]$script:PalLb.Items.Add($li)
        }
        $pri = @($script:PalLb.Items | Where-Object { $_.Tag }) | Select-Object -First 1; if ($pri) { $script:PalLb.SelectedItem = $pri }
    }
    $tb.Add_TextChanged($preencher)
    $tb.Add_PreviewKeyDown({ param($s, $e)
        $itens = @($script:PalLb.Items | Where-Object { $_.Tag }); $i = [array]::IndexOf($itens, $script:PalLb.SelectedItem)
        if ($e.Key -eq 'Down') { if ($i -lt $itens.Count - 1) { $script:PalLb.SelectedItem = $itens[$i + 1]; $script:PalLb.ScrollIntoView($itens[$i + 1]) }; $e.Handled = $true }
        elseif ($e.Key -eq 'Up') { if ($i -gt 0) { $script:PalLb.SelectedItem = $itens[$i - 1]; $script:PalLb.ScrollIntoView($itens[$i - 1]) }; $e.Handled = $true }
        elseif ($e.Key -eq 'Return') { $sel = $script:PalLb.SelectedItem; [Windows.Window]::GetWindow($s).Close(); if ($sel -and $sel.Tag) { Invoke-PaletaItem $sel.Tag }; $e.Handled = $true }
        elseif ($e.Key -eq 'Escape') { [Windows.Window]::GetWindow($s).Close(); $e.Handled = $true } })
    $lb.Add_MouseDoubleClick({ param($s, $e) $sel = $s.SelectedItem; [Windows.Window]::GetWindow($s).Close(); if ($sel -and $sel.Tag) { Invoke-PaletaItem $sel.Tag } })
    $pw.Add_Deactivated({ param($s) try { $s.Close() } catch {} })
    $pw.Add_ContentRendered({ [void]$script:PalTb.Focus() })
    & $preencher
    $pw.Show(); [void]$tb.Focus()
}
$tbNavBusca.Add_GotKeyboardFocus({ $tbNavBusca.Text = '' })
try {
    $osCap = ((Get-CimInstance Win32_OperatingSystem).Caption -replace '^Microsoft\s+', '').Trim()
    $tPcRodape.Text = $env:COMPUTERNAME; $tPcRodapeSub.Text = "$osCap · ROdin $OdinVersion"
    $tTopPcSub.Text = $osCap
} catch { $tPcRodape.Text = $env:COMPUTERNAME }
# Barra de cima: nome do PC, iniciais, Ctrl K e claro/escuro
$tTopPc.Text = $env:COMPUTERNAME
$tTopIni.Text = $(if ("$env:COMPUTERNAME".Length -ge 2) { "$env:COMPUTERNAME".Substring(0, 2).ToUpper() } else { 'PC' })
$bdCtrlK.Add_MouseLeftButtonUp({ try { Show-Paleta } catch { Write-ErroTela 'Busca' $_ } })
$btnTemaToggle.Content = if ($script:Claro) { [string][char]0xE708 } else { [string][char]0xE706 }
$btnTemaToggle.ToolTip = if ($script:Claro) { 'Mudar para o escuro' } else { 'Mudar para o claro' }
$btnTemaToggle.Add_Click({
    # do escuro vai para o claro e guarda qual escuro era (Vidro escuro ou Neon), para voltar para ele
    if ($script:Claro) { $v = if ($script:Cfg.UltTemaEscuro -and $script:Temas.Contains([string]$script:Cfg.UltTemaEscuro)) { [string]$script:Cfg.UltTemaEscuro } else { 'Vidro escuro' }; Set-Aparencia 'Tema' $v }
    else { $script:Cfg.UltTemaEscuro = $script:TemaNome; Set-Aparencia 'Tema' 'Vidro claro' } })
# Linha de "onde estou" acima do título de cada página
$script:Trilhas = @{}
function Add-Breadcrumbs([string]$So = '') {
    $grupos = @{ 'INÍCIO' = 'Início'; 'MEU PC' = 'Meu PC'; 'PROGRAMAS' = 'Programas'; 'MANUTENÇÃO' = 'Manutenção'; 'DISPOSITIVOS' = 'Dispositivos'; 'RODIN' = 'ROdin' }
    $mapa = @{}; foreach ($it in $script:NavPaginas) { $mapa[$it[0]] = @($(if ($grupos[$it[3]]) { $grupos[$it[3]] } else { $it[3] }), $it[2]) }
    $h1 = $win.FindResource('H1')
    foreach ($pg in @($Pages.Children)) {
        if (-not $pg.Name -or -not $mapa.ContainsKey($pg.Name) -or $script:Trilhas[$pg.Name] -or ($So -and $pg.Name -ne $So)) { continue }
        $script:Trilhas[$pg.Name] = 1
        $fila = New-Object System.Collections.Queue; $fila.Enqueue($pg); $alvo = $null
        while ($fila.Count -and -not $alvo) {
            $n = $fila.Dequeue()
            if ($n -is [Windows.Controls.TextBlock] -and $n.Style -eq $h1) { $alvo = $n; break }
            foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($n)) { if ($c -is [Windows.DependencyObject]) { $fila.Enqueue($c) } }
        }
        if (-not $alvo -or -not ($alvo.Parent -is [Windows.Controls.Panel])) { continue }
        $m = $mapa[$pg.Name]
        $bc = New-Object Windows.Controls.TextBlock; $bc.FontSize = 12; $bc.Foreground = Brush '#9A9AA5'; $bc.Margin = '0,0,0,2'
        $bc.Text = if ($m[0] -eq $m[1]) { $m[0] } else { "$($m[0])  ›  $($m[1])" }
        $par = $alvo.Parent; $par.Children.Insert($par.Children.IndexOf($alvo), $bc)
    }
}
$btnMenu.Add_Click({ $c = $colNav.Width.Value -gt 100; Set-NavCollapsed $c; $script:Cfg.NavCollapsed = $c; Save-Cfg })
if ($script:Cfg.NavCollapsed) { Set-NavCollapsed $true }

# Barra de atividade
$btnLog.Add_Click({
    if ($bdAtiv.Visibility -eq 'Visible') { $bdAtiv.Visibility = 'Collapsed' }
    else { $bdAtiv.Visibility = 'Visible'; $txtLog.ScrollToEnd(); Update-Rodando }
    Update-AtivBotao
})
# Tarefas que rodam o tempo todo não contam como "rodando"
$script:TarefasFixas = @('Monitoramento em tempo real')
$script:LogTudo = New-Object System.Text.StringBuilder
$script:AtivFiltro = 'tudo'
function Test-LinhaErro([string]$l) { $l -match '(?i)\bErro\b|não consegui|não foi possível|falhou|recusou|não aceitou|inválid' }
function Show-AtivLog {
    $txt = $script:LogTudo.ToString()
    if ($script:AtivFiltro -eq 'erros') { $txt = (($txt -split "`r?`n") | Where-Object { Test-LinhaErro $_ }) -join "`r`n"; if (-not $txt) { $txt = 'Nenhum erro registrado nesta sessão.' } }
    $txtLog.Text = $txt; $txtLog.ScrollToEnd()
    $btnAtivTudo.BorderBrush = if ($script:AtivFiltro -eq 'tudo') { Brush $AccentHex } else { Brush '#3A3A42' }
    $btnAtivErros.BorderBrush = if ($script:AtivFiltro -eq 'erros') { Brush $AccentHex } else { Brush '#3A3A42' }
}
function Get-Rodando { @($script:Jobs | Where-Object { $_.Nome -and $script:TarefasFixas -notcontains $_.Nome -and -not $_.H.IsCompleted }) }
function Update-AtivBotao {
    $n = @(Get-Rodando).Count
    $seta = if ($bdAtiv.Visibility -eq 'Visible') { '▾' } else { '▴' }
    $btnLog.Content = if ($n) { "Atividade · $n rodando  $seta" } else { "Atividade  $seta" }
    $erros = @(($script:LogTudo.ToString() -split "`r?`n") | Where-Object { Test-LinhaErro $_ }).Count
    $btnAtivErros.Content = if ($erros) { "Erros ($erros)" } else { 'Erros' }
}
function Update-Rodando {
    $spRodando.Children.Clear()
    $lista = @(Get-Rodando)
    $tAtivTitulo.Text = if ($lista.Count) { "Atividade · rodando agora" } else { 'Atividade' }
    foreach ($j in $lista) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,0,0,6'
        $bc = New-Object Windows.Controls.Button; $bc.Content = 'Cancelar'; $bc.Style = $win.FindResource('Ghost'); $bc.MinHeight = 24; $bc.Padding = '8,1'; $bc.FontSize = 11; $bc.Margin = '8,0,0,0'; $bc.Tag = $j
        $bc.Add_Click({ param($s) $jj = $s.Tag; try { [void]$jj.PS.BeginStop($null, $null) } catch {}; Log "Cancelado: $($jj.Nome)"; $s.IsEnabled = $false })
        [Windows.Controls.DockPanel]::SetDock($bc, 'Right'); [void]$dp.Children.Add($bc)
        $el = (Get-Date) - $j.Ini
        $tm = New-Object Windows.Controls.TextBlock; $tm.Text = $(if ($el.TotalMinutes -ge 1) { '{0} min {1:00} s' -f [int][math]::Floor($el.TotalMinutes), $el.Seconds } else { '{0} s' -f [int]$el.TotalSeconds }); $tm.Width = 70; $tm.TextAlignment = 'Right'; $tm.Foreground = Brush '#9A9AA5'; $tm.FontSize = 12; $tm.VerticalAlignment = 'Center'
        [Windows.Controls.DockPanel]::SetDock($tm, 'Right'); [void]$dp.Children.Add($tm)
        $nm = New-Object Windows.Controls.TextBlock; $nm.Text = $j.Nome; $nm.Width = 260; $nm.TextTrimming = 'CharacterEllipsis'; $nm.FontSize = 12; $nm.VerticalAlignment = 'Center'
        [Windows.Controls.DockPanel]::SetDock($nm, 'Left'); [void]$dp.Children.Add($nm)
        $pb = New-Object Windows.Controls.ProgressBar; $pb.Height = 6; $pb.VerticalAlignment = 'Center'; $pb.Margin = '8,0,0,0'
        $pc = $Sync.Prog[[string]$j.Nome]
        if ($null -ne $pc -and $pc -gt 0) { $pb.Value = $pc
            $rest = if ($pc -ge 3) { $el.TotalSeconds * (100 - $pc) / $pc } else { $null }
            $tm.Text = "$([int]$pc)%" + $(if ($null -ne $rest) { ' · falta ' + $(if ($rest -ge 60) { '{0} min' -f [int][math]::Ceiling($rest / 60) } else { '{0} s' -f [int]$rest }) } else { '' }) }
        else { $pb.IsIndeterminate = $true }
        [void]$dp.Children.Add($pb); [void]$spRodando.Children.Add($dp)
    }
}
$btnAtivTudo.Add_Click({ $script:AtivFiltro = 'tudo'; Show-AtivLog })
$btnAtivErros.Add_Click({ $script:AtivFiltro = 'erros'; Show-AtivLog })
$btnAtivCopiar.Add_Click({ try { [Windows.Clipboard]::SetText($txtLog.Text); Log 'Atividade copiada.' } catch {} })
$btnAtivLimpar.Add_Click({ [void]$script:LogTudo.Clear(); $txtLog.Clear(); Update-AtivBotao })

# Medidores circulares do Painel
function Arc-Geo([double]$frac) {
    $cx = 46; $cy = 46; $r = 38
    $f = [math]::Max(0.002, [math]::Min(0.999, $frac)); $sweep = 360 * $f
    $a1 = -90 * [math]::PI / 180; $a2 = (-90 + $sweep) * [math]::PI / 180
    $fig = New-Object Windows.Media.PathFigure
    $fig.StartPoint = [Windows.Point]::new($cx + $r * [math]::Cos($a1), $cy + $r * [math]::Sin($a1))
    $seg = New-Object Windows.Media.ArcSegment([Windows.Point]::new($cx + $r * [math]::Cos($a2), $cy + $r * [math]::Sin($a2)), [Windows.Size]::new($r, $r), 0, ($sweep -gt 180), [Windows.Media.SweepDirection]::Clockwise, $true)
    $fig.Segments.Add($seg)
    $geo = New-Object Windows.Media.PathGeometry; $geo.Figures.Add($fig); $geo
}
$script:G = @{}
function New-Gauge([string]$key, [string]$title) {
    $card = New-Object Windows.Controls.Border; $card.Style = $win.FindResource('Card')
    $gd = New-Object Windows.Controls.Grid
    $c0 = New-Object Windows.Controls.ColumnDefinition; $c0.Width = [Windows.GridLength]::Auto; [void]$gd.ColumnDefinitions.Add($c0)
    [void]$gd.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $gr = New-Object Windows.Controls.Grid; $gr.Width = 92; $gr.Height = 92; $gr.VerticalAlignment = 'Center'
    $tr = New-Object Windows.Shapes.Ellipse; $tr.Width = 76; $tr.Height = 76; $tr.Stroke = Brush '#35353C'; $tr.StrokeThickness = 9; $tr.HorizontalAlignment = 'Center'; $tr.VerticalAlignment = 'Center'
    $ar = New-Object Windows.Shapes.Path; $ar.Stroke = Brush '#4F8CFF'; $ar.StrokeThickness = 9; $ar.StrokeStartLineCap = 'Round'; $ar.StrokeEndLineCap = 'Round'; $ar.Data = Arc-Geo 0
    [void]$gr.Children.Add($tr); [void]$gr.Children.Add($ar)
    $pc = New-Object Windows.Controls.TextBlock; $pc.Text = '--'; $pc.FontSize = 19; $pc.FontWeight = 'Bold'; $pc.HorizontalAlignment = 'Center'; $pc.VerticalAlignment = 'Center'
    $pc.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Display, Segoe UI'); [void]$gr.Children.Add($pc)
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; $sp.Margin = '16,0,0,0'; [Windows.Controls.Grid]::SetColumn($sp, 1)
    $hd = New-Object Windows.Controls.TextBlock; $hd.Text = $title; $hd.Style = $win.FindResource('Sub')
    $vp = New-Object Windows.Controls.StackPanel; $vp.Orientation = 'Horizontal'
    $vl = New-Object Windows.Controls.TextBlock; $vl.Text = '--'; $vl.FontSize = 15; $vl.FontWeight = 'SemiBold'; $vl.TextTrimming = 'CharacterEllipsis'
    $un = New-Object Windows.Controls.TextBlock; $un.FontSize = 12; $un.Foreground = Brush '#B9B9C2'; $un.TextTrimming = 'CharacterEllipsis'
    [void]$vp.Children.Add($vl)
    $inf = New-Object Windows.Controls.TextBlock; $inf.Style = $win.FindResource('Sub'); $inf.FontSize = 12; $inf.TextTrimming = 'CharacterEllipsis'
    [void]$sp.Children.Add($hd); [void]$sp.Children.Add($vp); [void]$sp.Children.Add($inf)
    # temperatura com a etiqueta normal, morno ou quente
    $lt = New-Object Windows.Controls.StackPanel; $lt.Orientation = 'Horizontal'; $lt.Margin = '0,3,0,0'; $un.VerticalAlignment = 'Center'; $un.Margin = '0,0,8,0'; [void]$lt.Children.Add($un)
    $tg = New-Object Windows.Controls.Border; $tg.CornerRadius = 9; $tg.Padding = '9,1'; $tg.Visibility = 'Collapsed'; $tgT = New-Object Windows.Controls.TextBlock; $tgT.FontSize = 11; $tg.Child = $tgT; [void]$lt.Children.Add($tg); [void]$sp.Children.Add($lt)
    $det = New-Object Windows.Controls.TextBlock; $det.FontSize = 12; $det.Foreground = Brush '#C8C8D0'; $det.Margin = '0,4,0,0'; $det.TextTrimming = 'CharacterEllipsis'; [void]$sp.Children.Add($det)
    $spk = New-Object Windows.Controls.Canvas; $spk.Height = 34; $spk.Margin = '0,6,0,0'; $spk.ClipToBounds = $true   # o gráfico grande logo abaixo já mostra a mesma linha
    1..2 | ForEach-Object { $rw = New-Object Windows.Controls.RowDefinition; $rw.Height = [Windows.GridLength]::Auto; [void]$gd.RowDefinitions.Add($rw) }
    [void]$gd.Children.Add($gr); [void]$gd.Children.Add($sp)
    $card.Child = $gd; [void]$ugGauges.Children.Add($card)
    $script:G[$key] = @{ Arc = $ar; Val = $vl; Unit = $un; Info = $inf; Det = $det; Spk = $spk; Pct = $pc; Tag = $tg; Txt = $sp; Anel = $gr }
}
New-Gauge 'Cpu' 'Processador'; New-Gauge 'Gpu' 'Placa de vídeo'; New-Gauge 'Ram' 'Memória RAM'
# Temperatura em lista compacta (CPU, GPU e SSD do Windows)
$script:TempRows = @{}
$tcSp = New-Object Windows.Controls.StackPanel
$script:TempTags = @{}
foreach ($r in @(@('Cpu', 'Processador'), @('Gpu', 'Placa de vídeo'), @('Ssd', 'SSD do Windows'), @('Fan', 'Ventoinhas'))) {
    $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,5,0,5'
    # etiqueta ok / morno / quente
    $tg = New-Object Windows.Controls.Border; $tg.CornerRadius = 9; $tg.Padding = '8,1'; $tg.Margin = '8,0,0,0'; $tg.VerticalAlignment = 'Center'; $tg.Visibility = 'Collapsed'
    $tgT = New-Object Windows.Controls.TextBlock; $tgT.FontSize = 11; $tg.Child = $tgT; [Windows.Controls.DockPanel]::SetDock($tg, 'Right'); [void]$dp.Children.Add($tg); $script:TempTags[$r[0]] = $tg
    $vt = New-Object Windows.Controls.TextBlock; $vt.Text = '--'; $vt.FontSize = 18; $vt.FontWeight = 'SemiBold'; $vt.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Display, Segoe UI')
    [Windows.Controls.DockPanel]::SetDock($vt, 'Right'); [void]$dp.Children.Add($vt)
    if ($r[0] -eq 'Fan') { $dp.Visibility = 'Collapsed'; $script:FanRow = $dp }
    $lb = New-Object Windows.Controls.TextBlock; $lb.Text = $r[1]; $lb.Foreground = Brush '#C5C5C5'; $lb.VerticalAlignment = 'Center'; [void]$dp.Children.Add($lb)
    if ($r[0] -in 'Ssd', 'Fan') { $vt.FontSize = 14; $dp.Margin = '0,3,0,3'; [void]$spTempOutros.Children.Add($dp) } else { [void]$tcSp.Children.Add($dp) }; $script:TempRows[$r[0]] = $vt   # processador e placa aparecem no próprio medidor
}
$script:TempNota = New-Object Windows.Controls.StackPanel; $script:TempNota.Margin = '0,6,0,0'
$tnT = New-Object Windows.Controls.TextBlock; $tnT.Style = $win.FindResource('Sub'); $tnT.FontSize = 11; $tnT.TextWrapping = 'Wrap'
$tnT.Text = 'A placa-mãe não informa a temperatura da CPU ao Windows. O ROdin precisa do leitor de sensores (gratuito, do LibreHardwareMonitor).'; $script:TnLhm = $tnT
[void]$script:TempNota.Children.Add($tnT)
$script:BtnLhm = New-Object Windows.Controls.Button; $script:BtnLhm.Content = 'Instalar leitor de temperatura'; $script:BtnLhm.Style = $win.FindResource('Ghost'); $script:BtnLhm.HorizontalAlignment = 'Left'; $script:BtnLhm.Margin = '0,6,0,0'
$script:BtnLhm.Add_Click({ Install-Lhm }); [void]$script:TempNota.Children.Add($script:BtnLhm)
[void]$spLeitorTemp.Children.Add($script:TempNota)
function Set-TempRow($k, $v, $w, $c) {
    $t = $script:TempRows[$k]; $tg = $script:TempTags[$k]; if ($k -eq 'Ssd') { $t.Parent.Visibility = if ($v) { 'Visible' } else { 'Collapsed' } }
    if ($null -eq $v -or "$v" -eq '' -or [double]$v -le 0) { $t.Text = '--'; $t.Foreground = Brush '#9D9D9D'; $tg.Visibility = 'Collapsed'; return }
    $t.Text = "$([int]$v) °C"
    $tg.Visibility = 'Visible'
    if ($v -ge $c) { $t.Foreground = Brush '#FF99A4'; $tg.Child.Text = 'quente'; $tg.Background = Brush '#3B1E22'; $tg.Child.Foreground = Brush '#FF99A4' }
    elseif ($v -ge $w) { $t.Foreground = Brush '#FCE100'; $tg.Child.Text = 'morno'; $tg.Background = Brush '#3A2F1A'; $tg.Child.Foreground = Brush '#FCE100' }
    else { $t.Foreground = Brush '#FFFFFF'; $tg.Child.Text = 'ok'; $tg.Background = Brush '#1F2F25'; $tg.Child.Foreground = Brush '#86EFAC' }
}
# Janela estreita: a coluna da direita desce para baixo da esquerda e o texto dos medidores vai para baixo do anel
function Set-Empilha($Gd, [bool]$Um) {
    $Gd.ColumnDefinitions[1].Width = if ($Um) { New-Object Windows.GridLength 0 } else { New-Object Windows.GridLength $(if ($Gd.Tag) { [double]$Gd.Tag } else { 3 }), 'Star' }
    foreach ($c in $Gd.Children) { if ($c.Tag -ne 'esq') { [Windows.Controls.Grid]::SetColumn($c, [int](-not $Um)); [Windows.Controls.Grid]::SetRow($c, [int]$Um) } }
}
function Set-PaginaLargura([double]$W) {
    if ($W -le 0) { return }; $um = $W -lt 860; $ugAtalhos.Columns = if ($W -lt 1000) { 3 } else { 6 }; if ($script:PagEstreita -eq $um) { return }; $script:PagEstreita = $um
    $ugFicha.Columns = if ($um) { 2 } else { 3 }; [Windows.Controls.DockPanel]::SetDock($spTlDir, $(if ($um) { 'Top' } else { 'Right' })); $spTlDir.Margin = if ($um) { '0,0,0,8' } else { '8,0,0,8' }; $spTlDir.HorizontalAlignment = 'Left'; [Windows.Controls.DockPanel]::SetDock($spTlNum, $(if ($um) { 'Bottom' } else { 'Right' })); $spTlNum.Margin = if ($um) { '-18,10,0,0' } else { '16,0,0,0' }; $wpFichaSeg.MaxWidth = if ($um) { 250 } else { 520 }
    foreach ($g in $gPnA, $gLpA, $gTlA) { $g.Children[0].Tag = 'esq'; Set-Empilha $g $um }; $ugLimpExtra.Columns = if ($um) { 1 } else { 3 }; Set-PainelColunas; [Windows.Controls.DockPanel]::SetDock($spInBotoes, $(if ($um) { 'Bottom' } else { 'Right' })); $spInBotoes.Margin = $(if ($um) { '0,10,0,-8' } else { '12,0,0,-8' })
    foreach ($k in 'Cpu', 'Gpu', 'Ram') { $x = $script:G[$k]; [Windows.Controls.Grid]::SetColumn($x.Txt, [int](-not $um)); [Windows.Controls.Grid]::SetRow($x.Txt, [int]$um); [Windows.Controls.Grid]::SetColumnSpan($x.Txt, $(if ($um) { 2 } else { 1 })); [Windows.Controls.Grid]::SetColumnSpan($x.Anel, $(if ($um) { 2 } else { 1 })); $x.Anel.HorizontalAlignment = 'Left'; $x.Txt.Margin = if ($um) { '4,8,0,0' } else { '16,0,0,0' } }
}
foreach ($pg in $pPainel, $pLimpeza, $pMeuPC, $pLinha, $pInicializacao) { $pg.Add_SizeChanged({ param($o, $e) Set-PaginaLargura $e.NewSize.Width }) }
function Set-GaugeTag($k, [string]$Txt, [string]$Nv) {
    $g = $script:G[$k].Tag; $g.Visibility = if ($Txt) { 'Visible' } else { 'Collapsed' }; $g.Child.Text = $Txt; $c = switch ($Nv) { 'crit' { @('#3B1E22', '#FF99A4') } 'warn' { @('#3A2F1A', '#FCE100') } default { @('#1F2F25', '#86EFAC') } }; $g.Background = Brush $c[0]; $g.Child.Foreground = Brush $c[1]
}
# Ventoinhas: as da placa-mãe (quando o leitor de sensores informa) ou a da placa de vídeo
function Set-FanRow($s) {
    $fs = @($s.Fans | Where-Object { $_ -and $_.V -gt 0 })
    if ($fs.Count) { $mx = ($fs | ForEach-Object { $_.V } | Measure-Object -Maximum).Maximum; $script:TempRows['Fan'].Text = $(if ($fs.Count -gt 1) { "$($fs.Count) · até {0:N0} rpm" -f $mx } else { '{0:N0} rpm' -f $mx }) }
    elseif ($null -ne $s.GpuFan) { $script:TempRows['Fan'].Text = $(if ($s.GpuFan -eq 0) { 'paradas' } else { '{0:N0} rpm' -f $s.GpuFan }) }
    else { $script:FanRow.Visibility = 'Collapsed'; return }
    $script:TempRows['Fan'].Foreground = Brush '#FFFFFF'; $script:FanRow.Visibility = 'Visible'
}
# Cor de cada medidor e do mini-gráfico (no vidro a RAM fica em azul-claro, nos temas antigos em roxo)
function Get-CorMedidor([string]$k) {
    switch ($k) { 'Gpu' { '#6CCB5F' } 'Ram' { if ($script:Neon) { '#A855F7' } elseif ($script:Vidro) { if ($script:Claro) { '#3E8FAB' } else { '#7FC4DB' } } else { '#A855F7' } } default { '#4F8CFF' } }
}
function Set-Gauge($k, [double]$frac, [string]$val, [string]$unit, [string]$info, [string]$level) {
    $g = $script:G[$k]
    # o % vai dentro do anel; ao lado ficam o nome (1ª linha do info) e o resto do info
    $ln = @("$info" -split "`n")
    $g.Arc.Data = Arc-Geo $frac; $g.Pct.Text = $val; $g.Val.Text = $ln[0]; $g.Unit.Text = $unit
    $g.Info.Text = if ($ln.Count -gt 1) { ($ln[1..($ln.Count - 1)] -join '  ·  ') } else { '' }
    $g.Info.Visibility = if ($g.Info.Text) { 'Visible' } else { 'Collapsed' }
    $g.Arc.Stroke = switch ($level) { 'crit' { Brush '#FF99A4' } 'warn' { Brush '#FCE100' } default { Brush (Get-CorMedidor $k) } }
}
function Draw-Live {
    $cv = $cvLive; $W = $cv.ActualWidth; $h = $cv.ActualHeight; if ($W -le 80 -or $h -le 0) { return }
    $cv.Children.Clear()
    $L = 34; $R = 34; $w = $W - $L - $R; $top = 6; $hh = $h - $top - 6
    $yv = { param($frac) $top + $hh - $frac * $hh }
    # escala do uso: 0-25% com o PC tranquilo, 50% ou 100% quando o uso sobe (só desce depois que o pico sai do gráfico)
    $pico = 0.0; foreach ($k in @('Cpu', 'Gpu')) { foreach ($v in $script:Spark[$k]) { if ([double]$v -gt $pico) { $pico = [double]$v } } }
    $esc = if ($pico -lt 22) { 25 } elseif ($pico -lt 45) { 50 } else { 100 }
    # escala da temperatura: faixa de 30 graus em volta dos valores
    $tvs = @($script:Spark['Temp'] | Where-Object { $_ -gt 0 })
    $tMin = 30; $tMax = 90
    if ($tvs.Count) {
        $mn = ($tvs | Measure-Object -Minimum -Maximum)
        $tMin = [math]::Floor(([double]$mn.Minimum - 5) / 10) * 10; $tMax = [math]::Max($tMin + 30, [math]::Ceiling(([double]$mn.Maximum + 5) / 10) * 10)
    }
    foreach ($gl in 0, 50, 100) {
        $y = & $yv ($gl / 100)
        $ln = New-Object Windows.Shapes.Line; $ln.X1 = $L; $ln.X2 = $L + $w; $ln.Y1 = $y; $ln.Y2 = $y; $ln.Stroke = Brush '#12FFFFFF'; [void]$cv.Children.Add($ln)
        $tl = New-Object Windows.Controls.TextBlock; $tl.Text = "$([int]($esc * $gl / 100))%"; $tl.FontSize = 10; $tl.Foreground = Brush '#9D9D9D'
        [Windows.Controls.Canvas]::SetLeft($tl, 0); [Windows.Controls.Canvas]::SetTop($tl, $y - 7); [void]$cv.Children.Add($tl)
        $tr = New-Object Windows.Controls.TextBlock; $tr.Text = "$([int]($tMin + ($tMax - $tMin) * $gl / 100))°"; $tr.FontSize = 10; $tr.Foreground = Brush '#FF99A4'
        [Windows.Controls.Canvas]::SetLeft($tr, $L + $w + 6); [Windows.Controls.Canvas]::SetTop($tr, $y - 7); [void]$cv.Children.Add($tr)
    }
    foreach ($se in @(@('Gpu', '#6CCB5F'), @('Cpu', '#4F8CFF'), @('Temp', '#FF99A4'))) {
        $vals = $script:Spark[$se[0]]; $n = $vals.Count; if ($n -lt 2) { continue }
        if ($se[0] -eq 'Temp' -and -not (@($vals | Where-Object { $_ -gt 0 }).Count)) { continue }
        $pts = New-Object System.Collections.ArrayList
        for ($i = 0; $i -lt $n; $i++) {
            $v = [double]$vals[$i]
            $f = if ($se[0] -eq 'Temp') { ($v - $tMin) / ($tMax - $tMin) } else { $v / $esc }
            $f = [math]::Max(0, [math]::Min(1, $f))
            [void]$pts.Add([Windows.Point]::new($L + $w - ($n - 1 - $i) * $w / 119, (& $yv $f)))
        }
        $base = & $yv 0
        if ($se[0] -ne 'Temp') { $ar = New-Object Windows.Shapes.Path; $ar.Data = New-CurvaGeo $pts $top $base $true; $ar.Fill = Get-AreaBrush $se[1] 0x48; [void]$cv.Children.Add($ar) }
        $pl = New-Object Windows.Shapes.Path; $pl.Data = New-CurvaGeo $pts $top $base $false; $pl.Stroke = Brush $se[1]; $pl.StrokeThickness = 2; $pl.StrokeLineJoin = 'Round'
        if ($se[0] -eq 'Temp') { $pl.StrokeThickness = 1.5; $pl.StrokeDashArray = [Windows.Media.DoubleCollection]::new([double[]]@(4, 3)) }
        [void]$cv.Children.Add($pl)
    }
}

# Mica (Windows 11 22H2+) e barra de título escura
$BuildNo = 0; try { $BuildNo = [int](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').CurrentBuild } catch {}
$chkMica.IsChecked = ($script:Cfg.Mica -ne $false)
if ($BuildNo -lt 22621) { $chkMica.IsChecked = $false; $chkMica.IsEnabled = $false; $chkMica.Content = 'Efeito Mica (Windows 11 22H2+)' }
if ($script:Vidro) { $chkMica.IsEnabled = $false; $chkMica.Content = 'Efeito Mica (não se aplica ao vidro, que já tem fundo próprio)' }
# Cor de destaque escolhida pelo usuário
$script:AccentOpcoes = @('#60CDFF', '#4F8CFF', '#8B5CF6', '#D946EF', '#FF99A4', '#F97316', '#F5B83D', '#22C55E', '#14B8A6')
function Get-AccentChave { if ($script:Neon) { 'AccentNeon' } elseif ($script:Vidro) { 'AccentVidro' } else { 'Accent' } }
function Build-AccentPicker {
    $wpAccent.Children.Clear()
    $ck = Get-AccentChave
    $atual = if ($script:Cfg[$ck]) { ([string]$script:Cfg[$ck]).ToUpper() } else { $null }
    $bw = New-Object Windows.Controls.Button; $bw.Style = $win.FindResource('Ghost'); $bw.Margin = '0,0,10,8'
    $nomePadrao = if ($script:Neon) { 'Azul neon (padrão)' } elseif ($script:Vidro) { 'Azul-petróleo (padrão)' } else { 'Cor do Windows' }
    $bw.Content = if ($atual) { $nomePadrao } else { [string][char]0x2713 + "  $nomePadrao" }
    $bw.Add_Click({ Set-AccentEscolha $null }); [void]$wpAccent.Children.Add($bw)
    foreach ($c in $script:AccentOpcoes) {
        $bo = New-Object Windows.Controls.Border; $bo.Width = 30; $bo.Height = 30; $bo.CornerRadius = 15; $bo.Margin = '0,0,8,8'; $bo.Cursor = 'Hand'; $bo.Tag = $c
        $bo.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString($c); $bo.ToolTip = $c
        if ($atual -eq $c) { $bo.BorderBrush = [Windows.Media.Brushes]::White; $bo.BorderThickness = 3 }
        $bo.Add_MouseLeftButtonUp({ param($s) Set-AccentEscolha $s.Tag }); [void]$wpAccent.Children.Add($bo)
    }
    $bp = New-Object Windows.Controls.Button; $bp.Style = $win.FindResource('Ghost'); $bp.Margin = '4,0,0,8'
    $bp.Content = if ($atual -and $script:AccentOpcoes -notcontains $atual) { [string][char]0x2713 + "  Personalizada ($atual)" } else { 'Personalizada...' }
    $bp.Add_Click({
        $d = New-Object System.Windows.Forms.ColorDialog; $d.FullOpen = $true
        if ($d.ShowDialog() -eq 'OK') { Set-AccentEscolha ('#{0:X2}{1:X2}{2:X2}' -f $d.Color.R, $d.Color.G, $d.Color.B) } })
    [void]$wpAccent.Children.Add($bp)
}
function Set-AccentEscolha($hex) {
    $script:Cfg[(Get-AccentChave)] = $hex; Save-Cfg; Build-AccentPicker
    $nova = if ($hex) { $hex } elseif ($script:Neon) { '#2F9BFF' } elseif ($script:Vidro) { if ($script:Claro) { '#2B7F9E' } else { '#5FB3CF' } } else { $script:AccentWin }
    if ($nova -eq $AccentHex) { return }
    Restart-RodinNaPagina 'a nova cor'
}
# Troca de tema sem perguntar: o ROdin guarda a página e a posição da janela, fecha e reabre sozinho em poucos segundos
function Restart-RodinNaPagina([string]$oque) {
    try {
        $pg = @($Pages.Children | Where-Object { $_.Visibility -eq 'Visible' -and $_.Name } | Select-Object -First 1)
        if ($pg.Count) { $tag = $pg[0].Name; if ($tag -eq 'pConversor' -and $script:CvTab) { $tag += "|$($script:CvTab)" }; Set-Content -Path (Join-Path $env:TEMP 'rodin-abrir.txt') -Value $tag -Encoding UTF8 }
        $b = if ($win.WindowState -eq 'Normal') { New-Object Windows.Rect($win.Left, $win.Top, $win.ActualWidth, $win.ActualHeight) } else { $win.RestoreBounds }
        Set-Content -Path (Join-Path $env:TEMP 'rodin-janela.txt') -Value ('{0};{1};{2};{3};{4}' -f [int]$b.Left, [int]$b.Top, [int]$b.Width, [int]$b.Height, $win.WindowState) -Encoding ASCII
    } catch {}
    Log "Aplicando $($oque): o ROdin reabre em instantes nesta mesma página."
    $cmd = "Wait-Process -Id $PID -EA SilentlyContinue; Start-Process powershell.exe -ArgumentList '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$script:OdinPs1`"'"
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)))
    try {
        $an = New-Object Windows.Media.Animation.DoubleAnimation(1, 0, [TimeSpan]::FromMilliseconds(180))
        $an.Add_Completed({ $script:SairDeVez = $true; $win.Close() })
        $win.Content.BeginAnimation([Windows.UIElement]::OpacityProperty, $an)
    } catch { $script:SairDeVez = $true; $win.Close() }
}
function Ask-Reiniciar([string]$oque) {
    if (Confirm "Reiniciar o ROdin agora para aplicar $oque?") {
        $cmd = "Wait-Process -Id $PID -EA SilentlyContinue; Start-Sleep 1; Start-Process powershell.exe -ArgumentList '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$script:OdinPs1`"'"
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -EncodedCommand ' + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)))
        $script:SairDeVez = $true; $win.Close()
    } else { Log "A mudança vai aparecer na próxima vez que você abrir o ROdin." }
}
function New-OpcaoBtn([string]$texto, [bool]$marcado, $tag, [scriptblock]$acao, [string]$cor) {
    $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,8,8'; $b.Tag = $tag
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
    if ($cor) { $sw = New-Object Windows.Controls.Border; $sw.Width = 16; $sw.Height = 16; $sw.CornerRadius = 5; $sw.Margin = '0,0,8,0'; $sw.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString($cor); $sw.BorderBrush = Brush '#5A5A64'; $sw.BorderThickness = 1; [void]$sp.Children.Add($sw) }
    $t = New-Object Windows.Controls.TextBlock; $t.Text = $(if ($marcado) { [string][char]0x2713 + '  ' + $texto } else { $texto }); [void]$sp.Children.Add($t)
    if ($marcado) { $b.BorderBrush = Brush $AccentHex }
    $b.Content = $sp; $b.Add_Click($acao); $b
}
function Build-Aparencia {
    $wpTema.Children.Clear(); $wpDensidade.Children.Clear(); $wpEscala.Children.Clear()
    $tAtual = if ($script:Cfg.Tema -and $script:Temas.Contains([string]$script:Cfg.Tema)) { [string]$script:Cfg.Tema } elseif ($script:TemaEscolhido) { [string]$script:TemaEscolhido } else { 'Vidro escuro' }
    foreach ($n in $script:Temas.Keys) { $tm = $script:Temas[$n]; $bc = New-Object Windows.Media.BrushConverter
        $b = New-Object Windows.Controls.Button; $b.Style = $win.FindResource('Ghost'); $b.Margin = '0,0,10,10'; $b.Tag = $n; $b.Padding = '6'; if ($n -eq $tAtual) { $b.BorderBrush = Brush $AccentHex; $b.BorderThickness = 2 }
        $sp = New-Object Windows.Controls.StackPanel
        $mini = New-Object Windows.Controls.Border; $mini.Width = 104; $mini.Height = 50; $mini.CornerRadius = 6; $mini.Background = $bc.ConvertFromString($tm.Bg); $mini.BorderBrush = $bc.ConvertFromString($tm.CardBorda); $mini.BorderThickness = 1
        $g = New-Object Windows.Controls.Grid; $c1 = New-Object Windows.Controls.ColumnDefinition; $c1.Width = 26; [void]$g.ColumnDefinitions.Add($c1); [void]$g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
        $nav = New-Object Windows.Controls.StackPanel; $nav.Margin = '4,6,2,0'; foreach ($k in 0..3) { $r = New-Object Windows.Controls.Border; $r.Height = 4; $r.CornerRadius = 2; $r.Margin = '0,0,0,4'; $r.Background = if ($k -eq 0) { Brush $AccentHex } else { $bc.ConvertFromString($tm.GhostBorda) }; [void]$nav.Children.Add($r) }
        $area = New-Object Windows.Controls.Border; $area.Background = $bc.ConvertFromString($tm.Area); $area.CornerRadius = 4; $area.Margin = '0,4,4,4'; [Windows.Controls.Grid]::SetColumn($area, 1)
        $cs = New-Object Windows.Controls.StackPanel; $cs.Margin = '4'; foreach ($k in 0..1) { $cd = New-Object Windows.Controls.Border; $cd.Height = 18; $cd.CornerRadius = 3; $cd.Margin = '0,0,0,4'; $cd.Background = $bc.ConvertFromString($tm.Card); $cd.BorderBrush = $bc.ConvertFromString($tm.CardBorda); $cd.BorderThickness = 1; [void]$cs.Children.Add($cd) }; $area.Child = $cs
        [void]$g.Children.Add($nav); [void]$g.Children.Add($area); $mini.Child = $g
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $(if ($n -eq $tAtual) { [string][char]0x2713 + ' ' + $n } else { $n }); $tx.HorizontalAlignment = 'Center'; $tx.Margin = '0,6,0,0'; $tx.FontSize = 12
        [void]$sp.Children.Add($mini); [void]$sp.Children.Add($tx); $b.Content = $sp
        $b.Add_Click({ param($s) Set-Aparencia 'Tema' $s.Tag }); [void]$wpTema.Children.Add($b) }
    $dAtual = if ($script:Cfg.Densidade -in @('Confortavel', 'Compacto')) { [string]$script:Cfg.Densidade } elseif ($script:Densidade) { [string]$script:Densidade } else { 'Confortavel' }
    foreach ($d in @(@('Confortavel', 'Confortável'), @('Compacto', 'Compacto'))) { [void]$wpDensidade.Children.Add((New-OpcaoBtn $d[1] ($d[0] -eq $dAtual) $d[0] { param($s) Set-Aparencia 'Densidade' $s.Tag } $null)) }
    foreach ($e in @(90, 100, 115, 130)) { [void]$wpEscala.Children.Add((New-OpcaoBtn "$e%" ($e -eq $script:Escala) $e { param($s) Set-Escala ([int]$s.Tag) } $null)) }
}
function Set-Aparencia([string]$chave, [string]$valor) {
    $atual = if ($script:Cfg[$chave]) { [string]$script:Cfg[$chave] } elseif ($chave -eq 'Tema') { 'Vidro escuro' } else { 'Confortavel' }
    if ($atual -eq $valor) { return }
    $script:Cfg[$chave] = $valor; Save-Cfg; Build-Aparencia
    Restart-RodinNaPagina $(if ($chave -eq 'Tema') { "o tema $valor" } else { 'a nova densidade' })
}
function Set-Escala([int]$e) {
    $script:Escala = $e; $script:Cfg.Escala = $e; Save-Cfg
    $f = $e / 100.0; $win.Content.LayoutTransform = New-Object Windows.Media.ScaleTransform($f, $f)
    Build-Aparencia
}
$btnTemaExportar.Add_Click({
    $d = New-Object Microsoft.Win32.SaveFileDialog; $d.Filter = 'Tema do ROdin|*.rodintheme'; $d.FileName = 'meu-tema.rodintheme'
    if ($d.ShowDialog()) {
        $t = [ordered]@{ Odin = 'tema'; Tema = $(if ($script:Cfg.Tema) { $script:Cfg.Tema } else { 'Vidro escuro' }); Accent = $script:Cfg.Accent; AccentVidro = $script:Cfg.AccentVidro; Densidade = $(if ($script:Cfg.Densidade) { $script:Cfg.Densidade } else { 'Confortavel' }); Escala = $script:Escala }
        try { $t | ConvertTo-Json | Set-Content $d.FileName -Encoding UTF8; Log "Tema exportado para $($d.FileName)" } catch { Log "Não consegui salvar o tema: $($_.Exception.Message)" }
    } })
$btnTemaImportar.Add_Click({
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Tema do ROdin|*.rodintheme;*.odintheme|Todos os arquivos|*.*'
    if (-not $d.ShowDialog()) { return }
    try { $t = Get-Content $d.FileName -Raw -Encoding UTF8 | ConvertFrom-Json } catch { Log 'Esse arquivo não é um tema válido do ROdin.'; return }
    if ($t.Tema -and $script:Temas.Contains([string]$t.Tema)) { $script:Cfg.Tema = [string]$t.Tema }
    $script:Cfg.Accent = if ($t.Accent -match '^#[0-9A-Fa-f]{6}$') { [string]$t.Accent } else { $null }
    $script:Cfg.AccentVidro = if ($t.AccentVidro -match '^#[0-9A-Fa-f]{6}$') { [string]$t.AccentVidro } else { $null }
    if ($t.Densidade -in @('Confortavel', 'Compacto')) { $script:Cfg.Densidade = [string]$t.Densidade }
    Save-Cfg
    if ([int]$t.Escala -in @(90, 100, 115, 130)) { Set-Escala ([int]$t.Escala) }
    Build-Aparencia; Build-AccentPicker; Ask-Reiniciar 'o tema importado' })
$btnTemaPadrao.Add_Click({
    if (-not (Confirm 'Voltar o tema, a cor, a densidade e o tamanho para o padrão?')) { return }
    $script:Cfg.Tema = $null; $script:Cfg.Accent = $null; $script:Cfg.AccentVidro = $null; $script:Cfg.Densidade = $null; Save-Cfg
    Set-Escala 100; Build-AccentPicker; Ask-Reiniciar 'o visual padrão' })
Add-Montar 'pConfig' { Build-Aparencia; Build-AccentPicker }
if ($script:Escala -ne 100) { $f = $script:Escala / 100.0; $win.Content.LayoutTransform = New-Object Windows.Media.ScaleTransform($f, $f) }
$chkMica.Add_Click({ $script:Cfg.Mica = [bool]$chkMica.IsChecked; Save-Cfg; Log 'Feche e abra o ROdin de novo para aplicar o efeito transparente.' })
$win.Add_SourceInitialized({
    try {
        $h = (New-Object System.Windows.Interop.WindowInteropHelper($win)).Handle
        [OdinNative.Win]::DarkTitle($h)
        if ($script:Vidro) {
            # barra de título da mesma cor do vidro (Windows 11); o vidro tem fundo próprio, então o Mica fica de fora
            $cc = [Windows.Media.ColorConverter]::ConvertFromString($(if ($script:Neon) { '#061430' } elseif ($script:Claro) { '#F2F6F8' } else { '#0C1D25' }))
            try { [OdinNative.Win]::Caption($h, [int]$cc.R + 256 * [int]$cc.G + 65536 * [int]$cc.B) } catch {}
        } elseif ($BuildNo -ge 22621 -and $script:Cfg.Mica -ne $false) {
            $win.Background = [Windows.Media.Brushes]::Transparent
            [System.Windows.Interop.HwndSource]::FromHwnd($h).CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Transparent
            if ([OdinNative.Win]::Mica($h) -ne 0) { $win.Background = Brush $script:TemaBg }
        }
    } catch { $win.Background = Brush $script:TemaBg }
})
$tPcName.Text = "$env:COMPUTERNAME  ·  monitorando em tempo real"; try { Update-Faixa } catch {}
# Saudação do Painel (muda com a hora do dia)
$script:NomeOla = if ("$($script:Cfg.Apelido)".Trim()) { "$($script:Cfg.Apelido)".Trim() } else { Get-NomeWindows }
function Update-Saudacao {
    $hh = (Get-Date).Hour; if ($script:OlaHora -eq $hh) { return }; $script:OlaHora = $hh
    $sau = if ($hh -lt 5) { 'Boa noite' } elseif ($hh -lt 12) { 'Bom dia' } elseif ($hh -lt 18) { 'Boa tarde' } else { 'Boa noite' }
    $tPainelOla.Text = if ($script:NomeOla) { "$sau, $($script:NomeOla)" } else { $sau }
}
Update-Saudacao
$tVersao.Text = "versão $OdinVersion"

# fim: Layout

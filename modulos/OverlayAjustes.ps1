# Odin - modulos\OverlayAjustes.ps1
# Troca o card "Overlay" da pagina Modo Partida por uma tela de ajustes com previa.
# As mudancas sao gravadas em %APPDATA%\Odin\overlay.json e o overlay aplica na hora.
#
# No Odin.ps1:
#   . (Join-Path $OdinDir 'modulos\OverlayAjustes.ps1')     (logo depois do OverlayControle.ps1)
#   Add-OdinOverlayAjustes $btnPartidaOn                    (depois dos Add_Click do Modo Partida)

$script:OvAj = @{ Arq = (Join-Path $env:APPDATA 'Odin\overlay.json'); Cfg = $null; P = @{} }

function Get-OvAjPadrao {
    @{
        PosX = 20; PosY = 20; Escala = 1.0; OpacidadeFundo = 0.4; Compacto = $false; SoEmJogos = $true; Estilo = 'Completo'
        MetaFps = 150; AlertaGpuC = 80; AlertaCpuC = 85; PingHost = '1.1.1.1'
        Itens = @{ Low = $true; Vram = $true; WattsClock = $true; PerdaPacotes = $true; Grafico = $true }
        Atalhos = @{ Mostrar = 'Alt+O'; Mover = 'Alt+M'; Compacto = 'Alt+K' }
    }
}

function ConvertTo-OvAjHash($o) {
    if ($o -is [Management.Automation.PSCustomObject]) {
        $h = @{}
        foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = ConvertTo-OvAjHash $p.Value }
        return $h
    }
    return $o
}

function Read-OvAjCfg {
    $cfg = Get-OvAjPadrao
    if (-not (Test-Path $script:OvAj.Arq)) { return $cfg }
    try { $lido = ConvertTo-OvAjHash (Get-Content $script:OvAj.Arq -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { return $cfg }
    foreach ($k1 in @($cfg.Keys)) {
        if (-not $lido.ContainsKey($k1)) { continue }
        if ($cfg[$k1] -is [hashtable]) {
            if ($lido[$k1] -is [hashtable]) { foreach ($k2 in @($cfg[$k1].Keys)) { if ($lido[$k1].ContainsKey($k2)) { $cfg[$k1][$k2] = $lido[$k1][$k2] } } }
        } else { $cfg[$k1] = $lido[$k1] }
    }
    return $cfg
}

function Save-OvAjCfg {
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path $script:OvAj.Arq) | Out-Null
        # mantem a posicao que o overlay salvou (Alt+M) em vez de sobrescrever
        $atual = Read-OvAjCfg
        if (-not $script:OvAj.ResetPos) { $script:OvAj.Cfg.PosX = $atual.PosX; $script:OvAj.Cfg.PosY = $atual.PosY }
        $script:OvAj.ResetPos = $false
        $script:OvAj.Cfg | ConvertTo-Json -Depth 4 | Set-Content -Path $script:OvAj.Arq -Encoding UTF8
    } catch {}
}

# grava 0,4 s depois da ultima mudanca (evita gravar a cada passo do slider)
function Save-OvAjAgendado {
    if (-not $script:OvAj.Timer) {
        $script:OvAj.Timer = [Windows.Threading.DispatcherTimer]::new()
        $script:OvAj.Timer.Interval = [TimeSpan]::FromMilliseconds(400)
        $script:OvAj.Timer.Add_Tick({ $script:OvAj.Timer.Stop(); Save-OvAjCfg })
    }
    $script:OvAj.Timer.Stop(); $script:OvAj.Timer.Start()
}

# Envia um sinal ao overlay; se ele estiver fechado, abre e tenta por ate 8 s
function Send-OvAjSinal([string]$nome) {
    if (-not (Test-OdinOverlay)) { Start-OdinOverlay }
    $estado = @{ N = 0 }
    $t = [Windows.Threading.DispatcherTimer]::new(); $t.Interval = [TimeSpan]::FromMilliseconds(500)
    $t.Add_Tick({
        $estado.N++
        try { $ev = [Threading.EventWaitHandle]::OpenExisting($nome); [void]$ev.Set(); $ev.Dispose(); $this.Stop() }
        catch { if ($estado.N -ge 16) { $this.Stop() } }
    }.GetNewClosure())
    $t.Start()
}

function OvAjPincel([string]$hex) { return [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }

# ---------- Previa ----------
function New-OvAjCelula([string]$valor, [string]$unidade, [string]$cor = '#FFFFFF', [switch]$UnidadeAntes) {
    $tb = [Windows.Controls.TextBlock]::new(); $tb.VerticalAlignment = 'Bottom'
    $v = [Windows.Documents.Run]::new($valor); $v.FontSize = 12; $v.Foreground = OvAjPincel $cor
    $u = [Windows.Documents.Run]::new($unidade); $u.FontSize = 9; $u.Foreground = OvAjPincel '#C9C9C9'
    if ($UnidadeAntes) { $tb.Inlines.Add($u); $tb.Inlines.Add($v) } else { $tb.Inlines.Add($v); $tb.Inlines.Add($u) }
    return $tb
}

function New-OvAjLinha([string]$rotulo, [string]$cor, [object[]]$celulas) {
    $g = [Windows.Controls.Grid]::new()
    foreach ($w in 42, 46, 58, 74, 50) { $cd = [Windows.Controls.ColumnDefinition]::new(); $cd.Width = [Windows.GridLength]::new($w); $g.ColumnDefinitions.Add($cd) }
    $r = [Windows.Controls.TextBlock]::new(); $r.Text = $rotulo; $r.FontSize = 12; $r.FontWeight = 'SemiBold'; $r.Foreground = OvAjPincel $cor
    [void]$g.Children.Add($r)
    for ($i = 0; $i -lt $celulas.Count; $i++) {
        if ($null -eq $celulas[$i]) { continue }
        [Windows.Controls.Grid]::SetColumn($celulas[$i], $i + 1); [void]$g.Children.Add($celulas[$i])
    }
    return $g
}

function New-OvAjPrevia {
    $P = $script:OvAj.P
    $grau = [string][char]0x00B0 + 'C'
    $P.GpuW = New-OvAjCelula '142' 'W'
    $P.CpuClock = New-OvAjCelula '4.1' 'GHz'
    $P.Perda = New-OvAjCelula '0' '% perda'
    $P.Low = New-OvAjCelula '141' '1% ' '#FFD25A' -UnidadeAntes
    $vramCel = New-OvAjCelula '6.1' ' / 8 GB'; [Windows.Controls.Grid]::SetColumnSpan($vramCel, 3)
    [Windows.Controls.Grid]::SetColumnSpan($P.Perda, 2)

    $P.Vram = New-OvAjLinha 'VRAM' '#9FB4FF' @($vramCel)
    $P.Cheio = [Windows.Controls.StackPanel]::new()
    foreach ($linha in @(
        (New-OvAjLinha 'GPU' '#7EC8FF' @((New-OvAjCelula '97' '%'), (New-OvAjCelula '61' $grau), (New-OvAjCelula '2580' 'MHz'), $P.GpuW)),
        $P.Vram,
        (New-OvAjLinha 'CPU' '#FFB347' @((New-OvAjCelula '34' '%'), (New-OvAjCelula '58' $grau), $P.CpuClock)),
        (New-OvAjLinha 'RAM' '#D6A4FF' @((New-OvAjCelula '31' '%'), (New-OvAjCelula '9.8' 'GB'), (New-OvAjCelula '3200' 'MHz'))),
        (New-OvAjLinha 'PING' '#5FE0C0' @((New-OvAjCelula '45' 'ms'), $P.Perda)),
        (New-OvAjLinha 'FPS' '#FF6F6F' @((New-OvAjCelula '162' '' '#5FE0C0'), $P.Low, (New-OvAjCelula '6.2' 'ms'))))) { [void]$P.Cheio.Children.Add($linha) }

    $P.Graf = [Windows.Controls.Canvas]::new(); $P.Graf.Width = 240; $P.Graf.Height = 30; $P.Graf.HorizontalAlignment = 'Left'
    $P.Graf.Margin = [Windows.Thickness]::new(0, 4, 0, 0)
    $tracejada = [Windows.Shapes.Line]::new(); $tracejada.X1 = 0; $tracejada.X2 = 240; $tracejada.Y1 = 15; $tracejada.Y2 = 15
    $tracejada.Stroke = OvAjPincel '#55FFFFFF'; $tracejada.StrokeDashArray = [Windows.Media.DoubleCollection]::new([double[]]@(3, 3))
    $curva = [Windows.Shapes.Polyline]::new(); $curva.Stroke = OvAjPincel '#5FE0C0'; $curva.StrokeThickness = 1.5
    $curva.Points = [Windows.Media.PointCollection]::Parse('0,22 12,21 24,23 36,20 48,22 60,8 72,22 84,21 96,23 108,20 120,22 132,21 144,5 156,22 168,21 180,23 192,20 204,22 216,10 228,22 240,21')
    [void]$P.Graf.Children.Add($tracejada); [void]$P.Graf.Children.Add($curva)
    [void]$P.Cheio.Children.Add($P.Graf)

    $P.Comp = [Windows.Controls.TextBlock]::new(); $P.Comp.FontSize = 12; $P.Comp.Foreground = OvAjPincel '#FFFFFF'
    foreach ($par in @(@('FPS ', '#FF6F6F'), @('162', '#5FE0C0'), @('  1% ', '#C9C9C9'), @('141', '#FFD25A'), @('   PING ', '#5FE0C0'), @('45 ms', '#FFFFFF'),
                       @('   GPU ', '#7EC8FF'), @("61$grau", '#FFFFFF'), @('   CPU ', '#FFB347'), @("58$grau", '#FFFFFF'))) {
        $run = [Windows.Documents.Run]::new($par[0]); $run.Foreground = OvAjPincel $par[1]; $P.Comp.Inlines.Add($run)
    }

    $conteudo = [Windows.Controls.Grid]::new()
    [void]$conteudo.Children.Add($P.Cheio); [void]$conteudo.Children.Add($P.Comp)
    $sombra = [Windows.Media.Effects.DropShadowEffect]::new(); $sombra.ShadowDepth = 0; $sombra.BlurRadius = 3; $sombra.Color = [Windows.Media.Colors]::Black
    $conteudo.Effect = $sombra

    $P.Caixa = [Windows.Controls.Border]::new()
    $P.Caixa.CornerRadius = [Windows.CornerRadius]::new(6); $P.Caixa.Padding = [Windows.Thickness]::new(8, 5, 8, 5)
    $P.Caixa.HorizontalAlignment = 'Left'; $P.Caixa.VerticalAlignment = 'Top'
    $P.Caixa.Child = $conteudo
    $P.Caixa.SetValue([Windows.Controls.TextBlock]::FontFamilyProperty, [Windows.Media.FontFamily]::new('Consolas'))
    $P.Caixa.SetValue([Windows.Controls.TextBlock]::ForegroundProperty, (OvAjPincel '#FFFFFF'))

    $tela = [Windows.Controls.Border]::new()
    $tela.Background = OvAjPincel '#3A4250'; $tela.CornerRadius = [Windows.CornerRadius]::new(8)
    $tela.Padding = [Windows.Thickness]::new(12); $tela.MinHeight = 165; $tela.ClipToBounds = $true
    $tela.Child = $P.Caixa
    return $tela
}

function Update-OvAjPrevia {
    $c = $script:OvAj.Cfg; $P = $script:OvAj.P
    if (-not $P.Caixa) { return }
    $P.Vram.Visibility     = if ($c.Itens.Vram) { 'Visible' } else { 'Collapsed' }
    $P.Graf.Visibility     = if ($c.Itens.Grafico) { 'Visible' } else { 'Collapsed' }
    $P.Low.Visibility      = if ($c.Itens.Low) { 'Visible' } else { 'Hidden' }
    $P.GpuW.Visibility     = if ($c.Itens.WattsClock) { 'Visible' } else { 'Hidden' }
    $P.CpuClock.Visibility = if ($c.Itens.WattsClock) { 'Visible' } else { 'Hidden' }
    $P.Perda.Visibility    = if ($c.Itens.PerdaPacotes) { 'Visible' } else { 'Hidden' }
    $P.Cheio.Visibility    = if ($c.Compacto) { 'Collapsed' } else { 'Visible' }
    $P.Comp.Visibility     = if ($c.Compacto) { 'Visible' } else { 'Collapsed' }
    $esc = [double]$c.Escala
    $P.Caixa.LayoutTransform = [Windows.Media.ScaleTransform]::new($esc, $esc)
    $alfa = [byte][math]::Round([math]::Max(0, [math]::Min(1, [double]$c.OpacidadeFundo)) * 255)
    $P.Caixa.Background = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb($alfa, 0, 0, 0))
}

# ---------- Controles ----------
function New-OvAjTitulo([string]$texto, [bool]$primeiro = $false) {
    $t = [Windows.Controls.TextBlock]::new(); $t.Text = $texto; $t.FontSize = 12
    $t.Foreground = OvAjPincel '#A0A6B0'
    $t.Margin = [Windows.Thickness]::new(0, $(if ($primeiro) { 0 } else { 14 }), 0, 6)
    return $t
}

function New-OvAjCheck([string]$texto, [bool]$marcado, [string]$chave, [string]$grupo) {
    $cb = [Windows.Controls.CheckBox]::new(); $cb.Content = $texto; $cb.IsChecked = $marcado
    $cb.Margin = [Windows.Thickness]::new(0, 3, 0, 3); $cb.Tag = @{ Chave = $chave; Grupo = $grupo }
    $cb.Add_Click({
        $tg = $this.Tag
        if ($tg.Grupo) { $script:OvAj.Cfg[$tg.Grupo][$tg.Chave] = [bool]$this.IsChecked } else { $script:OvAj.Cfg[$tg.Chave] = [bool]$this.IsChecked }
        if ($tg.Chave -ne 'SoEmJogos') { $script:OvAj.Cfg.Estilo = 'Personalizado'; Update-OvAjEstilo }
        Update-OvAjPrevia; Save-OvAjAgendado
    })
    return $cb
}

function New-OvAjSlider([string]$texto, [string]$chave, [double]$min, [double]$max, [double]$passo) {
    $linha = [Windows.Controls.DockPanel]::new(); $linha.Margin = [Windows.Thickness]::new(0, 4, 0, 4)
    $rot = [Windows.Controls.TextBlock]::new(); $rot.Text = $texto; $rot.Width = 80; $rot.VerticalAlignment = 'Center'
    $val = [Windows.Controls.TextBlock]::new(); $val.Width = 44; $val.TextAlignment = 'Right'; $val.VerticalAlignment = 'Center'
    [Windows.Controls.DockPanel]::SetDock($rot, 'Left'); [Windows.Controls.DockPanel]::SetDock($val, 'Right')
    $sl = [Windows.Controls.Slider]::new(); $sl.Minimum = $min; $sl.Maximum = $max; $sl.TickFrequency = $passo
    $sl.IsSnapToTickEnabled = $true; $sl.VerticalAlignment = 'Center'; $sl.Margin = [Windows.Thickness]::new(6, 0, 6, 0)
    $sl.Value = [double]$script:OvAj.Cfg[$chave]
    $val.Text = '{0:0}%' -f ($sl.Value * 100)
    $sl.Tag = @{ Chave = $chave; Rotulo = $val }
    $sl.Add_ValueChanged({
        $tg = $this.Tag
        $script:OvAj.Cfg[$tg.Chave] = [math]::Round($this.Value, 2)
        $tg.Rotulo.Text = '{0:0}%' -f ($this.Value * 100)
        Update-OvAjPrevia; Save-OvAjAgendado
    })
    [void]$linha.Children.Add($rot); [void]$linha.Children.Add($val); [void]$linha.Children.Add($sl)
    return $linha
}

function New-OvAjNumero([string]$texto, [string]$chave, [int]$min, [int]$max, [string]$sufixo) {
    $linha = [Windows.Controls.StackPanel]::new(); $linha.Orientation = 'Horizontal'; $linha.Margin = [Windows.Thickness]::new(0, 3, 0, 3)
    $rot = [Windows.Controls.TextBlock]::new(); $rot.Text = $texto; $rot.Width = 100; $rot.VerticalAlignment = 'Center'; $linha.Width = 230
    $tb = [Windows.Controls.TextBox]::new(); $tb.Width = 64; $tb.Text = [string]$script:OvAj.Cfg[$chave]; $tb.VerticalAlignment = 'Center'
    $tb.Tag = @{ Chave = $chave; Min = $min; Max = $max }
    $tb.Add_TextChanged({
        $tg = $this.Tag; $n = 0
        if ([int]::TryParse($this.Text.Trim(), [ref]$n) -and $n -ge $tg.Min -and $n -le $tg.Max) {
            $script:OvAj.Cfg[$tg.Chave] = $n; Save-OvAjAgendado
        }
    })
    $suf = [Windows.Controls.TextBlock]::new(); $suf.Text = $sufixo; $suf.Margin = [Windows.Thickness]::new(6, 0, 0, 0); $suf.VerticalAlignment = 'Center'
    [void]$linha.Children.Add($rot); [void]$linha.Children.Add($tb); [void]$linha.Children.Add($suf)
    return $linha
}

function New-OvAjBotao([string]$texto, [scriptblock]$acao) {
    $b = [Windows.Controls.Button]::new(); $b.Content = $texto; $b.Margin = [Windows.Thickness]::new(0, 0, 8, 8)
    if ($script:OvAj.Ghost) { $b.Style = $script:OvAj.Ghost }
    $b.Add_Click($acao)
    return $b
}

# ---------- Estilos prontos: Completo, Mínimo e Personalizado ----------
function Set-OvAjEstilo([string]$nome) {
    $c = $script:OvAj.Cfg
    switch ($nome) {
        'Completo' { foreach ($k in @($c.Itens.Keys)) { $c.Itens[$k] = $true }; $c.Compacto = $false }
        'Mínimo'   { foreach ($k in @($c.Itens.Keys)) { $c.Itens[$k] = $false }; $c.Itens.Low = $true; $c.Compacto = $true }
    }
    $c.Estilo = $nome; Save-OvAjCfg
    if ($nome -ne 'Personalizado') { Reset-OvAjPainel } else { Update-OvAjEstilo }
}
function Update-OvAjEstilo {
    foreach ($b in @($script:OvAj.BotoesEstilo)) {
        if ($b.Tag -eq [string]$script:OvAj.Cfg.Estilo) { $b.ClearValue([Windows.FrameworkElement]::StyleProperty) } elseif ($script:OvAj.Ghost) { $b.Style = $script:OvAj.Ghost }
    }
}
function New-OvAjPainel {
    $cfg = $script:OvAj.Cfg
    $grade = [Windows.Controls.Grid]::new(); $grade.Margin = [Windows.Thickness]::new(0, 8, 0, 0)
    foreach ($w in 1, 1.1) { $cd = [Windows.Controls.ColumnDefinition]::new(); $cd.Width = [Windows.GridLength]::new($w, 'Star'); $grade.ColumnDefinitions.Add($cd) }

    $esq = [Windows.Controls.StackPanel]::new(); $esq.Margin = [Windows.Thickness]::new(0, 0, 20, 0)
    [void]$esq.Children.Add((New-OvAjTitulo 'Estilo' $true))
    $wpEst = [Windows.Controls.WrapPanel]::new(); $script:OvAj.BotoesEstilo = @()
    foreach ($e in @(@('Completo', 'Tudo: FPS, 1% low, gráfico, temperaturas, VRAM, watts e rede'), @('Mínimo', 'Uma linha só: FPS, 1% low, temperaturas e ping'), @('Personalizado', 'Você escolhe o que aparece logo abaixo'))) {
        $b = [Windows.Controls.Button]::new(); $b.Content = $e[0]; $b.Tag = $e[0]; $b.ToolTip = $e[1]; $b.Margin = [Windows.Thickness]::new(0, 0, 8, 6)
        $b.Add_Click({ Set-OvAjEstilo ([string]$this.Tag) }); [void]$wpEst.Children.Add($b); $script:OvAj.BotoesEstilo += $b
    }
    [void]$esq.Children.Add($wpEst)
    [void]$esq.Children.Add((New-OvAjTitulo 'O que mostrar'))
    foreach ($it in @(@('Low', '1% low'), @('Vram', 'VRAM'), @('WattsClock', 'Watts e clock'), @('PerdaPacotes', 'Perda de pacotes'), @('Grafico', 'Gráfico de frametime'))) {
        [void]$esq.Children.Add((New-OvAjCheck $it[1] ([bool]$cfg.Itens[$it[0]]) $it[0] 'Itens'))
    }
    [void]$esq.Children.Add((New-OvAjTitulo 'Modo'))
    [void]$esq.Children.Add((New-OvAjCheck 'Modo compacto' ([bool]$cfg.Compacto) 'Compacto' ''))
    [void]$esq.Children.Add((New-OvAjCheck 'Só aparecer com jogo aberto' ([bool]$cfg.SoEmJogos) 'SoEmJogos' ''))
    [void]$esq.Children.Add((New-OvAjTitulo 'Aparência'))
    [void]$esq.Children.Add((New-OvAjSlider 'Tamanho' 'Escala' 0.8 1.5 0.05))
    [void]$esq.Children.Add((New-OvAjSlider 'Fundo' 'OpacidadeFundo' 0 1 0.05))
    # os alertas e os botões ficam embaixo da prévia, para tudo caber na tela
    $dir = [Windows.Controls.StackPanel]::new()
    [void]$dir.Children.Add((New-OvAjTitulo 'Prévia' $true))
    [void]$dir.Children.Add((New-OvAjPrevia))
    [void]$dir.Children.Add((New-OvAjTitulo 'Alertas'))
    $wpAl = [Windows.Controls.WrapPanel]::new(); [void]$dir.Children.Add($wpAl)
    [void]$wpAl.Children.Add((New-OvAjNumero 'Meta de FPS' 'MetaFps' 30 500 'FPS'))
    [void]$wpAl.Children.Add((New-OvAjNumero 'GPU acima de' 'AlertaGpuC' 50 110 ([string][char]0x00B0 + 'C')))
    [void]$wpAl.Children.Add((New-OvAjNumero 'CPU acima de' 'AlertaCpuC' 50 110 ([string][char]0x00B0 + 'C')))

    $botoes = [Windows.Controls.WrapPanel]::new(); $botoes.Margin = [Windows.Thickness]::new(0, 14, 0, 0)
    [void]$botoes.Children.Add((New-OvAjBotao 'Testar alerta' { Send-OvAjSinal 'OdinOverlayTesteAlerta' }))
    [void]$botoes.Children.Add((New-OvAjBotao 'Posicionar (Alt+M)' { Send-OvAjSinal 'OdinOverlayMover' }))
    [void]$botoes.Children.Add((New-OvAjBotao 'Ligar / desligar' { if (Test-OdinOverlay) { Stop-OdinOverlay } else { Start-OdinOverlay } }))
    [void]$botoes.Children.Add((New-OvAjBotao 'Restaurar padrão' {
        $script:OvAj.Cfg = Get-OvAjPadrao; $script:OvAj.ResetPos = $true; Save-OvAjCfg; Reset-OvAjPainel
    }))
    [void]$dir.Children.Add($botoes)

    [Windows.Controls.Grid]::SetColumn($dir, 1)
    [void]$grade.Children.Add($esq); [void]$grade.Children.Add($dir)
    Update-OvAjEstilo
    return $grade
}

function Reset-OvAjPainel {
    $pai = $script:OvAj.Pai
    $i = $pai.Children.IndexOf($script:OvAj.Painel)
    $script:OvAj.P = @{}
    $novo = New-OvAjPainel
    $pai.Children.RemoveAt($i); $pai.Children.Insert($i, $novo)
    $script:OvAj.Painel = $novo
    Update-OvAjPrevia
}

# Procura o botao antigo "Mostrar / esconder overlay" e troca a linha dele pelo painel novo
function Add-OdinOverlayAjustes($Qualquer) {
    # sobe ate a raiz da janela a partir de qualquer controle (ex.: $btnPartidaOn)
    $Raiz = $Qualquer
    while ($Raiz -is [Windows.DependencyObject]) { $acima = [Windows.LogicalTreeHelper]::GetParent($Raiz); if ($null -eq $acima) { break }; $Raiz = $acima }
    $fila = [Collections.Generic.Queue[object]]::new(); $fila.Enqueue($Raiz); $botao = $null
    while ($fila.Count -gt 0 -and -not $botao) {
        $n = $fila.Dequeue()
        if ($n -is [Windows.Controls.Button] -and "$($n.Content)" -eq 'Mostrar / esconder overlay') { $botao = $n; break }
        if ($n -is [Windows.DependencyObject]) { foreach ($f in [Windows.LogicalTreeHelper]::GetChildren($n)) { $fila.Enqueue($f) } }
    }
    if (-not $botao) { if (Get-Command Log -ErrorAction SilentlyContinue) { Log 'Ajustes do overlay: card do overlay nao encontrado.' }; return }

    $script:OvAj.Ghost = $botao.TryFindResource('Ghost')
    $script:OvAj.Cfg = Read-OvAjCfg

    $linha = $botao.Parent
    $pai = $linha.Parent
    if (-not ($pai -is [Windows.Controls.Panel])) { $pai = $linha; $linha = $botao }   # botao direto no card

    $painel = New-OvAjPainel
    $i = $pai.Children.IndexOf($linha)
    $pai.Children.RemoveAt($i); $pai.Children.Insert($i, $painel)
    $script:OvAj.Pai = $pai; $script:OvAj.Painel = $painel

    foreach ($c in $pai.Children) {
        if ($c -is [Windows.Controls.TextBlock] -and "$($c.Text)" -like 'Fica por cima*') {
            $c.Text = 'Aparece por cima do jogo em janela sem bordas. Atalhos: Alt+O mostrar, Alt+M mover, Alt+K compacto. As mudanças valem na hora.'
        }
    }
    Update-OvAjPrevia
}

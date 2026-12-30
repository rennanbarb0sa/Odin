# ROdin - caixas de texto e listas no tema do ROdin.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= JANELAS NO TEMA DO ROdin (caixa de texto, listas)
function New-JanelaRodin([int]$larg, [string]$titulo, [string]$sub, $icone) {
    $dw = New-Object Windows.Window; $dw.Title = "ROdin - $titulo"; $dw.Width = $larg; $dw.SizeToContent = 'Height'; $dw.ResizeMode = 'NoResize'; $dw.WindowStyle = 'None'; $dw.AllowsTransparency = $true; $dw.Background = [Windows.Media.Brushes]::Transparent
    $dw.ShowInTaskbar = $false
    if ($win -and $win.IsVisible) { $dw.Owner = $win; $dw.WindowStartupLocation = 'CenterOwner' } else { $dw.WindowStartupLocation = 'CenterScreen' }
    $dw.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Text, Segoe UI'); $dw.Foreground = (Brush '#FFFFFF'); $dw.FontSize = 14
    $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 16; $bd.BorderThickness = 1; $bd.Margin = '14'
    $bd.Background = (Brush $(if ($script:TemaBg) { $script:TemaBg } else { '#202024' })); $bd.BorderBrush = (Brush $(if ($script:Neon) { '#805CA8FF' } else { '#3A3A42' }))
    $bd.Effect = New-Object Windows.Media.Effects.DropShadowEffect -Property @{ BlurRadius = 28; ShadowDepth = 4; Opacity = 0.55 }
    $g = New-Object Windows.Controls.Grid
    foreach ($h in @('Auto', '*', 'Auto')) { $rd = New-Object Windows.Controls.RowDefinition; $rd.Height = $h; [void]$g.RowDefinitions.Add($rd) }
    $hd = New-Object Windows.Controls.DockPanel; $hd.Margin = '22,18,16,14'; $hd.Background = [Windows.Media.Brushes]::Transparent
    $x = New-Object Windows.Controls.Button; $x.Content = [string][char]0xE711; $x.FontFamily = New-Object Windows.Media.FontFamily('Segoe Fluent Icons, Segoe MDL2 Assets'); $x.VerticalAlignment = 'Top'; $x.IsCancel = $true
    try { $x.Style = $win.FindResource('Ghost') } catch {}; $x.Background = [Windows.Media.Brushes]::Transparent; $x.BorderBrush = [Windows.Media.Brushes]::Transparent; $x.Margin = '8,0,0,0'
    $x.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() }); [Windows.Controls.DockPanel]::SetDock($x, 'Right'); [void]$hd.Children.Add($x)
    if ($icone) { $icone.Margin = '0,0,14,0'; $icone.VerticalAlignment = 'Center'; [Windows.Controls.DockPanel]::SetDock($icone, 'Left'); [void]$hd.Children.Add($icone) }
    $tsp = New-Object Windows.Controls.StackPanel; $tsp.VerticalAlignment = 'Center'
    $tt = New-Object Windows.Controls.TextBlock; $tt.Text = $titulo; $tt.FontSize = 20; $tt.FontWeight = 'SemiBold'; [void]$tsp.Children.Add($tt)
    $ts = New-Object Windows.Controls.TextBlock; $ts.Text = $sub; $ts.TextWrapping = 'Wrap'; $ts.Foreground = (Brush '#C8C8D0'); $ts.FontSize = 13.5; $ts.Margin = '0,2,0,0'; if ($sub) { [void]$tsp.Children.Add($ts) }
    [void]$hd.Children.Add($tsp); [void]$g.Children.Add($hd)
    $hd.Add_MouseLeftButtonDown({ param($s) try { [Windows.Window]::GetWindow($s).DragMove() } catch {} })
    $corpo = New-Object Windows.Controls.StackPanel; $corpo.Margin = '22,0,22,14'; [Windows.Controls.Grid]::SetRow($corpo, 1); [void]$g.Children.Add($corpo)
    $rod = New-Object Windows.Controls.Border; $rod.Padding = '22,14'; $rod.CornerRadius = '0,0,16,16'; $rod.Background = (Brush '#1E1E22'); $rod.BorderBrush = (Brush '#2E2E34'); $rod.BorderThickness = '0,1,0,0'
    [Windows.Controls.Grid]::SetRow($rod, 2); [void]$g.Children.Add($rod)
    $bd.Child = $g; $dw.Content = $bd
    $dw.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $s.Close() } })
    @{ W = $dw; Corpo = $corpo; Rodape = $rod; Sub = $ts }
}
function New-BotaoRodin([string]$txt, [string]$tipo = '') {
    $b = New-Object Windows.Controls.Button; $b.Content = $txt; $b.Margin = '8,0,0,0'
    try { $b.Style = if ($tipo -eq 'ghost') { $win.FindResource('Ghost') } else { $win.FindResource([Windows.Controls.Button]) } } catch {}
    if ($tipo -eq 'perigo') { $b.Background = (New-Object Windows.Media.BrushConverter).ConvertFromString('#C42B1C'); $b.Foreground = [Windows.Media.Brushes]::White; $b.Effect = $null }
    $b
}
# Pergunta um texto (no lugar da caixa do Windows). Devolve '' se cancelar.
function Ask-Texto([string]$msg, [string]$Titulo = 'ROdin', [string]$Padrao = '', [switch]$Perigo) {
    try {
        $j = New-JanelaRodin 500 $Titulo '' $null
        $tm = New-Object Windows.Controls.TextBlock; $tm.Text = $msg; $tm.TextWrapping = 'Wrap'; $tm.Foreground = (Brush '#C8C8D0'); $tm.Margin = '0,0,0,12'; [void]$j.Corpo.Children.Add($tm)
        $tb = New-Object Windows.Controls.TextBox; $tb.Text = $Padrao; $tb.FontSize = 15; [void]$j.Corpo.Children.Add($tb); $script:AskTb = $tb
        $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.HorizontalAlignment = 'Right'
        $bn = New-BotaoRodin 'Cancelar' 'ghost'; $bn.Add_Click({ param($s) [Windows.Window]::GetWindow($s).Close() })
        $by = New-BotaoRodin 'OK' $(if ($Perigo) { 'perigo' } else { '' }); $by.IsDefault = $true
        $by.Add_Click({ param($s) $script:AskRes = $script:AskTb.Text; [Windows.Window]::GetWindow($s).Close() })
        [void]$sp.Children.Add($bn); [void]$sp.Children.Add($by); $j.Rodape.Child = $sp
        $script:AskRes = ''
        $j.W.Add_ContentRendered({ try { $script:AskTb.Focus(); $script:AskTb.SelectAll() } catch {} })
        [void]$j.W.ShowDialog(); return [string]$script:AskRes
    } catch { return [string][Microsoft.VisualBasic.Interaction]::InputBox($msg, $Titulo, $Padrao) }
}

# fim: JanelasTema

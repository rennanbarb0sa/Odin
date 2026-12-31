# ROdin - abas de dentro das páginas compridas e listas que se ajustam à altura da janela.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# Cada parte da página vai para um painel, e a aba mostra um painel por vez. Os cartões que o ROdin já mostra ou esconde sozinho continuam assim dentro do painel.
$script:PagAbas = @{}
function New-PaginaAbas([string]$Pg, [object[]]$Defs) {
    $pri = @($Defs[0][2])[0]; $pai = $pri.Parent
    $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,0,0,12'; $pai.Children.Insert($pai.Children.IndexOf($pri), $wp)
    $abas = @(); $ids = @{}
    foreach ($d in $Defs) {
        $sp = New-Object Windows.Controls.StackPanel
        foreach ($el in @($d[2])) { $el.Parent.Children.Remove($el); [void]$sp.Children.Add($el) }
        $abas += , @($d[1], $sp); $ids[$d[0]] = $d[1]
    }
    # os painéis só entram depois que todos os cartões saíram: a posição da fileira de abas muda quando sai um cartão de cima
    $i = $pai.Children.IndexOf($wp); foreach ($a in $abas) { $i++; $pai.Children.Insert($i, $a[1]) }
    $script:PagAbas[$Pg] = @{ Wp = $wp; Ids = $ids }
    New-SubAbas $wp $abas ''
}
New-PaginaAbas 'pInicializacao' @(@('progs', 'Programas', @($bdInResumo, $bdInProgs)), @('boot', 'Tempo de boot', @($gdInBoot, $bdInAtrasos)))
New-PaginaAbas 'pRede' @(@('vel', 'Velocidade', $bdRedeVel), @('prov', 'Monitor do provedor', $bdRedeProv), @('diag', 'Diagnóstico e DNS', @($bdRedeDiag, $bdRedeDns)))
New-PaginaAbas 'pReparo' @(@('rep', 'Segurança e reparo', @($bdRepSeg, $bdRepWin)), @('pontos', 'Pontos de restauração', $bdRepPontos))
New-PaginaAbas 'pDesinstalar' @(@('progs', 'Programas', $bdDesProgs), @('apps', 'Apps pré-instalados', $bdDesApps))
# avisos de reiniciar e de ponto de restauração ficam acima das abas, para aparecer nas duas
$dp = $bdDrvPc.Parent; foreach ($el in $bdDrvReiniciar, $bdDrvRestore) { $dp.Children.Remove($el); $dp.Children.Insert($dp.Children.IndexOf($bdDrvPc), $el) }
New-PaginaAbas 'pDrivers' @(@('pc', 'Drivers do PC', @($bdDrvPc, $wpDrvFiltros, $tDrvStatus, $spDrvBlocos, $bdDrvEmDia)), @('ferr', 'Ferramentas e histórico', $bdDrvMais))

# A lista cresce ou encolhe até a página caber na janela: a rolagem fica só dentro da lista, e os botões da página não saem da tela
$script:ListasAltura = @{}
function Add-ListaAltura($Sv, $Lista, [double]$Min) {
    if (-not $script:ListasAltura[$Sv.Name]) {
        $script:ListasAltura[$Sv.Name] = New-Object System.Collections.ArrayList
        $Sv.Add_ScrollChanged({ param($o, $e)
            if ($e.OriginalSource -ne $o -or ($e.ExtentHeightChange -eq 0 -and $e.ViewportHeightChange -eq 0)) { return }
            foreach ($x in $script:ListasAltura[$o.Name]) { Set-ListaAltura $o $x.L $x.Min }
        })
    }
    [void]$script:ListasAltura[$Sv.Name].Add(@{ L = $Lista; Min = $Min })
    # ao trocar de aba ou de página, confere de novo depois que a tela se arrumou
    $Lista.Tag = @{ Sv = $Sv; Min = $Min }
    $Lista.Add_IsVisibleChanged({ param($o) if ($o.IsVisible) { $script:ListaVez = $o; [void]$win.Dispatcher.BeginInvoke([Action]{ $o = $script:ListaVez; Set-ListaAltura $o.Tag.Sv $o $o.Tag.Min }, [Windows.Threading.DispatcherPriority]::Background) } })
}
function Get-ListaAltura([double]$Atual, [double]$Tela, [double]$Conteudo, [double]$Min) { [math]::Max($Min, [math]::Floor($Atual + $Tela - $Conteudo - 1)) }
function Set-ListaAltura($Sv, $L, [double]$Min) {
    if (-not $L.IsVisible -or $L.ActualHeight -le 0 -or $Sv.ViewportHeight -le 0) { return }
    $h = Get-ListaAltura $L.ActualHeight $Sv.ViewportHeight $Sv.ExtentHeight $Min
    # lista do Windows tem altura fixa; a lista de cartões só tem um limite, para não sobrar espaço vazio quando é curta
    if ($L -is [Windows.Controls.ScrollViewer]) { if ([double]::IsInfinity($L.MaxHeight) -or [math]::Abs($L.MaxHeight - $h) -gt 2) { $L.MaxHeight = $h } }
    elseif ([math]::Abs($L.Height - $h) -gt 2) { $L.Height = $h }
}
foreach ($x in @(@($pInicializacao, $svInLista, 240), @($pLinha, $svTl, 300), @($pDesinstalar, $lvProgs, 200), @($pDesinstalar, $lvBloat, 200), @($pReparo, $lvPontos, 150), @($svDrivers, $lvDrivers, 120),
        @($pArquivos, $lvMapa, 200), @($pArquivos, $lvMaiores, 200), @($pArquivos, $lvDup, 200), @($pAndroid, $lvMf, 180), @($pAndroid, $lvAnd, 200), @($pTv, $lvTvLoja, 180), @($pTv, $lvTv, 180))) { Add-ListaAltura $x[0] $x[1] $x[2] }

# fim: Abas

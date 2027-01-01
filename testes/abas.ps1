# Testa as abas de dentro das páginas (modulos\Abas.ps1): nada some da janela, um painel por vez, atalhos que existem e a conta da altura das listas.
$ErrorActionPreference = 'Stop'; $falhas = 0; $raiz = Split-Path $PSScriptRoot
function Ok($c, $t) { if ($c) { "ok     $t" | Out-Host } else { "FALHOU $t" | Out-Host; $script:falhas++ } }
. (Join-Path $PSScriptRoot 'comum\ler-odin.ps1'); $txt = Get-TextoOdin $raiz
Add-Type -AssemblyName PresentationFramework
$x = [regex]::Replace([regex]::Match($txt, "(?s)\`$xamlText = @'\r?\n(.*?)\r?\n'@").Groups[1].Value, '__[A-Z0-9]+__', '#FF3366AA')
$win = [Windows.Markup.XamlReader]::Parse($x)
foreach ($m in [regex]::Matches($x, 'x:Name="([^"]+)"')) { $el = $win.FindName($m.Groups[1].Value); if ($el) { Set-Variable -Scope Script -Name $m.Groups[1].Value -Value $el } }
$script:Cfg = @{};
$cop = [IO.File]::ReadAllText((Join-Path $raiz 'modulos\CopiarUnidade.ps1'))
. ([scriptblock]::Create([regex]::Match($cop, '(?s)function New-SubAbas.*?(?=function Get-CopTarefa)').Value))
function Conta($n) { $k = 1; foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($n)) { if ($c -is [Windows.DependencyObject]) { $k += Conta $c } }; $k }
$pags = $pInicializacao, $pRede, $pReparo, $pDesinstalar, $pDrivers; $antes = @($pags | ForEach-Object { Conta $_ })
. ([scriptblock]::Create([IO.File]::ReadAllText((Join-Path $raiz 'modulos\Abas.ps1'))))
$i = 0; foreach ($p in $pags) {
    $a = $script:PagAbas[$p.Name]; $info = $a.Wp.Tag; $n = $info.Abas.Count
    # a página ganha a fileira de abas (1 + botões e o texto de cada um) e um painel por aba; o resto tem de continuar lá
    Ok ((Conta $p) -ge $antes[$i] + 1 + 2 * $n) "$($p.Name): nada sumiu"; $i++
    foreach ($nome in $a.Ids.Values) { Set-SubAba $a.Wp $nome; $v = @($info.Abas | Where-Object { $_[1].Visibility -eq 'Visible' }); Ok ($v.Count -eq 1 -and $v[0][0] -eq $nome) "$($p.Name): só a aba $nome aparece" }
}
# atalhos do tipo 'pRede|diag' no código todo: a aba existe
$cf = [regex]::Match([IO.File]::ReadAllText((Join-Path $raiz 'modulos\Configuracoes.ps1')), "PagAbas\['pConfig'\] = (@\{.*\})").Groups[1].Value; $wpCfgSecoes = $null; $script:PagAbas['pConfig'] = & ([scriptblock]::Create($cf))
$alvos = @([regex]::Matches($txt, "'(p[A-Z]\w+)\|(\w+)'") | ForEach-Object { , @($_.Groups[1].Value, $_.Groups[2].Value) } | Where-Object { $_[0] -notin 'pConversor', 'pOtimizar' })
Ok ($alvos.Count -ge 8) "achou os atalhos ($($alvos.Count))"
foreach ($a in $alvos) { Ok ($script:PagAbas[$a[0]] -and $script:PagAbas[$a[0]].Ids[$a[1]]) "atalho $($a[0])|$($a[1])" }
# nomes de aba usados pelos botões do Celular e da TV
foreach ($k in 'Mob', 'Tv') { $def = [regex]::Match($txt, "New-SubAbas \`$wp${k}Abas @\((.*?)\) '(Mobile|Tv)'").Groups[1].Value; $nomes = @([regex]::Matches($def, "@\('([^']+)'") | ForEach-Object { $_.Groups[1].Value })
    foreach ($n in @([regex]::Matches($txt, "Set-SubAba \`$wp${k}Abas '([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)) { Ok ($nomes -contains $n) "$k`: aba $n existe" } }
# altura da lista: ocupa o que sobra, respeita o mínimo e não fica oscilando
Ok ((Get-ListaAltura 330 700 1000 200) -eq 200) 'lista: não passa do mínimo'
$h = Get-ListaAltura 330 900 700 200; Ok ($h -eq 529 -and [math]::Abs((Get-ListaAltura $h 900 (370 + $h) 200) - $h) -le 2) 'lista: ocupa o que sobra e para'
if ($falhas) { "$falhas falha(s)" | Out-Host; exit 1 }; 'Abas: tudo certo.' | Out-Host

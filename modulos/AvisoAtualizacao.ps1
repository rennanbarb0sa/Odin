# ROdin - aviso de versão nova: botão na barra de cima, notificação do Windows com botões e atalho no ícone perto do relógio.
# Nada é instalado sem a pessoa confirmar. O pacote continua conferido com o GitHub antes de instalar (Install-Update, no Odin.ps1).

# >>> aviso-atualizacao
# Lista de novidades das notas da versão, em texto simples
function Get-UpdItens([string]$Notas) {
    # nas notas do GitHub vale só a parte Novidades (a outra é a lista de arquivos para baixar)
    $m = [regex]::Match("$Notas", '(?ms)^##\s*Novidades\s*$(.*?)(?=^##\s|\z)'); if ($m.Success) { $Notas = $m.Groups[1].Value }
    @("$Notas" -split "`r?`n" | Where-Object { $_ -match '^\s*[-•*]\s+\S' } | ForEach-Object { (($_ -replace '^\s*[-•*]\s+', '') -replace '\*\*|`', '' -replace '\[([^\]]+)\]\([^)]+\)', '$1').Trim() } | Where-Object { $_ -and $_ -notmatch '(?i)sha-?256' })
}
function Get-UpdResumo([string]$Notas, [int]$Max = 130) {
    $i = @(Get-UpdItens $Notas); if (-not $i.Count) { return '' }
    $t = $i[0]; if ($t.Length -gt $Max) { $c = $t.LastIndexOf(' ', $Max - 1); if ($c -lt 40) { $c = $Max - 1 }; $t = $t.Substring(0, $c).TrimEnd(' ', ',', ';', ':') + '...' }
    $t
}
# avisar | esperar (em jogo) | nao (já avisou esta versão ou a pessoa desligou)
function Get-UpdDecisao([string]$Ver, [string]$Avisada, [bool]$EmJogo) { if ($Ver -eq $Avisada) { 'nao' } elseif ($EmJogo) { 'esperar' } else { 'avisar' } }
function Test-UpdHora($Ultima, [datetime]$Agora, [int]$Minutos = 60) { (-not $Ultima) -or ($Agora - [datetime]$Ultima).TotalMinutes -ge $Minutos -or [datetime]$Ultima -gt $Agora }
# >>> aviso-atualizacao-fim

$script:UpdUltima = $null; $script:UpdEspera = $false; $script:UpdPedido = ''
if ($null -eq $script:Cfg.UpdToast) { $script:Cfg.UpdToast = $true }
function Update-UpdAtalhos {
    $u = $script:UpdInfo; $t = if ($u) { "Atualizar para $($u.Ver)" } else { '' }
    $btnUpdTopo.Visibility = if ($u) { 'Visible' } else { 'Collapsed' }; $tUpdTopo.Text = $t
    if ($script:TrayUpd) { $script:TrayUpd.Visible = [bool]$u; $script:TrayUpdSep.Visible = [bool]$u; $script:TrayUpd.Text = $t }
}
function Send-UpdAviso {
    $u = $script:UpdInfo; if (-not $u) { return }
    $d = Get-UpdDecisao "$($u.Ver)" "$($script:Cfg.UpdAvisada)" ([bool]($script:JogoAtivo -or $script:Partida))
    $script:UpdEspera = $d -eq 'esperar'; if ($d -ne 'avisar') { return }
    $script:Cfg.UpdAvisada = "$($u.Ver)"; Save-Cfg
    $res = Get-UpdResumo "$($u.Notes)"; $tit = "ROdin $($u.Ver) disponível"; $txt = $(if ($res) { "$res`n" } else { '' }) + "Você tem a $OdinVersion."
    if (Add-Aviso $tit $(if ($res) { $res } else { 'versão nova' }) 'acao/atualizar' 'Atualizar agora') { return }   # o ROdin está na frente: aparece no canto dele
    if (-not $script:Cfg.UpdToast) { return }
    if (Show-Toast $tit $txt @(@('Atualizar agora', 'rodin:acao/atualizar'), @('O que mudou', 'rodin:acao/novidades'), @('Depois', '')) 'rodin:acao/novidades') { return }
    $script:BalloonAcao = { Invoke-RodinLink 'acao/novidades' }; try { $script:Tray.ShowBalloonTip(10000, $tit, "$txt Clique para ver.", 'Info') } catch {}
}
function Show-UpdNova($v) {
    $nova = -not $script:UpdInfo -or "$($script:UpdInfo.Ver)" -ne "$($v.Ver)"
    if ($script:UpdInfo -and $script:UpdInfo.Local -and -not (Test-Newer $v.Ver $script:UpdInfo.Ver)) { Update-UpdAtalhos; return }   # já há um pacote conferido desta versão em Downloads
    $script:UpdInfo = $v; $rUpdBanner.Text = "  Nova versão do ROdin disponível: $($v.Ver) (você tem a $OdinVersion)."
    $btnUpdNow.Visibility = 'Visible'; $tUpd.Text = "Versão $($v.Ver) disponível."
    if (($nova -or $v.Manual) -and ($v.Manual -or $script:UpdIgnorada -ne "$($v.Ver)|")) { $bdUpdate.Visibility = 'Visible' }
    Update-UpdAtalhos; try { Update-UpdCartao } catch {}
    if ($script:UpdPedido) { $p = $script:UpdPedido; $script:UpdPedido = ''; $script:Cfg.UpdAvisada = "$($v.Ver)"; Save-Cfg; if ($p -eq 'novidades') { Open-UpdNovidades } else { Open-UpdInstalar }; return }
    Send-UpdAviso
}
function Show-UpdEmDia {
    $tUpd.Text = "Você já tem a versão mais recente ($OdinVersion)."
    $script:UpdPedido = ''; if (-not ($win.IsVisible -and $win.IsActive)) { Notify 'ROdin em dia' "Você já tem a versão mais recente ($OdinVersion)." -SoBalao }
}
# As janelas abrem fora do relógio interno que chamou (senão ele fica parado esperando a resposta)
function Open-UpdInstalar { [void]$win.Dispatcher.BeginInvoke([Action]{ Show-Odin; Install-UpdInfo }) }
function Open-UpdNovidades { [void]$win.Dispatcher.BeginInvoke([Action]{
    Show-Odin; $u = $script:UpdInfo; if (-not $u) { return }; $i = @(Get-UpdItens "$($u.Notes)" | Select-Object -First 12)
    $t = if ($i.Count) { ($i | ForEach-Object { "• $_" }) -join "`n`n" } else { 'Esta versão não trouxe a lista de novidades.' }
    if (Confirm "$t`n`nO ROdin fecha, guarda a versão atual ($OdinVersion) e abre de novo sozinho." -Titulo "O que mudou na $($u.Ver)" -Botao 'Atualizar agora') { Install-UpdInfo -SemPerguntar } }) }
# Clique vindo da notificação. Se o ROdin foi reaberto nesse meio-tempo, procura de novo antes.
function Invoke-UpdLink([string]$q) {
    if ($script:UpdInfo) { if ($q -eq 'novidades') { Open-UpdNovidades } else { Open-UpdInstalar } } else { $script:UpdPedido = $q; Check-Update $true }
}
function Invoke-UpdRelogio {
    if ($script:UpdEspera) { Send-UpdAviso }
    if ($RepoOk -and $script:Cfg.AutoUpdate -and (Test-UpdHora $script:UpdUltima (Get-Date))) { Check-Update $false }
}
# menu do ícone perto do relógio no visual do ROdin (era o branco padrão do Windows)
try {
    if (-not ('RodinMenuCores' -as [type])) { Add-TypeCache 'menucores' @'
using System.Drawing; using System.Windows.Forms;
public class RodinMenuCores : ProfessionalColorTable {
    Color f, b, s; public RodinMenuCores(Color fundo, Color borda, Color sel) { f = fundo; b = borda; s = sel; UseSystemColors = false; }
    public override Color ToolStripDropDownBackground { get { return f; } } public override Color MenuBorder { get { return b; } } public override Color MenuItemBorder { get { return s; } }
    public override Color MenuItemSelected { get { return s; } } public override Color MenuItemSelectedGradientBegin { get { return s; } } public override Color MenuItemSelectedGradientEnd { get { return s; } }
    public override Color ImageMarginGradientBegin { get { return f; } } public override Color ImageMarginGradientMiddle { get { return f; } } public override Color ImageMarginGradientEnd { get { return f; } }
    public override Color SeparatorDark { get { return b; } } public override Color SeparatorLight { get { return f; } }
}
'@ -Referencias @('System.Windows.Forms', 'System.Drawing') }
    $h = { param($c) [System.Drawing.ColorTranslator]::FromHtml($c) }
    $mc = if ($script:Claro) { @('#FFFFFF', '#D5DAE1', '#E6EEF8', '#1B1F27') } elseif ($script:Neon) { @('#0B1A38', '#2C4C8C', '#1D4486', '#EAF2FF') } else { @('#202024', '#3A3A42', '#34343B', '#FFFFFF') }
    $script:MenuRender = New-Object System.Windows.Forms.ToolStripProfessionalRenderer (New-Object RodinMenuCores (& $h $mc[0]), (& $h $mc[1]), (& $h $mc[2])); $script:MenuRender.RoundedEdges = $false
    $mn = $script:Tray.ContextMenuStrip; $mn.Renderer = $script:MenuRender; $mn.ForeColor = & $h $mc[3]; $mn.ShowImageMargin = $false
    foreach ($it in $mn.Items) { $it.ForeColor = & $h $mc[3]; if ($it -is [System.Windows.Forms.ToolStripMenuItem]) { $it.Padding = New-Object System.Windows.Forms.Padding 0, 3, 0, 3 } }
    $script:TrayPaginas.DropDown.Renderer = $script:MenuRender; $script:TrayPaginas.DropDown.ShowImageMargin = $false; $script:TrayPaginas.DropDown.ForeColor = & $h $mc[3]; $script:TrayUpd.ForeColor = & $h $(if ($script:Claro) { '#1D5FA8' } else { '#60B8FF' })
} catch { Log "Menu perto do relógio: $($_.Exception.Message)" }
$btnUpdTopo.Add_Click({ Open-UpdNovidades })
$chkUpdToast.IsChecked = [bool]$script:Cfg.UpdToast; $chkUpdToast.Add_Click({ $script:Cfg.UpdToast = [bool]$chkUpdToast.IsChecked; Save-Cfg })
$script:UpdRelogio = New-Object Windows.Threading.DispatcherTimer; $script:UpdRelogio.Interval = [TimeSpan]::FromMinutes(1); $script:UpdRelogio.Add_Tick({ try { Invoke-UpdRelogio } catch { Log "Aviso de atualização: $($_.Exception.Message)" } }); $script:UpdRelogio.Start()

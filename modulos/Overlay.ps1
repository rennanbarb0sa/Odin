# =====================================================================
#  Odin - Overlay de jogo (estilo Afterburner)
#  Roda em um processo proprio. Inicie/encerre pelo OverlayControle.ps1.
#
#  Precisa (na pasta ..\ferramentas):
#    PresentMon.exe                 -> FPS, 1% low, frametime e grafico
#    LibreHardwareMonitorLib.dll    -> temperatura e clock da CPU
#    (+ HidSharp.dll, que vem junto no zip do LibreHardwareMonitor)
#  GPU: nvidia-smi (ja vem com o driver da NVIDIA)
#  Rodar como administrador (o Odin ja roda assim).
#
#  Atalhos padrao:  Alt+O mostrar/esconder | Alt+M mover | Alt+K compacto
#  Config:          %APPDATA%\Odin\overlay.json
#  Partidas:        %APPDATA%\Odin\partidas\*.json
# =====================================================================

$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# ---------- Instancia unica ----------
$criado = $false
$mutex = [Threading.Mutex]::new($true, 'OdinOverlay', [ref]$criado)
if (-not $criado) { return }

# ---------- Caminhos ----------
$RaizOdin   = Split-Path $PSScriptRoot
$Ferr       = Join-Path $RaizOdin 'ferramentas'
$PresentMon = Join-Path $Ferr 'PresentMon.exe'
# Se não estiver em ferramentas, usa o PresentMon que o ROdin baixou (Desempenho) ou o instalado pela Intel
if (-not (Test-Path $PresentMon)) {
    # só vale a versão que o ROdin baixou e conferiu (tem a ficha ao lado)
    $pmFicha = Get-ChildItem -Path (Join-Path $env:ProgramData 'Odin\motores\oficial\presentmon\*\rodin-conferido.json') -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if ($pmFicha) { $pmArq = Get-ChildItem -LiteralPath $pmFicha.DirectoryName -Filter 'PresentMon*.exe' | Select-Object -First 1; if ($pmArq) { $PresentMon = $pmArq.FullName } }
}
if (-not (Test-Path $PresentMon)) {
    foreach ($d in @("$env:ProgramFiles\Intel\PresentMon\PresentMonApplication", "$env:ProgramFiles\Intel\PresentMon")) {
        if (Test-Path -LiteralPath $d) { $pmArq = Get-ChildItem -LiteralPath $d -Filter 'PresentMon*.exe' -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Service|Setup' } | Select-Object -First 1; if ($pmArq) { $PresentMon = $pmArq.FullName; break } }
    }
}
$DllLhm     = Join-Path $Ferr 'LibreHardwareMonitorLib.dll'
$Dados      = Join-Path $env:APPDATA 'Odin'
$Partidas   = Join-Path $Dados 'partidas'
$ArqCfg     = Join-Path $Dados 'overlay.json'
$ArqLog     = Join-Path $Dados 'overlay.log'
New-Item -ItemType Directory -Force -Path $Dados, $Partidas | Out-Null

function Log([string]$msg) {
    try { Add-Content -Path $ArqLog -Value ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $msg) -Encoding UTF8 } catch {}
}

# ---------- Win32 ----------
if (-not ('OdinWin' -as [type])) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class OdinWin {
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll")] static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
    [DllImport("user32.dll")] static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, System.Text.StringBuilder sb, int max);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }

    public static int PidPrimeiroPlano() {
        uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return (int)p;
    }
    public static bool Tecla(int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; }
    // 3 = jogo em tela cheia exclusiva (Direct3D): o Windows não deixa nenhum overlay externo aparecer por cima
    [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int estado);
    public static int EstadoNotif() { int s = 0; try { SHQueryUserNotificationState(out s); } catch { } return s; }
    public static bool PrimeiroPlanoEmTelaCheia() {
        IntPtr h = GetForegroundWindow(); if (h == IntPtr.Zero) return false;
        System.Text.StringBuilder sb = new System.Text.StringBuilder(64); GetClassName(h, sb, 64);
        string cls = sb.ToString();
        if (cls == "Progman" || cls == "WorkerW" || cls == "Shell_TrayWnd") return false;
        RECT r; if (!GetWindowRect(h, out r)) return false;
        MONITORINFO mi = new MONITORINFO(); mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
        if (!GetMonitorInfo(MonitorFromWindow(h, 2), ref mi)) return false;
        return r.L <= mi.rcMonitor.L && r.T <= mi.rcMonitor.T && r.R >= mi.rcMonitor.R && r.B >= mi.rcMonitor.B;
    }
    // atravessa = cliques passam direto para o jogo
    public static void ClicarAtravessa(IntPtr h, bool atravessa) {
        long s = GetWindowLongPtr(h, -20).ToInt64();
        s |= 0x80000 | 0x80 | 0x8000000;           // LAYERED | TOOLWINDOW | NOACTIVATE
        if (atravessa) s |= 0x20; else s &= ~0x20L; // TRANSPARENT
        SetWindowLongPtr(h, -20, new IntPtr(s));
    }
    public static void ManterNoTopo(IntPtr h) { SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010); }
}
"@
}


# ---------- Leitor de FPS (C#, roda em thread propria) ----------
if (-not ('OdinFpsLeitor' -as [type])) {
    Add-Type @"
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Threading;
public class OdinFpsLeitor {
    readonly object trava = new object();
    readonly Dictionary<int, Queue<double[]>> filas = new Dictionary<int, Queue<double[]>>();  // [chegada, tempoEvento, frametime]
    readonly System.Diagnostics.Stopwatch relogio = System.Diagnostics.Stopwatch.StartNew();
    List<double> sessao = null;
    System.IO.TextReader leitor;
    public string Cabecalho = "", Coluna = "", ColunaTempo = "", Erro = "";
    public long Linhas = 0;
    public int PidJogo = 0;

    public void Iniciar(System.IO.TextReader r) {
        leitor = r;
        Thread t = new Thread(Ler); t.IsBackground = true; t.Start();
    }

    void Ler() {
        try {
            int iPid = -1, iFt = -1, iT = -1; double escalaT = 1; string linha;
            string[] nomesFt = { "MsBetweenPresents", "FrameTime", "MsBetweenAppStart", "MsBetweenDisplayChange" };
            while ((linha = leitor.ReadLine()) != null) {
                string[] c = linha.Split(',');
                if (iFt < 0) {
                    if (Cabecalho == "") Cabecalho = linha.Length > 500 ? linha.Substring(0, 500) : linha;
                    int p = Array.IndexOf(c, "ProcessID");
                    foreach (string n in nomesFt) { int i = Array.IndexOf(c, n); if (i >= 0 && p >= 0) { iPid = p; iFt = i; Coluna = n; break; } }
                    if (iFt >= 0) {
                        iT = Array.IndexOf(c, "TimeInMs"); ColunaTempo = "TimeInMs";
                        if (iT < 0) { iT = Array.IndexOf(c, "TimeInSeconds"); escalaT = 1000; ColunaTempo = "TimeInSeconds"; }
                        if (iT < 0) { iT = Array.IndexOf(c, "CPUStartTime"); escalaT = 1; ColunaTempo = "CPUStartTime"; }
                        if (iT < 0) ColunaTempo = "(chegada)";
                    }
                    continue;
                }
                if (c.Length <= Math.Max(iPid, Math.Max(iFt, iT))) continue;
                double ft, te; int pid;
                if (!double.TryParse(c[iFt], NumberStyles.Float, CultureInfo.InvariantCulture, out ft) || ft <= 0) continue;
                if (!int.TryParse(c[iPid], out pid)) continue;
                double chegada = relogio.Elapsed.TotalMilliseconds;
                if (iT < 0 || !double.TryParse(c[iT], NumberStyles.Float, CultureInfo.InvariantCulture, out te)) te = chegada; else te *= escalaT;
                lock (trava) {
                    Queue<double[]> q;
                    if (!filas.TryGetValue(pid, out q)) { q = new Queue<double[]>(); filas[pid] = q; }
                    q.Enqueue(new double[] { chegada, te, ft });
                    while (q.Count > 0 && te - q.Peek()[1] > 10000) q.Dequeue();
                    if (pid == PidJogo && sessao != null) sessao.Add(ft);
                    Linhas++;
                }
            }
        } catch (Exception e) { Erro = e.Message; }
    }

    // {fps, 1% low, frametime medio}; null se o processo nao esta renderizando
    public double[] Estat(int pid, out double[] ultimos) {
        ultimos = null; double[][] arr;
        lock (trava) { Queue<double[]> q; if (!filas.TryGetValue(pid, out q)) return null; arr = q.ToArray(); }
        int n = arr.Length; if (n < 2) return null;
        if (relogio.Elapsed.TotalMilliseconds - arr[n - 1][0] > 2000) return null;
        double fim = arr[n - 1][1], soma = 0; int cont = 0;
        double[] fts = new double[n];
        for (int i = 0; i < n; i++) { fts[i] = arr[i][2]; if (fim - arr[i][1] <= 1000) { soma += arr[i][2]; cont++; } }
        if (cont == 0) return null;
        int k = Math.Min(100, n); ultimos = new double[k]; Array.Copy(fts, n - k, ultimos, 0, k);
        Array.Sort(fts);
        double p99 = fts[Math.Min(n - 1, (int)Math.Floor(n * 0.99))];
        double media = soma / cont;
        return new double[] { 1000 / media, 1000 / p99, media };
    }

    public void IniciarSessao(int pid) { lock (trava) { sessao = new List<double>(); PidJogo = pid; } }
    public double[] FinalizarSessao() { lock (trava) { List<double> s = sessao; sessao = null; PidJogo = 0; return s == null ? null : s.ToArray(); } }
}
"@
}

# ---------- Configuracao ----------
function ConvertTo-Hash($o) {
    if ($o -is [Management.Automation.PSCustomObject]) {
        $h = @{}
        foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = ConvertTo-Hash $p.Value }
        return $h
    }
    return $o
}

function Ler-Config {
    $padrao = @{
        PosX = 20; PosY = 20
        Escala = 1.0               # tamanho (0.8 a 1.5)
        OpacidadeFundo = 0.4       # 0 = sem fundo, 1 = preto solido
        Compacto = $false
        SoEmJogos = $true          # so aparece com jogo em tela cheia
        Estilo = 'Completo'        # Completo, Mínimo ou Personalizado (escolhido no ROdin)
        MetaFps = 150
        AlertaGpuC = 80
        AlertaCpuC = 85
        PingHost = '1.1.1.1'
        Itens = @{ Low = $true; Vram = $true; WattsClock = $true; PerdaPacotes = $true; Grafico = $true }
        Atalhos = @{ Mostrar = 'Alt+O'; Mover = 'Alt+M'; Compacto = 'Alt+K' }
    }
    $lido = @{}
    if (Test-Path $ArqCfg) {
        try { $lido = ConvertTo-Hash (Get-Content $ArqCfg -Raw -Encoding UTF8 | ConvertFrom-Json) }
        catch { Log "overlay.json invalido, usando padrao: $($_.Exception.Message)"; $lido = @{} }
    }
    foreach ($k1 in @($padrao.Keys)) {
        if (-not $lido.ContainsKey($k1)) { continue }
        if ($padrao[$k1] -is [hashtable]) {
            if ($lido[$k1] -is [hashtable]) {
                foreach ($k2 in @($padrao[$k1].Keys)) {
                    if ($lido[$k1].ContainsKey($k2)) { $padrao[$k1][$k2] = $lido[$k1][$k2] }
                }
            }
        } else { $padrao[$k1] = $lido[$k1] }
    }
    return $padrao
}

function Salvar-Config {
    try {
        $E.Cfg | ConvertTo-Json -Depth 4 | Set-Content -Path $ArqCfg -Encoding UTF8
        $E.CfgData = (Get-Item $ArqCfg).LastWriteTimeUtc
    } catch { Log "Erro ao salvar config: $($_.Exception.Message)" }
}

# Aplica na hora as mudancas feitas pela tela de ajustes do Odin
function Recarregar-ConfigSeMudou {
    if (-not (Test-Path $ArqCfg)) { return }
    $data = (Get-Item $ArqCfg).LastWriteTimeUtc
    if ($E.CfgData -eq $data) { return }
    try { $null = Get-Content $ArqCfg -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop } catch { return }  # arquivo sendo gravado
    $E.CfgData = $data
    $E.Cfg = Ler-Config
    Ler-TodosAtalhos
    $dica.Text = "Arraste para mover  -  $($E.Cfg.Atalhos.Mover) para fixar"
    Aplicar-Config
    if (-not $E.Movendo) { $win.Left = $E.Cfg.PosX; $win.Top = $E.Cfg.PosY }
}

function Ler-Atalho([string]$texto) {
    $vks = [Collections.Generic.List[int]]::new()
    foreach ($parte in $texto.Split('+')) {
        $parte = $parte.Trim()
        switch ($parte.ToLower()) {
            'alt'   { $vks.Add(0x12) }
            'ctrl'  { $vks.Add(0x11) }
            'shift' { $vks.Add(0x10) }
            default { $vks.Add([Windows.Input.KeyInterop]::VirtualKeyFromKey([Windows.Input.Key]$parte)) }
        }
    }
    return ,$vks.ToArray()
}

# ---------- Estado ----------
$NaoJogos = @('explorer', 'dwm', 'chrome', 'msedge', 'firefox', 'opera', 'brave', 'vlc', 'Discord', 'Spotify',
              'powershell', 'pwsh', 'WindowsTerminal', 'ApplicationFrameHost', 'Lively', 'mpc-hc64', 'obs64')
$Inv  = [Globalization.CultureInfo]::InvariantCulture
$Fino = [string][char]0x2009
$Grau = [string][char]0x00B0 + 'C'

$E = @{
    Cfg = (Ler-Config); Tick = 0; Mostrar = $true; Movendo = $false
    Atalhos = @{}; EstadoTecla = @{}; AbaixoDesde = $null; Sessao = $null; Hwnd = [IntPtr]::Zero
    Ignorar = @{}; Fps = $null; PidJogo = 0; Processos = [Collections.ArrayList]::new(); Tarefas = [Collections.ArrayList]::new(); UltimoErro = ''
    Sair = [Threading.EventWaitHandle]::new($false, [Threading.EventResetMode]::ManualReset, 'OdinOverlaySair')
    SinalMover = [Threading.EventWaitHandle]::new($false, [Threading.EventResetMode]::AutoReset, 'OdinOverlayMover')
    SinalTeste = [Threading.EventWaitHandle]::new($false, [Threading.EventResetMode]::AutoReset, 'OdinOverlayTesteAlerta')
    TesteAte = $null; CfgData = $null
}
[void]$E.Sair.Reset()

function Ler-TodosAtalhos {
    foreach ($nomeAtalho in 'Mostrar', 'Mover', 'Compacto') {
        try { $E.Atalhos[$nomeAtalho] = Ler-Atalho $E.Cfg.Atalhos[$nomeAtalho] }
        catch { Log "Atalho invalido ($nomeAtalho): $($E.Cfg.Atalhos[$nomeAtalho])"; $E.Atalhos[$nomeAtalho] = @() }
        $E.EstadoTecla[$nomeAtalho] = $false
    }
}
Ler-TodosAtalhos
if (Test-Path $ArqCfg) { $E.CfgData = (Get-Item $ArqCfg).LastWriteTimeUtc }

$sync = [hashtable]::Synchronized(@{
    Ativo = $true
    Relogio = [Diagnostics.Stopwatch]::StartNew()
    Gpu = $null; Cpu = $null; Ram = $null; Ping = $null
    Erros = [Collections.ArrayList]::Synchronized([Collections.ArrayList]::new())
})

# ---------- Visual ----------
$conversor = [Windows.Media.BrushConverter]::new()
function P([string]$hex) { $b = $conversor.ConvertFromString($hex); $b.Freeze(); return $b }
$C = @{
    Gpu = P '#7EC8FF'; Cpu = P '#FFB347'; Ram = P '#D6A4FF'; Vram = P '#9FB4FF'; Ping = P '#5FE0C0'; Fps = P '#FF6F6F'
    Branco = P '#FFFFFF'; Unid = P '#C9C9C9'; Verde = P '#5FE0C0'; Amarelo = P '#FFD25A'
    Vermelho = P '#FF5A5A'; VermelhoFraco = P '#55FF5A5A'; Mover = P '#9FD3FF'; Meta = P '#55FFFFFF'
}

function Novo-Valor([string]$unidade, [switch]$UnidadeAntes) {
    $tb = [Windows.Controls.TextBlock]::new(); $tb.VerticalAlignment = 'Bottom'
    $v = [Windows.Documents.Run]::new('--'); $v.Foreground = $C.Branco; $v.FontSize = 15
    $textoUnid = if ($UnidadeAntes) { $unidade + $Fino } elseif ($unidade) { $Fino + $unidade } else { '' }
    $u = [Windows.Documents.Run]::new($textoUnid); $u.Foreground = $C.Unid; $u.FontSize = 11
    if ($UnidadeAntes) { $tb.Inlines.Add($u); $tb.Inlines.Add($v) } else { $tb.Inlines.Add($v); $tb.Inlines.Add($u) }
    return [pscustomobject]@{ Bloco = $tb; Valor = $v; Unidade = $u }
}

$Larguras = @(54, 58, 72, 92, 66)
function Nova-Linha([string]$rotulo, $pincel, [object[]]$celulas) {
    $grade = [Windows.Controls.Grid]::new()
    foreach ($w in $Larguras) {
        $cd = [Windows.Controls.ColumnDefinition]::new(); $cd.Width = [Windows.GridLength]::new($w); $grade.ColumnDefinitions.Add($cd)
    }
    $r = [Windows.Controls.TextBlock]::new(); $r.Text = $rotulo; $r.Foreground = $pincel
    $r.FontSize = 15; $r.FontWeight = 'SemiBold'; $r.VerticalAlignment = 'Bottom'
    [void]$grade.Children.Add($r)
    for ($i = 0; $i -lt $celulas.Count; $i++) {
        if ($null -eq $celulas[$i]) { continue }
        [Windows.Controls.Grid]::SetColumn($celulas[$i].Bloco, $i + 1)
        [void]$grade.Children.Add($celulas[$i].Bloco)
    }
    return $grade
}

function Novo-Run([string]$texto, $pincel, [double]$tam = 15, [switch]$Negrito) {
    $r = [Windows.Documents.Run]::new($texto); $r.Foreground = $pincel; $r.FontSize = $tam
    if ($Negrito) { $r.FontWeight = 'SemiBold' }
    return $r
}

# celulas
$U = @{
    GpuUso = Novo-Valor '%'; GpuTemp = Novo-Valor $Grau; GpuClock = Novo-Valor 'MHz'; GpuW = Novo-Valor 'W'
    Vram = Novo-Valor '/ 8 GB'
    CpuUso = Novo-Valor '%'; CpuTemp = Novo-Valor $Grau; CpuClock = Novo-Valor 'GHz'
    RamUso = Novo-Valor '%'; RamGb = Novo-Valor 'GB'; RamMhz = Novo-Valor 'MHz'
    Ping = Novo-Valor 'ms'; Perda = Novo-Valor '% perda'
    Fps = Novo-Valor ''; Low = Novo-Valor '1%' -UnidadeAntes; Ft = Novo-Valor 'ms'
}

# linhas
$L = @{
    Gpu  = Nova-Linha 'GPU'  $C.Gpu  @($U.GpuUso, $U.GpuTemp, $U.GpuClock, $U.GpuW)
    Vram = Nova-Linha 'VRAM' $C.Vram @($U.Vram)
    Cpu  = Nova-Linha 'CPU'  $C.Cpu  @($U.CpuUso, $U.CpuTemp, $U.CpuClock)
    Ram  = Nova-Linha 'RAM'  $C.Ram  @($U.RamUso, $U.RamGb, $U.RamMhz)
    Ping = Nova-Linha 'PING' $C.Ping @($U.Ping, $U.Perda)
    Fps  = Nova-Linha 'FPS'  $C.Fps  @($U.Fps, $U.Low, $U.Ft)
}
[Windows.Controls.Grid]::SetColumnSpan($U.Vram.Bloco, 3)
[Windows.Controls.Grid]::SetColumnSpan($U.Perda.Bloco, 2)

# grafico de frametime
$GW = 300; $GH = 42
$grafico = [Windows.Controls.Canvas]::new(); $grafico.Width = $GW; $grafico.Height = $GH
$grafico.Margin = [Windows.Thickness]::new(0, 4, 0, 0); $grafico.ClipToBounds = $true; $grafico.HorizontalAlignment = 'Left'
$linhaMeta = [Windows.Shapes.Line]::new()
$linhaMeta.X1 = 0; $linhaMeta.X2 = $GW; $linhaMeta.Y1 = $GH / 2; $linhaMeta.Y2 = $GH / 2
$linhaMeta.Stroke = $C.Meta; $linhaMeta.StrokeThickness = 1
$linhaMeta.StrokeDashArray = [Windows.Media.DoubleCollection]::new([double[]]@(3, 3))
$poli = [Windows.Shapes.Polyline]::new(); $poli.Stroke = $C.Verde; $poli.StrokeThickness = 1.5
[void]$grafico.Children.Add($linhaMeta); [void]$grafico.Children.Add($poli)

$painel = [Windows.Controls.StackPanel]::new()
foreach ($nomeLinha in 'Gpu', 'Vram', 'Cpu', 'Ram', 'Ping', 'Fps') { [void]$painel.Children.Add($L[$nomeLinha]) }
[void]$painel.Children.Add($grafico)

# modo compacto (uma linha)
$K = @{ Fps = Novo-Run '--' $C.Branco; Low = Novo-Run '--' $C.Branco; Ping = Novo-Run '--' $C.Branco; Gt = Novo-Run '--' $C.Branco; Ct = Novo-Run '--' $C.Branco }
$compacto = [Windows.Controls.TextBlock]::new()
foreach ($run in @(
    (Novo-Run 'FPS ' $C.Fps -Negrito), $K.Fps, (Novo-Run ('  1%' + $Fino) $C.Unid 11), $K.Low,
    (Novo-Run '   PING ' $C.Ping -Negrito), $K.Ping, (Novo-Run ($Fino + 'ms') $C.Unid 11),
    (Novo-Run '   GPU ' $C.Gpu -Negrito), $K.Gt, (Novo-Run ($Fino + $Grau) $C.Unid 11),
    (Novo-Run '   CPU ' $C.Cpu -Negrito), $K.Ct, (Novo-Run ($Fino + $Grau) $C.Unid 11))) { $compacto.Inlines.Add($run) }

$dica = [Windows.Controls.TextBlock]::new()
$dica.Text = "Arraste para mover  -  $($E.Cfg.Atalhos.Mover) para fixar"
$dica.Foreground = $C.Mover; $dica.FontSize = 11; $dica.Margin = [Windows.Thickness]::new(0, 0, 0, 4); $dica.Visibility = 'Collapsed'

$raiz = [Windows.Controls.Grid]::new()
[void]$raiz.Children.Add($painel); [void]$raiz.Children.Add($compacto)
$exterior = [Windows.Controls.StackPanel]::new()
[void]$exterior.Children.Add($dica); [void]$exterior.Children.Add($raiz)
$sombra = [Windows.Media.Effects.DropShadowEffect]::new()
$sombra.ShadowDepth = 0; $sombra.BlurRadius = 3; $sombra.Opacity = 1; $sombra.Color = [Windows.Media.Colors]::Black
$exterior.Effect = $sombra

$borda = [Windows.Controls.Border]::new()
$borda.CornerRadius = [Windows.CornerRadius]::new(6); $borda.Padding = [Windows.Thickness]::new(10, 6, 10, 6)
$borda.BorderThickness = [Windows.Thickness]::new(1); $borda.BorderBrush = [Windows.Media.Brushes]::Transparent
$borda.Child = $exterior

$win = [Windows.Window]::new()
$win.WindowStyle = 'None'; $win.AllowsTransparency = $true; $win.Background = [Windows.Media.Brushes]::Transparent
$win.Topmost = $true; $win.ShowInTaskbar = $false; $win.ShowActivated = $false
$win.SizeToContent = 'WidthAndHeight'; $win.ResizeMode = 'NoResize'
$win.FontFamily = [Windows.Media.FontFamily]::new('Consolas, Cascadia Mono')
$win.Left = $E.Cfg.PosX; $win.Top = $E.Cfg.PosY
$win.Content = $borda

function Aplicar-Config {
    $cfg = $E.Cfg
    $escala = [double]$cfg.Escala
    $borda.LayoutTransform = [Windows.Media.ScaleTransform]::new($escala, $escala)
    $alfa = [byte][math]::Round([math]::Max(0, [math]::Min(1, [double]$cfg.OpacidadeFundo)) * 255)
    $borda.Background = [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromArgb($alfa, 0, 0, 0))
    $painel.Visibility   = if ($cfg.Compacto) { 'Collapsed' } else { 'Visible' }
    $compacto.Visibility = if ($cfg.Compacto) { 'Visible' } else { 'Collapsed' }
    $L.Vram.Visibility   = if ($cfg.Itens.Vram) { 'Visible' } else { 'Collapsed' }
    $grafico.Visibility  = if ($cfg.Itens.Grafico) { 'Visible' } else { 'Collapsed' }
    $U.Low.Bloco.Visibility      = if ($cfg.Itens.Low) { 'Visible' } else { 'Hidden' }
    $U.GpuW.Bloco.Visibility     = if ($cfg.Itens.WattsClock) { 'Visible' } else { 'Hidden' }
    $U.CpuClock.Bloco.Visibility = if ($cfg.Itens.WattsClock) { 'Visible' } else { 'Hidden' }
    $U.Perda.Bloco.Visibility    = if ($cfg.Itens.PerdaPacotes) { 'Visible' } else { 'Hidden' }
}

# ---------- Coletores (rodam em segundo plano) ----------
function Iniciar-Processo([string]$exe, [string]$argumentos) {
    $psi = [Diagnostics.ProcessStartInfo]::new($exe, $argumentos)
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
    $proc = [Diagnostics.Process]::Start($psi)
    [void]$E.Processos.Add($proc)
    return $proc
}

function Iniciar-Tarefa([scriptblock]$codigo, [object[]]$argumentos) {
    $rs = [runspacefactory]::CreateRunspace(); $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($codigo)
    foreach ($a in $argumentos) { [void]$ps.AddArgument($a) }
    [void]$E.Tarefas.Add(@{ PS = $ps; RS = $rs; H = $ps.BeginInvoke() })
}

$codigoNvidia = {
    param($leitor, $sync)
    try {
        $inv = [Globalization.CultureInfo]::InvariantCulture; $estilo = [Globalization.NumberStyles]::Float
        while ($sync.Ativo) {
            $linha = $leitor.ReadLine()
            if ($null -eq $linha) { break }
            $col = $linha.Split(',')
            if ($col.Length -lt 6) { continue }
            $v = [object[]]::new(6)
            for ($i = 0; $i -lt 6; $i++) {
                $d = 0.0
                if ([double]::TryParse($col[$i].Trim(), $estilo, $inv, [ref]$d)) { $v[$i] = $d }
            }
            $sync.Gpu = @{ Uso = $v[0]; Temp = $v[1]; Clock = $v[2]; Watts = $v[3]; VramUsada = $v[4]; VramTotal = $v[5] }
        }
    } catch { [void]$sync.Erros.Add("nvidia-smi: $($_.Exception.Message)") }
}

$codigoColetor = {
    param($sync, $dllLhm, $hostPing)
    $comp = $null
    try {
        if (Test-Path $dllLhm) {
            try {
                Add-Type -Path $dllLhm -ErrorAction Stop
                $comp = New-Object LibreHardwareMonitor.Hardware.Computer
                $comp.IsCpuEnabled = $true
                $comp.Open()
            } catch { [void]$sync.Erros.Add("LibreHardwareMonitor: $($_.Exception.Message)"); $comp = $null }
        } else { [void]$sync.Erros.Add('LibreHardwareMonitorLib.dll nao encontrada: temperatura e clock da CPU ficam em --') }

        $ramMhz = $null
        try { foreach ($m in ([wmisearcher]'SELECT ConfiguredClockSpeed FROM Win32_PhysicalMemory').Get()) { $f = [double]$m['ConfiguredClockSpeed']; if ($f -gt $ramMhz) { $ramMhz = $f } } } catch {}

        $pinger = [Net.NetworkInformation.Ping]::new()
        $historico = [Collections.Generic.Queue[bool]]::new()

        while ($sync.Ativo) {
            $cron = [Diagnostics.Stopwatch]::StartNew()

            # CPU
            $cpu = @{ Uso = $null; Temp = $null; Clock = $null }
            if ($comp) {
                foreach ($hw in $comp.Hardware) {
                    if ($hw.HardwareType.ToString() -ne 'Cpu') { continue }
                    $hw.Update()
                    $temps = @{}; $somaClock = 0.0; $nClock = 0
                    foreach ($s in $hw.Sensors) {
                        if ($null -eq $s.Value) { continue }
                        $tipo = $s.SensorType.ToString()
                        if ($tipo -eq 'Load' -and $s.Name -eq 'CPU Total') { $cpu.Uso = [double]$s.Value }
                        elseif ($tipo -eq 'Temperature') { $temps[$s.Name] = [double]$s.Value }
                        elseif ($tipo -eq 'Clock' -and $s.Name -like 'Core #*') { $somaClock += [double]$s.Value; $nClock++ }
                    }
                    foreach ($nome in 'Core (Tctl/Tdie)', 'Core (Tctl)', 'Core (Tdie)', 'CPU Package') {
                        if ($temps.ContainsKey($nome)) { $cpu.Temp = $temps[$nome]; break }
                    }
                    if ($null -eq $cpu.Temp) { foreach ($t in $temps.Values) { if ($null -eq $cpu.Temp -or $t -gt $cpu.Temp) { $cpu.Temp = $t } } }
                    if ($nClock) { $cpu.Clock = $somaClock / $nClock }
                }
            }
            if ($null -eq $cpu.Uso) {
                try { $soma = 0.0; $n = 0; foreach ($p in ([wmisearcher]'SELECT LoadPercentage FROM Win32_Processor').Get()) { $soma += [double]$p['LoadPercentage']; $n++ }; if ($n) { $cpu.Uso = $soma / $n } } catch {}
            }
            $sync.Cpu = $cpu

            # RAM
            try {
                foreach ($os in ([wmisearcher]'SELECT TotalVisibleMemorySize, FreePhysicalMemory FROM Win32_OperatingSystem').Get()) {
                    $total = [double]$os['TotalVisibleMemorySize']; $usada = $total - [double]$os['FreePhysicalMemory']
                    $sync.Ram = @{ Uso = $usada / $total * 100; UsadaGB = $usada / 1MB; Mhz = $ramMhz }
                }
            } catch {}

            # Ping e perda de pacotes (ultimos 30 envios)
            $ok = $false; $ms = $null
            try { $resp = $pinger.Send($hostPing, 1000); if ($resp.Status -eq 'Success') { $ok = $true; $ms = [double]$resp.RoundtripTime } } catch {}
            $historico.Enqueue($ok); while ($historico.Count -gt 30) { [void]$historico.Dequeue() }
            $perdidos = 0; foreach ($x in $historico) { if (-not $x) { $perdidos++ } }
            $sync.Ping = @{ Ms = $ms; Perda = $perdidos / $historico.Count * 100 }

            $resta = 1000 - $cron.ElapsedMilliseconds
            if ($resta -gt 0) { Start-Sleep -Milliseconds $resta }
        }
    } catch { [void]$sync.Erros.Add("Coletor: $($_.Exception.Message)") }
    finally { if ($comp) { try { $comp.Close() } catch {} } }
}

function Iniciar-Coletores {
    # limpa sobras de uma execucao anterior que tenha sido fechada a forca
    Get-Process -Name 'PresentMon*' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $PresentMon } | Stop-Process -Force -ErrorAction SilentlyContinue
    Get-CimInstance Win32_Process -Filter "Name='nvidia-smi.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like '*utilization.gpu,temperature.gpu,clocks.gr*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) { Log 'Overlay sem permissao de administrador: o FPS nao vai funcionar.' }

    if (Test-Path $PresentMon) {
        try {
            foreach ($sessaoVelha in 'Teste', 'Teste2', 'Teste3', 'PresentMon') { & logman.exe stop $sessaoVelha -ets 2>&1 | Out-Null }
            $pm = Iniciar-Processo $PresentMon '--output_stdout --no_console_stats --session_name OdinFPS --stop_existing_session'
            $E.Fps = [OdinFpsLeitor]::new()
            $E.Fps.Iniciar($pm.StandardOutput)
        } catch { Log "Falha ao iniciar o PresentMon: $($_.Exception.Message)" }
    } else { Log "PresentMon nao encontrado em $PresentMon" }

    $smi = (Get-Command 'nvidia-smi.exe' -ErrorAction SilentlyContinue).Source
    if (-not $smi) { $smi = Join-Path $env:SystemRoot 'System32\nvidia-smi.exe' }
    if (Test-Path $smi) {
        try {
            $nv = Iniciar-Processo $smi '-i 0 --query-gpu=utilization.gpu,temperature.gpu,clocks.gr,power.draw,memory.used,memory.total --format=csv,noheader,nounits -lms 1000'
            Iniciar-Tarefa $codigoNvidia @($nv.StandardOutput, $sync)
        } catch { Log "Falha ao iniciar o nvidia-smi: $($_.Exception.Message)" }
    } else { Log 'nvidia-smi nao encontrado: dados da GPU ficam em --' }

    Iniciar-Tarefa $codigoColetor @($sync, $DllLhm, [string]$E.Cfg.PingHost)
}

# ---------- Calculos de FPS ----------
function Get-EstatFps([int]$idProc) {
    if (-not $E.Fps) { return $null }
    $ult = $null
    $r = $E.Fps.Estat($idProc, [ref]$ult)
    if ($null -eq $r) { return $null }
    return @{ Fps = $r[0]; Low = $r[1]; Ft = $r[2]; Ultimos = $ult }
}

# Registra no log como esta a leitura do FPS (ajuda a diagnosticar)
function Log-StatusFps {
    if (-not $E.Fps) { Log 'FPS: PresentMon nao foi iniciado.'; return }
    $vivo = $false
    try { $vivo = -not $E.Processos[0].HasExited } catch {}
    Log ("FPS: PresentMon rodando={0} | linhas={1} | coluna={2} | tempo={3} | erro={4}" -f $vivo, $E.Fps.Linhas, $E.Fps.Coluna, $E.Fps.ColunaTempo, $E.Fps.Erro)
    if (-not $E.Fps.Coluna) { Log "FPS: cabecalho recebido = $($E.Fps.Cabecalho)" }
}

# ---------- Partida (resumo) ----------
function Iniciar-Sessao([int]$idProc, [string]$nome) {
    $E.Sessao = @{ Id = $idProc; Nome = $nome; Inicio = Get-Date; GpuMax = $null; CpuMax = $null; PingSoma = 0.0; PingN = 0 }
    $E.PidJogo = $idProc
    if ($E.Fps) { $E.Fps.IniciarSessao($idProc) }
}

function Atualizar-Sessao {
    $s = $E.Sessao
    if ($null -eq $s) { return }
    $g = $sync.Gpu; $cp = $sync.Cpu; $pg = $sync.Ping
    if ($g -and $null -ne $g.Temp -and ($null -eq $s.GpuMax -or $g.Temp -gt $s.GpuMax)) { $s.GpuMax = $g.Temp }
    if ($cp -and $null -ne $cp.Temp -and ($null -eq $s.CpuMax -or $cp.Temp -gt $s.CpuMax)) { $s.CpuMax = $cp.Temp }
    if ($pg -and $null -ne $pg.Ms) { $s.PingSoma += $pg.Ms; $s.PingN++ }
    $vivo = $false
    try { $vivo = -not [Diagnostics.Process]::GetProcessById($s.Id).HasExited } catch { $vivo = $false }
    if (-not $vivo) { Finalizar-Sessao -MostrarJanela $true }
}

function Finalizar-Sessao([bool]$MostrarJanela) {
    $s = $E.Sessao; $E.Sessao = $null; $E.PidJogo = 0
    $fts = $null
    if ($E.Fps) { $fts = $E.Fps.FinalizarSessao() }
    if ($null -eq $s -or $null -eq $fts) { return }
    $duracao = (Get-Date) - $s.Inicio
    if ($duracao.TotalSeconds -lt 60 -or $fts.Length -lt 100) { return }   # ignora aberturas rapidas

    $soma = 0.0; foreach ($f in $fts) { $soma += $f }
    [Array]::Sort($fts)
    $p99 = $fts[[math]::Min($fts.Length - 1, [int][math]::Floor($fts.Length * 0.99))]
    $resumo = [ordered]@{
        Jogo = $s.Nome
        Data = $s.Inicio.ToString('yyyy-MM-dd HH:mm')
        DuracaoMin = [math]::Round($duracao.TotalMinutes)
        FpsMedio = [math]::Round(1000 / ($soma / $fts.Length))
        Low1 = [math]::Round(1000 / $p99)
        GpuMaxC = $(if ($null -ne $s.GpuMax) { [math]::Round($s.GpuMax) } else { $null })
        CpuMaxC = $(if ($null -ne $s.CpuMax) { [math]::Round($s.CpuMax) } else { $null })
        PingMedioMs = $(if ($s.PingN) { [math]::Round($s.PingSoma / $s.PingN) } else { $null })
    }
    try {
        $arq = Join-Path $Partidas ('{0:yyyy-MM-dd_HH-mm}_{1}.json' -f $s.Inicio, $s.Nome)
        $resumo | ConvertTo-Json | Set-Content -Path $arq -Encoding UTF8
    } catch { Log "Erro ao salvar partida: $($_.Exception.Message)" }
    if ($MostrarJanela) { Mostrar-Resumo $resumo }
}

function Mostrar-Resumo($r) {
    $meta = [double]$E.Cfg.MetaFps
    $w = [Windows.Window]::new()
    $w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.Background = [Windows.Media.Brushes]::Transparent
    $w.Topmost = $true; $w.ShowInTaskbar = $false; $w.SizeToContent = 'WidthAndHeight'; $w.ResizeMode = 'NoResize'
    $w.WindowStartupLocation = 'CenterScreen'; $w.FontFamily = [Windows.Media.FontFamily]::new('Segoe UI')

    $b = [Windows.Controls.Border]::new()
    $b.Background = P '#F21E2127'; $b.BorderBrush = P '#33FFFFFF'; $b.BorderThickness = [Windows.Thickness]::new(1)
    $b.CornerRadius = [Windows.CornerRadius]::new(12); $b.Padding = [Windows.Thickness]::new(20, 16, 20, 16)
    $sp = [Windows.Controls.StackPanel]::new()

    $titulo = [Windows.Controls.TextBlock]::new(); $titulo.Text = 'Resumo da partida'; $titulo.FontSize = 18
    $titulo.FontWeight = 'SemiBold'; $titulo.Foreground = $C.Branco
    $sub = [Windows.Controls.TextBlock]::new(); $sub.Text = "$($r.Jogo)  -  $($r.DuracaoMin) min"; $sub.FontSize = 12
    $sub.Foreground = P '#A0A6B0'; $sub.Margin = [Windows.Thickness]::new(0, 2, 0, 12)
    [void]$sp.Children.Add($titulo); [void]$sp.Children.Add($sub)

    $grade = [Windows.Controls.Primitives.UniformGrid]::new(); $grade.Columns = 3
    $itens = @(
        @('FPS medio', $r.FpsMedio, '', (Cor-Fps $r.FpsMedio $meta)),
        @('1% low', $r.Low1, '', (Cor-Fps $r.Low1 $meta)),
        @('GPU max.', $r.GpuMaxC, (' ' + $Grau), $C.Branco),
        @('CPU max.', $r.CpuMaxC, (' ' + $Grau), $C.Branco),
        @('Ping medio', $r.PingMedioMs, ' ms', $C.Branco),
        @('Duracao', $r.DuracaoMin, ' min', $C.Branco)
    )
    foreach ($it in $itens) {
        $cel = [Windows.Controls.Border]::new(); $cel.Background = P '#2A2E36'
        $cel.CornerRadius = [Windows.CornerRadius]::new(8); $cel.Padding = [Windows.Thickness]::new(14, 8, 14, 8)
        $cel.Margin = [Windows.Thickness]::new(4); $cel.MinWidth = 120
        $pilha = [Windows.Controls.StackPanel]::new()
        $rot = [Windows.Controls.TextBlock]::new(); $rot.Text = $it[0]; $rot.FontSize = 12; $rot.Foreground = P '#A0A6B0'
        $val = [Windows.Controls.TextBlock]::new(); $val.FontSize = 22; $val.Foreground = $it[3]
        $val.Text = if ($null -ne $it[1]) { "$($it[1])$($it[2])" } else { '--' }
        [void]$pilha.Children.Add($rot); [void]$pilha.Children.Add($val); $cel.Child = $pilha
        [void]$grade.Children.Add($cel)
    }
    [void]$sp.Children.Add($grade)
    $rodape = [Windows.Controls.TextBlock]::new(); $rodape.Text = 'Clique para fechar'; $rodape.FontSize = 11
    $rodape.Foreground = P '#707782'; $rodape.Margin = [Windows.Thickness]::new(4, 10, 0, 0)
    [void]$sp.Children.Add($rodape)
    $b.Child = $sp; $w.Content = $b

    $w.Add_MouseLeftButtonDown({ $this.Close() })
    $fechar = [Windows.Threading.DispatcherTimer]::new(); $fechar.Interval = [TimeSpan]::FromSeconds(30)
    $fechar.Add_Tick({ $this.Stop(); if ($w.IsLoaded) { $w.Close() } }.GetNewClosure())
    $fechar.Start()
    $w.Show()
}

# ---------- Atualizacao da tela ----------
function Cor-Fps($v, [double]$meta) {
    if ($null -eq $v) { return $C.Branco }
    if ($v -ge $meta) { return $C.Verde }
    if ($v -ge $meta * 0.8) { return $C.Amarelo }
    return $C.Vermelho
}
function Set-V($cel, $valor, [string]$fmt) {
    if ($null -eq $valor) { $cel.Valor.Text = '--' } else { $cel.Valor.Text = ([double]$valor).ToString($fmt, $Inv) }
}
function Set-R($run, $valor, [string]$fmt) {
    if ($null -eq $valor) { $run.Text = '--' } else { $run.Text = ([double]$valor).ToString($fmt, $Inv) }
}
function Pintar-Alerta($run, [bool]$alerta, [bool]$pisca, $normal) {
    if ($alerta) { $run.Foreground = if ($pisca) { $C.Vermelho } else { $C.VermelhoFraco } } else { $run.Foreground = $normal }
}

function Atalho-Apertado([string]$nome) {
    $vks = $E.Atalhos[$nome]
    if ($null -eq $vks -or $vks.Count -eq 0) { return $false }
    $todas = $true
    foreach ($vk in $vks) { if (-not [OdinWin]::Tecla($vk)) { $todas = $false; break } }
    if ($todas -and $vks -notcontains 0x11 -and [OdinWin]::Tecla(0x11)) { $todas = $false }   # Ctrl + Alt + M é do Teste de mapas
    $antes = $E.EstadoTecla[$nome]; $E.EstadoTecla[$nome] = $todas
    return ($todas -and -not $antes)
}

function Alternar-Mover {
    $E.Movendo = -not $E.Movendo
    if ($E.Movendo) {
        if (-not $win.IsVisible) { $win.Show() }
        [OdinWin]::ClicarAtravessa($E.Hwnd, $false)
        $borda.BorderBrush = $C.Mover; $dica.Visibility = 'Visible'
    } else {
        [OdinWin]::ClicarAtravessa($E.Hwnd, $true)
        $borda.BorderBrush = [Windows.Media.Brushes]::Transparent; $dica.Visibility = 'Collapsed'
        $E.Cfg.PosX = [math]::Round($win.Left); $E.Cfg.PosY = [math]::Round($win.Top)
        Salvar-Config
    }
}

function Verificar-Atalhos {
    if (Atalho-Apertado 'Mostrar') { $E.Mostrar = -not $E.Mostrar }
    if (Atalho-Apertado 'Compacto') { $E.Cfg.Compacto = -not $E.Cfg.Compacto; Aplicar-Config; Salvar-Config }
    if (Atalho-Apertado 'Mover') { Alternar-Mover }
}

function Atualizar {
    $E.Tick++
    if ($E.Sair.WaitOne(0)) { $win.Close(); return }
    if (($E.Tick % 4) -eq 0) { Recarregar-ConfigSeMudou }
    if ($E.Tick -eq 60 -or ($E.Tick % 480) -eq 0) { Log-StatusFps }
    if ($E.SinalMover.WaitOne(0)) { Alternar-Mover }
    if ($E.SinalTeste.WaitOne(0)) { $E.TesteAte = $sync.Relogio.Elapsed.TotalSeconds + 6 }
    $teste = ($null -ne $E.TesteAte) -and ($sync.Relogio.Elapsed.TotalSeconds -lt $E.TesteAte)

    # aviso único por sessão: em tela cheia exclusiva o overlay não aparece (o ROdin mostra o aviso)
    if (-not $E.AvisoTelaCheia -and ($E.Tick % 12) -eq 0 -and [OdinWin]::EstadoNotif() -eq 3) {
        $E.AvisoTelaCheia = $true
        try { Set-Content -Path (Join-Path $Dados 'overlay-aviso.txt') -Value 'O jogo está em Tela cheia exclusiva, e nesse modo o Windows esconde o overlay. Nas opções de vídeo do jogo, escolha "Janela sem bordas" (ou "Tela cheia em janela").' -Encoding UTF8 } catch {}
        Log 'Tela cheia exclusiva detectada: aviso enviado ao ROdin.'
    }
    $cfg = $E.Cfg; $meta = [double]$cfg.MetaFps
    if ($sync.Erros.Count -gt 0) { foreach ($msg in @($sync.Erros)) { Log $msg }; $sync.Erros.Clear() }

    $idFrente = [OdinWin]::PidPrimeiroPlano()
    $est = $null
    if ($idFrente -ne $PID) { $est = Get-EstatFps $idFrente }
    $emJogo = ($null -ne $est) -and [OdinWin]::PrimeiroPlanoEmTelaCheia()

    if ($emJogo -and $E.PidJogo -ne $idFrente -and -not $E.Ignorar.ContainsKey($idFrente)) {
        $nomeProc = ''
        try { $nomeProc = [Diagnostics.Process]::GetProcessById($idFrente).ProcessName } catch {}
        if (-not $nomeProc -or $NaoJogos -contains $nomeProc) { $E.Ignorar[$idFrente] = $true }
        else {
            if ($E.PidJogo -ne 0) { Finalizar-Sessao -MostrarJanela $false }
            Iniciar-Sessao $idFrente $nomeProc
        }
    }
    if ($E.PidJogo -ne 0 -and ($E.Tick % 4) -eq 0) { Atualizar-Sessao }

    $mostrar = $E.Movendo -or $teste -or ($E.Mostrar -and ((-not $cfg.SoEmJogos) -or $emJogo))
    if (-not $mostrar) { if ($win.IsVisible) { $win.Hide() }; return }
    if (-not $win.IsVisible) { $win.Show(); [OdinWin]::ClicarAtravessa($E.Hwnd, -not $E.Movendo) }
    if (($E.Tick % 8) -eq 0) { [OdinWin]::ManterNoTopo($E.Hwnd) }

    $pisca = ($E.Tick % 2) -eq 0

    # GPU
    $g = $sync.Gpu
    $gTemp = $null
    if ($g) {
        $gTemp = $g.Temp
        Set-V $U.GpuUso $g.Uso '0'; Set-V $U.GpuTemp $g.Temp '0'; Set-V $U.GpuClock $g.Clock '0'; Set-V $U.GpuW $g.Watts '0'
        if ($null -ne $g.VramUsada) { Set-V $U.Vram ($g.VramUsada / 1024) '0.0' } else { Set-V $U.Vram $null '' }
        if ($null -ne $g.VramTotal) { $U.Vram.Unidade.Text = $Fino + '/ ' + [math]::Round($g.VramTotal / 1024) + ' GB' }
    }
    Set-R $K.Gt $gTemp '0'
    $gpuQuente = $teste -or (($null -ne $gTemp) -and ($gTemp -ge [double]$cfg.AlertaGpuC))
    Pintar-Alerta $U.GpuTemp.Valor $gpuQuente $pisca $C.Branco
    Pintar-Alerta $K.Gt $gpuQuente $pisca $C.Branco

    # CPU
    $cp = $sync.Cpu
    $cTemp = $null
    if ($cp) {
        $cTemp = $cp.Temp
        Set-V $U.CpuUso $cp.Uso '0'; Set-V $U.CpuTemp $cp.Temp '0'
        if ($null -ne $cp.Clock) { Set-V $U.CpuClock ($cp.Clock / 1000) '0.0' } else { Set-V $U.CpuClock $null '' }
    }
    Set-R $K.Ct $cTemp '0'
    $cpuQuente = $teste -or (($null -ne $cTemp) -and ($cTemp -ge [double]$cfg.AlertaCpuC))
    Pintar-Alerta $U.CpuTemp.Valor $cpuQuente $pisca $C.Branco
    Pintar-Alerta $K.Ct $cpuQuente $pisca $C.Branco

    # RAM
    $rm = $sync.Ram
    if ($rm) { Set-V $U.RamUso $rm.Uso '0'; Set-V $U.RamGb $rm.UsadaGB '0.0'; Set-V $U.RamMhz $rm.Mhz '0' }

    # Ping
    $pg = $sync.Ping
    if ($pg) { Set-V $U.Ping $pg.Ms '0'; Set-V $U.Perda $pg.Perda '0'; Set-R $K.Ping $pg.Ms '0' }

    # FPS
    $fps = $null; $low = $null; $ft = $null
    if ($est) { $fps = $est.Fps; $low = $est.Low; $ft = $est.Ft }
    Set-V $U.Fps $fps '0'; Set-V $U.Low $low '0'; Set-V $U.Ft $ft '0.0'
    Set-R $K.Fps $fps '0'; Set-R $K.Low $low '0'

    $agoraS = $sync.Relogio.Elapsed.TotalSeconds
    if ($null -ne $fps -and $fps -lt $meta) { if ($null -eq $E.AbaixoDesde) { $E.AbaixoDesde = $agoraS } } else { $E.AbaixoDesde = $null }
    $fpsAlerta = $teste -or (($null -ne $E.AbaixoDesde) -and (($agoraS - $E.AbaixoDesde) -ge 3))
    $corFps = Cor-Fps $fps $meta
    Pintar-Alerta $U.Fps.Valor $fpsAlerta $pisca $corFps
    Pintar-Alerta $K.Fps $fpsAlerta $pisca $corFps
    $corLow = Cor-Fps $low $meta
    $U.Low.Valor.Foreground = $corLow; $K.Low.Foreground = $corLow

    # Grafico de frametime (linha tracejada = meta de FPS; picos acima dela = quedas)
    if ($cfg.Itens.Grafico -and -not $cfg.Compacto) {
        $pontos = [Windows.Media.PointCollection]::new()
        if ($est) {
            $ult = $est.Ultimos; $n = $ult.Length; $maxFt = 2000 / $meta
            $passo = if ($n -gt 1) { $GW / ($n - 1) } else { 0 }
            for ($i = 0; $i -lt $n; $i++) {
                $y = $GH - ([math]::Min($ult[$i], $maxFt) / $maxFt * $GH)
                $pontos.Add([Windows.Point]::new($i * $passo, $y))
            }
        }
        $poli.Points = $pontos
    }
}

# ---------- Inicio ----------
Aplicar-Config
$E.Hwnd = [Windows.Interop.WindowInteropHelper]::new($win).EnsureHandle()
[OdinWin]::ClicarAtravessa($E.Hwnd, $true)

$win.Add_MouseLeftButtonDown({ if ($E.Movendo) { try { $win.DragMove() } catch {} } })

$win.Add_Closed({
    try { if ($E.Sessao) { Finalizar-Sessao -MostrarJanela $false } } catch {}
    $sync.Ativo = $false
    foreach ($proc in $E.Processos) { try { if (-not $proc.HasExited) { $proc.Kill() } } catch {} }
    foreach ($t in $E.Tarefas) { try { [void]$t.H.AsyncWaitHandle.WaitOne(1500); $t.PS.Dispose(); $t.RS.Dispose() } catch {} }
    Salvar-Config
    [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
})

Iniciar-Coletores
Log 'Overlay iniciado'

$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(250)
$timer.Add_Tick({
    try { Atualizar }
    catch {
        $msg = "Erro: $($_.Exception.Message) (linha $($_.InvocationInfo.ScriptLineNumber))"
        if ($msg -ne $E.UltimoErro) { Log $msg; $E.UltimoErro = $msg }
    }
})
$timer.Start()

$timerTeclas = [Windows.Threading.DispatcherTimer]::new()
$timerTeclas.Interval = [TimeSpan]::FromMilliseconds(40)
$timerTeclas.Add_Tick({ try { Verificar-Atalhos } catch {} })
$timerTeclas.Start()

[Windows.Threading.Dispatcher]::Run()

$timer.Stop(); $timerTeclas.Stop()
$E.Sair.Dispose(); $E.SinalMover.Dispose(); $E.SinalTeste.Dispose()
$mutex.ReleaseMutex(); $mutex.Dispose()
Log 'Overlay encerrado'

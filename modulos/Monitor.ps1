# ROdin - Monitor: tela, brilho e taxa de atualização.
# Parte do Odin.ps1: ele carrega este arquivo neste ponto da abertura, e a ordem importa. As funções comuns ficam lá.

# ================================================================= MONITOR
$TelaCs = @'
using System;
using System.Runtime.InteropServices;
namespace OdinTela {
    public static class Modo {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public short dmSpecVersion; public short dmDriverVersion; public short dmSize; public short dmDriverExtra; public int dmFields;
            public int dmPositionX; public int dmPositionY; public int dmDisplayOrientation; public int dmDisplayFixedOutput;
            public short dmColor; public short dmDuplex; public short dmYResolution; public short dmTTOption; public short dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public short dmLogPixels; public int dmBitsPerPel; public int dmPelsWidth; public int dmPelsHeight; public int dmDisplayFlags; public int dmDisplayFrequency;
            public int dmICMMethod; public int dmICMIntent; public int dmMediaType; public int dmDitherType; public int dmReserved1; public int dmReserved2; public int dmPanningWidth; public int dmPanningHeight;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
        static DEVMODE Novo() { DEVMODE d = new DEVMODE(); d.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); return d; }
        // Modo atual da tela principal: largura, altura e Hz
        public static int[] Atual() { DEVMODE d = Novo(); if (!EnumDisplaySettings(null, -1, ref d)) return null; return new int[] { d.dmPelsWidth, d.dmPelsHeight, d.dmDisplayFrequency }; }
        // Maior taxa de atualização disponível numa resolução
        public static int MaxHz(int w, int h) { int m = 0; DEVMODE d = Novo(); for (int i = 0; EnumDisplaySettings(null, i, ref d); i++) { if (d.dmPelsWidth == w && d.dmPelsHeight == h && d.dmDisplayFrequency > m) m = d.dmDisplayFrequency; } return m; }
        // Resolução nativa (a maior disponível)
        public static int[] Nativa() { long best = 0; int bw = 0, bh = 0; DEVMODE d = Novo(); for (int i = 0; EnumDisplaySettings(null, i, ref d); i++) { long a = (long)d.dmPelsWidth * d.dmPelsHeight; if (a > best) { best = a; bw = d.dmPelsWidth; bh = d.dmPelsHeight; } } return new int[] { bw, bh }; }
    }
}
'@
$script:TelaOk = $false
try { Add-TypeCache 'Tela' $TelaCs; $script:TelaOk = $true } catch { Log "Leitura do monitor indisponível: $($_.Exception.Message)" }
$script:MonNome = 'Monitor'
try {
    $mid = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorID -EA Stop | Where-Object Active | Select-Object -First 1
    $nm = (@($mid.UserFriendlyName) | Where-Object { $_ -gt 0 } | ForEach-Object { [char]$_ }) -join ''
    if ($nm.Trim()) { $script:MonNome = $nm.Trim() }
} catch {}
# Resolução nativa de verdade: a que o próprio monitor informa (EDID). A maior da lista engana quando o DSR/VSR da placa está ligado.
function Get-ResNativa {
    if ($script:ResNativa) { return $script:ResNativa }
    try {
        $sm = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorListedSupportedSourceModes -EA Stop | Select-Object -First 1
        $md = @($sm.MonitorSourceModes)[[int]$sm.PreferredMonitorSourceModeIndex]
        if ($md -and $md.HorizontalActivePixels -gt 0) { $script:ResNativa = @([int]$md.HorizontalActivePixels, [int]$md.VerticalActivePixels); return $script:ResNativa }
    } catch {}
    try { return [OdinTela.Modo]::Nativa() } catch { return $null }
}
function Update-Monitor {
    $tMonNome.Text = $script:MonNome
    if (-not $script:TelaOk) { $tMonInfo.Text = 'Não foi possível ler o monitor.'; return }
    try {
        $a = [OdinTela.Modo]::Atual(); if (-not $a) { return }
        $mx = [OdinTela.Modo]::MaxHz($a[0], $a[1]); $nat = Get-ResNativa; if (-not $nat) { $nat = @(0, 0) }
        $script:Mon = @{ W = $a[0]; H = $a[1]; Hz = $a[2]; Max = $mx; NW = $nat[0]; NH = $nat[1] }
        $qt = [System.Windows.Forms.Screen]::AllScreens.Count
        $tMonInfo.Text = "$($a[0])×$($a[1])" + $(if ($nat[0] -and ($nat[0] -ne $a[0] -or $nat[1] -ne $a[1])) { "  ·  nativa: $($nat[0])×$($nat[1])" } else { '  ·  resolução nativa' }) + $(if ($qt -gt 1) { "  ·  $qt telas" } else { '' })
        if ($mx -gt $a[2] + 1) { $tMonHz.Text = "Rodando a $($a[2]) Hz, mas aceita $mx Hz"; $tMonHz.Foreground = Brush '#FCE100' }
        else { $tMonHz.Text = "$($a[2]) Hz, o máximo nesta resolução"; $tMonHz.Foreground = Brush '#6CCB5F' }
    } catch {}
}
function Show-GuiaMonitor {
    Update-Monitor; $m = $script:Mon
    $gw = New-Object Windows.Window; $gw.Title = 'ROdin: guia de configuração do monitor'; $gw.Width = 600; $gw.SizeToContent = 'Height'
    $gw.Owner = $win; $gw.WindowStartupLocation = 'CenterOwner'; $gw.ResizeMode = 'NoResize'; $gw.Background = Brush $script:TemaBg; $gw.Foreground = Brush '#FFFFFF'
    $gw.FontFamily = New-Object Windows.Media.FontFamily('Segoe UI Variable Text, Segoe UI')
    $gw.Add_SourceInitialized({ param($o) try { [OdinNative.Win]::DarkTitle((New-Object System.Windows.Interop.WindowInteropHelper($o)).Handle) } catch {} })
    $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = '24,18,24,18'
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $script:MonNome; $t1.FontSize = 22; $t1.FontWeight = 'SemiBold'; [void]$sp.Children.Add($t1)
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Style = $win.FindResource('Sub'); $t2.Margin = '0,2,0,12'
    $t2.Text = if ($m) { "Agora: $($m.W)×$($m.H) a $($m.Hz) Hz" } else { 'Siga os passos para deixar a imagem no melhor ajuste.' }; [void]$sp.Children.Add($t2)
    $hzOk = if ($m) { -not ($m.Max -gt $m.Hz + 1) } else { $null }
    $resOk = if ($m) { ($m.NW -eq $m.W -and $m.NH -eq $m.H) } else { $null }
    $nvidia = "$($Sync.Stats.GpuName)" -match 'NVIDIA'
    $passos = @(
        @{ T = 'Taxa de atualização (Hz)'; Ok = $hzOk
           D = $(if ($m -and -not $hzOk) { "O monitor está a $($m.Hz) Hz, mas aceita $($m.Max) Hz. Em Vídeo avançado, escolha $($m.Max) Hz em ""Escolher uma taxa de atualização"". Para jogos, isso é o ajuste que mais faz diferença." } else { 'Já está na maior taxa disponível. Se esperava mais Hz, confira o cabo (passo 5).' })
           B = 'Abrir Vídeo avançado'; U = 'ms-settings:display-advanced' }
        @{ T = 'Resolução nativa'; Ok = $resOk
           D = $(if ($m -and -not $resOk) { "A imagem fica mais nítida na resolução nativa, $($m.NW)×$($m.NH). Hoje está em $($m.W)×$($m.H)." } else { 'Está na resolução nativa, a mais nítida para este monitor.' })
           B = 'Abrir Vídeo'; U = 'ms-settings:display' }
        @{ T = 'HDR'; Ok = $null
           D = 'Se o monitor tiver HDR (HDR10, DisplayHDR 400 ou mais), ligue em Usar HDR e rode a calibração do app Calibração de HDR do Windows. Em monitores sem HDR de verdade, deixe desligado: as cores ficam lavadas.'
           B = 'Abrir HDR'; U = 'ms-settings:display-hdr' }
        @{ T = $(if ($nvidia) { 'G-Sync (sincronização adaptativa)' } else { 'FreeSync / VRR (sincronização adaptativa)' }); Ok = $null
           D = $(if ($nvidia) { 'Ative em Painel de Controle NVIDIA > Exibição > Configurar G-SYNC. Elimina o "rasgo" da imagem sem o atraso do V-Sync. Ative também o FreeSync/Adaptive-Sync no menu do próprio monitor.' } else { 'Ative o FreeSync no menu do monitor e no software da placa de vídeo. Ative também Taxa de atualização variável em Gráficos no Windows.' })
           B = $(if ($nvidia) { 'Abrir Painel NVIDIA' } else { 'Abrir Gráficos' }); U = $(if ($nvidia) { 'nvidia' } else { 'ms-settings:display-advancedgraphics' }) }
        @{ T = 'Cabo e porta'; Ok = $null
           D = 'Acima de 60 Hz em 1440p ou 4K, use DisplayPort ou HDMI 2.0/2.1 e ligue o cabo na placa de vídeo, não na placa-mãe. Cabo HDMI antigo costuma limitar a 60 Hz.'; B = $null; U = $null }
        @{ T = 'Escala e nitidez do texto'; Ok = $null
           D = 'Em Vídeo > Escala, use o valor recomendado pelo Windows. Se o texto parecer borrado, rode o ajuste de ClearType.'
           B = 'Ajustar ClearType'; U = 'cttune.exe' }
    )
    $n = 0
    foreach ($p in $passos) {
        $n++
        $cd = New-Object Windows.Controls.Border; $cd.Style = $win.FindResource('Card'); $cd.Margin = '0,0,0,8'
        $cs = New-Object Windows.Controls.StackPanel
        $hd = New-Object Windows.Controls.TextBlock; $hd.FontSize = 15; $hd.FontWeight = 'SemiBold'
        $st = if ($p.Ok -eq $true) { '  ✓' } elseif ($p.Ok -eq $false) { '  ⚠' } else { '' }
        $hd.Text = "$n. $($p.T)$st"
        if ($p.Ok -eq $true) { $hd.Foreground = Brush '#6CCB5F' } elseif ($p.Ok -eq $false) { $hd.Foreground = Brush '#FCE100' }
        [void]$cs.Children.Add($hd)
        $ds = New-Object Windows.Controls.TextBlock; $ds.Text = $p.D; $ds.Style = $win.FindResource('Sub'); $ds.Margin = '0,4,0,0'; [void]$cs.Children.Add($ds)
        if ($p.B) {
            $bt = New-Object Windows.Controls.Button; $bt.Content = $p.B; $bt.Style = $win.FindResource('Ghost'); $bt.HorizontalAlignment = 'Left'; $bt.Margin = '0,8,0,0'; $bt.Tag = $p.U
            $bt.Add_Click({ param($o)
                $u = "$($o.Tag)"
                try {
                    if ($u -eq 'nvidia') { Start-Process 'shell:AppsFolder\NVIDIACorp.NVIDIAControlPanel_56jybvy8sckqj!NVIDIACorp.NVIDIAControlPanel' } else { Start-Process $u }
                } catch { Log "Não foi possível abrir: $u" }
            })
            [void]$cs.Children.Add($bt)
        }
        $cd.Child = $cs; [void]$sp.Children.Add($cd)
    }
    $fe = New-Object Windows.Controls.Button; $fe.Content = 'Fechar'; $fe.HorizontalAlignment = 'Right'; $fe.Margin = '0,6,0,0'; $fe.Add_Click({ param($o) [Windows.Window]::GetWindow($o).Close() }); [void]$sp.Children.Add($fe)
    $sv = New-Object Windows.Controls.ScrollViewer; $sv.VerticalScrollBarVisibility = 'Auto'; $sv.MaxHeight = 760; $sv.Content = $sp
    $gw.Content = $sv
    [void]$gw.ShowDialog()
}
$btnMonGuia.Add_Click({ Show-GuiaMonitor })

# fim: Monitor

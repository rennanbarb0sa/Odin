# =================================================================
#  GRAVAR TELA DO ODIN
#  Abas: Vídeo (tutoriais com voz, som do PC e webcam), GIF e Figurinha (WhatsApp).
#  Usa os motores do Conversor (FFmpeg e ImageMagick), então depende de modulos\Conversor.ps1.
# =================================================================

try {
    Add-TypeCache 'GrNative' @'
using System; using System.Runtime.InteropServices;
namespace GrNative { public static class W {
[DllImport("user32.dll")] public static extern bool SetWindowDisplayAffinity(IntPtr h, uint a);
[DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
[DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
[DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vk);
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
[DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int t);
// janela que o Windows deixou escondida (app da Loja suspenso): tem título, mas não aparece na tela
public static bool Escondida(IntPtr h) { int v; return DwmGetWindowAttribute(h, 14, out v, 4) == 0 && v != 0; }
[StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
[DllImport("dwmapi.dll", EntryPoint = "DwmGetWindowAttribute")] static extern int DwmRect(IntPtr h, int a, out RECT v, int t);
[DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
[DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
[DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
public static bool Existe(IntPtr h) { return IsWindow(h) && !Escondida(h); }
public static bool Restaurar(IntPtr h) { if (!IsIconic(h)) return false; ShowWindow(h, 9); return true; }
// onde a janela está na tela, sem a sombra: esquerda, topo, direita, base
public static int[] Lugar(IntPtr h) { RECT r; return DwmRect(h, 9, out r, 16) == 0 ? new int[] { r.L, r.T, r.R, r.B } : null; }
} }
'@
} catch {}

$script:GrCfgFile = Join-Path $(if ($script:OdinCfgDir) { $script:OdinCfgDir } else { Join-Path $env:APPDATA 'Odin' }) 'gravar.json'
$script:GrRec = $null          # gravação em andamento
$script:GrDisp = @{ Mic = @(); Cam = @(); Sis = @() }
$script:GrEnc = 'libx264'
$script:GrFila = $false       # o FFmpeg instalado aceita -thread_queue_size na entrada? (os novos recusam e fecham na hora)
$script:GrGifSrc = $null
$script:GrFigSrc = $null
$script:GrUltimo = @{}

# ---------------------------------------------------------------- Tarefas em segundo plano
$script:GrJobDisp = [scriptblock]::Create($script:CvRunner + @'
$ff = $Arg.Ff; $mic = New-Object System.Collections.ArrayList; $cam = New-Object System.Collections.ArrayList
$linhas = @(& $ff -hide_banner -list_devices true -f dshow -i dummy 2>&1 | ForEach-Object { "$_" })
$sec = ''
foreach ($l in $linhas) {
    if ($l -match 'DirectShow video devices') { $sec = 'video'; continue }
    if ($l -match 'DirectShow audio devices') { $sec = 'audio'; continue }
    if ($l -match 'Alternative name') { continue }
    if ($l -match '"([^"]+)"\s*\((audio|video)\)') { if ($matches[2] -eq 'audio') { [void]$mic.Add($matches[1]) } else { [void]$cam.Add($matches[1]) }; continue }
    if ($l -match '\]\s+"([^"]+)"\s*$' -and $sec) { if ($sec -eq 'audio') { [void]$mic.Add($matches[1]) } else { [void]$cam.Add($matches[1]) } }
}
$enc = 'libx264'
foreach ($e in @('h264_nvenc', 'h264_amf', 'h264_qsv')) {
    $r = Invoke-Cv $ff @('-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i', 'color=c=black:s=640x360:r=30', '-frames:v', '5', '-c:v', $e, '-f', 'null', '-') $null $null
    if ($r.Code -eq 0) { $enc = $e; break }
}
$fila = (Invoke-Cv $ff @('-hide_banner', '-loglevel', 'error', '-thread_queue_size', '64', '-f', 'lavfi', '-i', 'color=c=black:s=64x64:r=5', '-frames:v', '1', '-f', 'null', '-') $null $null).Code -eq 0
Send 'GrDisp' @{ Fila = $fila; Mic = @($mic | Select-Object -Unique); Cam = @($cam | Select-Object -Unique); Enc = $enc }
'@)

$script:GrJobJuntar = [scriptblock]::Create($script:CvRunner + @'
$segs = @($Arg.Segs | Where-Object { (Test-Path -LiteralPath $_) -and (Get-Item -LiteralPath $_).Length -gt 1000 })
if (-not $segs.Count) { Send 'GrSalvo' @{ Ok = $false; Msg = 'A gravação não gerou vídeo. Veja o aviso na barra de Atividade.'; Destino = $Arg.Destino }; return }
$lista = Join-Path $Arg.Tmp 'lista.txt'
Set-Content -LiteralPath $lista -Value (@($segs | ForEach-Object { "file '" + ($_ -replace "'", "'\''") + "'" }) -join "`n") -Encoding ASCII
$out = Get-Unico $Arg.Dir $Arg.Base $Arg.Ext
$argv = @('-hide_banner', '-y', '-f', 'concat', '-safe', '0', '-i', $lista)
if ($Arg.Ext -eq 'webm') { $argv += @('-c:v', 'libvpx-vp9', '-b:v', '0', '-crf', '33', '-deadline', 'realtime', '-cpu-used', '8', '-row-mt', '1', '-c:a', 'libopus', '-b:a', '128k') }
else { $argv += @('-c', 'copy'); if ($Arg.Ext -eq 'mp4') { $argv += @('-movflags', '+faststart') } }
$r = Invoke-Cv $Arg.Ff ($argv + @($out)) $null $null
if ((Test-Path -LiteralPath $out) -and (Get-Item -LiteralPath $out).Length -gt 1000) {
    if (-not $Arg.Manter) { foreach ($s in $segs) { Remove-Item -LiteralPath $s -Force -EA SilentlyContinue } }
    Send 'GrSalvo' @{ Ok = $true; Out = $out; Destino = $Arg.Destino; Tam = (Get-Item -LiteralPath $out).Length }
} else { Send 'GrSalvo' @{ Ok = $false; Msg = ('Não consegui juntar a gravação: ' + (Get-Erro $r)); Destino = $Arg.Destino } }
'@)

$script:GrJobInfo = [scriptblock]::Create($script:CvRunner + @'
$d = 0.0; $w = 0; $h = 0
try {
    $o = & $Arg.Probe -v error -select_streams v:0 -show_entries 'stream=width,height:format=duration' -of 'default=nw=1' $Arg.Arq 2>$null
    foreach ($l in $o) {
        if ($l -match '^width=(\d+)') { $w = [int]$matches[1] }
        if ($l -match '^height=(\d+)') { $h = [int]$matches[1] }
        if ($l -match '^duration=([\d\.]+)') { $d = [double]::Parse($matches[1], [Globalization.CultureInfo]::InvariantCulture) }
    }
} catch {}
Send $Arg.Volta @{ Arq = $Arg.Arq; Dur = $d; W = $w; H = $h }
'@)

$script:GrJobFfmpeg = [scriptblock]::Create($script:CvRunner + @'
# Roda uma ou mais tentativas (por qualidade) até o arquivo caber no limite
$ok = $false; $tam = 0; $r = $null
foreach ($t in $Arg.Tentativas) {
    if (Test-Path -LiteralPath $Arg.Out) { Remove-Item -LiteralPath $Arg.Out -Force -EA SilentlyContinue }
    $r = Invoke-Cv $Arg.Exe @($t) $null 'GrCancel'
    if ((Test-Path -LiteralPath $Arg.Out) -and (Get-Item -LiteralPath $Arg.Out).Length -gt 0) {
        $tam = (Get-Item -LiteralPath $Arg.Out).Length; $ok = $true
        if (-not $Arg.Limite -or $tam -le $Arg.Limite) { break }
    }
}
foreach ($x in @($Arg.Apagar)) { if ($x) { Remove-Item -LiteralPath $x -Force -EA SilentlyContinue } }
Send $Arg.Volta @{ Ok = $ok; Out = $Arg.Out; Tam = $tam; Limite = $Arg.Limite; Msg = $(if ($ok) { '' } else { Get-Erro $r }) }
'@)

$script:GrJobCelular = {
    $adb = $Arg.Adb; $nome = [IO.Path]::GetFileName($Arg.Arq); $dst = "/sdcard/Pictures/Odin/$nome"
    & $adb shell mkdir -p /sdcard/Pictures/Odin 2>&1 | Out-Null
    $o = & $adb push $Arg.Arq $dst 2>&1 | Out-String
    & $adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file://$dst" 2>&1 | Out-Null
    Log $(if ($o -match 'pushed|transferred') { "Enviado para o celular: Pictures/Odin/$nome" } else { "Não consegui enviar para o celular: $o" })
}

# ---------------------------------------------------------------- Tela
$script:GrXaml = @'
<ScrollViewer xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" VerticalScrollBarVisibility="Auto">
  <StackPanel Margin="28,24,16,12">
    <DockPanel Margin="0,0,12,14">
      <Border DockPanel.Dock="Right" VerticalAlignment="Bottom" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="12" Padding="4">
        <StackPanel x:Name="spGrAbas" Orientation="Horizontal"/>
      </Border>
      <StackPanel>
        <TextBlock Text="Gravar tela" Style="{DynamicResource H1}"/>
        <TextBlock x:Name="tGrSub" Text="Escolha, aperte o botão vermelho e pronto. Também faz GIF e figurinha para o WhatsApp." Style="{DynamicResource Sub}"/>
      </StackPanel>
    </DockPanel>
    <Border x:Name="bdGrMotor" Visibility="Collapsed" Background="#2E2A1A" BorderBrush="#5A4A1F" BorderThickness="1" CornerRadius="14" Padding="16,12" Margin="0,0,12,12">
      <DockPanel>
        <Button x:Name="btnGrInstalar" DockPanel.Dock="Right" Content="Instalar" Margin="0"/>
        <TextBlock x:Name="tGrMotor" TextWrapping="Wrap" VerticalAlignment="Center" Margin="0,0,12,0"/>
      </DockPanel>
    </Border>

    <!-- ========================= VÍDEO ========================= -->
    <StackPanel x:Name="gdGrVideo">
      <Border Style="{DynamicResource Card}" Padding="18">
        <StackPanel>
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition Width="190"/></Grid.ColumnDefinitions>
            <!-- Área -->
            <Border x:Name="bdGrArea" Grid.Column="0" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="12,14,12,12" Margin="0,0,10,0">
              <StackPanel>
                <TextBlock Text="Área" FontSize="15" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                <Border Width="58" Height="58" CornerRadius="16" Background="#2660A9C0" Margin="0,10,0,12" HorizontalAlignment="Center"><TextBlock Text="&#xE7F4;" FontFamily="{DynamicResource Icons}" FontSize="26" Foreground="#7FC4DB" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <ComboBox x:Name="cbGrModo"><ComboBoxItem Content="Tela inteira"/><ComboBoxItem Content="Uma janela"/><ComboBoxItem Content="Área que eu desenhar"/></ComboBox>
                <DockPanel Margin="0,6,0,0">
                  <Button x:Name="btnGrAtualizarJanelas" DockPanel.Dock="Right" Content="&#xE72C;" Style="{DynamicResource IconBtn}" ToolTip="Atualizar a lista de janelas" Margin="4,0,0,0" Visibility="Collapsed"/>
                  <ComboBox x:Name="cbGrAlvo" FontSize="12"/>
                </DockPanel>
                <TextBlock x:Name="tGrAlvo" Text="passe o mouse: prévia" FontSize="11" Foreground="#9A9AA5" TextAlignment="Center" TextWrapping="Wrap" Margin="0,6,0,0"/>
                <Popup x:Name="ppGrPrev" PlacementTarget="{Binding ElementName=bdGrArea}" Placement="Bottom" AllowsTransparency="True" StaysOpen="True" IsHitTestVisible="False">
                  <Border CornerRadius="10" Background="#2C2C2C" BorderBrush="#3A3A42" BorderThickness="1" Padding="6" Margin="0,6,0,0">
                    <Image x:Name="imgGrPrev" MaxHeight="190" MaxWidth="340"/>
                  </Border>
                </Popup>
              </StackPanel>
            </Border>
            <!-- Som -->
            <Border Grid.Column="1" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="12,14,12,12" Margin="0,0,10,0">
              <StackPanel>
                <TextBlock Text="Som" FontSize="15" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                <Border Width="58" Height="58" CornerRadius="16" Background="#26A08CE6" Margin="0,10,0,10" HorizontalAlignment="Center"><TextBlock Text="&#xE720;" FontFamily="{DynamicResource Icons}" FontSize="26" Foreground="#B3A6F0" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <DockPanel><CheckBox x:Name="chkGrMic" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/><TextBlock Text="Microfone" FontSize="13" Foreground="#C5C5C5" VerticalAlignment="Center"/></DockPanel>
                <ProgressBar x:Name="pbGrMicNivel" Height="4" Maximum="100" Margin="0,4,0,8"/>
                <DockPanel><CheckBox x:Name="chkGrSis" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/><TextBlock Text="Som do PC" FontSize="13" Foreground="#C5C5C5" VerticalAlignment="Center"/></DockPanel>
                <ProgressBar x:Name="pbGrSisNivel" Height="4" Maximum="100" Margin="0,4,0,0"/>
              </StackPanel>
            </Border>
            <!-- Webcam -->
            <Border Grid.Column="2" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="12,14,12,12" Margin="0,0,10,0">
              <StackPanel>
                <TextBlock Text="Webcam" FontSize="15" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                <Border Width="58" Height="58" CornerRadius="16" Background="#269BD9AE" Margin="0,10,0,10" HorizontalAlignment="Center"><TextBlock Text="&#xE960;" FontFamily="{DynamicResource Icons}" FontSize="26" Foreground="#9BD9AE" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <CheckBox x:Name="chkGrCam" Style="{DynamicResource Switch}" HorizontalAlignment="Center" Margin="0,0,0,8"/>
                <ComboBox x:Name="cbGrCamPos"><ComboBoxItem Content="Canto inf. direito"/><ComboBoxItem Content="Canto inf. esquerdo"/><ComboBoxItem Content="Canto sup. direito"/><ComboBoxItem Content="Canto sup. esquerdo"/></ComboBox>
              </StackPanel>
            </Border>
            <!-- Qualidade -->
            <Border Grid.Column="3" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="12,14,12,12" Margin="0,0,10,0">
              <StackPanel>
                <TextBlock Text="Qualidade" FontSize="15" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                <Border Width="58" Height="58" CornerRadius="16" Background="#26E7B46E" Margin="0,10,0,12" HorizontalAlignment="Center"><TextBlock Text="HD" FontSize="20" FontWeight="Bold" Foreground="#E7B46E" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <ComboBox x:Name="cbGrQual"><ComboBoxItem Content="720p"/><ComboBoxItem Content="1080p"/><ComboBoxItem Content="Original"/></ComboBox>
                <TextBlock x:Name="tGrEncCurto" FontSize="11" Foreground="#9A9AA5" TextAlignment="Center" TextWrapping="Wrap" Margin="0,6,0,0"/>
              </StackPanel>
            </Border>
            <!-- FPS -->
            <Border Grid.Column="4" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="12,14,12,12" Margin="0,0,10,0">
              <StackPanel>
                <TextBlock Text="FPS" FontSize="15" FontWeight="SemiBold" HorizontalAlignment="Center"/>
                <Border Width="58" Height="58" CornerRadius="16" Background="#265FB3CF" Margin="0,10,0,12" HorizontalAlignment="Center"><TextBlock Text="&#xE9D9;" FontFamily="{DynamicResource Icons}" FontSize="26" Foreground="#5FB3CF" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
                <ComboBox x:Name="cbGrFps"><ComboBoxItem Content="24 FPS"/><ComboBoxItem Content="30 FPS"/><ComboBoxItem Content="60 FPS"/></ComboBox>
                <TextBlock Text="30 para tutorial · 60 para jogo" FontSize="11" Foreground="#9A9AA5" TextAlignment="Center" TextWrapping="Wrap" Margin="0,6,0,0"/>
              </StackPanel>
            </Border>
            <!-- Gravar -->
            <StackPanel Grid.Column="5" VerticalAlignment="Center" HorizontalAlignment="Center">
              <Button x:Name="btnGrGravar" Width="128" Height="128" HorizontalAlignment="Center" Cursor="Hand" ToolTip="Começar a gravar (Ctrl+Shift+R)">
                <Button.Template>
                  <ControlTemplate TargetType="Button">
                    <Grid>
                      <Ellipse Fill="#24EA6363" Margin="-8"/>
                      <Ellipse Stroke="#59EA6363" StrokeThickness="1" Margin="-8"/>
                      <Ellipse x:Name="elRec">
                        <Ellipse.Fill><RadialGradientBrush GradientOrigin="0.35,0.3" Center="0.4,0.35" RadiusX="0.75" RadiusY="0.75"><GradientStop Color="#EA6363" Offset="0"/><GradientStop Color="#B92E2E" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
                      </Ellipse>
                      <Ellipse x:Name="elGrIni" Width="38" Height="38" Fill="White"/>
                      <Rectangle x:Name="rcGrParar" Width="36" Height="36" RadiusX="6" RadiusY="6" Fill="White" Visibility="Collapsed"/>
                    </Grid>
                    <ControlTemplate.Triggers>
                      <Trigger Property="Tag" Value="gravando"><Setter TargetName="elGrIni" Property="Visibility" Value="Collapsed"/><Setter TargetName="rcGrParar" Property="Visibility" Value="Visible"/></Trigger>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="elRec" Property="Opacity" Value="0.88"/></Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </Button.Template>
              </Button>
              <TextBlock x:Name="tGrGravando" FontWeight="SemiBold" TextAlignment="Center" Margin="0,16,0,-10" Visibility="Collapsed"/>
              <TextBlock FontSize="11" Foreground="#9A9AA5" TextAlignment="Center" Margin="0,16,0,0"><Run Text="Ctrl+Shift+R"/><Run Text=" grava e para"/><LineBreak/><Run Text="Ctrl+Shift+P"/><Run Text=" pausa"/></TextBlock>
            </StackPanel>
          </Grid>
          <Border BorderBrush="#2E2E34" BorderThickness="0,1,0,0" Margin="0,16,0,0" Padding="0,12,0,0">
            <DockPanel>
              <TextBlock x:Name="tGrResumo" DockPanel.Dock="Right" FontSize="12" Foreground="#9A9AA5" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
              <WrapPanel>
                <Button x:Name="btnGrPasta" Style="{DynamicResource Ghost}" Margin="0,0,8,0"><TextBlock><Run Text="&#xE8B7;" FontFamily="{DynamicResource Icons}"/><Run Text="  Pasta"/></TextBlock></Button>
                <Button x:Name="btnGrOpcoes" Style="{DynamicResource Ghost}" Margin="0,0,8,0"><TextBlock><Run Text="&#xE713;" FontFamily="{DynamicResource Icons}"/><Run Text="  Opções"/></TextBlock></Button>
                <Button x:Name="btnGrAtalhos" Style="{DynamicResource Ghost}" Margin="0,0,8,0"><TextBlock><Run Text="&#xE765;" FontFamily="{DynamicResource Icons}"/><Run Text="  Atalhos"/></TextBlock></Button>
                <Button x:Name="btnGrLista" Style="{DynamicResource Ghost}" Margin="0,0,8,0"><TextBlock><Run Text="&#xE8FD;" FontFamily="{DynamicResource Icons}"/><Run x:Name="rGrLista" Text="  Lista de vídeos"/></TextBlock></Button>
                <Button x:Name="btnGrRapido" Style="{DynamicResource Ghost}" Margin="0,0,8,0" ToolTip="Abre a versão mini, que fica por cima das janelas (Ctrl+Shift+G)"><TextBlock><Run Text="&#xE8A7;" FontFamily="{DynamicResource Icons}"/><Run Text="  Gravador rápido"/></TextBlock></Button>
              </WrapPanel>
            </DockPanel>
          </Border>
        </StackPanel>
      </Border>
      <!-- Opções -->
      <Border x:Name="bdGrOpcoes" Style="{DynamicResource Card}" Visibility="Collapsed">
        <StackPanel>
          <TextBlock Text="Opções da gravação" Style="{DynamicResource H2}"/>
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="24"/><ColumnDefinition/></Grid.ColumnDefinitions>
            <StackPanel>
              <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpGrFmt" DockPanel.Dock="Right"/><StackPanel><TextBlock Text="Formato" FontWeight="SemiBold"/><TextBlock Text="MKV não estraga se a luz cair. WebM fica menor (demora mais para salvar)." Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap"/></StackPanel></DockPanel>
              <DockPanel Margin="0,0,0,10"><Button x:Name="btnGrMudarPasta" DockPanel.Dock="Right" Content="Procurar" Style="{DynamicResource Ghost}" Margin="8,0,0,0"/><StackPanel><TextBlock Text="Salvar em" FontWeight="SemiBold"/><TextBlock x:Name="tGrPasta" Style="{DynamicResource Sub}" FontSize="12" TextTrimming="CharacterEllipsis"/></StackPanel></DockPanel>
              <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpGrConta" DockPanel.Dock="Right"/><TextBlock Text="Contagem antes de começar" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel>
              <DockPanel Margin="0,0,0,10"><CheckBox x:Name="chkGrMouse" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/><StackPanel><TextBlock Text="Mostrar o mouse" FontWeight="SemiBold"/><TextBlock Text="O cursor aparece no vídeo." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel></DockPanel>
              <DockPanel><CheckBox x:Name="chkGrCliques" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/><StackPanel><TextBlock Text="Destacar cliques" FontWeight="SemiBold"/><TextBlock Text="Um círculo aparece onde você clica (bom para tutorial)." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel></DockPanel>
            </StackPanel>
            <StackPanel Grid.Column="2">
              <TextBlock Text="Microfone" FontWeight="SemiBold" Margin="0,0,0,4"/>
              <ComboBox x:Name="cbGrMic" Margin="0,0,0,10"/>
              <TextBlock Text="Webcam" FontWeight="SemiBold" Margin="0,0,0,4"/>
              <ComboBox x:Name="cbGrCam" Margin="0,0,0,10"/>
              <TextBlock Text="Som do PC" FontWeight="SemiBold"/>
              <TextBlock x:Name="tGrSis" Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,0,0,10"/>
              <TextBlock x:Name="tGrEnc" Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap"/>
            </StackPanel>
          </Grid>
        </StackPanel>
      </Border>
      <!-- Lista de vídeos -->
      <Border x:Name="bdGrLista" Style="{DynamicResource Card}" Visibility="Collapsed">
        <StackPanel>
          <TextBlock Text="Lista de vídeos" Style="{DynamicResource H2}"/>
          <StackPanel x:Name="spGrRecentes"/>
        </StackPanel>
      </Border>
      <!-- painéis antigos que o código ainda usa (ficam escondidos) -->
      <WrapPanel x:Name="wpGrModo" Visibility="Collapsed"/>
      <WrapPanel x:Name="wpGrQual" Visibility="Collapsed"/>
      <WrapPanel x:Name="wpGrFps" Visibility="Collapsed"/>
    </StackPanel>

    <!-- ========================= GIF ========================= -->
    <Grid x:Name="gdGrGif" Visibility="Collapsed">
      <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*" MinWidth="280"/></Grid.ColumnDefinitions>
      <StackPanel Margin="0,0,14,0">
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="De onde vem o GIF" Style="{DynamicResource H2}"/>
            <WrapPanel x:Name="wpGifFonte"/>
            <TextBlock x:Name="tGifFonte" Style="{DynamicResource Sub}" FontSize="12" Margin="0,6,0,0"/>
          </StackPanel>
        </Border>
        <Border x:Name="bdGifCorte" Style="{DynamicResource Card}" Visibility="Collapsed">
          <StackPanel>
            <TextBlock Text="Recortar" Style="{DynamicResource H2}"/>
            <Border Background="#14FFFFFF" CornerRadius="10" Height="240" ClipToBounds="True">
              <MediaElement x:Name="meGif" LoadedBehavior="Manual" UnloadedBehavior="Manual" IsMuted="True" Stretch="Uniform"/>
            </Border>
            <Grid Margin="0,12,0,0">
              <Grid.ColumnDefinitions><ColumnDefinition Width="60"/><ColumnDefinition/></Grid.ColumnDefinitions>
              <TextBlock Text="Início" VerticalAlignment="Center" Style="{DynamicResource Sub}"/>
              <Slider x:Name="slGifIni" Grid.Column="1" Minimum="0" Maximum="10" SmallChange="0.1"/>
            </Grid>
            <Grid Margin="0,6,0,0">
              <Grid.ColumnDefinitions><ColumnDefinition Width="60"/><ColumnDefinition/></Grid.ColumnDefinitions>
              <TextBlock Text="Fim" VerticalAlignment="Center" Style="{DynamicResource Sub}"/>
              <Slider x:Name="slGifFim" Grid.Column="1" Minimum="0" Maximum="10" SmallChange="0.1"/>
            </Grid>
            <TextBlock x:Name="tGifTrecho" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,6,0,0"/>
          </StackPanel>
        </Border>
        <Border x:Name="bdGifImgs" Style="{DynamicResource Card}" Visibility="Collapsed">
          <StackPanel>
            <TextBlock Text="Imagens, na ordem" Style="{DynamicResource H2}"/>
            <ListBox x:Name="lbGifImgs" Height="150" Background="#1E1E22" BorderThickness="0" Foreground="White"/>
          </StackPanel>
        </Border>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Ajustes" Style="{DynamicResource H2}"/>
            <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpGifLarg" DockPanel.Dock="Right"/><StackPanel><TextBlock Text="Largura" FontWeight="SemiBold"/><TextBlock Text="Menor = arquivo mais leve." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel></DockPanel>
            <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpGifFps" DockPanel.Dock="Right"/><StackPanel><TextBlock Text="Quadros por segundo" FontWeight="SemiBold"/><TextBlock Text="10 a 15 é o normal para GIF." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel></DockPanel>
            <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpGifLoop" DockPanel.Dock="Right"/><TextBlock Text="Repetir" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel>
            <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpGifVel" DockPanel.Dock="Right"/><TextBlock Text="Velocidade" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel>
            <DockPanel><TextBox x:Name="tbGifTexto" DockPanel.Dock="Right" Width="230"/><StackPanel><TextBlock Text="Texto no GIF" FontWeight="SemiBold"/><TextBlock Text="Legenda embaixo, estilo meme. Deixe vazio para não usar." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel></DockPanel>
          </StackPanel>
        </Border>
      </StackPanel>
      <StackPanel Grid.Column="1">
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Salvar como" FontWeight="SemiBold" Margin="0,0,0,8"/>
            <WrapPanel x:Name="wpGifFmt"/>
            <TextBlock Text="GIF funciona em qualquer lugar. WebP e MP4 ficam bem menores com a mesma qualidade." Style="{DynamicResource Sub}" FontSize="12" Margin="0,4,0,12"/>
            <Button x:Name="btnGifCriar" Content="Criar GIF" Padding="22,10" HorizontalAlignment="Stretch" Margin="0,0,0,8"/>
            <Button x:Name="btnGifCopiar" Content="Copiar para colar no chat" Style="{DynamicResource Ghost}" HorizontalAlignment="Stretch" IsEnabled="False"/>
            <TextBlock x:Name="tGifStatus" Style="{DynamicResource Sub}" FontSize="12" Margin="0,8,0,0"/>
          </StackPanel>
        </Border>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="GIFs recentes" Style="{DynamicResource H2}"/>
            <StackPanel x:Name="spGifRecentes"/>
          </StackPanel>
        </Border>
      </StackPanel>
    </Grid>

    <!-- ========================= FIGURINHA ========================= -->
    <Grid x:Name="gdGrFig" Visibility="Collapsed">
      <Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*" MinWidth="280"/></Grid.ColumnDefinitions>
      <StackPanel Margin="0,0,14,0">
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="De onde vem a figurinha" Style="{DynamicResource H2}"/>
            <WrapPanel x:Name="wpFigFonte"/>
            <WrapPanel Margin="0,4,0,0">
              <Button x:Name="btnFigArquivo" Content="Escolher arquivo" Style="{DynamicResource Ghost}"/>
              <Button x:Name="btnFigColar" Content="Colar imagem (Ctrl+V)" Style="{DynamicResource Ghost}"/>
            </WrapPanel>
            <TextBlock x:Name="tFigFonte" Style="{DynamicResource Sub}" FontSize="12" Margin="0,4,0,0"/>
          </StackPanel>
        </Border>
        <Border Style="{DynamicResource Card}">
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
            <StackPanel Margin="0,0,18,0">
              <Border Width="220" Height="220" CornerRadius="12" ClipToBounds="True">
                <Border.Background>
                  <DrawingBrush TileMode="Tile" Viewport="0,0,22,22" ViewportUnits="Absolute">
                    <DrawingBrush.Drawing>
                      <DrawingGroup>
                        <GeometryDrawing Brush="#2C2C32"><GeometryDrawing.Geometry><RectangleGeometry Rect="0,0,2,2"/></GeometryDrawing.Geometry></GeometryDrawing>
                        <GeometryDrawing Brush="#3A3A42"><GeometryDrawing.Geometry><GeometryGroup><RectangleGeometry Rect="0,0,1,1"/><RectangleGeometry Rect="1,1,1,1"/></GeometryGroup></GeometryDrawing.Geometry></GeometryDrawing>
                      </DrawingGroup>
                    </DrawingBrush.Drawing>
                  </DrawingBrush>
                </Border.Background>
                <Grid>
                  <Image x:Name="imgFig" Stretch="Uniform"/>
                  <TextBlock x:Name="tFigVazio" Text="Escolha uma imagem ou vídeo" Foreground="#B9B9C2" HorizontalAlignment="Center" VerticalAlignment="Center" TextWrapping="Wrap" TextAlignment="Center" Margin="16"/>
                </Grid>
              </Border>
              <TextBlock x:Name="tFigInfo" Style="{DynamicResource Sub}" FontSize="12" HorizontalAlignment="Center" Margin="0,8,0,0" Text="512 × 512 · fundo transparente"/>
            </StackPanel>
            <StackPanel Grid.Column="1">
              <DockPanel Margin="0,0,0,10"><CheckBox x:Name="chkFigBorda" DockPanel.Dock="Right" Style="{DynamicResource Switch}" VerticalAlignment="Center"/><StackPanel><TextBlock Text="Borda branca" FontWeight="SemiBold"/><TextBlock Text="O contorno clássico de figurinha." Style="{DynamicResource Sub}" FontSize="12"/></StackPanel></DockPanel>
              <DockPanel Margin="0,0,0,10"><WrapPanel x:Name="wpFigForma" DockPanel.Dock="Right"/><TextBlock Text="Formato" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel>
              <DockPanel Margin="0,0,0,10"><TextBox x:Name="tbFigTexto" DockPanel.Dock="Right" Width="170"/><TextBlock Text="Texto" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel>
              <TextBlock Text="Imagem com fundo transparente (PNG) fica com o contorno no formato do desenho. Tirar o fundo de fotos automaticamente chega numa próxima versão." Style="{DynamicResource Sub}" FontSize="12"/>
            </StackPanel>
          </Grid>
        </Border>
        <Border x:Name="bdFigCorte" Style="{DynamicResource Card}" Visibility="Collapsed">
          <StackPanel>
            <TextBlock Text="Figurinha animada" Style="{DynamicResource H2}"/>
            <TextBlock Text="Trecho de até 6 segundos. O WhatsApp aceita figurinhas animadas de até 500 KB; o ROdin ajusta a qualidade sozinho." Style="{DynamicResource Sub}" FontSize="12" Margin="0,0,0,8"/>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition Width="60"/><ColumnDefinition/></Grid.ColumnDefinitions>
              <TextBlock Text="Início" VerticalAlignment="Center" Style="{DynamicResource Sub}"/>
              <Slider x:Name="slFigIni" Grid.Column="1" Minimum="0" Maximum="10" SmallChange="0.1"/>
            </Grid>
            <TextBlock x:Name="tFigTrecho" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,6,0,0"/>
          </StackPanel>
        </Border>
      </StackPanel>
      <StackPanel Grid.Column="1">
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Pronta para o WhatsApp" FontWeight="SemiBold" Margin="0,0,0,8"/>
            <TextBlock x:Name="tFigCheck" Style="{DynamicResource Sub}" FontSize="13" Margin="0,0,0,12" Text="512 × 512 em WebP, com fundo transparente."/>
            <Button x:Name="btnFigCriar" Content="Criar figurinha" Padding="22,10" HorizontalAlignment="Stretch" Margin="0,0,0,8"/>
            <Button x:Name="btnFigCelular" Content="Enviar para o celular" Style="{DynamicResource Ghost}" HorizontalAlignment="Stretch" IsEnabled="False"/>
            <Button x:Name="btnFigCopiar" Content="Copiar para colar no WhatsApp Web" Style="{DynamicResource Ghost}" HorizontalAlignment="Stretch" IsEnabled="False"/>
            <TextBlock Text="No celular, abra a figurinha no WhatsApp e toque em “Adicionar às figurinhas”." Style="{DynamicResource Sub}" FontSize="12" Margin="0,8,0,0"/>
            <TextBlock x:Name="tFigStatus" Style="{DynamicResource Sub}" FontSize="12" Margin="0,8,0,0"/>
          </StackPanel>
        </Border>
        <Border Style="{DynamicResource Card}">
          <StackPanel>
            <TextBlock Text="Minhas figurinhas" Style="{DynamicResource H2}"/>
            <WrapPanel x:Name="wpFigRecentes"/>
          </StackPanel>
        </Border>
      </StackPanel>
    </Grid>
  </StackPanel>
</ScrollViewer>
'@

# ---------------------------------------------------------------- Configuração
function Load-GrCfg {
    $c = @{ Pasta = Join-Path ([Environment]::GetFolderPath('MyVideos')) 'Odin'; Modo = 'tela'; Mic = ''; MicOn = $true; SisOn = $false; Cam = ''; CamOn = $false; Mouse = $true
            Conta = '3 s'; Qual = '1080p'; Fps = '30'; Fmt = 'MP4'; CamPos = 'Canto inf. direito'; Cliques = $false; GifLarg = '480'; GifFps = '15'; GifLoop = 'Sem parar'; GifVel = '1×'; GifFmt = 'GIF'; FigForma = 'Recorte'; FigBorda = $true }
    try { if (Test-Path $script:GrCfgFile) { $j = Get-Content $script:GrCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($p in $j.PSObject.Properties) { $c[$p.Name] = $p.Value } } } catch {}
    $script:GrCfg = $c
}
function Save-GrCfg { try { New-Item -ItemType Directory -Force -Path (Split-Path $script:GrCfgFile) | Out-Null; [pscustomobject]$script:GrCfg | ConvertTo-Json | Set-Content $script:GrCfgFile -Encoding UTF8 } catch {} }
function Get-GrDir([string]$sub) { $d = $script:GrCfg.Pasta; if ($sub) { $d = Join-Path $d $sub }; New-Item -ItemType Directory -Force -Path $d -EA SilentlyContinue | Out-Null; $d }
function Get-GrTmp { $d = Join-Path $env:TEMP 'odin-gravar'; New-Item -ItemType Directory -Force -Path $d -EA SilentlyContinue | Out-Null; $d }

# ---------------------------------------------------------------- Peças de interface
function Set-GrSeg($panel, [string[]]$opcoes, [string]$atual, [string]$chave) {
    $panel.Children.Clear(); $panel.Tag = $atual
    foreach ($o in $opcoes) {
        $b = New-Object Windows.Controls.Button; $b.Content = $o; $b.Tag = @{ P = $panel; V = $o; O = $opcoes; K = $chave }; $b.Margin = '4,0,0,0'; $b.MinHeight = 32; $b.Padding = '12,4'
        if ($o -eq $atual) { $b.Style = $script:GrWin.FindResource('Ghost'); $b.FontWeight = 'SemiBold'; $b.BorderBrush = Brush $AccentHex }
        else { $b.Style = $script:GrWin.FindResource('IconBtn'); $b.FontFamily = $script:GrWin.FontFamily; $b.FontSize = 13; $b.Foreground = Brush '#B9B9C2' }
        $b.Add_Click({ param($s) $t = $s.Tag; Set-GrSeg $t.P $t.O $t.V $t.K; if ($t.K) { $script:GrCfg[$t.K] = $t.V; Save-GrCfg }; if ($t.K -eq 'Modo') { Update-GrAlvo }; if ($t.K -in @('Fmt', 'Qual', 'Fps')) { Update-GrResumo } })
        [void]$panel.Children.Add($b)
    }
}
function New-GrCartao([string]$g, [string]$tit, [string]$sub, [bool]$on, $tag, [scriptblock]$acao) {
    $b = New-Object Windows.Controls.Border; $b.Width = 190; $b.Padding = '14,12'; $b.Margin = '0,0,10,10'; $b.CornerRadius = 14; $b.Cursor = 'Hand'; $b.Tag = $tag
    $b.Background = if ($on) { Brush $AccentSel } else { Brush '#1E1E22' }
    $b.BorderBrush = if ($on) { Brush $AccentHex } else { Brush '#2E2E34' }; $b.BorderThickness = if ($on) { 2 } else { 1 }
    $sp = New-Object Windows.Controls.StackPanel
    $ic = New-Object Windows.Controls.TextBlock; $ic.Text = [string][char][Convert]::ToInt32($g, 16); $ic.FontFamily = $script:GrWin.FindResource('Icons'); $ic.FontSize = 20
    $ic.Foreground = if ($on) { Brush $AccentHex } else { Brush '#B9B9C2' }
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $tit; $t1.FontWeight = 'SemiBold'; $t1.Margin = '0,8,0,2'
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.FontSize = 12; $t2.Foreground = Brush '#B9B9C2'; $t2.TextWrapping = 'Wrap'
    [void]$sp.Children.Add($ic); [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Child = $sp
    $b.Add_MouseLeftButtonUp($acao); $b
}
function Set-GrAba([string]$a) {
    $script:GrAba = $a
    $gdGrVideo.Visibility = if ($a -eq 'video') { 'Visible' } else { 'Collapsed' }
    $gdGrGif.Visibility = if ($a -eq 'gif') { 'Visible' } else { 'Collapsed' }
    $gdGrFig.Visibility = if ($a -eq 'fig') { 'Visible' } else { 'Collapsed' }
    $spGrAbas.Children.Clear()
    foreach ($x in @(@('video', 'E714', 'Vídeo'), @('gif', 'E8B9', 'GIF'), @('fig', 'E76E', 'Figurinha'))) {
        $b = New-Object Windows.Controls.Button; $b.Tag = $x[0]; $b.Margin = '0'; $b.MinHeight = 38; $b.Padding = '16,6'
        $tb = New-Object Windows.Controls.TextBlock; $r1 = New-Object Windows.Documents.Run([string][char][Convert]::ToInt32($x[1], 16)); $r1.FontFamily = $script:GrWin.FindResource('Icons')
        [void]$tb.Inlines.Add($r1); [void]$tb.Inlines.Add((New-Object Windows.Documents.Run('  ' + $x[2]))); $b.Content = $tb
        if ($x[0] -eq $a) { $b.Style = $script:GrWin.FindResource('Ghost'); $b.FontWeight = 'SemiBold'; $b.Background = Brush $AccentSel; $b.BorderBrush = Brush $AccentHex; $r1.Foreground = Brush $AccentHex }
        else { $b.Style = $script:GrWin.FindResource('IconBtn'); $b.FontFamily = $script:GrWin.FontFamily; $b.FontSize = 14; $b.Foreground = Brush '#B9B9C2' }
        $b.Add_Click({ param($s) Set-GrAba $s.Tag }); [void]$spGrAbas.Children.Add($b)
    }
    if ($a -ne 'gif') { try { $meGif.Pause() } catch {} }
    Check-GrMotor
}
function Check-GrMotor {
    if (-not $script:JanelaPronta) { return }   # montando a janela: a conferência vem depois
    if (-not $script:CvT.ffmpeg -or -not $script:CvT.magick) { try { Check-CvMotores } catch {} }
    $falta = @(); if (-not $script:CvT.ffmpeg) { $falta += 'FFmpeg' }; if ($script:GrAba -eq 'fig' -and -not $script:CvT.magick) { $falta += 'ImageMagick' }
    $bdGrMotor.Visibility = if ($falta.Count) { 'Visible' } else { 'Collapsed' }
    $tGrMotor.Text = "Para gravar e criar GIFs e figurinhas, o ROdin usa programas gratuitos que ainda não estão instalados: $($falta -join ' e '). São os mesmos do Conversor."
    if (-not $falta.Count -and $script:CvT.ffmpeg -and -not $script:GrDispOk -and $script:GrPage -and $script:GrPage.Visibility -eq 'Visible') { $script:GrDispOk = $true; Start-Task 'Procurar microfones e webcams' $script:GrJobDisp @{ Ff = $script:CvT.ffmpeg } }
}
function Show-GrLista($panel, [string]$dir, [string[]]$exts, [int]$max) {
    $panel.Children.Clear()
    $arqs = @(Get-ChildItem -LiteralPath $dir -File -EA SilentlyContinue | Where-Object { $exts -contains $_.Extension.ToLower() } | Sort-Object LastWriteTime -Descending | Select-Object -First $max)
    if (-not $arqs.Count) { $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Nada ainda.'; $t.Foreground = Brush '#9A9AA5'; [void]$panel.Children.Add($t); return }
    foreach ($f in $arqs) {
        $dp = New-Object Windows.Controls.DockPanel; $dp.Margin = '0,6,0,6'
        $bt = New-Object Windows.Controls.Button; $bt.Style = $script:GrWin.FindResource('IconBtn'); $bt.Content = [string][char]0xE838; $bt.Tag = $f.FullName; $bt.ToolTip = 'Mostrar na pasta'
        $bt.Add_Click({ param($s) Show-CvArquivo $s.Tag }); [Windows.Controls.DockPanel]::SetDock($bt, 'Right'); [void]$dp.Children.Add($bt)
        $bd = New-Object Windows.Controls.Border; $bd.Width = 56; $bd.Height = 38; $bd.CornerRadius = 8; $bd.Background = Brush '#34343B'; $bd.Margin = '0,0,12,0'
        $tx = New-Object Windows.Controls.TextBlock; $tx.Text = $f.Extension.TrimStart('.').ToUpper(); $tx.FontSize = 10; $tx.FontWeight = 'Bold'; $tx.Foreground = Brush '#B9B9C2'; $tx.HorizontalAlignment = 'Center'; $tx.VerticalAlignment = 'Center'; $bd.Child = $tx
        [void]$dp.Children.Add($bd)
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $n = New-Object Windows.Controls.TextBlock; $n.Text = $f.Name; $n.FontWeight = 'SemiBold'; $n.TextTrimming = 'CharacterEllipsis'
        $d = New-Object Windows.Controls.TextBlock; $d.FontSize = 12; $d.Foreground = Brush '#9A9AA5'; $d.Text = ('{0:dd/MM HH:mm} · {1}' -f $f.LastWriteTime, (Fmt $f.Length))
        [void]$sp.Children.Add($n); [void]$sp.Children.Add($d); [void]$dp.Children.Add($sp)
        if ($f.Extension -in @('.mp4', '.mkv', '.webm')) {
            foreach ($ac in @(@('E8C8', 'Copiar (para colar no WhatsApp, e-mail...)', 'cop'), @('E72D', 'Diminuir para enviar (abre no Converter)', 'zap'))) {
                $b2 = New-Object Windows.Controls.Button; $b2.Style = $script:GrWin.FindResource('IconBtn'); $b2.Content = [string][char][Convert]::ToInt32($ac[0], 16); $b2.ToolTip = $ac[1]; $b2.Tag = @{ F = $f.FullName; A = $ac[2] }
                $b2.Add_Click({ param($s) $t = $s.Tag
                    if ($t.A -eq 'cop') { try { $c = New-Object Collections.Specialized.StringCollection; [void]$c.Add($t.F); [Windows.Clipboard]::SetFileDropList($c); Log 'Vídeo copiado. É só colar onde quiser enviar.' } catch {} }
                    else { try { Go-Page 'pConversor|conv'; $antes = $script:CvFila.Count; Add-CvArquivos @($t.F); for ($i = $antes; $i -lt $script:CvFila.Count; $i++) { $script:CvFila[$i].Combo.SelectedItem = 'MP4-MENOR' } } catch { Log "Não consegui abrir no Converter: $($_.Exception.Message)" } } })
                [Windows.Controls.DockPanel]::SetDock($b2, 'Right'); [void]$dp.Children.Add($b2) } }
        $dp.Cursor = 'Hand'; $dp.Tag = $f.FullName; $dp.Add_MouseLeftButtonUp({ param($o) try { Start-Process $o.Tag } catch {} })
        [void]$panel.Children.Add($dp)
    }
}
function Update-GrPrev {
    try {
        $m = $null; if ($script:GrCfg.Modo -eq 'tela' -and $script:GrMons) { $m = $script:GrMons[[math]::Max(0, $cbGrAlvo.SelectedIndex)] }
        $b = if ($m -and -not $m.Todas) { New-Object Drawing.Rectangle([int]$m.X, [int]$m.Y, [int]$m.W, [int]$m.H) } else { [Windows.Forms.SystemInformation]::VirtualScreen }
        if ($script:GrCfg.Modo -ne 'tela') { $imgGrPrev.Source = $null; return }
        $bmp = New-Object Drawing.Bitmap($b.Width, $b.Height); $g = [Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size); $g.Dispose()
        $sm = New-Object Drawing.Bitmap($bmp, 340, [int](340 * $b.Height / [math]::Max(1, $b.Width))); $bmp.Dispose()
        $ms = New-Object IO.MemoryStream; $sm.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $sm.Dispose(); $ms.Position = 0
        $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.StreamSource = $ms; $bi.EndInit(); $imgGrPrev.Source = $bi
    } catch {}
}
function Update-GrRecentes {
    Show-GrLista $spGrRecentes (Get-GrDir '') @('.mp4', '.mkv', '.webm') 12
    try { $nv = @(Get-ChildItem -LiteralPath (Get-GrDir '') -File -EA SilentlyContinue | Where-Object { $_.Extension -in @('.mp4', '.mkv', '.webm') }).Count; $rGrLista.Text = "  Lista de vídeos ($nv)"; Update-GrResumo } catch {}
    Show-GrLista $spGifRecentes (Get-GrDir 'GIFs') @('.gif', '.webp', '.mp4') 4
    $wpFigRecentes.Children.Clear()
    foreach ($f in @(Get-ChildItem -LiteralPath (Get-GrDir 'Figurinhas') -Filter *.webp -File -EA SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 10)) {
        $bd = New-Object Windows.Controls.Border; $bd.Width = 64; $bd.Height = 64; $bd.CornerRadius = 10; $bd.Background = Brush '#1E1E22'; $bd.Margin = '0,0,8,8'; $bd.Cursor = 'Hand'; $bd.Tag = $f.FullName; $bd.ToolTip = $f.Name
        try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = [Uri]$f.FullName; $bi.DecodePixelWidth = 128; $bi.EndInit(); $im = New-Object Windows.Controls.Image; $im.Source = $bi; $bd.Child = $im } catch {}
        $bd.Add_MouseLeftButtonUp({ param($o) Show-CvArquivo $o.Tag }); [void]$wpFigRecentes.Children.Add($bd)
    }
}

# ---------------------------------------------------------------- O que gravar
function Get-GrMonitores {
    $l = New-Object System.Collections.ArrayList; $i = 1
    foreach ($s in [System.Windows.Forms.Screen]::AllScreens) {
        [void]$l.Add(@{ Nome = ("Tela {0}{1} · {2}×{3}" -f $i, $(if ($s.Primary) { ' (principal)' } else { '' }), $s.Bounds.Width, $s.Bounds.Height); X = $s.Bounds.X; Y = $s.Bounds.Y; W = $s.Bounds.Width; H = $s.Bounds.Height }); $i++
    }
    if ($l.Count -gt 1) { [void]$l.Insert(0, @{ Nome = 'Todas as telas'; Todas = $true }) }
    $l
}
function Update-GrAlvo {
    $m = $script:GrCfg.Modo
    $wpGrModo.Children.Clear()
    foreach ($x in @(@('tela', 'E7F4', 'Tela inteira', 'Uma tela ou todas'), @('janela', 'E737', 'Janela', 'Só um programa'), @('area', 'E7A8', 'Área', 'Arraste um retângulo'))) {
        [void]$wpGrModo.Children.Add((New-GrCartao $x[1] $x[2] $x[3] ($m -eq $x[0]) $x[0] { param($o) $script:GrCfg.Modo = $o.Tag; Save-GrCfg; Update-GrAlvo }))
    }
    $script:GrModoSync = $true; $cbGrModo.SelectedIndex = switch ($m) { 'janela' { 1 } 'area' { 2 } default { 0 } }; $script:GrModoSync = $false
    $cbGrAlvo.Items.Clear(); $btnGrAtualizarJanelas.Visibility = 'Collapsed'; $cbGrAlvo.Visibility = 'Visible'
    if ($m -eq 'tela') {
        $script:GrMons = @(Get-GrMonitores); foreach ($x in $script:GrMons) { [void]$cbGrAlvo.Items.Add($x.Nome) }; $cbGrAlvo.SelectedIndex = 0
        $tGrAlvo.Text = 'passe o mouse aqui para ver a prévia'
        if ($script:GrMons.Count -le 1) { $cbGrAlvo.Visibility = 'Collapsed' }
    } elseif ($m -eq 'janela') {
        $btnGrAtualizarJanelas.Visibility = 'Visible'
        $script:GrJanelas = @{}
        foreach ($p in @(Get-Process | Where-Object { $_.MainWindowTitle -and $_.Id -ne $PID -and [GrNative.W]::Existe($_.MainWindowHandle) })) { if (-not $script:GrJanelas.ContainsKey($p.MainWindowTitle)) { $script:GrJanelas[$p.MainWindowTitle] = $p.MainWindowHandle } }
        foreach ($t in @($script:GrJanelas.Keys | Sort-Object)) { [void]$cbGrAlvo.Items.Add($t) }; if ($cbGrAlvo.Items.Count) { $cbGrAlvo.SelectedIndex = 0 }
        $tGrAlvo.Text = 'deixe a janela na frente e no mesmo lugar enquanto grava'
    } else {
        $cbGrAlvo.Visibility = 'Collapsed'
        $tGrAlvo.Text = 'ao gravar, você arrasta para marcar a área (Esc cancela)'
    }
}

# ---------------------------------------------------------------- Seleção de área
function Select-GrArea {
    $vl = [Windows.SystemParameters]::VirtualScreenLeft; $vt = [Windows.SystemParameters]::VirtualScreenTop
    $w = New-Object Windows.Window
    $w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x66, 0, 0, 0))
    $w.Topmost = $true; $w.ShowInTaskbar = $false; $w.Left = $vl; $w.Top = $vt; $w.Width = [Windows.SystemParameters]::VirtualScreenWidth; $w.Height = [Windows.SystemParameters]::VirtualScreenHeight; $w.Cursor = 'Cross'
    $cv = New-Object Windows.Controls.Canvas; $w.Content = $cv
    $dica = New-Object Windows.Controls.TextBlock; $dica.Text = 'Arraste para marcar a área. Esc cancela.'; $dica.Foreground = [Windows.Media.Brushes]::White; $dica.FontSize = 18; $dica.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0xAA, 0, 0, 0)); $dica.Padding = '14,8'
    [Windows.Controls.Canvas]::SetLeft($dica, ([Windows.SystemParameters]::PrimaryScreenWidth / 2 - 200 - $vl)); [Windows.Controls.Canvas]::SetTop($dica, (40 - $vt)); [void]$cv.Children.Add($dica)
    $rc = New-Object Windows.Shapes.Rectangle; $rc.Stroke = Brush '#F5B83D'; $rc.StrokeThickness = 2; $rc.Fill = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x22, 255, 255, 255)); [void]$cv.Children.Add($rc)
    $st = @{ P0 = $null; R = $null }
    $w.Add_MouseLeftButtonDown({ param($s, $e) $st.P0 = $e.GetPosition($cv); $s.CaptureMouse() | Out-Null })
    $w.Add_MouseMove({ param($s, $e) if (-not $st.P0) { return }; $p = $e.GetPosition($cv)
        $x = [math]::Min($p.X, $st.P0.X); $y = [math]::Min($p.Y, $st.P0.Y); $rc.Width = [math]::Abs($p.X - $st.P0.X); $rc.Height = [math]::Abs($p.Y - $st.P0.Y)
        [Windows.Controls.Canvas]::SetLeft($rc, $x); [Windows.Controls.Canvas]::SetTop($rc, $y) })
    $w.Add_MouseLeftButtonUp({ param($s, $e) if (-not $st.P0) { return }; $p = $e.GetPosition($cv)
        $st.R = @{ X = [math]::Min($p.X, $st.P0.X); Y = [math]::Min($p.Y, $st.P0.Y); W = [math]::Abs($p.X - $st.P0.X); H = [math]::Abs($p.Y - $st.P0.Y) }
        $s.ReleaseMouseCapture(); $s.Close() })
    $w.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $st.R = $null; $s.Close() } })
    [void]$w.ShowDialog()
    if (-not $st.R -or $st.R.W -lt 40 -or $st.R.H -lt 40) { return $null }
    $k = 1.0; try { $k = [Windows.PresentationSource]::FromVisual($script:GrWin).CompositionTarget.TransformToDevice.M11 } catch {}
    @{ X = [int](($st.R.X + $vl) * $k); Y = [int](($st.R.Y + $vt) * $k); W = [int]($st.R.W * $k / 2) * 2; H = [int]($st.R.H * $k / 2) * 2 }
}

# ---------------------------------------------------------------- Gravação (vídeo e trechos para GIF/figurinha)
function Get-GrEncArgs([string]$crf) {
    switch ($script:GrEnc) {
        'h264_nvenc' { return @('-c:v', 'h264_nvenc', '-preset', 'p4', '-rc', 'vbr', '-cq', $crf, '-pix_fmt', 'yuv420p') }
        'h264_amf' { return @('-c:v', 'h264_amf', '-quality', 'balanced', '-rc', 'cqp', '-qp_i', $crf, '-qp_p', ([int]$crf + 2), '-pix_fmt', 'yuv420p') }
        'h264_qsv' { return @('-c:v', 'h264_qsv', '-global_quality', $crf, '-pix_fmt', 'nv12') }
        default { return @('-c:v', 'libx264', '-preset', 'veryfast', '-crf', $crf, '-pix_fmt', 'yuv420p') }
    }
}
function Get-GrCamPos { switch ([string]$script:GrCfg.CamPos) { 'Canto inf. esquerdo' { '24:H-h-24' } 'Canto sup. direito' { 'W-w-24:24' } 'Canto sup. esquerdo' { '24:24' } default { 'W-w-24:H-h-24' } } }
function Build-GrArgs([string]$out, [bool]$soVideo) {
    $c = $script:GrRec.Cap
    $fps = if ($soVideo) { '30' } else { [string]$script:GrCfg.Fps }
    $fila = @(if ($script:GrFila) { '-thread_queue_size'; '1024' })
    $a = New-Object System.Collections.ArrayList
    [void]$a.AddRange(@(@('-hide_banner', '-loglevel', 'error', '-y') + $fila + @('-f', 'gdigrab', '-framerate', $fps, '-draw_mouse', $(if ($script:GrCfg.Mouse) { '1' } else { '0' }))))
    if ($c.Tipo -eq 'regiao') { [void]$a.AddRange(@('-offset_x', "$($c.X)", '-offset_y', "$($c.Y)", '-video_size', "$($c.W)x$($c.H)", '-i', 'desktop')) }
    else { [void]$a.AddRange(@('-i', 'desktop')) }
    $n = 1; $mic = $null; $sis = $null; $cam = $null
    if (-not $soVideo) {
        if ($script:GrRec.Mic) { [void]$a.AddRange(@($fila + @('-f', 'dshow', '-audio_buffer_size', '50', '-i', "audio=$($script:GrRec.Mic)"))); $mic = $n; $n++ }
        if ($script:GrRec.Sis) { [void]$a.AddRange(@($fila + @('-f', 'dshow', '-audio_buffer_size', '50', '-i', "audio=$($script:GrRec.Sis)"))); $sis = $n; $n++ }
        if ($script:GrRec.Cam) { [void]$a.AddRange(@($fila + @('-f', 'dshow', '-rtbufsize', '200M', '-i', "video=$($script:GrRec.Cam)"))); $cam = $n; $n++ }
    }
    $alt = switch ($script:GrCfg.Qual) { '720p' { 720 } '1080p' { 1080 } default { 0 } }
    $esc = if ($soVideo -or -not $alt) { 'scale=trunc(iw/2)*2:trunc(ih/2)*2' } else { "scale=-2:'trunc(min($alt,ih)/2)*2'" }
    $f = "[0:v]$esc[base]"
    if ($null -ne $cam) {
        $f += ";[$($cam):v]scale=240:240:force_original_aspect_ratio=increase,crop=240:240,format=yuva420p,geq=lum='p(X,Y)':cb='p(X,Y)':cr='p(X,Y)':a='if(lte(hypot(X-120,Y-120),117),255,0)'[cam];[base][cam]overlay=$(Get-GrCamPos)[v]"
    } else { $f += ';[base]null[v]' }
    if ($null -ne $mic -and $null -ne $sis) { $f += ";[$($mic):a][$($sis):a]amix=inputs=2:duration=longest:normalize=0[a]" }
    [void]$a.AddRange(@('-filter_complex', $f, '-map', '[v]'))
    if ($null -ne $mic -and $null -ne $sis) { [void]$a.AddRange(@('-map', '[a]')) } elseif ($null -ne $mic) { [void]$a.AddRange(@('-map', "$($mic):a")) } elseif ($null -ne $sis) { [void]$a.AddRange(@('-map', "$($sis):a")) }
    [void]$a.AddRange((Get-GrEncArgs $(if ($soVideo) { '18' } else { '23' })))
    if ($null -ne $mic -or $null -ne $sis) { [void]$a.AddRange(@('-c:a', 'aac', '-b:a', '160k')) }
    [void]$a.AddRange(@('-flush_packets', '1', '-cluster_time_limit', '1000', $out))   # escreve no disco a cada segundo: se cair no meio, o que já gravou fica
    , @($a)
}
function Start-GrProc([string[]]$argv) {
    $psi = New-Object Diagnostics.ProcessStartInfo; $psi.FileName = $script:CvT.ffmpeg
    $psi.Arguments = (@($argv | ForEach-Object { $s = [string]$_; if ($s -match '[\s"]' -or $s -eq '') { '"' + ($s -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"' } else { $s } }) -join ' ')
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardInput = $true; $psi.RedirectStandardError = $true
    $psi.StandardErrorEncoding = New-Object Text.UTF8Encoding($false)
    $p = [Diagnostics.Process]::Start($psi)
    @{ P = $p; Err = $p.StandardError.ReadToEndAsync() }
}
function Start-GrSegmento {
    $r = $script:GrRec; $r.N++
    $seg = Join-Path $r.Tmp ("parte{0:D3}.mkv" -f $r.N); [void]$r.Segs.Add($seg)
    $r.Proc = $null; try { $r.Proc = Start-GrProc (Build-GrArgs $seg $r.SoVideo) } catch { $r.Falha = $_.Exception.GetBaseException().Message }
    $r.Inicio = Get-Date; $r.Pausado = $false
}
# Grava o pedaço da tela onde a janela está. Pelo nome da janela, o FFmpeg só recebe preto dos programas que desenham pela placa de vídeo (Configurações, navegadores, Terminal...)
function Get-GrCapJanela($h) {
    if (-not $h -or -not [GrNative.W]::Existe($h)) { return $null }
    if ([GrNative.W]::Restaurar($h)) { Start-Sleep -Milliseconds 400 }   # estava minimizada: espera abrir
    $l = [GrNative.W]::Lugar($h); if (-not $l) { return $null }
    $v = [Windows.Forms.SystemInformation]::VirtualScreen
    $x = [math]::Max($l[0], $v.Left); $y = [math]::Max($l[1], $v.Top); $w = [math]::Min($l[2], $v.Right) - $x; $a = [math]::Min($l[3], $v.Bottom) - $y
    if ($w -lt 16 -or $a -lt 16) { return $null }
    @{ Tipo = 'regiao'; X = $x; Y = $y; W = [int][math]::Floor($w / 2) * 2; H = [int][math]::Floor($a / 2) * 2; Janela = $h }
}
function Start-GrGravacao([string]$destino) {
    if ($script:GrRec) { return }
    if (-not (Need-CvMotor @('ffmpeg'))) { return }
    $soVideo = $destino -ne 'video'
    $modo = if ($soVideo) { 'area' } else { $script:GrCfg.Modo }
    $cap = $null
    if ($modo -eq 'area') { $cap = Select-GrArea; if (-not $cap) { return }; $cap.Tipo = 'regiao' }
    elseif ($modo -eq 'janela') { if (-not $cbGrAlvo.SelectedItem) { Log 'Escolha uma janela para gravar.'; return }; $cap = Get-GrCapJanela $script:GrJanelas[[string]$cbGrAlvo.SelectedItem]
        if (-not $cap) { Update-GrAlvo; Show-Aviso 'A janela escolhida não está mais aberta. A lista foi atualizada: escolha de novo e grave.' 'Nada foi gravado'; return } }
    else { $m = $script:GrMons[[math]::Max(0, $cbGrAlvo.SelectedIndex)]; if (-not $m -or $m.Todas -or $script:GrMons.Count -eq 1) { $cap = @{ Tipo = 'tudo' } } else { $cap = @{ Tipo = 'regiao'; X = $m.X; Y = $m.Y; W = [int]($m.W / 2) * 2; H = [int]($m.H / 2) * 2 } } }
    $tmp = Join-Path (Get-GrTmp) ('rec-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $script:GrRec = @{ Destino = $destino; SoVideo = $soVideo; Cap = $cap; Tmp = $tmp; Segs = (New-Object System.Collections.ArrayList); N = 0; Acum = [TimeSpan]::Zero; Pausado = $false
        Mic = $(if (-not $soVideo -and $chkGrMic.IsChecked -and $cbGrMic.SelectedItem) { [string]$cbGrMic.SelectedItem } else { $null })
        Sis = $(if (-not $soVideo -and $chkGrSis.IsChecked -and $script:GrDisp.Sis.Count) { [string]$script:GrDisp.Sis[0] } else { $null })
        Cam = $(if (-not $soVideo -and $chkGrCam.IsChecked -and $cbGrCam.SelectedItem) { [string]$cbGrCam.SelectedItem } else { $null }) }
    $conta = if ($soVideo) { 3 } else { switch ($script:GrCfg.Conta) { 'Sem' { 0 } '5 s' { 5 } default { 3 } } }
    $script:GrRec.Rapido = [bool]$script:GrRapidoGravando; $script:GrRapidoGravando = $false
    Show-GrBarra
    if (-not $script:GrRec.Rapido) { $script:GrWin.WindowState = 'Minimized' }
    if ($cap.Janela) { [void][GrNative.W]::SetForegroundWindow($cap.Janela) }
    $script:GrRec.Conta = $conta
    if (-not $soVideo) { try { Start-GrCliques } catch {} }
    if ($conta -le 0) { Start-GrSegmento }
    $script:GrTimer.Start()
}
function Set-GrPausa {
    $r = $script:GrRec; if (-not $r -or $r.Conta -gt 0) { return }
    if ($r.Pausado) { Start-GrSegmento }
    else { $r.Acum += ((Get-Date) - $r.Inicio); $r.Pausado = $true; Stop-GrProc $r.Proc }
    Update-GrBarra
}
function Stop-GrProc($pr) {
    if (-not $pr -or $pr.P.HasExited) { return }
    try { $pr.P.StandardInput.Write('q'); $pr.P.StandardInput.Flush() } catch {}
    if (-not $pr.P.WaitForExit(8000)) { try { $pr.P.Kill() } catch {} }
}
# O FFmpeg fechou sem ninguém pedir: explica em português o que houve
function Get-GrMotivo([string]$erro) {
    if ($erro -match 'No space left') { return 'O disco ficou sem espaço.' }
    if ($erro -match '(?i)dshow|audio=|video=|Could not (find|run|enumerate)') { return 'O Windows não liberou o microfone, o som do PC ou a webcam. Desligue na página Gravar tela o que não for usar, ou feche o programa que está usando, e grave de novo.' }
    $l = @($erro -split "`r?`n" | Where-Object { $_.Trim() }) | Select-Object -First 1
    'O FFmpeg, que faz a gravação, fechou sozinho.' + $(if ($l) { "`n`nMotivo: $(([string]$l).Trim())" })
}
function Switch-GrGravacao { if ($script:GrRec) { Stop-GrGravacao $false } else { Start-GrGravacao 'video' } }
function Stop-GrGravacao([bool]$descartar, [switch]$Sozinha) {
    $r = $script:GrRec; if (-not $r) { return }
    $script:GrTimer.Stop()
    if ($r.Proc) { Stop-GrProc $r.Proc }
    $erro = ''; try { if ($r.Proc -and $r.Proc.Err.Wait(2000)) { $erro = $r.Proc.Err.Result } } catch {}
    try { Stop-GrCliques } catch {}
    if ($r.Falha) { $erro = $r.Falha }
    Close-GrBarra; $script:GrRec = $null; Update-GrBotao
    if ($r.Rapido) { try { if ($script:GrRapido) { Update-GrRapido; $script:GrRapido.W.Show() } } catch {} }
    else { $script:GrWin.WindowState = 'Normal'; [void]$script:GrWin.Activate() }
    if ($descartar) { Remove-Item -LiteralPath $r.Tmp -Recurse -Force -EA SilentlyContinue; Log 'Gravação descartada.'; return }
    if (-not @($r.Segs).Count) { Log 'Nada foi gravado.'; return }
    if ($erro.Trim()) { Log ('FFmpeg: ' + (($erro -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 4) -join ' ')) }
    if ($Sozinha) {
        $motivo = Get-GrMotivo $erro
        $tem = @($r.Segs | Where-Object { (Test-Path -LiteralPath $_) -and (Get-Item -LiteralPath $_).Length -gt 1000 }).Count
        Log ('A gravação parou sozinha. ' + ($motivo -replace '\s+', ' '))
        if (-not $tem) { Remove-Item -LiteralPath $r.Tmp -Recurse -Force -EA SilentlyContinue; Show-Aviso $motivo 'Nada foi gravado'; return }
    }
    if ($r.Destino -eq 'video') {
        $base = 'Gravação {0:yyyy-MM-dd HH-mm-ss}' -f (Get-Date)
        $ext = switch ([string]$script:GrCfg.Fmt) { 'MKV' { 'mkv' } 'WebM' { 'webm' } default { 'mp4' } }
        Start-Task 'Salvar gravação' $script:GrJobJuntar @{ Ff = $script:CvT.ffmpeg; Segs = @($r.Segs); Tmp = $r.Tmp; Dir = (Get-GrDir ''); Base = $base; Ext = $ext; Destino = 'video' }
        Log $(if ($ext -eq 'webm') { 'Salvando a gravação em WebM (leva um pouco mais, porque converte)...' } else { 'Salvando a gravação...' })
    } else {
        Start-Task 'Preparar trecho gravado' $script:GrJobJuntar @{ Ff = $script:CvT.ffmpeg; Segs = @($r.Segs); Tmp = $r.Tmp; Dir = $r.Tmp; Base = 'trecho'; Ext = 'mp4'; Destino = $r.Destino; Manter = $false }
    }
    if ($Sozinha) { Show-Aviso "$motivo`n`nO que foi gravado até ali está sendo salvo." 'A gravação parou antes da hora' }
}

# ---------------------------------------------------------------- Barrinha flutuante
function Show-GrBarra {
    $b = New-Object Windows.Window
    $b.WindowStyle = 'None'; $b.AllowsTransparency = $true; $b.Background = [Windows.Media.Brushes]::Transparent; $b.Topmost = $true; $b.ShowInTaskbar = $false; $b.SizeToContent = 'WidthAndHeight'; $b.ResizeMode = 'NoResize'
    $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 22; $bd.Padding = '14,7,8,7'; $bd.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0xEE, 24, 24, 28)); $bd.BorderBrush = Brush '#3A3A42'; $bd.BorderThickness = 1
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
    $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 10; $dot.Height = 10; $dot.Fill = Brush '#FF5C6C'; $dot.VerticalAlignment = 'Center'; $dot.Margin = '0,0,10,0'
    $tt = New-Object Windows.Controls.TextBlock; $tt.Foreground = [Windows.Media.Brushes]::White; $tt.FontSize = 15; $tt.FontWeight = 'Bold'; $tt.VerticalAlignment = 'Center'; $tt.MinWidth = 60; $tt.Margin = '0,0,10,0'
    $mk = { param($txt, $cor, $acao, $dica) $x = New-Object Windows.Controls.Button; $x.Content = $txt; $x.Margin = '4,0,0,0'; $x.Padding = '12,4'; $x.MinHeight = 32; $x.ToolTip = $dica
        $x.Style = $script:GrWin.FindResource('Ghost'); if ($cor) { $x.Background = Brush $cor; $x.BorderBrush = Brush $cor }; $x.Add_Click($acao); $x }
    $bp = & $mk 'Pausar' $null { Set-GrPausa } 'Ctrl+Shift+P'
    $bs = & $mk 'Parar' '#D9364A' { Stop-GrGravacao $false } 'Ctrl+Shift+R'
    $bx = & $mk 'Descartar' $null { if (Confirm 'Descartar esta gravação?') { Stop-GrGravacao $true } } $null
    foreach ($c in @($dot, $tt, $bp, $bs, $bx)) { [void]$sp.Children.Add($c) }
    $bd.Child = $sp; $b.Content = $bd
    $b.Add_MouseLeftButtonDown({ param($s, $e) try { $s.DragMove() } catch {} })
    $b.Add_Loaded({ param($s) $s.Left = ([Windows.SystemParameters]::PrimaryScreenWidth - $s.ActualWidth) / 2; $s.Top = 12
        try { $h = (New-Object Windows.Interop.WindowInteropHelper $s).Handle; [void][GrNative.W]::SetWindowDisplayAffinity($h, 0x11) } catch {} })
    $script:GrBarra = @{ W = $b; T = $tt; P = $bp; Dot = $dot }
    $b.Show(); Update-GrBarra
}
# Botão vermelho da página: enquanto grava, vira o botão de parar e mostra o tempo
function Update-GrBotao {
    $r = $script:GrRec
    $btnGrGravar.Tag = if ($r) { 'gravando' } else { $null }
    $btnGrGravar.ToolTip = if ($r) { 'Parar e salvar (Ctrl+Shift+R)' } else { 'Começar a gravar (Ctrl+Shift+R)' }
    $tGrGravando.Visibility = if ($r) { 'Visible' } else { 'Collapsed' }
    if ($r -and $script:GrBarra) { $tGrGravando.Text = [string]$script:GrBarra.T.Text }
}
function Update-GrBarra {
    $r = $script:GrRec; $g = $script:GrBarra; if (-not $r -or -not $g) { return }
    if ($r.Conta -gt 0) { $g.T.Text = "Começa em $($r.Conta)"; $g.P.IsEnabled = $false; Update-GrBotao; return }
    $g.P.IsEnabled = $true
    $t = $r.Acum; if (-not $r.Pausado -and $r.Inicio) { $t += ((Get-Date) - $r.Inicio) }
    $g.T.Text = '{0:00}:{1:00}' -f [math]::Floor($t.TotalMinutes), $t.Seconds
    $g.P.Content = if ($r.Pausado) { 'Continuar' } else { 'Pausar' }
    $g.Dot.Fill = if ($r.Pausado) { Brush '#F5B83D' } else { Brush '#FF5C6C' }
    Update-GrBotao
    if ($r.Falha -or ($r.Proc -and -not $r.Pausado -and $r.Proc.P.HasExited)) { Stop-GrGravacao $false -Sozinha }
}
function Close-GrBarra { if ($script:GrBarra) { try { $script:GrBarra.W.Close() } catch {}; $script:GrBarra = $null } }

# ---------------------------------------------------------------- Atalhos globais
function Register-GrAtalhos {
    try {
        $h = (New-Object Windows.Interop.WindowInteropHelper $script:GrWin).Handle; if ($h -eq [IntPtr]::Zero) { return }
        $script:GrAtalhoFora = @()
        foreach ($x in @(@(0xB001, 0x52, 'Ctrl+Shift+R'), @(0xB002, 0x50, 'Ctrl+Shift+P'), @(0xB003, 0x47, 'Ctrl+Shift+G'))) {
            if (-not [GrNative.W]::RegisterHotKey($h, $x[0], 0x6, $x[1])) { $script:GrAtalhoFora += $x[2]; Log "$($x[2]) já está em uso por outro programa. No Gravar tela, use os botões." }
        }
        $src = [Windows.Interop.HwndSource]::FromHwnd($h)
        $src.AddHook([Windows.Interop.HwndSourceHook] {
            param([IntPtr]$hwnd, [int]$msg, [IntPtr]$wParam, [IntPtr]$lParam, [ref]$handled)
            if ($msg -eq 0x0312) {
                $id = $wParam.ToInt32()
                if ($id -eq 0xB001) { Switch-GrGravacao | Out-Null }
                elseif ($id -eq 0xB002) { Set-GrPausa | Out-Null }
                elseif ($id -eq 0xB003) { try { Show-GrRapido } catch {} }
            }
            [IntPtr]::Zero })
    } catch { Log "Atalhos da gravação não registrados: $($_.Exception.Message)" }
}

# ---------------------------------------------------------------- Resumo: formato, pasta e quanto tempo dá para gravar
function Update-GrResumo {
    try {
        $mbps = switch ([string]$script:GrCfg.Qual) { '720p' { 4.0 } '1080p' { 8.0 } default { 12.0 } }
        $fps = 30; [void][int]::TryParse(("$($script:GrCfg.Fps)" -replace '\D', ''), [ref]$fps)
        if ($fps -ge 60) { $mbps *= 1.5 } elseif ($fps -le 24) { $mbps *= 0.85 }
        if ($script:GrCfg.Fmt -eq 'WebM') { $mbps *= 0.6 }
        $livre = (New-Object IO.DriveInfo([IO.Path]::GetPathRoot([string]$script:GrCfg.Pasta))).AvailableFreeSpace
        $h = $livre * 8 / ($mbps * 1000000) / 3600
        $ht = if ($h -ge 10) { '{0:N0} h' -f $h } else { '{0:N1} h' -f $h }
        $tGrResumo.Text = "$($script:GrCfg.Fmt)  ·  $($script:GrCfg.Pasta)  ·  dá para gravar ≈ $ht"
        $tGrResumo.ToolTip = "$(Fmt $livre) livres no disco. Conta aproximada para $($script:GrCfg.Qual) a $fps quadros."
    } catch { $tGrResumo.Text = "$($script:GrCfg.Fmt)  ·  $($script:GrCfg.Pasta)" }
}

# ---------------------------------------------------------------- Destacar cliques (círculo que aparece na tela e entra no vídeo)
function New-GrAnel {
    $w = New-Object Windows.Window
    $w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.Background = [Windows.Media.Brushes]::Transparent; $w.Topmost = $true
    $w.ShowInTaskbar = $false; $w.ShowActivated = $false; $w.ResizeMode = 'NoResize'; $w.Width = 64; $w.Height = 64; $w.Focusable = $false
    $el = New-Object Windows.Shapes.Ellipse; $el.Stroke = Brush '#FCE100'; $el.StrokeThickness = 4
    $el.Fill = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x40, 0xFC, 0xE1, 0x00))
    $el.RenderTransformOrigin = '0.5,0.5'; $el.RenderTransform = New-Object Windows.Media.ScaleTransform(1, 1); $el.Opacity = 0
    $w.Content = $el; $w.Tag = $el
    # não recebe clique nem foco (o clique passa para a janela de baixo)
    $w.Add_SourceInitialized({ param($s, $e) try { $h = (New-Object Windows.Interop.WindowInteropHelper $s).Handle; $ex = [GrNative.W]::GetWindowLong($h, -20); [void][GrNative.W]::SetWindowLong($h, -20, ($ex -bor 0x20 -bor 0x80000 -bor 0x80 -bor 0x08000000)) } catch {} })
    $w
}
function Start-GrCliques {
    if (-not $script:GrCfg.Cliques) { return }
    if (-not $script:GrCliq) {
        $k = 1.0; try { $k = [Windows.PresentationSource]::FromVisual($script:GrWin).CompositionTarget.TransformToDevice.M11 } catch {}
        $script:GrCliq = @{ Pool = @((New-GrAnel), (New-GrAnel), (New-GrAnel)); I = 0; Antes = $false; K = $k }
        $script:GrCliq.T = New-Object Windows.Threading.DispatcherTimer; $script:GrCliq.T.Interval = [TimeSpan]::FromMilliseconds(20)
        $script:GrCliq.T.Add_Tick({ try { Test-GrClique } catch {} })
    }
    $script:GrCliq.Antes = $false; $script:GrCliq.T.Start()
}
function Stop-GrCliques { if ($script:GrCliq) { $script:GrCliq.T.Stop(); foreach ($w in $script:GrCliq.Pool) { try { $w.Hide() } catch {} } } }
function Test-GrClique {
    $c = $script:GrCliq
    $down = (([GrNative.W]::GetAsyncKeyState(1) -band 0x8000) -ne 0) -or (([GrNative.W]::GetAsyncKeyState(2) -band 0x8000) -ne 0)
    $r = $script:GrRec
    if ($down -and -not $c.Antes -and $r -and -not $r.Pausado -and $r.Conta -le 0) {
        $p = [Windows.Forms.Cursor]::Position
        $w = $c.Pool[$c.I % 3]; $c.I++
        $w.Left = $p.X / $c.K - 32; $w.Top = $p.Y / $c.K - 32
        if (-not $w.IsVisible) { $w.Show() }
        $el = $w.Tag; $d = [TimeSpan]::FromMilliseconds(450)
        $el.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Object Windows.Media.Animation.DoubleAnimation(1, 0, $d)))
        $an = New-Object Windows.Media.Animation.DoubleAnimation(0.4, 1.15, $d)
        $el.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $an); $el.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $an)
    }
    $c.Antes = $down
}

# ---------------------------------------------------------------- Gravador rápido (janela mini flutuante)
function Get-GrSomTexto {
    $m = [bool]$chkGrMic.IsChecked; $s = [bool]$chkGrSis.IsChecked
    if ($m -and $s) { 'Mic + PC' } elseif ($m) { 'Só mic' } elseif ($s) { 'Só PC' } else { 'Sem som' }
}
function Update-GrRapido {
    $g = $script:GrRapido; if (-not $g) { return }
    $g.L.Area.Text = switch ($script:GrCfg.Modo) { 'janela' { 'Janela' } 'area' { 'Área' } default { 'Tela inteira' } }
    $g.L.Som.Text = Get-GrSomTexto
    $g.L.Cam.Text = if ($chkGrCam.IsChecked) { 'Ligada' } else { 'Desligada' }
    $g.L.Qual.Text = "$($script:GrCfg.Qual) · $($script:GrCfg.Fps)"
}
function Invoke-GrRapidoTroca([string]$k) {
    switch ($k) {
        'Area' { $cbGrModo.SelectedIndex = if ($script:GrCfg.Modo -eq 'area') { 0 } else { 2 } }
        'Som' {
            $at = Get-GrSomTexto; $prox = switch ($at) { 'Mic + PC' { 'Só mic' } 'Só mic' { 'Só PC' } 'Só PC' { 'Sem som' } default { 'Mic + PC' } }
            if ($chkGrMic.IsEnabled) { $chkGrMic.IsChecked = $prox -in @('Mic + PC', 'Só mic') }
            if ($chkGrSis.IsEnabled) { $chkGrSis.IsChecked = $prox -in @('Mic + PC', 'Só PC') }
            $script:GrCfg.MicOn = [bool]$chkGrMic.IsChecked; $script:GrCfg.SisOn = [bool]$chkGrSis.IsChecked; Save-GrCfg
        }
        'Cam' { if ($chkGrCam.IsEnabled) { $chkGrCam.IsChecked = -not $chkGrCam.IsChecked; $script:GrCfg.CamOn = [bool]$chkGrCam.IsChecked; Save-GrCfg } }
        'Qual' { $cbGrQual.SelectedIndex = ($cbGrQual.SelectedIndex + 1) % 3 }
    }
    Update-GrRapido
}
function Show-GrRapido {
    if ($script:GrRapido) {
        if ($script:GrRapido.W.IsVisible) { $script:GrRapido.W.Hide() } else { Update-GrRapido; $script:GrRapido.W.Show(); [void]$script:GrRapido.W.Activate() }
        return
    }
    if ($script:CvT.ffmpeg -and -not $script:GrDispOk) { $script:GrDispOk = $true; Start-Task 'Procurar microfones e webcams' $script:GrJobDisp @{ Ff = $script:CvT.ffmpeg } }
    $w = New-Object Windows.Window
    $w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.Background = [Windows.Media.Brushes]::Transparent; $w.Topmost = $true; $w.ShowInTaskbar = $false
    $w.SizeToContent = 'WidthAndHeight'; $w.ResizeMode = 'NoResize'; $w.Title = 'ROdin · Gravador rápido'; $w.FontFamily = $script:GrWin.FontFamily; $w.Foreground = Brush '#FFFFFF'
    $bg = (Brush $(if ($script:TemaBg) { $script:TemaBg } else { '#202024' })).Color
    $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 18; $bd.Padding = '12,10,12,12'; $bd.BorderBrush = Brush '#3A3A42'; $bd.BorderThickness = 1
    $bd.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0xF2, $bg.R, $bg.G, $bg.B))
    $sp = New-Object Windows.Controls.StackPanel
    # topo: título, abrir o ROdin, fechar
    $top = New-Object Windows.Controls.DockPanel; $top.Margin = '2,0,0,8'
    foreach ($bt in @(@('E711', 'Fechar (Ctrl+Shift+G)', { $script:GrRapido.W.Hide() }), @('E8A7', 'Abrir a página Gravar tela', { $script:GrRapido.W.Hide(); try { Show-Odin } catch {}; Go-Page 'pGravar' }))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $script:GrWin.FindResource('IconBtn'); $b.Content = [string][char][Convert]::ToInt32($bt[0], 16); $b.ToolTip = $bt[1]; $b.FontSize = 11; $b.Add_Click($bt[2])
        [Windows.Controls.DockPanel]::SetDock($b, 'Right'); [void]$top.Children.Add($b)
    }
    $tt = New-Object Windows.Controls.TextBlock; $tt.Text = 'Gravador rápido'; $tt.FontWeight = 'SemiBold'; $tt.FontSize = 13; $tt.VerticalAlignment = 'Center'; $tt.Foreground = Brush '#C5C5C5'; [void]$top.Children.Add($tt)
    [void]$sp.Children.Add($top)
    $linha = New-Object Windows.Controls.StackPanel; $linha.Orientation = 'Horizontal'
    $lbl = @{}
    foreach ($ti in @(@('Area', 'E7F4', '#7FC4DB', '#2660A9C0'), @('Som', 'E720', '#B3A6F0', '#26A08CE6'), @('Cam', 'E960', '#9BD9AE', '#269BD9AE'), @('Qual', 'HD', '#E7B46E', '#26E7B46E'))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $script:GrWin.FindResource('Ghost'); $b.Width = 96; $b.Height = 84; $b.Margin = '0,0,8,0'; $b.Padding = '4'; $b.Tag = $ti[0]
        $b.ToolTip = 'Clique para trocar'
        $st = New-Object Windows.Controls.StackPanel; $st.HorizontalAlignment = 'Center'
        $ib = New-Object Windows.Controls.Border; $ib.Width = 36; $ib.Height = 36; $ib.CornerRadius = 10; $ib.Background = Brush $ti[3]; $ib.HorizontalAlignment = 'Center'; $ib.Margin = '0,0,0,6'
        $ic = New-Object Windows.Controls.TextBlock; $ic.HorizontalAlignment = 'Center'; $ic.VerticalAlignment = 'Center'; $ic.Foreground = Brush $ti[2]
        if ($ti[1] -eq 'HD') { $ic.Text = 'HD'; $ic.FontWeight = 'Bold'; $ic.FontSize = 13 } else { $ic.Text = [string][char][Convert]::ToInt32($ti[1], 16); $ic.FontFamily = $script:GrWin.FindResource('Icons'); $ic.FontSize = 17 }
        $ib.Child = $ic
        $tl = New-Object Windows.Controls.TextBlock; $tl.FontSize = 12; $tl.HorizontalAlignment = 'Center'; $tl.TextTrimming = 'CharacterEllipsis'
        [void]$st.Children.Add($ib); [void]$st.Children.Add($tl); $b.Content = $st; $lbl[$ti[0]] = $tl
        $b.Add_Click({ param($s, $e) Invoke-GrRapidoTroca ([string]$s.Tag) })
        [void]$linha.Children.Add($b)
    }
    # botão vermelho
    $rec = [Windows.Markup.XamlReader]::Parse('<Button xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="72" Height="72" Cursor="Hand" ToolTip="Gravar (Ctrl+Shift+R)" Margin="4,0,0,0"><Button.Template><ControlTemplate TargetType="Button"><Grid><Ellipse Fill="#24EA6363" Margin="-5"/><Ellipse><Ellipse.Fill><RadialGradientBrush GradientOrigin="0.35,0.3"><GradientStop Color="#EA6363" Offset="0"/><GradientStop Color="#B92E2E" Offset="1"/></RadialGradientBrush></Ellipse.Fill></Ellipse><Ellipse Width="22" Height="22" Fill="White"/></Grid></ControlTemplate></Button.Template></Button>')
    $rec.Add_Click({ if ($script:GrRec) { Stop-GrGravacao $false; return }; $script:GrRapido.W.Hide(); $script:GrRapidoGravando = $true; Start-GrGravacao 'video'; if (-not $script:GrRec) { $script:GrRapidoGravando = $false; $script:GrRapido.W.Show() } })
    [void]$linha.Children.Add($rec)
    [void]$sp.Children.Add($linha)
    $bd.Child = $sp; $w.Content = $bd
    $w.Add_MouseLeftButtonDown({ param($s, $e) try { $s.DragMove() } catch {} })
    $w.Add_LocationChanged({ param($s, $e) $script:GrCfg.RapX = [int]$s.Left; $script:GrCfg.RapY = [int]$s.Top })
    $w.Add_Deactivated({ try { Save-GrCfg } catch {} })
    $w.Add_Loaded({ param($s, $e)
        $wa = [Windows.SystemParameters]::WorkArea
        if ($null -ne $script:GrCfg.RapX -and [int]$script:GrCfg.RapX -ge $wa.Left -and [int]$script:GrCfg.RapX -lt $wa.Right - 50) { $s.Left = [int]$script:GrCfg.RapX; $s.Top = [int]$script:GrCfg.RapY }
        else { $s.Left = $wa.Right - $s.ActualWidth - 24; $s.Top = $wa.Bottom - $s.ActualHeight - 24 } })
    $script:GrRapido = @{ W = $w; L = @{ Area = $lbl.Area; Som = $lbl.Som; Cam = $lbl.Cam; Qual = $lbl.Qual } }
    Update-GrRapido
    $w.Show(); [void]$w.Activate()
}

# ---------------------------------------------------------------- GIF
function Fmt-Seg([double]$s) { '{0:00}:{1:00.0}' -f [math]::Floor($s / 60), ($s % 60) }
function Esc-FfPath([string]$p) { ($p -replace '\\', '/') -replace ':', '\:' }
function Set-GifFonte([string]$f) {
    $script:GrCfg.GifFonteSel = $f
    $wpGifFonte.Children.Clear()
    foreach ($x in @(@('tela', 'E7A8', 'Gravar a tela', 'Marque uma área e grave'), @('video', 'E714', 'De um vídeo', 'MP4, MOV, um download...'), @('imgs', 'EB9F', 'De imagens', 'Fotos ou prints em sequência'))) {
        [void]$wpGifFonte.Children.Add((New-GrCartao $x[1] $x[2] $x[3] ($f -eq $x[0]) $x[0] { param($o) Pick-GifFonte $o.Tag }))
    }
}
function Pick-GifFonte([string]$f) {
    Set-GifFonte $f
    if ($f -eq 'tela') { Start-GrGravacao 'gif' }
    elseif ($f -eq 'video') {
        $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Vídeos|*.mp4;*.mkv;*.mov;*.webm;*.avi;*.gif;*.m4v|Todos os arquivos|*.*'
        if ($d.ShowDialog()) { Set-GifVideo $d.FileName }
    } else {
        $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Multiselect = $true; $d.Filter = 'Imagens|*.png;*.jpg;*.jpeg;*.webp;*.bmp|Todos os arquivos|*.*'
        if ($d.ShowDialog()) {
            $script:GrGifSrc = @{ Tipo = 'imgs'; Arqs = @($d.FileNames | Sort-Object) }
            $lbGifImgs.Items.Clear(); foreach ($a in $script:GrGifSrc.Arqs) { [void]$lbGifImgs.Items.Add([IO.Path]::GetFileName($a)) }
            $bdGifImgs.Visibility = 'Visible'; $bdGifCorte.Visibility = 'Collapsed'; try { $meGif.Stop() } catch {}
            $tGifFonte.Text = "$($script:GrGifSrc.Arqs.Count) imagens, na ordem do nome."
        }
    }
}
function Set-GifVideo([string]$arq) {
    $script:GrGifSrc = @{ Tipo = 'video'; Arq = $arq; Dur = 0 }
    $tGifFonte.Text = [IO.Path]::GetFileName($arq); $bdGifImgs.Visibility = 'Collapsed'; $bdGifCorte.Visibility = 'Visible'
    try { $meGif.Source = [Uri]$arq; $meGif.Play() } catch {}
    Start-Task 'Ler vídeo' $script:GrJobInfo @{ Probe = $script:CvT.ffprobe; Arq = $arq; Volta = 'GrGifInfo' }
}
function Update-GifTrecho {
    $i = $slGifIni.Value; $f = $slGifFim.Value; if ($f -le $i) { $f = [math]::Min($slGifFim.Maximum, $i + 0.5); $slGifFim.Value = $f }
    $tGifTrecho.Text = 'de {0} até {1} · trecho de {2:N1} s' -f (Fmt-Seg $i), (Fmt-Seg $f), ($f - $i)
}
function Get-GifFiltros([int]$largura, [string]$txtFile) {
    $vel = switch ($wpGifVel.Tag) { '0,5×' { 0.5 } '1,5×' { 1.5 } '2×' { 2 } default { 1 } }
    $f = @()
    if ($vel -ne 1) { $f += ('setpts=PTS/{0}' -f $vel.ToString([Globalization.CultureInfo]::InvariantCulture)) }
    $f += "fps=$($wpGifFps.Tag)"
    if ($largura) { $f += "scale='min($largura,iw)':-2:flags=lanczos" } else { $f += 'scale=trunc(iw/2)*2:-2' }
    if ($txtFile) { $f += "drawtext=fontfile='C\:/Windows/Fonts/arialbd.ttf':textfile='$(Esc-FfPath $txtFile)':fontcolor=white:fontsize=h/9:borderw=3:bordercolor=black:x=(w-text_w)/2:y=h-text_h-h/18" }
    $f -join ','
}
function Start-GifCriar {
    $s = $script:GrGifSrc; if (-not $s) { $tGifStatus.Text = 'Escolha de onde vem o GIF primeiro.'; return }
    if (-not (Need-CvMotor @('ffmpeg'))) { return }
    $fmt = [string]$wpGifFmt.Tag; $ext = switch ($fmt) { 'WebP animado' { 'webp' } 'MP4 curto' { 'mp4' } default { 'gif' } }
    $dir = Get-GrDir 'GIFs'; $base = if ($s.Tipo -eq 'video') { [IO.Path]::GetFileNameWithoutExtension($s.Arq) } else { 'GIF' }
    $out = Join-Path $dir ('{0} {1:HHmmss}.{2}' -f $base, (Get-Date), $ext)
    $larg = if ($wpGifLarg.Tag -eq 'Original') { 0 } else { [int]$wpGifLarg.Tag }
    $txt = $null; if ($tbGifTexto.Text.Trim()) { $txt = Join-Path (Get-GrTmp) ('txt-' + [guid]::NewGuid().ToString('N') + '.txt'); [IO.File]::WriteAllText($txt, $tbGifTexto.Text.Trim(), (New-Object Text.UTF8Encoding($false))) }
    $entrada = @()
    if ($s.Tipo -eq 'video') { $ini = $slGifIni.Value; $dur = [math]::Max(0.3, $slGifFim.Value - $ini); $entrada = @('-ss', $ini.ToString('0.###', [Globalization.CultureInfo]::InvariantCulture), '-t', $dur.ToString('0.###', [Globalization.CultureInfo]::InvariantCulture), '-i', $s.Arq) }
    else {
        $lst = Join-Path (Get-GrTmp) ('imgs-' + [guid]::NewGuid().ToString('N') + '.txt'); $dt = (1.0 / [int]$wpGifFps.Tag * 3).ToString('0.###', [Globalization.CultureInfo]::InvariantCulture)
        $linhas = foreach ($a in $s.Arqs) { "file '" + ($a -replace "'", "'\''") + "'"; "duration $dt" }; $linhas += "file '" + ($s.Arqs[-1] -replace "'", "'\''") + "'"
        Set-Content -LiteralPath $lst -Value ($linhas -join "`n") -Encoding UTF8; $entrada = @('-f', 'concat', '-safe', '0', '-i', $lst)
        if (-not $larg) { $larg = 800 }
    }
    $vf = Get-GifFiltros $larg $txt
    if ($s.Tipo -eq 'imgs') { $vf = "scale=$($larg):$($larg):force_original_aspect_ratio=decrease,pad=$($larg):$($larg):(ow-iw)/2:(oh-ih)/2:color=black,setsar=1," + $vf }
    $loop = [string]$wpGifLoop.Tag
    $base0 = "[0:v]$vf"
    if ($loop -eq 'Ida e volta') { $base0 += ',split[a][b];[b]reverse[r];[a][r]concat=n=2:v=1' }
    $fc = switch ($ext) {
        'gif' { $base0 + ',split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=4' }
        'mp4' { $base0 + ',format=yuv420p' }
        default { $base0 }
    }
    $argv = @('-hide_banner', '-y') + $entrada + @('-filter_complex', $fc, '-an')
    switch ($ext) {
        'gif' { $argv += @('-loop', $(if ($loop -eq '1 vez') { '-1' } else { '0' })) }
        'webp' { $argv += @('-c:v', 'libwebp', '-lossless', '0', '-q:v', '70', '-loop', $(if ($loop -eq '1 vez') { '1' } else { '0' })) }
        'mp4' { $argv += @('-c:v', 'libx264', '-crf', '23', '-movflags', '+faststart') }
    }
    $argv += @($out)
    $tGifStatus.Text = 'Criando...'; $btnGifCriar.IsEnabled = $false; $Sync.GrCancel = $false
    Start-Task 'Criar GIF' $script:GrJobFfmpeg @{ Exe = $script:CvT.ffmpeg; Tentativas = @(, $argv); Out = $out; Limite = 0; Volta = 'GrGifPronto'; Apagar = @($txt) }
}

# ---------------------------------------------------------------- Figurinha
function Set-FigFonte([string]$f) {
    $wpFigFonte.Children.Clear()
    foreach ($x in @(@('img', 'EB9F', 'De uma imagem', 'Foto, print ou PNG'), @('video', 'E714', 'De um vídeo', 'Vira figurinha animada'), @('tela', 'E7A8', 'Gravar a tela', 'Animada, até 6 s'))) {
        [void]$wpFigFonte.Children.Add((New-GrCartao $x[1] $x[2] $x[3] ($f -eq $x[0]) $x[0] { param($o) Pick-FigFonte $o.Tag }))
    }
}
function Pick-FigFonte([string]$f) {
    Set-FigFonte $f
    if ($f -eq 'tela') { Start-GrGravacao 'fig'; return }
    $d = New-Object Microsoft.Win32.OpenFileDialog
    $d.Filter = if ($f -eq 'video') { 'Vídeos|*.mp4;*.mkv;*.mov;*.webm;*.gif;*.m4v|Todos os arquivos|*.*' } else { 'Imagens|*.png;*.jpg;*.jpeg;*.webp;*.bmp;*.heic|Todos os arquivos|*.*' }
    if ($d.ShowDialog()) { Set-FigArquivo $d.FileName }
}
function Set-FigArquivo([string]$arq) {
    $ext = [IO.Path]::GetExtension($arq).ToLower()
    $anim = $ext -in @('.mp4', '.mkv', '.mov', '.webm', '.gif', '.m4v', '.avi')
    $script:GrFigSrc = @{ Arq = $arq; Anim = $anim; Dur = 0 }
    $tFigFonte.Text = [IO.Path]::GetFileName($arq) + $(if ($anim) { ' · vai virar figurinha animada' } else { '' })
    $bdFigCorte.Visibility = if ($anim) { 'Visible' } else { 'Collapsed' }
    $tFigVazio.Visibility = 'Collapsed'; $imgFig.Source = $null
    if ($anim) { Start-Task 'Ler vídeo' $script:GrJobInfo @{ Probe = $script:CvT.ffprobe; Arq = $arq; Volta = 'GrFigInfo' }; $tFigVazio.Text = 'Clique em Criar figurinha para ver a prévia'; $tFigVazio.Visibility = 'Visible' }
    else { try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = [Uri]$arq; $bi.DecodePixelWidth = 440; $bi.EndInit(); $imgFig.Source = $bi } catch { $tFigVazio.Text = 'Prévia indisponível para esse formato'; $tFigVazio.Visibility = 'Visible' } }
    $btnFigCelular.IsEnabled = $false; $btnFigCopiar.IsEnabled = $false; $tFigStatus.Text = ''
}
function Start-FigCriar {
    $s = $script:GrFigSrc; if (-not $s) { $tFigStatus.Text = 'Escolha uma imagem ou vídeo primeiro.'; return }
    $dir = Get-GrDir 'Figurinhas'; $out = Join-Path $dir ('Figurinha {0:yyyy-MM-dd HHmmss}.webp' -f (Get-Date))
    $forma = [string]$wpFigForma.Tag; $borda = [bool]$chkFigBorda.IsChecked; $txt = $tbFigTexto.Text.Trim()
    $tFigStatus.Text = 'Criando...'; $btnFigCriar.IsEnabled = $false; $Sync.GrCancel = $false
    if ($s.Anim) {
        if (-not (Need-CvMotor @('ffmpeg'))) { $btnFigCriar.IsEnabled = $true; return }
        $ini = $slFigIni.Value; $dur = [math]::Min(6, [math]::Max(0.5, $s.Dur - $ini)); if (-not $s.Dur) { $dur = 6 }
        $txtFile = $null; if ($txt) { $txtFile = Join-Path (Get-GrTmp) ('txt-' + [guid]::NewGuid().ToString('N') + '.txt'); [IO.File]::WriteAllText($txtFile, $txt, (New-Object Text.UTF8Encoding($false))) }
        $tam = if ($borda) { 480 } else { 512 }
        $vf = if ($forma -eq 'Recorte') { "scale=$($tam):$($tam):force_original_aspect_ratio=decrease" } else { "scale=$($tam):$($tam):force_original_aspect_ratio=increase,crop=$($tam):$($tam)" }
        $vf += ',format=rgba'
        if ($forma -eq 'Redondo') { $h = $tam / 2; $vf += ",geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='if(lte(hypot(X-$h,Y-$h),$($h-1)),alpha(X,Y),0)'" }
        $vf += ',pad=512:512:(ow-iw)/2:(oh-ih)/2:color=0x00000000'
        if ($txtFile) { $vf += ",drawtext=fontfile='C\:/Windows/Fonts/arialbd.ttf':textfile='$(Esc-FfPath $txtFile)':fontcolor=white:fontsize=56:borderw=4:bordercolor=black:x=(w-text_w)/2:y=h-text_h-26" }
        $tent = foreach ($q in @(@(15, 60), @(12, 45), @(10, 30), @(8, 20))) {
            , (@('-hide_banner', '-y', '-ss', $ini.ToString('0.###', [Globalization.CultureInfo]::InvariantCulture), '-t', $dur.ToString('0.###', [Globalization.CultureInfo]::InvariantCulture), '-i', $s.Arq,
                '-vf', "fps=$($q[0]),$vf", '-an', '-c:v', 'libwebp', '-lossless', '0', '-q:v', "$($q[1])", '-loop', '0', '-preset', 'picture', $out))
        }
        Start-Task 'Criar figurinha animada' $script:GrJobFfmpeg @{ Exe = $script:CvT.ffmpeg; Tentativas = @($tent); Out = $out; Limite = 500KB; Volta = 'GrFigPronta'; Apagar = @($txtFile) }
    } else {
        if (-not (Need-CvMotor @('magick'))) { $btnFigCriar.IsEnabled = $true; return }
        $m = if ($borda) { 472 } else { 512 }
        $a = @($s.Arq + '[0]', '-auto-orient', '-background', 'none')
        switch ($forma) {
            'Quadrado' { $a += @('-resize', "$($m)x$($m)^", '-gravity', 'center', '-extent', "$($m)x$($m)") }
            'Redondo' { $r = $m / 2; $a += @('-resize', "$($m)x$($m)^", '-gravity', 'center', '-extent', "$($m)x$($m)", '-alpha', 'set', '(', '+clone', '-alpha', 'transparent', '-fill', 'white', '-draw', "circle $r,$r $r,1", ')', '-compose', 'DstIn', '-composite', '-compose', 'Over') }
            default { $a += @('-resize', "$($m)x$($m)") }
        }
        $a += @('-gravity', 'center', '-extent', '512x512')
        if ($borda) { $a += @('(', '+clone', '-alpha', 'extract', '-morphology', 'Dilate', 'Disk:12', '-background', 'white', '-alpha', 'shape', ')', '+swap', '-compose', 'Over', '-composite') }
        if ($txt) { $a += @('-gravity', 'south', '-font', 'C:\Windows\Fonts\arialbd.ttf', '-pointsize', '58', '-fill', 'white', '-stroke', 'black', '-strokewidth', '4', '-annotate', '+0+22', $txt, '-stroke', 'none', '-annotate', '+0+22', $txt) }
        $tent = foreach ($q in @(85, 70, 55, 40)) { , ($a + @('-define', 'webp:method=6', '-quality', "$q", $out)) }
        Start-Task 'Criar figurinha' $script:GrJobFfmpeg @{ Exe = $script:CvT.magick; Tentativas = @($tent); Out = $out; Limite = 100KB; Volta = 'GrFigPronta'; Apagar = @() }
    }
}
function Paste-FigImagem {
    if ([Windows.Clipboard]::ContainsFileDropList()) { $l = @([Windows.Clipboard]::GetFileDropList()); if ($l.Count) { Set-FigFonte 'img'; Set-FigArquivo $l[0]; return $true } }
    if ([Windows.Clipboard]::ContainsImage()) {
        $img = [Windows.Clipboard]::GetImage(); $f = Join-Path (Get-GrTmp) ('colado-{0:HHmmss}.png' -f (Get-Date))
        $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($img))
        $fs = [IO.File]::Create($f); try { $enc.Save($fs) } finally { $fs.Close() }
        Set-FigFonte 'img'; Set-FigArquivo $f; return $true
    }
    $false
}

# ---------------------------------------------------------------- Montagem
function Init-GravarTela {
    param($Janela, $Container)
    $script:GrWin = $Janela
    Load-GrCfg
    $x = $script:GrXaml
    if (Get-Command Convert-TemaXaml -EA SilentlyContinue) { $x = Convert-TemaXaml $x }
    $root = [Windows.Markup.XamlReader]::Parse($x)
    Set-NomesXaml $x $root
    $root.Name = 'pGravar'; $root.Visibility = 'Collapsed'
    [void]$Container.Children.Add($root); $script:GrPage = $root

    # Área: modo, prévia ao passar o mouse
    $cbGrModo.Add_SelectionChanged({ if ($script:GrModoSync -or $cbGrModo.SelectedIndex -lt 0) { return }; $script:GrCfg.Modo = @('tela', 'janela', 'area')[$cbGrModo.SelectedIndex]; Save-GrCfg; Update-GrAlvo; try { Update-GrRapido } catch {} })
    $bdGrArea.Add_MouseEnter({ if ($script:GrCfg.Modo -eq 'tela') { Update-GrPrev; if ($imgGrPrev.Source) { $ppGrPrev.IsOpen = $true } } })
    $bdGrArea.Add_MouseLeave({ $ppGrPrev.IsOpen = $false })
    # Qualidade, FPS, canto da webcam
    $cbGrQual.SelectedIndex = [math]::Max(0, [array]::IndexOf(@('720p', '1080p', 'Original'), [string]$script:GrCfg.Qual))
    $cbGrQual.Add_SelectionChanged({ if ($cbGrQual.SelectedIndex -ge 0) { $script:GrCfg.Qual = @('720p', '1080p', 'Original')[$cbGrQual.SelectedIndex]; Save-GrCfg; Update-GrResumo; try { Update-GrRapido } catch {} } })
    $cbGrFps.SelectedIndex = switch ([string]$script:GrCfg.Fps) { '24' { 0 } '60' { 2 } default { 1 } }
    $cbGrFps.Add_SelectionChanged({ if ($cbGrFps.SelectedIndex -ge 0) { $script:GrCfg.Fps = @('24', '30', '60')[$cbGrFps.SelectedIndex]; Save-GrCfg; Update-GrResumo; try { Update-GrRapido } catch {} } })
    $cbGrCamPos.SelectedIndex = [math]::Max(0, [array]::IndexOf(@('Canto inf. direito', 'Canto inf. esquerdo', 'Canto sup. direito', 'Canto sup. esquerdo'), [string]$script:GrCfg.CamPos))
    $cbGrCamPos.Add_SelectionChanged({ if ($cbGrCamPos.SelectedIndex -ge 0) { $script:GrCfg.CamPos = @('Canto inf. direito', 'Canto inf. esquerdo', 'Canto sup. direito', 'Canto sup. esquerdo')[$cbGrCamPos.SelectedIndex]; Save-GrCfg } })
    # Opções, lista, atalhos, gravador rápido
    $btnGrOpcoes.Add_Click({ $bdGrOpcoes.Visibility = if ($bdGrOpcoes.Visibility -eq 'Visible') { 'Collapsed' } else { 'Visible' } })
    $btnGrLista.Add_Click({ if ($bdGrLista.Visibility -eq 'Visible') { $bdGrLista.Visibility = 'Collapsed' } else { Update-GrRecentes; $bdGrLista.Visibility = 'Visible'; $bdGrLista.BringIntoView() } })
    $btnGrAtalhos.Add_Click({ Show-Aviso "Ctrl + Shift + R   começa e para a gravação`nCtrl + Shift + P   pausa e continua`nCtrl + Shift + G   abre o Gravador rápido`nEsc   cancela a escolha da área`n`nFuncionam com o ROdin minimizado ou na bandeja.$(if ($script:GrAtalhoFora) { "`n`nEm uso por outro programa agora: $($script:GrAtalhoFora -join ', ')." })" 'Atalhos do Gravar tela' })
    $btnGrRapido.Add_Click({ Show-GrRapido })
    $chkGrCliques.IsChecked = [bool]$script:GrCfg.Cliques; $chkGrCliques.Add_Click({ $script:GrCfg.Cliques = [bool]$chkGrCliques.IsChecked; Save-GrCfg })
    Set-GrSeg $wpGrFmt @('MP4', 'MKV', 'WebM') ([string]$script:GrCfg.Fmt) 'Fmt'
    $cbGrAlvo.Add_SelectionChanged({ Update-GrPrev })
    $script:GrNivel = New-Object Windows.Threading.DispatcherTimer; $script:GrNivel.Interval = [TimeSpan]::FromMilliseconds(150)
    $script:GrNivel.Add_Tick({
        if ($script:GrPage.Visibility -ne 'Visible') { return }
        try { if (-not $script:GrSomIds) { $e = @([PfNative.Som]::Lista(1) | Where-Object { $_[2] -eq '1' } | Select-Object -First 1); $s = @([PfNative.Som]::Lista(0) | Where-Object { $_[2] -eq '1' } | Select-Object -First 1); $script:GrSomIds = @{ Mic = $(if ($e.Count) { $e[0][0] }); Sis = $(if ($s.Count) { $s[0][0] }) } }
            if ($script:GrSomIds.Mic) { $p = [PfNative.Som]::Pico($script:GrSomIds.Mic); if ($p -ge 0) { $pbGrMicNivel.Value = $p } }
            if ($script:GrSomIds.Sis) { $p = [PfNative.Som]::Pico($script:GrSomIds.Sis); if ($p -ge 0) { $pbGrSisNivel.Value = $p } } } catch {} })
    $script:GrNivel.Start()
    $script:GrTimer = New-Object Windows.Threading.DispatcherTimer; $script:GrTimer.Interval = [TimeSpan]::FromMilliseconds(1000)
    $script:GrTimer.Add_Tick({
        $r = $script:GrRec; if (-not $r) { $script:GrTimer.Stop(); return }
        if ($r.Conta -gt 0) { $r.Conta--; if ($r.Conta -le 0) { Start-GrSegmento } }
        Update-GrBarra })

    $Handlers['GrDisp'] = { param($v)
        $script:GrEnc = $v.Enc; $script:GrFila = [bool]$v.Fila
        $sis = @($v.Mic | Where-Object { $_ -match '(?i)stereo mix|mixagem|virtual-audio-capturer|what u hear|wave out|loopback|cable output' })
        $mic = @($v.Mic | Where-Object { $sis -notcontains $_ })
        $script:GrDisp = @{ Mic = $mic; Cam = @($v.Cam | Where-Object { $_ -notmatch '(?i)screen-capture-recorder|obs virtual' }); Sis = $sis }
        $cbGrMic.Items.Clear(); foreach ($d in $mic) { [void]$cbGrMic.Items.Add($d) }
        $cbGrMic.SelectedItem = if ($mic -contains $script:GrCfg.Mic) { $script:GrCfg.Mic } else { $mic | Select-Object -First 1 }
        $cbGrCam.Items.Clear(); foreach ($d in $script:GrDisp.Cam) { [void]$cbGrCam.Items.Add($d) }
        $cbGrCam.SelectedItem = if ($script:GrDisp.Cam -contains $script:GrCfg.Cam) { $script:GrCfg.Cam } else { $script:GrDisp.Cam | Select-Object -First 1 }
        if (-not $mic.Count) { $chkGrMic.IsChecked = $false; $chkGrMic.IsEnabled = $false; $cbGrMic.IsEnabled = $false }
        if (-not $script:GrDisp.Cam.Count) { $chkGrCam.IsChecked = $false; $chkGrCam.IsEnabled = $false; $cbGrCam.IsEnabled = $false }
        if ($sis.Count) { $tGrSis.Text = "O que toca no computador, pelo dispositivo '$($sis[0])'." ; $chkGrSis.IsEnabled = $true }
        else { $tGrSis.Text = 'Não encontrei como gravar o som do PC. Ative a “Mixagem estéreo” em Configurações de som › Mais configurações de som › Gravação, e reabra esta página.'; $chkGrSis.IsChecked = $false; $chkGrSis.IsEnabled = $false }
        $tGrEnc.Text = if ($script:GrEnc -eq 'libx264') { 'Codifica pelo processador (a placa de vídeo não aceitou gravar).' } else { "Usa a placa de vídeo para gravar sem pesar no PC ($($script:GrEnc))." }
        $tGrEncCurto.Text = switch ($script:GrEnc) { 'h264_nvenc' { 'usa a placa NVIDIA' } 'h264_amf' { 'usa a placa AMD' } 'h264_qsv' { 'usa o vídeo Intel' } default { 'pelo processador' } }
        try { Update-GrRapido } catch {} }
    $Handlers['GrSalvo'] = { param($v)
        if (-not $v.Ok) { Log $v.Msg; if ($v.Destino -eq 'gif') { $tGifStatus.Text = $v.Msg } elseif ($v.Destino -eq 'fig') { $tFigStatus.Text = $v.Msg }; return }
        if ($v.Destino -eq 'video') { Log "Gravação salva: $($v.Out) ($(Fmt $v.Tam))"; Update-GrRecentes; $script:GrUltimo.Video = $v.Out; try { Notify-Acao 'Gravação salva' ([IO.Path]::GetFileName($v.Out) + ' · clique para abrir a pasta') { Show-CvArquivo $script:GrUltimo.Video } } catch {} }
        elseif ($v.Destino -eq 'gif') { Set-GrAba 'gif'; Set-GifFonte 'tela'; Set-GifVideo $v.Out }
        else { Set-GrAba 'fig'; Set-FigFonte 'tela'; Set-FigArquivo $v.Out } }
    $Handlers['GrGifInfo'] = { param($v)
        if (-not $script:GrGifSrc -or $script:GrGifSrc.Arq -ne $v.Arq) { return }
        $script:GrGifSrc.Dur = $v.Dur; $d = [math]::Max(0.5, $v.Dur)
        $slGifIni.Maximum = $d; $slGifFim.Maximum = $d; $slGifIni.Value = 0; $slGifFim.Value = [math]::Min($d, 4); Update-GifTrecho
        if ($v.W) { $tGifFonte.Text = '{0} · {1}×{2} · {3:N1} s' -f [IO.Path]::GetFileName($v.Arq), $v.W, $v.H, $v.Dur } }
    $Handlers['GrFigInfo'] = { param($v)
        if (-not $script:GrFigSrc -or $script:GrFigSrc.Arq -ne $v.Arq) { return }
        $script:GrFigSrc.Dur = $v.Dur; $slFigIni.Maximum = [math]::Max(0, $v.Dur - 0.5); $slFigIni.Value = 0
        $tFigTrecho.Text = 'de {0} até {1}' -f (Fmt-Seg 0), (Fmt-Seg ([math]::Min(6, $v.Dur))) }
    $Handlers['GrGifPronto'] = { param($v)
        $btnGifCriar.IsEnabled = $true
        if ($v.Ok) { $script:GrUltimo.Gif = $v.Out; $btnGifCopiar.IsEnabled = $true; $tGifStatus.Text = "Pronto: $([IO.Path]::GetFileName($v.Out)) · $(Fmt $v.Tam)"; Update-GrRecentes }
        else { $tGifStatus.Text = "Não deu certo: $($v.Msg)" } }
    $Handlers['GrFigPronta'] = { param($v)
        $btnFigCriar.IsEnabled = $true
        if (-not $v.Ok) { $tFigStatus.Text = "Não deu certo: $($v.Msg)"; return }
        $script:GrUltimo.Fig = $v.Out; $btnFigCelular.IsEnabled = [bool]$Sync.Adb; $btnFigCopiar.IsEnabled = $true
        $cabe = $v.Tam -le $v.Limite
        $tFigCheck.Text = ("{0} 512 × 512 em WebP`n{0} {1} (limite {2})`n{0} fundo transparente" -f [char]0x2713, (Fmt $v.Tam), (Fmt $v.Limite))
        if (-not $cabe) { $tFigCheck.Text += "`nFicou acima do limite mesmo na menor qualidade. Use um trecho mais curto." }
        $tFigStatus.Text = "Pronta: $([IO.Path]::GetFileName($v.Out))" + $(if (-not $Sync.Adb) { ' · conecte o celular no ROdin Mobile para enviar direto.' } else { '' })
        try { $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.UriSource = [Uri]$v.Out; $bi.EndInit(); $imgFig.Source = $bi; $tFigVazio.Visibility = 'Collapsed' } catch {}
        Update-GrRecentes }

    # Eventos: geral e vídeo
    $btnGrPasta.Add_Click({ Show-CvArquivo (Get-GrDir '') })
    $btnGrInstalar.Add_Click({ Install-CvMotores @(@('ffmpeg', 'magick') | Where-Object { -not $script:CvT[$_] }) })
    $btnGrMudarPasta.Add_Click({ $p = Pick-CvPasta 'Onde salvar as gravações' $script:GrCfg.Pasta; if ($p) { $script:GrCfg.Pasta = $p; Save-GrCfg; $tGrPasta.Text = $p; Update-GrRecentes; Update-GrResumo } })
    $btnGrAtualizarJanelas.Add_Click({ Update-GrAlvo })
    $btnGrGravar.Add_Click({ Switch-GrGravacao })
    $chkGrMic.IsChecked = [bool]$script:GrCfg.MicOn; $chkGrSis.IsChecked = [bool]$script:GrCfg.SisOn; $chkGrCam.IsChecked = [bool]$script:GrCfg.CamOn; $chkGrMouse.IsChecked = [bool]$script:GrCfg.Mouse
    $chkGrMic.Add_Click({ $script:GrCfg.MicOn = [bool]$chkGrMic.IsChecked; Save-GrCfg; try { Update-GrRapido } catch {} })
    $chkGrSis.Add_Click({ $script:GrCfg.SisOn = [bool]$chkGrSis.IsChecked; Save-GrCfg; try { Update-GrRapido } catch {} })
    $chkGrCam.Add_Click({ $script:GrCfg.CamOn = [bool]$chkGrCam.IsChecked; Save-GrCfg; try { Update-GrRapido } catch {} })
    $chkGrMouse.Add_Click({ $script:GrCfg.Mouse = [bool]$chkGrMouse.IsChecked; Save-GrCfg })
    $cbGrMic.Add_SelectionChanged({ if ($cbGrMic.SelectedItem) { $script:GrCfg.Mic = [string]$cbGrMic.SelectedItem; Save-GrCfg } })
    $cbGrCam.Add_SelectionChanged({ if ($cbGrCam.SelectedItem) { $script:GrCfg.Cam = [string]$cbGrCam.SelectedItem; Save-GrCfg } })
    Set-GrSeg $wpGrConta @('Sem', '3 s', '5 s') $script:GrCfg.Conta 'Conta'
    Set-GrSeg $wpGrQual @('720p', '1080p', 'Original') $script:GrCfg.Qual 'Qual'
    Set-GrSeg $wpGrFps @('30', '60') $script:GrCfg.Fps 'Fps'
    $tGrPasta.Text = $script:GrCfg.Pasta; $tGrSis.Text = 'Procurando...'; $tGrEnc.Text = 'MP4 (H.264).'; $tGrEncCurto.Text = ''
    $Janela.Add_Closing({ try { if ($script:GrRapido) { $script:GrRapido.W.Close() } } catch {} })

    # GIF
    Set-GifFonte ''
    Set-GrSeg $wpGifLarg @('320', '480', '640', 'Original') $script:GrCfg.GifLarg 'GifLarg'
    Set-GrSeg $wpGifFps @('10', '15', '24') $script:GrCfg.GifFps 'GifFps'
    Set-GrSeg $wpGifLoop @('Sem parar', '1 vez', 'Ida e volta') $script:GrCfg.GifLoop 'GifLoop'
    Set-GrSeg $wpGifVel @('0,5×', '1×', '1,5×', '2×') $script:GrCfg.GifVel 'GifVel'
    Set-GrSeg $wpGifFmt @('GIF', 'WebP animado', 'MP4 curto') $script:GrCfg.GifFmt 'GifFmt'
    $slGifIni.Add_ValueChanged({ Update-GifTrecho; try { $meGif.Position = [TimeSpan]::FromSeconds($slGifIni.Value) } catch {} })
    $slGifFim.Add_ValueChanged({ Update-GifTrecho })
    $script:GrLoop = New-Object Windows.Threading.DispatcherTimer; $script:GrLoop.Interval = [TimeSpan]::FromMilliseconds(150)
    $script:GrLoop.Add_Tick({ if ($gdGrGif.IsVisible -and $script:GrGifSrc -and $script:GrGifSrc.Tipo -eq 'video') { try { if ($meGif.Position.TotalSeconds -ge $slGifFim.Value -or $meGif.Position.TotalSeconds -lt $slGifIni.Value - 0.3) { $meGif.Position = [TimeSpan]::FromSeconds($slGifIni.Value); $meGif.Play() } } catch {} } })
    $script:GrLoop.Start()
    $btnGifCriar.Add_Click({ Start-GifCriar })
    $btnGifCopiar.Add_Click({ if ($script:GrUltimo.Gif) { $c = New-Object System.Collections.Specialized.StringCollection; [void]$c.Add($script:GrUltimo.Gif); [Windows.Clipboard]::SetFileDropList($c); $tGifStatus.Text = 'Copiado. Cole no WhatsApp Web, Discord ou e-mail com Ctrl+V.' } })

    # Figurinha
    Set-FigFonte ''
    Set-GrSeg $wpFigForma @('Recorte', 'Quadrado', 'Redondo') $script:GrCfg.FigForma 'FigForma'
    $chkFigBorda.IsChecked = [bool]$script:GrCfg.FigBorda; $chkFigBorda.Add_Click({ $script:GrCfg.FigBorda = [bool]$chkFigBorda.IsChecked; Save-GrCfg })
    $btnFigArquivo.Add_Click({ Pick-FigFonte 'img' })
    $btnFigColar.Add_Click({ if (-not (Paste-FigImagem)) { $tFigStatus.Text = 'Não há imagem copiada. Copie uma imagem (ou um arquivo no Explorer) e tente de novo.' } })
    $slFigIni.Add_ValueChanged({ if ($script:GrFigSrc) { $tFigTrecho.Text = 'de {0} até {1}' -f (Fmt-Seg $slFigIni.Value), (Fmt-Seg ([math]::Min($script:GrFigSrc.Dur, $slFigIni.Value + 6))) } })
    $btnFigCriar.Add_Click({ Start-FigCriar })
    $btnFigCelular.Add_Click({ if ($script:GrUltimo.Fig -and $Sync.Adb) { Start-Task 'Enviar figurinha para o celular' $script:GrJobCelular @{ Adb = $Sync.Adb; Arq = $script:GrUltimo.Fig } } })
    $btnFigCopiar.Add_Click({ if ($script:GrUltimo.Fig) { $c = New-Object System.Collections.Specialized.StringCollection; [void]$c.Add($script:GrUltimo.Fig); [Windows.Clipboard]::SetFileDropList($c); $tFigStatus.Text = 'Copiada. No WhatsApp Web, abra a conversa e aperte Ctrl+V.' } })

    $Janela.Add_PreviewKeyDown({ param($s, $e)
        if (-not $script:GrPage.IsVisible -or $script:GrAba -ne 'fig' -or $e.Key -ne 'V' -or ([int]([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control)) -eq 0) { return }
        if ([Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox]) { return }
        if (Paste-FigImagem) { $e.Handled = $true } })
    $Janela.Add_SourceInitialized({ Register-GrAtalhos })
    if ((New-Object Windows.Interop.WindowInteropHelper $Janela).Handle -ne [IntPtr]::Zero) { Register-GrAtalhos }
    $Janela.Add_Closing({ if ($script:GrRec) { Stop-GrGravacao $false } })

    Update-GrAlvo
    Set-GrAba 'video'
    Update-GrRecentes
    $root
}

$script:MedT = @("$env:MEDPAGS" -split "`r?`n" | Where-Object { $_.Trim() }); $script:MedI = -1; $script:MedDir = 'C:\fotos'
function Save-MedFoto($el, $nome) {
    try { $w=[int][math]::Ceiling($el.ActualWidth); $h=[int][math]::Ceiling($el.ActualHeight); if ($w -lt 5 -or $h -lt 5) { return }
        $vb=New-Object Windows.Media.VisualBrush $el; $vb.Stretch='None'; $vb.AlignmentX='Left'; $vb.AlignmentY='Top'; $dv=New-Object Windows.Media.DrawingVisual; $dc=$dv.RenderOpen(); $dc.DrawRectangle((Brush '#0C1D25'),$null,(New-Object Windows.Rect 0,0,$w,$h)); $dc.DrawRectangle($vb,$null,(New-Object Windows.Rect 0,0,$w,$h)); $dc.Close()
        $rt=New-Object Windows.Media.Imaging.RenderTargetBitmap $w,$h,96,96,([Windows.Media.PixelFormats]::Pbgra32); $rt.Render($dv)
        $en=New-Object Windows.Media.Imaging.PngBitmapEncoder; $en.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rt)); $fs=[IO.File]::Create("$($script:MedDir)\$nome.png"); $en.Save($fs); $fs.Close()
    } catch { "foto $nome : $_" | Add-Content "$($script:MedDir)\medidas-$env:MEDSUF.txt" -Encoding UTF8 }
}
function Foto-Tela($n) { Add-Type -AssemblyName System.Drawing,System.Windows.Forms; $b=New-Object Drawing.Bitmap ([int]$win.Width),([int]$win.Height); [Drawing.Graphics]::FromImage($b).CopyFromScreen(0,0,0,0,$b.Size); $b.Save("C:\fotos\$n.png") }
function Diz($m) { $m | Add-Content "C:\fotos\medidas-$env:MEDSUF.txt" -Encoding UTF8 }
$script:MedTm = New-Object Windows.Threading.DispatcherTimer; $script:MedTm.Interval = [TimeSpan]::FromSeconds(8)
$script:MedTm.Add_Tick({
    $script:MedTm.Stop()
    try {
        if ($script:MedI -lt 0) { $d=$env:MEDTAM -split 'x'; $win.WindowState='Normal'; $win.Left=0; $win.Top=0; $win.Width=[int]$d[0]; $win.Height=[int]$d[1] }
        else {
            $ln = $script:MedT[$script:MedI] -split ';', 4; $nome=$ln[0]
            $pg = @($Pages.Children | Where-Object { $_.Visibility -eq 'Visible' })[0]
            $fila = New-Object System.Collections.Queue; $fila.Enqueue($pg); $sv = $null
            while ($fila.Count -and -not $sv) { $n=$fila.Dequeue(); if ($n -is [Windows.Controls.ScrollViewer]) { $sv=$n; break }; foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($n)) { if ($c -is [Windows.UIElement] -and $c.Visibility -eq 'Visible') { $fila.Enqueue($c) } } }
            if ($sv) {
                ('{0,-24} {1,-12} conteudo {2,5:N0} tela {3,5:N0} = {4:N2} telas' -f $nome, $pg.Name, $sv.ExtentHeight, $sv.ViewportHeight, ($sv.ExtentHeight/$sv.ViewportHeight)) | Add-Content "$($script:MedDir)\medidas-$env:MEDSUF.txt" -Encoding UTF8
                Save-MedFoto $win.Content "$nome$(if ($env:MEDTAM -notlike '1300*') { '-p' })$(if ($env:MEDSUF -like '*c') { '-c' })"
            } else { "$nome $($pg.Name) sem ScrollViewer" | Add-Content "$($script:MedDir)\medidas-$env:MEDSUF.txt" -Encoding UTF8 }
        }
    } catch { "ERRO $($script:MedI): $_" | Add-Content "$($script:MedDir)\medidas-$env:MEDSUF.txt" -Encoding UTF8 }
    $script:MedI++
    if ($script:MedI -ge $script:MedT.Count) { Save-MedFoto $win.Content "janela-$env:MEDSUF"; 'x' | Set-Content "$($script:MedDir)\fim.txt"; return }
    $ln = $script:MedT[$script:MedI] -split ';', 4
    try { Go-Page $ln[1]; if ($ln[3]) { . ([scriptblock]::Create($ln[3])) } } catch { "ERRO abrir $($ln[0]): $_" | Add-Content "$($script:MedDir)\medidas-$env:MEDSUF.txt" -Encoding UTF8 }
    $script:MedTm.Interval = [TimeSpan]::FromSeconds([int]$ln[2]); $script:MedTm.Start()
})
$script:MedTm.Start()

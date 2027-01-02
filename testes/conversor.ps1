# Converter e Documentos: cada formato que a página oferece é gerado de verdade, pela própria tela, com os programas de verdade.
#   precisa de FFmpeg (baixa o mesmo do ROdin), ImageMagick, LibreOffice, Ghostscript e qpdf instalados. No GitHub roda num trabalho só dele.
param([string]$So = '')
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; $raiz = Split-Path $PSScriptRoot; $falhas = 0
function Ok($c, $t) { if ($c) { "ok  $t" | Out-Host } else { $script:falhas++; "FALHA  $t" | Out-Host } }
. (Join-Path $PSScriptRoot 'comum/ler-odin.ps1'); $txt = Get-TextoOdin $raiz
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
$t = Join-Path $env:TEMP "rodin-conv-$PID"; New-Item -ItemType Directory $t, "$t\in" | Out-Null

# o resto do ROdin, no mínimo que as páginas precisam
$script:Logs = New-Object Collections.ArrayList; function Log($m) { [void]$script:Logs.Add("$m") }
function Show-Aviso($m, $x) { Log "aviso: $m" }; function Confirm { $false }; function Notify-Acao { }; function Init-Torrent { }; function Init-Navegador { }; function Update-NavCabecalho { }; function Update-NavFila { }; function Get-TorPasta { 'C:\' }; function Open-TorAba { }
function Brush([string]$h) { (New-Object Windows.Media.BrushConverter).ConvertFromString($h) }; function Fmt($n) { "$n B" }
function Get-MotorSeguro($p, $n) { $p }; function Get-MotorOficial($c) { if ($c -eq 'ffmpeg') { $script:Ff } }
$AccentHex = '#60CDFF'; $AccentSel = '#2660CDFF'; $Handlers = @{}; $Sync = @{}; $script:OdinCfgDir = Join-Path $t 'cfg'; $OdinDir = $raiz
function Send($k, $v) { & $Handlers[$k] $v }
function Start-Task($n, $c, $Arg) { $ErrorActionPreference = 'Continue'; . ([scriptblock]::Create($c.ToString())) }
. ([scriptblock]::Create([regex]::Match($txt, '(?s)function Set-NomesXaml.*?\r?\n\}').Value))
. (Join-Path $raiz 'modulos\Conversor.ps1')
$win = New-Object Windows.Window
foreach ($k in 'Ghost', 'IconBtn') { $win.Resources.Add($k, (New-Object Windows.Style([Windows.Controls.Button]))) }; $win.Resources.Add('Card', (New-Object Windows.Style([Windows.Controls.Border]))); $win.Resources.Add('Icons', (New-Object Windows.Media.FontFamily('Segoe MDL2 Assets')))
$gd = New-Object Windows.Controls.Grid; $win.Content = $gd; [void](Init-Conversor $win $gd)
$script:CvCfg.PastaConv = Join-Path $t 'saida'

'== Páginas e formatos'
foreach ($k in $script:CvTipos.Keys) {
    $ti = $script:CvTipos[$k]; $ex = @($ti.Ext -split ' '); Ok ($ex.Count -eq @($ex | Select-Object -Unique).Count) "$k`: sem extensão repetida"
    $grupos = @($script:CvGrupos[$ti.Fam] | ForEach-Object { $_[1] -split ' ' }); $fora = @($ti.Saidas -split ' ' | Where-Object { -not $script:CvFmtInfo[$_] -or $grupos -notcontains $_ })
    Ok (-not $fora.Count) "$k`: todo formato aparece na página $($fora -join ' ')"
}
foreach ($m in $script:CvGrupos.midia) { foreach ($f in $m[1] -split ' ') { $tp = @{ 'Vídeo' = 'video'; 'Áudio' = 'audio'; 'Imagem' = 'imagem' }[$m[0]]; if ($tp -ne 'imagem' -and -not @(Get-CvArgs 'ffmpeg' $f).Count) { Ok $false "$f sem ajustes do FFmpeg" } } }
$vis = { param($e) $e.Visibility -eq 'Visible' }
Set-CvTab 'conv'; Ok ((& $vis $spCvConv) -and -not (& $vis $bdCvDocModo) -and $wpCvFmt.Children.Count -eq @($script:CvGrupos.midia[0][1] -split ' ').Count) 'Converter: mostra os formatos de vídeo'
foreach ($a in 'Áudio', 'Imagem') { $b = @($spCvFmtAbas.Children | Where-Object { $_.Tag -eq $a })[0]; $b.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent))); Ok (@($wpCvFmt.Children | Where-Object { $_.Tag -eq @{ 'Áudio' = 'MP3'; 'Imagem' = 'PNG' }[$a] }).Count -eq 1) "aba $a" }
Set-CvTab 'pdf'; Ok ((& $vis $spCvConv) -and (& $vis $bdCvDocModo) -and -not (& $vis $spCvPdf) -and $spCvFmtAbas.Children.Count -eq 4 -and $wpCvFmt.Children.Count -eq 9) 'Documentos: abre no conversor'
$btnCvDocFerr.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent))); Ok ((& $vis $spCvPdf) -and -not (& $vis $spCvConv)) 'Documentos: Ferramentas de PDF'
Show-PdfTool 'juntar'; Ok ((& $vis $bdPdfTool) -and -not (& $vis $spPdfGrupos)) 'abre uma ferramenta'; Show-PdfTool ''; $script:CvDocModo = 'conv'

'== Programas'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; $zip = Join-Path $t 'f.zip'
for ($i = 1; $i -le 3; $i++) { try { Invoke-WebRequest -UseBasicParsing 'https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl-shared.zip' -OutFile $zip; break } catch { if ($i -eq 3) { throw } } }
Expand-Archive $zip (Join-Path $t 'ff'); $script:Ff = @(Get-ChildItem (Join-Path $t 'ff') -Recurse -Filter ffmpeg.exe)[0].FullName
Check-CvMotores; foreach ($m in 'ffmpeg', 'magick', 'soffice', 'gs', 'qpdf') { Ok $script:CvT[$m] "$m`: $($script:CvT[$m])" }
if ($falhas) { exit 1 }
$ff = $script:CvT.ffmpeg; $mg = $script:CvT.magick; $in = "$t\in"; $ErrorActionPreference = 'Continue'

'== Arquivos de exemplo'
& $ff -hide_banner -loglevel error -f lavfi -i 'testsrc2=s=641x361:r=12:d=1.5' -f lavfi -i 'sine=440:d=1.5' -c:v libsvtav1 -crf 50 -c:a aac "$in\vídeo teste.mp4"
& $ff -hide_banner -loglevel error -f lavfi -i 'sine=440:d=1.5' "$in\som.wav"
& $ff -hide_banner -loglevel error -f lavfi -i 'testsrc2=s=120x80:r=5:d=1' "$in\anima.gif"
& $mg -size 300x200 gradient:red-blue "$in\foto 50%.png"
[IO.File]::WriteAllText("$in\página.html", '<html><head><meta charset="utf-8"></head><body><h1>Título da ação</h1><p>Olá, coração. Canela</p><p style="page-break-before:always">Página dois</p></body></html>', (New-Object Text.UTF8Encoding $false))
[IO.File]::WriteAllText("$in\lista.csv", "Nome;Cidade`r`nJoão;São Paulo`r`nAção, com vírgula;Belém`r`nCanela;Recife`r`n", [Text.Encoding]::GetEncoding(1252))

# passa um arquivo pela tela e devolve o que saiu
function Converter([string]$arq, [string]$fmt, [string]$aba) {
    Set-CvTab $aba; foreach ($f in @($script:CvFila)) { $f.Estado = 'ok'; Remove-CvItem $f.Id }
    Add-CvArquivos @($arq); $f = @($script:CvFila)[-1]; if (-not $f) { return @{ Estado = 'não entrou na fila' } }
    $f.Combo.SelectedItem = $fmt; if ([string]$f.Combo.SelectedItem -ne $fmt) { return @{ Estado = 'formato não oferecido' } }
    Start-CvConversao; @{ Estado = $f.Estado; Out = $f.Out; Msg = $f.Row.Status.Text }
}
function Duracao($a) { $d = & $script:CvT.ffprobe -v error -show_entries format=duration -of csv=p=0 $a 2>$null | Select-Object -First 1; $n = 0.0; [void][double]::TryParse("$d", 'Any', [Globalization.CultureInfo]::InvariantCulture, [ref]$n); $n }
function Testar([string]$arq, [string]$aba, [string]$tipo, [scriptblock]$prova, [string[]]$pula = @()) {
    $ext = [IO.Path]::GetExtension($arq).TrimStart('.').ToLower()
    foreach ($fmt in Get-CvSaidas $tipo $ext) {
        if ($fmt -in $pula) { continue }
        $r = Converter $arq $fmt $aba; $bom = $r.Estado -eq 'ok'; $nota = ''
        if ($bom) { $nota = & $prova $r.Out $fmt; $bom = -not $nota }
        Ok $bom ("{0} -> {1}{2}" -f [IO.Path]::GetFileName($arq), $fmt, $(if (-not $bom) { ": $($r.Estado) $($r.Msg) $nota" }))
    }
}
$midia = { param($o, $f) if ($f -in 'WEBP') { if (@(& $mg identify $o 2>$null).Count -lt 2) { 'sem animação' } } elseif ((Duracao $o) -lt 1 -and $f -ne 'AAC') { "duração $(Duracao $o)" } }
$img = { param($o, $f) if ($f -in 'MP4', 'WEBM') { if ((Duracao $o) -lt 0.5) { 'duração' } } elseif (-not "$(@(& $mg identify $o 2>&1)[0])".Contains('x')) { "não abre: $(@(& $mg identify $o 2>&1)[0])" } }
# a palavra "Canela" tem de estar dentro do arquivo gerado: um arquivo que abre vazio também é falha
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Achar-Texto($o, $f) {
    if ($f -in 'PDF', 'PDF-A') { $s = "$t\prova.txt"; & $script:CvT.gs -dNOPAUSE -dBATCH -dQUIET -sDEVICE=txtwrite "-sOutputFile=$s" $o 2>&1 | Out-Null; return [IO.File]::ReadAllText($s) -match 'Canela' }
    $b = [IO.File]::ReadAllBytes($o)
    if ($b[0] -eq 0x50 -and $b[1] -eq 0x4B) {
        $z = [IO.Compression.ZipFile]::OpenRead($o); try { foreach ($e in $z.Entries) { if ($e.Name -match '\.(xml|xhtml|html)$') { $rd = New-Object IO.StreamReader $e.Open(); $x = $rd.ReadToEnd(); $rd.Close(); if (($x -replace '<[^>]+>', '') -match 'Canela') { return $true } } } } finally { $z.Dispose() }; return $false
    }
    [Text.Encoding]::GetEncoding(1252).GetString($b) -match 'Canela' -or [Text.Encoding]::Unicode.GetString($b) -match 'Canela' -or [Text.Encoding]::Unicode.GetString($b, 1, $b.Length - 1) -match 'Canela'
}
$doc = { param($o, $f)
    if ($f -in 'JPG', 'PNG', 'TIFF') { $a = if (Test-Path $o -PathType Container) { @(Get-ChildItem $o)[0].FullName } else { $o }; if ("$(& $mg $a -colorspace gray -format '%[fx:standard_deviation>0.001]' info: 2>&1)" -notmatch '^1') { 'imagem vazia' } }
    elseif (-not (Achar-Texto $o $f)) { 'sem o texto' }
    elseif ($f -in 'TXT', 'CSV', 'TSV', 'HTML' -and [IO.File]::ReadAllText($o) -notmatch 'ação|João|&atilde;|&ccedil;') { 'acentos errados' } }
$foto = { param($o, $f) '' }

if (-not $So -or $So -eq 'midia') {
    '== Converter'; Testar "$in\vídeo teste.mp4" 'conv' 'video' $midia; Testar "$in\som.wav" 'conv' 'audio' $midia; Testar "$in\foto 50%.png" 'conv' 'imagem' $img; Testar "$in\anima.gif" 'conv' 'imagem' $img
    $r = Converter "$in\vídeo teste.mp4" 'MP4-720P' 'conv'; $c = "$(& $script:CvT.ffprobe -v error -select_streams v -show_entries stream=codec_name,profile,width,height -of csv=p=0 $r.Out)"; Ok ($c -match '^h264,Main,\d+,\d+$') "multimídia do carro: $c"
    # formatos que o ROdin gera também entram
    foreach ($e in 'heic', 'jxl', 'psd', 'tga', 'avif', 'dds') { $a = @(Get-ChildItem $script:CvCfg.PastaConv -Filter "foto*.$e")[0]; $r = Converter $a.FullName 'JPG' 'conv'; Ok ($r.Estado -eq 'ok') "$e -> JPG $($r.Msg)" }
}
if (-not $So -or $So -eq 'doc') {
    '== Documentos'
    Testar "$in\página.html" 'pdf' 'texto' $doc
    $pa = $script:CvCfg.PastaConv
    $docx = "$pa\página.docx"; Testar $docx 'pdf' 'texto' $doc; Ok (@(Get-ChildItem "$pa\página (jpg)" -EA SilentlyContinue).Count -eq 2) 'duas páginas viram duas imagens numa pasta'
    Testar "$in\lista.csv" 'pdf' 'planilha' $doc
    Testar "$pa\lista.xlsx" 'pdf' 'planilha' $doc; $x = @(Get-ChildItem $pa -Filter '*.csv')[0]; $c = [IO.File]::ReadAllText($x.FullName); Ok ($c -match 'Ação, com vírgula' -and @(($c -split "`n")[1].ToCharArray() | Where-Object { $_ -in ';', ',' }).Count -eq 1) 'CSV em português: separador e acentos certos'
    Testar "$pa\página.pdf" 'pdf' 'pdf' $doc
    Testar "$pa\página.pptx" 'pdf' 'slides' $doc
    & $script:CvT.soffice --headless "-env:UserInstallation=file:///$($t -replace '\\', '/')/perfil" --infilter=draw_pdf_import --convert-to odg --outdir $in "$pa\página.pdf" 2>&1 | Out-Null; Testar "$in\página.odg" 'pdf' 'desenho' $doc
    Testar "$in\foto 50%.png" 'pdf' 'foto' $foto
    # PDF só com imagem não tem texto para tirar
    $r = Converter @(Get-ChildItem $pa -Filter 'foto*.pdf')[0].FullName 'TXT' 'pdf'; Ok ($r.Estado -eq 'erro' -and $r.Msg -match 'OCR') "PDF escaneado para TXT: avisa ($($r.Msg))"

    '== Ferramentas de PDF'
    Set-CvTab 'pdf'; $pdf = "$pa\página.pdf"
    foreach ($id in 'juntar', 'dividir', 'remover', 'girar', 'comprimir', 'img2pdf', 'marca', 'numerar', 'proteger') {
        Show-PdfTool $id; Add-PdfArquivos $(if ($id -eq 'img2pdf') { "$in\foto 50%.png" } else { @($pdf, $pdf) }); if ($id -eq 'remover') { $tbPdfPaginas.Text = '2' }; if ($id -eq 'proteger') { $pbPdfSenha.Password = 'abc' }
        Start-PdfTool; Ok ($tPdfStatus.Text -match '^Pronto' -and $tPdfStatus.Text -notmatch 'Erro') "$id $(if ($tPdfStatus.Text -notmatch '^Pronto' -or $tPdfStatus.Text -match 'Erro') { $tPdfStatus.Text })"
    }
    Show-PdfTool ''

    '== Cada arquivo na sua página'
    foreach ($f in @($script:CvFila)) { $f.Estado = 'ok'; Remove-CvItem $f.Id }
    Set-CvTab 'conv'; Add-CvArquivos @("$in\som.wav", $docx); Ok ($script:CvTab -eq 'conv' -and @($script:CvFila | Where-Object { $_.Row.Border.Visibility -eq 'Visible' }).Count -eq 1) 'documento no meio de mídias: fica na fila de Documentos'
    Set-CvTab 'pdf'; $v = @($script:CvFila | Where-Object { $_.Row.Border.Visibility -eq 'Visible' }); Ok ($v.Count -eq 1 -and $v[0].Tipo -eq 'texto') 'e aparece lá'
    Add-CvArquivos @("$in\vídeo teste.mp4"); Ok ($script:CvTab -eq 'conv') 'só vídeo em Documentos: abre o Converter'
    Set-CvFmt 'MP3'; Ok (@($script:CvFila | Where-Object { $_.Fam -eq 'midia' -and $_.Combo.SelectedItem -eq 'MP3' }).Count -eq 2 -and @($script:CvFila | Where-Object { $_.Tipo -eq 'texto' })[0].Combo.SelectedItem -eq 'PDF') 'escolher MP3 vale para vídeo e áudio, e não mexe nos documentos'
}
Remove-Item $t -Recurse -Force -EA SilentlyContinue
if ($falhas) { "$falhas falha(s)" | Out-Host; exit 1 }; 'Conversores: tudo certo.' | Out-Host

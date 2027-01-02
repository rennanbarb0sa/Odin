# =================================================================
#  CONVERSOR DO ODIN
#  Converter arquivos, ferramentas de PDF e baixar vídeos de redes sociais.
#  Funciona de dois jeitos, com a mesma tela:
#    - como página do ROdin (Odin.ps1 chama Init-Conversor)
#    - pelo menu "Enviar para" do Explorer, que abre o ROdin na página Converter com os arquivos na fila
#  Tudo roda no PC, offline, com programas gratuitos instalados pelo winget ("motores").
# =================================================================

$script:CvMotores = [ordered]@{
    ffmpeg  = @{ Nome = 'FFmpeg';      Id = 'Gyan.FFmpeg';                       Exe = 'ffmpeg.exe';   Para = 'vídeo, áudio e downloads' }
    magick  = @{ Nome = 'ImageMagick'; Id = 'ImageMagick.ImageMagick';           Exe = 'magick.exe';   Para = 'imagens' }
    soffice = @{ Nome = 'LibreOffice'; Id = 'TheDocumentFoundation.LibreOffice'; Exe = 'soffice.com';  Para = 'Word, Excel e PowerPoint' }
    qpdf    = @{ Nome = 'qpdf';        Id = 'QPDF.QPDF';                         Exe = 'qpdf.exe';     Para = 'juntar, dividir, girar e proteger PDF' }
    gs      = @{ Nome = 'Ghostscript'; Id = 'ArtifexSoftware.GhostScript';       Exe = 'gswin64c.exe'; Para = 'páginas em imagem, PDF em texto e comprimir PDF' }
    ytdlp   = @{ Nome = 'yt-dlp';      Id = 'yt-dlp.yt-dlp';                     Exe = 'yt-dlp.exe';   Para = 'baixar vídeos' }
    tess    = @{ Nome = 'Tesseract';   Id = 'UB-Mannheim.TesseractOCR';          Exe = 'tesseract.exe'; Para = 'OCR (deixar PDF escaneado pesquisável)'; Opcional = $true }
    aria2   = @{ Nome = 'aria2';       Id = 'aria2.aria2';                       Exe = 'aria2c.exe';   Para = 'Modo turbo (várias conexões por download) e torrents'; Opcional = $true }
}

# Tipos de arquivo: extensões aceitas e formatos de saída (o primeiro é o padrão). Fam diz em que página o arquivo entra: midia = Converter, doc = Documentos.
# O formato é EXTENSÃO ou EXTENSÃO-VARIAÇÃO (MP4-720P): a variação vai para o nome do arquivo.
$script:CvAudioSai = 'MP3 M4A AAC WAV FLAC OGG OPUS WMA AC3 AIFF MP2 MKA AMR M4A-ALAC M4R M4B'
$script:CvTipos = [ordered]@{
    video    = @{ Fam = 'midia'; Nome = 'vídeo';    Cor = '#4FA3E0'; Ext = 'mp4 mkv mov avi webm wmv flv m4v 3gp 3g2 mts m2ts ts mpg mpeg m2v vob asf divx f4v mxf ogv rm rmvb dv'; Saidas = "MP4 MP4-720P MP4-MENOR MP4-H265 MP4-AV1 MKV MOV MOV-PRORES WEBM AVI WMV M4V MPG VOB TS M2TS FLV 3GP OGV GIF WEBP $($script:CvAudioSai)" }
    audio    = @{ Fam = 'midia'; Nome = 'áudio';    Cor = '#A97BE8'; Ext = 'mp3 wav m4a aac ogg oga opus flac wma amr aiff aif ac3 dts mka mp2 m4b m4r caf ape wv au spx'; Saidas = $script:CvAudioSai }
    imagem   = @{ Fam = 'midia'; Nome = 'imagem';   Cor = '#3FAE7C'; Ext = 'jpg jpeg jfif png webp heic heif avif jxl bmp gif tif tiff ico svg psd tga jp2 dds exr hdr pcx ppm dng cr2 cr3 nef arw orf rw2 raf pef'; Saidas = 'JPG JPG-MENOR PNG WEBP AVIF HEIC JXL TIFF BMP GIF ICO PSD TGA JP2 DDS EXR PCX PPM' }
    texto    = @{ Fam = 'doc';   Nome = 'texto';    Cor = '#4F8FE0'; Ext = 'doc docx docm dot dotx odt ott fodt rtf txt html htm wps'; Saidas = 'PDF PDF-A DOCX DOC ODT RTF TXT HTML EPUB JPG PNG TIFF' }
    planilha = @{ Fam = 'doc';   Nome = 'planilha'; Cor = '#3FAE7C'; Ext = 'xls xlsx xlsm xlsb ods fods csv tsv'; Saidas = 'PDF PDF-A XLSX XLS ODS CSV TSV HTML JPG PNG TIFF' }
    slides   = @{ Fam = 'doc';   Nome = 'slides';   Cor = '#E08A4F'; Ext = 'ppt pptx pptm pps ppsx odp'; Saidas = 'PDF PDF-A PPTX PPT PPSX ODP JPG PNG TIFF' }
    desenho  = @{ Fam = 'doc';   Nome = 'desenho';  Cor = '#A97BE8'; Ext = 'odg vsd vsdx pub'; Saidas = 'PDF JPG PNG TIFF' }
    pdf      = @{ Fam = 'doc';   Nome = 'PDF';      Cor = '#DB5C5C'; Ext = 'pdf'; Saidas = 'DOCX DOC ODT RTF TXT HTML EPUB PPTX PPT ODP JPG PNG TIFF' }
    foto     = @{ Fam = 'doc';   Nome = 'imagem';   Cor = '#3FAE7C'; Ext = 'jpg jpeg jfif png webp heic heif avif bmp gif tif tiff'; Saidas = 'PDF' }
}
# Formatos mostrados em cada página: uma aba por grupo
$script:CvGrupos = @{
    midia = @(@('Vídeo', 'MP4 MP4-720P MP4-MENOR MP4-H265 MP4-AV1 MKV MOV MOV-PRORES WEBM AVI WMV M4V MPG VOB TS M2TS FLV 3GP OGV GIF WEBP'), @('Áudio', $script:CvAudioSai), @('Imagem', $script:CvTipos.imagem.Saidas))
    doc   = @(@('Documento', 'PDF PDF-A DOCX DOC ODT RTF TXT HTML EPUB'), @('Planilha', 'XLSX XLS ODS CSV TSV'), @('Apresentação', 'PPTX PPT PPSX ODP'), @('Imagem', 'JPG PNG TIFF'))
}
# Nome na tela (quando não é o próprio código) e para que serve
$script:CvFmtInfo = @{
    'MP4' = @('', 'Toca em quase tudo'); 'MP4-720P' = @('MP4 720p', 'Multimídia do carro'); 'MP4-MENOR' = @('MP4 menor', 'Leve para enviar'); 'MP4-H265' = @('MP4 H.265', 'Metade do tamanho'); 'MP4-AV1' = @('MP4 AV1', 'O mais compacto')
    'MKV' = @('', 'Filmes e legendas'); 'MOV' = @('', 'Apple e QuickTime'); 'MOV-PRORES' = @('MOV ProRes', 'Edição profissional'); 'WEBM' = @('', 'Sites e navegador'); 'AVI' = @('', 'DVD e TV antigos'); 'WMV' = @('', 'Windows antigo')
    'M4V' = @('', 'iPhone e iPad'); 'MPG' = @('', 'MPEG-2'); 'VOB' = @('', 'Padrão do DVD'); 'TS' = @('', 'TV digital'); 'M2TS' = @('', 'Blu-ray e AVCHD'); 'FLV' = @('', 'Flash antigo'); '3GP' = @('', 'Celular antigo'); 'OGV' = @('', 'Vídeo livre')
    'GIF' = @('', 'Animação simples'); 'WEBP' = @('', 'Leve, para sites')
    'MP3' = @('', 'Toca em tudo'); 'M4A' = @('', 'Apple e celular'); 'AAC' = @('', 'Som puro em AAC'); 'WAV' = @('', 'Sem compressão'); 'FLAC' = @('', 'Sem perda, menor'); 'OGG' = @('', 'Jogos e livre'); 'OPUS' = @('', 'O mais compacto')
    'WMA' = @('', 'Windows antigo'); 'AC3' = @('', 'Home theater'); 'AIFF' = @('', 'Edição no Mac'); 'MP2' = @('', 'Rádio e TV'); 'MKA' = @('', 'Áudio Matroska'); 'AMR' = @('', 'Gravação de voz'); 'M4A-ALAC' = @('ALAC', 'Sem perda, Apple'); 'M4R' = @('', 'Toque de iPhone'); 'M4B' = @('', 'Audiolivro')
    'JPG' = @('', 'Abre em tudo'); 'JPG-MENOR' = @('JPG menor', 'Leve para enviar'); 'PNG' = @('', 'Fundo transparente'); 'AVIF' = @('', 'Novo e compacto'); 'HEIC' = @('', 'Fotos do iPhone'); 'JXL' = @('', 'JPEG XL'); 'TIFF' = @('', 'Impressão')
    'BMP' = @('', 'Sem compressão'); 'ICO' = @('', 'Ícone do Windows'); 'PSD' = @('', 'Photoshop'); 'TGA' = @('', 'Jogos e 3D'); 'JP2' = @('', 'JPEG 2000'); 'DDS' = @('', 'Textura de jogo'); 'EXR' = @('', 'HDR e 3D'); 'PCX' = @('', 'Paint antigo'); 'PPM' = @('', 'Uso técnico')
    'PDF' = @('', 'Abre igual em tudo'); 'PDF-A' = @('PDF/A', 'Para arquivar'); 'DOCX' = @('', 'Word'); 'DOC' = @('', 'Word antigo'); 'ODT' = @('', 'LibreOffice'); 'RTF' = @('', 'Qualquer editor'); 'TXT' = @('', 'Só o texto'); 'HTML' = @('', 'Página da internet'); 'EPUB' = @('', 'Livro digital')
    'XLSX' = @('', 'Excel'); 'XLS' = @('', 'Excel antigo'); 'ODS' = @('', 'LibreOffice'); 'CSV' = @('', 'Uma por aba'); 'TSV' = @('', 'Separado por tab'); 'PPTX' = @('', 'PowerPoint'); 'PPT' = @('', 'PowerPoint antigo'); 'PPSX' = @('', 'Abre apresentando'); 'ODP' = @('', 'LibreOffice')
}
function Get-CvRotulo([string]$fmt) { $i = $script:CvFmtInfo[$fmt]; if ($i -and $i[0]) { $i[0] } else { $fmt } }
# Formatos possíveis para um arquivo
function Get-CvSaidas([string]$tipo, [string]$ext) {
    $s = @($script:CvTipos[$tipo].Saidas -split ' ')
    if ($ext -eq 'gif') { if ($tipo -eq 'imagem') { $s += 'MP4', 'WEBM' } }
    # em vídeo vale refazer no mesmo formato: muitos MP4 vêm em AV1 ou H.265 e não abrem em aparelho antigo
    if ($tipo -eq 'video') { return $s }
    $igual = @{ jpeg = 'jpg'; jfif = 'jpg'; tif = 'tiff'; heif = 'heic'; aif = 'aiff'; htm = 'html' }[$ext]; if (-not $igual) { $igual = $ext }
    @($s | Where-Object { $_.ToLower() -ne $igual })
}
# Como converter: programa, filtros do LibreOffice e saída do Ghostscript
function Get-CvPlano([string]$tipo, [string]$ext, [string]$fmt) {
    if ($tipo -in 'video', 'audio' -or ($ext -eq 'gif' -and $fmt -in 'MP4', 'WEBM')) { return @{ Motor = 'ffmpeg' } }
    if ($tipo -in 'imagem', 'foto') { return @{ Motor = 'magick' } }
    $p = @{ Motor = 'doc'; Sof = $null; In = $null; Gs = $null; Tx = $false }
    $app = @{ texto = 'writer'; planilha = 'calc'; slides = 'impress'; desenho = 'draw'; pdf = 'writer' }[$tipo]
    if ($ext -in 'html', 'htm') { $p.In = 'HTML (StarWriter)' }
    if ($ext -in 'csv', 'tsv') { $p.In = 'csv' }   # separador e acentos são descobertos na hora
    if ($fmt -in 'JPG', 'PNG', 'TIFF' -or ($tipo -eq 'pdf' -and $fmt -eq 'TXT')) {
        $p.Gs = $fmt; if ($tipo -ne 'pdf') { $p.Sof = 'pdf' }; return $p
    }
    # o LibreOffice não leva o texto do PDF para o livro digital (sai vazio): o texto é tirado antes. No HTML, o desenho da página mantém texto e posição.
    if ($tipo -eq 'pdf' -and $fmt -eq 'EPUB') { $p.Tx = $true; $p.In = 'Text (encoded):UTF8'; $p.Sof = 'epub'; return $p }
    if ($tipo -eq 'pdf' -and $fmt -eq 'HTML') { $p.In = 'draw_pdf_import'; $p.Sof = 'xhtml:XHTML Draw File'; return $p }
    if ($tipo -eq 'pdf') { $p.In = if ($fmt -in 'PPTX', 'PPT', 'ODP') { 'impress_pdf_import' } else { 'writer_pdf_import' } }
    $sep = if ((Get-Culture).TextInfo.ListSeparator -eq ';') { 59 } else { 44 }
    $p.Sof = switch ($fmt) {
        'PDF-A' { 'pdf:' + $app + '_pdf_Export:{"SelectPdfVersion":{"type":"long","value":"2"}}' }
        'TXT'   { 'txt:Text (encoded):UTF8' }
        'HTML'  { if ($tipo -eq 'planilha') { 'html:HTML (StarCalc)' } else { 'html:HTML (StarWriter):EmbedImages' } }
        'CSV'   { "csv:Text - txt - csv (StarCalc):$sep,34,76,1,,0,false,true,false,false,false,-1" }
        'TSV'   { 'tsv:Text - txt - csv (StarCalc):9,34,76,1,,0,false,true,false,false,false,-1' }
        'DOCX'  { if ($tipo -eq 'pdf') { 'docx:MS Word 2007 XML' } else { 'docx' } }
        default { $fmt.ToLower() }
    }
    $p
}
function Get-CvPlanoMotores($p) { if ($p.Motor -eq 'doc') { @(@('soffice') * [int][bool]$p.Sof) + @(@('gs') * [int]([bool]$p.Gs -or $p.Tx)) } else { @($p.Motor) } }

$script:PdfTools = @(
    @{ Id = 'juntar';      Nome = 'Juntar PDF';         G = 'E710'; Grupo = 'Organizar';          Ext = 'pdf'; Motor = 'qpdf';    Opt = '';              Desc = 'Une vários PDFs em um só, na ordem da lista.' }
    @{ Id = 'dividir';     Nome = 'Dividir PDF';        G = 'E8C6'; Grupo = 'Organizar';          Ext = 'pdf'; Motor = 'qpdf';    Opt = 'Paginas';       Desc = 'Separa página por página ou extrai só um intervalo.' }
    @{ Id = 'remover';     Nome = 'Remover páginas';    G = 'E74D'; Grupo = 'Organizar';          Ext = 'pdf'; Motor = 'qpdf';    Opt = 'Paginas';       Desc = 'Tira do PDF as páginas que você indicar.' }
    @{ Id = 'girar';       Nome = 'Girar páginas';      G = 'E7AD'; Grupo = 'Organizar';          Ext = 'pdf'; Motor = 'qpdf';    Opt = 'Paginas,Angulo'; Desc = 'Gira todas as páginas ou só algumas.' }
    @{ Id = 'comprimir';   Nome = 'Comprimir PDF';      G = 'E73F'; Grupo = 'Otimizar';           Ext = 'pdf'; Motor = 'gs';      Opt = 'Nivel';         Desc = 'Diminui o tamanho do arquivo.' }
    @{ Id = 'img2pdf';     Nome = 'Imagens para PDF';   G = 'EB9F'; Grupo = 'Organizar';          Ext = 'jpg jpeg jfif png webp heic heif bmp tif tiff'; Motor = 'magick'; Opt = ''; Desc = 'Junta várias imagens em um PDF só, na ordem.' }
    @{ Id = 'marca';       Nome = "Marca d'água";       G = 'E7E6'; Grupo = 'Editar';             Ext = 'pdf'; Motor = 'magick,qpdf'; Opt = 'Texto';    Desc = 'Escreve um texto na diagonal de todas as páginas.' }
    @{ Id = 'numerar';     Nome = 'Numerar páginas';    G = 'E8EF'; Grupo = 'Editar';             Ext = 'pdf'; Motor = 'magick,qpdf'; Opt = 'Posicao'; Desc = 'Coloca o número em cada página, como 3 / 12.' }
    @{ Id = 'ocr';         Nome = 'OCR';                G = 'E8D2'; Grupo = 'Otimizar';           Ext = 'pdf'; Motor = 'gs,tess,qpdf'; Opt = '';      Desc = 'Deixa um PDF escaneado pesquisável e com texto copiável.' }
    @{ Id = 'proteger';    Nome = 'Proteger com senha'; G = 'E72E'; Grupo = 'Segurança';          Ext = 'pdf'; Motor = 'qpdf';    Opt = 'Senha';         Desc = 'Só abre com a senha que você escolher.' }
    @{ Id = 'desbloquear'; Nome = 'Desbloquear PDF';    G = 'E785'; Grupo = 'Segurança';          Ext = 'pdf'; Motor = 'qpdf';    Opt = 'Senha';         Desc = 'Tira a senha de um PDF seu (precisa saber a senha).' }
)

$script:CvFila = New-Object System.Collections.ArrayList
$script:DlFila = New-Object System.Collections.ArrayList
$script:CvT = @{}
$script:CvSeq = 0
$script:CvCfgFile = Join-Path $(if ($script:OdinCfgDir) { $script:OdinCfgDir } else { Join-Path $env:APPDATA 'Odin' }) 'conversor.json'

# ---------------------------------------------------------------- Código que roda em segundo plano (Start-Task)
$script:CvRunner = @'
# o yt-dlp roda como administrador: não lê a configuração nem os plugins da pasta do usuário e só usa o Deno que veio conferido junto
function Get-YtBase([string]$y) { $a = @('--ignore-config'); $d = Join-Path (Split-Path $y) 'deno.exe'; if (Test-Path -LiteralPath $d) { $a += @('--no-plugin-dirs', '--no-js-runtimes', '--js-runtimes', "deno:$d") }; $a }
function Quote-Arg([string]$a) {
    if ($a -eq '') { return '""' }
    if ($a -notmatch '[\s"]') { return $a }
    $r = $a -replace '(\\*)"', '$1$1\"'
    $r = $r -replace '(\\+)$', '$1$1'
    '"' + $r + '"'
}
function New-ArqCookies([string]$Arq, $Lista) {
    # formato que o yt-dlp lê; só administradores e o sistema abrem o arquivo
    $tx = "# Netscape HTTP Cookie File`n"; foreach ($c in $Lista) { $tx += (@("$(if ($c.H) { '#HttpOnly_' })$($c.D)", $(if ($c.D.StartsWith('.')) { 'TRUE' } else { 'FALSE' }), $c.P, $(if ($c.S) { 'TRUE' } else { 'FALSE' }), $c.E, $c.N, $c.V) -join "`t") + "`n" }
    $fs = New-Object Security.AccessControl.FileSecurity; $fs.SetAccessRuleProtection($true, $false); foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') { $fs.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule (New-Object Security.Principal.SecurityIdentifier $sid), 'FullControl', 'Allow')) }
    [IO.File]::WriteAllText($Arq, ''); try { [IO.File]::SetAccessControl($Arq, $fs) } catch {}; [IO.File]::WriteAllText($Arq, $tx, (New-Object Text.UTF8Encoding($false)))
}
function Invoke-Cv([string]$exe, [object[]]$argv, [scriptblock]$onLine, [string]$cancelKey) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = (@($argv | ForEach-Object { Quote-Arg ([string]$_) }) -join ' ')
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
    $psi.StandardErrorEncoding = New-Object Text.UTF8Encoding($false)
    $proc = [Diagnostics.Process]::Start($psi)
    $errT = $proc.StandardError.ReadToEndAsync()
    $lineT = $proc.StandardOutput.ReadLineAsync()
    $cancelado = $false
    while ($true) {
        if ($cancelKey -and $Sync[$cancelKey]) { $cancelado = $true; try { & taskkill.exe /PID $proc.Id /T /F 2>&1 | Out-Null } catch {}; break }
        if ($lineT.Wait(300)) {
            $linha = $lineT.Result
            if ($null -eq $linha) { break }
            if ($onLine) { try { & $onLine $linha } catch {} }
            $lineT = $proc.StandardOutput.ReadLineAsync()
        }
    }
    try { [void]$proc.WaitForExit(15000) } catch {}
    $errTxt = ''; try { if ($errT.Wait(5000)) { $errTxt = $errT.Result } } catch {}
    $saida = -1; try { $saida = $proc.ExitCode } catch {}
    @{ Code = $saida; Err = $errTxt; Cancelado = $cancelado }
}
function Get-Unico([string]$dir, [string]$base, [string]$ext) {
    $base = ($base -replace '[\\/:*?"<>|]', '_').Trim()
    $sfx = if ($ext) { ".$ext" } else { '' }
    $p = Join-Path $dir "$base$sfx"; $i = 1
    while (Test-Path -LiteralPath $p) { $p = Join-Path $dir "$base ($i)$sfx"; $i++ }
    $p
}
function Get-Erro($r) {
    if (-not $r) { return 'falhou' }
    $l = @(($r.Err -split "`r?`n") | Where-Object { $_.Trim() })
    if ($l.Count) { (($l | Select-Object -Last 2) -join ' ').Trim() } else { "código de saída $($r.Code)" }
}
'@

$script:CvJobConv = [scriptblock]::Create($script:CvRunner + @'
$T = $Arg.T
# CSV: descobre o separador pela primeira linha e se os acentos são UTF-8 (76) ou do Windows (1)
function Get-CsvFormato([string]$f) {
    $b = [IO.File]::ReadAllBytes($f); $cod = 76
    try { $t = (New-Object Text.UTF8Encoding $false, $true).GetString($b) } catch { $cod = 1; $t = [Text.Encoding]::GetEncoding(1252).GetString($b) }
    if ($b.Length -ge 2 -and (($b[0] -eq 255 -and $b[1] -eq 254) -or ($b[0] -eq 254 -and $b[1] -eq 255))) { $cod = 65535; $t = [IO.File]::ReadAllText($f) }
    $l = @($t -split "`r?`n" | Where-Object { $_ })[0]; $l = "$l" -replace '"[^"]*"', ''; $sep = 44; $mx = 0
    foreach ($c in 59, 9, 44, 124) { $q = @($l.ToCharArray() | Where-Object { [int]$_ -eq $c }).Count; if ($q -gt $mx) { $mx = $q; $sep = $c } }
    "$sep,34,$cod"
}
foreach ($it in $Arg.Items) {
    if ($Sync[$Arg.Cancela]) { Send 'CvFim' @{ Id = $it.Id; Ok = $false; Msg = 'Cancelado' }; continue }
    $fx = "$($it.Fmt)".Split('-')
    $extOut = if ($it.ExtOut) { $it.ExtOut } else { $fx[0].ToLower() }
    $nomeOut = if ($fx.Count -gt 1) { "$($it.Base)-$($fx[1].ToLower())" } else { $it.Base }; if ($it.Corte) { $nomeOut += '-trecho' }
    $out = Get-Unico $it.Dir $nomeOut $extOut
    $r = $null
    try {
        if ($it.Motor -eq 'ffmpeg') {
            Send 'CvProg' @{ Id = $it.Id; P = 0; T = 'Convertendo...'; Ind = $false }
            $dur = 0.0
            if ($T.ffprobe -and (Test-Path -LiteralPath $T.ffprobe)) {
                try { $d = & $T.ffprobe -v error -show_entries format=duration -of 'default=nw=1:nk=1' $it.In 2>$null | Select-Object -First 1; $dur = [double]::Parse("$d".Trim(), [Globalization.CultureInfo]::InvariantCulture) } catch {}
            }
            if ($dur -le 0) { Send 'CvProg' @{ Id = $it.Id; T = 'Convertendo...'; Ind = $true } }
            $st = @{ P = -1 }
            if ($it.Corte) {
                # corte: -ss antes do -i (rápido) e -t com a duração do trecho
                $dur = [double]$it.Corte.Fim - [double]$it.Corte.Ini
                $argv = @('-hide_banner', '-y', '-nostats', '-progress', 'pipe:1', '-ss', $it.Corte.SIni, '-i', $it.In, '-t', $it.Corte.SDur) + @($it.Args) + @($out)
            } else {
                $argv = @('-hide_banner', '-y', '-nostats', '-progress', 'pipe:1', '-i', $it.In) + @($it.Args) + @($out)
            }
            $r = Invoke-Cv $T.ffmpeg $argv {
                param($l)
                if ($dur -gt 0 -and $l -match '^out_time_(?:us|ms)=(\d+)') {
                    $pc = [int][math]::Min(99, [double]$matches[1] / 1000000 / $dur * 100)
                    if ($pc -ne $st.P) { $st.P = $pc; Send 'CvProg' @{ Id = $it.Id; P = $pc; T = "Convertendo · $pc%" } }
                }
            } $Arg.Cancela
        } elseif ($it.Motor -eq 'magick') {
            Send 'CvProg' @{ Id = $it.Id; T = 'Convertendo...'; Ind = $true }
            $in = $it.In; if ($it.Primeiro) { $in = "$in[0]" }
            $r = Invoke-Cv $T.magick (@($in) + @($it.Args) + @($out)) $null $Arg.Cancela
        } else {
            $tmp = Join-Path $env:TEMP ('odin-cv-' + [guid]::NewGuid().ToString('N'))
            $dst = Join-Path $tmp 'saida'; $pgs = Join-Path $tmp 'paginas'
            New-Item -ItemType Directory -Force -Path $dst, $pgs | Out-Null
            $origem = $it.In; $gerados = @(); $semTexto = 'esse PDF é só imagem, sem texto. Passe antes pelo OCR, em Ferramentas de PDF.'
            if ($it.Tx) {
                Send 'CvProg' @{ Id = $it.Id; T = 'Lendo o texto...'; Ind = $true }
                $origem = Join-Path $tmp 'texto.txt'
                $r = Invoke-Cv $T.gs @('-dNOPAUSE', '-dBATCH', '-dQUIET', '-dSAFER', '-sDEVICE=txtwrite', '-dTextFormat=3', "-sOutputFile=$origem", $it.In) $null $Arg.Cancela
                $tx = if (Test-Path -LiteralPath $origem) { [IO.File]::ReadAllText($origem) } else { '' }
                # junta as linhas do mesmo parágrafo (a linha que não termina em ponto continua na de baixo)
                $tx = [regex]::Replace([regex]::Replace($tx, '[ \t\f]+', ' '), '(?<=[^\s.!?:;])[ ]*\r?\n[ ]*(?=\p{Ll})', ' ')
                [IO.File]::WriteAllText($origem, $tx, (New-Object Text.UTF8Encoding $false))
                if (-not $r.Cancelado -and $r.Code -eq 0 -and -not $tx.Trim()) { $r = @{ Code = 1; Err = $semTexto } }
            }
            if ($it.Sof -and -not ($r -and ($r.Cancelado -or $r.Code))) {
                Send 'CvProg' @{ Id = $it.Id; T = 'Convertendo com o LibreOffice...'; Ind = $true }
                $perfil = 'file:///' + ((Join-Path $tmp 'perfil') -replace '\\', '/')
                $av = @('--headless', '--norestore', "-env:UserInstallation=$perfil")
                if ($it.InF -eq 'csv') { $av += "--infilter=CSV:$(Get-CsvFormato $it.In)" } elseif ($it.InF) { $av += "--infilter=$($it.InF)" }
                $r = Invoke-Cv $T.soffice ($av + @('--convert-to', $it.Sof, '--outdir', $dst, $origem)) $null $Arg.Cancela
                $gerados = @(Get-ChildItem -LiteralPath $dst -File -EA SilentlyContinue | Sort-Object Name)
                if ($gerados.Count) { $origem = $gerados[0].FullName }
            }
            if ($it.Gs -and -not ($r -and $r.Cancelado) -and ($gerados.Count -or -not $it.Sof)) {
                Send 'CvProg' @{ Id = $it.Id; T = $(if ($it.Gs -eq 'TXT') { 'Lendo o texto...' } else { 'Gerando as imagens das páginas...' }); Ind = $true }
                $disp = switch ($it.Gs) { 'JPG' { @('-sDEVICE=jpeg', '-dJPEGQ=92', '-r200') } 'PNG' { @('-sDEVICE=png16m', '-r200') } 'TIFF' { @('-sDEVICE=tiff24nc', '-sCompression=lzw', '-r200') } 'TXT' { @('-sDEVICE=txtwrite', '-dTextFormat=3') } }
                if ($it.Gs -in 'JPG', 'PNG') { $disp += '-dTextAlphaBits=4', '-dGraphicsAlphaBits=4' }
                $nome = if ($it.Gs -in 'JPG', 'PNG') { 'p%04d' } else { 'p' }   # TIFF e TXT guardam todas as páginas num arquivo só
                $r = Invoke-Cv $T.gs (@('-dNOPAUSE', '-dBATCH', '-dQUIET', '-dSAFER') + $disp + @(('-sOutputFile=' + (Join-Path $pgs "$nome.$extOut")), $origem)) $null $Arg.Cancela
                $gerados = @(if ($r.Code -eq 0) { Get-ChildItem -LiteralPath $pgs -File | Sort-Object Name })
            }
            if ($it.Gs -eq 'TXT' -and $gerados.Count -and -not [IO.File]::ReadAllText($gerados[0].FullName).Trim()) { $gerados = @(); $r = @{ Code = 1; Err = $semTexto } }
            # o Excel só acerta os acentos do CSV com a marca de UTF-8 no começo
            if ($extOut -in 'csv', 'tsv') { foreach ($g in $gerados) { [IO.File]::WriteAllText($g.FullName, [IO.File]::ReadAllText($g.FullName), (New-Object Text.UTF8Encoding $true)) } }
            if (-not ($r -and $r.Cancelado)) {
                if ($gerados.Count -eq 1) { Move-Item -LiteralPath $gerados[0].FullName -Destination $out -Force }
                elseif ($gerados.Count) {
                    # várias páginas ou várias abas da planilha: uma pasta com o nome do arquivo
                    $out = Get-Unico $it.Dir "$($it.Base) ($extOut)" ''; New-Item -ItemType Directory -Force -Path $out | Out-Null; $k = 0
                    foreach ($g in $gerados) { $k++; $nm = if ($it.Gs) { '{0}-{1:D3}.{2}' -f $it.Base, $k, $extOut } else { $g.Name }; Move-Item -LiteralPath $g.FullName -Destination (Join-Path $out $nm) -Force }
                }
            }
            Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue
        }
        if ($r.Cancelado) {
            Remove-Item -LiteralPath $out -Recurse -Force -EA SilentlyContinue
            Send 'CvFim' @{ Id = $it.Id; Ok = $false; Msg = 'Cancelado' }
        } elseif ((Test-Path -LiteralPath $out -PathType Container) -or ((Test-Path -LiteralPath $out) -and (Get-Item -LiteralPath $out).Length -gt 0)) {
            $peso = if (Test-Path -LiteralPath $out -PathType Container) { (Get-ChildItem -LiteralPath $out -File | Measure-Object Length -Sum).Sum } else { (Get-Item -LiteralPath $out).Length }
            Send 'CvFim' @{ Id = $it.Id; Ok = $true; Out = $out; Msg = ('Pronto · {0} · {1}' -f (Split-Path $out -Leaf), (Fmt $peso)) }
        } else {
            Remove-Item -LiteralPath $out -Force -EA SilentlyContinue
            Send 'CvFim' @{ Id = $it.Id; Ok = $false; Msg = ('Erro: ' + (Get-Erro $r)) }
        }
    } catch { Send 'CvFim' @{ Id = $it.Id; Ok = $false; Msg = ('Erro: ' + $_.Exception.Message) } }
}
Send 'CvLote' $Arg.Fam
'@)

$script:CvJobPdf = [scriptblock]::Create($script:CvRunner + @'
$T = $Arg.T; $dir = $Arg.Dir; $files = @($Arg.Files); $n = $files.Count; $tool = $Arg.Tool
$feitos = New-Object System.Collections.ArrayList
$erros = New-Object System.Collections.ArrayList
$info = New-Object System.Collections.ArrayList
function Nome([string]$f) { [IO.Path]::GetFileNameWithoutExtension($f) }
function Deu-Certo($r, $out) { $r -and -not $r.Cancelado -and ($r.Code -eq 0 -or $r.Code -eq 3) -and $out -and (Test-Path -LiteralPath $out) }

if ($tool -eq 'juntar' -or $tool -eq 'img2pdf') {
    Send 'PdfProg' @{ P = 30; T = 'Juntando os arquivos...' }
    $out = Get-Unico $dir ((Nome $files[0]) + ' (juntado)') 'pdf'
    if ($tool -eq 'juntar') { $r = Invoke-Cv $T.qpdf (@('--empty', '--pages') + $files + @('--', $out)) $null 'PdfCancel' }
    else { $r = Invoke-Cv $T.magick ($files + @('-auto-orient', $out)) $null 'PdfCancel' }
    if (Deu-Certo $r $out) { [void]$feitos.Add($out) } else { Remove-Item -LiteralPath $out -Force -EA SilentlyContinue; [void]$erros.Add((Get-Erro $r)) }
} else {
    for ($i = 0; $i -lt $n; $i++) {
        if ($Sync.PdfCancel) { break }
        $f = $files[$i]; $b = Nome $f; $r = $null; $out = $null
        if ($Arg.Mesma) { $dir = Split-Path $f }
        Send 'PdfProg' @{ P = [int]($i / $n * 100); T = ('Processando {0} de {1}: {2}' -f ($i + 1), $n, (Split-Path $f -Leaf)) }
        if ($tool -eq 'dividir') {
            if ($Arg.Pag) {
                $out = Get-Unico $dir "$b (páginas $($Arg.Pag))" 'pdf'
                $r = Invoke-Cv $T.qpdf @($f, '--pages', '.', $Arg.Pag, '--', $out) $null 'PdfCancel'
            } else {
                $out = Get-Unico $dir "$b (páginas)" ''
                New-Item -ItemType Directory -Force -Path $out | Out-Null
                $r = Invoke-Cv $T.qpdf @($f, '--split-pages', (Join-Path $out "$b-%d.pdf")) $null 'PdfCancel'
            }
        } elseif ($tool -eq 'remover') {
            $excl = @(($Arg.Pag -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ } | ForEach-Object { "x$_" }) -join ','
            $out = Get-Unico $dir "$b (sem algumas páginas)" 'pdf'
            $r = Invoke-Cv $T.qpdf @($f, '--pages', '.', "1-z,$excl", '--', $out) $null 'PdfCancel'
        } elseif ($tool -eq 'girar') {
            $pg = if ($Arg.Pag) { $Arg.Pag } else { '1-z' }
            $out = Get-Unico $dir "$b (girado)" 'pdf'
            $r = Invoke-Cv $T.qpdf @($f, $out, "--rotate=+$($Arg.Ang):$pg") $null 'PdfCancel'
        } elseif ($tool -eq 'comprimir') {
            $out = Get-Unico $dir "$b (comprimido)" 'pdf'
            $r = Invoke-Cv $T.gs @('-sDEVICE=pdfwrite', '-dCompatibilityLevel=1.5', "-dPDFSETTINGS=/$($Arg.Nivel)", '-dNOPAUSE', '-dBATCH', '-dQUIET', '-dSAFER', "-sOutputFile=$out", $f) $null 'PdfCancel'
            if (Deu-Certo $r $out) { [void]$info.Add(('{0}: {1} → {2}' -f (Split-Path $f -Leaf), (Fmt (Get-Item -LiteralPath $f).Length), (Fmt (Get-Item -LiteralPath $out).Length))) }
        } elseif ($tool -eq 'proteger') {
            $out = Get-Unico $dir "$b (protegido)" 'pdf'
            $r = Invoke-Cv $T.qpdf @('--encrypt', $Arg.Senha, $Arg.Senha, '256', '--', $f, $out) $null 'PdfCancel'
        } elseif ($tool -eq 'desbloquear') {
            $out = Get-Unico $dir "$b (desbloqueado)" 'pdf'
            $r = Invoke-Cv $T.qpdf @("--password=$($Arg.Senha)", '--decrypt', $f, $out) $null 'PdfCancel'
        } elseif ($tool -eq 'marca' -or $tool -eq 'numerar') {
            $tmp = Join-Path $env:TEMP ('odin-cv-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Force -Path $tmp | Out-Null
            $over = Join-Path $tmp 'sobre.pdf'
            if ($tool -eq 'marca') {
                $out = Get-Unico $dir "$b (marca d'água)" 'pdf'
                $r = Invoke-Cv $T.magick @('-size', '1240x1754', 'xc:none', '-gravity', 'center', '-font', 'C:\Windows\Fonts\arialbd.ttf', '-pointsize', '150', '-fill', 'rgba(120,120,120,0.28)', '-annotate', '315x315+0+0', $Arg.Texto, $over) $null 'PdfCancel'
                if ($r.Code -eq 0) { $r = Invoke-Cv $T.qpdf @($f, '--overlay', $over, '--repeat=1', '--', $out) $null 'PdfCancel' }
            } else {
                $out = Get-Unico $dir "$b (numerado)" 'pdf'
                $np = 0; try { $np = [int]((& $T.qpdf --show-npages $f 2>$null) | Select-Object -First 1) } catch {}
                if ($np -lt 1) { $r = @{ Code = 1; Err = 'não consegui contar as páginas (o PDF tem senha?)' } }
                else {
                    $gr = if ($Arg.Pos -eq 'canto') { 'southeast' } else { 'south' }
                    $pags = New-Object System.Collections.ArrayList
                    for ($k = 1; $k -le $np -and -not $Sync.PdfCancel; $k++) {
                        $pp = Join-Path $tmp ('n{0:D4}.pdf' -f $k)
                        $r = Invoke-Cv $T.magick @('-size', '1240x1754', 'xc:none', '-gravity', $gr, '-font', 'C:\Windows\Fonts\arial.ttf', '-pointsize', '30', '-fill', 'rgba(40,40,40,0.9)', '-annotate', '+70+60', "$k / $np", $pp) $null 'PdfCancel'
                        [void]$pags.Add($pp)
                    }
                    $r = Invoke-Cv $T.qpdf (@('--empty', '--pages') + @($pags) + @('--', $over)) $null 'PdfCancel'
                    if ($r.Code -eq 0) { $r = Invoke-Cv $T.qpdf @($f, '--overlay', $over, '--from=1-z', '--to=1-z', '--', $out) $null 'PdfCancel' }
                }
            }
            Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue
        } elseif ($tool -eq 'ocr') {
            $out = Get-Unico $dir "$b (pesquisável)" 'pdf'
            $tmp = Join-Path $env:TEMP ('odin-cv-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Force -Path $tmp | Out-Null
            $r = Invoke-Cv $T.gs @('-dNOPAUSE', '-dBATCH', '-dQUIET', '-dSAFER', '-sDEVICE=png16m', '-r300', ('-sOutputFile=' + (Join-Path $tmp 'p%04d.png')), $f) $null 'PdfCancel'
            $imgs = @(Get-ChildItem -LiteralPath $tmp -Filter 'p*.png' | Sort-Object Name)
            $tdir = Join-Path (Split-Path $T.tess) 'tessdata'
            $lang = if (Test-Path (Join-Path $tdir 'por.traineddata')) { 'por+eng' } else { 'eng' }
            if ($lang -eq 'eng') { [void]$info.Add('O idioma português do Tesseract não está instalado; usei inglês, e acentos podem sair errados.') }
            $partes = New-Object System.Collections.ArrayList; $k = 0
            foreach ($im in $imgs) {
                if ($Sync.PdfCancel) { break }
                $k++; Send 'PdfProg' @{ P = [int](($i + $k / [math]::Max(1, $imgs.Count)) / $n * 100); T = "Lendo o texto da página $k de $($imgs.Count)..." }
                $baseP = Join-Path $tmp ('o{0:D4}' -f $k)
                $r = Invoke-Cv $T.tess @($im.FullName, $baseP, '-l', $lang, 'pdf') $null 'PdfCancel'
                if (Test-Path -LiteralPath "$baseP.pdf") { [void]$partes.Add("$baseP.pdf") }
            }
            if ($partes.Count) { $r = Invoke-Cv $T.qpdf (@('--empty', '--pages') + @($partes) + @('--', $out)) $null 'PdfCancel' }
            elseif (-not $r) { $r = @{ Code = 1; Err = 'não consegui ler as páginas' } }
            Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue
        }
        if ($r -and $r.Cancelado) { if ($out) { Remove-Item -LiteralPath $out -Recurse -Force -EA SilentlyContinue }; break }
        if (Deu-Certo $r $out) { [void]$feitos.Add($out) }
        else {
            if ($out) { Remove-Item -LiteralPath $out -Recurse -Force -EA SilentlyContinue }
            $msg = Get-Erro $r
            if ($msg -match 'invalid password|password') { $msg = 'senha errada ou o PDF pede senha' }
            [void]$erros.Add(('{0}: {1}' -f (Split-Path $f -Leaf), $msg))
        }
    }
}
Send 'PdfFim' @{ Feitos = @($feitos); Erros = @($erros); Info = @($info); Cancel = [bool]$Sync.PdfCancel }
'@)

$script:CvJobDlInfo = [scriptblock]::Create($script:CvRunner + @'
$T = $Arg.T
$linhas = New-Object System.Collections.ArrayList
$argv = @(Get-YtBase $T.ytdlp) + @('--no-playlist', '--no-warnings', '--encoding', 'utf-8', '--skip-download') + @($Arg.Cook) + @(
    '-O', '%(extractor_key)s', '-O', '%(title)s', '-O', '%(uploader,channel,creator)s', '-O', '%(duration_string)s', '-O', '%(thumbnail)s', '-O', '%(formats.:.height)j', $Arg.Url)
$r = Invoke-Cv $T.ytdlp $argv { param($l) [void]$linhas.Add($l) } 'DlInfoCancel'
if ($r.Code -eq 0 -and $linhas.Count -ge 6) {
    $alt = @()
    try { $alt = @(($linhas[5] | ConvertFrom-Json) | Where-Object { $null -ne $_ } | ForEach-Object { [int]$_ } | Sort-Object -Unique -Descending) } catch {}
    Send 'DlInfo' @{ Ok = $true; Url = $Arg.Url; Site = $linhas[0]; Title = $linhas[1]; Autor = $linhas[2]; Dur = $linhas[3]; Thumb = $linhas[4]; Alturas = $alt }
} else { Send 'DlInfo' @{ Ok = $false; Url = $Arg.Url; Msg = (Get-Erro $r) } }
'@)

$script:CvJobDl = [scriptblock]::Create($script:CvRunner + @'
$T = $Arg.T; $id = $Arg.Id
$st = @{ Arquivo = $null; P = -1; Titulo = $null }
$destino = if ($Arg.Modo -eq 'carro') { $Arg.Tmp } else { $Arg.Dir }
$modelo = if ($Arg.Corte) { '%(title).110B - trecho [%(id)s].%(ext)s' } else { '%(title).120B [%(id)s].%(ext)s' }
$argv = @(Get-YtBase $T.ytdlp) + @('--newline', '--no-colors', '--encoding', 'utf-8', '--no-playlist', '--no-mtime', '--ffmpeg-location', $Arg.FfDir, '-P', $destino, '-o', $modelo) + @($Arg.Cook)
# só um trecho: o yt-dlp baixa apenas essa parte e corta no ponto certo
if ($Arg.Corte) { $argv += @('--download-sections', "*$($Arg.Corte.Ini)-$($Arg.Corte.Fim)", '--force-keyframes-at-cuts') }
if ($Arg.Modo -eq 'audio') { $argv += @('-f', 'ba/b', '-x', '--audio-format', 'mp3', '--audio-quality', '0') }
elseif ($Arg.Modo -eq 'carro') {
    $h = $Arg.H
    $argv += @('-f', "bv*[vcodec^=avc1][height<=$h]+ba[ext=m4a]/b[vcodec^=avc1][height<=$h]/bv*[height<=$h]+ba/b[height<=$h]/b", '--merge-output-format', 'mp4')
}
else {
    $h = $Arg.H
    $argv += @('-f', "bv*[height<=$h][ext=mp4]+ba[ext=m4a]/b[height<=$h][ext=mp4]/bv*[height<=$h]+ba/b[height<=$h]/b", '--merge-output-format', 'mp4')
}
if ($Arg.Turbo) {
    $argv += @('-N', '8')
    if ($Arg.Aria) { $argv += @('--downloader', $Arg.Aria, '--downloader', 'm3u8:native', '--downloader-args', 'aria2c:-x 16 -s 16 -k 1M --summary-interval=1 --console-log-level=warn') }
}
$argv += @($Arg.Url)
$turbo = if ($Arg.Turbo) { ' (turbo)' } else { '' }
Send 'DlProg' @{ Id = $id; P = 0; T = 'Iniciando...'; Ind = $true }
$leitor = {
    param($l)
    if ($l -match '^\[download\]\s+([\d\.]+)%') {
        $pc = [int][double]::Parse($matches[1], [Globalization.CultureInfo]::InvariantCulture)
        if ($pc -ne $st.P) { $st.P = $pc; Send 'DlProg' @{ Id = $id; P = $pc; T = "Baixando$turbo · $pc%" } }
    }
    elseif ($l -match '\((\d+)%\)\s+CN:(\d+)') {
        $pc = [int]$matches[1]
        if ($pc -ne $st.P) { $st.P = $pc; Send 'DlProg' @{ Id = $id; P = $pc; T = "Baixando$turbo · $pc% · $($matches[2]) conexões" } }
    }
    elseif ($l -match '^\[download\] Destination: (.+)$') {
        $st.Arquivo = $matches[1]
        if (-not $st.Titulo -and ([IO.Path]::GetFileName($st.Arquivo) -match '^(.*) \[[^\]]+\](\.f[\w-]+)?\.[^.]+$')) { $st.Titulo = $matches[1]; Send 'DlTitulo' @{ Id = $id; Titulo = $st.Titulo } }
    }
    elseif ($l -match '^\[download\] (.+) has already been downloaded') { $st.Arquivo = $matches[1] }
    elseif ($l -match '^\[Merger\] Merging formats into "(.+)"$') { $st.Arquivo = $matches[1]; Send 'DlProg' @{ Id = $id; T = 'Juntando áudio e vídeo...'; Ind = $true } }
    elseif ($l -match '^\[ExtractAudio\] Destination: (.+)$') { $st.Arquivo = $matches[1]; Send 'DlProg' @{ Id = $id; T = 'Convertendo para MP3...'; Ind = $true } }
}
$r = Invoke-Cv $T.ytdlp $argv $leitor "DlCancel_$id"
# veio do navegador do ROdin e não baixou sem conta: tenta de novo com os cookies daquele site, num arquivo que só dura este download
if (-not $r.Cancelado -and $r.Code -ne 0 -and @($Arg.CookNav).Count) {
    Send 'DlProg' @{ Id = $id; T = 'Tentando com a sua conta do navegador...'; Ind = $true }
    $arqCk = Join-Path $Arg.CookDir ('ck-' + [guid]::NewGuid().ToString('N') + '.txt')
    try { New-ArqCookies $arqCk $Arg.CookNav; $r = Invoke-Cv $T.ytdlp (@('--cookies', $arqCk) + $argv) $leitor "DlCancel_$id" } finally { Remove-Item -LiteralPath $arqCk -Force -EA SilentlyContinue }
}
if ($r.Cancelado) { if ($Arg.Tmp) { Remove-Item -LiteralPath $Arg.Tmp -Recurse -Force -EA SilentlyContinue }; Send 'DlFim' @{ Id = $id; Ok = $false; Msg = 'Cancelado' } }
elseif ($r.Code -eq 0 -and $Arg.Modo -eq 'carro') {
    # Converte para o formato que as centrais multimídia leem: H.264 Main + AAC, até 720p/480p, 30 quadros
    $orig = $st.Arquivo
    if (-not $orig -or -not (Test-Path -LiteralPath $orig)) { $orig = Get-ChildItem -LiteralPath $Arg.Tmp -File -EA SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 1 -ExpandProperty FullName }
    $nome = if ($st.Titulo) { $st.Titulo } elseif ($orig) { [IO.Path]::GetFileNameWithoutExtension($orig) } else { 'video' }
    $nome = $nome.Normalize([Text.NormalizationForm]::FormD)
    $nome = -join ($nome.ToCharArray() | Where-Object { [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne [Globalization.UnicodeCategory]::NonSpacingMark })
    $nome = (($nome -replace '[^A-Za-z0-9 _-]', ' ') -replace '\s+', ' ').Trim(); if ($nome.Length -gt 60) { $nome = $nome.Substring(0, 60).Trim() }; if (-not $nome) { $nome = 'video' }
    New-Item -ItemType Directory -Force -Path $Arg.Dir | Out-Null
    $out = Get-Unico $Arg.Dir $nome 'mp4'
    Send 'DlProg' @{ Id = $id; T = 'Convertendo para o carro...'; Ind = $true }
    $h = $Arg.H
    $cw = if ($h -le 480) { 854 } else { 1280 }; $ch = if ($h -le 480) { 480 } else { 720 }
    $r2 = Invoke-Cv $T.ffmpeg @('-hide_banner', '-y', '-i', $orig, '-vf', "scale=w='min($cw,iw)':h='min($ch,ih)':force_original_aspect_ratio=decrease,scale=trunc(iw/2)*2:trunc(ih/2)*2,fps=30,format=yuv420p", '-c:v', 'libx264', '-profile:v', 'main', '-level', '3.1', '-preset', 'veryfast', '-crf', '23',
        '-c:a', 'aac', '-b:a', '128k', '-ar', '44100', '-ac', '2', '-movflags', '+faststart', $out) $null "DlCancel_$id"
    Remove-Item -LiteralPath $Arg.Tmp -Recurse -Force -EA SilentlyContinue
    if ($r2.Cancelado) { Remove-Item -LiteralPath $out -Force -EA SilentlyContinue; Send 'DlFim' @{ Id = $id; Ok = $false; Msg = 'Cancelado' } }
    elseif ((Test-Path -LiteralPath $out) -and (Get-Item -LiteralPath $out).Length -gt 0) { Send 'DlFim' @{ Id = $id; Ok = $true; Arquivo = $out } }
    else { Remove-Item -LiteralPath $out -Force -EA SilentlyContinue; Send 'DlFim' @{ Id = $id; Ok = $false; Msg = ('Baixou, mas a conversão para o carro falhou: ' + (Get-Erro $r2)) } }
}
elseif ($r.Code -eq 0) { Send 'DlFim' @{ Id = $id; Ok = $true; Arquivo = $st.Arquivo } }
else {
    $msg = Get-Erro $r
    if ($null -ne $Arg.CookNav -and $msg -match 'login|log in|sign in|cookies|private|rate-limit') { $msg += ' — entre na sua conta nesse site pelo Navegador e tente de novo.' }
    elseif ($msg -match 'login|log in|sign in|cookies|private|rate-limit') { $msg += ' — tente marcar "Usar o login do navegador".' }
    Send 'DlFim' @{ Id = $id; Ok = $false; Msg = $msg }
}
'@)

$script:CvJobDlLista = [scriptblock]::Create($script:CvRunner + @'
$res = New-Object System.Collections.ArrayList
foreach ($u in $Arg.Urls) {
    $pl = @{ Url = $u; Titulo = ''; Itens = (New-Object System.Collections.ArrayList); Erro = $null }
    $r = Invoke-Cv $Arg.Ytdlp (@(Get-YtBase $Arg.Ytdlp) + @('--flat-playlist', '--no-warnings', '--encoding', 'utf-8', '--print', 'playlist:ODINPL %(title)s', '--print', 'ODINIT %(url)s|%(duration_string)s|%(title)s') + @($Arg.Cook) + @($u)) {
        param($l)
        if ($l -match '^ODINPL (.*)$') { $pl.Titulo = $matches[1] }
        elseif ($l -match '^ODINIT ([^|]+)\|([^|]*)\|(.*)$') { [void]$pl.Itens.Add(@{ Url = $matches[1]; Dur = $(if ($matches[2] -eq 'NA') { '' } else { $matches[2] }); Titulo = $matches[3] }) }
    } 'DlListaCancel'
    if (-not $pl.Itens.Count) { $pl.Erro = Get-Erro $r }
    [void]$res.Add($pl)
}
Send 'DlLista' @($res)
'@)

# ---------------------------------------------------------------- Tela (carregada dentro do ROdin ou da janela própria)
$script:CvXaml = @'
<ScrollViewer xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" VerticalScrollBarVisibility="Auto">
  <StackPanel Margin="28,24,16,12">
    <DockPanel x:Name="dpCvTopo" Margin="0,0,0,14">
      <StackPanel x:Name="spCvAbas" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
        <Button x:Name="btnCvTabConv" Content="Converter"/>
        <Button x:Name="btnCvTabPdf" Content="Documentos" Style="{DynamicResource Ghost}"/>
        <Button x:Name="btnCvTabDl" Content="Downloads" Style="{DynamicResource Ghost}"/>
      </StackPanel>
      <StackPanel>
        <TextBlock x:Name="tCvTitulo" Text="Conversor" Style="{DynamicResource H1}"/>
        <TextBlock x:Name="tCvSub" Style="{DynamicResource Sub}"/>
      </StackPanel>
    </DockPanel>

    <TextBlock x:Name="tCvMotChip" Visibility="Collapsed" FontSize="12" Foreground="#9D9D9D" Margin="0,-6,0,10" Cursor="Hand"/>
    <Border x:Name="bdCvMotores" Style="{DynamicResource Card}">
      <DockPanel>
        <WrapPanel DockPanel.Dock="Right" VerticalAlignment="Center">
          <Button x:Name="btnCvInstalar" Content="Instalar o que falta"/>
          <Button x:Name="btnCvAtualizar" Content="Atualizar motores" Style="{DynamicResource Ghost}"/>
          <Button x:Name="btnCvVerificar" Content="Verificar de novo" Style="{DynamicResource Ghost}"/>
        </WrapPanel>
        <StackPanel>
          <TextBlock Text="Motores" FontWeight="SemiBold"/>
          <TextBlock Text="Programas gratuitos que fazem o trabalho pesado. O ROdin baixa das fontes oficiais." Style="{DynamicResource Sub}" FontSize="12" Margin="0,2,0,6"/>
          <WrapPanel x:Name="wpCvMotores"/>
        </StackPanel>
      </DockPanel>
    </Border>

    <!-- ===================== CONVERTER ===================== -->
    <Border x:Name="bdCvDocModo" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="10" Padding="3" HorizontalAlignment="Left" Margin="0,0,0,12" Visibility="Collapsed">
      <StackPanel Orientation="Horizontal">
        <Button x:Name="btnCvDocConv" Content="Converter documentos" Margin="0" MinHeight="30" Padding="14,4"/>
        <Button x:Name="btnCvDocFerr" Content="Ferramentas de PDF" Margin="0" MinHeight="30" Padding="14,4"/>
      </StackPanel>
    </Border>
    <StackPanel x:Name="spCvConv" AllowDrop="True" Background="Transparent">
      <Border x:Name="bdCvFmt" Background="#26262B" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="16" Padding="16,14,10,8" Margin="0,0,12,12">
        <StackPanel>
          <DockPanel Margin="0,0,6,10">
            <TextBlock x:Name="tCvFmtAgora" DockPanel.Dock="Right" VerticalAlignment="Center" FontSize="12" Foreground="#B9B9C2"/>
            <StackPanel Orientation="Horizontal">
              <TextBlock Text="Converter para" FontWeight="SemiBold" FontSize="16" VerticalAlignment="Center" Margin="0,0,14,0"/>
              <Border x:Name="bdCvFmtAbas" Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="10" Padding="3"><StackPanel x:Name="spCvFmtAbas" Orientation="Horizontal"/></Border>
            </StackPanel>
          </DockPanel>
          <WrapPanel x:Name="wpCvFmt"/>
          <DockPanel x:Name="bdCvCarro" Margin="0,2,6,6" Visibility="Collapsed">
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
              <TextBlock Text="Resolução" VerticalAlignment="Center" Margin="12,0,8,0"/>
              <ComboBox x:Name="cbCvCarroRes" Width="200"><ComboBoxItem Content="720p (recomendado)"/><ComboBoxItem Content="480p (centrais antigas)"/></ComboBox>
            </StackPanel>
            <TextBlock Style="{DynamicResource Sub}" FontSize="12" VerticalAlignment="Center" Text="H.264 até 720p, com som AAC e 30 quadros: o formato que as centrais multimídia abrem. A imagem não distorce."/>
          </DockPanel>
        </StackPanel>
      </Border>
      <Grid x:Name="gdCvDrop" Background="#08FFFFFF" Margin="0,0,12,12" MinHeight="176">
        <Rectangle RadiusX="16" RadiusY="16" Stroke="#40FFFFFF" StrokeThickness="2" StrokeDashArray="5 4"/>
        <StackPanel HorizontalAlignment="Center" VerticalAlignment="Center" Margin="20,16">
          <TextBlock Text="&#xE898;" FontFamily="{DynamicResource Icons}" FontSize="30" Foreground="__ACC__" HorizontalAlignment="Center"/>
          <TextBlock x:Name="tCvDrop" Text="Arraste arquivos para cá" FontSize="18" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,8,0,2"/>
          <TextBlock x:Name="tCvDropSub" Style="{DynamicResource Sub}" TextAlignment="Center" HorizontalAlignment="Center" MaxWidth="700" Margin="0,0,0,12"/>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
            <Button x:Name="btnCvEscolher" Content="Escolher arquivos"/>
            <Button x:Name="btnCvColar" Content="Colar (Ctrl+V)" Style="{DynamicResource Ghost}"/>
            <Button x:Name="btnCvCortar" Content="Cortar vídeo ou áudio" Style="{DynamicResource Ghost}"/>
          </StackPanel>
          <Button x:Name="btnCvSendTo" Style="{DynamicResource IconBtn}" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="12" Foreground="__ACC__" HorizontalAlignment="Center"/>
        </StackPanel>
      </Grid>
      <StackPanel x:Name="spCvComFila" Visibility="Collapsed">
      <DockPanel Margin="0,0,12,0">
        <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
          <Button x:Name="btnCvLimpar" Content="Limpar concluídos" Style="{DynamicResource Ghost}"/>
          <Button x:Name="btnCvMais" Content="Adicionar arquivos" Style="{DynamicResource Ghost}"/>
          <Button x:Name="btnCvCancelar" Content="Cancelar" Style="{DynamicResource Ghost}" Visibility="Collapsed"/>
          <Button x:Name="btnCvConverter" Content="Converter tudo" Padding="22,7" Margin="0,0,0,8"/>
        </StackPanel>
        <TextBlock VerticalAlignment="Center"><Run Text="Fila" FontWeight="SemiBold" FontSize="16"/><Run x:Name="rCvFilaInfo" Text="" Foreground="#C5C5C5"/></TextBlock>
      </DockPanel>
      <DockPanel x:Name="bdCvSalvar" Margin="0,0,12,8">
        <CheckBox x:Name="chkCvMesma" DockPanel.Dock="Right" Content="Salvar na mesma pasta do original" VerticalAlignment="Center" Margin="12,0,0,0"/>
        <StackPanel Orientation="Horizontal">
          <TextBlock Text="Salvar em:" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="0,0,8,0"/>
          <TextBlock x:Name="tCvPasta" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" MaxWidth="380" Margin="0,0,10,0"/>
          <Button x:Name="btnCvPasta" Content="Alterar" Style="{DynamicResource Ghost}" MinHeight="30" Padding="12,3" Margin="0,0,6,0" FontSize="13"/>
          <Button x:Name="btnCvAbrirPasta" Content="Abrir" Style="{DynamicResource Ghost}" MinHeight="30" Padding="12,3" Margin="0" FontSize="13"/>
        </StackPanel>
      </DockPanel>
      <StackPanel x:Name="spCvFila"/>
      </StackPanel>
      <Border x:Name="bdCvCorte" Style="{DynamicResource Card}" Margin="0,0,12,8" Visibility="Collapsed" BorderBrush="#2F5A72">
        <StackPanel>
          <DockPanel>
            <Button x:Name="btnCvCorteFechar" DockPanel.Dock="Right" Content="&#xE711;" Style="{DynamicResource IconBtn}" ToolTip="Fechar"/>
            <TextBlock x:Name="tCvCorteTit" Text="Cortar" FontWeight="SemiBold" FontSize="15" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
          <StackPanel x:Name="spCvCorteCtl"/>
          <WrapPanel Margin="0,8,0,0">
            <RadioButton x:Name="rbCvCorteRapido" GroupName="cvcorte" Content="Rápido, sem perder qualidade" IsChecked="True" Margin="0,0,18,4" ToolTip="Corta sem converter de novo. Pode começar 1 ou 2 segundos antes do ponto escolhido (no quadro-chave mais próximo)."/>
            <RadioButton x:Name="rbCvCorteExato" GroupName="cvcorte" Content="No ponto exato (converte de novo)" Margin="0,0,18,4"/>
          </WrapPanel>
          <TextBlock x:Name="tCvCorteDica" Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0" Text="Para cortar e já converter, escolha o formato ao lado do arquivo. &quot;Original&quot; mantém o mesmo formato."/>
          <WrapPanel Margin="0,10,0,0">
            <Button x:Name="btnCvCorteAplicar" Content="Aplicar corte"/>
            <Button x:Name="btnCvCorteTirar" Content="Tirar corte" Style="{DynamicResource Ghost}"/>
          </WrapPanel>
        </StackPanel>
      </Border>
      <StackPanel x:Name="spCvRecentes" Visibility="Collapsed" Margin="0,4,12,12">
        <TextBlock Text="Convertidos recentemente" FontWeight="SemiBold" Margin="0,0,0,6"/>
        <WrapPanel x:Name="wpCvRecentes"/>
      </StackPanel>
    </StackPanel>

    <!-- ===================== PDF ===================== -->
    <StackPanel x:Name="spCvPdf" Visibility="Collapsed">
      <DockPanel x:Name="dpPdfTopo" Margin="0,0,12,12">
        <DockPanel DockPanel.Dock="Right" Width="270">
          <TextBlock Text="&#xE721;" FontFamily="{DynamicResource Icons}" FontSize="14" Foreground="#9D9D9D" VerticalAlignment="Center" Margin="0,0,8,0"/>
          <TextBox x:Name="tbPdfBusca" ToolTip="Procurar ferramenta (ex.: juntar, comprimir, senha)"/>
        </DockPanel>
        <StackPanel x:Name="spPdfFiltros" Orientation="Horizontal"/>
      </DockPanel>
      <StackPanel x:Name="spPdfGrupos"/>
      <Border x:Name="bdPdfTool" Style="{DynamicResource Card}" Visibility="Collapsed">
        <StackPanel>
          <DockPanel Margin="0,0,0,12">
            <Button x:Name="btnPdfVoltar" DockPanel.Dock="Right" Style="{DynamicResource Ghost}" Margin="0" VerticalAlignment="Top"><TextBlock><Run Text="&#xE72B;" FontFamily="{DynamicResource Icons}"/><Run Text="  Todas as ferramentas"/></TextBlock></Button>
            <StackPanel>
              <TextBlock x:Name="tPdfNome" FontSize="20" FontWeight="SemiBold"/>
              <TextBlock x:Name="tPdfDesc" Style="{DynamicResource Sub}"/>
            </StackPanel>
          </DockPanel>
          <WrapPanel>
            <Button x:Name="btnPdfAdd" Content="Adicionar arquivos"/>
            <Button x:Name="btnPdfSubir" Content="Subir" Style="{DynamicResource Ghost}"/>
            <Button x:Name="btnPdfDescer" Content="Descer" Style="{DynamicResource Ghost}"/>
            <Button x:Name="btnPdfTirar" Content="Tirar da lista" Style="{DynamicResource Ghost}"/>
            <TextBlock x:Name="tPdfAceita" Style="{DynamicResource Sub}" FontSize="12" VerticalAlignment="Center" Margin="4,0,0,8"/>
          </WrapPanel>
          <ListView x:Name="lvPdf" Height="190" AllowDrop="True" Margin="0,0,0,12">
            <ListView.View>
              <GridView>
                <GridViewColumn Header="Arquivo" Width="560" DisplayMemberBinding="{Binding Nome}"/>
                <GridViewColumn Header="Tamanho" Width="110" DisplayMemberBinding="{Binding Tam}"/>
              </GridView>
            </ListView.View>
          </ListView>
          <WrapPanel>
            <StackPanel x:Name="optPaginas" Margin="0,0,24,8">
              <TextBlock Text="Páginas" Margin="0,0,0,4"/>
              <TextBox x:Name="tbPdfPaginas" Width="200"/>
              <TextBlock x:Name="tPdfDicaPag" Style="{DynamicResource Sub}" FontSize="12" Margin="0,4,0,0" MaxWidth="280"/>
            </StackPanel>
            <StackPanel x:Name="optAngulo" Margin="0,0,24,8">
              <TextBlock Text="Girar" Margin="0,0,0,4"/>
              <ComboBox x:Name="cbPdfAngulo" Width="200" SelectedIndex="0">
                <ComboBoxItem Content="90° para a direita"/>
                <ComboBoxItem Content="180°"/>
                <ComboBoxItem Content="90° para a esquerda"/>
              </ComboBox>
            </StackPanel>
            <StackPanel x:Name="optNivel" Margin="0,0,24,8">
              <TextBlock Text="Compressão" Margin="0,0,0,4"/>
              <ComboBox x:Name="cbPdfNivel" Width="260" SelectedIndex="0">
                <ComboBoxItem Content="Recomendada (boa qualidade)"/>
                <ComboBoxItem Content="Forte (arquivo bem menor)"/>
                <ComboBoxItem Content="Leve (qualidade de impressão)"/>
              </ComboBox>
            </StackPanel>
            <StackPanel x:Name="optTexto" Margin="0,0,24,8">
              <TextBlock Text="Texto da marca d'água" Margin="0,0,0,4"/>
              <TextBox x:Name="tbPdfTexto" Width="260" Text="CONFIDENCIAL"/>
            </StackPanel>
            <StackPanel x:Name="optPosicao" Margin="0,0,24,8">
              <TextBlock Text="Onde colocar o número" Margin="0,0,0,4"/>
              <ComboBox x:Name="cbPdfPos" Width="220" SelectedIndex="0">
                <ComboBoxItem Content="Embaixo, no centro"/>
                <ComboBoxItem Content="Embaixo, à direita"/>
              </ComboBox>
            </StackPanel>
            <StackPanel x:Name="optSenha" Margin="0,0,24,8">
              <TextBlock x:Name="tPdfSenhaLbl" Text="Senha" Margin="0,0,0,4"/>
              <PasswordBox x:Name="pbPdfSenha" Width="220" Background="#0FFFFFFF" Foreground="#FFFFFF" BorderBrush="#17FFFFFF" CaretBrush="#FFFFFF" Padding="8,6"/>
            </StackPanel>
          </WrapPanel>
          <ProgressBar x:Name="pbPdf" Visibility="Collapsed"/>
          <TextBlock x:Name="tPdfStatus" Style="{DynamicResource Sub}" Margin="0,0,0,10"/>
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnPdfExecutar" Content="Executar" Padding="22,8"/>
            <Button x:Name="btnPdfCancelar" Content="Cancelar" Style="{DynamicResource Ghost}" Visibility="Collapsed"/>
            <Button x:Name="btnPdfAbrir" Content="Mostrar resultado" Style="{DynamicResource Ghost}" Visibility="Collapsed"/>
          </StackPanel>
        </StackPanel>
      </Border>
    </StackPanel>

    <!-- ===================== BAIXAR VÍDEOS ===================== -->
    <StackPanel x:Name="spCvDl" Visibility="Collapsed">
      <Border Style="{DynamicResource Card}">
        <StackPanel>
          <DockPanel Margin="0,0,0,10">
            <Border Background="#1E1E22" BorderBrush="#2E2E34" BorderThickness="1" CornerRadius="10" Padding="3" VerticalAlignment="Center">
              <StackPanel Orientation="Horizontal">
                <Button x:Name="btnDlModoUm" Content="Um link" Margin="0" MinHeight="30" Padding="14,4"/>
                <Button x:Name="btnDlModoVarios" Content="Vários links" Margin="0" MinHeight="30" Padding="14,4"/>
                <Button x:Name="btnDlModoNav" Content="Navegador" Margin="0" MinHeight="30" Padding="14,4"/>
                <Button x:Name="btnDlModoTor" Content="Torrent" Margin="0" MinHeight="30" Padding="14,4"/>
              </StackPanel>
            </Border>
            <TextBlock x:Name="tDlModoDica" Style="{DynamicResource Sub}" FontSize="13" VerticalAlignment="Center" Margin="12,0,0,0"/>
          </DockPanel>
          <StackPanel x:Name="spDlTor" Visibility="Collapsed">
            <DockPanel>
              <Button x:Name="btnTorAdd" DockPanel.Dock="Right" Content="Adicionar" Margin="8,0,0,0" Padding="22,6"/>
              <Button x:Name="btnTorArq" DockPanel.Dock="Right" Content="Escolher .torrent" Style="{DynamicResource Ghost}" Margin="8,0,0,0"/>
              <Button x:Name="btnTorColar" DockPanel.Dock="Right" Content="Colar" Style="{DynamicResource Ghost}" Margin="8,0,0,0"/>
              <TextBox x:Name="tbTor" VerticalContentAlignment="Center" MinHeight="34"/>
            </DockPanel>
            <TextBlock x:Name="tTorStatus" Foreground="#C5C5C5" TextWrapping="Wrap" Margin="0,8,0,0"><TextBlock.Style><Style TargetType="TextBlock"><Style.Triggers><Trigger Property="Text" Value=""><Setter Property="Visibility" Value="Collapsed"/></Trigger></Style.Triggers></Style></TextBlock.Style></TextBlock>
            <WrapPanel Margin="0,8,0,0">
              <TextBlock Text="Baixar até" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="0,0,8,8"/>
              <ComboBox x:Name="cbTorDown" Width="120" VerticalAlignment="Center" Margin="0,0,18,8"/>
              <TextBlock Text="Enviar até" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="0,0,8,8"/>
              <ComboBox x:Name="cbTorUp" Width="120" VerticalAlignment="Center" Margin="0,0,18,8"/>
              <CheckBox x:Name="chkTorParar" Content="Parar de compartilhar quando terminar" VerticalAlignment="Center" Margin="0,0,0,8" ToolTip="Desmarcado: continua enviando até devolver o mesmo tanto que baixou"/>
            </WrapPanel>
            <DockPanel>
              <Button x:Name="btnTorPasta" DockPanel.Dock="Right" Content="Abrir a pasta" Style="{DynamicResource Ghost}" Margin="8,0,0,0"/>
              <TextBlock x:Name="tTorPasta" Style="{DynamicResource Sub}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
            </DockPanel>
          </StackPanel>
          <StackPanel x:Name="spDlVarios" Visibility="Collapsed">
            <DockPanel Margin="0,0,0,8">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                <Button x:Name="btnDlColarVarios" Content="Colar" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
                <Button x:Name="btnDlAbrirLista" Content="Abrir lista (.txt)" Style="{DynamicResource Ghost}" Margin="0"/>
              </StackPanel>
              <TextBlock x:Name="tDlLinksInfo" Style="{DynamicResource Sub}" FontSize="12" VerticalAlignment="Center"/>
            </DockPanel>
            <TextBox x:Name="tbDlLinks" AcceptsReturn="True" TextWrapping="NoWrap" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" Height="130" FontSize="13"/>
            <TextBlock Text="Formato para todos" FontWeight="SemiBold" Margin="0,12,0,4"/>
            <WrapPanel x:Name="wpDlFmtTodos"/>
            <WrapPanel Margin="0,8,0,0">
              <Button x:Name="btnDlAdicionar" Content="Adicionar à fila" Padding="22,8"/>
              <TextBlock Text="Baixar" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="8,0,8,8"/>
              <ComboBox x:Name="cbDlPorVez" Width="60" VerticalAlignment="Center" Margin="0,0,8,8"><ComboBoxItem Content="1"/><ComboBoxItem Content="2"/><ComboBoxItem Content="3"/></ComboBox>
              <TextBlock Text="por vez" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="0,0,16,8"/>
              <TextBlock x:Name="tDlPastaVarios" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="0,0,0,8"/>
            </WrapPanel>
          </StackPanel>
          <Border x:Name="bdDlClip" Visibility="Collapsed" Background="#1460CDFF" BorderBrush="#4D60CDFF" BorderThickness="1" CornerRadius="10" Padding="12,6" Margin="0,0,0,10">
            <DockPanel>
              <Button x:Name="btnDlClipBaixar" DockPanel.Dock="Right" Content="Baixar este" Margin="8,0,0,0"/>
              <TextBlock x:Name="tDlClip" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
            </DockPanel>
          </Border>
          <DockPanel x:Name="dpDlUm">
            <Button x:Name="btnDlAnalisar" DockPanel.Dock="Right" Content="Analisar" Margin="8,0,0,0" Padding="22,6"/>
            <Button x:Name="btnDlColar" DockPanel.Dock="Right" Content="Colar" Style="{DynamicResource Ghost}" Margin="8,0,0,0"/>
            <TextBox x:Name="tbDlUrl" VerticalContentAlignment="Center" MinHeight="34"/>
          </DockPanel>
          <WrapPanel x:Name="wpDlPre" Margin="0,8,0,0"/>
          <StackPanel x:Name="spDlNav" Visibility="Collapsed">
            <DockPanel Margin="0,8,0,8">
              <Button x:Name="btnNavVoltar" DockPanel.Dock="Left" Content="&#xE72B;" FontFamily="{DynamicResource Icons}" ToolTip="Voltar" Style="{DynamicResource Ghost}" Margin="0,0,6,0" Padding="12,6"/>
              <Button x:Name="btnNavAvancar" DockPanel.Dock="Left" Content="&#xE72A;" FontFamily="{DynamicResource Icons}" ToolTip="Avançar" Style="{DynamicResource Ghost}" Margin="0,0,6,0" Padding="12,6"/>
              <Button x:Name="btnNavRecarregar" DockPanel.Dock="Left" Content="&#xE72C;" FontFamily="{DynamicResource Icons}" ToolTip="Recarregar" Style="{DynamicResource Ghost}" Margin="0,0,6,0" Padding="12,6"/>
              <Button x:Name="btnNavInicio" DockPanel.Dock="Left" Content="Sites" ToolTip="Voltar para a lista de sites" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
              <Button x:Name="btnNavBaixar" DockPanel.Dock="Right" Content="Baixar este vídeo" Margin="8,0,0,0" Padding="18,6"/>
              <TextBox x:Name="tbNavUrl" VerticalContentAlignment="Center" MinHeight="34" ToolTip="Endereço do site ou o que você quer procurar"/>
            </DockPanel>
            <Border x:Name="bdNav" Height="300" Background="#14000000" BorderBrush="#17FFFFFF" BorderThickness="1">
              <Grid x:Name="gdNav">
                <StackPanel x:Name="spNavInicio" VerticalAlignment="Center" HorizontalAlignment="Center" MaxWidth="680" Margin="16,8">
                  <WrapPanel x:Name="wpNavSites" HorizontalAlignment="Center"/>
                  <TextBlock x:Name="tNavInicio" Style="{DynamicResource Sub}" TextAlignment="Center" Margin="0,12,0,8"/>
                  <Button x:Name="btnNavLimpar" Content="Sair das contas e limpar os dados" Style="{DynamicResource Ghost}" HorizontalAlignment="Center" FontSize="12" Margin="0"/>
                </StackPanel>
              </Grid>
            </Border>
            <DockPanel Margin="0,8,0,0">
              <Button x:Name="btnNavMarcar" DockPanel.Dock="Left" Content="Marcar vários" ToolTip="Marque vários vídeos ou torrents da página e baixe todos juntos" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
              <Button x:Name="btnNavMarcados" DockPanel.Dock="Left" Content="Baixar marcados" Visibility="Collapsed" Margin="0,0,8,0"/>
              <Button x:Name="btnNavDesmarcar" DockPanel.Dock="Left" Content="Desmarcar" Visibility="Collapsed" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
              <Button x:Name="btnNavFila" DockPanel.Dock="Right" Content="Ver downloads" Style="{DynamicResource Ghost}" Margin="8,0,0,0"/>
              <StackPanel VerticalAlignment="Center">
                <TextBlock x:Name="tNavStatus" FontSize="12" TextTrimming="CharacterEllipsis"/>
                <TextBlock x:Name="tNavFila" Style="{DynamicResource Sub}" FontSize="12" TextWrapping="NoWrap" TextTrimming="CharacterEllipsis"/>
              </StackPanel>
            </DockPanel>
            <TextBlock Text="Baixe só o que é seu ou que você tem permissão para salvar." Style="{DynamicResource Sub}" FontSize="11" Margin="0,4,0,0"/>
          </StackPanel>
          <Expander x:Name="exDlAv" Header="Opções avançadas (login do navegador, modo turbo)" Margin="0,10,0,0" Foreground="#C5C5C5">
          <StackPanel>
          <WrapPanel Margin="0,6,0,0">
            <CheckBox x:Name="cbDlCookies" Content="Usar o login do navegador" VerticalAlignment="Center"/>
            <ComboBox x:Name="cbDlNav" Width="130" VerticalAlignment="Center" Margin="0,0,12,0" SelectedIndex="0">
              <ComboBoxItem Content="Firefox"/>
              <ComboBoxItem Content="Edge"/>
              <ComboBoxItem Content="Chrome"/>
              <ComboBoxItem Content="Brave"/>
              <ComboBoxItem Content="Opera"/>
            </ComboBox>
            <TextBlock Text="Para Stories, posts privados e vídeos que pedem login. O Firefox costuma funcionar melhor." Style="{DynamicResource Sub}" FontSize="12" VerticalAlignment="Center"/>
          </WrapPanel>
          <WrapPanel Margin="0,6,0,0">
            <CheckBox x:Name="cbDlTurbo" Content="Modo turbo" VerticalAlignment="Center"/>
            <TextBlock x:Name="tDlTurbo" Style="{DynamicResource Sub}" FontSize="12" VerticalAlignment="Center"/>
          </WrapPanel>
          </StackPanel>
          </Expander>
          <TextBlock x:Name="tDlStatus" Style="{DynamicResource Sub}" Margin="0,8,0,0"/>
        </StackPanel>
      </Border>
      <Border x:Name="bdDlPlaylist" Style="{DynamicResource Card}" Visibility="Collapsed">
        <StackPanel>
          <DockPanel Margin="0,0,0,6">
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
              <Button x:Name="btnDlPlTodos" Content="Marcar todos" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
              <Button x:Name="btnDlPlNenhum" Content="Desmarcar" Style="{DynamicResource Ghost}" Margin="0"/>
            </StackPanel>
            <TextBlock x:Name="tDlPlTitulo" FontWeight="SemiBold" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
          </DockPanel>
          <ScrollViewer MaxHeight="320" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="spDlPlItens"/></ScrollViewer>
        </StackPanel>
      </Border>
      <Border x:Name="bdDlInfo" Style="{DynamicResource Card}" Visibility="Collapsed">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition/></Grid.ColumnDefinitions>
          <Border Width="240" Height="135" CornerRadius="6" Background="#14FFFFFF" Margin="0,0,18,0" VerticalAlignment="Top" ClipToBounds="True">
            <Image x:Name="imgDlThumb" Stretch="UniformToFill"/>
          </Border>
          <StackPanel Grid.Column="1">
            <TextBlock x:Name="tDlSite" Style="{DynamicResource Sub}" FontSize="12"/>
            <TextBlock x:Name="tDlTitulo" FontSize="17" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,2,0,10"/>
            <TextBlock Text="Formato" FontWeight="SemiBold" Margin="0,0,0,4"/>
            <WrapPanel x:Name="wpDlFmt" Margin="0,0,0,10"/>
            <Border x:Name="bdDlTrecho" Visibility="Collapsed" Background="#1E1E22" CornerRadius="12" Padding="14,10" Margin="0,0,12,10">
              <StackPanel>
                <CheckBox x:Name="chkDlTrecho" Content="Baixar só um trecho (vale para vídeo e para áudio)"/>
                <StackPanel x:Name="spDlTrechoCtl" Visibility="Collapsed"/>
                <TextBlock x:Name="tDlTrechoDica" Visibility="Collapsed" Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,6,0,0" Text="Digite o tempo (1:05 ou 65) ou arraste as bolinhas. Só o trecho é baixado, então fica mais rápido."/>
              </StackPanel>
            </Border>
            <Border x:Name="bdDlCarro" Visibility="Collapsed" Background="#1E1E22" BorderBrush="#2F5A72" BorderThickness="1" CornerRadius="12" Padding="14,10" Margin="0,0,12,10">
              <StackPanel>
                <TextBlock Text="Feito para tocar na central multimídia do carro" FontWeight="SemiBold"/>
                <TextBlock Style="{DynamicResource Sub}" FontSize="12" Margin="0,4,0,8" Text="Baixa e já converte para H.264 + AAC (o formato que quase toda central lê), 30 quadros, cabendo em 1280×720 sem distorcer. Nome sem acentos nem símbolos. Salva na pasta Carro."/>
                <StackPanel Orientation="Horizontal">
                  <TextBlock Text="Resolução" VerticalAlignment="Center" Margin="0,0,8,0"/>
                  <ComboBox x:Name="cbDlCarroRes" Width="200"><ComboBoxItem Content="720p (recomendado)"/><ComboBoxItem Content="480p (centrais antigas)"/></ComboBox>
                </StackPanel>
              </StackPanel>
            </Border>
            <WrapPanel>
              <Button x:Name="btnDlBaixar" Content="Baixar" Padding="26,8"/>
              <TextBlock Text="Salvar em:" Style="{DynamicResource Sub}" VerticalAlignment="Center" Margin="8,0,8,8"/>
              <TextBlock x:Name="tDlPasta" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" MaxWidth="320" Margin="0,0,10,8"/>
              <Button x:Name="btnDlPasta" Content="Alterar" Style="{DynamicResource Ghost}"/>
            </WrapPanel>
          </StackPanel>
        </Grid>
      </Border>
      <StackPanel x:Name="spTor" Visibility="Collapsed">
        <TextBlock Margin="0,6,12,8"><Run Text="Torrents" FontSize="16" FontWeight="SemiBold"/><Run x:Name="rTorResumo" Text="" Foreground="#9A9AA5" FontSize="12"/></TextBlock>
        <TextBlock x:Name="tTorVazio" Text="Nenhum torrent ainda." Style="{DynamicResource Sub}" Margin="0,0,0,12"/>
        <StackPanel x:Name="spTorFila"/>
        <TextBlock Text="Os outros participantes do torrent veem o seu endereço de internet (IP). Baixe só conteúdo livre ou que você tem direito de baixar: filmes, músicas e programas protegidos sem autorização são ilegais." Style="{DynamicResource Sub}" FontSize="12" TextWrapping="Wrap" Margin="0,8,12,0"/>
      </StackPanel>
      <StackPanel x:Name="spDlVideos">
      <DockPanel Margin="0,6,12,8">
        <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
          <Button x:Name="btnDlPausar" Content="Pausar fila" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
          <Button x:Name="btnDlPendrive" Content="Copiar prontos para o pendrive" Style="{DynamicResource Ghost}" Margin="0,0,8,0"/>
          <Button x:Name="btnDlLimpar" Content="Limpar concluídos" Style="{DynamicResource Ghost}" Margin="0"/>
        </StackPanel>
        <TextBlock VerticalAlignment="Center"><Run Text="Downloads" FontSize="16" FontWeight="SemiBold"/><Run x:Name="rDlResumo" Text="" Foreground="#9A9AA5" FontSize="12"/></TextBlock>
      </DockPanel>
      <TextBlock x:Name="tDlVazio" Text="Nenhum download ainda." Style="{DynamicResource Sub}" Margin="0,0,0,12"/>
      <StackPanel x:Name="spDlFila"/>
      <TextBlock Text="Baixe só vídeos seus ou que você tem permissão para salvar. Os termos do YouTube e de outras redes não permitem baixar conteúdo de terceiros." Style="{DynamicResource Sub}" FontSize="12" Margin="0,8,12,0"/>
      </StackPanel>
    </StackPanel>
  </StackPanel>
</ScrollViewer>
'@

# ---------------------------------------------------------------- Configuração (pastas de saída)
function Load-CvCfg {
    $c = @{
        PastaConv = Join-Path $env:USERPROFILE 'Downloads\Odin\Convertidos'
        PastaDl   = Join-Path $env:USERPROFILE 'Downloads\Odin\Vídeos'
        Nav       = 0
        Cookies   = $false
        Turbo     = $true
    }
    try { if (Test-Path $script:CvCfgFile) { $j = Get-Content $script:CvCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json; foreach ($p in $j.PSObject.Properties) { $c[$p.Name] = $p.Value } } } catch {}
    $script:CvCfg = $c
}
# pasta de páginas ou de abas e documento: página Documentos; o resto: Converter
function Test-CvRecente([string]$p, [string]$fam) { $t = Get-CvTipo ([IO.Path]::GetExtension($p).TrimStart('.').ToLower()) 'midia'; $(if ($t) { 'midia' } else { 'doc' }) -eq $fam }
function Show-CvRecentes {
    $wpCvRecentes.Children.Clear()
    $fam = Get-CvFamPagina
    $l = @(@($script:CvCfg.Recentes) | Where-Object { $_ -and (Test-Path -LiteralPath $_) -and (Test-CvRecente "$_" $fam) })
    $spCvRecentes.Visibility = if ($l.Count) { 'Visible' } else { 'Collapsed' }
    foreach ($p in $l) { $b = New-Object Windows.Controls.Button; $b.Style = $script:CvWin.FindResource('Ghost'); $b.Margin = '0,0,6,6'; $b.Tag = $p; $b.ToolTip = "$p`nClique: mostrar na pasta · Botão direito: copiar o arquivo"
        $n = [IO.Path]::GetFileName($p); if ($n.Length -gt 30) { $n = $n.Substring(0, 29) + '…' }; $b.Content = $n
        $b.Add_Click({ param($s) Start-Process explorer.exe "/select,`"$($s.Tag)`"" })
        $b.Add_MouseRightButtonUp({ param($s) try { $c = New-Object Collections.Specialized.StringCollection; [void]$c.Add([string]$s.Tag); [Windows.Clipboard]::SetFileDropList($c); Log 'Arquivo copiado: é só colar no WhatsApp, e-mail ou pasta.' } catch {} })
        [void]$wpCvRecentes.Children.Add($b) }
}
function Save-CvCfg {
    try {
        New-Item -ItemType Directory -Force -Path (Split-Path $script:CvCfgFile) | Out-Null
        [pscustomobject]$script:CvCfg | ConvertTo-Json -Depth 5 | Set-Content $script:CvCfgFile -Encoding UTF8
    } catch {}
}
function Pick-CvPasta([string]$desc, [string]$atual) {
    $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = $desc
    if ($atual -and (Test-Path $atual)) { $d.SelectedPath = $atual }
    if ($d.ShowDialog() -eq 'OK') { return $d.SelectedPath }; $null
}
function Show-CvArquivo([string]$p) {
    if (-not $p) { return }
    if (Test-Path -LiteralPath $p -PathType Leaf) { Start-Process explorer.exe "/select,`"$p`"" }
    elseif (Test-Path -LiteralPath $p) { Start-Process explorer.exe "`"$p`"" }
}
function Set-CvPastaLabels { $tCvPasta.Text = $script:CvCfg.PastaConv; $tDlPasta.Text = $script:CvCfg.PastaDl; $tTorPasta.Text = "Salvar em: $(Get-TorPasta)" }

# ---------------------------------------------------------------- Motores
$script:CvOficiais = @('ffmpeg', 'ytdlp', 'aria2')   # baixados e conferidos pelo ROdin; os outros têm instalador próprio (vão para Arquivos de Programas)
function Find-CvExe([string]$exe, [string]$chave = '') {
    if ($script:PendRaiz) { $pm = Get-ChildItem -LiteralPath (Join-Path $script:PendRaiz 'motores') -Recurse -Filter $exe -File -EA SilentlyContinue | Select-Object -First 1; if ($pm) { return $pm.FullName } }
    if ($chave -in $script:CvOficiais) { $a = Get-MotorOficial $chave; if ($a) { return $a } }
    $cand = @(Get-Command $exe -CommandType Application -All -EA SilentlyContinue | ForEach-Object { $_.Source })
    foreach ($g in @("$env:ProgramFiles\WinGet\Links\$exe", "$env:ProgramFiles\WinGet\Packages\*\$exe", "$env:ProgramFiles\WinGet\Packages\*\*\bin\$exe",
        "$env:ProgramFiles\ImageMagick*\$exe", "$env:ProgramFiles\LibreOffice\program\$exe",
        "$env:ProgramFiles\qpdf*\bin\$exe", "$env:ProgramFiles\gs\gs*\bin\$exe", "$env:ProgramFiles\Tesseract-OCR\$exe", "${env:ProgramFiles(x86)}\Tesseract-OCR\$exe")) {
        $cand += @(Get-ChildItem -Path $g -EA SilentlyContinue | Sort-Object FullName -Descending | ForEach-Object { $_.FullName })
    }
    foreach ($c in $cand) { $a = Get-MotorSeguro $c ([IO.Path]::GetFileNameWithoutExtension($exe)); if ($a) { return $a } }
    $null
}
function Check-CvMotores {
    # recarrega o PATH (o winget pode ter acabado de instalar algo)
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    foreach ($k in $script:CvMotores.Keys) { $script:CvT[$k] = Find-CvExe $script:CvMotores[$k].Exe $k }
    $script:CvT.ffprobe = if ($script:CvT.ffmpeg) { Join-Path (Split-Path $script:CvT.ffmpeg) 'ffprobe.exe' } else { $null }
    Show-CvMotores
    # refaz os cartões do PDF com o resultado da verificação (antes o aviso aparecia mesmo com o motor instalado)
    try { if ($spPdfGrupos) { Build-PdfTools $(if ($tbPdfBusca) { $tbPdfBusca.Text } else { '' }) } } catch {}
}
$script:CvMotPorAba = @{ conv = @('ffmpeg', 'magick'); pdf = @('soffice', 'gs', 'qpdf', 'magick', 'tess'); dl = @('ytdlp', 'ffmpeg', 'aria2') }
function Show-CvMotores {
    $wpCvMotores.Children.Clear()
    $falta = 0; $chaves = @($script:CvMotores.Keys); if ($script:CvTab -and $script:CvMotPorAba[$script:CvTab]) { $chaves = @($script:CvMotPorAba[$script:CvTab]) }
    $nomeAba = @{ conv = 'do Converter'; pdf = 'de Documentos'; dl = 'de Downloads' }[[string]$script:CvTab]
    foreach ($k in $chaves) {
        $m = $script:CvMotores[$k]; $ok = [bool]$script:CvT[$k]; if (-not $ok -and -not $m.Opcional) { $falta++ }
        $bd = New-Object Windows.Controls.Border; $bd.CornerRadius = 12; $bd.Padding = '10,4'; $bd.Margin = '0,4,8,0'; $bd.Background = Brush '#14FFFFFF'
        $bd.ToolTip = if ($ok) { "Instalado · usado para $($m.Para)`n$($script:CvT[$k])" } else { "Falta · usado para $($m.Para)" }
        $tb = New-Object Windows.Controls.TextBlock; $tb.FontSize = 12
        $ic = New-Object Windows.Documents.Run; $ic.Text = if ($ok) { [string][char]0xE73E } else { [string][char]0xE711 }; $ic.FontFamily = $script:CvWin.FindResource('Icons')
        $ic.Foreground = if ($ok) { Brush '#6CCB5F' } else { Brush '#9D9D9D' }
        $tx = New-Object Windows.Documents.Run; $tx.Text = '  ' + $m.Nome + $(if ($m.Opcional -and -not $ok) { ' (opcional)' } else { '' }); if (-not $ok) { $tx.Foreground = Brush '#C5C5C5' }
        [void]$tb.Inlines.Add($ic); [void]$tb.Inlines.Add($tx); $bd.Child = $tb
        [void]$wpCvMotores.Children.Add($bd)
    }
    $btnCvInstalar.Visibility = if ($falta) { 'Visible' } else { 'Collapsed' }
    $obr = @($chaves | Where-Object { -not $script:CvMotores[$_].Opcional }); $tot = $obr.Count; $tem = @($obr | Where-Object { $script:CvT[$_] }).Count
    $tCvMotChip.Visibility = 'Visible'
    if ($falta) { $bdCvMotores.Visibility = 'Visible'; $tCvMotChip.Text = "▲ Motores $($nomeAba): $tem de $tot · Instalar o que falta"; $tCvMotChip.Foreground = Brush '#F5B83D' }
    else { $bdCvMotores.Visibility = 'Collapsed'; $tCvMotChip.Text = "✓ Motores $($nomeAba): $tot de $tot instalados  ·  ver / atualizar"; $tCvMotChip.Foreground = Brush '#9D9D9D' }
}
function Test-CvWinget {
    if (Get-Command winget -EA SilentlyContinue) { return $true }
    Show-Aviso "O winget não foi encontrado.`nInstale o 'Instalador de Aplicativos' pela Microsoft Store e tente de novo."
    $false
}
function Install-CvMotores([string[]]$keys) {
    if (-not $keys) { return }
    if ($script:Portatil -and $script:JobPenMotores) {
        $port = @($keys | Where-Object { $script:PenMotores.Contains($_) })
        if ($port.Count) { Start-Task 'Baixar motores para o pendrive' $script:JobPenMotores @{ Dir = (Join-Path $script:PendRaiz 'motores'); Keys = $port; Lista = $script:PenMotores; Fun = $script:MotorFuncoes.ToString(); Volta = 'port' }; Log 'Baixando para o pendrive (nada é instalado neste PC). Quando terminar, clique em Verificar de novo.' }
        $keys = @($keys | Where-Object { -not $script:PenMotores.Contains($_) })
        if (-not $keys.Count) { return }
        if (-not (Confirm ("Estes motores não têm versão portátil e seriam instalados neste computador: " + (@($keys | ForEach-Object { $script:CvMotores[$_].Nome }) -join ', ') + ". Instalar?"))) { return }
    }
    $of = @($keys | Where-Object { $_ -in $script:CvOficiais })
    if ($of.Count) { Start-MotorOficial $of 'CvMotoresOk'; $keys = @($keys | Where-Object { $_ -notin $script:CvOficiais }) }
    if (-not $keys.Count -or -not (Test-CvWinget)) { return }
    $cmd = (@($keys | ForEach-Object { "winget install --id $($script:CvMotores[$_].Id) -e --accept-package-agreements --accept-source-agreements" }) -join '; ')
    Start-Console 'ROdin - instalando motores do Conversor' $cmd
    Log 'Instalando motores do Conversor. Quando a janela terminar, clique em "Verificar de novo".'
}
function Update-CvMotores {
    $keys = @($script:CvMotores.Keys | Where-Object { $script:CvT[$_] })
    if (-not $keys.Count) { Log 'Nenhum motor instalado ainda.'; return }
    $of = @($keys | Where-Object { $_ -in $script:CvOficiais })
    if ($of.Count -and -not $script:Portatil) { Start-MotorOficial $of 'CvMotoresOk' }
    elseif ($of.Count) { Start-Task 'Baixar motores para o pendrive' $script:JobPenMotores @{ Dir = (Join-Path $script:PendRaiz 'motores'); Keys = $of; Lista = $script:PenMotores; Fun = $script:MotorFuncoes.ToString(); Volta = 'port' } }
    $keys = @($keys | Where-Object { $_ -notin $script:CvOficiais })
    if (-not $keys.Count -or -not (Test-CvWinget)) { return }
    $cmd = (@($keys | ForEach-Object { "winget upgrade --id $($script:CvMotores[$_].Id) -e --accept-package-agreements --accept-source-agreements" }) -join '; ')
    Start-Console 'ROdin - atualizando motores do Conversor' $cmd
}
function Need-CvMotor([string[]]$keys) {
    $falta = @($keys | Where-Object { -not $script:CvT[$_] })
    if ($falta.Count) { Check-CvMotores; $falta = @($keys | Where-Object { -not $script:CvT[$_] }) }
    if (-not $falta.Count) { return $true }
    $nomes = Join-CvNomes $falta
    if (Confirm "Para isso o Conversor precisa de: $nomes.`n`nBaixar agora? É gratuito e vem das fontes oficiais.") { Install-CvMotores $falta }
    $false
}

# ---------------------------------------------------------------- Abas
function Set-CvTab([string]$t) {
    $script:CvTab = $t
    try { Show-CvMotores } catch {}
    if ($t -eq 'dl') { try { $cl = ([Windows.Clipboard]::GetText()).Trim()
        if ($cl -match '^(?i)magnet:\?' -and $cl -ne $script:DlUltimoLink) { $mg = Get-TorMagnet $cl; if ($mg) { $tDlClip.Text = "Torrent copiado: $($mg.Nome)"; $btnDlClipBaixar.Tag = $cl; $bdDlClip.Visibility = 'Visible' } }
        elseif ($cl -match '^https?://\S+$' -and $cl -ne $script:DlUltimoLink -and $cl -ne $tbDlUrl.Text.Trim()) { $tDlClip.Text = "Link copiado: $cl"; $btnDlClipBaixar.Tag = $cl; $bdDlClip.Visibility = 'Visible' } else { $bdDlClip.Visibility = 'Collapsed' } } catch {} }
    if ($t -ne 'conv') { Hide-CvCorte }
    $bdCvDocModo.Visibility = if ($t -eq 'pdf') { 'Visible' } else { 'Collapsed' }
    $ferr = $script:CvDocModo -eq 'ferr'
    $spCvConv.Visibility = if ($t -eq 'conv' -or ($t -eq 'pdf' -and -not $ferr)) { 'Visible' } else { 'Collapsed' }
    $spCvPdf.Visibility  = if ($t -eq 'pdf' -and $ferr) { 'Visible' } else { 'Collapsed' }
    Set-CvSegmento @(@($btnCvDocConv, (-not $ferr)), @($btnCvDocFerr, $ferr))
    if ($t -ne 'dl') { Update-CvPagina }
    $spCvDl.Visibility   = if ($t -eq 'dl')   { 'Visible' } else { 'Collapsed' }
    $ghost = $script:CvWin.FindResource('Ghost')
    foreach ($p in @(@($btnCvTabConv, 'conv'), @($btnCvTabPdf, 'pdf'), @($btnCvTabDl, 'dl'))) {
        if ($p[1] -eq $t) { $p[0].ClearValue([Windows.FrameworkElement]::StyleProperty) } else { $p[0].Style = $ghost }
    }
    if ($script:CvNoMenu) { try { $spCvAbas.Visibility = 'Collapsed'; $tCvTitulo.Text = switch ($t) { 'conv' { 'Converter' } 'pdf' { 'Documentos' } 'dl' { 'Downloads' } } } catch {} }
    $tCvSub.Text = switch ($t) {
        'conv' { 'Vídeo, áudio e imagem. Tudo é processado no seu PC, offline e sem limite de tamanho.' }
        'pdf'  { 'Word, planilhas, apresentações e PDF. Funciona sem internet, e seus arquivos não saem do PC.' }
        'dl'   { 'Vídeos do YouTube, Instagram, Facebook, TikTok e centenas de outros sites, e torrents.' }
    }
    try { Update-NavCabecalho } catch {}
    if ($t -eq 'dl') {
        try { Open-TorAba } catch {}
        try { $c = ([Windows.Clipboard]::GetText()).Trim() } catch { $c = '' }
        if ($script:DlModo -ne 'nav' -and $c -match '^https?://\S+$' -and $c -ne $script:DlUltimoLink -and -not $tbDlUrl.Text.Trim() -and $script:CvT.ytdlp) {
            $script:DlUltimoLink = $c; $tbDlUrl.Text = $c; Start-DlAnalise
        }
    }
}

# ---------------------------------------------------------------- Linha da fila (usada no Converter e nos Downloads)
# ---------------------------------------------------------------- Trecho (início/fim) usado no corte do Converter e do Baixar vídeos
function ConvertFrom-Tempo([string]$t) {
    $t = "$t".Trim().Replace(',', '.'); if (-not $t) { return $null }
    $s = 0.0
    foreach ($x in @($t -split ':')) { $v = 0.0; if (-not [double]::TryParse($x, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$v)) { return $null }; $s = $s * 60 + $v }
    $s
}
function Format-Tempo([double]$s) {
    $s = [math]::Max(0, $s); $h = [int][math]::Floor($s / 3600); $m = [int][math]::Floor(($s % 3600) / 60); $ss = [int][math]::Floor($s % 60)
    $dec = [int][math]::Floor(($s - [math]::Floor($s)) * 10 + 0.0001)
    $r = if ($h) { '{0}:{1:00}:{2:00}' -f $h, $m, $ss } else { '{0}:{1:00}' -f $m, $ss }
    if ($dec) { $r += ',' + $dec }
    $r
}
# ---------------------------------------------------------------- Player do corte (toca dentro do ROdin; ffplay como reserva)
$script:TrechoPlay = @{ C = $null; Fim = 0.0; Ini = 0.0; Src = $null; Aberto = $null; Tocando = $false }
function Get-TrechoFaixa($c, [string]$a) {
    switch ($a) { 'I' { @($c.Ini, [math]::Min($c.Fim, $c.Ini + 5)) } 'F' { @([math]::Max($c.Ini, $c.Fim - 5), $c.Fim) } default { @($c.Ini, $c.Fim) } }
}
function Start-TrechoPlay($c, [string]$a) {
    if ($c.Dur -le 0) { return }
    $fx = Get-TrechoFaixa $c $a
    if (-not $c.Src) {
        # a fonte ainda não está pronta (ex.: link do site): pede e toca quando chegar
        if ($c.ObterSrc) { $c.Pendente = $a; $c.TP.Text = 'Preparando o player...'; & $c.ObterSrc $c } else { $c.TP.Text = 'Nada para tocar.' }
        return
    }
    if (-not $script:CvPlayer) {
        $script:CvPlayer = New-Object Windows.Media.MediaPlayer; $script:CvPlayer.Volume = 1.0
        $script:CvPlayer.Add_MediaOpened({ $p = $script:TrechoPlay; if ($p.C) { $script:CvPlayer.Position = [TimeSpan]::FromSeconds($p.Ini); $script:CvPlayer.Play(); $p.Tocando = $true; $script:CvPlayTimer.Start() } })
        $script:CvPlayer.Add_MediaFailed({ param($s, $e) $p = $script:TrechoPlay; $p.Aberto = $null; Start-TrechoFfplay })
        $script:CvPlayTimer = New-Object Windows.Threading.DispatcherTimer; $script:CvPlayTimer.Interval = [TimeSpan]::FromMilliseconds(80)
        $script:CvPlayTimer.Add_Tick({ Update-TrechoPlay })
    }
    $p = $script:TrechoPlay; $p.C = $c; $p.Ini = [double]$fx[0]; $p.Fim = [double]$fx[1]; $p.Src = $c.Src
    $c.TP.Text = 'Abrindo...'
    if ($p.Aberto -eq $c.Src) { $script:CvPlayer.Position = [TimeSpan]::FromSeconds($p.Ini); $script:CvPlayer.Play(); $p.Tocando = $true; $script:CvPlayTimer.Start() }
    else { $p.Aberto = $c.Src; $p.Tocando = $false; try { $script:CvPlayer.Open([Uri]$c.Src) } catch { $p.Aberto = $null; Start-TrechoFfplay } }
}
function Update-TrechoPlay {
    $p = $script:TrechoPlay; $c = $p.C; if (-not $c -or -not $p.Tocando) { return }
    $pos = $script:CvPlayer.Position.TotalSeconds
    if ($pos -ge $p.Fim -or ($script:CvPlayer.NaturalDuration.HasTimeSpan -and $pos -ge $script:CvPlayer.NaturalDuration.TimeSpan.TotalSeconds - 0.05)) { Stop-TrechoPlay; return }
    $w = $c.Cv.ActualWidth
    if ($w -gt 0 -and $c.Dur -gt 0) { $c.Ph.Visibility = 'Visible'; [Windows.Controls.Canvas]::SetLeft($c.Ph, $pos / $c.Dur * $w - 1); [Windows.Controls.Canvas]::SetTop($c.Ph, 0); $c.Ph.Height = [math]::Max(20, $c.Cv.ActualHeight) }
    $c.TP.Text = "tocando $(Format-Tempo $pos)"
}
function Stop-TrechoPlay {
    $p = $script:TrechoPlay
    try { if ($script:CvPlayer) { $script:CvPlayer.Pause() } } catch {}
    try { if ($script:CvPlayTimer) { $script:CvPlayTimer.Stop() } } catch {}
    $p.Tocando = $false
    if ($p.C) { $p.C.Ph.Visibility = 'Collapsed'; if ($p.C.TP.Text -like 'tocando*' -or $p.C.TP.Text -eq 'Abrindo...') { $p.C.TP.Text = '' } }
}
# reserva: quando o player do Windows não abre o formato (MKV, WEBM, FLAC...), usa o ffplay se existir
function Start-TrechoFfplay {
    $p = $script:TrechoPlay; $c = $p.C; if (-not $c) { return }
    $fp = if ($script:CvT.ffmpeg) { Join-Path (Split-Path $script:CvT.ffmpeg) 'ffplay.exe' } else { $null }
    if (-not $fp -or -not (Test-Path -LiteralPath $fp)) { $c.TP.Text = 'O player do Windows não abre esse formato (e o ffplay não está instalado).'; return }
    Start-Process -FilePath $fp -ArgumentList @('-hide_banner', '-autoexit', '-window_title', 'ROdin · trecho', '-ss', (Format-Seg $p.Ini), '-t', (Format-Seg ($p.Fim - $p.Ini)), "`"$($p.Src)`"")
    $c.TP.Text = 'Tocando numa janela do ffplay.'
}
function Format-Seg([double]$s) { $s.ToString('0.###', [Globalization.CultureInfo]::InvariantCulture) }
function New-TrechoCtl {
    $c = @{ Dur = 0.0; Ini = 0.0; Fim = 0.0; Arrasto = $null }
    $root = New-Object Windows.Controls.StackPanel
    $g = New-Object Windows.Controls.Grid; $g.Height = 34; $g.Margin = '9,10,9,4'
    $wave = New-Object Windows.Controls.Canvas; $wave.IsHitTestVisible = $false; $wave.ClipToBounds = $true
    $cv = New-Object Windows.Controls.Canvas; $cv.Background = [Windows.Media.Brushes]::Transparent; $cv.Cursor = 'Hand'
    [void]$g.Children.Add($wave); [void]$g.Children.Add($cv)
    $bar = New-Object Windows.Shapes.Rectangle; $bar.Height = 4; $bar.RadiusX = 2; $bar.RadiusY = 2; $bar.Fill = Brush '#3A3A42'
    $sel = New-Object Windows.Shapes.Rectangle; $sel.Height = 4; $sel.RadiusX = 2; $sel.RadiusY = 2; $sel.Fill = Brush $AccentHex
    $k1 = New-Object Windows.Shapes.Ellipse; $k2 = New-Object Windows.Shapes.Ellipse
    foreach ($k in @($k1, $k2)) { $k.Width = 18; $k.Height = 18; $k.Fill = Brush '#FFFFFF'; $k.Stroke = Brush $AccentHex; $k.StrokeThickness = 3 }
    $ph = New-Object Windows.Shapes.Rectangle; $ph.Width = 2; $ph.Height = 30; $ph.Fill = Brush '#FCE100'; $ph.Visibility = 'Collapsed'; $ph.IsHitTestVisible = $false
    foreach ($e in @($bar, $sel, $k1, $k2, $ph)) { [void]$cv.Children.Add($e) }
    $cv.Focusable = $true; $cv.FocusVisualStyle = $null
    $row = New-Object Windows.Controls.WrapPanel; $row.Margin = '0,4,0,0'
    $mk = { param($t) $tb = New-Object Windows.Controls.TextBlock; $tb.Text = $t; $tb.VerticalAlignment = 'Center'; $tb.Margin = '0,0,8,0'; $tb }
    $tI = New-Object Windows.Controls.TextBox; $tI.Width = 80; $tI.Margin = '0,0,14,0'; $tI.ToolTip = 'Início (ex.: 1:05 ou 65)'
    $tF = New-Object Windows.Controls.TextBox; $tF.Width = 80; $tF.Margin = '0,0,14,0'; $tF.ToolTip = 'Fim (ex.: 2:30)'
    $tD = New-Object Windows.Controls.TextBlock; $tD.VerticalAlignment = 'Center'; $tD.FontSize = 12; $tD.Foreground = Brush '#9A9AA5'
    [void]$row.Children.Add((& $mk 'Início')); [void]$row.Children.Add($tI); [void]$row.Children.Add((& $mk 'Fim')); [void]$row.Children.Add($tF); [void]$row.Children.Add($tD)
    # player para conferir o ponto do corte
    $pl = New-Object Windows.Controls.Border; $pl.Background = Brush '#26262B'; $pl.CornerRadius = 10; $pl.Padding = '10,8'; $pl.Margin = '0,10,0,0'
    $pw = New-Object Windows.Controls.WrapPanel
    $bts = @{}
    foreach ($b in @(@('T', ([string][char]0x25B6 + '  Ouvir o trecho'), 'Toca do Início até o Fim'), @('I', ([string][char]0x25B6 + '  Início (5 s)'), 'Toca os 5 primeiros segundos do trecho'), @('F', ([string][char]0x25B6 + '  Fim (5 s)'), 'Toca os 5 últimos segundos do trecho'), @('P', ([string][char]0x25A0 + '  Parar'), 'Parar'))) {
        $bt = New-Object Windows.Controls.Button; $bt.Content = $b[1]; $bt.ToolTip = $b[2]; $bt.Margin = '0,0,8,4'; $bt.Tag = @{ C = $c; A = $b[0] }
        if ($b[0] -ne 'T') { $bt.Style = $script:CvWin.FindResource('Ghost') }
        $bt.Add_Click({ param($s, $e) if ($s.Tag.A -eq 'P') { Stop-TrechoPlay } else { Start-TrechoPlay $s.Tag.C $s.Tag.A } })
        [void]$pw.Children.Add($bt); $bts[$b[0]] = $bt
    }
    $tP = New-Object Windows.Controls.TextBlock; $tP.VerticalAlignment = 'Center'; $tP.FontSize = 12; $tP.Foreground = Brush '#9A9AA5'; $tP.Margin = '6,0,0,4'; [void]$pw.Children.Add($tP)
    $pd = New-Object Windows.Controls.TextBlock; $pd.FontSize = 12; $pd.Foreground = Brush '#9A9AA5'; $pd.TextWrapping = 'Wrap'; $pd.Margin = '0,4,0,0'
    $pd.Text = 'Clique numa bolinha e use as setas ' + [char]0x2190 + ' ' + [char]0x2192 + ' para mover 1 segundo (com Shift, 0,1 s). Depois ouça de novo para conferir.'
    $ps = New-Object Windows.Controls.StackPanel; [void]$ps.Children.Add($pw); [void]$ps.Children.Add($pd); $pl.Child = $ps
    [void]$root.Children.Add($g); [void]$root.Children.Add($row); [void]$root.Children.Add($pl)
    $c.Root = $root; $c.Cv = $cv; $c.Wave = $wave; $c.Bar = $bar; $c.Sel = $sel; $c.K1 = $k1; $c.K2 = $k2; $c.TI = $tI; $c.TF = $tF; $c.TD = $tD
    $c.Ph = $ph; $c.TP = $tP; $c.Src = $null; $c.Ultimo = 'I'
    $cv.Tag = $c; $tI.Tag = @{ C = $c; Q = 'I' }; $tF.Tag = @{ C = $c; Q = 'F' }
    $cv.Add_SizeChanged({ param($s, $e) Update-TrechoVis $s.Tag })
    $cv.Add_MouseLeftButtonDown({ param($s, $e)
        $c = $s.Tag; if ($c.Dur -le 0) { return }
        $t = Get-TrechoT $c $e.GetPosition($s).X
        $c.Arrasto = if ([math]::Abs($t - $c.Ini) -le [math]::Abs($t - $c.Fim)) { 'I' } else { 'F' }
        $c.Ultimo = $c.Arrasto; [void]$s.Focus()
        Set-TrechoPonto $c $c.Arrasto $t; [void]$s.CaptureMouse() })
    # setas movem a última bolinha usada: 1 s, ou 0,1 s com Shift
    $cv.Add_KeyDown({ param($s, $e)
        $c = $s.Tag; if ($c.Dur -le 0 -or $e.Key -notin @('Left', 'Right')) { return }
        $p = if ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Shift) { 0.1 } else { 1.0 }; if ($e.Key -eq 'Left') { $p = -$p }
        $q = if ($c.Ultimo) { $c.Ultimo } else { 'I' }
        Set-TrechoPonto $c $q ($(if ($q -eq 'I') { $c.Ini } else { $c.Fim }) + $p); $e.Handled = $true })
    $cv.Add_MouseMove({ param($s, $e) $c = $s.Tag; if ($c.Arrasto -and $e.LeftButton -eq 'Pressed') { Set-TrechoPonto $c $c.Arrasto (Get-TrechoT $c $e.GetPosition($s).X) } })
    $cv.Add_MouseLeftButtonUp({ param($s, $e) $s.Tag.Arrasto = $null; $s.ReleaseMouseCapture() })
    foreach ($tb in @($tI, $tF)) {
        $tb.Add_GotFocus({ param($s, $e) $s.Tag.C.Ultimo = $s.Tag.Q })
        $tb.Add_LostFocus({ param($s, $e) $v = ConvertFrom-Tempo $s.Text; if ($null -ne $v) { Set-TrechoPonto $s.Tag.C $s.Tag.Q $v } else { Update-TrechoVis $s.Tag.C } })
        $tb.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { $v = ConvertFrom-Tempo $s.Text; if ($null -ne $v) { Set-TrechoPonto $s.Tag.C $s.Tag.Q $v }; $e.Handled = $true } })
    }
    $c
}
function Get-TrechoT($c, [double]$x) { $w = $c.Cv.ActualWidth; if ($w -le 0 -or $c.Dur -le 0) { return 0.0 }; [math]::Max(0.0, [math]::Min($c.Dur, $x / $w * $c.Dur)) }
function Set-TrechoPonto($c, [string]$q, [double]$t) {
    $t = [math]::Max(0.0, [math]::Min($c.Dur, $t)); $min = [math]::Min(1.0, $c.Dur)
    if ($q -eq 'I') { $c.Ini = [math]::Max(0.0, [math]::Min($t, $c.Fim - $min)) } else { $c.Fim = [math]::Min($c.Dur, [math]::Max($t, $c.Ini + $min)) }
    Update-TrechoVis $c
}
function Set-TrechoDur($c, [double]$d) { $c.Dur = [math]::Max(0.0, $d); $c.Ini = 0.0; $c.Fim = $c.Dur; $c.Wave.Children.Clear(); Update-TrechoVis $c }
function Test-TrechoInteiro($c) { $c.Ini -lt 0.5 -and $c.Fim -gt $c.Dur - 0.5 }
function Update-TrechoVis($c) {
    $w = $c.Cv.ActualWidth; $h = $c.Cv.ActualHeight; if ($h -le 0) { $h = 34 }
    $y = $h / 2
    if ($w -gt 0) {
        $c.Bar.Width = $w; [Windows.Controls.Canvas]::SetTop($c.Bar, $y - 2)
        $x1 = if ($c.Dur -gt 0) { $c.Ini / $c.Dur * $w } else { 0 }; $x2 = if ($c.Dur -gt 0) { $c.Fim / $c.Dur * $w } else { $w }
        [Windows.Controls.Canvas]::SetLeft($c.Sel, $x1); [Windows.Controls.Canvas]::SetTop($c.Sel, $y - 2); $c.Sel.Width = [math]::Max(0, $x2 - $x1)
        [Windows.Controls.Canvas]::SetLeft($c.K1, $x1 - 9); [Windows.Controls.Canvas]::SetTop($c.K1, $y - 9)
        [Windows.Controls.Canvas]::SetLeft($c.K2, $x2 - 9); [Windows.Controls.Canvas]::SetTop($c.K2, $y - 9)
        if ($c.Niveis -and -not $c.Wave.Children.Count) { Draw-TrechoOndas $c }
    }
    if (-not $c.TI.IsKeyboardFocused) { $c.TI.Text = Format-Tempo $c.Ini }
    if (-not $c.TF.IsKeyboardFocused) { $c.TF.Text = Format-Tempo $c.Fim }
    $c.TD.Text = if ($c.Dur -gt 0) { "trecho de $(Format-Tempo ($c.Fim - $c.Ini)) de $(Format-Tempo $c.Dur)" } else { '' }
}
# ondas do som atrás da barra (níveis de 0 a 1)
function Draw-TrechoOndas($c) {
    $c.Wave.Children.Clear(); $n = @($c.Niveis).Count; $w = $c.Cv.ActualWidth; $h = $c.Cv.ActualHeight
    if (-not $n -or $w -le 0 -or $h -le 0) { return }
    $bw = $w / $n; $cor = Brush '#4D9A9AA5'
    for ($i = 0; $i -lt $n; $i++) {
        $v = [math]::Max(0.06, [math]::Min(1.0, [double]$c.Niveis[$i])); $bh = $v * ($h - 2)
        $r = New-Object Windows.Shapes.Rectangle; $r.Width = [math]::Max(1, $bw - 1); $r.Height = $bh; $r.Fill = $cor; $r.RadiusX = 1; $r.RadiusY = 1
        [Windows.Controls.Canvas]::SetLeft($r, $i * $bw); [Windows.Controls.Canvas]::SetTop($r, ($h - $bh) / 2); [void]$c.Wave.Children.Add($r)
    }
}
function New-CvRow([string]$badge, [string]$titulo, [string]$sub) {
    $bd = New-Object Windows.Controls.Border; $bd.Style = $script:CvWin.FindResource('Card'); $bd.Margin = '0,0,12,8'; $bd.Padding = '14,10'
    $g = New-Object Windows.Controls.Grid
    foreach ($w in @('A', 'S', 'A')) {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = if ($w -eq 'S') { New-Object Windows.GridLength(1, [Windows.GridUnitType]::Star) } else { [Windows.GridLength]::Auto }
        [void]$g.ColumnDefinitions.Add($cd)
    }
    $bg = New-Object Windows.Controls.Border; $bg.Width = 44; $bg.Height = 44; $bg.CornerRadius = 8; $bg.Background = Brush '#1AFFFFFF'; $bg.Margin = '0,0,14,0'; $bg.VerticalAlignment = 'Center'
    $bt = New-Object Windows.Controls.TextBlock; $bt.Text = $badge; $bt.FontSize = 11; $bt.FontWeight = 'Bold'; $bt.HorizontalAlignment = 'Center'; $bt.VerticalAlignment = 'Center'; $bg.Child = $bt
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'; [Windows.Controls.Grid]::SetColumn($sp, 1)
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $titulo; $t1.FontWeight = 'SemiBold'; $t1.TextTrimming = 'CharacterEllipsis'
    $pb = New-Object Windows.Controls.ProgressBar; $pb.Margin = '0,6,0,6'; $pb.Visibility = 'Collapsed'
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $sub; $t2.FontSize = 12; $t2.Foreground = Brush '#C5C5C5'; $t2.TextTrimming = 'CharacterEllipsis'; $t2.Margin = '0,2,0,0'
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($pb); [void]$sp.Children.Add($t2)
    $right = New-Object Windows.Controls.StackPanel; $right.Orientation = 'Horizontal'; $right.VerticalAlignment = 'Center'; $right.Margin = '14,0,0,0'; [Windows.Controls.Grid]::SetColumn($right, 2)
    [void]$g.Children.Add($bg); [void]$g.Children.Add($sp); [void]$g.Children.Add($right); $bd.Child = $g
    @{ Badge = $bg; BadgeTxt = $bt; Border = $bd; Bar = $pb; Status = $t2; Right = $right; Title = $t1 }
}
function New-CvBtn([string]$txt, [string]$estilo, [object]$tag, [scriptblock]$acao) {
    $b = New-Object Windows.Controls.Button; $b.Content = $txt; $b.Tag = $tag
    if ($estilo) { $b.Style = $script:CvWin.FindResource($estilo) }
    $b.Margin = '8,0,0,0'
    $b.Add_Click($acao); $b
}

# ---------------------------------------------------------------- Converter
function Get-CvTipo([string]$ext, [string]$fam = '') {
    if (-not $ext) { return $null }
    foreach ($k in $script:CvTipos.Keys) { if ((-not $fam -or $script:CvTipos[$k].Fam -eq $fam) -and (' ' + $script:CvTipos[$k].Ext + ' ').Contains(" $ext ")) { return $k } }
    $null
}
# Página aberta: 'midia' no Converter, 'doc' em Documentos. A fila é uma lista só, e cada página mostra a sua parte.
function Get-CvFamPagina { if ($script:CvTab -eq 'pdf') { 'doc' } else { 'midia' } }
$script:CvRodando = @{ midia = $false; doc = $false }
$script:CvDocModo = 'conv'
$script:CvFmtAba = @{ midia = 'Vídeo'; doc = 'Documento' }
# Botões lado a lado em que só um fica marcado
function Set-CvSegmento([object[]]$pares) {
    foreach ($p in $pares) {
        if ($p[1]) { $p[0].Style = $script:CvWin.FindResource('Ghost'); $p[0].ClearValue([Windows.Controls.Control]::FontFamilyProperty); $p[0].ClearValue([Windows.Controls.Control]::FontSizeProperty); $p[0].ClearValue([Windows.Controls.Control]::ForegroundProperty); $p[0].FontWeight = 'SemiBold' }
        else { $p[0].Style = $script:CvWin.FindResource('IconBtn'); $p[0].FontFamily = $script:CvWin.FontFamily; $p[0].Foreground = Brush '#B9B9C2'; $p[0].FontWeight = 'Normal' }
        $p[0].FontSize = 13
    }
}
function Get-CvFmtSel { $s = [string]$script:CvCfg[$(if ((Get-CvFamPagina) -eq 'doc') { 'FmtDoc' } else { 'FmtMidia' })]; if ($s -and $script:CvFmtInfo[$s]) { $s } elseif ((Get-CvFamPagina) -eq 'doc') { 'PDF' } else { 'MP4' } }
function Get-CvPendentes([string]$fam) { @($script:CvFila | Where-Object { $_.Fam -eq $fam -and $_.Estado -in 'fila', 'erro' }) }
function Set-CvFmt([string]$fmt) {
    $fam = Get-CvFamPagina; $script:CvCfg[$(if ($fam -eq 'doc') { 'FmtDoc' } else { 'FmtMidia' })] = $fmt; Save-CvCfg
    foreach ($f in @(Get-CvPendentes $fam)) { if (@($f.Combo.Items) -contains $fmt) { $f.Combo.SelectedItem = $fmt } }
    Update-CvFmt
}
# Quadro "Converter para": todos os formatos da página. Com arquivos na fila, os que não servem para eles ficam apagados.
function Update-CvFmt {
    $fam = Get-CvFamPagina; $sel = Get-CvFmtSel; $grupos = $script:CvGrupos[$fam]
    $spCvFmtAbas.Children.Clear(); $wpCvFmt.Children.Clear(); $pares = @(); $aba = $script:CvFmtAba[$fam]
    foreach ($g in $grupos) {
        $b = New-Object Windows.Controls.Button; $b.Margin = '0'; $b.MinHeight = 30; $b.Padding = '14,4'; $b.Tag = $g[0]; $b.Content = "$($g[0])  $(@($g[1] -split ' ').Count)"
        $b.Add_Click({ param($s) $script:CvFmtAba[(Get-CvFamPagina)] = [string]$s.Tag; Update-CvFmt }); [void]$spCvFmtAbas.Children.Add($b); $pares += , @($b, ($g[0] -eq $aba))
    }
    Set-CvSegmento $pares
    $pend = @(Get-CvPendentes $fam); $serve = @{}; foreach ($f in $pend) { foreach ($o in $f.Combo.Items) { $serve[[string]$o] = 1 } }
    foreach ($g in $grupos) {
        if ($g[0] -ne $aba) { continue }
        foreach ($fm in @($g[1] -split ' ')) {
            $i = $script:CvFmtInfo[$fm]; $on = $fm -eq $sel; $rot = Get-CvRotulo $fm
            $b = New-Object Windows.Controls.Button; $b.Style = $script:CvWin.FindResource('Ghost'); $b.Margin = '0,0,6,6'; $b.Padding = '10,5'; $b.MinHeight = 46; $b.Tag = $fm
            [Windows.Automation.AutomationProperties]::SetName($b, "Converter para $rot, $($i[1])")
            $sp = New-Object Windows.Controls.StackPanel; $sp.Width = 101
            $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $rot; $t1.FontWeight = 'SemiBold'; $t1.FontSize = 13
            $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = if ($fam -eq 'doc' -and $fm -eq 'PNG') { 'Mais nítido' } else { $i[1] }; $t2.FontSize = 11; $t2.Foreground = Brush '#B9B9C2'; $t2.TextTrimming = 'CharacterEllipsis'
            [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2); $b.Content = $sp
            if ($on) { $b.Background = Brush $AccentSel; $b.BorderBrush = Brush $AccentHex; $t1.Foreground = Brush $AccentHex }
            elseif ($pend.Count -and -not $serve[$fm]) { $b.Opacity = 0.4; $b.ToolTip = 'Os arquivos da fila não viram este formato.' }
            $b.Add_Click({ param($s) Set-CvFmt ([string]$s.Tag) }); [void]$wpCvFmt.Children.Add($b)
        }
    }
    $tCvFmtAgora.Text = if ($pend.Count) { "$(Get-CvRotulo $sel) em $(@($pend | Where-Object { [string]$_.Combo.SelectedItem -eq $sel }).Count) de $($pend.Count)" } else { "Escolhido: $(Get-CvRotulo $sel)" }
    $bdCvCarro.Visibility = if ($fam -eq 'midia' -and ($sel -eq 'MP4-720P' -or @($pend | Where-Object { [string]$_.Combo.SelectedItem -eq 'MP4-720P' }).Count)) { 'Visible' } else { 'Collapsed' }
}
function Update-CvPagina {
    $fam = Get-CvFamPagina
    foreach ($f in $script:CvFila) { $f.Row.Border.Visibility = if ($f.Fam -eq $fam) { 'Visible' } else { 'Collapsed' } }
    $btnCvCortar.Visibility = if ($fam -eq 'midia') { 'Visible' } else { 'Collapsed' }; $btnCvSendTo.Visibility = $btnCvCortar.Visibility
    $oque = if ($fam -eq 'midia') { 'Vídeo, áudio ou imagem, inclusive fotos RAW de câmera.' } else { 'Word, Excel, PowerPoint, LibreOffice, PDF, texto, HTML ou imagem.' }
    $tCvDropSub.Text = $oque + $(if ($script:CvAdmin) { "`nCopie no Explorer e aperte Ctrl+V aqui. Como administrador, arrastar não funciona." } else { ' Também dá para colar com Ctrl+V.' })
    Update-CvFila
    try { Show-CvRecentes } catch {}
}
function Update-CvBotoes { $r = $script:CvRodando[(Get-CvFamPagina)]; $btnCvConverter.IsEnabled = -not $r; $btnCvCancelar.Visibility = if ($r) { 'Visible' } else { 'Collapsed' } }
function Select-CvArquivos([string]$titulo = 'Arquivos aceitos', [string]$exts = '') {
    $fam = Get-CvFamPagina; if (-not $exts) { $exts = @($script:CvTipos.Values | Where-Object { $_.Fam -eq $fam } | ForEach-Object { $_.Ext }) -join ' ' }
    $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Multiselect = $true
    $d.Filter = "$titulo|$((@($exts -split ' ' | Select-Object -Unique | ForEach-Object { "*.$_" }) -join ';'))|Todos os arquivos|*.*"
    if ($d.ShowDialog()) { Add-CvArquivos $d.FileNames }
}
# Filtro do ffmpeg para multimídia: cabe na caixa 1280x720 (ou 854x480), lados pares, 30 quadros, cores yuv420p
function Get-CarroFiltro([int]$h) {
    $w = if ($h -le 480) { 854 } else { 1280 }; $h = if ($h -le 480) { 480 } else { 720 }
    "scale=w='min($w,iw)':h='min($h,ih)':force_original_aspect_ratio=decrease,scale=trunc(iw/2)*2:trunc(ih/2)*2,fps=30,format=yuv420p"
}
function Get-CvArgs([string]$motor, [string]$fmt) {
    $par = @('-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2')
    if ($motor -eq 'ffmpeg') {
        switch ($fmt) {
            'MP4'  { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '23', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart') }
            'MP4-MENOR' { return @('-vf', 'scale=w=min(1280\,iw):h=-2', '-c:v', 'libx264', '-preset', 'medium', '-crf', '28', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '96k', '-movflags', '+faststart') }
            # H.264 até 720p para central multimídia: cabe em 1280x720 (ou 854x480) sem distorcer, vídeo em pé incluso
            'MP4-720P' { return @('-vf', (Get-CarroFiltro (Get-DlCarroH)), '-c:v', 'libx264', '-profile:v', 'main', '-level', '3.1', '-preset', 'medium', '-crf', '23', '-c:a', 'aac', '-b:a', '128k', '-ar', '44100', '-ac', '2', '-movflags', '+faststart') }
            'MP4-CARRO' { return @('-vf', (Get-CarroFiltro (Get-DlCarroH)), '-c:v', 'libx264', '-profile:v', 'main', '-level', '3.1', '-preset', 'medium', '-crf', '23', '-c:a', 'aac', '-b:a', '128k', '-ar', '44100', '-ac', '2', '-movflags', '+faststart') }
            'MP4-H265' { return $par + @('-c:v', 'libx265', '-preset', 'medium', '-crf', '26', '-tag:v', 'hvc1', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart') }
            'MP4-AV1' { return $par + @('-c:v', 'libsvtav1', '-preset', '8', '-crf', '32', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart') }
            'MOV-PRORES' { return $par + @('-c:v', 'prores_ks', '-profile:v', '3', '-pix_fmt', 'yuv422p10le', '-c:a', 'pcm_s16le') }
            'M4V'  { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '23', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart', '-f', 'mp4') }
            'AVI'  { return $par + @('-c:v', 'mpeg4', '-vtag', 'xvid', '-q:v', '4', '-pix_fmt', 'yuv420p', '-c:a', 'libmp3lame', '-b:a', '192k') }
            'WMV'  { return $par + @('-c:v', 'wmv2', '-q:v', '4', '-pix_fmt', 'yuv420p', '-c:a', 'wmav2', '-b:a', '192k') }
            # MPEG-2 só aceita alguns valores de quadros por segundo: 29,97 serve para todos
            'MPG'  { return $par + @('-r', '30000/1001', '-c:v', 'mpeg2video', '-q:v', '4', '-pix_fmt', 'yuv420p', '-c:a', 'mp2', '-b:a', '192k', '-ar', '48000', '-ac', '2') }
            'VOB'  { return @('-vf', 'scale=720:480:force_original_aspect_ratio=decrease:force_divisible_by=2,pad=720:480:(ow-iw)/2:(oh-ih)/2,setsar=1', '-r', '30000/1001', '-c:v', 'mpeg2video', '-b:v', '6000k', '-maxrate', '8000k', '-bufsize', '1835k', '-pix_fmt', 'yuv420p', '-c:a', 'ac3', '-b:a', '192k', '-ar', '48000', '-f', 'vob') }
            'TS'   { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '23', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-f', 'mpegts') }
            'M2TS' { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '21', '-pix_fmt', 'yuv420p', '-c:a', 'ac3', '-b:a', '256k', '-ar', '48000', '-f', 'mpegts', '-mpegts_m2ts_mode', '1') }
            'FLV'  { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '23', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '128k', '-ar', '44100') }
            '3GP'  { return @('-vf', 'scale=640:640:force_original_aspect_ratio=decrease:force_divisible_by=2', '-r', '25', '-c:v', 'libx264', '-profile:v', 'baseline', '-level', '3.0', '-crf', '26', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '96k', '-ac', '2', '-ar', '44100') }
            'OGV'  { return $par + @('-c:v', 'libtheora', '-q:v', '7', '-pix_fmt', 'yuv420p', '-c:a', 'libvorbis', '-q:a', '5') }
            'WEBP' { return @('-vf', 'fps=15,scale=w=min(640\,iw):h=-2', '-c:v', 'libwebp_anim', '-quality', '70', '-loop', '0', '-an') }
            'AAC'  { return @('-vn', '-c:a', 'aac', '-b:a', '192k', '-f', 'adts') }
            'WMA'  { return @('-vn', '-c:a', 'wmav2', '-b:a', '192k') }
            'AC3'  { return @('-vn', '-c:a', 'ac3', '-b:a', '448k', '-ar', '48000') }
            'AIFF' { return @('-vn', '-c:a', 'pcm_s16be') }
            'MP2'  { return @('-vn', '-c:a', 'mp2', '-b:a', '256k', '-ar', '48000', '-ac', '2') }
            'MKA'  { return @('-vn', '-c:a', 'libopus', '-b:a', '160k', '-f', 'matroska') }
            'AMR'  { return @('-vn', '-c:a', 'libopencore_amrnb', '-b:a', '12.2k', '-ar', '8000', '-ac', '1') }
            'M4A-ALAC' { return @('-vn', '-c:a', 'alac') }
            'M4R'  { return @('-vn', '-c:a', 'aac', '-b:a', '192k', '-f', 'ipod') }
            'M4B'  { return @('-vn', '-c:a', 'aac', '-b:a', '128k', '-f', 'ipod') }
            'MOV'  { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '23', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k') }
            'MKV'  { return $par + @('-c:v', 'libx264', '-preset', 'medium', '-crf', '23', '-c:a', 'aac', '-b:a', '160k') }
            'WEBM' { return @('-c:v', 'libvpx-vp9', '-crf', '32', '-b:v', '0', '-row-mt', '1', '-pix_fmt', 'yuv420p', '-c:a', 'libopus', '-b:a', '128k') }
            'GIF'  { return @('-vf', 'fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse', '-loop', '0', '-an') }
            'MP3'  { return @('-vn', '-c:a', 'libmp3lame', '-q:a', '2') }
            'WAV'  { return @('-vn', '-c:a', 'pcm_s16le') }
            'M4A'  { return @('-vn', '-c:a', 'aac', '-b:a', '192k') }
            'OGG'  { return @('-vn', '-c:a', 'libvorbis', '-q:a', '5') }
            'FLAC' { return @('-vn', '-c:a', 'flac') }
            'OPUS' { return @('-vn', '-c:a', 'libopus', '-b:a', '128k') }
        }
    }
    if ($motor -eq 'magick') {
        switch ($fmt) {
            'JPG'  { return @('-auto-orient', '-background', 'white', '-flatten', '-quality', '90') }
            'JPG-MENOR' { return @('-auto-orient', '-background', 'white', '-flatten', '-resize', '1920x1920>', '-quality', '78') }
            'BMP'  { return @('-auto-orient', '-background', 'white', '-flatten') }
            'PCX'  { return @('-auto-orient', '-background', 'white', '-flatten') }
            'PPM'  { return @('-auto-orient', '-background', 'white', '-flatten') }
            'HEIC' { return @('-auto-orient', '-quality', '70') }
            'JXL'  { return @('-auto-orient', '-quality', '85') }
            'JP2'  { return @('-auto-orient', '-quality', '60') }
            'TIFF' { return @('-auto-orient', '-compress', 'LZW') }
            'DDS'  { return @('-auto-orient', '-define', 'dds:compression=dxt5') }
            'WEBP' { return @('-auto-orient', '-quality', '85') }
            'AVIF' { return @('-auto-orient', '-quality', '60') }
            'ICO'  { return @('-background', 'none', '-define', 'icon:auto-resize=256,128,64,48,32,16') }
        }
        return @('-auto-orient')
    }
    @()
}
function Update-CvFila {
    $fam = Get-CvFamPagina; $n = @($script:CvFila | Where-Object { $_.Fam -eq $fam }).Count
    $rCvFilaInfo.Text = if ($n) { "   $n arquivo$(if ($n -gt 1) { 's' })" } else { '' }
    $gdCvDrop.Visibility = if ($n) { 'Collapsed' } else { 'Visible' }
    $spCvComFila.Visibility = if ($n) { 'Visible' } else { 'Collapsed' }
    $btnCvLimpar.Visibility = if (@($script:CvFila | Where-Object { $_.Fam -eq $fam -and $_.Estado -eq 'ok' }).Count) { 'Visible' } else { 'Collapsed' }
    Update-CvBotoes
    Update-CvFmt
}
function Add-CvArquivos($paths) {
    $ign = New-Object System.Collections.ArrayList; $fam = Get-CvFamPagina; $outra = if ($fam -eq 'doc') { 'midia' } else { 'doc' }; $aqui = 0; $la = 0; $tipos = @{}
    $lista = foreach ($p in @($paths)) { $p = [string]$p; if (Test-Path -LiteralPath $p -PathType Container) { Get-ChildItem -LiteralPath $p -File -EA SilentlyContinue | ForEach-Object { $_.FullName } } else { $p } }
    foreach ($p in @($lista)) {
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
        $ext = [IO.Path]::GetExtension($p).TrimStart('.').ToLower()
        # o que não é desta página vai para a fila da outra
        $tipo = Get-CvTipo $ext $fam; if (-not $tipo) { $tipo = Get-CvTipo $ext $outra }
        if (-not $tipo) { [void]$ign.Add([IO.Path]::GetFileName($p)); continue }
        $inf = $script:CvTipos[$tipo]
        if (@($script:CvFila | Where-Object { $_.In -eq $p -and $_.Fam -eq $inf.Fam -and $_.Estado -ne 'ok' }).Count) { continue }
        if ($inf.Fam -eq $fam) { $aqui++; $tipos[$tipo] = 1 } else { $la++ }
        $saidas = @(Get-CvSaidas $tipo $ext)
        $script:CvSeq++; $id = "cv$($script:CvSeq)"
        $badge = $ext.ToUpper(); if ($badge.Length -gt 5) { $badge = $badge.Substring(0, 5) }
        $row = New-CvRow $badge ([IO.Path]::GetFileName($p)) ('{0} · pronto para converter' -f (Fmt (Get-Item -LiteralPath $p).Length))
        $cor = [Windows.Media.ColorConverter]::ConvertFromString($inf.Cor); $row.Badge.Background = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(0x40, $cor.R, $cor.G, $cor.B)); $row.Badge.ToolTip = $inf.Nome
        $lbl = New-Object Windows.Controls.TextBlock; $lbl.Text = 'para'; $lbl.Foreground = Brush '#C5C5C5'; $lbl.VerticalAlignment = 'Center'; $lbl.Margin = '0,0,8,0'
        $cb = New-Object Windows.Controls.ComboBox; $cb.Width = 136; $cb.MaxDropDownHeight = 420; foreach ($s in $saidas) { [void]$cb.Items.Add($s) }
        # o formato escolhido na página vale para quem aceita; os outros ficam com o padrão do tipo
        $quer = if ($inf.Fam -eq $fam) { Get-CvFmtSel } else { '' }; $cb.SelectedIndex = [math]::Max(0, [array]::IndexOf([string[]]$saidas, $quer))
        $ab = New-CvBtn 'Mostrar' 'Ghost' $id { param($s) $f = $script:CvFila | Where-Object { $_.Id -eq $s.Tag } | Select-Object -First 1; if ($f) { Show-CvArquivo $f.Out } }
        $ab.Visibility = 'Collapsed'; $ab.Margin = '8,0,0,0'
        $rm = New-CvBtn ([string][char]0xE711) 'IconBtn' $id { param($s) Remove-CvItem $s.Tag }
        $rm.ToolTip = 'Tirar da fila'; $rm.FontSize = 12
        $ct = $null
        if ($tipo -in @('video', 'audio')) {
            $ct = New-CvBtn ([string][char]0x2702 + ' Cortar') 'Ghost' $id { param($s) Show-CvCorte $s.Tag }
            $ct.Margin = '0,0,10,0'; $ct.ToolTip = 'Guardar só um trecho do vídeo ou do áudio'
            $ix = $cb.SelectedIndex; [void]$cb.Items.Insert(0, 'Original'); $cb.SelectedIndex = $ix + 1
        }
        foreach ($c in @($ct, $lbl, $cb, $ab, $rm)) { if ($c) { [void]$row.Right.Children.Add($c) } }
        [void]$script:CvFila.Add(@{ Id = $id; In = $p; Tipo = $tipo; Fam = $inf.Fam; Ext = $ext; Row = $row; Combo = $cb; Estado = 'fila'; Out = $null; BtnAbrir = $ab; BtnRm = $rm; BtnCorte = $ct; Corte = $null; Sub0 = $row.Status.Text })
        $cb.Add_SelectionChanged({ try { Update-CvEscolha } catch {} })
        [void]$spCvFila.Children.Add($row.Border)
    }
    if ($ign.Count) { Log ('Formato não suportado no Conversor: ' + ($ign -join ', ')) }
    # mostra a aba de formatos do que acabou de entrar
    if ($fam -eq 'midia' -and $tipos.Count -eq 1) {
        $cod = @($script:CvFila | Where-Object { $_.Fam -eq 'midia' })[-1].Combo.SelectedItem; $g = @($script:CvGrupos.midia | Where-Object { ($_[1] -split ' ') -contains $cod })
        $pref = @{ video = 'Vídeo'; audio = 'Áudio'; imagem = 'Imagem' }[[string]@($tipos.Keys)[0]]; $script:CvFmtAba.midia = if (@($g | Where-Object { $_[0] -eq $pref }).Count -or -not $g.Count) { $pref } else { $g[0][0] }
    }
    if ($la) {
        $nome = if ($fam -eq 'doc') { 'Converter' } else { 'Documentos' }
        Log "$la arquivo(s) foram para a fila da página $nome."
        if (-not $aqui) { $script:CvDocModo = 'conv'; $alvo = if ($fam -eq 'doc') { 'conv' } else { 'pdf' }; if (Get-Command Go-Page -EA SilentlyContinue) { Go-Page "pConversor|$alvo" } else { Set-CvTab $alvo } }
    }
    Update-CvPagina
}
function Update-CvEscolha { $pend = @(Get-CvPendentes (Get-CvFamPagina)); $sel = Get-CvFmtSel; if ($pend.Count) { $tCvFmtAgora.Text = "$(Get-CvRotulo $sel) em $(@($pend | Where-Object { [string]$_.Combo.SelectedItem -eq $sel }).Count) de $($pend.Count)" }; $u = @(Get-CvPendentes 'midia' | Where-Object { [string]$_.Combo.SelectedItem -eq 'MP4-720P' }).Count; $bdCvCarro.Visibility = if ((Get-CvFamPagina) -eq 'midia' -and ($u -or (Get-CvFmtSel) -eq 'MP4-720P')) { 'Visible' } else { 'Collapsed' } }
# ---------------------------------------------------------------- Cortar (Converter)
function Get-CvDuracao([string]$arq) {
    if (-not $script:CvT.ffprobe -or -not (Test-Path -LiteralPath $script:CvT.ffprobe)) { return 0.0 }
    try { $d = & $script:CvT.ffprobe -v error -show_entries format=duration -of 'default=nw=1:nk=1' $arq 2>$null | Select-Object -First 1; [double]::Parse("$d".Trim(), [Globalization.CultureInfo]::InvariantCulture) } catch { 0.0 }
}
function Show-CvCorte([string]$id) {
    $f = $script:CvFila | Where-Object { $_.Id -eq $id } | Select-Object -First 1; if (-not $f -or $f.Estado -eq 'rodando') { return }
    if (-not (Need-CvMotor @('ffmpeg'))) { return }
    $d = Get-CvDuracao $f.In
    if ($d -le 0) { Show-Aviso 'Não consegui ler a duração desse arquivo para cortar.' 'Cortar'; return }
    $script:CvCorteId = $id
    $tCvCorteTit.Text = "Cortar  $([IO.Path]::GetFileName($f.In))"
    Stop-TrechoPlay
    $c = $script:CvTrecho; $c.Niveis = $null; $c.Src = $f.In; $c.TP.Text = ''; Set-TrechoDur $c $d
    if ($f.Corte) { $c.Ini = $f.Corte.Ini; $c.Fim = $f.Corte.Fim; $rbCvCorteRapido.IsChecked = [bool]$f.Corte.Rapido; $rbCvCorteExato.IsChecked = -not $f.Corte.Rapido; Update-TrechoVis $c }
    $bdCvCorte.Visibility = 'Visible'; $bdCvCorte.BringIntoView()
    # ondas do som em segundo plano (pode levar alguns segundos em arquivos grandes)
    Start-Task 'Ler o som para o corte' {
        $n = 120; $taxa = [math]::Max(1, [int](8000 * $Arg.Dur / $n))
        $saida = & $Arg.Ff -hide_banner -nostats -i $Arg.In -vn -ac 1 -af "aresample=8000,asetnsamples=n=$($taxa):p=0,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level:file=-" -f null - 2>$null
        $nv = New-Object System.Collections.ArrayList
        foreach ($l in @($saida)) { if ("$l" -match 'RMS_level=(-?[\d\.]+|-inf)') { $db = if ($matches[1] -eq '-inf') { -90.0 } else { [double]::Parse($matches[1], [Globalization.CultureInfo]::InvariantCulture) }; [void]$nv.Add([math]::Max(0.0, ($db + 60) / 60)) } }
        Send 'CvOndas' @{ Id = $Arg.Id; Niveis = @($nv) }
    } @{ Ff = $script:CvT.ffmpeg; In = $f.In; Dur = $d; Id = $id }
}
function Set-CvCorteRotulo($f) {
    if ($f.Corte) {
        $modo = if ($f.Corte.Rapido) { 'rápido' } else { 'no ponto exato' }
        $f.Row.Status.Text = "$($f.Sub0) · corte $(Format-Tempo $f.Corte.Ini)–$(Format-Tempo $f.Corte.Fim) ($modo)"
        $f.BtnCorte.Content = [string][char]0x2702 + ' ' + (Format-Tempo ($f.Corte.Fim - $f.Corte.Ini))
    } else { $f.Row.Status.Text = $f.Sub0; $f.BtnCorte.Content = [string][char]0x2702 + ' Cortar' }
}
function Hide-CvCorte { Stop-TrechoPlay; $bdCvCorte.Visibility = 'Collapsed'; $script:CvCorteId = $null }
function Remove-CvItem([string]$id) {
    $f = $script:CvFila | Where-Object { $_.Id -eq $id } | Select-Object -First 1
    if (-not $f -or $f.Estado -eq 'rodando') { return }
    $spCvFila.Children.Remove($f.Row.Border); $script:CvFila.Remove($f); Update-CvFila
}
function Start-CvConversao {
    $fam = Get-CvFamPagina; if ($script:CvRodando[$fam]) { return }
    $pend = @(Get-CvPendentes $fam)
    if (-not $pend.Count) { Log 'Adicione arquivos na fila do Conversor primeiro.'; return }
    if (-not (Need-CvMotor @($pend | ForEach-Object { Get-CvPlanoMotores (Get-CvPlano $_.Tipo $_.Ext ([string]$_.Combo.SelectedItem)) } | Select-Object -Unique))) { return }
    $dir = $script:CvCfg.PastaConv
    try { New-Item -ItemType Directory -Force -Path $dir -EA Stop | Out-Null } catch { Log "Não consegui criar a pasta $dir"; return }
    $items = foreach ($f in $pend) {
        $fmt = [string]$f.Combo.SelectedItem; $ext = $f.Ext; $plano = Get-CvPlano $f.Tipo $ext $fmt; $m = $plano.Motor
        $f.Estado = 'rodando'; $f.Combo.IsEnabled = $false; $f.BtnRm.IsEnabled = $false; $f.Row.Status.Text = 'Na fila...'
        $f.Row.Bar.Visibility = 'Visible'; $f.Row.Bar.Value = 0; $f.Row.Bar.ClearValue([Windows.Controls.Control]::ForegroundProperty); $f.Row.Status.Foreground = Brush '#C5C5C5'
        $cArgs = @(Get-CvArgs $m $fmt); $extOut = $null; $corte = $null
        if ($fmt -eq 'Original') {
            $extOut = $ext
            $cArgs = if ($f.Corte -and $f.Corte.Rapido) { @('-c', 'copy', '-avoid_negative_ts', 'make_zero') } else { @('-map_metadata', '0') }
        }
        if ($f.Corte -and $m -eq 'ffmpeg') {
            $corte = @{ Ini = $f.Corte.Ini; Fim = $f.Corte.Fim; SIni = (Format-Seg $f.Corte.Ini); SDur = (Format-Seg ($f.Corte.Fim - $f.Corte.Ini)) }
        }
        @{ Id = $f.Id; In = $f.In; Base = [IO.Path]::GetFileNameWithoutExtension($f.In); Fmt = $fmt; Motor = $m; Dir = $(if ($script:CvCfg.Mesma) { Split-Path $f.In } else { $dir })
           Args = $cArgs; Sof = $plano.Sof; InF = $plano.In; Gs = $plano.Gs; Tx = $plano.Tx; ExtOut = $extOut; Corte = $corte
           Primeiro = ($m -eq 'magick' -and $ext -in @('gif', 'tif', 'tiff', 'ico', 'psd') -and $fmt -notin @('GIF', 'PDF') -and -not ($ext -eq 'gif' -and $fmt -eq 'WEBP')) }
    }
    $Sync["CvCancel_$fam"] = $false; $script:CvRodando[$fam] = $true; Update-CvBotoes
    Start-Task 'Converter arquivos' $script:CvJobConv @{ Items = @($items); T = $script:CvT.Clone(); Fam = $fam; Cancela = "CvCancel_$fam" }
}

# ---------------------------------------------------------------- PDF
# Nomes amigáveis dos motores: 'gs,tess' vira 'Ghostscript e Tesseract'
function Join-CvNomes([string[]]$keys) {
    $n = @(@($keys) | Where-Object { $_ } | ForEach-Object { if ($script:CvMotores.Contains($_)) { $script:CvMotores[$_].Nome } else { $_ } })
    if ($n.Count -le 1) { return ($n -join '') }
    (($n[0..($n.Count - 2)]) -join ', ') + ' e ' + $n[-1]
}
$script:PdfGrupo = 'Todas'
function Build-PdfTools([string]$filtro) {
    $spPdfGrupos.Children.Clear(); $spPdfFiltros.Children.Clear()
    foreach ($g in @('Todas') + @($script:PdfTools | ForEach-Object { $_.Grupo } | Select-Object -Unique)) {
        $b = New-Object Windows.Controls.Button; $b.Content = $g; $b.Tag = $g; $b.Style = $script:CvWin.FindResource('Ghost'); $b.Margin = '0,0,6,0'; $b.Padding = '14,4'; $b.MinHeight = 32; $b.FontSize = 13; $b.VerticalAlignment = 'Center'
        if ($g -eq $script:PdfGrupo) { $b.Background = Brush $AccentSel; $b.BorderBrush = Brush $AccentHex; $b.Foreground = Brush $AccentHex }
        $b.Add_Click({ param($s) $script:PdfGrupo = [string]$s.Tag; Build-PdfTools $tbPdfBusca.Text }); [void]$spPdfFiltros.Children.Add($b)
    }
    $q = "$filtro".Trim().ToLower()
    # a busca procura em todos os grupos
    $lista = @($script:PdfTools | Where-Object { if ($q) { "$($_.Nome) $($_.Desc) $($_.Grupo)".ToLower().Contains($q) } else { $script:PdfGrupo -in 'Todas', $_.Grupo } })
    if (-not $lista.Count) { $nx = New-Object Windows.Controls.TextBlock; $nx.Text = 'Nenhuma ferramenta com esse nome.'; $nx.Foreground = Brush '#9D9D9D'; [void]$spPdfGrupos.Children.Add($nx); return }
    $wp = New-Object Windows.Controls.WrapPanel; [void]$spPdfGrupos.Children.Add($wp)
    foreach ($t in $lista) {
        $b = New-Object Windows.Controls.Button; $b.Style = $script:CvWin.FindResource('Ghost'); $b.Height = 84; $b.Padding = '14,8'; $b.Margin = '0,0,10,10'; $b.Tag = $t.Id
        $faltaM = @(("$($t.Motor)" -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $script:CvT[$_] })
        $nomesM = Join-CvNomes $faltaM
        $semMotor = $faltaM.Count -gt 0; if ($semMotor) { $b.ToolTip = "Para usar, falta instalar: $nomesM (gratuito). Clique para abrir e instalar só o que falta." }
        $dp = New-Object Windows.Controls.DockPanel; $dp.Width = 276
        $bi = New-Object Windows.Controls.Border; $bi.Width = 42; $bi.Height = 42; $bi.CornerRadius = 12; $bi.Background = Brush $AccentSel; $bi.Margin = '0,0,12,0'; $bi.VerticalAlignment = 'Center'
        $ic = New-Object Windows.Controls.TextBlock; $ic.Text = [string][char][Convert]::ToInt32($t.G, 16); $ic.FontFamily = $script:CvWin.FindResource('Icons'); $ic.FontSize = 19; $ic.Foreground = Brush $AccentHex; $ic.HorizontalAlignment = 'Center'; $ic.VerticalAlignment = 'Center'; $bi.Child = $ic
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        $nm = New-Object Windows.Controls.TextBlock; $nm.Text = $t.Nome; $nm.FontWeight = 'SemiBold'
        $d = New-Object Windows.Controls.TextBlock; $d.Text = $t.Desc; $d.FontSize = 12; $d.Foreground = Brush '#C5C5C5'; $d.TextWrapping = 'Wrap'; $d.Margin = '0,2,0,0'
        if ($semMotor) { $d.Text = "Falta instalar: $nomesM"; $d.Foreground = Brush '#F5B83D' }
        [void]$sp.Children.Add($nm); [void]$sp.Children.Add($d); [void]$dp.Children.Add($bi); [void]$dp.Children.Add($sp); $b.Content = $dp
        $b.Add_Click({ param($s) Show-PdfTool $s.Tag })
        [void]$wp.Children.Add($b)
    }
}
function Show-PdfTool([string]$id) {
    $t = $script:PdfTools | Where-Object { $_.Id -eq $id } | Select-Object -First 1
    if (-not $t) { $script:PdfSel = $null; $bdPdfTool.Visibility = 'Collapsed'; $spPdfGrupos.Visibility = 'Visible'; $dpPdfTopo.Visibility = 'Visible'; return }
    $script:PdfSel = $t
    $spPdfGrupos.Visibility = 'Collapsed'; $dpPdfTopo.Visibility = 'Collapsed'; $bdPdfTool.Visibility = 'Visible'
    $tPdfNome.Text = $t.Nome; $tPdfDesc.Text = $t.Desc
    $tPdfAceita.Text = 'Aceita: ' + (($t.Ext -split ' ' | ForEach-Object { $_.ToUpper() }) -join ', ')
    $lvPdf.Items.Clear(); $tbPdfPaginas.Text = ''; $pbPdfSenha.Password = ''
    $optPaginas.Visibility = if ($t.Opt -match 'Paginas') { 'Visible' } else { 'Collapsed' }
    $optAngulo.Visibility = if ($t.Opt -match 'Angulo') { 'Visible' } else { 'Collapsed' }
    $optNivel.Visibility = if ($t.Opt -match 'Nivel') { 'Visible' } else { 'Collapsed' }
    $optSenha.Visibility = if ($t.Opt -match 'Senha') { 'Visible' } else { 'Collapsed' }
    $optTexto.Visibility = if ($t.Opt -match 'Texto') { 'Visible' } else { 'Collapsed' }
    $optPosicao.Visibility = if ($t.Opt -match 'Posicao') { 'Visible' } else { 'Collapsed' }
    $tPdfSenhaLbl.Text = if ($id -eq 'proteger') { 'Nova senha' } else { 'Senha atual do PDF' }
    $tPdfDicaPag.Text = switch ($id) {
        'dividir' { 'Ex.: 1-3,5. Deixe vazio para cada página virar um PDF.' }
        'remover' { 'Ex.: 2,5-7. Essas páginas saem do PDF.' }
        'girar'   { 'Ex.: 1,3. Deixe vazio para girar todas.' }
    }
    $btnPdfExecutar.Content = $t.Nome
    $pbPdf.Visibility = 'Collapsed'; $tPdfStatus.Text = ''; $btnPdfAbrir.Visibility = 'Collapsed'
}
function Add-PdfArquivos($paths) {
    if (-not $script:PdfSel) { return }
    $ok = ' ' + $script:PdfSel.Ext + ' '; $ign = 0
    foreach ($p in @($paths)) {
        $p = [string]$p
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
        $ext = [IO.Path]::GetExtension($p).TrimStart('.').ToLower()
        if (-not $ok.Contains(" $ext ")) { $ign++; continue }
        [void]$lvPdf.Items.Add([pscustomobject]@{ Nome = [IO.Path]::GetFileName($p); Tam = (Fmt (Get-Item -LiteralPath $p).Length); Path = $p })
    }
    if ($ign) { $tPdfStatus.Text = "$ign arquivo(s) ignorado(s): essa ferramenta não aceita esse formato." }
}
function Move-PdfItem([int]$d) {
    $i = $lvPdf.SelectedIndex; $j = $i + $d
    if ($i -lt 0 -or $j -lt 0 -or $j -ge $lvPdf.Items.Count) { return }
    $it = $lvPdf.Items[$i]; $lvPdf.Items.RemoveAt($i); $lvPdf.Items.Insert($j, $it); $lvPdf.SelectedIndex = $j
}
function Start-PdfTool {
    $t = $script:PdfSel; if (-not $t -or $script:PdfRodando) { return }
    $files = @($lvPdf.Items | ForEach-Object { $_.Path })
    if (-not $files.Count) { $tPdfStatus.Text = 'Adicione pelo menos um arquivo.'; return }
    if ($t.Id -eq 'juntar' -and $files.Count -lt 2) { $tPdfStatus.Text = 'Para juntar, adicione dois ou mais PDFs.'; return }
    $pag = ($tbPdfPaginas.Text -replace '\s', '')
    if ($pag -and $pag -notmatch '^[\dz]+(-[\dz]+)?(,[\dz]+(-[\dz]+)?)*$') { $tPdfStatus.Text = 'Páginas em formato inválido. Use algo como 1-3,5.'; return }
    if ($t.Id -eq 'remover' -and -not $pag) { $tPdfStatus.Text = 'Diga quais páginas remover.'; return }
    if ($t.Id -eq 'proteger' -and -not $pbPdfSenha.Password) { $tPdfStatus.Text = 'Escolha uma senha.'; return }
    if ($t.Id -eq 'marca' -and -not $tbPdfTexto.Text.Trim()) { $tPdfStatus.Text = "Escreva o texto da marca d'água."; return }
    if (-not (Need-CvMotor @($t.Motor -split ','))) { return }
    $dir = if ($script:CvCfg.Mesma) { Split-Path $files[0] } else { $script:CvCfg.PastaConv }
    try { New-Item -ItemType Directory -Force -Path $dir -EA Stop | Out-Null } catch { $tPdfStatus.Text = "Não consegui criar a pasta $dir"; return }
    $ang = @(90, 180, 270)[[math]::Max(0, $cbPdfAngulo.SelectedIndex)]
    $niv = @('ebook', 'screen', 'printer')[[math]::Max(0, $cbPdfNivel.SelectedIndex)]
    $Sync.PdfCancel = $false; $script:PdfRodando = $true
    $btnPdfExecutar.IsEnabled = $false; $btnPdfCancelar.Visibility = 'Visible'; $btnPdfAbrir.Visibility = 'Collapsed'
    $pbPdf.Visibility = 'Visible'; $pbPdf.Value = 0; $pbPdf.ClearValue([Windows.Controls.Control]::ForegroundProperty); $tPdfStatus.Text = 'Começando...'
    Start-Task "PDF: $($t.Nome)" $script:CvJobPdf @{ Tool = $t.Id; Files = $files; Pag = $pag; Ang = $ang; Nivel = $niv; Senha = $pbPdfSenha.Password; Dir = $dir; T = $script:CvT.Clone()
        Texto = $tbPdfTexto.Text.Trim(); Pos = $(if ($cbPdfPos.SelectedIndex -eq 1) { 'canto' } else { 'centro' }); Mesma = [bool]$script:CvCfg.Mesma }
}

# ---------------------------------------------------------------- Baixar vídeos
function Get-DlCookies {
    if ($cbDlCookies.IsChecked) { return @('--cookies-from-browser', ([string]$cbDlNav.SelectedItem.Content).ToLower()) }
    @()
}
function Update-DlTurbo {
    $tDlTurbo.Text = if (-not $cbDlTurbo.IsChecked) { 'Desligado: uma conexão por download.' }
        elseif ($script:CvT.aria2) { 'Várias conexões ao mesmo tempo, como o IDM (aria2 com até 16 conexões).' }
        else { 'Ligado com 8 conexões. Instale o aria2 (opcional) para até 16 e mais velocidade no YouTube.' }
}
function Start-DlAnalise {
    $u = $tbDlUrl.Text.Trim(); $script:DlUltimoLink = $u
    if (Get-TorMagnet $u) { $tbDlUrl.Text = ''; Set-DlModo 'torrent'; Add-Torrent $u; return }
    if ($u -notmatch '^https?://') { $tDlStatus.Text = 'Cole um link que comece com http:// ou https://'; return }
    if (-not (Need-CvMotor @('ytdlp', 'ffmpeg'))) { return }
    $tDlStatus.Text = 'Analisando o link...'; $btnDlAnalisar.IsEnabled = $false; $bdDlInfo.Visibility = 'Collapsed'
    Start-Task 'Analisar link de vídeo' $script:CvJobDlInfo @{ Url = $u; T = $script:CvT.Clone(); Cook = @(Get-DlCookies) }
}
function Get-DlSigla([string]$site) {
    switch -Regex ($site) { 'youtube' { 'YT' } 'instagram' { 'IG' } 'facebook' { 'FB' } 'tiktok' { 'TT' } 'twitter' { 'X' } default { if ($site.Length -ge 3) { $site.Substring(0, 3).ToUpper() } else { 'WEB' } } }
}
$script:DlQueue = New-Object System.Collections.ArrayList
$script:DlRodando = 0
function Get-DlCarroH { if ([int]$script:CvCfg.DlCarroH -eq 480) { 480 } else { 720 } }
function New-DlItem([string]$url, [string]$titulo, [string]$sigla, [string]$modo, [int]$h, [string]$rotulo) {
    $script:CvSeq++; $id = "dl$($script:CvSeq)"
    $row = New-CvRow $sigla ("{0} · {1}" -f $titulo, $rotulo) 'Na fila'
    $row.Bar.Visibility = 'Collapsed'
    $cx = New-CvBtn 'Cancelar' 'Ghost' $id { param($s) $Sync["DlCancel_$($s.Tag)"] = $true
        $f = $script:DlFila | Where-Object { $_.Id -eq $s.Tag } | Select-Object -First 1
        if ($f -and $f.Estado -eq 'fila') { $script:DlQueue.Remove($f); $f.Estado = 'fim'; $f.Row.Status.Text = 'Cancelado'; $f.BtnCancel.Visibility = 'Collapsed'; Update-DlResumo } }
    $ab = New-CvBtn 'Mostrar' 'Ghost' $id { param($s) $f = $script:DlFila | Where-Object { $_.Id -eq $s.Tag } | Select-Object -First 1; if ($f) { Show-CvArquivo $(if ($f.Arquivo) { $f.Arquivo } else { $script:CvCfg.PastaDl }) } }
    $ab.Visibility = 'Collapsed'
    $bc = New-DlCelBtn $id; $bc.Visibility = 'Collapsed'
    [void]$row.Right.Children.Add($cx); [void]$row.Right.Children.Add($bc); [void]$row.Right.Children.Add($ab)
    $it = @{ Id = $id; Row = $row; BtnCancel = $cx; BtnAbrir = $ab; BtnCel = $bc; Arquivo = $null; Estado = 'fila'; Titulo = ("{0} · {1}" -f $titulo, $rotulo); Rotulo = $rotulo; Sigla = $sigla; Url = $url; Modo = $modo; H = $h; Sessao = $true }
    [void]$script:DlFila.Add($it); $spDlFila.Children.Insert(0, $row.Border); $tDlVazio.Visibility = 'Collapsed'
    $Sync["DlCancel_$id"] = $false
    [void]$script:DlQueue.Add($it)
}
function Update-DlResumo {
    $s = @($script:DlFila | Where-Object { $_.Sessao })
    $rDlResumo.Text = if ($s.Count) { "    {0} na fila · {1} baixando · {2} pronto(s)" -f @($s | Where-Object { $_.Estado -eq 'fila' }).Count, @($s | Where-Object { $_.Estado -eq 'rodando' }).Count, @($s | Where-Object { $_.Estado -eq 'fim' -and $_.Arquivo }).Count } else { '' }
    Update-NavFila
    $btnDlPausar.Content = if ($script:DlPausada) { 'Continuar fila' } else { 'Pausar fila' }
}
function Start-DlProximos {
    if (-not $script:DlPausada) {
        $max = [int]$script:CvCfg.DlPorVez; if ($max -lt 1 -or $max -gt 3) { $max = 2 }
        while ($script:DlRodando -lt $max -and $script:DlQueue.Count) {
            $it = $script:DlQueue[0]; $script:DlQueue.RemoveAt(0)
            if ($Sync["DlCancel_$($it.Id)"]) { continue }
            $dir = if ($it.Modo -eq 'carro') { Join-Path $script:CvCfg.PastaDl 'Carro' } else { $script:CvCfg.PastaDl }
            try { New-Item -ItemType Directory -Force -Path $dir -EA Stop | Out-Null } catch { $it.Row.Status.Text = "Não consegui criar a pasta $dir"; $it.Estado = 'fim'; continue }
            $tmp = if ($it.Modo -eq 'carro') { Join-Path $env:TEMP ('odin-dl-' + [guid]::NewGuid().ToString('N')) } else { $null }
            $script:DlRodando++; $it.Estado = 'rodando'; $it.Row.Bar.Visibility = 'Visible'; $it.Row.Bar.IsIndeterminate = $true; $it.Row.Status.Text = 'Iniciando...'
            $turbo = [bool]$cbDlTurbo.IsChecked
            Start-Task "Baixar: $($it.Titulo)" $script:CvJobDl @{ Id = $it.Id; Url = $it.Url; Modo = $it.Modo; H = $it.H; Dir = $dir; Tmp = $tmp; FfDir = (Split-Path $script:CvT.ffmpeg); T = $script:CvT.Clone(); Cook = @(Get-DlCookies)
                Turbo = $turbo; Aria = $(if ($turbo -and $script:CvT.aria2) { $script:CvT.aria2 } else { $null }); Corte = $it.Corte; CookNav = $it.CookNav; CookDir = $DataDir }
        }
    }
    Update-DlResumo
}
function Start-DlDownload {
    $i = $script:DlInfo; if (-not $i) { return }
    $op = $wpDlFmt.Children | Where-Object { $_.IsChecked } | Select-Object -First 1
    if (-not $op) { return }
    if (-not (Need-CvMotor @('ytdlp', 'ffmpeg'))) { return }
    $h = if ($op.Tag.Modo -eq 'carro') { Get-DlCarroH } else { $op.Tag.H }
    $rot = if ($op.Tag.Modo -eq 'carro') { "H.264 $($h)p · multimídia" } else { [string]$op.Content }
    $c = $script:DlTrecho; $corte = $null
    if ($chkDlTrecho.IsChecked -and $bdDlTrecho.Visibility -eq 'Visible' -and -not (Test-TrechoInteiro $c)) {
        $corte = @{ Ini = (Format-Seg $c.Ini); Fim = (Format-Seg $c.Fim) }
        $rot += " · trecho $(Format-Tempo $c.Ini)–$(Format-Tempo $c.Fim)"
    }
    New-DlItem $i.Url $i.Title (Get-DlSigla $i.Site) $op.Tag.Modo $h $rot
    if ($corte -and $script:DlQueue.Count) { $script:DlQueue[$script:DlQueue.Count - 1].Corte = $corte }
    Start-DlProximos
}
# ---------------------------------------------------------------- Vários links
function Test-DlPlaylist([string]$u) { ($u -match '[?&]list=' -and $u -notmatch '[?&]v=') -or $u -match '/playlist(\?|$)' -or $u -match 'youtube\.com/(@[^/?]+|channel/[^/?]+|c/[^/?]+)(/videos|/shorts|/streams)?/?$' }
function Get-DlLinks { @($tbDlLinks.Text -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^https?://\S+$' } | Select-Object -Unique) }
function Get-DlSiglaUrl([string]$u) { switch -Regex ($u) { 'youtu' { 'YT' } 'instagram' { 'IG' } 'facebook|fb\.watch' { 'FB' } 'tiktok' { 'TT' } 'twitter|x\.com' { 'X' } default { 'WEB' } } }
function Update-DlLinksInfo {
    $l = Get-DlLinks; $pls = @($l | Where-Object { Test-DlPlaylist $_ }); $sing = @($l | Where-Object { -not (Test-DlPlaylist $_) })
    $falta = @($pls | Where-Object { -not $script:DlPlExp.ContainsKey($_) })
    $marc = @($spDlPlItens.Children | Where-Object { $_ -is [Windows.Controls.CheckBox] -and $_.IsChecked -and $pls -contains $_.Tag.Pl }).Count
    $tDlLinksInfo.Text = if (-not $l.Count) { 'Cole um link por linha. Playlists e canais também valem; links repetidos são ignorados.' } else { "$($l.Count) link(s) válido(s)" + $(if ($pls.Count) { " · $($pls.Count) playlist(s)" } else { '' }) }
    $btnDlAdicionar.Content = if ($falta.Count) { 'Ler playlists' } elseif ($sing.Count + $marc) { "Adicionar $($sing.Count + $marc) vídeo(s) à fila" } else { 'Adicionar à fila' }
    $bdDlPlaylist.Visibility = if ($spDlPlItens.Children.Count -and $pls.Count) { 'Visible' } else { 'Collapsed' }
}
function Set-DlModo([string]$m) {
    $script:DlModo = $m
    $tor = $m -eq 'torrent'
    $spDlVarios.Visibility = if ($m -eq 'varios') { 'Visible' } else { 'Collapsed' }
    $dpDlUm.Visibility = if ($m -eq 'um') { 'Visible' } else { 'Collapsed' }
    foreach ($x in $spDlTor, $spTor) { $x.Visibility = if ($tor) { 'Visible' } else { 'Collapsed' } }
    $nav = $m -eq 'nav'; $spDlNav.Visibility = if ($nav) { 'Visible' } else { 'Collapsed' }
    foreach ($x in $exDlAv, $wpDlPre, $tDlStatus, $spDlVideos) { $x.Visibility = if ($tor -or ($nav -and $x -ne $wpDlPre)) { 'Collapsed' } else { 'Visible' } }
    if ($m -ne 'um') { $bdDlInfo.Visibility = 'Collapsed' } elseif ($script:DlInfo) { $bdDlInfo.Visibility = 'Visible' }
    if ($m -ne 'varios') { $bdDlPlaylist.Visibility = 'Collapsed' } else { Update-DlLinksInfo }
    foreach ($p in @(@($btnDlModoUm, 'um'), @($btnDlModoVarios, 'varios'), @($btnDlModoNav, 'nav'), @($btnDlModoTor, 'torrent'))) {
        if ($p[1] -eq $m) { $p[0].Style = $script:CvWin.FindResource('Ghost'); $p[0].FontWeight = 'SemiBold' }
        else { $p[0].Style = $script:CvWin.FindResource('IconBtn'); $p[0].FontFamily = $script:CvWin.FontFamily; $p[0].FontSize = 13; $p[0].Foreground = Brush '#B9B9C2'; $p[0].FontWeight = 'Normal' }
    }
    $tDlModoDica.Text = if ($nav) { 'Abra o site aqui e baixe direto da página, sem copiar o link.' } elseif ($tor) { 'Cole um link magnético ou escolha um arquivo .torrent.' } elseif ($m -eq 'varios') { 'Cole um link por linha e baixe tudo de uma vez.' } else { 'Cole o link de um vídeo.' }
    Update-NavCabecalho
}
function Build-DlFmtTodos {
    $wpDlFmtTodos.Children.Clear()
    foreach ($o in @(@{ L = 'Melhor até 1080p'; Modo = 'video'; H = 1080 }, @{ L = '720p'; Modo = 'video'; H = 720 }, @{ L = 'H.264 até 720p · multimídia'; Modo = 'carro'; H = 0 }, @{ L = 'Só áudio · MP3'; Modo = 'audio'; H = 0 })) {
        $rb = New-Object Windows.Controls.RadioButton; $rb.Content = $o.L; $rb.Tag = $o; $rb.GroupName = 'dlfmtall'; $rb.Foreground = Brush '#FFFFFF'; $rb.Margin = '0,4,18,4'; $rb.Cursor = 'Hand'
        if ("$($o.Modo)-$($o.H)" -eq $(if ($script:CvCfg.DlTodos) { $script:CvCfg.DlTodos } else { 'video-1080' })) { $rb.IsChecked = $true }
        $rb.Add_Checked({ param($x) $script:CvCfg.DlTodos = "$($x.Tag.Modo)-$($x.Tag.H)"; Save-CvCfg; $tDlPastaVarios.Text = 'Salvar em: ' + $(if ($x.Tag.Modo -eq 'carro') { Join-Path $script:CvCfg.PastaDl 'Carro' } else { $script:CvCfg.PastaDl }) })
        [void]$wpDlFmtTodos.Children.Add($rb)
    }
    $sel = $wpDlFmtTodos.Children | Where-Object { $_.IsChecked } | Select-Object -First 1
    $tDlPastaVarios.Text = 'Salvar em: ' + $(if ($sel -and $sel.Tag.Modo -eq 'carro') { Join-Path $script:CvCfg.PastaDl 'Carro' } else { $script:CvCfg.PastaDl })
}
function Start-DlVarios {
    $l = Get-DlLinks; if (-not $l.Count) { $tDlLinksInfo.Text = 'Nenhum link válido. Cole um link por linha, começando com http.'; return }
    if (-not (Need-CvMotor @('ytdlp', 'ffmpeg'))) { return }
    $pls = @($l | Where-Object { Test-DlPlaylist $_ }); $falta = @($pls | Where-Object { -not $script:DlPlExp.ContainsKey($_) })
    if ($falta.Count) {
        $btnDlAdicionar.IsEnabled = $false; $btnDlAdicionar.Content = 'Lendo playlists...'
        Start-Task 'Ler playlists' $script:CvJobDlLista @{ Urls = $falta; Ytdlp = $script:CvT.ytdlp; Cook = @(Get-DlCookies) }; return
    }
    $op = $wpDlFmtTodos.Children | Where-Object { $_.IsChecked } | Select-Object -First 1; if (-not $op) { return }
    $modo = $op.Tag.Modo; $h = if ($modo -eq 'carro') { Get-DlCarroH } else { $op.Tag.H }
    $rot = if ($modo -eq 'carro') { "H.264 $($h)p · multimídia" } elseif ($modo -eq 'audio') { 'MP3' } else { "MP4 até $($h)p" }
    $n = 0
    foreach ($u in $l) { if (-not (Test-DlPlaylist $u)) { New-DlItem $u $u (Get-DlSiglaUrl $u) $modo $h $rot; $n++ } }
    foreach ($cb in @($spDlPlItens.Children | Where-Object { $_ -is [Windows.Controls.CheckBox] -and $_.IsChecked -and $pls -contains $_.Tag.Pl })) {
        New-DlItem $cb.Tag.Url $cb.Tag.Titulo (Get-DlSiglaUrl $cb.Tag.Pl) $modo $h $rot; $n++
    }
    if (-not $n) { $tDlLinksInfo.Text = 'Nenhum vídeo marcado.'; return }
    Log "$n vídeo(s) adicionados à fila de downloads."
    $tbDlLinks.Text = ''; $spDlPlItens.Children.Clear(); $script:DlPlExp = @{}; $bdDlPlaylist.Visibility = 'Collapsed'
    Start-DlProximos
}
# ---------------------------------------------------------------- Copiar para o pendrive (carro)
function Copy-DlPendrive([string[]]$arqs) {
    $arqs = @($arqs | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
    if (-not $arqs.Count) { Log 'Nenhum vídeo pronto para copiar.'; return }
    $ds = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=2' -EA SilentlyContinue)
    if (-not $ds.Count) { Show-Aviso 'Conecte o pendrive do carro e tente de novo.'; return }
    $d = $ds[0]
    if ($ds.Count -gt 1) {
        Add-Type -AssemblyName Microsoft.VisualBasic
        $lst = ($ds | ForEach-Object { "$($_.DeviceID) $($_.VolumeName)" }) -join '   '
        $r = [Microsoft.VisualBasic.Interaction]::InputBox("Para qual pendrive copiar? $lst`n`nDigite a letra:", 'ROdin', $ds[0].DeviceID.Substring(0, 1))
        if (-not $r) { return }; $d = $ds | Where-Object { $_.DeviceID -like "$($r.Trim().Substring(0, 1))*" } | Select-Object -First 1; if (-not $d) { return }
    }
    $tot = 0.0; foreach ($a in $arqs) { $tot += (Get-Item -LiteralPath $a).Length }
    $msg = "Copiar $($arqs.Count) vídeo(s) ($(Fmt $tot)) para $($d.DeviceID) $($d.VolumeName)?"
    if ($d.FileSystem -eq 'NTFS') { $msg += "`n`nAtenção: este pendrive está em NTFS, e muitos carros só leem FAT32 ou exFAT. Se o carro não reconhecer, formate o pendrive em exFAT (ou FAT32)." }
    if ($tot -gt [double]$d.FreeSpace) { Show-Aviso "Não cabe: precisa de $(Fmt $tot) e o pendrive tem $(Fmt $d.FreeSpace) livres."; return }
    if (-not (Confirm $msg)) { return }
    Start-Task 'Copiar vídeos para o pendrive' { $dst = Join-Path $Arg.Raiz 'Videos'; New-Item -ItemType Directory -Force -Path $dst | Out-Null; $n = 0
        foreach ($a in $Arg.Arqs) { try { Copy-Item -LiteralPath $a -Destination $dst -Force -EA Stop; $n++ } catch { Log "Não copiei $([IO.Path]::GetFileName($a)): $($_.Exception.Message)" } }
        Log "$n vídeo(s) copiados para $dst. Ejete o pendrive com segurança antes de tirar." } @{ Raiz = "$($d.DeviceID)\"; Arqs = $arqs }
}

function New-DlCelBtn([string]$id) {
    $b = New-CvBtn 'Celular' 'Ghost' $id { param($s) $f = $script:DlFila | Where-Object { $_.Id -eq $s.Tag } | Select-Object -First 1
        if (-not $f -or -not $f.Arquivo) { return }
        if (-not $Sync.Adb) { Log 'Conecte o celular no ROdin Mobile (depuração USB ou Wi-Fi) para enviar.'; return }
        Start-Task 'Enviar vídeo para o celular' { $adb = $Arg.Adb; $nome = [IO.Path]::GetFileName($Arg.Arq); $dst = "/sdcard/Movies/Odin/$nome"
            & $adb shell mkdir -p /sdcard/Movies/Odin 2>&1 | Out-Null; $o = & $adb push $Arg.Arq $dst 2>&1 | Out-String
            & $adb shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file://$dst" 2>&1 | Out-Null
            Log $(if ($o -match 'pushed|transferred') { "Enviado para o celular: Movies/Odin/$nome" } else { "Não consegui enviar: $o" }) } @{ Adb = $Sync.Adb; Arq = $f.Arquivo } }
    $b.ToolTip = 'Enviar para o celular conectado no ROdin Mobile'; $b
}
function Add-DlHist($h) {
    $l = @($script:CvCfg.Historico | Where-Object { $_ }); $l = @($h) + $l | Select-Object -First 30
    $script:CvCfg.Historico = @($l); Save-CvCfg
}
function Load-DlHist {
    foreach ($h in @($script:CvCfg.Historico | Where-Object { $_ } | Select-Object -First 30)) {
        $arq = [string]$h.Arquivo; $existe = $arq -and (Test-Path -LiteralPath $arq)
        $script:CvSeq++; $id = "dl$($script:CvSeq)"
        $quando = try { ([datetime]$h.Quando).ToString('dd/MM HH:mm') } catch { '' }
        $row = New-CvRow ([string]$h.Sigla) ([string]$h.Titulo) $(if ($existe) { "Concluído · $(Fmt (Get-Item -LiteralPath $arq).Length) · $quando" } else { "Arquivo não está mais na pasta · $quando" })
        $ab = New-CvBtn 'Mostrar' 'Ghost' $id { param($s) $f = $script:DlFila | Where-Object { $_.Id -eq $s.Tag } | Select-Object -First 1; if ($f) { Show-CvArquivo $(if ($f.Arquivo -and (Test-Path -LiteralPath $f.Arquivo)) { $f.Arquivo } else { $script:CvCfg.PastaDl }) } }
        $bc = New-DlCelBtn $id; if (-not $existe) { $bc.Visibility = 'Collapsed' }
        [void]$row.Right.Children.Add($bc); [void]$row.Right.Children.Add($ab)
        [void]$script:DlFila.Add(@{ Id = $id; Row = $row; BtnAbrir = $ab; BtnCel = $bc; Arquivo = $arq; Estado = 'fim'; Titulo = [string]$h.Titulo; Sigla = [string]$h.Sigla; Hist = $true })
        [void]$spDlFila.Children.Add($row.Border)
    }
    $tDlVazio.Visibility = if ($script:DlFila.Count) { 'Collapsed' } else { 'Visible' }
}
function Send-CvAviso([string]$tit, [string]$txt, [string]$arq) {
    if ($script:CvWin.IsActive) { return }
    $script:CvAvisoArq = $arq
    try { if (Get-Command Notify-Acao -EA SilentlyContinue) { Notify-Acao $tit $txt { if ($script:CvAvisoArq) { Show-CvArquivo $script:CvAvisoArq } } } } catch {}
}
# "Enviar para" do Explorer: abre o ROdin (não existe mais o conversor separado) na página Converter, com os arquivos na fila
function Get-SendToLnk { Join-Path ([Environment]::GetFolderPath('SendTo')) 'ROdin.lnk' }
function Update-SendToBtn { $btnCvSendTo.Content = if (Test-Path (Get-SendToLnk)) { 'Tirar o ROdin do menu “Enviar para”' } else { 'Adicionar o ROdin ao menu “Enviar para” (botão direito nos arquivos)' } }
function Set-SendTo([switch]$Criar) {
    $lnk = Get-SendToLnk
    if ((Test-Path $lnk) -and -not $Criar) { Remove-Item $lnk -Force -EA SilentlyContinue; Update-SendToBtn; return }
    $ps1 = Join-Path $OdinDir 'Odin.ps1'
    try {
        $sh = New-Object -ComObject WScript.Shell; $l = $sh.CreateShortcut($lnk)
        $l.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
        $l.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ps1`" -Abrir `"pConversor|conv`""
        $l.WorkingDirectory = $OdinDir; $l.Description = 'Converter com o ROdin'
        $ico = Join-Path $OdinDir 'odin.ico'; if (Test-Path $ico) { $l.IconLocation = $ico }
        $l.Save(); if (-not $Criar) { Log 'Pronto: clique com o botão direito nos arquivos › Enviar para › ROdin.' }
    } catch { Log "Não consegui criar o atalho: $($_.Exception.Message)" }
    Update-SendToBtn
}

# ---------------------------------------------------------------- Colar arquivos (Ctrl+V)
function Paste-CvArquivos {
    if (-not [Windows.Clipboard]::ContainsFileDropList()) { return $false }
    $l = @([Windows.Clipboard]::GetFileDropList())
    if ($script:CvTab -eq 'pdf' -and $script:CvDocModo -eq 'ferr') { if ($script:PdfSel) { Add-PdfArquivos $l } else { return $false } }
    elseif ($script:CvTab -in 'conv', 'pdf') { Add-CvArquivos $l } else { return $false }
    $true
}

# ---------------------------------------------------------------- Montagem da tela
function Init-Conversor {
    param($Janela, $Container)
    $script:CvWin = $Janela
    Load-CvCfg
    $x = $script:CvXaml.Replace('__ACC__', $AccentHex)
    if (Get-Command Convert-TemaXaml -EA SilentlyContinue) { $x = Convert-TemaXaml $x }
    $root = [Windows.Markup.XamlReader]::Parse($x)
    Set-NomesXaml $x $root
    $root.Name = 'pConversor'; $root.Visibility = 'Collapsed'
    [void]$Container.Children.Add($root)
    $script:CvPage = $root

    # Arrastar e soltar não funciona com o programa aberto como administrador (limitação do Windows)
    $admin = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $script:CvAdmin = $admin; if ($admin) { $tCvDrop.Text = 'Escolha ou cole os arquivos' }

    # Handlers dos resultados das tarefas em segundo plano
    $Handlers['CvMotoresOk'] = { param($v) Check-CvMotores; Update-DlTurbo; try { Check-GrMotor } catch {} }
    $Handlers['CvProg'] = { param($v)
        $f = $script:CvFila | Where-Object { $_.Id -eq $v.Id } | Select-Object -First 1; if (-not $f) { return }
        $f.Row.Bar.Visibility = 'Visible'; $f.Row.Bar.IsIndeterminate = [bool]$v.Ind
        if (-not $v.Ind -and $null -ne $v.P) { $f.Row.Bar.Value = $v.P }
        if ($v.T) { $f.Row.Status.Text = $v.T } }
    $Handlers['CvFim'] = { param($v)
        $f = $script:CvFila | Where-Object { $_.Id -eq $v.Id } | Select-Object -First 1; if (-not $f) { return }
        $f.Row.Bar.IsIndeterminate = $false; $f.Row.Status.Text = $v.Msg; $f.BtnRm.IsEnabled = $true
        if ($v.Ok) { $f.Estado = 'ok'; $f.Out = $v.Out; $f.Row.Bar.Value = 100; $f.Row.Bar.Foreground = Brush '#6CCB5F'; $f.BtnAbrir.Visibility = 'Visible'
            try { $script:CvCfg.Recentes = @(@("$($v.Out)") + @(@($script:CvCfg.Recentes) | Where-Object { $_ -and $_ -ne "$($v.Out)" }) | Select-Object -First 8); Save-CvCfg; Show-CvRecentes } catch {} }
        else { $f.Estado = 'erro'; $f.Combo.IsEnabled = $true; $f.Row.Bar.Visibility = 'Collapsed'; $f.Row.Status.Foreground = Brush '#FF99A4' } }
    $Handlers['CvLote'] = { param($v)
        $fam = [string]$v; $script:CvRodando[$fam] = $false; if ($script:CvTab -ne 'dl') { Update-CvFila }; $meus = @($script:CvFila | Where-Object { $_.Fam -eq $fam })
        $ok = @($meus | Where-Object { $_.Estado -eq 'ok' }).Count; $er = @($meus | Where-Object { $_.Estado -eq 'erro' }).Count
        Log "Conversor: $ok pronto(s)$(if ($er) { ", $er com erro" })."
        $ult = @($meus | Where-Object { $_.Estado -eq 'ok' } | Select-Object -Last 1)
        if ($ok) { Send-CvAviso 'Conversão concluída' "$ok arquivo(s) pronto(s)$(if ($er) { ", $er com erro" })." $(if ($ult.Count) { $ult[0].Out } else { $null }) } }
    $Handlers['PdfProg'] = { param($v) $pbPdf.Value = $v.P; $tPdfStatus.Text = $v.T }
    $Handlers['PdfFim'] = { param($v)
        $script:PdfRodando = $false; $btnPdfExecutar.IsEnabled = $true; $btnPdfCancelar.Visibility = 'Collapsed'; $pbPdfSenha.Password = ''
        $feitos = @($v.Feitos); $erros = @($v.Erros)
        $l = New-Object System.Collections.ArrayList
        if ($v.Cancel) { [void]$l.Add('Cancelado.') }
        if ($feitos.Count) { [void]$l.Add("Pronto! $($feitos.Count) resultado(s) salvo(s) em $(if ($script:CvCfg.Mesma) { 'na pasta do original' } else { $script:CvCfg.PastaConv }).") }
        if ($feitos.Count) { Send-CvAviso 'PDF pronto' "$($feitos.Count) resultado(s): $([IO.Path]::GetFileName($feitos[0]))" $feitos[0] }
        foreach ($i in @($v.Info)) { [void]$l.Add($i) }
        foreach ($e in $erros) { [void]$l.Add("Erro · $e") }
        $tPdfStatus.Text = $l -join "`n"
        if ($feitos.Count) { $pbPdf.Value = 100; $pbPdf.Foreground = Brush '#6CCB5F'; $btnPdfAbrir.Tag = $feitos[0]; $btnPdfAbrir.Visibility = 'Visible' } else { $pbPdf.Visibility = 'Collapsed' } }
    $Handlers['DlInfo'] = { param($v)
        $btnDlAnalisar.IsEnabled = $true
        if (-not $v.Ok) {
            $m = $v.Msg; if ($m -match 'login|log in|sign in|cookies|private') { $m += ' — tente marcar "Usar o login do navegador".' }
            $tDlStatus.Text = "Não consegui ler esse link. $m"; return }
        $tDlStatus.Text = ''; $script:DlInfo = $v
        $tDlSite.Text = (@($v.Site, $v.Autor, $v.Dur) | Where-Object { $_ -and $_ -ne 'NA' }) -join '  ·  '
        $tDlTitulo.Text = $v.Title
        $imgDlThumb.Source = $null
        if ($v.Thumb -match '^https?://') { try { $imgDlThumb.Source = New-Object Windows.Media.Imaging.BitmapImage([Uri]$v.Thumb) } catch {} }
        $wpDlFmt.Children.Clear()
        $alts = @($v.Alturas); $ops = New-Object System.Collections.ArrayList
        if ($alts.Count) { foreach ($h in @(2160, 1440, 1080, 720, 480, 360)) { if ($alts[0] -ge $h) { [void]$ops.Add(@{ L = "Vídeo MP4 · $($h)p"; Modo = 'video'; H = $h }) } } }
        if (-not $ops.Count) { [void]$ops.Add(@{ L = 'Vídeo MP4 · melhor qualidade'; Modo = 'video'; H = 4320 }) }
        [void]$ops.Add(@{ L = 'H.264 até 720p · multimídia'; Modo = 'carro'; H = 0 })
        [void]$ops.Add(@{ L = 'Só áudio · MP3'; Modo = 'audio'; H = 0 })
        $marcar = 0; for ($k = 0; $k -lt $ops.Count; $k++) { if ($ops[$k].H -eq 1080) { $marcar = $k } }
        for ($k = 0; $k -lt $ops.Count; $k++) { if ("$($ops[$k].Modo)-$($ops[$k].H)" -eq $script:CvCfg.DlUltimo) { $marcar = $k } }
        for ($k = 0; $k -lt $ops.Count; $k++) {
            $rb = New-Object Windows.Controls.RadioButton; $rb.Content = $ops[$k].L; $rb.Tag = $ops[$k]; $rb.GroupName = 'dlfmt'; $rb.Foreground = Brush '#FFFFFF'; $rb.Margin = '0,4,18,4'; $rb.Cursor = 'Hand'
            if ($k -eq $marcar) { $rb.IsChecked = $true }
            $rb.Add_Checked({ param($o) $script:CvCfg.DlUltimo = "$($o.Tag.Modo)-$($o.Tag.H)"; Save-CvCfg; $bdDlCarro.Visibility = if ($o.Tag.Modo -eq 'carro') { 'Visible' } else { 'Collapsed' }
                $tDlPasta.Text = if ($o.Tag.Modo -eq 'carro') { Join-Path $script:CvCfg.PastaDl 'Carro' } else { $script:CvCfg.PastaDl } })
            [void]$wpDlFmt.Children.Add($rb)
        }
        $bdDlCarro.Visibility = if ($ops[$marcar].Modo -eq 'carro') { 'Visible' } else { 'Collapsed' }
        # trecho: só quando o site informa a duração
        $durDl = if ($v.Dur -and $v.Dur -ne 'NA') { ConvertFrom-Tempo $v.Dur } else { $null }
        $chkDlTrecho.IsChecked = $false; $spDlTrechoCtl.Visibility = 'Collapsed'; $tDlTrechoDica.Visibility = 'Collapsed'; $btnDlBaixar.Content = 'Baixar'
        Stop-TrechoPlay; $script:DlTrecho.Src = $null; $script:DlTrecho.Pendente = $null; $script:DlTrecho.TP.Text = ''
        if ($durDl -and $durDl -gt 2) { Set-TrechoDur $script:DlTrecho $durDl; $bdDlTrecho.Visibility = 'Visible' } else { $bdDlTrecho.Visibility = 'Collapsed' }
        $tDlPasta.Text = if ($ops[$marcar].Modo -eq 'carro') { Join-Path $script:CvCfg.PastaDl 'Carro' } else { $script:CvCfg.PastaDl }
        if ($script:DlModo -eq 'um') { $bdDlInfo.Visibility = 'Visible' } }
    $Handlers['DlTitulo'] = { param($v)
        $f = $script:DlFila | Where-Object { $_.Id -eq $v.Id } | Select-Object -First 1; if (-not $f -or -not $v.Titulo) { return }
        $f.Titulo = "$($v.Titulo) · $($f.Rotulo)"; $f.Row.Title.Text = $f.Titulo }
    $Handlers['DlLista'] = { param($v)
        $btnDlAdicionar.IsEnabled = $true
        foreach ($pl in @($v)) {
            $script:DlPlExp[$pl.Url] = $true
            if ($pl.Erro -or -not @($pl.Itens).Count) { Log "Não consegui ler a playlist: $($pl.Erro)"; continue }
            $h = New-Object Windows.Controls.TextBlock; $h.Text = "Playlist: $(if ($pl.Titulo) { $pl.Titulo } else { $pl.Url })  ·  $(@($pl.Itens).Count) vídeos"; $h.FontWeight = 'SemiBold'; $h.Margin = '0,8,0,4'
            [void]$spDlPlItens.Children.Add($h)
            foreach ($e in @($pl.Itens)) {
                $cb = New-Object Windows.Controls.CheckBox; $cb.IsChecked = $true; $cb.Tag = @{ Url = $e.Url; Titulo = $e.Titulo; Pl = $pl.Url }; $cb.Margin = '0,2,0,2'
                $cb.Content = $e.Titulo + $(if ($e.Dur) { "   ($($e.Dur))" } else { '' })
                $cb.Add_Click({ Update-DlLinksInfo }); [void]$spDlPlItens.Children.Add($cb)
            }
        }
        $tDlPlTitulo.Text = 'Escolha os vídeos das playlists'
        Update-DlLinksInfo }
    $Handlers['DlProg'] = { param($v)
        $f = $script:DlFila | Where-Object { $_.Id -eq $v.Id } | Select-Object -First 1; if (-not $f) { return }
        $f.Row.Bar.IsIndeterminate = [bool]$v.Ind
        if (-not $v.Ind -and $null -ne $v.P) { $f.Row.Bar.Value = $v.P }
        if ($v.T) { $f.Row.Status.Text = $v.T }; Update-NavFila }
    $Handlers['DlFim'] = { param($v)
        $f = $script:DlFila | Where-Object { $_.Id -eq $v.Id } | Select-Object -First 1; if (-not $f) { return }
        if ($f.Estado -eq 'rodando') { $script:DlRodando = [math]::Max(0, $script:DlRodando - 1) }
        $f.BtnCancel.Visibility = 'Collapsed'; $f.Row.Bar.IsIndeterminate = $false; $f.Estado = 'fim'
        if ($v.Ok) {
            $f.Arquivo = $v.Arquivo; $f.Row.Bar.Value = 100; $f.Row.Bar.Foreground = Brush '#6CCB5F'; $f.BtnAbrir.Visibility = 'Visible'
            $f.Row.Status.Text = if ($v.Arquivo -and (Test-Path -LiteralPath $v.Arquivo)) { 'Concluído · ' + (Fmt (Get-Item -LiteralPath $v.Arquivo).Length) } else { 'Concluído' }
            if ($f.BtnCel) { $f.BtnCel.Visibility = 'Visible' }
            Add-DlHist @{ Titulo = $f.Titulo; Sigla = $f.Sigla; Arquivo = $v.Arquivo; Quando = (Get-Date).ToString('s') }
            if (-not ($script:DlQueue.Count -or $script:DlRodando)) { Send-CvAviso 'Downloads concluídos' $f.Titulo $v.Arquivo }
        } else { $f.Row.Bar.Visibility = 'Collapsed'; $f.Row.Status.Text = $v.Msg; $f.Row.Status.Foreground = Brush '#FF99A4' }
        Start-DlProximos }

    # Eventos: abas e motores
    $btnCvTabConv.Add_Click({ Set-CvTab 'conv' })
    $btnCvTabPdf.Add_Click({ Set-CvTab 'pdf' })
    $btnCvTabDl.Add_Click({ Set-CvTab 'dl' })
    $btnCvVerificar.Add_Click({ Check-CvMotores; Update-DlTurbo; Log 'Motores do Conversor verificados.' })
    $btnCvInstalar.Add_Click({
        $ks = if ($script:CvTab -and $script:CvMotPorAba[$script:CvTab]) { @($script:CvMotPorAba[$script:CvTab]) } else { @($script:CvMotores.Keys) }
        Install-CvMotores @($ks | Where-Object { -not $script:CvT[$_] -and -not $script:CvMotores[$_].Opcional }) })
    $btnCvAtualizar.Add_Click({ Update-CvMotores })

    # Corte: controle de trecho no Converter e no Baixar vídeos
    $script:CvTrecho = New-TrechoCtl; [void]$spCvCorteCtl.Children.Add($script:CvTrecho.Root)
    $script:DlTrecho = New-TrechoCtl; [void]$spDlTrechoCtl.Children.Add($script:DlTrecho.Root)
    $script:DlTrecho.ObterSrc = {
        param($c)
        if (-not $script:DlInfo -or -not $script:CvT.ytdlp) { $c.TP.Text = 'Analise o link primeiro.'; return }
        if ($script:DlPlayPedindo) { return }; $script:DlPlayPedindo = $true
        Start-Task 'Preparar o player do trecho' {
            # formato com som e imagem juntos (o player do Windows abre melhor); senão, só o áudio
            function Get-YtBase([string]$y) { $a = @('--ignore-config'); $d = Join-Path (Split-Path $y) 'deno.exe'; if (Test-Path -LiteralPath $d) { $a += @('--no-plugin-dirs', '--no-js-runtimes', '--js-runtimes', "deno:$d") }; $a }
            $o = & $Arg.Y @(Get-YtBase $Arg.Y) --no-playlist --no-warnings -g -f '18/b[ext=mp4][acodec!=none][vcodec!=none]/ba[ext=m4a]/ba/b' @($Arg.Cook) $Arg.Url 2>$null
            $u = @($o | Where-Object { "$_" -match '^https?://' }) | Select-Object -First 1
            Send 'DlPlaySrc' @{ Url = $Arg.Url; Src = "$u" }
        } @{ Y = $script:CvT.ytdlp; Url = $script:DlInfo.Url; Cook = @(Get-DlCookies) }
    }
    $Handlers['DlPlaySrc'] = { param($v)
        $script:DlPlayPedindo = $false; $c = $script:DlTrecho
        if (-not $script:DlInfo -or $v.Url -ne $script:DlInfo.Url) { return }
        if (-not $v.Src) { $c.TP.Text = 'Esse site não deixou tocar o trecho aqui. O download funciona normalmente.'; return }
        $c.Src = $v.Src; if ($c.Pendente) { $a = $c.Pendente; $c.Pendente = $null; Start-TrechoPlay $c $a } }
    $Handlers['CvOndas'] = { param($v) if ($v.Id -eq $script:CvCorteId -and @($v.Niveis).Count) { $script:CvTrecho.Niveis = @($v.Niveis); Draw-TrechoOndas $script:CvTrecho } }
    $btnCvCorteFechar.Add_Click({ Hide-CvCorte })
    $btnCvCorteAplicar.Add_Click({
        $f = $script:CvFila | Where-Object { $_.Id -eq $script:CvCorteId } | Select-Object -First 1; if (-not $f) { Hide-CvCorte; return }
        $c = $script:CvTrecho
        if (Test-TrechoInteiro $c) { $f.Corte = $null } else { $f.Corte = @{ Ini = $c.Ini; Fim = $c.Fim; Rapido = [bool]$rbCvCorteRapido.IsChecked } }
        # rápido só faz sentido mantendo o formato; ao escolher, o formato vai para Original
        if ($f.Corte -and $f.Corte.Rapido -and @($f.Combo.Items) -contains 'Original') { $f.Combo.SelectedItem = 'Original' }
        Set-CvCorteRotulo $f; Hide-CvCorte
        Log $(if ($f.Corte) { "Corte marcado: $(Format-Tempo $f.Corte.Ini) a $(Format-Tempo $f.Corte.Fim). Clique em Converter tudo para salvar." } else { 'O trecho é o arquivo inteiro; nada foi cortado.' }) })
    $btnCvCorteTirar.Add_Click({ $f = $script:CvFila | Where-Object { $_.Id -eq $script:CvCorteId } | Select-Object -First 1; if ($f) { $f.Corte = $null; Set-CvCorteRotulo $f }; Hide-CvCorte })
    # Baixar só um trecho
    $chkDlTrecho.Add_Click({
        $on = [bool]$chkDlTrecho.IsChecked; $v = if ($on) { 'Visible' } else { 'Collapsed' }
        $spDlTrechoCtl.Visibility = $v; $tDlTrechoDica.Visibility = $v
        $btnDlBaixar.Content = if ($on) { 'Baixar trecho' } else { 'Baixar' }
        if (-not $on) { Stop-TrechoPlay }
        if ($on) { Update-TrechoVis $script:DlTrecho } })

    # Converter
    $tCvMotChip.Add_MouseLeftButtonUp({ $bdCvMotores.Visibility = if ($bdCvMotores.Visibility -eq 'Visible') { 'Collapsed' } else { 'Visible' } })
    $btnCvDocConv.Add_Click({ $script:CvDocModo = 'conv'; Set-CvTab 'pdf' }); $btnCvDocFerr.Add_Click({ $script:CvDocModo = 'ferr'; Set-CvTab 'pdf' })
    $btnCvEscolher.Add_Click({ Select-CvArquivos }); $btnCvMais.Add_Click({ Select-CvArquivos })
    $btnCvCortar.Add_Click({ $antes = $script:CvFila.Count; Select-CvArquivos 'Vídeo ou áudio' "$($script:CvTipos.video.Ext) $($script:CvTipos.audio.Ext)"; if ($script:CvFila.Count -gt $antes) { Show-CvCorte $script:CvFila[$antes].Id } })
    $btnCvColar.Add_Click({ if (-not (Paste-CvArquivos)) { Log 'Nenhum arquivo copiado. Copie os arquivos no Explorer (Ctrl+C) e tente de novo.' } })
    $spCvConv.Add_DragOver({ param($s, $e) $e.Effects = if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) { 'Copy' } else { 'None' }; $e.Handled = $true })
    $spCvConv.Add_Drop({ param($s, $e) $f = $e.Data.GetData([Windows.DataFormats]::FileDrop); if ($f) { Add-CvArquivos $f } })
    $btnCvConverter.Add_Click({ Start-CvConversao })
    $btnCvCancelar.Add_Click({ $Sync["CvCancel_$(Get-CvFamPagina)"] = $true; Log 'Cancelando a conversão...' })
    $btnCvLimpar.Add_Click({ foreach ($f in @($script:CvFila | Where-Object { $_.Estado -eq 'ok' -and $_.Fam -eq (Get-CvFamPagina) })) { $spCvFila.Children.Remove($f.Row.Border); $script:CvFila.Remove($f) }; Update-CvFila })
    $btnCvPasta.Add_Click({ $p = Pick-CvPasta 'Onde salvar os arquivos convertidos' $script:CvCfg.PastaConv; if ($p) { $script:CvCfg.PastaConv = $p; Save-CvCfg; Set-CvPastaLabels } })
    $btnCvAbrirPasta.Add_Click({ New-Item -ItemType Directory -Force -Path $script:CvCfg.PastaConv -EA SilentlyContinue | Out-Null; Show-CvArquivo $script:CvCfg.PastaConv })

    # Novidades da versão 2
    $chkCvMesma.IsChecked = [bool]$script:CvCfg.Mesma
    $chkCvMesma.Add_Click({ $script:CvCfg.Mesma = [bool]$chkCvMesma.IsChecked; Save-CvCfg })
    # Troca os atalhos antigos do conversor separado (Odin Conversor / ROdin Conversor) pelo atalho do ROdin
    $tinhaVelho = $false
    foreach ($nv in @('Odin Conversor.lnk', 'ROdin Conversor.lnk')) {
        $velhoSt = Join-Path ([Environment]::GetFolderPath('SendTo')) $nv
        if (Test-Path -LiteralPath $velhoSt) { Remove-Item -LiteralPath $velhoSt -Force -EA SilentlyContinue; $tinhaVelho = $true }
    }
    if ($tinhaVelho -and -not (Test-Path (Get-SendToLnk))) { Set-SendTo -Criar }
    $btnCvSendTo.Add_Click({ Set-SendTo }); Update-SendToBtn
    Load-DlHist
    $script:DlPlExp = @{}
    Build-DlFmtTodos
    $cbDlPorVez.SelectedIndex = [math]::Max(0, [math]::Min(2, $(if ($script:CvCfg.DlPorVez) { [int]$script:CvCfg.DlPorVez } else { 2 }) - 1))
    $cbDlPorVez.Add_SelectionChanged({ $script:CvCfg.DlPorVez = $cbDlPorVez.SelectedIndex + 1; Save-CvCfg; Start-DlProximos })
    # a mesma resolução vale para o Converter e para o Baixar vídeos
    $cbDlCarroRes.SelectedIndex = if ([int]$script:CvCfg.DlCarroH -eq 480) { 1 } else { 0 }
    $cbCvCarroRes.SelectedIndex = $cbDlCarroRes.SelectedIndex
    $cbDlCarroRes.Add_SelectionChanged({ $script:CvCfg.DlCarroH = if ($cbDlCarroRes.SelectedIndex -eq 1) { 480 } else { 720 }; Save-CvCfg; if ($cbCvCarroRes.SelectedIndex -ne $cbDlCarroRes.SelectedIndex) { $cbCvCarroRes.SelectedIndex = $cbDlCarroRes.SelectedIndex } })
    $cbCvCarroRes.Add_SelectionChanged({ if ($cbDlCarroRes.SelectedIndex -ne $cbCvCarroRes.SelectedIndex) { $cbDlCarroRes.SelectedIndex = $cbCvCarroRes.SelectedIndex } })
    $btnDlModoUm.Add_Click({ Set-DlModo 'um' }); $btnDlModoVarios.Add_Click({ Set-DlModo 'varios' }); $btnDlModoTor.Add_Click({ Set-DlModo 'torrent' }); $btnDlModoNav.Add_Click({ Set-DlModo 'nav' })
    Init-Navegador
    $tbDlLinks.Add_TextChanged({ Update-DlLinksInfo })
    $btnDlColarVarios.Add_Click({ try { $t = ([Windows.Clipboard]::GetText()).Trim(); if ($t) { $tbDlLinks.Text = ($tbDlLinks.Text.TrimEnd() + "`r`n" + $t).Trim() } } catch {} })
    $btnDlAbrirLista.Add_Click({ $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'Lista de links|*.txt|Todos os arquivos|*.*'
        if ($d.ShowDialog()) { try { $tbDlLinks.Text = ($tbDlLinks.Text.TrimEnd() + "`r`n" + (Get-Content -LiteralPath $d.FileName -Raw -Encoding UTF8)).Trim() } catch {} } })
    $btnDlAdicionar.Add_Click({ Start-DlVarios })
    $btnDlPlTodos.Add_Click({ foreach ($c in $spDlPlItens.Children) { if ($c -is [Windows.Controls.CheckBox]) { $c.IsChecked = $true } }; Update-DlLinksInfo })
    $btnDlPlNenhum.Add_Click({ foreach ($c in $spDlPlItens.Children) { if ($c -is [Windows.Controls.CheckBox]) { $c.IsChecked = $false } }; Update-DlLinksInfo })
    $btnDlPausar.Add_Click({ $script:DlPausada = -not $script:DlPausada; Start-DlProximos; Log $(if ($script:DlPausada) { 'Fila pausada: os downloads em andamento terminam, os próximos esperam.' } else { 'Fila retomada.' }) })
    $btnDlPendrive.Add_Click({ Copy-DlPendrive @($script:DlFila | Where-Object { $_.Sessao -and $_.Estado -eq 'fim' -and $_.Arquivo } | ForEach-Object { $_.Arquivo }) })
    Set-DlModo 'um'

    # PDF
    Build-PdfTools
    $tbPdfBusca.Add_TextChanged({ Build-PdfTools $tbPdfBusca.Text })
    $btnPdfVoltar.Add_Click({ if (-not $script:PdfRodando) { Show-PdfTool '' } })
    $btnPdfAdd.Add_Click({
        if (-not $script:PdfSel) { return }
        $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Multiselect = $true
        $d.Filter = 'Arquivos aceitos|' + ((@($script:PdfSel.Ext -split ' ') | ForEach-Object { "*.$_" }) -join ';')
        if ($d.ShowDialog()) { Add-PdfArquivos $d.FileNames } })
    $btnPdfSubir.Add_Click({ Move-PdfItem -1 })
    $btnPdfDescer.Add_Click({ Move-PdfItem 1 })
    $btnPdfTirar.Add_Click({ $i = $lvPdf.SelectedIndex; if ($i -ge 0) { $lvPdf.Items.RemoveAt($i) } })
    $lvPdf.Add_DragOver({ param($s, $e) $e.Effects = if ($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)) { 'Copy' } else { 'None' }; $e.Handled = $true })
    $lvPdf.Add_Drop({ param($s, $e) $f = $e.Data.GetData([Windows.DataFormats]::FileDrop); if ($f) { Add-PdfArquivos $f } })
    $btnPdfExecutar.Add_Click({ Start-PdfTool })
    $btnPdfCancelar.Add_Click({ $Sync.PdfCancel = $true; $tPdfStatus.Text = 'Cancelando...' })
    $btnPdfAbrir.Add_Click({ Show-CvArquivo ([string]$btnPdfAbrir.Tag) })

    # Baixar vídeos
    $cbDlCookies.IsChecked = [bool]$script:CvCfg.Cookies; $cbDlNav.SelectedIndex = [int]$script:CvCfg.Nav
    $cbDlCookies.Add_Click({ $script:CvCfg.Cookies = [bool]$cbDlCookies.IsChecked; Save-CvCfg })
    $cbDlNav.Add_SelectionChanged({ $script:CvCfg.Nav = $cbDlNav.SelectedIndex; Save-CvCfg })
    $cbDlTurbo.IsChecked = [bool]$script:CvCfg.Turbo
    $cbDlTurbo.Add_Click({
        $script:CvCfg.Turbo = [bool]$cbDlTurbo.IsChecked; Save-CvCfg
        if ($cbDlTurbo.IsChecked -and -not $script:CvT.aria2) {
            Check-CvMotores
            if (-not $script:CvT.aria2 -and (Confirm "O Modo turbo fica mais rápido com o aria2 (gratuito, até 16 conexões por download).`n`nBaixar agora da página oficial? Sem ele, o turbo usa 8 conexões.")) { Install-CvMotores @('aria2') }
        }
        Update-DlTurbo })
    $btnDlColar.Add_Click({ try { $tbDlUrl.Text = ([Windows.Clipboard]::GetText()).Trim() } catch {} })
    $btnDlAnalisar.Add_Click({ Start-DlAnalise })
    function global:Show-DlPre {
        $wpDlPre.Children.Clear(); $t = New-Object Windows.Controls.TextBlock; $t.Text = 'Baixar como:'; $t.VerticalAlignment = 'Center'; $t.Margin = '0,0,8,0'; $t.Foreground = Brush '#C5C5C5'; [void]$wpDlPre.Children.Add($t)
        foreach ($o in @(@('Vídeo 1080p', 'video-1080'), @('Vídeo 720p', 'video-720'), @('Melhor qualidade', 'video-4320'), @('Só áudio MP3', 'audio-0'), @('H.264 até 720p · multimídia', 'carro-0'))) {
            $b = New-Object Windows.Controls.Button; $b.Content = $o[0]; $b.Tag = $o[1]; $b.Margin = '0,0,6,0'; $b.MinHeight = 28; $b.Padding = '10,2'; $b.FontSize = 12
            if ($script:CvCfg.DlUltimo -ne $o[1]) { $b.Style = $script:CvWin.FindResource('Ghost') }
            $b.Add_Click({ param($s) $script:CvCfg.DlUltimo = [string]$s.Tag; Save-CvCfg; Show-DlPre }); [void]$wpDlPre.Children.Add($b) }
    }
    Show-DlPre
    $btnDlClipBaixar.Add_Click({ $tbDlUrl.Text = [string]$btnDlClipBaixar.Tag; $bdDlClip.Visibility = 'Collapsed'; Start-DlAnalise })
    $tbDlUrl.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Start-DlAnalise } })
    $btnDlBaixar.Add_Click({ Start-DlDownload })
    $btnDlLimpar.Add_Click({
        foreach ($f in @($script:DlFila | Where-Object { $_.Estado -eq 'fim' })) { $spDlFila.Children.Remove($f.Row.Border); $script:DlFila.Remove($f) }
        $script:CvCfg.Historico = @(); Save-CvCfg
        $tDlVazio.Visibility = if ($script:DlFila.Count) { 'Collapsed' } else { 'Visible' } })
    $btnDlPasta.Add_Click({ $p = Pick-CvPasta 'Onde salvar os vídeos baixados' $script:CvCfg.PastaDl; if ($p) { $script:CvCfg.PastaDl = $p; Save-CvCfg; Set-CvPastaLabels } })

    # Ctrl+V com a página aberta cola arquivos copiados no Explorer
    $Janela.Add_PreviewKeyDown({ param($s, $e)
        if ($e.Key -ne 'V' -or ([int]([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control)) -eq 0) { return }
        if (-not $script:CvPage.IsVisible) { return }
        $fe = [Windows.Input.Keyboard]::FocusedElement
        if ($fe -is [Windows.Controls.TextBox] -or $fe -is [Windows.Controls.PasswordBox]) { return }
        if (Paste-CvArquivos) { $e.Handled = $true } })

    Init-Torrent
    Set-CvPastaLabels
    # cada página começa na aba do último formato usado
    foreach ($x in @('pdf', 'doc'), @('conv', 'midia')) { $script:CvTab = $x[0]; $sel = Get-CvFmtSel; $script:CvFmtAba[$x[1]] = [string]@($script:CvGrupos[$x[1]] | Where-Object { ($_[1] -split ' ') -contains $sel })[0][0] }
    Set-CvTab 'conv'
    # os motores são procurados ao abrir a página ou alguns segundos depois da abertura (Start-MotoresDepois)
    $root
}

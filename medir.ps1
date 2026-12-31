param([string]$Cena='1300x860',[string]$Grupo='a')
$ErrorActionPreference='Continue'; Set-Culture pt-BR; New-Item -ItemType Directory -Force C:\fotos | Out-Null
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { "resolucao: $_" }
$pen='C:\pen'; New-Item -ItemType Directory -Force "$pen\ROdin","$pen\dados","$pen\motores\platform-tools" | Out-Null
Copy-Item Odin.ps1,NOVIDADES.txt,odin.ico,modulos "$pen\ROdin" -Recurse; Set-Content "$pen\ROdin\portatil.flag" 'x'
$u=New-Object Text.UTF8Encoding $true
& gcc -O1 -w -static -o "$pen\motores\platform-tools\adb.exe" testes\adb-falso.c
$ver=(Select-String -Path Odin.ps1 -Pattern "OdinVersion = '([0-9.]+)'" | Select-Object -First 1).Matches[0].Groups[1].Value
$env:ADBFALSO='C:\pen\estado.txt'; [IO.File]::WriteAllText($env:ADBFALSO,"tvcon`t1`n")
[IO.File]::WriteAllText("$pen\dados\config.json",(@{ Bemvindo=$true; UltVersaoVista=$ver; Apelido='Visitante'; VidroMigrado=$true; Tema=$(if ($Cena -like '*c') { 'Vidro claro' } else { 'Vidro escuro' }) }|ConvertTo-Json),$u)
$env:MEDTAM=$Cena.TrimEnd('c'); $env:MEDPAGS=[IO.File]::ReadAllText("$PWD\pag-$Grupo.txt"); $env:MEDSUF="$Grupo-$Cena"
$l="$pen\ROdin\modulos\Pendrive.ps1"; $t=[IO.File]::ReadAllText($l); $i=$t.LastIndexOf('# fim: Pendrive')
[IO.File]::WriteAllText($l,$t.Substring(0,$i)+[IO.File]::ReadAllText("$PWD\medir-dentro.ps1")+"`r`n"+$t.Substring($i),$u)
$p=Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File $pen\ROdin\Odin.ps1" -PassThru -WindowStyle Hidden
for($i=0;$i -lt 260 -and -not (Test-Path C:\fotos\fim.txt) -and -not $p.HasExited;$i++){ Start-Sleep 1 }
Get-Content C:\fotos\medidas-*.txt -Encoding UTF8
Get-ChildItem "$pen\dados" -Recurse -Include *.log,erro*.txt | ForEach-Object { "== $($_.FullName)"; Get-Content $_.FullName -Encoding UTF8 -Tail 40 }
if (-not (Test-Path C:\fotos\fim.txt)) { Add-Type -AssemblyName System.Windows.Forms,System.Drawing; $s=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $bm=New-Object Drawing.Bitmap $s.Width,$s.Height; [Drawing.Graphics]::FromImage($bm).CopyFromScreen(0,0,0,0,$bm.Size); $bm.Save("C:\fotos\travou-$Grupo-$Cena.png") }
Remove-Item C:\fotos\fim.txt -EA SilentlyContinue; Stop-Process -Id $p.Id -Force -EA SilentlyContinue

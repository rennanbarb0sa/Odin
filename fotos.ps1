param([string]$Cena)
$ErrorActionPreference='Continue'; Set-Culture pt-BR; New-Item -ItemType Directory -Force C:\fotos | Out-Null
try { Set-DisplayResolution -Width 1600 -Height 900 -Force } catch { "resolucao: $_" }
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public class W { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); }'
$pen='C:\pen'; New-Item -ItemType Directory -Force "$pen\ROdin","$pen\dados","$pen\motores\platform-tools" | Out-Null
Copy-Item Odin.ps1,NOVIDADES.txt,odin.ico,modulos "$pen\ROdin" -Recurse; Set-Content "$pen\ROdin\portatil.flag" 'x'
# só na cópia das fotos: o rodapé diz que é um PC de exemplo, e os aparelhos de mentira têm nomes genéricos
$u=New-Object Text.UTF8Encoding $true
$l="$pen\ROdin\modulos\Layout.ps1"; $t=[IO.File]::ReadAllText($l).Replace("`$osCap = ((Get-CimInstance Win32_OperatingSystem).Caption -replace '^Microsoft\s+', '').Trim()","`$osCap = 'PC de exemplo'"); [IO.File]::WriteAllText($l,$t,$u)
$c=[IO.File]::ReadAllText("$PWD\testes\adb-falso.c").Replace('SM-S928B','Celular').Replace('SM_S928B','Celular').Replace('Galaxy S24 Ultra','Celular').Replace('65M550','TV da sala').Replace('Toshiba','Exemplo').Replace('"samsung"','"Exemplo"'); [IO.File]::WriteAllText("$PWD\adb-foto.c",$c)
& gcc -O1 -w -static -o "$pen\motores\platform-tools\adb.exe" adb-foto.c
$env:COMPUTERNAME='MEU-PC'
$ver=(Select-String -Path Odin.ps1 -Pattern "OdinVersion = '([0-9.]+)'" | Select-Object -First 1).Matches[0].Groups[1].Value
function Cena($n,[string]$estado,$cfg,$pgs){
  $env:ADBFALSO="C:\pen\estado-$n.txt"; [IO.File]::WriteAllText($env:ADBFALSO,$estado)
  [IO.File]::WriteAllText("$pen\dados\config.json",($cfg|ConvertTo-Json -Depth 6),$u)
  $p=Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File $pen\ROdin\Odin.ps1" -PassThru -WindowStyle Hidden
  $w=$null; for($i=0;$i -lt 60 -and -not $w;$i++){ Start-Sleep 1; $w=[Windows.Automation.AutomationElement]::RootElement.FindAll('Children',[Windows.Automation.Condition]::TrueCondition)|?{$_.Current.ProcessId -eq $p.Id -and $_.Current.Name -like 'ROdin*' -and $_.Current.BoundingRectangle.Width -gt 700}|select -First 1 }
  "janela $n : $($w.Current.Name) $($w.Current.BoundingRectangle)"; Start-Sleep 6; [void][W]::ShowWindow([IntPtr]$w.Current.NativeWindowHandle,3); Start-Sleep 20
  foreach($g in $pgs){ Set-Content "$env:TEMP\rodin-abrir.txt" $g.P -Encoding UTF8; Start-Sleep $(if($g.S){$g.S}else{12})
    [void][W]::SetForegroundWindow([IntPtr]$w.Current.NativeWindowHandle); Start-Sleep 1
    $s=[Windows.Forms.Screen]::PrimaryScreen.WorkingArea; $bm=New-Object Drawing.Bitmap $s.Width,$s.Height; [Drawing.Graphics]::FromImage($bm).CopyFromScreen(0,0,0,0,$bm.Size); $bm.Save("C:\fotos\$n-$($g.N).png") }
  Stop-Process -Id $p.Id -Force; Start-Sleep 2
}
$base=@{ Bemvindo=$true; UltVersaoVista=$ver; Apelido='Visitante' }
$claro=$base.Clone(); $claro.Tema='Vidro claro'; $e="tvcon`t1`n"
switch($Cena){
 'a' { Cena 'escuro' $e $base @(@{P='pPainel';N='painel';S=40},@{P='pMeuPC';N='meupc';S=20},@{P='pLimpeza';N='limpeza';S=20},@{P='pLuz';N='luz'}) }
 'b' { Cena 'escuro' $e $base @(@{P='pConversor|conv';N='converter'},@{P='pConversor|pdf';N='pdf'},@{P='pGravar';N='gravar'},@{P='pOverlay';N='overlay'},@{P='pLinha';N='linha';S=20}) }
 'c' { Cena 'escuro' $e $base @(@{P='pDispositivos';N='disp';S=20},@{P='pTv';N='tv';S=15},@{P='pOtimizar';N='jogos';S=20},@{P='pProgramas';N='programas';S=20}) }
 'd' { Cena 'claro' $e $claro @(@{P='pPainel';N='painel';S=40},@{P='pGravar';N='gravar'}) }
}

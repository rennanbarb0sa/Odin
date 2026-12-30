$ErrorActionPreference='Continue'; Set-Culture pt-BR; New-Item -ItemType Directory -Force C:\fotos | Out-Null
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public class W { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); }'
$pen='C:\pen'; New-Item -ItemType Directory -Force "$pen\ROdin","$pen\dados","$pen\motores\platform-tools" | Out-Null
Copy-Item Odin.ps1,NOVIDADES.txt,odin.ico,modulos "$pen\ROdin" -Recurse; Set-Content "$pen\ROdin\portatil.flag" 'x'
& gcc -O1 -w -static -o "$pen\motores\platform-tools\adb.exe" testes\adb-falso.c
$ver=(Select-String -Path Odin.ps1 -Pattern "OdinVersion = '([0-9.]+)'" | Select-Object -First 1).Matches[0].Groups[1].Value
function Cena($n,[string]$estado,$cfg,$pgs){
  $env:ADBFALSO="C:\pen\estado-$n.txt"; [IO.File]::WriteAllText($env:ADBFALSO,$estado)
  [IO.File]::WriteAllText("$pen\dados\config.json",($cfg|ConvertTo-Json -Depth 6),(New-Object Text.UTF8Encoding $true))
  $p=Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -File $pen\ROdin\Odin.ps1" -PassThru -WindowStyle Hidden
  $w=$null; for($i=0;$i -lt 60 -and -not $w;$i++){ Start-Sleep 1; $w=[Windows.Automation.AutomationElement]::RootElement.FindAll('Children',[Windows.Automation.Condition]::TrueCondition)|?{$_.Current.ProcessId -eq $p.Id -and $_.Current.Name -like 'ROdin*' -and $_.Current.BoundingRectangle.Width -gt 700}|select -First 1 }
  "janela $n : $($w.Current.Name) $($w.Current.BoundingRectangle)"; Start-Sleep 6; [void][W]::ShowWindow([IntPtr]$w.Current.NativeWindowHandle,3)
  foreach($g in $pgs){ Set-Content "$env:TEMP\rodin-abrir.txt" $g.P -Encoding UTF8; Start-Sleep 9
    if($g.C){ foreach($nm in $g.C){ $b=$w.FindAll('Descendants',(New-Object Windows.Automation.PropertyCondition ([Windows.Automation.AutomationElement]::NameProperty,$nm)))|?{ -not $_.Current.IsOffscreen }|select -First 1; if($b){ try{ $b.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }catch{ "nao cliquei $nm : $_" } }else{"sem $nm"}; Start-Sleep 5 } }
    [void][W]::SetForegroundWindow([IntPtr]$w.Current.NativeWindowHandle); Start-Sleep 1
    $s=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $bm=New-Object Drawing.Bitmap $s.Width,$s.Height; [Drawing.Graphics]::FromImage($bm).CopyFromScreen(0,0,0,0,$bm.Size); $bm.Save("C:\fotos\$n-$($g.N).png") }
  Stop-Process -Id $p.Id -Force; Start-Sleep 2
  Get-ChildItem "$pen\dados" -Recurse -Include erros.txt,log.txt,diagnostico.txt | %{ "--- $($_.FullName)"; Get-Content $_.FullName -Encoding UTF8 -Tail 40 }
}
$base=@{ Bemvindo=$true; UltVersaoVista=$ver; Apelido='Teste'; Aparelhos=@(@{Id='SNBOX9';Nome='Mi Box S';Tipo='tv';Box=$true;And='9';Ip='192.168.16.77:5555';Ult='29/12/2026 20:00'}) }
Cena 'tablet' "forma`ttablet`n" $base @(@{P='pDispositivos';N='disp'},@{P='pDispositivos';N='pagina';C=@('Abrir')},@{P='pDispositivos';N='tipo';C=@('Tipo')})
Cena 'caixa' "forma`tcaixa`n" $base @(@{P='pDispositivos';N='disp'},@{P='pDispositivos';N='tv';C=@('Abrir')},@{P='pDispositivos';N='limpar';C=@('Limpar')})
$enc=[Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()|?{$_.MimeType -eq 'image/jpeg'}; $ep=New-Object Drawing.Imaging.EncoderParameters 1; $ep.Param[0]=New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality),[long]72
Get-ChildItem C:\fotos\*.png | %{ $i=[Drawing.Image]::FromFile($_.FullName); $m=New-Object IO.MemoryStream; $i.Save($m,[Drawing.Imaging.ImageFormat]::Jpeg); $b=[Convert]::ToBase64String($m.ToArray()); for($k=0;$k -lt $b.Length;$k+=8000){ "JPG64:$($_.BaseName):"+$b.Substring($k,[math]::Min(8000,$b.Length-$k)) } }

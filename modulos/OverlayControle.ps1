# Odin - controle do overlay de jogo
# No Odin.ps1:  . "$PSScriptRoot\modulos\OverlayControle.ps1"

function Start-OdinOverlay {
    if (Test-OdinOverlay) { return }
    $script = Join-Path $PSScriptRoot 'Overlay.ps1'
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$script`""
    )
}

# Encerra com calma (salva a partida em andamento e fecha PresentMon/nvidia-smi)
function Stop-OdinOverlay {
    try {
        $sinal = [Threading.EventWaitHandle]::OpenExisting('OdinOverlaySair')
        [void]$sinal.Set(); $sinal.Dispose()
    } catch {}
}

function Test-OdinOverlay {
    $m = $null
    if ([Threading.Mutex]::TryOpenExisting('OdinOverlay', [ref]$m)) { $m.Dispose(); return $true }
    return $false
}

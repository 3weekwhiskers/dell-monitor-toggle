#Requires -Version 5.1
# Dell P3421W – PiP sub-input toggle (USB-C <-> HDMI)
# VCP E8 27 = USB-C  |  VCP E8 17 = HDMI
# Place at: C:\Program Files\controlmymonitor\toggle_pip_monitor.ps1

$cmm       = "C:\Program Files\controlmymonitor\ControlMyMonitor.exe"
$workDir   = "C:\Program Files\controlmymonitor"
$monitor   = "\\.\DISPLAY2\Monitor0"
$stateFile = "$env:TEMP\pip_subinput_state.txt"
$logFile   = "$workDir\toggle_pip_error.log"

# ControlMyMonitor resolves its own assets relative to its working directory.
Push-Location $workDir

try {
    # Read last known state. Default to "usbc" so first press goes -> HDMI.
    $lastState = if (Test-Path $stateFile) { (Get-Content $stateFile -Raw).Trim() } else { "usbc" }

    if ($lastState -eq "usbc") {
        & $cmm /SetValue $monitor E8 17 | Out-Null   # switch to HDMI
        "hdmi" | Set-Content $stateFile
        Write-Host "PiP sub-input: USB-C -> HDMI"
    } else {
        & $cmm /SetValue $monitor E8 27 | Out-Null   # switch to USB-C
        "usbc" | Set-Content $stateFile
        Write-Host "PiP sub-input: HDMI -> USB-C"
    }
}
catch {
    "$(Get-Date -f 'yyyy-MM-dd HH:mm:ss')  ERROR: $_" | Out-File $logFile -Append
    Write-Error $_
}
finally {
    Pop-Location
}
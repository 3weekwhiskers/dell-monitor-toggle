#Requires -Version 5.1
<#
.SYNOPSIS
    ControlMyMonitor – Toggle Script Generator
.DESCRIPTION
    Detects connected displays, lets you label them and configure which
    VCP code / input values to toggle, then writes a ready-to-use toggle
    script and a README with Windows shortcut + Stream Deck instructions.
.PARAMETER CmmExe
    Full path to ControlMyMonitor.exe (default: standard install location)
#>

param(
    [string]$CmmExe = "C:\Program Files\controlmymonitor\ControlMyMonitor.exe"
)

$ErrorActionPreference = 'Continue'
$CmmWorkDir = Split-Path $CmmExe -Parent

# ── Helpers ────────────────────────────────────────────────────────────────────

function Write-Banner {
    Clear-Host
    Write-Host ""
    Write-Host "  +==================================================+" -ForegroundColor Cyan
    Write-Host "  |   ControlMyMonitor  -  Toggle Script Generator   |" -ForegroundColor Cyan
    Write-Host "  +==================================================+" -ForegroundColor Cyan
    Write-Host ""
}

function Write-Section([string]$title) {
    $pad = "-" * [Math]::Max(2, 50 - $title.Length - 5)
    Write-Host ""
    Write-Host "  -- $title $pad" -ForegroundColor Yellow
}

function Prompt-Input([string]$label, [string]$default = "") {
    $hint = if ($default) { " (default: $default)" } else { "" }
    Write-Host "  ${label}${hint}: " -ForegroundColor White -NoNewline
    $val = Read-Host
    if ([string]::IsNullOrWhiteSpace($val) -and $default) { return $default }
    return $val.Trim()
}

function Prompt-Choice([string]$prompt, [string[]]$options) {
    Write-Host ""
    Write-Host "  $prompt" -ForegroundColor White
    for ($i = 0; $i -lt $options.Count; $i++) {
        Write-Host "    [$($i + 1)] $($options[$i])" -ForegroundColor Gray
    }
    $idx = 0
    do {
        Write-Host "  Choice: " -ForegroundColor White -NoNewline
        $raw = Read-Host
        $valid = [int]::TryParse($raw.Trim(), [ref]$idx) -and $idx -ge 1 -and $idx -le $options.Count
        if (-not $valid) { Write-Host "  Please enter a number between 1 and $($options.Count)." -ForegroundColor Red }
    } while (-not $valid)
    return $idx - 1  # 0-based
}

function Prompt-YesNo([string]$prompt) {
    do {
        Write-Host "  $prompt [y/n]: " -ForegroundColor White -NoNewline
        $r = (Read-Host).Trim().ToLower()
    } while ($r -notin @('y', 'n', 'yes', 'no'))
    return $r -in @('y', 'yes')
}

# ── Presets ────────────────────────────────────────────────────────────────────

# VCP codes (what feature to toggle)
$VcpPresets = [ordered]@{
    "PiP / PbP sub-input  (VCP E8)" = "E8"
    "Main input source    (VCP 60)" = "60"
    "Custom VCP code"               = $null
}

# Input source presets (values for whichever VCP code is chosen)
$InputPresets = [ordered]@{
    "USB-C"         = 27
    "HDMI"          = 17
    "DisplayPort"   = 15
    "HDMI 2"        = 18
    "DisplayPort 2" = 16
    "VGA"           = 1
    "Custom value"  = $null
}

# ── Step 1: Verify CMM ─────────────────────────────────────────────────────────

Write-Banner

Write-Section "ControlMyMonitor"
if (-not (Test-Path $CmmExe)) {
    Write-Host "  [!] Not found at default location: $CmmExe" -ForegroundColor Red
    $CmmExe = Prompt-Input "Enter full path to ControlMyMonitor.exe"
    $CmmWorkDir = Split-Path $CmmExe -Parent
    if (-not (Test-Path $CmmExe)) {
        Write-Host "  [!] Still not found. Exiting." -ForegroundColor Red
        exit 1
    }
}
Write-Host "  Found: $CmmExe" -ForegroundColor Green

# ── Step 2: Detect displays ────────────────────────────────────────────────────

Write-Section "Detecting Displays"
Add-Type -AssemblyName System.Windows.Forms
$screens = [System.Windows.Forms.Screen]::AllScreens | Sort-Object { $_.DeviceName }

Write-Host "  Found $($screens.Count) display(s):" -ForegroundColor White
foreach ($s in $screens) {
    $tag    = if ($s.Primary) { " [PRIMARY]" } else { "" }
    $bounds = "$($s.Bounds.Width)x$($s.Bounds.Height) at ($($s.Bounds.X),$($s.Bounds.Y))"
    Write-Host "    $($s.DeviceName)$tag  -  $bounds" -ForegroundColor Gray
}

# ── Step 3: Label each display ─────────────────────────────────────────────────

Write-Section "Label Your Displays"
Write-Host "  Give each display a friendly name (press Enter to accept the default)" -ForegroundColor DarkGray

$monitorMap = [ordered]@{}  # CMMPath -> label
foreach ($s in $screens) {
    $tag     = if ($s.Primary) { " [PRIMARY]" } else { "" }
    $default = ($s.DeviceName -replace '^\\\\.\\', '') -replace '\\', '_'  # e.g. DISPLAY2
    $label   = Prompt-Input "$($s.DeviceName)$tag  label" $default
    $cmmPath = "$($s.DeviceName)\Monitor0"
    $monitorMap[$cmmPath] = $label
}

# ── Step 4: Pick target monitor ────────────────────────────────────────────────

Write-Section "Target Monitor"
$monPaths  = @($monitorMap.Keys)
$monLabels = $monPaths | ForEach-Object { "$($monitorMap[$_])  ($_)" }

if ($monPaths.Count -eq 1) {
    $targetMon = $monPaths[0]
    $targetLbl = $monitorMap[$targetMon]
    Write-Host "  Only one display found, using: $targetLbl" -ForegroundColor Green
} else {
    $monIdx    = Prompt-Choice "Which monitor should this toggle control?" $monLabels
    $targetMon = $monPaths[$monIdx]
    $targetLbl = $monitorMap[$targetMon]
    Write-Host "  Selected: $targetLbl ($targetMon)" -ForegroundColor Green
}

# ── Step 5: VCP code ───────────────────────────────────────────────────────────

Write-Section "What to Toggle"
$vcpKeys = @($VcpPresets.Keys)
$vcpIdx  = Prompt-Choice "What do you want to toggle?" $vcpKeys
$vcpKey  = $vcpKeys[$vcpIdx]
$vcpCode = $VcpPresets[$vcpKey]

if ($null -eq $vcpCode) {
    $vcpCode = Prompt-Input "Enter VCP code (hex, e.g. E8)"
}
Write-Host "  VCP code: $vcpCode" -ForegroundColor Green

# ── Step 6: Input A ────────────────────────────────────────────────────────────

Write-Section "Input A  (starting / default state)"
$presetKeys = @($InputPresets.Keys)
$aIdx = Prompt-Choice "Select Input A:" $presetKeys
$aKey = $presetKeys[$aIdx]
$aVal = $InputPresets[$aKey]

if ($null -eq $aVal) {
    $aLabel = Prompt-Input "Label for Input A (e.g. Thunderbolt)"
    $aValRaw = Prompt-Input "VCP decimal value for '$aLabel'"
    $aVal    = [int]$aValRaw
} else {
    $aLabel = $aKey
}
Write-Host "  Input A: $aLabel = $aVal" -ForegroundColor Green

# ── Step 7: Input B ────────────────────────────────────────────────────────────

Write-Section "Input B  (toggle target)"
$bIdx = Prompt-Choice "Select Input B:" $presetKeys
$bKey = $presetKeys[$bIdx]
$bVal = $InputPresets[$bKey]

if ($null -eq $bVal) {
    $bLabel = Prompt-Input "Label for Input B (e.g. HDMI 2)"
    $bValRaw = Prompt-Input "VCP decimal value for '$bLabel'"
    $bVal    = [int]$bValRaw
} else {
    $bLabel = $bKey
}
Write-Host "  Input B: $bLabel = $bVal" -ForegroundColor Green

# ── Step 8: Output location ────────────────────────────────────────────────────

Write-Section "Output Location"
$outDir = Prompt-Input "Save generated files to folder" $CmmWorkDir

if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    Write-Host "  Created folder: $outDir" -ForegroundColor DarkGray
}

$safeLabel  = $targetLbl -replace '[^\w]', '_'
$scriptName = "toggle_${safeLabel}.ps1"
$scriptPath = Join-Path $outDir $scriptName
$readmePath = Join-Path $outDir "README_${safeLabel}.md"
$stateId    = "toggle_state_${safeLabel}"
$logName    = "toggle_${safeLabel}_error.log"
$logPath    = Join-Path $outDir $logName

# ── Generate toggle script ─────────────────────────────────────────────────────

$TaskUpdate1 = "2"  # just a comment marker

$generatedToggle = @"
#Requires -Version 5.1
# Auto-generated by generate_toggle.ps1
# Monitor  : $targetLbl
# Path     : $targetMon
# Toggle   : VCP $vcpCode  |  $aLabel ($aVal)  <->  $bLabel ($bVal)
# Generated: $(Get-Date -f 'yyyy-MM-dd HH:mm:ss')

`$cmm       = "$CmmExe"
`$workDir   = "$CmmWorkDir"
`$monitor   = "$targetMon"
`$stateFile = "`$env:TEMP\$stateId.txt"
`$logFile   = "$logPath"

# ControlMyMonitor must run from its own directory.
Push-Location `$workDir

try {
    `$state = if (Test-Path `$stateFile) { (Get-Content `$stateFile -Raw).Trim() } else { "A" }

    if (`$state -eq "A") {
        & `$cmm /SetValue `$monitor $vcpCode $bVal | Out-Null
        "B" | Set-Content `$stateFile
        Write-Host "Switched: $aLabel -> $bLabel"
    } else {
        & `$cmm /SetValue `$monitor $vcpCode $aVal | Out-Null
        "A" | Set-Content `$stateFile
        Write-Host "Switched: $bLabel -> $aLabel"
    }
}
catch {
    "`$(Get-Date -f 'yyyy-MM-dd HH:mm:ss')  ERROR: `$_" | Out-File `$logFile -Append
    Write-Error `$_
}
finally {
    Pop-Location
}
"@

$generatedToggle | Set-Content $scriptPath -Encoding UTF8

# ── Generate README ────────────────────────────────────────────────────────────

$psArgs    = "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`""
$psCommand = "powershell.exe $psArgs"

$generatedReadme = @"
# Toggle Script: $targetLbl

Generated on $(Get-Date -f 'yyyy-MM-dd HH:mm:ss')

---

## Requirements

### ControlMyMonitor *(required)*

This script depends on **ControlMyMonitor** by NirSoft to send VCP commands to
your monitor over DDC/CI.

- Download: https://www.nirsoft.net/utils/control_my_monitor.html
- Default install path expected: ``C:\Program Files\controlmymonitor\ControlMyMonitor.exe``
- Your monitor must have **DDC/CI enabled** in its OSD settings

### Dell Display and Peripheral Manager *(optional)*

**Dell Display and Peripheral Manager (DDPM)** is Dell's current display
management app (the successor to the legacy Dell Display Manager).

- It is not required to run this script
- It can be useful for discovering VCP codes your monitor supports, verifying
  input source names, and managing other monitor settings (brightness,
  contrast, PiP layout, etc.) alongside this script
- Download from the Microsoft Store or Dell's support site for your monitor model

> **Note:** DDPM does not expose scriptable input-switching, which is why
> ControlMyMonitor is used here instead.

---

## What it does

Toggles **VCP $vcpCode** on **$targetLbl** (``$targetMon``) between:

| State | Input | VCP Value |
|-------|-------|-----------|
| A (default) | $aLabel | $aVal |
| B | $bLabel | $bVal |

Each press flips between the two. State is persisted in:
``%TEMP%\$stateId.txt``

Errors are logged to:
``$logPath``

---

## Quick test

Open PowerShell and run:

``````powershell
powershell.exe -ExecutionPolicy Bypass -File "$scriptPath"
``````

---

## Windows Shortcut

1. Right-click Desktop > **New > Shortcut**
2. Paste this as the location:
   ``````
   $psCommand
   ``````
3. Name it (e.g. **Toggle $aLabel / $bLabel**)
4. Optionally right-click > **Properties > Change Icon** to set a custom icon

**To add a keyboard shortcut:**
- Right-click the shortcut > **Properties**
- Click the **Shortcut key** field and press your desired combo (e.g. ``Ctrl+Alt+T``)

---

## Stream Deck

1. Add a button > **System > Open**
2. Set **App / File** to:
   ``````
   powershell.exe
   ``````
3. Set **Arguments** to:
   ``````
   $psArgs
   ``````
4. Optionally set a title and custom icon

---

## Resetting the toggle state

If the toggle gets out of sync with the actual monitor input, delete the state file to reset to **$aLabel** (state A):

``````
del "%TEMP%\$stateId.txt"
``````

---

## Re-running the generator

To change inputs, VCP code, or target monitor, re-run the generator:

``````powershell
powershell.exe -ExecutionPolicy Bypass -File "$CmmWorkDir\generate_toggle.ps1"
``````
"@

$generatedReadme | Set-Content $readmePath -Encoding UTF8

# ── Summary ────────────────────────────────────────────────────────────────────

Write-Section "Done"
Write-Host ""
Write-Host "  Files written:" -ForegroundColor White
Write-Host "    Toggle script : $scriptPath" -ForegroundColor Green
Write-Host "    README        : $readmePath" -ForegroundColor Green
Write-Host ""
Write-Host "  Stream Deck args:" -ForegroundColor White
Write-Host "    $psArgs" -ForegroundColor Gray
Write-Host ""

if (Prompt-YesNo "Run a test toggle now?") {
    Write-Host ""
    Write-Host "  Running..." -ForegroundColor DarkGray
    & powershell.exe -ExecutionPolicy Bypass -File $scriptPath
    Write-Host "  Done. Run again to toggle back." -ForegroundColor Green
    Write-Host ""
}

Write-Host "  Tip: copy generate_toggle.ps1 to $CmmWorkDir to keep everything together." -ForegroundColor DarkGray
Write-Host ""

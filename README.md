# monitor-toggle

PowerShell scripts for toggling monitor inputs on Windows using [ControlMyMonitor](https://www.nirsoft.net/utils/control_my_monitor.html) — works great with Stream Deck or keyboard shortcuts.

## What's included

- **`generate_toggle.ps1`** — interactive setup wizard. Run this once to detect your displays, label them, pick which inputs to toggle (USB-C, HDMI, DisplayPort, etc.), and generate a ready-to-use toggle script + README.
- **`toggle_pip_monitor.ps1`** — example generated script for toggling the PiP sub-input on a Dell P3421W between USB-C and HDMI.

## Requirements

- **[ControlMyMonitor](https://www.nirsoft.net/utils/control_my_monitor.html)** by NirSoft — required. Install to `C:\Program Files\controlmymonitor\`.
- Your monitor must have **DDC/CI enabled** in its OSD settings.
- **[Dell Display and Peripheral Manager](https://www.microsoft.com/store/apps/9PJZFHTCT4D4)** (optional) — useful for discovering VCP codes and managing other monitor settings alongside these scripts.
- Windows PowerShell 5.1 or later.

## Quick start

1. Install ControlMyMonitor and enable DDC/CI on your monitor.
2. Copy `generate_toggle.ps1` to `C:\Program Files\controlmymonitor\`.
3. Run it:
   ```powershell
   powershell.exe -ExecutionPolicy Bypass -File "C:\Program Files\controlmymonitor\generate_toggle.ps1"
   ```
4. Follow the prompts — it will detect your displays, ask you to label them, pick inputs, and write the toggle script.
5. Wire up the generated script to a Stream Deck button or Windows shortcut.

## Stream Deck setup

Add a **System > Open** action with:
- **App**: `powershell.exe`
- **Arguments**: `-ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\Program Files\controlmymonitor\toggle_YourMonitor.ps1"`

## How the toggle works

Each generated script uses a state file in `%TEMP%` to track which input is currently active — no DDC/CI read required, just a fast write. If the state ever drifts out of sync, delete the state file to reset.

## VCP code reference

| Input | VCP 60 (main) | VCP E8 (PiP sub) |
|-------|--------------|------------------|
| DisplayPort | 15 | 15 |
| HDMI | 17 | 17 |
| USB-C | 27 | 27 |
| HDMI 2 | 18 | 18 |

# Runs the local headless quality gate: import, unit tests, sim demo, sim bench,
# greybox bot playthrough, and a headless boot of the battle scene.
# Usage:  powershell -ExecutionPolicy Bypass -File tools\check.ps1
#         powershell -ExecutionPolicy Bypass -File tools\check.ps1 -Godot "C:\path\to\Godot_v4.8-stable_win64_console.exe"

param(
    [string]$Godot = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

if (-not $Godot) { $Godot = $env:GODOT_BIN }

if (-not $Godot) {
    $cmd = Get-Command godot_console -ErrorAction SilentlyContinue
    if (-not $cmd) { $cmd = Get-Command godot -ErrorAction SilentlyContinue }
    if ($cmd) { $Godot = $cmd.Source }
}

if (-not $Godot) {
    $packages = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    $found = Get-ChildItem $packages -Recurse -Filter "Godot_v*_console.exe" -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1
    if ($found) { $Godot = $found.FullName }
}

if (-not $Godot -or -not (Test-Path $Godot)) {
    Write-Host "Godot 4.8 console executable not found. Pass -Godot <path> or set GODOT_BIN." -ForegroundColor Red
    exit 1
}

function Invoke-GodotStep {
    param([string]$Label, [string[]]$GodotArgs)
    Write-Host ""
    Write-Host ">> $Label" -ForegroundColor Cyan
    & $Godot @GodotArgs
    if ($LASTEXITCODE -ne 0) {
        Write-Host "FAILED: $Label (exit code $LASTEXITCODE)" -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

Invoke-GodotStep "Import project" @("--headless", "--path", $root, "--import")
Invoke-GodotStep "Unit tests" @("--headless", "--path", $root, "--script", "res://tests/run_tests.gd")
Invoke-GodotStep "Headless sim demo" @("--headless", "--path", $root, "--script", "res://tools/sim_demo.gd")
Invoke-GodotStep "Sim tick benchmark" @("--headless", "--path", $root, "--script", "res://tools/sim_bench.gd")
Invoke-GodotStep "Greybox bot playthrough" @("--headless", "--path", $root, "--script", "res://tools/greybox_demo.gd")
Invoke-GodotStep "Slice bot playthrough (Hearthgarden 1-1 to 1-6)" @("--headless", "--path", $root, "--script", "res://tools/slice_demo.gd")

# Boot the playable battle scene headless for a couple of seconds of frames and
# fail if any script error is printed (Godot can exit 0 after script errors).
Write-Host ""
Write-Host ">> Battle scene headless boot" -ForegroundColor Cyan
$previousErrorAction = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$battleOutput = & $Godot --headless --path $root "res://src/battle/battle.tscn" --quit-after 150 2>&1 | ForEach-Object { $_.ToString() } | Out-String
$battleExit = $LASTEXITCODE
$ErrorActionPreference = $previousErrorAction
Write-Host $battleOutput.Trim()
if ($battleExit -ne 0) {
    Write-Host "FAILED: Battle scene headless boot (exit code $battleExit)" -ForegroundColor Red
    exit $battleExit
}
if ($battleOutput -match "SCRIPT ERROR|Parse Error|Invalid call|Nonexistent function|Failed to load script") {
    Write-Host "FAILED: Battle scene headless boot reported script errors." -ForegroundColor Red
    exit 1
}

# Boot the UI scenes headless as well (title, garden select, pre-battle briefing).
foreach ($scene in @("res://src/ui/briefing.tscn", "res://src/ui/level_select.tscn", "res://src/ui/main_menu.tscn")) {
    Write-Host ""
    Write-Host ">> UI scene headless boot: $scene" -ForegroundColor Cyan
    $ErrorActionPreference = "Continue"
    $sceneOutput = & $Godot --headless --path $root $scene --quit-after 40 2>&1 | ForEach-Object { $_.ToString() } | Out-String
    $sceneExit = $LASTEXITCODE
    $ErrorActionPreference = $previousErrorAction
    Write-Host $sceneOutput.Trim()
    if ($sceneExit -ne 0) {
        Write-Host "FAILED: UI scene headless boot $scene (exit code $sceneExit)" -ForegroundColor Red
        exit $sceneExit
    }
    if ($sceneOutput -match "SCRIPT ERROR|Parse Error|Invalid call|Nonexistent function|Failed to load script") {
        Write-Host "FAILED: UI scene headless boot $scene reported script errors." -ForegroundColor Red
        exit 1
    }
}

Write-Host ""
Write-Host "All headless checks passed." -ForegroundColor Green

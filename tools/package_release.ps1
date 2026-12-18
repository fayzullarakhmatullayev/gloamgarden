#requires -Version 5.1
<#
.SYNOPSIS
  Packages the public, unzip-and-play Windows build of Gloamgarden.

.DESCRIPTION
  Exports the "Windows Desktop" preset from export_presets.cfg into ONE
  self-contained executable (build\windows\Gloamgarden.exe, game data embedded -
  no installer, no Godot needed by the player) and zips it with the release docs
  from tools\release\:

      dist\Gloamgarden-v<version>-windows-x64.zip
        Gloamgarden.exe
        HOW TO PLAY.txt
        CREDITS.txt
        Godot-License.txt

  Attach the zip to a GitHub Release (or any download page). build\ and dist\
  are git-ignored; only the sources of the package are committed.

  Requirements:
    * Godot 4.8 (auto-detected from the winget install or `godot` on PATH;
      override with -Godot "C:\path\to\Godot_v4.8-stable_win64_console.exe").
    * Godot 4.8 export templates in %APPDATA%\Godot\export_templates\4.8.stable\
      (needs windows_release_x86_64.exe). One-time install:
        curl.exe -L -o templates.tpz https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz
        # extract the archive, then copy the CONTENTS of its templates\ folder
        # into %APPDATA%\Godot\export_templates\4.8.stable\
    * Optional: rcedit-x64.exe in %APPDATA%\Godot\ (lets Godot stamp the icon
      and version info into the .exe during export).

.PARAMETER Godot
  Full path to the Godot executable. Auto-detected when omitted.

.PARAMETER Preset
  Export preset name in export_presets.cfg. Default: "Windows Desktop".

.PARAMETER SkipImport
  Skip the headless import step (use only if .godot\imported is already fresh).
#>
param(
    [string]$Godot = "",
    [string]$Preset = "Windows Desktop",
    [switch]$SkipImport
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

function Find-GodotExe {
    param([string]$Explicit)
    if ($Explicit) {
        if (-not (Test-Path $Explicit)) { throw "Godot executable not found: $Explicit" }
        return (Resolve-Path $Explicit).Path
    }
    # 1. Winget install used by this project's docs.
    $pkg = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (Test-Path $pkg) {
        $hit = Get-ChildItem $pkg -Recurse -Filter "Godot_v*_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    # 2. Anything named godot / godot_console on PATH.
    foreach ($name in @("godot_console", "godot")) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }
    throw "Godot executable not found. Pass -Godot 'C:\path\to\Godot_v4.8-stable_win64_console.exe'."
}

# --- Version (single source of truth: project.godot) --------------------------
$projectText = Get-Content (Join-Path $root "project.godot") -Raw
if ($projectText -notmatch '(?m)^config/version="([^"]+)"') {
    throw "Could not read config/version from project.godot"
}
$version = $Matches[1]

# --- Export templates ---------------------------------------------------------
$templatesDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"
$releaseTemplate = Join-Path $templatesDir "windows_release_x86_64.exe"
if (-not (Test-Path $releaseTemplate)) {
    $msg = "Godot 4.8 export templates not installed: missing " + $releaseTemplate + "`n"
    $msg += "Download https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz , "
    $msg += "extract its templates\ folder, and copy the files into " + $templatesDir
    throw $msg
}

$godot = Find-GodotExe $Godot
Write-Host "Godot:    $godot"
Write-Host "Version:  $version"

# --- Import -------------------------------------------------------------------
if (-not $SkipImport) {
    Write-Host "Importing project..."
    & $godot --headless --path $root --import | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Godot import failed (exit $LASTEXITCODE)" }
}

# --- Export -------------------------------------------------------------------
$buildDir = Join-Path $root "build\windows"
$exePath = Join-Path $buildDir "Gloamgarden.exe"
if (-not (Test-Path $buildDir)) { New-Item -ItemType Directory -Force $buildDir | Out-Null }
if (Test-Path $exePath) { Remove-Item $exePath -Force }

Write-Host "Exporting preset '$Preset'..."
& $godot --headless --path $root --export-release $Preset $exePath
if ($LASTEXITCODE -ne 0) { throw "Godot export failed (exit $LASTEXITCODE)" }
if (-not (Test-Path $exePath)) { throw "Export finished but $exePath was not created." }

# --- Stage + zip ---------------------------------------------------------------
$distDir = Join-Path $root "dist"
$zip = Join-Path $distDir "Gloamgarden-v$version-windows-x64.zip"
$stage = Join-Path $distDir "stage-Gloamgarden-v$version-windows-x64"
if (-not (Test-Path $distDir)) { New-Item -ItemType Directory -Force $distDir | Out-Null }
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
if (Test-Path $zip) { Remove-Item $zip -Force }

Copy-Item $exePath (Join-Path $stage "Gloamgarden.exe")
foreach ($doc in @("HOW TO PLAY.txt", "CREDITS.txt", "Godot-License.txt")) {
    $src = Join-Path $root "tools\release\$doc"
    if (-not (Test-Path $src)) { throw "Missing release doc: $src" }
    Copy-Item $src (Join-Path $stage $doc)
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $stage, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
Remove-Item $stage -Recurse -Force

$exeMb = [math]::Round((Get-Item $exePath).Length / 1MB, 1)
$zipMb = [math]::Round((Get-Item $zip).Length / 1MB, 1)
Write-Host ""
Write-Host "Built $zip  ($zipMb MB)"
Write-Host "  Gloamgarden.exe   $exeMb MB - single self-contained executable"
Write-Host "  HOW TO PLAY.txt, CREDITS.txt, Godot-License.txt"
Write-Host ""
Write-Host "Publish: attach the zip to a GitHub Release, e.g."
Write-Host "  https://github.com/fayzullarakhmatullayev/gloamgarden/releases/new"

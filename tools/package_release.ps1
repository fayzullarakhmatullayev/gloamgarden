#requires -Version 5.1
<#
.SYNOPSIS
  Packages the public, download-and-play builds of Gloamgarden (Windows x64 and Linux x64).

.DESCRIPTION
  Exports the presets from export_presets.cfg into self-contained builds (game data
  embedded - no installer, no Godot needed by the player) and packages them with the
  release docs from tools\release\:

      dist\Gloamgarden-v<version>-windows-x64.zip
        Gloamgarden.exe
        HOW TO PLAY.txt
        CREDITS.txt
        Godot-License.txt

      dist\Gloamgarden-v<version>-linux-x64.tar.gz
        Gloamgarden-v<version>-linux-x64\
          Gloamgarden.x86_64       (mode 755 - executable after extraction)
          HOW TO PLAY.txt
          CREDITS.txt
          Godot-License.txt

  Attach the archives to a GitHub Release (or any download page). build\ and dist\
  are git-ignored; only the sources of the package are committed.

  Requirements:
    * Godot 4.8 (auto-detected from the winget install or `godot` on PATH;
      override with -Godot "C:\path\to\Godot_v4.8-stable_win64_console.exe").
    * Godot 4.8 export templates in %APPDATA%\Godot\export_templates\4.8.stable\
      (needs windows_release_x86_64.exe for Windows and linux_release.x86_64 for
      Linux). One-time install:
        curl.exe -L -o templates.tpz https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz
        # extract the archive, then copy the CONTENTS of its templates\ folder
        # into %APPDATA%\Godot\export_templates\4.8.stable\
    * Optional: rcedit-x64.exe in %APPDATA%\Godot\ (lets Godot stamp the icon
      and version info into the Windows .exe during export).
    * Linux packaging uses the GNU tar that ships with Git for Windows
      (C:\Program Files\Git\usr\bin\tar.exe) so the executable bit is stored in
      the archive. No Linux machine or WSL is needed to build the archive.

.PARAMETER Godot
  Full path to the Godot executable. Auto-detected when omitted.

.PARAMETER Platform
  Which build(s) to package: "windows", "linux" or "all" (default: "all").

.PARAMETER SkipImport
  Skip the headless import step (use only if .godot\imported is already fresh).
#>
param(
    [string]$Godot = "",
    [ValidateSet("all", "windows", "linux")]
    [string]$Platform = "all",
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

function Find-GnuTar {
    # GNU tar from Git for Windows (not the bsdtar in System32, which writes
    # -rw-rw-rw- into the archive and loses the executable bit).
    $candidates = @()
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($gitCmd) {
        $gitRoot = Split-Path -Parent (Split-Path -Parent $gitCmd.Source)
        $candidates += (Join-Path $gitRoot "usr\bin\tar.exe")
    }
    $candidates += "C:\Program Files\Git\usr\bin\tar.exe"
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c)) { return (Resolve-Path $c).Path }
    }
    throw "GNU tar (from Git for Windows) not found - it is needed to build the Linux archive with the executable bit set."
}

# --- Version (single source of truth: project.godot) --------------------------
$projectText = Get-Content (Join-Path $root "project.godot") -Raw
if ($projectText -notmatch '(?m)^config/version="([^"]+)"') {
    throw "Could not read config/version from project.godot"
}
$version = $Matches[1]

$wantWindows = ($Platform -eq "all" -or $Platform -eq "windows")
$wantLinux = ($Platform -eq "all" -or $Platform -eq "linux")

# --- Export templates ---------------------------------------------------------
$templatesDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"
$neededTemplates = @()
if ($wantWindows) { $neededTemplates += "windows_release_x86_64.exe" }
if ($wantLinux) { $neededTemplates += "linux_release.x86_64" }
foreach ($tpl in $neededTemplates) {
    $tplPath = Join-Path $templatesDir $tpl
    if (-not (Test-Path $tplPath)) {
        $msg = "Godot 4.8 export templates not installed: missing " + $tplPath + "`n"
        $msg += "Download https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz , "
        $msg += "extract its templates\ folder, and copy the files into " + $templatesDir
        throw $msg
    }
}

$releaseDocs = @("HOW TO PLAY.txt", "CREDITS.txt", "Godot-License.txt")
foreach ($doc in $releaseDocs) {
    $src = Join-Path $root "tools\release\$doc"
    if (-not (Test-Path $src)) { throw "Missing release doc: $src" }
}

$godot = Find-GodotExe $Godot
Write-Host "Godot:    $godot"
Write-Host "Version:  $version"
Write-Host "Platform: $Platform"

# --- Import -------------------------------------------------------------------
if (-not $SkipImport) {
    Write-Host "Importing project..."
    & $godot --headless --path $root --import | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Godot import failed (exit $LASTEXITCODE)" }
}

$distDir = Join-Path $root "dist"
if (-not (Test-Path $distDir)) { New-Item -ItemType Directory -Force $distDir | Out-Null }

# --- Windows: single embedded-PCK exe in a flat zip ---------------------------
if ($wantWindows) {
    $buildDir = Join-Path $root "build\windows"
    $exePath = Join-Path $buildDir "Gloamgarden.exe"
    if (-not (Test-Path $buildDir)) { New-Item -ItemType Directory -Force $buildDir | Out-Null }
    if (Test-Path $exePath) { Remove-Item $exePath -Force }

    Write-Host "Exporting preset 'Windows Desktop'..."
    & $godot --headless --path $root --export-release "Windows Desktop" $exePath
    if ($LASTEXITCODE -ne 0) { throw "Godot export failed (exit $LASTEXITCODE)" }
    if (-not (Test-Path $exePath)) { throw "Export finished but $exePath was not created." }

    $zip = Join-Path $distDir "Gloamgarden-v$version-windows-x64.zip"
    $stage = Join-Path $distDir "stage-Gloamgarden-v$version-windows-x64"
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    New-Item -ItemType Directory -Force $stage | Out-Null
    if (Test-Path $zip) { Remove-Item $zip -Force }

    Copy-Item $exePath (Join-Path $stage "Gloamgarden.exe")
    foreach ($doc in $releaseDocs) {
        Copy-Item (Join-Path $root "tools\release\$doc") (Join-Path $stage $doc)
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory(
        $stage, $zip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
    Remove-Item $stage -Recurse -Force

    $exeMb = [math]::Round((Get-Item $exePath).Length / 1MB, 1)
    $zipMb = [math]::Round((Get-Item $zip).Length / 1MB, 1)
    Write-Host "Built $zip  ($zipMb MB)"
    Write-Host "  Gloamgarden.exe   $exeMb MB - single self-contained executable"
    Write-Host "  HOW TO PLAY.txt, CREDITS.txt, Godot-License.txt"
}

# --- Linux: single embedded-PCK executable in a tar.gz with one top folder ----
if ($wantLinux) {
    $gnuTar = Find-GnuTar
    $buildDir = Join-Path $root "build\linux"
    $binPath = Join-Path $buildDir "Gloamgarden.x86_64"
    if (-not (Test-Path $buildDir)) { New-Item -ItemType Directory -Force $buildDir | Out-Null }
    if (Test-Path $binPath) { Remove-Item $binPath -Force }

    Write-Host "Exporting preset 'Linux'..."
    & $godot --headless --path $root --export-release "Linux" $binPath
    if ($LASTEXITCODE -ne 0) { throw "Godot export failed (exit $LASTEXITCODE)" }
    if (-not (Test-Path $binPath)) { throw "Export finished but $binPath was not created." }

    $leaf = "Gloamgarden-v$version-linux-x64"
    $tarGz = Join-Path $distDir "$leaf.tar.gz"
    # The staging folder is already named like the archive's single top-level folder.
    $stage = Join-Path $distDir $leaf
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    New-Item -ItemType Directory -Force $stage | Out-Null
    if (Test-Path $tarGz) { Remove-Item $tarGz -Force }

    Copy-Item $binPath (Join-Path $stage "Gloamgarden.x86_64")
    foreach ($doc in $releaseDocs) {
        Copy-Item (Join-Path $root "tools\release\$doc") (Join-Path $stage $doc)
    }

    # GNU tar needs its sibling gzip on PATH; --force-local stops it treating a
    # "C:\..." archive path as a remote host; --mode=755 stores the executable bit.
    $oldPath = $env:PATH
    $env:PATH = (Split-Path -Parent $gnuTar) + ";" + $oldPath
    try {
        Push-Location $distDir
        try {
            & $gnuTar --force-local --owner=0 --group=0 --numeric-owner --mode=755 -czf "$leaf.tar.gz" $leaf
            if ($LASTEXITCODE -ne 0) { throw "tar failed (exit $LASTEXITCODE)" }
        } finally { Pop-Location }
    } finally { $env:PATH = $oldPath }
    Remove-Item $stage -Recurse -Force

    $binMb = [math]::Round((Get-Item $binPath).Length / 1MB, 1)
    $tarMb = [math]::Round((Get-Item $tarGz).Length / 1MB, 1)
    Write-Host "Built $tarGz  ($tarMb MB)"
    Write-Host "  $leaf/Gloamgarden.x86_64   $binMb MB - single self-contained executable (mode 755)"
    Write-Host "  $leaf/HOW TO PLAY.txt, CREDITS.txt, Godot-License.txt"
}

Write-Host ""
Write-Host "Publish: attach the archive(s) to a GitHub Release, e.g."
Write-Host "  https://github.com/fayzullarakhmatullayev/gloamgarden/releases/new"

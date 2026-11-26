<#
.SYNOPSIS
  1-Click Customer Release Installer Builder for KALLAH POS (Windows x64).
  Builds `flutter build windows --release`, compiles the single Inno Setup
  installer `KALLAH_POS_Setup_<version>.exe`, and prints its SHA-256 checksum
  for Hosting / R2 auto-update publishing.
#>
param(
    [switch]$SkipFlutterBuild
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
Push-Location $RepoRoot

try {
    # 1. Read version from pubspec.yaml (e.g. "1.0.0+3" -> "1.0.0")
    $pubspec = Get-Content (Join-Path $RepoRoot "pubspec.yaml") -Raw
    if ($pubspec -match '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)') {
        $appVersion = $Matches[1]
    } else {
        $appVersion = "1.0.0"
    }
    Write-Host "=== KALLAH POS Windows Installer Builder (v$appVersion) ===" -ForegroundColor Cyan

    # 2. Build Windows Release binary
    if (-not $SkipFlutterBuild) {
        Write-Host "[1/3] Running flutter build windows --release ..." -ForegroundColor Yellow
        & flutter build windows --release
        if ($LASTEXITCODE -ne 0) {
            throw "flutter build windows --release failed with exit code $LASTEXITCODE"
        }
    }

    $releaseExe = Join-Path $RepoRoot "build\windows\x64\runner\Release\KALLAH_POS.exe"
    if (-not (Test-Path $releaseExe)) {
        throw "Release executable not found at $releaseExe"
    }

    # 3. Locate Inno Setup 6 compiler (ISCC.exe)
    $isccCandidates = @(
        @(
            (Get-Command iscc -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
            "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
            "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
            "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
        ) | Where-Object { $_ -and (Test-Path $_) }
    )

    if ($isccCandidates.Count -eq 0) {
        throw "Inno Setup 6 (ISCC.exe) not found. Install it once via: winget install JRSoftware.InnoSetup"
    }
    $iscc = $isccCandidates[0]
    Write-Host "[2/3] Compiling single installer with Inno Setup ($iscc) ..." -ForegroundColor Yellow

    $issPath = Join-Path $PSScriptRoot "kallah_pos_setup.iss"
    & $iscc "/DMyAppVersion=$appVersion" $issPath
    if ($LASTEXITCODE -ne 0) {
        throw "ISCC failed with exit code $LASTEXITCODE"
    }

    # 4. Print final installer path, size, and SHA-256 hash
    $outExe = Join-Path $PSScriptRoot "output\KALLAH_POS_Setup_$appVersion.exe"
    if (-not (Test-Path $outExe)) {
        throw "Expected installer not found at $outExe"
    }
    $hash = (Get-FileHash -Path $outExe -Algorithm SHA256).Hash.ToLowerInvariant()
    $sizeMb = [Math]::Round((Get-Item $outExe).Length / 1MB, 2)

    Write-Host ""
    Write-Host "[3/3] BUILD SUCCESSFUL!" -ForegroundColor Green
    Write-Host "  Installer : $outExe ($sizeMb MB)"
    Write-Host "  Version   : $appVersion"
    Write-Host "  SHA-256   : $hash"
    Write-Host ""
    Write-Host "Silent in-place upgrade test command:" -ForegroundColor DarkGray
    Write-Host "  `"$outExe`" /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS" -ForegroundColor DarkGray
} finally {
    Pop-Location
}

# KALLAH POS Windows desktop release package for manual Cloudflare R2 upload.
# Run from the APP repository root:
# powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$previousLocation = (Get-Location).Path

try {
    if ($env:OS -ne 'Windows_NT') {
        throw 'Windows desktop release must be built on Windows with Visual Studio C++ tools.'
    }
    Set-Location -LiteralPath $repoRoot

    $pubspecPath = Join-Path $repoRoot 'pubspec.yaml'
    if (-not (Test-Path -LiteralPath $pubspecPath -PathType Leaf)) {
        throw "pubspec.yaml is missing from $repoRoot"
    }

    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($null -ne $git) {
        $branch = (& $git.Source branch --show-current).Trim()
        if ($LASTEXITCODE -ne 0) { throw 'Unable to check the current Git branch.' }
        if ($branch -ne 'v1.0.1') {
            throw "Build only from approved branch v1.0.1 (current: $branch)."
        }
        if (@(& $git.Source status --porcelain).Count -gt 0) {
            Write-Warning 'Uncommitted local edits will be included in this build.'
        }
    } else {
        Write-Warning 'Git unavailable; cannot verify branch v1.0.1.'
    }

    $pubspec = Get-Content -LiteralPath $pubspecPath -Raw
    $match = [regex]::Match(
        $pubspec,
        '(?m)^\s*version:\s*(\d+\.\d+\.\d+)\+([1-9]\d*)\s*$'
    )
    if (-not $match.Success) {
        throw 'Expected pubspec.yaml version format such as 1.0.0+2.'
    }
    $version = $match.Groups[1].Value
    $build = [int]$match.Groups[2].Value
    $displayVersion = $version -replace '\.0$', ''

    # Do not rename the existing Windows executable or change the Windows CMake project.
    $cmake = Get-Content -LiteralPath (Join-Path $repoRoot 'windows\CMakeLists.txt') -Raw
    if ($cmake -notmatch 'set\(BINARY_NAME\s+"app_kallah_pos"\)') {
        throw 'Windows executable name has changed. Verify packaging before proceeding.'
    }

    $flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
    $flutterExe = $null
    if ($null -ne $flutterCmd) {
        $flutterExe = $flutterCmd.Source
    } else {
        $candidates = @()
        if (-not [string]::IsNullOrWhiteSpace($env:FLUTTER_ROOT)) {
            $candidates += (Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat')
        }
        $candidates += @(
            'C:\src\flutter\bin\flutter.bat',
            'C:\flutter\bin\flutter.bat',
            'D:\flutter\bin\flutter.bat'
        )
        foreach ($candidate in $candidates) {
            if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                $flutterExe = $candidate
                break
            }
        }
    }
    if (-not $flutterExe) {
        throw 'Flutter not found. Add Flutter SDK bin to PATH; run flutter doctor -v.'
    }

    Write-Host "KALLAH POS Windows v$displayVersion (Flutter $version, build $build)" -ForegroundColor Cyan
    Write-Host 'Requires Visual Studio Desktop development with C++ and Windows SDK.' -ForegroundColor Yellow
    Write-Host 'NOTE: SQLCipher Windows build may also require Visual Studio ATL headers (atlstr.h).' -ForegroundColor Yellow

    $pubTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe pub get
    $pubTimer.Stop()
    Write-Host "Dependency resolution duration: $($pubTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)." }

    $buildTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe build windows --release --no-pub
    $buildTimer.Stop()
    Write-Host "Windows release compilation duration: $($buildTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) {
        throw "Windows build failed ($LASTEXITCODE). Check flutter doctor -v, Visual Studio C++/SDK and SQLCipher ATL dependencies."
    }

    # Flutter changed the standard Windows output location in recent versions.
    $releaseLocations = @(
        (Join-Path $repoRoot 'build\windows\x64\runner\Release'),
        (Join-Path $repoRoot 'build\windows\runner\Release')
    )
    $releaseDir = $null
    foreach ($candidate in $releaseLocations) {
        if (Test-Path -LiteralPath (Join-Path $candidate 'app_kallah_pos.exe') -PathType Leaf) {
            $releaseDir = $candidate
            break
        }
    }
    if (-not $releaseDir) {
        throw 'Built Windows runner not found. Expected build\windows\x64\runner\Release\app_kallah_pos.exe.'
    }

    foreach ($required in @('app_kallah_pos.exe', 'flutter_windows.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $releaseDir $required) -PathType Leaf)) {
            throw "Required Windows runtime file is missing: $required"
        }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $releaseDir 'data') -PathType Container)) {
        throw 'Windows Release data directory missing; EXE alone cannot run.'
    }

    # Bundle the WHOLE Release directory, including DLLs and data.
    $r2Dir = Join-Path $repoRoot 'build\R2_Upload\app-updates\kallah-pos\windows'
    $r2ReleaseDir = Join-Path $r2Dir 'releases'
    New-Item -ItemType Directory -Path $r2ReleaseDir -Force | Out-Null
    $zipName = "kallah-pos-windows-v$version-b$build.zip"
    $zipPath = Join-Path $r2ReleaseDir $zipName
    $packageTimer = [System.Diagnostics.Stopwatch]::StartNew()
    Compress-Archive -Path (Join-Path $releaseDir '*') -DestinationPath $zipPath -CompressionLevel Optimal -Force
    $packageTimer.Stop()
    Write-Host "ZIP packaging duration: $($packageTimer.Elapsed)" -ForegroundColor Cyan

    if (-not (Test-Path -LiteralPath $zipPath -PathType Leaf)) {
        throw 'Windows release ZIP not found after packaging.'
    }
    if ((Get-Item -LiteralPath $zipPath).Length -le 0) {
        throw 'Windows release ZIP is empty.'
    }

    # Inspect the archive without unzipping; avoid incomplete distributions.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        $entryNames = @($archive.Entries | ForEach-Object { $_.FullName -replace '\\', '/' })
        foreach ($required in @('app_kallah_pos.exe', 'flutter_windows.dll')) {
            if ($entryNames -notcontains $required) {
                throw "Windows ZIP is missing: $required"
            }
        }
        if (@($entryNames | Where-Object { $_ -like 'data/*' }).Count -eq 0) {
            throw 'Windows ZIP is missing Flutter data files.'
        }
    } finally {
        $archive.Dispose()
    }

    $sha256 = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $r2Key = "app-updates/kallah-pos/windows/releases/$zipName"

    # Informational metadata ONLY; no Windows updater or installer exists.
    $releaseInfo = [ordered]@{
        product       = 'KALLAH POS'
        developer     = 'dnatechy'
        platform      = 'windows'
        version       = $displayVersion
        build_number  = $build
        archive_key   = $r2Key
        archive_sha256 = $sha256
        package_type  = 'portable-zip'
    }
    $infoFile = Join-Path $r2Dir 'release-info.json'
    [System.IO.File]::WriteAllText(
        $infoFile,
        ($releaseInfo | ConvertTo-Json -Depth 3),
        [System.Text.UTF8Encoding]::new($false)
    )

    Write-Host ''
    Write-Host 'WINDOWS BUILD & ZIP PACKAGE COMPLETE' -ForegroundColor Green
    Write-Host "App executable: $(Join-Path $releaseDir 'app_kallah_pos.exe')"
    Write-Host "R2 bucket:     kallah"
    Write-Host "ZIP file:      $zipPath"
    Write-Host "R2 object key: $r2Key"
    Write-Host "Release info:  $infoFile"
    Write-Host "Version:       $displayVersion (build $build)"
    Write-Host "SHA-256:       $sha256"
    Write-Warning 'Windows EXE is NOT code-signed and the ZIP is NOT an installer or auto-updater.'
    Write-Host 'To test: open the complete Release folder and run app_kallah_pos.exe.' -ForegroundColor Yellow
    Write-Host 'To distribute: upload the ZIP to R2, then download and extract it on Windows.' -ForegroundColor Yellow
    Write-Host 'Future releases: increase the +build number in pubspec.yaml before building.' -ForegroundColor Yellow
} finally {
    Set-Location -LiteralPath $previousLocation
}

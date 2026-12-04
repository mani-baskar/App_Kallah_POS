# KALLAH POS Windows single-installer + Cloudflare R2 release builder.
# Run from the APP repository root on branch v1.0.1:
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1"
# Optional:
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Windows_R2.ps1" -SkipFlutterBuild

[CmdletBinding()]
param(
    [switch]$SkipFlutterBuild,
    [switch]$PublishToR2,
    [ValidateSet('prd', 'dev', 'tst')]
    [string]$Environment = 'prd',
    [switch]$NoAutoBump,
    [switch]$ForceBump,
    [string]$R2WindowsDir = 'R:\app-updates\kallah-pos\windows',
    [string]$LeasePublicKeyHex = $env:KALLAH_LEASE_PUBLIC_KEY_HEX
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$previousLocation = (Get-Location).Path
$pubspecPath = Join-Path $repoRoot 'pubspec.yaml'
$originalPubspecContent = $null
$pubspecBumped = $false
$publishSucceeded = $false

$releaseEnvironment = $Environment.ToLowerInvariant()
$r2Bucket = if ($releaseEnvironment -eq 'prd') { 'kallah' } else { "kallah-$releaseEnvironment" }
$r2Remote = "r2:$r2Bucket/app-updates/kallah-pos/windows"
$rcloneExe = $null
if ($releaseEnvironment -ne 'prd') {
    if ($SkipFlutterBuild) { throw 'DEV/TST installers require a fresh Flutter build.' }
    if ($PSBoundParameters.ContainsKey('R2WindowsDir')) {
        throw 'DEV/TST use their environment R2 bucket through rclone, without a mounted directory override.'
    }
    if (-not $PSBoundParameters.ContainsKey('LeasePublicKeyHex')) {
        $LeasePublicKeyHex = [Environment]::GetEnvironmentVariable(
            "KALLAH_LEASE_PUBLIC_KEY_HEX_$($releaseEnvironment.ToUpperInvariant())"
        )
    }
    if ($LeasePublicKeyHex -notmatch '^[0-9a-fA-F]{64}$') {
        throw "A 64-digit Ed25519 public key is required for the $releaseEnvironment build."
    }
    if ($PublishToR2) {
        $rcloneCommand = Get-Command rclone.exe -ErrorAction SilentlyContinue
        $rcloneExe = if ($null -ne $rcloneCommand) { $rcloneCommand.Source } else { 'C:\Tools\rclone\rclone.exe' }
        if (-not (Test-Path -LiteralPath $rcloneExe -PathType Leaf)) {
            throw 'rclone.exe is required for DEV/TST publishing.'
        }
    }
}
$leaseDefines = @()
foreach ($keyEnvironment in @('prd', 'dev', 'tst')) {
    $define = if ($keyEnvironment -eq 'prd') { 'KALLAH_LEASE_PUBLIC_KEY_HEX' } else {
        "KALLAH_LEASE_PUBLIC_KEY_HEX_$($keyEnvironment.ToUpperInvariant())"
    }
    $value = if ($releaseEnvironment -eq $keyEnvironment) { $LeasePublicKeyHex } else {
        [Environment]::GetEnvironmentVariable($define)
    }
    if ($value) { $leaseDefines += "--dart-define=$define=$($value.Trim())" }
}

try {
    if ($env:OS -ne 'Windows_NT') {
        throw 'Windows desktop installer must be built on Windows with Visual Studio C++ tools and Inno Setup 6.'
    }
    if ($PublishToR2 -and $releaseEnvironment -eq 'prd' -and -not (Test-Path -LiteralPath $R2WindowsDir -PathType Container)) {
        throw "R2 mount folder not found: $R2WindowsDir. Mount the R: drive first and retry."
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
    $originalPubspecContent = $pubspec
    $match = [regex]::Match(
        $pubspec,
        '(?m)^(\s*version:\s*)(\d+)\.(\d+)\.(\d+)\+([1-9]\d*)(\s*)$'
    )
    if (-not $match.Success) {
        throw 'Expected pubspec.yaml version format such as 1.0.0+3.'
    }
    $pubMajor = [int]$match.Groups[2].Value
    $pubMinor = [int]$match.Groups[3].Value
    $pubPatch = [int]$match.Groups[4].Value
    $buildNumber = [int]$match.Groups[5].Value
    $versionName = "$pubMajor.$pubMinor.$pubPatch"

    # Auto-bump version by +0.1 (e.g. 1.0 -> 1.1 -> ... -> 1.9 -> 2.0) and +1 build when publishing to R2.
    if ($PublishToR2 -and -not $NoAutoBump) {
        $pubVerKey = ($pubMajor * 10) + $pubMinor
        $r2VerKey = -1
        $r2Build = 0
        $r2Display = $null
        $r2ManifestFile = Join-Path $R2WindowsDir 'latest.json'
        $remoteManifest = $null
        if ($releaseEnvironment -ne 'prd') {
            $remoteManifest = & $rcloneExe cat "$r2Remote/latest.json" --s3-no-check-bucket
            if ($LASTEXITCODE -notin @(0, 3, 4)) {
                throw "Could not read $releaseEnvironment release metadata (rclone exit $LASTEXITCODE)."
            }
        } elseif (Test-Path -LiteralPath $r2ManifestFile -PathType Leaf) {
            $remoteManifest = Get-Content -LiteralPath $r2ManifestFile -Raw
        }
        if ($remoteManifest) {
            try {
                $r2Json = ($remoteManifest -join [Environment]::NewLine) | ConvertFrom-Json
                if ($null -ne $r2Json.version -and "$($r2Json.version)" -match '^(\d+)\.(\d+)') {
                    $r2VerKey = ([int]$Matches[1] * 10) + [int]$Matches[2]
                    $r2Display = "$($r2Json.version)"
                }
                if ($null -ne $r2Json.version_code) {
                    $r2Build = [int]$r2Json.version_code
                }
            } catch {
                Write-Warning "Could not parse existing R2 latest.json ($r2ManifestFile); falling back to pubspec.yaml version."
            }
        }

        $needsBump = $ForceBump -or ($r2VerKey -lt 0) -or ($pubVerKey -le $r2VerKey) -or ($buildNumber -le $r2Build)
        if ($needsBump) {
            $baseVerKey = [Math]::Max($pubVerKey, $r2VerKey)
            $baseBuild = [Math]::Max($buildNumber, $r2Build)
            $nextVerKey = $baseVerKey + 1
            $nextMajor = [int][Math]::Floor($nextVerKey / 10)
            $nextMinor = $nextVerKey % 10
            $prevDisplay = "$pubMajor.$pubMinor"
            $prevBuild = $buildNumber

            $versionName = "$nextMajor.$nextMinor.0"
            $buildNumber = $baseBuild + 1
            $updatedPubspec = [regex]::Replace(
                $pubspec,
                '(?m)^(\s*version:\s*)\d+\.\d+\.\d+\+[1-9]\d*(\r?\n?)$',
                "`${1}$versionName+$buildNumber`${2}",
                1
            )
            $utf8NoBomPub = [System.Text.UTF8Encoding]::new($false)
            [System.IO.File]::WriteAllText($pubspecPath, $updatedPubspec, $utf8NoBomPub)
            $pubspecBumped = $true
            Write-Host "Auto-bumped version (+0.1): $prevDisplay (b$prevBuild) -> $nextMajor.$nextMinor (b$buildNumber) [pubspec.yaml updated]" -ForegroundColor Magenta
        } else {
            Write-Host "Using already-bumped pubspec.yaml version $pubMajor.$pubMinor (b$buildNumber) (ahead of R2 $r2Display b$r2Build). Pass -ForceBump to increment +0.1 again." -ForegroundColor Cyan
        }
    }
    $displayVersion = $versionName -replace '\.0$', ''

    # Verify branded Windows executable name (KALLAH_POS.exe) and preserved AppData identity.
    $cmake = Get-Content -LiteralPath (Join-Path $repoRoot 'windows\CMakeLists.txt') -Raw
    if ($cmake -notmatch 'set\(BINARY_NAME\s+"KALLAH_POS"\)') {
        throw 'Expected BINARY_NAME "KALLAH_POS" in windows\CMakeLists.txt.'
    }

    $issPath = Join-Path $repoRoot 'windows\installer\kallah_pos_setup.iss'
    if (-not (Test-Path -LiteralPath $issPath -PathType Leaf)) {
        throw "Inno Setup script missing: $issPath"
    }

    # Locate Inno Setup 6 compiler (ISCC.exe) upfront before running long C++ builds.
    $isccCandidates = @(
        @(
            (Get-Command iscc -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
            "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
            "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
            "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
        ) | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) }
    )
    if ($isccCandidates.Count -eq 0) {
        throw 'Inno Setup 6 (ISCC.exe) not found. Install once via: winget install JRSoftware.InnoSetup'
    }
    $isccExe = $isccCandidates[0]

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

    if (-not [string]::IsNullOrWhiteSpace($LeasePublicKeyHex)) {
        $LeasePublicKeyHex = $LeasePublicKeyHex.Trim()
        if ($LeasePublicKeyHex -notmatch '^[0-9a-fA-F]{64}$') {
            throw 'KALLAH_LEASE_PUBLIC_KEY_HEX must contain exactly 64 hexadecimal characters.'
        }
    }

    Write-Host "=== KALLAH POS Windows R2 Installer Builder v$displayVersion (Flutter $versionName, build $buildNumber) ===" -ForegroundColor Cyan

    if (-not $SkipFlutterBuild) {
        # Clear stale CMake cache automatically if an older target name (app_kallah_pos) was cached.
        $cmakeRulesDir = Join-Path $repoRoot 'build\windows\x64\flutter'
        if (Test-Path -LiteralPath $cmakeRulesDir) {
            $vcxprojPath = Join-Path $cmakeRulesDir 'flutter_assemble.vcxproj'
            if ((Test-Path -LiteralPath $vcxprojPath) -and ((Get-Content -LiteralPath $vcxprojPath -Raw) -match 'TARGET_FILE_DIR:app_kallah_pos')) {
                Write-Host 'Cleaning legacy CMake target cache in build\windows ...' -ForegroundColor Yellow
                Remove-Item -LiteralPath (Join-Path $repoRoot 'build\windows') -Recurse -Force
            }
        }

        $pubTimer = [System.Diagnostics.Stopwatch]::StartNew()
        & $flutterExe pub get
        $pubTimer.Stop()
        Write-Host "Dependency resolution duration: $($pubTimer.Elapsed)" -ForegroundColor Cyan
        if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)." }

        $flutterBuildArgs = @('build', 'windows', '--release', '--no-pub')
        $flutterBuildArgs += $leaseDefines

        $buildTimer = [System.Diagnostics.Stopwatch]::StartNew()
        & $flutterExe @flutterBuildArgs
        $buildTimer.Stop()
        Write-Host "Windows release compilation duration: $($buildTimer.Elapsed)" -ForegroundColor Cyan
        if ($LASTEXITCODE -ne 0) {
            throw "Windows build failed ($LASTEXITCODE). Check flutter doctor -v and Visual Studio C++/SDK tools."
        }
    }

    $releaseLocations = @(
        (Join-Path $repoRoot 'build\windows\x64\runner\Release'),
        (Join-Path $repoRoot 'build\windows\runner\Release')
    )
    $releaseDir = $null
    foreach ($candidate in $releaseLocations) {
        if (Test-Path -LiteralPath (Join-Path $candidate 'KALLAH_POS.exe') -PathType Leaf) {
            $releaseDir = $candidate
            break
        }
    }
    if (-not $releaseDir) {
        throw 'Built Windows runner not found. Expected build\windows\x64\runner\Release\KALLAH_POS.exe.'
    }

    foreach ($required in @('KALLAH_POS.exe', 'flutter_windows.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $releaseDir $required) -PathType Leaf)) {
            throw "Required Windows runtime file is missing: $required"
        }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $releaseDir 'data') -PathType Container)) {
        throw 'Windows Release data directory missing; installer cannot be packaged.'
    }

    # Prepare R2 folder layout matching Android:
    #   build\R2_Upload\app-updates\kallah-pos\windows\releases\kallah-pos-setup-v<ver>-b<build>.exe
    #   build\R2_Upload\app-updates\kallah-pos\windows\latest.json
    $outputRoot = Join-Path $repoRoot 'build\R2_Upload\app-updates\kallah-pos\windows'
    $outputDir = Join-Path $outputRoot 'releases'
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

    $legacyInfo = Join-Path $outputRoot 'release-info.json'
    if (Test-Path -LiteralPath $legacyInfo -PathType Leaf) {
        Remove-Item -LiteralPath $legacyInfo -Force
    }

    $installerBaseName = "kallah-pos-setup-v$versionName-b$buildNumber"
    $fileName = "$installerBaseName.exe"
    $readyArtifact = Join-Path $outputDir $fileName
    if (Test-Path -LiteralPath $readyArtifact -PathType Leaf) {
        Remove-Item -LiteralPath $readyArtifact -Force
    }

    Write-Host "Compiling single Windows installer with Inno Setup ($isccExe) ..." -ForegroundColor Yellow
    $packageTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $isccExe "/DMyAppVersion=$versionName" "/O$outputDir" "/F$installerBaseName" $issPath
    $packageTimer.Stop()
    Write-Host "Inno Setup packaging duration: $($packageTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) {
        throw "Inno Setup compilation failed ($LASTEXITCODE)."
    }

    if (-not (Test-Path -LiteralPath $readyArtifact -PathType Leaf)) {
        throw "Compiled Windows installer not found: $readyArtifact"
    }
    $fileBytes = (Get-Item -LiteralPath $readyArtifact).Length
    if ($fileBytes -le 0) {
        throw 'Compiled Windows installer is empty.'
    }

    $readyHash = (Get-FileHash -LiteralPath $readyArtifact -Algorithm SHA256).Hash.ToLowerInvariant()
    $sizeMb = [Math]::Round($fileBytes / 1MB, 2)
    $r2ObjectKey = "app-updates/kallah-pos/windows/releases/$fileName"

    # Exact Cloudflare R2 app-update API manifest contract (app/modules/app_updates/service.py).
    $manifest = [ordered]@{
        environment   = $releaseEnvironment
        version       = $displayVersion
        version_code  = $buildNumber
        installer_key = $r2ObjectKey
        sha256        = $readyHash
        force_update  = $false
        release_notes = "KALLAH POS $displayVersion (build $buildNumber)"
    }
    $manifestPath = Join-Path $outputRoot 'latest.json'
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText(
        $manifestPath,
        ($manifest | ConvertTo-Json -Depth 3),
        $utf8NoBom
    )

    if ($PublishToR2 -and $releaseEnvironment -ne 'prd') {
        $destination = "r2:$r2Bucket/$r2ObjectKey"
        & $rcloneExe copyto $readyArtifact $destination --immutable --s3-no-check-bucket
        if ($LASTEXITCODE -ne 0) { throw "Installer upload failed for $r2Bucket." }
        $hashResult = & $rcloneExe hashsum sha256 $destination --download
        if ($LASTEXITCODE -ne 0 -or ($hashResult -join ' ') -notmatch "^$readyHash\s") {
            throw 'Published installer SHA-256 verification failed. The release manifest was not changed.'
        }
        & $rcloneExe copyto $manifestPath "$r2Remote/latest.json" --s3-no-check-bucket
        if ($LASTEXITCODE -ne 0) { throw "Manifest upload failed for $r2Bucket." }
        $publishSucceeded = $true
        Write-Host "PUBLISHED TO $r2Bucket ($releaseEnvironment), build $buildNumber" -ForegroundColor Green
    } elseif ($PublishToR2) {
        Write-Host ''
        Write-Host "Publishing Windows release directly to R2 mount ($R2WindowsDir)..." -ForegroundColor Cyan
        $r2ReleasesDir = Join-Path $R2WindowsDir 'releases'
        if (-not (Test-Path -LiteralPath $r2ReleasesDir -PathType Container)) {
            New-Item -ItemType Directory -Path $r2ReleasesDir -Force | Out-Null
        }
        $r2ExeDest = Join-Path $r2ReleasesDir $fileName
        $r2ManifestDest = Join-Path $R2WindowsDir 'latest.json'

        Write-Host "  1/2 Uploading installer -> $r2ExeDest ($sizeMb MB)" -ForegroundColor Yellow
        Copy-Item -LiteralPath $readyArtifact -Destination $r2ExeDest -Force
        $uploadedHash = (Get-FileHash -LiteralPath $r2ExeDest -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($uploadedHash -ne $readyHash) {
            throw "SHA-256 mismatch on R2 installer ($uploadedHash != $readyHash). Aborting latest.json update."
        }

        Write-Host "  2/2 Uploading manifest -> $r2ManifestDest" -ForegroundColor Yellow
        Copy-Item -LiteralPath $manifestPath -Destination $r2ManifestDest -Force
        $publishSucceeded = $true

        Write-Host ''
        Write-Host 'PUBLISHED TO R2 BUCKET (WINDOWS)' -ForegroundColor Green
        Write-Host "Installer uploaded: $r2ExeDest ($sizeMb MB)"
        Write-Host "Manifest uploaded:  $r2ManifestDest"
        Write-Host "Version:            $displayVersion  |  build: $buildNumber"
        Write-Host "SHA-256 verified:   $uploadedHash"
        Write-Host 'Next -PublishToR2 run will automatically bump +0.1 (e.g. 1.1 -> 1.2).' -ForegroundColor Cyan
    } else {
        Write-Host ''
        Write-Host 'BUILD COMPLETE - MANUAL R2 UPLOAD FILES (WINDOWS)' -ForegroundColor Green
        Write-Host "Bucket:          $r2Bucket"
        Write-Host "Installer local: $readyArtifact ($sizeMb MB)"
        Write-Host "Installer R2:    $r2ObjectKey"
        Write-Host "Manifest local:  $manifestPath"
        Write-Host 'Manifest R2:     app-updates/kallah-pos/windows/latest.json'
        Write-Host "Version:         $displayVersion  |  build: $buildNumber"
        Write-Host "SHA-256:         $readyHash"
        Write-Host 'Upload the versioned .exe into windows/releases/ FIRST, then upload windows/latest.json to R2. Use windows-publish.bat for direct R2 publish.' -ForegroundColor Yellow
        Write-Host 'Increase the +build number in pubspec.yaml before creating a future update.' -ForegroundColor Yellow
    }
} finally {
    if ($pubspecBumped -and -not $publishSucceeded -and $null -ne $originalPubspecContent) {
        $utf8NoBomRollback = [System.Text.UTF8Encoding]::new($false)
        [System.IO.File]::WriteAllText($pubspecPath, $originalPubspecContent, $utf8NoBomRollback)
        Write-Warning 'Build/publish did not complete; rolled back pubspec.yaml to its previous version.'
    }
    Set-Location -LiteralPath $previousLocation
}

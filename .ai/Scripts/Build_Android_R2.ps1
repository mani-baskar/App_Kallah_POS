# KALLAH POS - Common Android build manager
# Run once and choose Phone, Emulator, Combined, or Google Play Store from the menu.
# powershell -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1"
# Optional: add -InstallOnPhone to install the Phone APK after its R2 package is prepared.

[CmdletBinding()]
param(
    [ValidateSet('', 'Phone', 'Emulator', 'Combined', 'PlayStore')]
    [string]$Target = '',
    [switch]$PublishToR2,
    [ValidateSet('prd', 'dev', 'tst')]
    [string]$Environment = 'prd',
    [switch]$NoAutoBump,
    [switch]$ForceBump,
    [string]$R2AndroidDir = 'R:\app-updates\kallah-pos\android',
    [switch]$InstallOnPhone,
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
$r2Remote = "r2:$r2Bucket/app-updates/kallah-pos/android"
$rcloneExe = $null
if ($releaseEnvironment -ne 'prd') {
    if ($PSBoundParameters.ContainsKey('R2AndroidDir')) {
        throw 'DEV/TST use their environment R2 bucket through rclone, without a mounted directory override.'
    }
    if (-not $PSBoundParameters.ContainsKey('LeasePublicKeyHex')) {
        $LeasePublicKeyHex = [Environment]::GetEnvironmentVariable(
            "KALLAH_LEASE_PUBLIC_KEY_HEX_$($releaseEnvironment.ToUpperInvariant())"
        )
        if ([string]::IsNullOrWhiteSpace($LeasePublicKeyHex)) {
            # Public verification keys already pinned in sync_policy.dart.
            # DEV/TST builds remain reproducible without copying PRD secrets.
            $LeasePublicKeyHex = switch ($releaseEnvironment) {
                'dev' { 'ad7cc72aff5c543977612915f7d99b75944cf8a398439ec684dadd925fef8b59' }
                'tst' { '9938a91ce74835ea55c21b2fe8a21230e3aee5d41d9efeb9fc4a765a50b90aaa' }
            }
        }
    }
    if ($LeasePublicKeyHex -notmatch '^[0-9a-fA-F]{64}    if ($PublishToR2) {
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
    Set-Location -LiteralPath $repoRoot

    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot 'pubspec.yaml'))) {
        throw "pubspec.yaml missing: not a Flutter project: $repoRoot"
    }

    $gitCommand = Get-Command git -ErrorAction SilentlyContinue
    if ($null -ne $gitCommand) {
        $branchName = (& $gitCommand.Source branch --show-current).Trim()
        if ($LASTEXITCODE -ne 0) { throw 'Could not determine Git branch.' }
        if ($branchName -ne 'v1.0.1') {
            throw "Only the approved v1.0.1 branch can be packaged (current: $branchName)."
        }
        $localChanges = @(& $gitCommand.Source status --porcelain)
        if ($localChanges.Count -gt 0) {
            Write-Warning 'Local uncommitted changes will be included in the build.'
        }
    }

    # Resolve target from -Target / -PublishToR2, or ask via menu on interactive run.
    $buildTarget = if (-not [string]::IsNullOrWhiteSpace($Target)) {
        $Target
    } elseif ($PublishToR2) {
        'Phone'
    } else {
        $null
    }
    $cancelBuild = $false
    while (-not $buildTarget -and -not $cancelBuild) {
        Write-Host ''
        Write-Host '=============================================' -ForegroundColor Cyan
        Write-Host '       KALLAH POS - ANDROID BUILD MANAGER' -ForegroundColor Cyan
        Write-Host '=============================================' -ForegroundColor Cyan
        Write-Host '  1. Physical Android Mobile  (ARM64 APK)'
        Write-Host '  2. Android Studio Emulator  (x86_64 APK)'
        Write-Host '  3. Combined Android         (ARM64 + x86_64 APK)'
        Write-Host '  4. Google Play Store        (Signed AAB)'
        Write-Host '  0. Cancel'
        Write-Host ''
        $choice = Read-Host 'Enter your choice (0-4)'
        $normalizedChoice = if ($null -eq $choice) { '' } else { $choice.Trim() }

        switch ($normalizedChoice) {
            '1' { $buildTarget = 'Phone' }
            '2' { $buildTarget = 'Emulator' }
            '3' { $buildTarget = 'Combined' }
            '4' { $buildTarget = 'PlayStore' }
            '0' { $cancelBuild = $true }
            default { Write-Warning 'Invalid selection. Enter 1, 2, 3, 4, or 0.' }
        }
    }

    if ($cancelBuild) {
        Write-Host 'Build cancelled. No files were generated.' -ForegroundColor Yellow
        return
    }
    if ($InstallOnPhone -and $buildTarget -ne 'Phone') {
        throw '-InstallOnPhone is supported only with menu option 1 (Physical Android Mobile).'
    }
    if ($PublishToR2) {
        if ($buildTarget -ne 'Phone') {
            throw '-PublishToR2 is supported only with Phone (ARM64 APK) builds.'
        }
        if ($releaseEnvironment -eq 'prd' -and -not (Test-Path -LiteralPath $R2AndroidDir -PathType Container)) {
            throw "R2 mount folder not found: $R2AndroidDir. Mount the R: drive first and retry."
        }
    }

    $flutterBuildCommand = 'apk'
    $targetPlatform = $null
    $targetDescription = ''
    switch ($buildTarget) {
        'Phone' {
            $targetPlatform = 'android-arm64'
            $targetDescription = 'Physical Android Mobile (ARM64 APK)'
        }
        'Emulator' {
            $targetPlatform = 'android-x64'
            $targetDescription = 'Android Studio Emulator (x86_64 APK)'
        }
        'Combined' {
            $targetPlatform = 'android-arm64,android-x64'
            $targetDescription = 'Combined Android (ARM64 + x86_64 APK)'
        }
        'PlayStore' {
            $flutterBuildCommand = 'appbundle'
            $targetDescription = 'Google Play Store (Android App Bundle)'
        }
    }
    Write-Host ''
    Write-Host "Selected build: $targetDescription" -ForegroundColor Green

    $pubspec = Get-Content -LiteralPath $pubspecPath -Raw
    $originalPubspecContent = $pubspec
    $versionMatch = [regex]::Match(
        $pubspec,
        '(?m)^(\s*version:\s*)(\d+)\.(\d+)\.(\d+)\+([1-9]\d*)(\s*)$'
    )
    if (-not $versionMatch.Success) {
        throw 'pubspec.yaml must contain a version like 1.0.0+2.'
    }
    $pubMajor = [int]$versionMatch.Groups[2].Value
    $pubMinor = [int]$versionMatch.Groups[3].Value
    $pubPatch = [int]$versionMatch.Groups[4].Value
    $buildNumber = [int]$versionMatch.Groups[5].Value
    $versionName = "$pubMajor.$pubMinor.$pubPatch"

    # Auto-bump version by +0.1 (e.g. 1.0 -> 1.1 -> ... -> 1.9 -> 2.0) and +1 build when publishing to R2.
    if ($PublishToR2 -and -not $NoAutoBump) {
        $pubVerKey = ($pubMajor * 10) + $pubMinor
        $r2VerKey = -1
        $r2Build = 0
        $r2Display = $null
        $r2ManifestFile = Join-Path $R2AndroidDir 'latest.json'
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

    $gradleFile = Join-Path $repoRoot 'android\app\build.gradle.kts'
    $gradleText = Get-Content -LiteralPath $gradleFile -Raw
    if ($gradleText -notmatch 'applicationId\s*=\s*"com\.dnatechy\.kallahpos"') {
        throw 'Application ID differs from the approved existing app. Stop and verify update compatibility.'
    }

    # Locate Android SDK and ADB using existing local configuration.
    $sdkCandidates = @()
    $localProperties = Join-Path $repoRoot 'android\local.properties'
    if (Test-Path -LiteralPath $localProperties) {
        foreach ($line in (Get-Content -LiteralPath $localProperties)) {
            if ($line -match '^\s*sdk\.dir\s*=\s*(.+)$') {
                $sdkCandidates += $Matches[1].Trim().Replace('\\', '\').Replace('\:', ':')
            }
        }
    }
    $sdkCandidates += @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME)
    if ($env:LOCALAPPDATA) {
        $sdkCandidates += (Join-Path $env:LOCALAPPDATA 'Android\Sdk')
    }
    if ($env:USERPROFILE) {
        $sdkCandidates += (Join-Path $env:USERPROFILE 'AppData\Local\Android\Sdk')
    }

    $sdkRoot = $null
    $adbPath = $null
    foreach ($candidate in $sdkCandidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
        $candidate = $candidate.Trim('"')
        if (-not (Test-Path -LiteralPath $candidate -PathType Container)) { continue }
        $sdkRoot = $candidate
        $adbCandidate = Join-Path $candidate 'platform-tools\adb.exe'
        if (Test-Path -LiteralPath $adbCandidate -PathType Leaf) {
            $adbPath = (Resolve-Path -LiteralPath $adbCandidate).Path
            break
        }
    }

    if (-not $adbPath) {
        $adbCommand = Get-Command adb.exe -ErrorAction SilentlyContinue
        if ($null -ne $adbCommand) { $adbPath = $adbCommand.Source }
    }
    if ($sdkRoot) {
        $env:ANDROID_SDK_ROOT = $sdkRoot
        $env:ANDROID_HOME = $sdkRoot
    }
    if ($adbPath) {
        $env:PATH = "$(Split-Path -Parent $adbPath);$env:PATH"
        Write-Host "Android Studio ADB: $adbPath" -ForegroundColor Cyan
    } else {
        Write-Warning 'ADB not found. Set ANDROID_SDK_ROOT or check Android Studio SDK Manager.'
        if ($InstallOnPhone) { throw 'Cannot install to phone without ADB.' }
    }

    $flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
    $flutterExe = $null
    if ($null -ne $flutterCommand) {
        $flutterExe = $flutterCommand.Source
    } else {
        $flutterCandidates = @(
            'C:\src\flutter\bin\flutter.bat',
            'C:\flutter\bin\flutter.bat',
            'D:\flutter\bin\flutter.bat'
        )
        if ($env:FLUTTER_ROOT) {
            $flutterCandidates = @((Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat')) + $flutterCandidates
        }
        foreach ($candidate in $flutterCandidates) {
            if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                $flutterExe = $candidate
                break
            }
        }
    }
    if (-not $flutterExe) {
        throw 'Flutter not found. Add Flutter bin to PATH (check: flutter doctor).'
    }

    # All four production signing values are mandatory for Google Play AAB.
    $signingValues = @(
        $env:KALLAH_RELEASE_KEYSTORE_PATH,
        $env:KALLAH_RELEASE_STORE_PASSWORD,
        $env:KALLAH_RELEASE_KEY_ALIAS,
        $env:KALLAH_RELEASE_KEY_PASSWORD
    )
    $setCount = @($signingValues | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_)
    }).Count
    if ($setCount -gt 0 -and $setCount -lt 4) {
        throw 'Incomplete KALLAH_RELEASE_* signing configuration. Provide all four variables or none.'
    }
    if ($buildTarget -eq 'PlayStore' -and $setCount -ne 4) {
        throw 'Google Play Store AAB requires all four KALLAH_RELEASE_* variables and the production release keystore.'
    }
    if ($setCount -eq 0) {
        Write-Warning 'This local/test build will use the existing DEBUG signing fallback. It is not suitable for public production release.'
        Write-Warning 'An already-installed app upgrades only with the SAME signing certificate.'
    } else {
        if (-not (Test-Path -LiteralPath $env:KALLAH_RELEASE_KEYSTORE_PATH -PathType Leaf)) {
            throw 'KALLAH_RELEASE_KEYSTORE_PATH does not point to an existing keystore.'
        }
        Write-Host 'External release keystore is configured.' -ForegroundColor Yellow
    }

    # The public key is safe to embed. The API private key must never enter this app.
    if ([string]::IsNullOrWhiteSpace($LeasePublicKeyHex)) {
        throw 'KALLAH_LEASE_PUBLIC_KEY_HEX is required. Set the environment variable before running this script.'
    }
    $LeasePublicKeyHex = $LeasePublicKeyHex.Trim()
    if ($LeasePublicKeyHex -notmatch '^[0-9a-fA-F]{64}$') {
        throw 'KALLAH_LEASE_PUBLIC_KEY_HEX must contain exactly 64 hexadecimal characters.'
    }

    Write-Host "Building KALLAH POS $displayVersion (Flutter $versionName, build $buildNumber)" -ForegroundColor Cyan
    $pubTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe pub get
    $pubTimer.Stop()
    Write-Host "Dependency resolution duration: $($pubTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)." }

    $flutterBuildArgs = @(
        'build',
        $flutterBuildCommand,
        '--release',
        '--no-pub'
    ) + $leaseDefines
    if (-not [string]::IsNullOrWhiteSpace($targetPlatform)) {
        $flutterBuildArgs += @('--target-platform', $targetPlatform)
    }

    $buildTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe @flutterBuildArgs
    $buildTimer.Stop()
    Write-Host "Release compilation duration: $($buildTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build $flutterBuildCommand failed ($LASTEXITCODE)."
    }

    # Resolve Flutter's standard output path for the selected artifact type.
    if ($flutterBuildCommand -eq 'appbundle') {
        $sourceArtifact = Join-Path $repoRoot 'build\app\outputs\bundle\release\app-release.aab'
        $artifactExtension = 'aab'
    } else {
        $sourceArtifact = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-release.apk'
        $artifactExtension = 'apk'
    }
    if (-not (Test-Path -LiteralPath $sourceArtifact -PathType Leaf)) {
        throw "Build artifact not found: $sourceArtifact"
    }
    if ((Get-Item -LiteralPath $sourceArtifact).Length -le 0) {
        throw 'Build artifact is empty.'
    }

    # Preserve the R2 updater contract only for physical-phone release builds.
    switch ($buildTarget) {
        'Phone' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber.apk"
            $r2ObjectKey = "app-updates/kallah-pos/android/releases/$fileName"
            $outputRoot = Join-Path $repoRoot 'build\R2_Upload\app-updates\kallah-pos\android'
            $outputDir = Join-Path $outputRoot 'releases'
        }
        'Emulator' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber-x86_64.apk"
            $outputDir = Join-Path $repoRoot 'build\Device_Builds\Emulator'
        }
        'Combined' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber-arm64-x86_64.apk"
            $outputDir = Join-Path $repoRoot 'build\Device_Builds\Combined'
        }
        'PlayStore' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber.aab"
            $outputDir = Join-Path $repoRoot 'build\PlayStore'
        }
    }

    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $readyArtifact = Join-Path $outputDir $fileName
    Copy-Item -LiteralPath $sourceArtifact -Destination $readyArtifact -Force

    # Verify the copied artifact before presenting it for use or upload.
    $originalHash = (Get-FileHash -LiteralPath $sourceArtifact -Algorithm SHA256).Hash.ToLowerInvariant()
    $readyHash = (Get-FileHash -LiteralPath $readyArtifact -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($originalHash -ne $readyHash) {
        throw 'Artifact SHA-256 mismatch after copy.'
    }

    if ($artifactExtension -eq 'apk' -and $sdkRoot) {
        $buildToolsPath = Join-Path $sdkRoot 'build-tools'
        if (Test-Path -LiteralPath $buildToolsPath) {
            $signer = Get-ChildItem -LiteralPath $buildToolsPath -Directory |
                Sort-Object Name -Descending |
                ForEach-Object { Join-Path $_.FullName 'apksigner.bat' } |
                Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
                Select-Object -First 1
            if ($signer) {
                $hasJava = (-not [string]::IsNullOrWhiteSpace($env:JAVA_HOME) -and
                    (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe') -PathType Leaf)) -or
                    ($null -ne (Get-Command java.exe -ErrorAction SilentlyContinue))
                if (-not $hasJava) {
                    $jdkCandidates = @(
                        'C:\Program Files\Android\Android Studio\jbr',
                        'C:\Program Files\Android\Android Studio\jre'
                    )
                    if ($env:LOCALAPPDATA) {
                        $jdkCandidates += (Join-Path $env:LOCALAPPDATA 'Programs\Android Studio\jbr')
                    }
                    foreach ($jdk in $jdkCandidates) {
                        if (Test-Path -LiteralPath (Join-Path $jdk 'bin\java.exe') -PathType Leaf) {
                            $env:JAVA_HOME = $jdk
                            Write-Host "Using Android Studio JDK for apksigner: $jdk" -ForegroundColor Cyan
                            break
                        }
                    }
                }
                Write-Host 'APK certificate / signature verification:' -ForegroundColor Cyan
                & $signer verify --print-certs $readyArtifact
                if ($LASTEXITCODE -ne 0) { throw 'APK signing verification failed.' }
            } else {
                Write-Warning 'apksigner not found; signing fingerprint was not checked.'
            }
        }
    }

    if ($buildTarget -eq 'Phone') {
        # These keys match the existing Cloudflare R2 app-update API manifest contract.
        $manifest = [ordered]@{
            environment   = $releaseEnvironment
            version       = $displayVersion
            version_code  = $buildNumber
            apk_key       = $r2ObjectKey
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
            Write-Host "Publishing Android release directly to R2 mount ($R2AndroidDir)..." -ForegroundColor Cyan
            $r2ReleasesDir = Join-Path $R2AndroidDir 'releases'
            if (-not (Test-Path -LiteralPath $r2ReleasesDir -PathType Container)) {
                New-Item -ItemType Directory -Path $r2ReleasesDir -Force | Out-Null
            }
            $apkFileName = [System.IO.Path]::GetFileName($readyArtifact)
            $r2ApkDest = Join-Path $r2ReleasesDir $apkFileName
            $r2ManifestDest = Join-Path $R2AndroidDir 'latest.json'

            Write-Host "  1/2 Uploading APK -> $r2ApkDest" -ForegroundColor Yellow
            Copy-Item -LiteralPath $readyArtifact -Destination $r2ApkDest -Force
            $uploadedHash = (Get-FileHash -LiteralPath $r2ApkDest -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($uploadedHash -ne $readyHash) {
                throw "SHA-256 mismatch on R2 APK ($uploadedHash != $readyHash). Aborting latest.json update."
            }

            Write-Host "  2/2 Uploading manifest -> $r2ManifestDest" -ForegroundColor Yellow
            Copy-Item -LiteralPath $manifestPath -Destination $r2ManifestDest -Force
            $publishSucceeded = $true

            Write-Host ''
            Write-Host 'PUBLISHED TO R2 BUCKET (ANDROID)' -ForegroundColor Green
            Write-Host "APK uploaded:      $r2ApkDest"
            Write-Host "Manifest uploaded: $r2ManifestDest"
            Write-Host "Version:           $displayVersion  |  build: $buildNumber"
            Write-Host "SHA-256 verified:  $uploadedHash"
            Write-Host 'Next -PublishToR2 run will automatically bump +0.1 (e.g. 1.1 -> 1.2).' -ForegroundColor Cyan
        } else {
            Write-Host ''
            Write-Host 'BUILD COMPLETE - MANUAL R2 UPLOAD FILES' -ForegroundColor Green
            Write-Host "Bucket:        $r2Bucket"
            Write-Host "APK local:     $readyArtifact"
            Write-Host "APK R2 key:    $r2ObjectKey"
            Write-Host "Manifest:      $manifestPath"
            Write-Host 'Manifest R2:   app-updates/kallah-pos/android/latest.json'
            Write-Host "Version:       $displayVersion  |  build: $buildNumber"
            Write-Host "SHA-256:       $readyHash"
            Write-Host 'Upload the versioned APK FIRST, then latest.json to R2. Use android-publish.bat for direct R2 publish.' -ForegroundColor Yellow
            Write-Host 'Increase the +build number in pubspec.yaml before creating a future update.' -ForegroundColor Yellow
        }

        if ($adbPath) {
            Write-Host ''
            Write-Host "ADB executable: $adbPath" -ForegroundColor Cyan
            & $adbPath devices
            Write-Host ('Manual install command: "{0}" install -r "{1}"' -f $adbPath, $readyArtifact)
            if ($InstallOnPhone) {
                Write-Host 'Installing over existing app without uninstall (-r)...' -ForegroundColor Yellow
                & $adbPath install -r $readyArtifact
                if ($LASTEXITCODE -ne 0) {
                    throw 'ADB install failed. Do not uninstall the existing app; verify signing certificate, package ID and version code.'
                }
            }
        }
    } else {
        Write-Host ''
        Write-Host 'BUILD COMPLETE - LOCAL ARTIFACT' -ForegroundColor Green
        Write-Host "Build target:  $targetDescription"
        Write-Host "File:          $readyArtifact"
        Write-Host "Format:        $artifactExtension"
        Write-Host "Version:       $displayVersion  |  build: $buildNumber"
        Write-Host "SHA-256:       $readyHash"
        if ($buildTarget -eq 'PlayStore') {
            Write-Host 'Ready for Google Play Console internal testing / publishing review.' -ForegroundColor Yellow
        } else {
            Write-Host 'This local test build does NOT create or modify the R2 latest.json manifest.' -ForegroundColor Yellow
        }
    }
} finally {
    if ($pubspecBumped -and -not $publishSucceeded -and $null -ne $originalPubspecContent) {
        $utf8NoBomRollback = [System.Text.UTF8Encoding]::new($false)
        [System.IO.File]::WriteAllText($pubspecPath, $originalPubspecContent, $utf8NoBomRollback)
        Write-Warning 'Build/publish did not complete; rolled back pubspec.yaml to its previous version.'
    }
    Set-Location -LiteralPath $previousLocation
}
) {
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
    Set-Location -LiteralPath $repoRoot

    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot 'pubspec.yaml'))) {
        throw "pubspec.yaml missing: not a Flutter project: $repoRoot"
    }

    $gitCommand = Get-Command git -ErrorAction SilentlyContinue
    if ($null -ne $gitCommand) {
        $branchName = (& $gitCommand.Source branch --show-current).Trim()
        if ($LASTEXITCODE -ne 0) { throw 'Could not determine Git branch.' }
        if ($branchName -ne 'v1.0.1') {
            throw "Only the approved v1.0.1 branch can be packaged (current: $branchName)."
        }
        $localChanges = @(& $gitCommand.Source status --porcelain)
        if ($localChanges.Count -gt 0) {
            Write-Warning 'Local uncommitted changes will be included in the build.'
        }
    }

    # Resolve target from -Target / -PublishToR2, or ask via menu on interactive run.
    $buildTarget = if (-not [string]::IsNullOrWhiteSpace($Target)) {
        $Target
    } elseif ($PublishToR2) {
        'Phone'
    } else {
        $null
    }
    $cancelBuild = $false
    while (-not $buildTarget -and -not $cancelBuild) {
        Write-Host ''
        Write-Host '=============================================' -ForegroundColor Cyan
        Write-Host '       KALLAH POS - ANDROID BUILD MANAGER' -ForegroundColor Cyan
        Write-Host '=============================================' -ForegroundColor Cyan
        Write-Host '  1. Physical Android Mobile  (ARM64 APK)'
        Write-Host '  2. Android Studio Emulator  (x86_64 APK)'
        Write-Host '  3. Combined Android         (ARM64 + x86_64 APK)'
        Write-Host '  4. Google Play Store        (Signed AAB)'
        Write-Host '  0. Cancel'
        Write-Host ''
        $choice = Read-Host 'Enter your choice (0-4)'
        $normalizedChoice = if ($null -eq $choice) { '' } else { $choice.Trim() }

        switch ($normalizedChoice) {
            '1' { $buildTarget = 'Phone' }
            '2' { $buildTarget = 'Emulator' }
            '3' { $buildTarget = 'Combined' }
            '4' { $buildTarget = 'PlayStore' }
            '0' { $cancelBuild = $true }
            default { Write-Warning 'Invalid selection. Enter 1, 2, 3, 4, or 0.' }
        }
    }

    if ($cancelBuild) {
        Write-Host 'Build cancelled. No files were generated.' -ForegroundColor Yellow
        return
    }
    if ($InstallOnPhone -and $buildTarget -ne 'Phone') {
        throw '-InstallOnPhone is supported only with menu option 1 (Physical Android Mobile).'
    }
    if ($PublishToR2) {
        if ($buildTarget -ne 'Phone') {
            throw '-PublishToR2 is supported only with Phone (ARM64 APK) builds.'
        }
        if ($releaseEnvironment -eq 'prd' -and -not (Test-Path -LiteralPath $R2AndroidDir -PathType Container)) {
            throw "R2 mount folder not found: $R2AndroidDir. Mount the R: drive first and retry."
        }
    }

    $flutterBuildCommand = 'apk'
    $targetPlatform = $null
    $targetDescription = ''
    switch ($buildTarget) {
        'Phone' {
            $targetPlatform = 'android-arm64'
            $targetDescription = 'Physical Android Mobile (ARM64 APK)'
        }
        'Emulator' {
            $targetPlatform = 'android-x64'
            $targetDescription = 'Android Studio Emulator (x86_64 APK)'
        }
        'Combined' {
            $targetPlatform = 'android-arm64,android-x64'
            $targetDescription = 'Combined Android (ARM64 + x86_64 APK)'
        }
        'PlayStore' {
            $flutterBuildCommand = 'appbundle'
            $targetDescription = 'Google Play Store (Android App Bundle)'
        }
    }
    Write-Host ''
    Write-Host "Selected build: $targetDescription" -ForegroundColor Green

    $pubspec = Get-Content -LiteralPath $pubspecPath -Raw
    $originalPubspecContent = $pubspec
    $versionMatch = [regex]::Match(
        $pubspec,
        '(?m)^(\s*version:\s*)(\d+)\.(\d+)\.(\d+)\+([1-9]\d*)(\s*)$'
    )
    if (-not $versionMatch.Success) {
        throw 'pubspec.yaml must contain a version like 1.0.0+2.'
    }
    $pubMajor = [int]$versionMatch.Groups[2].Value
    $pubMinor = [int]$versionMatch.Groups[3].Value
    $pubPatch = [int]$versionMatch.Groups[4].Value
    $buildNumber = [int]$versionMatch.Groups[5].Value
    $versionName = "$pubMajor.$pubMinor.$pubPatch"

    # Auto-bump version by +0.1 (e.g. 1.0 -> 1.1 -> ... -> 1.9 -> 2.0) and +1 build when publishing to R2.
    if ($PublishToR2 -and -not $NoAutoBump) {
        $pubVerKey = ($pubMajor * 10) + $pubMinor
        $r2VerKey = -1
        $r2Build = 0
        $r2Display = $null
        $r2ManifestFile = Join-Path $R2AndroidDir 'latest.json'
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

    $gradleFile = Join-Path $repoRoot 'android\app\build.gradle.kts'
    $gradleText = Get-Content -LiteralPath $gradleFile -Raw
    if ($gradleText -notmatch 'applicationId\s*=\s*"com\.dnatechy\.kallahpos"') {
        throw 'Application ID differs from the approved existing app. Stop and verify update compatibility.'
    }

    # Locate Android SDK and ADB using existing local configuration.
    $sdkCandidates = @()
    $localProperties = Join-Path $repoRoot 'android\local.properties'
    if (Test-Path -LiteralPath $localProperties) {
        foreach ($line in (Get-Content -LiteralPath $localProperties)) {
            if ($line -match '^\s*sdk\.dir\s*=\s*(.+)$') {
                $sdkCandidates += $Matches[1].Trim().Replace('\\', '\').Replace('\:', ':')
            }
        }
    }
    $sdkCandidates += @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME)
    if ($env:LOCALAPPDATA) {
        $sdkCandidates += (Join-Path $env:LOCALAPPDATA 'Android\Sdk')
    }
    if ($env:USERPROFILE) {
        $sdkCandidates += (Join-Path $env:USERPROFILE 'AppData\Local\Android\Sdk')
    }

    $sdkRoot = $null
    $adbPath = $null
    foreach ($candidate in $sdkCandidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
        $candidate = $candidate.Trim('"')
        if (-not (Test-Path -LiteralPath $candidate -PathType Container)) { continue }
        $sdkRoot = $candidate
        $adbCandidate = Join-Path $candidate 'platform-tools\adb.exe'
        if (Test-Path -LiteralPath $adbCandidate -PathType Leaf) {
            $adbPath = (Resolve-Path -LiteralPath $adbCandidate).Path
            break
        }
    }

    if (-not $adbPath) {
        $adbCommand = Get-Command adb.exe -ErrorAction SilentlyContinue
        if ($null -ne $adbCommand) { $adbPath = $adbCommand.Source }
    }
    if ($sdkRoot) {
        $env:ANDROID_SDK_ROOT = $sdkRoot
        $env:ANDROID_HOME = $sdkRoot
    }
    if ($adbPath) {
        $env:PATH = "$(Split-Path -Parent $adbPath);$env:PATH"
        Write-Host "Android Studio ADB: $adbPath" -ForegroundColor Cyan
    } else {
        Write-Warning 'ADB not found. Set ANDROID_SDK_ROOT or check Android Studio SDK Manager.'
        if ($InstallOnPhone) { throw 'Cannot install to phone without ADB.' }
    }

    $flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
    $flutterExe = $null
    if ($null -ne $flutterCommand) {
        $flutterExe = $flutterCommand.Source
    } else {
        $flutterCandidates = @(
            'C:\src\flutter\bin\flutter.bat',
            'C:\flutter\bin\flutter.bat',
            'D:\flutter\bin\flutter.bat'
        )
        if ($env:FLUTTER_ROOT) {
            $flutterCandidates = @((Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat')) + $flutterCandidates
        }
        foreach ($candidate in $flutterCandidates) {
            if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                $flutterExe = $candidate
                break
            }
        }
    }
    if (-not $flutterExe) {
        throw 'Flutter not found. Add Flutter bin to PATH (check: flutter doctor).'
    }

    # All four production signing values are mandatory for Google Play AAB.
    $signingValues = @(
        $env:KALLAH_RELEASE_KEYSTORE_PATH,
        $env:KALLAH_RELEASE_STORE_PASSWORD,
        $env:KALLAH_RELEASE_KEY_ALIAS,
        $env:KALLAH_RELEASE_KEY_PASSWORD
    )
    $setCount = @($signingValues | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_)
    }).Count
    if ($setCount -gt 0 -and $setCount -lt 4) {
        throw 'Incomplete KALLAH_RELEASE_* signing configuration. Provide all four variables or none.'
    }
    if ($buildTarget -eq 'PlayStore' -and $setCount -ne 4) {
        throw 'Google Play Store AAB requires all four KALLAH_RELEASE_* variables and the production release keystore.'
    }
    if ($setCount -eq 0) {
        Write-Warning 'This local/test build will use the existing DEBUG signing fallback. It is not suitable for public production release.'
        Write-Warning 'An already-installed app upgrades only with the SAME signing certificate.'
    } else {
        if (-not (Test-Path -LiteralPath $env:KALLAH_RELEASE_KEYSTORE_PATH -PathType Leaf)) {
            throw 'KALLAH_RELEASE_KEYSTORE_PATH does not point to an existing keystore.'
        }
        Write-Host 'External release keystore is configured.' -ForegroundColor Yellow
    }

    # The public key is safe to embed. The API private key must never enter this app.
    if ([string]::IsNullOrWhiteSpace($LeasePublicKeyHex)) {
        throw 'KALLAH_LEASE_PUBLIC_KEY_HEX is required. Set the environment variable before running this script.'
    }
    $LeasePublicKeyHex = $LeasePublicKeyHex.Trim()
    if ($LeasePublicKeyHex -notmatch '^[0-9a-fA-F]{64}$') {
        throw 'KALLAH_LEASE_PUBLIC_KEY_HEX must contain exactly 64 hexadecimal characters.'
    }

    Write-Host "Building KALLAH POS $displayVersion (Flutter $versionName, build $buildNumber)" -ForegroundColor Cyan
    $pubTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe pub get
    $pubTimer.Stop()
    Write-Host "Dependency resolution duration: $($pubTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)." }

    $flutterBuildArgs = @(
        'build',
        $flutterBuildCommand,
        '--release',
        '--no-pub'
    ) + $leaseDefines
    if (-not [string]::IsNullOrWhiteSpace($targetPlatform)) {
        $flutterBuildArgs += @('--target-platform', $targetPlatform)
    }

    $buildTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe @flutterBuildArgs
    $buildTimer.Stop()
    Write-Host "Release compilation duration: $($buildTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build $flutterBuildCommand failed ($LASTEXITCODE)."
    }

    # Resolve Flutter's standard output path for the selected artifact type.
    if ($flutterBuildCommand -eq 'appbundle') {
        $sourceArtifact = Join-Path $repoRoot 'build\app\outputs\bundle\release\app-release.aab'
        $artifactExtension = 'aab'
    } else {
        $sourceArtifact = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-release.apk'
        $artifactExtension = 'apk'
    }
    if (-not (Test-Path -LiteralPath $sourceArtifact -PathType Leaf)) {
        throw "Build artifact not found: $sourceArtifact"
    }
    if ((Get-Item -LiteralPath $sourceArtifact).Length -le 0) {
        throw 'Build artifact is empty.'
    }

    # Preserve the R2 updater contract only for physical-phone release builds.
    switch ($buildTarget) {
        'Phone' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber.apk"
            $r2ObjectKey = "app-updates/kallah-pos/android/releases/$fileName"
            $outputRoot = Join-Path $repoRoot 'build\R2_Upload\app-updates\kallah-pos\android'
            $outputDir = Join-Path $outputRoot 'releases'
        }
        'Emulator' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber-x86_64.apk"
            $outputDir = Join-Path $repoRoot 'build\Device_Builds\Emulator'
        }
        'Combined' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber-arm64-x86_64.apk"
            $outputDir = Join-Path $repoRoot 'build\Device_Builds\Combined'
        }
        'PlayStore' {
            $fileName = "kallah-pos-v$versionName-b$buildNumber.aab"
            $outputDir = Join-Path $repoRoot 'build\PlayStore'
        }
    }

    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $readyArtifact = Join-Path $outputDir $fileName
    Copy-Item -LiteralPath $sourceArtifact -Destination $readyArtifact -Force

    # Verify the copied artifact before presenting it for use or upload.
    $originalHash = (Get-FileHash -LiteralPath $sourceArtifact -Algorithm SHA256).Hash.ToLowerInvariant()
    $readyHash = (Get-FileHash -LiteralPath $readyArtifact -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($originalHash -ne $readyHash) {
        throw 'Artifact SHA-256 mismatch after copy.'
    }

    if ($artifactExtension -eq 'apk' -and $sdkRoot) {
        $buildToolsPath = Join-Path $sdkRoot 'build-tools'
        if (Test-Path -LiteralPath $buildToolsPath) {
            $signer = Get-ChildItem -LiteralPath $buildToolsPath -Directory |
                Sort-Object Name -Descending |
                ForEach-Object { Join-Path $_.FullName 'apksigner.bat' } |
                Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
                Select-Object -First 1
            if ($signer) {
                $hasJava = (-not [string]::IsNullOrWhiteSpace($env:JAVA_HOME) -and
                    (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe') -PathType Leaf)) -or
                    ($null -ne (Get-Command java.exe -ErrorAction SilentlyContinue))
                if (-not $hasJava) {
                    $jdkCandidates = @(
                        'C:\Program Files\Android\Android Studio\jbr',
                        'C:\Program Files\Android\Android Studio\jre'
                    )
                    if ($env:LOCALAPPDATA) {
                        $jdkCandidates += (Join-Path $env:LOCALAPPDATA 'Programs\Android Studio\jbr')
                    }
                    foreach ($jdk in $jdkCandidates) {
                        if (Test-Path -LiteralPath (Join-Path $jdk 'bin\java.exe') -PathType Leaf) {
                            $env:JAVA_HOME = $jdk
                            Write-Host "Using Android Studio JDK for apksigner: $jdk" -ForegroundColor Cyan
                            break
                        }
                    }
                }
                Write-Host 'APK certificate / signature verification:' -ForegroundColor Cyan
                & $signer verify --print-certs $readyArtifact
                if ($LASTEXITCODE -ne 0) { throw 'APK signing verification failed.' }
            } else {
                Write-Warning 'apksigner not found; signing fingerprint was not checked.'
            }
        }
    }

    if ($buildTarget -eq 'Phone') {
        # These keys match the existing Cloudflare R2 app-update API manifest contract.
        $manifest = [ordered]@{
            environment   = $releaseEnvironment
            version       = $displayVersion
            version_code  = $buildNumber
            apk_key       = $r2ObjectKey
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
            Write-Host "Publishing Android release directly to R2 mount ($R2AndroidDir)..." -ForegroundColor Cyan
            $r2ReleasesDir = Join-Path $R2AndroidDir 'releases'
            if (-not (Test-Path -LiteralPath $r2ReleasesDir -PathType Container)) {
                New-Item -ItemType Directory -Path $r2ReleasesDir -Force | Out-Null
            }
            $apkFileName = [System.IO.Path]::GetFileName($readyArtifact)
            $r2ApkDest = Join-Path $r2ReleasesDir $apkFileName
            $r2ManifestDest = Join-Path $R2AndroidDir 'latest.json'

            Write-Host "  1/2 Uploading APK -> $r2ApkDest" -ForegroundColor Yellow
            Copy-Item -LiteralPath $readyArtifact -Destination $r2ApkDest -Force
            $uploadedHash = (Get-FileHash -LiteralPath $r2ApkDest -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($uploadedHash -ne $readyHash) {
                throw "SHA-256 mismatch on R2 APK ($uploadedHash != $readyHash). Aborting latest.json update."
            }

            Write-Host "  2/2 Uploading manifest -> $r2ManifestDest" -ForegroundColor Yellow
            Copy-Item -LiteralPath $manifestPath -Destination $r2ManifestDest -Force
            $publishSucceeded = $true

            Write-Host ''
            Write-Host 'PUBLISHED TO R2 BUCKET (ANDROID)' -ForegroundColor Green
            Write-Host "APK uploaded:      $r2ApkDest"
            Write-Host "Manifest uploaded: $r2ManifestDest"
            Write-Host "Version:           $displayVersion  |  build: $buildNumber"
            Write-Host "SHA-256 verified:  $uploadedHash"
            Write-Host 'Next -PublishToR2 run will automatically bump +0.1 (e.g. 1.1 -> 1.2).' -ForegroundColor Cyan
        } else {
            Write-Host ''
            Write-Host 'BUILD COMPLETE - MANUAL R2 UPLOAD FILES' -ForegroundColor Green
            Write-Host "Bucket:        $r2Bucket"
            Write-Host "APK local:     $readyArtifact"
            Write-Host "APK R2 key:    $r2ObjectKey"
            Write-Host "Manifest:      $manifestPath"
            Write-Host 'Manifest R2:   app-updates/kallah-pos/android/latest.json'
            Write-Host "Version:       $displayVersion  |  build: $buildNumber"
            Write-Host "SHA-256:       $readyHash"
            Write-Host 'Upload the versioned APK FIRST, then latest.json to R2. Use android-publish.bat for direct R2 publish.' -ForegroundColor Yellow
            Write-Host 'Increase the +build number in pubspec.yaml before creating a future update.' -ForegroundColor Yellow
        }

        if ($adbPath) {
            Write-Host ''
            Write-Host "ADB executable: $adbPath" -ForegroundColor Cyan
            & $adbPath devices
            Write-Host ('Manual install command: "{0}" install -r "{1}"' -f $adbPath, $readyArtifact)
            if ($InstallOnPhone) {
                Write-Host 'Installing over existing app without uninstall (-r)...' -ForegroundColor Yellow
                & $adbPath install -r $readyArtifact
                if ($LASTEXITCODE -ne 0) {
                    throw 'ADB install failed. Do not uninstall the existing app; verify signing certificate, package ID and version code.'
                }
            }
        }
    } else {
        Write-Host ''
        Write-Host 'BUILD COMPLETE - LOCAL ARTIFACT' -ForegroundColor Green
        Write-Host "Build target:  $targetDescription"
        Write-Host "File:          $readyArtifact"
        Write-Host "Format:        $artifactExtension"
        Write-Host "Version:       $displayVersion  |  build: $buildNumber"
        Write-Host "SHA-256:       $readyHash"
        if ($buildTarget -eq 'PlayStore') {
            Write-Host 'Ready for Google Play Console internal testing / publishing review.' -ForegroundColor Yellow
        } else {
            Write-Host 'This local test build does NOT create or modify the R2 latest.json manifest.' -ForegroundColor Yellow
        }
    }
} finally {
    if ($pubspecBumped -and -not $publishSucceeded -and $null -ne $originalPubspecContent) {
        $utf8NoBomRollback = [System.Text.UTF8Encoding]::new($false)
        [System.IO.File]::WriteAllText($pubspecPath, $originalPubspecContent, $utf8NoBomRollback)
        Write-Warning 'Build/publish did not complete; rolled back pubspec.yaml to its previous version.'
    }
    Set-Location -LiteralPath $previousLocation
}

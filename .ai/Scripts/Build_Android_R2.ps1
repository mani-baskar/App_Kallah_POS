# KALLAH POS - Android release build for manual Cloudflare R2 upload
# Run from the repository root:
# powershell -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1"
# Optional local phone test (only when explicitly requested):
# powershell -NoProfile -ExecutionPolicy Bypass -File ".ai\Scripts\Build_Android_R2.ps1" -InstallOnPhone

[CmdletBinding()]
param(
    [switch]$InstallOnPhone,
    [string]$LeasePublicKeyHex = $env:KALLAH_LEASE_PUBLIC_KEY_HEX
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$previousLocation = (Get-Location).Path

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
            Write-Warning 'Local uncommitted changes will be included in the APK.'
        }
    }

    $pubspec = Get-Content -LiteralPath (Join-Path $repoRoot 'pubspec.yaml') -Raw
    $versionMatch = [regex]::Match(
        $pubspec,
        '(?m)^\s*version:\s*(\d+\.\d+\.\d+)\+([1-9]\d*)\s*$'
    )
    if (-not $versionMatch.Success) {
        throw 'pubspec.yaml must contain a version like 1.0.0+2.'
    }
    $versionName = $versionMatch.Groups[1].Value
    $buildNumber = [int]$versionMatch.Groups[2].Value
    $displayVersion = $versionName -replace '\.0$', ''

    $gradleFile = Join-Path $repoRoot 'android\app\build.gradle.kts'
    $gradleText = Get-Content -LiteralPath $gradleFile -Raw
    if ($gradleText -notmatch 'applicationId\s*=\s*"com\.dnatechy\.kallahpos"') {
        throw 'Application ID differs from the approved existing app. Stop and verify update compatibility.'
    }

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
    if ($setCount -eq 0) {
        Write-Warning 'This APK will use the existing DEBUG signing fallback. For local/test devices only, not a public production release.'
        Write-Warning 'An already-installed app upgrades only with the SAME signing certificate.'
    } else {
        if (-not (Test-Path -LiteralPath $env:KALLAH_RELEASE_KEYSTORE_PATH -PathType Leaf)) {
            throw 'KALLAH_RELEASE_KEYSTORE_PATH does not point to an existing keystore.'
        }
        Write-Host 'External release keystore is configured; compare its certificate to the installed APK before updating.' -ForegroundColor Yellow
    }

    Write-Host "Building KALLAH POS $displayVersion (Flutter $versionName, build $buildNumber)" -ForegroundColor Cyan
    $pubTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe pub get
    $pubTimer.Stop()
    Write-Host "Dependency resolution duration: $($pubTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed ($LASTEXITCODE)." }

    # The Ed25519 public key is public, but must match the private signing key
    # configured only on the API host. Never place the private key in this app.
    if ([string]::IsNullOrWhiteSpace($LeasePublicKeyHex)) {
        throw 'KALLAH_LEASE_PUBLIC_KEY_HEX is required. Set the API-derived public key in the environment or pass -LeasePublicKeyHex.'
    }
    $LeasePublicKeyHex = $LeasePublicKeyHex.Trim()
    if ($LeasePublicKeyHex -notmatch '^[0-9a-fA-F]{64}
    $buildTimer.Stop()
    Write-Host "Release compilation duration: $($buildTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) { throw "flutter build apk --release failed ($LASTEXITCODE)." }

    $sourceApk = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-release.apk'
    if (-not (Test-Path -LiteralPath $sourceApk -PathType Leaf)) {
        throw "Release APK not found: $sourceApk"
    }
    if ((Get-Item -LiteralPath $sourceApk).Length -le 0) {
        throw 'Release APK is empty.'
    }

    $fileName = "kallah-pos-v$versionName-b$buildNumber.apk"
    $r2ObjectKey = "app-updates/kallah-pos/android/releases/$fileName"
    $r2Dir = Join-Path $repoRoot 'build\R2_Upload\app-updates\kallah-pos\android'
    $releaseDir = Join-Path $r2Dir 'releases'
    New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
    $readyApk = Join-Path $releaseDir $fileName
    Copy-Item -LiteralPath $sourceApk -Destination $readyApk -Force

    # Verify the copied file before producing the update manifest.
    $originalHash = (Get-FileHash -LiteralPath $sourceApk -Algorithm SHA256).Hash.ToLowerInvariant()
    $readyHash = (Get-FileHash -LiteralPath $readyApk -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($originalHash -ne $readyHash) {
        throw 'APK SHA-256 mismatch after copy: do not upload.'
    }

    if ($sdkRoot) {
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
                & $signer verify --print-certs $readyApk
                if ($LASTEXITCODE -ne 0) { throw 'APK signing verification failed; do not upload.' }
            } else {
                Write-Warning 'apksigner not found; signing fingerprint was not checked.'
            }
        }
    }

    # These keys match the existing Cloudflare R2 app-update API manifest contract.
    $manifest = [ordered]@{
        version       = $displayVersion
        version_code  = $buildNumber
        apk_key       = $r2ObjectKey
        sha256        = $readyHash
        force_update  = $false
        release_notes = "KALLAH POS $displayVersion (build $buildNumber)"
    }
    $manifestPath = Join-Path $r2Dir 'latest.json'
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText(
        $manifestPath,
        ($manifest | ConvertTo-Json -Depth 3),
        $utf8NoBom
    )

    Write-Host ''
    Write-Host 'BUILD COMPLETE - MANUAL R2 UPLOAD FILES' -ForegroundColor Green
    Write-Host "Bucket:        kallah"
    Write-Host "APK local:     $readyApk"
    Write-Host "APK R2 key:    $r2ObjectKey"
    Write-Host "Manifest:      $manifestPath"
    Write-Host 'Manifest R2:   app-updates/kallah-pos/android/latest.json'
    Write-Host "Version:       $displayVersion  |  build: $buildNumber"
    Write-Host "SHA-256:       $readyHash"
    Write-Host 'Upload the versioned APK FIRST, then latest.json to R2. This script does NOT upload automatically.' -ForegroundColor Yellow
    Write-Host 'For future updates, increase the +build number in pubspec.yaml before rebuilding.' -ForegroundColor Yellow

    if ($adbPath) {
        Write-Host ''
        Write-Host "ADB executable: $adbPath" -ForegroundColor Cyan
        & $adbPath devices
        Write-Host "Manual update command: & \`"$adbPath\`" install -r \`"$readyApk\`""
        if ($InstallOnPhone) {
            Write-Host 'Installing over existing app without uninstall (-r)...' -ForegroundColor Yellow
            & $adbPath install -r $readyApk
            if ($LASTEXITCODE -ne 0) {
                throw 'ADB install failed. Do not uninstall the existing app; verify signing certificate, package ID and version code.'
            }
        }
    }
} finally {
    Set-Location -LiteralPath $previousLocation
}
) {
        throw 'KALLAH_LEASE_PUBLIC_KEY_HEX must contain exactly 64 hexadecimal characters.'
    }

    # Build slim arm64-v8a release APK with the pinned Ed25519 verification key.
    $buildTimer = [System.Diagnostics.Stopwatch]::StartNew()
    & $flutterExe build apk --release --target-platform android-arm64 --no-pub "--dart-define=KALLAH_LEASE_PUBLIC_KEY_HEX=$LeasePublicKeyHex"
    $buildTimer.Stop()
    Write-Host "Release compilation duration: $($buildTimer.Elapsed)" -ForegroundColor Cyan
    if ($LASTEXITCODE -ne 0) { throw "flutter build apk --release failed ($LASTEXITCODE)." }

    $sourceApk = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-release.apk'
    if (-not (Test-Path -LiteralPath $sourceApk -PathType Leaf)) {
        throw "Release APK not found: $sourceApk"
    }
    if ((Get-Item -LiteralPath $sourceApk).Length -le 0) {
        throw 'Release APK is empty.'
    }

    $fileName = "kallah-pos-v$versionName-b$buildNumber.apk"
    $r2ObjectKey = "app-updates/kallah-pos/android/releases/$fileName"
    $r2Dir = Join-Path $repoRoot 'build\R2_Upload\app-updates\kallah-pos\android'
    $releaseDir = Join-Path $r2Dir 'releases'
    New-Item -ItemType Directory -Path $releaseDir -Force | Out-Null
    $readyApk = Join-Path $releaseDir $fileName
    Copy-Item -LiteralPath $sourceApk -Destination $readyApk -Force

    # Verify the copied file before producing the update manifest.
    $originalHash = (Get-FileHash -LiteralPath $sourceApk -Algorithm SHA256).Hash.ToLowerInvariant()
    $readyHash = (Get-FileHash -LiteralPath $readyApk -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($originalHash -ne $readyHash) {
        throw 'APK SHA-256 mismatch after copy: do not upload.'
    }

    if ($sdkRoot) {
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
                & $signer verify --print-certs $readyApk
                if ($LASTEXITCODE -ne 0) { throw 'APK signing verification failed; do not upload.' }
            } else {
                Write-Warning 'apksigner not found; signing fingerprint was not checked.'
            }
        }
    }

    # These keys match the existing Cloudflare R2 app-update API manifest contract.
    $manifest = [ordered]@{
        version       = $displayVersion
        version_code  = $buildNumber
        apk_key       = $r2ObjectKey
        sha256        = $readyHash
        force_update  = $false
        release_notes = "KALLAH POS $displayVersion (build $buildNumber)"
    }
    $manifestPath = Join-Path $r2Dir 'latest.json'
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [System.IO.File]::WriteAllText(
        $manifestPath,
        ($manifest | ConvertTo-Json -Depth 3),
        $utf8NoBom
    )

    Write-Host ''
    Write-Host 'BUILD COMPLETE - MANUAL R2 UPLOAD FILES' -ForegroundColor Green
    Write-Host "Bucket:        kallah"
    Write-Host "APK local:     $readyApk"
    Write-Host "APK R2 key:    $r2ObjectKey"
    Write-Host "Manifest:      $manifestPath"
    Write-Host 'Manifest R2:   app-updates/kallah-pos/android/latest.json'
    Write-Host "Version:       $displayVersion  |  build: $buildNumber"
    Write-Host "SHA-256:       $readyHash"
    Write-Host 'Upload the versioned APK FIRST, then latest.json to R2. This script does NOT upload automatically.' -ForegroundColor Yellow
    Write-Host 'For future updates, increase the +build number in pubspec.yaml before rebuilding.' -ForegroundColor Yellow

    if ($adbPath) {
        Write-Host ''
        Write-Host "ADB executable: $adbPath" -ForegroundColor Cyan
        & $adbPath devices
        Write-Host "Manual update command: & \`"$adbPath\`" install -r \`"$readyApk\`""
        if ($InstallOnPhone) {
            Write-Host 'Installing over existing app without uninstall (-r)...' -ForegroundColor Yellow
            & $adbPath install -r $readyApk
            if ($LASTEXITCODE -ne 0) {
                throw 'ADB install failed. Do not uninstall the existing app; verify signing certificate, package ID and version code.'
            }
        }
    }
} finally {
    Set-Location -LiteralPath $previousLocation
}

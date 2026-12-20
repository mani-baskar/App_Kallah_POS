function Get-KallahReleaseChannel {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [string]$RequestedEnvironment
    )

    $git = Get-Command git -ErrorAction Stop
    $branch = (& $git.Source -C $RepoRoot branch --show-current | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) { throw 'Could not determine the POS Git branch.' }
    $environment = switch -CaseSensitive ($branch) {
        'Dev_v02' { 'dev' }
        'Tst_v02' { 'tst' }
        'Prd_v02' { 'prd' }
        default { throw "Build from Dev_v02, Tst_v02, or Prd_v02 (current: '$branch')." }
    }
    if ($RequestedEnvironment -and $RequestedEnvironment -ne $environment) {
        throw "$branch can only build and publish the $environment environment."
    }

    $source = Get-Content -LiteralPath (Join-Path $RepoRoot 'lib/core/config/release_channel.dart') -Raw
    $channel = [regex]::Match($source, "(?m)^const releaseChannel = '(dev|tst|prd)';\s*$")
    if (-not $channel.Success -or $channel.Groups[1].Value -cne $environment) {
        throw "The compiled release channel must match $branch ($environment)."
    }

    $bucket = if ($environment -eq 'prd') { 'kallah' } else { "kallah-$environment" }
    $package = if ($environment -eq 'prd') { 'com.dnatechy.kallahpos' } else { "com.dnatechy.kallahpos.$environment" }
    $product = if ($environment -eq 'prd') { 'KALLAH POS' } else { "KALLAH POS $($environment.ToUpperInvariant())" }
    [pscustomobject]@{
        Branch = $branch
        Environment = $environment
        Bucket = $bucket
        AndroidPackage = $package
        WindowsProduct = $product
    }
}

function Get-KallahReleaseMount {
    param([string]$Bucket, [string]$Platform, [string]$RequestedPath)

    $mount = "R:\$Bucket\app-updates\kallah-pos\$Platform"
    if (-not [string]::IsNullOrWhiteSpace($RequestedPath) -and
        [System.IO.Path]::GetFullPath($RequestedPath).TrimEnd('\', '/') -ne $mount) {
        throw "The release path for this branch must be $mount."
    }
    return $mount
}

function Assert-KallahRemoteHash {
    param([string]$Rclone, [string]$Remote, [string]$Expected)
    $result = & $Rclone hashsum sha256 $Remote --download --s3-no-check-bucket --timeout 90s --retries 2
    if ($LASTEXITCODE -ne 0 -or @($result).Count -ne 1 -or
        $Expected -notmatch '^[a-f0-9]{64}$' -or ($result -split '\s+')[0] -ne $Expected) {
        throw "Unable to verify R2 SHA-256 for $Remote. Check connectivity and release status."
    }
}

function Get-KallahLeaseDefine {
    param([string]$Environment, [string]$PublicKeyHex, [string]$RepoRoot)

    $define = "KALLAH_LEASE_PUBLIC_KEY_HEX_$($Environment.ToUpperInvariant())"
    if ([string]::IsNullOrWhiteSpace($PublicKeyHex)) {
        $PublicKeyHex = [Environment]::GetEnvironmentVariable($define)
    }
    if ([string]::IsNullOrWhiteSpace($PublicKeyHex)) { return }
    $PublicKeyHex = $PublicKeyHex.Trim()
    if ($PublicKeyHex -notmatch '^[0-9a-fA-F]{64}$') {
        throw "$define must contain a 64-digit Ed25519 public key."
    }
    $source = Get-Content -LiteralPath (Join-Path $RepoRoot 'lib/core/common/sync/sync_policy.dart') -Raw
    $pins = [regex]::Matches($source, "(dev|tst|prd)DefaultPublicKeyHex\s*=\s*'([a-f0-9]{64})'")
    if ($pins.Count -ne 3) { throw 'Could not verify the POS lease public-key defaults.' }
    foreach ($pin in $pins) {
        if ($pin.Groups[1].Value -ne $Environment -and $pin.Groups[2].Value -eq $PublicKeyHex) {
            throw "$define cannot use the $($pin.Groups[1].Value) public key."
        }
    }
    return "--dart-define=$define=$PublicKeyHex"
}

function Protect-KallahPrdApk {
    param([string]$SourceApk, [string]$Signer, [switch]$CheckOnly)
    $vault = Join-Path $env:USERPROFILE '.kallah-signing'
    $old = Join-Path $vault 'previous.p12'
    $new = Join-Path $vault 'production.p12'
    $lineage = Join-Path $vault 'rotation.bin'
    $legacyHash = 'cc9b086feb614a9046d1bddf3e86e956226cb919442730749f12450187c0fdf6'
    $releaseHash = '2b07d08d1cc1479893ddccedbb9399b369627bd677db1eb21b067b00f9d4ec68'
    foreach ($file in $old, $new, $lineage) {
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing signing material: $file" }
    }
    $secret = Get-Content -LiteralPath (Join-Path $vault 'password.dpapi') | ConvertTo-SecureString
    $previous = $env:KALLAH_SIGNING_SESSION
    $java = $env:JAVA_HOME
    try {
        if (Test-Path 'C:\Program Files\Android\Android Studio\jbr\bin\java.exe') {
            $env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
        }
        $env:KALLAH_SIGNING_SESSION = [System.Net.NetworkCredential]::new('', $secret).Password
        foreach ($pair in @(@($old,$legacyHash), @($new,$releaseHash))) {
            $cert = & "$env:JAVA_HOME\bin\keytool.exe" -list -v -keystore $pair[0] -storepass:env KALLAH_SIGNING_SESSION
            if ($LASTEXITCODE -ne 0 -or !(($cert -join '' -replace ':','').ToLowerInvariant().Contains($pair[1]))) {
                throw 'Signing certificate mismatch'
            }
        }
        if ($CheckOnly) { return }
        $target = Join-Path (Split-Path $SourceApk -Parent) 'app-rotated.apk'
        & $Signer sign --out $target --rotation-min-sdk-version 33 --lineage $lineage --ks $old --ks-pass env:KALLAH_SIGNING_SESSION --next-signer --ks $new --ks-pass env:KALLAH_SIGNING_SESSION $SourceApk
        if ($LASTEXITCODE -ne 0) { throw 'APK rotation failed' }
        foreach ($sdk in 24,28,32,33,35,37) {
            $expected = if ($sdk -lt 33) { $legacyHash } else { $releaseHash }
            $report = & $Signer verify --min-sdk-version $sdk --max-sdk-version $sdk --print-certs $target
            if ($LASTEXITCODE -ne 0 -or !($report -match "^Signer (#1|\(minSdkVersion=33, maxSdkVersion=2147483647\)) certificate SHA-256 digest: $expected$")) {
                throw "Unexpected APK signer on API $sdk"
            }
        }
        return $target
    } finally {
        $env:KALLAH_SIGNING_SESSION = $previous
        $env:JAVA_HOME = $java
        $secret.Dispose()
    }
}

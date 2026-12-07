function Get-KallahReleaseChannel {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [string]$RequestedEnvironment
    )

    $git = Get-Command git -ErrorAction Stop
    $branch = (& $git.Source -C $RepoRoot branch --show-current | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) { throw 'Could not determine the POS Git branch.' }
    $environment = switch -CaseSensitive ($branch) {
        'Dev_v01' { 'dev' }
        'Tst_v01' { 'tst' }
        'Prd_v01' { 'prd' }
        default { throw "Build from Dev_v01, Tst_v01, or Prd_v01 (current: '$branch')." }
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

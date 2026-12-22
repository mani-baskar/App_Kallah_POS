param(
    [string]$Gradle = 'gradle',
    [string]$Task = 'assembleDebug',
    [switch]$SkipPilotLint,
    [switch]$Offline,
    [switch]$ArmOnly,
    [string]$InstallOn,
    [string]$ApkPath,
    [string]$Sha256
)
$ErrorActionPreference = 'Stop'
if ($ApkPath) {
    if (-not $InstallOn -or $Sha256 -notmatch '^[0-9a-fA-F]{64}$') {
        throw 'Supply -InstallOn with an exact ADB serial and -Sha256 with the published APK digest.'
    }
    $resolved = (Resolve-Path -LiteralPath $ApkPath).ProviderPath
    if ((Get-FileHash -LiteralPath $resolved -Algorithm SHA256).Hash -ne $Sha256) {
        throw 'APK digest mismatch. Installation stopped.'
    }
} else {
    Push-Location $PSScriptRoot
    try {
        $brand = 'app/src/brand/res'
        New-Item -ItemType Directory -Force -Path $brand | Out-Null
        Get-ChildItem ../android/app/src/main/res -Directory -Filter 'mipmap-*' | ForEach-Object {
            $icon = Join-Path $_.FullName 'ic_launcher.png'
            if (Test-Path -LiteralPath $icon) {
                $target = Join-Path $brand $_.Name
                New-Item -ItemType Directory -Force -Path $target | Out-Null
                Copy-Item -LiteralPath $icon -Destination $target
            }
        }
        $options = @('--no-daemon','--console','plain',$Task)
        if ($ArmOnly) { $options += '-ParmOnly' }
        if ($Offline) { $options += '--offline' }
        if ($SkipPilotLint -and $Task -eq 'assemblePilot') { $options += @('-x','lintVitalPilot') }
        $aapt = "$env:ANDROID_HOME\build-tools\36.0.0\aapt2.exe"
        if (Test-Path -LiteralPath $aapt) { $options += "-Pandroid.aapt2FromMavenOverride=$aapt" }
        & $Gradle @options
        if ($LASTEXITCODE) { throw "Gradle failed ($LASTEXITCODE)" }
        if ($InstallOn) {
            if ($Task -ne 'assemblePilot') { throw 'Use -Task assemblePilot to install the DEV app.' }
            $resolved = (Resolve-Path 'app/build/outputs/apk/pilot/app-pilot.apk').ProviderPath
        }
    } finally { Pop-Location }
}
if ($InstallOn) {
    $adb = (Get-Command adb -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $state = & $adb -s $InstallOn get-state
    if ($LASTEXITCODE -ne 0 -or $state -ne 'device') { throw 'The specified device is unavailable or unauthorized.' }
    & $adb -s $InstallOn install -r $resolved
    if ($LASTEXITCODE) { throw 'Install failed. Keep existing app data. Check the signing identity and version.' }
    $app = 'com.dnatechy.kallahpos.dev.v05'
    $launch = & $adb -s $InstallOn shell am start -W -n "$app/com.dnatechy.kallah.v05.MainActivity"
    if ($LASTEXITCODE -or -not ($launch -match 'Status: ok')) { throw "Launch failed. $launch" }
    Start-Sleep -Seconds 3
    $processId = & $adb -s $InstallOn shell pidof $app
    if ($LASTEXITCODE -or -not $processId) { throw 'App exited after launch.' }
    Write-Output "V05 DEV started on $InstallOn with PID $processId"
}

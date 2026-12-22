param([string]$Gradle = 'gradle',[string]$Task='assembleDebug',[switch]$SkipPilotLint,[switch]$Offline,[switch]$ArmOnly)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
    $brand = 'app/src/brand/res'
    New-Item -ItemType Directory -Force -Path $brand | Out-Null
    Get-ChildItem ../android/app/src/main/res -Directory -Filter 'mipmap-*' | ForEach-Object {
        $target = Join-Path $brand $_.Name
        New-Item -ItemType Directory -Force -Path $target | Out-Null
        Copy-Item -LiteralPath (Join-Path $_.FullName 'ic_launcher.png') -Destination $target
    }
    $options = @('--no-daemon','--console','plain',$Task)
    if ($ArmOnly) { $options += '-ParmOnly' }
    if ($Offline) { $options += '--offline' }
    if ($SkipPilotLint -and $Task -eq 'assemblePilot') { $options += @('-x','lintVitalPilot') }
    $aapt = "$env:ANDROID_HOME\build-tools\36.0.0\aapt2.exe"
    if (Test-Path -LiteralPath $aapt) { $options += "-Pandroid.aapt2FromMavenOverride=$aapt" }
    & $Gradle @options
    if ($LASTEXITCODE) { throw "Gradle failed ($LASTEXITCODE)" }
} finally { Pop-Location }

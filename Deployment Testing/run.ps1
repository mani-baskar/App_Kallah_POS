param(
    [string]$Python = 'python',
    [string]$Flutter = 'flutter.bat',
    [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
if ($SelfTest) {
    & $Python (Join-Path $PSScriptRoot 'run.py') --self-test
} else {
    $resolvedFlutter = (Get-Command $Flutter -ErrorAction Stop).Source
    & $Python (Join-Path $PSScriptRoot 'run.py') --flutter $resolvedFlutter
}
exit $LASTEXITCODE

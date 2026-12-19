@echo off
setlocal
set "KALLAH_BACKUP_SELF=%~f0"
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; try { $lines=[IO.File]::ReadAllLines($env:KALLAH_BACKUP_SELF); $i=[Array]::IndexOf($lines,'# POWERSHELL BODY'); if($i -lt 0){throw 'Backup script body missing'}; & ([scriptblock]::Create(($lines[($i+1)..($lines.Length-1)] -join [Environment]::NewLine))); exit 0 } catch { Write-Host ('BACKUP FAILED: '+$_.Exception.Message) -ForegroundColor Red; exit 1 }"
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" echo Backup did not complete. Previous backups are untouched.
pause
exit /b %RC%
# POWERSHELL BODY
$ErrorActionPreference = 'Stop'
$POS = Split-Path -Parent $env:KALLAH_BACKUP_SELF
$ADMIN = 'D:\My Project\Flutter\App_Kallah\App_Kallah_Admin'
$API = 'D:\My Project\WebApp\api.kallah.in'
$BASE = 'D:\My Project\Flutter\App_Kallah_POS_Stable Release'
$TLS = Join-Path $HOME '.kallah-private\local-dev-tls'
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$DEST = Join-Path $BASE "Stable_release_$stamp"
$STAGE = "$DEST.incomplete"
$UTF8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $UTF8
$OutputEncoding = $UTF8
$Report = New-Object 'System.Collections.Generic.List[string]'
$Report.Add('# KALLAH - Local Source Snapshot')
$Report.Add("Captured: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')")
$Report.Add('Source snapshot only; stability must be confirmed by testing.')
$Report.Add('PRIVATE: contains environment secrets and TLS keys. Do not upload or share.')

$Repos = @(
    @{Name='POS'; Source=$POS; Relative='pos'; Branch='Dev_v02'; Kind='flutter'},
    @{Name='Admin'; Source=$ADMIN; Relative='admin'; Branch='Dev_v01'; Kind='flutter'},
    @{Name='API Hosting root'; Source=$API; Relative='api'; Branch='Hosting_v01'; Kind='root'},
    @{Name='API DEV'; Source=(Join-Path $API 'dev'); Relative='api\dev'; Branch='Dev_v02'; Kind='api'},
    @{Name='API TST'; Source=(Join-Path $API 'tst'); Relative='api\tst'; Branch='Tst_v02'; Kind='api'},
    @{Name='API PRD'; Source=(Join-Path $API 'prd'); Relative='api\prd'; Branch='prd_v01'; Kind='api'}
)

function Invoke-Git([string]$Source, [string[]]$GitArgs) {
    $result = & git -C $Source @GitArgs
    if ($LASTEXITCODE -ne 0) { throw "Git failed at $Source ($($GitArgs -join ' '))" }
    return $result
}

# Use NUL-delimited filenames to preserve spaces and Unicode paths.
function Get-SourceFiles([string]$Source) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Command git.exe -ErrorAction Stop).Source
    $psi.Arguments = '-C "' + $Source + '" ls-files -z --cached --others --exclude-standard'
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.StandardOutputEncoding = $UTF8
    $psi.CreateNoWindow = $true
    $process = [System.Diagnostics.Process]::Start($psi)
    try {
        $raw = $process.StandardOutput.ReadToEnd()
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) { throw "Git file listing failed: $Source" }
        return $raw.Split([char[]]@([char]0), [StringSplitOptions]::RemoveEmptyEntries)
    } finally { $process.Dispose() }
}

function Test-Excluded([string]$File, [string]$Kind) {
    $p = $File.Replace('\','/')
    if ($Kind -eq 'root' -and $p -match '^(dev|tst|prd)(/|$)') { return $true }
    if ($p -match '(^|/)(\.git|__pycache__|\.pytest_cache|\.mypy_cache|\.ruff_cache|\.venv|venv|\.dart_tool|\.gradle)(/|$)') { return $true }
    if ($p -match '\.(pyc|pyo|apk|aab|msi)$') { return $true }
    if ($Kind -eq 'flutter' -and $p -match '^(build/|android/(app/)?build/|ios/Pods/|macos/Pods/|(windows|linux)/flutter/ephemeral/|\.flutter-plugins(-dependencies)?$)') { return $true }
    return $false
}

function Copy-Verified([string]$From, [string]$To) {
    $item = Get-Item -LiteralPath $From -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Review linked file before backup: $From" }
    New-Item -ItemType Directory -Path ([IO.Path]::GetDirectoryName($To)) -Force | Out-Null
    Copy-Item -LiteralPath $From -Destination $To -Force
    if ((Get-FileHash -LiteralPath $From -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $To -Algorithm SHA256).Hash) {
        throw "Copy verification failed: $From"
    }
}

function Backup-Source($Repo) {
    $Source = $Repo.Source
    $Target = Join-Path $STAGE $Repo.Relative
    Write-Host "`nBacking up $($Repo.Name)..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $Target -Force | Out-Null
    $files = @(Get-SourceFiles $Source)
    # Explicitly include ignored local environment and small VS Code configs.
    foreach ($extra in @('.env','.vscode/settings.json','.vscode/launch.json','.vscode/tasks.json')) {
        if (Test-Path -LiteralPath (Join-Path $Source $extra) -PathType Leaf) { $files += $extra }
    }
    $count = 0
    foreach ($file in ($files | Sort-Object -Unique)) {
        if (Test-Excluded $file $Repo.Kind) { continue }
        if ([IO.Path]::IsPathRooted($file) -or $file -match '(^|[/\\])\.\.([/\\]|$)') { throw "Unsafe repository path: $file" }
        $from = Join-Path $Source $file
        if (!(Test-Path -LiteralPath $from -PathType Leaf)) { continue }
        Copy-Verified $from (Join-Path $Target $file)
        $count++
    }
    $head = Invoke-Git $Source @('rev-parse','HEAD')
    $branch = Invoke-Git $Source @('branch','--show-current')
    $status = @(Invoke-Git $Source @('status','--short','--untracked-files=normal'))
    if ($head -ne $Repo.Head -or $branch -ne $Repo.Branch) { throw "Repository changed during backup: $Source" }
    if (($status -join "`n") -ne ($Repo.Status -join "`n")) { throw "Working tree status changed during backup: $Source" }
    $Report.Add('')
    $Report.Add("## $($Repo.Name)")
    $Report.Add("Source: $Source")
    $Report.Add("Branch: $branch")
    $Report.Add("Commit: $head")
    $Report.Add("Files copied and SHA256 verified: $count")
    $Report.Add('Working tree status:')
    if ($status.Count) { foreach ($line in $status) { $Report.Add("    $line") } }
    else { $Report.Add('    Clean') }
    Write-Host "$($Repo.Name): $count files verified ($branch)" -ForegroundColor Green
}

Write-Host '=== KALLAH SOURCE BACKUP ===' -ForegroundColor Cyan
# Preflight all repositories before creating a snapshot.
foreach ($repo in $Repos) {
    if (!(Test-Path -LiteralPath $repo.Source -PathType Container)) { throw "Source not found: $($repo.Source)" }
    $top = Invoke-Git $repo.Source @('rev-parse','--show-toplevel')
    $actualRoot = [IO.Path]::GetFullPath($top.Replace('/','\')).TrimEnd('\')
    $expectedRoot = [IO.Path]::GetFullPath($repo.Source).TrimEnd('\')
    if ($actualRoot -ne $expectedRoot) { throw "Not an independent repository: $($repo.Source)" }
    $branch = Invoke-Git $repo.Source @('branch','--show-current')
    if ($branch -ne $repo.Branch) { throw "$($repo.Name): expected $($repo.Branch), found $branch. No branch was switched." }
    $repo.Head = Invoke-Git $repo.Source @('rev-parse','HEAD')
    $repo.Status = @(Invoke-Git $repo.Source @('status','--short','--untracked-files=normal'))
    Write-Host "$($repo.Name): $branch / $($repo.Head.Substring(0,7))"
}
if (!(Test-Path -LiteralPath (Join-Path $API '.env') -PathType Leaf)) { throw 'API root .env not found' }
if (Test-Path -LiteralPath $DEST) { throw "Destination already exists: $DEST" }
if (Test-Path -LiteralPath $STAGE) { throw "Staging folder already exists: $STAGE" }
New-Item -ItemType Directory -Path $BASE -Force | Out-Null
New-Item -ItemType Directory -Path $STAGE | Out-Null
foreach ($repo in $Repos) { Backup-Source $repo }

# Only the small, existing local development TLS directory is copied.
if (Test-Path -LiteralPath $TLS -PathType Container) {
    $tlsTarget = Join-Path $STAGE 'api\_local-dev-tls'
    New-Item -ItemType Directory -Path $tlsTarget -Force | Out-Null
    foreach ($file in (Get-ChildItem -LiteralPath $TLS -File -Recurse -Force)) {
        $relative = $file.FullName.Substring($TLS.Length).TrimStart('\','/')
        Copy-Verified $file.FullName (Join-Path $tlsTarget $relative)
    }
    $Report.Add('')
    $Report.Add('LOCAL DEV TLS: included')
} else {
    $Report.Add('WARNING: LOCAL DEV TLS directory not found')
    Write-Host 'WARNING: LOCAL DEV TLS directory not found' -ForegroundColor Yellow
}
# Recheck all repositories after copying the last one.
foreach ($repo in $Repos) {
    $head = Invoke-Git $repo.Source @('rev-parse','HEAD')
    $branch = Invoke-Git $repo.Source @('branch','--show-current')
    $status = @(Invoke-Git $repo.Source @('status','--short','--untracked-files=normal'))
    if ($head -ne $repo.Head -or $branch -ne $repo.Branch -or ($status -join "`n") -ne ($repo.Status -join "`n")) { throw "Repository changed during backup: $($repo.Source)" }
}
New-Item -ItemType Directory -Path (Join-Path $STAGE 'database') -Force | Out-Null
$Report.Add('')
$Report.Add('Database data: NOT included; export SQL manually into database/.')
$Report.Add('R2 objects, installed app data, APKs, build caches and Git history: NOT included.')
$Report.Add('Restore: use the recorded commits and review local working-tree changes; reinstall dependencies. Do not deploy local .env to hosting.')
$Report | Set-Content -LiteralPath (Join-Path $STAGE 'Readme.md') -Encoding UTF8
$size = (Get-ChildItem -LiteralPath $STAGE -Recurse -Force -File | Measure-Object Length -Sum).Sum
# Atomic same-volume directory rename; never overwrite a previous snapshot.
[IO.Directory]::Move($STAGE, $DEST)
Write-Host "`nBACKUP COMPLETED" -ForegroundColor Green
Write-Host "Location: $DEST"
Write-Host "Total size: $([math]::Round($size / 1MB, 2)) MB"
try { Invoke-Item -LiteralPath $DEST } catch { Write-Host 'Open the backup folder manually.' }

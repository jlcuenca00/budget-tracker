# Run from PowerShell 5.1 or newer. Stops immediately on a failed gate.
[CmdletBinding()]
param(
    [string]$BuildName = "0.1.0-beta.1",
    [ValidateRange(2, 2100000000)][int]$BuildNumber = 2,
    [switch]$ValidationOnly
)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

function Invoke-Checked {
    param([string]$Command, [string[]]$Arguments)
    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Command failed (exit $LASTEXITCODE). Stopping; no beta is approved."
    }
}

Invoke-Checked "git" @("rev-parse", "--short", "HEAD")
Write-Host "Local changes (preserved):"
Invoke-Checked "git" @("status", "--short")
Invoke-Checked "git" @("diff", "--check")
Invoke-Checked "flutter" @("pub", "get")
Invoke-Checked "flutter" @("analyze", "--fatal-infos")
Invoke-Checked "flutter" @("test", "--reporter", "expanded", "--concurrency=1", "--timeout", "45s")
if ($ValidationOnly) {
    Write-Host "Automated validation passed. APK build skipped."
    return
}
Invoke-Checked "flutter" @("build", "apk", "--release", "--build-name=$BuildName", "--build-number=$BuildNumber")
$betaDirectory = Join-Path (Get-Location) "build\beta"
New-Item -ItemType Directory -Force $betaDirectory | Out-Null
$betaApk = Join-Path $betaDirectory "money-tracker-$BuildName-$BuildNumber.apk"
Copy-Item "build\app\outputs\flutter-apk\app-release.apk" $betaApk -Force
$hash = (Get-FileHash -Algorithm SHA256 $betaApk).Hash
$revision = (& git rev-parse HEAD).Trim()
@(
    "Version: $BuildName+$BuildNumber",
    "Commit: $revision",
    "SHA256: $hash",
    "Signing: existing Android debug key (private sideload beta)",
    "Automated analysis and test gates passed; device smoke test still required."
) | Set-Content (Join-Path $betaDirectory "beta-build.txt")
Write-Host "APK: $betaApk"
Write-Host "SHA256: $hash"
Write-Host "Install and complete docs/BETA_CHECKLIST.md before sharing."

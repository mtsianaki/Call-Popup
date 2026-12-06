$ErrorActionPreference = 'Stop'

$repoRoot = $PSScriptRoot
$versionFile = Join-Path $repoRoot 'VERSION'
$version = (Get-Content -LiteralPath $versionFile -Raw).Trim()
if ($version -notmatch '^\d+\.\d+\.\d+$') {
    throw "VERSION must use MAJOR.MINOR.PATCH; found: $version"
}

$clientBuild = Join-Path $repoRoot 'client\CallPopup\build-windows.ps1'
& $clientBuild
if ($LASTEXITCODE -ne 0) { throw "Windows client build failed with exit code $LASTEXITCODE" }

$releaseDirectory = Join-Path $repoRoot 'release'
New-Item -ItemType Directory -Force -Path $releaseDirectory | Out-Null

$installerCompiler = (Get-Command 'ISCC.exe' -ErrorAction SilentlyContinue).Source
if (-not $installerCompiler) {
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
        (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
    )
    $installerCompiler = $candidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
}
if (-not $installerCompiler) {
    throw 'Inno Setup 6 was not found. Install Inno Setup 6, then rerun build-release.ps1.'
}

$setupScript = Join-Path $repoRoot 'deployment\installer\CallPopup.iss'
& $installerCompiler "/DAppVersion=$version" $setupScript
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed with exit code $LASTEXITCODE" }

$installer = Join-Path $repoRoot "release\CallPopup-Setup-v$version.exe"
if (-not (Test-Path -LiteralPath $installer -PathType Leaf)) {
    throw "Installer was not produced: $installer"
}

Write-Host "Installer ready: $installer" -ForegroundColor Green

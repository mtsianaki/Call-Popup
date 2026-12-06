$ErrorActionPreference = 'Stop'

$project = Join-Path $PSScriptRoot 'CallPopup.csproj'
$vswhere = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = $null

if (Test-Path -LiteralPath $vswhere) {
    $matches = @(& $vswhere -latest -products '*' -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' 2>$null)
    if ($matches.Count -gt 0) { $msbuild = $matches[0] }
}

if (-not $msbuild) {
    $command = Get-Command 'MSBuild.exe' -ErrorAction SilentlyContinue
    if ($command) { $msbuild = $command.Source }
}

if (-not $msbuild -or -not (Test-Path -LiteralPath $project)) {
    throw 'MSBuild یا فایل پروژه پیدا نشد. Visual Studio Build Tools و workload مربوط به .NET desktop را نصب کنید.'
}

Write-Host 'Building CallPopup for Release...'
& $msbuild $project /t:Rebuild /p:Configuration=Release /p:Platform=AnyCPU /verbosity:minimal
if ($LASTEXITCODE -ne 0) { throw "MSBuild failed with exit code $LASTEXITCODE" }

$builtExe = Join-Path $PSScriptRoot 'bin\Release\CallPopup.exe'
$builtConfig = "$builtExe.config"
if (-not (Test-Path -LiteralPath $builtExe)) { throw 'Build finished without producing CallPopup.exe.' }

$dist = Join-Path $PSScriptRoot 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
Copy-Item -LiteralPath $builtExe -Destination (Join-Path $dist 'CallPopup.exe') -Force
if (Test-Path -LiteralPath $builtConfig) {
    Copy-Item -LiteralPath $builtConfig -Destination (Join-Path $dist 'CallPopup.exe.config') -Force
}

Write-Host "Ready: $(Join-Path $dist 'CallPopup.exe')"

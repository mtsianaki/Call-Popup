[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SettingsFile
)

$ErrorActionPreference = 'Stop'
$entropyText = 'Farzin.CallPopup.Settings.v2'
$configPath = Join-Path $env:ProgramData 'Farzin\CallPopup\config.json'
$deviceToken = $null

function Read-SetupValues {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw 'Temporary setup settings were not found.' }
    $values = @{}
    foreach ($line in [IO.File]::ReadAllLines($Path, [Text.Encoding]::UTF8)) {
        $separator = $line.IndexOf('=')
        if ($separator -gt 0) { $values[$line.Substring(0, $separator)] = $line.Substring($separator + 1) }
    }
    return $values
}

try {
    $values = Read-SetupValues -Path $SettingsFile
    $apiBaseUrl = ([string]$values['ApiBaseUrl']).Trim()
    $extension = ([string]$values['Extension']).Trim()
    $deviceToken = ([string]$values['DeviceToken']).Trim()

    if ([string]::IsNullOrWhiteSpace($deviceToken)) {
        if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
            throw 'A device key is required for a new installation.'
        }
        $existing = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
        if (-not $existing.apiBaseUrl -or -not $existing.extension -or -not $existing.deviceTokenProtected) {
            throw 'The existing managed configuration is incomplete. Enter a new device key.'
        }
        $apiBaseUrl = [string]$existing.apiBaseUrl
        $extension = [string]$existing.extension
        Add-Type -AssemblyName System.Security
        $protectedBytes = [Convert]::FromBase64String([string]$existing.deviceTokenProtected)
        $clearBytes = [Security.Cryptography.ProtectedData]::Unprotect(
            $protectedBytes,
            [Text.Encoding]::UTF8.GetBytes($entropyText),
            [Security.Cryptography.DataProtectionScope]::LocalMachine
        )
        try { $deviceToken = [Text.Encoding]::UTF8.GetString($clearBytes) }
        finally { [Array]::Clear($clearBytes, 0, $clearBytes.Length) }
    }

    if ($deviceToken -notmatch '^[a-fA-F0-9]{64}$') { throw 'The device key must contain exactly 64 hexadecimal characters.' }
    if ([string]::IsNullOrWhiteSpace($extension) -or $extension.Length -gt 64) { throw 'The assigned extension is invalid.' }

    $uri = $null
    if (-not [Uri]::TryCreate($apiBaseUrl, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https') {
        throw 'The API URL must be a valid HTTPS address.'
    }
    $apiBaseUrl = $uri.AbsoluteUri.TrimEnd('/') + '/'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    try {
        $device = Invoke-RestMethod -Uri ($apiBaseUrl + 'device-info.php') -Method Get -Headers @{ Authorization = 'Bearer ' + $deviceToken } -TimeoutSec 20
    }
    catch {
        throw 'Issabel did not validate the HTTPS address, device key and source IP. Confirm the PBX is updated to this package version.'
    }

    if (-not $device.ok) { throw 'Issabel did not confirm this device.' }
    if ([string]$device.extension -ne $extension) { throw 'The device key belongs to a different extension.' }
    Write-Output 'The Issabel device key and IP are valid.'
}
catch {
    Write-Error $_
    exit 1
}
finally {
    $deviceToken = $null
    $values = $null
}

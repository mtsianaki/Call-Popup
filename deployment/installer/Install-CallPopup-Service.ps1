[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SettingsFile
)

$ErrorActionPreference = 'Stop'
$serviceName = 'FarzinCallPopupService'
$entropyText = 'Farzin.CallPopup.Settings.v2'
$installRoot = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)) 'Farzin\CallPopup'
$dataRoot = Join-Path $env:ProgramData 'Farzin\CallPopup'
$configPath = Join-Path $dataRoot 'config.json'
$exePath = Join-Path $installRoot 'CallPopup.exe'
$logPath = Join-Path $dataRoot 'installer.log'

New-Item -ItemType Directory -Force -Path $dataRoot | Out-Null

function Write-InstallLog {
    param([string]$Message)
    $line = '{0:u} {1}' -f (Get-Date), $Message
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Read-SetupValues {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "فایل تنظیمات موقت نصب پیدا نشد: $Path"
    }
    $values = @{}
    foreach ($line in [IO.File]::ReadAllLines($Path, [Text.Encoding]::UTF8)) {
        $separator = $line.IndexOf('=')
        if ($separator -gt 0) {
            $values[$line.Substring(0, $separator)] = $line.Substring($separator + 1)
        }
    }
    return $values
}

function Test-DeviceToken {
    param([string]$Value)
    return $Value -match '^[a-fA-F0-9]{64}$'
}

function Remove-ExistingService {
    $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
    if (-not $service) { return }
    if ($service.Status -ne 'Stopped') {
        Stop-Service -Name $serviceName -Force -ErrorAction Stop
        $service = Get-Service -Name $serviceName -ErrorAction Stop
        $service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds(30))
    }
    $service.Close()

    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    & $sc delete $serviceName | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "حذف سرویس قبلی ناموفق بود؛ sc.exe=$LASTEXITCODE" }

    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        $stillThere = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if (-not $stillThere) { return }
        $stillThere.Close()
        Start-Sleep -Seconds 1
    }
    throw 'سرویس قبلی هنوز در Service Control Manager حذف نشده است.'
}

try {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'PowerShell باید با Run as administrator اجرا شود.'
    }
    if (-not (Test-Path -LiteralPath $exePath -PathType Leaf)) {
        throw "CallPopup.exe در مسیر نصب پیدا نشد: $exePath"
    }

    $values = Read-SetupValues -Path $SettingsFile
    $apiBaseUrl = ([string]$values['ApiBaseUrl']).Trim()
    $extension = ([string]$values['Extension']).Trim()
    $deviceToken = ([string]$values['DeviceToken']).Trim()
    $preserveExistingConfig = $false

    if ([string]::IsNullOrWhiteSpace($deviceToken)) {
        if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
            throw 'برای نصب تازه، نشانی API، داخلی و کلید دستگاه لازم است.'
        }
        $existing = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
        if (-not $existing.apiBaseUrl -or -not $existing.extension -or -not $existing.deviceTokenProtected) {
            throw 'تنظیمات قبلی ناقص است؛ در نصب‌کننده نشانی API، داخلی و کلید جدید را وارد کنید.'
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
        try {
            $existingToken = [Text.Encoding]::UTF8.GetString($clearBytes)
            if (-not (Test-DeviceToken -Value $existingToken)) {
                throw 'کلید دستگاه در تنظیمات قبلی معتبر نیست؛ در نصب‌کننده کلید تازه را وارد کنید.'
            }
            $deviceToken = $existingToken
        }
        finally {
            [Array]::Clear($clearBytes, 0, $clearBytes.Length)
            $existingToken = $null
        }
        $preserveExistingConfig = $true
    }
    else {
        $uri = $null
        if (-not [Uri]::TryCreate($apiBaseUrl, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https') {
            throw 'آدرس API باید یک نشانی HTTPS معتبر باشد.'
        }
        if ([string]::IsNullOrWhiteSpace($extension) -or $extension.Length -gt 64) {
            throw 'داخلی واردشده معتبر نیست.'
        }
        if (-not (Test-DeviceToken -Value $deviceToken)) {
            throw 'کلید دستگاه باید دقیقاً ۶۴ رقم هگزادسیمال باشد.'
        }
        $apiBaseUrl = $uri.AbsoluteUri.TrimEnd('/') + '/'
    }

    $probeUri = $null
    if (-not [Uri]::TryCreate($apiBaseUrl, [UriKind]::Absolute, [ref]$probeUri) -or $probeUri.Scheme -ne 'https') {
        throw 'آدرس API تنظیم‌شده باید یک نشانی HTTPS معتبر باشد.'
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    try {
        $probe = Invoke-RestMethod -Uri ($apiBaseUrl.TrimEnd('/') + '/device-info.php') -Method Get -Headers @{ Authorization = 'Bearer ' + $deviceToken } -TimeoutSec 20
    }
    catch {
        throw "بررسی اتصال به Issabel ناموفق بود. نشانی HTTPS، کلید دستگاه و IP ثبت‌شده برای این کامپیوتر را بررسی کنید. $($_.Exception.Message)"
    }
    if (-not $probe.ok) {
        throw 'پنل Issabel کلید دستگاه را تأیید نکرد.'
    }
    if ([string]$probe.extension -ne [string]$extension) {
        throw 'کلید دستگاه در پنل به داخلی دیگری تخصیص دارد.'
    }

    Write-InstallLog 'Beginning service installation.'
    if (-not $preserveExistingConfig) {
        Add-Type -AssemblyName System.Security
        $clearTokenBytes = [Text.Encoding]::UTF8.GetBytes($deviceToken)
        try {
            $protectedToken = [Security.Cryptography.ProtectedData]::Protect(
                $clearTokenBytes,
                [Text.Encoding]::UTF8.GetBytes($entropyText),
                [Security.Cryptography.DataProtectionScope]::LocalMachine
            )
        }
        finally {
            [Array]::Clear($clearTokenBytes, 0, $clearTokenBytes.Length)
        }

        $machineConfig = [ordered]@{
            apiBaseUrl = $apiBaseUrl
            extension = $extension
            deviceTokenProtected = [Convert]::ToBase64String($protectedToken)
            startWithWindows = 'true'
            machineManaged = 'true'
        }
        $tempConfig = $configPath + '.tmp'
        $utf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false
        [IO.File]::WriteAllText($tempConfig, (ConvertTo-Json -InputObject $machineConfig -Compress), $utf8)
        Move-Item -LiteralPath $tempConfig -Destination $configPath -Force
        $deviceToken = $null
        $protectedToken = $null
    }

    $aclArgs = @(
        $dataRoot,
        '/inheritance:r',
        '/grant:r',
        '*S-1-5-18:(OI)(CI)F',
        '*S-1-5-32-544:(OI)(CI)F',
        '*S-1-5-32-545:(OI)(CI)RX',
        '/T',
        '/C'
    )
    & (Join-Path $env:SystemRoot 'System32\icacls.exe') @aclArgs | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'تنظیم دسترسی پوشهٔ تنظیمات ProgramData ناموفق بود.' }

    Remove-ExistingService

    $runKey = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
    New-Item -Path $runKey -Force | Out-Null
    New-ItemProperty -Path $runKey -Name 'FarzinCallPopup' -PropertyType String -Value ('"' + $exePath + '"') -Force | Out-Null

    $serviceBinaryPath = '"' + $exePath + '" --service'
    New-Service -Name $serviceName -BinaryPathName $serviceBinaryPath -DisplayName 'Farzin Call Popup Service' -StartupType Automatic -ErrorAction Stop | Out-Null

    $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
    $scArgs = @('description', $serviceName, 'Reports Call Popup health to Issabel and monitors the interactive tray app.')
    & $sc @scArgs | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "تنظیم توضیحات سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
    $scArgs = @('failure', $serviceName, 'reset=', '86400', 'actions=', 'restart/60000/restart/60000/restart/60000')
    & $sc @scArgs | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "تنظیم بازیابی خودکار سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
    $scArgs = @('failureflag', $serviceName, '1')
    & $sc @scArgs | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "فعال‌کردن بازیابی خودکار سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }

    Start-Service -Name $serviceName -ErrorAction Stop
    $service = Get-Service -Name $serviceName -ErrorAction Stop
    $service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Running, [TimeSpan]::FromSeconds(30))
    $service.Close()

    $legacyDirectory = Join-Path $installRoot '2.3.0'
    if (Test-Path -LiteralPath $legacyDirectory -PathType Container) {
        Remove-Item -LiteralPath $legacyDirectory -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-InstallLog ('Service installed and running on {0}.' -f $env:COMPUTERNAME)
    Write-Output 'نصب Call Popup کامل شد؛ سرویس در حال اجرا است.'
}
catch {
    try { Write-InstallLog ('ERROR: ' + $_.Exception.Message) } catch { }
    Write-Error $_
    exit 1
}
finally {
    if ($SettingsFile -and (Test-Path -LiteralPath $SettingsFile -PathType Leaf)) {
        Remove-Item -LiteralPath $SettingsFile -Force -ErrorAction SilentlyContinue
    }
    $deviceToken = $null
    $values = $null
}

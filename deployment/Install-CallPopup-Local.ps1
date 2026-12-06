[CmdletBinding()]
param(
    # Reserved documentation address; pass the actual Issabel API URL when running this script.
    [string]$ApiBaseUrl = 'https://198.51.100.44/modules/call_popup/api/',
    [string]$LocalIp,
    [string]$ExePath,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'

function ConvertTo-PlainText {
    param([Security.SecureString]$Value)
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Value)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
}

if ($env:OS -ne 'Windows_NT') { throw 'این اسکریپت باید روی ویندوز اجرا شود.' }

$machineConfigPath = Join-Path $env:ProgramData 'Farzin\CallPopup\config.json'
if (Test-Path -LiteralPath $machineConfigPath) {
    throw 'برای این ویندوز قبلاً تنظیمات مرکزی ثبت شده است. نصب محلی را متوقف کردم تا تنظیمات مرکزی جایگزین نشود.'
}

$uri = $null
if (-not [Uri]::TryCreate($ApiBaseUrl, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https') {
    throw 'آدرس API باید HTTPS معتبر باشد.'
}
$apiEndpoint = $uri.AbsoluteUri.TrimEnd('/') + '/deployment-export.php'

if ([string]::IsNullOrWhiteSpace($LocalIp)) {
    $localIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop |
        Where-Object { $_.AddressState -eq 'Preferred' -and $_.IPAddress -notmatch '^(127\.|169\.254\.)' } |
        Select-Object -ExpandProperty IPAddress -Unique)
    if ($localIps.Count -eq 0) { throw 'هیچ IPv4 فعالی روی این سیستم پیدا نشد.' }
    if ($localIps.Count -eq 1) {
        $LocalIp = [string]$localIps[0]
    } else {
        Write-Host 'IPهای فعال این سیستم:' -ForegroundColor Cyan
        for ($i = 0; $i -lt $localIps.Count; $i++) { Write-Host ('[{0}] {1}' -f $i, $localIps[$i]) }
        $choice = Read-Host 'شمارهٔ IP ثبت‌شده در پنل Issabel را انتخاب کنید'
        if ($choice -notmatch '^\d+$' -or [int]$choice -ge $localIps.Count) { throw 'انتخاب IP معتبر نیست.' }
        $LocalIp = [string]$localIps[[int]$choice]
    }
} else {
    $parsedIp = $null
    if (-not [Net.IPAddress]::TryParse($LocalIp, [ref]$parsedIp) -or $parsedIp.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) {
        throw 'LocalIp باید یک نشانی IPv4 باشد.'
    }
    $localIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop | Select-Object -ExpandProperty IPAddress -Unique)
    if ($localIps -notcontains $LocalIp) { throw "IP $LocalIp روی این کامپیوتر تنظیم نشده است." }
}

if ([string]::IsNullOrWhiteSpace($ExePath)) {
    $ExePath = Join-Path $PSScriptRoot '..\client\CallPopup\dist\CallPopup.exe'
}
$ExePath = [IO.Path]::GetFullPath($ExePath)
if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
    throw "فایل CallPopup.exe پیدا نشد: $ExePath`nابتدا سورس نسخهٔ ۲٫۴ را در client\CallPopup بسازید."
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$secureKey = Read-Host 'کلید استقرار را از پنل Issabel وارد کنید' -AsSecureString
$deploymentKey = ConvertTo-PlainText $secureKey
$headers = @{ Authorization = 'Bearer ' + $deploymentKey }
$body = ConvertTo-Json -InputObject @{ ips = @($LocalIp); provision = $false } -Compress

try {
    $preview = Invoke-RestMethod -Uri $apiEndpoint -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 30
} catch {
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    throw "دریافت اطلاعات از Issabel ناموفق بود. HTTPS، IP و کلید استقرار را بررسی کنید. $($_.Exception.Message)"
}

$devices = @($preview.devices)
if ($devices.Count -eq 0) {
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    throw "برای IP $LocalIp تخصیص فعال در صفحهٔ کامپیوترهای Issabel پیدا نشد."
}
if ($devices.Count -ne 1) {
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    throw "برای IP $LocalIp بیش از یک داخلی فعال ثبت شده؛ نصب محلی متوقف شد."
}

$device = $devices[0]
if ([string]$device.ip_address -ne $LocalIp -or -not [string]$device.extension) {
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    throw 'اطلاعات تخصیص بازگشتی از Issabel معتبر نیست.'
}

Write-Host ''
Write-Host ('کامپیوتر فعلی: {0} | IP: {1}' -f $env:COMPUTERNAME, $LocalIp) -ForegroundColor Cyan
$device | Select-Object computer_name, ip_address, extension, owner_name | Format-Table -AutoSize
if ([string]$device.computer_name -and [string]$device.computer_name -ne $env:COMPUTERNAME) {
    Write-Warning ('نام کامپیوتر پنل ({0}) با نام ویندوز ({1}) یکی نیست؛ تخصیص بالا را بررسی کنید.' -f $device.computer_name, $env:COMPUTERNAME)
}

if (-not $Apply) {
    Write-Host 'این پیش‌نمایش است و تنظیمات یا کلید دستگاه را تغییر نمی‌دهد.' -ForegroundColor Yellow
    Write-Host 'برای نصب، همین دستور را با پارامتر -Apply اجرا کنید.'
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    return
}

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'برای نصب سرویس ویندوزی، PowerShell را با Run as administrator اجرا کنید.'
}

$confirmation = Read-Host 'برای نصب همین داخلی روی همین سیستم دقیقاً بنویسید: INSTALL LOCAL'
if ($confirmation -cne 'INSTALL LOCAL') {
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    throw 'تأیید مطابق نبود؛ تغییری اعمال نشد.'
}

try {
    $body = ConvertTo-Json -InputObject @{ ips = @($LocalIp); provision = $true } -Compress
    $issued = Invoke-RestMethod -Uri $apiEndpoint -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 30
    $issuedDevices = @($issued.devices)
    if ($issued.provisioned -ne $true -or $issuedDevices.Count -ne 1 -or [string]$issuedDevices[0].token -notmatch '^[a-fA-F0-9]{64}$') {
        throw 'پاسخ Issabel کلید دستگاه را تأیید نکرد.'
    }
    if ([string]$issuedDevices[0].extension -ne [string]$device.extension -or [string]$issuedDevices[0].computer_name -ne [string]$device.computer_name) {
        throw 'تخصیص کامپیوتر هنگام صدور کلید تغییر کرد؛ نصب متوقف شد.'
    }
    $deviceToken = [string]$issuedDevices[0].token
} catch {
    $secureKey.Dispose()
    $deploymentKey = $null
    $headers = $null
    throw "صدور کلید دستگاه از Issabel ناموفق بود. $($_.Exception.Message)"
}

$secureKey.Dispose()
$secureKey = $null
$deploymentKey = $null
$headers = $null
$issued = $null
$issuedDevices = $null

$installRoot = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)) 'Farzin\CallPopup'
$installDirectory = Join-Path $installRoot '2.4.0'
$settingsDirectory = Join-Path $env:ProgramData 'Farzin\CallPopup'
$settingsPath = Join-Path $settingsDirectory 'config.json'
$installedExe = Join-Path $installDirectory 'CallPopup.exe'
$serviceName = 'FarzinCallPopupService'

$existingService = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($existingService -and $existingService.Status -ne 'Stopped') {
    Stop-Service -Name $serviceName -Force -ErrorAction Stop
}

$sessionId = (Get-Process -Id $PID).SessionId
Get-Process -Name 'CallPopup' -ErrorAction SilentlyContinue |
    Where-Object { $_.SessionId -eq $sessionId } |
    Stop-Process -Force -ErrorAction SilentlyContinue

New-Item -ItemType Directory -Force -Path $installDirectory, $settingsDirectory | Out-Null
Copy-Item -LiteralPath $ExePath -Destination $installedExe -Force
$exeConfig = $ExePath + '.config'
if (Test-Path -LiteralPath $exeConfig -PathType Leaf) { Copy-Item -LiteralPath $exeConfig -Destination ($installedExe + '.config') -Force }

Add-Type -AssemblyName System.Security
$clearToken = [Text.Encoding]::UTF8.GetBytes($deviceToken)
try {
    $protectedToken = [Security.Cryptography.ProtectedData]::Protect(
        $clearToken,
        [Text.Encoding]::UTF8.GetBytes('Farzin.CallPopup.Settings.v2'),
        [Security.Cryptography.DataProtectionScope]::LocalMachine
    )
}
finally { [Array]::Clear($clearToken, 0, $clearToken.Length) }
$deviceToken = $null

$settings = [ordered]@{
    apiBaseUrl = $uri.AbsoluteUri.TrimEnd('/') + '/'
    extension = [string]$device.extension
    deviceTokenProtected = [Convert]::ToBase64String($protectedToken)
    startWithWindows = 'true'
    machineManaged = 'true'
}
$tempPath = $settingsPath + '.tmp'
$utf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false
[IO.File]::WriteAllText($tempPath, (ConvertTo-Json -InputObject $settings -Compress), $utf8)
Move-Item -LiteralPath $tempPath -Destination $settingsPath -Force

$aclArgs = @($settingsDirectory, '/grant', '*S-1-5-32-545:(OI)(CI)RX', '/T', '/C')
& icacls.exe @aclArgs | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'تنظیم دسترسی پوشهٔ تنظیمات ProgramData ناموفق بود.' }

$runKey = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
New-Item -Path $runKey -Force | Out-Null
New-ItemProperty -Path $runKey -Name 'FarzinCallPopup' -PropertyType String -Value ('"' + $installedExe + '"') -Force | Out-Null
$legacyRunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
Remove-ItemProperty -Path $legacyRunKey -Name 'FarzinCallPopup' -ErrorAction SilentlyContinue

$sc = Join-Path $env:SystemRoot 'System32\sc.exe'
$serviceBinaryPath = '"' + $installedExe + '" --service'
$existingService = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($existingService) {
    if ($existingService.Status -ne 'Stopped') { Stop-Service -Name $serviceName -Force -ErrorAction Stop }
    $existingService.Close()
    $existingService = $null
    & $sc delete $serviceName
    if ($LASTEXITCODE -ne 0) { throw "حذف سرویس قبلی ناموفق بود؛ sc.exe=$LASTEXITCODE" }
    $removed = $false
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        $stillThere = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if (-not $stillThere) { $removed = $true; break }
        $stillThere.Close()
        $stillThere = $null
        Start-Sleep -Seconds 1
    }
    if (-not $removed) { throw 'سرویس قبلی هنوز در Service Control Manager حذف نشده است.' }
}
New-Service -Name $serviceName -BinaryPathName $serviceBinaryPath -DisplayName 'Farzin Call Popup Service' -StartupType Automatic -ErrorAction Stop | Out-Null
$scArgs = @('description', $serviceName, 'Reports Call Popup health to Issabel and monitors the interactive tray app.')
& $sc @scArgs
if ($LASTEXITCODE -ne 0) { throw "تنظیم توضیحات سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
$scArgs = @('failure', $serviceName, 'reset=', '86400', 'actions=', 'restart/60000/restart/60000/restart/60000')
& $sc @scArgs
if ($LASTEXITCODE -ne 0) { throw "تنظیم بازیابی خودکار سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
$scArgs = @('failureflag', $serviceName, '1')
& $sc @scArgs
if ($LASTEXITCODE -ne 0) { throw "فعال‌کردن بازیابی خودکار سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
Start-Service -Name $serviceName -ErrorAction Stop
if ((Get-Service -Name $serviceName).Status -ne 'Running') { throw 'سرویس Call Popup بعد از نصب Running نشد.' }

$sessionId = (Get-Process -Id $PID).SessionId
Get-Process -Name 'CallPopup' -ErrorAction SilentlyContinue |
    Where-Object { $_.SessionId -eq $sessionId -and $_.Id -ne $PID } |
    Stop-Process -Force -ErrorAction SilentlyContinue
Start-Process -FilePath $installedExe

Write-Host ('نصب محلی برای داخلی {0} روی {1} کامل شد؛ سرویس وضعیت را گزارش می‌کند و برنامهٔ پنجره‌ای در نشست کاربر اجرا شد.' -f $device.extension, $env:COMPUTERNAME) -ForegroundColor Green

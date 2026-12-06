[CmdletBinding()]
param(
    # Reserved documentation address; pass the actual Issabel API URL when running this script.
    [string]$ApiBaseUrl = 'https://198.51.100.44/modules/call_popup/api/',

    # Reserved TEST-NET example range; override with the intended device range.
    [string]$StartIp = '203.0.113.100',
    [string]$EndIp = '203.0.113.160',
    [string]$WinRMUser = 'Administrator',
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

function Get-IPv4Range {
    param([string]$First, [string]$Last)
    $firstAddress = [Net.IPAddress]::Parse($First)
    $lastAddress = [Net.IPAddress]::Parse($Last)
    $firstBytes = $firstAddress.GetAddressBytes()
    $lastBytes = $lastAddress.GetAddressBytes()
    if ($firstBytes.Length -ne 4 -or $lastBytes.Length -ne 4) {
        throw 'بازه باید IPv4 باشد.'
    }
    for ($i = 0; $i -lt 3; $i++) {
        if ($firstBytes[$i] -ne $lastBytes[$i]) { throw 'آغاز و پایان باید در یک شبکهٔ /24 باشند.' }
    }
    if ($lastBytes[3] -lt $firstBytes[3]) { throw 'IP پایانی باید بعد از IP آغاز باشد.' }
    if (($lastBytes[3] - $firstBytes[3]) -gt 127) { throw 'بازه بیش از ۱۲۸ IP است؛ آن را به چند اجرای محدود تقسیم کنید.' }
    $prefix = '{0}.{1}.{2}' -f $firstBytes[0], $firstBytes[1], $firstBytes[2]
    $result = @()
    for ($octet = [int]$firstBytes[3]; $octet -le [int]$lastBytes[3]; $octet++) {
        $result += ('{0}.{1}' -f $prefix, $octet)
    }
    return ,$result
}

if ($env:OS -ne 'Windows_NT') { throw 'این اسکریپت باید از Windows PowerShell اجرا شود.' }
$uri = $null
if (-not [Uri]::TryCreate($ApiBaseUrl, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https') {
    throw 'آدرس API باید HTTPS معتبر باشد؛ نمونهٔ مستنداتی: https://198.51.100.44/modules/call_popup/api/ . آدرس واقعی Issabel را وارد کنید.'
}
$apiEndpoint = $uri.AbsoluteUri.TrimEnd('/') + '/deployment-export.php'
$targetIps = Get-IPv4Range -First $StartIp -Last $EndIp
$targetIpSet = @{}
foreach ($ip in $targetIps) { $targetIpSet[$ip] = $true }

if ([string]::IsNullOrWhiteSpace($ExePath)) {
    $ExePath = Join-Path $PSScriptRoot '..\client\CallPopup\dist\CallPopup.exe'
}
$ExePath = [IO.Path]::GetFullPath($ExePath)
if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
    throw "فایل CallPopup.exe پیدا نشد: $ExePath`nابتدا در پوشهٔ client\CallPopup دستور .\build-windows.ps1 را اجرا کنید."
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$secureDeploymentKey = Read-Host 'کلید استقرار را از پنل Issabel وارد کنید' -AsSecureString
$deploymentKey = ConvertTo-PlainText $secureDeploymentKey
$response = $null
try {
    $body = ConvertTo-Json -InputObject @{ ips = $targetIps; provision = $false } -Compress
    $headers = @{ Authorization = 'Bearer ' + $deploymentKey }
    $response = Invoke-RestMethod -Uri $apiEndpoint -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 30
}
catch {
    $deploymentKey = $null
    $headers = $null
    $secureDeploymentKey.Dispose()
    throw "گرفتن فهرست مجاز از Issabel ناموفق بود. HTTPS، آدرس API و کلید استقرار را بررسی کنید. $($_.Exception.Message)"
}

$devices = @($response.devices)
if ($devices.Count -eq 0) {
    $deploymentKey = $null
    $headers = $null
    $secureDeploymentKey.Dispose()
    throw 'در بازهٔ انتخابی، کامپیوتر فعال و ثبت‌شده‌ای در پنل پیدا نشد.'
}

$seenIps = @{}
$targets = @()
foreach ($device in $devices) {
    $ip = [string]$device.ip_address
    $name = [string]$device.computer_name
    $extension = [string]$device.extension
    if (-not $targetIpSet.ContainsKey($ip) -or $seenIps.ContainsKey($ip)) {
        $deploymentKey = $null
        $headers = $null
        $secureDeploymentKey.Dispose()
        throw 'پاسخ Issabel شامل IP تکراری یا خارج از بازه بود؛ نصب متوقف شد.'
    }
    if ($name -and $name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,62}$') {
        $deploymentKey = $null
        $headers = $null
        $secureDeploymentKey.Dispose()
        throw "نام کامپیوتر در پنل معتبر نیست: $name"
    }
    if (-not $extension -or $extension.Length -gt 64) {
        $deploymentKey = $null
        $headers = $null
        $secureDeploymentKey.Dispose()
        throw "اطلاعات تخصیص برای $ip ناقص است؛ نصب متوقف شد."
    }
    $seenIps[$ip] = $true
    $targets += [pscustomobject]@{
        ComputerName = $(if ($name) { $name } else { $ip })
        PanelName = $name
        IpAddress = $ip
        Extension = $extension
        Token = ''
        Owner = [string]$device.owner_name
    }
}

Write-Host ''
Write-Host ('کامپیوترهای فعال و ثبت‌شده برای نصب: {0}' -f $targets.Count) -ForegroundColor Cyan
$targets | Select-Object ComputerName, IpAddress, Extension, Owner | Format-Table -AutoSize
if (-not $Apply) {
    Write-Host 'این فقط پیش‌نمایش است و تغییری روی کامپیوترها نمی‌دهد.' -ForegroundColor Yellow
    Write-Host 'برای نصب، همین دستور را با پارامتر -Apply دوباره اجرا کنید.'
    $deploymentKey = $null
    $headers = $null
    $secureDeploymentKey.Dispose()
    $response = $null
    return
}

$expectedConfirmation = 'INSTALL ' + $targets.Count
$confirmation = Read-Host "برای اجرای WinRM روی همین فهرست، دقیقاً بنویسید: $expectedConfirmation"
if ($confirmation -cne $expectedConfirmation) {
    $deploymentKey = $null
    $headers = $null
    $secureDeploymentKey.Dispose()
    throw 'تأیید مطابق نبود؛ هیچ کامپیوتری تغییر نکرد.'
}

$credential = Get-Credential -UserName $WinRMUser -Message 'اعتبارنامهٔ WinRM برای کامپیوترهای انتخاب‌شده'
if (-not $credential) {
    $deploymentKey = $null
    $headers = $null
    $secureDeploymentKey.Dispose()
    throw 'اعتبارنامه دریافت نشد؛ هیچ کامپیوتری تغییر نکرد.'
}

try {
    $body = ConvertTo-Json -InputObject @{ ips = $targetIps; provision = $true } -Compress
    $response = Invoke-RestMethod -Uri $apiEndpoint -Method Post -Headers $headers -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 30
    if ($response.provisioned -ne $true) { throw 'پاسخ Issabel صدور کلید را تأیید نکرد.' }
    $keyedDevices = @($response.devices)
    if ($keyedDevices.Count -ne $targets.Count) { throw 'فهرست دستگاه‌ها هنگام صدور کلید تغییر کرد؛ نصب متوقف شد.' }
    $byIp = @{}
    foreach ($device in $keyedDevices) { $byIp[[string]$device.ip_address] = $device }
    foreach ($target in $targets) {
        $device = $byIp[$target.IpAddress]
        if (-not $device -or [string]$device.extension -ne $target.Extension -or [string]$device.computer_name -ne $target.PanelName -or [string]$device.token -notmatch '^[a-fA-F0-9]{64}$') {
            throw "تخصیص IP $($target.IpAddress) هنگام صدور کلید تغییر کرد؛ نصب متوقف شد."
        }
        $target.Token = [string]$device.token
    }
}
catch {
    $deploymentKey = $null
    $headers = $null
    $secureDeploymentKey.Dispose()
    throw "صدور کلید کلاینت از Issabel ناموفق بود. $($_.Exception.Message)"
}
$deploymentKey = $null
$headers = $null
$secureDeploymentKey.Dispose()
$secureDeploymentKey = $null
$response = $null

$installRoot = 'C:\Program Files\Farzin\CallPopup'
$clientVersion = '2.4.0'
$programDirectory = Join-Path $installRoot $clientVersion
$dataRoot = Join-Path $env:ProgramData 'Farzin\CallPopup'
$configPath = Join-Path $dataRoot 'config.json'
$remoteExePath = Join-Path $programDirectory 'CallPopup.exe'
$serviceName = 'FarzinCallPopupService'
$entropyText = 'Farzin.CallPopup.Settings.v2'
$results = @()

foreach ($target in $targets) {
    $session = $null
    try {
        Write-Host ('در حال اتصال: {0} ({1})' -f $target.ComputerName, $target.IpAddress)
        if ($target.PanelName) {
            $resolvedAddresses = @([Net.Dns]::GetHostAddresses($target.PanelName) | Where-Object { $_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork } | ForEach-Object { $_.ToString() })
            if ($resolvedAddresses -notcontains $target.IpAddress) {
                throw "نام $($target.PanelName) در DNS به IP ثبت‌شدهٔ $($target.IpAddress) resolve نمی‌شود؛ مقصد تغییر نکرد."
            }
        }
        $session = New-PSSession -ComputerName $target.ComputerName -Credential $credential -Authentication Negotiate -ErrorAction Stop

        Invoke-Command -Session $session -ScriptBlock {
            param($ServiceName)
            $existingService = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
            if ($existingService -and $existingService.Status -ne 'Stopped') {
                Stop-Service -Name $ServiceName -Force -ErrorAction Stop
            }
        } -ArgumentList $serviceName -ErrorAction Stop

        Invoke-Command -Session $session -ScriptBlock {
            param($ProgramDirectory, $DataDirectory)
            New-Item -ItemType Directory -Force -Path $ProgramDirectory, $DataDirectory | Out-Null
            $acl = Get-Acl -LiteralPath $DataDirectory
            $sid = New-Object Security.Principal.SecurityIdentifier -ArgumentList 'S-1-5-32-545'
            $rights = [Security.AccessControl.FileSystemRights]::ReadAndExecute -bor [Security.AccessControl.FileSystemRights]::Synchronize
            $inheritance = [Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [Security.AccessControl.InheritanceFlags]::ObjectInherit
            $rule = [Security.AccessControl.FileSystemAccessRule]::new($sid, $rights, $inheritance, [Security.AccessControl.PropagationFlags]::None, [Security.AccessControl.AccessControlType]::Allow)
            $acl.SetAccessRule($rule)
            Set-Acl -LiteralPath $DataDirectory -AclObject $acl
        } -ArgumentList $programDirectory, $dataRoot -ErrorAction Stop

        $localExeHash = (Get-FileHash -LiteralPath $ExePath -Algorithm SHA256).Hash
        $remoteExeHash = Invoke-Command -Session $session -ScriptBlock {
            param($Path)
            if (Test-Path -LiteralPath $Path -PathType Leaf) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
            else { '' }
        } -ArgumentList $remoteExePath -ErrorAction Stop
        if ([string]$remoteExeHash -ne $localExeHash) {
            Copy-Item -LiteralPath $ExePath -Destination $remoteExePath -ToSession $session -Force -ErrorAction Stop
        }
        $localExeConfig = $ExePath + '.config'
        if (Test-Path -LiteralPath $localExeConfig -PathType Leaf) {
            Copy-Item -LiteralPath $localExeConfig -Destination ($remoteExePath + '.config') -ToSession $session -Force -ErrorAction Stop
        }

        $clientConfig = ConvertTo-Json -InputObject @{
            apiBaseUrl = $uri.AbsoluteUri.TrimEnd('/') + '/'
            extension = $target.Extension
            deviceToken = $target.Token
            startWithWindows = $true
        } -Compress
        Invoke-Command -Session $session -ScriptBlock {
            param($Json, $ConfigFile, $Entropy, $ProgramFile, $ServiceName)
            $cfg = ConvertFrom-Json -InputObject $Json
            Add-Type -AssemblyName System.Security
            $clear = [Text.Encoding]::UTF8.GetBytes([string]$cfg.deviceToken)
            try {
                $protected = [Security.Cryptography.ProtectedData]::Protect(
                    $clear,
                    [Text.Encoding]::UTF8.GetBytes($Entropy),
                    [Security.Cryptography.DataProtectionScope]::LocalMachine
                )
            }
            finally { [Array]::Clear($clear, 0, $clear.Length) }
            $machineConfig = [ordered]@{
                apiBaseUrl = [string]$cfg.apiBaseUrl
                extension = [string]$cfg.extension
                deviceTokenProtected = [Convert]::ToBase64String($protected)
                startWithWindows = 'true'
                machineManaged = 'true'
            }
            $serialized = ConvertTo-Json -InputObject $machineConfig -Compress
            $utf8 = New-Object System.Text.UTF8Encoding -ArgumentList $false
            [IO.File]::WriteAllText($ConfigFile, $serialized, $utf8)
            $runKey = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
            New-Item -Path $runKey -Force | Out-Null
            New-ItemProperty -Path $runKey -Name 'FarzinCallPopup' -PropertyType String -Value ('"' + $ProgramFile + '"') -Force | Out-Null

            $sc = Join-Path $env:SystemRoot 'System32\sc.exe'
            $binaryPath = '"' + $ProgramFile + '" --service'
            $existingService = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
            if ($existingService) {
                if ($existingService.Status -ne 'Stopped') { Stop-Service -Name $ServiceName -Force -ErrorAction Stop }
                $existingService.Close()
                $existingService = $null
                & $sc delete $ServiceName
                if ($LASTEXITCODE -ne 0) { throw "حذف سرویس قبلی ناموفق بود؛ sc.exe=$LASTEXITCODE" }
                $removed = $false
                for ($attempt = 0; $attempt -lt 20; $attempt++) {
                    $stillThere = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
                    if (-not $stillThere) { $removed = $true; break }
                    $stillThere.Close()
                    $stillThere = $null
                    Start-Sleep -Seconds 1
                }
                if (-not $removed) { throw 'سرویس قبلی هنوز در Service Control Manager حذف نشده است.' }
            }
            New-Service -Name $ServiceName -BinaryPathName $binaryPath -DisplayName 'Farzin Call Popup Service' -StartupType Automatic -ErrorAction Stop | Out-Null
            $scArgs = @('description', $ServiceName, 'Reports Call Popup health to Issabel and monitors the interactive tray app.')
            & $sc @scArgs
            if ($LASTEXITCODE -ne 0) { throw "تنظیم توضیحات سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
            $scArgs = @('failure', $ServiceName, 'reset=', '86400', 'actions=', 'restart/60000/restart/60000/restart/60000')
            & $sc @scArgs
            if ($LASTEXITCODE -ne 0) { throw "تنظیم بازیابی خودکار سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
            $scArgs = @('failureflag', $ServiceName, '1')
            & $sc @scArgs
            if ($LASTEXITCODE -ne 0) { throw "فعال‌کردن بازیابی خودکار سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
            Start-Service -Name $ServiceName -ErrorAction Stop
            $runningService = Get-Service -Name $ServiceName
            if ($runningService.Status -ne 'Running') { throw 'سرویس Call Popup بعد از نصب Running نشد.' }
        } -ArgumentList $clientConfig, $configPath, $entropyText, $remoteExePath, $serviceName -ErrorAction Stop

        $results += [pscustomobject]@{ ComputerName = $target.ComputerName; IpAddress = $target.IpAddress; Extension = $target.Extension; Status = 'Installed'; Detail = 'سرویس اجرا شد؛ برنامه در ورود کاربر اجرا می‌شود' }
        Write-Host ('آماده شد: {0} / داخلی {1}' -f $target.ComputerName, $target.Extension) -ForegroundColor Green
    }
    catch {
        $results += [pscustomobject]@{ ComputerName = $target.ComputerName; IpAddress = $target.IpAddress; Extension = $target.Extension; Status = 'Failed'; Detail = $_.Exception.Message }
        Write-Warning ('نصب روی {0} انجام نشد: {1}' -f $target.ComputerName, $_.Exception.Message)
    }
    finally {
        if ($session) { Remove-PSSession -Session $session -ErrorAction SilentlyContinue }
        $target.Token = ''
    }
}

$deploymentKey = $null
$response = $null
Write-Host ''
$results | Format-Table -AutoSize
$installedCount = @($results | Where-Object { $_.Status -eq 'Installed' }).Count
$failedCount = @($results | Where-Object { $_.Status -eq 'Failed' }).Count
if ($installedCount -eq 0) {
    Write-Warning 'هیچ کامپیوتری نصب نشد؛ فقط ردیف‌های Installed نشان‌دهندهٔ نصب موفق هستند.'
    throw 'نصب روی هیچ‌یک از مقصدها موفق نشد.'
}
if ($failedCount -gt 0) {
    Write-Warning ("نصب روی {0} کامپیوتر موفق شد و {1} مورد ناموفق ماند." -f $installedCount, $failedCount)
}
Write-Host ("نصب روی {0} کامپیوتر انجام شد. سرویس فوراً شروع می‌شود و وضعیت را گزارش می‌دهد؛ پنجرهٔ تماس پس از ورود کاربر در برنامهٔ دسکتاپ نمایش داده می‌شود." -f $installedCount) -ForegroundColor Cyan

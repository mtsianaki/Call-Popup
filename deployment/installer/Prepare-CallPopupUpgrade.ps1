$ErrorActionPreference = 'Stop'
$serviceName = 'FarzinCallPopupService'

$service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($service) {
    if ($service.Status -ne 'Stopped') {
        Stop-Service -Name $serviceName -Force -ErrorAction Stop
        $service = Get-Service -Name $serviceName -ErrorAction Stop
        $service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds(30))
    }
    $service.Close()
}

Get-Process -Name 'CallPopup' -ErrorAction SilentlyContinue |
    Where-Object { $_.SessionId -gt 0 } |
    Stop-Process -Force -ErrorAction SilentlyContinue

Write-Output 'Call Popup is ready for installation.'

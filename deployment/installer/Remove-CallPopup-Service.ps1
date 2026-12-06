$ErrorActionPreference = 'Stop'
$serviceName = 'FarzinCallPopupService'
$dataRoot = Join-Path $env:ProgramData 'Farzin\CallPopup'

try {
    $service = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
    if ($service) {
        if ($service.Status -ne 'Stopped') {
            Stop-Service -Name $serviceName -Force -ErrorAction Stop
            $service = Get-Service -Name $serviceName -ErrorAction Stop
            $service.WaitForStatus([System.ServiceProcess.ServiceControllerStatus]::Stopped, [TimeSpan]::FromSeconds(30))
        }
        $service.Close()
        & (Join-Path $env:SystemRoot 'System32\sc.exe') delete $serviceName | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "حذف سرویس ناموفق بود؛ sc.exe=$LASTEXITCODE" }
        for ($attempt = 0; $attempt -lt 30; $attempt++) {
            $stillThere = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
            if (-not $stillThere) { break }
            $stillThere.Close()
            Start-Sleep -Seconds 1
        }
    }

    Get-Process -Name 'CallPopup' -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -gt 0 } |
        Stop-Process -Force -ErrorAction SilentlyContinue

    Remove-ItemProperty -Path 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'FarzinCallPopup' -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $dataRoot -Recurse -Force -ErrorAction SilentlyContinue
}
catch {
    Write-Error $_
    exit 1
}


# Reset-Bluetooth.ps1
# Remove Qualcomm Bluetooth adapter and reboot

#Requires -RunAsAdministrator

$ErrorActionPreference = 'Stop'

$adapter = @(
    Get-PnpDevice -Class Bluetooth |
        Where-Object FriendlyName -eq 'Qualcomm WCN685x Bluetooth Adapter'
)

if ($adapter.Count -ne 1) {
    throw "Expected one Qualcomm Bluetooth adapter, found $($adapter.Count)."
}

$id = $adapter[0].InstanceId

Write-Host "Removing $($adapter[0].FriendlyName)..."

pnputil.exe /remove-device "$id"

if ($LASTEXITCODE -ne 0) {
    throw "Bluetooth adapter removal failed."
}

Write-Host "Bluetooth adapter removed."
#Restart-Computer
$answer = Read-Host "I am waiting..."

Write-Host "Rediscovering Bluetooth hardware..."

Start-Sleep -Seconds 3

pnputil.exe /scan-devices

if ($LASTEXITCODE -ne 0) {
    throw "Bluetooth hardware scan failed."
}

Start-Sleep -Seconds 3

$adapter = Get-PnpDevice -Class Bluetooth |
    Where-Object FriendlyName -eq 'Qualcomm WCN685x Bluetooth Adapter'

if (-not $adapter -or $adapter.Status -ne 'OK') {
    Write-Warning "Bluetooth adapter not fully restored. Reboot may be required."
} else {
    Write-Host "Bluetooth adapter restored successfully."
}

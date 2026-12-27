[CmdletBinding()]
param()

$ErrorActionPreference = "Continue"

function Write-Section {
    param([string]$Title)
    Write-Host ""
    Write-Host "=== $Title ==="
}

function Get-DeviceFamily {
    param([string]$DeviceId)
    if ($DeviceId -match 'DEV_([0-9A-Fa-f]{4})') {
        $value = [Convert]::ToInt32($Matches[1], 16)
        if ($value -ge 0x1e02 -and $value -le 0x1f80) { return "tu10x / RTX 20" }
        if (($value -ge 0x1f81 -and $value -le 0x1fff) -or ($value -ge 0x2182 -and $value -le 0x21d1)) { return "tu11x / GTX 16 experimental" }
        if (($value -ge 0x2200 -and $value -le 0x23ff) -or ($value -ge 0x2400 -and $value -le 0x25ff)) { return "ga102 / RTX 30" }
        if ($value -ge 0x2600 -and $value -le 0x28ff) { return "ad102 / RTX 40" }
    }
    return "unsupported-or-unknown"
}

Write-Section "System"
try {
    $os = Get-CimInstance Win32_OperatingSystem
    Write-Host ("OS: {0} ({1})" -f $os.Caption, $os.Version)
} catch { Write-Warning "Could not read OS information: $($_.Exception.Message)" }

$firmwareMode = "Unknown"
try {
    if ($env:SystemDrive) {
        $firmwareMode = (Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control" -Name PEFirmwareType -ErrorAction Stop).PEFirmwareType
        if ($firmwareMode -eq 2) { $firmwareMode = "UEFI" } elseif ($firmwareMode -eq 1) { $firmwareMode = "Legacy BIOS" }
    }
} catch { }
Write-Host "Firmware mode: $firmwareMode"

try {
    $secureBoot = Confirm-SecureBootUEFI
    Write-Host "Secure Boot: $secureBoot"
    if ($secureBoot) {
        Write-Warning "Stable default route needs Secure Boot OFF or an upstream-signed MOK+shim setup."
    }
} catch {
    Write-Host "Secure Boot: unavailable (legacy firmware or cmdlet not supported)"
}

Write-Section "Displays and NVIDIA PCI IDs"
$pnpDisplays = @()
try {
    $pnpDisplays = Get-PnpDevice -Class Display -PresentOnly -ErrorAction Stop
    foreach ($gpu in $pnpDisplays) {
        $family = Get-DeviceFamily -DeviceId $gpu.InstanceId
        $status = $gpu.Status
        Write-Host ("{0} | {1} | {2} | class={3}" -f $gpu.FriendlyName, $gpu.InstanceId, $status, $family)
    }
} catch {
    Write-Warning "Get-PnpDevice failed: $($_.Exception.Message)"
    try {
        Get-CimInstance Win32_VideoController | ForEach-Object {
            Write-Host ("{0} | PNPDeviceID={1}" -f $_.Name, $_.PNPDeviceID)
        }
    } catch { Write-Warning "Could not enumerate video controllers." }
}

Write-Section "nvidia-smi"
$smi = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
if ($null -eq $smi) {
    Write-Warning "nvidia-smi.exe not found in PATH."
} else {
    & $smi.Source "--query-gpu=index,name,pci.bus_id,driver_version,memory.total" "--format=csv,noheader"
    Write-Host ""
    & $smi.Source "-L"
}

Write-Section "BitLocker"
try {
    Get-BitLockerVolume | ForEach-Object {
        Write-Host ("{0} | Protection={1} | Status={2} | Encryption={3}" -f $_.MountPoint, $_.ProtectionStatus, $_.VolumeStatus, $_.EncryptionPercentage)
    }
} catch {
    Write-Warning "BitLocker status unavailable (often requires Administrator): $($_.Exception.Message)"
    Write-Host "Check Settings > Privacy & security > Device encryption, or run manage-bde -status from an elevated shell."
}

Write-Section "Removable / FAT32 candidates"
try {
    $volumes = Get-Volume | Where-Object {
        ($_.DriveType -eq "Removable" -or $_.FileSystemType -eq "FAT32") -and $_.DriveLetter
    }
    if ($null -eq $volumes) {
        Write-Host "No removable or FAT32 volumes found."
    } else {
        $volumes | Sort-Object DriveLetter | ForEach-Object {
            $sizeGb = [math]::Round($_.Size / 1GB, 2)
            $freeGb = [math]::Round($_.SizeRemaining / 1GB, 2)
            Write-Host ("{0}: | Label='{1}' | FS={2} | DriveType={3} | Size={4} GiB | Free={5} GiB" -f $_.DriveLetter, $_.FileSystemLabel, $_.FileSystemType, $_.DriveType, $sizeGb, $freeGb)
        }
    }
} catch { Write-Warning "Could not enumerate volumes: $($_.Exception.Message)" }

Write-Section "USB disks (read-only inventory)"
try {
    Get-Disk | Where-Object { $_.BusType -eq "USB" } | ForEach-Object {
        Write-Host ("Disk {0} | {1} | {2} | {3} GiB | Health={4}" -f $_.Number, $_.FriendlyName, $_.PartitionStyle, [math]::Round($_.Size / 1GB, 2), $_.HealthStatus)
    }
} catch { Write-Warning "Could not enumerate USB disks: $($_.Exception.Message)" }

Write-Section "Result"
Write-Host "This script is read-only. Identify the exact target GPU family and USB root before writing anything."
Write-Host "For a multi-GPU machine, confirm the target BDF and create tx-select-bdf.txt on the USB root."

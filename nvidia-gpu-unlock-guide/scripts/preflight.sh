#!/usr/bin/env bash
set -u

section() {
    printf '\n=== %s ===\n' "$1"
}

section "System"
uname -a
if [[ -d /sys/firmware/efi ]]; then
    printf 'Firmware: UEFI\n'
else
    printf 'Firmware: Legacy or EFI sysfs unavailable\n'
fi
if command -v mokutil >/dev/null 2>&1; then
    mokutil --sb-state 2>&1 || true
else
    printf 'Secure Boot: mokutil not installed\n'
fi

section "GPUs"
if command -v lspci >/dev/null 2>&1; then
    lspci -Dnn | grep -Ei 'VGA|3D|Display' || true
else
    printf 'lspci not installed\n'
fi

section "nvidia-smi"
if command -v nvidia-smi >/dev/null 2>&1; then
    nvidia-smi --query-gpu=index,name,pci.bus_id,driver_version,memory.total --format=csv,noheader 2>&1 || true
    nvidia-smi -L 2>&1 || true
else
    printf 'nvidia-smi not found\n'
fi

section "Block devices"
if command -v lsblk >/dev/null 2>&1; then
    lsblk -o NAME,TRAN,FSTYPE,LABEL,SIZE,MOUNTPOINTS 2>&1 || lsblk -o NAME,TRAN,FSTYPE,LABEL,SIZE,MOUNTPOINT
else
    printf 'lsblk not installed\n'
fi

section "Result"
printf 'Read-only inventory complete. Confirm the exact BDF and FAT32 mount point before writing.\n'

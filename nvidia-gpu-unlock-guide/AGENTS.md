# Agent Runbook: NVIDIA Tensor Unlock

## Mission

Help the user deploy the official `physicsdolphin/nv-uefi-unlocker` **v2.2.1** to an RTX 20/30/40-class target, or prepare an exact USB handoff. This repository is a deployment guide, not a request to modify firmware or reimplement the unlock.

Read this file first. Keep the user's goal narrow: one verified USB, one supported target GPU, one boot transaction, then read-back and A/B verification.

## Non-negotiable boundaries

- Use stable **v2.2.1** only (`e19a254b70998c98d35cbddf0cd87eaa5d7dbf82`). Do not pull `main`, release candidates, forks, or unofficial builds.
- Do not add experimental `tpc_unlock`, ReBAR, ACPI patch, power-limit changes, nvoc, extreme undervolt/overclock, or auto-run markers.
- Never flash VBIOS, write the system ESP, change NVRAM `BootOrder`, create a resident boot menu entry, or format/repartition a disk.
- Never guess a USB drive letter, mount point, GPU BDF, or target family. If two facts cannot be resolved unambiguously, stop and ask.
- Copying files to a USB volume changes that volume. List the exact volume and ask for confirmation before writing. Back up an existing `EFI/BOOT/BOOTX64.EFI`.
- Media preparation is the only autonomous write scope. The physical reboot, one-time boot-menu selection, and pressing Space/Enter for GPU execution are explicit user actions.
- After a STOP, fault, stuck black screen, or driver exception: do not retry in the same boot session. Tell the user to fully power off, remove the USB, boot the stock OS, and preserve `loader.log`.
- Never call an unlock successful from a generic "green" message. Require family-specific read-back plus `ssdiag` and a same-workload before/after comparison where feasible.

## Step 1: discover, read-only

Windows:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\preflight.ps1
```

Linux:

```bash
bash ./scripts/preflight.sh
```

Record:

- OS and firmware mode; Secure Boot state.
- GPU model, PCI `vendor:device`, BDF, driver, vBIOS, display mode.
- BitLocker status on every Windows fixed volume.
- Candidate FAT32 USB volume and free space; never infer a device from size alone.
- Multi-GPU topology and which GPU the user intends to unlock.

Useful manual Windows commands:

```powershell
nvidia-smi --query-gpu=index,name,pci.bus_id,driver_version,memory.total --format=csv
```

If the command above is unsupported on the installed driver, use `nvidia-smi -L`, `Get-PnpDevice -Class Display`, and `Get-CimInstance Win32_VideoController` instead.

## Step 2: decide compatibility

Map only from PCI device ID / architecture:

| Target | PCI device ID family | Maker family |
| --- | --- | --- |
| RTX 20 / Turing | `0x1e02..=0x1f80` | `tu10x` / `20` |
| RTX 30 / Ampere GA10x | `0x2200..=0x23ff` or `0x2400..=0x25ff` | `ga102` / `30` |
| RTX 40 / Ada | `0x2600..=0x28ff` | `ad102` / `40` |
| GTX 16 / TU116/117 | `0x1f81..=0x1fff`, `0x2182..=0x21d1` | `tu11x` / `16`; experimental and no Tensor Core |

Stop and report unsupported for Pascal or older, GA100/A100/A30, Hopper, Blackwell/RTX 50, or unknown IDs. Do not infer from marketing model names alone.

Mixed-generation multi-GPU target: build the exact comma list, for example `-Family 30,40`, or let the maker auto-detect only when it runs on the target machine. For one selected card, create USB-root `tx-select-bdf.txt` containing its exact BDF.

## Step 3: obtain the pinned release

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\download-release.ps1
```

```bash
bash ./scripts/download-release.sh
```

Expected verified SHA-256:

- `nv-uefi-unlocker-v2.2.1.zip`: `581fb4106a884c38f5a3b5049dab4aef88f32c3c396c35744068806eac19584e`
- `ssdiag-x86_64-windows-0.8.24.exe`: `38efa4da231ebbd38c39fd0c4a79857f1b1a3b18f0484a58ec39ddb69ccd32de`
- `SHA256SUMS.2.2.1`: `3aa96f932867246db34514f9fa5e9701c8d15208d7dfdd4d6b1e7ae53a459205`

If a download, signature-independent hash check, or upstream pinned firmware download fails, stop. Do not substitute a different version or disable verification.

## Step 4: build USB-root assets on the target

From the extracted official `release` directory:

```powershell
.\make-usbroot.ps1 -NoInstallPrompt -NoMarkerPrompt
```

Only use an explicit family when this is a cross-machine build or the target has multiple generations:

```powershell
.\make-usbroot.ps1 -Family 40 -NoInstallPrompt -NoMarkerPrompt
```

For RTX 20, run the release's `.\enable-turing-unlock.ps1` from an Administrator PowerShell on the target, then perform a real **Restart** before making the stick. This enables GSP mode, which the v2.2.1 maker treats as the safe Turing path. Confirm `EnableGpuFirmware=1` and a non-N/A GSP firmware version in `nvidia-smi -q`. Do not substitute a hibernate resume for that restart.

The output is `usbroot/`. It contains `EFI/BOOT/BOOTX64.EFI` plus flat family assets such as `v67-ad102-four-plm.bin` or `v67-ga102-four-plm.bin`. Do not copy `usbroot` itself as a subfolder.

## Step 5: stage the identified FAT32 USB

1. Print the exact volume path, label, size, bus type, and free space to the user.
2. Ask the user to confirm that volume. If they have already explicitly confirmed the exact root in the current request, proceed; otherwise wait.
3. Back up existing `EFI\BOOT\BOOTX64.EFI` outside the USB root.
4. Copy the **contents** of `usbroot\` to the USB root. Preserve unrelated user files.
5. Verify the USB root has `EFI\BOOT\BOOTX64.EFI` and every `*.bin` listed by the maker's final `expected` list. A stick with `\usbroot\EFI\...` is wrong and must not be booted.
6. Do not enable `i_know_what_i_am_doing`, `AutoRun`, or unattended mode.

## Step 6: hand off to the human

Return a compact handoff packet:

- Target GPU, PCI ID, BDF, family, OS, Secure Boot, BitLocker state.
- Release tag/commit and hash verification result.
- Exact USB root written and backup path for the old EFI.
- Steps requiring the user: suspend BitLocker / keep recovery key; disable Secure Boot if required; fully shut down; boot UEFI USB via the one-time menu.
- Confirmation screen: press **Space or Enter within 30 seconds**. Any other key or timeout aborts without starting the GPU transaction.
- Expected transient behavior: screen can freeze or go black during detach/reconnect.
- After OS handoff: copy `loader.log` off the stick before reusing it.
- Windows verification:

  ```powershell
  .\ssdiag-x86_64-windows-0.8.24.exe --inventory
  .\ssdiag-x86_64-windows-0.8.24.exe
  ```

  Look for family verdict `UNLOCKED`, live selector read-back (`SS0=0x88888888`, low nibble of `SS1` is `8`), and intact canary where applicable.
- Linux verification uses `sudo python3 tools/diag-unlock.py --bdf <BDF>` from the pinned upstream source checkout. Keep the first inspection read-only.
- Performance check: same workload, tensor shape, precision, power limit, clocks policy, and warm-up before/after. Include an FP32 or bandwidth control so noise is visible.
- State clearly that the unlock is volatile: power-off clears it and replay is required on the next cold boot.

## Recovery branch

If the loader reports STOP, a fault, selector read-back fails, the display remains stuck, or the driver errors:

1. Do not retry in the same session.
2. Fully power off and wait; on laptops use the vendor EC reset procedure if documented.
3. Remove the USB and boot the original OS entry.
4. Preserve `loader.log`; report target ID, family, exact stage, and `ssdiag` output.
5. If the device remains abnormal after another full power cycle, use DDU and reinstall the NVIDIA driver. The volatile state is cleared by power-off; do not describe the event as permanent hardware damage without evidence.

## Final response format

Report separately:

1. Target identity and compatibility decision.
2. Release provenance and hash result.
3. Media prepared, exact volume, and files verified.
4. User actions still required.
5. EFI evidence, OS evidence, and performance evidence (mark each as not yet available if media only was prepared).
6. Open risks or unresolved issues.

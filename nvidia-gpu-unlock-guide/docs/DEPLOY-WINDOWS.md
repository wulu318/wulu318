# Windows 稳定版部署步骤

本流程固定使用 `v2.2.1`。请先在目标电脑上执行，不要从来源不明的网盘包或改版 U 盘开始。

## 1. 只读检查

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\preflight.ps1
```

确认四项：

1. GPU 是 RTX 20/30/40 的对应 PCI 范围；记录 BDF。
2. 固件是 UEFI；记录 Secure Boot 是否开启。
3. 系统盘 BitLocker 状态；暂停保护或保存 48 位恢复密钥。
4. 可用的 FAT32 U 盘盘符。

## 2. 下载并核对固定版本

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\download-release.ps1
```

脚本会下载上游 `v2.2.1` 发布包、校验 SHA-256，然后解压到 `vendor\nv-uefi-unlocker-v2.2.1\release`。发布包本身不包含 NVIDIA 固件；首次制作 U 盘需联网，由上游工具下载并校验固定输入。

## 3. 生成 U 盘内容

```powershell
cd .\vendor\nv-uefi-unlocker-v2.2.1\release
.\make-usbroot.ps1 -NoInstallPrompt -NoMarkerPrompt
```

脚本在当前机检测 GPU 家族并写入同目录 `usbroot\`。`-NoInstallPrompt` 跳过向内置盘的一键安装；`-NoMarkerPrompt` 跳过自动运行等附加选项，保留默认的人工确认。混装多代显卡时，它应生成多个家族资产。只有跨机器制盘或自动检测不适用时，才显式指定：

```powershell
.\make-usbroot.ps1 -Family 40 -NoInstallPrompt -NoMarkerPrompt
.\make-usbroot.ps1 -Family 30 -NoInstallPrompt -NoMarkerPrompt
.\make-usbroot.ps1 -Family 20 -NoInstallPrompt -NoMarkerPrompt
```

如果是 20、30 两代混装，应写 `-Family 30,20`；只写一个家族会让另一张卡被跳过。

RTX 20 系建议在制盘前，以管理员 PowerShell 运行解压目录里的 `.\enable-turing-unlock.ps1`，随后真正重启一次，让 NVIDIA 驱动进入 GSP 模式。`-NoInstallPrompt` 不会改永久启动顺序。

## 4. 写入 FAT32 U 盘

1. 备份 U 盘现有内容，尤其是旧 `EFI\BOOT\BOOTX64.EFI`。
2. 把 `usbroot\` **内部**的文件直接复制到 U 盘根目录。
3. 正确形态：

   ```text
   U:\
   ├── EFI\BOOT\BOOTX64.EFI
   ├── booter_load_ad102.bin
   ├── fwimage_ad102.bin
   ├── fwsignature_ad102.bin
   ├── gsp_boot_ad102.bin
   ├── gsp_boot_desc_ad102.bin
   ├── scrubber_ad10x.bin
   └── v67-ad102-four-plm.bin
   ```

   实际家族文件名可能是 `ad102`、`ga102`、`tu10x` 或 `tu11x`；以 maker 输出为准。

4. 多卡机器只解锁一张卡时，在 U 盘根目录新建 `tx-select-bdf.txt`，只写目标卡的 BDF，例如 `01:00.0`，然后保存为普通 UTF-8/ASCII 文本。
5. 不要把 `usbroot` 文件夹本身复制成 `U:\usbroot\`。

## 5. 固件设置与冷启动

- 若 BitLocker 开启：可先执行一次挂起的保护暂停，并保留恢复密钥。
- 普通路线需要在 BIOS 临时关闭 Secure Boot。若必须保持开启，请只按上游的 MOK + shim 自签名流程，不要混用旧签名文件。
- 笔记本优先使用独显直连/关闭混合输出的 BIOS 模式；如果型号没有 MUX，仍可尝试，但系统内可能更早回锁。
- 通过 Windows“关机”完全关机，等 5-10 秒，插上 U 盘再开机；为避免快速启动干扰，建议在 Windows 选择“重启”后立即进一次性启动菜单，或执行完全关机。

## 6. 启动与确认

1. 按一次性启动菜单键，选择 U 盘对应的 UEFI 项。
2. 看到 `nv-uefi-unlocker v2.2.1` 画面后，在 30 秒内按 **空格或 Enter**。
3. 其他键或超时会中止并回到原引导程序，不会开始 GPU 事务。
4. 事务中可能黑屏、花屏、分辨率改变或短暂停住；只要机器仍在运行，先等待自动交接。
5. 成功后自动链回 Windows。若一闪回到原菜单且 U 盘根目录没有 `loader.log`，通常是路径不对或 Secure Boot 仍拦截；不要反复尝试。

## 7. 验证

先保留 U 盘根目录的 `loader.log`，再在 Windows 运行：

```powershell
.\vendor\nv-uefi-unlocker-v2.2.1\ssdiag-x86_64-windows-0.8.24.exe --inventory
.\vendor\nv-uefi-unlocker-v2.2.1\ssdiag-x86_64-windows-0.8.24.exe
```

不要把“日志最后一行是 FINAL”当成唯一判据。应同时确认：

- Ada：marker / HALT / PLM / 选择器与 FLR 后读回。
- Ampere GA10x：PLM 翻转、选择器和交握读回。
- Turing：`FEAT` 区选择器、canary / PLM 语义按 Turing 规则解读；不要套用 Ada 的 HALT 判据。
- `ssdiag` 家族结论为 `UNLOCKED`，选择器值处于满速状态。
- 相同工作负载的前后吞吐有合理提升，FP32 或带宽对照没有同步翻倍。

## 8. 退出与回锁

- 断电后解锁状态清除，这是设计行为，不是安装失败。
- 下次冷启动仍需从同一 U 盘 UEFI 项进入并确认。
- 用完后不要把该 U 盘当作默认启动项；关闭 Secure Boot 的机器记得恢复原设置。
- 若 Windows 进入后显示 `NOT_UNLOCKED`，先看 `ssdiag` 的电源/RTD3 信息与 `loader.log`，再读 [`FAQ-AND-RECOVERY.md`](FAQ-AND-RECOVERY.md)。

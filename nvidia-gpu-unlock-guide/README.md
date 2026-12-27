# NVIDIA RTX 20/30/40 Tensor Unlock Guide

> 非官方中文整理与 agent 执行手册。上游项目：[physicsdolphin/nv-uefi-unlocker](https://github.com/physicsdolphin/nv-uefi-unlocker)。
> 资料快照：2026-12-28。默认固定到稳定版 **v2.2.1**，不要自动跟随 `main` 或预发布版。

## 一句话结论

这个项目在 NVIDIA 驱动加载前，通过 UEFI 启动程序解除消费级 GeForce 的 **FP32 累加 Tensor Core 半速限制**。它不刷 VBIOS、不改驱动，断电即恢复；代价是每次冷启动都要重新从 U 盘走一遍。主要收益来自 `FP16/BF16/TF32/FP8 -> FP32` 的 AI、生成和矩阵计算，不是游戏帧数或整卡性能翻倍。

## 支持范围

| 显卡 | 稳定版路径 | 说明 |
| --- | --- | --- |
| RTX 20 系 / Turing | `tu10x` | 桌面、笔记本均有成功记录；先启用 GSP 模式最稳妥 |
| RTX 30 系 / Ampere GA10x | `ga102` | 桌面、笔记本均支持 |
| RTX 40 系 / Ada | `ad102` | 桌面、笔记本均支持 |
| GTX 16 系 / TU116/117 | `tu11x` | EFI 链路实验性，OS 驱动接受仍未解决；无 Tensor Core，不适合本指南目标 |
| Pascal 及更早、GA100、Hopper、RTX 50 | 不支持 | 不要尝试套用 |

## 实际收益

上游和社区报告显示，寄存器级理论倍率接近 `2x`，实际吞吐通常受功耗墙、显存、温度和软件 kernel 选择影响：

- FP16 / BF16 / TF32 的 FP32 累加路径：常见约 `1.5x-2x`。
- RTX 40 系 FP8：报告最高约 `1.9x`。
- 图像/视频生成：部分工作流约 `+14%` 到 `+75%`。
- DirectML 个别算子：报告最高约 `+94%`。
- LLM：上游给出的特定 MoE 双卡测试为 prefill 最高约 `+19%`、decode 约 `+5%`，不能外推成所有模型。
- 游戏 FPS、普通 FP32、INT8 和显存带宽通常不是这条解锁路径的收益来源。

## 让 Agent 快速执行

把下面这段直接发给能访问本机终端的 coding agent：

```text
读取本仓库根目录 AGENTS.md，并严格按稳定版 v2.2.1 路径执行。
先对本机做只读 preflight，确认目标 GPU、PCI ID、BDF、UEFI/Secure Boot、BitLocker 和可用 FAT32 U 盘。
只准备并校验 USB 媒体；任何磁盘写入前先列出确切目标卷并征得确认。
不要运行固件写事务，不要启用 TPC/ReBAR/自动运行，不要升级到 main 或 rc 版本。
完成后给我：目标卡与家族、下载校验结果、USB 根目录文件清单、重启后的 Boot Menu 操作、确认键、ssdiag 和性能 A/B 步骤。
```

Agent 进入仓库后会自动看到 [`AGENTS.md`](AGENTS.md)；更细的人类步骤见 [`docs/DEPLOY-WINDOWS.md`](docs/DEPLOY-WINDOWS.md)，排障见 [`docs/FAQ-AND-RECOVERY.md`](docs/FAQ-AND-RECOVERY.md)。

## 人类最短流程

1. 在目标 Windows 机器上运行只读检查：

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\preflight.ps1
   ```

2. 下载并校验上游稳定版 `v2.2.1`：

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\download-release.ps1
   ```

3. 进入下载后的 `release` 目录。上游工具会在本机下载指定版本 NVIDIA 固件、校验并生成运行资产；本仓库不分发 NVIDIA 固件。

   ```powershell
   cd .\vendor\nv-uefi-unlocker-v2.2.1\release
   .\make-usbroot.ps1 -NoInstallPrompt -NoMarkerPrompt
   ```

   在同一台目标机上通常不要传 `-Family`，脚本会自动检测支持的 GPU 家族。跨机器制盘或多代显卡混装时，才显式传 `-Family 20`、`-Family 30`、`-Family 40` 或精确逗号列表。`-NoInstallPrompt` 禁止顺手写入内置盘，`-NoMarkerPrompt` 保持默认的人工 30 秒确认。

   如果是 RTX 20 系，先在目标机用管理员 PowerShell 运行解压目录里的 `.\enable-turing-unlock.ps1`，然后真正“重启”，再制盘。GSP 是上游 2.2.1 对 Turing 的推荐/默认安全路径。

4. 准备一个 **FAT32** U 盘，备份盘中已有文件，尤其是 `EFI\BOOT\BOOTX64.EFI`。只把生成的 `usbroot\` **里面的内容**复制到 U 盘根目录，不要形成 `U:\usbroot\...`。

5. 多显卡机器要只处理指定卡时，在 U 盘根目录放 `tx-select-bdf.txt`，内容是该卡的 BDF，例如 `01:00.0`。不要猜 BDF。

6. 如果启用了 BitLocker，先备份恢复密钥，或执行一次挂起的保护暂停。Secure Boot 需关闭，或按上游文档用自签名 EFI/MOK 方案；普通用户建议临时关闭 Secure Boot，完成后再恢复。

7. 完全关机并等待 5-10 秒，插上 U 盘，开机按主板一次性启动菜单键（常见为 `F11`/`F12`/`F8`/`Esc`），选择 U 盘 UEFI 项。版本画面出现后，在 30 秒内按 **空格或 Enter**；其他键或超时会中止且不写 GPU。黑屏、花屏或短暂定格可能是 GOP 重建过程，不要中途拔盘。

8. 自动进入系统后先保存 U 盘根目录的 `loader.log`，再运行同版本诊断工具：

   ```powershell
   .\ssdiag-x86_64-windows-0.8.24.exe --inventory
   .\ssdiag-x86_64-windows-0.8.24.exe
   ```

   判据优先看 EFI 日志中的读回、选择器值以及系统内 `VERDICT: UNLOCKED`。最后用同一模型、同一尺寸、同一精度、同一功耗设置做解锁前后 A/B。

## 必须知道的风险

- 解锁在 UEFI 预驱动阶段运行底层事务并复位 GPU，属于低层硬件改动。上游已做读回和安全门控，但这不是零风险操作。
- 不刷 VBIOS，断电后恢复；不要使用会写系统 ESP、改永久 BootOrder、自动执行或格式化磁盘的捷径。
- 失败、STOP、驱动异常或长时间卡死时，**同一次启动内不要重试**。彻底断电，拔掉 U 盘，按原系统启动，再保存 `loader.log` 排障。
- 解锁后 Tensor 发射率上升，会提高瞬态电流和散热压力。先撤掉超频/降压，确认默频稳定，再逐步调优。
- 纯解锁状态不应与 `tpc_unlock`、ReBAR、ACPI patch 或高功耗 VBIOS 混为一谈。上游 `main` 的 `v2.3.0-rc5` 已包含新的实验能力，本指南故意不把它们放进默认流程。

## 仓库内容

```text
AGENTS.md                          Agent 自动读取的执行规范
README.md                          项目速览
docs/DEPLOY-WINDOWS.md             Windows + USB 稳定版流程
docs/FAQ-AND-RECOVERY.md           收益边界、丢锁、睡眠与恢复
docs/SOURCES.md                    上游来源、快照和核查方法
releases/v2.2.1/SHA256SUMS.txt     从上游发布说明核对过的固定哈希
releases/v2.2.1/RELEASE.lock.json  机器可读版本锁
scripts/download-release.ps1       下载并校验官方发布资产
scripts/download-release.sh        同上，Linux/macOS 可用
scripts/preflight.ps1              Windows 只读硬件/卷检查
scripts/preflight.sh               Linux 只读检查
```

## 许可与归属

本仓库的原创说明和脚本使用 MIT 许可。上游 `nv-uefi-unlocker` 为 GPL-2.0-only；NVIDIA 固件和 VBIOS 归 NVIDIA，全部由用户机器上的上游工具从固定公开包下载并校验，不在本仓库分发。技术事实、版本号和哈希均来自上游公开仓库与发布页；如与上游文档冲突，以锁定版本和官方文档为准。

# 来源与快照

核查日期：2026-12-28。

## 上游

- 仓库：[physicsdolphin/nv-uefi-unlocker](https://github.com/physicsdolphin/nv-uefi-unlocker)
- 稳定版：[v2.2.1](https://github.com/physicsdolphin/nv-uefi-unlocker/releases/tag/v2.2.1)
- 稳定版提交：`e19a254b70998c98d35cbddf0cd87eaa5d7dbf82`
- 纪要时 `main`：`f62ba213773bc66114687e323be4fb4403e675aa`，已含更新功能和预发布文档；不是本指南的默认部署目标
- 许可：GPL-2.0-only

本指南在写入时交叉核对了上游以下公开文件：

- `README.md`
- `AGENTS.deploy.md`
- `docs/faq.md`
- `docs/compatibility.md`
- `release/RELEASE-NOTES-2.2.1.md`
- GitHub Release `v2.2.1` 资产清单与 SHA-256 digest

## 为什么固定到 v2.2.1

截至快照日，GitHub `releases/latest` 返回 `v2.2.1`，它是正式发布版。`main` 和 `v2.3.0-rc5` 已加入 Turing TPC 回收、ReBAR、更多 ACPI/电源实验能力，其中 TPC/ReBAR 与 S3 唤醒存在明确不兼容记录。把实验项混入“快速解锁”会扩大风险面并让排障失去清晰基线。

如未来要升级本指南：

1. 先读上游最新稳定 Release 的完整说明，而不是只看 `main` README。
2. 重新核对 compatibility、默认 marker、Secure Boot、休眠和已知回锁。
3. 更新 `RELEASE.lock.json` 与 `scripts/` 中的固定哈希。
4. 对下载脚本、PowerShell 语法、shell 语法和本地只读 preflight 做验证。
5. 不要复制 NVIDIA 固件到仓库。

## 证据等级

本仓库不声称在每张卡上硬件实测。它整理的是上游稳定版部署路径；设备覆盖和成功记录应回到上游兼容性矩阵查看。任何“最高提升”都来自特定模型、功率、矩阵尺寸或工作流的报告，不等于你的应用必然获得相同倍率。

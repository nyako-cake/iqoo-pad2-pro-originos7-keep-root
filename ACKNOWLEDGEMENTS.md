# 来源与致谢

这个仓库整理自一次真实的 iQOO Pad2 Pro 升级与 root 切换经历。它建立在上游开源工作、社区适配和公开漏洞研究之上；没有这些工作，不可能有这份记录。

## 特别感谢

### KernelSU

- 项目：[tiann/KernelSU](https://github.com/tiann/KernelSU)
- 本次版本：[v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
- 许可：GPL-2.0

感谢 weishu 和 KernelSU 的所有贡献者。官方 `ksud`、`ksuinit`、LKM 和管理器让“从临时 uid 0 写入镜像，再重启进入官方 root”能够被完整验证。本仓库是独立记录，不代表 KernelSU 官方支持。

### vivo X100(s) 临时 root 适配

- 项目：[YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- 使用的提交：[`7aee642`](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot/commit/7aee642ef0c8d2ab540186f3085f9d280163603a)
- 许可：MIT

感谢 YOUIMARK 和该项目贡献者完成 CVE-2026-99491 的 X100(s) 端口、文档、构建方式和安全检查。本仓库的 `src/wacom-dpd2329/` 是在其固定提交上的本机适配，保留了原始 MIT 许可文本。

### CVE-2026-99491、Wacom HID 与更早的社区研究

感谢公开 CVE-2026-99491 漏洞研究、修复分析以及 Wacom HID UAF / tracefs 标定 / 堆喷利用链的作者和维护者。X100(s) 端口的 `docs/CREDITS.md` 还列出了 PD2403-port、RootMyZ9Turbo / wacom-native 等更早的社区适配工作；本仓库没有重新打包这些项目的二进制，具体来源请参考 X100(s) 上游仓库。

### vivo OTA 兼容助手

感谢 `net.hawyn.vivootahelper` 2.2.0 的作者和社区测试者。这个助手在本机上承担了 LK、目标 `vendor_boot`、SCP 和 B 槽兼容准备，是把 Android 16 的已解锁设备带入 OS7 的关键外部依赖之一。

由于源码、公开仓库和再分发许可在本次记录时都无法确认，本仓库没有包含它，也不把本地的反编译内容当作开源成果发布。

### SukiSU

- 项目：[SukiSU-Nova/SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)
- 许可：GPL-3.0

感谢 SukiSU 项目及其贡献者提供本次升级前的 root 基础。升级后首次启动 OS7 时使用的是旧 SukiSU 工具的 OS7 修复镜像，随后才切换到官方 KernelSU v3.3.2。该具体旧版本的构建来源没有在本仓库中完全确认，因此不重分发其二进制或中间镜像。

### 其他工具

- **Magisk / `magiskboot`**：感谢 topjohnwu 和 Magisk 贡献者。它被用于解包和核对 `init_boot` 中的官方文件。
- **Android NDK / LLVM**：感谢 Android 和 LLVM 贡献者提供交叉编译工具链。
- **Git、Bash 和 PowerShell**：感谢各自维护者提供的日常构建与自动化工具。

## 本仓库自己的内容

本仓库的实录文档、脚本、对上游源码的修改和补充说明采用 MIT 许可（见 [`LICENSE`](LICENSE)）。完整适配源码的原始版权属于 X100(s) 上游贡献者；官方 KernelSU 及其资产遵循 GPL-2.0。第三方名称、来源和许可见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) 与 [`tools/README.md`](tools/README.md)。

如果你是本仓库引用的项目作者，认为署名、链接或许可说明需要调整，请通过 GitHub Issue 联系。

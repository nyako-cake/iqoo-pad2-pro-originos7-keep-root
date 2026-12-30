# 工具、来源与校验

本页集中记录完成本记录所需工具。**官方 KernelSU 资产不重复打包在本仓库中**，请从下方官方 release 下载并按给出的 SHA-256 核对；本仓库只自带由[本仓库源码](../src/wacom-dpd2329/)构建并实际用于本机的 Wacom 临时 root 程序。

所有工具的来源和感谢见 [ACKNOWLEDGEMENTS.md](../ACKNOWLEDGEMENTS.md)。

## 本仓库自带的工具

| 文件 | 来源 | 用途 | SHA-256 |
|---|---|---|---|
| [`wacom-dpd2329`](wacom-dpd2329) | 本仓库 [`src/wacom-dpd2329`](../src/wacom-dpd2329/)；上游 MIT 适配源码 | 在 OS7 `6.1.172` 上执行 CVE-2026-99491，取得临时 uid 0 后执行指定脚本 | `c2250bb3eacdd82a98a7019171dc147c1ccb0b61f0f7c0d5ce7fa04a29e64069` |

校验：

```sh
sha256sum -c SHA256SUMS
```

该 ELF 只适用于本仓库记录的 DPD2329 / OS7 `17.3.5.9` / 6.1.172。不要把它用于其他构建。

## KernelSU v3.3.2

- 发布页：[tiann/KernelSU v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
- 对应源码：[tiann/KernelSU tree v3.3.2](https://github.com/tiann/KernelSU/tree/v3.3.2)
- 许可：GPL-2.0

| 官方资产 | 在本记录中的用途 | SHA-256 |
|---|---|---|
| [`KernelSU_v3.3.2_32767-release.apk`](https://github.com/tiann/KernelSU/releases/download/v3.3.2/KernelSU_v3.3.2_32767-release.apk) | 官方管理器 APK，versionCode 32767 | `6ec8cf9be90b88328e9298702b43be42c1d12f8843c34dddf8de6bee38115790` |
| [`ksud-aarch64-linux-android`](https://github.com/tiann/KernelSU/releases/download/v3.3.2/ksud-aarch64-linux-android) | 官方独立 `ksud`，已另测可生成同一官方镜像 | `6f8bea8ebd31517fa78b0f49855d2eec1505d4bc9891fc1e565d760a3d12833c` |
| [`ksuinit-aarch64`](https://github.com/tiann/KernelSU/releases/download/v3.3.2/ksuinit-aarch64) | 官方 `ksuinit`；由 `ksud boot-patch` 自动使用 | `3136bb33b578d4629fa7473052479935d245f8b0117ae2a98afbb3708eba07eb` |
| [`lkm-aarch64-android14-6.1_kernelsu.ko`](https://github.com/tiann/KernelSU/releases/download/v3.3.2/lkm-aarch64-android14-6.1_kernelsu.ko) | 官方 6.1 LKM；由 `ksud boot-patch` 自动使用 | `47bca54a1312e160545e526aad6a76fe0f8e6748cc155cbdcae0344a22d4c10d` |

本机实际切换用户态时使用了官方 APK 内的 `lib/arm64-v8a/libksud.so`，其 SHA-256 为：

```text
08f891d2a58e530458d9ee0554734a351449a9b9b5929fe30287fc728b133bc4
```

从 APK 提取的方式：

```sh
unzip -j KernelSU_v3.3.2_32767-release.apk lib/arm64-v8a/libksud.so -d .
```

归档格式的 APK 也可以用任意 ZIP 工具提取。需要重新核对版本：

```sh
./libksud.so --version
# ksud 3.3.2 (uapi: 7)
```

## 可选工具

| 工具 | 来源 | 用途 | 许可 |
|---|---|---|---|
| Magisk / `magiskboot` | [topjohnwu/Magisk releases](https://github.com/topjohnwu/Magisk/releases) | 解包并检查 `init_boot` 内容；本记录使用过 | GPL-3.0（上游） |
| Android NDK | [developer.android.com/ndk/downloads](https://developer.android.com/ndk/downloads) | 可选：从仓库源码重新编译 `wacom-dpd2329` | 由 Android SDK/NDK 条款约束 |
| Git / Bash | [git-scm.com](https://git-scm.com/) / 系统自带 | 克隆、审阅补丁或运行 Bash 脚本 | 各自上游许可 |
| PowerShell 5.1+ | Windows 自带 | 运行 `build-wacom.ps1` 或开发 | Microsoft 条款 |

本机编译使用 Android NDK r27b；上游文档使用 r28c。仓库自带已验证的 ELF，因此**不重新编译也可以继续按文档执行**，但仍需 NDK 才能从源码重建。

## 临时 root 上游

- [YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- Commit：`7aee642ef0c8d2ab540186f3085f9d280163603a`
- 许可：MIT
- 本仓库包含其本机适配源码快照，不包含上游 Android App、预编译产物或 SUSFS 等额外组件。

## 不能随仓库重分发的依赖

### OTA / vendor_boot / LK 兼容助手

本机使用了 `net.hawyn.vivootahelper` 2.2.0。该助手的公开源码在本次记录时未找到，也没有取得再分发许可，因此：

- 本仓库不包含 APK、二进制或反编译代码；
- 无法提供一个可核验的官方下载链接；
- 其他人必须自行从原发布渠道获取可信副本，并自行验证来源、签名和许可。

这是目前无法做到“AI 全程无人值守”的主要缺口。仓库记录了本机所需的兼容修改和验证要点，但不等于提供了该助手的可复现实现。

### 旧 SukiSU 工具和中间镜像

升级前置条件是已有 SukiSU root。临时 root 第一次恢复时写入的是旧 SukiSU 工具生成的 OS7 镜像（SHA-256 `b354e92c…`）。SukiSU 项目的当前上游是：

- [SukiSU-Nova/SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova)（GPL-3.0）

本次使用的具体旧版本构建、对应 tag 和生成该镜像时附加的修改没有在本记录中完全核实，因此本仓库不重分发旧二进制或中间镜像，也不把当前上游源码冒充为当时的构建来源。

仓库最终目标是官方 KernelSU v3.3.2；官方版本、源码和校验值均在上方给出。

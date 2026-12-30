# iQOO Pad2 Pro（DPD2329）OriginOS 7 保数据升级、恢复 Root 与切换官方 KernelSU 实录

> 2026-12-31 实机记录：iQOO Pad2 Pro 从 Android 16 / SukiSU，经全量 OTA 升级到 OriginOS 7（Android 17），用户数据未清空；随后重新建立持久 root，并切换到官方 KernelSU v3.3.2。
>
> **切换完成并两次重启验收时的状态**：B 槽、OriginOS 7、官方 KernelSU v3.3.2、SELinux Enforcing、Bootloader 仍解锁、17 个模块仍全部禁用。

## 先读这两条限制

1. **完整 OTA 路径依赖一个未公开源码的社区兼容助手。** 本仓库记录了本机所需的 `vendor_boot` / LK 兼容修改和验证方法，但不包含该助手、APK 或反编译代码。若拿不到可信、可审计的同版本助手，请不要把本仓库当作完整的自助刷机工具。
2. **本记录不是“重启后 root 自动无缝保留”。** 本次第一次启动 OS7 时，B 槽上错误的 `--no-install` 补丁没有装入 KernelSU，实际处于无 root 状态；之后通过临时 root 写入正确镜像才恢复持久 root。这里“保 root”指最终在不清理用户数据的前提下恢复并保留 root，而不是 OTA 期间零中断。

## 这个仓库是什么

- 一份按真实时间线整理的升级与根切换实录：做了什么、为什么这样做、怎样验收、哪里失败过。
- 一份完整的本机适配源码和实机 ELF：Wacom 临时 root 程序不依赖联网构建，也可从仓库源码重新编译。
- 一套可复用的脱敏脚本：临时 uid 0 下写 `init_boot`、生成官方 KernelSU 镜像、带备份与失败回滚的切换、只读验收。
- 一个仅包含两处修改的上游补丁：保留完整源码快照的差异依据，便于审阅和跟进上游。

## 不是什么

- 不是通用 root 工具，也不适用于其他机型、其他 OriginOS 版本或其他内核。符号、偏移、DTB 结构、内核模块 KMI 和镜像哈希都可能随版本变化。
- 不含任何厂商固件、OTA 包、`boot` / `init_boot` / `vendor_boot` 镜像，也不含社区 OTA 助手的 APK、二进制或反编译代码。官方 KernelSU 的 APK、LKM、`ksuinit`、`ksud` 也不在仓库内重打包，只提供官方 release 链接与校验值；仓库只自带由本仓库源码构建的 Wacom ELF。
- 不含用户数据、设备序列号、IMEI、boot ID、设备端私有备份或原始日志。
- 不保证数据安全。利用链、分区写入和 Bootloader 解锁均有变砖、死机或数据损坏风险。

## 实测结果

| 项目 | 升级前 | 最终 |
|---|---|---|
| 机型 | iQOO Pad2 Pro / `iPA2475` / `DPD2329`（MT6989） | 同左 |
| 系统 | Android 16，`DPD2350E_A_16.2.9.5.W10` | Android 17 / OriginOS 7，`DPD2350E_A_17.3.5.9.W10` |
| Fingerprint | `vivo/DPD2329M/DPD2329:16/BP2A.250605.031.A3/compiler261118185252:user/release-keys` | `vivo/DPD2329M/DPD2329:17/CP2A.260605.016/261216224453:user/release-keys` |
| 运行槽 | A | B |
| 内核 | 升级前 kernel 版本随原系统 | `6.1.172-android14-11-maybe-dirty` |
| Root | 解锁 Bootloader + SukiSU root | 官方 KernelSU v3.3.2（32767），`kernelsu` 模块 Live |
| 用户态 | 旧 root 工具 | `ksud 3.3.2 (uapi: 7)`，SHA-256 `08f891d2…` |
| 管理器 | `me.weishu.kernelsu` | `me.weishu.kernelsu` v3.3.2，versionCode 32767 |
| 模块 | 17 个禁用 | 切换验收时 17 个仍全部禁用 |
| 用户数据 | DCIM、Pictures 存在 | 未清空、未恢复用户文件备份；DCIM 8 个子目录、Pictures 29 个子目录 |
| 安全状态 | `orange` / unlocked | `orange` / `flash.locked=0` / `vbmeta.device_state=unlocked`，SELinux Enforcing |
| `init_boot_b` | 升级前旧分区 | 官方 v3.3.2 bundled 镜像，SHA-256 `1a48337b…` |

表中的“17 个模块”是切换完成并连续两次重启验收时的快照。之后在官方管理器里启用、禁用或删除模块属于正常使用行为；验收脚本会打印实时数量，仓库和脚本都不会替你改动模块。

## 实际路径

1. 解锁状态下备份 24 个分区的镜像、分区表、槽状态和属性，并校验备份。
2. 通过社区兼容助手准备 B 槽可启动的 `vendor_boot` / LK 兼容层；把 vivo 官方全量 OS7 OTA 放到 `/data/ota_package/OTAPackage/` 并设置正确 SELinux 类型，通过全量 OTA 机制更新 B 槽，不执行清数据操作。
3. 重启进入 OS7/B。用户数据仍在，17 个模块仍禁用；A 槽保留旧 Android 16，但之后不再提供自动回退。
4. 本机因错误地使用了 `ksud boot-patch --no-install`，第一次进入 OS7 时没有 root。通过 CVE-2026-99491（Wacom HID UAF）取得临时 uid 0，在 SELinux Permissive 窗口内写入正确镜像并恢复 Enforcing，重启得到持久 root。
5. 识别出管理器虽显示官方 v3.3.2，实际内核模块和用户态仍是 SukiSU。用官方 v3.3.2 的 `ksuinit`、6.1 LKM 和 `ksud` 生成并校验新的 `init_boot`，备份旧镜像和用户态后写入，重启切换到官方 KernelSU。
6. 普通重启两次，确认官方 root 持续有效；用只读脚本检查模块、`su`、SELinux、特性开关、镜像哈希、Bootloader 状态和用户数据。

## 文档

建议按顺序阅读：

| 文档 | 内容 |
|---|---|
| [01 - 升级到 OriginOS 7](docs/01-upgrade-to-originos7.md) | 起始状态、24 个分区备份、兼容层说明、全量 OTA、首次启动验收 |
| [02 - 无 root 时恢复持久 root](docs/02-recover-root-with-wacom.md) | `--no-install` 问题、CVE-2026-98260 不适用、Wacom 临时 root、适配补丁与写入脚本 |
| [03 - 切换到官方 KernelSU](docs/03-switch-to-official-ksu.md) | 混合状态识别、官方资产、bundled 镜像、备份、切换与失败回滚 |
| [04 - 验收与恢复](docs/04-verification-and-recovery.md) | 只读验收脚本、脱敏实测输出、两次重启确认、故障边界 |
| [05 - 踩坑与限制](docs/05-pitfalls-and-limits.md) | 本次实际踩过的坑、不可复用的东西、未来 OTA 的注意点 |

工具来源、官方下载链接、校验值和可选工具见 [`tools/README.md`](tools/README.md)；完整本机适配源码见 [`src/wacom-dpd2329/`](src/wacom-dpd2329/)。

## 仓库结构

```text
.
├─ README.md
├─ LICENSE
├─ THIRD_PARTY_NOTICES.md
├─ ACKNOWLEDGEMENTS.md
├─ docs/
│  ├─ 01-upgrade-to-originos7.md
│  ├─ 02-recover-root-with-wacom.md
│  ├─ 03-switch-to-official-ksu.md
│  ├─ 04-verification-and-recovery.md
│  └─ 05-pitfalls-and-limits.md
├─ patches/
│  ├─ README.md
│  └─ x100s-dpd2329.patch
├─ src/
│  ├─ README.md
│  └─ wacom-dpd2329/
│     ├─ LICENSE
│     ├─ README.md
│     ├─ main.c
│     ├─ util.c
│     ├─ uaf.c
│     ├─ trace.c
│     ├─ cred.c
│     ├─ ksu.c
│     ├─ vr.c
│     ├─ selinux.c
│     ├─ target.h
│     └─ wacom.h
├─ tools/
│  ├─ README.md
│  ├─ SHA256SUMS
│  └─ wacom-dpd2329
└─ scripts/
   ├─ build-wacom.sh
   ├─ build-wacom.ps1
   ├─ write-init-boot.sh
   ├─ make-official-init-boot.sh
   ├─ switch-to-official-ksu.sh
   └─ verify-root.sh
```

## 脚本说明

| 脚本 | 运行位置 | 作用 |
|---|---|---|
| [`scripts/build-wacom.sh`](scripts/build-wacom.sh) | 主机（Bash，Linux/macOS/Git Bash） | 用 Android NDK 静态编译仓库内完整适配源码 |
| [`scripts/build-wacom.ps1`](scripts/build-wacom.ps1) | 主机（Windows PowerShell） | 同一构建流程的 PowerShell 版本，使用 NDK 原生 `.cmd` 编译器包装器 |
| [`scripts/write-init-boot.sh`](scripts/write-init-boot.sh) | 设备（临时 uid 0 子进程） | 严格校验槽位、镜像哈希、当前分区哈希和大小后写入并回读；退出时恢复 SELinux Enforcing |
| [`scripts/make-official-init-boot.sh`](scripts/make-official-init-boot.sh) | 设备（普通 shell） | 用官方 KernelSU v3.3.2 的 `ksud` 和内置资产生成 bundled `init_boot`，不使用 `-m` 或 `--no-install` |
| [`scripts/switch-to-official-ksu.sh`](scripts/switch-to-official-ksu.sh) | 设备（已有 root） | 备份当前镜像和用户态，校验后写入官方镜像、安装官方 `ksud`，失败时尝试回滚 |
| [`scripts/verify-root.sh`](scripts/verify-root.sh) | 设备（root） | 只读验收：版本、KernelSU 模块、`su`、SELinux、功能开关、哈希、模块与数据目录 |

写入与切换脚本（`write-init-boot.sh`、`switch-to-official-ksu.sh`）默认只面向 B 槽、8 MiB `init_boot` 和本记录使用的组件。它们会拒绝不匹配的哈希；运行前请自己阅读源码，不要盲目设置 `CONFIRM=1`。

## 参考哈希

| 对象 | SHA-256 | 说明 |
|---|---|---|
| 官方 v3.3.2 `init_boot`（bundled） | `1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c` | 本次最终写入 `init_boot_b` 的镜像 |
| OS7 stock `init_boot` | `b926f73a6884c0b73947c306dd3a3c4d0c396c294e4453f269fdb4df88a26d98` | 生成官方镜像的输入 |
| 本次 Wacom 临时 root 写入的 SukiSU 镜像 | `b354e92c96d0750efbdb0d3b638366f8510a85686f2e2e405440c28fb8ababa0` | 实际中间态；生成工具不在本仓库 |
| 错误 `--no-install` 镜像 | `e656f3e360734758c6bcd52fcf72d53720212c8d5b303b6c7cf542fb9e08934f` | 没有真正装入 KernelSU |
| 官方 v3.3.2 6.1 LKM | `47bca54a1312e160545e526aad6a76fe0f8e6748cc155cbdcae0344a22d4c10d` | 官方 release 资产 |
| 官方 v3.3.2 `ksuinit` | `3136bb33b578d4629fa7473052479935d245f8b0117ae2a98afbb3708eba07eb` | 官方 release 资产 |
| 官方 v3.3.2 独立 `ksud` | `6f8bea8ebd31517fa78b0f49855d2eec1505d4bc9891fc1e565d760a3d12833c` | `ksud-aarch64-linux-android`，本次另测可生成同一官方镜像 |
| 官方 v3.3.2 APK 内 `libksud.so` | `08f891d2a58e530458d9ee0554734a351449a9b9b5929fe30287fc728b133bc4` | 本次实际切换使用的官方 `ksud` 来源 |
| 本机 Wacom 适配 ELF | `c2250bb3eacdd82a98a7019171dc147c1ccb0b61f0f7c0d5ce7fa04a29e64069` | 本仓库 [`tools/wacom-dpd2329`](tools/wacom-dpd2329)，由仓库内源码构建 |

这些哈希只用于核对本次已验证的同一构建。其他系统版本、重新打包或自行编译的镜像哈希会变化；不要因为“版本号相同”就忽略镜像内容差异。

## 安全边界

- 只操作你拥有或明确获授权的设备；先备份，再开始。
- 不要在未核对哈希和槽位的情况下写分区。错误的分区、错误的槽或未校验的镜像都可能让设备无法启动。
- **不要回锁 Bootloader，不要通过清数据“解决”启动问题。** 本次全程保持 `orange` / unlocked。
- A 槽保留了升级前的 Android 16 和 root 分区，但已被启动器视为不可自动启动，不能当作自动回退保险。
- LK 与 `vendor_boot_b` 含本机必需的非 stock 兼容修改，后续 OTA 可能再次要求适配。升级前重新备份、重新验证。
- 临时 root 每个 clean boot 只应执行一次完整 `run`；失败、掉线或异常重启时先停止并检查，不要连续重试。

## 许可

本仓库编写的文档、脚本和补丁采用 MIT 许可，见 [`LICENSE`](LICENSE)。本机适配源码和补丁基于 MIT 许可的 [YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot) 固定 commit，原始许可文本保存在源码目录。官方 KernelSU 为 GPL-2.0，本仓库只链接其官方 release，不重分发其二进制。详见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)、[`ACKNOWLEDGEMENTS.md`](ACKNOWLEDGEMENTS.md) 与 [`patches/README.md`](patches/README.md)。

# 01 - 升级到 OriginOS 7

本文记录本机从 Android 16 升级到 OriginOS 7 的准备、兼容处理和首次启动结果。设备已经解锁 Bootloader 并保有 root；全程没有清除用户数据。

## 1. 起始状态

以下值来自升级前的设备属性和分区备份，已去掉设备标识：

| 项目 | 值 |
|---|---|
| 型号 | iQOO Pad2 Pro，`iPA2475` |
| 产品名 / 项目名 | `DPD2329` / `DPD2329M` |
| 系统 | `DPD2350E_A_16.2.9.5.W10`（Android 16） |
| 起始槽 | A（`ro.boot.slot_suffix=_a`） |
| Bootloader | `ro.boot.verifiedbootstate=orange`、`ro.boot.flash.locked=0`、`ro.boot.vbmeta.device_state=unlocked` |
| Root | SukiSU 系 root（旧工具，不在本仓库内） |
| 模块 | 17 个 KernelSU 模块，全部为禁用状态 |

升级前应再次确认这些值。特别是型号、当前槽和 Bootloader 状态：本记录中的兼容修改、符号和镜像哈希都不适用于其他组合。

## 2. 升级前备份

本次对 24 个分区做了镜像备份，另外保存了 `by-name` 映射、槽状态、属性、分区表和哈希清单。分区镜像不随本仓库发布，也不应上传到公开仓库。

备份的分区：

```text
lk_a       lk_b
boot_a     boot_b
init_boot_a init_boot_b
vendor_boot_a vendor_boot_b
dtbo_a     dtbo_b
vbmeta_a   vbmeta_b
vbmeta_system_a  vbmeta_system_b
vbmeta_vendor_a  vbmeta_vendor_b
vbmeta_oem_a     vbmeta_oem_b
vbmeta_vgc_a     vbmeta_vgc_b
misc
boot_para
preloader_raw_a  preloader_raw_b
```

同时保留：

- `by-name.txt` / GPT 信息：确认每个块设备的实际对应关系。
- 槽状态和 `misc` 信息：确认 A/B 当前槽、待生效槽和启动计数。
- `getprop` 输出、`images-sha256.txt`：确认升级前版本并校验备份。
- 分区镜像的 SHA-256，离线另存一份。

备份完成后先在主机侧验证哈希，再开始写任何分区。设备上的备份目录、用户文件备份和原始日志都保留在本地，不进入本仓库。

## 3. 为什么需要社区兼容助手

本机的全量 OS7 OTA 路径不是“把官方包推给 `update_engine` 就结束”。实际成功更新前，还使用了社区 LK 升级助手：

| 项目 | 实际情况 |
|---|---|
| 助手 | `net.hawyn.vivootahelper` 2.2.0 |
| 作用 | 读取并备份当前/目标 LK、目标 `vendor_boot`、只读 SCP；生成带兼容修改的 `vendor_boot`；在更新后保留旧 LK 并准备目标槽 |
| 分发状态 | 本机已安装过；当时未找到公开源码仓库。本仓库不包含 APK、反编译代码或源码，也不对其安全性、许可和来源作保证 |

从本机快照观察到的兼容修改包括：

- DTB 中调整 `scp@1c400000` 的位置，从原位置移动到 `/soc`，并增加 `scp-dram-size=0xd0000`。
- 增加助手节点以及 `/chosen/bt_log` 等节点。
- 移除 `vr.ko` 以及它对应的 `modules.load` 条目。
- 保留 AVB 元数据，但没有重新签名；生成的 `vendor_boot` 不是 stock，验证状态为 unverified。

这些修改是“本机当时能启动”的观测结果，不是对 OS7 全部启动失败的通用解释。后续 OTA 若调整 LK、SCP 或 DTB schema，现有兼容层可能需要重新适配。

曾出现的失败：

```text
[ERROR] native patch 失败：SCP parent/name schema
```

这说明助手对 DTB 的节点结构和名称有严格要求，未经确认的 DTB 版本不能套用同一套修改。调整节点结构之后，更新流程才继续完成。

> 如果你没有可信、可审计的同版本助手，建议在这里停下。后面的 root 恢复脚本只解决“已经启动进 OS7 后如何恢复/切换 root”，不能替代 OTA 兼容层。

## 4. 放置全量 OTA

本次使用的 OS7 全量包：

| 项目 | 值 |
|---|---|
| 文件名 | `2026121701141362336338d3b09b47411519eac899a5e6.zip` |
| 大小 | 8,305,303,214 字节 |
| SHA-256 | `a431290d580173620dda3675d3fdca3bb2bae120faa4752f8f13461c4c374a53` |
| 机型校验 | `pre-device=DPD2329`，与设备一致 |

实际放置位置：

```text
/data/ota_package/OTAPackage/2026121701141362336338d3b09b47411519eac899a5e6.zip
```

推送后必须确认：

- 文件大小和 SHA-256 与官方包一致。
- 文件被重新标记为 OTA 可读的 SELinux 类型：`u:r:ota_package_file:s0`。
- 设备有足够空间容纳 OTA 包和更新过程。
- 助手已经完成目标槽和兼容层准备。

例如，校验和类型检查可以这样查看：

```sh
adb -s <serial> shell 'ls -lZ /data/ota_package/OTAPackage/*.zip; sha256sum /data/ota_package/OTAPackage/*.zip'
```

本机通过 vivo 全量 OTA 更新机制把目标写入 B 槽。没有使用 `fastboot -w`、恢复出厂设置、`userdata` 清除或删除 `/data/media/0`。

OTA 包属于厂商专有内容，体积也很大，不随仓库提供。

## 5. 重启前状态

升级写入完成后、重启前看到的是：

| 槽 | 状态 |
|---|---|
| A | 当前运行槽，旧 Android 16；`priority=14`、`tries_remaining=1`、`successful_boot=1` |
| B | 待生效槽，新系统；`priority=15`、`tries_remaining=6`、`successful_boot=0`，`isSlotBootable=0` |

这是 A/B 更新的“已写入目标槽、等待重启”状态。此时不能把 B 的 `isSlotBootable=0` 当作最终判定。

重启后实际进入 B 槽。A 槽仍保留升级前的 Android 16 和旧 root 分区，但启动器的槽控制状态已使它不能被依赖为自动回退路径。**不要把 A 槽当成按两次键或重新上电就必然返回的保险。**

## 6. 第一次进入 OS7

重启后确认：

```sh
adb -s <serial> shell '
  getprop sys.boot_completed
  getprop ro.boot.slot_suffix
  getprop ro.vivo.build.version
  getprop ro.build.fingerprint
  uname -a
  getenforce
'
```

本机结果：

```text
sys.boot_completed=1
ro.boot.slot_suffix=_b
ro.vivo.build.version=DPD2350E_A_17.3.5.9.W10
ro.build.fingerprint=vivo/DPD2329M/DPD2329:17/CP2A.260605.016/261216224453:user/release-keys
Linux ... 6.1.172-android14-11-maybe-dirty ... aarch64
Enforcing
```

用户数据仍在：`/data/media/0/DCIM` 和 `/data/media/0/Pictures` 可以读取；验收时有 8 个 DCIM 子目录和 29 个 Pictures 子目录。原有 17 个模块依然全部禁用。

但本次首次进入 OS7 后，`su` 不可用，`/proc/modules` 中没有 `kernelsu`。原因不是 OTA 丢了用户数据，而是升级前生成的目标 `init_boot` 使用了错误的 `--no-install` 语义：

```text
错误镜像 init_boot_b: e656f3e360734758c6bcd52fcf72d53720212c8d5b303b6c7cf542fb9e08934f
```

该参数只修改配置，不会把 KernelSU 真正安装进镜像。详细说明和修正过程见 [02 - 无 root 时恢复持久 root](02-recover-root-with-wacom.md)。

## 7. 到这里应该确认什么

- 当前运行槽是 B，系统版本和内核为 OS7 目标版本。
- 用户数据目录仍在，模块没有自动启用。
- Bootloader 仍为 `orange` / unlocked，SELinux 为 Enforcing。
- 完整的 24 分区备份在离线位置可读且哈希正确。
- 如果还没有 root，不要反复重启或清数据；按文档 02 检查并恢复。
- 已经升级完成但还没有 root 时，不要开始文档 03 的官方 KSU 切换脚本；该脚本需要现有 root。

# 03 - 切换到官方 KernelSU

本文记录如何从 OS7 上的旧 SukiSU root，切换到官方 KernelSU v3.3.2，同时保留用户数据和已安装模块。

## 1. 先识别“管理器看起来是官方”的混合状态

切换前，管理器包已经是：

```text
package: me.weishu.kernelsu
versionCode=32767
versionName=v3.3.2
```

但这不能证明实际运行的是官方 KernelSU。继续检查内核模块和用户态后看到：

| 项目 | 切换前 | 切换后 |
|---|---|---|
| 管理器 | `me.weishu.kernelsu` v3.3.2 | 同左 |
| `/data/adb/ksud` | `ksud 3.3.1-25-g75e179d3_vivo (uapi: 6)` | `ksud 3.3.2 (uapi: 7)` |
| `ksud debug version` | `Kernel Version: 41095` | `Kernel Version: 32767` |
| `kernelsu` 模块 | `kernelsu 561152 ... Live`，含 `SukiSU` 字符串 | 官方 LKM，本机模块大小为 253952，`Live` |
| `init_boot_b` | `b354e92c…`，含 `kernelsu.ko` 与 `kernelsu_vivo.ko` 两套模块 | `1a48337b…`，只有一个官方 `kernelsu.ko` |
| `/system/bin/su` | 存在实体文件 | 重启后实体文件不存在；由官方 `sucompat` 提供 `su` |

关键证据：

```sh
su -c '/data/adb/ksud --version; /data/adb/ksud debug version'
su -c 'strings /data/adb/ksud | grep -i sukisu | head'
```

切换前能看到 `_vivo` 后缀、41095 版本和 `SukiSU` 字符串。管理器版本与内核/用户态版本必须分别核对。

## 2. 官方资产

官方发布页：

- [tiann/KernelSU v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
- 官方源码：[tiann/KernelSU](https://github.com/tiann/KernelSU)

本次使用的版本是 v3.3.2，管理器 versionCode 32767。需要的官方文件：

| 文件 | 本机核对的 SHA-256 | 大小 | 作用 |
|---|---|---|---|
| `lkm-aarch64-android14-6.1_kernelsu.ko` | `47bca54a1312e160545e526aad6a76fe0f8e6748cc155cbdcae0344a22d4c10d` | 484,200 | 写入 `init_boot` 的官方 LKM |
| `ksuinit-aarch64` | `3136bb33b578d4629fa7473052479935d245f8b0117ae2a98afbb3708eba07eb` | 608,096 | 写入 `init_boot` 的官方 `init` |
| `ksud-aarch64-linux-android` | `6f8bea8ebd31517fa78b0f49855d2eec1505d4bc9891fc1e565d760a3d12833c` | 6,976,520 | 官方命令行；本机另测可生成同一官方镜像 |
| `KernelSU_v3.3.2_32767-release.apk` | `6ec8cf9be90b88328e9298702b43be42c1d12f8843c34dddf8de6bee38115790` | 14,877,611 | 管理器 APK |
| APK 内 `lib/arm64-v8a/libksud.so` | `08f891d2a58e530458d9ee0554734a351449a9b9b5929fe30287fc728b133bc4` | 5,427,408 | 本次切换实际使用的官方 `ksud` |

官方独立 `ksud` 与 APK 内 `libksud.so` 都报告：

```text
ksud 3.3.2 (uapi: 7)
```

本机实际切换时，独立 `ksud-aarch64-linux-android` 下载曾多次连接失败，因此先从官方 APK 提取了 `libksud.so` 作为 `/data/local/tmp/ksud-official`。之后下载成功，又单独验证了独立版也能生成完全相同的官方镜像（SHA-256 `1a48337b…`）。仓库推荐使用官方独立版；两者都是官方 v3.3.2，不把它们互相当成“非官方”。

本次完整 `ksud install` 是用 APK 提取版完成的；独立版额外验证了版本输出和镜像生成，没有在已切换完成的设备上再重复安装一次。

本仓库不附带上述二进制，请只从官方 release 获取并自行校验。

## 3. 用 stock 镜像生成官方 `init_boot`

必须从 **OS7 的 stock `init_boot`** 重新生成，不能以当前已被 SukiSU 修改的镜像为输入。本机的 stock 镜像是从 OS7 OTA 中提取并核对的：

```text
stock init_boot SHA-256:
b926f73a6884c0b73947c306dd3a3c4d0c396c294e4453f269fdb4df88a26d98
```

使用官方 `ksud` 时，关键是**不带 `-m`、不带 `-i`、不带 `--no-install`**，让它使用内置官方资产：

```sh
ksud boot-patch \
  -b <stock-init_boot.img> \
  --partition init_boot \
  --kmi android14-6.1 \
  --allow-shell \
  --out-name init_boot_official_bundled.img \
  -o <out-dir>
```

本机实际生成的镜像：

```text
SHA-256: 1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c
大小:    8,388,608 字节
```

也可以使用仓库脚本：

```sh
adb -s <serial> push <official-ksud-aarch64-linux-android> /data/local/tmp/ksud-official
adb -s <serial> push <stock-init_boot.img> /data/local/tmp/init_boot_stock.img
adb -s <serial> push scripts/make-official-init-boot.sh /data/local/tmp/
adb -s <serial> shell '
  chmod 755 /data/local/tmp/ksud-official /data/local/tmp/make-official-init-boot.sh
  sh /data/local/tmp/make-official-init-boot.sh \
    /data/local/tmp/init_boot_stock.img \
    /data/local/tmp/ksud-official \
    android14-6.1 \
    /data/local/tmp/ksu-official
'
```

脚本拒绝非 v3.3.2 的 `ksud`，不使用 `-m`，并打印生成镜像的 SHA-256。期望输出为：

```text
init_boot_official_bundled.img
1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c
```

### 为什么不能随手传 `-m`

本机第一次为了“确保用官方 LKM”，显式传了 `-m` 和 `-i`。生成成功，但 `ksu_config` 只有：

```text
allow_shell=1
```

官方 `boot-patch` 在没有外部 `-m` 时，会把内置 LKM 标记为 bundled，得到：

```text
allow_shell=1
bundled=1
```

这个 bundled 标记对应内核模块参数，会影响管理器对 LKM 来源的判断。仓库使用后者；本次最终写入并验收的也是后者。

## 4. 写入前解包检查

不要只看版本号和文件大小。使用 Magisk 的 `magiskboot`（自行从官方来源获取）解包并检查：

```sh
mkdir -p /data/local/tmp/check && cd /data/local/tmp/check
magiskboot unpack /data/local/tmp/ksu-official/init_boot_official_bundled.img
magiskboot cpio ramdisk.cpio ls
magiskboot cpio ramdisk.cpio extract
sha256sum init init.real kernelsu.ko
cat ksu_config
```

期望：

| 文件 | 期望 |
|---|---|
| `init` | 官方 ksuinit，SHA-256 `3136bb33b578d4629fa7473052479935d245f8b0117ae2a98afbb3708eba07eb` |
| `kernelsu.ko` | 官方 LKM，SHA-256 `47bca54a1312e160545e526aad6a76fe0f8e6748cc155cbdcae0344a22d4c10d` |
| `init.real` | 由 stock 镜像保留的原始 init，本机为 `31926c23b68748292440e971ac4a62f40019cfbe2a325b5c9d2e3d19c48d1316` |
| `ksu_config` | 两行：`allow_shell=1` 和 `bundled=1` |

同时确认：

- 没有 `kernelsu_vivo.ko`；
- 解包目录中不存在旧 SukiSU 的双模块布局；
- 输出的 SHA-256 与本机参考值一致。

官方 `ksuinit` 的逻辑是：先尝试加载 `/kernelsu.ko`，失败时记录错误，随后仍然把 `/init` 指向 `/init.real`（或在没有 `init.real` 时指向 `/system/bin/init`）。因此模块加载失败时，仍有一条回到 stock init 的启动路径。这不是“不会变砖”的保证；分区写入错误、兼容层不匹配等其他原因仍可能导致启动失败。

## 5. 备份当前 root

切换前至少保留：

- 当前 `/dev/block/by-name/init_boot_b` 的完整 8 MiB；
- `/data/adb/ksud`；
- `/data/adb/ksu/bin/`；
- `/data/adb/ksu/.feature_config`；
- `/data/adb/ksu/.allowlist`（如存在）。

本机实际备份在设备内：

```text
/data/local/tmp/ksu-switch-backup/
```

仓库脚本也会自动建立这个备份目录，并校验备份镜像哈希等于切换前读到的 `init_boot_b`。

`.feature_config` 是从旧 SukiSU 分支带来的配置。切换前应把它移开或备份后移除，不能让官方 `ksud` 读取旧特性配置。本机实际把旧文件保存为：

```text
/data/adb/ksu/.feature_config.sukisu.bak
```

仓库脚本使用 `.feature_config.before-official` 作为设备内备份名，并在失败回滚时恢复。

## 6. 执行切换

先把官方镜像、官方 `ksud` 和脚本推送到设备：

```sh
adb -s <serial> push init_boot_official_bundled.img /data/local/tmp/ksu-official/init_boot_official_bundled.img
adb -s <serial> push <official-ksud-aarch64-linux-android> /data/local/tmp/ksud-official
adb -s <serial> push scripts/switch-to-official-ksu.sh /data/local/tmp/
```

脚本参数依次为：

```text
<official-init_boot.img> <official-ksud> <expected-official-image-sha> \
<expected-ksud-sha> <expected-current-init_boot-sha> <confirm=1>
```

本机从 SukiSU 镜像切换时：

```sh
adb -s <serial> shell "su -c '\
  sh /data/local/tmp/switch-to-official-ksu.sh \
  /data/local/tmp/ksu-official/init_boot_official_bundled.img \
  /data/local/tmp/ksud-official \
  1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c \
  08f891d2a58e530458d9ee0554734a351449a9b9b5929fe30287fc728b133bc4 \
  b354e92c96d0750efbdb0d3b638366f8510a85686f2e2e405440c28fb8ababa0 \
  1'"
```

上面的第四个哈希对应本机实际使用的、从官方 APK 提取的 `/data/local/tmp/ksud-official`。如果改用官方独立 `ksud-aarch64-linux-android`，把第四个哈希替换为：

```text
6f8bea8ebd31517fa78b0f49855d2eec1505d4bc9891fc1e565d760a3d12833c
```

脚本会：

1. 要求 uid 0、B 槽、SELinux Enforcing；
2. 校验镜像、官方 `ksud`、当前 `init_boot` 的哈希；
3. 备份当前镜像和用户态，并校验备份；
4. 写入官方镜像并回读；
5. 移开旧特性配置；
6. 执行官方 `ksud install` 安装用户态；
7. 再校验 `/data/adb/ksud` 和版本；
8. 任一步失败时尝试恢复原镜像和旧用户态；只有最后输出 `SWITCH_READY_FOR_REBOOT` 才表示可以重启。

脚本需要显式的 `1` 才能执行，默认不会因为误运行而写分区。涉及分区的命令不要在设备可能断电、ADB 不稳定或磁盘空间不足时执行。

## 7. 重启与官方启动

看到以下标记后再普通重启：

```text
SWITCH_READY_FOR_REBOOT
init_boot_b=1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c
ksud=/data/adb/ksud
official_ksud_version=ksud 3.3.2 (uapi: 7)
```

重启后，官方 `ksuinit` 加载官方 LKM。用户态由 `/data/adb/ksud` 提供；官方 `sucompat` 会把允许 UID 对 `/system/bin/su` 的调用重定向到 `ksud`。

本机重启后的结果：

```text
kernelsu 253952 ... Live ...
ksud 3.3.2 (uapi: 7)
Kernel Version: 32767
su -c id:
uid=0(root) gid=0(root) groups=0(root) context=u:r:ksu:s0
```

安装官方用户态后，旧的 `/system/bin/su` 实体文件在重启后消失；不需要也不应该手动删除系统分区里的 `su`。root 由官方 `sucompat -> /data/adb/ksud` 提供。

切换后连续两次普通重启均验证通过，详见 [04 - 验收与恢复](04-verification-and-recovery.md)。

## 8. 切换失败时

- 在脚本输出 `SWITCH_READY_FOR_REBOOT` 之前：不要重启，读取脚本日志和其回滚输出。
- 如果脚本已自动回滚：核对 `init_boot_b` 是否回到 `b354e92c…`，以及 `/data/adb/ksud` 是否回到旧版本。
- 如果重启后模块没有加载，但系统能启动：官方 `ksuinit` 的 `init.real` 回退路径可能生效。此时不要清数据、不要回锁；从干净的 boot 用文档 02 的临时 root 链恢复已备份镜像。
- 如果出现启动循环或分区错误：停止重复写入，优先使用离线保存的分区备份和外部引导/恢复路径处理；本仓库没有经过本机验证的“通用救砖命令”。

本次切换没有清理用户数据，也没有触碰 `/data/adb/modules`。用户的 17 个模块保持禁用状态。

# 04 - 验收与恢复

本文记录最终验收方法、实际结果和故障边界。验收脚本只读，不会修改分区、模块或用户数据。

## 1. 只读验收脚本

把脚本推到设备后，用 root 执行，并把最终的 `init_boot_b` 哈希作为第一个参数传入：

```sh
adb -s <serial> push scripts/verify-root.sh /data/local/tmp/verify-root.sh
adb -s <serial> shell 'chmod 755 /data/local/tmp/verify-root.sh'
adb -s <serial> shell \
  "su -c 'sh /data/local/tmp/verify-root.sh 1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c'"
```

脚本检查并打印：

- `sys.boot_completed`、当前槽、系统版本、fingerprint、内核版本；
- SELinux 状态；
- `kernelsu` 是否出现在 `/proc/modules`；
- `ksud --version`、`ksud debug version` 和 `/data/adb/ksud` 的 SHA-256；
- `su_compat`、`kernel_umount`、`shell_su_adb_only` 特性；
- `su -c id` 的 uid 和 SELinux 上下文；
- 管理器包及其版本；
- Bootloader 的 `verifiedbootstate`、`flash.locked`、`vbmeta.device_state`；
- `init_boot` 分区哈希；
- 已安装模块总数、禁用数量；
- DCIM / Pictures 目录是否存在及直接子目录数量；
- `/system/bin/su` 实体文件是否存在。

脚本不会查询序列号或 IMEI，不会输出原始 `cmdline` 或用户文件名，也不会读取用户文件内容。

## 2. 最终实测结果

最终运行系统：

| 检查项 | 实测值 |
|---|---|
| 系统 | `DPD2350E_A_17.3.5.9.W10`（OriginOS 7 / Android 17） |
| Fingerprint | `vivo/DPD2329M/DPD2329:17/CP2A.260605.016/261216224453:user/release-keys` |
| 槽 | `_b` |
| 内核 | `6.1.172-android14-11-maybe-dirty` |
| SELinux | `Enforcing` |
| `kernelsu` | `kernelsu 253952 ... Live ... (OE)`（本机此次启动） |
| `/data/adb/ksud --version` | `ksud 3.3.2 (uapi: 7)` |
| `/data/adb/ksud debug version` | `Kernel Version: 32767` |
| `/data/adb/ksud` SHA-256 | `08f891d2a58e530458d9ee0554734a351449a9b9b5929fe30287fc728b133bc4` |
| 管理器 | `me.weishu.kernelsu`，`versionName=v3.3.2`，`versionCode=32767` |
| `su -c id` | `uid=0(root) gid=0(root) groups=0(root) context=u:r:ksu:s0` |
| `su_compat` | `Value: 1`，`Status: enabled` |
| `kernel_umount` | `Value: 1`，`Status: enabled` |
| `shell_su_adb_only` | `Value: 0`，`Status: disabled` |
| `/system/bin/su` | 实体文件已不存在；`su` 由官方 `sucompat` 提供 |
| `init_boot_b` | `1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c` |
| Bootloader | `verifiedbootstate=orange`、`flash.locked=0`、`vbmeta.device_state=unlocked` |
| 模块（切换验收时） | `module_dirs=17 disabled=17` |
| 用户数据 | `/data/media/0/DCIM` 存在，8 个直接子目录；`/data/media/0/Pictures` 存在，29 个直接子目录 |

`kernelsu` 的引用计数会随运行状态变化，`Live` 和版本码才是这里的关键；模块大小的本机观测值为 253952，不应当当作其他构建的固定值。

这里的 17/17 是切换完成并两次重启验收时的快照。之后如果在官方管理器里启用、禁用、安装或删除模块，数量会正常变化；验收脚本会打印“当时”的实际数量，不硬编码 17。仓库不会为了保持这个数字而修改你的模块状态。

## 3. 两次重启确认持久性

切换为官方 KernelSU 后，执行了两次普通重启，而不是 shutdown 后依赖临时状态。每次等待 `sys.boot_completed=1` 后复核：

```sh
getprop ro.boot.slot_suffix
uname -r
getenforce
grep '^kernelsu ' /proc/modules
su -c 'id; /data/adb/ksud --version; /data/adb/ksud debug version'
sha256sum /dev/block/by-name/init_boot_b
```

第二次重启后仍为：

```text
_b
6.1.172-android14-11-maybe-dirty
Enforcing
kernelsu ... Live ...
uid=0(root) ... context=u:r:ksu:s0
ksud 3.3.2 (uapi: 7)
Kernel Version: 32767
1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c
```

为了排查“只是临时 root”的可能，额外确认：

- 临时 root 链只在内存中修改当前启动的凭据；普通重启后这些修改消失；
- 重启后仍加载 `kernelsu`，且 `su` 的上下文是 `u:r:ksu:s0`；
- 分区回读哈希始终为官方镜像哈希；
- `init_boot` 中保存官方 `ksuinit`、官方 LKM 和 stock init，而不是 SukiSU 双模块布局。

## 4. 用户数据与模块

升级及切换过程中都没有执行：

- 恢复出厂设置；
- 清除 `/data/media/0`；
- 格式化或清空 `userdata`；
- 删除 `/data/adb/modules`；
- 启用原本禁用的模块。

验收时直接用 root 列目录，不读取或上传照片文件。目录计数只说明数据仍存在，不替代你自己的数据完整性检查。正式升级前应有独立、经过校验的用户文件备份和 24 分区镜像备份；本次没有恢复这些备份，也没有把它们放进仓库。

## 5. 故障时的判断顺序

### 5.1 系统能启动，但没有 root

先检查：

```sh
getprop sys.boot_completed
getprop ro.boot.slot_suffix
getenforce
grep '^kernelsu ' /proc/modules
ls -l /data/adb/ksud
```

然后读取当前 `init_boot_b` 哈希，与已知值比较：

```sh
dd if=/dev/block/by-name/init_boot_b bs=1048576 count=8 2>/dev/null | sha256sum
```

- 若哈希是 `e656f3e3…`：这是本次错误的 `--no-install` 镜像，按文档 02 恢复。
- 若哈希是 `b354e92c…`：仍是旧的 SukiSU 镜像，说明官方切换没有完成，不能认为内核已是官方。
- 若哈希是 `1a48337b…`：镜像已是官方，重点检查 `/data/adb/ksud` 是否安装成功、官方模块是否加载、SELinux 是否允许运行环境。

### 5.2 切到官方后启动失败或模块加载失败

官方 `ksuinit` 在 LKM 加载失败后仍会尝试转向 `init.real`。因此最坏情况下可能表现为“系统还能启动，但没有 root”，而不是必然 bootloop。不能把这个回退路径当作无损保险。

处理原则：

1. 停止继续写入分区；
2. 尽量进入可用的系统或外部恢复环境；
3. 用备份镜像恢复 `init_boot`，并同步恢复对应版本的 `/data/adb/ksud` 和用户态；
4. 如果系统启动循环，使用已经验证的离线恢复流程，不要以清数据或回锁作为第一步。

本仓库没有声称验证过所有 fastboot / 恢复模式键盘组合或救砖命令；不要把未在本机验证的命令当作保证。

### 5.3 A/B 槽

- 当前成功槽是 B。
- A 槽保留了旧 Android 16 和旧 root 分区，但槽控制状态不提供可靠的自动回退。
- 不要主动擦除 A 槽，也不要把它当作“重启两次就会回去”的测试路径。

### 5.4 Bootloader

全程保持：

```text
verifiedbootstate=orange
flash.locked=0
vbmeta.device_state=unlocked
```

不要为了通过完整性验证而回锁。回锁可能直接导致无法启动，并且本记录没有测试过任何回锁后的恢复路径。

## 6. 验收清单

- [ ] 当前为 B 槽、OS7 目标版本。
- [ ] `getenforce` 为 `Enforcing`。
- [ ] `/proc/modules` 中有 `kernelsu ... Live`。
- [ ] `ksud` 和 `ksud debug version` 都显示官方 3.3.2 / 32767，而不是 `_vivo` / 41095。
- [ ] 管理器为 `me.weishu.kernelsu` v3.3.2。
- [ ] `su -c id` 为 `uid=0(root)` 且上下文 `u:r:ksu:s0`。
- [ ] `init_boot_b` 哈希与目标镜像一致。
- [ ] 至少两次普通重启后结果一致。
- [ ] Bootloader 仍为 orange / unlocked，未回锁。
- [ ] 17 个旧模块的禁用状态未改变。
- [ ] 用户数据目录仍在，且你有独立的离线备份。

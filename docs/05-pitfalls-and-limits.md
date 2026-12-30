# 05 - 踩坑与限制

本页只记录本次实际发生过或从本机证据中确认的限制，避免把特定设备的结果泛化。

## 1. `--no-install` 不是“不安装到系统，只装进镜像”

这是本次最直接的错误。

```text
ksud boot-patch ... --no-install
```

这里的 `--no-install` 是“不重新安装 KernelSU，只修改现有配置（`allow_shell` 等）”。生成的 `init_boot` 没有真正装入 KernelSU，OS7 可以启动，但重启后没有 root。

结果：

```text
错误 init_boot SHA: e656f3e360734758c6bcd52fcf72d53720212c8d5b303b6c7cf542fb9e08934f
```

正确路径是去掉该参数、重新生成并校验镜像。不要把“命令返回 0、镜像能启动”等同于“KernelSU 已安装”。

## 2. 管理器版本 ≠ 内核模块版本 ≠ 用户态版本

本次切换前的状态是：

| 层 | 切换前 |
|---|---|
| 管理器 | 官方 `me.weishu.kernelsu` v3.3.2 |
| `ksud` | `3.3.1-25-g75e179d3_vivo (uapi: 6)` |
| 内核模块报告 | `Kernel Version: 41095`，模块字符串含 `SukiSU` |
| `init_boot_b` | SukiSU 双模块镜像，含 `kernelsu_vivo.ko` |

只检查 APK 版本会得出错误结论。至少同时检查：

```sh
su -c '/data/adb/ksud --version; /data/adb/ksud debug version; grep "^kernelsu " /proc/modules'
```

以及 `init_boot` 解包内容和分区哈希。

## 3. 显式 `-m` 与 bundled 标记

官方 v3.3.2 的 `ksud boot-patch` 在显式传入 `-m` / `-i` 时，可以生成可启动镜像，但本机那次生成的 `ksu_config` 只有：

```text
allow_shell=1
```

没有 bundled 标记。改用官方 `ksud` 内置资产、不传 `-m` 后得到：

```text
allow_shell=1
bundled=1
```

这两次镜像的 SHA 不同。仓库记录的是后者，使用时不要混用镜像哈希和生成命令。

## 4. 用户数据仍在，不等于 root 也仍在

OS7 首次启动后，`/data/media/0/DCIM` 和 `/data/media/0/Pictures` 都在，17 个模块也都禁用着；但 `su` 不可用、`kernelsu` 未加载。数据保留和 root 持久化是两个独立验收项。

本次通过临时 root 重新写入 `init_boot_b` 后恢复 root。这里的“保 root”是最终结果，而不是“OTA 重启后 root 自动无缝续上”。

如果你的目标是停机时间尽量短，应在升级前就拥有经过验证的正确 `init_boot`，而不是依赖本次第一次启动的错误镜像。但在没有验证回退路径时，也不要把“预先写镜像”当作无条件更安全。

## 5. A 槽不是可靠的自动回退

升级后 A 槽确实还留着 Android 16 和旧 root 分区，但启动器的槽控制状态使它不能被视为自动回退路径。它可能被用来做离线检查或恢复，但这需要额外验证，不能假设“重启失败几次会自动回 A”。

不要为了“试一下”而擦除 A 槽或主动把它设成不可恢复状态。完整分区备份比 A 槽更可靠。

## 6. 不要回锁 Bootloader

全程保持：

```text
verifiedbootstate=orange
flash.locked=0
vbmeta.device_state=unlocked
```

回锁可能直接导致设备无法启动。本仓库没有验证过回锁后的恢复方式，也不建议为了通过某些完整性检查而回锁。

## 7. `vendor_boot` 与 LK 不是 stock

本机 OTA 成功依赖社区助手生成的兼容 `vendor_boot`，其中 DTB 有节点和 SCP 属性调整，还移除了 `vr.ko` 及模块加载项。AVB 元数据没有重新签名，验证状态为 unverified。

限制：

- 后续 OTA 可能要求重新适配；不要把本次 LK / `vendor_boot` 原样用于新版本。
- 助手源码当时未找到，无法审计，也不在本仓库分发。
- 不要拿本仓库的文档作为“直接复制助手 APK”的渠道。
- 没有可信助手时，仅靠本仓库的 root 恢复脚本无法完成首次 OTA。

## 8. 内核符号和偏移不是通用的

补丁里的地址是本机 OS7 `DPD2350E_A_17.3.5.9.W10` / `6.1.172` 的标定结果，例如：

```text
SYM_UHID_WORKER   0xffffffc008c5ae64
SYM_INJECT_EVENT  0xffffffc008afc27c
SYM_TP_SYS_EXIT   0xffffffc00a334b40
SYM_SYSCTL_BOOTID 0xffffffc00a4e4e70
```

它们不是“6.1 通用地址”。只要构建号、内核配置、符号裁剪或 KMI 变化，就需要重新验证。设备上的 KASLR slide 每次启动会变化，由链在运行时标定；静态偏移仍必须匹配。

不要把本机的二进制、生成的 `init_boot` 或镜像哈希直接用到另一台不同构建的设备。

## 9. 本机不使用 CVE-2026-98260

多次尝试 CVE-2026-98260 路线均未命中。静态检查看到本机 `begin_new_exec` 在 `de_thread` 之后、`exec_mmap` 之前调用了 `posix_cpu_timers_exit` 和 `exit_itimers`，与修复后的顺序一致。

因此本机最终选择了 CVE-2026-99491 的 Wacom HID UAF 路线。不要因为内核主版本同为 6.1 就把这一结论省略；升级后应重新看修复状态和调用顺序。

## 10. 临时 root 只应跑一次完整链

每个 clean boot 只执行一次完整 `run`。`probe` / `leak` 不计入完整链；如有失败，优先停止、检查、普通重启，再决定是否重试。

本次还遇到：

```text
[!] cannot write post-chain slide file
```

原因是 `/data/local/tmp/tr99491-hal-v2` 目录不存在。补建目录后重新从 clean boot 开始才成功。这不是单次 `run` 可以忽略的错误；它发生在链的早期，但仍应检查 SELinux 和模块状态后再决定下一步。

脚本写 `init_boot` 时在启动时安装 `EXIT` trap 恢复 SELinux Enforcing。父进程等待子进程后会再次确认 Enforcing；如果设备仍为 Permissive，不可继续叠加操作，先重启。

## 11. 旧分支的 `.feature_config` 不能直接带给官方

切换前 `/data/adb/ksu/.feature_config` 可能包含 SukiSU 分支的特性状态。官方 `ksud` 会读取该文件进行特性初始化，跨分支复用可能产生意外行为。

本机实际：

- 在切换时把旧配置备份并移开；
- 重启后官方默认的 `su_compat` 为启用；
- 备份文件仍保留在 `/data/adb/ksu/`，但不再被官方读取。

仓库脚本会移动旧配置，失败时恢复；不要同时留下两个版本的工具在 `/data/adb/ksud` 互相覆盖。

## 12. `/system/bin/su` 实体文件不是官方 KernelSU 的必要条件

旧 root 曾在 `/system/bin/su` 留下实体文件；官方的 `sucompat` 通过内核 hooks 拦截这个路径并转到 `/data/adb/ksud`。本次重启后实体文件消失，`su -c id` 仍正常。

不要把“文件不存在”当作 root 失败，也不要手动向系统分区复制 `su` 来修复。应检查模块是否加载、`ksud` 是否安装、`su_compat` 是否启用。

## 13. 数据和隐私

- 仓库不包含设备序列号、IMEI、boot ID、原始 `cmdline`、用户照片文件名或用户备份。
- 原始日志只留在本地，不原样公开；仓库只放脱敏后的验收摘要。
- 不发布厂商 OTA、分区镜像、APK、LKM、旧 SukiSU 工具或助手反编译代码。
- 不要把 `work/`、`*.img`、`*.zip`、`*.apk`、`*.ko`、备份目录或日志误提交到公开仓库。

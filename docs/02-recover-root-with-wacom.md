# 02 - 无 root 时恢复持久 root

本机第一次启动 OS7 后没有 root。本文记录如何用 CVE-2026-99491（Wacom HID UAF）取得一次性临时 uid 0，在 SELinux Permissive 窗口内写入正确的 `init_boot_b`，重启后得到持久 root。

> 只适用于本机这个已解锁、已有完整分区备份的 `DPD2329 / OS7 17.3.5.9 / 6.1.172`。不是通用提权工具。每个 clean boot 只执行一次完整 `run`；中途失败先停止并检查。

## 1. 先看 root 为什么没了

升级前曾用旧 root 工具的 `boot-patch` 处理 B 槽 `init_boot`。第一次错误使用了：

```text
ksud boot-patch ... --no-install
```

`--no-install` 的语义是“不重新安装 KernelSU，只修改现有配置（如 `allow_shell`）”。它生成的镜像没有真正装入 KernelSU。结果就是：

- OS7 可以正常启动；
- 原用户数据和未启用模块都还在；
- 但 `su` 不可用，`/proc/modules` 没有 `kernelsu`。

去掉 `--no-install` 后生成的正确镜像才是后续写入的对象。这也是 [05 - 踩坑与限制](05-pitfalls-and-limits.md) 中第一条。

如果设备升级后已经有可用的 `su`，可以跳过本文，直接查看 [03 - 切换到官方 KernelSU](03-switch-to-official-ksu.md)。

## 2. 为什么没有使用 CVE-2026-98260

最初尝试过多次 CVE-2026-98260（POSIX CPU timer）路线，均未命中。随后对本机内核做了静态检查，观察到 `begin_new_exec` 中：

- `de_thread` 之后调用了 `posix_cpu_timers_exit`；
- 之后、在 `exec_mmap` 之前调用了 `exit_itimers`；
- 顺序与本机回移该漏洞修复后的代码一致。

因此本机 6.1.172 不适合这条利用路线。这里只记录本机静态分析和失败事实，不构成对所有同版本设备的通用漏洞结论。

## 3. 使用的临时 root 路线

最终使用：

- [YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- 固定 commit：`7aee642ef0c8d2ab540186f3085f9d280163603a`
- 上游许可：MIT

本机内核具备完整 `uhid` / `wacom` / `hidraw` 驱动。漏洞链与上游说明一致：tracefs timer 标定 KASLR，Wacom HID UAF 配合堆喷把悬垂对象转化为受控写入，标定 `cred` / `task_struct`，临时把指定子进程的 uid/euid 改为 0，并在受控的 SELinux Permissive 窗口中执行后续操作。临时修改只在内存中，普通重启即消失。

本机适配只改两个文件，完整快照位于仓库 [`src/wacom-dpd2329/`](../src/wacom-dpd2329/)：

| 文件 | 修改 |
|---|---|
| `src/wacom-dpd2329/target.h` | 将本机 OS7 `6.1.172` 的符号重新标定；保留与 X100(s) 相同的 `TARGET_PROFILE`、页大小和对象结构偏移 |
| `src/wacom-dpd2329/main.c` | 增加 `WACOM_FINAL_SCRIPT` 路径：子进程取得 uid 0 后直接执行指定 shell 脚本，不加载 KernelSU；父进程仍检查退出状态并确认 SELinux 恢复 |

补丁对原流程的扩展是：**只把“临时 root 后要做什么”交给脚本**。默认 upstream 流程仍然是加载 KernelSU 做临时 root；设置 `WACOM_FINAL_SCRIPT` 后，脚本以临时 uid 0 运行，用完即随重启消失。

上游来源、与上游的差异和补丁审阅方式见 [`patches/README.md`](../patches/README.md) 与 [`src/wacom-dpd2329/README.md`](../src/wacom-dpd2329/README.md)。

## 4. 编译

仓库已经包含打完补丁的完整源码 `src/wacom-dpd2329/`，构建脚本直接编译该目录，不再联网克隆 upstream，也不需要应用补丁。`patches/x100s-dpd2329.patch` 保留用于审阅本机修改和跟进上游。

1. 检查仓库内源码；
2. 用 NDK clang 静态编译；
3. 打印二进制 SHA-256。

需要 Bash 或 Windows PowerShell 和 Android NDK（本机编译用的是 NDK r27b；原 upstream 文档使用 r28c，其他 NDK 版本也可能编译成功）。Git 只在你审阅补丁或克隆仓库时需要，不再用于构建。

```bash
export ANDROID_NDK_HOME=/path/to/android-ndk
./scripts/build-wacom.sh
```

Windows 原生 PowerShell：

```powershell
.\scripts\build-wacom.ps1 -Ndk C:\path\to\android-ndk
```

Linux 通常自动识别为 `linux-x86_64`，macOS 可按实际 NDK 目录设置 `NDK_HOST_TAG`。两个脚本都把编译临时文件放到 `work/tmp`，避免部分 Windows 环境无法使用继承的用户 TEMP；它们建立的 `work/` 已由 `.gitignore` 忽略。

也可以在 `src/wacom-dpd2329/` 目录内手动编译：

```bash
cd src/wacom-dpd2329
clang -O2 -std=gnu11 -static -fno-stack-protector -fno-pic -I. \
  -Wall -Wextra -Werror \
  -Wl,--gc-sections -Wl,-s -Wl,--build-id=none -Wl,-z,norelro \
  main.c util.c uaf.c trace.c cred.c ksu.c vr.c selinux.c \
  -o wacom-dpd2329
```

本机用 NDK r27b 构建出的参考二进制已包含在 [`tools/wacom-dpd2329`](../tools/wacom-dpd2329)，SHA-256 为：

```text
c2250bb3eacdd82a98a7019171dc147c1ccb0b61f0f7c0d5ce7fa04a29e64069
```

不同编译器或 NDK 版本可能得到不同哈希，不必强行一致；可直接使用仓库自带且经过本机验证的 ELF，或从已审阅的源码重建。不要用来源不明的二进制替换它。

## 5. 准备目标镜像

本次实际写入的中间镜像是旧 SukiSU 工具生成的修复版：

| 镜像 | SHA-256 | 用途 |
|---|---|---|
| OS7 stock `init_boot` | `b926f73a6884c0b73947c306dd3a3c4d0c396c294e4453f269fdb4df88a26d98` | 生成补丁镜像的输入 |
| 错误的 `--no-install` 镜像 | `e656f3e360734758c6bcd52fcf72d53720212c8d5b303b6c7cf542fb9e08934f` | 第一次 OS7 启动时的无 root 镜像 |
| 正确的 SukiSU 镜像 | `b354e92c96d0750efbdb0d3b638366f8510a85686f2e2e405440c28fb8ababa0` | 本机临时 uid 0 写入并重启后得到 SukiSU root |
| 官方 v3.3.2 bundled 镜像 | `1a48337be4fe248ea97dfc43d3a851457705c5dc014e0bc8631e2cfbeab55f8c` | 之后通过 03 切换写入 |

**中间 SukiSU 镜像的生成工具、源码和二进制都不在本仓库。** 本记录没有把它作为可公开获取的资产，也没有把旧工具带回源码树。它只说明本机实际恢复了哪一种持久 root。如果你已经有等价的可启动 root 镜像，可以先写入它，再进入文档 03 切换到官方版本。

官方 v3.3.2 镜像的生成和内容验证放在文档 03。把“临时 uid 0 直接写入官方镜像”作为合并路径没有被本记录采用：官方镜像的用户态安装和切换需要在有持久 root 后完成，不能把“写镜像”和“安装用户态”混为一谈。

## 6. 推送运行文件

先确认设备处于 OS7/B、SELinux Enforcing、`kernelsu` 尚未加载，然后执行：

```sh
adb -s <serial> push tools/wacom-dpd2329 /data/local/tmp/wacom-dpd2329
adb -s <serial> push scripts/write-init-boot.sh /data/local/tmp/write-init-boot.sh
adb -s <serial> push <your-sukisu-init_boot.img> /data/local/tmp/init_boot_target.img
adb -s <serial> shell 'chmod 755 /data/local/tmp/wacom-dpd2329 /data/local/tmp/write-init-boot.sh'
adb -s <serial> shell 'mkdir -p /data/local/tmp/tr99491-hal-v2'
```

`/data/local/tmp/tr99491-hal-v2` 是漏洞链写 KASLR slide 的目录，即使最终只执行自定义脚本也要存在。本机第一次尝试时目录不存在，在写入 slide 前就失败了；这不是漏洞链本身失败。

核对目标镜像：

```sh
adb -s <serial> shell 'sha256sum /data/local/tmp/init_boot_target.img'
```

该哈希必须与上表的正确 SukiSU 镜像一致，或与你自行生成并验证过的其他目标镜像一致。

读取当前 `init_boot_b`：

```sh
adb -s <serial> shell \
  'dd if=/dev/block/by-name/init_boot_b bs=1048576 count=8 2>/dev/null | sha256sum'
```

本次读取到的是错误镜像 `e656f3e3…`。写入脚本要求把“当前分区哈希”作为参数传入，防止在别人已经写入其他镜像后仍用旧假设继续。

## 7. 执行一次完整链

下面的环境变量由 shell 传给临时 root 子进程。`WACOM_FINAL_SCRIPT` 是补丁新增的入口；`EXPECTED_CURRENT_SHA` 和 `EXPECTED_IMAGE_SHA` 必须分别替换为你刚刚读到的当前哈希和准备写入的镜像哈希。

```sh
adb -s <serial> shell \
  'WACOM_FINAL_SCRIPT=/data/local/tmp/write-init-boot.sh \
   IMG=/data/local/tmp/init_boot_target.img \
   EXPECTED_IMAGE_SHA=b354e92c96d0750efbdb0d3b638366f8510a85686f2e2e405440c28fb8ababa0 \
   EXPECTED_CURRENT_SHA=<current-init_boot_b-sha256> \
   /data/local/tmp/wacom-dpd2329 run --cpu 0'
```

运行过程中应看到：

```text
[+] tracefs: timers=512 site=0x...
[+] slide=0x...
[+] child report uid=0 euid=0
[child] woke uid=0 euid=0
[*] child: running final script /data/local/tmp/write-init-boot.sh
START uid=0 euid=0 ctx=u:r:shell:s0 enforce=Permissive
...
INIT_BOOT_B_WRITE_PASS
END rc=0 enforce=Enforcing
```

`write-init-boot.sh` 在开始时立即安装 `EXIT` trap 恢复 SELinux Enforcing；正常结束会再次显式恢复。脚本还会：

- 要求 uid 0；
- 要求当前槽是 `_b`；
- 校验镜像 SHA-256、当前分区 SHA-256、镜像大小（默认 8 MiB）；
- 只向 `/dev/block/by-name/init_boot_b` 写入；
- 回读并比对 SHA-256，写结果到 `/data/local/tmp/init_boot_write.status`。

临时 root 的上下文是 `u:r:shell:s0`，不是持久 root 的 `u:r:ksu:s0`；它只在这个 boot 的短暂窗口内有效。不要把它当作可以长期使用的 root shell。

## 8. 写入后检查与重启

先不要重启，检查：

```sh
adb -s <serial> shell '
  cat /data/local/tmp/init_boot_write.status
  cat /data/local/tmp/init_boot_write.log
  getenforce
  getprop ro.boot.slot_suffix
  sha256sum /dev/block/by-name/init_boot_b
'
```

期望：

```text
PASS=1
Enforcing
_b
b354e92c96d0750efbdb0d3b638366f8510a85686f2e2e405440c28fb8ababa0  /dev/block/by-name/init_boot_b
```

确认后才能重启。重启后，持久 root 来自 `init_boot_b`，而不是漏洞留在内存里的临时状态。此时应当可以：

```sh
adb -s <serial> shell 'su -c id; getenforce; grep "^kernelsu " /proc/modules'
```

本机结果：

```text
uid=0(root) gid=0(root) groups=0(root) context=u:r:ksu:s0
Enforcing
kernelsu ... Live ...
```

此时仍然是 SukiSU 内核/用户态；要切换到官方 KernelSU，继续文档 03。

## 9. 失败时不要做什么

- 不要在同一 clean boot 里连续重跑完整 `run`。
- 不要在 `PASS=0`、哈希不一致或 SELinux 仍是 Permissive 时重启并继续其他写分区操作。
- 不要清用户数据，不要回锁 Bootloader。
- 根据已保存的当前分区哈希和 24 分区备份恢复；不要用未经验证的镜像“试一下”。
- 写入脚本的 `dd` 若被中断，可能只写了一部分；这类情况必须按分区备份处理，不能只看脚本最后一行。

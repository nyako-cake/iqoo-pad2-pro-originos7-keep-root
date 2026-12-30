# wacom-dpd2329 适配源码

这是本机实际使用的 CVE-2026-99491 临时 root 程序源码快照，目标为：

```text
iQOO Pad2 Pro / DPD2329
OriginOS 7 / DPD2350E_A_17.3.5.9.W10
Android 17 / kernel 6.1.172
```

## 来源与许可

- Upstream：[YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- Upstream commit：`7aee642ef0c8d2ab540186f3085f9d280163603a`
- Upstream 许可：MIT；本目录的 [`LICENSE`](LICENSE) 为上游许可文本。
- 本机修改：见仓库根的 [`patches/x100s-dpd2329.patch`](../../patches/x100s-dpd2329.patch)。

完整源码包含：

```text
main.c  util.c  uaf.c  trace.c  cred.c  ksu.c  vr.c  selinux.c
target.h  wacom.h
```

## 本机修改

与固定 upstream commit 相比只改了两处：

1. `target.h`：按本机 OS7 `6.1.172` 重新标定 `uhid_worker`、`inject_event`、`tp_sys_exit`、`sysctl_bootid` 和地址上界。
2. `main.c`：新增 `WACOM_FINAL_SCRIPT` 分支，在子进程已取得临时 uid 0 并打开 SELinux Permissive 窗口后，执行指定的 shell 脚本，而不加载 KernelSU。

默认 upstream 的临时 KernelSU late-load 路径仍然保留；未设置 `WACOM_FINAL_SCRIPT` 时行为不变。

## 构建

仓库根目录下的构建脚本直接使用本目录源码，不需要联网：

```bash
export ANDROID_NDK_HOME=/path/to/android-ndk
./scripts/build-wacom.sh
```

```powershell
.\scripts\build-wacom.ps1 -Ndk C:\path\to\android-ndk
```

也可以手动在仓库根目录执行：

```bash
clang -O2 -std=gnu11 -static -fno-stack-protector -fno-pic -I. \
  -Wall -Wextra -Werror \
  -Wl,--gc-sections -Wl,-s -Wl,--build-id=none -Wl,-z,norelro \
  main.c util.c uaf.c trace.c cred.c ksu.c vr.c selinux.c \
  -o wacom-dpd2329
```

本机使用 NDK r27b 构建的参考 ELF 已放在 [`tools/wacom-dpd2329`](../../tools/wacom-dpd2329)，SHA-256 为：

```text
c2250bb3eacdd82a98a7019171dc147c1ccb0b61f0f7c0d5ce7fa04a29e64069
```

不同 NDK 或编译环境可能生成不同哈希；只应在本机对应构建上使用，并先做哈希和设备检查。

## 安全边界

这是针对单一构建的漏洞利用程序，不是通用 root 工具。每个 clean boot 只执行一次完整 `run`；失败后先停止并检查，不要连续重试。临时修改只存在于内存，普通重启即清除。

完整操作和警告见 [02 - 无 root 时恢复持久 root](../../docs/02-recover-root-with-wacom.md)。

# 适配补丁说明

`x100s-dpd2329.patch` 基于以下上游提交：

- 仓库：[YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- Commit：`7aee642ef0c8d2ab540186f3085f9d280163603a`
- 上游许可：MIT

## 修改范围

补丁只改两个文件。仓库已经包含应用补丁后的完整快照 [`src/wacom-dpd2329/`](../src/wacom-dpd2329/)；本页的路径指 upstream 中的路径，在快照中对应 `src/wacom-dpd2329/`。

### `src/target.h`

- `TARGET_BUILD_TAG` 从 `x100s-17.3.5.8` 改为 `dpd2329-17.3.5.9`。
- 按本机 OS7 `DPD2350E_A_17.3.5.9.W10` / `6.1.172` 重新标定：
  - `SYM_UHID_WORKER`
  - `SYM_INJECT_EVENT`
  - `SYM_TP_SYS_EXIT`
  - `SYM_SYSCTL_BOOTID`
  - `TARGET_BOUNDS_HI`
- 其他结构偏移和 KVM/KCFI 相关常量未改；它们是否适用仍需针对目标内核重新验证。

### `src/main.c`

- 增加 `g_final_script`，读取环境变量 `WACOM_FINAL_SCRIPT`。
- 子进程已经取得 `uid=0 euid=0` 并打开 SELinux Permissive 窗口后，如果设置了 `WACOM_FINAL_SCRIPT`，执行：

  ```text
  /system/bin/sh <script>
  ```

  不再走默认的 `ksu_stage.sh` / KernelSU late-load 路径。
- 最终不再要求管理器文件 `/data/local/tmp/su_manager_pkg` 和 `/data/local/tmp/ksud_path`。
- 在这种模式下，父进程以子进程退出码判断结果；仍检查并尝试恢复 SELinux。

这个补丁没有修改漏洞触发、KASLR 标定、cred 定位、凭据写入或 SELinux 窗口本身的逻辑。

## 应用

```sh
git clone https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot.git
cd cve-2026-99491-vivo-x100s-temproot
git checkout --detach 7aee642ef0c8d2ab540186f3085f9d280163603a
git apply --check /path/to/x100s-dpd2329.patch
git apply /path/to/x100s-dpd2329.patch
```

上述应用步骤用于独立复现差异审计；仓库内的构建脚本已经直接编译 `src/wacom-dpd2329/`，不需要再应用补丁。不要把补丁应用到其他 commit；文件上下文可能已经变化。

## 使用

临时 root 子进程只执行指定脚本。要让临时 uid 0 写入 `init_boot`，还需：

- 准备 `scripts/write-init-boot.sh`；
- 设置 `WACOM_FINAL_SCRIPT` 以及脚本需要的镜像、哈希参数；
- 在干净启动、SELinux Enforcing、`kernelsu` 尚未加载的状态下执行一次 `run`。

完整步骤见 [02 - 无 root 时恢复持久 root](../docs/02-recover-root-with-wacom.md)。

## 许可

本补丁延续上游 MIT 许可。上游版权声明为：

```text
Copyright (c) 2026 vivo-x100s-temproot contributors
```

完整的许可文本副本和第三方说明见仓库的 [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md)。

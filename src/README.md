# 源码目录

- [`wacom-dpd2329/`](wacom-dpd2329/)：针对 iQOO Pad2 Pro（DPD2329）OS7 `17.3.5.9` / 内核 `6.1.172` 的完整 CVE-2026-99491 临时 root 适配源码。

这些源码基于 [YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot) 的 commit `7aee642ef0c8d2ab540186f3085f9d280163603a`，并在仓库内保留了相对上游的完整补丁 [`patches/x100s-dpd2329.patch`](../patches/x100s-dpd2329.patch) 以便审阅。

源码目录只包含临时 root 程序需要的 C 文件和上游 MIT 许可文本，不包含上游 Android App、预编译二进制或其他上游工具的成品。

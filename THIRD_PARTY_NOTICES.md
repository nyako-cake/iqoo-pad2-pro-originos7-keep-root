# 第三方说明

本仓库新增的文档、脚本和补丁采用 MIT 许可，见 [`LICENSE`](LICENSE)。仓库只包含由本仓库源码构建的 Wacom 临时 root ELF；第三方工具的官方二进制不重复打包，来源和官方链接见 [`tools/README.md`](tools/README.md)。

## KernelSU

- 项目：[tiann/KernelSU](https://github.com/tiann/KernelSU)
- 发布：v3.3.2，[release 页面](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
- 许可：GPL-2.0
- 本仓库不包含其二进制。文档只引用公开 release 的文件名、下载链接、版本和校验和。

KernelSU 的名称和上游代码归其各自作者所有。本项目是独立设备记录，不代表 KernelSU 官方支持。

## X100(s) 临时 root 适配

- 项目：[YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- 使用 commit：`7aee642ef0c8d2ab540186f3085f9d280163603a`
- 许可：MIT（按照其仓库的 `LICENSE`）
- 本仓库包含该 commit 的本机适配完整源码快照 [`src/wacom-dpd2329/`](src/wacom-dpd2329/)：它在干净 upstream 源码上只修改了 `src/main.c` 和 `src/target.h`，因此该源码快照采用上游 MIT 许可，并在目录内保留上游许可文本。
- [`patches/x100s-dpd2329.patch`](patches/x100s-dpd2329.patch) 保存了这两处修改的差异，用于审阅和跟进上游。
- [`tools/wacom-dpd2329`](tools/wacom-dpd2329) 是由这份源码构建、并在本机实际运行的 ELF；不包含上游 Android App、预编译上游产品、SUSFS 或其他额外二进制。

上游 MIT 许可文本：

```text
MIT License

Copyright (c) 2026 vivo-x100s-temproot contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## 工具与社区项目

| 项目 | 用途 | 许可/说明 |
|---|---|---|
| Android NDK | 可选：从本仓库完整适配源码重新编译临时 root 程序 | 由使用者自行安装；本仓库不包含 |
| Git | 克隆仓库、审阅补丁或与上游比较 | GPL-2.0；未包含 |
| Magisk / `magiskboot` | 可选：解包检查生成的 `init_boot` | 上游独立项目；本仓库不包含 |
| SukiSU | 本机升级前 root 与恢复阶段的旧 root 基础；当前上游源码见 [SukiSU-Nova/SukiSU-Nova](https://github.com/SukiSU-Nova/SukiSU-Nova) | GPL-3.0；本仓库不包含具体旧版本二进制或中间镜像 |
| `net.hawyn.vivootahelper` 2.2.0 | 本机 OTA 使用的社区 LK / `vendor_boot` 兼容助手 | 当时未找到公开源码仓库；本仓库不包含 APK、二进制或反编译内容，也不对其许可作额外声明 |

## 商标与固件

本仓库与 vivo、iQOO、KernelSU、Magisk 或任何社区助手的维护方没有隶属关系。文中出现的产品名、版本号和文件名校验值仅用于说明兼容性和验证事实。厂商 OTA、分区镜像、应用 APK、内核模块、用户数据及私有备份均不包含在本仓库中。
